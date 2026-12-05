#!/usr/bin/env bash
# Run each main-benchmark variant once (after build_qs.sh).
. "$(dirname "$0")/env.sh"
"$BIN/qs_c"
"$BIN/qs_rs" checked
"$BIN/qs_rs" unchecked
"$BIN/qs_lean" nat
"$BIN/qs_lean" usize
"$BIN/qs_lean" usize_fast
"$BIN/qs_ml" hand_ocaml
"$BIN/qs_ml_unsafe" hand_ocaml_unsafe
"$BIN/qs_rocq"
