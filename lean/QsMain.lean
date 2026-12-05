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

def main (args : List String) : IO UInt32 := do
  let v := args.headD "nat"
  let s ← getSeed
  let a := gen N s
  let t0 ← IO.monoNanosNow
  let r ← if v == "usize" then sortUSize a
          else if v == "usize_fast" then sortFast a
          else sortNat a
  let t1 ← IO.monoNanosNow
  let h := r.foldl (fun h e => h * 31 + e) (0 : UInt32)
  let mut ok := true
  for i in [1:r.size] do
    if r[i-1]! > r[i]! then ok := false
  IO.println s!"hand_lean_{v},{Float.ofNat (t1 - t0) / 1e6},{h},{r[0]!},{r[r.size-1]!},{if ok then 1 else 0}"
  return if ok then 0 else 1
