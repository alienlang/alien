/* Minimal white-box in-memory ampk_model slab, model/interpose accessors, and LP64 ABI pin header
 * for Pure-Alien differential and E2E harnesses (rt_mini_diff.aln, rt_speech_{diff,e2e}.aln,
 * rt_vision_{diff,e2e}.aln). All META, tensor, memplan, view, and op byte-packing lives in Pure Alien
 * rt_mini_diff.aln via hdr[11] at offset 0 of mini_env. Single-TU bridge: include once per binary. */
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

/* Compile-time LP64 enum, capacity, & section byte-layout pins verified against tests/ml_mobile/rt_mini_diff.aln. */
_Static_assert(AMPK_VIEW_TENSOR == 0x80000000u && AMPK_DT_F32 == 0 && AMPK_DT_F16 == 1 && AMPK_DT_Q8_0 == 8 &&
               AMPK_A8_32_BYTES == 36u && AMPK_Q8_0_BYTES == 34u && AMPK_KIND_VISION == 4 && AMPK_ROLE_MAX == 13u &&
               AMPK_OP_MAX == 34u && AMPK_ROWS_CONST == 0 && AMPK_ROWS_ONE == 2 && AMPK_ERR_ARG == 1 &&
               AMPK_META_PREFIX_BYTES == 512u && MLM_MINI_R2_BYTES == 1048576u && MLM_MINI_W_BYTES == 1048576u &&
               MLM_MINI_MAX_TEN == 8u && MLM_MINI_MAX_BUF == 8u && MLM_MINI_MAX_VIEW == 16u,
               "mini_env shared enum and capacity ABI pin");
_Static_assert(AMPK_TENSORS_HEADER == 16u && AMPK_TENSOR_ENTRY == 64u && AMPK_PLAN_HEADER == 16u &&
               AMPK_PROGRAM_ENTRY == 16u && AMPK_VIEW_ENTRY == 32u && AMPK_OP_ENTRY == 64u &&
               AMPK_MEMPLAN_HEADER == 16u && AMPK_BUFFER_ENTRY == 32u && AMPK_OP_SLOTS == 6u &&
               AMPK_P_PROGRAMS == 0u && AMPK_P_OPS == 4u && AMPK_P_VIEWS == 8u &&
               AMPK_B_OFFSET == 8u && AMPK_B_SIZE == 16u && AMPK_V_TARGET == 0u && AMPK_V_MODE == 4u &&
               AMPK_V_OFFSET == 8u && AMPK_V_STRIDE == 16u && AMPK_V_ROW_BYTES == 20u && AMPK_V_ROWS == 24u &&
               AMPK_O_OPCODE == 0u && AMPK_O_FLAGS == 2u && AMPK_O_OPERANDS == 4u && AMPK_O_VIEWS == 8u &&
               AMPK_O_INTS == 32u && AMPK_O_F32 == 56u &&
               sizeof(((ampk_model *)0)->role_ptr) / sizeof(((ampk_model *)0)->role_ptr[0]) == AMPK_ROLE_MAX + 1u,
               "mini_env section/record stride and byte-offset ABI pin");

/* hdr[0..5] = {meta, tensors, plan, memplan, r2, weights}; hdr[6..10] = {n_ten, n_buf, n_view, r2_cur, w_cur}. */
typedef struct {
    uint64_t hdr[11];
    ampk_model m;
    uint8_t meta[AMPK_META_PREFIX_BYTES];
    uint8_t tensors[16 + MLM_MINI_MAX_TEN * 64];
    uint8_t plan[16 + 16 + MLM_MINI_MAX_VIEW * 32 + 64];
    uint8_t memplan[16 + MLM_MINI_MAX_BUF * 32];
    uint8_t r2[MLM_MINI_R2_BYTES];
    uint8_t r4[MLM_MINI_R4_BYTES];
    uint8_t weights[MLM_MINI_W_BYTES];
} mini_env;

_Static_assert(offsetof(mini_env, hdr) == 0u && sizeof(((mini_env *)0)->hdr) == 88u &&
               sizeof(((mini_env *)0)->meta) == 512u && sizeof(((mini_env *)0)->tensors) == 528u &&
               sizeof(((mini_env *)0)->plan) == 608u && sizeof(((mini_env *)0)->memplan) == 272u &&
               sizeof(((mini_env *)0)->r2) == 1048576u && sizeof(((mini_env *)0)->weights) == 1048576u &&
               sizeof(uintptr_t) == 8u && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__,
               "mini_env hdr, slab extent, and little-endian LP64 layout pin");

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

void *ampk_wb_mini_new(void);
void ampk_wb_mini_free(void *vp);
void ampk_wb_mini_init(void *vp);
void *ampk_wb_mini_model(void *vp);
int32_t ampk_wb_mini_set_role(void *vp, uint32_t role, uint8_t *ptr, uint64_t sz);
uint32_t ampk_wb_model_meta32(const ampk_model *m, uint32_t key);
uint8_t *ampk_wb_model_role(const ampk_model *m, uint32_t role);
uint64_t ampk_wb_model_role_size(const ampk_model *m, uint32_t role);
int ampk_wb_interpose_enabled(void);
void ampk_wb_interpose_arm(int on);
uint64_t ampk_wb_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);

void *ampk_wb_mini_new(void) { return calloc(1u, sizeof(mini_env)); }
void ampk_wb_mini_free(void *vp) { free(vp); }
void *ampk_wb_mini_model(void *vp) { return vp ? (void *)&((mini_env *)vp)->m : NULL; }

void ampk_wb_mini_init(void *vp) {
    mini_env *e = (mini_env *)vp;
    if (!e) return;
    memset(e, 0, sizeof(*e));
    e->hdr[0] = (uint64_t)(uintptr_t)e->meta;
    e->hdr[1] = (uint64_t)(uintptr_t)e->tensors;
    e->hdr[2] = (uint64_t)(uintptr_t)e->plan;
    e->hdr[3] = (uint64_t)(uintptr_t)e->memplan;
    e->hdr[4] = (uint64_t)(uintptr_t)e->r2;
    e->hdr[5] = (uint64_t)(uintptr_t)e->weights;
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
}

int32_t ampk_wb_mini_set_role(void *vp, uint32_t role, uint8_t *ptr, uint64_t sz) {
    mini_env *e = (mini_env *)vp;
    if (!e || role > AMPK_ROLE_MAX) return 0;
    e->m.role_ptr[role] = ptr;
    e->m.role_size[role] = sz;
    return 1;
}

uint32_t ampk_wb_model_meta32(const ampk_model *m, uint32_t key) {
    return (m && m->pi.meta && key <= AMPK_META_PREFIX_BYTES - 4u) ? ampk_meta32(&m->pi, key) : 0u;
}

uint8_t *ampk_wb_model_role(const ampk_model *m, uint32_t role) {
    return (m && role <= AMPK_ROLE_MAX) ? m->role_ptr[role] : NULL;
}

uint64_t ampk_wb_model_role_size(const ampk_model *m, uint32_t role) {
    return (m && role <= AMPK_ROLE_MAX) ? m->role_size[role] : 0u;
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

#endif
