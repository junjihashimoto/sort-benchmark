/* (d) an unboxed UInt32 array: a Lean scalar array with 4-byte elements
 * (lean_alloc_sarray(4, ...)), like ByteArray/FloatArray but for UInt32.
 * Pure interface: `set` takes the array owned and writes in place when it
 * is the only reference (lean_is_exclusive), otherwise it copies first,
 * the same rule as Array.set. Out-of-range reads give 0, writes do
 * nothing (like the safe (b)). */
#include <lean/lean.h>
#include <string.h>

static inline size_t u32a_len(b_lean_obj_arg a) { return lean_sarray_size(a); }
static inline uint32_t *u32a_ptr(b_lean_obj_arg a) { return (uint32_t *)lean_sarray_cptr(a); }

static lean_object *u32a_copy(b_lean_obj_arg a) {
  size_t n = u32a_len(a);
  lean_object *r = lean_alloc_sarray(sizeof(uint32_t), n, n);
  memcpy(u32a_ptr(r), u32a_ptr(a), n * sizeof(uint32_t));
  return r;
}

LEAN_EXPORT lean_obj_res u32a_mk(size_t n) {
  lean_object *r = lean_alloc_sarray(sizeof(uint32_t), n, n);
  memset(u32a_ptr(r), 0, n * sizeof(uint32_t));
  return r;
}

LEAN_EXPORT size_t u32a_size(b_lean_obj_arg a) { return u32a_len(a); }

LEAN_EXPORT uint32_t u32a_get(b_lean_obj_arg a, size_t i) {
  return i < u32a_len(a) ? u32a_ptr(a)[i] : 0;
}

LEAN_EXPORT lean_obj_res u32a_set(lean_obj_arg a, size_t i, uint32_t v) {
  if (i >= u32a_len(a)) return a;
  if (!lean_is_exclusive(a)) {
    lean_object *r = u32a_copy(a);
    lean_dec_ref(a);
    a = r;
  }
  u32a_ptr(a)[i] = v;
  return a;
}

LEAN_EXPORT lean_obj_res u32a_swap(lean_obj_arg a, size_t i, size_t j) {
  size_t n = u32a_len(a);
  if (i >= n || j >= n) return a;
  if (!lean_is_exclusive(a)) {
    lean_object *r = u32a_copy(a);
    lean_dec_ref(a);
    a = r;
  }
  uint32_t *p = u32a_ptr(a), t = p[i];
  p[i] = p[j];
  p[j] = t;
  return a;
}
