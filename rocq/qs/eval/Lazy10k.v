From QS Require Import QsRocq.
From Stdlib Require Import Uint63.
Open Scope uint63_scope.

Time Eval lazy in
  (let f := pow2 14 in summary f (gen f 10000 seed)).

Time Eval lazy in
  (let f := pow2 14 in summary f (sort f (gen f 10000 seed))).
