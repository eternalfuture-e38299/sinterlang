# Standard library inventory

This is a per-directory audit of `packages/std/src/std/`.  Every `.sinter` file
is listed, including legacy flat modules kept for compatibility (`*_compat.sinter`
and the old `std.*` modules).  `README.md` files are documentation and are not
listed as modules.

Status legend:

- **yes** — the advertised API is implemented.  Most groups also have positive,
  boundary and expected-error cases under `tests/cases/std/`; individual rows do
  not claim a dedicated test when none exists.
- **partial** — a documented subset, a platform gap, or an optional library that
  can be absent at runtime; the module reports failure instead of pretending.
- **no** — the module exists as a capability surface but performs no operation
  (currently only `std.text.icu`).

Platform notes use Linux / macOS / Windows / Android.  “POSIX” means Linux,
macOS and Android.  See [PLATFORM.md](PLATFORM.md) for the capability matrix and
[ANDROID.md](ANDROID.md) for bionic-specific limits.

## `algo/`

| File | Module | Status | Notes |
|---|---|---|---|
| `algorithm.sinter` | `std.algorithm` | yes | legacy full algorithm module |
| `algo.sinter` | `std.algo` | yes | legacy short-name module |
| `complex.sinter` | `std.complex` | yes | complex arithmetic |
| `geometry.sinter` | `std.geometry` | yes | 2D vector/geometry helpers |
| `graph.sinter` | `std.algo.graph` | yes | dense adjacency-matrix graphs |
| `math.sinter` | `std.math` | yes | libm wrappers |
| `numeric.sinter` | `std.algo.numeric` | yes | primes, factorials, digits |
| `random_compat.sinter` | `std.random` | yes | legacy seeded RNG |
| `random.sinter` | `std.algo.random` | yes | reproducible LCG |
| `search.sinter` | `std.algo.search` | yes | linear/KMP/Horspool, edit distance |
| `simd_compat.sinter` | `std.simd` | yes | x86 SSE2/AVX2 and ARM NEON dispatch, scalar fallback |
| `simd.sinter` | `std.algo.simd` | partial | hardware detection is real; kernels are scalar dispatch seam |
| `sort.sinter` | `std.algo.sort` | yes | integer sorts and stable list sort |

## `alloc/`

| File | Module | Status | Notes |
|---|---|---|---|
| `allocator.sinter` | `std.alloc.allocator` | yes | `posix_memalign` on POSIX, `_aligned_malloc` on Windows |
| `container.sinter` | `std.alloc.container` | yes | byte-oriented `RawBuffer` |
| `memory.sinter` | `std.memory` | yes | legacy allocation helpers |
| `rc.sinter` | `std.alloc.rc` | yes | `Unique<T>` / `Rc<T>`; not thread-safe |

## `archive/`

| File | Module | Status | Notes |
|---|---|---|---|
| `encoding.sinter` | `std.archive.encoding` | yes | Base64/hex/hex dump |
| `gzip.sinter` | `std.archive.gzip` | yes | CRC-32 and ISIZE checked |
| `lz4.sinter` | `std.archive.lz4` | yes | vendored LZ4 1.10.0 (`lz4.c` + `lz4hc.c`); `lz4Compress`, `lz4CompressHC`, `lz4Decompress` |
| `tar.sinter` | `std.archive.tar` | partial | ustar only; no PAX/GNU/sparse/devices |
| `zip_compat.sinter` | `std.zip` | yes | legacy ZIP implementation |
| `zip.sinter` | `std.archive.zip` | yes | list/extract/build over `std.zip`; no AES |
| `zlib.sinter` | `std.archive.zlib` | yes | Adler-32 checked |
| `zstd.sinter` | `std.archive.zstd` | yes | vendored Zstandard 1.5.7 single-file implementation; compress/decompress via `bytes` |

## `async/`

| File | Module | Status | Notes |
|---|---|---|---|
| `async.sinter` | `std.async` | yes | future controls over the generated async runtime |
| `executor.sinter` | `std.async.executor` | yes | POSIX pthreads / Windows threads; Android uses bionic pthreads |

## `audio/`

Vendored miniaudio 0.11.26 is a header-only dependency under
`std/audio/miniaudio.h`; `miniaudio_impl.c` defines
`MINIAUDIO_IMPLEMENTATION` and is compiled into the target only when an
`std.audio.*` implementation module is generated.  No shared miniaudio
library is downloaded or linked.

| File | Module | Status | Notes |
|---|---|---|---|
| `audio.sinter` (facade) | `std.audio` | yes (feature) | `audio` / `audio_mini` / `audio_full`; absent with `features = []` |
| `audio/context.sinter` | `std.audio.context` | yes | backend/device enumeration; headless-safe |
| `audio/decode.sinter` | `std.audio.decode` | yes | wav/mp3/flac to interleaved s16 `Pcm`; Vorbis needs external `stb_vorbis.c`, so it reports `E_AUDIO` |
| `audio/encode.sinter` | `std.audio.encode` | yes | interleaved 16-bit `Pcm` to RIFF/WAVE `bytes`; rejects partial frames |
| `audio/sound.sinter` | `std.audio.sound` | yes (feature) | `audio`/`audio_full`/`full` uses `ma_engine`; explicit `audio_mini` reports `E_AUDIO` |
| `audio/capture.sinter` | `std.audio.capture` | yes | `ma_device` capture into `Pcm` |
| `audio/dsp.sinter` | `std.audio.dsp` | yes | gain/clip/bit-depth conversion, sample/peak inspection |

## `image/`

Vendored stb headers (`stb_image`, `stb_image_write`, `stb_image_resize2`,
`stb_truetype`, `stb_rect_pack`) live under `std/image/`; `stb_impl.c` enables
all five implementations.  It is compiled into the target only when an
`std.image.*` module is generated.

| File | Module | Status | Notes |
|---|---|---|---|
| `image.sinter` (facade) | `std.image` | yes (feature) | absent with `features = []` |
| `image/decode.sinter` | `std.image.decode` | yes | png/jpg/bmp/tga/gif/psd/hdr to RGBA `Image` |
| `image/encode.sinter` | `std.image.encode` | yes | png/jpg/bmp/tga to `bytes` |
| `image/resize.sinter` | `std.image.resize` | yes | nearest/linear/cubic |
| `image/draw.sinter` | `std.image.draw` | yes | stb_truetype glyphs, stb_rect_pack atlases |

## `codec/`

| File | Module | Status | Notes |
|---|---|---|---|
| `cbor.sinter` | `std.codec.cbor` | partial | no tags, indefinite lengths, half/single floats |
| `csv_compat.sinter` | `std.csv` | yes | legacy CSV |
| `csv.sinter` | `std.codec.csv` | yes | convenience layer over `std.csv` |
| `json_compat.sinter` | `std.json` | yes | legacy JSON parser |
| `json.sinter` | `std.codec.json` | yes | convenience layer |
| `msgpack.sinter` | `std.codec.msgpack` | partial | no extension types or float32 decode |
| `protobuf.sinter` | `std.codec.protobuf` | partial | wire fields only; no schemas/packed/groups |
| `toml_compat.sinter` | `std.toml` | yes | legacy TOML |
| `toml.sinter` | `std.codec.toml` | yes | convenience layer |
| `uuid.sinter` | `std.uuid` | yes | UUID formatting/parsing |
| `xml.sinter` | `std.codec.xml` | partial | no DTD/namespaces/XPath |
| `yaml.sinter` | `std.codec.yaml` | partial | no anchors/aliases/flow/block scalars |

## `collections/`

| File | Module | Status | Notes |
|---|---|---|---|
| `arrays.sinter` | `std.arrays` | yes | legacy generic arrays |
| `binaryheap.sinter` | `std.collections.binaryheap` | yes | max/min heap |
| `bitset_compat.sinter` | `std.bitset` | yes | legacy bitset |
| `bitset.sinter` | `std.collections.bitset` | yes | dynamic bitset |
| `box.sinter` | `std.box` | yes | legacy box |
| `btreemap.sinter` | `std.collections.btreemap` | yes | order-4 B-tree; remove rebuilds in order |
| `btreeset.sinter` | `std.collections.btreeset` | yes | B-tree backed set |
| `deque.sinter` | `std.collections.deque` | yes | ring buffer |
| `generic.sinter` | `std.generic` | yes | compiler/runtime generic helpers |
| `hashmap_compat.sinter` | `std.hashmap` | yes | legacy open-addressing map |
| `hashmap.sinter` | `std.collections.hashmap` | yes | same algorithm, layered name |
| `hashset.sinter` | `std.collections.hashset` | yes | hash set |
| `linkedlist.sinter` | `std.collections.linkedlist` | yes | index-based nodes with free list |
| `list.sinter` | `std.list` | yes | core `List<T>` |
| `map.sinter` | `std.map` | yes | legacy ordered map |
| `pair.sinter` | `std.pair` | yes | pair type |
| `persistentvector.sinter` | `std.collections.persistentvector` | partial | API complete; mutation uses copy-on-write snapshots |
| `queue.sinter` | `std.queue` | yes | legacy queue |
| `set.sinter` | `std.set` | yes | legacy set |
| `skiplist.sinter` | `std.collections.skiplist` | yes | 12-level ordered map |
| `smallvec.sinter` | `std.collections.smallvec` | yes | four inline elements then spill |
| `vec.sinter` | `std.collections.vec` | yes | dynamic vector |
| `vector.sinter` | `std.vector` | yes | legacy vector |

## `core/`

| File | Module | Status | Notes |
|---|---|---|---|
| `assert.sinter` | `std.core.assert` | yes | preconditions, ranges, unreachable |
| `atomic.sinter` | `std.core.atomic` | yes | GCC/Clang `__atomic_*` under C99 |
| `binary.sinter` | `std.binary` | yes | legacy binary/text encoders |
| `bits.sinter` | `std.core.bits` | yes | popcount, rotates, byte swap |
| `bytes.sinter` | `std.bytes` | yes | legacy `ByteArray` wrapper (distinct from built-in `bytes`) |
| `core.sinter` | `std.core` | yes | object-model root |
| `layout.sinter` | `std.core.layout` | yes | primitive sizes/alignment |
| `media.sinter` | `std.core.media` | yes | stable `Image`/`Pcm` views plus borrowing `ImageView`/`PcmView` |
| `numeric.sinter` | `std.core.numeric` | yes | checked/saturating integer math |
| `option_compat.sinter` | `std.option` | yes | legacy `Option<T>` |
| `option.sinter` | `std.core.option` | yes | generic combinators |
| `result_compat.sinter` | `std.result` | yes | legacy `Result<T>` |
| `result.sinter` | `std.core.result` | yes | generic combinators |

## `crypto/`

| File | Module | Status | Notes |
|---|---|---|---|
| `aes.sinter` | `std.aes` | yes | block cipher |
| `chacha20.sinter` | `std.crypto.chacha20` | yes | ChaCha20, Poly1305, RFC 8439 AEAD |
| `hash.sinter` | `std.hash` | yes | legacy hashing helpers |
| `md5.sinter` | `std.md5` | yes | legacy MD5 |
| `pki.sinter` | `std.crypto.pki` | yes | static mbedTLS 3.6.7; Android prebuilts for 3 ABIs and system CA dirs (`SINTER_ANDROID_CA` override); strict verify |
| `rng.sinter` | `std.crypto.rng` | yes | `getrandom` + `/dev/urandom`; Android API 28+ / fallback |
| `sha.sinter` | `std.crypto.sha` | yes | SHA-1/SHA-256/HMAC, constant-time compare |

## `diag/`

| File | Module | Status | Notes |
|---|---|---|---|
| `backtrace.sinter` | `std.diag.backtrace` | partial | POSIX `backtrace(3)`/`dladdr`; Windows unsupported; Android not device-tested |
| `debug.sinter` | `std.debug` | yes | legacy debug helpers |
| `profiler.sinter` | `std.diag.profiler` | partial | SIGPROF sampling; no Windows; Android signal behavior unverified |

## `dl/`

| File | Module | Status | Notes |
|---|---|---|---|
| `dl.sinter` | `std.dl` | yes | `dlopen`/`dlsym` on POSIX and Android; `LoadLibrary` on Windows |

## `ffi/`

| File | Module | Status | Notes |
|---|---|---|---|
| `libc.sinter` | `std.ffi.libc` | yes | raw C allocation/string/memory |
| `types.sinter` | `std.ffi.types` | yes | pointer/int size and arithmetic |

## `fs/`

| File | Module | Status | Notes |
|---|---|---|---|
| `filesystem.sinter` | `std.filesystem` | yes | legacy filesystem layer |
| `metadata.sinter` | `std.fs.metadata` | partial | POSIX stat/links/chmod/chown; Windows returns -1/false |
| `path.sinter` | `std.path` | yes | path join/normalize; Windows separators |
| `walk.sinter` | `std.fs.walk` | yes | does not follow symlinks; Android works |

## `io/`

| File | Module | Status | Notes |
|---|---|---|---|
| `dir.sinter` | `std.io.dir` | partial | POSIX `opendir`; Windows unsupported |
| `file.sinter` | `std.file` | yes | legacy file API |
| `io.sinter` | `std.io` | yes | raw stdin/stdout/stderr |
| `lock.sinter` | `std.io.lock` | partial | `fcntl` locks on POSIX; Windows unsupported |
| `mmap.sinter` | `std.io.mmap` | partial | POSIX mmap; Windows unsupported |
| `pipe.sinter` | `std.io.pipe` | partial | POSIX pipes/FIFO/`popen`; Windows has `_pipe`/`popen` subset |
| `poll.sinter` | `std.io.poll` | partial | POSIX `poll(2)`; Windows unsupported |
| `stdio.sinter` | `std.io.stdio` | yes | buffered `FILE*` wrapper |
| `stream.sinter` | `std.stream` | yes | legacy stream abstraction |
| `tty.sinter` | `std.io.tty` | partial | POSIX termios; Windows limited; Android only when attached to a terminal |

## `iter/`

| File | Module | Status | Notes |
|---|---|---|---|
| `combinators.sinter` | `std.iter.combinators` | yes | eager `List<T>` combinators |
| `iterator.sinter` | `std.iter.iterator` | partial | concrete `IntRange`/`ListIter`; no shared `Iterator<T>` interface |
| `parallel.sinter` | `std.iter.parallel` | yes | pthread fan-out; caller synchronises writes |

## `libc/`

| File | Module | Status | Notes |
|---|---|---|---|
| `string.sinter` | `std.libc.string` | yes | ASCII ctype/string helpers; no wide chars or printf |

## `log/`

| File | Module | Status | Notes |
|---|---|---|---|
| `logger.sinter` | `std.log.logger` | yes | stderr on host, `liblog` (`__android_log_print`) on Android; levels, JSON lines |
| `trace.sinter` | `std.log.trace` | yes | in-process spans; no exporter |

## `net/`

| File | Module | Status | Notes |
|---|---|---|---|
| `dns.sinter` | `std.net.dns` | yes | `getaddrinfo`; Windows uses Winsock |
| `event.sinter` | `std.net.event` | partial | epoll on Linux/Android, kqueue on macOS/BSD, unsupported on Windows |
| `http.sinter` | `std.net.http` | partial | HTTP/1.1 with `Connection: close`; no chunked/keep-alive/HTTP2 |
| `mime.sinter` | `std.net.mime` | yes | extension table and byte sniffing |
| `net.sinter` | `std.net` | yes | raw TCP/UDP |
| `tls.sinter` | `std.net.tls` | partial | runtime OpenSSL via `dlopen`; unavailable on Android (no system libssl) |
| `unix.sinter` | `std.net.unix` | partial | AF_UNIX on POSIX; Windows unsupported |
| `uri.sinter` | `std.net.uri` | yes | parse/percent encode/query helpers |
| `url.sinter` | `std.url` | yes | legacy URL helpers |
| `websocket.sinter` | `std.net.websocket` | yes | RFC 6455 framing and handshake; no permessage-deflate |

## `process/`

| File | Module | Status | Notes |
|---|---|---|---|
| `env.sinter` | `std.process.env` | yes | get/set/unset/list |
| `exec.sinter` | `std.process.exec` | partial | POSIX fork/exec; Android app-private sandbox with realpath checks and sanitized env; API 34+ posix_spawn |
| `rlimit.sinter` | `std.process.rlimit` | partial | POSIX rlimits; Windows unsupported |
| `shm.sinter` | `std.process.shm` | partial | POSIX shared memory; Windows unsupported |

## `sync/`

| File | Module | Status | Notes |
|---|---|---|---|
| `atomic.sinter` | `std.sync.atomic` | yes | 64-bit sequentially consistent operations |
| `channel.sinter` | `std.sync.channel` | yes | bounded MPMC `i64` channel |
| `rwlock.sinter` | `std.sync.rwlock` | yes | pthread rwlock / Windows SRWLock |

## `sys/`

| File | Module | Status | Notes |
|---|---|---|---|
| `env.sinter` | `std.env` | yes | legacy environment access |
| `epoll.sinter` | `std.sys.epoll` | yes | Linux/Android only |
| `kqueue.sinter` | `std.sys.kqueue` | partial | macOS/BSD only; fails elsewhere |
| `posix.sinter` | `std.sys.posix` | yes | uname/uid/gid/sysconf/access/umask/errno |
| `sys.sinter` | `std.sys` | yes | raw socket/syscall layer |
| `uring.sinter` | `std.sys.uring` | partial | Linux only; Android rejected at compile time by `@require_uring` |
| `windows.sinter` | `std.sys.windows` | partial | Windows-only tick count/computer name/temp path |

## `task/`

| File | Module | Status | Notes |
|---|---|---|---|
| `future.sinter` | `std.task.future` | yes | prefixed future wrappers |
| `pool.sinter` | `std.task.pool` | yes | named pool over `std.async.executor` |
| `thread.sinter` | `std.thread` | yes | thread/mutex/condvar |

## `test/`

| File | Module | Status | Notes |
|---|---|---|---|
| `assertions.sinter` | `std.test.assertions` | yes | value/text/near/null assertions, `assertThrows` |
| `bench.sinter` | `std.test.bench` | yes | nanosecond benchmarks |
| `fuzz.sinter` | `std.test.fuzz` | yes | deterministic xorshift + mutation |
| `param.sinter` | `std.test.param` | yes | case runner and pairwise generation |

## `text/`

| File | Module | Status | Notes |
|---|---|---|---|
| `format.sinter` | `std.text.format` | yes | integer bases, padding, float rendering |
| `glob.sinter` | `std.text.glob` | yes | libc `fnmatch`/`glob`; Android bionic provides both |
| `icu.sinter` | `std.text.icu` | no | `icuAvailable()` is false; every operation throws `E_NOT_IMPLEMENTED` |
| `locale.sinter` | `std.text.locale` | partial | libc locale only; Android has C/POSIX locale |
| `regex.sinter` | `std.text.regex` | yes | POSIX ERE; no lookaround/backreferences |
| `string.sinter` | `std.string` | yes | core string API |
| `template.sinter` | `std.text.template` | yes | positional/named interpolation |
| `text.sinter` | `std.text` | yes | legacy `StringBuilder` layer |
| `utf16.sinter` | `std.text.utf16` | yes | LE/BE conversion with validation |
| `utf32.sinter` | `std.text.utf32` | yes | range validation |
| `utf8.sinter` | `std.text.utf8` | yes | validation and code-point offsets |

## `time/`

| File | Module | Status | Notes |
|---|---|---|---|
| `clock.sinter` | `std.time.clock` | yes | realtime/monotonic/process/thread clocks |
| `cron.sinter` | `std.time.cron` | partial | five fields in UTC; no names/seconds/macros |
| `time.sinter` | `std.time` | yes | legacy time helpers |
| `zone.sinter` | `std.time.zone` | partial | host libc timezone data; Windows subset |

## `plat/`

| File | Module | Status | Notes |
|---|---|---|---|
| `android.sinter` | `std.plat.android` | yes | compile-time `isAndroid`/`apiLevel`/`abi`; no runtime OS string checks |
| `android/asset.sinter` | `std.plat.android.asset` | yes (Android) | AAssetManager APK assets and SAF via JNI; host throws `E_ANDROID_UNSUPPORTED`; context supplied by app |
| `android/fd.sinter` | `std.plat.android.fd` | yes | `eventfd`/`timerfd`, `awaitEventFd`/`awaitTimerFd` Future bridge; non-Linux unavailable |
| `platform.sinter` | `std.platform` | yes | `target()`/`os()`/`arch()`/`cpuCount()` for native and cross builds |

## Known cross-cutting gaps

- `std.text.icu` is intentionally a capability surface, not an implementation.
- `std.net.tls` has no Android system TLS/BoringSSL backend; see
  [ANDROID.md](ANDROID.md).  `std.crypto.pki` does load Android CA stores.
- Optional native payloads (LZ4, ZSTD, miniaudio, stb) are compiled from vendored
  sources inside their std feature directory, never loaded from a shared object.
  mbedTLS is static-only and Android ships prebuilt archives for arm64-v8a,
  armeabi-v7a, x86_64 and x86.
- Windows support is deliberately thinner than POSIX in `std.io.*`, `std.fs.*`,
  `std.process.*`, `std.diag.*` and `std.net.unix`/`event`.
- `std.iter.iterator` has no shared generic interface because the backend still
  miscompiles a generic interface method returning a primitive type parameter.

## std-lite Android tier

`packages/std-lite` has an independent Android module `std.lite.android`
(API/ABI facts, liblog, eventfd/timerfd, monotonic clock, fixed `BytesView`).
It imports no `std` module and obeys the lite gate: no heap, threads,
filesystem, float, generics, dynlib or async.  `rom_report.sh --android`
cross-compiles with the NDK and enforces 4 KiB per module / 32 KiB total;
measured `std.lite.android` is 2475 B (arm64-v8a), 2461 B (armeabi-v7a) and
3074 B (x86_64).
