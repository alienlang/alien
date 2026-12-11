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
    uint32_t cached_argmax_valid;
    uint32_t cached_argmax_idx;
    uint32_t nspans;
    id<MTLBuffer> span_bufs[];
} ampk_metal_ctx;

static const char *const k_pipe_names[AMPK_MTL_PIPELINE_COUNT] = {
    "ampk_k_embed",
    "ampk_k_norm",
    "ampk_k_head_rmsnorm",
    "ampk_k_quant_a8",
    "ampk_k_matmul_decode",
    "ampk_k_matmul_prefill",
    "ampk_k_elem",
    "ampk_k_rope",
    "ampk_k_kv_write",
    "ampk_k_attn",
    "ampk_k_argmax",
    "ampk_k_probe_math"
};

static int mtl_measure_fp(uint64_t *out_bytes) {
    if (ampk_metal_test_has_footprint_hook()) {
        return ampk_metal_test_measure_footprint(out_bytes);
    }
    return ampk_apple_phys_footprint(out_bytes, NULL, NULL);
}

static void mtl_ctx_destroy(ampk_metal_ctx *ctx) {
    if (!ctx) return;
    @autoreleasepool {
        for (uint32_t i = 0u; i < ctx->nspans; i++) {
            if (ctx->span_bufs[i]) {
                [ctx->span_bufs[i] release];
                ctx->span_bufs[i] = nil;
            }
        }
        if (ctx->slab_buf) { [ctx->slab_buf release]; ctx->slab_buf = nil; }
        for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) {
            if (ctx->pipes[p]) { [ctx->pipes[p] release]; ctx->pipes[p] = nil; }
        }
        if (ctx->queue) { [ctx->queue release]; ctx->queue = nil; }
        if (ctx->dev) { [ctx->dev release]; ctx->dev = nil; }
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

/* Verify buffer-loaded 5-tuple hardware probe output against the qualification entry's profile. */
static int mtl_verify_ftz_params(const ampk_metal_qual_entry *qe, const uint32_t *ou) {
    if (ou[0] != 0x00800000u || ou[1] != 0x00800000u || ou[2] != 0x00800000u) return 0;
    if (qe->profile == AMPK_MTL_PROF_STRICT) {
        return ou[3] == 0x80400000u && ou[4] == 0x80000001u &&
               ou[7] == 0x3F800000u && ou[8] == 0x00800001u &&
               ou[10] == 1u && ou[11] == 1u;
    }
    if (qe->profile != AMPK_MTL_PROF_FTZ_V1) return 0;
    uint32_t fz = (qe->ftz.ftz_sign == AMPK_FTZ_SIGN_SIGNED) ? 0x80000000u : 0x00000000u;
    if (ou[3] != fz || ou[4] != fz) return 0;
    uint32_t w1 = (qe->ftz.tininess_rule == AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT) ? 0x00800000u : 0x00000000u;
    uint32_t w2 = (qe->ftz.tininess_rule == AMPK_FTZ_TINY_BEFORE_ROUNDING) ? 0x00000000u : 0x00800000u;
    if (ou[5] != w1 || ou[6] != w2) return 0;
    if (qe->ftz.input_daz) {
        uint32_t dz = (qe->ftz.daz_sign == AMPK_FTZ_SIGN_SIGNED) ? 0x80000000u : 0x00000000u;
        if (ou[7] != 0x00000000u || ou[8] != 0x00800000u || ou[9] != dz) return 0;
    } else {
        if (ou[7] != 0x3F800000u || ou[8] != 0x00800001u) return 0;
    }
    uint32_t cw = qe->ftz.compare_daz ? 0u : 1u;
    return ou[10] == cw && ou[11] == cw;
}

/* Open-time compact math probe (Section 8.4 + Addendum Section 6.2): contraction, div/sqrt,
 * eta preservation, pure no-arithmetic float round-trip, and directional STRICT / 5-tuple FTZ pin. */
static int mtl_probe_math(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                          id<MTLBuffer> ibuf, id<MTLBuffer> obuf, id<MTLBuffer> cbuf) {
    uint32_t *in_u = (uint32_t *)[ibuf contents];
    uint32_t *out_u = (uint32_t *)[obuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)[cbuf contents];
    ampk_mtl_probe_args pa;

    /* 1. Contraction detector: (1 + 2^-13) * (1 - 2^-13) - 1 == 0.0f exact (not -2^-26). */
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&pa, 0, sizeof(pa));
    in_u[0] = 0x3F800400u; in_u[1] = 0x3F7FF800u; in_u[2] = 0x3F800000u;
    pa.mode = AMPK_MTL_PROBE_CONTRACT; pa.count = 3u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 1u) ||
        ctrl->status != 0u || out_u[0] != 0x00000000u) return 0;

    /* 2. Division hard cases incl. subnormal-boundary 0x00000001 / 0x3f2aaaab == 0x00000001. */
    static const uint32_t div_pairs[16] = {
        0x00000001u, 0x3f2aaaabu, 0x3f800000u, 0x40400000u,
        0x00000003u, 0x40400000u, 0x00800001u, 0x40000000u,
        0x7f7fffffu, 0x3f000001u, 0x00000001u, 0x3f800001u,
        0x3f800001u, 0x3f800003u, 0x80000000u, 0x3f800000u
    };
    AMPK_MEMCPY(in_u, div_pairs, sizeof(div_pairs));
    pa.mode = AMPK_MTL_PROBE_DIV_BATCH; pa.count = 8u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u || out_u[0] != 0x00000001u) return 0;
    for (uint32_t i = 0u; i < 8u; i++) {
        volatile float va = ampk_bits_f32(div_pairs[2u * i]);
        volatile float vb = ampk_bits_f32(div_pairs[2u * i + 1u]);
        if (out_u[i] != ampk_f32_bits(va / vb)) return 0;
    }

    /* 3. Square-root hard cases bit-for-bit against exact IEEE-754 ampk_sqrt_f32. */
    static const uint32_t sqrt_in[12] = {
        0x00000000u, 0x80000000u, 0x00000001u, 0x007fffffu,
        0x00800000u, 0x3f800000u, 0x40000000u, 0x40400000u,
        0x7f7fffffu, 0x3f800001u, 0x5a5a5a5au, 0x2b3c4d5eu
    };
    AMPK_MEMCPY(in_u, sqrt_in, sizeof(sqrt_in));
    pa.mode = AMPK_MTL_PROBE_SQRT_BATCH; pa.count = 12u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    for (uint32_t i = 0u; i < 12u; i++) {
        if (out_u[i] != ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(sqrt_in[i])))) return 0;
    }

    /* 4. Buffer-loaded 5-tuple & eta preservation probe (STRICT vs FTZ_V1 directional pin). */
    ampk_metal_probe_ftz_p5(in_u);
    AMPK_MEMSET(out_u, 0x5A, 48u);
    pa.mode = AMPK_MTL_PROBE_FTZ_PARAMS; pa.count = 24u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u || !mtl_verify_ftz_params(qe, out_u)) return 0;

    if (qe->profile == AMPK_MTL_PROF_STRICT) {
        static const uint32_t sub_in[8] = {
            0x20000000u, 0x1f800000u, 0x00000001u, 0x00000002u,
            0x00800001u, 0x00800000u, 0x00000001u, 0x3f2aaaabu
        };
        AMPK_MEMCPY(in_u, sub_in, sizeof(sub_in));
        AMPK_MEMSET(out_u, 0x5A, 16u);
        pa.mode = AMPK_MTL_PROBE_SUBNORMAL; pa.count = 8u;
        if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
            ctrl->status != 0u || out_u[0] != 0x00400000u || out_u[1] != 0x00000003u ||
            out_u[2] != 0x00000001u || out_u[3] != 0x00000001u) return 0;
    }

    /* 5. Pure no-arithmetic float round-trip (device -> threadgroup -> simd_shuffle_xor -> device). */
    static const uint32_t rt_in[6] = {
        0x00000001u, 0x80000001u, 0x00400000u, 0x807FFFFFu, 0x80000000u, 0x00000000u
    };
    AMPK_MEMCPY(in_u, rt_in, sizeof(rt_in));
    AMPK_MEMSET(out_u, 0x5A, sizeof(rt_in));
    pa.mode = AMPK_MTL_PROBE_FLOAT_RT; pa.count = 6u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    for (uint32_t i = 0u; i < 6u; i++) {
        if (out_u[i] != rt_in[i]) return 0;
    }

    /* 6. Buffer-loaded Metal-only primitives probe (ld16/ld32/ld64/d4/u4/s4 at odd 18/34/210 B offsets). */
    uint8_t *ib = (uint8_t *)in_u;
    for (uint32_t k = 0u; k < 256u; k++) ib[k] = (uint8_t)((k * 73u + 19u) & 0xFFu);
    ib[34] = 0x80u; ib[35] = 0xFFu; ib[36] = 0x7Fu; ib[37] = 0x01u;
    ib[18] = 0xFFu; ib[19] = 0x80u; ib[20] = 0x02u; ib[21] = 0x7Fu;
    ib[210] = 0xFEu; ib[211] = 0x81u; ib[212] = 0x7Eu; ib[213] = 0x00u;
    ib[214] = 0x03u; ib[215] = 0x80u; ib[216] = 0xFFu; ib[217] = 0x40u;
    AMPK_MEMSET(out_u, 0x5A, 40u);
    pa.mode = AMPK_MTL_PROBE_PRIMS; pa.count = 256u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    uint32_t w0 = (uint32_t)ampk_load_u16(ib + 34u) | ((uint32_t)ampk_load_u16(ib + 18u) << 16);
    if (out_u[0] != w0 || out_u[1] != ampk_load_u32(ib + 34u) ||
        out_u[2] != ampk_load_u32(ib + 34u) || out_u[3] != ampk_load_u32(ib + 38u)) return 0;
    static const uint32_t o0[2] = {34u, 210u}, o1[2] = {18u, 214u};
    for (uint32_t k = 0u; k < 2u; k++) {
        int32_t sd = 0, ud = 0, ss = 0;
        for (uint32_t j = 0u; j < 4u; j++) {
            int32_t wb0 = (int32_t)(int8_t)ib[o0[k] + j], ub0 = (int32_t)ib[o0[k] + j];
            int32_t ab0 = (int32_t)(int8_t)ib[o1[k] + j];
            sd += wb0 * ab0; ud += ub0 * ab0; ss += wb0;
        }
        if (out_u[4u + k * 3u] != (uint32_t)sd || out_u[5u + k * 3u] != (uint32_t)ud ||
            out_u[6u + k * 3u] != (uint32_t)ss) return 0;
    }
    return 1;
}

/* Open-time compact exact-kernel probe part A: QUANT_A8 (A8_32/A8_256), EMBED, RMSNORM,
 * LAYERNORM (bias + fused A8_32), and HEAD_RMSNORM (Section 8.4). */
static int mtl_probe_kernels_a(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf,
                               const float *x_in, const float *w_f32, const uint8_t *w_q8) {
    uint8_t *sb = (uint8_t *)[sbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    float *out_f = (float *)(void *)(sb + 4096u);
    uint8_t *out_a8 = sb + 6144u;
    ampk_mtl_op_args a;

    /* QUANT_A8 (A8_32 and A8_256) vs CPU scalar. */
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.out_off = 6144u; a.in0_stride = 1024u; a.out_stride = 36u;
    a.op = AMPK_OP_QUANT_A8; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = 32u;
    uint8_t ref32[AMPK_A8_32_BYTES], ref256[AMPK_A8_256_BYTES];
    if (ampk_quant_a8_32_scalar(x_in, 32u, ref32) != AMPK_OK) return 0;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_QUANT_A8, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u || memcmp(out_a8, ref32, sizeof(ref32)) != 0) return 0;
    a.out_stride = AMPK_A8_256_BYTES; a.flags = AMPK_OPF_QUANT_A8_256; a.dim0 = 256u;
    if (ampk_quant_a8_256_scalar(x_in, 256u, ref256) != AMPK_OK) return 0;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_QUANT_A8, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u || memcmp(out_a8, ref256, sizeof(ref256)) != 0) return 0;

    /* EMBED (Q8_0 layout 0) vs CPU dequant. */
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 128u; a.out_off = 4096u; a.wq_off = 1024u; a.in0_stride = 4u; a.out_stride = 128u;
    a.op = AMPK_OP_EMBED; a.n_rows = 1u; a.dim0 = 32u; a.dim1 = 1u; a.dt = AMPK_DT_Q8_0;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_EMBED, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    float dq = ampk_f16_to_f32(ampk_load_u16(w_q8));
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_f32_bits(out_f[i]) != ampk_f32_bits(dq * (float)(int8_t)w_q8[2u + i])) return 0;
    }

    /* RMSNORM + HEAD_RMSNORM + LAYERNORM (bias + fused A8_32) vs CPU 8-partial reference. */
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.out_off = 4096u; a.wq_off = 0u; a.in0_stride = 128u; a.out_stride = 128u;
    a.op = AMPK_OP_RMSNORM; a.n_rows = 1u; a.dim0 = 32u; a.f0 = 1e-5f;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_NORM, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    float denom = ampk_sqrt_f32(ampk_sum_sq_f32(x_in, 32u) * (1.0f / 32.0f) + 1e-5f);
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_f32_bits(out_f[i]) != ampk_f32_bits((x_in[i] / denom) * w_f32[i])) return 0;
    }
    AMPK_MEMCPY(out_f, x_in, 128u);
    a.in0_off = 4096u; a.op = AMPK_OP_HEAD_RMSNORM; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_HEAD_RMSNORM, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_f32_bits(out_f[i]) != ampk_f32_bits((x_in[i] / denom) * w_f32[i])) return 0;
    }
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.out_off = 6144u; a.wq_off = 0u; a.aux_off = 512u;
    a.in0_stride = 128u; a.out_stride = 36u; a.op = AMPK_OP_LAYERNORM;
    a.flags = AMPK_OPF_BIAS | AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = 32u; a.f0 = 1e-5f;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_NORM, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    const float *b_f32 = (const float *)(const void *)((const uint8_t *)[wbuf contents] + 512u);
    float mean = ampk_sum_f32(x_in, 32u) * (1.0f / 32.0f), p8[8] = {0}, ltmp[32];
    for (uint32_t i = 0u; i < 32u; i++) { float d = x_in[i] - mean; p8[i & 7u] += d * d; }
    float ldn = ampk_sqrt_f32((((p8[0] + p8[1]) + (p8[2] + p8[3])) + ((p8[4] + p8[5]) + (p8[6] + p8[7]))) * (1.0f / 32.0f) + 1e-5f);
    for (uint32_t i = 0u; i < 32u; i++) ltmp[i] = ((x_in[i] - mean) / ldn) * w_f32[i] + b_f32[i];
    if (ampk_quant_a8_32_scalar(ltmp, 32u, ref32) != AMPK_OK || memcmp(out_a8, ref32, sizeof(ref32)) != 0) return 0;
    return 1;
}

/* Open-time compact exact-kernel probe part B: ADD, MUL, SILU, SWIGLU (plain+fused), GELU(0/1/2),
 * POS_EMBED, ROPE (NORMAL + NEOX), and ARGMAX (Section 8.4). */
static int mtl_probe_kernels_b(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf,
                               float *x_in, const float *y_in, const float *w_f32) {
    uint8_t *sb = (uint8_t *)[sbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    float *out_f = (float *)(void *)(sb + 4096u);
    uint8_t *out_a8 = sb + 6144u;
    ampk_mtl_op_args a;

    /* ADD, MUL, SILU, GELU(0/1/2), POS_EMBED, SWIGLU (plain + fused A8_32). */
    const uint32_t ops[8] = {AMPK_OP_ADD, AMPK_OP_MUL, AMPK_OP_SILU, AMPK_OP_GELU, AMPK_OP_GELU, AMPK_OP_GELU, AMPK_OP_POS_EMBED, AMPK_OP_SWIGLU};
    const uint32_t vars[8] = {0u, 0u, 0u, 0u, 1u, 2u, 0u, 0u};
    for (uint32_t k = 0u; k < 8u; k++) {
        AMPK_MEMSET(&a, 0, sizeof(a));
        a.in0_off = 256u; a.in1_off = 1536u; a.out_off = 4096u; a.wq_off = 0u;
        a.in0_stride = 256u; a.in1_stride = 128u; a.out_stride = 128u;
        a.op = ops[k]; a.n_rows = 1u; a.dim0 = 32u; a.dim1 = vars[k];
        if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ELEM, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
            ctrl->status != 0u) return 0;
        for (uint32_t i = 0u; i < 32u; i++) {
            float ref = (ops[k] == AMPK_OP_ADD) ? (x_in[i] + y_in[i])
                      : (ops[k] == AMPK_OP_MUL) ? (x_in[i] * y_in[i])
                      : (ops[k] == AMPK_OP_SILU) ? ampk_silu_f32(x_in[i])
                      : (ops[k] == AMPK_OP_GELU) ? ampk_gelu_f32(x_in[i], vars[k])
                      : (ops[k] == AMPK_OP_POS_EMBED) ? (x_in[i] + w_f32[i])
                                                      : (ampk_silu_f32(x_in[i]) * x_in[32u + i]);
            if (ampk_f32_bits(out_f[i]) != ampk_f32_bits(ref)) return 0;
        }
    }
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.out_off = 6144u; a.in0_stride = 256u; a.out_stride = 36u;
    a.op = AMPK_OP_SWIGLU; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = 32u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ELEM, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    float stmp[32]; uint8_t sref[AMPK_A8_32_BYTES];
    for (uint32_t i = 0u; i < 32u; i++) stmp[i] = ampk_silu_f32(x_in[i]) * x_in[32u + i];
    if (ampk_quant_a8_32_scalar(stmp, 32u, sref) != AMPK_OK || memcmp(out_a8, sref, sizeof(sref)) != 0) return 0;

    /* ROPE (NORMAL and NEOX) vs CPU. */
    for (uint32_t mode = AMPK_ROPE_NORMAL; mode <= AMPK_ROPE_NEOX; mode++) {
        AMPK_MEMCPY(out_f, x_in, 128u);
        AMPK_MEMSET(&a, 0, sizeof(a));
        a.in0_off = 4096u; a.out_off = 4096u; a.wq_off = 1536u; a.aux_off = 1792u;
        a.in0_stride = 128u; a.out_stride = 128u; a.op = AMPK_OP_ROPE; a.n_rows = 1u;
        a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u; a.layout = mode;
        if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ROPE, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
            ctrl->status != 0u) return 0;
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
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 4096u; a.dim0 = 32u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ARGMAX, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u || ctrl->argmax_idx != 5u) return 0;
    return 1;
}

/* Open-time multi-tile (vs = 66, crossing 64-pos tile boundary) KV_WRITE + ATTN probe for
 * BOTH F16 and Q8_0 KV caches, exercising adot, fmx, expdiff, 8-partial sum, tile fold & div.
 * Under FTZ_V1 uses fixed trace-normal KV vectors; under STRICT retains randomized LCG vectors. */
static int mtl_probe_attn_kv(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                             id<MTLBuffer> sbuf, id<MTLBuffer> wbuf, const float *x_in) {
    uint8_t *sb = (uint8_t *)[sbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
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
                    rng = rng * 1664525u + 1013904223u;
                    kv[j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0001f;
                    rng = rng * 1664525u + 1013904223u;
                    vv[j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0001f;
                }
            }
            if (p == vs - 1u) {
                /* Exercise GPU KV_WRITE on the final position for both F16 and Q8_0! */
                AMPK_MEMCPY(sb + 8192u, kv, 128u);
                AMPK_MEMCPY(sb + 8448u, vv, 128u);
                ampk_mtl_op_args kw;
                AMPK_MEMSET(&kw, 0, sizeof(kw));
                kw.in0_off = 8192u; kw.in1_off = 8448u; kw.in0_stride = 128u; kw.in1_stride = 128u;
                kw.kv_base_off = kv_off; kw.kv_side_stride = side_str; kw.kv_head_stride = side_str;
                kw.kv_row_bytes = kv_rb; kw.op = AMPK_OP_KV_WRITE; kw.n_rows = 1u; kw.pos = p;
                kw.dim0 = 1u; kw.dim1 = 1u; kw.dim2 = hd; kw.dt = q8 ? AMPK_DT_Q8_0 : AMPK_DT_F16;
                if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_KV_WRITE, sbuf, wbuf, wbuf, &kw, sizeof(kw), 1u, 32u) ||
                    ctrl->status != 0u) return 0;
                /* Verify GPU KV_WRITE output bit-for-bit against CPU for both F16 and Q8_0. */
                if (!q8) {
                    for (uint32_t j = 0u; j < hd; j++) {
                        if (ampk_load_u16(kbase + p * kv_rb + 2u * j) != ampk_f32_to_f16(kv[j]) ||
                            ampk_load_u16(vbase + p * kv_rb + 2u * j) != ampk_f32_to_f16(vv[j])) return 0;
                    }
                } else {
                    uint8_t rk[AMPK_A8_32_BYTES], rv[AMPK_A8_32_BYTES];
                    if (ampk_quant_a8_32_scalar(kv, hd, rk) != AMPK_OK ||
                        ampk_quant_a8_32_scalar(vv, hd, rv) != AMPK_OK) return 0;
                    if (kbase[p * kv_rb] != rk[0] || kbase[p * kv_rb + 1u] != rk[1] ||
                        memcmp(kbase + p * kv_rb + 2u, rk + 4u, 32u) != 0 ||
                        vbase[p * kv_rb] != rv[0] || vbase[p * kv_rb + 1u] != rv[1] ||
                        memcmp(vbase + p * kv_rb + 2u, rv + 4u, 32u) != 0) return 0;
                }
            } else if (!q8) {
                for (uint32_t j = 0u; j < hd; j++) {
                    ampk_store_u16(kbase + p * kv_rb + 2u * j, ampk_f32_to_f16(kv[j]));
                    ampk_store_u16(vbase + p * kv_rb + 2u * j, ampk_f32_to_f16(vv[j]));
                }
            } else {
                uint8_t a8[AMPK_A8_32_BYTES];
                if (ampk_quant_a8_32_scalar(kv, hd, a8) != AMPK_OK) return 0;
                kbase[p * kv_rb] = a8[0]; kbase[p * kv_rb + 1u] = a8[1];
                AMPK_MEMCPY(kbase + p * kv_rb + 2u, a8 + 4u, 32u);
                if (ampk_quant_a8_32_scalar(vv, hd, a8) != AMPK_OK) return 0;
                vbase[p * kv_rb] = a8[0]; vbase[p * kv_rb + 1u] = a8[1];
                AMPK_MEMCPY(vbase + p * kv_rb + 2u, a8 + 4u, 32u);
            }
        }
        ampk_mtl_op_args aa;
        AMPK_MEMSET(&aa, 0, sizeof(aa));
        aa.in0_off = 256u; aa.out_off = 4096u; aa.in0_stride = 128u; aa.out_stride = 128u;
        aa.kv_base_off = kv_off; aa.kv_side_stride = side_str; aa.kv_head_stride = side_str;
        aa.kv_row_bytes = kv_rb; aa.op = AMPK_OP_ATTN; aa.n_rows = 1u; aa.pos = vs - 1u;
        aa.dim0 = 1u; aa.dim1 = 1u; aa.dim2 = hd; aa.dt = q8 ? AMPK_DT_Q8_0 : AMPK_DT_F16; aa.f0 = scale;
        if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ATTN, sbuf, wbuf, wbuf, &aa, sizeof(aa), 1u, 128u) ||
            ctrl->status != 0u) return 0;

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
    uint8_t *sb = (uint8_t *)[sbuf contents];
    uint8_t *wb = (uint8_t *)[wbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    ampk_mtl_op_args a;
    static const uint32_t subs[6] = {
        0x00000001u, 0x80000001u, 0x00400000u, 0x807FFFFFu, 0x80000000u, 0x00000000u
    };

    /* 1. EMBED F32 raw subnormal + signed-zero transport. */
    uint32_t *wu = (uint32_t *)(void *)wb;
    for (uint32_t i = 0u; i < 32u; i++) wu[i] = subs[i % 6u];
    *(int32_t *)(void *)(sb + 128u) = 0;
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 128u; a.out_off = 4096u; a.wq_off = 0u; a.in0_stride = 4u; a.out_stride = 128u;
    a.op = AMPK_OP_EMBED; a.n_rows = 1u; a.dim0 = 32u; a.dim1 = 1u; a.dt = AMPK_DT_F32;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_EMBED, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    const uint32_t *ou = (const uint32_t *)(const void *)(sb + 4096u);
    for (uint32_t i = 0u; i < 32u; i++) if (ou[i] != wu[i]) return 0;

    /* 2. QUANT_A8 (A8_32) on all-subnormal block -> all-zero output matching CPU. */
    uint32_t *xu = (uint32_t *)(void *)(sb + 256u);
    for (uint32_t i = 0u; i < 32u; i++) xu[i] = subs[i % 6u];
    AMPK_MEMSET(sb + 6144u, 0xAA, AMPK_A8_32_BYTES);
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.out_off = 6144u; a.in0_stride = 128u; a.out_stride = AMPK_A8_32_BYTES;
    a.op = AMPK_OP_QUANT_A8; a.flags = AMPK_OPF_QUANT_A8_32; a.n_rows = 1u; a.dim0 = 32u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_QUANT_A8, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    for (uint32_t i = 0u; i < AMPK_A8_32_BYTES; i++) if (sb[6144u + i] != 0u) return 0;

    /* 3. Unfused KV_WRITE F16 negative subnormal & signed zero on K & V. */
    uint32_t *ku = (uint32_t *)(void *)(sb + 8192u), *vu = (uint32_t *)(void *)(sb + 8448u);
    for (uint32_t i = 0u; i < 32u; i++) { ku[i] = subs[i % 6u]; vu[i] = subs[(i + 1u) % 6u]; }
    ku[6] = 0x38801000u; vu[6] = 0xB8801000u; /* F16 normal midpoint */
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 8192u; a.in1_off = 8448u; a.in0_stride = 128u; a.in1_stride = 128u;
    a.kv_base_off = 16384u; a.kv_side_stride = 64u; a.kv_head_stride = 64u; a.kv_row_bytes = 64u;
    a.op = AMPK_OP_KV_WRITE; a.n_rows = 1u; a.pos = 0u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u; a.dt = AMPK_DT_F16;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_KV_WRITE, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    for (uint32_t i = 0u; i < 32u; i++) {
        if (ampk_load_u16(sb + 16384u + 2u * i) != ampk_f32_to_f16(ampk_bits_f32(ku[i])) ||
            ampk_load_u16(sb + 16448u + 2u * i) != ampk_f32_to_f16(ampk_bits_f32(vu[i]))) return 0;
    }

    /* 4. ARGMAX same-lane (tx=1) and cross-lane (tx=64) subnormal ordering. */
    static const uint32_t am_cases[3][4] = {
        {0x000116C2u, 0x00022D84u, 1u, 0x00022D84u}, /* [1e-40f, 2*1e-40f] -> idx 1 */
        {0x800116C2u, 0x00000000u, 1u, 0x00000000u}, /* [-1e-40f, +0.0f] -> idx 1 */
        {0x80000000u, 0x00000000u, 0u, 0x80000000u}  /* [-0.0f, +0.0f] -> idx 0 */
    };
    uint32_t *lg = (uint32_t *)(void *)(sb + 4096u);
    for (uint32_t c = 0u; c < 3u; c++) {
        for (uint32_t mode = 0u; mode < 2u; mode++) {
            uint32_t tx = mode ? 64u : 1u, dim = mode ? 64u : 4u, i1 = mode ? 33u : 1u;
            for (uint32_t i = 0u; i < dim; i++) lg[i] = 0xBF800000u; /* -1.0f */
            lg[0] = am_cases[c][0]; lg[i1] = am_cases[c][1];
            uint32_t want_i = am_cases[c][2] ? i1 : 0u;
            AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
            AMPK_MEMSET(&a, 0, sizeof(a));
            a.in0_off = 4096u; a.dim0 = dim;
            if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ARGMAX, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, tx) ||
                ctrl->status != 0u || ctrl->argmax_idx != want_i ||
                ampk_le32(sb + 8u) != am_cases[c][3]) return 0;
        }
    }
    return 1;
}

/* Open-time Class 2 directional subnormal/transport witnesses (Addendum Section 6.2):
 * production ELEM MUL(0x80000001, 0x7E800000), HEAD_RMSNORM 2^-127, and fused-ROPE F16 KV_WRITE V. */
static int mtl_probe_class2_witnesses(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe,
                                      id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents];
    uint8_t *wb = (uint8_t *)[wbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    ampk_mtl_op_args a;

    /* 1. Production ELEM MUL(0x80000001, 0x7E800000) matching fl_ftz(params). */
    uint32_t *x0 = (uint32_t *)(void *)(sb + 256u), *x1 = (uint32_t *)(void *)(sb + 1536u);
    for (uint32_t i = 0u; i < 32u; i++) { x0[i] = 0x3F800000u; x1[i] = 0x3F800000u; }
    x0[0] = 0x80000001u; x1[0] = 0x7E800000u;
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.in1_off = 1536u; a.out_off = 4096u;
    a.in0_stride = 128u; a.in1_stride = 128u; a.out_stride = 128u;
    a.op = AMPK_OP_MUL; a.n_rows = 1u; a.dim0 = 32u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ELEM, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    uint32_t want_mul = 0xB4000000u;
    if (qe->profile == AMPK_MTL_PROF_FTZ_V1 && qe->ftz.input_daz) {
        want_mul = (qe->ftz.daz_sign == AMPK_FTZ_SIGN_SIGNED) ? 0x80000000u : 0x00000000u;
    }
    if (ampk_le32(sb + 4096u) != want_mul) return 0;

    /* 2. Production HEAD_RMSNORM on x = [2^-127, 0, ...], eps = 2^-40, w = 1 -> 0x0A000000. */
    float *wf = (float *)(void *)wb;
    for (uint32_t i = 0u; i < 32u; i++) { x0[i] = 0u; wf[i] = 1.0f; }
    x0[0] = 0x00400000u;
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.out_off = 4096u; a.wq_off = 0u; a.in0_stride = 128u; a.out_stride = 128u;
    a.op = AMPK_OP_HEAD_RMSNORM; a.n_rows = 1u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u;
    a.f0 = ampk_bits_f32(0x2B800000u); /* 2^-40 */
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_HEAD_RMSNORM, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u || ampk_le32(sb + 4096u) != 0x0A000000u) return 0;

    /* 3. Production fused-ROPE F16 KV_WRITE with negative-subnormal V[0] = 0x80000001 -> 0x8000. */
    float *kf = (float *)(void *)(sb + 8192u);
    uint32_t *vu = (uint32_t *)(void *)(sb + 8448u);
    float *ct = (float *)(void *)(wb + 1536u), *st = (float *)(void *)(wb + 1792u);
    for (uint32_t i = 0u; i < 16u; i++) { ct[i] = 0.8f; st[i] = 0.6f; }
    for (uint32_t i = 0u; i < 32u; i++) {
        kf[i] = (i & 1u) ? -0.5f : 0.75f;
        vu[i] = (i == 0u) ? 0x80000001u : ampk_f32_bits(0.25f);
    }
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 8192u; a.in1_off = 8448u; a.in0_stride = 128u; a.in1_stride = 128u;
    a.wq_off = 1536u; a.aux_off = 1792u;
    a.kv_base_off = 16384u; a.kv_side_stride = 64u; a.kv_head_stride = 64u; a.kv_row_bytes = 64u;
    a.op = AMPK_OP_KV_WRITE; a.flags = AMPK_OPF_FUSED_ROPE; a.layout = AMPK_ROPE_NORMAL;
    a.n_rows = 1u; a.pos = 0u; a.dim0 = 1u; a.dim1 = 1u; a.dim2 = 32u; a.dt = AMPK_DT_F16;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_KV_WRITE, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 32u) ||
        ctrl->status != 0u || ampk_load_u16(sb + 16448u) != 0x8000u) return 0;
    for (uint32_t j = 0u; j < 16u; j++) {
        float k0 = kf[2u * j] * 0.8f - kf[2u * j + 1u] * 0.6f;
        float k1 = kf[2u * j] * 0.6f + kf[2u * j + 1u] * 0.8f;
        if (ampk_load_u16(sb + 16384u + 4u * j) != ampk_f32_to_f16(k0) ||
            ampk_load_u16(sb + 16384u + 4u * j + 2u) != ampk_f32_to_f16(k1)) return 0;
    }
    return 1;
}

/* Open-time Class 3 decode probe for Q8_0 (34 B stride), Q4_K (144 B) and Q6_K (210 B) covering
 * packed ld16/ld32/ld64 + d4/u4/s4/m6/Z4 paths at odd-block offsets against scalar reference. */
static int mtl_probe_matmul_extra(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *wb = (uint8_t *)[wbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    const float *got = (const float *)(const void *)(sb + 4096u);
    const uint32_t N = 4u;
    ampk_mtl_op_args a;

    /* 1. Q8_0 L0 decode (K=32, N=4, 34-byte stride). */
    AMPK_MEMSET(wb, 0, 256u);
    for (uint32_t row = 0u; row < N; row++) {
        uint8_t *wr = wb + row * 34u;
        ampk_store_u16(wr, ampk_f32_to_f16(0.0625f + (float)row * 0.03125f));
        for (uint32_t j = 0u; j < 32u; j++) wr[2u + j] = (uint8_t)(int8_t)((int32_t)((row * 17u + j * 9u) & 127u) - 64);
    }
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.in0_off = 256u; a.out_off = 4096u; a.in0_stride = 36u; a.out_stride = N * 4u;
    a.op = AMPK_OP_MATMUL; a.flags = AMPK_MTL_F_CHECK_FINITE;
    a.n_rows = 1u; a.dim0 = 32u; a.dim1 = N; a.dt = AMPK_DT_Q8_0; a.layout = AMPK_LAYOUT_GGUF;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_MATMUL_DECODE, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 128u) ||
        ctrl->status != 0u) return 0;
    for (uint32_t col = 0u; col < N; col++) {
        float yc = ampk_dot_q8_0_a8_32_scalar(wb + col * 34u, sb + 256u, 1u);
        if (ampk_f32_bits(got[col]) != ampk_f32_bits(yc)) return 0;
    }

    /* 2. Q4_K (144 B) and Q6_K (210 B) L0 decode (K=256, N=4) using A8_256 input. */
    float xk[256];
    for (uint32_t j = 0u; j < 256u; j++) xk[j] = ((j & 1u) ? -1.0f : 1.0f) * (0.25f + (float)(j & 7u) * 0.125f);
    if (ampk_quant_a8_256_scalar(xk, 256u, sb + 512u) != AMPK_OK) return 0;
    for (uint32_t ki = 0u; ki < 2u; ki++) {
        uint32_t dt = ki ? AMPK_DT_Q6_K : AMPK_DT_Q4_K;
        uint32_t bs = ki ? 210u : 144u;
        AMPK_MEMSET(wb, 0, 1024u);
        for (uint32_t row = 0u; row < N; row++) {
            uint8_t *wr = wb + row * bs;
            if (!ki) {
                ampk_store_u16(wr, ampk_f32_to_f16(0.0625f));
                ampk_store_u16(wr + 2u, ampk_f32_to_f16(0.03125f));
                for (uint32_t j = 0u; j < 12u; j++) wr[4u + j] = (uint8_t)(5u + ((row * 7u + j * 3u) & 63u));
                for (uint32_t j = 0u; j < 128u; j++) wr[16u + j] = (uint8_t)(((row * 13u + j * 5u) & 0xFFu));
            } else {
                for (uint32_t j = 0u; j < 192u; j++) wr[j] = (uint8_t)((row * 19u + j * 29u + 7u) & 0xFFu);
                for (uint32_t j = 0u; j < 16u; j++) wr[192u + j] = (uint8_t)(int8_t)((int32_t)((row * 5u + j * 7u) & 63u) - 32);
                ampk_store_u16(wr + 208u, ampk_f32_to_f16(0.0625f));
            }
        }
        AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
        AMPK_MEMSET(&a, 0, sizeof(a));
        a.in0_off = 512u; a.out_off = 4096u; a.in0_stride = AMPK_A8_256_BYTES; a.out_stride = N * 4u;
        a.op = AMPK_OP_MATMUL; a.flags = AMPK_MTL_F_CHECK_FINITE;
        a.n_rows = 1u; a.dim0 = 256u; a.dim1 = N; a.dt = dt; a.layout = AMPK_LAYOUT_GGUF;
        if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_MATMUL_DECODE, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 128u) ||
            ctrl->status != 0u) return 0;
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
    uint8_t *sb = (uint8_t *)[sbuf contents];
    uint8_t *wb = (uint8_t *)[wbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    const uint32_t K = 32u, N = 4u, M = 2u, nb = 1u;
    AMPK_MEMSET(wb, 0, 256u);
    float *bias = (float *)(void *)(wb + 128u);
    for (uint32_t row = 0u; row < N; row++) {
        uint8_t *wr = wb + row * 18u;
        ampk_store_u16(wr, ampk_f32_to_f16(0.0625f + (float)row * 0.03125f));
        for (uint32_t j = 0u; j < 16u; j++) {
            uint32_t lo = (row * 3u + j) & 15u, hi = (row * 5u + j + 7u) & 15u;
            wr[2u + j] = (uint8_t)(lo | (hi << 4));
        }
        bias[row] = -0.25f + (float)row * 0.125f;
    }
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
        AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
        ampk_mtl_op_args a;
        AMPK_MEMSET(&a, 0, sizeof(a));
        a.in0_off = 256u; a.out_off = 4096u; a.in0_stride = 36u; a.out_stride = N * 4u;
        a.wq_off = 0u; a.aux_off = 128u; a.op = AMPK_OP_MATMUL;
        a.flags = AMPK_OPF_BIAS | AMPK_MTL_F_CHECK_FINITE;
        a.n_rows = pref ? M : 1u; a.dim0 = K; a.dim1 = N; a.dt = AMPK_DT_Q4_0; a.layout = AMPK_LAYOUT_GGUF;
        uint32_t pipe = pref ? AMPK_MTL_PIPE_MATMUL_PREFILL : AMPK_MTL_PIPE_MATMUL_DECODE;
        if (!mtl_dispatch_probe(ctx, pipe, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, 128u) ||
            ctrl->status != 0u) return 0;
        for (uint32_t r = 0u; r < a.n_rows; r++) {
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
    float *x_in = (float *)(void *)(sb + 256u);
    float *y_in = (float *)(void *)(sb + 1536u);
    int32_t *tok_in = (int32_t *)(void *)(sb + 128u);
    float *w_f32 = (float *)(void *)wb;
    float *b_f32 = (float *)(void *)(wb + 512u);
    uint8_t *w_q8 = wb + 1024u;
    float *cos_t = (float *)(void *)(wb + 1536u);
    float *sin_t = (float *)(void *)(wb + 1792u);

    if (qe->profile == AMPK_MTL_PROF_FTZ_V1) {
        /* Fixed trace-normal vectors verified by exact pre-rounding oracle (Addendum Section 6.2). */
        ampk_metal_probe_ftz_vectors(x_in, y_in, w_f32, b_f32, w_q8, cos_t, sin_t);
    } else {
        uint32_t rng = 0x9E3779B9u;
        for (uint32_t i = 0u; i < 256u; i++) {
            rng = rng * 1664525u + 1013904223u;
            x_in[i] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0005f;
        }
        for (uint32_t i = 0u; i < 32u; i++) {
            rng = rng * 1664525u + 1013904223u;
            y_in[i] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0005f;
            w_f32[i] = 1.0f + (float)i * 0.01f;
            b_f32[i] = -0.1f + (float)i * 0.005f;
            w_q8[2u + i] = (uint8_t)(int8_t)((int32_t)(i * 7u) - 100);
        }
        for (uint32_t i = 0u; i < 16u; i++) { cos_t[i] = 0.8f; sin_t[i] = 0.6f; }
    }
    ampk_store_u16(w_q8, ampk_f32_to_f16(0.0625f));
    tok_in[0] = 0;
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
    ampk_metal_ctx *ctx = pe->ctx;
    id<MTLBuffer> ibuf = [ctx->dev newBufferWithLength:256u options:MTLResourceStorageModeShared];
    id<MTLBuffer> obuf = [ctx->dev newBufferWithLength:256u options:MTLResourceStorageModeShared];
    id<MTLBuffer> cbuf = [ctx->dev newBufferWithLength:64u options:MTLResourceStorageModeShared];
    id<MTLBuffer> sbuf = [ctx->dev newBufferWithLength:32768u options:MTLResourceStorageModeShared];
    id<MTLBuffer> wbuf = [ctx->dev newBufferWithLength:2048u options:MTLResourceStorageModeShared];
    int ok = (ibuf && obuf && cbuf && sbuf && wbuf) &&
             mtl_probe_math(ctx, pe->qe, ibuf, obuf, cbuf) &&
             mtl_probe_exact_kernels(ctx, pe->qe, sbuf, wbuf);
    if (wbuf) [wbuf release];
    if (sbuf) [sbuf release];
    if (cbuf) [cbuf release];
    if (obuf) [obuf release];
    if (ibuf) [ibuf release];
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
    NSString *src = [[NSString alloc] initWithBytesNoCopy:(void *)(uintptr_t)src_c
                                                   length:(NSUInteger)src_len
                                                 encoding:NSUTF8StringEncoding
                                             freeWhenDone:NO];
    if (!src) {
        [opts release];
        *out_reason = AMPK_MTL_REJ_COMPILE;
        return nil;
    }
    NSError *ns_err = nil;
    id<MTLLibrary> lib = [dev newLibraryWithSource:src options:opts error:&ns_err];
    [src release];
    [opts release];
    if (!lib) *out_reason = AMPK_MTL_REJ_COMPILE;
    return lib;
}

static int mtl_check_buffer_limits(const ampk_model *m, id<MTLDevice> dev) {
    uint64_t max_buf = (uint64_t)[dev maxBufferLength];
    uint64_t hook_max = ampk_metal_test_get_max_buf_hook();
    if (hook_max > 0u && hook_max < max_buf) max_buf = hook_max;
    if (m->lay.r5_off == 0u || m->lay.r5_off > max_buf) return 0;
    uint32_t nt = ampk_le32(m->tensors_sec);
    uint32_t ns = ampk_le32(m->tensors_sec + 4u);
    const uint8_t *sp = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * nt;
    for (uint32_t i = 0u; i < ns; i++) {
        uint64_t ssz = ampk_le64(sp + 16ull * i + 8u);
        if (ssz == 0u || ssz > max_buf) return 0;
    }
    return 1;
}

/* Create pipelines and no-copy slab + weight-span buffers inside ctx. Returns 1 on success. */
static int mtl_populate_ctx(ampk_metal_ctx *ctx, const ampk_model *m, id<MTLLibrary> lib, uint32_t *out_reason) {
    ctx->queue = [ctx->dev newCommandQueue];
    if (!ctx->queue) { *out_reason = AMPK_MTL_REJ_PIPELINE; return 0; }
    for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) {
        NSString *name = [NSString stringWithUTF8String:k_pipe_names[p]];
        id<MTLFunction> fn = name ? [lib newFunctionWithName:name] : nil;
        if (!fn) { *out_reason = AMPK_MTL_REJ_PIPELINE; return 0; }
        NSError *ns_err = nil;
        ctx->pipes[p] = [ctx->dev newComputePipelineStateWithFunction:fn error:&ns_err];
        [fn release];
        if (!ctx->pipes[p] || [ctx->pipes[p] threadExecutionWidth] != 32u ||
            [ctx->pipes[p] maxTotalThreadsPerThreadgroup] < 128u) {
            *out_reason = AMPK_MTL_REJ_PIPELINE;
            return 0;
        }
    }
    ctx->slab_buf = [ctx->dev newBufferWithBytesNoCopy:(void *)m->slab_base
                                                length:(NSUInteger)m->lay.r5_off
                                               options:MTLResourceStorageModeShared
                                           deallocator:nil];
    if (!ctx->slab_buf) { *out_reason = AMPK_MTL_REJ_BUFFER_WRAP; return 0; }
    uint32_t nt = ampk_le32(m->tensors_sec);
    const uint8_t *sp = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * nt;
    for (uint32_t i = 0u; i < ctx->nspans; i++) {
        uint64_t soff = ampk_le64(sp + 16ull * i);
        uint64_t ssz = ampk_le64(sp + 16ull * i + 8u);
        ctx->span_bufs[i] = [ctx->dev newBufferWithBytesNoCopy:(void *)(uintptr_t)(m->weights_base + soff)
                                                       length:(NSUInteger)ssz
                                                      options:MTLResourceStorageModeShared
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
    if (!ampk_metal_qual_entry_valid(qe)) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, AMPK_MTL_REJ_BAD_PROFILE, 0u, 0u, qe);
        ampk_metal_open_unlock();
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "invalid Metal qualification profile or binding");
    }
    if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason)) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, reason, 0u, 0u, qe);
        ampk_metal_open_unlock();
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "plan outside Metal eligibility or envelope");
    }
    /* Check contraction control and runtime MSL XXH64 BEFORE creating any Metal object (Section 7.3 step 9). */
    if (!mtl_has_contract_ctrl()) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, AMPK_MTL_REJ_NO_CONTRACT_CTRL, 0u, 0u, qe);
        ampk_metal_open_unlock();
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "OS lacks MSL FP contraction control");
    }
    ampk_xxh64_state xs;
    ampk_xxh64_init(&xs);
    ampk_xxh64_update(&xs, (const uint8_t *)ampk_metal_msl_source(), ampk_metal_msl_len());
    uint64_t msl_h = ampk_xxh64_final(&xs);
    if (!ampk_metal_test_skip_msl_hash() &&
        (ampk_metal_msl_len() == 0u || msl_h != qe->msl_hash ||
         !qe->compile_opts_tag || strcmp(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG) != 0)) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, AMPK_MTL_REJ_MSL_HASH, 0u, 0u, qe);
        ampk_metal_open_unlock();
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "Metal MSL runtime hash or compile options tag mismatch");
    }

    uint64_t fp_before = 0u;
    if (!mtl_measure_fp(&fp_before)) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, AMPK_MTL_REJ_FOOTPRINT, 0u, 0u, qe);
        ampk_metal_open_unlock();
        return ampk_set_err(e, AMPK_ERR_MEMORY, "Metal init footprint query failed");
    }
    ampk_metal_ctx *ctx = NULL;
    int rc = AMPK_ERR_UNSUPPORTED;

    @autoreleasepool {
        if (out_obj_created) *out_obj_created = 1;
        ampk_metal_test_notify_create();
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        if (!dev) {
            reason = AMPK_MTL_REJ_NO_DEVICE;
        } else if (!mtl_check_device_binding(dev, qe)) {
            [dev release];
            reason = AMPK_MTL_REJ_DEVICE_BIND;
        } else if (!mtl_check_buffer_limits(m, dev)) {
            [dev release];
            reason = AMPK_MTL_REJ_MAX_BUF_LEN;
        } else {
            id<MTLLibrary> lib = mtl_compile_library(dev, &reason);
            if (!lib) {
                [dev release];
            } else {
                uint32_t ns = ampk_le32(m->tensors_sec + 4u);
                ctx = (ampk_metal_ctx *)calloc(1u, sizeof(ampk_metal_ctx) + (size_t)ns * sizeof(id<MTLBuffer>));
                if (!ctx) {
                    [lib release];
                    [dev release];
                    reason = AMPK_MTL_REJ_BUDGET;
                    rc = AMPK_ERR_MEMORY;
                } else {
                    ctx->dev = dev;
                    ctx->nspans = ns;
                    int ok = mtl_populate_ctx(ctx, m, lib, &reason);
                    [lib release];
                    if (ok && !mtl_run_open_probe(ctx, qe)) {
                        reason = AMPK_MTL_REJ_PROBE;
                        ok = 0;
                    }
                    if (ok) rc = AMPK_OK;
                }
            }
        }
    }

    if (rc == AMPK_OK) {
        uint64_t map_w = (m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u;
        uint64_t limit = 0u;
        if (!ampk_add48(qe->allowance_bytes, map_w, &limit)) {
            reason = AMPK_MTL_REJ_FOOTPRINT;
            rc = AMPK_ERR_MEMORY;
        } else {
            uint64_t fp_after = 0u;
            int ok1 = mtl_measure_fp(&fp_after);
            int over1 = (!ok1) || (fp_after > fp_before && (fp_after - fp_before) > limit);
            if (over1) {
                int ok2 = mtl_measure_fp(&fp_after);
                int over2 = (!ok2) || (fp_after > fp_before && (fp_after - fp_before) > limit);
                if (over2) {
                    reason = AMPK_MTL_REJ_FOOTPRINT;
                    rc = AMPK_ERR_MEMORY;
                }
            }
        }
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

/* Resolve a validated buffer view to its slab byte offset and stride. */
static void mtl_buf_view(const ampk_model *m, const uint8_t *views, uint32_t vid,
                         uint64_t *off_out, uint32_t *stride_out) {
    const uint8_t *v = views + 32ull * vid;
    uint32_t bid = ampk_le32(v + AMPK_V_TARGET);
    uint64_t voff = ampk_le64(v + AMPK_V_OFFSET);
    const uint8_t *b = m->memplan_sec + AMPK_MEMPLAN_HEADER + 32ull * bid;
    *off_out = m->lay.r2_off + ampk_le64(b + AMPK_B_OFFSET) + voff;
    *stride_out = ampk_le32(v + AMPK_V_STRIDE);
}

/* Resolve a validated tensor view to its span index, span-relative offsets and metadata. */
static void mtl_ten_view(const ampk_model *m, const uint8_t *views, uint32_t vid, uint32_t *span_out,
                         uint64_t *wq_out, uint64_t *ws_out, uint32_t *dt_out, uint32_t *lay_out,
                         uint32_t *d0_out, uint32_t *rows_out) {
    const uint8_t *v = views + 32ull * vid;
    uint32_t tid = ampk_le32(v + AMPK_V_TARGET) & ~AMPK_VIEW_TENSOR;
    uint32_t nt = ampk_le32(m->tensors_sec);
    const uint8_t *te = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * tid;
    uint32_t sp_id = ampk_le32(te + 12u);
    const uint8_t *sp = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * nt + 16ull * sp_id;
    uint64_t sp_off = ampk_le64(sp);
    uint32_t lay = ampk_le16(te + 6u);
    uint64_t qoff = ampk_le64(te + 32u);
    uint64_t soff = ampk_le64(te + 48u);
    uint64_t ssize = ampk_le64(te + 56u);
    uint64_t voff = (lay == AMPK_LAYOUT_GGUF) ? ampk_le64(v + AMPK_V_OFFSET) : 0u;
    if (span_out) *span_out = sp_id;
    if (wq_out) *wq_out = (qoff + voff) - sp_off;
    if (ws_out) *ws_out = ssize ? (soff - sp_off) : 0u;
    if (dt_out) *dt_out = ampk_le16(te + 4u);
    if (lay_out) *lay_out = lay;
    if (d0_out) *d0_out = ampk_le32(te + 16u);
    if (rows_out) *rows_out = ampk_le32(v + AMPK_V_ROWS);
}

/* Encode terminal LOGITS as QUANT_A8 on row n-1 into Region 4 + MATMUL_DECODE with FINITE check. */
static void mtl_encode_logits(const ampk_model *m, const ampk_metal_ctx *ctx,
                              id<MTLComputeCommandEncoder> enc, const uint8_t *views,
                              const uint32_t *v, uint32_t n) {
    uint64_t row_off = 0u;
    uint32_t row_str = 0u, w_sp = UINT32_MAX;
    ampk_mtl_op_args a;
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.status_off = m->lay.r0_gpu_off;
    a.op = AMPK_OP_LOGITS;
    a.n_rows = 1u;
    mtl_buf_view(m, views, v[0], &row_off, &row_str);
    mtl_ten_view(m, views, v[1], &w_sp, &a.wq_off, &a.ws_off, &a.dt, &a.layout, &a.dim0, &a.dim1);
    int is32 = (a.dt == AMPK_DT_Q4_0 || a.dt == AMPK_DT_Q8_0);
    uint32_t bsz = is32 ? 32u : 256u;

    ampk_mtl_op_args qa;
    AMPK_MEMSET(&qa, 0, sizeof(qa));
    qa.status_off = m->lay.r0_gpu_off;
    qa.in0_off = row_off + (uint64_t)(n - 1u) * row_str;
    qa.out_off = m->lay.r4_off;
    qa.in0_stride = row_str;
    qa.out_stride = (a.dim0 / bsz) * (is32 ? AMPK_A8_32_BYTES : AMPK_A8_256_BYTES);
    qa.op = AMPK_OP_QUANT_A8;
    qa.flags = is32 ? AMPK_OPF_QUANT_A8_32 : AMPK_OPF_QUANT_A8_256;
    qa.n_rows = 1u;
    qa.dim0 = a.dim0;
    [enc setComputePipelineState:ctx->pipes[AMPK_MTL_PIPE_QUANT_A8]];
    [enc setBytes:&qa length:sizeof(qa) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(1, 1, 1) threadsPerThreadgroup:MTLSizeMake(64, 1, 1)];

    a.in0_off = m->lay.r4_off;
    a.in0_stride = qa.out_stride;
    a.out_off = (uint64_t)(m->role_ptr[AMPK_ROLE_LOGITS_OUT] - m->slab_base);
    a.out_stride = 4u * a.dim1;
    a.flags = AMPK_MTL_F_CHECK_FINITE;
    [enc setComputePipelineState:ctx->pipes[AMPK_MTL_PIPE_MATMUL_DECODE]];
    [enc setBuffer:ctx->span_bufs[w_sp] offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
    [enc setBytes:&a length:sizeof(a) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake((a.dim1 + 15u) / 16u, 1, 1) threadsPerThreadgroup:MTLSizeMake(128, 1, 1)];
}

/* Encode one validated STEP op onto the single active compute encoder. */
static void mtl_encode_op(const ampk_model *m, const ampk_metal_ctx *ctx, id<MTLComputeCommandEncoder> enc,
                          const uint8_t *views, const uint8_t *o, uint32_t pos, uint32_t n, int run_terminal) {
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE);
    uint32_t fl = ampk_le16(o + AMPK_O_FLAGS);
    uint32_t v[6];
    for (uint32_t k = 0u; k < 6u; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);
    if (op == AMPK_OP_LOGITS) {
        if (run_terminal) mtl_encode_logits(m, ctx, enc, views, v, n);
        return;
    }
    uint32_t i0 = ampk_le32(o + AMPK_O_INTS);
    uint32_t i1 = ampk_le32(o + AMPK_O_INTS + 4u);
    float f0 = ampk_bits_f32(ampk_le32(o + AMPK_O_F32));

    ampk_mtl_op_args a;
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.status_off = m->lay.r0_gpu_off;
    a.op = op; a.flags = fl; a.n_rows = n; a.pos = pos;

    uint32_t pipe = AMPK_MTL_PIPE_ELEM, gx = n, gy = 1u, tx = 64u;
    uint32_t w_sp = UINT32_MAX, aux_sp = UINT32_MAX;
    uint32_t emb = ampk_meta32(&m->pi, AMPK_M_EMBED), heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS), hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);

    switch (op) {
        case AMPK_OP_EMBED:
            mtl_ten_view(m, views, v[0], &w_sp, &a.wq_off, &a.ws_off, &a.dt, &a.layout, &a.dim0, &a.dim1);
            mtl_buf_view(m, views, v[1], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[2], &a.out_off, &a.out_stride);
            pipe = AMPK_MTL_PIPE_EMBED;
            break;
        case AMPK_OP_RMSNORM:
        case AMPK_OP_LAYERNORM:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_ten_view(m, views, v[1], &w_sp, &a.wq_off, NULL, NULL, NULL, NULL, NULL);
            mtl_buf_view(m, views, v[2], &a.out_off, &a.out_stride);
            if (op == AMPK_OP_LAYERNORM && (fl & AMPK_OPF_BIAS)) {
                mtl_ten_view(m, views, v[3], &aux_sp, &a.aux_off, NULL, NULL, NULL, NULL, NULL);
            }
            a.dim0 = i0; a.f0 = f0; pipe = AMPK_MTL_PIPE_NORM;
            break;
        case AMPK_OP_HEAD_RMSNORM:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            a.out_off = a.in0_off; a.out_stride = a.in0_stride;
            mtl_ten_view(m, views, v[1], &w_sp, &a.wq_off, NULL, NULL, NULL, NULL, NULL);
            a.dim0 = i0; a.dim1 = i0; a.dim2 = hd; a.f0 = f0;
            pipe = AMPK_MTL_PIPE_HEAD_RMSNORM; gx = n * i0;
            break;
        case AMPK_OP_QUANT_A8:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[1], &a.out_off, &a.out_stride);
            a.dim0 = i0; pipe = AMPK_MTL_PIPE_QUANT_A8;
            break;
        case AMPK_OP_MATMUL:
            mtl_ten_view(m, views, v[0], &w_sp, &a.wq_off, &a.ws_off, &a.dt, &a.layout, &a.dim0, &a.dim1);
            mtl_buf_view(m, views, v[1], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[2], &a.out_off, &a.out_stride);
            if (fl & AMPK_OPF_BIAS) mtl_ten_view(m, views, v[3], &aux_sp, &a.aux_off, NULL, NULL, NULL, NULL, NULL);
            tx = 128u;
            if (n == 1u) { pipe = AMPK_MTL_PIPE_MATMUL_DECODE; gx = (a.dim1 + 15u) / 16u; }
            else { pipe = AMPK_MTL_PIPE_MATMUL_PREFILL; gx = (a.dim1 + 31u) / 32u; gy = (n + 31u) / 32u; }
            break;
        case AMPK_OP_ADD:
        case AMPK_OP_MUL:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[1], &a.in1_off, &a.in1_stride);
            mtl_buf_view(m, views, v[2], &a.out_off, &a.out_stride);
            a.dim0 = i0;
            break;
        case AMPK_OP_SILU:
        case AMPK_OP_GELU:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[1], &a.out_off, &a.out_stride);
            a.dim0 = i0; a.dim1 = (op == AMPK_OP_GELU) ? i1 : 0u;
            break;
        case AMPK_OP_SWIGLU:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[1], &a.out_off, &a.out_stride);
            a.dim0 = i0;
            break;
        case AMPK_OP_POS_EMBED:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_ten_view(m, views, v[1], &w_sp, &a.wq_off, NULL, NULL, NULL, NULL, NULL);
            mtl_buf_view(m, views, v[2], &a.out_off, &a.out_stride);
            a.dim0 = emb;
            break;
        case AMPK_OP_ROPE:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            a.out_off = a.in0_off; a.out_stride = a.in0_stride;
            mtl_ten_view(m, views, v[1], &w_sp, &a.wq_off, NULL, NULL, NULL, NULL, NULL);
            mtl_ten_view(m, views, v[2], &aux_sp, &a.aux_off, NULL, NULL, NULL, NULL, NULL);
            a.dim0 = i0; a.dim1 = i0; a.dim2 = hd; a.layout = i1;
            pipe = AMPK_MTL_PIPE_ROPE;
            break;
        case AMPK_OP_KV_WRITE:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[1], &a.in1_off, &a.in1_stride);
            if (fl & AMPK_OPF_FUSED_ROPE) {
                mtl_ten_view(m, views, v[2], &w_sp, &a.wq_off, NULL, NULL, NULL, NULL, NULL);
                mtl_ten_view(m, views, v[3], &aux_sp, &a.aux_off, NULL, NULL, NULL, NULL, NULL);
                a.layout = ampk_meta32(&m->pi, AMPK_M_ROPE_MODE);
            }
            a.kv_base_off = m->lay.r3_off + (uint64_t)i0 * m->lay.kv_layer_stride;
            a.kv_side_stride = m->lay.kv_side_stride; a.kv_head_stride = m->lay.kv_head_stride;
            a.kv_row_bytes = (uint32_t)m->lay.kv_row_bytes;
            a.dim0 = heads; a.dim1 = kvh; a.dim2 = hd; a.dt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
            pipe = AMPK_MTL_PIPE_KV_WRITE; gx = n * kvh;
            break;
        case AMPK_OP_ATTN:
            mtl_buf_view(m, views, v[0], &a.in0_off, &a.in0_stride);
            mtl_buf_view(m, views, v[1], &a.out_off, &a.out_stride);
            a.kv_base_off = m->lay.r3_off + (uint64_t)i0 * m->lay.kv_layer_stride;
            a.kv_side_stride = m->lay.kv_side_stride; a.kv_head_stride = m->lay.kv_head_stride;
            a.kv_row_bytes = (uint32_t)m->lay.kv_row_bytes;
            a.dim0 = heads; a.dim1 = kvh; a.dim2 = hd;
            a.dt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT); a.f0 = f0;
            pipe = AMPK_MTL_PIPE_ATTN; gx = n * heads; tx = 128u;
            break;
        default: return;
    }

    [enc setComputePipelineState:ctx->pipes[pipe]];
    if (w_sp != UINT32_MAX) [enc setBuffer:ctx->span_bufs[w_sp] offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
    if (aux_sp != UINT32_MAX) [enc setBuffer:ctx->span_bufs[aux_sp] offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
    [enc setBytes:&a length:sizeof(a) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(gx, gy, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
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

    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    int fuse_argmax = (run_terminal && m->role_ptr[AMPK_ROLE_LOGIT_MASK] == NULL &&
                       m->role_ptr[AMPK_ROLE_LOGITS_OUT] != NULL);
    const uint8_t *views = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np;
    const uint8_t *ops = views + 32ull * nv;
    uint64_t fp0 = 0u, fp1 = 0u;
    int has_fp0 = mtl_measure_fp(&fp0);
    int cmd_ok = 0;

    @autoreleasepool {
        id<MTLCommandBuffer> cmd = [ctx->queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = cmd ? [cmd computeCommandEncoder] : nil;
        if (cmd && enc) {
            [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_SLAB];
            [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
            [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
            for (uint32_t idx = 0u; idx < m->step_op_count; idx++) {
                mtl_encode_op(m, ctx, enc, views, ops + 64ull * (m->step_first_op + idx), pos, n, run_terminal);
            }
            if (fuse_argmax) {
                ampk_mtl_op_args aa;
                AMPK_MEMSET(&aa, 0, sizeof(aa));
                aa.status_off = m->lay.r0_gpu_off;
                aa.in0_off = (uint64_t)(m->role_ptr[AMPK_ROLE_LOGITS_OUT] - m->slab_base);
                aa.dim0 = vocab;
                NSUInteger max_t = [ctx->pipes[AMPK_MTL_PIPE_ARGMAX] maxTotalThreadsPerThreadgroup];
                NSUInteger tx = (max_t >= 256u) ? 256u : 32u;
                [enc setComputePipelineState:ctx->pipes[AMPK_MTL_PIPE_ARGMAX]];
                [enc setBytes:&aa length:sizeof(aa) atIndex:AMPK_MTL_BUF_ARGS];
                [enc dispatchThreadgroups:MTLSizeMake(1, 1, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
            }
            [enc endEncoding];
            [cmd commit];
            [cmd waitUntilCompleted];
            cmd_ok = ([cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil);
            if (has_fp0 && mtl_measure_fp(&fp1) && fp1 > fp0) {
                uint64_t delta = fp1 - fp0;
                if (delta > m->metal_stats.step_metal_bytes) m->metal_stats.step_metal_bytes = delta;
            }
        }
    }
    if (!cmd_ok) return AMPK_ERR_BACKEND;
    uint32_t st = ctrl->status;
    if (st != 0u) return (int)st;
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
    ampk_mtl_op_args a;
    AMPK_MEMSET(&a, 0, sizeof(a));
    a.status_off = m->lay.r0_gpu_off;
    a.in0_off = (uint64_t)(m->role_ptr[AMPK_ROLE_LOGITS_OUT] - m->slab_base);
    a.dim0 = vocab;

    uint64_t fp0 = 0u, fp1 = 0u;
    int has_fp0 = mtl_measure_fp(&fp0);
    int cmd_ok = 0;
    @autoreleasepool {
        id<MTLCommandBuffer> cmd = [ctx->queue commandBuffer];
        id<MTLComputeCommandEncoder> enc = cmd ? [cmd computeCommandEncoder] : nil;
        if (cmd && enc) {
            NSUInteger max_t = [ctx->pipes[AMPK_MTL_PIPE_ARGMAX] maxTotalThreadsPerThreadgroup];
            NSUInteger tx = (max_t >= 256u) ? 256u : 32u;
            [enc setComputePipelineState:ctx->pipes[AMPK_MTL_PIPE_ARGMAX]];
            [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_SLAB];
            [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
            [enc setBuffer:ctx->slab_buf offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
            [enc setBytes:&a length:sizeof(a) atIndex:AMPK_MTL_BUF_ARGS];
            [enc dispatchThreadgroups:MTLSizeMake(1, 1, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
            [enc endEncoding];
            [cmd commit];
            [cmd waitUntilCompleted];
            cmd_ok = ([cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil);
            if (has_fp0 && mtl_measure_fp(&fp1) && fp1 > fp0) {
                uint64_t delta = fp1 - fp0;
                if (delta > m->metal_stats.step_metal_bytes) m->metal_stats.step_metal_bytes = delta;
            }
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
