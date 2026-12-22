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

/* Canonical compile-options tag required by the Section 8.4 qualification table. */
#define AMPK_MTL_COMPILE_TAG "safe-precise-nocontract"

/* Hardware 5-tuple arithmetic flags for metal-ftz-v1 (Addendum Section 3). */
enum {
    AMPK_FTZ_TINY_BEFORE_ROUNDING = 0, AMPK_FTZ_TINY_AFTER_ROUNDING_IEEE = 1,
    AMPK_FTZ_TINY_AFTER_ROUNDING_IN_FORMAT = 2
};
enum { AMPK_FTZ_SIGN_NA = 0, AMPK_FTZ_SIGN_SIGNED = 1, AMPK_FTZ_SIGN_PLUS_ZERO = 2 };

/* Portable Apple GPU family numeric constants matching Metal's MTLGPUFamilyApple1..10. */
enum {
    AMPK_MTL_FAMILY_NONE = 0, AMPK_MTL_FAMILY_APPLE1 = 1001, AMPK_MTL_FAMILY_APPLE2 = 1002,
    AMPK_MTL_FAMILY_APPLE3 = 1003, AMPK_MTL_FAMILY_APPLE4 = 1004, AMPK_MTL_FAMILY_APPLE5 = 1005,
    AMPK_MTL_FAMILY_APPLE6 = 1006, AMPK_MTL_FAMILY_APPLE7 = 1007, AMPK_MTL_FAMILY_APPLE8 = 1008,
    AMPK_MTL_FAMILY_APPLE9 = 1009, AMPK_MTL_FAMILY_APPLE10 = 1010
};

typedef struct {
    uint8_t input_daz, tininess_rule, compare_daz, daz_sign, ftz_sign, pad[3];
} ampk_metal_ftz_params;

/* Command-buffer error injection bitmask targets for ampk_metal_test_set_cmd_err_hook. */
enum {
    AMPK_MTL_CMD_ERR_NONE = 0, AMPK_MTL_CMD_ERR_STEP = 1,
    AMPK_MTL_CMD_ERR_SAMPLE = 2, AMPK_MTL_CMD_ERR_BOTH = 3
};

/* Section 7.4 Metal allowance envelope (measured at combined limits). */
typedef struct {
    uint32_t max_P, max_dispatches, max_bindings_per_cmd, max_grid_x;
    uint64_t max_scratch_bytes;
    uint32_t max_spans;
    uint64_t max_wrapped_bytes;
    uint32_t max_pipelines, max_vocab;
} ampk_metal_envelope;

/* Exact computed demand of one validated text STEP plan against an ampk_metal_envelope. */
typedef struct {
    uint32_t P, dispatches, bindings_per_cmd, max_grid_x;
    uint64_t scratch_bytes;
    uint32_t spans;
    uint64_t wrapped_bytes;
    uint32_t pipelines, vocab;
} ampk_metal_plan_demand;

/* Section 8.4 + Bounded-FTZ Addendum GPU-family qualification entry. */
typedef struct {
    const char *device_model_prefix, *gpu_family, *os_build;
    uint64_t msl_hash;
    const char *compile_opts_tag;
    uint64_t allowance_bytes;
    uint32_t profile, highest_apple_gpu_family;
    const char *mtl_device_name;
    ampk_metal_ftz_params ftz;
    ampk_metal_envelope env;
} ampk_metal_qual_entry;

/* Metal open statistics reported per opened model (Section 7.3 step 9, Section 7.4). */
typedef struct {
    uint32_t active, profile, fallback_reason, object_created;
    uint64_t residual_bytes, step_metal_bytes;
    char gpu_family[32], os_build[32];
    uint64_t allowance_bytes;
} ampk_metal_open_stats;

/* Deterministic host/test environment override for Step 4/9 testing and host-provided envelopes. */
typedef struct {
    int active;
    const char *device_model, *os_build;
    int is_ios_on_mac, has_override_entry, skip_msl_hash_check, has_live_device_mock;
    uint32_t live_gpu_family;
    const char *live_device_name;
    ampk_metal_qual_entry override_entry;
    const ampk_metal_qual_entry *custom_table;
    size_t custom_table_count;
} ampk_metal_test_env;

typedef void (*ampk_metal_create_cb_fn)(void *ctx);
typedef int (*ampk_metal_footprint_hook_fn)(void *ctx, uint64_t *out_bytes);

#if (defined(__GNUC__) || defined(__clang__)) && !defined(__wasm__)
#define AMPK_MTL_INTERNAL __attribute__((visibility("hidden")))
#else
#define AMPK_MTL_INTERNAL
#endif

/* Built-in qualification table accessor and cross-profile non-intersection validator (ampk_metal_meta.c). */
AMPK_MTL_INTERNAL const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *out_count);
AMPK_MTL_INTERNAL int ampk_metal_ftz_params_valid(const ampk_metal_ftz_params *p);
AMPK_MTL_INTERNAL int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e);
AMPK_MTL_INTERNAL int ampk_metal_qual_table_valid(const ampk_metal_qual_entry *tab, size_t cnt);
AMPK_MTL_INTERNAL int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name);

/* Step 4 prefix-level eligibility and Metal budget computation (ZERO Metal framework calls).
 * Returns 1 if prefix-eligible (populating out_qe and optional out_metal_bi), else 0 with out_reason. */
AMPK_MTL_INTERNAL int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t wmode, int is_ios_on_mac,
                                                 const ampk_budget_info *cpu_bi, const ampk_open_opts *opts,
                                                 ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi,
                                                 uint32_t *out_reason);

/* Step 9 full-plan eligibility and 9-term envelope validator (called BEFORE any Metal creation).
 * Returns 1 if eligible, else 0 with exact distinct AMPK_MTL_REJ_* code in *out_reason. */
AMPK_MTL_INTERNAL int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env,
                                               ampk_metal_plan_demand *out_demand, uint32_t *out_reason);

/* Metal open statistics getter for an open model. */
AMPK_MTL_INTERNAL int ampk_metal_open_stats_get(const ampk_model *m, ampk_metal_open_stats *out);

/* Step 9 open mutex and internal test-hook accessors shared with ampk_metal.m (ampk_metal_meta.c). */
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

/* Deterministic test hooks (ampk_metal_meta.c). Pass NULL / 0 to clear. */
AMPK_MTL_INTERNAL void ampk_metal_test_set_env_hook(const ampk_metal_test_env *env);
AMPK_MTL_INTERNAL void ampk_metal_test_set_max_buf_hook(uint64_t max_buf_bytes);
AMPK_MTL_INTERNAL void ampk_metal_test_set_cmd_err_hook(uint32_t target_mask, int one_shot);
AMPK_MTL_INTERNAL void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn cb, void *ctx);
AMPK_MTL_INTERNAL void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn fn, void *ctx);

/* Metal runtime entry points (implemented in ampk_metal.m on Apple, portable mock in ampk_metal_meta.c off Apple). */
AMPK_MTL_INTERNAL int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe,
                                      int *out_obj_created, ampk_err *e);
AMPK_MTL_INTERNAL int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
AMPK_MTL_INTERNAL int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token);
AMPK_MTL_INTERNAL void ampk_metal_close(ampk_model *m);
#if !defined(__wasm__)
/* Shared freestanding Typed Alien-S buffer-limit & optional allowance-overflow check (metal_meta_native.o). */
AMPK_MTL_INTERNAL int64_t ampk_mtl_init_check_bufs(const void *tens, int64_t tlen, void *lim_io,
                                                   int64_t llen, int64_t r5_off, int64_t max_buf);
/* Wave E3 portable Metal metadata & footprint leaves (metal_e3_native.o). */
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_fp_over_limit(int64_t allow, int64_t map_w, int64_t fp_before, int64_t fp_after);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_fill_stats_hdr(void *st, int64_t slen, const void *qe, int64_t qlen,
                                                     const void *io32, int64_t ilen);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_argmax_f32_bits(const void *logits, int64_t llen, void *out8, int64_t olen,
                                                      int64_t vocab);
/* Wave E3 Apple Metal probe, view, and 14-opcode STEP dispatch leaves (metal_apple_e3_native.o). */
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
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_verify_ftz_probe(const void *qe, int64_t qlen, const void *ou, int64_t olen);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_verify_class2_mul(const void *qe, int64_t qlen, int64_t got_bits);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_prep_argmax_probe(void *lg, int64_t llen, void *out16, int64_t olen,
                                                        int64_t c, int64_t mode);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_verify_prims_probe(const void *ib, int64_t ilen, const void *out_u, int64_t olen);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_resolve_buf_view(const void *views, int64_t vlen, const void *memplan,
                                                       int64_t mlen, void *io24, int64_t ilen);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_resolve_ten_view(const void *views, int64_t vlen, const void *ten_sec,
                                                       int64_t tlen, void *io56, int64_t ilen);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_op_pass1(const void *views, int64_t vlen, const void *memplan, int64_t mlen,
                                               void *dsc, int64_t dlen);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_op_pass2(const void *views, int64_t vlen, const void *ten_sec, int64_t tlen,
                                               void *dsc, int64_t dlen);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_build_logits_args(const void *in72, int64_t ilen, void *out288, int64_t olen);
typedef struct {
    ampk_mtl_op_args a;
    uint32_t pipe, gx, tx, pad;
} ampk_mtl_e4_probe_pkt;
AMPK_MTL_INTERNAL int64_t ampk_mtl_e3_fill_probe_buf(void *wb, int64_t wlen, int64_t mode);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e4_fill_math_probe(void *in_u, int64_t ilen, int64_t mode);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e4_verify_math_probe(const void *out_u, int64_t olen, int64_t mode);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e4_probe_op_a(void *out160, int64_t olen, int64_t kind, int64_t sub);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e4_probe_op_b(void *out160, int64_t olen, int64_t kind, int64_t sub);
typedef struct {
    uint64_t fp0, fp1, step_bytes;
    uint32_t vocab, cached_valid, cached_idx, pad;
} ampk_mtl_e5_post_io;
AMPK_MTL_INTERNAL int64_t ampk_mtl_e5_encode_argmax_args(void *out144, int64_t olen, int64_t status_off,
                                                         int64_t in0_off, int64_t vocab, int64_t max_t);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e5_post_step(const void *ctrl, int64_t clen, void *io40, int64_t ilen,
                                                int64_t flags);
AMPK_MTL_INTERNAL int64_t ampk_mtl_e5_prep_op_meta(const void *meta, int64_t mlen, const void *op64, int64_t olen,
                                                   void *dsc, int64_t dlen);
#endif

/* Shared Section 6.2 open-probe & CI-oracle vector generators (single source of truth between
 * ext/ml_mobile/ampk_metal.m, tests/ml_mobile/msl_ftz_emu.cpp, and msl_mxcsr_smoke.cpp). */
static inline void ampk_metal_probe_ftz_p5(uint32_t out_p5[24]) {
    static const uint32_t k_p5[24] = {
        0x20000000u, 0x20000000u, 0x00800000u, 0x00000000u, 0x01000000u, 0x00800000u,
        0xA0000000u, 0x1F800000u, 0x00800000u, 0x00800001u,
        0x3F7FFFFFu, 0x00800000u, 0x20000001u, 0x1FFFFFFEu,
        0x00400000u, 0x7F000000u, 0x00800000u, 0x00000001u,
        0x80000001u, 0x80000000u,
        /* compare_daz: 1e-40f (0x000116C2), 2 * 1e-40f (0x00022D84), -1e-40f (0x800116C2), +0.0f. */
        0x000116C2u, 0x00022D84u, 0x800116C2u, 0x00000000u
    };
    for (uint32_t i = 0u; i < 24u; i++) out_p5[i] = k_p5[i];
}

static inline void ampk_metal_probe_ftz_vectors(float *x_in, float *y_in, float *w_f32, float *b_f32,
                                                uint8_t *w_q8, float *cos_t, float *sin_t) {
    for (uint32_t i = 0u; i < 256u; i++)
        x_in[i] = ((i & 1u) ? -1.0f : 1.0f) * (0.25f + (float)(i & 15u) * 0.0625f);
    for (uint32_t i = 0u; i < 32u; i++) {
        y_in[i] = ((i & 2u) ? -1.0f : 1.0f) * (0.3125f + (float)((i + 3u) & 15u) * 0.0625f);
        w_f32[i] = 1.0f + (float)i * 0.015625f;
        b_f32[i] = -0.125f + (float)(i & 7u) * 0.03125f;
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
