#ifndef ALIEN_ML_RT_DIST_SHM_DMA_H
#define ALIEN_ML_RT_DIST_SHM_DMA_H

/* rt_dist_shm_dma.h -- Full-Duplex Host-SHM DMA Collectives for Multi-GPU PCIe Nodes.
 *
 * Provides non-blocking, zero-SM-contention PCIe DMA + AVX-512 collective verbs on
 * single-node multi-GPU hosts (W in 2..8):
 *   1. FSDP8 Full-Duplex DMA Collectives (AG on H2D + RS on D2H run simultaneously):
 *        SHM_DMA_AG_ASYNC <pg> <in_h> <out_h> <wait_eid> <done_eid>
 *        SHM_DMA_RS_ASYNC <pg> <in_h> <out_h> <wait_eid> <done_eid>
 *        SHM_DMA_SYNC <pg>
 *      - AG pipelines 1/W D2H + (W-1)/W H2D + 1/W local D2D on dedicated copy streams
 *        with zero CPU threads and zero SM usage.
 *      - RS pipelines D2H into NUMA-local SHM, reduces all W shards in deterministic rank
 *        order 0..W-1 in FP32 with AVX-512 (single BF16 rounding), and H2Ds the 1/W BF16/F32
 *        reduced shard straight to `out` (zero GPU kernel launches, balanced full-duplex
 *        D2H/H2D when overlapped with next-step AG).
 *   2. Direct Host-SHM Context-Parallel KV Broadcast & dK/dV Reduction (Zig-Zag CP=2..8):
 *        SHM_CP_PREPARE <pg> <kv_bytes> <dkv_bytes>
 *        SHM_CP_KV_PUT <pg> <slot> <wait_eid> <done_eid> <n> <h0> ...
 *        SHM_CP_KV_GET <pg> <src> <slot> <wait_eid> <done_eid> <n> <h0> ...
 *        SHM_CP_KV_DONE <pg> <slot>
 *        SHM_CP_DKV_START <pg> <n_steps> <unit_elems>
 *        SHM_CP_DKV_PUT <pg> <dst> <step> <wait_eid> <done_eid> <n> <h0> ...
 *        SHM_CP_DKV_GET <pg> <wait_eid> <done_eid> <n> <h0> ...
 *      - Eliminates (W-1)-hop ring KV forwarding (1x D2H instead of 7x) and skips unused
 *        k1/v1 and dk1/dv1 transfers on causal j < r pairs, exploiting the step bijection
 *        dst = (r - step + W) % W for deterministic, double-buffered AVX-512 dK/dV reduction.
 *
 * Hardware-queue invariant (CUDA_DEVICE_MAX_CONNECTIONS):
 *   The six dedicated NON_BLOCKING copy streams (s_ag_up, s_ag_dn, s_rs_up, s_rs_dn, s_cp_up,
 *   s_cp_dn) issue cross-stream cuStreamWaitValue64 / cuStreamWriteValue64 pairs across ranks.
 *   That requires >= 2 independent hardware work queues; if CUDA_DEVICE_MAX_CONNECTIONS is
 *   explicitly set to <= 1 (forcing all streams onto one hardware queue), rt_dma_setup marks
 *   the channel unavailable so every collective falls back cleanly to NCCL with zero deadlock.
 *
 * Every collective falls back cleanly to NCCL when the SHM DMA channel is unavailable.
 * Included from alien_ml_rt.c after rt_cuda_fsdp_overlap.h. */

#include <sys/mman.h>
#if defined(__linux__)
#include <sys/syscall.h>
#endif
#include <fcntl.h>
#include <sched.h>
#if defined(__x86_64__) && (defined(__AVX512F__) || defined(__AVX2__))
#include <immintrin.h>
#endif

#define RT_DMA_MAX_W 8
#define RT_DMA_AG_DEPTH 4u
#define RT_DMA_AG_CHUNK (4u << 20)
#define RT_DMA_RS_DEPTH 8u
#define RT_DMA_RS_CHUNK (1u << 20)
#define RT_DMA_RS_MAX_JOBS 512u
#define RT_DMA_CP_MAX_JOBS 32u
#define RT_DMA_HELPERS 3
#define RT_DMA_CTL_BYTES 8192u
#define RT_DMA_REC_BYTES 256u
#define RT_DMA_MAGIC 0x31414D44u /* "DMA1" */
#define RT_DMA_CP_MAGIC 0x32414D44u /* "DMA2" */

enum { RT_DMA_NONE = 0, RT_DMA_READY = 1, RT_DMA_FAILED = 2 };

/* Shared control page layout (8 KiB, cache-line separated per rank). */
typedef struct {
    volatile uint64_t ag_up[8];         /* 0..63 */
    volatile uint64_t ag_dn[8];         /* 64..127 */
    volatile uint64_t rs_up[8];         /* 128..191 */
    volatile uint64_t rs_red[8];        /* 192..255 */
    volatile uint64_t rs_dn[8];         /* 256..319 */
    volatile uint64_t rs_go_up[8];      /* 320..383 */
    volatile uint64_t rs_go_dn[8];      /* 384..447 */
    volatile uint64_t cp_kv_up[2][8];   /* 448..575 */
    volatile uint64_t cp_kv_dn[2][8];   /* 576..703 */
    volatile uint64_t cp_dkv_up[2][8];  /* 704..831 */
    volatile uint64_t cp_dkv_dn[2][8];  /* 832..959 */
    volatile uint64_t cp_dkv_rdy[8];    /* 960..1023 */
    volatile uint64_t cp_dkv_get_dn[8]; /* 1024..1087 */
    uint8_t pad[RT_DMA_CTL_BYTES - 1088];
} RtDmaCtl;
_Static_assert(sizeof(RtDmaCtl) == RT_DMA_CTL_BYTES, "RtDmaCtl size");

typedef struct {
    uint32_t magic;
    int32_t rank;
    uint32_t ok;
    uint32_t phase;
    uint64_t aux0, aux1;
    char shm_name[64];
    uint8_t pad[RT_DMA_REC_BYTES - 96];
} RtDmaRec;
_Static_assert(sizeof(RtDmaRec) == RT_DMA_REC_BYTES, "RtDmaRec size");

typedef struct {
    uint64_t g0;
    uint64_t n_chunks;
    size_t sh_bytes;
    size_t chunk_bytes;
    int ar_mode; /* 0 = RS avg, 1 = AR sum, 2 = AR mean */
    bool bf16;
    uint64_t timeout_ms;
} RtDmaRsJob;

typedef struct {
    uint64_t gen;
    int n_steps;
    size_t unit_elems; /* f32 elements per single dK/dV tensor */
    uint64_t base_step_seq;
    uint64_t timeout_ms;
} RtDmaCpJob;

typedef struct {
    int mode; /* 0 = reduce_all (with scale), 1 = acc_f32 */
    const uint8_t *srcs[RT_DMA_MAX_W];
    int W;
    uint8_t *dst;
    const float *fsrc;
    float *fdst;
    size_t n_elems;
    float scale;
    bool bf16;
    bool overwrite;
    pthread_mutex_t mu;
    pthread_cond_t cv;
    atomic_uint_fast64_t gen;
    atomic_int done;
    atomic_int sleeping;
    atomic_int stop;
    int n_help;
    bool started;
    int node;
    pthread_t tid[RT_DMA_HELPERS];
} RtDmaPool;

typedef struct {
    int state;
    uint64_t gen;
    int W, rank, node;
    RtState *st;
    RtDmaPool rs_pool;
    RtDmaPool cp_pool;
    /* Main FSDP AG/RS SHM channel */
    char shm_name[64];
    uint8_t *map;
    size_t bytes;
    bool reg, linked;
    CUdeviceptr dev;
    /* Dedicated copy streams */
    CUstream s_ag_up, s_ag_dn;
    CUstream s_rs_up, s_rs_dn;
    CUstream s_cp_up, s_cp_dn;
    CUdeviceptr scratch;
    void *stage;
    /* Counters */
    uint64_t ag_gseq;
    uint64_t rs_gseq;
    uint64_t rs_slot_last[RT_DMA_RS_DEPTH];
    bool rs_slot_ar[RT_DMA_RS_DEPTH];
    /* Background RS worker thread + ring queue */
    bool rs_thr_started;
    pthread_t rs_thr;
    pthread_mutex_t rs_mu;
    pthread_cond_t rs_cv;
    pthread_cond_t rs_space_cv;
    pthread_cond_t rs_idle_cv;
    atomic_bool rs_stop;
    atomic_bool rs_fault;
    atomic_bool ag_fault;
    RtDmaRsJob rs_q[RT_DMA_RS_MAX_JOBS];
    uint32_t rs_head, rs_tail, rs_inflight;
    /* Optional Direct Context-Parallel KV/dKV SHM segment */
    int cp_state;
    char cp_shm_name[64];
    uint8_t *cp_map;
    size_t cp_bytes;
    size_t cp_kv_stride;  /* max bytes for 4 KV tensors per rank, 4 KiB aligned */
    size_t cp_dkv_stride; /* max bytes for 4 FP32 dKV tensors per rank, 4 KiB aligned */
    bool cp_reg, cp_linked;
    uint64_t cp_kv_gen[2];
    uint64_t cp_dkv_seq;      /* global incoming dKV step counter (1-based) */
    uint64_t cp_dkv_job_gen;  /* completed dKV accumulation generation */
    bool cp_thr_started;
    pthread_t cp_thr;
    pthread_mutex_t cp_mu;
    pthread_cond_t cp_cv;
    pthread_cond_t cp_space_cv;
    pthread_cond_t cp_idle_cv;
    atomic_bool cp_stop;
    atomic_bool cp_fault;
    RtDmaCpJob cp_q[RT_DMA_CP_MAX_JOBS];
    uint32_t cp_head, cp_tail, cp_inflight;
} RtDmaChan;

static RtDmaChan g_dma[RT_MAX_DIST_GROUPS];

/* -------------------------------------------------------------------------
 * Offset Helpers & SIMD Reduction Kernels
 * ------------------------------------------------------------------------- */

static inline RtDmaCtl *rt_dma_ctl(RtDmaChan *c) { return (RtDmaCtl *)c->map; }

static inline size_t rt_dma_ag_off(int r, uint64_t slot) {
    return RT_DMA_CTL_BYTES + ((size_t)r * RT_DMA_AG_DEPTH + (size_t)slot) * RT_DMA_AG_CHUNK;
}

static inline size_t rt_dma_rs_in_base(const RtDmaChan *c) {
    return RT_DMA_CTL_BYTES + (size_t)c->W * RT_DMA_AG_DEPTH * RT_DMA_AG_CHUNK;
}

/* RS input buffer: [owner q][writer r][slot] -> contiguous per owner so AVX-512 reduction is local. */
static inline size_t rt_dma_rs_in_off(const RtDmaChan *c, int owner, int writer, uint64_t slot) {
    return rt_dma_rs_in_base(c) +
           (((size_t)owner * (size_t)c->W + (size_t)writer) * RT_DMA_RS_DEPTH + (size_t)slot) * RT_DMA_RS_CHUNK;
}

/* RS output buffer: [owner q][slot], exact shard dtype (BF16 or F32, 1x RT_DMA_RS_CHUNK). */
static inline size_t rt_dma_rs_out_off(const RtDmaChan *c, int owner, uint64_t slot) {
    size_t in_total = (size_t)c->W * (size_t)c->W * RT_DMA_RS_DEPTH * RT_DMA_RS_CHUNK;
    return rt_dma_rs_in_base(c) + in_total +
           ((size_t)owner * RT_DMA_RS_DEPTH + (size_t)slot) * RT_DMA_RS_CHUNK;
}

/* Contiguous AR output buffer: [slot] (RT_DMA_RS_CHUNK bytes). Each rank backs its 1/W page-aligned
 * slice of the 1 MiB slot locally (100% NUMA-local for full 1 MiB chunks; sub-1 MiB chunks occupy
 * the contiguous prefix [0, len) so H2D stays a single DMA transfer). */
static inline size_t rt_dma_ar_out_off(const RtDmaChan *c, uint64_t slot) {
    size_t in_total = (size_t)c->W * (size_t)c->W * RT_DMA_RS_DEPTH * RT_DMA_RS_CHUNK;
    size_t rs_out_total = (size_t)c->W * RT_DMA_RS_DEPTH * RT_DMA_RS_CHUNK;
    return rt_dma_rs_in_base(c) + in_total + rs_out_total + (size_t)slot * RT_DMA_RS_CHUNK;
}

static inline size_t rt_dma_total_bytes(int W) {
    return RT_DMA_CTL_BYTES
         + (size_t)W * RT_DMA_AG_DEPTH * RT_DMA_AG_CHUNK
         + (size_t)W * (size_t)W * RT_DMA_RS_DEPTH * RT_DMA_RS_CHUNK
         + ((size_t)W + 1u) * RT_DMA_RS_DEPTH * RT_DMA_RS_CHUNK;
}

/* CP SHM layout: [kv: W x 2 x kv_stride][dkv_in: W x 2 x dkv_stride][dkv_acc: W x dkv_stride]. */
static inline size_t rt_dma_cp_kv_off(const RtDmaChan *c, int r, int slot) {
    return ((size_t)r * 2u + (size_t)slot) * c->cp_kv_stride;
}

static inline size_t rt_dma_cp_dkv_in_off(const RtDmaChan *c, int dst, int slot) {
    size_t kv_tot = (size_t)c->W * 2u * c->cp_kv_stride;
    return kv_tot + ((size_t)dst * 2u + (size_t)slot) * c->cp_dkv_stride;
}

static inline size_t rt_dma_cp_dkv_acc_off(const RtDmaChan *c, int owner) {
    size_t kv_tot = (size_t)c->W * 2u * c->cp_kv_stride;
    size_t in_tot = (size_t)c->W * 2u * c->cp_dkv_stride;
    return kv_tot + in_tot + (size_t)owner * c->cp_dkv_stride;
}

/* Reduces W BF16 or F32 buffers in rank order 0..W-1 in FP32, scales by scale (1.0 = sum, 1/W = mean),
 * and writes exact dtype to dst (matching rt_hr_f2bf & cvt.rn.bf16.f32 bit-for-bit, including subnormals). */
static void rt_dma_reduce_all(const uint8_t *const *srcs, int W, uint8_t *dst, size_t n_elems, bool bf16, float scale) {
    if (W <= 0 || n_elems == 0) return;
    const bool do_scale = (scale != 1.0f);
    size_t i = 0;
#if defined(__x86_64__) && defined(__AVX512F__) && defined(__AVX512BW__) && defined(__AVX512VL__)
    {
        const __m512 vscale = _mm512_set1_ps(scale);
        if (bf16) {
            uint16_t *y = (uint16_t *)dst;
            for (; i + 16u <= n_elems; i += 16u) {
                __m512 acc = _mm512_castsi512_ps(_mm512_slli_epi32(
                    _mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)((const uint16_t *)srcs[0] + i))), 16));
                for (int q = 1; q < W; ++q) {
                    __m512 fq = _mm512_castsi512_ps(_mm512_slli_epi32(
                        _mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)((const uint16_t *)srcs[q] + i))), 16));
                    acc = _mm512_add_ps(acc, fq);
                }
                if (do_scale) acc = _mm512_mul_ps(acc, vscale);
                /* Exact IEEE-754 RNE bf16 rounding matching rt_hr_f2bf & cvt.rn.bf16.f32 (preserves subnormals). */
                __m512i u = _mm512_castps_si512(acc);
                __m512i abs_u = _mm512_and_si512(u, _mm512_set1_epi32(0x7fffffff));
                __mmask16 is_nan = _mm512_cmpgt_epu32_mask(abs_u, _mm512_set1_epi32(0x7f800000));
                __m512i lsb = _mm512_and_si512(_mm512_srli_epi32(u, 16), _mm512_set1_epi32(1));
                __m512i rnd = _mm512_add_epi32(u, _mm512_add_epi32(_mm512_set1_epi32(0x7fff), lsb));
                __m512i res = _mm512_srli_epi32(rnd, 16);
                __m512i nan_v = _mm512_or_si512(_mm512_srli_epi32(u, 16), _mm512_set1_epi32(0x40));
                res = _mm512_mask_mov_epi32(res, is_nan, nan_v);
                _mm256_storeu_si256((__m256i *)(y + i), _mm512_cvtepi32_epi16(res));
            }
        } else {
            float *y = (float *)dst;
            for (; i + 16u <= n_elems; i += 16u) {
                __m512 acc = _mm512_loadu_ps((const float *)srcs[0] + i);
                for (int q = 1; q < W; ++q) acc = _mm512_add_ps(acc, _mm512_loadu_ps((const float *)srcs[q] + i));
                if (do_scale) acc = _mm512_mul_ps(acc, vscale);
                _mm512_storeu_ps(y + i, acc);
            }
        }
    }
#elif defined(__x86_64__) && defined(__AVX2__)
    if (!bf16) {
        const __m256 vscale = _mm256_set1_ps(scale);
        float *y = (float *)dst;
        for (; i + 8u <= n_elems; i += 8u) {
            __m256 acc = _mm256_loadu_ps((const float *)srcs[0] + i);
            for (int q = 1; q < W; ++q) acc = _mm256_add_ps(acc, _mm256_loadu_ps((const float *)srcs[q] + i));
            if (do_scale) acc = _mm256_mul_ps(acc, vscale);
            _mm256_storeu_ps(y + i, acc);
        }
    }
#endif
    for (; i < n_elems; ++i) {
        float s = bf16 ? rt_hr_bf2f(((const uint16_t *)srcs[0])[i]) : ((const float *)srcs[0])[i];
        for (int q = 1; q < W; ++q) {
            s += bf16 ? rt_hr_bf2f(((const uint16_t *)srcs[q])[i]) : ((const float *)srcs[q])[i];
        }
        if (do_scale) s *= scale;
        if (bf16) ((uint16_t *)dst)[i] = rt_hr_f2bf(s);
        else ((float *)dst)[i] = s;
    }
}

/* Accumulates FP32 src into FP32 dst (dst[i] += src[i], or dst[i] = src[i] when overwrite is true). */
static void rt_dma_acc_f32(float *dst, const float *src, size_t n_elems, bool overwrite) {
    if (overwrite) {
        memcpy(dst, src, n_elems * sizeof(float));
        return;
    }
    size_t i = 0;
#if defined(__x86_64__) && defined(__AVX512F__)
    for (; i + 16u <= n_elems; i += 16u) {
        __m512 a = _mm512_loadu_ps(dst + i);
        __m512 b = _mm512_loadu_ps(src + i);
        _mm512_storeu_ps(dst + i, _mm512_add_ps(a, b));
    }
#elif defined(__x86_64__) && defined(__AVX2__)
    for (; i + 8u <= n_elems; i += 8u) {
        __m256 a = _mm256_loadu_ps(dst + i);
        __m256 b = _mm256_loadu_ps(src + i);
        _mm256_storeu_ps(dst + i, _mm256_add_ps(a, b));
    }
#endif
    for (; i < n_elems; ++i) dst[i] += src[i];
}

/* Spins on a volatile uint64_t until *p >= want, bounded by deadline_ns and responsive to stop/fault flags. */
static bool rt_dma_wait_u64(volatile uint64_t *p, uint64_t want, uint64_t deadline_ns,
                            const atomic_bool *stop_flag, const atomic_bool *fault_flag) {
    unsigned spin = 0;
    while (__atomic_load_n(p, __ATOMIC_ACQUIRE) < want) {
        if (stop_flag && atomic_load_explicit(stop_flag, memory_order_acquire)) return false;
        if (fault_flag && atomic_load_explicit(fault_flag, memory_order_acquire)) return false;
        if ((++spin & 1023u) == 0) {
            if ((uint64_t)rt_fx_now_ns() > deadline_ns) return false;
            if ((spin & 0xfffffu) == 0) sched_yield();
        }
        rt_cpu_relax();
    }
    return true;
}

/* Validates a POSIX SHM object name received from rank 0 ("<prefix><safe chars>", no extra slash or traversal). */
static bool rt_dma_shm_name_ok(const char *name, const char *prefix) {
    if (!name || !prefix || name[0] != '/' || name[1] == '\0') return false;
    size_t plen = strlen(prefix);
    if (plen == 0 || strncmp(name, prefix, plen) != 0) return false;
    size_t nlen = strlen(name);
    if (nlen <= plen || nlen >= 64) return false;
    for (size_t i = 1; i < nlen; ++i) {
        unsigned char ch = (unsigned char)name[i];
        bool ok = (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
                  (ch >= '0' && ch <= '9') || ch == '-' || ch == '_';
        if (!ok) return false;
    }
    return true;
}

/* Opens an existing SHM object strictly without following symlinks and verifies regular file, UID, mode 0600, and size. */
static int rt_dma_shm_open_verified(const char *name, const char *prefix, size_t expected_bytes) {
    if (!rt_dma_shm_name_ok(name, prefix) || expected_bytes == 0 || expected_bytes > (size_t)INT64_MAX) return -1;
    int flags = O_RDWR;
#ifdef O_NOFOLLOW
    flags |= O_NOFOLLOW;
#endif
    int fd = shm_open(name, flags, 0600);
    if (fd < 0) return -1;
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_uid != geteuid() ||
        (sb.st_mode & 0077) != 0 || sb.st_size < 0 || (size_t)sb.st_size != expected_bytes) {
        close(fd);
        return -1;
    }
    return fd;
}

/* -------------------------------------------------------------------------
 * Per-Worker Cleanly-Joined AVX-512 Helper Pool (zero detached threads)
 * ------------------------------------------------------------------------- */

static void rt_dma_pool_exec_part(const RtDmaPool *p, int part) {
    int parts = p->n_help + 1;
    size_t tot = p->n_elems;
    size_t lo = (part == 0) ? 0u : (((tot * (size_t)part / (size_t)parts) + 63u) & ~(size_t)63u);
    size_t hi = (part + 1 == parts) ? tot : (((tot * (size_t)(part + 1) / (size_t)parts) + 63u) & ~(size_t)63u);
    if (lo > tot) lo = tot;
    if (hi > tot) hi = tot;
    if (hi <= lo) return;
    if (p->mode == 0) {
        size_t esz = p->bf16 ? 2u : 4u;
        const uint8_t *ps[RT_DMA_MAX_W];
        for (int q = 0; q < p->W; ++q) ps[q] = p->srcs[q] + lo * esz;
        rt_dma_reduce_all(ps, p->W, p->dst + lo * esz, hi - lo, p->bf16, p->scale);
    } else {
        rt_dma_acc_f32(p->fdst + lo, p->fsrc + lo, hi - lo, p->overwrite);
    }
}

typedef struct { RtDmaPool *p; int idx; } RtDmaHelpArg;

static void *rt_dma_pool_worker(void *arg) {
    RtDmaHelpArg *ha = (RtDmaHelpArg *)arg;
    RtDmaPool *p = ha->p;
    int me = ha->idx;
    free(ha);
    if (p->node >= 0) rt_hr_numa_place(NULL, 0, p->node);
    uint_fast64_t seen = 0;
    int64_t idle_since = 0;
    unsigned spins = 0;
    for (;;) {
        uint_fast64_t g = atomic_load_explicit(&p->gen, memory_order_acquire);
        if (g == seen) {
            if (atomic_load_explicit(&p->stop, memory_order_acquire)) break;
            if (idle_since == 0) {
                idle_since = rt_fx_now_ns();
                spins = 0;
            }
            if ((++spins & 1023u) == 0 && rt_fx_now_ns() - idle_since >= 3000000LL) {
                pthread_mutex_lock(&p->mu);
                atomic_fetch_add_explicit(&p->sleeping, 1, memory_order_seq_cst);
                while (!atomic_load_explicit(&p->stop, memory_order_seq_cst) &&
                       atomic_load_explicit(&p->gen, memory_order_seq_cst) == seen) {
                    pthread_cond_wait(&p->cv, &p->mu);
                }
                atomic_fetch_sub_explicit(&p->sleeping, 1, memory_order_seq_cst);
                pthread_mutex_unlock(&p->mu);
                idle_since = 0;
            } else {
                rt_cpu_relax();
            }
            continue;
        }
        seen = g;
        idle_since = 0;
        rt_dma_pool_exec_part(p, me + 1);
        atomic_fetch_add_explicit(&p->done, 1, memory_order_release);
    }
    return NULL;
}

static void rt_dma_pool_init(RtDmaPool *p, int node) {
    memset(p, 0, sizeof(*p));
    p->node = node;
    pthread_mutex_init(&p->mu, NULL);
    pthread_cond_init(&p->cv, NULL);
    for (int i = 0; i < RT_DMA_HELPERS; ++i) {
        RtDmaHelpArg *ha = (RtDmaHelpArg *)malloc(sizeof(*ha));
        if (!ha) break;
        ha->p = p;
        ha->idx = i;
        if (pthread_create(&p->tid[i], NULL, rt_dma_pool_worker, ha) != 0) {
            free(ha);
            break;
        }
        p->n_help = i + 1;
    }
    p->started = true;
}

static void rt_dma_pool_destroy(RtDmaPool *p) {
    if (!p->started) return;
    pthread_mutex_lock(&p->mu);
    atomic_store_explicit(&p->stop, 1, memory_order_seq_cst);
    pthread_cond_broadcast(&p->cv);
    pthread_mutex_unlock(&p->mu);
    for (int i = 0; i < p->n_help; ++i) pthread_join(p->tid[i], NULL);
    pthread_mutex_destroy(&p->mu);
    pthread_cond_destroy(&p->cv);
    p->started = false;
    p->n_help = 0;
}

static void rt_dma_pool_reduce(RtDmaPool *p, const uint8_t *const *srcs, int W, uint8_t *dst, size_t n_elems,
                               bool bf16, float scale) {
    if (W <= 0 || W > RT_DMA_MAX_W) return;
    if (!p->started || p->n_help == 0 || n_elems < 16384u) {
        rt_dma_reduce_all(srcs, W, dst, n_elems, bf16, scale);
        return;
    }
    p->mode = 0;
    for (int q = 0; q < W; ++q) p->srcs[q] = srcs[q];
    p->W = W;
    p->dst = dst;
    p->n_elems = n_elems;
    p->scale = scale;
    p->bf16 = bf16;
    atomic_store_explicit(&p->done, 0, memory_order_relaxed);
    atomic_fetch_add_explicit(&p->gen, 1, memory_order_seq_cst);
    if (atomic_load_explicit(&p->sleeping, memory_order_seq_cst) > 0) {
        pthread_mutex_lock(&p->mu);
        pthread_cond_broadcast(&p->cv);
        pthread_mutex_unlock(&p->mu);
    }
    rt_dma_pool_exec_part(p, 0);
    while (atomic_load_explicit(&p->done, memory_order_acquire) < p->n_help) rt_cpu_relax();
}

static void rt_dma_pool_avg(RtDmaPool *p, const uint8_t *const *srcs, int W, uint8_t *dst, size_t n_elems, bool bf16) {
    rt_dma_pool_reduce(p, srcs, W, dst, n_elems, bf16, 1.0f / (float)W);
}

static void rt_dma_pool_acc(RtDmaPool *p, float *dst, const float *src, size_t n_elems, bool overwrite) {
    if (!p->started || p->n_help == 0 || n_elems < 65536u) {
        rt_dma_acc_f32(dst, src, n_elems, overwrite);
        return;
    }
    p->mode = 1;
    p->fdst = dst;
    p->fsrc = src;
    p->n_elems = n_elems;
    p->overwrite = overwrite;
    atomic_store_explicit(&p->done, 0, memory_order_relaxed);
    pthread_mutex_lock(&p->mu);
    atomic_fetch_add_explicit(&p->gen, 1, memory_order_release);
    pthread_cond_broadcast(&p->cv);
    pthread_mutex_unlock(&p->mu);
    rt_dma_pool_exec_part(p, 0);
    while (atomic_load_explicit(&p->done, memory_order_acquire) < p->n_help) rt_cpu_relax();
}

/* -------------------------------------------------------------------------
 * Collective Setup Helpers
 * ------------------------------------------------------------------------- */

static bool rt_dma_allgather_rec(RtState *st, RtDistGroup *pg, RtDmaChan *c, const RtDmaRec *rec,
                                 char *errcode, char *errbuf, size_t errsz) {
    uint8_t *h = (uint8_t *)c->stage;
    size_t W = (size_t)pg->world_size;
    memcpy(h, rec, RT_DMA_REC_BYTES);
    CUstream s = st->cu.stream;
    rt_nccl_mark_launch(st);
    if (st->cu.cuMemcpyHtoDAsync_v2(c->scratch, h, RT_DMA_REC_BYTES, s) != CUDA_SUCCESS ||
        g_nccl.ncclAllGather((const void *)(uintptr_t)c->scratch,
                             (void *)(uintptr_t)(c->scratch + RT_DMA_REC_BYTES),
                             RT_DMA_REC_BYTES, ncclUint8, pg->nccl_comm, s) != ncclSuccess ||
        st->cu.cuMemcpyDtoHAsync_v2(h + RT_DMA_REC_BYTES * (W + 1), c->scratch + RT_DMA_REC_BYTES,
                                    RT_DMA_REC_BYTES * W, s) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "SHM DMA setup all-gather failed");
        return false;
    }
    return rt_nccl_wait(st, pg, "SHM DMA setup", errcode, errbuf, errsz);
}

static bool rt_dma_all_ok(const RtDmaChan *c, int W, uint32_t magic, uint32_t phase) {
    const RtDmaRec *all = (const RtDmaRec *)((const uint8_t *)c->stage + RT_DMA_REC_BYTES * (size_t)(W + 1));
    for (int j = 0; j < W; ++j) {
        if (all[j].magic != magic || all[j].rank != j || all[j].phase != phase || !all[j].ok) return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * Background Workers: FSDP ReduceScatter & Direct CP dK/dV Reduction
 * ------------------------------------------------------------------------- */

static void *rt_dma_rs_worker(void *arg) {
    RtDmaChan *c = (RtDmaChan *)arg;
    if (c->node >= 0) rt_hr_numa_place(NULL, 0, c->node);
    RtDmaCtl *ctl = rt_dma_ctl(c);
    for (;;) {
        pthread_mutex_lock(&c->rs_mu);
        while (!atomic_load_explicit(&c->rs_stop, memory_order_acquire) && c->rs_head == c->rs_tail) {
            pthread_cond_wait(&c->rs_cv, &c->rs_mu);
        }
        if (atomic_load_explicit(&c->rs_stop, memory_order_acquire)) {
            pthread_mutex_unlock(&c->rs_mu);
            break;
        }
        RtDmaRsJob job = c->rs_q[c->rs_head % RT_DMA_RS_MAX_JOBS];
        c->rs_head++;
        pthread_cond_signal(&c->rs_space_cv);
        pthread_mutex_unlock(&c->rs_mu);

        uint64_t deadline = (uint64_t)rt_fx_now_ns() + job.timeout_ms * 1000000ull;
        bool ok = !atomic_load_explicit(&c->rs_fault, memory_order_acquire);
        const size_t esz = job.bf16 ? 2u : 4u;
        const size_t chsz = job.chunk_bytes > 0 ? job.chunk_bytes : RT_DMA_RS_CHUNK;
        for (uint64_t k = 0; ok && k < job.n_chunks; ++k) {
            uint64_t g = job.g0 + k;
            uint64_t slot = (g - 1u) % RT_DMA_RS_DEPTH;
            uint64_t prev = c->rs_slot_last[slot];
            bool prev_ar = c->rs_slot_ar[slot];
            size_t off = (size_t)k * chsz;
            size_t len = (job.sh_bytes - off < chsz) ? (job.sh_bytes - off) : chsz;
            for (int q = 0; q < c->W && ok; ++q) {
                ok = rt_dma_wait_u64(&ctl->rs_up[q], g, deadline, &c->rs_stop, &c->rs_fault);
            }
            if (ok && prev != UINT64_MAX) {
                if (job.ar_mode != 0 || prev_ar) {
                    for (int q = 0; q < c->W && ok; ++q) {
                        ok = rt_dma_wait_u64(&ctl->rs_dn[q], prev, deadline, &c->rs_stop, &c->rs_fault);
                    }
                } else {
                    ok = rt_dma_wait_u64(&ctl->rs_dn[c->rank], prev, deadline, &c->rs_stop, &c->rs_fault);
                }
            }
            if (!ok) break;
            if (job.ar_mode == 0) {
                const uint8_t *srcs[RT_DMA_MAX_W];
                for (int q = 0; q < c->W; ++q) srcs[q] = c->map + rt_dma_rs_in_off(c, c->rank, q, slot);
                uint8_t *out_p = c->map + rt_dma_rs_out_off(c, c->rank, slot);
                rt_dma_pool_avg(&c->rs_pool, srcs, c->W, out_p, len / esz, job.bf16);
                c->rs_slot_last[slot] = g;
                c->rs_slot_ar[slot] = false;
                __atomic_store_n(&ctl->rs_go_dn[c->rank], g, __ATOMIC_RELEASE);
                __atomic_store_n(&ctl->rs_red[c->rank], g, __ATOMIC_RELEASE);
                for (int q = 0; q < c->W && ok; ++q) {
                    ok = rt_dma_wait_u64(&ctl->rs_red[q], g, deadline, &c->rs_stop, &c->rs_fault);
                }
                if (ok) __atomic_store_n(&ctl->rs_go_up[c->rank], g + RT_DMA_RS_DEPTH, __ATOMIC_RELEASE);
            } else {
                size_t b0 = 0, b1 = 0;
                if (len >= (size_t)c->W * 64u) {
                    size_t u64s = len / 64u;
                    b0 = (u64s * (size_t)c->rank / (size_t)c->W) * 64u;
                    b1 = (c->rank + 1 == c->W) ? len : (u64s * (size_t)(c->rank + 1) / (size_t)c->W) * 64u;
                } else {
                    size_t u16s = len / 16u;
                    b0 = (u16s * (size_t)c->rank / (size_t)c->W) * 16u;
                    b1 = (c->rank + 1 == c->W) ? len : (u16s * (size_t)(c->rank + 1) / (size_t)c->W) * 16u;
                }
                if (b1 > b0) {
                    const uint8_t *srcs[RT_DMA_MAX_W];
                    for (int q = 0; q < c->W; ++q) srcs[q] = c->map + rt_dma_rs_in_off(c, q, q, slot) + b0;
                    /* Write this rank's 1/W slice into the contiguous ar_out[slot] buffer (100% NUMA-local at 1 MiB). */
                    uint8_t *out_p = c->map + rt_dma_ar_out_off(c, slot) + b0;
                    float scale = (job.ar_mode == 2) ? (1.0f / (float)c->W) : 1.0f;
                    rt_dma_pool_reduce(&c->rs_pool, srcs, c->W, out_p, (b1 - b0) / esz, job.bf16, scale);
                }
                c->rs_slot_last[slot] = g;
                c->rs_slot_ar[slot] = true;
                __atomic_store_n(&ctl->rs_red[c->rank], g, __ATOMIC_RELEASE);
                for (int q = 0; q < c->W && ok; ++q) {
                    ok = rt_dma_wait_u64(&ctl->rs_red[q], g, deadline, &c->rs_stop, &c->rs_fault);
                }
                if (!ok) break;
                __atomic_store_n(&ctl->rs_go_dn[c->rank], g, __ATOMIC_RELEASE);
                __atomic_store_n(&ctl->rs_go_up[c->rank], g + RT_DMA_RS_DEPTH, __ATOMIC_RELEASE);
            }
        }
        if (!ok) {
            atomic_store_explicit(&c->rs_fault, true, memory_order_release);
            __atomic_store_n(&ctl->rs_go_up[c->rank], UINT64_MAX / 2, __ATOMIC_RELEASE);
            __atomic_store_n(&ctl->rs_go_dn[c->rank], UINT64_MAX / 2, __ATOMIC_RELEASE);
        }
        pthread_mutex_lock(&c->rs_mu);
        if (c->rs_inflight > 0) c->rs_inflight--;
        if (c->rs_inflight == 0 && c->rs_head == c->rs_tail) pthread_cond_broadcast(&c->rs_idle_cv);
        pthread_mutex_unlock(&c->rs_mu);
    }
    return NULL;
}

static void *rt_dma_cp_worker(void *arg) {
    RtDmaChan *c = (RtDmaChan *)arg;
    if (c->node >= 0) rt_hr_numa_place(NULL, 0, c->node);
    RtDmaCtl *ctl = rt_dma_ctl(c);
    for (;;) {
        pthread_mutex_lock(&c->cp_mu);
        while (!atomic_load_explicit(&c->cp_stop, memory_order_acquire) && c->cp_head == c->cp_tail) {
            pthread_cond_wait(&c->cp_cv, &c->cp_mu);
        }
        if (atomic_load_explicit(&c->cp_stop, memory_order_acquire)) {
            pthread_mutex_unlock(&c->cp_mu);
            break;
        }
        RtDmaCpJob job = c->cp_q[c->cp_head % RT_DMA_CP_MAX_JOBS];
        c->cp_head++;
        pthread_cond_signal(&c->cp_space_cv);
        pthread_mutex_unlock(&c->cp_mu);

        uint64_t deadline = (uint64_t)rt_fx_now_ns() + job.timeout_ms * 1000000ull;
        bool ok = !atomic_load_explicit(&c->cp_fault, memory_order_acquire);
        /* Wait for previous layer's H2D download of cp_dkv_acc[rank] to finish before overwriting. */
        if (ok && job.gen > 1u) {
            ok = rt_dma_wait_u64(&ctl->cp_dkv_get_dn[c->rank], job.gen - 1u, deadline, &c->cp_stop, &c->cp_fault);
        }
        float *acc = (float *)(c->cp_map + rt_dma_cp_dkv_acc_off(c, c->rank));
        bool have0 = false, have1 = false;
        const size_t u = job.unit_elems;

        for (int s = 1; ok && s <= job.n_steps; ++s) {
            uint64_t want = job.base_step_seq + (uint64_t)s;
            int slot = (int)(want & 1u);
            int sender = (c->rank + s) % c->W;
            ok = rt_dma_wait_u64(&ctl->cp_dkv_up[slot][c->rank], want, deadline, &c->cp_stop, &c->cp_fault);
            if (!ok) break;
            const float *in = (const float *)(c->cp_map + rt_dma_cp_dkv_in_off(c, c->rank, slot));
            /* Every sender != rank contributes dk0, dv0 (first 2*u f32 elements). */
            rt_dma_pool_acc(&c->cp_pool, acc, in, 2u * u, !have0);
            have0 = true;
            /* Only senders with sender < rank contribute dk1, dv1 (next 2*u f32 elements). */
            if (sender < c->rank) {
                rt_dma_pool_acc(&c->cp_pool, acc + 2u * u, in + 2u * u, 2u * u, !have1);
                have1 = true;
            }
            __atomic_store_n(&ctl->cp_dkv_dn[slot][c->rank], want, __ATOMIC_RELEASE);
        }
        if (ok) {
            if (!have0) memset(acc, 0, 2u * u * sizeof(float));
            if (c->rank > 0 && !have1) memset(acc + 2u * u, 0, 2u * u * sizeof(float));
            __atomic_store_n(&ctl->cp_dkv_rdy[c->rank], job.gen, __ATOMIC_RELEASE);
        } else {
            atomic_store_explicit(&c->cp_fault, true, memory_order_release);
            __atomic_store_n(&ctl->cp_dkv_rdy[c->rank], UINT64_MAX / 2, __ATOMIC_RELEASE);
        }
        pthread_mutex_lock(&c->cp_mu);
        if (c->cp_inflight > 0) c->cp_inflight--;
        if (c->cp_inflight == 0 && c->cp_head == c->cp_tail) pthread_cond_broadcast(&c->cp_idle_cv);
        pthread_mutex_unlock(&c->cp_mu);
    }
    return NULL;
}

/* -------------------------------------------------------------------------
 * Channel Lifecycle & Teardown
 * ------------------------------------------------------------------------- */

static bool rt_dma_sync_chan(RtState *st, RtDmaChan *c) {
    if (!c || c->state != RT_DMA_READY) return true;
    if (c->rs_thr_started) {
        pthread_mutex_lock(&c->rs_mu);
        while (c->rs_inflight > 0 || c->rs_head != c->rs_tail) {
            pthread_cond_wait(&c->rs_idle_cv, &c->rs_mu);
        }
        pthread_mutex_unlock(&c->rs_mu);
    }
    if (c->cp_thr_started) {
        pthread_mutex_lock(&c->cp_mu);
        while (c->cp_inflight > 0 || c->cp_head != c->cp_tail) {
            pthread_cond_wait(&c->cp_idle_cv, &c->cp_mu);
        }
        pthread_mutex_unlock(&c->cp_mu);
    }
    bool ok = !atomic_load_explicit(&c->rs_fault, memory_order_acquire) &&
              !atomic_load_explicit(&c->ag_fault, memory_order_acquire) &&
              !atomic_load_explicit(&c->cp_fault, memory_order_acquire);
    if (st && st->is_cuda && st->cu.loaded && !st->poisoned) {
        CUstream ss[6] = { c->s_ag_up, c->s_ag_dn, c->s_rs_up, c->s_rs_dn, c->s_cp_up, c->s_cp_dn };
        for (int i = 0; i < 6; ++i) {
            if (ss[i] && st->cu.cuStreamSynchronize && st->cu.cuStreamSynchronize(ss[i]) != CUDA_SUCCESS) {
                st->poisoned = true;
                ok = false;
            }
        }
    }
    return ok;
}

static void rt_dma_cap_free(RtState *st, int pg_id);
static bool rt_dma_cap_sync(RtState *st, int pg_id);

static bool rt_dma_sync_all(RtState *st) {
    bool ok = true;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dma[i].state == RT_DMA_READY && (!g_dma[i].st || g_dma[i].st == st) &&
            !rt_dma_sync_chan(st, &g_dma[i])) ok = false;
        if (!rt_dma_cap_sync(st, i)) ok = false;
    }
    return ok;
}

/* release_waits: full teardown only (rt_dma_free). A re-prepare keeps the shared control page, so releasing its
 * semaphores there would leave cp_dkv_rdy / cp_dkv_dn pre-satisfied for the next session's GPU waits. */
static void rt_dma_cp_free(RtState *st, RtDmaChan *c, bool release_waits) {
    if (c->cp_thr_started) {
        pthread_mutex_lock(&c->cp_mu);
        atomic_store_explicit(&c->cp_stop, true, memory_order_release);
        pthread_cond_broadcast(&c->cp_cv);
        pthread_cond_broadcast(&c->cp_space_cv);
        pthread_mutex_unlock(&c->cp_mu);
        pthread_join(c->cp_thr, NULL);
        pthread_mutex_destroy(&c->cp_mu);
        pthread_cond_destroy(&c->cp_cv);
        pthread_cond_destroy(&c->cp_space_cv);
        pthread_cond_destroy(&c->cp_idle_cv);
        c->cp_thr_started = false;
    }
    rt_dma_pool_destroy(&c->cp_pool);
    /* Release any GPU streams parked on cp_dkv_* wait values before synchronizing after an abrupt worker stop. */
    if (release_waits && c->map && c->rank >= 0 && c->rank < RT_DMA_MAX_W) {
        RtDmaCtl *ctl = rt_dma_ctl(c);
        __atomic_store_n(&ctl->cp_dkv_rdy[c->rank], UINT64_MAX / 2u, __ATOMIC_RELEASE);
        for (int sl = 0; sl < 2; ++sl) {
            __atomic_store_n(&ctl->cp_dkv_dn[sl][c->rank], UINT64_MAX / 2u, __ATOMIC_RELEASE);
        }
    }
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cuda_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cuda_ok && c->s_cp_up && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(c->s_cp_up);
    if (cuda_ok && c->s_cp_dn && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(c->s_cp_dn);
    if (cuda_ok && c->cp_reg && g_osg.cuMemHostUnregister) (void)g_osg.cuMemHostUnregister(c->cp_map);
    /* Keep still-CUDA-registered host mappings mapped under stuck capture to avoid GPU DMA page faults. */
    if (c->cp_map && (!c->cp_reg || !cap_blocked)) munmap(c->cp_map, c->cp_bytes);
    c->cp_reg = false;
    c->cp_map = NULL;
    if (c->cp_linked) shm_unlink(c->cp_shm_name);
    c->cp_linked = false;
    c->cp_state = RT_DMA_NONE;
    c->cp_bytes = c->cp_kv_stride = c->cp_dkv_stride = 0;
}

static void rt_dma_free(RtState *st, RtDmaChan *c) {
    rt_dma_cp_free(st, c, true);
    if (c->rs_thr_started) {
        pthread_mutex_lock(&c->rs_mu);
        atomic_store_explicit(&c->rs_stop, true, memory_order_release);
        pthread_cond_broadcast(&c->rs_cv);
        pthread_cond_broadcast(&c->rs_space_cv);
        pthread_mutex_unlock(&c->rs_mu);
        pthread_join(c->rs_thr, NULL);
        pthread_mutex_destroy(&c->rs_mu);
        pthread_cond_destroy(&c->rs_cv);
        pthread_cond_destroy(&c->rs_space_cv);
        pthread_cond_destroy(&c->rs_idle_cv);
        c->rs_thr_started = false;
    }
    rt_dma_pool_destroy(&c->rs_pool);
    /* Release any GPU streams parked on ag / rs_go_up / rs_go_dn before synchronizing after an abrupt worker stop. */
    if (c->map && c->rank >= 0 && c->rank < RT_DMA_MAX_W) {
        RtDmaCtl *ctl = rt_dma_ctl(c);
        __atomic_store_n(&ctl->ag_up[c->rank], UINT64_MAX / 2u, __ATOMIC_RELEASE);
        __atomic_store_n(&ctl->ag_dn[c->rank], UINT64_MAX / 2u, __ATOMIC_RELEASE);
        __atomic_store_n(&ctl->rs_go_up[c->rank], UINT64_MAX / 2u, __ATOMIC_RELEASE);
        __atomic_store_n(&ctl->rs_go_dn[c->rank], UINT64_MAX / 2u, __ATOMIC_RELEASE);
    }
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cuda_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    CUstream *ss[6] = { &c->s_ag_up, &c->s_ag_dn, &c->s_rs_up, &c->s_rs_dn, &c->s_cp_up, &c->s_cp_dn };
    for (int i = 0; i < 6; ++i) {
        if (*ss[i] && cuda_ok) {
            if (st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(*ss[i]);
            if (st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(*ss[i]);
        }
        *ss[i] = NULL;
    }
    if (cuda_ok && c->reg && g_osg.cuMemHostUnregister) (void)g_osg.cuMemHostUnregister(c->map);
    /* Keep still-CUDA-registered host mappings mapped under stuck capture to avoid GPU DMA page faults. */
    if (c->map && (!c->reg || !cap_blocked)) munmap(c->map, c->bytes);
    c->reg = false;
    c->map = NULL;
    if (c->linked) shm_unlink(c->shm_name);
    c->linked = false;
    if (c->scratch && cuda_ok && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(c->scratch);
    c->scratch = 0;
    if (c->stage) {
        if (cuda_ok && g_osg.cuMemFreeHost) (void)g_osg.cuMemFreeHost(c->stage);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(c->stage);
    }
    c->stage = NULL;
    memset(c, 0, sizeof(*c));
}

static void rt_dma_group_closing(int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return;
    RtDmaChan *c = &g_dma[pg_id];
    RtState *owner = c->st;
    if (owner && (c->state != RT_DMA_NONE || c->map || c->cp_map)) rt_dma_free(owner, c);
    rt_dma_cap_free(NULL, pg_id);
}

static void rt_dma_cleanup_all(RtState *st) {
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dma[i].state != RT_DMA_NONE || g_dma[i].map || g_dma[i].cp_map) {
            rt_dma_free(g_dma[i].st ? g_dma[i].st : st, &g_dma[i]);
        }
        rt_dma_cap_free(st, i);
    }
}

/* Creates a sized POSIX SHM object and optionally pre-allocates a small header prefix (e.g. control page).
 * Remaining disjoint per-rank ranges are backed via per-rank NUMA-local posix_fallocate before mmap so small
 * /dev/shm returns ENOSPC cleanly (zero SIGBUS) while every rank's buffers sit on its GPU's local NUMA node. */
static bool rt_dma_shm_create_sized(const char *name, size_t bytes, size_t prealloc_head, bool *linked_out) {
    *linked_out = false;
    if (!rt_dma_shm_name_ok(name, "/alien-") || bytes == 0 || bytes > (size_t)INT64_MAX || prealloc_head > bytes)
        return false;
    int flags = O_RDWR | O_CREAT | O_EXCL;
#ifdef O_NOFOLLOW
    flags |= O_NOFOLLOW;
#endif
    int fd = shm_open(name, flags, 0600);
    if (fd < 0) return false;
    *linked_out = true;
    struct stat sb;
    bool ok = (fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_uid == geteuid() &&
               (sb.st_mode & 0077) == 0 && ftruncate(fd, (off_t)bytes) == 0);
    if (ok && prealloc_head > 0) ok = (rt_posix_fallocate(fd, 0, (off_t)prealloc_head) == 0);
    close(fd);
    if (!ok) {
        shm_unlink(name);
        *linked_out = false;
    }
    return ok;
}

static bool rt_dma_ensure_rs_thread(RtDmaChan *c);
static bool rt_dma_ensure_cp_thread(RtDmaChan *c);

static bool rt_dma_setup(RtState *st, RtDistGroup *pg, RtDmaChan *c,
                         char *errcode, char *errbuf, size_t errsz) {
    rt_hr_resolve(st);
    const char *mc_env = getenv("CUDA_DEVICE_MAX_CONNECTIONS");
    bool single_hw_q = (mc_env && *mc_env && atoi(mc_env) <= 1);
    const char *force_dma = getenv("ALIEN_ML_SHM_DMA_FORCE");
    bool skip_nvlink = !(force_dma && strcmp(force_dma, "1") == 0) && rt_os_prefer_p2p(st);
    if (single_hw_q || skip_nvlink || !g_hrg.wait64 || !g_hrg.write64 || !g_osg.cuMemHostRegister || !g_osg.cuMemHostUnregister ||
        !g_osg.cuMemHostGetDevicePointer || !g_osg.cuMemHostAlloc || !g_osg.cuMemFreeHost ||
        pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W) {
        c->state = RT_DMA_FAILED;
        c->gen = g_dist_close_gen[pg->pg_id];
        c->st = st;
        return true;
    }
    if (c->map || c->state != RT_DMA_NONE) rt_dma_free(c->st ? c->st : st, c);
    c->st = st;
    c->W = pg->world_size;
    c->rank = pg->rank;
    c->node = rt_hr_numa_node(st);
    c->gen = g_dist_close_gen[pg->pg_id];
    c->state = RT_DMA_FAILED;
    c->bytes = rt_dma_total_bytes(c->W);

    size_t W = (size_t)c->W;
    if (st->cu.cuMemAlloc_v2(&c->scratch, RT_DMA_REC_BYTES * (W + 1)) != CUDA_SUCCESS ||
        g_osg.cuMemHostAlloc(&c->stage, 2u * RT_DMA_REC_BYTES * (W + 1), 0u) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "SHM DMA setup staging alloc failed");
        uint64_t gen = c->gen;
        rt_dma_free(st, c);
        c->state = RT_DMA_FAILED;
        c->gen = gen;
        c->st = st;
        return false;
    }

    RtDmaRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.magic = RT_DMA_MAGIC;
    rec.rank = pg->rank;
    rec.phase = 1;
    if (pg->rank == 0) {
        static _Atomic uint32_t ctr = 0;
        uint32_t id = atomic_fetch_add_explicit(&ctr, 1u, memory_order_relaxed) + 1u;
        snprintf(c->shm_name, sizeof(c->shm_name), "/alien-dma-%d-%d-%" PRIu64 "-%u",
                 (int)getpid(), pg->pg_id, c->gen, id);
        rec.ok = rt_dma_shm_create_sized(c->shm_name, c->bytes, RT_DMA_CTL_BYTES, &c->linked) ? 1u : 0u;
        snprintf(rec.shm_name, sizeof(rec.shm_name), "%s", c->shm_name);
    } else {
        rec.ok = 1;
    }
    if (!rt_dma_allgather_rec(st, pg, c, &rec, errcode, errbuf, errsz)) {
        uint64_t gen = c->gen;
        rt_dma_free(st, c);
        c->state = RT_DMA_FAILED;
        c->gen = gen;
        c->st = st;
        return false;
    }
    const RtDmaRec *all = (const RtDmaRec *)((const uint8_t *)c->stage + RT_DMA_REC_BYTES * (W + 1));
    bool ok1 = rt_dma_all_ok(c, c->W, RT_DMA_MAGIC, 1);
    bool falloc_ok = false;
    if (ok1) {
        char name[64];
        snprintf(name, sizeof(name), "%.*s", (int)(sizeof(all[0].shm_name) - 1), all[0].shm_name);
        int fd = rt_dma_shm_open_verified(name, "/alien-dma-", c->bytes);
        if (fd >= 0) {
            {
                size_t ag_off = rt_dma_ag_off(c->rank, 0);
                size_t ag_len = (size_t)RT_DMA_AG_DEPTH * RT_DMA_AG_CHUNK;
                size_t rs_in_off = rt_dma_rs_in_off(c, c->rank, 0, 0);
                size_t rs_in_len = (size_t)c->W * RT_DMA_RS_DEPTH * RT_DMA_RS_CHUNK;
                size_t rs_out_off = rt_dma_rs_out_off(c, c->rank, 0);
                size_t rs_out_len = (size_t)RT_DMA_RS_DEPTH * RT_DMA_RS_CHUNK;
                size_t ar_sh = (RT_DMA_RS_CHUNK / (size_t)c->W) & ~(size_t)4095u;
                size_t ar_ooff = (size_t)c->rank * ar_sh;
                size_t ar_olen = (c->rank + 1 == c->W) ? (RT_DMA_RS_CHUNK - ar_ooff) : ar_sh;
                rt_hr_numa_place(NULL, 0, c->node);
                rt_hr_numa_mempolicy(c->node);
                bool aok = rt_posix_fallocate(fd, (off_t)ag_off, (off_t)ag_len) == 0 &&
                           rt_posix_fallocate(fd, (off_t)rs_in_off, (off_t)rs_in_len) == 0 &&
                           rt_posix_fallocate(fd, (off_t)rs_out_off, (off_t)rs_out_len) == 0;
                for (unsigned j = 0; aok && j < RT_DMA_RS_DEPTH; ++j) {
                    aok = rt_posix_fallocate(fd, (off_t)(rt_dma_ar_out_off(c, j) + ar_ooff), (off_t)ar_olen) == 0;
                }
                rt_hr_numa_mempolicy(-1);
                if (aok) {
                    void *m = mmap(NULL, c->bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                    if (m != MAP_FAILED) {
                        c->map = (uint8_t *)m;
                        if (pg->rank == 0) memset(c->map, 0, RT_DMA_CTL_BYTES);
                        memset(c->map + ag_off, 0, ag_len);
                        memset(c->map + rs_in_off, 0, rs_in_len);
                        memset(c->map + rs_out_off, 0, rs_out_len);
                        for (unsigned j = 0; j < RT_DMA_RS_DEPTH; ++j) {
                            memset(c->map + rt_dma_ar_out_off(c, j) + ar_ooff, 0, ar_olen);
                        }
                        falloc_ok = true;
                    }
                }
            }
            close(fd);
        }
    }
    rec.phase = 2;
    rec.ok = ok1 && falloc_ok && c->map != NULL;
    if (!rt_dma_allgather_rec(st, pg, c, &rec, errcode, errbuf, errsz)) {
        uint64_t gen = c->gen;
        rt_dma_free(st, c);
        c->state = RT_DMA_FAILED;
        c->gen = gen;
        c->st = st;
        return false;
    }
    bool ok2 = rt_dma_all_ok(c, c->W, RT_DMA_MAGIC, 2);
    bool lok = ok2 && g_osg.cuMemHostRegister(c->map, c->bytes, 0x1u | 0x2u) == CUDA_SUCCESS;
    c->reg = lok;
    lok = lok && g_osg.cuMemHostGetDevicePointer(&c->dev, c->map, 0) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_ag_up, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_ag_dn, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_rs_up, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_rs_dn, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_cp_up, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_cp_dn, 0x1u) == CUDA_SUCCESS &&
          rt_dma_ensure_rs_thread(c);
    rec.phase = 3;
    rec.ok = lok;
    if (!rt_dma_allgather_rec(st, pg, c, &rec, errcode, errbuf, errsz)) {
        uint64_t gen = c->gen;
        rt_dma_free(st, c);
        c->state = RT_DMA_FAILED;
        c->gen = gen;
        c->st = st;
        return false;
    }
    if (c->linked) {
        shm_unlink(c->shm_name);
        c->linked = false;
    }
    if (!rt_dma_all_ok(c, c->W, RT_DMA_MAGIC, 3)) {
        uint64_t gen = c->gen;
        rt_dma_free(st, c);
        c->state = RT_DMA_FAILED;
        c->gen = gen;
        c->st = st;
        return true;
    }
    atomic_store_explicit(&c->ag_fault, false, memory_order_relaxed);
    c->ag_gseq = c->rs_gseq = 0;
    for (unsigned j = 0; j < RT_DMA_RS_DEPTH; ++j) {
        c->rs_slot_last[j] = UINT64_MAX;
        c->rs_slot_ar[j] = false;
    }
    /* Pre-release initial RS_DEPTH slots so s_rs_up never stalls on job 0 or across back-to-back jobs. */
    __atomic_store_n(&rt_dma_ctl(c)->rs_go_up[c->rank], RT_DMA_RS_DEPTH, __ATOMIC_RELEASE);
    c->state = RT_DMA_READY;
    return true;
}

static bool rt_dma_ensure_rs_thread(RtDmaChan *c) {
    if (c->rs_thr_started) return true;
    pthread_mutex_init(&c->rs_mu, NULL);
    pthread_cond_init(&c->rs_cv, NULL);
    pthread_cond_init(&c->rs_space_cv, NULL);
    pthread_cond_init(&c->rs_idle_cv, NULL);
    atomic_store_explicit(&c->rs_stop, false, memory_order_relaxed);
    atomic_store_explicit(&c->rs_fault, false, memory_order_relaxed);
    c->rs_head = c->rs_tail = c->rs_inflight = 0;
    rt_dma_pool_init(&c->rs_pool, c->node);
    if (pthread_create(&c->rs_thr, NULL, rt_dma_rs_worker, c) != 0) {
        rt_dma_pool_destroy(&c->rs_pool);
        pthread_mutex_destroy(&c->rs_mu);
        pthread_cond_destroy(&c->rs_cv);
        pthread_cond_destroy(&c->rs_space_cv);
        pthread_cond_destroy(&c->rs_idle_cv);
        return false;
    }
    c->rs_thr_started = true;
    return true;
}

static bool rt_dma_ensure_cp_thread(RtDmaChan *c) {
    if (c->cp_thr_started) return true;
    pthread_mutex_init(&c->cp_mu, NULL);
    pthread_cond_init(&c->cp_cv, NULL);
    pthread_cond_init(&c->cp_space_cv, NULL);
    pthread_cond_init(&c->cp_idle_cv, NULL);
    atomic_store_explicit(&c->cp_stop, false, memory_order_relaxed);
    atomic_store_explicit(&c->cp_fault, false, memory_order_relaxed);
    c->cp_head = c->cp_tail = c->cp_inflight = 0;
    rt_dma_pool_init(&c->cp_pool, c->node);
    if (pthread_create(&c->cp_thr, NULL, rt_dma_cp_worker, c) != 0) {
        rt_dma_pool_destroy(&c->cp_pool);
        pthread_mutex_destroy(&c->cp_mu);
        pthread_cond_destroy(&c->cp_cv);
        pthread_cond_destroy(&c->cp_space_cv);
        pthread_cond_destroy(&c->cp_idle_cv);
        return false;
    }
    c->cp_thr_started = true;
    return true;
}

static bool rt_dma_check_pg_owner(RtState *st, RtDistGroup *pg, const char *verb,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (pg->owner && pg->owner != st) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: pg_id %d belongs to another session", verb, pg->pg_id);
        return false;
    }
    return true;
}

static bool rt_dma_ensure_chan(RtState *st, RtDistGroup *pg, RtDmaChan **out,
                               char *errcode, char *errbuf, size_t errsz) {
    RtDmaChan *c = &g_dma[pg->pg_id];
    if (c->state != RT_DMA_NONE && c->gen == g_dist_close_gen[pg->pg_id] && c->st && c->st != st) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM DMA: pg_id %d belongs to another session", pg->pg_id);
        return false;
    }
    if (c->state == RT_DMA_READY && c->gen == g_dist_close_gen[pg->pg_id]) {
        *out = c;
        return true;
    }
    if (c->state == RT_DMA_FAILED && c->gen == g_dist_close_gen[pg->pg_id]) {
        *out = NULL;
        return true;
    }
    if (!rt_dma_setup(st, pg, c, errcode, errbuf, errsz)) return false;
    *out = (c->state == RT_DMA_READY) ? c : NULL;
    return true;
}

/* -------------------------------------------------------------------------
 * 1. SHM_DMA_AG_ASYNC: Full-Duplex Pipelined Host-SHM DMA AllGather
 * ------------------------------------------------------------------------- */

static bool rt_dma_ag_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                            int wait_eid, int done_eid,
                            char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return false;
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!rt_dma_check_pg_owner(st, pg, "SHM_DMA_AG_ASYNC", errcode, errbuf, errsz)) return false;
    RtSlot *s_in = rt_lookup_handle(st, in_h);
    RtSlot *s_out = rt_lookup_handle(st, out_h);
    if (!s_in || !s_out || !s_in->is_cuda || !s_out->is_cuda) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: stale or non-CUDA handle");
        return false;
    }
    if (!rt_fsdp_check_dtype(s_in, s_out, errcode, errbuf, errsz)) return false;
    int W = pg->world_size;
    int64_t expected_out = 0;
    if (W <= 0 || __builtin_mul_overflow(s_in->numel, (int64_t)W, &expected_out) || s_out->numel != expected_out) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: out.numel must equal in.numel * W");
        return false;
    }
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: requires active NCCL process group");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) {
        return false;
    }
    if (W == 1 || s_in->nbytes == 0 || (s_in->nbytes & 15u) != 0) {
        return rt_fsdp_ag_async(st, pg_id, in_h, out_h, wait_eid, done_eid, errcode, errbuf, errsz);
    }
    RtDmaChan *c = NULL;
    if (!rt_dma_ensure_chan(st, pg, &c, errcode, errbuf, errsz)) return false;
    if (!c) {
        return rt_fsdp_ag_async(st, pg_id, in_h, out_h, wait_eid, done_eid, errcode, errbuf, errsz);
    }
    if (atomic_load_explicit(&c->ag_fault, memory_order_acquire)) {
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: channel faulted on prior collective");
        return false;
    }

    if (!rt_streams_wait_event_on(st, ss, c->s_ag_up, wait_eid, errcode, errbuf, errsz) ||
        !rt_streams_wait_event_on(st, ss, c->s_ag_dn, wait_eid, errcode, errbuf, errsz)) {
        return false;
    }

    CudaApi *cu = &st->cu;
    size_t sh_b = s_in->nbytes;
    uint64_t nch = (sh_b + RT_DMA_AG_CHUNK - 1u) / RT_DMA_AG_CHUNK;
    uint64_t g0 = c->ag_gseq;
    CUdeviceptr ag_up_base = c->dev + offsetof(RtDmaCtl, ag_up);
    CUdeviceptr ag_dn_base = c->dev + offsetof(RtDmaCtl, ag_dn);

    /* Own shard D2D copy on s_ag_dn (full HBM bandwidth, zero PCIe traffic). */
    if (cu->cuMemcpyDtoDAsync_v2(s_out->dev_ptr + (size_t)c->rank * sh_b, s_in->dev_ptr, sh_b, c->s_ag_dn) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->ag_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: local D2D copy failed");
        return false;
    }

    for (uint64_t k = 0; k < nch; ++k) {
        uint64_t g = g0 + k + 1u;
        uint64_t slot = (g - 1u) % RT_DMA_AG_DEPTH;
        size_t off = (size_t)k * RT_DMA_AG_CHUNK;
        size_t len = (sh_b - off < RT_DMA_AG_CHUNK) ? (sh_b - off) : RT_DMA_AG_CHUNK;
        if (g > RT_DMA_AG_DEPTH) {
            uint64_t prev = g - RT_DMA_AG_DEPTH;
            for (int q = 0; q < W; ++q) {
                if (q != c->rank && g_hrg.wait64(c->s_ag_up, ag_dn_base + (size_t)q * 8u, prev, 0u) != CUDA_SUCCESS) {
                    atomic_store_explicit(&c->ag_fault, true, memory_order_release);
                    strcpy(errcode, "ERR_CUDA");
                    snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: wait64(ag_dn) failed");
                    return false;
                }
            }
        }
        if (cu->cuMemcpyDtoHAsync_v2(c->map + rt_dma_ag_off(c->rank, slot), s_in->dev_ptr + off, len, c->s_ag_up) != CUDA_SUCCESS ||
            g_hrg.write64(c->s_ag_up, ag_up_base + (size_t)c->rank * 8u, g, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->ag_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: D2H upload failed");
            return false;
        }
        for (int q = 0; q < W; ++q) {
            if (q == c->rank) continue;
            if (g_hrg.wait64(c->s_ag_dn, ag_up_base + (size_t)q * 8u, g, 0u) != CUDA_SUCCESS ||
                cu->cuMemcpyHtoDAsync_v2(s_out->dev_ptr + (size_t)q * sh_b + off,
                                         c->map + rt_dma_ag_off(q, slot), len, c->s_ag_dn) != CUDA_SUCCESS) {
                atomic_store_explicit(&c->ag_fault, true, memory_order_release);
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: H2D download failed");
                return false;
            }
        }
        if (g_hrg.write64(c->s_ag_dn, ag_dn_base + (size_t)c->rank * 8u, g, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->ag_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: write64(ag_dn) failed");
            return false;
        }
    }
    /* Join this rank's own s_ag_up into s_ag_dn before done_eid so callers waiting on done_eid
     * can safely overwrite/free `in` without racing against in-flight local D2H chunks. */
    if (g_hrg.wait64(c->s_ag_dn, ag_up_base + (size_t)c->rank * 8u, g0 + nch, 0u) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->ag_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC: wait64(self ag_up) failed");
        return false;
    }
    c->ag_gseq = g0 + nch;
    return rt_streams_record_event_on(st, ss, c->s_ag_dn, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * 2. SHM_DMA_RS_ASYNC: Full-Duplex Host-SHM DMA ReduceScatter-Avg
 *    (Balanced 8/8 D2H + 1/8 BF16/F32 H2D, zero GPU kernel launches!)
 * ------------------------------------------------------------------------- */

static bool rt_dma_rs_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                            int wait_eid, int done_eid,
                            char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return false;
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!rt_dma_check_pg_owner(st, pg, "SHM_DMA_RS_ASYNC", errcode, errbuf, errsz)) return false;
    RtSlot *s_in = rt_lookup_handle(st, in_h);
    RtSlot *s_out = rt_lookup_handle(st, out_h);
    if (!s_in || !s_out || !s_in->is_cuda || !s_out->is_cuda) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: stale or non-CUDA handle");
        return false;
    }
    if (!rt_fsdp_check_dtype(s_in, s_out, errcode, errbuf, errsz)) return false;
    int W = pg->world_size;
    if (W <= 0 || (s_in->numel % (int64_t)W) != 0 || s_out->numel != (s_in->numel / (int64_t)W)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: in.numel must be divisible by W, out.numel == in.numel/W");
        return false;
    }
    if (s_in == s_out) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: input and output must not alias");
        return false;
    }
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: requires active NCCL process group");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) {
        return false;
    }
    if (W == 1 || s_out->nbytes == 0 || (s_out->nbytes & 15u) != 0) {
        return rt_fsdp_rs_async(st, pg_id, in_h, out_h, wait_eid, done_eid, errcode, errbuf, errsz);
    }
    RtDmaChan *c = NULL;
    if (!rt_dma_ensure_chan(st, pg, &c, errcode, errbuf, errsz)) return false;
    if (!c) {
        return rt_fsdp_rs_async(st, pg_id, in_h, out_h, wait_eid, done_eid, errcode, errbuf, errsz);
    }
    if (atomic_load_explicit(&c->rs_fault, memory_order_acquire) || !c->rs_thr_started) {
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: channel faulted on prior collective");
        return false;
    }
    if (!rt_streams_wait_event_on(st, ss, c->s_rs_up, wait_eid, errcode, errbuf, errsz)) return false;

    CudaApi *cu = &st->cu;
    bool bf16 = (s_in->dtype == DT_BF16);
    size_t sh_b = s_out->nbytes;
    uint64_t nch = (sh_b + RT_DMA_RS_CHUNK - 1u) / RT_DMA_RS_CHUNK;
    /* Push job to background AVX-512 reducer BEFORE enqueueing GPU stream ops so rs_thr
     * pre-releases rs_go_up and stays deadlock-free even under compute-sanitizer initcheck
     * (which synchronizes cuMemcpyAsync calls synchronously on the calling thread). */
    pthread_mutex_lock(&c->rs_mu);
    while (!atomic_load_explicit(&c->rs_fault, memory_order_acquire) &&
           !atomic_load_explicit(&c->rs_stop, memory_order_acquire) &&
           c->rs_tail - c->rs_head >= RT_DMA_RS_MAX_JOBS) {
        pthread_cond_wait(&c->rs_space_cv, &c->rs_mu);
    }
    if (atomic_load_explicit(&c->rs_fault, memory_order_acquire) ||
        atomic_load_explicit(&c->rs_stop, memory_order_acquire)) {
        pthread_mutex_unlock(&c->rs_mu);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: channel faulted while waiting for worker queue");
        return false;
    }
    uint64_t g0 = c->rs_gseq + 1u;
    c->rs_gseq += nch;
    RtDmaRsJob *j = &c->rs_q[c->rs_tail % RT_DMA_RS_MAX_JOBS];
    j->g0 = g0;
    j->n_chunks = nch;
    j->sh_bytes = sh_b;
    j->chunk_bytes = RT_DMA_RS_CHUNK;
    j->ar_mode = 0;
    j->bf16 = bf16;
    j->timeout_ms = pg->timeout_ms > 0 ? (uint64_t)pg->timeout_ms : 60000u;
    c->rs_tail++;
    c->rs_inflight++;
    pthread_cond_signal(&c->rs_cv);
    pthread_mutex_unlock(&c->rs_mu);

    CUdeviceptr dev_go_up = c->dev + offsetof(RtDmaCtl, rs_go_up) + (size_t)c->rank * 8u;
    CUdeviceptr dev_up = c->dev + offsetof(RtDmaCtl, rs_up) + (size_t)c->rank * 8u;
    CUdeviceptr dev_go_dn = c->dev + offsetof(RtDmaCtl, rs_go_dn) + (size_t)c->rank * 8u;
    CUdeviceptr dev_dn = c->dev + offsetof(RtDmaCtl, rs_dn) + (size_t)c->rank * 8u;

    for (uint64_t k = 0; k < nch; ++k) {
        uint64_t g = g0 + k;
        uint64_t slot = (g - 1u) % RT_DMA_RS_DEPTH;
        size_t off = (size_t)k * RT_DMA_RS_CHUNK;
        size_t len = (sh_b - off < RT_DMA_RS_CHUNK) ? (sh_b - off) : RT_DMA_RS_CHUNK;

        if (g_hrg.wait64(c->s_rs_up, dev_go_up, g, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->rs_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: wait64(rs_go_up) failed");
            return false;
        }
        for (int q = 0; q < W; ++q) {
            if (cu->cuMemcpyDtoHAsync_v2(c->map + rt_dma_rs_in_off(c, q, c->rank, slot),
                                         s_in->dev_ptr + (size_t)q * sh_b + off, len, c->s_rs_up) != CUDA_SUCCESS) {
                atomic_store_explicit(&c->rs_fault, true, memory_order_release);
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: D2H failed");
                return false;
            }
        }
        if (g_hrg.write64(c->s_rs_up, dev_up, g, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->rs_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: write64(rs_up) failed");
            return false;
        }

        /* Single direct H2D of the 1/W reduced shard in native dtype (zero GPU finalize kernel!). */
        if (g_hrg.wait64(c->s_rs_dn, dev_go_dn, g, 0u) != CUDA_SUCCESS ||
            cu->cuMemcpyHtoDAsync_v2(s_out->dev_ptr + off, c->map + rt_dma_rs_out_off(c, c->rank, slot),
                                     len, c->s_rs_dn) != CUDA_SUCCESS ||
            g_hrg.write64(c->s_rs_dn, dev_dn, g, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->rs_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC: H2D download failed");
            return false;
        }
    }
    return rt_streams_record_event_on(st, ss, c->s_rs_dn, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * 2b. SHM_DMA_AR_ASYNC: Non-Blocking Full-Duplex Host-SHM DMA AllReduce (sum/mean)
 *     Moves exact minimum 1.0x S D2H + 1.0x S H2D in full duplex with zero SM contention,
 *     deterministic rank-order 0..W-1 FP32 AVX-512 reduction, and clean NCCL fallback.
 * ------------------------------------------------------------------------- */

static size_t rt_dma_ar_chunk(size_t bytes) {
    if (bytes <= (512u << 10)) return 128u << 10;
    if (bytes <= (4u << 20)) return 256u << 10;
    if (bytes <= (16u << 20)) return 512u << 10;
    return RT_DMA_RS_CHUNK;
}

static bool rt_dma_ar_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h,
                            const char *op_str, bool has_slice, int64_t elem_off, int64_t slice_numel,
                            int wait_eid, int done_eid,
                            char *errcode, char *errbuf, size_t errsz) {
    if (st && st->is_cuda && st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC cannot run during CUDA Graph capture");
        return false;
    }
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return false;
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!rt_dma_check_pg_owner(st, pg, "SHM_DMA_AR_ASYNC", errcode, errbuf, errsz)) return false;
    RtSlot *s_in = rt_lookup_handle(st, in_h);
    RtSlot *s_out = rt_lookup_handle(st, out_h);
    if (!s_in || !s_out || !s_in->is_cuda || !s_out->is_cuda) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: stale or non-CUDA handle");
        return false;
    }
    if (!rt_fsdp_check_dtype(s_in, s_out, errcode, errbuf, errsz)) return false;
    int ar_mode = 0;
    if (strcmp(op_str, "sum") == 0) ar_mode = 1;
    else if (strcmp(op_str, "mean") == 0) ar_mode = 2;
    else {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: op must be sum or mean");
        return false;
    }
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: requires active NCCL process group");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) {
        return false;
    }
    if (!has_slice) {
        if (s_in->numel != s_out->numel) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: in/out numel mismatch");
            return false;
        }
        elem_off = 0;
        slice_numel = s_in->numel;
    }
    if (elem_off < 0 || slice_numel < 0 || elem_off > s_in->numel || slice_numel > s_in->numel - elem_off ||
        elem_off > s_out->numel || slice_numel > s_out->numel - elem_off) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: slice range out of bounds");
        return false;
    }
    size_t esz = (s_in->dtype == DT_BF16) ? 2u : 4u;
    size_t byte_off = (size_t)elem_off * esz;
    size_t bytes = (size_t)slice_numel * esz;
    int W = pg->world_size;

    /* Helper fallback to NCCL async on comm lane (for NVLink, W==1, small/unaligned tensors, or single HW queue). */
    RtDmaChan *c = NULL;
    bool use_dma = (W >= 2 && bytes >= (256u << 10) && (bytes & 15u) == 0);
    if (use_dma) {
        if (!rt_dma_ensure_chan(st, pg, &c, errcode, errbuf, errsz)) return false;
        if (!c) use_dma = false;
    }
    if (!use_dma) {
        if (elem_off == 0 && slice_numel == s_in->numel && s_in->numel == s_out->numel) {
            return rt_streams_nccl_async_op(st, 1, pg_id, in_h, out_h, op_str, 0,
                                            wait_eid, done_eid, errcode, errbuf, errsz);
        }
        if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return false;
        CUstream lane_s = ss->lanes[pg_id].stream;
        if (!rt_streams_wait_event_on(st, ss, lane_s, wait_eid, errcode, errbuf, errsz)) return false;
        ncclDataType_t ndt = (s_in->dtype == DT_BF16) ? ncclBfloat16 : ncclFloat32;
        ncclRedOp_t nop = (ar_mode == 2) ? ncclAvg : ncclSum;
        if (slice_numel > 0) {
            const void *sb = (const void *)(uintptr_t)(s_in->dev_ptr + byte_off);
            void *rb = (void *)(uintptr_t)(s_out->dev_ptr + byte_off);
            if (!rt_dist_nccl_launch_on_stream(pg, 1, sb, rb, (size_t)slice_numel, ndt, nop, 0,
                                               lane_s, errcode, errbuf, errsz)) {
                return false;
            }
        }
        ss->comm_seq++;
        ss->lanes[pg_id].seq++;
        return rt_streams_record_event_on(st, ss, lane_s, done_eid, errcode, errbuf, errsz);
    }

    if (atomic_load_explicit(&c->rs_fault, memory_order_acquire) || !c->rs_thr_started) {
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: channel faulted on prior collective");
        return false;
    }
    if (!rt_streams_wait_event_on(st, ss, c->s_rs_up, wait_eid, errcode, errbuf, errsz)) return false;

    CudaApi *cu = &st->cu;
    bool bf16 = (s_in->dtype == DT_BF16);
    size_t chsz = rt_dma_ar_chunk(bytes);
    uint64_t nch = (bytes + chsz - 1u) / chsz;
    pthread_mutex_lock(&c->rs_mu);
    while (!atomic_load_explicit(&c->rs_fault, memory_order_acquire) &&
           !atomic_load_explicit(&c->rs_stop, memory_order_acquire) &&
           c->rs_tail - c->rs_head >= RT_DMA_RS_MAX_JOBS) {
        pthread_cond_wait(&c->rs_space_cv, &c->rs_mu);
    }
    if (atomic_load_explicit(&c->rs_fault, memory_order_acquire) ||
        atomic_load_explicit(&c->rs_stop, memory_order_acquire)) {
        pthread_mutex_unlock(&c->rs_mu);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: channel faulted while waiting for worker queue");
        return false;
    }
    uint64_t g0 = c->rs_gseq + 1u;
    c->rs_gseq += nch;
    RtDmaRsJob *j = &c->rs_q[c->rs_tail % RT_DMA_RS_MAX_JOBS];
    j->g0 = g0;
    j->n_chunks = nch;
    j->sh_bytes = bytes;
    j->chunk_bytes = chsz;
    j->ar_mode = ar_mode;
    j->bf16 = bf16;
    j->timeout_ms = pg->timeout_ms > 0 ? (uint64_t)pg->timeout_ms : 60000u;
    c->rs_tail++;
    c->rs_inflight++;
    pthread_cond_signal(&c->rs_cv);
    pthread_mutex_unlock(&c->rs_mu);

    CUdeviceptr dev_go_up = c->dev + offsetof(RtDmaCtl, rs_go_up) + (size_t)c->rank * 8u;
    CUdeviceptr dev_up = c->dev + offsetof(RtDmaCtl, rs_up) + (size_t)c->rank * 8u;
    CUdeviceptr dev_go_dn = c->dev + offsetof(RtDmaCtl, rs_go_dn) + (size_t)c->rank * 8u;
    CUdeviceptr dev_dn = c->dev + offsetof(RtDmaCtl, rs_dn) + (size_t)c->rank * 8u;

    for (uint64_t k = 0; k < nch; ++k) {
        uint64_t g = g0 + k;
        uint64_t slot = (g - 1u) % RT_DMA_RS_DEPTH;
        size_t off = (size_t)k * chsz;
        size_t len = (bytes - off < chsz) ? (bytes - off) : chsz;

        if (g_hrg.wait64(c->s_rs_up, dev_go_up, g, 0u) != CUDA_SUCCESS ||
            cu->cuMemcpyDtoHAsync_v2(c->map + rt_dma_rs_in_off(c, c->rank, c->rank, slot),
                                     s_in->dev_ptr + byte_off + off, len, c->s_rs_up) != CUDA_SUCCESS ||
            g_hrg.write64(c->s_rs_up, dev_up, g, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->rs_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: D2H upload failed");
            return false;
        }
        if (g_hrg.wait64(c->s_rs_dn, dev_go_dn, g, 0u) != CUDA_SUCCESS ||
            cu->cuMemcpyHtoDAsync_v2(s_out->dev_ptr + byte_off + off,
                                     c->map + rt_dma_ar_out_off(c, slot), len, c->s_rs_dn) != CUDA_SUCCESS ||
            g_hrg.write64(c->s_rs_dn, dev_dn, g, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->rs_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC: H2D download failed");
            return false;
        }
    }
    return rt_streams_record_event_on(st, ss, c->s_rs_dn, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * 3. Direct Host-SHM Context-Parallel KV Broadcast & dK/dV Reduction
 * ------------------------------------------------------------------------- */

static bool rt_dma_cp_prepare(RtState *st, int pg_id, size_t kv_bytes, size_t dkv_bytes,
                              int *ready_out, char *errcode, char *errbuf, size_t errsz) {
    *ready_out = 0;
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg || !pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_PREPARE requires active NCCL process group");
        return false;
    }
    if (!rt_dma_check_pg_owner(st, pg, "SHM_CP_PREPARE", errcode, errbuf, errsz)) return false;
    if (pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W) return true;
    RtDmaChan *c = NULL;
    if (!rt_dma_ensure_chan(st, pg, &c, errcode, errbuf, errsz)) return false;
    if (!c) return true;

    if (kv_bytes > SIZE_MAX - 4095u || dkv_bytes > SIZE_MAX - 4095u) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_PREPARE: byte size overflow");
        return false;
    }
    size_t kv_st = (kv_bytes + 4095u) & ~(size_t)4095u;
    size_t dkv_st = (dkv_bytes + 4095u) & ~(size_t)4095u;
    if (kv_st < 4096u) kv_st = 4096u;
    if (dkv_st < 4096u) dkv_st = 4096u;
    size_t W = (size_t)c->W;
    size_t kv_tot = 0, dkv_tot = 0, total = 0;
    if (__builtin_mul_overflow(W * 2u, kv_st, &kv_tot) ||
        __builtin_mul_overflow(W * 3u, dkv_st, &dkv_tot) ||
        __builtin_add_overflow(kv_tot, dkv_tot, &total) ||
        total > (1ull << 36) || total > (size_t)INT64_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_PREPARE: total SHM size overflow");
        return false;
    }
    if (atomic_load_explicit(&c->cp_fault, memory_order_acquire)) {
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_CP_PREPARE: channel faulted on prior collective");
        return false;
    }
    if (c->cp_state == RT_DMA_READY && c->cp_kv_stride >= kv_st && c->cp_dkv_stride >= dkv_st) {
        *ready_out = 1;
        return true;
    }
    if (!rt_dma_sync_chan(st, c)) {
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_CP_PREPARE: channel sync failed before re-prepare");
        return false;
    }
    rt_dma_cp_free(st, c, false);

    c->cp_kv_stride = kv_st;
    c->cp_dkv_stride = dkv_st;
    c->cp_bytes = total;

    RtDmaRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.magic = RT_DMA_CP_MAGIC;
    rec.rank = c->rank;
    rec.phase = 1;
    rec.aux0 = kv_st;
    rec.aux1 = dkv_st;
    if (c->rank == 0) {
        static _Atomic uint32_t cctr = 0;
        uint32_t cid = atomic_fetch_add_explicit(&cctr, 1u, memory_order_relaxed) + 1u;
        snprintf(c->cp_shm_name, sizeof(c->cp_shm_name), "/alien-cp-%d-%d-%" PRIu64 "-%u",
                 (int)getpid(), pg_id, c->gen, cid);
        rec.ok = rt_dma_shm_create_sized(c->cp_shm_name, total, 0u, &c->cp_linked) ? 1u : 0u;
        snprintf(rec.shm_name, sizeof(rec.shm_name), "%s", c->cp_shm_name);
    } else {
        rec.ok = 1;
    }
    if (!rt_dma_allgather_rec(st, pg, c, &rec, errcode, errbuf, errsz)) {
        rt_dma_cp_free(st, c, false);
        c->cp_state = RT_DMA_FAILED;
        return false;
    }
    const RtDmaRec *all = (const RtDmaRec *)((const uint8_t *)c->stage + RT_DMA_REC_BYTES * (W + 1));
    bool ok1 = rt_dma_all_ok(c, c->W, RT_DMA_CP_MAGIC, 1);
    for (int j = 0; ok1 && j < c->W; ++j) {
        if (all[j].aux0 != kv_st || all[j].aux1 != dkv_st) ok1 = false;
    }
    bool falloc_ok = false;
    if (ok1) {
        char name[64];
        snprintf(name, sizeof(name), "%.*s", (int)(sizeof(all[0].shm_name) - 1), all[0].shm_name);
        int fd = rt_dma_shm_open_verified(name, "/alien-cp-", total);
        if (fd >= 0) {
            {
                size_t kv_off = rt_dma_cp_kv_off(c, c->rank, 0);
                size_t dkv_in_off = rt_dma_cp_dkv_in_off(c, c->rank, 0);
                size_t dkv_acc_off = rt_dma_cp_dkv_acc_off(c, c->rank);
                rt_hr_numa_place(NULL, 0, c->node);
                rt_hr_numa_mempolicy(c->node);
                bool aok = rt_posix_fallocate(fd, (off_t)kv_off, (off_t)(2u * kv_st)) == 0 &&
                           rt_posix_fallocate(fd, (off_t)dkv_in_off, (off_t)(2u * dkv_st)) == 0 &&
                           rt_posix_fallocate(fd, (off_t)dkv_acc_off, (off_t)dkv_st) == 0;
                rt_hr_numa_mempolicy(-1);
                if (aok) {
                    void *m = mmap(NULL, total, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                    if (m != MAP_FAILED) {
                        c->cp_map = (uint8_t *)m;
                        memset(c->cp_map + kv_off, 0, 2u * kv_st);
                        memset(c->cp_map + dkv_in_off, 0, 2u * dkv_st);
                        memset(c->cp_map + dkv_acc_off, 0, dkv_st);
                        falloc_ok = true;
                    }
                }
            }
            close(fd);
        }
    }
    rec.phase = 2;
    rec.ok = ok1 && falloc_ok && c->cp_map != NULL;
    if (!rt_dma_allgather_rec(st, pg, c, &rec, errcode, errbuf, errsz)) {
        rt_dma_cp_free(st, c, false);
        c->cp_state = RT_DMA_FAILED;
        return false;
    }
    bool ok2 = rt_dma_all_ok(c, c->W, RT_DMA_CP_MAGIC, 2);
    bool lok = ok2 && g_osg.cuMemHostRegister(c->cp_map, total, 0x1u) == CUDA_SUCCESS;
    c->cp_reg = lok;
    lok = lok && rt_dma_ensure_cp_thread(c);
    rec.phase = 3;
    rec.ok = lok;
    if (!rt_dma_allgather_rec(st, pg, c, &rec, errcode, errbuf, errsz)) {
        rt_dma_cp_free(st, c, false);
        c->cp_state = RT_DMA_FAILED;
        return false;
    }
    if (c->cp_linked) {
        shm_unlink(c->cp_shm_name);
        c->cp_linked = false;
    }
    if (!rt_dma_all_ok(c, c->W, RT_DMA_CP_MAGIC, 3)) {
        rt_dma_cp_free(st, c, false);
        c->cp_state = RT_DMA_FAILED;
        return true;
    }
    c->cp_state = RT_DMA_READY;
    *ready_out = 1;
    return true;
}

/* Validates session, live process group ownership, generation, readiness, and fault state for SHM_CP_* verbs. */
static RtDmaChan *rt_dma_get_cp_chan(RtState *st, int pg_id, const char *verb, RtDistGroup **pg_out,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fsdp_check_session(st, errcode, errbuf, errsz)) return NULL;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return NULL;
    if (!rt_dma_check_pg_owner(st, pg, verb, errcode, errbuf, errsz)) return NULL;
    RtDmaChan *c = &g_dma[pg_id];
    if (c->state != RT_DMA_READY || c->cp_state != RT_DMA_READY ||
        c->gen != g_dist_close_gen[pg_id] || c->st != st) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: channel not prepared", verb);
        return NULL;
    }
    if (atomic_load_explicit(&c->cp_fault, memory_order_acquire)) {
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "%s: channel faulted on prior collective", verb);
        return NULL;
    }
    if (pg_out) *pg_out = pg;
    return c;
}

static bool rt_dma_cp_kv_put(RtState *st, int pg_id, int slot, int wait_eid, int done_eid,
                             int n, const uint64_t *hs, char *errcode, char *errbuf, size_t errsz) {
    if (slot < 0 || slot > 1 || n < 1 || n > 4) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_KV_PUT: bad slot or tensor count");
        return false;
    }
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDmaChan *c = rt_dma_get_cp_chan(st, pg_id, "SHM_CP_KV_PUT", NULL, errcode, errbuf, errsz);
    if (!c) return false;
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;

    RtSlot *slots[4] = {0};
    size_t chk_off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = rt_lookup_handle(st, hs[i]);
        if (!s || !s->is_cuda || s->nbytes > c->cp_kv_stride - chk_off) {
            strcpy(errcode, s ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "SHM_CP_KV_PUT: bad tensor slot %d", i);
            return false;
        }
        slots[i] = s;
        chk_off += s->nbytes;
    }
    if (!rt_streams_wait_event_on(st, ss, c->s_cp_up, wait_eid, errcode, errbuf, errsz)) return false;

    uint64_t next_gen = c->cp_kv_gen[slot] + 1u;
    CUdeviceptr kv_dn_base = c->dev + offsetof(RtDmaCtl, cp_kv_dn) + (size_t)slot * 8u * 8u;
    CUdeviceptr kv_up_mine = c->dev + offsetof(RtDmaCtl, cp_kv_up) + ((size_t)slot * 8u + (size_t)c->rank) * 8u;
    if (next_gen > 1u) {
        for (int q = 0; q < c->W; ++q) {
            if (q != c->rank && g_hrg.wait64(c->s_cp_up, kv_dn_base + (size_t)q * 8u, next_gen - 1u, 0u) != CUDA_SUCCESS) {
                atomic_store_explicit(&c->cp_fault, true, memory_order_release);
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "SHM_CP_KV_PUT: wait64(cp_kv_dn) failed");
                return false;
            }
        }
    }
    uint8_t *dst = c->cp_map + rt_dma_cp_kv_off(c, c->rank, slot);
    size_t off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = slots[i];
        if (st->cu.cuMemcpyDtoHAsync_v2(dst + off, s->dev_ptr, s->nbytes, c->s_cp_up) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->cp_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_CP_KV_PUT: D2H failed");
            return false;
        }
        off += s->nbytes;
    }
    if (g_hrg.write64(c->s_cp_up, kv_up_mine, next_gen, 0u) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->cp_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_CP_KV_PUT: write64 failed");
        return false;
    }
    c->cp_kv_gen[slot] = next_gen;
    return rt_streams_record_event_on(st, ss, c->s_cp_up, done_eid, errcode, errbuf, errsz);
}

static bool rt_dma_cp_kv_get(RtState *st, int pg_id, int src, int slot, int wait_eid, int done_eid,
                             int n, const uint64_t *hs, char *errcode, char *errbuf, size_t errsz) {
    if (slot < 0 || slot > 1 || n < 1 || n > 4) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_KV_GET: bad slot or tensor count");
        return false;
    }
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDmaChan *c = rt_dma_get_cp_chan(st, pg_id, "SHM_CP_KV_GET", NULL, errcode, errbuf, errsz);
    if (!c) return false;
    if (src < 0 || src >= c->W || c->cp_kv_gen[slot] == 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_KV_GET: bad src rank or missing KV put");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;

    RtSlot *slots[4] = {0};
    size_t chk_off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = rt_lookup_handle(st, hs[i]);
        if (!s || !s->is_cuda || s->nbytes > c->cp_kv_stride - chk_off) {
            strcpy(errcode, s ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "SHM_CP_KV_GET: bad tensor slot %d", i);
            return false;
        }
        slots[i] = s;
        chk_off += s->nbytes;
    }
    if (!rt_streams_wait_event_on(st, ss, c->s_cp_dn, wait_eid, errcode, errbuf, errsz)) return false;

    CUdeviceptr kv_up_src = c->dev + offsetof(RtDmaCtl, cp_kv_up) + ((size_t)slot * 8u + (size_t)src) * 8u;
    if (g_hrg.wait64(c->s_cp_dn, kv_up_src, c->cp_kv_gen[slot], 0u) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->cp_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_CP_KV_GET: wait64(cp_kv_up) failed");
        return false;
    }
    const uint8_t *base = c->cp_map + rt_dma_cp_kv_off(c, src, slot);
    size_t off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = slots[i];
        if (st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, base + off, s->nbytes, c->s_cp_dn) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->cp_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_CP_KV_GET: H2D failed");
            return false;
        }
        off += s->nbytes;
    }
    return rt_streams_record_event_on(st, ss, c->s_cp_dn, done_eid, errcode, errbuf, errsz);
}

static bool rt_dma_cp_kv_done(RtState *st, int pg_id, int slot, char *errcode, char *errbuf, size_t errsz) {
    RtDmaChan *c = rt_dma_get_cp_chan(st, pg_id, "SHM_CP_KV_DONE", NULL, errcode, errbuf, errsz);
    if (!c) return false;
    if (slot < 0 || slot > 1 || c->cp_kv_gen[slot] == 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_KV_DONE: invalid slot or missing KV put");
        return false;
    }
    CUdeviceptr kv_dn_mine = c->dev + offsetof(RtDmaCtl, cp_kv_dn) + ((size_t)slot * 8u + (size_t)c->rank) * 8u;
    if (g_hrg.write64(c->s_cp_dn, kv_dn_mine, c->cp_kv_gen[slot], 0u) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->cp_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_CP_KV_DONE: write64 failed");
        return false;
    }
    return true;
}

static bool rt_dma_cp_dkv_start(RtState *st, int pg_id, int n_steps, size_t unit_elems,
                                char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = NULL;
    RtDmaChan *c = rt_dma_get_cp_chan(st, pg_id, "SHM_CP_DKV_START", &pg, errcode, errbuf, errsz);
    if (!c) return false;
    size_t need_bytes = 0;
    if (!c->cp_thr_started || n_steps < 1 || n_steps >= c->W || unit_elems == 0 ||
        __builtin_mul_overflow(unit_elems, 4u * sizeof(float), &need_bytes) ||
        need_bytes > c->cp_dkv_stride) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_DKV_START: invalid channel or shape");
        return false;
    }
    pthread_mutex_lock(&c->cp_mu);
    while (!atomic_load_explicit(&c->cp_fault, memory_order_acquire) &&
           !atomic_load_explicit(&c->cp_stop, memory_order_acquire) &&
           c->cp_tail - c->cp_head >= RT_DMA_CP_MAX_JOBS) {
        pthread_cond_wait(&c->cp_space_cv, &c->cp_mu);
    }
    if (atomic_load_explicit(&c->cp_fault, memory_order_acquire) ||
        atomic_load_explicit(&c->cp_stop, memory_order_acquire)) {
        pthread_mutex_unlock(&c->cp_mu);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM_CP_DKV_START: channel faulted while waiting for worker queue");
        return false;
    }
    uint64_t next_gen = c->cp_dkv_job_gen + 1u;
    uint64_t base_seq = c->cp_dkv_seq;
    c->cp_dkv_job_gen = next_gen;
    RtDmaCpJob *j = &c->cp_q[c->cp_tail % RT_DMA_CP_MAX_JOBS];
    j->gen = next_gen;
    j->n_steps = n_steps;
    j->unit_elems = unit_elems;
    j->base_step_seq = base_seq;
    j->timeout_ms = pg->timeout_ms > 0 ? (uint64_t)pg->timeout_ms : 60000u;
    c->cp_tail++;
    c->cp_inflight++;
    pthread_cond_signal(&c->cp_cv);
    pthread_mutex_unlock(&c->cp_mu);
    return true;
}

static bool rt_dma_cp_dkv_put(RtState *st, int pg_id, int dst, int step, int wait_eid, int done_eid,
                              int n, const uint64_t *hs, char *errcode, char *errbuf, size_t errsz) {
    if (n != 2 && n != 4) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_DKV_PUT: n must be 2 or 4");
        return false;
    }
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDmaChan *c = rt_dma_get_cp_chan(st, pg_id, "SHM_CP_DKV_PUT", NULL, errcode, errbuf, errsz);
    if (!c) return false;
    if (dst < 0 || dst >= c->W || dst == c->rank || step < 1 || step >= c->W ||
        (c->rank < dst && n != 4)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_DKV_PUT: invalid dst/step/count");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;

    RtSlot *slots[4] = {0};
    size_t chk_off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = rt_lookup_handle(st, hs[i]);
        if (!s || !s->is_cuda || s->dtype != DT_F32 || s->nbytes > c->cp_dkv_stride - chk_off) {
            strcpy(errcode, s ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "SHM_CP_DKV_PUT: bad f32 slot %d", i);
            return false;
        }
        slots[i] = s;
        chk_off += s->nbytes;
    }
    if (!rt_streams_wait_event_on(st, ss, c->s_cp_up, wait_eid, errcode, errbuf, errsz)) return false;

    uint64_t seq = c->cp_dkv_seq + 1u;
    int slot = (int)(seq & 1u);
    CUdeviceptr dn_dst = c->dev + offsetof(RtDmaCtl, cp_dkv_dn) + ((size_t)slot * 8u + (size_t)dst) * 8u;
    CUdeviceptr up_dst = c->dev + offsetof(RtDmaCtl, cp_dkv_up) + ((size_t)slot * 8u + (size_t)dst) * 8u;
    if (seq > 2u) {
        if (g_hrg.wait64(c->s_cp_up, dn_dst, seq - 2u, 0u) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->cp_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_CP_DKV_PUT: wait64(cp_dkv_dn) failed");
            return false;
        }
    }
    uint8_t *base = c->cp_map + rt_dma_cp_dkv_in_off(c, dst, slot);
    size_t off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = slots[i];
        if (st->cu.cuMemcpyDtoHAsync_v2(base + off, s->dev_ptr, s->nbytes, c->s_cp_up) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->cp_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_CP_DKV_PUT: D2H failed");
            return false;
        }
        off += s->nbytes;
    }
    if (g_hrg.write64(c->s_cp_up, up_dst, seq, 0u) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->cp_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_CP_DKV_PUT: write64 failed");
        return false;
    }
    c->cp_dkv_seq = seq;
    return rt_streams_record_event_on(st, ss, c->s_cp_up, done_eid, errcode, errbuf, errsz);
}

static bool rt_dma_cp_dkv_get(RtState *st, int pg_id, int wait_eid, int done_eid, int n, const uint64_t *hs,
                              char *errcode, char *errbuf, size_t errsz) {
    if (n != 2 && n != 4) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_DKV_GET: n must be 2 or 4");
        return false;
    }
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDmaChan *c = rt_dma_get_cp_chan(st, pg_id, "SHM_CP_DKV_GET", NULL, errcode, errbuf, errsz);
    if (!c) return false;
    if (c->cp_dkv_job_gen == 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "SHM_CP_DKV_GET: missing DKV start");
        return false;
    }
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;

    RtSlot *slots[4] = {0};
    size_t chk_off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = rt_lookup_handle(st, hs[i]);
        if (!s || !s->is_cuda || s->dtype != DT_F32 || s->nbytes > c->cp_dkv_stride - chk_off) {
            strcpy(errcode, s ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "SHM_CP_DKV_GET: bad f32 slot %d", i);
            return false;
        }
        slots[i] = s;
        chk_off += s->nbytes;
    }
    if (!rt_streams_wait_event_on(st, ss, c->s_cp_dn, wait_eid, errcode, errbuf, errsz)) return false;

    CUdeviceptr rdy_mine = c->dev + offsetof(RtDmaCtl, cp_dkv_rdy) + (size_t)c->rank * 8u;
    if (g_hrg.wait64(c->s_cp_dn, rdy_mine, c->cp_dkv_job_gen, 0u) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->cp_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_CP_DKV_GET: wait64(cp_dkv_rdy) failed");
        return false;
    }
    const uint8_t *base = c->cp_map + rt_dma_cp_dkv_acc_off(c, c->rank);
    size_t off = 0;
    for (int i = 0; i < n; ++i) {
        RtSlot *s = slots[i];
        if (st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, base + off, s->nbytes, c->s_cp_dn) != CUDA_SUCCESS) {
            atomic_store_explicit(&c->cp_fault, true, memory_order_release);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM_CP_DKV_GET: H2D failed");
            return false;
        }
        off += s->nbytes;
    }
    CUdeviceptr get_dn_mine = c->dev + offsetof(RtDmaCtl, cp_dkv_get_dn) + (size_t)c->rank * 8u;
    if (g_hrg.write64(c->s_cp_dn, get_dn_mine, c->cp_dkv_job_gen, 0u) != CUDA_SUCCESS) {
        atomic_store_explicit(&c->cp_fault, true, memory_order_release);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM_CP_DKV_GET: write64(cp_dkv_get_dn) failed");
        return false;
    }
    return rt_streams_record_event_on(st, ss, c->s_cp_dn, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * RPC Dispatcher: Returns 1 = OK, -1 = ERROR, 0 = unknown verb
 * ------------------------------------------------------------------------- */

static int rt_dma_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                               char *payload, size_t payload_sz,
                               char *errcode, char *errbuf, size_t errsz) {
    payload[0] = '\0';
    if (strcmp(verb, "SHM_DMA_AG_ASYNC") == 0) {
        int pg_id = 0, we = 0, de = 0;
        uint64_t in_h = 0, out_h = 0;
        if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_u64(toks[4], &in_h) ||
            !rt_parse_u64(toks[5], &out_h) || !rt_parse_int(toks[6], &we) || !rt_parse_int(toks[7], &de)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_DMA_AG_ASYNC expects pg in_h out_h wait_eid done_eid");
            return -1;
        }
        return rt_dma_ag_async(st, pg_id, in_h, out_h, we, de, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_DMA_RS_ASYNC") == 0) {
        int pg_id = 0, we = 0, de = 0;
        uint64_t in_h = 0, out_h = 0;
        if (ntoks != 8 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_u64(toks[4], &in_h) ||
            !rt_parse_u64(toks[5], &out_h) || !rt_parse_int(toks[6], &we) || !rt_parse_int(toks[7], &de)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_DMA_RS_ASYNC expects pg in_h out_h wait_eid done_eid");
            return -1;
        }
        return rt_dma_rs_async(st, pg_id, in_h, out_h, we, de, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_DMA_AR_ASYNC") == 0) {
        int pg_id = 0, we = 0, de = 0;
        uint64_t in_h = 0, out_h = 0;
        bool has_slice = false;
        int64_t elem_off = 0, slice_numel = 0;
        if (ntoks == 9) {
            if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &out_h) ||
                !rt_parse_int(toks[7], &we) || !rt_parse_int(toks[8], &de)) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC expects pg in_h out_h op wait_eid done_eid [elem_off numel]");
                return -1;
            }
        } else if (ntoks == 11) {
            has_slice = true;
            if (!rt_parse_int(toks[3], &pg_id) || !rt_parse_u64(toks[4], &in_h) || !rt_parse_u64(toks[5], &out_h) ||
                !rt_parse_int(toks[7], &we) || !rt_parse_int(toks[8], &de) ||
                !rt_parse_i64(toks[9], &elem_off) || !rt_parse_i64(toks[10], &slice_numel)) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC expects pg in_h out_h op wait_eid done_eid [elem_off numel]");
                return -1;
            }
        } else {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_DMA_AR_ASYNC expects pg in_h out_h op wait_eid done_eid [elem_off numel]");
            return -1;
        }
        return rt_dma_ar_async(st, pg_id, in_h, out_h, toks[6], has_slice, elem_off, slice_numel, we, de,
                               errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_DMA_SYNC") == 0) {
        int pg_id = 0;
        if (st && st->is_cuda && st->cu.is_capturing) {
            strcpy(errcode, "ERR_CAPTURE");
            snprintf(errbuf, errsz, "SHM_DMA_SYNC cannot run during CUDA Graph capture");
            return -1;
        }
        if (ntoks != 4 || !rt_parse_int(toks[3], &pg_id) || pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_DMA_SYNC expects pg_id");
            return -1;
        }
        if ((g_dma[pg_id].st && g_dma[pg_id].st != st) ||
            (g_dist_groups[pg_id].active && g_dist_groups[pg_id].owner && g_dist_groups[pg_id].owner != st)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "SHM_DMA_SYNC: pg_id %d belongs to another session", pg_id);
            return -1;
        }
        if (!rt_dma_sync_chan(st, &g_dma[pg_id])) {
            strcpy(errcode, "ERR_DIST_TIMEOUT");
            snprintf(errbuf, errsz, "SHM_DMA_SYNC detected peer fault or CUDA stream error");
            return -1;
        }
        return 1;
    }
    if (strncmp(verb, "SHM_CP_", 7) == 0 && st && st->is_cuda && st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "%s cannot run during CUDA Graph capture", verb);
        return -1;
    }
    if (strcmp(verb, "SHM_CP_PREPARE") == 0) {
        int pg_id = 0, ready = 0;
        uint64_t kv_b = 0, dkv_b = 0;
        if (ntoks != 6 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_u64(toks[4], &kv_b) ||
            !rt_parse_u64(toks[5], &dkv_b)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_CP_PREPARE expects pg kv_bytes dkv_bytes");
            return -1;
        }
        if (!rt_dma_cp_prepare(st, pg_id, (size_t)kv_b, (size_t)dkv_b, &ready, errcode, errbuf, errsz)) return -1;
        snprintf(payload, payload_sz, "%d", ready);
        return 1;
    }
    if (strcmp(verb, "SHM_CP_KV_PUT") == 0) {
        int pg_id = 0, slot = 0, we = 0, de = 0, n = 0;
        uint64_t hs[4] = {0};
        if (ntoks < 9 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &slot) ||
            !rt_parse_int(toks[5], &we) || !rt_parse_int(toks[6], &de) || !rt_parse_int(toks[7], &n) ||
            n < 1 || n > 4 || ntoks != 8 + n) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_CP_KV_PUT expects pg slot wait_eid done_eid n h0 ...");
            return -1;
        }
        for (int i = 0; i < n; ++i) {
            if (!rt_parse_u64(toks[8 + i], &hs[i])) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "SHM_CP_KV_PUT bad handle");
                return -1;
            }
        }
        return rt_dma_cp_kv_put(st, pg_id, slot, we, de, n, hs, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_CP_KV_GET") == 0) {
        int pg_id = 0, src = 0, slot = 0, we = 0, de = 0, n = 0;
        uint64_t hs[4] = {0};
        if (ntoks < 10 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &src) ||
            !rt_parse_int(toks[5], &slot) || !rt_parse_int(toks[6], &we) || !rt_parse_int(toks[7], &de) ||
            !rt_parse_int(toks[8], &n) || n < 1 || n > 4 || ntoks != 9 + n) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_CP_KV_GET expects pg src slot wait_eid done_eid n h0 ...");
            return -1;
        }
        for (int i = 0; i < n; ++i) {
            if (!rt_parse_u64(toks[9 + i], &hs[i])) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "SHM_CP_KV_GET bad handle");
                return -1;
            }
        }
        return rt_dma_cp_kv_get(st, pg_id, src, slot, we, de, n, hs, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_CP_KV_DONE") == 0) {
        int pg_id = 0, slot = 0;
        if (ntoks != 5 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &slot)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_CP_KV_DONE expects pg slot");
            return -1;
        }
        return rt_dma_cp_kv_done(st, pg_id, slot, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_CP_DKV_START") == 0) {
        int pg_id = 0, ns = 0;
        uint64_t ue = 0;
        if (ntoks != 6 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &ns) ||
            !rt_parse_u64(toks[5], &ue)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_CP_DKV_START expects pg n_steps unit_elems");
            return -1;
        }
        return rt_dma_cp_dkv_start(st, pg_id, ns, (size_t)ue, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_CP_DKV_PUT") == 0) {
        int pg_id = 0, dst = 0, step = 0, we = 0, de = 0, n = 0;
        uint64_t hs[4] = {0};
        if (ntoks < 10 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &dst) ||
            !rt_parse_int(toks[5], &step) || !rt_parse_int(toks[6], &we) || !rt_parse_int(toks[7], &de) ||
            !rt_parse_int(toks[8], &n) || (n != 2 && n != 4) || ntoks != 9 + n) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_CP_DKV_PUT expects pg dst step wait_eid done_eid n h0 ...");
            return -1;
        }
        for (int i = 0; i < n; ++i) {
            if (!rt_parse_u64(toks[9 + i], &hs[i])) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "SHM_CP_DKV_PUT bad handle");
                return -1;
            }
        }
        return rt_dma_cp_dkv_put(st, pg_id, dst, step, we, de, n, hs, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SHM_CP_DKV_GET") == 0) {
        int pg_id = 0, we = 0, de = 0, n = 0;
        uint64_t hs[4] = {0};
        if (ntoks < 8 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &we) ||
            !rt_parse_int(toks[5], &de) || !rt_parse_int(toks[6], &n) ||
            (n != 2 && n != 4) || ntoks != 7 + n) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SHM_CP_DKV_GET expects pg wait_eid done_eid n h0 ...");
            return -1;
        }
        for (int i = 0; i < n; ++i) {
            if (!rt_parse_u64(toks[7 + i], &hs[i])) {
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "SHM_CP_DKV_GET bad handle");
                return -1;
            }
        }
        return rt_dma_cp_dkv_get(st, pg_id, we, de, n, hs, errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

/* -------------------------------------------------------------------------
 * 4. Pure-GPU Full-Duplex Host-SHM DMA Graph Collectives (AG / RS / AR)
 *
 * Zero-CPU-thread, 100% static CUDA Graph capture+replay safe (and eager safe)
 * full-duplex Host-SHM DMA fast path for large (> 512 KB) AllReduce, AllGather,
 * and ReduceScatter on single-node PCIe/PHB multi-GPU hosts (W = 2..8).
 *
 * Auto-detects NVLink (via CU_DEVICE_P2P_ATTRIBUTE_NATIVE_ATOMIC_SUPPORTED == 1
 * across every peer pair, covering V100/A100/H100/B200) and multi-node topologies
 * (via boot_id + verified POSIX SHM open + distinct local device IDs) so NVLink
 * and multi-node deployments automatically keep NCCL with zero overhead.
 * ------------------------------------------------------------------------- */

#define RT_DMA_CAP_DEPTH 4u
#define RT_DMA_CAP_CHUNK (2u << 20)
#define RT_DMA_CAP_CTL_BYTES 40960u
#define RT_DMA_CAP_MAGIC 0x33414D44u /* "DMA3" */
#define RT_DMA_CAP_OFF_UP 0u
#define RT_DMA_CAP_OFF_DN 2048u
#define RT_DMA_CAP_OFF_ABORT 4096u
#define RT_DMA_CAP_OFF_ZC_UP 4160u
#define RT_DMA_CAP_OFF_ZC_RANK_DN 20544u
#define RT_DMA_ZC_MAX_CTAS 32u
#define RT_DMA_ZC_MAX (1u << 20)
#define RT_DMA_ZC_SHIFT 20u

typedef struct {
    struct { volatile uint64_t v; uint8_t pad[56]; } up[RT_DMA_CAP_DEPTH][8];
    struct { volatile uint64_t v; uint8_t pad[56]; } dn[RT_DMA_CAP_DEPTH][8];
    volatile uint32_t abort_flag;
    uint8_t abort_pad[60];
    struct { volatile uint64_t v; uint8_t pad[56]; } zc_up[RT_DMA_ZC_MAX_CTAS][8];
    struct { volatile uint64_t v; uint8_t pad[56]; } zc_rank_dn[8];
    uint8_t pad[RT_DMA_CAP_CTL_BYTES - 21056];
} RtDmaCapCtl;
_Static_assert(sizeof(RtDmaCapCtl) == RT_DMA_CAP_CTL_BYTES, "RtDmaCapCtl size");
_Static_assert(offsetof(RtDmaCapCtl, up) == RT_DMA_CAP_OFF_UP, "RtDmaCapCtl up offset");
_Static_assert(offsetof(RtDmaCapCtl, dn) == RT_DMA_CAP_OFF_DN, "RtDmaCapCtl dn offset");
_Static_assert(offsetof(RtDmaCapCtl, abort_flag) == RT_DMA_CAP_OFF_ABORT, "RtDmaCapCtl abort offset");
_Static_assert(offsetof(RtDmaCapCtl, zc_up) == RT_DMA_CAP_OFF_ZC_UP, "RtDmaCapCtl zc_up offset");
_Static_assert(offsetof(RtDmaCapCtl, zc_rank_dn) == RT_DMA_CAP_OFF_ZC_RANK_DN, "RtDmaCapCtl zc_rank_dn offset");

typedef struct {
    uint32_t magic;
    int32_t rank;
    uint32_t ok;
    uint32_t phase;
    uint32_t eligible_local;
    uint32_t force_local;
    uint32_t zc_ctas;
    uint32_t p2p_direct_mask;
    uint64_t boot_id_lo;
    uint64_t boot_id_hi;
    uint64_t gpu_uuid_lo;
    uint64_t gpu_uuid_hi;
    uint64_t pci_bdf;
    uint64_t chunk_kb;
    uint64_t min_bytes;
    char shm_name[64];
    uint8_t pad[RT_DMA_REC_BYTES - 152];
} RtDmaCapRec;
_Static_assert(sizeof(RtDmaCapRec) == RT_DMA_REC_BYTES, "RtDmaCapRec size");

typedef struct {
    int state;
    bool tried;
    uint64_t gen;
    uint64_t dma_gen; /* monotonic non-zero generation per live setup; 0 when freed */
    int W, rank, node;
    RtState *st;
    char shm_name[64];
    uint8_t *map;
    size_t bytes;
    bool reg, linked;
    CUdeviceptr dev;
    CUstream s_up, s_dn;
    CUevent ev_fork, ev_up, ev_dn, ev_done, ev_cap_order;
    bool has_ev_done, cap_has_prev;
    /* Frozen collectively-negotiated geometry (never re-read getenv() on hot path) */
    size_t cfg_chunk_bytes;
    unsigned int cfg_zc_ctas;
    size_t cfg_min_bytes;
    bool cfg_has_min_bytes;
    CUdeviceptr dev_stage; /* RT_DMA_CAP_CHUNK bytes VRAM staging for peer shards */
    CUdeviceptr dev_seq;   /* (8 + 32) * u64 seqs + 2 * u32 ZC arrival counters */
    CUmodule mod;
    CUfunction fn_wait_slot;
    CUfunction fn_sig_up;
    CUfunction fn_wait_up;
    CUfunction fn_sig_dn;
    CUfunction fn_red_bf16;
    CUfunction fn_red_f32;
    CUfunction fn_copy_v4;
    CUfunction fn_zc_ag;
    CUfunction fn_zc_red_bf16;
    CUfunction fn_zc_red_f32;
    CUfunction fn_zc_ar_rmsnorm_bf16;
} RtDmaCap;

_Static_assert(RT_MAX_DIST_GROUPS <= 16, "RtCudaGraph.dma_gen capacity");

static RtDmaCap g_dma_cap[RT_MAX_DIST_GROUPS];
static _Atomic uint64_t g_dma_cap_gen_seq = 0;

static inline RtDmaCapCtl *rt_dma_cap_ctl(RtDmaCap *c) { return (RtDmaCapCtl *)c->map; }

static inline size_t rt_dma_cap_slot_off(int r, uint32_t slot) {
    return RT_DMA_CAP_CTL_BYTES + ((size_t)r * RT_DMA_CAP_DEPTH + (size_t)slot) * RT_DMA_CAP_CHUNK;
}

static inline size_t rt_dma_cap_zc_base(int W) {
    return RT_DMA_CAP_CTL_BYTES + (size_t)W * RT_DMA_CAP_DEPTH * RT_DMA_CAP_CHUNK;
}

static inline size_t rt_dma_cap_zc_off(int W, int r, uint32_t ps) {
    return rt_dma_cap_zc_base(W) + ((size_t)r * 2u + (size_t)ps) * RT_DMA_ZC_MAX;
}

static inline size_t rt_dma_cap_total_bytes(int W) {
    return rt_dma_cap_zc_base(W) + (size_t)W * 2u * RT_DMA_ZC_MAX;
}

static const char RT_DMA_CAP_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n\n"

    /* 1-thread kernel: waits for all peers q != rank to reach ctl->dn[slot][q] >= prev
     * before s_up overwrites shm_slot[rank][slot], then advances dev_seq[slot] (never on abort).
     * p_seq is c->dev_seq base: seq at p_seq + slot*8, GPU-local dev_abort at p_seq + 328. */
    ".visible .entry alien_dma_wait_slot_free(\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u32 p_slot,\n"
    "  .param .u32 p_rank,\n"
    "  .param .u32 p_world,\n"
    "  .param .u64 p_tmo\n"
    ") {\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .u32 %r<8>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  ld.param.u64 %rd0, [p_ctl];\n"
    "  ld.param.u64 %rd11, [p_seq];\n"
    "  ld.param.u32 %r0, [p_slot];\n"
    "  ld.param.u32 %r1, [p_rank];\n"
    "  ld.param.u32 %r2, [p_world];\n"
    "  ld.param.u64 %rd2, [p_tmo];\n"
    "  add.u64 %rd12, %rd11, 328;\n"
    "  ld.acquire.gpu.global.u32 %r6, [%rd12];\n"
    "  setp.ne.u32 %p4, %r6, 0;\n"
    "  @%p4 bra L_abort;\n"
    "  cvt.u64.u32 %rd1, %r0;\n"
    "  shl.b64 %rd1, %rd1, 3;\n"
    "  add.u64 %rd1, %rd11, %rd1;\n"
    "  ld.global.u64 %rd3, [%rd1];\n"
    "  add.u64 %rd4, %rd3, 1;\n"
    "  setp.eq.u64 %p0, %rd3, 0;\n"
    "  @%p0 bra L_ok;\n"
    "  add.u64 %rd6, %rd0, 4096;\n"
    "  mov.u64 %rd5, %globaltimer;\n"
    "  shl.b32 %r3, %r0, 3;\n"
    "  mov.u32 %r4, 0;\n"
    "L_peer:\n"
    "  setp.ge.u32 %p1, %r4, %r2;\n"
    "  @%p1 bra L_ok;\n"
    "  setp.eq.u32 %p2, %r4, %r1;\n"
    "  @%p2 bra L_next;\n"
    "  add.u32 %r5, %r3, %r4;\n"
    "  cvt.u64.u32 %rd7, %r5;\n"
    "  shl.b64 %rd7, %rd7, 6;\n"
    "  add.u64 %rd7, %rd7, 2048;\n"
    "  add.u64 %rd7, %rd0, %rd7;\n"
    "L_spin:\n"
    "  ld.acquire.sys.global.u64 %rd8, [%rd7];\n"
    "  setp.ge.u64 %p3, %rd8, %rd3;\n"
    "  @%p3 bra L_next;\n"
    "  ld.acquire.sys.global.u32 %r6, [%rd6];\n"
    "  setp.ne.u32 %p4, %r6, 0;\n"
    "  @%p4 bra L_mark_ab;\n"
    "  setp.eq.u64 %p5, %rd2, 0;\n"
    "  @%p5 bra L_slp;\n"
    "  mov.u64 %rd9, %globaltimer;\n"
    "  sub.u64 %rd10, %rd9, %rd5;\n"
    "  setp.lt.u64 %p5, %rd10, %rd2;\n"
    "  @%p5 bra L_slp;\n"
    "  mov.u32 %r7, 1;\n"
    "  st.release.sys.global.u32 [%rd6], %r7;\n"
    "L_mark_ab:\n"
    "  mov.u32 %r7, 1;\n"
    "  st.release.gpu.global.u32 [%rd12], %r7;\n"
    "  bra L_abort;\n"
    "L_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_spin;\n"
    "L_next:\n"
    "  add.u32 %r4, %r4, 1;\n"
    "  bra L_peer;\n"
    "L_ok:\n"
    "  st.global.u64 [%rd1], %rd4;\n"
    "L_abort:\n"
    "  ret;\n"
    "}\n\n"

    /* 1-thread kernel: publishes ctl->up[slot][rank] = dev_seq[slot] after D2H completes (skipped on abort). */
    ".visible .entry alien_dma_signal_up(\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u32 p_slot,\n"
    "  .param .u32 p_rank\n"
    ") {\n"
    "  .reg .pred %p0;\n"
    "  .reg .u32 %r<4>;\n"
    "  .reg .u64 %rd<7>;\n"
    "  ld.param.u64 %rd1, [p_seq];\n"
    "  add.u64 %rd4, %rd1, 328;\n"
    "  ld.acquire.gpu.global.u32 %r3, [%rd4];\n"
    "  setp.ne.u32 %p0, %r3, 0;\n"
    "  @%p0 bra L_ret;\n"
    "  ld.param.u64 %rd0, [p_ctl];\n"
    "  ld.param.u32 %r0, [p_slot];\n"
    "  ld.param.u32 %r1, [p_rank];\n"
    "  cvt.u64.u32 %rd5, %r0;\n"
    "  shl.b64 %rd5, %rd5, 3;\n"
    "  add.u64 %rd5, %rd1, %rd5;\n"
    "  ld.global.u64 %rd2, [%rd5];\n"
    "  shl.b32 %r2, %r0, 3;\n"
    "  add.u32 %r2, %r2, %r1;\n"
    "  cvt.u64.u32 %rd3, %r2;\n"
    "  shl.b64 %rd3, %rd3, 6;\n"
    "  add.u64 %rd3, %rd0, %rd3;\n"
    "  st.release.sys.global.u64 [%rd3], %rd2;\n"
    "L_ret:\n"
    "  ret;\n"
    "}\n\n"

    /* 1-thread kernel: waits for peers (and self when p_skip_rank >= world, guaranteeing in-place safety)
     * to publish ctl->up[slot][q] >= g, then advances dev_dn_seq[slot] (never on abort).
     * p_seq is c->dev_seq base: dn_seq at p_seq + (4+slot)*8, GPU-local dev_abort at p_seq + 328. */
    ".visible .entry alien_dma_wait_all_up(\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u32 p_slot,\n"
    "  .param .u32 p_world,\n"
    "  .param .u32 p_skip_rank,\n"
    "  .param .u64 p_tmo\n"
    ") {\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .u32 %r<8>;\n"
    "  .reg .u64 %rd<16>;\n"
    "  ld.param.u64 %rd0, [p_ctl];\n"
    "  ld.param.u64 %rd11, [p_seq];\n"
    "  ld.param.u32 %r0, [p_slot];\n"
    "  ld.param.u32 %r1, [p_world];\n"
    "  ld.param.u32 %r7, [p_skip_rank];\n"
    "  ld.param.u64 %rd2, [p_tmo];\n"
    "  add.u64 %rd12, %rd11, 328;\n"
    "  ld.acquire.gpu.global.u32 %r5, [%rd12];\n"
    "  setp.ne.u32 %p3, %r5, 0;\n"
    "  @%p3 bra L_abort;\n"
    "  add.u32 %r4, %r0, 4;\n"
    "  cvt.u64.u32 %rd1, %r4;\n"
    "  shl.b64 %rd1, %rd1, 3;\n"
    "  add.u64 %rd1, %rd11, %rd1;\n"
    "  ld.global.u64 %rd3, [%rd1];\n"
    "  add.u64 %rd3, %rd3, 1;\n"
    "  add.u64 %rd6, %rd0, 4096;\n"
    "  mov.u64 %rd5, %globaltimer;\n"
    "  shl.b32 %r2, %r0, 3;\n"
    "  mov.u32 %r3, 0;\n"
    "L_peer:\n"
    "  setp.ge.u32 %p1, %r3, %r1;\n"
    "  @%p1 bra L_ok;\n"
    "  setp.eq.u32 %p5, %r3, %r7;\n"
    "  @%p5 bra L_next;\n"
    "  add.u32 %r4, %r2, %r3;\n"
    "  cvt.u64.u32 %rd7, %r4;\n"
    "  shl.b64 %rd7, %rd7, 6;\n"
    "  add.u64 %rd7, %rd0, %rd7;\n"
    "L_spin:\n"
    "  ld.acquire.sys.global.u64 %rd8, [%rd7];\n"
    "  setp.ge.u64 %p2, %rd8, %rd3;\n"
    "  @%p2 bra L_next;\n"
    "  ld.acquire.sys.global.u32 %r5, [%rd6];\n"
    "  setp.ne.u32 %p3, %r5, 0;\n"
    "  @%p3 bra L_mark_ab;\n"
    "  setp.eq.u64 %p4, %rd2, 0;\n"
    "  @%p4 bra L_slp;\n"
    "  mov.u64 %rd9, %globaltimer;\n"
    "  sub.u64 %rd10, %rd9, %rd5;\n"
    "  setp.lt.u64 %p4, %rd10, %rd2;\n"
    "  @%p4 bra L_slp;\n"
    "  mov.u32 %r6, 1;\n"
    "  st.release.sys.global.u32 [%rd6], %r6;\n"
    "L_mark_ab:\n"
    "  mov.u32 %r6, 1;\n"
    "  st.release.gpu.global.u32 [%rd12], %r6;\n"
    "  bra L_abort;\n"
    "L_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_spin;\n"
    "L_next:\n"
    "  add.u32 %r3, %r3, 1;\n"
    "  bra L_peer;\n"
    "L_ok:\n"
    "  st.global.u64 [%rd1], %rd3;\n"
    "L_abort:\n"
    "  ret;\n"
    "}\n\n"

    /* 1-thread kernel: publishes ctl->dn[slot][rank] = dev_dn_seq[slot] after H2D completes (skipped on abort). */
    ".visible .entry alien_dma_signal_dn(\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u32 p_slot,\n"
    "  .param .u32 p_rank\n"
    ") {\n"
    "  .reg .pred %p0;\n"
    "  .reg .u32 %r<4>;\n"
    "  .reg .u64 %rd<7>;\n"
    "  ld.param.u64 %rd1, [p_seq];\n"
    "  add.u64 %rd4, %rd1, 328;\n"
    "  ld.acquire.gpu.global.u32 %r3, [%rd4];\n"
    "  setp.ne.u32 %p0, %r3, 0;\n"
    "  @%p0 bra L_ret;\n"
    "  ld.param.u64 %rd0, [p_ctl];\n"
    "  ld.param.u32 %r0, [p_slot];\n"
    "  ld.param.u32 %r1, [p_rank];\n"
    "  add.u32 %r2, %r0, 4;\n"
    "  cvt.u64.u32 %rd5, %r2;\n"
    "  shl.b64 %rd5, %rd5, 3;\n"
    "  add.u64 %rd5, %rd1, %rd5;\n"
    "  ld.global.u64 %rd2, [%rd5];\n"
    "  shl.b32 %r2, %r0, 3;\n"
    "  add.u32 %r2, %r2, %r1;\n"
    "  cvt.u64.u32 %rd3, %r2;\n"
    "  shl.b64 %rd3, %rd3, 6;\n"
    "  add.u64 %rd3, %rd3, 2048;\n"
    "  add.u64 %rd3, %rd0, %rd3;\n"
    "  st.release.sys.global.u64 [%rd3], %rd2;\n"
    "L_ret:\n"
    "  ret;\n"
    "}\n\n"

    /* 128-bit vectorized deterministic rank-ordered (0..W-1) BF16 reduction in FP32 with
     * single IEEE-754 RNE cvt.rn.bf16x2.f32 and fused ctl->dn[slot][rank] release at entry.
     * Supports W = 2..8, op = 0 (sum), 1 (avg, scaled by p_scale), 2 (max).
     * Checks GPU-local L2-cached dev_abort (p_seq + 328) with zero PCIe read overhead. */
    ".visible .entry alien_dma_red_bf16_v8(\n"
    "  .param .u64 p0, .param .u64 p1, .param .u64 p2, .param .u64 p3,\n"
    "  .param .u64 p4, .param .u64 p5, .param .u64 p6, .param .u64 p7,\n"
    "  .param .u64 p_dst,\n"
    "  .param .u64 p_nv8,\n"
    "  .param .u32 p_world,\n"
    "  .param .u32 p_op,\n"
    "  .param .f32 p_scale,\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u32 p_slot,\n"
    "  .param .u32 p_rank\n"
    ") {\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .u32 %r<16>;\n"
    "  .reg .b32 %w<8>;\n"
    "  .reg .f32 %a<8>;\n"
    "  .reg .f32 %b<8>;\n"
    "  .reg .f32 %sc;\n"
    "  .reg .u64 %rd<20>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  ld.param.u64 %rd1, [p_seq];\n"
    "  setp.eq.u64 %p0, %rd1, 0;\n"
    "  @%p0 bra L_init;\n"
    "  add.u64 %rd2, %rd1, 328;\n"
    "  ld.acquire.gpu.global.u32 %r3, [%rd2];\n"
    "  setp.ne.u32 %p0, %r3, 0;\n"
    "  @%p0 bra L_ret;\n"
    "  or.b32 %r2, %r0, %r1;\n"
    "  setp.ne.u32 %p0, %r2, 0;\n"
    "  @%p0 bra L_init;\n"
    "  ld.param.u64 %rd0, [p_ctl];\n"
    "  setp.eq.u64 %p0, %rd0, 0;\n"
    "  @%p0 bra L_init;\n"
    "  ld.param.u32 %r3, [p_slot];\n"
    "  ld.param.u32 %r4, [p_rank];\n"
    "  add.u32 %r5, %r3, 4;\n"
    "  cvt.u64.u32 %rd3, %r5;\n"
    "  shl.b64 %rd3, %rd3, 3;\n"
    "  add.u64 %rd3, %rd1, %rd3;\n"
    "  ld.global.u64 %rd2, [%rd3];\n"
    "  shl.b32 %r5, %r3, 3;\n"
    "  add.u32 %r5, %r5, %r4;\n"
    "  cvt.u64.u32 %rd3, %r5;\n"
    "  shl.b64 %rd3, %rd3, 6;\n"
    "  add.u64 %rd3, %rd3, 2048;\n"
    "  add.u64 %rd3, %rd0, %rd3;\n"
    "  st.release.sys.global.u64 [%rd3], %rd2;\n"
    "L_init:\n"
    "  ld.param.u64 %rd0, [p0];\n"
    "  ld.param.u64 %rd1, [p1];\n"
    "  ld.param.u64 %rd2, [p2];\n"
    "  ld.param.u64 %rd3, [p3];\n"
    "  ld.param.u64 %rd4, [p4];\n"
    "  ld.param.u64 %rd5, [p5];\n"
    "  ld.param.u64 %rd6, [p6];\n"
    "  ld.param.u64 %rd7, [p7];\n"
    "  ld.param.u64 %rd8, [p_dst];\n"
    "  ld.param.u64 %rd9, [p_nv8];\n"
    "  ld.param.u32 %r6, [p_world];\n"
    "  ld.param.u32 %r7, [p_op];\n"
    "  ld.param.f32 %sc, [p_scale];\n"
    "  setp.eq.u32 %p1, %r7, 2;\n"
    "  setp.eq.u32 %p2, %r7, 1;\n"
    "  mov.u32 %r8, %ntid.x;\n"
    "  mov.u32 %r9, %nctaid.x;\n"
    "  mad.lo.u32 %r10, %r1, %r8, %r0;\n"
    "  mul.lo.u32 %r11, %r9, %r8;\n"
    "  cvt.u64.u32 %rd10, %r10;\n"
    "  cvt.u64.u32 %rd11, %r11;\n"
    "L_loop:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9;\n"
    "  @%p0 bra L_ret;\n"
    "  shl.b64 %rd12, %rd10, 4;\n"
    /* Load rank 0 */
    "  add.u64 %rd13, %rd0, %rd12;\n"
    "  ld.global.v4.u32 {%w0, %w1, %w2, %w3}, [%rd13];\n"
    "  shl.b32 %r12, %w0, 16; mov.b32 %a0, %r12; and.b32 %r13, %w0, 0xffff0000; mov.b32 %a1, %r13;\n"
    "  shl.b32 %r12, %w1, 16; mov.b32 %a2, %r12; and.b32 %r13, %w1, 0xffff0000; mov.b32 %a3, %r13;\n"
    "  shl.b32 %r12, %w2, 16; mov.b32 %a4, %r12; and.b32 %r13, %w2, 0xffff0000; mov.b32 %a5, %r13;\n"
    "  shl.b32 %r12, %w3, 16; mov.b32 %a6, %r12; and.b32 %r13, %w3, 0xffff0000; mov.b32 %a7, %r13;\n"
    /* Accumulate rank 1 */
    "  add.u64 %rd13, %rd1, %rd12;\n"
    "  ld.global.v4.u32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r12, %w4, 16; mov.b32 %b0, %r12; and.b32 %r13, %w4, 0xffff0000; mov.b32 %b1, %r13;\n"
    "  shl.b32 %r12, %w5, 16; mov.b32 %b2, %r12; and.b32 %r13, %w5, 0xffff0000; mov.b32 %b3, %r13;\n"
    "  shl.b32 %r12, %w6, 16; mov.b32 %b4, %r12; and.b32 %r13, %w6, 0xffff0000; mov.b32 %b5, %r13;\n"
    "  shl.b32 %r12, %w7, 16; mov.b32 %b6, %r12; and.b32 %r13, %w7, 0xffff0000; mov.b32 %b7, %r13;\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  @%p1 max.f32 %a4, %a4, %b4; @!%p1 add.f32 %a4, %a4, %b4;\n"
    "  @%p1 max.f32 %a5, %a5, %b5; @!%p1 add.f32 %a5, %a5, %b5;\n"
    "  @%p1 max.f32 %a6, %a6, %b6; @!%p1 add.f32 %a6, %a6, %b6;\n"
    "  @%p1 max.f32 %a7, %a7, %b7; @!%p1 add.f32 %a7, %a7, %b7;\n"
    "  setp.le.u32 %p3, %r6, 2; @%p3 bra L_fin;\n"
    /* Rank 2 */
    "  add.u64 %rd13, %rd2, %rd12;\n"
    "  ld.global.v4.u32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r12, %w4, 16; mov.b32 %b0, %r12; and.b32 %r13, %w4, 0xffff0000; mov.b32 %b1, %r13;\n"
    "  shl.b32 %r12, %w5, 16; mov.b32 %b2, %r12; and.b32 %r13, %w5, 0xffff0000; mov.b32 %b3, %r13;\n"
    "  shl.b32 %r12, %w6, 16; mov.b32 %b4, %r12; and.b32 %r13, %w6, 0xffff0000; mov.b32 %b5, %r13;\n"
    "  shl.b32 %r12, %w7, 16; mov.b32 %b6, %r12; and.b32 %r13, %w7, 0xffff0000; mov.b32 %b7, %r13;\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  @%p1 max.f32 %a4, %a4, %b4; @!%p1 add.f32 %a4, %a4, %b4;\n"
    "  @%p1 max.f32 %a5, %a5, %b5; @!%p1 add.f32 %a5, %a5, %b5;\n"
    "  @%p1 max.f32 %a6, %a6, %b6; @!%p1 add.f32 %a6, %a6, %b6;\n"
    "  @%p1 max.f32 %a7, %a7, %b7; @!%p1 add.f32 %a7, %a7, %b7;\n"
    "  setp.le.u32 %p3, %r6, 3; @%p3 bra L_fin;\n"
    /* Rank 3 */
    "  add.u64 %rd13, %rd3, %rd12;\n"
    "  ld.global.v4.u32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r12, %w4, 16; mov.b32 %b0, %r12; and.b32 %r13, %w4, 0xffff0000; mov.b32 %b1, %r13;\n"
    "  shl.b32 %r12, %w5, 16; mov.b32 %b2, %r12; and.b32 %r13, %w5, 0xffff0000; mov.b32 %b3, %r13;\n"
    "  shl.b32 %r12, %w6, 16; mov.b32 %b4, %r12; and.b32 %r13, %w6, 0xffff0000; mov.b32 %b5, %r13;\n"
    "  shl.b32 %r12, %w7, 16; mov.b32 %b6, %r12; and.b32 %r13, %w7, 0xffff0000; mov.b32 %b7, %r13;\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  @%p1 max.f32 %a4, %a4, %b4; @!%p1 add.f32 %a4, %a4, %b4;\n"
    "  @%p1 max.f32 %a5, %a5, %b5; @!%p1 add.f32 %a5, %a5, %b5;\n"
    "  @%p1 max.f32 %a6, %a6, %b6; @!%p1 add.f32 %a6, %a6, %b6;\n"
    "  @%p1 max.f32 %a7, %a7, %b7; @!%p1 add.f32 %a7, %a7, %b7;\n"
    "  setp.le.u32 %p3, %r6, 4; @%p3 bra L_fin;\n"
    /* Rank 4 */
    "  add.u64 %rd13, %rd4, %rd12;\n"
    "  ld.global.v4.u32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r12, %w4, 16; mov.b32 %b0, %r12; and.b32 %r13, %w4, 0xffff0000; mov.b32 %b1, %r13;\n"
    "  shl.b32 %r12, %w5, 16; mov.b32 %b2, %r12; and.b32 %r13, %w5, 0xffff0000; mov.b32 %b3, %r13;\n"
    "  shl.b32 %r12, %w6, 16; mov.b32 %b4, %r12; and.b32 %r13, %w6, 0xffff0000; mov.b32 %b5, %r13;\n"
    "  shl.b32 %r12, %w7, 16; mov.b32 %b6, %r12; and.b32 %r13, %w7, 0xffff0000; mov.b32 %b7, %r13;\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  @%p1 max.f32 %a4, %a4, %b4; @!%p1 add.f32 %a4, %a4, %b4;\n"
    "  @%p1 max.f32 %a5, %a5, %b5; @!%p1 add.f32 %a5, %a5, %b5;\n"
    "  @%p1 max.f32 %a6, %a6, %b6; @!%p1 add.f32 %a6, %a6, %b6;\n"
    "  @%p1 max.f32 %a7, %a7, %b7; @!%p1 add.f32 %a7, %a7, %b7;\n"
    "  setp.le.u32 %p3, %r6, 5; @%p3 bra L_fin;\n"
    /* Rank 5 */
    "  add.u64 %rd13, %rd5, %rd12;\n"
    "  ld.global.v4.u32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r12, %w4, 16; mov.b32 %b0, %r12; and.b32 %r13, %w4, 0xffff0000; mov.b32 %b1, %r13;\n"
    "  shl.b32 %r12, %w5, 16; mov.b32 %b2, %r12; and.b32 %r13, %w5, 0xffff0000; mov.b32 %b3, %r13;\n"
    "  shl.b32 %r12, %w6, 16; mov.b32 %b4, %r12; and.b32 %r13, %w6, 0xffff0000; mov.b32 %b5, %r13;\n"
    "  shl.b32 %r12, %w7, 16; mov.b32 %b6, %r12; and.b32 %r13, %w7, 0xffff0000; mov.b32 %b7, %r13;\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  @%p1 max.f32 %a4, %a4, %b4; @!%p1 add.f32 %a4, %a4, %b4;\n"
    "  @%p1 max.f32 %a5, %a5, %b5; @!%p1 add.f32 %a5, %a5, %b5;\n"
    "  @%p1 max.f32 %a6, %a6, %b6; @!%p1 add.f32 %a6, %a6, %b6;\n"
    "  @%p1 max.f32 %a7, %a7, %b7; @!%p1 add.f32 %a7, %a7, %b7;\n"
    "  setp.le.u32 %p3, %r6, 6; @%p3 bra L_fin;\n"
    /* Rank 6 */
    "  add.u64 %rd13, %rd6, %rd12;\n"
    "  ld.global.v4.u32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r12, %w4, 16; mov.b32 %b0, %r12; and.b32 %r13, %w4, 0xffff0000; mov.b32 %b1, %r13;\n"
    "  shl.b32 %r12, %w5, 16; mov.b32 %b2, %r12; and.b32 %r13, %w5, 0xffff0000; mov.b32 %b3, %r13;\n"
    "  shl.b32 %r12, %w6, 16; mov.b32 %b4, %r12; and.b32 %r13, %w6, 0xffff0000; mov.b32 %b5, %r13;\n"
    "  shl.b32 %r12, %w7, 16; mov.b32 %b6, %r12; and.b32 %r13, %w7, 0xffff0000; mov.b32 %b7, %r13;\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  @%p1 max.f32 %a4, %a4, %b4; @!%p1 add.f32 %a4, %a4, %b4;\n"
    "  @%p1 max.f32 %a5, %a5, %b5; @!%p1 add.f32 %a5, %a5, %b5;\n"
    "  @%p1 max.f32 %a6, %a6, %b6; @!%p1 add.f32 %a6, %a6, %b6;\n"
    "  @%p1 max.f32 %a7, %a7, %b7; @!%p1 add.f32 %a7, %a7, %b7;\n"
    "  setp.le.u32 %p3, %r6, 7; @%p3 bra L_fin;\n"
    /* Rank 7 */
    "  add.u64 %rd13, %rd7, %rd12;\n"
    "  ld.global.v4.u32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r12, %w4, 16; mov.b32 %b0, %r12; and.b32 %r13, %w4, 0xffff0000; mov.b32 %b1, %r13;\n"
    "  shl.b32 %r12, %w5, 16; mov.b32 %b2, %r12; and.b32 %r13, %w5, 0xffff0000; mov.b32 %b3, %r13;\n"
    "  shl.b32 %r12, %w6, 16; mov.b32 %b4, %r12; and.b32 %r13, %w6, 0xffff0000; mov.b32 %b5, %r13;\n"
    "  shl.b32 %r12, %w7, 16; mov.b32 %b6, %r12; and.b32 %r13, %w7, 0xffff0000; mov.b32 %b7, %r13;\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  @%p1 max.f32 %a4, %a4, %b4; @!%p1 add.f32 %a4, %a4, %b4;\n"
    "  @%p1 max.f32 %a5, %a5, %b5; @!%p1 add.f32 %a5, %a5, %b5;\n"
    "  @%p1 max.f32 %a6, %a6, %b6; @!%p1 add.f32 %a6, %a6, %b6;\n"
    "  @%p1 max.f32 %a7, %a7, %b7; @!%p1 add.f32 %a7, %a7, %b7;\n"
    "L_fin:\n"
    "  @%p2 mul.f32 %a0, %a0, %sc; @%p2 mul.f32 %a1, %a1, %sc;\n"
    "  @%p2 mul.f32 %a2, %a2, %sc; @%p2 mul.f32 %a3, %a3, %sc;\n"
    "  @%p2 mul.f32 %a4, %a4, %sc; @%p2 mul.f32 %a5, %a5, %sc;\n"
    "  @%p2 mul.f32 %a6, %a6, %sc; @%p2 mul.f32 %a7, %a7, %sc;\n"
    "  cvt.rn.bf16x2.f32 %w0, %a1, %a0;\n"
    "  cvt.rn.bf16x2.f32 %w1, %a3, %a2;\n"
    "  cvt.rn.bf16x2.f32 %w2, %a5, %a4;\n"
    "  cvt.rn.bf16x2.f32 %w3, %a7, %a6;\n"
    "  add.u64 %rd13, %rd8, %rd12;\n"
    "  st.global.v4.b32 [%rd13], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd10, %rd10, %rd11;\n"
    "  bra L_loop;\n"
    "L_ret:\n"
    "  ret;\n"
    "}\n\n"

    /* 128-bit vectorized deterministic rank-ordered (0..W-1) F32 reduction with fused
     * ctl->dn[slot][rank] release at entry. Supports W = 2..8, op = 0 (sum), 1 (avg), 2 (max).
     * Checks GPU-local L2-cached dev_abort (p_seq + 328) with zero PCIe read overhead. */
    ".visible .entry alien_dma_red_f32_v4(\n"
    "  .param .u64 p0, .param .u64 p1, .param .u64 p2, .param .u64 p3,\n"
    "  .param .u64 p4, .param .u64 p5, .param .u64 p6, .param .u64 p7,\n"
    "  .param .u64 p_dst,\n"
    "  .param .u64 p_nv4,\n"
    "  .param .u32 p_world,\n"
    "  .param .u32 p_op,\n"
    "  .param .f32 p_scale,\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u32 p_slot,\n"
    "  .param .u32 p_rank\n"
    ") {\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .u32 %r<12>;\n"
    "  .reg .f32 %a<4>;\n"
    "  .reg .f32 %b<4>;\n"
    "  .reg .f32 %sc;\n"
    "  .reg .u64 %rd<16>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  ld.param.u64 %rd1, [p_seq];\n"
    "  setp.eq.u64 %p0, %rd1, 0;\n"
    "  @%p0 bra L_init;\n"
    "  add.u64 %rd2, %rd1, 328;\n"
    "  ld.acquire.gpu.global.u32 %r3, [%rd2];\n"
    "  setp.ne.u32 %p0, %r3, 0;\n"
    "  @%p0 bra L_ret;\n"
    "  or.b32 %r2, %r0, %r1;\n"
    "  setp.ne.u32 %p0, %r2, 0;\n"
    "  @%p0 bra L_init;\n"
    "  ld.param.u64 %rd0, [p_ctl];\n"
    "  setp.eq.u64 %p0, %rd0, 0;\n"
    "  @%p0 bra L_init;\n"
    "  ld.param.u32 %r3, [p_slot];\n"
    "  ld.param.u32 %r4, [p_rank];\n"
    "  add.u32 %r5, %r3, 4;\n"
    "  cvt.u64.u32 %rd3, %r5;\n"
    "  shl.b64 %rd3, %rd3, 3;\n"
    "  add.u64 %rd3, %rd1, %rd3;\n"
    "  ld.global.u64 %rd2, [%rd3];\n"
    "  shl.b32 %r5, %r3, 3;\n"
    "  add.u32 %r5, %r5, %r4;\n"
    "  cvt.u64.u32 %rd3, %r5;\n"
    "  shl.b64 %rd3, %rd3, 6;\n"
    "  add.u64 %rd3, %rd3, 2048;\n"
    "  add.u64 %rd3, %rd0, %rd3;\n"
    "  st.release.sys.global.u64 [%rd3], %rd2;\n"
    "L_init:\n"
    "  ld.param.u64 %rd0, [p0];\n"
    "  ld.param.u64 %rd1, [p1];\n"
    "  ld.param.u64 %rd2, [p2];\n"
    "  ld.param.u64 %rd3, [p3];\n"
    "  ld.param.u64 %rd4, [p4];\n"
    "  ld.param.u64 %rd5, [p5];\n"
    "  ld.param.u64 %rd6, [p6];\n"
    "  ld.param.u64 %rd7, [p7];\n"
    "  ld.param.u64 %rd8, [p_dst];\n"
    "  ld.param.u64 %rd9, [p_nv4];\n"
    "  ld.param.u32 %r6, [p_world];\n"
    "  ld.param.u32 %r7, [p_op];\n"
    "  ld.param.f32 %sc, [p_scale];\n"
    "  setp.eq.u32 %p1, %r7, 2;\n"
    "  setp.eq.u32 %p2, %r7, 1;\n"
    "  mov.u32 %r8, %ntid.x;\n"
    "  mov.u32 %r9, %nctaid.x;\n"
    "  mad.lo.u32 %r10, %r1, %r8, %r0;\n"
    "  mul.lo.u32 %r11, %r9, %r8;\n"
    "  cvt.u64.u32 %rd10, %r10;\n"
    "  cvt.u64.u32 %rd11, %r11;\n"
    "L_loop:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9;\n"
    "  @%p0 bra L_ret;\n"
    "  shl.b64 %rd12, %rd10, 4;\n"
    "  add.u64 %rd13, %rd0, %rd12;\n"
    "  ld.global.v4.f32 {%a0, %a1, %a2, %a3}, [%rd13];\n"
    "  add.u64 %rd13, %rd1, %rd12;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd13];\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  setp.le.u32 %p3, %r6, 2; @%p3 bra L_fin;\n"
    "  add.u64 %rd13, %rd2, %rd12;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd13];\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  setp.le.u32 %p3, %r6, 3; @%p3 bra L_fin;\n"
    "  add.u64 %rd13, %rd3, %rd12;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd13];\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  setp.le.u32 %p3, %r6, 4; @%p3 bra L_fin;\n"
    "  add.u64 %rd13, %rd4, %rd12;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd13];\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  setp.le.u32 %p3, %r6, 5; @%p3 bra L_fin;\n"
    "  add.u64 %rd13, %rd5, %rd12;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd13];\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  setp.le.u32 %p3, %r6, 6; @%p3 bra L_fin;\n"
    "  add.u64 %rd13, %rd6, %rd12;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd13];\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "  setp.le.u32 %p3, %r6, 7; @%p3 bra L_fin;\n"
    "  add.u64 %rd13, %rd7, %rd12;\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd13];\n"
    "  @%p1 max.f32 %a0, %a0, %b0; @!%p1 add.f32 %a0, %a0, %b0;\n"
    "  @%p1 max.f32 %a1, %a1, %b1; @!%p1 add.f32 %a1, %a1, %b1;\n"
    "  @%p1 max.f32 %a2, %a2, %b2; @!%p1 add.f32 %a2, %a2, %b2;\n"
    "  @%p1 max.f32 %a3, %a3, %b3; @!%p1 add.f32 %a3, %a3, %b3;\n"
    "L_fin:\n"
    "  @%p2 mul.f32 %a0, %a0, %sc; @%p2 mul.f32 %a1, %a1, %sc;\n"
    "  @%p2 mul.f32 %a2, %a2, %sc; @%p2 mul.f32 %a3, %a3, %sc;\n"
    "  add.u64 %rd13, %rd8, %rd12;\n"
    "  st.global.v4.f32 [%rd13], {%a0, %a1, %a2, %a3};\n"
    "  add.u64 %rd10, %rd10, %rd11;\n"
    "  bra L_loop;\n"
    "L_ret:\n"
    "  ret;\n"
    "}\n\n"

    /* Single-launch Zero-Copy Direct-SHM AllGather (up to 32 CTAs x 256 threads, <= 1 MiB shard).
     * Phase 0 waits on rank-wide zc_rank_dn[q] (immune to cross-CTA / cross-size slot reuse).
     * Any timeout or abort_flag sets s_abort so all 256 threads exit cleanly at L_abort_ret. */
    ".visible .entry alien_dma_zc_ag_v4(\n"
    "  .param .u64 p_in,\n"
    "  .param .u64 p_out,\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_zbase,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u64 p_sh_b,\n"
    "  .param .u64 p_nv,\n"
    "  .param .u32 p_rank,\n"
    "  .param .u32 p_world,\n"
    "  .param .u64 p_tmo\n"
    ") {\n"
    "  .shared .align 4 .u32 s_abort;\n"
    "  .reg .pred %p<8>;\n"
    "  .reg .u32 %r<16>;\n"
    "  .reg .b32 %w<4>;\n"
    "  .reg .u64 %rd<26>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  ld.param.u64 %rd0, [p_in];\n"
    "  ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_ctl];\n"
    "  ld.param.u64 %rd3, [p_zbase];\n"
    "  ld.param.u64 %rd4, [p_seq];\n"
    "  ld.param.u64 %rd5, [p_sh_b];\n"
    "  ld.param.u64 %rd6, [p_nv];\n"
    "  ld.param.u32 %r2, [p_rank];\n"
    "  ld.param.u32 %r3, [p_world];\n"
    "  ld.param.u64 %rd7, [p_tmo];\n"
    /* Rank-wide zc_seq at [p_seq]; g = *p_seq + 1; ps = g & 1 (safe across adaptive nctaid.x). */
    "  cvt.u64.u32 %rd8, %r1;\n"
    "  ld.global.u64 %rd10, [%rd4];\n"
    "  add.u64 %rd10, %rd10, 1;\n"
    "  and.b64 %rd11, %rd10, 1;\n"
    /* CTA vector range: lo = bid * nv / nctas, hi = (bid + 1) * nv / nctas */
    "  mov.u32 %r14, %nctaid.x;\n"
    "  cvt.u64.u32 %rd23, %r14;\n"
    "  mul.lo.u64 %rd12, %rd8, %rd6;\n"
    "  div.u64 %rd12, %rd12, %rd23;\n"
    "  add.u64 %rd13, %rd8, 1;\n"
    "  mul.lo.u64 %rd13, %rd13, %rd6;\n"
    "  div.u64 %rd13, %rd13, %rd23;\n"
    /* Phase 0: thread 0 checks GPU-local dev_abort (p_seq + 264, 0 PCIe cost) and waits for zc_rank_dn[q] >= g - 2 if g > 2 */
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  st.shared.u32 [s_abort], 0;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  ld.acquire.gpu.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.le.u64 %p0, %rd10, 2;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  sub.u64 %rd14, %rd10, 2;\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p0_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p0_bar;\n"
    "  setp.eq.u32 %p2, %r5, %r2;\n"
    "  @%p2 bra L_p0_next;\n"
    "  cvt.u64.u32 %rd17, %r5;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 20544;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p0_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd14;\n"
    "  @%p3 bra L_p0_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p0_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p0_bar;\n"
    "L_p0_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p0_spin;\n"
    "L_p0_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p0_peer;\n"
    "L_p0_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    /* Phase 1: write own shard -> zc_buf[rank][ps] (local HBM out[rank*sh] copy deferred to Phase 3 so abort never touches out) */
    "  cvt.u64.u32 %rd14, %r2;\n"
    "  shl.b64 %rd15, %rd14, 1;\n"
    "  add.u64 %rd15, %rd15, %rd11;\n"
    "  shl.b64 %rd15, %rd15, 20;\n"
    "  add.u64 %rd15, %rd3, %rd15;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_wr:\n"
    "  setp.ge.u64 %p1, %rd18, %rd13;\n"
    "  @%p1 bra L_wr_done;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd0, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd15, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_wr;\n"
    "L_wr_done:\n"
    "  bar.sync 0;\n"
    /* Thread 0 signals zc_up[bid][rank] = g (st.release.sys emits MEMBAR.ALL.SYS), then waits for peers */
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p2_bar;\n"
    "  shl.b32 %r4, %r1, 3;\n"
    "  add.u32 %r6, %r4, %r2;\n"
    "  cvt.u64.u32 %rd17, %r6;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "  st.release.sys.global.u64 [%rd17], %rd10;\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p2_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p2_bar;\n"
    "  setp.eq.u32 %p2, %r5, %r2;\n"
    "  @%p2 bra L_p2_next;\n"
    "  add.u32 %r6, %r4, %r5;\n"
    "  cvt.u64.u32 %rd17, %r6;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p2_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd10;\n"
    "  @%p3 bra L_p2_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p2_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p2_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p2_bar;\n"
    "L_p2_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p2_spin;\n"
    "L_p2_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p2_peer;\n"
    "L_p2_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    /* Phase 3: copy own local shard (if out[rank*sh] != in) and pull remote shards in ring-shifted order step = 1..W-1 */
    "  cvt.u64.u32 %rd14, %r2;\n"
    "  mul.lo.u64 %rd16, %rd14, %rd5;\n"
    "  add.u64 %rd16, %rd1, %rd16;\n"
    "  setp.eq.u64 %p6, %rd16, %rd0;\n"
    "  @%p6 bra L_rd_remote;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_loc_vec:\n"
    "  setp.ge.u64 %p3, %rd18, %rd13;\n"
    "  @%p3 bra L_rd_remote;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd0, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd16, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_loc_vec;\n"
    "L_rd_remote:\n"
    "  mov.u32 %r9, 1;\n"
    "L_rd_step:\n"
    "  setp.ge.u32 %p1, %r9, %r3;\n"
    "  @%p1 bra L_rd_done;\n"
    "  add.u32 %r10, %r2, %r9;\n"
    "  setp.ge.u32 %p2, %r10, %r3;\n"
    "  @%p2 sub.u32 %r10, %r10, %r3;\n"
    "  cvt.u64.u32 %rd14, %r10;\n"
    "  shl.b64 %rd15, %rd14, 1;\n"
    "  add.u64 %rd15, %rd15, %rd11;\n"
    "  shl.b64 %rd15, %rd15, 20;\n"
    "  add.u64 %rd15, %rd3, %rd15;\n"
    "  mul.lo.u64 %rd16, %rd14, %rd5;\n"
    "  add.u64 %rd16, %rd1, %rd16;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_rd_vec:\n"
    "  setp.ge.u64 %p3, %rd18, %rd13;\n"
    "  @%p3 bra L_rd_next;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd15, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd16, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_rd_vec;\n"
    "L_rd_next:\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra L_rd_step;\n"
    "L_rd_done:\n"
    "  bar.sync 0;\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  ld.param.u64 %rd17, [p_seq];\n"
    "  add.u64 %rd17, %rd17, 256;\n"
    "  shl.b64 %rd18, %rd11, 2;\n"
    "  add.u64 %rd17, %rd17, %rd18;\n"
    "  atom.acq_rel.gpu.global.add.u32 %r7, [%rd17], 1;\n"
    "  mov.u32 %r8, %nctaid.x;\n"
    "  sub.u32 %r8, %r8, 1;\n"
    "  setp.ne.u32 %p0, %r7, %r8;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  st.global.u32 [%rd17], 0;\n"
    "  st.global.u64 [%rd4], %rd10;\n"
    "  cvt.u64.u32 %rd19, %r2;\n"
    "  shl.b64 %rd19, %rd19, 6;\n"
    "  add.u64 %rd19, %rd19, 20544;\n"
    "  add.u64 %rd19, %rd2, %rd19;\n"
    "  st.release.sys.global.u64 [%rd19], %rd10;\n"
    "L_abort_ret:\n"
    "  ret;\n"
    "}\n\n"

    /* Single-launch Zero-Copy Direct-SHM ReduceScatter / AllReduce BF16 (up to 32 CTAs x 256 threads). */
    ".visible .entry alien_dma_zc_red_bf16_v8(\n"
    "  .param .u64 p_in,\n"
    "  .param .u64 p_out,\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_zbase,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u64 p_sh_b,\n"
    "  .param .u64 p_nv,\n"
    "  .param .u32 p_rank,\n"
    "  .param .u32 p_world,\n"
    "  .param .u32 p_op,\n"
    "  .param .f32 p_scale,\n"
    "  .param .u32 p_is_rs,\n"
    "  .param .u64 p_tmo\n"
    ") {\n"
    "  .shared .align 4 .u32 s_abort;\n"
    "  .reg .pred %p<9>;\n"
    "  .reg .u32 %r<20>;\n"
    "  .reg .b32 %w<8>;\n"
    "  .reg .f32 %a<8>;\n"
    "  .reg .f32 %b<8>;\n"
    "  .reg .f32 %sc;\n"
    "  .reg .u64 %rd<32>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  ld.param.u64 %rd0, [p_in];\n"
    "  ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_ctl];\n"
    "  ld.param.u64 %rd3, [p_zbase];\n"
    "  ld.param.u64 %rd4, [p_seq];\n"
    "  ld.param.u64 %rd5, [p_sh_b];\n"
    "  ld.param.u64 %rd6, [p_nv];\n"
    "  ld.param.u32 %r2, [p_rank];\n"
    "  ld.param.u32 %r3, [p_world];\n"
    "  ld.param.u32 %r12, [p_op];\n"
    "  ld.param.f32 %sc, [p_scale];\n"
    "  ld.param.u32 %r13, [p_is_rs];\n"
    "  ld.param.u64 %rd7, [p_tmo];\n"
    "  cvt.u64.u32 %rd8, %r1;\n"
    "  ld.global.u64 %rd10, [%rd4];\n"
    "  add.u64 %rd10, %rd10, 1;\n"
    "  and.b64 %rd11, %rd10, 1;\n"
    "  mov.u32 %r14, %nctaid.x;\n"
    "  cvt.u64.u32 %rd23, %r14;\n"
    "  mul.lo.u64 %rd12, %rd8, %rd6;\n"
    "  div.u64 %rd12, %rd12, %rd23;\n"
    "  add.u64 %rd13, %rd8, 1;\n"
    "  mul.lo.u64 %rd13, %rd13, %rd6;\n"
    "  div.u64 %rd13, %rd13, %rd23;\n"
    /* Phase 0: check GPU-local dev_abort (p_seq + 264, 0 PCIe cost) and wait for zc_rank_dn[q] >= g - 2 if g > 2 */
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  st.shared.u32 [s_abort], 0;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  ld.acquire.gpu.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.le.u64 %p0, %rd10, 2;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  sub.u64 %rd14, %rd10, 2;\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p0_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p0_bar;\n"
    "  setp.eq.u32 %p2, %r5, %r2;\n"
    "  @%p2 bra L_p0_next;\n"
    "  cvt.u64.u32 %rd17, %r5;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 20544;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p0_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd14;\n"
    "  @%p3 bra L_p0_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p0_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p0_bar;\n"
    "L_p0_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p0_spin;\n"
    "L_p0_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p0_peer;\n"
    "L_p0_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    /* Phase 1: write own data to zc_buf[rank][ps] */
    "  cvt.u64.u32 %rd14, %r2;\n"
    "  shl.b64 %rd15, %rd14, 1;\n"
    "  add.u64 %rd15, %rd15, %rd11;\n"
    "  shl.b64 %rd15, %rd15, 20;\n"
    "  add.u64 %rd15, %rd3, %rd15;\n"
    "  setp.ne.u32 %p6, %r13, 0;\n"
    "  @%p6 bra L_wr_rs;\n"
    /* AR write: in[lo..hi) -> zc_buf[rank][ps][lo..hi) */
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_wr_ar:\n"
    "  setp.ge.u64 %p1, %rd18, %rd13;\n"
    "  @%p1 bra L_wr_done;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd0, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd15, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_wr_ar;\n"
    /* RS write: for step = 1..W-1, owner = (rank + step) % W, idx = owner < rank ? owner : owner - 1 */
    "L_wr_rs:\n"
    "  mov.u32 %r9, 1;\n"
    "L_wr_rs_step:\n"
    "  setp.ge.u32 %p1, %r9, %r3;\n"
    "  @%p1 bra L_wr_done;\n"
    "  add.u32 %r10, %r2, %r9;\n"
    "  setp.ge.u32 %p2, %r10, %r3;\n"
    "  @%p2 sub.u32 %r10, %r10, %r3;\n"
    "  mov.u32 %r11, %r10;\n"
    "  setp.gt.u32 %p2, %r10, %r2;\n"
    "  @%p2 sub.u32 %r11, %r11, 1;\n"
    "  cvt.u64.u32 %rd16, %r10;\n"
    "  mul.lo.u64 %rd16, %rd16, %rd5;\n"
    "  add.u64 %rd16, %rd0, %rd16;\n"
    "  cvt.u64.u32 %rd22, %r11;\n"
    "  mul.lo.u64 %rd22, %rd22, %rd5;\n"
    "  add.u64 %rd22, %rd15, %rd22;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_wr_rs_vec:\n"
    "  setp.ge.u64 %p3, %rd18, %rd13;\n"
    "  @%p3 bra L_wr_rs_next;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd16, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd22, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_wr_rs_vec;\n"
    "L_wr_rs_next:\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra L_wr_rs_step;\n"
    "L_wr_done:\n"
    "  bar.sync 0;\n"
    /* Phase 2: signal zc_up[bid][rank] = g (st.release.sys emits MEMBAR.ALL.SYS) and wait for peers */
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p2_bar;\n"
    "  shl.b32 %r4, %r1, 3;\n"
    "  add.u32 %r6, %r4, %r2;\n"
    "  cvt.u64.u32 %rd17, %r6;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "  st.release.sys.global.u64 [%rd17], %rd10;\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p2_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p2_bar;\n"
    "  setp.eq.u32 %p2, %r5, %r2;\n"
    "  @%p2 bra L_p2_next;\n"
    "  add.u32 %r6, %r4, %r5;\n"
    "  cvt.u64.u32 %rd17, %r6;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p2_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd10;\n"
    "  @%p3 bra L_p2_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p2_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p2_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p2_bar;\n"
    "L_p2_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p2_spin;\n"
    "L_p2_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p2_peer;\n"
    "L_p2_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    /* Phase 3: reduce all W sources in exact deterministic rank order 0..W-1 */
    "  setp.eq.u32 %p7, %r12, 2;\n"
    "  setp.eq.u32 %p8, %r12, 1;\n"
    /* Own local HBM base: rd24 = in + (is_rs ? rank * sh_b : 0) */
    "  cvt.u64.u32 %rd24, %r2;\n"
    "  mul.lo.u64 %rd24, %rd24, %rd5;\n"
    "  setp.eq.u32 %p1, %r13, 0;\n"
    "  @%p1 mov.u64 %rd24, 0;\n"
    "  add.u64 %rd24, %rd0, %rd24;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_red_vec:\n"
    "  setp.ge.u64 %p1, %rd18, %rd13;\n"
    "  @%p1 bra L_red_done;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    /* q = 0..W-1 loop */
    "  mov.u32 %r9, 0;\n"
    "L_q_loop:\n"
    "  setp.ge.u32 %p2, %r9, %r3;\n"
    "  @%p2 bra L_q_fin;\n"
    "  setp.eq.u32 %p3, %r9, %r2;\n"
    "  @%p3 add.u64 %rd20, %rd24, %rd19;\n"
    "  @%p3 bra L_q_ld;\n"
    /* Remote peer q: addr = zbase + ((q*2 + ps) << 20) + (is_rs ? ((rank < q ? rank : rank-1) * sh_b) : 0) + byte_off */
    "  cvt.u64.u32 %rd20, %r9;\n"
    "  shl.b64 %rd20, %rd20, 1;\n"
    "  add.u64 %rd20, %rd20, %rd11;\n"
    "  shl.b64 %rd20, %rd20, 20;\n"
    "  add.u64 %rd20, %rd3, %rd20;\n"
    "  setp.eq.u32 %p4, %r13, 0;\n"
    "  @%p4 bra L_q_no_rs;\n"
    "  mov.u32 %r10, %r2;\n"
    "  setp.gt.u32 %p5, %r2, %r9;\n"
    "  @%p5 sub.u32 %r10, %r10, 1;\n"
    "  cvt.u64.u32 %rd21, %r10;\n"
    "  mul.lo.u64 %rd21, %rd21, %rd5;\n"
    "  add.u64 %rd20, %rd20, %rd21;\n"
    "L_q_no_rs:\n"
    "  add.u64 %rd20, %rd20, %rd19;\n"
    "L_q_ld:\n"
    "  ld.global.v4.b32 {%w4, %w5, %w6, %w7}, [%rd20];\n"
    "  shl.b32 %r14, %w4, 16; mov.b32 %b0, %r14; and.b32 %r15, %w4, 0xffff0000; mov.b32 %b1, %r15;\n"
    "  shl.b32 %r14, %w5, 16; mov.b32 %b2, %r14; and.b32 %r15, %w5, 0xffff0000; mov.b32 %b3, %r15;\n"
    "  shl.b32 %r14, %w6, 16; mov.b32 %b4, %r14; and.b32 %r15, %w6, 0xffff0000; mov.b32 %b5, %r15;\n"
    "  shl.b32 %r14, %w7, 16; mov.b32 %b6, %r14; and.b32 %r15, %w7, 0xffff0000; mov.b32 %b7, %r15;\n"
    "  setp.eq.u32 %p4, %r9, 0;\n"
    "  @%p4 mov.f32 %a0, %b0; @%p4 mov.f32 %a1, %b1; @%p4 mov.f32 %a2, %b2; @%p4 mov.f32 %a3, %b3;\n"
    "  @%p4 mov.f32 %a4, %b4; @%p4 mov.f32 %a5, %b5; @%p4 mov.f32 %a6, %b6; @%p4 mov.f32 %a7, %b7;\n"
    "  @%p4 bra L_q_next;\n"
    "  @%p7 max.f32 %a0, %a0, %b0; @!%p7 add.f32 %a0, %a0, %b0;\n"
    "  @%p7 max.f32 %a1, %a1, %b1; @!%p7 add.f32 %a1, %a1, %b1;\n"
    "  @%p7 max.f32 %a2, %a2, %b2; @!%p7 add.f32 %a2, %a2, %b2;\n"
    "  @%p7 max.f32 %a3, %a3, %b3; @!%p7 add.f32 %a3, %a3, %b3;\n"
    "  @%p7 max.f32 %a4, %a4, %b4; @!%p7 add.f32 %a4, %a4, %b4;\n"
    "  @%p7 max.f32 %a5, %a5, %b5; @!%p7 add.f32 %a5, %a5, %b5;\n"
    "  @%p7 max.f32 %a6, %a6, %b6; @!%p7 add.f32 %a6, %a6, %b6;\n"
    "  @%p7 max.f32 %a7, %a7, %b7; @!%p7 add.f32 %a7, %a7, %b7;\n"
    "L_q_next:\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra L_q_loop;\n"
    "L_q_fin:\n"
    "  @%p8 mul.f32 %a0, %a0, %sc; @%p8 mul.f32 %a1, %a1, %sc;\n"
    "  @%p8 mul.f32 %a2, %a2, %sc; @%p8 mul.f32 %a3, %a3, %sc;\n"
    "  @%p8 mul.f32 %a4, %a4, %sc; @%p8 mul.f32 %a5, %a5, %sc;\n"
    "  @%p8 mul.f32 %a6, %a6, %sc; @%p8 mul.f32 %a7, %a7, %sc;\n"
    "  cvt.rn.bf16x2.f32 %w0, %a1, %a0;\n"
    "  cvt.rn.bf16x2.f32 %w1, %a3, %a2;\n"
    "  cvt.rn.bf16x2.f32 %w2, %a5, %a4;\n"
    "  cvt.rn.bf16x2.f32 %w3, %a7, %a6;\n"
    "  add.u64 %rd22, %rd1, %rd19;\n"
    "  st.global.v4.b32 [%rd22], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_red_vec;\n"
    "L_red_done:\n"
    "  bar.sync 0;\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  ld.param.u64 %rd17, [p_seq];\n"
    "  add.u64 %rd17, %rd17, 256;\n"
    "  shl.b64 %rd18, %rd11, 2;\n"
    "  add.u64 %rd17, %rd17, %rd18;\n"
    "  atom.acq_rel.gpu.global.add.u32 %r7, [%rd17], 1;\n"
    "  mov.u32 %r8, %nctaid.x;\n"
    "  sub.u32 %r8, %r8, 1;\n"
    "  setp.ne.u32 %p0, %r7, %r8;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  st.global.u32 [%rd17], 0;\n"
    "  st.global.u64 [%rd4], %rd10;\n"
    "  cvt.u64.u32 %rd19, %r2;\n"
    "  shl.b64 %rd19, %rd19, 6;\n"
    "  add.u64 %rd19, %rd19, 20544;\n"
    "  add.u64 %rd19, %rd2, %rd19;\n"
    "  st.release.sys.global.u64 [%rd19], %rd10;\n"
    "L_abort_ret:\n"
    "  ret;\n"
    "}\n\n"

    /* Single-launch Zero-Copy Direct-SHM ReduceScatter / AllReduce F32 (up to 32 CTAs x 256 threads). */
    ".visible .entry alien_dma_zc_red_f32_v4(\n"
    "  .param .u64 p_in,\n"
    "  .param .u64 p_out,\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_zbase,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u64 p_sh_b,\n"
    "  .param .u64 p_nv,\n"
    "  .param .u32 p_rank,\n"
    "  .param .u32 p_world,\n"
    "  .param .u32 p_op,\n"
    "  .param .f32 p_scale,\n"
    "  .param .u32 p_is_rs,\n"
    "  .param .u64 p_tmo\n"
    ") {\n"
    "  .shared .align 4 .u32 s_abort;\n"
    "  .reg .pred %p<9>;\n"
    "  .reg .u32 %r<20>;\n"
    "  .reg .b32 %w<4>;\n"
    "  .reg .f32 %a<4>;\n"
    "  .reg .f32 %b<4>;\n"
    "  .reg .f32 %sc;\n"
    "  .reg .u64 %rd<32>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  ld.param.u64 %rd0, [p_in];\n"
    "  ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_ctl];\n"
    "  ld.param.u64 %rd3, [p_zbase];\n"
    "  ld.param.u64 %rd4, [p_seq];\n"
    "  ld.param.u64 %rd5, [p_sh_b];\n"
    "  ld.param.u64 %rd6, [p_nv];\n"
    "  ld.param.u32 %r2, [p_rank];\n"
    "  ld.param.u32 %r3, [p_world];\n"
    "  ld.param.u32 %r12, [p_op];\n"
    "  ld.param.f32 %sc, [p_scale];\n"
    "  ld.param.u32 %r13, [p_is_rs];\n"
    "  ld.param.u64 %rd7, [p_tmo];\n"
    "  cvt.u64.u32 %rd8, %r1;\n"
    "  ld.global.u64 %rd10, [%rd4];\n"
    "  add.u64 %rd10, %rd10, 1;\n"
    "  and.b64 %rd11, %rd10, 1;\n"
    "  mov.u32 %r14, %nctaid.x;\n"
    "  cvt.u64.u32 %rd23, %r14;\n"
    "  mul.lo.u64 %rd12, %rd8, %rd6;\n"
    "  div.u64 %rd12, %rd12, %rd23;\n"
    "  add.u64 %rd13, %rd8, 1;\n"
    "  mul.lo.u64 %rd13, %rd13, %rd6;\n"
    "  div.u64 %rd13, %rd13, %rd23;\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  st.shared.u32 [s_abort], 0;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  ld.acquire.gpu.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.le.u64 %p0, %rd10, 2;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  sub.u64 %rd14, %rd10, 2;\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p0_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p0_bar;\n"
    "  setp.eq.u32 %p2, %r5, %r2;\n"
    "  @%p2 bra L_p0_next;\n"
    "  cvt.u64.u32 %rd17, %r5;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 20544;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p0_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd14;\n"
    "  @%p3 bra L_p0_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p0_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p0_bar;\n"
    "L_p0_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p0_spin;\n"
    "L_p0_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p0_peer;\n"
    "L_p0_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  cvt.u64.u32 %rd14, %r2;\n"
    "  shl.b64 %rd15, %rd14, 1;\n"
    "  add.u64 %rd15, %rd15, %rd11;\n"
    "  shl.b64 %rd15, %rd15, 20;\n"
    "  add.u64 %rd15, %rd3, %rd15;\n"
    "  setp.ne.u32 %p6, %r13, 0;\n"
    "  @%p6 bra L_wr_rs;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_wr_ar:\n"
    "  setp.ge.u64 %p1, %rd18, %rd13;\n"
    "  @%p1 bra L_wr_done;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd0, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd15, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_wr_ar;\n"
    "L_wr_rs:\n"
    "  mov.u32 %r9, 1;\n"
    "L_wr_rs_step:\n"
    "  setp.ge.u32 %p1, %r9, %r3;\n"
    "  @%p1 bra L_wr_done;\n"
    "  add.u32 %r10, %r2, %r9;\n"
    "  setp.ge.u32 %p2, %r10, %r3;\n"
    "  @%p2 sub.u32 %r10, %r10, %r3;\n"
    "  mov.u32 %r11, %r10;\n"
    "  setp.gt.u32 %p2, %r10, %r2;\n"
    "  @%p2 sub.u32 %r11, %r11, 1;\n"
    "  cvt.u64.u32 %rd16, %r10;\n"
    "  mul.lo.u64 %rd16, %rd16, %rd5;\n"
    "  add.u64 %rd16, %rd0, %rd16;\n"
    "  cvt.u64.u32 %rd22, %r11;\n"
    "  mul.lo.u64 %rd22, %rd22, %rd5;\n"
    "  add.u64 %rd22, %rd15, %rd22;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_wr_rs_vec:\n"
    "  setp.ge.u64 %p3, %rd18, %rd13;\n"
    "  @%p3 bra L_wr_rs_next;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd16, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd22, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_wr_rs_vec;\n"
    "L_wr_rs_next:\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra L_wr_rs_step;\n"
    "L_wr_done:\n"
    "  bar.sync 0;\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p2_bar;\n"
    "  shl.b32 %r4, %r1, 3;\n"
    "  add.u32 %r6, %r4, %r2;\n"
    "  cvt.u64.u32 %rd17, %r6;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "  st.release.sys.global.u64 [%rd17], %rd10;\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p2_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p2_bar;\n"
    "  setp.eq.u32 %p2, %r5, %r2;\n"
    "  @%p2 bra L_p2_next;\n"
    "  add.u32 %r6, %r4, %r5;\n"
    "  cvt.u64.u32 %rd17, %r6;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p2_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd10;\n"
    "  @%p3 bra L_p2_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p2_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p2_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  ld.param.u64 %rd16, [p_seq];\n"
    "  add.u64 %rd16, %rd16, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p2_bar;\n"
    "L_p2_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p2_spin;\n"
    "L_p2_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p2_peer;\n"
    "L_p2_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  setp.eq.u32 %p7, %r12, 2;\n"
    "  setp.eq.u32 %p8, %r12, 1;\n"
    "  cvt.u64.u32 %rd24, %r2;\n"
    "  mul.lo.u64 %rd24, %rd24, %rd5;\n"
    "  setp.eq.u32 %p1, %r13, 0;\n"
    "  @%p1 mov.u64 %rd24, 0;\n"
    "  add.u64 %rd24, %rd0, %rd24;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_red_vec:\n"
    "  setp.ge.u64 %p1, %rd18, %rd13;\n"
    "  @%p1 bra L_red_done;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  mov.u32 %r9, 0;\n"
    "L_q_loop:\n"
    "  setp.ge.u32 %p2, %r9, %r3;\n"
    "  @%p2 bra L_q_fin;\n"
    "  setp.eq.u32 %p3, %r9, %r2;\n"
    "  @%p3 add.u64 %rd20, %rd24, %rd19;\n"
    "  @%p3 bra L_q_ld;\n"
    "  cvt.u64.u32 %rd20, %r9;\n"
    "  shl.b64 %rd20, %rd20, 1;\n"
    "  add.u64 %rd20, %rd20, %rd11;\n"
    "  shl.b64 %rd20, %rd20, 20;\n"
    "  add.u64 %rd20, %rd3, %rd20;\n"
    "  setp.eq.u32 %p4, %r13, 0;\n"
    "  @%p4 bra L_q_no_rs;\n"
    "  mov.u32 %r10, %r2;\n"
    "  setp.gt.u32 %p5, %r2, %r9;\n"
    "  @%p5 sub.u32 %r10, %r10, 1;\n"
    "  cvt.u64.u32 %rd21, %r10;\n"
    "  mul.lo.u64 %rd21, %rd21, %rd5;\n"
    "  add.u64 %rd20, %rd20, %rd21;\n"
    "L_q_no_rs:\n"
    "  add.u64 %rd20, %rd20, %rd19;\n"
    "L_q_ld:\n"
    "  ld.global.v4.f32 {%b0, %b1, %b2, %b3}, [%rd20];\n"
    "  setp.eq.u32 %p4, %r9, 0;\n"
    "  @%p4 mov.f32 %a0, %b0; @%p4 mov.f32 %a1, %b1; @%p4 mov.f32 %a2, %b2; @%p4 mov.f32 %a3, %b3;\n"
    "  @%p4 bra L_q_next;\n"
    "  @%p7 max.f32 %a0, %a0, %b0; @!%p7 add.f32 %a0, %a0, %b0;\n"
    "  @%p7 max.f32 %a1, %a1, %b1; @!%p7 add.f32 %a1, %a1, %b1;\n"
    "  @%p7 max.f32 %a2, %a2, %b2; @!%p7 add.f32 %a2, %a2, %b2;\n"
    "  @%p7 max.f32 %a3, %a3, %b3; @!%p7 add.f32 %a3, %a3, %b3;\n"
    "L_q_next:\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra L_q_loop;\n"
    "L_q_fin:\n"
    "  @%p8 mul.f32 %a0, %a0, %sc; @%p8 mul.f32 %a1, %a1, %sc;\n"
    "  @%p8 mul.f32 %a2, %a2, %sc; @%p8 mul.f32 %a3, %a3, %sc;\n"
    "  add.u64 %rd22, %rd1, %rd19;\n"
    "  st.global.v4.f32 [%rd22], {%a0, %a1, %a2, %a3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_red_vec;\n"
    "L_red_done:\n"
    "  bar.sync 0;\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  ld.param.u64 %rd17, [p_seq];\n"
    "  add.u64 %rd17, %rd17, 256;\n"
    "  shl.b64 %rd18, %rd11, 2;\n"
    "  add.u64 %rd17, %rd17, %rd18;\n"
    "  atom.acq_rel.gpu.global.add.u32 %r7, [%rd17], 1;\n"
    "  mov.u32 %r8, %nctaid.x;\n"
    "  sub.u32 %r8, %r8, 1;\n"
    "  setp.ne.u32 %p0, %r7, %r8;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  st.global.u32 [%rd17], 0;\n"
    "  st.global.u64 [%rd4], %rd10;\n"
    "  cvt.u64.u32 %rd19, %r2;\n"
    "  shl.b64 %rd19, %rd19, 6;\n"
    "  add.u64 %rd19, %rd19, 20544;\n"
    "  add.u64 %rd19, %rd2, %rd19;\n"
    "  st.release.sys.global.u64 [%rd19], %rd10;\n"
    "L_abort_ret:\n"
    "  ret;\n"
    "}\n\n"
    "/* Abort-checked 16-byte vectorized copy (src -> dst): skips writing dst when dev_abort != 0. */\n"
    ".visible .entry alien_dma_copy_v4(\n"
    "  .param .u64 p_src,\n"
    "  .param .u64 p_dst,\n"
    "  .param .u64 p_nv,\n"
    "  .param .u64 p_seq\n"
    ") {\n"
    "  .reg .pred %p0;\n"
    "  .reg .u32 %r<8>;\n"
    "  .reg .u64 %rd<9>;\n"
    "  ld.param.u64 %rd3, [p_seq];\n"
    "  add.u64 %rd4, %rd3, 328;\n"
    "  ld.acquire.gpu.global.u32 %r0, [%rd4];\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_done;\n"
    "  ld.param.u64 %rd0, [p_src];\n"
    "  ld.param.u64 %rd1, [p_dst];\n"
    "  ld.param.u64 %rd2, [p_nv];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mov.u32 %r2, %ntid.x;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  mad.lo.u32 %r1, %r1, %r2, %r3;\n"
    "  cvt.u64.u32 %rd5, %r1;\n"
    "  mov.u32 %r4, %nctaid.x;\n"
    "  mul.wide.u32 %rd6, %r4, %r2;\n"
    "L_cp_loop:\n"
    "  setp.ge.u64 %p0, %rd5, %rd2;\n"
    "  @%p0 bra L_done;\n"
    "  shl.b64 %rd7, %rd5, 4;\n"
    "  add.u64 %rd8, %rd0, %rd7;\n"
    "  ld.global.v4.u32 {%r4, %r5, %r6, %r7}, [%rd8];\n"
    "  add.u64 %rd8, %rd1, %rd7;\n"
    "  st.global.v4.u32 [%rd8], {%r4, %r5, %r6, %r7};\n"
    "  add.u64 %rd5, %rd5, %rd6;\n"
    "  bra L_cp_loop;\n"
    "L_done:\n"
    "  ret;\n"
    "}\n\n"

    /* Single-launch Zero-Copy Direct-SHM Fused AllReduce_sum + optional Residual + RMSNorm (BF16).
     * y = RMSNorm(BF16(AllReduce_sum(in)) + residual, weight, eps) in FP32.
     * Rank-invariant nctas (derived solely from nbytes): all nctas push flat slices and barrier across
     * all peers/CTAs before row-wise RMSNorm. Single-pass FP32 via s_row[32768] for cols <= 8192;
     * full-FP32 2-pass re-read (zero intermediate BF16 truncation) for cols > 8192. */
    ".visible .entry alien_dma_zc_ar_rmsnorm_bf16(\n"
    "  .param .u64 p_in,\n"
    "  .param .u64 p_res,\n"
    "  .param .u64 p_w,\n"
    "  .param .u64 p_out,\n"
    "  .param .u64 p_ctl,\n"
    "  .param .u64 p_zbase,\n"
    "  .param .u64 p_seq,\n"
    "  .param .u64 p_rows,\n"
    "  .param .u64 p_cols,\n"
    "  .param .u32 p_rank,\n"
    "  .param .u32 p_world,\n"
    "  .param .f32 p_eps,\n"
    "  .param .u64 p_tmo\n"
    ") {\n"
    "  .shared .align 4 .u32 s_abort;\n"
    "  .shared .align 4 .f32 s_warp[8];\n"
    "  .shared .align 4 .f32 s_inv;\n"
    "  .shared .align 16 .b8 s_row[32768];\n"
    "  .reg .pred %p<9>;\n"
    "  .reg .u32 %r<22>;\n"
    "  .reg .b32 %w<8>;\n"
    "  .reg .f32 %a<8>, %b<8>, %ss, %inv, %eps, %ft<4>;\n"
    "  .reg .u64 %rd<32>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  ld.param.u64 %rd0, [p_in];\n"
    "  ld.param.u64 %rd25, [p_res];\n"
    "  ld.param.u64 %rd26, [p_w];\n"
    "  ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_ctl];\n"
    "  ld.param.u64 %rd3, [p_zbase];\n"
    "  ld.param.u64 %rd4, [p_seq];\n"
    "  ld.param.u64 %rd5, [p_rows];\n"
    "  ld.param.u64 %rd6, [p_cols];\n"
    "  ld.param.u32 %r2, [p_rank];\n"
    "  ld.param.u32 %r3, [p_world];\n"
    "  ld.param.f32 %eps, [p_eps];\n"
    "  ld.param.u64 %rd7, [p_tmo];\n"
    "  ld.global.u64 %rd10, [%rd4];\n"
    "  add.u64 %rd10, %rd10, 1;\n"
    "  and.b64 %rd11, %rd10, 1;\n"
    /* Phase 0: check GPU-local dev_abort (p_seq + 264) and wait for zc_rank_dn[q] >= g - 2 */
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  st.shared.u32 [s_abort], 0;\n"
    "  add.u64 %rd16, %rd4, 264;\n"
    "  ld.acquire.gpu.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.le.u64 %p0, %rd10, 2;\n"
    "  @%p0 bra L_p0_bar;\n"
    "  sub.u64 %rd14, %rd10, 2;\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p0_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p0_bar;\n"
    "  setp.eq.u32 %p2, %r5, %r2;\n"
    "  @%p2 bra L_p0_next;\n"
    "  cvt.u64.u32 %rd17, %r5;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 20544;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p0_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd14;\n"
    "  @%p3 bra L_p0_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p0_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p0_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p0_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  add.u64 %rd16, %rd4, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p0_bar;\n"
    "L_p0_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p0_spin;\n"
    "L_p0_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p0_peer;\n"
    "L_p0_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    /* Phase 1: push flat vector slice [lo, hi) of in -> zc_buf[rank][ps] (rank-invariant across shapes) */
    "  cvt.u64.u32 %rd14, %r2;\n"
    "  shl.b64 %rd15, %rd14, 1;\n"
    "  add.u64 %rd15, %rd15, %rd11;\n"
    "  shl.b64 %rd15, %rd15, 20;\n"
    "  add.u64 %rd15, %rd3, %rd15;\n"
    "  shr.b64 %rd27, %rd6, 3;\n" /* nv_row = cols / 8 */
    "  shl.b64 %rd28, %rd6, 1;\n" /* row_bytes = cols * 2 */
    "  mul.lo.u64 %rd29, %rd5, %rd27;\n" /* nv_total = rows * nv_row */
    "  mov.u32 %r14, %nctaid.x;\n"
    "  cvt.u64.u32 %rd23, %r14;\n"
    "  cvt.u64.u32 %rd8, %r1;\n"
    "  mul.lo.u64 %rd12, %rd8, %rd29;\n"
    "  div.u64 %rd12, %rd12, %rd23;\n"
    "  add.u64 %rd13, %rd8, 1;\n"
    "  mul.lo.u64 %rd13, %rd13, %rd29;\n"
    "  div.u64 %rd13, %rd13, %rd23;\n"
    "  cvt.u64.u32 %rd17, %r0;\n"
    "  add.u64 %rd18, %rd12, %rd17;\n"
    "L_wr_vec:\n"
    "  setp.ge.u64 %p1, %rd18, %rd13;\n"
    "  @%p1 bra L_wr_done;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd20, %rd0, %rd19;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd20];\n"
    "  add.u64 %rd21, %rd15, %rd19;\n"
    "  st.global.v4.b32 [%rd21], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_wr_vec;\n"
    "L_wr_done:\n"
    "  bar.sync 0;\n"
    /* Phase 2: rank-wide arrival via GPU-local atomic counter (seq_p + 272); last local CTA resets counter
     * and publishes ONE system-scope zc_up[0][rank] = g. Every CTA polls ONLY W rank flags (including self
     * rank so local sibling CTAs finish Phase 1 before Phase 3 can overwrite in == out): O(CTAs * W) polls. */
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_p2_bar;\n"
    "  add.u64 %rd17, %rd4, 272;\n"
    "  atom.acq_rel.gpu.add.u32 %r4, [%rd17], 1;\n"
    "  sub.u32 %r6, %r14, 1;\n"
    "  setp.eq.u32 %p1, %r4, %r6;\n"
    "  @!%p1 bra L_p2_wait;\n"
    "  st.global.u32 [%rd17], 0;\n"
    "  cvt.u64.u32 %rd17, %r2;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "  st.release.sys.global.u64 [%rd17], %rd10;\n"
    "L_p2_wait:\n"
    "  mov.u64 %rd15, %globaltimer;\n"
    "  add.u64 %rd16, %rd2, 4096;\n"
    "  mov.u32 %r5, 0;\n"
    "L_p2_peer:\n"
    "  setp.ge.u32 %p1, %r5, %r3;\n"
    "  @%p1 bra L_p2_bar;\n"
    "  cvt.u64.u32 %rd17, %r5;\n"
    "  shl.b64 %rd17, %rd17, 6;\n"
    "  add.u64 %rd17, %rd17, 4160;\n"
    "  add.u64 %rd17, %rd2, %rd17;\n"
    "L_p2_spin:\n"
    "  ld.acquire.sys.global.u64 %rd18, [%rd17];\n"
    "  setp.ge.u64 %p3, %rd18, %rd10;\n"
    "  @%p3 bra L_p2_next;\n"
    "  ld.acquire.sys.global.u32 %r7, [%rd16];\n"
    "  setp.ne.u32 %p4, %r7, 0;\n"
    "  @%p4 bra L_p2_ab;\n"
    "  setp.eq.u64 %p5, %rd7, 0;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u64 %rd19, %globaltimer;\n"
    "  sub.u64 %rd20, %rd19, %rd15;\n"
    "  setp.lt.u64 %p5, %rd20, %rd7;\n"
    "  @%p5 bra L_p2_slp;\n"
    "  mov.u32 %r8, 1;\n"
    "  st.release.sys.global.u32 [%rd16], %r8;\n"
    "L_p2_ab:\n"
    "  mov.u32 %r8, 1;\n"
    "  add.u64 %rd16, %rd4, 264;\n"
    "  st.release.gpu.global.u32 [%rd16], %r8;\n"
    "  st.shared.u32 [s_abort], %r8;\n"
    "  bra L_p2_bar;\n"
    "L_p2_slp:\n"
    "  nanosleep.u32 64;\n"
    "  bra L_p2_spin;\n"
    "L_p2_next:\n"
    "  add.u32 %r5, %r5, 1;\n"
    "  bra L_p2_peer;\n"
    "L_p2_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r7, [s_abort];\n"
    "  setp.ne.u32 %p0, %r7, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    /* Phase 3: Fused deterministic rank 0..W-1 BF16-rounded AllReduce + optional Residual + RMSNorm */
    "  setp.ne.u64 %p7, %rd25, 0;\n" /* has_res */
    "  setp.le.u64 %p8, %rd6, 8192;\n" /* use_smem */
    "  cvt.u64.u32 %rd24, %r1;\n"
    "L_rn_row:\n"
    "  setp.ge.u64 %p0, %rd24, %rd5;\n"
    "  @%p0 bra L_rn_done;\n"
    "  mul.lo.u64 %rd29, %rd24, %rd28;\n"
    "  mov.f32 %ss, 0f00000000;\n"
    "  cvt.u64.u32 %rd18, %r0;\n"
    "L_rn_p1:\n"
    "  setp.ge.u64 %p1, %rd18, %rd27;\n"
    "  @%p1 bra L_rn_red;\n"
    "  shl.b64 %rd19, %rd18, 4;\n"
    "  add.u64 %rd19, %rd19, %rd29;\n"
    "  mov.u32 %r9, 0;\n"
    "L_rn_q:\n"
    "  setp.ge.u32 %p2, %r9, %r3;\n"
    "  @%p2 bra L_rn_qend;\n"
    "  setp.eq.u32 %p3, %r9, %r2;\n"
    "  @%p3 add.u64 %rd20, %rd0, %rd19;\n"
    "  @%p3 bra L_rn_qld;\n"
    "  cvt.u64.u32 %rd20, %r9;\n"
    "  shl.b64 %rd20, %rd20, 1;\n"
    "  add.u64 %rd20, %rd20, %rd11;\n"
    "  shl.b64 %rd20, %rd20, 20;\n"
    "  add.u64 %rd20, %rd3, %rd20;\n"
    "  add.u64 %rd20, %rd20, %rd19;\n"
    "L_rn_qld:\n"
    "  ld.global.v4.b32 {%w4, %w5, %w6, %w7}, [%rd20];\n"
    "  shl.b32 %r14, %w4, 16; mov.b32 %b0, %r14; and.b32 %r15, %w4, 0xffff0000; mov.b32 %b1, %r15;\n"
    "  shl.b32 %r14, %w5, 16; mov.b32 %b2, %r14; and.b32 %r15, %w5, 0xffff0000; mov.b32 %b3, %r15;\n"
    "  shl.b32 %r14, %w6, 16; mov.b32 %b4, %r14; and.b32 %r15, %w6, 0xffff0000; mov.b32 %b5, %r15;\n"
    "  shl.b32 %r14, %w7, 16; mov.b32 %b6, %r14; and.b32 %r15, %w7, 0xffff0000; mov.b32 %b7, %r15;\n"
    "  setp.eq.u32 %p4, %r9, 0;\n"
    "  @%p4 mov.f32 %a0, %b0; @%p4 mov.f32 %a1, %b1; @%p4 mov.f32 %a2, %b2; @%p4 mov.f32 %a3, %b3;\n"
    "  @%p4 mov.f32 %a4, %b4; @%p4 mov.f32 %a5, %b5; @%p4 mov.f32 %a6, %b6; @%p4 mov.f32 %a7, %b7;\n"
    "  @%p4 bra L_rn_qnxt;\n"
    "  add.f32 %a0, %a0, %b0; add.f32 %a1, %a1, %b1; add.f32 %a2, %a2, %b2; add.f32 %a3, %a3, %b3;\n"
    "  add.f32 %a4, %a4, %b4; add.f32 %a5, %a5, %b5; add.f32 %a6, %a6, %b6; add.f32 %a7, %a7, %b7;\n"
    "L_rn_qnxt:\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra L_rn_q;\n"
    /* Round reduced AllReduce sum to BF16 before adding residual so fused and fallback paths match bit-for-bit */
    "L_rn_qend:\n"
    "  cvt.rn.bf16x2.f32 %w0, %a1, %a0; cvt.rn.bf16x2.f32 %w1, %a3, %a2;\n"
    "  cvt.rn.bf16x2.f32 %w2, %a5, %a4; cvt.rn.bf16x2.f32 %w3, %a7, %a6;\n"
    "  shl.b32 %r14, %w0, 16; mov.b32 %a0, %r14; and.b32 %r15, %w0, 0xffff0000; mov.b32 %a1, %r15;\n"
    "  shl.b32 %r14, %w1, 16; mov.b32 %a2, %r14; and.b32 %r15, %w1, 0xffff0000; mov.b32 %a3, %r15;\n"
    "  shl.b32 %r14, %w2, 16; mov.b32 %a4, %r14; and.b32 %r15, %w2, 0xffff0000; mov.b32 %a5, %r15;\n"
    "  shl.b32 %r14, %w3, 16; mov.b32 %a6, %r14; and.b32 %r15, %w3, 0xffff0000; mov.b32 %a7, %r15;\n"
    "  @!%p7 bra L_rn_nores;\n"
    "  add.u64 %rd20, %rd25, %rd19;\n"
    "  ld.global.v4.b32 {%w4, %w5, %w6, %w7}, [%rd20];\n"
    "  shl.b32 %r14, %w4, 16; mov.b32 %b0, %r14; and.b32 %r15, %w4, 0xffff0000; mov.b32 %b1, %r15;\n"
    "  shl.b32 %r14, %w5, 16; mov.b32 %b2, %r14; and.b32 %r15, %w5, 0xffff0000; mov.b32 %b3, %r15;\n"
    "  shl.b32 %r14, %w6, 16; mov.b32 %b4, %r14; and.b32 %r15, %w6, 0xffff0000; mov.b32 %b5, %r15;\n"
    "  shl.b32 %r14, %w7, 16; mov.b32 %b6, %r14; and.b32 %r15, %w7, 0xffff0000; mov.b32 %b7, %r15;\n"
    "  add.f32 %a0, %a0, %b0; add.f32 %a1, %a1, %b1; add.f32 %a2, %a2, %b2; add.f32 %a3, %a3, %b3;\n"
    "  add.f32 %a4, %a4, %b4; add.f32 %a5, %a5, %b5; add.f32 %a6, %a6, %b6; add.f32 %a7, %a7, %b7;\n"
    "L_rn_nores:\n"
    "  fma.rn.f32 %ss, %a0, %a0, %ss; fma.rn.f32 %ss, %a1, %a1, %ss;\n"
    "  fma.rn.f32 %ss, %a2, %a2, %ss; fma.rn.f32 %ss, %a3, %a3, %ss;\n"
    "  fma.rn.f32 %ss, %a4, %a4, %ss; fma.rn.f32 %ss, %a5, %a5, %ss;\n"
    "  fma.rn.f32 %ss, %a6, %a6, %ss; fma.rn.f32 %ss, %a7, %a7, %ss;\n"
    "  @!%p8 bra L_rn_p1n;\n"
    "  cvt.u32.u64 %r16, %rd18;\n"
    "  shl.b32 %r16, %r16, 5;\n"
    "  mov.u32 %r17, s_row;\n"
    "  add.u32 %r16, %r16, %r17;\n"
    "  st.shared.v4.f32 [%r16], {%a0, %a1, %a2, %a3};\n"
    "  st.shared.v4.f32 [%r16+16], {%a4, %a5, %a6, %a7};\n"
    "L_rn_p1n:\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_rn_p1;\n"
    /* Intra-CTA 256-thread RMS reduction: warp butterfly -> s_warp[8] -> exact IEEE sqrt.rn + rcp.rn */
    "L_rn_red:\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 16, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 8, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 4, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 2, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 1, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  and.b32 %r14, %r0, 31;\n"
    "  shr.u32 %r15, %r0, 5;\n"
    "  setp.eq.u32 %p1, %r14, 0;\n"
    "  @!%p1 bra L_rn_wb;\n"
    "  shl.b32 %r16, %r15, 2;\n"
    "  mov.u32 %r17, s_warp;\n"
    "  add.u32 %r16, %r16, %r17;\n"
    "  st.shared.f32 [%r16], %ss;\n"
    "L_rn_wb:\n"
    "  bar.sync 0;\n"
    "  setp.ne.u32 %p1, %r0, 0;\n"
    "  @%p1 bra L_rn_ib;\n"
    "  mov.u32 %r17, s_warp;\n"
    "  ld.shared.f32 %ss, [%r17];\n"
    "  ld.shared.f32 %ft0, [%r17+4]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r17+8]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r17+12]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r17+16]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r17+20]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r17+24]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r17+28]; add.f32 %ss, %ss, %ft0;\n"
    "  cvt.rn.f32.u64 %ft0, %rd6;\n"
    "  div.rn.f32 %ss, %ss, %ft0;\n"
    "  add.f32 %ss, %ss, %eps;\n"
    "  sqrt.rn.f32 %ft0, %ss;\n"
    "  rcp.rn.f32 %inv, %ft0;\n"
    "  st.shared.f32 [s_inv], %inv;\n"
    "L_rn_ib:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32 %inv, [s_inv];\n"
    /* Pass 2: normalize * weight -> BF16 store (full FP32 re-read when cols > 8192) */
    "  cvt.u64.u32 %rd18, %r0;\n"
    "L_rn_p2:\n"
    "  setp.ge.u64 %p1, %rd18, %rd27;\n"
    "  @%p1 bra L_rn_rnxt;\n"
    "  shl.b64 %rd21, %rd18, 4;\n"
    "  add.u64 %rd19, %rd21, %rd29;\n"
    "  @!%p8 bra L_rn_recomp;\n"
    "  cvt.u32.u64 %r16, %rd18;\n"
    "  shl.b32 %r16, %r16, 5;\n"
    "  mov.u32 %r17, s_row;\n"
    "  add.u32 %r16, %r16, %r17;\n"
    "  ld.shared.v4.f32 {%a0, %a1, %a2, %a3}, [%r16];\n"
    "  ld.shared.v4.f32 {%a4, %a5, %a6, %a7}, [%r16+16];\n"
    "  bra L_rn_w;\n"
    "L_rn_recomp:\n"
    "  mov.u32 %r9, 0;\n"
    "L_rn_q2:\n"
    "  setp.ge.u32 %p2, %r9, %r3;\n"
    "  @%p2 bra L_rn_q2end;\n"
    "  setp.eq.u32 %p3, %r9, %r2;\n"
    "  @%p3 add.u64 %rd20, %rd0, %rd19;\n"
    "  @%p3 bra L_rn_q2ld;\n"
    "  cvt.u64.u32 %rd20, %r9;\n"
    "  shl.b64 %rd20, %rd20, 1;\n"
    "  add.u64 %rd20, %rd20, %rd11;\n"
    "  shl.b64 %rd20, %rd20, 20;\n"
    "  add.u64 %rd20, %rd3, %rd20;\n"
    "  add.u64 %rd20, %rd20, %rd19;\n"
    "L_rn_q2ld:\n"
    "  ld.global.v4.b32 {%w4, %w5, %w6, %w7}, [%rd20];\n"
    "  shl.b32 %r14, %w4, 16; mov.b32 %b0, %r14; and.b32 %r15, %w4, 0xffff0000; mov.b32 %b1, %r15;\n"
    "  shl.b32 %r14, %w5, 16; mov.b32 %b2, %r14; and.b32 %r15, %w5, 0xffff0000; mov.b32 %b3, %r15;\n"
    "  shl.b32 %r14, %w6, 16; mov.b32 %b4, %r14; and.b32 %r15, %w6, 0xffff0000; mov.b32 %b5, %r15;\n"
    "  shl.b32 %r14, %w7, 16; mov.b32 %b6, %r14; and.b32 %r15, %w7, 0xffff0000; mov.b32 %b7, %r15;\n"
    "  setp.eq.u32 %p4, %r9, 0;\n"
    "  @%p4 mov.f32 %a0, %b0; @%p4 mov.f32 %a1, %b1; @%p4 mov.f32 %a2, %b2; @%p4 mov.f32 %a3, %b3;\n"
    "  @%p4 mov.f32 %a4, %b4; @%p4 mov.f32 %a5, %b5; @%p4 mov.f32 %a6, %b6; @%p4 mov.f32 %a7, %b7;\n"
    "  @%p4 bra L_rn_q2nxt;\n"
    "  add.f32 %a0, %a0, %b0; add.f32 %a1, %a1, %b1; add.f32 %a2, %a2, %b2; add.f32 %a3, %a3, %b3;\n"
    "  add.f32 %a4, %a4, %b4; add.f32 %a5, %a5, %b5; add.f32 %a6, %a6, %b6; add.f32 %a7, %a7, %b7;\n"
    "L_rn_q2nxt:\n"
    "  add.u32 %r9, %r9, 1;\n"
    "  bra L_rn_q2;\n"
    "L_rn_q2end:\n"
    "  cvt.rn.bf16x2.f32 %w0, %a1, %a0; cvt.rn.bf16x2.f32 %w1, %a3, %a2;\n"
    "  cvt.rn.bf16x2.f32 %w2, %a5, %a4; cvt.rn.bf16x2.f32 %w3, %a7, %a6;\n"
    "  shl.b32 %r14, %w0, 16; mov.b32 %a0, %r14; and.b32 %r15, %w0, 0xffff0000; mov.b32 %a1, %r15;\n"
    "  shl.b32 %r14, %w1, 16; mov.b32 %a2, %r14; and.b32 %r15, %w1, 0xffff0000; mov.b32 %a3, %r15;\n"
    "  shl.b32 %r14, %w2, 16; mov.b32 %a4, %r14; and.b32 %r15, %w2, 0xffff0000; mov.b32 %a5, %r15;\n"
    "  shl.b32 %r14, %w3, 16; mov.b32 %a6, %r14; and.b32 %r15, %w3, 0xffff0000; mov.b32 %a7, %r15;\n"
    "  @!%p7 bra L_rn_w;\n"
    "  add.u64 %rd20, %rd25, %rd19;\n"
    "  ld.global.v4.b32 {%w4, %w5, %w6, %w7}, [%rd20];\n"
    "  shl.b32 %r14, %w4, 16; mov.b32 %b0, %r14; and.b32 %r15, %w4, 0xffff0000; mov.b32 %b1, %r15;\n"
    "  shl.b32 %r14, %w5, 16; mov.b32 %b2, %r14; and.b32 %r15, %w5, 0xffff0000; mov.b32 %b3, %r15;\n"
    "  shl.b32 %r14, %w6, 16; mov.b32 %b4, %r14; and.b32 %r15, %w6, 0xffff0000; mov.b32 %b5, %r15;\n"
    "  shl.b32 %r14, %w7, 16; mov.b32 %b6, %r14; and.b32 %r15, %w7, 0xffff0000; mov.b32 %b7, %r15;\n"
    "  add.f32 %a0, %a0, %b0; add.f32 %a1, %a1, %b1; add.f32 %a2, %a2, %b2; add.f32 %a3, %a3, %b3;\n"
    "  add.f32 %a4, %a4, %b4; add.f32 %a5, %a5, %b5; add.f32 %a6, %a6, %b6; add.f32 %a7, %a7, %b7;\n"
    "L_rn_w:\n"
    "  add.u64 %rd20, %rd26, %rd21;\n"
    "  ld.global.nc.v4.b32 {%w4, %w5, %w6, %w7}, [%rd20];\n"
    "  shl.b32 %r14, %w4, 16; mov.b32 %b0, %r14; and.b32 %r15, %w4, 0xffff0000; mov.b32 %b1, %r15;\n"
    "  shl.b32 %r14, %w5, 16; mov.b32 %b2, %r14; and.b32 %r15, %w5, 0xffff0000; mov.b32 %b3, %r15;\n"
    "  shl.b32 %r14, %w6, 16; mov.b32 %b4, %r14; and.b32 %r15, %w6, 0xffff0000; mov.b32 %b5, %r15;\n"
    "  shl.b32 %r14, %w7, 16; mov.b32 %b6, %r14; and.b32 %r15, %w7, 0xffff0000; mov.b32 %b7, %r15;\n"
    "  mul.f32 %a0, %a0, %inv; mul.f32 %a0, %a0, %b0; mul.f32 %a1, %a1, %inv; mul.f32 %a1, %a1, %b1;\n"
    "  mul.f32 %a2, %a2, %inv; mul.f32 %a2, %a2, %b2; mul.f32 %a3, %a3, %inv; mul.f32 %a3, %a3, %b3;\n"
    "  mul.f32 %a4, %a4, %inv; mul.f32 %a4, %a4, %b4; mul.f32 %a5, %a5, %inv; mul.f32 %a5, %a5, %b5;\n"
    "  mul.f32 %a6, %a6, %inv; mul.f32 %a6, %a6, %b6; mul.f32 %a7, %a7, %inv; mul.f32 %a7, %a7, %b7;\n"
    "  cvt.rn.bf16x2.f32 %w0, %a1, %a0; cvt.rn.bf16x2.f32 %w1, %a3, %a2;\n"
    "  cvt.rn.bf16x2.f32 %w2, %a5, %a4; cvt.rn.bf16x2.f32 %w3, %a7, %a6;\n"
    "  add.u64 %rd22, %rd1, %rd19;\n"
    "  st.global.v4.b32 [%rd22], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd18, %rd18, 256;\n"
    "  bra L_rn_p2;\n"
    "L_rn_rnxt:\n"
    "  bar.sync 0;\n"
    "  add.u64 %rd24, %rd24, %rd23;\n"
    "  bra L_rn_row;\n"
    /* Phase 4: Last-CTA rank-wide zc_seq advance & zc_rank_dn publish */
    "L_rn_done:\n"
    "  bar.sync 0;\n"
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  add.u64 %rd17, %rd4, 256;\n"
    "  shl.b64 %rd18, %rd11, 2;\n"
    "  add.u64 %rd17, %rd17, %rd18;\n"
    "  atom.acq_rel.gpu.global.add.u32 %r7, [%rd17], 1;\n"
    "  mov.u32 %r8, %nctaid.x;\n"
    "  sub.u32 %r8, %r8, 1;\n"
    "  setp.ne.u32 %p0, %r7, %r8;\n"
    "  @%p0 bra L_abort_ret;\n"
    "  st.global.u32 [%rd17], 0;\n"
    "  st.global.u64 [%rd4], %rd10;\n"
    "  cvt.u64.u32 %rd19, %r2;\n"
    "  shl.b64 %rd19, %rd19, 6;\n"
    "  add.u64 %rd19, %rd19, 20544;\n"
    "  add.u64 %rd19, %rd2, %rd19;\n"
    "  st.release.sys.global.u64 [%rd19], %rd10;\n"
    "L_abort_ret:\n"
    "  ret;\n"
    "}\n\n"

    /* Standalone single-GPU BF16 optional-Residual + RMSNorm fallback with GPU watchdog abort guard.
     * If p_abort != 0 and *p_abort != p_abort_exp, exits immediately without touching p_out.
     * Single-pass FP32 via s_row[32768] for cols <= 8192; full-FP32 2-pass re-read for cols > 8192. */
    ".visible .entry alien_dma_rmsnorm_bf16(\n"
    "  .param .u64 p_in,\n"
    "  .param .u64 p_res,\n"
    "  .param .u64 p_w,\n"
    "  .param .u64 p_out,\n"
    "  .param .u64 p_rows,\n"
    "  .param .u64 p_cols,\n"
    "  .param .f32 p_eps,\n"
    "  .param .u64 p_abort,\n"
    "  .param .u32 p_abort_exp\n"
    ") {\n"
    "  .shared .align 4 .f32 s_warp[8];\n"
    "  .shared .align 4 .f32 s_inv;\n"
    "  .shared .align 4 .u32 s_fb_ab;\n"
    "  .shared .align 16 .b8 s_row[32768];\n"
    "  .reg .pred %p<6>;\n"
    "  .reg .u32 %r<16>;\n"
    "  .reg .b32 %w<8>;\n"
    "  .reg .f32 %a<8>, %b<8>, %ss, %inv, %eps, %ft<4>;\n"
    "  .reg .u64 %rd<24>;\n"
    "  mov.u32 %r0, %tid.x;\n"
    "  ld.param.u64 %rd20, [p_abort];\n"
    "  ld.param.u32 %r14, [p_abort_exp];\n"
    "  setp.eq.u64 %p0, %rd20, 0;\n"
    "  @%p0 bra L_fb_go;\n"
    /* Sample host-mapped or GPU-local abort word ONCE per CTA (thread 0) and broadcast uniformly
     * via s_fb_ab so an asynchronous host abort can never split warps inside the reduction. */
    "  setp.ne.u32 %p0, %r0, 0;\n"
    "  @%p0 bra L_fb_ab_bar;\n"
    "  ld.acquire.sys.global.u32 %r15, [%rd20];\n"
    "  setp.ne.u32 %p1, %r15, %r14;\n"
    "  selp.u32 %r15, 1, 0, %p1;\n"
    "  st.shared.u32 [s_fb_ab], %r15;\n"
    "L_fb_ab_bar:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32 %r15, [s_fb_ab];\n"
    "  setp.ne.u32 %p0, %r15, 0;\n"
    "  @%p0 bra L_fb_done;\n"
    "L_fb_go:\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mov.u32 %r2, %nctaid.x;\n"
    "  ld.param.u64 %rd0, [p_in];\n"
    "  ld.param.u64 %rd1, [p_res];\n"
    "  ld.param.u64 %rd2, [p_w];\n"
    "  ld.param.u64 %rd3, [p_out];\n"
    "  ld.param.u64 %rd4, [p_rows];\n"
    "  ld.param.u64 %rd5, [p_cols];\n"
    "  ld.param.f32 %eps, [p_eps];\n"
    "  shr.b64 %rd6, %rd5, 3;\n"
    "  shl.b64 %rd7, %rd5, 1;\n"
    "  setp.ne.u64 %p4, %rd1, 0;\n"
    "  setp.le.u64 %p5, %rd5, 8192;\n"
    "  cvt.u64.u32 %rd8, %r1;\n"
    "  cvt.u64.u32 %rd9, %r2;\n"
    "L_fb_row:\n"
    "  setp.ge.u64 %p0, %rd8, %rd4;\n"
    "  @%p0 bra L_fb_done;\n"
    "  mul.lo.u64 %rd10, %rd8, %rd7;\n"
    "  mov.f32 %ss, 0f00000000;\n"
    "  cvt.u64.u32 %rd11, %r0;\n"
    "L_fb_p1:\n"
    "  setp.ge.u64 %p1, %rd11, %rd6;\n"
    "  @%p1 bra L_fb_red;\n"
    "  shl.b64 %rd12, %rd11, 4;\n"
    "  add.u64 %rd12, %rd12, %rd10;\n"
    "  add.u64 %rd13, %rd0, %rd12;\n"
    "  ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd13];\n"
    "  shl.b32 %r4, %w0, 16; mov.b32 %a0, %r4; and.b32 %r5, %w0, 0xffff0000; mov.b32 %a1, %r5;\n"
    "  shl.b32 %r4, %w1, 16; mov.b32 %a2, %r4; and.b32 %r5, %w1, 0xffff0000; mov.b32 %a3, %r5;\n"
    "  shl.b32 %r4, %w2, 16; mov.b32 %a4, %r4; and.b32 %r5, %w2, 0xffff0000; mov.b32 %a5, %r5;\n"
    "  shl.b32 %r4, %w3, 16; mov.b32 %a6, %r4; and.b32 %r5, %w3, 0xffff0000; mov.b32 %a7, %r5;\n"
    "  @!%p4 bra L_fb_nr;\n"
    "  add.u64 %rd13, %rd1, %rd12;\n"
    "  ld.global.v4.b32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r4, %w4, 16; mov.b32 %b0, %r4; and.b32 %r5, %w4, 0xffff0000; mov.b32 %b1, %r5;\n"
    "  shl.b32 %r4, %w5, 16; mov.b32 %b2, %r4; and.b32 %r5, %w5, 0xffff0000; mov.b32 %b3, %r5;\n"
    "  shl.b32 %r4, %w6, 16; mov.b32 %b4, %r4; and.b32 %r5, %w6, 0xffff0000; mov.b32 %b5, %r5;\n"
    "  shl.b32 %r4, %w7, 16; mov.b32 %b6, %r4; and.b32 %r5, %w7, 0xffff0000; mov.b32 %b7, %r5;\n"
    "  add.f32 %a0, %a0, %b0; add.f32 %a1, %a1, %b1; add.f32 %a2, %a2, %b2; add.f32 %a3, %a3, %b3;\n"
    "  add.f32 %a4, %a4, %b4; add.f32 %a5, %a5, %b5; add.f32 %a6, %a6, %b6; add.f32 %a7, %a7, %b7;\n"
    "L_fb_nr:\n"
    "  fma.rn.f32 %ss, %a0, %a0, %ss; fma.rn.f32 %ss, %a1, %a1, %ss;\n"
    "  fma.rn.f32 %ss, %a2, %a2, %ss; fma.rn.f32 %ss, %a3, %a3, %ss;\n"
    "  fma.rn.f32 %ss, %a4, %a4, %ss; fma.rn.f32 %ss, %a5, %a5, %ss;\n"
    "  fma.rn.f32 %ss, %a6, %a6, %ss; fma.rn.f32 %ss, %a7, %a7, %ss;\n"
    "  @!%p5 bra L_fb_p1n;\n"
    "  cvt.u32.u64 %r6, %rd11; shl.b32 %r6, %r6, 5; mov.u32 %r7, s_row; add.u32 %r6, %r6, %r7;\n"
    "  st.shared.v4.f32 [%r6], {%a0, %a1, %a2, %a3}; st.shared.v4.f32 [%r6+16], {%a4, %a5, %a6, %a7};\n"
    "L_fb_p1n:\n"
    "  add.u64 %rd11, %rd11, 256; bra L_fb_p1;\n"
    "L_fb_red:\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 16, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 8, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 4, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 2, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  shfl.sync.bfly.b32 %ft0, %ss, 1, 31, 0xffffffff; add.f32 %ss, %ss, %ft0;\n"
    "  and.b32 %r4, %r0, 31; shr.u32 %r5, %r0, 5; setp.eq.u32 %p1, %r4, 0; @!%p1 bra L_fb_wb;\n"
    "  shl.b32 %r6, %r5, 2; mov.u32 %r7, s_warp; add.u32 %r6, %r6, %r7; st.shared.f32 [%r6], %ss;\n"
    "L_fb_wb:\n"
    "  bar.sync 0; setp.ne.u32 %p1, %r0, 0; @%p1 bra L_fb_ib;\n"
    "  mov.u32 %r7, s_warp; ld.shared.f32 %ss, [%r7];\n"
    "  ld.shared.f32 %ft0, [%r7+4]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r7+8]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r7+12]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r7+16]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r7+20]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r7+24]; add.f32 %ss, %ss, %ft0;\n"
    "  ld.shared.f32 %ft0, [%r7+28]; add.f32 %ss, %ss, %ft0;\n"
    "  cvt.rn.f32.u64 %ft0, %rd5; div.rn.f32 %ss, %ss, %ft0; add.f32 %ss, %ss, %eps;\n"
    "  sqrt.rn.f32 %ft0, %ss; rcp.rn.f32 %inv, %ft0;\n"
    "  st.shared.f32 [s_inv], %inv;\n"
    "L_fb_ib:\n"
    "  bar.sync 0; ld.shared.f32 %inv, [s_inv];\n"
    "  cvt.u64.u32 %rd11, %r0;\n"
    "L_fb_p2:\n"
    "  setp.ge.u64 %p1, %rd11, %rd6; @%p1 bra L_fb_rnxt;\n"
    "  shl.b64 %rd15, %rd11, 4; add.u64 %rd12, %rd15, %rd10;\n"
    "  @!%p5 bra L_fb_ldin;\n"
    "  cvt.u32.u64 %r6, %rd11; shl.b32 %r6, %r6, 5; mov.u32 %r7, s_row; add.u32 %r6, %r6, %r7;\n"
    "  ld.shared.v4.f32 {%a0, %a1, %a2, %a3}, [%r6]; ld.shared.v4.f32 {%a4, %a5, %a6, %a7}, [%r6+16];\n"
    "  bra L_fb_w;\n"
    "L_fb_ldin:\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.v4.b32 {%w0, %w1, %w2, %w3}, [%rd13];\n"
    "  shl.b32 %r4, %w0, 16; mov.b32 %a0, %r4; and.b32 %r5, %w0, 0xffff0000; mov.b32 %a1, %r5;\n"
    "  shl.b32 %r4, %w1, 16; mov.b32 %a2, %r4; and.b32 %r5, %w1, 0xffff0000; mov.b32 %a3, %r5;\n"
    "  shl.b32 %r4, %w2, 16; mov.b32 %a4, %r4; and.b32 %r5, %w2, 0xffff0000; mov.b32 %a5, %r5;\n"
    "  shl.b32 %r4, %w3, 16; mov.b32 %a6, %r4; and.b32 %r5, %w3, 0xffff0000; mov.b32 %a7, %r5;\n"
    "  @!%p4 bra L_fb_w;\n"
    "  add.u64 %rd13, %rd1, %rd12; ld.global.v4.b32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r4, %w4, 16; mov.b32 %b0, %r4; and.b32 %r5, %w4, 0xffff0000; mov.b32 %b1, %r5;\n"
    "  shl.b32 %r4, %w5, 16; mov.b32 %b2, %r4; and.b32 %r5, %w5, 0xffff0000; mov.b32 %b3, %r5;\n"
    "  shl.b32 %r4, %w6, 16; mov.b32 %b4, %r4; and.b32 %r5, %w6, 0xffff0000; mov.b32 %b5, %r5;\n"
    "  shl.b32 %r4, %w7, 16; mov.b32 %b6, %r4; and.b32 %r5, %w7, 0xffff0000; mov.b32 %b7, %r5;\n"
    "  add.f32 %a0, %a0, %b0; add.f32 %a1, %a1, %b1; add.f32 %a2, %a2, %b2; add.f32 %a3, %a3, %b3;\n"
    "  add.f32 %a4, %a4, %b4; add.f32 %a5, %a5, %b5; add.f32 %a6, %a6, %b6; add.f32 %a7, %a7, %b7;\n"
    "L_fb_w:\n"
    "  add.u64 %rd13, %rd2, %rd15; ld.global.nc.v4.b32 {%w4, %w5, %w6, %w7}, [%rd13];\n"
    "  shl.b32 %r4, %w4, 16; mov.b32 %b0, %r4; and.b32 %r5, %w4, 0xffff0000; mov.b32 %b1, %r5;\n"
    "  shl.b32 %r4, %w5, 16; mov.b32 %b2, %r4; and.b32 %r5, %w5, 0xffff0000; mov.b32 %b3, %r5;\n"
    "  shl.b32 %r4, %w6, 16; mov.b32 %b4, %r4; and.b32 %r5, %w6, 0xffff0000; mov.b32 %b5, %r5;\n"
    "  shl.b32 %r4, %w7, 16; mov.b32 %b6, %r4; and.b32 %r5, %w7, 0xffff0000; mov.b32 %b7, %r5;\n"
    "  mul.f32 %a0, %a0, %inv; mul.f32 %a0, %a0, %b0; mul.f32 %a1, %a1, %inv; mul.f32 %a1, %a1, %b1;\n"
    "  mul.f32 %a2, %a2, %inv; mul.f32 %a2, %a2, %b2; mul.f32 %a3, %a3, %inv; mul.f32 %a3, %a3, %b3;\n"
    "  mul.f32 %a4, %a4, %inv; mul.f32 %a4, %a4, %b4; mul.f32 %a5, %a5, %inv; mul.f32 %a5, %a5, %b5;\n"
    "  mul.f32 %a6, %a6, %inv; mul.f32 %a6, %a6, %b6; mul.f32 %a7, %a7, %inv; mul.f32 %a7, %a7, %b7;\n"
    "  cvt.rn.bf16x2.f32 %w0, %a1, %a0; cvt.rn.bf16x2.f32 %w1, %a3, %a2;\n"
    "  cvt.rn.bf16x2.f32 %w2, %a5, %a4; cvt.rn.bf16x2.f32 %w3, %a7, %a6;\n"
    "  add.u64 %rd14, %rd3, %rd12; st.global.v4.b32 [%rd14], {%w0, %w1, %w2, %w3};\n"
    "  add.u64 %rd11, %rd11, 256; bra L_fb_p2;\n"
    "L_fb_rnxt:\n"
    "  bar.sync 0; add.u64 %rd8, %rd8, %rd9; bra L_fb_row;\n"
    "L_fb_done:\n"
    "  ret;\n"
    "}\n";

static int rt_dma_hex_val(char ch) {
    if (ch >= '0' && ch <= '9') return ch - '0';
    if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
    if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
    return -1;
}

/* Parses /proc/sys/kernel/random/boot_id into 128 raw bits (fail-closed: returns false on read/parse error or all-zero). */
static bool rt_dma_cap_read_boot_id(uint64_t *lo_out, uint64_t *hi_out) {
    *lo_out = 0ull;
    *hi_out = 0ull;
    int fd = open("/proc/sys/kernel/random/boot_id", O_RDONLY);
    if (fd < 0) return false;
    char buf[64];
    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);
    if (n <= 0) return false;
    buf[n] = '\0';
    uint8_t raw[16];
    int nib = 0;
    for (ssize_t i = 0; i < n && nib < 32; ++i) {
        if (buf[i] == '-' || buf[i] == '\n' || buf[i] == '\r' || buf[i] == ' ') continue;
        int v = rt_dma_hex_val(buf[i]);
        if (v < 0) return false;
        if ((nib & 1) == 0) raw[nib >> 1] = (uint8_t)(v << 4);
        else raw[nib >> 1] |= (uint8_t)v;
        nib++;
    }
    if (nib != 32) return false;
    uint64_t lo = 0ull, hi = 0ull;
    memcpy(&lo, raw, 8);
    memcpy(&hi, raw + 8, 8);
    if (lo == 0ull && hi == 0ull) return false;
    *lo_out = lo;
    *hi_out = hi;
    return true;
}

static bool rt_dma_cap_check_poison(RtState *st, int pg_id_or_all, char *errcode, char *errbuf, size_t errsz) {
    int lo = (pg_id_or_all >= 0) ? pg_id_or_all : 0;
    int hi = (pg_id_or_all >= 0) ? (pg_id_or_all + 1) : RT_MAX_DIST_GROUPS;
    if (lo < 0) lo = 0;
    if (hi > RT_MAX_DIST_GROUPS) hi = RT_MAX_DIST_GROUPS;
    for (int i = lo; i < hi; ++i) {
        RtDmaCap *c = &g_dma_cap[i];
        if (c->state != RT_DMA_READY || !c->map || (c->st && st && c->st != st)) continue;
        if (__atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) != 0u) {
            if (g_dist_groups[i].active && !rt_dist_group_foreign(i)) {
                rt_nccl_abort_comm(&g_dist_groups[i]);
            }
            if (errcode) strcpy(errcode, "ERR_DIST_TIMEOUT");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "SHM DMA cap collective timed out or aborted on pg %d (peer absent or stalled)", i);
            }
            return false;
        }
    }
    return true;
}

static bool rt_dma_cap_sync(RtState *st, int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return true;
    RtDmaCap *c = &g_dma_cap[pg_id];
    if (c->state != RT_DMA_READY || (c->st && st && c->st != st)) return true;
    bool ok = true;
    RtState *s = c->st ? c->st : st;
    /* Synchronize active stream, ev_done (any prior stream), and DMA side streams FIRST, then inspect abort_flag. */
    if (s && s->is_cuda && s->cu.loaded && !s->poisoned && s->cu.cuStreamSynchronize) {
        if (!s->cu.is_capturing && c->has_ev_done && c->ev_done && s->cu.cuEventSynchronize &&
            s->cu.cuEventSynchronize(c->ev_done) != CUDA_SUCCESS) {
            s->poisoned = true;
            ok = false;
        }
        if (!s->cu.is_capturing && s->cu.stream && s->cu.cuStreamSynchronize(s->cu.stream) != CUDA_SUCCESS) {
            s->poisoned = true;
            ok = false;
        }
        if (c->s_up && s->cu.cuStreamSynchronize(c->s_up) != CUDA_SUCCESS) { s->poisoned = true; ok = false; }
        if (c->s_dn && s->cu.cuStreamSynchronize(c->s_dn) != CUDA_SUCCESS) { s->poisoned = true; ok = false; }
    }
    if (c->map && __atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) != 0u) {
        if (g_dist_groups[pg_id].active && !rt_dist_group_foreign(pg_id)) {
            rt_nccl_abort_comm(&g_dist_groups[pg_id]);
        }
        ok = false;
    }
    return ok;
}

static void rt_dma_cap_graph_clear_cap(RtState *st) {
    for (int pg_id = 0; pg_id < RT_MAX_DIST_GROUPS; ++pg_id) {
        if (!st || !g_dma_cap[pg_id].st || g_dma_cap[pg_id].st == st) {
            g_dma_cap[pg_id].cap_has_prev = false;
        }
    }
}

static void rt_dma_cap_graph_release(RtState *st, int slot) {
    if (st && slot > 0 && slot < RT_MAX_CGRAPHS) {
        st->cgraphs[slot].dma_pg_mask = 0u;
        memset(st->cgraphs[slot].dma_gen, 0, sizeof(st->cgraphs[slot].dma_gen));
    }
}

static void rt_dma_cap_graph_note(RtState *st, int pg_id, uint64_t dma_gen) {
    if (!st || !st->cu.is_capturing || dma_gen == 0u) return;
    int slot = st->cu.capturing_gid;
    if (slot <= 0 || slot >= RT_MAX_CGRAPHS || pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return;
    st->cgraphs[slot].dma_gen[pg_id] = dma_gen;
    st->cgraphs[slot].dma_pg_mask |= (1u << pg_id);
}

static bool rt_dma_cap_graph_validate(RtState *st, int slot, char *errcode, char *errbuf, size_t errsz) {
    if (!st || slot <= 0 || slot >= RT_MAX_CGRAPHS) return true;
    const RtCudaGraph *g = &st->cgraphs[slot];
    uint32_t mask = g->dma_pg_mask;
    if (mask == 0u) return true;
    for (int pg_id = 0; pg_id < RT_MAX_DIST_GROUPS; ++pg_id) {
        if ((mask & (1u << pg_id)) == 0u) continue;
        RtDmaCap *c = &g_dma_cap[pg_id];
        if (c->state != RT_DMA_READY || c->dma_gen == 0u || c->dma_gen != g->dma_gen[pg_id] ||
            !c->map || (c->st && c->st != st) || !g_dist_groups[pg_id].active ||
            g_dist_groups[pg_id].aborted || rt_dist_group_foreign(pg_id)) {
            if (errcode) strcpy(errcode, "ERR_DIST_INVALID");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz,
                         "stale CUDA Graph replay rejected: SHM DMA channel for pg %d was destroyed or recreated",
                         pg_id);
            }
            return false;
        }
        if (__atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) != 0u) {
            rt_nccl_abort_comm(&g_dist_groups[pg_id]);
            if (errcode) strcpy(errcode, "ERR_DIST_TIMEOUT");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz,
                         "SHM DMA cap channel for pg %d timed out or aborted on prior collective", pg_id);
            }
            return false;
        }
    }
    return true;
}

static bool rt_dma_cap_graph_wait_ev(RtState *st, int slot, CUstream stream,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (!st || st->cu.is_capturing || slot <= 0 || slot >= RT_MAX_CGRAPHS) return true;
    uint32_t mask = st->cgraphs[slot].dma_pg_mask;
    if (mask == 0u) return true;
    for (int pg_id = 0; pg_id < RT_MAX_DIST_GROUPS; ++pg_id) {
        if ((mask & (1u << pg_id)) == 0u) continue;
        RtDmaCap *c = &g_dma_cap[pg_id];
        if (c->state == RT_DMA_READY && c->has_ev_done && c->ev_done) {
            if (!st->cu.cuStreamWaitEvent || st->cu.cuStreamWaitEvent(stream, c->ev_done, 0u) != CUDA_SUCCESS) {
                if (errcode) strcpy(errcode, "ERR_CUDA");
                if (errbuf && errsz > 0) {
                    snprintf(errbuf, errsz, "SHM DMA ev_done stream wait failed on pg %d", pg_id);
                }
                return false;
            }
        }
    }
    return true;
}

static bool rt_dma_cap_graph_post_launch(RtState *st, int slot, CUstream stream,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (!st || st->cu.is_capturing || slot <= 0 || slot >= RT_MAX_CGRAPHS) return true;
    uint32_t mask = st->cgraphs[slot].dma_pg_mask;
    if (mask == 0u) return true;
    for (int pg_id = 0; pg_id < RT_MAX_DIST_GROUPS; ++pg_id) {
        if ((mask & (1u << pg_id)) == 0u) continue;
        RtDmaCap *c = &g_dma_cap[pg_id];
        if (c->state == RT_DMA_READY && c->ev_done) {
            if (!st->cu.cuEventRecord || st->cu.cuEventRecord(c->ev_done, stream) != CUDA_SUCCESS) {
                st->poisoned = true;
                if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
                if (errbuf && errsz > 0) {
                    snprintf(errbuf, errsz, "SHM DMA ev_done event record failed on pg %d", pg_id);
                }
                return false;
            }
            c->has_ev_done = true;
        }
    }
    return true;
}

static void rt_dma_cap_free(RtState *st, int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return;
    RtDmaCap *c = &g_dma_cap[pg_id];
    if (c->state == RT_DMA_NONE && !c->tried && !c->map && !c->dev_stage && !c->mod) return;
    RtState *s = c->st ? c->st : st;
    if (c->map) {
        __atomic_store_n(&rt_dma_cap_ctl(c)->abort_flag, 1u, __ATOMIC_RELEASE);
    }
    bool cap_blocked = s && (s->cu.is_capturing || s->cu.capture_stuck);
    bool cuda_ok = s && s->is_cuda && s->cu.loaded && !s->poisoned && !cap_blocked;
    if (cuda_ok) {
        if (c->has_ev_done && c->ev_done && s->cu.cuEventSynchronize) {
            (void)s->cu.cuEventSynchronize(c->ev_done);
        }
        if (c->s_up) { (void)s->cu.cuStreamSynchronize(c->s_up); (void)s->cu.cuStreamDestroy_v2(c->s_up); }
        if (c->s_dn) { (void)s->cu.cuStreamSynchronize(c->s_dn); (void)s->cu.cuStreamDestroy_v2(c->s_dn); }
        if (c->ev_fork && s->cu.cuEventDestroy_v2) (void)s->cu.cuEventDestroy_v2(c->ev_fork);
        if (c->ev_up && s->cu.cuEventDestroy_v2) (void)s->cu.cuEventDestroy_v2(c->ev_up);
        if (c->ev_dn && s->cu.cuEventDestroy_v2) (void)s->cu.cuEventDestroy_v2(c->ev_dn);
        if (c->ev_done && s->cu.cuEventDestroy_v2) (void)s->cu.cuEventDestroy_v2(c->ev_done);
        if (c->ev_cap_order && s->cu.cuEventDestroy_v2) (void)s->cu.cuEventDestroy_v2(c->ev_cap_order);
        if (c->dev_stage && s->cu.cuMemFree_v2) (void)s->cu.cuMemFree_v2(c->dev_stage);
        if (c->dev_seq && s->cu.cuMemFree_v2) (void)s->cu.cuMemFree_v2(c->dev_seq);
        if (c->mod && s->cu.cuModuleUnload) (void)s->cu.cuModuleUnload(c->mod);
    } else if (cap_blocked && c->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)c->mod);
    }
    if (cuda_ok && c->reg && g_osg.cuMemHostUnregister) (void)g_osg.cuMemHostUnregister(c->map);
    /* Keep still-CUDA-registered host mappings mapped under stuck capture to avoid GPU DMA page faults. */
    if (c->map && (!c->reg || !cap_blocked)) munmap(c->map, c->bytes);
    if (c->linked) shm_unlink(c->shm_name);
    memset(c, 0, sizeof(*c));
}

static bool rt_dma_cap_allgather_rec(RtState *st, RtDistGroup *pg, CUdeviceptr scratch, void *stage,
                                     const RtDmaCapRec *rec, char *errcode, char *errbuf, size_t errsz) {
    uint8_t *h = (uint8_t *)stage;
    size_t W = (size_t)pg->world_size;
    memcpy(h, rec, RT_DMA_REC_BYTES);
    CUstream s = st->cu.stream;
    rt_nccl_mark_launch(st);
    if (st->cu.cuMemcpyHtoDAsync_v2(scratch, h, RT_DMA_REC_BYTES, s) != CUDA_SUCCESS ||
        g_nccl.ncclAllGather((const void *)(uintptr_t)scratch,
                             (void *)(uintptr_t)(scratch + RT_DMA_REC_BYTES),
                             RT_DMA_REC_BYTES, ncclUint8, pg->nccl_comm, s) != ncclSuccess ||
        st->cu.cuMemcpyDtoHAsync_v2(h + RT_DMA_REC_BYTES * (W + 1), scratch + RT_DMA_REC_BYTES,
                                    RT_DMA_REC_BYTES * W, s) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "SHM DMA cap setup all-gather failed");
        return false;
    }
    return rt_nccl_wait(st, pg, "SHM DMA cap setup", errcode, errbuf, errsz);
}

static bool rt_dma_cap_recs_ok(const void *stage, int W, uint32_t magic, uint32_t phase) {
    const RtDmaCapRec *all = (const RtDmaCapRec *)((const uint8_t *)stage + RT_DMA_REC_BYTES * (size_t)(W + 1));
    for (int j = 0; j < W; ++j) {
        if (all[j].magic != magic || all[j].rank != j || all[j].phase != phase || !all[j].ok) return false;
    }
    return true;
}

static bool rt_dma_cap_setup(RtState *st, RtDistGroup *pg, RtDmaCap *c,
                             char *errcode, char *errbuf, size_t errsz) {
    rt_hr_resolve(st);
    uint64_t close_gen = g_dist_close_gen[pg->pg_id];
    /* Collective-only precheck: every rank in a live multi-GPU NCCL group enters Phase 1 together. */
    if (!st || !pg || pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W ||
        !pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded || st->cu.is_mock ||
        !st->cu.cuMemAlloc_v2 || !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemcpyDtoHAsync_v2) {
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return true;
    }

    if (c->map || c->state != RT_DMA_NONE) rt_dma_cap_free(c->st ? c->st : st, pg->pg_id);
    c->st = st;
    c->W = pg->world_size;
    c->rank = pg->rank;
    c->node = rt_hr_numa_node(st);
    c->gen = close_gen;
    c->state = RT_DMA_FAILED;
    c->tried = true;
    c->bytes = rt_dma_cap_total_bytes(c->W);

    /* Gather all rank-local eligibility & geometry parameters (never return before Phase 1 AllGather!). */
    const char *cap_env = getenv("ALIEN_ML_SHM_DMA_CAP");
    bool cap_off = (cap_env && strcmp(cap_env, "0") == 0);
    const char *mc_env = getenv("CUDA_DEVICE_MAX_CONNECTIONS");
    bool single_hw_q = (mc_env && *mc_env && atoi(mc_env) <= 1);
    const char *force_dma = getenv("ALIEN_ML_SHM_DMA_FORCE");
    bool force = (force_dma && strcmp(force_dma, "1") == 0);

    uint64_t cfg_chunk_kb = 0u; /* 0 = auto heuristic */
    bool chunk_ok = true;
    const char *env_kb = getenv("ALIEN_ML_SHM_DMA_CHUNK_KB");
    if (env_kb && *env_kb) {
        char *end = NULL;
        errno = 0;
        long long kb = strtoll(env_kb, &end, 10);
        if (errno == 0 && end != env_kb && *end == '\0' && kb > 0 && kb <= (long long)(RT_DMA_CAP_CHUNK >> 10)) {
            cfg_chunk_kb = (uint64_t)kb;
        } else {
            chunk_ok = false;
        }
    }

    uint32_t cfg_zc_ctas = RT_DMA_ZC_MAX_CTAS;
    bool ctas_ok = true;
    const char *env_c = getenv("ALIEN_ML_SHM_DMA_ZC_CTAS");
    if (env_c && *env_c) {
        char *end = NULL;
        errno = 0;
        long v = strtol(env_c, &end, 10);
        if (errno == 0 && end != env_c && *end == '\0' && v >= 1 && v <= (long)RT_DMA_ZC_MAX_CTAS) {
            cfg_zc_ctas = (uint32_t)v;
        } else {
            ctas_ok = false;
        }
    }

    uint64_t cfg_min_b = UINT64_MAX; /* UINT64_MAX = default heuristic */
    bool min_ok = true;
    const char *env_min = getenv("ALIEN_ML_SHM_DMA_MIN_BYTES");
    if (env_min && *env_min) {
        char *end = NULL;
        errno = 0;
        unsigned long long v = strtoull(env_min, &end, 10);
        if (errno == 0 && end != env_min && *end == '\0' && v < (unsigned long long)UINT64_MAX) {
            cfg_min_b = (uint64_t)v;
        } else {
            min_ok = false;
        }
    }

    int sm_maj = 0, pci_dom = -1, pci_bus = -1, pci_dev = -1;
    bool sm_ok = (st->cu.cuDeviceGetAttribute &&
                  st->cu.cuDeviceGetAttribute(&sm_maj, 75, st->cu.dev) == CUDA_SUCCESS && sm_maj >= 8 &&
                  st->cu.cuDeviceGetAttribute(&pci_bus, 33, st->cu.dev) == CUDA_SUCCESS &&
                  st->cu.cuDeviceGetAttribute(&pci_dev, 34, st->cu.dev) == CUDA_SUCCESS &&
                  st->cu.cuDeviceGetAttribute(&pci_dom, 50, st->cu.dev) == CUDA_SUCCESS &&
                  pci_dom >= 0 && pci_bus >= 0 && pci_dev >= 0);
    uint64_t pci_bdf = sm_ok
        ? ((((uint64_t)(uint32_t)pci_dom) << 32) | (((uint64_t)(uint32_t)pci_bus) << 16) | (uint64_t)(uint32_t)pci_dev | (1ull << 63))
        : 0ull;

    typedef struct { uint8_t bytes[16]; } RtCuUuid;
    typedef CUresult (*FnDevUuid)(RtCuUuid *, CUdevice);
    FnDevUuid fn_uuid = NULL;
    if (st->cu.dl_handle) {
        fn_uuid = (FnDevUuid)dlsym(st->cu.dl_handle, "cuDeviceGetUuid_v2");
        if (!fn_uuid) fn_uuid = (FnDevUuid)dlsym(st->cu.dl_handle, "cuDeviceGetUuid");
    }
    uint64_t uuid_lo = 0ull, uuid_hi = 0ull;
    bool uuid_ok = false;
    if (fn_uuid) {
        RtCuUuid u;
        memset(&u, 0, sizeof(u));
        if (fn_uuid(&u, st->cu.dev) == CUDA_SUCCESS) {
            memcpy(&uuid_lo, u.bytes, 8);
            memcpy(&uuid_hi, u.bytes + 8, 8);
            uuid_ok = (uuid_lo != 0ull || uuid_hi != 0ull);
        }
    }

    uint64_t boot_lo = 0ull, boot_hi = 0ull;
    bool boot_ok = rt_dma_cap_read_boot_id(&boot_lo, &boot_hi);

    bool syms_ok = (st->cu.dl_handle != NULL &&
                    g_osg.cuMemHostRegister && g_osg.cuMemHostUnregister && g_osg.cuMemHostGetDevicePointer &&
                    st->cu.cuEventCreate && st->cu.cuEventRecord && st->cu.cuEventDestroy_v2 &&
                    st->cu.cuEventSynchronize && st->cu.cuStreamWaitEvent && st->cu.cuStreamCreate &&
                    st->cu.cuStreamDestroy_v2 && st->cu.cuMemcpyDtoDAsync_v2 &&
                    st->cu.cuModuleLoadDataEx && st->cu.cuModuleGetFunction && st->cu.cuModuleUnload &&
                    st->cu.cuLaunchKernel && st->cu.cuMemsetD32Async);
    bool eligible_local = (!cap_off && !single_hw_q && sm_ok && syms_ok && uuid_ok && boot_ok &&
                           chunk_ok && ctas_ok && min_ok);

    size_t W = (size_t)c->W;
    CUdeviceptr scratch = 0;
    void *stage = calloc(2u * (W + 1), RT_DMA_REC_BYTES);
    if (!stage || st->cu.cuMemAlloc_v2(&scratch, RT_DMA_REC_BYTES * (W + 1)) != CUDA_SUCCESS) {
        if (scratch) (void)st->cu.cuMemFree_v2(scratch);
        free(stage);
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "SHM DMA cap setup staging alloc failed");
        rt_dma_cap_free(st, pg->pg_id);
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return false;
    }

    RtDmaCapRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.magic = RT_DMA_CAP_MAGIC;
    rec.rank = pg->rank;
    rec.phase = 1;
    rec.eligible_local = eligible_local ? 1u : 0u;
    rec.force_local = force ? 1u : 0u;
    rec.zc_ctas = cfg_zc_ctas;
    rec.boot_id_lo = boot_lo;
    rec.boot_id_hi = boot_hi;
    rec.gpu_uuid_lo = uuid_lo;
    rec.gpu_uuid_hi = uuid_hi;
    rec.pci_bdf = pci_bdf;
    rec.chunk_kb = cfg_chunk_kb;
    rec.min_bytes = cfg_min_b;
    if (pg->rank == 0 && eligible_local) {
        static _Atomic uint32_t cap_ctr = 0;
        uint32_t cap_id = atomic_fetch_add_explicit(&cap_ctr, 1u, memory_order_relaxed) + 1u;
        snprintf(c->shm_name, sizeof(c->shm_name), "/alien-dmacap-%d-%d-%" PRIu64 "-%u",
                 (int)getpid(), pg->pg_id, c->gen, cap_id);
        rec.ok = rt_dma_shm_create_sized(c->shm_name, c->bytes, RT_DMA_CAP_CTL_BYTES, &c->linked) ? 1u : 0u;
        snprintf(rec.shm_name, sizeof(rec.shm_name), "%s", c->shm_name);
    } else {
        rec.ok = eligible_local ? 1u : 0u;
    }
    if (!rt_dma_cap_allgather_rec(st, pg, scratch, stage, &rec, errcode, errbuf, errsz)) {
        (void)st->cu.cuMemFree_v2(scratch);
        free(stage);
        rt_dma_cap_free(st, pg->pg_id);
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return false;
    }

    const RtDmaCapRec *all = (const RtDmaCapRec *)((const uint8_t *)stage + RT_DMA_REC_BYTES * (W + 1));
    bool ok1 = rt_dma_cap_recs_ok(stage, c->W, RT_DMA_CAP_MAGIC, 1);
    /* Fail-closed collective negotiation: boot_id non-zero & identical, every rank eligible,
     * identical geometry (chunk_kb, zc_ctas, min_bytes, force_local), and pairwise distinct physical GPUs (UUID + PCI BDF). */
    if (ok1 && (all[0].boot_id_lo == 0ull && all[0].boot_id_hi == 0ull)) ok1 = false;
    for (int p = 0; ok1 && p < c->W; ++p) {
        if (all[p].eligible_local != 1u ||
            all[p].boot_id_lo != all[0].boot_id_lo || all[p].boot_id_hi != all[0].boot_id_hi ||
            all[p].chunk_kb != all[0].chunk_kb || all[p].zc_ctas != all[0].zc_ctas ||
            all[p].min_bytes != all[0].min_bytes || all[p].force_local != all[0].force_local ||
            all[p].pci_bdf == 0ull ||
            (all[p].gpu_uuid_lo == 0ull && all[p].gpu_uuid_hi == 0ull)) {
            ok1 = false;
        }
        for (int q = p + 1; ok1 && q < c->W; ++q) {
            if ((all[p].gpu_uuid_lo == all[q].gpu_uuid_lo && all[p].gpu_uuid_hi == all[q].gpu_uuid_hi) ||
                all[p].pci_bdf == all[q].pci_bdf) {
                ok1 = false;
            }
        }
    }
    if (!ok1) {
        (void)st->cu.cuMemFree_v2(scratch);
        free(stage);
        rt_dma_cap_free(st, pg->pg_id);
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return true;
    }

    /* Check visible peer GPUs matched by physical UUID for NVLink (CU_DEVICE_P2P_ATTRIBUTE_NATIVE_ATOMIC_SUPPORTED = 3).
     * Works cleanly under CUDA_VISIBLE_DEVICES=0 vs CUDA_VISIBLE_DEVICES=1 (where only self is visible in each process). */
    uint32_t p2p_direct_mask = 0u;
    typedef CUresult (*FnP2pAttr)(int *, int, CUdevice, CUdevice);
    FnP2pAttr fn_p2p = (FnP2pAttr)dlsym(st->cu.dl_handle, "cuDeviceGetP2PAttribute");
    int n_dev = 0;
    if (fn_uuid && fn_p2p && st->cu.cuDeviceGet && st->cu.cuDeviceGetCount &&
        st->cu.cuDeviceGetCount(&n_dev) == CUDA_SUCCESS && n_dev > 1) {
        for (int d = 0; d < n_dev; ++d) {
            CUdevice dev_d = 0;
            RtCuUuid u_d;
            memset(&u_d, 0, sizeof(u_d));
            if (st->cu.cuDeviceGet(&dev_d, d) != CUDA_SUCCESS || dev_d == st->cu.dev) continue;
            if (fn_uuid(&u_d, dev_d) != CUDA_SUCCESS) continue;
            uint64_t d_lo = 0ull, d_hi = 0ull;
            memcpy(&d_lo, u_d.bytes, 8);
            memcpy(&d_hi, u_d.bytes + 8, 8);
            for (int p = 0; p < c->W; ++p) {
                if (p == c->rank) continue;
                if (all[p].gpu_uuid_lo == d_lo && all[p].gpu_uuid_hi == d_hi) {
                    int nat = 0;
                    if (fn_p2p(&nat, 3, st->cu.dev, dev_d) == CUDA_SUCCESS && nat != 0) {
                        p2p_direct_mask |= (1u << p);
                    }
                }
            }
        }
    }
    uint32_t peer_mask = ((1u << c->W) - 1u) & ~(1u << c->rank);
    bool local_nvlink = (peer_mask != 0u && (p2p_direct_mask & peer_mask) == peer_mask);
    bool want_shm = (force || !local_nvlink);

    bool falloc_ok = false;
    if (want_shm) {
        char name[64];
        snprintf(name, sizeof(name), "%.*s", (int)(sizeof(all[0].shm_name) - 1), all[0].shm_name);
        int fd = rt_dma_shm_open_verified(name, "/alien-dmacap-", c->bytes);
        if (fd >= 0) {
            size_t my_off = rt_dma_cap_slot_off(c->rank, 0);
            size_t my_len = (size_t)RT_DMA_CAP_DEPTH * RT_DMA_CAP_CHUNK;
            size_t zc_off = rt_dma_cap_zc_off(c->W, c->rank, 0);
            size_t zc_len = 2u * (size_t)RT_DMA_ZC_MAX;
            rt_hr_numa_place(NULL, 0, c->node);
            rt_hr_numa_mempolicy(c->node);
            bool aok = (rt_posix_fallocate(fd, (off_t)my_off, (off_t)my_len) == 0 &&
                        rt_posix_fallocate(fd, (off_t)zc_off, (off_t)zc_len) == 0);
            rt_hr_numa_mempolicy(-1);
            if (aok) {
                void *m = mmap(NULL, c->bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                if (m != MAP_FAILED) {
                    c->map = (uint8_t *)m;
                    if (pg->rank == 0) memset(c->map, 0, RT_DMA_CAP_CTL_BYTES);
                    memset(c->map + my_off, 0, my_len);
                    memset(c->map + zc_off, 0, zc_len);
                    falloc_ok = true;
                }
            }
            close(fd);
        }
    }

    rec.phase = 2;
    rec.ok = (want_shm && falloc_ok && c->map != NULL) ? 1u : 0u;
    rec.p2p_direct_mask = p2p_direct_mask;
    if (!rt_dma_cap_allgather_rec(st, pg, scratch, stage, &rec, errcode, errbuf, errsz)) {
        (void)st->cu.cuMemFree_v2(scratch);
        free(stage);
        rt_dma_cap_free(st, pg->pg_id);
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return false;
    }

    bool ok2 = rt_dma_cap_recs_ok(stage, c->W, RT_DMA_CAP_MAGIC, 2);
    if (!ok2) {
        (void)st->cu.cuMemFree_v2(scratch);
        free(stage);
        rt_dma_cap_free(st, pg->pg_id);
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return true;
    }

    size_t seq_u64s = 8u + RT_DMA_ZC_MAX_CTAS + 3u;
    bool lok = g_osg.cuMemHostRegister(c->map, c->bytes, 0x1u | 0x2u) == CUDA_SUCCESS;
    c->reg = lok;
    lok = lok &&
          g_osg.cuMemHostGetDevicePointer(&c->dev, c->map, 0) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_up, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_dn, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_fork, 0x2u) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_up, 0x2u) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_dn, 0x2u) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_done, 0x2u) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_cap_order, 0x2u) == CUDA_SUCCESS &&
          st->cu.cuMemAlloc_v2(&c->dev_stage, RT_DMA_CAP_CHUNK) == CUDA_SUCCESS &&
          st->cu.cuMemAlloc_v2(&c->dev_seq, seq_u64s * sizeof(uint64_t)) == CUDA_SUCCESS &&
          st->cu.cuMemsetD32Async(c->dev_seq, 0u, 2u * seq_u64s, st->cu.stream) == CUDA_SUCCESS &&
          rt_cuda_sync(st) == CUDA_SUCCESS &&
          st->cu.cuModuleLoadDataEx(&c->mod, RT_DMA_CAP_PTX, 0u, NULL, NULL) == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_wait_slot, c->mod, "alien_dma_wait_slot_free") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_sig_up, c->mod, "alien_dma_signal_up") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_wait_up, c->mod, "alien_dma_wait_all_up") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_sig_dn, c->mod, "alien_dma_signal_dn") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_red_bf16, c->mod, "alien_dma_red_bf16_v8") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_red_f32, c->mod, "alien_dma_red_f32_v4") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_copy_v4, c->mod, "alien_dma_copy_v4") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_zc_ag, c->mod, "alien_dma_zc_ag_v4") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_zc_red_bf16, c->mod, "alien_dma_zc_red_bf16_v8") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_zc_red_f32, c->mod, "alien_dma_zc_red_f32_v4") == CUDA_SUCCESS &&
          st->cu.cuModuleGetFunction(&c->fn_zc_ar_rmsnorm_bf16, c->mod, "alien_dma_zc_ar_rmsnorm_bf16") == CUDA_SUCCESS;

    rec.phase = 3;
    rec.ok = lok ? 1u : 0u;
    if (!rt_dma_cap_allgather_rec(st, pg, scratch, stage, &rec, errcode, errbuf, errsz)) {
        (void)st->cu.cuMemFree_v2(scratch);
        free(stage);
        rt_dma_cap_free(st, pg->pg_id);
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return false;
    }
    bool ok3 = rt_dma_cap_recs_ok(stage, c->W, RT_DMA_CAP_MAGIC, 3);
    (void)st->cu.cuMemFree_v2(scratch);
    free(stage);

    if (c->linked) {
        shm_unlink(c->shm_name);
        c->linked = false;
    }
    if (!ok3) {
        rt_dma_cap_free(st, pg->pg_id);
        c->state = RT_DMA_FAILED;
        c->tried = true;
        c->gen = close_gen;
        c->st = st;
        return true;
    }
    /* Freeze negotiated geometry so the hot path never re-reads getenv(). */
    c->cfg_chunk_bytes = (cfg_chunk_kb > 0u) ? ((size_t)cfg_chunk_kb << 10) : 0u;
    c->cfg_zc_ctas = (unsigned int)cfg_zc_ctas;
    c->cfg_has_min_bytes = (cfg_min_b != UINT64_MAX);
    c->cfg_min_bytes = c->cfg_has_min_bytes ? (size_t)cfg_min_b : 0u;
    c->has_ev_done = false;
    c->dma_gen = atomic_fetch_add_explicit(&g_dma_cap_gen_seq, 1u, memory_order_relaxed) + 1u;
    c->state = RT_DMA_READY;
    c->tried = true;
    return true;
}

static size_t rt_dma_cap_chunk_bytes(const RtDmaCap *c, size_t xfer_bytes, size_t max_chunk) {
    size_t ch = max_chunk;
    if (c->cfg_chunk_bytes > 0u) {
        ch = c->cfg_chunk_bytes;
    } else if (xfer_bytes <= (1u << 20)) {
        ch = (xfer_bytes + 3u) / 4u;
    } else if (xfer_bytes <= (16u << 20)) {
        ch = (1u << 20);
    } else {
        ch = (2u << 20);
    }
    /* Align to 64 KiB (or 16 B when xfer_bytes is smaller) and clamp to [64 KiB, max_chunk]. */
    if (ch > (64u << 10)) ch = (ch + (64u << 10) - 1u) & ~(size_t)((64u << 10) - 1u);
    else ch = (ch + 15u) & ~(size_t)15u;
    if (ch < (64u << 10) && xfer_bytes >= (64u << 10)) ch = (64u << 10);
    if (ch > max_chunk) ch = max_chunk;
    if (ch == 0) ch = 16u;
    return ch;
}

static bool rt_dma_cap_fork(CudaApi *cu, RtDmaCap *c, CUstream stream) {
    if (cu->cuEventRecord(c->ev_fork, stream) != CUDA_SUCCESS) return false;
    if (cu->cuStreamWaitEvent(c->s_up, c->ev_fork, 0u) != CUDA_SUCCESS) return false;
    if (cu->cuStreamWaitEvent(c->s_dn, c->ev_fork, 0u) != CUDA_SUCCESS) {
        /* Clean up partial s_up fork so CUDA Graph capture never leaves a dangling unjoined stream. */
        if (cu->cuEventRecord(c->ev_up, c->s_up) == CUDA_SUCCESS) {
            (void)cu->cuStreamWaitEvent(stream, c->ev_up, 0u);
        }
        return false;
    }
    return true;
}

/* Rank-invariant adaptive CTA count (1..16, clamped to collectively agreed cfg_zc_ctas). */
static unsigned int rt_dma_cap_zc_nctas(const RtDmaCap *c, size_t xfer_b) {
    unsigned int n = 16u;
    if (xfer_b <= (16u << 10)) n = 2u;
    else if (xfer_b <= (64u << 10)) n = 4u;
    else if (xfer_b <= (256u << 10)) n = 8u;
    if (n > c->cfg_zc_ctas) n = c->cfg_zc_ctas;
    if (n < 1u) n = 1u;
    return n;
}

static bool rt_dma_cap_launch_zc_ag(RtState *st, RtDmaCap *c, CUdeviceptr in_ptr, CUdeviceptr out_ptr,
                                    size_t sh_b, uint64_t tmo_ns, CUstream stream) {
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr zbase = c->dev + rt_dma_cap_zc_base(c->W);
    CUdeviceptr seq_p = c->dev_seq + 8u * sizeof(uint64_t);
    uint64_t sh64 = (uint64_t)sh_b, nv = (uint64_t)(sh_b / 16u);
    uint32_t rk = (uint32_t)c->rank, wd = (uint32_t)c->W;
    unsigned int nctas = rt_dma_cap_zc_nctas(c, sh_b);
    void *params[10] = { &in_ptr, &out_ptr, &ctl_p, &zbase, &seq_p, &sh64, &nv, &rk, &wd, &tmo_ns };
    return st->cu.cuLaunchKernel(c->fn_zc_ag, nctas, 1u, 1u, 256u, 1u, 1u, 0u, stream, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_zc_red(RtState *st, RtDmaCap *c, CUdeviceptr in_ptr, CUdeviceptr out_ptr,
                                     size_t sh_b, bool bf16, int op_code, uint32_t is_rs,
                                     uint64_t tmo_ns, CUstream stream) {
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr zbase = c->dev + rt_dma_cap_zc_base(c->W);
    CUdeviceptr seq_p = c->dev_seq + 8u * sizeof(uint64_t);
    uint64_t sh64 = (uint64_t)sh_b, nv = (uint64_t)(sh_b / 16u);
    uint32_t rk = (uint32_t)c->rank, wd = (uint32_t)c->W, op = (uint32_t)op_code;
    float sc = (op_code == 1) ? (1.0f / (float)c->W) : 1.0f;
    unsigned int nctas = rt_dma_cap_zc_nctas(c, is_rs ? (sh_b * (size_t)(c->W - 1)) : sh_b);
    void *params[13] = {
        &in_ptr, &out_ptr, &ctl_p, &zbase, &seq_p, &sh64, &nv, &rk, &wd, &op, &sc, &is_rs, &tmo_ns
    };
    CUfunction fn = bf16 ? c->fn_zc_red_bf16 : c->fn_zc_red_f32;
    return st->cu.cuLaunchKernel(fn, nctas, 1u, 1u, 256u, 1u, 1u, 0u, stream, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_zc_ar_rmsnorm(RtState *st, RtDmaCap *c, CUdeviceptr in_ptr, CUdeviceptr res_ptr,
                                            CUdeviceptr w_ptr, CUdeviceptr out_ptr, uint64_t rows, uint64_t cols,
                                            float eps, uint64_t tmo_ns, CUstream stream) {
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr zbase = c->dev + rt_dma_cap_zc_base(c->W);
    CUdeviceptr seq_p = c->dev_seq + 8u * sizeof(uint64_t);
    uint32_t rk = (uint32_t)c->rank, wd = (uint32_t)c->W;
    /* Rank-invariant CTA count derived strictly from payload byte size (never rows). */
    size_t nbytes = (size_t)(rows * cols * 2ull);
    unsigned int nctas = rt_dma_cap_zc_nctas(c, nbytes);
    void *params[13] = {
        &in_ptr, &res_ptr, &w_ptr, &out_ptr, &ctl_p, &zbase, &seq_p,
        &rows, &cols, &rk, &wd, &eps, &tmo_ns
    };
    return st->cu.cuLaunchKernel(c->fn_zc_ar_rmsnorm_bf16, nctas, 1u, 1u, 256u, 1u, 1u, 0u, stream, params, NULL) == CUDA_SUCCESS;
}

/* Lazily loads the per-RtState fallback RMSNorm module outside CUDA Graph capture. */
static bool rt_dma_rmsnorm_ensure_fn(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    if (st->cu.dma_rmsnorm_fn) return true;
    if (st->cu.dma_rmsnorm_failed || st->cu.is_capturing) return false;
    if (!st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return false;
    if (!st->cu.dma_rmsnorm_mod) {
        if (st->cu.cuModuleLoadDataEx(&st->cu.dma_rmsnorm_mod, RT_DMA_CAP_PTX, 0u, NULL, NULL) != CUDA_SUCCESS) {
            st->cu.dma_rmsnorm_mod = NULL;
            st->cu.dma_rmsnorm_failed = true;
            return false;
        }
    }
    if (st->cu.cuModuleGetFunction(&st->cu.dma_rmsnorm_fn, st->cu.dma_rmsnorm_mod, "alien_dma_rmsnorm_bf16") != CUDA_SUCCESS) {
        st->cu.dma_rmsnorm_fn = NULL;
        st->cu.dma_rmsnorm_failed = true;
        return false;
    }
    return true;
}

/* Pre-warms per-RtState fallback RMSNorm module prior to cuStreamBeginCapture_v2 only when THIS context
 * owns an active distributed process group (never triggers DMA JIT on unrelated single-GPU contexts). */
static void rt_dma_rmsnorm_prepare_capture(RtState *st) {
    if (!st || st->cu.dma_rmsnorm_fn || st->cu.dma_rmsnorm_failed) return;
    bool has_own_dist = false;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (rt_dist_group_live(i)) {
            has_own_dist = true;
            break;
        }
    }
    if (!has_own_dist) return;
    (void)rt_dma_rmsnorm_ensure_fn(st);
}

static bool rt_dma_cap_launch_rmsnorm_fb(RtState *st, int pg_id, const char *ar_path,
                                         CUdeviceptr in_ptr, CUdeviceptr res_ptr,
                                         CUdeviceptr w_ptr, CUdeviceptr out_ptr, uint64_t rows, uint64_t cols,
                                         float eps, CUstream stream) {
    if (!rt_dma_rmsnorm_ensure_fn(st)) return false;
    CUdeviceptr abort_p = 0u;
    uint32_t abort_exp = 0u;
    if (ar_path && pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS) {
        if (strcmp(ar_path, "shm_dma") == 0) {
            RtDmaCap *c = &g_dma_cap[pg_id];
            if (c->state == RT_DMA_READY && c->dev_seq) {
                abort_p = c->dev_seq + 328u;
                abort_exp = 0u;
            }
        } else if (strcmp(ar_path, "p2p") == 0) {
            RtDistGroup *pg = &g_dist_groups[pg_id];
            if (pg->active && pg->p2p_ar_ready && g_nccl_p2p.ctrl_dev[pg_id]) {
                abort_p = g_nccl_p2p.ctrl_dev[pg_id];
                abort_exp = pg->p2p_gen;
            }
        }
    }
    unsigned int nctas = (rows > 108u) ? 108u : (unsigned int)rows;
    if (nctas < 1u) nctas = 1u;
    void *params[9] = { &in_ptr, &res_ptr, &w_ptr, &out_ptr, &rows, &cols, &eps, &abort_p, &abort_exp };
    return st->cu.cuLaunchKernel(st->cu.dma_rmsnorm_fn, nctas, 1u, 1u, 256u, 1u, 1u, 0u, stream, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_wait_slot(RtState *st, RtDmaCap *c, uint32_t slot, uint64_t tmo_ns) {
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr seq_p = c->dev_seq;
    uint32_t rk = (uint32_t)c->rank, wd = (uint32_t)c->W;
    void *params[6] = { &ctl_p, &seq_p, &slot, &rk, &wd, &tmo_ns };
    return st->cu.cuLaunchKernel(c->fn_wait_slot, 1u, 1u, 1u, 1u, 1u, 1u, 0u, c->s_up, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_sig_up(RtState *st, RtDmaCap *c, uint32_t slot) {
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr seq_p = c->dev_seq;
    uint32_t rk = (uint32_t)c->rank;
    void *params[4] = { &ctl_p, &seq_p, &slot, &rk };
    return st->cu.cuLaunchKernel(c->fn_sig_up, 1u, 1u, 1u, 1u, 1u, 1u, 0u, c->s_up, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_wait_up(RtState *st, RtDmaCap *c, uint32_t slot, bool wait_self, uint64_t tmo_ns) {
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr seq_p = c->dev_seq;
    uint32_t wd = (uint32_t)c->W;
    uint32_t skip_rk = wait_self ? wd : (uint32_t)c->rank;
    void *params[6] = { &ctl_p, &seq_p, &slot, &wd, &skip_rk, &tmo_ns };
    return st->cu.cuLaunchKernel(c->fn_wait_up, 1u, 1u, 1u, 1u, 1u, 1u, 0u, c->s_dn, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_sig_dn(RtState *st, RtDmaCap *c, uint32_t slot) {
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr seq_p = c->dev_seq;
    uint32_t rk = (uint32_t)c->rank;
    void *params[4] = { &ctl_p, &seq_p, &slot, &rk };
    return st->cu.cuLaunchKernel(c->fn_sig_dn, 1u, 1u, 1u, 1u, 1u, 1u, 0u, c->s_dn, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_red(RtState *st, RtDmaCap *c, const CUdeviceptr ptrs[8], CUdeviceptr dst,
                                  size_t bytes, bool bf16, int op_code, uint32_t slot) {
    uint64_t nv = (uint64_t)(bytes / 16u);
    if (nv == 0) return rt_dma_cap_launch_sig_dn(st, c, slot);
    unsigned int threads = 256u;
    uint64_t blocks64 = (nv + threads - 1u) / threads;
    unsigned int blocks = (blocks64 > 216u) ? 216u : (unsigned int)blocks64;
    if (blocks == 0u) blocks = 1u;
    CUdeviceptr p0 = ptrs[0], p1 = ptrs[1], p2 = ptrs[2], p3 = ptrs[3];
    CUdeviceptr p4 = ptrs[4], p5 = ptrs[5], p6 = ptrs[6], p7 = ptrs[7];
    uint32_t wd = (uint32_t)c->W, op = (uint32_t)op_code, rk = (uint32_t)c->rank;
    float sc = (op_code == 1) ? (1.0f / (float)c->W) : 1.0f;
    CUdeviceptr ctl_p = c->dev;
    CUdeviceptr seq_p = c->dev_seq;
    void *params[17] = {
        &p0, &p1, &p2, &p3, &p4, &p5, &p6, &p7,
        &dst, &nv, &wd, &op, &sc, &ctl_p, &seq_p, &slot, &rk
    };
    CUfunction fn = bf16 ? c->fn_red_bf16 : c->fn_red_f32;
    return st->cu.cuLaunchKernel(fn, blocks, 1u, 1u, threads, 1u, 1u, 0u, c->s_dn, params, NULL) == CUDA_SUCCESS;
}

static bool rt_dma_cap_launch_copy_v4(RtState *st, RtDmaCap *c, CUdeviceptr src, CUdeviceptr dst,
                                      size_t nbytes, CUstream s) {
    uint64_t nv = (uint64_t)(nbytes >> 4);
    if (nv == 0ull) return true;
    unsigned int threads = 256u;
    unsigned int blocks = (unsigned int)((nv + threads - 1u) / threads);
    if (blocks > 128u) blocks = 128u;
    CUdeviceptr seq_p = c->dev_seq;
    void *params[4] = { &src, &dst, &nv, &seq_p };
    return st->cu.cuLaunchKernel(c->fn_copy_v4, blocks, 1u, 1u, threads, 1u, 1u, 0u, s, params, NULL) == CUDA_SUCCESS;
}

/* Emits one full-duplex pipelined AllGather pass (in_ptr [sh_b] -> out_ptr [W * sh_b]) on stream. */
static bool rt_dma_cap_emit_ag(RtState *st, RtDmaCap *c, CUdeviceptr in_ptr, CUdeviceptr out_ptr,
                               size_t sh_b, bool skip_local_d2d, uint64_t tmo_ns, CUstream stream) {
    CudaApi *cu = &st->cu;
    if (!rt_dma_cap_fork(cu, c, stream)) return false;
    bool ok = true;
    size_t ch = rt_dma_cap_chunk_bytes(c, sh_b, RT_DMA_CAP_CHUNK);
    size_t nch = (sh_b + ch - 1u) / ch;
    for (size_t k = 0; ok && k < nch; ++k) {
        uint32_t slot = (uint32_t)(k % RT_DMA_CAP_DEPTH);
        size_t off = k * ch;
        size_t len = (sh_b - off < ch) ? (sh_b - off) : ch;
        ok = rt_dma_cap_launch_wait_slot(st, c, slot, tmo_ns) &&
             cu->cuMemcpyDtoHAsync_v2(c->map + rt_dma_cap_slot_off(c->rank, slot),
                                      in_ptr + off, len, c->s_up) == CUDA_SUCCESS &&
             rt_dma_cap_launch_sig_up(st, c, slot) &&
             rt_dma_cap_launch_wait_up(st, c, slot, false, tmo_ns);
        if (ok && k == 0u && !skip_local_d2d && out_ptr + (size_t)c->rank * sh_b != in_ptr) {
            ok = rt_dma_cap_launch_copy_v4(st, c, in_ptr, out_ptr + (size_t)c->rank * sh_b, sh_b, c->s_dn);
        }
        for (int step = 1; ok && step < c->W; ++step) {
            int src = (c->rank + step) % c->W;
            ok = (cu->cuMemcpyHtoDAsync_v2(c->dev_stage,
                                           c->map + rt_dma_cap_slot_off(src, slot),
                                           len, c->s_dn) == CUDA_SUCCESS) &&
                 rt_dma_cap_launch_copy_v4(st, c, c->dev_stage,
                                           out_ptr + (size_t)src * sh_b + off, len, c->s_dn);
        }
        if (ok) ok = rt_dma_cap_launch_sig_dn(st, c, slot);
    }
    /* Always join both side streams back to caller stream even on error (prevents error 904). */
    bool j_ok = (cu->cuEventRecord(c->ev_up, c->s_up) == CUDA_SUCCESS &&
                 cu->cuEventRecord(c->ev_dn, c->s_dn) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_up, 0u) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_dn, 0u) == CUDA_SUCCESS);
    return ok && j_ok;
}

/* Emits one full-duplex pipelined ReduceScatter pass (in_ptr [W * sh_b] -> out_ptr [sh_b]) on stream. */
static bool rt_dma_cap_emit_rs(RtState *st, RtDmaCap *c, CUdeviceptr in_ptr, CUdeviceptr out_ptr,
                               size_t sh_b, bool bf16, int op_code, uint64_t tmo_ns, CUstream stream) {
    CudaApi *cu = &st->cu;
    if (!rt_dma_cap_fork(cu, c, stream)) return false;
    bool ok = true;
    size_t max_sub = (RT_DMA_CAP_CHUNK / (size_t)(c->W - 1)) & ~(size_t)4095u;
    size_t ch = rt_dma_cap_chunk_bytes(c, sh_b, max_sub);
    size_t nch = (sh_b + ch - 1u) / ch;
    for (size_t k = 0; ok && k < nch; ++k) {
        uint32_t slot = (uint32_t)(k % RT_DMA_CAP_DEPTH);
        size_t off = k * ch;
        size_t len = (sh_b - off < ch) ? (sh_b - off) : ch;
        ok = rt_dma_cap_launch_wait_slot(st, c, slot, tmo_ns);
        for (int step = 1; ok && step < c->W; ++step) {
            int owner = (c->rank + step) % c->W;
            int idx = (owner < c->rank) ? owner : (owner - 1);
            ok = (cu->cuMemcpyDtoHAsync_v2(c->map + rt_dma_cap_slot_off(c->rank, slot) + (size_t)idx * max_sub,
                                           in_ptr + (size_t)owner * sh_b + off, len, c->s_up) == CUDA_SUCCESS);
        }
        if (ok) ok = rt_dma_cap_launch_sig_up(st, c, slot) && rt_dma_cap_launch_wait_up(st, c, slot, false, tmo_ns);
        CUdeviceptr ptrs[8] = {0};
        ptrs[c->rank] = in_ptr + (size_t)c->rank * sh_b + off;
        for (int step = 1; ok && step < c->W; ++step) {
            int src = (c->rank + step) % c->W;
            int src_idx = (c->rank < src) ? c->rank : (c->rank - 1);
            int dst_idx = (src < c->rank) ? src : (src - 1);
            CUdeviceptr stg = c->dev_stage + (size_t)dst_idx * max_sub;
            ptrs[src] = stg;
            ok = (cu->cuMemcpyHtoDAsync_v2(stg,
                                           c->map + rt_dma_cap_slot_off(src, slot) + (size_t)src_idx * max_sub,
                                           len, c->s_dn) == CUDA_SUCCESS);
        }
        if (ok) ok = rt_dma_cap_launch_red(st, c, ptrs, out_ptr + off, len, bf16, op_code, slot);
    }
    bool j_ok = (cu->cuEventRecord(c->ev_up, c->s_up) == CUDA_SUCCESS &&
                 cu->cuEventRecord(c->ev_dn, c->s_dn) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_up, 0u) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_dn, 0u) == CUDA_SUCCESS);
    return ok && j_ok;
}

/* Emits one full-duplex pipelined W=2 Direct Peer-Exchange AllReduce (1.0x S D2H + 1.0x S H2D). */
static bool rt_dma_cap_emit_ar2(RtState *st, RtDmaCap *c, CUdeviceptr in_ptr, CUdeviceptr out_ptr,
                                size_t total_b, bool bf16, int op_code, uint64_t tmo_ns, CUstream stream) {
    CudaApi *cu = &st->cu;
    if (!rt_dma_cap_fork(cu, c, stream)) return false;
    bool ok = true;
    int peer = 1 - c->rank;
    size_t ch = rt_dma_cap_chunk_bytes(c, total_b, RT_DMA_CAP_CHUNK);
    size_t nch = (total_b + ch - 1u) / ch;
    for (size_t k = 0; ok && k < nch; ++k) {
        uint32_t slot = (uint32_t)(k % RT_DMA_CAP_DEPTH);
        size_t off = k * ch;
        size_t len = (total_b - off < ch) ? (total_b - off) : ch;
        ok = rt_dma_cap_launch_wait_slot(st, c, slot, tmo_ns) &&
             cu->cuMemcpyDtoHAsync_v2(c->map + rt_dma_cap_slot_off(c->rank, slot),
                                      in_ptr + off, len, c->s_up) == CUDA_SUCCESS &&
             rt_dma_cap_launch_sig_up(st, c, slot) &&
             rt_dma_cap_launch_wait_up(st, c, slot, (in_ptr == out_ptr), tmo_ns) &&
             cu->cuMemcpyHtoDAsync_v2(c->dev_stage,
                                      c->map + rt_dma_cap_slot_off(peer, slot),
                                      len, c->s_dn) == CUDA_SUCCESS;
        if (ok) {
            CUdeviceptr ptrs[8] = {0};
            ptrs[c->rank] = in_ptr + off;
            ptrs[peer] = c->dev_stage;
            ok = rt_dma_cap_launch_red(st, c, ptrs, out_ptr + off, len, bf16, op_code, slot);
        }
    }
    bool j_ok = (cu->cuEventRecord(c->ev_up, c->s_up) == CUDA_SUCCESS &&
                 cu->cuEventRecord(c->ev_dn, c->s_dn) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_up, 0u) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_dn, 0u) == CUDA_SUCCESS);
    return ok && j_ok;
}

/* Capture-safe & eager Full-Duplex Host-SHM DMA collective router for rt_streams_nccl_capture_op.
 * Returns: 1 = executed via Host-SHM DMA, 0 = not eligible / fallback to NCCL, -1 = error (errcode set). */
static int rt_dma_cap_coll(RtState *st, RtDistGroup *pg, int kind, const RtSlot *in, RtSlot *out,
                           int op_code, CUstream stream, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !pg || !in || !out || pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W) return 0;
    if (pg->owner && pg->owner != st) return 0;

    RtDmaCap *c = &g_dma_cap[pg->pg_id];
    uint64_t close_gen = g_dist_close_gen[pg->pg_id];
    if (c->state != RT_DMA_NONE && c->gen == close_gen && c->st && c->st != st) return 0;

    /* Run collective negotiation ONCE per process group BEFORE checking any rank-local env vars or size thresholds,
     * so no rank can unilaterally skip Phase 1 ncclAllGather when env vars differ across ranks. */
    if (!c->tried || c->gen != close_gen) {
        if (st->cu.is_capturing) return 0; /* Never run collective setup inside CUDA Graph capture. */
        if (!rt_dma_cap_setup(st, pg, c, errcode, errbuf, errsz)) return -1;
    }
    if (c->state != RT_DMA_READY || c->gen != close_gen) return 0;

    if (in->dtype != DT_BF16 && in->dtype != DT_F32) return 0;
    if ((kind == 1 || kind == 3) && (op_code < 0 || op_code > 2)) return 0;
    if (((in->dev_ptr | out->dev_ptr) & 15u) != 0u) return 0;

    int W = pg->world_size;
    size_t total_b = (kind == 2) ? out->nbytes : in->nbytes;
    size_t min_b = c->cfg_has_min_bytes ? c->cfg_min_bytes : ((kind == 1) ? ((512u << 10) + 1u) : (64u << 10));
    if (total_b < min_b) return 0;

    bool bf16 = (in->dtype == DT_BF16);
    if (kind == 1) {
        if ((in->nbytes & 15u) != 0u) return 0;
        if (W >= 3 && ((in->nbytes / (size_t)W) & 15u) != 0u) return 0;
        if (W >= 3 && (in->nbytes % (size_t)W) != 0u) return 0;
    } else if (kind == 2) {
        if ((in->nbytes & 15u) != 0u) return 0;
    } else if (kind == 3) {
        if ((out->nbytes & 15u) != 0u) return 0;
    } else {
        return 0;
    }

    if (__atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) != 0u) {
        if (!st->cu.is_capturing) rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM DMA cap channel faulted on prior collective");
        return -1;
    }

    /* Serialize concurrent eager streams / graph replays via ev_done, AND serialize intra-capture
     * same-group collectives across independent graph branches via ev_cap_order. */
    if (st->cu.is_capturing) {
        if (c->cap_has_prev && c->ev_cap_order) {
            if (st->cu.cuStreamWaitEvent(stream, c->ev_cap_order, 0u) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "SHM DMA cap ev_cap_order stream wait failed");
                return -1;
            }
        }
    } else if (c->has_ev_done && c->ev_done) {
        if (st->cu.cuStreamWaitEvent(stream, c->ev_done, 0u) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM DMA cap ev_done stream wait failed");
            return -1;
        }
    }

    int64_t tmo_ms = (pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 60000;
    uint64_t tmo_ns = (uint64_t)tmo_ms * 1000000ull;
    bool ok = false;
    if (kind == 2) {
        if (in->nbytes <= (512u << 10)) {
            ok = rt_dma_cap_launch_zc_ag(st, c, in->dev_ptr, out->dev_ptr, in->nbytes, tmo_ns, stream);
        } else {
            ok = rt_dma_cap_emit_ag(st, c, in->dev_ptr, out->dev_ptr, in->nbytes, false, tmo_ns, stream);
        }
    } else if (kind == 3) {
        if ((size_t)(W - 1) * out->nbytes <= (768u << 10)) {
            ok = rt_dma_cap_launch_zc_red(st, c, in->dev_ptr, out->dev_ptr, out->nbytes, bf16, op_code, 1u, tmo_ns, stream);
        } else {
            ok = rt_dma_cap_emit_rs(st, c, in->dev_ptr, out->dev_ptr, out->nbytes, bf16, op_code, tmo_ns, stream);
        }
    } else if (in->nbytes <= (512u << 10)) {
        ok = rt_dma_cap_launch_zc_red(st, c, in->dev_ptr, out->dev_ptr, in->nbytes, bf16, op_code, 0u, tmo_ns, stream);
    } else if (W == 2) {
        ok = rt_dma_cap_emit_ar2(st, c, in->dev_ptr, out->dev_ptr, in->nbytes, bf16, op_code, tmo_ns, stream);
    } else {
        size_t sh_b = in->nbytes / (size_t)W;
        if ((size_t)(W - 1) * sh_b <= (768u << 10)) {
            ok = rt_dma_cap_launch_zc_red(st, c, in->dev_ptr, out->dev_ptr + (size_t)c->rank * sh_b,
                                          sh_b, bf16, op_code, 1u, tmo_ns, stream) &&
                 rt_dma_cap_launch_zc_ag(st, c, out->dev_ptr + (size_t)c->rank * sh_b, out->dev_ptr,
                                         sh_b, tmo_ns, stream);
        } else {
            ok = rt_dma_cap_emit_rs(st, c, in->dev_ptr, out->dev_ptr + (size_t)c->rank * sh_b,
                                    sh_b, bf16, op_code, tmo_ns, stream) &&
                 rt_dma_cap_emit_ag(st, c, out->dev_ptr + (size_t)c->rank * sh_b, out->dev_ptr,
                                    sh_b, true, tmo_ns, stream);
        }
    }
    if (!ok) {
        __atomic_store_n(&rt_dma_cap_ctl(c)->abort_flag, 1u, __ATOMIC_RELEASE);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM DMA cap collective kind=%d failed", kind);
        return -1;
    }
    if (st->cu.is_capturing) {
        if (c->ev_cap_order) {
            if (st->cu.cuEventRecord(c->ev_cap_order, stream) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "SHM DMA cap ev_cap_order event record failed");
                return -1;
            }
            c->cap_has_prev = true;
        }
        rt_dma_cap_graph_note(st, pg->pg_id, c->dma_gen);
    } else if (c->ev_done) {
        if (st->cu.cuEventRecord(c->ev_done, stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "SHM DMA cap ev_done event record failed");
            return -1;
        }
        c->has_ev_done = true;
    }
    return 1;
}

/* Capture-safe & eager Zero-Copy Fused AllReduce_sum + optional Residual + RMSNorm (BF16).
 * Returns: 1 = executed via fused ZC kernel, 0 = ineligible (caller falls back to AR + RMSNorm), -1 = error. */
static int rt_dma_cap_ar_rmsnorm(RtState *st, RtDistGroup *pg, const RtSlot *in, const RtSlot *res,
                                 const RtSlot *weight, RtSlot *out, uint64_t rows, uint64_t cols, float eps,
                                 CUstream stream, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !pg || !in || !weight || !out || pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W) return 0;
    if (pg->owner && pg->owner != st) return 0;
    RtDmaCap *c = &g_dma_cap[pg->pg_id];
    uint64_t close_gen = g_dist_close_gen[pg->pg_id];
    if (c->state != RT_DMA_NONE && c->gen == close_gen && c->st && c->st != st) return 0;
    if (!c->tried || c->gen != close_gen) {
        if (st->cu.is_capturing) return 0;
        if (!rt_dma_cap_setup(st, pg, c, errcode, errbuf, errsz)) return -1;
    }
    if (c->state != RT_DMA_READY || c->gen != close_gen) return 0;
    if (in->dtype != DT_BF16 || weight->dtype != DT_BF16 || out->dtype != DT_BF16) return 0;
    if (res && res->dtype != DT_BF16) return 0;
    if (rows == 0ull || cols < 8ull || (cols & 7ull) != 0ull) return 0;
    if (in->nbytes > RT_DMA_ZC_MAX) return 0;
    CUdeviceptr align_mask = in->dev_ptr | weight->dev_ptr | out->dev_ptr | (res ? res->dev_ptr : 0u);
    if ((align_mask & 15u) != 0u) return 0;

    if (__atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) != 0u) {
        if (!st->cu.is_capturing) rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "SHM DMA cap channel faulted on prior collective");
        return -1;
    }
    if (st->cu.is_capturing) {
        if (c->cap_has_prev && c->ev_cap_order) {
            if (st->cu.cuStreamWaitEvent(stream, c->ev_cap_order, 0u) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "SHM DMA cap ev_cap_order stream wait failed");
                return -1;
            }
        }
    } else if (c->has_ev_done && c->ev_done) {
        if (st->cu.cuStreamWaitEvent(stream, c->ev_done, 0u) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "SHM DMA cap ev_done stream wait failed");
            return -1;
        }
    }

    int64_t tmo_ms = (pg->timeout_ms > 0) ? (int64_t)pg->timeout_ms : 60000;
    uint64_t tmo_ns = (uint64_t)tmo_ms * 1000000ull;
    CUdeviceptr res_p = res ? res->dev_ptr : 0u;
    if (!rt_dma_cap_launch_zc_ar_rmsnorm(st, c, in->dev_ptr, res_p, weight->dev_ptr, out->dev_ptr,
                                         rows, cols, eps, tmo_ns, stream)) {
        __atomic_store_n(&rt_dma_cap_ctl(c)->abort_flag, 1u, __ATOMIC_RELEASE);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "SHM DMA cap fused AllReduce+RMSNorm launch failed");
        return -1;
    }
    if (st->cu.is_capturing) {
        if (c->ev_cap_order) {
            if (st->cu.cuEventRecord(c->ev_cap_order, stream) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "SHM DMA cap ev_cap_order event record failed");
                return -1;
            }
            c->cap_has_prev = true;
        }
        rt_dma_cap_graph_note(st, pg->pg_id, c->dma_gen);
    } else if (c->ev_done) {
        if (st->cu.cuEventRecord(c->ev_done, stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "SHM DMA cap ev_done event record failed");
            return -1;
        }
        c->has_ev_done = true;
    }
    return 1;
}

#endif /* ALIEN_ML_RT_DIST_SHM_DMA_H */
