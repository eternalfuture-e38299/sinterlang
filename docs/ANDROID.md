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
| Logging | syslog / stderr | `liblog.so` (`__android_log_print`) | not wired into `std.log` yet (J2) |
| C++ runtime | system libstdc++ | app must ship `c++_static` | toolchain forces `c++_static` |
| Locale | full locale archive | C/POSIX locales only | `std.text.locale` is partial |
| `sys/event.h` (kqueue) | not on Linux | absent | use epoll/poll, not kqueue |
| io_uring | kernel feature | header exists, syscalls blocked by seccomp | compile-time `E_URING_UNAVAILABLE` |
| Trust store | `/etc/ssl/certs` | `/apex/com.android.conscrypt/cacerts`, `/system/etc/security/cacerts` | `std.crypto.pki` does not read it yet (J2) |
| `fork`/`exec` | unrestricted | app sandbox restricts exec of non-native files | `std.process.exec` is partial |
| `-static` | allowed | unsupported for APKs | toolchain rejects `-static` |

The Android link whitelist is enforced by `sinter --print-link`: only
`libc`, `liblog`, `libandroid`, `libm` and `libdl` may appear as shared objects.
mbedTLS and LZ4 must be static archives selected inside a
`-Wl,-Bstatic … -Wl,-Bdynamic` window.

## 3. Available and unavailable APIs

### Available on Android (bionic / NDK)

- POSIX file I/O, `stat`, `statvfs`, `mmap`, `poll`, `epoll`, `eventfd`,
  `timerfd`, `inotify`, `signalfd`, `pthread`, `dlopen`.
- `getrandom` (API 28+) with `/dev/urandom` fallback.
- `android/log.h` (`liblog`) and `android/native_window.h`/`AAssetManager`
  (`libandroid`), although Sinter does not expose assets yet.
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

Static third-party archives:

```sh
-DSINTER_ANDROID_MBEDTLS_DIR=/path/to/abi/lib
-DSINTER_ANDROID_LZ4_DIR=/path/to/abi/lib
```

Each directory must contain `libmbedtls.a`, `libmbedx509.a`, `libmbedcrypto.a`
and/or `liblz4.a`.  The toolchain fails early if the archive is missing instead
of silently picking a `.so`; `-static` is rejected.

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
| APK assets | `AAssetManager` from `libandroid` | **not implemented** (J2) |
| User documents | Storage Access Framework (SAF) through Java/Kotlin | **not implemented** (J2) |
| App-private files | path from `Context.getFilesDir()`; normal POSIX I/O | works via `std.io`/`std.file` if the app passes the path |
| External storage | scoped storage; requires SAF or app-specific directory | no dedicated helper |
| Shared preferences | Java/Kotlin API | out of scope |

Sinter has no JNI bridge in this tree.  An Android host app should pass an
already-opened file descriptor or an app-private absolute path to native code.

## 7. Logging (`liblog`)

`std.log` currently writes to stderr.  On Android, stderr from a native
executable is visible only when launched from a terminal; an APK should use
`__android_log_print`.  A `std.plat.android.log` helper is **not implemented**
in J1 and remains in J2.  The link whitelist already permits `liblog.so`, so the
follow-up is a small C binding plus a priority mapping, not a toolchain change.

## 8. TLS and CA paths

`std.net.tls` loads OpenSSL with `dlopen`.  Android has no public system
`libssl.so`/`libcrypto.so` for apps, so `tlsAvailable()` is false and the module
throws `error[E_NOT_IMPLEMENTED]`; it never falls back to plaintext.  To use TLS
on Android in a future change, vendor BoringSSL/OpenSSL as a static archive or
ship `libssl.so`/`libcrypto.so` in the APK and extend the whitelist deliberately.

`std.crypto.pki` (mbedTLS) looks for these CA bundles:

```
/etc/ssl/certs/ca-certificates.crt
/etc/pki/tls/certs/ca-bundle.crt
/etc/ssl/cert.pem
```

None exist on Android.  Certificate verification therefore uses the caller's
chain as the trust anchor.  Reading the Android system store
(`/apex/com.android.conscrypt/cacerts/`, `/system/etc/security/cacerts/`) is a
J2 item.  mbedTLS must be cross-built as static archives for the ABI and passed
through `SINTER_ANDROID_MBEDTLS_DIR`.

## 9. Failure codes

| Code | Meaning | When |
|---|---|---|
| `E_ANDROID_UNSUPPORTED` | a non-bionic `.so` was requested, or the NDK/toolchain is missing | `sinter --print-link`, `tools/android/build.sh` |
| `E_SIMD_UNAVAILABLE` | `@simd_require` cannot be satisfied by the Android target | compile time (`sem`) |
| `E_URING_UNAVAILABLE` | `@require_uring` used for Android, or `io_uring_setup` failed | compile time (`sem`) / runtime |
| `E_NOT_IMPLEMENTED` | an optional library (TLS, LZ4, ZSTD, ICU) is absent | runtime |

`@require_uring` now rejects Android even though the target OS is `linux`:
the bionic seccomp policy blocks the io_uring syscalls for apps.

## 10. J2 — remaining Android-specific std work

These are deliberately **not** claimed as implemented:

- `AAssetManager` (`libandroid`) asset reads and APK asset enumeration.
- SAF / `ContentResolver` bridge (needs a host-app callback or JNI).
- `eventfd` / `timerfd` wrappers in `std.io` (the syscalls exist; no std API).
- `__android_log_print` backend for `std.log`.
- Android CA store parsing in `std.crypto.pki`.
- A system TLS backend or bundled BoringSSL for `std.net.tls`.
- Prebuilt static mbedTLS/LZ4 recipes for all four ABIs.
- Android-specific `std.process.exec` constraints, job/session handling.
- Instrumentation/backtrace validation on real devices and API 21–23.
