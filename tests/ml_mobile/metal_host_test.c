/* White-box ampk_model struct-mutation unit tests for AMPK Metal plan eligibility and direct
 * ampk_metal_init guards (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.3, 7.3, 7.4 and 8.4).
 * All public/hook Metal host tests (Suites 1-9) live in tests/ml_mobile/rt_metal_host.aln. */
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"
#include "ampk_metal.h"
#include "ampk_rt_internal.h"

/* Compile-time LP64 ABI layout pins verified against tests/ml_mobile/rt_metal_host_abi.aln & rt_ffi_common.aln. */
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8, "ampk_err ABI");
_Static_assert(sizeof(ampk_reader) == 32 && offsetof(ampk_reader, read_at) == 0 && offsetof(ampk_reader, read_seq) == 8 && offsetof(ampk_reader, size) == 16 && offsetof(ampk_reader, ctx) == 24, "ampk_reader ABI");
_Static_assert(sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 && offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, backend) == 12 && offsetof(ampk_open_opts, memory_ceiling) == 16 && offsetof(ampk_open_opts, disable_avail_check) == 32 && offsetof(ampk_open_opts, metal_profile_policy) == 56, "ampk_open_opts ABI");
_Static_assert(sizeof(ampk_budget_info) == 88 && offsetof(ampk_budget_info, total_bytes) == 0 && offsetof(ampk_budget_info, owned_bytes) == 8 && offsetof(ampk_budget_info, measured_bytes) == 16 && offsetof(ampk_budget_info, cgroup_bytes) == 24 && offsetof(ampk_budget_info, margin_bytes) == 32 && offsetof(ampk_budget_info, mapped_weights_bytes) == 56, "ampk_budget_info ABI");
_Static_assert(sizeof(ampk_sampling) == 48 && offsetof(ampk_sampling, temperature) == 0 && offsetof(ampk_sampling, top_k) == 8 && offsetof(ampk_sampling, top_p) == 16 && offsetof(ampk_sampling, min_p) == 24 && offsetof(ampk_sampling, repetition_penalty) == 32 && offsetof(ampk_sampling, seed) == 40, "ampk_sampling ABI");
_Static_assert(sizeof(ampk_metal_ftz_params) == 8 && offsetof(ampk_metal_ftz_params, input_daz) == 0 && offsetof(ampk_metal_ftz_params, tininess_rule) == 1 && offsetof(ampk_metal_ftz_params, compare_daz) == 2 && offsetof(ampk_metal_ftz_params, daz_sign) == 3 && offsetof(ampk_metal_ftz_params, ftz_sign) == 4, "ampk_metal_ftz_params ABI");
_Static_assert(sizeof(ampk_metal_envelope) == 48 && offsetof(ampk_metal_envelope, max_P) == 0 && offsetof(ampk_metal_envelope, max_dispatches) == 4 && offsetof(ampk_metal_envelope, max_bindings_per_cmd) == 8 && offsetof(ampk_metal_envelope, max_grid_x) == 12 && offsetof(ampk_metal_envelope, max_scratch_bytes) == 16 && offsetof(ampk_metal_envelope, max_spans) == 24 && offsetof(ampk_metal_envelope, max_wrapped_bytes) == 32 && offsetof(ampk_metal_envelope, max_pipelines) == 40 && offsetof(ampk_metal_envelope, max_vocab) == 44, "ampk_metal_envelope ABI");
_Static_assert(sizeof(ampk_metal_plan_demand) == 48 && offsetof(ampk_metal_plan_demand, P) == 0 && offsetof(ampk_metal_plan_demand, dispatches) == 4 && offsetof(ampk_metal_plan_demand, bindings_per_cmd) == 8 && offsetof(ampk_metal_plan_demand, max_grid_x) == 12 && offsetof(ampk_metal_plan_demand, scratch_bytes) == 16 && offsetof(ampk_metal_plan_demand, spans) == 24 && offsetof(ampk_metal_plan_demand, wrapped_bytes) == 32 && offsetof(ampk_metal_plan_demand, pipelines) == 40 && offsetof(ampk_metal_plan_demand, vocab) == 44, "ampk_metal_plan_demand ABI");
_Static_assert(sizeof(ampk_metal_qual_entry) == 120 && offsetof(ampk_metal_qual_entry, device_model_prefix) == 0 && offsetof(ampk_metal_qual_entry, gpu_family) == 8 && offsetof(ampk_metal_qual_entry, os_build) == 16 && offsetof(ampk_metal_qual_entry, msl_hash) == 24 && offsetof(ampk_metal_qual_entry, compile_opts_tag) == 32 && offsetof(ampk_metal_qual_entry, allowance_bytes) == 40 && offsetof(ampk_metal_qual_entry, profile) == 48 && offsetof(ampk_metal_qual_entry, highest_apple_gpu_family) == 52 && offsetof(ampk_metal_qual_entry, mtl_device_name) == 56 && offsetof(ampk_metal_qual_entry, ftz) == 64 && offsetof(ampk_metal_qual_entry, env) == 72, "ampk_metal_qual_entry ABI");
_Static_assert(sizeof(ampk_metal_open_stats) == 104 && offsetof(ampk_metal_open_stats, active) == 0 && offsetof(ampk_metal_open_stats, profile) == 4 && offsetof(ampk_metal_open_stats, fallback_reason) == 8 && offsetof(ampk_metal_open_stats, object_created) == 12 && offsetof(ampk_metal_open_stats, residual_bytes) == 16, "ampk_metal_open_stats ABI");
_Static_assert(sizeof(ampk_metal_test_env) == 192 && offsetof(ampk_metal_test_env, active) == 0 && offsetof(ampk_metal_test_env, device_model) == 8 && offsetof(ampk_metal_test_env, os_build) == 16 && offsetof(ampk_metal_test_env, is_ios_on_mac) == 24 && offsetof(ampk_metal_test_env, has_override_entry) == 28 && offsetof(ampk_metal_test_env, has_live_device_mock) == 36 && offsetof(ampk_metal_test_env, live_gpu_family) == 40 && offsetof(ampk_metal_test_env, live_device_name) == 48 && offsetof(ampk_metal_test_env, override_entry) == 56 && offsetof(ampk_metal_test_env, custom_table) == 176 && offsetof(ampk_metal_test_env, custom_table_count) == 184, "ampk_metal_test_env ABI");

#define CHECK(cond, msg)                                                       \
    do {                                                                       \
        if (!(cond)) {                                                         \
            fprintf(stderr, "[FAIL] metal_host_test:%d: %s\n", __LINE__, msg); \
            goto fail;                                                         \
        }                                                                      \
    } while (0)

typedef struct {
    uint64_t vals[4];
    int count;
    int idx;
} fp_seq;

static int fp_seq_fn(void *ctx, uint64_t *out) {
    fp_seq *s = (fp_seq *)ctx;
    *out = s->vals[(s->idx >= s->count) ? (s->count - 1) : s->idx];
    s->idx++;
    return 1;
}

static ampk_metal_envelope generous_env(void) {
    ampk_metal_envelope e = {512u, 4096u, 16384u, 1048576u, 64ull << 20, 64u, 512ull << 20, AMPK_MTL_PIPELINE_COUNT, 262144u};
    return e;
}

static int check_ledger_zero(void) {
    uint64_t rb = 1u, rcg = 1u;
    ampk_test_ledger_totals(&rb, &rcg);
    return rb == 0u && rcg == 0u;
}

/* Direct ampk_metal_plan_eligible checks mutating an in-memory ampk_model copy: eff_ctx > 2^20,
 * K > 2^20, unsupported op, non-text kind, head_dim bounds/mod-16, and Q8_0 KV mod-32 alignment. */
static int test_direct_plan_mut(const char *q_path) {
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 1u; opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull << 20; opts.backend = AMPK_BACKEND_CPU;
    ampk_model *m = NULL;
    uint8_t *tcopy = NULL, *pcopy = NULL;
    ampk_err err = {0, NULL};
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "open q for direct plan checks");
    ampk_metal_envelope gen = generous_env();
    ampk_model fake = *m;
    uint32_t r = 0u;

    fake.eff_ctx = AMPK_MTL_MAX_REDUCTION + 1u;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN, "eff_ctx > 2^20");
    fake.eff_ctx = m->eff_ctx;

    size_t tsz = (size_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    tcopy = (uint8_t *)malloc(tsz);
    CHECK(tcopy != NULL, "malloc tcopy");
    memcpy(tcopy, m->tensors_sec, tsz);
    for (uint32_t ti = 0u, nt = ampk_le32(tcopy); ti < nt; ti++) {
        uint8_t *te = tcopy + AMPK_TENSORS_HEADER + 64u * ti;
        uint32_t dt = ampk_le16(te + 4u);
        if (dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0) ampk_store_u32(te + 16u, AMPK_MTL_MAX_REDUCTION + 32u);
    }
    fake.tensors_sec = tcopy;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN, "K > 2^20");
    fake.tensors_sec = m->tensors_sec;
    free(tcopy); tcopy = NULL;

    size_t psz = (size_t)m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
    pcopy = (uint8_t *)malloc(psz);
    CHECK(pcopy != NULL, "malloc pcopy");
    memcpy(pcopy, m->plan_sec, psz);
    uint8_t *op0 = pcopy + AMPK_PLAN_HEADER + 16u * ampk_le32(pcopy + AMPK_P_PROGRAMS) + 32u * ampk_le32(pcopy + AMPK_P_VIEWS);
    ampk_store_u16(op0 + AMPK_O_OPCODE, AMPK_OP_LOGIT_RULES);
    fake.plan_sec = pcopy;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_UNSUPPORTED_OP, "bad op");
    free(pcopy); pcopy = NULL;

    uint8_t mcopy[AMPK_META_PREFIX_BYTES];
    memcpy(mcopy, m->pi.meta, sizeof(mcopy));
    ampk_store_u32(mcopy + AMPK_M_MODEL_KIND, AMPK_KIND_VAD);
    fake = *m; fake.pi.meta = mcopy;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_NOT_TEXT, "non-text kind");

    static const uint32_t hd_case[6] = {512u, 256u, 257u, 0u, 24u, 40u};
    for (int i = 0; i < 6; i++) {
        memcpy(mcopy, m->pi.meta, sizeof(mcopy));
        ampk_store_u32(mcopy + AMPK_M_HEAD_DIM, hd_case[i]);
        fake = *m; fake.pi.meta = mcopy; r = AMPK_MTL_OK;
        int ok = ampk_metal_plan_eligible(&fake, &gen, NULL, &r);
        CHECK(i == 1 ? (r != AMPK_MTL_REJ_REDUCTION_LEN) : (ok == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN), "head_dim cap/mod-16");
    }
    memcpy(mcopy, m->pi.meta, sizeof(mcopy));
    ampk_store_u32(mcopy + AMPK_M_KV_FORMAT, AMPK_DT_Q8_0);
    ampk_store_u32(mcopy + AMPK_M_HEAD_DIM, 48u);
    fake = *m; fake.pi.meta = mcopy; r = AMPK_MTL_OK;
    CHECK(ampk_metal_plan_eligible(&fake, &gen, NULL, &r) == 0 && r == AMPK_MTL_REJ_REDUCTION_LEN, "Q8_0 KV hd=48");

    ampk_close(m); m = NULL;
    CHECK(check_ledger_zero(), "direct plan clean ledger");
    return 0;
fail:
    free(tcopy); free(pcopy);
    if (m != NULL) ampk_close(m);
    return 1;
}

#if !defined(__APPLE__) || (AMPK_METAL_MSL_LEN > 0u)
/* Direct ampk_metal_init tag, allowance overflow, per-span maxBufferLength, and zero-size guards. */
static int test_direct_init_and_span_maxbuf(const char *q_path) {
    ampk_metal_test_env oe;
    memset(&oe, 0, sizeof(oe));
    oe.active = 1; oe.device_model = "Mac16,1"; oe.os_build = "24D81"; oe.has_override_entry = 1;
    ampk_metal_qual_entry *qe = &oe.override_entry;
    qe->device_model_prefix = "Mac16,"; qe->gpu_family = "Apple9"; qe->os_build = "24D81";
    qe->msl_hash = AMPK_METAL_MSL_XXH64; qe->compile_opts_tag = AMPK_MTL_COMPILE_TAG;
    qe->allowance_bytes = 16ull << 20; qe->highest_apple_gpu_family = AMPK_MTL_FAMILY_APPLE9;
    qe->mtl_device_name = "Apple M4 Pro"; qe->env = generous_env();
#if defined(__APPLE__)
    qe->profile = AMPK_MTL_PROF_FTZ_V1;
    qe->ftz = (ampk_metal_ftz_params){1u, AMPK_FTZ_TINY_BEFORE_ROUNDING, 1u, AMPK_FTZ_SIGN_SIGNED, AMPK_FTZ_SIGN_SIGNED, {0, 0, 0}};
    oe.has_live_device_mock = 1; oe.live_gpu_family = AMPK_MTL_FAMILY_APPLE9; oe.live_device_name = "Apple M4 Pro";
#else
    qe->profile = AMPK_MTL_PROF_STRICT;
#endif
    ampk_metal_test_set_env_hook(&oe);
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u; opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull << 20; opts.backend = AMPK_BACKEND_CPU;
    ampk_model *m = NULL; ampk_err err = {0, NULL};
    uint8_t *tcopy = NULL;
    CHECK(ampk_open_path(q_path, &opts, &m, &err) == AMPK_OK && m != NULL, "direct init open");
    ampk_model fake = *m;
    int obj_c = 0;

    ampk_metal_qual_entry bad = *qe;
    bad.compile_opts_tag = "fast-math";
    CHECK(ampk_metal_init(&fake, &bad, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 0 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MSL_HASH, "bad tag");
    bad.compile_opts_tag = NULL;
    CHECK(ampk_metal_init(&fake, &bad, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 0 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_BAD_PROFILE, "null tag");

    fp_seq fp_ok = {{100ull << 20, 100ull << 20, 100ull << 20, 0u}, 3, 0};
    ampk_metal_test_set_footprint_hook(fp_seq_fn, &fp_ok);
    ampk_metal_qual_entry ov = *qe; ov.allowance_bytes = UINT64_MAX;
    CHECK(ampk_metal_init(&fake, &ov, &obj_c, &err) == AMPK_ERR_MEMORY &&
          fake.metal_stats.fallback_reason == AMPK_MTL_REJ_FOOTPRINT, "allowance overflow");
    ampk_metal_test_set_footprint_hook(NULL, NULL);

    size_t tsz = (size_t)m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    tcopy = (uint8_t *)malloc(tsz);
    CHECK(tcopy != NULL, "malloc span tcopy");
    memcpy(tcopy, m->tensors_sec, tsz);
    uint8_t *sp0 = tcopy + AMPK_TENSORS_HEADER + 64u * ampk_le32(tcopy);
    uint64_t big_sp = m->lay.r5_off + 65536u;
    ampk_store_u32(sp0 + 8u, (uint32_t)(big_sp & 0xFFFFFFFFu));
    ampk_store_u32(sp0 + 12u, (uint32_t)(big_sp >> 32));
    fake.tensors_sec = tcopy;
    ampk_metal_test_set_max_buf_hook(m->lay.r5_off);
    CHECK(ampk_metal_init(&fake, qe, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 1 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MAX_BUF_LEN, "per-span maxbuf");
    ampk_metal_test_set_max_buf_hook(0u);
    ampk_store_u32(sp0 + 8u, 0u); ampk_store_u32(sp0 + 12u, 0u);
    CHECK(ampk_metal_init(&fake, qe, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 1 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MAX_BUF_LEN, "zero-size span");
    fake.tensors_sec = m->tensors_sec; fake.lay.r5_off = 0u;
    CHECK(ampk_metal_init(&fake, qe, &obj_c, &err) == AMPK_ERR_UNSUPPORTED &&
          obj_c == 1 && fake.metal_stats.fallback_reason == AMPK_MTL_REJ_MAX_BUF_LEN, "zero-size slab");
    free(tcopy); tcopy = NULL;
    ampk_close(m); m = NULL;
    ampk_metal_test_set_env_hook(NULL);
    CHECK(check_ledger_zero(), "span maxbuf clean ledger");
    return 0;
fail:
    free(tcopy);
    if (m != NULL) ampk_close(m);
    ampk_metal_test_set_max_buf_hook(0u);
    ampk_metal_test_set_footprint_hook(NULL, NULL);
    ampk_metal_test_set_env_hook(NULL);
    return 1;
}
#endif

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "usage: metal_host_test <q_pkg>\n"); return 2; }
    if (test_direct_plan_mut(argv[1]) != 0) return 1;
#if !defined(__APPLE__) || (AMPK_METAL_MSL_LEN > 0u)
    if (test_direct_init_and_span_maxbuf(argv[1]) != 0) return 1;
#endif
    printf("[PASS] metal_host_test (white-box): direct plan-mut & init/span-maxbuf guards passed\n");
    return 0;
}
