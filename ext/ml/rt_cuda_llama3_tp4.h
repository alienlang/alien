#ifndef ALIEN_ML_RT_CUDA_LLAMA3_TP4_H
#define ALIEN_ML_RT_CUDA_LLAMA3_TP4_H

#include <pwd.h>
#include "rt_cuda_llama3_tp4_kernels.h"
#include "rt_path_guard.h"

/* persist-dist C6: the decode linears run on the W3-B1 / PTX-C9 L3 W4A16 kernels (rt_cuda_llama3.h, included right
 * before this header in alien_ml_rt.c) over the same S18 W4T packed layout: l3_w4_gemv_m1 for B = 1, l3_w4_gemm_m16
 * (one launch for up to 16 rows, wave-aligned split-K) otherwise. ALIEN_ML_LLAMA3_GEMM=w4t keeps the S18 W4T GEMV. */

/* One daemon owns one TP shard (TP = 4 or, since Wave 6, TP = 2 / 8: m->world = the group size, every sharded
 * dimension must split evenly). The same stream orders the two Megatron reductions and the compute.
 *
 * Execution modes (LLAMA3_INIT's graph argument; the choice is agreed by every rank at INIT):
 *  - 0 eager: every kernel and every NCCL collective is launched per step.
 *  - 1 (default) whole-step graph (persist-dist C5) when the group can capture collectives: ONE engine-owned CUDA
 *    Graph per model (in st->cgraphs, created through rt_cgraph_begin_decl / rt_cgraph_end) holds the device-step
 *    metadata, the embedding, every layer's compute, the 1 + 2 x layers bf16 all-reduces (captured through
 *    rt_dist_graph.h, so all-reduces <= the agreed one-shot threshold take the C4 one-shot kernel and larger ones
 *    captured NCCL), the head, the captured logits all-gather, the shard transpose and argmax. LLAMA3_RUN n replays
 *    it n times under ONE verified header exchange (rt_dist_graph_run repeat = n): the C3 / C4 capture hash, bounded
 *    replay waits, final one-shot barrier / commit, abort / drain and publish-then-leave rules apply unchanged. The
 *    step advances in device memory (alien_llama3_metadata_dev), the sampled ids stay on the device.
 *    Fallback (agreed) to mode 2 when any rank sets ALIEN_ML_LLAMA3_STEP_GRAPH=0, opted out of graph collectives
 *    (DIST_GRAPH_ENABLE pg 0), lacks capture support, or the fast schedule exchange is off.
 *  - 2 per-layer graphs (the Wave 3 path): 2 x layers rank-local compute graphs, eager NCCL all-reduces between them,
 *    each bracketed by timing events. */
enum {
    LLAMA3_MAX_WORLD = 8, LLAMA3_MAX_LAYERS = 80, LLAMA3_MAX_BATCH = 64,
    LLAMA3_MAX_CONTEXT = 131072, LLAMA3_GROUP = 128, LLAMA3_MAX_RUN = 128
};
enum { L3_Q, L3_K, L3_V, L3_O, L3_GATE, L3_UP, L3_DOWN, L3_MATRICES };
enum { L3_ATTN, L3_FFN, L3_PHASES };
enum { L3_MODE_EAGER, L3_MODE_LAYER, L3_MODE_STEP };
#define RT_LLAMA3_OP_AGREE 71  /* INIT agreement record (graph mode, signature, step-graph wants) */
#define RT_LLAMA3_OP_COMMIT 72 /* INIT commit record: every rank finished its local setup */

typedef struct {
    int layers, dim, heads, kv, ffn, vocab, dh;
} RtLlama3Shape;

static const RtLlama3Shape rt_llama3_full = {80, 8192, 64, 8, 28672, 128256, 128};
static const RtLlama3Shape rt_llama3_scaled = {4, 1024, 16, 4, 2816, 1024, 64};
/* Wave 6: the scaled test model with eight KV heads and a 3072 FFN, so TP = 8 gives each rank one KV head and a
 * 384-wide (128-aligned) down projection; it also runs at TP = 2 / 4. */
static const RtLlama3Shape rt_llama3_scaled8 = {4, 1024, 16, 8, 3072, 1024, 64};

/* Wave 6: true when every sharded dimension of `s` splits evenly over `world` ranks (TP = 2, 4 or 8). */
static bool rt_llama3_shape_fits(const RtLlama3Shape *s, int world) {
    return (world == 2 || world == 4 || world == 8) && s->heads % world == 0 && s->kv % world == 0 &&
           s->dim % world == 0 && s->ffn % world == 0 && s->vocab % world == 0 && (s->ffn / world) % 8 == 0;
}

typedef struct {
    CUdeviceptr words, scales;
    uint32_t n, k;
    uint32_t l3_splits; /* C6: 0 = S18 W4T GEMV, else L3 kernel with this K split (1 = no split) */
} RtLlama3Matrix;

typedef struct {
    RtLlama3Matrix weight[L3_MATRICES];
    RtLlama3Matrix qkv, gu; /* C6 fused [q; k; v] and [gate; up] (row-concatenated W4T tiles); parts then hold no words */
    CUdeviceptr norm[L3_PHASES];
    RtSlot keys, values;
    RtSlot kscale, vscale; /* W5 int8 / fp8 KV: f16 per-token per-head scales (unused for bf16) */
    CUgraphExec compute[L3_PHASES];
} RtLlama3Layer;

typedef struct RtLlama3Model {
    RtLlama3Shape shape;
    int pg_id, rank, world, batch, capacity, blocks, step, graph_count;
    bool fixture, use_graphs, ready, have_logits;
    uint64_t next_run, input_signature;
    int32_t input_tokens[LLAMA3_MAX_BATCH];
    size_t weight_bytes, cache_bytes, peak_vram;
    RtLlama3Kernels kernels;
    void *paged_state;
    RtLlama3Matrix embed, head;
    RtLlama3Layer layer[LLAMA3_MAX_LAYERS];
    CUdeviceptr final_norm, cos, sin, pos;
    CUdeviceptr x, attn, resid, down, normed, gate, up, local_logits, gathered;
    RtSlot q, k, v, attention, block_table, lengths, slots, tokens;
    uint64_t logits_handle;
    /* One event on either side of each layer AllReduce. Reused after step completion. */
    CUevent timing[LLAMA3_MAX_LAYERS * L3_PHASES + 3][2];
    double gpu_ms, allreduce_ms, other_nccl_ms;
    /* persist-dist C5 whole-step graph. */
    int mode;               /* L3_MODE_*, identical on every rank */
    int step_graph;         /* rpc id of the engine-owned step graph in st->cgraphs (0 = none) */
    CUdeviceptr dstep;      /* device-resident step, read and advanced by every step replay */
    CUgraphExec control;    /* rank-local compute-only control (no collectives): the comm share of LLAMA3_PROFILE */
    RtSlot ctl_tokens;      /* argmax target of the warmup and the control (never the decode ids) */
    CUevent control_ev[2];
    bool control_due;       /* time the control at the next LLAMA3_RUN (set by INIT / RESET) */
    double control_ms;      /* compute-only GPU span of one step at the last control */
    uint64_t step_replays;
    char mode_reason[96];
    int64_t oneshot_req;    /* one-shot threshold this engine asked for on its group (INFO llama3_oneshot_bytes) */
    char oneshot_reason[128];
    /* persist-dist C6 L3 W4A16 linears: one split-K workspace and one self-resetting semaphore array shared by every
     * linear (they are serialized on the engine stream in every mode, and the control and step graphs never overlap). */
    bool use_l3;
    CUdeviceptr l3_ws, l3_sem;
    /* C6 decode-step fusions (identical on every rank: they depend only on the shape and the environment). */
    bool fast_norm;         /* alien_llama3_add_rmsnorm instead of the generic XFORM norm */
    bool fuse_qkv, fuse_gu; /* one GEMM for q|k|v and for gate|up */
    bool qkv_alias;         /* B == 1: q, k, v point into qkv_out (no split kernel, not separately allocated) */
    CUdeviceptr qkv_out, gu_out;
    char gemm_name[96];     /* INFO llama3_gemm, e.g. l3:q1,k8,v8,o1,g7,u7,d6,h1 */
    /* Wave 4: real HuggingFace sharded safetensors checkpoint & Llama-3.1/3.3 smooth-frequency RoPE scaling. */
    bool hf_ckpt;
    double rope_theta;
    float rms_eps;
    bool rope_llama3;
    double rope_factor, rope_low_freq, rope_high_freq;
    int rope_orig_max_pos;
    double load_ms;
    char rope_desc[64];
    /* W5 (rt_cuda_llama3_tp4_turbo.h): KV-cache dtype and the speculative verify mode, both agreed INIT options. */
    int kv_dtype;           /* L3T_KV_BF16 / INT8 / FP8 */
    void *kvq_state;        /* private RtKvQuantState of the quantized paged KV kernels */
    int spec;               /* 0 = decode engine; R = verify width (batch R, one sequence) */
    bool batch_inv;         /* L3 linears never take the M = 1 GEMV: rows bit-identical for every batch size */
    int pa_pb;              /* spec mode: split-KV partition blocks of the B = 1 plan (0 = automatic) */
    CUdeviceptr spec_in, spec_bc; /* f32 [R + 1] broadcast staging (rank 0 only non-zero) and broadcast record */
    RtSlot spec_out;        /* i32 [R] verify argmax */
    /* W7 share twin: weights, norms and KV pools are the lender's (st->llama3_aux at INIT), never freed here. */
    bool shared;
    const struct RtLlama3Model *lender;
    /* W7 am=local (rt_cuda_llama3_argmax.h): the step graph reduces each logits shard to per-row (key, index) records and
     * all-reduces W x B x 4 f32 instead of gathering [W][B][V / W] logits; LLAMA3_LOGITS is refused. */
    bool local_am;
    CUdeviceptr am_rec;
    /* W7 R2 mb=2 (rt_cuda_llama3_overlap.h): micro-batched compute / all-reduce overlap in the step graph. */
    int micro;              /* 0 or 2 (agreed INIT option) */
    int row0;               /* overlap view only: first spec row (RoPE position offset) */
    int ov_blocks;          /* two-shot block cap of the comm branch (ALIEN_ML_LLAMA3_OV_BLOCKS) */
    CUstream ov_stream;     /* comm branch of the overlapped capture */
    CUevent ov_ev[5];       /* fork / join, per-half compute and comm events */
    /* W7 R2 pp (rt_cuda_llama3_pp.h): pipeline-parallel prefill stage over global layers [layer0, layer0 + layers). */
    bool pp_req;            /* INIT option pp */
    int layer0;             /* first global layer of this engine (0 unless pp) */
    int pp_world;           /* pipeline stages (the group size) of a pp engine */
    struct RtL3pp *pp;      /* pipeline state (NULL unless pp) */
} RtLlama3Model;

typedef struct {
    RtState *st;
    char *code, *message;
    size_t capacity;
} RtLlama3Call;

static bool rt_llama3_error(RtLlama3Call call, const char *code, const char *message) {
    strcpy(call.code, code);
    snprintf(call.message, call.capacity, "%s", message);
    return false;
}

static bool rt_llama3_cuda(RtLlama3Call call, CUresult result, const char *operation) {
    if (result == CUDA_SUCCESS) return true;
    strcpy(call.code, "ERR_CUDA");
    snprintf(call.message, call.capacity, "Llama-3 %s failed: %d", operation, result);
    return false;
}

static bool rt_llama3_alloc(RtLlama3Call c, CUdeviceptr *dst, size_t bytes) {
    CUresult r = c.st->cu.cuMemAlloc_v2(dst, bytes);
    if (r == CUDA_SUCCESS) return true;
    *dst = 0;
    return rt_llama3_cuda(c, r, "device allocation");
}

static bool rt_llama3_buffer(RtLlama3Call c, RtSlot *s, RtDtype type, int64_t elements) {
    s->is_cuda = true;
    s->dtype = type;
    s->numel = elements;
    s->nbytes = (size_t)elements * rt_dtype_size(type);
    return rt_llama3_alloc(c, &s->dev_ptr, s->nbytes);
}

static void rt_llama3_free(RtState *st, CUdeviceptr p) {
    if (p && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2) {
        (void)st->cu.cuMemFree_v2(p);
    }
}

static void rt_llama3_free_matrix(RtState *st, const RtLlama3Matrix *w) {
    rt_llama3_free(st, w->words);
    rt_llama3_free(st, w->scales);
}

#include "rt_cuda_llama3_tp4_turbo.h"
#include "rt_cuda_llama3_argmax.h"
#include "rt_cuda_llama3_overlap.h"

/* W7 R2 pipeline prefill (rt_cuda_llama3_pp.h, included before rt_llama3_init). */
static bool rt_l3pp_rowpar(RtLlama3Call c, RtLlama3Model *m, int i, int w, CUdeviceptr x, CUdeviceptr out);
static bool rt_l3pp_hf_rowpar(RtLlama3Call c, RtLlama3Model *m, RtStState *s, const RtStFile *f, const char *name, int i,
                              int w, CUdeviceptr raw_dev, size_t raw_bytes, CUdeviceptr codes_dev, CUdeviceptr err_dev);
static bool rt_l3pp_fixture_rowpar(RtLlama3Call c, RtLlama3Model *m, int i, int w, float scale, CUdeviceptr tmp, int fd,
                                   uint8_t *io);
static void rt_l3pp_close(RtState *st, RtLlama3Model *m);

static void rt_llama3_close(RtState *st) {
    RtLlama3Model *m = st->llama3_model;
    if (!m) return;
    st->llama3_model = NULL;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (!cap_blocked && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(st->cu.stream);
    /* C5: graphs before the buffers they reference. The step graph lives in st->cgraphs (its captured-collective
     * records and marks go with it); the stream is idle (synchronized above; a failed replay's background drain is
     * finished by the RPC gate or by shutdown before this runs). Never touch driver graph-exec/sync/free APIs
     * when capture exit was unconfirmed (is_capturing || capture_stuck). */
    if (m->step_graph) {
        int gid = rt_cgraph_lookup(st, m->step_graph);
        /* rt_cgraph_discard leaves the record intact only when cuGraphExecDestroy fails or
         * capture-mode restore fails (keeping it engine-owned and non-replayable); once
         * cuGraphExecDestroy succeeds, it clears the record and frees/defers storage even if a
         * subsequent cuMemFree_v2 poisons the session. */
        if (!cap_blocked && gid) (void)rt_cgraph_discard(st, gid);
        m->step_graph = 0;
    }
    if (m->control) {
        if (!cap_blocked && st->cu.cuGraphExecDestroy) (void)st->cu.cuGraphExecDestroy(m->control);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)m->control);
    }
    for (int i = 0; i < m->shape.layers; i++) {
        RtLlama3Layer *l = &m->layer[i];
        for (int p = 0; p < L3_PHASES; p++) {
            if (l->compute[p]) {
                if (!cap_blocked && st->cu.cuGraphExecDestroy) (void)st->cu.cuGraphExecDestroy(l->compute[p]);
                else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)l->compute[p]);
            }
            if (!m->shared) rt_llama3_free(st, l->norm[p]);
        }
        if (m->shared) continue; /* W7: borrowed weights and pools */
        for (int w = 0; w < L3_MATRICES; w++) rt_llama3_free_matrix(st, &l->weight[w]);
        rt_llama3_free_matrix(st, &l->qkv);
        rt_llama3_free_matrix(st, &l->gu);
        rt_llama3_free(st, l->keys.dev_ptr);
        rt_llama3_free(st, l->values.dev_ptr);
    }
    bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
    for (int i = 0; i < m->shape.layers * L3_PHASES + 3; i++)
        for (int e = 0; e < 2; e++)
            if (m->timing[i][e]) {
                if (cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(m->timing[i][e]);
                else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)m->timing[i][e]);
            }
    for (int e = 0; e < 2; e++)
        if (m->control_ev[e]) {
            if (cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(m->control_ev[e]);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)m->control_ev[e]);
        }
    if (m->qkv_alias) m->q.dev_ptr = m->k.dev_ptr = m->v.dev_ptr = 0; /* q, k, v live inside qkv_out */
    if (m->shared) m->final_norm = 0; /* W7: the lender's */
    CUdeviceptr scratch[] = {
        m->final_norm, m->cos, m->sin, m->pos, m->x, m->attn, m->resid, m->down,
        m->normed, m->gate, m->up, m->local_logits, m->gathered, m->q.dev_ptr,
        m->k.dev_ptr, m->v.dev_ptr, m->attention.dev_ptr, m->block_table.dev_ptr,
        m->lengths.dev_ptr, m->slots.dev_ptr, m->tokens.dev_ptr, m->dstep, m->ctl_tokens.dev_ptr,
        m->l3_ws, m->l3_sem, m->qkv_out, m->gu_out, m->am_rec
    };
    for (size_t i = 0; i < sizeof(scratch) / sizeof(scratch[0]); i++) rt_llama3_free(st, scratch[i]);
    if (!m->shared) {
        rt_llama3_free_matrix(st, &m->embed);
        rt_llama3_free_matrix(st, &m->head);
    }
    if (rt_lookup_handle(st, m->logits_handle)) rt_free_slot_idx(st, rt_handle_slot(m->logits_handle));
    void *outer_paged_state = st->cu.paged_attn;
    st->cu.paged_attn = m->paged_state;
    rt_cuda_paged_attn_teardown(st);
    st->cu.paged_attn = outer_paged_state;
    rt_l3t_close(st, m);
    rt_l3ov_close(st, m);
    rt_l3pp_close(st, m);
    rt_llama3_kernels_destroy(st, &m->kernels);
    free(m);
}

static bool rt_llama3_peak(RtLlama3Call c, RtLlama3Model *m) {
    size_t available, total;
    if (!rt_llama3_cuda(c, c.st->cu.cuMemGetInfo_v2(&available, &total), "memory accounting")) return false;
    if (m->peak_vram < total - available) m->peak_vram = total - available;
    return true;
}

/* A checked checkpoint stream. All fields are little-endian. Matrices come in
 * the order below as row-major INT4 codes (zero point 8) and FP32 group scales.
 * Normalize gains are BF16. The input is read in bounded chunks. */
static bool rt_llama3_read(RtLlama3Call c, int fd, void *dst, size_t bytes) {
    size_t off = 0;
    while (off < bytes) {
        ssize_t n = read(fd, (uint8_t *)dst + off, bytes - off);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return rt_llama3_error(c, "ERR_IO", "incomplete Llama-3 checkpoint");
        off += (size_t)n;
    }
    return true;
}

static bool rt_llama3_load(RtLlama3Call c, int fd, CUdeviceptr dst, size_t bytes, uint8_t *io) {
    const size_t chunk = 4u * 1024u * 1024u;
    for (size_t off = 0; off < bytes;) {
        size_t n = bytes - off < chunk ? bytes - off : chunk;
        if (!rt_llama3_read(c, fd, io, n) ||
            !rt_llama3_cuda(c, c.st->cu.cuMemcpyHtoD_v2(dst + off, io, n), "checkpoint upload")) return false;
        off += n;
    }
    return true;
}

static bool rt_llama3_matrix(RtLlama3Call c, RtLlama3Model *m, RtLlama3Matrix *w,
                             int n, int k, unsigned row_off, unsigned col_off,
                             uint32_t seed, float scale, bool embedding,
                             CUdeviceptr temporary, int fd, uint8_t *io) {
    w->n = (uint32_t)n;
    w->k = (uint32_t)k;
    size_t raw = (size_t)n * k / 2;
    uint32_t padded_k = rt_w4t_ceil_div(w->k, 128) * 128;
    size_t words = embedding ? raw / 4 : rt_w4t_packed_words(w->n, padded_k);
    size_t scales = (size_t)n * rt_w4t_ceil_div(w->k, LLAMA3_GROUP);
    if (!rt_llama3_alloc(c, &w->words, words * 4) ||
        !rt_llama3_alloc(c, &w->scales, scales * 4)) return false;
    m->weight_bytes += (words + scales) * 4;
    CUdeviceptr src = embedding ? w->words : temporary;
    if (fd >= 0) {
        if (!rt_llama3_load(c, fd, src, raw, io) ||
            !rt_llama3_load(c, fd, w->scales, scales * 4, io)) return false;
    } else {
        uint32_t bits;
        memcpy(&bits, &scale, sizeof(bits));
        if (!rt_llama3_fill_words(c.st, &m->kernels, src, w->n, w->k / 8u,
                                  row_off, col_off / 8u, seed, c.code, c.message, c.capacity) ||
            !rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(w->scales, bits, scales, c.st->cu.stream),
                            "scale initialization")) return false;
    }
    if (embedding) return true;
    void *params[] = {&src, &w->words, &w->n, &w->k, &padded_k};
    if (rt_w4t_launch(c.st, c.st->cu.fn_w4t_pack, rt_w4t_ceil_div((uint32_t)words, 256),
                       1, 0, params, c.code, c.message, c.capacity) < 0) return false;
    /* The next file upload reuses this raw staging allocation. */
    return fd < 0 || rt_llama3_cuda(c, rt_cuda_sync(c.st), "checkpoint packing");
}

/* persist-dist C6: row-concatenates W4T matrices that read the same activation into one GEMM. The W4T layout stores
 * 8-row tiles (padded to 16 rows) tile-major and the scales row-major [N, K/128], so for parts with N % 16 == 0 and
 * the same K the fused words / scales are the parts' bytes back to back. The parts are freed (words = 0). */
static bool rt_llama3_concat(RtLlama3Call c, RtLlama3Matrix *dst, RtLlama3Matrix *parts, const int *which, int count) {
    uint32_t n = 0, k = parts[which[0]].k;
    for (int i = 0; i < count; i++) {
        const RtLlama3Matrix *w = &parts[which[i]];
        if (w->k != k || w->n % 16u || !w->words || !w->scales) return true; /* not fusable: keep the parts */
        n += w->n;
    }
    uint32_t padded_k = rt_w4t_ceil_div(k, 128) * 128, groups = rt_w4t_ceil_div(k, LLAMA3_GROUP);
    size_t words = rt_w4t_packed_words(n, padded_k), scales = (size_t)n * groups;
    RtLlama3Matrix f = {0};
    f.n = n;
    f.k = k;
    if (!rt_llama3_alloc(c, &f.words, words * 4) || !rt_llama3_alloc(c, &f.scales, scales * 4)) {
        rt_llama3_free_matrix(c.st, &f);
        return false;
    }
    size_t woff = 0, soff = 0;
    for (int i = 0; i < count; i++) {
        const RtLlama3Matrix *w = &parts[which[i]];
        size_t wb = rt_w4t_packed_words(w->n, padded_k) * 4, sb = (size_t)w->n * groups * 4;
        if (!rt_llama3_cuda(c, c.st->cu.cuMemcpyDtoDAsync_v2(f.words + woff, w->words, wb, c.st->cu.stream),
                            "fused weight copy") ||
            !rt_llama3_cuda(c, c.st->cu.cuMemcpyDtoDAsync_v2(f.scales + soff, w->scales, sb, c.st->cu.stream),
                            "fused scale copy")) {
            rt_llama3_free_matrix(c.st, &f);
            return false;
        }
        woff += wb;
        soff += sb;
    }
    /* The copies are stream-ordered before every later use; the parts are freed only after they completed. */
    if (!rt_llama3_cuda(c, rt_cuda_sync(c.st), "fused weight copy")) {
        rt_llama3_free_matrix(c.st, &f);
        return false;
    }
    for (int i = 0; i < count; i++) {
        RtLlama3Matrix *w = &parts[which[i]];
        rt_llama3_free_matrix(c.st, w);
        w->words = w->scales = 0;
    }
    *dst = f;
    return true;
}

/* C6 fusions, decided from the shape and the environment only (the knobs are part of the agreed INIT signature):
 * ALIEN_ML_LLAMA3_FUSE=0 keeps the C5 matrices (separate q, k, v, gate, up GEMMs), ALIEN_ML_LLAMA3_FAST_NORM=0 keeps
 * the generic XFORM residual RMSNorm. */
static bool rt_llama3_env_off(const char *name) {
    const char *e = getenv(name);
    return e && strcmp(e, "0") == 0;
}

static bool rt_llama3_fuse(RtLlama3Call c, RtLlama3Model *m) {
    static const int qkv[] = {L3_Q, L3_K, L3_V}, gu[] = {L3_GATE, L3_UP};
    m->fast_norm = !rt_llama3_env_off("ALIEN_ML_LLAMA3_FAST_NORM") && m->shape.dim % 256 == 0 &&
                   m->shape.dim <= 8192;
    if (rt_llama3_env_off("ALIEN_ML_LLAMA3_FUSE")) return true;
    for (int i = 0; i < m->shape.layers; i++) {
        RtLlama3Layer *l = &m->layer[i];
        if (!rt_llama3_concat(c, &l->qkv, l->weight, qkv, 3) || !rt_llama3_concat(c, &l->gu, l->weight, gu, 2))
            return false;
    }
    /* Fusability depends only on the shape, so every layer made the same choice. */
    m->fuse_qkv = m->layer[0].qkv.words != 0;
    m->fuse_gu = m->layer[0].gu.words != 0;
    return true;
}

static bool rt_llama3_gain(RtLlama3Call c, RtLlama3Model *m, CUdeviceptr *w, int fd, uint8_t *io) {
    size_t count = (size_t)m->shape.dim;
    if (!rt_llama3_alloc(c, w, count * 2)) return false;
    m->weight_bytes += count * 2;
    if (fd >= 0) return rt_llama3_load(c, fd, *w, count * 2, io);
    return rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(*w, 0x3f80, count, c.st->cu.stream),
                         "norm gain initialization");
}

/* ---------------------------------------------------------------------------
 * Wave 4: Direct HuggingFace sharded .safetensors TP loader (TP = 4, Wave 6: TP = 2 / 8) & Llama-3.3 RoPE
 * ------------------------------------------------------------------------- */
#include "rt_cuda_llama3_tp4_hf.h"

static uint16_t rt_llama3_f32_to_bf16(float v) {
    uint32_t u = 0;
    memcpy(&u, &v, sizeof(u));
    uint32_t r = u + 0x7fffu + ((u >> 16) & 1u);
    return (uint16_t)(r >> 16);
}

static bool rt_llama3_hf_norm(RtLlama3Call c, RtLlama3Model *m, RtStState *s, const RtStFile *f,
                              const char *name, CUdeviceptr *dst) {
    int ti = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, strlen(name));
    if (ti < 0) {
        strcpy(c.code, "ERR_NOT_FOUND");
        snprintf(c.message, c.capacity, "HF checkpoint missing norm tensor %.160s", name);
        return false;
    }
    const RtStTensor *t = &f->tensors[ti];
    int rt = rt_st_dtypes[t->dtype].rt;
    int fc = rt >= 0 ? rt_st_float_code((RtDtype)rt) : -1;
    if (t->rank != 1 || t->shape[0] != (uint64_t)m->shape.dim || fc < 0) {
        strcpy(c.code, "ERR_INVALID_ARG");
        snprintf(c.message, c.capacity, "HF norm tensor %.160s must be 1-D float[%d]", name, m->shape.dim);
        return false;
    }
    const RtStShard *sh = &f->shards[t->shard];
    if (!rt_st_check_size(sh, c.code, c.message, c.capacity)) return false;
    uint64_t off = sh->data_off + t->begin, nbytes = t->end - t->begin;
    if (off > sh->map_len || nbytes > sh->map_len - off)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "HF norm tensor range outside mapping");
    size_t count = (size_t)m->shape.dim;
    uint8_t *raw = (uint8_t *)malloc((size_t)nbytes);
    uint16_t *bf16 = (uint16_t *)malloc(count * sizeof(uint16_t));
    if (!raw || !bf16) {
        free(raw); free(bf16);
        return rt_llama3_error(c, "ERR_OOM", "cannot allocate norm staging");
    }
    bool ok = rt_st_guarded_copy(raw, sh->map + off, (size_t)nbytes);
    if (!ok) {
        rt_llama3_error(c, "ERR_IO", "HF checkpoint pages vanished while reading norm");
    } else if (fc == 1) { /* BF16 */
        memcpy(bf16, raw, count * 2);
        for (size_t i = 0; i < count; ++i) {
            if ((bf16[i] & 0x7f80u) == 0x7f80u) { ok = false; break; }
        }
        if (!ok) rt_llama3_error(c, "ERR_INVALID_ARG", "non-finite BF16 norm gain in HF checkpoint");
    } else if (fc == 0) { /* F32 */
        for (size_t i = 0; i < count; ++i) {
            float v = 0.0f;
            memcpy(&v, raw + i * 4, 4);
            if (!isfinite(v)) { ok = false; break; }
            bf16[i] = rt_llama3_f32_to_bf16(v);
        }
        if (!ok) rt_llama3_error(c, "ERR_INVALID_ARG", "non-finite F32 norm gain in HF checkpoint");
    } else { /* F16 */
        for (size_t i = 0; i < count; ++i) {
            uint16_t h = 0;
            memcpy(&h, raw + i * 2, 2);
            int exp = (h >> 10) & 31, mant = h & 1023;
            if (exp == 31) { ok = false; break; }
            double v = (exp == 0) ? ldexp((double)mant, -24) : ldexp((double)(1024 + mant), exp - 25);
            if (h & 0x8000u) v = -v;
            bf16[i] = rt_llama3_f32_to_bf16((float)v);
        }
        if (!ok) rt_llama3_error(c, "ERR_INVALID_ARG", "non-finite F16 norm gain in HF checkpoint");
    }
    free(raw);
    if (ok) {
        ok = rt_llama3_alloc(c, dst, count * 2) &&
             rt_llama3_cuda(c, c.st->cu.cuMemcpyHtoD_v2(*dst, bf16, count * 2), "HF norm upload");
        if (ok) {
            m->weight_bytes += count * 2;
            s->bytes_loaded += nbytes;
            s->tensors_loaded++;
        }
    }
    free(bf16);
    return ok;
}

static bool rt_llama3_hf_is_bf16(const RtStFile *f, const char *name) {
    int ti = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, strlen(name));
    return ti >= 0 && rt_st_dtypes[f->tensors[ti].dtype].rt == DT_BF16;
}

static bool rt_llama3_hf_matrix(RtLlama3Call c, RtLlama3Model *m, RtStState *s, const RtStFile *f,
                                const char *name, RtLlama3Matrix *w, int n, int k, bool row_sharded,
                                bool embedding, CUdeviceptr fold_gain, CUdeviceptr raw_dev, size_t raw_bytes,
                                CUdeviceptr codes_dev, CUdeviceptr err_dev) {
    int ti = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, strlen(name));
    if (ti < 0) {
        strcpy(c.code, "ERR_NOT_FOUND");
        snprintf(c.message, c.capacity, "HF checkpoint missing weight tensor %.160s", name);
        return false;
    }
    const RtStTensor *t = &f->tensors[ti];
    int rt = rt_st_dtypes[t->dtype].rt;
    int sdt = rt >= 0 ? rt_st_float_code((RtDtype)rt) : -1;
    uint64_t exp_rows = row_sharded ? (uint64_t)n * (uint64_t)m->world : (uint64_t)n;
    uint64_t exp_cols = row_sharded ? (uint64_t)k : (uint64_t)k * (uint64_t)m->world;
    if (t->rank != 2 || t->shape[0] != exp_rows || t->shape[1] != exp_cols || sdt < 0) {
        strcpy(c.code, "ERR_INVALID_ARG");
        snprintf(c.message, c.capacity, "HF tensor %.140s must be float[%" PRIu64 ",%" PRIu64 "]",
                 name, exp_rows, exp_cols);
        return false;
    }
    w->n = (uint32_t)n;
    w->k = (uint32_t)k;
    uint32_t padded_k = rt_w4t_ceil_div(w->k, 128u) * 128u;
    size_t words = embedding ? ((size_t)n * (size_t)(padded_k / 8u)) : rt_w4t_packed_words(w->n, padded_k);
    size_t scales = (size_t)n * (size_t)(padded_k / LLAMA3_GROUP);
    if (!rt_llama3_alloc(c, &w->words, words * 4) || !rt_llama3_alloc(c, &w->scales, scales * 4)) return false;
    m->weight_bytes += (words + scales) * 4;

    CUdeviceptr codes_dst = embedding ? w->words : codes_dev;
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t es = (uint64_t)rt_st_dtypes[t->dtype].size;
    uint64_t dst_row_bytes = (uint64_t)padded_k * es;
    uint32_t chunk_rows = (uint32_t)(raw_bytes / dst_row_bytes);
    if (chunk_rows < 1u) return rt_llama3_error(c, "ERR_OOM", "HF quantization staging buffer smaller than one row");
    if (chunk_rows > (uint32_t)n) chunk_rows = (uint32_t)n;
    uint32_t g32 = LLAMA3_GROUP;
    for (uint32_t r0 = 0; r0 < (uint32_t)n; r0 += chunk_rows) {
        uint32_t take = (uint32_t)n - r0;
        if (take > chunk_rows) take = chunk_rows;
        bool uok;
        if (row_sharded && padded_k == (uint32_t)k) {
            uint64_t off = sh->data_off + t->begin +
                           ((uint64_t)m->rank * (uint64_t)n + (uint64_t)r0) * (uint64_t)k * es;
            uok = rt_st_upload(c.st, s, sh, off, (uint64_t)take * (uint64_t)k * es, raw_dev, NULL,
                               c.code, c.message, c.capacity);
        } else {
            uint64_t src_row_bytes = exp_cols * es;
            uint64_t row_base = row_sharded ? ((uint64_t)m->rank * (uint64_t)n + (uint64_t)r0) : (uint64_t)r0;
            uint64_t col_off = row_sharded ? 0u : ((uint64_t)m->rank * (uint64_t)k * es);
            uint64_t off = sh->data_off + t->begin + row_base * src_row_bytes;
            uok = rt_st_upload_strided_rows(c.st, s, sh, off, take, src_row_bytes, col_off,
                                            (uint64_t)k * es, dst_row_bytes, raw_dev,
                                            c.code, c.message, c.capacity);
        }
        if (!uok) return false;
        if (fold_gain && sdt == 1) {
            if (!rt_llama3_fold_gain_bf16(c.st, &m->kernels, raw_dev, fold_gain, take, padded_k,
                                          c.code, c.message, c.capacity))
                return false;
        }
        void *qparams[] = {&raw_dev, &sdt, &codes_dst, &w->scales, &take, &padded_k, &g32, &r0, &err_dev};
        uint64_t qthreads = (uint64_t)take * (uint64_t)(padded_k / g32) * 32u;
        if (rt_st_launch(c.st, s->fn_quant, qthreads, qparams, c.code, c.message, c.capacity) <= 0) return false;
    }
    if (!embedding) {
        void *pparams[] = {&codes_dev, &w->words, &w->n, &padded_k, &padded_k};
        if (rt_w4t_launch(c.st, c.st->cu.fn_w4t_pack, rt_w4t_ceil_div((uint32_t)words, 256u), 1u, 0u, pparams,
                          c.code, c.message, c.capacity) < 0)
            return false;
    }
    s->tensors_loaded++;
    return true;
}

static bool rt_llama3_weights_hf(RtLlama3Call c, RtLlama3Model *m, const char *dir) {
    bool tied = false;
    if (!rt_llama3_parse_hf_config(c, m, dir, &tied)) return false;
    RtStState *s = rt_st_state(c.st);
    if (!s) return rt_llama3_error(c, "ERR_OOM", "cannot initialize safetensors state");
    if (!rt_st_ensure_module(c.st, s, c.code, c.message, c.capacity)) return false;

    char idx_path[PATH_MAX], one_path[PATH_MAX];
    int li = snprintf(idx_path, sizeof(idx_path), "%s/model.safetensors.index.json", dir);
    int lo = snprintf(one_path, sizeof(one_path), "%s/model.safetensors", dir);
    if (li < 0 || (size_t)li >= sizeof(idx_path) || lo < 0 || (size_t)lo >= sizeof(one_path))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "HF checkpoint path too long");
    /* No unconfined stat(): the index is probed through the path guard (persist-asan), so outside the allowed roots
     * both forms fail with the same fixed policy message and nothing leaks about what exists there. */
    bool have_idx = false;
    {
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (rt_pg_resolve(c.st, idx_path, false, &ref, &pcode, &pmsg)) {
            int ifd = rt_pg_open_read(&ref);
            rt_pg_release(&ref);
            struct stat sb;
            if (ifd >= 0) {
                have_idx = fstat(ifd, &sb) == 0 && S_ISREG(sb.st_mode);
                close(ifd);
            }
        }
    }
    RtStFile f;
    memset(&f, 0, sizeof(f));
    bool opened = have_idx ? rt_st_open_index_into(c.st, idx_path, &f, c.code, c.message, c.capacity)
                           : rt_st_open_single_into(c.st, one_path, &f, c.code, c.message, c.capacity);
    if (!opened) return false;

    RtLlama3Shape sh = m->shape;
    const int hq = sh.dim / m->world, kv = sh.kv * sh.dh / m->world;
    const int ff = sh.ffn / m->world, vocab = sh.vocab / m->world;
    const int n[] = {hq, kv, kv, sh.dim, ff, ff, sh.dim};
    const int k[] = {sh.dim, sh.dim, sh.dim, hq, sh.dim, sh.dim, ff};
    const bool row_sharded[] = {true, true, true, false, true, true, false};
    static const char *const suffix[L3_MATRICES] = {
        "self_attn.q_proj.weight", "self_attn.k_proj.weight", "self_attn.v_proj.weight",
        "self_attn.o_proj.weight", "mlp.gate_proj.weight", "mlp.up_proj.weight", "mlp.down_proj.weight"
    };

    size_t max_rows = (size_t)(vocab > ff ? vocab : ff);
    if ((size_t)sh.dim > max_rows) max_rows = (size_t)sh.dim;
    uint32_t max_k = (uint32_t)(sh.dim > ff ? sh.dim : ff);
    uint32_t max_pk = rt_w4t_ceil_div(max_k, 128u) * 128u;
    size_t raw_bytes = sh.dim >= 4096 ? (64u * 1024u * 1024u) : (4u * 1024u * 1024u);
    size_t codes_bytes = max_rows * (size_t)(max_pk / 8u) * 4u;

    CUdeviceptr raw_dev = 0, codes_dev = 0, err_dev = 0;
    bool ok = rt_llama3_alloc(c, &raw_dev, raw_bytes) &&
              rt_llama3_alloc(c, &codes_dev, codes_bytes) &&
              rt_llama3_alloc(c, &err_dev, 4u) &&
              rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(err_dev, 0u, 1u, c.st->cu.stream), "quant error reset");

    bool fold_norm = !rt_llama3_env_off("ALIEN_ML_LLAMA3_FOLD_NORM");
    ok = ok && rt_llama3_hf_matrix(c, m, s, &f, "model.embed_tokens.weight", &m->embed,
                                   vocab, sh.dim, true, true, 0, raw_dev, raw_bytes, codes_dev, err_dev);
    char tname[128], qn[128], kn[128], vn[128], gn[128], un[128];
    for (int i = 0; i < sh.layers && ok; ++i) {
        RtLlama3Layer *layer = &m->layer[i];
        const int g = m->layer0 + i; /* W7 R2: global layer of a pp stage */
        snprintf(tname, sizeof(tname), "model.layers.%d.input_layernorm.weight", g);
        ok = rt_llama3_hf_norm(c, m, s, &f, tname, &layer->norm[L3_ATTN]);
        if (ok) {
            snprintf(tname, sizeof(tname), "model.layers.%d.post_attention_layernorm.weight", g);
            ok = rt_llama3_hf_norm(c, m, s, &f, tname, &layer->norm[L3_FFN]);
        }
        snprintf(qn, sizeof(qn), "model.layers.%d.%s", g, suffix[L3_Q]);
        snprintf(kn, sizeof(kn), "model.layers.%d.%s", g, suffix[L3_K]);
        snprintf(vn, sizeof(vn), "model.layers.%d.%s", g, suffix[L3_V]);
        snprintf(gn, sizeof(gn), "model.layers.%d.%s", g, suffix[L3_GATE]);
        snprintf(un, sizeof(un), "model.layers.%d.%s", g, suffix[L3_UP]);
        bool fold_attn = fold_norm && rt_llama3_hf_is_bf16(&f, qn) && rt_llama3_hf_is_bf16(&f, kn) &&
                         rt_llama3_hf_is_bf16(&f, vn);
        bool fold_ffn = fold_norm && rt_llama3_hf_is_bf16(&f, gn) && rt_llama3_hf_is_bf16(&f, un);
        for (int w = 0; w < L3_MATRICES && ok; ++w) {
            snprintf(tname, sizeof(tname), "model.layers.%d.%s", g, suffix[w]);
            CUdeviceptr fg = 0;
            if (fold_attn && (w == L3_Q || w == L3_K || w == L3_V)) fg = layer->norm[L3_ATTN];
            else if (fold_ffn && (w == L3_GATE || w == L3_UP)) fg = layer->norm[L3_FFN];
            ok = m->pp && !row_sharded[w]
                     ? rt_l3pp_hf_rowpar(c, m, s, &f, tname, i, w, raw_dev, raw_bytes, codes_dev, err_dev)
                     : rt_llama3_hf_matrix(c, m, s, &f, tname, &layer->weight[w], n[w], k[w],
                                           row_sharded[w], false, fg, raw_dev, raw_bytes, codes_dev, err_dev);
        }
        if (ok && fold_attn)
            ok = rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(layer->norm[L3_ATTN], 0x3f80, (size_t)sh.dim,
                                                             c.st->cu.stream), "folded attn norm ones");
        if (ok && fold_ffn)
            ok = rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(layer->norm[L3_FFN], 0x3f80, (size_t)sh.dim,
                                                             c.st->cu.stream), "folded ffn norm ones");
    }
    if (ok) ok = rt_llama3_hf_norm(c, m, s, &f, "model.norm.weight", &m->final_norm);
    if (ok) {
        const char *head_name = "lm_head.weight";
        if (tied && rt_st_bsearch_name(f.tensors, f.by_name, f.n, head_name, strlen(head_name)) < 0)
            head_name = "model.embed_tokens.weight";
        bool fold_head = fold_norm && rt_llama3_hf_is_bf16(&f, head_name);
        ok = rt_llama3_hf_matrix(c, m, s, &f, head_name, &m->head, vocab, sh.dim,
                                 true, false, fold_head ? m->final_norm : 0, raw_dev, raw_bytes, codes_dev, err_dev);
        if (ok && fold_head)
            ok = rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(m->final_norm, 0x3f80, (size_t)sh.dim,
                                                             c.st->cu.stream), "folded final norm ones");
    }
    uint32_t err_flag = 0;
    if (ok) {
        if (!c.st->cu.cuMemcpyDtoHAsync_v2 ||
            c.st->cu.cuMemcpyDtoHAsync_v2(&err_flag, err_dev, 4u, c.st->cu.stream) != CUDA_SUCCESS ||
            rt_cuda_sync(c.st) != CUDA_SUCCESS) {
            ok = rt_llama3_error(c, "ERR_CUDA", "HF quantization sync / error readback failed");
        } else if (err_flag) {
            ok = rt_llama3_error(c, "ERR_INVALID_ARG", "non-finite weights found while quantizing HF checkpoint");
        } else {
            ok = rt_llama3_peak(c, m);
        }
    } else {
        (void)rt_cuda_sync(c.st);
    }
    rt_llama3_free(c.st, raw_dev);
    rt_llama3_free(c.st, codes_dev);
    rt_llama3_free(c.st, err_dev);
    rt_st_close_file(&f);
    return ok;
}

static bool rt_llama3_weights(RtLlama3Call c, RtLlama3Model *m, const char *source) {
    if (m->hf_ckpt) return rt_llama3_weights_hf(c, m, source);
    RtLlama3Shape s = m->shape;
    const int hq = s.dim / m->world, kv = s.kv * s.dh / m->world;
    const int ff = s.ffn / m->world, vocab = s.vocab / m->world;
    const int n[] = {hq, kv, kv, s.dim, ff, ff, s.dim};
    const int k[] = {s.dim, s.dim, s.dim, hq, s.dim, s.dim, ff};
    const bool row_parallel[] = {false, false, false, true, false, false, true};
    int fd = -1;
    uint8_t *io = NULL;
    if (!m->fixture) {
        char path[PATH_MAX];
        int len = snprintf(path, sizeof(path), "%s.%d.bin", source, m->rank);
        if (source[0] != '/' || len < 0 || (size_t)len >= sizeof(path))
            return rt_llama3_error(c, "ERR_INVALID_ARG", "checkpoint prefix must be an absolute path");
        /* Same confinement as SAFETENSORS_OPEN (rt_path_guard.h): allowed roots, no "..", no symlinks below the
         * root; set ALIEN_ML_PATH_ROOTS for checkpoints stored elsewhere. */
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(c.st, path, false, &ref, &pcode, &pmsg)) return rt_llama3_error(c, pcode, pmsg);
        fd = rt_pg_open_read(&ref);
        rt_pg_release(&ref);
        struct stat info;
        if (fd < 0 || fstat(fd, &info) || !S_ISREG(info.st_mode)) {
            if (fd >= 0) close(fd);
            return rt_llama3_error(c, "ERR_IO", RT_PG_MSG_OPEN);
        }
        const uint32_t expect[] = {0x3154334c, 1, (uint32_t)m->rank, (uint32_t)m->world,
            (uint32_t)s.layers, (uint32_t)s.dim, (uint32_t)s.heads, (uint32_t)s.kv,
            (uint32_t)s.ffn, (uint32_t)s.vocab};
        uint32_t header[sizeof(expect) / sizeof(expect[0])];
        if (!rt_llama3_read(c, fd, header, sizeof(header)) || memcmp(header, expect, sizeof(header))) {
            close(fd);
            return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 checkpoint header, shape or rank mismatch");
        }
        io = malloc(4u * 1024u * 1024u);
        if (!io) {
            close(fd);
            return rt_llama3_error(c, "ERR_OOM", "cannot allocate checkpoint staging");
        }
    }

    CUdeviceptr tmp = 0;
    size_t max_rows = (size_t)(vocab > ff ? vocab : ff);
    bool ok = rt_llama3_alloc(c, &tmp, max_rows * s.dim / 2) &&
        rt_llama3_matrix(c, m, &m->embed, vocab, s.dim, (unsigned)(m->rank * vocab), 0,
                         101, 1.0f / 64, true, tmp, fd, io);
    const float scale = s.dim == 1024 ? 1.0f / 512 : 1.0f / 2048;
    for (int i = 0; i < s.layers && ok; i++) {
        RtLlama3Layer *layer = &m->layer[i];
        ok = rt_llama3_gain(c, m, &layer->norm[L3_ATTN], fd, io) &&
             rt_llama3_gain(c, m, &layer->norm[L3_FFN], fd, io);
        for (int w = 0; w < L3_MATRICES && ok; w++) {
            unsigned r = row_parallel[w] ? 0 : (unsigned)(m->rank * n[w]);
            unsigned col = row_parallel[w] ? (unsigned)(m->rank * k[w]) : 0;
            ok = m->pp && row_parallel[w] ? rt_l3pp_fixture_rowpar(c, m, i, w, scale, tmp, fd, io)
                                          : rt_llama3_matrix(c, m, &layer->weight[w], n[w], k[w], r, col,
                                                             (uint32_t)(1000 + 7 * (m->layer0 + i) + w), scale, false,
                                                             tmp, fd, io);
        }
    }
    ok = ok && rt_llama3_gain(c, m, &m->final_norm, fd, io) &&
         rt_llama3_matrix(c, m, &m->head, vocab, s.dim, (unsigned)(m->rank * vocab), 0,
                          102, 1.0f / 1024, false, tmp, fd, io) &&
         rt_llama3_cuda(c, rt_cuda_sync(c.st), "weight setup") &&
         rt_llama3_peak(c, m);
    if (fd >= 0) {
        if (ok) {
            uint8_t extra;
            ssize_t size;
            do { size = read(fd, &extra, 1); } while (size < 0 && errno == EINTR);
            if (size != 0) ok = rt_llama3_error(c, "ERR_IO", "unexpected trailing data in Llama-3 shard");
        }
        close(fd);
    }
    free(io);
    rt_llama3_free(c.st, tmp);
    return ok;
}

static bool rt_llama3_tables(RtLlama3Call c, RtLlama3Model *m) {
    int half = m->shape.dh / 2, n = m->capacity * half;
    float *trig = malloc((size_t)n * 2 * sizeof(*trig));
    if (!trig) return rt_llama3_error(c, "ERR_OOM", "cannot allocate RoPE table staging");
    const double two_pi = 6.283185307179586476925286766559005768;
    double theta = m->rope_theta > 1.0 ? m->rope_theta : 500000.0;
    double low_wavelen = m->rope_llama3 ? (double)m->rope_orig_max_pos / m->rope_low_freq : 0.0;
    double high_wavelen = m->rope_llama3 ? (double)m->rope_orig_max_pos / m->rope_high_freq : 0.0;
    for (int d = 0; d < half; d++) {
        double frequency = pow(theta, -(double)d / half);
        if (m->rope_llama3 && m->rope_factor > 1.0) {
            double wavelen = two_pi / frequency;
            if (wavelen > low_wavelen) {
                frequency = frequency / m->rope_factor;
            } else if (wavelen >= high_wavelen) {
                double smooth = ((double)m->rope_orig_max_pos / wavelen - m->rope_low_freq) /
                                (m->rope_high_freq - m->rope_low_freq);
                frequency = (1.0 - smooth) * (frequency / m->rope_factor) + smooth * frequency;
            }
        }
        for (int p = 0; p < m->capacity; p++) {
            trig[p * half + d] = (float)cos((double)p * frequency);
            trig[n + p * half + d] = (float)sin((double)p * frequency);
        }
    }
    /* C6: up to 16 x 32768 / 16 = 32768 page ids, on the heap (long-context capacity). */
    int count = m->batch * m->blocks;
    int *blocks = malloc((size_t)count * sizeof(*blocks));
    if (!blocks) {
        free(trig);
        return rt_llama3_error(c, "ERR_OOM", "cannot allocate page table staging");
    }
    for (int i = 0; i < count; i++) blocks[i] = m->spec ? i % m->blocks : i; /* W5 spec: every row = sequence 0 */
    CudaApi *cu = &c.st->cu;
    size_t bytes = (size_t)n * sizeof(*trig);
    bool ok = rt_llama3_alloc(c, &m->cos, bytes) && rt_llama3_alloc(c, &m->sin, bytes) &&
              rt_llama3_cuda(c, cu->cuMemcpyHtoD_v2(m->cos, trig, bytes), "cosine upload") &&
              rt_llama3_cuda(c, cu->cuMemcpyHtoD_v2(m->sin, trig + n, bytes), "sine upload") &&
              rt_llama3_cuda(c, cu->cuMemcpyHtoD_v2(m->block_table.dev_ptr, blocks, (size_t)count * 4),
                             "page table upload");
    free(blocks);
    free(trig);
    return ok;
}

static bool rt_llama3_buffers(RtLlama3Call c, RtLlama3Model *m) {
    int b = m->batch, d = m->shape.dim, local_ffn = m->shape.ffn / m->world;
    int64_t q_len = (int64_t)b * d / m->world;
    int64_t kv_len = (int64_t)b * m->shape.kv * m->shape.dh / m->world;
    const struct { CUdeviceptr *ptr; size_t bytes; } arrays[] = {
        {&m->x, (size_t)b * d * 2}, {&m->attn, (size_t)b * d * 2},
        {&m->resid, (size_t)b * d * 2}, {&m->down, (size_t)b * d * 2},
        {&m->normed, (size_t)b * d * 2}, {&m->gate, (size_t)b * local_ffn * 2},
        {&m->up, (size_t)b * local_ffn * 2}, {&m->pos, sizeof(int32_t)}, {&m->dstep, sizeof(int32_t)},
        {&m->local_logits, (size_t)b * m->shape.vocab * 2 / m->world},
        {&m->gathered, (size_t)b * m->shape.vocab * 2}
    };
    for (size_t i = 0; i < sizeof(arrays) / sizeof(arrays[0]); i++)
        if (!rt_llama3_alloc(c, arrays[i].ptr, arrays[i].bytes)) return false;
    if (!rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(m->gathered, 0, (size_t)b * m->shape.vocab, c.st->cu.stream),
                        "gathered logits zero")) return false;
    if (m->fuse_qkv && !rt_llama3_alloc(c, &m->qkv_out, (size_t)(q_len + 2 * kv_len) * 2)) return false;
    if (m->fuse_gu && !rt_llama3_alloc(c, &m->gu_out, (size_t)b * local_ffn * 4)) return false;
    if (m->fuse_qkv && b == 1) {
        /* One row: the fused output already is q | k | v back to back. */
        const RtSlot shapes[] = {{.is_cuda = true, .dtype = DT_BF16, .numel = q_len, .nbytes = (size_t)q_len * 2},
                                 {.is_cuda = true, .dtype = DT_BF16, .numel = kv_len, .nbytes = (size_t)kv_len * 2}};
        m->q = shapes[0];
        m->k = m->v = shapes[1];
        m->q.dev_ptr = m->qkv_out;
        m->k.dev_ptr = m->qkv_out + (size_t)q_len * 2;
        m->v.dev_ptr = m->k.dev_ptr + (size_t)kv_len * 2;
        m->qkv_alias = true;
    } else if (!rt_llama3_buffer(c, &m->q, DT_BF16, q_len) ||
               !rt_llama3_buffer(c, &m->k, DT_BF16, kv_len) ||
               !rt_llama3_buffer(c, &m->v, DT_BF16, kv_len)) {
        return false;
    }
    if (!rt_llama3_buffer(c, &m->attention, DT_BF16, q_len) ||
        !rt_llama3_buffer(c, &m->tokens, DT_I32, b) ||
        !rt_llama3_buffer(c, &m->ctl_tokens, DT_I32, b) ||
        !rt_llama3_buffer(c, &m->slots, DT_I32, b) ||
        !rt_llama3_buffer(c, &m->lengths, DT_I32, b) ||
        !rt_llama3_buffer(c, &m->block_table, DT_I32, b * m->blocks) ||
        !rt_llama3_tables(c, m) || !rt_l3t_cache(c, m) || !rt_l3t_spec_buffers(c, m)) return false;
    if (m->local_am && !rt_l3am_ensure(c.st)) return rt_llama3_error(c, "ERR_UNSUPPORTED", "am=local kernels unavailable");
    if (m->local_am && !rt_llama3_alloc(c, &m->am_rec, (size_t)m->world * (size_t)b * 16u)) return false;
    if (rt_alloc_slot_ex(c.st, DT_BF16, (int64_t)b * m->shape.vocab, false,
                         &m->logits_handle, c.message, c.capacity) < 0) {
        strcpy(c.code, "ERR_OOM");
        return false;
    }
    return true;
}

/* persist-dist C6: picks the GEMM of every decode linear and allocates the shared split-K workspace. The plan depends
 * only on the shape, the batch, the SM count and the environment; the environment knobs are folded into the INIT
 * agreement signature (rt_llama3_init), so ranks configured differently fail INIT together.
 *  - ALIEN_ML_LLAMA3_GEMM=w4t: every linear on the S18 W4T GEMV (the C5 path).
 *  - ALIEN_ML_LLAMA3_L3_SPLITS=q,k,v,o,gate,up,down,head,qkv,gu (tuning): per-matrix K split, 0 = rt_l3_default_splits,
 *    -1 = W4T GEMV for that matrix (fused-away parts are skipped). Matrices with K % 128 != 0 (the scaled test model's
 *    down projection) stay on W4T.
 * INFO llama3_gemm reports the plan, e.g. "l3:o1,d6,h1,qkv16,gu1|fuse=qkv+gu|norm=fast" (full shape, B = 1, 108 SMs). */
static bool rt_llama3_l3_plan(RtLlama3Call c, RtLlama3Model *m) {
    enum { KINDS = L3_MATRICES + 3 }; /* the 7 layer matrices, the head, fused qkv, fused gate|up */
    static const char *const tag[KINDS] = {"q", "k", "v", "o", "g", "u", "d", "h", "qkv", "gu"};
    int force[KINDS] = {0};
    const char *e = getenv("ALIEN_ML_LLAMA3_GEMM");
    const char *sp_env = getenv("ALIEN_ML_LLAMA3_L3_SPLITS");
    if (sp_env && *sp_env) {
        const char *p = sp_env;
        for (int i = 0; i < KINDS && *p; i++) {
            char *end = NULL;
            long v = strtol(p, &end, 10);
            if (end == p || v < -1 || v > 64)
                return rt_llama3_error(c, "ERR_INVALID_ARG", "ALIEN_ML_LLAMA3_L3_SPLITS expects up to 10 integers in -1..64");
            force[i] = (int)v;
            p = *end == ',' ? end + 1 : end;
        }
    }
    m->use_l3 = !(e && strcmp(e, "w4t") == 0) && rt_l3_supported(c.st);
    if (m->use_l3) {
        /* A module that cannot load keeps the (always available) W4T GEMV instead of failing INIT. */
        char code[64] = "", message[160] = "";
        m->use_l3 = rt_l3_ensure_module(c.st, code, message, sizeof(message));
    }
    uint32_t split[KINDS] = {0}, batch = (uint32_t)m->batch;
    size_t ws = 0, sem = 0;
    int at = snprintf(m->gemm_name, sizeof(m->gemm_name), "%s", m->use_l3 ? "l3:" : "w4t");
    for (int i = 0; m->use_l3 && i < KINDS; i++) {
        const RtLlama3Matrix *w = i < L3_MATRICES ? &m->layer[0].weight[i]
                                : i == L3_MATRICES ? &m->head
                                : i == L3_MATRICES + 1 ? &m->layer[0].qkv : &m->layer[0].gu;
        if (!w->words) continue; /* fused away (or no fused matrix) */
        uint32_t sp = 0;
        if (force[i] >= 0 && w->n >= 8u && w->n % 8u == 0 && w->k % 128u == 0) {
            /* W5 spec mode: the M = 1 factors, so every verify row reduces exactly like the B = 1 decode engine. */
            sp = force[i] > 0 ? (uint32_t)force[i] : rt_l3_default_splits(c.st, m->spec ? 1u : batch, w->n, w->k);
            /* W5 batch invariance: the M = 1 split-1 matrices (o, gate|up, head on 70B TP = 4) take split-K instead of the
             * GEMV, 2 or 8 for the 32K-row LM head (63.1 vs 57.6 tok/s at B = 1 for split 1 on the batched kernel). */
            if (m->batch_inv && sp == 1u && force[i] == 0) sp = w->n >= 16384u ? 8u : 2u;
            if (sp < 1u) sp = 1u;
            if (sp > w->k / 128u) sp = w->k / 128u;
        }
        split[i] = sp;
        if (sp > 1u) {
            size_t need = (size_t)sp * batch * w->n, cols = (w->n + 127u) / 128u;
            if (need > ws) ws = need;
            if (cols > sem) sem = cols;
        }
        if (at > 0 && (size_t)at < sizeof(m->gemm_name)) {
            int r = snprintf(m->gemm_name + at, sizeof(m->gemm_name) - (size_t)at, "%s%s%u",
                             at > 3 ? "," : "", tag[i], sp);
            if (r > 0) {
                size_t rem = sizeof(m->gemm_name) - (size_t)at;
                at += ((size_t)r < rem) ? r : (int)rem;
            }
        }
    }
    for (int l = 0; l < m->shape.layers; l++) {
        for (int w = 0; w < L3_MATRICES; w++) m->layer[l].weight[w].l3_splits = split[w];
        m->layer[l].qkv.l3_splits = split[L3_MATRICES + 1];
        m->layer[l].gu.l3_splits = split[L3_MATRICES + 2];
    }
    m->head.l3_splits = split[L3_MATRICES];
    if (at > 0 && (size_t)at < sizeof(m->gemm_name))
        snprintf(m->gemm_name + at, sizeof(m->gemm_name) - (size_t)at, "|fuse=%s|norm=%s%s%s",
                 m->fuse_qkv && m->fuse_gu ? "qkv+gu" : m->fuse_qkv ? "qkv" : m->fuse_gu ? "gu" : "none",
                 m->fast_norm ? "fast" : "xform", m->batch_inv ? "|bi" : "", m->micro ? "|mb2" : "");
    if (!ws) return true;
    return rt_llama3_alloc(c, &m->l3_ws, ws * 4) && rt_llama3_alloc(c, &m->l3_sem, sem * 4) &&
           rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(m->l3_sem, 0, sem, c.st->cu.stream), "L3 semaphore reset");
}

/* S2 kernels use the same BF16 word layout as the W4T activations. Reuse them
 * directly so the graph can bind the model-owned buffers without RPC slots. */
static bool rt_llama3_norm(RtLlama3Call c, RtLlama3Model *m, CUdeviceptr x, CUdeviceptr r,
                           CUdeviceptr w, CUdeviceptr xsum) {
    float eps = m->rms_eps > 0.0f ? m->rms_eps : 1e-5f;
    if (m->fast_norm && (r || !xsum)) /* xsum without r (xsum = x) is the XFORM kernel's job */
        return rt_llama3_add_rmsnorm(c.st, &m->kernels, x, r, w, xsum, m->normed, (unsigned)m->batch,
                                     (unsigned)m->shape.dim, eps, c.code, c.message, c.capacity);
    CUdeviceptr absent = 0;
    int b = m->batch, d = m->shape.dim, ln = 0;
    int dtype = (1 << 0) | (1 << 1) | (1 << 3) | (1 << 5) | (1 << 6);
    unsigned tpr, rpb;
    if (d > 8192 || !rt_xf_norm_geom(d, b, &tpr, &rpb))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 RMSNorm shape unsupported");
    void *params[] = {&x, &r, &absent, &w, &absent, &xsum, &m->normed, &absent,
                      &b, &d, &eps, &dtype, &ln};
    return rt_xf_launch(c.st, XF_FN_NORM_FWD, ((unsigned)b + rpb - 1u) / rpb,
                        1, tpr, rpb, 0, params, "Llama-3 RMSNorm", c.code, c.message, c.capacity);
}

static bool rt_llama3_linear(RtLlama3Call c, const RtLlama3Model *m, const RtLlama3Matrix *w,
                             CUdeviceptr x, CUdeviceptr out) {
    if (w->l3_splits && m->batch_inv) return rt_l3t_linear_bi(c, m, w, x, out); /* W5: same kernel for every batch */
    if (w->l3_splits)
        return rt_l3_w4_linear_ptr(c.st, x, w->words, w->scales, 0, out, m->l3_ws, m->l3_sem, (uint32_t)m->batch,
                                   w->n, w->k, w->l3_splits, c.code, c.message, c.capacity) >= 0;
    uint32_t n = w->n, k = w->k, group = LLAMA3_GROUP, dtype = DT_BF16;
    uint32_t padded_k = rt_w4t_ceil_div(k, 128) * 128;
    CUdeviceptr absent = 0, packed = w->words, scales = w->scales;
    bool fast = n % 8 == 0 && k % 128 == 0;
    for (uint32_t at = 0; at < (uint32_t)m->batch; at += 8) {
        uint32_t b = (uint32_t)m->batch - at;
        if (b > 8) b = 8;
        CUdeviceptr a = x + (size_t)at * k * 2, y = out + (size_t)at * n * 2;
        void *params[] = {&a, &packed, &scales, &absent, &absent, &absent, &y,
                          &b, &n, &k, &padded_k, &group, &dtype};
        if (rt_w4t_launch(c.st, c.st->cu.fn_w4t_gemv[fast ? 1 : 2],
                           rt_w4t_ceil_div(n, 8), fast ? 1 : b, 0, params,
                           c.code, c.message, c.capacity) < 0) return false;
    }
    return true;
}

static bool rt_llama3_rope(RtLlama3Call c, RtLlama3Model *m, CUdeviceptr x, int h, int ld) {
    CUdeviceptr absent = 0;
    /* W5 spec mode: the rows are positions pos .. pos + R - 1 of one sequence (pos = s + *pos_ptr). */
    int b = m->spec ? 1 : m->batch, s = m->spec ? m->spec : 1, d = m->shape.dh, rotate = 1, layout = 0;
    int stride = ld ? ld : h * d;
    int offset = m->spec ? m->row0 : 0, rows = m->capacity, dtype = 3; /* W7 R2: an mb=2 spec half starts at row0 */
    float sign = 1.0f;
    void *params[] = {&x, &absent, &absent, &x, &absent, &absent, &m->cos, &m->sin,
                      &b, &s, &h, &d, &rotate, &layout, &stride, &layout, &stride,
                      &m->pos, &offset, &rows, &sign, &dtype};
    return rt_xf_launch(c.st, XF_FN_ROPE, ((unsigned)b * s * h * d / 2 + 255) / 256, /* every (row, position) */
                        1, 256, 1, 0, params, "Llama-3 RoPE", c.code, c.message, c.capacity);
}

static bool rt_llama3_swiglu(RtLlama3Call c, RtLlama3Model *m) {
    int b = m->batch, f = m->shape.ffn / m->world, dtype = 7, ld = m->fuse_gu ? 2 * f : f;
    /* C6 fused gate|up: rows of gu_out are [gate (f) | up (f)], so both inputs are strided by 2f. */
    CUdeviceptr gate = m->fuse_gu ? m->gu_out : m->gate, up = m->fuse_gu ? m->gu_out + (size_t)f * 2 : m->up;
    void *params[] = {&gate, &up, &m->gate, &b, &f, &ld, &dtype};
    unsigned gx, gy;
    rt_xf_ew_grid(c.st, b, f, &gx, &gy);
    return rt_xf_launch(c.st, XF_FN_SWIGLU_FWD, gx, gy, 128, 1, 0, params, "Llama-3 SwiGLU",
                        c.code, c.message, c.capacity);
}

static bool rt_llama3_paged(RtLlama3Call c, RtLlama3Model *m, RtLlama3Layer *layer,
                            int q, int kv, int d) {
    /* S12 / kv-quant workspaces and JIT modules must stay live as long as our captures: the engine uses private states
     * (the public dispatchers can resize their own workspaces independently). W5: bf16, int8 or fp8 pools. */
    return rt_l3t_paged(c, m, layer, q, kv, d);
}

static bool rt_llama3_compute(RtLlama3Call c, RtLlama3Model *m, int i, int phase) {
    RtLlama3Layer *layer = &m->layer[i];
    const RtLlama3Matrix *w = layer->weight;
    if (phase == L3_FFN) {
        if (!rt_llama3_norm(c, m, m->x, m->attn, layer->norm[L3_FFN], m->resid)) return false;
        bool up = m->fuse_gu ? rt_llama3_linear(c, m, &layer->gu, m->normed, m->gu_out)
                             : rt_llama3_linear(c, m, &w[L3_GATE], m->normed, m->gate) &&
                               rt_llama3_linear(c, m, &w[L3_UP], m->normed, m->up);
        return up && rt_llama3_swiglu(c, m) &&
               (m->pp ? rt_l3pp_rowpar(c, m, i, L3_DOWN, m->gate, m->down) /* W7 R2: TP shards + rank-order sum */
                      : rt_llama3_linear(c, m, &w[L3_DOWN], m->gate, m->down));
    }
    int q = m->shape.heads / m->world, kv = m->shape.kv / m->world, d = m->shape.dh;
    bool first = i == 0 && m->layer0 == 0; /* W7 R2: a later pp stage starts from the received residual pair */
    if (!rt_llama3_norm(c, m, first ? m->x : m->resid, first ? 0 : m->down,
                        layer->norm[L3_ATTN], first ? 0 : m->x)) return false;
    /* C6 fused QKV: q and k heads are adjacent in every fused row (same positions and tables), so ONE in-place RoPE
     * over q + kv heads with the fused row stride replaces the two launches; v follows unrotated. B > 1 then splits
     * the rows into the contiguous q / k / v the paged attention reads (B = 1 aliases them). */
    bool proj = m->fuse_qkv
        ? rt_llama3_linear(c, m, &layer->qkv, m->normed, m->qkv_out) &&
          rt_llama3_rope(c, m, m->qkv_out, q + kv, (q + 2 * kv) * d) &&
          (m->qkv_alias || rt_llama3_qkv_split(c.st, &m->kernels, m->qkv_out, m->q.dev_ptr, m->k.dev_ptr,
                                               m->v.dev_ptr, (unsigned)m->batch, (unsigned)(q * d),
                                               (unsigned)(kv * d), c.code, c.message, c.capacity))
        : rt_llama3_linear(c, m, &w[L3_Q], m->normed, m->q.dev_ptr) &&
          rt_llama3_linear(c, m, &w[L3_K], m->normed, m->k.dev_ptr) &&
          rt_llama3_linear(c, m, &w[L3_V], m->normed, m->v.dev_ptr) &&
          rt_llama3_rope(c, m, m->q.dev_ptr, q, 0) &&
          rt_llama3_rope(c, m, m->k.dev_ptr, kv, 0);
    return proj &&
           rt_llama3_paged(c, m, layer, q, kv, d) &&
           (m->pp ? rt_l3pp_rowpar(c, m, i, L3_O, m->attention.dev_ptr, m->attn)
                  : rt_llama3_linear(c, m, &w[L3_O], m->attention.dev_ptr, m->attn));
}

static bool rt_llama3_metadata_step(RtLlama3Call c, RtLlama3Model *m, unsigned step) {
    if (m->spec) return rt_l3t_spec_metadata(c, m); /* W5: from the (last) broadcast record */
    return rt_llama3_metadata(c.st, &m->kernels, m->pos, m->lengths.dev_ptr, m->slots.dev_ptr,
                              step, (unsigned)m->batch, (unsigned)m->blocks * RT_PA_BLOCK,
                              c.code, c.message, c.capacity);
}

static bool rt_llama3_capture(RtLlama3Call c, RtLlama3Model *m, int i, int phase) {
    CudaApi *cu = &c.st->cu;
    CUgraph graph = NULL;
    CUstream cap_s = cu->stream;
    if (!rt_llama3_cuda(c, cu->cuStreamBeginCapture_v2(cap_s, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL),
                        "graph capture")) return false;
    cu->is_capturing = true;
    cu->cap_origin_stream = cap_s;
    cu->cap_origin_sid = rt_streams_get_active_sid(c.st);
    bool ok = rt_llama3_compute(c, m, i, phase);
    CUresult result = cu->cuStreamEndCapture(cap_s, &graph);
    bool unjoined_clean = false;
    if (!rt_cgraph_confirm_capture_ended(c.st, cap_s, result, &unjoined_clean)) {
        if (graph) (void)cu->cuGraphDestroy(graph);
        c.st->poisoned = true;
        cu->capture_stuck = true;
        return rt_llama3_error(c, "ERR_SESSION_POISONED", "graph end capture failed without confirmed exit");
    }
    cu->is_capturing = false;
    cu->capture_stuck = false;
    cu->cap_origin_stream = NULL;
    cu->cap_origin_sid = 0;
    if (ok) ok = rt_llama3_cuda(c, result, "graph end capture");
    if (ok) ok = rt_llama3_cuda(c, cu->cuGraphInstantiateWithFlags(&m->layer[i].compute[phase], graph, 0),
                                "graph instantiate");
    if (graph) (void)cu->cuGraphDestroy(graph);
    if (ok) m->graph_count++;
    return ok;
}

/* C5: one bf16 sum all-reduce of the whole-step graph, in place, through the verified capture path. */
static bool rt_llama3_capture_ar(RtLlama3Call c, RtLlama3Model *m, int64_t *seq, CUdeviceptr buf, size_t count) {
    return rt_dist_graph_capture_allreduce_ptr(c.st, m->pg_id, (*seq)++, 0, buf, buf, (int64_t)count, DT_BF16,
                                               c.code, c.message, c.capacity);
}

/* C5: everything of one decode step after the metadata: embedding, the layers, head, logits and argmax. With comm the
 * collectives are captured into the open step graph; without, it is the compute-only control (tokens = ctl_tokens). */
static bool rt_llama3_step_body(RtLlama3Call c, RtLlama3Model *m, bool comm, RtSlot *logits, RtSlot *tokens) {
    unsigned local_vocab = (unsigned)m->shape.vocab / m->world;
    size_t width = (size_t)m->batch * m->shape.dim;
    int64_t seq = 0;
    if (!rt_llama3_embed(c.st, &m->kernels, m->x, m->embed.words, m->embed.scales, m->tokens.dev_ptr,
                         (unsigned)m->batch, (unsigned)m->shape.dim, local_vocab,
                         (unsigned)m->rank * local_vocab, c.code, c.message, c.capacity) ||
        (comm && !rt_llama3_capture_ar(c, m, &seq, m->x, width))) return false;
    if (comm && m->micro) {
        if (!rt_l3ov_layers(c, m, &seq)) return false; /* W7 R2: two-half compute / all-reduce ping-pong */
    } else {
        for (int i = 0; i < m->shape.layers; i++) {
            for (int phase = 0; phase < L3_PHASES; phase++) {
                if (!rt_llama3_compute(c, m, i, phase) ||
                    (comm && !rt_llama3_capture_ar(c, m, &seq, phase == L3_ATTN ? m->attn : m->down, width)))
                    return false;
            }
        }
    }
    if (m->local_am) { /* W7: sharded argmax records + one tiny all-reduce (rt_cuda_llama3_argmax.h) */
        size_t rec = (size_t)m->world * (size_t)m->batch * 4u;
        return rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0) &&
               rt_llama3_linear(c, m, &m->head, m->normed, m->local_logits) &&
               rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(m->am_rec, 0u, rec, c.st->cu.stream), "argmax record zero") &&
               rt_llama3_cuda(c, rt_l3am_shard(c.st, m->local_logits, m->am_rec, (unsigned)m->batch, local_vocab,
                                               (unsigned)m->rank, (unsigned)m->rank * local_vocab), "sharded argmax") &&
               (!comm || rt_dist_graph_capture_allreduce_ptr(c.st, m->pg_id, seq++, 0, m->am_rec, m->am_rec, (int64_t)rec,
                                                            DT_F32, c.code, c.message, c.capacity)) &&
               rt_llama3_cuda(c, rt_l3am_merge(c.st, m->am_rec, tokens->dev_ptr, (unsigned)m->batch, (unsigned)m->world),
                              "argmax merge");
    }
    /* Wave 6: when the whole [W][B][V / W] logits buffer fits the group's host channel (agreed state: channel ready and
     * the agreed threshold), the vocabulary all-gather is captured as an all-reduce of a zeroed buffer holding this
     * rank's shard at its all-gather offset: x + 0 is exact, so the result equals the all-gather bit for bit, and it
     * takes the host one-/two-shot path instead of an NCCL all-gather (8x A100, B = 1: 818 us socket all-gather). */
    size_t shard = (size_t)m->batch * local_vocab;
    RtDistGroup *gpg = comm ? rt_dist_get_group(m->pg_id, c.code, c.message, c.capacity) : NULL;
    if (comm && !gpg) return false;
    bool ar_gather = gpg && rt_os_eligible(gpg, shard * (size_t)m->world * 2u, (int)DT_BF16, 0, m->gathered, m->gathered);
    CUdeviceptr head_out = ar_gather ? m->gathered + (CUdeviceptr)((size_t)m->rank * shard * 2u) : m->local_logits;
    return rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0) &&
           (!ar_gather || rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(m->gathered, 0, shard * (size_t)m->world,
                                                                     c.st->cu.stream), "logits gather zero")) &&
           rt_llama3_linear(c, m, &m->head, m->normed, head_out) &&
           (!comm || (ar_gather ? rt_dist_graph_capture_allreduce_ptr(c.st, m->pg_id, seq++, 0, m->gathered, m->gathered,
                                                                     (int64_t)(shard * (size_t)m->world), DT_BF16,
                                                                     c.code, c.message, c.capacity)
                                : rt_dist_graph_capture_allgather_ptr(c.st, m->pg_id, seq++, m->local_logits, m->gathered,
                                                                     (int64_t)shard, DT_BF16, c.code, c.message,
                                                                     c.capacity))) &&
           rt_llama3_transpose_logits(c.st, &m->kernels, logits->dev_ptr, m->gathered, (unsigned)m->world,
                                       (unsigned)m->batch, local_vocab, c.code, c.message, c.capacity) &&
           rt_sampling_argmax(c.st, logits, tokens, m->batch, m->shape.vocab, c.code, c.message, c.capacity);
}

/* Resolves every lazy module and workspace a capture uses (S12 paged attention, S14 sampling, transformer, W4T)
 * by running each captured operation once eagerly. The argmax writes ctl_tokens, never the decode ids. */
static bool rt_llama3_warmup(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    RtSlot *logits = rt_lookup_handle(c.st, m->logits_handle);
    if (!logits) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 logits buffer missing");
    unsigned local_vocab = (unsigned)m->shape.vocab / m->world;
    return rt_llama3_cuda(c, cu->cuMemsetD16Async(m->x, 0, (size_t)m->batch * m->shape.dim, cu->stream),
                          "activation initialization") &&
           rt_llama3_metadata_step(c, m, 0) &&
           rt_llama3_compute(c, m, 0, L3_ATTN) &&
           rt_llama3_compute(c, m, 0, L3_FFN) &&
           rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0) &&
           rt_llama3_linear(c, m, &m->head, m->normed, m->local_logits) &&
           rt_llama3_transpose_logits(c.st, &m->kernels, logits->dev_ptr, m->gathered, (unsigned)m->world,
                                       (unsigned)m->batch, local_vocab, c.code, c.message, c.capacity) &&
           rt_sampling_argmax(c.st, logits, &m->ctl_tokens, m->batch, m->shape.vocab, c.code, c.message, c.capacity) &&
           rt_llama3_cuda(c, rt_cuda_sync(c.st), "graph warmup");
}

/* C5: the rank-local compute-only control (the step body without collectives), timed once per INIT / RESET to split
 * the step graph's GPU span into compute and communication. It writes the KV slot of the step it runs at, which the
 * real decode step rewrites before any attention reads it, and ctl_tokens instead of the decode ids. */
static bool rt_llama3_capture_control(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    RtSlot *logits = rt_lookup_handle(c.st, m->logits_handle);
    if (!logits) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 logits buffer missing");
    CUgraph graph = NULL;
    CUstream cap_s = cu->stream;
    if (!rt_llama3_cuda(c, cu->cuStreamBeginCapture_v2(cap_s, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL),
                        "control capture")) return false;
    cu->is_capturing = true;
    cu->cap_origin_stream = cap_s;
    cu->cap_origin_sid = rt_streams_get_active_sid(c.st);
    bool ok = rt_llama3_step_body(c, m, false, logits, &m->ctl_tokens);
    CUresult result = cu->cuStreamEndCapture(cap_s, &graph);
    bool unjoined_clean = false;
    if (!rt_cgraph_confirm_capture_ended(c.st, cap_s, result, &unjoined_clean)) {
        if (graph) (void)cu->cuGraphDestroy(graph);
        c.st->poisoned = true;
        cu->capture_stuck = true;
        return rt_llama3_error(c, "ERR_SESSION_POISONED", "control end capture failed without confirmed exit");
    }
    cu->is_capturing = false;
    cu->capture_stuck = false;
    cu->cap_origin_stream = NULL;
    cu->cap_origin_sid = 0;
    if (ok) ok = rt_llama3_cuda(c, result, "control end capture");
    if (ok) ok = rt_llama3_cuda(c, cu->cuGraphInstantiateWithFlags(&m->control, graph, 0), "control instantiate");
    if (graph) (void)cu->cuGraphDestroy(graph);
    for (int e = 0; ok && e < 2; e++)
        ok = rt_llama3_cuda(c, cu->cuEventCreate(&m->control_ev[e], 0), "control event creation");
    return ok;
}

/* C5: KEY's value in an NCCL config file, parsed like NCCL's setEnvFile: "KEY=VALUE" lines, '#' comment lines, the
 * value runs to the end of the line. Returns true if the file sets KEY. */
static bool rt_llama3_conf_value(const char *path, const char *key, char *val, size_t vsz) {
    if (!path || !path[0] || !key || !val || vsz == 0) return false;
    char line[1024];
    size_t kl = strlen(key);
    if (kl == 0 || kl >= sizeof(line) - 1) return false;
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return false;
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode)) {
        close(fd);
        return false;
    }
    FILE *f = fdopen(fd, "r");
    if (!f) {
        close(fd);
        return false;
    }
    bool found = false;
    while (!found && fgets(line, sizeof(line), f)) {
        size_t ll = strlen(line);
        bool full = (ll > 0 && line[ll - 1] == '\n') || feof(f);
        if (line[0] != '#' && ll > kl && strncmp(line, key, kl) == 0 && line[kl] == '=') {
            const char *v = line + kl + 1;
            size_t n = ll - (kl + 1);
            if (n >= vsz) n = vsz - 1;
            if (n > 0) memcpy(val, v, n);
            val[n] = '\0';
            while (n > 0 && (val[n - 1] == '\n' || val[n - 1] == '\r')) val[--n] = '\0';
            found = true;
            break;
        }
        while (!full) {
            int ch = fgetc(f);
            if (ch == '\n' || ch == EOF) full = true;
        }
    }
    fclose(f);
    return found;
}

/* C5: is NCCL's shared-memory transport disabled for this process, resolved the way NCCL resolves NCCL_SHM_DISABLE: the
 * environment wins (NCCL loads its config files with setenv(..., 0), so after its init the environment also carries a
 * file's value), then NCCL_CONF_FILE (newer NCCL releases), ~/.nccl.conf (home from getpwuid, as NCCL), /etc/nccl.conf;
 * the first that sets the key decides; unset = SHM enabled (NCCL's default 0). *src names the deciding source. */
static bool rt_llama3_nccl_shm_off(char *src, size_t srcsz) {
    char val[256] = {0}, home[PATH_MAX];
    const char *e = getenv("NCCL_SHM_DISABLE");
    const char *from = NULL;
    if (e) {
        snprintf(val, sizeof(val), "%s", e);
        from = "env";
    } else if (rt_llama3_conf_value(getenv("NCCL_CONF_FILE"), "NCCL_SHM_DISABLE", val, sizeof(val))) {
        from = "NCCL_CONF_FILE";
    } else {
        const struct passwd *pw = getpwuid(getuid());
        int hn = (pw && pw->pw_dir) ? snprintf(home, sizeof(home), "%s/.nccl.conf", pw->pw_dir) : -1;
        if (hn > 0 && (size_t)hn < sizeof(home) &&
            rt_llama3_conf_value(home, "NCCL_SHM_DISABLE", val, sizeof(val))) {
            from = "~/.nccl.conf";
        } else if (rt_llama3_conf_value("/etc/nccl.conf", "NCCL_SHM_DISABLE", val, sizeof(val))) {
            from = "/etc/nccl.conf";
        }
    }
    bool off = from && strtoll(val, NULL, 0) != 0;
    snprintf(src, srcsz, "%s", from ? from : "default");
    return off;
}

/* C5: the one-shot threshold this engine asks for on its group. Measured interleaved on this 4x A100 PCIe box (70B, 80
 * layers, ctx 512, 2 rounds): batch 8 (128 KiB all-reduces) one-shot vs captured NCCL 199.9 vs 189.0 tok/s on SHM and
 * 198.0 vs 75.3 on NET/Socket; batch 16 (256 KiB) wins on NET/Socket (213.3 vs 112.7) but loses on SHM (215.4 vs 226.4).
 * So (C5): ALIEN_ML_LLAMA3_ONESHOT_BYTES when set (0 = leave the group default); else 262144 when NCCL's SHM transport
 * is disabled (NCCL_SHM_DISABLE != 0 from the environment or NCCL's config files: NET/Socket on this PCIe box), else
 * 131072. W5: 1 MiB on both, see the return. Assumes no NVLink: on a P2P / NVLink box NCCL is fast, so set the knob
 * there. Only applied while the group has no configured
 * threshold and no channel yet (rt_os_engine_default), and agreed as the minimum over ranks like DIST_ONESHOT, so an
 * asymmetric detection stays consistent. *why: the reason reported in INFO llama3_oneshot_reason. */
static int64_t rt_llama3_oneshot_bytes(int world, char *why, size_t whysz) {
    const char *e = getenv("ALIEN_ML_LLAMA3_ONESHOT_BYTES");
    if (e && *e) {
        char *end = NULL;
        long long v = strtoll(e, &end, 10);
        if (end && *end == '\0' && v >= 0) {
            snprintf(why, whysz, "ALIEN_ML_LLAMA3_ONESHOT_BYTES");
            return (int64_t)v;
        }
    }
    char src[32];
    bool off = rt_llama3_nccl_shm_off(src, sizeof(src));
    if (world >= 8 || off) {
        /* Wave 6: with the two-shot kernel every TP all-reduce up to 1 MiB (batch 64 x 8192 bf16) takes the host
         * channel at TP = 8, and at any TP when NCCL runs over sockets: one-shot below the two-shot crossover, two-shot
         * above it (8x A100 PCIe, graph-captured, us per collective: 8 ranks 1 MiB 484 two-shot vs 1221 socket NCCL,
         * 64 KiB 52 vs 450; 4 ranks 1 MiB 397 vs 630, 256 KiB 115 vs 417). */
        snprintf(why, whysz, "twoshot_1mib,tp%d,nccl_shm_%s(%s)", world, off ? "off" : "on", src);
        return 1048576;
    }
    snprintf(why, whysz, "nccl_shm_%s(%s)", off ? "off" : "on", src);
    /* W5: 1 MiB (batch 64) on both transports: the two-shot kernel covers 32 KiB .. 1 MiB on the host channel and beats
     * NCCL SHM too (real 70B, B = 16: 478.6 vs 418.7 tok/s with NCCL_SHM_DISABLE=0). */
    return 1048576;
}

/* C5: ALIEN_ML_DIST_REJECT_TOGETHER=0 (C1 behavior, like dist_end_collective / rt_dist_graph_join_pending): a local
 * rejection returns without joining the pending exchange. */
static bool rt_llama3_reject_together(void) {
    const char *e = getenv("ALIEN_ML_DIST_REJECT_TOGETHER");
    return !(e && strcmp(e, "0") == 0);
}

static bool rt_llama3_step_env(void) {
    const char *e = getenv("ALIEN_ML_LLAMA3_STEP_GRAPH");
    return !(e && strcmp(e, "0") == 0);
}

/* C5 INIT agreement (collective, one verified exchange on the model's group, every graph mode): every rank posts
 * whether it can and wants to run the whole-step graph (meta1, gathered) plus a hash of the static model signature and
 * the graph mode (meta3: a rank given another shape, batch, capacity, weights or mode fails the group together with
 * ERR_DIST_SCHEDULE_MISMATCH). Before posting, a rank that wants the step graph opts its group in to graph-captured
 * collectives (as DIST_GRAPH_ENABLE pg 1 would, unless the group was explicitly opted out) and asks for its one-shot
 * threshold, so this same exchange negotiates fx_graph_ok and, at its end, sets up the C4 one-shot channel collectively
 * (rt_os_after_exchange): the channel is ready (or agreed off) on every rank before the step graph is captured. A rank
 * whose INIT already failed locally (m may be NULL) joins poisoned, so every rank fails together and the group stays
 * healthy. *step = every rank wants it and the group agreed on graph collectives: identical everywhere. */
static bool rt_llama3_agree(RtLlama3Call c, RtLlama3Model *m, RtDistGroup *pg, int graphs, bool local_ok, bool want,
                            bool *step) {
    *step = false;
    if (c.st->cu.is_capturing || c.st->cu.capture_stuck) {
        if (pg && pg->pg_id >= 0 && pg->pg_id < RT_MAX_DIST_GROUPS) {
            rt_dist_graph_abort_pg_stuck(pg->pg_id, g_dist_close_gen[pg->pg_id]);
        }
        return false;
    }
    if (local_ok && want && m) {
        if (pg->graph_req == 0) pg->graph_req = 1;
        char why[64];
        m->oneshot_req = rt_llama3_oneshot_bytes(m->world, why, sizeof(why));
        bool applied = rt_os_engine_default(c.st, pg, m->oneshot_req);
        snprintf(m->oneshot_reason, sizeof(m->oneshot_reason), "%s%s", why,
                 applied ? "" : (m->oneshot_req > 0 ? ",group_configured_or_channel_exists" : ",group_default"));
    }
    int64_t wants[RT_DIST_MAX_WORLD] = {0};
    uint64_t sig = ((m ? m->input_signature : 0) ^ (uint64_t)(graphs + 1)) * UINT64_C(1099511628211);
    sig ^= sig >> 31;
    DistPreflight pf = {pg->pg_id, local_ok ? RT_LLAMA3_OP_AGREE : -1, 0, (local_ok && want) ? 1 : 0, -1,
                        (int32_t)(sig & 0x7fffffff)};
    if (!local_ok && !rt_llama3_reject_together()) return false;
    char ec[64] = {0}, eb[256] = {0};
    bool ok = dist_nccl_preflight(c.st, pg, &pf, false, wants, ec, eb, sizeof(eb));
    if (!local_ok) return false; /* keep this rank's own error */
    if (!ok) {
        strcpy(c.code, ec[0] ? ec : "ERR_INTERNAL");
        snprintf(c.message, c.capacity, "Llama-3 INIT agreement on pg %d: %s", pg->pg_id, eb);
        return false;
    }
    bool all = true;
    for (int j = 0; j < pg->world_size; j++) all = all && wants[j] == 1;
    *step = graphs == 1 && all && pg->fx_graph_ok == 1u;
    if (m && graphs == 1)
        snprintf(m->mode_reason, sizeof(m->mode_reason), "%s",
                 *step ? "step_graph" : (!all ? "a_rank_opted_out" : "graph_collectives_not_negotiated"));
    return true;
}

/* C5 INIT commit (collective, every graph mode): the local work after the agreement (per-layer captures, memory
 * accounting) can still fail on one rank; this final exchange (op 72, poisoned on a local failure) makes INIT
 * all-or-nothing, so no rank keeps a model whose peers closed theirs. */
static bool rt_llama3_commit(RtLlama3Call c, RtDistGroup *pg, bool local_ok) {
    if (c.st->cu.is_capturing || c.st->cu.capture_stuck) {
        if (pg && pg->pg_id >= 0 && pg->pg_id < RT_MAX_DIST_GROUPS) {
            rt_dist_graph_abort_pg_stuck(pg->pg_id, g_dist_close_gen[pg->pg_id]);
        }
        return false;
    }
    DistPreflight pf = {pg->pg_id, local_ok ? RT_LLAMA3_OP_COMMIT : -1, 0, 0, -1, 0};
    if (!local_ok && !rt_llama3_reject_together()) return false;
    char ec[64] = {0}, eb[256] = {0};
    bool ok = dist_nccl_preflight(c.st, pg, &pf, true, NULL, ec, eb, sizeof(eb));
    if (!local_ok) return false;
    if (!ok) {
        strcpy(c.code, ec[0] ? ec : "ERR_INTERNAL");
        snprintf(c.message, c.capacity, "Llama-3 INIT commit on pg %d: %s", pg->pg_id, eb);
    }
    return ok;
}

/* C5: captures the whole-step graph through the daemon's own graph path (CGRAPH_BEGIN <pg> semantics: declared
 * verification group = the model's group). Collective: CGRAPH_END verifies the capture hash on every rank. Every local
 * failure after the declaration still joins that verification poisoned (rt_cgraph_abort_capture + rt_cgraph_end, or
 * the pending rejection of a failed begin), so the peers fail together. */
static bool rt_llama3_capture_step(RtLlama3Call c, RtLlama3Model *m) {
    RtState *st = c.st;
    char tc[64] = {0}, tb[512] = {0};
    /* Every module and workspace the capture uses was resolved by INIT (W4T, transformer, Llama-3 kernels) and
     * rt_llama3_warmup (paged attention, sampling); the CGRAPH_BEGIN dispatcher's other pre-capture hooks (interact-BMM,
     * the multi pack kernel) serve operations the engine never captures. */
    if (!rt_cgraph_begin_decl(st, m->pg_id, c.code, c.message, c.capacity)) {
        (void)rt_cgraph_end(st, tc, tb, sizeof(tb)); /* joins the peers' CGRAPH_END verification poisoned */
        return false;
    }
    RtSlot *logits = rt_lookup_handle(st, m->logits_handle);
    bool ok = logits != NULL &&
              (m->spec ? rt_l3t_spec_prologue(c, m)
                       : rt_llama3_metadata_dev(st, &m->kernels, m->pos, m->lengths.dev_ptr, m->slots.dev_ptr, m->dstep,
                                                (unsigned)m->batch, (unsigned)m->blocks * RT_PA_BLOCK,
                                                c.code, c.message, c.capacity)) &&
              rt_llama3_step_body(c, m, true, logits, m->spec ? &m->spec_out : &m->tokens);
    if (!ok) {
        if (!logits) rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 logits buffer missing");
        (void)rt_cgraph_abort_capture(st);
        (void)rt_cgraph_end(st, tc, tb, sizeof(tb));
        return false;
    }
    int rpc = rt_cgraph_end(st, c.code, c.message, c.capacity);
    if (rpc < 0) return false;
    int gid = rt_cgraph_lookup(st, rpc);
    if (!gid) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 step graph vanished after capture");
    st->cgraphs[gid].engine_owned = true;
    m->step_graph = rpc;
    m->graph_count = 1;
    return true;
}

/* Timing events of the per-layer path (also used by eager mode). */
static bool rt_llama3_events(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    for (int j = 0; j < m->shape.layers * L3_PHASES + 3; j++)
        for (int e = 0; e < 2; e++)
            if (!rt_llama3_cuda(c, cu->cuEventCreate(&m->timing[j][e], 0), "timing event creation"))
                return false;
    return true;
}

/* Graph setup after the INIT agreement (every rank agreed and succeeded so far). Returns false with the error set;
 * *collective = the failure was already seen by every rank (the step capture's CGRAPH_END verification), so the INIT
 * commit must not run. */
static bool rt_llama3_graphs(RtLlama3Call c, RtLlama3Model *m, int graphs, bool step, bool *collective) {
    *collective = false;
    /* W5: the verify record is broadcast inside the step graph; step is agreed, so every rank fails here together. */
    if (m->spec && !step && !m->pp)
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 spec mode requires the whole-step graph");
    if (m->micro && !step) return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 mb=2 requires the whole-step graph");
    if (graphs == 0) {
        m->mode = L3_MODE_EAGER;
        snprintf(m->mode_reason, sizeof(m->mode_reason), "eager");
        return true;
    }
    if (graphs == 2) snprintf(m->mode_reason, sizeof(m->mode_reason), "layer_graphs_requested");
    if (step) {
        m->mode = L3_MODE_STEP;
        *collective = true; /* every failure of the step capture fails CGRAPH_END's verification on every rank */
        return rt_llama3_capture_step(c, m);
    }
    if (m->control) {
        (void)c.st->cu.cuGraphExecDestroy(m->control);
        m->control = NULL;
    }
    m->mode = L3_MODE_LAYER;
    for (int i = 0; i < m->shape.layers; i++)
        for (int p = 0; p < L3_PHASES; p++)
            if (!rt_llama3_capture(c, m, i, p)) return false;
    return true;
}

static bool rt_llama3_collective(RtLlama3Call c, RtDistGroup *pg, int kind,
                                 CUdeviceptr in, CUdeviceptr out, size_t count) {
    return rt_dist_nccl_launch_on_stream(pg, kind, (const void *)(uintptr_t)in, (void *)(uintptr_t)out,
                                         count, ncclBfloat16, ncclSum, 0, c.st->cu.stream,
                                         c.code, c.message, c.capacity);
}

static bool rt_llama3_timed_collective(RtLlama3Call c, RtDistGroup *pg, int kind,
                                       CUdeviceptr in, CUdeviceptr out, size_t count, CUevent stamp[2]) {
    CudaApi *cu = &c.st->cu;
    return rt_llama3_cuda(c, cu->cuEventRecord(stamp[0], cu->stream), "collective start event") &&
           rt_llama3_collective(c, pg, kind, in, out, count) &&
           rt_llama3_cuda(c, cu->cuEventRecord(stamp[1], cu->stream), "collective end event");
}

static bool rt_llama3_forward(RtLlama3Call c, RtLlama3Model *m, RtDistGroup *pg, RtSlot *logits) {
    CudaApi *cu = &c.st->cu;
    unsigned local_vocab = (unsigned)m->shape.vocab / m->world;
    size_t width = (size_t)m->batch * m->shape.dim;
    int edge = m->shape.layers * L3_PHASES;
    CUevent *span = m->timing[edge + 2];
    if (!rt_llama3_cuda(c, cu->cuEventRecord(span[0], cu->stream), "step start event") ||
        !rt_llama3_metadata_step(c, m, (unsigned)m->step) ||
        !rt_llama3_embed(c.st, &m->kernels, m->x, m->embed.words, m->embed.scales, m->tokens.dev_ptr,
                         (unsigned)m->batch, (unsigned)m->shape.dim, local_vocab,
                         (unsigned)m->rank * local_vocab, c.code, c.message, c.capacity) ||
        !rt_llama3_timed_collective(c, pg, 1, m->x, m->x, width, m->timing[edge])) return false;
    for (int i = 0; i < m->shape.layers; i++) {
        for (int phase = 0; phase < L3_PHASES; phase++) {
            if (m->use_graphs) {
                if (!rt_llama3_cuda(c, cu->cuGraphLaunch(m->layer[i].compute[phase], cu->stream),
                                    "compute graph launch")) return false;
            } else if (!rt_llama3_compute(c, m, i, phase)) return false;
            CUdeviceptr partial = phase == L3_ATTN ? m->attn : m->down;
            CUevent *stamp = m->timing[i * L3_PHASES + phase];
            if (!rt_llama3_timed_collective(c, pg, 1, partial, partial, width, stamp)) return false;
        }
    }
    return rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0) &&
           rt_llama3_linear(c, m, &m->head, m->normed, m->local_logits) &&
           rt_llama3_timed_collective(c, pg, 2, m->local_logits, m->gathered,
                                      (size_t)m->batch * local_vocab, m->timing[edge + 1]) &&
           rt_llama3_transpose_logits(c.st, &m->kernels, logits->dev_ptr, m->gathered, (unsigned)m->world,
                                       (unsigned)m->batch, local_vocab, c.code, c.message, c.capacity) &&
           rt_sampling_argmax(c.st, logits, &m->tokens, m->batch, m->shape.vocab, c.code, c.message, c.capacity) &&
           rt_llama3_cuda(c, cu->cuEventRecord(span[1], cu->stream), "step end event");
}

static uint64_t rt_llama3_time_us(void) {
    struct timespec t;
    (void)clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint64_t)t.tv_sec * 1000000u + (uint64_t)t.tv_nsec / 1000u;
}

static bool rt_llama3_control_env(void) {
    const char *e = getenv("ALIEN_ML_LLAMA3_CONTROL");
    return !(e && strcmp(e, "0") == 0);
}

/* C5: times the compute-only control at the current step (rank-local, before the run's preflight). One untimed
 * launch first: a single cold launch after the idle RESET reads up to ~15% high (GPU clocks), the second matches the
 * per-layer path's steady-state compute. */
static bool rt_llama3_run_control(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    float ms = 0.0f;
    if (!rt_llama3_metadata_step(c, m, (unsigned)m->step) ||
        !rt_llama3_cuda(c, cu->cuGraphLaunch(m->control, cu->stream), "control warm launch") ||
        !rt_llama3_cuda(c, cu->cuEventRecord(m->control_ev[0], cu->stream), "control start event") ||
        !rt_llama3_cuda(c, cu->cuGraphLaunch(m->control, cu->stream), "control graph launch") ||
        !rt_llama3_cuda(c, cu->cuEventRecord(m->control_ev[1], cu->stream), "control end event") ||
        !rt_llama3_cuda(c, rt_cuda_sync(c.st), "control sync") ||
        !rt_llama3_cuda(c, cu->cuEventElapsedTime(&ms, m->control_ev[0], m->control_ev[1]), "control interval"))
        return false;
    m->control_ms = ms;
    m->control_due = false;
    return true;
}

/* C5: LLAMA3_RUN steps on the whole-step graph: the device step is set, then ONE rt_dist_graph_run with repeat = steps
 * (one verified header exchange, then each replay launched and waited with the C3 / C4 bounded wait, final one-shot
 * barrier per replay). A local failure before the header joins it poisoned. On a failed replay rt_dist_graph_run has
 * already aborted (and drains) what it must; nothing else is aborted here. */
static bool rt_llama3_run_step(RtLlama3Call c, RtLlama3Model *m, int steps, uint64_t *elapsed) {
    RtState *st = c.st;
    int gid = rt_cgraph_lookup(st, m->step_graph);
    if (!gid || !st->cgraphs[gid].exec || !rt_dist_graph_has(gid))
        return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 step graph missing");
    uint64_t start = rt_llama3_time_us();
    st->last_batch_ms = 0.0;
    if (!rt_llama3_cuda(c, st->cu.cuMemsetD32Async(m->dstep, (unsigned)m->step, 1, st->cu.stream), "device step upload")) {
        char lc[64], lb[256];
        snprintf(lc, sizeof(lc), "%s", c.code);
        snprintf(lb, sizeof(lb), "%s", c.message);
        (void)rt_dist_graph_run(st, gid, steps, false, lc, lb, c.code, c.message, c.capacity);
        return false;
    }
    st->cgraphs[gid].last_run = ++st->cgraph_clock;
    if (!rt_dist_graph_run(st, gid, steps, true, NULL, NULL, c.code, c.message, c.capacity)) return false;
    *elapsed = rt_llama3_time_us() - start;
    m->step_replays += (uint64_t)steps;
    m->gpu_ms = st->last_batch_ms * steps;
    if (m->control && m->control_ms > 0.0) {
        /* Compute-only share from the control; everything else in the step span is communication (1 + 2 x layers
         * all-reduces, the logits all-gather, the final barrier) or inter-replay idle time. */
        double compute = fmin(m->gpu_ms, m->control_ms * steps);
        m->allreduce_ms = m->gpu_ms - compute;
    }
    return true;
}

static bool rt_llama3_run(RtLlama3Call c, RtLlama3Model *m, int steps, char *reply, size_t size) {
    RtSlot *logits = rt_lookup_handle(c.st, m->logits_handle);
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, c.code, c.message, c.capacity);
    if (!pg) return false;
    /* C5: a local rejection joins the run's preflight poisoned (peers fail together, the group stays healthy)
     * instead of leaving the peers to time out in it. */
    char lc[64] = {0}, lb[256] = {0};
    if (!pg->is_nccl || pg->rank != m->rank || pg->world_size != m->world)
        /* The id now names another group (re-created): no exchange on it, it is not the model's group. */
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 process group changed");
    if (!logits || !m->ready || m->step + steps > m->capacity) {
        strcpy(lc, "ERR_INVALID_ARG");
        snprintf(lb, sizeof(lb), "Llama-3 session not ready or context capacity exceeded");
    } else if (m->mode == L3_MODE_STEP) {
        int gid = rt_cgraph_lookup(c.st, m->step_graph);
        char gc[64] = {0}, gb[256] = {0};
        if (!gid || !c.st->cgraphs[gid].exec || !rt_dist_graph_has(gid) || !rt_dg_group(gid, gc, gb, sizeof(gb)) ||
            !rt_dg_used_live(gid, gc, gb, sizeof(gb)) ||
            !rt_sk_cgraph_validate(c.st, &c.st->cgraphs[gid], gc, gb, sizeof(gb))) {
            strcpy(lc, gc[0] ? gc : "ERR_INTERNAL");
            snprintf(lb, sizeof(lb), "Llama-3 step graph unusable (close and re-open the model): %.180s",
                     gb[0] ? gb : "graph missing");
        } else if (m->control && m->control_due && rt_llama3_control_env()) {
            /* A profiling aid only: a failed control never fails the run (scratch error buffers); the profile then
             * reports the whole span as GPU time with no communication split, and the control is not retried. */
            char tc[64] = {0}, tb[256] = {0};
            RtLlama3Call t = {c.st, tc, tb, sizeof(tb)};
            if (!rt_llama3_run_control(t, m)) {
                m->control_due = false;
                m->control_ms = 0.0;
            }
        }
    }
    /* The embedding is a SUM of disjoint vocabulary shards. If ranks receive
     * different prompt IDs the reduction can blend unrelated rows. Check the
     * logical input and static shape together before posting any model work. */
    uint64_t fingerprint = m->input_signature;
    for (int b = 0; b < m->batch; b++)
        fingerprint = (fingerprint ^ (uint32_t)m->input_tokens[b]) * UINT64_C(1099511628211);
    DistPreflight pf = {m->pg_id, lc[0] ? -1 : 70, (int64_t)m->next_run,
                        (int64_t)(fingerprint & INT64_MAX), steps, m->step};
    bool pre = (lc[0] && !rt_llama3_reject_together()) ||
               dist_nccl_preflight(c.st, pg, &pf, true, NULL, c.code, c.message, c.capacity);
    if (lc[0]) {
        strcpy(c.code, lc);
        snprintf(c.message, c.capacity, "%s", lb);
        return false;
    }
    if (!pre) return false;
    m->next_run++;

    m->allreduce_ms = 0;
    m->other_nccl_ms = 0;
    m->gpu_ms = 0;
    int reductions = m->shape.layers * L3_PHASES;
    uint64_t elapsed = 0;
    m->have_logits = false;
    if (m->mode == L3_MODE_STEP) {
        if (!rt_llama3_run_step(c, m, steps, &elapsed)) {
            m->ready = false;
            return false;
        }
        m->step += steps;
    } else {
        for (int i = 0; i < steps; i++) {
            uint64_t start = rt_llama3_time_us();
            if (!rt_llama3_forward(c, m, pg, logits) ||
                !dist_nccl_wait(c.st, pg, "Llama-3 decode", c.code, c.message, c.capacity)) goto failed;
            elapsed += rt_llama3_time_us() - start;
            m->step++;
            for (int j = 0; j < reductions + 3; j++) {
                float ms;
                if (!rt_llama3_cuda(c, c.st->cu.cuEventElapsedTime(&ms, m->timing[j][0], m->timing[j][1]),
                                    "timing interval")) goto failed;
                if (j < reductions) m->allreduce_ms += ms;
                else if (j < reductions + 2) m->other_nccl_ms += ms;
                else m->gpu_ms += ms;
            }
        }
    }

    int32_t tokens[LLAMA3_MAX_BATCH];
    if (!rt_llama3_cuda(c, c.st->cu.cuMemcpyDtoH_v2(tokens, m->tokens.dev_ptr, (size_t)m->batch * 4),
                        "token download") || !rt_llama3_peak(c, m)) goto failed;
    memcpy(m->input_tokens, tokens, (size_t)m->batch * sizeof(*tokens));
    int n = snprintf(reply, size, "%" PRIu64 " %.0f %zu %d", elapsed, m->allreduce_ms * 1000.0,
                     m->peak_vram, m->graph_count);
    for (int i = 0; i < m->batch && n >= 0 && (size_t)n < size; i++) {
        int k = snprintf(reply + n, size - (size_t)n, " %d", tokens[i]);
        n = k < 0 ? -1 : n + k;
    }
    if (n < 0 || (size_t)n >= size) {
        rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 reply overflow");
        goto failed;
    }
    m->have_logits = true;
    return true;

failed:
    m->ready = false;
    /* Per-layer / eager path: a failure may leave eager NCCL work a peer never matched. The step path's collectives
     * completed (or were aborted by rt_dist_graph_run) before a post-run failure: nothing is pending on the group. */
    if (m->mode != L3_MODE_STEP) rt_nccl_abort_comm(pg);
    return false;
}

static bool rt_llama3_input(RtLlama3Call c, RtLlama3Model *m, char **args) {
    int32_t tokens[LLAMA3_MAX_BATCH];
    for (int i = 0; i < m->batch; i++) {
        int t;
        if (!rt_xf_int(args[i], 0, m->shape.vocab - 1, &t))
            return rt_llama3_error(c, "ERR_INVALID_ARG", "input token outside vocabulary");
        tokens[i] = t;
    }
    size_t bytes = (size_t)m->batch * sizeof(*tokens);
    if (!rt_llama3_cuda(c, c.st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, tokens, bytes), "token upload"))
        return false;
    memcpy(m->input_tokens, tokens, bytes);
    return true;
}

static bool rt_llama3_reset(RtLlama3Call c, RtLlama3Model *m, int start, char **tokens) {
    if (!rt_llama3_input(c, m, tokens)) return false;
    m->ready = false;
    m->have_logits = false;
    if (start > 0) {
        /* Timed fixture only. A checkpoint prefill feeds real prompt IDs at step zero. */
        if (!rt_l3t_fixture_fill(c, m) || !rt_llama3_cuda(c, rt_cuda_sync(c.st), "fixture cache initialization"))
            return false;
    }
    m->step = start;
    m->ready = true;
    m->control_due = true; /* C5: re-time the compute-only control at the new history length */
    return true;
}

/* LLAMA3_INIT is collective on its group (C5): once the group resolves to a live TP = 2 / 4 / 8 NCCL group (Wave 6), every local rejection
 * or failure joins the agreement poisoned, the graph mode is part of the agreed record, and a final commit makes the
 * outcome identical on every rank. Only a capture in progress (no exchange may run) and an unusable group are refused
 * without joining. */
#include "rt_cuda_llama3_pp.h"

static bool rt_llama3_init(RtLlama3Call c, char **args, const char *opts) {
    int pg_id = -1, batch = 0, capacity = 0, graphs = 0;
    if (!rt_xf_int(args[1], 0, RT_MAX_DIST_GROUPS - 1, &pg_id))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 rank group");
    if (c.st->cu.is_capturing)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 requires no outer capture");
    RtDistGroup *pg = rt_dist_get_group(pg_id, c.code, c.message, c.capacity);
    if (!pg) return false;
    if (!pg->is_nccl || (pg->world_size != 2 && pg->world_size != 4 && pg->world_size != 8))
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 requires a TP=2, 4 or 8 real NCCL group");
    bool full = strcmp(args[0], "full") == 0, scaled8 = strcmp(args[0], "scaled8") == 0, ok = true;
    const RtLlama3Shape *shape = full ? &rt_llama3_full : scaled8 ? &rt_llama3_scaled8 : &rt_llama3_scaled;
    if ((!full && !scaled8 && strcmp(args[0], "scaled") != 0) ||
        !rt_xf_int(args[2], 1, LLAMA3_MAX_BATCH, &batch) ||
        !rt_xf_int(args[3], 1, LLAMA3_MAX_CONTEXT, &capacity) ||
        !rt_xf_int(args[4], 0, 2, &graphs))
        ok = rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 model, batch, context or graph mode");
    else if (!rt_llama3_shape_fits(shape, pg->world_size))
        ok = rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 shape does not shard evenly over the group's ranks");
    else if (c.st->llama3_model || c.st->epoch_depth)
        ok = rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 requires an unopened model and no outer epoch");
    else if (!rt_w4t_supported(c.st) || !c.st->cu.cuEventElapsedTime || !c.st->cu.cuMemGetInfo_v2 ||
             !c.st->cu.cuMemsetD16Async || !c.st->cu.cuMemsetD32Async || (graphs && !rt_cgraph_supported(c.st)))
        ok = rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 requires real NCCL TP and sm_80+ CUDA");

    RtLlama3Model *m = NULL;
    if (ok) {
        m = calloc(1, sizeof(*m));
        if (!m) ok = rt_llama3_error(c, "ERR_OOM", "cannot allocate Llama-3 model state");
    }
    if (ok) {
        c.st->llama3_model = m;
        m->shape = *shape;
        m->pg_id = pg_id;
        m->rank = pg->rank;
        m->world = pg->world_size;
        m->batch = batch;
        m->capacity = capacity;
        m->blocks = (capacity + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
        m->fixture = strcmp(args[5], "fixture") == 0;
        ok = rt_l3t_parse_opts(c, m, opts); /* W5: kv=bf16|int8|fp8, spec=R */
        /* W5 batch invariance (INIT option bi or ALIEN_ML_LLAMA3_BATCH_INVARIANT=1; always on in spec mode): no M = 1
         * GEMV, so every row is bit-identical whatever the batch (the default B = 1 path keeps the faster C6 GEMV). */
        const char *bi = getenv("ALIEN_ML_LLAMA3_BATCH_INVARIANT");
        m->batch_inv = m->batch_inv || m->spec || (bi && strcmp(bi, "1") == 0);
        m->pa_pb = ok ? rt_l3t_pa_pb(c.st, m) : 0;
        ok = ok && rt_l3pp_setup(c, m, pg, graphs); /* W7 R2 pp: after pa_pb (planned at the TP width) */
        m->rope_theta = 500000.0;
        m->rms_eps = 1e-5f;
        snprintf(m->rope_desc, sizeof(m->rope_desc), "unscaled(theta=500000)");
        if (!m->fixture && args[5][0] == '/') {
            struct stat sb;
            if (stat(args[5], &sb) == 0 && S_ISDIR(sb.st_mode)) m->hf_ckpt = true;
        }
        m->input_signature = ((uint64_t)m->shape.dim << 32) | ((uint64_t)m->shape.kv << 24) | ((uint64_t)capacity << 8) |
                             (uint64_t)batch;
        for (const unsigned char *p = (const unsigned char *)args[5]; *p; p++)
            m->input_signature = (m->input_signature ^ *p) * UINT64_C(1099511628211);
        /* C6: the compute knobs are part of the agreed signature (op 71 / the RUN fingerprint), so ranks configured
         * differently fail together with ERR_DIST_SCHEDULE_MISMATCH instead of silently losing bit-reproducibility. */
        static const char *const knobs[] = {"ALIEN_ML_LLAMA3_GEMM", "ALIEN_ML_LLAMA3_FUSE", "ALIEN_ML_LLAMA3_FAST_NORM",
                                            "ALIEN_ML_LLAMA3_L3_SPLITS", "ALIEN_ML_LLAMA3_FOLD_NORM",
                                            "ALIEN_ML_LLAMA3_BATCH_INVARIANT", "ALIEN_ML_LLAMA3_OV_BLOCKS"};
        for (size_t k = 0; k < sizeof(knobs) / sizeof(knobs[0]); k++) {
            const char *v = getenv(knobs[k]);
            m->input_signature = (m->input_signature ^ (0x100u + k)) * UINT64_C(1099511628211);
            for (const unsigned char *p = (const unsigned char *)(v ? v : ""); *p; p++)
                m->input_signature = (m->input_signature ^ *p) * UINT64_C(1099511628211);
        }
        /* W5: the KV dtype and the verify width change every kernel the step runs: agreed like the knobs above. */
        m->input_signature = (m->input_signature ^ (0x200u + (unsigned)m->kv_dtype)) * UINT64_C(1099511628211);
        m->input_signature = (m->input_signature ^ (0x300u + (unsigned)m->spec)) * UINT64_C(1099511628211);
        m->input_signature = (m->input_signature ^ (0x400u + (unsigned)m->batch_inv)) * UINT64_C(1099511628211);
        m->input_signature = (m->input_signature ^ (0x500u + (unsigned)m->shared)) * UINT64_C(1099511628211);
        m->input_signature = (m->input_signature ^ (0x600u + (unsigned)m->local_am)) * UINT64_C(1099511628211);
        m->input_signature = (m->input_signature ^ (0x700u + (unsigned)m->micro)) * UINT64_C(1099511628211);
        m->input_signature = (m->input_signature ^ (0x800u + (unsigned)(m->pp ? m->pp->W : 0))) * UINT64_C(1099511628211);
        ok = ok && rt_l3ov_check(c, m);
        m->use_graphs = graphs != 0;
        uint64_t load_t0 = rt_llama3_time_us();
        ok = ok && rt_llama3_kernels_init(c.st, &m->kernels, c.code, c.message, c.capacity) &&
             rt_w4t_ensure_module(c.st, c.code, c.message, c.capacity) &&
             rt_cuda_ensure_xform_mod(c.st, c.code, c.message, c.capacity) &&
             (m->shared ? rt_l3t_borrow(c, m) : rt_llama3_weights(c, m, args[5]) && rt_llama3_fuse(c, m));
        m->load_ms = (double)(rt_llama3_time_us() - load_t0) / 1000.0;
        if (ok) {
            /* Fold HF config / RoPE scaling into the agreed signature so ranks cannot diverge on RoPE tables. */
            for (const unsigned char *p = (const unsigned char *)m->rope_desc; *p; p++)
                m->input_signature = (m->input_signature ^ *p) * UINT64_C(1099511628211);
            ok = rt_llama3_buffers(c, m) &&
                 rt_llama3_l3_plan(c, m) &&
                 (!m->pp || rt_l3pp_plan(c, m)) &&
                 rt_l3ov_setup(c, m) &&
                 rt_llama3_events(c, m) &&
                 (graphs == 0 || rt_llama3_warmup(c, m));
        }
    }
    bool want = ok && graphs == 1 && rt_llama3_step_env() && rt_fx_enabled(c.st) && rt_dist_graph_req_capable(c.st, pg);
    if (want && !m->spec) ok = rt_llama3_capture_control(c, m); /* W5: no compute-only control in spec mode */
    bool step = false, collective = false;
    if (c.st->cu.is_capturing || c.st->cu.capture_stuck) {
        if (pg && pg->pg_id >= 0 && pg->pg_id < RT_MAX_DIST_GROUPS) {
            rt_dist_graph_abort_pg_stuck(pg->pg_id, g_dist_close_gen[pg->pg_id]);
        }
        ok = false;
    } else if (rt_llama3_agree(c, m, pg, graphs, ok, want, &step)) {
        ok = rt_llama3_graphs(c, m, graphs, step, &collective);
        if (c.st->cu.is_capturing || c.st->cu.capture_stuck) {
            if (pg && pg->pg_id >= 0 && pg->pg_id < RT_MAX_DIST_GROUPS) {
                rt_dist_graph_abort_pg_stuck(pg->pg_id, g_dist_close_gen[pg->pg_id]);
            }
            ok = false;
        } else if (!collective || ok) {
            ok = rt_llama3_commit(c, pg, ok && rt_llama3_peak(c, m));
        }
        if (ok && m->pp) ok = rt_l3pp_warm(c, m); /* every rank committed: open the pipeline's NCCL peer links */
    } else {
        ok = false;
    }
    if (!ok && m && c.st->llama3_model == m) rt_llama3_close(c.st);
    return ok;
}

/* W7: closes the current and the parked engine, a share twin before its lender (daemon shutdown). */
static void rt_llama3_close_all(RtState *st) {
    RtLlama3Model *cur = st->llama3_model, *aux = st->llama3_aux;
    st->llama3_aux = NULL;
    RtLlama3Model *first = cur && cur->shared ? cur : aux, *second = first == cur ? aux : cur;
    st->llama3_model = first;
    rt_llama3_close(st);
    st->llama3_model = second;
    rt_llama3_close(st);
}

/* INFO llama3_mode: none (no model), eager, layer (per-layer graphs + eager NCCL) or step (whole-step graph). */
static const char *rt_llama3_mode_name(const RtState *st) {
    const RtLlama3Model *m = st->llama3_model;
    if (!m) return "none";
    return m->mode == L3_MODE_STEP ? "step" : (m->mode == L3_MODE_LAYER ? "layer" : "eager");
}

static int rt_llama3_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                  char *reply, size_t size, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "LLAMA3_", 7) != 0) return 0;
    RtLlama3Call c = {st, errcode, errbuf, errsz};
    char **args = toks + 3;
    int argc = ntoks - 3;
    if (!strcmp(verb, "LLAMA3_INIT") && (argc == 6 || argc == 7))
        return rt_llama3_init(c, args, argc == 7 ? args[6] : NULL) ? 1 : -1;
    if (!strcmp(verb, "LLAMA3_CLOSE") && argc == 0 && !st->cu.is_capturing) {
        if (st->llama3_model && st->llama3_aux && st->llama3_aux->lender == st->llama3_model) {
            rt_llama3_error(c, "ERR_INVALID_ARG", "close the parked share twin before its lender");
            return -1;
        }
        rt_llama3_close(st);
        return 1;
    }
    if (!strcmp(verb, "LLAMA3_AUX_SWAP") && argc == 0 && !st->cu.is_capturing) {
        RtLlama3Model *cur = st->llama3_model; /* W7: park the current engine, unpark the other */
        st->llama3_model = st->llama3_aux;
        st->llama3_aux = cur;
        snprintf(reply, size, "%d %d", st->llama3_model ? 1 : 0, st->llama3_aux ? 1 : 0);
        return 1;
    }
    RtLlama3Model *m = st->llama3_model;
    if (!m || st->cu.is_capturing) {
        rt_llama3_error(c, "ERR_INVALID_ARG", "no active Llama-3 model or external capture in progress");
        return -1;
    }
    if (!strcmp(verb, "LLAMA3_RESET") && argc == m->batch + 1) {
        const char *preseed = getenv("ALIEN_ML_LLAMA3_ALLOW_PRESEED");
        bool allow_ctx = m->fixture || (preseed && strcmp(preseed, "1") == 0);
        int context;
        if (rt_xf_int(args[0], 0, allow_ctx ? m->capacity - 1 : 0, &context))
            return rt_llama3_reset(c, m, context, args + 1) ? 1 : -1;
    } else if (!strcmp(verb, "LLAMA3_SPEC") && m->spec && !m->pp && argc == m->spec + 1) {
        return rt_l3t_spec_run(c, m, args, 0, reply, size) ? 1 : -1;
    } else if (!strcmp(verb, "LLAMA3_SPEC_FILL") && m->spec && !m->pp && argc == m->spec + 2) {
        int last;
        if (rt_xf_int(args[0], 1, m->spec, &last)) return rt_l3t_spec_run(c, m, args + 1, last, reply, size) ? 1 : -1;
    } else if (!strcmp(verb, "LLAMA3_RESUME") && argc == m->batch + 1 && !m->spec) {
        int start;
        if (rt_xf_int(args[0], 0, m->capacity - 1, &start)) return rt_l3t_resume(c, m, start, args + 1) ? 1 : -1;
    } else if (!strcmp(verb, "LLAMA3_INPUT") && argc == m->batch && m->ready && !m->spec) {
        return rt_llama3_input(c, m, args) ? 1 : -1;
    } else if (!strcmp(verb, "LLAMA3_RUN") && argc == 1 && !m->spec) {
        int steps;
        if (rt_xf_int(args[0], 1, LLAMA3_MAX_RUN, &steps)) return rt_llama3_run(c, m, steps, reply, size) ? 1 : -1;
    } else if (!strcmp(verb, "LLAMA3_LOGITS") && argc == 0 && m->have_logits && !m->local_am &&
               rt_lookup_handle(st, m->logits_handle)) {
        snprintf(reply, size, "%" PRIu64, m->logits_handle);
        return 1;
    } else if (!strcmp(verb, "LLAMA3_PROFILE") && argc == 0 && m->have_logits) {
        double noncollective_ms = fmax(0.0, m->gpu_ms - m->allreduce_ms - m->other_nccl_ms);
        snprintf(reply, size, "%.0f %.0f %.0f %.0f", m->gpu_ms * 1000.0, m->allreduce_ms * 1000.0,
                 m->other_nccl_ms * 1000.0, noncollective_ms * 1000.0);
        return 1;
    } else if (!strcmp(verb, "LLAMA3_PP_FILL") && m->pp && argc == 2) {
        uint64_t h = 0;
        int n = 0;
        if (rt_parse_u64(args[0], &h) && rt_xf_int(args[1], 1, m->capacity, &n))
            return rt_l3pp_fill(c, m, h, n, reply, size) ? 1 : -1;
    } else if (!strcmp(verb, "LLAMA3_INFO") && argc == 0) {
        snprintf(reply, size, "%zu %zu %d", m->weight_bytes, m->cache_bytes, m->graph_count);
        return 1;
    }
    rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 request or arguments");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_TP4_H */
