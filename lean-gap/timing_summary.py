"""Median / min sort_ms and max RSS per variant from qs_unboxed_raw.csv."""
import csv, statistics, sys

rows = {}
bad = []
for r in csv.DictReader(open(sys.argv[1])):
    v = r["variant"]
    if r["sorted"] != "1" or r["checksum"] != "886730934":
        bad.append(r)
    rows.setdefault(v, []).append((float(r["sort_ms"]), int(r["maxrss_kb"])))
for v, xs in rows.items():
    t = [x[0] for x in xs]
    print(f"{v:28s} n={len(t)} median {statistics.median(t):7.1f} ms  min {min(t):7.1f} ms  maxrss {max(x[1] for x in xs) / 1024:5.1f} MB")
print("bad rows:", len(bad))
