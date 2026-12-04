# std.process (nested modules)

Implemented:
- `std.process.exec` — shell run/capture, fork+execvp spawn with one argument per line, wait status decoding, signals, pid/ppid.
- `std.process.env` — get/set/unset/list environment variables.
- `std.process.shm` — POSIX shared memory create/open/map/read/write/close/unlink.
- `std.process.rlimit` — get/set soft and hard resource limits.

Not implemented:
- Windows: `processSpawn`, shared memory and rlimits return `E_NOT_IMPLEMENTED`; shell helpers use the platform `system`/`popen`.
- No argument vector quoting layer; spawning arguments cannot contain newlines.
- No process groups, sessions, PTY allocation or Windows job objects.
