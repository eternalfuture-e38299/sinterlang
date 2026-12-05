#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Build the statically linked third-party archives used by Sinter's Android
# target:
#
#   mbedTLS 3.6.7  -> libmbedtls.a libmbedx509.a libmbedcrypto.a
#   LZ4     1.10.0 -> liblz4.a
#
# for arm64-v8a, armeabi-v7a, x86_64 and x86 at API 24, with the Android NDK.
# Sources are downloaded from the official GitHub release assets, SHA256 is
# checked, and every archive is verified with llvm-readelf before it is
# installed.
#
# Output layout (default):
#   tools/android/prebuilt/<abi>/lib/*.a
#   tools/android/prebuilt/<abi>/include/{mbedtls,psa}/*.h
#   tools/android/prebuilt/<abi>/include/lz4.h
#
# Examples:
#   tools/android/build_prebuilt.sh
#   tools/android/build_prebuilt.sh --abi arm64-v8a --jobs 8
#   tools/android/build_prebuilt.sh --abi x86
#   tools/android/build_prebuilt.sh --ndk "$HOME/Android/Sdk/ndk/28.2.13676358"
#   tools/android/build_prebuilt.sh --cache-dir /tmp/sinter-prebuilt-src
#
# The script is deliberately POSIX sh; it does not touch the Sinter sources.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${SINTER_ANDROID_PREBUILT_DIR:-"$ROOT/tools/android/prebuilt"}
CACHE=${SINTER_PREBUILT_CACHE:-"${TMPDIR:-/tmp}/sinter-android-prebuild"}
ABIS="arm64-v8a armeabi-v7a x86_64 x86"
API=24
JOBS=${SINTER_JOBS:-4}
NDK=${ANDROID_NDK_HOME:-}
FORCE=0

MBEDTLS_VERSION=3.6.7
MBEDTLS_TARBALL="mbedtls-$MBEDTLS_VERSION.tar.bz2"
MBEDTLS_URL="https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-$MBEDTLS_VERSION/$MBEDTLS_TARBALL"
MBEDTLS_SHA256=a7e8bcbec0e6f761b4af24f25677626b35f762f68eef79c08677a363212d11f6

LZ4_VERSION=1.10.0
LZ4_TARBALL="lz4-$LZ4_VERSION.tar.gz"
LZ4_URL="https://github.com/lz4/lz4/releases/download/v$LZ4_VERSION/$LZ4_TARBALL"
LZ4_SHA256=537512904744b35e232912055ccf8ec66d768639ff3abe5788d90d792ec5f48b

usage() {
    sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --abi) ABIS=$2; shift 2 ;;
        --abi=*) ABIS=${1#*=}; shift ;;
        --api) API=$2; shift 2 ;;
        --api=*) API=${1#*=}; shift ;;
        --ndk) NDK=$2; shift 2 ;;
        --ndk=*) NDK=${1#*=}; shift ;;
        --out) OUT=$2; shift 2 ;;
        --out=*) OUT=${1#*=}; shift ;;
        --cache-dir) CACHE=$2; shift 2 ;;
        --cache-dir=*) CACHE=${1#*=}; shift ;;
        --jobs|-j) JOBS=$2; shift 2 ;;
        --jobs=*|-j=*) JOBS=${1#*=}; shift ;;
        --force) FORCE=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

# ---- NDK discovery --------------------------------------------------------
# Pin the NDK that shipped these archives unless the caller chooses another.
if [ -z "$NDK" ] && [ -d "$HOME/Android/Sdk/ndk/28.2.13676358" ]; then
    NDK="$HOME/Android/Sdk/ndk/28.2.13676358"
fi
if [ -z "$NDK" ] && [ -n "${ANDROID_NDK_ROOT:-}" ]; then
    NDK=$ANDROID_NDK_ROOT
fi
if [ -z "$NDK" ] && [ -d "$HOME/Android/Sdk/ndk" ]; then
    NDK=$(ls -1 "$HOME/Android/Sdk/ndk" 2>/dev/null | sort -V 2>/dev/null | tail -n 1 || true)
    [ -n "$NDK" ] && NDK="$HOME/Android/Sdk/ndk/$NDK"
fi
if [ -z "$NDK" ] || [ ! -f "$NDK/build/cmake/android.toolchain.cmake" ]; then
    echo "error[E_ANDROID_UNSUPPORTED]: usable Android NDK not found (set ANDROID_NDK_HOME or --ndk)" >&2
    exit 1
fi

HOST_TAG=linux-x86_64
TOOLBIN="$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin"
for tool in clang llvm-ar llvm-strip llvm-readelf llvm-nm; do
    if [ ! -x "$TOOLBIN/$tool" ]; then
        echo "error: missing NDK tool $TOOLBIN/$tool" >&2
        exit 1
    fi
done
export PATH="$TOOLBIN:$PATH"

if ! command -v cmake >/dev/null 2>&1; then
    echo "error: cmake not found in PATH" >&2
    exit 1
fi
if ! command -v ninja >/dev/null 2>&1; then
    echo "error: ninja not found in PATH" >&2
    exit 1
fi
if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    echo "error: neither curl nor wget is available" >&2
    exit 1
fi

mkdir -p "$CACHE" "$OUT"

hash_file() {
    # sha256sum is present on the Linux NDK host; shasum is a fallback.
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

download() {
    url=$1
    dest=$2
    want=$3
    name=$(basename "$dest")
    if [ -f "$dest" ]; then
        got=$(hash_file "$dest")
        if [ "$got" = "$want" ]; then
            echo "SINTER_PREBUILT_SOURCE cache=hit name=$name sha256=$got"
            return 0
        fi
        echo "warning: cached $name has wrong SHA256 ($got), re-downloading" >&2
        rm -f "$dest"
    fi
    tmp="$dest.part"
    rm -f "$tmp"
    echo "SINTER_PREBUILT_SOURCE fetch=$url"
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 --connect-timeout 20 -o "$tmp" "$url"
    else
        wget -O "$tmp" "$url"
    fi
    got=$(hash_file "$tmp")
    if [ "$got" != "$want" ]; then
        echo "error: SHA256 mismatch for $name" >&2
        echo "  expected: $want" >&2
        echo "  actual:   $got" >&2
        rm -f "$tmp"
        exit 1
    fi
    mv "$tmp" "$dest"
    echo "SINTER_PREBUILT_SOURCE cache=stored name=$name sha256=$got"
}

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

clang_for_abi() {
    triple=$(triple_for_abi "$1") || return 1
    echo "$TOOLBIN/$triple-clang"
}

verify_archive() {
    abi=$1
    file=$2
    want_machine=$(machine_for_abi "$abi") || return 1
    if [ ! -f "$file" ]; then
        echo "error: missing archive $file" >&2
        return 1
    fi
    hdr=$("$TOOLBIN/llvm-readelf" -h "$file" 2>&1) || {
        echo "error: llvm-readelf failed for $file" >&2
        return 1
    }
    machines=$(printf '%s\n' "$hdr" | sed -n 's/^[[:space:]]*Machine:[[:space:]]*//p' | sort -u)
    types=$(printf '%s\n' "$hdr" | sed -n 's/^[[:space:]]*Type:[[:space:]]*//p' | sed 's/[[:space:]].*//' | sort -u)
    if [ "$machines" != "$want_machine" ]; then
        echo "error: $file has ABI machine '$machines', want '$want_machine'" >&2
        return 1
    fi
    if [ "$types" != "REL" ]; then
        echo "error: $file contains non-relocatable objects (types: $types)" >&2
        return 1
    fi
    # An archive must be exactly the archive, never a shared object or a
    # symlink to one.
    if [ -L "$file" ]; then
        echo "error: $file is a symlink, refusing shared-object alias" >&2
        return 1
    fi
    members=$("$TOOLBIN/llvm-ar" t "$file" | wc -l | tr -d ' ')
    if [ "$members" = 0 ]; then
        echo "error: $file has no members" >&2
        return 1
    fi
    return 0
}

build_mbedtls() {
    abi=$1
    cc=$(clang_for_abi "$abi") || return 1
    bd="$CACHE/build/$abi/mbedtls-$MBEDTLS_VERSION"
    src="$CACHE/src/mbedtls-$MBEDTLS_VERSION"
    rm -rf "$bd"
    echo "SINTER_PREBUILT_BUILD abi=$abi component=mbedtls version=$MBEDTLS_VERSION cc=$cc"
    cmake -S "$src" -B "$bd" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
        -DANDROID_NDK="$NDK" \
        -DANDROID_ABI="$abi" \
        -DANDROID_PLATFORM="android-$API" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="-fPIC -ffunction-sections -fdata-sections" \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
        -DENABLE_PROGRAMS=OFF \
        -DENABLE_TESTING=OFF \
        -DUSE_STATIC_MBEDTLS_LIBRARY=ON \
        -DUSE_SHARED_MBEDTLS_LIBRARY=OFF \
        -DMBEDTLS_FATAL_WARNINGS=OFF \
        -DDISABLE_PACKAGE_CONFIG_AND_INSTALL=ON \
        -DCMAKE_WARN_DEPRECATED=OFF >/dev/null
    cmake --build "$bd" --parallel "$JOBS" --target mbedtls mbedx509 mbedcrypto >/dev/null
    libdir="$OUT/$abi/lib"
    incdir="$OUT/$abi/include"
    mkdir -p "$libdir" "$incdir"
    for lib in mbedtls mbedx509 mbedcrypto; do
        cp "$bd/library/lib$lib.a" "$libdir/lib$lib.a"
        "$TOOLBIN/llvm-strip" -g "$libdir/lib$lib.a"
        verify_archive "$abi" "$libdir/lib$lib.a"
    done
}

build_lz4() {
    abi=$1
    cc=$(clang_for_abi "$abi") || return 1
    bd="$CACHE/build/$abi/lz4-$LZ4_VERSION"
    src="$CACHE/src/lz4-$LZ4_VERSION"
    rm -rf "$bd"
    echo "SINTER_PREBUILT_BUILD abi=$abi component=lz4 version=$LZ4_VERSION cc=$cc"
    cmake -S "$src/build/cmake" -B "$bd" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
        -DANDROID_NDK="$NDK" \
        -DANDROID_ABI="$abi" \
        -DANDROID_PLATFORM="android-$API" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="-fPIC -ffunction-sections -fdata-sections" \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
        -DBUILD_SHARED_LIBS=OFF \
        -DBUILD_STATIC_LIBS=ON \
        -DLZ4_BUILD_CLI=OFF \
        -DLZ4_POSITION_INDEPENDENT_LIB=ON \
        -DCMAKE_WARN_DEPRECATED=OFF >/dev/null
    cmake --build "$bd" --parallel "$JOBS" --target lz4_static >/dev/null
    libdir="$OUT/$abi/lib"
    mkdir -p "$libdir"
    # The CMake target writes liblz4.a on Unix.
    cp "$bd/liblz4.a" "$libdir/liblz4.a"
    "$TOOLBIN/llvm-strip" -g "$libdir/liblz4.a"
    verify_archive "$abi" "$libdir/liblz4.a"
}

install_headers() {
    abi=$1
    cc=$(clang_for_abi "$abi") || return 1
    src="$CACHE/src/mbedtls-$MBEDTLS_VERSION"
    incdir="$OUT/$abi/include"
    rm -rf "$incdir"
    mkdir -p "$incdir"
    probe="$CACHE/build/probe-$abi.c"
    dep="$CACHE/build/probe-$abi.d"
    cat > "$probe" <<'EOF'
#include <mbedtls/pk.h>
#include <mbedtls/entropy.h>
#include <mbedtls/ctr_drbg.h>
#include <mbedtls/x509_crt.h>
#include <mbedtls/x509.h>
#include <mbedtls/rsa.h>
#include <mbedtls/ecp.h>
#include <mbedtls/md.h>
int main(void) { return 0; }
EOF
    "$cc" -M -I "$src/include" "$probe" > "$dep"
    # Copy only the mbedTLS headers the compiler really needs, preserving the
    # mbedtls/ and psa/ directory structure.  This keeps the prebuilt tiny while
    # still covering every transitive include of the headers used by pki.sinter.
    grep -o "$src/include/[^ ]*" "$dep" | sort -u | while IFS= read -r h; do
        rel=${h#"$src/include/"}
        mkdir -p "$incdir/$(dirname "$rel")"
        cp "$h" "$incdir/$rel"
    done
    cp "$CACHE/src/lz4-$LZ4_VERSION/lib/lz4.h" "$incdir/lz4.h"
    # License notices travel with the vendored headers.
    cp "$src/LICENSE" "$incdir/LICENSE.mbedtls"
    cp "$CACHE/src/lz4-$LZ4_VERSION/lib/LICENSE" "$incdir/LICENSE.lz4"
}

prepare_sources() {
    download "$MBEDTLS_URL" "$CACHE/$MBEDTLS_TARBALL" "$MBEDTLS_SHA256"
    download "$LZ4_URL" "$CACHE/$LZ4_TARBALL" "$LZ4_SHA256"
    mkdir -p "$CACHE/src"
    if [ "$FORCE" = 1 ] || [ ! -d "$CACHE/src/mbedtls-$MBEDTLS_VERSION" ]; then
        rm -rf "$CACHE/src/mbedtls-$MBEDTLS_VERSION"
        tar xjf "$CACHE/$MBEDTLS_TARBALL" -C "$CACHE/src"
    fi
    if [ "$FORCE" = 1 ] || [ ! -d "$CACHE/src/lz4-$LZ4_VERSION" ]; then
        rm -rf "$CACHE/src/lz4-$LZ4_VERSION"
        tar xzf "$CACHE/$LZ4_TARBALL" -C "$CACHE/src"
    fi
}

summary_file="$OUT/manifest.txt"
: > "$summary_file"
echo "# Generated by tools/android/build_prebuilt.sh; do not edit." >> "$summary_file"
echo "# mbedtls=$MBEDTLS_VERSION sha256=$MBEDTLS_SHA256" >> "$summary_file"
echo "# lz4=$LZ4_VERSION sha256=$LZ4_SHA256" >> "$summary_file"

prepare_sources

ok_abis=""
for abi in $ABIS; do
    triple=$(triple_for_abi "$abi") || {
        echo "error: unsupported ABI '$abi' (want arm64-v8a, armeabi-v7a, x86_64, x86)" >&2
        exit 2
    }
    echo "SINTER_PREBUILT_START abi=$abi triple=$triple api=$API"
    build_mbedtls "$abi"
    build_lz4 "$abi"
    install_headers "$abi"
    libdir="$OUT/$abi/lib"
    total=0
    for f in "$libdir"/*.a; do
        bytes=$(wc -c < "$f" | tr -d ' ')
        total=$((total + bytes))
        echo "SINTER_PREBUILT_ARCHIVE abi=$abi file=$(basename "$f") bytes=$bytes"
        echo "$abi $(basename "$f") $bytes" >> "$summary_file"
    done
    echo "SINTER_PREBUILT_DONE abi=$abi archives=$(ls -1 "$libdir"/*.a | wc -l | tr -d ' ') total_bytes=$total"
    ok_abis="$ok_abis $abi"
done

echo "SINTER_PREBUILT_SUMMARY status=ok abis=$(echo "$ok_abis" | sed 's/^ //') ndk=$NDK api=$API out=$OUT"
