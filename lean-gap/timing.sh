#!/usr/bin/env bash
# Sort time of C, Rust and the Lean variants: ROUNDS interleaved rounds.
# Run after run.sh (it builds lean-gap/bin) and scripts/build_qs.sh (bin/qs_rs).
# Usage: bash lean-gap/timing.sh   (GNU time as TIME=/path/to/time if not /usr/bin/time)
set -uo pipefail
G=$(cd "$(dirname "$0")" && pwd)
R=$(cd "$G/.." && pwd)
TIME=${TIME:-/usr/bin/time}
ROUNDS=${ROUNDS:-9}
OUT=$G/results/timing_raw.csv
LOAD=$G/results/timing_load.txt
TMP=$G/results/.time.tmp
VARIANTS=(
  "$G/bin/qs_c -"
  "$R/bin/qs_rs checked" "$R/bin/qs_rs unchecked"
  "$G/bin/qs_lean nat" "$G/bin/qs_lean usize" "$G/bin/qs_lean usize_fast" "$G/bin/qs_lean proved"
  "$G/bin/qs_lean unboxed" "$G/bin/qs_lean unboxed_proved" "$G/bin/qs_lean unboxed_excl" "$G/bin/qs_lean unboxed_raw"
)
echo "round,variant,sort_ms,checksum,first,last,sorted,total_s,maxrss_kb" > "$OUT"
: > "$LOAD"
for r in $(seq 1 "$ROUNDS"); do
  echo "round $r: $(uptime)" >> "$LOAD"
  for v in "${VARIANTS[@]}"; do
    set -- $v
    if [ "$2" = "-" ]; then line=$("$TIME" -f "%e,%M" -o "$TMP" "$1" 2>/dev/null)
    else line=$("$TIME" -f "%e,%M" -o "$TMP" "$1" "$2" 2>/dev/null); fi
    echo "$r,$line,$(cat "$TMP")" >> "$OUT"
  done
done
rm -f "$TMP"
python3 "$G/timing_summary.py" "$OUT" | tee "$G/results/timing_summary.txt"
