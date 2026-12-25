/* C11 ABI pins and the Wasm32 staging arena for the Pure-Alien format/plan harness (rt_format_core.aln)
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
               sizeof(ampk_prefix_info) == 576u && sizeof(size_t) == sizeof(void *) && AMPK_ERR_ARG == 1,
               "ampk_diag, ampk_prefix_info and size_t ABI pin");

#if defined(__wasm__)
/* The prefix, TENSORS, PLAN and MEMPLAN bytes, then the two structs the validators store with their own types. */
typedef struct { _Alignas(16) uint8_t sec[7390768]; ampk_prefix_info pi; ampk_diag diag; } fh_arena;
_Static_assert(offsetof(fh_arena, pi) == 7390768u && offsetof(fh_arena, diag) == 7391344u, "fh_arena slices");
static fh_arena g_fh_wasm_arena;
void *fh_wasm_arena(void);
void *fh_wasm_arena(void) { return &g_fh_wasm_arena; }
#endif
