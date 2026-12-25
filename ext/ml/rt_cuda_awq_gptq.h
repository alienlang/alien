#ifndef ALIEN_ML_RT_CUDA_AWQ_GPTQ_H
#define ALIEN_ML_RT_CUDA_AWQ_GPTQ_H

/* AWQ/GPTQ W4A16: the W2G and W8F leaves own slot, slice and launch plans.
 * This boundary resolves handles and runs the transfers and generated sm_80+ PTX on the active stream. */
#include "rt_common.h"
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_awq_gptq_ptx.h"
#endif

enum {
    RT_AWQ_FN_REPACK_AWQ_QW, RT_AWQ_FN_REPACK_AWQ_SZ, RT_AWQ_FN_REPACK_GPTQ_QW, RT_AWQ_FN_REPACK_GPTQ_SZ,
    RT_AWQ_FN_PERMUTE_X, RT_AWQ_FN_DEQUANT, RT_AWQ_FN_X_GSUM, RT_AWQ_FN_GEMV_M1,
    RT_AWQ_FN_GEMM_M16, RT_AWQ_FN_GEMM_M32, RT_AWQ_FN_GEMM_M64, RT_AWQ_FN_GEMM_F32,
    RT_AWQ_FN_QKNORM_ROPE_FP8, RT_AWQ_NFNS
};
_Static_assert(RT_AWQ_FN_REPACK_GPTQ_QW == 2 && RT_AWQ_FN_GEMV_M1 == 7 && RT_AWQ_FN_GEMM_M16 == 8 &&
               RT_AWQ_FN_GEMM_M32 == 9 && RT_AWQ_FN_GEMM_M64 == 10 && RT_AWQ_FN_GEMM_F32 == 11, "W2G kernel ids");
static const char *const RT_AWQ_NAMES[RT_AWQ_NFNS] = {
    "awq_repack_qweight", "awq_repack_scales_zeros", "gptq_repack_qweight", "gptq_repack_scales_zeros",
    "awq_permute_x", "awq_w4_dequant", "awq_x_gsum_bf16", "awq_w4_gemv_m1", "awq_w4_gemm_m16",
    "awq_w4_gemm_m32", "awq_w4_gemm_m64", "awq_w4_gemm_f32", "awq_qknorm_rope_kv_write_fp8",
};

#define RT_AWQ_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

/* Pinned C-ABI structs matching ext/ml/kernels/rt_w2g_awq_leaves.aln (w2ga_as_*). */
typedef struct { uint64_t ptr; int64_t numel; uint64_t nbytes, off_elems, meta; } W2gAwqSlot;
typedef struct { int64_t p0, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11; } W2gAwqIn;
typedef struct { int64_t v0, v1, v2, v3, v4, v5, v6, v7; } W2gAwqOut;
typedef struct { int64_t sliced; uint64_t r0, nr, c0, nc; int64_t pfx_len; } W2gAwqTokOut;
typedef struct {
    int64_t w_rank; uint64_t w_s0, w_s1; int64_t w_dt;
    int64_t z_rank; uint64_t z_s0, z_s1; int64_t z_dt;
    int64_t s_rank; uint64_t s_s0, s_s1; int64_t s_dt;
} W2gAwqStMeta;
_Static_assert(sizeof(W2gAwqSlot) == 40 && offsetof(W2gAwqSlot, ptr) == 0 && offsetof(W2gAwqSlot, numel) == 8 &&
                   offsetof(W2gAwqSlot, nbytes) == 16 && offsetof(W2gAwqSlot, off_elems) == 24 &&
                   offsetof(W2gAwqSlot, meta) == 32 &&
                   sizeof(W2gAwqIn) == 96 && offsetof(W2gAwqIn, p11) == 88 &&
                   sizeof(W2gAwqOut) == 64 && offsetof(W2gAwqOut, v0) == 0 && offsetof(W2gAwqOut, v1) == 8 &&
                   offsetof(W2gAwqOut, v2) == 16 && offsetof(W2gAwqOut, v3) == 24 && offsetof(W2gAwqOut, v4) == 32 &&
                   offsetof(W2gAwqOut, v5) == 40 && offsetof(W2gAwqOut, v6) == 48 && offsetof(W2gAwqOut, v7) == 56 &&
                   sizeof(W2gAwqTokOut) == 48 && offsetof(W2gAwqTokOut, pfx_len) == 40 &&
                   sizeof(W2gAwqStMeta) == 96 && offsetof(W2gAwqStMeta, s_dt) == 88,
               "W2gAwq ABI layout mismatch");

typedef struct { uint64_t dst_off, file_off, slice_len; } W8fAwqPreadSlice;
typedef struct { uint64_t nr, nc, qw_bytes, qz_bytes, sc_bytes; int64_t sdt; } W8fAwqProjIn;
typedef struct { uint64_t row_off, gx1, gx2, u_n; } W8fAwqProjOut;
_Static_assert(sizeof(W8fAwqPreadSlice) == 24 && offsetof(W8fAwqPreadSlice, dst_off) == 0 &&
                   offsetof(W8fAwqPreadSlice, file_off) == 8 && offsetof(W8fAwqPreadSlice, slice_len) == 16 &&
                   sizeof(W8fAwqProjIn) == 48 && offsetof(W8fAwqProjIn, nr) == 0 && offsetof(W8fAwqProjIn, nc) == 8 &&
                   offsetof(W8fAwqProjIn, qw_bytes) == 16 && offsetof(W8fAwqProjIn, qz_bytes) == 24 &&
                   offsetof(W8fAwqProjIn, sc_bytes) == 32 && offsetof(W8fAwqProjIn, sdt) == 40 &&
                   sizeof(W8fAwqProjOut) == 32 && offsetof(W8fAwqProjOut, row_off) == 0 &&
                   offsetof(W8fAwqProjOut, gx1) == 8 && offsetof(W8fAwqProjOut, gx2) == 16 &&
                   offsetof(W8fAwqProjOut, u_n) == 24 &&
                   DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "W8fAwq ABI layout mismatch");

#ifndef ALIEN_ML_HAVE_W8F_SHAMPOO_PRETRAIN_LEAVES
#error "rt_cuda_awq_gptq.h requires -DALIEN_ML_HAVE_W8F_SHAMPOO_PRETRAIN_LEAVES and rt_w8f_shampoo_pretrain_leaves_c.o"
#endif
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W2G_LEAVES)
#error "rt_cuda_awq_gptq.h requires -DALIEN_ML_HAVE_W2G_LEAVES and rt_w2g_awq_leaves.o when built with generated PTX"
#endif

#ifdef ALIEN_ML_HAVE_W2G_LEAVES
#define AWQ_ERR_ARGS errcode, errbuf, errsz
#define AWQ_FAIL(...) do { RT_AWQ_ERR(__VA_ARGS__); return -1; } while (0)
#define AWQ_REJECT(...) do { RT_AWQ_ERR(__VA_ARGS__); return false; } while (0)
#define AWQ_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define AWQ_OUT(x) (uint8_t *)&(x), (int64_t)sizeof(x)

typedef struct { int64_t fn, gx, gy, gz, bx, perm, gsum, sem, input32, output32, splits; } W2gAwqLaunch;
_Static_assert(sizeof(W2gAwqLaunch) == 88 && offsetof(W2gAwqLaunch, splits) == 80, "AWQ launch layout");
#define AWQ_SRC const uint8_t *, int64_t
#define AWQ_DST uint8_t *, int64_t
#define AWQ_LEAF(name, ...) extern __attribute__((visibility("hidden"))) int64_t w2ga_as_##name(__VA_ARGS__)
AWQ_LEAF(split_policy, int64_t, int64_t, int64_t, int64_t);
AWQ_LEAF(gemm_launch, AWQ_SRC, AWQ_SRC, AWQ_SRC, AWQ_DST);
AWQ_LEAF(repack_launch, int64_t, int64_t, int64_t, int64_t, AWQ_DST);
AWQ_LEAF(perm_route, int64_t, int64_t, int64_t);
AWQ_LEAF(perm_matches, AWQ_SRC, AWQ_SRC, int64_t);
AWQ_LEAF(gidx_covers, AWQ_SRC);
AWQ_LEAF(st_destinations, AWQ_SRC, int64_t, int64_t, int64_t);
AWQ_LEAF(projection, AWQ_SRC, AWQ_SRC, int64_t, AWQ_DST);
AWQ_LEAF(storage_plan, AWQ_SRC, AWQ_DST);
AWQ_LEAF(f16_to_f32_bits, int64_t);
AWQ_LEAF(bf16_to_f32_bits, int64_t);
AWQ_LEAF(scale_dt_code, int64_t);
AWQ_LEAF(w4t_packed_words, int64_t, int64_t);
AWQ_LEAF(range_overlap, int64_t, int64_t, int64_t, int64_t);
AWQ_LEAF(build_perm, AWQ_SRC, AWQ_DST, AWQ_DST);
AWQ_LEAF(parse_sym_tok, AWQ_SRC, AWQ_DST, AWQ_DST);
AWQ_LEAF(check_sym_qzeros, AWQ_SRC, int64_t);
AWQ_LEAF(check_sym_gidx, AWQ_SRC, int64_t, int64_t);
AWQ_LEAF(transpose_scales_row, AWQ_SRC, AWQ_DST, AWQ_SRC);
AWQ_LEAF(plan, int64_t, int64_t, int64_t, int64_t, AWQ_DST);
AWQ_LEAF(repack_validate, AWQ_SRC, AWQ_SRC, AWQ_DST);
AWQ_LEAF(w4_gemm_validate, AWQ_SRC, AWQ_SRC, AWQ_DST);
AWQ_LEAF(w4_dequant_validate, AWQ_SRC, int64_t, int64_t, AWQ_DST);
AWQ_LEAF(qknorm_rope_fp8_validate, AWQ_SRC, AWQ_SRC, AWQ_DST);
AWQ_LEAF(symgptq_moe_plan, AWQ_SRC, AWQ_SRC, AWQ_DST);
AWQ_LEAF(st_proj_check, AWQ_SRC, AWQ_SRC, AWQ_DST);
AWQ_LEAF(strided_off_plan, AWQ_SRC, AWQ_DST);
#undef AWQ_LEAF
#undef AWQ_SRC
#undef AWQ_DST

extern int64_t w8f_awq_classify_verb(const uint8_t *verb, int64_t vlen, int64_t nargs);
extern int64_t w8f_awq_pread_partition(int64_t total_len, int64_t off, uint8_t *out_jobs, int64_t olen);
extern int64_t w8f_awq_pipe_chunk_plan(int64_t map_len, int64_t off, int64_t nbytes, int64_t done, int64_t chunk_max, uint8_t *out, int64_t olen);
extern int64_t w8f_awq_parse_slot_off(const uint8_t *tok, int64_t tlen, uint8_t *out, int64_t olen);
extern int64_t w8f_awq_fill_ident_perm(uint8_t *dst, int64_t dlen, int64_t k);
extern int64_t w8f_awq_st_batch_plan(const uint8_t *projs, int64_t plen, int64_t np, int64_t mode, int64_t gsz,
                                     int64_t zbias, const uint8_t *dst_slots, int64_t dlen, uint8_t *out_plan,
                                     int64_t oplen, uint8_t *out_projs, int64_t oproj_len);
extern int64_t w8f_awq_sym_row_off(int64_t base_off, int64_t g, int64_t row_bytes, int64_t col0_bytes,
                                   int64_t read_bytes, int64_t map_len, uint8_t *out_off, int64_t olen);
extern int64_t w8f_awq_gemm_launch_plan(const uint8_t *in, int64_t ilen, int64_t mg, uint8_t *out, int64_t olen);
extern int64_t w8f_awq_repack_slice_plan(int64_t nr, int64_t nc, int64_t copy_b, uint8_t *out, int64_t olen);
extern int64_t w8f_awq_moe_expert_offs(const uint8_t *in, int64_t ilen, uint8_t *out, int64_t olen);

static inline W2gAwqSlot w2ga_pack_slot(const RtSlot *s, uint64_t off) {
    if (!s) return (W2gAwqSlot){.off_elems = off};
    return (W2gAwqSlot){s->dev_ptr, s->numel, s->nbytes, off, ((unsigned)s->dtype & 255u) | 256u};
}
static inline W2gAwqStMeta w2ga_pack_st_meta(const RtStTensor *tw, const RtStTensor *tz, const RtStTensor *ts) {
    W2gAwqStMeta m = {tw->rank, tw->shape[0], tw->shape[1], rt_st_dtypes[tw->dtype].rt,
                      tz->rank, tz->shape[0], tz->shape[1], rt_st_dtypes[tz->dtype].rt,
                      ts->rank, ts->shape[0], ts->shape[1], rt_st_dtypes[ts->dtype].rt};
    return m;
}
static inline int64_t w2ga_f64_bits(double v) { uint64_t u = 0; memcpy(&u, &v, sizeof(u)); return (int64_t)u; }

/* kind = weight, zero or scale. The same logical slice is used for all three tensors. */
static bool rt_awq_storage(const RtStFile *f, int index, int kind, bool gptq, uint64_t r, uint64_t n,
                           uint64_t c, uint64_t k, W2gAwqOut *plan) {
    const RtStTensor *t = &f->tensors[index];
    W2gAwqIn in = {.p0 = kind, gptq, r, n, c, k, t->shape[1], rt_st_dtypes[t->dtype].size,
                   f->shards[t->shard].data_off, t->begin};
    return !w2ga_as_storage_plan(AWQ_IN(in), AWQ_OUT(*plan));
}

/* True when work can run on a stream other than the session default. */
static bool rt_awq_side_stream(const RtState *st) {
    const RtCudaStreamsState *ss = st->streams_state;
    return st->dlpack_stream_active || st->cu.aux_forked || (ss && ss->default_stream != st->cu.stream);
}

/* Scratch needs a healthy session. An open capture may only use scratch owned by a runtime graph, so captures that the
 * caller or a plan opened are rejected instead of recording an address the runtime can later free. */
static bool rt_awq_ready(RtState *st, bool graph_ok, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    int capture = rt_cuda_capture_state(st);
    if (!capture && !st->cu.cuStreamIsCapturing && st->cu.cuStreamGetCaptureInfo_v2) {
        CUresult r = st->cu.cuStreamGetCaptureInfo_v2(st->cu.stream, &capture, NULL, NULL, NULL, NULL);
        if (r != CUDA_SUCCESS) capture = r == (CUresult)906 ? 1 : -1; /* 906: implicit capture, as rt_cuda_capture_state */
    }
    if (capture < 0) st->poisoned = true;
    if (st->poisoned) AWQ_REJECT("ERR_SESSION_POISONED", "%s: CUDA session is poisoned", verb);
    if (capture > 0 && !(graph_ok && st->cu.is_capturing && st->cu.capturing_gid > 0))
        AWQ_REJECT("ERR_CAPTURE", "%s: scratch is unavailable during this stream capture", verb);
    return true;
}

/* Joins every stream that may still use session-wide scratch, including the ones the stream table does not track. */
static bool rt_awq_join(RtState *st, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_awq_ready(st, false, verb, AWQ_ERR_ARGS)) return false;
    bool ok = rt_cu_pool_join(st), use[3] = {st->cu.aux_forked, st->cu.aux_forked, st->dlpack_stream_active};
    CUstream extra[3] = {st->cu.aux_stream, st->cu.aux_saved_stream, st->dlpack_saved_stream};
    for (int i = 0; ok && i < 3; ++i) {
        if (!use[i] || extra[i] == st->cu.stream) continue;
        ok = st->cu.cuStreamSynchronize(extra[i]) == CUDA_SUCCESS;
        if (!ok) st->poisoned = true;
    }
    if (!ok) AWQ_REJECT(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "%s: scratch stream join failed", verb);
    return true;
}

/* Frees session-wide scratch. Graph scratch lives until CGRAPH_FREE. */
static bool rt_awq_trim_scratch(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr *ps[4] = {&st->cu.awq_qw_buf, &st->cu.awq_qz_buf, &st->cu.awq_sc_buf, &st->cu.awq_xperm_buf};
    size_t *as[4] = {&st->cu.awq_qw_alloc, &st->cu.awq_qz_alloc, &st->cu.awq_sc_alloc, &st->cu.awq_xperm_alloc};
    if (!rt_awq_ready(st, false, "AWQ_TRIM_SCRATCH", AWQ_ERR_ARGS)) return false;
    if (!(*ps[0] || *ps[1] || *ps[2] || *ps[3])) return true;
    if (!rt_awq_join(st, "AWQ_TRIM_SCRATCH", AWQ_ERR_ARGS)) return false;
    for (int i = 0; i < 4; ++i) {
        if (!*ps[i]) continue;
        rt_cuda_free_dev(st, *ps[i], *as[i]);
        *ps[i] = 0;
        *as[i] = 0;
        if (st->poisoned) AWQ_REJECT("ERR_SESSION_POISONED", "AWQ_TRIM_SCRATCH: scratch release failed");
    }
    return true;
}

static bool rt_awq_ensure_buf(RtState *st, CUdeviceptr *ptr, size_t *alloc, size_t need) {
    if (st->poisoned) return false;
    if (*ptr && *alloc >= need) return true;
    if (*ptr) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS) return false;
        rt_cuda_free_dev(st, *ptr, *alloc);
        *ptr = 0;
        *alloc = 0;
    }
    /* Freeing joins the auxiliary stream, so it can poison the session too. */
    return !st->poisoned && rt_cuda_alloc_dev(st, need, ptr, alloc);
}

/* A buffer that survives a failed growth means its stream could not be drained, not that memory ran out. Nothing was
 * submitted, so this never reports ERR_CUDA, which rt_awq_finish reads as evidence of a submitted transfer. */
static bool rt_awq_scratch(RtState *st, CUdeviceptr *ptr, size_t *alloc, size_t need, const char *verb,
                           char *errcode, char *errbuf, size_t errsz) {
    if (rt_awq_ensure_buf(st, ptr, alloc, need)) return true;
    if (st->poisoned) AWQ_REJECT("ERR_SESSION_POISONED", "%s: CUDA session is poisoned", verb);
    if (*ptr) AWQ_REJECT("ERR_DIST_TIMEOUT", "%s: scratch stream sync failed", verb);
    AWQ_REJECT("ERR_OOM", "%s: scratch device buffer allocation failed", verb);
}

typedef struct {
    int fd;
    uint8_t *dst;
    uint64_t off;
    size_t len;
    bool ok;
} RtAwqPreadJob;

static void *rt_awq_pread_worker(void *arg) {
    RtAwqPreadJob *j = (RtAwqPreadJob *)arg;
    size_t got = 0;
    while (got < j->len) {
        ssize_t n = pread(j->fd, j->dst + got, j->len - got, (off_t)(j->off + got));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { j->ok = false; return NULL; }
        got += (size_t)n;
    }
    j->ok = true;
    return NULL;
}

static bool rt_awq_pread_parallel(int fd, uint8_t *dst, uint64_t off, size_t len) {
    W8fAwqPreadSlice sl[4];
    int64_t njobs = w8f_awq_pread_partition((int64_t)len, (int64_t)off, AWQ_OUT(sl));
    if (njobs <= 0) return false;
    pthread_t th[4];
    bool started[4] = {false, false, false, false};
    RtAwqPreadJob jobs[4];
    for (int i = 0; i < (int)njobs; ++i) {
        jobs[i] = (RtAwqPreadJob){fd, dst + sl[i].dst_off, sl[i].file_off, (size_t)sl[i].slice_len, false};
        if (i > 0) {
            if (pthread_create(&th[i], NULL, rt_awq_pread_worker, &jobs[i]) == 0) started[i] = true;
            else rt_awq_pread_worker(&jobs[i]);
        }
    }
    rt_awq_pread_worker(&jobs[0]);
    bool ok = jobs[0].ok;
    for (int i = 1; i < (int)njobs; ++i) {
        if (started[i]) pthread_join(th[i], NULL);
        ok = ok && jobs[i].ok;
    }
    return ok;
}

static bool rt_awq_pipe_upload(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t nbytes,
                               CUdeviceptr dst, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, AWQ_ERR_ARGS)) return false;
    uint64_t done = 0;
    for (;;) {
        W2gAwqOut ck = {0};
        int64_t prc = w8f_awq_pipe_chunk_plan((int64_t)sh->map_len, (int64_t)off, (int64_t)nbytes, (int64_t)done,
                                              (int64_t)RT_ST_CHUNK, AWQ_OUT(ck));
        if (prc < 0) AWQ_REJECT("ERR_INVALID_ARG", "tensor range outside safetensors mapping");
        if (prc == 0) break;
        if (done == 0) {
            rt_st_pinned_init(st, s);
            if (!s->pinned[0]) return rt_st_upload(st, s, sh, off, nbytes, dst, NULL, AWQ_ERR_ARGS);
        }
        int b = st->cu.awq_pbuf;
        size_t len = (size_t)ck.v1;
        if (!rt_st_wait_buf(st, s, b)) AWQ_REJECT("ERR_SESSION_POISONED", "staged upload event sync failed");
        bool copied = (sh->fd >= 0) ? rt_awq_pread_parallel(sh->fd, (uint8_t *)s->pinned[b], (uint64_t)ck.v0, len)
                                    : rt_st_guarded_copy(s->pinned[b], sh->map + (uint64_t)ck.v0, len);
        if (!copied) AWQ_REJECT("ERR_IO", "safetensors file read failed during load");
        CUresult r = st->cu.cuMemcpyHtoDAsync_v2(dst + done, s->pinned[b], len, st->cu.stream);
        if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
        if (r != CUDA_SUCCESS) {
            st->poisoned = true;
            AWQ_REJECT("ERR_CUDA", "pipelined upload failed: %d", (int)r);
        }
        s->ev_pending[b] = true;
        st->cu.awq_pbuf = b ^ 1;
        done = (uint64_t)ck.v2;
    }
    s->bytes_loaded += nbytes;
    return true;
}

static bool rt_awq_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.awq_mod) return true;
    if (st->cu.is_capturing)
        AWQ_REJECT("ERR_CAPTURE", "AWQ kernels must be loaded before CUDA Graph capture (call AWQ_PREPARE)");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    AWQ_REJECT("ERR_NO_CUDA", "AWQ built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_AWQ_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) AWQ_REJECT("ERR_CUDA", "AWQ module load failed (cuModuleLoadDataEx=%d)", (int)r);
    for (int i = 0; i < RT_AWQ_NFNS; ++i) {
        r = st->cu.cuModuleGetFunction(&st->cu.awq_fn[i], mod, RT_AWQ_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            memset(st->cu.awq_fn, 0, sizeof(st->cu.awq_fn));
            AWQ_REJECT("ERR_CUDA", "AWQ kernel %s lookup failed (%d)", RT_AWQ_NAMES[i], (int)r);
        }
    }
    st->cu.awq_mod = mod;
    return true;
#endif
}

static int rt_awq_launch3(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                          void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.awq_fn[fn], gx, gy, gz, bx, 1, 1, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) AWQ_FAIL("ERR_CUDA", "%s launch failed (CUresult=%d)", RT_AWQ_NAMES[fn], (int)r);
    st->cuda_launches++;
    return 1;
}

static bool rt_awq_build_perm(const int32_t *g_idx, uint32_t K, uint32_t G,
                              int32_t *perm_out, bool *is_identity,
                              char *errcode, char *errbuf, size_t errsz) {
    uint32_t *counts = calloc(G, sizeof(*counts));
    if (!counts) AWQ_REJECT("ERR_OOM", "GPTQ g_idx histogram allocation failed");
    int64_t rc = w2ga_as_build_perm((const uint8_t *)g_idx, (int64_t)K * 4,
                                    (uint8_t *)counts, (int64_t)G * 4,
                                    (uint8_t *)perm_out, (int64_t)K * 4);
    free(counts);
    if (rc < 0) AWQ_REJECT("ERR_INVALID_ARG", "GPTQ g_idx invalid (%d)", (int)rc);
    *is_identity = (rc != 0);
    return true;
}

/* AWQ_PLAN M N K -> "splits ws_elems sem_elems xgsum_elems" */
static int rt_awq_plan(RtState *st, char **a, char *payload, size_t psz,
                       char *errcode, char *errbuf, size_t errsz) {
    int M = 0, N = 0, K = 0;
    int64_t policy;
    if (!rt_parse_int(a[0], &M) || !rt_parse_int(a[1], &N) || !rt_parse_int(a[2], &K) ||
        (policy = w2ga_as_split_policy(M, N, K, 0)) < 0)
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_PLAN expects M>=1 N(%%8) K(%%128)");
    uint32_t sp = policy ? 1u : rt_l3_default_splits(st, M, N, K);
    if (sp == 0u) AWQ_FAIL("ERR_NO_CUDA", "AWQ_PLAN split-K requires -DALIEN_ML_HAVE_W4B_LEAVES");
    W2gAwqOut wo = {0};
    if (w2ga_as_plan(M, N, K, (int64_t)sp, AWQ_OUT(wo)) != 0)
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_PLAN workspace overflow");
    snprintf(payload, psz, "%u %" PRIu64 " %" PRIu64 " %" PRIu64, sp, (uint64_t)wo.v0, (uint64_t)wo.v1, (uint64_t)wo.v2);
    return 1;
}

/* Batch resolves n CUDA slots via rt_l3_slot, packing W2gAwqSlot and optional CUdeviceptr arrays. */
static bool rt_awq_resolve_pack(RtState *st, char **a, unsigned n, uint32_t opt_mask,
                                RtSlot **sl, W2gAwqSlot *wsl, CUdeviceptr *ptrs) {
    for (unsigned i = 0; i < n; ++i) {
        if (!rt_l3_slot(st, a[i], (opt_mask & (1u << i)) != 0u, &sl[i])) return false;
        wsl[i] = w2ga_pack_slot(sl[i], 0);
        if (ptrs) ptrs[i] = sl[i] ? sl[i]->dev_ptr : 0;
    }
    return true;
}

/* Uploads host i32[uK] permutation to dst_dev and synchronizes stream. */
static bool rt_awq_upload_perm_sync(RtState *st, CUdeviceptr dst_dev, const int32_t *h_perm, uint32_t uK, bool *sent,
                                    char *errcode, char *errbuf, size_t errsz) {
    CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(dst_dev, h_perm, (size_t)uK * 4u, st->cu.stream);
    *sent = cr == CUDA_SUCCESS;
    if (cr == CUDA_SUCCESS && (cr = rt_cuda_sync(st)) != CUDA_SUCCESS) st->poisoned = true; /* the copy may still be queued */
    if (cr != CUDA_SUCCESS) AWQ_REJECT("ERR_CUDA", "GPTQ perm upload failed");
    return true;
}

/* Resolves PREFIX.{qweight,qzeros,scales[,g_idx]} in safetensors file f. */
static bool rt_awq_st_lookup_triplet(const RtStFile *f, const char *pfx, bool want_gidx,
                                     int *iw, int *iz, int *isc, int *igi,
                                     char *errcode, char *errbuf, size_t errsz) {
    static const char *const sf[4] = {"qweight", "qzeros", "scales", "g_idx"};
    int *dst[4] = {iw, iz, isc, igi};
    char tname[560];
    *igi = -1;
    for (int k = 0; k < (want_gidx ? 4 : 3); ++k) {
        int n = snprintf(tname, sizeof(tname), "%s.%s", pfx, sf[k]);
        if (n < 0 || (size_t)n >= sizeof(tname)) AWQ_REJECT("ERR_INVALID_ARG", "AWQ_LOAD: tensor prefix too long");
        *dst[k] = rt_st_lookup(f, tname);
    }
    if (*iw < 0 || *iz < 0 || *isc < 0)
        AWQ_REJECT("ERR_NOT_FOUND", "AWQ_LOAD: missing qweight/qzeros/scales for %.200s", pfx);
    return true;
}

/* Optional g_idx metadata: a vector covering [c0, c0 + nc), and nothing else when whole. */
static bool rt_awq_gidx_ok(const RtStFile *f, int index, uint64_t c0, uint64_t nc, bool whole) {
    if (index < 0) return true;
    const RtStTensor *t = &f->tensors[index];
    W2gAwqIn in = {.p0 = t->rank, rt_st_dtypes[t->dtype].rt, t->shape[0], t->begin, t->end, f->shards[t->shard].data_off, c0, nc, whole};
    return w2ga_as_gidx_covers(AWQ_IN(in)) != 0;
}

/* A submitted copy left queued by a failed drain may still use host memory, so abandon it with the poisoned session. */
static void rt_awq_free_host(const RtState *st, void *p, bool submitted) {
    if (!submitted || !st->poisoned) free(p);
}

/* Parses a symmetric GPTQ / sliced AWQ token "PREFIX" or "PREFIX@r0:nr:c0:nc" (percent-decoded prefix). */
static bool rt_awq_parse_sym_tok(const char *tok, char *pfx, size_t pfx_sz, bool *sliced,
                                 uint64_t *r0, uint64_t *nr, uint64_t *c0, uint64_t *nc) {
    W2gAwqTokOut to = {0};
    bool ok = w2ga_as_parse_sym_tok((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)pfx, (int64_t)pfx_sz, AWQ_OUT(to)) != 0;
    if (!ok) to = (W2gAwqTokOut){0};
    *sliced = to.sliced != 0;
    *r0 = to.r0;
    *nr = to.nr;
    *c0 = to.c0;
    *nc = to.nc;
    return ok;
}

/* A fused projection batch shares one input permutation. Check every g_idx before publishing it. */
static bool rt_awq_gptq_perm_prep(RtState *st, RtStState *s, const RtStFile *f, const int *igi, int np,
                                  const RtSlot *gidx, const RtSlot *pout, uint32_t uK, uint32_t uG,
                                  CUdeviceptr *perm_dev, CUdeviceptr *tmp_perm, size_t *tmp_alloc,
                                  char *errcode, char *errbuf, size_t errsz) {
    *perm_dev = 0;
    if (tmp_perm) *tmp_perm = *tmp_alloc = 0;
    bool has_g = gidx != NULL;
    for (int i = 0; igi && i < np; ++i) has_g |= igi[i] >= 0;
    if (!has_g && !pout) return true;
    if (!st->cu.cuMemcpyHtoDAsync_v2 || (gidx && !st->cu.cuMemcpyDtoHAsync_v2))
        AWQ_REJECT("ERR_UNSUPPORTED", "GPTQ permutations require asynchronous CUDA host copies");
    size_t bytes = (size_t)uK * 4u;
    int32_t *h_perm = malloc(bytes), *h_gidx = has_g ? malloc(bytes) : NULL;
    if (!h_perm || (has_g && !h_gidx)) {
        free(h_gidx);
        free(h_perm);
        AWQ_REJECT("ERR_OOM", "GPTQ perm alloc");
    }
    bool is_ident = true, ok = true, sent = false, read = false;
    for (int i = 0; ok && i < np; ++i) {
        bool present = gidx || (igi && igi[i] >= 0);
        if (gidx) {
            ok = read = st->cu.cuMemcpyDtoHAsync_v2(h_gidx, gidx->dev_ptr, bytes, st->cu.stream) == CUDA_SUCCESS;
            if (ok && rt_cuda_sync(st) != CUDA_SUCCESS) {
                st->poisoned = true; /* the copy may still be queued */
                ok = false;
            }
            if (!ok) RT_AWQ_ERR("ERR_CUDA", "GPTQ g_idx readback failed");
        } else if (present) {
            const RtStTensor *tg = &f->tensors[igi[i]];
            const RtStShard *sh = &f->shards[tg->shard];
            ok = rt_st_upload(st, s, sh, sh->data_off + tg->begin, bytes, 0, h_gidx, AWQ_ERR_ARGS);
        }
        if (!ok) break;
        if (i) {
            ok = w2ga_as_perm_matches((uint8_t *)h_perm, bytes, (uint8_t *)h_gidx, present ? bytes : 0, is_ident);
            if (!ok) RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_GPTQ: inconsistent g_idx permutations");
        } else if (present) ok = rt_awq_build_perm(h_gidx, uK, uG, h_perm, &is_ident, AWQ_ERR_ARGS);
        else if (w8f_awq_fill_ident_perm((uint8_t *)h_perm, bytes, uK)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "GPTQ identity perm bounds error");
            ok = false;
        }
    }
    rt_awq_free_host(st, h_gidx, read);
    int64_t route = ok ? w2ga_as_perm_route(is_ident, pout != NULL, tmp_perm != NULL) : 0;
    if (route < 0) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_GPTQ: non-identity g_idx requires perm_out slot");
        ok = false;
    } else if (route) {
        CUdeviceptr dst = pout ? pout->dev_ptr : 0;
        if (route == 3) {
            if (!rt_cuda_alloc_dev(st, bytes, tmp_perm, tmp_alloc)) {
                RT_AWQ_ERR(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", "GPTQ temp perm alloc failed");
                ok = false;
            } else dst = *tmp_perm;
        }
        if (ok) ok = rt_awq_upload_perm_sync(st, dst, h_perm, uK, &sent, AWQ_ERR_ARGS);
        if (ok && route != 1) *perm_dev = dst;
        if (!ok && route == 3 && *tmp_perm) {
            if (!st->poisoned) rt_cuda_free_dev(st, *tmp_perm, *tmp_alloc);
            *tmp_perm = *tmp_alloc = 0;
        }
    }
    rt_awq_free_host(st, h_perm, sent);
    return ok;
}

/* Only the two PTX argument lists differ: GPTQ inserts perm after qw and zbias after G. */
static int rt_awq_repack_pair(RtState *st, bool gptq, const CUdeviceptr *src, CUdeviceptr perm,
                              const CUdeviceptr *dst, uint32_t n, uint32_t k, uint32_t groups, uint32_t total,
                              uint32_t row, uint32_t sdt, uint32_t bias, int64_t gx1, int64_t gx2,
                              char *errcode, char *errbuf, size_t errsz) {
    W2gAwqOut grid;
    if (w2ga_as_repack_launch(gptq, groups, gx1, gx2, AWQ_OUT(grid)))
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ repack: launch grid overflow");
    CUdeviceptr qw = src[0], qz = src[1], sc = src[2], pk = dst[0], so = dst[1], zo = dst[2];
    void *weight[] = {&qw, &perm, &pk, &n, &k, &row};
    void *scale[] = {&qz, &sc, &sdt, &so, &zo, &n, &groups, &bias, &total, &row};
    if (!gptq) {
        weight[1] = &qw;
        scale[7] = &total;
        scale[8] = &row;
    }
    if (rt_awq_launch3(st, grid.v0, grid.v1, grid.v2, 1, 256, weight + !gptq, AWQ_ERR_ARGS) < 0) return -1;
    return rt_awq_launch3(st, grid.v0 + 1, grid.v3, 1, 1, 256, scale, AWQ_ERR_ARGS);
}

/* AWQ_REPACK_AWQ (is_gptq=0: qw qz sc pk so zo N K g roff) and
 * AWQ_REPACK_GPTQ (is_gptq=1: qw qz sc g_idx|0 pk so zo perm|0 N K g zbias roff). */
static int rt_awq_repack(RtState *st, bool is_gptq, char **a, char *errcode, char *errbuf, size_t errsz) {
    const char *verb = is_gptq ? "AWQ_REPACK_GPTQ" : "AWQ_REPACK_AWQ";
    if (st->cu.is_capturing) AWQ_FAIL("ERR_CAPTURE", "%s is not allowed during CUDA Graph capture", verb);
    if (!rt_awq_ready(st, false, verb, AWQ_ERR_ARGS)) return -1;
    RtSlot *sl[8] = {0};
    W2gAwqSlot ws[8];
    CUdeviceptr p[8] = {0};
    int N = 0, K = 0, gsz = 0, zbias = 0, roff = 0;
    unsigned ns = is_gptq ? 8u : 6u;
    bool args_ok = rt_parse_int(a[ns], &N) && rt_parse_int(a[ns + 1], &K) && rt_parse_int(a[ns + 2], &gsz) &&
                   (is_gptq ? (rt_parse_int(a[11], &zbias) && rt_parse_int(a[12], &roff)) : rt_parse_int(a[9], &roff)) &&
                   rt_awq_resolve_pack(st, a, ns, is_gptq ? ((1u << 3) | (1u << 7)) : 0u, sl, ws, p);
    if (!args_ok)
        AWQ_FAIL("ERR_INVALID_ARG", "%s",
                   is_gptq ? "AWQ_REPACK_GPTQ expects qw qz sc g_idx|0 packed sc_out z_out perm_out|0 N(%8) K(%128) g(128) zbias(0|1) row_off(%8)"
                           : "AWQ_REPACK_AWQ expects qw qz sc packed sc_out z_out N(%8) K(%128) g(128) row_off(%8)");
    W2gAwqIn wi = {.p0 = is_gptq ? 1 : 0, N, K, gsz, zbias, roff};
    W2gAwqOut wo = {0};
    if (w2ga_as_repack_validate((const uint8_t *)ws, (int64_t)(ns * sizeof(ws[0])), AWQ_IN(wi), AWQ_OUT(wo)) != 0)
        AWQ_FAIL("ERR_INVALID_ARG", "%s: invalid shape/dtype/alignment/aliasing", verb);
    if (!rt_awq_ensure_module(st, AWQ_ERR_ARGS)) return -1;
    CUdeviceptr perm = 0, tmp = 0;
    size_t alloc = 0;
    if (is_gptq && !rt_awq_gptq_perm_prep(st, NULL, NULL, NULL, 1, sl[3], sl[7], K, wo.v1,
                                           &perm, &tmp, &alloc, AWQ_ERR_ARGS)) return -1;
    int rc = rt_awq_repack_pair(st, is_gptq, p, perm, p + (is_gptq ? 4 : 3), N, K, wo.v1, wo.v2,
                                roff, wo.v0, zbias, wo.v3, wo.v4, AWQ_ERR_ARGS);
    if (tmp) {
        /* After a failed sync queued kernels may still read tmp, so it is abandoned with the session. */
        if (rt_cuda_sync(st) == CUDA_SUCCESS) rt_cuda_free_dev(st, tmp, alloc);
        else st->poisoned = true;
        if (rc > 0 && st->poisoned) AWQ_FAIL("ERR_SESSION_POISONED", "%s: temporary permutation release failed", verb);
    }
    return rc;
}

static const char *rt_awq_st_usage(int mode) {
    if (mode == 3) return "AWQ_LOAD_SAFETENSORS_AWQ_SLICED expects fid pk so zo 128 tok1 [..tok8]";
    return mode == 1 ? "AWQ_LOAD_SAFETENSORS_GPTQ expects fid pk so zo perm|0 128 zbias(0|1) prefix..."
                     : "AWQ_LOAD_SAFETENSORS_AWQ expects fid pk so zo 128 prefix...";
}

/* Shared multi-projection safetensors token/triplet lookup + W8F batch planner.
 * mode: 0=AWQ unsliced, 1=GPTQ unsliced, 2=SYMGPTQ W4 sliced, 3=AWQ sliced. */
static bool rt_awq_st_prepare_projs(RtState *st, int mode, const RtStFile *f, char **toks, int np,
                                    int gsz, int zbias, const RtSlot *pk, const RtSlot *so, const RtSlot *zo,
                                    const RtSlot *pout, int *iw, int *iz, int *isc, int *igi,
                                    uint64_t *r0, uint64_t *nr, uint64_t *c0, uint64_t *nc,
                                    W2gAwqOut *bp, W8fAwqProjOut *pout_p,
                                    char *errcode, char *errbuf, size_t errsz) {
    /* Cheap argument, overlap, and alignment checks run before module load or safetensors lookup. */
    W2gAwqSlot dsts[] = {w2ga_pack_slot(pk, 0), w2ga_pack_slot(so, 0), w2ga_pack_slot(zo, 0), w2ga_pack_slot(pout, 0)};
    int64_t check = w2ga_as_st_destinations(AWQ_IN(dsts), mode, gsz, zbias);
    if (check == -1) AWQ_REJECT("ERR_INVALID_ARG", "%s", rt_awq_st_usage(mode));
    if (check) AWQ_REJECT("ERR_INVALID_ARG", "AWQ_LOAD: overlapping or misaligned destination slots");
    if (!rt_awq_ensure_module(st, AWQ_ERR_ARGS)) return false;
    W8fAwqProjIn pin[8];
    for (int i = 0; i < np; ++i) {
        char pfx[512];
        bool sliced = false;
        const char *pfx_p = toks[i];
        r0[i] = nr[i] = c0[i] = nc[i] = 0;
        if (mode == 2 || mode == 3) {
            if (!rt_awq_parse_sym_tok(pfx_p, pfx, sizeof(pfx), &sliced, &r0[i], &nr[i], &c0[i], &nc[i]))
                AWQ_REJECT("ERR_INVALID_ARG", "AWQ_LOAD: invalid projection token");
            pfx_p = pfx;
        }
        if (!rt_awq_st_lookup_triplet(f, pfx_p, mode == 1 || mode == 2, &iw[i], &iz[i], &isc[i], &igi[i], AWQ_ERR_ARGS))
            return false;
        const RtStTensor *tw = &f->tensors[iw[i]], *tz = &f->tensors[iz[i]], *ts = &f->tensors[isc[i]];
        W2gAwqStMeta stm = w2ga_pack_st_meta(tw, tz, ts);
        W2gAwqIn in = {0, sliced, r0[i], nr[i], c0[i], nc[i], 0, 0, rt_st_dtypes[ts->dtype].size,
                       tw->end - tw->begin, tz->end - tz->begin, ts->end - ts->begin};
        W2gAwqOut proj;
        if (w2ga_as_projection(AWQ_IN(stm), AWQ_IN(in), mode, AWQ_OUT(proj)))
            AWQ_REJECT("ERR_INVALID_ARG", "AWQ_LOAD: bad rank/dtype/shape/slice for %.160s", pfx_p);
        memcpy(&pin[i], &proj, sizeof(pin[i]));
        nr[i] = pin[i].nr;
        nc[i] = pin[i].nc;
    }
    int64_t brc = w8f_awq_st_batch_plan(AWQ_IN(pin), np, mode, gsz, zbias, AWQ_IN(dsts), (uint8_t *)bp, (int64_t)sizeof(*bp),
                                        (uint8_t *)pout_p, (int64_t)(8 * sizeof(*pout_p)));
    if (brc != 0) {
        const char *msg = brc == -1 ? "AWQ_LOAD: invalid args, overlapping, or misaligned destination slots"
                        : brc == -2 ? "AWQ_LOAD: mismatched K or invalid projection dimensions"
                        : brc == -3 ? "AWQ_LOAD: output geometry or launch grid overflow"
                                    : "AWQ_LOAD: destination buffer too small or wrong dtype";
        AWQ_REJECT("ERR_INVALID_ARG", "%s", msg);
    }
    for (int i = 0; (mode == 1 || mode == 2) && i < np; ++i)
        if (!rt_awq_gidx_ok(f, igi[i], c0[i], nc[i], mode == 1))
            AWQ_REJECT("ERR_INVALID_ARG", "%s", mode == 1 ? "AWQ_LOAD_SAFETENSORS_GPTQ: bad g_idx shape/dtype" : "SYMGPTQ: invalid g_idx tensor");
    return true;
}

/* Common entry guard for safetensors-backed AWQ/GPTQ loaders: rejects capture, checks sm_80+, resolves fid. */
static bool rt_awq_st_enter(RtState *st, const char *verb, bool short_msg, const char *fid_tok,
                            RtStState **out_s, RtStFile **out_f, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing)
        AWQ_REJECT("ERR_CAPTURE", "%s %s", verb,
                   short_msg ? "outside capture" : "is not allowed during CUDA Graph capture");
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st))
        AWQ_REJECT("ERR_UNSUPPORTED", "%s %s", verb,
                   short_msg ? "requires sm_80+ CUDA" : "requires an sm_80+ CUDA device");
    if (!rt_awq_ready(st, false, verb, AWQ_ERR_ARGS)) return false;
    *out_s = rt_st_state(st);
    *out_f = (*out_s && fid_tok) ? rt_st_file(*out_s, fid_tok) : NULL;
    return true;
}

/* Claims session-wide upload scratch once a load is fully validated. A side stream first joins earlier users. Every load
 * that ends with a drain then retires earlier staged transfers, so a pending event later means this load queued it. */
static bool rt_awq_begin(RtState *st, RtStState *s, bool drains, const char *verb, char *errcode, char *errbuf, size_t errsz) {
    /* The synchronous fallback runs on the legacy stream, which a non-blocking stream is not ordered with. */
    if (!st->cu.cuMemcpyHtoDAsync_v2) AWQ_REJECT("ERR_UNSUPPORTED", "%s requires asynchronous CUDA host copies", verb);
    bool side = rt_awq_side_stream(st);
    if (side && !rt_awq_join(st, verb, AWQ_ERR_ARGS)) return false;
    if ((side || drains) && (!rt_st_wait_buf(st, s, 0) || !rt_st_wait_buf(st, s, 1)))
        AWQ_REJECT("ERR_SESSION_POISONED", "%s: staged upload event sync failed", verb);
    return true;
}

/* Shared loader tail. Drains queued work even after a partial failure, because upload scratch is session-wide, and
 * poisons the session when that fails. A load rejected before it queued anything neither drains nor poisons. ERR_CUDA
 * covers unpinned uploads, whose failed copy leaves no event. launches is the counter from before the first upload. */
static int rt_awq_finish(RtState *st, RtStState *s, uint64_t launches, bool ok, uint64_t tensors, const char *verb,
                         char *errcode, char *errbuf, size_t errsz) {
    bool queued = ok || st->cuda_launches != launches || s->ev_pending[0] || s->ev_pending[1] || !strcmp(errcode, "ERR_CUDA");
    if (queued && rt_cuda_sync(st) != CUDA_SUCCESS) {
        st->poisoned = true;
        if (ok) AWQ_FAIL("ERR_CUDA", "%s: sync failed", verb);
    }
    if (ok) s->tensors_loaded += tensors;
    return ok ? 1 : -1;
}

/* Unified streaming multi-projection AWQ/GPTQ loader from open safetensors fid (zero CPU dequant!).
 * mode: 0=AWQ unsliced, 1=GPTQ unsliced, 3=AWQ TP-sliced ("PREFIX[@r0:nr:c0:nc]").
 * *done becomes non-negative when uploads start, then counts submitted projections. */
static int rt_awq_load_projs(RtState *st, int mode, const char *verb, char **a, int nargs, int *done,
                             char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = NULL;
    int pfx_start = (mode == 1) ? 7 : 5, min_args = pfx_start + 1;
    if (!rt_awq_st_enter(st, verb, mode == 3, (nargs >= min_args) ? a[0] : NULL, &s, &f, AWQ_ERR_ARGS)) return -1;
    RtSlot *pk = NULL, *so = NULL, *zo = NULL, *pout = NULL;
    int gsz = 0, zbias = 0, np = nargs - pfx_start;
    if (nargs < min_args || !f || np < 1 || np > 8 ||
        !rt_l3_slot(st, a[1], false, &pk) || !rt_l3_slot(st, a[2], false, &so) || !rt_l3_slot(st, a[3], false, &zo))
        AWQ_FAIL("ERR_INVALID_ARG", "%s",
                   mode == 3 ? rt_awq_st_usage(mode) : "AWQ_LOAD_SAFETENSORS: invalid fid/destinations/prefix count");
    if (mode == 1 ? (!rt_l3_slot(st, a[4], true, &pout) || !rt_parse_int(a[5], &gsz) || !rt_parse_int(a[6], &zbias))
                  : !rt_parse_int(a[4], &gsz))
        AWQ_FAIL("ERR_INVALID_ARG", "%s", rt_awq_st_usage(mode));
    int iw[8], iz[8], isc[8], igi[8];
    uint64_t r0[8] = {0}, nr[8] = {0}, c0[8] = {0}, nc[8] = {0};
    W2gAwqOut bp = {0}, sl_pl[8][3];
    W8fAwqProjOut pout_p[8];
    if (!rt_awq_st_prepare_projs(st, mode, f, a + pfx_start, np, gsz, zbias, pk, so, zo, pout, iw, iz, isc, igi,
                                 r0, nr, c0, nc, &bp, pout_p, AWQ_ERR_ARGS))
        return -1;
    if (mode == 3) {
        for (int i = 0; i < np; ++i) {
            int indices[] = {iw[i], iz[i], isc[i]};
            for (int k = 0; k < 3; ++k)
                if (!rt_awq_storage(f, indices[k], k, false, r0[i], nr[i], c0[i], nc[i], &sl_pl[i][k]))
                    AWQ_FAIL("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: shard offset overflow");
        }
    }
    if (!rt_awq_begin(st, s, mode == 3, verb, AWQ_ERR_ARGS) ||
        !rt_awq_scratch(st, &st->cu.awq_qw_buf, &st->cu.awq_qw_alloc, (size_t)bp.v3, "AWQ_LOAD_SAFETENSORS", AWQ_ERR_ARGS) ||
        !rt_awq_scratch(st, &st->cu.awq_qz_buf, &st->cu.awq_qz_alloc, (size_t)bp.v4, "AWQ_LOAD_SAFETENSORS", AWQ_ERR_ARGS) ||
        !rt_awq_scratch(st, &st->cu.awq_sc_buf, &st->cu.awq_sc_alloc, (size_t)bp.v5, "AWQ_LOAD_SAFETENSORS", AWQ_ERR_ARGS))
        return -1;
    CUdeviceptr dst[] = {pk->dev_ptr, so->dev_ptr, zo->dev_ptr};
    CUdeviceptr src[] = {st->cu.awq_qw_buf, st->cu.awq_qz_buf, st->cu.awq_sc_buf};
    uint32_t K = bp.v1, G = bp.v2;
    CUdeviceptr perm_dev = 0;
    if (mode == 1 && !rt_awq_gptq_perm_prep(st, s, f, igi, np, NULL, pout, K, G, &perm_dev, NULL, NULL, AWQ_ERR_ARGS))
        return -1;
    for (int i = *done = 0; i < np; ++i) {
        const RtStTensor *ts[] = {&f->tensors[iw[i]], &f->tensors[iz[i]], &f->tensors[isc[i]]};
        for (int k = 0; k < 3; ++k) {
            const RtStTensor *t = ts[k];
            const RtStShard *sh = &f->shards[t->shard];
            if (mode == 3) {
                const W2gAwqOut *p = &sl_pl[i][k];
                if (!rt_st_upload_strided_rows(st, s, sh, p->v3, p->v4, p->v0, p->v2, p->v1, p->v1,
                                               src[k], AWQ_ERR_ARGS)) return -1;
            } else if (!rt_awq_pipe_upload(st, s, sh, sh->data_off + t->begin, t->end - t->begin,
                                          src[k], AWQ_ERR_ARGS)) return -1;
        }
        W8fAwqProjOut q = pout_p[i];
        if (rt_awq_repack_pair(st, mode == 1, src, perm_dev, dst, q.u_n, K, G, bp.v0, q.row_off,
                               w2ga_as_scale_dt_code(rt_st_dtypes[ts[2]->dtype].rt), zbias, q.gx1, q.gx2, AWQ_ERR_ARGS) < 0) return -1;
        ++*done;
    }
    return 1;
}

/* A side stream joined earlier scratch users in rt_awq_begin and drains its own work here, so no other stream can overwrite
 * queued repack input. Default-stream loads stay pipelined, except for sliced loads, which count tensors only on success. */
static int rt_awq_load_safetensors(RtState *st, int mode, char **a, int nargs, char *errcode, char *errbuf, size_t errsz) {
    const char *verb = (mode == 3) ? "AWQ_LOAD_SAFETENSORS_AWQ_SLICED" : "AWQ_LOAD_SAFETENSORS";
    uint64_t launches = st->cuda_launches;
    int done = -1, rc = rt_awq_load_projs(st, mode, verb, a, nargs, &done, AWQ_ERR_ARGS);
    if (done < 0) return rc;
    RtStState *s = rt_st_state(st);
    if (mode == 3 || rt_awq_side_stream(st)) rc = rt_awq_finish(st, s, launches, rc > 0, 0, verb, AWQ_ERR_ARGS);
    if (rc > 0 || (mode != 3 && !st->poisoned)) s->tensors_loaded += 3u * (uint64_t)done;
    return rc;
}

/* Parses "handle" or "handle+elem_off" for row-sliced AWQ_W4_GEMM calls (zero-copy micro-batching). */
static bool rt_awq_slot_off(RtState *st, const char *tok, bool optional, RtSlot **out, uint64_t *off_elems) {
    *out = NULL;
    *off_elems = 0;
    W2gAwqOut po = {0};
    if (!w8f_awq_parse_slot_off((const uint8_t *)tok, (int64_t)strlen(tok), AWQ_OUT(po))) return false;
    if (po.v0 == 0) return rt_l3_slot(st, tok, optional, out);
    RtSlot *s = rt_lookup_handle(st, (uint64_t)po.v1);
    if (!s || !s->is_cuda || !s->dev_ptr || (uint64_t)po.v2 > (uint64_t)s->numel) return false;
    *out = s;
    *off_elems = (uint64_t)po.v2;
    return true;
}

/* Permuted activations go to graph-private scratch while capturing, never to an eager address, so no warm-up is needed.
 * Eager calls share one session-wide buffer, so a side stream joins earlier users here and drains after its launches. */
static bool rt_awq_perm_scratch(RtState *st, size_t need, CUdeviceptr *dst, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_awq_ready(st, true, "AWQ_W4_GEMM", AWQ_ERR_ARGS)) return false;
    if (st->cu.is_capturing) {
        int gid = st->cu.capturing_gid;
        *dst = gid < RT_MAX_CGRAPHS ? rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].kv_quant_ws, st->cu.stream, need) : 0;
        if (*dst) return true;
        AWQ_REJECT(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM", "AWQ_W4_GEMM: graph scratch allocation failed");
    }
    if ((rt_awq_side_stream(st) && !rt_awq_join(st, "AWQ_W4_GEMM", AWQ_ERR_ARGS)) ||
        !rt_awq_scratch(st, &st->cu.awq_xperm_buf, &st->cu.awq_xperm_alloc, need, "AWQ_W4_GEMM", AWQ_ERR_ARGS)) return false;
    *dst = st->cu.awq_xperm_buf;
    return true;
}

/* *drain reports launches that read session-wide scratch on a side stream. */
static int rt_awq_gemm_run(RtState *st, char **a, bool *drain, char *errcode, char *errbuf, size_t errsz) {
    int M = 0, N = 0, K = 0, sp = 0;
    int64_t policy;
    if (!rt_parse_int(a[10], &M) || !rt_parse_int(a[11], &N) || !rt_parse_int(a[12], &K) ||
        !rt_parse_int(a[13], &sp) || (policy = w2ga_as_split_policy(M, N, K, sp)) < 0)
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_W4_GEMM expects x pk sc zr perm|0 res|0 out ws|0 sem|0 xgsum|0 M N(%%8) K(%%128) splits");
    bool sem_dirty0 = g_rt_l3_sem_dirty;
    RtSlot *sl[10] = {0};
    uint64_t off[10] = {0};
    W2gAwqSlot wsl[10];
    const unsigned opt_m = (1u << 4) | (1u << 5) | (1u << 7) | (1u << 8) | (1u << 9);
    const unsigned off_m = (1u << 0) | (1u << 5) | (1u << 6);
    for (unsigned i = 0; i < 10u; ++i) {
        bool opt = (opt_m & (1u << i)) != 0u;
        bool ok = (off_m & (1u << i)) ? rt_awq_slot_off(st, a[i], opt, &sl[i], &off[i]) : rt_l3_slot(st, a[i], opt, &sl[i]);
        if (!ok) AWQ_FAIL("ERR_STALE_HANDLE", "AWQ_W4_GEMM: invalid handle");
        wsl[i] = w2ga_pack_slot(sl[i], off[i]);
    }
    RtSlot *x = sl[0], *sem = sl[8];
    if (sem && sem == g_rt_l3_sem_slot) {
        bool aliased = false;
        for (int i = 0; i < 10; ++i)
            if (i != 8 && sl[i] == sem) aliased = true;
        if (!aliased) g_rt_l3_sem_dirty = sem_dirty0;
    }
    uint32_t m = M, n = N, k = K;
    uint32_t def_sp = (sp || policy || x->dtype == DT_F32) ? 1u : rt_l3_default_splits(st, m, n, k);
    if (!sp && !def_sp) AWQ_FAIL("ERR_NO_CUDA", "AWQ_W4_GEMM split-K requires -DALIEN_ML_HAVE_W4B_LEAVES");
    W2gAwqIn wi = {.p0 = M, N, K, sp, def_sp, sl[4] != NULL};
    W2gAwqOut wo, gl;
    if (w2ga_as_w4_gemm_validate(AWQ_IN(wsl), AWQ_IN(wi), AWQ_OUT(wo)))
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_W4_GEMM: invalid shape/dtype/alignment/aliasing");
    if (!rt_awq_ensure_module(st, AWQ_ERR_ARGS)) return -1;
    W2gAwqOut pi = {.v0 = wo.v7 | (sl[5] ? 4 : 0), x->dev_ptr, off[0], wsl[5].ptr, off[5], wsl[6].ptr, off[6], wo.v6};
    W2gAwqLaunch launch;
    int64_t rc = w8f_awq_gemm_launch_plan(AWQ_IN(pi), wo.v5, AWQ_OUT(gl));
    if (!rc) rc = w2ga_as_gemm_launch(AWQ_IN(wi), AWQ_IN(wo), AWQ_IN(gl), AWQ_OUT(launch));
    if (rc) AWQ_FAIL("ERR_INVALID_ARG", "AWQ_W4_GEMM: pointer/grid overflow");
    CUdeviceptr px = gl.v0, pr = gl.v1, po = gl.v2;
    uint32_t input32 = launch.input32, output32 = launch.output32, splits = launch.splits;
    if (launch.perm) {
        CUdeviceptr dst;
        if (!rt_awq_perm_scratch(st, gl.v3, &dst, AWQ_ERR_ARGS)) return -1;
        void *args[] = {&px, &dst, &wsl[4].ptr, &m, &k, &input32};
        if (rt_awq_launch3(st, RT_AWQ_FN_PERMUTE_X, launch.perm, 1, 1, 256, args, AWQ_ERR_ARGS) < 0) return -1;
        *drain = !st->cu.is_capturing && rt_awq_side_stream(st);
        px = dst;
    }
    if (launch.gsum) {
        void *args[] = {&px, &wsl[9].ptr, &m, &k};
        if (rt_awq_launch3(st, RT_AWQ_FN_X_GSUM, launch.gsum, 1, 1, 256, args, AWQ_ERR_ARGS) < 0) return -1;
    }
    if (launch.sem && !rt_l3_sem_zero(st, sem->dev_ptr, launch.sem))
        AWQ_FAIL("ERR_CUDA", "AWQ_W4_GEMM: zeroing split-K semaphore failed");
    CUdeviceptr ws = launch.sem ? wsl[7].ptr : 0, pm = launch.sem ? wsl[8].ptr : 0;
    void **params = launch.gsum ? (void *[]){&px, &wsl[1].ptr, &wsl[2].ptr, &wsl[3].ptr, &wsl[9].ptr, &pr, &po,
                                             &ws, &pm, &m, &n, &k, &output32, &splits}
                  : launch.input32 ? (void *[]){&px, &wsl[1].ptr, &wsl[2].ptr, &wsl[3].ptr, &pr, &po, &m, &n, &k, &output32}
                  : (void *[]){&px, &wsl[1].ptr, &wsl[2].ptr, &wsl[3].ptr, &pr, &po, &n, &k, &output32};
    return rt_awq_launch3(st, launch.fn, launch.gx, launch.gy, launch.gz, launch.bx, params, AWQ_ERR_ARGS);
}

/* AWQ_W4_GEMM x packed scales zeros perm|0 residual|0 out ws|0 sem|0 xgsum M N K splits */
static int rt_awq_w4_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    bool drain = false;
    int rc = rt_awq_gemm_run(st, a, &drain, AWQ_ERR_ARGS);
    if (!drain || rt_cuda_sync(st) == CUDA_SUCCESS) return rc;
    st->poisoned = true;
    if (rc > 0) AWQ_FAIL("ERR_CUDA", "AWQ_W4_GEMM: sync failed");
    return rc;
}

/* AWQ_W4_DEQUANT packed scales zeros perm|0 out N K */
static int rt_awq_w4_dequant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[5] = {0};
    W2gAwqSlot wsl[5];
    CUdeviceptr p[5] = {0};
    int N = 0, K = 0;
    if (!rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) || !rt_awq_resolve_pack(st, a, 5u, 1u << 3, sl, wsl, p))
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_W4_DEQUANT expects pk sc zr perm|0 out N(%%8) K(%%128)");
    W2gAwqOut wo = {0};
    if (w2ga_as_w4_dequant_validate(AWQ_IN(wsl), N, K, AWQ_OUT(wo)) != 0)
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_W4_DEQUANT: buffer shape/dtype/alignment/aliasing error");
    if (!rt_awq_ensure_module(st, AWQ_ERR_ARGS)) return -1;
    uint32_t n = (uint32_t)N, k = (uint32_t)K, uout = (uint32_t)wo.v0;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &n, &k, &uout};
    return rt_awq_launch3(st, RT_AWQ_FN_DEQUANT, (unsigned)wo.v1, 1u, 1u, 256u, params, AWQ_ERR_ARGS);
}

/* AWQ_QKNORM_ROPE_KV_WRITE_FP8 qkv qnw knw cos sin slots q_out kc vc ks vs B Hq Hkv D bs eps */
static int rt_awq_qknorm_rope_kv_fp8(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl[11] = {0};
    W2gAwqSlot wsl[11];
    CUdeviceptr p[11] = {0};
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    char *end = NULL;
    double eps = strtod(a[16], &end);
    if (!rt_parse_int(a[11], &B) || !rt_parse_int(a[12], &Hq) || !rt_parse_int(a[13], &Hkv) ||
        !rt_parse_int(a[14], &D) || !rt_parse_int(a[15], &bs) || !end || *end ||
        !rt_awq_resolve_pack(st, a, 11u, 0u, sl, wsl, p))
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_QKNORM_ROPE_KV_WRITE_FP8: bad args");
    W2gAwqIn wi = {.p0 = B, Hq, Hkv, D, bs, w2ga_f64_bits(eps)};
    W2gAwqOut wo = {0};
    if (w2ga_as_qknorm_rope_fp8_validate(AWQ_IN(wsl), AWQ_IN(wi), AWQ_OUT(wo)) != 0)
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_QKNORM_ROPE_KV_WRITE_FP8: dtype/shape/aliasing mismatch");
    if (!rt_awq_ensure_module(st, AWQ_ERR_ARGS)) return -1;
    uint32_t ub = (uint32_t)B, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, unslots = (uint32_t)wo.v0, sc_f16 = (uint32_t)wo.v1;
    float feps = (float)eps;
    void *params[] = {&p[0], &p[1], &p[2], &p[3], &p[4], &p[5], &p[6], &p[7], &p[8], &p[9], &p[10],
                      &ub, &uhq, &uhkv, &ud, &ubs, &unslots, &sc_f16, &feps};
    return rt_awq_launch3(st, RT_AWQ_FN_QKNORM_ROPE_FP8, (unsigned)wo.v2, 1u, 1u, 128u, params, AWQ_ERR_ARGS);
}

static bool rt_awq_sym_read_row(const RtStShard *sh, int64_t base_off, int64_t g, int64_t row_b, int64_t col0_b,
                                int64_t read_b, void *dst, const char *what, char *errcode, char *errbuf, size_t errsz) {
    uint64_t off = 0;
    if (!w8f_awq_sym_row_off(base_off, g, row_b, col0_b, read_b, (int64_t)sh->map_len, AWQ_OUT(off)) ||
        !rt_st_guarded_copy(dst, sh->map + off, (size_t)read_b))
        AWQ_REJECT("ERR_IO", "SYMGPTQ: %s read failed", what);
    return true;
}

/* Validates symmetric GPTQ qzeros == 0x77777777 (z = 7 + 1 = 8) and identity g_idx on [r0..r0+nr, c0..c0+nc). */
static bool rt_awq_symgptq_check_sym(const RtStFile *f, int iz, int igi,
                                     uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc,
                                     char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *tz = &f->tensors[iz];
    const RtStShard *shz = &f->shards[tz->shard];
    if (!rt_st_check_size(shz, AWQ_ERR_ARGS)) return false;
    W2gAwqOut zp;
    if (!rt_awq_storage(f, iz, 1, true, r0, nr, c0, nc, &zp))
        AWQ_REJECT("ERR_INVALID_ARG", "SYMGPTQ: qzeros size overflow");
    uint64_t ng = zp.v4, nzcol = zp.v6;
    uint32_t *zrow = (uint32_t *)malloc((size_t)zp.v1);
    if (!zrow) AWQ_REJECT("ERR_OOM", "SYMGPTQ: qzeros host scratch OOM");
    bool ok = true;
    for (uint64_t g = 0; ok && g < ng; ++g) {
        if (!rt_awq_sym_read_row(shz, zp.v3, (int64_t)g, zp.v0, zp.v2, zp.v1, zrow, "qzeros", AWQ_ERR_ARGS)) {
            ok = false;
            break;
        }
        int64_t bad_j = w2ga_as_check_sym_qzeros((const uint8_t *)zrow, zp.v1, (int64_t)nzcol);
        if (bad_j >= 0) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: non-symmetric qzeros 0x%08x (expected 0x77777777)", zrow[bad_j]);
            ok = false;
            break;
        }
    }
    free(zrow);
    if (!ok || igi < 0) return ok;
    const RtStTensor *tg = &f->tensors[igi];
    const RtStShard *shg = &f->shards[tg->shard];
    if (!rt_st_check_size(shg, AWQ_ERR_ARGS)) return false;
    W2gAwqIn gi_in = {.p0 = 1, nc, 0, c0, 4, shg->data_off, tg->begin};
    W2gAwqOut gp = {0};
    if (!rt_awq_gidx_ok(f, igi, c0, nc, false) ||
        w2ga_as_strided_off_plan(AWQ_IN(gi_in), AWQ_OUT(gp)))
        AWQ_REJECT("ERR_INVALID_ARG", "SYMGPTQ: invalid g_idx tensor");
    int32_t *gi = (int32_t *)malloc((size_t)gp.v1);
    if (!gi) AWQ_REJECT("ERR_OOM", "SYMGPTQ: g_idx host scratch OOM");
    ok = rt_awq_sym_read_row(shg, gp.v3, 0, 0, 0, gp.v1, gi, "g_idx", AWQ_ERR_ARGS);
    if (ok && w2ga_as_check_sym_gidx((const uint8_t *)gi, gp.v1, (int64_t)c0, (int64_t)nc) != 0) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: desc_act / non-identity g_idx not supported");
        ok = false;
    }
    free(gi);
    return ok;
}

/* Reads GPTQ scales [c0/128..+G, r0..+nr] and transposes to W4T [nr, G] f32 in dst_f32. */
static bool rt_awq_symgptq_scales_host(const RtStFile *f, int isc,
                                       uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc,
                                       float *dst_f32, char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *ts = &f->tensors[isc];
    const RtStShard *shs = &f->shards[ts->shard];
    if (!rt_st_check_size(shs, AWQ_ERR_ARGS)) return false;
    int rts = rt_st_dtypes[ts->dtype].rt;
    W2gAwqOut sp;
    if (!rt_awq_storage(f, isc, 2, true, r0, nr, c0, nc, &sp))
        AWQ_REJECT("ERR_INVALID_ARG", "SYMGPTQ: scales size overflow");
    uint64_t ng = sp.v4;
    uint8_t *rowbuf = (uint8_t *)malloc((size_t)sp.v1);
    if (!rowbuf) AWQ_REJECT("ERR_OOM", "SYMGPTQ: scale row OOM");
    int64_t dst_bytes = (int64_t)(nr * ng * 4u);
    bool ok = true;
    for (uint64_t g = 0; ok && g < ng; ++g) {
        W2gAwqIn ti = {.p0 = (int64_t)nr, (int64_t)ng, (int64_t)g, (int64_t)rts};
        if (!rt_awq_sym_read_row(shs, sp.v3, (int64_t)g, sp.v0, sp.v2, sp.v1, rowbuf, "scales", AWQ_ERR_ARGS))
            ok = false;
        else if (w2ga_as_transpose_scales_row(rowbuf, sp.v1, (uint8_t *)dst_f32, dst_bytes, AWQ_IN(ti)) != 0) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: non-finite scale");
            ok = false;
        }
    }
    free(rowbuf);
    return ok;
}

/* Uploads qweight slice [c0/8..+nc/8, r0..+nr] and repacks into W4T L3 packed at (dst_pk, row_off). */
static bool rt_awq_symgptq_repack_slice(RtState *st, RtStState *s, const RtStFile *f, int iw,
                                        uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc,
                                        CUdeviceptr dst_pk, uint32_t row_off,
                                        char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *tw = &f->tensors[iw];
    const RtStShard *shw = &f->shards[tw->shard];
    W2gAwqOut wp = {0}, rp = {0};
    if (!rt_awq_storage(f, iw, 0, true, r0, nr, c0, nc, &wp) ||
        !w8f_awq_repack_slice_plan((int64_t)nr, (int64_t)nc, wp.v1, AWQ_OUT(rp)))
        AWQ_REJECT("ERR_INVALID_ARG", "SYMGPTQ: qweight slice size/grid overflow");
    if (!rt_awq_scratch(st, &st->cu.awq_qw_buf, &st->cu.awq_qw_alloc, (size_t)rp.v1, "SYMGPTQ", AWQ_ERR_ARGS)) return false;
    bool uok = wp.v5
                   ? rt_st_upload(st, s, shw, (uint64_t)wp.v3, (uint64_t)rp.v1, st->cu.awq_qw_buf, NULL, AWQ_ERR_ARGS)
                   : rt_st_upload_strided_rows(st, s, shw, (uint64_t)wp.v3, (uint64_t)rp.v0, (uint64_t)wp.v0,
                                               (uint64_t)wp.v2, (uint64_t)wp.v1, (uint64_t)wp.v1, st->cu.awq_qw_buf, AWQ_ERR_ARGS);
    if (!uok) return false;
    CUdeviceptr perm_dev = 0;
    uint32_t uN = (uint32_t)nr, uK = (uint32_t)nc;
    void *p1[] = {&st->cu.awq_qw_buf, &perm_dev, &dst_pk, &uN, &uK, &row_off};
    return rt_awq_launch3(st, RT_AWQ_FN_REPACK_GPTQ_QW, (unsigned)rp.v2, 1u, 1u, 256u, p1, AWQ_ERR_ARGS) > 0;
}

/* Resolves & validates PREFIX.{qweight,qzeros,scales,g_idx?} for symmetric GPTQ W4. */
static bool rt_awq_symgptq_lookup(const RtStFile *f, const char *pfx, uint64_t exp_n, uint64_t exp_k,
                                  int *iw, int *iz, int *isc, int *igi,
                                  uint64_t *out_n, uint64_t *out_k, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_awq_st_lookup_triplet(f, pfx, true, iw, iz, isc, igi, AWQ_ERR_ARGS)) return false;
    W2gAwqStMeta stm = w2ga_pack_st_meta(&f->tensors[*iw], &f->tensors[*iz], &f->tensors[*isc]);
    W2gAwqIn stin = {.p0 = 1, 0, 0, 0, 0, 0, (int64_t)exp_n, (int64_t)exp_k};
    W2gAwqOut sto = {0};
    if (w2ga_as_st_proj_check(AWQ_IN(stm), AWQ_IN(stin), AWQ_OUT(sto)) != 0)
        AWQ_REJECT("ERR_INVALID_ARG", "SYMGPTQ: bad rank/dtype/shape for %.200s", pfx);
    *out_n = (uint64_t)sto.v0;
    *out_k = (uint64_t)sto.v1;
    return true;
}

/* AWQ_LOAD_SYMGPTQ_W4 fid packed scales tok1 [tok2 ...]:
 * Repacks 1..8 sliced symmetric GPTQ projections ("PREFIX[@r0:nr:c0:nc]") into W4T L3 packed + [N_tot, K/128] f32. */
static int rt_awq_load_symgptq_w4(RtState *st, char **a, int nargs, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = NULL;
    if (!rt_awq_st_enter(st, "AWQ_LOAD_SYMGPTQ_W4", true, (nargs >= 4) ? a[0] : NULL, &s, &f, AWQ_ERR_ARGS))
        return -1;
    RtSlot *pk = NULL, *sc = NULL;
    int np = nargs - 3;
    if (nargs < 4 || !f || np < 1 || np > 8 || !rt_l3_slot(st, a[1], false, &pk) || !rt_l3_slot(st, a[2], false, &sc))
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4 expects fid packed scales tok1 [..tok8]");
    int iw[8], iz[8], isc[8], igi[8];
    uint64_t r0[8] = {0}, nr[8] = {0}, c0[8] = {0}, nc[8] = {0};
    W2gAwqOut bp = {0};
    W8fAwqProjOut pout_p[8];
    if (!rt_awq_st_prepare_projs(st, 2, f, a + 3, np, 128, 0, pk, sc, NULL, NULL, iw, iz, isc, igi,
                                 r0, nr, c0, nc, &bp, pout_p, AWQ_ERR_ARGS))
        return -1;
    if (w2ga_as_w4t_packed_words(bp.v0, bp.v1) != bp.v7)
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4: packed word count mismatch");
    uint64_t G = (uint64_t)bp.v2, sc_bytes = (uint64_t)bp.v6;
    if (!rt_awq_begin(st, s, true, "AWQ_LOAD_SYMGPTQ_W4", AWQ_ERR_ARGS)) return -1;
    float *h_sc = (float *)malloc((size_t)sc_bytes);
    if (!h_sc) AWQ_FAIL("ERR_OOM", "AWQ_LOAD_SYMGPTQ_W4: host scale buffer OOM");
    uint64_t launches = st->cuda_launches;
    bool ok = true;
    for (int i = 0; ok && i < np; ++i) {
        uint32_t row_off = (uint32_t)pout_p[i].row_off;
        ok = rt_awq_symgptq_check_sym(f, iz[i], igi[i], r0[i], nr[i], c0[i], nc[i], AWQ_ERR_ARGS) &&
             rt_awq_symgptq_scales_host(f, isc[i], r0[i], nr[i], c0[i], nc[i], h_sc + (uint64_t)row_off * G, AWQ_ERR_ARGS) &&
             rt_awq_symgptq_repack_slice(st, s, f, iw[i], r0[i], nr[i], c0[i], nc[i], pk->dev_ptr, row_off, AWQ_ERR_ARGS);
    }
    bool sent = ok && st->cu.cuMemcpyHtoDAsync_v2(sc->dev_ptr, h_sc, (size_t)sc_bytes, st->cu.stream) == CUDA_SUCCESS;
    if (ok && !sent) {
        RT_AWQ_ERR("ERR_CUDA", "AWQ_LOAD_SYMGPTQ_W4: scale upload failed");
        ok = false;
    }
    int rc = rt_awq_finish(st, s, launches, ok, (uint64_t)np * 3u, "AWQ_LOAD_SYMGPTQ_W4", AWQ_ERR_ARGS);
    rt_awq_free_host(st, h_sc, sent);
    return rc;
}

/* Looks up, verifies symmetry, transposes scales, and repacks one symmetric GPTQ projection slice. */
static bool rt_awq_sym_load_proj(RtState *st, RtStState *s, const RtStFile *f, const char *pfx,
                                 uint64_t exp_n, uint64_t exp_k, uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc,
                                 float *dst_sc, CUdeviceptr dst_pk, uint32_t row_off,
                                 char *errcode, char *errbuf, size_t errsz) {
    int iw, iz, isc, igi;
    uint64_t nf, kf;
    return rt_awq_symgptq_lookup(f, pfx, exp_n, exp_k, &iw, &iz, &isc, &igi, &nf, &kf, AWQ_ERR_ARGS) &&
           rt_awq_symgptq_check_sym(f, iz, igi, r0, nr, c0, nc, AWQ_ERR_ARGS) &&
           rt_awq_symgptq_scales_host(f, isc, r0, nr, c0, nc, dst_sc, AWQ_ERR_ARGS) &&
           rt_awq_symgptq_repack_slice(st, s, f, iw, r0, nr, c0, nc, dst_pk, row_off, AWQ_ERR_ARGS);
}

/* AWQ_LOAD_SYMGPTQ_MOE_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s:
 * Repacks E symmetric GPTQ experts e0..e0+E-1 of one Qwen3-MoE layer into Q3 W4T layout. */
static int rt_awq_load_symgptq_moe_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtStState *s = NULL;
    RtStFile *f = NULL;
    if (!rt_awq_st_enter(st, "AWQ_LOAD_SYMGPTQ_MOE_W4", true, a[0], &s, &f, AWQ_ERR_ARGS)) return -1;
    int layer = 0, E = 0, e0 = 0, I = 0, i0 = 0, If = 0, D = 0;
    RtSlot *sl[4] = {0};
    W2gAwqSlot wsl[4];
    CUdeviceptr dp[4] = {0};
    if (!f || !rt_parse_int(a[1], &layer) || !rt_parse_int(a[2], &E) || !rt_parse_int(a[3], &e0) ||
        !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &i0) || !rt_parse_int(a[6], &If) || !rt_parse_int(a[7], &D) ||
        !rt_awq_resolve_pack(st, a + 8, 4u, 0u, sl, wsl, dp))
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_MOE_W4 expects fid layer E e0 I i0 If D pgu sgu pdn sdn");
    W2gAwqIn wi = {.p0 = layer, E, e0, I, i0, If, D};
    W2gAwqOut wo = {0};
    if (w2ga_as_symgptq_moe_plan(AWQ_IN(wsl), AWQ_IN(wi), AWQ_OUT(wo)) != 0 ||
        (uint64_t)wo.v4 > (uint64_t)SIZE_MAX || (uint64_t)wo.v5 > (uint64_t)SIZE_MAX)
        AWQ_FAIL("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_MOE_W4: geometry/buffer/alignment mismatch");
    if (!rt_awq_ensure_module(st, AWQ_ERR_ARGS)) return -1;
    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, uIf = (uint32_t)If, ui0 = (uint32_t)i0;
    uint64_t uE = (uint64_t)(uint32_t)E, gus_b = (uint64_t)wo.v4, dns_b = (uint64_t)wo.v5;
    if (!rt_awq_begin(st, s, true, "AWQ_LOAD_SYMGPTQ_MOE_W4", AWQ_ERR_ARGS)) return -1;
    float *h_gus = (float *)malloc((size_t)gus_b), *h_dns = (float *)malloc((size_t)dns_b);
    if (!h_gus || !h_dns) {
        free(h_gus); free(h_dns);
        AWQ_FAIL("ERR_OOM", "AWQ_LOAD_SYMGPTQ_MOE_W4: host scale buffer OOM");
    }
    uint64_t launches = st->cuda_launches;
    bool ok = true;
    for (uint64_t e = 0; ok && e < uE; ++e) {
        W2gAwqOut mi = {.v0 = (int64_t)e, wo.v0, wo.v1, wo.v2, wo.v3, (int64_t)uI, (int64_t)uD, 0}, mo = {0};
        if (w8f_awq_moe_expert_offs(AWQ_IN(mi), AWQ_OUT(mo)) != 0) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_MOE_W4: expert offset overflow");
            ok = false;
            break;
        }
        char pfx[192];
        int ge = e0 + (int)e;
        CUdeviceptr d_pgu = dp[0] + (uint64_t)mo.v0, d_pdn = dp[2] + (uint64_t)mo.v1;
        float *e_gus = h_gus + (uint64_t)mo.v2, *e_dns = h_dns + (uint64_t)mo.v3;
        static const char *const gu_names[2] = {"gate_proj", "up_proj"};
        for (int k = 0; ok && k < 2; ++k) {
            snprintf(pfx, sizeof(pfx), "model.layers.%d.mlp.experts.%d.%s", layer, ge, gu_names[k]);
            ok = rt_awq_sym_load_proj(st, s, f, pfx, uIf, uD, ui0, uI, 0, uD, e_gus + (uint64_t)k * (uint64_t)mo.v4,
                                      d_pgu, (uint32_t)(k * (int)uI), AWQ_ERR_ARGS);
        }
        if (ok) {
            snprintf(pfx, sizeof(pfx), "model.layers.%d.mlp.experts.%d.down_proj", layer, ge);
            ok = rt_awq_sym_load_proj(st, s, f, pfx, uD, uIf, 0, uD, ui0, uI, e_dns, d_pdn, 0u, AWQ_ERR_ARGS);
        }
    }
    bool sent_gu = ok && st->cu.cuMemcpyHtoDAsync_v2(dp[1], h_gus, (size_t)gus_b, st->cu.stream) == CUDA_SUCCESS;
    bool sent_dn = sent_gu && st->cu.cuMemcpyHtoDAsync_v2(dp[3], h_dns, (size_t)dns_b, st->cu.stream) == CUDA_SUCCESS;
    if (ok && !sent_dn) {
        RT_AWQ_ERR("ERR_CUDA", "AWQ_LOAD_SYMGPTQ_MOE_W4: scale upload failed");
        ok = false;
    }
    int rc = rt_awq_finish(st, s, launches, ok, uE * 9u, "AWQ_LOAD_SYMGPTQ_MOE_W4", AWQ_ERR_ARGS);
    rt_awq_free_host(st, h_gus, sent_gu);
    rt_awq_free_host(st, h_dns, sent_dn);
    return rc;
}

/* Returns 1 handled OK, -1 handled error, 0 not an AWQ_ verb. */
static int rt_cuda_awq_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (verb[0] != 'A' || verb[1] != 'W' || verb[2] != 'Q' || verb[3] != '_') return 0;
    int nargs = ntoks - 3;
    int64_t vid = w8f_awq_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), nargs);
    if (vid == 0) return 0;
    payload[0] = '\0';
    if (!rt_l3_supported(st)) AWQ_FAIL("ERR_UNSUPPORTED", "AWQ/GPTQ kernels require an sm_80+ NVIDIA CUDA device");
    if (vid == -1) {
        static const struct { const char *v; int n; } exp_a[9] = {
            {"AWQ_PREPARE", 0}, {"AWQ_PLAN", 3}, {"AWQ_REPACK_AWQ", 10}, {"AWQ_REPACK_GPTQ", 13},
            {"AWQ_LOAD_SYMGPTQ_MOE_W4", 12}, {"AWQ_W4_GEMM", 14}, {"AWQ_W4_DEQUANT", 7},
            {"AWQ_QKNORM_ROPE_KV_WRITE_FP8", 17}, {"AWQ_TRIM_SCRATCH", 0},
        };
        for (int i = 0; i < 9; ++i)
            if (strcmp(verb, exp_a[i].v) == 0) AWQ_FAIL("ERR_PARSE", "%s expects %d args", verb, exp_a[i].n);
        AWQ_FAIL("ERR_PARSE", "%s: wrong argument count (%d)", verb, nargs);
    }
    char **a = toks + 3;
    switch (vid) {
        case 9: return rt_awq_load_symgptq_moe_w4(st, a, AWQ_ERR_ARGS);
        case 10: return rt_awq_w4_gemm(st, a, AWQ_ERR_ARGS);
        case 11: return rt_awq_w4_dequant(st, a, AWQ_ERR_ARGS);
        case 12: return rt_awq_qknorm_rope_kv_fp8(st, a, AWQ_ERR_ARGS);
        case 1:
            return rt_awq_ensure_module(st, AWQ_ERR_ARGS) &&
                   rt_l3_ensure_module(st, AWQ_ERR_ARGS) &&
#ifdef ALIEN_ML_RT_CUDA_QWEN3_MOE_H
                   rt_q3_ensure_module(st, AWQ_ERR_ARGS) &&
#endif
                   rt_w4t_ensure_module(st, AWQ_ERR_ARGS) ? 1 : -1;
        case 2: return rt_awq_plan(st, a, payload, psz, AWQ_ERR_ARGS);
        case 3: case 4: return rt_awq_repack(st, vid == 4, a, AWQ_ERR_ARGS);
        case 5: case 6: case 7: return rt_awq_load_safetensors(st, vid == 5 ? 0 : (vid == 6 ? 3 : 1), a, nargs, AWQ_ERR_ARGS);
        case 8: return rt_awq_load_symgptq_w4(st, a, nargs, AWQ_ERR_ARGS);
        case 13:
            return rt_awq_trim_scratch(st, AWQ_ERR_ARGS) ? 1 : -1;
        default:
            AWQ_FAIL("ERR_PARSE", "unknown AWQ verb");
    }
}

#undef AWQ_ERR_ARGS
#undef AWQ_FAIL
#undef AWQ_REJECT
#undef AWQ_IN
#undef AWQ_OUT
#else /* Non-PTX CPU-only build: fail closed with ERR_NO_CUDA on all AWQ_* verbs (zero helper stubs). */
static inline bool rt_awq_ensure_buf(RtState *st, CUdeviceptr *ptr, size_t *alloc, size_t need) {
    (void)st; (void)ptr; (void)alloc; (void)need;
    return false;
}
static inline int rt_cuda_awq_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)st; (void)toks; (void)ntoks;
    if (!verb || strncmp(verb, "AWQ_", 4) != 0) return 0;
    if (payload && psz > 0) payload[0] = '\0';
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "%s requires generated PTX and W2G leaves", verb);
    return -1;
}
#endif /* ALIEN_ML_HAVE_W2G_LEAVES */

#endif /* ALIEN_ML_RT_CUDA_AWQ_GPTQ_H */
