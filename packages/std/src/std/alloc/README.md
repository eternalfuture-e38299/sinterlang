# `std.alloc.*` — heap allocation and GC-free smart pointers

These modules are the allocation surface for the new standard-library layers.
They are intentionally separate from the compiler's built-in `sinter_gen_*`
collection machinery: user code and `RawBuffer` use these wrappers, while
existing containers keep their byte-identical generated C.

## Implemented symbols

### `alloc/allocator.sinter` (`std.alloc.allocator`)
`allocBytes`, `allocZero`, `reallocBytes`, `freeBytes`, `allocAligned`,
`freeAligned`, `copyBytes`, `fillBytes`, `usableBytes`, `Allocator`
(`alloc`, `allocZeroed`, `realloc`, `free`, `allocAlignedBytes`,
`freeAlignedBytes`), `heapAllocator`.

Aligned allocation uses `posix_memalign` on POSIX and `_aligned_malloc` on
Windows. All bound C entry points are non-`static` and prefixed
`sinter_alloc_`.

### `alloc/rc.sinter` (`std.alloc.rc`)
`Unique<T>` (`isNull`, `get`, `set`, `take`, `raw`) — single owner, value
released at scope exit.

`Rc<T>` (`clone`, `retain`, `release`, `get`, `set`, `strongCount`,
`isUnique`, `isNull`, `raw`) — reference-counted shared value. `clone()`
returns a **new wrapper** and increments the count, so each wrapper releases
exactly once.

### `alloc/container.sinter` (`std.alloc.container`)
`RawBuffer` (`size`, `capacity`, `isEmpty`, `raw`, `reserve`, `shrinkToFit`,
`appendByte`, `append`, `appendBuffer`, `get`, `set`, `setAt`, `resize`,
`clear`, `copyTo`, `view`, `toHex`) — the non-generic byte container used as a
common allocation-aware base.

## Unimplemented public symbols

None.

## Notes and deliberate limits

- `Rc<T>` is **not** thread-safe. A future `Arc<T>` belongs in this directory
  once the atomic + weak-count surface is designed; no `Arc` symbol is exposed
  today, so there is no silently-missing API.
- `RawBuffer` is byte-oriented. Typed collections either use the existing
  monomorphized `sinter_gen_*` helpers or cast the buffer when growing.
- `usableBytes` returns the requested size (there is no portable usable-size
  query); it exists for API symmetry.
