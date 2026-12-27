/* C11 access to the static-inline SPIR-V registry, emitter and verifier of ext/ml/rt_vulkan_spirv.h, for the
 * Pure-Alien M13 Vulkan driver (tests/ml/fixtures/m13_vulkan_driver.aln) and the P10 driver
 * (tests/multi_target/fixtures/p10_vulkan_shim.c includes this file).
 *
 * That registry has no symbols of its own to call, which is all that keeps this file in C. It also pins the
 * rt_vulkan_ops.h layouts the Alien side reads and writes. The Alien driver resolves and calls the real
 * rt_vulkan_* functions of ext/ml/rt_vulkan_ops.c itself, from a table that ml_abi_check.aln compiles against
 * the header; the SPIR-V reference interpreter lives in tests/ml/fixtures/m13_vulkan_interp.aln.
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

/* The one rt_vulkan_* name the P10 driver still takes from here; the M13 driver resolves it itself. */
const char *m13vk_vk_kname(int32_t k) { return rt_vulkan_kernel_name(k); }
