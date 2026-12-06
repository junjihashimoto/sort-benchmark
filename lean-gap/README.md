# Where does Lean's gap to C come from?

Follow-up to the main benchmark. The same hand-written quicksort takes 1.7–2.4× as long in Lean as in C (`lean/QsMain.lean` variants (a)–(c)). This directory takes the gap apart. Each new variant differs from the previous one in exactly one thing, and the hardware counters show what each step costs.

Same input as the main benchmark: 1,000,000 `UInt32`, xorshift32 seed 2463534242. Every variant printed the same checksum (886730934) with `sorted = 1`.

## Variants (`lean/QsMain.lean`, `main`'s argument)

Every variant runs the same algorithm, with the same reads and writes in the same order.

| arg | elements | index | range check per access | "only reference?" check per write | trust |
|---|---|---|---|---|---|
| `nat` (a) | `Array UInt32` (boxed slots) | `Nat` | `Nat` compare | yes | safe |
| `usize` (b) | boxed | `USize` | `if h : i.toNat < a.size` (`Nat` compare) | yes | safe |
| `usize_fast` (c) | boxed | `USize` | `USize` compare, proof by `lcProof` | yes | unsafe, `implemented_by` |
| `proved` (e) | boxed | `USize` | **none**: ranges proved (loop invariants) | yes | standard axioms only |
| `boxed_raw` | boxed | `USize` | none | **no** (measurement only) | wrong if shared |
| `unboxed` (d) | `U32Array`: 4-byte scalar array in C (`lean/c/u32array.c`) | `USize` | yes | yes | trusted C |
| `unboxed_readchk` | unboxed | `USize` | reads only | no | measurement only |
| `unboxed_writechk` | unboxed | `USize` | writes only | yes | measurement only |
| `unboxed_excl` | unboxed | `USize` | none | yes | measurement only |
| `unboxed_proved` (f) | unboxed | `USize` | **none**: ranges proved | yes | 3 axioms about `U32Array` |
| `unboxed_raw` | unboxed | `USize` | none | no | wrong if shared |
| `nosort`, `unboxed_nosort` | generate and check only | | | | baseline |

Notes:

- **Boxed vs unboxed.** A generic `Array α` holds any element type, so it is an array of pointers. A small value such as a number is wrapped ("boxed") to fit in a pointer slot, and unwrapped ("unboxed") when read. A C `uint32_t a[]` stores the 4-byte numbers back to back (unboxed).
- **Boxed slots.** `Array UInt32` stores a `UInt32` inside a pointer-width slot: `(v << 1) | 1`. There is no heap object and no reference count per element, but each slot is 8 bytes, and every read unboxes and every write boxes. The peak RSS difference between boxed and unboxed (17.2 vs 13.2 MB) is exactly 1M × 4 bytes.
- **Inlined accessors.** The unboxed accessors are `@[extern c inline "…"]`, so the C expression is pasted into the generated code. With ordinary `@[extern "fn"]` every element read was an out-of-line call, and (d) took 249 ms, slower than (c).
- **(e)'s proof.** `Proved` is written so that each `uget`/`uset` receives a proof of its range condition. `scanUp`/`scanDown` carry a witness, "an element ≥ (≤) the pivot lies ahead", so the reads need no runtime branch, and the proofs are erased at run time. The only runtime check is once per sort: the array's size fits `USize`. The loops prove termination with `termination_by`, but `quicksort` stays `partial`. These are proofs of memory safety of each access, **not** of the sort's correctness (sortedness, permutation) or of its termination.
- **(f)'s proof.** `ProvedUnboxed` is (e)'s proof on `U32Array`, through a proof-only model `U32Array.toArray`. It adds three axioms: `uget_eq` (a read is the model's element), `toArray_uset` (a write is `Array.set` on the model), and `usize_eq` (the size is the model's size). Writes keep the "only reference?" check.
  - `lean/ModelCheck.lean` proves the same three statements as theorems for a concrete model, an `Array UInt32` that fits `USize`, so the axioms are consistent (`results/model_check.txt`).
  - It does not check that the C accessors behave like the model; that stays trusted.
- **Axioms.** `lean/PrintAxioms.lean` prints the axioms of the proved variants (`results/axioms.txt`). (e) uses only `propext`, `Classical.choice` and `Quot.sound`; (f) adds exactly the three `U32Array` axioms. `quicksort` is `partial`, so its proofs are in `quicksort._unsafe_rec`, which is listed too.

## Result

**Sort time**, median / min of 9 interleaved rounds (`timing.sh`; load average 10–12, so a little above the main table and noisier):

| variant | median ms | min ms | / C | peak RSS |
|---|---:|---:|---:|---:|
| C | 106.2 | 77.5 | 1.00 | 5.4 MB |
| Rust, unchecked | 99.2 | 77.8 | 0.93 | 6.0 MB |
| Rust, checked | 112.3 | 100.6 | 1.06 | 6.0 MB |
| (a) `nat` | 225.8 | 193.3 | 2.13 | 17.3 MB |
| (b) `usize` | 221.8 | 205.8 | 2.09 | 17.3 MB |
| (c) `usize_fast` | 169.3 | 153.7 | 1.59 | 17.3 MB |
| (e) `proved` | 164.5 | 145.1 | 1.55 | 17.3 MB |
| (d) `unboxed` | 160.3 | 152.0 | 1.51 | 13.3 MB |
| **(f) `unboxed_proved`** | **123.6** | 106.2 | **1.16** | 13.3 MB |
| `unboxed_excl` | 133.7 | 107.3 | 1.26 | 13.3 MB |
| `unboxed_raw` | 125.2 | 103.8 | 1.18 | 13.3 MB |

Steps smaller than the noise (c → e, f vs `unboxed_excl`) are read from the counters below.

**Counters:** `perf stat -r 5 -e cycles:u,instructions:u,branches:u,branch-misses:u`, minus the matching no-sort run. M = million. Load average 9–10 on 12 hardware threads while measuring: instruction and branch-miss counts do not depend on load, while cycles are a little high (C is 277 Mcycles here, 245 in `why-rust-sort/`). Use the ratios.

| variant | Mcycles | Minstr | Mbranches | M misses | cycles / C |
|---|---:|---:|---:|---:|---:|
| C (`c/qs.c`) | 277.1 | 189.5 | 35.6 | 8.63 | 1.00 |
| (a) `nat` | 596.4 | 821.4 | 147.6 | 8.58 | 2.15 |
| (b) `usize` | 584.7 | 829.8 | 184.3 | 8.59 | 2.11 |
| (c) `usize_fast` | 448.2 | 474.0 | 120.8 | 8.54 | 1.62 |
| (e) `proved` | 394.1 | 361.2 | 88.0 | 8.52 | 1.42 |
| `boxed_raw` | 335.2 | 279.8 | 54.7 | 8.48 | 1.21 |
| (d) `unboxed` | 380.1 | 336.5 | 105.0 | 8.13 | 1.37 |
| `unboxed_readchk` | 321.5 | 257.3 | 82.2 | 8.11 | 1.16 |
| `unboxed_writechk` | 332.1 | 258.8 | 77.4 | 8.11 | 1.20 |
| `unboxed_excl` | 313.1 | 231.8 | 65.2 | 8.18 | 1.13 |
| **(f) `unboxed_proved`** | **313.1** | **232.7** | 66.1 | 8.11 | **1.13** |
| `unboxed_raw` | 280.5 | 175.8 | 49.6 | 8.11 | 1.01 |

Raw data: `results/*.csv` (counters), `results/timing_raw.csv` (time); tables: `results/table.txt`, `results/timing_summary.txt`; load: `results/load.txt`, `results/timing_load.txt`.

## Findings

- **Branch misses are the same everywhere,** about 8.5M (one per ~0.1 element). On random data the quicksort's comparisons are unpredictable, and that floor is shared by C and every Lean variant; see `why-rust-sort/`. The differences are all in the instructions around them.
- **(a) → C, the extra cycles split along this path of changes** ((a) → (c) → (e) → (f) → `unboxed_raw` → C). This is an approximate allocation along one chosen order, not each cause's independent contribution, and not a split of the time. Rounding makes it sum to 99%.

  | cause | share of the gap | removed by |
  |---|---:|---|
  | `Nat` indices and `Nat` compares | 46% | `USize` indices, (a) → (c) |
  | boxed representation and generic element handling (8-byte slots, box/unbox, the scalar test in `uget`/`uset`) | 25% | unboxed array, (e) → (f) |
  | range checks | 17% | proved ranges, (c) → (e) |
  | "only reference?" check on every write | 10% | stays: a pure array needs it |
  | rest | 1% | |

- **With the ranges proved, no range check is left in the loops.** (f) has the same instruction count as `unboxed_excl` (232.7 vs 231.8 M). (e) against the unsafe (c): 24% fewer instructions and 12% fewer cycles. In time the two are within the noise of this busy machine (164.5 vs 169.3 ms, ranges overlapping).
- **The runtime uniqueness check.** In this implementation, the "only reference?" check is about 10% of the extra cycles; it picks in-place writing or a copy on each write. Without it (`unboxed_raw`) Lean comes close to C in cycles (281 vs 277 M), though in time a gap remains (125 vs 106 ms). That version is not usable as a general pure API, since passing it a shared value breaks value semantics. Other designs avoid the runtime check, e.g. statically guaranteed unique ownership.
- **An open proposal.** Lean has an open feature request for native fixed-width loads and stores on `ByteArray` (byte offsets) with lemmas: [leanprover/lean4#14050](https://github.com/leanprover/lean4/issues/14050). It is not merged or accepted. If it lands with the lemmas, `U32Array` could become a wrapper over `ByteArray` with its correspondence proved, and the extra axioms could go; trust in the FFI and runtime remains.

## Reproduce

```sh
bash lean-gap/run.sh      # builds, then counters; PERF=/path/to/perf if perf is not on the PATH
bash lean-gap/timing.sh   # sort time; needs bin/qs_rs from scripts/build_qs.sh
```
