#ifndef ALIEN_ML_RT_DW_STREAM_PTX_H
#define ALIEN_ML_RT_DW_STREAM_PTX_H

/* Pure-Alien PTX overlay (rt_dw_stream_ptx_gen.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_dw_stream.aln
 * (PTX 7.8, sm_80; dw_stream_dense_preproc_bf16, dw_stream_jagged_hash_mod,
 * dw_stream_uhm_trunc_pad; zero .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_dw_stream_ptx_gen.h"
#else
static const char dw_stream_ptx[] = "";
#endif

#endif
