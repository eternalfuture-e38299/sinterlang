# `std.iter.*` — cursors, lazy adapters and combinators

The iterator layer is split into three imports:

- `std.iter.iterator` — concrete cursor types and lazy `take`/`skip` chains;
- `std.iter.combinators` — eager callback combinators over `List<T>`;
- `std.iter.parallel` — pthread fan-out hook for index loops.

## Implemented symbols

### `iter/iterator.sinter` (`std.iter.iterator`)
`IntRange` (`hasNext`, `next`, `take`, `skip`, `toList`, `sum`, `toString`),
`ListIter<T>` (`hasNext`, `next`, `take`, `skip`, `toList`), `range`,
`rangeStep`, `listIter`, `collectInts`, `countRange`.

`range(0, 100).take(5).skip(2)` creates three cursors and performs no work
until `next()` is called. `listIter` borrows a list's buffer; it never owns or
frees the list.

### `iter/combinators.sinter` (`std.iter.combinators`)
`iterMap`, `iterFilter`, `iterFold`, `iterForEach`, `iterAny`, `iterAll`,
`iterNone`, `iterFindIndex`, `iterFind`, `iterTake`, `iterSkip`,
`iterRepeatEach`, `iterFlatten`, `iterSumI64`, `intListOf`.

### `iter/parallel.sinter` (`std.iter.parallel`)
`parallelFor`, `parallelForEachI64`, `sequentialFor`.

`parallelFor(start, end, workers, body)` splits `[start, end)` into contiguous
chunks and calls `body(i)` from pthread workers. `workers <= 1` runs inline.
`parallelForEachI64` passes each element of a `List<i64>` to `body`. Callers
synchronise shared mutation themselves (`std.core.atomic`, `std.thread.Mutex`).

## Unimplemented public symbols

None.

## Notes and deliberate limits

- There is no shared `Iterator<T>` interface. The current backend emits a
  malformed vtable cast for a generic interface whose method returns a primitive
  type parameter (for example `next(): i64`). The two concrete cursor types
  provide the same protocol and chain lazily. A generic interface can be added
  once that backend issue is fixed.
- `iterMap` / `iterFilter` materialize a `List` because Sinter does not support
  function-typed class fields (closures cannot be stored in objects). Lazy
  callback chains require the backend change tracked above.
- The parallel hook uses pthreads directly and is a drop-in seam for the
  existing `std.async.executor` task pool.
