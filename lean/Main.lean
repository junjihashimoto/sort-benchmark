-- Sort 1,000,000 UInt32 values.
-- Usage: sortlean qsort | qsort_shared | list_mergesort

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

@[noinline] def getSeed : IO UInt32 := pure seed

-- `noinline` + IO: the sort runs exactly between the two clock reads.
@[noinline] def sortArray (a : Array UInt32) : IO (Array UInt32) :=
  pure (a.qsort (· < ·))

@[noinline] def sortList (l : List UInt32) : IO (List UInt32) :=
  pure (l.mergeSort (· ≤ ·))

-- FBIP micro-experiment: K swaps on the 1M array.
-- unique: `a` is dead after the swap, so `swap` mutates in place.
def swapsUnique (a : Array UInt32) (k : Nat) (acc : UInt32) : Array UInt32 × UInt32 :=
  match k with
  | 0 => (a, acc)
  | k+1 =>
    let i := (k * 7919) % a.size
    let j := (k * 104729) % a.size
    let acc := acc + a[i]!         -- read *before* the swap
    swapsUnique (a.swapIfInBounds i j) k acc

-- persistent: the old version is read *after* the swap, so it is still
-- alive when `swap` runs: refcount 2, every swap copies all 1M elements.
def swapsPersistent (a : Array UInt32) (k : Nat) (acc : UInt32) : Array UInt32 × UInt32 :=
  match k with
  | 0 => (a, acc)
  | k+1 =>
    let i := (k * 7919) % a.size
    let j := (k * 104729) % a.size
    let b := a.swapIfInBounds i j
    let acc := acc + a[i]!         -- read the *old* version after the swap
    swapsPersistent b k acc

@[noinline] def runSwaps (persistent : Bool) (a : Array UInt32) (k : Nat) :
    IO (Array UInt32 × UInt32) :=
  pure (if persistent then swapsPersistent a k 0 else swapsUnique a k 0)

def report (name : String) (ns : Nat) (a : Array UInt32) : IO UInt32 := do
  let h := a.foldl (fun h e => h * 31 + e) (0 : UInt32)
  let mut ok := true
  for i in [1:a.size] do
    if a[i-1]! > a[i]! then ok := false
  let ms := Float.ofNat ns / 1e6
  IO.println s!"lean_{name},{ms},{h},{a[0]!},{a[a.size-1]!},{if ok then 1 else 0}"
  return if ok then 0 else 1

def main (args : List String) : IO UInt32 := do
  let v := args.headD "qsort"
  -- The seed comes through an opaque IO action. Otherwise `gen N seed` is a
  -- closed term: the compiler hoists it into a once-initialized, *persistent*
  -- object, `lean_is_exclusive` is false for it, and the first swap copies.
  let s ← getSeed
  let a := gen N s
  match v with
  | "qsort" =>
    let t0 ← IO.monoNanosNow
    let r ← sortArray a            -- `a` is unique here: swaps mutate in place
    let t1 ← IO.monoNanosNow
    report "qsort" (t1 - t0) r
  | "qsort_shared" =>
    let t0 ← IO.monoNanosNow
    let r ← sortArray a            -- `a` is still used below: refcount 2, first swap copies
    let t1 ← IO.monoNanosNow
    IO.eprintln s!"(original still alive: a[0] = {a[0]!})"
    report "qsort_shared" (t1 - t0) r
  | "qsort_closed" =>
    let c := gen N seed            -- closed term: hoisted to a persistent constant
    let t0 ← IO.monoNanosNow
    let r ← sortArray c
    let t1 ← IO.monoNanosNow
    report "qsort_closed" (t1 - t0) r
  | "list_mergesort" =>
    let l := a.toList
    let t0 ← IO.monoNanosNow
    let r ← sortList l
    let t1 ← IO.monoNanosNow
    report "list_mergesort" (t1 - t0) r.toArray
  | "swaps_unique" | "swaps_persistent" =>
    let k := 1000
    let t0 ← IO.monoNanosNow
    let (r, acc) ← runSwaps (v == "swaps_persistent") a k
    let t1 ← IO.monoNanosNow
    let h := r.foldl (fun h e => h * 31 + e) (0 : UInt32)
    IO.println s!"lean_{v},{Float.ofNat (t1 - t0) / 1e6},{h},{acc},{k},na"
    return 0
  | _ => IO.eprintln "unknown variant"; return 2
