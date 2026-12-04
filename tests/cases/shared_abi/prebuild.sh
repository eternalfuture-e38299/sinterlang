#!/bin/sh
# Build the shared library that the consumer and the C client link against.
set -eu
cd lib
"$SINTER" build
