// Hand-written quicksort (same algorithm in every language), 1,000,000 u32.
// Usage: qs_rs checked|unchecked
use std::time::Instant;

const N: usize = 1_000_000;
const SEED: u32 = 2463534242;

// U = false: plain indexing (bounds-checked). U = true: get_unchecked.
#[inline(always)]
fn get<const U: bool>(a: &[u32], i: usize) -> u32 {
    if U { unsafe { *a.get_unchecked(i) } } else { a[i] }
}
#[inline(always)]
fn set<const U: bool>(a: &mut [u32], i: usize, v: u32) {
    if U { unsafe { *a.get_unchecked_mut(i) = v } } else { a[i] = v }
}
#[inline(always)]
fn swap<const U: bool>(a: &mut [u32], i: usize, j: usize) {
    let t = get::<U>(a, i);
    set::<U>(a, i, get::<U>(a, j));
    set::<U>(a, j, t);
}

fn insertion<const U: bool>(a: &mut [u32], lo: usize, hi: usize) {
    for i in lo + 1..=hi {
        let v = get::<U>(a, i);
        let mut j = i;
        while j > lo && get::<U>(a, j - 1) > v {
            set::<U>(a, j, get::<U>(a, j - 1));
            j -= 1;
        }
        set::<U>(a, j, v);
    }
}

fn partition<const U: bool>(a: &mut [u32], p: u32, mut i: usize, mut j: usize) -> usize {
    loop {
        while get::<U>(a, i) < p { i += 1; }
        while get::<U>(a, j) > p { j -= 1; }
        if i >= j { return j; }
        swap::<U>(a, i, j);
        i += 1;
        j -= 1;
    }
}

fn quicksort<const U: bool>(a: &mut [u32], lo: usize, hi: usize) {
    if hi - lo < 16 { insertion::<U>(a, lo, hi); return; }
    let mid = lo + (hi - lo) / 2;
    if get::<U>(a, mid) < get::<U>(a, lo) { swap::<U>(a, lo, mid); }
    if get::<U>(a, hi) < get::<U>(a, lo) { swap::<U>(a, lo, hi); }
    if get::<U>(a, hi) < get::<U>(a, mid) { swap::<U>(a, mid, hi); }
    let p = get::<U>(a, mid);
    let j = partition::<U>(a, p, lo, hi);
    if j - lo < hi - j { quicksort::<U>(a, lo, j); quicksort::<U>(a, j + 1, hi); }
    else { quicksort::<U>(a, j + 1, hi); quicksort::<U>(a, lo, j); }
}

fn main() {
    let v = std::env::args().nth(1).unwrap_or_else(|| "checked".into());
    let mut x = SEED;
    let mut a: Vec<u32> = (0..N)
        .map(|_| { x ^= x << 13; x ^= x >> 17; x ^= x << 5; x })
        .collect();
    let t0 = Instant::now();
    match v.as_str() {
        "checked" => quicksort::<false>(&mut a, 0, N - 1),
        "unchecked" => quicksort::<true>(&mut a, 0, N - 1),
        _ => panic!("unknown variant"),
    }
    let ms = t0.elapsed().as_secs_f64() * 1e3;
    let h = a.iter().fold(0u32, |h, &e| h.wrapping_mul(31).wrapping_add(e));
    let ok = a.windows(2).all(|w| w[0] <= w[1]);
    println!("hand_rust_{},{:.3},{},{},{},{}", v, ms, h, a[0], a[N - 1], ok as u8);
    std::process::exit(if ok { 0 } else { 1 });
}
