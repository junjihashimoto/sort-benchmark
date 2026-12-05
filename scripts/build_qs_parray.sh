#!/usr/bin/env bash
# Diagnostic: the hand-written OCaml quicksort over Rocq's kernel Parray module.
set -euo pipefail
. "$(dirname "$0")/env.sh"
[ -f "$ROOT/rocq/qs/runtime/parray.ml" ] || bash "$ROOT/rocq/qs/copy_runtime.sh"
W=$ROOT/ocaml/build_parray
mkdir -p "$W"
cp "$ROOT"/rocq/qs/runtime/*.ml "$ROOT"/rocq/qs/runtime/*.mli "$ROOT/ocaml/qs_parray.ml" "$W/"
cd "$W"
ocamlopt -O3 -I +unix unix.cmxa uint63.mli uint63.ml parray.mli parray.ml qs_parray.ml -o "$BIN/qs_ml_parray"
cd "$ROOT"
rm -rf "$W"
"$BIN/qs_ml_parray"
