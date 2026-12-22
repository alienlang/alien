#ifndef ALIEN_ML_RT_CUDA_QUANT_MMA_H
#define ALIEN_ML_RT_CUDA_QUANT_MMA_H

/* Tensor-core W8A16 / W4A16 GEMM/QMMV host launch geometry.
 * Pure-Alien PTX for all 22 qmma_* / qmmv_* entries is emitted into build-time
 * overlay rt_cuda_quant_ptx.h by ext/ml/kernels/emit_ml_ptx.aln
 * (source: ext/ml/kernels/emit_quant_mma.aln; PTX 7.0 sm_80, 0 .local). */

#define RQM_SXN(KS) (64 * (KS) + ((KS) > 1 ? 64 : 0))
#define RQM_SWN_W8(KS) (32 * (KS) + ((KS) > 1 ? 32 : 0))
#define RQM_SWN_W4(KS) (16 * (KS) + ((KS) > 1 ? 16 : 0))

#define RQM_SPECS(X) \
    X(w8_wide, W8, 4, 4, 2, 2, 1, 128, 3, 4, 1, 4, 1, CTA, RQM_NORED) \
    X(w8_mid, W8, 4, 4, 1, 1, 4, 128, 1, 2, 1, 8, 2, WARP, RQM_REDUCE) \
    X(w8_m32, W8, 2, 2, 1, 4, 1, 128, 1, 4, 4, 4, 4, CTA, RQM_NORED) \
    X(w8_skinny, W8, 2, 4, 1, 1, 4, 128, 1, 4, 1, 4, 2, WARP, RQM_REDUCE) \
    X(w4_wide, W4, 2, 4, 2, 4, 1, 256, 1, 4, 1, 1, 1, CTA, RQM_NORED) \
    X(w4_mid, W4, 4, 4, 1, 1, 4, 128, 1, 2, 1, 8, 1, WARP, RQM_REDUCE) \
    X(w4_skinny, W4, 2, 4, 1, 1, 4, 128, 1, 4, 1, 4, 1, WARP, RQM_REDUCE)

#define RQV_SPECS(X) X(w8_t1, W8, 1) X(w8_t2, W8, 2) X(w4_t1, W4, 1) X(w4_t2, W4, 2)

typedef enum {
#define RQM_ENUM(id, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED) RT_QMMA_##id,
#define RQV_ENUM(id, W, NTT) RT_QMMV_##id,
    RQM_SPECS(RQM_ENUM) RQV_SPECS(RQV_ENUM)
#undef RQM_ENUM
#undef RQV_ENUM
    RT_QMMA_COUNT
} RtQmmaKernel;

typedef struct {
    const char *entry[2]; /* bf16, f16 */
    uint32_t bm, bn, threads, smem; /* threads == 0: decode kernel, sized per launch */
    uint32_t bk;                     /* K granularity: K must be a multiple of bk */
} RtQmmaSpec;

static const RtQmmaSpec rt_qmma_specs[RT_QMMA_COUNT] = {
#define RQM_ROW(id, W, MT, NT, WM, WN, WK, THR, OCC, ST, KS, QX, QW, SYNC, RED) \
    [RT_QMMA_##id] = { { "qmma_" #id "_bf16", "qmma_" #id "_f16" }, 16 * MT * WM, 8 * NT * WN, THR, \
                       WK * ST * (16 * MT * WM * RQM_SXN(KS) + 8 * NT * WN * RQM_SWN_##W(KS)), 32 * KS },
#define RQV_ROW(id, W, NTT) \
    [RT_QMMV_##id] = { { "qmmv_" #id "_bf16", "qmmv_" #id "_f16" }, 8 * NTT, 16, 0, 0, 128 },
    RQM_SPECS(RQM_ROW) RQV_SPECS(RQV_ROW)
#undef RQM_ROW
#undef RQV_ROW
};

#endif /* ALIEN_ML_RT_CUDA_QUANT_MMA_H */
