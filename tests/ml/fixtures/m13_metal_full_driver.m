/* Razor-thin C11 / Objective-C boundary of the Pure-Alien full Metal driver
 * (tests/ml/fixtures/m13_metal_full_driver.aln): fixed-arity C-ABI pass-throughs to the 18-kernel
 * ext/ml/rt_metal_ops.{h,m} API (header stubs on non-Apple hosts) and the static-inline AArch64 NEON/SDOT
 * CPU kernels of ext/ml/rt_neon_ops.h. Every reference, tolerance, check, benchmark and the MSL dump live
 * in the Alien driver; structs cross the boundary only as scalars, so Alien never assumes a layout.
 *   macOS:  clang -fobjc-arc ... -c tests/ml/fixtures/m13_metal_full_driver.m, linked with ext/ml/rt_metal_ops.m,
 *           the alien --target aarch64-apple-darwin driver object, -framework Metal -framework Foundation -lm
 *   Linux:  cc -x c -std=c11 -O2 -Wall -Wextra -Werror -I. -Iext/ml -c tests/ml/fixtures/m13_metal_full_driver.m
 * Build and run: tests/ml/m13_aarch64_neon_metal_test.aln. */

#if !defined(__APPLE__) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "ext/ml/rt_metal_ops.h"
#include "ext/ml/rt_neon_ops.h"

_Static_assert(sizeof(RtMetalStatus) == 4 && sizeof(RtMetalIdKind) == 4 && sizeof(bool) == 1, "enum / bool ABI");
_Static_assert(RT_METAL_KERNEL_COUNT == 18, "kernel count mirrored in the Alien driver");

typedef RtMetalCtx C;

/* Lifecycle, diagnostics and the embedded MSL library. */
int32_t m13mt_available(void) { return rt_metal_is_available() ? 1 : 0; }
int32_t m13mt_init(C **o, char *e, uint64_t n) { return rt_metal_init(o, e, (size_t)n); }
void m13mt_destroy(C *c) { rt_metal_destroy(c); }
const char *m13mt_last_error(const C *c) { return rt_metal_last_error(c); }
uint64_t m13mt_active(const C *c) { return rt_metal_active_handles(c); }
int32_t m13mt_kernel_count(void) { return rt_metal_kernel_count(); }
const char *m13mt_msl(void) { return rt_metal_msl_source(); }

/* rt_metal_info flattened: out[0..8] = simdgroup_matrix, simdgroup_enabled, pool_hits, active_handles,
 * live_bytes, pool_cached_buffers, pool_cached_bytes, unified_memory, max_buffer_bytes; name[0..cap). */
int32_t m13mt_info(const C *c, uint64_t *out, char *name, uint64_t cap) {
    RtMetalInfo i;
    memset(&i, 0, sizeof(i));
    RtMetalStatus st = rt_metal_info(c, &i);
    const uint64_t v[9] = { i.simdgroup_matrix, i.simdgroup_enabled, i.pool_hits, i.active_handles, i.live_bytes,
                            i.pool_cached_buffers, i.pool_cached_bytes, i.unified_memory, i.max_buffer_bytes };
    memcpy(out, v, sizeof(v));
    if (cap > 0) {
        size_t n = strnlen(i.device_name, sizeof(i.device_name));
        n = n < cap - 1u ? n : (size_t)(cap - 1u);
        memcpy(name, i.device_name, n);
        name[n] = '\0';
    }
    return st;
}

/* Buffer pool and transfers. */
int32_t m13mt_alloc(C *c, uint64_t n, uint64_t *h) { return rt_metal_alloc(c, (size_t)n, h); }
int32_t m13mt_free(C *c, uint64_t h) { return rt_metal_free(c, h); }
int32_t m13mt_upload(C *c, uint64_t h, const void *s, uint64_t n) { return rt_metal_upload(c, h, s, (size_t)n); }
int32_t m13mt_download(C *c, uint64_t h, void *d, uint64_t n) { return rt_metal_download(c, h, d, (size_t)n); }
int32_t m13mt_pool_trim(C *c) { return rt_metal_pool_trim(c); }
int32_t m13mt_set_simdgroup(C *c, bool on) { return rt_metal_set_simdgroup(c, on); }
int32_t m13mt_simdgroup_active(const C *c) { return rt_metal_simdgroup_active(c) ? 1 : 0; }
int32_t m13mt_set_sdpa_split(C *c, uint32_t s) { return rt_metal_set_sdpa_split(c, s); }

/* The 18 compute kernels. */
int32_t m13mt_gemm(C *c, int32_t f16, uint64_t a, uint64_t b, uint64_t o, uint32_t m, uint32_t n, uint32_t k, bool ta,
                   bool tb) {
    return f16 ? rt_metal_gemm_f16(c, a, b, o, m, n, k, ta, tb) : rt_metal_gemm_f32(c, a, b, o, m, n, k, ta, tb);
}
int32_t m13mt_gemv(C *c, int32_t f16, uint64_t a, uint64_t b, uint64_t y, uint32_t n, uint32_t k, bool tb) {
    return f16 ? rt_metal_gemv_f16(c, a, b, y, n, k, tb) : rt_metal_gemv_f32(c, a, b, y, n, k, tb);
}
int32_t m13mt_q8(C *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t n, uint32_t k) {
    return rt_metal_q8_0_gemv(c, a, w, s, y, n, k);
}
int32_t m13mt_q4(C *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t n, uint32_t k, uint32_t g) {
    return rt_metal_q4_g32_gemv(c, a, w, s, y, n, k, g);
}
int32_t m13mt_rmsnorm(C *c, uint64_t x, uint64_t w, uint64_t y, uint32_t r, uint32_t d, float eps) {
    return rt_metal_rmsnorm_f32(c, x, w, y, r, d, eps);
}
int32_t m13mt_rope(C *c, uint64_t x, uint64_t cs, uint64_t sn, uint64_t y, uint32_t r, uint32_t s, uint32_t d,
                   uint32_t pos_off, bool bwd) {
    return rt_metal_rope_ex_f32(c, x, cs, sn, y, r, s, d, pos_off, bwd);
}
int32_t m13mt_rope_plain(C *c, uint64_t x, uint64_t cs, uint64_t sn, uint64_t y, uint32_t r, uint32_t s, uint32_t d,
                         bool bwd) {
    return rt_metal_rope_f32(c, x, cs, sn, y, r, s, d, bwd);
}
int32_t m13mt_softmax(C *c, uint64_t x, uint64_t y, uint32_t r, uint32_t d) { return rt_metal_softmax_f32(c, x, y, r, d); }
int32_t m13mt_sdpa(C *c, uint64_t q, uint64_t k, uint64_t v, uint64_t o, uint32_t b, uint32_t h, uint32_t hkv, uint32_t sq,
                   uint32_t sk, uint32_t skcap, uint32_t d, float scale, bool causal) {
    return skcap == 0 ? rt_metal_causal_sdpa_f32(c, q, k, v, o, b, h, hkv, sq, sk, d, scale, causal)
                      : rt_metal_sdpa_strided_f32(c, q, k, v, o, b, h, hkv, sq, sk, skcap, d, scale, causal);
}
int32_t m13mt_swiglu(C *c, uint64_t g, uint64_t u, uint64_t o, uint32_t n) { return rt_metal_swiglu_f32(c, g, u, o, n); }
int32_t m13mt_add(C *c, uint64_t a, uint64_t b, uint64_t o, uint32_t n) { return rt_metal_add_f32(c, a, b, o, n); }
int32_t m13mt_embed(C *c, uint64_t t, uint64_t ids, uint64_t o, uint32_t tn, uint32_t d, uint32_t v, int32_t kind) {
    return rt_metal_embed_f32(c, t, ids, o, tn, d, v, (RtMetalIdKind)kind);
}
int32_t m13mt_cast(C *c, int32_t to_f16, uint64_t x, uint64_t y, uint32_t n) {
    return to_f16 ? rt_metal_cast_f32_to_f16(c, x, y, n) : rt_metal_cast_f16_to_f32(c, x, y, n);
}

/* RtMetalCopy3D passed as scalars: rt_metal_copy3d_check (null_desc -> NULL) and the strided copy. */
static RtMetalCopy3D m13mt_c3(uint32_t n0, uint32_t n1, uint32_t n2, uint64_t so, uint64_t s0, uint64_t s1, uint64_t dof,
                              uint64_t d0, uint64_t d1) {
    RtMetalCopy3D c = { n0, n1, n2, so, s0, s1, dof, d0, d1 };
    return c;
}
int32_t m13mt_copy3d_check(int32_t null_desc, uint32_t n0, uint32_t n1, uint32_t n2, uint64_t so, uint64_t s0, uint64_t s1,
                           uint64_t dof, uint64_t d0, uint64_t d1, uint64_t src_elems, uint64_t dst_elems) {
    RtMetalCopy3D c = m13mt_c3(n0, n1, n2, so, s0, s1, dof, d0, d1);
    return rt_metal_copy3d_check(null_desc ? NULL : &c, src_elems, dst_elems);
}
int32_t m13mt_copy_strided(C *c, uint64_t hs, uint64_t hd, uint32_t n0, uint32_t n1, uint32_t n2, uint64_t so, uint64_t s0,
                           uint64_t s1, uint64_t dof, uint64_t d0, uint64_t d1) {
    RtMetalCopy3D d = m13mt_c3(n0, n1, n2, so, s0, s1, dof, d0, d1);
    return rt_metal_copy_strided_f32(c, hs, hd, &d);
}
int32_t m13mt_embed_ids_ok(const void *ids, uint32_t t, uint32_t v, int32_t kind) {
    return rt_metal_embed_ids_ok(ids, t, v, (RtMetalIdKind)kind) ? 1 : 0;
}

/* AArch64 NEON / SDOT CPU kernels (portable scalar fallbacks elsewhere). */
int32_t m13mt_neon_dotprod(void) { return rt_neon_has_dotprod() ? 1 : 0; }
void m13mt_neon_gemm(const float *a, const float *b, float *c, int64_t m, int64_t n, int64_t k, bool ta, bool tb) {
    rt_neon_gemm_f32(a, b, c, m, n, k, ta, tb);
}
void m13mt_neon_gemv(const float *a, const float *b, float *y, int64_t n, int64_t k, bool tb) {
    rt_neon_gemv_f32(a, b, y, n, k, tb);
}
void m13mt_neon_q8(const float *a, const int8_t *w, const float *s, float *y, int64_t n, int64_t k) {
    rt_neon_q8_0_gemv_f32(a, w, s, y, n, k);
}
void m13mt_neon_q4(const float *a, const uint8_t *w, const float *s, float *y, int64_t n, int64_t k, int64_t g) {
    rt_neon_q4_g32_gemv_f32(a, w, s, y, n, k, g);
}
void m13mt_neon_rmsnorm(const float *x, const float *w, float *y, int64_t r, int64_t d, float eps) {
    rt_neon_rmsnorm_f32(x, w, y, r, d, eps);
}
void m13mt_neon_rope(const float *x, const float *c, const float *s, float *y, int64_t r, int64_t sl, int64_t d, bool bwd) {
    rt_neon_rope_f32(x, c, s, y, r, sl, d, bwd);
}
void m13mt_neon_softmax(const float *x, float *y, int64_t r, int64_t d) { rt_neon_softmax_f32(x, y, r, d); }
void m13mt_neon_silu_mul(const float *g, const float *u, float *y, int64_t n) { rt_neon_silu_mul_f32(g, u, y, n); }
void m13mt_neon_attn_head(const float *q, const float *k, const float *v, const int32_t *bt, int64_t nkv, int64_t kvh,
                          int64_t block, int64_t d, int64_t kl, float scale, float *o) {
    rt_neon_paged_attn_head_f32(q, k, v, bt, nkv, kvh, block, d, kl, scale, o);
}
