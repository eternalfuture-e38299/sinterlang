#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Build a Sinter project for Android, or verify the NDK toolchain with a probe.
#
# Defaults:
#   project      current directory (must contain sinter.toml for a real build)
#   ABI          arm64-v8a
#   API          24
#   build dir    <project>/build/android/<abi>
#   NDK          $ANDROID_NDK_HOME, else the newest $HOME/Android/Sdk/ndk/<ver>
#
# Examples:
#   tools/android/build.sh                         # probe the default ABI
#   tools/android/build.sh --project . --abi arm64-v8a
#   tools/android/build.sh --abi arm64-v8a,armeabi-v7a --api 26
#   tools/android/build.sh --print-link            # audit the manifest link line
#
# The generated CMake project links bionic (libc/liblog/libandroid/libm/libdl)
# dynamically and third-party mbedTLS/LZ4 archives with -Wl,-Bstatic only.
# `-static` is never used; see tools/android/android.toolchain.cmake.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TOOLCHAIN="$ROOT/tools/android/android.toolchain.cmake"

PROJECT=$(pwd)
ABIS=arm64-v8a
API=24
PROBE=0
PRINT_LINK=0
BUILD=0
NDK=${ANDROID_NDK_HOME:-}
SINTER_BIN=${SINTER_BIN:-}

usage() {
    sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --project) PROJECT=$2; shift 2 ;;
        --project=*) PROJECT=${1#*=}; shift ;;
        --abi) ABIS=$2; shift 2 ;;
        --abi=*) ABIS=${1#*=}; shift ;;
        --api) API=$2; shift 2 ;;
        --api=*) API=${1#*=}; shift ;;
        --ndk) NDK=$2; shift 2 ;;
        --ndk=*) NDK=${1#*=}; shift ;;
        --sinter) SINTER_BIN=$2; shift 2 ;;
        --build) BUILD=1; shift ;;
        --probe) PROBE=1; shift ;;
        --print-link) PRINT_LINK=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

if [ ! -f "$PROJECT/sinter.toml" ]; then
    if [ "$PRINT_LINK" = 1 ]; then
        echo "error: --print-link needs a Sinter project (no sinter.toml in $PROJECT)" >&2
        exit 2
    fi
    echo "note: no sinter.toml in $PROJECT; running the NDK/toolchain probe instead" >&2
    PROBE=1
fi

# ---- NDK discovery --------------------------------------------------------
if [ -z "$NDK" ]; then
    if [ -n "${ANDROID_NDK_ROOT:-}" ]; then
        NDK=$ANDROID_NDK_ROOT
    elif [ -d "$HOME/Android/Sdk/ndk" ]; then
        NDK=$(ls -1 "$HOME/Android/Sdk/ndk" 2>/dev/null | sort -V 2>/dev/null | tail -n 1 || true)
        if [ -n "$NDK" ]; then NDK="$HOME/Android/Sdk/ndk/$NDK"; fi
    fi
fi

if [ -z "$NDK" ] || [ ! -d "$NDK" ]; then
    {
        echo "error[E_ANDROID_UNSUPPORTED]: Android NDK not found."
        echo "  Set ANDROID_NDK_HOME to one of:"
        echo "    $HOME/Android/Sdk/ndk/28.0.13004108"
        echo "    $HOME/Android/Sdk/ndk/28.2.13676358"
        echo "    $HOME/Android/Sdk/ndk/30.0.14904198"
        echo "  or pass --ndk <path>."
    } >&2
    exit 1
fi
if [ ! -f "$NDK/build/cmake/android.toolchain.cmake" ]; then
    echo "error[E_ANDROID_UNSUPPORTED]: $NDK is not a usable NDK (missing build/cmake/android.toolchain.cmake)" >&2
    exit 1
fi

if ! command -v cmake >/dev/null 2>&1; then
    echo "error: cmake not found in PATH" >&2
    exit 1
fi

# ---- helpers --------------------------------------------------------------
triple_for_abi() {
    case "$1" in
        arm64-v8a)   echo "aarch64-linux-android$API" ;;
        armeabi-v7a) echo "armv7a-linux-androideabi$API" ;;
        x86_64)      echo "x86_64-linux-android$API" ;;
        x86)         echo "i686-linux-android$API" ;;
        *) return 1 ;;
    esac
}

find_sinter() {
    if [ -n "$SINTER_BIN" ] && [ -x "$SINTER_BIN" ]; then echo "$SINTER_BIN"; return 0; fi
    for c in "$ROOT/src/sinter/build/cmake/sinter" "$ROOT/build/cmake/sinter"; do
        if [ -x "$c" ]; then echo "$c"; return 0; fi
    done
    if command -v sinter >/dev/null 2>&1; then command -v sinter; return 0; fi
    return 1
}

probe_abi() {
    abi=$1
    triple=$(triple_for_abi "$abi") || {
        echo "error: unsupported ABI '$abi' (want arm64-v8a, armeabi-v7a, x86_64, x86)" >&2
        exit 2
    }
    dir="$PROJECT/build/android/probe-$abi"
    rm -rf "$dir"
    mkdir -p "$dir"
    cat > "$dir/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.20)
project(sinter_android_probe C)
add_executable(sinter_android_probe main.c)
target_link_libraries(sinter_android_probe PRIVATE log android m dl)
EOF
    cat > "$dir/main.c" <<'EOF'
#include <android/log.h>
int main(void) {
    __android_log_print(ANDROID_LOG_INFO, "sinter-probe", "ok");
    return 0;
}
EOF
    echo "== probe $abi ($triple, api $API) =="
    cmake -S "$dir" -B "$dir/build" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
        -DANDROID_NDK="$NDK" \
        -DANDROID_ABI="$abi" \
        -DANDROID_PLATFORM="android-$API" \
        -DSINTER_TARGET="$triple" \
        -DCMAKE_BUILD_TYPE=Release
    cmake --build "$dir/build" --parallel "${SINTER_JOBS:-4}"
    echo "probe ok: $dir/build/sinter_android_probe"
}

build_abi() {
    abi=$1
    triple=$(triple_for_abi "$abi") || {
        echo "error: unsupported ABI '$abi' (want arm64-v8a, armeabi-v7a, x86_64, x86)" >&2
        exit 2
    }
    sinter=$(find_sinter) || {
        echo "error: sinter binary not found; build it with (cd src/sinter && ./build/cmake/sinter build -j 4) or pass --sinter <path>" >&2
        exit 1
    }
    gen="$PROJECT/build/android/$abi/gen"
    bld="$PROJECT/build/android/$abi/build"
    echo "== $abi ($triple, api $API) =="
    # emit-cmake performs the Sinter -> C lowering with the Android target in
    # SINTER_TARGET, so std.plat.android resolves apiLevel()/abi() at compile
    # time instead of probing the host at runtime.
    (
        cd "$PROJECT"
        SINTER_TARGET="$triple" \
        SINTER_ANDROID_API="$API" \
        "$sinter" emit-cmake "$gen"
    )
    cmake -S "$gen" -B "$bld" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
        -DANDROID_NDK="$NDK" \
        -DANDROID_ABI="$abi" \
        -DANDROID_PLATFORM="android-$API" \
        -DSINTER_TARGET="$triple" \
        -DCMAKE_BUILD_TYPE=Release
    if [ "$BUILD" = 1 ]; then
        cmake --build "$bld" --parallel "${SINTER_JOBS:-4}"
        echo "built: $bld"
    else
        echo "configured: $bld (pass --build to compile)"
    fi
}

# ---- main -----------------------------------------------------------------
echo "sinter android: NDK=$NDK"
echo "sinter android: API=$API ABIs=$ABIS"
echo "sinter android: toolchain=$TOOLCHAIN"

if [ "$PRINT_LINK" = 1 ]; then
    sinter=$(find_sinter) || {
        echo "error: sinter binary not found for --print-link" >&2
        exit 1
    }
    triple=$(triple_for_abi "$(echo "$ABIS" | cut -d, -f1)") || exit 2
    (
        cd "$PROJECT"
        SINTER_TARGET="$triple" SINTER_ANDROID_API="$API" "$sinter" --print-link
    )
    exit $?
fi

if [ "$PROBE" = 1 ]; then
    for abi in $(echo "$ABIS" | tr ',' ' '); do
        probe_abi "$abi"
    done
    exit 0
fi

if ! find_sinter >/dev/null 2>&1; then
    echo "note: sinter binary not found; probing the NDK toolchain instead of building" >&2
    for abi in $(echo "$ABIS" | tr ',' ' '); do
        probe_abi "$abi"
    done
    exit 0
fi

for abi in $(echo "$ABIS" | tr ',' ' '); do
    build_abi "$abi"
done
