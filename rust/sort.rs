// Sort 1,000,000 u32 values. Usage: sort_rs unstable|stable
use std::time::Instant;

const N: usize = 1_000_000;
const SEED: u32 = 2463534242;

fn main() {
    let v = std::env::args().nth(1).unwrap_or_else(|| "unstable".into());
    let mut x = SEED;
    let mut a: Vec<u32> = (0..N)
        .map(|_| {
            x ^= x << 13;
            x ^= x >> 17;
            x ^= x << 5;
            x
        })
        .collect();

    let t0 = Instant::now();
    match v.as_str() {
        "unstable" => a.sort_unstable(),
        "stable" => a.sort(),
        _ => panic!("unknown variant"),
    }
    let ms = t0.elapsed().as_secs_f64() * 1e3;

    let h = a.iter().fold(0u32, |h, &e| h.wrapping_mul(31).wrapping_add(e));
    let ok = a.windows(2).all(|w| w[0] <= w[1]);
    let name = if v == "unstable" { "sort_unstable" } else { "sort" };
    println!("rust_{},{:.3},{},{},{},{}", name, ms, h, a[0], a[N - 1], ok as u8);
    std::process::exit(if ok { 0 } else { 1 });
}
