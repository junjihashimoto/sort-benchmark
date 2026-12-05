#!/usr/bin/env bash
# OCaml GC statistics at exit for the Parray programs and the plain OCaml one.
. "$(dirname "$0")/env.sh"
for p in qs_rocq qs_ml_parray qs_ml; do
  echo "== $p"
  OCAMLRUNPARAM=v=0x400 "$BIN/$p" 2>&1 | grep -E "hand_|minor_collections|major_collections|top_heap_words|minor_words|promoted_words|compactions"
done
