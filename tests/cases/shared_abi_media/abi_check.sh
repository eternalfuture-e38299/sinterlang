#!/bin/sh
set -eu
GEN=lib/build/cmake/gen
LIB=lib/build/cmake
CC=${CC:-cc}
mkdir -p build
"$SINTER" check lib/smedia.sinterlib
printf '#include "sinter_smedia_abi.h"\nint main(void) { return 0; }\n' > build/abi_header_probe.c
"$CC" -std=c17 -pedantic-errors -fsyntax-only -I "$GEN" build/abi_header_probe.c
cp cclient.c.in build/cclient.c
"$CC" -std=c17 -pedantic-errors -I "$GEN" build/cclient.c -L "$LIB" -lsmedia -Wl,-rpath,"$PWD/$LIB" -o build/cclient
./build/cclient
