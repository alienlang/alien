/* AMPK public C11 runtime API (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.2). */
#ifndef AMPK_H
#define AMPK_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Status and error codes (Sections 5.7, 7.2). */
#if !defined(AMPK_NUMERICS_H) && !defined(AMPK_ERR_CODES_DEFINED)
#define AMPK_ERR_CODES_DEFINED 1
enum {
    AMPK_OK = 0, AMPK_ERR_ARG = 1, AMPK_ERR_FORMAT = 2, AMPK_ERR_MEMORY = 3, AMPK_ERR_UNSUPPORTED = 4,
    AMPK_ERR_NONFINITE = 5, AMPK_ERR_RANGE = 6, AMPK_ERR_MAP = 7, AMPK_ERR_BACKEND = 8, AMPK_ERR_MASKED = 9
};
#endif

/* Weight loading, backend selection, Metal arithmetic profile and policy modes. */
enum { AMPK_WEIGHTS_COPY = 0, AMPK_WEIGHTS_MAP = 1 };
enum { AMPK_BACKEND_AUTO = 0, AMPK_BACKEND_CPU = 1, AMPK_BACKEND_METAL_PREFERRED = 2, AMPK_BACKEND_METAL_REQUIRED = 3 };
enum { AMPK_MTL_PROF_NONE = 0, AMPK_MTL_PROF_STRICT = 1, AMPK_MTL_PROF_FTZ_V1 = 2 };
enum { AMPK_METAL_POLICY_ANY = 0, AMPK_METAL_POLICY_STRICT_ONLY = 1 };

#define AMPK_TOK_PARSE_SPECIAL 1u

typedef struct { int code; const char *message; } ampk_err;

/* Streaming or seekable byte source (read_at or read_seq non-NULL; size non-NULL; 0 = ok). */
typedef struct {
    int (*read_at)(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *out_n);
    int (*read_seq)(void *ctx, uint8_t *dst, size_t n, size_t *out_n);
    int (*size)(void *ctx, uint64_t *out_size);
    void *ctx;
} ampk_reader;

/* Open options; zero-initialized selects all defaults. */
typedef struct {
    uint32_t weights, max_ctx, threads, backend;
    uint64_t memory_ceiling, margin_bytes;
    uint32_t disable_avail_check, disable_thread_pinning, max_input;
    const char *force_tier;
    uint32_t metal_profile_policy;
} ampk_open_opts;

/* Memory budget breakdown reported by ampk_budget (Section 7.4). */
typedef struct {
    uint64_t total_bytes, owned_bytes, measured_bytes, cgroup_bytes, margin_bytes;
    uint64_t slab_bytes, worker_stack_bytes, mapped_weights_bytes;
    uint32_t eff_ctx, eff_threads;
    uint64_t wasm_initial_extent, wasm_retained_bytes;
} ampk_budget_info;

/* WebAssembly two-stage async open protocol (Section 7.9). */
#define AMPK_WASM_STAGE_BYTES (8u * 1024u * 1024u)
#define AMPK_WASM_MAX_REQ_BYTES (64u * 1024u * 1024u)
#define AMPK_WASM_MAX_READS 128u
enum { AMPK_WASM_STAGE_STRUCT = 1, AMPK_WASM_STAGE_GAP = 2, AMPK_WASM_STAGE_OPTIONAL = 3, AMPK_WASM_STAGE_WEIGHTS = 4 };
typedef struct { uint32_t id, stage; uint64_t offset, length; } ampk_wasm_read_req;
typedef struct { uint32_t count, structural_count; ampk_wasm_read_req reqs[AMPK_WASM_MAX_READS]; } ampk_wasm_reads;

/* Sampling parameters (Section 7.7). */
typedef struct {
    double temperature;
    int32_t top_k;
    double top_p, min_p, repetition_penalty;
    uint64_t seed;
} ampk_sampling;

typedef struct ampk_model ampk_model;

/* Lifecycle, text generation, tokenizer, speech, vision, WebAssembly & WASI APIs. */
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e);
int ampk_verify_hash(const ampk_reader *r, ampk_err *e);
void ampk_close(ampk_model *m);
uint32_t ampk_metal_active_profile(const ampk_model *m);

int ampk_prefill(ampk_model *m, const int32_t *tokens, int32_t n, ampk_err *e);
int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e);
int ampk_append(ampk_model *m, int32_t token, ampk_err *e);
int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e);
int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e);
const float *ampk_logits(const ampk_model *m, int32_t *out_vocab);

int ampk_tokenize(ampk_model *m, const uint8_t *text, size_t len, uint32_t flags,
                  int32_t *out, int32_t cap, int32_t *out_n, ampk_err *e);
int ampk_token_bytes(const ampk_model *m, int32_t token, const uint8_t **bytes, size_t *len);

int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e);
int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e);
int ampk_vad_reset(ampk_model *m, ampk_err *e);
int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_embedding, int32_t *out_dim, ampk_err *e);

int ampk_wasm_open_begin(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size, const ampk_open_opts *o,
                         ampk_wasm_reads *out_reads, uint32_t *out_generation, ampk_err *e);
uint8_t *ampk_wasm_stage(void);
uint8_t *ampk_wasm_image_ingress(uint32_t *out_cap);
int ampk_wasm_open_write(uint32_t generation, uint32_t request, uint32_t offset, uint32_t len, ampk_err *e);
int ampk_wasm_open_finish(uint32_t generation, uint64_t final_length, ampk_model **out, ampk_err *e);
void ampk_wasm_open_abort(uint32_t generation);
uint64_t ampk_wasm_initial_extent(void);
uint64_t ampk_wasm_retained_bytes(void);
uint8_t *ampk_wasm_ctl_buf(uint32_t *out_cap);
int ampk_wasm_budget_prefix(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size,
                            const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e);
int ampk_wasi_open_fd(int32_t fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_wasi_load_image_rgb8(int32_t fd, ampk_model *m, int32_t *out_w, int32_t *out_h, ampk_err *e);

#ifdef __cplusplus
}
#endif

#endif /* AMPK_H */
