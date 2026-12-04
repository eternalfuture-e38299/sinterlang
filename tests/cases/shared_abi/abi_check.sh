#!/bin/sh
# Assert the published .sinterlib parses independently and the generated ABI
# header/C client compile and link against the shared object.
set -eu
GEN=lib/build/cmake/gen
LIB=lib/build/cmake
CC=${CC:-cc}
mkdir -p build

"$SINTER" check lib/shabi.sinterlib

# The ABI header must be self-contained.
printf '#include "sinter_shabi_abi.h"\nint main(void) { return 0; }\n' > build/abi_header_probe.c
"$CC" -std=c17 -pedantic-errors -fsyntax-only -I "$GEN" build/abi_header_probe.c

cp cclient.c.in build/cclient.c
"$CC" -std=c17 -pedantic-errors -I "$GEN" build/cclient.c -L "$LIB" -lshabi -Wl,-rpath,"$PWD/$LIB" -o build/cclient
./build/cclient
