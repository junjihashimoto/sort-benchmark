#!/usr/bin/env bash
# results/<in>.csv -> results/<out>.csv : variant, runs, median/min sort ms,
# median total s, median peak RSS MB, checksum/first/last/sorted.
# Usage: bash scripts/summarize.sh [raw summary]      (Appendix A, the default)
#        bash scripts/summarize.sh qs_raw qs_summary  (main benchmark)
. "$(dirname "$0")/env.sh"
IN=$ROOT/results/${1:-raw}.csv
OUT=$ROOT/results/${2:-summary}.csv
med() { sort -g | awk '{a[NR]=$1} END{ if (NR%2) print a[(NR+1)/2]; else print (a[NR/2]+a[NR/2+1])/2 }'; }
echo "variant,runs,median_sort_ms,min_sort_ms,median_total_s,median_maxrss_mb,checksum,first,last,sorted" > "$OUT"
for v in $(tail -n +2 "$IN" | cut -d, -f2 | awk '!seen[$0]++'); do
  rows=$(awk -F, -v v="$v" '$2==v' "$IN")
  n=$(echo "$rows" | wc -l)
  ms_med=$(echo "$rows" | cut -d, -f3 | med)
  ms_min=$(echo "$rows" | cut -d, -f3 | sort -g | head -1)
  tot=$(echo "$rows" | cut -d, -f8 | med)
  rss=$(echo "$rows" | cut -d, -f9 | med)
  ck=$(echo "$rows" | cut -d, -f4-7 | sort -u | tr '\n' ' ')
  printf '%s,%d,%.1f,%.1f,%.2f,%.1f,%s\n' "$v" "$n" "$ms_med" "$ms_min" "$tot" "$(awk -v r="$rss" 'BEGIN{print r/1024}')" "$(echo $ck)" >> "$OUT"
done
column -s, -t "$OUT"
