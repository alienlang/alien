/* Hosted vision ABI pins and static inline workspace query for rt_vision_e2e.aln and rt_vision_diff.aln. */
#include "mlm_mini_env.h"

/* Compile-time LP64 ABI & enum pins verified against rt_vision_e2e.aln, rt_vision_diff.aln & rt_ffi_common.aln. */
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_NONFINITE == 5 &&
               AMPK_WEIGHTS_COPY == 0 && AMPK_ARCH_SIGLIP == 7u && AMPK_ARCH_CLIP == 8u && AMPK_POOL_PROBE == 2 &&
               AMPK_ROLE_EMBEDDING_OUT == 5 && sizeof(void *) == 8 && sizeof(size_t) == 8,
               "vision status, arch/pool, and role ABI pin");
_Static_assert(AMPK_VIS_MAX_EDGE == 4096u && AMPK_VIS_MAX_STRIDE == 1048576u && AMPK_ERR_MEMORY == 3,
               "vision resize ABI pin");
_Static_assert(AMPK_OP_LAYERNORM == 3 && AMPK_OP_GELU == 11 && AMPK_OP_IMAGE_NORM == 30 &&
               AMPK_OP_PATCH_EMBED == 31 && AMPK_OP_CLS_PREPEND == 32 && AMPK_OP_POOL == 33 &&
               AMPK_OP_L2_NORM == 34 && AMPK_OPF_QUANT_A8_32 == 1u && AMPK_OPF_BIAS == 4u,
               "vision diff opcodes/flags ABI pin");
_Static_assert(AMPK_M_MODEL_KIND == 0u && AMPK_M_ARCH == 4u && AMPK_M_EMBED == 44u && AMPK_M_HEADS == 52u &&
               AMPK_M_KV_HEADS == 56u && AMPK_M_HEAD_DIM == 60u && AMPK_M_T_SRC == 88u &&
               AMPK_M_IMAGE_SIZE == 96u && AMPK_M_EMBEDDING_OUT == 100u && AMPK_M_PATCH_SIZE == 156u,
               "vision META ABI pin");

uint64_t ampk_wb_vis_ws_size(uint32_t s);

uint64_t ampk_wb_vis_ws_size(uint32_t s) {
    ampk_vis_ws_layout wl;
    ampk_vis_ws(s, &wl);
    return wl.size;
}
