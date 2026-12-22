/* AMPK Metal backend internal interface: Section 7.4 envelope, Section 8.4 qualification table,
 * Step 4 prefix eligibility, Step 9 plan/envelope validation, runtime lifecycle hooks, and
 * deterministic host test hooks (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.3, 7.3, 7.4, 7.11, 8.4).
 *
 * Storage rule (Section 7.11): ONLY ext/ml_mobile/ampk_metal.m (Apple) defines
 * AMPK_METAL_MSL_DEFINE_STORAGE before including this header so Linux/Android/wasm32 incur
 * zero bytes of embedded MSL source. */
#ifndef AMPK_METAL_H
#define AMPK_METAL_H

#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_metal_abi.h"
#include "ampk_validate.h"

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
const char *ampk_metal_msl_source(void);
size_t ampk_metal_msl_len(void);
#endif
#endif

/* Distinct eligibility, envelope and Step 9 rejection / fallback reason codes. */
enum {
    AMPK_MTL_OK = 0, AMPK_MTL_REJ_NOT_TEXT = 1, AMPK_MTL_REJ_IOS_ON_MAC = 2,
    AMPK_MTL_REJ_UNQUALIFIED_DEVICE = 3, AMPK_MTL_REJ_UNQUALIFIED_OS = 4, AMPK_MTL_REJ_MSL_HASH = 5,
    AMPK_MTL_REJ_NO_ALLOWANCE = 6, AMPK_MTL_REJ_BUDGET = 7, AMPK_MTL_REJ_UNSUPPORTED_OP = 8,
    AMPK_MTL_REJ_MATRIX_DTYPE = 9, AMPK_MTL_REJ_REDUCTION_LEN = 10, AMPK_MTL_REJ_ENV_P = 11,
    AMPK_MTL_REJ_ENV_DISPATCHES = 12, AMPK_MTL_REJ_ENV_BINDINGS = 13, AMPK_MTL_REJ_ENV_GRID = 14,
    AMPK_MTL_REJ_ENV_SCRATCH = 15, AMPK_MTL_REJ_ENV_SPANS = 16, AMPK_MTL_REJ_ENV_WRAPPED = 17,
    AMPK_MTL_REJ_ENV_PIPELINES = 18, AMPK_MTL_REJ_ENV_VOCAB = 19, AMPK_MTL_REJ_NO_DEVICE = 20,
    AMPK_MTL_REJ_MAX_BUF_LEN = 21, AMPK_MTL_REJ_NO_CONTRACT_CTRL = 22, AMPK_MTL_REJ_COMPILE = 23,
    AMPK_MTL_REJ_PIPELINE = 24, AMPK_MTL_REJ_BUFFER_WRAP = 25, AMPK_MTL_REJ_PROBE = 26,
    AMPK_MTL_REJ_FOOTPRINT = 27, AMPK_MTL_REJ_POLICY = 28, AMPK_MTL_REJ_BAD_PROFILE = 29,
    AMPK_MTL_REJ_DEVICE_BIND = 30
};
#define AMPK_MTL_COMPILE_TAG "safe-precise-nocontract"
enum {
    AMPK_FTZ_TINY_BEFORE_ROUNDING = 0, AMPK_FTZ_TINY_AFTER_ROUNDING_IEEE = 1,
    AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT = 2
};
enum { AMPK_FTZ_SIGN_NA = 0, AMPK_FTZ_SIGN_SIGNED = 1, AMPK_FTZ_SIGN_PLUS_ZERO = 2 };
enum {
    AMPK_MTL_FAMILY_NONE = 0, AMPK_MTL_FAMILY_APPLE1 = 1001, AMPK_MTL_FAMILY_APPLE2 = 1002,
    AMPK_MTL_FAMILY_APPLE3 = 1003, AMPK_MTL_FAMILY_APPLE4 = 1004, AMPK_MTL_FAMILY_APPLE5 = 1005,
    AMPK_MTL_FAMILY_APPLE6 = 1006, AMPK_MTL_FAMILY_APPLE7 = 1007, AMPK_MTL_FAMILY_APPLE8 = 1008,
    AMPK_MTL_FAMILY_APPLE9 = 1009, AMPK_MTL_FAMILY_APPLE10 = 1010
};
enum {
    AMPK_MTL_CMD_ERR_NONE = 0, AMPK_MTL_CMD_ERR_STEP = 1,
    AMPK_MTL_CMD_ERR_SAMPLE = 2, AMPK_MTL_CMD_ERR_BOTH = 3
};

typedef struct { uint8_t input_daz, tininess_rule, compare_daz, daz_sign, ftz_sign, pad[3]; } ampk_metal_ftz_params;
typedef struct {
    uint32_t max_P, max_dispatches, max_bindings_per_cmd, max_grid_x; uint64_t max_scratch_bytes;
    uint32_t max_spans; uint64_t max_wrapped_bytes; uint32_t max_pipelines, max_vocab;
} ampk_metal_envelope;
typedef struct {
    uint32_t P, dispatches, bindings_per_cmd, max_grid_x; uint64_t scratch_bytes;
    uint32_t spans; uint64_t wrapped_bytes; uint32_t pipelines, vocab;
} ampk_metal_plan_demand;
typedef struct {
    const char *device_model_prefix, *gpu_family, *os_build; uint64_t msl_hash;
    const char *compile_opts_tag; uint64_t allowance_bytes;
    uint32_t profile, highest_apple_gpu_family; const char *mtl_device_name;
    ampk_metal_ftz_params ftz; ampk_metal_envelope env;
} ampk_metal_qual_entry;
typedef struct {
    uint32_t active, profile, fallback_reason, object_created;
    uint64_t residual_bytes, step_metal_bytes; char gpu_family[32], os_build[32]; uint64_t allowance_bytes;
} ampk_metal_open_stats;
typedef struct {
    int active; const char *device_model, *os_build;
    int is_ios_on_mac, has_override_entry, skip_msl_hash_check, has_live_device_mock;
    uint32_t live_gpu_family; const char *live_device_name; ampk_metal_qual_entry override_entry;
    const ampk_metal_qual_entry *custom_table; size_t custom_table_count;
} ampk_metal_test_env;

typedef void (*ampk_metal_create_cb_fn)(void *ctx);
typedef int (*ampk_metal_footprint_hook_fn)(void *ctx, uint64_t *out_bytes);

#if (defined(__GNUC__) || defined(__clang__)) && !defined(__wasm__)
#define AMPK_MTL_INTERNAL __attribute__((visibility("hidden")))
#else
#define AMPK_MTL_INTERNAL
#endif

/* Built-in qualification table accessor, validator & Step 4/9/10 hooks (ampk_metal_meta.c). */
AMPK_MTL_INTERNAL const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *out_count);
AMPK_MTL_INTERNAL int ampk_metal_ftz_params_valid(const ampk_metal_ftz_params *p);
AMPK_MTL_INTERNAL int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e);
AMPK_MTL_INTERNAL int ampk_metal_qual_table_valid(const ampk_metal_qual_entry *tab, size_t cnt);
AMPK_MTL_INTERNAL int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name);
/* Step 4 prefix-level eligibility and Metal budget computation (ZERO Metal framework calls). */
AMPK_MTL_INTERNAL int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t wmode, int is_ios_on_mac,
                                                 const ampk_budget_info *cpu_bi, const ampk_open_opts *opts,
                                                 ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi,
                                                 uint32_t *out_reason);
/* Step 9 full-plan eligibility and 9-term envelope validator (called BEFORE any Metal creation). */
AMPK_MTL_INTERNAL int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env,
                                               ampk_metal_plan_demand *out_demand, uint32_t *out_reason);
AMPK_MTL_INTERNAL int ampk_metal_open_stats_get(const ampk_model *m, ampk_metal_open_stats *out);
AMPK_MTL_INTERNAL void ampk_metal_open_lock(void);
AMPK_MTL_INTERNAL void ampk_metal_open_unlock(void);
AMPK_MTL_INTERNAL void ampk_metal_fill_stats(ampk_metal_open_stats *st, uint32_t active, uint32_t reason,
                                             uint32_t obj_created, uint64_t residual, const ampk_metal_qual_entry *qe);
AMPK_MTL_INTERNAL uint64_t ampk_metal_test_get_max_buf_hook(void);
AMPK_MTL_INTERNAL int ampk_metal_test_consume_cmd_err(uint32_t target);
AMPK_MTL_INTERNAL void ampk_metal_test_notify_create(void);
AMPK_MTL_INTERNAL int ampk_metal_test_has_footprint_hook(void);
AMPK_MTL_INTERNAL int ampk_metal_test_measure_footprint(uint64_t *out_bytes);
AMPK_MTL_INTERNAL int ampk_metal_test_skip_msl_hash(void);
AMPK_MTL_INTERNAL void ampk_metal_test_set_env_hook(const ampk_metal_test_env *env);
AMPK_MTL_INTERNAL void ampk_metal_test_set_max_buf_hook(uint64_t max_buf_bytes);
AMPK_MTL_INTERNAL void ampk_metal_test_set_cmd_err_hook(uint32_t target_mask, int one_shot);
AMPK_MTL_INTERNAL void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn cb, void *ctx);
AMPK_MTL_INTERNAL void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn fn, void *ctx);

/* Metal runtime entry points (ampk_metal.m on Apple, portable mock in ampk_metal_meta.c off Apple). */
AMPK_MTL_INTERNAL int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj, ampk_err *e);
AMPK_MTL_INTERNAL int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
AMPK_MTL_INTERNAL int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token);
AMPK_MTL_INTERNAL void ampk_metal_close(ampk_model *m);
#if !defined(__wasm__)
typedef struct {
    ampk_mtl_op_args a;
    uint64_t r2_off, r3_off, r0_gpu_off, kv_layer_stride, kv_side_stride, kv_head_stride;
    uint32_t kv_row_bytes, emb, heads, kvh, hd, rope_mode, kv_fmt, pos, n_rows, pad_m;
    uint32_t pipe, gx, gy, tx, w_sp, aux_sp, w_vid, aux_vid;
    uint8_t op64[64];
} ampk_mtl_e3_op_desc;
typedef struct {
    uint64_t row_off, gpu_off, r4_off, log_off;
    uint32_t row_str, n, dt, d0, d1, lay;
    uint64_t wq, ws;
} ampk_mtl_e3_logits_in;
typedef struct { ampk_mtl_op_args a; uint32_t pipe, gx, tx, pad; } ampk_mtl_e4_probe_pkt;
typedef struct {
    uint64_t fp0, fp1, step_bytes;
    uint32_t vocab, cached_valid, cached_idx, pad;
} ampk_mtl_e5_post_io;
typedef struct {
    ampk_mtl_op_args pair[2];
    uint64_t row_off, gpu_off, r4_off, log_off;
    uint32_t row_str, n, v1_vid, nspans, w_sp_out, gx_out;
    uint64_t pad0;
} ampk_mtl_e6_logits_io;
/* Freestanding Typed Alien-S leaves (metal_meta_native.o, metal_e3_native.o, metal_apple_e3_native.o). */
#define M_FN AMPK_MTL_INTERNAL int64_t
M_FN ampk_mtl_init_check_bufs(const void *t, int64_t tl, void *l, int64_t ll, int64_t r5, int64_t mb);
M_FN ampk_mtl_e3_fp_over_limit(int64_t allow, int64_t map_w, int64_t fp0, int64_t fp1);
M_FN ampk_mtl_e3_fill_stats_hdr(void *st, int64_t sl, const void *qe, int64_t ql, const void *io, int64_t il);
M_FN ampk_mtl_e3_argmax_f32_bits(const void *lg, int64_t ll, void *o, int64_t ol, int64_t v);
M_FN ampk_mtl_e3_verify_ftz_probe(const void *qe, int64_t ql, const void *ou, int64_t ol);
M_FN ampk_mtl_e3_verify_class2_mul(const void *qe, int64_t ql, int64_t bits);
M_FN ampk_mtl_e3_prep_argmax_probe(void *lg, int64_t ll, void *o, int64_t ol, int64_t c, int64_t m);
M_FN ampk_mtl_e3_verify_prims_probe(const void *ib, int64_t il, const void *ou, int64_t ol);
M_FN ampk_mtl_e3_resolve_buf_view(const void *v, int64_t vl, const void *m, int64_t ml, void *io, int64_t il);
M_FN ampk_mtl_e3_resolve_ten_view(const void *v, int64_t vl, const void *t, int64_t tl, void *io, int64_t il);
M_FN ampk_mtl_e3_op_pass1(const void *v, int64_t vl, const void *m, int64_t ml, void *d, int64_t dl);
M_FN ampk_mtl_e3_op_pass2(const void *v, int64_t vl, const void *t, int64_t tl, void *d, int64_t dl);
M_FN ampk_mtl_e3_build_logits_args(const void *in, int64_t il, void *o, int64_t ol);
M_FN ampk_mtl_e3_fill_probe_buf(void *wb, int64_t wl, int64_t m);
M_FN ampk_mtl_e4_fill_math_probe(void *in, int64_t il, int64_t m);
M_FN ampk_mtl_e4_verify_math_probe(const void *ou, int64_t ol, int64_t m);
M_FN ampk_mtl_e4_probe_op_a(void *o, int64_t ol, int64_t k, int64_t s);
M_FN ampk_mtl_e4_probe_op_b(void *o, int64_t ol, int64_t k, int64_t s);
M_FN ampk_mtl_e5_encode_argmax_args(void *o, int64_t ol, int64_t so, int64_t io, int64_t v, int64_t mt);
M_FN ampk_mtl_e5_post_step(const void *c, int64_t cl, void *io, int64_t il, int64_t fl);
M_FN ampk_mtl_e5_prep_op_meta(const void *m, int64_t ml, const void *op, int64_t ol, void *d, int64_t dl);
M_FN ampk_mtl_e6_prep_logits(const void *v, int64_t vl, const void *t, int64_t tl, void *io, int64_t il);
M_FN ampk_mtl_e6_span_slice(const void *t, int64_t tl, int64_t idx, void *o, int64_t ol);
M_FN ampk_mtl_e6_plan_slice(const void *p, int64_t pl, int64_t f, int64_t c, void *o, int64_t ol);
M_FN ampk_mtl_e6_fill_probe_common(void *wb, int64_t wl, void *sb, int64_t sl);
#undef M_FN
#endif

/* Shared Section 6.2 open-probe & CI-oracle vector generators (ampk_metal.m + msl_*_emu.cpp). */
static inline void ampk_metal_probe_ftz_p5(uint32_t out_p5[24]) {
    static const uint32_t k_p5[24] = {
        0x20000000u, 0x20000000u, 0x00800000u, 0x00000000u, 0x01000000u, 0x00800000u,
        0xA0000000u, 0x1F800000u, 0x00800000u, 0x00800001u, 0x3F7FFFFFu, 0x00800000u,
        0x20000001u, 0x1FFFFFFEu, 0x00400000u, 0x7F000000u, 0x00800000u, 0x00000001u,
        0x80000001u, 0x80000000u, 0x000116C2u, 0x00022D84u, 0x800116C2u, 0x00000000u
    };
    for (uint32_t i = 0u; i < 24u; i++) out_p5[i] = k_p5[i];
}

static inline void ampk_metal_probe_ftz_vectors(float *x_in, float *y_in, float *w_f32, float *b_f32,
                                                uint8_t *w_q8, float *cos_t, float *sin_t) {
    for (uint32_t i = 0u; i < 256u; i++) x_in[i] = ((i & 1u) ? -1.0f : 1.0f) * (0.25f + (float)(i & 15u) * 0.0625f);
    for (uint32_t i = 0u; i < 32u; i++) {
        y_in[i] = ((i & 2u) ? -1.0f : 1.0f) * (0.3125f + (float)((i + 3u) & 15u) * 0.0625f);
        w_f32[i] = 1.0f + (float)i * 0.015625f; b_f32[i] = -0.125f + (float)(i & 7u) * 0.03125f;
        if (w_q8) w_q8[2u + i] = (uint8_t)(int8_t)((int32_t)(i * 7u) - 100);
    }
    for (uint32_t i = 0u; i < 16u; i++) { cos_t[i] = 0.8f; sin_t[i] = 0.6f; }
}

static inline void ampk_metal_probe_ftz_kv_row(uint32_t pos, int q8, float *kv, float *vv) {
    for (uint32_t j = 0u; j < 32u; j++) {
        uint32_t a0 = (pos * 7u + j * 3u + (uint32_t)q8) & 15u, b0 = (pos * 5u + j * 11u + 1u) & 15u;
        kv[j] = (((pos + j) & 1u) ? -1.0f : 1.0f) * (0.0625f + (float)a0 * 0.03125f);
        vv[j] = (((pos + j + 1u) & 1u) ? -1.0f : 1.0f) * (0.0625f + (float)b0 * 0.03125f);
    }
}

#endif /* AMPK_METAL_H */
