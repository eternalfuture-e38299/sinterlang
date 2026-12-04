# std.text (nested modules)

Implemented:
- `std.text.utf8` — validation, codepoint count/offset, encode/decode, `List<i64>` round trips.
- `std.text.utf16` / `std.text.utf32` — LE/BE conversion with surrogate and range validation.
- `std.text.regex` — POSIX extended regex via `regcomp`/`regexec`: match, groups, find-all, literal replace.
- `std.text.glob` — `fnmatch` matching and filesystem `glob` expansion (`*`, `?`, ranges, steps are libc semantics).
- `std.text.format` — integer bases, zero padding, width alignment, fixed/exponential floats, byte and duration rendering.
- `std.text.template` — positional `{0}` and named `{name}` interpolation with `{{`/`}}` escapes.
- `std.text.locale` — `setlocale`, `strcoll`, decimal/thousands separators from `localeconv`.
- `std.text.icu` — capability surface; `icuAvailable()` is false and every ICU operation throws `E_NOT_IMPLEMENTED`.

Not implemented (no fake success):
- Unicode normalization, grapheme/word/line breaking, and ICU collation. `std.text.locale` uses libc locales only; ICU-backed APIs are absent rather than stubbed as success.
- PCRE features (lookaround, backreferences beyond POSIX ERE) are not exposed.

The existing flat `std.text` StringBuilder API remains unchanged.
