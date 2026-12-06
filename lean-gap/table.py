"""Sort-only counters (run minus its no-sort run), in millions."""
import os, sys

D = sys.argv[1]

def read(name):
    out = {}
    for line in open(os.path.join(D, name + ".csv")):
        f = line.strip().split(",")
        if len(f) > 2 and f[0] and f[0][0].isdigit():
            out[f[2].split(":")[0]] = float(f[0])
    return out

rows = [("c", "c_nosort"),
        ("lean_nat", "lean_nosort"), ("lean_usize", "lean_nosort"), ("lean_usize_fast", "lean_nosort"),
        ("lean_proved", "lean_nosort"), ("lean_boxed_raw", "lean_nosort"),
        ("lean_unboxed", "lean_unboxed_nosort"), ("lean_unboxed_readchk", "lean_unboxed_nosort"),
        ("lean_unboxed_writechk", "lean_unboxed_nosort"), ("lean_unboxed_excl", "lean_unboxed_nosort"), ("lean_unboxed_proved", "lean_unboxed_nosort"),
        ("lean_unboxed_raw", "lean_unboxed_nosort")]
print(f"{'variant':24s} {'cycles':>8s} {'instr':>8s} {'branches':>9s} {'b-miss':>8s} {'IPC':>5s}")
for v, base in rows:
    a, b = read(v), read(base)
    d = {k: (a[k] - b[k]) / 1e6 for k in a}
    print(f"{v:24s} {d['cycles']:8.1f} {d['instructions']:8.1f} {d['branches']:9.1f} {d['branch-misses']:8.2f} {d['instructions'] / d['cycles']:5.2f}")
