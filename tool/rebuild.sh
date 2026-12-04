#!/bin/sh
# Bootstrap the fused `sinter` binary from the Sinter sources in this repo.
#
# Usage:
#   BOOT=/path/to/working/sinter sh tool/rebuild.sh
#
# BOOT defaults to the installed binary. The script is a two-stage bootstrap:
#
#   1. compile the sources with BOOT at -O0 into a small, fast stage-1 compiler;
#   2. compile the sources again with that stage-1 compiler at -O3.
#
# Stage 1 must stay at -O0: it is the pass that has to survive whatever the old
# compiler emits, and it only exists to produce a trustworthy optimizer.  The
# final binary is the -O3 build, which is what gets installed.
#
# Set STAGE1_OPT/STAGE2_OPT to override (e.g. STAGE1_OPT=0 STAGE2_OPT=s).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BOOT=${BOOT:-/home/eternalfuture/bin/sinter/sinter}
OUT=${OUT:-/tmp/opencode/bin/sinter}
TMP=${TMP:-/tmp/opencode/bootstrap}
VERSION=$(cat "$ROOT/src/version.txt")
STAGE1_OPT=${STAGE1_OPT:-0}
STAGE2_OPT=${STAGE2_OPT:-3}
STAGE1=${STAGE1:-$TMP/sinter-stage1}

mkdir -p "$(dirname "$OUT")" "$TMP"

cd "$ROOT"
cp packages/std/src/std.sinter "$TMP/std_full.sinter"
# A bootstrap compiler old enough to lack i128 print overloads needs them
# hidden for one pass; restore immediately after generation.
sed -i '/std_println_i128/d; /std_println_u128/d; /std_print_i128/d; /std_print_u128/d' packages/std/src/std.sinter

# $(1)=compiler $(2)=opt level $(3)=output directory
compile_stage() {
    mkdir -p "$3"
    "$1" compile src/sinter/src/main.sinter -o "$3" \
      --emit-sources-list "$3/sources.cmake" \
      --manifest src/sinter/sinter.toml \
      -I packages/std/src -I packages/std \
      -I src/libs/compiler/src -I src/libs/compiler \
      -I src/libs/syntax/src -I src/libs/syntax \
      -I src/libs/sem/src -I src/libs/sem \
      -I src/libs/codegen/src -I src/libs/codegen \
      -I src/libs/sver/src -I src/libs/sver \
      -I src/libs/pkg/src -I src/libs/pkg \
      -I src/libs/sfmt/src -I src/libs/sfmt \
      -I src/libs/cfront/src -I src/libs/cfront \
      -O "$2" > "$3/generate.log" 2>&1
}

link_stage() {
    LINK=$(grep -A2 'Link command' "$1/generate.log" | tail -1 || true)
    if [ -z "$LINK" ]; then
        echo "rebuild.sh: no link command; see $1/generate.log" >&2
        cp "$TMP/std_full.sinter" packages/std/src/std.sinter
        exit 1
    fi
    # Single quotes in the script keep the C string quotes intact through the
    # shell: gcc must see -DSINTER_VERSION_STRING="<version>", not <version>.
    cat > "$TMP/link.sh" <<EOF
$LINK -DSINTER_VERSION_STRING='"$VERSION"' -o $2
EOF
    sh "$TMP/link.sh"
}

# Stage 1: minimal-footprint compiler (-O0, no DCE) built by the bootstrap.
rm -rf "$STAGE1"
compile_stage "$BOOT" "$STAGE1_OPT" "$STAGE1"
link_stage "$STAGE1" "$STAGE1/sinter"
echo "stage1 (-O$STAGE1_OPT): $STAGE1/sinter"

# Stage 2: optimized compiler (-O3) built by stage 1.
rm -rf "$TMP/stage2"
compile_stage "$STAGE1/sinter" "$STAGE2_OPT" "$TMP/stage2"
link_stage "$TMP/stage2" "$OUT"

cp "$TMP/std_full.sinter" packages/std/src/std.sinter
echo "rebuilt: $OUT (-O$STAGE2_OPT)"
