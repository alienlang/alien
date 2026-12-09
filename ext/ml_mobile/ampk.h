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
} ampk_budget_info;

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

/* Vision (Wave 6). */
int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h,
                     int32_t stride, const float **out_embedding, int32_t *out_dim, ampk_err *e);

#ifdef __cplusplus
}
#endif

#endif /* AMPK_H */
