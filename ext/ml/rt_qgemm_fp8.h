#ifndef ALIEN_ML_RT_QGEMM_FP8_H
#define ALIEN_ML_RT_QGEMM_FP8_H

#include "rt_cuda_fp8_ptx.h"
#include "rt_cublaslt_fp8.h"

/* Activation loads preserve BF16 exactly; only the stored weights are quantized.
 * Vector lanes sum partial dots, then reduce; CUDA sums in K order. */
static float rt_fp8_dot(const void *a, const uint8_t *q, const float *lut,
                        int64_t k, bool bf16, float scale) {
    int64_t i = 0;
    float sum = 0.0f;
#if defined(__AVX2__) && defined(__FMA__)
    __m256 accum = _mm256_setzero_ps(), vs = _mm256_set1_ps(scale);
    for (; i + 8 <= k; i += 8) {
        uint64_t packed;
        memcpy(&packed, q + i, sizeof(packed));
        __m256i ix = _mm256_cvtepu8_epi32(_mm_cvtsi64_si128((long long)packed));
        __m256 w = _mm256_mul_ps(_mm256_i32gather_ps(lut, ix, 4), vs);
        __m256 x;
        if (bf16) {
            __m128i raw = _mm_loadu_si128((const void *)((const uint16_t *)a + i));
            x = _mm256_castsi256_ps(_mm256_slli_epi32(_mm256_cvtepu16_epi32(raw), 16));
        } else {
            x = _mm256_loadu_ps((const float *)a + i);
        }
        accum = _mm256_fmadd_ps(x, w, accum);
    }
    float partial[8];
    _mm256_storeu_ps(partial, accum);
    for (int lane = 0; lane < 8; ++lane) sum += partial[lane];
#endif
    for (; i < k; ++i) {
        float x = bf16 ? rt_bf16_to_f32(((const uint16_t *)a)[i]) : ((const float *)a)[i];
        sum = fmaf(x, lut[q[i]] * scale, sum);
    }
    return sum;
}

typedef struct {
    const RtSlot *a;
    const uint8_t *w;
    const float *sc, *lut;
    float *out;
    int64_t mn, n, k;
} RtFp8Gemm;

/* Split contiguous output ranges without overflowing mn * tid. */
static void rt_fp8_qgemm_worker(void *data, int tid, int threads) {
    const RtFp8Gemm *d = data;
    int64_t chunk = d->mn / threads, rem = d->mn % threads;
    int64_t begin = tid * chunk + (tid < rem ? tid : rem);
    int64_t end = begin + chunk + (tid < rem);
    bool bf16 = d->a->dtype == DT_BF16;
    size_t size = bf16 ? sizeof(uint16_t) : sizeof(float);
    for (int64_t i = begin; i < end; ++i) {
        int64_t r = i / d->n, c = i % d->n;
        const uint8_t *arow = (const uint8_t *)d->a->host_ptr + (size_t)(r * d->k) * size;
        d->out[i] = rt_fp8_dot(arow, d->w + c * d->k, d->lut, d->k, bf16, d->sc[c]);
    }
}

static bool rt_fp8_cuda_load(RtState *st, const char *ptx, bool native) {
    CUmodule mod = NULL;
    CUfunction fn = NULL, pack = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, ptx, 0, NULL, NULL) != CUDA_SUCCESS || !mod) return false;
    if (st->cu.cuModuleGetFunction(&fn, mod, "alien_fp8_qgemm") != CUDA_SUCCESS || !fn ||
        (native && (st->cu.cuModuleGetFunction(&pack, mod, "alien_fp8_lt_pack") != CUDA_SUCCESS || !pack))) {
        (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    st->cu.fp8_mod = mod;
    st->cu.fn_fp8_qgemm = fn;
    st->cu.fn_fp8_lt_pack = pack;
    return true;
}

/* Probe opt-in native FP8 once per context, only by opt-in.
 * An older driver that cannot JIT the newer PTX uses the portable kernel. */
static bool rt_fp8_cuda_ready(RtState *st, char *ec, char *eb, size_t ez) {
    if (st->cu.fp8_mod) return true;
    if (st->cu.is_capturing)
        return rt_op_err(ec, eb, ez, "ERR_CUDA", "FP8 QGEMM must warm up before CUDA Graph capture");
    int arch = 0;
    if (strncmp(st->sm_arch, "sm_", 3) == 0 && rt_parse_int(st->sm_arch + 3, &arch) &&
        rt_fp8_native_allowed(getenv("ALIEN_ML_FP8_NATIVE"), arch, st->cu.is_mock) &&
        rt_fp8_cuda_load(st, RT_CUDA_FP8_NATIVE_PTX, true)) return true;
    if (rt_fp8_cuda_load(st, RT_CUDA_FP8_PTX, false)) return true;
    return rt_op_err(ec, eb, ez, "ERR_CUDA", "could not load FP8 QGEMM PTX");
}

/* Lt's activation scratch and validity flag are physically appended to C,
 * but neither is visible through its handle. Keeping them in the same
 * allocation gives them exactly C's graph lifetime, including PLAN_RUN's
 * detached scratch and output buffers. If allocation pressure prevents the
 * optional scratch, the caller retries with just the logical result. */
static int rt_fp8_lt_alloc(RtState *st, int64_t mn, int64_t mk, uint64_t *out_h, char *eb, size_t ez) {
    int64_t scratch_words = mk / 4 + 1; /* K multiple of 32 */
    int slot = rt_alloc_slot_ex(st, DT_F32, mn + scratch_words, false, out_h, eb, ez);
    if (slot >= 0) {
        st->slots[slot].numel = mn;
        st->slots[slot].nbytes = (size_t)mn * sizeof(float);
        st->active_bytes -= (size_t)scratch_words * sizeof(float);
    }
    return slot;
}

/* Reset, qualification, Lt, and the following QGEMM epilogue all enqueue
 * on st->cu.stream. The guard is ordered on that stream even in a graph. */
static bool rt_fp8_launch_lt(RtState *st, const RtLtEntry *lt, const RtSlot *a, const RtSlot *w,
                             const RtSlot *sc, CUdeviceptr out, CUdeviceptr dst, CUdeviceptr guard,
                             char *ec, char *eb, size_t ez) {
    if (!rt_pr_memset32(st, guard, 0, 1, ec, eb, ez)) return false;
    CUdeviceptr ap = a->dev_ptr, wp = w->dev_ptr, sp = sc->dev_ptr;
    uint64_t na = (uint64_t)a->numel, nw = (uint64_t)w->numel, ns = (uint64_t)sc->numel;
    uint32_t bf = a->dtype == DT_BF16;
    void *params[] = {&ap, &wp, &sp, &dst, &guard, &na, &nw, &ns, &bf};
    return rt_pr_launch(st, st->cu.fn_fp8_lt_pack, rt_cuda_grid_1d_capped(na + nw + ns, 256), 1, 1, 256, 1, 0,
                        params, "FP8 Lt qualification", ec, eb, ez) &&
           rt_fp8_lt_run(st, lt, dst, wp, out, ec, eb, ez);
}

static bool rt_fp8_cuda_qgemm(RtState *st, const RtSlot *a, const RtSlot *w, const RtSlot *sc,
                              int64_t m, int64_t n, int64_t k, int64_t mn,
                              uint64_t *out_h, char *ec, char *eb, size_t ez) {
    uint64_t nt = ((uint64_t)n + 15) / 16, grid = (((uint64_t)m + 15) / 16) * nt;
    if (grid > INT_MAX) return rt_op_err(ec, eb, ez, "BAD_SHAPE", "FP8 QGEMM grid too large");
    if (!rt_fp8_cuda_ready(st, ec, eb, ez)) return false;
    const RtLtEntry *lt = rt_fp8_lt_entry(st, m, n, k);
    int slot = lt ? rt_fp8_lt_alloc(st, mn, a->numel, out_h, eb, ez) : -1;
    if (slot < 0) {
        lt = NULL;
        slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, eb, ez);
    }
    if (slot < 0) return rt_op_err(ec, NULL, 0, "ERR_OOM", "");
    CUdeviceptr ap = a->dev_ptr, wp = w->dev_ptr, sp = sc->dev_ptr, cp = st->slots[slot].dev_ptr;
    CUdeviceptr packed = cp + st->slots[slot].nbytes, guard = lt ? packed + (uint64_t)a->numel : 0;
    uint32_t bf = a->dtype == DT_BF16;
    void *params[] = {&ap, &wp, &sp, &cp, &m, &n, &k, &nt, &bf, &guard};
    if ((!lt || rt_fp8_launch_lt(st, lt, a, w, sc, cp, packed, guard, ec, eb, ez)) &&
        rt_pr_launch(st, st->cu.fn_fp8_qgemm, (unsigned)grid, 1, 1, 16, 16, 0, params,
                     "FP8 QGEMM", ec, eb, ez)) return true;
    rt_free_slot_idx(st, slot);
    *out_h = 0;
    return false;
}

/* Shared standalone/batch/plan dispatch. Keep the existing integer QGEMM
 * interposer unchanged and validate all FP8 geometry before allocation. */
static bool rt_dispatch_qgemm(RtState *st, const char *mode, const RtSlot *a, const RtSlot *w, const RtSlot *sc,
                              int64_t m, int64_t n, int64_t k, uint64_t *out_h,
                              char *ec, char *eb, size_t ez) {
    if ((mode && mode[0] == 'q') || !rt_is_fp8(mode)) return rt_op_qgemm(st, mode, a, w, sc, m, n, k, out_h, ec, eb, ez);
    if (!a || !w || !sc || a->is_cuda != st->is_cuda || w->is_cuda != st->is_cuda || sc->is_cuda != st->is_cuda ||
        a->is_mmap || w->is_mmap || sc->is_mmap)
        return rt_op_err(ec, eb, ez, "BAD_HANDLE", "invalid FP8 QGEMM input handle");
    if ((a->dtype != DT_F32 && a->dtype != DT_BF16) || w->dtype != DT_U8 || sc->dtype != DT_F32)
        return rt_op_err(ec, eb, ez, "BAD_DTYPE", "FP8 QGEMM expects f32 or bf16 A, u8 W, f32 scales");
    if (m <= 0 || n <= 0 || k <= 0) return rt_op_err(ec, eb, ez, "BAD_ARGS", "FP8 QGEMM dimensions must be positive");
    int64_t mk, nk, mn;
    if (__builtin_mul_overflow(m, k, &mk) || __builtin_mul_overflow(n, k, &nk) || __builtin_mul_overflow(m, n, &mn))
        return rt_op_err(ec, eb, ez, "OVERFLOW", "FP8 QGEMM dimensions overflow");
    if (a->numel != mk || w->numel != nk || sc->numel != n)
        return rt_op_err(ec, eb, ez, "BAD_SHAPE", "FP8 QGEMM expects A[M,K], W[N,K], scale[N]");
    if (st->is_cuda) return rt_fp8_cuda_qgemm(st, a, w, sc, m, n, k, mn, out_h, ec, eb, ez);
    int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, eb, ez);
    if (slot < 0) return rt_op_err(ec, NULL, 0, "ERR_OOM", "");
    float lut[256];
    for (unsigned i = 0; i < 256; ++i) lut[i] = rt_fp8_decode((uint8_t)i);
    RtFp8Gemm job = {a, w->host_ptr, sc->host_ptr, lut, st->slots[slot].host_ptr, mn, n, k};
    int64_t work;
    if (__builtin_mul_overflow(mn, k, &work)) work = INT64_MAX;
    rt_pool_run(&st->pool, rt_tbe_choose_threads(st, work, mn, 65536, 4), rt_fp8_qgemm_worker, &job);
    return true;
}

#endif
