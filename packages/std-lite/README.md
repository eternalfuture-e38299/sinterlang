# std-lite

`std-lite` is the standalone, ROM-constrained Sinter layer.  It is an
independent implementation: it does not import `std` or any `std.*` module and
does not copy std sources.

Constraints enforced by the `// @lite` gate and by review:

- no heap and no allocator calls;
- no thread creation, async runtime or `pthread`;
- no filesystem access;
- no floating-point type or literal;
- no generics, dynlib, exceptions or RTTI;
- status codes are plain `i32` values (`LITE_OK`, `LITE_ERR_*`);
- storage is stack, static, arena, fixed arrays, raw pointers and bit
  operations; errors are returned, never thrown.

## Modules

| Module | Contents |
|---|---|
| `std.lite.core` | status codes, integer clamp/align/round helpers |
| `std.lite.arena` | fixed 4 KiB bump arena, integer offsets |
| `std.lite.buf` | four fixed 256-byte FIFO slots |
| `std.lite.sm` | deterministic integer state machine |
| `std.lite.arch` | pointer width, endianness, bit operations |
| `std.lite.android` | Android ABI/API, liblog, eventfd/timerfd, monotonic clock, fixed bytes view |
| `std.lite` | aggregate entry; imports every module above |

## `std.lite.android`

The Android tier compiles the same source on Android and on a non-Android host.
It includes no Android headers: the bionic/liblog ABI entry points are declared
as C `extern` prototypes, so cross-compiling the generated object needs only the
NDK clang wrapper.  Valid calls on a non-Android build return
`LITE_ERR_UNSUPPORTED` (`-7`); argument checks still run, so invalid arguments
return `LITE_ERR_INVALID`/`LITE_ERR_RANGE` on every platform.  The aggregate
`std.lite` imports this module, so a generic lite program gets the host-safe
stubs unless its C objects are compiled with `__ANDROID__`.

### Implemented symbols

| Symbol | Notes |
|---|---|
| `androidSupported(): bool` | compile-time: 1 only for `__ANDROID__` |
| `androidAbiCode(): i32` | `ANDROID_ABI_*`; `-7` outside Android |
| `androidAbiName(): cstr` | `arm64-v8a`, `armeabi-v7a`, `x86_64`, `x86`, or `""` |
| `androidCompiledApiLevel(): i32` | `__ANDROID_API__`; `-7` outside Android |
| `androidDeviceApiLevel(): i32` | `android_get_device_api_level()`; requires compile API >= 24 |
| `androidLogWrite(priority, tag, message): i32` | `__android_log_write`; copies into fixed tag/message scratch |
| `androidEventfd(initial, flags): i32` | `eventfd(2)` fd or negative status |
| `androidFdClose(fd): i32` | `close(2)` |
| `androidEventfdRead(fd, out): i32` | reads one 64-bit counter |
| `androidEventfdWrite(fd, value): i32` | writes one 64-bit counter, value >= 0 |
| `androidTimerfdCreate(clockId, flags): i32` | clock ids 0/1/7, flags restricted to nonblock/cloexec |
| `androidTimerfdArm(fd, initialNs, intervalNs, absolute): i32` | `timerfd_settime(2)`; 0/0 disarms |
| `androidTimerfdRead(fd, out): i32` | reads expiration count |
| `androidMonotonicNanos(out): i32` | `clock_gettime(CLOCK_MONOTONIC, ...)` |
| `BytesView` | `bind C struct { status: i32, data: *u8, len: i64 }` |
| `bytesView(data, len): BytesView` | borrowed pointer + fixed length; no allocation |
| `bytesViewEmpty(): BytesView` | null/zero view |
| `bytesViewStatus(view): i32` | stored creation status |
| `bytesViewLen(view): i64` | fixed writable length |
| `bytesViewValid(view): bool` | status == `LITE_OK` |
| `bytesViewAt(view, index): i32` | byte 0..255 or negative status |
| `bytesViewSlice(view, offset, length): BytesView` | bounded borrowed slice |
| `bytesViewFill(view, value): i32` | fills the fixed length |
| `bytesViewCopy(dst, src): i32` | no-allocation copy, checks `src.len <= dst.len` |

Logging uses a 64-byte tag scratch and a 256-byte message scratch (both
static).  A longer message is truncated, emitted, and reported as
`LITE_ERR_FULL`; a longer tag is truncated silently.  liblog needs NUL
termination, so the module never exposes a raw `str` pointer.

`BytesView` is declared as a `bind C struct` on purpose: it guarantees the
`i32 + pointer + i64` layout and avoids generating a reflective `__to_str`
helper.  The same technique is used for the `ArenaAlloc`/`ArenaValue` result
structs, which used to spend over 2 KiB of ARM text on text formatting alone.

### Not implemented

The following are deliberately absent from this tier, not silently stubbed:

- JNI/Java bridge, `ANativeActivity`, `AAssetManager`, APK assets;
- Storage Access Framework / `ContentResolver`;
- Android system CA store, BoringSSL/OpenSSL, `std.net.tls`;
- files, `mmap`, `epoll`, `inotify`, `signalfd`, `getrandom`, `dlopen`;
- thread/pthread, mutex, async, signal handling;
- `libandroid` linkage (only `liblog` and bionic libc are assumed);
- API levels below 24;
- x86 ABI ROM numbers (the code maps it, but the report builds arm64-v8a,
  armeabi-v7a and x86_64);
- execution on a device or emulator in the repository test suite.

## ROM budget

`packages/std-lite/rom_report.sh` has two modes.

Host mode (default) compiles the generated C with the host C compiler and
reports text + initialized data per module.  It includes the generated runtime
in the total, because a lite program still links it.

Android mode (`--android`) cross-compiles the same generated C with the NDK
clang wrappers for `arm64-v8a`, `armeabi-v7a` and `x86_64`, reads objects with
`llvm-size`, enforces `< 4096` bytes per module and `< 32768` bytes total, and
excludes the runtime line from the total.  It uses the NDK defaults (API 24)
and the existing `-std=c99 -O2 -ffunction-sections -fdata-sections` flags.
If no NDK is found it prints a diagnostic and exits 2; if a module exceeds the
budget it exits 1.

Measured with NDK `30.0.14904198`, API 24, host generation then cross-compile:

| ABI | std.lite.android text | data | bss | ROM | limit | status |
|---|---:|---:|---:|---:|---:|---|
| arm64-v8a | 2399 | 76 | 334 | 2475 | 4096 | OK |
| armeabi-v7a | 2385 | 76 | 334 | 2461 | 4096 | OK |
| x86_64 | 2998 | 76 | 334 | 3074 | 4096 | OK |

Per-ABI module subtotals (runtime excluded): arm64-v8a **8314** bytes,
armeabi-v7a **11760** bytes, x86_64 **8863** bytes.  Runtime informational lines
were 6173 / 6053 / 5904 bytes respectively.  Full table:

```text
abi          module                           text     data      bss      rom    limit  status
arm64-v8a    std.lite                            0        0        0        0     4096  OK
arm64-v8a    std.lite.android                 2399       76      334     2475     4096  OK
arm64-v8a    std.lite.arch                     944        0        0      944     4096  OK
arm64-v8a    std.lite.arena                   1360        8     4104     1368     4096  OK
arm64-v8a    std.lite.buf                     2048        8     1088     2056     4096  OK
arm64-v8a    std.lite.core                     464       28        4      492     4096  OK
arm64-v8a    std.lite.sm                       915       64        8      979     4096  OK
arm64-v8a    runtime                          5949      224        0     6173        -  INFO

armeabi-v7a  std.lite                            0        0        0        0     4096  OK
armeabi-v7a  std.lite.android                 2385       76      334     2461     4096  OK
armeabi-v7a  std.lite.arch                    1080        0        0     1080     4096  OK
armeabi-v7a  std.lite.arena                   1852        8     4104     1860     4096  OK
armeabi-v7a  std.lite.buf                     3568        4     1088     3572     4096  OK
armeabi-v7a  std.lite.core                     600       28        4      628     4096  OK
armeabi-v7a  std.lite.sm                      2099       60        8     2159     4096  OK
armeabi-v7a  runtime                          5941      112        0     6053        -  INFO

x86_64       std.lite                            0        0        0        0     4096  OK
x86_64       std.lite.android                 2998       76      334     3074     4096  OK
x86_64       std.lite.arch                     848        0        0      848     4096  OK
x86_64       std.lite.arena                   1045        8     4104     1053     4096  OK
x86_64       std.lite.buf                     2353        8     1088     2361     4096  OK
x86_64       std.lite.core                     453       28        4      481     4096  OK
x86_64       std.lite.sm                       982       64        8     1046     4096  OK
x86_64       runtime                          5680      224        0     5904        -  INFO
```

Host-mode numbers for reference: `std.lite.android` 1338 bytes, all lite
modules 8113 bytes, runtime 5610 bytes, total 13723 / 32768.

The ROM figure is object `text + data` from `llvm-size`/`size`.  It is not a
final linked APK measurement: linker garbage collection, section padding and
the APK's page alignment are outside this script.  The runtime line is measured
but excluded from the Android total by design.

## Tests

- `tests/cases/std_lite` — existing positive coverage for core/arena/buf/sm/arch.
- `tests/cases/std_lite_bad` — float still rejected by `E_LITE_VIOLATION`.
- `tests/cases/lite_mix` — `std.lite.*` and `std.*` cannot be mixed.
- `tests/cases/std_lite_android` — host run of the Android tier (valid calls
  return `-7`, argument boundaries and the bytes view are exercised) plus
  `abi_check.sh`: NDK compile for `arm64-v8a` and a liblog link probe.  When the
  NDK is absent it falls back to a host compile with `-D__ANDROID__=1`.
- `tests/cases/std_lite_android_bad` — a module importing `std.lite.android`
  still rejects heap-related (`std.memory`), thread (`std.thread`), filesystem
  (`std.file`) and floating-point use with `E_LITE_VIOLATION`.

Run the focused cases with the normal harness, for example:

```sh
sh tests/check.sh /path/to/sinter
```

## Remaining limitations

- CI compiles and links Android objects; it does not run them on a device or
  emulator, so log output, eventfd/timerfd syscall failures and device API
  values are compile/link-checked only.
- `androidLogWrite` is a fixed-scratch copy, not a streaming or formatted API.
- eventfd/timerfd flag validation uses the stable Linux/bionic numeric values;
  unsupported or future flags are rejected rather than forwarded.
- `androidDeviceApiLevel` is only compiled when the NDK target API is at least
  24, the package default.
- `androidTimerfdArm` converts nanoseconds to the platform `struct timespec`;
  32-bit ABIs therefore inherit that `time_t` width (the classic 2038 limit).
- `bytesViewCopy` is a forward copy; overlapping source and destination views
  are not supported.
- The ROM report uses the newest local NDK and API 24; numbers change with a
  different NDK/compiler version.
