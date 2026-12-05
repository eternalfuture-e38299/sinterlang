# std.archive (nested modules)

Implemented:
- `std.archive.encoding` — Base64, URL-safe Base64, hex and hex dump.
- `std.archive.gzip` — gzip member create/decompress with CRC-32 and ISIZE validation (interoperates with zlib).
- `std.archive.zlib` — zlib stream create/decompress with Adler-32 validation (interoperates with zlib).
- `std.archive.lz4` — size-prefixed LZ4 block compress/decompress plus `lz4CompressHC`, using the vendored `vendor/lz4` sources (LZ4 1.10.0).
- `std.archive.zstd` — Zstandard compress/decompress using the vendored `vendor/zstd` single-file implementation (1.5.7).
- `std.archive.zip` — ZIP list/extract/build/add over the existing `std.zip` implementation.
- `std.archive.tar` — ustar reader/writer for regular files.

LZ4 and Zstandard are compiled into the target as ordinary C translation units; no
system `.a` is probed and no `.so` is loaded at runtime. Binary input/output uses
`bytes`; invalid or truncated payloads throw `E_LZ4` / `E_ZSTD`.

Not implemented:
- Tar: PAX/GNU long names, sparse files, device nodes and hard-link semantics.
- ZIP encryption relies on the existing `std.zip` ZipCrypto support; AES ZIP encryption is absent.
