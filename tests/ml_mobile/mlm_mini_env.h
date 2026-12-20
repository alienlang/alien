/* Shared white-box in-memory ampk_model builder bridge for pure-Alien single-op differential
 * harnesses (rt_speech_diff.aln and rt_vision_diff.aln). Single-TU bridge: include once per binary
 * (only in -DAMPK_*_WB_BRIDGE builds). */
#ifndef MLM_MINI_ENV_H
#define MLM_MINI_ENV_H

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_numerics.h"
#include "ampk_rt_internal.h"

#define MLM_MINI_R2_BYTES (1u << 20)
#define MLM_MINI_R4_BYTES (1u << 17)
#define MLM_MINI_W_BYTES  (1u << 20)
#define MLM_MINI_MAX_TEN  8u
#define MLM_MINI_MAX_BUF  8u
#define MLM_MINI_MAX_VIEW 16u

_Static_assert(AMPK_VIEW_TENSOR == 0x80000000u && AMPK_DT_F32 == 0 && AMPK_DT_F16 == 1 && AMPK_DT_Q8_0 == 8 &&
               AMPK_A8_32_BYTES == 36u && AMPK_Q8_0_BYTES == 34u && AMPK_KIND_VISION == 4 && AMPK_ROLE_MAX == 13u,
               "mini_env shared enum ABI pin");
_Static_assert(AMPK_TENSORS_HEADER == 16u && AMPK_PLAN_HEADER == 16u && AMPK_MEMPLAN_HEADER == 16u &&
               AMPK_OP_SLOTS == 6u &&
               sizeof(((ampk_model *)0)->role_ptr) / sizeof(((ampk_model *)0)->role_ptr[0]) == AMPK_ROLE_MAX + 1u,
               "mini_env section header and role_ptr pin");

typedef struct {
    ampk_model m;
    uint8_t meta[256];
    uint8_t tensors[16 + MLM_MINI_MAX_TEN * 64];
    uint8_t plan[16 + 16 + MLM_MINI_MAX_VIEW * 32 + 64];
    uint8_t memplan[16 + MLM_MINI_MAX_BUF * 32];
    uint8_t r2[MLM_MINI_R2_BYTES];
    uint8_t r4[MLM_MINI_R4_BYTES];
    uint8_t weights[MLM_MINI_W_BYTES];
    uint32_t n_ten, n_buf, n_view;
    uint64_t r2_cur, w_cur;
} mini_env;

static inline void w_u16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)(v >> 8); }
static inline void w_u32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu); p[3] = (uint8_t)((v >> 24) & 0xFFu);
}
static inline void w_u64(uint8_t *p, uint64_t v) { w_u32(p, (uint32_t)v); w_u32(p + 4, (uint32_t)(v >> 32)); }

static inline int mini_write_op(mini_env *e, uint16_t op, uint16_t fl, uint8_t n_ops, const uint32_t *vs,
                                const uint32_t *ints, uint32_t f0_bits) {
    if (!e || n_ops > AMPK_OP_SLOTS || e->n_view > MLM_MINI_MAX_VIEW || (n_ops > 0u && !vs)) return 0;
    for (uint8_t k = 0u; k < n_ops; k++) {
        if (vs[k] >= e->n_view) return 0;
    }
    w_u32(e->plan + AMPK_P_VIEWS, e->n_view);
    w_u32(e->plan + AMPK_P_OPS, 1u);
    uint8_t *o = e->plan + AMPK_PLAN_HEADER + 16u + 32u * e->n_view;
    memset(o, 0, 64u);
    w_u16(o + AMPK_O_OPCODE, op);
    w_u16(o + AMPK_O_FLAGS, fl);
    o[AMPK_O_OPERANDS] = n_ops;
    for (uint8_t k = 0u; k < n_ops; k++) w_u32(o + AMPK_O_VIEWS + 4u * k, vs[k]);
    if (ints) {
        for (uint32_t k = 0u; k < 6u; k++) w_u32(o + AMPK_O_INTS + 4u * k, ints[k]);
    }
    w_u32(o + AMPK_O_F32, f0_bits);
    return 1;
}

void *ampk_wb_mini_new(void) { return calloc(1u, sizeof(mini_env)); }
void ampk_wb_mini_free(void *vp) { free(vp); }

void ampk_wb_mini_init(void *vp) {
    mini_env *e = (mini_env *)vp;
    if (!e) return;
    memset(e, 0, sizeof(*e));
    e->m.meta_sec = e->meta;
    e->m.pi.meta = e->meta;
    e->m.tensors_sec = e->tensors;
    e->m.plan_sec = e->plan;
    e->m.memplan_sec = e->memplan;
    e->m.r2_static = e->r2;
    e->m.r4_scratch = e->r4;
    e->m.lay.per_thread_scratch = sizeof(e->r4);
    e->m.weights_base = e->weights;
    e->m.weights_size = sizeof(e->weights);
    e->m.tier = ampk_find_tier("scalar");
    e->m.eff_threads = 1u;
    w_u32(e->plan + AMPK_P_PROGRAMS, 1u);
}

int32_t ampk_wb_mini_meta32(void *vp, uint32_t off, uint32_t v) {
    mini_env *e = (mini_env *)vp;
    if (!e || off > sizeof(e->meta) - 4u) return 0;
    w_u32(e->meta + off, v);
    return 1;
}

int32_t ampk_wb_mini_add_buf(void *vp, uint64_t bytes, uint8_t **out_ptr) {
    mini_env *e = (mini_env *)vp;
    if (!e || e->n_buf >= MLM_MINI_MAX_BUF || bytes > sizeof(e->r2)) return -1;
    uint64_t off = (e->r2_cur + 63u) & ~(uint64_t)63u;
    uint64_t sz = (bytes + 63u) & ~(uint64_t)63u;
    if (off > sizeof(e->r2) || sz > sizeof(e->r2) - off) return -1;
    uint32_t bid = e->n_buf++;
    uint8_t *b = e->memplan + AMPK_MEMPLAN_HEADER + 32u * bid;
    w_u64(b + AMPK_B_OFFSET, off);
    w_u64(b + AMPK_B_SIZE, sz);
    e->r2_cur = off + sz;
    memset(e->r2 + off, 0xA5, (size_t)sz);
    if (out_ptr) *out_ptr = e->r2 + off;
    return (int32_t)bid;
}

int32_t ampk_wb_mini_add_ten(void *vp, uint32_t dt, uint32_t d0, uint32_t rows, uint64_t bytes, uint8_t **out_ptr) {
    mini_env *e = (mini_env *)vp;
    if (!e || e->n_ten >= MLM_MINI_MAX_TEN || bytes > sizeof(e->weights)) return -1;
    uint64_t off = (e->w_cur + 63u) & ~(uint64_t)63u;
    uint64_t sz = (bytes + 63u) & ~(uint64_t)63u;
    if (off > sizeof(e->weights) || sz > sizeof(e->weights) - off) return -1;
    uint32_t tid = e->n_ten++;
    uint8_t *t = e->tensors + AMPK_TENSORS_HEADER + 64u * tid;
    w_u32(t + 0u, tid);
    w_u16(t + 4u, (uint16_t)dt);
    w_u16(t + 6u, 0u);
    w_u16(t + 8u, rows > 1u ? 2u : 1u);
    w_u32(t + 16u, d0);
    w_u32(t + 20u, rows);
    w_u64(t + 32u, off);
    w_u64(t + 40u, bytes);
    e->w_cur = off + sz;
    if (out_ptr) *out_ptr = e->weights + off;
    return (int32_t)tid;
}

int32_t ampk_wb_mini_add_view(void *vp, uint32_t target, uint32_t rows, uint32_t stride, uint32_t rb) {
    mini_env *e = (mini_env *)vp;
    if (!e || e->n_view >= MLM_MINI_MAX_VIEW) return -1;
    uint32_t tid = target & ~AMPK_VIEW_TENSOR;
    if ((target & AMPK_VIEW_TENSOR) ? (tid >= e->n_ten) : (tid >= e->n_buf)) return -1;
    uint32_t vid = e->n_view++;
    uint8_t *v = e->plan + AMPK_PLAN_HEADER + 16u + 32u * vid;
    w_u32(v + AMPK_V_TARGET, target);
    w_u32(v + AMPK_V_MODE, (rows == 1u && !(target & AMPK_VIEW_TENSOR)) ? AMPK_ROWS_ONE : AMPK_ROWS_CONST);
    w_u64(v + AMPK_V_OFFSET, 0u);
    w_u32(v + AMPK_V_STRIDE, stride);
    w_u32(v + AMPK_V_ROW_BYTES, rb);
    w_u32(v + AMPK_V_ROWS, rows);
    return (int32_t)vid;
}

int32_t ampk_wb_mini_set_role(void *vp, uint32_t role, uint8_t *ptr, uint64_t sz) {
    mini_env *e = (mini_env *)vp;
    if (!e || role > AMPK_ROLE_MAX) return 0;
    e->m.role_ptr[role] = ptr;
    e->m.role_size[role] = sz;
    return 1;
}

#endif
