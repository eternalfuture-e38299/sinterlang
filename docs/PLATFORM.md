# Platform support matrix

Legend: **yes** = implemented and exercised in this tree, **partial** = implemented
with documented limits or a runtime capability check, **no** = not implemented
(the API reports failure or is absent).

Android means bionic via the NDK; see [ANDROID.md](ANDROID.md).

| Capability / module | Linux | macOS | Windows | Android |
|---|---|---|---|---|
| Core language + codegen | yes | yes | yes | yes |
| `std.platform` OS/arch helpers | yes | yes | yes | yes |
| `std.plat.android` compile-time facts | n/a | n/a | n/a | yes |
| APK assets / SAF (`std.plat.android.asset`) | no | no | no | yes (JNI context required) |
| `eventfd`/`timerfd` + Future bridge | yes | no | no | yes |
| std-lite Android tier (`std.lite.android`) | n/a | n/a | n/a | yes (no heap/thread/FS/float) |
| Filesystem (`std.io.file`, `std.io.dir`, `std.file`) | yes | yes | partial | yes |
| `std.fs.metadata` stat/chmod/chown/links | yes | yes | partial | partial |
| `std.fs.walk` | yes | yes | yes | yes |
| `std.fs.path` | yes | yes | partial | yes |
| Process spawn (`std.process.exec`) | yes | yes | partial | yes (app sandbox; API 34 posix_spawn) |
| Environment (`std.process.env`) | yes | yes | yes | yes |
| Shell / `popen` | yes | yes | partial | partial |
| Shared memory (`std.process.shm`) | yes | yes | no | yes |
| Resource limits (`std.process.rlimit`) | yes | partial | no | partial |
| Threads (`std.thread`, `std.task.*`) | yes | yes | yes | yes |
| Mutex / RWLock / channel | yes | yes | yes | yes |
| `std.sync.atomic` 64-bit | yes | yes | yes | yes |
| Async (`async`/`await`) | CPS | CPS | partial | thread backend only (bionic has no ucontext; explicit CPS is rejected) |
| Process/thread clocks (`std.time.clock`) | yes | yes | yes | yes |
| Timezone (`std.time.zone`) | yes | yes | partial | partial |
| TCP/UDP (`std.net`) | yes | yes | yes | yes |
| DNS (`std.net.dns`) | yes | yes | yes | yes |
| Unix sockets (`std.net.unix`) | yes | yes | no | yes |
| Readiness loop (`std.net.event`) | epoll | kqueue | no | epoll |
| HTTP client/parser | yes | yes | yes | yes |
| WebSocket | yes | yes | yes | yes |
| TLS (`std.net.tls`) | partial (OpenSSL) | partial (OpenSSL) | partial | no (no system OpenSSL) |
| `std.sys.epoll` | yes | no | no | yes |
| `std.sys.kqueue` | no | yes | no | no |
| `std.sys.windows` | no | no | yes | no |
| `std.sys.posix` | yes | yes | no | yes |
| `std.sys.uring` | partial (kernel) | no | no | no (seccomp) |
| TTY raw mode (`std.io.tty`) | yes | yes | partial | partial |
| `poll(2)` set (`std.io.poll`) | yes | yes | partial | yes |
| `mmap` (`std.io.mmap`) | yes | yes | partial | yes |
| Advisory file locks (`std.io.lock`) | yes | yes | partial | yes |
| Dynamic loading (`std.dl`) | yes | yes | yes | yes (libdl) |
| SHA/MD5/ChaCha/AES/RNG | yes | yes | yes | yes |
| PKI (`std.crypto.pki`, mbedTLS) | yes | yes | partial | yes (static mbedTLS + system CA dirs) |
| gzip/zlib/ZIP/TAR | yes | yes | yes | yes |
| LZ4 / ZSTD | partial (static lib) | partial | partial | LZ4 yes (static prebuilt); ZSTD partial |
| POSIX regex / glob | yes | yes | no | yes |
| ICU (`std.text.icu`) | no | no | no | no |
| Locale (`std.text.locale`) | yes | yes | partial | partial (C locale only) |
| Logger (`std.log`) | stderr | stderr | stderr | liblog |
| Backtrace (`std.diag.backtrace`) | yes | yes | no | partial |
| Sampling profiler (`std.diag.profiler`) | yes | yes | no | partial |
| SIMD (`std.simd`, `@simd_require`) | x86/ARM | x86/ARM | x86/ARM | ARM NEON / x86 SSE2 |
| `std.iter.parallel` | yes | yes | yes | yes |
| `std.test.*` | yes | yes | yes | yes |

Android async is the pthread-per-live-task backend; `--async-backend=cps` is
rejected with `error[E_ANDROID_UNSUPPORTED]`. The thread backend is bounded
(default 256 live futures, `SINTER_ANDROID_ASYNC_THREADS` override) and reports
`error[E_ANDROID_ASYNC_THREADS]` instead of creating threads past the limit.
The measured cost curve and on-device limit test are documented in
[ANDROID.md](ANDROID.md#13-async-backends-on-android).

## Build targets

| Host | Output | Toolchain |
|---|---|---|
| Linux x86_64/aarch64/arm/x86 | ELF | system `cc` / `zig cc` |
| macOS x86_64/aarch64 | Mach-O | system `clang` |
| Windows x86_64/x86/aarch64 | PE/COFF | MinGW / `zig cc` |
| Android arm64-v8a/armeabi-v7a/x86_64/x86 | PIE ELF for bionic | NDK clang via `tools/android/android.toolchain.cmake` |

## Platform selection

`std.platform.os()` / `arch()` and `std.plat.android.*` are resolved from
`SINTER_TARGET` at compile time.  For native builds the values come from the C
preprocessor.  `@cfg(target_os = ...)`, `@cfg(arch = ...)` and (Android only)
`@cfg(target_api = ...)` prune code before code generation.

Non-Android builds are unaffected by the Android support: the new modules are
only compiled when imported, and the link audit only runs for Android targets.
`tools/android/prebuilt` ships static mbedTLS 3.6.7 and LZ4 1.10.0 for
arm64-v8a, armeabi-v7a, x86_64 and x86, so every Android ABI in the table above
links without a local third-party build.

## Host verification notes

- **Windows / Wine**: `tests/check_windows.sh` cross-compiles with MinGW and
  passes the std test under Wine 11.22. Runtime `LoadLibraryA`/`GetProcAddress`
  dlopen wrappers (including exported module-level globals) are smoke-tested
  under Wine with a MinGW DLL.
- **Android real device**: `tools/android/device_smoke/run.sh` passes on an
  arm64-v8a device (Android 12 / API 31), including JNI/SAF/AAsset,
  eventfd/timerfd, liblog and CA checks; an API 24 x86_64 emulator also passes.
- **macOS / QEMU**: Mach-O x86_64/aarch64 cross builds succeed. A local QEMU
  Sequoia 15.7.7 (24G720) x86_64 image (`/home/eternalfuture/macos-vm/sequoia.qcow2`,
  OpenCore 0.7 + OVMF) boots to SSH under TCG (`-accel tcg,thread=multi -cpu
  Skylake-Client,-hle,-rtm`); KVM on this host CPU (Xeon E5-2689 without AVX2)
  cannot boot macOS 15 and panics with missing dyld cryptex. Inside the guest,
  cross-built `sinter 1.4.0`, `sinter-lsp 1.4.0` (`--self-test`), and
  `sinterd 1.4.0` (21 self-tests) all run successfully; x86_64/aarch64 Mach-O
  cross builds for `sinter`/`sinterd`/`sinter-lsp` pass.
