# Vendored miniaudio

SPDX-License-Identifier: MIT OR Unlicense

`miniaudio.h` is vendored from <https://github.com/mackron/miniaudio> at tag
`0.11.26`, commit `877ea4a7c2601c7b0f2a44e83dfac42e6470fea6`.

- SHA-256: `6b376c7fbb1352ba1e0e432ab66069b335ea9405e45cb6c30b97ef0f3c9c3e0e`
- License: MIT or public domain (dual-licensed by upstream)

It is a single-header library. The static build model is:

1. `miniaudio_impl.c` defines `MINIAUDIO_IMPLEMENTATION` and includes the
   header once.
2. `sinter build` compiles that translation unit directly into the target
   static executable/library when `std.audio` is imported.
3. No `libminiaudio.a` is downloaded or expected.

The Sinter module only calls the `sinter_audio_*` facade in
`miniaudio_impl.c`, so generated Sinter C never includes the vendor header.

## Decoder formats

WAV, FLAC and MP3 decoding is built into this miniaudio header. Ogg Vorbis is
not enabled because miniaudio's Vorbis backend needs `stb_vorbis.c`, which is
not vendored here; Vorbis input is reported as `error[E_AUDIO]`.
