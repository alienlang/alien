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
    if (ampk_metal_test_measure_footprint(out_bytes)) return 1;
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

/* Open-time compact math probe (Section 8.4): contraction detector, div/sqrt hard cases, subnormals. */
static int mtl_probe_math(ampk_metal_ctx *ctx, id<MTLBuffer> ibuf, id<MTLBuffer> obuf, id<MTLBuffer> cbuf) {
    uint32_t *in_u = (uint32_t *)[ibuf contents];
    uint32_t *out_u = (uint32_t *)[obuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)[cbuf contents];
    ampk_mtl_probe_args pa;

    /* 1. Contraction detector: (1 + 2^-13) * (1 - 2^-13) - 1 == 0.0f exact (not -2^-26). */
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    AMPK_MEMSET(&pa, 0, sizeof(pa));
    in_u[0] = 0x3F800400u;
    in_u[1] = 0x3F7FF800u;
    in_u[2] = 0x3F800000u;
    pa.mode = AMPK_MTL_PROBE_CONTRACT;
    pa.count = 3u;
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
    pa.mode = AMPK_MTL_PROBE_DIV_BATCH;
    pa.count = 8u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u || out_u[0] != 0x00000001u) return 0;
    for (uint32_t i = 0u; i < 8u; i++) {
        volatile float va = ampk_bits_f32(div_pairs[2u * i]);
        volatile float vb = ampk_bits_f32(div_pairs[2u * i + 1u]);
        float ref = va / vb;
        if (out_u[i] != ampk_f32_bits(ref)) return 0;
    }

    /* 3. Square-root hard cases bit-for-bit against exact IEEE-754 ampk_sqrt_f32. */
    static const uint32_t sqrt_in[12] = {
        0x00000000u, 0x80000000u, 0x00000001u, 0x007fffffu,
        0x00800000u, 0x3f800000u, 0x40000000u, 0x40400000u,
        0x7f7fffffu, 0x3f800001u, 0x5a5a5a5au, 0x2b3c4d5eu
    };
    AMPK_MEMCPY(in_u, sqrt_in, sizeof(sqrt_in));
    pa.mode = AMPK_MTL_PROBE_SQRT_BATCH;
    pa.count = 12u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u) return 0;
    for (uint32_t i = 0u; i < 12u; i++) {
        if (out_u[i] != ampk_f32_bits(ampk_sqrt_f32(ampk_bits_f32(sqrt_in[i])))) return 0;
    }

    /* 4. Subnormal preservation: MUL(2^-63,2^-64), subnormal sum, normal diff, hard div. */
    static const uint32_t sub_in[8] = {
        0x20000000u, 0x1f800000u, 0x00000001u, 0x00000002u,
        0x00800001u, 0x00800000u, 0x00000001u, 0x3f2aaaabu
    };
    AMPK_MEMCPY(in_u, sub_in, sizeof(sub_in));
    pa.mode = AMPK_MTL_PROBE_SUBNORMAL;
    pa.count = 8u;
    if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, 32u) ||
        ctrl->status != 0u || out_u[0] != 0x00400000u || out_u[1] != 0x00000003u ||
        out_u[2] != 0x00000001u || out_u[3] != 0x00000001u) return 0;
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
 * BOTH F16 and Q8_0 KV caches, exercising adot, fmx, expdiff, 8-partial sum, tile fold & div. */
static int mtl_probe_attn_kv(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf,
                             const float *x_in) {
    uint8_t *sb = (uint8_t *)[sbuf contents];
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb;
    float *out_f = (float *)(void *)(sb + 4096u);
    const uint32_t hd = 32u, vs = 66u;
    const float scale = 0.17677669529663687f;

    for (int q8 = 0; q8 < 2; q8++) {
        uint32_t kv_rb = q8 ? 34u : 64u;
        uint64_t kv_off = 16384u, side_str = (uint64_t)vs * kv_rb;
        uint8_t *kbase = sb + kv_off, *vbase = kbase + side_str;
        uint32_t rng = q8 ? 0x13579BDFu : 0x2468ACE0u;
        for (uint32_t p = 0u; p < vs; p++) {
            float kv[32], vv[32];
            for (uint32_t j = 0u; j < hd; j++) {
                rng = rng * 1664525u + 1013904223u;
                kv[j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0001f;
                rng = rng * 1664525u + 1013904223u;
                vv[j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.0001f;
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
        if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ATTN, sbuf, wbuf, wbuf, &aa, sizeof(aa), 1u, 64u) ||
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

static int mtl_probe_exact_kernels(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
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
    ampk_store_u16(w_q8, ampk_f32_to_f16(0.0625f));
    for (uint32_t i = 0u; i < 16u; i++) { cos_t[i] = 0.8f; sin_t[i] = 0.6f; }
    tok_in[0] = 0;
    return mtl_probe_kernels_a(ctx, sbuf, wbuf, x_in, w_f32, w_q8) &&
           mtl_probe_kernels_b(ctx, sbuf, wbuf, x_in, y_in, w_f32) &&
           mtl_probe_attn_kv(ctx, sbuf, wbuf, x_in);
}

static int mtl_probe_fenv_body(void *p) {
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)p;
    id<MTLBuffer> ibuf = [ctx->dev newBufferWithLength:256u options:MTLResourceStorageModeShared];
    id<MTLBuffer> obuf = [ctx->dev newBufferWithLength:256u options:MTLResourceStorageModeShared];
    id<MTLBuffer> cbuf = [ctx->dev newBufferWithLength:64u options:MTLResourceStorageModeShared];
    id<MTLBuffer> sbuf = [ctx->dev newBufferWithLength:32768u options:MTLResourceStorageModeShared];
    id<MTLBuffer> wbuf = [ctx->dev newBufferWithLength:2048u options:MTLResourceStorageModeShared];
    int ok = (ibuf && obuf && cbuf && sbuf && wbuf) &&
             mtl_probe_math(ctx, ibuf, obuf, cbuf) &&
             mtl_probe_exact_kernels(ctx, sbuf, wbuf);
    if (wbuf) [wbuf release];
    if (sbuf) [sbuf release];
    if (cbuf) [cbuf release];
    if (obuf) [obuf release];
    if (ibuf) [ibuf release];
    return ok ? AMPK_OK : AMPK_ERR_UNSUPPORTED;
}

static int mtl_run_open_probe(ampk_metal_ctx *ctx) {
    return ampk_fenv_call(mtl_probe_fenv_body, ctx) == AMPK_OK;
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
    if (!ampk_metal_test_skip_msl_hash() && (ampk_metal_msl_len() == 0u || msl_h != qe->msl_hash)) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, AMPK_MTL_REJ_MSL_HASH, 0u, 0u, qe);
        ampk_metal_open_unlock();
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "Metal MSL runtime hash mismatch");
    }

    uint64_t fp_before = 0u;
    int has_fp = mtl_measure_fp(&fp_before);
    ampk_metal_ctx *ctx = NULL;
    int rc = AMPK_ERR_UNSUPPORTED;

    @autoreleasepool {
        if (out_obj_created) *out_obj_created = 1;
        ampk_metal_test_notify_create();
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        if (!dev) {
            reason = AMPK_MTL_REJ_NO_DEVICE;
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
                    if (ok && !mtl_run_open_probe(ctx)) {
                        reason = AMPK_MTL_REJ_PROBE;
                        ok = 0;
                    }
                    if (ok) rc = AMPK_OK;
                }
            }
        }
    }

    if (rc == AMPK_OK && has_fp) {
        uint64_t limit = qe->allowance_bytes + ((m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u);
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
    [enc dispatchThreadgroups:MTLSizeMake((a.dim1 + 3u) / 4u, 1, 1) threadsPerThreadgroup:MTLSizeMake(128, 1, 1)];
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
            if (n == 1u) { pipe = AMPK_MTL_PIPE_MATMUL_DECODE; gx = (a.dim1 + 3u) / 4u; }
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
            pipe = AMPK_MTL_PIPE_ATTN; gx = n * heads;
            break;
        default: return;
    }

    [enc setComputePipelineState:ctx->pipes[pipe]];
    if (w_sp != UINT32_MAX) [enc setBuffer:ctx->span_bufs[w_sp] offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
    if (aux_sp != UINT32_MAX) [enc setBuffer:ctx->span_bufs[aux_sp] offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
    [enc setBytes:&a length:sizeof(a) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(gx, gy, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
}

/* Execute all STEP ops serially in ONE command buffer + ONE compute encoder (Section 6.3, 8.4). */
int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    if (!m || !m->metal_ctx) return AMPK_ERR_BACKEND;
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx;
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    if (ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_STEP)) return AMPK_ERR_BACKEND;

    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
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
    return st ? (int)st : AMPK_OK;
}

/* Dispatch greedy GPU argmax over LOGITS_OUT without modifying model state on error (Section 8.4). */
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    if (!m || !m->metal_ctx || !out_token) return AMPK_ERR_BACKEND;
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx;
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    if (ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_SAMPLE)) return AMPK_ERR_BACKEND;

    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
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
    mtl_ctx_destroy(ctx);
}

#endif /* defined(__APPLE__) */
