# `std.collections.*` — container implementations

All modules under this directory are standalone imports. Their generic classes
are monomorphized in the consumer, so they work in executables and static
libraries. `HashMap` intentionally keeps the same class name as the legacy
`std.hashmap`: import one or the other, not both in the same module. Tests for
this package therefore use a partial std feature set (`features = ["core"]`)
when they need the new `HashMap`.

## Implemented modules and symbols

### `collections/vec.sinter` (`std.collections.vec`)
`Vec<T>`: `size`, `len`, `capacity`, `isEmpty`, `reserve`, `push`, `pushBack`,
`pop`, `popBack`, `get`, `getOr`, `set`, `front`, `back`, `insert`, `removeAt`,
`indexOf`, `contains`, `clear`, `swap`, `raw`, `asList`.

### `collections/deque.sinter` (`std.collections.deque`)
`Deque<T>`: `size`, `len`, `capacity`, `isEmpty`, `reserve`, `pushBack`,
`pushFront`, `popBack`, `popFront`, `get`, `set`, `front`, `back`, `clear`,
`at`. Ring buffer, O(1) at both ends.

### `collections/hashmap.sinter` (`std.collections.hashmap`)
`HashMap<K, V>`: `typeLabel`, `toString`, `size`, `isEmpty`, `capacity`,
`rebuild`, `probe`, `put`, `putRaw`, `containsKey`, `getOr`, `get`, `remove`,
`rehashFrom`, `clear`. Open addressing with linear probing and power-of-two
growth (the same algorithm as `std.hashmap`).

### `collections/hashset.sinter` (`std.collections.hashset`)
`HashSet<K>`: `add`, `put`, `contains`, `has`, `remove`, `size`, `len`,
`isEmpty`, `clear`, `addAll`, `retainAll`, `removeAll`, `toList`.

### `collections/btreemap.sinter` (`std.collections.btreemap`)
`BTreeMap<K, V>`: `put`, `get`, `getOr`, `containsKey`, `contains`, `size`,
`len`, `isEmpty`, `remove`, `clear`, `keys`, `values`, `keyAt`, `valueAt`,
`firstKey`, `lastKey`, `lowerBound`, `toString`.

The implementation is a real B-tree of order 4 (three keys / four children per
node) with top-down-recursive splitting. Nodes live in flat arrays, so generic
key/value storage stays monomorphized. Removal rebuilds from the surviving
in-order pairs; it is correct but O(n log n).

### `collections/btreeset.sinter` (`std.collections.btreeset`)
`BTreeSet<K>`: `add`, `insert`, `contains`, `has`, `remove`, `size`, `len`,
`isEmpty`, `clear`, `keys`, `toList`, `first`, `last`, `lowerBound`.

### `collections/binaryheap.sinter` (`std.collections.binaryheap`)
`BinaryHeap<T>`: `size`, `len`, `isEmpty`, `clear`, `push`, `peek`, `pop`,
`heapify`, `drainSorted`. Max-heap by default; construct with `false` for a
min-heap.

### `collections/bitset.sinter` (`std.collections.bitset`)
`BitSet`: `size`, `capacityBits`, `isEmpty`, `resize`, `set`, `clearBit`,
`toggle`, `test`, `setValue`, `count`, `any`, `all`, `clearAll`, `wordAt`,
`setWord`, `unionWith`, `intersectWith`, `xorWith`, `complement`,
`nextSetBit`, `toString`.

### `collections/smallvec.sinter` (`std.collections.smallvec`)
`SMALL_VEC_INLINE`, `SmallVec<T>`: `len`, `size`, `isEmpty`, `isInline`, `push`,
`pop`, `get`, `set`, `clear`, `toList`, `toString`. Four inline elements
(`e0`..`e3`) then spill to a `List<T>`.

### `collections/linkedlist.sinter` (`std.collections.linkedlist`)
`LinkedList<T>`: `size`, `len`, `isEmpty`, `pushBack`, `pushFront`, `popBack`,
`popFront`, `front`, `back`, `get`, `set`, `removeAt`, `indexOf`, `contains`,
`clear`, `toString`. Nodes are stable integer indices in parallel arrays with a
free list.

### `collections/skiplist.sinter` (`std.collections.skiplist`)
`SKIPLIST_MAX_LEVEL`, `SkipList<K, V>`: `put`, `get`, `getOr`, `contains`,
`containsKey`, `remove`, `size`, `len`, `isEmpty`, `levelsUsed`, `firstKey`,
`firstValue`, `lastKey`, `keys`, `values`, `clear`, `toString`. Generic ordered
map with 12 levels and a deterministic LCG level generator.

### `collections/persistentvector.sinter` (`std.collections.persistentvector`)
`PersistentVector<T>`: `size`, `len`, `isEmpty`, `get`, `push`, `set`, `pop`,
`copy`, `toList`, `toString`. Every mutation returns a new version; the current
implementation uses copy-on-write snapshots (see limits).

## Unimplemented public symbols

None.

## Notes and deliberate limits

- `PersistentVector<T>` is persistent and ownership-safe but currently
  copy-on-write per operation, not a 32-way trie with structural sharing.
- `BTreeMap` removal rebuilds the tree; insertion is a genuine B-tree split.
- `Vec<T>` is a typed adapter over the existing `List<T>` storage, so both
  containers share growth/ownership rules exactly.
- `collections/hashmap.sinter` is a full copy of the legacy open-addressing
  implementation because the language has no import aliases and both modules
  need the class name `HashMap`.
