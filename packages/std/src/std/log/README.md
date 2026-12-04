# std.log (nested modules)

Implemented:
- `std.log.logger` — levels, stderr output, persistent fields, optional JSON lines, timestamped records.
- `std.log.trace` — in-process spans with monotonic durations and newline-delimited export.

Not implemented:
- No async sinks, rotation, sampling, OpenTelemetry exporter, or distributed trace propagation.
- Logging is process-local and writes to stderr directly.
