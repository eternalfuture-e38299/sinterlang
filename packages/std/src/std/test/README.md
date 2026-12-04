# std.test (nested modules)

Implemented:
- `std.test.assertions` — true/false/int/text/near/null assertions and `assertThrows`.
- `std.test.param` — named case runner, pairwise case generation and benchmark helpers.
- `std.test.bench` — total/average nanosecond benchmarks.
- `std.test.fuzz` — deterministic xorshift64* generator and byte mutation helper.

Not implemented:
- Test discovery/runner, fixtures, snapshots, property shrinking and coverage reporting.
- The helpers throw on failure; the repository harness decides pass/fail from process output.
