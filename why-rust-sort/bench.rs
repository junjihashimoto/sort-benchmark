// Usage: bench_rs VARIANT [random|sorted]
//   none         generate + verify only (perf-counter baseline)
//   unstable     slice::sort_unstable (ipnsort), comparison inlined
//   unstable_fp  sort_unstable_by with the comparator behind an opaque fn pointer (like qsort)
//   stable       slice::sort (driftsort)
//   hand         hand-written quicksort from rust/qs.rs (unchecked variant)
use std::cmp::Ordering;
use std::hint::black_box;
use std::time::Instant;

const N: usize = 1_000_000;
const SEED: u32 = 2463534242;

#[inline(never)]
fn cmp_u32(a: &u32, b: &u32) -> Ordering { a.cmp(b) }

#[inline(always)]
fn get(a: &[u32], i: usize) -> u32 { unsafe { *a.get_unchecked(i) } }
#[inline(always)]
fn set(a: &mut [u32], i: usize, v: u32) { unsafe { *a.get_unchecked_mut(i) = v } }
#[inline(always)]
fn swap(a: &mut [u32], i: usize, j: usize) { let t = get(a, i); set(a, i, get(a, j)); set(a, j, t); }

fn insertion(a: &mut [u32], lo: usize, hi: usize) {
    for i in lo + 1..=hi {
        let v = get(a, i);
        let mut j = i;
        while j > lo && get(a, j - 1) > v { set(a, j, get(a, j - 1)); j -= 1; }
        set(a, j, v);
    }
}
fn partition(a: &mut [u32], p: u32, mut i: usize, mut j: usize) -> usize {
    loop {
        while get(a, i) < p { i += 1; }
        while get(a, j) > p { j -= 1; }
        if i >= j { return j; }
        swap(a, i, j);
        i += 1;
        j -= 1;
    }
}
fn quicksort(a: &mut [u32], lo: usize, hi: usize) {
    if hi - lo < 16 { insertion(a, lo, hi); return; }
    let mid = lo + (hi - lo) / 2;
    if get(a, mid) < get(a, lo) { swap(a, lo, mid); }
    if get(a, hi) < get(a, lo) { swap(a, lo, hi); }
    if get(a, hi) < get(a, mid) { swap(a, mid, hi); }
    let p = get(a, mid);
    let j = partition(a, p, lo, hi);
    if j - lo < hi - j { quicksort(a, lo, j); quicksort(a, j + 1, hi); }
    else { quicksort(a, j + 1, hi); quicksort(a, lo, j); }
}

fn main() {
    let v = std::env::args().nth(1).unwrap_or_else(|| "unstable".into());
    let input = std::env::args().nth(2).unwrap_or_else(|| "random".into());
    let mut x = SEED;
    let mut a: Vec<u32> = (0..N).map(|_| { x ^= x << 13; x ^= x >> 17; x ^= x << 5; x }).collect();
    if input == "sorted" { a.sort_unstable(); }
    let f: fn(&u32, &u32) -> Ordering = black_box(cmp_u32);

    let t0 = Instant::now();
    match v.as_str() {
        "none" => {}
        "unstable" => a.sort_unstable(),
        "unstable_fp" => a.sort_unstable_by(|p, q| f(p, q)),
        "stable" => a.sort(),
        "hand" => quicksort(&mut a, 0, N - 1),
        _ => panic!("unknown variant"),
    }
    let ms = t0.elapsed().as_secs_f64() * 1e3;
    let h = a.iter().fold(0u32, |h, &e| h.wrapping_mul(31).wrapping_add(e));
    let ok = v == "none" || a.windows(2).all(|w| w[0] <= w[1]);
    println!("rust_{},{},{:.3},{},{}", v, input, ms, h, ok as u8);
    std::process::exit(if ok { 0 } else { 1 });
}
