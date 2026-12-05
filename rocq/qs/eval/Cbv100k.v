From QS Require Import QsRocq.
From Stdlib Require Import Uint63.
Open Scope uint63_scope.

Time Eval vm_compute in
  (let f := pow2 17 in summary f (sort f (gen f 100000 seed))).

Time Eval cbv in
  (let f := pow2 17 in summary f (gen f 100000 seed)).

Time Eval cbv in
  (let f := pow2 17 in summary f (sort f (gen f 100000 seed))).
