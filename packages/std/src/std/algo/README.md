# `std.algo.*` — sorting, search, graphs, numbers, randomness, SIMD hook

The modules here are scalar, dependency-light algorithms. They complement the
legacy `std.algo` / `std.algorithm` modules without changing them. Import the
specific file you need; no top-level `std.algo.*` module is pulled in by the
prelude.

## Implemented symbols

### `algo/sort.sinter` (`std.algo.sort`)
`insertionSortInt`, `selectionSortInt`, `heapSortInt`, `mergeSortInt`,
`quickSortInt`, `isSortedInt`, `binarySearchInt`, `lowerBoundInt`,
`upperBoundInt`, `sortListBy<T>`, `binarySearchListBy<T>`.

### `algo/search.sinter` (`std.algo.search`)
`linearSearchInt`, `linearSearchListInt`, `findSubstring`, `countSubstring`,
`kmpSearch`, `kmpFindAll`, `horspoolSearch`, `isPalindrome`, `editDistance`.
String offsets are byte offsets, matching `str.length()` / `str.at()`.

### `algo/graph.sinter` (`std.algo.graph`)
`graphAddEdge`, `graphAddUndirected`, `bfsOrder`, `dfsOrder`, `hasPath`,
`connectedComponents`, `dijkstra`, `topologicalSort`, `listToIntArray`,
`IntGraph` (`addEdge`, `addUndirected`, `bfs`, `dfs`, `distances`,
`components`, `topo`, `pathExists`).

Graphs are dense row-major adjacency matrices (`Array<i64>`, 0 = no edge,
positive = weight). Dijkstra returns -1 for unreachable nodes. Topological sort
returns an empty array on a cycle.

### `algo/numeric.sinter` (`std.algo.numeric`)
`isPrime64`, `primesUpTo`, `primeFactors`, `factorial`, `fibonacci`,
`binomial`, `catalan`, `digitSum`, `reverseDigits`, `isPerfectSquare`,
`maxFactorial`.

### `algo/random.sinter` (`std.algo.random`)
`AlgoRandom` (`nextInt`, `nextBelow`, `nextRange`, `nextFloat`, `shuffleInts`,
`sampleIndices`, `sampleInts`), `shuffleWithSeed`, `weightedPick`.
The generator is a seeded LCG and is reproducible across platforms.

### `algo/simd.sinter` (`std.algo.simd`)
`dotI64`, `sumI64`, `axpyI64`, `countGreaterI64`, `simdAvailable`,
`hasAvx2`, `simdBackendName`, `dotI64Dispatched`, `sumI64Dispatched`.

The kernels are scalar. `simdAvailable` / `hasAvx2` use
`__builtin_cpu_supports`, and `dotI64Dispatched` / `sumI64Dispatched` are the
single dispatch seam where a future `std.simd` implementation can be wired in.
This module does not import `std.simd`, so the two can land independently.

## Unimplemented public symbols

None.

## Notes and deliberate limits

- `BTreeMap`-style ordered graph indexes are not used; the dense matrix is the
  documented representation.
- `algo/simd.sinter` reports detected hardware but currently executes the
  scalar kernels. That is the intentional dispatch point, not a missing API.
- `sortListBy` is stable insertion sort (O(n²)); the integer array sorts include
  O(n log n) merge/heap/quick variants.
