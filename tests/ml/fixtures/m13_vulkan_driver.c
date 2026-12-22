/* Razor-thin C11 boundary of the Pure-Alien M13 Vulkan driver (tests/ml/fixtures/m13_vulkan_driver.aln)
 * and the P10 driver (tests/multi_target/fixtures/p10_vulkan_shim.c includes this file).
 *
 * Exposes the static-inline SPIR-V registry, emitter and verifier of ext/ml/rt_vulkan_spirv.h as
 * fixed-arity C-ABI calls and pins the rt_vulkan_ops.h layouts the Alien side reads and writes. The
 * Alien driver calls the real rt_vulkan_* functions of ext/ml/rt_vulkan_ops.c directly; the SPIR-V
 * reference interpreter lives in tests/ml/fixtures/m13_vulkan_interp.aln.
 * Build: tests/ml/m13_vulkan_ml_test.aln (gcc and clang, -std=c11 -O2 -Wall -Wextra -Werror). */

#include "rt_vulkan_ops.h"
#define RT_SPV_EMIT_TEST_PROBES 1
#include "rt_vulkan_spirv.h"

_Static_assert(sizeof(RtVulkanStatus) == 4 && sizeof(RtVulkanIdKind) == 4 && sizeof(bool) == 1, "enum / bool ABI");
_Static_assert(offsetof(RtVulkanInfo, loader_path) == 256 && offsetof(RtVulkanInfo, api_version) == 384,
               "RtVulkanInfo name / version offsets");
_Static_assert(offsetof(RtVulkanInfo, device_type) == 396 && offsetof(RtVulkanInfo, live_bytes) == 424 &&
                   offsetof(RtVulkanInfo, dispatches) == 432 && sizeof(RtVulkanInfo) == 440,
               "RtVulkanInfo counters");
_Static_assert(offsetof(RtVulkanCopy3D, src_off) == 16 && offsetof(RtVulkanCopy3D, dst_off) == 40 &&
                   offsetof(RtVulkanCopy3D, dst_s1) == 56 && sizeof(RtVulkanCopy3D) == 64,
               "RtVulkanCopy3D layout");
_Static_assert(RT_SPV_MAGIC == 0x07230203u && RT_SPV_VERSION == 0x00010000u && RT_VULKAN_KERNEL_COUNT == 15,
               "SPIR-V header words / kernel count mirrored in Alien");

static RtSpvModule g_mod[RT_SPV_KERNEL_COUNT];
static RtSpvModule g_probe;

/* Kernel registry. */
int32_t m13vk_kcount(void) { return RT_SPV_KERNEL_COUNT; }
const char *m13vk_kname(int32_t k) { const RtSpvKernelInfo *i = rt_spv_kernel_info(k); return i ? i->name : NULL; }
uint32_t m13vk_knbind(int32_t k) { const RtSpvKernelInfo *i = rt_spv_kernel_info(k); return i ? i->nbind : 0u; }
uint32_t m13vk_kpcwords(int32_t k) { const RtSpvKernelInfo *i = rt_spv_kernel_info(k); return i ? i->pc_words : 0u; }

/* Emits kernel k into the module table; returns 1 on success. */
int32_t m13vk_emit(int32_t k) {
    if (!rt_spv_kernel_info(k)) return 0;
    rt_spv_module_free(&g_mod[k]);
    return rt_spv_emit_kernel(k, &g_mod[k]) ? 1 : 0;
}
const uint32_t *m13vk_words(int32_t k) { return rt_spv_kernel_info(k) ? g_mod[k].words : NULL; }
uint64_t m13vk_nwords(int32_t k) { return rt_spv_kernel_info(k) ? (uint64_t)g_mod[k].nwords : 0u; }

/* Builds interpreter probe module `kind` (0..3) into the probe slot; returns 1 on success. */
int32_t m13vk_probe(int32_t kind) {
    rt_spv_module_free(&g_probe);
#ifdef RT_SPV_HAVE_GENERATED
    return rt_spv_emit_probe(kind, &g_probe) ? 1 : 0;
#else
    (void)kind;
    return 0;
#endif
}
const uint32_t *m13vk_probe_words(void) { return g_probe.words; }
uint64_t m13vk_probe_nwords(void) { return (uint64_t)g_probe.nwords; }

/* Frees every emitted kernel and the probe module. */
void m13vk_free_all(void) {
    for (int k = 0; k < RT_SPV_KERNEL_COUNT; ++k) rt_spv_module_free(&g_mod[k]);
    rt_spv_module_free(&g_probe);
}

/* rt_spv_verify over n words at w; the message lands in err[0..cap). */
int32_t m13vk_verify(const void *w, uint64_t n, char *err, uint64_t cap) {
    return rt_spv_verify((const uint32_t *)w, (size_t)n, err, (size_t)cap);
}

/* Operand shape of opcode op: bit 1 = has result type, bit 0 = has result id. */
int32_t m13vk_op_shape(uint32_t op) {
    bool ht = false, hr = false;
    rt_spv_op_shape(op, &ht, &hr);
    return (ht ? 2 : 0) | (hr ? 1 : 0);
}

/* rt_vulkan_* pass-throughs (Alien extern-c cannot bind the reserved rt_ namespace directly). */
int32_t m13vk_init(RtVulkanCtx **o, char *e, uint64_t n) { return rt_vulkan_init(o, e, (size_t)n); }
int32_t m13vk_init_ex(RtVulkanCtx **o, const char *l, char *e, uint64_t n) { return rt_vulkan_init_ex(o, l, e, (size_t)n); }
void m13vk_destroy(RtVulkanCtx *c) { rt_vulkan_destroy(c); }
int32_t m13vk_info(const RtVulkanCtx *c, RtVulkanInfo *o) { return rt_vulkan_info(c, o); }
const char *m13vk_last_error(const RtVulkanCtx *c) { return rt_vulkan_last_error(c); }
uint64_t m13vk_active(const RtVulkanCtx *c) { return rt_vulkan_active_handles(c); }
const char *m13vk_vk_kname(int32_t k) { return rt_vulkan_kernel_name(k); }
int32_t m13vk_alloc(RtVulkanCtx *c, uint64_t n, uint64_t *h) { return rt_vulkan_alloc(c, (size_t)n, h); }
int32_t m13vk_free(RtVulkanCtx *c, uint64_t h) { return rt_vulkan_free(c, h); }
int32_t m13vk_upload(RtVulkanCtx *c, uint64_t h, const void *s, uint64_t n) { return rt_vulkan_upload(c, h, s, (size_t)n); }
int32_t m13vk_download(RtVulkanCtx *c, uint64_t h, void *d, uint64_t n) { return rt_vulkan_download(c, h, d, (size_t)n); }
int32_t m13vk_add(RtVulkanCtx *c, uint64_t a, uint64_t b, uint64_t o, uint32_t n) { return rt_vulkan_add_f32(c, a, b, o, n); }
int32_t m13vk_swiglu(RtVulkanCtx *c, uint64_t g, uint64_t u, uint64_t o, uint32_t n) {
    return rt_vulkan_swiglu_f32(c, g, u, o, n);
}
int32_t m13vk_rmsnorm(RtVulkanCtx *c, uint64_t x, uint64_t w, uint64_t y, uint32_t r, uint32_t d, float eps) {
    return rt_vulkan_rmsnorm_f32(c, x, w, y, r, d, eps);
}
int32_t m13vk_softmax(RtVulkanCtx *c, uint64_t x, uint64_t y, uint32_t r, uint32_t d) {
    return rt_vulkan_softmax_f32(c, x, y, r, d);
}
int32_t m13vk_rope(RtVulkanCtx *c, uint64_t x, uint64_t cs, uint64_t sn, uint64_t y, uint32_t r, uint32_t s, uint32_t d,
                   bool bwd) {
    return rt_vulkan_rope_f32(c, x, cs, sn, y, r, s, d, bwd);
}
int32_t m13vk_gemm(RtVulkanCtx *c, uint64_t a, uint64_t b, uint64_t o, uint32_t m, uint32_t n, uint32_t k, bool ta, bool tb) {
    return rt_vulkan_gemm_f32(c, a, b, o, m, n, k, ta, tb);
}
int32_t m13vk_gemv(RtVulkanCtx *c, uint64_t a, uint64_t b, uint64_t y, uint32_t n, uint32_t k, bool tb) {
    return rt_vulkan_gemv_f32(c, a, b, y, n, k, tb);
}
int32_t m13vk_q8(RtVulkanCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t n, uint32_t k) {
    return rt_vulkan_q8_0_gemv(c, a, w, s, y, n, k);
}
int32_t m13vk_cast_h(RtVulkanCtx *c, uint64_t x, uint64_t y, uint32_t n) { return rt_vulkan_cast_f32_to_f16(c, x, y, n); }
int32_t m13vk_cast_f(RtVulkanCtx *c, uint64_t x, uint64_t y, uint32_t n) { return rt_vulkan_cast_f16_to_f32(c, x, y, n); }
int32_t m13vk_copy3d(RtVulkanCtx *c, uint64_t s, uint64_t d, const RtVulkanCopy3D *p) {
    return rt_vulkan_copy_strided_f32(c, s, d, p);
}
int32_t m13vk_q4(RtVulkanCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t n, uint32_t k, uint32_t g) {
    return rt_vulkan_q4_g32_gemv(c, a, w, s, y, n, k, g);
}
int32_t m13vk_q4_gemm(RtVulkanCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t o, uint32_t m, uint32_t n, uint32_t k,
                      uint32_t g) {
    return rt_vulkan_q4_g32_gemm(c, a, w, s, o, m, n, k, g);
}
