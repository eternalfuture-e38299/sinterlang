#!/bin/sh
# Build the staged self-hosted compiler under src/ and run its core tests.
set -u
SINTER=${1:-${SINTER:-/tmp/cbin/sinter}}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION=$(cat "$ROOT/VERSION")
DEFS="-DSINTER_VERSION_STRING=\"$VERSION\""
WORK=${TMPDIR:-/tmp}/sinter_stage_$$
# Stage artifacts are deterministic for a given source tree, host compiler and
# version.  Sharing the same cache root as check.sh keeps CI disk use bounded;
# the `sinter_stage` namespace prevents collisions with per-case results.
CACHE=${SINTER_TEST_CACHE:-/tmp/sinter_test_cache}
STAGE_JOBS=${SINTER_STAGE_JOBS:-${SINTER_TEST_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}}
case "$SINTER" in /*) ;; *) SINTER="$PWD/$SINTER" ;; esac
[ -x "$SINTER" ] || { echo "error: sinter not executable"; exit 1; }
CC=${CC:-cc}
# Generated C is deterministic, so the object build benefits from a shared C
# compiler cache.  Prefer an explicit CCACHE, then a ccache on PATH.  The
# object/case caches below still work when ccache is absent.
CC_EMIT="$CC"
if command -v "$CC" >/dev/null 2>&1 && command -v ccache >/dev/null 2>&1; then
    CC_EMIT="ccache $CC"
fi
LTO_FLAGS=""
if "$CC" --version 2>/dev/null | grep -qi clang; then
    LTO_FLAGS="-flto=thin"
    # ThinLTO with the system linker needs LLVMgold; use lld when available.
    if command -v ld.lld >/dev/null 2>&1; then LTO_FLAGS="$LTO_FLAGS -fuse-ld=lld"; fi
fi
command -v "$CC" >/dev/null 2>&1 || { echo "skip: $CC not found"; exit 0; }
# The toolchain cases build real CMake projects.  Reuse the same object-cache
# defaults as check.sh; a cache hit is safe because the key covers the
# compiler, flags, source and header contents.  Do not force a generator here:
# existing build directories may already use Makefiles.
if [ -z "${SINTER_NO_CC_CACHE:-}" ] && [ -x "$ROOT/tool/cc_cache.sh" ] && [ -z "${SINTER_CC_LAUNCHER:-}" ]; then
    SINTER_CC_LAUNCHER="$ROOT/tool/cc_cache.sh"
    SINTER_CC_CACHE=${SINTER_CC_CACHE:-/tmp/sinter_cc_cache}
    export SINTER_CC_LAUNCHER SINTER_CC_CACHE
fi
mkdir -p "$WORK"
pass=0; fail=0
note() { printf '%s %s\n' "$1" "$2"; }
generated_digest() {
    # Hash every generated C/H file, not just one representative unit.  Paths
    # are made relative to the output dir so stage2-out and stage3-out compare
    # equal while still covering runtime and header changes.
    ( cd "$1" 2>/dev/null || exit 1
      find . -maxdepth 1 -type f \( -name '*.c' -o -name '*.h' \) -print \
        | LC_ALL=C sort \
        | while IFS= read -r f; do sha256sum "$f"; done \
        | sha256sum | awk '{print $1}' )
}

# Compile every C file emitted by the multi-file code generator.  The
# translation units are independent, so compile them concurrently and link the
# objects.  Only generated C is compiled here; stage2 -> stage3 stays serial.
cc_emitted() {
    d=$1
    exe=$2
    shift 2
    srcs=$(sed -n 's/.*"\${CMAKE_CURRENT_LIST_DIR}\/\([^"]*\.c\)".*/\1/p' "$d/sources.cmake" 2>/dev/null | sed "s|^|$d/|")
    if [ -z "$srcs" ]; then srcs=$(ls "$d"/sinter_*.c 2>/dev/null); fi
    [ -n "$srcs" ] || return 1
    objdir="$d/.obj"
    rm -rf "$objdir"
    mkdir -p "$objdir"
    export CC_EMIT_CC="$CC_EMIT" CC_EMIT_DIR="$d" CC_EMIT_FLAGS="$DEFS $*" CC_EMIT_LTO="$LTO_FLAGS"
    printf '%s\n' $srcs | xargs -P "$STAGE_JOBS" -n 1 sh -c '
        src=$1
        obj="$CC_EMIT_DIR/.obj/$(basename "$src").o"
        # shellcheck disable=SC2086
        # shellcheck disable=SC2086
        $CC_EMIT_CC -std=c99 -O2 $CC_EMIT_LTO -pipe $CC_EMIT_FLAGS "$src" -I "$CC_EMIT_DIR" -c -o "$obj"
    ' sh || return 1
    objs=$(ls "$objdir"/*.o 2>/dev/null)
    [ -n "$objs" ] || return 1
    # shellcheck disable=SC2086
    "$CC" -O2 $LTO_FLAGS -pipe $objs -o "$exe" -lm -pthread
}
if ! ( cd "$ROOT/src/sinter" && "$SINTER" build -j 2 ) >"$WORK/build.log" 2>&1; then
    echo "FAIL build"; tail -30 "$WORK/build.log"; exit 1
fi
BIN="$ROOT/src/sinter/build/cmake/sinter"
if "$BIN" check "$ROOT"/src/libs/syntax/src/*.sinter >"$WORK/check.log" 2>&1; then
    note PASS "syntax --check"
    pass=$((pass+1))
else
    note FAIL "syntax --check"; cat "$WORK/check.log"; fail=$((fail+1))
fi
for src in "$ROOT"/tests/*.sinter; do
    base=$(basename "$src" .sinter)
    [ "$base" = "broken" ] && continue
    exp="$ROOT/tests/expected/$base.txt"
    [ -f "$exp" ] || continue
    if ! "$BIN" compile "$src" -o "$WORK/$base-out" >"$WORK/$base.emit" 2>&1; then
        note FAIL "$base: emit"; fail=$((fail+1)); continue
    fi
    if ! cc_emitted "$WORK/$base-out" "$WORK/$base" >"$WORK/$base.cc" 2>&1; then
        note FAIL "$base: cc"; head -20 "$WORK/$base.cc"; fail=$((fail+1)); continue
    fi
    "$WORK/$base" >"$WORK/$base.out"
    if diff -u "$exp" "$WORK/$base.out" >"$WORK/$base.diff"; then
        note PASS "$base"; pass=$((pass+1))
    else
        note FAIL "$base"; cat "$WORK/$base.diff"; fail=$((fail+1))
    fi
done

# ---------------------------------------------------------------------------
# Self-compilation fixpoint: stage0 (host-built) -> stage1 -> stage2 -> stage3.
# stage2 and stage3 must emit byte-identical C for the compiler's own sources.
# ---------------------------------------------------------------------------
# Cache key: source tree + host compiler + version + CC.  Excludes build/ and
# generated artifacts so a normal incremental edit invalidates deterministically.
if [ -n "$CACHE" ]; then
    STAGE_KEY=$( {
        cat "$ROOT/VERSION"
        sha256sum "$SINTER" 2>/dev/null || true
        printf '%s\n' "$CC"
        # Stage artifacts depend on the compiler sources and the std package
        # only.  Hashing `tests/` and `tools/` (megabytes of fixtures and
        # prebuilt archives) every run made the cache key itself slow.
        find "$ROOT/src" "$ROOT/packages" "$ROOT/VERSION" \
            -type f ! -path '*/build/*' ! -path '*/.git/*' -print0 2>/dev/null \
            | sort -z | xargs -0 sha256sum 2>/dev/null
    } | sha256sum | cut -d' ' -f1 )
    STAGE_CACHE="$CACHE/sinter_stage/$STAGE_KEY"
else
    STAGE_CACHE=""
fi
stage_cache_get() {
    [ -n "$STAGE_CACHE" ] && [ -f "$STAGE_CACHE/full/pass" ] || return 1
    cp -R "$STAGE_CACHE/full/stage1-out" "$WORK/stage1-out" || return 1
    cp -R "$STAGE_CACHE/full/stage2-out" "$WORK/stage2-out" || return 1
    cp -R "$STAGE_CACHE/full/stage3-out" "$WORK/stage3-out" || return 1
    cp "$STAGE_CACHE/full/stage1" "$WORK/stage1" || return 1
    cp "$STAGE_CACHE/full/stage2" "$WORK/stage2" || return 1
    cp "$STAGE_CACHE/full/bootstrap_fib" "$WORK/bootstrap_fib" || return 1
    cp "$STAGE_CACHE/full/bootstrap_fib.out" "$WORK/bootstrap_fib.out" || return 1
    return 0
}
stage_cache_put() {
    [ -n "$STAGE_CACHE" ] || return 0
    mkdir -p "$STAGE_CACHE/full" || return 0
    rm -rf "$STAGE_CACHE/full/stage1-out" "$STAGE_CACHE/full/stage2-out" "$STAGE_CACHE/full/stage3-out"
    cp -R "$WORK/stage1-out" "$STAGE_CACHE/full/stage1-out" || return 0
    cp -R "$WORK/stage2-out" "$STAGE_CACHE/full/stage2-out" || return 0
    cp -R "$WORK/stage3-out" "$STAGE_CACHE/full/stage3-out" || return 0
    cp "$WORK/stage1" "$STAGE_CACHE/full/stage1" || return 0
    cp "$WORK/stage2" "$STAGE_CACHE/full/stage2" || return 0
    cp "$WORK/bootstrap_fib" "$STAGE_CACHE/full/bootstrap_fib" || return 0
    cp "$WORK/bootstrap_fib.out" "$STAGE_CACHE/full/bootstrap_fib.out" || return 0
    : > "$STAGE_CACHE/full/pass"
}

STD_ROOT="$ROOT/packages/std"
STD_SRC="$STD_ROOT/src"
ENTRY="$ROOT/src/sinter/src/main.sinter"
INCS="-I $ROOT/src/libs/syntax/src -I $ROOT/src/libs/sem/src -I $ROOT/src/libs/codegen/src -I $ROOT/src/libs/sfmt/src -I $ROOT/src/libs/sver/src -I $ROOT/src/libs/cfront/src -I $ROOT/src/libs/pkg/src -I $ROOT/src/libs/compiler/src"
if [ -n "$STD_SRC" ]; then
    INCS="$INCS -I $STD_ROOT -I $STD_SRC"
fi

if [ -z "$STD_SRC" ] || [ ! -f "$STD_SRC/std.sinter" ]; then
    note SKIP "self-compile (std package sources not found)"
else
    echo "== self-compile fixpoint =="
    fail_before=$fail
    if stage_cache_get; then
        note PASS "stage0 -> stage1"; pass=$((pass+1))
        note PASS "stage1 -> stage2"; pass=$((pass+1))
        note PASS "stage2/stage3 generated C identical"; pass=$((pass+1))
        if "$WORK/bootstrap_fib" >"$WORK/bootstrap_fib.out" \
            && diff -q "$ROOT/tests/expected/fib.txt" "$WORK/bootstrap_fib.out" >/dev/null; then
            note PASS "stage2 compiles and runs fib"; pass=$((pass+1))
        else
            note FAIL "stage2 compiles and runs fib"; fail=$((fail+1))
        fi
    else
    # shellcheck disable=SC2086
    if ! "$BIN" compile "$ENTRY" -o "$WORK/stage1-out" $INCS >"$WORK/stage1.emit" 2>&1; then
        note FAIL "stage0 -> stage1"; cat "$WORK/stage1.emit"; fail=$((fail+1))
    elif ! cc_emitted "$WORK/stage1-out" "$WORK/stage1" >"$WORK/stage1.cc" 2>&1; then
        note FAIL "compile stage1"; head -20 "$WORK/stage1.cc"; fail=$((fail+1))
    else
        note PASS "stage0 -> stage1"
        pass=$((pass+1))
        # shellcheck disable=SC2086
        if ! "$WORK/stage1" compile "$ENTRY" -o "$WORK/stage2-out" $INCS >"$WORK/stage2.emit" 2>&1; then
            note FAIL "stage1 -> stage2"; cat "$WORK/stage2.emit"; fail=$((fail+1))
        elif ! cc_emitted "$WORK/stage2-out" "$WORK/stage2" >"$WORK/stage2.cc" 2>&1; then
            note FAIL "compile stage2"; head -20 "$WORK/stage2.cc"; fail=$((fail+1))
        else
            note PASS "stage1 -> stage2"
            pass=$((pass+1))
            # shellcheck disable=SC2086
            if ! "$WORK/stage2" compile "$ENTRY" -o "$WORK/stage3-out" $INCS >"$WORK/stage3.emit" 2>&1; then
                note FAIL "stage2 -> stage3"; cat "$WORK/stage3.emit"; fail=$((fail+1))
            elif [ "$(generated_digest "$WORK/stage2-out")" = "$(generated_digest "$WORK/stage3-out")" ]; then
                note PASS "stage2/stage3 generated C identical"
                pass=$((pass+1))
            else
                note FAIL "stage2/stage3 generated C differs"; fail=$((fail+1))
            fi
            # stage2 must still compile and run the regression programs.
            if "$WORK/stage2" compile "$ROOT/tests/fib.sinter" -o "$WORK/bootstrap_fib-out" >"$WORK/bootstrap_fib.emit" 2>&1 \
                && cc_emitted "$WORK/bootstrap_fib-out" "$WORK/bootstrap_fib" >"$WORK/bootstrap_fib.cc" 2>&1 \
                && "$WORK/bootstrap_fib" >"$WORK/bootstrap_fib.out" \
                && diff -q "$ROOT/tests/expected/fib.txt" "$WORK/bootstrap_fib.out" >/dev/null; then
                note PASS "stage2 compiles and runs fib"
                pass=$((pass+1))
            else
                note FAIL "stage2 compiles and runs fib"; fail=$((fail+1))
            fi
        fi
    fi
    fi
    [ "$fail" -eq "$fail_before" ] && stage_cache_put
fi

# ---------------------------------------------------------------------------
# Complete toolchain: build the Sinter-written package manager, then use it to
# build sinter / sinter-lsp / sinterd and smoke-test each binary.
# ---------------------------------------------------------------------------
echo "== self-hosted toolchain =="
HOSTC="$WORK/stage2"
[ -x "$HOSTC" ] || HOSTC="$BIN"
TOOL="$WORK/sinter-tool"
# stage2 is already the compiler produced from the current tree by stage1, so
# it can serve as the package-manager driver.  Reusing it avoids compiling the
# same main.sinter twice in one run; if self-compile was skipped, fall back to
# the explicit build.
TOOL_READY=1
if [ -x "$WORK/stage2" ] && cp "$WORK/stage2" "$TOOL" 2>/dev/null; then
    chmod +x "$TOOL"
    TOOL_READY=0
else
    # shellcheck disable=SC2086
    if ! "$HOSTC" compile "$ROOT/src/sinter/src/main.sinter" -o "$WORK/sinter-tool-out" $INCS >"$WORK/sinter-tool.emit" 2>&1; then
        note FAIL "build sinter (self-hosted)"; head -20 "$WORK/sinter-tool.emit"; fail=$((fail+1))
    elif ! cc_emitted "$WORK/sinter-tool-out" "$TOOL" >"$WORK/sinter-tool.cc" 2>&1; then
        note FAIL "compile sinter (self-hosted)"; head -20 "$WORK/sinter-tool.cc"; fail=$((fail+1))
    else
        TOOL_READY=0
    fi
fi
if [ "$TOOL_READY" -eq 0 ]; then
    note PASS "build sinter (self-hosted)"
    pass=$((pass+1))
    # These three projects are independent; build them concurrently instead
    # of paying three sequential CMake/link phases.  Cap each job count so the
    # three builds share the host rather than oversubscribing it.
    TOOL_JOBS=$(( (STAGE_JOBS + 2) / 3 ))
    [ "$TOOL_JOBS" -lt 2 ] && TOOL_JOBS=2
    [ "$TOOL_JOBS" -gt 8 ] && TOOL_JOBS=8
    for proj in sinter sinter-lsp sinterd; do
        (
            ( cd "$ROOT/src/$proj" && "$TOOL" build -j "$TOOL_JOBS" ) \
                >"$WORK/tool-$proj.log" 2>&1
            echo $? > "$WORK/tool-$proj.rc"
        ) &
    done
    wait
    for proj in sinter sinter-lsp sinterd; do
        if [ "$(cat "$WORK/tool-$proj.rc" 2>/dev/null)" = 0 ]; then
            note PASS "sinter build $proj"
            pass=$((pass+1))
        else
            note FAIL "sinter build $proj"; tail -20 "$WORK/tool-$proj.log"; fail=$((fail+1))
        fi
    done
    if "$ROOT/src/sinter/build/cmake/sinter" --version | grep -q "sinter $VERSION"; then
        note PASS "sinter --version"; pass=$((pass+1))
    else
        note FAIL "sinter --version"; fail=$((fail+1))
    fi
    printf '%s\n' 'fun main(): void {' '    ret 0' '}' > "$WORK/fmt.expected"
    if printf 'fun main():void{\nret 0\n}\n' > "$WORK/fmt.sinter" \
        && "$ROOT/src/sinter/build/cmake/sinter" fmt "$WORK/fmt.sinter" >"$WORK/fmt.log" 2>&1 \
        && diff -u "$WORK/fmt.expected" "$WORK/fmt.sinter" >"$WORK/fmt.diff"; then
        note PASS "sinter fmt"; pass=$((pass+1))
    else
        note FAIL "sinter fmt"; cat "$WORK/fmt.log" "$WORK/fmt.diff"; fail=$((fail+1))
    fi
    SI="$ROOT/src/sinter/build/cmake/sinter"
    mkdir -p "$WORK/cproj/include"
    printf '%s\n' \
        'cmake_minimum_required(VERSION 3.16)' \
        'project(native_demo C)' \
        'set(MYLIB greet)' \
        'add_library(greet STATIC src/greet.c)' \
        'target_include_directories(greet PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/include)' \
        'target_link_libraries(greet PUBLIC m)' \
        'add_executable(app src/main.c)' \
        'target_link_libraries(app PRIVATE ${MYLIB})' \
        'if(WIN32)' \
        '  add_library(windows_only src/win.c)' \
        'endif()' > "$WORK/cproj/CMakeLists.txt"
    printf '%s\n' \
        '#include <stdio.h>' \
        'struct Point { int x; int y; };' \
        'int add(int a, int b) { return a + b; }' \
        'int main(void) { struct Point p; p.x = 1; printf("%d\\n", add(p.x, 2)); return 0; }' \
        > "$WORK/cproj/good.c"
    printf '%s\n' \
        'struct Box { int value; };' \
        'int main(void) {' \
        '    struct Box b;' \
        '    b.missing = 1;' \
        '    missing_func(1);' \
        '    y = z;' \
        '    return 0;' \
        '}' > "$WORK/cproj/bad.c"
    if "$SI" ccheck "$WORK/cproj/good.c" >"$WORK/ccheck-good.log" 2>&1; then
        note PASS "ccheck clean C"; pass=$((pass+1))
    else
        note FAIL "ccheck clean C"; cat "$WORK/ccheck-good.log"; fail=$((fail+1))
    fi
    if ! "$SI" ccheck "$WORK/cproj/bad.c" >"$WORK/ccheck-bad.log" 2>&1 \
        && grep -q "unknown function 'missing_func'" "$WORK/ccheck-bad.log" \
        && grep -q "unknown variable 'y'" "$WORK/ccheck-bad.log" \
        && grep -q "unknown variable 'z'" "$WORK/ccheck-bad.log" \
        && grep -q "unknown member 'missing'" "$WORK/ccheck-bad.log"; then
        note PASS "ccheck missing symbols"; pass=$((pass+1))
    else
        note FAIL "ccheck missing symbols"; cat "$WORK/ccheck-bad.log"; fail=$((fail+1))
    fi
    if "$SI" cmake-info "$WORK/cproj" >"$WORK/cmake-info.log" 2>&1 \
        && grep -q '"name":"native_demo"' "$WORK/cmake-info.log" \
        && grep -q '"kind":"static"' "$WORK/cmake-info.log" \
        && grep -q '"greet"' "$WORK/cmake-info.log" \
        && ! grep -q '"windows_only"' "$WORK/cmake-info.log"; then
        note PASS "cmake-info"; pass=$((pass+1))
    else
        note FAIL "cmake-info"; cat "$WORK/cmake-info.log"; fail=$((fail+1))
    fi
    mkdir -p "$WORK/strictproj/src"
    printf '[package]\nname = "strictproj"\nversion = "1.0.0"\nentry = "src/main.sinter"\n' \
        > "$WORK/strictproj/sinter.toml"
    printf 'fun main(): void {\n    ret 0\n}\n' > "$WORK/strictproj/src/main.sinter"
    cp "$WORK/cproj/bad.c" "$WORK/strictproj/bad.c"
    if ( cd "$WORK/strictproj" && "$SI" build --strict -j 2 ) >"$WORK/strict-build.log" 2>&1; then
        note FAIL "build --strict blocks missing symbols"; fail=$((fail+1))
    elif grep -q "strict C check failed" "$WORK/strict-build.log"; then
        note PASS "build --strict blocks missing symbols"; pass=$((pass+1))
    else
        note FAIL "build --strict blocks missing symbols"; cat "$WORK/strict-build.log"; fail=$((fail+1))
    fi
    mkdir -p "$WORK/cimport"
    cp "$WORK/cproj/CMakeLists.txt" "$WORK/cimport/"
    printf '[package]\nname = "demo"\nversion = "1.0.0"\n' > "$WORK/cimport/sinter.toml"
    if "$SI" cmake-import "$WORK/cimport" >"$WORK/cmake-import.log" 2>&1 \
        && grep -q '^\[link\]' "$WORK/cimport/sinter.toml" \
        && grep -q 'libs = \["m", "greet"\]' "$WORK/cimport/sinter.toml"; then
        note PASS "cmake-import"; pass=$((pass+1))
    else
        note FAIL "cmake-import"; cat "$WORK/cmake-import.log" "$WORK/cimport/sinter.toml"; fail=$((fail+1))
    fi
    # std-lite is a standalone package with no `std` dependency; build and run
    # a tiny consumer to prove the shipped tree stays self-contained.
    mkdir -p "$WORK/litecheck/src"
    printf '[package]\nname = "litecheck"\nversion = "0.1.0"\nentry = "src/main.sinter"\n\n[dependencies]\nstd-lite = { version = "0.1.0", source = "path:%s/packages/std-lite" }\n' "$ROOT" > "$WORK/litecheck/sinter.toml"
    printf '%s\n' 'module litecheck' 'import std.lite.core' 'fun main(): void {' '    println(maxI64(40, 42))' '}' > "$WORK/litecheck/src/main.sinter"
    if ( cd "$WORK/litecheck" && "$SI" build --run -j 2 ) >"$WORK/litecheck.log" 2>&1 \
        && grep -q '^42$' "$WORK/litecheck.log"; then
        note PASS "std-lite build"; pass=$((pass+1))
    else
        note FAIL "std-lite build"; cat "$WORK/litecheck.log"; fail=$((fail+1))
    fi
    # One real N-layer decode case (stb_image): proves the vendored headers,
    # on-demand implementation source and structured Image view build and run
    # outside tests/check.sh as well.
    if [ -d "$ROOT/tests/cases/std/image" ]; then
        rm -rf "$WORK/mediaflow"
        mkdir -p "$WORK/mediaflow/tests/cases/std"
        cp -R "$ROOT/tests/cases/std/image" "$WORK/mediaflow/tests/cases/std/image"
        rm -rf "$WORK/mediaflow/tests/cases/std/image/build"
        ln -s "$ROOT/packages" "$WORK/mediaflow/packages"
        if ( cd "$WORK/mediaflow/tests/cases/std/image" && "$SI" build --run -j 2 ) >"$WORK/mediaflow.log" 2>&1 \
            && awk 'seen { print } /^---- run ----$/ { seen = 1 }' "$WORK/mediaflow.log" >"$WORK/mediaflow.out" \
            && cmp -s "$ROOT/tests/cases/std/image/expect.txt" "$WORK/mediaflow.out"; then
            note PASS "std.image decode"; pass=$((pass+1))
        else
            note FAIL "std.image decode"; tail -30 "$WORK/mediaflow.log"; fail=$((fail+1))
        fi
    else
        note SKIP "std.image decode"
    fi
    if "$ROOT/src/sinterd/build/cmake/sinterd" --self-test >"$WORK/sinterd-test.log" 2>&1; then
        note PASS "sinterd self-test"; pass=$((pass+1))
    else
        note FAIL "sinterd self-test"; cat "$WORK/sinterd-test.log"; fail=$((fail+1))
    fi
    if command -v python3 >/dev/null 2>&1; then
        if BIN="$ROOT/src/sinter-lsp/build/cmake/sinter-lsp" python3 - >"$WORK/lsp-toolchain.log" 2>&1 <<'PYLSP'
import json, os, subprocess
exe = os.environ["BIN"]
p = subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
def send(o):
    d = json.dumps(o, separators=(",", ":")).encode()
    p.stdin.write(b"Content-Length: %d\r\n\r\n" % len(d) + d); p.stdin.flush()
def read():
    line = p.stdout.readline(); n = -1
    while line.strip():
        if line.lower().startswith(b"content-length:"): n = int(line.split(b":")[1])
        line = p.stdout.readline()
    return json.loads(p.stdout.read(n))
send({"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":None,"rootUri":None,"capabilities":{}}})
assert read()["result"]["capabilities"]["documentSymbolProvider"] is True
send({"jsonrpc":"2.0","id":2,"method":"shutdown","params":None})
assert read()["result"] is None
send({"jsonrpc":"2.0","method":"exit","params":None})
p.wait(timeout=5)
assert p.returncode == 0
PYLSP
        then
            note PASS "sinter-lsp smoke"; pass=$((pass+1))
        else
            note FAIL "sinter-lsp smoke"; cat "$WORK/lsp-toolchain.log"; fail=$((fail+1))
        fi
    fi
fi

echo
echo "通过 $pass，失败 $fail"
[ "$fail" -eq 0 ] || exit 1
