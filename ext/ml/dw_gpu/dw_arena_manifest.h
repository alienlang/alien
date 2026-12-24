#ifndef DW_ARENA_MANIFEST_H
#define DW_ARENA_MANIFEST_H

#ifndef ALIEN_ML_HAVE_C9D_DW_ARENA_LEAVES
#error "dw_arena_manifest.h requires -DALIEN_ML_HAVE_C9D_DW_ARENA_LEAVES + rt_c9d_dw_arena_guards_leaves.o"
#endif

#include "dw_guards.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Closed-form R0-R4 arena planner leaf; writes out only when it returns DW_OK. */
extern int64_t c9d_arena_plan(const void *cfg, int64_t cfg_bytes, void *out,
                              int64_t out_bytes);

/* Manifest constants the leaf hard-codes. */
C9D_PIN(DW_ERR_VRAM_BUDGET == 3);
C9D_PIN(DW_PLAN_CTRL_BYTES == 2048u);
C9D_PIN(DW_PLAN_FILTER_TILE == 4096u);
C9D_PIN(DW_PLAN_SORT_TILE_MIN == 4096u);
C9D_PIN(DW_PLAN_MAX_CTAS == 512u);
C9D_PIN(DW_PLAN_MAX_GRAPH_CTAS == 512u);
C9D_PIN(DW_PLAN_MAX_DENSE_SMEM == 212992u);
C9D_PIN(DW_PLAN_AGG_ENTRY_BYTES == 224u);
C9D_PIN(DW_PLAN_Q1_CTA_BYTES == 384u);
C9D_PIN(DW_PLAN_Q9_CTA_BYTES == 2800u);
C9D_PIN(DW_PLAN_IVF_COARSE_SPLIT_N == 8u);
C9D_PIN(DW_PLAN_IVF_MAX_TRAIN_N == 262144u);

static inline int dw_compute_plan_inline(const DwConfig *cfg,
                                         DwArenaPlan *out_plan) {
  return (int)c9d_arena_plan(cfg, sizeof(*cfg), out_plan, sizeof(*out_plan));
}

#ifdef __cplusplus
}
#endif

#endif /* DW_ARENA_MANIFEST_H */
