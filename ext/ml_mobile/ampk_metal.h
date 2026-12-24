/* AMPK Metal backend internal interface: Section 7.4 envelope, Section 8.4 qualification table,
 * Step 4/9/10 eligibility, lifecycle hooks, and host test hooks (only ampk_metal.m defines MSL storage). */
#ifndef AMPK_METAL_H
#define AMPK_METAL_H
#include <stddef.h>
#include <stdint.h>
#include "ampk.h"
#include "ampk_metal_abi.h"
#include "ampk_internal.h"
#if defined(__has_include)
#if __has_include("ampk_metal_msl.h")
#include "ampk_metal_msl.h"
#define AMPK_METAL_HAS_MSL_HEADER 1
#endif
#endif
#if !defined(AMPK_METAL_HAS_MSL_HEADER)
#define AMPK_METAL_MSL_XXH64 0x0ull
#define AMPK_METAL_MSL_LEN 0u
#if defined(AMPK_METAL_MSL_DEFINE_STORAGE) && AMPK_METAL_MSL_DEFINE_STORAGE
static const char ampk_metal_msl_stub_src_[] = "";
static inline const char *ampk_metal_msl_source(void) { return ampk_metal_msl_stub_src_; }
static inline size_t ampk_metal_msl_len(void) { return 0u; }
#else
const char *ampk_metal_msl_source(void); size_t ampk_metal_msl_len(void);
#endif
#endif
enum {
    AMPK_MTL_OK = 0, AMPK_MTL_REJ_NOT_TEXT = 1, AMPK_MTL_REJ_IOS_ON_MAC = 2, AMPK_MTL_REJ_UNQUALIFIED_DEVICE = 3,
    AMPK_MTL_REJ_UNQUALIFIED_OS = 4, AMPK_MTL_REJ_MSL_HASH = 5, AMPK_MTL_REJ_NO_ALLOWANCE = 6, AMPK_MTL_REJ_BUDGET = 7,
    AMPK_MTL_REJ_UNSUPPORTED_OP = 8, AMPK_MTL_REJ_MATRIX_DTYPE = 9, AMPK_MTL_REJ_REDUCTION_LEN = 10, AMPK_MTL_REJ_ENV_P = 11,
    AMPK_MTL_REJ_ENV_DISPATCHES = 12, AMPK_MTL_REJ_ENV_BINDINGS = 13, AMPK_MTL_REJ_ENV_GRID = 14, AMPK_MTL_REJ_ENV_SCRATCH = 15,
    AMPK_MTL_REJ_ENV_SPANS = 16, AMPK_MTL_REJ_ENV_WRAPPED = 17, AMPK_MTL_REJ_ENV_PIPELINES = 18, AMPK_MTL_REJ_ENV_VOCAB = 19,
    AMPK_MTL_REJ_NO_DEVICE = 20, AMPK_MTL_REJ_MAX_BUF_LEN = 21, AMPK_MTL_REJ_NO_CONTRACT_CTRL = 22, AMPK_MTL_REJ_COMPILE = 23,
    AMPK_MTL_REJ_PIPELINE = 24, AMPK_MTL_REJ_BUFFER_WRAP = 25, AMPK_MTL_REJ_PROBE = 26, AMPK_MTL_REJ_FOOTPRINT = 27,
    AMPK_MTL_REJ_POLICY = 28, AMPK_MTL_REJ_BAD_PROFILE = 29, AMPK_MTL_REJ_DEVICE_BIND = 30
};
#define AMPK_MTL_COMPILE_TAG "safe-precise-nocontract"
enum { AMPK_FTZ_TINY_BEFORE_ROUNDING = 0, AMPK_FTZ_TINY_AFTER_ROUNDING_IEEE = 1, AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT = 2 };
enum { AMPK_FTZ_SIGN_NA = 0, AMPK_FTZ_SIGN_SIGNED = 1, AMPK_FTZ_SIGN_PLUS_ZERO = 2 };
enum {
    AMPK_MTL_FAMILY_NONE = 0, AMPK_MTL_FAMILY_APPLE1 = 1001, AMPK_MTL_FAMILY_APPLE2 = 1002, AMPK_MTL_FAMILY_APPLE3 = 1003,
    AMPK_MTL_FAMILY_APPLE4 = 1004, AMPK_MTL_FAMILY_APPLE5 = 1005, AMPK_MTL_FAMILY_APPLE6 = 1006, AMPK_MTL_FAMILY_APPLE7 = 1007,
    AMPK_MTL_FAMILY_APPLE8 = 1008, AMPK_MTL_FAMILY_APPLE9 = 1009, AMPK_MTL_FAMILY_APPLE10 = 1010
};
enum { AMPK_MTL_CMD_ERR_NONE = 0, AMPK_MTL_CMD_ERR_STEP = 1, AMPK_MTL_CMD_ERR_SAMPLE = 2, AMPK_MTL_CMD_ERR_BOTH = 3 };
typedef struct { uint8_t input_daz, tininess_rule, compare_daz, daz_sign, ftz_sign, pad[3]; } ampk_metal_ftz_params;
typedef struct { uint32_t max_P, max_dispatches, max_bindings_per_cmd, max_grid_x; uint64_t max_scratch_bytes; uint32_t max_spans; uint64_t max_wrapped_bytes; uint32_t max_pipelines, max_vocab; } ampk_metal_envelope;
typedef struct { uint32_t P, dispatches, bindings_per_cmd, max_grid_x; uint64_t scratch_bytes; uint32_t spans; uint64_t wrapped_bytes; uint32_t pipelines, vocab; } ampk_metal_plan_demand;
typedef struct { const char *device_model_prefix, *gpu_family, *os_build; uint64_t msl_hash; const char *compile_opts_tag; uint64_t allowance_bytes; uint32_t profile, highest_apple_gpu_family; const char *mtl_device_name; ampk_metal_ftz_params ftz; ampk_metal_envelope env; } ampk_metal_qual_entry;
typedef struct { uint32_t active, profile, fallback_reason, object_created; uint64_t residual_bytes, step_metal_bytes; char gpu_family[32], os_build[32]; uint64_t allowance_bytes; } ampk_metal_open_stats;
typedef struct { int active; const char *device_model, *os_build; int is_ios_on_mac, has_override_entry, skip_msl_hash_check, has_live_device_mock; uint32_t live_gpu_family; const char *live_device_name; ampk_metal_qual_entry override_entry; const ampk_metal_qual_entry *custom_table; size_t custom_table_count; } ampk_metal_test_env;
typedef void (*ampk_metal_create_cb_fn)(void *ctx); typedef int (*ampk_metal_footprint_hook_fn)(void *ctx, uint64_t *out_bytes);
#define M_I AMPK_INTERNAL
M_I const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *out_count);
M_I int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e);
M_I int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name);
M_I int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t wmode, int is_ios_on_mac, const ampk_budget_info *cpu_bi, const ampk_open_opts *opts, ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi, uint32_t *out_reason);
M_I int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env, ampk_metal_plan_demand *out_demand, uint32_t *out_reason);
M_I int ampk_metal_open_stats_get(const ampk_model *m, ampk_metal_open_stats *out);
M_I void ampk_metal_open_lock(void); M_I void ampk_metal_open_unlock(void); M_I void ampk_metal_test_notify_create(void);
M_I void ampk_metal_fill_stats(ampk_metal_open_stats *st, uint32_t active, uint32_t reason, uint32_t obj_created, uint64_t residual, const ampk_metal_qual_entry *qe);
M_I uint64_t ampk_metal_test_get_max_buf_hook(void); M_I int ampk_metal_test_has_footprint_hook(void); M_I int ampk_metal_test_skip_msl_hash(void);
M_I int ampk_metal_test_consume_cmd_err(uint32_t target); M_I int ampk_metal_test_measure_footprint(uint64_t *out_bytes);
M_I void ampk_metal_test_set_env_hook(const ampk_metal_test_env *env); M_I void ampk_metal_test_set_max_buf_hook(uint64_t max_buf_bytes);
M_I void ampk_metal_test_set_cmd_err_hook(uint32_t target_mask, int one_shot); M_I void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn cb, void *ctx);
M_I void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn fn, void *ctx);
M_I int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj, ampk_err *e); M_I int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
M_I int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token); M_I void ampk_metal_close(ampk_model *m);
#undef M_I
#if !defined(__wasm__)
typedef struct {
    ampk_mtl_op_args a; uint64_t r2_off, r3_off, r0_gpu_off, kv_layer_stride, kv_side_stride, kv_head_stride;
    uint32_t kv_row_bytes, emb, heads, kvh, hd, rope_mode, kv_fmt, pos, n_rows, pad_m, pipe, gx, gy, tx, w_sp, aux_sp, w_vid, aux_vid; uint8_t op64[64];
} ampk_mtl_e3_op_desc;
typedef struct { ampk_mtl_op_args a; uint32_t pipe, gx, tx, pad; } ampk_mtl_e4_probe_pkt;
typedef struct { uint64_t fp0, fp1, step_bytes; uint32_t vocab, cached_valid, cached_idx, pad; } ampk_mtl_e5_post_io;
typedef struct { ampk_mtl_op_args pair[2]; uint64_t row_off, gpu_off, r4_off, log_off; uint32_t row_str, n, v1_vid, nspans, w_sp_out, gx_out; uint64_t pad0; } ampk_mtl_e6_logits_io;
AMPK_INTERNAL int64_t
    ampk_mtl_str_op(AMPK_RO, AMPK_RO, int64_t), ampk_mtl_str_copy(AMPK_RW, AMPK_RO),
    ampk_mtl_entry_valid(AMPK_RO, AMPK_RO, int64_t), ampk_mtl_lookup_op(AMPK_RW, int64_t, int64_t, int64_t),
    ampk_mtl_prefix_budget(AMPK_RO, AMPK_RW, AMPK_RO), ampk_mtl_plan_gate(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW,
        int64_t, int64_t, int64_t, int64_t, int64_t, int64_t),
    ampk_mtl_init_check_bufs(AMPK_RO, AMPK_RW, int64_t, int64_t), ampk_mtl_e3_argmax_f32_bits(AMPK_RO, int64_t),
    ampk_mtl_e3_fp_over_limit(int64_t, int64_t, int64_t, int64_t), ampk_mtl_e3_verify_ftz_probe(AMPK_RO, AMPK_RO),
    ampk_mtl_e3_fill_stats_hdr(AMPK_RW, AMPK_RO, int64_t, int64_t, int64_t, int64_t),
    ampk_mtl_e3_verify_class2_mul(AMPK_RO, int64_t), ampk_mtl_e3_prep_argmax_probe(AMPK_RW, AMPK_RW, int64_t, int64_t),
    ampk_mtl_e3_verify_prims_probe(AMPK_RO, AMPK_RO), ampk_mtl_e3_resolve_buf_view(AMPK_RO, AMPK_RO, AMPK_RW),
    ampk_mtl_e3_op_pass1(AMPK_RO, AMPK_RO, AMPK_RW), ampk_mtl_e3_op_pass2(AMPK_RO, AMPK_RO, AMPK_RW),
    ampk_mtl_e3_fill_probe_buf(AMPK_RW, int64_t), ampk_mtl_e4_fill_math_probe(AMPK_RW, int64_t),
    ampk_mtl_e4_verify_math_probe(AMPK_RO, int64_t), ampk_mtl_e4_probe_op_a(AMPK_RW, int64_t, int64_t),
    ampk_mtl_e4_probe_op_b(AMPK_RW, int64_t, int64_t),
    ampk_mtl_e5_encode_argmax_args(AMPK_RW, int64_t, int64_t, int64_t, int64_t),
    ampk_mtl_e5_post_step(AMPK_RO, AMPK_RW, int64_t), ampk_mtl_e5_prep_op_meta(AMPK_RO, AMPK_RO, AMPK_RW),
    ampk_mtl_e6_prep_logits(AMPK_RO, AMPK_RO, AMPK_RW), ampk_mtl_e6_span_slice(AMPK_RO, int64_t, AMPK_RW),
    ampk_mtl_e6_plan_slice(AMPK_RO, int64_t, int64_t, AMPK_RW), ampk_mtl_e6_fill_probe_common(AMPK_RW, AMPK_RW),
    ampk_mtl_e7_verify_class1_kv(AMPK_RO), ampk_mtl_e7_prep_class2(AMPK_RW, AMPK_RW, int64_t),
    ampk_mtl_e7_verify_class2_kv(AMPK_RO), ampk_mtl_e7_fill_matmul_xf(AMPK_RW, int64_t), ampk_mtl_e11_ftz_p5(AMPK_RW),
    ampk_mtl_e11_ftz_kv_row(int64_t, int64_t, AMPK_RW, AMPK_RW),
    ampk_mtl_e11_ftz_vectors(AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RW);
#endif
#endif /* AMPK_METAL_H */
