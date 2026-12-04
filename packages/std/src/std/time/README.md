# std.time (nested modules)

Implemented:
- `std.time.clock` — realtime/monotonic/process/thread clocks, resolution, ns/ms sleep, monotonic stopwatch.
- `std.time.zone` — UTC/local broken-down fields, `mktime`/`timegm`, `strftime`, `strptime`, timezone offset and name, ISO-8601 UTC formatting.
- `std.time.cron` — validated five-field cron with `*`, lists, ranges and steps; `matches` and `next` in UTC.

Not implemented:
- Cron seconds field, named months/weekdays, `@daily`-style macros and timezone-aware scheduling are not implemented.
- No bundled IANA timezone database; the host libc timezone data is used.
- No chrono/duration arithmetic type beyond the clock helpers.
