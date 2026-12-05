#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# ROM budget report for the independent std-lite package.
#
# Host mode (default): compiles the generated C for every std.lite module with
# the host C compiler and reads object size with size(1).  "ROM" is text +
# initialized data; BSS is RAM and is reported separately.  The generated
# runtime object is included in the total because a lite program still links it.
#
# Android mode (--android): cross-compiles the generated C objects with the
# NDK clang wrappers for arm64-v8a/armeabi-v7a/x86_64 and reads them with
# llvm-size.  The runtime line is informational and is NOT part of the total.
#
# Usage:
#   packages/std-lite/rom_report.sh
#   packages/std-lite/rom_report.sh --android
#   SINTER=/path/to/sinter packages/std-lite/rom_report.sh
#   LITE_ROM_PROJECT=tests/cases/std_lite packages/std-lite/rom_report.sh
#
# Android-mode environment:
#   ANDROID_NDK_HOME / ANDROID_NDK_ROOT   NDK root (else newest ~/Android/Sdk/ndk)
#   LITE_ROM_ANDROID_API                  API level (default 24, else SINTER_ANDROID_API)
#   LITE_ROM_ANDROID_ABIS                 space-separated ABI list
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

MODE=host
case "${1:-}" in
    ''|--host) ;;
    --android) MODE=android ;;
    -h|--help)
        sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    *) echo "rom_report: unknown argument: $1" >&2; exit 2 ;;
esac
if [ "${LITE_ROM_ANDROID:-0}" = 1 ]; then MODE=android; fi

say() { printf '%s\n' "$*"; }
die() { say "rom_report: $*" >&2; exit 2; }

[ -x "$SINTER" ] || die "sinter binary not executable: $SINTER"
[ -d "$PROJECT" ] || die "project not found: $PROJECT"

# ---- mode-specific tool discovery ----------------------------------------
find_ndk() {
    if [ -n "${ANDROID_NDK_HOME:-}" ] && [ -d "$ANDROID_NDK_HOME" ]; then
        printf '%s\n' "$ANDROID_NDK_HOME"
        return 0
    fi
    if [ -n "${ANDROID_NDK_ROOT:-}" ] && [ -d "$ANDROID_NDK_ROOT" ]; then
        printf '%s\n' "$ANDROID_NDK_ROOT"
        return 0
    fi
    if [ -d "$HOME/Android/Sdk/ndk" ]; then
        v=$(ls -1 "$HOME/Android/Sdk/ndk" 2>/dev/null | sort -V 2>/dev/null | tail -n 1 || true)
        if [ -n "$v" ] && [ -d "$HOME/Android/Sdk/ndk/$v" ]; then
            printf '%s\n' "$HOME/Android/Sdk/ndk/$v"
            return 0
        fi
    fi
    return 1
}

abi_triple() {
    api=$2
    case "$1" in
        arm64-v8a)   printf 'aarch64-linux-android%s\n' "$api" ;;
        armeabi-v7a) printf 'armv7a-linux-androideabi%s\n' "$api" ;;
        x86_64)      printf 'x86_64-linux-android%s\n' "$api" ;;
        x86)         printf 'i686-linux-android%s\n' "$api" ;;
        *) return 1 ;;
    esac
}

if [ "$MODE" = android ]; then
    NDK=$(find_ndk) || {
        say "rom_report: Android NDK not found." >&2
        say "rom_report: set ANDROID_NDK_HOME (or ANDROID_NDK_ROOT), or install under $HOME/Android/Sdk/ndk." >&2
        say "rom_report: Android mode needs the NDK clang wrappers and llvm-size." >&2
        exit 2
    }
    case "$(uname -s 2>/dev/null || echo unknown)" in
        Linux)  HOST_TAG=linux-x86_64 ;;
        Darwin) HOST_TAG=darwin-x86_64 ;;
        *) die "unsupported NDK host platform: $(uname -s 2>/dev/null || echo unknown)" ;;
    esac
    NDK_BIN=$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin
    [ -d "$NDK_BIN" ] || die "NDK clang directory not found: $NDK_BIN"
    NDK_SIZE=${LITE_ROM_ANDROID_SIZE:-$NDK_BIN/llvm-size}
    if [ ! -x "$NDK_SIZE" ]; then
        NDK_SIZE=$(command -v llvm-size 2>/dev/null || true)
    fi
    [ -n "$NDK_SIZE" ] && [ -x "$NDK_SIZE" ] || die "llvm-size not found in $NDK_BIN or PATH"
    API=${LITE_ROM_ANDROID_API:-${SINTER_ANDROID_API:-24}}
    ABIS=${LITE_ROM_ANDROID_ABIS:-"arm64-v8a armeabi-v7a x86_64"}
else
    command -v "$CC" >/dev/null 2>&1 || die "C compiler not found: $CC"
    command -v "$SIZE" >/dev/null 2>&1 || die "size(1) not found: $SIZE"
fi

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
    # $1 = object path, $2 = size tool; echoes "text data bss rom"
    line=$("$2" "$1" | awk 'NR == 2 { print $1, $2, $3 }')
    [ -n "$line" ] || die "cannot read size of $1"
    set -- $line
    printf '%s %s %s %s\n' "$1" "$2" "$3" "$(( $1 + $2 ))"
}

compile_host_obj() {
    # $1 = C source, $2 = object path
    "$CC" -std=c99 -O2 -ffunction-sections -fdata-sections \
        -I "$GEN" -c "$1" -o "$2" || die "failed to compile $1"
}

report_host() {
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
        compile_host_obj "$src" "$obj"
        set -- $(measure "$obj" "$SIZE")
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
        compile_host_obj "$rt_src" "$WORK/obj/sinter_runtime.o"
        set -- $(measure "$WORK/obj/sinter_runtime.o" "$SIZE")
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
}

report_android() {
    say "std-lite Android ROM report (NDK cross-compiled objects)"
    say "project: $REL"
    say "NDK: $NDK"
    say "API: $API; ABIs: $ABIS"
    say "per-module limit: $PER_MODULE_LIMIT bytes; total limit: $TOTAL_LIMIT bytes (runtime excluded)"
    say ""
    printf '%-12s %-28s %8s %8s %8s %8s %8s  %s\n' \
        abi module text data bss rom limit status

    fail=0
    for abi in $ABIS; do
        triple=$(abi_triple "$abi" "$API") || {
            say "rom_report: unsupported ABI '$abi' (want arm64-v8a, armeabi-v7a, x86_64, x86)" >&2
            exit 2
        }
        clang=$NDK_BIN/${triple}-clang
        [ -x "$clang" ] || die "NDK clang not found for $abi: $clang"

        abi_total=0
        abi_count=0
        while read -r mod stem; do
            [ -n "$mod" ] || continue
            src=$GEN/$stem.c
            if [ ! -f "$src" ]; then
                printf '%-12s %-28s %8s %8s %8s %8s %8s  %s\n' \
                    "$abi" "$mod" - - - - "$PER_MODULE_LIMIT" MISSING
                fail=1
                continue
            fi
            obj=$WORK/obj/${abi}_${stem}.o
            "$clang" -std=c99 -O2 -ffunction-sections -fdata-sections \
                -I "$GEN" -c "$src" -o "$obj" 2>"$WORK/cc_${abi}.log" || {
                tail -20 "$WORK/cc_${abi}.log" >&2
                die "failed to compile $src for $abi"
            }
            set -- $(measure "$obj" "$NDK_SIZE")
            text=$1; data=$2; bss=$3; rom=$4
            abi_total=$((abi_total + rom))
            abi_count=$((abi_count + 1))
            if [ "$rom" -lt "$PER_MODULE_LIMIT" ]; then
                status=OK
            else
                status=OVER
                fail=1
            fi
            printf '%-12s %-28s %8s %8s %8s %8s %8s  %s\n' \
                "$abi" "$mod" "$text" "$data" "$bss" "$rom" "$PER_MODULE_LIMIT" "$status"
        done <"$WORK/modules.txt"

        rt_rom=0
        rt_src=$GEN/sinter_runtime.c
        if [ -f "$rt_src" ]; then
            rt_obj=$WORK/obj/${abi}_sinter_runtime.o
            "$clang" -std=c99 -O2 -ffunction-sections -fdata-sections \
                -I "$GEN" -c "$rt_src" -o "$rt_obj" 2>"$WORK/rt_${abi}.log" || {
                tail -20 "$WORK/rt_${abi}.log" >&2
                die "failed to compile runtime for $abi"
            }
            set -- $(measure "$rt_obj" "$NDK_SIZE")
            rt_rom=$4
            printf '%-12s %-28s %8s %8s %8s %8s %8s  %s\n' \
                "$abi" runtime "$1" "$2" "$3" "$rt_rom" - INFO
        fi

        if [ "$abi_total" -lt "$TOTAL_LIMIT" ]; then
            abi_status=OK
        else
            abi_status=OVER
            fail=1
        fi
        say ""
        say "$abi: $abi_count modules, subtotal $abi_total bytes, runtime $rt_rom bytes (excluded), total $abi_status"
        say ""
    done

    say "RESULT: $([ "$fail" -eq 0 ] && echo OK || echo OVER)"
    [ "$fail" -eq 0 ]
}

if [ "$MODE" = android ]; then
    report_android
else
    report_host
fi
