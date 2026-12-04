# std.libc (nested modules)

Implemented:
- `std.libc.string` — ASCII character classes/translation, reverse, trim, count, case conversion over Sinter strings.

Not implemented:
- Full libc coverage; locale-aware character classification, wide-character APIs and printf-family formatting.
- Use `std.ffi.libc` for raw pointer-level bindings.
