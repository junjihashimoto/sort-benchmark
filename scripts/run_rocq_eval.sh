#!/usr/bin/env bash
# Run the quicksort inside Rocq's evaluators (vm_compute / native_compute /
# cbv / lazy) and the Stdlib list merge sort under vm_compute.
# Usage: bash scripts/run_rocq_eval.sh FILE...   (files in rocq/qs/eval, without .v)
# Example: bash scripts/run_rocq_eval.sh Load VmQs1M NativeQs1M VmMs1M Cbv10k
# Needs rocq/qs/QsRocq.vo and MsRocq.vo (scripts/build_qs.sh builds them).
# Appends to results/rocq_eval.txt.
set -uo pipefail
. "$(dirname "$0")/env.sh"
need_rocqpath
need_gnu_time
E=$ROOT/rocq/qs/eval
OUT=$ROOT/results/rocq_eval.txt
cd "$E"
for f in "$@"; do
  echo "===== $f.v  ($(uptime))" | tee -a "$OUT"
  timeout 600 "$GNU_TIME" -f "TOTAL wall=%es maxrss=%MkB exit=%x" \
    rocq compile -R .. QS "$f.v" 2>&1 | tee -a "$OUT"
  rm -f "$f.vo" "$f.vok" "$f.vos" "$f.glob" ".$f.aux"
done
