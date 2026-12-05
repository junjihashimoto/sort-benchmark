#!/usr/bin/env bash
# Appendix A (library sorts): build every variant into bin/ and record
# toolchain versions in results/versions.txt.
set -euo pipefail
. "$(dirname "$0")/env.sh"
need_rocqpath

echo "== C"
gcc -O2 -o "$BIN/sort_c" "$ROOT/c/sort.c"

echo "== Rust"
rustc -C opt-level=3 -o "$BIN/sort_rs" "$ROOT/rust/sort.rs"

echo "== Rocq extraction (writes rocq/sortN.ml, rocq/sortN.mli)"
cd "$ROOT/rocq"
rocq compile SortN.v
echo "== OCaml"
ocamlopt -O3 -I +unix unix.cmxa sortN.mli sortN.ml main.ml -o "$BIN/sort_ml" 2>&1
rm -f ./*.cm* ./*.o

echo "== Lean"
cd "$ROOT/lean"
"$LAKE" build sortlean
cp .lake/build/bin/sortlean "$BIN/sort_lean"

echo "== versions"
bash "$ROOT/scripts/versions.sh" | tee "$ROOT/results/versions.txt"
