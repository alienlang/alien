/* AMPK Metal metadata, Section 8.4 qualification table, Step 4/9 eligibility & envelope validator,
 * test hooks, and portable non-Apple Step 9/10 hook layer. Cold (-Os); freestanding C11-clean
 * (empty TU on WebAssembly; pure scalar-int leaves live in metal_{meta,e3}_native.o). */
#if defined(__wasm__)
typedef int ampk_metal_meta_wasm_unused;
#else
#include "ampk_rt_internal.h"
#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING)
#if defined(__has_include)
#if __has_include(<pthread.h>)
#define AMPK_MTL_HOSTED 1
#endif
#else
#define AMPK_MTL_HOSTED 1
#endif
#if defined(AMPK_MTL_HOSTED)
#include <pthread.h>
#endif
#endif
#if defined(__APPLE__)
#if defined(__has_include)
#if __has_include(<TargetConditionals.h>)
#include <TargetConditionals.h>
#endif
#endif
int sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
#endif
#if defined(__GNUC__) || defined(__clang__)
#define MTL_NOINLINE static __attribute__((noinline))
#else
#define MTL_NOINLINE static
#endif
#if defined(AMPK_MTL_HOSTED)
static pthread_mutex_t g_mtl_open_mu = PTHREAD_MUTEX_INITIALIZER, g_mtl_hook_mu = PTHREAD_MUTEX_INITIALIZER;
MTL_NOINLINE void mtl_hlock(void) { pthread_mutex_lock(&g_mtl_hook_mu); }
MTL_NOINLINE void mtl_hunlock(void) { pthread_mutex_unlock(&g_mtl_hook_mu); }
#define MTL_LOCKED(body) do { mtl_hlock(); body; mtl_hunlock(); } while (0)
#else
#define MTL_LOCKED(body) do { body; } while (0)
#endif
typedef struct { uint64_t allowance, map_w, opt_margin; } mtl_budget_params;
typedef struct { int64_t first_idx, best_idx; uint32_t best_prof, match_cnt, seen_bits, pad; } mtl_lookup_st;
typedef struct { uint64_t allowance, map_w; } mtl_lim_io;
enum { MTL_LK_DEV = 1, MTL_LK_OS = 2, MTL_LK_MSL = 4, MTL_LK_VALID = 8, MTL_LK_PAIR_COMPAT = 16, MTL_LK_ALLOW_NZ = 32, MTL_LK_STRICT_ONLY = 64, MTL_LK_FINALIZE = 128 };
/* Compile-time LP64 ABI & constant pins for metal_native.aln & ml_mobile_metal_native.aln. */
#define P(T,f,o,s) (offsetof(T,f)==(o)&&sizeof(((const T*)0)->f)==(s))
#define S(T,n) (sizeof(T)==(n))
#define C(a,b) (AMPK_##a==(b))
#define M(a,b) (AMPK_MTL_##a==(b))
#define R(a,b) (AMPK_MTL_REJ_##a==(b))
#define O(a,b) (AMPK_OP_##a==(b))
#define Q(a,b) (MTL_LK_##a==(b))
typedef ampk_budget_info B0; typedef ampk_mtl_op_args A0; typedef ampk_mtl_e3_op_desc D0;
typedef ampk_mtl_e6_logits_io L6; typedef ampk_metal_envelope E0; typedef ampk_metal_plan_demand M0;
typedef ampk_metal_open_stats S0;
typedef ampk_mtl_e3_logits_in L0; typedef ampk_mtl_e5_post_io P5; typedef ampk_metal_ftz_params F0; typedef ampk_metal_qual_entry Q0; typedef ampk_mtl_e4_probe_pkt K0; typedef mtl_budget_params BP; typedef mtl_lookup_st LK; typedef mtl_lim_io LM;
_Static_assert(S(void*,8u)&&C(OP_COUNT_MAX,65536u)&&S(B0,88u)&&P(B0,total_bytes,0u,8u)&&P(B0,owned_bytes,8u,8u)&&
    P(B0,measured_bytes,16u,8u)&&P(B0,cgroup_bytes,24u,8u)&&P(B0,margin_bytes,32u,8u)&&P(B0,slab_bytes,40u,8u)&&
    P(B0,worker_stack_bytes,48u,8u)&&P(B0,mapped_weights_bytes,56u,8u)&&P(B0,eff_ctx,64u,4u)&&
    P(B0,eff_threads,68u,4u)&&P(B0,wasm_initial_extent,72u,8u)&&P(B0,wasm_retained_bytes,80u,8u)&&
    S(A0,144u)&&P(A0,status_off,0u,8u)&&P(A0,in0_off,8u,8u)&&P(A0,in1_off,16u,8u)&&P(A0,out_off,24u,8u)&&P(A0,wq_off,32u,8u)&&P(A0,ws_off,40u,8u)&&P(A0,aux_off,48u,8u)&&P(A0,kv_base_off,56u,8u)&&P(A0,kv_side_stride,64u,8u)&&P(A0,kv_head_stride,72u,8u)&&P(A0,in0_stride,80u,4u)&&P(A0,in1_stride,84u,4u)&&P(A0,out_stride,88u,4u)&&P(A0,op,92u,4u)&&P(A0,flags,96u,4u)&&P(A0,n_rows,100u,4u)&&P(A0,pos,104u,4u)&&P(A0,dim0,108u,4u)&&P(A0,dim1,112u,4u)&&P(A0,dim2,116u,4u)&&P(A0,dt,120u,4u)&&P(A0,layout,124u,4u)&&P(A0,kv_row_bytes,128u,4u)&&P(A0,f0,132u,4u)&&
    S(D0,328u)&&P(D0,a,0u,144u)&&P(D0,r2_off,144u,8u)&&P(D0,r3_off,152u,8u)&&P(D0,r0_gpu_off,160u,8u)&&P(D0,kv_layer_stride,168u,8u)&&P(D0,kv_side_stride,176u,8u)&&P(D0,kv_head_stride,184u,8u)&&P(D0,kv_row_bytes,192u,4u)&&P(D0,emb,196u,4u)&&P(D0,heads,200u,4u)&&P(D0,kvh,204u,4u)&&P(D0,hd,208u,4u)&&P(D0,rope_mode,212u,4u)&&P(D0,kv_fmt,216u,4u)&&P(D0,pos,220u,4u)&&P(D0,n_rows,224u,4u)&&P(D0,pad_m,228u,4u)&&P(D0,pipe,232u,4u)&&P(D0,gx,236u,4u)&&P(D0,gy,240u,4u)&&P(D0,tx,244u,4u)&&P(D0,w_sp,248u,4u)&&P(D0,aux_sp,252u,4u)&&P(D0,w_vid,256u,4u)&&P(D0,aux_vid,260u,4u)&&P(D0,op64,264u,64u)&&
    S(L6,352u)&&P(L6,pair,0u,288u)&&P(L6,row_off,288u,8u)&&P(L6,gpu_off,296u,8u)&&P(L6,r4_off,304u,8u)&&P(L6,log_off,312u,8u)&&P(L6,row_str,320u,4u)&&P(L6,n,324u,4u)&&P(L6,v1_vid,328u,4u)&&P(L6,nspans,332u,4u)&&P(L6,w_sp_out,336u,4u)&&P(L6,gx_out,340u,4u)&&P(L6,pad0,344u,8u)&&S(E0,48u)&&P(E0,max_P,0u,4u)&&P(E0,max_dispatches,4u,4u)&&P(E0,max_bindings_per_cmd,8u,4u)&&P(E0,max_grid_x,12u,4u)&&P(E0,max_scratch_bytes,16u,8u)&&P(E0,max_spans,24u,4u)&&P(E0,max_wrapped_bytes,32u,8u)&&P(E0,max_pipelines,40u,4u)&&P(E0,max_vocab,44u,4u)&&
    S(M0,48u)&&P(M0,P,0u,4u)&&P(M0,dispatches,4u,4u)&&P(M0,bindings_per_cmd,8u,4u)&&P(M0,max_grid_x,12u,4u)&&P(M0,scratch_bytes,16u,8u)&&P(M0,spans,24u,4u)&&P(M0,wrapped_bytes,32u,8u)&&P(M0,pipelines,40u,4u)&&P(M0,vocab,44u,4u)&&S(S0,104u)&&P(S0,active,0u,4u)&&P(S0,profile,4u,4u)&&P(S0,fallback_reason,8u,4u)&&P(S0,object_created,12u,4u)&&P(S0,residual_bytes,16u,8u)&&P(S0,gpu_family,32u,32u)&&P(S0,os_build,64u,32u)&&P(S0,allowance_bytes,96u,8u)&&
    S(L0,72u)&&P(L0,row_off,0u,8u)&&P(L0,gpu_off,8u,8u)&&P(L0,r4_off,16u,8u)&&P(L0,log_off,24u,8u)&&P(L0,row_str,32u,4u)&&P(L0,n,36u,4u)&&P(L0,dt,40u,4u)&&P(L0,d0,44u,4u)&&P(L0,d1,48u,4u)&&P(L0,lay,52u,4u)&&P(L0,wq,56u,8u)&&P(L0,ws,64u,8u)&&S(P5,40u)&&P(P5,fp0,0u,8u)&&P(P5,fp1,8u,8u)&&P(P5,step_bytes,16u,8u)&&P(P5,vocab,24u,4u)&&P(P5,cached_valid,28u,4u)&&P(P5,cached_idx,32u,4u)&&P(P5,pad,36u,4u)&&
    S(BP,24u)&&P(BP,allowance,0u,8u)&&P(BP,map_w,8u,8u)&&P(BP,opt_margin,16u,8u)&&S(F0,8u)&&P(F0,input_daz,0u,1u)&&P(F0,tininess_rule,1u,1u)&&P(F0,compare_daz,2u,1u)&&P(F0,daz_sign,3u,1u)&&P(F0,ftz_sign,4u,1u)&&S(Q0,120u)&&P(Q0,allowance_bytes,40u,8u)&&P(Q0,profile,48u,4u)&&P(Q0,highest_apple_gpu_family,52u,4u)&&P(Q0,ftz,64u,8u)&&P(Q0,env,72u,48u)&&S(LK,32u)&&P(LK,first_idx,0u,8u)&&P(LK,best_idx,8u,8u)&&P(LK,best_prof,16u,4u)&&P(LK,match_cnt,20u,4u)&&P(LK,seen_bits,24u,4u)&&S(LM,16u)&&P(LM,allowance,0u,8u)&&P(LM,map_w,8u,8u)&&S(K0,160u)&&P(K0,a,0u,144u)&&P(K0,pipe,144u,4u)&&P(K0,gx,148u,4u)&&P(K0,tx,152u,4u)&&P(ampk_mtl_gpu_ctrl,status,0u,4u)&&P(ampk_mtl_gpu_ctrl,argmax_idx,4u,4u), "metal_native & ml_mobile_metal_native LP64 ABI pin");
_Static_assert(C(META_PREFIX_BYTES,512u)&&C(TENSORS_HEADER,16u)&&C(TENSOR_ENTRY,64u)&&C(SPAN_ENTRY,16u)&&C(PLAN_HEADER,16u)&&C(PROGRAM_ENTRY,16u)&&C(VIEW_ENTRY,32u)&&C(OP_ENTRY,64u)&&C(MEMPLAN_HEADER,16u)&&C(BUFFER_ENTRY,32u)&&C(B_OFFSET,8u)&&C(V_OFFSET,8u)&&C(V_STRIDE,16u)&&C(O_F32,56u)&&C(LAYOUT_GGUF,0)&&C(A8_32_BYTES,36u)&&C(A8_256_BYTES,276u)&&C(OPF_QUANT_A8_32,1u)&&C(OPF_QUANT_A8_256,2u)&&M(F_CHECK_FINITE,65536u)&&M(PIPE_EMBED,0)&&M(PIPE_NORM,1)&&M(PIPE_HEAD_RMSNORM,2)&&M(PIPE_QUANT_A8,3)&&M(PIPE_MATMUL_DECODE,4)&&M(PIPE_MATMUL_PREFILL,5)&&M(PIPE_ELEM,6)&&M(PIPE_ROPE,7)&&M(PIPE_KV_WRITE,8)&&M(PIPE_ATTN,9)&&M(PIPE_ARGMAX,10)&&C(DT_F32,0)&&C(DT_F16,1)&&C(ROPE_NORMAL,1)&&C(ROPE_NEOX,2)&&C(FTZ_TINY_BEFORE_ROUNDING,0)&&M(PROF_NONE,0)&&
    C(KIND_TEXT,1)&&C(M_MODEL_KIND,0u)&&C(M_EMBED,44u)&&C(M_HEADS,52u)&&C(M_KV_HEADS,56u)&&C(M_HEAD_DIM,60u)&&C(M_VOCAB,64u)&&C(M_P,72u)&&C(M_KV_FORMAT,76u)&&C(M_ROPE_MODE,80u)&&C(OK,0)&&C(ERR_BACKEND,8)&&C(P_PROGRAMS,0u)&&C(P_OPS,4u)&&C(P_VIEWS,8u)&&C(V_TARGET,0u)&&C(V_ROWS,24u)&&C(VIEW_TENSOR,0x80000000u)&&C(O_OPCODE,0u)&&C(O_FLAGS,2u)&&C(O_VIEWS,8u)&&C(O_INTS,32u)&&C(OPF_BIAS,4u)&&C(OPF_FUSED_ROPE,8u)&&O(EMBED,1)&&O(RMSNORM,2)&&O(LAYERNORM,3)&&O(HEAD_RMSNORM,4)&&O(QUANT_A8,5)&&O(MATMUL,6)&&O(ADD,7)&&O(MUL,8)&&O(SILU,9)&&O(SWIGLU,10)&&O(GELU,11)&&O(POS_EMBED,17)&&O(ROPE,18)&&O(KV_WRITE,19)&&O(ATTN,20)&&O(LOGITS,21)&&C(DT_Q4_0,2)&&C(DT_Q8_0,8)&&C(DT_Q4_K,12)&&C(DT_Q6_K,14)&&(((1u<<AMPK_DT_Q4_0)|(1u<<AMPK_DT_Q8_0)|(1u<<AMPK_DT_Q4_K)|(1u<<AMPK_DT_Q6_K))==20740u)&&
    C(FTZ_TINY_AFTER_ROUNDING_IN_FORMAT,2)&&C(FTZ_SIGN_NA,0)&&C(FTZ_SIGN_SIGNED,1)&&C(FTZ_SIGN_PLUS_ZERO,2)&&M(FAMILY_APPLE1,1001)&&M(PROF_STRICT,1)&&M(PROF_FTZ_V1,2)&&M(MAX_REDUCTION,1048576u)&&M(MAX_HEAD_DIM,256u)&&M(PIPELINE_COUNT,12u)&&C(VALUE_LIMIT,281474976710656ull)&&C(MARGIN_FLOOR,33554432ull)&&Q(DEV,1)&&Q(OS,2)&&Q(MSL,4)&&Q(VALID,8)&&Q(PAIR_COMPAT,16)&&Q(ALLOW_NZ,32)&&Q(STRICT_ONLY,64)&&Q(FINALIZE,128)&&M(OK,0)&&R(NOT_TEXT,1)&&R(UNQUALIFIED_DEVICE,3)&&R(UNQUALIFIED_OS,4)&&R(MSL_HASH,5)&&R(NO_ALLOWANCE,6)&&R(UNSUPPORTED_OP,8)&&R(MATRIX_DTYPE,9)&&R(REDUCTION_LEN,10)&&R(ENV_P,11)&&R(ENV_DISPATCHES,12)&&R(ENV_BINDINGS,13)&&R(ENV_GRID,14)&&R(ENV_SCRATCH,15)&&R(ENV_SPANS,16)&&R(ENV_WRAPPED,17)&&R(ENV_PIPELINES,18)&&R(ENV_VOCAB,19)&&R(MAX_BUF_LEN,21)&&R(FOOTPRINT,27)&&R(POLICY,28)&&R(BAD_PROFILE,29), "metal_native.aln format/enum/reason constant pin");
#undef Q
#undef O
#undef R
#undef M
#undef C
#undef S
#undef P
#define M_FN AMPK_INTERNAL int64_t
#define M_C const void *, int64_t
#define M_M void *, int64_t
M_FN ampk_mtl_str_op(M_C, M_C, int64_t); M_FN ampk_mtl_str_copy(M_M, M_C);
M_FN ampk_mtl_entry_valid(M_C, M_C, int64_t); M_FN ampk_mtl_lookup_op(M_M, int64_t, int64_t, int64_t);
M_FN ampk_mtl_prefix_budget(M_C, M_M, M_C);
M_FN ampk_mtl_plan_gate(M_C, M_C, M_C, M_C, M_M, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
#undef M_M
#undef M_C
#undef M_FN

static const ampk_metal_qual_entry g_builtin_qual_table[1] = {{0}};
static ampk_metal_test_env g_test_env; static uint64_t g_test_max_buf = 0u; static uint32_t g_test_cmd_err_mask = 0u; static int g_test_cmd_err_oneshot = 0;
static ampk_metal_create_cb_fn g_test_create_cb = NULL; static ampk_metal_footprint_hook_fn g_test_fp_hook = NULL; static void *g_test_create_ctx = NULL, *g_test_fp_ctx = NULL;

MTL_NOINLINE int mtl_sop(const char *a, const char *b, int mode) { return (int)ampk_mtl_str_op(a, a ? 2147483647 : 0, b, b ? 2147483647 : 0, mode); }
MTL_NOINLINE void mtl_str_copy(char *d, size_t cap, const char *s) { (void)ampk_mtl_str_copy(d, d ? (int64_t)cap : 0, s, s ? 2147483647 : 0); }
int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e) {
    if (!e) return 0;
    int64_t m = ((e->os_build && e->os_build[0]) ? 1 : 0) | ((e->compile_opts_tag && e->compile_opts_tag[0]) ? 2 : 0) | ((e->mtl_device_name && e->mtl_device_name[0]) ? 4 : 0);
    return (int)ampk_mtl_entry_valid(e->device_model_prefix, e->device_model_prefix ? 2147483647 : 0, e, (int64_t)sizeof(*e), m);
}
static int mtl_pair_compatible(const ampk_metal_qual_entry *a, const ampk_metal_qual_entry *b) {
    return a->highest_apple_gpu_family == b->highest_apple_gpu_family && a->profile != b->profile && mtl_sop(a->device_model_prefix, b->device_model_prefix, 0) && mtl_sop(a->mtl_device_name, b->mtl_device_name, 0);
}
#if defined(__APPLE__)
static void mtl_probe_host_ids(char *m_out, size_t mcap, char *o_out, size_t ocap) {
    size_t ml = mcap - 1u, ol = ocap - 1u;
#if (defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE) || defined(__ENVIRONMENT_IPHONE_OS_VERSION_MIN_REQUIRED__)
    const char *mk = "hw.machine";
#else
    const char *mk = "hw.model";
#endif
    m_out[(sysctlbyname(mk, m_out, &ml, NULL, 0u) == 0 && ml < mcap) ? ml : 0u] = '\0';
    o_out[(sysctlbyname("kern.osversion", o_out, &ol, NULL, 0u) == 0 && ol < ocap) ? ol : 0u] = '\0';
}
#endif
const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *out_count) { if (out_count) *out_count = 0u; return g_builtin_qual_table; }
#if defined(AMPK_MTL_HOSTED)
void ampk_metal_open_lock(void) { pthread_mutex_lock(&g_mtl_open_mu); } void ampk_metal_open_unlock(void) { pthread_mutex_unlock(&g_mtl_open_mu); }
#else
void ampk_metal_open_lock(void) {} void ampk_metal_open_unlock(void) {}
#endif
#define MTL_SET1(fn, T, g) void fn(T v) { MTL_LOCKED(g = v); }
#define MTL_SET2(fn, T1, g1, T2, g2) void fn(T1 a, T2 b) { MTL_LOCKED(g1 = a; g2 = b); }
#define MTL_GET(fn, R, expr) R fn(void) { R r; MTL_LOCKED(r = (expr)); return r; }
void ampk_metal_test_set_env_hook(const ampk_metal_test_env *e) { MTL_LOCKED(if (e && e->active) g_test_env = *e; else AMPK_MEMSET(&g_test_env, 0, sizeof(g_test_env))); }
MTL_SET1(ampk_metal_test_set_max_buf_hook, uint64_t, g_test_max_buf) MTL_SET2(ampk_metal_test_set_cmd_err_hook, uint32_t, g_test_cmd_err_mask, int, g_test_cmd_err_oneshot)
MTL_SET2(ampk_metal_test_set_create_cb, ampk_metal_create_cb_fn, g_test_create_cb, void *, g_test_create_ctx) MTL_SET2(ampk_metal_test_set_footprint_hook, ampk_metal_footprint_hook_fn, g_test_fp_hook, void *, g_test_fp_ctx)
MTL_GET(ampk_metal_test_get_max_buf_hook, uint64_t, g_test_max_buf) MTL_GET(ampk_metal_test_has_footprint_hook, int, g_test_fp_hook != NULL)
MTL_GET(ampk_metal_test_skip_msl_hash, int, g_test_env.active ? g_test_env.skip_msl_hash_check : 0)
int ampk_metal_test_consume_cmd_err(uint32_t target) { int hit; MTL_LOCKED(hit = (g_test_cmd_err_mask & target) != 0u; if (hit && g_test_cmd_err_oneshot) g_test_cmd_err_mask &= ~target); return hit; }
void ampk_metal_test_notify_create(void) { ampk_metal_create_cb_fn cb; void *ctx; MTL_LOCKED(cb = g_test_create_cb; ctx = g_test_create_ctx); if (cb) cb(ctx); }
int ampk_metal_test_measure_footprint(uint64_t *out_bytes) { ampk_metal_footprint_hook_fn fn; void *ctx; MTL_LOCKED(fn = g_test_fp_hook; ctx = g_test_fp_ctx); return (fn && out_bytes) ? fn(ctx, out_bytes) : 0; }
int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name) { int hit; MTL_LOCKED(hit = g_test_env.active && g_test_env.has_live_device_mock; if (hit) { if (out_fam) *out_fam = g_test_env.live_gpu_family; if (out_name) *out_name = g_test_env.live_device_name; }); return hit; }
#undef MTL_GET
#undef MTL_SET2
#undef MTL_SET1
void ampk_metal_fill_stats(ampk_metal_open_stats *st, uint32_t active, uint32_t reason, uint32_t obj_created, uint64_t residual, const ampk_metal_qual_entry *qe) {
    if (!st) return;
    uint64_t io[4] = {(uint64_t)active, (uint64_t)reason, (uint64_t)obj_created, residual};
    (void)ampk_mtl_e3_fill_stats_hdr(st, (int64_t)sizeof(*st), qe, qe ? (int64_t)sizeof(*qe) : 0, io, 32);
    if (qe) { mtl_str_copy(st->gpu_family, sizeof(st->gpu_family), qe->gpu_family); mtl_str_copy(st->os_build, sizeof(st->os_build), qe->os_build); }
}
int ampk_metal_open_stats_get(const ampk_model *m, ampk_metal_open_stats *out) { if (!m || !out) return AMPK_ERR_ARG; *out = m->metal_stats; return AMPK_OK; }
static const ampk_metal_qual_entry *lookup_qual_table(const ampk_metal_qual_entry *tab, size_t cnt, const char *dev, const char *os_b, int skip_hash, uint32_t policy, int is_ovr, uint32_t *out_reason) {
    mtl_lookup_st st = {-1, -1, 0u, 0u, 0u, 0u}; int64_t pol_bit = (policy == AMPK_METAL_POLICY_STRICT_ONLY) ? MTL_LK_STRICT_ONLY : 0;
    for (size_t i = 0u; i < cnt; i++) {
        const ampk_metal_qual_entry *e = &tab[i]; if (!is_ovr && !mtl_sop(e->device_model_prefix, dev, 1)) continue;
        int64_t fl = MTL_LK_DEV | pol_bit | (e->allowance_bytes ? MTL_LK_ALLOW_NZ : 0);
        if (is_ovr || mtl_sop(e->os_build, os_b, 0)) {
            fl |= MTL_LK_OS;
            if (skip_hash || (e->msl_hash == AMPK_METAL_MSL_XXH64 && ((is_ovr && !e->compile_opts_tag) || mtl_sop(e->compile_opts_tag, AMPK_MTL_COMPILE_TAG, 0)))) {
                fl |= MTL_LK_MSL; if (ampk_metal_qual_entry_valid(e)) { fl |= MTL_LK_VALID; if (st.first_idx >= 0 && mtl_pair_compatible(&tab[st.first_idx], e)) fl |= MTL_LK_PAIR_COMPAT; }
            }
        }
        int64_t rc = ampk_mtl_lookup_op(&st, (int64_t)sizeof(st), (int64_t)i, (int64_t)e->profile, fl); if (rc != 0) { *out_reason = (uint32_t)rc; return NULL; }
    }
    if (st.best_idx >= 0) { *out_reason = AMPK_MTL_OK; return &tab[st.best_idx]; }
    *out_reason = (uint32_t)ampk_mtl_lookup_op(&st, (int64_t)sizeof(st), 0, 0, MTL_LK_FINALIZE); return NULL;
}
int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t wmode, int is_ios_on_mac, const ampk_budget_info *cpu_bi, const ampk_open_opts *opts, ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi, uint32_t *out_reason) {
    uint32_t reason = AMPK_MTL_REJ_NOT_TEXT, policy = opts ? opts->metal_profile_policy : AMPK_METAL_POLICY_ANY;
    if (!pi || !pi->meta || !cpu_bi || !out_qe) goto rej;
    if (policy > AMPK_METAL_POLICY_STRICT_ONLY) { reason = AMPK_MTL_REJ_POLICY; goto rej; }
    if (ampk_meta32(pi, AMPK_M_MODEL_KIND) != AMPK_KIND_TEXT) goto rej;
    ampk_metal_test_env tenv; MTL_LOCKED(tenv = g_test_env);
    if (is_ios_on_mac || (tenv.active && tenv.is_ios_on_mac)) { reason = AMPK_MTL_REJ_IOS_ON_MAC; goto rej; }
    const ampk_metal_qual_entry *picked = NULL;
    if (tenv.active && tenv.has_override_entry) picked = lookup_qual_table(&tenv.override_entry, 1u, NULL, NULL, tenv.skip_msl_hash_check, policy, 1, &reason);
    else {
        char dev[64] = {0}, osb[64] = {0};
        if (tenv.active && (tenv.device_model || tenv.os_build)) { mtl_str_copy(dev, sizeof(dev), tenv.device_model); mtl_str_copy(osb, sizeof(osb), tenv.os_build); }
#if defined(__APPLE__)
        else mtl_probe_host_ids(dev, sizeof(dev), osb, sizeof(osb));
#endif
        size_t tcnt = 0u; const ampk_metal_qual_entry *tab = (tenv.active && tenv.custom_table) ? tenv.custom_table : ampk_metal_qual_table(&tcnt);
        if (tenv.active && tenv.custom_table) tcnt = tenv.custom_table_count;
        picked = lookup_qual_table(tab, tcnt, dev, osb, tenv.active && tenv.skip_msl_hash_check, policy, 0, &reason);
    }
    if (!picked) goto rej;
    mtl_budget_params bp = {picked->allowance_bytes, (wmode == AMPK_WEIGHTS_MAP) ? cpu_bi->mapped_weights_bytes : 0u, opts ? opts->margin_bytes : 0u};
    if (!ampk_mtl_prefix_budget(cpu_bi, (int64_t)sizeof(*cpu_bi), out_metal_bi, out_metal_bi ? (int64_t)sizeof(*out_metal_bi) : 0, &bp, (int64_t)sizeof(bp))) { reason = AMPK_MTL_REJ_BUDGET; goto rej; }
    *out_qe = *picked; if (out_reason) *out_reason = AMPK_MTL_OK; return 1;
rej:
    if (out_reason) { *out_reason = reason; } return 0;
}
int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env, ampk_metal_plan_demand *out_demand, uint32_t *out_reason) {
    int64_t r = AMPK_MTL_REJ_NOT_TEXT, dem_len = out_demand ? (int64_t)sizeof(*out_demand) : 0;
    if (out_demand) AMPK_MEMSET(out_demand, 0, sizeof(*out_demand));
    if (m && env && m->pi.meta && m->tensors_sec && m->plan_sec && m->memplan_sec &&
        (unsigned)m->pi.idx[AMPK_SEC_PLAN] < AMPK_SLOTS && (unsigned)m->pi.idx[AMPK_SEC_TENSORS] < AMPK_SLOTS)
        r = ampk_mtl_plan_gate(m->pi.meta, AMPK_META_PREFIX_BYTES,
                               m->plan_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size,
                               m->tensors_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size,
                               env, (int64_t)sizeof(*env), out_demand, dem_len,
                               m->eff_ctx, m->step_first_op, m->step_op_count,
                               (int64_t)m->lay.r4_size, (int64_t)m->lay.r5_off, (int64_t)m->weights_size);
    if (out_reason) *out_reason = (uint32_t)r;
    return r == AMPK_MTL_OK;
}
#if !defined(__APPLE__)
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    if (out_obj_created) { *out_obj_created = 0; } if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Metal init arguments");
    ampk_metal_open_lock();
    uint32_t reason = AMPK_MTL_OK, created = 0u, live_fam = 0u; int rc = AMPK_ERR_UNSUPPORTED, check_fp, skip_hash; const char *msg = "Metal initialization failed", *live_name = NULL; uint64_t fp_before = 0u;
    MTL_LOCKED(check_fp = g_test_fp_hook != NULL; skip_hash = g_test_env.active ? g_test_env.skip_msl_hash_check : 0);
#define MTL_FAIL(r_, s_) do { reason = (r_); msg = (s_); goto fail; } while (0)
#define MTL_MEM(s_) do { reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; msg = (s_); goto fail; } while (0)
    if (!ampk_metal_qual_entry_valid(qe)) MTL_FAIL(AMPK_MTL_REJ_BAD_PROFILE, "invalid Metal qualification profile or binding");
    if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason)) MTL_FAIL(reason, "plan outside Metal eligibility or envelope");
    if (!skip_hash && (qe->msl_hash != AMPK_METAL_MSL_XXH64 || !mtl_sop(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG, 0))) MTL_FAIL(AMPK_MTL_REJ_MSL_HASH, "Metal MSL hash or compile options tag mismatch");
    if (check_fp && !ampk_metal_test_measure_footprint(&fp_before)) MTL_MEM("Metal init footprint query failed");
    created = 1u; if (out_obj_created) *out_obj_created = 1; ampk_metal_test_notify_create();
    if (ampk_metal_test_get_live_device_mock(&live_fam, &live_name) && (live_fam != qe->highest_apple_gpu_family || !mtl_sop(live_name, qe->mtl_device_name, 0))) MTL_FAIL(AMPK_MTL_REJ_DEVICE_BIND, "live Metal device family or name mismatch");
    mtl_lim_io lio = {qe->allowance_bytes, (m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u}; int tidx = m->pi.idx[AMPK_SEC_TENSORS]; int64_t tsz = ((unsigned)tidx < AMPK_SLOTS) ? (int64_t)m->pi.sec[tidx].size : 0;
    int64_t brc = ampk_mtl_init_check_bufs(m->tensors_sec, tsz, &lio, (int64_t)sizeof(lio), (int64_t)m->lay.r5_off, (int64_t)ampk_metal_test_get_max_buf_hook());
    if (brc != 0) { if (brc == AMPK_MTL_REJ_FOOTPRINT) MTL_MEM("Metal init footprint allowance overflow"); MTL_FAIL(AMPK_MTL_REJ_MAX_BUF_LEN, brc < 0 ? "weight span exceeds Metal maxBufferLength" : "slab exceeds Metal maxBufferLength"); }
    if (check_fp) {
        int fp_ok = 0; for (int tries = 0; tries < 2 && !fp_ok; tries++) { uint64_t fp_after = 0u; if (ampk_metal_test_measure_footprint(&fp_after) && !ampk_mtl_e3_fp_over_limit((int64_t)lio.allowance, 0, (int64_t)fp_before, (int64_t)fp_after)) fp_ok = 1; }
        if (!fp_ok) MTL_MEM("Metal init footprint exceeded allowance");
    }
#undef MTL_MEM
#undef MTL_FAIL
    m->metal_ctx = (void *)(uintptr_t)1u; ampk_metal_fill_stats(&m->metal_stats, 1u, AMPK_MTL_OK, 1u, 0u, qe); ampk_metal_open_unlock(); return AMPK_OK;
fail:
    ampk_metal_fill_stats(&m->metal_stats, 0u, reason, created, 0u, qe); ampk_metal_open_unlock(); return ampk_set_err(e, rc, msg);
}
static ampk_mtl_gpu_ctrl *mtl_begin_cmd(ampk_model *m, uint32_t target) { if (!m || !m->metal_ctx) return NULL; ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off); AMPK_MEMSET(ctrl, 0, sizeof(*ctrl)); return ampk_metal_test_consume_cmd_err(target) ? NULL : ctrl; }
int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) { return mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_STEP) ? ampk_exec_step(m, pos, n, run_terminal) : AMPK_ERR_BACKEND; }
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    ampk_mtl_gpu_ctrl *ctrl = out_token ? mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_SAMPLE) : NULL; if (!ctrl) return AMPK_ERR_BACKEND;
    const float *logits = (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT]; uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB), out[2] = {0u, 0u};
    if (!logits || vocab == 0u) return AMPK_ERR_BACKEND;
    int64_t rc = ampk_mtl_e3_argmax_f32_bits(logits, (int64_t)vocab * 4, out, 8, (int64_t)vocab); if (rc != 0) return (rc == -2) ? AMPK_ERR_NONFINITE : AMPK_ERR_BACKEND;
    ctrl->argmax_idx = out[0]; ctrl->argmax_val = ampk_bits_f32(out[1]); *out_token = (int32_t)out[0]; return AMPK_OK;
}
void ampk_metal_close(ampk_model *m) { if (!m) return; m->metal_ctx = NULL; m->metal_active = 0u; m->metal_stats.active = 0u; m->metal_stats.profile = AMPK_MTL_PROF_NONE; }
#elif !defined(AMPK_METAL_APPLE_STRONG)
__attribute__((weak)) int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) { (void)m; (void)qe; if (oc) *oc = 0; return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "ampk_metal.m not linked"); }
__attribute__((weak)) int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) { (void)m; (void)p; (void)n; (void)rt; return AMPK_ERR_BACKEND; }
__attribute__((weak)) int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) { (void)m; (void)ot; return AMPK_ERR_BACKEND; }
__attribute__((weak)) void ampk_metal_close(ampk_model *m) { if (!m) return; m->metal_ctx = NULL; m->metal_active = 0u; m->metal_stats.active = 0u; m->metal_stats.profile = AMPK_MTL_PROF_NONE; }
#endif
#undef MTL_LOCKED
#if defined(__clang__)
#pragma clang attribute pop
#endif
#endif /* !defined(__wasm__) */
