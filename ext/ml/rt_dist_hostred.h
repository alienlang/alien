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
 * Protocol (one eager DIST_ALLREDUCE of S bytes, f32 / bf16 sum, every rank of an NCCL group on one host). A POSIX shm
 * segment per group holds, for every rank, RT_HR_DEPTH input chunk slots, RT_HR_DEPTH shared output chunks and one
 * 64-byte line of monotonic u64 counters per rank (up, red, dn, go_up, go_dn), registered DEVICEMAP on every rank.
 * Chunk g of the group's running chunk sequence (identical on every rank: the same collectives in the same order) uses
 * slot pair g % DEPTH; slot_last[] remembers each pair's previous user.
 *   GPU (session stream) per chunk:  wait go_up >= g + 1; DtoH contribution -> own slot; write up = g + 1
 *   GPU (private stream)  per chunk:  wait go_dn >= g + 1; HtoD shared output -> dst; write dn = g + 1
 *   CPU (the RPC thread + helpers) per chunk: every up >= g + 1 and every dn > the pair's previous user (output chunk
 *        free) -> sum this rank's 1 / W shard of the chunk over the W slots in rank order in f32 (one rounding: the W6
 *        two-shot rule, so eager results equal the captured two-shot ones bit for bit) -> red = g + 1 -> every
 *        red >= g + 1 -> go_dn = g + 1 -> go_up of chunk g + DEPTH (its pair is free once every rank reduced chunk g).
 * The session stream waits on the private stream's last download (event), so later kernels see the result; the call
 * returns as soon as the CPU side is done (stream-ordered like NCCL). Chunk size: a pure function of S (S / 8 rounded
 * up to 64 KiB, clamped to [64 KiB, 1 MiB]), so every rank splits identically. Placement: each rank binds its input
 * slots to its GPU's NUMA node (mbind before first touch) and its reducing threads to that node's CPUs.
 * Graph-captured collectives keep the one- / two-shot and NCCL paths: a captured variant (base-relative wait / publish
 * kernels on two graph branches) was measured 2x slower than two-shot at 256 KiB-1 MiB and can deadlock when the
 * branches alias one hardware queue, so it was not kept.
 *
 * Agreement. Eligibility uses only agreed inputs (the verified record: numel, dtype, op) and ALIEN_ML_DIST_HOSTRED_BYTES
 * (default 0 = off; minimum message bytes). An eligible rank exchanges its schedule record with op code RT_HR_OP instead
 * of 1, so ranks configured differently fail together with ERR_DIST_SCHEDULE_MISMATCH. The first eligible collective of
 * a group sets the segment up collectively (three bounded NCCL all-gathers of a 256 B record: name, first-touch done,
 * mapping ok); if any rank fails, every rank marks the channel failed and this and later collectives use NCCL.
 *
 * Bounds. Every CPU spin has the group's timeout (pg->timeout_ms, 60 s for 0). On expiry the rank releases its own
 * GPU waits (go_up / go_dn = UINT64_MAX / 2, so its streams drain), aborts the group and fails with ERR_DIST_TIMEOUT. */

#include <sys/mman.h>
#include <sys/syscall.h>
#include <fcntl.h>
#include <sched.h>

#define RT_HR_DEPTH 8u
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
_Static_assert(sizeof(RtHrRec) == RT_HR_REC, "RtHrRec wire size");

static RtHrChan g_hr[RT_MAX_DIST_GROUPS];
static struct {
    bool tried;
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
    rt_os_resolve(st); /* the host-registration entry points */
    const char *v = getenv("ALIEN_ML_DIST_HOSTRED_BYTES");
    char *end = NULL;
    unsigned long long b = v && *v ? strtoull(v, &end, 10) : 0ull;
    g_hrg.env_bytes = (end && *end == 0 && b <= (1ull << 31)) ? (uint32_t)b : 0u;
    if (st->cu.is_mock || !st->cu.dl_handle) { g_hrg.env_bytes = 0; return; }
    void *s = dlsym(st->cu.dl_handle, "cuStreamWaitValue64_v2");
    if (!s) s = dlsym(st->cu.dl_handle, "cuStreamWaitValue64");
    if (s) memcpy(&g_hrg.wait64, &s, sizeof(s));
    s = dlsym(st->cu.dl_handle, "cuStreamWriteValue64_v2");
    if (!s) s = dlsym(st->cu.dl_handle, "cuStreamWriteValue64");
    if (s) memcpy(&g_hrg.write64, &s, sizeof(s));
    if (!g_hrg.wait64 || !g_hrg.write64 || !g_osg.cuMemHostRegister || !g_osg.cuMemHostUnregister ||
        !g_osg.cuMemHostGetDevicePointer || !g_osg.cuMemHostAlloc || !g_osg.cuMemFreeHost)
        g_hrg.env_bytes = 0;
}

/* Chunk bytes of an S-byte message: S / 8 rounded up to 64 KiB, clamped to [64 KiB, 1 MiB]. */
static size_t rt_hr_chunk(size_t bytes) {
    size_t c = ((bytes / 8u) + RT_HR_MIN_CHUNK - 1u) & ~(size_t)(RT_HR_MIN_CHUNK - 1u);
    if (c < RT_HR_MIN_CHUNK) c = RT_HR_MIN_CHUNK;
    if (c > RT_HR_MAX_CHUNK) c = RT_HR_MAX_CHUNK;
    return c;
}

/* Counter q of rank r (0 up, 1 red, 2 dn, 3 go_up, 4 go_dn). */
static size_t rt_hr_ctr_off(int r, int q) { return (size_t)r * 64u + (size_t)q * 8u; }
static volatile uint64_t *rt_hr_ctr(RtHrChan *c, int r, int q) { return (volatile uint64_t *)(c->map + rt_hr_ctr_off(r, q)); }
static size_t rt_hr_slot_off(const RtHrChan *c, int r, uint64_t j) {
    (void)c;
    return RT_HR_CTL + ((size_t)r * RT_HR_DEPTH + (size_t)j) * RT_HR_MAX_CHUNK;
}
static size_t rt_hr_out_off(const RtHrChan *c, uint64_t j) {
    return RT_HR_CTL + ((size_t)c->W * RT_HR_DEPTH + (size_t)j) * RT_HR_MAX_CHUNK;
}

/* True iff an eager all-reduce of these agreed parameters takes the host-reduced path on this group. */
static bool rt_hr_eligible(RtState *st, const RtDistGroup *pg, const RtSlot *in, const RtSlot *out, int red_op) {
    rt_hr_resolve(st);
    if (g_hrg.env_bytes == 0 || !pg->is_nccl || pg->world_size < 2 || pg->world_size > 8 || red_op != 0) return false;
    if (in->dtype != DT_BF16 && in->dtype != DT_F32) return false;
    if (!in->is_cuda || !out->is_cuda || in->nbytes < g_hrg.env_bytes || (in->nbytes & 15u) != 0) return false;
    const RtHrChan *c = &g_hr[pg->pg_id];
    return !(c->state == RT_HR_FAILED && c->gen == g_dist_close_gen[pg->pg_id]);
}

/* Releases a channel's mapping, registration, stream and events (its streams are idle). */
static void rt_hr_free(RtState *st, RtHrChan *c) {
    bool cuda_ok = st->cu.loaded && !st->poisoned;
    if (cuda_ok && c->dn) (void)st->cu.cuStreamSynchronize(c->dn);
    if (c->reg) (void)g_osg.cuMemHostUnregister(c->map);
    if (c->map) munmap(c->map, c->bytes);
    if (c->linked) shm_unlink(c->shm_name);
    if (cuda_ok && c->ev_in) (void)st->cu.cuEventDestroy_v2(c->ev_in);
    if (cuda_ok && c->ev_out) (void)st->cu.cuEventDestroy_v2(c->ev_out);
    if (cuda_ok && c->dn) (void)st->cu.cuStreamDestroy_v2(c->dn);
    if (cuda_ok && c->scratch) (void)st->cu.cuMemFree_v2(c->scratch);
    if (c->stage) (void)g_osg.cuMemFreeHost(c->stage);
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

/* Binds [p, p + len) to NUMA node `node` (before first touch) and the calling thread to that node's CPUs, so this rank's
 * slot pages sit next to its GPU's PCIe root and the reduction reads them locally. Best effort: failures change only
 * placement. */
static void rt_hr_numa_place(void *p, size_t len, int node) {
    if (node < 0) return;
    unsigned long mask = 1ul << node;
    (void)syscall(SYS_mbind, p, len, 2 /* MPOL_BIND */, &mask, (unsigned long)(sizeof(mask) * 8), 0u);
    char path[96], buf[512] = {0};
    snprintf(path, sizeof(path), "/sys/devices/system/node/node%d/cpulist", node);
    FILE *f = fopen(path, "r");
    if (!f) return;
    size_t n = fread(buf, 1, sizeof(buf) - 1, f);
    fclose(f);
    buf[n] = 0;
    cpu_set_t set;
    CPU_ZERO(&set);
    for (char *q = buf; *q;) {
        char *end = NULL;
        long a = strtol(q, &end, 10), b = a;
        if (end == q) break;
        if (*end == '-') b = strtol(end + 1, &end, 10);
        for (long c = a; c <= b && c < CPU_SETSIZE; ++c) CPU_SET((int)c, &set);
        q = *end == ',' ? end + 1 : end;
        if (*q == '\n') break;
    }
    if (CPU_COUNT(&set) > 0) (void)sched_setaffinity(0, sizeof(set), &set);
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
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "host-reduce channel setup all-gather failed");
        return false;
    }
    return rt_nccl_wait(st, pg, "host-reduce channel setup", errcode, errbuf, errsz);
}

/* True iff every gathered record of `phase` reports ok. */
static bool rt_hr_all_ok(const RtHrChan *c, int W, uint32_t phase) {
    const RtHrRec *all = (const RtHrRec *)((const uint8_t *)c->stage + RT_HR_REC * (size_t)(W + 1));
    for (int j = 0; j < W; ++j)
        if (all[j].magic != RT_HR_MAGIC || all[j].rank != j || all[j].phase != phase || !all[j].ok) return false;
    return true;
}

static void rt_hr_pool_start(void); /* below */

/* Collective channel setup (first eligible collective, after the agreed schedule exchange). Returns false only when
 * an exchange failed (the communicator is aborted); a local failure marks the channel FAILED on every rank. */
static bool rt_hr_setup(RtState *st, RtDistGroup *pg, RtHrChan *c, char *errcode, char *errbuf, size_t errsz) {
    if (c->map || c->state != RT_HR_NONE) rt_hr_free(c->st ? c->st : st, c);
    c->st = st;
    c->W = pg->world_size;
    c->rank = pg->rank;
    c->gen = g_dist_close_gen[pg->pg_id];
    c->state = RT_HR_FAILED;
    c->bytes = RT_HR_CTL + ((size_t)c->W + 1u) * RT_HR_DEPTH * RT_HR_MAX_CHUNK;
    size_t W = (size_t)c->W;
    bool ok = st->cu.cuMemAlloc_v2(&c->scratch, RT_HR_REC * (W + 1)) == CUDA_SUCCESS &&
              g_osg.cuMemHostAlloc(&c->stage, 2u * RT_HR_REC * (W + 1), 0u) == CUDA_SUCCESS;
    if (!ok) {
        /* Without the exchange buffers this rank cannot join: abort like a failed exchange (peers time out loudly). */
        rt_nccl_abort_comm(pg);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "host-reduce channel setup buffers");
        rt_hr_free(st, c);
        c->state = RT_HR_FAILED;
        return false;
    }
    RtHrRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.magic = RT_HR_MAGIC;
    rec.rank = pg->rank;
    rec.phase = 1;
    if (pg->rank == 0) {
        static uint32_t ctr;
        snprintf(c->shm_name, sizeof(c->shm_name), "/alien-hr-%d-%d-%" PRIu64 "-%u", (int)getpid(), pg->pg_id, c->gen, ++ctr);
        int fd = shm_open(c->shm_name, O_RDWR | O_CREAT | O_EXCL, 0600);
        if (fd >= 0) {
            c->linked = true;
            if (ftruncate(fd, (off_t)c->bytes) == 0) {
                void *m = mmap(NULL, c->bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                if (m != MAP_FAILED) c->map = (uint8_t *)m;
            }
            close(fd);
        }
        rec.ok = c->map != NULL;
        snprintf(rec.shm_name, sizeof(rec.shm_name), "%s", c->shm_name);
    } else {
        rec.ok = 1;
    }
    if (!rt_hr_allgather(st, pg, c, &rec, errcode, errbuf, errsz)) return false;
    const RtHrRec *all = (const RtHrRec *)((const uint8_t *)c->stage + RT_HR_REC * (W + 1));
    bool ok1 = rt_hr_all_ok(c, c->W, 1);
    if (ok1 && pg->rank != 0) {
        char name[64];
        snprintf(name, sizeof(name), "%s", all[0].shm_name);
        int fd = shm_open(name, O_RDWR, 0600);
        if (fd >= 0) {
            struct stat sb;
            if (fstat(fd, &sb) == 0 && (size_t)sb.st_size == c->bytes) {
                void *m = mmap(NULL, c->bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                if (m != MAP_FAILED) c->map = (uint8_t *)m;
            }
            close(fd);
        }
    }
    /* First touch: every rank faults in its own input slots (and rank 0 the control page and outputs) before any
     * rank pins the segment, so the pages land near the rank that writes them. */
    if (ok1 && c->map) {
        rt_hr_numa_place(c->map + rt_hr_slot_off(c, c->rank, 0), (size_t)RT_HR_DEPTH * RT_HR_MAX_CHUNK, rt_hr_numa_node(st));
        memset(c->map + rt_hr_slot_off(c, c->rank, 0), 0, (size_t)RT_HR_DEPTH * RT_HR_MAX_CHUNK);
        if (pg->rank == 0) {
            memset(c->map, 0, RT_HR_CTL);
            memset(c->map + rt_hr_out_off(c, 0), 0, (size_t)RT_HR_DEPTH * RT_HR_MAX_CHUNK);
        }
    }
    rec.phase = 2;
    rec.ok = ok1 && c->map != NULL;
    if (!rt_hr_allgather(st, pg, c, &rec, errcode, errbuf, errsz)) return false;
    bool ok2 = rt_hr_all_ok(c, c->W, 2);
    bool lok = ok2 && g_osg.cuMemHostRegister(c->map, c->bytes, 0x1u | 0x2u) == CUDA_SUCCESS;
    c->reg = lok;
    lok = lok && g_osg.cuMemHostGetDevicePointer(&c->dev, c->map, 0) == CUDA_SUCCESS &&
          st->cu.cuStreamCreate(&c->dn, 0x1u /* NON_BLOCKING */) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_in, 0x2u /* DISABLE_TIMING */) == CUDA_SUCCESS &&
          st->cu.cuEventCreate(&c->ev_out, 0x2u) == CUDA_SUCCESS;
    rec.phase = 3;
    rec.ok = lok;
    if (!rt_hr_allgather(st, pg, c, &rec, errcode, errbuf, errsz)) return false;
    if (c->linked) {
        shm_unlink(c->shm_name);
        c->linked = false;
    }
    if (!rt_hr_all_ok(c, c->W, 3)) {
        uint64_t gen = c->gen;
        rt_hr_free(st, c);
        c->state = RT_HR_FAILED;
        c->gen = gen;
        c->st = st;
        return true;
    }
    c->gseq = 0;
    for (unsigned j = 0; j < RT_HR_DEPTH; ++j) c->slot_last[j] = c->pend_prev[j] = UINT64_MAX;
    c->state = RT_HR_READY;
    rt_hr_pool_start(); /* after rt_hr_numa_place: the helpers inherit the GPU-local CPU mask */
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

/* Sums elements [e0, e1) of the W slots of chunk slot j into the shared output chunk, in rank order in f32. */
static void rt_hr_reduce(RtHrChan *c, uint64_t j, bool bf16, size_t e0, size_t e1) {
    enum { BLK = 2048 };
    float acc[BLK];
    for (size_t b = e0; b < e1; b += BLK) {
        size_t n = e1 - b < BLK ? e1 - b : BLK;
        for (size_t i = 0; i < n; ++i) acc[i] = 0.0f;
        for (int q = 0; q < c->W; ++q) {
            const uint8_t *src = c->map + rt_hr_slot_off(c, q, j);
            if (bf16) {
                const uint16_t *x = (const uint16_t *)src + b;
                for (size_t i = 0; i < n; ++i) acc[i] += rt_hr_bf2f(x[i]);
            } else {
                const float *x = (const float *)src + b;
                for (size_t i = 0; i < n; ++i) acc[i] += x[i];
            }
        }
        uint8_t *dst = c->map + rt_hr_out_off(c, j);
        if (bf16) {
            uint16_t *y = (uint16_t *)dst + b;
            for (size_t i = 0; i < n; ++i) y[i] = rt_hr_f2bf(acc[i]);
        } else {
            memcpy((float *)dst + b, acc, n * sizeof(float));
        }
    }
}

/* Reduction helpers: ALIEN_ML_DIST_HOSTRED_THREADS (default 3) threads per daemon share each chunk shard with the RPC
 * thread (one slot pair holds W x 1 MiB, so one core alone cannot keep up with the copy engines). Started at channel
 * setup after its NUMA placement, so they inherit the GPU-local CPU mask; they spin only while a collective runs
 * (`active`) and sleep on a condition variable otherwise. */
#define RT_HR_MAX_THREADS 15
static struct {
    bool started;
    int n;
    pthread_t tid[RT_HR_MAX_THREADS];
    pthread_mutex_t mu;
    pthread_cond_t cv;
    atomic_int active;
    atomic_uint_fast64_t gen;
    atomic_int done;
    RtHrChan *c;
    uint64_t j;
    bool bf16;
    size_t e0, e1;
} g_hrp = { .mu = PTHREAD_MUTEX_INITIALIZER, .cv = PTHREAD_COND_INITIALIZER };

/* Part p of the current job's [e0, e1) split into n + 1 parts on 64-element boundaries. */
static void rt_hr_part(int p, size_t *a, size_t *b) {
    size_t total = g_hrp.e1 - g_hrp.e0, parts = (size_t)g_hrp.n + 1u;
    size_t lo = total * (size_t)p / parts, hi = total * (size_t)(p + 1) / parts;
    lo = p == 0 ? 0 : (lo + 63u) & ~(size_t)63u;
    hi = (size_t)p + 1u == parts ? total : (hi + 63u) & ~(size_t)63u;
    if (lo > total) lo = total;
    if (hi > total) hi = total;
    *a = g_hrp.e0 + lo;
    *b = g_hrp.e0 + (hi > lo ? hi : lo);
}

/* Helper thread body: one part per job generation. */
static void *rt_hr_worker(void *arg) {
    int me = (int)(intptr_t)arg;
    uint_fast64_t seen = 0;
    for (;;) {
        uint_fast64_t g = atomic_load_explicit(&g_hrp.gen, memory_order_acquire);
        if (g == seen) {
            if (!atomic_load_explicit(&g_hrp.active, memory_order_acquire)) {
                pthread_mutex_lock(&g_hrp.mu);
                while (!atomic_load(&g_hrp.active) && atomic_load(&g_hrp.gen) == seen) pthread_cond_wait(&g_hrp.cv, &g_hrp.mu);
                pthread_mutex_unlock(&g_hrp.mu);
            } else {
                __builtin_ia32_pause();
            }
            continue;
        }
        seen = g;
        size_t a, b;
        rt_hr_part(me + 1, &a, &b);
        if (b > a) rt_hr_reduce(g_hrp.c, g_hrp.j, g_hrp.bf16, a, b);
        atomic_fetch_add_explicit(&g_hrp.done, 1, memory_order_release);
    }
    return NULL;
}

/* Starts the helpers once (best effort: fewer threads only cost speed). */
static void rt_hr_pool_start(void) {
    if (g_hrp.started) return;
    g_hrp.started = true;
    const char *v = getenv("ALIEN_ML_DIST_HOSTRED_THREADS");
    int want = v && *v ? atoi(v) : 3;
    if (want < 0) want = 0;
    if (want > RT_HR_MAX_THREADS) want = RT_HR_MAX_THREADS;
    for (int i = 0; i < want; ++i) {
        if (pthread_create(&g_hrp.tid[i], NULL, rt_hr_worker, (void *)(intptr_t)i) != 0) break;
        pthread_detach(g_hrp.tid[i]);
        g_hrp.n = i + 1;
    }
}

/* Marks a collective running (helpers spin) or idle (they sleep). */
static void rt_hr_pool_active(int on) {
    pthread_mutex_lock(&g_hrp.mu);
    atomic_store(&g_hrp.active, on);
    pthread_cond_broadcast(&g_hrp.cv);
    pthread_mutex_unlock(&g_hrp.mu);
}

/* rt_hr_reduce over [e0, e1) shared with the helpers (the caller takes part 0, then waits for the others). */
static void rt_hr_par_reduce(RtHrChan *c, uint64_t j, bool bf16, size_t e0, size_t e1) {
    if (g_hrp.n == 0 || e1 - e0 < 4096u) {
        rt_hr_reduce(c, j, bf16, e0, e1);
        return;
    }
    g_hrp.c = c;
    g_hrp.j = j;
    g_hrp.bf16 = bf16;
    g_hrp.e0 = e0;
    g_hrp.e1 = e1;
    atomic_store_explicit(&g_hrp.done, 0, memory_order_relaxed);
    atomic_fetch_add_explicit(&g_hrp.gen, 1, memory_order_release);
    size_t a, b;
    rt_hr_part(0, &a, &b);
    if (b > a) rt_hr_reduce(c, j, bf16, a, b);
    while (atomic_load_explicit(&g_hrp.done, memory_order_acquire) < g_hrp.n) __builtin_ia32_pause();
}

/* Spins until counter q of every rank is >= v (acquire), bounded by deadline_ns. */
static bool rt_hr_wait_all(RtHrChan *c, int q, uint64_t v, uint64_t deadline_ns) {
    for (int r = 0; r < c->W; ++r) {
        unsigned spin = 0;
        while (__atomic_load_n(rt_hr_ctr(c, r, q), __ATOMIC_ACQUIRE) < v) {
            if ((++spin & 1023u) == 0) {
                if ((uint64_t)rt_fx_now_ns() > deadline_ns) return false;
                if ((spin & 0xfffffu) == 0) sched_yield();
            }
            __builtin_ia32_pause();
        }
    }
    return true;
}

/* Publishes this rank's counter q = v (release). */
static void rt_hr_set(RtHrChan *c, int q, uint64_t v) {
    __atomic_store_n(rt_hr_ctr(c, c->rank, q), v, __ATOMIC_RELEASE);
}

/* Enqueues both streams' chunk operations of one collective. */
static bool rt_hr_enqueue(RtState *st, RtHrChan *c, CUdeviceptr src, CUdeviceptr dst, size_t bytes, size_t chunk,
                          uint64_t g0, uint64_t n) {
    CudaApi *cu = &st->cu;
    CUstream up = cu->stream, dn = c->dn;
    if (cu->cuEventRecord(c->ev_in, up) != CUDA_SUCCESS || cu->cuStreamWaitEvent(dn, c->ev_in, 0) != CUDA_SUCCESS)
        return false;
    for (uint64_t k = 0; k < n; ++k) {
        uint64_t g = g0 + k, j = g % RT_HR_DEPTH;
        size_t off = (size_t)k * chunk, len = bytes - off < chunk ? bytes - off : chunk;
        if (g_hrg.wait64(up, c->dev + rt_hr_ctr_off(c->rank, 3), g + 1, 0x0u /* GEQ */) != CUDA_SUCCESS ||
            cu->cuMemcpyDtoHAsync_v2(c->map + rt_hr_slot_off(c, c->rank, j), src + off, len, up) != CUDA_SUCCESS ||
            g_hrg.write64(up, c->dev + rt_hr_ctr_off(c->rank, 0), g + 1, 0x0u) != CUDA_SUCCESS ||
            g_hrg.wait64(dn, c->dev + rt_hr_ctr_off(c->rank, 4), g + 1, 0x0u) != CUDA_SUCCESS ||
            cu->cuMemcpyHtoDAsync_v2(dst + off, c->map + rt_hr_out_off(c, j), len, dn) != CUDA_SUCCESS ||
            g_hrg.write64(dn, c->dev + rt_hr_ctr_off(c->rank, 2), g + 1, 0x0u) != CUDA_SUCCESS)
            return false;
    }
    return cu->cuEventRecord(c->ev_out, dn) == CUDA_SUCCESS && cu->cuStreamWaitEvent(up, c->ev_out, 0) == CUDA_SUCCESS;
}

/* Lets go_up of chunk g (slot j) pass once the slot's previous user was reduced by every rank. */
static bool rt_hr_issue_up(RtHrChan *c, uint64_t g, uint64_t j, uint64_t deadline_ns) {
    uint64_t prev = c->slot_last[j];
    if (prev != UINT64_MAX && !rt_hr_wait_all(c, 1, prev + 1, deadline_ns)) return false;
    c->pend_prev[j] = prev;
    c->slot_last[j] = g;
    rt_hr_set(c, 3, g + 1);
    return true;
}

/* The CPU side of one collective (see the file comment): chunks g0 .. g0 + n - 1 in slots (jbase + k) % DEPTH. */
static bool rt_hr_cpu(RtHrChan *c, bool bf16, size_t esz, size_t bytes, size_t chunk, uint64_t g0, uint64_t n,
                      uint64_t jbase, uint64_t deadline_ns) {
    for (uint64_t k = 0; k < n && k < RT_HR_DEPTH; ++k)
        if (!rt_hr_issue_up(c, g0 + k, (jbase + k) % RT_HR_DEPTH, deadline_ns)) return false;
    for (uint64_t k = 0; k < n; ++k) {
        uint64_t g = g0 + k, j = (jbase + k) % RT_HR_DEPTH, prev = c->pend_prev[j];
        size_t off = (size_t)k * chunk, len = bytes - off < chunk ? bytes - off : chunk, units = len / 16u;
        if (!rt_hr_wait_all(c, 0, g + 1, deadline_ns)) return false;
        if (prev != UINT64_MAX && !rt_hr_wait_all(c, 2, prev + 1, deadline_ns)) return false; /* output chunk free */
        size_t u0 = units * (size_t)c->rank / (size_t)c->W, u1 = units * (size_t)(c->rank + 1) / (size_t)c->W;
        rt_hr_par_reduce(c, j, bf16, u0 * 16u / esz, u1 * 16u / esz);
        rt_hr_set(c, 1, g + 1);
        if (!rt_hr_wait_all(c, 1, g + 1, deadline_ns)) return false;
        rt_hr_set(c, 4, g + 1);
        if (k + RT_HR_DEPTH < n && !rt_hr_issue_up(c, g + RT_HR_DEPTH, j, deadline_ns)) return false;
    }
    return true;
}

/* Host-reduced eager all-reduce: 0 = not taken (caller runs NCCL), 1 = done, -1 = failed (errcode set). Runs the
 * schedule exchange itself (op RT_HR_OP) when eligible. */
static int rt_hr_allreduce(RtState *st, RtDistGroup *pg, DistPreflight *npf, RtSlot *in, RtSlot *out, int red_op,
                           char *errcode, char *errbuf, size_t errsz) {
    if (!rt_hr_eligible(st, pg, in, out, red_op)) return 0;
    npf->op_code = RT_HR_OP;
    if (!dist_nccl_preflight(st, pg, npf, true, NULL, errcode, errbuf, errsz)) return -1;
    RtHrChan *c = &g_hr[pg->pg_id];
    if (c->state != RT_HR_READY || c->gen != g_dist_close_gen[pg->pg_id]) {
        if (!rt_hr_setup(st, pg, c, errcode, errbuf, errsz)) return -1;
        if (c->state != RT_HR_READY) {
            g_hrg.n_fallbacks++;
            npf->op_code = 1;
            return 0; /* every rank agreed the channel failed: NCCL (its own exchange already ran; op 1 runs next) */
        }
    }
    size_t bytes = in->nbytes, chunk = rt_hr_chunk(bytes), esz = in->dtype == DT_BF16 ? 2u : 4u;
    uint64_t n = (bytes + chunk - 1u) / chunk, g0 = c->gseq;
    uint64_t tmo = pg->timeout_ms > 0 ? (uint64_t)pg->timeout_ms : 60000u;
    uint64_t deadline = (uint64_t)rt_fx_now_ns() + tmo * 1000000ull;
    if (!rt_hr_enqueue(st, c, in->dev_ptr, out->dev_ptr, bytes, chunk, g0, n)) {
        /* Peers wait for this rank's uploads: release them by failing the group. */
        rt_hr_set(c, 3, UINT64_MAX / 2);
        rt_hr_set(c, 4, UINT64_MAX / 2);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "host-reduce all-reduce enqueue failed");
        return -1;
    }
    rt_hr_pool_active(1);
    bool cpu_ok = rt_hr_cpu(c, in->dtype == DT_BF16, esz, bytes, chunk, g0, n, g0, deadline);
    rt_hr_pool_active(0);
    if (!cpu_ok) {
        rt_hr_set(c, 3, UINT64_MAX / 2); /* drain this rank's streams */
        rt_hr_set(c, 4, UINT64_MAX / 2);
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_TIMEOUT");
        snprintf(errbuf, errsz, "host-reduce all-reduce: a peer did not progress within %" PRIu64 " ms", tmo);
        return -1;
    }
    c->gseq = g0 + n;
    g_hrg.n_colls++;
    g_hrg.n_bytes += bytes;
    g_hrg.n_chunks += n;
    return 1;
}

#endif /* ALIEN_ML_RT_DIST_HOSTRED_H */
