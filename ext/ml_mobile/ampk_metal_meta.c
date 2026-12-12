/* AMPK Metal metadata, Section 8.4 qualification table, Step 4 prefix eligibility, Step 9 plan &
 * 9-term envelope validator, test hooks, and portable non-Apple Step 9/10 runtime hook layer
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.3, 7.3, 7.4, 7.11 and 8.4). Cold (-Os).
 * Freestanding C11-clean (zero OS headers in freestanding builds, zero embedded MSL storage, and
 * empty translation unit on WebAssembly). */
#if defined(__wasm__)
typedef int ampk_metal_meta_wasm_unused;
#else

#include "ampk_rt_internal.h"

#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif

#if defined(__has_include)
#if __has_include(<pthread.h>) && !defined(AMPK_FREESTANDING)
#define AMPK_MTL_HOSTED 1
#include <pthread.h>
#endif
#elif defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING)
#define AMPK_MTL_HOSTED 1
#include <pthread.h>
#endif

#if defined(__APPLE__)
#if defined(__has_include)
#if __has_include(<TargetConditionals.h>)
#include <TargetConditionals.h>
#endif
#endif
int sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
#endif

#if defined(AMPK_MTL_HOSTED)
static pthread_mutex_t g_mtl_open_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t g_mtl_hook_mu = PTHREAD_MUTEX_INITIALIZER;
#define MTL_HOOK_LOCK() pthread_mutex_lock(&g_mtl_hook_mu)
#define MTL_HOOK_UNLOCK() pthread_mutex_unlock(&g_mtl_hook_mu)
#else
#define MTL_HOOK_LOCK() ((void)0)
#define MTL_HOOK_UNLOCK() ((void)0)
#endif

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

static size_t mtl_str_len(const char *s) {
    size_t n = 0u;
    if (!s) return 0u;
    while (s[n]) n++;
    return n;
}

static int mtl_str_eq(const char *a, const char *b) {
    if (!a || !b) return 0;
    while (*a && *b) {
        if (*a != *b) return 0;
        a++;
        b++;
    }
    return *a == '\0' && *b == '\0';
}

static int mtl_str_prefix(const char *pfx, const char *s) {
    if (!pfx || !s || !pfx[0]) return 0;
    while (*pfx) {
        if (*s != *pfx) return 0;
        pfx++;
        s++;
    }
    return 1;
}

/* Exact model string ("Mac16,1" != "Mac16,10") or comma-terminated family prefix ("Mac16,"). */
static int mtl_model_match(const char *pat, const char *dev) {
    if (!pat || !dev || !pat[0] || !dev[0]) return 0;
    size_t plen = mtl_str_len(pat);
    if (pat[plen - 1u] == ',') {
        if (plen < 2u) return 0;
        return mtl_str_prefix(pat, dev) && dev[plen] != '\0';
    }
    return mtl_str_eq(pat, dev);
}

/* True iff some valid non-empty host model string can match both pat_a and pat_b. */
static int mtl_matchers_intersect(const char *a, const char *b) {
    if (!a || !b || !a[0] || !b[0]) return 0;
    size_t al = mtl_str_len(a), bl = mtl_str_len(b);
    int ap = (al >= 2u && a[al - 1u] == ',');
    int bp = (bl >= 2u && b[bl - 1u] == ',');
    if (!ap && !bp) return mtl_str_eq(a, b);
    if (ap && !bp) return mtl_model_match(a, b);
    if (!ap && bp) return mtl_model_match(b, a);
    return mtl_str_prefix(a, b) || mtl_str_prefix(b, a);
}

int ampk_metal_ftz_params_valid(const ampk_metal_ftz_params *p) {
    if (!p) return 0;
    if (p->input_daz > 1u || p->tininess_rule > AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT ||
        p->compare_daz > 1u) return 0;
    if (p->input_daz == 0u) {
        if (p->daz_sign != AMPK_FTZ_SIGN_NA) return 0;
    } else if (p->daz_sign != AMPK_FTZ_SIGN_SIGNED && p->daz_sign != AMPK_FTZ_SIGN_PLUS_ZERO) {
        return 0;
    }
    if (p->ftz_sign != AMPK_FTZ_SIGN_SIGNED && p->ftz_sign != AMPK_FTZ_SIGN_PLUS_ZERO) return 0;
    return 1;
}

int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e) {
    if (!e || !e->device_model_prefix || !e->device_model_prefix[0]) return 0;
    size_t plen = mtl_str_len(e->device_model_prefix);
    if (e->device_model_prefix[plen - 1u] == ',' && plen < 2u) return 0;
    if (!e->os_build || !e->os_build[0] || !e->compile_opts_tag || !e->compile_opts_tag[0]) return 0;
    if (e->highest_apple_gpu_family < AMPK_MTL_FAMILY_APPLE1) return 0;
    if (!e->mtl_device_name || !e->mtl_device_name[0]) return 0;
    if (e->profile == AMPK_MTL_PROF_STRICT) return 1;
    if (e->profile == AMPK_MTL_PROF_FTZ_V1) return ampk_metal_ftz_params_valid(&e->ftz);
    return 0;
}

static int mtl_pair_compatible(const ampk_metal_qual_entry *a, const ampk_metal_qual_entry *b) {
    return mtl_str_eq(a->device_model_prefix, b->device_model_prefix) &&
           a->highest_apple_gpu_family == b->highest_apple_gpu_family &&
           mtl_str_eq(a->mtl_device_name, b->mtl_device_name) &&
           a->profile != b->profile;
}

int ampk_metal_qual_table_valid(const ampk_metal_qual_entry *tab, size_t cnt) {
    if (cnt == 0u) return 1;
    if (!tab) return 0;
    for (size_t i = 0u; i < cnt; i++) {
        if (!ampk_metal_qual_entry_valid(&tab[i])) return 0;
    }
    for (size_t i = 0u; i < cnt; i++) {
        for (size_t j = i + 1u; j < cnt; j++) {
            const ampk_metal_qual_entry *a = &tab[i], *b = &tab[j];
            if (!mtl_str_eq(a->os_build, b->os_build) || a->msl_hash != b->msl_hash ||
                !mtl_str_eq(a->compile_opts_tag, b->compile_opts_tag)) continue;
            if (mtl_matchers_intersect(a->device_model_prefix, b->device_model_prefix) &&
                !mtl_pair_compatible(a, b)) return 0;
        }
    }
    return 1;
}

static void mtl_str_copy(char *dst, size_t cap, const char *src) {
    if (!dst || cap == 0u) return;
    size_t i = 0u;
    if (src) {
        while (src[i] && i + 1u < cap) {
            dst[i] = src[i];
            i++;
        }
    }
    dst[i] = '\0';
}

static void mtl_probe_host_ids(char *model_out, size_t model_cap, char *os_out, size_t os_cap) {
    model_out[0] = '\0';
    os_out[0] = '\0';
#if defined(__APPLE__)
    size_t mlen = model_cap - 1u;
#if (defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE) || defined(__ENVIRONMENT_IPHONE_OS_VERSION_MIN_REQUIRED__)
    if (sysctlbyname("hw.machine", model_out, &mlen, NULL, 0u) == 0 && mlen < model_cap) {
        model_out[mlen] = '\0';
    } else {
        model_out[0] = '\0';
    }
#else
    if (sysctlbyname("hw.model", model_out, &mlen, NULL, 0u) == 0 && mlen < model_cap) {
        model_out[mlen] = '\0';
    } else {
        model_out[0] = '\0';
    }
#endif
    size_t olen = os_cap - 1u;
    if (sysctlbyname("kern.osversion", os_out, &olen, NULL, 0u) == 0 && olen < os_cap) {
        os_out[olen] = '\0';
    } else {
        os_out[0] = '\0';
    }
#else
    (void)model_cap;
    (void)os_cap;
#endif
}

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
    MTL_HOOK_LOCK();
    g_test_max_buf = max_buf_bytes;
    MTL_HOOK_UNLOCK();
}

void ampk_metal_test_set_cmd_err_hook(uint32_t target_mask, int one_shot) {
    MTL_HOOK_LOCK();
    g_test_cmd_err_mask = target_mask;
    g_test_cmd_err_oneshot = one_shot;
    MTL_HOOK_UNLOCK();
}

void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn cb, void *ctx) {
    MTL_HOOK_LOCK();
    g_test_create_cb = cb;
    g_test_create_ctx = ctx;
    MTL_HOOK_UNLOCK();
}

void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn fn, void *ctx) {
    MTL_HOOK_LOCK();
    g_test_fp_hook = fn;
    g_test_fp_ctx = ctx;
    MTL_HOOK_UNLOCK();
}

uint64_t ampk_metal_test_get_max_buf_hook(void) {
    MTL_HOOK_LOCK();
    uint64_t v = g_test_max_buf;
    MTL_HOOK_UNLOCK();
    return v;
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
    MTL_HOOK_LOCK();
    int has = g_test_fp_hook != NULL;
    MTL_HOOK_UNLOCK();
    return has;
}

int ampk_metal_test_measure_footprint(uint64_t *out_bytes) {
    MTL_HOOK_LOCK();
    ampk_metal_footprint_hook_fn fn = g_test_fp_hook;
    void *ctx = g_test_fp_ctx;
    MTL_HOOK_UNLOCK();
    if (!fn || !out_bytes) return 0;
    return fn(ctx, out_bytes);
}

int ampk_metal_test_skip_msl_hash(void) {
    MTL_HOOK_LOCK();
    int sk = g_test_env.active ? g_test_env.skip_msl_hash_check : 0;
    MTL_HOOK_UNLOCK();
    return sk;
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

/* Search qualification table for (dev_model, os_build, AMPK_METAL_MSL_XXH64) under policy.
 * Prefers STRICT over FTZ_V1 under AMPK_METAL_POLICY_ANY; enforces cross-profile compatibility. */
static int lookup_qual_table(const ampk_metal_qual_entry *tab, size_t cnt, const char *dev,
                             const char *os_b, int skip_hash, uint32_t policy,
                             ampk_metal_qual_entry *out_qe, uint32_t *out_reason) {
    int seen_dev = 0, seen_hash_err = 0, seen_no_allow = 0, seen_bad_prof = 0, seen_policy = 0;
    int match_count = 0;
    const ampk_metal_qual_entry *first_match = NULL, *best = NULL;
    for (size_t i = 0u; i < cnt; i++) {
        const ampk_metal_qual_entry *e = &tab[i];
        if (!e->device_model_prefix || !mtl_model_match(e->device_model_prefix, dev)) continue;
        seen_dev = 1;
        if (!e->os_build || !mtl_str_eq(e->os_build, os_b)) continue;
        if (!skip_hash && (e->msl_hash != AMPK_METAL_MSL_XXH64 ||
                           !e->compile_opts_tag || !mtl_str_eq(e->compile_opts_tag, AMPK_MTL_COMPILE_TAG))) {
            seen_hash_err = 1;
            continue;
        }
        if (!ampk_metal_qual_entry_valid(e)) {
            seen_bad_prof = 1;
            continue;
        }
        if (match_count >= 2 || (match_count == 1 && !mtl_pair_compatible(first_match, e))) {
            *out_reason = AMPK_MTL_REJ_BAD_PROFILE;
            return 0;
        }
        if (match_count == 0) first_match = e;
        match_count++;
        if (e->allowance_bytes == 0u) {
            seen_no_allow = 1;
            continue;
        }
        if (policy == AMPK_METAL_POLICY_STRICT_ONLY && e->profile != AMPK_MTL_PROF_STRICT) {
            seen_policy = 1;
            continue;
        }
        if (!best || (e->profile == AMPK_MTL_PROF_STRICT && best->profile != AMPK_MTL_PROF_STRICT)) {
            best = e;
        }
    }
    if (best) {
        *out_qe = *best;
        *out_reason = AMPK_MTL_OK;
        return 1;
    }
    if (seen_policy) *out_reason = AMPK_MTL_REJ_POLICY;
    else if (seen_bad_prof) *out_reason = AMPK_MTL_REJ_BAD_PROFILE;
    else if (seen_no_allow) *out_reason = AMPK_MTL_REJ_NO_ALLOWANCE;
    else if (seen_hash_err) *out_reason = AMPK_MTL_REJ_MSL_HASH;
    else if (seen_dev) *out_reason = AMPK_MTL_REJ_UNQUALIFIED_OS;
    else *out_reason = AMPK_MTL_REJ_UNQUALIFIED_DEVICE;
    return 0;
}

/* Step 4 prefix-level eligibility and Metal budget computation (ZERO Metal framework calls). */
int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t wmode, int is_ios_on_mac,
                               const ampk_budget_info *cpu_bi, const ampk_open_opts *opts,
                               ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi,
                               uint32_t *out_reason) {
    uint32_t reason = AMPK_MTL_OK;
    if (!pi || !pi->meta || !cpu_bi || !out_qe) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_NOT_TEXT;
        return 0;
    }
    uint32_t policy = opts ? opts->metal_profile_policy : AMPK_METAL_POLICY_ANY;
    if (policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_POLICY;
        return 0;
    }
    if (ampk_meta32(pi, AMPK_M_MODEL_KIND) != AMPK_KIND_TEXT) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_NOT_TEXT;
        return 0;
    }
    ampk_metal_test_env tenv;
    MTL_HOOK_LOCK();
    tenv = g_test_env;
    MTL_HOOK_UNLOCK();

    int eff_ios_on_mac = is_ios_on_mac || (tenv.active && tenv.is_ios_on_mac);
    if (eff_ios_on_mac) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_IOS_ON_MAC;
        return 0;
    }

    ampk_metal_qual_entry qe;
    AMPK_MEMSET(&qe, 0, sizeof(qe));
    if (tenv.active && tenv.has_override_entry) {
        qe = tenv.override_entry;
        if (!tenv.skip_msl_hash_check &&
            (qe.msl_hash != AMPK_METAL_MSL_XXH64 ||
             (qe.compile_opts_tag && !mtl_str_eq(qe.compile_opts_tag, AMPK_MTL_COMPILE_TAG)))) {
            if (out_reason) *out_reason = AMPK_MTL_REJ_MSL_HASH;
            return 0;
        }
        if (!ampk_metal_qual_entry_valid(&qe)) {
            if (out_reason) *out_reason = AMPK_MTL_REJ_BAD_PROFILE;
            return 0;
        }
        if (qe.allowance_bytes == 0u) {
            if (out_reason) *out_reason = AMPK_MTL_REJ_NO_ALLOWANCE;
            return 0;
        }
        if (policy == AMPK_METAL_POLICY_STRICT_ONLY && qe.profile != AMPK_MTL_PROF_STRICT) {
            if (out_reason) *out_reason = AMPK_MTL_REJ_POLICY;
            return 0;
        }
    } else {
        char dev[64], osb[64];
        if (tenv.active && (tenv.device_model || tenv.os_build)) {
            mtl_str_copy(dev, sizeof(dev), tenv.device_model);
            mtl_str_copy(osb, sizeof(osb), tenv.os_build);
        } else {
            mtl_probe_host_ids(dev, sizeof(dev), osb, sizeof(osb));
        }
        size_t tcnt = 0u;
        const ampk_metal_qual_entry *tab = (tenv.active && tenv.custom_table)
                                               ? tenv.custom_table : ampk_metal_qual_table(&tcnt);
        if (tenv.active && tenv.custom_table) tcnt = tenv.custom_table_count;
        if (!lookup_qual_table(tab, tcnt, dev, osb, tenv.active && tenv.skip_msl_hash_check,
                               policy, &qe, &reason)) {
            if (out_reason) *out_reason = reason;
            return 0;
        }
    }

    /* Compute B_metal = B_cpu + allowance_bytes + (map_mode ? weights_size : 0), and
     * B_metal_cg = B_metal (no double-counting of mapped weights, Section 7.3 step 4). */
    uint64_t map_w = (wmode == AMPK_WEIGHTS_MAP) ? cpu_bi->mapped_weights_bytes : 0u;
    uint64_t mtl_extra = 0u, mtl_meas = 0u, mtl_tot = 0u;
    if (!ampk_add48(qe.allowance_bytes, map_w, &mtl_extra) ||
        !ampk_add48(cpu_bi->measured_bytes, mtl_extra, &mtl_meas) ||
        !ampk_add48(cpu_bi->total_bytes, mtl_extra, &mtl_tot)) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_BUDGET;
        return 0;
    }
    *out_qe = qe;
    if (out_metal_bi) {
        *out_metal_bi = *cpu_bi;
        out_metal_bi->measured_bytes = mtl_meas;
        out_metal_bi->total_bytes = mtl_tot;
        out_metal_bi->cgroup_bytes = mtl_tot;
        uint64_t mrg = mtl_tot / 20u;
        if (mrg < AMPK_MARGIN_FLOOR) mrg = AMPK_MARGIN_FLOOR;
        if (opts && opts->margin_bytes > mrg) mrg = opts->margin_bytes;
        out_metal_bi->margin_bytes = mrg;
    }
    if (out_reason) *out_reason = AMPK_MTL_OK;
    return 1;
}

static int is_quant_matrix_dt(uint32_t dt) {
    return dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0 || dt == AMPK_DT_Q4_K || dt == AMPK_DT_Q6_K;
}

/* Inspect one STEP op for Metal support, matrix dtype, reduction length and resource demand. */
static int plan_op_demand(const ampk_model *m, const uint8_t *o, const uint8_t *views, uint32_t p_cap,
                          uint64_t *dispatches, uint64_t *bindings, uint64_t *max_gx,
                          uint32_t *pipe_mask, uint32_t *out_reason) {
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE);
    uint32_t fl = ampk_le16(o + AMPK_O_FLAGS);
    uint32_t i0 = ampk_le32(o + AMPK_O_INTS);
    uint32_t i1 = ampk_le32(o + AMPK_O_INTS + 4u);
    uint32_t emb = ampk_meta32(&m->pi, AMPK_M_EMBED);
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    uint64_t gx = 1u;

    switch (op) {
        case AMPK_OP_EMBED:
            *dispatches += 1u; *bindings += 3u; gx = p_cap;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_EMBED);
            break;
        case AMPK_OP_RMSNORM:
        case AMPK_OP_LAYERNORM:
            if (i0 > AMPK_MTL_MAX_REDUCTION) { *out_reason = AMPK_MTL_REJ_REDUCTION_LEN; return 0; }
            *dispatches += 1u;
            *bindings += (op == AMPK_OP_LAYERNORM && (fl & AMPK_OPF_BIAS)) ? 4u : 3u;
            gx = p_cap;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_NORM);
            break;
        case AMPK_OP_HEAD_RMSNORM:
            if (hd > AMPK_MTL_MAX_REDUCTION) { *out_reason = AMPK_MTL_REJ_REDUCTION_LEN; return 0; }
            *dispatches += 1u; *bindings += 3u; gx = (uint64_t)p_cap * i0;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_HEAD_RMSNORM);
            break;
        case AMPK_OP_QUANT_A8:
            if (i0 > AMPK_MTL_MAX_REDUCTION) { *out_reason = AMPK_MTL_REJ_REDUCTION_LEN; return 0; }
            *dispatches += 1u; *bindings += 2u; gx = p_cap;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_QUANT_A8);
            break;
        case AMPK_OP_MATMUL: {
            uint32_t vid = ampk_le32(o + AMPK_O_VIEWS);
            const uint8_t *v = views + 32ull * vid;
            uint32_t tid = ampk_le32(v + AMPK_V_TARGET) & ~AMPK_VIEW_TENSOR;
            const uint8_t *te = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * tid;
            uint32_t dt = ampk_le16(te + 4u);
            uint32_t k = ampk_le32(te + 16u);
            uint32_t rows = ampk_le32(v + AMPK_V_ROWS);
            if (!is_quant_matrix_dt(dt)) { *out_reason = AMPK_MTL_REJ_MATRIX_DTYPE; return 0; }
            if (k > AMPK_MTL_MAX_REDUCTION) { *out_reason = AMPK_MTL_REJ_REDUCTION_LEN; return 0; }
            *dispatches += 1u;
            *bindings += (fl & AMPK_OPF_BIAS) ? 4u : 3u;
            gx = ((uint64_t)rows + 15u) / 16u;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_MATMUL_DECODE);
            if (p_cap > 1u) *pipe_mask |= (1u << AMPK_MTL_PIPE_MATMUL_PREFILL);
            break;
        }
        case AMPK_OP_ADD:
        case AMPK_OP_MUL:
        case AMPK_OP_SILU:
        case AMPK_OP_GELU:
        case AMPK_OP_SWIGLU:
            *dispatches += 1u; *bindings += 2u; gx = p_cap;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_ELEM);
            break;
        case AMPK_OP_POS_EMBED:
            (void)emb;
            *dispatches += 1u; *bindings += 3u; gx = p_cap;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_ELEM);
            break;
        case AMPK_OP_ROPE:
            *dispatches += 1u; *bindings += 4u; gx = p_cap;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_ROPE);
            break;
        case AMPK_OP_KV_WRITE:
            *dispatches += 1u; *bindings += (fl & AMPK_OPF_FUSED_ROPE) ? 4u : 2u;
            gx = (uint64_t)p_cap * kvh;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_KV_WRITE);
            break;
        case AMPK_OP_ATTN:
            if (i1 != 0u) { *out_reason = AMPK_MTL_REJ_UNSUPPORTED_OP; return 0; }
            if (hd > AMPK_MTL_MAX_REDUCTION || m->eff_ctx > AMPK_MTL_MAX_REDUCTION) {
                *out_reason = AMPK_MTL_REJ_REDUCTION_LEN; return 0;
            }
            *dispatches += 1u; *bindings += 2u; gx = (uint64_t)p_cap * heads;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_ATTN);
            break;
        case AMPK_OP_LOGITS: {
            uint32_t vid = ampk_le32(o + AMPK_O_VIEWS + 4u);
            const uint8_t *v = views + 32ull * vid;
            uint32_t tid = ampk_le32(v + AMPK_V_TARGET) & ~AMPK_VIEW_TENSOR;
            const uint8_t *te = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * tid;
            uint32_t dt = ampk_le16(te + 4u);
            uint32_t k = ampk_le32(te + 16u);
            if (!is_quant_matrix_dt(dt)) { *out_reason = AMPK_MTL_REJ_MATRIX_DTYPE; return 0; }
            if (k > AMPK_MTL_MAX_REDUCTION) { *out_reason = AMPK_MTL_REJ_REDUCTION_LEN; return 0; }
            *dispatches += 2u; *bindings += 5u;
            gx = ((uint64_t)vocab + 15u) / 16u;
            *pipe_mask |= (1u << AMPK_MTL_PIPE_QUANT_A8) | (1u << AMPK_MTL_PIPE_MATMUL_DECODE);
            break;
        }
        default:
            *out_reason = AMPK_MTL_REJ_UNSUPPORTED_OP;
            return 0;
    }
    if (gx > *max_gx) *max_gx = gx;
    return 1;
}

static uint32_t check_envelope_terms(const ampk_metal_plan_demand *d, const ampk_metal_envelope *env) {
    if (d->P > env->max_P) return AMPK_MTL_REJ_ENV_P;
    if (d->dispatches > env->max_dispatches) return AMPK_MTL_REJ_ENV_DISPATCHES;
    if (d->bindings_per_cmd > env->max_bindings_per_cmd) return AMPK_MTL_REJ_ENV_BINDINGS;
    if (d->max_grid_x > env->max_grid_x) return AMPK_MTL_REJ_ENV_GRID;
    if (d->scratch_bytes > env->max_scratch_bytes) return AMPK_MTL_REJ_ENV_SCRATCH;
    if (d->spans > env->max_spans) return AMPK_MTL_REJ_ENV_SPANS;
    if (d->wrapped_bytes > env->max_wrapped_bytes) return AMPK_MTL_REJ_ENV_WRAPPED;
    if (d->pipelines > env->max_pipelines) return AMPK_MTL_REJ_ENV_PIPELINES;
    if (d->vocab > env->max_vocab) return AMPK_MTL_REJ_ENV_VOCAB;
    return AMPK_MTL_OK;
}

/* Step 9 full-plan eligibility & 9-term envelope validator (ZERO Metal object creation). */
int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env,
                             ampk_metal_plan_demand *out_demand, uint32_t *out_reason) {
    uint32_t reason = AMPK_MTL_OK;
    if (out_demand) AMPK_MEMSET(out_demand, 0, sizeof(*out_demand));
    if (!m || !env || !m->pi.meta || !m->tensors_sec || !m->plan_sec || !m->memplan_sec ||
        ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_TEXT || m->step_op_count == 0u) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_NOT_TEXT;
        return 0;
    }
    uint32_t p_cap = ampk_meta32(&m->pi, AMPK_M_P);
    uint32_t emb = ampk_meta32(&m->pi, AMPK_M_EMBED);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    uint32_t kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
    if (emb > AMPK_MTL_MAX_REDUCTION || hd == 0u || hd > AMPK_MTL_MAX_HEAD_DIM ||
        (hd & 15u) != 0u || (kv_fmt == AMPK_DT_Q8_0 && (hd & 31u) != 0u) ||
        m->eff_ctx > AMPK_MTL_MAX_REDUCTION) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_REDUCTION_LEN;
        return 0;
    }

    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
    const uint8_t *views = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np;
    const uint8_t *ops = views + 32ull * nv;
    uint64_t dispatches = 0u, bindings = 0u, max_gx = 1u;
    uint32_t pipe_mask = (1u << AMPK_MTL_PIPE_ARGMAX) | (1u << AMPK_MTL_PIPE_PROBE_MATH);

    for (uint32_t idx = 0u; idx < m->step_op_count; idx++) {
        const uint8_t *o = ops + 64ull * (m->step_first_op + idx);
        if (!plan_op_demand(m, o, views, p_cap, &dispatches, &bindings, &max_gx, &pipe_mask, &reason)) {
            if (out_reason) *out_reason = reason;
            return 0;
        }
    }

    uint32_t nspans = ampk_le32(m->tensors_sec + 4u);
    uint64_t wrapped = 0u;
    if (!ampk_add48(m->lay.r5_off, m->weights_size, &wrapped)) {
        if (out_reason) *out_reason = AMPK_MTL_REJ_ENV_WRAPPED;
        return 0;
    }
    ampk_metal_plan_demand dem;
    dem.P = p_cap;
    dem.dispatches = (dispatches > UINT32_MAX) ? UINT32_MAX : (uint32_t)dispatches;
    dem.bindings_per_cmd = (bindings > UINT32_MAX) ? UINT32_MAX : (uint32_t)bindings;
    dem.max_grid_x = (max_gx > UINT32_MAX) ? UINT32_MAX : (uint32_t)max_gx;
    dem.scratch_bytes = m->lay.r4_size;
    dem.spans = nspans + 1u;
    dem.wrapped_bytes = wrapped;
    (void)pipe_mask;
    /* Step 9 unconditionally creates and probes all AMPK_MTL_PIPELINE_COUNT pipelines (Section 7.4). */
    dem.pipelines = AMPK_MTL_PIPELINE_COUNT;
    dem.vocab = vocab;
    if (out_demand) *out_demand = dem;

    if (dispatches > UINT32_MAX) reason = AMPK_MTL_REJ_ENV_DISPATCHES;
    else if (bindings > UINT32_MAX) reason = AMPK_MTL_REJ_ENV_BINDINGS;
    else if (max_gx > UINT32_MAX) reason = AMPK_MTL_REJ_ENV_GRID;
    else reason = check_envelope_terms(&dem, env);

    if (out_reason) *out_reason = reason;
    return reason == AMPK_MTL_OK;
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
    uint64_t map_w = (m->weights_mode == AMPK_WEIGHTS_MAP) ? m->weights_size : 0u;
    int check_fp = ampk_metal_test_has_footprint_hook();

    if (!ampk_metal_qual_entry_valid(qe)) {
        reason = AMPK_MTL_REJ_BAD_PROFILE;
        msg = "invalid Metal qualification profile or binding";
        goto fail;
    }
    if (!ampk_metal_plan_eligible(m, &qe->env, NULL, &reason)) {
        msg = "plan outside Metal eligibility or envelope";
        goto fail;
    }
    if (!ampk_metal_test_skip_msl_hash() &&
        (qe->msl_hash != AMPK_METAL_MSL_XXH64 ||
         !qe->compile_opts_tag || !mtl_str_eq(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG))) {
        reason = AMPK_MTL_REJ_MSL_HASH;
        msg = "Metal MSL hash or compile options tag mismatch";
        goto fail;
    }
    if (check_fp && !ampk_metal_test_measure_footprint(&fp_before)) {
        reason = AMPK_MTL_REJ_FOOTPRINT;
        rc = AMPK_ERR_MEMORY;
        msg = "Metal init footprint query failed";
        goto fail;
    }

    created = 1u;
    if (out_obj_created) *out_obj_created = 1;
    ampk_metal_test_notify_create();

    uint32_t live_fam = 0u;
    const char *live_name = NULL;
    if (ampk_metal_test_get_live_device_mock(&live_fam, &live_name)) {
        if (live_fam != qe->highest_apple_gpu_family || !mtl_str_eq(live_name, qe->mtl_device_name)) {
            reason = AMPK_MTL_REJ_DEVICE_BIND;
            msg = "live Metal device family or name mismatch";
            goto fail;
        }
    }

    uint64_t max_buf = ampk_metal_test_get_max_buf_hook();
    if (m->lay.r5_off == 0u || (max_buf > 0u && m->lay.r5_off > max_buf)) {
        reason = AMPK_MTL_REJ_MAX_BUF_LEN;
        msg = "slab exceeds Metal maxBufferLength";
        goto fail;
    }
    uint32_t nt = ampk_le32(m->tensors_sec);
    uint32_t ns = ampk_le32(m->tensors_sec + 4u);
    const uint8_t *sp = m->tensors_sec + AMPK_TENSORS_HEADER + 64ull * nt;
    for (uint32_t i = 0u; i < ns; i++) {
        uint64_t ssz = ampk_le64(sp + 16ull * i + 8u);
        if (ssz == 0u || (max_buf > 0u && ssz > max_buf)) {
            reason = AMPK_MTL_REJ_MAX_BUF_LEN;
            msg = "weight span exceeds Metal maxBufferLength";
            goto fail;
        }
    }
    if (!ampk_add48(qe->allowance_bytes, map_w, &limit)) {
        reason = AMPK_MTL_REJ_FOOTPRINT;
        rc = AMPK_ERR_MEMORY;
        msg = "Metal init footprint allowance overflow";
        goto fail;
    }
    if (check_fp) {
        uint64_t fp_after = 0u;
        int ok1 = ampk_metal_test_measure_footprint(&fp_after);
        if (!ok1 || (fp_after > fp_before && (fp_after - fp_before) > limit)) {
            /* Repeat footprint measurement once before deciding; fail closed on query failure (Section 7.3 step 9). */
            int ok2 = ampk_metal_test_measure_footprint(&fp_after);
            if (!ok2 || (fp_after > fp_before && (fp_after - fp_before) > limit)) {
                reason = AMPK_MTL_REJ_FOOTPRINT;
                rc = AMPK_ERR_MEMORY;
                msg = "Metal init footprint exceeded allowance";
                goto fail;
            }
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

int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) {
    if (!m || !m->metal_ctx) return AMPK_ERR_BACKEND;
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    if (ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_STEP)) return AMPK_ERR_BACKEND;
    return ampk_exec_step(m, pos, n, run_terminal);
}

int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    if (!m || !m->metal_ctx || !out_token) return AMPK_ERR_BACKEND;
    ampk_mtl_gpu_ctrl *ctrl = (ampk_mtl_gpu_ctrl *)(void *)(m->slab_base + m->lay.r0_gpu_off);
    AMPK_MEMSET(ctrl, 0, sizeof(*ctrl));
    if (ampk_metal_test_consume_cmd_err(AMPK_MTL_CMD_ERR_SAMPLE)) return AMPK_ERR_BACKEND;
    const float *logits = (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    if (!logits || vocab == 0u) return AMPK_ERR_BACKEND;
    if (!ampk_is_finite(logits[0])) return AMPK_ERR_NONFINITE;
    float best_v = logits[0];
    uint32_t best_i = 0u;
    for (uint32_t i = 1u; i < vocab; i++) {
        float v = logits[i];
        if (!ampk_is_finite(v)) return AMPK_ERR_NONFINITE;
        if (v > best_v) {
            best_v = v;
            best_i = i;
        }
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
    (void)m; (void)pos; (void)n; (void)run_terminal;
    return AMPK_ERR_BACKEND;
}
__attribute__((weak))
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) {
    (void)m; (void)out_token;
    return AMPK_ERR_BACKEND;
}
__attribute__((weak))
void ampk_metal_close(ampk_model *m) {
    if (m) {
        m->metal_ctx = NULL;
        m->metal_active = 0u;
        m->metal_stats.active = 0u;
        m->metal_stats.profile = AMPK_MTL_PROF_NONE;
    }
}
#endif /* !defined(__APPLE__) */

#if defined(__clang__)
#pragma clang attribute pop
#endif

#endif /* !defined(__wasm__) */
