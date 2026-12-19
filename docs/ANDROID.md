# Android platform notes

Sinter targets Android through the NDK and bionic, not through a Linux compatibility
layer.  The compiler output is ordinary C; Android differences are concentrated in
the build flags, the platform std module, and the small set of libc APIs that bionic
does not provide.

Status legend: **implemented** = tested in this tree, **partial** = works with
documented limits, **unavailable** = no implementation exists yet.

## 1. Supported NDK, ABIs and API level

| Item | Value |
|---|---|
| NDK roots | `$ANDROID_NDK_HOME`, else newest under `$HOME/Android/Sdk/ndk` |
| Versions verified | `28.0.13004108`, `28.2.13676358`, `30.0.14904198` |
| Default API level | 24 (Android 7.0) |
| Recommended STL | `c++_static` (never `c++_shared` in a Sinter build) |

| ABI | Target triple | NDK clang prefix |
|---|---|---|
| `arm64-v8a` | `aarch64-linux-android24` | `aarch64-linux-android24-clang` |
| `armeabi-v7a` | `armv7a-linux-androideabi24` | `armv7a-linux-androideabi24-clang` |
| `x86_64` | `x86_64-linux-android24` | `x86_64-linux-android24-clang` |
| `x86` | `i686-linux-android24` | `i686-linux-android24-clang` |

`std.plat.android.abi()` returns the APK directory name for the current target.
The build scripts default to API 24 and pass `SINTER_TARGET` plus
`SINTER_ANDROID_API` so `apiLevel()` and `@cfg(target_api = "24")` are resolved at
compile time.

## 2. Bionic vs glibc

| Area | glibc/Linux | Android bionic | Sinter handling |
|---|---|---|---|
| C library | separate libc, versioned symbols | `libc.so` only | link normally; no symbol versioning |
| Threads | `libpthread.so` | pthread inside libc | never add `-lpthread` on Android |
| Realtime | `librt.so` | inside libc (mostly) | do not add `-lrt` |
| Dynamic loader | `dlopen` in libc / `libdl` | `libdl.so` | `std.dl` works; only libc/liblog/libandroid/libm/libdl may be `.so` |
| Math | `libm.so` | `libm.so` | `-lm` |
| Logging | syslog / stderr | `liblog.so` (`__android_log_print`) | `std.log` selects the liblog backend on Android; `-llog` is emitted only when the logger is generated |
| C++ runtime | system libstdc++ | app must ship `c++_static` | toolchain forces `c++_static` |
| Locale | full locale archive | C/POSIX locales only | `std.text.locale` is partial |
| `sys/event.h` (kqueue) | not on Linux | absent | use epoll/poll, not kqueue |
| io_uring | kernel feature | header exists, syscalls blocked by seccomp | compile-time `E_URING_UNAVAILABLE` |
| Trust store | `/etc/ssl/certs` | `/apex/com.android.conscrypt/cacerts`, `/system/etc/security/cacerts` | `std.crypto.pki` loads Android system stores, with `SINTER_ANDROID_CA` override |
| `fork`/`exec` | unrestricted | app sandbox restricts exec of non-native files | `std.process.exec` enforces the app-private sandbox and clears loader environment variables |
| `-static` | allowed | unsupported for APKs | toolchain rejects `-static` |

The Android link whitelist is enforced by `sinter --print-link`: only
`libc`, `liblog`, `libandroid`, `libm`, `libdl` and the public NDK OpenGL ES
libraries `libEGL`, `libGLESv3`, `libGLESv2` may appear as shared objects.
mbedTLS is linked from static archives inside a `-Wl,-Bstatic … -Wl,-Bdynamic`
window; LZ4/ZSTD are compiled from the vendored sources in the std package.

## 3. Available and unavailable APIs

### Available on Android (bionic / NDK)

- POSIX file I/O, `stat`, `statvfs`, `mmap`, `poll`, `epoll`, `eventfd`,
  `timerfd`, `inotify`, `signalfd`, `pthread`, `dlopen`.
- `getrandom` (API 28+) with `/dev/urandom` fallback.
- `android/log.h` (`liblog`) and `android/native_window.h`/`AAssetManager`
  (`libandroid`); `std.plat.android.asset` exposes APK assets and SAF documents.
- `ucontext` (`makecontext`/`swapcontext`) — used by the CPS async runtime.
- POSIX `regex.h`, `glob.h`, `fnmatch.h`, `termios.h`, `sys/shm.h`,
  `sys/resource.h`.

### Unavailable or restricted

- kqueue (`sys/event.h`), `io_uring` syscalls, `setitimer`-based sampling
  profiler on newer releases, opaque system OpenSSL, `/etc/ssl` CA bundle.
- `libpthread.so`, `librt.so`, `libcrypt.so` as separate shared libraries.
- Full locale databases and collation (`std.text.locale`, `std.text.icu`).
- Executing a shell/tool that is not part of the APK's native library set.

## 4. Build steps

### 4.1 Probe the toolchain

```sh
tools/android/build.sh --probe --abi arm64-v8a
```

This configures and links a tiny `liblog` program, which verifies the NDK, CMake,
sysroot and bionic dynamic linking without needing a project.

### 4.2 Build a Sinter project

```sh
cd my-project
/path/to/Sinter/tools/android/build.sh --abi arm64-v8a --build
# multiple ABIs:
/path/to/Sinter/tools/android/build.sh --abi arm64-v8a,armeabi-v7a --api 26 --build
```

The script:

1. finds the NDK (`--ndk`, `ANDROID_NDK_HOME`, `ANDROID_NDK_ROOT`, or newest
   `$HOME/Android/Sdk/ndk/*`),
2. runs `sinter emit-cmake` with `SINTER_TARGET`/`SINTER_ANDROID_API`,
3. configures with `tools/android/android.toolchain.cmake`,
4. optionally builds with `--build`.

Raw CMake usage:

```sh
cmake -S generated -B build-android -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE=tools/android/android.toolchain.cmake \
  -DANDROID_NDK="$ANDROID_NDK_HOME" \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-24 \
  -DSINTER_TARGET=aarch64-linux-android24
```

Static mbedTLS archives are shipped per ABI under
`tools/android/prebuilt/<abi>/{lib,include}` for `arm64-v8a`, `armeabi-v7a`,
`x86_64` and `x86` (mbedTLS 3.6.7, API 24, `-fPIC`, stripped).  The toolchain
selects them automatically; rebuild with `tools/android/build_prebuilt.sh` and
verify with `tools/android/verify_prebuilt.sh`.  LZ4/ZSTD are vendored C
sources under `packages/std/src/std/archive/vendor` and are compiled into the
generated project, so no LZ4 shared or prebuilt archive is required; legacy
`liblz4.a` files in the prebuilt directory are kept only for older toolchains.
Explicit overrides remain available:

```sh
-DSINTER_ANDROID_MBEDTLS_DIR=/path/to/abi/lib
-DSINTER_ANDROID_LZ4_DIR=/path/to/abi/lib
```

Each mbedTLS directory must contain `libmbedtls.a`, `libmbedx509.a` and
`libmbedcrypto.a` (legacy `liblz4.a` is optional).  The toolchain fails early
if a required archive is missing instead of silently picking a `.so`; `-static`
is rejected.

### 4.3 Link audit

```sh
cd my-project
SINTER_TARGET=aarch64-linux-android24 \
  /path/to/Sinter/tools/android/build.sh --print-link
```

The printed line may name only bionic shared libraries.  A manifest such as
`libs = ["-lssl", "libcrypto.so"]` exits non-zero with
`error[E_ANDROID_UNSUPPORTED]`.

## 5. Compile-time platform module

`packages/std/src/std/plat/android.sinter` (`std.plat.android`) exposes:

```sinter
import std.plat.android

isAndroid()   // true only for an android target; lowered to a literal
apiLevel()    // 24 by default, else SINTER_ANDROID_API / android<api> suffix
abi()         // "arm64-v8a" | "armeabi-v7a" | "x86_64" | "x86" | ""
describe()    // diagnostic label, e.g. "android/arm64-v8a"
```

These are resolved by `if::compilation`/`when::compilation`; generated C contains
the selected literal and no `getenv` or runtime OS-name comparison.

`@cfg(target_os = "android")` works through the existing platform target.
The new `@cfg(target_api = "30")` / `@cfg(api_level = "30")` keys compare the
same value as `apiLevel()`, so API-specific branches are compile-time as well.

## 6. Assets and storage

| Need | Android mechanism | Sinter status |
|---|---|---|
| APK assets | `AAssetManager` from `libandroid` | implemented in `std.plat.android.asset` |
| User documents | Storage Access Framework (SAF) through Java/Kotlin | implemented byte read/write + display name via JNI |
| App-private files | path from `Context.getFilesDir()`; normal POSIX I/O | works via `std.io`/`std.file` if the app passes the path |
| External storage | scoped storage; requires SAF or app-specific directory | SAF helpers; no generic directory walker |
| Shared preferences | Java/Kotlin API | out of scope |

The host app passes its `JavaVM*` and `Context` jobject once:

```sinter
import std
import std.plat.android.asset

setContext(vm as ptr, context as ptr)
val data = readAsset("shaders/default.spv")
val text = safReadBytes(contentUri)
safWriteBytes(contentUri, data)
```

`readAsset` throws `E_ANDROID_ASSET` when the asset is missing.  On a
non-Android target every asset/SAF entry point throws
`E_ANDROID_UNSUPPORTED`; there is deliberately no stdio fallback because that
would hide a packaging mistake.  `listAssets(prefix)` enumerates one directory
level.  SAF input streams are verified for file-backed providers; cloud
providers need the host app to pass an already-open descriptor.

## 7. Logging (`liblog`)

`std.log` selects its backend at compile time.  On Android, log records go
through `__android_log_print` with the logger name as tag and the Sinter level
mapped to the matching Android priority.  On every other target the existing
stderr formatting is unchanged.  `logBackend()` reports `"android-log"` or
`"stderr"`.

The compiler emits `target_link_libraries(<target> PRIVATE log)` only when the
generated sources include the logger, so programs that never log do not acquire
a `liblog.so` dependency.  `liblog` is on the `--print-link` whitelist.

## 8. TLS and CA paths

Android uses `/apex/com.android.conscrypt/cacerts` and
`/system/etc/security/cacerts` instead of the glibc bundle locations.
`std.crypto.pki` loads those directories on Android and also accepts
`SINTER_ANDROID_CA` as a PEM file or directory.  `trustStoreReport()` and
`trustStoreLoaded()` expose what was found.  `certificateVerifyStrict()` throws
`error[E_PKI]` when no trust store can be loaded; the compatible
`certificateVerify()` keeps the caller-chain fallback for pinned or offline use.

`std.net.tls` still has no system TLS/BoringSSL backend; cipher suites and
session handling remain the portable implementation.  mbedTLS is cross-built
as static archives for each ABI and linked only for programs importing
`std.crypto.pki`.

## 9. Failure codes

| Code | Meaning | When |
|---|---|---|
| `E_ANDROID_UNSUPPORTED` | a non-bionic `.so` was requested, or the NDK/toolchain is missing / a platform API is unavailable | `sinter --print-link`, `tools/android/build.sh`, std API |
| `E_SIMD_UNAVAILABLE` | `@simd_require` cannot be satisfied by the Android target | compile time (`sem`) |
| `E_URING_UNAVAILABLE` | `@require_uring` used for Android, or `io_uring_setup` failed | compile time (`sem`) / runtime |
| `E_ANDROID_ASSET` | APK asset/SAF document missing, JNI context absent, or unsupported provider | runtime |
| `E_ANDROID_SANDBOX` | executable outside the app-private sandbox or disabled shell helper | runtime |
| `E_PKI` | certificate parse/verification failed or no trust store loaded (strict) | runtime |
| `E_NOT_IMPLEMENTED` | an optional library (TLS, ZSTD, ICU) is absent | runtime |

`@require_uring` rejects Android even though the target OS is `linux`:
the bionic seccomp policy blocks the io_uring syscalls for apps.

## 10. Android std branches (K3)

Implemented in `std`:

- `std.plat.android.asset`: APK assets via `AAssetManager` and SAF documents via
  `ContentResolver`/JNI.  The app supplies `JavaVM*` and `Context` through
  `setContext`; there is no implicit context discovery.  Missing or unsupported
  resources report `E_ANDROID_ASSET`.
- `std.plat.android.fd`: `eventfd`/`timerfd` plus `async fun awaitEventFd` and
  `awaitTimerFd`, completed by the generated async runtime.  Non-Linux targets
  report `E_ANDROID_UNSUPPORTED`.
- `std.log`: liblog backend selected on Android.
- `std.crypto.pki`: Android CA directory loading with `SINTER_ANDROID_CA`
  override and strict verification.
- `std.process.exec`: app-private sandbox enforcement, `realpath` containment,
  loader-environment sanitising, close-on-exec; API 34+ uses `posix_spawn` with
  `addchdir_np`, older APIs use the fork/exec path.
- Prebuilt static mbedTLS/LZ4 for `arm64-v8a`, `armeabi-v7a`, `x86_64` and
  `x86` under `tools/android/prebuilt`, with reproducible build and verification
  scripts.

Remaining verification limits (not missing APIs):

- JNI/SAF/AAsset code is compile- and link-verified with the NDK but is not
  executed on a device or emulator in this repository's tests.
- `safOpenInputStream` exposes descriptors only for file-backed providers;
  other providers must use `safReadBytes`.
- Asset enumeration walks one directory level, not a recursive tree.
- The Android CPS fiber backend is unavailable because bionic does not export
  the `ucontext` functions; Android defaults to the pthread async backend.

## 11. Remaining Android work

Still not claimed as done:

- Automated CI on a device/emulator. `tools/android/device_smoke/run.sh` was
  run manually on arm64-v8a devices (including Android 12 / API 31 and API 37)
  and passes JNI/SAF/AAsset, eventfd/timerfd, liblog and CA checks; the other
  ABIs are compile/link verified only (API 24 x86_64 emulator smoke also passes
  when run manually).
- Cloud/document providers beyond file-backed `safOpenInputStream`.
- Recursive asset enumeration.
- A system TLS backend or bundled BoringSSL for `std.net.tls`.
- CPS async backend on bionic; Android uses only the bounded pthread backend.
- Process groups/sessions/PTY in the Android sandbox, and API 21–23 devices.
- Release APK packaging, instrumentation and backtrace integration (the smoke
  script builds a debug APK only).

## 12. std-lite Android tier

`packages/std-lite/src/std/lite/android.sinter` is an independent, heap-free
Android tier:

- compile-time ABI/API (`__ANDROID__`, `__ANDROID_API__`, arch) and
  `android_get_device_api_level`;
- `__android_log_write` with fixed static tag/message buffers (no malloc);
- `eventfd`/`timerfd`/`close`/`read`/`write` raw descriptors;
- `clock_gettime(CLOCK_MONOTONIC)`;
- fixed-capacity `BytesView` (pointer + length) with status codes.

It imports no `std.*`, uses no heap, threads, filesystem, floating point,
generics, dynlib or async. Non-Android valid calls return
`LITE_ERR_UNSUPPORTED`.

ROM report (`packages/std-lite/rom_report.sh --android`) cross-compiles with
the NDK and enforces 4 KiB/module and 32 KiB total:

| ABI | std.lite.android ROM | lite subtotal (excl. runtime) |
|---|---:|---:|
| arm64-v8a | 2475 | 8314 |
| armeabi-v7a | 2461 | 11760 |
| x86_64 | 3074 | 8863 |

Runtime text (~5.9–6.2 KiB) is reported separately as INFO and excluded from
the budget.  Host `std_lite`, `std_lite_bad`, `lite_mix`, `std_lite_android`
and `std_lite_android_bad` tests pass; the Android `abi_check.sh` compiles and
links the arm64 object with `liblog`, with a host `-D__ANDROID__` compile
fallback.  ROM numbers are object `text+data` sizes, not final APK size, and
device execution is not part of the test suite.

## 13. Async backends on Android

Android uses a **dual-backend rule**, enforced by the driver:

| Platform | Default backend | Explicit `--async-backend=cps` | Explicit `--async-backend=thread` |
|---|---|---|---|
| Linux / macOS / Windows host | `cps` | accepted | accepted (debug/comparison) |
| Android (any NDK ABI) | `thread` | rejected with `error[E_ANDROID_UNSUPPORTED]` | accepted (the default) |

The CPS backend uses `ucontext_t` fibers. Bionic declares `ucontext_t` but
does not export `getcontext`/`makecontext`/`swapcontext`, so an Android build
must not silently emit CPS code: the driver fails before code generation with

```text
error[E_ANDROID_UNSUPPORTED]: Android supports only --async-backend=thread
```

`thread` starts one pthread per live future. Its cost is therefore linear in
the number of concurrently live tasks. Measured on the arm64-v8a device
(`2A141FDH300APB`, API 37) with `tools/android/device_smoke/run.sh --bench`
(the test holds every task at a gate so all remain live):

| Live tasks `n` | Process threads | Delta over baseline | Spawn+hold time |
|---:|---:|---:|---:|
| 1 | 19 | 2 | 0 ms |
| 8 | 26 | 9 | 0 ms |
| 16 | 34 | 17 | 22 ms |
| 32 | 50 | 33 | 4 ms |
| 64 | 82 | 65 | 33 ms |
| 128 | 146 | 129 | 18 ms |

Delta is essentially `n + 1` (the benchmark wrapper future). 1000 concurrent
tasks would mean ~1000 OS threads, so the backend has an explicit upper limit
instead of letting the process exhaust its address space or `pthread_create`:

- default limit: **256** live thread-backed futures on Android;
- override with the environment variable `SINTER_ANDROID_ASYNC_THREADS`
  (set it before the process starts, or with `setenv` from JNI); a value of
  `0` disables the cap and is not recommended for production;
- exceeding the limit writes exactly one diagnostic and aborts the process:

```text
error[E_ANDROID_ASYNC_THREADS]: thread async backend reached its limit
(256 of 256); await tasks or raise SINTER_ANDROID_ASYNC_THREADS
```

`run.sh --limit-test` verifies this on-device: it sets a limit of 16 and starts
24 tasks; logcat contains the diagnostic and the script prints
`SINTER_ANDROID_DEVICE_THREAD_LIMIT status=ok`. Use `await`, bounded worker
queues, or `std.task` executors to keep the number of *live* futures under the
limit; raising the environment variable only moves the OS-thread cost, it does
not make the backend scalable.
