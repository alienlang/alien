#ifndef ALIEN_ML_RT_DIST_HOSTRED_H
#define ALIEN_ML_RT_DIST_HOSTRED_H

/* rt_dist_hostred.h -- Wave 7 host-reduced eager all-reduce for large messages (opt-in, PCIe-only boxes).
 *
 * Why. On an 8x A100 PCIe host without NVLink every all-reduce transport (NCCL ring over sockets or SHM, the C4 / W6
 * one- and two-shot host kernels) moves its bytes over the GPUs' PCIe links, and GPU-side reduction makes every rank
 * move ~1.75-1.9 x S over its link (reduce-scatter + all-gather). Measured there: 2.3-2.7 GB/s of algorithm bandwidth
 * for NCCL (sockets or SHM) at 16-32 MiB, which bounds TP prefill. Letting the CPUs reduce needs only S up + S down per
 * GPU (each rank uploads its contribution once and downloads the sum once), and the two directions overlap when the
 * message is pipelined in chunks: 3.4-3.6 GB/s at 16-32 MiB on 8 ranks (1.3x NCCL SHM, 1.45x NCCL sockets); below
 * ~8 MiB NCCL SHM is as fast or faster, so ALIEN_ML_DIST_HOSTRED_BYTES=8388608 is the recommended threshold there.
 *
 * Protocol (one eager DIST_ALLREDUCE of S bytes, f32 / bf16 sum or mean, every rank of an NCCL group on one host).
 * A POSIX shm segment per group holds, for every rank, RT_HR_DEPTH (16) input chunk slots, RT_HR_DEPTH shared output
 * chunks (NUMA-striped across ranks), one 64-byte line of monotonic u64 counters per rank (up, red, dn), and a
 * 4-slot lock-free SHM schedule preflight ring inside the 4 KiB control page, registered DEVICEMAP on every rank.
 * Chunk g of the group's running chunk sequence (identical on every rank: the same collectives in the same order) uses
 * slot pair g % RT_HR_DEPTH; slot_last[] remembers each pair's previous user.
 *   GPU (session stream) per chunk:  DtoH contribution -> own slot; write up = g + 1 (zero GPU wait64 stalls)
 *   GPU (private stream)  per chunk:  HtoD shared output -> dst; write dn = g + 1 (enqueued once all ranks reduced)
 *   CPU (the RPC thread + helpers) per chunk: every up >= g + 1 and every dn > the pair's previous user (output chunk
 *        free) -> reduce this rank's 1 / W shard of the chunk over the W slots in rank order in f32 with exact manual
 *        RNE bf16 rounding (matching rt_hr_f2bf & cvt.rn.bf16.f32 bit-for-bit, including subnormals) -> red = g + 1 ->
 *        every red >= g + 1 -> enqueue HtoD on private stream + next D2H chunk g + RT_HR_DEPTH on session stream.
 * The session stream waits on the private stream's last download (event), so later kernels see the result; the call
 * returns as soon as the CPU side is done (stream-ordered like NCCL). Chunk size: a pure function of S (S / 8 rounded
 * up to 64 KiB, clamped to [128 KiB, 1 MiB] for S >= 1 MiB or [64 KiB, 1 MiB] below). Placement: rank 0 backs the
 * segment via posix_fallocate before mmap (clean collective ENOSPC fallback to NCCL with zero SIGBUS) and each rank
 * migrates its input slots and 1/W output shard to its GPU's NUMA node via mbind(MPOL_MF_MOVE).
 * Graph-captured collectives keep the one- / two-shot and NCCL paths: a captured variant (base-relative wait / publish
 * kernels on two graph branches) was measured 2x slower than two-shot at 256 KiB-1 MiB and can deadlock when the
 * branches alias one hardware queue, so it was not kept.
 *
 * Agreement. Eligibility uses agreed inputs (numel, dtype, op in {sum, mean}) and the per-group DIST_HOSTRED override
 * or ALIEN_ML_DIST_HOSTRED_BYTES (default 0 = off; minimum message bytes). Before channel setup, an eligible rank runs
 * dist_nccl_preflight with op_code RT_HR_OP instead of 1, so ranks configured differently fail together immediately
 * with ERR_DIST_SCHEDULE_MISMATCH. Once READY, every eager NCCL DIST_ALLREDUCE on the group (eligible or not) exchanges
 * its DistPreflight record (op_code RT_HR_OP if eligible, else 1) via the lock-free SHM preflight ring, preserving
 * immediate ERR_DIST_SCHEDULE_MISMATCH on any runtime DIST_HOSTRED or shape/op disagreement without GPU syncs.
 *
 * Bounds. Every CPU spin has the group's timeout (pg->timeout_ms, 60 s for 0). On expiry the rank aborts the group
 * and fails with ERR_DIST_TIMEOUT. */

#include <stddef.h>
#include <sys/mman.h>
#if defined(__linux__)
#include <sys/syscall.h>
#endif
#include <fcntl.h>
#include <sched.h>
#if defined(__x86_64__) && (defined(__AVX512F__) || defined(__AVX2__))
#include <immintrin.h>
#endif

#define RT_HR_DEPTH 16u
#define RT_HR_MAX_CHUNK (1u << 20)
#define RT_HR_MIN_CHUNK (64u << 10)
#define RT_HR_OP 81
#define RT_HR_MAGIC 0x31524848u /* "HHR1" */
#define RT_HR_CTL 4096u
#define RT_HR_REC 256u

enum { RT_HR_NONE = 0, RT_HR_READY = 1, RT_HR_FAILED = 2 };

typedef struct {
    int state;
    uint64_t gen;          /* g_dist_close_gen[pg] at setup */
    int W, rank;
    char shm_name[64];
    uint8_t *map;
    size_t bytes;
    bool reg, linked;
    CUdeviceptr dev;       /* device alias of map */
    CUstream dn;
    CUevent ev_in, ev_out;
    uint64_t gseq;         /* chunks of this group so far (identical on every rank) */
    uint64_t cseq;         /* collectives run on this ready channel (for double-buffered SHM preflight) */
    uint64_t slot_last[RT_HR_DEPTH]; /* chunk that last used each slot pair (UINT64_MAX: none); identical everywhere */
    uint64_t pend_prev[RT_HR_DEPTH]; /* per slot: its previous user, captured when the current chunk was issued */
    CUdeviceptr scratch;   /* setup all-gather buffer, RT_HR_REC * (W + 1) */
    void *stage;           /* pinned setup staging, 2 * RT_HR_REC * (W + 1) */
    RtState *st;           /* session whose context owns dn / events / scratch (teardown runs in it) */
} RtHrChan;

typedef struct {
    uint32_t magic;
    int32_t rank;
    uint32_t ok;
    uint32_t phase;
    char shm_name[64];
    uint8_t pad[RT_HR_REC - 80];
} RtHrRec;
_Static_assert(sizeof(RtHrRec) == RT_HR_REC && offsetof(RtHrRec, magic) == 0 && offsetof(RtHrRec, rank) == 4 &&
                   offsetof(RtHrRec, ok) == 8 && offsetof(RtHrRec, phase) == 12,
               "RtHrRec layout must match HrRecHdr in .aln");
_Static_assert(sizeof(DistPreflight) == 32 && offsetof(DistPreflight, pg_id) == 0 &&
                   offsetof(DistPreflight, op_code) == 4 && offsetof(DistPreflight, seq_num) == 8 &&
                   offsetof(DistPreflight, meta1) == 16 && offsetof(DistPreflight, meta2) == 24 &&
                   offsetof(DistPreflight, meta3) == 28,
               "DistPreflight layout must match HrPfRec in .aln");

typedef struct {
    int64_t min_bytes, is_nccl, w, red_op, dtype, in_cuda, out_cuda, nbytes, failed_same_gen;
} RtHrEligIn;
_Static_assert(sizeof(RtHrEligIn) == 72 && offsetof(RtHrEligIn, failed_same_gen) == 64, "RtHrEligIn layout");

typedef struct {
    int64_t bytes, chunk, k, g0, rank, w, esz;
} RtHrPipeIn;
_Static_assert(sizeof(RtHrPipeIn) == 56 && offsetof(RtHrPipeIn, esz) == 48, "RtHrPipeIn layout");

typedef struct {
    int64_t g, j, off, clen, e0, e1;
} RtHrPipeMeta;
_Static_assert(sizeof(RtHrPipeMeta) == 48 && offsetof(RtHrPipeMeta, e1) == 40, "RtHrPipeMeta layout");

#ifndef ALIEN_ML_HAVE_W3C_LEAVES
#error "rt_dist_hostred.h requires -DALIEN_ML_HAVE_W3C_LEAVES + rt_dist_hostred_8gpu_leaves.o"
#endif
extern int64_t hr_as_parse_u64_bound(const uint8_t *s, int64_t n, int64_t lo, int64_t hi, uint8_t *out, int64_t on);
extern int64_t hr_as_parse_i64_bound(const uint8_t *s, int64_t n, int64_t lo, int64_t hi, uint8_t *out, int64_t on);
extern int64_t hr_as_cfg_bytes(int64_t sym_ok, int64_t id, int64_t req_gen, int64_t close_gen, int64_t req_bytes,
                               int64_t env_bytes);
extern int64_t hr_as_chunk(int64_t bytes);
extern int64_t hr_as_offset(int64_t kind, int64_t a, int64_t b);
extern int64_t hr_as_eligible(const uint8_t *in, int64_t in_n);
extern int64_t hr_as_parse_cpulist(const uint8_t *buf, int64_t bn, uint8_t *mask, int64_t mn, int64_t max_cpus);
extern int64_t hr_as_all_ok(const uint8_t *recs, int64_t rn, int64_t w, int64_t phase);
extern int64_t hr_as_shm_name_ok(const uint8_t *name, int64_t nn);
extern int64_t hr_as_part(int64_t e0, int64_t e1, int64_t n_help, int64_t p, uint8_t *out, int64_t on);
extern int64_t hr_as_pipe_chunk(const uint8_t *in, int64_t in_n, uint8_t *out, int64_t on);
extern int64_t hr_as_pf_match(const uint8_t *a, int64_t an, const uint8_t *b, int64_t bn);
extern int64_t hr_as_thread_want(const uint8_t *env, int64_t en, int64_t w, int64_t nproc);

static RtHrChan g_hr[RT_MAX_DIST_GROUPS];
static int64_t g_hr_req_bytes[RT_MAX_DIST_GROUPS];
static uint64_t g_hr_req_gen[RT_MAX_DIST_GROUPS];
static struct {
    bool tried, sym_ok;
    RtState *st;
    uint32_t env_bytes;
    CUresult (*wait64)(CUstream, CUdeviceptr, uint64_t, unsigned int);
    CUresult (*write64)(CUstream, CUdeviceptr, uint64_t, unsigned int);
    uint64_t n_colls, n_bytes, n_chunks, n_fallbacks;
} g_hrg;

/* Resolves the env threshold and the 64-bit stream memory-operation entry points once. */
static void rt_hr_resolve(RtState *st) {
    if (g_hrg.tried || !st || !st->is_cuda || !st->cu.loaded) return;
    g_hrg.tried = true;
    g_hrg.st = st;
    rt_os_resolve(st);
    const char *v = getenv("ALIEN_ML_DIST_HOSTRED_BYTES");
    int64_t pb = 0;
    g_hrg.env_bytes =
        (v && *v &&
         hr_as_parse_u64_bound((const uint8_t *)v, (int64_t)strlen(v), 0, (int64_t)(1ull << 31), (uint8_t *)&pb, 8))
            ? (uint32_t)pb
            : 0u;
    if (st->cu.is_mock || !st->cu.dl_handle) { g_hrg.env_bytes = 0; return; }
    void *s = dlsym(st->cu.dl_handle, "cuStreamWaitValue64_v2");
    if (!s) s = dlsym(st->cu.dl_handle, "cuStreamWaitValue64");
    if (s) memcpy(&g_hrg.wait64, &s, sizeof(s));
    s = dlsym(st->cu.dl_handle, "cuStreamWriteValue64_v2");
    if (!s) s = dlsym(st->cu.dl_handle, "cuStreamWriteValue64");
    if (s) memcpy(&g_hrg.write64, &s, sizeof(s));
    g_hrg.sym_ok = g_hrg.write64 && g_osg.cuMemHostRegister && g_osg.cuMemHostUnregister &&
                   g_osg.cuMemHostGetDevicePointer && g_osg.cuMemHostAlloc && g_osg.cuMemFreeHost;
    if (!g_hrg.sym_ok) g_hrg.env_bytes = 0;
}

/* Effective minimum bytes for pg (per-group DIST_HOSTRED override if active, else env). */
static uint32_t rt_hr_cfg_bytes(RtState *st, const RtDistGroup *pg) {
    rt_hr_resolve(st);
    if (!pg) return 0u;
    int id = pg->pg_id;
    int64_t rg = (id >= 0 && id < RT_MAX_DIST_GROUPS) ? (int64_t)g_hr_req_gen[id] : 0;
    int64_t cg = (id >= 0 && id < RT_MAX_DIST_GROUPS) ? (int64_t)g_dist_close_gen[id] : 0;
    int64_t rb = (id >= 0 && id < RT_MAX_DIST_GROUPS) ? g_hr_req_bytes[id] : -1;
    return (uint32_t)hr_as_cfg_bytes(g_hrg.sym_ok ? 1 : 0, id, rg, cg, rb, (int64_t)g_hrg.env_bytes);
}

/* Chunk bytes of an S-byte message: S / 4 for <= 2 MiB (cuts DMA launch/barrier overhead on B=32/S=128),
 * S / 8 above 2 MiB, rounded up to 64 KiB and clamped to [64 KiB, 1 MiB]. */
static size_t rt_hr_chunk(size_t bytes) {
    return (size_t)hr_as_chunk((int64_t)bytes);
}
/* Counter q of rank r (0 up, 1 red, 2 dn, 3 go_up, 4 go_dn). */
static size_t rt_hr_ctr_off(int r, int q) {
    return (size_t)hr_as_offset(0, r, q);
}
static volatile uint64_t *rt_hr_ctr(RtHrChan *c, int r, int q) { return (volatile uint64_t *)(c->map + rt_hr_ctr_off(r, q)); }
static size_t rt_hr_slot_off(const RtHrChan *c, int r, uint64_t j) {
    (void)c;
    return (size_t)hr_as_offset(1, r, (int64_t)j);
}
static size_t rt_hr_out_off(const RtHrChan *c, uint64_t j) {
    return (size_t)hr_as_offset(2, c->W, (int64_t)j);
}

/* True iff an eager all-reduce of these agreed parameters takes the host-reduced path on this group. */
static bool rt_hr_eligible(RtState *st, const RtDistGroup *pg, const RtSlot *in, const RtSlot *out, int red_op) {
    const RtHrChan *c = &g_hr[pg->pg_id];
    RtHrEligIn q = {(int64_t)rt_hr_cfg_bytes(st, pg),
                    pg->is_nccl ? 1 : 0,
                    pg->world_size,
                    red_op,
                    (int64_t)in->dtype,
                    in->is_cuda ? 1 : 0,
                    out->is_cuda ? 1 : 0,
                    (int64_t)in->nbytes,
                    (c->state == RT_HR_FAILED && c->gen == g_dist_close_gen[pg->pg_id]) ? 1 : 0};
    return hr_as_eligible((const uint8_t *)&q, (int64_t)sizeof(q)) != 0;
}

/* Releases a channel's mapping, registration, stream and events (its streams are idle). */
static void rt_hr_free(RtState *st, RtHrChan *c) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cuda_ok = st && st->is_cuda && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (cuda_ok && c->dn && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(c->dn);
    if (cuda_ok && c->reg && g_osg.cuMemHostUnregister) (void)g_osg.cuMemHostUnregister(c->map);
    /* Keep still-CUDA-registered host mappings mapped under stuck capture to avoid GPU DMA page faults. */
    if (c->map && (!c->reg || !cap_blocked)) munmap(c->map, c->bytes);
    if (c->linked) shm_unlink(c->shm_name);
    if (cuda_ok && c->ev_in && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(c->ev_in);
    if (cuda_ok && c->ev_out && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(c->ev_out);
    if (cuda_ok && c->dn && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(c->dn);
    if (cuda_ok && c->scratch && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(c->scratch);
    if (c->stage) {
        if (cuda_ok && g_osg.cuMemFreeHost) (void)g_osg.cuMemFreeHost(c->stage);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle(c->stage);
    }
    memset(c, 0, sizeof(*c));
}

/* Group teardown hook (rt_dist_close_group). */
static void rt_hr_group_closing(int pg_id) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return;
    RtHrChan *c = &g_hr[pg_id];
    /* Free with the session that set the channel up, never a process-wide cached session: with several
     * in-process sessions the first one may already be gone (use-after-free of its RtState). */
    RtState *owner = c->st;
    if (owner && (c->state != RT_HR_NONE || c->map)) rt_hr_free(owner, c);
}

/* NUMA node of this rank's GPU (sysfs numa_node of its PCI function), or -1. */
static int rt_hr_numa_node(RtState *st) {
    if (!st->cu.dl_handle) return -1;
    CUresult (*bus)(char *, int, CUdevice) = NULL;
    void *s = dlsym(st->cu.dl_handle, "cuDeviceGetPCIBusId");
    if (!s) return -1;
    memcpy(&bus, &s, sizeof(s));
    char id[32] = {0}, path[96];
    if (bus(id, (int)sizeof(id), (CUdevice)st->device_id) != CUDA_SUCCESS) return -1;
    for (char *p = id; *p; ++p) *p = (char)tolower((unsigned char)*p);
    snprintf(path, sizeof(path), "/sys/bus/pci/devices/%s/numa_node", id);
    FILE *f = fopen(path, "r");
    int node = -1;
    if (f) {
        if (fscanf(f, "%d", &node) != 1) node = -1;
        fclose(f);
    }
    return node >= 0 && node < 64 ? node : -1;
}

/* Sets/clears thread NUMA allocation policy so per-rank posix_fallocate allocates tmpfs backing pages on this GPU's
 * local NUMA node (MPOL_BIND=2, MPOL_DEFAULT=0). Best effort: failures change only page placement. */
static void rt_hr_numa_mempolicy(int node) {
#if defined(__linux__) && defined(SYS_set_mempolicy)
    if (node >= 0 && node < 64) {
        unsigned long mask = 1ul << node;
        (void)syscall(SYS_set_mempolicy, 2 /* MPOL_BIND */, &mask, (unsigned long)(sizeof(mask) * 8));
    } else {
        (void)syscall(SYS_set_mempolicy, 0 /* MPOL_DEFAULT */, NULL, 0ul);
    }
#else
    (void)node;
#endif
}

/* Pre-NUMA-pin process CPU affinity count (captured atomically once before the first rt_hr_numa_place or rt_hr_setup). */
static atomic_long g_hr_avail_cpus = 0;

static long rt_hr_capture_avail_cpus(void) {
    long v = atomic_load_explicit(&g_hr_avail_cpus, memory_order_acquire);
    if (v > 0) return v;
    long measured = rt_pool_affinity_count();
    if (measured <= 0) return measured;
    long expected = 0;
    if (!atomic_compare_exchange_strong_explicit(&g_hr_avail_cpus, &expected, measured,
                                                 memory_order_acq_rel, memory_order_acquire)) {
        return expected > 0 ? expected : measured;
    }
    return measured;
}

/* Binds [p, p + len) to NUMA node `node` and narrows the calling thread's affinity to that node's CPUs
 * (preserving any tighter pre-existing taskset/cpuset restriction). Best effort. */
static void rt_hr_numa_place(void *p, size_t len, int node) {
    (void)rt_hr_capture_avail_cpus();
    if (node < 0 || node >= 64) return;
#if defined(__linux__) && defined(SYS_mbind)
    if (p && len > 0) {
        unsigned long mask = 1ul << node;
        (void)syscall(SYS_mbind, p, len, 2 /* MPOL_BIND */, &mask, (unsigned long)(sizeof(mask) * 8), 0u);
    }
#else
    (void)p;
    (void)len;
#endif
#if defined(__linux__)
    char path[96], buf[512] = {0};
    snprintf(path, sizeof(path), "/sys/devices/system/node/node%d/cpulist", node);
    FILE *f = fopen(path, "r");
    if (!f) return;
    size_t n = fread(buf, 1, sizeof(buf) - 1, f);
    fclose(f);
    buf[n] = 0;
    uint8_t cmask[(CPU_SETSIZE + 7) / 8];
    int64_t nbits = hr_as_parse_cpulist((const uint8_t *)buf, (int64_t)n, cmask, (int64_t)sizeof(cmask), CPU_SETSIZE);
    if (nbits > 0) {
        cpu_set_t set, cur;
        CPU_ZERO(&set);
        for (int c = 0; c < CPU_SETSIZE; ++c) {
            if ((cmask[c >> 3] >> (c & 7)) & 1u) CPU_SET(c, &set);
        }
        CPU_ZERO(&cur);
        if (sched_getaffinity(0, sizeof(cur), &cur) == 0 && CPU_COUNT(&cur) > 0) {
            cpu_set_t inter;
            CPU_AND(&inter, &set, &cur);
            if (CPU_COUNT(&inter) > 0) (void)sched_setaffinity(0, sizeof(inter), &inter);
        } else {
            (void)sched_setaffinity(0, sizeof(set), &set);
        }
    }
#endif
}

/* One bounded NCCL all-gather of a 256 B record; the gathered records land in stage + RT_HR_REC * (W + 1). */
static bool rt_hr_allgather(RtState *st, RtDistGroup *pg, RtHrChan *c, const RtHrRec *rec, char *errcode, char *errbuf,
                            size_t errsz) {
    uint8_t *h = (uint8_t *)c->stage;
    size_t W = (size_t)pg->world_size;
    memcpy(h, rec, RT_HR_REC);
    CUstream s = st->cu.stream;
    rt_nccl_mark_launch(st);
    if (st->cu.cuMemcpyHtoDAsync_v2(c->scratch, h, RT_HR_REC, s) != CUDA_SUCCESS ||
        g_nccl.ncclAllGather((const void *)(uintptr_t)c->scratch, (void *)(uintptr_t)(c->scratch + RT_HR_REC), RT_HR_REC,
                             ncclUint8, pg->nccl_comm, s) != ncclSuccess ||
        st->cu.cuMemcpyDtoHAsync_v2(h + RT_HR_REC * (W + 1), c->scratch + RT_HR_REC, RT_HR_REC * W, s) != CUDA_SUCCESS) {
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "host-reduce channel setup all-gather failed");
    }
    return rt_nccl_wait(st, pg, "host-reduce channel setup", errcode, errbuf, errsz);
}

/* True iff every gathered record of `phase` reports ok. */
static bool rt_hr_all_ok(const RtHrChan *c, int W, uint32_t phase) {
    const uint8_t *all = (const uint8_t *)c->stage + RT_HR_REC * (size_t)(W + 1);
    return hr_as_all_ok(all, (int64_t)((size_t)W * RT_HR_REC), W, (int64_t)phase) != 0;
}

static void rt_hr_pool_start(int W, long avail_cpus); /* below */

/* Marks c FAILED after tearing down resources while preserving gen and owner. */
static void rt_hr_fail_chan(RtState *st, RtHrChan *c) {
    uint64_t gen = c->gen;
    rt_hr_free(st, c);
    c->state = RT_HR_FAILED;
    c->gen = gen;
    c->st = st;
}

/* Collective channel setup (first eligible collective, after the agreed schedule exchange). Returns false only when
 * an exchange failed (the communicator is aborted); a local failure marks the channel FAILED on every rank. */
static bool rt_hr_setup(RtState *st, RtDistGroup *pg, RtHrChan *c, char *errcode, char *errbuf, size_t errsz) {
    if (c->map || c->state != RT_HR_NONE) rt_hr_free(c->st ? c->st : st, c);
    c->st = st;
    c->W = pg->world_size;
    c->rank = pg->rank;
    c->gen = g_dist_close_gen[pg->pg_id];
    c->state = RT_HR_FAILED;
    c->bytes = (size_t)hr_as_offset(3, c->W, 0);
    size_t W = (size_t)c->W;
    bool ok = st->cu.cuMemAlloc_v2(&c->scratch, RT_HR_REC * (W + 1)) == CUDA_SUCCESS &&
              g_osg.cuMemHostAlloc(&c->stage, 2u * RT_HR_REC * (W + 1), 0u) == CUDA_SUCCESS;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "host-reduce channel setup buffers");
        rt_hr_fail_chan(st, c);
        return false;
    }
    RtHrRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.magic = RT_HR_MAGIC;
    rec.rank = pg->rank;
    rec.phase = 1;
    if (pg->rank == 0) {
        static _Atomic uint32_t ctr = 0;
        uint32_t id = atomic_fetch_add_explicit(&ctr, 1u, memory_order_relaxed) + 1u;
        snprintf(c->shm_name, sizeof(c->shm_name), "/alien-hr-%d-%d-%" PRIu64 "-%u", (int)getpid(), pg->pg_id, c->gen, id);
        int fd = shm_open(c->shm_name, O_RDWR | O_CREAT | O_EXCL, 0600);
        bool ok0 = false;
        if (fd >= 0) {
            c->linked = true;
            if (ftruncate(fd, (off_t)c->bytes) == 0 && rt_posix_fallocate(fd, 0, (off_t)RT_HR_CTL) == 0) ok0 = true;
            close(fd);
            if (!ok0) {
                shm_unlink(c->shm_name);
                c->linked = false;
            }
        }
        rec.ok = ok0;
        snprintf(rec.shm_name, sizeof(rec.shm_name), "%s", c->shm_name);
    } else {
        rec.ok = 1;
    }
    if (!rt_hr_allgather(st, pg, c, &rec, errcode, errbuf, errsz)) {
        rt_hr_fail_chan(st, c);
        return false;
    }
    const RtHrRec *all = (const RtHrRec *)((const uint8_t *)c->stage + RT_HR_REC * (W + 1));
    bool ok1 = rt_hr_all_ok(c, c->W, 1), falloc_ok = false;
    int node = rt_hr_numa_node(st);
    long avail_cpus = rt_hr_capture_avail_cpus();
    if (ok1) {
        char name[64];
        snprintf(name, sizeof(name), "%.*s", (int)(sizeof(all[0].shm_name) - 1), all[0].shm_name);
        int sflags = O_RDWR | O_NONBLOCK;
#ifdef O_NOFOLLOW
        sflags |= O_NOFOLLOW;
#endif
        int fd = hr_as_shm_name_ok((const uint8_t *)name, (int64_t)strlen(name)) ? shm_open(name, sflags, 0600) : -1;
        if (fd >= 0) {
            struct stat sb;
            if (fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_uid == geteuid() &&
                (sb.st_mode & 0077) == 0 && sb.st_size >= 0 && (size_t)sb.st_size == c->bytes) {
                rt_hr_numa_place(NULL, 0, node);
                rt_hr_numa_mempolicy(node);
                bool aok = rt_posix_fallocate(fd, (off_t)rt_hr_slot_off(c, c->rank, 0),
                                              (off_t)((size_t)RT_HR_DEPTH * RT_HR_MAX_CHUNK)) == 0;
                size_t ooff = (size_t)hr_as_offset(5, c->W, c->rank);
                size_t olen = (size_t)hr_as_offset(6, c->W, c->rank);
                for (unsigned j = 0; aok && j < RT_HR_DEPTH; ++j)
                    aok = rt_posix_fallocate(fd, (off_t)(rt_hr_out_off(c, j) + ooff), (off_t)olen) == 0;
                rt_hr_numa_mempolicy(-1);
                if (aok) {
                    void *m = mmap(NULL, c->bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                    if (m != MAP_FAILED) {
                        c->map = (uint8_t *)m;
                        memset(c->map + rt_hr_slot_off(c, c->rank, 0), 0, (size_t)RT_HR_DEPTH * RT_HR_MAX_CHUNK);
                        for (unsigned j = 0; j < RT_HR_DEPTH; ++j)
                            memset(c->map + rt_hr_out_off(c, j) + ooff, 0, olen);
                        if (pg->rank == 0) memset(c->map, 0, RT_HR_CTL);
                        falloc_ok = true;
                    }
                }
            }
            close(fd);
        }
    }
    rec.phase = 2;
    rec.ok = ok1 && falloc_ok && c->map != NULL;
    if (!rt_hr_allgather(st, pg, c, &rec, errcode, errbuf, errsz)) {
        rt_hr_fail_chan(st, c);
        return false;
    }
    bool lok = rt_hr_all_ok(c, c->W, 2) && g_osg.cuMemHostRegister(c->map, c->bytes, 0x1u | 0x2u) == CUDA_SUCCESS;
    c->reg = lok;
    lok = lok && g_osg.cuMemHostGetDevicePointer(&c->dev, c->map, 0) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->dn, 0x1u) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_in, 0x2u) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_out, 0x2u) == CUDA_SUCCESS;
    rec.phase = 3;
    rec.ok = lok;
    if (!rt_hr_allgather(st, pg, c, &rec, errcode, errbuf, errsz)) {
        rt_hr_fail_chan(st, c);
        return false;
    }
    if (c->linked) {
        shm_unlink(c->shm_name);
        c->linked = false;
    }
    if (!rt_hr_all_ok(c, c->W, 3)) {
        rt_hr_fail_chan(st, c);
        return true;
    }
    c->gseq = 0;
    c->cseq = 0;
    for (unsigned j = 0; j < RT_HR_DEPTH; ++j) c->slot_last[j] = c->pend_prev[j] = UINT64_MAX;
    c->state = RT_HR_READY;
    rt_hr_pool_start(c->W, avail_cpus);
    return true;
}

/* bf16 bits -> f32 and back (round to nearest even, quiet NaN): the cvt.rn.bf16.f32 rule. */
static inline float rt_hr_bf2f(uint16_t b) {
    uint32_t u = (uint32_t)b << 16;
    float f;
    memcpy(&f, &u, 4);
    return f;
}
static inline uint16_t rt_hr_f2bf(float f) {
    uint32_t u;
    memcpy(&u, &f, 4);
    if ((u & 0x7fffffffu) > 0x7f800000u) return (uint16_t)((u >> 16) | 0x40u);
    u += 0x7fffu + ((u >> 16) & 1u);
    return (uint16_t)(u >> 16);
}

/* Sums elements [e0, e1) of the W slots of chunk slot j into the shared output chunk, in rank order in f32,
 * optionally scaling by scale (1.0 for sum, 1/W for mean). Uses AVX-512 / AVX2 when built natively, else scalar. */
static void rt_hr_reduce(RtHrChan *c, uint64_t j, bool bf16, float scale, size_t e0, size_t e1) {
    const int W = c->W;
    const bool do_scale = (scale != 1.0f);
    const uint8_t *srcs[8];
    for (int q = 0; q < W; ++q) srcs[q] = c->map + rt_hr_slot_off(c, q, j);
    uint8_t *dst = c->map + rt_hr_out_off(c, j);
    size_t b = e0;

#if defined(__x86_64__) && defined(__AVX512F__) && defined(__AVX512BW__) && defined(__AVX512VL__)
    {
        const __m512 vscale = _mm512_set1_ps(scale);
        if (bf16) {
            uint16_t *y = (uint16_t *)dst;
            for (; b + 16u <= e1; b += 16u) {
                __m512 acc = _mm512_castsi512_ps(_mm512_slli_epi32(
                    _mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)((const uint16_t *)srcs[0] + b))), 16));
                for (int q = 1; q < W; ++q) {
                    __m512 fq = _mm512_castsi512_ps(_mm512_slli_epi32(
                        _mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)((const uint16_t *)srcs[q] + b))), 16));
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
                _mm256_storeu_si256((__m256i *)(y + b), _mm512_cvtepi32_epi16(res));
            }
        } else {
            float *y = (float *)dst;
            for (; b + 16u <= e1; b += 16u) {
                __m512 acc = _mm512_loadu_ps((const float *)srcs[0] + b);
                for (int q = 1; q < W; ++q) acc = _mm512_add_ps(acc, _mm512_loadu_ps((const float *)srcs[q] + b));
                if (do_scale) acc = _mm512_mul_ps(acc, vscale);
                _mm512_storeu_ps(y + b, acc);
            }
        }
    }
#elif defined(__x86_64__) && defined(__AVX2__)
    {
        const __m256 vscale = _mm256_set1_ps(scale);
        if (!bf16) {
            float *y = (float *)dst;
            for (; b + 8u <= e1; b += 8u) {
                __m256 acc = _mm256_loadu_ps((const float *)srcs[0] + b);
                for (int q = 1; q < W; ++q) acc = _mm256_add_ps(acc, _mm256_loadu_ps((const float *)srcs[q] + b));
                if (do_scale) acc = _mm256_mul_ps(acc, vscale);
                _mm256_storeu_ps(y + b, acc);
            }
        }
    }
#endif

    enum { BLK = 2048 };
    float acc[BLK];
    for (; b < e1; b += BLK) {
        size_t n = e1 - b < BLK ? e1 - b : BLK;
        if (bf16) {
            const uint16_t *x0 = (const uint16_t *)srcs[0] + b;
            for (size_t i = 0; i < n; ++i) acc[i] = rt_hr_bf2f(x0[i]);
        } else {
            memcpy(acc, (const float *)srcs[0] + b, n * sizeof(float));
        }
        for (int q = 1; q < W; ++q) {
            if (bf16) {
                const uint16_t *x = (const uint16_t *)srcs[q] + b;
                for (size_t i = 0; i < n; ++i) acc[i] += rt_hr_bf2f(x[i]);
            } else {
                const float *x = (const float *)srcs[q] + b;
                for (size_t i = 0; i < n; ++i) acc[i] += x[i];
            }
        }
        if (do_scale) {
            for (size_t i = 0; i < n; ++i) acc[i] *= scale;
        }
        if (bf16) {
            uint16_t *y = (uint16_t *)dst + b;
            for (size_t i = 0; i < n; ++i) y[i] = rt_hr_f2bf(acc[i]);
        } else {
            memcpy((float *)dst + b, acc, n * sizeof(float));
        }
    }
}

/* Reduction helpers: ALIEN_ML_DIST_HOSTRED_THREADS (default min(7, max(1, nproc/W - 1))) threads per daemon share each chunk shard with the RPC
 * thread. Helpers spin for a short grace window (~3 ms) after a collective before sleeping on the condvar, eliminating
 * per-collective mutex/futex wakeup latency across back-to-back TP prefill collectives. */
#define RT_HR_MAX_THREADS 15
#define RT_HR_IDLE_SPIN_NS 3000000LL
static struct {
    bool started;
    int n;
    pthread_t tid[RT_HR_MAX_THREADS];
    pthread_mutex_t mu;
    pthread_cond_t cv;
    atomic_int active;
    atomic_int sleeping;
    atomic_int stop;
    atomic_uint_fast64_t gen;
    atomic_int done;
    RtHrChan *c;
    uint64_t j;
    bool bf16;
    float scale;
    size_t e0, e1;
} g_hrp = { .mu = PTHREAD_MUTEX_INITIALIZER, .cv = PTHREAD_COND_INITIALIZER };

/* Part p of the current job's [e0, e1) split into n + 1 parts on 64-element boundaries. */
static void rt_hr_part(int p, size_t *a, size_t *b) {
    uint64_t ab[2] = {g_hrp.e0, g_hrp.e0};
    (void)hr_as_part((int64_t)g_hrp.e0, (int64_t)g_hrp.e1, g_hrp.n, p, (uint8_t *)ab, 16);
    *a = (size_t)ab[0];
    *b = (size_t)ab[1];
}

/* Helper thread body: one part per job generation with short idle spin window before sleeping. */
static void *rt_hr_worker(void *arg) {
    int me = (int)(intptr_t)arg;
    uint_fast64_t seen = 0;
    int64_t idle_since = 0;
    unsigned idle_spins = 0;
    for (;;) {
        uint_fast64_t g = atomic_load_explicit(&g_hrp.gen, memory_order_acquire);
        if (g == seen) {
            if (atomic_load_explicit(&g_hrp.stop, memory_order_acquire)) break;
            if (!atomic_load_explicit(&g_hrp.active, memory_order_acquire)) {
                if (idle_since == 0) {
                    idle_since = rt_fx_now_ns();
                    idle_spins = 0;
                }
                if ((++idle_spins & 1023u) == 0 && rt_fx_now_ns() - idle_since >= RT_HR_IDLE_SPIN_NS) {
                    pthread_mutex_lock(&g_hrp.mu);
                    atomic_fetch_add_explicit(&g_hrp.sleeping, 1, memory_order_seq_cst);
                    while (!atomic_load_explicit(&g_hrp.stop, memory_order_seq_cst) &&
                           !atomic_load_explicit(&g_hrp.active, memory_order_seq_cst) &&
                           atomic_load_explicit(&g_hrp.gen, memory_order_seq_cst) == seen) {
                        pthread_cond_wait(&g_hrp.cv, &g_hrp.mu);
                    }
                    atomic_fetch_sub_explicit(&g_hrp.sleeping, 1, memory_order_seq_cst);
                    pthread_mutex_unlock(&g_hrp.mu);
                    idle_since = 0;
                } else {
                    rt_cpu_relax();
                }
            } else {
                idle_since = 0;
                rt_cpu_relax();
            }
            continue;
        }
        seen = g;
        idle_since = 0;
        size_t a, b;
        rt_hr_part(me + 1, &a, &b);
        if (b > a) rt_hr_reduce(g_hrp.c, g_hrp.j, g_hrp.bf16, g_hrp.scale, a, b);
        atomic_fetch_add_explicit(&g_hrp.done, 1, memory_order_release);
    }
    return NULL;
}

/* Starts the cleanly-joined helper pool once (best effort: fewer threads only cost speed). */
static void rt_hr_pool_start(int W, long avail_cpus) {
    if (g_hrp.started) return;
    g_hrp.started = true;
    g_hrp.n = 0;
    atomic_store_explicit(&g_hrp.stop, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.active, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.sleeping, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.gen, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.done, 0, memory_order_relaxed);
    const char *v = getenv("ALIEN_ML_DIST_HOSTRED_THREADS");
    long nproc = avail_cpus > 0 ? avail_cpus : sysconf(_SC_NPROCESSORS_ONLN);
    int want = (int)hr_as_thread_want((const uint8_t *)(v ? v : ""), v ? (int64_t)strlen(v) : 0, W, (int64_t)nproc);
    for (int i = 0; i < want; ++i) {
        if (pthread_create(&g_hrp.tid[i], NULL, rt_hr_worker, (void *)(intptr_t)i) != 0) break;
        g_hrp.n = i + 1;
    }
}

/* Stops and joins all host-reduce helper threads (zero detached threads on daemon/FFI teardown). */
static void rt_hr_pool_destroy(void) {
    if (!g_hrp.started) return;
    pthread_mutex_lock(&g_hrp.mu);
    atomic_store_explicit(&g_hrp.stop, 1, memory_order_seq_cst);
    pthread_cond_broadcast(&g_hrp.cv);
    pthread_mutex_unlock(&g_hrp.mu);
    for (int i = 0; i < g_hrp.n; ++i) pthread_join(g_hrp.tid[i], NULL);
    g_hrp.n = 0;
    g_hrp.started = false;
    atomic_store_explicit(&g_hrp.stop, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.active, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.sleeping, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.gen, 0, memory_order_relaxed);
    atomic_store_explicit(&g_hrp.done, 0, memory_order_relaxed);
}

/* Process-shutdown teardown for all remaining host-reduce channels and helper threads. */
static void rt_hr_cleanup_all(RtState *st) {
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_hr[i].state != RT_HR_NONE || g_hr[i].map) {
            rt_hr_free(g_hr[i].st ? g_hr[i].st : st, &g_hr[i]);
        }
    }
    rt_hr_pool_destroy();
}

/* Marks a collective running (helpers spin; condvar broadcast only when helpers actually slept). */
static void rt_hr_pool_active(int on) {
    atomic_store_explicit(&g_hrp.active, on, memory_order_seq_cst);
    if (on && atomic_load_explicit(&g_hrp.sleeping, memory_order_seq_cst) > 0) {
        pthread_mutex_lock(&g_hrp.mu);
        pthread_cond_broadcast(&g_hrp.cv);
        pthread_mutex_unlock(&g_hrp.mu);
    }
}

/* rt_hr_reduce over [e0, e1) shared with the helpers (the caller takes part 0, then waits for the others). */
static void rt_hr_par_reduce(RtHrChan *c, uint64_t j, bool bf16, float scale, size_t e0, size_t e1) {
    if (g_hrp.n == 0 || e1 - e0 < 4096u) {
        rt_hr_reduce(c, j, bf16, scale, e0, e1);
        return;
    }
    g_hrp.c = c;
    g_hrp.j = j;
    g_hrp.bf16 = bf16;
    g_hrp.scale = scale;
    g_hrp.e0 = e0;
    g_hrp.e1 = e1;
    atomic_store_explicit(&g_hrp.done, 0, memory_order_relaxed);
    atomic_fetch_add_explicit(&g_hrp.gen, 1, memory_order_seq_cst);
    if (atomic_load_explicit(&g_hrp.sleeping, memory_order_seq_cst) > 0) {
        pthread_mutex_lock(&g_hrp.mu);
        pthread_cond_broadcast(&g_hrp.cv);
        pthread_mutex_unlock(&g_hrp.mu);
    }
    size_t a, b;
    rt_hr_part(0, &a, &b);
    if (b > a) rt_hr_reduce(c, j, bf16, scale, a, b);
    while (atomic_load_explicit(&g_hrp.done, memory_order_acquire) < g_hrp.n) rt_cpu_relax();
}

/* Spins until counter q of every rank is >= v (acquire), bounded by deadline_ns. */
static bool rt_hr_wait_all(RtHrChan *c, int q, uint64_t v, uint64_t deadline_ns) {
    for (int r = 0; r < c->W; ++r) {
        const volatile uint64_t *ctr = rt_hr_ctr(c, r, q);
        unsigned spin = 0;
        while (__atomic_load_n(ctr, __ATOMIC_ACQUIRE) < v) {
            if ((++spin & 1023u) == 0) {
                if ((uint64_t)rt_fx_now_ns() > deadline_ns) return false;
                if ((spin & 0xfffffu) == 0) sched_yield();
            }
            rt_cpu_relax();
        }
    }
    return true;
}

/* Publishes this rank's counter q = v (release). */
static void rt_hr_set(RtHrChan *c, int q, uint64_t v) {
    __atomic_store_n(rt_hr_ctr(c, c->rank, q), v, __ATOMIC_RELEASE);
}

/* Enqueues chunk k's D2H upload + completion write64 onto up stream (zero wait64 stalls). */
static bool rt_hr_enqueue_up_chunk(RtState *st, RtHrChan *c, CUdeviceptr src, size_t off, size_t len,
                                   uint64_t g, uint64_t j) {
    CudaApi *cu = &st->cu;
    CUstream up = cu->stream;
    return cu->cuMemcpyDtoHAsync_v2(c->map + rt_hr_slot_off(c, c->rank, j), src + off, len, up) == CUDA_SUCCESS &&
           g_hrg.write64(up, c->dev + rt_hr_ctr_off(c->rank, 0), g + 1, 0x0u) == CUDA_SUCCESS;
}

/* Enqueues chunk k's H2D download + completion write64 onto dn stream right after all ranks reduced it. */
static bool rt_hr_enqueue_dn_chunk(RtState *st, RtHrChan *c, CUdeviceptr dst, size_t off, size_t len,
                                   uint64_t g, uint64_t j) {
    CudaApi *cu = &st->cu;
    CUstream dn = c->dn;
    return cu->cuMemcpyHtoDAsync_v2(dst + off, c->map + rt_hr_out_off(c, j), len, dn) == CUDA_SUCCESS &&
           g_hrg.write64(dn, c->dev + rt_hr_ctr_off(c->rank, 2), g + 1, 0x0u) == CUDA_SUCCESS;
}

/* Zero-wait64 pipelined full-duplex CPU+DMA collective loop:
 *  - First min(n, RT_HR_DEPTH) input slots are guaranteed free (previous collective finished all reductions),
 *    so their D2H uploads enqueue immediately onto `up` with zero GPU wait64 polls.
 *  - As each chunk k finishes D2H across all ranks and its output slot's prior H2D completes, CPU reduces
 *    its 1/W shard with AVX-512, waits for peers' reductions, and immediately enqueues chunk k's H2D on `dn`
 *    (zero wait64 on `dn`) plus chunk k + RT_HR_DEPTH's D2H on `up` (now that input slot j is free again). */
static bool rt_hr_run_pipe(RtState *st, RtHrChan *c, CUdeviceptr src, CUdeviceptr dst, bool bf16, float scale,
                           size_t esz, size_t bytes, size_t chunk, uint64_t g0, uint64_t n, uint64_t deadline_ns,
                           char *errcode, char *errbuf, size_t errsz) {
    uint64_t init_n = n < RT_HR_DEPTH ? n : RT_HR_DEPTH;
    RtHrPipeIn pin = {(int64_t)bytes, (int64_t)chunk, 0, (int64_t)g0, c->rank, c->W, (int64_t)esz};
    RtHrPipeMeta pm = {0};
    for (uint64_t k = 0; k < init_n; ++k) {
        pin.k = (int64_t)k;
        (void)hr_as_pipe_chunk((const uint8_t *)&pin, (int64_t)sizeof(pin), (uint8_t *)&pm, (int64_t)sizeof(pm));
        c->pend_prev[pm.j] = c->slot_last[pm.j];
        c->slot_last[pm.j] = (uint64_t)pm.g;
        if (!rt_hr_enqueue_up_chunk(st, c, src, (size_t)pm.off, (size_t)pm.clen, (uint64_t)pm.g, (uint64_t)pm.j))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "host-reduce initial D2H enqueue failed");
    }
    for (uint64_t k = 0; k < n; ++k) {
        pin.k = (int64_t)k;
        (void)hr_as_pipe_chunk((const uint8_t *)&pin, (int64_t)sizeof(pin), (uint8_t *)&pm, (int64_t)sizeof(pm));
        uint64_t g = (uint64_t)pm.g, j = (uint64_t)pm.j, prev = c->pend_prev[j];
        if (!rt_hr_wait_all(c, 0, g + 1, deadline_ns)) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_TIMEOUT", "host-reduce D2H wait timed out on chunk %" PRIu64, k);
        if (prev != UINT64_MAX && !rt_hr_wait_all(c, 2, prev + 1, deadline_ns)) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_TIMEOUT", "host-reduce output-slot wait timed out on chunk %" PRIu64, k);
        rt_hr_par_reduce(c, j, bf16, scale, (size_t)pm.e0, (size_t)pm.e1);
        rt_hr_set(c, 1, g + 1);
        if (!rt_hr_wait_all(c, 1, g + 1, deadline_ns)) return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_TIMEOUT", "host-reduce peer-reduce wait timed out on chunk %" PRIu64, k);
        if (!rt_hr_enqueue_dn_chunk(st, c, dst, (size_t)pm.off, (size_t)pm.clen, g, j))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "host-reduce H2D enqueue failed on chunk %" PRIu64,
                                k);
        if (k + RT_HR_DEPTH < n) {
            pin.k = (int64_t)(k + RT_HR_DEPTH);
            (void)hr_as_pipe_chunk((const uint8_t *)&pin, (int64_t)sizeof(pin), (uint8_t *)&pm, (int64_t)sizeof(pm));
            c->pend_prev[j] = c->slot_last[j];
            c->slot_last[j] = (uint64_t)pm.g;
            if (!rt_hr_enqueue_up_chunk(st, c, src, (size_t)pm.off, (size_t)pm.clen, (uint64_t)pm.g, j))
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA",
                                    "host-reduce next D2H enqueue failed on chunk %" PRIu64, k + RT_HR_DEPTH);
        }
    }
    if (st->cu.cuEventRecord(c->ev_out, c->dn) != CUDA_SUCCESS ||
        st->cu.cuStreamWaitEvent(st->cu.stream, c->ev_out, 0) != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "host-reduce stream join failed");
    return true;
}

typedef struct {
    volatile uint64_t seq;
    DistPreflight pf;
    uint8_t pad[64 - sizeof(uint64_t) - sizeof(DistPreflight)];
} RtHrPfSlot;
_Static_assert(sizeof(RtHrPfSlot) == 64, "RtHrPfSlot cache-line size");

/* SHM preflight slot for ring index (cseq & 3) and rank r inside the 4 KiB control page (bytes 512..2559). */
static RtHrPfSlot *rt_hr_pf_slot(RtHrChan *c, uint64_t cseq, int r) {
    return (RtHrPfSlot *)(c->map + (size_t)hr_as_offset(4, (int64_t)cseq, r));
}

/* Fast lock-free SHM schedule verification once the channel is READY (< 1 us, zero GPU sync). */
static bool rt_hr_shm_preflight(RtHrChan *c, RtDistGroup *pg, const DistPreflight *local,
                                uint64_t deadline_ns, char *errcode, char *errbuf, size_t errsz) {
    uint64_t next = c->cseq + 1u;
    RtHrPfSlot *mine = rt_hr_pf_slot(c, next, c->rank);
    mine->pf = *local;
    __atomic_store_n(&mine->seq, next, __ATOMIC_RELEASE);
    for (int r = 0; r < c->W; ++r) {
        RtHrPfSlot *ps = rt_hr_pf_slot(c, next, r);
        unsigned spin = 0;
        while (__atomic_load_n(&ps->seq, __ATOMIC_ACQUIRE) < next) {
            if ((++spin & 1023u) == 0) {
                if ((uint64_t)rt_fx_now_ns() > deadline_ns) {
                    rt_dist_abort_group(pg);
                    return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_TIMEOUT", "host-reduce preflight timed out waiting for rank %d", r);
                }
                if ((spin & 0xfffffu) == 0) sched_yield();
            }
            rt_cpu_relax();
        }
        const DistPreflight *p = &ps->pf;
        if (!hr_as_pf_match((const uint8_t *)local, (int64_t)sizeof(*local), (const uint8_t *)p, (int64_t)sizeof(*p))) {
            rt_dist_abort_group(pg);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH", "host-reduce schedule mismatch with rank %d (op=%d vs %d, seq=%" PRId64 " vs %" PRId64 ", numel=%" PRId64 " vs %" PRId64 ")", r, local->op_code, p->op_code, local->seq_num, p->seq_num, local->meta1, p->meta1);
        }
    }
    c->cseq = next;
    return true;
}

/* Host-reduced eager all-reduce: 0 = not taken (caller runs NCCL), 1 = done, -1 = failed (errcode set). Runs the
 * NCCL schedule exchange once during setup; once READY, every eager NCCL DIST_ALLREDUCE on the group (eligible or not)
 * verifies agreement via lock-free SHM preflight so any rank-local DIST_HOSTRED mismatch fails immediately. */
static int rt_hr_allreduce(RtState *st, RtDistGroup *pg, DistPreflight *npf, RtSlot *in, RtSlot *out, int red_op,
                           char *errcode, char *errbuf, size_t errsz) {
    /* On Blackwell NVLink-5 (cc >= 10 with native peer atomics), NCCL NVLink outperforms PCIe host-reduce. */
    const char *force_hr = getenv("ALIEN_ML_DIST_HOSTRED_FORCE");
    if (!(force_hr && strcmp(force_hr, "1") == 0) && rt_os_prefer_p2p(st)) return 0;
    RtHrChan *c = &g_hr[pg->pg_id];
    bool ready = (c->state == RT_HR_READY && c->gen == g_dist_close_gen[pg->pg_id]);
    bool elig = rt_hr_eligible(st, pg, in, out, red_op);
    if (!elig && !ready) return 0;
    uint64_t tmo = pg->timeout_ms > 0 ? (uint64_t)pg->timeout_ms : 60000u;
    uint64_t deadline = (uint64_t)rt_fx_now_ns() + tmo * 1000000ull;
    if (!ready) {
        npf->op_code = RT_HR_OP;
        if (!dist_nccl_preflight(st, pg, npf, true, NULL, errcode, errbuf, errsz)) return -1;
        if (!rt_hr_setup(st, pg, c, errcode, errbuf, errsz)) return -1;
        if (c->state != RT_HR_READY) {
            g_hrg.n_fallbacks++;
            npf->op_code = 1;
            return 0; /* every rank agreed the channel failed: NCCL (its own exchange already ran; op 1 runs next) */
        }
    } else {
        npf->op_code = elig ? RT_HR_OP : 1;
        if (!rt_hr_shm_preflight(c, pg, npf, deadline, errcode, errbuf, errsz)) return -1;
        if (!elig) return 0; /* all ranks agreed this collective uses NCCL */
        if (!rt_nccl_comm_order_sync_op(st, pg, errcode, errbuf, errsz)) return -1;
    }
    size_t bytes = in->nbytes, chunk = rt_hr_chunk(bytes), esz = in->dtype == DT_BF16 ? 2u : 4u;
    uint64_t n = (bytes + chunk - 1u) / chunk, g0 = c->gseq;
    float scale = (red_op == 1) ? (1.0f / (float)c->W) : 1.0f;
    rt_hr_pool_active(1);
    bool pipe_ok = rt_hr_run_pipe(st, c, in->dev_ptr, out->dev_ptr, in->dtype == DT_BF16, scale, esz, bytes, chunk,
                                  g0, n, deadline, errcode, errbuf, errsz);
    rt_hr_pool_active(0);
    if (!pipe_ok) {
        rt_dist_abort_group(pg);
        return -1;
    }
    c->gseq = g0 + n;
    g_hrg.n_colls++;
    g_hrg.n_bytes += bytes;
    g_hrg.n_chunks += n;
    return 1;
}

/* DIST_HOSTRED <pg> <bytes|-1>: sets this rank's per-group host-reduce threshold (0 = off, -1 = env). */
static int rt_hr_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload, size_t payload_sz,
                              char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "DIST_HOSTRED") != 0) return 0;
    int id = 0;
    int64_t v = 0;
    if (ntoks != 5 || !rt_parse_int(toks[3], &id) ||
        !hr_as_parse_i64_bound((const uint8_t *)toks[4], (int64_t)strlen(toks[4]), -1, (int64_t)(1ull << 31),
                               (uint8_t *)&v, 8)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "DIST_HOSTRED expects pg bytes|-1");
        return -1;
    }
    if (!rt_dist_group_live(id)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid or inactive pg_id %d", id);
        return -1;
    }
    rt_hr_resolve(st);
    g_hr_req_bytes[id] = v;
    g_hr_req_gen[id] = g_dist_close_gen[id] + 1u;
    snprintf(payload, payload_sz, "hostred_bytes=%u", rt_hr_cfg_bytes(st, &g_dist_groups[id]));
    return 1;
}

#endif /* ALIEN_ML_RT_DIST_HOSTRED_H */
