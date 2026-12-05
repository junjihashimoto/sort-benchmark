// Experiments: why is Rust sort_unstable faster than C qsort / hand-written quicksort?
// Usage: bench VARIANT [random|sorted]
//   none          generate + verify only (baseline for perf counters)
//   qsort         glibc qsort, comparator via function pointer
//   msort_fp      top-down merge sort written to mirror the shape of glibc 2.42's
//                 msort_with_tmp (u32 case; not glibc code), comparator via function pointer
//   msort_inl     same merge sort, comparison inlined (a <= b)
//   hand          hand-written quicksort from c/qs.c (Hoare, branchy)
//   hand_fp       same quicksort, every comparison through a function pointer
//   introsort     c/sort.c introsort
//   branchless    hand quicksort, partition replaced by branchless Lomuto with cyclic
//                 permutation (the technique used by Rust's ipnsort, Bergdoll & Peters)
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define N 1000000u
#define SEED 2463534242u

typedef int (*cmp_fn)(const void *, const void *);

static int cmp_u32(const void *a, const void *b) {
  uint32_t x = *(const uint32_t *)a, y = *(const uint32_t *)b;
  return (x > y) - (x < y);
}

/* ---------- merge sort shaped like glibc 2.42 msort_with_tmp (SWAP_WORDS_32 path) ---------- */
#define MSORT(NAME, LE)                                                        \
  static void NAME(uint32_t *b, size_t n, uint32_t *t, cmp_fn cmp) {           \
    if (n <= 1) return;                                                        \
    size_t n1 = n / 2, n2 = n - n1;                                            \
    uint32_t *b1 = b, *b2 = b + n1;                                            \
    NAME(b1, n1, t, cmp);                                                      \
    NAME(b2, n2, t, cmp);                                                      \
    uint32_t *tmp = t;                                                         \
    while (n1 > 0 && n2 > 0) {                                                 \
      if (LE) { *tmp = *b1++; --n1; }                                          \
      else    { *tmp = *b2++; --n2; }                                          \
      tmp++;                                                                   \
    }                                                                          \
    if (n1 > 0) memcpy(tmp, b1, n1 * 4);                                       \
    memcpy(b, t, (n - n2) * 4);                                                \
  }
MSORT(msort_fp, cmp(b1, b2) <= 0)
MSORT(msort_inl, *b1 <= *b2)

/* ---------- hand-written quicksort (c/qs.c) ---------- */
static void swap(uint32_t *a, size_t i, size_t j) { uint32_t t = a[i]; a[i] = a[j]; a[j] = t; }

static void insertion(uint32_t *a, size_t lo, size_t hi) {
  for (size_t i = lo + 1; i <= hi; i++) {
    uint32_t v = a[i];
    size_t j = i;
    while (j > lo && a[j - 1] > v) { a[j] = a[j - 1]; j--; }
    a[j] = v;
  }
}

static size_t partition(uint32_t *a, uint32_t p, size_t i, size_t j) {
  for (;;) {
    while (a[i] < p) i++;            /* data-dependent branch */
    while (a[j] > p) j--;            /* data-dependent branch */
    if (i >= j) return j;
    swap(a, i, j);
    i++; j--;
  }
}

static void quicksort(uint32_t *a, size_t lo, size_t hi) {
  if (hi - lo < 16) { insertion(a, lo, hi); return; }
  size_t mid = lo + (hi - lo) / 2;
  if (a[mid] < a[lo]) swap(a, lo, mid);
  if (a[hi] < a[lo]) swap(a, lo, hi);
  if (a[hi] < a[mid]) swap(a, mid, hi);
  uint32_t p = a[mid];
  size_t j = partition(a, p, lo, hi);
  if (j - lo < hi - j) { quicksort(a, lo, j); quicksort(a, j + 1, hi); }
  else                 { quicksort(a, j + 1, hi); quicksort(a, lo, j); }
}

/* ---------- same quicksort, comparisons through a function pointer ---------- */
#define LT(x, y) (cmp(&(x), &(y)) < 0)
#define GT(x, y) (cmp(&(x), &(y)) > 0)
static void insertion_fp(uint32_t *a, size_t lo, size_t hi, cmp_fn cmp) {
  for (size_t i = lo + 1; i <= hi; i++) {
    uint32_t v = a[i];
    size_t j = i;
    while (j > lo && GT(a[j - 1], v)) { a[j] = a[j - 1]; j--; }
    a[j] = v;
  }
}
static size_t partition_fp(uint32_t *a, uint32_t p, size_t i, size_t j, cmp_fn cmp) {
  for (;;) {
    while (LT(a[i], p)) i++;
    while (GT(a[j], p)) j--;
    if (i >= j) return j;
    swap(a, i, j);
    i++; j--;
  }
}
/* noipa: forbid GCC from propagating the constant comparator and inlining it */
__attribute__((noipa)) static void quicksort_fp(uint32_t *a, size_t lo, size_t hi, cmp_fn cmp) {
  if (hi - lo < 16) { insertion_fp(a, lo, hi, cmp); return; }
  size_t mid = lo + (hi - lo) / 2;
  if (LT(a[mid], a[lo])) swap(a, lo, mid);
  if (LT(a[hi], a[lo])) swap(a, lo, hi);
  if (LT(a[hi], a[mid])) swap(a, mid, hi);
  uint32_t p = a[mid];
  size_t j = partition_fp(a, p, lo, hi, cmp);
  if (j - lo < hi - j) { quicksort_fp(a, lo, j, cmp); quicksort_fp(a, j + 1, hi, cmp); }
  else                 { quicksort_fp(a, j + 1, hi, cmp); quicksort_fp(a, lo, j, cmp); }
}

/* ---------- introsort (c/sort.c) ---------- */
static void ins(uint32_t *a, size_t n) {
  for (size_t i = 1; i < n; i++) {
    uint32_t v = a[i]; size_t j = i;
    while (j > 0 && a[j - 1] > v) { a[j] = a[j - 1]; j--; }
    a[j] = v;
  }
}
static void sift_down(uint32_t *a, size_t i, size_t n) {
  uint32_t v = a[i];
  for (;;) {
    size_t c = 2 * i + 1;
    if (c >= n) break;
    if (c + 1 < n && a[c + 1] > a[c]) c++;
    if (a[c] <= v) break;
    a[i] = a[c]; i = c;
  }
  a[i] = v;
}
static void heapsort_u32(uint32_t *a, size_t n) {
  for (size_t i = n / 2; i-- > 0;) sift_down(a, i, n);
  for (size_t e = n; e-- > 1;) { uint32_t t = a[0]; a[0] = a[e]; a[e] = t; sift_down(a, 0, e); }
}
static inline void swp(uint32_t *x, uint32_t *y) { uint32_t t = *x; *x = *y; *y = t; }
static void intro(uint32_t *a, size_t n, int depth) {
  while (n > 16) {
    if (depth-- == 0) { heapsort_u32(a, n); return; }
    size_t m = n / 2;
    if (a[m] < a[0]) swp(&a[m], &a[0]);
    if (a[n - 1] < a[0]) swp(&a[n - 1], &a[0]);
    if (a[n - 1] < a[m]) swp(&a[n - 1], &a[m]);
    uint32_t p = a[m];
    size_t i = 0, j = n - 1;
    for (;;) {
      while (a[i] < p) i++;
      while (a[j] > p) j--;
      if (i >= j) break;
      swp(&a[i], &a[j]); i++; j--;
    }
    size_t left = j + 1;
    if (left < n - left) { intro(a, left, depth); a += left; n -= left; }
    else { intro(a + left, n - left, depth); n = left; }
  }
  ins(a, n);
}
static void introsort(uint32_t *a, size_t n) {
  int d = 0;
  for (size_t k = n; k > 1; k >>= 1) d++;
  intro(a, n, 2 * d);
}

/* ---------- branchless Lomuto partition with cyclic permutation ----------
 * C port of partition_lomuto_branchless_cyclic (Rust 1.95 core::slice::sort::unstable::quicksort).
 * v[0..len) are the elements to partition (pivot already removed). Returns #elements < pivot,
 * which end up in v[0..num_lt). The only branch in the loop is the loop condition itself. */
static size_t partition_branchless(uint32_t *v, size_t len, uint32_t pivot) {
  if (len == 0) return 0;
  uint32_t gap_val = v[0];        /* v[0] is lifted out, leaving a "gap" */
  uint32_t *gap = v;
  size_t lt = 0;
  for (uint32_t *r = v + 1; r < v + len; r++) {
    uint32_t x = *r;
    *gap = v[lt];                 /* fill the gap with the first >= element  */
    v[lt] = x;                    /* tentatively place x at the boundary     */
    gap = r;                      /* x's old slot is the new gap             */
    lt += (x < pivot);            /* advance the boundary iff x < pivot: no branch */
  }
  *gap = v[lt];                   /* finally put the lifted element back */
  v[lt] = gap_val;
  lt += (gap_val < pivot);
  return lt;
}

static void quicksort_bl(uint32_t *a, size_t n) {
  while (n > 16) {
    size_t mid = n / 2, hi = n - 1;
    if (a[mid] < a[0]) swap(a, 0, mid);       /* same median-of-3 as the hand quicksort */
    if (a[hi] < a[0]) swap(a, 0, hi);
    if (a[hi] < a[mid]) swap(a, mid, hi);
    swap(a, 0, mid);                          /* pivot to the front */
    size_t lt = partition_branchless(a + 1, n - 1, a[0]);
    swap(a, 0, lt);                           /* pivot between the two halves */
    /* recurse into the smaller side, loop on the larger */
    if (lt < n - lt - 1) { quicksort_bl(a, lt); a += lt + 1; n -= lt + 1; }
    else { quicksort_bl(a + lt + 1, n - lt - 1); n = lt; }
  }
  if (n > 1) insertion(a, 0, n - 1);
}

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1e3 + ts.tv_nsec / 1e6;
}

int main(int argc, char **argv) {
  const char *v = argc > 1 ? argv[1] : "qsort";
  const char *input = argc > 2 ? argv[2] : "random";
  uint32_t *a = malloc(N * sizeof *a);
  uint32_t x = SEED;
  for (size_t i = 0; i < N; i++) { x ^= x << 13; x ^= x >> 17; x ^= x << 5; a[i] = x; }
  if (strcmp(input, "sorted") == 0) qsort(a, N, sizeof *a, cmp_u32);
  cmp_fn cmp = cmp_u32;

  double t0 = now_ms();
  if (!strcmp(v, "none")) {}
  else if (!strcmp(v, "qsort")) qsort(a, N, sizeof *a, cmp);
  else if (!strcmp(v, "msort_fp") || !strcmp(v, "msort_inl")) {
    uint32_t *t = malloc(N * sizeof *t);       /* glibc mallocs n*size bytes too */
    if (v[6] == 'f') msort_fp(a, N, t, cmp); else msort_inl(a, N, t, cmp);
    free(t);
  }
  else if (!strcmp(v, "hand")) quicksort(a, 0, N - 1);
  else if (!strcmp(v, "hand_fp")) quicksort_fp(a, 0, N - 1, cmp);
  else if (!strcmp(v, "introsort")) introsort(a, N);
  else if (!strcmp(v, "branchless")) quicksort_bl(a, N);
  else { fprintf(stderr, "unknown variant\n"); return 2; }
  double t1 = now_ms();

  uint32_t h = 0; int ok = 1;
  for (size_t i = 0; i < N; i++) { h = h * 31u + a[i]; if (i && a[i - 1] > a[i]) ok = 0; }
  if (!strcmp(v, "none")) ok = 1;
  printf("c_%s,%s,%.3f,%u,%d\n", v, input, t1 - t0, h, ok);
  free(a);
  return ok ? 0 : 1;
}
