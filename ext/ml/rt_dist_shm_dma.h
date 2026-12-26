#ifndef ALIEN_ML_RT_DIST_SHM_DMA_H
#define ALIEN_ML_RT_DIST_SHM_DMA_H

/* Full-duplex host SHM for 2..8 ranks. AG uses local D2D and dedicated copy streams;
 * RS/AR reduce in rank order in FP32, rounding BF16 once. Context-parallel KV and dKV
 * use double-buffered slots rather than forwarding all W-1 hops. See rt_dma_try_dispatch.
 * Cross-stream wait/write pairs require two independent hardware queues. A single queue
 * must fall back to NCCL before any DMA work is submitted. */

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
    volatile uint64_t ag_up[8], ag_dn[8], rs_up[8], rs_red[8], rs_dn[8], rs_go_up[8], rs_go_dn[8];
    volatile uint64_t cp_kv_up[2][8], cp_kv_dn[2][8], cp_dkv_up[2][8], cp_dkv_dn[2][8];
    volatile uint64_t cp_dkv_rdy[8], cp_dkv_get_dn[8];
    uint8_t pad[RT_DMA_CTL_BYTES - 1088];
} RtDmaCtl;
_Static_assert(sizeof(RtDmaCtl) == RT_DMA_CTL_BYTES, "RtDmaCtl size");

typedef struct {
    uint32_t magic;
    int32_t rank;
    uint32_t ok, phase;
    uint64_t aux0, aux1;
    char shm_name[64];
    uint8_t pad[RT_DMA_REC_BYTES - 96];
} RtDmaRec;

/* Pinned flat structs matching ext/ml/kernels/rt_dist_shm_dma_leaves.aln. */
typedef struct { int64_t w, kind, dtype, op_code, ptr_or, in_bytes, out_bytes, cfg_has_min, cfg_min_bytes; } DmaCollPlanIn;
typedef struct { int64_t w, in_dt, w_dt, out_dt, res_dt, rows, cols, in_bytes, align_mask; } DmaRmsCheckIn;
_Static_assert(sizeof(size_t) == 8 && sizeof(DmaCollPlanIn) == 72 && sizeof(DmaRmsCheckIn) == 72, "DMA plans");

#ifndef ALIEN_ML_HAVE_W2H_LEAVES
#error "rt_dist_shm_dma.h requires -DALIEN_ML_HAVE_W2H_LEAVES and rt_dist_shm_dma_leaves.o"
#endif
extern int64_t dma_as_offset(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t dma_as_validate_ag_rs(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t dma_as_reduce_args(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_passes(const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_cp_direction(int64_t, int64_t, int64_t);
extern int64_t dma_as_cp_prepare_plan(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_shm_name_ok(const uint8_t *, int64_t, const uint8_t *, int64_t);
extern int64_t dma_as_parse_boot_id(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_parse_env_u64(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_pool_part_range(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_setup_ranges(int64_t, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_recs_ok(const uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t dma_as_cp_recs_ok(const uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t dma_as_cap_phase1_ok(const uint8_t *, int64_t, int64_t);
extern int64_t dma_as_cap_rmsnorm_ok(const uint8_t *, int64_t);

#ifndef ALIEN_ML_HAVE_W8C_DIST_LEAVES
#error "ext/ml/rt_dist_shm_dma.h requires -DALIEN_ML_HAVE_W8C_DIST_LEAVES and rt_w8c_dist_leaves_{a,b,c}.o"
#endif
#ifndef ALIEN_ML_HAVE_C9E_LEAVES
#error "rt_dist_shm_dma.h requires ALIEN_ML_HAVE_C9E_LEAVES"
#endif
extern int64_t c9e_dma_order(int64_t, int64_t, int64_t, int64_t);

typedef struct { int64_t verb_id, pg_id, a0, a1, a2, a3, a4, a5, a6, a7, h0, h1, h2, h3; } W8cDmaCmd;
typedef struct { int64_t g, slot, off, clen, prev, has_prev, nch, pad0; } W8cDmaAgChunk;
typedef struct { int64_t nch, bytes, byte_off, use_dma, is_full_slice, tmo_ms, dev_go_up, dev_up, dev_go_dn, dev_dn; } W8cDmaRsPlan;
typedef struct { int64_t g, slot, off, clen, b0, n_elems, wait_all_dn, pad0; } W8cDmaRsStep;
typedef struct { int64_t cap_off, single_hw_q, force, pci_bdf, eligible, pad0; } W8cDmaCapPciOut;
typedef struct { int64_t rank, phase, ok, elig_force_ctas, boot_lo, boot_hi, uuid_lo, uuid_hi, pci_bdf, chunk_kb, min_bytes, pad0; } W8cDmaCapRecIn;
typedef struct { int64_t g_gen, c_state, c_gen, flags; } W8cDmaCapGEnt;
typedef struct {
    int64_t kind, w, rank, bytes, chunk, dev, map, src, dst, stage, seq, tmo_ms, op, fbits, bf16;
} DmaRun;
typedef struct { int64_t op, rank, w, kv_st, dkv_st, a0, a1, n, dev, map; uint64_t gen[4]; } DmaCpRun;
typedef struct { int32_t op, s; int64_t dev, host, n; } DmaOp;
extern int64_t dma_as_tmo_ns(int64_t);
extern int64_t dma_as_row_blocks(int64_t);
extern int64_t dma_as_cap_zc_nctas(int64_t, int64_t);
extern int64_t dma_as_ops(const uint8_t *, int64_t, int64_t, uint64_t *, int64_t, uint64_t *, int64_t);
extern int64_t dma_as_cp_ops(const uint8_t *, int64_t, const uint8_t *, int64_t, uint64_t *, int64_t);
extern int64_t dma_as_rs_work(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t, uint8_t *, int64_t, uint64_t *, int64_t, uint8_t *, int64_t);
extern int64_t dma_as_cp_work(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, uint64_t *, int64_t);

typedef struct {
    uint64_t g0, n_chunks;
    size_t sh_bytes, chunk_bytes;
    int ar_mode; /* 0 = RS avg, 1 = AR sum, 2 = AR mean */
    bool bf16;
    uint64_t timeout_ms;
} RtDmaRsJob;

typedef struct {
    uint64_t gen;
    int n_steps;
    size_t unit_elems; /* f32 elements per single dK/dV tensor */
    uint64_t base_step_seq, timeout_ms;
} RtDmaCpJob;

_Static_assert(sizeof(W8cDmaCmd) == 112 && DIST_WORDS4(W8cDmaCmd, 0, verb_id, pg_id, a0, a1) &&
               DIST_WORDS4(W8cDmaCmd, 32, a2, a3, a4, a5) && DIST_WORDS4(W8cDmaCmd, 64, a6, a7, h0, h1) &&
               offsetof(W8cDmaCmd, h2) == 96 && offsetof(W8cDmaCmd, h3) == 104 && sizeof(W8cDmaAgChunk) == 64 &&
               DIST_WORDS4(W8cDmaAgChunk, 0, g, slot, off, clen) &&
               DIST_WORDS4(W8cDmaAgChunk, 32, prev, has_prev, nch, pad0) && sizeof(W8cDmaRsPlan) == 80 &&
               DIST_WORDS4(W8cDmaRsPlan, 0, nch, bytes, byte_off, use_dma) &&
               DIST_WORDS4(W8cDmaRsPlan, 32, is_full_slice, tmo_ms, dev_go_up, dev_up) &&
               offsetof(W8cDmaRsPlan, dev_go_dn) == 64 && offsetof(W8cDmaRsPlan, dev_dn) == 72 &&
               sizeof(W8cDmaRsStep) == 64 && DIST_WORDS4(W8cDmaRsStep, 0, g, slot, off, clen) &&
               DIST_WORDS4(W8cDmaRsStep, 32, b0, n_elems, wait_all_dn, pad0) &&
               sizeof(DmaRun) == 120 && DIST_WORDS4(DmaRun, 0, kind, w, rank, bytes) &&
               DIST_WORDS4(DmaRun, 32, chunk, dev, map, src) && DIST_WORDS4(DmaRun, 64, dst, stage, seq, tmo_ms) &&
               DIST_WORDS4(DmaRun, 88, tmo_ms, op, fbits, bf16) && sizeof(DmaCpRun) == 112 && DIST_WORDS4(DmaCpRun, 0, op, rank, w, kv_st) &&
               DIST_WORDS4(DmaCpRun, 32, dkv_st, a0, a1, n) && DIST_WORDS4(DmaCpRun, 56, n, dev, map, gen) &&
               sizeof(DmaOp) == 32 && offsetof(DmaOp, s) == 4 && DIST_WORDS4(DmaOp, 0, op, dev, host, n) &&
               sizeof(RtDmaRsJob) == 48 && offsetof(RtDmaRsJob, g0) == 0 && offsetof(RtDmaRsJob, n_chunks) == 8 &&
               offsetof(RtDmaRsJob, sh_bytes) == 16 && offsetof(RtDmaRsJob, chunk_bytes) == 24 &&
               offsetof(RtDmaRsJob, ar_mode) == 32 && offsetof(RtDmaRsJob, bf16) == 36 &&
               offsetof(RtDmaRsJob, timeout_ms) == 40 &&
               sizeof(RtDmaCpJob) == 40 && offsetof(RtDmaCpJob, gen) == 0 && offsetof(RtDmaCpJob, n_steps) == 8 &&
               offsetof(RtDmaCpJob, unit_elems) == 16 && offsetof(RtDmaCpJob, base_step_seq) == 24 &&
               offsetof(RtDmaCpJob, timeout_ms) == 32 &&
               sizeof(RtDmaRec) == 256 && offsetof(RtDmaRec, magic) == 0 && offsetof(RtDmaRec, rank) == 4 &&
               offsetof(RtDmaRec, ok) == 8 && offsetof(RtDmaRec, phase) == 12 &&
               offsetof(RtDmaRec, aux0) == 16 && offsetof(RtDmaRec, aux1) == 24 &&
               offsetof(RtDmaRec, shm_name) == 32 &&
               sizeof(W8cDmaCapPciOut) == 48 &&
               DIST_WORDS4(W8cDmaCapPciOut, 0, cap_off, single_hw_q, force, pci_bdf) &&
               offsetof(W8cDmaCapPciOut, eligible) == 32 && offsetof(W8cDmaCapPciOut, pad0) == 40 &&
               sizeof(W8cDmaCapRecIn) == 96 && DIST_WORDS4(W8cDmaCapRecIn, 0, rank, phase, ok, elig_force_ctas) &&
               DIST_WORDS4(W8cDmaCapRecIn, 32, boot_lo, boot_hi, uuid_lo, uuid_hi) &&
               DIST_WORDS4(W8cDmaCapRecIn, 64, pci_bdf, chunk_kb, min_bytes, pad0) && sizeof(W8cDmaCapGEnt) == 32 &&
               DIST_WORDS4(W8cDmaCapGEnt, 0, g_gen, c_state, c_gen, flags) &&
               offsetof(RtDmaCtl, ag_up) == 0 && offsetof(RtDmaCtl, ag_dn) == 64 &&
               offsetof(RtDmaCtl, rs_up) == 128 && offsetof(RtDmaCtl, rs_red) == 192 &&
               offsetof(RtDmaCtl, rs_dn) == 256 && offsetof(RtDmaCtl, rs_go_up) == 320 &&
               offsetof(RtDmaCtl, rs_go_dn) == 384 && offsetof(RtDmaCtl, cp_kv_up) == 448 &&
               offsetof(RtDmaCtl, cp_kv_dn) == 576 && offsetof(RtDmaCtl, cp_dkv_up) == 704 &&
               offsetof(RtDmaCtl, cp_dkv_dn) == 832 && offsetof(RtDmaCtl, cp_dkv_rdy) == 960 &&
               offsetof(RtDmaCtl, cp_dkv_get_dn) == 1024 &&
               RT_DMA_NONE == 0 && RT_DMA_READY == 1 && RT_DMA_FAILED == 2 &&
               RT_DMA_MAX_W == 8 && RT_DMA_AG_DEPTH == 4u && RT_DMA_RS_DEPTH == 8u &&
               RT_DMA_AG_CHUNK == (1u << 22) && RT_DMA_RS_CHUNK == (1u << 20) &&
               RT_DMA_CTL_BYTES == 8192u && RT_DMA_REC_BYTES == 256u,
               "W8C SHM DMA ABI layouts and constants must match rt_w8c_dist_leaves_a.aln");

extern int64_t w8c_dma_parse_verb(const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8c_dma_rs_ar_plan(int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8c_dma_rs_job_init(uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w8c_dma_ag_chunk_plan(int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8c_dma_rs_chunk_step(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8c_dma_cp_dkv_job_init(int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8c_dma_rec_init(uint8_t *, int64_t, int64_t, int64_t, int64_t, const uint8_t *, int64_t);
extern int64_t w8c_dma_cap_pci_env(const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8c_dma_cap_rec_init(uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t);
extern int64_t w8c_dma_cap_match_p2p(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t);
extern int64_t w8c_dma_cap_graph_check(const uint8_t *, int64_t, int64_t);
extern int64_t w8c_dma_cap_entry_route(int64_t, int64_t, int64_t, int64_t);

typedef struct {
    int mode; /* 0 = reduce_all (with scale), 1 = acc_f32 */
    const uint8_t *srcs[RT_DMA_MAX_W];
    int W;
    uint8_t *dst;
    const float *fsrc;
    float *fdst;
    size_t n_elems;
    float scale;
    bool bf16, overwrite;
    pthread_mutex_t mu;
    pthread_cond_t cv;
    atomic_uint_fast64_t gen;
    atomic_int done, sleeping, stop, joined;
    int n_help;
    bool started;
    int node;
    pthread_t tid[RT_DMA_HELPERS];
} RtDmaPool;

typedef struct {
    bool started;
    pthread_t thr;
    pthread_mutex_t mu;
    pthread_cond_t cv, space_cv, idle_cv;
    atomic_bool stop;
    uint32_t head, tail, inflight;
    RtDmaPool pool;
} RtDmaQueue;

typedef struct {
    int state;
    uint64_t gen;
    int W, rank, node;
    RtState *st;
    /* Main FSDP AG/RS SHM channel */
    char shm_name[64];
    uint8_t *map;
    size_t bytes;
    bool reg, linked;
    CUdeviceptr dev;
    /* Dedicated copy streams */
    CUstream s_ag_up, s_ag_dn, s_rs_up, s_rs_dn, s_cp_up, s_cp_dn;
    CUdeviceptr scratch;
    void *stage;
    /* Counters & RS worker queue */
    uint64_t ag_gseq, rs_gseq, rs_slot_last[RT_DMA_RS_DEPTH];
    bool rs_slot_ar[RT_DMA_RS_DEPTH];
    atomic_bool ag_fault, rs_fault;
    RtDmaQueue rsq;
    RtDmaRsJob rs_q[RT_DMA_RS_MAX_JOBS];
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
    atomic_bool cp_fault;
    RtDmaQueue cpq;
    RtDmaCpJob cp_q[RT_DMA_CP_MAX_JOBS];
} RtDmaChan;

static RtDmaChan g_dma[RT_MAX_DIST_GROUPS];

/* Offset Helpers & SIMD Reduction Kernels */
static inline RtDmaCtl *rt_dma_ctl(RtDmaChan *c) { return (RtDmaCtl *)c->map; }

typedef struct { size_t shm, tensor, ctl; } DmaLane;
typedef struct { DmaLane v[8]; size_t result; } DmaLanes;
_Static_assert(sizeof(DmaLanes) == 200 && offsetof(DmaLanes, result) == 192 &&
               offsetof(DmaLane, tensor) == 8 && offsetof(DmaLane, ctl) == 16, "DMA lane ABI");
extern int64_t dma_as_lanes(int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
static inline size_t rt_dma_total_bytes(int W) { return (size_t)dma_as_offset(5, W, 0, 0, 0); }
/* Accumulates FP32 src into FP32 dst (dst[i] += src[i], or dst[i] = src[i] when overwrite is true). */
static void rt_dma_acc_f32(float *dst, const float *src, size_t n_elems, bool overwrite) {
    if (overwrite) {
        memcpy(dst, src, n_elems * sizeof(float));
        return;
    }
    size_t i = 0;
#if defined(__x86_64__) && defined(__AVX512F__)
    for (; i + 16u <= n_elems; i += 16u)
        _mm512_storeu_ps(dst + i, _mm512_add_ps(_mm512_loadu_ps(dst + i), _mm512_loadu_ps(src + i)));
#elif defined(__x86_64__) && defined(__AVX2__)
    for (; i + 8u <= n_elems; i += 8u)
        _mm256_storeu_ps(dst + i, _mm256_add_ps(_mm256_loadu_ps(dst + i), _mm256_loadu_ps(src + i)));
#endif
    for (; i < n_elems; ++i) dst[i] += src[i];
}

/* Spins on a volatile uint64_t until *p >= want, bounded by deadline_ns and responsive to stop/fault flags. */
static bool rt_dma_wait_u64(volatile uint64_t *p, uint64_t want, uint64_t deadline_ns,
                            const atomic_bool *stop_flag, atomic_bool *fault_flag) {
    if (rt_hr_spin_until_ex(p, want, deadline_ns, stop_flag, fault_flag)) return true;
    if (!atomic_load_explicit(stop_flag, memory_order_acquire) || (uint64_t)rt_fx_now_ns() > deadline_ns)
        atomic_store_explicit(fault_flag, true, memory_order_release);
    return false;
}

/* Validates a POSIX SHM object name received from rank 0 ("<prefix><safe chars>", no extra slash or traversal). */
static bool rt_dma_shm_name_ok(const char *name, const char *prefix) {
    if (!name || !prefix) return false;
    return dma_as_shm_name_ok((const uint8_t *)name, (int64_t)strlen(name), (const uint8_t *)prefix, (int64_t)strlen(prefix)) != 0;
}

/* Per-Worker Cleanly-Joined AVX-512 Helper Pool (zero detached threads) */
static void rt_dma_pool_exec_part(const RtDmaPool *p, int part) {
    uint64_t rng[2] = {0, 0};
    if (dma_as_pool_part_range((int64_t)p->n_elems, (int64_t)part, (int64_t)(p->n_help + 1), (uint8_t *)rng, 16) <= 0) return;
    size_t lo = (size_t)rng[0], hi = (size_t)rng[1];
    if (p->mode == 0) {
        size_t esz = p->bf16 ? 2u : 4u;
        const uint8_t *ps[RT_DMA_MAX_W];
        for (int q = 0; q < p->W; ++q) ps[q] = p->srcs[q] + lo * esz;
        rt_hr_reduce_bufs(ps, p->W, p->dst + lo * esz, hi - lo, p->bf16, p->scale);
    } else
        rt_dma_acc_f32(p->fdst + lo, p->fsrc + lo, hi - lo, p->overwrite);
}

static void *rt_dma_pool_worker(void *arg) {
    RtDmaPool *p = (RtDmaPool *)arg;
    int me = atomic_fetch_add_explicit(&p->joined, 1, memory_order_relaxed);
    if (p->node >= 0) rt_hr_numa_place(NULL, 0, p->node);
    uint_fast64_t seen = 0;
    while (rt_hr_pool_wait_gen(&p->mu, &p->cv, &p->stop, NULL, &p->sleeping, &p->gen, &seen)) {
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
        if (pthread_create(&p->tid[i], NULL, rt_dma_pool_worker, p) != 0) break;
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

static void rt_dma_pool_run(RtDmaPool *p, bool fast_wake) {
    atomic_store_explicit(&p->done, 0, memory_order_relaxed);
    if (fast_wake) {
        atomic_fetch_add_explicit(&p->gen, 1, memory_order_seq_cst);
        if (atomic_load_explicit(&p->sleeping, memory_order_seq_cst) > 0) {
            pthread_mutex_lock(&p->mu);
            pthread_cond_broadcast(&p->cv);
            pthread_mutex_unlock(&p->mu);
        }
    } else {
        pthread_mutex_lock(&p->mu);
        atomic_fetch_add_explicit(&p->gen, 1, memory_order_release);
        pthread_cond_broadcast(&p->cv);
        pthread_mutex_unlock(&p->mu);
    }
    rt_dma_pool_exec_part(p, 0);
    while (atomic_load_explicit(&p->done, memory_order_acquire) < p->n_help) rt_cpu_relax();
}

static void rt_dma_pool_reduce(RtDmaPool *p, const uint8_t *const *srcs, int W, uint8_t *dst, size_t n_elems,
                               bool bf16, float scale) {
    if (W <= 0 || W > RT_DMA_MAX_W) return;
    if (!p->started || p->n_help == 0 || n_elems < 16384u) {
        rt_hr_reduce_bufs(srcs, W, dst, n_elems, bf16, scale);
        return;
    }
    p->mode = 0;
    for (int q = 0; q < W; ++q) p->srcs[q] = srcs[q];
    p->W = W;
    p->dst = dst;
    p->n_elems = n_elems;
    p->scale = scale;
    p->bf16 = bf16;
    rt_dma_pool_run(p, true);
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
    rt_dma_pool_run(p, false);
}

/* Collective Setup Helpers */
static inline const void *rt_dma_stage_all(const void *stage, int W) {
    return (const uint8_t *)stage + RT_DMA_REC_BYTES * (size_t)(W + 1);
}

static bool rt_dma_allgather_rec(RtState *st, RtDistGroup *pg, CUdeviceptr scratch, void *stage, const void *rec,
                                 const char *what, DIST_ERRORS) {
    return rt_dist_nccl_ag_rec(st, pg, scratch, stage, 0, RT_DMA_REC_BYTES * (size_t)(pg->world_size + 1),
                               RT_DMA_REC_BYTES, rec, false, what, DIST_ERR);
}

#define RT_DMA_REC_HDR(r) &(r), (r).magic, &(r).ok, &(r).phase

/* Publish [phase, ok] in the caller's record, then vote: 1 = every rank agrees, 0 = a peer failed, -1 = exchange failed. */
static int rt_dma_vote(RtState *st, RtDistGroup *pg, CUdeviceptr scratch, void *stage, const void *rec,
                       uint32_t magic, uint32_t *rec_ok, uint32_t *rec_phase, uint32_t phase, bool ok,
                       const char *what, DIST_ERRORS) {
    *rec_phase = phase;
    *rec_ok = ok ? 1u : 0u;
    if (!rt_dma_allgather_rec(st, pg, scratch, stage, rec, what, DIST_ERR)) return -1;
    return dma_as_recs_ok(rt_dma_stage_all(stage, pg->world_size), pg->world_size * (int64_t)RT_DMA_REC_BYTES,
                          pg->world_size, magic, phase) != 0;
}

/* Background Workers: FSDP ReduceScatter & Direct CP dK/dV Reduction */

/* Shared worker queue lifecycle & pop/done/push/drain helpers for RS and CP background threads. */
static void rt_dma_q_destroy_sync(RtDmaQueue *q) {
    pthread_mutex_destroy(&q->mu);
    pthread_cond_destroy(&q->cv);
    pthread_cond_destroy(&q->space_cv);
    pthread_cond_destroy(&q->idle_cv);
}

static bool rt_dma_q_start(RtDmaQueue *q, atomic_bool *fault, void *(*fn)(void *), RtDmaChan *c) {
    if (q->started) return true;
    pthread_mutex_init(&q->mu, NULL);
    pthread_cond_init(&q->cv, NULL);
    pthread_cond_init(&q->space_cv, NULL);
    pthread_cond_init(&q->idle_cv, NULL);
    atomic_store_explicit(&q->stop, false, memory_order_relaxed);
    atomic_store_explicit(fault, false, memory_order_relaxed);
    q->head = q->tail = q->inflight = 0;
    rt_dma_pool_init(&q->pool, c->node);
    if (pthread_create(&q->thr, NULL, fn, c) != 0) {
        rt_dma_pool_destroy(&q->pool);
        rt_dma_q_destroy_sync(q);
        return false;
    }
    q->started = true;
    return true;
}

static void rt_dma_q_stop(RtDmaQueue *q) {
    if (q->started) {
        pthread_mutex_lock(&q->mu);
        atomic_store_explicit(&q->stop, true, memory_order_release);
        pthread_cond_broadcast(&q->cv);
        pthread_cond_broadcast(&q->space_cv);
        pthread_mutex_unlock(&q->mu);
        pthread_join(q->thr, NULL);
        rt_dma_q_destroy_sync(q);
        q->started = false;
    }
    rt_dma_pool_destroy(&q->pool);
}

static void rt_dma_q_drain(RtDmaQueue *q) {
    if (!q->started) return;
    pthread_mutex_lock(&q->mu);
    while (q->inflight > 0 || q->head != q->tail) pthread_cond_wait(&q->idle_cv, &q->mu);
    pthread_mutex_unlock(&q->mu);
}

static bool rt_dma_q_pop(RtDmaQueue *q, uint32_t cap, void *arr, size_t elem_sz, void *out) {
    pthread_mutex_lock(&q->mu);
    while (!atomic_load_explicit(&q->stop, memory_order_acquire) && q->head == q->tail)
        pthread_cond_wait(&q->cv, &q->mu);
    if (atomic_load_explicit(&q->stop, memory_order_acquire)) {
        pthread_mutex_unlock(&q->mu);
        return false;
    }
    memcpy(out, (const uint8_t *)arr + (size_t)(q->head % cap) * elem_sz, elem_sz);
    q->head++;
    pthread_cond_signal(&q->space_cv);
    pthread_mutex_unlock(&q->mu);
    return true;
}

static void rt_dma_q_done(RtDmaQueue *q) {
    pthread_mutex_lock(&q->mu);
    if (q->inflight > 0) q->inflight--;
    if (q->inflight == 0 && q->head == q->tail) pthread_cond_broadcast(&q->idle_cv);
    pthread_mutex_unlock(&q->mu);
}

static bool rt_dma_q_wait_slot(RtDmaQueue *q, const atomic_bool *fault, uint32_t cap, RtDistGroup *pg, const char *verb,
                               DIST_ERRORS) {
    pthread_mutex_lock(&q->mu);
    while (!atomic_load_explicit(fault, memory_order_acquire) &&
           !atomic_load_explicit(&q->stop, memory_order_acquire) && q->tail - q->head >= cap)
        pthread_cond_wait(&q->space_cv, &q->mu);
    if (atomic_load_explicit(fault, memory_order_acquire) || atomic_load_explicit(&q->stop, memory_order_acquire)) {
        pthread_mutex_unlock(&q->mu);
        rt_dist_abort_group(pg);
        return rt_dist_errf(DIST_ERR, "ERR_DIST_TIMEOUT", "%s: channel faulted while waiting for worker queue", verb);
    }
    return true;
}

static void rt_dma_q_commit(RtDmaQueue *q) {
    q->tail++;
    q->inflight++;
    pthread_cond_signal(&q->cv);
    pthread_mutex_unlock(&q->mu);
}

/* Execute one planned worker chunk. False means a peer timed out, faulted or the channel is stopping. */
static bool rt_dma_work(RtDmaChan *c, RtDmaQueue *q, atomic_bool *fault, uint8_t *mem, uint64_t deadline, const DmaOp *op,
                        int64_t n, const int64_t *src, bool bf16, float scale) {
    for (const DmaOp *end = op + n; op < end; ++op) {
        const uint8_t *srcs[RT_DMA_MAX_W];
        switch (op->op) {
        case 0:
            for (uint32_t m = (uint32_t)op->host; m; m &= m - 1)
                if (!rt_dma_wait_u64((volatile uint64_t *)(c->map + op->dev) + __builtin_ctz(m), (uint64_t)op->n, deadline, &q->stop, fault))
                    return false;
            break;
        case 1: __atomic_store_n((volatile uint64_t *)(c->map + op->dev), (uint64_t)op->n, __ATOMIC_RELEASE); break;
        case 2:
            for (int i = 0; i < c->W; ++i) srcs[i] = mem + src[i];
            rt_dma_pool_reduce(&q->pool, srcs, c->W, mem + op->host, (size_t)op->n, bf16, scale);
            break;
        case 3: rt_dma_pool_acc(&q->pool, (float *)(mem + op->dev), (const float *)(mem + op->host), (size_t)op->n, op->s != 0); break;
        default: memset(mem + op->dev, 0, (size_t)op->n);
        }
    }
    return true;
}

static void *rt_dma_rs_worker(void *arg) {
    RtDmaChan *c = (RtDmaChan *)arg;
    if (c->node >= 0) rt_hr_numa_place(NULL, 0, c->node);
    RtDmaCtl *ctl = rt_dma_ctl(c);
    RtDmaRsJob job;
    DmaOp ops[8];
    int64_t src[RT_DMA_MAX_W + 1], n = 0;
    while (rt_dma_q_pop(&c->rsq, RT_DMA_RS_MAX_JOBS, c->rs_q, sizeof(job), &job)) {
        uint64_t deadline = (uint64_t)rt_fx_now_ns() + job.timeout_ms * 1000000ull;
        bool ok = !atomic_load_explicit(&c->rs_fault, memory_order_acquire);
        float scale = job.ar_mode == 1 ? 1.0f : 1.0f / (float)c->W;
        for (int64_t k = 0; ok && (n = dma_as_rs_work(DIST_IN(job), k, c->rank | (c->W << 8), DIST_OUT(c->rs_slot_last),
                                                      DIST_OUT(c->rs_slot_ar), DIST_U64(ops), DIST_OUT(src))) != 0; ++k)
            ok = n > 0 && rt_dma_work(c, &c->rsq, &c->rs_fault, c->map, deadline, ops, n, src, job.bf16, scale);
        if (n < 0) atomic_store_explicit(&c->rs_fault, true, memory_order_release);
        if (!ok) { /* A plain stop releases the GPU without reporting a fault. */
            __atomic_store_n(&ctl->rs_go_up[c->rank], UINT64_MAX / 2, __ATOMIC_RELEASE);
            __atomic_store_n(&ctl->rs_go_dn[c->rank], UINT64_MAX / 2, __ATOMIC_RELEASE);
        }
        rt_dma_q_done(&c->rsq);
    }
    return NULL;
}

static void *rt_dma_cp_worker(void *arg) {
    RtDmaChan *c = (RtDmaChan *)arg;
    if (c->node >= 0) rt_hr_numa_place(NULL, 0, c->node);
    RtDmaCpJob job;
    DmaOp ops[7];
    int64_t n = 0;
    while (rt_dma_q_pop(&c->cpq, RT_DMA_CP_MAX_JOBS, c->cp_q, sizeof(job), &job)) {
        uint64_t deadline = (uint64_t)rt_fx_now_ns() + job.timeout_ms * 1000000ull;
        bool ok = !atomic_load_explicit(&c->cp_fault, memory_order_acquire);
        for (int64_t k = 0; ok && (n = dma_as_cp_work(DIST_IN(job), k, c->rank | (c->W << 8), (int64_t)c->cp_kv_stride,
                                                      (int64_t)c->cp_dkv_stride, DIST_U64(ops))) != 0; ++k)
            ok = n > 0 && rt_dma_work(c, &c->cpq, &c->cp_fault, c->cp_map, deadline, ops, n, NULL, false, 0.0f);
        if (n < 0) atomic_store_explicit(&c->cp_fault, true, memory_order_release);
        if (!ok) __atomic_store_n(&rt_dma_ctl(c)->cp_dkv_rdy[c->rank], UINT64_MAX / 2, __ATOMIC_RELEASE);
        rt_dma_q_done(&c->cpq);
    }
    return NULL;
}

/* Channel Lifecycle & Teardown */
static bool rt_dma_faulted(const RtDmaChan *c) {
    return atomic_load_explicit(&c->rs_fault, memory_order_acquire) ||
           atomic_load_explicit(&c->ag_fault, memory_order_acquire) ||
           atomic_load_explicit(&c->cp_fault, memory_order_acquire);
}

static bool rt_dma_sync_chan(RtState *st, RtDmaChan *c) {
    if (!c || c->state != RT_DMA_READY) return true;
    rt_dma_q_drain(&c->rsq);
    rt_dma_q_drain(&c->cpq);
    bool ok = !rt_dma_faulted(c);
    CUstream ss[6] = { c->s_ag_up, c->s_ag_dn, c->s_rs_up, c->s_rs_dn, c->s_cp_up, c->s_cp_dn };
    return (!st || !st->is_cuda || rt_dist_drain_cu(st, ss, 6, NULL)) && ok;
}

static bool rt_dma_cap_free(RtState *st, int pg_id);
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

/* Releases GPU streams parked on cp_dkv_* (and ag / rs_go_* when all=true) after stopping worker threads. */
static void rt_dma_release_waits(RtDmaChan *c, bool all) {
    if (!c->map || c->rank < 0 || c->rank >= RT_DMA_MAX_W) return;
    RtDmaCtl *ctl = rt_dma_ctl(c);
    int r = c->rank;
    volatile uint64_t *ptrs[7] = {
        &ctl->cp_dkv_rdy[r], &ctl->cp_dkv_dn[0][r], &ctl->cp_dkv_dn[1][r],
        &ctl->ag_up[r], &ctl->ag_dn[r], &ctl->rs_go_up[r], &ctl->rs_go_dn[r]
    };
    for (int i = 0; i < (all ? 7 : 3); ++i) __atomic_store_n(ptrs[i], UINT64_MAX / 2u, __ATOMIC_RELEASE);
}

/* release_waits: full teardown only (rt_dma_free). A re-prepare keeps the shared control page, so releasing its
 * semaphores there would leave cp_dkv_rdy / cp_dkv_dn pre-satisfied for the next session's GPU waits. */
static bool rt_dma_cp_free(RtState *st, RtDmaChan *c, bool release_waits) {
    rt_dma_q_stop(&c->cpq);
    if (release_waits) rt_dma_release_waits(c, false);
    CUstream ss[2] = { c->s_cp_up, c->s_cp_dn };
    bool cuda_ok = rt_dist_drain_cu(st, ss, 2, NULL);
    rt_hr_shm_release(c->cp_map, c->cp_bytes, c->cp_reg, c->cp_linked, c->cp_shm_name, cuda_ok);
    c->cp_reg = c->cp_linked = false;
    c->cp_map = NULL;
    c->cp_state = RT_DMA_NONE;
    c->cp_bytes = c->cp_kv_stride = c->cp_dkv_stride = 0;
    return cuda_ok || !st || !st->is_cuda;
}

static bool rt_dma_free(RtState *st, RtDmaChan *c) {
    rt_dma_q_stop(&c->cpq);
    rt_dma_q_stop(&c->rsq);
    bool faulted = rt_dma_faulted(c);
    rt_dma_release_waits(c, true);
    /* Drain all 6 streams before any stream destroy, cuMemFree, or cuMemHostUnregister (which may device-sync). */
    CUstream ss[6] = { c->s_ag_up, c->s_ag_dn, c->s_rs_up, c->s_rs_dn, c->s_cp_up, c->s_cp_dn };
    bool cuda_ok = rt_dist_drain_cu(st, ss, 6, NULL);
    if (cuda_ok) {
        for (int i = 0; i < 6; ++i)
            if (ss[i] && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(ss[i]);
        if (c->scratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(c->scratch);
    }
    rt_hr_shm_release(c->cp_map, c->cp_bytes, c->cp_reg, c->cp_linked, c->cp_shm_name, cuda_ok);
    rt_hr_shm_release(c->map, c->bytes, c->reg, c->linked, c->shm_name, cuda_ok);
    rt_dist_free_host_buf(&c->stage, cuda_ok, !cuda_ok);
    memset(c, 0, sizeof(*c));
    return cuda_ok && !faulted;
}

static bool rt_dma_group_closing(int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return true;
    RtDmaChan *c = &g_dma[pg_id];
    bool ok = !c->st || rt_dma_free(c->st, c);
    return rt_dma_cap_free(NULL, pg_id) && ok;
}

static void rt_dma_cleanup_all(RtState *st) {
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dma[i].state != RT_DMA_NONE || g_dma[i].map || g_dma[i].cp_map)
            rt_dma_free(g_dma[i].st ? g_dma[i].st : st, &g_dma[i]);
        rt_dma_cap_free(st, i);
    }
}

static bool rt_dma_ensure_rs_thread(RtDmaChan *c) { return rt_dma_q_start(&c->rsq, &c->rs_fault, rt_dma_rs_worker, c); }
static bool rt_dma_ensure_cp_thread(RtDmaChan *c) { return rt_dma_q_start(&c->cpq, &c->cp_fault, rt_dma_cp_worker, c); }
static void rt_dma_unlink_shm(const char *name, bool *linked) {
    if (*linked) {
        shm_unlink(name);
        *linked = false;
    }
}

static void rt_dma_setup_oom(RtDistGroup *pg, const char *tag, DIST_ERRORS) {
    rt_nccl_abort_comm(pg);
    rt_dist_abort_group(pg);
    rt_op_errf(DIST_ERR, "ERR_OOM", "%s staging alloc failed", tag);
}

static uint8_t *rt_dma_map_peer_shm(const char *peer_name, const char *prefix, size_t total,
                                    int node, const size_t *offs, const size_t *lens, int n_ranges,
                                    bool zero_ctl, size_t ctl_bytes) {
    char name[64];
    snprintf(name, sizeof(name), "%.*s", (int)(sizeof(name) - 1), peer_name);
    if (!rt_dma_shm_name_ok(name, prefix)) return NULL;
    return rt_hr_shm_map_numa(name, total, 0, node, offs, lens, n_ranges, zero_ctl, ctl_bytes);
}

static int rt_dma_rec_phase1(RtState *st, RtDistGroup *pg, RtDmaChan *c, const char *prefix,
                             uint32_t magic, size_t bytes, size_t prealloc, int64_t aux0, int64_t aux1,
                             char *shm_name, bool *linked, RtDmaRec *rec, DIST_ERRORS) {
    bool r0_ok = (c->rank != 0) ||
                 rt_dist_shm_rank0_create(prefix, pg->pg_id, c->gen, bytes, prealloc, shm_name, linked, NULL);
    int64_t m1 = (int64_t)magic | ((int64_t)c->rank << 32) | (INT64_C(1) << 40) | ((r0_ok ? 1LL : 0LL) << 48);
    (void)w8c_dma_rec_init(DIST_OUT(*rec), m1, aux0, aux1, (const uint8_t *)(c->rank == 0 ? shm_name : ""),
                           c->rank == 0 ? (int64_t)strlen(shm_name) : 0);
    if (!rt_dma_allgather_rec(st, pg, c->scratch, c->stage, rec, "SHM DMA setup", DIST_ERR)) return -1;
    const uint8_t *all = rt_dma_stage_all(c->stage, c->W);
    int64_t ok = (magic == RT_DMA_CP_MAGIC)
        ? dma_as_cp_recs_ok(all, (int64_t)((size_t)c->W * RT_DMA_REC_BYTES), (int64_t)c->W, aux0, aux1)
        : dma_as_recs_ok(all, (int64_t)((size_t)c->W * RT_DMA_REC_BYTES), (int64_t)c->W, (int64_t)magic, 1);
    return ok != 0 ? 1 : 0;
}

static bool rt_dma_setup(RtState *st, RtDistGroup *pg, RtDmaChan *c, DIST_ERRORS) {
    rt_hr_resolve(st);
    uint64_t gen = g_dist_close_gen[pg->pg_id];
    bool rv = false;
    const char *mc_env = getenv("CUDA_DEVICE_MAX_CONNECTIONS");
    bool single_hw_q = (mc_env && *mc_env && atoi(mc_env) <= 1);
    const char *force_dma = getenv("ALIEN_ML_SHM_DMA_FORCE");
    bool skip_nvlink = !(force_dma && strcmp(force_dma, "1") == 0) && rt_os_prefer_p2p(st);
    if (single_hw_q || skip_nvlink || !g_hrg.wait64 || !g_hrg.write64 || !g_osg.cuMemHostRegister || !g_osg.cuMemHostUnregister ||
        !g_osg.cuMemHostGetDevicePointer || !g_osg.cuMemHostAlloc || !g_osg.cuMemFreeHost ||
        pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W) {
        rv = true;
        goto mark_failed;
    }
    if ((c->map || c->state != RT_DMA_NONE) && !rt_dma_free(c->st ? c->st : st, c))
        return rt_dist_errf(DIST_ERR, "ERR_SESSION_POISONED", "DMA drain failed");
    c->st = st;
    c->W = pg->world_size;
    c->rank = pg->rank;
    c->node = rt_hr_numa_node(st);
    c->gen = gen;
    c->state = RT_DMA_FAILED;
    c->bytes = rt_dma_total_bytes(c->W);

    size_t W = (size_t)c->W;
    if (st->cu.cuMemAlloc_v2(&c->scratch, RT_DMA_REC_BYTES * (W + 1)) != CUDA_SUCCESS ||
        g_osg.cuMemHostAlloc(&c->stage, 2u * RT_DMA_REC_BYTES * (W + 1), 0u) != CUDA_SUCCESS) {
        rt_dma_setup_oom(pg, "SHM DMA setup", DIST_ERR);
        goto fail;
    }

    RtDmaRec rec;
    int p1 = rt_dma_rec_phase1(st, pg, c, "/alien-dma-", RT_DMA_MAGIC, c->bytes, RT_DMA_CTL_BYTES,
                               0, 0, c->shm_name, &c->linked, &rec, DIST_ERR);
    if (p1 < 0) goto fail;
    const RtDmaRec *all = (const RtDmaRec *)rt_dma_stage_all(c->stage, c->W);
    size_t ranges[2][3 + RT_DMA_RS_DEPTH];
    if (p1 > 0 && !dma_as_setup_ranges(c->W, c->rank, DIST_OUT(ranges)))
        c->map = rt_dma_map_peer_shm(all[0].shm_name, "/alien-dma-", c->bytes, c->node,
                                     ranges[0], ranges[1], 3 + RT_DMA_RS_DEPTH, pg->rank == 0, RT_DMA_CTL_BYTES);
    int p2 = rt_dma_vote(st, pg, c->scratch, c->stage, RT_DMA_REC_HDR(rec), 2, p1 > 0 && c->map != NULL, "SHM DMA setup", DIST_ERR);
    if (p2 < 0) goto fail;
    bool lok = (p2 > 0) && g_osg.cuMemHostRegister(c->map, c->bytes, 0x1u | 0x2u) == CUDA_SUCCESS;
    c->reg = lok;
    lok = lok && g_osg.cuMemHostGetDevicePointer(&c->dev, c->map, 0) == CUDA_SUCCESS;
    CUstream *ss[6] = { &c->s_ag_up, &c->s_ag_dn, &c->s_rs_up, &c->s_rs_dn, &c->s_cp_up, &c->s_cp_dn };
    for (int i = 0; lok && i < 6; ++i) lok = (st->cu.cuStreamCreate(ss[i], 0x1u) == CUDA_SUCCESS);
    lok = lok && rt_dma_ensure_rs_thread(c);
    int p3 = rt_dma_vote(st, pg, c->scratch, c->stage, RT_DMA_REC_HDR(rec), 3, lok, "SHM DMA setup", DIST_ERR);
    if (p3 < 0) goto fail;
    rt_dma_unlink_shm(c->shm_name, &c->linked);
    if (p3 == 0) {
        rv = true;
        goto fail;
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
fail:
    rt_dma_free(st, c);
mark_failed:
    c->state = RT_DMA_FAILED;
    c->gen = gen;
    c->st = st;
    return rv;
}

static bool rt_dma_check_pg_owner(RtState *st, RtDistGroup *pg, const char *verb, DIST_ERRORS) {
    if (pg->owner && pg->owner != st) return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "%s: pg_id %d belongs to another session", verb, pg->pg_id);
    return true;
}

static bool rt_dma_ensure_chan(RtState *st, RtDistGroup *pg, RtDmaChan **out, DIST_ERRORS) {
    RtDmaChan *c = &g_dma[pg->pg_id];
    if ((c->state == RT_DMA_READY || c->state == RT_DMA_FAILED) && c->gen == g_dist_close_gen[pg->pg_id]) {
        if (c->st && c->st != st)
            return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "SHM DMA: pg_id %d belongs to another session", pg->pg_id);
    } else if (!rt_dma_setup(st, pg, c, DIST_ERR)) {
        return false;
    }
    *out = (c->state == RT_DMA_READY) ? c : NULL;
    return true;
}

/* Shared prologue for SHM_DMA_{AG,RS,AR}_ASYNC: checks session, streams, live owned NCCL pg, CUDA handles, dtype, events. */
static bool rt_dma_coll_prologue(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h, int wait_eid, int done_eid,
                                 const char *verb, RtCudaStreamsState **ss_out, RtDistGroup **pg_out,
                                 RtSlot **in_out, RtSlot **out_out, DIST_ERRORS) {
    if (!rt_fsdp_check_session(st, DIST_ERR)) return false;
    RtCudaStreamsState *ss = rt_streams_ensure(st, DIST_ERR);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, DIST_ERR);
    if (!pg || !rt_dma_check_pg_owner(st, pg, verb, DIST_ERR)) return false;
    RtSlot *s_in = rt_lookup_handle(st, in_h);
    RtSlot *s_out = rt_lookup_handle(st, out_h);
    if (!s_in || !s_out || !s_in->is_cuda || !s_out->is_cuda)
        return rt_dist_errf(DIST_ERR, "ERR_STALE_HANDLE", "%s: stale or non-CUDA handle", verb);
    if (!rt_fsdp_check_dtype(s_in, s_out, DIST_ERR)) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "%s: requires active NCCL process group", verb);
    if (!rt_streams_check_event_pair(ss, wait_eid, done_eid, DIST_ERR)) return false;
    *ss_out = ss;
    *pg_out = pg;
    *in_out = s_in;
    *out_out = s_out;
    return true;
}

/* Push job to background AVX-512 reducer BEFORE enqueueing GPU stream ops so rs_thr
 * pre-releases rs_go_up and stays deadlock-free even under compute-sanitizer initcheck
 * (which synchronizes cuMemcpyAsync calls synchronously on the calling thread). */
static bool rt_dma_rs_enqueue(RtDistGroup *pg, RtDmaChan *c, uint64_t nch, size_t bytes, size_t chsz,
                              int ar_mode, bool bf16, int64_t tmo_ms, const char *verb, uint64_t *g0_out,
                              DIST_ERRORS) {
    if (!rt_dma_q_wait_slot(&c->rsq, &c->rs_fault, RT_DMA_RS_MAX_JOBS, pg, verb, DIST_ERR)) return false;
    uint64_t g0 = c->rs_gseq + 1u;
    c->rs_gseq += nch;
    RtDmaRsJob *j = &c->rs_q[c->rsq.tail % RT_DMA_RS_MAX_JOBS];
    int64_t mbt = (int64_t)ar_mode | ((bf16 ? 1LL : 0LL) << 8) | (tmo_ms << 16);
    (void)w8c_dma_rs_job_init(DIST_OUT(*j), (int64_t)g0, (int64_t)nch, (int64_t)bytes, (int64_t)chsz, mbt);
    rt_dma_q_commit(&c->rsq);
    *g0_out = g0;
    return true;
}

static bool rt_dma_fault_err(atomic_bool *flag, const char *verb, const char *what, DIST_ERRORS) {
    atomic_store_explicit(flag, true, memory_order_release);
    return rt_dist_errf(DIST_ERR, "ERR_CUDA", "%s: %s failed", verb, what);
}

/* Execute planned driver calls in order. Kernel arguments are read through 8-byte little-endian slots.
 * Returns NULL, or the name of the call that failed. */
static const char *rt_dma_exec(CudaApi *cu, const CUstream *ss, const CUfunction *fn, const DmaOp *op, int64_t n,
                               uint64_t (*args)[17]) {
    for (const DmaOp *end = op + n; op < end; ++op) {
        CUstream s = ss[op->s];
        CUdeviceptr d = (CUdeviceptr)op->dev;
        void *h = (void *)(uintptr_t)op->host, *p[17];
        if (op->op == 2) {
            if (cu->cuMemcpyDtoHAsync_v2(h, d, (size_t)op->n, s) != CUDA_SUCCESS) return "D2H upload";
        } else if (op->op == 3) {
            if (cu->cuMemcpyHtoDAsync_v2(d, h, (size_t)op->n, s) != CUDA_SUCCESS) return "H2D download";
        } else if (op->op == 4) {
            for (int i = 0; i < (int)(op->host >> 8); ++i) p[i] = &args[op->host & 255][i];
            if (cu->cuLaunchKernel(fn[op->dev], (unsigned)op->n, 1u, 1u, (unsigned)(op->n >> 32), 1u, 1u, 0u, s, p, NULL) != CUDA_SUCCESS)
                return "kernel launch";
        } else if (op->op == 1) {
            if (g_hrg.write64(s, d, (uint64_t)op->n, 0u) != CUDA_SUCCESS) return "write64";
        } else {
            for (uint32_t m = (uint32_t)op->host; m; m &= m - 1)
                if (g_hrg.wait64(s, d + 8u * (unsigned)__builtin_ctz(m), (uint64_t)op->n, 0u) != CUDA_SUCCESS) return "wait64";
        }
    }
    return NULL;
}

/* Run a graph-safe program in chunk order. Returns whether every driver call succeeded. */
static bool rt_dma_run(CudaApi *cu, const DmaRun *run, const CUstream *ss, const CUfunction *fn) {
    DmaOp ops[20];
    uint64_t args[10][17];
    for (int64_t k = 0, n = 1; n && n < 256; ++k) {
        n = dma_as_ops(DIST_IN(*run), k, DIST_U64(ops), DIST_U64(args));
        if (n < 0 || rt_dma_exec(cu, ss, fn, ops, n & 255, args)) return false;
    }
    return true;
}

static bool rt_dma_check_fault(RtDistGroup *pg, const atomic_bool *flag, bool extra_fail, const char *verb,
                               DIST_ERRORS) {
    if (!atomic_load_explicit(flag, memory_order_acquire) && !extra_fail) return true;
    if (pg) rt_dist_abort_group(pg);
    return rt_dist_errf(DIST_ERR, "ERR_DIST_TIMEOUT", "%s: channel faulted on prior collective", verb);
}

/* 1. SHM_DMA_AG_ASYNC: Full-Duplex Pipelined Host-SHM DMA AllGather */
static bool rt_dma_ag_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h, int wait_eid, int done_eid,
                            DIST_ERRORS) {
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    RtSlot *s_in = NULL, *s_out = NULL;
    if (!rt_dma_coll_prologue(st, pg_id, in_h, out_h, wait_eid, done_eid, "SHM_DMA_AG_ASYNC",
                              &ss, &pg, &s_in, &s_out, DIST_ERR)) return false;
    int W = pg->world_size;
    if (dma_as_validate_ag_rs(0, W, s_in->numel, s_out->numel, 0) != 0)
        return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "SHM_DMA_AG_ASYNC: out.numel must equal in.numel * W");
    RtDmaChan *c = NULL;
    DmaLanes lanes;
    if (dma_as_lanes(0, W, pg->rank, s_in->nbytes, DIST_OUT(lanes)) > 0 && !rt_dma_ensure_chan(st, pg, &c, DIST_ERR)) return false;
    if (!c) return rt_fsdp_ag_async(st, pg_id, in_h, out_h, wait_eid, done_eid, DIST_ERR);
    if (!rt_dma_check_fault(pg, &c->ag_fault, false, "SHM_DMA_AG_ASYNC", DIST_ERR)) return false;
    if (!rt_streams_wait_event_on(st, ss, c->s_ag_up, wait_eid, DIST_ERR) ||
        !rt_streams_wait_event_on(st, ss, c->s_ag_dn, wait_eid, DIST_ERR)) return false;

    CudaApi *cu = &st->cu;
    size_t bytes = s_in->nbytes;
    DmaLane *v = lanes.v;
    CUdeviceptr up = c->dev + offsetof(RtDmaCtl, ag_up), dn = c->dev + offsetof(RtDmaCtl, ag_dn);
    if (cu->cuMemcpyDtoDAsync_v2(s_out->dev_ptr + v->tensor, s_in->dev_ptr, bytes, c->s_ag_dn) != CUDA_SUCCESS)
        return rt_dma_fault_err(&c->ag_fault, "SHM_DMA_AG_ASYNC", "local D2D copy", DIST_ERR);
    int64_t rw = c->rank | ((int64_t)W << 16);
    W8cDmaAgChunk ck;
    for (int64_t k = 0;; ++k) {
        if (w8c_dma_ag_chunk_plan(c->ag_gseq, k, bytes, rw, DIST_OUT(ck)) <= 0)
            return rt_dma_fault_err(&c->ag_fault, "SHM_DMA_AG_ASYNC", "chunk plan", DIST_ERR);
        uint8_t *slot = c->map + ck.slot * RT_DMA_AG_CHUNK;
        if (ck.has_prev) for (int q = 1; q < W; ++q)
            if (g_hrg.wait64(c->s_ag_up, dn + v[q].ctl, ck.prev, 0) != CUDA_SUCCESS)
                return rt_dma_fault_err(&c->ag_fault, "SHM_DMA_AG_ASYNC", "wait64(ag_dn)", DIST_ERR);
        if (cu->cuMemcpyDtoHAsync_v2(slot + v->shm, s_in->dev_ptr + ck.off, ck.clen, c->s_ag_up) != CUDA_SUCCESS ||
            g_hrg.write64(c->s_ag_up, up + v->ctl, ck.g, 0) != CUDA_SUCCESS)
            return rt_dma_fault_err(&c->ag_fault, "SHM_DMA_AG_ASYNC", "D2H upload", DIST_ERR);
        for (int q = 1; q < W; ++q)
            if (g_hrg.wait64(c->s_ag_dn, up + v[q].ctl, ck.g, 0) != CUDA_SUCCESS ||
                cu->cuMemcpyHtoDAsync_v2(s_out->dev_ptr + v[q].tensor + ck.off, slot + v[q].shm, ck.clen, c->s_ag_dn) != CUDA_SUCCESS)
                return rt_dma_fault_err(&c->ag_fault, "SHM_DMA_AG_ASYNC", "H2D download", DIST_ERR);
        if (g_hrg.write64(c->s_ag_dn, dn + v->ctl, ck.g, 0) != CUDA_SUCCESS)
            return rt_dma_fault_err(&c->ag_fault, "SHM_DMA_AG_ASYNC", "write64(ag_dn)", DIST_ERR);
        if (k + 1 == ck.nch) break;
    }
    /* Join local uploads before done_eid permits the caller to overwrite the input. */
    if (g_hrg.wait64(c->s_ag_dn, up + v->ctl, ck.g, 0) != CUDA_SUCCESS)
        return rt_dma_fault_err(&c->ag_fault, "SHM_DMA_AG_ASYNC", "wait64(self ag_up)", DIST_ERR);
    c->ag_gseq = ck.g;
    return rt_streams_record_event_on(st, ss, c->s_ag_dn, done_eid, DIST_ERR);
}

/* 2. SHM_DMA_RS_ASYNC & SHM_DMA_AR_ASYNC: Full-Duplex Host-SHM DMA RS / AR
 *    RS: Balanced 8/8 D2H + 1/8 BF16/F32 H2D, zero GPU kernel launches.
 *    AR: Exact 1.0x S D2H + 1.0x S H2D full duplex, deterministic FP32 AVX-512. */

static bool rt_dma_rs_ar_submit(RtState *st, RtCudaStreamsState *ss, RtDistGroup *pg, RtDmaChan *c,
                                const RtSlot *s_in, RtSlot *s_out, const W8cDmaRsPlan *pl, size_t chsz,
                                int ar_mode, int wait_eid, int done_eid, const char *verb, DIST_ERRORS) {
    if (!rt_dma_check_fault(pg, &c->rs_fault, !c->rsq.started, verb, DIST_ERR)) return false;
    DmaLanes lanes;
    int64_t uploads = dma_as_lanes(ar_mode ? 2 : 1, c->W, c->rank, pl->bytes, DIST_OUT(lanes));
    if (uploads <= 0) return rt_dma_fault_err(&c->rs_fault, verb, "lane plan", DIST_ERR);
    if (!rt_streams_wait_event_on(st, ss, c->s_rs_up, wait_eid, DIST_ERR)) return false;
    bool bf16 = (s_in->dtype == DT_BF16);
    uint64_t g0 = 0;
    if (!rt_dma_rs_enqueue(pg, c, (uint64_t)pl->nch, (size_t)pl->bytes, chsz, ar_mode, bf16, pl->tmo_ms,
                           verb, &g0, DIST_ERR)) return false;
    CudaApi *cu = &st->cu;
    CUdeviceptr dev_go_up = c->dev + (size_t)pl->dev_go_up, dev_up = c->dev + (size_t)pl->dev_up;
    CUdeviceptr dev_go_dn = c->dev + (size_t)pl->dev_go_dn, dev_dn = c->dev + (size_t)pl->dev_dn;
    int64_t fl = (int64_t)c->rank | ((int64_t)c->W << 8) | ((int64_t)ar_mode << 16) | ((bf16 ? 1 : 0) << 24);
    for (int64_t k = 0; k < pl->nch; ++k) {
        W8cDmaRsStep stp;
        if (w8c_dma_rs_chunk_step((int64_t)g0, k, pl->bytes, (int64_t)chsz, fl, 0, DIST_OUT(stp)) != 0 ||
            g_hrg.wait64(c->s_rs_up, dev_go_up, (uint64_t)stp.g, 0u) != CUDA_SUCCESS)
            return rt_dma_fault_err(&c->rs_fault, verb, "wait64(rs_go_up)", DIST_ERR);
        size_t off = (size_t)pl->byte_off + (size_t)stp.off;
        uint8_t *slot = c->map + stp.slot * RT_DMA_RS_CHUNK;
        for (int q = 0; q < uploads; ++q)
            if (cu->cuMemcpyDtoHAsync_v2(slot + lanes.v[q].shm, s_in->dev_ptr + lanes.v[q].tensor + off,
                                         stp.clen, c->s_rs_up) != CUDA_SUCCESS)
                return rt_dma_fault_err(&c->rs_fault, verb, ar_mode ? "D2H upload" : "D2H", DIST_ERR);
        if (g_hrg.write64(c->s_rs_up, dev_up, (uint64_t)stp.g, 0u) != CUDA_SUCCESS ||
            g_hrg.wait64(c->s_rs_dn, dev_go_dn, (uint64_t)stp.g, 0u) != CUDA_SUCCESS ||
            cu->cuMemcpyHtoDAsync_v2(s_out->dev_ptr + off, slot + lanes.result, stp.clen, c->s_rs_dn) != CUDA_SUCCESS ||
            g_hrg.write64(c->s_rs_dn, dev_dn, (uint64_t)stp.g, 0u) != CUDA_SUCCESS)
            return rt_dma_fault_err(&c->rs_fault, verb, "H2D download", DIST_ERR);
    }
    return rt_streams_record_event_on(st, ss, c->s_rs_dn, done_eid, DIST_ERR);
}

/* Validate before touching a channel. Keep the full-width NCCL slice for non-DMA worlds. */
static bool rt_dma_reduce_async(RtState *st, int pg_id, uint64_t in_h, uint64_t out_h, const char *op,
                                bool slice, int64_t off, int64_t n, int wait, int done, DIST_ERRORS) {
    bool ar = op != NULL;
    const char *verb = ar ? "SHM_DMA_AR_ASYNC" : "SHM_DMA_RS_ASYNC";
    if (ar && st && st->is_cuda && st->cu.is_capturing)
        return rt_dist_errf(DIST_ERR, "ERR_CAPTURE", "%s cannot run during CUDA Graph capture", verb);
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    RtSlot *in = NULL, *out = NULL;
    if (!rt_dma_coll_prologue(st, pg_id, in_h, out_h, wait, done, verb, &ss, &pg, &in, &out, DIST_ERR)) return false;
    int mode = ar ? 1 + (int)dist_as_parse_redop((const uint8_t *)op, strnlen(op, 5), 0) : 0;
    if (ar && !mode) return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "%s: op must be sum or mean", verb);
    int64_t req[] = {pg->world_size, pg->rank, in->dtype == DT_BF16, ar, slice, in->numel, out->numel, off, n, in == out};
    int64_t a[4], rc = dma_as_reduce_args(DIST_IN(req), DIST_OUT(a));
    W8cDmaRsPlan pl;
    if (rc || w8c_dma_rs_ar_plan(a[0], a[1], a[2], a[3], pg->timeout_ms, DIST_OUT(pl))) {
        const char *msg = "slice range overflow";
        if (rc == -1) msg = ar ? "in/out numel mismatch" : "in.numel must be divisible by W, out.numel == in.numel/W";
        if (rc == -2) msg = ar ? "slice range out of bounds" : "input and output must not alias";
        return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "%s: %s", verb, msg);
    }
    RtDmaChan *c = NULL;
    if (pl.use_dma && !rt_dma_ensure_chan(st, pg, &c, DIST_ERR)) return false;
    if (c) return rt_dma_rs_ar_submit(st, ss, pg, c, in, out, &pl, a[3], mode, wait, done, verb, DIST_ERR);
    if (!ar) return rt_fsdp_rs_async(st, pg_id, in_h, out_h, wait, done, DIST_ERR);
    if (pl.is_full_slice) return rt_streams_nccl_async_op(st, 1, pg_id, in_h, out_h, op, 0, wait, done, DIST_ERR);
    return rt_streams_lane_launch(st, ss, pg, 1, in->dev_ptr + pl.byte_off, out->dev_ptr + pl.byte_off, a[2],
                                  in->dtype == DT_BF16 ? ncclBfloat16 : ncclFloat32, mode == 2 ? ncclAvg : ncclSum,
                                  0, wait, done, true, DIST_ERR);
}

static bool rt_dma_ar_async(RtState *st, int pg, uint64_t in, uint64_t out, const char *op, bool slice,
                            int64_t off, int64_t n, int wait, int done, DIST_ERRORS) {
    return rt_dma_reduce_async(st, pg, in, out, op, slice, off, n, wait, done, DIST_ERR);
}

/* 3. Direct Host-SHM Context-Parallel KV Broadcast & dK/dV Reduction */
static bool rt_dma_cp_prepare(RtState *st, int pg_id, size_t kv_bytes, size_t dkv_bytes, int *ready_out, DIST_ERRORS) {
    *ready_out = 0;
    if (!rt_fsdp_check_session(st, DIST_ERR)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, DIST_ERR);
    if (!pg || !pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "SHM_CP_PREPARE requires active NCCL process group");
    if (!rt_dma_check_pg_owner(st, pg, "SHM_CP_PREPARE", DIST_ERR)) return false;
    if (pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W) return true;
    RtDmaChan *c = NULL;
    if (!rt_dma_ensure_chan(st, pg, &c, DIST_ERR)) return false;
    if (!c) return true;

    uint64_t cp_plan[3] = {0, 0, 0};
    if (dma_as_cp_prepare_plan((int64_t)c->W, (int64_t)kv_bytes, (int64_t)dkv_bytes, (uint8_t *)cp_plan, 24) != 0)
        return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "SHM_CP_PREPARE: total SHM size overflow");
    size_t kv_st = (size_t)cp_plan[0], dkv_st = (size_t)cp_plan[1], total = (size_t)cp_plan[2];
    if (!rt_dma_check_fault(NULL, &c->cp_fault, false, "SHM_CP_PREPARE", DIST_ERR)) return false;
    if (c->cp_state == RT_DMA_READY && c->cp_kv_stride >= kv_st && c->cp_dkv_stride >= dkv_st) {
        *ready_out = 1;
        return true;
    }
    if (!rt_dma_sync_chan(st, c)) return rt_dist_errf(DIST_ERR, "ERR_DIST_TIMEOUT", "SHM_CP_PREPARE: channel sync failed before re-prepare");
    if (!rt_dma_cp_free(st, c, false)) return rt_dist_errf(DIST_ERR, "ERR_SESSION_POISONED", "SHM_CP_PREPARE: cp channel teardown poisoned session");

    c->cp_kv_stride = kv_st;
    c->cp_dkv_stride = dkv_st;
    c->cp_bytes = total;

    bool rv = false;
    RtDmaRec rec;
    int p1 = rt_dma_rec_phase1(st, pg, c, "/alien-cp-", RT_DMA_CP_MAGIC, total, 0u,
                               (int64_t)kv_st, (int64_t)dkv_st, c->cp_shm_name, &c->cp_linked, &rec, DIST_ERR);
    if (p1 < 0) goto fail;
    const RtDmaRec *all = (const RtDmaRec *)rt_dma_stage_all(c->stage, c->W);
    if (p1 > 0) {
        size_t offs[3] = { (size_t)dma_as_offset(6, (int64_t)kv_st, c->rank, 0, 0),
                           (size_t)dma_as_offset(7, c->W, (int64_t)kv_st, (int64_t)dkv_st, c->rank),
                           (size_t)dma_as_offset(8, c->W, (int64_t)kv_st, (int64_t)dkv_st, c->rank) };
        size_t lens[3] = { 2u * kv_st, 2u * dkv_st, dkv_st };
        c->cp_map = rt_dma_map_peer_shm(all[0].shm_name, "/alien-cp-", total, c->node, offs, lens, 3, false, 0);
    }
    int p2 = rt_dma_vote(st, pg, c->scratch, c->stage, RT_DMA_REC_HDR(rec), 2, p1 > 0 && c->cp_map != NULL, "SHM DMA setup", DIST_ERR);
    if (p2 < 0) goto fail;
    bool lok = (p2 > 0) && g_osg.cuMemHostRegister(c->cp_map, total, 0x1u) == CUDA_SUCCESS;
    c->cp_reg = lok;
    lok = lok && rt_dma_ensure_cp_thread(c);
    int p3 = rt_dma_vote(st, pg, c->scratch, c->stage, RT_DMA_REC_HDR(rec), 3, lok, "SHM DMA setup", DIST_ERR);
    if (p3 < 0) goto fail;
    rt_dma_unlink_shm(c->cp_shm_name, &c->cp_linked);
    if (p3 == 0) {
        rv = true;
        goto fail;
    }
    c->cp_state = RT_DMA_READY;
    *ready_out = 1;
    return true;
fail:
    rt_dma_cp_free(st, c, false);
    c->cp_state = RT_DMA_FAILED;
    return rv;
}

/* Validates session, live process group ownership, generation, readiness, and fault state for SHM_CP_* verbs. */
static RtDmaChan *rt_dma_get_cp_chan(RtState *st, int pg_id, const char *verb, RtDistGroup **pg_out, DIST_ERRORS) {
    if (!rt_fsdp_check_session(st, DIST_ERR)) return NULL;
    RtDistGroup *pg = rt_dist_get_group(pg_id, DIST_ERR);
    if (!pg || !rt_dma_check_pg_owner(st, pg, verb, DIST_ERR)) return NULL;
    RtDmaChan *c = &g_dma[pg_id];
    if (c->state != RT_DMA_READY || c->cp_state != RT_DMA_READY || c->gen != g_dist_close_gen[pg_id] || c->st != st) {
        rt_op_errf(DIST_ERR, "ERR_INVALID_ARG", "%s: channel not prepared", verb);
        return NULL;
    }
    if (!rt_dma_check_fault(pg, &c->cp_fault, false, verb, DIST_ERR)) return NULL;
    if (pg_out) *pg_out = pg;
    return c;
}

/* Context-parallel transfers: 0 = KV put, 1 = KV get, 2 = KV done, 3 = dKV put, 4 = dKV get. a0 is the KV slot
 * or dKV destination, a1 the KV source or dKV step. Slot and count checks precede the CUDA session check. */
static bool rt_dma_cp_xfer(RtState *st, int op, int pg_id, int a0, int a1, int wait_eid, int done_eid, int n,
                           const uint64_t *hs, const char *verb, DIST_ERRORS) {
    if (op == 2) n = 0;
    else if (!dma_as_cp_direction(op, a0, n))
        return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "%s: bad slot or tensor count", verb);
    RtCudaStreamsState *ss = op == 2 ? NULL : rt_streams_ensure(st, DIST_ERR);
    RtDmaChan *c = op == 2 || ss ? rt_dma_get_cp_chan(st, pg_id, verb, NULL, DIST_ERR) : NULL;
    if (!c) return false;
    DmaCpRun run = { op, c->rank, c->W, (int64_t)c->cp_kv_stride, (int64_t)c->cp_dkv_stride, a0, a1, n, (int64_t)c->dev,
                     (intptr_t)c->cp_map, { c->cp_kv_gen[0], c->cp_kv_gen[1], c->cp_dkv_seq, c->cp_dkv_job_gen } };
    DmaOp ops[12];
    int64_t tens[4][3];
    for (int i = 0; i < n; ++i) {
        const RtSlot *t = rt_lookup_live(st, hs[i], false, true);
        tens[i][0] = t ? (int64_t)t->dev_ptr : 0;
        tens[i][1] = t ? (int64_t)t->nbytes : 0;
        tens[i][2] = t ? (t->is_cuda ? 1 : 0) | (t->dtype == DT_F32 ? 2 : 0) : 0;
    }
    int64_t cnt = dma_as_cp_ops(DIST_IN(run), (const uint8_t *)tens, n * INT64_C(24), DIST_U64(ops));
    if (cnt == -1) return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "%s: invalid src/dst/step or missing prerequisite", verb);
    CUstream both[2] = { c->s_cp_up, c->s_cp_dn }, s = op == 0 || op == 3 ? both[0] : both[1];
    if (op != 2 && !rt_streams_check_event_pair(ss, wait_eid, done_eid, DIST_ERR)) return false;
    int bad_i = cnt < 0 ? (int)(-16 - cnt) : n;
    for (int i = 0; i < bad_i; ++i) (void)rt_lookup_handle(st, hs[i]);
    if (cnt < 0)
        return rt_dist_errf(DIST_ERR, rt_lookup_handle(st, hs[bad_i]) ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE",
                            "%s: bad tensor slot %d", verb, bad_i);
    if (op != 2 && !rt_streams_wait_event_on(st, ss, s, wait_eid, DIST_ERR)) return false;
    const char *bad = rt_dma_exec(&st->cu, both, NULL, ops, cnt, NULL);
    if (bad) return rt_dma_fault_err(&c->cp_fault, verb, bad, DIST_ERR);
    if (op == 0) c->cp_kv_gen[a0]++;
    else if (op == 3) c->cp_dkv_seq++;
    return op == 2 || rt_streams_record_event_on(st, ss, s, done_eid, DIST_ERR);
}

static bool rt_dma_cp_dkv_start(RtState *st, int pg_id, int n_steps, size_t unit_elems, DIST_ERRORS) {
    RtDistGroup *pg = NULL;
    RtDmaChan *c = rt_dma_get_cp_chan(st, pg_id, "SHM_CP_DKV_START", &pg, DIST_ERR);
    if (!c) return false;
    int64_t tmo = pg->timeout_ms > 0 ? (int64_t)pg->timeout_ms : 60000;
    int64_t wnt = (int64_t)c->W | ((int64_t)(n_steps & 0xff) << 8) | (tmo << 16);
    RtDmaCpJob job;
    if (!c->cpq.started || n_steps < 1 || n_steps >= c->W ||
        w8c_dma_cp_dkv_job_init(wnt, (int64_t)unit_elems, (int64_t)c->cp_dkv_stride,
                                (int64_t)c->cp_dkv_job_gen, (int64_t)c->cp_dkv_seq, DIST_OUT(job)) != 0)
        return rt_dist_errf(DIST_ERR, "ERR_INVALID_ARG", "SHM_CP_DKV_START: invalid channel or shape");
    if (!rt_dma_q_wait_slot(&c->cpq, &c->cp_fault, RT_DMA_CP_MAX_JOBS, pg, "SHM_CP_DKV_START", DIST_ERR)) return false;
    c->cp_dkv_job_gen = job.gen;
    c->cp_q[c->cpq.tail % RT_DMA_CP_MAX_JOBS] = job;
    rt_dma_q_commit(&c->cpq);
    return true;
}

/* RPC Dispatcher: Returns 1 = OK, -1 = ERROR, 0 = unknown verb */
static int rt_dma_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t payload_sz,
                               DIST_ERRORS) {
    if (strncmp(verb, "SHM_", 4) != 0) return 0;
    payload[0] = '\0';
    size_t vn = strnlen(verb, 32);
    if (vn == 32) return 0;
    char tbuf[512] = {0};
    char *pbuf = tbuf;
    size_t tlen = 0;
    uint32_t spans[24] = {0};
    bool packed = rt_w8c_pack_toks(toks, ntoks, tbuf, sizeof(tbuf), &pbuf, &tlen, spans, 12);
    W8cDmaCmd cmd;
    int64_t vid = w8c_dma_parse_verb((const uint8_t *)verb, (int64_t)vn, (const uint8_t *)pbuf, (int64_t)tlen,
                                     (const uint8_t *)spans, (int64_t)sizeof(spans), packed ? ntoks : -1,
                                     DIST_OUT(cmd));
    if (pbuf != tbuf) free(pbuf);
    if (vid == 0) return 0;
    if (cmd.verb_id >= 4 && st && st->is_cuda && st->cu.is_capturing) {
        rt_op_errf(DIST_ERR, "ERR_CAPTURE", "%s cannot run during CUDA Graph capture", verb);
        return -1;
    }
    static const char *const errs[11] = {
        "pg in_h out_h wait_eid done_eid", "pg in_h out_h wait_eid done_eid",
        "pg in_h out_h op wait_eid done_eid [elem_off numel]", "pg_id", "pg kv_bytes dkv_bytes",
        "pg slot wait_eid done_eid n h0 ...", "pg src slot wait_eid done_eid n h0 ...", "pg slot",
        "pg n_steps unit_elems", "pg dst step wait_eid done_eid n h0 ...", "pg wait_eid done_eid n h0 ..."
    };
    if (vid < 0) {
        rt_op_errf(DIST_ERR, "ERR_PARSE", "%s expects %s", verb, errs[-vid - 1]);
        return -1;
    }
    int pg = (int)cmd.pg_id, i0 = (int)cmd.a0, i1 = (int)cmd.a1, i2 = (int)cmd.a2, i3 = (int)cmd.a3, i4 = (int)cmd.a4;
    uint64_t u0 = (uint64_t)cmd.a0, u1 = (uint64_t)cmd.a1;
    uint64_t hs[4] = { (uint64_t)cmd.h0, (uint64_t)cmd.h1, (uint64_t)cmd.h2, (uint64_t)cmd.h3 };
    switch ((int)vid) {
    case 1: return rt_dma_ag_async(st, pg, u0, u1, i2, i3, DIST_ERR) ? 1 : -1;
    case 2: return rt_dma_reduce_async(st, pg, u0, u1, NULL, false, 0, 0, i2, i3, DIST_ERR) ? 1 : -1;
    case 3: return rt_dma_ar_async(st, pg, u0, u1, toks[6], cmd.a4 != 0, cmd.a5, cmd.a6, i2, i3, DIST_ERR) ? 1 : -1;
    case 4:
        if ((g_dma[pg].st && g_dma[pg].st != st) ||
            (g_dist_groups[pg].active && g_dist_groups[pg].owner && g_dist_groups[pg].owner != st)) {
            rt_op_errf(DIST_ERR, "ERR_INVALID_ARG", "SHM_DMA_SYNC: pg_id %d belongs to another session", pg);
            return -1;
        }
        if (!rt_dma_sync_chan(st, &g_dma[pg])) {
            rt_op_errf(DIST_ERR, "ERR_DIST_TIMEOUT", "SHM_DMA_SYNC detected peer fault or CUDA stream error");
            return -1;
        }
        return 1;
    case 5: {
        int ready = 0;
        if (!rt_dma_cp_prepare(st, pg, (size_t)cmd.a0, (size_t)cmd.a1, &ready, DIST_ERR)) return -1;
        snprintf(payload, payload_sz, "%d", ready);
        return 1;
    }
    case 6: return rt_dma_cp_xfer(st, 0, pg, i0, 0, i1, i2, i3, hs, verb, DIST_ERR) ? 1 : -1;
    case 7: return rt_dma_cp_xfer(st, 1, pg, i1, i0, i2, i3, i4, hs, verb, DIST_ERR) ? 1 : -1;
    case 8: return rt_dma_cp_xfer(st, 2, pg, i0, 0, 0, 0, 0, hs, verb, DIST_ERR) ? 1 : -1;
    case 9: return rt_dma_cp_dkv_start(st, pg, i0, (size_t)cmd.a1, DIST_ERR) ? 1 : -1;
    case 10: return rt_dma_cp_xfer(st, 3, pg, i0, i1, i2, i3, i4, hs, verb, DIST_ERR) ? 1 : -1;
    default: return rt_dma_cp_xfer(st, 4, pg, 0, 0, i0, i1, i2, hs, verb, DIST_ERR) ? 1 : -1;
    }
}

/* Capture-safe PCIe collectives. UUID, boot and peer-access votes precede SHM mapping. */
#define RT_DMA_CAP_DEPTH 4u
#define RT_DMA_CAP_CHUNK (2u << 20)
#define RT_DMA_CAP_CTL_BYTES 40960u
#define RT_DMA_CAP_MAGIC 0x33414D44u /* "DMA3" */
#define RT_DMA_ZC_MAX_CTAS 32u
#define RT_DMA_ZC_MAX (1u << 20)

typedef struct {
    struct { volatile uint64_t v; uint8_t pad[56]; } up[RT_DMA_CAP_DEPTH][8];
    struct { volatile uint64_t v; uint8_t pad[56]; } dn[RT_DMA_CAP_DEPTH][8];
    volatile uint32_t abort_flag;
    uint8_t abort_pad[60];
    struct { volatile uint64_t v; uint8_t pad[56]; } zc_up[RT_DMA_ZC_MAX_CTAS][8];
    struct { volatile uint64_t v; uint8_t pad[56]; } zc_rank_dn[8];
    uint8_t pad[RT_DMA_CAP_CTL_BYTES - 21056];
} RtDmaCapCtl;
_Static_assert(sizeof(RtDmaCapCtl) == RT_DMA_CAP_CTL_BYTES && offsetof(RtDmaCapCtl, up) == 0 && offsetof(RtDmaCapCtl, dn) == 2048 &&
               offsetof(RtDmaCapCtl, abort_flag) == 4096 && offsetof(RtDmaCapCtl, zc_up) == 4160 &&
               offsetof(RtDmaCapCtl, zc_rank_dn) == 20544, "RtDmaCapCtl layout");

typedef struct {
    uint32_t magic;
    int32_t rank;
    uint32_t ok, phase, eligible_local, force_local, zc_ctas, p2p_direct_mask;
    uint64_t boot_id_lo, boot_id_hi, gpu_uuid_lo, gpu_uuid_hi, pci_bdf, chunk_kb, min_bytes;
    char shm_name[64];
    uint8_t pad[RT_DMA_REC_BYTES - 152];
} RtDmaCapRec;
_Static_assert(sizeof(RtDmaCapRec) == RT_DMA_REC_BYTES &&
               offsetof(RtDmaCapRec, magic) == 0 && offsetof(RtDmaCapRec, rank) == 4 &&
               offsetof(RtDmaCapRec, ok) == 8 && offsetof(RtDmaCapRec, phase) == 12 &&
               offsetof(RtDmaCapRec, eligible_local) == 16 &&
               offsetof(RtDmaCapRec, force_local) == 20 && offsetof(RtDmaCapRec, zc_ctas) == 24 &&
               offsetof(RtDmaCapRec, p2p_direct_mask) == 28 && offsetof(RtDmaCapRec, boot_id_lo) == 32 &&
               offsetof(RtDmaCapRec, boot_id_hi) == 40 && offsetof(RtDmaCapRec, gpu_uuid_lo) == 48 &&
               offsetof(RtDmaCapRec, gpu_uuid_hi) == 56 && offsetof(RtDmaCapRec, pci_bdf) == 64 &&
               offsetof(RtDmaCapRec, chunk_kb) == 72 && offsetof(RtDmaCapRec, min_bytes) == 80 &&
               offsetof(RtDmaCapRec, shm_name) == 88 &&
               RT_DMA_CAP_MAGIC == 0x33414D44u && RT_DMA_CAP_CTL_BYTES == 40960u &&
               RT_DMA_CAP_CHUNK == (1u << 21) && RT_DMA_CAP_DEPTH == 4u,
               "RtDmaCapRec layout and DMA cap constants must match rt_w8c_dist_leaves_a.aln");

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
    CUfunction fn[11]; /* Indexed by dma_as_ops launches, in the order of the names in rt_dma_cap_setup. */
} RtDmaCap;

_Static_assert(RT_MAX_DIST_GROUPS <= 16, "RtCudaGraph.dma_gen capacity");

static RtDmaCap g_dma_cap[RT_MAX_DIST_GROUPS];

static bool rt_channels_owned(RtState *st, int i) {
    return (!g_hr[i].st || g_hr[i].st == st) && (!g_dma[i].st || g_dma[i].st == st) &&
           (!g_dma_cap[i].st || g_dma_cap[i].st == st);
}

/* A sibling channel can still have work after handing off to its caller. Do not join its workers. */
static bool rt_channel_busy(int i) {
    RtDmaChan *c = &g_dma[i];
    RtDmaCap *a = &g_dma_cap[i];
    CUstream ss[] = {g_hr[i].dn, c->s_ag_up, c->s_ag_dn, c->s_rs_up, c->s_rs_dn, c->s_cp_up, c->s_cp_dn,
                     a->s_up, a->s_dn};
    for (size_t j = 0; j < sizeof(ss) / sizeof(*ss); ++j)
        if (ss[j] && rt_p2p_poll_cu(ss[j], NULL, -1, 1, NULL, NULL)) return true;
    return a->has_ev_done && (!a->ev_done || rt_p2p_poll_cu(NULL, a->ev_done, -1, 1, NULL, NULL));
}
static _Atomic uint64_t g_dma_cap_gen_seq = 0;

static inline RtDmaCapCtl *rt_dma_cap_ctl(RtDmaCap *c) { return (RtDmaCapCtl *)c->map; }

/* Failed launches, watchdogs and interrupted GPU waits store FAULT, even over STOP.
 * STOP bars replay and new launches but does not invalidate an already completed collective. */
#define RT_DMA_CAP_FAULT 1u
#define RT_DMA_CAP_STOP 2u

static inline void rt_dma_cap_mark_fault(RtState *st, RtDistGroup *pg, RtDmaCap *c, CUstream stream) {
    if (c->map)
        __atomic_store_n(&rt_dma_cap_ctl(c)->abort_flag, RT_DMA_CAP_FAULT, __ATOMIC_RELEASE);
    rt_track_stream(st, pg, stream);
    rt_track_done(st, stream);
}

static inline void rt_dma_cap_begin_close(RtDmaCap *c) {
    uint32_t live = 0u;
    if (c->map)
        (void)__atomic_compare_exchange_n(&rt_dma_cap_ctl(c)->abort_flag, &live, RT_DMA_CAP_STOP, false,
                                          __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE);
}

static inline bool rt_dma_cap_faulted(RtDmaCap *c) {
    return c->map && __atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) == RT_DMA_CAP_FAULT;
}

static inline size_t rt_dma_cap_slot_off(int r, uint32_t sl) { return (size_t)dma_as_offset(9, r, (int64_t)sl, 0, 0); }
static inline size_t rt_dma_cap_total_bytes(int W) { return (size_t)dma_as_offset(12, W, 0, 0, 0); }

/* Pure-Alien PTX emitted into build-time overlay rt_dist_shm_dma_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_dist_shm_dma*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_dist_shm_dma_ptx.h"
#endif

/* Parses /proc/sys/kernel/random/boot_id into 128 raw bits (fail-closed: returns false on read/parse error or all-zero). */
static bool rt_dma_cap_read_boot_id(uint64_t *lo_out, uint64_t *hi_out) {
    *lo_out = *hi_out = 0ull;
    int fd = open("/proc/sys/kernel/random/boot_id", O_RDONLY);
    if (fd < 0) return false;
    char buf[64];
    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);
    if (n <= 0) return false;
    uint64_t pair[2] = {0, 0};
    if (!dma_as_parse_boot_id((const uint8_t *)buf, (int64_t)n, (uint8_t *)pair, 16)) return false;
    *lo_out = pair[0];
    *hi_out = pair[1];
    return true;
}

static bool rt_dma_cap_check_poison(RtState *st, int pg_id_or_all, DIST_ERRORS) {
    int lo = (pg_id_or_all >= 0) ? pg_id_or_all : 0;
    int hi = (pg_id_or_all >= 0) ? (pg_id_or_all + 1) : RT_MAX_DIST_GROUPS;
    if (hi > RT_MAX_DIST_GROUPS) hi = RT_MAX_DIST_GROUPS;
    for (int i = lo; i < hi; ++i) {
        RtDmaCap *c = &g_dma_cap[i];
        if (c->state != RT_DMA_READY || (c->st && st && c->st != st)) continue;
        if (rt_dma_cap_faulted(c)) {
            if (rt_dist_group_live(i)) rt_nccl_abort_comm(&g_dist_groups[i]);
            return rt_dist_errf(DIST_ERR, "ERR_DIST_TIMEOUT",
                                "SHM DMA cap collective timed out or aborted on pg %d (peer absent or stalled)", i);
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
    if (s && s->is_cuda) {
        CUstream ss[] = { s->cu.stream, c->s_up, c->s_dn };
        ok = rt_dist_drain_cu(s, ss, 3, c->has_ev_done ? c->ev_done : NULL);
    }
    return rt_dma_cap_check_poison(s, pg_id, NULL, NULL, 0) && ok;
}

static void rt_dma_cap_graph_clear_cap(RtState *st) {
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
        if (!st || !g_dma_cap[i].st || g_dma_cap[i].st == st) g_dma_cap[i].cap_has_prev = false;
}

static void rt_dma_cap_graph_release(RtState *st, int slot) {
    if (st && slot > 0 && slot < RT_MAX_CGRAPHS) st->cgraphs[slot].dma_pg_mask = 0;
}

static bool rt_nccl_graph_valid(RtState *st, int slot, char *ec, char *eb, size_t es) {
    if (!st || slot <= 0 || slot >= RT_MAX_CGRAPHS) return false;
    const RtCudaGraph *g = &st->cgraphs[slot];
    for (unsigned m = g->dma_pg_mask >> 16; m; m &= m - 1) {
        int i = __builtin_ctz(m);
        if (!rt_capture_live(st, i) || !g_dist_groups[i].is_nccl || ((g->dma_pg_mask & (1u << i)) && !g->dma_gen[i]) ||
            ((g_p2p_cap[slot] & (1u << i)) && !g_dist_groups[i].p2p_ar_ready))
            return rt_dist_errf(ec, eb, es, "ERR_DIST_GROUP_ABORTED", "stale graph group %d", i);
    }
    return true;
}

static bool rt_dma_cap_graph_validate(RtState *st, int slot, DIST_ERRORS) {
    if (!rt_nccl_graph_valid(st, slot, DIST_ERR)) return false;
    const RtCudaGraph *g = &st->cgraphs[slot];
    uint32_t mask = g->dma_pg_mask & UINT16_MAX;
    if (!mask) return true;
    W8cDmaCapGEnt ents[RT_MAX_DIST_GROUPS] = {0};
    for (unsigned m = mask; m; m &= m - 1) {
        int i = __builtin_ctz(m);
        RtDmaCap *c = &g_dma_cap[i];
        int64_t fl = (c->map ? 1LL : 0LL) | ((!c->st || c->st == st) ? 2LL : 0LL) |
                     (rt_capture_live(st, i) ? 4LL : 0LL) |
                     ((c->map && __atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) != 0u) ? 8LL : 0LL);
        ents[i] = (W8cDmaCapGEnt){ (int64_t)g->dma_gen[i], c->state, (int64_t)c->dma_gen, fl };
    }
    int64_t rc = w8c_dma_cap_graph_check((const uint8_t *)ents, (int64_t)sizeof(ents), (int64_t)mask);
    if (rc == 0) return true;
    int pg_id = (rc <= -17) ? (int)(-rc - 17) : (int)(-rc - 1);
    if (rc <= -17) {
        rt_nccl_abort_comm(&g_dist_groups[pg_id]);
        return rt_dist_errf(DIST_ERR, "ERR_DIST_TIMEOUT",
                            "SHM DMA cap channel for pg %d timed out or aborted on prior collective", pg_id);
    }
    return rt_dist_errf(DIST_ERR, "ERR_DIST_INVALID",
                        "stale CUDA Graph replay rejected: SHM DMA channel for pg %d was destroyed or recreated", pg_id);
}

/* Eager calls and replays share ev_done. Failure after launch leaves an unfenced write. */
static bool rt_dma_done(RtState *st, RtDmaCap *c, CUstream stream, bool record, char *ec, char *eb, size_t es) {
    if (record) {
        if (!c->ev_done || !st->cu.cuEventRecord || st->cu.cuEventRecord(c->ev_done, stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return rt_dist_errf(ec, eb, es, "ERR_SESSION_POISONED", "SHM DMA ev_done record failed");
        }
        c->has_ev_done = true;
    } else if (c->has_ev_done && (!c->ev_done || !st->cu.cuStreamWaitEvent ||
                                  st->cu.cuStreamWaitEvent(stream, c->ev_done, 0u) != CUDA_SUCCESS)) {
        return rt_dist_errf(ec, eb, es, "ERR_CUDA", "SHM DMA ev_done wait failed");
    }
    return true;
}

static bool rt_dma_cap_graph_wait_ev(RtState *st, int slot, CUstream stream, DIST_ERRORS) {
    if (!rt_nccl_graph_valid(st, slot, DIST_ERR) || st->cu.is_capturing) return false;
    unsigned mask = st->cgraphs[slot].dma_pg_mask;
    for (unsigned m = mask & UINT16_MAX; m; m &= m - 1)
        if (!rt_dma_done(st, &g_dma_cap[__builtin_ctz(m)], stream, false, DIST_ERR)) return false;
    if (!(mask >> 16)) return true;
    RtWork *work[RT_MAX_DIST_GROUPS];
    for (unsigned m = mask >> 16; m; m &= m - 1) {
        int i = __builtin_ctz(m);
        work[i] = rt_track_prepare(st, &g_dist_groups[i], stream);
        if (!work[i]) return rt_dist_errf(DIST_ERR, "ERR_CUDA", "cannot track replay stream");
    }
    /* Verified replay also needs the waits above on recycled handles. It joins or
     * quarantines its own work, so a peer rejection must not leave an open tail. */
    if (rt_dist_graph_has(slot)) return true;
    for (unsigned m = mask >> 16; m; m &= m - 1) {
        int i = __builtin_ctz(m);
        RtDistGroup *pg = &g_dist_groups[i];
        rt_track_commit(st, pg, stream, work[i]);
        if (g_p2p_cap[slot] & (1u << i)) {
            pg->p2p_last_stream = stream;
            pg->p2p_has_last_stream = true;
        }
    }
    return true;
}

static bool rt_dma_cap_graph_post_launch(RtState *st, int slot, CUstream stream, DIST_ERRORS) {
    if (!st || st->cu.is_capturing || slot <= 0 || slot >= RT_MAX_CGRAPHS) return false;
    unsigned mask = st->cgraphs[slot].dma_pg_mask;
    if (mask >> 16) rt_track_done(st, stream);
    for (unsigned m = mask & UINT16_MAX; m; m &= m - 1)
        if (!rt_dma_done(st, &g_dma_cap[__builtin_ctz(m)], stream, true, DIST_ERR)) return false;
    return true;
}

/* Even after local completion a peer can be between a missed arrival and its abort check.
 * Matched passes advance the same ZC generation and per-slot counts on every rank. Both
 * kinds of down signal follow the waits, including waits on a third rank. */
static bool rt_dma_cap_peers_done(RtDmaCapCtl *ctl, int W, int r) {
    for (int q = 0; q < W; ++q) {
        if (__atomic_load_n(&ctl->zc_rank_dn[q].v, __ATOMIC_ACQUIRE) < ctl->zc_rank_dn[r].v) return false;
        for (unsigned i = 0; i < RT_DMA_CAP_DEPTH; ++i)
            if (__atomic_load_n(&ctl->dn[i][q].v, __ATOMIC_ACQUIRE) < ctl->dn[i][r].v) return false;
    }
    return true;
}

static bool rt_dma_cap_free(RtState *st, int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return true;
    RtDmaCap *c = &g_dma_cap[pg_id];
    RtState *s = c->st ? c->st : st;
    if (!s && !c->dma_gen && !c->map && !c->mod && !c->dev_stage && !c->dev_seq && !c->s_up && !c->s_dn &&
        !c->ev_done && !c->tried && !c->state) return true;
    if (s && c->has_ev_done && !c->ev_done) s->poisoned = true;
    CUevent done = c->has_ev_done ? c->ev_done : NULL;
    bool collective = c->W >= 2 && c->W <= RT_DMA_MAX_W && (unsigned)c->rank < (unsigned)c->W;
    RtDmaCapCtl *ctl = collective ? rt_dma_cap_ctl(c) : NULL;
    int64_t prev = (collective || done) ? rt_teardown_begin(&g_dist_groups[pg_id], -1) : g_rt_teardown_deadline_ms;
    bool cancel = !rt_can_drain(s), aborted = g_dist_groups[pg_id].aborted;
    if (ctl && done && !cancel && !__atomic_load_n(&ctl->abort_flag, __ATOMIC_ACQUIRE)) {
        rt_nccl_p2p_resolve(s);
        /* Reserve up to 5 ms for GPU waits to exit. On abort probe once so completed
         * collectives close cleanly without waiting for a missing rank. */
        int64_t ms = aborted ? -1 : rt_teardown_remaining(), grace = rt_abort_grace(ms);
        int rc = rt_p2p_poll_cu(NULL, done, ms - (grace > 5 ? 5 : grace), 1, NULL, NULL);
        if (rc == -1) s->poisoned = true;
        if (rc != -2) done = NULL;
        cancel = rc != 0;
        while (!cancel && !rt_dma_cap_peers_done(ctl, c->W, c->rank) && !__atomic_load_n(&ctl->abort_flag, __ATOMIC_ACQUIRE)) {
            if (aborted || rt_teardown_remaining() < 0) cancel = true;
            else nanosleep(&(struct timespec){0, 50000L}, NULL);
        }
    }
    if (ctl && cancel) __atomic_store_n(&ctl->abort_flag, RT_DMA_CAP_FAULT, __ATOMIC_RELEASE);
    else rt_dma_cap_begin_close(c);
    CUstream ss[2] = { c->s_up, c->s_dn };
    bool cuda_ok = rt_dist_drain_cu(s, ss, 2, done);
    g_rt_teardown_deadline_ms = prev;
    bool faulted = rt_dma_cap_faulted(c); /* A watchdog can fire while this rank drains. */
    if (cuda_ok) {
        for (int i = 0; i < 2; ++i) rt_cuda_destroy_stream_safe(s, &ss[i]);
        CUevent evs[] = { c->ev_fork, c->ev_up, c->ev_dn, c->ev_done, c->ev_cap_order };
        for (int i = 0; i < 5; ++i) rt_cuda_destroy_event_safe(s, &evs[i]);
        if (c->dev_stage && s->cu.cuMemFree_v2) (void)s->cu.cuMemFree_v2(c->dev_stage);
        if (c->dev_seq && s->cu.cuMemFree_v2) (void)s->cu.cuMemFree_v2(c->dev_seq);
        rt_cuda_unload_mod_safe(s, &c->mod);
    } else if (c->mod) (void)rt_cublas_defer_stuck_handle((void *)c->mod);
    rt_hr_shm_release(c->map, c->bytes, c->reg, c->linked, c->shm_name, cuda_ok);
    memset(c, 0, sizeof(*c));
    return cuda_ok && !faulted;
}

typedef struct { uint8_t bytes[16]; } RtDmaCuUuid;
typedef CUresult (*RtDmaFnDevUuid)(RtDmaCuUuid *, CUdevice);
typedef CUresult (*RtDmaFnP2pAttr)(int *, int, CUdevice, CUdevice);

/* Allocation-free bounded-batch P2P scan across all visible peer GPUs. */
static int64_t rt_dma_cap_scan_p2p(RtState *st, const RtDmaCapRec *all, int W, int rk, bool force,
                                   RtDmaFnDevUuid fn_uuid, RtDmaFnP2pAttr fn_p2p) {
    int64_t buf[64 * 3], base = (int64_t)W | ((int64_t)rk << 8) | ((force ? 1LL : 0LL) << 48);
    int64_t an = (int64_t)((size_t)W * RT_DMA_REC_BYTES);
    uint32_t mask = 0u;
    int nd = 0, nr = 0;
    if (fn_uuid && fn_p2p && st->cu.cuDeviceGet && st->cu.cuDeviceGetCount &&
        st->cu.cuDeviceGetCount(&nd) == CUDA_SUCCESS && nd > 1) {
        for (int d = 0; d < nd; ++d) {
            CUdevice dev = 0;
            RtDmaCuUuid u = {{0}};
            int nat = 0;
            if (st->cu.cuDeviceGet(&dev, d) != CUDA_SUCCESS || dev == st->cu.dev ||
                fn_uuid(&u, dev) != CUDA_SUCCESS) continue;
            size_t bi = (size_t)nr * 3u;
            memcpy(&buf[bi], u.bytes, 16);
            buf[bi + 2u] = (fn_p2p(&nat, 3, st->cu.dev, dev) == CUDA_SUCCESS && nat != 0);
            if (++nr == 64) {
                mask = (uint32_t)w8c_dma_cap_match_p2p((const uint8_t *)all, an, (const uint8_t *)buf, 1536,
                                                       base | (64LL << 16) | ((int64_t)(mask & 0xffu) << 49));
                nr = 0;
            }
        }
    }
    return w8c_dma_cap_match_p2p((const uint8_t *)all, an, (const uint8_t *)buf, (int64_t)nr * 24,
                                 base | ((int64_t)nr << 16) | ((int64_t)(mask & 0xffu) << 49));
}

/* An unavailable device still sends an ineligible record: never skip phase one locally. */
static RtDmaFnDevUuid rt_dma_cap_probe(RtState *st, int rank, uint64_t cfg[3], W8cDmaCapRecIn *rin) {
    static const char *const enames[3] = { "ALIEN_ML_SHM_DMA_CHUNK_KB", "ALIEN_ML_SHM_DMA_ZC_CTAS", "ALIEN_ML_SHM_DMA_MIN_BYTES" };
    static const int64_t elos[3] = { 1, 1, 0 }, ehis[3] = { (int64_t)(RT_DMA_CAP_CHUNK >> 10), (int64_t)RT_DMA_ZC_MAX_CTAS, -2 };
    bool env_ok = true;
    for (int i = 0; i < 3; ++i) {
        const char *ev = getenv(enames[i]);
        if (ev && *ev && !dma_as_parse_env_u64((const uint8_t *)ev, (int64_t)strlen(ev), elos[i], ehis[i], (uint8_t *)&cfg[i], 8))
            env_ok = false;
    }

    int av[4] = { 0, -1, -1, -1 };
    static const int aids[4] = { 75, 33, 34, 50 };
    bool sm_ok = (st->cu.cuDeviceGetAttribute != NULL);
    for (int i = 0; sm_ok && i < 4; ++i) sm_ok = (st->cu.cuDeviceGetAttribute(&av[i], aids[i], st->cu.dev) == CUDA_SUCCESS);
    sm_ok = sm_ok && av[0] >= 8;

    RtDmaFnDevUuid fn_uuid = NULL;
    if (st->cu.dl_handle) {
        RtDistDlSym usym = { &fn_uuid, "cuDeviceGetUuid_v2", "cuDeviceGetUuid" };
        (void)rt_dist_dl_load(st->cu.dl_handle, &usym, 1);
    }
    uint64_t uuid[2] = {0ull, 0ull};
    RtDmaCuUuid self_u = {{0}};
    bool uuid_ok = (fn_uuid && fn_uuid(&self_u, st->cu.dev) == CUDA_SUCCESS);
    if (uuid_ok) {
        memcpy(uuid, self_u.bytes, 16);
        uuid_ok = (uuid[0] != 0ull || uuid[1] != 0ull);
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
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
    bool ptx_ok = true;
#else
    bool ptx_ok = false;
#endif
    const char *cap = getenv("ALIEN_ML_SHM_DMA_CAP"), *mc = getenv("CUDA_DEVICE_MAX_CONNECTIONS"), *force = getenv("ALIEN_ML_SHM_DMA_FORCE");
    int64_t pci_in[4] = { av[3], av[1], av[2], sm_ok ? 1 : 0 };
    W8cDmaCapPciOut po;
    (void)w8c_dma_cap_pci_env(DIST_STR(cap), DIST_STR(mc), DIST_STR(force), DIST_IN(pci_in),
                              ptx_ok && syms_ok && uuid_ok && boot_ok && env_ok, DIST_OUT(po));
    *rin = (W8cDmaCapRecIn){ rank, 1, po.eligible, po.eligible | (po.force << 1) | ((int64_t)cfg[1] << 8),
                           (int64_t)boot_lo, (int64_t)boot_hi, (int64_t)uuid[0], (int64_t)uuid[1],
                           po.pci_bdf, (int64_t)cfg[0], (int64_t)cfg[2], 0 };
    return fn_uuid;
}

static bool rt_dma_cap_setup(RtState *st, RtDistGroup *pg, RtDmaCap *c, DIST_ERRORS) {
    rt_hr_resolve(st);
    uint64_t close_gen = g_dist_close_gen[pg->pg_id];
    bool rv = false;
    /* Collective-only precheck: every rank in a live multi-GPU NCCL group enters Phase 1 together. */
    if (!st || !pg || pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W ||
        !pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded || st->cu.is_mock ||
        !st->cu.cuMemAlloc_v2 || !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.cuMemcpyDtoHAsync_v2) {
        rv = true;
        goto mark_failed;
    }

    if ((c->map || c->state != RT_DMA_NONE) && !rt_dma_cap_free(st, pg->pg_id))
        return rt_dist_errf(DIST_ERR, "ERR_SESSION_POISONED", "capture DMA drain failed");
    c->st = st;
    c->W = pg->world_size;
    c->rank = pg->rank;
    c->node = rt_hr_numa_node(st);
    c->gen = close_gen;
    c->state = RT_DMA_FAILED;
    c->tried = true;
    c->bytes = rt_dma_cap_total_bytes(c->W);

    uint64_t cfg[3] = { 0, RT_DMA_ZC_MAX_CTAS, UINT64_MAX };
    W8cDmaCapRecIn rin;
    RtDmaFnDevUuid fn_uuid = rt_dma_cap_probe(st, c->rank, cfg, &rin);
    size_t W = (size_t)c->W;
    CUdeviceptr scratch = 0;
    void *stage = calloc(2u * (W + 1), RT_DMA_REC_BYTES);
    if (!stage || st->cu.cuMemAlloc_v2(&scratch, RT_DMA_REC_BYTES * (W + 1)) != CUDA_SUCCESS) {
        rt_dma_setup_oom(pg, "SHM DMA cap setup", DIST_ERR);
        goto fail;
    }

    RtDmaCapRec rec;
    const char *rnm = "";
    if (!pg->rank && rin.ok) {
        rin.ok = rt_dist_shm_rank0_create("/alien-dmacap-", pg->pg_id, c->gen, c->bytes, RT_DMA_CAP_CTL_BYTES,
                                          c->shm_name, &c->linked, NULL);
        rnm = c->shm_name;
    }
    (void)w8c_dma_cap_rec_init(DIST_OUT(rec), DIST_IN(rin), (const uint8_t *)rnm, (int64_t)strlen(rnm));
    if (!rt_dma_allgather_rec(st, pg, scratch, stage, &rec, "SHM DMA cap setup", DIST_ERR)) goto fail;

    const RtDmaCapRec *all = (const RtDmaCapRec *)rt_dma_stage_all(stage, c->W);
    if (!dma_as_cap_phase1_ok((const uint8_t *)all, (int64_t)(W * RT_DMA_REC_BYTES), (int64_t)c->W)) {
        rv = true;
        goto fail;
    }

    /* Peer NVLink UUID scan. */
    RtDmaFnP2pAttr fn_p2p = (RtDmaFnP2pAttr)dlsym(st->cu.dl_handle, "cuDeviceGetP2PAttribute");
    int64_t p2p_res = rt_dma_cap_scan_p2p(st, all, c->W, c->rank, (rin.elig_force_ctas & 2) != 0, fn_uuid, fn_p2p);
    bool want_shm = ((p2p_res >> 32) != 0);

    if (want_shm) {
        size_t offs[2] = { rt_dma_cap_slot_off(c->rank, 0), (size_t)dma_as_offset(11, c->W, c->rank, 0, 0) };
        size_t lens[2] = { (size_t)RT_DMA_CAP_DEPTH * RT_DMA_CAP_CHUNK, 2u * (size_t)RT_DMA_ZC_MAX };
        c->map = rt_dma_map_peer_shm(all[0].shm_name, "/alien-dmacap-", c->bytes,
                                     c->node, offs, lens, 2, pg->rank == 0, RT_DMA_CAP_CTL_BYTES);
    }

    rec.p2p_direct_mask = (uint32_t)(p2p_res & 0xffffffffLL);
    int p2 = rt_dma_vote(st, pg, scratch, stage, RT_DMA_REC_HDR(rec), 2, want_shm && c->map != NULL, "SHM DMA cap setup", DIST_ERR);
    if (p2 <= 0) {
        rv = (p2 == 0);
        goto fail;
    }

    size_t seq_u64s = 8u + RT_DMA_ZC_MAX_CTAS + 3u;
    bool lok = g_osg.cuMemHostRegister(c->map, c->bytes, 0x1u | 0x2u) == CUDA_SUCCESS;
    c->reg = lok;
    lok = lok && g_osg.cuMemHostGetDevicePointer(&c->dev, c->map, 0) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_up, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->s_dn, 0x1u) == CUDA_SUCCESS;
    CUevent *evs[5] = { &c->ev_fork, &c->ev_up, &c->ev_dn, &c->ev_done, &c->ev_cap_order };
    for (int i = 0; lok && i < 5; ++i) lok = (st->cu.cuEventCreate(evs[i], 0x2u) == CUDA_SUCCESS);
    lok = lok && st->cu.cuMemAlloc_v2(&c->dev_stage, RT_DMA_CAP_CHUNK) == CUDA_SUCCESS &&
          st->cu.cuMemAlloc_v2(&c->dev_seq, seq_u64s * sizeof(uint64_t)) == CUDA_SUCCESS &&
          st->cu.cuMemsetD32Async(c->dev_seq, 0u, 2u * seq_u64s, st->cu.stream) == CUDA_SUCCESS &&
          rt_cuda_sync(st) == CUDA_SUCCESS;
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
    if (lok) {
        static const char *const names[11] = {
            "alien_dma_wait_slot_free", "alien_dma_signal_up", "alien_dma_wait_all_up", "alien_dma_signal_dn",
            "alien_dma_red_bf16_v8", "alien_dma_red_f32_v4", "alien_dma_copy_v4", "alien_dma_zc_ag_v4",
            "alien_dma_zc_red_bf16_v8", "alien_dma_zc_red_f32_v4", "alien_dma_zc_ar_rmsnorm_bf16"
        };
        RtDistCuFn cfns[11];
        for (int i = 0; i < 11; ++i) cfns[i] = (RtDistCuFn){ &c->fn[i], names[i] };
        lok = rt_dist_cu_load_mod(st, RT_DMA_CAP_PTX, &c->mod, cfns, 11);
    }
#else
    lok = false;
#endif

    /* Reserve before the vote so exhaustion fails setup on every rank, never wrapping to zero. */
    uint64_t gen = atomic_load(&g_dma_cap_gen_seq);
    while (lok && gen != UINT64_MAX && !atomic_compare_exchange_weak(&g_dma_cap_gen_seq, &gen, gen + 1)) {}
    int p3 = rt_dma_vote(st, pg, scratch, stage, RT_DMA_REC_HDR(rec), 3, lok && gen != UINT64_MAX, "SHM DMA cap setup", DIST_ERR);
    if (p3 < 0) goto fail;
    (void)st->cu.cuMemFree_v2(scratch);
    free(stage);
    scratch = 0;
    stage = NULL;
    rt_dma_unlink_shm(c->shm_name, &c->linked);
    if (p3 == 0) {
        rv = true;
        goto fail;
    }
    /* Freeze negotiated geometry so the hot path never re-reads getenv(). */
    c->cfg_chunk_bytes = (cfg[0] > 0u) ? ((size_t)cfg[0] << 10) : 0u;
    c->cfg_zc_ctas = (unsigned int)(uint32_t)cfg[1];
    c->cfg_has_min_bytes = (cfg[2] != UINT64_MAX);
    c->cfg_min_bytes = c->cfg_has_min_bytes ? (size_t)cfg[2] : 0u;
    c->has_ev_done = false;
    c->dma_gen = gen + 1;
    c->state = RT_DMA_READY;
    c->tried = true;
    return true;
fail:
    if (!st->poisoned) { /* Otherwise queued work can still use both. */
        if (scratch) (void)st->cu.cuMemFree_v2(scratch);
        free(stage);
    }
    rt_dma_cap_free(st, pg->pg_id);
mark_failed:
    c->state = RT_DMA_FAILED;
    c->tried = true;
    c->gen = close_gen;
    c->st = st;
    return rv;
}

static bool rt_dma_cap_fork(CudaApi *cu, RtDmaCap *c, CUstream stream) {
    if (cu->cuEventRecord(c->ev_fork, stream) != CUDA_SUCCESS) return false;
    if (cu->cuStreamWaitEvent(c->s_up, c->ev_fork, 0u) != CUDA_SUCCESS) return false;
    if (cu->cuStreamWaitEvent(c->s_dn, c->ev_fork, 0u) != CUDA_SUCCESS) {
        /* Clean up partial s_up fork so CUDA Graph capture never leaves a dangling unjoined stream. */
        if (cu->cuEventRecord(c->ev_up, c->s_up) == CUDA_SUCCESS)
            (void)cu->cuStreamWaitEvent(stream, c->ev_up, 0u);
        return false;
    }
    return true;
}

/* Unified zero-copy kernel launcher (kind 0=AG, 1=RED/RS, 2=AR+RMSNorm) with rank-invariant CTA count. */
static bool rt_dma_cap_launch_zc(RtState *st, RtDmaCap *c, int kind, CUdeviceptr in_ptr, CUdeviceptr res_ptr,
                                 CUdeviceptr w_ptr, CUdeviceptr out_ptr, uint64_t a0, uint64_t a1,
                                 bool bf16, int op_code, uint32_t is_rs, float eps, uint64_t tmo_ns, CUstream stream) {
    CUdeviceptr ctl_p = c->dev, zbase = c->dev + (CUdeviceptr)dma_as_offset(10, c->W, 0, 0, 0), seq_p = c->dev_seq + 8u * sizeof(uint64_t);
    uint32_t rk = (uint32_t)c->rank, wd = (uint32_t)c->W, op = (uint32_t)op_code;
    uint64_t sh64 = a0, nv = a0 / 16u;
    float sc = (op_code == 1) ? (1.0f / (float)c->W) : 1.0f;
    size_t xfer_b = (kind == 2) ? (size_t)(a0 * a1 * 2ull) : ((kind == 1 && is_rs) ? (size_t)a0 * (size_t)(c->W - 1) : (size_t)a0);
    /* Rank-invariant adaptive CTA count (1..16, clamped to collectively agreed cfg_zc_ctas). */
    unsigned int nctas = (unsigned int)dma_as_cap_zc_nctas((int64_t)c->cfg_zc_ctas, (int64_t)xfer_b);
    CUfunction fn = c->fn[kind == 0 ? 7 : (kind == 2 ? 10 : (bf16 ? 8 : 9))];
    void *p_ag[10] = { &in_ptr, &out_ptr, &ctl_p, &zbase, &seq_p, &sh64, &nv, &rk, &wd, &tmo_ns };
    void *p_rd[13] = { &in_ptr, &out_ptr, &ctl_p, &zbase, &seq_p, &sh64, &nv, &rk, &wd, &op, &sc, &is_rs, &tmo_ns };
    void *p_rm[13] = { &in_ptr, &res_ptr, &w_ptr, &out_ptr, &ctl_p, &zbase, &seq_p, &a0, &a1, &rk, &wd, &eps, &tmo_ns };
    void **params = (kind == 0) ? p_ag : ((kind == 1) ? p_rd : p_rm);
    return st->cu.cuLaunchKernel(fn, nctas, 1u, 1u, 256u, 1u, 1u, 0u, stream, params, NULL) == CUDA_SUCCESS;
}

/* Lazily loads the per-RtState fallback RMSNorm module outside CUDA Graph capture. */
static bool rt_dma_rmsnorm_ensure_fn(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    if (st->cu.dma_rmsnorm_fn) return true;
    if (st->cu.dma_rmsnorm_failed || st->cu.is_capturing) return false;
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
    const RtDistCuFn fn_spec = { &st->cu.dma_rmsnorm_fn, "alien_dma_rmsnorm_bf16" };
    if (st->cu.dma_rmsnorm_mod) {
        if (st->cu.cuModuleGetFunction &&
            st->cu.cuModuleGetFunction(&st->cu.dma_rmsnorm_fn, st->cu.dma_rmsnorm_mod, fn_spec.name) == CUDA_SUCCESS) return true;
    } else if (rt_dist_cu_load_mod(st, RT_DMA_CAP_PTX, &st->cu.dma_rmsnorm_mod, &fn_spec, 1)) {
        return true;
    }
#endif
    st->cu.dma_rmsnorm_fn = NULL;
    st->cu.dma_rmsnorm_failed = true;
    return false;
}

/* Returns true iff every rank in pg unanimously advertised fallback RMSNorm PTX during DIST_INIT
 * (independent of SHM DMA / NVLink fallback, valid across all world sizes and inside CUDA Graph capture)
 * and this rank's RMSNorm function handle is loaded. */
static bool rt_dma_rmsnorm_group_ready(RtState *st, RtDistGroup *pg) {
    if (pg && pg->is_nccl && (pg->ptx_group_caps & RT_DIST_CAP_FB_RMSNORM) == 0u) return false;
    return rt_dma_rmsnorm_ensure_fn(st);
}

/* Pre-warms per-RtState fallback RMSNorm module prior to cuStreamBeginCapture_v2 only when THIS context
 * owns an active distributed process group (never triggers DMA JIT on unrelated single-GPU contexts). */
static void rt_dma_rmsnorm_prepare_capture(RtState *st) {
    if (!st || st->cu.dma_rmsnorm_fn || st->cu.dma_rmsnorm_failed) return;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (rt_dist_group_live(i)) {
            (void)rt_dma_rmsnorm_ensure_fn(st);
            return;
        }
    }
}

static bool rt_dma_cap_launch_rmsnorm_fb(RtState *st, int pg_id, const char *ar_path,
                                         CUdeviceptr in_ptr, CUdeviceptr res_ptr,
                                         CUdeviceptr w_ptr, CUdeviceptr out_ptr, uint64_t rows, uint64_t cols,
                                         float eps, CUstream stream) {
    if (!rt_dma_rmsnorm_ensure_fn(st)) return false;
    CUdeviceptr abort_p = 0u;
    uint32_t abort_exp = 0u;
    if (ar_path && pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS) {
        if (strcmp(ar_path, "shm_dma") == 0 && g_dma_cap[pg_id].state == RT_DMA_READY && g_dma_cap[pg_id].dev_seq) {
            abort_p = g_dma_cap[pg_id].dev_seq + 328u;
        } else if (strcmp(ar_path, "p2p") == 0 && g_dist_groups[pg_id].active &&
                   g_dist_groups[pg_id].p2p_ar_ready && g_nccl_p2p.ctrl_dev[pg_id]) {
            abort_p = g_nccl_p2p.ctrl_dev[pg_id];
            abort_exp = g_dist_groups[pg_id].p2p_gen;
        }
    }
    void *params[9] = { &in_ptr, &res_ptr, &w_ptr, &out_ptr, &rows, &cols, &eps, &abort_p, &abort_exp };
    return st->cu.cuLaunchKernel(st->cu.dma_rmsnorm_fn, (unsigned)dma_as_row_blocks((int64_t)rows), 1u, 1u, 256u,
                                 1u, 1u, 0u, stream, params, NULL) == CUDA_SUCCESS;
}

/* Always join both side streams back to caller stream even on error (prevents error 904). */
static bool rt_dma_cap_join(CudaApi *cu, RtDmaCap *c, CUstream stream, bool ok) {
    bool j_ok = (cu->cuEventRecord(c->ev_up, c->s_up) == CUDA_SUCCESS &&
                 cu->cuEventRecord(c->ev_dn, c->s_dn) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_up, 0u) == CUDA_SUCCESS &&
                 cu->cuStreamWaitEvent(stream, c->ev_dn, 0u) == CUDA_SUCCESS);
    return ok && j_ok;
}

/* Shared channel entry & setup gate for rt_dma_cap_coll / rt_dma_cap_ar_rmsnorm (abort_flag checked AFTER eligibility).
 * Returns: 1 = ready (*c_out set), 0 = fallback to NCCL, -1 = error. */
static int rt_dma_cap_enter(RtState *st, RtDistGroup *pg, RtDmaCap **c_out, DIST_ERRORS) {
    if (!st || !pg || pg->world_size < 2 || pg->world_size > RT_DMA_MAX_W) return 0;
    if ((pg->owner && pg->owner != st) || (unsigned)pg->pg_id >= RT_MAX_DIST_GROUPS) return 0;
    RtDmaCap *c = &g_dma_cap[pg->pg_id];
    uint64_t close_gen = g_dist_close_gen[pg->pg_id];
    int64_t fl = (c->tried ? 1LL : 0LL) | ((!c->st || c->st == st) ? 2LL : 0LL) |
                 (st->cu.is_capturing ? 4LL : 0LL);
    int64_t er = w8c_dma_cap_entry_route(c->state, (int64_t)c->gen, (int64_t)close_gen, fl);
    if (er == 0) return 0;
    /* Run collective negotiation ONCE per process group BEFORE checking any rank-local env vars or size thresholds,
     * so no rank can unilaterally skip Phase 1 ncclAllGather when env vars differ across ranks. */
    if (er == 1) {
        if (!rt_dma_cap_setup(st, pg, c, DIST_ERR)) return -1;
        if (c->state != RT_DMA_READY || c->gen != close_gen) return 0;
    }
    *c_out = c;
    return 1;
}

static bool rt_dma_cap_record_order(RtState *st, RtDistGroup *pg, RtDmaCap *c, CUstream stream, DIST_ERRORS) {
    if (c9e_dma_order(st->cu.is_capturing, 1, c->cap_has_prev, c->has_ev_done) == 1)
        return rt_dma_done(st, c, stream, true, DIST_ERR);
    if (c->ev_cap_order) {
        if (st->cu.cuEventRecord(c->ev_cap_order, stream) != CUDA_SUCCESS)
            return rt_dist_errf(DIST_ERR, "ERR_CUDA", "SHM DMA cap ev_cap_order event record failed");
        c->cap_has_prev = true;
    }
    if (!c->dma_gen) return rt_dist_errf(DIST_ERR, "ERR_DIST_INVALID", "missing DMA generation");
    return rt_capture_group(st, pg->pg_id, c->dma_gen, false, DIST_ERR);
}

static bool rt_dma_cap_prep(RtState *st, RtDistGroup *pg, RtDmaCap *c, CUstream stream,
                            char *ec, char *eb, size_t es) {
    /* Checks abort_flag ONLY after collective/rmsnorm eligibility is confirmed (so ineligible ops still fall back to NCCL). */
    bool ab = (c->map && __atomic_load_n(&rt_dma_cap_ctl(c)->abort_flag, __ATOMIC_ACQUIRE) != 0u);
    int64_t fl = 3LL | (st->cu.is_capturing ? 4LL : 0LL) | (ab ? 8LL : 0LL);
    if (w8c_dma_cap_entry_route(c->state, (int64_t)c->gen, (int64_t)g_dist_close_gen[pg->pg_id], fl) < 0) {
        if (!st->cu.is_capturing) rt_dist_abort_group(pg);
        return rt_dist_errf(ec, eb, es, "ERR_DIST_TIMEOUT", "SHM DMA cap channel faulted on prior collective");
    }
    /* Serializes concurrent eager streams / graph replays via ev_done, AND intra-capture branches via ev_cap_order. */
    int64_t order = c9e_dma_order(st->cu.is_capturing, 0, c->cap_has_prev, c->has_ev_done);
    if (order == 1 && !rt_dma_done(st, c, stream, false, ec, eb, es)) return false;
    if (order == 2 && c->ev_cap_order && st->cu.cuStreamWaitEvent(stream, c->ev_cap_order, 0u) != CUDA_SUCCESS)
        return rt_dist_errf(ec, eb, es, "ERR_CUDA", "SHM DMA cap ev_cap_order stream wait failed");
    return true;
}

/* Capture-safe & eager Full-Duplex Host-SHM DMA collective router for rt_streams_nccl_capture_op.
 * Returns: 1 = executed via Host-SHM DMA, 0 = not eligible / fallback to NCCL, -1 = error (errcode set). */
static int rt_dma_cap_coll(RtState *st, RtDistGroup *pg, int kind, const RtSlot *in, RtSlot *out,
                           int op_code, CUstream stream, DIST_ERRORS) {
    if (!in || !out) return 0;
    RtDmaCap *c = NULL;
    int er = rt_dma_cap_enter(st, pg, &c, DIST_ERR);
    if (er <= 0) return er;
    int W = pg->world_size;
    DmaCollPlanIn pin = { W, kind, (int64_t)in->dtype, op_code, (int64_t)(in->dev_ptr | out->dev_ptr),
                          (int64_t)in->nbytes, (int64_t)out->nbytes, c->cfg_has_min_bytes ? 1 : 0, (int64_t)c->cfg_min_bytes };
    int64_t plan[5], passes = dma_as_passes(DIST_IN(pin), c->rank, DIST_OUT(plan));
    if (!passes) return 0;
    if (!rt_dma_cap_prep(st, pg, c, stream, DIST_ERR)) return -1;
    bool ok = true, bf16 = in->dtype == DT_BF16;
    uint64_t tmo_ns = (uint64_t)dma_as_tmo_ns(pg->timeout_ms);
    CUdeviceptr mid = out->dev_ptr + (CUdeviceptr)plan[3];
    CUstream side[2] = { c->s_up, c->s_dn };
    for (int i = 0; ok && i < passes; ++i) {
        int mode = i ? 0 : (int)plan[1], op = mode ? op_code : 0;
        CUdeviceptr src = i ? mid : in->dev_ptr, dst = i ? out->dev_ptr : mid;
        if (plan[0]) {
            ok = rt_dma_cap_launch_zc(st, c, mode, src, 0, 0, dst, (uint64_t)plan[2], 0, bf16, op, i ? 0u : (uint32_t)plan[4],
                                      0.0f, tmo_ns, stream);
            continue;
        }
        float scale = op == 1 ? 1.0f / (float)W : 1.0f;
        DmaRun run = { mode, W, c->rank, plan[2], (int64_t)c->cfg_chunk_bytes, (int64_t)c->dev, (intptr_t)c->map, (int64_t)src,
                       (int64_t)dst, (int64_t)c->dev_stage, (int64_t)c->dev_seq, pg->timeout_ms, op, 0, bf16 };
        memcpy(&run.fbits, &scale, sizeof(scale)); /* Little-endian: the kernel reads the low four bytes. */
        ok = rt_dma_cap_fork(&st->cu, c, stream) && rt_dma_cap_join(&st->cu, c, stream, rt_dma_run(&st->cu, &run, side, c->fn));
    }
    if (!ok) {
        rt_dma_cap_mark_fault(st, pg, c, stream);
        rt_op_errf(DIST_ERR, "ERR_CUDA", "SHM DMA cap collective kind=%d failed", kind);
        return -1;
    }
    return rt_dma_cap_record_order(st, pg, c, stream, DIST_ERR) ? 1 : -1;
}

/* Capture-safe & eager Zero-Copy Fused AllReduce_sum + optional Residual + RMSNorm (BF16).
 * Returns: 1 = executed via fused ZC kernel, 0 = ineligible (caller falls back to AR + RMSNorm), -1 = error. */
static int rt_dma_cap_ar_rmsnorm(RtState *st, RtDistGroup *pg, const RtSlot *in, const RtSlot *res,
                                 const RtSlot *weight, RtSlot *out, uint64_t rows, uint64_t cols, float eps,
                                 CUstream stream, DIST_ERRORS) {
    if (!in || !weight || !out) return 0;
    RtDmaCap *c = NULL;
    int er = rt_dma_cap_enter(st, pg, &c, DIST_ERR);
    if (er <= 0) return er;
    DmaRmsCheckIn rin = { pg->world_size, (int64_t)in->dtype, (int64_t)weight->dtype, (int64_t)out->dtype,
                          res ? (int64_t)res->dtype : -1, (int64_t)rows, (int64_t)cols, (int64_t)in->nbytes,
                          (int64_t)(in->dev_ptr | weight->dev_ptr | out->dev_ptr | (res ? res->dev_ptr : 0u)) };
    if (!dma_as_cap_rmsnorm_ok(DIST_IN(rin))) return 0;
    if (!rt_dma_cap_prep(st, pg, c, stream, DIST_ERR)) return -1;
    if (!rt_dma_cap_launch_zc(st, c, 2, in->dev_ptr, res ? res->dev_ptr : 0u, weight->dev_ptr, out->dev_ptr, rows, cols, true, 0,
                              0u, eps, (uint64_t)dma_as_tmo_ns(pg->timeout_ms), stream)) {
        rt_dma_cap_mark_fault(st, pg, c, stream);
        rt_op_errf(DIST_ERR, "ERR_CUDA", "SHM DMA cap fused AllReduce+RMSNorm launch failed");
        return -1;
    }
    return rt_dma_cap_record_order(st, pg, c, stream, DIST_ERR) ? 1 : -1;
}

#endif /* ALIEN_ML_RT_DIST_SHM_DMA_H */
