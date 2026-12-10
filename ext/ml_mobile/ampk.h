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
    AMPK_OK = 0,
    AMPK_ERR_ARG = 1,
    AMPK_ERR_FORMAT = 2,
    AMPK_ERR_MEMORY = 3,
    AMPK_ERR_UNSUPPORTED = 4,
    AMPK_ERR_NONFINITE = 5,
    AMPK_ERR_RANGE = 6,
    AMPK_ERR_MAP = 7,
    AMPK_ERR_BACKEND = 8,
    AMPK_ERR_MASKED = 9
};
#endif

/* Weight loading modes (Section 4.4, Section 7.2). */
enum {
    AMPK_WEIGHTS_COPY = 0,
    AMPK_WEIGHTS_MAP = 1
};

/* Backend selection modes (Section 7.3 step 4). */
enum {
    AMPK_BACKEND_AUTO = 0,
    AMPK_BACKEND_CPU = 1,
    AMPK_BACKEND_METAL_PREFERRED = 2,
    AMPK_BACKEND_METAL_REQUIRED = 3
};

/* Active Metal arithmetic profile (docs/ALIEN-ML-MOBILE-METAL-FTZ-ADDENDUM.md, Section 2). */
enum {
    AMPK_MTL_PROF_NONE = 0,
    AMPK_MTL_PROF_STRICT = 1,
    AMPK_MTL_PROF_FTZ_V1 = 2
};

/* Metal profile selection policy (docs/ALIEN-ML-MOBILE-METAL-FTZ-ADDENDUM.md, Section 2). */
enum {
    AMPK_METAL_POLICY_ANY = 0,
    AMPK_METAL_POLICY_STRICT_ONLY = 1
};

/* Tokenizer flags (Section 7.2). */
#define AMPK_TOK_PARSE_SPECIAL 1u

/* Error detail filled on non-zero return. message is always a static string. */
typedef struct {
    int code;
    const char *message;
} ampk_err;

/* Streaming or seekable byte source for ampk_open_reader / ampk_budget / ampk_verify_hash.
 * Either read_at (seekable) or read_seq (forward-only stream) must be non-NULL; size must be non-NULL.
 * Each read callback returns 0 on success (with *out_n == 0 signaling EOF) or non-zero on I/O error. */
typedef struct {
    int (*read_at)(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *out_n);
    int (*read_seq)(void *ctx, uint8_t *dst, size_t n, size_t *out_n);
    int (*size)(void *ctx, uint64_t *out_size);
    void *ctx;
} ampk_reader;

/* Open options; zero-initialized struct selects all defaults (copy mode, T_max, max_threads, auto). */
typedef struct {
    uint32_t weights;               /* AMPK_WEIGHTS_COPY (default) or AMPK_WEIGHTS_MAP */
    uint32_t max_ctx;               /* 0 => package T_max; clamped to [1, T_max] for text/Whisper */
    uint32_t threads;               /* 0 => package max_threads; clamped to [1, max_threads] */
    uint32_t backend;               /* AMPK_BACKEND_* */
    uint64_t memory_ceiling;        /* 0 => no host ceiling; mandatory if disable_avail_check != 0 */
    uint64_t margin_bytes;          /* 0 => default max(32 MiB, B / 20); hosts may only raise */
    uint32_t disable_avail_check;   /* off-iOS only, requires memory_ceiling > 0 */
    uint32_t disable_thread_pinning;/* 1 => leave worker placement/QoS to host */
    uint32_t max_input;             /* vision WASM ingress max edge (0 => 2048, up to 4096) */
    const char *force_tier;         /* NULL => auto CPU dispatch; or "scalar"/"neon"/"dotprod"/"i8mm" (requires CPU features; i8mm requires DotProd + I8MM) */
    uint32_t metal_profile_policy;  /* AMPK_METAL_POLICY_ANY (0, default) or AMPK_METAL_POLICY_STRICT_ONLY (1) */
} ampk_open_opts;

/* Memory budget breakdown reported by ampk_budget (Section 7.4). */
typedef struct {
    uint64_t total_bytes;           /* B = owned_bytes + measured_bytes */
    uint64_t owned_bytes;           /* slab (padded to 64 KiB) + (eff_threads - 1) * worker_stack_bytes */
    uint64_t measured_bytes;        /* per-open & per-thread platform/page-table allowance */
    uint64_t cgroup_bytes;          /* B_cg = B + mapped_weights_bytes not already inside B */
    uint64_t margin_bytes;          /* max(32 MiB, B / 20, opts.margin_bytes) */
    uint64_t slab_bytes;            /* exact 6-region slab size (64 KiB aligned) */
    uint64_t worker_stack_bytes;    /* per-worker stack size */
    uint64_t mapped_weights_bytes;  /* WEIGHTS size when AMPK_WEIGHTS_MAP, else 0 */
    uint32_t eff_ctx;
    uint32_t eff_threads;
    uint64_t wasm_initial_extent;   /* 0 off WebAssembly; fixed initial linear memory bytes on wasm32 */
    uint64_t wasm_retained_bytes;   /* 0 off WebAssembly; retained high-water linear memory bytes on wasm32 */
} ampk_budget_info;

/* WebAssembly two-stage async open protocol (Section 7.9). */
#define AMPK_WASM_STAGE_BYTES (8u * 1024u * 1024u)
#define AMPK_WASM_MAX_REQ_BYTES (64u * 1024u * 1024u)
#define AMPK_WASM_MAX_READS 128u

enum {
    AMPK_WASM_STAGE_STRUCT = 1,
    AMPK_WASM_STAGE_GAP = 2,
    AMPK_WASM_STAGE_OPTIONAL = 3,
    AMPK_WASM_STAGE_WEIGHTS = 4
};

typedef struct {
    uint32_t id;
    uint32_t stage;                 /* AMPK_WASM_STAGE_* */
    uint64_t offset;                /* file offset in bytes */
    uint64_t length;                /* <= 64 MiB */
} ampk_wasm_read_req;

typedef struct {
    uint32_t count;                 /* total read requests in ascending file order (<= 128) */
    uint32_t structural_count;      /* count of AMPK_WASM_STAGE_STRUCT requests */
    ampk_wasm_read_req reqs[AMPK_WASM_MAX_READS];
} ampk_wasm_reads;

/* Sampling parameters (Section 7.7). */
typedef struct {
    double temperature;             /* 0 (greedy) or [0.001, 100.0] */
    int32_t top_k;                  /* [0, vocab] (0 disables) */
    double top_p;                   /* (0.0, 1.0] */
    double min_p;                   /* [0.0, 1.0] */
    double repetition_penalty;      /* [1.0, 10.0] */
    uint64_t seed;                  /* 64-bit Philox-4x32-10 key */
} ampk_sampling;

typedef struct ampk_model ampk_model;

/* Lifecycle. */
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e);
int ampk_verify_hash(const ampk_reader *r, ampk_err *e);
void ampk_close(ampk_model *m);
uint32_t ampk_metal_active_profile(const ampk_model *m);

/* Text generation (LLMs and Whisper decoder). */
int ampk_prefill(ampk_model *m, const int32_t *tokens, int32_t n, ampk_err *e);
int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e);
int ampk_append(ampk_model *m, int32_t token, ampk_err *e);
int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e);
int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e);
const float *ampk_logits(const ampk_model *m, int32_t *out_vocab);

/* Tokenizer: text and out must not overlap; out and out_n are written only on AMPK_OK (Section 7.2). */
int ampk_tokenize(ampk_model *m, const uint8_t *text, size_t len, uint32_t flags,
                  int32_t *out, int32_t cap, int32_t *out_n, ampk_err *e);
int ampk_token_bytes(const ampk_model *m, int32_t token, const uint8_t **bytes, size_t *len);

/* Speech (Wave 5). */
int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e);
int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e);
int ampk_vad_reset(ampk_model *m, ampk_err *e);

/* Vision (SigLIP and CLIP image towers; AMPK-RS1 fixed-point resize into RGB_IN, then IMAGE_ENCODE). */
int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_embedding, int32_t *out_dim, ampk_err *e);

/* WebAssembly host interface (Wave 3, Section 7.9). */
int ampk_wasm_open_begin(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size,
                         const ampk_open_opts *o, ampk_wasm_reads *out_reads,
                         uint32_t *out_generation, ampk_err *e);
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

/* Shipped WASI glue (Wave 3, Sections 7.6, 7.9 and 7.11). */
int ampk_wasi_open_fd(int32_t fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e);
int ampk_wasi_load_image_rgb8(int32_t fd, ampk_model *m, int32_t *out_w, int32_t *out_h, ampk_err *e);

#ifdef __cplusplus
}
#endif

#endif /* AMPK_H */
