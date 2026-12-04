# std.sys (nested modules)

Implemented:
- `std.sys.posix` — uname fields, uid/euid/gid/egid, hostname, sysconf, access(2) checks, umask, errno text.
- `std.sys.epoll` — Linux epoll set with wait results.
- `std.sys.kqueue` — macOS/BSD kqueue set; unavailable elsewhere.
- `std.sys.windows` — Windows tick count, computer name and temp path; unsupported values elsewhere.

Not implemented:
- Windows ACL/registry/service management and IOCP.
- Linux-specific namespaces, cgroups, signals beyond basic process kill.
- On non-matching platforms the constructors fail and waits return -1 rather than pretending support.
