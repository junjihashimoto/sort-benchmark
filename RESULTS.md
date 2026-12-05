# Sorting 1,000,000 `uint32` values: C, Rust, Lean 4, Rocq (OCaml)

Each program generates the same input inside itself (xorshift32, seed
`2463534242`, shifts 13/17/5, 1,000,000 values), times **only the sort** with
a monotonic clock, then checks the result: sorted, plus an order-sensitive
checksum `h = h*31 + x (mod 2^32)` and the first/last elements. Every variant
printed the same values in every run (all 7 runs, and every in-prover run):

```
checksum 886730934   first 1310   last 4294962121   sorted 1
```

The main part uses **one algorithm, hand-written in every language**.
The first round, with each language's library sort, is kept as Appendix A.
Both rounds used the same machine and toolchains: Intel(R) Xeon(R) CPU
E5-1650 v2 @ 3.50GHz (6 cores / 12 threads), gcc 15.3.0, rustc 1.95.0,
Lean 4.36.0, The Rocq Prover 9.1.1 with Stdlib 9.0.0, and OCaml 5.4.1 without
flambda (full table in Appendix A, "Machine and toolchains"). Every compile and
run was done under a memory limit (a systemd scope, 50% RAM cap, no swap).
No other benchmark ran at the same time, but the machine was not idle (see
the load averages below).

## The algorithm (identical everywhere)

In-place quicksort on an array of 32-bit unsigned ints. `hi` is inclusive.

```
quicksort(a, lo, hi):
    if hi - lo < 16:                      # range size <= 16
        insertion_sort(a, lo, hi); return
    mid = lo + (hi - lo) / 2              # median of three -> a[lo] <= a[mid] <= a[hi]
    if a[mid] < a[lo]: swap(a, lo, mid)
    if a[hi]  < a[lo]: swap(a, lo, hi)
    if a[hi]  < a[mid]: swap(a, mid, hi)
    p = a[mid]
    j = partition(a, p, lo, hi)           # Hoare
    if j - lo < hi - j:                   # smaller side first, larger side as a tail call
        quicksort(a, lo, j); quicksort(a, j + 1, hi)
    else:
        quicksort(a, j + 1, hi); quicksort(a, lo, j)

partition(a, p, i, j):                    # Hoare: returns j, [lo..j] <= p <= [j+1..hi]
    loop:
        while a[i] < p: i += 1
        while a[j] > p: j -= 1
        if i >= j: return j
        swap(a, i, j); i += 1; j -= 1

insertion_sort(a, lo, hi):
    for i in lo+1 ..= hi:
        v = a[i]; j = i
        while j > lo and a[j-1] > v: a[j] = a[j-1]; j -= 1
        a[j] = v
```

Each language translates this line by line. The second recursive call is a
tail call everywhere. gcc and LLVM turn it into a jump, Lean and OCaml compile
tail calls as loops, and Rocq writes it as `quicksort f (quicksort f a lo j) (j+1) hi`.
Loops in the functional versions (Lean, Rocq) are tail-recursive functions
that thread the array.

## Main result: same algorithm (7 runs each, round-robin)

| Variant | Median sort (ms) | Min (ms) | Total process (s) | Peak RSS (MB) |
|---|---:|---:|---:|---:|
| C, `uint32_t*`, `size_t` | **98.9** | **79.4** | 0.10 | 5.4 |
| Rust, `&mut [u32]`, indexing (bounds-checked) | 109.2 | 89.1 | 0.11 | 6.0 |
| Rust, `get_unchecked` | 95.3 | 92.0 | 0.10 | 6.0 |
| Lean (a) `Nat` indices, `a[i]!` / `set!` / `swapIfInBounds` | 233.0 | 199.2 | 0.24 | 17.1 |
| Lean (b) `USize` + `uget`/`uset`, proofs from `if h :` | 201.0 | 184.4 | 0.22 | 17.1 |
| Lean (c) `USize` + `uget`/`uset`, USize bounds check + `lcProof` | 167.4 | 141.3 | 0.19 | 17.1 |
| OCaml `int array` (bounds-checked) | 144.0 | 109.3 | 0.17 | 11.5 |
| OCaml `int array`, `-unsafe` | 133.9 | 114.3 | 0.16 | 11.4 |
| Rocq PArray + Uint63, extracted to OCaml | 2736.3 | 2407.2 | 2.97 | 380.0 |
| *(diagnostic)* OCaml by hand over Rocq's `Parray`, no fuel | 2060.4 | 1922.0 | 2.13 | 37.2 |

Raw: `results/qs_raw.csv`, summary: `results/qs_summary.csv`, load:
`results/qs_load.txt` (load average 5.0–5.2 on 12 threads during these rounds).

### Rocq inside the prover (no extraction)

The same Rocq quicksort (`rocq/qs/QsRocq.v`) evaluated by Rocq itself. Each
`Time Eval` covers input generation (`gen`, in Rocq), the sort and the
checksum (`summary`). A second `Time Eval` with only `gen` and `summary` is the
baseline, so **sort ≈ full − baseline**. Each file was run with
`timeout 600 time -f ... rocq compile` under the same memory limit.

| Evaluator, N | Full Eval (s) | Baseline gen+checksum (s) | ≈ Sort (s) | Process wall (s) | Peak RSS (MB) |
|---|---:|---:|---:|---:|---:|
| `vm_compute`, 1M, quicksort/PArray (3 runs) | 5.54 / 5.38 / 5.79 | 0.36 / 0.47 / 0.33 | **5.2** (4.9–5.5) | 6.6 | 827 |
| `native_compute`, 1M | 5.75 | 0.42 | 5.3 | 6.9 | 827 |
| `vm_compute`, 1M, Stdlib list merge sort (3 runs) | 3.81 / 3.92 / 3.80 | 0.53 / 0.44 / 0.49 | **3.3** (3.3–3.5) | 5.0 | 600 |
| `vm_compute`, 100k / 10k, quicksort | 0.55 / 0.04 | – | – | – | – |
| `cbv`, 10k | 1.08 | 0.36 | 0.72 | 2.1 | 401 |
| `cbv`, 100k | 11.08 | 2.05 | 9.0 | 14.4 | 448 |
| `cbv`, 1M | 123.4 | 15.9 | **107** | 140.0 | 1057 |
| `lazy`, 1k | 0.55 | 0.05 | 0.51 | 1.3 | 413 |
| `lazy`, 10k | 66.2 | 0.37 | 65.8 | 67.2 | 658 |
| `lazy`, 1M | not run | | *extrapolated: not feasible* | | |
| Load only (`Require`, no Eval) | – | – | – | 0.60 | 263 |

* **native_compute is not available in this build.** nixpkgs builds Rocq with
  `COQ_NATIVE_COMPILER_DEFAULT=no`, and Rocq prints *"native_compute disabled
  at configure time; falling back to vm_compute"*. The native row is
  therefore a second `vm_compute` measurement.
* **lazy** grows about 130x from 1k to 10k (10x more data), so it is
  super-quadratic here. *Extrapolated (not measured):* 100k would take hours and
  1M is out of reach. `cbv` scales like the algorithm: about 12x per 10x, and
  the measured 107 s at 1M matches the 100k-based estimate (~110 s).
* Starting `rocq` and loading the compiled `.vo` files takes 0.6 s and
  263 MB. That is why the "process wall" column is about 1 s more than the
  Eval times.
* Exact commands: `rocq compile -R .. QS VmQs1M.v` and so on, in
  `rocq/qs/eval/`. The files are `VmQs1M.v`, `NativeQs1M.v`, `VmMs1M.v`,
  `Cbv10k.v`, `Cbv100k.v`, `Cbv1M.v`, `Lazy1k.v`, `Lazy10k.v` and `Load.v`.
  Driver: `scripts/run_rocq_eval.sh`. Full log: `results/rocq_eval.txt`. Example:

  ```coq
  Time Eval vm_compute in
    (let f := pow2 21 in summary f (sort f (gen f 1000000 seed))).
  (*  = (886730934, 1310, 4294962121) : int * int * int
      Finished transaction in 5.539 secs (5.227u,0.26s) *)
  ```

**Scale, in one line:** the same Rocq code sorts 1M elements in **2.7 s**
extracted to native OCaml, **5.2 s** in the bytecode VM, **107 s** in the
kernel's `cbv` normalizer, and not at all with `lazy`. The C version takes 0.1 s.

### What makes the differences, now that the algorithm is the same

1. **C ≈ Rust unchecked; bounds checks cost Rust about 10–15%** (109 vs 95–99 ms).
   The C introsort from Appendix A ran at 100 ms, the same as this quicksort.
   The library `sort_unstable` (35 ms) is faster because of its algorithm
   (branchless partitioning), not because of the language.
2. **OCaml is about 1.4x C.** Elements are tagged 63-bit ints (8 bytes, a
   shift to compare and store), and `-unsafe` buys about 7%. There is no
   flambda, so nothing beyond the usual inlining.
3. **Lean is 1.7x (c) to 2.4x (a) C, and the array is updated in place the
   whole time.** Peak RSS stays at 17.1 MB, which is one 8 MB `Array UInt32`
   plus the runtime. A copy would add 8 MB, as in Appendix A's shared case. No
   closed-term input either: `gen` takes its seed from an opaque `IO` action,
   and `QsMain.c` contains no `lean_obj_once`. What remains is per-access
   overhead:
   * **Nat vs USize.** In (a) every `i+1` / `j-1` is an overflow-checked
     `lean_nat_add` / `lean_nat_sub` on tagged values (`j-1` also saturates at
     0), and `a[i]!` is `lean_array_get_borrowed(default, a, i)` with a boxed
     index. (b) uses unboxed `size_t`.
   * **The proof obligation leaks into the code.** `uget a i h` needs
     `h : i.toNat < a.size`. The only safe way to get it at run time is
     `if h : i.toNat < a.size`, which compiles to `lean_usize_to_nat(i)` plus
     `lean_nat_dec_lt` plus `lean_dec`. So (b) still compares Nat values on every
     access. (c) writes the check as `i < a.usize` (a plain `size_t` compare)
     and passes `lcProof`. This is the same trick core uses in
     `Array.forIn'Unsafe`, because "an array has fewer than `USize.size`
     elements" is true at run time but not provable. Its safe reference
     definition is (b), connected with `@[implemented_by]`. Going from (b)
     to (c) gives about 17%.
   * **Boxing and refcount checks on every write.** `Array UInt32` stores
     tagged scalars (`lean_box_uint32` is a shift on 64-bit, with no
     allocation), so each read unboxes. Each `uset` calls
     `lean_ensure_exclusive_array` (reads the refcount) and `lean_dec` on the
     old element (a scalar test) before storing.
   * Smaller items: `partition` returns a heap-allocated pair, and its `USize`
     field is boxed (`lean_box_usize` allocates). The scan loops are separate,
     non-inlined functions.
4. **Rocq extracted: the persistent array is the cost, not extraction.**
   The same quicksort written by hand in OCaml over Rocq's own `Parray`
   module takes 2.06 s, against 0.14 s over a plain `int array`, a factor of 14.
   Extraction adds another 1.3x (2.74 s):
   * `Parray` is Baker's *rerooting* persistent array (`kernel/parray.ml`).
     `set` writes the new value into the shared buffer and turns the *old*
     version into a diff node: it allocates a new `ref` plus an
     `Updated (i, old, t)` record and writes into the old ref. The buffer and
     old refs live in the major heap, so almost every allocation is promoted.
     OCaml's GC stats for the hand version show 68.8M minor words, of which
     68.3M were promoted, plus 71 major collections. Every `get` first
     checks whether the version is the root.
   * On top of that, the extracted code allocates 424M minor words. The `nat`
     fuel is extracted (by `ExtrOcamlNatInt`) as
     `(fun fO fS n -> if n=0 then fO () else fS (n-1)) (fun _ -> ...) (fun f -> ...) fuel`,
     which creates closures at every loop step without flambda. `Uint63`
     operations are calls into the `Uint63` module. The peak heap was 48M words
     (380 MB RSS).
5. **PArray and FBIP: same promise, different mechanism.** Both give you
   *value semantics with in-place speed when used linearly*:
   * Lean decides at run time from the refcount. If `rc == 1` it writes in
     place and allocates nothing. If the array is shared it copies once, and the
     copy is then unique (Appendix A: 1,000 writes take 0.1 ms in place and
     2.8 s when the old version is kept alive).
   * Rocq's PArray never copies on `set`, even if old versions are still
     alive. It keeps them valid through diff chains. The price is an
     allocation and a GC write barrier on *every* write, linear or not, and
     slow access to old versions (they must be rerooted). Linear use is O(1)
     per operation, but with a much larger constant than an in-place store.
6. **Inside the prover.** `vm_compute` (bytecode VM, 5.2 s) is only about
   2x slower than the extracted native code (2.7 s). Both use the same
   kernel `Parray`/`Uint63` implementations, which dominate. Under the VM,
   Stdlib's list merge sort (3.3 s) beats the PArray quicksort (5.2 s), the
   opposite of compiled code: in the VM, cons allocation is cheap compared to
   PArray's diff-node bookkeeping. Primitive arrays and ints are what make
   1M elements feasible at all. With unary `nat` or binary `N`/`Z` the same
   computation would be far slower, and `cbv` already needs 107 s even with
   primitives.

### Running a Rocq program vs shipping one

A Rocq definition runs inside the prover: `Eval vm_compute` / `cbv` gives you
a value and prints it, there is no I/O, and every run pays prover start-up
(0.6 s, 263 MB, plus the VM's own heap: 830 MB peak here). To ship it as a
service you **extract** it:

* `Extraction "qsRocq.ml" sort gen summary seed` produces OCaml (Haskell and
  Scheme are other targets). A hand-written OCaml driver does the I/O, timing
  and `main`.
* The primitive types need runtime modules. `ExtrOCamlInt63` maps `int` to
  `Uint63.t`, and `ExtrOCamlPArray` maps `array` to `Parray.t`. These are
  modules of the Rocq *kernel* (`rocq-runtime/kernel/uint63.ml`,
  `parray.ml`). `rocq/qs/copy_runtime.sh` copies those two modules into the
  build (they are not stored in this repository). `uint63.ml` has one
  C-stub `external to_float`, which I replaced with OCaml code (the sort
  never uses it). The alternative is to link the `rocq-runtime.kernel` library,
  which must match the OCaml version Rocq was built with (4.14.4 here, against
  5.4.1 for our programs).
* **Extraction bug found:** with Stdlib 9.0.0's `ExtrOCamlPArray`, Rocq
  9.1.1 emits the ill-formed type `'a1 'a Parray.t`, so the `.mli` does not
  compile. Re-stating
  `Extract Constant PrimArray.array "'a" => "'a Parray.t".` after the import
  fixes it (`rocq/qs/ExtractQs.v`).
* **What is trusted** in the extracted program: the extraction itself; the
  realizations `nat -> int` (`ExtrOcamlNatInt`) and `bool`/`prod`; `Uint63`
  and `Parray` (the same code the kernel uses for `vm_compute`, so no new
  trust compared with evaluating in the prover, except the `to_float`
  change); the OCaml compiler; and the driver. No proofs about `sort` were
  done. The spec is only stated, in `QsRocq.v`:

  ```coq
  Definition sorted (a : arr) : Prop :=
    forall i j, (i <=? j) = true -> (j <? PArray.length a) = true -> (a.[i] <=? a.[j]) = true.
  Definition sort_spec : Prop :=
    forall a fuel, (PArray.length a <? 4194303) = true ->
      Z.to_nat (to_Z (PArray.length a)) <= fuel ->
      PArray.length (sort fuel a) = PArray.length a /\ sorted (sort fuel a).
  ```

  (A permutation clause is omitted. 4194303 is the kernel's maximum PArray
  length.)

### Code excerpts (same algorithm)

**Lean (a), idiomatic.** Pure functions that thread the array; FBIP turns
every `set!`/swap into an in-place store:

```lean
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
```

**Lean (b) and (c).** The same code with `USize`. Only the accessors differ:

```lean
-- (b) safe: the proof comes from a runtime test (compiled as a Nat compare)
@[inline] def get (a : @& Array UInt32) (i : USize) : UInt32 :=
  if h : i.toNat < a.size then a.uget i h else 0

-- (c) core's trick: USize compare, proof by lcProof (unsafe, behind @[implemented_by])
@[inline] unsafe def get (a : @& Array UInt32) (i : USize) : UInt32 :=
  if i < a.usize then a.uget i lcProof else 0
```

What the compiled C looks like for (c), the insertion-sort store
`a[j] = v` (`lean/.lake/build/ir/QsMain.c`):

```c
v___x_655_ = lean_box_uint32(v_v_651_);                  // tagged scalar, no allocation
v___x_656_ = lean_array_uset(v_a_648_, v_j_650_, v___x_655_);
```

```c
static inline lean_object * lean_array_uset(lean_obj_arg a, size_t i, lean_obj_arg v) {
    lean_object * r   = lean_ensure_exclusive_array(a);   // rc == 1 -> same buffer
    lean_object ** it = lean_array_cptr(r) + i;
    lean_dec(*it);
    *it = v;
    return r;
}
```

and for (a), the scan loop, which shows the Nat cost:

```c
v___x_47_ = lean_array_get_borrowed(v___x_46_, v_a_43_, v_i_45_);  // a[i]!
v___x_48_ = lean_unbox_uint32(v___x_47_);
v___x_49_ = lean_uint32_dec_lt(v___x_48_, v_p_44_);
...
v___x_51_ = lean_nat_add(v_i_45_, v___x_50_);                      // i + 1 on Nat
lean_dec(v_i_45_);
```

**Rocq, PArray + Uint63 with fuel:**

```coq
Definition swap (a : arr) (i j : int) : arr :=
  let x := a.[i] in let y := a.[j] in a.[i <- y].[j <- x].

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
```

The fuel is a `nat` that bounds every loop (the driver passes 2N). For
in-prover runs it is `pow2 21`, built with a tail-recursive addition so the
evaluator never recurses a million levels deep.

**C, for reference:**

```c
static size_t partition(uint32_t *a, uint32_t p, size_t i, size_t j) {
  for (;;) {
    while (a[i] < p) i++;
    while (a[j] > p) j--;
    if (i >= j) return j;
    swap(a, i, j);
    i++; j--;
  }
}
```

### Commands (same-algorithm round)

`scripts/build_qs.sh` and `scripts/build_qs_parray.sh`:

```sh
gcc -O2 -o bin/qs_c c/qs.c
rustc -C opt-level=3 -o bin/qs_rs rust/qs.rs                  # qs_rs checked | unchecked
ocamlopt -O3 -I +unix unix.cmxa qs.ml -o bin/qs_ml
ocamlopt -O3 -unsafe -I +unix unix.cmxa qs.ml -o bin/qs_ml_unsafe
(cd rocq/qs && rocq compile -R . QS QsRocq.v && rocq compile -R . QS MsRocq.v \
             && rocq compile -R . QS ExtractQs.v)              # -> qsRocq.ml/.mli
ocamlopt -O3 -I +unix unix.cmxa uint63.mli uint63.ml parray.mli parray.ml \
         qsRocq.mli qsRocq.ml main.ml -o bin/qs_rocq           # kernel Uint63/Parray copied from rocq-runtime
ocamlopt -O3 -I +unix unix.cmxa uint63.mli uint63.ml parray.mli parray.ml \
         qs_parray.ml -o bin/qs_ml_parray                      # diagnostic
(cd lean && lake build qslean)                                 # qs_lean nat | usize | usize_fast
```

Measuring (all in `scripts/`): `run_qs.sh` (7 round-robin rounds, `uptime`
before each, GNU `time -f "%e,%M"`), `run_qs_extra.sh` (the diagnostic),
`run_rocq_eval.sh` (in-prover runs), `gcstats.sh` (`OCAMLRUNPARAM=v=0x400` GC
counters), and `summarize.sh qs_raw qs_summary`.

Files: `c/qs.c`, `rust/qs.rs`, `lean/QsMain.lean`, `ocaml/qs.ml`,
`ocaml/qs_parray.ml`, `rocq/qs/QsRocq.v`, `rocq/qs/MsRocq.v`,
`rocq/qs/ExtractQs.v`, `rocq/qs/main.ml`, `rocq/qs/eval/*.v`. Generated at
build time (not stored): `rocq/qs/qsRocq.ml(i)` (extracted) and
`rocq/qs/runtime/` (kernel modules copied by `rocq/qs/copy_runtime.sh`).

---

# Appendix A: library sorts (first round)

The rest of this file is the first round, with each language's library sort
(plus a C introsort). It uses the same input and the same machine.

## Machine and toolchains

| | |
|---|---|
| CPU | Intel(R) Xeon(R) CPU E5-1650 v2 @ 3.50GHz, 6 cores / 12 threads, 1 socket |
| OS | NixOS, Linux 6.18 |
| C | gcc (GCC) 15.3.0, `-O2`, glibc `qsort` |
| Rust | rustc 1.95.0, `-C opt-level=3` |
| Lean | Lean 4.36.0 (commit 611c117b), `lake build` (Lean -> C -> bundled clang via `leanc`, default flags) |
| Rocq | The Rocq Prover 9.1.1, Stdlib 9.0.0 (`coqPackages.stdlib`) |
| OCaml | ocamlopt 5.4.1, **no flambda** (`-O3` is accepted but has no effect) |
| Measuring | GNU time 1.10 (`%e` wall s, `%M` max RSS) |

Everything came from nixpkgs (`nix build nixpkgs#coq nixpkgs#coqPackages.stdlib
nixpkgs#rustc nixpkgs#ocaml nixpkgs#time nixpkgs#gcc`), Lean from the elan
toolchain `leanprover--lean4---v4.36.0`.

**Machine load:** the machine was shared and busy. `uptime` load average was
7.6–9.6 (on 12 hardware threads) during all 7 rounds (`results/load.txt`).
Variants were run round-robin (one of each per round) so the load hits all of
them alike, but expect ±15% noise on single numbers; the median is the number
to quote.

## Results (7 runs each)

| Variant | Median sort (ms) | Min sort (ms) | Median total process (s) | Peak RSS (MB) |
|---|---:|---:|---:|---:|
| C `qsort` + comparator | 175.9 | 159.5 | 0.18 | 9.0 |
| C hand-written introsort | 100.3 | 87.4 | 0.10 | 5.6 |
| Rust `sort_unstable` | **35.4** | **25.2** | 0.04 | 5.9 |
| Rust `sort` (stable) | 53.9 | 51.1 | 0.06 | 9.8 |
| Lean `Array.qsort` (unique array) | 207.5 | 183.6 | 0.23 | 17.1 |
| Lean `Array.qsort`, array shared | 210.2 | 182.2 | 0.23 | 25.0 |
| Lean `Array.qsort`, input is a closed term | 227.3 | 186.8 | 0.26 | 25.2 |
| Lean `List.mergeSort` on `List UInt32` | 1174.2 | 1039.9 | 1.40 | 39.3 |
| Rocq `Sorting.Mergesort` (`list N` -> OCaml `int list`) | 2012.1 | 1862.5 | 2.14 | 136.9 |
| OCaml `List.sort Int.compare` | 819.1 | 764.0 | 0.97 | 101.7 |
| OCaml `Array.sort Int.compare` | 790.1 | 634.6 | 0.82 | 13.5 |
| OCaml `Array.stable_sort Int.compare` | 402.2 | 389.0 | 0.43 | 17.3 |

FBIP micro-experiment (not a sort; 1,000 swaps on the same 1M-element array):

| Variant | Median (ms) | Min (ms) | Peak RSS (MB) |
|---|---:|---:|---:|
| Lean swaps, old version dead (in place) | 0.1 | 0.05 | 17.1 |
| Lean swaps, old version still read after each swap | 2769.7 | 2650.9 | 25.1 |

"Total process" includes start-up, generating the input, list conversions and
the checks. Raw data: `results/raw.csv`, summary: `results/summary.csv`.

## Observations

1. **Rust's `sort_unstable` is the clear winner** (≈3x faster than a plain C
   introsort). Its sort (ipnsort, a descendant of pattern-defeating quicksort) uses branchless partitioning, so
   it does not pay for branch mispredictions on random data. The hand-written C
   introsort (Hoare partition, median of 3) is about 1.8x faster than libc
   `qsort`, whose cost is mostly the indirect comparator call and the
   byte-generic swap.
2. **Lean's `Array.qsort` runs in place and is close to libc `qsort`**
   (207 ms vs 176 ms), about 2x the C introsort. The compiler specializes
   `qsort` for `(· < ·)` on `UInt32` (no closure call), and every swap is
   a `lean_array_fswap` that mutates the buffer, because the array is unique.
   The gap to C comes from the code itself: `Array.qsort` is a Lomuto
   partition (more swaps than Hoare), indices are `Nat` (each `+1` is an
   overflow-checked `lean_nat_add`), every element read unboxes, and every swap
   checks exclusivity.
3. **Purely functional sorts allocate one cons cell per element per merge
   pass** and are 5–10x slower: Lean `List.mergeSort` 1.17 s, OCaml
   `List.sort` 0.82 s, and the extracted Rocq merge sort 2.0 s. The Rocq
   one is slower than OCaml's `List.sort` because its `merge` is not
   tail-recursive (one stack frame per output element; it only works with
   1M elements because OCaml 5 grows the stack) and the comparison goes
   through a functor argument that ocamlopt without flambda does not inline.
   In exchange it comes with `Sorted` and `Permutation` proofs.
   Lean's `List.mergeSort` is not `@[specialize]`, so each comparison goes
   through a closure (`UInt32.decLe` boxed).
4. **Memory follows representation:** 1M elements cost 4 MB in C/Rust, 8 MB in
   Lean `Array UInt32` and OCaml `int array` (one machine word per element),
   and 24–40 MB as a list (Lean: 3-word cons cells; OCaml: 3 words per cell
   plus GC headroom). The Rocq run peaks at 137 MB because the stack of
   pending merges and the non-tail-recursive `merge` keep several lists alive.

## FBIP: in-place updates in a pure language, and when they stop

Lean arrays are values, but the runtime keeps a reference count. When a
function receives an array whose count is 1, nobody else can see it, so
"returning a new array with two elements swapped" can reuse the old buffer.
This is the functional-but-in-place (FBIP) idea. The emitted C for the
partition loop of `Array.qsort`, specialized to `UInt32`, from
`lean/.lake/build/ir/Main.c`:

```c
v___x_86_ = lean_array_fget_borrowed(v_as_80_, v_k_82_);
v___x_87_ = lean_unbox_uint32(v___x_86_);
v___x_88_ = lean_uint32_dec_lt(v___x_87_, v_pivot_79_);
...
v___x_92_ = lean_array_fswap(v_as_80_, v_i_81_, v_k_82_);   // as := as.swap i k
...
v_as_80_ = v___x_92_;                                        // loop with the same buffer
goto _start;
```

and the runtime side (`include/lean/lean.h`):

```c
static inline lean_object * lean_array_uswap(lean_obj_arg a, size_t i, size_t j) {
    lean_object * r   = lean_ensure_exclusive_array(a);   // copy only if shared
    lean_object ** it = lean_array_cptr(r);
    lean_object * v1  = it[i];
    it[i]        = it[j];
    it[j]        = v1;
    return r;
}
static inline lean_obj_res lean_ensure_exclusive_array(lean_obj_arg a) {
    if (lean_is_exclusive(a)) return a;                  // refcount == 1
    return lean_copy_expand_array_nonlinear(a, false);
}
```

**Evidence that sharing costs a copy:**

* *Shared once (`qsort_shared`):* the original `a` is used after the sort,
  so `qsort` receives an array with refcount 2. The first swap copies it, and
  every later swap works on the private copy. Cost: one copy. Time does not
  change measurably (210 vs 207 ms, within noise), but **peak RSS goes from
  17.1 MB to 25.0 MB**: that +8 MB is the second 1M-slot array.
* *Persistent sharing (`swaps_persistent`):* when the old version is still
  needed **at every write**, every write copies. The compiler inserts
  `lean_inc_ref(a)` right before the swap:

  ```c
  lean_inc_ref(v_a_257_);                                   // the old `a` is still needed...
  v_b_273_ = lean_array_swap(v_a_257_, v_i_269_, v_j_272_); // ...so this swap copies 1M slots
  v___x_275_ = lean_array_get(v___x_274_, v_a_257_, v_i_269_);
  lean_dec_ref(v_a_257_);
  ```

  1,000 swaps take **0.1 ms** in place and **2,770 ms** with the old version
  kept alive: about 2.8 ms per copy of a 1M-element array, roughly 30,000x
  slower. A quicksort written this way would be O(n²) in copying.
* *Accidental sharing (`qsort_closed`):* if the input is a closed term
  (`gen N seed` with a literal seed), the compiler moves it out into a
  once-initialized global (`lean_obj_once(...)`). Such objects are marked
  persistent, `lean_is_exclusive` is false for them, and the first swap copies
  (RSS 25.2 MB, the same as the shared case). The benchmark avoids this by
  reading the seed from an opaque `IO` action.

### How Lean represents `Array UInt32`

`Array α` is an array of `lean_object*` regardless of `α`. A `UInt32` element
is "boxed", but on 64-bit platforms `lean_box_uint32(v)` is just `lean_box(v)`:
a tagged scalar (`(v << 1) | 1`) stored in the pointer slot, **with no heap
allocation**. So `Array UInt32` costs 8 bytes per element (2x C), every read
does `lean_unbox_uint32` (one shift), and copying the array has to visit every
slot for the `lean_inc` check. That shows up in the copy cost and in RSS, but
not as allocation in the sort loop. Lean has no unboxed `UInt32` array in core
(`ByteArray` and `FloatArray` are the unboxed ones). Using `ByteArray` with
4-byte loads would halve the memory, but would need a hand-written sort. For
this benchmark the bigger costs are Lomuto partitioning and `Nat` indices, not
the boxing.

## Code excerpts

Lean, in-place sort (the array is unique, so this mutates):

```lean
@[noinline] def sortArray (a : Array UInt32) : IO (Array UInt32) :=
  pure (a.qsort (· < ·))
```

The core of `Array.qsort` (Lean core, `Init/Data/Array/QSort/Basic.lean`).
It is pure code, but `as.swap i k` runs in place:

```lean
let rec loop (as : Vector α n) (i k : Nat) ... :=
  if h : k < hi then
    if lt as[k] pivot then
      loop (as.swap i k) (i+1) (k+1)
    else
      loop as i (k+1)
  else
    (⟨i, ilo, by omega⟩, as.swap i hi)
```

Keeping the old version alive turns every swap into a copy:

```lean
-- in place: `a` is dead after the swap
let acc := acc + a[i]!
swapsUnique (a.swapIfInBounds i j) k acc

-- copy every time: the old `a` is read after the swap
let b := a.swapIfInBounds i j
let acc := acc + a[i]!
swapsPersistent b k acc
```

Purely functional merge sort for contrast:

```lean
@[noinline] def sortList (l : List UInt32) : IO (List UInt32) :=
  pure (l.mergeSort (· ≤ ·))
```

Rocq, the verified sort that gets extracted:

```coq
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

Theorem sort_N_sorted : forall l, Sorted (fun x y => N.leb x y = true) (sort_N l).
Proof. exact NSort.Sorted_sort. Qed.
Theorem sort_N_perm : forall l, Permutation l (sort_N l).
Proof. exact NSort.Permuted_sort. Qed.
```

Extraction uses `ExtrOcamlZInt` (`N` becomes OCaml `int`, so there is no
Peano or binary-positive arithmetic at run time). It also adds one
realization, `Extract Constant N.leb => "fun (x : int) (y : int) -> x <= y"`,
because `ExtrOcamlZInt` realizes `N.compare` but not `N.leb`. All values are
< 2^32, so they fit in OCaml's 63-bit `int`.

## Exact commands

From `scripts/build.sh`. Each step ran under a memory limit (systemd scope,
50% RAM cap, no swap), with the Nix packages above on `PATH` and
`ROCQPATH=<stdlib>/lib/coq/9.1/user-contrib`:

```sh
gcc -O2 -o bin/sort_c c/sort.c
rustc -C opt-level=3 -o bin/sort_rs rust/sort.rs
(cd rocq && rocq compile SortN.v)                       # writes sortN.ml / sortN.mli
(cd rocq && ocamlopt -O3 -I +unix unix.cmxa sortN.mli sortN.ml main.ml -o ../bin/sort_ml)
(cd lean && lake build sortlean)                         # elan toolchain v4.36.0 -> lean/.lake/build/bin/sortlean
```

Running (`scripts/run.sh`, 7 rounds, round-robin, `uptime` logged before each round):

```sh
time -f "%e,%M" -o .time.tmp bin/sort_c qsort        # GNU time
bin/sort_c {qsort,introsort}
bin/sort_rs {unstable,stable}
bin/sort_lean {qsort,qsort_shared,qsort_closed,list_mergesort,swaps_unique,swaps_persistent}
bin/sort_ml {rocq_mergesort,ocaml_list_sort,ocaml_array_sort,ocaml_array_stable_sort}
```

`scripts/summarize.sh` turns `results/raw.csv` into `results/summary.csv`.

## Files

```
c/sort.c            qsort + introsort
rust/sort.rs        sort_unstable + sort
lean/Main.lean      Array.qsort (unique / shared / closed), List.mergeSort, FBIP swap experiment
lean/lakefile.toml, lean/lean-toolchain
rocq/SortN.v        verified merge sort on N + extraction
rocq/sortN.ml(i)    extracted OCaml (generated by the build, not stored)
rocq/main.ml        driver for the Rocq sort and the OCaml baselines
scripts/build.sh scripts/run.sh scripts/summarize.sh
results/raw.csv results/summary.csv results/load.txt results/versions.txt
```
