# Why is Rust `sort_unstable` 3–5x faster than C?

Follow-up to the main benchmark. With the **same hand-written quicksort**, C and
Rust are about equal (99 ms vs 95 ms). With the **built-in sorts**, Rust
`sort_unstable` (35 ms) is 5x faster than glibc `qsort` (176 ms) and 3x faster
than a hand-written C introsort (100 ms). This directory finds out why, with
hardware counters.

Same machine and input as the main benchmark (1,000,000 `u32`, xorshift32 seed
2463534242). Every variant printed the same checksum (886730934) in every run.

## Result

Timing: sort only, median / min of 7 interleaved runs. Counters:
`perf stat -r 7 -e cycles:u,instructions:u,branches:u,branch-misses:u`, minus a
run that generates and verifies but does not sort (`none`). M = million; since
N = 1M, "M misses" is also misses per element.

| variant | median ms | min ms | Mcycles | Minstr | IPC | M misses | peak RSS |
|---|---:|---:|---:|---:|---:|---:|---:|
| C `qsort` (glibc 2.42) | 159.0 | 153.8 | 415.6 | 525.7 | 1.27 | 9.94 | 9.0 MB |
| C merge sort shaped like glibc's, cmp via fn pointer | 129.8 | 122.2 | 362.5 | 405.2 | 1.12 | 9.90 | 9.0 MB |
| same merge sort, cmp inlined | 113.9 | 102.2 | 306.0 | 311.9 | 1.02 | 9.79 | 9.0 MB |
| C hand quicksort, cmp via fn pointer | 133.7 | 130.7 | 396.8 | 420.8 | 1.06 | 8.48 | 5.4 MB |
| C hand quicksort (`c/qs.c`) | 87.7 | 79.2 | 244.5 | 194.1 | 0.79 | 8.65 | 5.4 MB |
| C introsort (`c/sort.c`) | 83.3 | 80.0 | 230.2 | 179.5 | 0.78 | 8.44 | 5.4 MB |
| Rust hand quicksort (`rust/qs.rs`, unchecked) | 74.5 | 73.4 | 231.2 | 157.3 | 0.68 | 8.55 | 5.9 MB |
| **C hand quicksort + branchless partition** | **37.5** | **31.8** | **98.6** | 216.5 | 2.19 | **1.16** | 5.6 MB |
| Rust `sort_unstable_by`, cmp via opaque fn pointer | 81.0 | 64.1 | 189.2 | 441.3 | 2.33 | 0.53 | 5.9 MB |
| **Rust `sort_unstable` (ipnsort)** | **32.3** | **30.0** | **92.5** | 189.9 | 2.05 | **0.48** | 5.9 MB |
| Rust `sort` (driftsort, stable) | 50.9 | 39.3 | 117.7 | 214.5 | 1.82 | 0.97 | 9.7 MB |

Raw data: `results/timing_raw.csv`, `results/perf_*.csv`; summaries in
`results/timing_summary.txt` and `results/perf_summary.txt` (also the sorted-input
control); load averages in `results/*load*.txt` (6–7 during perf runs, 9–10
during timing, on 12 hardware threads — absolute times are a little below the
main table, ratios are the same).

## Findings

1. **Branch mispredictions are the main cause, not the language.** The hand
   quicksort and ipnsort execute about the same number of instructions
   (~190 M), but run at IPC 0.8 vs 2.05. The branchy sorts mispredict 8.5–10
   times per element on random data; ipnsort 0.5. At roughly 15 cycles per miss
   on Ivy Bridge (Agner Fog's manual; not measured here) that is about 80% of the
   cycle gap. Control: on already-sorted input the same hand quicksort drops from
   245 M to 19 M cycles.
2. **Rust `sort_unstable` is built to avoid those misses** (rustc 1.95.0,
   `library/core/src/slice/sort/`): a branchless Lomuto partition with cyclic
   permutation (`partition_lomuto_branchless_cyclic`), sorting networks with
   conditional moves for slices up to 32 (`small_sort_network`), and the
   comparison inlined by monomorphisation.
3. **C gets there too.** Replacing only the partition function of the C hand
   quicksort with a branchless one takes it from 87.7 to 37.5 ms, within ~15% of
   Rust. gcc 15 `-O2` compiles the loop to 9 instructions (`cmp` + `adc`); the
   only branch is the loop condition.
4. **glibc 2.42 `qsort` is a merge sort.** `__qsort_r` mallocs an n×size buffer
   (4 MB here — the extra RSS and 978 extra page faults) and runs
   `msort_with_tmp`. glibc switched to introsort in Oct 2023 (274a46c9,
   03bf8357) and reinstated the stable merge sort in Jan 2024 (709fbd3e) because
   programs depended on stability.
5. **The function pointer is a separate, smaller cost.** It adds 15–50 ms
   whatever the algorithm and does not change the miss count.

Not investigated: glibc's `qsort` executes ~120 M more instructions than the
merge sort here that mirrors it.

## Files

- `bench.c`: C variants (`none qsort msort_fp msort_inl hand hand_fp introsort branchless`).
  The merge sort is written to mirror the shape of glibc's `msort_with_tmp` for
  comparison; it is not glibc code. The branchless partition follows the
  technique of Bergdoll & Peters used in Rust's ipnsort.
- `bench.rs`: Rust variants (`none unstable unstable_fp stable hand`).
- `run.sh`: 7 interleaved timing rounds -> `results/timing_raw.csv`.

## Reproduce

```sh
mkdir -p bin
gcc -O2 -o bin/bench_c bench.c
rustc -C opt-level=3 -o bin/bench_rs bench.rs
bin/bench_c branchless random          # VARIANT [random|sorted]
perf stat -r 7 -e cycles:u,instructions:u,branches:u,branch-misses:u -- bin/bench_c hand random
GNU_TIME=$(command -v time) bash run.sh
```

`perf` worked without root with `perf_event_paranoid = 2` (user-space events only).

## Sources

- glibc 2.42 `stdlib/qsort.c`: https://sourceware.org/git/?p=glibc.git;a=blob;f=stdlib/qsort.c;hb=glibc-2.42
- glibc commit 709fbd3e (reinstate merge sort): https://sourceware.org/git/?p=glibc.git;a=commit;h=709fbd3ec3595f2d1076b4fec09a739327459288
- Rust 1.95.0 sort sources: https://github.com/rust-lang/rust/tree/1.95.0/library/core/src/slice/sort
- rust-lang/rust#124032 "Replace sort implementations": https://github.com/rust-lang/rust/pull/124032
- ipnsort write-up: https://github.com/Voultapher/sort-research-rs/blob/main/writeup/ipnsort_introduction/text.md
- Branchless Lomuto with cyclic permutation: https://github.com/Voultapher/sort-research-rs/blob/main/writeup/lomcyc_partition/text.md
- Edelkamp & Weiß, "BlockQuicksort", ESA 2016: https://arxiv.org/abs/1604.06697
- Agner Fog, microarchitecture manual: https://www.agner.org/optimize/microarchitecture.pdf
