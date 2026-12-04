# `std.core.*` — numeric, bit, atomic, layout and assertion primitives

This directory extends the existing `std.core` object-model root with focused,
dependency-free modules. Import only what you need; none of these modules
change the behaviour of the legacy `std.core` / `std.result` / `std.option`.

## Implemented symbols

### `core/numeric.sinter` (`std.core.numeric`)
`absI64`, `absDiffI64`, `signI64`, `minI64`, `maxI64`, `minF64`, `maxF64`,
`clampI64`, `clampF64`, `gcd64`, `lcm64`, `gcdExtended`, `divFloor`,
`divCeil`, `modFloor`, `isEven`, `isOdd`, `isPowerOfTwo64`,
`nextPowerOfTwo64`, `saturatingAdd`, `saturatingSub`, `saturatingMul`,
`isqrt64`, `powMod64`, `lerpF64`, `approxEqual`, `packI32`, `unpackHighI32`,
`unpackLowI32`.

### `core/bits.sinter` (`std.core.bits`)
`popcount64`, `countLeadingZeros64`, `countTrailingZeros64`, `rotateLeft64`,
`rotateRight64`, `byteSwap64`, `reverseBits64`, `isPowerOfTwo64`,
`nextPowerOfTwo64`, `setBit64`, `clearBit64`, `toggleBit64`, `testBit64`,
`maskLow64`, `maskHigh64`, `parity64`, `highestBit64`, `lowestBit64`,
`isolateLowestBit64`.

### `core/atomic.sinter` (`std.core.atomic`)
`AtomicI64` (`load`, `loadRelaxed`, `store`, `storeRelease`, `fetchAdd`,
`fetchSub`, `fetchAnd`, `fetchOr`, `fetchXor`, `exchange`, `compareExchange`,
`add`), `AtomicBool` (`load`, `store`, `exchange`, `compareExchange`),
`AtomicFlag` (`testAndSet`, `clear`, `isSet`), `atomicFence`.

The C layer uses the GCC/Clang `__atomic_*` builtins: the same memory model as
C11 atomics, but valid under the project's default `-std=c99`.

### `core/layout.sinter` (`std.core.layout`)
`Layout` (`size`, `align`, `nextOffset`), `sizeOfI8/I16/I32/I64/F32/F64/Ptr/Bool`,
`alignOfI8/I16/I32/I64/F32/F64/Ptr/Bool`, `alignUp`, `isAligned`, `paddingFor`,
`layoutOfI8/I16/I32/I64/F32/F64/Ptr/Bool`.

### `core/assert.sinter` (`std.core.assert`)
`fail`, `failLabel`, `require`, `requireLabel`, `requireEqI64`, `requireNeI64`,
`requireAtMost`, `requireAtLeast`, `requireInRange`, `requireEqStr`,
`requireNotNull`, `requireFinite`, `unreachable`, `debugAssert`,
`checkedClamp`.

### `core/result.sinter` (`std.core.result`)
Generic combinators over the existing `std.result.Result<T>`:
`resultMap`, `resultAndThen`, `resultMapErr`, `resultOr`, `resultIsOk`,
`resultIsErr`, `resultErrorOr`.

### `core/option.sinter` (`std.core.option`)
Generic combinators over the existing `std.option.Option<T>`:
`optionMap`, `optionAndThen`, `optionOr`, `optionFilter`, `optionFlatten`,
`optionOrValue`, `optionIsSome`, `optionIsNone`.

## Unimplemented public symbols

None.

## Notes and deliberate limits

- The Result/Option adapters are type-changing free functions. The first
  generic parameter is the result type (`resultMap<R, T>`), because the backend
  resolves `sinter_gen_blank` from the first type parameter of a generic
  function.
- `nextPowerOfTwo64` returns 0 when the result would exceed the signed `i64`
  range.
- Layout queries cover primitives and pointers; arbitrary user structs do not
  yet have a reflective `sizeOf<T>`.
- `core/result.sinter` and `core/option.sinter` inherit the existing
  `std.result` / `std.option` requirement that `std.generic` is present; with
  the legacy `std` prelude this is automatic.
