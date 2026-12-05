#!/usr/bin/env bash
# Appendix A (library sorts): run every variant ROUNDS times, round-robin,
# recording sort time (printed by the program), total process wall time and
# peak RSS (GNU time). Run after build.sh.
# Writes results/raw.csv and results/load.txt (uptime before each round).
set -uo pipefail
. "$(dirname "$0")/env.sh"
need_gnu_time
ROUNDS=${ROUNDS:-7}
OUT=$ROOT/results/raw.csv
LOAD=$ROOT/results/load.txt
TMP=$ROOT/results/.time.tmp

VARIANTS=(
  "sort_c qsort" "sort_c introsort"
  "sort_rs unstable" "sort_rs stable"
  "sort_lean qsort" "sort_lean qsort_shared" "sort_lean qsort_closed" "sort_lean list_mergesort"
  "sort_lean swaps_unique" "sort_lean swaps_persistent"
  "sort_ml rocq_mergesort" "sort_ml ocaml_list_sort" "sort_ml ocaml_array_sort" "sort_ml ocaml_array_stable_sort"
)

echo "round,variant,sort_ms,checksum,first,last,sorted,total_s,maxrss_kb" > "$OUT"
: > "$LOAD"
for r in $(seq 1 "$ROUNDS"); do
  echo "round $r: $(uptime)" | tee -a "$LOAD"
  for v in "${VARIANTS[@]}"; do
    set -- $v
    line=$("$GNU_TIME" -f "%e,%M" -o "$TMP" "$BIN/$1" "$2" 2>/dev/null)
    echo "$r,$line,$(cat "$TMP")" >> "$OUT"
  done
done
rm -f "$TMP"
echo "done: $OUT"
