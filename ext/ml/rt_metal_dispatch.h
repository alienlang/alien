#ifndef ALIEN_ML_RT_METAL_DISPATCH_H
#define ALIEN_ML_RT_METAL_DISPATCH_H

/* -------------------------------------------------------------------------
 * Apple Silicon Metal session wiring for the alien_ml_rt daemon.
 *
 * `alien_ml_rt --device metal` (or `metal:0`, `--backend metal`) opens one
 * RtMetalCtx (ext/ml/rt_metal_ops.{h,m}). Every slot of a Metal session is a
 * shared-storage MTLBuffer whose CPU-visible contents back RtSlot.host_ptr, so
 * UPLOAD / UPLOAD_INLINE / DOWNLOAD / FILL and every host verb operate on the
 * GPU buffer in place (unified memory, zero staging copies); all Metal compute
 * calls are synchronous, so host reads after a verb are always coherent.
 *
 * Device verbs (destination-passing; every handle is caller owned; the reply is
 * the destination handle). They run on Metal sessions through rt_metal_* and on
 * CPU sessions through the exact FP32 host reference below, so one client can
 * compare both backends bit-for-bit in shape and closely in value:
 *   MTL_GEMM dt A B C M N K ta tb        dt f32|f16, C[M,N] = op(A) op(B)
 *   MTL_GEMV dt A B Y N K tb             y = a B ([K,N]) or a B^T (tb, [N,K])
 *   MTL_Q8_0_GEMV A W S Y N K            W u8 (int8 bits) [N,K], S f32 [N]
 *   MTL_Q4_G32_GEMV A W S Y N K gs       W u8 [N,K/2] nibbles, S f32 [N,K/gs]
 *   MTL_RMSNORM X W|0 Y rows D eps
 *   MTL_ROPE X COS SIN Y rows S D pos_off bwd   cos/sin [pos_off+S, D/2]
 *   MTL_SOFTMAX X Y rows D
 *   MTL_SWIGLU G U O n
 *   MTL_SDPA Q K V O B H Hkv Sq Sk Skcap D scale causal   K/V [B,Hkv,Skcap,D]
 *   MTL_ADD A B O n
 *   MTL_EMBED TABLE IDS O T D V          IDS u32|i32|i64, ids >= V rejected
 *   MTL_CAST X Y n                       f32 -> f16 or f16 -> f32 by slot dtypes
 *   MTL_COPY SRC DST n0 n1 n2 soff ss0 ss1 doff ds0 ds1   3D strided f32 copy
 *   MTL_SIMDGROUP 0|1                    toggles simdgroup_matrix GEMM (reply: state)
 *   MTL_INFO                             backend / Metal device key=value payload
 * The generic GEMM and CAST (f32/f16) verbs also run on Metal for Metal slots.
 * On hosts without Metal, `--device metal` prints `ERR_NO_METAL <reason>` on
 * stdout and stderr and exits with RT_MTL_EXIT_NO_METAL, before any socket or
 * session directory is created.
 * ------------------------------------------------------------------------- */

#include <stdarg.h>
#include <stddef.h>

#include "rt_metal_ops.h"

#define RT_MTL_EXIT_NO_METAL 3

/* Defined later in alien_ml_rt.c. */
static void send_err(int fd, uint64_t req_id, int op_idx, const char *code, const char *msg);
static void send_ok(int fd, uint64_t req_id, const char *payload);
static void send_ok_u64(int fd, uint64_t req_id, uint64_t val);
static bool resolve_ref(RtState *st, const char *tok, bool in_batch, const uint64_t *reg_h, int cur_op,
                        uint64_t *out_h, char *errcode, char *errbuf, size_t errsz);
static int rt_alloc_slot(RtState *st, RtDtype dt, int64_t numel, uint64_t *out_h, char *errbuf, size_t errsz);
static void rt_free_slot_idx(RtState *st, int slot);

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t op;
    uint64_t dt;
    uint64_t sid[4];
    uint64_t sdt[4];
    uint64_t sn[4];
    uint64_t p[10];
} RtMtlW4eReq;

typedef struct {
    uint64_t n_a;
    uint64_t n_b;
    uint64_t n_c;
    uint64_t n_o;
    uint64_t aux0;
    uint64_t aux1;
} RtMtlW4ePlan;

_Static_assert(sizeof(RtMetalCopy3D) == 64u && offsetof(RtMetalCopy3D, src_off) == 16u &&
               offsetof(RtMetalCopy3D, dst_off) == 40u, "MtlCopy3D ABI pin");
_Static_assert(sizeof(RtMtlW4eReq) == 192u && offsetof(RtMtlW4eReq, sid) == 16u &&
               offsetof(RtMtlW4eReq, sn) == 80u && offsetof(RtMtlW4eReq, p) == 112u, "MtlPlanReq ABI pin");
_Static_assert(sizeof(RtMtlW4ePlan) == 48u && offsetof(RtMtlW4ePlan, aux1) == 40u, "MtlPlanOut ABI pin");

extern int64_t w4e_as_mtl_parse_dev(const uint8_t *s, int64_t n, uint8_t *out_ord, int64_t olen);
extern int64_t w4e_as_mtl_sanitize_name(uint8_t *buf, int64_t n);
extern int64_t w4e_as_mtl_verb_id(const uint8_t *s, int64_t n);
extern int64_t w4e_as_mtl_embed_ids_ok(const uint8_t *ids, int64_t ibytes, int64_t t_cnt, int64_t vocab, int64_t kind);
extern int64_t w4e_as_mtl_wire_schema(int64_t op);
extern int64_t w4e_as_mtl_status_class(int64_t status, int64_t vulkan);
extern int64_t w4e_as_mtl_copy_extents(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
#ifdef ALIEN_ML_WITH_VULKAN
extern int64_t w4e_as_mtl_vk_plan(int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
#endif
#define MTL_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define MTL_OUT(x) (uint8_t *)&(x), (int64_t)sizeof(x)
extern int64_t w4e_as_mtl_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w4e_as_mtl_cpu_cast(const uint8_t *src, int64_t slen, uint8_t *dst, int64_t dlen, int64_t n, int64_t to16);
extern int64_t w4e_as_mtl_cpu_embed4(const uint8_t *tbl, int64_t tlen, const uint8_t *ids, int64_t ilen, uint8_t *out, int64_t olen);
extern int64_t w4e_as_mtl_cpu_embed8(const uint8_t *tbl, int64_t tlen, const uint8_t *ids, int64_t ilen, uint8_t *out, int64_t olen);
#endif

/* -------------------------------------------------------------------------
 * 1. Session lifecycle and slot storage
 * ------------------------------------------------------------------------- */

/* Parses named --device values; false for plain CUDA ordinals. */
static bool rt_parse_device_name(const char *v, const char **backend, uint64_t *ordinal) {
    static const char *const names[] = { "cpu", "auto", "cuda", "metal", "vulkan" };
#ifdef ALIEN_ML_HAVE_W4E_LEAVES
    uint64_t ord = 0;
    int64_t id = w4e_as_mtl_parse_dev((const uint8_t *)v, (int64_t)strlen(v), (uint8_t *)&ord, 8);
    if (id < 0 || id >= 5) return false;
    *backend = names[id];
    *ordinal = ord;
    return true;
#else
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        size_t n = strlen(names[i]);
        if (strncmp(v, names[i], n) != 0) continue;
        if (v[n] == '\0') {
            *backend = names[i];
            *ordinal = 0;
            return true;
        }
        uint64_t ord = 0;
        if (i >= 2 && v[n] == ':' && rt_parse_u64(v + n + 1, &ord) && ord <= INT_MAX) {
            *backend = names[i];
            *ordinal = ord;
            return true;
        }
    }
    return false;
#endif
}

/* Opens the Metal context; only the system default GPU (ordinal 0) exists. */
static bool rt_mtl_init(RtState *st, int device_id, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)device_id;
    snprintf(errbuf, errsz, "Metal backend requires -DALIEN_ML_HAVE_W4E_LEAVES");
    return false;
#else
    if (device_id != 0) {
        snprintf(errbuf, errsz, "only metal:0 (the system default GPU) is supported");
        return false;
    }
    RtMetalCtx *ctx = NULL;
    RtMetalStatus ms = rt_metal_init(&ctx, errbuf, errsz);
    if (ms != RT_METAL_OK || !ctx) {
        if (errbuf[0] == '\0') snprintf(errbuf, errsz, "rt_metal_init failed (%d)", (int)ms);
        return false;
    }
    RtMetalInfo info;
    memset(&info, 0, sizeof(info));
    (void)rt_metal_info(ctx, &info);
    st->metal = ctx;
    st->is_metal = true;
    st->device_id = 0;
    snprintf(st->device_name, sizeof(st->device_name), "%s", info.device_name);
    (void)w4e_as_mtl_sanitize_name((uint8_t *)st->device_name, (int64_t)sizeof(st->device_name));
    return true;
#endif
}

/* Reports a failed --device metal open deterministically and returns the daemon exit code. */
static int rt_mtl_fail_no_metal(RtState *st, const char *why) {
    printf("ERR_NO_METAL %s\n", why && why[0] ? why : "Metal unavailable");
    fflush(stdout);
    fprintf(stderr, "[alien-ml-rt] ERR_NO_METAL: %s\n", why && why[0] ? why : "Metal unavailable");
    free(st);
    return RT_MTL_EXIT_NO_METAL;
}

/* Backend name for the READY handshake and INFO. */
static const char *rt_mtl_backend_name(const RtState *st) {
#ifdef ALIEN_ML_WITH_VULKAN
    if (st->vulkan) return "vulkan";
#endif
    return st->is_metal ? "metal" : (st->is_cuda ? "cuda" : "cpu");
}

/* Allocates a shared MTLBuffer for a slot and exposes its contents as the slot's host pointer. */
static bool rt_mtl_slot_alloc(RtState *st, size_t nbytes, bool zero_init, void **host_ptr,
                              uint64_t *metal_h, char *errbuf, size_t errsz) {
    st->arena_bind_ptr = NULL;
    st->arena_bind_nbytes = 0;
    uint64_t h = 0;
    if (rt_metal_alloc(st->metal, nbytes, &h) != RT_METAL_OK || h == 0) {
        snprintf(errbuf, errsz, "metal buffer allocation failed: %s", rt_metal_last_error(st->metal));
        return false;
    }
    size_t lb = 0;
    void *p = rt_metal_buffer_contents(st->metal, h, &lb);
    if (!p || lb < nbytes) {
        (void)rt_metal_free(st->metal, h);
        snprintf(errbuf, errsz, "metal buffer has no CPU-visible contents");
        return false;
    }
    if (zero_init && nbytes > 0) memset(p, 0, nbytes);
    *host_ptr = p;
    *metal_h = h;
    return true;
}

/* Returns a slot's MTLBuffer to the Metal pool and clears its Metal identity. */
static void rt_mtl_slot_free(RtState *st, RtSlot *s) {
    if (st->metal && s->metal_handle != 0) (void)rt_metal_free(st->metal, s->metal_handle);
    s->metal_handle = 0;
    s->is_metal = false;
    s->host_ptr = NULL;
}

/* Destroys the Metal context after every slot has been freed. */
static void rt_mtl_shutdown(RtState *st) {
    if (st->metal) rt_metal_destroy(st->metal);
    st->metal = NULL;
    st->is_metal = false;
}

/* SYNC barrier for Metal sessions (true when not Metal or when the queue drained). */
static bool rt_mtl_sync(RtState *st) {
    return !st->is_metal || rt_metal_sync(st->metal) == RT_METAL_OK;
}

/* -------------------------------------------------------------------------
 * 2. Argument parsing and validation shared by both backends
 * ------------------------------------------------------------------------- */

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    char *code;
    char *buf;
    size_t sz;
} RtMtlErr;

typedef struct {
    RtSlot *s;
    uint64_t h;
} RtMtlArg;

/* Records an error code and formatted message, always returning false. */
static bool rt_mtl_fail(RtMtlErr *e, const char *code, const char *fmt, ...) {
    snprintf(e->code, 32, "%s", code);
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(e->buf, e->sz, fmt, ap);
    va_end(ap);
    return false;
}

/* Numeric inputs to w4e_as_mtl_status_class are part of the driver ABI. */
_Static_assert(RT_METAL_OK == 0 && RT_METAL_ERR_UNAVAILABLE == -1 && RT_METAL_ERR_INVALID_ARG == -2 &&
               RT_METAL_ERR_OOM == -3 && RT_METAL_ERR_BAD_HANDLE == -6 && RT_METAL_ERR_OVERFLOW == -7,
               "W4E Metal status values");

/* Maps an RtMetalStatus onto the daemon's error codes. */
static bool rt_mtl_status(RtState *st, RtMetalStatus ms, const char *what, RtMtlErr *e) {
    switch (w4e_as_mtl_status_class(ms, 0)) {
        case 0: return true;
        case 1:
            return rt_mtl_fail(e, "ERR_INVALID_ARG", "%s rejected by Metal (%d): %s", what, (int)ms,
                               rt_metal_last_error(st->metal));
        case 2: return rt_mtl_fail(e, "ERR_STALE_HANDLE", "%s: stale Metal buffer", what);
        case 3: return rt_mtl_fail(e, "ERR_OOM", "%s: Metal out of memory", what);
        case 4: return rt_mtl_fail(e, "ERR_NO_METAL", "%s: Metal unavailable", what);
        default:
            return rt_mtl_fail(e, "ERR_METAL", "%s failed (%d): %s", what, (int)ms, rt_metal_last_error(st->metal));
    }
}

/* Resolves a handle token to a slot usable by the session's device verbs, optionally pinning dtype. */
static bool rt_mtl_arg(RtState *st, const char *tok, int want_dt, RtMtlArg *out, RtMtlErr *e) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return rt_mtl_fail(e, "ERR_PARSE", "bad handle '%.32s'", tok);
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) return rt_mtl_fail(e, "ERR_STALE_HANDLE", "stale handle %" PRIu64, h);
    if (s->is_mmap || s->is_cuda || (st->is_metal && !s->is_metal) || (!s->host_ptr && s->nbytes > 0)) {
        return rt_mtl_fail(e, "ERR_INVALID_ARG", "handle %" PRIu64 " is not a %s device buffer", h,
                           st->is_metal ? "Metal" : "host");
    }
    if (want_dt >= 0 && s->dtype != (RtDtype)want_dt) {
        return rt_mtl_fail(e, "ERR_INVALID_ARG", "handle %" PRIu64 " has the wrong dtype", h);
    }
    out->s = s;
    out->h = h;
    return true;
}

/* Parses an extent in [0, RT_METAL_MAX_DIM]. */
static bool rt_mtl_u32(const char *tok, uint32_t *out, RtMtlErr *e) {
    uint64_t v = 0;
    if (!rt_parse_u64(tok, &v)) return rt_mtl_fail(e, "ERR_PARSE", "bad integer '%.32s'", tok);
    if (v > RT_METAL_MAX_DIM) return rt_mtl_fail(e, "ERR_INVALID_ARG", "extent %" PRIu64 " too large", v);
    *out = (uint32_t)v;
    return true;
}

/* Parses a 0/1 flag. */
static bool rt_mtl_flag(const char *tok, bool *out, RtMtlErr *e) {
    if (strcmp(tok, "0") == 0 || strcmp(tok, "1") == 0) {
        *out = tok[0] == '1';
        return true;
    }
    return rt_mtl_fail(e, "ERR_PARSE", "expected 0 or 1, got '%.32s'", tok);
}

/* Parses a finite f32 scalar with full-token consumption. */
static bool rt_mtl_f32(const char *tok, float *out, RtMtlErr *e) {
    char *end = NULL;
    errno = 0;
    float v = strtof(tok, &end);
    if (!end || *end != '\0' || end == tok || errno != 0 || !isfinite(v)) {
        return rt_mtl_fail(e, "ERR_PARSE", "bad float '%.32s'", tok);
    }
    *out = v;
    return true;
}

static const char *const rt_mtl_names[] = {
    "MTL_GEMM", "MTL_GEMV", "MTL_Q8_0_GEMV", "MTL_Q4_G32_GEMV", "MTL_RMSNORM",
    "MTL_ROPE", "MTL_SOFTMAX", "MTL_SWIGLU", "MTL_SDPA", "MTL_ADD", "MTL_EMBED",
    "MTL_CAST", "MTL_COPY", "MTL_SIMDGROUP", "GEMM"
};

/* Translate live daemon slots into the leaf's checked planner ABI. */
static int rt_mtl_plan(int op, RtDtype dt, const RtMtlArg sa[4], const uint64_t p[10], RtMtlW4ePlan *po) {
    RtMtlW4eReq req = {.op = (uint64_t)op, .dt = (uint64_t)dt};
    for (int i = 0; i < 4; ++i) {
        const RtSlot *slot = sa[i].s;
        if (slot) {
            req.sid[i] = (uint64_t)(uintptr_t)slot;
            req.sdt[i] = (uint64_t)slot->dtype;
            req.sn[i] = (uint64_t)slot->numel;
        }
    }
    memcpy(req.p, p, sizeof(req.p));
    *po = (RtMtlW4ePlan){0};
    return (int)w4e_as_mtl_plan_op(MTL_IN(req), MTL_OUT(*po));
}

/* Parses the f32|f16 dtype token used by MTL_GEMM / MTL_GEMV. */
static bool rt_mtl_dt(const char *tok, RtDtype *dt, RtMtlErr *e) {
    if (strcmp(tok, "f32") == 0) *dt = DT_F32;
    else if (strcmp(tok, "f16") == 0) *dt = DT_F16;
    else return rt_mtl_fail(e, "ERR_PARSE", "dtype must be f32 or f16");
    return true;
}

/* -------------------------------------------------------------------------
 * 3. Exact FP32 host reference kernels (CPU sessions)
 * ------------------------------------------------------------------------- */

/* Reads element i of an f32 or f16 buffer as f32. */
static inline float rt_mtl_ld(const void *p, bool f16, uint64_t i) {
    return f16 ? rt_f16_to_f32(((const uint16_t *)p)[i]) : ((const float *)p)[i];
}

/* Writes element i of an f32 or f16 buffer (binary16 rounds to nearest even). */
static inline void rt_mtl_st(void *p, bool f16, uint64_t i, float v) {
    if (f16) ((uint16_t *)p)[i] = rt_f32_to_f16(v);
    else ((float *)p)[i] = v;
}

/* C[M,N] = op(A) op(B) with FP64 accumulation and one rounding to the output dtype. */
static void rt_mtl_cpu_gemm(const void *A, const void *B, void *C, bool f16, uint32_t M, uint32_t N,
                            uint32_t K, bool ta, bool tb) {
    for (uint64_t m = 0; m < M; ++m) {
        for (uint64_t n = 0; n < N; ++n) {
            double acc = 0.0;
            for (uint64_t k = 0; k < K; ++k) {
                float a = rt_mtl_ld(A, f16, ta ? k * M + m : m * K + k);
                float b = rt_mtl_ld(B, f16, tb ? n * K + k : k * N + n);
                acc += (double)a * (double)b;
            }
            rt_mtl_st(C, f16, m * N + n, (float)acc);
        }
    }
}

/* y[n] = scale[n] * sum_k a[k] * W[n,k] with signed int8 weights. */
static void rt_mtl_cpu_q8(const float *a, const int8_t *w, const float *s, float *y, uint32_t N, uint32_t K) {
    for (uint64_t n = 0; n < N; ++n) {
        double acc = 0.0;
        for (uint64_t k = 0; k < K; ++k) acc += (double)a[k] * (double)w[n * K + k];
        y[n] = (float)acc * s[n];
    }
}

/* y[n] = sum_g scale[n,g] * sum_{k in g} a[k] * (nibble - 8), low nibble for even k. */
static void rt_mtl_cpu_q4(const float *a, const uint8_t *w, const float *s, float *y, uint32_t N,
                          uint32_t K, uint32_t gs) {
    uint64_t ng = K / gs, half_k = K / 2u;
    for (uint64_t n = 0; n < N; ++n) {
        double total = 0.0;
        for (uint64_t g = 0; g < ng; ++g) {
            double gacc = 0.0;
            for (uint64_t k = g * gs; k < (g + 1u) * gs; ++k) {
                uint8_t b = w[n * half_k + k / 2u];
                int q = (int)((k & 1u) ? (b >> 4) : (b & 0x0Fu)) - 8;
                gacc += (double)a[k] * (double)q;
            }
            total += gacc * (double)s[n * ng + g];
        }
        y[n] = (float)total;
    }
}

/* Row RMSNorm with optional weight (FP64 sum of squares never overflows for f32 input). */
static void rt_mtl_cpu_rmsnorm(const float *x, const float *w, float *y, uint32_t rows, uint32_t D, float eps) {
    if (D == 0) return; /* an empty row has nothing to normalize (and ss / D would divide by zero) */
    for (uint64_t r = 0; r < rows; ++r) {
        double ss = 0.0;
        for (uint64_t j = 0; j < D; ++j) ss += (double)x[r * D + j] * (double)x[r * D + j];
        /* An all-zero row with eps == 0 has den == 0: take the Metal kernel's rsqrt(0) = +Inf (so every
         * output is 0 * Inf = NaN, as on the GPU) instead of dividing by zero, which traps under UBSan. */
        double den = sqrt(ss / (double)D + (double)eps);
        double inv = den == 0.0 ? INFINITY : 1.0 / den;
        for (uint64_t j = 0; j < D; ++j) {
            float v = (float)((double)x[r * D + j] * inv);
            y[r * D + j] = w ? v * w[j] : v;
        }
    }
}

/* NeoX half-split RoPE; table row = pos_off + row % S (in place is safe). */
static void rt_mtl_cpu_rope(const float *x, const float *c, const float *sn, float *y, uint32_t rows,
                            uint32_t S, uint32_t D, uint32_t pos_off, bool bwd) {
    uint64_t half = D / 2u;
    for (uint64_t r = 0; r < rows; ++r) {
        uint64_t cs = ((uint64_t)pos_off + r % S) * half;
        for (uint64_t k = 0; k < half; ++k) {
            float x1 = x[r * D + k], x2 = x[r * D + half + k];
            float cc = c[cs + k], ss = sn[cs + k];
            y[r * D + k] = bwd ? x1 * cc + x2 * ss : x1 * cc - x2 * ss;
            y[r * D + half + k] = bwd ? x2 * cc - x1 * ss : x1 * ss + x2 * cc;
        }
    }
}

/* Row softmax; a row with a NaN or no finite maximum becomes all NaN (Metal kernel contract). */
static void rt_mtl_cpu_softmax(const float *x, float *y, uint32_t rows, uint32_t D) {
    for (uint64_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D;
        float *yr = y + r * D;
        double m = -INFINITY;
        bool nan_row = false;
        for (uint64_t j = 0; j < D; ++j) {
            if (isnan(xr[j])) nan_row = true;
            else if ((double)xr[j] > m) m = (double)xr[j];
        }
        if (nan_row || !isfinite(m)) {
            for (uint64_t j = 0; j < D; ++j) yr[j] = NAN;
            continue;
        }
        double sum = 0.0;
        for (uint64_t j = 0; j < D; ++j) sum += exp((double)xr[j] - m);
        for (uint64_t j = 0; j < D; ++j) yr[j] = (float)(exp((double)xr[j] - m) / sum);
    }
}

/* out = silu(gate) * up with the kernel's overflow-safe sigmoid. */
static void rt_mtl_cpu_swiglu(const float *g, const float *u, float *o, uint32_t n) {
    for (uint64_t i = 0; i < n; ++i) {
        float x = g[i], s;
        if (isnan(x)) s = x;
        else if (isinf(x)) s = x < 0.0f ? 0.0f : x;
        else if (x >= 0.0f) s = x / (1.0f + expf(-x));
        else s = (x * expf(x)) / (1.0f + expf(x));
        o[i] = s * u[i];
    }
}

typedef struct {
    uint32_t B, H, Hkv, Sq, Sk, Skcap, D;
    float scale;
    bool causal;
} RtMtlSdpa;

/* Score of query row q against key row k (FP64 dot, then the f32 scale). */
static double rt_mtl_score(const float *q, const float *k, uint32_t D, float scale) {
    double dot = 0.0;
    for (uint64_t d = 0; d < D; ++d) dot += (double)q[d] * (double)k[d];
    return dot * (double)scale;
}

/* Exact softmax attention for one (b, h, qi) row, matching the Metal kernel's NaN/-Inf/empty rules. */
static void rt_mtl_cpu_sdpa_row(const RtMtlSdpa *p, const float *q, const float *K, const float *V,
                                float *o, double *acc, uint64_t k_limit) {
    if (k_limit == 0) {
        for (uint64_t d = 0; d < p->D; ++d) o[d] = 0.0f;
        return;
    }
    double m = -INFINITY;
    bool bad = false;
    for (uint64_t j = 0; j < k_limit && !bad; ++j) {
        double s = rt_mtl_score(q, K + j * p->D, p->D, p->scale);
        if (isnan(s) || (isinf(s) && s > 0.0)) bad = true;
        else if (s > m) m = s;
    }
    if (bad || !isfinite(m)) {
        for (uint64_t d = 0; d < p->D; ++d) o[d] = NAN;
        return;
    }
    double l = 0.0;
    for (uint64_t d = 0; d < p->D; ++d) acc[d] = 0.0;
    for (uint64_t j = 0; j < k_limit; ++j) {
        double s = rt_mtl_score(q, K + j * p->D, p->D, p->scale);
        if (isinf(s)) continue;
        double w = exp(s - m);
        l += w;
        for (uint64_t d = 0; d < p->D; ++d) acc[d] += w * (double)V[j * p->D + d];
    }
    for (uint64_t d = 0; d < p->D; ++d) o[d] = (float)(acc[d] / l);
}

/* GQA SDPA over a [B, Hkv, Skcap, D] KV cache with a bottom-right aligned causal mask. */
static bool rt_mtl_cpu_sdpa(const RtMtlSdpa *p, const float *Q, const float *K, const float *V, float *O,
                            RtMtlErr *e) {
    double *acc = (double *)malloc((size_t)(p->D ? p->D : 1u) * sizeof(double));
    if (!acc) return rt_mtl_fail(e, "ERR_OOM", "MTL_SDPA scratch allocation failed");
    uint64_t gqa = p->H / p->Hkv;
    for (uint64_t b = 0; b < p->B; ++b) {
        for (uint64_t h = 0; h < p->H; ++h) {
            uint64_t bh = b * p->H + h, bkv = b * p->Hkv + h / gqa;
            const float *Kb = K + bkv * p->Skcap * p->D, *Vb = V + bkv * p->Skcap * p->D;
            for (uint64_t qi = 0; qi < p->Sq; ++qi) {
                uint64_t lim = p->Sk;
                if (p->causal) {
                    uint64_t vis = qi + p->Sk + 1u;
                    vis = vis <= p->Sq ? 0u : vis - p->Sq;
                    lim = vis >= p->Sk ? p->Sk : vis;
                }
                uint64_t off = (bh * p->Sq + qi) * p->D;
                rt_mtl_cpu_sdpa_row(p, Q + off, Kb, Vb, O + off, acc, lim);
            }
        }
    }
    free(acc);
    return true;
}

/* -------------------------------------------------------------------------
 * 4. MTL_* verb implementations (args exclude the verb; *out = destination handle)
 * ------------------------------------------------------------------------- */

typedef struct {
    RtMtlArg slots[4];
    RtDtype dt;
    uint32_t dims[7];
    bool flags[2];
    float scalar;
    RtMetalCopy3D copy;
    RtMtlW4ePlan plan;
    uint32_t dst;
} RtMtlCall;

/* Interpret the leaf schema in wire order to preserve the first-error contract. */
static bool rt_mtl_decode(RtState *st, uint64_t schema, char **args, int nargs, RtMtlCall *call, RtMtlErr *e) {
    int slot = 0, dim = 0, flag = 0;
    call->dst = (uint32_t)(schema >> 52);
    for (uint64_t kinds = schema & ((UINT64_C(1) << 52) - 1); kinds; kinds >>= 4, ++args) {
        if (nargs-- <= 0) return rt_mtl_fail(e, "ERR_PARSE", "invalid Metal argument count");
        int kind = (int)(kinds & 15);
        const char *tok = *args;
        switch (kind) {
        case 1: case 2: case 3: case 4: case 5: {
            if (slot >= 4) goto bad_schema;
            int dt = kind == 2 ? (int)call->dt : kind == 3 ? DT_U8 : kind == 4 ? -1 : DT_F32;
            if ((kind != 5 || strcmp(tok, "0") != 0) && !rt_mtl_arg(st, tok, dt, &call->slots[slot], e)) return false;
            ++slot;
            break;
        }
        case 6:
            if (dim >= 7) goto bad_schema;
            if (!rt_mtl_u32(tok, &call->dims[dim++], e)) return false;
            break;
        case 7:
            if (flag >= 2) goto bad_schema;
            if (!rt_mtl_flag(tok, &call->flags[flag++], e)) return false;
            break;
        case 8: if (!rt_mtl_f32(tok, &call->scalar, e)) return false; break;
        case 9: if (!rt_mtl_dt(tok, &call->dt, e)) return false; break;
        default: goto bad_schema;
        }
    }
    if (slot == 0 ? call->dst == 0 : call->dst < (uint32_t)slot && call->slots[call->dst].s) return true;
bad_schema:
    return rt_mtl_fail(e, "ERR_PARSE", "invalid Metal argument schema");
}

#ifdef ALIEN_ML_WITH_VULKAN
/* MTL_* is the existing destination-passing wire API. Reuse its shape and
 * alias checks before handing host slices to the Vulkan staging backend. */
_Static_assert((int)RT_VULKAN_ID_U32 == (int)RT_METAL_ID_U32 && (int)RT_VULKAN_ID_I32 == (int)RT_METAL_ID_I32 &&
               (int)RT_VULKAN_ID_I64 == (int)RT_METAL_ID_I64, "RtVulkanIdKind must mirror RtMetalIdKind");
_Static_assert(RT_VULKAN_OK == 0 && RT_VULKAN_ERR_INVALID_ARG == -2 && RT_VULKAN_ERR_OOM == -3 &&
               RT_VULKAN_ERR_OVERFLOW == -7, "W4E Vulkan status values");

static RtVulkanInput rt_vk_input(const RtSlot *s, size_t offset, size_t count) {
    if (!s) return (RtVulkanInput){0};
    size_t es = rt_dtype_size(s->dtype);
    return (RtVulkanInput){count ? (const char *)s->host_ptr + offset * es : NULL, count * es, true};
}

static bool rt_vk_execute(RtState *st, const RtVulkanJob *job, RtMtlErr *e) {
    RtVulkanStatus rc = rt_vulkan_run_job(st->vulkan, job);
    int64_t cls = w4e_as_mtl_status_class(rc, 1);
    if (!cls) return true;
    const char *code = cls == 3 ? "ERR_OOM" : cls == 1 ? "ERR_INVALID_ARG" : "ERR_VULKAN";
    return rt_mtl_fail(e, code, "Vulkan operation failed (%d): %s", (int)rc, rt_vulkan_last_error(st->vulkan));
}

static bool rt_vk_gemm(RtState *st, const RtSlot *a, const RtSlot *b, RtSlot *c,
                        uint32_t m, uint32_t n, uint32_t k, bool ta, bool tb, RtMtlErr *e) {
    RtVulkanJob job = { .op = RT_VK_GEMM, .in = {rt_vk_input(a, 0, (size_t)m*k), rt_vk_input(b, 0, (size_t)k*n)},
        .out = c->host_ptr, .out_bytes = (size_t)m*n*sizeof(float), .m = m, .n = n, .k = k, .ta = ta, .tb = tb };
    return rt_vk_execute(st, &job, e);
}
#endif

/* Typed dispatch above this point; below, marshal arguments to each driver ABI. */
static RtMetalStatus rt_mtl_launch(RtMetalCtx *ctx, int op, const RtMtlCall *c) {
    uint64_t h[4] = {0};
    for (int i = 0; i < 4; ++i) if (c->slots[i].s) h[i] = c->slots[i].s->metal_handle;
    const uint32_t *p = c->dims;
    bool f0 = c->flags[0], f1 = c->flags[1];
    switch (op) {
    case 0: return (c->dt == DT_F16 ? rt_metal_gemm_f16 : rt_metal_gemm_f32)(ctx, h[0], h[1], h[2], p[0], p[1], p[2], f0, f1);
    case 1: return (c->dt == DT_F16 ? rt_metal_gemv_f16 : rt_metal_gemv_f32)(ctx, h[0], h[1], h[2], p[0], p[1], f0);
    case 2: return rt_metal_q8_0_gemv(ctx, h[0], h[1], h[2], h[3], p[0], p[1]);
    case 3: return rt_metal_q4_g32_gemv(ctx, h[0], h[1], h[2], h[3], p[0], p[1], p[2]);
    case 4: return rt_metal_rmsnorm_f32(ctx, h[0], h[1], h[2], p[0], p[1], c->scalar);
    case 5: return rt_metal_rope_ex_f32(ctx, h[0], h[1], h[2], h[3], p[0], p[1], p[2], p[3], f0);
    case 6: return rt_metal_softmax_f32(ctx, h[0], h[1], p[0], p[1]);
    case 7: return rt_metal_swiglu_f32(ctx, h[0], h[1], h[2], p[0]);
    case 8: return rt_metal_sdpa_strided_f32(ctx, h[0], h[1], h[2], h[3], p[0], p[1], p[2], p[3], p[4], p[5], p[6], c->scalar, f0);
    case 9: return rt_metal_add_f32(ctx, h[0], h[1], h[2], p[0]);
    case 10: return rt_metal_embed_f32(ctx, h[0], h[1], h[2], p[0], p[1], p[2], (RtMetalIdKind)c->plan.aux0);
    case 11: return (c->plan.aux0 ? rt_metal_cast_f32_to_f16 : rt_metal_cast_f16_to_f32)(ctx, h[0], h[1], p[0]);
    case 12: return rt_metal_copy_strided_f32(ctx, h[0], h[1], &c->copy);
    default: return RT_METAL_ERR_INVALID_ARG;
    }
}

#ifdef ALIEN_ML_WITH_VULKAN
_Static_assert(RT_VK_ADD == 0 && RT_VK_SWIGLU == 1 && RT_VK_RMSNORM == 2 && RT_VK_SOFTMAX == 3 &&
               RT_VK_ROPE == 4 && RT_VK_GEMM == 5 && RT_VK_GEMV == 6 && RT_VK_Q8_GEMV == 7 &&
               RT_VK_EMBED == 8 && RT_VK_Q4_GEMV == 9 && RT_VK_SDPA == 10 && RT_VK_CAST_F32_F16 == 11 &&
               RT_VK_CAST_F16_F32 == 12 && RT_VK_COPY_STRIDED == 13, "W4E Vulkan plan IDs");

static bool rt_mtl_launch_vk(RtState *st, int op, const RtMtlCall *c, const uint64_t p[10], RtMtlErr *e) {
    struct {
        uint64_t count[3], off[3], m, n, k, g, b, h, hkv, cap;
    } v;
    int64_t vk = w4e_as_mtl_vk_plan(op, (const uint8_t *)p, 10 * sizeof(*p), MTL_IN(c->plan), MTL_OUT(v));
    if (vk < 0) return rt_mtl_fail(e, "ERR_INVALID_ARG", "invalid Vulkan dispatch plan");
    const RtSlot *dst = c->slots[c->dst].s;
    const RtMetalCopy3D *cp = &c->copy;
    RtVulkanJob j = {.op = (RtVulkanOp)vk, .out = dst->host_ptr, .out_bytes = c->plan.n_o * rt_dtype_size(dst->dtype),
        .m = v.m, .n = v.n, .k = v.k, .g = v.g, .b = v.b, .h = v.h, .h_kv = v.hkv, .kv_cap = v.cap,
        .ta = op == 0 && c->flags[0], .tb = c->flags[op == 0 ? 1 : 0], .eps = c->scalar, .scale = c->scalar,
        .copy = { cp->n0, cp->n1, cp->n2, cp->src_off, cp->src_s0, cp->src_s1, cp->dst_off, cp->dst_s0, cp->dst_s1 }};
    for (uint32_t i = 0; i < c->dst; ++i) j.in[i] = rt_vk_input(c->slots[i].s, v.off[i], v.count[i]);
    return rt_vk_execute(st, &j, e);
}
#endif

/* CPU reference backend uses the same shape checks before touching tensor bytes. */
static bool rt_mtl_launch_cpu(int op, const RtMtlCall *c, RtMtlErr *e) {
    const RtSlot *sa = c->slots[0].s, *sb = c->slots[1].s, *sc = c->slots[2].s;
    const RtSlot *dst = c->slots[c->dst].s;
    const void *a = sa->host_ptr, *b = sb ? sb->host_ptr : NULL, *s = sc ? sc->host_ptr : NULL;
    void *out = dst->host_ptr;
    const uint32_t *p = c->dims;
    bool f0 = c->flags[0];
    switch (op) {
    case 0: rt_mtl_cpu_gemm(a, b, out, c->dt == DT_F16, p[0], p[1], p[2], f0, c->flags[1]); break;
    case 1: rt_mtl_cpu_gemm(a, b, out, c->dt == DT_F16, 1, p[0], p[1], false, f0); break;
    case 2: rt_mtl_cpu_q8(a, b, s, out, p[0], p[1]); break;
    case 3: rt_mtl_cpu_q4(a, b, s, out, p[0], p[1], p[2]); break;
    case 4: rt_mtl_cpu_rmsnorm(a, b, out, p[0], p[1], c->scalar); break;
    case 5: rt_mtl_cpu_rope(a, b, s, out, p[0], p[1], p[2], p[3], f0); break;
    case 6: rt_mtl_cpu_softmax(a, out, p[0], p[1]); break;
    case 7: rt_mtl_cpu_swiglu(a, b, out, p[0]); break;
    case 8: {
        RtMtlSdpa sd = {p[0], p[1], p[2], p[3], p[4], p[5], p[6], c->scalar, f0};
        return rt_mtl_cpu_sdpa(&sd, a, b, s, out, e);
    }
    case 9:
        for (uint64_t i = 0; i < p[0]; ++i) ((float *)out)[i] = ((const float *)a)[i] + ((const float *)b)[i];
        break;
    case 10: {
        bool wide = c->plan.aux0 == RT_METAL_ID_I64;
        int64_t n = (int64_t)c->plan.n_b * (wide ? 8 : 4);
        int64_t ok = (wide ? w4e_as_mtl_cpu_embed8 : w4e_as_mtl_cpu_embed4)(a, c->plan.n_a * 4, b, n, out, c->plan.n_o * 4);
        return ok || rt_mtl_fail(e, "ERR_INVALID_ARG", "MTL_EMBED copy failed");
    }
    case 11: return w4e_as_mtl_cpu_cast(a, sa->nbytes, out, dst->nbytes, p[0], c->plan.aux0) != 0;
    case 12: { /* w4e_as_mtl_copy_extents already proved every row in bounds and disjoint. */
        const RtMetalCopy3D k = c->copy; /* A local cannot alias the rows, so strides stay in registers. */
        for (uint64_t i = 0; i < k.n0; ++i)
            for (uint64_t j = 0; j < k.n1; ++j)
                memcpy((float *)out + k.dst_off + i * k.dst_s0 + j * k.dst_s1,
                       (const float *)a + k.src_off + i * k.src_s0 + j * k.src_s1, k.n2 * sizeof(float));
        break;
    }
    default: return false;
    }
    return true;
}

static bool rt_mtl_dispatch(RtState *st, int op, char **args, int nargs, uint64_t *out, RtMtlErr *e) {
    RtMtlCall c; /* Two short clears: one whole-struct initializer becomes a slow `rep stos`. */
    memset(&c, 0, offsetof(RtMtlCall, copy));
    memset(&c.copy, 0, sizeof(c) - offsetof(RtMtlCall, copy));
    c.dt = DT_F32;
    int64_t schema = w4e_as_mtl_wire_schema(op);
    if (schema < 0) return rt_mtl_fail(e, "ERR_UNKNOWN_VERB", "unknown Metal verb");
    if (!rt_mtl_decode(st, (uint64_t)schema, args, nargs, &c, e)) return false;
    if (op == 13) {
        *out = 0;
        if (!st->is_metal) return true;
        RtMetalStatus ms = rt_metal_set_simdgroup(st->metal, c.flags[0]);
        if (ms != RT_METAL_OK && !(ms == RT_METAL_ERR_UNAVAILABLE && c.flags[0]))
            return rt_mtl_status(st, ms, rt_mtl_names[op], e);
        *out = rt_metal_simdgroup_active(st->metal) ? 1u : 0u;
        return true;
    }
    if (!c.slots[c.dst].s) return rt_mtl_fail(e, "ERR_PARSE", "missing Metal destination");
    uint64_t p[10] = {0};
    for (int i = 0; i < 7; ++i) p[i] = c.dims[i];
    int rc;
    if (op == 12) {
        RtSlot *src = c.slots[0].s, *dst = c.slots[1].s;
        if (src == dst) return rt_mtl_fail(e, "ERR_INVALID_ARG", "destination must not alias an input");
        uint64_t v[6];
        for (int i = 0; i < 6; ++i)
            if (!rt_parse_u64(args[5 + i], &v[i])) return rt_mtl_fail(e, "ERR_PARSE", "MTL_COPY bad offset/stride");
        c.copy = (RtMetalCopy3D){p[0], p[1], p[2], v[0], v[1], v[2], v[3], v[4], v[5]};
        uint64_t sizes[2];
        rc = (int)w4e_as_mtl_copy_extents(MTL_IN(c.copy), src->numel, dst->numel, MTL_OUT(sizes));
        if (rc < 0) return rt_mtl_fail(e, "ERR_INVALID_ARG", "MTL_COPY out of bounds or overlapping (%d)", rc);
        if (rc == 0) { c.plan.n_a = sizes[0]; c.plan.n_o = sizes[1]; }
    } else {
        rc = rt_mtl_plan(op, c.dt, c.slots, p, &c.plan);
        if (rc < 0) return rt_mtl_fail(e, "ERR_INVALID_ARG", "%s rejected (invalid extent, aliasing, shape, or dtype)", rt_mtl_names[op]);
    }
    if (op == 10) {
        const RtSlot *ids = c.slots[1].s;
        int64_t kind = (int64_t)c.plan.aux0;
        if (!w4e_as_mtl_embed_ids_ok(ids->host_ptr, ids->nbytes, p[0], p[2], kind))
            return rt_mtl_fail(e, "ERR_INVALID_ARG", "MTL_EMBED token id out of range [0, %u)", c.dims[2]);
    }
    *out = c.slots[c.dst].h;
    if (rc > 0 || (op == 10 && !p[1])) return true;
    if (st->is_metal) return rt_mtl_status(st, rt_mtl_launch(st->metal, op, &c), rt_mtl_names[op], e);
    if (op == 11 && !p[0]) return true;
#ifdef ALIEN_ML_WITH_VULKAN
    if (st->vulkan && ((op != 0 && op != 1) || c.dt == DT_F32)) return rt_mtl_launch_vk(st, op, &c, p, e);
#endif
    return rt_mtl_launch_cpu(op, &c, e);
}

/* Runs one MTL_* verb (name without the prefix); false with e filled on any error. */
static bool rt_mtl_exec_verb(RtState *st, const char *name, char **args, int nargs, uint64_t *out, RtMtlErr *e) {
    if (st->is_cuda) return rt_mtl_fail(e, "ERR_NO_METAL", "MTL_* verbs need a --device metal or cpu session");
    int64_t vid = w4e_as_mtl_verb_id((const uint8_t *)name, (int64_t)strlen(name));
    if (vid < 0) return rt_mtl_fail(e, "ERR_UNKNOWN_VERB", "unknown Metal verb MTL_%.48s", name);
    int want_n = (int)(vid >> 8);
    int op = (int)(vid & 255);
    if (nargs != want_n) {
        return rt_mtl_fail(e, "ERR_PARSE", "MTL_%s expects %d args, got %d", name, want_n, nargs);
    }
    return rt_mtl_dispatch(st, op, args, nargs, out, e);
}
#endif

/* -------------------------------------------------------------------------
 * 5. Verb routing (handle_line and exec_compute_op hooks)
 * ------------------------------------------------------------------------- */

#ifdef ALIEN_ML_WITH_VULKAN
/* Append Vulkan accounting without changing the legacy INFO or MTL_INFO keys. */
static void rt_vk_append_info(RtState *st, char *payload, size_t cap) {
    if (!st->vulkan) return;
    RtVulkanInfo info;
    (void)rt_vulkan_info(st->vulkan, &info);
    size_t n = strlen(payload);
    snprintf(payload + n, cap - n,
             " vulkan_active_handles=%" PRIu64 " vulkan_live_bytes=%" PRIu64 " vulkan_dispatches=%" PRIu64
             " vulkan_available=%d vulkan_device_type=%u", info.active_handles, info.live_bytes, info.dispatches,
             info.available, info.device_type);
}
#endif

/* Formats the Metal INFO / MTL_INFO payload. */
static void rt_mtl_send_info(RtState *st, int fd, uint64_t req_id) {
    char payload[PATH_MAX * 2 + 1024];
    RtMetalInfo mi;
    memset(&mi, 0, sizeof(mi));
    if (st->is_metal) (void)rt_metal_info(st->metal, &mi);
    snprintf(payload, sizeof(payload),
             "backend=%s device_id=0 device_name=%s sm_arch=none cublas=0 cublas_gemm_ex=0 cpu_fused=%d "
             "metal=%d unified_memory=%d max_buffer_bytes=%" PRIu64 " simdgroup_matrix=%d simdgroup_enabled=%d "
             "metal_kernels=%d metal_active_handles=%" PRIu64 " metal_live_bytes=%" PRIu64 " "
             "metal_pool_bytes=%" PRIu64 " metal_dispatches=%" PRIu64 " active_handles=%d active_bytes=%zu "
             "peak_bytes=%zu epoch_depth=%d session_dir=%s cache_dir=%s",
             rt_mtl_backend_name(st),
#ifdef ALIEN_ML_WITH_VULKAN
             st->vulkan ? st->device_name :
#endif
             (st->is_metal ? st->device_name : "cpu"), st->is_cuda ? 0 : 1,
             st->is_metal ? 1 : 0, mi.unified_memory ? 1 : 0, mi.max_buffer_bytes, mi.simdgroup_matrix ? 1 : 0,
             mi.simdgroup_enabled ? 1 : 0, rt_metal_kernel_count(), mi.active_handles, mi.live_bytes,
             mi.pool_cached_bytes, mi.dispatches, st->active_handles, st->active_bytes, st->peak_bytes,
             st->epoch_depth, st->session_dir, st->cache_dir);
#ifdef ALIEN_ML_WITH_VULKAN
    rt_vk_append_info(st, payload, sizeof(payload));
#endif
    send_ok(fd, req_id, payload);
}

/* handle_line hook: serves MTL_* verbs and the Metal INFO payload; false lets the daemon continue. */
RT_NOINLINE static bool rt_mtl_handle_line(RtState *st, int fd, uint64_t req_id, const char *verb, char **toks, int ntoks) {
    if (st->is_metal && strcmp(verb, "INFO") == 0) {
        rt_mtl_send_info(st, fd, req_id);
        return true;
    }
    if (strncmp(verb, "MTL_", 4) != 0) return false;
    if (strcmp(verb, "MTL_INFO") == 0 && ntoks == 3) {
        rt_mtl_send_info(st, fd, req_id);
        return true;
    }
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)toks;
    (void)ntoks;
    send_err(fd, req_id, 0, "ERR_UNSUPPORTED", "MTL_* verbs require ALIEN_ML_HAVE_W4E_LEAVES");
    return true;
#else
    char code[32] = "ERR_INVALID_ARG";
    char msg[256] = "";
    RtMtlErr e = { code, msg, sizeof(msg) };
    uint64_t out = 0;
    if (!rt_mtl_exec_verb(st, verb + 4, toks + 3, ntoks - 3, &out, &e)) {
        send_err(fd, req_id, 0, code, msg);
        return true;
    }
    send_ok_u64(fd, req_id, out);
    return true;
#endif
}

/* exec_compute_op hook: generic GEMM / CAST over f32|f16 Metal slots run on the GPU.
 * Returns 1 on success, -1 on a Metal failure, 0 to fall through to the host path. */
static int rt_mtl_exec_compute(RtState *st, char **toks, int ntoks, bool in_batch, const uint64_t *reg_h,
                               int cur_op, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_metal) return 0;
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)toks;
    (void)ntoks;
    (void)in_batch;
    (void)reg_h;
    (void)cur_op;
    (void)out_h;
    strcpy(errcode, "ERR_UNSUPPORTED");
    snprintf(errbuf, errsz, "Metal compute requires ALIEN_ML_HAVE_W4E_LEAVES");
    return -1;
#else
    bool gemm = strcmp(toks[0], "GEMM") == 0 && ntoks == 8;
    bool cast = strcmp(toks[0], "CAST") == 0 && ntoks == 3;
    if (!gemm && !cast) return 0;
    uint64_t ha = 0;
    uint64_t hb = 0;
    if (!resolve_ref(st, toks[gemm ? 1 : 2], in_batch, reg_h, cur_op, &ha, errcode, errbuf, errsz)) return -1;
    if (gemm && !resolve_ref(st, toks[2], in_batch, reg_h, cur_op, &hb, errcode, errbuf, errsz)) return -1;
    RtSlot *sa = rt_lookup_handle(st, ha);
    RtSlot *sb = gemm ? rt_lookup_handle(st, hb) : NULL;
    if (!sa || !sa->is_metal || (sa->dtype != DT_F32 && sa->dtype != DT_F16)) return 0;
    int64_t M = 0;
    int64_t N = 0;
    int64_t K = 0;
    int64_t ta = 0;
    int64_t tb = 0;
    int64_t mn = 0;
    RtDtype dt = sa->dtype;
    if (gemm) {
        if (!sb || !sb->is_metal || sb->dtype != sa->dtype || !rt_parse_i64(toks[3], &M) ||
            !rt_parse_i64(toks[4], &N) || !rt_parse_i64(toks[5], &K) || !rt_parse_i64(toks[6], &ta) ||
            !rt_parse_i64(toks[7], &tb)) {
            return 0;
        }
        RtMtlArg args[4] = {{sa, ha}, {sb, hb}};
        RtMtlW4ePlan po;
        uint64_t p[10] = {(uint64_t)M, (uint64_t)N, (uint64_t)K};
        if (rt_mtl_plan(14, dt, args, p, &po) < 0) return 0;
        mn = (int64_t)po.n_o;
    } else {
        if (!rt_parse_dtype(toks[1], &dt) || !((dt == DT_F16) ^ (sa->dtype == DT_F16)) ||
            (dt != DT_F32 && dt != DT_F16) || sa->numel > RT_METAL_MAX_DIM) {
            return 0;
        }
        mn = sa->numel;
    }
    int slot = rt_alloc_slot(st, dt, mn, out_h, errbuf, errsz);
    if (slot < 0) {
        strcpy(errcode, "ERR_OOM");
        return -1;
    }
    RtSlot *so = &st->slots[slot];
    RtMetalStatus ms;
    if (gemm && dt == DT_F16) {
        ms = rt_metal_gemm_f16(st->metal, sa->metal_handle, sb->metal_handle, so->metal_handle, (uint32_t)M,
                               (uint32_t)N, (uint32_t)K, ta != 0, tb != 0);
    } else if (gemm) {
        ms = rt_metal_gemm_f32(st->metal, sa->metal_handle, sb->metal_handle, so->metal_handle, (uint32_t)M,
                               (uint32_t)N, (uint32_t)K, ta != 0, tb != 0);
    } else if (dt == DT_F16) {
        ms = rt_metal_cast_f32_to_f16(st->metal, sa->metal_handle, so->metal_handle, (uint32_t)mn);
    } else {
        ms = rt_metal_cast_f16_to_f32(st->metal, sa->metal_handle, so->metal_handle, (uint32_t)mn);
    }
    if (ms != RT_METAL_OK) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        strcpy(errcode, "ERR_METAL");
        snprintf(errbuf, errsz, "%s on Metal failed (%d): %s", toks[0], (int)ms, rt_metal_last_error(st->metal));
        return -1;
    }
    return 1;
#endif
}

#undef MTL_IN
#undef MTL_OUT

#endif /* ALIEN_ML_RT_METAL_DISPATCH_H */
