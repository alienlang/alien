/* AMPK Metal metadata, Section 8.4 qualification table, Step 4 prefix eligibility, Step 9 plan &
 * 9-term envelope validator, test hooks, and portable non-Apple Step 9/10 runtime hook layer
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.3, 7.3, 7.4, 7.11 and 8.4). Cold (-Os).
 * Pure scalar-int validators/scanners live in Freestanding Typed Alien-S (lib/ml_mobile/metal_native.aln).
 * Freestanding C11-clean (zero OS headers in freestanding builds, zero embedded MSL storage, and
 * empty translation unit on WebAssembly). */
#if defined(__wasm__)
typedef int ampk_metal_meta_wasm_unused;
#else

#include "ampk_rt_internal.h"

#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif

#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING)
#if !defined(__has_include) || (__has_include(<pthread.h>) && __has_include(<stdlib.h>))
#define AMPK_MTL_HOSTED 1
#include <pthread.h>
#include <stdlib.h>
#endif
#endif
#if defined(__APPLE__)
#if defined(__has_include) && __has_include(<TargetConditionals.h>)
#include <TargetConditionals.h>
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
#define MTL_HOOK_LOCK() mtl_hlock()
#define MTL_HOOK_UNLOCK() mtl_hunlock()
#else
#define MTL_HOOK_LOCK() ((void)0)
#define MTL_HOOK_UNLOCK() ((void)0)
#endif

typedef struct { uint64_t allowance, map_w, opt_margin; } mtl_budget_params;
typedef struct { int64_t first_idx, best_idx; uint32_t best_prof, match_cnt, seen_bits, pad; } mtl_lookup_st;
typedef struct {
    uint32_t eff_ctx, step_first_op, step_op_count, hd; uint64_t r4_size, r5_off, weights_size;
    uint32_t p_cap, heads, kvh, vocab; uint64_t dispatches, bindings, max_gx, wrapped; uint32_t nspans, pad2;
} mtl_plan_io;
typedef struct { uint64_t allowance, map_w; } mtl_lim_io;
enum {
    MTL_LK_DEV = 1, MTL_LK_OS = 2, MTL_LK_MSL = 4, MTL_LK_VALID = 8,
    MTL_LK_PAIR_COMPAT = 16, MTL_LK_ALLOW_NZ = 32, MTL_LK_STRICT_ONLY = 64, MTL_LK_FINALIZE = 128
};

/* Compile-time LP64 ABI & constant pins for metal_native.aln & ml_mobile_metal_native.aln. */
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "metal_native.aln assumes little-endian");
#endif
#define P(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
typedef ampk_budget_info P_BI; typedef mtl_plan_io P_IO; typedef ampk_mtl_op_args P_OA;
typedef ampk_mtl_e3_op_desc P_OD; typedef ampk_mtl_e6_logits_io P_L6; typedef ampk_metal_envelope P_EN;
typedef ampk_metal_plan_demand P_DM; typedef ampk_metal_open_stats P_ST; typedef ampk_mtl_e3_logits_in P_LI;
typedef ampk_mtl_e5_post_io P_P5; typedef ampk_metal_ftz_params P_FZ; typedef ampk_metal_qual_entry P_QE;
typedef ampk_mtl_e4_probe_pkt P_PK; typedef mtl_budget_params P_BP; typedef mtl_lookup_st P_LK;
_Static_assert(sizeof(void *) == 8u && sizeof(P_BI) == 88u && P(P_BI, total_bytes, 0u, 8u) &&
    P(P_BI, owned_bytes, 8u, 8u) && P(P_BI, measured_bytes, 16u, 8u) && P(P_BI, cgroup_bytes, 24u, 8u) &&
    P(P_BI, margin_bytes, 32u, 8u) && P(P_BI, slab_bytes, 40u, 8u) && P(P_BI, worker_stack_bytes, 48u, 8u) &&
    P(P_BI, mapped_weights_bytes, 56u, 8u) && P(P_BI, eff_ctx, 64u, 4u) && P(P_BI, eff_threads, 68u, 4u) &&
    P(P_BI, wasm_initial_extent, 72u, 8u) && P(P_BI, wasm_retained_bytes, 80u, 8u) && sizeof(P_IO) == 96u &&
    P(P_IO, eff_ctx, 0u, 4u) && P(P_IO, step_first_op, 4u, 4u) && P(P_IO, step_op_count, 8u, 4u) &&
    P(P_IO, hd, 12u, 4u) && P(P_IO, r4_size, 16u, 8u) && P(P_IO, r5_off, 24u, 8u) && P(P_IO, weights_size, 32u, 8u) &&
    P(P_IO, p_cap, 40u, 4u) && P(P_IO, heads, 44u, 4u) && P(P_IO, kvh, 48u, 4u) && P(P_IO, vocab, 52u, 4u) &&
    P(P_IO, dispatches, 56u, 8u) && P(P_IO, bindings, 64u, 8u) && P(P_IO, max_gx, 72u, 8u) &&
    P(P_IO, wrapped, 80u, 8u) && P(P_IO, nspans, 88u, 4u) && sizeof(P_OA) == 144u && P(P_OA, status_off, 0u, 8u) &&
    P(P_OA, in0_off, 8u, 8u) && P(P_OA, in1_off, 16u, 8u) && P(P_OA, out_off, 24u, 8u) && P(P_OA, wq_off, 32u, 8u) &&
    P(P_OA, ws_off, 40u, 8u) && P(P_OA, aux_off, 48u, 8u) && P(P_OA, kv_base_off, 56u, 8u) &&
    P(P_OA, kv_side_stride, 64u, 8u) && P(P_OA, kv_head_stride, 72u, 8u) && P(P_OA, in0_stride, 80u, 4u) &&
    P(P_OA, in1_stride, 84u, 4u) && P(P_OA, out_stride, 88u, 4u) && P(P_OA, op, 92u, 4u) && P(P_OA, flags, 96u, 4u) &&
    P(P_OA, n_rows, 100u, 4u) && P(P_OA, pos, 104u, 4u) && P(P_OA, dim0, 108u, 4u) && P(P_OA, dim1, 112u, 4u) &&
    P(P_OA, dim2, 116u, 4u) && P(P_OA, dt, 120u, 4u) && P(P_OA, layout, 124u, 4u) && P(P_OA, kv_row_bytes, 128u, 4u) &&
    P(P_OA, f0, 132u, 4u) && sizeof(P_OD) == 328u && P(P_OD, a, 0u, 144u) && P(P_OD, r2_off, 144u, 8u) &&
    P(P_OD, r3_off, 152u, 8u) && P(P_OD, r0_gpu_off, 160u, 8u) && P(P_OD, kv_layer_stride, 168u, 8u) &&
    P(P_OD, kv_side_stride, 176u, 8u) && P(P_OD, kv_head_stride, 184u, 8u) && P(P_OD, kv_row_bytes, 192u, 4u) &&
    P(P_OD, emb, 196u, 4u) && P(P_OD, heads, 200u, 4u) && P(P_OD, kvh, 204u, 4u) && P(P_OD, hd, 208u, 4u) &&
    P(P_OD, rope_mode, 212u, 4u) && P(P_OD, kv_fmt, 216u, 4u) && P(P_OD, pos, 220u, 4u) && P(P_OD, n_rows, 224u, 4u) &&
    P(P_OD, pad_m, 228u, 4u) && P(P_OD, pipe, 232u, 4u) && P(P_OD, gx, 236u, 4u) && P(P_OD, gy, 240u, 4u) &&
    P(P_OD, tx, 244u, 4u) && P(P_OD, w_sp, 248u, 4u) && P(P_OD, aux_sp, 252u, 4u) && P(P_OD, w_vid, 256u, 4u) &&
    P(P_OD, aux_vid, 260u, 4u) && P(P_OD, op64, 264u, 64u) && sizeof(P_L6) == 352u && P(P_L6, pair, 0u, 288u) &&
    P(P_L6, row_off, 288u, 8u) && P(P_L6, gpu_off, 296u, 8u) && P(P_L6, r4_off, 304u, 8u) &&
    P(P_L6, log_off, 312u, 8u) && P(P_L6, row_str, 320u, 4u) && P(P_L6, n, 324u, 4u) && P(P_L6, v1_vid, 328u, 4u) &&
    P(P_L6, nspans, 332u, 4u) && P(P_L6, w_sp_out, 336u, 4u) && P(P_L6, gx_out, 340u, 4u) && P(P_L6, pad0, 344u, 8u) &&
    sizeof(P_EN) == 48u && P(P_EN, max_P, 0u, 4u) && P(P_EN, max_dispatches, 4u, 4u) &&
    P(P_EN, max_bindings_per_cmd, 8u, 4u) && P(P_EN, max_grid_x, 12u, 4u) && P(P_EN, max_scratch_bytes, 16u, 8u) &&
    P(P_EN, max_spans, 24u, 4u) && P(P_EN, max_wrapped_bytes, 32u, 8u) && P(P_EN, max_pipelines, 40u, 4u) &&
    P(P_EN, max_vocab, 44u, 4u) && sizeof(P_DM) == 48u && P(P_DM, P, 0u, 4u) && P(P_DM, dispatches, 4u, 4u) &&
    P(P_DM, bindings_per_cmd, 8u, 4u) && P(P_DM, max_grid_x, 12u, 4u) && P(P_DM, scratch_bytes, 16u, 8u) &&
    P(P_DM, spans, 24u, 4u) && P(P_DM, wrapped_bytes, 32u, 8u) && P(P_DM, pipelines, 40u, 4u) &&
    P(P_DM, vocab, 44u, 4u) && sizeof(P_ST) == 104u && P(P_ST, active, 0u, 4u) && P(P_ST, profile, 4u, 4u) &&
    P(P_ST, fallback_reason, 8u, 4u) && P(P_ST, object_created, 12u, 4u) && P(P_ST, residual_bytes, 16u, 8u) &&
    P(P_ST, gpu_family, 32u, 32u) && P(P_ST, os_build, 64u, 32u) && P(P_ST, allowance_bytes, 96u, 8u) &&
    sizeof(P_LI) == 72u && P(P_LI, row_off, 0u, 8u) && P(P_LI, gpu_off, 8u, 8u) && P(P_LI, r4_off, 16u, 8u) &&
    P(P_LI, log_off, 24u, 8u) && P(P_LI, row_str, 32u, 4u) && P(P_LI, n, 36u, 4u) && P(P_LI, dt, 40u, 4u) &&
    P(P_LI, d0, 44u, 4u) && P(P_LI, d1, 48u, 4u) && P(P_LI, lay, 52u, 4u) && P(P_LI, wq, 56u, 8u) &&
    P(P_LI, ws, 64u, 8u) && sizeof(P_P5) == 40u && P(P_P5, fp0, 0u, 8u) && P(P_P5, fp1, 8u, 8u) &&
    P(P_P5, step_bytes, 16u, 8u) && P(P_P5, vocab, 24u, 4u) && P(P_P5, cached_valid, 28u, 4u) &&
    P(P_P5, cached_idx, 32u, 4u) && P(P_P5, pad, 36u, 4u) && sizeof(P_BP) == 24u && P(P_BP, allowance, 0u, 8u) &&
    P(P_BP, map_w, 8u, 8u) && P(P_BP, opt_margin, 16u, 8u) && sizeof(P_FZ) == 8u && P(P_FZ, input_daz, 0u, 1u) &&
    P(P_FZ, tininess_rule, 1u, 1u) && P(P_FZ, compare_daz, 2u, 1u) && P(P_FZ, daz_sign, 3u, 1u) &&
    P(P_FZ, ftz_sign, 4u, 1u) && sizeof(P_QE) == 120u && P(P_QE, allowance_bytes, 40u, 8u) &&
    P(P_QE, profile, 48u, 4u) && P(P_QE, highest_apple_gpu_family, 52u, 4u) && P(P_QE, ftz, 64u, 8u) &&
    P(P_QE, env, 72u, 48u) && sizeof(P_LK) == 32u && P(P_LK, first_idx, 0u, 8u) && P(P_LK, best_idx, 8u, 8u) &&
    P(P_LK, best_prof, 16u, 4u) && P(P_LK, match_cnt, 20u, 4u) && P(P_LK, seen_bits, 24u, 4u) &&
    sizeof(mtl_lim_io) == 16u && P(mtl_lim_io, allowance, 0u, 8u) && P(mtl_lim_io, map_w, 8u, 8u) &&
    sizeof(P_PK) == 160u && P(P_PK, a, 0u, 144u) && P(P_PK, pipe, 144u, 4u) && P(P_PK, gx, 148u, 4u) &&
    P(P_PK, tx, 152u, 4u) && P(ampk_mtl_gpu_ctrl, status, 0u, 4u) && P(ampk_mtl_gpu_ctrl, argmax_idx, 4u, 4u),
    "metal_native & ml_mobile_metal_native LP64 ABI pin");
#undef P

_Static_assert(
    AMPK_META_PREFIX_BYTES == 512u && AMPK_TENSORS_HEADER == 16u && AMPK_TENSOR_ENTRY == 64u &&
    AMPK_SPAN_ENTRY == 16u && AMPK_PLAN_HEADER == 16u && AMPK_PROGRAM_ENTRY == 16u &&
    AMPK_VIEW_ENTRY == 32u && AMPK_OP_ENTRY == 64u &&
    AMPK_MEMPLAN_HEADER == 16u && AMPK_BUFFER_ENTRY == 32u && AMPK_B_OFFSET == 8u &&
    AMPK_V_OFFSET == 8u && AMPK_V_STRIDE == 16u && AMPK_O_F32 == 56u && AMPK_LAYOUT_GGUF == 0 &&
    AMPK_A8_32_BYTES == 36u && AMPK_A8_256_BYTES == 276u &&
    AMPK_OPF_QUANT_A8_32 == 1u && AMPK_OPF_QUANT_A8_256 == 2u && AMPK_MTL_F_CHECK_FINITE == 65536u &&
    AMPK_MTL_PIPE_EMBED == 0 && AMPK_MTL_PIPE_NORM == 1 && AMPK_MTL_PIPE_HEAD_RMSNORM == 2 &&
    AMPK_MTL_PIPE_QUANT_A8 == 3 && AMPK_MTL_PIPE_MATMUL_DECODE == 4 && AMPK_MTL_PIPE_MATMUL_PREFILL == 5 &&
    AMPK_MTL_PIPE_ELEM == 6 && AMPK_MTL_PIPE_ROPE == 7 && AMPK_MTL_PIPE_KV_WRITE == 8 &&
    AMPK_MTL_PIPE_ATTN == 9 && AMPK_MTL_PIPE_ARGMAX == 10 &&
    AMPK_DT_F32 == 0 && AMPK_DT_F16 == 1 && AMPK_ROPE_NORMAL == 1 && AMPK_ROPE_NEOX == 2 &&
    AMPK_FTZ_TINY_BEFORE_ROUNDING == 0 && AMPK_MTL_PROF_NONE == 0 &&
    AMPK_KIND_TEXT == 1 && AMPK_M_MODEL_KIND == 0u && AMPK_M_EMBED == 44u && AMPK_M_HEADS == 52u &&
    AMPK_M_KV_HEADS == 56u && AMPK_M_HEAD_DIM == 60u && AMPK_M_VOCAB == 64u && AMPK_M_P == 72u &&
    AMPK_M_KV_FORMAT == 76u && AMPK_M_ROPE_MODE == 80u && AMPK_OK == 0 && AMPK_ERR_BACKEND == 8 &&
    AMPK_P_PROGRAMS == 0u && AMPK_P_OPS == 4u && AMPK_P_VIEWS == 8u &&
    AMPK_V_TARGET == 0u && AMPK_V_ROWS == 24u && AMPK_VIEW_TENSOR == 0x80000000u &&
    AMPK_O_OPCODE == 0u && AMPK_O_FLAGS == 2u && AMPK_O_VIEWS == 8u && AMPK_O_INTS == 32u &&
    AMPK_OPF_BIAS == 4u && AMPK_OPF_FUSED_ROPE == 8u &&
    AMPK_OP_EMBED == 1 && AMPK_OP_RMSNORM == 2 && AMPK_OP_LAYERNORM == 3 && AMPK_OP_HEAD_RMSNORM == 4 &&
    AMPK_OP_QUANT_A8 == 5 && AMPK_OP_MATMUL == 6 && AMPK_OP_ADD == 7 && AMPK_OP_MUL == 8 &&
    AMPK_OP_SILU == 9 && AMPK_OP_SWIGLU == 10 && AMPK_OP_GELU == 11 && AMPK_OP_POS_EMBED == 17 &&
    AMPK_OP_ROPE == 18 && AMPK_OP_KV_WRITE == 19 && AMPK_OP_ATTN == 20 && AMPK_OP_LOGITS == 21 &&
    AMPK_DT_Q4_0 == 2 && AMPK_DT_Q8_0 == 8 && AMPK_DT_Q4_K == 12 && AMPK_DT_Q6_K == 14 &&
    ((1u << AMPK_DT_Q4_0) | (1u << AMPK_DT_Q8_0) | (1u << AMPK_DT_Q4_K) | (1u << AMPK_DT_Q6_K)) == 20740u &&
    AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT == 2 && AMPK_FTZ_SIGN_NA == 0 &&
    AMPK_FTZ_SIGN_SIGNED == 1 && AMPK_FTZ_SIGN_PLUS_ZERO == 2 &&
    AMPK_MTL_FAMILY_APPLE1 == 1001 && AMPK_MTL_PROF_STRICT == 1 && AMPK_MTL_PROF_FTZ_V1 == 2 &&
    AMPK_MTL_MAX_REDUCTION == 1048576u && AMPK_MTL_MAX_HEAD_DIM == 256u && AMPK_MTL_PIPELINE_COUNT == 12u &&
    AMPK_VALUE_LIMIT == 281474976710656ull && AMPK_MARGIN_FLOOR == 33554432ull &&
    MTL_LK_DEV == 1 && MTL_LK_OS == 2 && MTL_LK_MSL == 4 && MTL_LK_VALID == 8 &&
    MTL_LK_PAIR_COMPAT == 16 && MTL_LK_ALLOW_NZ == 32 && MTL_LK_STRICT_ONLY == 64 &&
    MTL_LK_FINALIZE == 128 &&
    AMPK_MTL_OK == 0 && AMPK_MTL_REJ_NOT_TEXT == 1 && AMPK_MTL_REJ_UNQUALIFIED_DEVICE == 3 &&
    AMPK_MTL_REJ_UNQUALIFIED_OS == 4 && AMPK_MTL_REJ_MSL_HASH == 5 && AMPK_MTL_REJ_NO_ALLOWANCE == 6 &&
    AMPK_MTL_REJ_UNSUPPORTED_OP == 8 && AMPK_MTL_REJ_MATRIX_DTYPE == 9 &&
    AMPK_MTL_REJ_REDUCTION_LEN == 10 && AMPK_MTL_REJ_ENV_P == 11 && AMPK_MTL_REJ_ENV_DISPATCHES == 12 &&
    AMPK_MTL_REJ_ENV_BINDINGS == 13 && AMPK_MTL_REJ_ENV_GRID == 14 && AMPK_MTL_REJ_ENV_SCRATCH == 15 &&
    AMPK_MTL_REJ_ENV_SPANS == 16 && AMPK_MTL_REJ_ENV_WRAPPED == 17 && AMPK_MTL_REJ_ENV_PIPELINES == 18 &&
    AMPK_MTL_REJ_ENV_VOCAB == 19 && AMPK_MTL_REJ_MAX_BUF_LEN == 21 && AMPK_MTL_REJ_FOOTPRINT == 27 &&
    AMPK_MTL_REJ_POLICY == 28 && AMPK_MTL_REJ_BAD_PROFILE == 29,
    "metal_native.aln format/enum/reason constant pin");

/* Freestanding Typed Alien-S leaves (metal_meta_native.o; ampk_mtl_init_check_bufs in ampk_metal.h). */
#define M_FN AMPK_INTERNAL int64_t
M_FN ampk_mtl_str_op(const void *a, int64_t al, const void *b, int64_t bl, int64_t mode);
M_FN ampk_mtl_str_copy(void *d, int64_t cap, const void *s, int64_t sl);
M_FN ampk_mtl_ftz_valid(const void *p, int64_t pl);
M_FN ampk_mtl_entry_valid(const void *d, int64_t dl, const void *e, int64_t el, int64_t m);
M_FN ampk_mtl_lookup_op(void *st, int64_t sl, int64_t idx, int64_t prof, int64_t fl);
M_FN ampk_mtl_prefix_budget(const void *c, int64_t cl, void *o, int64_t ol, const void *p, int64_t pl);
M_FN ampk_mtl_plan_meta(const void *m, int64_t ml, void *io, int64_t il);
M_FN ampk_mtl_plan_scan(const void *p, int64_t pl, const void *t, int64_t tl, void *io, int64_t il);
M_FN ampk_mtl_plan_env(const void *e, int64_t el, const void *io, int64_t il, void *d, int64_t dl);
#undef M_FN

static const ampk_metal_qual_entry g_builtin_qual_table[1] = {{0}};
static ampk_metal_test_env g_test_env;
static uint64_t g_test_max_buf = 0u;
static uint32_t g_test_cmd_err_mask = 0u;
static int g_test_cmd_err_oneshot = 0;
static ampk_metal_create_cb_fn g_test_create_cb = NULL;
static ampk_metal_footprint_hook_fn g_test_fp_hook = NULL;
static void *g_test_create_ctx = NULL, *g_test_fp_ctx = NULL;

MTL_NOINLINE int mtl_sop(const char *a, const char *b, int mode) {
    return (int)ampk_mtl_str_op(a, a ? 2147483647 : 0, b, b ? 2147483647 : 0, mode);
}
MTL_NOINLINE void mtl_str_copy(char *d, size_t cap, const char *s) {
    (void)ampk_mtl_str_copy(d, d ? (int64_t)cap : 0, s, s ? 2147483647 : 0);
}
int ampk_metal_ftz_params_valid(const ampk_metal_ftz_params *p) {
    return p ? (int)ampk_mtl_ftz_valid(p, (int64_t)sizeof(*p)) : 0;
}
int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e) {
    if (!e) return 0;
    int64_t m = ((e->os_build && e->os_build[0]) ? 1 : 0) | ((e->compile_opts_tag && e->compile_opts_tag[0]) ? 2 : 0) |
                ((e->mtl_device_name && e->mtl_device_name[0]) ? 4 : 0);
    return (int)ampk_mtl_entry_valid(e->device_model_prefix, e->device_model_prefix ? 2147483647 : 0,
                                     e, (int64_t)sizeof(*e), m);
}
static int mtl_pair_compatible(const ampk_metal_qual_entry *a, const ampk_metal_qual_entry *b) {
    return a->highest_apple_gpu_family == b->highest_apple_gpu_family && a->profile != b->profile &&
           mtl_sop(a->device_model_prefix, b->device_model_prefix, 0) &&
           mtl_sop(a->mtl_device_name, b->mtl_device_name, 0);
}

/* 4-phase MSD radix key byte for (msl_hash, os_build, compile_opts_tag, device_model_prefix). */
#if defined(__clang__)
static __attribute__((noinline, minsize))
#else
MTL_NOINLINE
#endif
uint32_t mtl_qual_radix_key(const ampk_metal_qual_entry *e, uint8_t fld, size_t d) {
    if (fld == 0u) return (uint32_t)((e->msl_hash >> (56u - 8u * (uint32_t)d)) & 0xFFu);
    return (uint32_t)(uint8_t)((fld == 1u ? e->os_build : fld == 2u ? e->compile_opts_tag : e->device_model_prefix)[d]);
}

typedef struct { size_t lo, hi, d; uint8_t fld; } mtl_rs_frame;

/* Linear-time O(total key bytes) qualification-table validator: sorts pointer array in place via
 * binary-midpoint 4-phase MSD radix partitioning (bounded stack <= 63), then scans adjacent pairs. */
#if defined(__clang__)
__attribute__((minsize))
#endif
int ampk_metal_qual_table_valid(const ampk_metal_qual_entry *tab, size_t cnt) {
    if (cnt == 0u) return 1;
    if (!tab) return 0;
    for (size_t i = 0u; i < cnt; i++) if (!ampk_metal_qual_entry_valid(&tab[i])) return 0;
    if (cnt < 2u) return 1;
    const ampk_metal_qual_entry *stk[64], **ord = stk;
    if (cnt > 64u) {
#if defined(AMPK_MTL_HOSTED)
        if (cnt > SIZE_MAX / sizeof(*ord) ||
            !(ord = (const ampk_metal_qual_entry **)malloc(cnt * sizeof(*ord)))) return 0;
#else
        return 0;
#endif
    }
    for (size_t i = 0u; i < cnt; i++) ord[i] = &tab[i];
    mtl_rs_frame rs[64];
    size_t sp = 0u, lo = 0u, hi = cnt, d = 0u;
    uint8_t fld = 0u;
    for (;;) {
        while (hi - lo > 1u) {
            uint32_t mn = mtl_qual_radix_key(ord[lo], fld, d), mx = mn;
            for (size_t i = lo + 1u; i < hi; i++) {
                uint32_t k = mtl_qual_radix_key(ord[i], fld, d);
                if (k < mn) mn = k;
                if (k > mx) mx = k;
            }
            if (mn == mx) {
                if ((fld == 0u && d < 7u) || (fld > 0u && mn != 0u)) { d++; continue; }
                if (fld < 3u) { fld++; d = 0u; continue; }
                break;
            }
            uint32_t mid = mn + ((mx - mn) >> 1);
            size_t i = lo, j = hi;
            while (i < j) {
                if (mtl_qual_radix_key(ord[i], fld, d) <= mid) i++;
                else { j--; const ampk_metal_qual_entry *t = ord[i]; ord[i] = ord[j]; ord[j] = t; }
            }
            /* Defer the larger half on rs[] and continue on the smaller half so active length halves
             * on every push (sp <= floor(log2(cnt)) <= 63 for all size_t cnt). */
            size_t lsz = i - lo, rsz = hi - i;
            if (lsz >= rsz) {
                if (lsz > 1u) rs[sp++] = (mtl_rs_frame){lo, i, d, fld};
                lo = i;
            } else {
                if (rsz > 1u) rs[sp++] = (mtl_rs_frame){i, hi, d, fld};
                hi = i;
            }
        }
        if (sp == 0u) break;
        lo = rs[--sp].lo; hi = rs[sp].hi; d = rs[sp].d; fld = rs[sp].fld;
    }
    int ok = 1;
    for (size_t i = 1u, run = 1u; i < cnt; i++) {
        const ampk_metal_qual_entry *p = ord[i - 1u], *c = ord[i];
        if (p->msl_hash != c->msl_hash || !mtl_sop(p->os_build, c->os_build, 0) ||
            !mtl_sop(p->compile_opts_tag, c->compile_opts_tag, 0)) { run = 1u; continue; }
        if (mtl_sop(p->device_model_prefix, c->device_model_prefix, 0)) {
            if (++run > 2u || !mtl_pair_compatible(p, c)) { ok = 0; break; }
        } else { run = 1u; if (mtl_sop(p->device_model_prefix, c->device_model_prefix, 2)) { ok = 0; break; } }
    }
#if defined(AMPK_MTL_HOSTED)
    if (ord != stk) free(ord);
#endif
    return ok;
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

const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *out_count) {
    if (out_count) *out_count = 0u;
    return g_builtin_qual_table;
}

#if defined(AMPK_MTL_HOSTED)
void ampk_metal_open_lock(void) { pthread_mutex_lock(&g_mtl_open_mu); }
void ampk_metal_open_unlock(void) { pthread_mutex_unlock(&g_mtl_open_mu); }
#else
void ampk_metal_open_lock(void) {}
void ampk_metal_open_unlock(void) {}
#endif

#define MTL_LOCKED(body) do { MTL_HOOK_LOCK(); body; MTL_HOOK_UNLOCK(); } while (0)
void ampk_metal_test_set_env_hook(const ampk_metal_test_env *e) {
    MTL_LOCKED(if (e && e->active) g_test_env = *e; else AMPK_MEMSET(&g_test_env, 0, sizeof(g_test_env)));
}
void ampk_metal_test_set_max_buf_hook(uint64_t sz) { MTL_LOCKED(g_test_max_buf = sz); }
void ampk_metal_test_set_cmd_err_hook(uint32_t m, int o) {
    MTL_LOCKED(g_test_cmd_err_mask = m; g_test_cmd_err_oneshot = o);
}
void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn cb, void *ctx) {
    MTL_LOCKED(g_test_create_cb = cb; g_test_create_ctx = ctx);
}
void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn fn, void *ctx) {
    MTL_LOCKED(g_test_fp_hook = fn; g_test_fp_ctx = ctx);
}
uint64_t ampk_metal_test_get_max_buf_hook(void) { uint64_t v; MTL_LOCKED(v = g_test_max_buf); return v; }
int ampk_metal_test_has_footprint_hook(void) { int h; MTL_LOCKED(h = g_test_fp_hook != NULL); return h; }
int ampk_metal_test_skip_msl_hash(void) {
    int sk; MTL_LOCKED(sk = g_test_env.active ? g_test_env.skip_msl_hash_check : 0); return sk;
}
int ampk_metal_test_consume_cmd_err(uint32_t target) {
    int hit;
    MTL_LOCKED(hit = (g_test_cmd_err_mask & target) != 0u;
               if (hit && g_test_cmd_err_oneshot) g_test_cmd_err_mask &= ~target);
    return hit;
}
void ampk_metal_test_notify_create(void) {
    ampk_metal_create_cb_fn cb; void *ctx;
    MTL_LOCKED(cb = g_test_create_cb; ctx = g_test_create_ctx);
    if (cb) cb(ctx);
}
int ampk_metal_test_measure_footprint(uint64_t *out_bytes) {
    ampk_metal_footprint_hook_fn fn; void *ctx;
    MTL_LOCKED(fn = g_test_fp_hook; ctx = g_test_fp_ctx);
    return (fn && out_bytes) ? fn(ctx, out_bytes) : 0;
}
int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name) {
    int hit;
    MTL_LOCKED(hit = g_test_env.active && g_test_env.has_live_device_mock;
               if (hit) {
                   if (out_fam) *out_fam = g_test_env.live_gpu_family;
                   if (out_name) *out_name = g_test_env.live_device_name;
               });
    return hit;
}

void ampk_metal_fill_stats(ampk_metal_open_stats *st, uint32_t active, uint32_t reason,
                           uint32_t obj_created, uint64_t residual, const ampk_metal_qual_entry *qe) {
    if (!st) return;
    uint64_t io[4] = {(uint64_t)active, (uint64_t)reason, (uint64_t)obj_created, residual};
    (void)ampk_mtl_e3_fill_stats_hdr(st, (int64_t)sizeof(*st), qe, qe ? (int64_t)sizeof(*qe) : 0, io, 32);
    if (qe) {
        mtl_str_copy(st->gpu_family, sizeof(st->gpu_family), qe->gpu_family);
        mtl_str_copy(st->os_build, sizeof(st->os_build), qe->os_build);
    }
}

int ampk_metal_open_stats_get(const ampk_model *m, ampk_metal_open_stats *out) {
    if (!m || !out) return AMPK_ERR_ARG;
    *out = m->metal_stats; return AMPK_OK;
}

/* Search qualification table (or single override entry) for (dev, os_b, MSL_XXH64) under policy, preferring STRICT. */
static const ampk_metal_qual_entry *lookup_qual_table(const ampk_metal_qual_entry *tab, size_t cnt, const char *dev,
                                                      const char *os_b, int skip_hash, uint32_t policy,
                                                      int is_ovr, uint32_t *out_reason) {
    mtl_lookup_st st = {-1, -1, 0u, 0u, 0u, 0u};
    int64_t pol_bit = (policy == AMPK_METAL_POLICY_STRICT_ONLY) ? MTL_LK_STRICT_ONLY : 0;
    for (size_t i = 0u; i < cnt; i++) {
        const ampk_metal_qual_entry *e = &tab[i];
        if (!is_ovr && !mtl_sop(e->device_model_prefix, dev, 1)) continue;
        int64_t fl = MTL_LK_DEV | pol_bit | (e->allowance_bytes ? MTL_LK_ALLOW_NZ : 0);
        if (is_ovr || mtl_sop(e->os_build, os_b, 0)) {
            fl |= MTL_LK_OS;
            if (skip_hash || (e->msl_hash == AMPK_METAL_MSL_XXH64 &&
                              ((is_ovr && !e->compile_opts_tag) ||
                               mtl_sop(e->compile_opts_tag, AMPK_MTL_COMPILE_TAG, 0)))) {
                fl |= MTL_LK_MSL;
                if (ampk_metal_qual_entry_valid(e)) {
                    fl |= MTL_LK_VALID;
                    if (st.first_idx >= 0 && mtl_pair_compatible(&tab[st.first_idx], e)) fl |= MTL_LK_PAIR_COMPAT;
                }
            }
        }
        int64_t rc = ampk_mtl_lookup_op(&st, (int64_t)sizeof(st), (int64_t)i, (int64_t)e->profile, fl);
        if (rc != 0) { *out_reason = (uint32_t)rc; return NULL; }
    }
    if (st.best_idx >= 0) { *out_reason = AMPK_MTL_OK; return &tab[st.best_idx]; }
    *out_reason = (uint32_t)ampk_mtl_lookup_op(&st, (int64_t)sizeof(st), 0, 0, MTL_LK_FINALIZE);
    return NULL;
}

/* Step 4 prefix-level eligibility and Metal budget computation (ZERO Metal framework calls). */
int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t wmode, int is_ios_on_mac,
                               const ampk_budget_info *cpu_bi, const ampk_open_opts *opts,
                               ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi, uint32_t *out_reason) {
    uint32_t reason = AMPK_MTL_REJ_NOT_TEXT;
    if (!pi || !pi->meta || !cpu_bi || !out_qe) goto rej;
    uint32_t policy = opts ? opts->metal_profile_policy : AMPK_METAL_POLICY_ANY;
    if (policy > AMPK_METAL_POLICY_STRICT_ONLY) { reason = AMPK_MTL_REJ_POLICY; goto rej; }
    if (ampk_meta32(pi, AMPK_M_MODEL_KIND) != AMPK_KIND_TEXT) goto rej;
    ampk_metal_test_env tenv;
    MTL_LOCKED(tenv = g_test_env);
    if (is_ios_on_mac || (tenv.active && tenv.is_ios_on_mac)) { reason = AMPK_MTL_REJ_IOS_ON_MAC; goto rej; }
    const ampk_metal_qual_entry *picked = NULL;
    if (tenv.active && tenv.has_override_entry) {
        picked = lookup_qual_table(&tenv.override_entry, 1u, NULL, NULL, tenv.skip_msl_hash_check, policy, 1, &reason);
    } else {
        char dev[64], osb[64]; dev[0] = osb[0] = '\0';
        if (tenv.active && (tenv.device_model || tenv.os_build)) {
            mtl_str_copy(dev, sizeof(dev), tenv.device_model); mtl_str_copy(osb, sizeof(osb), tenv.os_build);
        }
#if defined(__APPLE__)
        else mtl_probe_host_ids(dev, sizeof(dev), osb, sizeof(osb));
#endif
        size_t tcnt = 0u;
        const ampk_metal_qual_entry *tab = (tenv.active && tenv.custom_table)
                                               ? tenv.custom_table : ampk_metal_qual_table(&tcnt);
        if (tenv.active && tenv.custom_table) tcnt = tenv.custom_table_count;
        picked = lookup_qual_table(tab, tcnt, dev, osb, tenv.active && tenv.skip_msl_hash_check, policy, 0, &reason);
    }
    if (!picked) goto rej;
    mtl_budget_params bp = {picked->allowance_bytes, (wmode == AMPK_WEIGHTS_MAP) ? cpu_bi->mapped_weights_bytes : 0u,
                            opts ? opts->margin_bytes : 0u};
    if (!ampk_mtl_prefix_budget(cpu_bi, (int64_t)sizeof(*cpu_bi), out_metal_bi,
                                out_metal_bi ? (int64_t)sizeof(*out_metal_bi) : 0, &bp, (int64_t)sizeof(bp))) {
        reason = AMPK_MTL_REJ_BUDGET; goto rej;
    }
    *out_qe = *picked;
    if (out_reason) *out_reason = AMPK_MTL_OK;
    return 1;
rej:
    if (out_reason) *out_reason = reason;
    return 0;
}

/* Step 9 full-plan eligibility & 9-term envelope validator (ZERO Metal object creation). */
int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env,
                             ampk_metal_plan_demand *out_demand, uint32_t *out_reason) {
    if (out_demand) AMPK_MEMSET(out_demand, 0, sizeof(*out_demand));
    if (!m || !env || !m->pi.meta || !m->tensors_sec || !m->plan_sec || !m->memplan_sec ||
        (unsigned)m->pi.idx[AMPK_SEC_PLAN] >= AMPK_SLOTS || (unsigned)m->pi.idx[AMPK_SEC_TENSORS] >= AMPK_SLOTS) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_NOT_TEXT;
        return 0;
    }
    mtl_plan_io io; AMPK_MEMSET(&io, 0, sizeof(io));
    io.eff_ctx = m->eff_ctx; io.step_first_op = m->step_first_op; io.step_op_count = m->step_op_count;
    io.r4_size = m->lay.r4_size; io.r5_off = m->lay.r5_off; io.weights_size = m->weights_size;
    int64_t r = ampk_mtl_plan_meta(m->pi.meta, AMPK_META_PREFIX_BYTES, &io, (int64_t)sizeof(io));
    if (!r) r = ampk_mtl_plan_scan(m->plan_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size,
                                   m->tensors_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size,
                                   &io, (int64_t)sizeof(io));
    if (!r) r = ampk_mtl_plan_env(env, (int64_t)sizeof(*env), &io, (int64_t)sizeof(io),
                                  out_demand, out_demand ? (int64_t)sizeof(*out_demand) : 0);
    if (out_reason) *out_reason = (uint32_t)r;
    return r == AMPK_MTL_OK;
}

#if !defined(__APPLE__)
/* Portable non-Apple Step 9/10 runtime implementation (for Linux/Android host testing). */
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    if (out_obj_created) *out_obj_created = 0;
    if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Metal init arguments");
    ampk_metal_open_lock();
    uint32_t reason = AMPK_MTL_OK, created = 0u, live_fam = 0u;
    int rc = AMPK_ERR_UNSUPPORTED, check_fp, skip_hash;
    const char *msg = "Metal initialization failed", *live_name = NULL;
    uint64_t fp_before = 0u;
    MTL_LOCKED(check_fp = g_test_fp_hook != NULL; skip_hash = g_test_env.active ? g_test_env.skip_msl_hash_check : 0);
#define MTL_FAIL(r_, s_) do { reason = (r_); msg = (s_); goto fail; } while (0)
#define MTL_MEM(s_) do { reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; msg = (s_); goto fail; } while (0)
    if (!ampk_metal_qual_entry_valid(qe))
        MTL_FAIL(AMPK_MTL_REJ_BAD_PROFILE, "invalid Metal qualification profile or binding");
    if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason))
        MTL_FAIL(reason, "plan outside Metal eligibility or envelope");
    if (!skip_hash && (qe->msl_hash != AMPK_METAL_MSL_XXH64 || !mtl_sop(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG, 0)))
        MTL_FAIL(AMPK_MTL_REJ_MSL_HASH, "Metal MSL hash or compile options tag mismatch");
    if (check_fp && !ampk_metal_test_measure_footprint(&fp_before)) MTL_MEM("Metal init footprint query failed");
    created = 1u;
    if (out_obj_created) *out_obj_created = 1;
    ampk_metal_test_notify_create();
    if (ampk_metal_test_get_live_device_mock(&live_fam, &live_name) &&
        (live_fam != qe->highest_apple_gpu_family || !mtl_sop(live_name, qe->mtl_device_name, 0)))
        MTL_FAIL(AMPK_MTL_REJ_DEVICE_BIND, "live Metal device family or name mismatch");
    mtl_lim_io lio = {qe->allowance_bytes, (m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u};
    int tidx = m->pi.idx[AMPK_SEC_TENSORS];
    int64_t tsz = ((unsigned)tidx < AMPK_SLOTS) ? (int64_t)m->pi.sec[tidx].size : 0;
    int64_t brc = ampk_mtl_init_check_bufs(m->tensors_sec, tsz, &lio, (int64_t)sizeof(lio),
                                           (int64_t)m->lay.r5_off, (int64_t)ampk_metal_test_get_max_buf_hook());
    if (brc != 0) {
        if (brc == AMPK_MTL_REJ_FOOTPRINT) MTL_MEM("Metal init footprint allowance overflow");
        MTL_FAIL(AMPK_MTL_REJ_MAX_BUF_LEN,
                 brc < 0 ? "weight span exceeds Metal maxBufferLength" : "slab exceeds Metal maxBufferLength");
    }
    if (check_fp) {
        int fp_ok = 0;
        for (int tries = 0; tries < 2 && !fp_ok; tries++) {
            uint64_t fp_after = 0u;
            if (ampk_metal_test_measure_footprint(&fp_after) &&
                !ampk_mtl_e3_fp_over_limit((int64_t)lio.allowance, 0, (int64_t)fp_before, (int64_t)fp_after)) fp_ok = 1;
        }
        if (!fp_ok) MTL_MEM("Metal init footprint exceeded allowance");
    }
#undef MTL_MEM
#undef MTL_FAIL
    m->metal_ctx = (void *)(uintptr_t)1u;
    ampk_metal_fill_stats(&m->metal_stats, 1u, AMPK_MTL_OK, 1u, 0u, qe);
    ampk_metal_open_unlock();
    return AMPK_OK;
fail:
    ampk_metal_fill_stats(&m->metal_stats, 0u, reason, created, 0u, qe);
    ampk_metal_open_unlock();
    return ampk_set_err(e, rc, msg);
}

static ampk_mtl_gpu_ctrl *mtl_begin_cmd(ampk_model *m, uint32_t target) {
    if (!m || !m->metal_ctx) return NULL;
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    return ampk_metal_test_consume_cmd_err(target) ? NULL : ctrl;
}

int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    return mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_STEP) ? ampk_exec_step(m, pos, n, run_terminal) : AMPK_ERR_BACKEND;
}

int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    ampk_mtl_gpu_ctrl *ctrl = out_token ? mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_SAMPLE) : NULL;
    if (!ctrl) return AMPK_ERR_BACKEND;
    const float *logits = (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB), out[2] = {0u, 0u};
    if (!logits || vocab == 0u) return AMPK_ERR_BACKEND;
    int64_t rc = ampk_mtl_e3_argmax_f32_bits(logits, (int64_t)vocab * 4, out, 8, (int64_t)vocab);
    if (rc != 0) return (rc == -2) ? AMPK_ERR_NONFINITE : AMPK_ERR_BACKEND;
    ctrl->argmax_idx = out[0]; ctrl->argmax_val = ampk_bits_f32(out[1]); *out_token = (int32_t)out[0];
    return AMPK_OK;
}

void ampk_metal_close(ampk_model *m) {
    if (!m) return;
    m->metal_ctx = NULL; m->metal_active = 0u; m->metal_stats.active = 0u; m->metal_stats.profile = AMPK_MTL_PROF_NONE;
}
#elif !defined(AMPK_METAL_APPLE_STRONG)
/* Weak Apple fallback stubs used only when linking C-only tests without ampk_metal.o. */
__attribute__((weak)) int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) {
    (void)m; (void)qe; if (oc) *oc = 0; return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "ampk_metal.m not linked");
}
__attribute__((weak)) int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) {
    (void)m; (void)p; (void)n; (void)rt; return AMPK_ERR_BACKEND;
}
__attribute__((weak)) int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) {
    (void)m; (void)ot; return AMPK_ERR_BACKEND;
}
__attribute__((weak)) void ampk_metal_close(ampk_model *m) {
    if (!m) return;
    m->metal_ctx = NULL; m->metal_active = 0u; m->metal_stats.active = 0u; m->metal_stats.profile = AMPK_MTL_PROF_NONE;
}
#endif /* !defined(__APPLE__) */
#undef MTL_LOCKED

#if defined(__clang__)
#pragma clang attribute pop
#endif

#endif /* !defined(__wasm__) */
