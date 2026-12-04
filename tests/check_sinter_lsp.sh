#!/bin/sh
# Build src/sinter-lsp and smoke-test language-server features, including
# cross-project analysis.
set -u
SINTER=${1:-${SINTER:-/tmp/cbin/sinter}}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
case "$SINTER" in /*) ;; *) SINTER="$PWD/$SINTER" ;; esac
[ -x "$SINTER" ] || { echo "error: sinter not executable"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "skip: python3 not found"; exit 0; }

if ! ( cd "$ROOT/src/sinter-lsp" && "$SINTER" build -j 2 ) >/tmp/sinter_lsp_build.log 2>&1; then
    echo "FAIL build"; tail -20 /tmp/sinter_lsp_build.log; exit 1
fi
BIN="$ROOT/src/sinter-lsp/build/cmake/sinter-lsp"
[ -x "$BIN" ] || { echo "FAIL binary missing"; exit 1; }

BIN="$BIN" python3 - "$BIN" <<'PY'
import json, os, shutil, subprocess, sys

BIN = sys.argv[1]

class Client:
    def __init__(self):
        self.p = subprocess.Popen([BIN], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE)
        self.next_id = 0

    def send(self, obj):
        data = json.dumps(obj, separators=(",", ":")).encode()
        self.p.stdin.write(b"Content-Length: %d\r\n\r\n" % len(data) + data)
        self.p.stdin.flush()

    def read(self):
        line = self.p.stdout.readline()
        if not line:
            raise AssertionError("server closed stdout")
        n = -1
        while line.strip():
            if line.lower().startswith(b"content-length:"):
                n = int(line.split(b":")[1].strip())
            line = self.p.stdout.readline()
        if n < 0:
            raise AssertionError("missing Content-Length")
        return json.loads(self.p.stdout.read(n))

    def request(self, method, params):
        self.next_id += 1
        rid = self.next_id
        self.send({"jsonrpc": "2.0", "id": rid, "method": method, "params": params})
        while True:
            msg = self.read()
            if msg.get("id") == rid:
                return msg.get("result")

    def notify(self, method, params):
        self.send({"jsonrpc": "2.0", "method": method, "params": params})
        return self.read()

    def stop(self):
        self.request("shutdown", None)
        self.send({"jsonrpc": "2.0", "method": "exit", "params": None})
        self.p.stdin.close()
        self.p.wait(timeout=5)
        assert self.p.returncode == 0, self.p.returncode
        err = self.p.stderr.read().decode("utf-8", "replace")
        assert "DBG" not in err, err

def open_doc(client, uri, text, version=1, language="sinter"):
    return client.notify("textDocument/didOpen", {
        "textDocument": {"uri": uri, "languageId": language,
                         "version": version, "text": text}})

def pos(uri, line, char):
    return {"textDocument": {"uri": uri}, "position": {"line": line, "character": char}}

# ---- basic single-file smoke test -----------------------------------------
c = Client()
caps = c.request("initialize", {"processId": None, "rootUri": None, "capabilities": {}})
assert caps["capabilities"]["documentSymbolProvider"] is True
assert caps.get("serverInfo", {}).get("version") == "1.2.0", caps.get("serverInfo")
uri = "file:///tmp/sinter-lsp-test.sinter"
good = "module demo\n\nfun add(a: i64, b: i64): i64 {\n    ret a + b\n}\n"
assert open_doc(c, uri, good)["params"]["diagnostics"] == []
assert any(s["name"] == "add" for s in c.request("textDocument/documentSymbol", {"textDocument": {"uri": uri}}))
assert "fun add" in c.request("textDocument/hover", pos(uri, 2, 5))["contents"]["value"]
dep_uri = "file:///tmp/sinter-lsp-deprecated.sinter"
dep = ('module dep\nimport std\n\n'
       '@deprecated("use fresh")\n'
       'fun old(): i64 => 1\n\n'
       'fun main(): void { println(old()) }\n')
assert open_doc(c, dep_uri, dep)["params"]["diagnostics"] == []
dep_hover = c.request("textDocument/hover", pos(dep_uri, 4, 4))["contents"]["value"]
assert "Deprecated" in dep_hover and "use fresh" in dep_hover, dep_hover

# code actions: remove unused import and compiler-aligned diagnostics.
act_uri = "file:///tmp/sinter-lsp-codeaction.sinter"
act = "module act\nimport std.text\n\nfun main(): void { println(1) }\n"
open_doc(c, act_uri, act)
actions = c.request("textDocument/codeAction", {
    "textDocument": {"uri": act_uri},
    "range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}},
    "context": {"diagnostics": []}})
assert actions is not None and any("Remove unused import std.text" in a.get("title", "") for a in actions), actions

ni_uri = "file:///tmp/sinter-lsp-unimplemented.sinter"
ni = "module ni\n\ninline fun fast(): i64 => 1\n"
ni_diags = open_doc(c, ni_uri, ni)["params"]["diagnostics"]
assert any(d.get("code") == "E_NOT_IMPLEMENTED" for d in ni_diags), ni_diags

# std. module member completion.
comp_uri = "file:///tmp/sinter-lsp-stdcompletion.sinter"
comp = "module comp\nimport std\n\nfun main(): void {\n    std.\n}\n"
open_doc(c, comp_uri, comp)
items = c.request("textDocument/completion", {
    "textDocument": {"uri": comp_uri},
    "position": {"line": 4, "character": 8}})
if isinstance(items, dict): items = items.get("items", [])
assert any(i.get("label", "").startswith("std.") for i in items), items

# folding, highlight, formatting, semantic token kinds.
folds = c.request("textDocument/foldingRange", {"textDocument": {"uri": uri}})
assert any(f.get("startLine", -1) <= 2 for f in folds), folds
high = c.request("textDocument/documentHighlight", pos(uri, 2, 5))
assert len(high) >= 1, high
fmt_uri = "file:///tmp/sinter-lsp-format.sinter"
fmt_text = "module fmt\nfun main():void{println(1)}\n"
open_doc(c, fmt_uri, fmt_text)
edits = c.request("textDocument/formatting", {
    "textDocument": {"uri": fmt_uri},
    "options": {"tabSize": 4, "insertSpaces": True}})
assert isinstance(edits, list) and len(edits) >= 1 and "newText" in edits[0], edits
assert "fun main(): void {" in edits[0]["newText"], edits[0]["newText"]
tresp = c.request("textDocument/semanticTokens/full", {"textDocument": {"uri": uri}})
toks = tresp["data"] if isinstance(tresp, dict) else tresp
assert len(toks) > 0
kinds = {toks[i + 3] for i in range(0, len(toks), 5)}
assert 13 in kinds and 1 in kinds, kinds
c.stop()

# ---- cross-project workspace fixture --------------------------------------
ws = "/tmp/sinter-lsp-ws-test"
shutil.rmtree(ws, ignore_errors=True)
files = {
    "projA/sinter.toml": '[package]\nname = "projA"\nversion = "0.1.0"\nentry = "src/main.sinter"\n\n[dependencies]\ndep = { version = "0.1.0", source = "path:../projB" }\n',
    "projA/src/main.sinter": (
        'module main\n\nimport dep\n\n'
        'fun main(): void {\n'
        '    val h = Helper("world")\n'
        '    println(h.greet())\n'
        '    val w = dep.Widget(3)\n'
        '    println(fromInt(dep.compute(w.doubled())))\n'
        '}\n'),
    "projA/src/util.sinter": (
        'module main\n\n'
        '/// Helper type in the main project.\n'
        'class Helper {\n'
        '    var name: str\n'
        '    Helper(n: str) { self.name = n }\n'
        '    pub fun greet(): str => "hi " + self.name\n'
        '}\n'),
    "projA/src/miss.sinter": (
        'module main\n\n'
        'fun miss(): i64 => 1\n'),
    "projB/src/extra.sinter": (
        'module extra\n\n'
        'class LocalThing {\n'
        '    var n: i64\n'
        '}\n\n'
        'fun extra(): i64 {\n'
        '    val w: LocalThing = LocalThing()\n'
        '    ret w.n\n'
        '}\n'),
    "projB/sinter.toml": '[package]\nname = "projB"\nversion = "0.1.0"\nentry = "src/lib.sinter"\n',
    "projB/src/lib.sinter": (
        'module dep\n\n'
        '/// A widget from another project.\n'
        'class Widget {\n'
        '    var value: i64\n'
        '    Widget(v: i64) { self.value = v }\n'
        '    pub fun doubled(): i64 => self.value * 2\n'
        '}\n\n'
        'pub fun compute(x: i64): i64 => x + 1\n\n'
        'class Shape {\n'
        '    fun area(): i64 => 0\n'
        '}\n\n'
        'class Circle : Shape {\n'
        '    override fun area(): i64 => 1\n'
        '}\n'),
    "projC/sinter.toml": '[package]\nname = "projC"\nversion = "0.1.0"\nentry = "src/decoy.sinter"\n',
    "projC/src/decoy.sinter": 'module decoy\n\nclass Helper {\n    var unused: i64\n}\n\nclass OnlyInC {\n    var n: i64\n}\n',
}
for rel, text in files.items():
    path = os.path.join(ws, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)

main_uri = "file://" + ws + "/projA/src/main.sinter"
util_uri = "file://" + ws + "/projA/src/util.sinter"
lib_uri = "file://" + ws + "/projB/src/lib.sinter"
decoy_uri = "file://" + ws + "/projC/src/decoy.sinter"

c = Client()
caps = c.request("initialize", {"processId": None, "rootUri": "file://" + ws, "capabilities": {}})
for provider in ("workspaceSymbolProvider", "hoverProvider", "definitionProvider",
                 "typeDefinitionProvider", "implementationProvider", "referencesProvider",
                 "renameProvider", "signatureHelpProvider", "callHierarchyProvider",
                 "typeHierarchyProvider"):
    assert caps["capabilities"].get(provider), provider

for uri, rel in ((main_uri, "projA/src/main.sinter"), (util_uri, "projA/src/util.sinter"),
                 (lib_uri, "projB/src/lib.sinter"), (decoy_uri, "projC/src/decoy.sinter")):
    with open(os.path.join(ws, rel)) as f:
        diag = open_doc(c, uri, f.read())["params"]["diagnostics"]
    assert diag == [], (rel, diag)

# Missing-import quick fix across projects.
miss_uri = lib_uri
miss_diag = [{"code": "unknown-type", "message": "unknown type 'Widget'"}]
miss_actions = c.request("textDocument/codeAction", {
    "textDocument": {"uri": miss_uri},
    "range": {"start": {"line": 3, "character": 13}, "end": {"line": 3, "character": 19}},
    "context": {"diagnostics": miss_diag}})
assert any(a.get("title", "").startswith("Add import ") for a in miss_actions), miss_actions

# Workspace-wide symbols: same name in two projects, plus a real constructor.
syms = c.request("workspace/symbol", {"query": "Helper"})
keys = {(s["name"], s["kind"], s["location"]["uri"]) for s in syms}
assert ("Helper", 5, util_uri) in keys
assert ("Helper", 9, util_uri) in keys
assert ("Helper", 5, decoy_uri) in keys

# Constructor and method hover keep the owning type after analysis.
ctor_hover = c.request("textDocument/hover", pos(util_uri, 5, 6))["contents"]["value"]
assert "fun Helper(n: str)" in ctor_hover and "member of `Helper`" in ctor_hover, ctor_hover
method_hover = c.request("textDocument/hover", pos(util_uri, 6, 14))["contents"]["value"]
assert "fun greet(): str" in method_hover and "member of `Helper`" in method_hover, method_hover

# Signature help for local and cross-project constructors.
sig = c.request("textDocument/signatureHelp", pos(main_uri, 5, 19))
assert sig["signatures"][0]["label"] == "fun Helper(n: str): void", sig
sig = c.request("textDocument/signatureHelp", pos(main_uri, 7, 23))
assert sig["signatures"][0]["label"] == "fun Widget(v: i64): void", sig

# Local types infer across constructors and methods.
tdef = c.request("textDocument/typeDefinition", pos(main_uri, 5, 8))
assert tdef["uri"] == util_uri and tdef["range"]["start"]["line"] == 3, tdef
tdef = c.request("textDocument/typeDefinition", pos(main_uri, 7, 8))
assert tdef["uri"] == lib_uri and tdef["range"]["start"]["line"] == 3, tdef

# Definitions and hovers cross project/module boundaries.
d = c.request("textDocument/definition", pos(main_uri, 8, 27))
assert d["uri"] == lib_uri and d["range"]["start"]["line"] == 9, d
d = c.request("textDocument/definition", pos(main_uri, 8, 35))
assert d["uri"] == lib_uri and d["range"]["start"]["line"] == 6, d
assert "module `dep`" in c.request("textDocument/hover", pos(main_uri, 8, 27))["contents"]["value"]
assert "member of `Widget`" in c.request("textDocument/hover", pos(main_uri, 8, 35))["contents"]["value"]

# Resolved references and rename ignore the decoy Helper in another project.
refs = c.request("textDocument/references", dict(pos(main_uri, 5, 13),
                                                 context={"includeDeclaration": True}))
assert {r["uri"] for r in refs} == {main_uri, util_uri}, refs
ren = c.request("textDocument/rename", dict(pos(main_uri, 5, 13), newName="Helper2"))
assert set(ren["changes"]) == {main_uri, util_uri}, ren

# Inheritance-driven implementation and type hierarchy.
impl = c.request("textDocument/implementation", pos(lib_uri, 11, 6))
assert len(impl) == 1 and impl[0]["uri"] == lib_uri and impl[0]["range"]["start"]["line"] == 15, impl
item = c.request("textDocument/prepareTypeHierarchy", pos(lib_uri, 11, 6))
assert len(item) == 1 and item[0]["name"] == "Shape", item
subs = c.request("typeHierarchy/subtypes", {"item": item[0]})
assert any(s["name"] == "Circle" for s in subs), subs

# Member completion, tokens, links and call hierarchy in the same workspace.
comp = c.request("textDocument/completion", pos(main_uri, 6, 14))
assert any(x["label"] == "greet" for x in comp), comp
assert c.request("textDocument/semanticTokens/full", {"textDocument": {"uri": main_uri}})
links = c.request("textDocument/documentLink", {"textDocument": {"uri": main_uri}})
assert any(l["target"] == lib_uri for l in links), links
callers = c.request("textDocument/prepareCallHierarchy", pos(main_uri, 4, 8))
outgoing = c.request("callHierarchy/outgoingCalls", {"item": callers[0]})
assert any(o["to"]["name"] == "greet" for o in outgoing), outgoing

# Sequential incremental edits are applied in order, with updated line starts.
multi_uri = "file://" + ws + "/multi.sinter"
initial = "module demo\n\nfun add(a: i64, b: i64): i64 {\n    ret a + b\n}\n"
assert open_doc(c, multi_uri, initial)["params"]["diagnostics"] == []
changes = [
    {"range": {"start": {"line": 2, "character": 0}, "end": {"line": 2, "character": 0}},
     "text": "// note\n"},
    {"range": {"start": {"line": 3, "character": 4}, "end": {"line": 3, "character": 7}},
     "text": "sum"},
    {"range": {"start": {"line": 3, "character": 8}, "end": {"line": 3, "character": 9}},
     "text": "x"},
    {"range": {"start": {"line": 4, "character": 8}, "end": {"line": 4, "character": 9}},
     "text": "x"},
]
assert c.notify("textDocument/didChange", {
    "textDocument": {"uri": multi_uri, "version": 2}, "contentChanges": changes,
})["params"]["diagnostics"] == []
syms = c.request("textDocument/documentSymbol", {"textDocument": {"uri": multi_uri}})
assert any(s["name"] == "sum" and "x: i64" in s["detail"] for s in syms), syms
assert "x: i64" in c.request("textDocument/hover", pos(multi_uri, 4, 8))["contents"]["value"]

# ---- C language support ---------------------------------------------------
c_uri = "file:///tmp/sinter-lsp-test.c"
c_text = (
    '#include <stdio.h>\n'
    'struct Point { int x; int y; };\n'
    'int add(int a, int b) { return a + b; }\n'
    'int main(void) {\n'
    '    struct Point p;\n'
    '    p.x = 1;\n'
    '    printf("%d\\n", add(p.x, 2));\n'
    '    missing();\n'
    '    q = 1;\n'
    '    return 0;\n'
    '}\n')
c_diag = open_doc(c, c_uri, c_text, language="c")["params"]["diagnostics"]
assert {d["message"] for d in c_diag} == {
    "unknown function 'missing'", "unknown variable 'q'"}, c_diag
c_syms = c.request("textDocument/documentSymbol", {"textDocument": {"uri": c_uri}})
assert any(s["name"] == "add" for s in c_syms), c_syms
assert any(s["name"] == "Point" for s in c_syms), c_syms
assert "fun add" in c.request("textDocument/hover", pos(c_uri, 6, 20))["contents"]["value"]
d = c.request("textDocument/definition", pos(c_uri, 6, 20))
assert d["range"]["start"]["line"] == 2, d
refs = c.request("textDocument/references", dict(pos(c_uri, 6, 20),
                                                 context={"includeDeclaration": True}))
assert {r["range"]["start"]["line"] for r in refs} == {2, 6}, refs
pull = c.request("textDocument/diagnostic", {"textDocument": {"uri": c_uri}})
assert len(pull["diagnostics"]) == 2, pull
changed = c.notify("textDocument/didChange", {
    "textDocument": {"uri": c_uri, "version": 2},
    "contentChanges": [
        {"range": {"start": {"line": 7, "character": 4},
                   "end": {"line": 7, "character": 11}}, "text": "printf"},
        {"range": {"start": {"line": 8, "character": 4},
                   "end": {"line": 8, "character": 5}}, "text": "printf"},
    ]})
assert changed["params"]["diagnostics"] == [], changed["params"]["diagnostics"]

c.stop()
shutil.rmtree(ws, ignore_errors=True)
print("sinter-lsp ok")
PY
