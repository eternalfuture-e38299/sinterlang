#!/bin/sh
# Build the dynamic library the case links against.  `sinter build` writes
# `lib/mlib.sinterlib` next to the manifest and `lib/build/cmake/libmlib.so`.
set -eu
cd lib
"$SINTER" build
