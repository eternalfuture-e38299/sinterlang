# std.process (nested modules)

Implemented:
- `std.process.exec` — shell run/capture, fork+execvp spawn with one argument per line, wait status decoding, signals, pid/ppid.
- `std.process.env` — get/set/unset/list environment variables.
- `std.process.shm` — POSIX shared memory create/open/map/read/write/close/unlink.
- `std.process.rlimit` — get/set soft and hard resource limits.

Android sandbox:

- `setAndroidSandbox(path)` configures the app-private directory. It must be an
  absolute path and is canonicalized with `realpath`.
- On Android `processSpawn` chdirs into that directory, resolves the executable,
  and rejects anything that resolves outside it (`error[E_ANDROID_SANDBOX]`).
- Every inherited descriptor above stderr is closed before `execve` (or
  `POSIX_SPAWN_CLOEXEC_DEFAULT` on API 34+ with `posix_spawn`), and the child
  environment is filtered to remove `LD_PRELOAD`, `LD_LIBRARY_PATH`, `LD_AUDIT`,
  `DYLD_INSERT_LIBRARIES` and related loader variables.
- With no sandbox configured, Android `processSpawn` refuses to exec; shell
  helpers (`processRunShell`/`processCapture`) are disabled on Android.
- Non-Android builds keep the previous `fork`+`execvp` path and shell helpers
  unchanged; `setAndroidSandbox` returns false with `error[E_ANDROID_UNSUPPORTED]`.

Not implemented:
- Windows: `processSpawn`, shared memory and rlimits return `E_NOT_IMPLEMENTED`; shell helpers use the platform `system`/`popen`.
- No argument vector quoting layer; spawning arguments cannot contain newlines.
- No process groups, sessions, PTY allocation or Windows job objects.
- Android sandboxing is path/environment based; SELinux and the app's own
  `nativeLibraryDir` policy still decide whether an executable can run.
