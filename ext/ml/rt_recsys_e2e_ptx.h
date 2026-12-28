#ifndef ALIEN_RT_RECSYS_E2E_PTX_H
#define ALIEN_RT_RECSYS_E2E_PTX_H

/* Build-time Pure-Alien PTX overlay rt_recsys_e2e_ptx_gen.h, by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flux_mods/emit_recsys_e2e.aln
 * (PTX 7.1, sm_80; all 10 RecSys E2E kernels; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_recsys_e2e_ptx_gen.h"
#else
static const char rs_ptx[] = "";
#endif

#endif
