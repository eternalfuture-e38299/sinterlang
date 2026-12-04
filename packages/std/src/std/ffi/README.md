# std.ffi (nested modules)

Implemented:
- `std.ffi.types` — pointer/i64/i32/f64 sizes, pointer-integer conversion, pointer arithmetic and null tests.
- `std.ffi.libc` — raw `malloc`/`calloc`/`realloc`/`free`, memory operations, C-string length/compare/search, plus safe text comparisons.

Not implemented:
- Automatic struct layout/marshaling, callback thunks, variadic C calls and ownership tracking.
- Raw calls require the caller to respect C lifetime and bounds; no runtime guard is added.
