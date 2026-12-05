#!/usr/bin/env bash
# Timing runs: 7 rounds, variants interleaved within each round. Run when no other benchmark is running.
# Output: results/timing_raw.csv  (variant,input,sort_ms,checksum,ok,maxrss_kb)
set -eu
D=$(cd "$(dirname "$0")" && pwd)
T=${GNU_TIME:?set GNU_TIME to GNU time}
OUT=$D/results/timing_raw.csv
: > "$OUT"
uptime > "$D/results/timing_load.txt"
for round in 1 2 3 4 5 6 7; do
  for v in qsort msort_fp msort_inl hand hand_fp introsort branchless; do
    line=$("$T" -f '%M' -o "$D/results/.rss" "$D/bin/bench_c" "$v" random)
    echo "$line,$(cat "$D/results/.rss")" >> "$OUT"
  done
  for v in unstable unstable_fp stable hand; do
    line=$("$T" -f '%M' -o "$D/results/.rss" "$D/bin/bench_rs" "$v" random)
    echo "$line,$(cat "$D/results/.rss")" >> "$OUT"
  done
done
uptime >> "$D/results/timing_load.txt"
