/* Apple Objective-C Metal backend for AMPK text STEP and greedy argmax (Sections 6.3, 7.3-7.4,
 * 7.11, 8.4). Built ONLY on Apple at -Os -fno-objc-arc -fobjc-abi-version=2; emits the single
 * copy of embedded MSL source storage via AMPK_METAL_MSL_DEFINE_STORAGE. */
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
#if (defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000) || (defined(__IPHONE_OS_VERSION_MAX_ALLOWED) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 170000)
#define MTL_SDK14 1
#endif
#if (defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 150000) || (defined(__IPHONE_OS_VERSION_MAX_ALLOWED) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 180000)
#define MTL_SDK15 1
#endif
#if (defined(__MAC_OS_X_VERSION_MAX_ALLOWED) && __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000) || (defined(__IPHONE_OS_VERSION_MAX_ALLOWED) && __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000)
#define MTL_SDK26 1
#endif
/* Compile-time LP64 ABI & constant pins for ampk_metal_meta_s.als & ampk_metal_e3_s.als. mlm_abi_pins.aln checks the same
 * layouts on every host; ampk_run.c pins the records that the portable metadata leaves read. */
#define P(T,f,o,s) (offsetof(T,f)==(o)&&sizeof(((const T*)0)->f)==(s))
#define S(T,n) (sizeof(T)==(n))
#define C(a,b) (AMPK_##a==(b))
#define M(a,b) (AMPK_MTL_##a==(b))
#define R(a,b) (AMPK_MTL_REJ_##a==(b))
#define O(a,b) (AMPK_OP_##a==(b))
typedef ampk_budget_info B0; typedef ampk_mtl_op_args A0; typedef ampk_mtl_e3_op_desc D0;
typedef ampk_mtl_e6_logits_io L6; typedef ampk_metal_envelope E0; typedef ampk_metal_plan_demand M0;
typedef ampk_metal_open_stats S0;
typedef ampk_mtl_e5_post_io P5; typedef ampk_metal_ftz_params F0; typedef ampk_metal_qual_entry Q0;
typedef ampk_mtl_e4_probe_pkt K0;
_Static_assert(S(void*,8u)&&C(OP_COUNT_MAX,65536u)&&S(B0,88u)&&P(B0,total_bytes,0u,8u)&&P(B0,owned_bytes,8u,8u)&&
    P(B0,measured_bytes,16u,8u)&&P(B0,cgroup_bytes,24u,8u)&&P(B0,margin_bytes,32u,8u)&&P(B0,slab_bytes,40u,8u)&&
    P(B0,worker_stack_bytes,48u,8u)&&P(B0,mapped_weights_bytes,56u,8u)&&P(B0,eff_ctx,64u,4u)&&
    P(B0,eff_threads,68u,4u)&&P(B0,wasm_initial_extent,72u,8u)&&P(B0,wasm_retained_bytes,80u,8u)&&
    S(A0,144u)&&P(A0,status_off,0u,8u)&&P(A0,in0_off,8u,8u)&&P(A0,in1_off,16u,8u)&&P(A0,out_off,24u,8u)&&P(A0,wq_off,32u,8u)&&P(A0,ws_off,40u,8u)&&P(A0,aux_off,48u,8u)&&P(A0,kv_base_off,56u,8u)&&P(A0,kv_side_stride,64u,8u)&&P(A0,kv_head_stride,72u,8u)&&P(A0,in0_stride,80u,4u)&&P(A0,in1_stride,84u,4u)&&P(A0,out_stride,88u,4u)&&P(A0,op,92u,4u)&&P(A0,flags,96u,4u)&&P(A0,n_rows,100u,4u)&&P(A0,pos,104u,4u)&&P(A0,dim0,108u,4u)&&P(A0,dim1,112u,4u)&&P(A0,dim2,116u,4u)&&P(A0,dt,120u,4u)&&P(A0,layout,124u,4u)&&P(A0,kv_row_bytes,128u,4u)&&P(A0,f0,132u,4u)&&
    S(D0,328u)&&P(D0,a,0u,144u)&&P(D0,r2_off,144u,8u)&&P(D0,r3_off,152u,8u)&&P(D0,r0_gpu_off,160u,8u)&&P(D0,kv_layer_stride,168u,8u)&&P(D0,kv_side_stride,176u,8u)&&P(D0,kv_head_stride,184u,8u)&&P(D0,kv_row_bytes,192u,4u)&&P(D0,emb,196u,4u)&&P(D0,heads,200u,4u)&&P(D0,kvh,204u,4u)&&P(D0,hd,208u,4u)&&P(D0,rope_mode,212u,4u)&&P(D0,kv_fmt,216u,4u)&&P(D0,pos,220u,4u)&&P(D0,n_rows,224u,4u)&&P(D0,pad_m,228u,4u)&&P(D0,pipe,232u,4u)&&P(D0,gx,236u,4u)&&P(D0,gy,240u,4u)&&P(D0,tx,244u,4u)&&P(D0,w_sp,248u,4u)&&P(D0,aux_sp,252u,4u)&&P(D0,w_vid,256u,4u)&&P(D0,aux_vid,260u,4u)&&P(D0,op64,264u,64u)&&
    S(L6,352u)&&P(L6,pair,0u,288u)&&P(L6,row_off,288u,8u)&&P(L6,gpu_off,296u,8u)&&P(L6,r4_off,304u,8u)&&P(L6,log_off,312u,8u)&&P(L6,row_str,320u,4u)&&P(L6,n,324u,4u)&&P(L6,v1_vid,328u,4u)&&P(L6,nspans,332u,4u)&&P(L6,w_sp_out,336u,4u)&&P(L6,gx_out,340u,4u)&&P(L6,pad0,344u,8u)&&S(E0,48u)&&P(E0,max_P,0u,4u)&&P(E0,max_dispatches,4u,4u)&&P(E0,max_bindings_per_cmd,8u,4u)&&P(E0,max_grid_x,12u,4u)&&P(E0,max_scratch_bytes,16u,8u)&&P(E0,max_spans,24u,4u)&&P(E0,max_wrapped_bytes,32u,8u)&&P(E0,max_pipelines,40u,4u)&&P(E0,max_vocab,44u,4u)&&
    S(M0,48u)&&P(M0,P,0u,4u)&&P(M0,dispatches,4u,4u)&&P(M0,bindings_per_cmd,8u,4u)&&P(M0,max_grid_x,12u,4u)&&P(M0,scratch_bytes,16u,8u)&&P(M0,spans,24u,4u)&&P(M0,wrapped_bytes,32u,8u)&&P(M0,pipelines,40u,4u)&&P(M0,vocab,44u,4u)&&S(S0,104u)&&P(S0,active,0u,4u)&&P(S0,profile,4u,4u)&&P(S0,fallback_reason,8u,4u)&&P(S0,object_created,12u,4u)&&P(S0,residual_bytes,16u,8u)&&P(S0,gpu_family,32u,32u)&&P(S0,os_build,64u,32u)&&P(S0,allowance_bytes,96u,8u)&&
    S(P5,40u)&&P(P5,fp0,0u,8u)&&P(P5,fp1,8u,8u)&&P(P5,step_bytes,16u,8u)&&P(P5,vocab,24u,4u)&&
    P(P5,cached_valid,28u,4u)&&P(P5,cached_idx,32u,4u)&&P(P5,pad,36u,4u)&&
    S(F0,8u)&&P(F0,input_daz,0u,1u)&&P(F0,tininess_rule,1u,1u)&&P(F0,compare_daz,2u,1u)&&P(F0,daz_sign,3u,1u)&&P(F0,ftz_sign,4u,1u)&&S(Q0,120u)&&P(Q0,allowance_bytes,40u,8u)&&P(Q0,profile,48u,4u)&&P(Q0,highest_apple_gpu_family,52u,4u)&&P(Q0,ftz,64u,8u)&&P(Q0,env,72u,48u)&&S(K0,160u)&&P(K0,a,0u,144u)&&P(K0,pipe,144u,4u)&&P(K0,gx,148u,4u)&&P(K0,tx,152u,4u)&&P(ampk_mtl_gpu_ctrl,status,0u,4u)&&P(ampk_mtl_gpu_ctrl,argmax_idx,4u,4u), "ampk_metal_meta_s.als & ampk_metal_e3_s.als LP64 ABI pin");
_Static_assert(C(META_PREFIX_BYTES,512u)&&C(TENSORS_HEADER,16u)&&C(TENSOR_ENTRY,64u)&&C(SPAN_ENTRY,16u)&&C(PLAN_HEADER,16u)&&C(PROGRAM_ENTRY,16u)&&C(VIEW_ENTRY,32u)&&C(OP_ENTRY,64u)&&C(MEMPLAN_HEADER,16u)&&C(BUFFER_ENTRY,32u)&&C(B_OFFSET,8u)&&C(V_OFFSET,8u)&&C(V_STRIDE,16u)&&C(O_F32,56u)&&C(LAYOUT_GGUF,0)&&C(A8_32_BYTES,36u)&&C(A8_256_BYTES,276u)&&C(OPF_QUANT_A8_32,1u)&&C(OPF_QUANT_A8_256,2u)&&M(F_CHECK_FINITE,65536u)&&M(PIPE_EMBED,0)&&M(PIPE_NORM,1)&&M(PIPE_HEAD_RMSNORM,2)&&M(PIPE_QUANT_A8,3)&&M(PIPE_MATMUL_DECODE,4)&&M(PIPE_MATMUL_PREFILL,5)&&M(PIPE_ELEM,6)&&M(PIPE_ROPE,7)&&M(PIPE_KV_WRITE,8)&&M(PIPE_ATTN,9)&&M(PIPE_ARGMAX,10)&&C(DT_F32,0)&&C(DT_F16,1)&&C(ROPE_NORMAL,1)&&C(ROPE_NEOX,2)&&C(FTZ_TINY_BEFORE_ROUNDING,0)&&M(PROF_NONE,0)&&
    C(KIND_TEXT,1)&&C(M_MODEL_KIND,0u)&&C(M_EMBED,44u)&&C(M_HEADS,52u)&&C(M_KV_HEADS,56u)&&C(M_HEAD_DIM,60u)&&C(M_VOCAB,64u)&&C(M_P,72u)&&C(M_KV_FORMAT,76u)&&C(M_ROPE_MODE,80u)&&C(OK,0)&&C(ERR_BACKEND,8)&&C(P_PROGRAMS,0u)&&C(P_OPS,4u)&&C(P_VIEWS,8u)&&C(V_TARGET,0u)&&C(V_ROWS,24u)&&C(VIEW_TENSOR,0x80000000u)&&C(O_OPCODE,0u)&&C(O_FLAGS,2u)&&C(O_VIEWS,8u)&&C(O_INTS,32u)&&C(OPF_BIAS,4u)&&C(OPF_FUSED_ROPE,8u)&&O(EMBED,1)&&O(RMSNORM,2)&&O(LAYERNORM,3)&&O(HEAD_RMSNORM,4)&&O(QUANT_A8,5)&&O(MATMUL,6)&&O(ADD,7)&&O(MUL,8)&&O(SILU,9)&&O(SWIGLU,10)&&O(GELU,11)&&O(POS_EMBED,17)&&O(ROPE,18)&&O(KV_WRITE,19)&&O(ATTN,20)&&O(LOGITS,21)&&C(DT_Q4_0,2)&&C(DT_Q8_0,8)&&C(DT_Q4_K,12)&&C(DT_Q6_K,14)&&(((1u<<AMPK_DT_Q4_0)|(1u<<AMPK_DT_Q8_0)|(1u<<AMPK_DT_Q4_K)|(1u<<AMPK_DT_Q6_K))==20740u)&&
    C(FTZ_TINY_AFTER_ROUNDING_IN_FORMAT,2)&&C(FTZ_SIGN_NA,0)&&C(FTZ_SIGN_SIGNED,1)&&C(FTZ_SIGN_PLUS_ZERO,2)&&M(FAMILY_APPLE1,1001)&&M(PROF_STRICT,1)&&M(PROF_FTZ_V1,2)&&M(MAX_REDUCTION,1048576u)&&M(MAX_HEAD_DIM,256u)&&M(PIPELINE_COUNT,12u)&&C(VALUE_LIMIT,281474976710656ull)&&C(MARGIN_FLOOR,33554432ull)&&M(OK,0)&&R(NOT_TEXT,1)&&R(UNQUALIFIED_DEVICE,3)&&R(UNQUALIFIED_OS,4)&&R(MSL_HASH,5)&&R(NO_ALLOWANCE,6)&&R(UNSUPPORTED_OP,8)&&R(MATRIX_DTYPE,9)&&R(REDUCTION_LEN,10)&&R(ENV_P,11)&&R(ENV_DISPATCHES,12)&&R(ENV_BINDINGS,13)&&R(ENV_GRID,14)&&R(ENV_SCRATCH,15)&&R(ENV_SPANS,16)&&R(ENV_WRAPPED,17)&&R(ENV_PIPELINES,18)&&R(ENV_VOCAB,19)&&R(MAX_BUF_LEN,21)&&R(FOOTPRINT,27)&&R(POLICY,28)&&R(BAD_PROFILE,29), "ampk_metal_meta_s.als & ampk_metal_e3_s.als format/enum/reason constant pin");
#undef O
#undef R
#undef M
#undef C
#undef S
#undef P
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);
typedef struct {
    id<MTLDevice> dev; id<MTLCommandQueue> queue; id<MTLComputePipelineState> pipes[AMPK_MTL_PIPELINE_COUNT];
    id<MTLBuffer> slab_buf; uint32_t cached_argmax_valid, cached_argmax_idx, nspans; id<MTLBuffer> span_bufs[];
} ampk_metal_ctx;
static const char *const k_pipe_names[AMPK_MTL_PIPELINE_COUNT] = {
    "ampk_k_embed", "ampk_k_norm", "ampk_k_head_rmsnorm", "ampk_k_quant_a8", "ampk_k_matmul_decode", "ampk_k_matmul_prefill",
    "ampk_k_elem", "ampk_k_rope", "ampk_k_kv_write", "ampk_k_attn", "ampk_k_argmax", "ampk_k_probe_math"
};
static int64_t mtl_sec_sz(const ampk_model *m, int s) { int i = m->pi.idx[s]; return ((unsigned)i < AMPK_SLOTS) ? (int64_t)m->pi.sec[i].size : 0; }
static int mtl_measure_fp(uint64_t *out) { return ampk_metal_test_has_footprint_hook() ? ampk_metal_test_measure_footprint(out) : ampk_apple_phys_footprint(out, NULL, NULL); }
static int mtl_bits_eq_n(const float *a, const float *b, uint32_t n) { return memcmp(a, b, (size_t)n * 4u) == 0; } static double mtl_absd(double x) { return x < 0.0 ? -x : x; }
static float mtl_lcg_f(uint32_t *rng, float sc) { *rng = *rng * 1664525u + 1013904223u; return ((float)((int32_t)(*rng >> 16) - 32768)) * sc; }
static void mtl_ctx_destroy(ampk_metal_ctx *ctx) {
    if (!ctx) return;
    @autoreleasepool { for (uint32_t i = 0u; i < ctx->nspans; i++) { [ctx->span_bufs[i] release]; ctx->span_bufs[i] = nil; } for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) { [ctx->pipes[p] release]; ctx->pipes[p] = nil; } [ctx->slab_buf release]; [ctx->queue release]; [ctx->dev release]; }
    free(ctx);
}
static int mtl_dispatch_probe(ampk_metal_ctx *ctx, uint32_t pipe, id<MTLBuffer> b0, id<MTLBuffer> b1, id<MTLBuffer> b2, const void *args, size_t args_len, uint32_t gx, uint32_t tx) {
    int ok = 0;
    @autoreleasepool {
        id<MTLCommandBuffer> cmd = [ctx->queue commandBuffer]; id<MTLComputeCommandEncoder> enc = cmd ? [cmd computeCommandEncoder] : nil;
        if (cmd && enc) {
            [enc setComputePipelineState:ctx->pipes[pipe]];
            if (b0) { [enc setBuffer:b0 offset:0 atIndex:AMPK_MTL_BUF_SLAB]; } if (b1) { [enc setBuffer:b1 offset:0 atIndex:AMPK_MTL_BUF_WSPAN]; } if (b2) { [enc setBuffer:b2 offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN]; }
            [enc setBytes:args length:(NSUInteger)args_len atIndex:AMPK_MTL_BUF_ARGS]; [enc dispatchThreadgroups:MTLSizeMake(gx, 1, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
            [enc endEncoding]; [cmd commit]; [cmd waitUntilCompleted]; ok = ([cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil);
        }
    }
    return ok;
}
static int mtl_run_probe_op(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf, int64_t kind, int64_t sub) {
    ampk_mtl_e4_probe_pkt pkt; uint8_t *sb = (uint8_t *)[sbuf contents]; AMPK_MEMSET(sb, 0, sizeof(ampk_mtl_gpu_ctrl));
    int64_t ok = (kind < 5) ? ampk_mtl_e4_probe_op_a(&pkt, (int64_t)sizeof(pkt), kind, sub) : ampk_mtl_e4_probe_op_b(&pkt, (int64_t)sizeof(pkt), kind, sub);
    return ok && mtl_dispatch_probe(ctx, pkt.pipe, sbuf, wbuf, wbuf, &pkt.a, sizeof(pkt.a), pkt.gx, pkt.tx) && ((const ampk_mtl_gpu_ctrl *)(const void *)sb)->status == 0u;
}
static int mtl_run_math_mode(ampk_metal_ctx *ctx, id<MTLBuffer> cbuf, id<MTLBuffer> ibuf, id<MTLBuffer> obuf, uint32_t mode, uint32_t count, uint32_t tx, size_t poison) {
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)[cbuf contents]; ampk_mtl_probe_args pa = {mode, count, 0u, 0u, 0u, 0u, 0u, 0u};
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl)); if (poison > 0u) AMPK_MEMSET([obuf contents], 0x5A, poison);
    return mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_PROBE_MATH, cbuf, ibuf, obuf, &pa, sizeof(pa), 1u, tx) && ctrl->status == 0u;
}
static int mtl_pack_kv_row(uint8_t *dst, const float *row, int q8) {
    if (!q8) { for (uint32_t j = 0u; j < 32u; j++) ampk_store_u16(dst + 2u * j, ampk_f32_to_f16(row[j])); return 1; }
    uint8_t a8[AMPK_A8_32_BYTES]; if (ampk_quant_a8_32_scalar(row, 32u, a8) != AMPK_OK) return 0;
    dst[0] = a8[0]; dst[1] = a8[1]; AMPK_MEMCPY(dst + 2u, a8 + 4u, 32u); return 1;
}
#define P_OP(k, s) mtl_run_probe_op(ctx, sbuf, wbuf, (k), (s))
#define P_EQ(k, s) (P_OP((k), (s)) && mtl_bits_eq_n(out_f, ref, 32u))
#define M_OP(m, c, t, p) mtl_run_math_mode(ctx, cbuf, ibuf, obuf, (m), (c), (t), (p))
static int mtl_probe_math(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe, id<MTLBuffer> ibuf, id<MTLBuffer> obuf, id<MTLBuffer> cbuf) {
    static const struct { int64_t fm; uint32_t pm, cnt, tx; size_t poison; int strict_only; } kc[3] = { {0, AMPK_MTL_PROBE_CONTRACT, 3u, 1u, 0u, 0}, {3, AMPK_MTL_PROBE_SUBNORMAL, 8u, 32u, 16u, 1}, {4, AMPK_MTL_PROBE_FLOAT_RT, 6u, 32u, 24u, 0} };
    uint32_t *in_u = (uint32_t *)[ibuf contents], *out_u = (uint32_t *)[obuf contents], ref_u[16]; float ref_f[12];
    for (int k = 0; k < 3; k++) if (!(kc[k].strict_only && qe->profile != AMPK_MTL_PROF_STRICT) && (!ampk_mtl_e4_fill_math_probe(in_u, 256, kc[k].fm) || !M_OP(kc[k].pm, kc[k].cnt, kc[k].tx, kc[k].poison) || !ampk_mtl_e4_verify_math_probe(out_u, 256, kc[k].fm))) return 0;
    if (!ampk_mtl_e4_fill_math_probe(ref_u, 64, 1)) return 0; AMPK_MEMCPY(in_u, ref_u, 64u); if (!M_OP(AMPK_MTL_PROBE_DIV_BATCH, 8u, 32u, 0u) || out_u[0] != 1u) return 0;
    for (uint32_t i = 0u; i < 8u; i++) { volatile float va = ampk_bits_f32(ref_u[2u * i]), vb = ampk_bits_f32(ref_u[2u * i + 1u]); ref_f[i] = va / vb; }
    if (!mtl_bits_eq_n((const float *)(const void *)out_u, ref_f, 8u) || !ampk_mtl_e4_fill_math_probe(ref_u, 48, 2)) return 0; AMPK_MEMCPY(in_u, ref_u, 48u); if (!M_OP(AMPK_MTL_PROBE_SQRT_BATCH, 12u, 32u, 0u)) return 0;
    for (uint32_t i = 0u; i < 12u; i++) ref_f[i] = ampk_sqrt_f32(ampk_bits_f32(ref_u[i])); if (!mtl_bits_eq_n((const float *)(const void *)out_u, ref_f, 12u)) return 0;
    if (!ampk_mtl_e11_ftz_p5(in_u, 96) || !M_OP(AMPK_MTL_PROBE_FTZ_PARAMS, 24u, 32u, 48u) ||
        !ampk_mtl_e3_verify_ftz_probe(qe, sizeof *qe, out_u, 48)) return 0;
    (void)ampk_mtl_e3_fill_probe_buf((uint8_t *)in_u, 256, 0); return M_OP(AMPK_MTL_PROBE_PRIMS, 256u, 32u, 40u) && ampk_mtl_e3_verify_prims_probe((const uint8_t *)in_u, 256, out_u, 40);
}
static int mtl_probe_kernels_ab(ampk_metal_ctx *ctx, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf, float *x_in, const float *y_in, const float *w_f32, const uint8_t *w_q8) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *out_a8 = sb + 6144u, r32[AMPK_A8_32_BYTES], r256[AMPK_A8_256_BYTES]; float *out_f = (float *)(void *)(sb + 4096u), ref[32];
    if (ampk_quant_a8_32_scalar(x_in, 32u, r32) != AMPK_OK || !P_OP(0, 0) || memcmp(out_a8, r32, sizeof(r32)) != 0 ||
        ampk_quant_a8_256_scalar(x_in, 256u, r256) != AMPK_OK || !P_OP(0, 1) || memcmp(out_a8, r256, sizeof(r256)) != 0) return 0;
    float dq = ampk_f16_to_f32(ampk_load_u16(w_q8)), denom = ampk_sqrt_f32(ampk_sum_sq_f32(x_in, 32u) * (1.0f / 32.0f) + 1e-5f);
    for (uint32_t i = 0u; i < 32u; i++) ref[i] = dq * (float)(int8_t)w_q8[2u + i]; if (!P_EQ(1, 0)) return 0;
    for (uint32_t i = 0u; i < 32u; i++) ref[i] = (x_in[i] / denom) * w_f32[i]; if (!P_EQ(2, 0)) return 0;
    AMPK_MEMCPY(out_f, x_in, 128u); if (!P_EQ(2, 1) || !P_OP(2, 2)) return 0;
    const float *b_f32 = (const float *)(const void *)((const uint8_t *)[wbuf contents] + 512u); float mean = ampk_sum_f32(x_in, 32u) * (1.0f / 32.0f), p8[8] = {0};
    for (uint32_t i = 0u; i < 32u; i++) { float d = x_in[i] - mean; p8[i & 7u] += d * d; }
    float ldn = ampk_sqrt_f32((((p8[0] + p8[1]) + (p8[2] + p8[3])) + ((p8[4] + p8[5]) + (p8[6] + p8[7]))) * (1.0f / 32.0f) + 1e-5f);
    for (uint32_t i = 0u; i < 32u; i++) ref[i] = ((x_in[i] - mean) / ldn) * w_f32[i] + b_f32[i];
    if (ampk_quant_a8_32_scalar(ref, 32u, r32) != AMPK_OK || memcmp(out_a8, r32, sizeof(r32)) != 0) return 0;
    for (int64_t k = 0; k < 8; k++) { for (uint32_t i = 0u; i < 32u; i++) ref[i] = (k == 0) ? (x_in[i] + y_in[i]) : (k == 1) ? (x_in[i] * y_in[i]) : (k == 2) ? ampk_silu_f32(x_in[i]) : (k <= 5) ? ampk_gelu_f32(x_in[i], (uint32_t)(k - 3)) : (k == 6) ? (x_in[i] + w_f32[i]) : (ampk_silu_f32(x_in[i]) * x_in[32u + i]); if (!P_EQ(3, k)) return 0; }
    if (!P_OP(3, 8) || ampk_quant_a8_32_scalar(ref, 32u, r32) != AMPK_OK || memcmp(out_a8, r32, sizeof(r32)) != 0) return 0;
    for (int64_t m = 0; m < 2; m++) { AMPK_MEMCPY(out_f, x_in, 128u); for (uint32_t j = 0u; j < 16u; j++) { uint32_t p0 = m ? j : (2u * j), p1 = m ? (j + 16u) : (p0 + 1u); ref[p0] = x_in[p0] * 0.8f - x_in[p1] * 0.6f; ref[p1] = x_in[p0] * 0.6f + x_in[p1] * 0.8f; } if (!P_EQ(4, m)) return 0; }
    AMPK_MEMCPY(out_f, x_in, 128u); out_f[5] = 100.0f; out_f[19] = 100.0f; return P_OP(5, 0) && ((const ampk_mtl_gpu_ctrl *)(const void *)sb)->argmax_idx == 5u;
}
static int mtl_probe_attn_kv(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf, const float *x_in) {
    uint8_t *sb = (uint8_t *)[sbuf contents], qa[AMPK_A8_32_BYTES]; float *out_f = (float *)(void *)(sb + 4096u);
    const uint32_t hd = 32u, vs = 66u; const float scale = 0.17677669529663687f; int is_ftz = (qe->profile == AMPK_MTL_PROF_FTZ_V1);
    for (int q8 = 0; q8 < 2; q8++) {
        uint32_t kv_rb = q8 ? 34u : 64u, rng = q8 ? 0x13579BDFu : 0x2468ACE0u; uint8_t *kbase = sb + 16384u, *vbase = kbase + (uint64_t)vs * kv_rb;
        for (uint32_t p = 0u; p < vs; p++) {
            float kv[32], vv[32];
            if (is_ftz) (void)ampk_mtl_e11_ftz_kv_row(p, q8, kv, 128, vv, 128);
            else for (uint32_t j = 0u; j < hd; j++) { kv[j] = mtl_lcg_f(&rng, 1e-4f); vv[j] = mtl_lcg_f(&rng, 1e-4f); }
            if (p == vs - 1u) {
                uint8_t rk[64], rv[64]; AMPK_MEMCPY(sb + 8192u, kv, 128u); AMPK_MEMCPY(sb + 8448u, vv, 128u);
                if (!P_OP(6, (int64_t)q8) || !mtl_pack_kv_row(rk, kv, q8) || !mtl_pack_kv_row(rv, vv, q8) || memcmp(kbase + p * kv_rb, rk, kv_rb) != 0 || memcmp(vbase + p * kv_rb, rv, kv_rb) != 0) return 0;
            } else if (!mtl_pack_kv_row(kbase + p * kv_rb, kv, q8) || !mtl_pack_kv_row(vbase + p * kv_rb, vv, q8)) return 0;
        }
        if (!P_OP(7, (int64_t)q8) || (q8 && ampk_quant_a8_32_scalar(x_in, hd, qa) != AMPK_OK)) return 0;
        float M = 0.0f, L = 0.0f, O[32] = {0}, ref[32];
        for (uint32_t t0 = 0u; t0 < vs; t0 += 64u) {
            uint32_t tl = (vs - t0 < 64u) ? (vs - t0) : 64u; float sc[64], mt = 0.0f, ep[8] = {0}, ot[32] = {0};
            for (uint32_t j = 0u; j < tl; j++) { const uint8_t *kp = kbase + (t0 + j) * kv_rb; sc[j] = (q8 ? ampk_dot_q8_0_a8_32_scalar(kp, qa, 1u) : ampk_dot_f16_f32(kp, x_in, hd)) * scale; mt = (j == 0u) ? sc[j] : ampk_fmax(mt, sc[j]); }
            for (uint32_t j = 0u; j < tl; j++) {
                float ej = ampk_expdiff_f32(sc[j], mt); ep[j & 7u] += ej; const uint8_t *vp = vbase + (t0 + j) * kv_rb;
                for (uint32_t d = 0u; d < hd; d++) ot[d] += ej * (q8 ? (ampk_f16_to_f32(ampk_load_u16(vp)) * (float)(int8_t)vp[2u + d]) : ampk_f16_to_f32(ampk_load_u16(vp + 2u * d)));
            }
            float lt = ((ep[0] + ep[1]) + (ep[2] + ep[3])) + ((ep[4] + ep[5]) + (ep[6] + ep[7]));
            if (t0 == 0u) { M = mt; L = lt; AMPK_MEMCPY(O, ot, sizeof(O)); }
            else { float mn = ampk_fmax(M, mt), af = ampk_expdiff_f32(M, mn), bf = ampk_expdiff_f32(mt, mn); L = L * af + lt * bf; M = mn; for (uint32_t d = 0u; d < hd; d++) O[d] = O[d] * af + ot[d] * bf; }
        }
        for (uint32_t d = 0u; d < hd; d++) ref[d] = O[d] / L;
        if (!mtl_bits_eq_n(out_f, ref, hd)) return 0;
    }
    return 1;
}
static int mtl_probe_class12(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    uint8_t *sb = (uint8_t *)[sbuf contents], *wb = (uint8_t *)[wbuf contents]; ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)sb; ampk_mtl_op_args a;
    (void)ampk_mtl_e3_fill_probe_buf(wb, 128, 5); *(int32_t *)(void *)(sb + 128u) = 0; if (!P_OP(1, 1) || memcmp(sb + 4096u, wb, 128u) != 0) return 0;
    (void)ampk_mtl_e3_fill_probe_buf(sb + 256u, 128, 5); AMPK_MEMSET(sb + 6144u, 0xAA, AMPK_A8_32_BYTES); if (!P_OP(0, 2) || !ampk_open_e4_mem_is_zero(sb + 6144u, AMPK_A8_32_BYTES)) return 0;
    (void)ampk_mtl_e3_fill_probe_buf(sb + 8192u, 384, 6); if (!P_OP(6, 2) || !ampk_mtl_e7_verify_class1_kv(sb, 16512)) return 0;
    for (int64_t k = 0; k < 6; k++) {
        uint32_t am[4] = {0u, 0u, 0u, 0u}; (void)ampk_mtl_e3_prep_argmax_probe(sb + 4096u, 256, am, 16, k >> 1, k & 1);
        AMPK_MEMSET(ctrl, 0, sizeof(*ctrl)); (void)ampk_mtl_e5_encode_argmax_args(&a, (int64_t)sizeof(a), 0, 4096, (int64_t)am[1], 32);
        if (!mtl_dispatch_probe(ctx, AMPK_MTL_PIPE_ARGMAX, sbuf, wbuf, wbuf, &a, sizeof(a), 1u, am[0]) || ctrl->status != 0u || ctrl->argmax_idx != am[2] || ampk_le32(sb + 8u) != am[3]) return 0;
    }
    return ampk_mtl_e7_prep_class2(sb, 32768, wb, 2048, 0) && P_OP(3, 9) && ampk_mtl_e3_verify_class2_mul(qe, (int64_t)sizeof(*qe), (int64_t)ampk_le32(sb + 4096u)) &&
           ampk_mtl_e7_prep_class2(sb, 32768, wb, 2048, 1) && P_OP(2, 3) && ampk_le32(sb + 4096u) == 0x0A000000u &&
           ampk_mtl_e7_prep_class2(sb, 32768, wb, 2048, 2) && P_OP(6, 3) && ampk_mtl_e7_verify_class2_kv(sb, 16512);
}
static int mtl_probe_matmul(ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe, id<MTLBuffer> sbuf, id<MTLBuffer> wbuf) {
    static const uint32_t k_bs[3] = {34u, 144u, 210u}; uint8_t *sb = (uint8_t *)[sbuf contents], *wb = (uint8_t *)[wbuf contents];
    const float *bias = (const float *)(const void *)(wb + 128u), *got = (const float *)(const void *)(sb + 4096u); float xf[256], ref[4];
    (void)ampk_mtl_e3_fill_probe_buf(wb, 256, 4);
    if (!ampk_mtl_e7_fill_matmul_xf(xf, 1024, 0) || ampk_quant_a8_32_scalar(xf, 32u, sb + 256u) != AMPK_OK || ampk_quant_a8_256_scalar(xf, 256u, sb + 512u) != AMPK_OK ||
        !ampk_mtl_e7_fill_matmul_xf(xf, 128, 1) || ampk_quant_a8_32_scalar(xf, 32u, sb + 292u) != AMPK_OK) return 0;
    double u = 0x1p-24, eta = 0x1p-126, eps_min = 0x1p-149, gKB = (36.0 * u) / (1.0 - 36.0 * u) + (5.0 * u) / (1.0 - 5.0 * u); int is_ftz = (qe->profile == AMPK_MTL_PROF_FTZ_V1);
    for (uint32_t pref = 0u; pref < 2u; pref++) {
        if (!P_OP(8, (int64_t)pref)) return 0;
        for (uint32_t r = 0u; r < (pref ? 2u : 1u); r++) {
            const uint8_t *ar = sb + 256u + r * 36u; const float *gr = (const float *)(const void *)(sb + 4096u + r * 16u); double da = (double)ampk_f16_to_f32(ampk_load_u16(ar));
            for (uint32_t col = 0u; col < 4u; col++) {
                const uint8_t *wr = wb + col * 18u; double dw = (double)ampk_f16_to_f32(ampk_load_u16(wr)), T = 0.0;
                for (uint32_t j = 0u; j < 32u; j++) T += mtl_absd(dw * (double)((int)(j < 16u ? (wr[2u + j] & 15u) : (wr[2u + j - 16u] >> 4)) - 8) * da * (double)(int8_t)ar[4u + j]);
                double yg = (double)gr[col], yr = (double)(ampk_dot_q4_0_a8_32_scalar(wr, ar, 1u) + bias[col]);
                double lim = gKB * T + (is_ftz ? 96.0 : 32.0) * eta + u * (mtl_absd(yg) + mtl_absd(yr)) + (is_ftz ? 3.0 * eta : eps_min);
                if (!ampk_is_finite(gr[col]) || mtl_absd(yg - yr) > lim) return 0;
            }
        }
    }
    for (uint32_t ki = 0u; ki < 3u; ki++) {
        (void)ampk_mtl_e3_fill_probe_buf(wb, ki ? 1024 : 256, (int64_t)(ki + 1u)); if (!P_OP(8, (int64_t)(ki + 2u))) return 0;
        for (uint32_t col = 0u; col < 4u; col++) { const uint8_t *w = wb + col * k_bs[ki]; ref[col] = (ki == 0u) ? ampk_dot_q8_0_a8_32_scalar(w, sb + 256u, 1u) : (ki == 1u) ? ampk_dot_q4_k_a8_256_scalar(w, sb + 512u, 1u) : ampk_dot_q6_k_a8_256_scalar(w, sb + 512u, 1u); }
        if (!mtl_bits_eq_n(got, ref, 4u)) return 0;
    }
    return 1;
}
#undef M_OP
#undef P_EQ
#undef P_OP
typedef struct { ampk_metal_ctx *ctx; const ampk_metal_qual_entry *qe; } mtl_probe_env;
static int mtl_probe_fenv_body(void *p) {
    mtl_probe_env *pe = (mtl_probe_env *)p; static const uint32_t k_lens[5] = {256u, 256u, 64u, 32768u, 2048u}; id<MTLBuffer> bs[5] = {nil, nil, nil, nil, nil}; int ok = 1;
    for (int i = 0; i < 5; i++) if (!(bs[i] = [pe->ctx->dev newBufferWithLength:k_lens[i] options:MTLResourceStorageModeShared])) ok = 0;
    if (ok && mtl_probe_math(pe->ctx, pe->qe, bs[0], bs[1], bs[2])) {
        uint8_t *sb = (uint8_t *)[bs[3] contents], *wb = (uint8_t *)[bs[4] contents]; AMPK_MEMSET(sb, 0, 32768u); AMPK_MEMSET(wb, 0, 2048u);
        float *x_in = (float *)(void *)(sb + 256u), *y_in = (float *)(void *)(sb + 1536u), *w_f32 = (float *)(void *)wb, *b_f32 = (float *)(void *)(wb + 512u);
        (void)ampk_mtl_e6_fill_probe_common(wb, 2048, sb, 32768);
        if (pe->qe->profile == AMPK_MTL_PROF_FTZ_V1)
            (void)ampk_mtl_e11_ftz_vectors(x_in, 1024, y_in, 128, w_f32, 128, b_f32, 128,
                                           NULL, 0, wb + 1536u, 64, wb + 1792u, 64);
        else { uint32_t rng = 0x9E3779B9u; for (uint32_t i = 0u; i < 256u; i++) x_in[i] = mtl_lcg_f(&rng, 0.0005f); for (uint32_t i = 0u; i < 32u; i++) { y_in[i] = mtl_lcg_f(&rng, 0.0005f); w_f32[i] = 1.0f + (float)i * 0.01f; b_f32[i] = -0.1f + (float)i * 0.005f; } }
        ok = mtl_probe_kernels_ab(pe->ctx, bs[3], bs[4], x_in, y_in, w_f32, wb + 1024u) && mtl_probe_attn_kv(pe->ctx, pe->qe, bs[3], bs[4], x_in) &&
             mtl_probe_class12(pe->ctx, pe->qe, bs[3], bs[4]) && mtl_probe_matmul(pe->ctx, pe->qe, bs[3], bs[4]);
    } else ok = 0;
    for (int i = 4; i >= 0; i--) [bs[i] release];
    return ok ? AMPK_OK : AMPK_ERR_UNSUPPORTED;
}
static uint32_t mtl_probe_highest_apple_family(id<MTLDevice> dev) {
    uint32_t max_fam = AMPK_MTL_FAMILY_APPLE8;
#if defined(MTL_SDK14)
    if (@available(macOS 14.0, iOS 17.0, *)) max_fam = (uint32_t)MTLGPUFamilyApple9;
#endif
#if defined(MTL_SDK26)
    if (@available(macOS 26.0, iOS 26.0, *)) max_fam = (uint32_t)MTLGPUFamilyApple10;
#endif
    for (uint32_t fam = max_fam; fam >= AMPK_MTL_FAMILY_APPLE1; fam--) if ([dev supportsFamily:(MTLGPUFamily)fam]) return fam;
    return AMPK_MTL_FAMILY_NONE;
}
static int mtl_check_device_binding(id<MTLDevice> dev, const ampk_metal_qual_entry *qe) {
    if (!dev || !qe || qe->highest_apple_gpu_family < AMPK_MTL_FAMILY_APPLE1 || !qe->mtl_device_name || !qe->mtl_device_name[0]) return 0;
    uint32_t live_fam = 0u; const char *live_name = NULL;
    if (!ampk_metal_test_get_live_device_mock(&live_fam, &live_name)) { live_fam = mtl_probe_highest_apple_family(dev); NSString *ns = [dev name]; live_name = ns ? [ns UTF8String] : NULL; }
    return live_fam == qe->highest_apple_gpu_family && live_name && strcmp(live_name, qe->mtl_device_name) == 0;
}
static int mtl_has_contract_ctrl(void) {
#if defined(MTL_SDK15)
    if (@available(macOS 15.0, iOS 18.0, *)) return 1;
#endif
    return 0;
}
static id<MTLLibrary> mtl_compile_library(id<MTLDevice> dev, uint32_t *out_reason) {
    const char *src_c = ampk_metal_msl_source(); size_t src_len = ampk_metal_msl_len();
    if (!src_c || !src_len) { *out_reason = AMPK_MTL_REJ_COMPILE; return nil; } if (!mtl_has_contract_ctrl()) { *out_reason = AMPK_MTL_REJ_NO_CONTRACT_CTRL; return nil; }
    MTLCompileOptions *opts = [[MTLCompileOptions alloc] init]; if (!opts) { *out_reason = AMPK_MTL_REJ_COMPILE; return nil; }
#if defined(MTL_SDK15)
    if (@available(macOS 15.0, iOS 18.0, *)) { opts.mathMode = MTLMathModeSafe; opts.mathFloatingPointFunctions = MTLMathFloatingPointFunctionsPrecise; }
#endif
    NSString *src = [[NSString alloc] initWithBytesNoCopy:(void *)(uintptr_t)src_c length:(NSUInteger)src_len encoding:NSUTF8StringEncoding freeWhenDone:NO];
    NSError *ns_err = nil; id<MTLLibrary> lib = src ? [dev newLibraryWithSource:src options:opts error:&ns_err] : nil; [src release]; [opts release]; if (!lib) { *out_reason = AMPK_MTL_REJ_COMPILE; } return lib;
}
static id<MTLBuffer> mtl_wrap_buf(id<MTLDevice> dev, const void *ptr, uint64_t len) { return [dev newBufferWithBytesNoCopy:(void *)(uintptr_t)ptr length:(NSUInteger)len options:MTLResourceStorageModeShared deallocator:nil]; }
static int mtl_populate_ctx(ampk_metal_ctx *ctx, const ampk_model *m, id<MTLLibrary> lib, uint32_t *out_reason) {
    if (!(ctx->queue = [ctx->dev newCommandQueue])) { *out_reason = AMPK_MTL_REJ_PIPELINE; return 0; }
    for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) {
        NSString *name = [NSString stringWithUTF8String:k_pipe_names[p]]; id<MTLFunction> fn = name ? [lib newFunctionWithName:name] : nil; NSError *ns_err = nil;
        ctx->pipes[p] = fn ? [ctx->dev newComputePipelineStateWithFunction:fn error:&ns_err] : nil; [fn release];
        if (!ctx->pipes[p] || [ctx->pipes[p] threadExecutionWidth] != 32u || [ctx->pipes[p] maxTotalThreadsPerThreadgroup] < 128u) { *out_reason = AMPK_MTL_REJ_PIPELINE; return 0; }
    }
    if (!(ctx->slab_buf = mtl_wrap_buf(ctx->dev, m->slab_base, m->lay.r5_off))) { *out_reason = AMPK_MTL_REJ_BUFFER_WRAP; return 0; }
    int64_t tsz = mtl_sec_sz(m, AMPK_SEC_TENSORS);
    for (uint32_t i = 0u; i < ctx->nspans; i++) { uint64_t sp[2] = {0u, 0u}; if (!ampk_mtl_e6_span_slice(m->tensors_sec, tsz, (int64_t)i, sp, 16) || !(ctx->span_bufs[i] = mtl_wrap_buf(ctx->dev, m->weights_base + sp[0], sp[1]))) { *out_reason = AMPK_MTL_REJ_BUFFER_WRAP; return 0; } }
    return 1;
}
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    if (out_obj_created) { *out_obj_created = 0; } if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Metal init arguments");
    ampk_metal_open_lock();
    uint32_t reason = AMPK_MTL_OK; int rc = AMPK_ERR_UNSUPPORTED; const char *pre_msg = NULL; uint64_t fp_before = 0u;
    if (!ampk_metal_qual_entry_valid(qe)) { reason = AMPK_MTL_REJ_BAD_PROFILE; pre_msg = "invalid Metal qualification profile or binding"; }
    else if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason)) { pre_msg = "plan outside Metal eligibility or envelope"; }
    else if (!mtl_has_contract_ctrl()) { reason = AMPK_MTL_REJ_NO_CONTRACT_CTRL; pre_msg = "OS lacks MSL FP contraction control"; }
    else {
        ampk_xxh64_state xs; ampk_xxh64_init(&xs); ampk_xxh64_update(&xs, (const uint8_t *)ampk_metal_msl_source(), ampk_metal_msl_len());
        if (!ampk_metal_test_skip_msl_hash() && (!ampk_metal_msl_len() || ampk_xxh64_final(&xs) != qe->msl_hash || !qe->compile_opts_tag || strcmp(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG) != 0)) { reason = AMPK_MTL_REJ_MSL_HASH; pre_msg = "Metal MSL runtime hash or compile options tag mismatch"; }
    }
    if (!pre_msg && !mtl_measure_fp(&fp_before)) { reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; pre_msg = "Metal init footprint query failed"; }
    if (pre_msg) { ampk_metal_fill_stats(&m->metal_stats, 0u, reason, 0u, 0u, qe); ampk_metal_open_unlock(); return ampk_set_err(e, rc, pre_msg); }
    ampk_metal_ctx *ctx = NULL;
    @autoreleasepool {
        if (out_obj_created) { *out_obj_created = 1; } ampk_metal_test_notify_create();
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice(); id<MTLLibrary> lib = nil;
        uint64_t mb = dev ? (uint64_t)[dev maxBufferLength] : 0u, hm = ampk_metal_test_get_max_buf_hook(); if (hm > 0u && hm < mb) mb = hm;
        if (!dev) reason = AMPK_MTL_REJ_NO_DEVICE;
        else if (!mtl_check_device_binding(dev, qe)) reason = AMPK_MTL_REJ_DEVICE_BIND;
        else if (mb == 0u || ampk_mtl_init_check_bufs(m->tensors_sec, mtl_sec_sz(m, AMPK_SEC_TENSORS), NULL, 0, (int64_t)m->lay.r5_off, (int64_t)mb) != 0) reason = AMPK_MTL_REJ_MAX_BUF_LEN;
        else if ((lib = mtl_compile_library(dev, &reason)) != nil) {
            uint32_t ns = ampk_le32(m->tensors_sec + 4u);
            if (!(ctx = (ampk_metal_ctx *)calloc(1u, sizeof(ampk_metal_ctx) + (size_t)ns * sizeof(id<MTLBuffer>)))) { reason = AMPK_MTL_REJ_BUDGET; rc = AMPK_ERR_MEMORY; }
            else {
                ctx->dev = dev; dev = nil; ctx->nspans = ns; int ok = mtl_populate_ctx(ctx, m, lib, &reason); [lib release]; lib = nil;
                mtl_probe_env pe = {ctx, qe}; if (ok && ampk_fenv_call(mtl_probe_fenv_body, &pe) != AMPK_OK) { reason = AMPK_MTL_REJ_PROBE; ok = 0; } if (ok) rc = AMPK_OK;
            }
        }
        [lib release]; [dev release];
    }
    if (rc == AMPK_OK) {
        uint64_t map_w = (m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u; int fp_ok = 0;
        for (int tries = 0; tries < 2 && !fp_ok; tries++) { uint64_t fp_after = 0u; if (mtl_measure_fp(&fp_after) && !ampk_mtl_e3_fp_over_limit((int64_t)qe->allowance_bytes, (int64_t)map_w, (int64_t)fp_before, (int64_t)fp_after)) fp_ok = 1; }
        if (!fp_ok) { reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; }
    }
    if (rc != AMPK_OK) {
        mtl_ctx_destroy(ctx); ampk_metal_fill_stats(&m->metal_stats, 0u, reason, 1u, 0u, qe); ampk_metal_open_unlock();
        return ampk_set_err(e, rc, (reason == AMPK_MTL_REJ_FOOTPRINT) ? "Metal init footprint exceeded allowance" : (reason == AMPK_MTL_REJ_BUDGET) ? "Metal context allocation failed" : "Metal initialization failed");
    }
    m->metal_ctx = ctx; ampk_metal_fill_stats(&m->metal_stats, 1u, AMPK_MTL_OK, 1u, 0u, qe); ampk_metal_open_unlock(); return AMPK_OK;
}
static void mtl_enc_dispatch(const ampk_metal_ctx *ctx, id<MTLComputeCommandEncoder> enc, uint32_t pipe, uint32_t w_sp, uint32_t aux_sp, const ampk_mtl_op_args *a, uint32_t gx, uint32_t gy, uint32_t tx) {
    [enc setComputePipelineState:ctx->pipes[pipe]]; if (w_sp < ctx->nspans) { [enc setBuffer:ctx->span_bufs[w_sp] offset:0 atIndex:AMPK_MTL_BUF_WSPAN]; } if (aux_sp < ctx->nspans) { [enc setBuffer:ctx->span_bufs[aux_sp] offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN]; }
    [enc setBytes:a length:sizeof(*a) atIndex:AMPK_MTL_BUF_ARGS]; [enc dispatchThreadgroups:MTLSizeMake(gx, gy, 1) threadsPerThreadgroup:MTLSizeMake(tx, 1, 1)];
}
static int mtl_encode_op(const ampk_model *m, const ampk_metal_ctx *ctx, id<MTLComputeCommandEncoder> enc, const uint8_t *views, int64_t vn, int64_t mn, int64_t tn, const uint8_t *o, ampk_mtl_e3_op_desc *dsc, uint32_t n, int run_terminal) {
    if (!ampk_mtl_e5_prep_op_meta(m->pi.meta, AMPK_META_PREFIX_BYTES, o, 64, dsc, (int64_t)sizeof(*dsc))) return AMPK_ERR_BACKEND;
    int64_t rc = ampk_mtl_e3_op_pass1(views, vn, m->memplan_sec, mn, dsc, (int64_t)sizeof(*dsc));
    if (rc == 2) {
        if (!run_terminal) return AMPK_OK;
        uint64_t bio[3] = {m->lay.r2_off, (uint64_t)ampk_le32(o + AMPK_O_VIEWS), 0u};
        if (!m->role_ptr[AMPK_ROLE_LOGITS_OUT] || !ampk_mtl_e3_resolve_buf_view(views, vn, m->memplan_sec, mn, bio, 24)) return AMPK_ERR_BACKEND;
        ampk_mtl_e6_logits_io lio = {.row_off = bio[0], .gpu_off = m->lay.r0_gpu_off, .r4_off = m->lay.r4_off, .log_off = (uint64_t)(m->role_ptr[AMPK_ROLE_LOGITS_OUT] - m->slab_base), .row_str = (uint32_t)bio[1], .n = n, .v1_vid = ampk_le32(o + AMPK_O_VIEWS + 4u), .nspans = ctx->nspans};
        if (!ampk_mtl_e6_prep_logits(views, vn, m->tensors_sec, tn, &lio, (int64_t)sizeof(lio))) return AMPK_ERR_BACKEND;
        mtl_enc_dispatch(ctx, enc, AMPK_MTL_PIPE_QUANT_A8, UINT32_MAX, UINT32_MAX, &lio.pair[0], 1u, 1u, 64u);
        mtl_enc_dispatch(ctx, enc, AMPK_MTL_PIPE_MATMUL_DECODE, lio.w_sp_out, UINT32_MAX, &lio.pair[1], lio.gx_out, 1u, 128u);
        return AMPK_OK;
    }
    if (rc != 1 || !ampk_mtl_e3_op_pass2(views, vn, m->tensors_sec, tn, dsc, (int64_t)sizeof(*dsc)) || (dsc->w_vid != UINT32_MAX && dsc->w_sp >= ctx->nspans) || (dsc->aux_vid != UINT32_MAX && dsc->aux_sp >= ctx->nspans)) return AMPK_ERR_BACKEND;
    mtl_enc_dispatch(ctx, enc, dsc->pipe, dsc->w_sp, dsc->aux_sp, &dsc->a, dsc->gx, dsc->gy, dsc->tx); return AMPK_OK;
}
static int mtl_run_cmd(ampk_model *m, int is_sample, uint32_t pos, uint32_t n, int run_terminal, int32_t *out_tok) {
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx; ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB); int fuse_am = (!is_sample && run_terminal && !m->role_ptr[AMPK_ROLE_LOGIT_MASK] && m->role_ptr[AMPK_ROLE_LOGITS_OUT]);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl)); uint64_t fp0 = 0u, fp1 = 0u; int has_fp0 = mtl_measure_fp(&fp0), has_fp1 = 0, cmd_ok = 0, enc_rc = AMPK_OK;
    @autoreleasepool {
        id<MTLCommandBuffer> cmd = [ctx->queue commandBuffer]; id<MTLComputeCommandEncoder> enc = cmd ? [cmd computeCommandEncoder] : nil;
        if (cmd && enc) {
            for (NSUInteger bi = 0; bi < 3; bi++) [enc setBuffer:ctx->slab_buf offset:0 atIndex:bi];
            if (!is_sample) {
                uint64_t po[3] = {0u, 0u, 0u}; int64_t mn = mtl_sec_sz(m, AMPK_SEC_MEMPLAN), tn = mtl_sec_sz(m, AMPK_SEC_TENSORS);
                if (!ampk_mtl_e6_plan_slice(m->plan_sec, mtl_sec_sz(m, AMPK_SEC_PLAN), (int64_t)m->step_first_op, (int64_t)m->step_op_count, po, 24)) enc_rc = AMPK_ERR_BACKEND;
                else {
                    ampk_mtl_e3_op_desc dsc = {.r2_off = m->lay.r2_off, .r3_off = m->lay.r3_off, .r0_gpu_off = m->lay.r0_gpu_off, .kv_layer_stride = m->lay.kv_layer_stride, .kv_side_stride = m->lay.kv_side_stride, .kv_head_stride = m->lay.kv_head_stride, .kv_row_bytes = (uint32_t)m->lay.kv_row_bytes, .pos = pos, .n_rows = n};
                    for (uint32_t idx = 0u; idx < m->step_op_count && enc_rc == AMPK_OK; idx++) enc_rc = mtl_encode_op(m, ctx, enc, m->plan_sec + po[0], (int64_t)po[1], mn, tn, m->plan_sec + po[2] + 64ull * idx, &dsc, n, run_terminal);
                }
            }
            if (enc_rc == AMPK_OK && (is_sample || fuse_am)) {
                ampk_mtl_op_args aa; int64_t tx = ampk_mtl_e5_encode_argmax_args(&aa, (int64_t)sizeof(aa), (int64_t)m->lay.r0_gpu_off, (int64_t)(m->role_ptr[AMPK_ROLE_LOGITS_OUT] - m->slab_base), (int64_t)vocab, (int64_t)[ctx->pipes[AMPK_MTL_PIPE_ARGMAX] maxTotalThreadsPerThreadgroup]);
                if (tx <= 0) enc_rc = AMPK_ERR_BACKEND; else mtl_enc_dispatch(ctx, enc, AMPK_MTL_PIPE_ARGMAX, UINT32_MAX, UINT32_MAX, &aa, 1u, 1u, (uint32_t)tx);
            }
            [enc endEncoding];
            if (enc_rc == AMPK_OK) { [cmd commit]; [cmd waitUntilCompleted]; cmd_ok = ([cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil); has_fp1 = has_fp0 && mtl_measure_fp(&fp1); }
        }
    }
    if (enc_rc != AMPK_OK) { if (!is_sample) { ctx->cached_argmax_valid = 0u; ctx->cached_argmax_idx = 0u; } return AMPK_ERR_BACKEND; }
    ampk_mtl_e5_post_io pio = {fp0, fp1, m->metal_stats.step_metal_bytes, vocab, 0u, 0u, 0u};
    int64_t fl = (cmd_ok ? 1 : 0) | (has_fp1 ? 2 : 0) | (is_sample ? 4 : 0) | (fuse_am ? 8 : 0);
    int rc = (int)ampk_mtl_e5_post_step(ctrl, (int64_t)sizeof(*ctrl), &pio, (int64_t)sizeof(pio), fl);
    m->metal_stats.step_metal_bytes = pio.step_bytes;
    if (is_sample) { if (rc == AMPK_OK) *out_tok = (int32_t)pio.cached_idx; } else { ctx->cached_argmax_valid = pio.cached_valid; ctx->cached_argmax_idx = pio.cached_idx; }
    return rc;
}
int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    if (!m || !m->metal_ctx) { return AMPK_ERR_BACKEND; } ((ampk_metal_ctx *)m->metal_ctx)->cached_argmax_valid = 0u;
    if (ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_STEP)) { AMPK_MEMSET(m->slab_base + m->lay.r0_gpu_off, 0, sizeof(ampk_mtl_gpu_ctrl)); return AMPK_ERR_BACKEND; } return mtl_run_cmd(m, 0, pos, n, run_terminal, NULL);
}
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    if (!m || !m->metal_ctx || !out_token || ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_SAMPLE)) return AMPK_ERR_BACKEND;
    ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx; if (ctx->cached_argmax_valid && ctx->cached_argmax_idx < ampk_meta32(&m->pi, AMPK_M_VOCAB)) { *out_token = (int32_t)ctx->cached_argmax_idx; return AMPK_OK; } return mtl_run_cmd(m, 1, 0u, 0u, 0, out_token);
}
void ampk_metal_close(ampk_model *m) { if (!m) return; ampk_metal_ctx *ctx = (ampk_metal_ctx *)m->metal_ctx; m->metal_ctx = NULL; m->metal_active = 0u; m->metal_stats.active = 0u; m->metal_stats.profile = AMPK_MTL_PROF_NONE; mtl_ctx_destroy(ctx); }
#endif /* defined(__APPLE__) */
