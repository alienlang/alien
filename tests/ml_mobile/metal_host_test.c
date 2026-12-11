/* Portable host tests for AMPK Metal Step 4/9/10 eligibility, 9-term envelope validation,
 * admission fallback, ledger shrink vs post-creation residual retention, maxBufferLength,
 * footprint retry/overrun, and forced STEP vs sample command-buffer errors
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.3, 7.3, 7.4 and 8.4). Runs on Linux and macOS. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include "ampk.h"
#include "ampk_metal.h"
#include "ampk_rt_internal.h"

#define CHECK(cond, msg)                                                      \
    do {                                                                      \
        if (!(cond)) {                                                        \
            fprintf(stderr, "[FAIL] metal_host_test:%d: %s\n", __LINE__, msg);\
            return 1;                                                         \
        }                                                                     \
    } while (0)

static int g_create_calls = 0;

static void on_metal_create(void *ctx) {
    (void)ctx;
    g_create_calls++;
}

typedef struct {
    uint64_t val;
    int valid;
} avail_box;

static uint64_t avail_hook_fn(void *ctx, int *valid) {
    avail_box *b = (avail_box *)ctx;
    *valid = b->valid;
    return b->val;
}

typedef struct {
    uint64_t vals[4];
    int count;
    int idx;
} fp_seq;

static int fp_seq_fn(void *ctx, uint64_t *out) {
    fp_seq *s = (fp_seq *)ctx;
    if (s->idx >= s->count) {
        *out = s->vals[s->count - 1];
    } else {
        *out = s->vals[s->idx];
    }
    s->idx++;
    return 1;
}

static int fp_seq_fail_after_n(void *ctx, uint64_t *out) {
    fp_seq *s = (fp_seq *)ctx;
    if (s->idx >= s->count) {
        s->idx++;
        return 0;
    }
    *out = s->vals[s->idx++];
    return 1;
}

static void reset_all_hooks(void) {
    ampk_metal_test_set_env_hook(NULL);
    ampk_metal_test_set_max_buf_hook(0u);
    ampk_metal_test_set_cmd_err_hook(AMPK_MTL_CMD_ERR_NONE, 0);
    ampk_metal_test_set_create_cb(on_metal_create, NULL);
    ampk_metal_test_set_footprint_hook(NULL, NULL);
    ampk_test_set_avail_hook(NULL, NULL);
    ampk_test_set_cgroup_hook(NULL, NULL);
    g_create_calls = 0;
}

static ampk_metal_envelope generous_env(void) {
    ampk_metal_envelope e;
    e.max_P = 512u;
    e.max_dispatches = 4096u;
    e.max_bindings_per_cmd = 16384u;
    e.max_grid_x = 1048576u;
    e.max_scratch_bytes = 64ull * 1024ull * 1024ull;
    e.max_spans = 64u;
    e.max_wrapped_bytes = 512ull * 1024ull * 1024ull;
    e.max_pipelines = AMPK_MTL_PIPELINE_COUNT;
    e.max_vocab = 262144u;
    return e;
}

static ampk_metal_ftz_params valid_ftz_params(void) {
    ampk_metal_ftz_params p;
    memset(&p, 0, sizeof(p));
    /* Matches Apple Silicon Metal 3.2 (MTLMathModeSafe) hardware FTZ 5-tuple. */
    p.input_daz = 1u;
    p.tininess_rule = AMPK_FTZ_TINY_BEFORE_ROUNDING;
    p.compare_daz = 1u;
    p.daz_sign = AMPK_FTZ_SIGN_SIGNED;
    p.ftz_sign = AMPK_FTZ_SIGN_SIGNED;
    return p;
}

static ampk_metal_qual_entry make_qual_entry(const char *pfx, uint32_t profile, uint32_t fam,
                                             const char *dev_name, uint64_t allow, ampk_metal_envelope env) {
    ampk_metal_qual_entry e;
    memset(&e, 0, sizeof(e));
    e.device_model_prefix = pfx;
    e.gpu_family = "Apple9";
    e.os_build = "24D81";
    e.msl_hash = AMPK_METAL_MSL_XXH64;
    e.compile_opts_tag = AMPK_MTL_COMPILE_TAG;
    e.allowance_bytes = allow;
    e.profile = profile;
    e.highest_apple_gpu_family = fam;
    e.mtl_device_name = dev_name;
    if (profile == AMPK_MTL_PROF_FTZ_V1) e.ftz = valid_ftz_params();
    e.env = env;
    return e;
}

static uint64_t default_metal_allow(void) {
#if defined(__APPLE__)
    /* First Metal shader compile on live macOS allocates compiler scratch in phys_footprint. */
    return 64ull * 1024ull * 1024ull;
#else
    return 16ull * 1024ull * 1024ull;
#endif
}

static ampk_metal_test_env make_override_env(uint64_t allowance, ampk_metal_envelope env) {
    ampk_metal_test_env te;
    memset(&te, 0, sizeof(te));
    te.active = 1;
    te.device_model = "Mac16,1";
    te.os_build = "24D81";
    te.has_override_entry = 1;
    te.skip_msl_hash_check = 0;
#if defined(__APPLE__)
    te.override_entry = make_qual_entry("Mac16,", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9,
                                        "Apple M4 Pro", allowance, env);
    te.has_live_device_mock = 1;
    te.live_gpu_family = AMPK_MTL_FAMILY_APPLE9;
    te.live_device_name = "Apple M4 Pro";
#else
    te.override_entry = make_qual_entry("Mac16,", AMPK_MTL_PROF_STRICT, AMPK_MTL_FAMILY_APPLE9,
                                        "Apple M4 Pro", allowance, env);
#endif
    return te;
}

typedef struct {
    int fd;
    uint64_t sz;
} file_rd_ctx;

static int file_read_at(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *out_n) {
    file_rd_ctx *c = (file_rd_ctx *)ctx;
    ssize_t r = pread(c->fd, dst, n, (off_t)off);
    if (r < 0) return -1;
    *out_n = (size_t)r;
    return 0;
}

static int file_size_fn(void *ctx, uint64_t *out_sz) {
    *out_sz = ((file_rd_ctx *)ctx)->sz;
    return 0;
}

static int budget_for_path(const char *path, const ampk_open_opts *opts, ampk_budget_info *out, ampk_err *e) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) return AMPK_ERR_FORMAT;
    struct stat st;
    if (fstat(fd, &st) != 0 || st.st_size < 0) { close(fd); return AMPK_ERR_FORMAT; }
    file_rd_ctx fc = {fd, (uint64_t)st.st_size};
    ampk_reader rd = {file_read_at, NULL, file_size_fn, &fc};
    int rc = ampk_budget(&rd, opts, out, e);
    close(fd);
    return rc;
}

static int check_ledger_eq(uint64_t want_b, uint64_t want_cg) {
    uint64_t rb = 1u, rcg = 1u;
    ampk_test_ledger_totals(&rb, &rcg);
    return rb == want_b && rcg == want_cg;
}

/* Deterministic STRICT expectation: on Apple Silicon (FTZ hardware), STRICT passes Step 4 selection
 * and Step 9 device binding then MUST fail closed at Step 9's subnormal probe (AMPK_MTL_REJ_PROBE)
 * while retaining the Metal residual in the ledger; on Linux stubs (and non-arm64 hosts), STRICT
 * MUST activate directly. */
static int check_strict_open_result(ampk_model *m, const ampk_budget_info *cbi, const ampk_budget_info *mbi) {
    ampk_metal_open_stats st;
    if (ampk_metal_open_stats_get(m, &st) != AMPK_OK) return 0;
#if defined(__APPLE__) && defined(__aarch64__)
    return ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE &&
           st.active == 0u && st.profile == AMPK_MTL_PROF_NONE &&
           st.object_created == 1u && st.fallback_reason == AMPK_MTL_REJ_PROBE &&
           st.residual_bytes == mbi->total_bytes - cbi->total_bytes && st.residual_bytes > 0u &&
           check_ledger_eq(mbi->total_bytes, mbi->cgroup_bytes);
#else
    (void)cbi;
    (void)mbi;
    return ampk_metal_active_profile(m) == AMPK_MTL_PROF_STRICT &&
           st.active == 1u && st.profile == AMPK_MTL_PROF_STRICT;
#endif
}

/* Test 1: Step 4 qualification table, unlisted OS build, unlisted device, MSL hash, 0 allowance, iOS-on-Mac. */
static int test_prefix_qualification(const char *q_path) {
    reset_all_hooks();
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;

    ampk_budget_info cpu_bi;
    ampk_err err = {0, NULL};
    opts.backend = AMPK_BACKEND_CPU;
    CHECK(budget_for_path(q_path, &opts, &cpu_bi, &err) == AMPK_OK, "cpu budget failed");

    /* Built-in empty table: preferred -> CPU (0 creates), required -> AMPK_ERR_UNSUPPORTED (0 creates). */
    ampk_model *m = NULL;
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && m == NULL, "empty table req");
    CHECK(g_create_calls == 0 && check_ledger_eq(0u, 0u), "empty table req side effects");

    /* Mock table with qualified Mac16, / 24D81; test unlisted OS build 25Z999. */
    ampk_metal_qual_entry tab[1];
    tab[0] = make_qual_entry("Mac16,", AMPK_MTL_PROF_STRICT, AMPK_MTL_FAMILY_APPLE9,
                             "Apple M4 Pro", 16ull * 1024ull * 1024ull, generous_env());

    ampk_metal_test_env te;
    memset(&te, 0, sizeof(te));
    te.active = 1;
    te.device_model = "Mac16,1";
    te.os_build = "25Z999";
    te.custom_table = tab;
    te.custom_table_count = 1u;
    ampk_metal_test_set_env_hook(&te);

    ampk_metal_open_stats st;
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "unlisted os pref open");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK, "stats get");
    CHECK(st.active == 0u && st.object_created == 0u && g_create_calls == 0, "unlisted os 0 metal");
    CHECK(st.fallback_reason == AMPK_MTL_REJ_UNQUALIFIED_OS, "unlisted os reason");
    CHECK(check_ledger_eq(cpu_bi.total_bytes, cpu_bi.cgroup_bytes), "unlisted os ledger");
    ampk_close(m);
    CHECK(check_ledger_eq(0u, 0u), "unlisted os close ledger");

    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "unlisted os req");

    /* Unlisted device model. */
    te.device_model = "Mac12,1";
    te.os_build = "24D81";
    ampk_metal_test_set_env_hook(&te);
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "unlisted dev pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_UNQUALIFIED_DEVICE, "dev reason");
    CHECK(g_create_calls == 0, "unlisted dev 0 creates");
    ampk_close(m);

    /* Mismatched MSL hash, mismatched compile_opts_tag, 0 allowance, and iOS-on-Mac rejection. */
    ampk_metal_test_env oe = make_override_env(16ull * 1024ull * 1024ull, generous_env());
    oe.override_entry.msl_hash = AMPK_METAL_MSL_XXH64 ^ 0x1ull;
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "bad hash pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_MSL_HASH &&
          st.object_created == 0u && g_create_calls == 0, "hash reason 0 creates");
    ampk_close(m);

    oe.override_entry.msl_hash = AMPK_METAL_MSL_XXH64;
    oe.override_entry.compile_opts_tag = "fast-math";
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "bad tag pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_MSL_HASH &&
          st.object_created == 0u && g_create_calls == 0, "tag reason 0 creates");
    ampk_close(m);

    /* NULL compile_opts_tag in override entry must also fail closed with AMPK_MTL_REJ_BAD_PROFILE. */
    oe.override_entry.compile_opts_tag = NULL;
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "null tag pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_BAD_PROFILE &&
          st.object_created == 0u && g_create_calls == 0, "null tag reason 0 creates");
    ampk_close(m);
    /* The prefix-level check itself rejects the NULL tag (the init-level check would otherwise mask it): the
     * preferred budget stays B_cpu instead of adding the 16 MiB Metal allowance. */
    ampk_budget_info nt_bi;
    CHECK(budget_for_path(q_path, &opts, &nt_bi, &err) == AMPK_OK && nt_bi.total_bytes == cpu_bi.total_bytes,
          "null tag prefix rejects (B_metal == B_cpu)");

    oe.override_entry.compile_opts_tag = AMPK_MTL_COMPILE_TAG;
    oe.override_entry.allowance_bytes = 0u;
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "0 allow pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_NO_ALLOWANCE, "allow reason");
    ampk_close(m);

    oe.override_entry.allowance_bytes = 16ull * 1024ull * 1024ull;
    oe.is_ios_on_mac = 1;
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "ios-on-mac pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_IOS_ON_MAC, "ios-on-mac reason");
    CHECK(g_create_calls == 0, "ios-on-mac 0 creates");
    ampk_close(m);
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "ios-on-mac req");
    CHECK(check_ledger_eq(0u, 0u), "prefix test clean ledger");
    return 0;
}

/* Test 2: ampk_budget COPY/MAP non-double-counted B_cg, ceiling & injected available between B_cpu and B_metal. */
static int test_budget_and_step4_admission(const char *q_path) {
    reset_all_hooks();
    const uint64_t allow = 16ull * 1024ull * 1024ull;
    ampk_metal_test_env oe = make_override_env(allow, generous_env());
    ampk_metal_test_set_env_hook(&oe);

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    ampk_budget_info cpu_c, mtl_c, cpu_m, mtl_m;
    ampk_err err = {0, NULL};

    opts.weights = AMPK_WEIGHTS_COPY;
    opts.backend = AMPK_BACKEND_CPU;
    CHECK(budget_for_path(q_path, &opts, &cpu_c, &err) == AMPK_OK, "copy cpu budget");
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(budget_for_path(q_path, &opts, &mtl_c, &err) == AMPK_OK, "copy metal budget");
    CHECK(mtl_c.total_bytes == cpu_c.total_bytes + allow, "copy B_metal");
    CHECK(mtl_c.measured_bytes == cpu_c.measured_bytes + allow, "copy measured_bytes");
    CHECK(mtl_c.owned_bytes == cpu_c.owned_bytes && mtl_c.mapped_weights_bytes == 0u, "copy owned/map");
    CHECK(mtl_c.cgroup_bytes == mtl_c.total_bytes, "copy B_metal_cg");

    opts.weights = AMPK_WEIGHTS_MAP;
    opts.backend = AMPK_BACKEND_CPU;
    CHECK(budget_for_path(q_path, &opts, &cpu_m, &err) == AMPK_OK, "map cpu budget");
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(budget_for_path(q_path, &opts, &mtl_m, &err) == AMPK_OK, "map metal budget");
    CHECK(mtl_m.mapped_weights_bytes > 0u, "map weights > 0");
    CHECK(mtl_m.total_bytes == cpu_m.total_bytes + allow + mtl_m.mapped_weights_bytes, "map B_metal");
    CHECK(mtl_m.measured_bytes == cpu_m.measured_bytes + allow + mtl_m.mapped_weights_bytes, "map measured");
    CHECK(mtl_m.cgroup_bytes == mtl_m.total_bytes, "map B_metal_cg must NOT double-count mapped weights");
    CHECK(mtl_m.cgroup_bytes != mtl_m.total_bytes + mtl_m.mapped_weights_bytes, "no double count");

    /* Ceiling strictly between B_cpu and B_metal. */
    opts.weights = AMPK_WEIGHTS_COPY;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = cpu_c.total_bytes + (allow / 2u);
    ampk_model *m = NULL;
    ampk_metal_open_stats st;

    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "ceil pref fallback");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.active == 0u, "ceil pref inactive");
    CHECK(st.fallback_reason == AMPK_MTL_REJ_BUDGET && g_create_calls == 0, "ceil pref 0 creates");
    CHECK(check_ledger_eq(cpu_c.total_bytes, cpu_c.cgroup_bytes), "ceil pref ledger B_cpu");
    ampk_close(m);

    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_MEMORY && g_create_calls == 0, "ceil req mem");
    CHECK(check_ledger_eq(0u, 0u), "ceil req ledger 0");

    /* Injected available strictly between B_cpu + margin(B_cpu) and B_metal + margin(B_metal). */
    opts.disable_avail_check = 0u;
    opts.memory_ceiling = 0u;
    avail_box av = {cpu_c.total_bytes + cpu_c.margin_bytes + 4096u, 1};
    avail_box cg = {0u, 0};
    CHECK(av.val < mtl_c.total_bytes + mtl_c.margin_bytes, "avail strictly below metal need");
    ampk_test_set_avail_hook(avail_hook_fn, &av);
    ampk_test_set_cgroup_hook(avail_hook_fn, &cg);

    opts.backend = AMPK_BACKEND_AUTO;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "avail auto fallback");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.active == 0u && st.fallback_reason == AMPK_MTL_REJ_BUDGET, "avail auto reason");
    CHECK(g_create_calls == 0 && check_ledger_eq(cpu_c.total_bytes, cpu_c.cgroup_bytes), "avail auto 0 creates");
    ampk_close(m);

    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_MEMORY && g_create_calls == 0, "avail req mem");
    CHECK(check_ledger_eq(0u, 0u), "budget test clean ledger");
    return 0;
}

/* Test 3: Exceed each of the 9 envelope limits ONE BY ONE before any Metal object is created. */
static int test_envelope_9_terms(const char *q_path) {
    reset_all_hooks();
    const uint64_t allow = 16ull * 1024ull * 1024ull;
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    opts.backend = AMPK_BACKEND_CPU;

    ampk_model *ref = NULL;
    ampk_err err = {0, NULL};
    CHECK(ampk_open_path(q_path, &opts, &ref, &err) == AMPK_OK, "open ref model");
    ampk_metal_envelope gen = generous_env();
    ampk_metal_plan_demand dem;
    uint32_t r0 = 99u;
    CHECK(ampk_metal_plan_eligible(ref, &gen, &dem, &r0) == 1 && r0 == AMPK_MTL_OK, "ref plan eligible");
    CHECK(dem.P > 0u && dem.dispatches > 0u && dem.bindings_per_cmd > 0u && dem.max_grid_x > 0u &&
          dem.scratch_bytes > 0u && dem.spans >= 2u && dem.wrapped_bytes > 0u && dem.pipelines >= 4u &&
          dem.vocab > 0u, "all 9 demand terms positive");
    uint32_t want_v_gx = (dem.vocab + 15u) / 16u;
    CHECK(dem.max_grid_x >= want_v_gx && dem.max_grid_x < ((dem.vocab + 3u) / 4u),
          "decode/LOGITS max_grid_x tracks 16 rows/TG encoder formula");
    ampk_close(ref);

    ampk_budget_info cpu_copy, cpu_map;
    opts.weights = AMPK_WEIGHTS_COPY;
    CHECK(budget_for_path(q_path, &opts, &cpu_copy, &err) == AMPK_OK, "cpu copy budget");
    opts.weights = AMPK_WEIGHTS_MAP;
    CHECK(budget_for_path(q_path, &opts, &cpu_map, &err) == AMPK_OK, "cpu map budget");

    for (uint32_t term = 0u; term < 9u; term++) {
        ampk_metal_envelope e = gen;
        uint32_t want_reason = AMPK_MTL_REJ_ENV_P + term;
        if (term == 0u) e.max_P = dem.P - 1u;
        else if (term == 1u) e.max_dispatches = dem.dispatches - 1u;
        else if (term == 2u) e.max_bindings_per_cmd = dem.bindings_per_cmd - 1u;
        else if (term == 3u) e.max_grid_x = dem.max_grid_x - 1u;
        else if (term == 4u) e.max_scratch_bytes = dem.scratch_bytes - 1u;
        else if (term == 5u) e.max_spans = dem.spans - 1u;
        else if (term == 6u) e.max_wrapped_bytes = dem.wrapped_bytes - 1u;
        else if (term == 7u) e.max_pipelines = dem.pipelines - 1u;
        else e.max_vocab = dem.vocab - 1u;

        ampk_metal_test_env oe = make_override_env(allow, e);
        ampk_metal_test_set_env_hook(&oe);

        /* Verify COPY mode (and MAP mode for terms 5 & 6 to check B_cg recomputation on ledger shrink!). */
        uint32_t wmode = (term == 5u || term == 6u) ? AMPK_WEIGHTS_MAP : AMPK_WEIGHTS_COPY;
        const ampk_budget_info *want_bi = (wmode == AMPK_WEIGHTS_MAP) ? &cpu_map : &cpu_copy;
        opts.weights = wmode;
        opts.backend = AMPK_BACKEND_METAL_PREFERRED;
        g_create_calls = 0;
        ampk_model *m = NULL;
        CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "env pref fallback");
        ampk_metal_open_stats st;
        CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK, "env stats get");
        CHECK(st.active == 0u && st.object_created == 0u && g_create_calls == 0, "env 0 metal objects");
        CHECK(st.fallback_reason == want_reason && st.residual_bytes == 0u, "env exact distinct reason");
        CHECK(check_ledger_eq(want_bi->total_bytes, want_bi->cgroup_bytes), "env ledger shrunk to B_cpu/B_cpu_cg");
        ampk_close(m);
        CHECK(check_ledger_eq(0u, 0u), "env close ledger");

        opts.backend = AMPK_BACKEND_METAL_REQUIRED;
        CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "env req reject");
        CHECK(check_ledger_eq(0u, 0u), "env req ledger 0");
    }
    return 0;
}

/* Test 4: F16/F32 matrix weight rejection, K > 2^20 & eff_ctx > 2^20 reduction length, unsupported ops. */
static int test_plan_dtype_and_reduction(const char *q_path, const char *f16_path, const char *f32_path) {
    reset_all_hooks();
    ampk_metal_test_env oe = make_override_env(16ull * 1024ull * 1024ull, generous_env());
    ampk_metal_test_set_env_hook(&oe);

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 1u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;

    const char *bad_paths[2] = {f16_path, f32_path};
    for (int i = 0; i < 2; i++) {
        ampk_budget_info cbi;
        ampk_err err = {0, NULL};
        opts.backend = AMPK_BACKEND_CPU;
        CHECK(budget_for_path(bad_paths[i], &opts, &cbi, &err) == AMPK_OK, "bad dt cpu budget");

        g_create_calls = 0;
        ampk_model *m = NULL;
        opts.backend = AMPK_BACKEND_METAL_PREFERRED;
        CHECK(ampk_open_path(bad_paths[i], &opts, &m, &err) == AMPK_OK, "bad dt pref open");
        ampk_metal_open_stats st;
        CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK, "bad dt stats");
        CHECK(st.active == 0u && st.object_created == 0u && g_create_calls == 0, "bad dt 0 creates");
        CHECK(st.fallback_reason == AMPK_MTL_REJ_MATRIX_DTYPE, "bad dt reason");
        CHECK(check_ledger_eq(cbi.total_bytes, cbi.cgroup_bytes), "bad dt ledger shrunk");
        ampk_close(m);

        opts.backend = AMPK_BACKEND_METAL_REQUIRED;
        CHECK(ampk_open_path(bad_paths[i], &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "bad dt req");
    }

    /* Direct ampk_metal_plan_eligible checks for K > 2^20, eff_ctx > 2^20, unsupported op & non-text kind. */
    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    opts.backend = AMPK_BACKEND_CPU;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK, "open q for direct checks");
    ampk_metal_envelope gen = generous_env();
    ampk_model fake = *m;
    uint32_t r = 0u;

    /* 1. eff_ctx > 2^20 -> AMPK_MTL_REJ_REDUCTION_LEN. */
    fake.eff_ctx = AMPK_MTL_MAX_REDUCTION + 1u;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN, "eff_ctx > 2^20");
    fake.eff_ctx = m->eff_ctx;

    /* 2. K > 2^20 in MATMUL tensor -> AMPK_MTL_REJ_REDUCTION_LEN. */
    size_t tsz = (size_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    uint8_t *tcopy = (uint8_t *)malloc(tsz);
    CHECK(tcopy != NULL, "malloc tcopy");
    memcpy(tcopy, m->tensors_sec, tsz);
    uint32_t nt = ampk_le32(tcopy);
    for (uint32_t ti = 0u; ti < nt; ti++) {
        uint8_t *te = tcopy + AMPK_TENSORS_HEADER + 64u * ti;
        uint32_t dt = ampk_le16(te + 4u);
        if (dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0) {
            uint32_t big_k = AMPK_MTL_MAX_REDUCTION + 32u;
            ampk_store_u32(te + 16u, big_k);
        }
    }
    fake.tensors_sec = tcopy;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN, "K > 2^20");
    fake.tensors_sec = m->tensors_sec;
    free(tcopy);

    /* 3. Unsupported opcode (LOGIT_RULES) -> AMPK_MTL_REJ_UNSUPPORTED_OP; also check max_pipelines=11
     * rejects even a plan missing HEAD_RMSNORM (Step 9 compiles all 12 pipelines, Neon H2 / Opus M1). */
    ampk_metal_envelope p11 = generous_env();
    p11.max_pipelines = AMPK_MTL_PIPELINE_COUNT - 1u;
    ampk_metal_plan_demand pdem;
    CHECK(ampk_metal_plan_eligible(m, &p11, &pdem, &r) == 0 && r == AMPK_MTL_REJ_ENV_PIPELINES &&
          pdem.pipelines == AMPK_MTL_PIPELINE_COUNT, "max_pipelines=11 rejects subset plan");

    size_t psz = (size_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
    uint8_t *pcopy = (uint8_t *)malloc(psz);
    CHECK(pcopy != NULL, "malloc pcopy");
    memcpy(pcopy, m->plan_sec, psz);
    uint32_t np = ampk_le32(pcopy + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(pcopy + AMPK_P_VIEWS);
    uint8_t *op0 = pcopy + AMPK_PLAN_HEADER + 16u * np + 32u * nv;
    ampk_store_u16(op0 + AMPK_O_OPCODE, AMPK_OP_LOGIT_RULES);
    fake.plan_sec = pcopy;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_UNSUPPORTED_OP, "bad op");
    free(pcopy);

    /* 4. Non-text kind -> AMPK_MTL_REJ_NOT_TEXT; head_dim > 256 -> AMPK_MTL_REJ_REDUCTION_LEN. */
    uint8_t mcopy[AMPK_META_PREFIX_BYTES];
    memcpy(mcopy, m->pi.meta, sizeof(mcopy));
    ampk_store_u32(mcopy + AMPK_M_MODEL_KIND, AMPK_KIND_VAD);
    fake = *m;
    fake.pi.meta = mcopy;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_NOT_TEXT, "non-text kind");

    memcpy(mcopy, m->pi.meta, sizeof(mcopy));
    ampk_store_u32(mcopy + AMPK_M_HEAD_DIM, 512u);
    fake = *m;
    fake.pi.meta = mcopy;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN, "head_dim > 256");
    static const uint32_t hd_case[5] = {256u, 257u, 0u, 24u, 40u};
    for (int i = 0; i < 5; i++) {
        memcpy(mcopy, m->pi.meta, sizeof(mcopy));
        ampk_store_u32(mcopy + AMPK_M_HEAD_DIM, hd_case[i]);
        fake = *m;
        fake.pi.meta = mcopy;
        r = AMPK_MTL_OK;
        int ok = ampk_metal_plan_eligible(&fake, &gen, NULL, &r);
        CHECK(i == 0 ? (r != AMPK_MTL_REJ_REDUCTION_LEN) : (ok == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN),
              "head_dim cap & mod-16 boundary (256 passes; 257, 0, 24, 40 rejected)");
    }
    memcpy(mcopy, m->pi.meta, sizeof(mcopy));
    ampk_store_u32(mcopy + AMPK_M_KV_FORMAT, AMPK_DT_Q8_0);
    ampk_store_u32(mcopy + AMPK_M_HEAD_DIM, 48u);
    fake = *m;
    fake.pi.meta = mcopy;
    r = AMPK_MTL_OK;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN,
          "Q8_0 KV rejects head_dim=48 (not multiple of 32)");

    ampk_close(m);
    CHECK(check_ledger_eq(0u, 0u), "dtype/reduction clean ledger");
    return 0;
}

#if !defined(__APPLE__) || (AMPK_METAL_MSL_LEN > 0u)
/* Helper for Test 5: direct ampk_metal_init tag/overflow/span-maxbuf/zero-size guards. */
static int test_direct_init_and_span_maxbuf(const char *q_path, const ampk_metal_test_env *oe) {
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    opts.weights = AMPK_WEIGHTS_COPY;
    opts.backend = AMPK_BACKEND_CPU;
    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "direct init checks open");
    ampk_model fake = *m;
    int obj_c = 0;
    ampk_metal_qual_entry bad_tag_qe = oe->override_entry;
    bad_tag_qe.compile_opts_tag = "fast-math";
    CHECK(ampk_metal_init(&fake, &bad_tag_qe, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 0 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MSL_HASH, "direct init bad tag rejected");
    bad_tag_qe.compile_opts_tag = NULL;
    CHECK(ampk_metal_init(&fake, &bad_tag_qe, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 0 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_BAD_PROFILE, "direct init null tag rejected");

    fp_seq fp_ok = {{100ull << 20, 100ull << 20, 100ull << 20, 0u}, 3, 0};
    ampk_metal_test_set_footprint_hook(fp_seq_fn, &fp_ok);
    ampk_metal_qual_entry ov_qe = oe->override_entry;
    ov_qe.allowance_bytes = UINT64_MAX;
    CHECK(ampk_metal_init(&fake, &ov_qe, &obj_c, &err) == AMPK_ERR_MEMORY &&
          fake.metal_stats.fallback_reason == AMPK_MTL_REJ_FOOTPRINT, "direct init allowance overflow rejected");
    ampk_metal_test_set_footprint_hook(NULL, NULL);

    /* Per-span maxBufferLength loop when slab <= max_buf < span_size, plus zero-size span and slab. */
    size_t tsz = (size_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    uint8_t *tcopy = (uint8_t *)malloc(tsz);
    CHECK(tcopy != NULL, "malloc span tcopy");
    memcpy(tcopy, m->tensors_sec, tsz);
    uint32_t nt = ampk_le32(tcopy);
    uint8_t *sp0 = tcopy + AMPK_TENSORS_HEADER + 64u * nt;
    uint64_t big_sp = m->lay.r5_off + 65536u;
    ampk_store_u32(sp0 + 8u, (uint32_t)(big_sp & 0xFFFFFFFFu));
    ampk_store_u32(sp0 + 12u, (uint32_t)(big_sp >> 32));
    fake.tensors_sec = tcopy;
    ampk_metal_test_set_max_buf_hook(m->lay.r5_off);
    CHECK(ampk_metal_init(&fake, &oe->override_entry, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 1 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MAX_BUF_LEN, "per-span maxbuf rejected");
    ampk_metal_test_set_max_buf_hook(0u);
    ampk_store_u32(sp0 + 8u, 0u);
    ampk_store_u32(sp0 + 12u, 0u);
    CHECK(ampk_metal_init(&fake, &oe->override_entry, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 1 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MAX_BUF_LEN, "zero-size span rejected");
    fake.tensors_sec = m->tensors_sec;
    fake.lay.r5_off = 0u;
    CHECK(ampk_metal_init(&fake, &oe->override_entry, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 1 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MAX_BUF_LEN, "zero-size slab rejected");
    free(tcopy);
    ampk_close(m);
    CHECK(check_ledger_eq(0u, 0u), "span maxbuf clean ledger");
    return 0;
}
#endif

/* Test 5: Post-object-creation maxBufferLength rejection (ledger KEEPS Metal residual) + footprint retry/overrun. */
static int test_post_create_maxbuf_and_footprint(const char *q_path) {
    reset_all_hooks();
    const uint64_t allow = 16ull * 1024ull * 1024ull;
    ampk_metal_test_env oe = make_override_env(allow, generous_env());
    ampk_metal_test_set_env_hook(&oe);

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;

    /* Test maxBufferLength rejection in BOTH COPY and MAP modes. */
    uint32_t modes[2] = {AMPK_WEIGHTS_COPY, AMPK_WEIGHTS_MAP};
    for (int mi = 0; mi < 2; mi++) {
        opts.weights = modes[mi];
        ampk_budget_info cbi, mbi;
        ampk_err err = {0, NULL};
        opts.backend = AMPK_BACKEND_CPU;
        CHECK(budget_for_path(q_path, &opts, &cbi, &err) == AMPK_OK, "maxbuf cbi");
        opts.backend = AMPK_BACKEND_METAL_PREFERRED;
        CHECK(budget_for_path(q_path, &opts, &mbi, &err) == AMPK_OK, "maxbuf mbi");

        ampk_metal_test_set_max_buf_hook(1024u);
        g_create_calls = 0;
        ampk_model *m = NULL;
        CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "maxbuf pref fallback");
        ampk_metal_open_stats st;
        CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK, "maxbuf stats");
        CHECK(st.active == 0u && st.object_created == 1u && g_create_calls == 1, "maxbuf created 1");
        CHECK(st.fallback_reason == AMPK_MTL_REJ_MAX_BUF_LEN, "maxbuf reason");
        CHECK(st.residual_bytes == mbi.total_bytes - cbi.total_bytes && st.residual_bytes > 0u, "maxbuf residual");
        CHECK(check_ledger_eq(mbi.total_bytes, mbi.cgroup_bytes), "maxbuf ledger MUST keep Metal residual");
        ampk_close(m);
        CHECK(check_ledger_eq(0u, 0u), "maxbuf close releases residual");

        g_create_calls = 0;
        opts.backend = AMPK_BACKEND_METAL_REQUIRED;
        CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 1, "maxbuf req");
        CHECK(check_ledger_eq(0u, 0u), "maxbuf req ledger 0");
    }
    ampk_metal_test_set_max_buf_hook(0u);

#if !defined(__APPLE__) || (AMPK_METAL_MSL_LEN > 0u)
    /* Footprint retry succeeds on 2nd measurement (Section 7.3 step 9). */
    opts.weights = AMPK_WEIGHTS_COPY;
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    fp_seq fp_retry = {{100ull << 20, (100ull << 20) + allow + (1ull << 20), (100ull << 20) + allow - 4096u, 0u}, 3, 0};
    ampk_metal_test_set_footprint_hook(fp_seq_fn, &fp_retry);
    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "fp retry succeeds");
    ampk_metal_open_stats st;
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.active == 1u && fp_retry.idx == 3, "fp retry active");
    ampk_close(m);

    /* Persistent footprint overrun: required -> AMPK_ERR_MEMORY; preferred -> CPU keeping residual. */
    ampk_budget_info cbi, mbi;
    opts.backend = AMPK_BACKEND_CPU;
    CHECK(budget_for_path(q_path, &opts, &cbi, &err) == AMPK_OK, "fp cbi");
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(budget_for_path(q_path, &opts, &mbi, &err) == AMPK_OK, "fp mbi");

    fp_seq fp_over = {{100ull << 20, (100ull << 20) + allow + 65536u, (100ull << 20) + allow + 65536u, 0u}, 3, 0};
    ampk_metal_test_set_footprint_hook(fp_seq_fn, &fp_over);
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_MEMORY && fp_over.idx == 3, "fp overrun req MEM");
    CHECK(check_ledger_eq(0u, 0u), "fp overrun req ledger 0");

    fp_over.idx = 0;
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "fp overrun pref fallback");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.active == 0u && st.object_created == 1u, "fp pref stats");
    CHECK(st.fallback_reason == AMPK_MTL_REJ_FOOTPRINT && st.residual_bytes == allow, "fp pref residual");
    CHECK(check_ledger_eq(mbi.total_bytes, mbi.cgroup_bytes), "fp pref keeps Metal ledger");
    ampk_close(m);
    CHECK(check_ledger_eq(0u, 0u), "fp close clean ledger");

    /* Failed 2nd footprint query after over-limit 1st MUST fail closed. */
    fp_seq fp_fail2 = {{100ull << 20, (100ull << 20) + allow + 65536u, 0u, 0u}, 2, 0};
    ampk_metal_test_set_footprint_hook(fp_seq_fail_after_n, &fp_fail2);
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_MEMORY, "fp fail-closed on retry query failure");
    CHECK(check_ledger_eq(0u, 0u), "fp fail-closed ledger 0");

    /* Initial footprint query failure (fp_before fails) MUST also fail closed with 0 Metal objects. */
    fp_seq fp_fail0 = {{0u, 0u, 0u, 0u}, 0, 0};
    ampk_metal_test_set_footprint_hook(fp_seq_fail_after_n, &fp_fail0);
    g_create_calls = 0;
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_MEMORY && g_create_calls == 0, "fp_before fail-closed req");
    CHECK(check_ledger_eq(0u, 0u), "fp_before fail-closed ledger 0");
    fp_fail0.idx = 0;
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "fp_before fail-closed pref fallback");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.active == 0u && st.object_created == 0u &&
          st.fallback_reason == AMPK_MTL_REJ_FOOTPRINT && g_create_calls == 0, "fp_before pref stats 0 creates");
    ampk_close(m);
    CHECK(check_ledger_eq(0u, 0u), "fp_before pref close ledger 0");
    ampk_metal_test_set_footprint_hook(NULL, NULL);

    if (test_direct_init_and_span_maxbuf(q_path, &oe) != 0) return 1;
#endif
    return 0;
}

/* Test 6: Forced command-buffer errors on STEP (poisons model) vs ampk_sample (keeps READY, retry ok). */
static int test_cmd_err_step_and_sample(const char *q_path) {
#if defined(__APPLE__) && (AMPK_METAL_MSL_LEN == 0u)
    (void)q_path;
    return 0;
#else
    reset_all_hooks();
    ampk_metal_test_env oe = make_override_env(default_metal_allow(), generous_env());
    ampk_metal_test_set_env_hook(&oe);

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;

    ampk_model *m_cpu = NULL, *m_mtl = NULL;
    ampk_err err = {0, NULL};
    opts.backend = AMPK_BACKEND_CPU;
    CHECK(ampk_open_path(q_path, &opts, &m_cpu, &err) == AMPK_OK, "open cpu ref");
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(ampk_open_path(q_path, &opts, &m_mtl, &err) == AMPK_OK, "open mtl");
    ampk_metal_open_stats st;
    CHECK(ampk_metal_open_stats_get(m_mtl, &st) == AMPK_OK && st.active == 1u, "mtl active");

    int32_t prompt[4] = {1, 2, 3, 4};
    CHECK(ampk_prefill(m_cpu, prompt, 4, &err) == AMPK_OK, "cpu prefill");
    CHECK(ampk_prefill(m_mtl, prompt, 4, &err) == AMPK_OK, "mtl prefill");

    int32_t vc = 0, vm = 0;
    const float *lc = ampk_logits(m_cpu, &vc);
    const float *lm = ampk_logits(m_mtl, &vm);
    CHECK(lc && lm && vc == vm && vc > 0, "logits present");

    ampk_sampling greedy = {0.0, 0, 1.0, 0.0, 1.0, 1u};
    ampk_sampling bad_sp = {0.0, 0, 0.0, 0.0, 1.0, 1u}; /* invalid top_p == 0.0 */
    int32_t t_cpu = -1, t_mtl = -1;
    CHECK(ampk_sample(m_cpu, &greedy, &t_cpu, &err) == AMPK_OK, "cpu greedy sample");
    CHECK(ampk_sample(m_mtl, &bad_sp, &t_mtl, &err) == AMPK_ERR_ARG && t_mtl == -1, "invalid sample params on metal");
    CHECK(ampk_sample(m_mtl, &greedy, &t_mtl, &err) == AMPK_OK && t_mtl == t_cpu, "mtl greedy sample matches cpu");

    /* Forced command-buffer error on ampk_sample: AMPK_ERR_BACKEND, model stays READY, retry succeeds! */
    ampk_metal_test_set_cmd_err_hook(AMPK_MTL_CMD_ERR_SAMPLE, 1);
    int32_t t_retry = -99;
    CHECK(ampk_sample(m_mtl, &greedy, &t_retry, &err) == AMPK_ERR_BACKEND && t_retry == -99, "sample cmd err");
    CHECK(ampk_logits(m_mtl, &vm) != NULL && vm == vc, "sample cmd err preserves READY logits");
    CHECK(ampk_sample(m_mtl, &greedy, &t_retry, &err) == AMPK_OK && t_retry == t_cpu, "sample retry succeeds");

    /* Positive temperature on Metal runs CPU sampler over shared logits and matches CPU bit-for-bit. */
    ampk_sampling stoch = {0.7, 32, 0.9, 0.05, 1.1, 42u};
    int32_t s_cpu = -1, s_mtl = -1;
    CHECK(ampk_sample(m_cpu, &stoch, &s_cpu, &err) == AMPK_OK, "cpu stoch");
    CHECK(ampk_sample(m_mtl, &stoch, &s_mtl, &err) == AMPK_OK && s_mtl == s_cpu, "mtl stoch matches cpu");
    /* Every greedy-shortcut condition: out-of-range top_k/top_p/min_p fail like the CPU validator, and temperature
     * > 0 with no penalty or a repetition penalty with temperature 0 run the CPU sampler bit-for-bit. */
    const ampk_sampling bad_greedy[5] = {
        {0.0, -1, 1.0, 0.0, 1.0, 1u}, {0.0, vc + 1, 1.0, 0.0, 1.0, 1u}, {0.0, 0, 1.5, 0.0, 1.0, 1u},
        {0.0, 0, 1.0, -0.1, 1.0, 1u}, {0.0, 0, 1.0, 1.5, 1.0, 1u}};
    for (int i = 0; i < 5; i++) {
        int32_t tb = -1;
        CHECK(ampk_sample(m_mtl, &bad_greedy[i], &tb, &err) == AMPK_ERR_ARG && tb == -1, "invalid greedy params on metal");
    }
    const ampk_sampling hot = {100.0, 0, 1.0, 0.0, 1.0, 7u};
    int32_t h_cpu = -1, h_mtl = -1;
    CHECK(ampk_sample(m_cpu, &hot, &h_cpu, &err) == AMPK_OK && h_cpu != t_cpu, "cpu hot sample differs from argmax");
    CHECK(ampk_sample(m_mtl, &hot, &h_mtl, &err) == AMPK_OK && h_mtl == h_cpu, "mtl hot sample matches cpu");
    /* Repetition penalty at temperature 0: greedy-decode until the argmax is already in the history, where the
     * penalty must move the CPU token and Metal must follow it. */
    const ampk_sampling rep = {0.0, 0, 1.0, 0.0, 10.0, 1u};
    int32_t hist[40] = {1, 2, 3, 4};
    int nh = 4, found = 0;
    int32_t g_now = -1;
    for (int step = 0; step < 32 && !found; step++) {
        CHECK(ampk_sample(m_cpu, &greedy, &g_now, &err) == AMPK_OK, "penalty search argmax");
        for (int j = 0; j < nh; j++) found |= (hist[j] == g_now);
        if (!found) {
            hist[nh++] = g_now;
            CHECK(ampk_append(m_cpu, g_now, &err) == AMPK_OK && ampk_append(m_mtl, g_now, &err) == AMPK_OK,
                  "penalty search append");
        }
    }
    CHECK(found, "greedy argmax reaches the history");
    int32_t r_cpu = -1, r_mtl = -1;
    CHECK(ampk_sample(m_cpu, &rep, &r_cpu, &err) == AMPK_OK && r_cpu != g_now, "penalty moves the cpu token");
    CHECK(ampk_sample(m_mtl, &rep, &r_mtl, &err) == AMPK_OK && r_mtl == r_cpu, "mtl penalty sample matches cpu");
    CHECK(ampk_reset(m_cpu, 4, &err) == AMPK_OK && ampk_reset(m_mtl, 4, &err) == AMPK_OK, "rewind after penalty");

    /* Forced command-buffer error on STEP: AMPK_ERR_BACKEND, model POISONED, committed_pos unchanged! */
    ampk_metal_test_set_cmd_err_hook(AMPK_MTL_CMD_ERR_STEP, 1);
    CHECK(ampk_append(m_mtl, 5, &err) == AMPK_ERR_BACKEND, "step cmd err");
    CHECK(ampk_logits(m_mtl, &vm) == NULL && vm == 0, "step cmd err hides logits");
    CHECK(ampk_sample(m_mtl, &greedy, &t_retry, &err) == AMPK_ERR_ARG, "poisoned sample fails");
    CHECK(ampk_append(m_mtl, 5, &err) == AMPK_ERR_ARG, "poisoned append fails");
    CHECK(ampk_reset(m_mtl, 5, &err) == AMPK_ERR_ARG, "committed_pos stayed 4");
    CHECK(ampk_reset(m_mtl, 4, &err) == AMPK_OK, "reset(4) clears POISONED");
    CHECK(ampk_append(m_mtl, 5, &err) == AMPK_OK, "post-reset append ok");
    CHECK(ampk_append(m_cpu, 5, &err) == AMPK_OK, "cpu append ok");
    CHECK(ampk_sample(m_cpu, &greedy, &t_cpu, &err) == AMPK_OK, "cpu post-append sample");
    CHECK(ampk_sample(m_mtl, &greedy, &t_mtl, &err) == AMPK_OK && t_mtl == t_cpu, "mtl post-reset parity");

    ampk_close(m_mtl);
    ampk_close(m_cpu);
    CHECK(check_ledger_eq(0u, 0u), "cmd err clean ledger");
    return 0;
#endif
}

/* Test 7: Exact vs comma-prefix matching ("Mac16,1" vs "Mac16,10"), cross-profile non-intersection
 * validator + negative fixtures, and STRICT-preferred resolution under AMPK_METAL_POLICY_ANY. */
static int test_model_matching_and_cross_profile(const char *q_path) {
    reset_all_hooks();
    const uint64_t allow = default_metal_allow();
    ampk_metal_envelope gen = generous_env();

    /* Built-in qualification table stays honestly empty and passes structural validation. */
    size_t bt_cnt = 99u;
    const ampk_metal_qual_entry *bt = ampk_metal_qual_table(&bt_cnt);
    CHECK(bt_cnt == 0u && ampk_metal_qual_table_valid(bt, bt_cnt) == 1, "builtin table valid & empty");

    /* Exact "Mac16,1" must match "Mac16,1" and NEVER match "Mac16,10". */
    ampk_metal_qual_entry tab_exact[2];
    tab_exact[0] = make_qual_entry("Mac16,1", AMPK_MTL_PROF_STRICT, AMPK_MTL_FAMILY_APPLE9, "Apple M4", allow, gen);
    tab_exact[1] = make_qual_entry("Mac16,10", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9, "Apple M4 Max", allow, gen);
    CHECK(ampk_metal_qual_table_valid(tab_exact, 2u) == 1, "Mac16,1 and Mac16,10 non-intersecting");

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 1u; opts.disable_avail_check = 1u; opts.memory_ceiling = 256ull << 20;
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;

    ampk_metal_test_env te;
    memset(&te, 0, sizeof(te));
    te.active = 1; te.os_build = "24D81"; te.custom_table = tab_exact; te.custom_table_count = 2u;
#if defined(__APPLE__)
    te.has_live_device_mock = 1; te.live_gpu_family = AMPK_MTL_FAMILY_APPLE9; te.live_device_name = "Apple M4";
#endif

    /* Mac16,1 -> STRICT; Mac16,10 -> FTZ_V1; Mac16,11 -> unqualified device! */
    ampk_model *m = NULL; ampk_err err = {0, NULL}; ampk_metal_open_stats st;
    ampk_budget_info cbi, mbi;
    opts.backend = AMPK_BACKEND_CPU;
    CHECK(budget_for_path(q_path, &opts, &cbi, &err) == AMPK_OK, "exact cbi");
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    te.device_model = "Mac16,1"; ampk_metal_test_set_env_hook(&te);
    CHECK(budget_for_path(q_path, &opts, &mbi, &err) == AMPK_OK, "exact mbi");
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "exact Mac16,1 open");
    CHECK(check_strict_open_result(m, &cbi, &mbi), "Mac16,1 STRICT");
    ampk_close(m);

#if defined(__APPLE__)
    te.live_device_name = "Apple M4 Max";
#endif
    te.device_model = "Mac16,10"; ampk_metal_test_set_env_hook(&te);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "exact Mac16,10 open");
    CHECK(ampk_metal_active_profile(m) == AMPK_MTL_PROF_FTZ_V1, "Mac16,10 FTZ_V1");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.profile == AMPK_MTL_PROF_FTZ_V1, "stats FTZ_V1");
    ampk_close(m);

    te.device_model = "Mac16,11"; ampk_metal_test_set_env_hook(&te);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "Mac16,11 fallback");
    CHECK(ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "Mac16,11 NONE");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_UNQUALIFIED_DEVICE, "Mac16,11 rej");
    ampk_close(m);

    /* Comma-terminated family prefix "Mac16," matches Mac16,1 and Mac16,10, NOT bare "Mac16," or "Mac16". */
    ampk_metal_qual_entry tab_pfx[1] = {
        make_qual_entry("Mac16,", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9, "Apple M4", allow, gen)
    };
    CHECK(ampk_metal_qual_table_valid(tab_pfx, 1u) == 1, "comma prefix table valid");
    te.custom_table = tab_pfx; te.custom_table_count = 1u;
#if defined(__APPLE__)
    te.live_device_name = "Apple M4";
#endif
    te.device_model = "Mac16,10"; ampk_metal_test_set_env_hook(&te);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_FTZ_V1, "pfx Mac16,10");
    ampk_close(m);
    te.device_model = "Mac16,"; ampk_metal_test_set_env_hook(&te);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "bare Mac16, no match");
    ampk_close(m);

    /* Valid cross-profile pair (same prefix, family, name; FTZ_V1 listed BEFORE STRICT -> STRICT still wins!). */
    ampk_metal_qual_entry pair_ok[2];
    pair_ok[0] = make_qual_entry("Mac16,1", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9, "Apple M4", allow, gen);
    pair_ok[1] = make_qual_entry("Mac16,1", AMPK_MTL_PROF_STRICT, AMPK_MTL_FAMILY_APPLE9, "Apple M4", allow, gen);
    CHECK(ampk_metal_qual_table_valid(pair_ok, 2u) == 1, "valid cross-profile pair");
    te.custom_table = pair_ok; te.custom_table_count = 2u; te.device_model = "Mac16,1";
    ampk_metal_test_set_env_hook(&te);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && check_strict_open_result(m, &cbi, &mbi), "STRICT wins under ANY");
    ampk_close(m);

    /* Cross-profile negative fixtures: broad STRICT shadowing narrower FTZ_V1, differing name/family, duplicate profile. */
    ampk_metal_qual_entry bad_shadow[2];
    bad_shadow[0] = make_qual_entry("Mac16,", AMPK_MTL_PROF_STRICT, AMPK_MTL_FAMILY_APPLE9, "Apple M4", allow, gen);
    bad_shadow[1] = make_qual_entry("Mac16,1", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9, "Apple M4", allow, gen);
    CHECK(ampk_metal_qual_table_valid(bad_shadow, 2u) == 0, "broad STRICT shadowing FTZ_V1 rejected");
    te.custom_table = bad_shadow; te.custom_table_count = 2u; te.device_model = "Mac16,1";
    ampk_metal_test_set_env_hook(&te);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "runtime rejects broad shadow");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_BAD_PROFILE, "shadow reason");
    ampk_close(m);

    ampk_metal_qual_entry bad_name[2] = {pair_ok[0], pair_ok[1]};
    bad_name[1].mtl_device_name = "Apple M4 Pro";
    CHECK(ampk_metal_qual_table_valid(bad_name, 2u) == 0, "differing mtl_device_name rejected");
    ampk_metal_qual_entry bad_fam[2] = {pair_ok[0], pair_ok[1]};
    bad_fam[1].highest_apple_gpu_family = AMPK_MTL_FAMILY_APPLE8;
    CHECK(ampk_metal_qual_table_valid(bad_fam, 2u) == 0, "differing family rejected");
    ampk_metal_qual_entry bad_dup[2] = {pair_ok[1], pair_ok[1]};
    CHECK(ampk_metal_qual_table_valid(bad_dup, 2u) == 0, "duplicate STRICT rejected");
    CHECK(check_ledger_eq(0u, 0u), "cross-profile clean ledger");
    return 0;
}

/* Test 8: Policy enforcement (ANY / STRICT_ONLY / invalid > 1 -> AMPK_ERR_ARG across open/budget),
 * ampk_metal_active_profile() on NULL/CPU/fallback/STRICT/FTZ_V1, bad entry.profile, & Step 9 device binding. */
static int test_policy_profile_and_step9_bind(const char *q_path) {
    reset_all_hooks();
    CHECK(ampk_metal_active_profile(NULL) == AMPK_MTL_PROF_NONE, "active_profile(NULL) == NONE");
    const uint64_t allow = default_metal_allow();
    ampk_metal_envelope gen = generous_env();

    /* FTZ_V1-only override: ANY selects FTZ_V1; STRICT_ONLY falls back (PREFERRED) or UNSUPPORTED (REQUIRED). */
    ampk_metal_test_env oe = make_override_env(allow, gen);
    oe.override_entry = make_qual_entry("Mac16,1", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9, "Apple M4 Pro", allow, gen);
    ampk_metal_test_set_env_hook(&oe);

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 1u; opts.disable_avail_check = 1u; opts.memory_ceiling = 256ull << 20;
    ampk_budget_info cpu_bi, mtl_bi, pol_bi;
    ampk_err err = {0, NULL};
    ampk_model *m = NULL;
    ampk_metal_open_stats st;

    opts.backend = AMPK_BACKEND_CPU;
    CHECK(budget_for_path(q_path, &opts, &cpu_bi, &err) == AMPK_OK, "cpu budget");
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "CPU -> NONE");
    ampk_close(m);

    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    opts.metal_profile_policy = AMPK_METAL_POLICY_ANY;
    CHECK(budget_for_path(q_path, &opts, &mtl_bi, &err) == AMPK_OK && mtl_bi.total_bytes == cpu_bi.total_bytes + allow, "ANY budget metal");
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_FTZ_V1, "ANY open FTZ_V1");
    ampk_close(m);

    opts.metal_profile_policy = AMPK_METAL_POLICY_STRICT_ONLY;
    CHECK(budget_for_path(q_path, &opts, &pol_bi, &err) == AMPK_OK && pol_bi.total_bytes == cpu_bi.total_bytes, "STRICT_ONLY pref budget cpu");
    g_create_calls = 0;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "STRICT_ONLY pref fallback");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_POLICY &&
          st.profile == AMPK_MTL_PROF_NONE && g_create_calls == 0, "STRICT_ONLY reason 0 creates");
    ampk_close(m);

    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    CHECK(budget_for_path(q_path, &opts, &pol_bi, &err) == AMPK_ERR_UNSUPPORTED, "STRICT_ONLY req budget UNSUP");
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "STRICT_ONLY req open UNSUP");

    /* Invalid metal_profile_policy > 1 MUST return AMPK_ERR_ARG across open_path, open_fd, open_reader, budget (even CPU!). */
    opts.backend = AMPK_BACKEND_CPU;
    opts.metal_profile_policy = 2u;
    CHECK(budget_for_path(q_path, &opts, &pol_bi, &err) == AMPK_ERR_ARG, "invalid policy budget ARG");
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_ARG, "invalid policy open_path ARG");
    CHECK(ampk_open_path("/nonexistent/ampk_policy_first.ampk", &opts, &m, &err) == AMPK_ERR_ARG, "invalid policy before path open ARG");
    int fd = open(q_path, O_RDONLY);
    CHECK(fd >= 0, "open fd for invalid policy test");
    CHECK(ampk_open_fd(fd, &opts, &m, &err) == AMPK_ERR_ARG, "invalid policy open_fd ARG");
    struct stat fst;
    CHECK(fstat(fd, &fst) == 0, "fstat fd");
    file_rd_ctx fc = {fd, (uint64_t)fst.st_size};
    ampk_reader rd = {file_read_at, NULL, file_size_fn, &fc};
    CHECK(ampk_open_reader(&rd, &opts, &m, &err) == AMPK_ERR_ARG, "invalid policy open_reader ARG");
    close(fd);

    /* Zero / unknown entry.profile and invalid 5-tuple ftz flags fail closed. */
    opts.metal_profile_policy = AMPK_METAL_POLICY_ANY;
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    oe.override_entry.profile = AMPK_MTL_PROF_NONE;
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "profile=0 rejected");
    oe.override_entry.profile = 99u;
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "profile=99 rejected");
    oe.override_entry.profile = AMPK_MTL_PROF_FTZ_V1;
    oe.override_entry.ftz.input_daz = 0u;
    oe.override_entry.ftz.daz_sign = AMPK_FTZ_SIGN_SIGNED; /* invalid when input_daz == 0 */
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "bad ftz 5-tuple rejected");

    /* Step 9 live highest_apple_gpu_family and mtl_device_name mismatch rejection. */
    oe.override_entry = make_qual_entry("Mac16,1", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9, "Apple M4 Pro", allow, gen);
    oe.has_live_device_mock = 1;
    oe.live_gpu_family = AMPK_MTL_FAMILY_APPLE9;
    oe.live_device_name = "Apple M4 Pro";
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_FTZ_V1, "live bind match ok");
    ampk_close(m);

    oe.live_gpu_family = AMPK_MTL_FAMILY_APPLE8;
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED, "Step 9 family mismatch req");
    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "Step 9 family mismatch pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_DEVICE_BIND && st.profile == AMPK_MTL_PROF_NONE, "Step 9 family reason");
    ampk_close(m);

    oe.live_gpu_family = AMPK_MTL_FAMILY_APPLE9;
    oe.live_device_name = "Apple M4 Max";
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "Step 9 name mismatch pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.fallback_reason == AMPK_MTL_REJ_DEVICE_BIND && st.profile == AMPK_MTL_PROF_NONE, "Step 9 name reason");
    ampk_close(m);
#if defined(__APPLE__)
    /* Exercise the real non-mock [dev name] / supportsFamily: binding path against live hardware. */
    oe.has_live_device_mock = 0;
    oe.override_entry.mtl_device_name = "Nonexistent AMPK Test GPU";
    ampk_metal_test_set_env_hook(&oe);
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "real device bind mismatch pref");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.object_created == 1u &&
          st.fallback_reason == AMPK_MTL_REJ_DEVICE_BIND && st.residual_bytes == allow &&
          check_ledger_eq(mtl_bi.total_bytes, mtl_bi.cgroup_bytes), "real device bind residual");
    ampk_close(m);
#endif
    CHECK(check_ledger_eq(0u, 0u), "policy & step9 bind clean ledger");
    return 0;
}

/* Test 9: Wave 5 non-text (Silero VAD) package under active Metal test hook + new Metal policy options. */
static int test_speech_metal_options(const char *vad_path) {
    reset_all_hooks();
    const uint64_t allow = 16ull * 1024ull * 1024ull;
    ampk_metal_envelope gen = generous_env();
    ampk_metal_test_env oe = make_override_env(allow, gen);
    oe.override_entry = make_qual_entry("Mac16,1", AMPK_MTL_PROF_FTZ_V1, AMPK_MTL_FAMILY_APPLE9, "Apple M4 Pro", allow, gen);
    oe.has_live_device_mock = 1;
    oe.live_gpu_family = AMPK_MTL_FAMILY_APPLE9;
    oe.live_device_name = "Apple M4 Pro";
    ampk_metal_test_set_env_hook(&oe);

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 1u; opts.disable_avail_check = 1u; opts.memory_ceiling = 256ull << 20;
    ampk_err err = {0, NULL};
    ampk_model *m = NULL;
    ampk_metal_open_stats st;

    g_create_calls = 0;
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    opts.metal_profile_policy = AMPK_METAL_POLICY_ANY;
    CHECK(ampk_open_path(vad_path, &opts, &m, &err) == AMPK_ERR_UNSUPPORTED && g_create_calls == 0, "vad METAL_REQUIRED UNSUP");

    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    opts.metal_profile_policy = AMPK_METAL_POLICY_STRICT_ONLY;
    CHECK(ampk_open_path(vad_path, &opts, &m, &err) == AMPK_OK && m != NULL, "vad STRICT_ONLY pref cpu");
    CHECK(ampk_metal_active_profile(m) == AMPK_MTL_PROF_NONE, "vad profile NONE");
    CHECK(ampk_metal_open_stats_get(m, &st) == AMPK_OK && st.active == 0u &&
          st.fallback_reason == AMPK_MTL_REJ_NOT_TEXT && st.profile == AMPK_MTL_PROF_NONE && g_create_calls == 0,
          "vad NOT_TEXT reason");
    ampk_close(m);

    opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    opts.metal_profile_policy = 2u;
    CHECK(ampk_open_path(vad_path, &opts, &m, &err) == AMPK_ERR_ARG && g_create_calls == 0, "vad policy=2 ARG");
    CHECK(check_ledger_eq(0u, 0u), "vad metal options clean ledger");
    return 0;
}

int main(int argc, char **argv) {
    if (argc != 5) {
        fprintf(stderr, "usage: metal_host_test <q_pkg> <f16mat_pkg> <f32log_pkg> <vad_pkg>\n");
        return 2;
    }
    if (test_prefix_qualification(argv[1]) != 0) return 1;
    if (test_budget_and_step4_admission(argv[1]) != 0) return 1;
    if (test_envelope_9_terms(argv[1]) != 0) return 1;
    if (test_plan_dtype_and_reduction(argv[1], argv[2], argv[3]) != 0) return 1;
    if (test_post_create_maxbuf_and_footprint(argv[1]) != 0) return 1;
    if (test_cmd_err_step_and_sample(argv[1]) != 0) return 1;
    if (test_model_matching_and_cross_profile(argv[1]) != 0) return 1;
    if (test_policy_profile_and_step9_bind(argv[1]) != 0) return 1;
    if (test_speech_metal_options(argv[4]) != 0) return 1;
    reset_all_hooks();
    printf("[PASS] metal_host_test: all 9 Step 4/9/10 qualification, profile policy, cross-profile, device-binding, speech-non-text, 9-term envelope, maxBufferLength, footprint & cmd-err suites passed\n");
    return 0;
}
