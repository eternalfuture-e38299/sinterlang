#!/bin/sh
# Tiny dependency-free object cache for the regression driver.
#
# CMake passes a normal compile command.  Generated std C files are identical
# across test projects, so caching by (compiler, flags, source/header contents)
# avoids recompiling the same std modules hundreds of times.
#
# Enabled only when the driver exports SINTER_CC_LAUNCHER to this script.
set -u

CACHE=${SINTER_CC_CACHE:-/tmp/sinter_cc_cache}
mkdir -p "$CACHE" 2>/dev/null || exec "$@"

out=""
dep=""
src=""
keyfile="$CACHE/.key.$$"
: >"$keyfile" || exec "$@"

skip=0
for a in "$@"; do
    if [ "$skip" = 1 ]; then skip=0; continue; fi
    case "$a" in
        -o) skip=1; continue ;;
        -MF) skip=1; depnext=1; continue ;;
        -MT|-MQ) skip=1; continue ;;
        -MD|-MMD|-MP) continue ;;
    esac
    if [ "${depnext:-0}" = 1 ]; then dep=$a; depnext=0; continue; fi
    case "$a" in
        -I*)
            d=${a#-I}
            if [ -d "$d" ]; then
                h=$(find "$d" -maxdepth 2 -type f \( -name '*.h' -o -name '*.inc' \) -exec sha256sum {} + 2>/dev/null | sort | sha256sum | cut -d' ' -f1)
                printf 'I%s\n' "$h" >>"$keyfile"
            else
                printf '%s\n' "$a" >>"$keyfile"
            fi
            ;;
        *.c)
            src=$a
            printf 'S%s\n' "$(sha256sum "$a" 2>/dev/null | cut -d' ' -f1)" >>"$keyfile"
            ;;
        *) printf '%s\n' "$a" >>"$keyfile" ;;
    esac
done

# `-o` and the depfile paths are consumed above; recover the output path.
prev=""
for a in "$@"; do
    if [ "$prev" = "-o" ]; then out=$a; fi
    prev=$a
done
[ -n "$out" ] || { rm -f "$keyfile"; exec "$@"; }

key=$( { command -v "$1" 2>/dev/null || printf '%s' "$1"; cat "$keyfile"; } | sha256sum | cut -d' ' -f1)
rm -f "$keyfile"
obj="$CACHE/$key.o"

if [ -s "$obj" ]; then
    cp "$obj" "$out" || exec "$@"
    if [ -n "$dep" ]; then
        # A conservative one-line depfile is enough for CMake's Makefile
        # generator; generated headers are part of the cache key.
        printf '%s: %s\n' "$out" "$src" >"$dep"
    fi
    exit 0
fi

"$@" || exit $?
if [ -s "$out" ]; then
    tmp="$CACHE/.tmp.$$.o"
    cp "$out" "$tmp" && mv -f "$tmp" "$obj"
fi
exit 0
