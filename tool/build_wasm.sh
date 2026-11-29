#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Build the *real* Sinter compiler as a WebAssembly module for the website
# playground.
#
# The playground does not ship a hand-written Sinter subset. It runs the same
# `compiler` library as the native `sinter` binary -- lexer, parser, semantic
# model and C code generator -- compiled to wasm32-wasi. This script:
#
#   1. asks the installed `sinter` to emit C for the tiny `src/wasm` wrapper
#      (which simply calls `compiler.emitDir`),
#   2. compiles that C with `zig cc -target wasm32-wasi`,
#   3. copies the module to site/wasm/sinter_wasm.wasm.
#
# Requirements: a working `sinter` (>= 1.1.0) and Zig (>= 0.13).
#
# Usage:
#   tool/build_wasm.sh
#   SINTER_BIN=/path/to/sinter ZIG=/path/to/zig tool/build_wasm.sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

VERSION=$(tr -d '[:space:]' < VERSION)
OUT="$ROOT/site/wasm/sinter_wasm.wasm"

SINTER_BIN=${SINTER_BIN:-}
if [ -z "$SINTER_BIN" ]; then
    if command -v sinter >/dev/null 2>&1; then
        SINTER_BIN=$(command -v sinter)
    elif [ -x "$ROOT/sinter" ]; then
        SINTER_BIN="$ROOT/sinter"
    elif [ -x "${SINTER_HOME:-$HOME/.sinter}/bin/sinter" ]; then
        SINTER_BIN="${SINTER_HOME:-$HOME/.sinter}/bin/sinter"
    else
        echo "error: sinter not found; set SINTER_BIN" >&2
        exit 1
    fi
fi

ZIG=${ZIG:-${SINTER_ZIG:-}}
if [ -z "$ZIG" ]; then
    if command -v zig >/dev/null 2>&1; then
        ZIG=$(command -v zig)
    else
        echo "error: zig not found; set ZIG" >&2
        exit 1
    fi
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/sinter-wasm.XXXXXX")
trap 'rm -rf "$WORK"' EXIT INT TERM

echo "==> emitting C for src/wasm (sinter $("$SINTER_BIN" --version | awk '{print $2}'))"
"$SINTER_BIN" compile "$ROOT/src/wasm/src/main.sinter" -o "$WORK/c" \
    -I "$ROOT/packages/std/src" \
    -I "$ROOT/src/libs/compiler/src" \
    -I "$ROOT/src/libs/syntax/src" \
    -I "$ROOT/src/libs/codegen/src" \
    -I "$ROOT/src/libs/sem/src" \
    -I "$ROOT/src/libs/sver/src" \
    -I "$ROOT/src/libs/pkg/src"

count=$(ls "$WORK"/c/*.c 2>/dev/null | wc -l | tr -d ' ')
if [ "$count" -lt 1 ]; then
    echo "error: compiler emitted no C sources" >&2
    exit 1
fi

# The runtime must know it is targeting WASI (no <execinfo.h>, no POSIX-only
# backtrace). An older `sinter` emits a runtime without those guards, which
# fails to compile for wasm32-wasi; catch that here with a useful message.
if ! grep -q '__wasi__' "$WORK/c/sinter_runtime.c"; then
    echo "error: the 'sinter' at $SINTER_BIN predates the WASI runtime guards." >&2
    echo "       Rebuild it first:  tool/rebuild.sh" >&2
    exit 1
fi

echo "==> emitted $count C sources"

echo "==> compiling to wasm32-wasi with $("$ZIG" version)"
mkdir -p "$ROOT/site/wasm"
(
    cd "$WORK/c"
    "$ZIG" cc -target wasm32-wasi -O2 -std=c99 -I. \
        -DSINTER_VERSION_STRING="\"$VERSION\"" \
        -D__wasm_exception_handling__ \
        -mllvm -wasm-enable-sjlj \
        -Wno-parentheses-equality \
        ./*.c -o "$OUT"
)

# Zig emits DWARF debug sections (~2 MB here) that the browser never uses.
# llvm-strip removes them; the code section is untouched.
STRIP=${STRIP:-}
if [ -z "$STRIP" ] && command -v llvm-strip >/dev/null 2>&1; then
    STRIP=$(command -v llvm-strip)
fi
if [ -n "$STRIP" ]; then
    "$STRIP" --strip-all "$OUT"
    echo "==> stripped symbols with $STRIP"
else
    echo "warning: llvm-strip not found; the wasm keeps debug sections" >&2
fi

size=$(wc -c < "$OUT" | tr -d ' ')
echo "==> wrote $OUT ($size bytes)"

# The playground mounts the standard library sources inside the WASI sandbox,
# so they must match the checkout the compiler was built from.
STD_JS="$ROOT/site/std-sources.js"
if command -v python3 >/dev/null 2>&1; then
    python3 - "$ROOT/packages/std/src" "$STD_JS" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
out = {}
for path in sorted(root.rglob("*.sinter")):
    out[path.relative_to(root).as_posix()] = path.read_text(encoding="utf-8")
text = (
    "// Generated from packages/std/src — do not edit.\n"
    "// The playground mounts these sources inside the WASI sandbox so the real\n"
    "// compiler can resolve `import std`.\n"
    "export const STD_FILES = " + json.dumps(out, ensure_ascii=False, indent=0) + ";\n"
)
pathlib.Path(sys.argv[2]).write_text(text, encoding="utf-8")
print(f"==> wrote {sys.argv[2]} ({len(out)} std sources)")
PY
else
    echo "warning: python3 not found; site/std-sources.js was not refreshed" >&2
fi
