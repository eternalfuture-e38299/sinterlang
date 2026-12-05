# std.plat (platform layers)

Implemented:

- `std.platform` — runtime/native platform detection (`target`/`os`/`arch`/`cpuCount`)
  for native and cross builds.
- `std.plat.android` — compile-time Android facts (`isAndroid`, `apiLevel`, `abi`,
  `describe`); no runtime OS-string probing.
- `std.plat.android.fd` — `eventfd` / `timerfd` wrappers plus Future-returning
  `awaitEventFd` / `awaitTimerFd`. Real bionic/Linux syscalls; other targets return
  `error[E_ANDROID_UNSUPPORTED]` through `fdLastError()`.
- `std.plat.android.asset` — APK assets through `AAssetManager` and SAF documents
  through `ContentResolver`/JNI. **Requires a host-supplied `JavaVM*` and
  `Context`** via `setContext`; on host/non-Android every operation throws
  `error[E_ANDROID_UNSUPPORTED]`.

## Android module contract

`std.plat.android.asset` is a native-library API, not an executable helper.
An Android app must call `setContext(vm, context)` from JNI before using:

| Function | Android behaviour |
|---|---|
| `readAsset(name)` | `AAssetManager_fromJava` + `AAsset_read`; missing asset throws `error[E_ANDROID_ASSET]`; no stdio fallback |
| `listAssets(prefix)` | `AAssetManager_openDir` listing (directory or name prefix), returns `List<str>` |
| `safReadBytes(uri)` | `ContentResolver.openInputStream` → byte buffer |
| `safWriteBytes(uri, data)` | `ContentResolver.openOutputStream` |
| `safOpenInputStream(uri)` | duplicated `ParcelFileDescriptor` fd for file-backed providers; other providers report `error[E_ANDROID_ASSET]`, use `safReadBytes` |
| `safDisplayName(uri)` | `ContentResolver.query(OpenableColumns.DISPLAY_NAME)` |

`std.plat.android.fd` calls the syscalls directly on `__linux__` (including
Android). `awaitEventFd` is an `async fun`, so its Future is completed by the
normal generated async runtime when the blocking read returns. A separate OS
thread or epoll loop must write/tick the descriptor; the wrapper never reports a
fabricated completion. On non-Linux targets `fdAvailable()` is false and
`fdLastError()` starts with `error[E_ANDROID_UNSUPPORTED]`.

The compiler emits `target_link_libraries(<target> PRIVATE android)` only when
the asset module is generated, and `log` only when the logger is generated.
Non-Android builds are unchanged.

Known gaps:

- No JNI `Context` discovery; the app must pass it.
- APK asset enumeration is one directory level, not a recursive walk.
- SAF `openInputStream` can only expose a descriptor for file-backed providers.
- eventfd/timerfd integration with epoll is available through the returned fds;
  the module does not own an event loop.
