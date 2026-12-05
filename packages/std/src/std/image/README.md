# Vendored stb

SPDX-License-Identifier: MIT OR Unlicense

Vendored from <https://github.com/nothings/stb> at commit
`6b5799bae8a1fe3792691ef4b72ae26434c3e799` (2026-12-05 HEAD):

| file | SHA-256 |
|---|---|
| `stb_image.h` | `dfc2aadda6295f67f677587773f25e5bf8c8ad427ed0db7c518525c91e72e020` |
| `stb_image_resize2.h` | `771c1eb7193fe0682f7cadd6040e906ce625d32cba311e2274c6b09a2875179e` |
| `stb_image_write.h` | `5d89edc8bffd848f3e138b2a1dbec67aadbed591894bde16ade7c83dc233af9b` |
| `stb_rect_pack.h` | `cc13ffb3eee8b07b82274a16481007ee1f8c852203a89ab41a3ab8a4a9e32db9` |
| `stb_truetype.h` | `428cfe93520f2aed5e413a220b0db5bba5b17e2ebe5a64e4a8efa9eeeb67ec5f` |

Each header carries its own public-domain / MIT license text. They are
single-header libraries; `stb_impl.c` defines the five implementation macros
and includes them once. `sinter build` adds that translation unit directly to
the target when `std.image` is imported, so no `libstb.a` exists or is needed.

`stb_image_resize2.h` is taken from upstream's `deprecated/` directory because
that is where upstream keeps this standalone header at the pinned commit.
