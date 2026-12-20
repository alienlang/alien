/* Shared minimal in-memory ampk_model builder and hex diff helpers for single-op differential
 * harnesses (speech_harness.c and vision_harness.c). Hosted builds only. */
#ifndef MLM_MINI_ENV_H
#define MLM_MINI_ENV_H

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#ifndef MLM_MINI_R2_BYTES
#define MLM_MINI_R2_BYTES (256u * 1024u)
#endif
#ifndef MLM_MINI_R4_BYTES
#define MLM_MINI_R4_BYTES (128u * 1024u)
#endif
#ifndef MLM_MINI_W_BYTES
#define MLM_MINI_W_BYTES (256u * 1024u)
#endif

typedef struct {
    ampk_model m;
    uint8_t meta[256];
    uint8_t tensors[16 + 8 * 64];
    uint8_t plan[16 + 16 + 16 * 32 + 64];
    uint8_t memplan[16 + 8 * 32];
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

static inline void mini_init_base(mini_env *e) {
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

static inline uint32_t mini_add_buf(mini_env *e, uint64_t bytes, uint8_t **out_ptr) {
    uint64_t off = (e->r2_cur + 63u) & ~(uint64_t)63u, sz = (bytes + 63u) & ~(uint64_t)63u;
    uint32_t bid = e->n_buf++;
    uint8_t *b = e->memplan + AMPK_MEMPLAN_HEADER + 32u * bid;
    w_u64(b + AMPK_B_OFFSET, off);
    w_u64(b + AMPK_B_SIZE, sz);
    e->r2_cur = off + sz;
    if (out_ptr) *out_ptr = e->r2 + off;
    return bid;
}

static inline uint32_t mini_add_ten_raw(mini_env *e, uint32_t dt, uint32_t d0, uint32_t rows,
                                        const void *src, uint64_t bytes, uint8_t **out_ptr) {
    uint64_t off = (e->w_cur + 63u) & ~(uint64_t)63u;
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
    if (src && bytes > 0u) memcpy(e->weights + off, src, (size_t)bytes);
    e->w_cur = off + ((bytes + 63u) & ~(uint64_t)63u);
    if (out_ptr) *out_ptr = e->weights + off;
    return tid;
}

static inline uint32_t mini_add_view(mini_env *e, uint32_t target, uint32_t rows, uint32_t stride, uint32_t rb) {
    uint32_t vid = e->n_view++;
    uint8_t *v = e->plan + AMPK_PLAN_HEADER + 16u + 32u * vid;
    w_u32(v + AMPK_V_TARGET, target);
    w_u32(v + AMPK_V_MODE, (rows == 1u && !(target & AMPK_VIEW_TENSOR)) ? AMPK_ROWS_ONE : AMPK_ROWS_CONST);
    w_u64(v + AMPK_V_OFFSET, 0u);
    w_u32(v + AMPK_V_STRIDE, stride);
    w_u32(v + AMPK_V_ROW_BYTES, rb);
    w_u32(v + AMPK_V_ROWS, rows);
    return vid;
}

static inline void mini_write_op(mini_env *e, uint16_t op, uint16_t fl, uint8_t n_ops, const uint32_t *vs,
                                 const uint32_t *ints, uint32_t f0_bits) {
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
}

static inline int mini_read_f32s(FILE *fp, float *dst, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        unsigned int u = 0u;
        if (fscanf(fp, "%x", &u) != 1) return 0;
        dst[i] = ampk_bits_f32(u);
    }
    return 1;
}

static inline int mini_read_u8s(FILE *fp, uint8_t *dst, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        unsigned int u = 0u;
        if (fscanf(fp, "%x", &u) != 1) return 0;
        dst[i] = (uint8_t)(u & 0xFFu);
    }
    return 1;
}

static inline int mini_check_f32(const char *tag, const float *got, const float *want, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        uint32_t g = ampk_f32_bits(got[i]), w = ampk_f32_bits(want[i]);
        if (g != w) {
            fprintf(stderr, "[FAIL] diff %s[%llu]: got 0x%08x want 0x%08x\n",
                    tag, (unsigned long long)i, g, w);
            return 0;
        }
    }
    return 1;
}

static inline int mini_check_u8(const char *tag, const uint8_t *got, const uint8_t *want, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        if (got[i] != want[i]) {
            fprintf(stderr, "[FAIL] diff %s[%llu]: got 0x%02x want 0x%02x\n",
                    tag, (unsigned long long)i, got[i], want[i]);
            return 0;
        }
    }
    return 1;
}

#endif
