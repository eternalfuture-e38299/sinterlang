# std.sync (nested modules)

Implemented:
- `std.sync.channel` — bounded MPMC channel of `i64`, blocking/non-blocking send/receive, close and size.
- `std.sync.rwlock` — reader/writer lock over pthreads (SRWLock on Windows).
- `std.sync.atomic` — sequentially consistent 64-bit load/store/add/sub/exchange/CAS.

Not implemented:
- Generic typed channels (values are `i64`; pointers can be passed with `ptrFromInt`).
- Semaphores, barriers and futex-level primitives.
- Atomics smaller than 64 bits.
