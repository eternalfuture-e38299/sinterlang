#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Build a Sinter project for Android, or verify the NDK/prebuilt toolchain.
#
# Defaults:
#   project      current directory (must contain sinter.toml for a real build)
#   ABI          arm64-v8a
#   API          24
#   build dir    <project>/build/android/<abi>
#   NDK          $ANDROID_NDK_HOME, then $HOME/Android/Sdk/ndk/28.2.13676358,
#                then the newest $HOME/Android/Sdk/ndk/<ver>
#   prebuilts    tools/android/prebuilt (built by build_prebuilt.sh)
#
# Examples:
#   tools/android/build.sh                         # probe the default ABI
#   tools/android/build.sh --project . --abi arm64-v8a
#   tools/android/build.sh --abi arm64-v8a,armeabi-v7a --api 26
#   tools/android/build.sh --print-link            # audit the manifest link line
#   tools/android/build.sh --probe --abi arm64-v8a,armeabi-v7a,x86_64,x86
#   tools/android/build.sh --verify                # real pki+lz4 build per ABI
#
# The generated CMake project links bionic (libc/liblog/libandroid/libm/libdl)
# dynamically and the prebuilt mbedTLS/LZ4 archives with -Wl,-Bstatic only.
# `-static` is never used; see tools/android/android.toolchain.cmake.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TOOLCHAIN="$ROOT/tools/android/android.toolchain.cmake"
PREBUILT=${SINTER_ANDROID_PREBUILT_DIR:-"$ROOT/tools/android/prebuilt"}

PROJECT=$(pwd)
ABIS=arm64-v8a
API=24
PROBE=0
PRINT_LINK=0
BUILD=0
VERIFY=0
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
        --prebuilt) PREBUILT=$2; shift 2 ;;
        --prebuilt=*) PREBUILT=${1#*=}; shift ;;
        --sinter) SINTER_BIN=$2; shift 2 ;;
        --sinter=*) SINTER_BIN=${1#*=}; shift ;;
        --build) BUILD=1; shift ;;
        --probe) PROBE=1; shift ;;
        --print-link) PRINT_LINK=1; shift ;;
        --verify) VERIFY=1; shift ;;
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
    elif [ -d "$HOME/Android/Sdk/ndk/28.2.13676358" ]; then
        NDK="$HOME/Android/Sdk/ndk/28.2.13676358"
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

machine_for_abi() {
    case "$1" in
        arm64-v8a)   echo "AArch64" ;;
        armeabi-v7a) echo "ARM" ;;
        x86_64)      echo "Advanced Micro Devices X86-64" ;;
        x86)         echo "Intel 80386" ;;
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

llvm_bin() {
    echo "$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
}

prebuilt_ok() {
    abi=$1
    dir="$PREBUILT/$abi"
    for lib in libmbedtls.a libmbedx509.a libmbedcrypto.a liblz4.a; do
        [ -f "$dir/lib/$lib" ] || return 1
    done
    [ -f "$dir/include/mbedtls/pk.h" ] || return 1
    [ -f "$dir/include/lz4.h" ] || return 1
    return 0
}

prebuilt_report() {
    abi=$1
    dir="$PREBUILT/$abi"
    if prebuilt_ok "$abi"; then
        total=0
        for f in "$dir/lib"/*.a; do
            bytes=$(wc -c < "$f" | tr -d ' ')
            total=$((total + bytes))
        done
        echo "SINTER_ANDROID_PREBUILT abi=$abi status=ok archives=4 total_bytes=$total dir=$dir"
        return 0
    fi
    echo "SINTER_ANDROID_PREBUILT abi=$abi status=missing dir=$dir"
    return 1
}

check_needed() {
    # Accept only the bionic shared libraries an APK may load.  The static
    # mbedTLS/LZ4 archives must never appear here.
    elf=$1
    abi=$2
    bin=$(llvm_bin)
    if [ ! -x "$bin/llvm-readelf" ]; then return 0; fi
    machine=$("$bin/llvm-readelf" -h "$elf" | sed -n 's/^[[:space:]]*Machine:[[:space:]]*//p' | sort -u)
    want=$(machine_for_abi "$abi")
    if [ "$machine" != "$want" ]; then
        echo "error: $elf machine '$machine', want '$want'" >&2
        return 1
    fi
    needed=$("$bin/llvm-readelf" -d "$elf" | sed -n 's/.*Shared library: \[\(.*\)\].*/\1/p')
    for n in $needed; do
        case "$n" in
            libc.so|libm.so|libdl.so|liblog.so|libandroid.so) ;;
            # Public NDK system libraries: every Android device has them, and
            # an OpenGL ES renderer cannot link without them.
            libEGL.so|libGLESv3.so|libGLESv2.so) ;;
            *) echo "error: unexpected shared library $n in $elf" >&2; return 1 ;;
        esac
    done
    echo "SINTER_ANDROID_NEEDED abi=$abi needed=$(echo "$needed" | tr '\n' ',' | sed 's/,$//')"
}

emit_for_abi() {
    abi=$1
    triple=$2
    sinter=$3
    gen="$PROJECT/build/android/$abi/gen"
    (
        cd "$PROJECT"
        SINTER_BUILD_DIR="$PROJECT/build/android/$abi" \
        SINTER_TARGET="$triple" \
        SINTER_ANDROID_API="$API" \
        "$sinter" emit-cmake "$gen"
    )
    echo "$gen"
}

probe_abi() {
    abi=$1
    triple=$(triple_for_abi "$abi") || {
        echo "error: unsupported ABI '$abi' (want arm64-v8a, armeabi-v7a, x86_64, x86)" >&2
        exit 2
    }
    have=0
    prebuilt_report "$abi" && have=1 || true
    dir="$PROJECT/build/android/probe-$abi"
    rm -rf "$dir"
    mkdir -p "$dir"
    cat > "$dir/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.20)
project(sinter_android_probe C)
add_executable(sinter_android_probe main.c)
target_link_libraries(sinter_android_probe PRIVATE log android m dl)
EOF
    if [ "$have" = 1 ]; then
        cat > "$dir/main.c" <<'EOF'
#include <android/log.h>
#include <string.h>
#include <mbedtls/build_info.h>
#include <mbedtls/pk.h>
#include <lz4.h>
int main(void) {
    /* mbedtls_pk_init pulls libmbedtls; LZ4_versionString pulls liblz4. */
    mbedtls_pk_context pk;
    mbedtls_pk_init(&pk);
    mbedtls_pk_free(&pk);
    const char* l = LZ4_versionString();
    __android_log_print(ANDROID_LOG_INFO, "sinter-probe",
                        "mbedtls=%s lz4=%s", MBEDTLS_VERSION_STRING, l);
    return (l && strstr(l, "1.10.0") &&
            strcmp(MBEDTLS_VERSION_STRING, "3.6.7") == 0) ? 0 : 1;
}
EOF
    else
        cat > "$dir/main.c" <<'EOF'
#include <android/log.h>
int main(void) {
    __android_log_print(ANDROID_LOG_INFO, "sinter-probe", "ok");
    return 0;
}
EOF
    fi
    echo "== probe $abi ($triple, api $API) =="
    cmake -S "$dir" -B "$dir/build" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
        -DANDROID_NDK="$NDK" \
        -DANDROID_ABI="$abi" \
        -DANDROID_PLATFORM="android-$API" \
        -DSINTER_TARGET="$triple" \
        -DSINTER_ANDROID_PREBUILT_DIR="$PREBUILT" \
        -DCMAKE_BUILD_TYPE=Release
    cmake --build "$dir/build" --parallel "${SINTER_JOBS:-4}"
    check_needed "$dir/build/sinter_android_probe" "$abi"
    echo "SINTER_ANDROID_PROBE abi=$abi status=ok triple=$triple prebuilt=$have artifact=$dir/build/sinter_android_probe"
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
    prebuilt_report "$abi" || echo "warning: prebuilt archives missing for $abi; crypto/lz4 imports will not link" >&2
    gen="$PROJECT/build/android/$abi/gen"
    bld="$PROJECT/build/android/$abi/build"
    echo "== $abi ($triple, api $API) =="
    emit_for_abi "$abi" "$triple" "$sinter" >/dev/null
    cmake -S "$gen" -B "$bld" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
        -DANDROID_NDK="$NDK" \
        -DANDROID_ABI="$abi" \
        -DANDROID_PLATFORM="android-$API" \
        -DSINTER_TARGET="$triple" \
        -DSINTER_ANDROID_PREBUILT_DIR="$PREBUILT" \
        -DCMAKE_BUILD_TYPE=Release
    if [ "$BUILD" = 1 ]; then
        cmake --build "$bld" --parallel "${SINTER_JOBS:-4}"
        artifact=$(ls -1 "$bld" | grep -v -E 'CMake|build.ninja|\.ninja|Makefile|cmake_install|compile_commands' | head -n 1)
        if [ -n "$artifact" ] && [ -f "$bld/$artifact" ]; then
            check_needed "$bld/$artifact" "$abi"
            echo "SINTER_ANDROID_BUILD abi=$abi status=ok triple=$triple artifact=$bld/$artifact"
        else
            echo "SINTER_ANDROID_BUILD abi=$abi status=ok triple=$triple artifact=unknown"
        fi
    else
        echo "SINTER_ANDROID_BUILD abi=$abi status=configured triple=$triple build=$bld"
    fi
}

print_link_abi() {
    abi=$1
    sinter=$(find_sinter) || {
        echo "error: sinter binary not found for --print-link" >&2
        exit 1
    }
    triple=$(triple_for_abi "$abi") || exit 2
    prebuilt_report "$abi" || true
    emit_for_abi "$abi" "$triple" "$sinter" >/dev/null
    if line=$(
        cd "$PROJECT"
        SINTER_BUILD_DIR="$PROJECT/build/android/$abi" \
        SINTER_TARGET="$triple" \
        SINTER_ANDROID_API="$API" \
        "$sinter" --print-link
    ); then
        echo "$line"
        echo "SINTER_ANDROID_PRINT_LINK abi=$abi status=ok triple=$triple"
    else
        echo "$line" >&2
        echo "SINTER_ANDROID_PRINT_LINK abi=$abi status=fail triple=$triple" >&2
        exit 1
    fi
}

# ---- main -----------------------------------------------------------------
echo "sinter android: NDK=$NDK"
echo "sinter android: API=$API ABIs=$ABIS"
echo "sinter android: toolchain=$TOOLCHAIN"
echo "sinter android: prebuilt=$PREBUILT"

if [ "$VERIFY" = 1 ]; then
    set -- --abis "$ABIS" --api "$API" --ndk "$NDK" --prebuilt "$PREBUILT"
    if [ -n "$SINTER_BIN" ]; then set -- "$@" --sinter "$SINTER_BIN"; fi
    if [ -n "$PROJECT" ] && [ -f "$PROJECT/sinter.toml" ]; then set -- "$@" --project "$PROJECT"; fi
    exec "$ROOT/tools/android/verify_prebuilt.sh" "$@"
fi

if [ "$PRINT_LINK" = 1 ]; then
    for abi in $(echo "$ABIS" | tr ',' ' '); do
        print_link_abi "$abi"
    done
    echo "SINTER_ANDROID_SUMMARY status=ok mode=print-link abis=$(echo "$ABIS" | tr ',' ' ')"
    exit 0
fi

if [ "$PROBE" = 1 ]; then
    for abi in $(echo "$ABIS" | tr ',' ' '); do
        probe_abi "$abi"
    done
    echo "SINTER_ANDROID_SUMMARY status=ok mode=probe abis=$(echo "$ABIS" | tr ',' ' ')"
    exit 0
fi

if ! find_sinter >/dev/null 2>&1; then
    echo "note: sinter binary not found; probing the NDK toolchain instead of building" >&2
    for abi in $(echo "$ABIS" | tr ',' ' '); do
        probe_abi "$abi"
    done
    echo "SINTER_ANDROID_SUMMARY status=ok mode=probe-fallback abis=$(echo "$ABIS" | tr ',' ' ')"
    exit 0
fi

for abi in $(echo "$ABIS" | tr ',' ' '); do
    build_abi "$abi"
done
echo "SINTER_ANDROID_SUMMARY status=ok mode=build abis=$(echo "$ABIS" | tr ',' ' ')"
