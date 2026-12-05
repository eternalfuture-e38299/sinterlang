#!/bin/sh
# H6 throughput gate: serial-vs-parallel throughput on the same case subset,
# plus the fully-cached incremental wall time for the whole suite.
#
#   sh tests/bench_throughput.sh [sinter]
#
# Exit 0 only when throughput ratio >= 2.5x and the warm full-suite run is
# under 2 seconds.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BIN=${1:-$ROOT/src/sinter/build/cmake/sinter}
case "$BIN" in /*) ;; *) BIN="$PWD/$BIN" ;; esac
JOBS=${SINTER_TEST_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}
FILTER=${SINTER_BENCH_FILTER:-'^(accessor|aes|algo|ann|arena|async|bytes|cstd|derive|dl|features_manifest|genericclass|iotest|jsonlib|langfix|netkit|reflection|result|stack|sync|tailcall)$'}
TMP=${TMPDIR:-/tmp}/sinter_bench_$$
trap 'rm -rf "$TMP"' EXIT INT TERM
mkdir -p "$TMP"

LAST_MS=0
LAST_RC=0
LAST_COUNT=0

# $(1)=label $(2)=jobs $(3)=cache dir $(4)=filter (empty = full suite)
# $(5)=keep cache (1) or reset it (0)
run_case() {
    label=$1 jobs=$2 cache=$3 filter=$4 keep=${5:-0}
    [ "$keep" = 1 ] || rm -rf "$cache"
    start=$(date +%s%N)
    if [ -n "$filter" ]; then
        SINTER_TEST_JOBS=$jobs SINTER_TEST_CACHE=$cache SINTER_TEST_FILTER=$filter \
            CC=${CC:-clang} sh "$ROOT/tests/check.sh" "$BIN" > "$TMP/$label.log" 2>&1
    else
        SINTER_TEST_JOBS=$jobs SINTER_TEST_CACHE=$cache \
            CC=${CC:-clang} sh "$ROOT/tests/check.sh" "$BIN" > "$TMP/$label.log" 2>&1
    fi
    LAST_RC=$?
    end=$(date +%s%N)
    LAST_MS=$(( (end - start) / 1000000 ))
    LAST_COUNT=$(sed -n 's/^通过 \([0-9][0-9]*\)，失败.*/\1/p' "$TMP/$label.log" | tail -1)
    [ -n "$LAST_COUNT" ] || LAST_COUNT=0
    printf '%s: rc=%s cases=%s wall_ms=%s\n' "$label" "$LAST_RC" "$LAST_COUNT" "$LAST_MS"
    if [ "$LAST_RC" -ne 0 ]; then
        tail -8 "$TMP/$label.log"
        exit 1
    fi
}

run_case serial 1 "$TMP/serial" "$FILTER"
SERIAL_MS=$LAST_MS
SERIAL_CASES=$LAST_COUNT
run_case parallel "$JOBS" "$TMP/parallel" "$FILTER"
PARALLEL_MS=$LAST_MS
PARALLEL_CASES=$LAST_COUNT

if [ "$SERIAL_MS" -le 0 ] || [ "$PARALLEL_MS" -le 0 ] || [ "$SERIAL_CASES" -ne "$PARALLEL_CASES" ]; then
    echo "THROUGHPUT_RATIO=invalid (serial=$SERIAL_CASES parallel=$PARALLEL_CASES)"
    exit 1
fi
RATIO=$(awk -v s="$SERIAL_MS" -v p="$PARALLEL_MS" 'BEGIN { printf "%.2f", s / p }')

# Prime the full-suite cache, then measure the no-op incremental run.
run_case warm_prepare "$JOBS" "$TMP/warm" ""
run_case warm "$JOBS" "$TMP/warm" "" 1
WARM_MS=$LAST_MS
WARM_CASES=$LAST_COUNT

printf 'THROUGHPUT_RATIO=%s (serial_ms=%s parallel_ms=%s cases=%s)\n' "$RATIO" "$SERIAL_MS" "$PARALLEL_MS" "$SERIAL_CASES"
printf 'WARM_CACHE_MS=%s cases=%s\n' "$WARM_MS" "$WARM_CASES"

awk -v r="$RATIO" 'BEGIN { exit (r >= 2.5 ? 0 : 1) }' || {
    echo "FAIL: throughput ratio $RATIO < 2.5"
    exit 1
}
[ "$WARM_MS" -lt 2000 ] || {
    echo "FAIL: warm incremental run ${WARM_MS}ms >= 2000ms"
    exit 1
}
echo "PASS: H6 throughput gate"
