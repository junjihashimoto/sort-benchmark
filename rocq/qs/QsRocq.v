(* Hand-written quicksort (same algorithm in every language) over Rocq's
   primitive persistent arrays (PArray) with primitive 63-bit integers.
   Termination by fuel (a nat that bounds every loop). *)
From Stdlib Require Import Uint63 PArray ZArith.
Open Scope uint63_scope.

Definition arr := array int.

Definition swap (a : arr) (i j : int) : arr :=
  let x := a.[i] in
  let y := a.[j] in
  a.[i <- y].[j <- x].

Fixpoint shift (fuel : nat) (a : arr) (lo j v : int) : arr :=
  match fuel with
  | O => a.[j <- v]
  | S f =>
    if lo <? j then
      if v <? a.[j - 1] then shift f a.[j <- a.[j - 1]] lo (j - 1) v
      else a.[j <- v]
    else a.[j <- v]
  end.

Fixpoint insertion (fuel : nat) (a : arr) (i hi lo : int) : arr :=
  match fuel with
  | O => a
  | S f => if hi <? i then a else insertion f (shift f a lo i a.[i]) (i + 1) hi lo
  end.

Fixpoint scan_up (fuel : nat) (a : arr) (p i : int) : int :=
  match fuel with
  | O => i
  | S f => if a.[i] <? p then scan_up f a p (i + 1) else i
  end.

Fixpoint scan_down (fuel : nat) (a : arr) (p j : int) : int :=
  match fuel with
  | O => j
  | S f => if p <? a.[j] then scan_down f a p (j - 1) else j
  end.

Fixpoint partition (fuel : nat) (a : arr) (p i j : int) : arr * int :=
  match fuel with
  | O => (a, j)
  | S f =>
    let i := scan_up f a p i in
    let j := scan_down f a p j in
    if j <=? i then (a, j)
    else partition f (swap a i j) p (i + 1) (j - 1)
  end.

Fixpoint quicksort (fuel : nat) (a : arr) (lo hi : int) : arr :=
  match fuel with
  | O => a
  | S f =>
    if hi - lo <? 16 then insertion f a (lo + 1) hi lo
    else
      let mid := lo + (hi - lo) / 2 in
      let a := if a.[mid] <? a.[lo] then swap a lo mid else a in
      let a := if a.[hi] <? a.[lo] then swap a lo hi else a in
      let a := if a.[hi] <? a.[mid] then swap a mid hi else a in
      let p := a.[mid] in
      let (a, j) := partition f a p lo hi in
      if j - lo <? hi - j then quicksort f (quicksort f a lo j) (j + 1) hi
      else quicksort f (quicksort f a (j + 1) hi) lo j
  end.

Definition sort (fuel : nat) (a : arr) : arr :=
  if PArray.length a <=? 1 then a else quicksort fuel a 0 (PArray.length a - 1).

(* Spec, stated and not proved: with enough fuel the result is sorted and a
   permutation of the input (here: same length; permutation omitted). *)
Definition sorted (a : arr) : Prop :=
  forall i j, (i <=? j) = true -> (j <? PArray.length a) = true -> (a.[i] <=? a.[j]) = true.
Definition sort_spec : Prop :=
  forall a fuel, (PArray.length a <? 4194303) = true ->
    Z.to_nat (to_Z (PArray.length a)) <= fuel ->
    PArray.length (sort fuel a) = PArray.length a /\ sorted (sort fuel a).

(* Input generation (xorshift32 kept in 32 bits) and checksum, also in Rocq. *)
Definition mask32 := 4294967295.
Definition xorshift32 (x : int) : int :=
  let x := x lxor ((x << 13) land mask32) in
  let x := x lxor (x >> 17) in
  x lxor ((x << 5) land mask32).

Fixpoint gen_loop (fuel : nat) (a : arr) (i n x : int) : arr :=
  match fuel with
  | O => a
  | S f => if i <? n then let x := xorshift32 x in gen_loop f a.[i <- x] (i + 1) n x else a
  end.

Definition gen (fuel : nat) (n seed : int) : arr := gen_loop fuel (PArray.make n 0) 0 n seed.

Fixpoint checksum_loop (fuel : nat) (a : arr) (i n h : int) : int :=
  match fuel with
  | O => h
  | S f => if i <? n then checksum_loop f a (i + 1) n ((h * 31 + a.[i]) land mask32) else h
  end.

(* (checksum, first, last) *)
Definition summary (fuel : nat) (a : arr) : int * int * int :=
  let n := PArray.length a in
  (checksum_loop fuel a 0 n 0, a.[0], a.[n - 1]).

Definition seed := 2463534242.

(* Fuel for in-prover evaluation: 2^k as a unary nat, built with a
   tail-recursive addition so the evaluator never recurses deeply. *)
Fixpoint add_acc (n acc : nat) : nat :=
  match n with O => acc | S n => add_acc n (S acc) end.
Fixpoint pow2 (k : nat) : nat :=
  match k with O => 1%nat | S k => let x := pow2 k in add_acc x x end.
