#ifndef ALIEN_ML_RT_DIST_ONESHOT_PTX_H
#define ALIEN_ML_RT_DIST_ONESHOT_PTX_H

/* rt_dist_oneshot_ptx.h -- device side of the C4 one-shot small-message all-reduce (rt_dist_oneshot.h).
 * Pure-Alien PTX overlay (rt_dist_oneshot_p2p_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_dist_oneshot_p2p.aln
 * (alien_os_f32 and alien_os_bf16, PTX 7.0 sm_80, zero .local). */

#define RT_OS_MAXB 64u
#define RT_OS_FLAG_BYTES (2u * 8u * RT_OS_MAXB * 8u) /* [parity][writer 0..7][block 0..63] u64 */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_dist_oneshot_p2p_ptx.h"
#else
static const char RT_OS_PTX[] = "";
#endif

#endif /* ALIEN_ML_RT_DIST_ONESHOT_PTX_H */
