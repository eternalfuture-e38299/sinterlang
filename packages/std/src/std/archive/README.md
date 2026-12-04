# std.archive (nested modules)

Implemented:
- `std.archive.encoding` — Base64, URL-safe Base64, hex and hex dump.
- `std.archive.gzip` — gzip member create/decompress with CRC-32 and ISIZE validation (interoperates with zlib).
- `std.archive.zlib` — zlib stream create/decompress with Adler-32 validation (interoperates with zlib).
- `std.archive.lz4` — size-prefixed LZ4 block compress/decompress via runtime `liblz4`.
- `std.archive.zstd` — zstd compress/decompress via runtime `libzstd` (in-tree decoder fallback when the library is missing).
- `std.archive.zip` — ZIP list/extract/build/add over the existing `std.zip` implementation.
- `std.archive.tar` — ustar reader/writer for regular files.

Not implemented:
- LZ4/ZSTD compression throws `E_NOT_IMPLEMENTED` when the runtime library is absent; decompression support differs as documented above.
- Tar: PAX/GNU long names, sparse files, device nodes and hard-link semantics.
- ZIP encryption relies on the existing `std.zip` ZipCrypto support; AES ZIP encryption is absent.
