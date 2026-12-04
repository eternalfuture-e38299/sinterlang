#!/bin/sh
# Make the relative `path:` dependency independent of where the case is copied.
set -eu
root=${ROOT:-}
if [ -z "$root" ] && [ -n "${SINTER_TEST_WORK:-}" ] && [ -f "$SINTER_TEST_WORK/packages/std/sinter.toml" ]; then
    root=$SINTER_TEST_WORK
fi
if [ -z "$root" ]; then
    d=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
    while [ "$d" != "/" ]; do
        if [ -f "$d/packages/std/sinter.toml" ]; then root=$d; break; fi
        d=$(dirname "$d")
    done
fi
if [ -n "$root" ]; then
    tmp="$PWD/.sinter.toml.tmp"
    sed "s|source = \"path:[^\"]*\"|source = \"path:$root/packages/std\"|" sinter.toml > "$tmp"
    mv "$tmp" sinter.toml
fi
