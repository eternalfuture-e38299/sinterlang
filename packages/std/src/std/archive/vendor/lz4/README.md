# Vendored LZ4

`lz4.c`, `lz4.h`, `lz4hc.c` and `lz4hc.h` are vendored from LZ4 **1.10.0**
(`https://github.com/lz4/lz4`, tag `v1.10.0`). The block API and high-compression
API are used by `std.archive.lz4`.

- License: BSD 2-Clause (`LICENSE` copied from upstream `lib/LICENSE`).
- Build: `src/sinter/src/main.sinter` adds `lz4.c` and `lz4hc.c` to the generated
  CMake target when the module is used. No `liblz4.a` is downloaded and no
  `liblz4.so` is loaded.
- SHA-256:
  - `lz4.c` `9396f7de527bc8435de9c7569fb7998e56545a84b4f3c2d808c0235c01774539`
  - `lz4.h` `26b82efc53d1570f3b54eef02e9c4764c1ad374ff03cac04e2ced5ea4d4c552f`
  - `lz4hc.c` `126cafafdb91767e6e55238298a910903851b35b2cee27ce80ae2280469ee232`
  - `lz4hc.h` `e43824e8a9ba16f54100c4ccbccfa5782a858ca9ab83c48aac303fea3e76e21e`
