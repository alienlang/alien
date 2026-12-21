/* Minimal white-box ampk_model struct-access bridge and LP64 ABI _Static_assert pins for Pure-Alien
 * Metal host Suites 1-11 (tests/ml_mobile/rt_metal_host.aln, rt_metal_host_tests.aln, rt_metal_host_abi.aln;
 * docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.3, 7.3, 7.4 and 8.4). */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_metal.h"
#include "ampk_rt_internal.h"

/* Compile-time LP64 ABI layout and white-box constant pins verified against rt_metal_host*.aln. */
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
_Static_assert(AMPK_MTL_MAX_REDUCTION == 1048576u && AMPK_MTL_MAX_HEAD_DIM == 256u && AMPK_MTL_REJ_UNSUPPORTED_OP == 8 && AMPK_MTL_REJ_REDUCTION_LEN == 10 && AMPK_META_PREFIX_BYTES == 512u && AMPK_TENSORS_HEADER == 16u && AMPK_PLAN_HEADER == 16u && AMPK_P_PROGRAMS == 0u && AMPK_P_VIEWS == 8u && AMPK_O_OPCODE == 0u && AMPK_OP_EMBED == 1 && AMPK_OP_LOGIT_RULES == 22 && AMPK_M_MODEL_KIND == 0u && AMPK_KIND_VAD == 3 && AMPK_M_HEAD_DIM == 60u && AMPK_M_KV_FORMAT == 76u && AMPK_DT_Q4_0 == 2 && AMPK_DT_Q8_0 == 8, "white-box layout/enum ABI pins");

/* Explicit prototypes for Pure-Alien white-box calls (tests/ml_mobile/rt_metal_host_abi.aln). */
int64_t mh_wb_model_size(void);
int32_t mh_wb_platform_flags(void);
int32_t mh_wb_sec_info(const void *vp, uint32_t sec_id, const void **out_ptr, uint64_t *out_sz);
void mh_wb_model_set(void *vp, uint32_t field, uint64_t uval, const void *pval);
uint64_t mh_wb_model_get(const void *vp, uint32_t field);

/* Return sizeof(ampk_model) so Pure-Alien Suites 10-11 can allocate exact shallow copies. */
int64_t mh_wb_model_size(void) { return (int64_t)sizeof(ampk_model); }

/* Return compile-time platform flags: bit 0 = MSL linked (or non-Apple stub), bit 1 = Darwin host. */
int32_t mh_wb_platform_flags(void) {
#if defined(__APPLE__)
    return (AMPK_METAL_MSL_LEN > 0u) ? 3 : 2;
#else
    return 1;
#endif
}

/* Query internal section pointer and byte size on an open ampk_model: 0=META, 1=TENSORS, 2=PLAN. */
int32_t mh_wb_sec_info(const void *vp, uint32_t sec_id, const void **out_ptr, uint64_t *out_sz) {
    const ampk_model *m = (const ampk_model *)vp;
    if (!m || !out_ptr || !out_sz) return 0;
    if (sec_id == 0u) { *out_ptr = m->pi.meta; *out_sz = AMPK_META_PREFIX_BYTES; return m->pi.meta != NULL ? 1 : 0; }
    if (sec_id == 1u && m->pi.idx[AMPK_SEC_TENSORS] >= 0) {
        *out_ptr = m->tensors_sec; *out_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
        return m->tensors_sec != NULL ? 1 : 0;
    }
    if (sec_id == 2u && m->pi.idx[AMPK_SEC_PLAN] >= 0) {
        *out_ptr = m->plan_sec; *out_sz = m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
        return m->plan_sec != NULL ? 1 : 0;
    }
    return 0;
}

/* Mutate one field on a scratch ampk_model copy: 0=eff_ctx, 1=tensors, 2=plan, 3=meta, 4=r5_off, 5=fallback_reason. */
void mh_wb_model_set(void *vp, uint32_t field, uint64_t uval, const void *pval) {
    ampk_model *m = (ampk_model *)vp;
    if (!m) return;
    if (field == 0u) m->eff_ctx = (uint32_t)uval;
    else if (field == 1u) m->tensors_sec = (const uint8_t *)pval;
    else if (field == 2u) m->plan_sec = (const uint8_t *)pval;
    else if (field == 3u) m->pi.meta = (const uint8_t *)pval;
    else if (field == 4u) m->lay.r5_off = uval;
    else if (field == 5u) m->metal_stats.fallback_reason = (uint32_t)uval;
}

/* Read one field on an ampk_model: 0=eff_ctx, 1=lay.r5_off, 2=metal_stats.fallback_reason. */
uint64_t mh_wb_model_get(const void *vp, uint32_t field) {
    const ampk_model *m = (const ampk_model *)vp;
    if (!m) return 0u;
    if (field == 0u) return (uint64_t)m->eff_ctx;
    if (field == 1u) return m->lay.r5_off;
    if (field == 2u) return (uint64_t)m->metal_stats.fallback_reason;
    return 0u;
}
