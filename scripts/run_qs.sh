#!/usr/bin/env bash
# Main benchmark: ROUNDS round-robin rounds of the hand-written quicksort
# (one run of every variant per round). Run after build_qs.sh.
# Writes results/qs_raw.csv and results/qs_load.txt (uptime before each round).
set -uo pipefail
. "$(dirname "$0")/env.sh"
need_gnu_time
ROUNDS=${ROUNDS:-7}
OUT=$ROOT/results/qs_raw.csv
LOAD=$ROOT/results/qs_load.txt
TMP=$ROOT/results/.time.tmp

VARIANTS=(
  "qs_c -"
  "qs_rs checked" "qs_rs unchecked"
  "qs_lean nat" "qs_lean usize" "qs_lean usize_fast"
  "qs_ml hand_ocaml" "qs_ml_unsafe hand_ocaml_unsafe"
  "qs_rocq -"
)

echo "round,variant,sort_ms,checksum,first,last,sorted,total_s,maxrss_kb" > "$OUT"
: > "$LOAD"
for r in $(seq 1 "$ROUNDS"); do
  echo "round $r: $(uptime)" | tee -a "$LOAD"
  for v in "${VARIANTS[@]}"; do
    set -- $v
    if [ "$2" = "-" ]; then
      line=$("$GNU_TIME" -f "%e,%M" -o "$TMP" "$BIN/$1" 2>/dev/null)
    else
      line=$("$GNU_TIME" -f "%e,%M" -o "$TMP" "$BIN/$1" "$2" 2>/dev/null)
    fi
    echo "$r,$line,$(cat "$TMP")" >> "$OUT"
  done
done
rm -f "$TMP"
echo "done: $OUT"
