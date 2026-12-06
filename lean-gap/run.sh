#!/usr/bin/env bash
# Build the C quicksort (with and without the sort) and every Lean variant,
# then record user-space CPU counters for each: perf stat -r 5.
# Usage: bash lean-gap/run.sh   (needs gcc, lake/elan for the toolchain in
# lean/lean-toolchain, and perf; PERF=/path/to/perf to override)
set -euo pipefail
G=$(cd "$(dirname "$0")" && pwd)
R=$(cd "$G/.." && pwd)
PERF=${PERF:-perf}
BIN=$G/bin
OUT=$G/results
mkdir -p "$BIN" "$OUT"

gcc -O2 -o "$BIN/qs_c" "$R/c/qs.c"
gcc -O2 -o "$BIN/qs_c_nosort" "$G/c/qs_nosort.c"
(cd "$G/lean" && lake build qslean)
cp "$G/lean/.lake/build/bin/qslean" "$BIN/qs_lean"

uptime > "$OUT/load.txt"
run() {   # name binary [arg]
  local name=$1; shift
  "$PERF" stat -r 5 -x, -e cycles:u,instructions:u,branches:u,branch-misses:u -o "$OUT/$name.csv" "$@" > /dev/null
}
run c_nosort "$BIN/qs_c_nosort"
run c "$BIN/qs_c"
for v in nosort nat usize usize_fast proved boxed_raw; do
  run "lean_$v" "$BIN/qs_lean" "$v"
done
for v in unboxed_nosort unboxed unboxed_readchk unboxed_writechk unboxed_excl unboxed_proved unboxed_raw; do
  run "lean_$v" "$BIN/qs_lean" "$v"
done
uptime >> "$OUT/load.txt"
python3 "$G/table.py" "$OUT" | tee "$OUT/table.txt"
