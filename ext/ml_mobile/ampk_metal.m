/* Apple Metal SDK boundary for AMPK command dispatch and qualification. */
#include "ampk_rt_internal.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdlib.h>
#include <string.h>
/* Compile-time LP64 ABI & constant pins for ampk_metal_meta_s.als, ampk_metal_helpers.als & ampk_metal_s.als. mlm_abi_pins.aln checks the same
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
    S(F0,8u)&&P(F0,input_daz,0u,1u)&&P(F0,tininess_rule,1u,1u)&&P(F0,compare_daz,2u,1u)&&P(F0,daz_sign,3u,1u)&&P(F0,ftz_sign,4u,1u)&&S(Q0,120u)&&P(Q0,allowance_bytes,40u,8u)&&P(Q0,profile,48u,4u)&&P(Q0,highest_apple_gpu_family,52u,4u)&&P(Q0,ftz,64u,8u)&&P(Q0,env,72u,48u)&&S(K0,160u)&&P(K0,a,0u,144u)&&P(K0,pipe,144u,4u)&&P(K0,gx,148u,4u)&&P(K0,tx,152u,4u)&&P(ampk_mtl_gpu_ctrl,status,0u,4u)&&P(ampk_mtl_gpu_ctrl,argmax_idx,4u,4u), "Alien-S Metal LP64 ABI pin");
_Static_assert(C(META_PREFIX_BYTES,512u)&&C(TENSORS_HEADER,16u)&&C(TENSOR_ENTRY,64u)&&C(SPAN_ENTRY,16u)&&C(PLAN_HEADER,16u)&&C(PROGRAM_ENTRY,16u)&&C(VIEW_ENTRY,32u)&&C(OP_ENTRY,64u)&&C(MEMPLAN_HEADER,16u)&&C(BUFFER_ENTRY,32u)&&C(B_OFFSET,8u)&&C(V_OFFSET,8u)&&C(V_STRIDE,16u)&&C(O_F32,56u)&&C(LAYOUT_GGUF,0)&&C(A8_32_BYTES,36u)&&C(A8_256_BYTES,276u)&&C(OPF_QUANT_A8_32,1u)&&C(OPF_QUANT_A8_256,2u)&&M(F_CHECK_FINITE,65536u)&&M(PIPE_EMBED,0)&&M(PIPE_NORM,1)&&M(PIPE_HEAD_RMSNORM,2)&&M(PIPE_QUANT_A8,3)&&M(PIPE_MATMUL_DECODE,4)&&M(PIPE_MATMUL_PREFILL,5)&&M(PIPE_ELEM,6)&&M(PIPE_ROPE,7)&&M(PIPE_KV_WRITE,8)&&M(PIPE_ATTN,9)&&M(PIPE_ARGMAX,10)&&C(DT_F32,0)&&C(DT_F16,1)&&C(ROPE_NORMAL,1)&&C(ROPE_NEOX,2)&&C(FTZ_TINY_BEFORE_ROUNDING,0)&&M(PROF_NONE,0)&&
    C(KIND_TEXT,1)&&C(M_MODEL_KIND,0u)&&C(M_EMBED,44u)&&C(M_HEADS,52u)&&C(M_KV_HEADS,56u)&&C(M_HEAD_DIM,60u)&&C(M_VOCAB,64u)&&C(M_P,72u)&&C(M_KV_FORMAT,76u)&&C(M_ROPE_MODE,80u)&&C(OK,0)&&C(ERR_BACKEND,8)&&C(P_PROGRAMS,0u)&&C(P_OPS,4u)&&C(P_VIEWS,8u)&&C(V_TARGET,0u)&&C(V_ROWS,24u)&&C(VIEW_TENSOR,0x80000000u)&&C(O_OPCODE,0u)&&C(O_FLAGS,2u)&&C(O_VIEWS,8u)&&C(O_INTS,32u)&&C(OPF_BIAS,4u)&&C(OPF_FUSED_ROPE,8u)&&O(EMBED,1)&&O(RMSNORM,2)&&O(LAYERNORM,3)&&O(HEAD_RMSNORM,4)&&O(QUANT_A8,5)&&O(MATMUL,6)&&O(ADD,7)&&O(MUL,8)&&O(SILU,9)&&O(SWIGLU,10)&&O(GELU,11)&&O(POS_EMBED,17)&&O(ROPE,18)&&O(KV_WRITE,19)&&O(ATTN,20)&&O(LOGITS,21)&&C(DT_Q4_0,2)&&C(DT_Q8_0,8)&&C(DT_Q4_K,12)&&C(DT_Q6_K,14)&&(((1u<<AMPK_DT_Q4_0)|(1u<<AMPK_DT_Q8_0)|(1u<<AMPK_DT_Q4_K)|(1u<<AMPK_DT_Q6_K))==20740u)&&
    C(FTZ_TINY_AFTER_ROUNDING_IN_FORMAT,2)&&C(FTZ_SIGN_NA,0)&&C(FTZ_SIGN_SIGNED,1)&&C(FTZ_SIGN_PLUS_ZERO,2)&&M(FAMILY_APPLE1,1001)&&M(PROF_STRICT,1)&&M(PROF_FTZ_V1,2)&&M(MAX_REDUCTION,1048576u)&&M(MAX_HEAD_DIM,256u)&&M(PIPELINE_COUNT,12u)&&C(VALUE_LIMIT,281474976710656ull)&&C(MARGIN_FLOOR,33554432ull)&&M(OK,0)&&R(NOT_TEXT,1)&&R(UNQUALIFIED_DEVICE,3)&&R(UNQUALIFIED_OS,4)&&R(MSL_HASH,5)&&R(NO_ALLOWANCE,6)&&R(UNSUPPORTED_OP,8)&&R(MATRIX_DTYPE,9)&&R(REDUCTION_LEN,10)&&R(ENV_P,11)&&R(ENV_DISPATCHES,12)&&R(ENV_BINDINGS,13)&&R(ENV_GRID,14)&&R(ENV_SCRATCH,15)&&R(ENV_SPANS,16)&&R(ENV_WRAPPED,17)&&R(ENV_PIPELINES,18)&&R(ENV_VOCAB,19)&&R(MAX_BUF_LEN,21)&&R(FOOTPRINT,27)&&R(POLICY,28)&&R(BAD_PROFILE,29), "Alien-S Metal format/enum/reason constant pin");
#undef O
#undef R
#undef M
#undef C
#undef S
#undef P
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);
typedef struct {
    id<MTLDevice> dev; id<MTLCommandQueue> queue; id<MTLComputePipelineState> pipes[AMPK_MTL_PIPELINE_COUNT];
    id<MTLBuffer> slab; ampk_mtl_command cmd; id<MTLBuffer> spans[];
} ampk_metal_ctx;
_Static_assert(sizeof(ampk_mtl_command) == 1168 && offsetof(ampk_mtl_command, nspans) == 368 && offsetof(ampk_mtl_command, packets) == 384 &&
               offsetof(ampk_mtl_command, max_threads) == 1156 && sizeof(ampk_mtl_packet) == 168 && sizeof(ampk_mtl_qual_state) == 448, "Alien-S Metal state ABI");
static int64_t mtl_sec_sz(const ampk_model *m, int s) { int i = m->pi.idx[s]; return ((unsigned)i < AMPK_SLOTS) ? (int64_t)m->pi.sec[i].size : 0; }
static int mtl_measure_fp(uint64_t *out) { return ampk_metal_test_has_footprint_hook() ? ampk_metal_test_measure_footprint(out) : ampk_apple_phys_footprint(out, NULL, NULL); }
static void mtl_ctx_destroy(ampk_metal_ctx *ctx) {
    if (ctx) @autoreleasepool {
        for (uint32_t i = 0u; i < ctx->cmd.nspans; i++) [ctx->spans[i] release];
        for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) [ctx->pipes[p] release];
        [ctx->slab release]; [ctx->queue release]; [ctx->dev release];
    }
    free(ctx);
}
static id<MTLComputeCommandEncoder> mtl_begin(const ampk_metal_ctx *ctx, id<MTLBuffer> slab, id<MTLCommandBuffer> *cmd) {
    id<MTLComputeCommandEncoder> enc = [(*cmd = [ctx->queue commandBuffer]) computeCommandEncoder];
    for (NSUInteger bi = 0; bi < 3; bi++) [enc setBuffer:slab offset:0 atIndex:bi];
    return enc;
}
static void mtl_encode(const ampk_metal_ctx *ctx, id<MTLComputeCommandEncoder> enc, const id<MTLBuffer> *bufs, const ampk_mtl_packet *p) {
    [enc setComputePipelineState:ctx->pipes[p->pipe]];
    if (p->weights != UINT32_MAX) [enc setBuffer:bufs[p->weights] offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
    if (p->aux != UINT32_MAX) [enc setBuffer:bufs[p->aux] offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
    [enc setBytes:&p->args length:sizeof(p->args) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(p->gx, p->gy, 1) threadsPerThreadgroup:MTLSizeMake(p->tx, 1, 1)];
}
static int mtl_finish(id<MTLCommandBuffer> cmd, id<MTLComputeCommandEncoder> enc) {
    if (!enc) return 0;
    [enc endEncoding]; [cmd commit]; [cmd waitUntilCompleted];
    return [cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil;
}
static int mtl_qualify(const ampk_metal_ctx *ctx, const ampk_metal_qual_entry *qe) {
    static const uint32_t k_lens[3] = {32768u, 2048u, 256u};
    id<MTLBuffer> bufs[3]; void *ptrs[3]; float x[256] = {0}, row[32] = {0}; ampk_mtl_qual_state st; ampk_fenv_saved env; int ok = 1; int64_t step = 0;
    for (int i = 0; i < 3; i++) if (!(bufs[i] = [ctx->dev newBufferWithLength:k_lens[i] options:MTLResourceStorageModeShared])) ok = 0; else ptrs[i] = [bufs[i] contents];
    ampk_fenv_enter(&env);
    while (ok && (step = ampk_mtl_qual_next(qe, sizeof(*qe), ptrs[0], k_lens[0], ptrs[1], k_lens[1],
                                            ptrs[2], k_lens[2], x, 256, row, 32, &st, sizeof(st), step)) > 0 && step < AMPK_MTL_QUALIFIED) @autoreleasepool {
        id<MTLCommandBuffer> cmd; id<MTLComputeCommandEncoder> enc = mtl_begin(ctx, bufs[0], &cmd);
        mtl_encode(ctx, enc, bufs + 1, &st.packet); ok = mtl_finish(cmd, enc);
    }
    ampk_fenv_leave(&env);
    for (int i = 0; i < 3; i++) [bufs[i] release];
    return ok && step == AMPK_MTL_QUALIFIED;
}
static int mtl_device_matches(id<MTLDevice> dev, const ampk_metal_qual_entry *qe) {
    uint32_t fam = AMPK_MTL_FAMILY_APPLE8; const char *name = NULL;
    if (!ampk_metal_test_get_live_device_mock(&fam, &name)) {
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000 || __IPHONE_OS_VERSION_MAX_ALLOWED >= 170000
        if (@available(macOS 14.0, iOS 17.0, *)) fam = MTLGPUFamilyApple9;
#endif
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000 || __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000
        if (@available(macOS 26.0, iOS 26.0, *)) fam = MTLGPUFamilyApple10;
#endif
        while (fam >= AMPK_MTL_FAMILY_APPLE1 && ![dev supportsFamily:(MTLGPUFamily)fam]) fam--;
        name = [[dev name] UTF8String];
    }
    return fam == qe->highest_apple_gpu_family && name && strcmp(name, qe->mtl_device_name) == 0;
}
/* Report whether this OS can turn off MSL contraction. The answer must not allocate, because init asks before the footprint baseline. */
static int mtl_has_contract_ctrl(void) {
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 150000 || __IPHONE_OS_VERSION_MAX_ALLOWED >= 180000
    if (@available(macOS 15.0, iOS 18.0, *)) return 1;
#endif
    return 0;
}
static MTLCompileOptions *mtl_strict_options(void) {
    MTLCompileOptions *opts = nil;
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 150000 || __IPHONE_OS_VERSION_MAX_ALLOWED >= 180000
    if (@available(macOS 15.0, iOS 18.0, *)) { opts = [[MTLCompileOptions alloc] init]; opts.mathMode = MTLMathModeSafe; opts.mathFloatingPointFunctions = MTLMathFloatingPointFunctionsPrecise; }
#endif
    return opts;
}
static id<MTLBuffer> mtl_wrap_buf(id<MTLDevice> dev, const void *ptr, uint64_t len) { return [dev newBufferWithBytesNoCopy:(void *)(uintptr_t)ptr length:(NSUInteger)len options:MTLResourceStorageModeShared deallocator:nil]; }
static uint32_t mtl_populate_ctx(ampk_metal_ctx *ctx, const ampk_model *m, id<MTLLibrary> lib) {
    if (!(ctx->queue = [ctx->dev newCommandQueue])) return AMPK_MTL_REJ_PIPELINE;
    for (uint32_t p = 0u; p < AMPK_MTL_PIPELINE_COUNT; p++) {
        char name[32]; id<MTLFunction> fn = ampk_mtl_pipe_name(name, sizeof(name), p) ? [lib newFunctionWithName:[NSString stringWithUTF8String:name]] : nil;
        ctx->pipes[p] = fn ? [ctx->dev newComputePipelineStateWithFunction:fn error:NULL] : nil; [fn release];
        if ([ctx->pipes[p] threadExecutionWidth] != 32u || [ctx->pipes[p] maxTotalThreadsPerThreadgroup] < 128u) return AMPK_MTL_REJ_PIPELINE;
    }
    ctx->cmd.max_threads = (uint32_t)[ctx->pipes[AMPK_MTL_PIPE_ARGMAX] maxTotalThreadsPerThreadgroup];
    if (!(ctx->slab = mtl_wrap_buf(ctx->dev, m->slab_base, m->lay.r5_off))) return AMPK_MTL_REJ_BUFFER_WRAP;
    for (uint32_t i = 0u; i < ctx->cmd.nspans; i++) {
        uint64_t sp[2] = {0u, 0u};
        if (!ampk_mtl_e6_span_slice(m->tensors_sec, mtl_sec_sz(m, AMPK_SEC_TENSORS), i, sp, sizeof(sp)) ||
            !(ctx->spans[i] = mtl_wrap_buf(ctx->dev, m->weights_base + sp[0], sp[1]))) return AMPK_MTL_REJ_BUFFER_WRAP;
    }
    return AMPK_MTL_OK;
}
static uint32_t mtl_create_ctx(const ampk_model *m, const ampk_metal_qual_entry *qe, uint8_t *shader, int64_t len, ampk_metal_ctx **out) {
    id<MTLDevice> dev = MTLCreateSystemDefaultDevice(); id<MTLLibrary> lib = nil; MTLCompileOptions *opts = nil; ampk_metal_ctx *ctx; uint32_t reason, ns = ampk_le32(m->tensors_sec + 4u);
    NSString *src = [[NSString alloc] initWithBytes:shader length:(NSUInteger)len encoding:NSUTF8StringEncoding];
    uint64_t mb = [dev maxBufferLength], hook = ampk_metal_test_get_max_buf_hook(); if (hook > 0u && hook < mb) mb = hook;
    if (!dev) reason = AMPK_MTL_REJ_NO_DEVICE;
    else if (!mtl_device_matches(dev, qe)) reason = AMPK_MTL_REJ_DEVICE_BIND;
    else if (mb == 0u || ampk_mtl_init_check_bufs(m->tensors_sec, mtl_sec_sz(m, AMPK_SEC_TENSORS), NULL, 0, (int64_t)m->lay.r5_off, (int64_t)mb) != 0) reason = AMPK_MTL_REJ_MAX_BUF_LEN;
    else if (!src || !(opts = mtl_strict_options()) || !(lib = [dev newLibraryWithSource:src options:opts error:NULL])) reason = AMPK_MTL_REJ_COMPILE;
    else if (!(*out = ctx = calloc(1u, sizeof(*ctx) + (size_t)ns * sizeof(id<MTLBuffer>)))) reason = AMPK_MTL_REJ_BUDGET;
    else {
        ctx->dev = [dev retain]; ctx->cmd.nspans = ns; reason = mtl_populate_ctx(ctx, m, lib);
        if (reason == AMPK_MTL_OK && !mtl_qualify(ctx, qe)) reason = AMPK_MTL_REJ_PROBE;
    }
    [opts release]; [src release]; [lib release]; [dev release]; return reason;
}
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    static const char *const k_msgs[] = {"Metal initialization failed", "Metal init footprint query failed", "Metal init footprint exceeded allowance",
        "Metal context allocation failed", "invalid Metal qualification profile or binding", "OS lacks MSL FP contraction control",
        "Metal MSL runtime hash or compile options tag mismatch", "plan outside Metal eligibility or envelope"};
    if (out_obj_created) { *out_obj_created = 0; } if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Metal init arguments");
    uint8_t shader[AMPK_METAL_MSL_LEN]; int64_t len = ampk_metal_msl_copy(shader, sizeof(shader)); ampk_xxh64_state xs; ampk_xxh64_init(&xs); ampk_xxh64_update(&xs, shader, (size_t)len);
    uint64_t fp0 = 0u, fp1 = 0u; uint32_t reason = AMPK_MTL_OK, created = 0u; ampk_metal_ctx *ctx = NULL;
    ampk_metal_open_lock();
    if (!ampk_metal_qual_entry_valid(qe)) reason = AMPK_MTL_REJ_BAD_PROFILE;
    else if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason)) {}
    else if (!mtl_has_contract_ctrl()) reason = AMPK_MTL_REJ_NO_CONTRACT_CTRL;
    else if (!ampk_metal_test_skip_msl_hash() && (ampk_xxh64_final(&xs) != qe->msl_hash || strcmp(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG) != 0)) reason = AMPK_MTL_REJ_MSL_HASH;
    else if (!mtl_measure_fp(&fp0)) reason = AMPK_MTL_REJ_FOOTPRINT;
    else {
        created = 1u; if (out_obj_created) *out_obj_created = 1; ampk_metal_test_notify_create();
        @autoreleasepool { reason = mtl_create_ctx(m, qe, shader, len, &ctx); }
        int64_t map_w = (m->weights_mode == AMPK_WEIGHTS_MAP) ? (int64_t)m->weights_size : 0; int ok = reason != AMPK_MTL_OK;
        for (int tries = 0; tries < 2 && !ok; tries++) ok = mtl_measure_fp(&fp1) && !ampk_mtl_e3_fp_over_limit((int64_t)qe->allowance_bytes, map_w, (int64_t)fp0, (int64_t)fp1);
        if (!ok) reason = AMPK_MTL_REJ_FOOTPRINT;
    }
    if (reason == AMPK_MTL_OK) m->metal_ctx = ctx; else mtl_ctx_destroy(ctx);
    ampk_metal_fill_stats(&m->metal_stats, reason == AMPK_MTL_OK, reason, created, 0u, qe); ampk_metal_open_unlock();
    int64_t st = ampk_mtl_init_status(reason, created); return st ? ampk_set_err(e, (int)(st & 255), k_msgs[st >> 8]) : AMPK_OK;
}
static int mtl_run_cmd(ampk_model *m, uint32_t pos, uint32_t n, int64_t flags, int32_t *out_tok) {
    ampk_metal_ctx *ctx = m ? m->metal_ctx : NULL; if (!ctx) return AMPK_ERR_BACKEND;
    ampk_mtl_command *c = &ctx->cmd; const uint8_t *logits = m->role_ptr[AMPK_ROLE_LOGITS_OUT]; uint64_t fp0 = 0u, fp1 = 0u;
    int64_t pn = mtl_sec_sz(m, AMPK_SEC_PLAN), mn = mtl_sec_sz(m, AMPK_SEC_MEMPLAN), tn = mtl_sec_sz(m, AMPK_SEC_TENSORS), next = 0, done = 0;
    if (ampk_metal_test_consume_cmd_err(out_tok ? AMPK_MTL_CMD_ERR_SAMPLE : AMPK_MTL_CMD_ERR_STEP)) flags |= AMPK_MTL_CMD_FAULT;
    if (m->role_ptr[AMPK_ROLE_LOGIT_MASK]) flags |= AMPK_MTL_CMD_MASKED;
    int64_t begun = ampk_mtl_command_begin(m->plan_sec, pn, &m->lay, sizeof(m->lay), m->slab_base, (int64_t)m->slab_size, c, sizeof(*c), m->step_first_op,
                                           m->step_op_count, pos, n, logits ? logits - m->slab_base : -1, ampk_meta32(&m->pi, AMPK_M_VOCAB), flags);
    if (begun == AMPK_MTL_CMD_READY) @autoreleasepool {
        int has_fp = mtl_measure_fp(&fp0); id<MTLCommandBuffer> cmd; id<MTLComputeCommandEncoder> enc = mtl_begin(ctx, ctx->slab, &cmd);
        while (enc && (next = ampk_mtl_command_next(m->plan_sec, pn, m->memplan_sec, mn, m->tensors_sec, tn, m->pi.meta, AMPK_META_PREFIX_BYTES, c, sizeof(*c))) > 0)
            mtl_encode(ctx, enc, ctx->spans, &c->packets[next - 1]);
        if (next < 0) [enc endEncoding];
        else if (enc) { done = mtl_finish(cmd, enc); if (has_fp && mtl_measure_fp(&fp1)) done |= 2; }
    }
    return (int)ampk_mtl_command_end(m->slab_base, (int64_t)m->slab_size, c, sizeof(*c), &m->metal_stats.step_metal_bytes, out_tok, (int64_t)fp0, (int64_t)fp1, done);
}
int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) { return mtl_run_cmd(m, pos, n, run_terminal ? AMPK_MTL_CMD_TERMINAL : 0, NULL); }
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) { return out_token ? mtl_run_cmd(m, 0u, 0u, AMPK_MTL_CMD_SAMPLE, out_token) : AMPK_ERR_BACKEND; }
void ampk_metal_close(ampk_model *m) {
    if (!m) return;
    mtl_ctx_destroy(m->metal_ctx); m->metal_ctx = NULL; m->metal_active = m->metal_stats.active = 0u; m->metal_stats.profile = AMPK_MTL_PROF_NONE;
}
