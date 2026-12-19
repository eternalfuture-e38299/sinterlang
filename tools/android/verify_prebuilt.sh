#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# End-to-end verification of tools/android/prebuilt.
#
# For each ABI this configures and builds a real Sinter project that imports
# both std.crypto.pki (static mbedTLS) and std.archive.lz4 (static LZ4), then:
#
#   * checks the resulting executable's ELF machine,
#   * checks ldd/readelf NEEDED against the bionic whitelist,
#   * checks that mbedTLS and LZ4 symbols were actually pulled from the
#     static archives,
#   * runs `sinter --print-link` and requires the Android archive audit to pass.
#
# Examples:
#   tools/android/verify_prebuilt.sh
#   tools/android/verify_prebuilt.sh --abis arm64-v8a,armeabi-v7a,x86_64,x86
#   tools/android/verify_prebuilt.sh --std /path/to/packages/std
#   tools/android/verify_prebuilt.sh --project /path/to/project --build
#
# Nothing is installed or committed; the scratch project lives under
# <repo>/build/android/verify-project unless --project is supplied.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
PREBUILT=${SINTER_ANDROID_PREBUILT_DIR:-"$ROOT/tools/android/prebuilt"}
PROJECT=""
ABIS="arm64-v8a armeabi-v7a x86_64 x86"
API=24
NDK=${ANDROID_NDK_HOME:-}
SINTER_BIN=${SINTER_BIN:-}
JOBS=${SINTER_JOBS:-4}
STD_DIR=""

usage() {
    sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --abi|--abis) ABIS=$2; shift 2 ;;
        --abi=*|--abis=*) ABIS=${1#*=}; shift ;;
        --api) API=$2; shift 2 ;;
        --api=*) API=${1#*=}; shift ;;
        --ndk) NDK=$2; shift 2 ;;
        --ndk=*) NDK=${1#*=}; shift ;;
        --prebuilt) PREBUILT=$2; shift 2 ;;
        --prebuilt=*) PREBUILT=${1#*=}; shift ;;
        --project) PROJECT=$2; shift 2 ;;
        --project=*) PROJECT=${1#*=}; shift ;;
        --sinter) SINTER_BIN=$2; shift 2 ;;
        --sinter=*) SINTER_BIN=${1#*=}; shift ;;
        --std) STD_DIR=$2; shift 2 ;;
        --std=*) STD_DIR=${1#*=}; shift ;;
        --jobs|-j) JOBS=$2; shift 2 ;;
        --jobs=*|-j=*) JOBS=${1#*=}; shift ;;
        --build) shift ;;  # accepted for symmetry; the script always builds
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done
ABIS=$(echo "$ABIS" | tr ',' ' ')

if [ -z "$NDK" ] && [ -d "$HOME/Android/Sdk/ndk/28.2.13676358" ]; then
    NDK="$HOME/Android/Sdk/ndk/28.2.13676358"
fi
if [ -z "$NDK" ] && [ -n "${ANDROID_NDK_ROOT:-}" ]; then
    NDK=$ANDROID_NDK_ROOT
fi
if [ -z "$NDK" ]; then
    echo "error: Android NDK not found (set ANDROID_NDK_HOME or --ndk)" >&2
    exit 1
fi

find_sinter() {
    if [ -n "$SINTER_BIN" ] && [ -x "$SINTER_BIN" ]; then echo "$SINTER_BIN"; return 0; fi
    for c in "$ROOT/src/sinter/build/cmake/sinter" "$ROOT/build/cmake/sinter"; do
        if [ -x "$c" ]; then echo "$c"; return 0; fi
    done
    if command -v sinter >/dev/null 2>&1; then command -v sinter; return 0; fi
    return 1
}
SINTER_BIN=$(find_sinter) || {
    echo "error: sinter binary not found; pass --sinter <path>" >&2
    exit 1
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

TOOLBIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
if [ ! -x "$TOOLBIN/llvm-readelf" ]; then
    echo "error: missing $TOOLBIN/llvm-readelf" >&2
    exit 1
fi
mkdir -p "$ROOT/build/android"

# ---- scratch project ------------------------------------------------------
if [ -z "$STD_DIR" ]; then
    STD_DIR="$ROOT/packages/std"
fi
if [ ! -f "$STD_DIR/sinter.toml" ]; then
    echo "error: std package not found at $STD_DIR" >&2
    exit 1
fi

if [ -z "$PROJECT" ]; then
    PROJECT="$ROOT/build/android/verify-project"
    rm -rf "$PROJECT"
    mkdir -p "$PROJECT/src"
    cat > "$PROJECT/sinter.toml" <<EOF
[package]
name = "android_prebuilt_smoke"
version = "0.1.0"
entry = "src/main.sinter"
features = ["full"]

[dependencies]
std = { version = "1.9.0", source = "path:$STD_DIR" }
EOF
    cat > "$PROJECT/src/main.sinter" <<'EOF'
module android_prebuilt_smoke
import std
import std.crypto.pki
import std.archive.lz4

fun main(): void {
    // Touching both modules forces the linker to pull symbols from the static
    // mbedTLS and LZ4 archives.  The binary is inspected, not executed.
    if pkiBackend() != "mbedtls" { throw "unexpected pki backend" }
    if !lz4Available() { throw "static liblz4 not linked" }
    val text = "sinter android prebuilt lz4"
    val packed = lz4Compress(text.toBytes())
    if lz4Decompress(packed).toString("utf8") != text { throw "lz4 roundtrip failed" }
    val key = ecGenerate("p-256")
    if key.indexOf("PRIVATE KEY") < 0 { throw "mbedtls EC key generation failed" }
    println("ok")
}
EOF
fi
if [ ! -f "$PROJECT/sinter.toml" ]; then
    echo "error: $PROJECT has no sinter.toml" >&2
    exit 1
fi

fail=0
ok_abis=""
for abi in $ABIS; do
    want=$(machine_for_abi "$abi") || {
        echo "error: unsupported ABI '$abi'" >&2
        exit 2
    }
    echo "SINTER_ANDROID_VERIFY_START abi=$abi api=$API ndk=$NDK"
    if ! "$ROOT/tools/android/build.sh" \
        --project "$PROJECT" --abi "$abi" --api "$API" --ndk "$NDK" \
        --prebuilt "$PREBUILT" --sinter "$SINTER_BIN" --build \
        > "$ROOT/build/android/verify-$abi-build.log" 2>&1; then
        echo "SINTER_ANDROID_VERIFY abi=$abi status=fail stage=build log=$ROOT/build/android/verify-$abi-build.log" >&2
        tail -40 "$ROOT/build/android/verify-$abi-build.log" >&2
        fail=1
        continue
    fi

    artifact="$PROJECT/build/android/$abi/build/android_prebuilt_smoke"
    if [ ! -f "$artifact" ]; then
        # Fall back to the package name if the project was supplied by hand.
        artifact=$(find "$PROJECT/build/android/$abi/build" -maxdepth 1 -type f -perm -u+x 2>/dev/null | head -n 1 || true)
    fi
    if [ -z "$artifact" ] || [ ! -f "$artifact" ]; then
        echo "SINTER_ANDROID_VERIFY abi=$abi status=fail stage=artifact" >&2
        fail=1
        continue
    fi

    machine=$("$TOOLBIN/llvm-readelf" -h "$artifact" | sed -n 's/^[[:space:]]*Machine:[[:space:]]*//p' | sort -u)
    needed=$("$TOOLBIN/llvm-readelf" -d "$artifact" | sed -n 's/.*Shared library: \[\(.*\)\].*/\1/p')
    if [ "$machine" != "$want" ]; then
        echo "SINTER_ANDROID_VERIFY abi=$abi status=fail stage=elf-machine got='$machine' want='$want'" >&2
        fail=1
        continue
    fi
    bad_needed=""
    for n in $needed; do
        case "$n" in
            libc.so|libm.so|libdl.so|liblog.so|libandroid.so) ;;
            libEGL.so|libGLESv3.so|libGLESv2.so) ;;
            *) bad_needed="$bad_needed $n" ;;
        esac
    done
    if [ -n "$bad_needed" ]; then
        echo "SINTER_ANDROID_VERIFY abi=$abi status=fail stage=needed bad='$bad_needed'" >&2
        fail=1
        continue
    fi

    symbols=$("$TOOLBIN/llvm-nm" "$artifact" 2>/dev/null || true)
    have_mbedtls=0
    have_lz4=0
    echo "$symbols" | grep -q 'mbedtls_' && have_mbedtls=1
    echo "$symbols" | grep -q 'LZ4_' && have_lz4=1
    if [ "$have_mbedtls" != 1 ] || [ "$have_lz4" != 1 ]; then
        echo "SINTER_ANDROID_VERIFY abi=$abi status=fail stage=static-symbols mbedtls=$have_mbedtls lz4=$have_lz4" >&2
        fail=1
        continue
    fi

    link_log="$ROOT/build/android/verify-$abi-link.log"
    if ! "$ROOT/tools/android/build.sh" \
        --project "$PROJECT" --abi "$abi" --api "$API" --ndk "$NDK" \
        --prebuilt "$PREBUILT" --sinter "$SINTER_BIN" --print-link \
        > "$link_log" 2>&1; then
        echo "SINTER_ANDROID_VERIFY abi=$abi status=fail stage=print-link log=$link_log" >&2
        tail -20 "$link_log" >&2
        fail=1
        continue
    fi
    if ! grep -q -- '-Wl,-Bstatic' "$link_log" || ! grep -q -- '-lmbedtls' "$link_log"; then
        echo "SINTER_ANDROID_VERIFY abi=$abi status=fail stage=print-link-audit log=$link_log" >&2
        fail=1
        continue
    fi

    artifact_bytes=$(wc -c < "$artifact" | tr -d ' ')
    needed_csv=$(echo "$needed" | tr '\n' ',' | sed 's/,$//')
    echo "SINTER_ANDROID_VERIFY abi=$abi status=ok machine='$machine' needed=$needed_csv mbedtls_symbols=$have_mbedtls lz4_symbols=$have_lz4 artifact_bytes=$artifact_bytes print_link=ok"
    ok_abis="$ok_abis $abi"
done

if [ "$fail" != 0 ]; then
    echo "SINTER_ANDROID_VERIFY_SUMMARY status=fail abis=$(echo "$ABIS" | tr ' ' ',')" >&2
    exit 1
fi
echo "SINTER_ANDROID_VERIFY_SUMMARY status=ok abis=$(echo "$ok_abis" | sed 's/^ //' | tr ' ' ',') project=$PROJECT"
