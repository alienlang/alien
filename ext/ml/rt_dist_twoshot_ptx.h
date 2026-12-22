#ifndef ALIEN_ML_RT_DIST_TWOSHOT_PTX_H
#define ALIEN_ML_RT_DIST_TWOSHOT_PTX_H

/* rt_dist_twoshot_ptx.h -- device side of the Wave 6 two-shot (reduce-scatter + all-gather) all-reduce
 * on the host transport of a C4 one-shot channel (rt_dist_oneshot.h).
 *
 * Pure-Alien PTX emitted into build-time overlay rt_dist_twoshot_gen_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_dist_twoshot.aln;
 * 2 .visible .entry kernels: alien_ts_f32, alien_ts_bf16; PTX 7.0 sm_80,
 * 0 .local, 0 spills, 0 B stack).
 */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_dist_twoshot_gen_ptx.h"
#endif

#endif /* ALIEN_ML_RT_DIST_TWOSHOT_PTX_H */
