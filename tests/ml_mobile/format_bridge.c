/* Minimal C11 ABI pin & size_t bridge for Pure-Alien format/plan harness (rt_format_core.aln)
 * across hosted x86-64, AArch64, and Wasm32. */
#include "ampk_internal.h"
#include "ampk_plan.h"
#include "harness_io.h"

_Static_assert(AMPK_PREFIX_BYTES == 1152u && AMPK_META_OFFSET == 640u &&
               AMPK_M_BUFFER_COUNT == 16u && AMPK_M_PROGRAM_COUNT == 24u && AMPK_M_VIEW_COUNT == 32u &&
               (AMPK_TENSORS_HEADER + AMPK_TENSOR_ENTRY * AMPK_TENSOR_COUNT_MAX +
                AMPK_SPAN_ENTRY * AMPK_SPAN_COUNT_MAX) == 1064976u &&
               (16u + 16u * AMPK_PROGRAM_COUNT_MAX + 32u * AMPK_VIEW_COUNT_MAX + 64u * AMPK_OP_COUNT_MAX) == 6291600u &&
               (16u + 32u * AMPK_BUFFER_COUNT_MAX + 8u * AMPK_ROLE_COUNT_MAX) == 33040u,
               "format/plan capacity and META offset ABI pin");
_Static_assert(sizeof(ampk_diag) == 16u && offsetof(ampk_diag, check) == 0u && offsetof(ampk_diag, where) == 8u &&
               sizeof(ampk_prefix_info) <= 1024u,
               "ampk_diag and ampk_prefix_info ABI pin");

#if defined(__wasm__)
_Alignas(16) static uint8_t g_fh_pre[1152u];
_Alignas(16) static uint8_t g_fh_ten[1064976u];
_Alignas(16) static uint8_t g_fh_plan[6291600u];
_Alignas(16) static uint8_t g_fh_mem[33040u];
static ampk_prefix_info g_fh_pi;
static ampk_diag g_fh_diag;
#endif

uint32_t fh_prefix_info_size(void);
uint32_t fh_diag_size(void);
void *fh_guarded(uint32_t bytes, int32_t lead);
void fh_guarded_free(void *ptr, uint32_t bytes, int32_t lead);
void *fh_alloc_untyped(int32_t slot, uint32_t bytes);
int64_t fh_read_file(const char *path, void *out_ptr8);
int32_t fh_plan_call(const void *plan, uint64_t pllen, const void *mem, uint64_t mlen,
                     const void *ten, uint64_t tlen, const void *pi, void *work, uint32_t r1_ws, void *diag);

uint32_t fh_prefix_info_size(void) { return (uint32_t)sizeof(ampk_prefix_info); }
uint32_t fh_diag_size(void) { return (uint32_t)sizeof(ampk_diag); }
void *fh_guarded(uint32_t bytes, int32_t lead) { return lead ? hx_guarded_lead(bytes) : hx_guarded(bytes); }
void fh_guarded_free(void *ptr, uint32_t bytes, int32_t lead) { hx_guarded_free(ptr, bytes, lead); }
void *fh_alloc_untyped(int32_t slot, uint32_t bytes) {
#if defined(__wasm__)
    if (slot == 0) return bytes <= sizeof g_fh_pre ? g_fh_pre : 0;
    if (slot == 1) return bytes <= sizeof g_fh_ten ? g_fh_ten : 0;
    if (slot == 2) return bytes <= sizeof g_fh_plan ? g_fh_plan : 0;
    if (slot == 3) return bytes <= sizeof g_fh_mem ? g_fh_mem : 0;
    if (slot == 5) {
        if (bytes != sizeof g_fh_pi) return 0;
        AMPK_MEMSET(&g_fh_pi, 0, sizeof g_fh_pi);
        return &g_fh_pi;
    }
    if (slot == 6) {
        if (bytes != sizeof g_fh_diag) return 0;
        AMPK_MEMSET(&g_fh_diag, 0, sizeof g_fh_diag);
        return &g_fh_diag;
    }
    return 0;
#else
    (void)slot;
    return hx_alloc_untyped(bytes);
#endif
}
int64_t fh_read_file(const char *path, void *out_ptr8) {
    char *p = 0; long n = hx_read_file(path, &p); *(void **)out_ptr8 = p; return (int64_t)n;
}
int32_t fh_plan_call(const void *plan, uint64_t pllen, const void *mem, uint64_t mlen,
                     const void *ten, uint64_t tlen, const void *pi, void *work, uint32_t r1_ws, void *diag) {
    if (!work) return AMPK_ERR_ARG;
    return ampk_validate_plan_full((const uint8_t *)plan, pllen, (const uint8_t *)mem, mlen, (const uint8_t *)ten,
                                   tlen, (const ampk_prefix_info *)pi, ((uint8_t *)work) + 1u, (size_t)r1_ws,
                                   (ampk_diag *)diag);
}
