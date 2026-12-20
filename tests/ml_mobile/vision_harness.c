/* Wave 6 vision (SigLIP + CLIP) hosted white-box bridge for pure-Alien
 * tests/ml_mobile/rt_vision_e2e.aln + rt_vision_diff.aln
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.4 and 10.2).
 * Provides minimal white-box getters, mini_env op executors, and LP64 _Static_assert pins.
 * Freestanding AArch64 E2E runs via rt_vision_a64.aln + mlm_a64_bridge.c. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_rt_internal.h"
#include "mlm_mini_env.h"

/* Compile-time LP64 ABI & enum pins verified against rt_vision_e2e.aln, rt_vision_diff.aln & rt_ffi_common.aln. */
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_NONFINITE == 5,
               "ampk status enum ABI pin");
_Static_assert(AMPK_WEIGHTS_COPY == 0 && AMPK_VIS_MAX_EDGE == 4096u && AMPK_VIS_MAX_STRIDE == 1048576u &&
               AMPK_ARCH_SIGLIP == 7u && AMPK_ARCH_CLIP == 8u && AMPK_POOL_PROBE == 2 &&
               sizeof(void *) == 8 && sizeof(size_t) == 8, "vision ABI, arch/pool, and image limit pin");
_Static_assert(AMPK_OP_LAYERNORM == 3 && AMPK_OP_GELU == 11 && AMPK_OP_IMAGE_NORM == 30 &&
               AMPK_OP_PATCH_EMBED == 31 && AMPK_OP_CLS_PREPEND == 32 && AMPK_OP_POOL == 33 &&
               AMPK_OP_L2_NORM == 34 && AMPK_OPF_QUANT_A8_32 == 1u && AMPK_OPF_BIAS == 4u,
               "vision diff opcodes/flags ABI pin");
_Static_assert(AMPK_M_MODEL_KIND == 0u && AMPK_M_ARCH == 4u && AMPK_M_EMBED == 44u && AMPK_M_HEADS == 52u &&
               AMPK_M_KV_HEADS == 56u && AMPK_M_HEAD_DIM == 60u && AMPK_M_T_SRC == 88u &&
               AMPK_M_IMAGE_SIZE == 96u && AMPK_M_EMBEDDING_OUT == 100u && AMPK_M_PATCH_SIZE == 156u,
               "vision META ABI pin");
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8,
               "ampk_err ABI");
_Static_assert(sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_open_opts ABI");

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

uint32_t ampk_wb_vis_image_size(const ampk_model *m) {
    return m ? ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE) : 0u;
}

int ampk_wb_vis_emb_zero(const ampk_model *m) {
    if (!m || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]) return 0;
    const float *eo = (const float *)(const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT];
    uint32_t n = ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT);
    if (n == 0u) return 0;
    for (uint32_t i = 0u; i < n; i++) {
        if (ampk_f32_bits(eo[i]) != 0u) return 0;
    }
    return 1;
}

int ampk_wb_vis_emb_poison(ampk_model *m) {
    if (!m || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]) return 0;
    float *eo = (float *)(void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT];
    uint32_t n = ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT);
    if (n == 0u) return 0;
    for (uint32_t i = 0u; i < n; i++) eo[i] = 1.0f;
    return 1;
}

int ampk_wb_interpose_enabled(void) {
#ifdef AMPK_HAVE_INTERPOSE
    return 1;
#else
    return 0;
#endif
}

void ampk_wb_interpose_arm(int on) {
#ifdef AMPK_HAVE_INTERPOSE
    ampk_interpose_arm(on);
#else
    (void)on;
#endif
}

uint64_t ampk_wb_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread) {
#ifdef AMPK_HAVE_INTERPOSE
    return ampk_interpose_total(out_alloc, out_map, out_thread);
#else
    if (out_alloc) *out_alloc = 0u;
    if (out_map) *out_map = 0u;
    if (out_thread) *out_thread = 0u;
    return 0u;
#endif
}

typedef struct {
    const uint8_t *base;
    uint64_t stride;
} wb_vis_rows;

static const uint8_t *wb_vis_row_cb(void *ctx, uint32_t y, uint8_t *scratch) {
    (void)scratch;
    const wb_vis_rows *r = (const wb_vis_rows *)ctx;
    return r->base + (uint64_t)y * r->stride;
}

int32_t ampk_wb_vis_exec_op(void *vp, uint32_t op, uint32_t fl, uint32_t n_ops,
                            const uint32_t *vs, const uint32_t *ints, uint32_t f0_bits) {
    mini_env *e = (mini_env *)vp;
    if (op > AMPK_OP_MAX || fl > 0xFFFFu || n_ops > AMPK_OP_SLOTS ||
        !mini_write_op(e, (uint16_t)op, (uint16_t)fl, (uint8_t)n_ops, vs, ints, f0_bits)) {
        return AMPK_ERR_ARG;
    }
    e->m.image_first_op = 0u;
    e->m.image_op_count = 1u;
    return ampk_exec_image_encode(&e->m);
}

int32_t ampk_wb_vis_resize(uint32_t arch, uint32_t s, const uint8_t *rgb,
                           uint32_t w, uint32_t h, uint32_t stride, uint8_t *out) {
    if (!rgb || !out || s == 0u || s > AMPK_VIS_MAX_EDGE || w == 0u || h == 0u ||
        w > AMPK_VIS_MAX_EDGE || h > AMPK_VIS_MAX_EDGE || stride < 3u * w || stride > AMPK_VIS_MAX_STRIDE) {
        return AMPK_ERR_ARG;
    }
    ampk_vis_ws_layout wl;
    ampk_vis_ws(s, &wl);
    if (wl.size == 0u) return AMPK_ERR_ARG;
    uint8_t *ws = (uint8_t *)malloc((size_t)wl.size);
    if (!ws) return AMPK_ERR_MEMORY;
    wb_vis_rows hr = {rgb, stride};
    int rc = ampk_vis_resize(arch, s, ws, wl.size, wb_vis_row_cb, &hr, w, h, out);
    free(ws);
    return rc;
}
