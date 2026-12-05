From QS Require Import QsRocq MsRocq.
From Stdlib Require Import Uint63.
Open Scope uint63_scope.

(* generation + array->list + checksum only *)
Time Eval vm_compute in
  (let f := pow2 21 in list_summary (to_list f (gen f 1000000 seed))).

(* generation + array->list + Stdlib merge sort + checksum *)
Time Eval vm_compute in
  (let f := pow2 21 in list_summary (IntSort.sort (to_list f (gen f 1000000 seed)))).
