// Hand-written quicksort (same algorithm in every language), 1,000,000 uint32.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define N 1000000u
#define SEED 2463534242u

static void swap(uint32_t *a, size_t i, size_t j) {
  uint32_t t = a[i]; a[i] = a[j]; a[j] = t;
}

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
    while (a[i] < p) i++;
    while (a[j] > p) j--;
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

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1e3 + ts.tv_nsec / 1e6;
}

int main(void) {
  uint32_t *a = malloc(N * sizeof *a);
  uint32_t x = SEED;
  for (size_t i = 0; i < N; i++) {
    x ^= x << 13; x ^= x >> 17; x ^= x << 5;
    a[i] = x;
  }
  double t0 = now_ms();
  quicksort(a, 0, N - 1);
  double t1 = now_ms();
  uint32_t h = 0; int ok = 1;
  for (size_t i = 0; i < N; i++) {
    h = h * 31u + a[i];
    if (i && a[i - 1] > a[i]) ok = 0;
  }
  printf("hand_c,%.3f,%u,%u,%u,%d\n", t1 - t0, h, a[0], a[N - 1], ok);
  free(a);
  return ok ? 0 : 1;
}
