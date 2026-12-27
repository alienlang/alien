#ifndef ALIEN_RT_CUDA_RECSYS_E2E_H
#define ALIEN_RT_CUDA_RECSYS_E2E_H

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error "rt_cuda_recsys_e2e.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#include "rt_recsys_e2e_config.h"
#include "rt_recsys_e2e_cuda.h"
#include "rt_recsys_e2e_ptx.h"
#include "rt_recsys_e2e_fp8.h"
#include "rt_recsys_e2e_checkpoint.h"

/* RecSysUniArch compact baseline: mean-pooled sparse tables and two
 * Swish/LayerNorm layers, followed by three task heads in one matrix. The model
 * does not interpret sequence columns or a production architecture spec. */
enum { RS_LAYERS = 3, RS_TASKS = 3, RS_CLASSES = 7, RS_OUTPUTS = 2 + RS_CLASSES };
enum { RS_RING = 3, RS_MAX_GPU = 32 };
enum { RS_WEIGHT_FIELDS = 4, RS_CHECKPOINT_TENSORS = 4 + RS_LAYERS * RS_WEIGHT_FIELDS };
enum { RS_KERNELS = 10, RS_FP8_KERNELS = 3 };
enum { RS_GEMM_FP8, RS_GEMM_FORWARD, RS_GEMM_DW, RS_GEMM_DX, RS_GEMMS }; /* kinds, RS_LAYERS each */

/* In the kernel numbering of rs_as_step (rt_recsys_e2e_leaves.aln), FP8 module last. */
static const char *const rs_kernel_names[RS_KERNELS + RS_FP8_KERNELS] = {
    "rs_hash", "rs_input", "rs_pack", "rs_norm", "rs_loss_grad", "rs_adam", "rs_power", "rs_links",
    "rs_sparse_grad", "rs_adagrad", "rs_amax", "rs_quant", "rs_unscale"
};

/* One driver command of a step: a launch, a cuBLASLt product or a cuMemsetD32Async. at is its first parameter word. */
enum { RS_OP_GEMM = 4, RS_CMDS = 48, RS_WORDS = 240, RS_ADDRS = 64 }; /* a step has up to 42 addresses */
#define RS_ARENA (UINT64_C(1) << 62) /* above every arena offset and every other parameter */
typedef struct { uint32_t op, fn, grid, block, at; } RsCmd;

typedef struct {
    uint32_t k, n, width, nx, ny, nw;
    size_t w[RS_WEIGHT_FIELDS], packed, g, pre, act, stats, dy;
} RsLayer;

typedef struct {
    RsLayer layers[RS_LAYERS];
    uint32_t input_width, bags, ids, rows, embeddings, max_act, max_weight, dense_words;
    size_t bytes, batch_bytes, raw, labels, weights, id_offset, workspace;
    size_t emb, emb_fp32, emb_var, emb_grad, power, update_error, input, buckets, dx, head, links;
    size_t grads, grad_words, amax_a, amax_b, fp8_a, fp8_b;
} RsPlan;

typedef struct {
    CUdevice device;
    CUcontext ctx;
    CUstream compute, comm_stream;
    CUevent grad_ready, reduced;
    CUdeviceptr arena;
    CUmodule module, fp8_module;
    CUfunction fn[RS_KERNELS + RS_FP8_KERNELS];
    CUgraphExec graph;
    RsLt lt;
    RsPref pref;
    RsGemm gemm[RS_GEMMS * RS_LAYERS];
    unsigned char *ring[RS_RING];
    void *output;
    bool fp8;
} RsRank;

typedef struct {
    RsPlan plan;
    RsApi api; /* rs_run clears from here to the ranks in use */
    ncclComm_t comm[RS_MAX_GPU];
    bool fp8, failed;
    uint32_t addrs;   /* number of different addresses in a step */
    uint32_t ends[3]; /* commands up to the end of the forward pass, backward pass and update */
    RsRank rank[RS_MAX_GPU];
    RsCmd queue[RS_CMDS + 1]; /* the step of every device; the command after the last one ends the words */
    uint64_t offs[RS_ADDRS], now[RS_ADDRS]; /* the addresses in the arena, and on the submitting device */
    uint64_t words[RS_WORDS]; /* parameter words; an address is an offset in the arena plus RS_ARENA */
    void *args[RS_WORDS];     /* where each parameter word is: in words, or in now for an address */
} RsEngine;

/* Checkpoint state in regular Alien (rt_recsys_math_leaves.aln); arena plan, step commands and state checks in
 * rt_recsys_e2e_leaves.aln. */
extern int64_t rs_as_tensors(const RsConfig *c, const RsPlan *p, char *strs, int64_t cap, int64_t n, RsCkMetaRec *metas, uint64_t *at);
extern int64_t rs_as_init(const RsConfig *c, const RsPlan *p, uint8_t *data, int64_t n);
extern int64_t rs_as_plan(const uint8_t *cw, int64_t cw_len, uint8_t *plan, int64_t plen);
extern int64_t rs_as_state_valid(const uint8_t *metas, int64_t mlen, const uint8_t *data, int64_t n);
extern int64_t rs_as_step(const uint8_t *p, int64_t plen, const uint8_t *cw, int64_t cwlen, int64_t arena, int64_t fp8,
                          int64_t train, uint8_t *queue, int64_t qlen, uint8_t *words, int64_t wlen, uint8_t *ends, int64_t elen);
extern int64_t rs_as_emb_name(const uint8_t *params, int64_t plen, uint8_t *dst, int64_t dlen);

_Static_assert(sizeof(RsLayer) == 104u && offsetof(RsLayer, k) == 0u && offsetof(RsLayer, nw) == 20u &&
               offsetof(RsLayer, w) == 24u && offsetof(RsLayer, packed) == 56u && offsetof(RsLayer, dy) == 96u, "RsLayer ABI pin");
_Static_assert(sizeof(RsPlan) == 536u && offsetof(RsPlan, input_width) == 312u && offsetof(RsPlan, dense_words) == 340u &&
               offsetof(RsPlan, bytes) == 344u && offsetof(RsPlan, workspace) == 392u && offsetof(RsPlan, emb) == 400u &&
               offsetof(RsPlan, links) == 480u && offsetof(RsPlan, grads) == 488u && offsetof(RsPlan, fp8_b) == 528u, "RsPlan ABI pin");
_Static_assert(sizeof(RsCmd) == 20u && offsetof(RsCmd, at) == 16u && sizeof(((RsEngine *)0)->queue) == 980u && RS_WORDS == 240, "RsCmd ABI pin");

static inline bool rs_plan(RsPlan *p, const RsConfig *c) {
    float inv = 1.0f / c->dense_std;
    uint32_t cw[16] = {
        c->dense, c->hidden, c->features, c->tables, c->rows, c->dim, c->pool, c->batch,
        c->steps, c->warmup, c->gpu_count, (uint32_t)c->train, (uint32_t)c->fp8,
        (uint32_t)(isfinite(inv) && inv > 0.0f), (uint32_t)isfinite(c->dense_mean), (uint32_t)RS_WORKSPACE
    };
    return rs_as_plan((const uint8_t *)cw, (int64_t)sizeof(cw), (uint8_t *)p, (int64_t)sizeof(*p)) != 0;
}

static CUdeviceptr rs_at(const RsRank *r, size_t offset) { return r->arena + offset; }

/* Lists the commands of a step. All devices share them: the plan, the model and the FP8 choice are fixed once the arenas
 * exist, and only the arena address differs. */
static bool rs_queue_build(RsEngine *e, const RsConfig *c) {
    uint32_t cw[10] = {c->dense, c->tables, c->rows, c->dim, c->pool, c->batch};
    const float f[4] = {c->dense_mean, 1.0f / c->dense_std, c->lr, c->sparse_lr};
    memcpy(&cw[6], f, sizeof(f));
    if (!rs_as_step((const uint8_t *)&e->plan, (int64_t)sizeof(e->plan), (const uint8_t *)cw, (int64_t)sizeof(cw), RS_ARENA, e->fp8,
                    c->train, (uint8_t *)e->queue, (int64_t)sizeof(e->queue), (uint8_t *)e->words, (int64_t)sizeof(e->words),
                    (uint8_t *)e->ends, (int64_t)sizeof(e->ends))) return false;
    unsigned char slot[128] = {0}; /* hash table: place in offs plus 1 */
    for (uint32_t i = 0; i < e->queue[e->ends[2]].at; ++i) {
        uint64_t off = e->words[i] - RS_ARENA;
        e->args[i] = &e->words[i];
        if (e->words[i] < RS_ARENA) continue;
        unsigned h = (unsigned)((off * UINT64_C(0x9E3779B97F4A7C15)) >> 57);
        while (slot[h] && e->offs[slot[h] - 1] != off) h = (h + 1) & 127;
        if (!slot[h]) {
            if (e->addrs == RS_ADDRS) return false;
            e->offs[e->addrs++] = off;
            slot[h] = (unsigned char)e->addrs;
        }
        e->args[i] = &e->now[slot[h] - 1];
    }
    return true;
}

static uint64_t rs_word(const void *p) { return *(const uint64_t *)p; }

/* Submits commands from..to on the compute stream of r; op names the call in an error. */
static bool rs_queue_run(RsEngine *e, const RsRank *r, uint32_t from, uint32_t to) {
    static const char *const calls[] = {
        "cuLaunchKernel", "rs_norm", "rs_adagrad",
        "a->launch(r->fn[RS_POWER], 1, 1, 1, 1, 1, 1, 0, r->compute, (void *[]){&power}, NULL)", "cublasLtMatmul",
        "a->memset32(ma, 0, 1, r->compute)", "a->memset32(mb, 0, 1, r->compute)",
        "a->memset32(head, UINT32_MAX, p->rows, r->compute)", "a->memset32(error, 0, 1, r->compute)"
    };
    RsApi *a = &e->api;
    for (uint32_t i = 0; i < e->addrs; i += 4) /* whole groups of 4, RS_ADDRS is a multiple */
        for (uint32_t k = i; k < i + 4; ++k) e->now[k] = e->offs[k] + r->arena;
    for (const RsCmd *q = e->queue + from; q < e->queue + to; ++q) {
        void **v = e->args + q->at;
        int status;
        /* Launches come first and each kind goes on by itself: a shared exit made the speed depend on code alignment. */
        if (q->op < RS_OP_GEMM) {
            status = a->launch(r->fn[q->fn], q->grid, 1, 1, q->block, 1, 1, 0, r->compute, v, NULL);
            if (status == 0) continue;
        } else if (q->op == RS_OP_GEMM) {
            status = rs_gemm_run(a, r->lt, &r->gemm[q->fn], rs_word(v[0]), rs_word(v[1]), rs_word(v[2]), rs_word(v[3]), r->compute);
            if (status == 0) continue;
        } else {
            status = a->memset32(rs_word(v[0]), (unsigned)rs_word(v[1]), rs_word(v[2]), r->compute);
            if (status == 0) continue;
        }
        return rs_status(calls[q->op], status);
    }
    return true;
}

/* Per-rank prepare: no lazy module/descriptor/workspace reconfiguration during capture. */
static bool rs_rank_prepare(RsApi *a, RsRank *r, const RsConfig *c, const RsPlan *p, uint32_t rank) {
    int major, minor;
    if (c->gpus[rank] > INT_MAX) return false;
    RS_CALL(a->device(&r->device, (int)c->gpus[rank]));
    RS_CALL(a->attribute(&major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, r->device));
    RS_CALL(a->attribute(&minor, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR, r->device));
    if (major < 8) { fprintf(stderr, "device %u requires SM80 or newer\n", c->gpus[rank]); return false; }
    if (c->fp8) fprintf(stderr, "device %u: SM%d%d FP8 requested\n", c->gpus[rank], major, minor);
    RS_CALL(a->retain(&r->ctx, r->device));
    RS_CALL(a->current(r->ctx));
    RS_CALL(a->stream_create(&r->compute, 1));
    if (c->train && c->gpu_count > 1) {
        RS_CALL(a->stream_create(&r->comm_stream, 1));
        RS_CALL(a->event_create(&r->grad_ready, 2));
        RS_CALL(a->event_create(&r->reduced, 2));
    }
    RS_CALL(a->alloc(&r->arena, p->bytes));
    RS_CALL(a->memset32(r->arena, 0, p->bytes / 4, r->compute));
    RS_CALL(a->sync(r->compute));
    for (unsigned i = 0; i < RS_RING; ++i) {
        void *host;
        RS_CALL(a->alloc_host(&host, p->batch_bytes, 0));
        r->ring[i] = host;
    }
    RS_CALL(a->alloc_host(&r->output, (size_t)p->layers[RS_LAYERS-1].ny * 4 + sizeof(uint32_t), 0));
    RS_CALL(a->module(&r->module, rs_ptx, 0, NULL, NULL));
    for (unsigned i = 0; i < RS_KERNELS; ++i) RS_CALL(a->function(&r->fn[i], r->module, rs_kernel_names[i]));
    RS_CALL(a->lt_create(&r->lt));
    RS_CALL(a->pref_create(&r->pref));
    uint64_t workspace = RS_WORKSPACE;
    RS_CALL(a->pref_set(r->pref, 1, &workspace, sizeof(workspace)));
    for (unsigned i = 0; i < RS_LAYERS; ++i) {
        const RsLayer *l = &p->layers[i];
        if (!rs_gemm_prepare(a, r->lt, r->pref, &r->gemm[RS_GEMM_FORWARD * RS_LAYERS + i], l->n, c->batch, l->k, false, false, CUDA_R_16BF) ||
            (c->train && (!rs_gemm_prepare(a, r->lt, r->pref, &r->gemm[RS_GEMM_DW * RS_LAYERS + i], l->n, l->k, c->batch, false, true, CUDA_R_16BF) ||
                          !rs_gemm_prepare(a, r->lt, r->pref, &r->gemm[RS_GEMM_DX * RS_LAYERS + i], l->k, c->batch, l->n, true, false, CUDA_R_16BF)))) {
            fprintf(stderr, "no BF16 cuBLASLt algorithm for layer %u on device %u\n", i, c->gpus[rank]);
            return false;
        }
    }
    if (c->fp8 && (major > 8 || minor >= 9) && !(c->batch & 15)) {
        r->fp8 = a->module(&r->fp8_module, rs_fp8_ptx, 0, NULL, NULL) == 0;
        for (unsigned i = 0; i < RS_FP8_KERNELS && r->fp8; ++i)
            r->fp8 = a->function(&r->fn[RS_KERNELS + i], r->fp8_module, rs_kernel_names[RS_KERNELS + i]) == 0;
        for (unsigned i = 0; i < RS_LAYERS && r->fp8; ++i) {
            const RsLayer *l = &p->layers[i];
            r->fp8 = rs_gemm_prepare(a, r->lt, r->pref, &r->gemm[RS_GEMM_FP8 * RS_LAYERS + i], l->n, c->batch, l->k,
                                     true, false, CUDA_R_8F_E4M3);
        }
    }
    return true;
}

/* Names, sizes and arena offsets of the checkpoint tensors. The model identity is part of the first name. */
static bool rs_tensors(const RsConfig *c, const RsPlan *p, char strs[320], RsCkMetaRec *metas, uint64_t *at, int64_t *slen) {
    uint32_t id[6] = {c->dense, c->hidden, c->features, c->pool, 0u, 0u};
    memcpy(&id[4], &c->dense_mean, 4u);
    memcpy(&id[5], &c->dense_std, 4u);
    *slen = rs_as_tensors(c, p, strs, 320, rs_as_emb_name((const uint8_t *)id, 24, (uint8_t *)strs, 120), metas, at);
    return *slen > 0;
}

/* Transfer all weight and optimizer tensors. A partial file never reaches HBM. */
static bool rs_engine_state(RsEngine *e, const RsConfig *c, bool save) {
    const char *path = save ? c->ckpt_save : c->ckpt_load;
    RsCkMetaRec t[RS_CHECKPOINT_TENSORS];
    uint64_t at[RS_CHECKPOINT_TENSORS];
    char strs[320];
    int64_t slen;
    size_t total = 0;
    bool ok = rs_tensors(c, &e->plan, strs, t, at, &slen);
    for (unsigned k = 0; ok && k < RS_CHECKPOINT_TENSORS; ++k) total += t[k].bytes;
    uint8_t *data = ok ? calloc(1, total) : NULL;
    ok = data != NULL;
    RsApi *a = &e->api;
    if (ok && !save) {
        ok = path ? rs_checkpoint(path, false, t, RS_CHECKPOINT_TENSORS, strs, slen, data) : rs_as_init(c, &e->plan, data, (int64_t)total) != 0;
        if (path) ok = ok && rs_as_state_valid((const uint8_t *)t, (int64_t)sizeof(t), data, (int64_t)total);
    }
    for (uint32_t i = 0; ok && i < (save ? 1u : c->gpu_count); ++i) {
        RsRank *r = &e->rank[i];
        if (!(ok = rs_status("cuCtxSetCurrent", a->current(r->ctx)))) break;
        uint8_t *host = data;
        for (unsigned k = 0; ok && k < RS_CHECKPOINT_TENSORS; host += t[k++].bytes)
            ok = save ? rs_status("cuMemcpyDtoH", a->download(host, rs_at(r, at[k]), t[k].bytes))
                      : rs_status("cuMemcpyHtoD", a->upload(rs_at(r, at[k]), host, t[k].bytes));
        /* Pageable uploads use the default stream. Explicitly complete
         * them before nonblocking compute or freeing the host state. */
        if (!save) ok = rs_status("cuCtxSynchronize", a->sync_ctx()) && ok;
    }
    if (save && ok) ok = rs_as_state_valid((const uint8_t *)t, (int64_t)sizeof(t), data, (int64_t)total) &&
                         rs_checkpoint(path, true, t, RS_CHECKPOINT_TENSORS, strs, slen, data);
    free(data);
    if (!ok) fprintf(stderr, "could not %s %s\n", save ? "save" : "load", path ? path : "initial weights");
    return ok;
}

static bool rs_capture(RsEngine *e, RsRank *r) {
    RsApi *a = &e->api;
    CUgraph graph = NULL;
    RS_CALL(a->capture(r->compute, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL));
    bool ok = rs_queue_run(e, r, 0, e->ends[2]);
    /* End capture even after a failed launch, before releasing any resources. */
    bool ended = rs_status("cuStreamEndCapture", a->end_capture(r->compute, &graph));
    ok = ok && ended && graph && rs_status("cuGraphInstantiateWithFlags", a->instantiate(&r->graph, graph, 0));
    if (graph) a->graph_destroy(graph);
    return ok;
}

static bool rs_engine_open(RsEngine *e, const RsConfig *c) {
    RsApi *a = &e->api;
    if (!rs_api_open(a, c->graph, c->train, c->gpu_count))
        return false;
    e->fp8 = c->fp8;
    for (uint32_t i = 0; i < c->gpu_count; ++i) {
        if (!rs_rank_prepare(a, &e->rank[i], c, &e->plan, i)) return false;
        e->fp8 = e->fp8 && e->rank[i].fp8;
    }
    if (!rs_queue_build(e, c)) return false;
    if (c->fp8) fprintf(stderr, "%s\n", e->fp8 ? "FP8 forward GEMMs active" : "FP8 unavailable for these devices/shapes; using BF16");
    if (a->nccl) {
        int devices[RS_MAX_GPU];
        for (uint32_t i = 0; i < c->gpu_count; ++i) devices[i] = (int)c->gpus[i];
        RS_CALL(a->init_all(e->comm, (int)c->gpu_count, devices));
    }
    if (!rs_engine_state(e, c, false)) return false;
    if (c->graph) for (uint32_t i = 0; i < c->gpu_count; ++i) {
        RsRank *r = &e->rank[i];
        RS_CALL(a->current(r->ctx));
        /* Prime Lt without updating weights. Empty bags avoid hot-row
         * contention while priming the sparse backward kernels. */
        const RsPlan *p = &e->plan;
        RS_CALL(a->memset32(rs_at(r, p->raw + p->id_offset), UINT32_MAX, (size_t)p->ids * 2, r->compute));
        if (!rs_queue_run(e, r, 0, e->ends[1])) return false;
        RS_CALL(a->sync(r->compute));
        if (!rs_capture(e, r)) return false;
    }
    return true;
}

static bool rs_reduce(RsEngine *e, uint32_t world) {
    RsApi *a = &e->api;
    const RsPlan *p = &e->plan;
    /* Join the compute stream for this step, then issue the same collective
     * on all ranks as one group. The dense and sparse buckets are replicated. */
    for (uint32_t i = 0; i < world; ++i) {
        RsRank *r = &e->rank[i];
        RS_CALL(a->current(r->ctx));
        RS_CALL(a->record(r->grad_ready, r->compute));
        RS_CALL(a->wait(r->comm_stream, r->grad_ready, 0));
    }
    RS_CALL(a->group_start());
    bool all_ok = true;
    for (uint32_t i = 0; i < world; ++i) {
        RsRank *r = &e->rank[i];
        void *g = rs_ptr(rs_at(r, p->grads));
        bool rank_ok = rs_status("cuCtxSetCurrent", a->current(r->ctx)) &&
                       rs_status("ncclAllReduce", a->all_reduce(g, g, p->grad_words, ncclFloat32, ncclAvg,
                                                               e->comm[i], r->comm_stream));
        all_ok = all_ok && rank_ok;
    }
    if (!rs_status("ncclGroupEnd", a->group_end()) || !all_ok) return false;
    for (uint32_t i = 0; i < world; ++i) {
        RsRank *r = &e->rank[i];
        RS_CALL(a->current(r->ctx));
        RS_CALL(a->record(r->reduced, r->comm_stream));
        RS_CALL(a->wait(r->compute, r->reduced, 0));
    }
    return true;
}

static bool rs_engine_step(RsEngine *e, const RsConfig *c, unsigned slot) {
    RsApi *a = &e->api;
    const RsPlan *p = &e->plan;
    bool ddp = c->train && c->gpu_count > 1;
    for (uint32_t i = 0; i < c->gpu_count; ++i) {
        RsRank *r = &e->rank[i];
        RS_CALL(a->current(r->ctx));
        RS_CALL(a->h2d(rs_at(r, p->raw), r->ring[slot], p->batch_bytes, r->compute));
        if (c->graph) { RS_CALL(a->replay(r->graph, r->compute)); }
        else if (!rs_queue_run(e, r, 0, e->ends[ddp ? 1 : 2])) return false;
    }
    if (ddp && !rs_reduce(e, c->gpu_count)) return false;
    for (uint32_t i = 0; i < c->gpu_count; ++i) {
        RsRank *r = &e->rank[i];
        const RsLayer *last = &p->layers[RS_LAYERS - 1];
        RS_CALL(a->current(r->ctx));
        if (ddp && !rs_queue_run(e, r, e->ends[1], e->ends[2])) return false;
        size_t bytes = (size_t)last->ny * 4;
        RS_CALL(a->d2h(r->output, rs_at(r, last->pre), bytes, r->compute));
        if (c->train) RS_CALL(a->d2h((unsigned char *)r->output + bytes, rs_at(r, p->update_error), 4, r->compute));
    }
    bool finite = true;
    for (uint32_t i = 0; i < c->gpu_count; ++i) {
        RsRank *r = &e->rank[i];
        RS_CALL(a->current(r->ctx));
        RS_CALL(a->sync(r->compute));
        if (c->train) {
            uint32_t error;
            memcpy(&error, (unsigned char *)r->output + (size_t)p->layers[RS_LAYERS - 1].ny * 4, sizeof(error));
            if (error) { fprintf(stderr, "nonfinite training update on device %u\n", c->gpus[i]); finite = false; }
        }
    }
    return finite;
}

static void rs_engine_close(RsEngine *e, const RsConfig *c) {
    RsApi *a = &e->api;
    if (e->failed && a->comm_abort) {
        for (uint32_t i = 0; i < c->gpu_count; ++i) if (e->comm[i]) {
            a->comm_abort(e->comm[i]);
            e->comm[i] = NULL;
        }
    }
    for (uint32_t i = 0; i < c->gpu_count; ++i) {
        RsRank *r = &e->rank[i];
        if (!r->ctx) continue;
        if (a->current(r->ctx) != 0) continue;
        if (r->compute) a->sync(r->compute);
        if (r->comm_stream) a->sync(r->comm_stream);
        if (e->comm[i]) a->comm_destroy(e->comm[i]);
        if (r->graph) a->exec_destroy(r->graph);
        for (unsigned j = 0; j < RS_LAYERS; ++j)
            for (unsigned k = 0; k < RS_GEMMS; ++k) rs_gemm_close(a, &r->gemm[k * RS_LAYERS + j]);
        if (r->pref) a->pref_destroy(r->pref);
        if (r->lt) a->lt_destroy(r->lt);
        if (r->fp8_module) a->unload(r->fp8_module);
        if (r->module) a->unload(r->module);
        if (r->grad_ready) a->event_destroy(r->grad_ready);
        if (r->reduced) a->event_destroy(r->reduced);
        if (r->arena) a->free_dev(r->arena);
        if (r->output) a->free_host(r->output);
        for (unsigned j = 0; j < RS_RING; ++j) if (r->ring[j]) a->free_host(r->ring[j]);
        if (r->comm_stream) a->stream_destroy(r->comm_stream);
        if (r->compute) a->stream_destroy(r->compute);
        a->current(NULL);
        a->release(r->device);
    }
    rs_api_close(a);
}

#endif
