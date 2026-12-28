#ifndef ALIEN_ML_RT_CUDA_SHAMPOO_PTX_H
#define ALIEN_ML_RT_CUDA_SHAMPOO_PTX_H

/* Build-time Pure-Alien PTX overlay rt_cuda_shampoo_ptx_gen.h, by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flux_mods/emit_shampoo.aln
 * (PTX 7.0, sm_80; all 9 Shampoo/AdamClippy kernels; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_shampoo_ptx_gen.h"
#else
static const char rt_shampoo_ptx[] = "";
#endif

#endif
