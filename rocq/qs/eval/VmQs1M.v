From QS Require Import QsRocq.
From Stdlib Require Import Uint63.
Open Scope uint63_scope.

(* input generation + checksum only *)
Time Eval vm_compute in
  (let f := pow2 21 in summary f (gen f 1000000 seed)).

(* generation + quicksort + checksum *)
Time Eval vm_compute in
  (let f := pow2 21 in summary f (sort f (gen f 1000000 seed))).
