#!/usr/bin/env bash
# Run each Appendix A variant once (after build.sh).
. "$(dirname "$0")/env.sh"
for v in qsort introsort; do "$BIN/sort_c" $v; done
for v in unstable stable; do "$BIN/sort_rs" $v; done
for v in qsort qsort_shared qsort_closed list_mergesort swaps_unique swaps_persistent; do "$BIN/sort_lean" $v; done
for v in rocq_mergesort ocaml_list_sort ocaml_array_sort ocaml_array_stable_sort; do "$BIN/sort_ml" $v; done
