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
assert caps.get("serverInfo", {}).get("version") == "1.4.0", caps.get("serverInfo")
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

# ---- extension functions and function completion --------------------------
ext_ws = "/tmp/sinter-lsp-ext-test"
shutil.rmtree(ext_ws, ignore_errors=True)
os.makedirs(os.path.join(ext_ws, "src"), exist_ok=True)
with open(os.path.join(ext_ws, "sinter.toml"), "w") as f:
    f.write('[package]\nname = "extdemo"\nversion = "0.1.0"\nentry = "src/main.sinter"\n')
ext_text = (
    'module extdemo\n\n'
    '/// A point.\n'
    'class P {\n'
    '    var x: i64\n'
    '    P(x: i64) { self.x = x }\n'
    '    pub fun base(): i64 => self.x\n'
    '}\n\n'
    '/// Bump the point.\n'
    'ext fun P.bump(): i64 => self.x + 1\n'
    'ext fun P.add(k: i64): i64 => self.x + k\n'
    'ext fun P.add(k: i64, twice: bool): i64 => self.x + k\n'
    'ext fun str.ping(): i64 => 7\n\n'
    'fun helper(a: i64, b: str): i64 => a\n\n'
    'fun use(): i64 {\n'
    '    val p = P(1)\n'
    '    val q = p.bump()\n'
    '    val r = p.add(2)\n'
    '    val s: str = "abc"\n'
    '    val t = s.ping()\n'
    '    val u = helper(1, "x")\n'
    '    ret q + r + t + u\n'
    '}\n')
with open(os.path.join(ext_ws, "src/main.sinter"), "w") as f:
    f.write(ext_text)
ext_uri = "file://" + ext_ws + "/src/main.sinter"
ext_lines = ext_text.splitlines()

def ext_pos(needle, delta=0, occurrence=0):
    seen = 0
    for li, line in enumerate(ext_lines):
        ci = line.find(needle)
        if ci >= 0:
            if seen == occurrence:
                return li, ci + delta
            seen += 1
    raise AssertionError("missing " + needle)

ec = Client()
ec.request("initialize", {"processId": None, "rootUri": "file://" + ext_ws, "capabilities": {}})
assert open_doc(ec, ext_uri, ext_text)["params"]["diagnostics"] == []
# Hover/definition/references/rename work for extension declarations and calls.
li, ci = ext_pos("P.bump()", 2)  # declaration name
hv = ec.request("textDocument/hover", pos(ext_uri, li, ci))["contents"]["value"]
assert "ext fun P.bump(): i64" in hv and "extension for `P`" in hv, hv
li, ci = ext_pos("p.bump()", 2)  # call site `bump`
hv = ec.request("textDocument/hover", pos(ext_uri, li, ci))["contents"]["value"]
assert "ext fun P.bump(): i64" in hv and "Bump the point." in hv, hv
decl = ec.request("textDocument/definition", pos(ext_uri, li, ci))
dli, _ = ext_pos("P.bump()", 0)
assert decl["uri"] == ext_uri and decl["range"]["start"]["line"] == dli, decl
assert ec.request("textDocument/declaration", pos(ext_uri, li, ci))["range"]["start"]["line"] == dli
refs = ec.request("textDocument/references", dict(pos(ext_uri, li, ci),
                                                 context={"includeDeclaration": True}))
assert len(refs) == 2 and {r["range"]["start"]["line"] for r in refs} == {dli, li}, refs
ren = ec.request("textDocument/rename", dict(pos(ext_uri, li, ci), newName="bump2"))
edits = ren["changes"][ext_uri]
assert len(edits) == 2 and all(e["newText"] == "bump2" for e in edits), ren
# Overloaded extension resolution selects by argument count.
li, ci = ext_pos("p.add(2)", 2)
hv = ec.request("textDocument/hover", pos(ext_uri, li, ci))["contents"]["value"]
assert "ext fun P.add(k: i64): i64" in hv, hv
sli, sci = ext_pos("p.add(2)", 6)
sig = ec.request("textDocument/signatureHelp", pos(ext_uri, sli, sci))
assert sig["signatures"][sig["activeSignature"]]["label"] == "ext fun P.add(k: i64): i64", sig
assert sig["activeParameter"] == 0, sig
# Member completion for classes, primitives and type-qualified names.
li, _ = ext_pos("val q = p.bump()")
comp = ec.request("textDocument/completion", pos(ext_uri, li, len("    val q = p.")))
items = comp["items"] if isinstance(comp, dict) else comp
labels = {x["label"]: x for x in items}
assert "bump" in labels and "add" in labels and "base" in labels, labels
assert any(x.get("insertText") == "bump()" for x in items), items
li, _ = ext_pos("val t = s.ping()")
comp = ec.request("textDocument/completion", pos(ext_uri, li, len("    val t = s.")))
items = comp["items"] if isinstance(comp, dict) else comp
assert any(x["label"] == "ping" for x in items), items
li, _ = ext_pos("val r = p.add(2)")
comp = ec.request("textDocument/completion", pos(ext_uri, li, len("    val r = P.")))
items = comp["items"] if isinstance(comp, dict) else comp
assert any(x["label"] == "bump" for x in items), items
# Partial member completion filters to the typed prefix.
send = {"textDocument": {"uri": ext_uri}, "contentChanges": [{"text": ext_text.replace("val q = p.bump()", "val q = p.bu")}]}
ec.notify("textDocument/didChange", {"textDocument": {"uri": ext_uri, "version": 2}, "contentChanges": send["contentChanges"]})
li, _ = ext_pos("val q = p.bu")
comp = ec.request("textDocument/completion", pos(ext_uri, li, len("    val q = p.bu")))
items = comp["items"] if isinstance(comp, dict) else comp
assert [x["label"] for x in items] == ["bump"], items
# Function completion returns a call snippet with parameter placeholders.
ec.notify("textDocument/didChange", {"textDocument": {"uri": ext_uri, "version": 3},
         "contentChanges": [{"text": ext_text.replace("val u = helper(1, \"x\")", "val u = he")}]})
li, _ = ext_pos("val u = he")
comp = ec.request("textDocument/completion", pos(ext_uri, li, len("    val u = he")))
items = comp["items"] if isinstance(comp, dict) else comp
he = [x for x in items if x["label"] == "helper"]
assert len(he) == 1 and he[0].get("insertText") == "helper(${1:a}, ${2:b})", items
# Declarations, workspace symbols and semantic tokens include extensions.
ec.notify("textDocument/didChange", {"textDocument": {"uri": ext_uri, "version": 4},
         "contentChanges": [{"text": ext_text}]})
dsyms = ec.request("textDocument/documentSymbol", {"textDocument": {"uri": ext_uri}})
assert any(s["name"] == "bump" and s["detail"].startswith("ext fun P.bump") for s in dsyms), dsyms
wsyms = ec.request("workspace/symbol", {"query": "P.bump"})
assert any(s["name"] == "bump" and s["containerName"] == "P" for s in wsyms), wsyms
tresp = ec.request("textDocument/semanticTokens/full", {"textDocument": {"uri": ext_uri}})
toks = tresp["data"] if isinstance(tresp, dict) else tresp
row = 0
col = 0
kinds = []
for i in range(0, len(toks), 5):
    dl, ds, ln, ty = toks[i:i + 4]
    row += dl
    col = ds if dl else col + ds
    if ext_lines[row][col:col + ln] == "bump":
        kinds.append(ty)
assert kinds and all(k == 12 for k in kinds), kinds
# Type definition on an extension call falls back to the receiver type.
li, ci = ext_pos("p.bump()", 2)
td = ec.request("textDocument/typeDefinition", pos(ext_uri, li, ci))
assert td["uri"] == ext_uri and td["range"]["start"]["line"] == ext_pos("class P")[0], td
# Unknown extension receiver types are diagnosed.
bad_uri = "file:///tmp/sinter-lsp-ext-bad.sinter"
bad = "module bad\n\next fun Missing.foo(): i64 => 1\n"
bdiags = open_doc(ec, bad_uri, bad)["params"]["diagnostics"]
assert any(d.get("code") == "unknown-type" and "Missing" in d.get("message", "") for d in bdiags), bdiags
ec.stop()
shutil.rmtree(ext_ws, ignore_errors=True)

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

# ---- comprehensive C language features ------------------------------------
cws = "/tmp/sinter-lsp-c-ws-test"
shutil.rmtree(cws, ignore_errors=True)
os.makedirs(cws)
hdr_text = (
    '#ifndef HDR_H\n'
    '#define HDR_H\n'
    '#include <stdio.h>\n'
    '#define SQUARE(x) ((x) * (x))\n'
    '/// A point in 2D.\n'
    'typedef struct { int x; int y; } Point;\n'
    'struct Rect { Point tl; Point br; int tags[4]; };\n'
    'enum Color { RED, GREEN = 5, BLUE };\n'
    'typedef struct Node { struct Node *next; int value; } Node;\n'
    'struct Ops { int (*op)(int, int); Point pt; };\n'
    'typedef unsigned long ulong;\n'
    'int add(int a, int b);\n'
    'int over(int a);\n'
    'int over(int a, int b);\n'
    'Point make(int x, int y);\n'
    '#endif\n')
src_text = (
    '#include "hdr.h"\n'
    'int add(int a, int b) {\n'
    '    int sum = a + b;\n'
    '    return sum;\n'
    '}\n'
    'Point make(int x, int y) {\n'
    '    Point p;\n'
    '    p.x = x;\n'
    '    p.y = y;\n'
    '    return p;\n'
    '}\n'
    'int main(void) {\n'
    '    struct Rect r;\n'
    '    struct Rect *rp = &r;\n'
    '    Point p = make(1, 2);\n'
    '    r.tl = p;\n'
    '    r.tl.x = SQUARE(p.x);\n'
    '    int total = add(r.tl.x, make(1,2).y);\n'
    '    rp->br.y = total;\n'
    '    total = total + 1;\n'
    '    ulong u = (ulong)total;\n'
    '    struct Ops o;\n'
    '    int z = o.op(3, 4);\n'
    '    printf("%d %d", total, BLUE);\n'
    '    enum Color c = RED;\n'
    '    // a comment\n'
    '    if (total > 0) {\n'
    '        total = total + z;\n'
    '    }\n'
    '    return total;\n'
    '}\n')
comp_text = (
    '#include "hdr.h"\n'
    'Point make(int x, int y);\n'
    'void probe(void) {\n'
    '    struct Rect r;\n'
    '    struct Rect *rp = &r;\n'
    '    Point p = make(1, 2);\n'
    '    r.tl.\n'
    '    rp->br.\n'
    '    make(1,2).\n'
    '    p.\n'
    '    int a = ma\n'
    '    int b = SQU\n'
    '}\n')
inc_text = '#include <st\n#include "\n'
fmt_text = 'int main(void){\nint x=1;\n  return x;\n}\n'
ok_text = 'int main(void) {\n    int x = 1;\n    return x;\n}\n'
multi_text = '/* line one\n   line two */\nint gx = 1;\n'
bad_text = 'struct BadPoint { int x; };\nint main(void) {\n    struct BadPoint p;\n    p.xx = 1;\n    return 0;\n}\n'
files = {
    "hdr.h": hdr_text, "main.c": src_text, "comp.c": comp_text, "inc.c": inc_text,
    "fmt.c": fmt_text, "ok.c": ok_text, "multi.c": multi_text, "bad.c": bad_text,
}
for rel, body in files.items():
    with open(os.path.join(cws, rel), "w") as f:
        f.write(body)
huri = "file://" + cws + "/hdr.h"
suri = "file://" + cws + "/main.c"
curi = "file://" + cws + "/comp.c"
iuri = "file://" + cws + "/inc.c"
furi = "file://" + cws + "/fmt.c"
ouri = "file://" + cws + "/ok.c"
muri = "file://" + cws + "/multi.c"
buri = "file://" + cws + "/bad.c"

def cfind(text, needle, offset=0, occurrence=0):
    seen = 0
    for li, line in enumerate(text.splitlines()):
        st = 0
        while True:
            j = line.find(needle, st)
            if j < 0:
                break
            if seen == occurrence:
                return li, j + offset
            seen += 1
            st = j + 1
    raise AssertionError("missing " + needle)

def citems(res):
    if isinstance(res, dict):
        return res.get("items", [])
    return res

def ctoks(res):
    if isinstance(res, dict):
        return res.get("data", [])
    return res

cc = Client()
ccaps = cc.request("initialize", {"processId": None, "rootUri": "file://" + cws, "capabilities": {}})
for prov in ("declarationProvider", "selectionRangeProvider", "inlayHintProvider"):
    assert ccaps["capabilities"].get(prov), prov
assert ccaps["capabilities"]["semanticTokensProvider"].get("range") is True
for ch in (".", ">", ":", "#", '"'):
    assert ch in ccaps["capabilities"]["completionProvider"]["triggerCharacters"], ch
open_doc(cc, huri, hdr_text, language="c")
open_doc(cc, suri, src_text, language="c")
open_doc(cc, curi, comp_text, language="c")
open_doc(cc, iuri, inc_text, language="c")
open_doc(cc, furi, fmt_text, language="c")
open_doc(cc, ouri, ok_text, language="c")
open_doc(cc, muri, multi_text, language="c")
open_doc(cc, buri, bad_text, language="c")

# Hierarchical document symbols.
dsyms = cc.request("textDocument/documentSymbol", {"textDocument": {"uri": huri}})
pt_sym = next(s for s in dsyms if s["name"] == "Point")
assert pt_sym["kind"] == 23, pt_sym
assert {c["name"] for c in pt_sym.get("children", [])} >= {"x", "y"}, pt_sym
assert all(c["kind"] == 8 for c in pt_sym["children"]), pt_sym
col_sym = next(s for s in dsyms if s["name"] == "Color")
assert col_sym["kind"] == 10 and {"RED", "GREEN", "BLUE"} <= {c["name"] for c in col_sym["children"]}, col_sym
assert all(c["kind"] == 22 for c in col_sym["children"]), col_sym
rect_sym = next(s for s in dsyms if s["name"] == "Rect")
assert {"tl", "br", "tags"} <= {c["name"] for c in rect_sym["children"]}, rect_sym
add_sym = next(s for s in dsyms if s["name"] == "add")
assert add_sym["kind"] == 12 and "int add(int a, int b)" in add_sym["detail"], add_sym
assert add_sym["selectionRange"]["start"]["line"] == add_sym["range"]["start"]["line"] and add_sym["selectionRange"]["start"]["character"] > add_sym["range"]["start"]["character"], add_sym
ul_sym = next(s for s in dsyms if s["name"] == "ulong")
assert ul_sym["kind"] == 26, ul_sym

# Hover: structs with fields/doc, fields, macros, enums, keywords, functions.
h = cc.request("textDocument/hover", pos(huri, *cfind(hdr_text, "Point;", 0)))
hv = h["contents"]["value"]
assert "struct Point" in hv and "int x" in hv and "A point in 2D." in hv, hv
h = cc.request("textDocument/hover", pos(suri, *cfind(src_text, "p.x = x", 2)))
hv = h["contents"]["value"]
assert "int x" in hv and "Field of `Point`" in hv and "type `int`" in hv, hv
h = cc.request("textDocument/hover", pos(suri, *cfind(src_text, "SQUARE(p.x)", 2)))
hv = h["contents"]["value"]
assert "#define SQUARE" in hv and "macro" in hv.lower(), hv
h = cc.request("textDocument/hover", pos(huri, *cfind(hdr_text, "GREEN =", 0)))
assert "enum Color" in h["contents"]["value"], h
h = cc.request("textDocument/hover", pos(suri, *cfind(src_text, "add(r.tl.x", 1)))
hv = h["contents"]["value"]
assert "int add(int a, int b)" in hv and "fun add" in hv, hv
l, ch = cfind(hdr_text, "int add(int a, int b);", 1)
h = cc.request("textDocument/hover", pos(huri, l, ch))
assert "C keyword" in h["contents"]["value"] or "keyword" in h["contents"]["value"], h

# Completion: member chains, snippets, macros, includes, general symbols/types/keywords.
for needle, off in (("r.tl.", 5), ("rp->br.", 8), ("make(1,2).", 11), ("p.", 2)):
    l, ch = cfind(comp_text, needle, off)
    labels = {x["label"] for x in citems(cc.request("textDocument/completion", pos(curi, l, ch)))}
    assert labels == {"x", "y"}, (needle, labels)
l, ch = cfind(comp_text, "int a = ma", 10)
items = citems(cc.request("textDocument/completion", pos(curi, l, ch)))
mk = [x for x in items if x["label"] == "make"]
assert mk and mk[0].get("insertText") == "make(${1:x}, ${2:y})" and mk[0].get("insertTextFormat") == 2, mk
l, ch = cfind(comp_text, "int b = SQU", 11)
items = citems(cc.request("textDocument/completion", pos(curi, l, ch)))
sq = [x for x in items if x["label"] == "SQUARE"]
assert sq and sq[0].get("insertText") == "SQUARE(${1:x})" and sq[0].get("insertTextFormat") == 2, sq
l, ch = cfind(inc_text, "#include <st", len("#include <st"))
hlabels = {x["label"] for x in citems(cc.request("textDocument/completion", pos(iuri, l, ch)))}
assert "stdio.h" in hlabels and "stdlib.h" in hlabels, hlabels
l, ch = cfind(inc_text, '#include "', len('#include "'))
hlabels = {x["label"] for x in citems(cc.request("textDocument/completion", pos(iuri, l, ch)))}
assert "hdr.h" in hlabels and "stdio.h" in hlabels, hlabels
# General completion after empty/partial identifier includes keywords and typedefs.
tmp_uri = "file://" + cws + "/general.c"
tmp_text = "#include \"hdr.h\"\nvoid g(void) {\n    Point p;\n    \n}\n"
open_doc(cc, tmp_uri, tmp_text, language="c")
l, ch = cfind(tmp_text, "    \n", 4) if False else (3, 4)
glabels = {x["label"] for x in citems(cc.request("textDocument/completion", pos(tmp_uri, 3, 4)))}
assert "Point" in glabels and "ulong" in glabels and "size_t" in glabels and "return" in glabels, (len(glabels), list(glabels)[:20])

# Signature help: user functions, active parameter, builtins, overloads, member pointers.
l, ch = cfind(src_text, "int total = add(r.tl.x, ", len("int total = add(r.tl.x, "))
sig = cc.request("textDocument/signatureHelp", pos(suri, l, ch))
assert sig["signatures"][0]["label"] == "int add(int a, int b)", sig
assert [p["label"] for p in sig["signatures"][0]["parameters"]] == ["int a", "int b"], sig
assert sig["activeParameter"] == 1, sig
l, ch = cfind(src_text, 'printf("%d %d", ', len('printf("%d %d", '))
sig = cc.request("textDocument/signatureHelp", pos(suri, l, ch))
assert "int printf(const char *format, ...)" in sig["signatures"][0]["label"], sig
assert sig["activeParameter"] == 1, sig
l, ch = cfind(hdr_text, "int over(int a, int b);", len("int over(int a, "))
sig = cc.request("textDocument/signatureHelp", pos(huri, l, ch))
labels = {s["label"] for s in sig["signatures"]}
assert "int over(int a)" in labels and "int over(int a, int b)" in labels, sig
assert sig["signatures"][sig["activeSignature"]]["label"] == "int over(int a, int b)" and sig["activeParameter"] == 1, sig
l, ch = cfind(src_text, "o.op(3, ", len("o.op(3, "))
sig = cc.request("textDocument/signatureHelp", pos(suri, l, ch))
assert "int (*op)(int, int)" in sig["signatures"][0]["label"] and sig["activeParameter"] == 1, sig

# Cross-document definition/declaration/implementation/typeDefinition/hover.
l, ch = cfind(src_text, "add(r.tl.x", 1)
d = cc.request("textDocument/definition", pos(suri, l, ch))
assert d["uri"] == suri and d["range"]["start"]["line"] == cfind(src_text, "int add(int a, int b) {")[0], d
d = cc.request("textDocument/declaration", pos(suri, l, ch))
assert d["uri"] == huri and d["range"]["start"]["line"] == cfind(hdr_text, "int add(int a, int b);")[0], d
l2, ch2 = cfind(hdr_text, "int add(int a, int b);", 4)
imp = cc.request("textDocument/implementation", pos(huri, l2, ch2))
assert any(x["uri"] == suri and x["range"]["start"]["line"] == cfind(src_text, "int add(int a, int b) {")[0] for x in imp), imp
l, ch = cfind(src_text, "Point p = make", 1)
td = cc.request("textDocument/typeDefinition", pos(suri, l, ch))
assert td["uri"] == huri and td["range"]["start"]["line"] == cfind(hdr_text, "typedef struct { int x;")[0], td
l, ch = cfind(src_text, "r.tl = p", 2)
td = cc.request("textDocument/typeDefinition", pos(suri, l, ch))
assert td["uri"] == huri and td["range"]["start"]["line"] == cfind(hdr_text, "typedef struct { int x;")[0], td
l, ch = cfind(src_text, "p.x = x", 2)
d = cc.request("textDocument/definition", pos(suri, l, ch))
assert d["uri"] == huri and d["range"]["start"]["line"] == cfind(hdr_text, "typedef struct { int x;")[0], d
l, ch = cfind(src_text, "add(r.tl.x", 1)
hv = cc.request("textDocument/hover", pos(suri, l, ch))["contents"]["value"]
assert "int add(int a, int b)" in hv and "fun add" in hv, hv
l, ch = cfind(src_text, '#include "hdr.h"', 3)
dl = cc.request("textDocument/definition", pos(suri, l, ch))
assert dl["uri"] == huri and dl["range"]["start"]["line"] == 0, dl

# References, highlights, rename, prepareRename (including cross-document and scopes).
l, ch = cfind(src_text, "add(r.tl.x", 1)
refs = cc.request("textDocument/references", dict(pos(suri, l, ch), context={"includeDeclaration": True}))
assert {r["uri"] for r in refs} == {huri, suri} and len(refs) >= 3, refs
refs_nod = cc.request("textDocument/references", dict(pos(suri, l, ch), context={"includeDeclaration": False}))
assert refs_nod and all(r["uri"] == suri for r in refs_nod) and len(refs_nod) == 1, refs_nod
l, ch = cfind(src_text, "total = total + 1", 0)
hl = cc.request("textDocument/documentHighlight", pos(suri, l, ch))
hkinds = {h["kind"] for h in hl}
assert 3 in hkinds and 2 in hkinds and hkinds <= {1, 2, 3}, hl
pred = cc.request("textDocument/prepareRename", pos(suri, l, ch))
assert pred["placeholder"] == "total" and "range" in pred, pred
l2, ch2 = cfind(src_text, "if (total > 0)", 1)
assert cc.request("textDocument/prepareRename", pos(suri, l2, ch2)) is None
ren = cc.request("textDocument/rename", dict(pos(suri, l, ch), newName="tot"))
assert set(ren["changes"]) == {suri} and all(e["newText"] == "tot" for e in ren["changes"][suri]), ren
assert cc.request("textDocument/rename", dict(pos(suri, l, ch), newName="int")) is None
l, ch = cfind(src_text, "r.tl.x = SQUARE", 5)
assert cc.request("textDocument/prepareRename", pos(suri, l, ch))["placeholder"] == "x"
renf = cc.request("textDocument/rename", dict(pos(suri, l, ch), newName="xx"))
assert {huri, suri} <= set(renf["changes"]) and all(e["newText"] == "xx" for v in renf["changes"].values() for e in v), renf
l, ch = cfind(src_text, "SQUARE(p.x)", 1)
renm = cc.request("textDocument/rename", dict(pos(suri, l, ch), newName="SQ"))
assert {huri, suri} <= set(renm["changes"]) and all(e["newText"] == "SQ" for v in renm["changes"].values() for e in v), renm
l, ch = cfind(src_text, "Point p = make", 1)
rent = cc.request("textDocument/rename", dict(pos(suri, l, ch), newName="Pt"))
assert {huri, suri} <= set(rent["changes"]) and all(e["newText"] == "Pt" for v in rent["changes"].values() for e in v), rent

# Folding ranges: preprocessor block, brace blocks, multiline comment.
folds = cc.request("textDocument/foldingRange", {"textDocument": {"uri": huri}})
assert any(f["startLine"] == 0 and f["endLine"] >= cfind(hdr_text, "#endif")[0] for f in folds), folds
folds = cc.request("textDocument/foldingRange", {"textDocument": {"uri": suri}})
assert any(f["startLine"] <= cfind(src_text, "int main(void)")[0] <= f["endLine"] for f in folds), folds
folds = cc.request("textDocument/foldingRange", {"textDocument": {"uri": muri}})
assert any(f.get("kind") == "comment" and f["startLine"] == 0 and f["endLine"] >= 1 for f in folds), folds

# Document links for local includes.
links = cc.request("textDocument/documentLink", {"textDocument": {"uri": suri}})
assert any(x["target"] == huri for x in links), links

# Formatting and range formatting.
fmt_edits = cc.request("textDocument/formatting", {
    "textDocument": {"uri": furi}, "options": {"tabSize": 4, "insertSpaces": True}})
assert isinstance(fmt_edits, list) and len(fmt_edits) >= 1, fmt_edits
assert "int main(void) {\n    int x = 1;" in fmt_edits[0]["newText"], fmt_edits[0]["newText"]
rf = cc.request("textDocument/rangeFormatting", {
    "textDocument": {"uri": furi},
    "range": {"start": {"line": 1, "character": 0}, "end": {"line": 2, "character": 0}},
    "options": {"tabSize": 4, "insertSpaces": True}})
assert isinstance(rf, list) and len(rf) >= 1 and "int x = 1;" in rf[0]["newText"], rf
ok_edits = cc.request("textDocument/formatting", {
    "textDocument": {"uri": ouri}, "options": {"tabSize": 4, "insertSpaces": True}})
assert isinstance(ok_edits, list) and ok_edits == [], ok_edits

# Semantic tokens full/range and kinds, including multiline comments.
full_t = cc.request("textDocument/semanticTokens/full", {"textDocument": {"uri": suri}})
data = ctoks(full_t)
assert len(data) > 0 and len(data) % 5 == 0
kinds = set(data[3::5])
assert {1, 3, 5, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17} <= kinds, kinds
rdata = ctoks(cc.request("textDocument/semanticTokens/range", {
    "textDocument": {"uri": suri},
    "range": {"start": {"line": 0, "character": 0}, "end": {"line": 5, "character": 0}}}))
assert 0 < len(rdata) <= len(data) and len(rdata) % 5 == 0, len(rdata)
mdata = ctoks(cc.request("textDocument/semanticTokens/full", {"textDocument": {"uri": muri}}))
row = 0
for i in range(0, len(mdata), 5):
    dl = mdata[i]
    assert dl >= 0, mdata
    row += dl
assert 14 in mdata[3::5], mdata

# Code actions: synthetic diagnostics and real csem diagnostics.
diags = [
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown member 'zz' in 'Point'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown variable 'totl'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown function 'prntf'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown function 'printf'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown function 'strlen'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown function 'sqrt'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown function 'malloc'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown type 'uint32_t'"},
    {"range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
     "severity": 1, "source": "csem", "message": "unknown type 'bool'"},
]
acts = cc.request("textDocument/codeAction", {
    "textDocument": {"uri": suri},
    "range": {"start": {"line": 17, "character": 8}, "end": {"line": 17, "character": 12}},
    "context": {"diagnostics": diags}})
titles = {a.get("title", "") for a in acts}
assert any(t.startswith("Replace 'zz' with '") for t in titles), titles
assert "Replace 'totl' with 'total'" in titles, titles
assert "Replace 'prntf' with 'printf'" in titles, titles
for header in ("stdio.h", "stdlib.h", "string.h", "math.h", "stdint.h", "stdbool.h"):
    assert "Add #include <" + header + ">" in titles, (header, titles)
assert any(a.get("edit", {}).get("changes", {}).get(suri) for a in acts), acts
real_acts = cc.request("textDocument/codeAction", {
    "textDocument": {"uri": buri},
    "range": {"start": {"line": 3, "character": 6}, "end": {"line": 3, "character": 8}},
    "context": {"diagnostics": []}})
assert any(a.get("title", "").startswith("Replace 'xx' with 'x'") for a in real_acts), real_acts

# Workspace symbols and workspace diagnostics include C documents.
wsyms = cc.request("workspace/symbol", {"query": "Point"})
assert any(s["name"] == "Point" and s["kind"] == 23 and s["location"]["uri"] == huri for s in wsyms), wsyms[:10]
wsyms = cc.request("workspace/symbol", {"query": "make"})
assert any(s["name"] == "make" and s["location"]["uri"] == suri for s in wsyms), wsyms[:10]
wdiag = cc.request("workspace/diagnostic", {})
assert any(it["uri"] in (suri, buri) and "diagnostics" in it for it in wdiag.get("items", [])), wdiag

# Call hierarchy, type hierarchy, selectionRange, inlayHint.
l, ch = cfind(src_text, "int add(int a, int b) {", 4)
chitem = cc.request("textDocument/prepareCallHierarchy", pos(suri, l, ch))
assert len(chitem) == 1 and chitem[0]["name"] == "add" and chitem[0]["kind"] == 12, chitem
inc = cc.request("callHierarchy/incomingCalls", {"item": chitem[0]})
assert any(c["from"]["name"] == "main" and c["fromRanges"] for c in inc), inc
l, ch = cfind(src_text, "int main(void) {", 4)
mitem = cc.request("textDocument/prepareCallHierarchy", pos(suri, l, ch))
outg = cc.request("callHierarchy/outgoingCalls", {"item": mitem[0]})
assert {"add", "make"} <= {c["to"]["name"] for c in outg}, outg
l, ch = cfind(hdr_text, "Point;", 0)
th = cc.request("textDocument/prepareTypeHierarchy", pos(huri, l, ch))
assert len(th) == 1 and th[0]["name"] == "Point" and th[0]["kind"] == 23, th
assert cc.request("typeHierarchy/supertypes", {"item": th[0]}) == []
assert cc.request("typeHierarchy/subtypes", {"item": th[0]}) == []
l, ch = cfind(src_text, "total = total + 1", 2)
sr = cc.request("textDocument/selectionRange", {"textDocument": {"uri": suri},
                                               "positions": [{"line": l, "character": ch}]})
assert isinstance(sr, list) and len(sr) == 1
chain = []
node = sr[0]
while node is not None:
    chain.append(node["range"])
    node = node.get("parent")
assert len(chain) >= 3, chain
assert chain[0]["start"]["line"] == l and chain[-1]["start"]["line"] == 0 and chain[-1]["start"]["character"] == 0, chain
hi = cc.request("textDocument/inlayHint", {"textDocument": {"uri": suri},
    "range": {"start": {"line": cfind(src_text, "int total = add(r.tl.x, make(1,2).y);")[0], "character": 0},
              "end": {"line": cfind(src_text, "int total = add(r.tl.x, make(1,2).y);")[0], "character": 100}}})
hlabels = {h["label"] for h in hi}
assert {"a:", "b:", "x:", "y:"} <= hlabels, hi
assert all(h.get("kind") == 2 and h.get("paddingRight") is True for h in hi), hi

cc.stop()
shutil.rmtree(cws, ignore_errors=True)

# ---- C++ scoped language support ------------------------------------------
cppws = "/tmp/sinter-lsp-cpp-ws-test"
shutil.rmtree(cppws, ignore_errors=True)
os.makedirs(cppws)
hpp_text = (
    '#ifndef TYPES_HPP\n'
    '#define TYPES_HPP\n'
    '#define CPP_USED_MACRO 7\n'
    'namespace Ns {\n'
    'namespace Inner {\n'
    'struct Point {\n'
    '    int px;\n'
    '    int py;\n'
    '};\n'
    'class Base {\n'
    'public:\n'
    '    int baseField;\n'
    '    int baseMethod(int v) const;\n'
    '};\n'
    'class Other {\n'
    'public:\n'
    '    int x;\n'
    '    int get() const { return x; }\n'
    '};\n'
    'class Widget : public Base {\n'
    'public:\n'
    '    int x;\n'
    '    Widget(int a);\n'
    '    ~Widget();\n'
    '    int area() const;\n'
    '    int value(int scale) const {\n'
    '        int tmp = this->x;\n'
    '        int hidden = 1;\n'
    '        {\n'
    '            int tmp = 2;\n'
    '            hidden = tmp;\n'
    '        }\n'
    '        return tmp + hidden + baseField + scale;\n'
    '    }\n'
    '    int value(int scale, int bias) const { return scale + bias; }\n'
    '    static int total;\n'
    'protected:\n'
    '    int protField;\n'
    'private:\n'
    '    int secretField;\n'
    '    int secretMethod() { return secretField; }\n'
    '    void declaredOnly();\n'
    '};\n'
    'Widget::Widget(int a) { this->x = a; }\n'
    'Widget::~Widget() { }\n'
    'int Widget::area() const { return this->x + baseField; }\n'
    'int Base::baseMethod(int v) const { return v; }\n'
    'int Widget::total = 0;\n'
    'enum class Mode { Off, On };\n'
    'int add(int a, int b) { return a + b; }\n'
    '}\n'
    '}\n'
    '#endif\n'
)
maincpp_text = (
    '#include "types.hpp"\n'
    'int main() {\n'
    '    Ns::Inner::Widget w(3);\n'
    '    Ns::Inner::Base *bp = &w;\n'
    '    Ns::Inner::Point pt;\n'
    '    pt.px = w.value(2);\n'
    '    pt.py = bp->baseMethod(1);\n'
    '    pt.px = w.value(2, 3);\n'
    '    Ns::Inner::Mode m = Ns::Inner::Mode::On;\n'
    '    int r = Ns::Inner::add(pt.px, pt.py) + w.x + Ns::Inner::Widget::total + CPP_USED_MACRO;\n'
    '    return r + static_cast<int>(m);\n'
    '}\n'
)
with open(os.path.join(cppws, "types.hpp"), "w") as f:
    f.write(hpp_text)
with open(os.path.join(cppws, "main.cpp"), "w") as f:
    f.write(maincpp_text)

hpp_uri = "file://" + cppws + "/types.hpp"
maincpp_uri = "file://" + cppws + "/main.cpp"
cppc = Client()
cppc.request("initialize", {"processId": None, "rootUri": "file://" + cppws, "capabilities": {}})
cpp_open = open_doc(cppc, maincpp_uri, maincpp_text, language="cpp")
assert cpp_open["params"]["diagnostics"] == [], cpp_open["params"]["diagnostics"]
h_open = open_doc(cppc, hpp_uri, hpp_text, language="cpp")

def cpp_find(text, needle, offset=0, occurrence=0):
    seen = 0
    for li, line in enumerate(text.splitlines()):
        st = 0
        while True:
            j = line.find(needle, st)
            if j < 0:
                break
            if seen == occurrence:
                return li, j + offset
            seen += 1
            st = j + 1
    raise AssertionError("missing " + needle)

def cpp_cursor(text, prefix, occurrence=0):
    return cpp_find(text, prefix, len(prefix), occurrence)

# Cross-document C++ declaration/definition/hover for classes, enums and members.
l, ch = cpp_find(maincpp_text, "w.value(2)", 2)
def_cpp = cppc.request("textDocument/definition", pos(maincpp_uri, l, ch))
assert def_cpp["uri"] == hpp_uri and "int value(int scale) const" in hpp_text.splitlines()[def_cpp["range"]["start"]["line"]], def_cpp
l, ch = cpp_find(maincpp_text, "bp->baseMethod(1)", 4)
def_cpp = cppc.request("textDocument/definition", pos(maincpp_uri, l, ch))
assert def_cpp["uri"] == hpp_uri and "int Base::baseMethod" in hpp_text.splitlines()[def_cpp["range"]["start"]["line"]], def_cpp
decl_cpp = cppc.request("textDocument/declaration", pos(maincpp_uri, l, ch))
assert decl_cpp["uri"] == hpp_uri and "int baseMethod(int v) const;" in hpp_text.splitlines()[decl_cpp["range"]["start"]["line"]], decl_cpp
l, ch = cpp_find(maincpp_text, "pt.px = w.value(2)", 3)
h = cppc.request("textDocument/hover", pos(maincpp_uri, l, ch))["contents"]["value"]
assert "int px" in h and "Field of `Ns::Inner::Point`" in h, h
d = cppc.request("textDocument/definition", pos(maincpp_uri, l, ch))
assert d["uri"] == hpp_uri and d["range"]["start"]["line"] == cpp_find(hpp_text, "int px;")[0], d
l, ch = cpp_find(maincpp_text, "Mode::On", 6)
h = cppc.request("textDocument/hover", pos(maincpp_uri, l, ch))["contents"]["value"]
assert "Enumerator of `enum Ns::Inner::Mode`" in h, h
d = cppc.request("textDocument/definition", pos(maincpp_uri, l, ch))
assert d["uri"] == hpp_uri and d["range"]["start"]["line"] == cpp_find(hpp_text, "enum class Mode")[0], d
l, ch = cpp_find(maincpp_text, "Widget::total", 8)
d = cppc.request("textDocument/definition", pos(maincpp_uri, l, ch))
assert d["uri"] == hpp_uri and "int Widget::total" in hpp_text.splitlines()[d["range"]["start"]["line"]], d
decl_t = cppc.request("textDocument/declaration", pos(maincpp_uri, l, ch))
assert decl_t["uri"] == hpp_uri and "static int total;" in hpp_text.splitlines()[decl_t["range"]["start"]["line"]], decl_t
h = cppc.request("textDocument/hover", pos(maincpp_uri, l, ch))["contents"]["value"]
assert "Field of `Ns::Inner::Widget`" in h, h
l, ch = cpp_find(maincpp_text, "Inner::add", 7)
d = cppc.request("textDocument/definition", pos(maincpp_uri, l, ch))
assert d["uri"] == hpp_uri and "int add(int a, int b)" in hpp_text.splitlines()[d["range"]["start"]["line"]], d
h = cppc.request("textDocument/hover", pos(maincpp_uri, l, ch))["contents"]["value"]
assert "int add(int a, int b)" in h, h

# this-> and member chains resolve to the right class/field/method.
l, ch = cpp_find(hpp_text, "this->x", 6)
h = cppc.request("textDocument/hover", pos(hpp_uri, l, ch))["contents"]["value"]
assert "int x" in h and "Field of `Ns::Inner::Widget`" in h, h
l, ch = cpp_find(hpp_text, "return this->x + baseField", 13)
d = cppc.request("textDocument/definition", pos(hpp_uri, l, ch))
assert d["uri"] == hpp_uri and hpp_text.splitlines()[d["range"]["start"]["line"]].strip() == "int x;", d
l, ch = cpp_find(hpp_text, "return this->x + baseField", 17)
d = cppc.request("textDocument/definition", pos(hpp_uri, l, ch))
assert d["uri"] == hpp_uri and "int baseField;" in hpp_text.splitlines()[d["range"]["start"]["line"]], d

# Scope-aware local shadowing resolves to the inner vs outer declaration.
l, ch = cpp_find(hpp_text, "hidden = tmp;", 9)
d = cppc.request("textDocument/definition", pos(hpp_uri, l, ch))
inner_tmp_line = cpp_find(hpp_text, "int tmp = 2;")[0]
outer_tmp_line = cpp_find(hpp_text, "int tmp = this->x;")[0]
assert d["uri"] == hpp_uri and d["range"]["start"]["line"] == inner_tmp_line, (d, inner_tmp_line)
l, ch = cpp_find(hpp_text, "return tmp + hidden", 7)
d = cppc.request("textDocument/definition", pos(hpp_uri, l, ch))
assert d["uri"] == hpp_uri and d["range"]["start"]["line"] == outer_tmp_line, (d, outer_tmp_line)

# Hierarchical document symbols and scoped workspace symbols.
dsyms = cppc.request("textDocument/documentSymbol", {"textDocument": {"uri": hpp_uri}})
ns_sym = next(s for s in dsyms if s["name"] == "Ns")
assert ns_sym["kind"] == 3, ns_sym
inner_sym = next(s for s in ns_sym.get("children", []) if s["name"] == "Inner")
assert inner_sym["kind"] == 3, inner_sym
widget_sym = next(s for s in inner_sym.get("children", []) if s["name"] == "Widget")
assert widget_sym["kind"] == 5, widget_sym
wchild = {c["name"]: c for c in widget_sym.get("children", [])}
assert wchild["x"]["kind"] == 8 and wchild["Widget"]["kind"] == 9, wchild
assert wchild["area"]["kind"] == 6 and wchild["value"]["kind"] == 6, wchild
assert wchild["total"]["kind"] == 8, wchild
mode_sym = next(s for s in inner_sym.get("children", []) if s["name"] == "Mode")
assert mode_sym["kind"] == 10 and {c["name"] for c in mode_sym.get("children", [])} >= {"Off", "On"}, mode_sym
wsyms = cppc.request("workspace/symbol", {"query": "Ns::Inner::Widget"})
assert any(s["name"] == "Widget" and s["kind"] == 5 and s["containerName"] == "Ns::Inner" for s in wsyms), wsyms[:10]

# References and rename stay inside the owning scope (Other::x is untouched).
l, ch = cpp_find(maincpp_text, "w.x", 2)
refs = cppc.request("textDocument/references", dict(pos(maincpp_uri, l, ch), context={"includeDeclaration": True}))
other_x_line = cpp_find(hpp_text, "int x;", 0, 0)[0]
widget_x_line = cpp_find(hpp_text, "int x;", 0, 1)[0]
other_get_line = cpp_find(hpp_text, "return x;", 0, 0)[0]
ref_lines = {(r["uri"], r["range"]["start"]["line"]) for r in refs}
assert (hpp_uri, widget_x_line) in ref_lines and (maincpp_uri, l) in ref_lines, refs
assert (hpp_uri, other_x_line) not in ref_lines and (hpp_uri, other_get_line) not in ref_lines, refs
ren = cppc.request("textDocument/rename", dict(pos(maincpp_uri, l, ch), newName="wx"))
assert set(ren["changes"]) == {hpp_uri, maincpp_uri}, ren
for uri_k, edits in ren["changes"].items():
    for e in edits:
        assert e["newText"] == "wx", e
        line_no = e["range"]["start"]["line"]
        text_src = hpp_text if uri_k == hpp_uri else maincpp_text
        assert line_no not in (other_x_line, other_get_line), (uri_k, line_no)
# Method references include declarations, out-of-line defs and calls by scope/overload.
l, ch = cpp_find(maincpp_text, "bp->baseMethod(1)", 4)
refs = cppc.request("textDocument/references", dict(pos(maincpp_uri, l, ch), context={"includeDeclaration": True}))
ref_lines = {r["range"]["start"]["line"] for r in refs if r["uri"] == hpp_uri}
assert cpp_find(hpp_text, "int baseMethod(int v) const;")[0] in ref_lines, refs
assert cpp_find(hpp_text, "int Base::baseMethod")[0] in ref_lines, refs

# Scoped completion: public + inherited members for objects, private members inside,
# namespace/type/enumerator members after `::`.
l, ch = cpp_find(maincpp_text, "w.value(2)", 2)
items = citems(cppc.request("textDocument/completion", pos(maincpp_uri, l, ch)))
labels = {x["label"] for x in items}
assert {"x", "area", "value", "total", "baseField", "baseMethod"} <= labels, labels
assert not ({"secretField", "secretMethod", "protField", "declaredOnly"} & labels), labels
l, ch = cpp_find(hpp_text, "int tmp = this->x;", len("int tmp = this->"))
items = citems(cppc.request("textDocument/completion", pos(hpp_uri, l, ch)))
labels = {x["label"] for x in items}
assert {"x", "secretField", "secretMethod", "protField", "baseField", "baseMethod", "area", "value"} <= labels, labels
l, ch = cpp_cursor(maincpp_text, "Ns::Inner::")
items = citems(cppc.request("textDocument/completion", pos(maincpp_uri, l, ch)))
labels = {x["label"] for x in items}
assert {"Point", "Base", "Widget", "Mode", "add"} <= labels, labels
assert "main" not in labels, labels
l, ch = cpp_cursor(maincpp_text, "Ns::Inner::Widget::")
items = citems(cppc.request("textDocument/completion", pos(maincpp_uri, l, ch)))
labels = {x["label"] for x in items}
assert "total" in labels and "secretField" not in labels, labels
l, ch = cpp_cursor(maincpp_text, "Ns::Inner::Mode m = Ns::Inner::Mode::")
items = citems(cppc.request("textDocument/completion", pos(maincpp_uri, l, ch)))
labels = {x["label"] for x in items}
assert {"Off", "On"} <= labels, labels

# Signature help for C++ overloads, methods, namespace functions and constructors.
l, ch = cpp_find(maincpp_text, "w.value(2, 3)", 11)
sig = cppc.request("textDocument/signatureHelp", pos(maincpp_uri, l, ch))
sig_labels = {s["label"] for s in sig["signatures"]}
assert "int value(int scale) const" in sig_labels and "int value(int scale, int bias) const" in sig_labels, sig
assert sig["signatures"][sig["activeSignature"]]["label"] == "int value(int scale, int bias) const", sig
assert sig["activeParameter"] == 1, sig
l, ch = cpp_find(maincpp_text, "bp->baseMethod(1)", len("bp->baseMethod("))
sig = cppc.request("textDocument/signatureHelp", pos(maincpp_uri, l, ch))
assert sig["signatures"][0]["label"] == "int baseMethod(int v) const", sig
l, ch = cpp_find(maincpp_text, "Ns::Inner::add(pt.px", len("Ns::Inner::add("))
sig = cppc.request("textDocument/signatureHelp", pos(maincpp_uri, l, ch))
assert sig["signatures"][0]["label"] == "int add(int a, int b)", sig
l, ch = cpp_find(maincpp_text, "Ns::Inner::Widget w(3)", len("Ns::Inner::Widget w("))
sig = cppc.request("textDocument/signatureHelp", pos(maincpp_uri, l, ch))
assert sig["signatures"][0]["label"] == "Widget(int a)", sig

# Type hierarchy follows C++ base lists.
l, ch = cpp_find(hpp_text, "class Widget : public Base", 8)
th = cppc.request("textDocument/prepareTypeHierarchy", pos(hpp_uri, l, ch))
assert len(th) == 1 and th[0]["name"] == "Widget" and th[0]["kind"] == 5, th
sup = cppc.request("typeHierarchy/supertypes", {"item": th[0]})
assert any(s["name"] == "Base" and s["kind"] == 5 for s in sup), sup
l, ch = cpp_find(hpp_text, "class Base {", 8)
thb = cppc.request("textDocument/prepareTypeHierarchy", pos(hpp_uri, l, ch))
subs = cppc.request("typeHierarchy/subtypes", {"item": thb[0]})
assert any(s["name"] == "Widget" for s in subs), subs

# Semantic tokens cover C++ namespace/class/method scopes.
st_res = cppc.request("textDocument/semanticTokens/full", {"textDocument": {"uri": maincpp_uri}})
st = ctoks(st_res)
assert st and len(st) % 5 == 0, len(st)
st_kinds = set(st[3::5])
assert 0 in st_kinds and 2 in st_kinds and 12 in st_kinds, st_kinds

# ---- unused symbol diagnostics and quick fixes ----------------------------
h_diags = h_open["params"]["diagnostics"]
h_codes = sorted((d.get("code"), d.get("message")) for d in h_diags)
assert h_codes == [("unused-function", "unused function 'declaredOnly'"),
                   ("unused-function", "unused function 'secretMethod'")], h_diags
h_pull = cppc.request("textDocument/diagnostic", {"textDocument": {"uri": hpp_uri}})
assert sorted((d.get("code"), d.get("message")) for d in h_pull["diagnostics"]) == h_codes, h_pull
h_acts = cppc.request("textDocument/codeAction", {
    "textDocument": {"uri": hpp_uri},
    "range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}},
    "context": {"diagnostics": h_diags}})
h_titles = {a.get("title", "") for a in h_acts}
assert "Remove unused function 'secretMethod'" in h_titles, h_titles
assert "Remove unused function 'declaredOnly'" in h_titles, h_titles
assert all(a.get("kind") == "quickfix" for a in h_acts), h_acts
assert all(a.get("edit", {}).get("changes", {}).get(hpp_uri) for a in h_acts), h_acts

def cpp_apply_edits(text, edits):
    def offs(line, char):
        ls = text.split("\n")
        o = 0
        for i in range(line):
            o += len(ls[i]) + 1
        return o + char
    arr = []
    for e in edits:
        s0 = e["range"]["start"]
        e0 = e["range"]["end"]
        arr.append((offs(s0["line"], s0["character"]), offs(e0["line"], e0["character"]), e["newText"]))
    arr.sort(reverse=True)
    for a0, b0, nt in arr:
        text = text[:a0] + nt + text[b0:]
    return text

# C++ fixture with all five unused diagnostic categories.
unused_cpp = (
    '#define CPP_UNUSED_MACRO 11\n'
    'static int cppUnusedFn(int deadParam, int liveParam) {\n'
    '    int deadVar = 1;\n'
    '    return liveParam + 2;\n'
    '}\n'
    'int cppUnusedGlobal = 5;\n'
    'class UnusedBox {\n'
    'public:\n'
    '    int v;\n'
    '    UnusedBox(int x) : v(x) {}\n'
    '};\n'
    'int cppEntry() {\n'
    '    UnusedBox b(1);\n'
    '    return b.v;\n'
    '}\n'
)
unused_cpp_uri = "file://" + cppws + "/unused.cpp"
u_open = open_doc(cppc, unused_cpp_uri, unused_cpp, language="cpp")
u_diags = u_open["params"]["diagnostics"]
u_pairs = sorted((d.get("code"), d.get("message")) for d in u_diags)
assert u_pairs == [
    ("unused-function", "unused function 'cppUnusedFn'"),
    ("unused-global", "unused global 'cppUnusedGlobal'"),
    ("unused-macro", "unused macro 'CPP_UNUSED_MACRO'"),
    ("unused-parameter", "unused parameter 'deadParam'"),
    ("unused-variable", "unused variable 'deadVar'"),
], u_diags
u_pull = cppc.request("textDocument/diagnostic", {"textDocument": {"uri": unused_cpp_uri}})
assert sorted((d.get("code"), d.get("message")) for d in u_pull["diagnostics"]) == u_pairs, u_pull
u_acts = cppc.request("textDocument/codeAction", {
    "textDocument": {"uri": unused_cpp_uri},
    "range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}},
    "context": {"diagnostics": u_diags}})
u_titles = sorted(a.get("title", "") for a in u_acts if a.get("title", "").startswith("Remove unused "))
assert u_titles == sorted([
    "Remove unused function 'cppUnusedFn'",
    "Remove unused global 'cppUnusedGlobal'",
    "Remove unused macro 'CPP_UNUSED_MACRO'",
    "Remove unused parameter 'deadParam'",
    "Remove unused variable 'deadVar'",
]), u_titles
for a in u_acts:
    if not a.get("title", "").startswith("Remove unused "):
        continue
    assert a.get("kind") == "quickfix", a
    edits = a.get("edit", {}).get("changes", {}).get(unused_cpp_uri, [])
    assert edits, a
# Parameter quick fix removes the parameter (not just a token) and silences it.
param_act = next(a for a in u_acts if a.get("title") == "Remove unused parameter 'deadParam'")
new_cpp = cpp_apply_edits(unused_cpp, param_act["edit"]["changes"][unused_cpp_uri])
assert "static int cppUnusedFn(int liveParam) {" in new_cpp, new_cpp
# Code action also works with a synthetic context diagnostic (code/message only)
# and when no context diagnostics are supplied.
synth_acts = cppc.request("textDocument/codeAction", {
    "textDocument": {"uri": unused_cpp_uri},
    "range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}},
    "context": {"diagnostics": [
        {"code": "unused-variable", "message": "unused variable 'deadVar'",
         "range": {"start": {"line": 2, "character": 8}, "end": {"line": 2, "character": 15}}}]}})
assert any(a.get("title") == "Remove unused variable 'deadVar'" for a in synth_acts), synth_acts
empty_acts = cppc.request("textDocument/codeAction", {
    "textDocument": {"uri": unused_cpp_uri},
    "range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}},
    "context": {"diagnostics": []}})
assert any(a.get("title") == "Remove unused variable 'deadVar'" for a in empty_acts), empty_acts
# Removing the unused variable statement line cleans the source.
var_act = next(a for a in u_acts if a.get("title") == "Remove unused variable 'deadVar'")
new_cpp_v = cpp_apply_edits(unused_cpp, var_act["edit"]["changes"][unused_cpp_uri])
assert "deadVar" not in new_cpp_v, new_cpp_v

# C unused diagnostics and quick fixes use the same path.
unused_c = (
    '#define C_UNUSED_MACRO 1\n'
    'static int c_unused_fn(int dead_c, int live_c) {\n'
    '    int dead_c_var = 1;\n'
    '    return live_c;\n'
    '}\n'
    'int c_unused_global = 2;\n'
    'int main(void) { return 0; }\n'
)
unused_c_uri = "file://" + cppws + "/unused.c"
uc_open = open_doc(cppc, unused_c_uri, unused_c, language="c")
uc_diags = uc_open["params"]["diagnostics"]
uc_pairs = sorted((d.get("code"), d.get("message")) for d in uc_diags)
assert uc_pairs == [
    ("unused-function", "unused function 'c_unused_fn'"),
    ("unused-global", "unused global 'c_unused_global'"),
    ("unused-macro", "unused macro 'C_UNUSED_MACRO'"),
    ("unused-parameter", "unused parameter 'dead_c'"),
    ("unused-variable", "unused variable 'dead_c_var'"),
], uc_diags
uc_acts = cppc.request("textDocument/codeAction", {
    "textDocument": {"uri": unused_c_uri},
    "range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}},
    "context": {"diagnostics": uc_diags}})
uc_titles = sorted(a.get("title", "") for a in uc_acts if a.get("title", "").startswith("Remove unused "))
assert uc_titles == sorted([
    "Remove unused function 'c_unused_fn'",
    "Remove unused global 'c_unused_global'",
    "Remove unused macro 'C_UNUSED_MACRO'",
    "Remove unused parameter 'dead_c'",
    "Remove unused variable 'dead_c_var'",
]), uc_titles
uc_param = next(a for a in uc_acts if a.get("title") == "Remove unused parameter 'dead_c'")
new_c = cpp_apply_edits(unused_c, uc_param["edit"]["changes"][unused_c_uri])
assert "static int c_unused_fn(int live_c) {" in new_c, new_c

# Workspace diagnostics include the unused-symbol diagnostics as well.
wdiag = cppc.request("workspace/diagnostic", {})
by_uri = {it["uri"]: it for it in wdiag.get("items", [])}
assert hpp_uri in by_uri and unused_cpp_uri in by_uri, list(by_uri)[:5]
assert {d.get("code") for d in by_uri[hpp_uri].get("diagnostics", [])} == {"unused-function"}, by_uri[hpp_uri]
assert {"unused-variable", "unused-parameter", "unused-function", "unused-global", "unused-macro"} <= {d.get("code") for d in by_uri[unused_cpp_uri].get("diagnostics", [])}, by_uri[unused_cpp_uri]

cppc.stop()
shutil.rmtree(cppws, ignore_errors=True)

c.stop()
shutil.rmtree(ws, ignore_errors=True)
print("sinter-lsp ok")
PY
