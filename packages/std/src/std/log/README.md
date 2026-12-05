# std.log (nested modules)

Implemented:
- `std.log.logger` — levels, stderr output, persistent fields, optional JSON lines, timestamped records. On Android the same formatted record is sent to `__android_log_print` with the logger name as the tag; host builds keep writing to stderr.
- `std.log.trace` — in-process spans with monotonic durations and newline-delimited export.

Not implemented:
- No async sinks, rotation, sampling, OpenTelemetry exporter, or distributed trace propagation.
- Logging is process-local. Host output goes to stderr; Android output requires `liblog` (the compiler adds it only when this module is generated).
