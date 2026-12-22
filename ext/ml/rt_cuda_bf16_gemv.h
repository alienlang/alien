#ifndef ALIEN_ML_RT_CUDA_BF16_GEMV_H
#define ALIEN_ML_RT_CUDA_BF16_GEMV_H

/* Fast BF16 GEMV/MMA/Norm/SwiGLU dispatch modes for alien_xf_fast.
 * Pure-Alien PTX is emitted into build-time overlay rt_cuda_xform_ops_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_xform_ops_fast.aln). */
enum {
    XF_FAST_GEMV_VEC = 0, XF_FAST_GEMV_SCALAR = 1, XF_FAST_GEMV_MMA = 2,
    XF_FAST_NORM_F32 = 3, XF_FAST_NORM_BF16 = 4, XF_FAST_SWIGLU = 5, XF_FAST_GEMV_MMA_VEC = 6
};

#endif /* ALIEN_ML_RT_CUDA_BF16_GEMV_H */
