/* FP8 driver boundary. rt_cublaslt_fp8_leaves.aln plans the checked dispatch, including
 * whether SiLU/amax must run on an FP32 accumulator before the only rounding to D.
 * Capture queries fail closed. Never lend eager workspace or scratch to a replayable graph. */
#ifndef ALIEN_ML_RT_CUBLASLT_FP8_H
#define ALIEN_ML_RT_CUBLASLT_FP8_H

#include "rt_common.h"

#define RT_FP8_CUDA_R_8F_E4M3 ((cudaDataType_t)28)
#define RT_FP8_CUDA_R_8F_E5M2 ((cudaDataType_t)29)

enum {
    RT_FP8_DESC_A_SCALE_POINTER = 17, RT_FP8_DESC_B_SCALE_POINTER = 18, RT_FP8_DESC_C_SCALE_POINTER = 19,
    RT_FP8_DESC_D_SCALE_POINTER = 20, RT_FP8_DESC_AMAX_D_POINTER = 21, RT_FP8_DESC_FAST_ACCUM = 25,
    RT_FP8_DESC_BIAS_DATA_TYPE = 26, RT_FP8_DESC_A_SCALE_MODE = 31, RT_FP8_DESC_B_SCALE_MODE = 32
};

enum { RT_FP8_LT_SCALE_SCALAR_32F = 0, RT_FP8_LT_SCALE_OUTER_VEC_32F = 3 };

#define RT_FP8_LT_WORKSPACE_BYTES ((size_t)32 * 1024 * 1024)
#define RT_FP8_LT_CACHE_SIZE      64
#define RT_FP8_LT_MAX_STREAMS     32
#define RT_FP8_LT_MAX_EXT_GRAPHS  16
#define RT_FP8_LT_GRAPH_RESERVES  4
#define RT_FP8_LT_HEURISTIC_MAX   64
#define RT_FP8_LT_TUNE_BUDGET_NS  UINT64_C(500000000)
#define RT_FP8_LT_OUTER_VEC_VER   120900u

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cublaslt_fp8_ptx.h"
#endif

typedef enum {
    RT_FP8_DT_E4M3 = 0, RT_FP8_DT_E5M2 = 1, RT_FP8_DT_BF16 = 2, RT_FP8_DT_FP16 = 3, RT_FP8_DT_F32 = 4
} RtFp8Dtype;

typedef enum {
    RT_FP8_EPI_NONE = 0, RT_FP8_EPI_BIAS = 1, RT_FP8_EPI_RELU = 2, RT_FP8_EPI_RELU_BIAS = 3,
    RT_FP8_EPI_GELU = 4, RT_FP8_EPI_GELU_BIAS = 5, RT_FP8_EPI_SILU = 6, RT_FP8_EPI_SILU_BIAS = 7
} RtFp8Epilogue;

typedef enum { RT_FP8_SCALE_NONE = 0, RT_FP8_SCALE_TENSOR = 1, RT_FP8_SCALE_ROWWISE = 2 } RtFp8ScaleMode;

typedef struct {
    int64_t m, n, k;
    int trans_a, trans_b;
    RtFp8Dtype a_dtype, b_dtype, d_dtype, bias_dtype;
    RtFp8Epilogue epilogue;
    RtFp8ScaleMode scale_mode;
    int fast_accum;
    float alpha, beta;
    CUdeviceptr a_ptr, b_ptr, c_ptr, d_ptr, bias_ptr;
    CUdeviceptr scale_a_ptr, scale_b_ptr, scale_c_ptr, scale_d_ptr, amax_d_ptr, row_amax_d_ptr;
} RtFp8GemmDesc;

typedef struct {
    int m, n, k, a_cu_dt, b_cu_dt, c_cu_dt, d_cu_dt, bias_cu_dt;
    uint32_t lt_epilogue;
    int lt_scale_mode, fast_accum;
    uint8_t has_a_sc, has_b_sc, has_c_sc, has_d_sc, has_amax_d, has_bias;
} RtFp8CacheKey;

typedef struct {
    uint64_t used;
    RtFp8CacheKey key;
    RtLtOp op;
    RtLtLayout la, lb, lc, ld;
    RtLtAlgo algo, no_ws_algo, det_algo;
    size_t ws_bytes, det_ws_bytes;
    bool valid, has_no_ws, tuned;
} RtFp8CacheEntry;

typedef struct RtFp8ScratchNode {
    CUdeviceptr ptr;
    size_t bytes;
    struct RtFp8ScratchNode *prev;
} RtFp8ScratchNode;

typedef struct {
    CUstream stream;
    CUdeviceptr workspace;
    RtFp8ScratchNode *scratch;
    uint64_t sc_bytes;
} RtFp8StreamSlot;
typedef struct {
    uint64_t capture_id;
    CUdeviceptr workspace;
    RtFp8ScratchNode *scratch;
    uint64_t sc_bytes;
} RtFp8ExtGraphWs;

typedef struct {
    RtFp8StreamSlot streams[RT_FP8_LT_MAX_STREAMS];
    RtFp8ExtGraphWs ext_graph_ws[RT_FP8_LT_MAX_EXT_GRAPHS];
    CUdeviceptr graph_ws[RT_MAX_CGRAPHS];
    RtFp8ScratchNode *graph_scratch[RT_MAX_CGRAPHS];
    uint64_t graph_sc_bytes[RT_MAX_CGRAPHS];
    CUdeviceptr spare_graph_ws[RT_FP8_LT_GRAPH_RESERVES];
    RtFp8ScratchNode *spare_graph_scratch[RT_FP8_LT_GRAPH_RESERVES];
    uint64_t spare_sc_bytes[RT_FP8_LT_GRAPH_RESERVES];
    RtFp8ScratchNode *plan_scratch;
    uint64_t plan_sc_bytes;
    int32_t n_streams, n_ext_graph_ws, n_spare_graph_ws, n_spare_graph_scratch;
    uint8_t has_external_capture;
    uint8_t _pad[7];
} RtFp8PoolState;

typedef struct {
    bool initialized, has_hw_fp8, has_native_outer_vec;
    int cc_major, cc_minor;
    size_t lt_version;
    CUmodule aux_mod;
    CUfunction fn_transpose_u8, fn_dequant_f32, fn_quant_bf16_vec;
    CUfunction fn_res_rmsnorm_bf16, fn_swiglu_bf16, fn_post_epilogue;
    CUresult (*fn_stream_is_capturing)(CUstream, int *);
    CUresult (*fn_stream_get_capture_info_v2)(CUstream, int *, uint64_t *, void *, void *, size_t *);
    CUresult (*fn_memset_d32_async)(CUdeviceptr, unsigned int, size_t, CUstream);
    RtLtPreference fp8_pref, fp8_no_ws_pref;
    CUevent ev_start, ev_stop;
    RtFp8PoolState pool;
    RtFp8ScratchNode *retired_scratch;
    uint16_t cache_ht[128];
    RtFp8CacheEntry cache[RT_FP8_LT_CACHE_SIZE];
    uint64_t cache_clock;
    uint64_t calls_native_lt, calls_native_lt_post, calls_f32_fallback, calls_transposes;
    uint64_t cache_hits, cache_misses;
} RtFp8LtEngine;

/* Pinned flat layouts matching Fp8Key / Fp8CacheMeta / Fp8Aux* / Fp8PostReq / Fp8Plan* / Fp8TunePlan. */
typedef struct {
    int64_t stride, used_off, key_off, cap, slot_idx, is_hit;
    RtFp8CacheKey key;
    uint32_t _pad;
} RtFp8CacheMeta;
typedef struct { int64_t op, d0, d1, d2, p0, p1, p2, flags; } RtFp8AuxReq;
typedef struct { int64_t gx, gy, use_vec, bx, by; } RtFp8AuxOut;
typedef struct {
    int64_t in_dt, d_dt, bias_dt, post_epi, scale_mode, apply_bias, apply_ab, write_d;
    int64_t has_sca, has_scb, has_scc, has_scd, do_amax, do_ramax_c_beta;
} RtFp8PostReq;
typedef struct {
    int64_t m, n, k, trans_a, trans_b, a_dt, b_dt, d_dt, bias_dt, epilogue, scale_mode, fast_accum;
    int64_t alpha_u32, beta_u32, a_ptr, b_ptr, c_ptr, d_ptr, bias_ptr;
    int64_t scale_a_ptr, scale_b_ptr, scale_c_ptr, scale_d_ptr, amax_d_ptr, row_amax_d_ptr, eng_flags;
} RtFp8PlanReq;
typedef struct {
    int64_t err_id, mk, nk, mn, need_tr_a, need_tr_b, tr_a_bytes, tr_b_bytes, scr_direct;
    int64_t acc_bytes, a_f32_bytes, b_f32_bytes, scr_hw_f32, scr_fallback, ovf_flags, path_flags;
    int64_t direct_post_epi, flags_direct_post, flags_f32_post, d_eb, has_bias, silu;
    int64_t native_amax, direct_do_amax, direct_do_ramax, rsv0;
    RtFp8CacheKey ck_direct, ck_hw_f32, ck_f32;
    uint32_t _pad;
} RtFp8PlanOut;
typedef struct { int64_t eligible, tune_bytes, is_large, lim_cnt, prewarm, probe_rep, final_rep, n_rep_h2h; } RtFp8TunePlan;
typedef struct {
    int32_t idx[4];
    uint32_t ms[4];
} RtFp8TopK;
typedef struct {
    uint8_t path, dense, post, clear_amax;
    uint32_t flags;
} RtFp8Attempt;
typedef struct {
    uint64_t bindings[6];
    CUdeviceptr c, d;
    float alpha, beta;
} RtFp8Operands;
typedef struct {
    RtFp8PlanOut plan;
    RtFp8Operands native;
    RtFp8Attempt attempts[3];
} RtFp8Dispatch;
_Static_assert(sizeof(RtFp8Attempt) == 8 && offsetof(RtFp8Attempt, flags) == 4 &&
               offsetof(RtFp8Operands, c) == 48 && offsetof(RtFp8Operands, d) == 56 &&
               offsetof(RtFp8Operands, alpha) == 64 && offsetof(RtFp8Operands, beta) == 68 &&
               offsetof(RtFp8Dispatch, native) == 368 && offsetof(RtFp8Dispatch, attempts) == 440 &&
               sizeof(RtFp8Dispatch) == 464, "FP8 dispatch ABI");
#define F8_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define F8_IO(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define F8_OPT(s) (const uint8_t *)((s) ? (s) : ""), (int64_t)((s) && *(s) ? ((s)[1] ? 2 : 1) : 0)
#define O(T, f, v) (offsetof(T, f) == (v))
#define K(f, v) O(RtFp8CacheKey, f, v)
#define Q(f, v) O(RtFp8PlanReq, f, v)
#define P(f, v) O(RtFp8PlanOut, f, v)
#define S(f, v) O(RtFp8PoolState, f, v)
#define G(f, v) O(RtFp8GemmDesc, f, v)
_Static_assert(RT_FP8_CUDA_R_8F_E4M3==28 && RT_FP8_CUDA_R_8F_E5M2==29 && RT_FP8_DESC_A_SCALE_POINTER==17 && RT_FP8_DESC_B_SCALE_POINTER==18 && RT_FP8_DESC_C_SCALE_POINTER==19 && RT_FP8_DESC_D_SCALE_POINTER==20 && RT_FP8_DESC_AMAX_D_POINTER==21 && RT_FP8_DESC_FAST_ACCUM==25 && RT_FP8_DESC_BIAS_DATA_TYPE==26 && RT_FP8_DESC_A_SCALE_MODE==31 && RT_FP8_DESC_B_SCALE_MODE==32 && RT_FP8_LT_SCALE_SCALAR_32F==0 && RT_FP8_LT_HEURISTIC_MAX==64 && RT_MAX_CGRAPHS==258 && RT_FP8_LT_MAX_STREAMS==32 && RT_FP8_LT_MAX_EXT_GRAPHS==16 && RT_FP8_LT_GRAPH_RESERVES==4 && RT_FP8_LT_OUTER_VEC_VER==120900u, "RtFp8 enums/constants ABI");
_Static_assert(sizeof(RtFp8CacheKey)==52 && K(m,0) && K(n,4) && K(k,8) && K(a_cu_dt,12) && K(b_cu_dt,16) && K(c_cu_dt,20) && K(d_cu_dt,24) && K(bias_cu_dt,28) && K(lt_epilogue,32) && K(lt_scale_mode,36) && K(fast_accum,40) && K(has_a_sc,44) && K(has_b_sc,45) && K(has_c_sc,46) && K(has_d_sc,47) && K(has_amax_d,48) && K(has_bias,49) && sizeof(RtFp8CacheMeta)==104 && O(RtFp8CacheMeta,key,48) && sizeof(RtFp8AuxReq)==64 && sizeof(RtFp8AuxOut)==40 && O(RtFp8AuxOut,bx,24) && O(RtFp8AuxOut,by,32) && sizeof(RtFp8PostReq)==112 && sizeof(RtFp8TunePlan)==64 && sizeof(RtFp8TopK)==32, "RtFp8CacheKey/meta ABI");
_Static_assert(sizeof(RtFp8PlanReq)==208 && Q(m,0) && Q(n,8) && Q(k,16) && Q(trans_a,24) && Q(trans_b,32) && Q(a_dt,40) && Q(b_dt,48) && Q(d_dt,56) && Q(bias_dt,64) && Q(epilogue,72) && Q(scale_mode,80) && Q(fast_accum,88) && Q(alpha_u32,96) && Q(beta_u32,104) && Q(a_ptr,112) && Q(b_ptr,120) && Q(c_ptr,128) && Q(d_ptr,136) && Q(bias_ptr,144) && Q(scale_a_ptr,152) && Q(scale_b_ptr,160) && Q(scale_c_ptr,168) && Q(scale_d_ptr,176) && Q(amax_d_ptr,184) && Q(row_amax_d_ptr,192) && Q(eng_flags,200) && sizeof(RtFp8PlanOut)==368 && P(tr_a_bytes,48) && P(tr_b_bytes,56) && P(scr_direct,64) && P(acc_bytes,72) && P(a_f32_bytes,80) && P(b_f32_bytes,88) && P(scr_hw_f32,96) && P(scr_fallback,104) && P(ovf_flags,112) && P(ck_direct,208) && P(ck_hw_f32,260) && P(ck_f32,312), "RtFp8PlanReq/Out ABI");
_Static_assert(sizeof(RtFp8StreamSlot)==32 && O(RtFp8StreamSlot,stream,0) && O(RtFp8StreamSlot,workspace,8) && O(RtFp8StreamSlot,scratch,16) && O(RtFp8StreamSlot,sc_bytes,24) && sizeof(RtFp8ExtGraphWs)==32 && O(RtFp8ExtGraphWs,capture_id,0) && O(RtFp8ExtGraphWs,workspace,8) && O(RtFp8ExtGraphWs,scratch,16) && O(RtFp8ExtGraphWs,sc_bytes,24) && sizeof(RtFp8PoolState)==7864 && S(streams,0) && S(ext_graph_ws,1024) && S(graph_ws,1536) && S(graph_scratch,3600) && S(graph_sc_bytes,5664) && S(spare_graph_ws,7728) && S(spare_graph_scratch,7760) && S(spare_sc_bytes,7792) && S(plan_scratch,7824) && S(plan_sc_bytes,7832) && S(n_streams,7840) && S(n_ext_graph_ws,7844) && S(n_spare_graph_ws,7848) && S(n_spare_graph_scratch,7852) && S(has_external_capture,7856), "RtFp8PoolState ABI");
_Static_assert(sizeof(RtFp8GemmDesc)==160 && G(m,0) && G(n,8) && G(k,16) && G(trans_a,24) && G(trans_b,28) && G(a_dtype,32) && G(b_dtype,36) && G(d_dtype,40) && G(bias_dtype,44) && G(epilogue,48) && G(scale_mode,52) && G(fast_accum,56) && G(alpha,60) && G(beta,64) && G(a_ptr,72) && G(b_ptr,80) && G(c_ptr,88) && G(d_ptr,96) && G(bias_ptr,104) && G(scale_a_ptr,112) && G(scale_b_ptr,120) && G(scale_c_ptr,128) && G(scale_d_ptr,136) && G(amax_d_ptr,144) && G(row_amax_d_ptr,152), "RtFp8GemmDesc ABI");
#undef G
#undef S
#undef P
#undef Q
#undef K
#undef O

#ifndef ALIEN_ML_HAVE_W8A_CUBLAS_LEAVES
#error "ext/ml/rt_cublaslt_fp8.h requires Wave 8A freestanding Alien-S leaves (-DALIEN_ML_HAVE_W8A_CUBLAS_LEAVES and rt_w8a_cublas_leaves_{a,b,c}.o)"
#endif
#ifndef ALIEN_ML_HAVE_W3B_LEAVES
#error "rt_cublaslt_fp8.h requires -DALIEN_ML_HAVE_W3B_LEAVES and ext/ml/kernels/rt_cublaslt_fp8_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES
#error "ext/ml/rt_cublaslt_fp8.h requires -DALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES + rt_w11_fp8_kv_graph_leaves.o"
#endif
_Static_assert(CUDA_R_16BF == 14 && CUDA_R_16F == 2 && CUDA_R_32F == 0 && RT_LT_NONE == 1 && RT_LT_BIAS == 4 &&
               RT_LT_RELU_BIAS == 6 && RT_LT_GELU_BIAS == 36, "W11 fp8 probe enums ABI");
#define F8_R const uint8_t *, int64_t
#define F8_W uint8_t *, int64_t
extern int64_t w11_fk_fp8_tune_gate(int64_t, F8_R), w11_fk_fp8_tune_select(F8_R, F8_R, int64_t, int64_t, F8_W);
extern int64_t w11_fk_fp8_err_code_id(int64_t), w11_fk_fp8_probe_key(int64_t, int64_t, F8_W);
extern int64_t w11_fk_fp8_free_flags(int64_t), w11_fk_fp8_entry_gate(int64_t, F8_R);
extern int64_t w8a_fp8_init_caps(int64_t, int64_t, int64_t, F8_R);
extern int64_t w8a_fp8_capture_classify(int64_t, int64_t, int64_t, int64_t, F8_W);
extern int64_t w8a_fp8_reclaim_dead(F8_W, F8_R, int64_t, int64_t, F8_W);
extern int64_t w8a_fp8_ensure_scratch_plan(F8_W, F8_R, int64_t, F8_R, F8_W);
extern int64_t w8a_fp8_pick_workspace(F8_W, F8_R, int64_t, F8_R), w8a_fp8_stream_detach(F8_W, int64_t, F8_W);
extern int64_t w8a_fp8_warm_scratch_mask(F8_R, int64_t);
extern int64_t w8a_fp8_heur_select(F8_R, int64_t, F8_R, int64_t, int64_t, F8_W);
extern int64_t w8a_fp8_tune_collect(F8_R, int64_t, int64_t, int64_t, int64_t, F8_W);
extern int64_t w8a_fp8_exec_algo_plan(int64_t, int64_t, int64_t, F8_W), w8a_fp8_pack_plan_req(F8_R, int64_t, F8_W);
extern int64_t w8a_fp8_desc_attr_plan(F8_R, F8_W, F8_W), w8a_fp8_bind_attrs_plan(F8_R, F8_R, F8_W);
extern int64_t w8a_fp8_tune_h2h_step(int64_t, int64_t, int64_t, int64_t, int64_t, F8_W, F8_W);
extern int64_t w8a_fp8_path_plan(F8_R, int64_t, int64_t, F8_W), fp8_as_dtype_info(int64_t), fp8_as_epi_info(int64_t);
extern int64_t fp8_as_qgemm_valid(int64_t, int64_t, int64_t), fp8_as_scratch_cap(int64_t);
extern int64_t fp8_as_find_u64(F8_R, int64_t, int64_t, int64_t), fp8_as_cache_lookup(F8_R, F8_W, F8_W);
extern int64_t fp8_as_aux_grid(F8_R, F8_W), fp8_as_post_epi_flags(F8_R), fp8_as_plan_gemm(F8_R, F8_W);
extern int64_t fp8_as_tune_plan(int64_t, int64_t, int64_t, int64_t, F8_W);
extern int64_t fp8_as_topk_insert(F8_W, int64_t, int64_t, int64_t), fp8_as_top4_ensure(F8_W, int64_t, int64_t);
extern int64_t fp8_as_median3_u32(int64_t, int64_t, int64_t), fp8_as_sort4_u32(F8_W);
#undef F8_R
#undef F8_W

static inline bool rt_fp8_epi_has_bias(RtFp8Epilogue ep) { return ((fp8_as_epi_info((int64_t)ep) >> 16) & 1) != 0; }
static inline uint32_t rt_fp8_to_lt_epilogue(RtFp8Epilogue ep) { return (uint32_t)(fp8_as_epi_info((int64_t)ep) & 65535); }

static inline int8_t rt_fp8_fast_accum_default(void) {
    const char *env = getenv("ALIEN_ML_FP8_FAST_ACCUM");
    return (env && env[0] == '1' && env[1] == '\0') ? (int8_t)1 : (int8_t)0;
}

static inline bool rt_fp8_apply_desc_plan(struct RtCublasLt *lt, const RtFp8CacheKey *key, RtLtOp *op,
                                          RtLtLayout *la, RtLtLayout *lb, RtLtLayout *lc, RtLtLayout *ld,
                                          bool ignore_fa_err) {
    RtLtDescAttr attrs[13];
    RtLtDescLay lays[4];
    int64_t na = w8a_fp8_desc_attr_plan(F8_IN(*key), F8_IO(attrs), F8_IO(lays));
    RtLtLayout *lptrs[4] = {la, lb, lc, ld};
    return na > 0 && rt_lt_apply_desc_plan(lt, CUBLAS_COMPUTE_32F, op, attrs, na, lays, 4, lptrs,
                                           ignore_fa_err ? (uint32_t)RT_FP8_DESC_FAST_ACCUM : 0u) ==
                         CUBLAS_STATUS_SUCCESS;
}

static inline bool rt_fp8_select_heur(struct RtCublasLt *lt, RtLtPreference pref, RtLtPreference no_ws_pref, RtLtOp op,
                                      RtLtLayout la, RtLtLayout lb, RtLtLayout lc, RtLtLayout ld, size_t max_ws,
                                      RtLtAlgo *algo_out, size_t *ws_out, RtLtAlgo *nw_out, bool *has_nw_out) {
    RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX], h0 = {0};
    int cnt = 0, cnt0 = 0;
    if (pref &&
        lt->heuristic(lt->handle, op, la, lb, lc, ld, pref, RT_FP8_LT_HEURISTIC_MAX, hs, &cnt) != CUBLAS_STATUS_SUCCESS)
        cnt = 0;
    if (no_ws_pref &&
        lt->heuristic(lt->handle, op, la, lb, lc, ld, no_ws_pref, 1, &h0, &cnt0) != CUBLAS_STATUS_SUCCESS)
        cnt0 = 0;
    int64_t hsel[3] = {0};
    if (!w8a_fp8_heur_select(F8_IN(hs), cnt, F8_IN(h0), cnt0, (int64_t)max_ws, F8_IO(hsel))) return false;
    if (hsel[2]) {
        *nw_out = h0.algo;
        *has_nw_out = true;
    }
    *algo_out = hsel[1] >= 0 ? hs[hsel[1]].algo : h0.algo;
    *ws_out = hsel[1] >= 0 ? hs[hsel[1]].workspace_size : 0;
    return true;
}

static void rt_fp8_lt_prepare(struct RtCublasLt *lt, RtLtEntry *e, RtLtKey key) {
    RtLtEntry f = {.key = key};
    RtFp8CacheKey ck = {.m = key.m, .n = key.n, .k = key.k, .a_cu_dt = (int)RT_FP8_CUDA_R_8F_E4M3,
                        .b_cu_dt = (int)RT_FP8_CUDA_R_8F_E4M3, .c_cu_dt = (int)CUDA_R_32F, .d_cu_dt = (int)CUDA_R_32F,
                        .lt_epilogue = (uint32_t)RT_LT_NONE, .fast_accum = rt_fp8_fast_accum_default()};
    if (!rt_fp8_apply_desc_plan(lt, &ck, &f.op, &f.first, &f.second, NULL, &f.out, true) ||
        !rt_fp8_select_heur(lt, lt->pref, lt->no_workspace_pref, f.op, f.first, f.second, f.out, f.out,
                            RT_LT_WORKSPACE_BYTES, &f.algo, &f.workspace_size, &f.no_workspace_algo,
                            &f.has_no_workspace_algo)) {
        rt_lt_entry_destroy(lt, &f);
        f = (RtLtEntry){.key = key};
    }
    rt_lt_entry_destroy(lt, e);
    *e = f;
}

static inline bool rt_fp8_driver_is_capturing(const RtState *st) {
    if (!st) return false;
    if (st->cu.is_capturing || st->cu.capture_stuck) return true;
    if (!st->cu.cuStreamIsCapturing) return false;
    int cap = 0;
    return st->cu.cuStreamIsCapturing(st->cu.stream, &cap) != CUDA_SUCCESS || cap != 0;
}

static const RtLtEntry *rt_fp8_lt_entry(RtState *st, int64_t m, int64_t n, int64_t k) {
    struct RtCublasLt *lt = st->cublaslt;
    int64_t ef = (st->cu.fn_fp8_lt_pack ? 1 : 0) | ((lt && lt->handle) ? 2 : 0) | ((lt && lt->plain_enabled) ? 4 : 0) |
                 ((lt && (lt->pref || lt->no_workspace_pref)) ? 8 : 0) | (fp8_as_qgemm_valid(m, n, k) ? 16 : 0) | 32;
    if (ef != 63) return NULL;
    const char *opt = getenv("ALIEN_ML_FP8_LT");
    if (!w11_fk_fp8_entry_gate(ef, F8_OPT(opt))) return NULL;
    bool capturing = rt_fp8_driver_is_capturing(st);
    RtLtKey key = {.m = (int)m, .n = (int)n, .k = (int)k, .tb = 1, .lda = (int)k, .ldb = (int)k, .ldc = (int)n,
                   .dtype = DT_U8, .ep = RT_LT_NONE};
    RtLtEntry *old = NULL, *hit = rt_lt_plain_lookup(lt, key, &old);
    if (!hit) {
        if (capturing) return NULL;
        if (!old->used) ++lt->n_plain_entries;
        rt_fp8_lt_prepare(lt, old, key);
        hit = old;
    }
    hit->used = ++lt->plain_clock;
    if (hit->op && hit->workspace_size > 0 && !capturing) rt_lt_warm_graph_workspace(st);
    return hit->op ? hit : NULL;
}

/* Persistent 32 MiB workspace eagerly; private per-graph lease or no_workspace_algo during capture. */
static bool rt_fp8_lt_run(RtState *st, const RtLtEntry *e, CUdeviceptr a, CUdeviceptr w, CUdeviceptr c,
                          char *ec, char *eb, size_t ez) {
    bool ext_cap = !st->cu.is_capturing && rt_fp8_driver_is_capturing(st);
    const RtLtStreamBufs *eager = NULL;
    char ws_err[256] = {0};
    bool has_ws_ptr = !ext_cap;
    if (!ext_cap && e->workspace_size && !st->cu.is_capturing) {
        eager = rt_lt_stream_bufs(st, ws_err, sizeof(ws_err));
        has_ws_ptr = eager != NULL;
    }
    int64_t ep[3] = {0};
    int64_t afl = (e->has_no_workspace_algo ? 2 : 0) | (has_ws_ptr ? 4 : 0);
    if (!w8a_fp8_exec_algo_plan(afl, e->workspace_size, e->workspace_size, F8_IO(ep))) {
        if (ext_cap)
            rt_op_errf(ec, eb, ez, "ERR_CAPTURE",
                       "cuBLASLt FP8 QGEMM requires internal graph lease or workspace-free algo during external capture");
        else
            rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuBLASLt FP8 workspace failed: %s", ws_err);
        return false;
    }
    const RtLtAlgo *algo = ep[0] == 2 ? &e->no_workspace_algo : &e->algo;
    RtSlot packed = {.dev_ptr = a};
    cublasStatus_t status = rt_lt_matmul(st, eager, e, (const void *)(uintptr_t)w, &packed, (void *)(uintptr_t)c, algo,
                                         (size_t)ep[1]);
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuBLASLt FP8 QGEMM launch failed: %d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static inline bool rt_fp8_set_err(char *ec, char *eb, size_t ez, const char *code, const char *msg) {
    if (ec && code) strcpy(ec, code);
    if (eb && ez && msg) snprintf(eb, ez, "%s", msg);
    return false;
}

static inline bool rt_fp8_get_capture_state(const RtState *st, const RtFp8LtEngine *eng, CUstream stream,
                                            uint64_t *ext_capture_id_out) {
    uint64_t cid = 0, out_cid = 0;
    int cap = 0;
    int64_t rc = 0, mode = 3;
    if (st->cu.is_capturing) {
        mode = 0;
    } else if (eng && eng->fn_stream_get_capture_info_v2) {
        mode = 1;
        rc = (int64_t)eng->fn_stream_get_capture_info_v2(stream, &cap, &cid, NULL, NULL, NULL);
    } else if (eng && eng->fn_stream_is_capturing) {
        mode = 2;
        rc = (int64_t)eng->fn_stream_is_capturing(stream, &cap);
    }
    bool is_cap = w8a_fp8_capture_classify(mode, rc, cap, (int64_t)cid, F8_IO(out_cid)) != 0;
    if (ext_capture_id_out) *ext_capture_id_out = out_cid;
    return is_cap;
}

static inline void rt_fp8_cache_entry_destroy(struct RtCublasLt *lt, RtFp8CacheEntry *e) {
    if (!lt) return;
    if (e->ld) lt->layout_destroy(e->ld);
    if (e->lc) lt->layout_destroy(e->lc);
    if (e->lb) lt->layout_destroy(e->lb);
    if (e->la) lt->layout_destroy(e->la);
    if (e->op) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}

static inline void rt_fp8_free_scratch_list(RtState *st, RtFp8ScratchNode *head, bool dev_free) {
    while (head) {
        RtFp8ScratchNode *prev = head->prev;
        if (dev_free && head->ptr) st->cu.cuMemFree_v2(head->ptr);
        free(head);
        head = prev;
    }
}

/* Releases one workspace + scratch-chain pair. Host nodes are always freed, device memory only with dev_ok. */
static inline void rt_fp8_release(RtState *st, CUdeviceptr ws, RtFp8ScratchNode *scratch, bool dev_ok) {
    if (dev_ok && ws && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(ws);
    rt_fp8_free_scratch_list(st, scratch, dev_ok);
}

static inline void rt_fp8_free_all_pools(RtState *st, RtFp8LtEngine *eng, bool dev_ok) {
    RtFp8PoolState *p = &eng->pool;
    for (int i = 0; i < p->n_streams; ++i) rt_fp8_release(st, p->streams[i].workspace, p->streams[i].scratch, dev_ok);
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i) rt_fp8_release(st, p->graph_ws[i], p->graph_scratch[i], dev_ok);
    for (int i = 0; i < p->n_ext_graph_ws; ++i)
        rt_fp8_release(st, p->ext_graph_ws[i].workspace, p->ext_graph_ws[i].scratch, dev_ok);
    for (int i = 0; i < p->n_spare_graph_ws; ++i) rt_fp8_release(st, p->spare_graph_ws[i], NULL, dev_ok);
    for (int i = 0; i < p->n_spare_graph_scratch; ++i) rt_fp8_release(st, 0, p->spare_graph_scratch[i], dev_ok);
    rt_fp8_release(st, 0, p->plan_scratch, dev_ok);
    rt_fp8_release(st, 0, eng->retired_scratch, dev_ok);
}

/* Frees host-side wrapper nodes without touching CUDA driver state (for abandoned/poisoned sessions). */
static inline void rt_fp8_lt_engine_abandon_host(RtFp8LtEngine *eng) {
    if (!eng) return;
    rt_fp8_free_all_pools(NULL, eng, false);
    memset(eng, 0, sizeof(*eng));
}

/* Releases engine-owned cuBLASLt cache/prefs, workspaces, scratch, and auxiliary PTX module.
 * Leaves st->cublaslt lifecycle to rt_cuda_shutdown (which runs after all graphs are destroyed). */
static inline void rt_fp8_lt_engine_free(RtState *st, RtFp8LtEngine *eng) {
    if (!st || !eng) return;
    struct RtCublasLt *lt = st->cublaslt;
    if (lt && lt->handle) {
        for (int i = 0; i < RT_FP8_LT_CACHE_SIZE; ++i) rt_fp8_cache_entry_destroy(lt, &eng->cache[i]);
        if (eng->fp8_pref) lt->pref_destroy(eng->fp8_pref);
        if (eng->fp8_no_ws_pref) lt->pref_destroy(eng->fp8_no_ws_pref);
    }
    int64_t ff = w11_fk_fp8_free_flags((st->cu.loaded ? 1 : 0) | (st->poisoned ? 2 : 0) |
                                       (st->cu.is_capturing ? 4 : 0) | (st->cu.capture_stuck ? 8 : 0) |
                                       (st->cu.cuMemFree_v2 ? 16 : 0));
    bool cap_blocked = (ff & 1) != 0, dev_ok = (ff & 2) != 0, unload_ok = (ff & 4) != 0;
    rt_fp8_free_all_pools(st, eng, dev_ok);
    if (unload_ok) {
        if (eng->ev_start && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(eng->ev_start);
        if (eng->ev_stop && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(eng->ev_stop);
        if (eng->aux_mod && st->cu.cuModuleUnload) st->cu.cuModuleUnload(eng->aux_mod);
    } else if (cap_blocked && eng->aux_mod) {
        (void)rt_cublas_defer_stuck_handle((void *)eng->aux_mod);
    }
    memset(eng, 0, sizeof(*eng));
}

static inline bool rt_fp8_lt_engine_init(RtState *st, RtFp8LtEngine *eng, char *errbuf, size_t errsz) {
    if (!st || !eng) return rt_fp8_set_err(NULL, errbuf, errsz, NULL, "rt_fp8_lt_engine_init: NULL state/engine");
    if (eng->initialized) return true;
    memset(eng, 0, sizeof(*eng));
    if (!st->cublaslt && !rt_cublaslt_init(st, errbuf, errsz)) return false;
    if (!st->cublaslt || !st->cublaslt->handle)
        return rt_fp8_set_err(NULL, errbuf, errsz, NULL, "rt_fp8_lt_engine_init: libcublasLt unavailable");
    struct RtCublasLt *lt = st->cublaslt;
    typedef size_t (*FnLtVer)(void);
    FnLtVer fn_ver = (FnLtVer)dlsym(lt->lib, "cublasLtGetVersion");
    eng->lt_version = fn_ver ? fn_ver() : 0;
    eng->cc_major = 8;
    void *dl_cu = st->cu.dl_handle ? st->cu.dl_handle : RTLD_DEFAULT;
    if (dl_cu) {
        CUresult (*fn_attr)(int *, int, CUdevice) = NULL;
        CUresult (*fn_dev)(CUdevice *) = NULL;
        CUdevice dev = st->cu.dev;
        int a = 0, b = 0;
        if (rt_cublas_load_sym(dl_cu, "cuDeviceGetAttribute", &fn_attr) &&
            (!rt_cublas_load_sym(dl_cu, "cuCtxGetDevice", &fn_dev) || fn_dev(&dev) == CUDA_SUCCESS) &&
            fn_attr(&a, 75, dev) == CUDA_SUCCESS && fn_attr(&b, 76, dev) == CUDA_SUCCESS) {
            eng->cc_major = a;
            eng->cc_minor = b;
        }
        (void)rt_cublas_load_sym(dl_cu, "cuStreamIsCapturing", &eng->fn_stream_is_capturing);
        (void)rt_cublas_load_sym(dl_cu, "cuStreamGetCaptureInfo_v2", &eng->fn_stream_get_capture_info_v2);
        (void)rt_cublas_load_sym(dl_cu, "cuMemsetD32Async", &eng->fn_memset_d32_async);
    }
    const char *force_fb = getenv("ALIEN_ML_FP8_LT_FORCE_FALLBACK");
    int64_t caps = w8a_fp8_init_caps(eng->cc_major, eng->cc_minor, (int64_t)eng->lt_version,
                                     (const uint8_t *)(force_fb ? force_fb : ""), force_fb ? (int64_t)strlen(force_fb) : 0);
    eng->has_hw_fp8 = (caps & 1) != 0;
    eng->has_native_outer_vec = (caps & 2) != 0;
    const char *emsg = NULL;
    if (rt_lt_make_pref(lt, &eng->fp8_pref, RT_FP8_LT_WORKSPACE_BYTES, RT_LT_RED_ALL) != CUBLAS_STATUS_SUCCESS ||
        rt_lt_make_pref(lt, &eng->fp8_no_ws_pref, 0u, 0u) != CUBLAS_STATUS_SUCCESS) {
        emsg = "failed creating cuBLASLt preferences";
        goto fail;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    emsg = "built without generated PTX overlay";
    goto fail;
#else
    const char *ptx = eng->has_hw_fp8 ? RT_FP8_AUX_SM89_PTX : RT_FP8_AUX_SM80_PTX;
    if ((st->cu.cuModuleLoadDataEx(&eng->aux_mod, ptx, 0, NULL, NULL) != CUDA_SUCCESS || !eng->aux_mod) &&
        (!eng->has_hw_fp8 ||
         st->cu.cuModuleLoadDataEx(&eng->aux_mod, RT_FP8_AUX_SM80_PTX, 0, NULL, NULL) != CUDA_SUCCESS ||
         !eng->aux_mod)) {
        emsg = "failed loading auxiliary PTX";
        goto fail;
    }
    #define F8_F(f, n) {offsetof(RtFp8LtEngine, f), "alien_fp8_" n}
    static const struct { size_t off; const char *name; } fns[6] = {
        F8_F(fn_transpose_u8, "transpose_u8"), F8_F(fn_dequant_f32, "dequant_to_f32"),
        F8_F(fn_quant_bf16_vec, "quant_bf16_vec"), F8_F(fn_res_rmsnorm_bf16, "res_rmsnorm_bf16"),
        F8_F(fn_swiglu_bf16, "swiglu_bf16"), F8_F(fn_post_epilogue, "post_epilogue")};
    #undef F8_F
    for (int i = 0; i < 6; ++i) {
        if (st->cu.cuModuleGetFunction((CUfunction *)((uint8_t *)eng + fns[i].off), eng->aux_mod, fns[i].name) !=
            CUDA_SUCCESS) {
            emsg = "missing auxiliary PTX kernel entry";
            goto fail;
        }
    }
    if (eng->has_hw_fp8 && !st->cu.is_mock && st->cu.cuEventCreate && st->cu.cuEventElapsedTime) {
        (void)st->cu.cuEventCreate(&eng->ev_start, 0);
        (void)st->cu.cuEventCreate(&eng->ev_stop, 0);
    }
    eng->initialized = true;
    return true;
#endif
fail:
    if (errbuf && errsz && emsg) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: %s", emsg);
    rt_fp8_lt_engine_free(st, eng);
    return false;
}

static inline RtFp8ScratchNode *rt_fp8_alloc_scratch_node(RtState *st, size_t needed, char *errbuf, size_t errsz) {
    size_t cap = (size_t)fp8_as_scratch_cap((int64_t)needed);
    RtFp8ScratchNode *node = (RtFp8ScratchNode *)calloc(1, sizeof(*node));
    if (!node) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 scratch host OOM");
        return NULL;
    }
    CUresult cr = st->cu.cuMemAlloc_v2(&node->ptr, cap);
    if (cr != CUDA_SUCCESS || !node->ptr) {
        free(node);
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 scratch alloc (%zu B) failed: CUresult=%d", cap, (int)cr);
        return NULL;
    }
    st->cuda_allocs++;
    node->bytes = cap;
    return node;
}

static inline int64_t rt_fp8_cg_meta(void) {
    return (int64_t)((uint64_t)sizeof(RtCudaGraph) | ((uint64_t)offsetof(RtCudaGraph, in_use) << 32));
}

static inline int64_t rt_fp8_stream_index(const RtFp8PoolState *p, CUstream stream) {
    return fp8_as_find_u64(F8_IN(p->streams), sizeof(RtFp8StreamSlot), p->n_streams, (int64_t)(uintptr_t)stream);
}

/* STREAM_FREE hook (called after stream synchronization): detaches and releases the stream's
 * eager 32 MiB workspace and scratch so freed streams never exhaust the 32-slot table or leak. */
static inline void rt_fp8_lt_on_stream_free(RtState *st, RtFp8LtEngine *eng, CUstream stream) {
    if (!st || !eng || !eng->initialized) return;
    RtFp8PoolState *p = &eng->pool;
    if (!rt_lt_graphs_live(st) && !p->has_external_capture && eng->retired_scratch) {
        rt_fp8_free_scratch_list(st, eng->retired_scratch, true);
        eng->retired_scratch = NULL;
    }
    int64_t idx = rt_fp8_stream_index(p, stream);
    uint64_t gone[2] = {0, 0};
    if (idx < 0 || w8a_fp8_stream_detach(F8_IO(*p), idx, F8_IO(gone)) == 0) return;
    rt_fp8_release(st, (CUdeviceptr)gone[0], (RtFp8ScratchNode *)(uintptr_t)gone[1], true);
}

static inline RtFp8StreamSlot *rt_fp8_get_stream_slot(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                      bool capturing, char *errbuf, size_t errsz) {
    RtFp8PoolState *p = &eng->pool;
    int64_t idx = rt_fp8_stream_index(p, stream);
    if (idx >= 0) return &p->streams[idx];
    if (capturing) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt stream workspace cold during CUDA Graph capture; call warmup_stream first");
        return NULL;
    }
    if (p->n_streams >= RT_FP8_LT_MAX_STREAMS) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt stream table full (%d)", RT_FP8_LT_MAX_STREAMS);
        return NULL;
    }
    CUdeviceptr ws = 0;
    CUresult cr = st->cu.cuMemAlloc_v2(&ws, RT_FP8_LT_WORKSPACE_BYTES);
    if (cr != CUDA_SUCCESS || !ws) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt 32 MiB workspace alloc failed: CUresult=%d", (int)cr);
        return NULL;
    }
    st->cuda_allocs++;
    RtFp8StreamSlot *slot = &p->streams[p->n_streams++];
    *slot = (RtFp8StreamSlot){.stream = stream, .workspace = ws};
    return slot;
}

/* Guarantees private per-graph / per-external-capture scratch isolation: during capture, NEVER
 * returns eager slot->scratch (public graphs may replay asynchronously on any stream). */
static inline CUdeviceptr rt_fp8_ensure_scratch(RtState *st, RtFp8LtEngine *eng, RtFp8StreamSlot *slot,
                                                size_t needed, bool capturing, uint64_t ext_capture_id,
                                                char *errbuf, size_t errsz) {
    if (needed == 0) return 0;
    RtFp8PoolState *p = &eng->pool;
    int64_t rq[7] = {slot ? slot - p->streams : -1, (int64_t)needed,
                     capturing | (st->cu.is_capturing << 1) | (st->plan_own_capture << 2),
                     st->cu.capturing_gid, (int64_t)ext_capture_id};
    uint64_t out[2] = {0};
    int64_t rc = w8a_fp8_ensure_scratch_plan(F8_IO(*p), F8_IN(st->cgraphs), rt_fp8_cg_meta(), F8_IN(rq), F8_IO(out));
    if (rc == 1) return ((RtFp8ScratchNode *)(uintptr_t)out[0])->ptr;
    if (rc < 0) {
        if (errbuf && errsz) {
            const char *kind = rc == -1 ? "plan" : (rc == -3 ? "external CUDA Graph" : "CUDA Graph");
            snprintf(errbuf, errsz, "FP8 cuBLASLt %s scratch (%zu B) cold during capture; pre-warm stream", kind, needed);
        }
        return 0;
    }
    RtFp8ScratchNode *node = rt_fp8_alloc_scratch_node(st, needed, errbuf, errsz);
    if (!node) return 0;
    rq[5] = (int64_t)(uintptr_t)node;
    rq[6] = (int64_t)node->bytes;
    (void)w8a_fp8_ensure_scratch_plan(F8_IO(*p), F8_IN(st->cgraphs), rt_fp8_cg_meta(), F8_IN(rq), F8_IO(out));
    rt_fp8_free_scratch_list(st, (RtFp8ScratchNode *)(uintptr_t)out[0], true);
    return node->ptr;
}

static inline int rt_fp8_reclaim(RtState *st, RtFp8LtEngine *eng, int flags) {
    uint64_t gone[RT_MAX_CGRAPHS];
    int64_t r = w8a_fp8_reclaim_dead(F8_IO(eng->pool), F8_IN(st->cgraphs), rt_fp8_cg_meta(), flags, F8_IO(gone));
    for (int i = 0; i < (r & 65535); ++i) rt_fp8_free_scratch_list(st, (RtFp8ScratchNode *)(uintptr_t)gone[i], true);
    return (int)((r >> 16) & 65535);
}

static inline void rt_fp8_warm_graph_pool(RtState *st, RtFp8LtEngine *eng, bool capturing) {
    if (capturing) return;
    int need_ws = rt_fp8_reclaim(st, eng, 3);
    for (int64_t w = 0; w < need_ws && eng->pool.n_spare_graph_ws < RT_FP8_LT_GRAPH_RESERVES; ++w) {
        CUdeviceptr ptr = 0;
        if (st->cu.cuMemAlloc_v2(&ptr, RT_FP8_LT_WORKSPACE_BYTES) != CUDA_SUCCESS || !ptr) break;
        st->cuda_allocs++;
        eng->pool.spare_graph_ws[eng->pool.n_spare_graph_ws++] = ptr;
    }
}

static inline bool rt_fp8_warm_graph_scratch(RtState *st, RtFp8LtEngine *eng, size_t min_bytes,
                                             bool capturing, char *errbuf, size_t errsz) {
    if (capturing || min_bytes == 0) return true;
    (void)rt_fp8_reclaim(st, eng, 1);
    RtFp8PoolState *p = &eng->pool;
    int64_t mask = w8a_fp8_warm_scratch_mask(F8_IN(*p), (int64_t)min_bytes);
    for (int i = 0; i <= RT_FP8_LT_GRAPH_RESERVES; ++i) {
        if (!(mask & (1LL << i))) continue;
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        bool plan = i == RT_FP8_LT_GRAPH_RESERVES;
        RtFp8ScratchNode **slot = plan ? &p->plan_scratch : &p->spare_graph_scratch[i];
        RtFp8ScratchNode *old = plan || i < p->n_spare_graph_scratch ? *slot : NULL;
        if (plan && old && rt_lt_graphs_live(st)) {
            /* A live graph may still replay into the shared plan scratch. */
            old->prev = eng->retired_scratch;
            eng->retired_scratch = old;
        } else
            rt_fp8_free_scratch_list(st, old, true);
        *slot = fresh;
        *(plan ? &p->plan_sc_bytes : &p->spare_sc_bytes[i]) = fresh->bytes;
        if (!plan && i >= p->n_spare_graph_scratch) p->n_spare_graph_scratch = i + 1;
    }
    return true;
}

/* Pre-allocates the 32 MiB stream workspace, spare graph workspace pool, and optional eager +
 * per-graph spare scratch pools BEFORE CUDA Graph capture begins. Safe to call repeatedly. */
static inline bool rt_fp8_lt_engine_warmup_stream(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                  size_t min_scratch_bytes, char *errbuf, size_t errsz) {
    if ((!eng || !eng->initialized) && !rt_fp8_lt_engine_init(st, eng, errbuf, errsz)) return false;
    bool cap = rt_fp8_get_capture_state(st, eng, stream, NULL);
    RtFp8StreamSlot *slot = rt_fp8_get_stream_slot(st, eng, stream, cap, errbuf, errsz);
    if (!slot) return false;
    if (min_scratch_bytes > 0 && (!rt_fp8_ensure_scratch(st, eng, slot, min_scratch_bytes, cap, 0, errbuf, errsz) ||
                                  !rt_fp8_warm_graph_scratch(st, eng, min_scratch_bytes, cap, errbuf, errsz)))
        return false;
    rt_fp8_warm_graph_pool(st, eng, cap);
    return true;
}

static inline CUdeviceptr rt_fp8_pick_workspace(RtState *st, RtFp8LtEngine *eng, RtFp8StreamSlot *slot,
                                                bool capturing, uint64_t ext_capture_id) {
    int64_t rq[6] = {slot ? (int64_t)slot->workspace : 0, st->cublaslt ? (int64_t)st->cublaslt->plan_ws : 0,
                     capturing | (st->cu.is_capturing << 1) | (st->plan_own_capture << 2),
                     st->cu.capturing_gid, (int64_t)ext_capture_id};
    return (CUdeviceptr)w8a_fp8_pick_workspace(F8_IO(eng->pool), F8_IN(st->cgraphs), rt_fp8_cg_meta(), F8_IN(rq));
}

static inline RtFp8CacheEntry *rt_fp8_cache_lookup_or_prepare(RtState *st, RtFp8LtEngine *eng,
                                                              const RtFp8CacheKey *key) {
    struct RtCublasLt *lt = st->cublaslt;
    RtFp8CacheMeta cm = {.stride = sizeof(RtFp8CacheEntry), .used_off = offsetof(RtFp8CacheEntry, used),
                         .key_off = offsetof(RtFp8CacheEntry, key), .cap = RT_FP8_LT_CACHE_SIZE, .key = *key};
    int64_t sl = fp8_as_cache_lookup(F8_IN(eng->cache), F8_IO(eng->cache_ht), F8_IO(cm));
    if (sl < 0 || sl >= RT_FP8_LT_CACHE_SIZE) return NULL;
    RtFp8CacheEntry *lru = &eng->cache[sl];
    if (cm.is_hit) {
        lru->used = ++eng->cache_clock;
        eng->cache_hits++;
        return lru;
    }
    eng->cache_misses++;
    rt_fp8_cache_entry_destroy(lt, lru);

    RtFp8CacheEntry f = {.key = *key};
    f.valid = rt_fp8_apply_desc_plan(lt, key, &f.op, &f.la, &f.lb, &f.lc, &f.ld, false) &&
              rt_fp8_select_heur(lt, eng->fp8_pref, eng->fp8_no_ws_pref, f.op, f.la, f.lb, f.lc, f.ld,
                                 RT_FP8_LT_WORKSPACE_BYTES, &f.algo, &f.ws_bytes, &f.no_ws_algo, &f.has_no_ws);
    if (!f.valid) {
        /* Cache the rejection under its key so a refused shape is not queried again. */
        rt_fp8_cache_entry_destroy(lt, &f);
        f.key = *key;
    }
    f.det_algo = f.algo;
    f.det_ws_bytes = f.ws_bytes;
    f.used = ++eng->cache_clock;
    *lru = f;
    return lru;
}

/* Kernel parameters stay at the driver boundary. Grid and block geometry are a single leaf plan. */
static inline bool rt_fp8_aux(RtState *st, CUfunction fn, CUstream stream, RtFp8AuxReq rq, void **args,
                              const char *name, char *ec, char *eb, size_t ez) {
    RtFp8AuxOut g = {0};
    CUresult cr = (CUresult)1; /* CUDA_ERROR_INVALID_VALUE: the leaf rejects an empty grid before the driver. */
    if (!fp8_as_aux_grid(F8_IN(rq), F8_IO(g)))
        cr = st->cu.cuLaunchKernel(fn, g.gx, g.gy, 1, g.bx, g.by, 1, 0, stream, args, NULL);
    if (cr == CUDA_SUCCESS) return true;
    rt_cgraph_mark_failed(st);
    return rt_op_errf(ec, eb, ez, "ERR_CUDA", "%s launch failed: CUresult=%d", name, (int)cr);
}

static inline bool rt_fp8_launch_transpose(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr src,
                                           CUdeviceptr dst, int64_t rows, int64_t cols, char *ec, char *eb, size_t ez) {
    void *args[] = {&src, &dst, &rows, &cols};
    RtFp8AuxReq rq = {.op = 1, .d0 = rows, .d1 = cols};
    if (!rt_fp8_aux(st, eng->fn_transpose_u8, stream, rq, args, "alien_fp8_transpose_u8", ec, eb, ez)) return false;
    eng->calls_transposes++;
    return true;
}

static inline bool rt_fp8_launch_dequant_f32(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr src,
                                             CUdeviceptr dst, int64_t n, int is_e5m2, char *ec, char *eb, size_t ez) {
    uint32_t e5 = is_e5m2 != 0;
    void *args[] = {&src, &dst, &n, &e5};
    RtFp8AuxReq rq = {.op = 2, .d0 = n};
    return rt_fp8_aux(st, eng->fn_dequant_f32, stream, rq, args, "alien_fp8_dequant_to_f32", ec, eb, ez);
}

static inline bool rt_fp8_launch_quant_bf16_vec(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr src,
                                                CUdeviceptr dst, CUdeviceptr scale, int64_t n, char *ec, char *eb, size_t ez) {
    void *args[] = {&src, &dst, &scale, &n};
    RtFp8AuxReq rq = {.op = 3, .d0 = n, .p0 = (int64_t)src, .p1 = (int64_t)dst,
                      .flags = eng->cc_major > 8 || (eng->cc_major == 8 && eng->cc_minor >= 9)};
    return rt_fp8_aux(st, eng->fn_quant_bf16_vec, stream, rq, args, "alien_fp8_quant_bf16_vec", ec, eb, ez);
}

static inline bool rt_fp8_launch_res_rmsnorm_bf16(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr x,
    CUdeviceptr r, CUdeviceptr w, CUdeviceptr xsum, CUdeviceptr y, int64_t rows, int64_t cols, float eps,
    char *ec, char *eb, size_t ez) {
    void *args[] = {&x, &r, &w, &xsum, &y, &rows, &cols, &eps};
    RtFp8AuxReq rq = {.op = 4, .d0 = rows};
    if (!rt_fp8_aux(st, eng->fn_res_rmsnorm_bf16, stream, rq, args, "alien_fp8_res_rmsnorm_bf16", ec, eb, ez)) return false;
    st->cuda_launches++;
    return true;
}

static inline bool rt_fp8_launch_swiglu_bf16(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr gate,
    CUdeviceptr up, CUdeviceptr y, int64_t rows, int64_t cols, int64_t ld, char *ec, char *eb, size_t ez) {
    void *args[] = {&gate, &up, &y, &rows, &cols, &ld};
    RtFp8AuxReq rq = {5, rows, cols, ld, (int64_t)gate, (int64_t)up, (int64_t)y, eng->has_hw_fp8};
    if (!rt_fp8_aux(st, eng->fn_swiglu_bf16, stream, rq, args, "alien_fp8_swiglu_bf16", ec, eb, ez)) return false;
    st->cuda_launches++;
    return true;
}

static inline bool rt_fp8_launch_post_flags(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr in_p,
                                            const RtFp8GemmDesc *desc, uint32_t flags, bool do_amax_d, char *ec,
                                            char *eb, size_t ez) {
    if (do_amax_d && desc->amax_d_ptr) {
        if (!eng->fn_memset_d32_async) {
            rt_cgraph_mark_failed(st);
            return rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuMemsetD32Async unavailable for amax_d initialization");
        }
        CUresult mr = eng->fn_memset_d32_async(desc->amax_d_ptr, 0u, 1, stream);
        if (mr != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            return rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuMemsetD32Async(amax_d) failed: CUresult=%d", (int)mr);
        }
    }
    RtFp8GemmDesc d = *desc;
    void *args[] = {&in_p, &d.c_ptr, &d.d_ptr, &d.bias_ptr, &d.scale_a_ptr, &d.scale_b_ptr, &d.scale_c_ptr,
                    &d.scale_d_ptr, &d.amax_d_ptr, &d.row_amax_d_ptr, &d.m, &d.n, &flags, &d.alpha, &d.beta};
    RtFp8AuxReq rq = {.op = 6, .d0 = d.m};
    return rt_fp8_aux(st, eng->fn_post_epilogue, stream, rq, args, "alien_fp8_post_epilogue", ec, eb, ez);
}

static inline bool rt_fp8_launch_post_epilogue(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr in_p,
                                               RtFp8Dtype in_dt, const RtFp8GemmDesc *desc, bool apply_bias,
                                               bool apply_ab, bool write_d, RtFp8Epilogue post_epi, bool do_amax_d,
                                               bool do_row_amax_d, char *ec, char *eb, size_t ez) {
    RtFp8PostReq rq = {(int64_t)in_dt, (int64_t)desc->d_dtype, (int64_t)desc->bias_dtype, (int64_t)post_epi,
                       (int64_t)desc->scale_mode, apply_bias ? 1 : 0, apply_ab ? 1 : 0, write_d ? 1 : 0,
                       desc->scale_a_ptr ? 1 : 0, desc->scale_b_ptr ? 1 : 0, desc->scale_c_ptr ? 1 : 0,
                       desc->scale_d_ptr ? 1 : 0, (do_amax_d && desc->amax_d_ptr) ? 1 : 0,
                       ((do_row_amax_d && desc->row_amax_d_ptr) ? 1 : 0) |
                           ((desc->c_ptr && desc->beta != 0.0f) ? 2 : 0)};
    uint32_t flags = (uint32_t)fp8_as_post_epi_flags(F8_IN(rq));
    return rt_fp8_launch_post_flags(st, eng, stream, in_p, desc, flags, do_amax_d, ec, eb, ez);
}

/* Bound once per search. Timed candidates write only to the temporary D, never the caller's C/D. */
typedef struct {
    RtState *st;
    RtFp8LtEngine *eng;
    const RtFp8CacheEntry *hit;
    CUstream stream;
    const void *a, *b, *c;
    void *d, *ws;
    float alpha;
    RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX];
} RtFp8Trial;

/* Zero reps is one untimed warmup. The device event reports milliseconds as binary32. */
static inline bool rt_fp8_sample(const RtFp8Trial *t, int i, int reps, float *out) {
    CudaApi *cu = &t->st->cu;
    struct RtCublasLt *lt = t->st->cublaslt;
    const RtFp8CacheEntry *e = t->hit;
    const RtLtHeuristic *h = &t->hs[i];
    float beta = 0, ms = 0;
    if (reps && cu->cuEventRecord(t->eng->ev_start, t->stream) != CUDA_SUCCESS) return false;
    for (int r = 0; r < (reps ? reps : 1); ++r)
        if (lt->matmul(lt->handle, e->op, &t->alpha, t->a, e->la, t->b, e->lb, &beta, t->c, e->lc, t->d, e->ld,
                       &h->algo, h->workspace_size ? t->ws : NULL, h->workspace_size, t->stream) != CUBLAS_STATUS_SUCCESS)
            return false;
    if (!reps) return true;
    if (cu->cuEventRecord(t->eng->ev_stop, t->stream) != CUDA_SUCCESS || cu->cuEventSynchronize(t->eng->ev_stop) != CUDA_SUCCESS ||
        cu->cuEventElapsedTime(&ms, t->eng->ev_start, t->eng->ev_stop) != CUDA_SUCCESS || !isfinite(ms) || ms <= 0) return false;
    *out = ms / (float)reps;
    return true;
}

static inline uint32_t rt_fp8_bits(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

/* Keep the first heuristic unless the finalist clears the noise floor on fresh samples. */
static inline int rt_fp8_final(const RtFp8Trial *t, RtFp8TopK *top, int n, int first, int reps) {
    n = (int)fp8_as_top4_ensure(F8_IO(*top), n, first);
    uint32_t meds[4] = {0};
    for (int k = 0; k < n; ++k) {
        int i = top->idx[k];
        float ms[3];
        if (i < 0 || !rt_fp8_sample(t, i, 0, NULL)) continue;
        int r = 0;
        while (r < 3 && rt_fp8_sample(t, i, reps, &ms[r])) ++r;
        if (r == 3) meds[k] = (uint32_t)fp8_as_median3_u32(rt_fp8_bits(ms[0]), rt_fp8_bits(ms[1]), rt_fp8_bits(ms[2]));
    }
    int64_t sel[3] = {first, 0x7149F2CA, 0x7149F2CA};
    (void)w11_fk_fp8_tune_select(F8_IN(top->idx), F8_IN(meds), n, first, F8_IO(sel));
    float best, base;
    memcpy(&best, &sel[1], 4);
    memcpy(&base, &sel[2], 4);
    return base < 1e29f && !(best < base * 0.996f) ? first : (int)sel[0];
}

/* The head-to-head leaf schedules and records two A-B-B-A rounds. Never score a partial round. */
static inline float rt_fp8_duel(const RtFp8Trial *t, int base, int i, int reps, uint64_t deadline) {
    float a[4], b[4];
    for (int s = 0; s < 8; ++s) {
        int idx = (int)w8a_fp8_tune_h2h_step(s / 4, s % 4, base, i, -1, F8_IO(a), F8_IO(b));
        float ms;
        if (rt_lt_monotonic_ns() > deadline || !rt_fp8_sample(t, idx, reps, &ms) || rt_lt_monotonic_ns() > deadline)
            return 0;
        (void)w8a_fp8_tune_h2h_step(s / 4, s % 4, base, i, rt_fp8_bits(ms), F8_IO(a), F8_IO(b));
    }
    (void)fp8_as_sort4_u32(F8_IO(a));
    (void)fp8_as_sort4_u32(F8_IO(b));
    return (a[1] + a[2]) / (b[1] + b[2]);
}

static inline int rt_fp8_search(const RtFp8Trial *t, const RtFp8TunePlan *tp, int cnt) {
    struct { int64_t first, count; uint8_t ids[64]; } trials;
    int n = (int)w8a_fp8_tune_collect(F8_IN(t->hs), cnt, tp->lim_cnt, t->ws != NULL, RT_FP8_LT_WORKSPACE_BYTES, F8_IO(trials));
    int first = (int)trials.first, best = -1, nt = 0;
    if (first < 0) return -1;
    uint64_t deadline = rt_lt_monotonic_ns() + RT_FP8_LT_TUNE_BUDGET_NS;
    RtFp8TopK top = {0};
    for (int r = 0; r < tp->prewarm; ++r) (void)rt_fp8_sample(t, first, 0, NULL);
    if (tp->prewarm) (void)t->st->cu.cuStreamSynchronize(t->stream);
    float baseline = 1e30f;
    for (int k = 0; k < n; ++k) {
        int i = trials.ids[k];
        float ms;
        if (i > first && rt_lt_monotonic_ns() > deadline) break;
        if (!rt_fp8_sample(t, i, 0, NULL) || !rt_fp8_sample(t, i, tp->probe_rep, &ms)) continue;
        if (tp->is_large && i > first && rt_lt_monotonic_ns() > deadline) break;
        if (i == first) {
            baseline = ms;
            best = first;
        }
        nt = (int)fp8_as_topk_insert(F8_IO(top), nt | ((tp->is_large ? 3 : 4) << 8), i, rt_fp8_bits(ms));
    }
    if (!tp->is_large) return rt_fp8_final(t, &top, nt, first, tp->final_rep);
    float head;
    memcpy(&head, top.ms, 4);
    if (!nt || top.idx[0] == first || (baseline < 1e29f && !(head < baseline * 0.997f))) return best;
    int base = baseline >= 1e29f ? top.idx[0] : first;
    best = base;
    float gain = 1.020f;
    for (int k = 0; k < nt; ++k) {
        int i = top.idx[k];
        if (i == base || rt_lt_monotonic_ns() > deadline) continue;
        float g = rt_fp8_duel(t, base, i, tp->n_rep_h2h, deadline);
        if (g > gain) {
            gain = g;
            best = i;
        }
    }
    return best;
}

/* Only called on an eager nondeterministic cache miss or an untuned hit. */
static inline void rt_fp8_tune_entry(RtState *st, RtFp8LtEngine *eng, CUstream stream, RtFp8StreamSlot *slot,
                                     RtFp8CacheEntry *hit, CUdeviceptr a, CUdeviceptr b, float alpha) {
    hit->tuned = true;
    int64_t fl = eng->has_hw_fp8 | (st->cu.is_mock ? 2 : 0) | (hit->key.has_amax_d ? 4 : 0) |
                 (eng->ev_start ? 8 : 0) | (eng->ev_stop ? 16 : 0) | (st->cu.cuEventRecord ? 32 : 0) |
                 (st->cu.cuEventSynchronize ? 64 : 0) | (st->cu.cuEventElapsedTime ? 128 : 0);
    const char *opt = getenv("ALIEN_ML_FP8_LT_AUTOTUNE");
    RtFp8TunePlan tp;
    const RtFp8CacheKey *key = &hit->key;
    if (!w11_fk_fp8_tune_gate(fl, F8_OPT(opt)) || !fp8_as_tune_plan(key->m, key->n, key->k, key->d_cu_dt, F8_IO(tp))) return;
    struct RtCublasLt *lt = st->cublaslt;
    RtFp8Trial t;
    int cnt = 0;
    if (lt->heuristic(lt->handle, hit->op, hit->la, hit->lb, hit->lc, hit->ld, eng->fp8_pref,
                      RT_FP8_LT_HEURISTIC_MAX, t.hs, &cnt) != CUBLAS_STATUS_SUCCESS || cnt <= 1) return;
    CUdeviceptr d = 0;
    if (st->cu.cuMemAlloc_v2(&d, (size_t)tp.tune_bytes) != CUDA_SUCCESS || !d) return;
    t.st = st;
    t.eng = eng;
    t.hit = hit;
    t.stream = stream;
    t.a = (const void *)(uintptr_t)a;
    t.b = (const void *)(uintptr_t)b;
    t.d = (void *)(uintptr_t)d;
    t.c = key->c_cu_dt == key->d_cu_dt ? t.d : NULL;
    t.ws = slot ? (void *)(uintptr_t)slot->workspace : NULL;
    t.alpha = alpha;
    int best = rt_fp8_search(&t, &tp, cnt);
    if (best >= 0) {
        hit->algo = t.hs[best].algo;
        hit->ws_bytes = t.hs[best].workspace_size;
    }
    (void)st->cu.cuStreamSynchronize(stream);
    (void)st->cu.cuMemFree_v2(d);
}

static inline bool rt_fp8_bind_and_run_lt(RtState *st, RtFp8LtEngine *eng, CUstream stream, RtFp8StreamSlot *slot,
    bool capturing, uint64_t ext_capture_id, RtFp8CacheEntry *hit, CUdeviceptr a, CUdeviceptr b,
    const RtFp8Operands *args, char *ec, char *eb, size_t ez) {
    struct RtCublasLt *lt = st->cublaslt;
    RtLtDescAttr attrs[6];
    int64_t n = w8a_fp8_bind_attrs_plan(F8_IN(hit->key), F8_IN(args->bindings), F8_IO(attrs));
    for (int64_t i = 0; i < n; ++i) {
        void *p = (void *)(uintptr_t)attrs[i].val;
        if (lt->op_set(hit->op, (RtLtOpAttr)attrs[i].attr, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            return rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind attr=%u failed", attrs[i].attr);
        }
    }
    if (!capturing && !hit->tuned && !st->deterministic) rt_fp8_tune_entry(st, eng, stream, slot, hit, a, b, args->alpha);
    size_t want = st->deterministic ? hit->det_ws_bytes : hit->ws_bytes;
    CUdeviceptr ws = want ? rt_fp8_pick_workspace(st, eng, slot, capturing, ext_capture_id) : 0;
    int64_t ep[3];
    int flags = st->deterministic | (hit->has_no_ws << 1) | ((ws != 0) << 2) | ((args->beta != 0) << 3) |
                ((hit->key.c_cu_dt == hit->key.d_cu_dt) << 4);
    if (!w8a_fp8_exec_algo_plan(flags, hit->ws_bytes, hit->det_ws_bytes, F8_IO(ep))) {
        rt_cgraph_mark_failed(st);
        return rt_fp8_set_err(ec, eb, ez, capturing ? "ERR_CAPTURE" : "ERR_CUDA", "cuBLASLt FP8 workspace unavailable");
    }
    const RtLtAlgo *algos[] = {&hit->algo, &hit->det_algo, &hit->no_ws_algo};
    CUdeviceptr inputs[] = {args->c, args->d, 0};
    cublasStatus_t s = lt->matmul(lt->handle, hit->op, &args->alpha, (const void *)(uintptr_t)a, hit->la,
        (const void *)(uintptr_t)b, hit->lb, &args->beta, (const void *)(uintptr_t)inputs[ep[2]], hit->lc,
        (void *)(uintptr_t)args->d, hit->ld, algos[ep[0]], (void *)(uintptr_t)ws, (size_t)ep[1], stream);
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        return rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuBLASLt FP8 matmul failed: status=%d", (int)s);
    }
    st->cublas_calls++;
    return true;
}

/* Full validation + dispatch for FP8 GEMM:
 *   D[M, N] = act(alpha * scale(op(A) @ op(B)) + beta * C + bias[N]) * d_scale_inv
 * plus optional amax_d[1] and per-row row_amax_d[M]. */
static inline CUresult rt_cuda_sm90a_dense_fp8_gemm(
    RtState *st, CUdeviceptr a_ptr, CUdeviceptr b_ptr, CUdeviceptr d_ptr,
    CUdeviceptr sc_a_ptr, CUdeviceptr sc_b_ptr, int64_t M, int64_t N, int64_t K, float alpha);

static inline bool rt_fp8_alloc_prep_nt(RtState *st, RtFp8LtEngine *eng, CUstream stream, RtFp8StreamSlot *slot,
                                        const RtFp8GemmDesc *desc, const RtFp8PlanOut *po, int pid, uint64_t pp[4],
                                        bool capturing, uint64_t ext_cid, CUdeviceptr *scr_out, CUdeviceptr *a_nt,
                                        CUdeviceptr *b_nt, char *ec, char *eb, size_t ez) {
    if (!w8a_fp8_path_plan(F8_IN(*po), pid, 0, (uint8_t *)pp, 32))
        return rt_fp8_set_err(ec, eb, ez, "OVERFLOW",
                              pid == 2 ? "FP8 fallback scratch size overflow" : "FP8 scratch byte size overflow");
    size_t scr_bytes = (size_t)pp[0];
    CUdeviceptr scr = scr_bytes ? rt_fp8_ensure_scratch(st, eng, slot, scr_bytes, capturing, ext_cid, eb, ez) : 0;
    *scr_out = scr;
    if (scr_bytes && !scr) return rt_fp8_set_err(ec, NULL, 0, capturing ? "ERR_CAPTURE" : "ERR_CUDA", NULL);
    if (scr && !w8a_fp8_path_plan(F8_IN(*po), pid, (int64_t)scr, (uint8_t *)pp, 32))
        return rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch pointer overflow");
    *a_nt = po->need_tr_a ? scr : desc->a_ptr;
    *b_nt = po->need_tr_b ? scr + (CUdeviceptr)po->tr_a_bytes : desc->b_ptr;
    return (!po->need_tr_a || rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, *a_nt, desc->k, desc->m, ec, eb, ez)) &&
           (!po->need_tr_b || rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, *b_nt, desc->k, desc->n, ec, eb, ez));
}

static inline bool rt_fp8_lt_gemm_ex_cap(RtState *st, RtFp8LtEngine *eng, const RtFp8GemmDesc *desc,
                                         bool force_capturing, char *ec, char *eb, size_t ez) {
    if (!st || !eng || !desc) return rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "rt_fp8_lt_gemm_ex: NULL argument");
    if (!eng->initialized) {
        if (force_capturing || rt_fp8_driver_is_capturing(st))
            return rt_fp8_set_err(ec, eb, ez, "ERR_CAPTURE", "rt_fp8_lt_gemm_ex: engine uninitialized during capture");
        if (!rt_fp8_lt_engine_init(st, eng, eb, ez)) return rt_fp8_set_err(ec, NULL, 0, "ERR_CUDA", NULL);
    }
    int64_t efl = (eng->has_hw_fp8 ? 1 : 0) | (eng->has_native_outer_vec ? 2 : 0) | (st->deterministic ? 4 : 0) |
                  (st->cu.sm90a_wgmma ? 8 : 0);
    RtFp8PlanReq rq;
    RtFp8Dispatch run;
    const RtFp8PlanOut *po = &run.plan;
    run.plan.err_id = 0; /* The planner writes everything else that a successful plan reads. */
    if (!w8a_fp8_pack_plan_req(F8_IN(*desc), efl, F8_IO(rq)) || fp8_as_plan_gemm(F8_IN(rq), F8_IO(run))) {
        static const char *const msgs[16] = {
            "", "FP8 GEMM dimensions must be in [1, INT_MAX]", "FP8 GEMM inputs must be E4M3 or E5M2",
            "E5M2 x E5M2 is unsupported on FP8 tensor cores", "invalid FP8 GEMM output dtype",
            "invalid FP8 GEMM epilogue", "invalid FP8 GEMM scale_mode", "FP8 GEMM alpha and beta must be finite",
            "FP8 GEMM a_ptr/b_ptr/d_ptr must be non-NULL", "FP8 GEMM writable output must not alias another operand",
            "FP8 GEMM d_ptr misaligned for output dtype", "FP8 GEMM beta != 0 requires aligned non-NULL c_ptr",
            "FP8 GEMM bias requires aligned BF16/FP16/F32 bias_ptr",
            "ROWWISE scaling requires non-NULL scale_a_ptr[M] and scale_b_ptr[N]",
            "FP8 scale and amax pointers must be 4-byte aligned", "FP8 GEMM element count overflow"};
        static const char *const codes[4] = {"BAD_SHAPE", "BAD_DTYPE", "OVERFLOW", "BAD_ARGS"};
        int64_t pk = w11_fk_fp8_err_code_id(po->err_id);
        return rt_fp8_set_err(ec, eb, ez, codes[pk & 3], msgs[(pk >> 8) & 15]);
    }

    CUstream stream = st->cu.stream;
    uint64_t ext_cid = 0;
    bool capturing = rt_fp8_get_capture_state(st, eng, stream, &ext_cid) || force_capturing;
    RtFp8StreamSlot *slot = rt_fp8_get_stream_slot(st, eng, stream, capturing, eb, ez);
    if (!slot) return rt_fp8_set_err(ec, NULL, 0, capturing ? "ERR_CAPTURE" : "ERR_CUDA", NULL);
    rt_fp8_warm_graph_pool(st, eng, capturing);

    const RtFp8CacheKey *keys[] = {&po->ck_direct, &po->ck_hw_f32, &po->ck_f32};
    for (int i = 0; i < 3; ++i) {
        const RtFp8Attempt *step = &run.attempts[i];
        unsigned pid = step->path;
        if (pid >= 3) return rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch byte size overflow");
        RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, keys[pid]);
        if (!hit || !hit->valid) {
            if (pid == 2) break;
            continue;
        }
        uint64_t pp[4] = {0};
        CUdeviceptr scr = 0, a = 0, b = 0;
        if (!rt_fp8_alloc_prep_nt(st, eng, stream, slot, desc, po, pid, pp, capturing, ext_cid, &scr, &a, &b, ec, eb, ez))
            return false;
        if (step->dense) {
            CUresult gr = rt_cuda_sm90a_dense_fp8_gemm(st, a, b, desc->d_ptr, desc->scale_a_ptr, desc->scale_b_ptr,
                                                       desc->m, desc->n, desc->k, desc->alpha);
            if (gr == CUDA_SUCCESS) {
                st->cuda_launches++;
                return true;
            }
            if (capturing && gr != (CUresult)-1) {
                if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
                return rt_op_errf(ec, eb, ez, "ERR_CUDA", "sm90a dense FP8 GEMM launch failed during capture (%d)", (int)gr);
            }
        }
        if (pid == 2) {
            if (!rt_fp8_launch_dequant_f32(st, eng, stream, a, pp[1], po->mk, desc->a_dtype == RT_FP8_DT_E5M2, ec, eb, ez) ||
                !rt_fp8_launch_dequant_f32(st, eng, stream, b, pp[2], po->nk, desc->b_dtype == RT_FP8_DT_E5M2, ec, eb, ez))
                return false;
            a = pp[1];
            b = pp[2];
        }
        RtFp8Operands acc = {.c = pp[3], .d = pp[3], .alpha = 1.0f};
        const RtFp8Operands *op = pid ? &acc : &run.native;
        if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_cid, hit, b, a, op, ec, eb, ez)) return false;
        if (step->post && !rt_fp8_launch_post_flags(st, eng, stream, op->d, desc, step->flags, step->clear_amax, ec, eb, ez))
            return false;
        if (pid == 2) eng->calls_f32_fallback++;
        else if (step->post) eng->calls_native_lt_post++;
        else eng->calls_native_lt++;
        return true;
    }
    return rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt F32 fallback heuristic unavailable");
}

static inline bool rt_fp8_lt_gemm_ex(RtState *st, RtFp8LtEngine *eng, const RtFp8GemmDesc *desc,
                                     char *ec, char *eb, size_t ez) {
    return rt_fp8_lt_gemm_ex_cap(st, eng, desc, false, ec, eb, ez);
}

static inline bool rt_fp8_lt_probe_desc_abi(RtState *st, RtFp8LtEngine *eng, char *errbuf, size_t errsz) {
    if ((!eng || !eng->initialized) && !rt_fp8_lt_engine_init(st, eng, errbuf, errsz)) return false;
    struct RtCublasLt *lt = st->cublaslt;
    for (int p = 0; p < 3; ++p) {
        for (int di = 0; di < 5; ++di) {
            RtFp8CacheEntry e = {0};
            bool ok = w11_fk_fp8_probe_key(p, di, F8_IO(e.key)) &&
                      rt_fp8_apply_desc_plan(lt, &e.key, &e.op, &e.la, &e.lb, NULL, &e.ld, false);
            rt_fp8_cache_entry_destroy(lt, &e);
            if (!ok) {
                if (errbuf && errsz) snprintf(errbuf, errsz, "cuBLASLt FP8 ABI probe failed at pair=%d out=%d", p, di);
                return false;
            }
        }
    }
    return true;
}

#undef F8_IN
#undef F8_IO
#undef F8_OPT
#endif /* ALIEN_ML_RT_CUBLASLT_FP8_H */
