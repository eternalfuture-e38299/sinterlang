# std.task (nested modules)

Implemented:
- `std.task.pool` — named task pool over `std.async.executor` with submit/shutdown.
- `std.task.future` — prefixed wrappers for cancel, readiness, timeout wait, release and select.

Not implemented:
- Work stealing, priority queues, cancellation of queued tasks and structured concurrency.
- Tasks use the existing `(ptr) -> ptr` contract; no closure/heap-allocated argument marshaling is provided.
