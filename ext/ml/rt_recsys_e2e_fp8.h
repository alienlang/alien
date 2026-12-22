#ifndef RT_RECSYS_E2E_FP8_H
#define RT_RECSYS_E2E_FP8_H

/* Pure-Alien PTX overlay (rt_recsys_e2e_fp8_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_recsys_e2e_fp8.aln
 * (PTX 8.1, sm_89; rs_amax, rs_quant, rs_unscale; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_recsys_e2e_fp8_ptx.h"
#else
static const char rs_fp8_ptx[] = "";
#endif

#endif /* RT_RECSYS_E2E_FP8_H */
