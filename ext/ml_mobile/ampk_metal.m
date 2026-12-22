/* Apple Objective-C Metal backend for AMPK text STEP and greedy argmax (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 6.3, 7.3 step 9, 7.4, 7.11 and 8.4). Built ONLY on Apple at -Os -fno-objc-arc -fobjc-abi-version=2.
 * Emits the single copy of embedded MSL source storage via AMPK_METAL_MSL_DEFINE_STORAGE. */
#define AMPK_METAL_MSL_DEFINE_STORAGE 1

#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if !defined(__APPLE__)
typedef int ampk_metal_non_apple_unused;
#else

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdlib.h>
#include <string.h>

extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);

typedef struct {
    id<MTLDevice> dev;
    id<MTLCommandQueue> queue;
    id<MTLComputePipelineState> pipes[AMPK_MTL_PIPELINE_COUNT];
    id<MTLBuffer> slab_buf;
    uint32_t cached_argmax_valid, cached_argmax_idx, nspans;
    id<MTLBuffer> span_bufs[];
} ampk_metal_ctx;

static const char *const k_pipe_names[AMPK_MTL_PIPELINE_COUNT] = {
    "ampk_k_embed", "ampk_k_norm", "ampk_k_head_rmsnorm", "ampk_k_quant_a8",
    "ampk_k_matmul_decode", "ampk_k_matmul_prefill", "ampk_k_elem", "ampk_k_rope",
    "ampk_k_kv_write", "ampk_k_attn", "ampk_k_argmax", "ampk_k_probe_math"
};

static int mtl_measure_fp(uint64_t *out_bytes) {
    return ampk_metal_test_has_footprint_hook() ? ampk_metal_test_measure_footprint(out_bytes)
                                                : ampk_apple_phys_footprint(out_bytes, NULL, NULL);
}

static void mtl_ctx_destroy(ampk_metal_ctx *ctx) {
    if (!ctx) return;
    @autoreleasepool {
        for (uint32_t i = 0u; i < ctx->nspans; i++) { [ctx->span_bufs[i] release]; ctx->span_bufs[i] = nil; }
        [ctx->slab_buf release]; ctx->slab_buf = nil;
        for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) { [ctx->pipes[p] release]; ctx->pipes[p] = nil; }
        [ctx->queue release]; ctx->queue = nil;
        [ctx->dev release]; ctx->dev = nil;
    }
    free(ctx);
}

/* Dispatch one probe command buffer and wait synchronously; returns 1 on completion with status==0. */
static int mtl_dispatch_probe(ampk_metal_ctx *ctx, uint32_t pipe, id<MTLBuffer> b0, id<MTLBuffer> b1,
                              id<MTLBuffer> b2, const void *args, size_t args_len, uint32_t gx, uint32_t tx) {
    int ok = 0;
    @autoreleasepool {
        id<MTLCommandBuffer> cmd = [ctx->queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = cmd ? [cmd computeCommandEncoder] : nil;
        if (cmd && enc) {
            [enc setComputePipelineState:ctx->pipes[pipe]];
            if (b0) [enc setBuffer:b0 offset:0 atIndex:AMPK_MTL_BUF_SLAB];
            if (b1) [enc setBuffer:b1 offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
            if (b2) [enc setBuffer:b2 offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
            [enc setBytes:args length:(NSUInteger)args_len atIndex:AMPK_MTL_BUF_ARGS];
            [enc dispatchThreadgroups:MTLSizeMake(gx, 1, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
            [enc endEncoding];
            [cmd commit];
            [cmd waitUntilCompleted];
            ok = ([cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil);
        }
    }
    return ok;
}

/* Verify buffer-loaded 5-tuple hardware probe output via metal_apple_e3_native.o. */
static int mtl_verify_ftz_params(const ampk_metal_qual_entry *qe, const uint32_t *ou) {
    return (int)ampk_mtl_e3_verify_ftz_probe(qe, (int64_t)sizeof(*qe), ou, 48);
}

/* Dispatch one Wave E4 open-probe op built by metal_apple_e3_native.o (kinds 0..4 -> _a, 5..8 -> _b). */
static int mtl_run_probe_op(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf, int64_t kind, int64_t sub) {
    ampk_mtl_e4_probe_pkt pkt;
    uint8_t *sb = (uint8_t *)[sbuf contents];
    AMPK_MEMSET(sb, 0, sizeof(ampk_mtl_gpu_ctrl));
    int64_t ok = (kind < 5) ? ampk_mtl_e4_probe_op_a(&pkt, (int64_t)sizeof(pkt), kind, sub)
                            : ampk_mtl_e4_probe_op_b(&pkt, (int64_t)sizeof(pkt), kind, sub);
    return ok && mtl_dispatch_probe(ctx, pkt.pipe, sbuf, wbuf, wbuf, &pkt.a, sizeof(pkt.a), pkt.gx, pkt.tx) &&
           ((const ampk_mtl_gpu_ctrl *)(const void *)sb)->status == 0u;
}

/* Dispatch one math probe mode (AMPK_MTL_PROBE_*) and verify ctrl->status == 0. */
static int mtl_run_math_mode(ampk_metal_ctx *ctx, id<MTLBuffer> cbuf, id<MTLBuffer> ibuf, id<MTLBuffer> obuf,
                             uint32_t mode, uint32_t count, uint32_t tx, size_t out_poison) {
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)[cbuf contents];
    ampk_mtl_probe_args pa;
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&pa, 0, sizeof(pa));
    if (out_poison > 0u) AMPK_MEMSET([obuf contents], 0x5A, out_poison);
    pa.mode = mode; pa.count = count;
    return mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, tx) &&
           ctrl->status == 0u;
}

/* Open-time compact math probe (Section 8.4 + Addendum Section 6.2): contraction, div/sqrt,
 * eta preservation, pure no-arithmetic float round-trip, and directional STRICT / 5-tuple FTZ pin. */
static int mtl_probe_math(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                          id<MTLBuffer> ibuf, id<MTLBuffer> obuf, id<MTLBuffer> cbuf) {
    uint32_t *in_u = (uint32_t *)[ibuf contents], *out_u = (uint32_t *)[obuf contents];

    /* 1. Contraction detector: (1 + 2^-13) * (1 - 2^-13) - 1 == 0.0f exact (not -2^-26). */
    if (!ampk_mtl_e4_fill_math_probe(in_u, 256, 0) ||
        !mtl_run_math_mode(ctx, cbuf, ibuf, obuf, AMPK_MTL_PROBE_CONTRACT, 3u, 1u, 0u) ||
        !ampk_mtl_e4_verify_math_probe(out_u, 256, 0)) return 0;

    /* 2. Division hard cases incl. subnormal-boundary 0x00000001 / 0x3f2aaaab == 0x00000001. */
    uint32_t ref_u[16];
    if (!ampk_mtl_e4_fill_math_probe(ref_u, 64, 1)) return 0;
    AMPK_MEMCPY(in_u, ref_u, 64u);
    if (!mtl_run_math_mode(ctx, cbuf, ibuf, obuf, AMPK_MTL_PROBE_DIV_BATCH, 8u, 32u, 0u) ||
        out_u[0] != 0x00000001u) return 0;
    for (uint32_t i = 0u; i < 8u; i++) {
        volatile float va = ampk_bits_f32(ref_u[2u * i]), vb = ampk_bits_f32(ref_u[2u * i + 1u]);
        if (out_u[i] != ampk_f32_bits(va / vb)) return 0;
    }

    /* 3. Square-root hard cases bit-for-bit against exact IEEE-754 ampk_sqrt_f32. */
    if (!ampk_mtl_e4_fill_math_probe(ref_u, 48, 2)) return 0;
    AMPK_MEMCPY(in_u, ref_u, 48u);
    if (!mtl_run_math_mode(ctx, cbuf, ibuf, obuf, AMPK_MTL_PROBE_SQRT_BATCH, 12u, 32u, 0u)) return 0;
    for (uint32_t i = 0u; i < 12u; i++) {
        if (out_u[i] != ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(ref_u[i])))) return 0;
    }

    /* 4. Buffer-loaded 5-tuple & eta preservation probe (STRICT vs FTZ_V1 directional pin). */
    ampk_metal_probe_ftz_p5(in_u);
    if (!mtl_run_math_mode(ctx, cbuf, ibuf, obuf, AMPK_MTL_PROBE_FTZ_PARAMS, 24u, 32u, 48u) ||
        !mtl_verify_ftz_params(qe, out_u)) return 0;
    if (qe->profile == AMPK_MTL_PROF_STRICT &&
        (!ampk_mtl_e4_fill_math_probe(in_u, 256, 3) ||
         !mtl_run_math_mode(ctx, cbuf, ibuf, obuf, AMPK_MTL_PROBE_SUBNORMAL, 8u, 32u, 16u) ||
         !ampk_mtl_e4_verify_math_probe(out_u, 256, 3))) return 0;

    /* 5. Pure no-arithmetic float round-trip (device -> threadgroup -> simd_shuffle_xor -> device). */
    if (!ampk_mtl_e4_fill_math_probe(in_u, 256, 4) ||
        !mtl_run_math_mode(ctx, cbuf, ibuf, obuf, AMPK_MTL_PROBE_FLOAT_RT, 6u, 32u, 24u) ||
        !ampk_mtl_e4_verify_math_probe(out_u, 256, 4)) return 0;

    /* 6. Buffer-loaded Metal-only primitives probe (ld16/ld32/ld64/d4/u4/s4 at odd 18/34/210 B offsets). */
    uint8_t *ib = (uint8_t *)in_u;
    (void)ampk_mtl_e3_fill_probe_buf(ib, 256, 0);
    if (!mtl_run_math_mode(ctx, cbuf, ibuf, obuf, AMPK_MTL_PROBE_PRIMS, 256u, 32u, 40u)) return 0;
    return (int)ampk_mtl_e3_verify_prims_probe(ib, 256, out_u, 40);
}

/* Open-time compact exact-kernel probe part A: QUANT_A8 (A8_32/A8_256), EMBED, RMSNORM,
 * LAYERNORM (bias + fused A8_32), and HEAD_RMSNORM (Section 8.4). */
static int mtl_probe_kernels_a(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf,
                               const float *x_in, const float *w_f32, const uint8_t *w_q8) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *out_a8 = sb + 6144u;
    float *out_f = (float *)(void *)(sb + 4096u);
    uint8_t ref32[AMPK_A8_32_BYTES], ref256[AMPK_A8_256_BYTES];

    /* QUANT_A8 (A8_32 and A8_256) vs CPU scalar. */
    if (ampk_quant_a8_32_scalar(x_in, 32u, ref32) != AMPK_OK ||
        !mtl_run_probe_op(ctx, sbuf, wbuf, 0, 0) || memcmp(out_a8, ref32, sizeof(ref32)) != 0 ||
        ampk_quant_a8_256_scalar(x_in, 256u, ref256) != AMPK_OK ||
        !mtl_run_probe_op(ctx, sbuf, wbuf, 0, 1) || memcmp(out_a8, ref256, sizeof(ref256)) != 0) return 0;

    /* EMBED (Q8_0 layout 0) vs CPU dequant. */
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 1, 0)) return 0;
    float dq = ampk_f16_to_f32(ampk_load_u16(w_q8));
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_f32_bits(out_f[i]) != ampk_f32_bits(dq * (float)(int8_t)w_q8[2u + i])) return 0;
    }

    /* RMSNORM + HEAD_RMSNORM + LAYERNORM (bias + fused A8_32) vs CPU 8-partial reference. */
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 2, 0)) return 0;
    float denom = ampk_sqrt_f32(ampk_sum_sq_f32(x_in, 32u) * (1.0f / 32.0f) + 1e-5f);
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_f32_bits(out_f[i]) != ampk_f32_bits((x_in[i] / denom) * w_f32[i])) return 0;
    }
    AMPK_MEMCPY(out_f, x_in, 128u);
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 2, 1)) return 0;
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_f32_bits(out_f[i]) != ampk_f32_bits((x_in[i] / denom) * w_f32[i])) return 0;
    }
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 2, 2)) return 0;
    const float *b_f32 = (const float *)(const void *)((const uint8_t *)[wbuf contents] + 512u);
    float mean = ampk_sum_f32(x_in, 32u) * (1.0f / 32.0f), p8[8] = {0}, ltmp[32];
    for (uint32_t i = 0u; i < 32u; i++) { float d = x_in[i] - mean; p8[i & 7u] += d * d; }
    float ldn = ampk_sqrt_f32((((p8[0] + p8[1]) + (p8[2] + p8[3])) + ((p8[4] + p8[5]) + (p8[6] + p8[7]))) * (1.0f / 32.0f) + 1e-5f);
    for (uint32_t i = 0u; i < 32u; i++) ltmp[i] = ((x_in[i] - mean) / ldn) * w_f32[i] + b_f32[i];
    return ampk_quant_a8_32_scalar(ltmp, 32u, ref32) == AMPK_OK && memcmp(out_a8, ref32, sizeof(ref32)) == 0;
}

/* Open-time compact exact-kernel probe part B: ADD, MUL, SILU, SWIGLU (plain+fused), GELU(0/1/2),
 * POS_EMBED, ROPE (NORMAL + NEOX), and ARGMAX (Section 8.4). */
static int mtl_probe_kernels_b(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf,
                               float *x_in, const float *y_in, const float *w_f32) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *out_a8 = sb + 6144u;
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    float *out_f = (float *)(void *)(sb + 4096u);

    /* ADD, MUL, SILU, GELU(0/1/2), POS_EMBED, SWIGLU (plain + fused A8_32). */
    for (int64_t k = 0; k < 8; k++) {
        if (!mtl_run_probe_op(ctx, sbuf, wbuf, 3, k)) return 0;
        for (uint32_t i = 0u; i < 32u; i++) {
            float ref = (k == 0) ? (x_in[i] + y_in[i]) : (k == 1) ? (x_in[i] * y_in[i])
                      : (k == 2) ? ampk_silu_f32(x_in[i]) : (k <= 5) ? ampk_gelu_f32(x_in[i], (uint32_t)(k - 3))
                      : (k == 6) ? (x_in[i] + w_f32[i]) : (ampk_silu_f32(x_in[i]) * x_in[32u + i]);
            if (ampk_f32_bits(out_f[i]) != ampk_f32_bits(ref)) return 0;
        }
    }
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 3, 8)) return 0;
    float stmp[32]; uint8_t sref[AMPK_A8_32_BYTES];
    for (uint32_t i = 0u; i < 32u; i++) stmp[i] = ampk_silu_f32(x_in[i]) * x_in[32u + i];
    if (ampk_quant_a8_32_scalar(stmp, 32u, sref) != AMPK_OK || memcmp(out_a8, sref, sizeof(sref)) != 0) return 0;

    /* ROPE (NORMAL and NEOX) vs CPU. */
    for (uint32_t mode = AMPK_ROPE_NORMAL; mode <= AMPK_ROPE_NEOX; mode++) {
        AMPK_MEMCPY(out_f, x_in, 128u);
        if (!mtl_run_probe_op(ctx, sbuf, wbuf, 4, (int64_t)(mode - AMPK_ROPE_NORMAL))) return 0;
        for (uint32_t j = 0u; j < 16u; j++) {
            uint32_t p0 = (mode == AMPK_ROPE_NORMAL) ? (2u * j) : j;
            uint32_t p1 = (mode == AMPK_ROPE_NORMAL) ? (p0 + 1u) : (p0 + 16u);
            float r0 = x_in[p0] * 0.8f - x_in[p1] * 0.6f, r1 = x_in[p0] * 0.6f + x_in[p1] * 0.8f;
            if (ampk_f32_bits(out_f[p0]) != ampk_f32_bits(r0) || ampk_f32_bits(out_f[p1]) != ampk_f32_bits(r1)) return 0;
        }
    }

    /* ARGMAX with ties (lowest index wins). */
    AMPK_MEMCPY(out_f, x_in, 128u);
    out_f[5] = 100.0f; out_f[19] = 100.0f;
    return mtl_run_probe_op(ctx, sbuf, wbuf, 5, 0) && ctrl->argmax_idx == 5u;
}

/* Open-time multi-tile (vs = 66, crossing 64-pos tile boundary) KV_WRITE + ATTN probe for
 * BOTH F16 and Q8_0 KV caches, exercising adot, fmx, expdiff, 8-partial sum, tile fold & div.
 * Under FTZ_V1 uses fixed trace-normal KV vectors; under STRICT retains randomized LCG vectors. */
static int mtl_pack_kv_row(uint8_t *dst, const float *row, int q8) {
    if (!q8) {
        for (uint32_t j = 0u; j < 32u; j++) ampk_store_u16(dst + 2u * j, ampk_f32_to_f16(row[j]));
        return 1;
    }
    uint8_t a8[AMPK_A8_32_BYTES];
    if (ampk_quant_a8_32_scalar(row, 32u, a8) != AMPK_OK) return 0;
    dst[0] = a8[0]; dst[1] = a8[1];
    AMPK_MEMCPY(dst + 2u, a8 + 4u, 32u);
    return 1;
}

static int mtl_probe_attn_kv(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                             id<MTLBuffer> sbuf, id<MTLBuffer> wbuf, const float *x_in) {
    uint8_t *sb = (uint8_t *)[sbuf contents];
    float *out_f = (float *)(void *)(sb + 4096u);
    const uint32_t hd = 32u, vs = 66u;
    const float scale = 0.17677669529663687f;
    int is_ftz = (qe->profile == AMPK_MTL_PROF_FTZ_V1);

    for (int q8 = 0; q8 < 2; q8++) {
        uint32_t kv_rb = q8 ? 34u : 64u;
        uint64_t kv_off = 16384u, side_str = (uint64_t)vs * kv_rb;
        uint8_t *kbase = sb + kv_off, *vbase = kbase + side_str;
        uint32_t rng = q8 ? 0x13579BDFu : 0x2468ACE0u;
        for (uint32_t p = 0u; p < vs; p++) {
            float kv[32], vv[32];
            if (is_ftz) {
                ampk_metal_probe_ftz_kv_row(p, q8, kv, vv);
            } else {
                for (uint32_t j = 0u; j < hd; j++) {
                    rng = rng * 1664525u + 1013904223u; kv[j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0001f;
                    rng = rng * 1664525u + 1013904223u; vv[j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0001f;
                }
            }
            if (p == vs - 1u) {
                uint8_t refk[64], refv[64];
                AMPK_MEMCPY(sb + 8192u, kv, 128u); AMPK_MEMCPY(sb + 8448u, vv, 128u);
                if (!mtl_run_probe_op(ctx, sbuf, wbuf, 6, (int64_t)q8) ||
                    !mtl_pack_kv_row(refk, kv, q8) || !mtl_pack_kv_row(refv, vv, q8) ||
                    memcmp(kbase + p * kv_rb, refk, kv_rb) != 0 ||
                    memcmp(vbase + p * kv_rb, refv, kv_rb) != 0) return 0;
            } else if (!mtl_pack_kv_row(kbase + p * kv_rb, kv, q8) || !mtl_pack_kv_row(vbase + p * kv_rb, vv, q8)) {
                return 0;
            }
        }
        if (!mtl_run_probe_op(ctx, sbuf, wbuf, 7, (int64_t)q8)) return 0;

        /* Bit-exact multi-tile CPU reference. */
        uint8_t qa[AMPK_A8_32_BYTES];
        if (q8 && ampk_quant_a8_32_scalar(x_in, hd, qa) != AMPK_OK) return 0;
        float M = 0.0f, L = 0.0f, O[32] = {0};
        for (uint32_t t0 = 0u; t0 < vs; t0 += 64u) {
            uint32_t tl = (vs - t0 < 64u) ? (vs - t0) : 64u;
            float sc[64], mt = 0.0f, ep[8] = {0}, ot[32] = {0};
            for (uint32_t j = 0u; j < tl; j++) {
                const uint8_t *kp = kbase + (t0 + j) * kv_rb;
                sc[j] = (q8 ? ampk_dot_q8_0_a8_32_scalar(kp, qa, 1u) : ampk_dot_f16_f32(kp, x_in, hd)) * scale;
                mt = (j == 0u) ? sc[j] : ampk_fmax(mt, sc[j]);
            }
            for (uint32_t j = 0u; j < tl; j++) {
                float ej = ampk_expdiff_f32(sc[j], mt);
                ep[j & 7u] += ej;
                const uint8_t *vp = vbase + (t0 + j) * kv_rb;
                for (uint32_t d = 0u; d < hd; d++) {
                    float vd = q8 ? (ampk_f16_to_f32(ampk_load_u16(vp)) * (float)(int8_t)vp[2u + d])
                                  : ampk_f16_to_f32(ampk_load_u16(vp + 2u * d));
                    ot[d] = ot[d] + ej * vd;
                }
            }
            float lt = ((ep[0] + ep[1]) + (ep[2] + ep[3])) + ((ep[4] + ep[5]) + (ep[6] + ep[7]));
            if (t0 == 0u) { M = mt; L = lt; AMPK_MEMCPY(O, ot, sizeof(O)); }
            else {
                float mn = ampk_fmax(M, mt), af = ampk_expdiff_f32(M, mn), bf = ampk_expdiff_f32(mt, mn);
                L = L * af + lt * bf;
                for (uint32_t d = 0u; d < hd; d++) O[d] = O[d] * af + ot[d] * bf;
                M = mn;
            }
        }
        for (uint32_t d = 0u; d < hd; d++) {
            if (ampk_f32_bits(out_f[d]) != ampk_f32_bits(O[d] / L)) return 0;
        }
    }
    return 1;
}

/* Open-time Class 1 subnormal bit-exact checks (Addendum Section 6.2):
 * EMBED F32 subnormals, QUANT_A8 all-subnormal block, unfused KV_WRITE F16 negative subnormals,
 * and ARGMAX same-lane + cross-lane subnormal ordering. */
static int mtl_probe_class1_subnormals(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *wb = (uint8_t *)[wbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    ampk_mtl_op_args a;

    /* 1. EMBED F32 raw subnormal + signed-zero transport. */
    (void)ampk_mtl_e3_fill_probe_buf(wb, 128, 5);
    *(int32_t *)(void *)(sb + 128u) = 0;
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 1, 1) || memcmp(sb + 4096u, wb, 128u) != 0) return 0;

    /* 2. QUANT_A8 (A8_32) on all-subnormal block -> all-zero output matching CPU. */
    (void)ampk_mtl_e3_fill_probe_buf(sb + 256u, 128, 5);
    AMPK_MEMSET(sb + 6144u, 0xAA, AMPK_A8_32_BYTES);
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 0, 2) ||
        !ampk_open_e4_mem_is_zero(sb + 6144u, AMPK_A8_32_BYTES)) return 0;

    /* 3. Unfused KV_WRITE F16 negative subnormal & signed zero on K & V. */
    (void)ampk_mtl_e3_fill_probe_buf(sb + 8192u, 384, 6);
    const uint32_t *ku = (const uint32_t *)(const void *)(sb + 8192u);
    const uint32_t *vu = (const uint32_t *)(const void *)(sb + 8448u);
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 6, 2)) return 0;
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_load_u16(sb + 16384u + 2u * i) != ampk_f32_to_f16(ampk_bits_f32(ku[i])) ||
            ampk_load_u16(sb + 16448u + 2u * i) != ampk_f32_to_f16(ampk_bits_f32(vu[i]))) return 0;
    }

    /* 4. ARGMAX same-lane (tx=1) and cross-lane (tx=64) subnormal ordering. */
    for (uint32_t c = 0u; c < 3u; c++) {
        for (uint32_t mode = 0u; mode < 2u; mode++) {
            uint32_t am[4] = {0u, 0u, 0u, 0u};
            (void)ampk_mtl_e3_prep_argmax_probe(sb + 4096u, 256, am, 16, (int64_t)c, (int64_t)mode);
            AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
            AMPK_MEMSET(&a, 0, sizeof(a));
            a.in0_off = 4096u; a.dim0 = am[1];
            if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ARGMAX, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, am[0]) ||
                ctrl->status != 0u || ctrl->argmax_idx != am[2] || ampk_le32(sb + 8u) != am[3]) return 0;
        }
    }
    return 1;
}

/* Open-time Class 2 directional subnormal/transport witnesses (Addendum Section 6.2):
 * production ELEM MUL(0x80000001, 0x7E800000), HEAD_RMSNORM 2^-127, and fused-ROPE F16 KV_WRITE V. */
static int mtl_probe_class2_witnesses(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                                      id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *wb = (uint8_t *)[wbuf contents];

    /* 1. Production ELEM MUL(0x80000001, 0x7E800000) matching fl_ftz(params). */
    (void)ampk_mtl_e3_fill_probe_buf(sb + 256u, 1408, 7);
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 3, 9) ||
        !ampk_mtl_e3_verify_class2_mul(qe, (int64_t)sizeof(*qe), (int64_t)ampk_le32(sb + 4096u))) return 0;

    /* 2. Production HEAD_RMSNORM on x = [2^-127, 0, ...], eps = 2^-40, w = 1 -> 0x0A000000. */
    uint8_t tmp384[384];
    (void)ampk_mtl_e3_fill_probe_buf(tmp384, 256, 8);
    AMPK_MEMCPY(sb + 256u, tmp384, 128u); AMPK_MEMCPY(wb, tmp384 + 128u, 128u);
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 2, 3) || ampk_le32(sb + 4096u) != 0x0A000000u) return 0;

    /* 3. Production fused-ROPE F16 KV_WRITE with negative-subnormal V[0] = 0x80000001 -> 0x8000. */
    (void)ampk_mtl_e3_fill_probe_buf(tmp384, 384, 9);
    AMPK_MEMCPY(sb + 8192u, tmp384, 128u); AMPK_MEMCPY(sb + 8448u, tmp384 + 128u, 128u);
    AMPK_MEMCPY(wb + 1536u, tmp384 + 256u, 64u); AMPK_MEMCPY(wb + 1792u, tmp384 + 320u, 64u);
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 6, 3) || ampk_load_u16(sb + 16448u) != 0x8000u) return 0;
    for (uint32_t j = 0u; j < 16u; j++) {
        float ka = ampk_bits_f32(ampk_le32(tmp384 + 8u * j));
        float kb = ampk_bits_f32(ampk_le32(tmp384 + 8u * j + 4u));
        float k0 = ka * 0.8f - kb * 0.6f, k1 = ka * 0.6f + kb * 0.8f;
        if (ampk_load_u16(sb + 16384u + 4u * j) != ampk_f32_to_f16(k0) ||
            ampk_load_u16(sb + 16384u + 4u * j + 2u) != ampk_f32_to_f16(k1)) return 0;
    }
    return 1;
}

/* Open-time Class 3 decode probe for Q8_0 (34 B stride), Q4_K (144 B) and Q6_K (210 B) covering
 * packed ld16/ld32/ld64 + d4/u4/s4/m6/Z4 paths at odd-block offsets against scalar reference. */
static int mtl_probe_matmul_extra(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *wb = (uint8_t *)[wbuf contents];
    const float *got = (const float *)(const void *)(sb + 4096u);
    const uint32_t N = 4u;

    /* 1. Q8_0 L0 decode (K=32, N=4, 34-byte stride). */
    (void)ampk_mtl_e3_fill_probe_buf(wb, 256, 1);
    if (!mtl_run_probe_op(ctx, sbuf, wbuf, 8, 2)) return 0;
    for (uint32_t col = 0u; col < N; col++) {
        float yc = ampk_dot_q8_0_a8_32_scalar(wb + col * 34u, sb + 256u, 1u);
        if (ampk_f32_bits(got[col]) != ampk_f32_bits(yc)) return 0;
    }

    /* 2. Q4_K (144 B) and Q6_K (210 B) L0 decode (K=256, N=4) using A8_256 input. */
    float xk[256];
    for (uint32_t j = 0u; j < 256u; j++) xk[j] = ((j & 1u) ? -1.0f : 1.0f) * (0.25f + (float)(j & 7u) * 0.125f);
    if (ampk_quant_a8_256_scalar(xk, 256u, sb + 512u) != AMPK_OK) return 0;
    for (uint32_t ki = 0u; ki < 2u; ki++) {
        uint32_t bs = ki ? 210u : 144u;
        (void)ampk_mtl_e3_fill_probe_buf(wb, 1024, ki ? 3 : 2);
        if (!mtl_run_probe_op(ctx, sbuf, wbuf, 8, ki ? 4 : 3)) return 0;
        for (uint32_t col = 0u; col < N; col++) {
            float yc = ki ? ampk_dot_q6_k_a8_256_scalar(wb + col * bs, sb + 512u, 1u)
                          : ampk_dot_q4_k_a8_256_scalar(wb + col * bs, sb + 512u, 1u);
            if (ampk_f32_bits(got[col]) != ampk_f32_bits(yc)) return 0;
        }
    }
    return 1;
}

/* Open-time Class 3 compact decode (Q4_0/Q8_0/Q4_K/Q6_K) and simdgroup_float8x8 prefill check. */
static int mtl_probe_matmul(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                            id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *wb = (uint8_t *)[wbuf contents];
    const uint32_t K = 32u, N = 4u, M = 2u, nb = 1u;
    (void)ampk_mtl_e3_fill_probe_buf(wb, 256, 4);
    const float *bias = (const float *)(const void *)(wb + 128u);
    for (uint32_t r = 0u; r < M; r++) {
        float xf[32];
        for (uint32_t j = 0u; j < K; j++) xf[j] = (((r + j) & 1u) ? -1.0f : 1.0f) * (0.25f + (float)(j & 7u) * 0.125f);
        if (ampk_quant_a8_32_scalar(xf, K, sb + 256u + r * 36u) != AMPK_OK) return 0;
    }
    double u = 0x1p-24, eta = 0x1p-126, eps_min = 0x1p-149;
    double gK = ((double)(K + 4u) * u) / (1.0 - (double)(K + 4u) * u);
    double gB = ((double)(nb + 4u) * u) / (1.0 - (double)(nb + 4u) * u);
    int is_ftz = (qe->profile == AMPK_MTL_PROF_FTZ_V1);

    for (uint32_t pref = 0u; pref < 2u; pref++) {
        uint32_t n_rows = pref ? M : 1u;
        if (!mtl_run_probe_op(ctx, sbuf, wbuf, 8, (int64_t)pref)) return 0;
        for (uint32_t r = 0u; r < n_rows; r++) {
            const uint8_t *ar = sb + 256u + r * 36u;
            const float *got = (const float *)(const void *)(sb + 4096u + r * N * 4u);
            double da = (double)ampk_f16_to_f32(ampk_load_u16(ar));
            for (uint32_t col = 0u; col < N; col++) {
                const uint8_t *wr = wb + col * 18u;
                float yc = ampk_dot_q4_0_a8_32_scalar(wr, ar, nb) + bias[col];
                double dw = (double)ampk_f16_to_f32(ampk_load_u16(wr)), T = 0.0;
                for (uint32_t j = 0u; j < 32u; j++) {
                    int qw = (int)(j < 16u ? (wr[2u + j] & 15u) : (wr[2u + j - 16u] >> 4)) - 8;
                    double term = dw * (double)qw * da * (double)(int8_t)ar[4u + j];
                    T += (term < 0.0) ? -term : term;
                }
                double yg = (double)got[col], yr = (double)yc;
                double ayg = (yg < 0.0) ? -yg : yg, ayr = (yr < 0.0) ? -yr : yr;
                double diff = yg - yr; if (diff < 0.0) diff = -diff;
                double lim = (gK + gB) * T + (is_ftz ? 3.0 : 1.0) * (double)K * eta +
                             u * (ayg + ayr) + (is_ftz ? (3.0 * eta) : eps_min);
                if (!ampk_is_finite(got[col]) || diff > lim) return 0;
            }
        }
    }
    return mtl_probe_matmul_extra(ctx, sbuf, wbuf);
}

static int mtl_probe_exact_kernels(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                                   id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents];
    uint8_t *wb = (uint8_t *)[wbuf contents];
    AMPK_MEMSET(sb, 0, 32768u);
    AMPK_MEMSET(wb, 0, 2048u);
    float *x_in = (float *)(void *)(sb + 256u), *y_in = (float *)(void *)(sb + 1536u);
    float *w_f32 = (float *)(void *)wb, *b_f32 = (float *)(void *)(wb + 512u);
    float *cos_t = (float *)(void *)(wb + 1536u), *sin_t = (float *)(void *)(wb + 1792u);
    uint8_t *w_q8 = wb + 1024u;
    if (qe->profile == AMPK_MTL_PROF_FTZ_V1) {
        /* Fixed trace-normal vectors verified by exact pre-rounding oracle (Addendum Section 6.2). */
        ampk_metal_probe_ftz_vectors(x_in, y_in, w_f32, b_f32, w_q8, cos_t, sin_t);
    } else {
        uint32_t rng = 0x9E3779B9u;
        for (uint32_t i = 0u; i < 256u; i++) {
            rng = rng * 1664525u + 1013904223u; x_in[i] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0005f;
        }
        for (uint32_t i = 0u; i < 32u; i++) {
            rng = rng * 1664525u + 1013904223u; y_in[i] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0005f;
            w_f32[i] = 1.0f + (float)i * 0.01f; b_f32[i] = -0.1f + (float)i * 0.005f;
            w_q8[2u + i] = (uint8_t)(int8_t)((int32_t)(i * 7u) - 100);
        }
        for (uint32_t i = 0u; i < 16u; i++) { cos_t[i] = 0.8f; sin_t[i] = 0.6f; }
    }
    ampk_store_u16(w_q8, ampk_f32_to_f16(0.0625f));
    *(int32_t *)(void *)(sb + 128u) = 0;
    return mtl_probe_kernels_a(ctx, sbuf, wbuf, x_in, w_f32, w_q8) &&
           mtl_probe_kernels_b(ctx, sbuf, wbuf, x_in, y_in, w_f32) &&
           mtl_probe_attn_kv(ctx, qe, sbuf, wbuf, x_in) &&
           mtl_probe_class1_subnormals(ctx, sbuf, wbuf) &&
           mtl_probe_class2_witnesses(ctx, qe, sbuf, wbuf) &&
           mtl_probe_matmul(ctx, qe, sbuf, wbuf);
}

typedef struct {
    ampk_metal_ctx *ctx;
    const ampk_metal_qual_entry *qe;
} mtl_probe_env;

static int mtl_probe_fenv_body(void *p) {
    mtl_probe_env *pe = (mtl_probe_env *)p;
    static const uint32_t k_lens[5] = {256u, 256u, 64u, 32768u, 2048u};
    id<MTLBuffer> bs[5] = {nil, nil, nil, nil, nil};
    int ok = 1;
    for (int i = 0; i < 5; i++) {
        bs[i] = [pe->ctx->dev newBufferWithLength:k_lens[i] options:MTLResourceStorageModeShared];
        if (!bs[i]) ok = 0;
    }
    if (ok) ok = mtl_probe_math(pe->ctx, pe->qe, bs[0], bs[1], bs[2]) &&
                 mtl_probe_exact_kernels(pe->ctx, pe->qe, bs[3], bs[4]);
    for (int i = 4; i >= 0; i--) [bs[i] release];
    return ok ? AMPK_OK : AMPK_ERR_UNSUPPORTED;
}

static int mtl_run_open_probe(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe) {
    mtl_probe_env pe = {ctx, qe};
    return ampk_fenv_call(mtl_probe_fenv_body, &pe) == AMPK_OK;
}

/* Probe highest supported MTLGPUFamilyApple* descending (supportsFamily: is cumulative).
 * Bounded strictly to Apple GPU families defined by the active SDK & running OS so
 * MTL_DEBUG_LAYER=1 never sees an undefined MTLGPUFamily enum value. */
static uint32_t mtl_probe_highest_apple_family(id<MTLDevice> dev) {
    if (!dev) return AMPK_MTL_FAMILY_NONE;
    uint32_t max_fam = AMPK_MTL_FAMILY_APPLE8;
#if (defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000) || \
    (defined(__IPHONE_OS_VERSION_MAX_ALLOWED) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 170000)
    if (@available(macOS 14.0, iOS 17.0, *)) max_fam = (uint32_t)MTLGPUFamilyApple9;
#endif
#if (defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000) || \
    (defined(__IPHONE_OS_VERSION_MAX_ALLOWED) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000)
    if (@available(macOS 26.0, iOS 26.0, *)) max_fam = (uint32_t)MTLGPUFamilyApple10;
#endif
    for (uint32_t fam = max_fam; fam >= AMPK_MTL_FAMILY_APPLE1; fam--) {
        if ([dev supportsFamily:(MTLGPUFamily)fam]) return fam;
    }
    return AMPK_MTL_FAMILY_NONE;
}

/* Verify live MTLDevice highest Apple GPU family AND exact device name match qe (Addendum Section 2). */
static int mtl_check_device_binding(id<MTLDevice> dev, const ampk_metal_qual_entry *qe) {
    if (!dev || !qe || qe->highest_apple_gpu_family < AMPK_MTL_FAMILY_APPLE1 ||
        !qe->mtl_device_name || !qe->mtl_device_name[0]) return 0;
    uint32_t live_fam = 0u;
    const char *live_name = NULL;
    if (!ampk_metal_test_get_live_device_mock(&live_fam, &live_name)) {
        live_fam = mtl_probe_highest_apple_family(dev);
        NSString *ns_name = [dev name];
        live_name = ns_name ? [ns_name UTF8String] : NULL;
    }
    return live_fam == qe->highest_apple_gpu_family &&
           live_name != NULL && strcmp(live_name, qe->mtl_device_name) == 0;
}

/* Check OS support for MSL floating-point contraction control BEFORE creating any Metal object. */
static int mtl_has_contract_ctrl(void) {
#if (defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 150000) || \
    (defined(__IPHONE_OS_VERSION_MAX_ALLOWED) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 180000)
    if (@available(macOS 15.0, iOS 18.0, *)) return 1;
#endif
    return 0;
}

/* Compile embedded MSL once with fast-math OFF and contraction OFF; returns owned MTLLibrary or nil. */
static id<MTLLibrary> mtl_compile_library(id<MTLDevice> dev, uint32_t *out_reason) {
    const char *src_c = ampk_metal_msl_source();
    size_t src_len = ampk_metal_msl_len();
    if (!src_c || src_len == 0u) { *out_reason = AMPK_MTL_REJ_COMPILE; return nil; }
    if (!mtl_has_contract_ctrl()) { *out_reason = AMPK_MTL_REJ_NO_CONTRACT_CTRL; return nil; }
    MTLCompileOptions *opts = [[MTLCompileOptions alloc] init];
    if (!opts) { *out_reason = AMPK_MTL_REJ_COMPILE; return nil; }
#if (defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 150000) || \
    (defined(__IPHONE_OS_VERSION_MAX_ALLOWED) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 180000)
    if (@available(macOS 15.0, iOS 18.0, *)) {
        opts.mathMode = MTLMathModeSafe;
        opts.mathFloatingPointFunctions = MTLMathFloatingPointFunctionsPrecise;
    }
#endif
    NSString *src = [[NSString alloc] initWithBytesNoCopy:(void *)(uintptr_t)src_c length:(NSUInteger)src_len
                                                 encoding:NSUTF8StringEncoding freeWhenDone:NO];
    NSError *ns_err = nil;
    id<MTLLibrary> lib = src ? [dev newLibraryWithSource:src options:opts error:&ns_err] : nil;
    [src release];
    [opts release];
    if (!lib) *out_reason = AMPK_MTL_REJ_COMPILE;
    return lib;
}

static int mtl_check_buffer_limits(const ampk_model *m, id<MTLDevice> dev) {
    uint64_t max_buf = (uint64_t)[dev maxBufferLength], hook_max = ampk_metal_test_get_max_buf_hook();
    if (hook_max > 0u && hook_max < max_buf) max_buf = hook_max;
    if (max_buf == 0u) return 0;
    int tidx = m->pi.idx[AMPK_SEC_TENSORS];
    int64_t ten_sz = ((unsigned)tidx < AMPK_SLOTS) ? (int64_t)m->pi.sec[tidx].size : 0;
    return ampk_mtl_init_check_bufs(m->tensors_sec, ten_sz, NULL, 0, (int64_t)m->lay.r5_off, (int64_t)max_buf) == 0;
}

/* Create pipelines and no-copy slab + weight-span buffers inside ctx. Returns 1 on success. */
static int mtl_populate_ctx(ampk_metal_ctx *ctx, const ampk_model *m, id<MTLLibrary> lib, uint32_t *out_reason) {
    if (!(ctx->queue = [ctx->dev newCommandQueue])) { *out_reason = AMPK_MTL_REJ_PIPELINE; return 0; }
    for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) {
        NSString *name = [NSString stringWithUTF8String:k_pipe_names[p]];
        id<MTLFunction> fn = name ? [lib newFunctionWithName:name] : nil;
        NSError *ns_err = nil;
        ctx->pipes[p] = fn ? [ctx->dev newComputePipelineStateWithFunction:fn error:&ns_err] : nil;
        [fn release];
        if (!ctx->pipes[p] || [ctx->pipes[p] threadExecutionWidth] != 32u ||
            [ctx->pipes[p] maxTotalThreadsPerThreadgroup] < 128u) { *out_reason = AMPK_MTL_REJ_PIPELINE; return 0; }
    }
    ctx->slab_buf = [ctx->dev newBufferWithBytesNoCopy:(void *)m->slab_base length:(NSUInteger)m->lay.r5_off
                                               options:MTLResourceStorageModeShared deallocator:nil];
    if (!ctx->slab_buf) { *out_reason = AMPK_MTL_REJ_BUFFER_WRAP; return 0; }
    const uint8_t *sp = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * ampk_le32(m->tensors_sec);
    for (uint32_t i = 0u; i < ctx->nspans; i++) {
        uint64_t soff = ampk_le64(sp + 16ull * i), ssz = ampk_le64(sp + 16ull * i + 8u);
        ctx->span_bufs[i] = [ctx->dev newBufferWithBytesNoCopy:(void *)(uintptr_t)(m->weights_base + soff)
                                                       length:(NSUInteger)ssz options:MTLResourceStorageModeShared
                                                  deallocator:nil];
        if (!ctx->span_bufs[i]) { *out_reason = AMPK_MTL_REJ_BUFFER_WRAP; return 0; }
    }
    return 1;
}

/* Step 9 Metal initialization (serialized under g_mtl_open_mu). */
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    if (out_obj_created) *out_obj_created = 0;
    if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Metal init arguments");
    ampk_metal_open_lock();

    uint32_t reason = AMPK_MTL_OK;
    int rc = AMPK_ERR_UNSUPPORTED;
    const char *pre_msg = NULL;
    if (!ampk_metal_qual_entry_valid(qe)) {
        reason = AMPK_MTL_REJ_BAD_PROFILE; pre_msg = "invalid Metal qualification profile or binding";
    } else if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason)) {
        pre_msg = "plan outside Metal eligibility or envelope";
    } else if (!mtl_has_contract_ctrl()) {
        reason = AMPK_MTL_REJ_NO_CONTRACT_CTRL; pre_msg = "OS lacks MSL FP contraction control";
    } else {
        ampk_xxh64_state xs;
        ampk_xxh64_init(&xs);
        ampk_xxh64_update(&xs, (const uint8_t *)ampk_metal_msl_source(), ampk_metal_msl_len());
        uint64_t msl_h = ampk_xxh64_final(&xs);
        if (!ampk_metal_test_skip_msl_hash() &&
            (ampk_metal_msl_len() == 0u || msl_h != qe->msl_hash ||
             !qe->compile_opts_tag || strcmp(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG) != 0)) {
            reason = AMPK_MTL_REJ_MSL_HASH; pre_msg = "Metal MSL runtime hash or compile options tag mismatch";
        }
    }
    uint64_t fp_before = 0u;
    if (!pre_msg && !mtl_measure_fp(&fp_before)) {
        reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; pre_msg = "Metal init footprint query failed";
    }
    if (pre_msg) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, reason, 0u, 0u, qe);
        ampk_metal_open_unlock();
        return ampk_set_err(e, rc, pre_msg);
    }
    ampk_metal_ctx *ctx = NULL;

    @autoreleasepool {
        if (out_obj_created) *out_obj_created = 1;
        ampk_metal_test_notify_create();
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        id<MTLLibrary> lib = nil;
        if (!dev) { reason = AMPK_MTL_REJ_NO_DEVICE; }
        else if (!mtl_check_device_binding(dev, qe)) { reason = AMPK_MTL_REJ_DEVICE_BIND; }
        else if (!mtl_check_buffer_limits(m, dev)) { reason = AMPK_MTL_REJ_MAX_BUF_LEN; }
        else if ((lib = mtl_compile_library(dev, &reason)) != nil) {
            uint32_t ns = ampk_le32(m->tensors_sec + 4u);
            ctx = (ampk_metal_ctx *)calloc(1u, sizeof(ampk_metal_ctx) + (size_t)ns * sizeof(id<MTLBuffer>));
            if (!ctx) { reason = AMPK_MTL_REJ_BUDGET; rc = AMPK_ERR_MEMORY; }
            else {
                ctx->dev = dev; dev = nil; ctx->nspans = ns;
                int ok = mtl_populate_ctx(ctx, m, lib, &reason);
                [lib release]; lib = nil;
                if (ok && !mtl_run_open_probe(ctx, qe)) { reason = AMPK_MTL_REJ_PROBE; ok = 0; }
                if (ok) rc = AMPK_OK;
            }
        }
        [lib release];
        [dev release];
    }

    if (rc == AMPK_OK) {
        uint64_t map_w = (m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u;
        int fp_ok = 0;
        for (int tries = 0; tries < 2 && !fp_ok; tries++) {
            uint64_t fp_after = 0u;
            if (mtl_measure_fp(&fp_after) &&
                !ampk_mtl_e3_fp_over_limit((int64_t)qe->allowance_bytes, (int64_t)map_w,
                                           (int64_t)fp_before, (int64_t)fp_after)) fp_ok = 1;
        }
        if (!fp_ok) { reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; }
    }

    if (rc != AMPK_OK) {
        mtl_ctx_destroy(ctx);
        ampk_metal_fill_stats(&m->metal_stats, 0u, reason, 1u, 0u, qe);
        ampk_metal_open_unlock();
        const char *msg = (reason == AMPK_MTL_REJ_FOOTPRINT) ? "Metal init footprint exceeded allowance"
                        : (reason == AMPK_MTL_REJ_BUDGET) ? "Metal context allocation failed"
                                                          : "Metal initialization failed";
        return ampk_set_err(e, rc, msg);
    }

    m->metal_ctx = ctx;
    ampk_metal_fill_stats(&m->metal_stats, 1u, AMPK_MTL_OK, 1u, 0u, qe);
    ampk_metal_open_unlock();
    return AMPK_OK;
}

/* Resolve a validated buffer view to its slab byte offset and stride via metal_apple_e3_native.o. */
static void mtl_buf_view(const ampk_model *m, const uint8_t *views, uint32_t vid,
                         uint64_t *off_out, uint32_t *stride_out) {
    uint64_t io[3] = {m->lay.r2_off, (uint64_t)vid, 0u};
    int64_t vn = (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size - (int64_t)(views - m->plan_sec);
    int64_t mn = (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size;
    int ok = (int)ampk_mtl_e3_resolve_buf_view(views, vn, m->memplan_sec, mn, io, 24);
    *off_out = ok ? io[0] : 0u;
    *stride_out = ok ? (uint32_t)io[1] : 0u;
}

/* Resolve a validated tensor view to its span index, span-relative offsets and metadata via metal_apple_e3_native.o. */
static void mtl_ten_view(const ampk_model *m, const uint8_t *views, uint32_t vid, uint32_t *span_out,
                         uint64_t *wq_out, uint64_t *ws_out, uint32_t *dt_out, uint32_t *lay_out,
                         uint32_t *d0_out, uint32_t *rows_out) {
    uint64_t io[7] = {(uint64_t)vid, 0u, 0u, 0u, 0u, 0u, 0u};
    int64_t vn = (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size - (int64_t)(views - m->plan_sec);
    int64_t tn = (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    int ok = (int)ampk_mtl_e3_resolve_ten_view(views, vn, m->tensors_sec, tn, io, 56);
    if (!ok) io[0] = (uint64_t)UINT32_MAX;
    if (span_out) *span_out = (uint32_t)io[0];
    if (wq_out) *wq_out = ok ? io[1] : 0u;
    if (ws_out) *ws_out = ok ? io[2] : 0u;
    if (dt_out) *dt_out = ok ? (uint32_t)io[3] : 0u;
    if (lay_out) *lay_out = ok ? (uint32_t)io[4] : 0u;
    if (d0_out) *d0_out = ok ? (uint32_t)io[5] : 0u;
    if (rows_out) *rows_out = ok ? (uint32_t)io[6] : 0u;
}

/* Encode terminal LOGITS as QUANT_A8 on row n-1 into Region 4 + MATMUL_DECODE with FINITE check. */
static void mtl_encode_logits(const ampk_model *m, const ampk_metal_ctx *ctx,
                              id<MTLComputeCommandEncoder> enc, const uint8_t *views,
                              const uint32_t *v, uint32_t n) {
    ampk_mtl_e3_logits_in in72;
    uint32_t w_sp = UINT32_MAX;
    mtl_buf_view(m, views, v[0], &in72.row_off, &in72.row_str);
    mtl_ten_view(m, views, v[1], &w_sp, &in72.wq, &in72.ws, &in72.dt, &in72.lay, &in72.d0, &in72.d1);
    if (w_sp >= ctx->nspans) return;
    in72.gpu_off = m->lay.r0_gpu_off; in72.r4_off = m->lay.r4_off;
    in72.log_off = (uint64_t)(m->role_ptr[AMPK_ROLE_LOGITS_OUT] - m->slab_base); in72.n = n;
    ampk_mtl_op_args pair[2];
    uint32_t gx = (uint32_t)ampk_mtl_e3_build_logits_args(&in72, (int64_t)sizeof(in72), pair, (int64_t)sizeof(pair));
    [enc setComputePipelineState:ctx->pipes[AMPK_MTL_PIPE_QUANT_A8]];
    [enc setBytes:&pair[0] length:sizeof(pair[0]) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(1, 1, 1) threadsPerThreadgroup:MTLSizeMake(64, 1, 1)];
    [enc setComputePipelineState:ctx->pipes[AMPK_MTL_PIPE_MATMUL_DECODE]];
    [enc setBuffer:ctx->span_bufs[w_sp] offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
    [enc setBytes:&pair[1] length:sizeof(pair[1]) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(gx, 1, 1) threadsPerThreadgroup:MTLSizeMake(128, 1, 1)];
}

/* Encode one validated STEP op onto the single active compute encoder (decoded via metal_apple_e3_native.o). */
static void mtl_encode_op(const ampk_model *m, const ampk_metal_ctx *ctx, id<MTLComputeCommandEncoder> enc,
                          const uint8_t *views, const uint8_t *o, uint32_t pos, uint32_t n, int run_terminal) {
    ampk_mtl_e3_op_desc dsc;
    dsc.r2_off = m->lay.r2_off; dsc.r3_off = m->lay.r3_off; dsc.r0_gpu_off = m->lay.r0_gpu_off;
    dsc.kv_layer_stride = m->lay.kv_layer_stride; dsc.kv_side_stride = m->lay.kv_side_stride;
    dsc.kv_head_stride = m->lay.kv_head_stride; dsc.kv_row_bytes = (uint32_t)m->lay.kv_row_bytes;
    dsc.emb = ampk_meta32(&m->pi, AMPK_M_EMBED); dsc.heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    dsc.kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS); dsc.hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    dsc.rope_mode = ampk_meta32(&m->pi, AMPK_M_ROPE_MODE); dsc.kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
    dsc.pos = pos; dsc.n_rows = n; dsc.pad_m = 0u;
    AMPK_MEMCPY(dsc.op64, o, 64u);
    int64_t vn = (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size - (int64_t)(views - m->plan_sec);
    int64_t mn = (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size;
    int64_t tn = (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    int64_t rc = ampk_mtl_e3_op_pass1(views, vn, m->memplan_sec, mn, &dsc, (int64_t)sizeof(dsc));
    if (rc == 2) {
        if (run_terminal) {
            uint32_t v[6];
            for (uint32_t k = 0u; k < 6u; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);
            mtl_encode_logits(m, ctx, enc, views, v, n);
        }
        return;
    }
    if (rc != 1) return;
    (void)ampk_mtl_e3_op_pass2(views, vn, m->tensors_sec, tn, &dsc, (int64_t)sizeof(dsc));

    [enc setComputePipelineState:ctx->pipes[dsc.pipe]];
    if (dsc.w_sp < ctx->nspans) [enc setBuffer:ctx->span_bufs[dsc.w_sp] offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
    if (dsc.aux_sp < ctx->nspans) [enc setBuffer:ctx->span_bufs[dsc.aux_sp] offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
    [enc setBytes:&dsc.a length:sizeof(dsc.a) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(dsc.gx, dsc.gy, 1) threadsPerThreadgroup:MTLSizeMake(dsc.tx, 1, 1)];
}

static void mtl_encode_argmax(const ampk_model *m, const ampk_metal_ctx *ctx,
                              id<MTLComputeCommandEncoder> enc, uint32_t vocab) {
    ampk_mtl_op_args aa;
    AMPK_MEMSET(&aa, 0, sizeof(aa));
    aa.status_off = m->lay.r0_gpu_off;
    aa.in0_off = (uint64_t)(m->role_ptr[AMPK_ROLE_LOGITS_OUT] - m->slab_base);
    aa.dim0 = vocab;
    NSUInteger tx = ([ctx->pipes[AMPK_MTL_PIPE_ARGMAX] maxTotalThreadsPerThreadgroup] >= 256u) ? 256u : 32u;
    [enc setComputePipelineState:ctx->pipes[AMPK_MTL_PIPE_ARGMAX]];
    [enc setBytes:&aa length:sizeof(aa) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(1, 1, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
}

static inline int mtl_commit_and_track(ampk_model *m, id<MTLCommandBuffer> cmd, id<MTLComputeCommandEncoder> enc,
                                       int has_fp0, uint64_t fp0) {
    uint64_t fp1 = 0u;
    [enc endEncoding]; [cmd commit]; [cmd waitUntilCompleted];
    int ok = ([cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil);
    if (has_fp0 && mtl_measure_fp(&fp1) && fp1 > fp0 && fp1 - fp0 > m->metal_stats.step_metal_bytes) {
        m->metal_stats.step_metal_bytes = fp1 - fp0;
    }
    return ok;
}
static inline id<MTLComputeCommandEncoder> mtl_begin_enc(const ampk_metal_ctx *ctx, id<MTLCommandBuffer> *out_cmd) {
    id<MTLCommandBuffer> cmd = [ctx->queue commandBuffer];
    id<MTLComputeCommandEncoder> enc = cmd ? [cmd computeCommandEncoder] : nil;
    *out_cmd = cmd;
    if (enc) {
        [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_SLAB];
        [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
        [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
    }
    return enc;
}

/* Execute all STEP ops serially in ONE command buffer + ONE compute encoder (Section 6.3, 8.4).
 * When run_terminal is set and no logit mask is active, fuses terminal greedy ARGMAX into the same
 * command buffer so ampk_metal_sample_argmax avoids a second GPU round-trip on every decode token. */
int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    if (!m || !m->metal_ctx) return AMPK_ERR_BACKEND;
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx;
    ctx->cached_argmax_valid = 0u;
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    if (ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_STEP)) return AMPK_ERR_BACKEND;

    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS), nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    int fuse_argmax = (run_terminal && !m->role_ptr[AMPK_ROLE_LOGIT_MASK] && m->role_ptr[AMPK_ROLE_LOGITS_OUT]);
    const uint8_t *views = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np, *ops = views + 32ull * nv;
    uint64_t fp0 = 0u;
    int has_fp0 = mtl_measure_fp(&fp0), cmd_ok = 0;
    @autoreleasepool {
        id<MTLCommandBuffer> cmd = nil;
        id<MTLComputeCommandEncoder> enc = mtl_begin_enc(ctx, &cmd);
        if (cmd && enc) {
            for (uint32_t idx = 0u; idx < m->step_op_count; idx++) {
                mtl_encode_op(m, ctx, enc, views, ops + 64ull * (m->step_first_op + idx), pos, n, run_terminal);
            }
            if (fuse_argmax) mtl_encode_argmax(m, ctx, enc, vocab);
            cmd_ok = mtl_commit_and_track(m, cmd, enc, has_fp0, fp0);
        }
    }
    if (!cmd_ok) return AMPK_ERR_BACKEND;
    if (ctrl->status != 0u) return (int)ctrl->status;
    if (fuse_argmax && ctrl->argmax_idx < vocab) {
        ctx->cached_argmax_valid = 1u;
        ctx->cached_argmax_idx = ctrl->argmax_idx;
    }
    return AMPK_OK;
}

/* Dispatch greedy GPU argmax over LOGITS_OUT without modifying model state on error (Section 8.4). */
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    if (!m || !m->metal_ctx || !out_token) return AMPK_ERR_BACKEND;
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx;
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    if (ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_SAMPLE)) return AMPK_ERR_BACKEND;
    if (ctx->cached_argmax_valid && ctx->cached_argmax_idx < vocab) {
        *out_token = (int32_t)ctx->cached_argmax_idx;
        return AMPK_OK;
    }
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    uint64_t fp0 = 0u;
    int has_fp0 = mtl_measure_fp(&fp0), cmd_ok = 0;
    @autoreleasepool {
        id<MTLCommandBuffer> cmd = nil;
        id<MTLComputeCommandEncoder> enc = mtl_begin_enc(ctx, &cmd);
        if (cmd && enc) {
            mtl_encode_argmax(m, ctx, enc, vocab);
            cmd_ok = mtl_commit_and_track(m, cmd, enc, has_fp0, fp0);
        }
    }
    if (!cmd_ok) return AMPK_ERR_BACKEND;
    if (ctrl->status != 0u) return (int)ctrl->status;
    if (ctrl->argmax_idx >= vocab) return AMPK_ERR_BACKEND;
    *out_token = (int32_t)ctrl->argmax_idx;
    return AMPK_OK;
}

void ampk_metal_close(ampk_model *m) {
    if (!m) return;
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx;
    m->metal_ctx = NULL;
    m->metal_active = 0u;
    m->metal_stats.active = 0u;
    m->metal_stats.profile = AMPK_MTL_PROF_NONE;
    mtl_ctx_destroy(ctx);
}

#endif /* defined(__APPLE__) */
