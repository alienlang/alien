/* Wave 6 vision (SigLIP + CLIP) hosted white-box bridge for pure-Alien
 * tests/ml_mobile/rt_vision_e2e.aln + rt_vision_diff.aln
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.4 and 10.2).
 * Provides minimal op/resize bridges and compile-time LP64 _Static_assert pins; all embedding
 * inspection and interposer checks live in Pure Alien + shared mlm_mini_env.h. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_rt_internal.h"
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
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8 &&
               sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_err and ampk_open_opts ABI pin");

int32_t ampk_wb_vis_exec_op(void *vp);
uint64_t ampk_wb_vis_ws_size(uint32_t s);

int32_t ampk_wb_vis_exec_op(void *vp) {
    mini_env *e = (mini_env *)vp;
    if (!e || !e->m.plan_sec) return AMPK_ERR_ARG;
    e->m.image_first_op = 0u;
    e->m.image_op_count = 1u;
    return ampk_exec_image_encode(&e->m);
}

uint64_t ampk_wb_vis_ws_size(uint32_t s) {
    ampk_vis_ws_layout wl;
    ampk_vis_ws(s, &wl);
    return wl.size;
}
