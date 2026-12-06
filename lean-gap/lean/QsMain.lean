-- Hand-written quicksort (same algorithm in every language), 1,000,000 UInt32.
-- Pure functions that thread the array; FBIP makes every write in place.
-- Usage: qslean nat | usize | usize_fast

/-! ## (a) idiomatic: `Nat` indices, `a[i]!`, `set!`, `swapIfInBounds` -/
namespace NatIdx

partial def shift (a : Array UInt32) (lo j : Nat) (v : UInt32) : Array UInt32 :=
  if j > lo && a[j-1]! > v then shift (a.set! j a[j-1]!) lo (j-1) v
  else a.set! j v

partial def insertion (a : Array UInt32) (i hi lo : Nat) : Array UInt32 :=
  if i > hi then a else insertion (shift a lo i a[i]!) (i+1) hi lo

partial def scanUp (a : @& Array UInt32) (p : UInt32) (i : Nat) : Nat :=
  if a[i]! < p then scanUp a p (i+1) else i

partial def scanDown (a : @& Array UInt32) (p : UInt32) (j : Nat) : Nat :=
  if a[j]! > p then scanDown a p (j-1) else j

partial def partition (a : Array UInt32) (p : UInt32) (i j : Nat) : Array UInt32 × Nat :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (a.swapIfInBounds i j) p (i+1) (j-1)

partial def quicksort (a : Array UInt32) (lo hi : Nat) : Array UInt32 :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if a[mid]! < a[lo]! then a.swapIfInBounds lo mid else a
    let a := if a[hi]! < a[lo]! then a.swapIfInBounds lo hi else a
    let a := if a[hi]! < a[mid]! then a.swapIfInBounds mid hi else a
    let p := a[mid]!
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end NatIdx

/-! ## (b) fast path: `USize` indices, `uget` / `uset` -/
namespace USizeIdx

-- `uget`/`uset` need a proof `i < size`; the `if h :` is the bounds check.
@[inline] def get (a : @& Array UInt32) (i : USize) : UInt32 :=
  if h : i.toNat < a.size then a.uget i h else 0
@[inline] def set (a : Array UInt32) (i : USize) (v : UInt32) : Array UInt32 :=
  if h : i.toNat < a.size then a.uset i v h else a
@[inline] def swap (a : Array UInt32) (i j : USize) : Array UInt32 :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

partial def shift (a : Array UInt32) (lo j : USize) (v : UInt32) : Array UInt32 :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

partial def insertion (a : Array UInt32) (i hi lo : USize) : Array UInt32 :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

partial def scanUp (a : @& Array UInt32) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

partial def scanDown (a : @& Array UInt32) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

partial def partition (a : Array UInt32) (p : UInt32) (i j : USize) : Array UInt32 × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

partial def quicksort (a : Array UInt32) (lo hi : USize) : Array UInt32 :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end USizeIdx

/-! ## (c) USize + core's trick: bounds check as a USize compare, proof by `lcProof`
   (the same pattern core uses in `Array.forIn'Unsafe`: an array never has more
   than `USize.size` elements, but that is not provable, so the check
   `i < a.usize` cannot produce the proof `i.toNat < a.size`). -/
namespace USizeFast

@[inline] unsafe def get (a : @& Array UInt32) (i : USize) : UInt32 :=
  if i < a.usize then a.uget i lcProof else 0
@[inline] unsafe def set (a : Array UInt32) (i : USize) (v : UInt32) : Array UInt32 :=
  if i < a.usize then a.uset i v lcProof else a
@[inline] unsafe def swap (a : Array UInt32) (i j : USize) : Array UInt32 :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

unsafe def shift (a : Array UInt32) (lo j : USize) (v : UInt32) : Array UInt32 :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

unsafe def insertion (a : Array UInt32) (i hi lo : USize) : Array UInt32 :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

unsafe def scanUp (a : @& Array UInt32) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

unsafe def scanDown (a : @& Array UInt32) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

unsafe def partition (a : Array UInt32) (p : UInt32) (i j : USize) : Array UInt32 × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

unsafe def quicksort (a : Array UInt32) (lo hi : USize) : Array UInt32 :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

unsafe def sortImpl (a : Array UInt32) : Array UInt32 := quicksort a 0 (a.usize - 1)

end USizeFast

-- The logical definition is the safe (b); the compiled code is (c).
@[implemented_by USizeFast.sortImpl]
def sortFastPure (a : Array UInt32) : Array UInt32 := USizeIdx.quicksort a 0 (a.usize - 1)

/-! ## (d) unboxed elements: a UInt32 array of 4-byte elements, in C
   (`c/u32array.c`: a Lean scalar array like ByteArray / FloatArray).
   Still pure: `set` writes in place when the array is the only reference,
   otherwise copies (checked in C). Out-of-range reads give 0, writes are
   ignored, as in (b). The C functions are trusted: not proved. -/
opaque U32ArrayPointed : NonemptyType
def U32Array : Type := U32ArrayPointed.type
instance : Nonempty U32Array := U32ArrayPointed.property

@[extern "u32a_mk"] opaque U32Array.mk (n : USize) : U32Array
-- `c inline`: the expression goes into the generated C (no call per access);
-- `set` writes in place inline when unshared, otherwise calls u32a_set (copy)
@[extern c inline "lean_sarray_size(#1)"]
opaque U32Array.usize (a : @& U32Array) : USize
@[extern c inline "(#2 < lean_sarray_size(#1) ? ((uint32_t*)lean_sarray_cptr(#1))[#2] : 0)"]
opaque U32Array.get (a : @& U32Array) (i : USize) : UInt32
@[extern c inline "({ extern lean_object* u32a_set(lean_object*, size_t, uint32_t); (lean_is_exclusive(#1) && #2 < lean_sarray_size(#1)) ? (((uint32_t*)lean_sarray_cptr(#1))[#2] = #3, #1) : u32a_set(#1, #2, #3); })"]
opaque U32Array.set (a : U32Array) (i : USize) (v : UInt32) : U32Array

-- For measurement only: no range check and no "only reference?" check
-- (wrong if the array were shared or an index out of range)
@[extern c inline "(((uint32_t*)lean_sarray_cptr(#1))[#2])"]
opaque U32Array.getRaw (a : @& U32Array) (i : USize) : UInt32
@[extern c inline "(((uint32_t*)lean_sarray_cptr(#1))[#2] = #3, #1)"]
opaque U32Array.setRaw (a : U32Array) (i : USize) (v : UInt32) : U32Array
-- unboxed, only the "only reference?" check on writes (no range check)
@[extern c inline "({ extern lean_object* u32a_set(lean_object*, size_t, uint32_t); lean_is_exclusive(#1) ? (((uint32_t*)lean_sarray_cptr(#1))[#2] = #3, #1) : u32a_set(#1, #2, #3); })"]
opaque U32Array.setExcl (a : U32Array) (i : USize) (v : UInt32) : U32Array

/-! ### A logical model of `U32Array`, for the proved variant (f)
   `toArray` gives the elements as a Lean `Array UInt32`. It exists only for
   proofs and is never run. The three axioms below describe the C code: they
   are trusted, like the runtime behind ByteArray. The accessors take a proof
   `i < size` and do no range check. The proof is the last argument, so the
   `#n` positions of the other arguments are the same as without it. -/
noncomputable opaque U32Array.toArray : U32Array → Array UInt32

@[extern c inline "(((uint32_t*)lean_sarray_cptr(#1))[#2])"]
opaque U32Array.uget (a : @& U32Array) (i : USize) (h : i.toNat < a.toArray.size) : UInt32
-- keeps the "only reference?" check (pure semantics); no range check
@[extern c inline "({ extern lean_object* u32a_set(lean_object*, size_t, uint32_t); lean_is_exclusive(#1) ? (((uint32_t*)lean_sarray_cptr(#1))[#2] = #3, #1) : u32a_set(#1, #2, #3); })"]
opaque U32Array.uset (a : U32Array) (i : USize) (v : UInt32) (h : i.toNat < a.toArray.size) :
  U32Array

axiom U32Array.uget_eq (a : U32Array) (i : USize) (h : i.toNat < a.toArray.size) :
  a.uget i h = a.toArray[i.toNat]'h
axiom U32Array.toArray_uset (a : U32Array) (i : USize) (v : UInt32) (h : i.toNat < a.toArray.size) :
  (a.uset i v h).toArray = a.toArray.set i.toNat v h
axiom U32Array.usize_eq (a : U32Array) : a.usize.toNat = a.toArray.size

-- Boxed `Array UInt32` read and written directly (measurement only): no range
-- check, no "only reference?" check, no reference count on the elements
-- (UInt32 boxes are scalars: nothing to free)
@[extern c inline "lean_unbox_uint32(lean_array_cptr(#1)[#2])"]
opaque boxedGetRaw (a : @& Array UInt32) (i : USize) : UInt32
@[extern c inline "(lean_array_cptr(#1)[#2] = lean_box_uint32(#3), #1)"]
opaque boxedSetRaw (a : Array UInt32) (i : USize) (v : UInt32) : Array UInt32

namespace Unboxed

@[inline] def get (a : @& U32Array) (i : USize) : UInt32 := a.get i
@[inline] def set (a : U32Array) (i : USize) (v : UInt32) : U32Array := a.set i v
@[inline] def swap (a : U32Array) (i j : USize) : U32Array :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

partial def shift (a : U32Array) (lo j : USize) (v : UInt32) : U32Array :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

partial def insertion (a : U32Array) (i hi lo : USize) : U32Array :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

partial def scanUp (a : @& U32Array) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

partial def scanDown (a : @& U32Array) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

partial def partition (a : U32Array) (p : UInt32) (i j : USize) : U32Array × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

partial def quicksort (a : U32Array) (lo hi : USize) : U32Array :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end Unboxed

namespace UnboxedRaw

@[inline] def get (a : @& U32Array) (i : USize) : UInt32 := a.getRaw i
@[inline] def set (a : U32Array) (i : USize) (v : UInt32) : U32Array := a.setRaw i v
@[inline] def swap (a : U32Array) (i j : USize) : U32Array :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

partial def shift (a : U32Array) (lo j : USize) (v : UInt32) : U32Array :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

partial def insertion (a : U32Array) (i hi lo : USize) : U32Array :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

partial def scanUp (a : @& U32Array) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

partial def scanDown (a : @& U32Array) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

partial def partition (a : U32Array) (p : UInt32) (i j : USize) : U32Array × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

partial def quicksort (a : U32Array) (lo hi : USize) : U32Array :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end UnboxedRaw

namespace ReadChecked

@[inline] def get (a : @& U32Array) (i : USize) : UInt32 := a.get i
@[inline] def set (a : U32Array) (i : USize) (v : UInt32) : U32Array := a.setRaw i v
@[inline] def swap (a : U32Array) (i j : USize) : U32Array :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

partial def shift (a : U32Array) (lo j : USize) (v : UInt32) : U32Array :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

partial def insertion (a : U32Array) (i hi lo : USize) : U32Array :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

partial def scanUp (a : @& U32Array) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

partial def scanDown (a : @& U32Array) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

partial def partition (a : U32Array) (p : UInt32) (i j : USize) : U32Array × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

partial def quicksort (a : U32Array) (lo hi : USize) : U32Array :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end ReadChecked

namespace WriteChecked

@[inline] def get (a : @& U32Array) (i : USize) : UInt32 := a.getRaw i
@[inline] def set (a : U32Array) (i : USize) (v : UInt32) : U32Array := a.set i v
@[inline] def swap (a : U32Array) (i j : USize) : U32Array :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

partial def shift (a : U32Array) (lo j : USize) (v : UInt32) : U32Array :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

partial def insertion (a : U32Array) (i hi lo : USize) : U32Array :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

partial def scanUp (a : @& U32Array) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

partial def scanDown (a : @& U32Array) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

partial def partition (a : U32Array) (p : UInt32) (i j : USize) : U32Array × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

partial def quicksort (a : U32Array) (lo hi : USize) : U32Array :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end WriteChecked

namespace BoxedRaw

@[inline] def get (a : @& Array UInt32) (i : USize) : UInt32 := boxedGetRaw a i
@[inline] def set (a : Array UInt32) (i : USize) (v : UInt32) : Array UInt32 := boxedSetRaw a i v
@[inline] def swap (a : Array UInt32) (i j : USize) : Array UInt32 :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

partial def shift (a : Array UInt32) (lo j : USize) (v : UInt32) : Array UInt32 :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

partial def insertion (a : Array UInt32) (i hi lo : USize) : Array UInt32 :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

partial def scanUp (a : @& Array UInt32) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

partial def scanDown (a : @& Array UInt32) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

partial def partition (a : Array UInt32) (p : UInt32) (i j : USize) : Array UInt32 × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

partial def quicksort (a : Array UInt32) (lo hi : USize) : Array UInt32 :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end BoxedRaw

namespace UnboxedExcl

@[inline] def get (a : @& U32Array) (i : USize) : UInt32 := a.getRaw i
@[inline] def set (a : U32Array) (i : USize) (v : UInt32) : U32Array := a.setExcl i v
@[inline] def swap (a : U32Array) (i j : USize) : U32Array :=
  let x := get a i
  let y := get a j
  set (set a i y) j x

partial def shift (a : U32Array) (lo j : USize) (v : UInt32) : U32Array :=
  if j > lo && get a (j-1) > v then shift (set a j (get a (j-1))) lo (j-1) v
  else set a j v

partial def insertion (a : U32Array) (i hi lo : USize) : U32Array :=
  if i > hi then a else insertion (shift a lo i (get a i)) (i+1) hi lo

partial def scanUp (a : @& U32Array) (p : UInt32) (i : USize) : USize :=
  if get a i < p then scanUp a p (i+1) else i

partial def scanDown (a : @& U32Array) (p : UInt32) (j : USize) : USize :=
  if get a j > p then scanDown a p (j-1) else j

partial def partition (a : U32Array) (p : UInt32) (i j : USize) : U32Array × USize :=
  let i := scanUp a p i
  let j := scanDown a p j
  if i ≥ j then (a, j)
  else partition (swap a i j) p (i+1) (j-1)

partial def quicksort (a : U32Array) (lo hi : USize) : U32Array :=
  if hi - lo < 16 then insertion a (lo+1) hi lo
  else
    let mid := lo + (hi - lo) / 2
    let a := if get a mid < get a lo then swap a lo mid else a
    let a := if get a hi < get a lo then swap a lo hi else a
    let a := if get a hi < get a mid then swap a mid hi else a
    let p := get a mid
    let (a, j) := partition a p lo hi
    if j - lo < hi - j then quicksort (quicksort a lo j) (j+1) hi
    else quicksort (quicksort a (j+1) hi) lo j

end UnboxedExcl



/-! ## (e) proof-carrying: `USize` indices, `uget` / `uset` with kernel-checked proofs
   Same algorithm and the same reads/writes as (b), but every access carries a
   proof `i.toNat < a.size` instead of an `if h :` test. The one runtime check
   is at the entry (`sort`): `a.size` fits in `USize`, so `i + 1` never wraps.
   The loops return subtypes carrying their result specs. `partial` would need
   those types to be inhabited, so the loops prove termination instead
   (`termination_by`; the compiled code is the same loop). Only `quicksort`
   stays `partial`, as in (b): its result `{b // b.size = a.size}` is
   inhabited by the input. -/
namespace Proved

/-! ### USize arithmetic facts -/

theorem toNat_succ (i : USize) (h : i.toNat + 1 < USize.size) : (i + 1).toNat = i.toNat + 1 := by
  rw [USize.toNat_add, USize.toNat_one]; exact Nat.mod_eq_of_lt h

theorem toNat_pred (j : USize) (h : 0 < j.toNat) : (j - 1).toNat = j.toNat - 1 := by
  rw [USize.toNat_sub_of_le _ _ (USize.le_iff_toNat_le.mpr (by rw [USize.toNat_one]; omega)),
    USize.toNat_one]

-- small literals (< 2^32) are their own `toNat`
theorem toNat_lit (n : Nat) (hn : n < 2 ^ 32) : (OfNat.ofNat n : USize).toNat = n := by
  rw [USize.toNat_ofNat]
  apply Nat.mod_eq_of_lt
  have : 2 ^ 32 ≤ 2 ^ System.Platform.numBits :=
    Nat.pow_le_pow_right (by omega) (by cases System.Platform.numBits_eq <;> omega)
  omega

theorem toNat_16 : (16 : USize).toNat = 16 := toNat_lit 16 (by omega)

/-! ### swap: two `uget`s and two `uset`s, as in (b) -/

@[inline] def swap (a : Array UInt32) (i j : USize) (hi : i.toNat < a.size) (hj : j.toNat < a.size) :
    Array UInt32 :=
  let x := a.uget i hi
  let y := a.uget j hj
  (a.uset i y hi).uset j x (by rw [Array.size_uset]; exact hj)

@[simp] theorem size_swap (a : Array UInt32) (i j : USize) hi hj : (swap a i j hi hj).size = a.size := by
  simp [swap]

theorem swap_at_i (a : Array UInt32) (i j : USize) hi hj (h : i.toNat < (swap a i j hi hj).size) :
    (swap a i j hi hj)[i.toNat] = a[j.toNat] := by
  simp only [swap, Array.uset, Array.uget, Array.getElem_set]
  split <;> simp_all

theorem swap_at_j (a : Array UInt32) (i j : USize) hi hj (h : j.toNat < (swap a i j hi hj).size) :
    (swap a i j hi hj)[j.toNat] = a[i.toNat] := by
  simp [swap, Array.uset, Array.uget]

/-! ### insertion sort -/

-- `j < size`; the read `a[j-1]` happens only when `j > lo ≥ 0`, so `j - 1` does not wrap
def shift (a : Array UInt32) (lo j : USize) (v : UInt32) (hj : j.toNat < a.size) :
    {b : Array UInt32 // b.size = a.size} :=
  if hlo : j > lo then
    have hj1 : (j - 1).toNat < a.size := by
      simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hlo; rw [toNat_pred _ (by omega)]; omega
    if a.uget (j - 1) hj1 > v then
      let ⟨b, hb⟩ := shift (a.uset j (a.uget (j - 1) hj1) hj) lo (j - 1) v
        (by rw [Array.size_uset]; exact hj1)
      ⟨b, by rw [hb, Array.size_uset]⟩
    else ⟨a.uset j v hj, Array.size_uset _⟩
  else ⟨a.uset j v hj, Array.size_uset _⟩
termination_by j.toNat
decreasing_by simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hlo; rw [toNat_pred _ (by omega)]; omega

-- only `hi < size` is needed: the loop test `i ≤ hi` bounds `i`
def insertion (a : Array UInt32) (i hi lo : USize) (hs : a.size < USize.size)
    (hhi : hi.toNat < a.size) : {b : Array UInt32 // b.size = a.size} :=
  if hgt : i > hi then ⟨a, rfl⟩
  else
    have hi' : i.toNat < a.size := by
      simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hgt; omega
    let ⟨b, hb⟩ := shift a lo i (a.uget i hi') hi'
    let ⟨c, hc⟩ := insertion b (i + 1) hi lo (hb ▸ hs) (hb ▸ hhi)
    ⟨c, hc.trans hb⟩
termination_by hi.toNat + 1 - i.toNat
decreasing_by simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hgt; rw [toNat_succ _ (by omega)]; omega

/-! ### Hoare partition -/

-- invariant: some `k ≥ i` holds an element `≥ p` (the sentinel), so `a[i]` is in range;
-- result: the first such index from `i`
def scanUp (a : @& Array UInt32) (p : UInt32) (i : USize) (hs : a.size < USize.size)
    (h : ∃ k, i.toNat ≤ k ∧ ∃ hk : k < a.size, ¬ a[k] < p) :
    {r : USize // i.toNat ≤ r.toNat ∧ ∃ hr : r.toNat < a.size, ¬ a[r.toNat] < p ∧
      ∀ k, i.toNat ≤ k → (hk : k < a.size) → ¬ a[k] < p → r.toNat ≤ k} :=
  have hi : i.toNat < a.size := by obtain ⟨k, h1, h2, _⟩ := h; omega
  if hlt : a.uget i hi < p then
    -- `a[i] < p`, so the witness is not `i`: it is `≥ i + 1`
    have h' : ∃ k, (i + 1).toNat ≤ k ∧ ∃ hk : k < a.size, ¬ a[k] < p := by
      obtain ⟨k, h1, h2, h3⟩ := h
      have hne : i.toNat ≠ k := fun he => by subst he; exact h3 hlt
      exact ⟨k, by rw [toNat_succ _ (by omega)]; omega, h2, h3⟩
    let ⟨r, hr⟩ := scanUp a p (i + 1) hs h'
    ⟨r, by
      obtain ⟨h1, h2, h3, h4⟩ := hr
      have hsucc := toNat_succ i (by omega)
      refine ⟨by omega, h2, h3, fun k hk1 hk2 hk3 => ?_⟩
      have hne : i.toNat ≠ k := fun he => by subst he; exact hk3 hlt
      exact h4 k (by omega) hk2 hk3⟩
  else ⟨i, Nat.le_refl _, hi, hlt, fun _ hk _ _ => hk⟩
termination_by a.size - i.toNat
decreasing_by
  obtain ⟨k, h1, h2, _⟩ := h'
  rw [toNat_succ _ (by omega)] at h1 ⊢; omega

-- symmetric: some `k ≤ j` holds an element `≤ p`, so `j > k ≥ 0` when we step down
def scanDown (a : @& Array UInt32) (p : UInt32) (j : USize) (hj : j.toNat < a.size)
    (h : ∃ k, k ≤ j.toNat ∧ ∃ hk : k < a.size, ¬ a[k] > p) :
    {r : USize // r.toNat ≤ j.toNat ∧ ∃ hr : r.toNat < a.size, ¬ a[r.toNat] > p ∧
      ∀ k, k ≤ j.toNat → (hk : k < a.size) → ¬ a[k] > p → k ≤ r.toNat} :=
  if hgt : a.uget j hj > p then
    have hk : ∃ k, k < j.toNat ∧ ∃ hk : k < a.size, ¬ a[k] > p := by
      obtain ⟨k, h1, h2, h3⟩ := h
      have hne : k ≠ j.toNat := fun he => by subst he; exact h3 hgt
      exact ⟨k, by omega, h2, h3⟩
    have hpos : 0 < j.toNat := by obtain ⟨k, h1, _⟩ := hk; omega
    have hpred := toNat_pred j hpos
    let ⟨r, hr⟩ := scanDown a p (j - 1) (by omega)
      (by obtain ⟨k, h1, h2, h3⟩ := hk; exact ⟨k, by omega, h2, h3⟩)
    ⟨r, by
      obtain ⟨h1, h2, h3, h4⟩ := hr
      refine ⟨by omega, h2, h3, fun k hk1 hk2 hk3 => ?_⟩
      have hne : k ≠ j.toNat := fun he => by subst he; exact hk3 hgt
      exact h4 k (by omega) hk2 hk3⟩
  else ⟨j, Nat.le_refl _, hj, hgt, fun _ hk _ _ => hk⟩
termination_by j.toNat
decreasing_by omega

-- result `(b, r)`: `b` has the same size, `r ≤ j`, and the two disjunctions give
-- `lo ≤ r < hi` at the top call (`i = lo`, `j = hi`, pivot at `mid`)
def partition (a : Array UInt32) (p : UInt32) (i j : USize) (hs : a.size < USize.size)
    (hj : j.toNat < a.size)
    (hup : ∃ k, i.toNat ≤ k ∧ ∃ hk : k < a.size, ¬ a[k] < p)
    (hdn : ∃ k, k ≤ j.toNat ∧ ∃ hk : k < a.size, ¬ a[k] > p) :
    {r : Array UInt32 × USize // r.1.size = a.size ∧ r.2.toNat ≤ j.toNat ∧
      (i.toNat ≤ r.2.toNat ∨
        ∀ k, k ≤ j.toNat → (hk : k < a.size) → ¬ a[k] > p → k ≤ r.2.toNat) ∧
      (r.2.toNat < j.toNat ∨
        ∀ k, i.toNat ≤ k → (hk : k < a.size) → ¬ a[k] < p → r.2.toNat ≤ k)} :=
  let ⟨i', hi'⟩ := scanUp a p i hs hup
  let ⟨j', hj'⟩ := scanDown a p j hj hdn
  have hi'b : i'.toNat < a.size := hi'.2.1
  have hj'b : j'.toNat < a.size := hj'.2.1
  if hge : i' ≥ j' then
    ⟨(a, j'), rfl, hj'.1, Or.inr hj'.2.2.2, Or.inr fun k hk1 hk2 hk3 => by
      have := hi'.2.2.2 k hk1 hk2 hk3
      show j'.toNat ≤ k
      simp only [ge_iff_le, USize.le_iff_toNat_le] at hge; omega⟩
  else
    have hlt : i'.toNat < j'.toNat := by simp only [ge_iff_le, USize.le_iff_toNat_le] at hge; omega
    have hsucc := toNat_succ i' (by omega)
    have hpred := toNat_pred j' (by omega)
    let b := swap a i' j' hi'b hj'b
    have hb : b.size = a.size := size_swap ..
    -- after the swap `b[i'] ≤ p` and `b[j'] ≥ p`:
    -- `j'` is the sentinel for scanUp from `i'+1`, `i'` for scanDown from `j'-1`
    have hbi : ¬ b[i'.toNat]'(by omega) > p := by
      rw [swap_at_i]; exact hj'.2.2.1
    have hbj : ¬ b[j'.toNat]'(by omega) < p := by
      rw [swap_at_j]; exact hi'.2.2.1
    let ⟨r, hr⟩ := partition b p (i' + 1) (j' - 1) (by omega) (by omega)
      ⟨j'.toNat, by omega, by omega, hbj⟩ ⟨i'.toNat, by omega, by omega, hbi⟩
    ⟨r, by
      obtain ⟨h1, h2, h3, _⟩ := hr
      refine ⟨h1.trans hb, by omega, Or.inl ?_, Or.inl (by omega)⟩
      have := hi'.1
      cases h3 with
      | inl h => omega
      | inr h => have := h i'.toNat (by omega) (by omega) hbi; omega⟩
termination_by j.toNat + 1 - i.toNat
decreasing_by have := hi'.1; have := hj'.1; omega

/-! ### quicksort -/

-- for `partial def quicksort`: the input array itself inhabits the result type
instance (a : Array UInt32) : Nonempty {b : Array UInt32 // b.size = a.size} := ⟨⟨a, rfl⟩⟩

partial def quicksort (a : Array UInt32) (lo hi : USize) (hs : a.size < USize.size)
    (hlh : lo.toNat ≤ hi.toNat) (hhi : hi.toNat < a.size) : {b : Array UInt32 // b.size = a.size} :=
  have hsub : (hi - lo).toNat = hi.toNat - lo.toNat :=
    USize.toNat_sub_of_le _ _ (USize.le_iff_toNat_le.mpr hlh)
  if h16 : hi - lo < 16 then insertion a (lo + 1) hi lo hs hhi
  else
    have h16' : 16 ≤ hi.toNat - lo.toNat := by
      rw [USize.lt_iff_toNat_lt, toNat_16, hsub] at h16; omega
    let mid := lo + (hi - lo) / 2
    -- `lo ≤ mid < hi`, so all three median-of-three accesses are in range
    have hmid : lo.toNat ≤ mid.toNat ∧ mid.toNat < hi.toNat := by
      have : mid.toNat = lo.toNat + (hi.toNat - lo.toNat) / 2 := by
        simp only [mid]
        rw [USize.toNat_add, USize.toNat_div, hsub]
        rw [toNat_lit 2 (by omega)]; exact Nat.mod_eq_of_lt (show _ < USize.size by have := USize.toNat_lt_size hi; omega)
      omega
    let ⟨a1, h1⟩ : {b : Array UInt32 // b.size = a.size} :=
      if a.uget mid (by omega) < a.uget lo (by omega) then
        ⟨swap a lo mid (by omega) (by omega), size_swap ..⟩ else ⟨a, rfl⟩
    let ⟨a2, h2⟩ : {b : Array UInt32 // b.size = a.size} :=
      if a1.uget hi (by omega) < a1.uget lo (by omega) then
        ⟨swap a1 lo hi (by omega) (by omega), by rw [size_swap, h1]⟩ else ⟨a1, h1⟩
    let ⟨a3, h3⟩ : {b : Array UInt32 // b.size = a.size} :=
      if a2.uget hi (by omega) < a2.uget mid (by omega) then
        ⟨swap a2 mid hi (by omega) (by omega), by rw [size_swap, h2]⟩ else ⟨a2, h2⟩
    let p := a3.uget mid (by omega)
    -- the pivot sits at `mid`: it is the initial sentinel for both scans
    have hp1 : ¬ a3[mid.toNat]'(by omega) < p := UInt32.lt_irrefl _
    let ⟨(a4, j), hr⟩ := partition a3 p lo hi (by omega) (by omega)
      ⟨mid.toNat, hmid.1, by omega, hp1⟩ ⟨mid.toNat, by omega, by omega, hp1⟩
    -- `lo ≤ j < hi`: both halves are non-empty-or-smaller and keep `lo ≤ hi`
    have hj : lo.toNat ≤ j.toNat ∧ j.toNat < hi.toNat := by
      obtain ⟨_, _, h3, h4⟩ := hr
      dsimp only at h3 h4
      constructor
      · cases h3 with
        | inl h => exact h
        | inr h => have := h mid.toNat (by omega) (by omega) hp1; omega
      · cases h4 with
        | inl h => exact h
        | inr h => have := h mid.toNat hmid.1 (by omega) hp1; omega
    have h4 : a4.size = a.size := hr.1.trans h3
    have hj1 := toNat_succ j (by omega)
    if j - lo < hi - j then
      let ⟨b, hb⟩ := quicksort a4 lo j (by omega) hj.1 (by omega)
      let ⟨c, hc⟩ := quicksort b (j + 1) hi (by omega) (by omega) (by omega)
      ⟨c, by rw [hc, hb, h4]⟩
    else
      let ⟨b, hb⟩ := quicksort a4 (j + 1) hi (by omega) (by omega) (by omega)
      let ⟨c, hc⟩ := quicksort b lo j (by omega) hj.1 (by omega)
      ⟨c, by rw [hc, hb, h4]⟩

-- the one runtime check, once per sort: the size fits in `USize` (and is non-zero)
def sort (a : Array UInt32) : Array UInt32 :=
  if h : a.usize.toNat = a.size ∧ 0 < a.size then
    have hs : a.size < USize.size := h.1 ▸ USize.toNat_lt_size _
    have hhi : (a.usize - 1).toNat = a.size - 1 := by rw [toNat_pred _ (by omega), h.1]
    (quicksort a 0 (a.usize - 1) hs (by rw [USize.toNat_zero]; omega) (by omega)).1
  else a

end Proved

/-! ## (f) proved + unboxed: (e)'s algorithm and proofs on `U32Array`
   The invariants are stated on the model `a.toArray`. The axioms
   `U32Array.uget_eq` / `toArray_uset` / `usize_eq` are used as rewrite
   rules, so (e)'s proofs carry over. The one runtime check is again at the
   entry (`sort`): `0 < a.usize`. -/
namespace ProvedUnboxed

open Proved (toNat_succ toNat_pred toNat_lit toNat_16)

@[simp] theorem size_uset (a : U32Array) (i : USize) (v : UInt32) h :
    (a.uset i v h).toArray.size = a.toArray.size := by
  rw [U32Array.toArray_uset, Array.size_set]

/-! ### swap: two `uget`s and two `uset`s, as in (d) -/

@[inline] def swap (a : U32Array) (i j : USize) (hi : i.toNat < a.toArray.size)
    (hj : j.toNat < a.toArray.size) : U32Array :=
  let x := a.uget i hi
  let y := a.uget j hj
  (a.uset i y hi).uset j x (by rw [size_uset]; exact hj)

@[simp] theorem size_swap (a : U32Array) (i j : USize) hi hj :
    (swap a i j hi hj).toArray.size = a.toArray.size := by
  simp [swap]

theorem swap_at_i (a : U32Array) (i j : USize) hi hj
    (h : i.toNat < (swap a i j hi hj).toArray.size) :
    (swap a i j hi hj).toArray[i.toNat] = a.toArray[j.toNat] := by
  simp only [swap, U32Array.toArray_uset, U32Array.uget_eq, Array.getElem_set]
  split <;> simp_all

theorem swap_at_j (a : U32Array) (i j : USize) hi hj
    (h : j.toNat < (swap a i j hi hj).toArray.size) :
    (swap a i j hi hj).toArray[j.toNat] = a.toArray[i.toNat] := by
  simp [swap, U32Array.toArray_uset, U32Array.uget_eq]

/-! ### insertion sort -/

def shift (a : U32Array) (lo j : USize) (v : UInt32) (hj : j.toNat < a.toArray.size) :
    {b : U32Array // b.toArray.size = a.toArray.size} :=
  if hlo : j > lo then
    have hj1 : (j - 1).toNat < a.toArray.size := by
      simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hlo; rw [toNat_pred _ (by omega)]; omega
    if a.uget (j - 1) hj1 > v then
      let ⟨b, hb⟩ := shift (a.uset j (a.uget (j - 1) hj1) hj) lo (j - 1) v
        (by rw [size_uset]; exact hj1)
      ⟨b, by rw [hb, size_uset]⟩
    else ⟨a.uset j v hj, size_uset ..⟩
  else ⟨a.uset j v hj, size_uset ..⟩
termination_by j.toNat
decreasing_by simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hlo; rw [toNat_pred _ (by omega)]; omega

def insertion (a : U32Array) (i hi lo : USize) (hs : a.toArray.size < USize.size)
    (hhi : hi.toNat < a.toArray.size) : {b : U32Array // b.toArray.size = a.toArray.size} :=
  if hgt : i > hi then ⟨a, rfl⟩
  else
    have hi' : i.toNat < a.toArray.size := by
      simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hgt; omega
    let ⟨b, hb⟩ := shift a lo i (a.uget i hi') hi'
    let ⟨c, hc⟩ := insertion b (i + 1) hi lo (hb ▸ hs) (hb ▸ hhi)
    ⟨c, hc.trans hb⟩
termination_by hi.toNat + 1 - i.toNat
decreasing_by simp only [gt_iff_lt, USize.lt_iff_toNat_lt] at hgt; rw [toNat_succ _ (by omega)]; omega

/-! ### Hoare partition (same invariants as (e), on `a.toArray`) -/

def scanUp (a : @& U32Array) (p : UInt32) (i : USize) (hs : a.toArray.size < USize.size)
    (h : ∃ k, i.toNat ≤ k ∧ ∃ hk : k < a.toArray.size, ¬ a.toArray[k] < p) :
    {r : USize // i.toNat ≤ r.toNat ∧ ∃ hr : r.toNat < a.toArray.size, ¬ a.toArray[r.toNat] < p ∧
      ∀ k, i.toNat ≤ k → (hk : k < a.toArray.size) → ¬ a.toArray[k] < p → r.toNat ≤ k} :=
  have hi : i.toNat < a.toArray.size := by obtain ⟨k, h1, h2, _⟩ := h; omega
  if hlt : a.uget i hi < p then
    have hlt' : a.toArray[i.toNat] < p := by rw [← U32Array.uget_eq]; exact hlt
    have h' : ∃ k, (i + 1).toNat ≤ k ∧ ∃ hk : k < a.toArray.size, ¬ a.toArray[k] < p := by
      obtain ⟨k, h1, h2, h3⟩ := h
      have hne : i.toNat ≠ k := fun he => by subst he; exact h3 hlt'
      exact ⟨k, by rw [toNat_succ _ (by omega)]; omega, h2, h3⟩
    let ⟨r, hr⟩ := scanUp a p (i + 1) hs h'
    ⟨r, by
      obtain ⟨h1, h2, h3, h4⟩ := hr
      have hsucc := toNat_succ i (by omega)
      refine ⟨by omega, h2, h3, fun k hk1 hk2 hk3 => ?_⟩
      have hne : i.toNat ≠ k := fun he => by subst he; exact hk3 hlt'
      exact h4 k (by omega) hk2 hk3⟩
  else ⟨i, Nat.le_refl _, hi, by rw [← U32Array.uget_eq]; exact hlt, fun _ hk _ _ => hk⟩
termination_by a.toArray.size - i.toNat
decreasing_by
  obtain ⟨k, h1, h2, _⟩ := h'
  rw [toNat_succ _ (by omega)] at h1 ⊢; omega

def scanDown (a : @& U32Array) (p : UInt32) (j : USize) (hj : j.toNat < a.toArray.size)
    (h : ∃ k, k ≤ j.toNat ∧ ∃ hk : k < a.toArray.size, ¬ a.toArray[k] > p) :
    {r : USize // r.toNat ≤ j.toNat ∧ ∃ hr : r.toNat < a.toArray.size, ¬ a.toArray[r.toNat] > p ∧
      ∀ k, k ≤ j.toNat → (hk : k < a.toArray.size) → ¬ a.toArray[k] > p → k ≤ r.toNat} :=
  if hgt : a.uget j hj > p then
    have hgt' : a.toArray[j.toNat] > p := by rw [← U32Array.uget_eq]; exact hgt
    have hk : ∃ k, k < j.toNat ∧ ∃ hk : k < a.toArray.size, ¬ a.toArray[k] > p := by
      obtain ⟨k, h1, h2, h3⟩ := h
      have hne : k ≠ j.toNat := fun he => by subst he; exact h3 hgt'
      exact ⟨k, by omega, h2, h3⟩
    have hpos : 0 < j.toNat := by obtain ⟨k, h1, _⟩ := hk; omega
    have hpred := toNat_pred j hpos
    let ⟨r, hr⟩ := scanDown a p (j - 1) (by omega)
      (by obtain ⟨k, h1, h2, h3⟩ := hk; exact ⟨k, by omega, h2, h3⟩)
    ⟨r, by
      obtain ⟨h1, h2, h3, h4⟩ := hr
      refine ⟨by omega, h2, h3, fun k hk1 hk2 hk3 => ?_⟩
      have hne : k ≠ j.toNat := fun he => by subst he; exact hk3 hgt'
      exact h4 k (by omega) hk2 hk3⟩
  else ⟨j, Nat.le_refl _, hj, by rw [← U32Array.uget_eq]; exact hgt, fun _ hk _ _ => hk⟩
termination_by j.toNat
decreasing_by omega

def partition (a : U32Array) (p : UInt32) (i j : USize) (hs : a.toArray.size < USize.size)
    (hj : j.toNat < a.toArray.size)
    (hup : ∃ k, i.toNat ≤ k ∧ ∃ hk : k < a.toArray.size, ¬ a.toArray[k] < p)
    (hdn : ∃ k, k ≤ j.toNat ∧ ∃ hk : k < a.toArray.size, ¬ a.toArray[k] > p) :
    {r : U32Array × USize // r.1.toArray.size = a.toArray.size ∧ r.2.toNat ≤ j.toNat ∧
      (i.toNat ≤ r.2.toNat ∨
        ∀ k, k ≤ j.toNat → (hk : k < a.toArray.size) → ¬ a.toArray[k] > p → k ≤ r.2.toNat) ∧
      (r.2.toNat < j.toNat ∨
        ∀ k, i.toNat ≤ k → (hk : k < a.toArray.size) → ¬ a.toArray[k] < p → r.2.toNat ≤ k)} :=
  let ⟨i', hi'⟩ := scanUp a p i hs hup
  let ⟨j', hj'⟩ := scanDown a p j hj hdn
  have hi'b : i'.toNat < a.toArray.size := hi'.2.1
  have hj'b : j'.toNat < a.toArray.size := hj'.2.1
  if hge : i' ≥ j' then
    ⟨(a, j'), rfl, hj'.1, Or.inr hj'.2.2.2, Or.inr fun k hk1 hk2 hk3 => by
      have := hi'.2.2.2 k hk1 hk2 hk3
      show j'.toNat ≤ k
      simp only [ge_iff_le, USize.le_iff_toNat_le] at hge; omega⟩
  else
    have hlt : i'.toNat < j'.toNat := by simp only [ge_iff_le, USize.le_iff_toNat_le] at hge; omega
    have hsucc := toNat_succ i' (by omega)
    have hpred := toNat_pred j' (by omega)
    let b := swap a i' j' hi'b hj'b
    have hb : b.toArray.size = a.toArray.size := size_swap ..
    -- after the swap `b[i'] ≤ p` and `b[j'] ≥ p`
    have hbi : ¬ b.toArray[i'.toNat]'(by omega) > p := by
      rw [swap_at_i]; exact hj'.2.2.1
    have hbj : ¬ b.toArray[j'.toNat]'(by omega) < p := by
      rw [swap_at_j]; exact hi'.2.2.1
    let ⟨r, hr⟩ := partition b p (i' + 1) (j' - 1) (by omega) (by omega)
      ⟨j'.toNat, by omega, by omega, hbj⟩ ⟨i'.toNat, by omega, by omega, hbi⟩
    ⟨r, by
      obtain ⟨h1, h2, h3, _⟩ := hr
      refine ⟨h1.trans hb, by omega, Or.inl ?_, Or.inl (by omega)⟩
      have := hi'.1
      cases h3 with
      | inl h => omega
      | inr h => have := h i'.toNat (by omega) (by omega) hbi; omega⟩
termination_by j.toNat + 1 - i.toNat
decreasing_by have := hi'.1; have := hj'.1; omega

/-! ### quicksort -/

instance (a : U32Array) : Nonempty {b : U32Array // b.toArray.size = a.toArray.size} :=
  ⟨⟨a, rfl⟩⟩

partial def quicksort (a : U32Array) (lo hi : USize) (hs : a.toArray.size < USize.size)
    (hlh : lo.toNat ≤ hi.toNat) (hhi : hi.toNat < a.toArray.size) :
    {b : U32Array // b.toArray.size = a.toArray.size} :=
  have hsub : (hi - lo).toNat = hi.toNat - lo.toNat :=
    USize.toNat_sub_of_le _ _ (USize.le_iff_toNat_le.mpr hlh)
  if h16 : hi - lo < 16 then insertion a (lo + 1) hi lo hs hhi
  else
    have h16' : 16 ≤ hi.toNat - lo.toNat := by
      rw [USize.lt_iff_toNat_lt, toNat_16, hsub] at h16; omega
    let mid := lo + (hi - lo) / 2
    have hmid : lo.toNat ≤ mid.toNat ∧ mid.toNat < hi.toNat := by
      have : mid.toNat = lo.toNat + (hi.toNat - lo.toNat) / 2 := by
        simp only [mid]
        rw [USize.toNat_add, USize.toNat_div, hsub, toNat_lit 2 (by omega)]
        exact Nat.mod_eq_of_lt (show _ < USize.size by have := USize.toNat_lt_size hi; omega)
      omega
    let ⟨a1, h1⟩ : {b : U32Array // b.toArray.size = a.toArray.size} :=
      if a.uget mid (by omega) < a.uget lo (by omega) then
        ⟨swap a lo mid (by omega) (by omega), size_swap ..⟩ else ⟨a, rfl⟩
    let ⟨a2, h2⟩ : {b : U32Array // b.toArray.size = a.toArray.size} :=
      if a1.uget hi (by omega) < a1.uget lo (by omega) then
        ⟨swap a1 lo hi (by omega) (by omega), by rw [size_swap, h1]⟩ else ⟨a1, h1⟩
    let ⟨a3, h3⟩ : {b : U32Array // b.toArray.size = a.toArray.size} :=
      if a2.uget hi (by omega) < a2.uget mid (by omega) then
        ⟨swap a2 mid hi (by omega) (by omega), by rw [size_swap, h2]⟩ else ⟨a2, h2⟩
    let p := a3.uget mid (by omega)
    -- the pivot sits at `mid`: it is the initial sentinel for both scans
    have hp1 : ¬ a3.toArray[mid.toNat]'(by omega) < p := by
      simp only [p, U32Array.uget_eq]; exact UInt32.lt_irrefl _
    have hp2 : ¬ a3.toArray[mid.toNat]'(by omega) > p := by
      simp only [p, U32Array.uget_eq]; exact UInt32.lt_irrefl _
    let ⟨(a4, j), hr⟩ := partition a3 p lo hi (by omega) (by omega)
      ⟨mid.toNat, hmid.1, by omega, hp1⟩ ⟨mid.toNat, by omega, by omega, hp2⟩
    have hj : lo.toNat ≤ j.toNat ∧ j.toNat < hi.toNat := by
      obtain ⟨_, _, h3, h4⟩ := hr
      dsimp only at h3 h4
      constructor
      · cases h3 with
        | inl h => exact h
        | inr h => have := h mid.toNat (by omega) (by omega) hp2; omega
      · cases h4 with
        | inl h => exact h
        | inr h => have := h mid.toNat hmid.1 (by omega) hp1; omega
    have h4 : a4.toArray.size = a.toArray.size := hr.1.trans h3
    have hj1 := toNat_succ j (by omega)
    if j - lo < hi - j then
      let ⟨b, hb⟩ := quicksort a4 lo j (by omega) hj.1 (by omega)
      let ⟨c, hc⟩ := quicksort b (j + 1) hi (by omega) (by omega) (by omega)
      ⟨c, by rw [hc, hb, h4]⟩
    else
      let ⟨b, hb⟩ := quicksort a4 (j + 1) hi (by omega) (by omega) (by omega)
      let ⟨c, hc⟩ := quicksort b lo j (by omega) hj.1 (by omega)
      ⟨c, by rw [hc, hb, h4]⟩

-- the one runtime check, once per sort: the array is non-empty
-- (`usize_eq` gives `size < USize.size`, so no size check is needed)
def sort (a : U32Array) : U32Array :=
  if h : 0 < a.usize then
    have hu := U32Array.usize_eq a
    have hs : a.toArray.size < USize.size := hu ▸ USize.toNat_lt_size _
    have h0 : 0 < a.usize.toNat := by
      rw [USize.lt_iff_toNat_lt, USize.toNat_zero] at h; exact h
    have hhi : (a.usize - 1).toNat = a.toArray.size - 1 := by rw [toNat_pred _ h0, hu]
    (quicksort a 0 (a.usize - 1) hs (by rw [USize.toNat_zero]; omega) (by omega)).1
  else a

end ProvedUnboxed

def N : Nat := 1000000
def seed : UInt32 := 2463534242

@[inline] def xorshift32 (x : UInt32) : UInt32 :=
  let x := x ^^^ (x <<< 13)
  let x := x ^^^ (x >>> 17)
  x ^^^ (x <<< 5)

def gen (n : Nat) (s : UInt32) : Array UInt32 := Id.run do
  let mut a := Array.mkEmpty n
  let mut x := s
  for _ in [0:n] do
    x := xorshift32 x
    a := a.push x
  return a

-- opaque seed: keeps `gen N seed` from becoming a persistent closed term
@[noinline] def getSeed : IO UInt32 := pure seed

@[noinline] def sortNat (a : Array UInt32) : IO (Array UInt32) :=
  pure (NatIdx.quicksort a 0 (a.size - 1))
@[noinline] def sortUSize (a : Array UInt32) : IO (Array UInt32) :=
  pure (USizeIdx.quicksort a 0 (a.usize - 1))
@[noinline] def sortFast (a : Array UInt32) : IO (Array UInt32) :=
  pure (sortFastPure a)
@[noinline] def sortProved (a : Array UInt32) : IO (Array UInt32) :=
  pure (Proved.sort a)

def genU (n : Nat) (s : UInt32) : U32Array := Id.run do
  let mut a := U32Array.mk n.toUSize
  let mut x := s
  for i in [0:n] do
    x := xorshift32 x
    a := a.set i.toUSize x
  return a

@[noinline] def sortUnboxed (a : U32Array) : IO U32Array :=
  pure (Unboxed.quicksort a 0 (a.usize - 1))
@[noinline] def sortUnboxedRaw (a : U32Array) : IO U32Array :=
  pure (UnboxedRaw.quicksort a 0 (a.usize - 1))

def mainUnboxed (v : String) (s : UInt32) : IO UInt32 := do
  let a := genU N s
  let t0 ← IO.monoNanosNow
  let r ← if v == "unboxed_raw" then sortUnboxedRaw a
          else if v == "unboxed_readchk" then pure (ReadChecked.quicksort a 0 (a.usize - 1))
          else if v == "unboxed_writechk" then pure (WriteChecked.quicksort a 0 (a.usize - 1))
          else if v == "unboxed_excl" then pure (UnboxedExcl.quicksort a 0 (a.usize - 1))
          else if v == "unboxed_proved" then pure (ProvedUnboxed.sort a)
          else if v == "unboxed_nosort" then pure a
          else sortUnboxed a
  let t1 ← IO.monoNanosNow
  let n := r.usize.toNat
  let mut h : UInt32 := 0
  let mut ok := true
  for i in [0:n] do
    let e := r.get i.toUSize
    h := h * 31 + e
    if i > 0 && r.get (i - 1).toUSize > e then ok := false
  IO.println s!"hand_lean_{v},{Float.ofNat (t1 - t0) / 1e6},{h},{r.get 0},{r.get (n - 1).toUSize},{if ok then 1 else 0}"
  return if ok then 0 else 1

def main (args : List String) : IO UInt32 := do
  let v := args.headD "nat"
  let s ← getSeed
  if v.startsWith "unboxed" then return ← mainUnboxed v s
  let a := gen N s
  let t0 ← IO.monoNanosNow
  let r ← if v == "usize" then sortUSize a
          else if v == "usize_fast" then sortFast a
          else if v == "proved" then sortProved a
          else if v == "boxed_raw" then pure (BoxedRaw.quicksort a 0 (a.usize - 1))
          else if v == "nosort" then pure a
          else sortNat a
  let t1 ← IO.monoNanosNow
  let h := r.foldl (fun h e => h * 31 + e) (0 : UInt32)
  let mut ok := true
  for i in [1:r.size] do
    if r[i-1]! > r[i]! then ok := false
  IO.println s!"hand_lean_{v},{Float.ofNat (t1 - t0) / 1e6},{h},{r[0]!},{r[r.size-1]!},{if ok then 1 else 0}"
  return if ok then 0 else 1
