(* Verified merge sort from the Rocq standard library, instantiated on N
   and extracted to OCaml with N mapped to native int. *)
From Stdlib Require Import NArith Orders Sorting.Mergesort Sorting.Permutation Sorting.Sorted.
From Stdlib Require Extraction ExtrOcamlBasic ExtrOcamlZInt.

Module NOrder <: TotalLeBool.
  Definition t := N.
  Definition leb := N.leb.
  Theorem leb_total : forall x y, leb x y = true \/ leb y x = true.
  Proof.
    intros x y; unfold leb.
    destruct (N.le_ge_cases x y) as [H|H]; [left|right]; apply N.leb_le; exact H.
  Qed.
End NOrder.

Module NSort := Sort NOrder.

Definition sort_N : list N -> list N := NSort.sort.

(* The guarantees that come with it. *)
Theorem sort_N_sorted : forall l, Sorted (fun x y => N.leb x y = true) (sort_N l).
Proof. exact NSort.Sorted_sort. Qed.
Theorem sort_N_perm : forall l, Permutation l (sort_N l).
Proof. exact NSort.Permuted_sort. Qed.

(* ExtrOcamlZInt maps N to OCaml int and realizes N.compare natively;
   N.leb is realized the same way (otherwise it goes through N.compare). *)
Extract Constant N.leb => "fun (x : int) (y : int) -> x <= y".

Extraction "sortN.ml" sort_N.
