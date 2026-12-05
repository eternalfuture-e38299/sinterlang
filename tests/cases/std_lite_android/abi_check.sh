#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Positive std-lite Android compile check.
#
# The generated C for std.lite.android must compile as an Android object for
# at least one NDK ABI.  When the NDK is absent, fall back to a host syntax
# compile with -D__ANDROID__ (no Android headers are required by the module).
set -eu

GEN=build/cmake/gen
SRC=$GEN/sinter_std_lite_android.c
CC=${CC:-cc}

[ -f "$SRC" ] || {
    echo "abi_check: missing generated module: $SRC" >&2
    exit 1
}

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

case "$(uname -s 2>/dev/null || echo unknown)" in
    Linux)  HOST_TAG=linux-x86_64 ;;
    Darwin) HOST_TAG=darwin-x86_64 ;;
    *)      HOST_TAG="" ;;
esac

NDK=$(find_ndk || true)
if [ -n "$NDK" ] && [ -n "$HOST_TAG" ] &&
   [ -x "$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin/aarch64-linux-android24-clang" ]; then
    CLANG="$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin/aarch64-linux-android24-clang"
    echo "abi_check: NDK=$NDK"
    "$CLANG" -std=c99 -O2 -c "$SRC" -I "$GEN" -o build/std_lite_android_arm64.o
    echo "abi_check: arm64-v8a (aarch64-linux-android24) compile OK"

    # Link a tiny probe against the generated object and liblog.  The module
    # has no Android header dependency, so this also checks the declared
    # __android_log_write ABI against the NDK's liblog.
    cat > build/android_link_probe.c <<'EOF'
#include "sinter_runtime.h"
#include "sinter_std_lite_android.h"
int main(void) {
    sinter_string tag;
    tag.data = (char*)"lite";
    tag.len = 4;
    tag.cap = 0;
    tag.owned = 0;
    return androidLogWrite(4, tag, tag);
}
EOF
    "$CLANG" -std=c99 -I "$GEN" build/android_link_probe.c \
        build/std_lite_android_arm64.o -llog -o build/android_link_probe
    echo "abi_check: arm64-v8a link with liblog OK"
else
    echo "abi_check: NDK not found; host fallback (-D__ANDROID__=1, compile only)"
    "$CC" -std=c99 -D__ANDROID__=1 -O2 -c "$SRC" -I "$GEN" -o build/std_lite_android_host_android.o
    echo "abi_check: host -D__ANDROID__ compile OK"
fi
