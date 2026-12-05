# Vendored Zstandard

`zstd.c` is the trimmed single-file Zstandard **1.5.7** implementation
(`https://github.com/facebook/zstd`, tag `v1.5.7`). It was generated with
upstream's `build/single_file_libs/combine.py` from `zstd-in.c` with the
dictionary-builder sources and the multithreading block removed. `zstd.h` and
`zstd_errors.h` are the public headers from the same release.

- License: BSD-3-Clause or GPLv2; this project uses the BSD option
  (`LICENSE` copied from upstream).
- Build: `src/sinter/src/main.sinter` adds `zstd.c` to the generated CMake
  target when `std.archive.zstd` is used. No `libzstd.a` is downloaded and no
  `libzstd.so` is loaded.
- SHA-256:
  - `zstd.c` `04719ce694e9885f63361be8ba9b3d8fa5b00cef6581419a825bd4923ec27eb1`
  - `zstd.h` `9b4bc8245565c98ccfc61c07749928b57e7c0f6fddb0530c4f6aa1971893d88b`
  - `zstd_errors.h` `66a8c3f71d12ea6e797e4f622f31f3f8f81c41b36f48cad4f5de7d8bfb6aac0a`
