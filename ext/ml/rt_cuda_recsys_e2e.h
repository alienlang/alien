#ifndef ALIEN_RT_CUDA_RECSYS_E2E_H
#define ALIEN_RT_CUDA_RECSYS_E2E_H

#include "rt_recsys_e2e_config.h"
#include "rt_recsys_e2e_cuda.h"
#include "rt_recsys_e2e_ptx.h"
#include "rt_recsys_e2e_fp8.h"
#include "rt_recsys_e2e_checkpoint.h"

/* RecSysUniArch compact baseline: mean-pooled sparse tables and two
 * Swish/LayerNorm layers, followed by three task heads in one matrix. The model
 * does not interpret sequence columns or a production architecture spec. */
enum { RS_LAYERS = 3, RS_TASKS = 3, RS_CLASSES = 7, RS_OUTPUTS = 2 + RS_CLASSES };
enum { RS_RING = 3, RS_ALIGN = 256, RS_BLOCK = 128, RS_MAX_GPU = 32 };
enum { RS_WEIGHT, RS_MOMENT, RS_VAR, RS_MAXVAR, RS_WEIGHT_FIELDS };
enum { RS_HASH, RS_IN, RS_PACK, RS_NORM, RS_LOSS, RS_ADAM, RS_POWER, RS_LINKS, RS_SGRAD, RS_ADAGRAD, RS_KERNELS };
enum { RS_AMAX, RS_QUANT, RS_UNSCALE, RS_FP8_KERNELS };

static const char *const rs_kernel_names[RS_KERNELS] = {
    "rs_hash", "rs_input", "rs_pack", "rs_norm", "rs_loss_grad", "rs_adam", "rs_power", "rs_links",
    "rs_sparse_grad", "rs_adagrad"
};
static const char *const rs_fp8_names[RS_FP8_KERNELS] = {"rs_amax", "rs_quant", "rs_unscale"};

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
    CUfunction fn[RS_KERNELS], fp8_fn[RS_FP8_KERNELS];
    CUgraphExec graph;
    RsLt lt;
    RsPref pref;
    RsGemm forward[RS_LAYERS], fp8_forward[RS_LAYERS], dw[RS_LAYERS], dx[RS_LAYERS];
    unsigned char *ring[RS_RING];
    void *output;
    bool fp8;
} RsRank;

typedef struct {
    RsApi api;
    RsPlan plan;
    RsRank rank[RS_MAX_GPU];
    ncclComm_t comm[RS_MAX_GPU];
    bool fp8, failed;
} RsEngine;

/* Leave room for launch padding so indexing cannot wrap at the last CTA. */
static bool rs_count(uint32_t x, uint32_t y, uint32_t *out) {
    uint64_t n = (uint64_t)x * y;
    if (!n || n > UINT32_MAX - RS_BLOCK) return false;
    *out = (uint32_t)n;
    return true;
}

static size_t rs_reserve(RsPlan *p, size_t bytes) {
    size_t at = p->bytes;
    p->bytes += (bytes + (RS_ALIGN - 1)) & ~(size_t)(RS_ALIGN - 1);
    return at;
}

static uint32_t rs_align16(uint32_t n) { return (n + 15) & ~UINT32_C(15); }
static uint32_t rs_max(uint32_t a, uint32_t b) { return a > b ? a : b; }

static bool rs_plan(RsPlan *p, const RsConfig *c) {
    uint32_t sparse, raw_count, task_count;
    float inv = 1.0f / c->dense_std;
    if (!c->gpu_count || c->gpu_count > RS_MAX_GPU || !c->steps || c->steps > 1000000 ||
        c->warmup > 1000000 || c->hidden > INT_MAX - 15 || c->features > INT_MAX - 15 ||
        !isfinite(inv) || inv <= 0 || !isfinite(c->dense_mean) ||
        !rs_count(c->tables, c->dim, &sparse) || (uint64_t)c->dense + sparse > INT_MAX - 15 ||
        !rs_count(c->batch, c->dense, &raw_count) || !rs_count(c->batch, RS_TASKS, &task_count) ||
        !rs_count(c->tables, c->batch, &p->bags) || !rs_count(p->bags, c->pool, &p->ids) ||
        !rs_count(c->tables, c->rows, &p->rows) || p->rows > INT_MAX ||
        !rs_count(p->rows, c->dim, &p->embeddings)) return false;
    p->input_width = c->dense + sparse;
    const uint32_t widths[] = {p->input_width, c->hidden, c->features, RS_OUTPUTS};
    for (unsigned i = 0; i < RS_LAYERS; ++i) {
        RsLayer *l = &p->layers[i];
        l->k = rs_align16(widths[i]); l->n = rs_align16(widths[i + 1]); l->width = widths[i + 1];
        if (!rs_count(c->batch, l->k, &l->nx) || !rs_count(c->batch, l->n, &l->ny) ||
            !rs_count(l->k, l->n, &l->nw)) return false;
        p->max_act = rs_max(p->max_act, rs_max(l->nx, l->ny));
        p->max_weight = rs_max(p->max_weight, l->nw);
    }
    p->id_offset = ((size_t)raw_count * 4 + 7) & ~(size_t)7;
    p->labels = p->id_offset + (size_t)p->ids * 8;
    p->weights = p->labels + (size_t)task_count * 4;
    p->batch_bytes = p->weights + (size_t)task_count * 4;
    /* Cap the total page-locked host input before opening any CUDA context. */
    if (p->batch_bytes * RS_RING * c->gpu_count > (UINT64_C(4) << 30)) return false;
    /* Each count fits 32 bits and the driver ABI requires a 64-bit host.
     * Weight/optimizer pool first; then fixed activation lifetimes/scratch. */
    p->emb = rs_reserve(p, (size_t)p->embeddings * 2);
    p->emb_fp32 = rs_reserve(p, (size_t)p->embeddings * 4);
    p->emb_var = rs_reserve(p, (size_t)p->rows * 4);
    p->power = rs_reserve(p, 8);
    size_t weight_start = p->bytes;
    for (unsigned j = 0; j < RS_WEIGHT_FIELDS; ++j) for (unsigned i = 0; i < RS_LAYERS; ++i) {
        RsLayer *l = &p->layers[i];
        l->w[j] = rs_reserve(p, (size_t)l->nw * 4);
    }
    size_t words = (p->layers[0].w[RS_MOMENT] - weight_start) / 4;
    if (words > UINT32_MAX - RS_BLOCK) return false;
    p->dense_words = (uint32_t)words;
    for (unsigned i = 0; i < RS_LAYERS; ++i)
        p->layers[i].packed = rs_reserve(p, (size_t)p->layers[i].nw * 2);
    p->raw = rs_reserve(p, p->batch_bytes);
    p->buckets = rs_reserve(p, (size_t)p->ids * 4);
    p->input = rs_reserve(p, (size_t)p->layers[0].nx * 2);
    p->workspace = rs_reserve(p, RS_WORKSPACE);
    for (unsigned i = 0; i < RS_LAYERS; ++i) {
        RsLayer *l = &p->layers[i];
        l->pre = rs_reserve(p, (size_t)l->ny * 4);
        if (i + 1 < RS_LAYERS) {
            l->act = rs_reserve(p, (size_t)l->ny * 2);
            l->stats = rs_reserve(p, (size_t)c->batch * 8);
        }
    }
    if (c->train) {
        p->update_error = rs_reserve(p, 4);
        p->dx = rs_reserve(p, (size_t)p->max_act * 4);
        p->head = rs_reserve(p, (size_t)p->rows * 4);
        p->links = rs_reserve(p, (size_t)p->ids * 8);
        for (unsigned i = 0; i < RS_LAYERS; ++i) p->layers[i].dy = rs_reserve(p, (size_t)p->layers[i].ny * 2);
        p->grads = p->bytes;
        for (unsigned i = 0; i < RS_LAYERS; ++i) p->layers[i].g = rs_reserve(p, (size_t)p->layers[i].nw * 4);
        p->emb_grad = rs_reserve(p, (size_t)p->embeddings * 4);
        p->grad_words = (p->bytes - p->grads) / 4;
    }
    if (c->fp8) {
        p->amax_a = rs_reserve(p, 4);
        p->amax_b = rs_reserve(p, 4);
        p->fp8_a = rs_reserve(p, p->max_act);
        p->fp8_b = rs_reserve(p, p->max_weight);
    }
    return true;
}

static CUdeviceptr rs_at(const RsRank *r, size_t offset) { return r->arena + offset; }

static bool rs_launch(RsApi *a, RsRank *r, CUfunction fn, uint32_t n, void **args) {
    return rs_status("cuLaunchKernel", a->launch(fn, (n + RS_BLOCK - 1) / RS_BLOCK, 1, 1,
                                                RS_BLOCK, 1, 1, 0, r->compute, args, NULL));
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
        if (!rs_gemm_prepare(a, r->lt, r->pref, &r->forward[i], l->n, c->batch, l->k, false, false, CUDA_R_16BF) ||
            (c->train && (!rs_gemm_prepare(a, r->lt, r->pref, &r->dw[i], l->n, l->k, c->batch, false, true, CUDA_R_16BF) ||
                          !rs_gemm_prepare(a, r->lt, r->pref, &r->dx[i], l->k, c->batch, l->n, true, false, CUDA_R_16BF)))) {
            fprintf(stderr, "no BF16 cuBLASLt algorithm for layer %u on device %u\n", i, c->gpus[rank]);
            return false;
        }
    }
    if (c->fp8 && (major > 8 || minor >= 9) && !(c->batch & 15)) {
        r->fp8 = a->module(&r->fp8_module, rs_fp8_ptx, 0, NULL, NULL) == 0;
        for (unsigned i = 0; i < RS_FP8_KERNELS && r->fp8; ++i)
            r->fp8 = a->function(&r->fp8_fn[i], r->fp8_module, rs_fp8_names[i]) == 0;
        for (unsigned i = 0; i < RS_LAYERS && r->fp8; ++i) {
            const RsLayer *l = &p->layers[i];
            r->fp8 = rs_gemm_prepare(a, r->lt, r->pref, &r->fp8_forward[i], l->n, c->batch, l->k,
                                     true, false, CUDA_R_8F_E4M3);
        }
    }
    return true;
}

static uint32_t rs_random(uint32_t x) {
    x ^= x >> 16; x *= UINT32_C(0x7feb352d);
    x ^= x >> 15; x *= UINT32_C(0x846ca68b);
    return x ^ (x >> 16);
}

static float rs_uniform(uint32_t i) { return (float)(rs_random(i) >> 8) * (1.0f / 16777216.0f); }

static uint16_t rs_bf16(float x) {
    uint32_t bits;
    memcpy(&bits, &x, sizeof(bits));
    if ((bits & UINT32_C(0x7fffffff)) > UINT32_C(0x7f800000)) return UINT16_C(0x7fff);
    return (uint16_t)((bits + UINT32_C(0x7fff) + ((bits >> 16) & 1)) >> 16);
}

enum { RS_CK_EMBED, RS_CK_EMBED_FP32, RS_CK_EMBED_VAR, RS_CK_POWER, RS_CK_DENSE };
enum { RS_CHECKPOINT_TENSORS = RS_CK_DENSE + RS_LAYERS * RS_WEIGHT_FIELDS };

static void rs_tensors(RsTensor *t, size_t *offset, const RsConfig *c, const RsPlan *p, const char *arch) {
    static const char *const names[RS_LAYERS][RS_WEIGHT_FIELDS] = {
        {"first.weight", "first.m", "first.v", "first.vmax"},
        {"second.weight", "second.m", "second.v", "second.vmax"},
        {"heads.weight", "heads.m", "heads.v", "heads.vmax"}
    };
    t[RS_CK_EMBED] = (RsTensor){arch, "BF16", 3, {c->tables, c->rows, c->dim}, NULL, (size_t)p->embeddings * 2};
    t[RS_CK_EMBED_FP32] = (RsTensor){"embedding.training", "F32", 3, {c->tables, c->rows, c->dim},
                                     NULL, (size_t)p->embeddings * 4};
    t[RS_CK_EMBED_VAR] = (RsTensor){"embedding.adagrad", "F32", 2, {c->tables, c->rows}, NULL, (size_t)p->rows * 4};
    t[RS_CK_POWER] = (RsTensor){"adam.beta_powers", "F32", 1, {2}, NULL, 8};
    offset[RS_CK_EMBED] = p->emb; offset[RS_CK_EMBED_FP32] = p->emb_fp32;
    offset[RS_CK_EMBED_VAR] = p->emb_var; offset[RS_CK_POWER] = p->power;
    for (unsigned i = 0; i < RS_LAYERS; ++i) for (unsigned j = 0; j < RS_WEIGHT_FIELDS; ++j) {
        unsigned k = RS_CK_DENSE + i * RS_WEIGHT_FIELDS + j;
        const RsLayer *l = &p->layers[i];
        t[k] = (RsTensor){names[i][j], "F32", 2, {l->k, l->n}, NULL, (size_t)l->nw * 4};
        offset[k] = l->w[j];
    }
}

static void rs_initialize(RsTensor *t, const RsConfig *c, const RsPlan *p) {
    uint16_t *emb = t[RS_CK_EMBED].data;
    float *full = t[RS_CK_EMBED_FP32].data;
    uint32_t at = c->seed;
    for (uint32_t i = 0; i < p->embeddings; ++i) {
        full[i] = 0.1f * (rs_uniform(at++) - 0.5f);
        emb[i] = rs_bf16(full[i]);
    }
    float *pow = t[RS_CK_POWER].data;
    /* rs_update advances these before Adam: the first step uses beta^1. */
    pow[0] = pow[1] = 1;
    const uint32_t widths[] = {p->input_width, c->hidden, c->features};
    for (unsigned i = 0; i < RS_LAYERS; ++i) {
        const RsLayer *l = &p->layers[i];
        float *w = t[RS_CK_DENSE + i * RS_WEIGHT_FIELDS].data;
        float scale = sqrtf(24.0f / ((float)widths[i] + (float)l->width));
        for (uint32_t k = 0; k < widths[i]; ++k)
            for (uint32_t j = 0; j < l->width; ++j) w[(size_t)k * l->n + j] = scale * (rs_uniform(at++) - 0.5f);
    }
}

/* Numeric invariants are separate from the checkpoint checksum. */
static bool rs_state_valid(const RsTensor *t) {
    const uint16_t *emb = t[RS_CK_EMBED].data;
    const float *full = t[RS_CK_EMBED_FP32].data;
    for (size_t i = 0; i < t[RS_CK_EMBED].bytes / 2; ++i)
        if ((emb[i] & 0x7f80u) == 0x7f80u || !isfinite(full[i]) || rs_bf16(full[i]) != emb[i]) return false;
    for (unsigned k = RS_CK_EMBED_VAR; k < RS_CHECKPOINT_TENSORS; ++k) {
        const float *x = t[k].data;
        for (size_t i = 0; i < t[k].bytes / 4; ++i)
            if (!isfinite(x[i]) || (k == RS_CK_EMBED_VAR && x[i] < 0) ||
                (k == RS_CK_POWER && (x[i] < 0 || x[i] > 1))) return false;
    }
    for (unsigned l = 0; l < RS_LAYERS; ++l) {
        const RsTensor *base = t + RS_CK_DENSE + l * RS_WEIGHT_FIELDS;
        const float *w = base[RS_WEIGHT].data, *v = base[RS_VAR].data, *vmax = base[RS_MAXVAR].data;
        for (size_t i = 0; i < base[RS_VAR].bytes / 4; ++i)
            if (v[i] < 0 || vmax[i] < v[i] || (rs_bf16(w[i]) & 0x7f80u) == 0x7f80u) return false;
    }
    return true;
}

static void rs_embedding_name(char *arch, size_t len, const RsConfig *c) {
    uint32_t mean, std;
    memcpy(&mean, &c->dense_mean, sizeof(mean));
    memcpy(&std, &c->dense_std, sizeof(std));
    snprintf(arch, len, "embedding.d%u.h%u.f%u.p%u.m%08x.s%08x.weight",
             c->dense, c->hidden, c->features, c->pool, mean, std);
}

/* Transfer all weight and optimizer tensors. A partial file never reaches HBM. */
static bool rs_engine_state(RsEngine *e, const RsConfig *c, bool save) {
    const char *path = save ? c->ckpt_save : c->ckpt_load;
    RsTensor t[RS_CHECKPOINT_TENSORS];
    size_t offset[RS_CHECKPOINT_TENSORS];
    char arch[120];
    rs_embedding_name(arch, sizeof(arch), c);
    rs_tensors(t, offset, c, &e->plan, arch);
    bool ok = true;
    for (unsigned k = 0; k < RS_CHECKPOINT_TENSORS; ++k) {
        t[k].data = calloc(1, t[k].bytes);
        if (!t[k].data) ok = false;
    }
    RsApi *a = &e->api;
    if (ok && save) {
        RsRank *r = &e->rank[0];
        ok = rs_status("cuCtxSetCurrent", a->current(r->ctx));
        for (unsigned k = 0; ok && k < RS_CHECKPOINT_TENSORS; ++k)
            ok = rs_status("cuMemcpyDtoH", a->download(t[k].data, rs_at(r, offset[k]), t[k].bytes));
        if (ok) ok = rs_state_valid(t) && rs_checkpoint(path, true, t, RS_CHECKPOINT_TENSORS);
    } else if (ok) {
        if (!path) rs_initialize(t, c, &e->plan);
        else ok = rs_checkpoint(path, false, t, RS_CHECKPOINT_TENSORS) && rs_state_valid(t);
        for (uint32_t i = 0; ok && i < c->gpu_count; ++i) {
            RsRank *r = &e->rank[i];
            if (!(ok = rs_status("cuCtxSetCurrent", a->current(r->ctx)))) break;
            for (unsigned k = 0; ok && k < RS_CHECKPOINT_TENSORS; ++k)
                ok = rs_status("cuMemcpyHtoD", a->upload(rs_at(r, offset[k]), t[k].data, t[k].bytes));
            /* Pageable uploads use the default stream. Explicitly complete
             * them before nonblocking compute or freeing the host state. */
            ok = rs_status("cuCtxSynchronize", a->sync_ctx()) && ok;
        }
    }
    for (unsigned k = 0; k < RS_CHECKPOINT_TENSORS; ++k) free(t[k].data);
    if (!ok) fprintf(stderr, "could not %s %s\n", save ? "save" : "load", path ? path : "initial weights");
    return ok;
}

static bool rs_fp8_forward(RsApi *a, RsRank *r, const RsPlan *p, const RsLayer *l,
                           unsigned layer, uint32_t batch, CUdeviceptr w, CUdeviceptr x, CUdeviceptr out) {
    CUdeviceptr ma = rs_at(r, p->amax_a), mb = rs_at(r, p->amax_b);
    CUdeviceptr qa = rs_at(r, p->fp8_a), qb = rs_at(r, p->fp8_b);
    uint32_t nx = l->nx, nw = l->nw, ny = l->ny, k = l->k, n = l->n, yes = 1, no = 0;
    RS_CALL(a->memset32(ma, 0, 1, r->compute));
    RS_CALL(a->memset32(mb, 0, 1, r->compute));
    return rs_launch(a, r, r->fp8_fn[RS_AMAX], nx, (void *[]){&x, &ma, &nx}) &&
           rs_launch(a, r, r->fp8_fn[RS_AMAX], nw, (void *[]){&w, &mb, &nw}) &&
           rs_launch(a, r, r->fp8_fn[RS_QUANT], nx, (void *[]){&x, &qa, &ma, &nx, &k, &batch, &no}) &&
           rs_launch(a, r, r->fp8_fn[RS_QUANT], nw, (void *[]){&w, &qb, &mb, &nw, &n, &k, &yes}) &&
           rs_gemm_run(a, r->lt, &r->fp8_forward[layer], qb, qa, out, rs_at(r, p->workspace), r->compute) &&
           rs_launch(a, r, r->fp8_fn[RS_UNSCALE], ny, (void *[]){&out, &ma, &mb, &ny});
}

static bool rs_pack(RsApi *a, RsRank *r, CUdeviceptr x, CUdeviceptr y,
                    uint32_t n, uint32_t width, uint32_t stride) {
    return rs_launch(a, r, r->fn[RS_PACK], n, (void *[]){&x, &y, &n, &width, &stride});
}

static bool rs_norm(RsApi *a, RsRank *r, const RsLayer *l, uint32_t batch, CUdeviceptr grad, bool back) {
    CUdeviceptr x = rs_at(r, l->pre), y = rs_at(r, back ? l->dy : l->act), stats = rs_at(r, l->stats);
    uint32_t width = l->width, stride = l->n, mode = back;
    return rs_status("rs_norm", a->launch(r->fn[RS_NORM], batch, 1, 1, 32, 1, 1, 0, r->compute,
                                          (void *[]){&x, &y, &grad, &stats, &width, &stride, &mode}, NULL));
}

static bool rs_forward(RsApi *a, RsRank *r, const RsConfig *c, const RsPlan *p) {
    CUdeviceptr raw = rs_at(r, p->raw), ids = raw + p->id_offset, wemb = rs_at(r, p->emb);
    CUdeviceptr buckets = rs_at(r, p->buckets);
    CUdeviceptr x = rs_at(r, p->input), workspace = rs_at(r, p->workspace);
    uint32_t nx = p->layers[0].nx, k = p->layers[0].k, dense = c->dense, dim = c->dim;
    uint32_t width = p->input_width, rows = c->rows, batch = c->batch, pool = c->pool;
    float mean = c->dense_mean, inv = 1.0f / c->dense_std;
    uint32_t count = p->ids;
    if (!rs_launch(a, r, r->fn[RS_HASH], count, (void *[]){&ids, &buckets, &count, &rows}) ||
        !rs_launch(a, r, r->fn[RS_IN], nx, (void *[]){&raw, &buckets, &wemb, &x, &nx, &k, &dense,
                                                    &dim, &width, &rows, &batch, &pool, &mean, &inv})) return false;
    for (unsigned i = 0; i < RS_LAYERS; ++i) {
        const RsLayer *l = &p->layers[i];
        CUdeviceptr w = rs_at(r, l->packed), out = rs_at(r, l->pre);
        if (!rs_pack(a, r, rs_at(r, l->w[RS_WEIGHT]), w, l->nw, l->width, l->n)) return false;
        if (r->fp8) {
            if (!rs_fp8_forward(a, r, p, l, i, batch, w, x, out)) return false;
        } else if (!rs_gemm_run(a, r->lt, &r->forward[i], w, x, out, workspace, r->compute)) return false;
        if (i + 1 < RS_LAYERS) {
            x = rs_at(r, l->act);
            if (!rs_norm(a, r, l, batch, 0, false)) return false;
        }
    }
    return true;
}

static bool rs_backward(RsApi *a, RsRank *r, const RsConfig *c, const RsPlan *p) {
    const RsLayer *last = &p->layers[RS_LAYERS - 1];
    CUdeviceptr raw = rs_at(r, p->raw), labels = raw + p->labels, weights = raw + p->weights;
    CUdeviceptr dy = rs_at(r, last->dy), logits = rs_at(r, last->pre), dx = rs_at(r, p->dx);
    CUdeviceptr workspace = rs_at(r, p->workspace);
    uint32_t batch = c->batch, stride = last->n;
    if (!rs_launch(a, r, r->fn[RS_LOSS], batch, (void *[]){&logits, &labels, &weights, &dy, &batch, &stride})) return false;
    for (unsigned i = RS_LAYERS; i-- > 0;) {
        const RsLayer *l = &p->layers[i], *prev = i ? &p->layers[i-1] : NULL;
        CUdeviceptr x = rs_at(r, prev ? prev->act : p->input);
        if (!rs_gemm_run(a, r->lt, &r->dw[i], dy, x, rs_at(r, l->g), workspace, r->compute) ||
            !rs_gemm_run(a, r->lt, &r->dx[i], rs_at(r, l->packed), dy, dx, workspace, r->compute)) return false;
        if (prev) {
            dy = rs_at(r, prev->dy);
            if (!rs_norm(a, r, prev, batch, dx, true)) return false;
        }
    }
    CUdeviceptr ids = rs_at(r, p->buckets), head = rs_at(r, p->head), links = rs_at(r, p->links);
    CUdeviceptr sg = rs_at(r, p->emb_grad);
    uint32_t bags = p->bags, rows = c->rows, pool = c->pool, n = p->embeddings, dim = c->dim;
    uint32_t dense = c->dense, k = p->layers[0].k;
    RS_CALL(a->memset32(head, UINT32_MAX, p->rows, r->compute));
    return rs_launch(a, r, r->fn[RS_LINKS], bags, (void *[]){&ids, &head, &links, &bags, &batch, &pool, &rows}) &&
           rs_launch(a, r, r->fn[RS_SGRAD], n, (void *[]){&head, &links, &dx, &sg, &n, &dim, &rows, &pool,
                                                       &batch, &dense, &k});
}

static bool rs_update(RsApi *a, RsRank *r, const RsConfig *c, const RsPlan *p) {
    CUdeviceptr power = rs_at(r, p->power), error = rs_at(r, p->update_error);
    RS_CALL(a->memset32(error, 0, 1, r->compute));
    /* Only one thread may advance the optimizer clock. */
    RS_CALL(a->launch(r->fn[RS_POWER], 1, 1, 1, 1, 1, 1, 0, r->compute, (void *[]){&power}, NULL));
    const RsLayer *first = &p->layers[0];
    CUdeviceptr w = rs_at(r, first->w[RS_WEIGHT]), g = rs_at(r, p->grads), m = rs_at(r, first->w[RS_MOMENT]);
    CUdeviceptr v = rs_at(r, first->w[RS_VAR]), max = rs_at(r, first->w[RS_MAXVAR]);
    uint32_t n = p->dense_words;
    float lr = c->lr;
    if (!rs_launch(a, r, r->fn[RS_ADAM], n, (void *[]){&w, &g, &m, &v, &max, &power, &error, &n, &lr})) return false;
    CUdeviceptr full = rs_at(r, p->emb_fp32);
    w = rs_at(r, p->emb); g = rs_at(r, p->emb_grad); v = rs_at(r, p->emb_var);
    uint32_t dim = c->dim;
    lr = c->sparse_lr;
    return rs_status("rs_adagrad", a->launch(r->fn[RS_ADAGRAD], p->rows, 1, 1, 32, 1, 1, 0, r->compute,
                                             (void *[]){&w, &full, &g, &v, &error, &dim, &lr}, NULL));
}

static bool rs_compute(RsApi *a, RsRank *r, const RsConfig *c, const RsPlan *p) {
    return rs_forward(a, r, c, p) && (!c->train || (rs_backward(a, r, c, p) && rs_update(a, r, c, p)));
}

static bool rs_capture(RsApi *a, RsRank *r, const RsConfig *c, const RsPlan *p) {
    CUgraph graph = NULL;
    RS_CALL(a->capture(r->compute, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL));
    bool ok = rs_compute(a, r, c, p);
    /* End capture even after a failed launch, before releasing any resources. */
    bool ended = rs_status("cuStreamEndCapture", a->end_capture(r->compute, &graph));
    ok = ok && ended && graph && rs_status("cuGraphInstantiateWithFlags", a->instantiate(&r->graph, graph, 0));
    if (graph) a->graph_destroy(graph);
    return ok;
}

static bool rs_engine_open(RsEngine *e, const RsConfig *c) {
    RsApi *a = &e->api;
    if (!rs_api_cuda(a, c->graph) || !rs_api_lt(a)) return false;
    if (c->gpu_count > 1 && c->train && !rs_api_nccl(a)) return false;
    e->fp8 = c->fp8;
    for (uint32_t i = 0; i < c->gpu_count; ++i) {
        if (!rs_rank_prepare(a, &e->rank[i], c, &e->plan, i)) return false;
        e->fp8 = e->fp8 && e->rank[i].fp8;
    }
    for (uint32_t i = 0; i < c->gpu_count; ++i) e->rank[i].fp8 = e->fp8;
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
        if (!rs_forward(a, r, c, p) || (c->train && !rs_backward(a, r, c, p))) return false;
        RS_CALL(a->sync(r->compute));
        if (!rs_capture(a, r, c, &e->plan)) return false;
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
        else if (ddp) {
            if (!rs_forward(a, r, c, p) || !rs_backward(a, r, c, p)) return false;
        } else if (!rs_compute(a, r, c, p)) return false;
    }
    if (ddp && !rs_reduce(e, c->gpu_count)) return false;
    for (uint32_t i = 0; i < c->gpu_count; ++i) {
        RsRank *r = &e->rank[i];
        const RsLayer *last = &p->layers[RS_LAYERS - 1];
        RS_CALL(a->current(r->ctx));
        if (ddp && !rs_update(a, r, c, p)) return false;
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
        for (unsigned j = 0; j < RS_LAYERS; ++j) {
            rs_gemm_close(a, &r->fp8_forward[j]); rs_gemm_close(a, &r->forward[j]);
            rs_gemm_close(a, &r->dw[j]); rs_gemm_close(a, &r->dx[j]);
        }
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
