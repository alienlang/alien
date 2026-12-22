/* tests/multi_target/fixtures/p10_vulkan_shim.c
 * Razor-thin C11 bridge exposing m13_vulkan_driver.c's SPIR-V interpreter, ext/ml/rt_vulkan_*.h,
 * and rt_neon_q4_g32_gemv_f32 to Pure-Alien p10_vulkan_llm_driver.aln. */
#define M13_VULKAN_DRIVER_NO_MAIN 1
#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#pragma GCC diagnostic ignored "-Wunused-variable"
#endif
#include "../../ml/fixtures/m13_vulkan_driver.c"
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

#include "rt_neon_ops.h"
#include "rt_vulkan_dispatch.h"

int32_t p10_spv_kcount(void) { return RT_SPV_KERNEL_COUNT; }
int32_t p10_vk_kcount(void) { return RT_VULKAN_KERNEL_COUNT; }
const char *p10_spv_kname(int32_t k) { const RtSpvKernelInfo *i = rt_spv_kernel_info(k); return i ? i->name : NULL; }
const char *p10_vk_kname(int32_t k) { return rt_vulkan_kernel_name(k); }
uint32_t p10_spv_klx(int32_t k) { const RtSpvKernelInfo *i = rt_spv_kernel_info(k); return i ? i->lx : 0u; }
uint32_t p10_spv_kly(int32_t k) { const RtSpvKernelInfo *i = rt_spv_kernel_info(k); return i ? i->ly : 0u; }
uint32_t p10_spv_knbind(int32_t k) { const RtSpvKernelInfo *i = rt_spv_kernel_info(k); return i ? i->nbind : 0u; }
int32_t p10_spv_emit(int32_t k) { return rt_spv_emit_kernel(k, &g_mod[k]) ? 1 : 0; }
void p10_spv_free_all(void) { for (int k = 0; k < RT_SPV_KERNEL_COUNT; ++k) rt_spv_module_free(&g_mod[k]); }
void *p10_spv_words(int32_t k) { return (void *)g_mod[k].words; }
uint64_t p10_spv_nwords(int32_t k) { return (uint64_t)g_mod[k].nwords; }
int32_t p10_spv_verify_buf(const void *w, uint64_t nw) {
  char err[160]; return rt_spv_verify((const uint32_t *)w, (size_t)nw, err, sizeof(err));
}
int32_t p10_spv_op_shape(uint32_t op) {
  bool ht = false, hr = false; rt_spv_op_shape(op, &ht, &hr); return (ht ? 2 : 0) | (hr ? 1 : 0);
}
void p10_set_gcap(uint32_t c) { g_group_cap = c; }
int32_t p10_interp(int32_t k, void *p0, uint64_t s0, void *p1, uint64_t s1, void *p2, uint64_t s2,
                   void *p3, uint64_t s3, const void *pc, uint64_t ngrp) {
  IBind b[4] = { { p0, (size_t)s0 }, { p1, (size_t)s1 }, { p2, (size_t)s2 }, { p3, (size_t)s3 } };
  return interp_kernel(k, b, (const uint32_t *)pc, groups_for((size_t)ngrp), 1);
}
void p10_neon_q4(const void *a, const void *w, const void *s, void *y, uint32_t n, uint32_t k, uint32_t gs) {
  rt_neon_q4_g32_gemv_f32((const float *)a, (const uint8_t *)w, (const float *)s, (float *)y, n, k, gs);
}

int32_t p10_vk_init(const char *loader) {
  char err[256]; g_ctx = (RtVulkanCtx *)(uintptr_t)1u;
  return (int32_t)rt_vulkan_init_ex(&g_ctx, loader, err, sizeof(err));
}
int32_t p10_vk_ctx_is_null(void) { return g_ctx == NULL ? 1 : 0; }
void p10_vk_destroy(void) { if (g_ctx) { rt_vulkan_destroy(g_ctx); g_ctx = NULL; } }
const char *p10_vk_lasterr(void) { return g_ctx ? rt_vulkan_last_error(g_ctx) : ""; }
uint64_t p10_vk_active(void) { return g_ctx ? rt_vulkan_active_handles(g_ctx) : 0; }
int32_t p10_vk_info_ok(void) {
  RtVulkanInfo info;
  return (rt_vulkan_info(g_ctx, &info) == RT_VULKAN_OK && info.live_bytes == 0 && info.dispatches > 0) ? 1 : 0;
}
uint64_t p10_vk_alloc_up(const void *src, uint64_t bytes) {
  uint64_t h = 0;
  if (rt_vulkan_alloc(g_ctx, bytes ? (size_t)bytes : 1u, &h) != RT_VULKAN_OK) return 0;
  if (src && bytes && rt_vulkan_upload(g_ctx, h, src, (size_t)bytes) != RT_VULKAN_OK) { rt_vulkan_free(g_ctx, h); return 0; }
  return h;
}
int32_t p10_vk_up(uint64_t h, const void *src, uint64_t bytes) { return (int32_t)rt_vulkan_upload(g_ctx, h, src, (size_t)bytes); }
int32_t p10_vk_down(uint64_t h, void *dst, uint64_t bytes) { return (int32_t)rt_vulkan_download(g_ctx, h, dst, (size_t)bytes); }
void p10_vk_free(uint64_t h) { if (h) rt_vulkan_free(g_ctx, h); }
int32_t p10_vk_embed(int32_t null_ctx, uint64_t h0, uint64_t h1, uint64_t h2, uint32_t t, uint32_t d, uint32_t v, int32_t kind) {
  return (int32_t)rt_vulkan_embed_f32(null_ctx ? NULL : g_ctx, h0, h1, h2, t, d, v, (RtVulkanIdKind)kind);
}
int32_t p10_vk_q4(int32_t null_ctx, uint64_t h0, uint64_t h1, uint64_t h2, uint64_t h3, uint32_t n, uint32_t k, uint32_t gs) {
  return (int32_t)rt_vulkan_q4_g32_gemv(null_ctx ? NULL : g_ctx, h0, h1, h2, h3, n, k, gs);
}
int32_t p10_vk_sdpa(int32_t null_ctx, uint64_t h0, uint64_t h1, uint64_t h2, uint64_t h3,
                    uint32_t b, uint32_t h, uint32_t hkv, uint32_t sq, uint32_t sk, uint32_t cap,
                    uint32_t d, double scale, int32_t causal) {
  return (int32_t)rt_vulkan_sdpa_f32(null_ctx ? NULL : g_ctx, h0, h1, h2, h3, b, h, hkv, sq, sk, cap, d, (float)scale, causal != 0);
}
int32_t p10_vk_ids_ok(const void *p, uint32_t n, uint32_t v, int32_t kind) {
  return rt_vulkan_embed_ids_ok(p, n, v, (RtVulkanIdKind)kind) ? 1 : 0;
}
int32_t p10_vk_run_job_null(void) { return (int32_t)rt_vulkan_run_job(NULL, NULL); }
int32_t p10_vk_run_job_3(int32_t op, void *i0, uint64_t s0, void *i1, uint64_t s1, void *i2, uint64_t s2,
                         void *out, uint64_t so, const void *dims, double scale) {
  const uint32_t *dm = (const uint32_t *)dims;
  RtVulkanJob j = { .op = (RtVulkanOp)op,
                    .in = { { i0, (size_t)s0, i0 != NULL }, { i1, (size_t)s1, i1 != NULL }, { i2, (size_t)s2, i2 != NULL } },
                    .out = out, .out_bytes = (size_t)so, .m = dm[0], .n = dm[1], .k = dm[2], .g = dm[3],
                    .tb = (dm[4] != 0), .b = dm[5], .h = dm[6], .h_kv = dm[7], .kv_cap = dm[8], .scale = (float)scale };
  return (int32_t)rt_vulkan_run_job(g_ctx, &j);
}
