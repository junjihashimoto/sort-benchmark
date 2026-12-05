# sort-benchmark

Sorting 1,000,000 32-bit unsigned integers with **the same hand-written
quicksort** in C, Rust, OCaml, Lean 4 and Rocq (extracted to OCaml, and
evaluated inside the prover). An appendix compares each language's built-in
sort.

License: MIT (see `LICENSE`).

The detailed write-up, with analysis of the generated code (Lean IR, OCaml GC
counters, Rocq's persistent arrays), is in [`RESULTS.md`](RESULTS.md). This
README gives the summary and how to reproduce it.

## What is measured

* **Input.** Every program generates the same input itself: xorshift32 with
  seed `2463534242` (shifts 13/17/5), 1,000,000 values.
* **Timing.** Only the sort is timed, with a monotonic clock inside the
  program. GNU `time -f "%e,%M"` records total process wall time and peak RSS.
* **Check.** After sorting, each program checks that the array is sorted and
  prints an order-sensitive checksum `h = h*31 + x (mod 2^32)` plus the first
  and last element. Every variant printed the same values in every run:
  `checksum 886730934  first 1310  last 4294962121  sorted 1`.
* **Algorithm.** In-place quicksort: insertion sort for ranges of at most 16
  elements, median of three, Hoare partition, smaller side first and the larger
  side as a tail call. The pseudocode is in `RESULTS.md`; each language
  translates it line by line.
* **Rounds.** 7 rounds, round-robin (one run of every variant per round), so
  background load affects all variants alike. Tables show the median and the
  minimum of the 7 runs.

## Results

### Main: same algorithm in every language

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

Data: `results/qs_raw.csv`, `results/qs_summary.csv`, load averages in
`results/qs_load.txt`.

### Rocq inside the prover (no extraction)

The same Rocq quicksort evaluated by Rocq itself. Each `Time Eval` covers
input generation, the sort and the checksum; a second `Time Eval` without the
sort is the baseline, so sort ≈ full − baseline.

| Evaluator, N | Full Eval (s) | Baseline (s) | ≈ Sort (s) | Process wall (s) | Peak RSS (MB) |
|---|---:|---:|---:|---:|---:|
| `vm_compute`, 1M, quicksort/PArray (3 runs) | 5.54 / 5.38 / 5.79 | 0.36 / 0.47 / 0.33 | **5.2** | 6.6 | 827 |
| `native_compute`, 1M (fell back to `vm_compute`, see caveats) | 5.75 | 0.42 | 5.3 | 6.9 | 827 |
| `vm_compute`, 1M, Stdlib list merge sort (3 runs) | 3.81 / 3.92 / 3.80 | 0.53 / 0.44 / 0.49 | **3.3** | 5.0 | 600 |
| `cbv`, 10k | 1.08 | 0.36 | 0.72 | 2.1 | 401 |
| `cbv`, 100k | 11.08 | 2.05 | 9.0 | 14.4 | 448 |
| `cbv`, 1M | 123.4 | 15.9 | **107** | 140.0 | 1057 |
| `lazy`, 1k | 0.55 | 0.05 | 0.51 | 1.3 | 413 |
| `lazy`, 10k | 66.2 | 0.37 | 65.8 | 67.2 | 658 |
| Load only (`Require`, no Eval) | – | – | – | 0.60 | 263 |

`lazy` at 1M was not run (it grows about 130x from 1k to 10k). Full log:
`results/rocq_eval.txt`.

### Appendix A: built-in sorts (separate run)

| Variant | Median sort (ms) | Min (ms) | Total process (s) | Peak RSS (MB) |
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

Lean FBIP micro-experiment (not a sort; 1,000 swaps on the same 1M-element
array): 0.1 ms when the old version is dead (in place, 17.1 MB) and 2769.7 ms
when the old version is still read after each swap (a copy per swap, 25.1 MB).

Data: `results/raw.csv`, `results/summary.csv`, load averages in
`results/load.txt`.

## Machine and toolchains

| | |
|---|---|
| CPU | Intel Xeon E5-1650 v2 @ 3.50GHz, 1 socket, 6 cores / 12 threads |
| RAM | 64 GB |
| OS | NixOS 26.05, Linux 6.18 (x86_64) |
| C | gcc 15.3.0, `-O2` |
| Rust | rustc 1.95.0, `-C opt-level=3` |
| OCaml | ocamlopt 5.4.1, no flambda (`-O3` is accepted but has no effect) |
| Lean | Lean 4.36.0 (commit 611c117b), `lake build`, default flags |
| Rocq | The Rocq Prover 9.1.1, Stdlib 9.0.0 |
| Measuring | GNU time 1.10 |

Exact version strings: `results/versions.txt`.

## How to reproduce

All tools except Lean came from nixpkgs (the NixOS 26.05 channel; nixpkgs
source `narHash = sha256-tItrb9M8eYA6WhFgmT9tpGKueri3+wRuVA952o/2xSU=`). Lean
came from elan; `lean/lean-toolchain` selects `leanprover/lean4:v4.36.0`.

```sh
# Toolchains (Rocq is the `coq` attribute in nixpkgs; it provides `rocq`)
nix shell nixpkgs#gcc nixpkgs#rustc nixpkgs#ocaml nixpkgs#coq nixpkgs#time
export ROCQPATH=$(nix build --no-link --print-out-paths nixpkgs#coqPackages.stdlib)/lib/coq/9.1/user-contrib
# Lean: install elan (https://github.com/leanprover/elan); `lake` must be on PATH.

# Main benchmark (same quicksort)
bash scripts/build_qs.sh          # builds bin/qs_*; extracts Rocq; copies Rocq's runtime modules
bash scripts/build_qs_parray.sh   # diagnostic: OCaml over Rocq's Parray (runs it once)
bash scripts/smoke_qs.sh          # optional: one run of each variant
bash scripts/run_qs.sh            # 7 rounds -> results/qs_raw.csv, results/qs_load.txt
bash scripts/run_qs_extra.sh      # 7 runs of the diagnostic, appended to qs_raw.csv
bash scripts/summarize.sh qs_raw qs_summary
bash scripts/gcstats.sh           # optional: OCaml GC counters

# Rocq inside the prover (needs the .vo files from build_qs.sh)
bash scripts/run_rocq_eval.sh Load VmQs1M NativeQs1M VmMs1M Cbv10k Lazy10k Cbv100k Lazy1k Cbv1M

# Appendix A (built-in sorts)
bash scripts/build.sh             # builds bin/sort_*; writes results/versions.txt
bash scripts/run.sh               # 7 rounds -> results/raw.csv, results/load.txt
bash scripts/summarize.sh         # -> results/summary.csv
```

`ROUNDS=N` changes the number of rounds. `GNU_TIME` and `LAKE` override the
`time` and `lake` binaries (see `scripts/env.sh`). We ran every build and
benchmark step under a memory limit (a systemd scope capped at 50% of RAM, no
swap); this is not required.

The compile commands themselves are:

```sh
gcc -O2 -o bin/qs_c c/qs.c
rustc -C opt-level=3 -o bin/qs_rs rust/qs.rs
ocamlopt -O3 -I +unix unix.cmxa qs.ml -o bin/qs_ml               # in ocaml/
ocamlopt -O3 -unsafe -I +unix unix.cmxa qs.ml -o bin/qs_ml_unsafe
rocq compile -R . QS QsRocq.v; rocq compile -R . QS MsRocq.v; rocq compile -R . QS ExtractQs.v   # in rocq/qs/
ocamlopt -O3 -I +unix unix.cmxa uint63.mli uint63.ml parray.mli parray.ml \
         qsRocq.mli qsRocq.ml main.ml -o bin/qs_rocq
lake build qslean                                                # in lean/
```

### Rocq runtime modules

The extracted Rocq program uses `Uint63` and `Parray`, which are modules of
the Rocq kernel (LGPL-2.1). They are **not** stored in this repository.
`rocq/qs/copy_runtime.sh` copies them from the installed Rocq
(`<rocq>/lib/rocq-runtime/kernel`, or `ROCQ_KERNEL_DIR`) into
`rocq/qs/runtime/` and replaces the one C stub in `uint63.ml`
(`external to_float`) with plain OCaml, so no C stubs need to be linked. The
sort never calls `to_float`. The build scripts run it automatically.

Extracted OCaml (`rocq/sortN.ml`, `rocq/qs/qsRocq.ml`) is also generated by the
build and not stored.

## Caveats

* **The machine was shared and not idle.** No other benchmark ran at the same
  time, but `uptime` load averages were 5.0–5.2 (on 12 hardware threads)
  during the main rounds and 7.6–9.6 during the Appendix A rounds. Expect about
  ±15% noise on single numbers; the median is the number to quote, and the
  per-round logs are in `results/*load*.txt`.
* **The main table and Appendix A are different runs**, at different times and
  under different load, on the same machine and toolchains. Compare across
  the two tables with care (for example, C introsort in Appendix A and the C
  quicksort in the main table are both about 100 ms).
* **The diagnostic row** (OCaml over `Parray`) was measured in a separate set of
  7 runs right after the main rounds.
* **`native_compute` was not available**: nixpkgs builds Rocq without the
  native compiler, so Rocq fell back to `vm_compute` (it prints a warning).
  That row is a second `vm_compute` measurement.
* **Rocq in-prover times** include no I/O and are measured by Rocq's own
  `Time`; "process wall" also includes about 0.6 s of prover start-up and
  `.vo` loading.
* Only the sort is timed inside the programs; "Total process" also includes
  start-up, input generation and the checks.
* Lean (c) uses `lcProof`, the same unsafe trick Lean core uses in
  `Array.forIn'Unsafe`, so it is not a checked proof; (b) is the safe version.
* No proofs about the Rocq quicksort were done; only its specification is
  stated in `rocq/qs/QsRocq.v`. The Appendix A Rocq merge sort comes with
  `Sorted` and `Permutation` proofs from the Stdlib.

## Layout

```
c/          qs.c (main), sort.c (Appendix A: qsort + introsort)
rust/       qs.rs (main), sort.rs (Appendix A)
ocaml/      qs.ml (main), qs_parray.ml (diagnostic over Rocq's Parray)
lean/       QsMain.lean (main), Main.lean (Appendix A + FBIP experiment), lakefile.toml
rocq/       SortN.v + main.ml (Appendix A: verified merge sort, extracted)
rocq/qs/    QsRocq.v (quicksort on PArray), MsRocq.v, ExtractQs.v, main.ml, copy_runtime.sh
rocq/qs/eval/  in-prover evaluation files (vm_compute / cbv / lazy)
scripts/    build, run, summarize
results/    raw CSVs, summaries, load logs, Rocq eval log, versions
RESULTS.md  detailed results and analysis
```
