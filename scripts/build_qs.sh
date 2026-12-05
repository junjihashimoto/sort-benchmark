#!/usr/bin/env bash
# Main benchmark: build the hand-written quicksort in every language into bin/.
set -euo pipefail
. "$(dirname "$0")/env.sh"
need_rocqpath

echo "== C"
gcc -O2 -o "$BIN/qs_c" "$ROOT/c/qs.c"

echo "== Rust"
rustc -C opt-level=3 -o "$BIN/qs_rs" "$ROOT/rust/qs.rs"

echo "== OCaml (checked / -unsafe)"
cd "$ROOT/ocaml"
ocamlopt -O3 -I +unix unix.cmxa qs.ml -o "$BIN/qs_ml"
rm -f ./*.cm* ./*.o
ocamlopt -O3 -unsafe -I +unix unix.cmxa qs.ml -o "$BIN/qs_ml_unsafe"
rm -f ./*.cm* ./*.o

echo "== Rocq: compile + extract (writes rocq/qs/qsRocq.ml, qsRocq.mli)"
cd "$ROOT/rocq/qs"
rocq compile -R . QS QsRocq.v
rocq compile -R . QS MsRocq.v
rocq compile -R . QS ExtractQs.v

echo "== OCaml for extracted Rocq"
[ -f runtime/parray.ml ] || bash ./copy_runtime.sh
cp runtime/uint63.ml runtime/uint63.mli runtime/parray.ml runtime/parray.mli .
ocamlopt -O3 -I +unix unix.cmxa uint63.mli uint63.ml parray.mli parray.ml qsRocq.mli qsRocq.ml main.ml -o "$BIN/qs_rocq"
rm -f ./*.cmi ./*.cmx ./*.o uint63.ml uint63.mli parray.ml parray.mli

echo "== Lean"
cd "$ROOT/lean"
"$LAKE" build qslean
cp .lake/build/bin/qslean "$BIN/qs_lean"

echo "== Lean IR checks (in-place ops, copies, closed terms in QsMain.c)"
IR=.lake/build/ir/QsMain.c
grep -c "lean_array_fswap\|lean_array_swap" "$IR" || true
grep -c "lean_array_uset\|lean_array_set\b\|lean_array_fset" "$IR" || true
grep -n "lean_obj_once\|lean_copy_expand_array\|lean_mk_array" "$IR" || true

echo "== rocq native compiler config"
rocq c -config | grep -i native || true
