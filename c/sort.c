// Sort 1,000,000 uint32 values. Usage: sort_c qsort|introsort
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define N 1000000u
#define SEED 2463534242u

static uint32_t xs_state;
static uint32_t xorshift32(void) {
  uint32_t x = xs_state;
  x ^= x << 13;
  x ^= x >> 17;
  x ^= x << 5;
  return xs_state = x;
}

static int cmp_u32(const void *a, const void *b) {
  uint32_t x = *(const uint32_t *)a, y = *(const uint32_t *)b;
  return (x > y) - (x < y);
}

/* introsort: median-of-3 Hoare quicksort, heapsort fallback, insertion sort for small ranges */
static void insertion(uint32_t *a, size_t n) {
  for (size_t i = 1; i < n; i++) {
    uint32_t v = a[i];
    size_t j = i;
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
    a[i] = a[c];
    i = c;
  }
  a[i] = v;
}
static void heapsort_u32(uint32_t *a, size_t n) {
  for (size_t i = n / 2; i-- > 0;) sift_down(a, i, n);
  for (size_t e = n; e-- > 1;) {
    uint32_t t = a[0]; a[0] = a[e]; a[e] = t;
    sift_down(a, 0, e);
  }
}
static inline void swap_u32(uint32_t *x, uint32_t *y) { uint32_t t = *x; *x = *y; *y = t; }
static void intro(uint32_t *a, size_t n, int depth) {
  while (n > 16) {
    if (depth-- == 0) { heapsort_u32(a, n); return; }
    size_t m = n / 2;
    if (a[m] < a[0]) swap_u32(&a[m], &a[0]);
    if (a[n - 1] < a[0]) swap_u32(&a[n - 1], &a[0]);
    if (a[n - 1] < a[m]) swap_u32(&a[n - 1], &a[m]);
    uint32_t p = a[m];
    size_t i = 0, j = n - 1;
    for (;;) {
      while (a[i] < p) i++;
      while (a[j] > p) j--;
      if (i >= j) break;
      swap_u32(&a[i], &a[j]);
      i++; j--;
    }
    /* [0, j] and [j+1, n) ; recurse on smaller side */
    size_t left = j + 1;
    if (left < n - left) { intro(a, left, depth); a += left; n -= left; }
    else { intro(a + left, n - left, depth); n = left; }
  }
  insertion(a, n);
}
static void introsort(uint32_t *a, size_t n) {
  int d = 0;
  for (size_t k = n; k > 1; k >>= 1) d++;
  intro(a, n, 2 * d);
}

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1e3 + ts.tv_nsec / 1e6;
}

int main(int argc, char **argv) {
  const char *v = argc > 1 ? argv[1] : "qsort";
  uint32_t *a = malloc(N * sizeof *a);
  xs_state = SEED;
  for (size_t i = 0; i < N; i++) a[i] = xorshift32();

  double t0 = now_ms();
  if (strcmp(v, "qsort") == 0) qsort(a, N, sizeof *a, cmp_u32);
  else if (strcmp(v, "introsort") == 0) introsort(a, N);
  else { fprintf(stderr, "unknown variant\n"); return 2; }
  double t1 = now_ms();

  uint32_t h = 0; int ok = 1;
  for (size_t i = 0; i < N; i++) {
    h = h * 31u + a[i];
    if (i && a[i - 1] > a[i]) ok = 0;
  }
  printf("c_%s,%.3f,%u,%u,%u,%d\n", v, t1 - t0, h, a[0], a[N - 1], ok);
  free(a);
  return ok ? 0 : 1;
}
