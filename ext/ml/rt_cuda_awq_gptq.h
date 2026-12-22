#ifndef ALIEN_ML_RT_CUDA_AWQ_GPTQ_H
#define ALIEN_ML_RT_CUDA_AWQ_GPTQ_H

/* -------------------------------------------------------------------------
 * Native Industry-Standard AWQ & GPTQ W4A16 Engine (Wave 5 Stream 11):
 *   - Direct on-GPU AWQ GEMM (qweight [K, N/8], qzeros [K/g, N/8], scales [K/g, N],
 *     4-bit interleave [0,2,4,6,1,3,5,7]) and GPTQ (qweight [K/8, N], qzeros [K/g, N/8]
 *     with configurable +1 bias, scales [K/g, N], optional g_idx permutation) repacking
 *     into coalesced W4T L3 tensor-core layout + coalesced [G, N] f32 scales & u8 zeros
 *     with zero CPU dequantization.
 *   - High-bandwidth fused Asymmetric W4A16 Tensor-Core GEMV (M=1, mma.sync.m16n8k16,
 *     precomputed x_gsum, 0 SMEM/bar.sync in K-loop, 2-deep prefetch) and Batched
 *     Tensor-Core GEMM (M=2..64 + M>64 grid.z tiling, st-outer/mt-inner 1x W4 decode +
 *     2x ldmatrix reuse across N_CTA=128 rows/CTA, deterministic split-K) via exact
 *     algebraic decomposition:
 *       (q - z) * s = (q - 8) * s + (8 - z) * s
 *     keeping 0 spills on sm_80 & sm_90 and exact FP32 accumulation precision.
 *   - Fused Qwen3 QK-Norm + RoPE + OCP FP8-E4M3FN Paged KV-Write for 2x-context decode.
 *   - Cross-tensor pipelined double-buffered safetensors AWQ/GPTQ loader.
 *
 * RPC verbs (rt_cuda_awq_try_dispatch):
 *   AWQ_PREPARE
 *   AWQ_PLAN M N K -> "splits ws_elems sem_elems xgsum_elems"
 *   AWQ_REPACK_AWQ qweight qzeros scales packed scales_out zeros_out N K group_size row_off
 *   AWQ_REPACK_GPTQ qweight qzeros scales g_idx|0 packed scales_out zeros_out perm_out|0 N K group_size zero_bias row_off
 *   AWQ_LOAD_SAFETENSORS_AWQ fid packed scales_out zeros_out group_size prefix1 [prefix2 ...]
 *   AWQ_LOAD_SAFETENSORS_GPTQ fid packed scales_out zeros_out perm_out|0 group_size zero_bias prefix1 [prefix2 ...]
 *   AWQ_W4_GEMM x packed scales zeros perm|0 residual|0 out ws|0 sem|0 xgsum M N K splits
 *   AWQ_W4_DEQUANT packed scales zeros perm|0 out N K
 *   AWQ_QKNORM_ROPE_KV_WRITE_FP8 qkv qnw knw cos sin slots q_out kc vc ks vs B Hq Hkv D bs eps
 *   AWQ_TRIM_SCRATCH
 *
 * Pure-Alien PTX overlay (rt_cuda_awq_gptq_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_awq_gptq.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_awq_gptq_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_awq_gptq.aln;
 * 13 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_awq_gptq_ptx.h"
#endif

enum {
    RT_AWQ_FN_REPACK_AWQ_QW = 0,
    RT_AWQ_FN_REPACK_AWQ_SZ = 1,
    RT_AWQ_FN_REPACK_GPTQ_QW = 2,
    RT_AWQ_FN_REPACK_GPTQ_SZ = 3,
    RT_AWQ_FN_PERMUTE_X = 4,
    RT_AWQ_FN_DEQUANT = 5,
    RT_AWQ_FN_X_GSUM = 6,
    RT_AWQ_FN_GEMV_M1 = 7,
    RT_AWQ_FN_GEMM_M16 = 8,
    RT_AWQ_FN_GEMM_M32 = 9,
    RT_AWQ_FN_GEMM_M64 = 10,
    RT_AWQ_FN_GEMM_F32 = 11,
    RT_AWQ_FN_QKNORM_ROPE_FP8 = 12,
    RT_AWQ_NFNS = 13
};

static const char *const RT_AWQ_NAMES[RT_AWQ_NFNS] = {
    "awq_repack_qweight",
    "awq_repack_scales_zeros",
    "gptq_repack_qweight",
    "gptq_repack_scales_zeros",
    "awq_permute_x",
    "awq_w4_dequant",
    "awq_x_gsum_bf16",
    "awq_w4_gemv_m1",
    "awq_w4_gemm_m16",
    "awq_w4_gemm_m32",
    "awq_w4_gemm_m64",
    "awq_w4_gemm_f32",
    "awq_qknorm_rope_kv_write_fp8",
};

#define RT_AWQ_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

static void rt_awq_trim_scratch(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->cu.capture_stuck) return;
    if ((st->cu.awq_qw_buf || st->cu.awq_qz_buf || st->cu.awq_sc_buf || st->cu.awq_xperm_buf) && !st->poisoned) {
        (void)rt_cuda_sync(st);
    }
    if (st->cu.awq_qw_buf) { rt_cuda_free_dev(st, st->cu.awq_qw_buf, st->cu.awq_qw_alloc); st->cu.awq_qw_buf = 0; st->cu.awq_qw_alloc = 0; }
    if (st->cu.awq_qz_buf) { rt_cuda_free_dev(st, st->cu.awq_qz_buf, st->cu.awq_qz_alloc); st->cu.awq_qz_buf = 0; st->cu.awq_qz_alloc = 0; }
    if (st->cu.awq_sc_buf) { rt_cuda_free_dev(st, st->cu.awq_sc_buf, st->cu.awq_sc_alloc); st->cu.awq_sc_buf = 0; st->cu.awq_sc_alloc = 0; }
    if (st->cu.awq_xperm_buf) { rt_cuda_free_dev(st, st->cu.awq_xperm_buf, st->cu.awq_xperm_alloc); st->cu.awq_xperm_buf = 0; st->cu.awq_xperm_alloc = 0; }
}

static bool rt_awq_ensure_buf(RtState *st, CUdeviceptr *ptr, size_t *alloc, size_t need) {
    if (*ptr && *alloc >= need) return true;
    if (*ptr) {
        if (!st->poisoned) (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, *ptr, *alloc);
        *ptr = 0;
        *alloc = 0;
    }
    return rt_cuda_alloc_dev(st, need, ptr, alloc);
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
        if (n < 0) {
            if (errno == EINTR) continue;
            j->ok = false;
            return NULL;
        }
        if (n == 0) {
            j->ok = false;
            return NULL;
        }
        got += (size_t)n;
    }
    j->ok = true;
    return NULL;
}

static bool rt_awq_pread_parallel(int fd, uint8_t *dst, uint64_t off, size_t len) {
    if (len < (size_t)4 * 1024 * 1024) {
        RtAwqPreadJob j = {fd, dst, off, len, false};
        rt_awq_pread_worker(&j);
        return j.ok;
    }
    const int NT = 4;
    pthread_t th[4];
    bool started[4] = {false, false, false, false};
    RtAwqPreadJob jobs[4];
    size_t slice = (len + (size_t)NT - 1u) / (size_t)NT;
    int njobs = 0;
    for (int i = 0; i < NT; ++i) {
        size_t s0 = (size_t)i * slice;
        if (s0 >= len) break;
        size_t sl = (len - s0 < slice) ? (len - s0) : slice;
        jobs[i].fd = fd;
        jobs[i].dst = dst + s0;
        jobs[i].off = off + s0;
        jobs[i].len = sl;
        jobs[i].ok = false;
        njobs = i + 1;
        if (i > 0) {
            if (pthread_create(&th[i], NULL, rt_awq_pread_worker, &jobs[i]) == 0) started[i] = true;
            else rt_awq_pread_worker(&jobs[i]);
        }
    }
    rt_awq_pread_worker(&jobs[0]);
    bool ok = jobs[0].ok;
    for (int i = 1; i < njobs; ++i) {
        if (started[i]) pthread_join(th[i], NULL);
        ok = ok && jobs[i].ok;
    }
    return ok;
}

static bool rt_awq_pipe_upload(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t nbytes,
                               CUdeviceptr dst, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (off > sh->map_len || nbytes > sh->map_len - off) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "tensor range outside safetensors mapping");
        return false;
    }
    rt_st_pinned_init(st, s);
    if (!s->pinned[0]) return rt_st_upload(st, s, sh, off, nbytes, dst, NULL, errcode, errbuf, errsz);
    uint64_t done = 0;
    while (done < nbytes) {
        int b = st->cu.awq_pbuf;
        size_t len = (size_t)((nbytes - done) < RT_ST_CHUNK ? (nbytes - done) : RT_ST_CHUNK);
        if (!rt_st_wait_buf(st, s, b)) {
            RT_AWQ_ERR("ERR_SESSION_POISONED", "staged upload event sync failed");
            return false;
        }
        bool copied = (sh->fd >= 0) ? rt_awq_pread_parallel(sh->fd, (uint8_t *)s->pinned[b], off + done, len)
                                    : rt_st_guarded_copy(s->pinned[b], sh->map + off + done, len);
        if (!copied) {
            RT_AWQ_ERR("ERR_IO", "safetensors file read failed during load");
            return false;
        }
        CUresult r = st->cu.cuMemcpyHtoDAsync_v2(dst + done, s->pinned[b], len, st->cu.stream);
        if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
        if (r != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_AWQ_ERR("ERR_CUDA", "pipelined upload failed: %d", (int)r);
            return false;
        }
        s->ev_pending[b] = true;
        st->cu.awq_pbuf = b ^ 1;
        done += len;
    }
    s->bytes_loaded += nbytes;
    return true;
}

static bool rt_awq_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.awq_mod) return true;
    if (st->cu.is_capturing) {
        RT_AWQ_ERR("ERR_CAPTURE", "AWQ kernels must be loaded before CUDA Graph capture (call AWQ_PREPARE)");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_AWQ_ERR("ERR_NO_CUDA", "AWQ built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_AWQ_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_AWQ_ERR("ERR_CUDA", "AWQ module load failed (cuModuleLoadDataEx=%d)", (int)r);
        return false;
    }
    for (int i = 0; i < RT_AWQ_NFNS; ++i) {
        r = st->cu.cuModuleGetFunction(&st->cu.awq_fn[i], mod, RT_AWQ_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            memset(st->cu.awq_fn, 0, sizeof(st->cu.awq_fn));
            RT_AWQ_ERR("ERR_CUDA", "AWQ kernel %s lookup failed (%d)", RT_AWQ_NAMES[i], (int)r);
            return false;
        }
    }
    st->cu.awq_mod = mod;
    return true;
#endif
}

static int rt_awq_launch3(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx,
                          void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.awq_fn[fn], gx, gy, gz, bx, 1, 1, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_AWQ_ERR("ERR_CUDA", "%s launch failed (CUresult=%d)", RT_AWQ_NAMES[fn], (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static uint32_t rt_awq_default_splits(RtState *st, uint32_t m, uint32_t n, uint32_t k) {
    if (m == 1u || m > 64u) return 1u;
    return rt_l3_default_splits(st, m, n, k);
}

static int rt_awq_scale_dt_code(RtDtype dt) {
    if (dt == DT_F32) return 0;
    if (dt == DT_BF16) return 1;
    if (dt == DT_F16) return 2;
    return -1;
}

static bool rt_awq_build_perm(const int32_t *g_idx, uint32_t K, uint32_t G,
                              int32_t *perm_out, bool *is_identity,
                              char *errcode, char *errbuf, size_t errsz) {
    uint32_t *counts = (uint32_t *)calloc((size_t)G, sizeof(uint32_t));
    if (!counts) {
        RT_AWQ_ERR("ERR_OOM", "GPTQ g_idx histogram allocation failed");
        return false;
    }
    bool ident = true;
    for (uint32_t k = 0; k < K; ++k) {
        int32_t g = g_idx[k];
        if (g < 0 || (uint32_t)g >= G) {
            free(counts);
            RT_AWQ_ERR("ERR_INVALID_ARG", "GPTQ g_idx[%u]=%d out of range [0, %u)", k, g, G);
            return false;
        }
        if ((uint32_t)g != (k >> 7)) ident = false;
        uint32_t pos = counts[(uint32_t)g]++;
        if (pos >= 128u) {
            free(counts);
            RT_AWQ_ERR("ERR_INVALID_ARG", "GPTQ g_idx group %d exceeds group_size=128", g);
            return false;
        }
        perm_out[(uint32_t)g * 128u + pos] = (int32_t)k;
    }
    for (uint32_t g = 0; g < G; ++g) {
        if (counts[g] != 128u) {
            uint32_t got = counts[g];
            free(counts);
            RT_AWQ_ERR("ERR_INVALID_ARG", "GPTQ g_idx group %u has %u elements (expected 128)", g, got);
            return false;
        }
    }
    free(counts);
    *is_identity = ident;
    return true;
}

/* AWQ_PLAN M N K -> "splits ws_elems sem_elems xgsum_elems" */
static int rt_awq_plan(RtState *st, char **a, char *payload, size_t psz,
                       char *errcode, char *errbuf, size_t errsz) {
    int M = 0, N = 0, K = 0;
    if (!rt_parse_int(a[0], &M) || !rt_parse_int(a[1], &N) || !rt_parse_int(a[2], &K) ||
        M < 1 || M > (1 << 20) || N < 8 || (N & 7) || K < 128 || (K & 127)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_PLAN expects M>=1 N(%%8) K(%%128)");
        return -1;
    }
    uint32_t m = (uint32_t)M, n = (uint32_t)N, k = (uint32_t)K;
    uint32_t sp = rt_awq_default_splits(st, m, n, k);
    uint64_t ctas = ((uint64_t)n + 127u) / 128u;
    uint64_t ztiles = (m > 64u) ? (((uint64_t)m + 63u) / 64u) : 1u;
    uint64_t ws_elems = 1u, sem_elems = ctas > 0u ? ctas : 1u;
    if (sp > 1u) {
        if (__builtin_mul_overflow((uint64_t)sp, (uint64_t)m, &ws_elems) ||
            __builtin_mul_overflow(ws_elems, (uint64_t)n, &ws_elems) ||
            __builtin_mul_overflow(ctas, ztiles, &sem_elems)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_PLAN workspace overflow");
            return -1;
        }
    }
    uint64_t xgsum = 0u;
    if (__builtin_mul_overflow((uint64_t)m, (uint64_t)(k >> 7), &xgsum)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_PLAN xgsum overflow");
        return -1;
    }
    snprintf(payload, psz, "%u %" PRIu64 " %" PRIu64 " %" PRIu64, sp, ws_elems, sem_elems, xgsum);
    return 1;
}

/* AWQ_REPACK_AWQ qweight qzeros scales packed scales_out zeros_out N K group_size row_off */
static int rt_awq_repack_awq(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_AWQ_ERR("ERR_CAPTURE", "AWQ_REPACK_AWQ is not allowed during CUDA Graph capture");
        return -1;
    }
    RtSlot *qw, *qz, *sc, *pk, *so, *zo;
    int N = 0, K = 0, gsz = 0, roff = 0;
    if (!rt_parse_int(a[6], &N) || !rt_parse_int(a[7], &K) ||
        !rt_parse_int(a[8], &gsz) || !rt_parse_int(a[9], &roff) ||
        N < 8 || (N & 7) || K < 128 || (K & 127) || gsz != 128 || roff < 0 || (roff & 7) ||
        !rt_l3_slot(st, a[0], false, &qw) || !rt_l3_slot(st, a[1], false, &qz) || !rt_l3_slot(st, a[2], false, &sc) ||
        !rt_l3_slot(st, a[3], false, &pk) || !rt_l3_slot(st, a[4], false, &so) || !rt_l3_slot(st, a[5], false, &zo)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_AWQ expects qw qz sc packed sc_out z_out N(%%8) K(%%128) g(128) row_off(%%8)");
        return -1;
    }
    int sdt = rt_awq_scale_dt_code(sc->dtype);
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uG = uK >> 7, uRoff = (uint32_t)roff;
    uint64_t tot_n64 = (uint64_t)uRoff + (uint64_t)uN;
    uint64_t qw_need = 0, qz_need = 0, sc_need = 0, out_sc_need = 0;
    if (sdt < 0 || uG > 65535u || tot_n64 > (uint64_t)UINT32_MAX ||
        __builtin_mul_overflow((uint64_t)uK, (uint64_t)(uN >> 3), &qw_need) ||
        __builtin_mul_overflow((uint64_t)uG, (uint64_t)(uN >> 3), &qz_need) ||
        __builtin_mul_overflow((uint64_t)uG, (uint64_t)uN, &sc_need) ||
        __builtin_mul_overflow(tot_n64, (uint64_t)uG, &out_sc_need)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_AWQ: invalid scale dtype or shape overflow");
        return -1;
    }
    uint64_t pk_need = rt_w4t_packed_words((uint32_t)tot_n64, uK);
    if (!((qw->dtype == DT_I32 || qw->dtype == DT_U32) && (uint64_t)qw->numel >= qw_need) ||
        !((qz->dtype == DT_I32 || qz->dtype == DT_U32) && (uint64_t)qz->numel >= qz_need) ||
        (uint64_t)sc->numel < sc_need ||
        !rt_l3_fits(pk, DT_U32, pk_need) || !rt_l3_fits(so, DT_F32, out_sc_need) || !rt_l3_fits(zo, DT_U8, out_sc_need) ||
        ((uint64_t)so->numel % uG) != 0 || (((uint64_t)pk->dev_ptr & 15ULL) != 0ULL)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_AWQ: buffer dtype/size/alignment mismatch");
        return -1;
    }
    uint64_t ntot64 = (uint64_t)so->numel / (uint64_t)uG;
    if (ntot64 > (uint64_t)UINT32_MAX || (uint64_t)uRoff + (uint64_t)uN > ntot64) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_AWQ: row_off+N exceeds destination N_tot");
        return -1;
    }
    uint32_t uNtot = (uint32_t)ntot64;
    const RtSlot *outs[] = {pk, so, zo};
    const RtSlot *ins[] = {qw, qz, sc};
    for (int i = 0; i < 3; ++i) {
        for (int j = i + 1; j < 3; ++j)
            if (rt_l3_overlap(outs[i], outs[j])) { RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_AWQ: overlapping outputs"); return -1; }
        for (int j = 0; j < 3; ++j)
            if (rt_l3_overlap(outs[i], ins[j])) { RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_AWQ: output overlaps input"); return -1; }
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqw = qw->dev_ptr, pqz = qz->dev_ptr, psc = sc->dev_ptr;
    CUdeviceptr ppk = pk->dev_ptr, pso = so->dev_ptr, pzo = zo->dev_ptr;
    uint32_t usdt = (uint32_t)sdt;
    void *p1[] = {&pqw, &ppk, &uN, &uK, &uRoff};
    unsigned gx1 = (unsigned)(((uN >> 3) + 7u) >> 3);
    if (rt_awq_launch3(st, RT_AWQ_FN_REPACK_AWQ_QW, gx1, uG, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&pqz, &psc, &usdt, &pso, &pzo, &uN, &uG, &uNtot, &uRoff};
    unsigned gx2 = (unsigned)((sc_need + 255u) / 256u);
    return rt_awq_launch3(st, RT_AWQ_FN_REPACK_AWQ_SZ, gx2, 1u, 1u, 256u, p2, errcode, errbuf, errsz);
}

/* AWQ_REPACK_GPTQ qweight qzeros scales g_idx|0 packed scales_out zeros_out perm_out|0 N K group_size zero_bias row_off */
static int rt_awq_repack_gptq(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_AWQ_ERR("ERR_CAPTURE", "AWQ_REPACK_GPTQ is not allowed during CUDA Graph capture");
        return -1;
    }
    RtSlot *qw, *qz, *sc, *gidx, *pk, *so, *zo, *pout;
    int N = 0, K = 0, gsz = 0, zbias = 0, roff = 0;
    if (!rt_parse_int(a[8], &N) || !rt_parse_int(a[9], &K) ||
        !rt_parse_int(a[10], &gsz) || !rt_parse_int(a[11], &zbias) || !rt_parse_int(a[12], &roff) ||
        N < 8 || (N & 7) || K < 128 || (K & 127) || gsz != 128 || (zbias != 0 && zbias != 1) || roff < 0 || (roff & 7) ||
        !rt_l3_slot(st, a[0], false, &qw) || !rt_l3_slot(st, a[1], false, &qz) || !rt_l3_slot(st, a[2], false, &sc) ||
        !rt_l3_slot(st, a[3], true, &gidx) || !rt_l3_slot(st, a[4], false, &pk) || !rt_l3_slot(st, a[5], false, &so) ||
        !rt_l3_slot(st, a[6], false, &zo) || !rt_l3_slot(st, a[7], true, &pout)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_GPTQ expects qw qz sc g_idx|0 packed sc_out z_out perm_out|0 N(%%8) K(%%128) g(128) zbias(0|1) row_off(%%8)");
        return -1;
    }
    int sdt = rt_awq_scale_dt_code(sc->dtype);
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uG = uK >> 7, uRoff = (uint32_t)roff, uZb = (uint32_t)zbias;
    uint64_t tot_n64 = (uint64_t)uRoff + (uint64_t)uN;
    uint64_t qw_need = 0, qz_need = 0, sc_need = 0, out_sc_need = 0;
    if (sdt < 0 || tot_n64 > (uint64_t)UINT32_MAX ||
        __builtin_mul_overflow((uint64_t)(uK >> 3), (uint64_t)uN, &qw_need) ||
        __builtin_mul_overflow((uint64_t)uG, (uint64_t)(uN >> 3), &qz_need) ||
        __builtin_mul_overflow((uint64_t)uG, (uint64_t)uN, &sc_need) ||
        __builtin_mul_overflow(tot_n64, (uint64_t)uG, &out_sc_need)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_GPTQ: invalid scale dtype or shape overflow");
        return -1;
    }
    uint64_t pk_need = rt_w4t_packed_words((uint32_t)tot_n64, uK);
    if (!((qw->dtype == DT_I32 || qw->dtype == DT_U32) && (uint64_t)qw->numel >= qw_need) ||
        !((qz->dtype == DT_I32 || qz->dtype == DT_U32) && (uint64_t)qz->numel >= qz_need) ||
        (uint64_t)sc->numel < sc_need ||
        (gidx && !rt_l3_fits(gidx, DT_I32, uK)) ||
        (pout && !rt_l3_fits(pout, DT_I32, uK)) ||
        !rt_l3_fits(pk, DT_U32, pk_need) || !rt_l3_fits(so, DT_F32, out_sc_need) || !rt_l3_fits(zo, DT_U8, out_sc_need) ||
        ((uint64_t)so->numel % uG) != 0 || (((uint64_t)pk->dev_ptr & 15ULL) != 0ULL)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_GPTQ: buffer dtype/size/alignment mismatch");
        return -1;
    }
    uint64_t ntot64 = (uint64_t)so->numel / (uint64_t)uG;
    if (ntot64 > (uint64_t)UINT32_MAX || (uint64_t)uRoff + (uint64_t)uN > ntot64) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_GPTQ: row_off+N exceeds destination N_tot");
        return -1;
    }
    uint32_t uNtot = (uint32_t)ntot64;
    const RtSlot *outs[] = {pk, so, zo, pout};
    const RtSlot *ins[] = {qw, qz, sc, gidx};
    for (int i = 0; i < 4; ++i) {
        if (!outs[i]) continue;
        for (int j = i + 1; j < 4; ++j)
            if (outs[j] && rt_l3_overlap(outs[i], outs[j])) { RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_GPTQ: overlapping outputs"); return -1; }
        for (int j = 0; j < 4; ++j)
            if (ins[j] && rt_l3_overlap(outs[i], ins[j])) { RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_REPACK_GPTQ: output overlaps input"); return -1; }
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr perm_dev = 0, tmp_perm = 0;
    size_t tmp_perm_alloc = 0;
    if (gidx) {
        int32_t *h_gidx = (int32_t *)malloc((size_t)uK * sizeof(int32_t));
        int32_t *h_perm = (int32_t *)malloc((size_t)uK * sizeof(int32_t));
        if (!h_gidx || !h_perm) { free(h_gidx); free(h_perm); RT_AWQ_ERR("ERR_OOM", "GPTQ perm alloc"); return -1; }
        CUresult cr = st->cu.cuMemcpyDtoHAsync_v2(h_gidx, gidx->dev_ptr, (size_t)uK * 4u, st->cu.stream);
        if (cr == CUDA_SUCCESS) cr = rt_cuda_sync(st);
        if (cr != CUDA_SUCCESS) { free(h_gidx); free(h_perm); RT_AWQ_ERR("ERR_CUDA", "GPTQ g_idx readback failed"); return -1; }
        bool is_ident = false;
        bool ok = rt_awq_build_perm(h_gidx, uK, uG, h_perm, &is_ident, errcode, errbuf, errsz);
        free(h_gidx);
        if (!ok) { free(h_perm); return -1; }
        if (pout) {
            cr = st->cu.cuMemcpyHtoDAsync_v2(pout->dev_ptr, h_perm, (size_t)uK * 4u, st->cu.stream);
            if (cr == CUDA_SUCCESS) cr = rt_cuda_sync(st);
            if (cr != CUDA_SUCCESS) { free(h_perm); RT_AWQ_ERR("ERR_CUDA", "GPTQ perm upload failed"); return -1; }
            perm_dev = is_ident ? 0 : pout->dev_ptr;
        } else if (!is_ident) {
            if (!rt_cuda_alloc_dev(st, (size_t)uK * 4u, &tmp_perm, &tmp_perm_alloc)) {
                free(h_perm); RT_AWQ_ERR("ERR_OOM", "GPTQ temp perm alloc failed"); return -1;
            }
            cr = st->cu.cuMemcpyHtoDAsync_v2(tmp_perm, h_perm, (size_t)uK * 4u, st->cu.stream);
            if (cr == CUDA_SUCCESS) cr = rt_cuda_sync(st);
            if (cr != CUDA_SUCCESS) {
                rt_cuda_free_dev(st, tmp_perm, tmp_perm_alloc); free(h_perm);
                RT_AWQ_ERR("ERR_CUDA", "GPTQ temp perm upload failed"); return -1;
            }
            perm_dev = tmp_perm;
        }
        free(h_perm);
    } else if (pout) {
        int32_t *h_perm = (int32_t *)malloc((size_t)uK * sizeof(int32_t));
        if (!h_perm) { RT_AWQ_ERR("ERR_OOM", "GPTQ ident perm alloc"); return -1; }
        for (uint32_t k = 0; k < uK; ++k) h_perm[k] = (int32_t)k;
        CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(pout->dev_ptr, h_perm, (size_t)uK * 4u, st->cu.stream);
        if (cr == CUDA_SUCCESS) cr = rt_cuda_sync(st);
        free(h_perm);
        if (cr != CUDA_SUCCESS) { RT_AWQ_ERR("ERR_CUDA", "GPTQ ident perm upload failed"); return -1; }
    }

    CUdeviceptr pqw = qw->dev_ptr, pqz = qz->dev_ptr, psc = sc->dev_ptr;
    CUdeviceptr ppk = pk->dev_ptr, pso = so->dev_ptr, pzo = zo->dev_ptr;
    uint32_t usdt = (uint32_t)sdt;
    void *p1[] = {&pqw, &perm_dev, &ppk, &uN, &uK, &uRoff};
    unsigned gx1 = (unsigned)(((uint64_t)(uN >> 3) * (uint64_t)uG + 7u) / 8u);
    int rc = rt_awq_launch3(st, RT_AWQ_FN_REPACK_GPTQ_QW, gx1, 1u, 1u, 256u, p1, errcode, errbuf, errsz);
    if (rc > 0) {
        void *p2[] = {&pqz, &psc, &usdt, &pso, &pzo, &uN, &uG, &uZb, &uNtot, &uRoff};
        unsigned gx2 = (unsigned)((sc_need + 255u) / 256u);
        rc = rt_awq_launch3(st, RT_AWQ_FN_REPACK_GPTQ_SZ, gx2, 1u, 1u, 256u, p2, errcode, errbuf, errsz);
    }
    if (tmp_perm) {
        (void)rt_cuda_sync(st);
        rt_cuda_free_dev(st, tmp_perm, tmp_perm_alloc);
    }
    return rc;
}

/* Streaming multi-projection AWQ/GPTQ loader from open safetensors fid (zero CPU dequant!). */
static int rt_awq_load_safetensors(RtState *st, bool is_gptq, char **a, int nargs,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_AWQ_ERR("ERR_CAPTURE", "AWQ_LOAD_SAFETENSORS is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_AWQ_ERR("ERR_UNSUPPORTED", "AWQ_LOAD_SAFETENSORS requires an sm_80+ CUDA device");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    RtSlot *pk = NULL, *so = NULL, *zo = NULL, *pout = NULL;
    int gsz = 0, zbias = 0;
    int pfx_start = is_gptq ? 7 : 5;
    if (!f || nargs <= pfx_start || nargs - pfx_start > 8 ||
        !rt_l3_slot(st, a[1], false, &pk) || !rt_l3_slot(st, a[2], false, &so) || !rt_l3_slot(st, a[3], false, &zo)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: invalid fid/destinations/prefix count");
        return -1;
    }
    if (is_gptq) {
        if (!rt_l3_slot(st, a[4], true, &pout) || !rt_parse_int(a[5], &gsz) || !rt_parse_int(a[6], &zbias) ||
            gsz != 128 || (zbias != 0 && zbias != 1)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_GPTQ expects fid pk so zo perm|0 128 zbias(0|1) prefix...");
            return -1;
        }
    } else {
        if (!rt_parse_int(a[4], &gsz) || gsz != 128) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ expects fid pk so zo 128 prefix...");
            return -1;
        }
    }
    if (rt_l3_overlap(pk, so) || rt_l3_overlap(pk, zo) || rt_l3_overlap(so, zo) ||
        (pout && (rt_l3_overlap(pout, pk) || rt_l3_overlap(pout, so) || rt_l3_overlap(pout, zo))) ||
        (((uint64_t)pk->dev_ptr & 15ULL) != 0ULL)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: overlapping or misaligned destination slots");
        return -1;
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;

    int np = nargs - pfx_start;
    int iw[8], iz[8], isc[8], igi[8];
    uint32_t ns[8];
    uint32_t K = 0, G = 0;
    uint64_t tot_n64 = 0;
    size_t max_qw_b = 0, max_qz_b = 0, max_sc_b = 0;
    char tname[512];
    for (int i = 0; i < np; ++i) {
        const char *pfx = a[pfx_start + i];
        int n1 = snprintf(tname, sizeof(tname), "%s.qweight", pfx);
        if (n1 < 0 || (size_t)n1 >= sizeof(tname)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: tensor prefix too long");
            return -1;
        }
        iw[i] = rt_st_lookup(f, tname);
        (void)snprintf(tname, sizeof(tname), "%s.qzeros", pfx);
        iz[i] = rt_st_lookup(f, tname);
        (void)snprintf(tname, sizeof(tname), "%s.scales", pfx);
        isc[i] = rt_st_lookup(f, tname);
        igi[i] = -1;
        if (is_gptq) {
            (void)snprintf(tname, sizeof(tname), "%s.g_idx", pfx);
            igi[i] = rt_st_lookup(f, tname);
        }
        if (iw[i] < 0 || iz[i] < 0 || isc[i] < 0) {
            RT_AWQ_ERR("ERR_NOT_FOUND", "AWQ_LOAD_SAFETENSORS: missing qweight/qzeros/scales for %s", pfx);
            return -1;
        }
        const RtStTensor *tw = &f->tensors[iw[i]];
        const RtStTensor *tz = &f->tensors[iz[i]];
        const RtStTensor *ts = &f->tensors[isc[i]];
        int rtw = rt_st_dtypes[tw->dtype].rt, rtz = rt_st_dtypes[tz->dtype].rt, rts = rt_st_dtypes[ts->dtype].rt;
        if (tw->rank != 2 || tz->rank != 2 || ts->rank != 2 ||
            (rtw != DT_I32 && rtw != DT_U32) || (rtz != DT_I32 && rtz != DT_U32) ||
            rts < 0 || rt_awq_scale_dt_code((RtDtype)rts) < 0) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: bad rank/dtype for %s", pfx);
            return -1;
        }
        uint64_t ki = is_gptq ? (tw->shape[0] * 8u) : tw->shape[0];
        uint64_t ni = is_gptq ? tw->shape[1] : (tw->shape[1] * 8u);
        if (ki < 128u || (ki & 127u) || ni < 8u || (ni & 7u) || ki > (uint64_t)UINT32_MAX || ni > (uint64_t)UINT32_MAX) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: bad shape for %s", pfx);
            return -1;
        }
        uint64_t gi = ki >> 7;
        if (tz->shape[0] != gi || tz->shape[1] != (ni >> 3) || ts->shape[0] != gi || ts->shape[1] != ni) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: qzeros/scales shape mismatch for %s", pfx);
            return -1;
        }
        if (i == 0) { K = (uint32_t)ki; G = (uint32_t)gi; }
        else if ((uint32_t)ki != K) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: mismatched K across fused projections");
            return -1;
        }
        ns[i] = (uint32_t)ni;
        tot_n64 += ni;
        size_t w_b = (size_t)(tw->end - tw->begin);
        size_t z_b = (size_t)(tz->end - tz->begin);
        size_t s_b = (size_t)(ts->end - ts->begin);
        if (w_b > max_qw_b) max_qw_b = w_b;
        if (z_b > max_qz_b) max_qz_b = z_b;
        if (s_b > max_sc_b) max_sc_b = s_b;
    }
    uint64_t out_sc_need = 0;
    if (tot_n64 > (uint64_t)UINT32_MAX || __builtin_mul_overflow(tot_n64, (uint64_t)G, &out_sc_need)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: total shape overflow");
        return -1;
    }
    uint32_t uNtot = (uint32_t)tot_n64;
    uint64_t pk_need = rt_w4t_packed_words(uNtot, K);
    if (!rt_l3_fits(pk, DT_U32, pk_need) || !rt_l3_fits(so, DT_F32, out_sc_need) || !rt_l3_fits(zo, DT_U8, out_sc_need) ||
        (pout && !rt_l3_fits(pout, DT_I32, K))) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS: destination buffer too small or wrong dtype");
        return -1;
    }
    if (!rt_awq_ensure_buf(st, &st->cu.awq_qw_buf, &st->cu.awq_qw_alloc, max_qw_b) ||
        !rt_awq_ensure_buf(st, &st->cu.awq_qz_buf, &st->cu.awq_qz_alloc, max_qz_b) ||
        !rt_awq_ensure_buf(st, &st->cu.awq_sc_buf, &st->cu.awq_sc_alloc, max_sc_b)) {
        RT_AWQ_ERR("ERR_OOM", "AWQ_LOAD_SAFETENSORS: scratch device buffer allocation failed");
        return -1;
    }

    uint32_t row_off = 0;
    CUdeviceptr ppk = pk->dev_ptr, pso = so->dev_ptr, pzo = zo->dev_ptr;
    for (int i = 0; i < np; ++i) {
        const RtStTensor *tw = &f->tensors[iw[i]];
        const RtStTensor *tz = &f->tensors[iz[i]];
        const RtStTensor *ts = &f->tensors[isc[i]];
        const RtStShard *shw = &f->shards[tw->shard];
        const RtStShard *shz = &f->shards[tz->shard];
        const RtStShard *shs = &f->shards[ts->shard];
        if (!rt_awq_pipe_upload(st, s, shw, shw->data_off + tw->begin, tw->end - tw->begin, st->cu.awq_qw_buf, errcode, errbuf, errsz) ||
            !rt_awq_pipe_upload(st, s, shz, shz->data_off + tz->begin, tz->end - tz->begin, st->cu.awq_qz_buf, errcode, errbuf, errsz) ||
            !rt_awq_pipe_upload(st, s, shs, shs->data_off + ts->begin, ts->end - ts->begin, st->cu.awq_sc_buf, errcode, errbuf, errsz)) {
            return -1;
        }
        uint32_t uN = ns[i];
        uint32_t usdt = (uint32_t)rt_awq_scale_dt_code((RtDtype)rt_st_dtypes[ts->dtype].rt);
        if (!is_gptq) {
            void *p1[] = {&st->cu.awq_qw_buf, &ppk, &uN, &K, &row_off};
            unsigned gx1 = (unsigned)(((uN >> 3) + 7u) >> 3);
            if (rt_awq_launch3(st, RT_AWQ_FN_REPACK_AWQ_QW, gx1, G, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
            void *p2[] = {&st->cu.awq_qz_buf, &st->cu.awq_sc_buf, &usdt, &pso, &pzo, &uN, &G, &uNtot, &row_off};
            unsigned gx2 = (unsigned)(((uint64_t)uN * (uint64_t)G + 255u) / 256u);
            if (rt_awq_launch3(st, RT_AWQ_FN_REPACK_AWQ_SZ, gx2, 1u, 1u, 256u, p2, errcode, errbuf, errsz) < 0) return -1;
        } else {
            CUdeviceptr perm_dev = 0;
            if (igi[i] >= 0) {
                const RtStTensor *tg = &f->tensors[igi[i]];
                if (tg->rank != 1 || tg->shape[0] != K || rt_st_dtypes[tg->dtype].rt != DT_I32) {
                    RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_GPTQ: bad g_idx shape/dtype");
                    return -1;
                }
                const RtStShard *shg = &f->shards[tg->shard];
                int32_t *h_gidx = (int32_t *)malloc((size_t)K * 4u);
                int32_t *h_perm = (int32_t *)malloc((size_t)K * 4u);
                if (!h_gidx || !h_perm) { free(h_gidx); free(h_perm); RT_AWQ_ERR("ERR_OOM", "GPTQ g_idx host alloc"); return -1; }
                bool ok_rd = rt_st_upload(st, s, shg, shg->data_off + tg->begin, tg->end - tg->begin, 0, h_gidx, errcode, errbuf, errsz);
                bool is_ident = false;
                if (ok_rd) ok_rd = rt_awq_build_perm(h_gidx, K, G, h_perm, &is_ident, errcode, errbuf, errsz);
                free(h_gidx);
                if (!ok_rd) { free(h_perm); return -1; }
                if (!is_ident) {
                    if (!pout) {
                        free(h_perm);
                        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_GPTQ: non-identity g_idx requires perm_out slot");
                        return -1;
                    }
                    CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(pout->dev_ptr, h_perm, (size_t)K * 4u, st->cu.stream);
                    if (cr == CUDA_SUCCESS) cr = rt_cuda_sync(st);
                    if (cr != CUDA_SUCCESS) { free(h_perm); RT_AWQ_ERR("ERR_CUDA", "GPTQ perm upload failed"); return -1; }
                    perm_dev = pout->dev_ptr;
                } else if (pout) {
                    CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(pout->dev_ptr, h_perm, (size_t)K * 4u, st->cu.stream);
                    if (cr == CUDA_SUCCESS) cr = rt_cuda_sync(st);
                    if (cr != CUDA_SUCCESS) { free(h_perm); RT_AWQ_ERR("ERR_CUDA", "GPTQ ident perm upload failed"); return -1; }
                }
                free(h_perm);
            }
            uint32_t uZb = (uint32_t)zbias;
            void *p1[] = {&st->cu.awq_qw_buf, &perm_dev, &ppk, &uN, &K, &row_off};
            unsigned gx1 = (unsigned)(((uint64_t)(uN >> 3) * (uint64_t)G + 7u) / 8u);
            if (rt_awq_launch3(st, RT_AWQ_FN_REPACK_GPTQ_QW, gx1, 1u, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
            void *p2[] = {&st->cu.awq_qz_buf, &st->cu.awq_sc_buf, &usdt, &pso, &pzo, &uN, &G, &uZb, &uNtot, &row_off};
            unsigned gx2 = (unsigned)(((uint64_t)uN * (uint64_t)G + 255u) / 256u);
            if (rt_awq_launch3(st, RT_AWQ_FN_REPACK_GPTQ_SZ, gx2, 1u, 1u, 256u, p2, errcode, errbuf, errsz) < 0) return -1;
        }
        row_off += uN;
        s->tensors_loaded += 3u;
    }
    return 1;
}

/* AWQ_W4_GEMM x packed scales zeros perm|0 residual|0 out ws|0 sem|0 xgsum M N K splits */
/* Parses "handle" or "handle+elem_off" for row-sliced AWQ_W4_GEMM calls (zero-copy micro-batching). */
static bool rt_awq_slot_off(RtState *st, const char *tok, bool optional, RtSlot **out, uint64_t *off_elems) {
    *out = NULL;
    *off_elems = 0;
    const char *plus = strchr(tok, '+');
    if (!plus) return rt_l3_slot(st, tok, optional, out);
    char hbuf[32];
    size_t hlen = (size_t)(plus - tok);
    if (hlen == 0 || hlen >= sizeof(hbuf)) return false;
    memcpy(hbuf, tok, hlen);
    hbuf[hlen] = '\0';
    uint64_t h = 0, off = 0;
    if (!rt_parse_u64(hbuf, &h) || h == 0 || !rt_parse_u64(plus + 1, &off)) return false;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr || off > (uint64_t)s->numel) return false;
    *out = s;
    *off_elems = off;
    return true;
}

static bool rt_awq_range_overlap(CUdeviceptr a0, uint64_t an, CUdeviceptr b0, uint64_t bn) {
    if (an == 0u || bn == 0u) return false;
    if (a0 <= b0) return (uint64_t)(b0 - a0) < an;
    return (uint64_t)(a0 - b0) < bn;
}

static int rt_awq_w4_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *pk, *sc, *zr, *perm, *res, *out, *ws, *sem, *xgsum;
    uint64_t x_off = 0, res_off = 0, out_off = 0;
    int M = 0, N = 0, K = 0, sp = 0;
    if (!rt_parse_int(a[10], &M) || !rt_parse_int(a[11], &N) ||
        !rt_parse_int(a[12], &K) || !rt_parse_int(a[13], &sp) ||
        M < 1 || M > (1 << 20) || N < 8 || (N & 7) || K < 128 || (K & 127) || sp < 0 || sp > (K / 128) || sp > 65535) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM expects x pk sc zr perm|0 res|0 out ws|0 sem|0 xgsum|0 M N(%%8) K(%%128) splits");
        return -1;
    }
    bool sem_dirty0 = g_rt_l3_sem_dirty;
    if (!rt_awq_slot_off(st, a[0], false, &x, &x_off) || !rt_l3_slot(st, a[1], false, &pk) ||
        !rt_l3_slot(st, a[2], false, &sc) || !rt_l3_slot(st, a[3], false, &zr) ||
        !rt_l3_slot(st, a[4], true, &perm) || !rt_awq_slot_off(st, a[5], true, &res, &res_off) ||
        !rt_awq_slot_off(st, a[6], false, &out, &out_off) || !rt_l3_slot(st, a[7], true, &ws) ||
        !rt_l3_slot(st, a[8], true, &sem) || !rt_l3_slot(st, a[9], true, &xgsum)) {
        RT_AWQ_ERR("ERR_STALE_HANDLE", "AWQ_W4_GEMM: invalid handle");
        return -1;
    }
    if (sem && sem == g_rt_l3_sem_slot && x != sem && pk != sem && sc != sem && zr != sem &&
        perm != sem && res != sem && out != sem && ws != sem && xgsum != sem) {
        g_rt_l3_sem_dirty = sem_dirty0;
    }
    uint32_t m = (uint32_t)M, n = (uint32_t)N, k = (uint32_t)K, g = k >> 7;
    bool in_f32 = (x->dtype == DT_F32);
    bool out_f32 = (out->dtype == DT_F32);
    uint64_t mk = 0, mn = 0, ng = 0, mg = 0;
    if ((!in_f32 && x->dtype != DT_BF16) || (!out_f32 && out->dtype != DT_BF16) ||
        __builtin_mul_overflow((uint64_t)m, (uint64_t)k, &mk) ||
        __builtin_mul_overflow((uint64_t)m, (uint64_t)n, &mn) ||
        __builtin_mul_overflow((uint64_t)n, (uint64_t)g, &ng) ||
        __builtin_mul_overflow((uint64_t)m, (uint64_t)g, &mg)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: bad dtype or dimension overflow");
        return -1;
    }
    uint64_t words = rt_w4t_packed_words(n, k);
    uint32_t splits = (in_f32 || m == 1u || m > 64u) ? 1u : (sp ? (uint32_t)sp : rt_awq_default_splits(st, m, n, k));
    uint64_t ctas = ((uint64_t)n + 127u) / 128u;
    uint64_t ztiles = (m > 64u) ? (((uint64_t)m + 63u) / 64u) : 1u;
    uint64_t ws_need = 0, sem_need = 0;
    if (splits > 1u && (__builtin_mul_overflow((uint64_t)splits, mn, &ws_need) ||
                        __builtin_mul_overflow(ctas, ztiles, &sem_need))) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: split-K workspace overflow");
        return -1;
    }
    if (splits > 1u && sp == 0 && (!ws || !sem || !rt_l3_fits(ws, DT_F32, ws_need) ||
                                   !(rt_l3_fits(sem, DT_U32, sem_need) || rt_l3_fits(sem, DT_I32, sem_need)))) {
        splits = 1u;
    }
    size_t x_es = in_f32 ? 4u : 2u, out_es = out_f32 ? 4u : 2u;
    uint64_t x_bytes = 0, out_bytes = 0, res_bytes = 0;
    if (__builtin_mul_overflow(mk, (uint64_t)x_es, &x_bytes) ||
        __builtin_mul_overflow(mn, (uint64_t)out_es, &out_bytes) ||
        __builtin_mul_overflow(mn, 2ULL, &res_bytes) ||
        x_off > UINT64_MAX / x_es || out_off > UINT64_MAX / out_es ||
        (res && res_off > UINT64_MAX / 2u)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: byte extent overflow");
        return -1;
    }
    CUdeviceptr px_raw = x->dev_ptr + (CUdeviceptr)(x_off * x_es);
    CUdeviceptr pr_raw = res ? (res->dev_ptr + (CUdeviceptr)(res_off * 2u)) : 0;
    CUdeviceptr po_raw = out->dev_ptr + (CUdeviceptr)(out_off * out_es);
    uint64_t x_align_mask = in_f32 ? 3ULL : (perm ? 1ULL : (m > 1u ? 15ULL : 7ULL));
    uint64_t out_align_mask = (out_f32 || (!in_f32 && m > 1u)) ? 3ULL : 1ULL;
    uint64_t res_align_mask = (!in_f32 && m > 1u) ? 3ULL : 1ULL;
    if ((uint64_t)x->numel - x_off < mk || pk->dtype != DT_U32 || (uint64_t)pk->numel != words ||
        sc->dtype != DT_F32 || (uint64_t)sc->numel != ng ||
        zr->dtype != DT_U8 || (uint64_t)zr->numel != ng ||
        (perm && (!rt_l3_fits(perm, DT_I32, k) || (((uint64_t)perm->dev_ptr & 3ULL) != 0ULL))) ||
        (res && (res->dtype != DT_BF16 || (uint64_t)res->numel - res_off < mn ||
                 (((uint64_t)pr_raw & res_align_mask) != 0ULL))) ||
        (uint64_t)out->numel - out_off < mn ||
        (((uint64_t)pk->dev_ptr & 15ULL) != 0ULL) ||
        (((uint64_t)sc->dev_ptr & 3ULL) != 0ULL) ||
        (((uint64_t)px_raw & x_align_mask) != 0ULL) ||
        (((uint64_t)po_raw & out_align_mask) != 0ULL) ||
        (!in_f32 && (!xgsum || !rt_l3_fits(xgsum, DT_F32, mg) || (((uint64_t)xgsum->dev_ptr & 3ULL) != 0ULL))) ||
        (splits > 1u && (!ws || !sem || !rt_l3_fits(ws, DT_F32, ws_need) ||
                         !(rt_l3_fits(sem, DT_U32, sem_need) || rt_l3_fits(sem, DT_I32, sem_need)) ||
                         (((uint64_t)ws->dev_ptr & 3ULL) != 0ULL) || (((uint64_t)sem->dev_ptr & 3ULL) != 0ULL)))) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: slot dtype/size/alignment mismatch");
        return -1;
    }
    if (rt_awq_range_overlap(po_raw, out_bytes, px_raw, x_bytes)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: out overlaps x");
        return -1;
    }
    const RtSlot *ro[] = {pk, sc, zr, perm, ws, sem, xgsum};
    for (size_t i = 0; i < sizeof(ro) / sizeof(ro[0]); ++i) {
        if (ro[i] && rt_awq_range_overlap(po_raw, out_bytes, ro[i]->dev_ptr, ro[i]->nbytes)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: out overlaps an input or workspace");
            return -1;
        }
    }
    if (res && (out_f32 || pr_raw != po_raw) && rt_awq_range_overlap(po_raw, out_bytes, pr_raw, res_bytes)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: partial residual overlap");
        return -1;
    }
    if (xgsum && (rt_l3_overlap(xgsum, x) || rt_l3_overlap(xgsum, pk) || rt_l3_overlap(xgsum, sc) ||
                  rt_l3_overlap(xgsum, zr) || (perm && rt_l3_overlap(xgsum, perm)) ||
                  (res && rt_l3_overlap(xgsum, res)) ||
                  (ws && rt_l3_overlap(xgsum, ws)) || (sem && rt_l3_overlap(xgsum, sem)))) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: xgsum aliasing");
        return -1;
    }
    if (splits > 1u) {
        const RtSlot *in[] = {x, pk, sc, zr, perm, res};
        for (size_t i = 0; i < sizeof(in) / sizeof(in[0]); ++i) {
            if (in[i] && (rt_l3_overlap(ws, in[i]) || rt_l3_overlap(sem, in[i]))) {
                RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: workspace aliasing");
                return -1;
            }
        }
        if (rt_l3_overlap(ws, sem)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM: ws/sem overlap");
            return -1;
        }
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;

    CUdeviceptr px = px_raw;
    if (perm) {
        size_t need_bytes = (size_t)mk * (in_f32 ? 4u : 2u);
        if (st->cu.is_capturing && (!st->cu.awq_xperm_buf || st->cu.awq_xperm_alloc < need_bytes)) {
            RT_AWQ_ERR("ERR_CAPTURE", "AWQ_W4_GEMM with perm requires warm-up before CUDA Graph capture");
            return -1;
        }
        if (!rt_awq_ensure_buf(st, &st->cu.awq_xperm_buf, &st->cu.awq_xperm_alloc, need_bytes)) {
            RT_AWQ_ERR("ERR_OOM", "AWQ_W4_GEMM: xperm scratch alloc failed");
            return -1;
        }
        CUdeviceptr psrc = px_raw, pdst = st->cu.awq_xperm_buf, pprm = perm->dev_ptr;
        uint32_t uf32 = in_f32 ? 1u : 0u;
        void *pp[] = {&psrc, &pdst, &pprm, &m, &k, &uf32};
        if (rt_awq_launch3(st, RT_AWQ_FN_PERMUTE_X, (unsigned)((mk + 255u) / 256u), 1u, 1u, 256u, pp, errcode, errbuf, errsz) < 0)
            return -1;
        px = st->cu.awq_xperm_buf;
    }

    CUdeviceptr pp = pk->dev_ptr, ps = sc->dev_ptr, pz = zr->dev_ptr;
    CUdeviceptr pr = res ? pr_raw : 0, po = po_raw;
    uint32_t uout = out_f32 ? 1u : 0u;

    if (in_f32) {
        if (m > 65535u) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_GEMM f32 input supports M <= 65535");
            return -1;
        }
        void *params[] = {&px, &pp, &ps, &pz, &pr, &po, &m, &n, &k, &uout};
        return rt_awq_launch3(st, RT_AWQ_FN_GEMM_F32, (unsigned)(n >> 3), (unsigned)m, 1u, 128u, params, errcode, errbuf, errsz);
    }

    if (m == 1u) {
        void *params[] = {&px, &pp, &ps, &pz, &pr, &po, &n, &k, &uout};
        return rt_awq_launch3(st, RT_AWQ_FN_GEMV_M1, (unsigned)(n >> 3), 1u, 1u, 128u, params, errcode, errbuf, errsz);
    }

    /* Precompute coalesced x_gsum[G, M] on stream (~1.5 us) */
    CUdeviceptr pxg = xgsum->dev_ptr;
    void *gp[] = {&px, &pxg, &m, &k};
    if (rt_awq_launch3(st, RT_AWQ_FN_X_GSUM, (unsigned)((mg + 7u) / 8u), 1u, 1u, 256u, gp, errcode, errbuf, errsz) < 0)
        return -1;

    if (splits > 1u && !rt_l3_sem_zero(st, sem->dev_ptr, (size_t)sem_need)) {
        RT_AWQ_ERR("ERR_CUDA", "AWQ_W4_GEMM: zeroing split-K semaphore failed");
        return -1;
    }
    CUdeviceptr pw = splits > 1u ? ws->dev_ptr : 0, pm = splits > 1u ? sem->dev_ptr : 0;
    int fn = (m <= 16u) ? RT_AWQ_FN_GEMM_M16 : (m <= 32u ? RT_AWQ_FN_GEMM_M32 : RT_AWQ_FN_GEMM_M64);
    void *params[] = {&px, &pp, &ps, &pz, &pxg, &pr, &po, &pw, &pm, &m, &n, &k, &uout, &splits};
    return rt_awq_launch3(st, fn, (unsigned)ctas, (unsigned)splits, (unsigned)ztiles, 256u, params, errcode, errbuf, errsz);
}

/* AWQ_W4_DEQUANT packed scales zeros perm|0 out N K */
static int rt_awq_w4_dequant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pk, *sc, *zr, *perm, *out;
    int N = 0, K = 0;
    if (!rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) ||
        N < 8 || (N & 7) || K < 128 || (K & 127) ||
        !rt_l3_slot(st, a[0], false, &pk) || !rt_l3_slot(st, a[1], false, &sc) ||
        !rt_l3_slot(st, a[2], false, &zr) || !rt_l3_slot(st, a[3], true, &perm) ||
        !rt_l3_slot(st, a[4], false, &out)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_DEQUANT expects pk sc zr perm|0 out N(%%8) K(%%128)");
        return -1;
    }
    uint32_t n = (uint32_t)N, k = (uint32_t)K, g = k >> 7;
    bool out_f32 = (out->dtype == DT_F32);
    uint64_t nk = 0, ng = 0;
    if ((!out_f32 && out->dtype != DT_BF16) ||
        __builtin_mul_overflow((uint64_t)n, (uint64_t)k, &nk) ||
        __builtin_mul_overflow((uint64_t)n, (uint64_t)g, &ng)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_DEQUANT: bad output dtype or overflow");
        return -1;
    }
    if (pk->dtype != DT_U32 || (uint64_t)pk->numel != rt_w4t_packed_words(n, k) ||
        sc->dtype != DT_F32 || (uint64_t)sc->numel != ng ||
        zr->dtype != DT_U8 || (uint64_t)zr->numel != ng ||
        (perm && !rt_l3_fits(perm, DT_I32, k)) ||
        (uint64_t)out->numel < nk ||
        (((uint64_t)pk->dev_ptr & 15ULL) != 0ULL) || (((uint64_t)out->dev_ptr & 15ULL) != 0ULL) ||
        rt_l3_overlap(out, pk) || rt_l3_overlap(out, sc) || rt_l3_overlap(out, zr) ||
        (perm && rt_l3_overlap(out, perm))) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_W4_DEQUANT: buffer shape/dtype/alignment/aliasing error");
        return -1;
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pp = pk->dev_ptr, ps = sc->dev_ptr, pz = zr->dev_ptr;
    CUdeviceptr pprm = perm ? perm->dev_ptr : 0, po = out->dev_ptr;
    uint32_t uout = out_f32 ? 1u : 0u;
    uint64_t warps = (uint64_t)(n >> 3) * (uint64_t)g;
    void *params[] = {&pp, &ps, &pz, &pprm, &po, &n, &k, &uout};
    return rt_awq_launch3(st, RT_AWQ_FN_DEQUANT, (unsigned)((warps + 7u) / 8u), 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* AWQ_QKNORM_ROPE_KV_WRITE_FP8 qkv qnw knw cos sin slots q_out kc vc ks vs B Hq Hkv D bs eps */
static int rt_awq_qknorm_rope_kv_fp8(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *qnw, *knw, *cr, *sr, *slots, *qo, *kc, *vc, *ks, *vs;
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    char *end = NULL;
    double eps = strtod(a[16], &end);
    if (!rt_parse_int(a[11], &B) || !rt_parse_int(a[12], &Hq) || !rt_parse_int(a[13], &Hkv) ||
        !rt_parse_int(a[14], &D) || !rt_parse_int(a[15], &bs) ||
        !end || *end || !isfinite(eps) || eps < 0.0 ||
        B < 1 || B > (1 << 20) || Hq < 1 || Hq > 1024 || Hkv < 1 || Hkv > 1024 ||
        (D != 64 && D != 128) || bs < 1 || bs > 1024 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], false, &qnw) || !rt_l3_slot(st, a[2], false, &knw) ||
        !rt_l3_slot(st, a[3], false, &cr) || !rt_l3_slot(st, a[4], false, &sr) || !rt_l3_slot(st, a[5], false, &slots) ||
        !rt_l3_slot(st, a[6], false, &qo) || !rt_l3_slot(st, a[7], false, &kc) || !rt_l3_slot(st, a[8], false, &vc) ||
        !rt_l3_slot(st, a[9], false, &ks) || !rt_l3_slot(st, a[10], false, &vs)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_QKNORM_ROPE_KV_WRITE_FP8: bad args");
        return -1;
    }
    uint64_t nheads = (uint64_t)(uint32_t)Hq + 2u * (uint64_t)(uint32_t)Hkv;
    uint64_t blk_elems = (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)bs * (uint64_t)(uint32_t)D;
    if (!rt_l3_fits(qkv, DT_BF16, (uint64_t)(uint32_t)B * nheads * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(qnw, DT_BF16, (uint64_t)(uint32_t)D) || !rt_l3_fits(knw, DT_BF16, (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(cr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(sr, DT_F32, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)(D / 2)) ||
        !rt_l3_fits(slots, DT_I32, (uint64_t)(uint32_t)B) ||
        !rt_l3_fits(qo, DT_BF16, (uint64_t)(uint32_t)B * (uint64_t)(uint32_t)Hq * (uint64_t)(uint32_t)D) ||
        kc->dtype != DT_U8 || vc->dtype != DT_U8 || kc->numel != vc->numel ||
        kc->numel == 0 || ((uint64_t)kc->numel % blk_elems) != 0 ||
        ks->dtype != vs->dtype || (ks->dtype != DT_F16 && ks->dtype != DT_F32)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_QKNORM_ROPE_KV_WRITE_FP8: dtype/shape mismatch");
        return -1;
    }
    uint64_t nblocks = (uint64_t)kc->numel / blk_elems;
    uint64_t sc_need = nblocks * (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)bs;
    uint64_t nslots64 = nblocks * (uint64_t)(uint32_t)bs;
    if ((uint64_t)ks->numel != sc_need || (uint64_t)vs->numel != sc_need || nslots64 > 0x7fffffffULL) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_QKNORM_ROPE_KV_WRITE_FP8: scale shape mismatch");
        return -1;
    }
    const RtSlot *outs[] = {qo, kc, vc, ks, vs};
    const RtSlot *ins[] = {qkv, qnw, knw, cr, sr, slots};
    for (int i = 0; i < 5; ++i) {
        for (int j = i + 1; j < 5; ++j)
            if (rt_l3_overlap(outs[i], outs[j])) { RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_QKNORM_ROPE_KV_WRITE_FP8: overlapping outputs"); return -1; }
        for (int j = 0; j < 6; ++j)
            if (rt_l3_overlap(outs[i], ins[j])) { RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_QKNORM_ROPE_KV_WRITE_FP8: output overlaps input"); return -1; }
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pqnw = qnw->dev_ptr, pknw = knw->dev_ptr;
    CUdeviceptr pcr = cr->dev_ptr, psr = sr->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pqo = qo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr, pks = ks->dev_ptr, pvs = vs->dev_ptr;
    uint32_t ub = (uint32_t)B, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, unslots = (uint32_t)nslots64, sc_f16 = (ks->dtype == DT_F16) ? 1u : 0u;
    float feps = (float)eps;
    uint64_t warps = (uint64_t)ub * nheads;
    unsigned gx = (unsigned)((warps + 3u) / 4u);
    void *params[] = {&pqkv, &pqnw, &pknw, &pcr, &psr, &psl, &pqo, &pkc, &pvc, &pks, &pvs,
                      &ub, &uhq, &uhkv, &ud, &ubs, &unslots, &sc_f16, &feps};
    return rt_awq_launch3(st, RT_AWQ_FN_QKNORM_ROPE_FP8, gx, 1u, 1u, 128u, params, errcode, errbuf, errsz);
}

/* IEEE-754 half / bf16 -> f32 conversion for symmetric GPTQ scale transpose. */
static float rt_awq_f16_to_f32_host(uint16_t h) {
    uint32_t s = ((uint32_t)(h & 0x8000u)) << 16;
    uint32_t e = (h >> 10) & 0x1fu;
    uint32_t m = h & 0x03ffu;
    uint32_t bits = 0;
    if (e == 0u) {
        if (m == 0u) {
            bits = s;
        } else {
            e = 127u - 14u;
            while ((m & 0x0400u) == 0u) { m <<= 1; e--; }
            m &= 0x03ffu;
            bits = s | (e << 23) | (m << 13);
        }
    } else if (e == 31u) {
        bits = s | 0x7f800000u | (m << 13);
    } else {
        bits = s | ((e + 112u) << 23) | (m << 13);
    }
    float out = 0.0f;
    memcpy(&out, &bits, sizeof(out));
    return out;
}

static float rt_awq_bf16_to_f32_host(uint16_t b) {
    uint32_t bits = ((uint32_t)b) << 16;
    float out = 0.0f;
    memcpy(&out, &bits, sizeof(out));
    return out;
}

/* Parses a symmetric GPTQ token "PREFIX" or "PREFIX@r0:nr:c0:nc" (percent-decoded prefix). */
static bool rt_awq_parse_sym_tok(const char *tok, char *pfx, size_t pfx_sz, bool *sliced,
                                 uint64_t *r0, uint64_t *nr, uint64_t *c0, uint64_t *nc) {
    *sliced = false;
    *r0 = *nr = *c0 = *nc = 0;
    const char *at = strrchr(tok, '@');
    size_t plen = at ? (size_t)(at - tok) : strlen(tok);
    if (plen == 0 || plen >= pfx_sz) return false;
    char raw[512];
    if (plen >= sizeof(raw)) return false;
    memcpy(raw, tok, plen);
    raw[plen] = '\0';
    size_t dlen = 0;
    if (!rt_st_pct_decode(raw, pfx, pfx_sz, &dlen)) return false;
    if (!at) return true;
    const char *p = at + 1;
    uint64_t vals[4] = {0, 0, 0, 0};
    for (int i = 0; i < 4; ++i) {
        if (*p < '0' || *p > '9') return false;
        uint64_t v = 0;
        while (*p >= '0' && *p <= '9') {
            if (v > (UINT64_MAX - 9u) / 10u) return false;
            v = v * 10u + (uint64_t)(*p - '0');
            ++p;
        }
        if ((i < 3 && *p != ':') || (i == 3 && *p != '\0')) return false;
        if (i < 3) ++p;
        vals[i] = v;
    }
    *sliced = true;
    *r0 = vals[0]; *nr = vals[1]; *c0 = vals[2]; *nc = vals[3];
    return true;
}

/* Checked u64 multiplication; returns false on overflow. */
static bool rt_awq_u64_mul(uint64_t a, uint64_t b, uint64_t *out) {
    if (a != 0u && b > UINT64_MAX / a) return false;
    *out = a * b;
    return true;
}

/* Checked u64 addition; returns false on overflow. */
static bool rt_awq_u64_add(uint64_t a, uint64_t b, uint64_t *out) {
    if (b > UINT64_MAX - a) return false;
    *out = a + b;
    return true;
}

/* Validates symmetric GPTQ qzeros == 0x77777777 (z = 7 + 1 = 8) and identity g_idx on [r0..r0+nr, c0..c0+nc). */
static bool rt_awq_symgptq_check_sym(const RtStFile *f, int iz, int igi,
                                     uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc,
                                     char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *tz = &f->tensors[iz];
    const RtStShard *shz = &f->shards[tz->shard];
    if (!rt_st_check_size(shz, errcode, errbuf, errsz)) return false;
    uint64_t g0 = c0 >> 7, ng = nc >> 7, zcol0 = r0 >> 3, nzcol = nr >> 3;
    uint64_t zrow_bytes = 0, nz_bytes = 0, zcol0_bytes = 0, zbase = 0;
    if (!rt_awq_u64_mul(tz->shape[1], 4u, &zrow_bytes) ||
        !rt_awq_u64_mul(nzcol, 4u, &nz_bytes) ||
        !rt_awq_u64_mul(zcol0, 4u, &zcol0_bytes) ||
        !rt_awq_u64_add(shz->data_off, tz->begin, &zbase) ||
        nz_bytes > (uint64_t)SIZE_MAX) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: qzeros size overflow");
        return false;
    }
    uint32_t *zrow = (uint32_t *)malloc((size_t)nz_bytes);
    if (!zrow) { RT_AWQ_ERR("ERR_OOM", "SYMGPTQ: qzeros host scratch OOM"); return false; }
    bool ok = true;
    for (uint64_t g = 0; ok && g < ng; ++g) {
        uint64_t gg = 0, row_off = 0, off1 = 0, off = 0;
        if (!rt_awq_u64_add(g0, g, &gg) || !rt_awq_u64_mul(gg, zrow_bytes, &row_off) ||
            !rt_awq_u64_add(zbase, row_off, &off1) || !rt_awq_u64_add(off1, zcol0_bytes, &off) ||
            off > shz->map_len || nz_bytes > shz->map_len - off ||
            !rt_st_guarded_copy(zrow, shz->map + off, (size_t)nz_bytes)) {
            RT_AWQ_ERR("ERR_IO", "SYMGPTQ: qzeros read failed");
            ok = false;
            break;
        }
        for (uint64_t j = 0; j < nzcol; ++j) {
            if (zrow[j] != 0x77777777u) {
                RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: non-symmetric qzeros 0x%08x (expected 0x77777777)", zrow[j]);
                ok = false;
                break;
            }
        }
    }
    free(zrow);
    if (!ok || igi < 0) return ok;
    const RtStTensor *tg = &f->tensors[igi];
    const RtStShard *shg = &f->shards[tg->shard];
    if (!rt_st_check_size(shg, errcode, errbuf, errsz)) return false;
    uint64_t c_end = 0, nc_bytes = 0, c0_bytes = 0, gbase = 0, goff = 0;
    if (tg->rank != 1 || rt_st_dtypes[tg->dtype].rt != DT_I32 ||
        !rt_awq_u64_add(c0, nc, &c_end) || c_end > tg->shape[0] ||
        !rt_awq_u64_mul(nc, 4u, &nc_bytes) || !rt_awq_u64_mul(c0, 4u, &c0_bytes) ||
        !rt_awq_u64_add(shg->data_off, tg->begin, &gbase) || !rt_awq_u64_add(gbase, c0_bytes, &goff) ||
        nc_bytes > (uint64_t)SIZE_MAX) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: invalid g_idx tensor");
        return false;
    }
    int32_t *gi = (int32_t *)malloc((size_t)nc_bytes);
    if (!gi) { RT_AWQ_ERR("ERR_OOM", "SYMGPTQ: g_idx host scratch OOM"); return false; }
    if (goff > shg->map_len || nc_bytes > shg->map_len - goff ||
        !rt_st_guarded_copy(gi, shg->map + goff, (size_t)nc_bytes)) {
        free(gi);
        RT_AWQ_ERR("ERR_IO", "SYMGPTQ: g_idx read failed");
        return false;
    }
    for (uint64_t k = 0; k < nc; ++k) {
        if (gi[k] != (int32_t)((c0 + k) >> 7)) {
            free(gi);
            RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: desc_act / non-identity g_idx not supported");
            return false;
        }
    }
    free(gi);
    return true;
}

/* Reads GPTQ scales [c0/128..+G, r0..+nr] and transposes to W4T [nr, G] f32 in dst_f32. */
static bool rt_awq_symgptq_scales_host(const RtStFile *f, int isc,
                                       uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc,
                                       float *dst_f32, char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *ts = &f->tensors[isc];
    const RtStShard *shs = &f->shards[ts->shard];
    if (!rt_st_check_size(shs, errcode, errbuf, errsz)) return false;
    int rts = rt_st_dtypes[ts->dtype].rt;
    uint64_t es = (uint64_t)rt_st_dtypes[ts->dtype].size;
    uint64_t g0 = c0 >> 7, ng = nc >> 7;
    uint64_t srow_bytes = 0, nr_bytes = 0, r0_bytes = 0, sbase = 0;
    if (!rt_awq_u64_mul(ts->shape[1], es, &srow_bytes) ||
        !rt_awq_u64_mul(nr, es, &nr_bytes) ||
        !rt_awq_u64_mul(r0, es, &r0_bytes) ||
        !rt_awq_u64_add(shs->data_off, ts->begin, &sbase) ||
        nr_bytes > (uint64_t)SIZE_MAX) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: scales size overflow");
        return false;
    }
    uint8_t *rowbuf = (uint8_t *)malloc((size_t)nr_bytes);
    if (!rowbuf) { RT_AWQ_ERR("ERR_OOM", "SYMGPTQ: scale row OOM"); return false; }
    for (uint64_t g = 0; g < ng; ++g) {
        uint64_t gg = 0, row_off = 0, off1 = 0, off = 0;
        if (!rt_awq_u64_add(g0, g, &gg) || !rt_awq_u64_mul(gg, srow_bytes, &row_off) ||
            !rt_awq_u64_add(sbase, row_off, &off1) || !rt_awq_u64_add(off1, r0_bytes, &off) ||
            off > shs->map_len || nr_bytes > shs->map_len - off ||
            !rt_st_guarded_copy(rowbuf, shs->map + off, (size_t)nr_bytes)) {
            free(rowbuf);
            RT_AWQ_ERR("ERR_IO", "SYMGPTQ: scales read failed");
            return false;
        }
        for (uint64_t n = 0; n < nr; ++n) {
            float v = 0.0f;
            if (rts == DT_F16) {
                uint16_t h = 0; memcpy(&h, rowbuf + n * 2u, 2u);
                v = rt_awq_f16_to_f32_host(h);
            } else if (rts == DT_BF16) {
                uint16_t b = 0; memcpy(&b, rowbuf + n * 2u, 2u);
                v = rt_awq_bf16_to_f32_host(b);
            } else {
                memcpy(&v, rowbuf + n * 4u, 4u);
            }
            if (!isfinite(v)) {
                free(rowbuf);
                RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: non-finite scale");
                return false;
            }
            dst_f32[n * ng + g] = v;
        }
    }
    free(rowbuf);
    return true;
}

/* Uploads qweight slice [c0/8..+nc/8, r0..+nr] and repacks into W4T L3 packed at (dst_pk, row_off). */
static bool rt_awq_symgptq_repack_slice(RtState *st, RtStState *s, const RtStFile *f, int iw,
                                        uint64_t r0, uint64_t nr, uint64_t c0, uint64_t nc,
                                        CUdeviceptr dst_pk, uint32_t row_off,
                                        char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *tw = &f->tensors[iw];
    const RtStShard *shw = &f->shards[tw->shard];
    uint64_t rows = nc >> 3, src_row_b = 0, copy_b = 0, need_b = 0, r0_b = 0;
    uint64_t wbase = 0, c0_off = 0, off = 0;
    if (nr > (uint64_t)UINT32_MAX || nc > (uint64_t)UINT32_MAX ||
        !rt_awq_u64_mul(tw->shape[1], 4u, &src_row_b) ||
        !rt_awq_u64_mul(nr, 4u, &copy_b) ||
        !rt_awq_u64_mul(r0, 4u, &r0_b) ||
        !rt_awq_u64_mul(rows, copy_b, &need_b) ||
        !rt_awq_u64_add(shw->data_off, tw->begin, &wbase) ||
        !rt_awq_u64_mul(c0 >> 3, src_row_b, &c0_off) ||
        !rt_awq_u64_add(wbase, c0_off, &off) ||
        need_b > (uint64_t)SIZE_MAX) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: qweight slice size overflow");
        return false;
    }
    if (!rt_awq_ensure_buf(st, &st->cu.awq_qw_buf, &st->cu.awq_qw_alloc, (size_t)need_b)) {
        RT_AWQ_ERR("ERR_OOM", "SYMGPTQ: scratch GPU buffer OOM");
        return false;
    }
    bool uok = (r0 == 0 && nr == tw->shape[1])
                   ? rt_st_upload(st, s, shw, off, need_b, st->cu.awq_qw_buf, NULL, errcode, errbuf, errsz)
                   : rt_st_upload_strided_rows(st, s, shw, off, rows, src_row_b, r0_b, copy_b, copy_b,
                                               st->cu.awq_qw_buf, errcode, errbuf, errsz);
    if (!uok) return false;
    CUdeviceptr perm_dev = 0;
    uint32_t uN = (uint32_t)nr, uK = (uint32_t)nc, uG = uK >> 7;
    void *p1[] = {&st->cu.awq_qw_buf, &perm_dev, &dst_pk, &uN, &uK, &row_off};
    uint64_t warps = (uint64_t)(uN >> 3) * (uint64_t)uG;
    uint64_t gx64 = (warps + 7u) / 8u;
    if (gx64 == 0u || gx64 > (uint64_t)UINT32_MAX) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: repack grid overflow");
        return false;
    }
    return rt_awq_launch3(st, RT_AWQ_FN_REPACK_GPTQ_QW, (unsigned)gx64, 1u, 1u, 256u, p1, errcode, errbuf, errsz) > 0;
}

/* Resolves & validates PREFIX.{qweight,qzeros,scales,g_idx?} for symmetric GPTQ W4. */
static bool rt_awq_symgptq_lookup(const RtStFile *f, const char *pfx, uint64_t exp_n, uint64_t exp_k,
                                  int *iw, int *iz, int *isc, int *igi,
                                  uint64_t *out_n, uint64_t *out_k, char *errcode, char *errbuf, size_t errsz) {
    char tname[560];
    int n1 = snprintf(tname, sizeof(tname), "%s.qweight", pfx);
    if (n1 < 0 || (size_t)n1 >= sizeof(tname)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: tensor prefix too long");
        return false;
    }
    *iw = rt_st_lookup(f, tname);
    (void)snprintf(tname, sizeof(tname), "%s.qzeros", pfx);  *iz = rt_st_lookup(f, tname);
    (void)snprintf(tname, sizeof(tname), "%s.scales", pfx);  *isc = rt_st_lookup(f, tname);
    (void)snprintf(tname, sizeof(tname), "%s.g_idx", pfx);   *igi = rt_st_lookup(f, tname);
    if (*iw < 0 || *iz < 0 || *isc < 0) {
        RT_AWQ_ERR("ERR_NOT_FOUND", "SYMGPTQ: missing qweight/qzeros/scales for %.200s", pfx);
        return false;
    }
    const RtStTensor *tw = &f->tensors[*iw], *tz = &f->tensors[*iz], *ts = &f->tensors[*isc];
    int rtw = rt_st_dtypes[tw->dtype].rt, rtz = rt_st_dtypes[tz->dtype].rt, rts = rt_st_dtypes[ts->dtype].rt;
    if (tw->rank != 2 || tz->rank != 2 || ts->rank != 2 ||
        (rtw != DT_I32 && rtw != DT_U32) || (rtz != DT_I32 && rtz != DT_U32) ||
        rts < 0 || rt_awq_scale_dt_code((RtDtype)rts) < 0) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: bad rank/dtype for %.200s", pfx);
        return false;
    }
    uint64_t kf = 0, nf = tw->shape[1];
    if (!rt_awq_u64_mul(tw->shape[0], 8u, &kf)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: K dimension overflow for %.200s", pfx);
        return false;
    }
    uint64_t gf = kf >> 7;
    if (kf < 128u || (kf & 127u) || nf < 8u || (nf & 7u) ||
        tz->shape[0] != gf || tz->shape[1] != (nf >> 3) || ts->shape[0] != gf || ts->shape[1] != nf ||
        (exp_n && nf != exp_n) || (exp_k && kf != exp_k)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "SYMGPTQ: bad shape for %.200s", pfx);
        return false;
    }
    *out_n = nf;
    *out_k = kf;
    return true;
}

/* AWQ_LOAD_SYMGPTQ_W4 fid packed scales tok1 [tok2 ...]:
 * Repacks 1..8 sliced symmetric GPTQ projections ("PREFIX[@r0:nr:c0:nc]") into W4T L3 packed + [N_tot, K/128] f32. */
static int rt_awq_load_symgptq_w4(RtState *st, char **a, int nargs, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) { RT_AWQ_ERR("ERR_CAPTURE", "AWQ_LOAD_SYMGPTQ_W4 outside capture"); return -1; }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_AWQ_ERR("ERR_UNSUPPORTED", "AWQ_LOAD_SYMGPTQ_W4 requires sm_80+ CUDA");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    RtSlot *pk = NULL, *sc = NULL;
    int np = nargs - 3;
    if (!f || np < 1 || np > 8 || !rt_l3_slot(st, a[1], false, &pk) || !rt_l3_slot(st, a[2], false, &sc) ||
        rt_l3_overlap(pk, sc)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4 expects fid packed scales tok1 [..tok8]");
        return -1;
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;
    int iw[8], iz[8], isc[8], igi[8];
    uint64_t r0[8], nr[8], c0[8], nc[8], K = 0, tot_n = 0;
    for (int i = 0; i < np; ++i) {
        char pfx[512];
        bool sliced = false;
        uint64_t nf = 0, kf = 0;
        if (!rt_awq_parse_sym_tok(a[3 + i], pfx, sizeof(pfx), &sliced, &r0[i], &nr[i], &c0[i], &nc[i])) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4: invalid projection token");
            return -1;
        }
        if (!rt_awq_symgptq_lookup(f, pfx, 0, 0, &iw[i], &iz[i], &isc[i], &igi[i], &nf, &kf, errcode, errbuf, errsz))
            return -1;
        if (!sliced) { r0[i] = 0; nr[i] = nf; c0[i] = 0; nc[i] = kf; }
        if (nr[i] < 8u || (nr[i] & 7u) || (r0[i] & 7u) || nc[i] < 128u || (nc[i] & 127u) || (c0[i] & 127u) ||
            r0[i] > nf || nr[i] > nf - r0[i] || c0[i] > kf || nc[i] > kf - c0[i]) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4: invalid window for %.200s", pfx);
            return -1;
        }
        if (i == 0) K = nc[i];
        else if (nc[i] != K) { RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4: K mismatch"); return -1; }
        if (!rt_awq_u64_add(tot_n, nr[i], &tot_n)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4: total N overflow");
            return -1;
        }
    }
    uint64_t G = K >> 7, sc_need = 0, sc_bytes = 0;
    if (K > (uint64_t)UINT32_MAX || tot_n > (uint64_t)UINT32_MAX || (tot_n & 15u) != 0u ||
        !rt_awq_u64_mul(tot_n, G, &sc_need) || !rt_awq_u64_mul(sc_need, 4u, &sc_bytes) ||
        sc_bytes > (uint64_t)SIZE_MAX) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4: shape/size overflow");
        return -1;
    }
    uint64_t pk_need = rt_w4t_packed_words((uint32_t)tot_n, (uint32_t)K);
    if (!rt_l3_fits(pk, DT_U32, pk_need) || !rt_l3_fits(sc, DT_F32, sc_need) ||
        (((uint64_t)pk->dev_ptr & 15ULL) != 0ULL)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_W4: destination buffer shape/alignment mismatch");
        return -1;
    }
    float *h_sc = (float *)malloc((size_t)sc_bytes);
    if (!h_sc) { RT_AWQ_ERR("ERR_OOM", "AWQ_LOAD_SYMGPTQ_W4: host scale buffer OOM"); return -1; }
    uint32_t row_off = 0;
    bool ok = true;
    for (int i = 0; ok && i < np; ++i) {
        ok = rt_awq_symgptq_check_sym(f, iz[i], igi[i], r0[i], nr[i], c0[i], nc[i], errcode, errbuf, errsz) &&
             rt_awq_symgptq_scales_host(f, isc[i], r0[i], nr[i], c0[i], nc[i], h_sc + (uint64_t)row_off * G,
                                        errcode, errbuf, errsz) &&
             rt_awq_symgptq_repack_slice(st, s, f, iw[i], r0[i], nr[i], c0[i], nc[i], pk->dev_ptr, row_off,
                                         errcode, errbuf, errsz);
        row_off += (uint32_t)nr[i];
    }
    if (ok && st->cu.cuMemcpyHtoDAsync_v2(sc->dev_ptr, h_sc, (size_t)sc_bytes, st->cu.stream) != CUDA_SUCCESS) {
        RT_AWQ_ERR("ERR_CUDA", "AWQ_LOAD_SYMGPTQ_W4: scale upload failed");
        ok = false;
    }
    CUresult sr = rt_cuda_sync(st);
    free(h_sc);
    if (ok && sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_AWQ_ERR("ERR_CUDA", "AWQ_LOAD_SYMGPTQ_W4: sync failed");
        return -1;
    }
    if (ok) s->tensors_loaded += (uint64_t)np * 3u;
    return ok ? 1 : -1;
}

/* AWQ_LOAD_SYMGPTQ_MOE_W4 fid layer E e0 I i0 I_full D gu_p gu_s dn_p dn_s:
 * Repacks E symmetric GPTQ experts e0..e0+E-1 of one Qwen3-MoE layer into Q3 W4T layout. */
static int rt_awq_load_symgptq_moe_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) { RT_AWQ_ERR("ERR_CAPTURE", "AWQ_LOAD_SYMGPTQ_MOE_W4 outside capture"); return -1; }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_AWQ_ERR("ERR_UNSUPPORTED", "AWQ_LOAD_SYMGPTQ_MOE_W4 requires sm_80+ CUDA");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int layer = 0, E = 0, e0 = 0, I = 0, i0 = 0, If = 0, D = 0;
    RtSlot *pgu = NULL, *sgu = NULL, *pdn = NULL, *sdn = NULL;
    if (!f || !rt_parse_int(a[1], &layer) || !rt_parse_int(a[2], &E) || !rt_parse_int(a[3], &e0) ||
        !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &i0) || !rt_parse_int(a[6], &If) || !rt_parse_int(a[7], &D) ||
        layer < 0 || E < 1 || E > 256 || e0 < 0 || e0 > 4096 ||
        I < 128 || (I & 127) || i0 < 0 || (i0 & 127) || If < 128 || (If & 127) ||
        (uint64_t)i0 + (uint64_t)I > (uint64_t)If ||
        D < 128 || (D & 127) ||
        !rt_l3_slot(st, a[8], false, &pgu) || !rt_l3_slot(st, a[9], false, &sgu) ||
        !rt_l3_slot(st, a[10], false, &pdn) || !rt_l3_slot(st, a[11], false, &sdn)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_MOE_W4 expects fid layer E e0 I i0 If D pgu sgu pdn sdn");
        return -1;
    }
    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, uIf = (uint32_t)If, ui0 = (uint32_t)i0;
    uint64_t u2I = 0, guw = 0, dnw = 0, gus = 0, dns = 0;
    uint64_t uE = (uint64_t)(uint32_t)E;
    uint64_t tot_guw = 0, tot_dnw = 0, tot_gus = 0, tot_dns = 0, gus_b = 0, dns_b = 0;
    if (!rt_awq_u64_mul(2u, (uint64_t)uI, &u2I) || u2I > (uint64_t)UINT32_MAX ||
        !rt_awq_u64_mul(u2I, (uint64_t)(uD >> 7), &gus) ||
        !rt_awq_u64_mul((uint64_t)uD, (uint64_t)(uI >> 7), &dns)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_MOE_W4: geometry overflow");
        return -1;
    }
    guw = rt_w4t_packed_words((uint32_t)u2I, uD);
    dnw = rt_w4t_packed_words(uD, uI);
    if (!rt_awq_u64_mul(uE, guw, &tot_guw) || !rt_awq_u64_mul(uE, dnw, &tot_dnw) ||
        !rt_awq_u64_mul(uE, gus, &tot_gus) || !rt_awq_u64_mul(uE, dns, &tot_dns) ||
        !rt_awq_u64_mul(tot_gus, 4u, &gus_b) || !rt_awq_u64_mul(tot_dns, 4u, &dns_b) ||
        gus_b > (uint64_t)SIZE_MAX || dns_b > (uint64_t)SIZE_MAX) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_MOE_W4: total buffer size overflow");
        return -1;
    }
    if (!rt_l3_fits(pgu, DT_U32, tot_guw) || !rt_l3_fits(sgu, DT_F32, tot_gus) ||
        !rt_l3_fits(pdn, DT_U32, tot_dnw) || !rt_l3_fits(sdn, DT_F32, tot_dns) ||
        (((uint64_t)pgu->dev_ptr & 15ULL) != 0ULL) || (((uint64_t)pdn->dev_ptr & 15ULL) != 0ULL) ||
        rt_l3_overlap(pgu, sgu) || rt_l3_overlap(pgu, pdn) || rt_l3_overlap(pgu, sdn) ||
        rt_l3_overlap(sgu, pdn) || rt_l3_overlap(sgu, sdn) || rt_l3_overlap(pdn, sdn)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SYMGPTQ_MOE_W4: destination buffer shape/alignment mismatch");
        return -1;
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;
    float *h_gus = (float *)malloc((size_t)gus_b);
    float *h_dns = (float *)malloc((size_t)dns_b);
    if (!h_gus || !h_dns) {
        free(h_gus); free(h_dns);
        RT_AWQ_ERR("ERR_OOM", "AWQ_LOAD_SYMGPTQ_MOE_W4: host scale buffer OOM");
        return -1;
    }
    bool ok = true;
    for (uint64_t e = 0; ok && e < uE; ++e) {
        char pfx[192];
        int iw, iz, isc, igi;
        uint64_t nf, kf;
        int ge = e0 + (int)e;
        CUdeviceptr d_pgu = pgu->dev_ptr + e * guw * 4u;
        CUdeviceptr d_pdn = pdn->dev_ptr + e * dnw * 4u;
        float *e_gus = h_gus + e * gus;
        float *e_dns = h_dns + e * dns;
        static const char *const gu_names[2] = {"gate_proj", "up_proj"};
        for (int k = 0; ok && k < 2; ++k) {
            snprintf(pfx, sizeof(pfx), "model.layers.%d.mlp.experts.%d.%s", layer, ge, gu_names[k]);
            ok = rt_awq_symgptq_lookup(f, pfx, uIf, uD, &iw, &iz, &isc, &igi, &nf, &kf, errcode, errbuf, errsz) &&
                 rt_awq_symgptq_check_sym(f, iz, igi, ui0, uI, 0, uD, errcode, errbuf, errsz) &&
                 rt_awq_symgptq_scales_host(f, isc, ui0, uI, 0, uD, e_gus + (uint64_t)k * uI * (uD >> 7),
                                            errcode, errbuf, errsz) &&
                 rt_awq_symgptq_repack_slice(st, s, f, iw, ui0, uI, 0, uD, d_pgu, (uint32_t)(k * (int)uI),
                                             errcode, errbuf, errsz);
        }
        if (ok) {
            snprintf(pfx, sizeof(pfx), "model.layers.%d.mlp.experts.%d.down_proj", layer, ge);
            ok = rt_awq_symgptq_lookup(f, pfx, uD, uIf, &iw, &iz, &isc, &igi, &nf, &kf, errcode, errbuf, errsz) &&
                 rt_awq_symgptq_check_sym(f, iz, igi, 0, uD, ui0, uI, errcode, errbuf, errsz) &&
                 rt_awq_symgptq_scales_host(f, isc, 0, uD, ui0, uI, e_dns, errcode, errbuf, errsz) &&
                 rt_awq_symgptq_repack_slice(st, s, f, iw, 0, uD, ui0, uI, d_pdn, 0u, errcode, errbuf, errsz);
        }
    }
    if (ok &&
        (st->cu.cuMemcpyHtoDAsync_v2(sgu->dev_ptr, h_gus, (size_t)gus_b, st->cu.stream) != CUDA_SUCCESS ||
         st->cu.cuMemcpyHtoDAsync_v2(sdn->dev_ptr, h_dns, (size_t)dns_b, st->cu.stream) != CUDA_SUCCESS)) {
        RT_AWQ_ERR("ERR_CUDA", "AWQ_LOAD_SYMGPTQ_MOE_W4: scale upload failed");
        ok = false;
    }
    CUresult sr = rt_cuda_sync(st);
    free(h_gus);
    free(h_dns);
    if (ok && sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_AWQ_ERR("ERR_CUDA", "AWQ_LOAD_SYMGPTQ_MOE_W4: sync failed");
        return -1;
    }
    if (ok) s->tensors_loaded += uE * 9u;
    return ok ? 1 : -1;
}

/* AWQ_LOAD_SAFETENSORS_AWQ_SLICED fid pk so zo 128 tok1 [..tok8]:
 * TP-sliced streaming AutoAWQ loader ("PREFIX[@r0:nr:c0:nc]"), repacking directly on GPU into W4T L3 layout. */
static int rt_awq_load_safetensors_awq_sliced(RtState *st, char **a, int nargs,
                                              char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_AWQ_ERR("ERR_CAPTURE", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED outside capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_AWQ_ERR("ERR_UNSUPPORTED", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED requires sm_80+ CUDA");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    RtSlot *pk = NULL, *so = NULL, *zo = NULL;
    int gsz = 0, np = nargs - 5;
    if (!f || np < 1 || np > 8 ||
        !rt_l3_slot(st, a[1], false, &pk) || !rt_l3_slot(st, a[2], false, &so) ||
        !rt_l3_slot(st, a[3], false, &zo) || !rt_parse_int(a[4], &gsz) || gsz != 128) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED expects fid pk so zo 128 tok1 [..tok8]");
        return -1;
    }
    if (rt_l3_overlap(pk, so) || rt_l3_overlap(pk, zo) || rt_l3_overlap(so, zo) ||
        (((uint64_t)pk->dev_ptr & 15ULL) != 0ULL) || (((uint64_t)so->dev_ptr & 3ULL) != 0ULL)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: overlapping/misaligned outputs");
        return -1;
    }
    if (!rt_awq_ensure_module(st, errcode, errbuf, errsz)) return -1;

    int iw[8], iz[8], isc[8];
    uint64_t r0[8], nr[8], c0[8], nc[8], nf[8], kf[8];
    uint64_t K = 0, tot_n = 0;
    size_t max_qw_b = 0, max_qz_b = 0, max_sc_b = 0;
    char tname[560];
    for (int i = 0; i < np; ++i) {
        char pfx[512];
        bool sliced = false;
        if (!rt_awq_parse_sym_tok(a[5 + i], pfx, sizeof(pfx), &sliced, &r0[i], &nr[i], &c0[i], &nc[i])) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: invalid token");
            return -1;
        }
        snprintf(tname, sizeof(tname), "%s.qweight", pfx); iw[i] = rt_st_lookup(f, tname);
        snprintf(tname, sizeof(tname), "%s.qzeros", pfx);  iz[i] = rt_st_lookup(f, tname);
        snprintf(tname, sizeof(tname), "%s.scales", pfx);  isc[i] = rt_st_lookup(f, tname);
        if (iw[i] < 0 || iz[i] < 0 || isc[i] < 0) {
            RT_AWQ_ERR("ERR_NOT_FOUND", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: missing tensors for %.200s", pfx);
            return -1;
        }
        const RtStTensor *tw = &f->tensors[iw[i]], *tz = &f->tensors[iz[i]], *ts = &f->tensors[isc[i]];
        int rtw = rt_st_dtypes[tw->dtype].rt, rtz = rt_st_dtypes[tz->dtype].rt, rts = rt_st_dtypes[ts->dtype].rt;
        if (tw->rank != 2 || tz->rank != 2 || ts->rank != 2 ||
            (rtw != DT_I32 && rtw != DT_U32) || (rtz != DT_I32 && rtz != DT_U32) ||
            rts < 0 || rt_awq_scale_dt_code((RtDtype)rts) < 0) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: bad rank/dtype for %.200s", pfx);
            return -1;
        }
        kf[i] = tw->shape[0];
        if (!rt_awq_u64_mul(tw->shape[1], 8u, &nf[i]) ||
            kf[i] < 128u || (kf[i] & 127u) || nf[i] < 8u || (nf[i] & 7u) ||
            tz->shape[0] != (kf[i] >> 7) || tz->shape[1] != (nf[i] >> 3) ||
            ts->shape[0] != (kf[i] >> 7) || ts->shape[1] != nf[i]) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: bad tensor shapes for %.200s", pfx);
            return -1;
        }
        if (!sliced) { r0[i] = 0; nr[i] = nf[i]; c0[i] = 0; nc[i] = kf[i]; }
        if (nr[i] < 8u || (nr[i] & 7u) || (r0[i] & 7u) || nc[i] < 128u || (nc[i] & 127u) || (c0[i] & 127u) ||
            r0[i] > nf[i] || nr[i] > nf[i] - r0[i] || c0[i] > kf[i] || nc[i] > kf[i] - c0[i]) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: invalid slice for %.200s", pfx);
            return -1;
        }
        if (i == 0) K = nc[i];
        else if (nc[i] != K) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: mismatched K");
            return -1;
        }
        if (!rt_awq_u64_add(tot_n, nr[i], &tot_n)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: total N overflow");
            return -1;
        }
        uint64_t wb = 0, zb = 0, sb = 0, es = (uint64_t)rt_st_dtypes[ts->dtype].size;
        if (!rt_awq_u64_mul(nc[i], (nr[i] >> 3) * 4u, &wb) ||
            !rt_awq_u64_mul(nc[i] >> 7, (nr[i] >> 3) * 4u, &zb) ||
            !rt_awq_u64_mul(nc[i] >> 7, nr[i] * es, &sb) ||
            wb > (uint64_t)SIZE_MAX || zb > (uint64_t)SIZE_MAX || sb > (uint64_t)SIZE_MAX) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: slice byte overflow");
            return -1;
        }
        if ((size_t)wb > max_qw_b) max_qw_b = (size_t)wb;
        if ((size_t)zb > max_qz_b) max_qz_b = (size_t)zb;
        if ((size_t)sb > max_sc_b) max_sc_b = (size_t)sb;
    }
    uint64_t G = K >> 7, out_sc_need = 0;
    if (K > (uint64_t)UINT32_MAX || G > 65535u || tot_n > (uint64_t)UINT32_MAX - 15u ||
        !rt_awq_u64_mul(tot_n, G, &out_sc_need) ||
        out_sc_need > (uint64_t)INT32_MAX * 256ULL) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: output geometry overflow");
        return -1;
    }
    uint32_t uNtot = (uint32_t)tot_n, uK = (uint32_t)K, uG = (uint32_t)G;
    uint64_t pk_need = rt_w4t_packed_words(uNtot, uK);
    if (!rt_l3_fits(pk, DT_U32, pk_need) || !rt_l3_fits(so, DT_F32, out_sc_need) || !rt_l3_fits(zo, DT_U8, out_sc_need)) {
        RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: destination buffer too small");
        return -1;
    }
    if (!rt_awq_ensure_buf(st, &st->cu.awq_qw_buf, &st->cu.awq_qw_alloc, max_qw_b) ||
        !rt_awq_ensure_buf(st, &st->cu.awq_qz_buf, &st->cu.awq_qz_alloc, max_qz_b) ||
        !rt_awq_ensure_buf(st, &st->cu.awq_sc_buf, &st->cu.awq_sc_alloc, max_sc_b)) {
        RT_AWQ_ERR("ERR_OOM", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: scratch GPU alloc failed");
        return -1;
    }
    uint32_t row_off = 0;
    CUdeviceptr ppk = pk->dev_ptr, pso = so->dev_ptr, pzo = zo->dev_ptr;
    for (int i = 0; i < np; ++i) {
        const RtStTensor *tw = &f->tensors[iw[i]], *tz = &f->tensors[iz[i]], *ts = &f->tensors[isc[i]];
        const RtStShard *shw = &f->shards[tw->shard], *shz = &f->shards[tz->shard], *shs = &f->shards[ts->shard];
        uint64_t es = (uint64_t)rt_st_dtypes[ts->dtype].size;
        uint64_t qw_row_b = 0, qw_copy_b = 0, qw_col_b = 0;
        uint64_t qz_row_b = 0, qz_copy_b = 0, qz_col_b = 0;
        uint64_t sc_row_b = 0, sc_copy_b = 0, sc_col_b = 0;
        uint64_t qw_base = 0, qw_c0 = 0, qw_off = 0;
        uint64_t qz_base = 0, qz_c0 = 0, qz_off = 0;
        uint64_t sc_base = 0, sc_c0 = 0, sc_off = 0;
        if (!rt_awq_u64_mul(tw->shape[1], 4u, &qw_row_b) || !rt_awq_u64_mul(nr[i] >> 3, 4u, &qw_copy_b) ||
            !rt_awq_u64_mul(r0[i] >> 3, 4u, &qw_col_b) ||
            !rt_awq_u64_mul(tz->shape[1], 4u, &qz_row_b) || !rt_awq_u64_mul(nr[i] >> 3, 4u, &qz_copy_b) ||
            !rt_awq_u64_mul(r0[i] >> 3, 4u, &qz_col_b) ||
            !rt_awq_u64_mul(ts->shape[1], es, &sc_row_b) || !rt_awq_u64_mul(nr[i], es, &sc_copy_b) ||
            !rt_awq_u64_mul(r0[i], es, &sc_col_b) ||
            !rt_awq_u64_add(shw->data_off, tw->begin, &qw_base) || !rt_awq_u64_mul(c0[i], qw_row_b, &qw_c0) ||
            !rt_awq_u64_add(qw_base, qw_c0, &qw_off) ||
            !rt_awq_u64_add(shz->data_off, tz->begin, &qz_base) || !rt_awq_u64_mul(c0[i] >> 7, qz_row_b, &qz_c0) ||
            !rt_awq_u64_add(qz_base, qz_c0, &qz_off) ||
            !rt_awq_u64_add(shs->data_off, ts->begin, &sc_base) || !rt_awq_u64_mul(c0[i] >> 7, sc_row_b, &sc_c0) ||
            !rt_awq_u64_add(sc_base, sc_c0, &sc_off)) {
            RT_AWQ_ERR("ERR_INVALID_ARG", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: shard offset overflow");
            return -1;
        }
        if (!rt_st_upload_strided_rows(st, s, shw, qw_off, nc[i], qw_row_b, qw_col_b, qw_copy_b, qw_copy_b,
                                       st->cu.awq_qw_buf, errcode, errbuf, errsz) ||
            !rt_st_upload_strided_rows(st, s, shz, qz_off, nc[i] >> 7, qz_row_b, qz_col_b, qz_copy_b, qz_copy_b,
                                       st->cu.awq_qz_buf, errcode, errbuf, errsz) ||
            !rt_st_upload_strided_rows(st, s, shs, sc_off, nc[i] >> 7, sc_row_b, sc_col_b, sc_copy_b, sc_copy_b,
                                       st->cu.awq_sc_buf, errcode, errbuf, errsz)) {
            return -1;
        }
        uint32_t uN = (uint32_t)nr[i];
        uint32_t usdt = (uint32_t)rt_awq_scale_dt_code((RtDtype)rt_st_dtypes[ts->dtype].rt);
        void *p1[] = {&st->cu.awq_qw_buf, &ppk, &uN, &uK, &row_off};
        unsigned gx1 = (unsigned)(((uN >> 3) + 7u) >> 3);
        if (rt_awq_launch3(st, RT_AWQ_FN_REPACK_AWQ_QW, gx1, uG, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
        void *p2[] = {&st->cu.awq_qz_buf, &st->cu.awq_sc_buf, &usdt, &pso, &pzo, &uN, &uG, &uNtot, &row_off};
        unsigned gx2 = (unsigned)(((uint64_t)uN * (uint64_t)uG + 255u) / 256u);
        if (rt_awq_launch3(st, RT_AWQ_FN_REPACK_AWQ_SZ, gx2, 1u, 1u, 256u, p2, errcode, errbuf, errsz) < 0) return -1;
        row_off += uN;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_AWQ_ERR("ERR_CUDA", "AWQ_LOAD_SAFETENSORS_AWQ_SLICED: sync failed");
        return -1;
    }
    s->tensors_loaded += (uint64_t)np * 3u;
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not an AWQ_ verb. */
static int rt_cuda_awq_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "AWQ_", 4) != 0) return 0;
    payload[0] = '\0';
    if (!rt_l3_supported(st)) {
        RT_AWQ_ERR("ERR_UNSUPPORTED", "AWQ/GPTQ kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    int nargs = ntoks - 3;
    char **a = toks + 3;
    if (strcmp(verb, "AWQ_PREPARE") == 0) {
        if (nargs != 0) { RT_AWQ_ERR("ERR_PARSE", "AWQ_PREPARE expects 0 args"); return -1; }
        return rt_awq_ensure_module(st, errcode, errbuf, errsz) &&
               rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
#ifdef ALIEN_ML_RT_CUDA_QWEN3_MOE_H
               rt_q3_ensure_module(st, errcode, errbuf, errsz) &&
#endif
               rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "AWQ_PLAN") == 0) {
        if (nargs != 3) { RT_AWQ_ERR("ERR_PARSE", "AWQ_PLAN expects 3 args"); return -1; }
        return rt_awq_plan(st, a, payload, psz, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_REPACK_AWQ") == 0) {
        if (nargs != 10) { RT_AWQ_ERR("ERR_PARSE", "AWQ_REPACK_AWQ expects 10 args"); return -1; }
        return rt_awq_repack_awq(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_REPACK_GPTQ") == 0) {
        if (nargs != 13) { RT_AWQ_ERR("ERR_PARSE", "AWQ_REPACK_GPTQ expects 13 args"); return -1; }
        return rt_awq_repack_gptq(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_LOAD_SAFETENSORS_AWQ") == 0) {
        return rt_awq_load_safetensors(st, false, a, nargs, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_LOAD_SAFETENSORS_AWQ_SLICED") == 0) {
        return rt_awq_load_safetensors_awq_sliced(st, a, nargs, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_LOAD_SAFETENSORS_GPTQ") == 0) {
        return rt_awq_load_safetensors(st, true, a, nargs, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_LOAD_SYMGPTQ_W4") == 0) {
        return rt_awq_load_symgptq_w4(st, a, nargs, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_LOAD_SYMGPTQ_MOE_W4") == 0) {
        if (nargs != 12) { RT_AWQ_ERR("ERR_PARSE", "AWQ_LOAD_SYMGPTQ_MOE_W4 expects 12 args"); return -1; }
        return rt_awq_load_symgptq_moe_w4(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_W4_GEMM") == 0) {
        if (nargs != 14) { RT_AWQ_ERR("ERR_PARSE", "AWQ_W4_GEMM expects 14 args"); return -1; }
        return rt_awq_w4_gemm(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_W4_DEQUANT") == 0) {
        if (nargs != 7) { RT_AWQ_ERR("ERR_PARSE", "AWQ_W4_DEQUANT expects 7 args"); return -1; }
        return rt_awq_w4_dequant(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_QKNORM_ROPE_KV_WRITE_FP8") == 0) {
        if (nargs != 17) { RT_AWQ_ERR("ERR_PARSE", "AWQ_QKNORM_ROPE_KV_WRITE_FP8 expects 17 args"); return -1; }
        return rt_awq_qknorm_rope_kv_fp8(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "AWQ_TRIM_SCRATCH") == 0) {
        if (nargs != 0) { RT_AWQ_ERR("ERR_PARSE", "AWQ_TRIM_SCRATCH expects 0 args"); return -1; }
        if (st->cu.is_capturing) { RT_AWQ_ERR("ERR_CAPTURE", "AWQ_TRIM_SCRATCH not allowed during capture"); return -1; }
        rt_awq_trim_scratch(st);
        return 1;
    }
    RT_AWQ_ERR("ERR_PARSE", "unknown AWQ verb");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_AWQ_GPTQ_H */
