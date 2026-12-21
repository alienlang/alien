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
#if defined(__has_include)
#if __has_include(<pthread.h>) && __has_include(<stdlib.h>)
#define AMPK_MTL_HOSTED 1
#include <pthread.h>
#include <stdlib.h>
#endif
#else
#define AMPK_MTL_HOSTED 1
#include <pthread.h>
#include <stdlib.h>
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
static pthread_mutex_t g_mtl_open_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t g_mtl_hook_mu = PTHREAD_MUTEX_INITIALIZER;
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
    uint32_t eff_ctx, step_first_op, step_op_count, hd;
    uint64_t r4_size, r5_off, weights_size;
    uint32_t p_cap, heads, kvh, vocab;
    uint64_t dispatches, bindings, max_gx, wrapped;
    uint32_t nspans, pad2;
} mtl_plan_io;
typedef struct { uint64_t allowance, map_w; } mtl_lim_io;

/* Named flag bits passed to ampk_mtl_lookup_op (mirrored in lib/ml_mobile/metal_native.aln). */
enum {
    MTL_LK_DEV = 1, MTL_LK_OS = 2, MTL_LK_MSL = 4, MTL_LK_VALID = 8,
    MTL_LK_PAIR_COMPAT = 16, MTL_LK_ALLOW_NZ = 32, MTL_LK_STRICT_ONLY = 64, MTL_LK_FINALIZE = 128
};

/* Compile-time LP64 ABI & constant pins for Freestanding Typed Alien-S leaves in lib/ml_mobile/metal_native.aln. */
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "metal_native.aln assumes little-endian");
#endif
#define MTL_PIN(T, f, off, sz) (offsetof(T, f) == (off) && sizeof(((const T *)0)->f) == (sz))
_Static_assert(
    sizeof(void *) == 8u && sizeof(ampk_budget_info) == 88u && sizeof(mtl_budget_params) == 24u &&
    sizeof(ampk_metal_ftz_params) == 8u && sizeof(ampk_metal_qual_entry) == 120u &&
    sizeof(ampk_metal_envelope) == 48u && sizeof(ampk_metal_plan_demand) == 48u &&
    sizeof(ampk_metal_open_stats) == 104u && sizeof(mtl_lookup_st) == 32u &&
    sizeof(mtl_plan_io) == 96u && sizeof(mtl_lim_io) == 16u &&
    MTL_PIN(ampk_budget_info, total_bytes, 0u, 8u) && MTL_PIN(ampk_budget_info, owned_bytes, 8u, 8u) &&
    MTL_PIN(ampk_budget_info, measured_bytes, 16u, 8u) && MTL_PIN(ampk_budget_info, cgroup_bytes, 24u, 8u) &&
    MTL_PIN(ampk_budget_info, margin_bytes, 32u, 8u) && MTL_PIN(ampk_budget_info, slab_bytes, 40u, 8u) &&
    MTL_PIN(ampk_budget_info, worker_stack_bytes, 48u, 8u) &&
    MTL_PIN(ampk_budget_info, mapped_weights_bytes, 56u, 8u) &&
    MTL_PIN(ampk_budget_info, eff_ctx, 64u, 4u) && MTL_PIN(ampk_budget_info, eff_threads, 68u, 4u) &&
    MTL_PIN(ampk_budget_info, wasm_initial_extent, 72u, 8u) &&
    MTL_PIN(ampk_budget_info, wasm_retained_bytes, 80u, 8u) &&
    MTL_PIN(mtl_budget_params, allowance, 0u, 8u) && MTL_PIN(mtl_budget_params, map_w, 8u, 8u) &&
    MTL_PIN(mtl_budget_params, opt_margin, 16u, 8u) &&
    MTL_PIN(ampk_metal_ftz_params, input_daz, 0u, 1u) && MTL_PIN(ampk_metal_ftz_params, tininess_rule, 1u, 1u) &&
    MTL_PIN(ampk_metal_ftz_params, compare_daz, 2u, 1u) && MTL_PIN(ampk_metal_ftz_params, daz_sign, 3u, 1u) &&
    MTL_PIN(ampk_metal_ftz_params, ftz_sign, 4u, 1u) &&
    MTL_PIN(ampk_metal_qual_entry, profile, 48u, 4u) &&
    MTL_PIN(ampk_metal_qual_entry, highest_apple_gpu_family, 52u, 4u) &&
    MTL_PIN(ampk_metal_qual_entry, ftz, 64u, 8u) && MTL_PIN(ampk_metal_qual_entry, env, 72u, 48u) &&
    MTL_PIN(ampk_metal_envelope, max_P, 0u, 4u) && MTL_PIN(ampk_metal_envelope, max_dispatches, 4u, 4u) &&
    MTL_PIN(ampk_metal_envelope, max_bindings_per_cmd, 8u, 4u) && MTL_PIN(ampk_metal_envelope, max_grid_x, 12u, 4u) &&
    MTL_PIN(ampk_metal_envelope, max_scratch_bytes, 16u, 8u) && MTL_PIN(ampk_metal_envelope, max_spans, 24u, 4u) &&
    MTL_PIN(ampk_metal_envelope, max_wrapped_bytes, 32u, 8u) && MTL_PIN(ampk_metal_envelope, max_pipelines, 40u, 4u) &&
    MTL_PIN(ampk_metal_envelope, max_vocab, 44u, 4u) &&
    MTL_PIN(ampk_metal_plan_demand, P, 0u, 4u) && MTL_PIN(ampk_metal_plan_demand, dispatches, 4u, 4u) &&
    MTL_PIN(ampk_metal_plan_demand, bindings_per_cmd, 8u, 4u) && MTL_PIN(ampk_metal_plan_demand, max_grid_x, 12u, 4u) &&
    MTL_PIN(ampk_metal_plan_demand, scratch_bytes, 16u, 8u) && MTL_PIN(ampk_metal_plan_demand, spans, 24u, 4u) &&
    MTL_PIN(ampk_metal_plan_demand, wrapped_bytes, 32u, 8u) && MTL_PIN(ampk_metal_plan_demand, pipelines, 40u, 4u) &&
    MTL_PIN(ampk_metal_plan_demand, vocab, 44u, 4u) &&
    MTL_PIN(mtl_lookup_st, first_idx, 0u, 8u) && MTL_PIN(mtl_lookup_st, best_idx, 8u, 8u) &&
    MTL_PIN(mtl_lookup_st, best_prof, 16u, 4u) && MTL_PIN(mtl_lookup_st, match_cnt, 20u, 4u) &&
    MTL_PIN(mtl_lookup_st, seen_bits, 24u, 4u) &&
    MTL_PIN(mtl_plan_io, eff_ctx, 0u, 4u) && MTL_PIN(mtl_plan_io, step_first_op, 4u, 4u) &&
    MTL_PIN(mtl_plan_io, step_op_count, 8u, 4u) && MTL_PIN(mtl_plan_io, hd, 12u, 4u) &&
    MTL_PIN(mtl_plan_io, r4_size, 16u, 8u) && MTL_PIN(mtl_plan_io, r5_off, 24u, 8u) &&
    MTL_PIN(mtl_plan_io, weights_size, 32u, 8u) && MTL_PIN(mtl_plan_io, p_cap, 40u, 4u) &&
    MTL_PIN(mtl_plan_io, heads, 44u, 4u) && MTL_PIN(mtl_plan_io, kvh, 48u, 4u) &&
    MTL_PIN(mtl_plan_io, vocab, 52u, 4u) && MTL_PIN(mtl_plan_io, dispatches, 56u, 8u) &&
    MTL_PIN(mtl_plan_io, bindings, 64u, 8u) && MTL_PIN(mtl_plan_io, max_gx, 72u, 8u) &&
    MTL_PIN(mtl_plan_io, wrapped, 80u, 8u) && MTL_PIN(mtl_plan_io, nspans, 88u, 4u) &&
    MTL_PIN(mtl_lim_io, allowance, 0u, 8u) && MTL_PIN(mtl_lim_io, map_w, 8u, 8u),
    "metal_native.aln LP64 struct layout & field-width pin");
#undef MTL_PIN

_Static_assert(
    AMPK_META_PREFIX_BYTES == 512u && AMPK_TENSORS_HEADER == 16u && AMPK_TENSOR_ENTRY == 64u &&
    AMPK_SPAN_ENTRY == 16u && AMPK_PLAN_HEADER == 16u && AMPK_PROGRAM_ENTRY == 16u &&
    AMPK_VIEW_ENTRY == 32u && AMPK_OP_ENTRY == 64u &&
    AMPK_KIND_TEXT == 1 && AMPK_M_MODEL_KIND == 0u && AMPK_M_EMBED == 44u && AMPK_M_HEADS == 52u &&
    AMPK_M_KV_HEADS == 56u && AMPK_M_HEAD_DIM == 60u && AMPK_M_VOCAB == 64u && AMPK_M_P == 72u &&
    AMPK_M_KV_FORMAT == 76u && AMPK_P_PROGRAMS == 0u && AMPK_P_OPS == 4u && AMPK_P_VIEWS == 8u &&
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
AMPK_INTERNAL int64_t ampk_mtl_str_op(const void *a, int64_t alen, const void *b, int64_t blen, int64_t mode);
AMPK_INTERNAL int64_t ampk_mtl_str_copy(void *dst, int64_t cap, const void *src, int64_t slen);
AMPK_INTERNAL int64_t ampk_mtl_ftz_valid(const void *p, int64_t plen);
AMPK_INTERNAL int64_t ampk_mtl_entry_valid(const void *dmp, int64_t dlen, const void *e, int64_t elen, int64_t mask);
AMPK_INTERNAL int64_t ampk_mtl_lookup_op(void *st, int64_t slen, int64_t idx, int64_t prof, int64_t flags);
AMPK_INTERNAL int64_t ampk_mtl_prefix_budget(const void *cpu_bi, int64_t clen, void *out_bi, int64_t olen,
                                             const void *params, int64_t plen);
AMPK_INTERNAL int64_t ampk_mtl_plan_meta(const void *meta, int64_t mlen, void *io, int64_t ilen);
AMPK_INTERNAL int64_t ampk_mtl_plan_scan(const void *plan, int64_t plen, const void *tens, int64_t tlen,
                                         void *io, int64_t ilen);
AMPK_INTERNAL int64_t ampk_mtl_plan_env(const void *env, int64_t elen, const void *io, int64_t ilen,
                                        void *dem, int64_t dlen);

/* Built-in Section 8.4 qualification table: entries are added only after bare-metal physical GPU
 * conformance and footprint qualification pass on the target (device_model_prefix, os_build, msl_hash). */
static const ampk_metal_qual_entry g_builtin_qual_table[1] = {
    {NULL, NULL, NULL, 0u, NULL, 0u, 0u, 0u, NULL, {0u, 0u, 0u, 0u, 0u, {0u, 0u, 0u}},
     {0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u}}
};

/* Test hooks state (guarded by g_mtl_hook_mu on hosted builds). */
static ampk_metal_test_env g_test_env;
static uint64_t g_test_max_buf = 0u;
static uint32_t g_test_cmd_err_mask = 0u;
static int g_test_cmd_err_oneshot = 0;
static ampk_metal_create_cb_fn g_test_create_cb = NULL;
static void *g_test_create_ctx = NULL;
static ampk_metal_footprint_hook_fn g_test_fp_hook = NULL;
static void *g_test_fp_ctx = NULL;

MTL_NOINLINE int mtl_sop(const char *a, const char *b, int mode) {
    return (int)ampk_mtl_str_op(a, a ? 2147483647 : 0, b, b ? 2147483647 : 0, mode);
}

MTL_NOINLINE void mtl_str_copy(char *dst, size_t cap, const char *src) {
    (void)ampk_mtl_str_copy(dst, dst ? (int64_t)cap : 0, src, src ? 2147483647 : 0);
}

int ampk_metal_ftz_params_valid(const ampk_metal_ftz_params *p) {
    return p ? (int)ampk_mtl_ftz_valid(p, (int64_t)sizeof(*p)) : 0;
}

int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e) {
    if (!e) return 0;
    int64_t m = ((e->os_build && e->os_build[0]) ? 1 : 0) |
                ((e->compile_opts_tag && e->compile_opts_tag[0]) ? 2 : 0) |
                ((e->mtl_device_name && e->mtl_device_name[0]) ? 4 : 0);
    return (int)ampk_mtl_entry_valid(e->device_model_prefix, e->device_model_prefix ? 2147483647 : 0,
                                     e, (int64_t)sizeof(*e), m);
}

static int mtl_pair_compatible(const ampk_metal_qual_entry *a, const ampk_metal_qual_entry *b) {
    return a->highest_apple_gpu_family == b->highest_apple_gpu_family && a->profile != b->profile &&
           mtl_sop(a->device_model_prefix, b->device_model_prefix, 0) &&
           mtl_sop(a->mtl_device_name, b->mtl_device_name, 0);
}

static int mtl_strcmp(const char *a, const char *b) {
    while (*a && *a == *b) { a++; b++; }
    return (int)(unsigned char)*a - (int)(unsigned char)*b;
}

static int mtl_qual_cmp(const ampk_metal_qual_entry *a, const ampk_metal_qual_entry *b) {
    if (a->msl_hash != b->msl_hash) return (a->msl_hash < b->msl_hash) ? -1 : 1;
    int c = mtl_strcmp(a->os_build, b->os_build);
    if (c != 0) return c;
    c = mtl_strcmp(a->compile_opts_tag, b->compile_opts_tag);
    return (c != 0) ? c : mtl_strcmp(a->device_model_prefix, b->device_model_prefix);
}

static void mtl_qual_sift(const ampk_metal_qual_entry **ord, size_t root, size_t end) {
    while (2u * root + 1u < end) {
        size_t ch = 2u * root + 1u;
        if (ch + 1u < end && mtl_qual_cmp(ord[ch], ord[ch + 1u]) < 0) ch++;
        if (mtl_qual_cmp(ord[root], ord[ch]) >= 0) break;
        const ampk_metal_qual_entry *tmp = ord[root];
        ord[root] = ord[ch];
        ord[ch] = tmp;
        root = ch;
    }
}

/* O(n log n) qualification-table validator: sorts by (msl_hash, os_build, compile_opts_tag,
 * device_model_prefix) via iterative heapsort, then scans adjacent pairs in O(n) to catch
 * duplicate runs (> 2 or incompatible STRICT/FTZ pair) and strict comma-prefix conflicts. */
int ampk_metal_qual_table_valid(const ampk_metal_qual_entry *tab, size_t cnt) {
    if (cnt == 0u) return 1;
    if (!tab) return 0;
    for (size_t i = 0u; i < cnt; i++) if (!ampk_metal_qual_entry_valid(&tab[i])) return 0;
    if (cnt < 2u) return 1;
    const ampk_metal_qual_entry *stk[64];
    const ampk_metal_qual_entry **ord = stk;
    if (cnt > 64u) {
#if defined(AMPK_MTL_HOSTED)
        if (cnt > SIZE_MAX / sizeof(*ord)) return 0;
        ord = (const ampk_metal_qual_entry **)malloc(cnt * sizeof(*ord));
        if (!ord) return 0;
#else
        return 0;
#endif
    }
    for (size_t i = 0u; i < cnt; i++) ord[i] = &tab[i];
    for (size_t k = cnt / 2u; k > 0u; k--) mtl_qual_sift(ord, k - 1u, cnt);
    for (size_t end = cnt - 1u; end > 0u; end--) {
        const ampk_metal_qual_entry *tmp = ord[0];
        ord[0] = ord[end];
        ord[end] = tmp;
        mtl_qual_sift(ord, 0u, end);
    }
    int ok = 1;
    size_t run = 1u;
    for (size_t i = 1u; i < cnt; i++) {
        const ampk_metal_qual_entry *p = ord[i - 1u], *c = ord[i];
        if (p->msl_hash != c->msl_hash || !mtl_sop(p->os_build, c->os_build, 0) ||
            !mtl_sop(p->compile_opts_tag, c->compile_opts_tag, 0)) {
            run = 1u;
            continue;
        }
        if (mtl_sop(p->device_model_prefix, c->device_model_prefix, 0)) {
            if (++run > 2u || !mtl_pair_compatible(p, c)) { ok = 0; break; }
        } else {
            run = 1u;
            if (mtl_sop(p->device_model_prefix, c->device_model_prefix, 2)) { ok = 0; break; }
        }
    }
#if defined(AMPK_MTL_HOSTED)
    if (ord != stk) free(ord);
#endif
    return ok;
}

#if defined(__APPLE__)
static void mtl_probe_host_ids(char *model_out, size_t model_cap, char *os_out, size_t os_cap) {
    model_out[0] = '\0';
    os_out[0] = '\0';
    size_t mlen = model_cap - 1u, olen = os_cap - 1u;
#if (defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE) || defined(__ENVIRONMENT_IPHONE_OS_VERSION_MIN_REQUIRED__)
    const char *mkey = "hw.machine";
#else
    const char *mkey = "hw.model";
#endif
    if (sysctlbyname(mkey, model_out, &mlen, NULL, 0u) == 0 && mlen < model_cap) model_out[mlen] = '\0';
    else model_out[0] = '\0';
    if (sysctlbyname("kern.osversion", os_out, &olen, NULL, 0u) == 0 && olen < os_cap) os_out[olen] = '\0';
    else os_out[0] = '\0';
}
#endif

const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *out_count) {
    if (out_count) *out_count = 0u;
    return g_builtin_qual_table;
}

void ampk_metal_open_lock(void) {
#if defined(AMPK_MTL_HOSTED)
    pthread_mutex_lock(&g_mtl_open_mu);
#endif
}

void ampk_metal_open_unlock(void) {
#if defined(AMPK_MTL_HOSTED)
    pthread_mutex_unlock(&g_mtl_open_mu);
#endif
}

void ampk_metal_test_set_env_hook(const ampk_metal_test_env *env) {
    MTL_HOOK_LOCK();
    if (env && env->active) g_test_env = *env;
    else AMPK_MEMSET(&g_test_env, 0, sizeof(g_test_env));
    MTL_HOOK_UNLOCK();
}

void ampk_metal_test_set_max_buf_hook(uint64_t max_buf_bytes) {
    MTL_HOOK_LOCK(); g_test_max_buf = max_buf_bytes; MTL_HOOK_UNLOCK();
}

void ampk_metal_test_set_cmd_err_hook(uint32_t target_mask, int one_shot) {
    MTL_HOOK_LOCK(); g_test_cmd_err_mask = target_mask; g_test_cmd_err_oneshot = one_shot; MTL_HOOK_UNLOCK();
}

void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn cb, void *ctx) {
    MTL_HOOK_LOCK(); g_test_create_cb = cb; g_test_create_ctx = ctx; MTL_HOOK_UNLOCK();
}

void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn fn, void *ctx) {
    MTL_HOOK_LOCK(); g_test_fp_hook = fn; g_test_fp_ctx = ctx; MTL_HOOK_UNLOCK();
}

uint64_t ampk_metal_test_get_max_buf_hook(void) {
    MTL_HOOK_LOCK(); uint64_t v = g_test_max_buf; MTL_HOOK_UNLOCK(); return v;
}

int ampk_metal_test_consume_cmd_err(uint32_t target) {
    MTL_HOOK_LOCK();
    int hit = (g_test_cmd_err_mask & target) != 0u;
    if (hit && g_test_cmd_err_oneshot) g_test_cmd_err_mask &= ~target;
    MTL_HOOK_UNLOCK();
    return hit;
}

void ampk_metal_test_notify_create(void) {
    MTL_HOOK_LOCK();
    ampk_metal_create_cb_fn cb = g_test_create_cb;
    void *ctx = g_test_create_ctx;
    MTL_HOOK_UNLOCK();
    if (cb) cb(ctx);
}

int ampk_metal_test_has_footprint_hook(void) {
    MTL_HOOK_LOCK(); int has = g_test_fp_hook != NULL; MTL_HOOK_UNLOCK(); return has;
}

int ampk_metal_test_measure_footprint(uint64_t *out_bytes) {
    MTL_HOOK_LOCK();
    ampk_metal_footprint_hook_fn fn = g_test_fp_hook;
    void *ctx = g_test_fp_ctx;
    MTL_HOOK_UNLOCK();
    return (fn && out_bytes) ? fn(ctx, out_bytes) : 0;
}

int ampk_metal_test_skip_msl_hash(void) {
    MTL_HOOK_LOCK(); int sk = g_test_env.active ? g_test_env.skip_msl_hash_check : 0; MTL_HOOK_UNLOCK(); return sk;
}

int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name) {
    MTL_HOOK_LOCK();
    int hit = g_test_env.active && g_test_env.has_live_device_mock;
    if (hit) {
        if (out_fam) *out_fam = g_test_env.live_gpu_family;
        if (out_name) *out_name = g_test_env.live_device_name;
    }
    MTL_HOOK_UNLOCK();
    return hit;
}

void ampk_metal_fill_stats(ampk_metal_open_stats *st, uint32_t active, uint32_t reason,
                           uint32_t obj_created, uint64_t residual, const ampk_metal_qual_entry *qe) {
    if (!st) return;
    AMPK_MEMSET(st, 0, sizeof(*st));
    st->active = active;
    st->profile = (active && qe) ? qe->profile : AMPK_MTL_PROF_NONE;
    st->fallback_reason = reason;
    st->object_created = obj_created;
    st->residual_bytes = residual;
    if (qe) {
        st->allowance_bytes = qe->allowance_bytes;
        mtl_str_copy(st->gpu_family, sizeof(st->gpu_family), qe->gpu_family);
        mtl_str_copy(st->os_build, sizeof(st->os_build), qe->os_build);
    }
}

int ampk_metal_open_stats_get(const ampk_model *m, ampk_metal_open_stats *out) {
    if (!m || !out) return AMPK_ERR_ARG;
    *out = m->metal_stats;
    return AMPK_OK;
}

/* Search qualification table (or single override entry when is_override != 0) for
 * (dev_model, os_build, AMPK_METAL_MSL_XXH64) under policy, preferring STRICT over FTZ_V1. */
static const ampk_metal_qual_entry *lookup_qual_table(const ampk_metal_qual_entry *tab, size_t cnt, const char *dev,
                                                      const char *os_b, int skip_hash, uint32_t policy,
                                                      int is_override, uint32_t *out_reason) {
    mtl_lookup_st st = {-1, -1, 0u, 0u, 0u, 0u};
    int64_t pol_bit = (policy == AMPK_METAL_POLICY_STRICT_ONLY) ? MTL_LK_STRICT_ONLY : 0;
    for (size_t i = 0u; i < cnt; i++) {
        const ampk_metal_qual_entry *e = &tab[i];
        if (!is_override && !mtl_sop(e->device_model_prefix, dev, 1)) continue;
        int64_t fl = MTL_LK_DEV | pol_bit | (e->allowance_bytes ? MTL_LK_ALLOW_NZ : 0);
        if (is_override || mtl_sop(e->os_build, os_b, 0)) {
            fl |= MTL_LK_OS;
            if (skip_hash || (e->msl_hash == AMPK_METAL_MSL_XXH64 &&
                              ((is_override && !e->compile_opts_tag) ||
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
                               ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi,
                               uint32_t *out_reason) {
    uint32_t reason = AMPK_MTL_REJ_NOT_TEXT;
    if (!pi || !pi->meta || !cpu_bi || !out_qe) goto rej;
    uint32_t policy = opts ? opts->metal_profile_policy : AMPK_METAL_POLICY_ANY;
    if (policy > AMPK_METAL_POLICY_STRICT_ONLY) { reason = AMPK_MTL_REJ_POLICY; goto rej; }
    if (ampk_meta32(pi, AMPK_M_MODEL_KIND) != AMPK_KIND_TEXT) goto rej;
    ampk_metal_test_env tenv;
    MTL_HOOK_LOCK(); tenv = g_test_env; MTL_HOOK_UNLOCK();
    if (is_ios_on_mac || (tenv.active && tenv.is_ios_on_mac)) { reason = AMPK_MTL_REJ_IOS_ON_MAC; goto rej; }

    const ampk_metal_qual_entry *picked = NULL;
    if (tenv.active && tenv.has_override_entry) {
        picked = lookup_qual_table(&tenv.override_entry, 1u, NULL, NULL, tenv.skip_msl_hash_check, policy, 1, &reason);
    } else {
        char dev[64], osb[64];
        dev[0] = '\0';
        osb[0] = '\0';
        if (tenv.active && (tenv.device_model || tenv.os_build)) {
            mtl_str_copy(dev, sizeof(dev), tenv.device_model);
            mtl_str_copy(osb, sizeof(osb), tenv.os_build);
        }
#if defined(__APPLE__)
        else {
            mtl_probe_host_ids(dev, sizeof(dev), osb, sizeof(osb));
        }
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
    if (!ampk_mtl_prefix_budget(cpu_bi, (int64_t)sizeof(*cpu_bi),
                                out_metal_bi, out_metal_bi ? (int64_t)sizeof(*out_metal_bi) : 0,
                                &bp, (int64_t)sizeof(bp))) {
        reason = AMPK_MTL_REJ_BUDGET;
        goto rej;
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
        (unsigned)m->pi.idx[AMPK_SEC_PLAN] >= AMPK_SLOTS ||
        (unsigned)m->pi.idx[AMPK_SEC_TENSORS] >= AMPK_SLOTS) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_NOT_TEXT;
        return 0;
    }
    mtl_plan_io io;
    AMPK_MEMSET(&io, 0, sizeof(io));
    io.eff_ctx = m->eff_ctx;
    io.step_first_op = m->step_first_op;
    io.step_op_count = m->step_op_count;
    io.r4_size = m->lay.r4_size;
    io.r5_off = m->lay.r5_off;
    io.weights_size = m->weights_size;
    int64_t r = ampk_mtl_plan_meta(m->pi.meta, AMPK_META_PREFIX_BYTES, &io, (int64_t)sizeof(io));
    if (r == 0) {
        r = ampk_mtl_plan_scan(m->plan_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size,
                               m->tensors_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size,
                               &io, (int64_t)sizeof(io));
    }
    if (r == 0) {
        r = ampk_mtl_plan_env(env, (int64_t)sizeof(*env), &io, (int64_t)sizeof(io),
                              out_demand, out_demand ? (int64_t)sizeof(*out_demand) : 0);
    }
    if (out_reason) *out_reason = (uint32_t)r;
    return r == AMPK_MTL_OK;
}

#if !defined(__APPLE__)
/* Portable non-Apple Step 9/10 runtime implementation (for Linux/Android host testing of every
 * Step 4/9/10 transition, envelope rejection, maxBufferLength, footprint retry & cmd-buf errors). */
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    if (out_obj_created) *out_obj_created = 0;
    if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Metal init arguments");
    ampk_metal_open_lock();

    uint32_t reason = AMPK_MTL_OK, created = 0u;
    int rc = AMPK_ERR_UNSUPPORTED;
    const char *msg = "Metal initialization failed";
    uint64_t fp_before = 0u, limit = 0u;
    MTL_HOOK_LOCK();
    int check_fp = g_test_fp_hook != NULL;
    int skip_hash = g_test_env.active ? g_test_env.skip_msl_hash_check : 0;
    MTL_HOOK_UNLOCK();

    if (!ampk_metal_qual_entry_valid(qe)) {
        reason = AMPK_MTL_REJ_BAD_PROFILE; msg = "invalid Metal qualification profile or binding"; goto fail;
    }
    if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason)) {
        msg = "plan outside Metal eligibility or envelope"; goto fail;
    }
    if (!skip_hash &&
        (qe->msl_hash != AMPK_METAL_MSL_XXH64 || !mtl_sop(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG, 0))) {
        reason = AMPK_MTL_REJ_MSL_HASH; msg = "Metal MSL hash or compile options tag mismatch"; goto fail;
    }
    if (check_fp && !ampk_metal_test_measure_footprint(&fp_before)) {
        reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; msg = "Metal init footprint query failed"; goto fail;
    }

    created = 1u;
    if (out_obj_created) *out_obj_created = 1;
    ampk_metal_test_notify_create();

    uint32_t live_fam = 0u;
    const char *live_name = NULL;
    if (ampk_metal_test_get_live_device_mock(&live_fam, &live_name) &&
        (live_fam != qe->highest_apple_gpu_family || !mtl_sop(live_name, qe->mtl_device_name, 0))) {
        reason = AMPK_MTL_REJ_DEVICE_BIND; msg = "live Metal device family or name mismatch"; goto fail;
    }

    uint64_t max_buf = ampk_metal_test_get_max_buf_hook();
    mtl_lim_io lio = {qe->allowance_bytes, (m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u};
    int tidx = m->pi.idx[AMPK_SEC_TENSORS];
    int64_t ten_sz = ((unsigned)tidx < AMPK_SLOTS) ? (int64_t)m->pi.sec[tidx].size : 0;
    int64_t brc = ampk_mtl_init_check_bufs(m->tensors_sec, ten_sz, &lio, (int64_t)sizeof(lio),
                                           (int64_t)m->lay.r5_off, (int64_t)max_buf);
    if (brc != 0) {
        if (brc == AMPK_MTL_REJ_FOOTPRINT) {
            reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY; msg = "Metal init footprint allowance overflow";
        } else {
            reason = AMPK_MTL_REJ_MAX_BUF_LEN;
            msg = (brc < 0) ? "weight span exceeds Metal maxBufferLength" : "slab exceeds Metal maxBufferLength";
        }
        goto fail;
    }
    limit = lio.allowance;
    if (check_fp) {
        int fp_ok = 0;
        for (int tries = 0; tries < 2 && !fp_ok; tries++) {
            uint64_t fp_after = 0u;
            if (ampk_metal_test_measure_footprint(&fp_after) &&
                !(fp_after > fp_before && (fp_after - fp_before) > limit)) fp_ok = 1;
        }
        if (!fp_ok) {
            reason = AMPK_MTL_REJ_FOOTPRINT; rc = AMPK_ERR_MEMORY;
            msg = "Metal init footprint exceeded allowance"; goto fail;
        }
    }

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
    if (!mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_STEP)) return AMPK_ERR_BACKEND;
    return ampk_exec_step(m, pos, n, run_terminal);
}

int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    ampk_mtl_gpu_ctrl *ctrl = out_token ? mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_SAMPLE) : NULL;
    if (!ctrl) return AMPK_ERR_BACKEND;
    const float *logits = (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    if (!logits || vocab == 0u) return AMPK_ERR_BACKEND;
    if (!ampk_is_finite(logits[0])) return AMPK_ERR_NONFINITE;
    float best_v = logits[0];
    uint32_t best_i = 0u;
    for (uint32_t i = 1u; i < vocab; i++) {
        float v = logits[i];
        if (!ampk_is_finite(v)) return AMPK_ERR_NONFINITE;
        if (v > best_v) { best_v = v; best_i = i; }
    }
    ctrl->argmax_idx = best_i;
    ctrl->argmax_val = best_v;
    *out_token = (int32_t)best_i;
    return AMPK_OK;
}

void ampk_metal_close(ampk_model *m) {
    if (!m) return;
    m->metal_ctx = NULL;
    m->metal_active = 0u;
    m->metal_stats.active = 0u;
    m->metal_stats.profile = AMPK_MTL_PROF_NONE;
}
#elif !defined(AMPK_METAL_APPLE_STRONG)
/* Weak Apple fallback stubs used only when linking C-only test binaries against libampk.a without
 * ampk_metal.o. Shipping Apple builds compile with -DAMPK_METAL_APPLE_STRONG=1 and link ampk_metal.m. */
__attribute__((weak))
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    (void)m; (void)qe;
    if (out_obj_created) *out_obj_created = 0;
    return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "ampk_metal.m not linked");
}
__attribute__((weak))
int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    (void)m; (void)pos; (void)n; (void)run_terminal; return AMPK_ERR_BACKEND;
}
__attribute__((weak))
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    (void)m; (void)out_token; return AMPK_ERR_BACKEND;
}
__attribute__((weak))
void ampk_metal_close(ampk_model *m) {
    if (!m) return;
    m->metal_ctx = NULL;
    m->metal_active = 0u;
    m->metal_stats.active = 0u;
    m->metal_stats.profile = AMPK_MTL_PROF_NONE;
}
#endif /* !defined(__APPLE__) */

#if defined(__clang__)
#pragma clang attribute pop
#endif

#endif /* !defined(__wasm__) */
