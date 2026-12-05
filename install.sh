#!/bin/sh
# Install the Sinter toolchain, the standard library and all built-in packages.
#
# Usage:
#   sh install.sh [--prefix DIR] [--jobs N] [--help]
#   PREFIX=~/.local SINTER=/path/to/sinter sh install.sh
#
# Works in two situations:
#   1. Source checkout (packages/ present): builds sinter/sinterd/sinter-lsp
#      from source with a bootstrap compiler, then installs every package.
#   2. Release bundle (binaries + packages/std next to this script): copies
#      the binaries and installs std directly — no C compiler required.
#
# If a source checkout has no bootstrap compiler, the script downloads the
# matching prebuilt release for this platform from GitHub automatically.
set -eu

usage() {
    cat <<EOF
Sinter installer

Usage: sh install.sh [options]
  --prefix DIR   install location (default: \$HOME/.sinter, or \$PREFIX)
  --jobs N       parallel build jobs (default: CPU count)
  --help         show this help

Environment:
  PREFIX, SINTER (bootstrap compiler), CC, SINTER_JOBS, SINTER_NO_DOWNLOAD=1
EOF
}

# ---------- helpers ---------------------------------------------------------
say() { printf '%s\n' "$*"; }
fail() { echo "error: $*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

PREFIX=${PREFIX:-}
JOBS=${SINTER_JOBS:-}
while [ $# -gt 0 ]; do
    case "$1" in
        --prefix) [ $# -ge 2 ] || fail "--prefix needs a value"; PREFIX=$2; shift 2 ;;
        --jobs)   [ $# -ge 2 ] || fail "--jobs needs a value";   JOBS=$2;   shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PREFIX=${PREFIX:-$HOME/.sinter}
# Make relative prefixes absolute before writing sinter-env.sh; otherwise the
# generated PATH/SINTER_STD entries would be interpreted from the caller's
# current directory.
case "$PREFIX" in
    /*) ;;
    *) PREFIX=$PWD/$PREFIX ;;
esac
mkdir -p "$PREFIX"
PREFIX=$(CDPATH= cd -- "$PREFIX" && pwd)
JOBS=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)}
CC=${CC:-cc}
VERSION=$(cat "$ROOT/VERSION" 2>/dev/null || echo 0.0.0)
REPO=https://github.com/eternalfuture-e38299/sinterlang

release_name() {
    os=$(lower "$(uname -s)")
    arch=$(lower "$(uname -m)")
    case "$os" in
        linux*)  plat=linux ;;
        darwin*) plat=macos ;;
        mingw*|msys*|cygwin*) plat=windows ;;
        *) fail "unsupported platform: $os" ;;
    esac
    case "$arch" in
        x86_64|amd64) a=x64 ;;
        aarch64|arm64) a=arm64 ;;
        armv7*|armv6*|arm) a=arm ;;
        i386|i486|i586|i686) a=x86 ;;
        *) fail "unsupported architecture: $arch" ;;
    esac
    printf '%s.%s' "$plat" "$a"
}

download_release() {
    name=$(release_name)
    tmp=${TMPDIR:-/tmp}/sinter-install-$$
    mkdir -p "$tmp"
    url="$REPO/releases/download/v$VERSION/$name.zip"
    say "== downloading prebuilt toolchain: $url =="
    if have curl; then
        curl -fL --retry 3 -o "$tmp/$name.zip" "$url" || fail "download failed: $url"
    elif have wget; then
        wget -q -O "$tmp/$name.zip" "$url" || fail "download failed: $url"
    else
        fail "need curl or wget to download the toolchain (or set SINTER)"
    fi
    if have unzip; then
        (cd "$tmp" && unzip -q -o "$name.zip")
    else
        fail "need unzip to extract the toolchain"
    fi
    printf '%s' "$tmp"
}

# ---------- locate a bootstrap compiler -------------------------------------
BOOT_SINTER=${SINTER:-}
if [ -z "$BOOT_SINTER" ]; then
    if have sinter; then
        BOOT_SINTER=$(command -v sinter)
    elif [ -x "$ROOT/bin/sinter" ]; then
        BOOT_SINTER="$ROOT/bin/sinter"           # release bundle
    elif [ -x "$ROOT/sinter" ]; then
        BOOT_SINTER="$ROOT/sinter"               # extracted release root
    elif [ -x "$ROOT/src/sinter/build/cmake/sinter" ]; then
        BOOT_SINTER="$ROOT/src/sinter/build/cmake/sinter"
    fi
fi

SOURCE_MODE=no
[ -f "$ROOT/src/sinter/src/main.sinter" ] && SOURCE_MODE=yes

# In source mode we still need a compiler; download one if none was found.
DOWNLOADED=""
if [ -z "$BOOT_SINTER" ] && [ "$SOURCE_MODE" = yes ] && [ "${SINTER_NO_DOWNLOAD:-0}" != 1 ]; then
    DOWNLOADED=$(download_release)
    BOOT_SINTER="$DOWNLOADED/sinter"
fi
[ -x "$BOOT_SINTER" ] || fail "no bootstrap sinter found (set SINTER=...)"

mkdir -p "$PREFIX/bin" "$PREFIX/packages"
export SINTER_HOME="$PREFIX" CC

# ---------- install toolchain -----------------------------------------------
if [ -n "$DOWNLOADED" ]; then
    say "== using prebuilt toolchain from $DOWNLOADED =="
    for p in sinter sinterd sinter-lsp; do
        [ -f "$DOWNLOADED/$p" ] || continue
        cp "$DOWNLOADED/$p" "$PREFIX/bin/$p"
        chmod +x "$PREFIX/bin/$p"
    done
elif [ -x "$ROOT/bin/sinter" ] && [ -x "$ROOT/bin/sinter-lsp" ]; then
    say "== copying bundled toolchain =="
    for p in sinter sinterd sinter-lsp; do
        [ -f "$ROOT/bin/$p" ] || continue
        cp "$ROOT/bin/$p" "$PREFIX/bin/$p"
        chmod +x "$PREFIX/bin/$p"
    done
elif [ -x "$ROOT/sinter" ] && [ -x "$ROOT/sinter-lsp" ]; then
    say "== copying release toolchain =="
    for p in sinter sinterd sinter-lsp; do
        [ -f "$ROOT/$p" ] || continue
        cp "$ROOT/$p" "$PREFIX/bin/$p"
        chmod +x "$PREFIX/bin/$p"
    done
else
    have "$CC" || fail "C compiler not found: $CC"
    for p in sinter sinterd sinter-lsp; do
        build_dir=$ROOT/build/install/$p
        rm -rf "$build_dir"; mkdir -p "$build_dir"
        say "== building $p =="
        (
            cd "$ROOT/src/$p"
            SINTER_BUILD_DIR="$build_dir" SINTER_OPT=z \
                "$BOOT_SINTER" build -j "$JOBS" --opt=z
        )
        artifact=$build_dir/$p
        [ -f "$artifact" ] || artifact=$artifact.exe
        [ -f "$artifact" ] || fail "missing built artifact for $p"
        cp "$artifact" "$PREFIX/bin/$p"
        chmod +x "$PREFIX/bin/$p" 2>/dev/null || true
    done
fi

if have llvm-strip; then
    for p in sinter sinterd sinter-lsp; do llvm-strip --strip-all "$PREFIX/bin/$p" 2>/dev/null || true; done
elif have strip; then
    for p in sinter sinterd sinter-lsp; do strip "$PREFIX/bin/$p" 2>/dev/null || true; done
fi

# ---------- install std and built-in packages -------------------------------
STD_VERSION=$(sed -n 's/^version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' \
    "$ROOT/packages/std/sinter.toml" 2>/dev/null | head -n 1)
[ -n "$STD_VERSION" ] || fail "cannot read std version from packages/std/sinter.toml"

pkgs=""
if [ -d "$ROOT/packages" ]; then
    for pkg in "$ROOT"/packages/*; do
        [ -f "$pkg/sinter.toml" ] && pkgs="$pkgs $pkg"
    done
fi
[ -n "$pkgs" ] || fail "no installable packages found under $ROOT/packages"

for pkg in $pkgs; do
    [ -f "$pkg/sinter.toml" ] || continue
    name=$(sed -n 's/^name[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$pkg/sinter.toml" | head -n 1)
    version=$(sed -n 's/^version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$pkg/sinter.toml" | head -n 1)
    [ -n "$name" ] || name=$(basename "$pkg")
    [ -n "$version" ] || version=0.0.0
    dest=$PREFIX/packages/$name/$version
    rm -rf "$dest"; mkdir -p "$dest"
    cp "$pkg/sinter.toml" "$dest/sinter.toml"
    if [ -d "$pkg/src" ]; then cp -R "$pkg/src" "$dest/src"; fi
    for src in "$pkg"/*.sinter; do
        [ -f "$src" ] || continue
        case "$(basename "$src")" in f*.sinter) continue ;; esac
        cp "$src" "$dest/"
    done
    [ -f "$pkg/LICENSE" ] && cp "$pkg/LICENSE" "$dest/LICENSE"
    if [ "$name" != std ] && [ -f "$dest/sinter.toml" ]; then
        tmp=$dest/sinter.toml.tmp
        sed "s#source = \"path:../std\"#source = \"path:../../std/$STD_VERSION\"#" \
            "$dest/sinter.toml" > "$tmp" && mv "$tmp" "$dest/sinter.toml"
    fi
    if have python3; then
        python3 - "$dest" <<'PY'
import os, sys
root = sys.argv[1]

def keep_comment(line):
    # Comments are normally minified away, but these carry semantics or
    # licensing information and must survive installation.
    text = line.lstrip()
    return text.startswith(("// @", "// sinterlib ",
                            "// SPDX-", "// Copyright", "// (c) "))

for dp, _, files in os.walk(root):
    for name in files:
        if not name.endswith(".sinter"): continue
        path = os.path.join(dp, name)
        with open(path, "r", encoding="utf-8") as f:
            lines = f.read().splitlines()
        out = [l for l in lines
               if l.strip() and (not l.lstrip().startswith("//") or keep_comment(l))]
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(out) + "\n")
PY
    fi
    say "installed $name $version"
done

[ -f "$PREFIX/packages/std/$STD_VERSION/src/std.sinter" ] || \
    fail "std package was not installed correctly"

# ---------- environment file and verification -------------------------------
cat > "$PREFIX/sinter-env.sh" <<EOF
# Source this file: . $PREFIX/sinter-env.sh
export PATH="$PREFIX/bin:\$PATH"
export SINTER_HOME="$PREFIX"
export SINTER_STD="$PREFIX/packages/std/$STD_VERSION"
EOF

PATH=$PREFIX/bin:$PATH
export PATH
say ""
"$PREFIX/bin/sinter" --version || fail "sinter verification failed"
"$PREFIX/bin/sinter-lsp" --version || fail "sinter-lsp verification failed"
cat <<EOF

Sinter $VERSION installed to $PREFIX

Add to your shell (or source $PREFIX/sinter-env.sh):
  export PATH="$PREFIX/bin:\$PATH"
  export SINTER_HOME="$PREFIX"
  export SINTER_STD="$PREFIX/packages/std/$STD_VERSION"

Tools: sinter, sinterd, sinter-lsp
Std:   $PREFIX/packages/std/$STD_VERSION
EOF
