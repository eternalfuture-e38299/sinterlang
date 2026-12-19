#!/bin/sh
set -eu
cd lib
"$SINTER" build -j2
# Turn the generated declaration module into a runtime-dlopen binding.
# The consumer must then load libmlib.so with dlopen/dlsym without adding
# `-lmlib` or a DT_NEEDED entry.
sed -i '1i // sinterlib dlopen' mlib.sinterlib
