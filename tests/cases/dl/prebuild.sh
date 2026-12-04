#!/bin/sh
set -eu
${CC:-cc} -shared -fPIC -O2 -o plugin.so plugin.c
# The runner's working directory is implementation-defined; bake an absolute
# path into the copied test source so the same case works everywhere.
sed -i "s|@PLUGIN@|$PWD/plugin.so|g" src/main.sinter expect.txt
