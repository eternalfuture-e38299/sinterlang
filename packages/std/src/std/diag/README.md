# std.diag (nested modules)

Implemented:
- `std.diag.backtrace` — `backtrace(3)` frames and `dladdr` symbolization on Linux/macOS.
- `std.diag.profiler` — SIGPROF/`setitimer` sampling profiler collecting return addresses, with sample text output.

Not implemented:
- Windows backtraces and profiler (`E_NOT_IMPLEMENTED`).
- DWARF/PDB line-number symbolization, flamegraph aggregation and async-signal-safe unwinding (the profiler handler calls `backtrace`, documented as best-effort).
