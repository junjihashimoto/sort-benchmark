#!/usr/bin/env bash
# Diagnostic variant (OCaml over Rocq's Parray), ROUNDS runs, appended to
# results/qs_raw.csv. Run after run_qs.sh and build_qs_parray.sh.
set -uo pipefail
. "$(dirname "$0")/env.sh"
need_gnu_time
ROUNDS=${ROUNDS:-7}
TMP=$ROOT/results/.time.tmp
for r in $(seq 1 "$ROUNDS"); do
  echo "round $r: $(uptime)" | tee -a "$ROOT/results/qs_load.txt"
  line=$("$GNU_TIME" -f "%e,%M" -o "$TMP" "$BIN/qs_ml_parray" 2>/dev/null)
  echo "$r,$line,$(cat "$TMP")" >> "$ROOT/results/qs_raw.csv"
done
rm -f "$TMP"
