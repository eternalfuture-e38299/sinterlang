# std.io (nested modules)

Implemented:
- `std.io.stdio` — buffered `FILE*` open/read/write/seek/tell/flush/readLine/readAll.
- `std.io.pipe` — anonymous pipes, FIFO creation, `popen`/`pclose`, raw fd read/write.
- `std.io.tty` — `isatty`, terminal size, raw mode and echo control (POSIX termios).
- `std.io.poll` — reusable `poll(2)` set with readiness counts and revents.
- `std.io.mmap` — mapped-file read/write/flush over `mmap`.
- `std.io.lock` — blocking and non-blocking advisory `fcntl` record locks.
- `std.io.dir` — `opendir`/`readdir` iteration with rewind.

Not implemented:
- Windows: mmap, file locks, directory iteration, TTY raw mode and `poll` return unsupported values (`E_NOT_IMPLEMENTED` semantics documented per function). `StdioFile`, pipes and `popen` work on Windows.
- `io_uring` is deliberately not part of this group (owned separately).
- No asynchronous buffering layer is added on top of stdio.
