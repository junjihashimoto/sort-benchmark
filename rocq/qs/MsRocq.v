(* Stdlib's verified list merge sort on primitive ints, for in-prover contrast. *)
From Stdlib Require Import Uint63 PArray Orders Sorting.Mergesort ZArith Lia List.
From QS Require Import QsRocq.
Open Scope uint63_scope.

Module IntOrder <: TotalLeBool.
  Definition t := int.
  Definition leb := Uint63.leb.
  Theorem leb_total : forall x y, leb x y = true \/ leb y x = true.
  Proof.
    intros x y; unfold leb.
    destruct (Z.le_ge_cases (to_Z x) (to_Z y)) as [H|H]; [left|right];
      apply leb_spec; lia.
  Qed.
End IntOrder.
Module IntSort := Sort IntOrder.

Fixpoint to_list_loop (fuel : nat) (a : arr) (i : int) (acc : list int) : list int :=
  match fuel with
  | O => acc
  | S f => if i =? 0 then a.[0] :: acc else to_list_loop f a (i - 1) (a.[i] :: acc)
  end.
Definition to_list (fuel : nat) (a : arr) : list int :=
  to_list_loop fuel a (PArray.length a - 1) nil.

Fixpoint lsum (l : list int) (h : int) : int :=
  match l with nil => h | x :: r => lsum r ((h * 31 + x) land mask32) end.
Definition list_summary (l : list int) : int * int * int :=
  (lsum l 0, hd 0 l, last l 0).
