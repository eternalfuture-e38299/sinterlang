#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Best-effort ROM budget report for the independent std-lite package.
#
# The compiler cannot know the final linker layout, so this script compiles the
# generated C for every std.lite module on the host, then reads the object size
# with `size(1)`. "ROM" here is text + initialized data; BSS is RAM and is
# reported separately. The generated runtime object is added to the total
# because a lite program still links it.
#
# Usage:
#   packages/std-lite/rom_report.sh
#   SINTER=/path/to/sinter packages/std-lite/rom_report.sh
#   LITE_ROM_PROJECT=tests/cases/std_lite packages/std-lite/rom_report.sh
#
# Defaults: per module < 4096 bytes, total < 32768 bytes.
# Exit status: 0 within budget, 1 over budget, 2 setup/build failure.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SINTER=${SINTER:-"$ROOT/src/sinter/build/cmake/sinter"}
CC=${CC:-cc}
SIZE=${SIZE:-size}
PROJECT=${LITE_ROM_PROJECT:-"$ROOT/tests/cases/std_lite"}
PER_MODULE_LIMIT=${LITE_ROM_PER_MODULE:-4096}
TOTAL_LIMIT=${LITE_ROM_TOTAL:-32768}

say() { printf '%s\n' "$*"; }
die() { say "rom_report: $*" >&2; exit 2; }

[ -x "$SINTER" ] || die "sinter binary not executable: $SINTER"
command -v "$CC" >/dev/null 2>&1 || die "C compiler not found: $CC"
command -v "$SIZE" >/dev/null 2>&1 || die "size(1) not found: $SIZE"
[ -d "$PROJECT" ] || die "project not found: $PROJECT"

case "$PROJECT" in
    "$ROOT"/*) REL=${PROJECT#"$ROOT/"} ;;
    *) die "project must live under $ROOT (got $PROJECT)" ;;
esac

WORK=${TMPDIR:-/tmp}/sinter_lite_rom.$$
trap 'rm -rf "$WORK"' EXIT INT TERM
mkdir -p "$WORK/$(dirname "$REL")" "$WORK/obj"
cp -R "$PROJECT" "$WORK/$REL"
rm -rf "$WORK/$REL/build"
# Preserve the same package path layout tests/check.sh uses, so relative
# `path:../../../packages/...` dependencies resolve.
[ -e "$WORK/packages" ] || ln -s "$ROOT/packages" "$WORK/packages"

PROJ="$WORK/$REL"
( cd "$PROJ" && "$SINTER" build -j 2 ) >"$WORK/build.log" 2>&1 || {
    say "rom_report: sinter build failed" >&2
    tail -40 "$WORK/build.log" >&2
    exit 2
}

GEN="$PROJ/build/cmake/gen"
if [ ! -d "$GEN" ]; then
    GEN=$(find "$PROJ/build" -type d -name gen -not -path '*/CMakeFiles/*' 2>/dev/null | head -n 1)
fi
[ -n "$GEN" ] && [ -d "$GEN" ] || die "generated C directory not found under $PROJ/build"

# Derive the generated stem for each std-lite source module:
#   src/std/lite/core.sinter -> sinter_std_lite_core
#   src/std/lite.sinter      -> sinter_std_lite
: >"$WORK/modules.txt"
for src in "$ROOT"/packages/std-lite/src/std/lite.sinter \
           "$ROOT"/packages/std-lite/src/std/lite/*.sinter; do
    [ -f "$src" ] || continue
    rel=${src#"$ROOT/packages/std-lite/src/"}
    rel=${rel%.sinter}
    mod=$(printf '%s' "$rel" | tr '/' '.')
    stem=sinter_$(printf '%s' "$rel" | tr '/.' '__')
    printf '%s %s\n' "$mod" "$stem" >>"$WORK/modules.txt"
done

measure() {
    # $1 = object path; echoes "text data bss rom"
    line=$("$SIZE" "$1" | awk 'NR == 2 { print $1, $2, $3 }')
    [ -n "$line" ] || die "cannot read size of $1"
    set -- $line
    printf '%s %s %s %s\n' "$1" "$2" "$3" "$(( $1 + $2 ))"
}

compile_obj() {
    # $1 = C source, $2 = object path
    "$CC" -std=c99 -O2 -ffunction-sections -fdata-sections \
        -I "$GEN" -c "$1" -o "$2" || die "failed to compile $1"
}

say "std-lite ROM report (best effort; host object sizes)"
say "project: $REL"
say "per-module limit: $PER_MODULE_LIMIT bytes; total limit: $TOTAL_LIMIT bytes"
say ""
printf '%-28s %8s %8s %8s %8s %8s  %s\n' \
    module text data bss rom limit status

lite_total=0
lite_count=0
fail=0
while read -r mod stem; do
    [ -n "$mod" ] || continue
    src=$GEN/$stem.c
    if [ ! -f "$src" ]; then
        printf '%-28s %8s %8s %8s %8s %8s  %s\n' \
            "$mod" - - - - "$PER_MODULE_LIMIT" MISSING
        fail=1
        continue
    fi
    obj=$WORK/obj/$stem.o
    compile_obj "$src" "$obj"
    set -- $(measure "$obj")
    text=$1; data=$2; bss=$3; rom=$4
    lite_total=$((lite_total + rom))
    lite_count=$((lite_count + 1))
    if [ "$rom" -lt "$PER_MODULE_LIMIT" ]; then
        status=OK
    else
        status=OVER
        fail=1
    fi
    printf '%-28s %8s %8s %8s %8s %8s  %s\n' \
        "$mod" "$text" "$data" "$bss" "$rom" "$PER_MODULE_LIMIT" "$status"
done <"$WORK/modules.txt"

rt_rom=0
rt_src=$GEN/sinter_runtime.c
if [ -f "$rt_src" ]; then
    compile_obj "$rt_src" "$WORK/obj/sinter_runtime.o"
    set -- $(measure "$WORK/obj/sinter_runtime.o")
    rt_text=$1; rt_data=$2; rt_bss=$3; rt_rom=$4
    printf '%-28s %8s %8s %8s %8s %8s  %s\n' \
        runtime "$rt_text" "$rt_data" "$rt_bss" "$rt_rom" - INFO
fi

total=$((lite_total + rt_rom))
if [ "$total" -lt "$TOTAL_LIMIT" ]; then
    total_status=OK
else
    total_status=OVER
    fail=1
fi

say ""
say "lite modules: $lite_count, subtotal: $lite_total bytes"
say "runtime: $rt_rom bytes"
say "total (lite + runtime): $total bytes / $TOTAL_LIMIT"
say "RESULT: per-module $([ "$fail" -eq 0 ] && echo OK || echo OVER); total $total_status"
[ "$fail" -eq 0 ]
