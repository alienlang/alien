#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include "rt_device_abi.h"
#include "rt_ptx_entry.h"

#define CUDA_ERROR_INVALID_VALUE 1
#define CUDA_ERROR_OUT_OF_MEMORY 2
#define CUDA_ERROR_ILLEGAL_STATE 401
#define CUDA_ERROR_NOT_FOUND 500
#define CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED 900
#define CUDA_ERROR_STREAM_CAPTURE_INVALIDATED 901
#define CUDA_ERROR_STREAM_CAPTURE_IMPLICIT 906
#define MOCK_STREAM_NON_BLOCKING 1u
#define MOCK_CAPTURE_MAX_PARAMS 32

struct CUctx_st {
    int dev;
    int refcount;
};

struct CUfunc_st {
    char name[128];
    struct CUfunc_st *next;
};

struct CUmod_st {
    size_t image_len;
    char *image;
    struct CUfunc_st *funcs;
};

/* Shares the daemon's .entry lexer so whitespace, comments and quoted strings
 * have the same meaning when a test resolves a kernel through the mock. */
static int mock_ptx_has_entry(const char *image, const char *name) {
    return rt_ptx_find_entry(image, name) != NULL;
}

/* Mock CUDA Graphs. Work queued on a capturing stream is recorded instead of
 * executed and replayed by cuGraphLaunch: kernel launches (the nine built-in
 * plan kernels are emulated on the CPU, others are no-ops), memsets, device
 * copies and host-to-device copies (which re-read their source on every
 * replay). Calls the CUDA driver forbids during capture (synchronizing the
 * capturing stream, legacy-stream work while a blocking stream captures,
 * device-to-host copies, cuMemFree, and cuMemAlloc or module loads outside
 * relaxed mode) fail and invalidate the capture, as on real hardware. */
typedef enum {
    MOCK_NODE_LAUNCH = 1,
    MOCK_NODE_MEMCPY_D2D = 2,
    MOCK_NODE_MEMSET = 3,
    MOCK_NODE_MEMCPY_H2D = 4
} MockNodeKind;

typedef struct {
    int kind;
    /* MOCK_NODE_LAUNCH */
    struct CUfunc_st *func;
    unsigned int gx, gy, gz, bx, by, bz;
    int nparam;
    uint64_t params[MOCK_CAPTURE_MAX_PARAMS];
    /* MOCK_NODE_MEMCPY_D2D and MOCK_NODE_MEMCPY_H2D (host_src) */
    CUdeviceptr dst, src;
    const void *host_src;
    size_t nbytes;
    /* MOCK_NODE_MEMSET: memset_n elements of memset_elem (1, 2 or 4) bytes */
    unsigned int memset_val;
    unsigned int memset_elem;
    size_t memset_n;
} MockGraphNode;

struct CUgraph_st {
    MockGraphNode *nodes;
    size_t len;
    size_t cap;
};

struct CUgraphExec_st {
    MockGraphNode *nodes; /* owned heap copy */
    size_t len;
};

struct CUstream_st {
    unsigned int flags;
};

struct CUevent_st {
    unsigned int flags;
    int recorded;
    struct timespec ts;
};

static struct CUctx_st g_primary_ctx = {0, 0};
static CUstream g_stream;

static struct CUgraph_st *g_capture;
static int g_capture_mode;
static int g_capture_invalid;
/* The calling thread's capture interaction mode (cuThreadExchangeStreamCaptureMode). The mock
 * serves one thread, so a single global stands in for the thread-local value. */
static int g_thread_capture_mode = CU_STREAM_CAPTURE_MODE_GLOBAL;

/* -------------------------------------------------------------------------
 * CPU dispatch for the 9 built-in alien_plan_*_f32/i64 PTX kernels. Called
 * both by eager cuLaunchKernel and during cuGraphLaunch replay.
 *
 * All kernels are deterministic, atomics-free (bwd uses sequential adds in
 * the mock since there is only one thread), and match the CPU rt_op_*
 * reference bit-for-bit for the dtypes they support.
 * ------------------------------------------------------------------------- */

static int32_t mock_read_s32(uint64_t raw) { return (int32_t)(raw & 0xffffffffu); }
static float   mock_read_f32(uint64_t raw) { uint32_t u = (uint32_t)(raw & 0xffffffffu); float f; memcpy(&f, &u, 4); return f; }
static int64_t mock_read_s64(uint64_t raw) { return (int64_t)raw; }

static int64_t mock_read_idx(const void *base, int is_i64, int64_t i) {
    if (!base) return 0;
    if (is_i64) return ((const int64_t *)base)[i];
    return (int64_t)((const int32_t *)base)[i];
}

static void mock_exec_embedding_bag_f32(const MockGraphNode *n) {
    const float *tbl = (const float *)(uintptr_t)n->params[0];
    const void *vals = (const void *)(uintptr_t)n->params[1];
    const void *offs = (const void *)(uintptr_t)n->params[2];
    const float *wts = (const float *)(uintptr_t)n->params[3];
    float *out = (float *)(uintptr_t)n->params[4];
    int64_t V = mock_read_s64(n->params[5]);
    int64_t D = mock_read_s64(n->params[6]);
    int64_t L = mock_read_s64(n->params[7]);
    int32_t B = mock_read_s32(n->params[8]);
    int32_t mode = mock_read_s32(n->params[9]);
    int32_t has_w = mock_read_s32(n->params[10]);
    int32_t idx_i64 = mock_read_s32(n->params[11]);
    int32_t off_i64 = mock_read_s32(n->params[12]);
    if (!tbl || !vals || !offs || !out || D <= 0 || B < 0) return;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = mock_read_idx(offs, off_i64, b);
        int64_t s1 = mock_read_idx(offs, off_i64, b + 1);
        float *dst = out + b * D;
        for (int64_t d = 0; d < D; ++d) dst[d] = 0.0f;
        if (s0 < 0 || s1 > L || s1 < s0) continue;
        for (int64_t k = s0; k < s1; ++k) {
            int64_t r = mock_read_idx(vals, idx_i64, k);
            if (r < 0 || r >= V) continue;
            float w = has_w && wts ? wts[k] : 1.0f;
            for (int64_t d = 0; d < D; ++d) dst[d] += tbl[r * D + d] * w;
        }
        if (mode != 0 && (s1 - s0) > 1) {
            float inv = 1.0f / (float)(s1 - s0);
            for (int64_t d = 0; d < D; ++d) dst[d] *= inv;
        }
    }
}

static void mock_exec_embedding_bag_bwd_f32(const MockGraphNode *n) {
    const float *dout = (const float *)(uintptr_t)n->params[0];
    const void *vals = (const void *)(uintptr_t)n->params[1];
    const void *offs = (const void *)(uintptr_t)n->params[2];
    const float *wts = (const float *)(uintptr_t)n->params[3];
    float *dtbl = (float *)(uintptr_t)n->params[4];
    int64_t V = mock_read_s64(n->params[5]);
    int64_t D = mock_read_s64(n->params[6]);
    int64_t L = mock_read_s64(n->params[7]);
    int32_t B = mock_read_s32(n->params[8]);
    int32_t mode = mock_read_s32(n->params[9]);
    int32_t has_w = mock_read_s32(n->params[10]);
    int32_t idx_i64 = mock_read_s32(n->params[11]);
    int32_t off_i64 = mock_read_s32(n->params[12]);
    if (!dout || !vals || !offs || !dtbl || D <= 0 || B < 0 || V < 0) return;
    for (int64_t v = 0; v < V * D; ++v) dtbl[v] = 0.0f;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = mock_read_idx(offs, off_i64, b);
        int64_t s1 = mock_read_idx(offs, off_i64, b + 1);
        if (s0 < 0 || s1 > L || s1 < s0) continue;
        const float *gsrc = dout + b * D;
        float mean_scale = (mode != 0 && (s1 - s0) > 1) ? (1.0f / (float)(s1 - s0)) : 1.0f;
        for (int64_t k = s0; k < s1; ++k) {
            int64_t r = mock_read_idx(vals, idx_i64, k);
            if (r < 0 || r >= V) continue;
            float sc = has_w && wts ? wts[k] : mean_scale;
            for (int64_t d = 0; d < D; ++d) dtbl[r * D + d] += gsrc[d] * sc;
        }
    }
}

static void mock_exec_rwad_state_f32(const MockGraphNode *n) {
    const float *acc = (const float *)(uintptr_t)n->params[0];
    const float *grad = (const float *)(uintptr_t)n->params[1];
    float *na = (float *)(uintptr_t)n->params[2];
    int64_t V = mock_read_s64(n->params[3]);
    int64_t D = mock_read_s64(n->params[4]);
    const float *w = (const float *)(uintptr_t)n->params[5];
    float wd = mock_read_f32(n->params[6]);
    if (!acc || !grad || !na || D <= 0 || V < 0 || (wd != 0.0f && !w)) return;
    /* Mirrors PTX kernel 3 (and the f32 CPU path): wd == 0 sums g*g as 16 lane partials over the
     * first floor(D/16)*16 columns, the fixed _mm512_reduce_add_ps tree, then a sequential tail;
     * wd != 0 sums (g + wd*w)^2 sequentially; acc == 0 copies acc[v]; else acc[v] + s / (float)D. */
    float df = (float)D;
    for (int64_t v = 0; v < V; ++v) {
        const float *gr = grad + v * D;
        float s = 0.0f;
        int64_t d = 0;
        if (wd == 0.0f) {
            float lane[16] = {0};
            for (; d + 16 <= D; d += 16)
                for (int j = 0; j < 16; ++j) { float sq = gr[d + j] * gr[d + j]; lane[j] = lane[j] + sq; }
            for (int j = 0; j < 8; ++j) lane[j] = lane[j + 8] + lane[j];
            for (int j = 0; j < 4; ++j) lane[j] = lane[j + 4] + lane[j];
            float t0 = lane[0] + lane[2], t1 = lane[1] + lane[3];
            s = t0 + t1;
            for (; d < D; ++d) { float sq = gr[d] * gr[d]; s = s + sq; }
        } else {
            const float *wr = w + v * D;
            for (; d < D; ++d) {
                float wv = wd * wr[d];
                float ge = gr[d] + wv;
                float sq = ge * ge;
                s = s + sq;
            }
        }
        if (s == 0.0f) { na[v] = acc[v]; continue; }
        float q = s / df;
        na[v] = acc[v] + q;
    }
}

static void mock_exec_rwad_param_f32(const MockGraphNode *n) {
    const float *w = (const float *)(uintptr_t)n->params[0];
    const float *g = (const float *)(uintptr_t)n->params[1];
    const float *na = (const float *)(uintptr_t)n->params[2];
    float *out = (float *)(uintptr_t)n->params[3];
    int64_t V = mock_read_s64(n->params[4]);
    int64_t D = mock_read_s64(n->params[5]);
    float lr = mock_read_f32(n->params[6]);
    float eps = mock_read_f32(n->params[7]);
    float wd = mock_read_f32(n->params[8]);
    if (!w || !g || !na || !out || D <= 0 || V < 0) return;
    /* Mirrors PTX kernel 4 and CPU rt_op_rowwise_adagrad_param bit for bit: g_eff = g when
     * wd == 0 (never 0 * w), w - g_eff * (lr / denom) when that scale is usable, otherwise
     * w - lr * (g_eff / denom), and a verbatim copy of all-zero-grad rows in the wd == 0 case. */
    bool scalars_ok = isfinite(lr) && isfinite(eps) && eps > 0.0f;
    for (int64_t v = 0; v < V; ++v) {
        float sv = na[v];
        float denom = sqrtf(sv) + eps;
        float scale = lr / denom;
        bool fast_scale = isfinite(scale) && (lr == 0.0f || scale != 0.0f);
        bool copy_ok = wd == 0.0f && scalars_ok && sv >= 0.0f && isfinite(sv);
        bool nonzero = false;
        for (int64_t d = 0; d < D && copy_ok; ++d) if (g[v * D + d] != 0.0f) { nonzero = true; break; }
        for (int64_t d = 0; d < D; ++d) {
            int64_t k = v * D + d;
            if (copy_ok && !nonzero) { out[k] = w[k]; continue; }
            float ge = g[k];
            if (wd != 0.0f) { float t = wd * w[k]; ge = g[k] + t; }
            float term;
            if (fast_scale) term = ge * scale;
            else { float q = ge / denom; term = lr * q; }
            out[k] = w[k] - term;
        }
    }
}

static void mock_exec_j2p_f32(const MockGraphNode *n) {
    const float *vals = (const float *)(uintptr_t)n->params[0];
    const void *offs = (const void *)(uintptr_t)n->params[1];
    float *out = (float *)(uintptr_t)n->params[2];
    int64_t D = mock_read_s64(n->params[3]);
    int64_t L = mock_read_s64(n->params[4]);
    int32_t B = mock_read_s32(n->params[5]);
    int32_t max_len = mock_read_s32(n->params[6]);
    int32_t off_i64 = mock_read_s32(n->params[7]);
    float pad = mock_read_f32(n->params[8]);
    if (!vals || !offs || !out || D <= 0 || max_len < 0 || B < 0) return;
    int64_t total = (int64_t)B * max_len * D;
    for (int64_t i = 0; i < total; ++i) out[i] = pad;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = mock_read_idx(offs, off_i64, b);
        int64_t s1 = mock_read_idx(offs, off_i64, b + 1);
        if (s0 < 0 || s1 > L || s1 < s0) continue;
        int64_t cnt = s1 - s0;
        if (cnt > max_len) cnt = max_len;
        for (int64_t j = 0; j < cnt; ++j) {
            for (int64_t d = 0; d < D; ++d)
                out[b * max_len * D + j * D + d] = vals[(s0 + j) * D + d];
        }
    }
}

static void mock_exec_p2j_f32(const MockGraphNode *n) {
    const float *padded = (const float *)(uintptr_t)n->params[0];
    const void *offs = (const void *)(uintptr_t)n->params[1];
    const int32_t *batch_id = (const int32_t *)(uintptr_t)n->params[2];
    float *out = (float *)(uintptr_t)n->params[3];
    int64_t D = mock_read_s64(n->params[4]);
    int64_t L = mock_read_s64(n->params[5]);
    int32_t B = mock_read_s32(n->params[6]);
    int32_t max_len = mock_read_s32(n->params[7]);
    int32_t off_i64 = mock_read_s32(n->params[8]);
    if (!padded || !offs || !out || !batch_id || D <= 0 || L < 0) return;
    for (int64_t l = 0; l < L; ++l) {
        int64_t b = batch_id[l];
        for (int64_t d = 0; d < D; ++d) out[l * D + d] = 0.0f;
        /* Sentinel (-1) or out-of-range b: row stays zero (matches PTX bounds check). */
        if (b < 0 || b >= B) continue;
        int64_t s0 = mock_read_idx(offs, off_i64, b);
        int64_t j = l - s0;
        if (j < 0 || j >= max_len) continue;
        for (int64_t d = 0; d < D; ++d)
            out[l * D + d] = padded[b * max_len * D + j * D + d];
    }
}

static void mock_exec_bucketize_f32_i64(const MockGraphNode *n) {
    const float *x = (const float *)(uintptr_t)n->params[0];
    const float *bnd = (const float *)(uintptr_t)n->params[1];
    int64_t *out = (int64_t *)(uintptr_t)n->params[2];
    int64_t N = mock_read_s64(n->params[3]);
    int64_t M = mock_read_s64(n->params[4]);
    int32_t right = mock_read_s32(n->params[5]);
    if (!x || !bnd || !out) return;
    for (int64_t i = 0; i < N; ++i) {
        float v = x[i];
        /* NaN bucketizes to M (matches CPU rt_op_bucketize and torch.bucketize). */
        if (isnan(v)) { out[i] = M; continue; }
        int64_t lo = 0, hi = M;
        while (lo < hi) {
            int64_t mid = lo + (hi - lo) / 2;
            /* torch/CPU negated compares: a NaN boundary moves lo right (matches PTX kernel 7). */
            int cmp = right ? !(bnd[mid] > v) : !(bnd[mid] >= v);
            if (cmp) lo = mid + 1; else hi = mid;
        }
        out[i] = lo;
    }
}

static void mock_exec_argsort_i64(const MockGraphNode *n) {
    const int64_t *x = (const int64_t *)(uintptr_t)n->params[0];
    int64_t *out = (int64_t *)(uintptr_t)n->params[1];
    int64_t N = mock_read_s64(n->params[2]);
    int32_t desc = mock_read_s32(n->params[3]);
    int64_t outer = mock_read_s64(n->params[4]);
    if (!x || !out || N < 0 || outer < 0) return;
    for (int64_t o = 0; o < outer; ++o) {
        const int64_t *row_x = x + (size_t)o * N;
        int64_t *row_o = out + (size_t)o * N;
        for (int64_t i = 0; i < N; ++i) row_o[i] = i;
        for (int64_t i = 1; i < N; ++i) {
            int64_t idx = row_o[i];
            int64_t key = row_x[idx];
            int64_t j = i;
            while (j > 0) {
                int64_t idx_prev = row_o[j - 1];
                int64_t key_prev = row_x[idx_prev];
                int cmp = desc ? (key_prev < key) : (key_prev > key);
                if (!cmp) break;
                row_o[j] = row_o[j - 1];
                j--;
            }
            row_o[j] = idx;
        }
    }
}

static void mock_exec_unique_consecutive_i64(const MockGraphNode *n) {
    const int64_t *in = (const int64_t *)(uintptr_t)n->params[0];
    int64_t *out = (int64_t *)(uintptr_t)n->params[1];
    int64_t *inv = (int64_t *)(uintptr_t)n->params[2];
    int64_t *cnt = (int64_t *)(uintptr_t)n->params[3];
    int64_t *n_unique = (int64_t *)(uintptr_t)n->params[4];
    int64_t N = mock_read_s64(n->params[5]);
    if (!in || !out || !inv || !cnt || !n_unique) return;
    if (N <= 0) { *n_unique = 0; return; }
    int64_t w = 0, c = 1;
    int64_t cur = in[0];
    inv[0] = 0;
    for (int64_t i = 1; i < N; ++i) {
        if (in[i] == cur) { c++; }
        else { out[w] = cur; cnt[w] = c; w++; cur = in[i]; c = 1; }
        inv[i] = w;
    }
    out[w] = cur; cnt[w] = c;
    *n_unique = w + 1;
}

static void mock_dispatch_kernel(struct CUfunc_st *func, const MockGraphNode *n) {
    if (!func) return;
    const char *name = func->name;
    if (strcmp(name, "alien_plan_embedding_bag_f32") == 0) mock_exec_embedding_bag_f32(n);
    else if (strcmp(name, "alien_plan_embedding_bag_bwd_f32") == 0) mock_exec_embedding_bag_bwd_f32(n);
    else if (strcmp(name, "alien_plan_rowwise_adagrad_state_f32") == 0) mock_exec_rwad_state_f32(n);
    else if (strcmp(name, "alien_plan_rowwise_adagrad_param_f32") == 0) mock_exec_rwad_param_f32(n);
    else if (strcmp(name, "alien_plan_jagged_to_padded_f32") == 0) mock_exec_j2p_f32(n);
    else if (strcmp(name, "alien_plan_padded_to_jagged_f32") == 0) mock_exec_p2j_f32(n);
    else if (strcmp(name, "alien_plan_bucketize_f32_i64") == 0) mock_exec_bucketize_f32_i64(n);
    else if (strcmp(name, "alien_plan_argsort_i64_rank") == 0) mock_exec_argsort_i64(n);
    else if (strcmp(name, "alien_plan_unique_consecutive_i64") == 0) mock_exec_unique_consecutive_i64(n);
    /* Unknown kernels are silently ignored by the mock (other kernels under test
     * use their own mock paths; the plan auto-capture path only launches the 9 above). */
}

/* Per-kernel parameter sizes (4 or 8 bytes) used when recording/replaying launches. */
static int mock_kernel_schema(const char *name, int *out_sizes, int max_sizes) {
    static const int K1[13] = {8,8,8,8,8, 8,8,8, 4,4,4,4,4};
    static const int K3[7]  = {8,8,8, 8,8, 8,4};
    static const int K4[9]  = {8,8,8,8, 8,8, 4,4,4};
    static const int K5[9]  = {8,8,8, 8,8, 4,4,4, 4};
    static const int K6[9]  = {8,8,8,8, 8,8, 4,4,4};
    static const int K7[6]  = {8,8,8, 8,8, 4};
    static const int K8[5]  = {8,8, 8, 4, 8};
    static const int K9[6]  = {8,8,8,8,8, 8};
    const int *src = NULL; int n = 0;
    if (strcmp(name, "alien_plan_embedding_bag_f32") == 0 ||
        strcmp(name, "alien_plan_embedding_bag_bwd_f32") == 0) { src = K1; n = 13; }
    else if (strcmp(name, "alien_plan_rowwise_adagrad_state_f32") == 0) { src = K3; n = 7; }
    else if (strcmp(name, "alien_plan_rowwise_adagrad_param_f32") == 0) { src = K4; n = 9; }
    else if (strcmp(name, "alien_plan_jagged_to_padded_f32") == 0) { src = K5; n = 9; }
    else if (strcmp(name, "alien_plan_padded_to_jagged_f32") == 0) { src = K6; n = 9; }
    else if (strcmp(name, "alien_plan_bucketize_f32_i64") == 0) { src = K7; n = 6; }
    else if (strcmp(name, "alien_plan_argsort_i64_rank") == 0) { src = K8; n = 5; }
    else if (strcmp(name, "alien_plan_unique_consecutive_i64") == 0) { src = K9; n = 6; }
    else return 0;
    if (n > max_sizes) n = max_sizes;
    for (int i = 0; i < n; ++i) out_sizes[i] = src[i];
    return n;
}

static void mock_snapshot_params(MockGraphNode *node, const char *name,
                                 void **kernelParams) {
    int sizes[MOCK_CAPTURE_MAX_PARAMS];
    int n = mock_kernel_schema(name, sizes, MOCK_CAPTURE_MAX_PARAMS);
    node->nparam = n;
    for (int i = 0; i < n; ++i) {
        node->params[i] = 0;
        if (kernelParams && kernelParams[i]) {
            memcpy(&node->params[i], kernelParams[i], (size_t)sizes[i]);
        }
    }
}

static int mock_capturing(CUstream s) {
    return g_capture != NULL && s != NULL && s == g_stream;
}

/* Fails a call that conflicts with the active capture and invalidates it. */
static CUresult mock_capture_violation(CUresult code) {
    if (g_capture) g_capture_invalid = 1;
    return code;
}

/* Legacy-stream work is invalid while a blocking (non-NON_BLOCKING) stream captures. */
static int mock_legacy_conflict(void) {
    return g_capture != NULL && g_stream != NULL && (g_stream->flags & MOCK_STREAM_NON_BLOCKING) == 0;
}

/* A potentially unsafe call is allowed mid-capture only when the capture or the calling
 * thread's interaction mode is relaxed. */
static int mock_unsafe_call_conflict(void) {
    return g_capture != NULL && g_capture_mode != CU_STREAM_CAPTURE_MODE_RELAXED &&
           g_thread_capture_mode != CU_STREAM_CAPTURE_MODE_RELAXED;
}

static int mock_fault(const char *name);

/* Records n into the active capture. ALIEN_ML_MOCK_CUDA_FAIL_CAPTURE_NODE=1 makes every recording
 * fail and invalidate the capture (a node the driver cannot record), so a captured op fails
 * after it has allocated its output. */
static CUresult mock_record(const MockGraphNode *n) {
    if (g_capture_invalid) return CUDA_ERROR_STREAM_CAPTURE_INVALIDATED;
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_CAPTURE_NODE")) {
        return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    }
    if (g_capture->len == g_capture->cap) {
        size_t ncap = g_capture->cap ? g_capture->cap * 2 : 16;
        MockGraphNode *nn = (MockGraphNode *)realloc(g_capture->nodes, ncap * sizeof(*nn));
        if (!nn) return mock_capture_violation(CUDA_ERROR_OUT_OF_MEMORY);
        g_capture->nodes = nn;
        g_capture->cap = ncap;
    }
    g_capture->nodes[g_capture->len++] = *n;
    return CUDA_SUCCESS;
}

static void mock_memset_exec(CUdeviceptr dst, unsigned int value, unsigned int elem_size, size_t count) {
    if (count == 0 || dst == 0) return;
    if (elem_size == 1) {
        memset((void *)(uintptr_t)dst, (int)(value & 0xFFu), count);
    } else if (elem_size == 2) {
        uint16_t *p = (uint16_t *)(uintptr_t)dst;
        for (size_t i = 0; i < count; ++i) p[i] = (uint16_t)value;
    } else {
        uint32_t *p = (uint32_t *)(uintptr_t)dst;
        for (size_t i = 0; i < count; ++i) p[i] = (uint32_t)value;
    }
}

static CUresult mock_memset_async(CUdeviceptr dst, unsigned int value, unsigned int elem_size,
                                  size_t count, CUstream stream) {
    if (!stream || stream != g_stream) return CUDA_ERROR_INVALID_VALUE;
    if (count == 0) return CUDA_SUCCESS;
    if (dst == 0) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(stream)) {
        MockGraphNode n = {0};
        n.kind = MOCK_NODE_MEMSET;
        n.dst = dst;
        n.memset_val = value;
        n.memset_elem = elem_size;
        n.memset_n = count;
        return mock_record(&n);
    }
    mock_memset_exec(dst, value, elem_size, count);
    return CUDA_SUCCESS;
}

static void mock_replay_node(const MockGraphNode *node) {
    switch (node->kind) {
        case MOCK_NODE_LAUNCH: mock_dispatch_kernel(node->func, node); break;
        case MOCK_NODE_MEMCPY_D2D:
            if (node->dst && node->src && node->nbytes > 0)
                memmove((void *)(uintptr_t)node->dst, (const void *)(uintptr_t)node->src, node->nbytes);
            break;
        case MOCK_NODE_MEMCPY_H2D:
            if (node->dst && node->host_src && node->nbytes > 0)
                memcpy((void *)(uintptr_t)node->dst, node->host_src, node->nbytes);
            break;
        case MOCK_NODE_MEMSET:
            mock_memset_exec(node->dst, node->memset_val, node->memset_elem, node->memset_n);
            break;
        default: break;
    }
}

static int mock_fault(const char *name) {
    const char *setting = getenv(name);
    return setting && strcmp(setting, "1") == 0;
}

static void mock_log_call(const char *name) {
    const char *log_path = getenv("ALIEN_ML_MOCK_CUDA_LOG");
    if (!log_path || log_path[0] == '\0') {
        return;
    }
    int fd = open(log_path, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) {
        return;
    }
    char buf[128];
    size_t len = strlen(name);
    if (len + 1 >= sizeof(buf)) {
        len = sizeof(buf) - 2;
    }
    memcpy(buf, name, len);
    buf[len] = '\n';
    ssize_t wr = write(fd, buf, len + 1);
    (void)wr;
    close(fd);
}

static int mock_num_gpus(void) {
    const char *env = getenv("ALIEN_ML_MOCK_NUM_GPUS");
    if (!env || env[0] == '\0') {
        return 4;
    }
    errno = 0;
    char *end = NULL;
    long v = strtol(env, &end, 10);
    if (errno != 0 || !end || *end != '\0' || v < 0 || v > 256) {
        return 4;
    }
    return (int)v;
}

CUresult cuInit(unsigned int Flags) {
    (void)Flags;
    mock_log_call("cuInit");
    return CUDA_SUCCESS;
}

CUresult cuDeviceGetCount(int *count) {
    mock_log_call("cuDeviceGetCount");
    if (!count) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    *count = mock_num_gpus();
    return CUDA_SUCCESS;
}

CUresult cuDeviceGet(CUdevice *device, int ordinal) {
    mock_log_call("cuDeviceGet");
    if (!device || ordinal < 0 || ordinal >= mock_num_gpus()) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    *device = ordinal;
    return CUDA_SUCCESS;
}

CUresult cuDeviceGetName(char *name, int len, CUdevice dev) {
    mock_log_call("cuDeviceGetName");
    if (!name || len <= 0 || dev < 0 || dev >= mock_num_gpus()) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    static const char MOCK_NAME[] = "Mock-A100-SXM4-80GB";
    size_t copy_len = sizeof(MOCK_NAME) - 1;
    if (copy_len >= (size_t)len) {
        copy_len = (size_t)len - 1;
    }
    memcpy(name, MOCK_NAME, copy_len);
    name[copy_len] = '\0';
    return CUDA_SUCCESS;
}

CUresult cuDeviceGetAttribute(int *pi, int attrib, CUdevice dev) {
    mock_log_call("cuDeviceGetAttribute");
    if (!pi || dev < 0 || dev >= mock_num_gpus()) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (attrib == 75) {
        *pi = 8;
    } else if (attrib == 76) {
        *pi = 0;
    } else {
        *pi = 0;
    }
    return CUDA_SUCCESS;
}

CUresult cuDevicePrimaryCtxRetain(CUcontext *pctx, CUdevice dev) {
    mock_log_call("cuDevicePrimaryCtxRetain");
    if (!pctx || dev < 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    g_primary_ctx.dev = dev;
    g_primary_ctx.refcount++;
    *pctx = &g_primary_ctx;
    return CUDA_SUCCESS;
}

CUresult cuCtxSetCurrent(CUcontext ctx) {
    (void)ctx;
    mock_log_call("cuCtxSetCurrent");
    return CUDA_SUCCESS;
}

CUresult cuDevicePrimaryCtxRelease(CUdevice dev) {
    (void)dev;
    mock_log_call("cuDevicePrimaryCtxRelease");
    if (g_primary_ctx.refcount > 0) {
        g_primary_ctx.refcount--;
    }
    return CUDA_SUCCESS;
}

CUresult cuDevicePrimaryCtxRelease_v2(CUdevice dev) {
    return cuDevicePrimaryCtxRelease(dev);
}

CUresult cuMemAlloc_v2(CUdeviceptr *dptr, size_t bytesize) {
    mock_log_call("cuMemAlloc_v2");
    if (!dptr) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    /* Outside relaxed mode the driver forbids cuMemAlloc_v2 during stream capture;
     * enforce the same rule so a missed pool pre-warm is caught at test time. */
    if (mock_unsafe_call_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    size_t sz = bytesize ? bytesize : 1;
    if (mock_fault("ALIEN_ML_MOCK_CUDA_LIMIT_ALLOC") && sz > 256) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    void *p = malloc(sz);
    if (!p) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    *dptr = (CUdeviceptr)(uintptr_t)p;
    return CUDA_SUCCESS;
}

CUresult cuMemFree_v2(CUdeviceptr dptr) {
    mock_log_call("cuMemFree_v2");
    /* cuMemFree_v2 may synchronize, which a capture forbids. */
    if (g_capture) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    if (dptr != 0) {
        free((void *)(uintptr_t)dptr);
    }
    return CUDA_SUCCESS;
}

CUresult cuMemcpyHtoD_v2(CUdeviceptr dstDevice, const void *srcHost, size_t ByteCount) {
    mock_log_call("cuMemcpyHtoD_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0 || !srcHost) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memcpy((void *)(uintptr_t)dstDevice, srcHost, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemcpyDtoH_v2(void *dstHost, CUdeviceptr srcDevice, size_t ByteCount) {
    mock_log_call("cuMemcpyDtoH_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_DTOH")) return CUDA_ERROR_INVALID_VALUE;
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (!dstHost || srcDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memcpy(dstHost, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemsetD8_v2(CUdeviceptr dstDevice, unsigned char uc, size_t N) {
    mock_log_call("cuMemsetD8_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (N == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memset((void *)(uintptr_t)dstDevice, (int)uc, N);
    return CUDA_SUCCESS;
}

CUresult cuMemsetD16_v2(CUdeviceptr dstDevice, unsigned short us, size_t N) {
    mock_log_call("cuMemsetD16_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (N == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    uint16_t *p = (uint16_t *)(uintptr_t)dstDevice;
    for (size_t i = 0; i < N; ++i) {
        p[i] = (uint16_t)us;
    }
    return CUDA_SUCCESS;
}

CUresult cuMemsetD32_v2(CUdeviceptr dstDevice, unsigned int ui, size_t N) {
    mock_log_call("cuMemsetD32_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (N == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    uint32_t *p = (uint32_t *)(uintptr_t)dstDevice;
    for (size_t i = 0; i < N; ++i) {
        p[i] = (uint32_t)ui;
    }
    return CUDA_SUCCESS;
}

CUresult cuMemsetD8Async(CUdeviceptr dstDevice, unsigned char uc, size_t N, CUstream stream) {
    mock_log_call("cuMemsetD8Async");
    return mock_memset_async(dstDevice, uc, 1u, N, stream);
}

CUresult cuMemsetD16Async(CUdeviceptr dstDevice, unsigned short us, size_t N, CUstream stream) {
    mock_log_call("cuMemsetD16Async");
    return mock_memset_async(dstDevice, us, 2u, N, stream);
}

CUresult cuMemsetD32Async(CUdeviceptr dstDevice, unsigned int ui, size_t N, CUstream stream) {
    mock_log_call("cuMemsetD32Async");
    return mock_memset_async(dstDevice, ui, 4u, N, stream);
}

/* Test hooks: -DALIEN_ML_MOCK_OMIT_DTOD / -DALIEN_ML_MOCK_OMIT_DTOD_ASYNC drop these optional
 * driver exports so tests can cover the daemon's fallbacks for drivers that lack them. */
#ifndef ALIEN_ML_MOCK_OMIT_DTOD
CUresult cuMemcpyDtoD_v2(CUdeviceptr dstDevice, CUdeviceptr srcDevice, size_t ByteCount) {
    mock_log_call("cuMemcpyDtoD_v2");
    if (mock_legacy_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT);
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0 || srcDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memmove((void *)(uintptr_t)dstDevice, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}
#endif

#ifndef ALIEN_ML_MOCK_OMIT_DTOD_ASYNC
CUresult cuMemcpyDtoDAsync_v2(CUdeviceptr dstDevice, CUdeviceptr srcDevice, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyDtoDAsync_v2");
    if (!hStream || hStream != g_stream || mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_DTOD_ASYNC")) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (ByteCount == 0) return CUDA_SUCCESS;
    if (dstDevice == 0 || srcDevice == 0) return CUDA_ERROR_INVALID_VALUE;
    if (mock_capturing(hStream)) {
        MockGraphNode n = {0};
        n.kind = MOCK_NODE_MEMCPY_D2D;
        n.dst = dstDevice;
        n.src = srcDevice;
        n.nbytes = ByteCount;
        return mock_record(&n);
    }
    memmove((void *)(uintptr_t)dstDevice, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}
#endif

CUresult cuMemcpyHtoDAsync_v2(CUdeviceptr dstDevice, const void *srcHost, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyHtoDAsync_v2");
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (dstDevice == 0 || !srcHost) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_capturing(hStream)) {
        /* A captured HtoD node re-reads srcHost on every replay. */
        MockGraphNode n = {0};
        n.kind = MOCK_NODE_MEMCPY_H2D;
        n.dst = dstDevice;
        n.host_src = srcHost;
        n.nbytes = ByteCount;
        return mock_record(&n);
    }
    memcpy((void *)(uintptr_t)dstDevice, srcHost, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuMemcpyDtoHAsync_v2(void *dstHost, CUdeviceptr srcDevice, size_t ByteCount, CUstream hStream) {
    mock_log_call("cuMemcpyDtoHAsync_v2");
    if (mock_capturing(hStream)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    if (ByteCount == 0) {
        return CUDA_SUCCESS;
    }
    if (!dstHost || srcDevice == 0) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    memcpy(dstHost, (const void *)(uintptr_t)srcDevice, ByteCount);
    return CUDA_SUCCESS;
}

CUresult cuModuleLoadDataEx(CUmodule *module, const void *image, unsigned int numOptions,
                            CUjit_option *options, void **optionValues) {
    (void)numOptions;
    (void)options;
    (void)optionValues;
    mock_log_call("cuModuleLoadDataEx");
    if (!module || !image) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    /* Outside relaxed mode the driver forbids cuModuleLoadDataEx during stream capture;
     * enforce the same rule so a missing pre-capture ensure_mod call is caught at test time. */
    if (mock_unsafe_call_conflict()) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    struct CUmod_st *m = (struct CUmod_st *)calloc(1, sizeof(*m));
    if (!m) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    m->image_len = strlen((const char *)image);
    m->image = (char *)malloc(m->image_len + 1);
    if (!m->image) {
        free(m);
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    memcpy(m->image, image, m->image_len + 1);
    *module = m;
    return CUDA_SUCCESS;
}

CUresult cuModuleGetFunction(CUfunction *hfunc, CUmodule hmod, const char *name) {
    mock_log_call("cuModuleGetFunction");
    if (!hfunc || !hmod || !name) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (!hmod->image || !mock_ptx_has_entry(hmod->image, name)) {
        return CUDA_ERROR_NOT_FOUND;
    }
    struct CUfunc_st *f = (struct CUfunc_st *)calloc(1, sizeof(*f));
    if (!f) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    size_t nlen = strlen(name);
    if (nlen >= sizeof(f->name)) {
        nlen = sizeof(f->name) - 1;
    }
    memcpy(f->name, name, nlen);
    f->name[nlen] = '\0';
    f->next = hmod->funcs;
    hmod->funcs = f;
    *hfunc = f;
    return CUDA_SUCCESS;
}

CUresult cuModuleUnload(CUmodule hmod) {
    mock_log_call("cuModuleUnload");
    if (!hmod) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    struct CUfunc_st *cur = hmod->funcs;
    while (cur) {
        struct CUfunc_st *next = cur->next;
        free(cur);
        cur = next;
    }
    free(hmod->image);
    free(hmod);
    return CUDA_SUCCESS;
}

CUresult cuLaunchKernel(CUfunction f,
                        unsigned int gridDimX, unsigned int gridDimY, unsigned int gridDimZ,
                        unsigned int blockDimX, unsigned int blockDimY, unsigned int blockDimZ,
                        unsigned int sharedMemBytes, CUstream hStream,
                        void **kernelParams, void **extra) {
    (void)sharedMemBytes;
    (void)extra;
    mock_log_call("cuLaunchKernel");
    if (!f || !hStream || hStream != g_stream) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    MockGraphNode n = {0};
    n.kind = MOCK_NODE_LAUNCH;
    n.func = f;
    n.gx = gridDimX; n.gy = gridDimY; n.gz = gridDimZ;
    n.bx = blockDimX; n.by = blockDimY; n.bz = blockDimZ;
    mock_snapshot_params(&n, f->name, kernelParams);
    if (mock_capturing(hStream)) return mock_record(&n);
    mock_dispatch_kernel(f, &n);
    return CUDA_SUCCESS;
}

CUresult cuThreadExchangeStreamCaptureMode(CUstreamCaptureMode *mode) {
    mock_log_call("cuThreadExchangeStreamCaptureMode");
    if (!mode || *mode < CU_STREAM_CAPTURE_MODE_GLOBAL || *mode > CU_STREAM_CAPTURE_MODE_RELAXED) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    int prev = g_thread_capture_mode;
    g_thread_capture_mode = (int)*mode;
    *mode = (CUstreamCaptureMode)prev;
    return CUDA_SUCCESS;
}

CUresult cuStreamBeginCapture_v2(CUstream hStream, CUstreamCaptureMode mode) {
    mock_log_call("cuStreamBeginCapture_v2");
    if (!hStream || hStream != g_stream || mode < CU_STREAM_CAPTURE_MODE_GLOBAL ||
        mode > CU_STREAM_CAPTURE_MODE_RELAXED) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (g_capture) return CUDA_ERROR_ILLEGAL_STATE;
    struct CUgraph_st *g = (struct CUgraph_st *)calloc(1, sizeof(*g));
    if (!g) return CUDA_ERROR_OUT_OF_MEMORY;
    g_capture = g;
    g_capture_mode = mode;
    g_capture_invalid = 0;
    return CUDA_SUCCESS;
}

CUresult cuStreamEndCapture(CUstream hStream, CUgraph *phGraph) {
    mock_log_call("cuStreamEndCapture");
    if (!phGraph || !hStream || hStream != g_stream) return CUDA_ERROR_INVALID_VALUE;
    *phGraph = NULL;
    if (!g_capture) return CUDA_ERROR_ILLEGAL_STATE;
    struct CUgraph_st *g = g_capture;
    int invalid = g_capture_invalid;
    g_capture = NULL;
    g_capture_invalid = 0;
    if (invalid) {
        free(g->nodes);
        free(g);
        return CUDA_ERROR_STREAM_CAPTURE_INVALIDATED;
    }
    *phGraph = g;
    return CUDA_SUCCESS;
}

/* Reports CU_STREAM_CAPTURE_STATUS_NONE (0), _ACTIVE (1) or _INVALIDATED (2). */
CUresult cuStreamIsCapturing(CUstream hStream, int *captureStatus) {
    mock_log_call("cuStreamIsCapturing");
    if (!hStream || !captureStatus) return CUDA_ERROR_INVALID_VALUE;
    *captureStatus = mock_capturing(hStream) ? (g_capture_invalid ? 2 : 1) : 0;
    return CUDA_SUCCESS;
}

CUresult cuGraphInstantiateWithFlags(CUgraphExec *phExec, CUgraph hGraph, unsigned long long flags) {
    (void)flags;
    mock_log_call("cuGraphInstantiateWithFlags");
    if (!phExec || !hGraph) return CUDA_ERROR_INVALID_VALUE;
    struct CUgraphExec_st *e = (struct CUgraphExec_st *)calloc(1, sizeof(*e));
    if (!e) return CUDA_ERROR_OUT_OF_MEMORY;
    if (hGraph->len > 0) {
        e->nodes = (MockGraphNode *)malloc(hGraph->len * sizeof(*e->nodes));
        if (!e->nodes) {
            free(e);
            return CUDA_ERROR_OUT_OF_MEMORY;
        }
        memcpy(e->nodes, hGraph->nodes, hGraph->len * sizeof(*e->nodes));
    }
    e->len = hGraph->len;
    *phExec = e;
    return CUDA_SUCCESS;
}

CUresult cuGraphInstantiate(CUgraphExec *phExec, CUgraph hGraph, void *phErrorNode, char *log, size_t bufsz) {
    (void)phErrorNode; (void)log; (void)bufsz;
    return cuGraphInstantiateWithFlags(phExec, hGraph, 0ULL);
}

CUresult cuGraphLaunch(CUgraphExec hExec, CUstream hStream) {
    mock_log_call("cuGraphLaunch");
    if (!hExec || !hStream || hStream != g_stream) return CUDA_ERROR_INVALID_VALUE;
    if (g_capture) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    for (size_t i = 0; i < hExec->len; ++i) mock_replay_node(&hExec->nodes[i]);
    return CUDA_SUCCESS;
}

CUresult cuGraphDestroy(CUgraph hGraph) {
    mock_log_call("cuGraphDestroy");
    if (!hGraph) return CUDA_ERROR_INVALID_VALUE;
    free(hGraph->nodes);
    free(hGraph);
    return CUDA_SUCCESS;
}

CUresult cuGraphExecDestroy(CUgraphExec hExec) {
    mock_log_call("cuGraphExecDestroy");
    if (!hExec) return CUDA_ERROR_INVALID_VALUE;
    free(hExec->nodes);
    free(hExec);
    return CUDA_SUCCESS;
}

CUresult cuStreamCreate(CUstream *phStream, unsigned int Flags) {
    mock_log_call("cuStreamCreate");
    if (!phStream) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_STREAM_CREATE")) return CUDA_ERROR_OUT_OF_MEMORY;
    struct CUstream_st *s = (struct CUstream_st *)calloc(1, sizeof(*s));
    if (!s) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    s->flags = Flags;
    *phStream = s;
    g_stream = s;
    return CUDA_SUCCESS;
}

CUresult cuStreamSynchronize(CUstream hStream) {
    mock_log_call("cuStreamSynchronize");
    if ((hStream && hStream != g_stream) || mock_fault("ALIEN_ML_MOCK_CUDA_FAIL_SYNC")) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    /* NULL is the legacy default stream. Mock work completes synchronously, so draining it only
     * needs the capture rule: legacy-stream work is invalid while a blocking stream captures. */
    if (!hStream) return mock_legacy_conflict() ? mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_IMPLICIT)
                                               : CUDA_SUCCESS;
    /* The driver forbids synchronizing a stream in capture mode, and it invalidates the capture. */
    if (mock_capturing(hStream)) return mock_capture_violation(CUDA_ERROR_STREAM_CAPTURE_UNSUPPORTED);
    /* ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER=N lets the first N synchronizations
     * succeed and fails every later one (e.g. a batch commit that succeeds
     * followed by a pool-full free that does not). */
    static long syncs_ok = 0;
    const char *after = getenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
    if (after && after[0] != '\0' && syncs_ok >= strtol(after, NULL, 10)) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    syncs_ok++;
    return CUDA_SUCCESS;
}

CUresult cuStreamDestroy_v2(CUstream hStream) {
    mock_log_call("cuStreamDestroy_v2");
    if (!hStream) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    if (hStream == g_stream && g_capture) {
        /* Destroying a capturing stream abandons (and frees) the partial graph. */
        free(g_capture->nodes);
        free(g_capture);
        g_capture = NULL;
        g_capture_invalid = 0;
    }
    g_stream = NULL;
    free(hStream);
    return CUDA_SUCCESS;
}

CUresult cuEventCreate(CUevent *phEvent, unsigned int Flags) {
    mock_log_call("cuEventCreate");
    if (!phEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    struct CUevent_st *e = (struct CUevent_st *)calloc(1, sizeof(*e));
    if (!e) {
        return CUDA_ERROR_OUT_OF_MEMORY;
    }
    e->flags = Flags;
    *phEvent = e;
    return CUDA_SUCCESS;
}

CUresult cuEventRecord(CUevent hEvent, CUstream hStream) {
    (void)hStream;
    mock_log_call("cuEventRecord");
    if (!hEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    clock_gettime(CLOCK_MONOTONIC, &hEvent->ts);
    hEvent->recorded = 1;
    return CUDA_SUCCESS;
}

CUresult cuEventSynchronize(CUevent hEvent) {
    mock_log_call("cuEventSynchronize");
    if (!hEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    return CUDA_SUCCESS;
}

CUresult cuEventElapsedTime(float *pMilliseconds, CUevent hStart, CUevent hEnd) {
    mock_log_call("cuEventElapsedTime");
    if (!pMilliseconds || !hStart || !hEnd || !hStart->recorded || !hEnd->recorded) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    double sec = (double)(hEnd->ts.tv_sec - hStart->ts.tv_sec);
    double nsec = (double)(hEnd->ts.tv_nsec - hStart->ts.tv_nsec);
    double ms = sec * 1000.0 + nsec * 1e-6;
    if (ms < 0.0) {
        ms = 0.0;
    }
    *pMilliseconds = (float)ms;
    return CUDA_SUCCESS;
}

CUresult cuEventDestroy_v2(CUevent hEvent) {
    mock_log_call("cuEventDestroy_v2");
    if (!hEvent) {
        return CUDA_ERROR_INVALID_VALUE;
    }
    free(hEvent);
    return CUDA_SUCCESS;
}
