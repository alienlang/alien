#ifndef ALIEN_ML_RT_BULK_IO_H
#define ALIEN_ML_RT_BULK_IO_H

/* The V1 control line commits a frame in the SHM request tail or the session's sealed bulk arena.
 * Legacy one-shot blob verbs remain available. All lanes are SPSC: serialize payload publication,
 * the RPC and response consumption. Snapshot descriptors before interpreting any shared bytes.
 *
 * ML B1 wire format (little endian): u32 magic "MLB1", u32 count, then count 32-byte descriptors
 * (u32 dtype, u32 reserved=0, u64 numel, u32 byte_offset, u32 byte_len, u64 handle). Payloads are
 * in descriptor order, aligned to 8 bytes, with no trailing bytes. Handle is zero on new upload,
 * the destination on upload-into and the source on download. All alignment gaps on download are zero.
 *
 * CR6 fast lanes: a frame of at most RT_BULK_TEXT_MAX bytes may ride inside the request line as
 * septets (every 7 frame bytes become 8 bytes 0x80 | 7 bits, least significant first), so tiny
 * batches need no file I/O at all. Over the SHM ring a small download returns the frame itself
 * ("OK <id> " frame "."). A large arena upload may be staged: "<size> <ticket> <upto>" with
 * upto < size enqueues the DMA for frame bytes the client has already written and returns at
 * once, so the client's next pwrite overlaps the copy engine; the call reaching upto == size
 * joins and returns the handles. Any other bulk request first joins and abandons a staged one.
 *
 * Device uploads of at most RT_BULK_INLINE bytes are copied out of the shared lane (into a kernel
 * parameter block or a private pinned slot) and return once enqueued on the session's current
 * stream, exactly like a kernel launch: later work on that stream (and on the legacy stream, which
 * the blocking default stream synchronizes with) observes them, and a device fault poisons the
 * session at its next join. Once the client has created its own streams they join before replying,
 * as do all larger copies.
 *
 * CR7/CR8 arena & async overlap lanes: every DOWNLOAD_MULTI_ARENA first stamps a fresh nonzero
 * sequence number into the 8 bytes before the frame (u64 LE at arena offset 0) and only then writes
 * the frame, so a client that keeps the arena mapped across calls can tell whether a view still
 * belongs to the newest download. Both upload and download arenas are registered with the driver on
 * demand so DMA runs at the pinned rate with no staging copy; when registration is unavailable (or
 * ALIEN_ML_BULK_PIN_ARENA=0), large uploads and downloads (>= RT_BULK_PIPE_MIN payload bytes) use
 * two 512 KiB pinned staging pieces instead of a synchronous pageable copy per tensor
 * (ALIEN_ML_BULK_PIN_ARENA=pageable keeps that pageable copy, for benchmarks and tests only).
 *
 * CR8 UlBuf & pipeline overlap: UPLOAD_MULTI_RESERVE ulbuf creates an independent sealed memfd per
 * UlBuf (committed via trailing @<id>, with a bounded LRU of CUDA-pinned registrations) so multiple
 * live UlBufs never alias each other or the legacy upload arena. UPLOAD_MULTI_INTO_ARENA_OVERLAP
 * runs on h2d_stream (fencing against st->cu.stream / d2h_stream whenever a target slot is still
 * active in-flight, and overlapping freely on idle double-buffered slots). DOWNLOAD_MULTI_ARENA_ASYNC
 * runs on d2h_stream with a monotonic wait token and orders st->cu.stream behind d2h_done_ev so
 * later mutations never tear an in-flight download; DOWNLOAD_MULTI_ARENA_WAIT joins and validates.
 *
 * CR9 fused lanes: UL_RUN_DL (see rt_bulk_run_ul_dl below) chains a UlBuf in-place upload, a PLAN_RUN ASYNC
 * replay and the download of every plan output into the download arena in one request: sync joins once,
 * pipe overlaps H2D(i) and compute(i) with D2H(i - 1) and answers while step i still runs.
 */
#define RT_BULK_INPUT "bulk-in.bin"
#define RT_BULK_OUTPUT "bulk-out.bin"
#define RT_BULK_ARENA_IN "bulk-arena-in.bin"
#define RT_BULK_ARENA_OUT "bulk-arena-out.bin"
#define RT_BULK_INLINE (256u * 1024u)
#define RT_BULK_TICKET 8u
#define RT_BULK_MAGIC UINT32_C(0x31424c4d)
#define RT_BULK_COUNT 256u
#define RT_BULK_DESC 32u
#define RT_BULK_CAP (64u * 1024u * 1024u)
#define RT_PIN_MIN (64u * 1024u)
#define RT_PIN_PORTABLE 1u /* CU_MEMHOSTALLOC_PORTABLE */
#define RT_BULK_TEXT_MAX (64u * 1024u)   /* largest frame accepted inline as septets */
#define RT_BULK_DL_INLINE (32u * 1024u)  /* largest frame returned inline on the SHM ring */
#define RT_BULK_SCATTER_CHUNK 8192u      /* bytes per scatter CTA, so large tensors spread out */
#define RT_BULK_SCATTER_THREADS 256u
#define RT_BULK_BATCH_MAX 4u             /* above this many small tensors, one scatter launch wins */
#define RT_BULK_PIPE_MIN (256u * 1024u)  /* staged downloads into an unregistered arena start here */
#define RT_BULK_PIPE_CHUNK (512u * 1024u) /* per staging piece (two in flight): best of 64 KiB..2 MiB on A100 */

/* CUDA's optional cuMemcpyBatchAsync_v2 ABI, kept local to avoid an SDK dependency. */
typedef struct {
    int order;
    struct { int type, id; } src, dst;
    unsigned int flags;
} RtBulkCopyAttrs;
_Static_assert(sizeof(RtBulkCopyAttrs) == 24, "CUDA batch copy attribute layout");

/* One private pinned slot of the small-upload ring, reused only after its completion event. */
typedef struct {
    uint8_t *host;
    CUdeviceptr dev;
    CUevent ev;
    CUstream stream;
    uint64_t seq;
    bool busy;
} RtBulkSlotBuf;
#define RT_BULK_SLOTS 8u

typedef struct {
    void *ptr;
    size_t cap;
    CUresult (*alloc)(void **, size_t, unsigned int);
    CUresult (*release)(void *);
    CUresult (*copy_batch)(CUdeviceptr *, CUdeviceptr *, size_t *, size_t,
                           RtBulkCopyAttrs *, size_t *, size_t, CUstream);
    CUresult (*reg)(void *, size_t, unsigned int);
    CUresult (*unreg)(void *);
    CUresult (*query)(CUevent);
    CUmodule scatter_mod;
    CUfunction scatter_fn, param_fn;
    CUevent stage_event;
    RtBulkSlotBuf ring[RT_BULK_SLOTS];
    unsigned next_slot;
    uint64_t seq, done_seq; /* records issued; newest record known complete on done_stream */
    CUstream done_stream;
    CUevent pipe_ev[2]; /* completion of the staged upload/download piece in each half */
    int arena_pin;      /* ALIEN_ML_BULK_PIN_ARENA: 0 unread, 1 register, 2 stage, 3 pageable */
    int arena_prealloc; /* ALIEN_ML_BULK_PREALLOC: 0 unread, 1 fallocate 2 MiB THP, 2 off */
    int direct_cg;      /* ALIEN_ML_BULK_DIRECT_CG: 0 unread, 1 direct cg_out_bufs D2H, 2 off */
    bool d2h_pending;   /* an async DOWNLOAD_MULTI_ARENA_ASYNC is in flight on d2h_stream */
    size_t d2h_pending_size;
    uint64_t d2h_pending_token;
    uint64_t d2h_token_seq;
    uint64_t d2h_ready_epoch;
    uint64_t d2h_pending_handles[RT_BULK_COUNT];
    size_t d2h_pending_count;
    bool ring_probed, ring_ok, probed;
} RtBulkStage;

typedef struct {
    uint8_t *base;
    int fd;
    size_t registered;
    size_t prealloc;
    uint64_t last_ticket;
} RtBulkArena;

#define RT_BULK_ULBUF_MAX 32u
#define RT_BULK_ULBUF_PIN_MAX 8u

typedef struct {
    RtBulkArena arena;
    uint64_t id;
    uint64_t lru_tick;
    char name[40];
    bool active;
} RtBulkUlBuf;

/* Keep hot upload pages separate from CPU cache lines invalidated by device writes. */
static RtBulkArena rt_bulk_arena_in = {.fd = -1}, rt_bulk_arena_out = {.fd = -1};
static RtBulkUlBuf rt_bulk_ulbufs[RT_BULK_ULBUF_MAX];
static uint64_t rt_bulk_ulbuf_seq;
static uint64_t rt_bulk_ulbuf_lru;
static uint64_t rt_bulk_ring_ticket;
static uint64_t rt_bulk_dl_seq; /* last download stamp; monotonic for the daemon's lifetime */
#define RT_BULK_HUGE_ALIGN (2u * 1024u * 1024u)
#define RT_BULK_PREALLOC_INIT (16u * 1024u * 1024u)
#define RT_BULK_ARENA_SIZE (RT_BULK_CAP + RT_BULK_HUGE_ALIGN) /* 2 MiB-aligned room for ticket + 64 MiB */
#define RT_BULK_TABLE (8u + RT_BULK_COUNT * RT_BULK_DESC)

/* The RPC daemon serves one RtState on one thread. Never used by the multi-session FFI library. */
static RtBulkStage rt_bulk_stage;

typedef struct {
    RtSlot *slot;
    uint64_t handle;
    int64_t numel;
    size_t off, bytes;
    RtDtype dt;
} RtBulkEntry;

typedef struct {
    RtBulkEntry entries[RT_BULK_COUNT];
    size_t count, size;
} RtBulkBatch;

/* One staged arena upload in flight between RPCs. done is the frame offset through which copies
 * are enqueued; allocated counts the slots this request created, so an abandoned upload unwinds. */
typedef struct {
    RtBulkBatch b;
    uint64_t ticket;
    size_t done, allocated;
    CUstream stream;
    bool active, into, queued, event_recorded;
} RtBulkPending;
static RtBulkPending rt_bulk_pending;

/* Private decode target for septet frames, and the inline download buffer of a CPU daemon. */
_Alignas(64) static uint8_t rt_bulk_text_buf[RT_BULK_TEXT_MAX];

/* A failed join leaves the mapped pages registered until CUDA/process teardown. */
static void rt_bulk_arena_close(RtBulkArena *a, bool drained) {
    if (a->base && (!a->registered || (drained && rt_bulk_stage.unreg(a->base) == CUDA_SUCCESS))) {
        (void)munmap(a->base, RT_BULK_ARENA_SIZE);
    }
    if (a->fd >= 0) close(a->fd);
    *a = (RtBulkArena){.fd = -1};
}

/* Drain an in-flight async D2H on d2h_stream before reusing the output arena or freeing slots. */
static bool rt_bulk_d2h_drain(RtState *st) {
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->d2h_pending) return !st->poisoned;
    p->d2h_pending = false;
    p->d2h_pending_count = 0;
    if (!st->is_cuda || st->poisoned) return !st->poisoned;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    if (ss && ss->d2h_done_ev) {
        if (st->cu.cuEventSynchronize(ss->d2h_done_ev) != CUDA_SUCCESS) {
            st->poisoned = true;
            return false;
        }
        st->cuda_syncs++;
        if (!st->has_user_streams && p->d2h_ready_epoch > st->comp_completed_epoch)
            st->comp_completed_epoch = p->d2h_ready_epoch;
        return true;
    }
    return rt_streams_sync_copy(st);
}

static void rt_bulk_pipe_cleanup(RtState *st, bool drained); /* CR9-W3 fused pipeline, below */

/* Release after draining the active stream and while the CUDA driver/context are still live. */
static void rt_bulk_cleanup(RtState *st) {
    if (st->is_inproc) return;
    /* On a terminal sync fault, leave the pin for CUDA/process teardown rather than
     * release storage that the driver may still reference. No session can reuse it. */
    RtBulkStage *p = &rt_bulk_stage;
    bool can_cu = !st->is_cuda || (st->cu.loaded && !st->poisoned &&
                                   !st->cu.is_capturing && !st->cu.capture_stuck);
    bool drained = can_cu && rt_bulk_d2h_drain(st);
    if (drained && st->is_cuda) drained = rt_streams_sync_copy(st);
    if (drained && st->is_cuda) drained = rt_cuda_sync(st) == CUDA_SUCCESS;
    /* Ring copies may sit on a stream other than the current one: join each slot's own event. */
    for (unsigned i = 0; drained && i < RT_BULK_SLOTS; ++i) {
        RtBulkSlotBuf *r = &p->ring[i];
        drained = !r->busy || st->cu.cuEventSynchronize(r->ev) == CUDA_SUCCESS;
    }
    /* Without a recorded event the copies sit on the current stream, which the sync above joined. */
    if (drained && st->is_cuda && rt_bulk_pending.active && rt_bulk_pending.queued && rt_bulk_pending.event_recorded)
        drained = st->cu.cuEventSynchronize(p->stage_event) == CUDA_SUCCESS;
    /* Staged slots belong to the session's slot table, which teardown releases separately. */
    memset(&rt_bulk_pending, 0, sizeof(rt_bulk_pending));
    if (drained) {
        if (p->ptr) (void)p->release(p->ptr);
        for (unsigned i = 0; i < RT_BULK_SLOTS; ++i) {
            RtBulkSlotBuf *r = &p->ring[i];
            if (r->host) (void)p->release(r->host);
            if (r->dev) (void)st->cu.cuMemFree_v2(r->dev);
            if (r->ev) (void)st->cu.cuEventDestroy_v2(r->ev);
        }
        if (p->scatter_mod) (void)st->cu.cuModuleUnload(p->scatter_mod);
        if (p->stage_event) (void)st->cu.cuEventDestroy_v2(p->stage_event);
        for (unsigned i = 0; i < 2u; ++i)
            if (p->pipe_ev[i]) (void)st->cu.cuEventDestroy_v2(p->pipe_ev[i]);
    }
    rt_bulk_pipe_cleanup(st, drained);
    rt_bulk_arena_close(&rt_bulk_arena_in, drained);
    rt_bulk_arena_close(&rt_bulk_arena_out, drained);
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
        RtBulkUlBuf *u = &rt_bulk_ulbufs[i];
        if (!u->active) continue;
        rt_bulk_arena_close(&u->arena, drained);
        if (st->dir_fd >= 0 && u->name[0]) (void)unlinkat(st->dir_fd, u->name, 0);
        memset(u, 0, sizeof(*u));
        u->arena.fd = -1;
    }
    rt_bulk_ulbuf_seq = 0;
    rt_bulk_ulbuf_lru = 0;
    rt_bulk_ring_ticket = 0;
    *p = (RtBulkStage){0};
    if (st->dir_fd >= 0) {
        (void)unlinkat(st->dir_fd, RT_BULK_INPUT, 0);
        (void)unlinkat(st->dir_fd, RT_BULK_OUTPUT, 0);
        (void)unlinkat(st->dir_fd, RT_BULK_ARENA_IN, 0);
        (void)unlinkat(st->dir_fd, RT_BULK_ARENA_OUT, 0);
    }
}

/* Discover optional Driver entry points once; the runtime has no SDK dependency. */
static void rt_bulk_cuda_probe(RtState *st) {
    RtBulkStage *p = &rt_bulk_stage;
    if (p->probed) return;
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostAlloc", &p->alloc);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &p->release);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemcpyBatchAsync_v2", &p->copy_batch);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostRegister_v2", &p->reg);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemHostUnregister", &p->unreg);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuEventQuery", &p->query);
    p->probed = true;
}

/* Grow private staging only for checked frames (or a checked single-tensor file). */
static uint8_t *rt_bulk_pin(RtState *st, size_t want, bool upload) {
    if (st->is_inproc || st->poisoned || !st->is_cuda || st->cu.is_capturing || want > RT_BULK_CAP ||
        (upload ? !st->cu.cuMemcpyHtoDAsync_v2 : !st->cu.cuMemcpyDtoHAsync_v2)) return NULL;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->alloc || !p->release) return NULL;
    if (want <= p->cap) return p->ptr;
    size_t cap = p->cap ? p->cap : RT_PIN_MIN;
    while (cap < want) cap *= 2;
    /* Only the copy helpers below submit DMA using ptr. All join before returning,
     * including on enqueue errors. A failed join poisons st, preventing growth/reuse. */
    if (p->ptr && p->release(p->ptr) != CUDA_SUCCESS) return NULL;
    p->ptr = NULL;
    p->cap = 0;
    void *next = NULL;
    if (p->alloc(&next, cap, RT_PIN_PORTABLE) != CUDA_SUCCESS || !next) return NULL;
    p->ptr = next;
    p->cap = cap;
    return p->ptr;
}

/* Pre-allocate 2 MiB tmpfs THP hugepages via fallocate BEFORE any 4 KiB fault or pwrite can split
 * them, so cuMemHostRegister pins contiguous 2 MiB DMA segments (PCIe line-rate H2D/D2H). Best-effort:
 * falls back cleanly to standard 4 KiB memfd pages on ENOSYS/EOPNOTSUPP/ENOSPC or CPU-only daemons. */
static void rt_bulk_arena_prealloc(const RtState *st, int fd, size_t *prealloc, size_t want) {
#if defined(__linux__) && defined(SYS_fallocate)
    if (!st->is_cuda || fd < 0 || want <= *prealloc) return;
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->arena_prealloc) {
        const char *e = getenv("ALIEN_ML_BULK_PREALLOC");
        p->arena_prealloc = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (p->arena_prealloc >= 2) return;
    if (want > RT_BULK_ARENA_SIZE) want = RT_BULK_ARENA_SIZE;
    size_t target = (want + RT_BULK_HUGE_ALIGN - 1u) & ~(size_t)(RT_BULK_HUGE_ALIGN - 1u);
    if (target > RT_BULK_ARENA_SIZE) target = RT_BULK_ARENA_SIZE;
    if (target <= *prealloc) return;
    if (syscall(SYS_fallocate, fd, 0, (off_t)*prealloc, (off_t)(target - *prealloc)) == 0) {
        *prealloc = target;
    }
#else
    (void)st;
    (void)fd;
    (void)prealloc;
    (void)want;
#endif
}

#if defined(__linux__) && defined(MFD_ALLOW_SEALING) && defined(F_ADD_SEALS)
/* Best-effort THP hugepage hint for hosts with shmem_enabled=advise. */
static void rt_bulk_arena_advise(const RtState *st, void *base) {
#if defined(MADV_HUGEPAGE)
    if (!st->is_cuda || !base) return;
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->arena_prealloc) {
        const char *e = getenv("ALIEN_ML_BULK_PREALLOC");
        p->arena_prealloc = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (p->arena_prealloc == 1) (void)madvise(base, RT_BULK_ARENA_SIZE, MADV_HUGEPAGE);
#else
    (void)st;
    (void)base;
#endif
}
#endif

/* A sealed memfd acts like tmpfs but cannot be resized through the peer's descriptor. On CUDA
 * daemons, pre-allocate 2 MiB tmpfs THP pages before sealing so DMA runs at PCIe line rate. */
static bool rt_bulk_arena_open(RtState *st, bool upload, size_t hint_cap) {
#if defined(__linux__) && defined(MFD_ALLOW_SEALING) && defined(F_ADD_SEALS)
    RtBulkArena *a = upload ? &rt_bulk_arena_in : &rt_bulk_arena_out;
    const char *name = upload ? RT_BULK_ARENA_IN : RT_BULK_ARENA_OUT;
    if (a->base) {
        if (hint_cap > 0) rt_bulk_arena_prealloc(st, a->fd, &a->prealloc, hint_cap + RT_BULK_TICKET);
        return true;
    }
    int fd = memfd_create("alien-ml-bulk", MFD_CLOEXEC | MFD_ALLOW_SEALING);
    if (fd < 0) return false;
    void *base = MAP_FAILED;
    size_t pre = 0;
    char target[64];
    snprintf(target, sizeof(target), "/proc/%ld/fd/%d", (long)getpid(), fd);
    if (fchmod(fd, 0600) == 0 && ftruncate(fd, RT_BULK_ARENA_SIZE) == 0) {
        size_t init_pre = hint_cap > 0 ? hint_cap + RT_BULK_TICKET : RT_BULK_PREALLOC_INIT;
        rt_bulk_arena_prealloc(st, fd, &pre, init_pre);
        if (fcntl(fd, F_ADD_SEALS, F_SEAL_SHRINK | F_SEAL_GROW | F_SEAL_SEAL) == 0) {
            base = mmap(NULL, RT_BULK_ARENA_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
            if (base != MAP_FAILED) rt_bulk_arena_advise(st, base);
            if (base != MAP_FAILED && symlinkat(target, st->dir_fd, name) == 0) {
                a->fd = fd;
                a->base = base;
                a->prealloc = pre;
                return true;
            }
        }
    }
    if (base != MAP_FAILED) (void)munmap(base, RT_BULK_ARENA_SIZE);
    close(fd);
#else
    (void)st;
    (void)upload;
    (void)hint_cap;
#endif
    return false;
}

/* Reclaim any per-UlBuf memfd whose session symlink was unlinked by rt-ul-buf-free.
 * Skip while capturing a CUDA Graph so a registered arena is never dropped without unpinning. */
static void rt_bulk_ulbuf_reap(RtState *st) {
    if (st->dir_fd < 0 || st->cu.is_capturing) return;
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
        RtBulkUlBuf *u = &rt_bulk_ulbufs[i];
        if (!u->active) continue;
        struct stat sb;
        if (fstatat(st->dir_fd, u->name, &sb, AT_SYMLINK_NOFOLLOW) != 0 && errno == ENOENT) {
            bool drained = true;
            if (u->arena.registered && st->is_cuda && !st->poisoned) {
                drained = rt_streams_sync_copy(st) && rt_cuda_sync(st) == CUDA_SUCCESS;
            }
            rt_bulk_arena_close(&u->arena, drained);
            memset(u, 0, sizeof(*u));
            u->arena.fd = -1;
        }
    }
}

/* Allocate a fresh caller-owned sealed memfd for one UlBuf, completely isolated from other UlBufs. */
static bool rt_bulk_ulbuf_open(RtState *st, uint64_t *out_id, size_t hint_cap) {
#if defined(__linux__) && defined(MFD_ALLOW_SEALING) && defined(F_ADD_SEALS)
    rt_bulk_ulbuf_reap(st);
    RtBulkUlBuf *slot = NULL;
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
        if (!rt_bulk_ulbufs[i].active) {
            slot = &rt_bulk_ulbufs[i];
            break;
        }
    }
    if (!slot) return false;
    int fd = memfd_create("alien-ml-ulbuf", MFD_CLOEXEC | MFD_ALLOW_SEALING);
    if (fd < 0) return false;
    uint64_t uid = ++rt_bulk_ulbuf_seq;
    char name[40];
    snprintf(name, sizeof(name), "bulk-ulbuf-%" PRIu64 ".bin", uid);
    char target[64];
    snprintf(target, sizeof(target), "/proc/%ld/fd/%d", (long)getpid(), fd);
    void *base = MAP_FAILED;
    size_t pre = 0;
    if (fchmod(fd, 0600) == 0 && ftruncate(fd, RT_BULK_ARENA_SIZE) == 0) {
        size_t init_pre = hint_cap > 0 ? hint_cap + RT_BULK_TICKET : RT_BULK_PREALLOC_INIT;
        rt_bulk_arena_prealloc(st, fd, &pre, init_pre);
        if (fcntl(fd, F_ADD_SEALS, F_SEAL_SHRINK | F_SEAL_GROW | F_SEAL_SEAL) == 0) {
            base = mmap(NULL, RT_BULK_ARENA_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
            if (base != MAP_FAILED) rt_bulk_arena_advise(st, base);
            if (base != MAP_FAILED && symlinkat(target, st->dir_fd, name) == 0) {
                memset(slot, 0, sizeof(*slot));
                slot->arena.fd = fd;
                slot->arena.base = base;
                slot->arena.prealloc = pre;
                slot->id = uid;
                slot->lru_tick = ++rt_bulk_ulbuf_lru;
                memcpy(slot->name, name, sizeof(slot->name));
                slot->active = true;
                *out_id = uid;
                return true;
            }
        }
    }
    if (base != MAP_FAILED) (void)munmap(base, RT_BULK_ARENA_SIZE);
    close(fd);
#else
    (void)st;
    (void)out_id;
    (void)hint_cap;
#endif
    return false;
}

/* Look up a live per-UlBuf arena by id and bump its LRU timestamp. */
static RtBulkUlBuf *rt_bulk_ulbuf_find(uint64_t id) {
    if (id == 0) return NULL;
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
        RtBulkUlBuf *u = &rt_bulk_ulbufs[i];
        if (u->active && u->id == id && u->arena.base) {
            u->lru_tick = ++rt_bulk_ulbuf_lru;
            return u;
        }
    }
    return NULL;
}

/* Register an arena with CUDA on demand, enforcing the bounded LRU pin limit across per-UlBuf arenas. */
static bool rt_bulk_arena_pin_one(RtState *st, RtBulkArena *a, size_t want, bool upload, bool is_ulbuf) {
    if (!st->is_cuda || (upload ? !st->cu.cuMemcpyHtoDAsync_v2 : !st->cu.cuMemcpyDtoHAsync_v2)) return false;
    want += RT_BULK_TICKET;
    if (want <= a->registered) return true;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->arena_pin) {
        const char *e = getenv("ALIEN_ML_BULK_PIN_ARENA");
        p->arena_pin = !e ? 1 : strcmp(e, "0") == 0 ? 2 : strcmp(e, "pageable") == 0 ? 3 : 1;
    }
    if (p->arena_pin >= 2) return false;
    if (!p->reg || !p->unreg) return false;
    if (is_ulbuf && !a->registered) {
        unsigned pinned_n = 0;
        RtBulkUlBuf *victim = NULL;
        for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
            RtBulkUlBuf *u = &rt_bulk_ulbufs[i];
            if (!u->active || !u->arena.registered || &u->arena == a) continue;
            pinned_n++;
            if (!victim || u->lru_tick < victim->lru_tick) victim = u;
        }
        if (pinned_n >= RT_BULK_ULBUF_PIN_MAX && victim) {
            if (!rt_streams_sync_copy(st) || rt_cuda_sync(st) != CUDA_SUCCESS) return false;
            if (p->unreg(victim->arena.base) != CUDA_SUCCESS) return false;
            victim->arena.registered = 0;
        }
    }
    size_t cap = 16u * 1024u * 1024u;
    while (cap < want && cap < RT_BULK_CAP) cap *= 2u;
    if (cap < want) cap = RT_BULK_ARENA_SIZE;
    rt_bulk_arena_prealloc(st, a->fd, &a->prealloc, cap);
    if (a->registered && p->unreg(a->base) != CUDA_SUCCESS) return false;
    a->registered = 0;
    if (p->reg(a->base, cap, RT_PIN_PORTABLE) != CUDA_SUCCESS) return false;
    a->registered = cap;
    return true;
}

/* Register only after validating the frame or output handles, once per lane at steady state. */
static bool rt_bulk_arena_pin(RtState *st, size_t want, bool upload) {
    RtBulkArena *a = upload ? &rt_bulk_arena_in : &rt_bulk_arena_out;
    return rt_bulk_arena_pin_one(st, a, want, upload, false);
}

/* Read the second half while the first half is being transferred. Join both before either
 * half is overwritten, including if the second read or enqueue fails. */
static bool rt_bulk_upload_pair(RtState *st, CUdeviceptr dst, size_t size, int fd, uint8_t *buf, bool *cuda_err) {
    const size_t half = RT_IO_CHUNK_BYTES / 2u;
    size_t a = size < half ? size : half;
    size_t b = size - a;
    if (!rt_read_fd_exact(fd, buf, a)) return false;
    CUresult rc = st->cu.cuMemcpyHtoDAsync_v2(dst, buf, a, st->cu.stream);
    bool read_ok = true;
    if (rc == CUDA_SUCCESS && b) {
        read_ok = rt_read_fd_exact(fd, buf + half, b);
        if (read_ok) rc = st->cu.cuMemcpyHtoDAsync_v2(dst + a, buf + half, b, st->cu.stream);
    }
    bool synced = rt_cuda_sync(st) == CUDA_SUCCESS;
    *cuda_err = !synced || rc != CUDA_SUCCESS;
    return !*cuda_err && read_ok;
}

/* Record an event after the first DMA so the first file write can overlap the second DMA. */
static bool rt_bulk_download_pair(RtState *st, CUdeviceptr src, size_t size, int fd, uint8_t *buf, CUevent first) {
    const size_t half = RT_IO_CHUNK_BYTES / 2u;
    size_t a = size < half ? size : half;
    size_t b = size - a;
    CUresult rc = st->cu.cuMemcpyDtoHAsync_v2(buf, src, a, st->cu.stream);
    if (b) {
        if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(first, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = st->cu.cuMemcpyDtoHAsync_v2(buf + half, src + a, b, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = st->cu.cuEventSynchronize(first);
        bool wrote = rc == CUDA_SUCCESS && rt_write_file_all(fd, buf, a);
        return rt_cuda_sync(st) == CUDA_SUCCESS && wrote && rt_write_file_all(fd, buf + half, b);
    }
    return rt_cuda_sync(st) == CUDA_SUCCESS && rc == CUDA_SUCCESS && rt_write_file_all(fd, buf, a);
}

/* Reads directly into reusable pinned storage for large uploads, with no pageable bounce copy. */
static bool rt_cuda_upload_from_fd(RtState *st, CUdeviceptr dst, size_t size, int fd, bool *cuda_err) {
    size_t chunk = size <= RT_BULK_CAP ? size : RT_IO_CHUNK_BYTES;
    uint8_t *pinned = chunk >= RT_PIN_MIN ? rt_bulk_pin(st, chunk, true) : NULL;
    if (!pinned && chunk > RT_IO_CHUNK_BYTES) chunk = RT_IO_CHUNK_BYTES;
    uint8_t *tmp = pinned ? pinned : malloc(chunk);
    if (!tmp) return false;
    bool ok = true;
    for (size_t off = 0; off < size;) {
        size_t n = size - off < chunk ? size - off : chunk;
        if (pinned && size > RT_BULK_CAP) {
            if (!rt_bulk_upload_pair(st, dst + off, n, fd, tmp, cuda_err)) { ok = false; break; }
            off += n;
            continue;
        }
        if (!rt_read_fd_exact(fd, tmp, n)) { ok = false; break; }
        CUresult rc = pinned ? st->cu.cuMemcpyHtoDAsync_v2(dst + off, tmp, n, st->cu.stream)
                             : rt_cuda_upload_bytes_cap_safe(st, dst + off, tmp, n);
        bool synced = !pinned || rt_cuda_sync(st) == CUDA_SUCCESS;
        if (!synced || rc != CUDA_SUCCESS) { *cuda_err = true; ok = false; break; }
        off += n;
    }
    if (!pinned) free(tmp);
    return ok;
}

/* Enqueues DMA on the selected stream, so no pre-sync is needed on the pinned path. */
static bool rt_cuda_download_to_fd(RtState *st, CUdeviceptr src, size_t size, int fd) {
    size_t chunk = size <= RT_BULK_CAP ? size : RT_IO_CHUNK_BYTES;
    uint8_t *pinned = chunk >= RT_PIN_MIN ? rt_bulk_pin(st, chunk, false) : NULL;
    if (!pinned && rt_cuda_sync(st) != CUDA_SUCCESS) return false;
    if (!size) return true;
    if (!pinned && chunk > RT_IO_CHUNK_BYTES) chunk = RT_IO_CHUNK_BYTES;
    uint8_t *tmp = pinned ? pinned : malloc(chunk);
    if (!tmp) return false;
    CUevent first = NULL;
    if (pinned && size > RT_BULK_CAP && st->cu.cuEventCreate(&first, 2u) != CUDA_SUCCESS) first = NULL;
    bool ok = true;
    for (size_t off = 0; off < size;) {
        size_t n = size - off < chunk ? size - off : chunk;
        if (first) {
            if (!rt_bulk_download_pair(st, src + off, n, fd, tmp, first)) { ok = false; break; }
            off += n;
            continue;
        }
        CUresult rc = pinned ? st->cu.cuMemcpyDtoHAsync_v2(tmp, src + off, n, st->cu.stream)
                             : st->cu.cuMemcpyDtoH_v2(tmp, src + off, n);
        bool synced = !pinned || rt_cuda_sync(st) == CUDA_SUCCESS;
        if (!synced || rc != CUDA_SUCCESS || !rt_write_file_all(fd, tmp, n)) { ok = false; break; }
        off += n;
    }
    if (first) (void)st->cu.cuEventDestroy_v2(first);
    if (!pinned) free(tmp);
    return ok;
}

/* Validate in a bounded domain before doing any offset arithmetic or touching a slot. */
static bool rt_bulk_extent(size_t *end, size_t bytes, size_t *off, size_t limit) {
    if (*end > limit) return false;
    size_t pad = (0u - *end) & 7u;
    if (pad > limit - *end) return false;
    size_t start = *end + pad;
    if (bytes > limit - start) return false;
    *off = start;
    *end = start + bytes;
    return true;
}

/* Use explicit endian loads/stores even when a descriptor is not naturally aligned. */
static uint64_t rt_bulk_get64(const uint8_t *p) {
    return rt_device_le32(p) | ((uint64_t)rt_device_le32(p + 4) << 32);
}

static void rt_bulk_put32(uint8_t *p, uint32_t v) {
    for (unsigned i = 0; i < 4; ++i) p[i] = (uint8_t)(v >> (8u * i));
}

static void rt_bulk_put64(uint8_t *p, uint64_t v) {
    rt_bulk_put32(p, (uint32_t)v);
    rt_bulk_put32(p + 4, (uint32_t)(v >> 32));
}

/* Validate the entire private snapshot before allocating or mutating anything. */
static const char *rt_bulk_parse(RtState *st, const uint8_t *buf, size_t size, bool into, RtBulkBatch *b) {
    if (size < 8u || rt_device_le32(buf) != RT_BULK_MAGIC) return "ERR_PARSE invalid bulk header";
    b->count = rt_device_le32(buf + 4);
    if (!b->count || b->count > RT_BULK_COUNT) return "ERR_PARSE invalid bulk count";
    size_t end = 8u + b->count * RT_BULK_DESC;
    if (end > size) return "ERR_PARSE truncated bulk descriptors";
    for (size_t i = 0; i < b->count; ++i) {
        RtBulkEntry *e = &b->entries[i];
        const uint8_t *d = buf + 8u + i * RT_BULK_DESC;
        uint32_t dt = rt_device_le32(d);
        uint64_t n = rt_bulk_get64(d + 8);
        if (dt > DT_U8 || rt_device_le32(d + 4) != 0) return "ERR_INVALID_ARG invalid bulk dtype/reserved";
        e->dt = (RtDtype)dt;
        size_t elem = rt_dtype_size(e->dt);
        if (n > RT_BULK_CAP / elem) return "ERR_INVALID_ARG bulk numel overflow";
        e->numel = (int64_t)n;
        e->bytes = (size_t)n * elem;
        e->handle = rt_bulk_get64(d + 24);
        if (e->bytes != rt_device_le32(d + 20) ||
            !rt_bulk_extent(&end, e->bytes, &e->off, size) || e->off != rt_device_le32(d + 16)) {
            return "ERR_INVALID_ARG invalid bulk byte offset/length";
        }
        if (!into) {
            if (e->handle != 0) return "ERR_INVALID_ARG new upload has a target handle";
            continue;
        }
        e->slot = rt_lookup_handle_raw(st, e->handle);
        if (!e->slot) return "ERR_STALE_HANDLE stale bulk upload target";
        if (e->slot->dtype != e->dt || e->slot->numel != e->numel || e->slot->nbytes != e->bytes ||
            e->slot->is_mmap || rt_slot_is_readonly(e->slot) || e->slot->is_kv_pool) return "ERR_INVALID_ARG invalid bulk upload target";
        for (size_t j = 0; j < i; ++j) {
            if (b->entries[j].slot == e->slot) return "ERR_INVALID_ARG duplicate bulk upload target";
        }
    }
    return end == size ? NULL : "ERR_INVALID_ARG trailing bulk bytes";
}

/* Return errors via the common V1 response path (including CUDA capture abort and poisoning). */
static void rt_bulk_error(int fd, uint64_t id, const char *reason) {
    const char *space = strchr(reason, ' ');
    char code[48];
    if (!space || (size_t)(space - reason) >= sizeof(code)) {
        send_err(fd, id, 0, "ERR_INTERNAL", "invalid bulk error");
        return;
    }
    size_t n = (size_t)(space - reason);
    memcpy(code, reason, n);
    code[n] = '\0';
    send_err(fd, id, 0, code, space + 1);
}

/* The scatter table is private: an untrusted peer can rewrite payload bytes, never GPU
 * pointers or extents. One CTA copies each table row (at most 8 KiB), including a 0..3 byte tail. */
static const char RT_BULK_SCATTER_PTX[] =
    ".version 6.0\n.target sm_50\n.address_size 64\n"
    ".visible .entry alien_bulk_scatter(.param .u64 staging, .param .u64 table) {\n"
    " .reg .pred %p; .reg .u32 %r<10>; .reg .u64 %a<8>;\n"
    " ld.param.u64 %a0, [staging]; ld.param.u64 %a1, [table];\n"
    " mov.u32 %r0, %ctaid.x; mul.wide.u32 %a2, %r0, 16; add.u64 %a1, %a1, %a2;\n"
    " ld.global.u64 %a3, [%a1]; ld.global.u32 %r1, [%a1+8]; ld.global.u32 %r2, [%a1+12];\n"
    " cvt.u64.u32 %a2, %r1; add.u64 %a0, %a0, %a2;\n"
    " mov.u32 %r3, %tid.x; mov.u32 %r4, %ntid.x; and.b32 %r5, %r2, -4;\n"
    " shl.b32 %r6, %r3, 2; shl.b32 %r7, %r4, 2;\n"
    "words: setp.ge.u32 %p, %r6, %r5; @%p bra tail;\n"
    " cvt.u64.u32 %a4, %r6; add.u64 %a5, %a0, %a4; add.u64 %a6, %a3, %a4;\n"
    " ld.global.b32 %r8, [%a5]; st.global.b32 [%a6], %r8;\n"
    " add.u32 %r6, %r6, %r7; bra words;\n"
    "tail: add.u32 %r9, %r5, %r3; setp.ge.u32 %p, %r9, %r2; @%p bra done;\n"
    " cvt.u64.u32 %a4, %r9; add.u64 %a5, %a0, %a4; add.u64 %a6, %a3, %a4;\n"
    " ld.global.u8 %r8, [%a5]; st.global.u8 [%a6], %r8;\n"
    "done: ret;\n}\n"
    /* Tiny batches: the rows and bytes travel in one 4 KiB kernel-parameter block (row i at 8 + 16 i:
     * u64 dst, u32 byte offset in the block, u32 length), copied by the driver at launch. */
    ".visible .entry alien_bulk_param_scatter(.param .align 8 .b8 blk[4096]) {\n"
    " .reg .pred %p; .reg .u32 %r<10>; .reg .u64 %a<7>;\n"
    " mov.u64 %a0, blk; mov.u32 %r0, %ctaid.x; mul.wide.u32 %a1, %r0, 16; add.u64 %a1, %a1, %a0;\n"
    " ld.param.u64 %a2, [%a1+8]; ld.param.u32 %r1, [%a1+16]; ld.param.u32 %r2, [%a1+20];\n"
    " cvt.u64.u32 %a3, %r1; add.u64 %a3, %a0, %a3;\n"
    " mov.u32 %r3, %tid.x; mov.u32 %r4, %ntid.x; and.b32 %r5, %r2, -4;\n"
    " shl.b32 %r6, %r3, 2; shl.b32 %r7, %r4, 2;\n"
    "pwords: setp.ge.u32 %p, %r6, %r5; @%p bra ptail;\n"
    " cvt.u64.u32 %a4, %r6; add.u64 %a5, %a3, %a4; add.u64 %a6, %a2, %a4;\n"
    " ld.param.b32 %r8, [%a5]; st.global.b32 [%a6], %r8;\n"
    " add.u32 %r6, %r6, %r7; bra pwords;\n"
    "ptail: add.u32 %r9, %r5, %r3; setp.ge.u32 %p, %r9, %r2; @%p bra pdone;\n"
    " cvt.u64.u32 %a4, %r9; add.u64 %a5, %a3, %a4; add.u64 %a6, %a2, %a4;\n"
    " ld.param.u8 %r8, [%a5]; st.global.u8 [%a6], %r8;\n"
    "pdone: ret;\n}\n";

#define RT_BULK_PARAM_BYTES 4096u
#define RT_BULK_PARAM_ROWS 8u
#define RT_BULK_PARAM_DATA (8u + 16u * RT_BULK_PARAM_ROWS) /* first payload byte of a block */

/* Each non-empty tensor yields ceil(bytes / chunk) entries: at most count + size / chunk in total. */
#define RT_BULK_SCATTER_ROWS (RT_BULK_COUNT + RT_BULK_INLINE / RT_BULK_SCATTER_CHUNK)
#define RT_BULK_SCATTER_CAP (RT_BULK_INLINE + 16u * RT_BULK_SCATTER_ROWS + 7u)

/* Allocate the small-upload ring once (pinned host and device staging plus a completion event per
 * slot); the optional scatter kernel only pays its JIT here. A partial failure is freed at cleanup. */
static bool rt_bulk_ring_prepare(RtState *st) {
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (p->ring_probed) return p->ring_ok;
    p->ring_probed = true;
    if (!p->alloc || !p->release || !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.stream) return false;
    for (unsigned i = 0; i < RT_BULK_SLOTS; ++i) {
        RtBulkSlotBuf *r = &p->ring[i];
        void *host = NULL;
        if (p->alloc(&host, RT_BULK_SCATTER_CAP, RT_PIN_PORTABLE) != CUDA_SUCCESS || !host) return false;
        r->host = host;
        if (st->cu.cuMemAlloc_v2(&r->dev, RT_BULK_SCATTER_CAP) != CUDA_SUCCESS) {
            r->dev = 0;
            return false;
        }
        if (st->cu.cuEventCreate(&r->ev, 2u) != CUDA_SUCCESS) { /* CU_EVENT_DISABLE_TIMING */
            r->ev = NULL;
            return false;
        }
    }
    CUfunction fn = NULL, pfn = NULL;
    if (st->cu.cuModuleLoadDataEx(&p->scatter_mod, RT_BULK_SCATTER_PTX, 0, NULL, NULL) == CUDA_SUCCESS) {
        if (st->cu.cuModuleGetFunction(&fn, p->scatter_mod, "alien_bulk_scatter") == CUDA_SUCCESS) p->scatter_fn = fn;
        if (st->cu.cuModuleGetFunction(&pfn, p->scatter_mod, "alien_bulk_param_scatter") == CUDA_SUCCESS)
            p->param_fn = pfn;
    }
    p->ring_ok = true;
    return true;
}

/* Transfer the slot's payload and its private address table in one DMA, then scatter on the GPU.
 * An untrusted peer never supplies a device pointer or extent: the table is built here. */
static CUresult rt_bulk_scatter(RtState *st, const RtBulkSlotBuf *r, const RtBulkBatch *b, size_t payload,
                                bool *queued) {
    size_t bytes = b->size - payload;
    size_t table = (bytes + 7u) & ~(size_t)7u;
    memset(r->host + bytes, 0, table - bytes);
    unsigned int n = 0;
    /* Split tensors into 8 KiB rows (offsets stay 8-byte aligned), so a 64 KiB tensor uses 8 CTAs. */
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        for (size_t c = 0; c < e->bytes; c += RT_BULK_SCATTER_CHUNK) {
            size_t len = e->bytes - c < RT_BULK_SCATTER_CHUNK ? e->bytes - c : RT_BULK_SCATTER_CHUNK;
            uint8_t *d = r->host + table + 16u * n++;
            rt_bulk_put64(d, e->slot->dev_ptr + c);
            rt_bulk_put32(d + 8, (uint32_t)(e->off - payload + c));
            rt_bulk_put32(d + 12, (uint32_t)len);
        }
    }
    if (!n) return CUDA_SUCCESS;
    CUdeviceptr dev = r->dev, tbl = r->dev + table;
    void *args[] = {&dev, &tbl};
    CUresult rc = st->cu.cuMemcpyHtoDAsync_v2(r->dev, r->host, table + 16u * n, st->cu.stream);
    if (rc != CUDA_SUCCESS) return rc;
    *queued = true;
    rc = st->cu.cuLaunchKernel(rt_bulk_stage.scatter_fn, n, 1u, 1u, RT_BULK_SCATTER_THREADS, 1u, 1u, 0,
                               st->cu.stream, args, NULL);
    if (rc == CUDA_SUCCESS) st->cuda_launches++;
    return rc;
}

/* Only immediate invalid-value / unsupported errors can be retried after a clean join. */
static bool rt_bulk_cuda_rejected(CUresult rc) {
    return rc == 1 || rc == 801; /* CUDA_ERROR_INVALID_VALUE / CUDA_ERROR_NOT_SUPPORTED */
}

/* Copy each tensor from the slot: one batched submission when the driver has it, else one async
 * copy per tensor. A non-retryable batch failure may have started writes, so report it as queued. */
static CUresult rt_bulk_slot_copies(RtState *st, const RtBulkSlotBuf *r, const RtBulkBatch *b, size_t payload,
                                    bool *queued) {
    CUdeviceptr srcs[RT_BULK_COUNT], dsts[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT], n = 0;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (!e->bytes) continue;
        srcs[n] = (CUdeviceptr)(uintptr_t)(r->host + (e->off - payload));
        dsts[n] = e->slot->dev_ptr;
        sizes[n++] = e->bytes;
    }
    /* Measured on A100 PCIe: one batched submission wins for large tensors, one call each for small. */
    if (n > 1 && rt_bulk_stage.copy_batch && (b->size - payload) / n >= 32768u) {
        RtBulkCopyAttrs attr = {.order = 1}; /* CU_MEMCPY_SRC_ACCESS_ORDER_STREAM */
        size_t first = 0;
        CUresult rc = rt_bulk_stage.copy_batch(dsts, srcs, sizes, n, &attr, &first, 1, st->cu.stream);
        if (rc == CUDA_SUCCESS || !rt_bulk_cuda_rejected(rc)) {
            *queued = true;
            return rc;
        }
        rt_bulk_stage.copy_batch = NULL;
    }
    for (size_t i = 0; i < n; ++i) {
        CUresult rc = st->cu.cuMemcpyHtoDAsync_v2(dsts[i], (const void *)(uintptr_t)srcs[i], sizes[i], st->cu.stream);
        if (rc != CUDA_SUCCESS) return rc;
        *queued = true;
    }
    return CUDA_SUCCESS;
}

/* Launch the parameter-block kernel for every block of rows: the driver snapshots each block at
 * launch, so this path needs no pinned slot and no completion event. Chunks stay 8-byte aligned. */
static CUresult rt_bulk_param_upload(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool *queued) {
    _Alignas(8) uint8_t blk[RT_BULK_PARAM_BYTES];
    size_t i = 0, c = 0;
    for (;;) {
        memset(blk, 0, sizeof(blk));
        unsigned rows = 0;
        size_t cur = RT_BULK_PARAM_DATA;
        while (i < b->count && rows < RT_BULK_PARAM_ROWS && cur < RT_BULK_PARAM_BYTES) {
            const RtBulkEntry *e = &b->entries[i];
            if (c >= e->bytes) {
                ++i;
                c = 0;
                continue;
            }
            size_t len = e->bytes - c < RT_BULK_PARAM_BYTES - cur ? e->bytes - c : RT_BULK_PARAM_BYTES - cur;
            uint8_t *row = blk + 8u + 16u * rows++;
            rt_bulk_put64(row, e->slot->dev_ptr + c);
            rt_bulk_put32(row + 8, (uint32_t)cur);
            rt_bulk_put32(row + 12, (uint32_t)len);
            memcpy(blk + cur, buf + e->off + c, len);
            c += len;
            cur = (cur + len + 7u) & ~(size_t)7u;
        }
        if (!rows) return CUDA_SUCCESS;
        void *args[] = {blk};
        CUresult rc = st->cu.cuLaunchKernel(rt_bulk_stage.param_fn, rows, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream,
                                            args, NULL);
        if (rc != CUDA_SUCCESS) return rc;
        *queued = true;
        st->cuda_launches++;
    }
}

/* Prefer parameter blocks while at most two launches carry the batch (rows padded to 8 bytes). */
static bool rt_bulk_param_fits(const RtBulkBatch *b) {
    size_t rows = 0, bytes = 0;
    for (size_t i = 0; i < b->count; ++i) {
        if (!b->entries[i].bytes) continue;
        rows++;
        bytes += (b->entries[i].bytes + 7u) & ~(size_t)7u;
    }
    return rows <= RT_BULK_PARAM_ROWS && bytes <= 2u * (RT_BULK_PARAM_BYTES - RT_BULK_PARAM_DATA) - 8u * rows;
}

/* Reuse a slot only once its last copy is known complete. A newer record on the same stream that
 * has completed proves all older ones did, so most calls skip the driver query entirely. */
static CUresult rt_bulk_slot_wait(RtState *st, RtBulkSlotBuf *r) {
    RtBulkStage *p = &rt_bulk_stage;
    if (!r->busy || (r->stream == p->done_stream && r->seq <= p->done_seq)) return CUDA_SUCCESS;
    RtBulkSlotBuf *nw = &p->ring[(p->next_slot + RT_BULK_SLOTS - 1u) % RT_BULK_SLOTS];
    if (p->query && nw->busy && nw->stream == r->stream && p->query(nw->ev) == CUDA_SUCCESS) {
        p->done_seq = nw->seq;
        p->done_stream = nw->stream;
        return CUDA_SUCCESS;
    }
    return st->cu.cuEventSynchronize(r->ev);
}

/* Enqueue a small upload without waiting for the copy engine, in stream order on the session's
 * current stream exactly like a kernel launch. The payload rides in kernel parameters or is first
 * copied into a private pinned slot, so the client may rewrite the ring, arena or blob at once.
 * A later device fault surfaces (and poisons the session) at the next join. */
static CUresult rt_bulk_small_async(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool *queued) {
    RtBulkStage *p = &rt_bulk_stage;
    size_t payload = 8u + b->count * RT_BULK_DESC;
    /* A failed kernel lane is disabled for the session so later uploads take a working path. */
    if (p->param_fn && rt_bulk_param_fits(b)) {
        CUresult prc = rt_bulk_param_upload(st, b, buf, queued);
        if (prc != CUDA_SUCCESS) p->param_fn = NULL;
        return prc;
    }
    RtBulkSlotBuf *r = &p->ring[p->next_slot];
    CUresult rc = rt_bulk_slot_wait(st, r);
    if (rc != CUDA_SUCCESS) return rc;
    r->busy = false;
    p->next_slot = (p->next_slot + 1u) % RT_BULK_SLOTS;
    memcpy(r->host, buf + payload, b->size - payload);
    bool scatter = b->count > RT_BULK_BATCH_MAX && (b->size - payload) / b->count < 32768u && p->scatter_fn;
    rc = scatter ? rt_bulk_scatter(st, r, b, payload, queued) : rt_bulk_slot_copies(st, r, b, payload, queued);
    if (rc != CUDA_SUCCESS && scatter) p->scatter_fn = NULL;
    if (rc == CUDA_SUCCESS && *queued) {
        rc = st->cu.cuEventRecord(r->ev, st->cu.stream);
        r->busy = rc == CUDA_SUCCESS;
        r->stream = st->cu.stream;
        r->seq = ++p->seq;
    }
    return rc;
}

/* Newer drivers can submit all independent transfers as one batch. Empty entries need no DMA. */
static CUresult rt_bulk_cuda_batch(RtState *st, const RtBulkBatch *b, uint8_t *buf, bool upload) {
    CUdeviceptr srcs[RT_BULK_COUNT], dsts[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT], n = 0;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (!e->bytes) continue;
        CUdeviceptr host = (CUdeviceptr)(uintptr_t)(buf + e->off);
        srcs[n] = upload ? host : e->slot->dev_ptr;
        dsts[n] = upload ? e->slot->dev_ptr : host;
        sizes[n++] = e->bytes;
    }
    if (!n) return CUDA_SUCCESS;
    RtBulkCopyAttrs attr = {.order = 1}; /* CU_MEMCPY_SRC_ACCESS_ORDER_STREAM */
    size_t first = 0;
    CUresult r = rt_bulk_stage.copy_batch(dsts, srcs, sizes, n, &attr, &first, 1, st->cu.stream);
    CUresult synced = rt_cuda_sync(st);
    return synced == CUDA_SUCCESS ? r : synced;
}

/* A small upload returns with its copies still queued on the compute stream, and bulk validation
 * looks targets up without stamping them. Stamp them now, so an UPLOAD_MULTI_INTO_ARENA_OVERLAP
 * of the same slot fences on that stream instead of landing first and being overwritten later. */
static void rt_bulk_note_queued(RtState *st, const RtBulkBatch *b) {
    uint64_t ep = st->comp_epoch ? st->comp_epoch : 1u;
    for (size_t i = 0; i < b->count; ++i)
        if (b->entries[i].bytes) b->entries[i].slot->last_use_epoch = ep;
}

/* Pageable HtoD can return after the driver stages the bytes, before device DMA finishes.
 * Join the legacy stream before handing tensors back to a different, non-blocking stream. */
static bool rt_bulk_join_pageable_upload(RtState *st) {
    if (st->cu.cuStreamSynchronize(NULL) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    st->cuda_syncs++;
    return true;
}

/* A pinned batch enqueues every copy and joins once, even after a failed enqueue. If an in-place
 * CUDA copy fails after writes may have started, poison the session instead of exposing a partial update. */
static const char *rt_bulk_copy(RtState *st, RtBulkBatch *b, uint8_t *buf, bool upload, bool pinned, bool into) {
    bool device_only = st->is_cuda;
    for (size_t i = 0; device_only && i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        device_only = !e->bytes || (e->slot->is_cuda && e->slot->dev_ptr);
    }
    /* Small device uploads return once enqueued from a private pinned slot. A retryable rejection
     * before any write falls through to the joined paths below; anything else poisons the session. */
    if (device_only && upload && b->size <= RT_BULK_INLINE && st->cu.stream && rt_bulk_ring_prepare(st)) {
        bool queued = false;
        CUresult r = rt_bulk_small_async(st, b, buf, &queued);
        /* Once any client-visible stream feature exists (user streams, events, comm collectives), another
         * stream may read the tensors next with no ordering against this one: keep the joined contract there
         * (one sync, still no staging). Internal copy streams (h2d_stream/d2h_stream) do not force a sync. */
        if (r == CUDA_SUCCESS && (!st->has_user_streams || !queued || rt_cuda_sync(st) == CUDA_SUCCESS)) {
            if (queued && !st->has_user_streams) rt_bulk_note_queued(st, b);
            return NULL;
        }
        if (r == CUDA_SUCCESS) return "ERR_SESSION_POISONED bulk small upload join failed";
        bool joined = !queued || rt_cuda_sync(st) == CUDA_SUCCESS;
        if (!joined || (into && queued) || !rt_bulk_cuda_rejected(r)) st->poisoned = true;
        if (st->poisoned) return "ERR_SESSION_POISONED bulk small upload failed";
    }
    if (device_only && pinned && b->count > 1 && st->cu.stream && rt_bulk_stage.copy_batch) {
        CUresult r = rt_bulk_cuda_batch(st, b, buf, upload);
        if (r == CUDA_SUCCESS) return NULL;
        if (st->poisoned || !rt_bulk_cuda_rejected(r)) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED bulk batch copy failed";
        }
        rt_bulk_stage.copy_batch = NULL;
    }
    if (st->is_cuda && !pinned && rt_cuda_sync(st) != CUDA_SUCCESS) return "ERR_SESSION_POISONED bulk pre-copy sync failed";
    CUresult rc = CUDA_SUCCESS;
    bool queued = false;
    for (size_t i = 0; i < b->count; ++i) {
        RtBulkEntry *e = &b->entries[i];
        RtSlot *s = e->slot;
        uint8_t *p = buf + e->off;
        if (!e->bytes) continue;
        if (s->is_cuda) {
            if (upload) {
                rc = pinned ? st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, p, e->bytes, st->cu.stream)
                            : st->cu.cuMemcpyHtoD_v2(s->dev_ptr, p, e->bytes);
            } else {
                rc = pinned ? st->cu.cuMemcpyDtoHAsync_v2(p, s->dev_ptr, e->bytes, st->cu.stream)
                            : st->cu.cuMemcpyDtoH_v2(p, s->dev_ptr, e->bytes);
            }
            if (rc != CUDA_SUCCESS) break;
            queued = true;
        } else if (upload) {
            memcpy(s->host_ptr, p, e->bytes);
        } else if (s->is_mmap) {
            if (!rt_memcpy_sigbus_guarded(p, s->host_ptr, e->bytes)) return "ERR_IO bulk mmap read failed";
        } else {
            memcpy(p, s->host_ptr, e->bytes);
        }
    }
    if ((queued || rc != CUDA_SUCCESS) && ((pinned && rt_cuda_sync(st) != CUDA_SUCCESS) ||
                    (!pinned && upload && !rt_bulk_join_pageable_upload(st)))) {
        return "ERR_SESSION_POISONED bulk DMA sync failed";
    }
    if (rc == CUDA_SUCCESS) return NULL;
    if ((into && queued) || !rt_bulk_cuda_rejected(rc)) st->poisoned = true;
    return st->poisoned ? "ERR_SESSION_POISONED bulk copy failed" : "ERR_CUDA bulk copy rejected";
}

typedef enum {RT_BULK_BLOB, RT_BULK_RING, RT_BULK_SHARED, RT_BULK_TEXT} RtBulkLane;

/* Decode exactly ceil(n / 7) septet groups. Every byte must carry the marker bit and the padding
 * bits of a short final group must be zero, so each frame has exactly one accepted spelling. */
static bool rt_bulk_septets(const char *tok, size_t n, uint8_t *out) {
    size_t groups = (n + 6u) / 7u;
    if (strnlen(tok, groups * 8u + 1u) != groups * 8u) return false;
    const unsigned char *s = (const unsigned char *)tok;
    for (size_t g = 0; g < groups; ++g, s += 8) {
        uint64_t v = 0;
        for (unsigned i = 0; i < 8u; ++i) {
            if (s[i] < 0x80u) return false;
            v |= (uint64_t)(s[i] & 0x7fu) << (7u * i);
        }
        size_t k = n - 7u * g < 7u ? n - 7u * g : 7u;
        if (k < 7u && (v >> (8u * k)) != 0) return false;
        for (size_t i = 0; i < k; ++i) out[7u * g + i] = (uint8_t)(v >> (8u * i));
    }
    return true;
}

/* The request line is already a private copy; decode it into private storage, so the payload is
 * snapshotted exactly once and validation can never race the client. */
static const char *rt_bulk_text_input(RtState *st, const char *text, bool into, RtBulkBatch *b,
                                      uint8_t **buf, bool *pinned) {
    if (b->size > RT_BULK_TEXT_MAX) return "ERR_INVALID_ARG bulk text frame exceeds 64 KiB";
    *pinned = false;
    *buf = rt_bulk_text_buf;
    if (!rt_bulk_septets(text, b->size, *buf)) return "ERR_PARSE invalid bulk text frame";
    return rt_bulk_parse(st, *buf, b->size, into, b);
}

/* Claim the legacy blob and check file type and exact length before reading any bytes. */
static int rt_bulk_claim(RtState *st, size_t size) {
    int fd = openat(st->dir_fd, RT_BULK_INPUT, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return -1;
    (void)unlinkat(st->dir_fd, RT_BULK_INPUT, 0);
    struct stat sb;
    if (fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode) && sb.st_size == (off_t)size) return fd;
    close(fd);
    return -1;
}

/* Locate private or shared input, and snapshot every byte that will be interpreted as metadata.
 * Read at most the descriptor table before allocating or pinning staging for legacy requests. */
static const char *rt_bulk_input(RtState *st, RtBulkLane lane, uint64_t ticket, uint64_t ulbuf_id, bool into,
                                 RtBulkBatch *b, uint8_t **buf, bool *pinned, const char *text) {
    if (lane == RT_BULK_TEXT) return rt_bulk_text_input(st, text, into, b, buf, pinned);
    uint8_t head[RT_BULK_TABLE];
    size_t nhead;
    int input = -1;
    RtBulkArena *ul_arena = NULL;
    if (lane == RT_BULK_BLOB) {
        input = rt_bulk_claim(st, b->size);
        if (input < 0) return "ERR_IO missing, truncated or invalid bulk upload blob";
        if (!rt_read_fd_exact(input, head, 8u)) {
            close(input);
            return "ERR_IO truncated bulk upload metadata";
        }
    } else {
        uint8_t *base = rt_bulk_arena_in.base;
        uint64_t *last = &rt_bulk_arena_in.last_ticket;
        if (lane == RT_BULK_RING) {
            if (!st->shm_active || b->size > RT_BULK_INLINE || b->size + RT_BULK_TICKET + 128u > st->shm_req_cap)
                return "ERR_INVALID_ARG bulk frame does not fit in the SHM request tail";
            base = (uint8_t *)st->shm_base + st->shm_req_off + st->shm_req_cap - b->size - RT_BULK_TICKET;
            last = &rt_bulk_ring_ticket;
        } else if (lane == RT_BULK_SHARED && ulbuf_id > 0) {
            RtBulkUlBuf *ub = rt_bulk_ulbuf_find(ulbuf_id);
            if (!ub) return "ERR_INVALID_ARG unknown or released upload buffer";
            ul_arena = &ub->arena;
            base = ul_arena->base;
            last = &ul_arena->last_ticket;
        }
        if (!base) return "ERR_INVALID_ARG bulk arena is not reserved";
        if (ticket <= *last || rt_bulk_get64(base) != ticket) return "ERR_INVALID_ARG stale bulk upload ticket";
        *last = ticket;
        *buf = base + RT_BULK_TICKET;
        memcpy(head, *buf, 8u);
    }
    uint32_t count = rt_device_le32(head + 4);
    nhead = count <= RT_BULK_COUNT ? 8u + count * RT_BULK_DESC : 8u;
    if (nhead <= b->size && count <= RT_BULK_COUNT && rt_device_le32(head) == RT_BULK_MAGIC) {
        if (input < 0) memcpy(head + 8u, *buf + 8u, nhead - 8u);
        else if (!rt_read_fd_exact(input, head + 8u, nhead - 8u)) {
            close(input);
            return "ERR_IO truncated bulk upload metadata";
        }
    }
    const char *err = rt_bulk_parse(st, head, b->size, into, b);
    if (lane == RT_BULK_BLOB) {
        if (!err) {
            uint8_t *pin = rt_bulk_pin(st, b->size, true);
            *pinned = pin != NULL;
            *buf = pin ? pin : malloc(b->size);
            if (!*buf) err = "ERR_OOM bulk host buffer allocation failed";
            else {
                memcpy(*buf, head, nhead);
                if (!rt_read_fd_exact(input, *buf + nhead, b->size - nhead)) err = "ERR_IO truncated bulk upload";
            }
        }
        close(input);
    } else if (!err && lane == RT_BULK_SHARED) {
        *pinned = ul_arena ? rt_bulk_arena_pin_one(st, ul_arena, b->size, true, true)
                           : rt_bulk_arena_pin(st, b->size, true);
    }
    return err;
}

/* A CPU pack caches its source values, not just its pointer. Invalidate affected snapshots
 * without freeing caller-owned pack handles (including when the pack itself is overwritten). */
static void rt_bulk_invalidate(RtState *st, const RtBulkBatch *b) {
    ht_dense_invalidate(st);
    if (st->is_cuda || !atomic_load_explicit(&rt_wpack_live, memory_order_relaxed)) return;
    pthread_mutex_lock(&rt_wpack_mu);
    for (size_t i = 0; i < RT_WPACK_CAP; ++i) {
        RtWPackEnt *w = &rt_wpack_tab[i];
        if (w->state != 1 || w->st != st) continue;
        for (size_t j = 0; j < b->count; ++j) {
            const RtBulkEntry *e = &b->entries[j];
            if (w->src_h == e->handle || w->pack_h == e->handle || (w->aux_h && w->aux_h == e->handle) ||
                (w->aux_ptr && w->aux_ptr == e->slot->host_ptr)) {
                w->state = 2;
                atomic_fetch_sub_explicit(&rt_wpack_live, 1, memory_order_relaxed);
                break;
            }
        }
    }
    if (!atomic_load_explicit(&rt_wpack_live, memory_order_relaxed)) memset(rt_wpack_tab, 0, sizeof(rt_wpack_tab));
    pthread_mutex_unlock(&rt_wpack_mu);
}

/* Opt-in stage timing for the benchmark, kept off the hot path unless explicitly enabled. */
typedef struct {
    uint64_t prepare, slots, copy, publish, calls, pinned;
} RtBulkTiming;
static RtBulkTiming rt_bulk_timing[2];
static bool rt_bulk_profile;

static uint64_t rt_bulk_now(void) {
    struct timespec ts;
    if (!rt_bulk_profile || clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

/* Parse "<size>" (blob), "<size> <ticket>" (ring, arena), "<size> <ticket> <upto>" (staged arena),
 * "<size> <ticket> @<ulbuf-id>" (per-UlBuf arena) or "<size> <septets>" (text). */
static bool rt_bulk_upload_args(RtBulkLane lane, char **toks, int ntoks, uint64_t *size, uint64_t *ticket,
                                uint64_t *upto, uint64_t *ulbuf_id, const char **text) {
    int want = lane == RT_BULK_BLOB ? 1 : 2;
    *ulbuf_id = 0;
    if (!(ntoks == want || (lane == RT_BULK_SHARED && ntoks == 3)) || !rt_parse_u64(toks[0], size) ||
        *size < 8u || *size > RT_BULK_CAP) return false;
    *upto = *size;
    if (lane == RT_BULK_TEXT) {
        *text = toks[1];
        return true;
    }
    if (ntoks >= 2 && !rt_parse_u64(toks[1], ticket)) return false;
    if (ntoks == 3) {
        if (toks[2][0] == '@') return rt_parse_u64(toks[2] + 1, ulbuf_id) && *ulbuf_id > 0;
        return rt_parse_u64(toks[2], upto) && *upto <= *size;
    }
    return true;
}

/* Allocate one slot per new tensor; on failure *allocated still counts the slots to unwind. */
static const char *rt_bulk_alloc_slots(RtState *st, RtBulkBatch *b, size_t *allocated) {
    for (; *allocated < b->count; ++*allocated) {
        RtBulkEntry *e = &b->entries[*allocated];
        char detail[128];
        int idx = rt_alloc_slot_ex(st, e->dt, e->numel, false, &e->handle, detail, sizeof(detail));
        if (idx < 0) return "ERR_OOM bulk tensor allocation failed";
        e->slot = &st->slots[idx];
    }
    return NULL;
}

/* Release only the slots this request created, newest first. Between staged parts the client may
 * already have freed one (and its index may hold a newer tensor), so free only live handles. */
static void rt_bulk_unwind(RtState *st, RtBulkBatch *b, size_t allocated) {
    while (allocated) {
        uint64_t h = b->entries[--allocated].handle;
        if (rt_lookup_handle_raw(st, h)) rt_free_slot_idx(st, rt_handle_slot(h));
    }
}

/* Publish the handles in input order; a failed send unwinds slots the client never learned. */
static void rt_bulk_reply_handles(RtState *st, int fd, uint64_t id, RtBulkBatch *b, size_t allocated) {
    char reply[RT_BULK_COUNT * 21u + 65u];
    size_t len = (size_t)snprintf(reply, sizeof(reply), "OK %" PRIu64, id);
    for (size_t i = 0; i < b->count; ++i) {
        reply[len++] = ' ';
        len += rt_fmt_u64(reply + len, b->entries[i].handle);
    }
    reply[len++] = '\n';
    if (!send_all(fd, reply, len)) rt_bulk_unwind(st, b, allocated);
}

/* Join and forget a staged upload that will not be finished. The event outlives a stream the client
 * may have freed meanwhile. New slots are released; a target that may already hold part of the new
 * bytes poisons the session instead of exposing a torn in-place update. */
static void rt_bulk_stage_abort(RtState *st) {
    RtBulkPending *p = &rt_bulk_pending;
    if (!p->active) return;
    p->active = false;
    /* A failed record leaves the event behind the newest copies: join the stream they were queued on
     * (always the current one, since the abort follows the failing part in the same RPC). */
    bool joined = !st->is_cuda || !p->queued ||
                  (p->event_recorded ? st->cu.cuEventSynchronize(rt_bulk_stage.stage_event) == CUDA_SUCCESS
                                     : rt_cuda_sync(st) == CUDA_SUCCESS);
    if (!joined || (p->into && p->queued)) st->poisoned = true;
    rt_bulk_unwind(st, &p->b, p->allocated);
}

/* Called for every request: abandon a staged in-place update on unrelated verbs, drain
 * any in-flight async D2H before a verb that can free slots, sync, switch streams, or enter
 * graph capture, and reap unlinked per-UlBuf arenas on SYNC. */
static inline void rt_bulk_stage_guard(RtState *st, const char *verb) {
    if (rt_bulk_pending.active && rt_bulk_pending.into && strcmp(verb, "UPLOAD_MULTI_INTO_ARENA") != 0)
        rt_bulk_stage_abort(st);
    if (rt_bulk_stage.d2h_pending &&
        (strcmp(verb, "FREE") == 0 || strcmp(verb, "EPOCH_POP") == 0 || strcmp(verb, "SYNC") == 0 ||
         strcmp(verb, "SHUTDOWN") == 0 || strcmp(verb, "RESET_PEAK") == 0 || strcmp(verb, "CGRAPH_BEGIN") == 0 ||
         strcmp(verb, "SHM_BIN_UPLOAD") == 0 || strcmp(verb, "STREAM_CREATE") == 0 || strcmp(verb, "STREAM_SET") == 0))
        (void)rt_bulk_d2h_drain(st);
    if (strcmp(verb, "SYNC") == 0) rt_bulk_ulbuf_reap(st);
}

/* Enqueue copies for frame bytes [p->done, upto) from the registered arena (or memcpy on a CPU
 * daemon), then mark the point an abort must join. The last part joins before replying. */
static CUresult rt_bulk_stage_enqueue(RtState *st, RtBulkPending *p, const uint8_t *buf, size_t upto) {
    CUresult rc = CUDA_SUCCESS;
    if (upto <= p->done) return rc;
    for (size_t i = 0; i < p->b.count && rc == CUDA_SUCCESS; ++i) {
        const RtBulkEntry *e = &p->b.entries[i];
        size_t lo = e->off > p->done ? e->off : p->done;
        size_t hi = e->off + e->bytes < upto ? e->off + e->bytes : upto;
        if (lo >= hi) continue;
        p->queued = true;
        if (e->slot->is_cuda) {
            rc = st->cu.cuMemcpyHtoDAsync_v2(e->slot->dev_ptr + (lo - e->off), buf + lo, hi - lo, st->cu.stream);
        } else {
            memcpy((uint8_t *)e->slot->host_ptr + (lo - e->off), buf + lo, hi - lo);
        }
    }
    if (st->is_cuda && p->queued) {
        CUresult ev = st->cu.cuEventRecord(rt_bulk_stage.stage_event, st->cu.stream);
        p->event_recorded = ev == CUDA_SUCCESS;
        if (rc == CUDA_SUCCESS) rc = ev;
    }
    p->done = upto;
    return rc;
}

/* A continuation must name the same frame, stream and still-live slots as its first part. */
static bool rt_bulk_stage_matches(RtState *st, const RtBulkPending *p, uint64_t size, uint64_t ticket,
                                  uint64_t upto, bool into) {
    if (!p->active || p->ticket != ticket || p->into != into || p->b.size != size || upto < p->done ||
        (upto == p->done && upto != size) || (st->is_cuda && st->cu.stream != p->stream)) return false;
    for (size_t i = 0; i < p->b.count; ++i) {
        const RtBulkEntry *e = &p->b.entries[i];
        if (e->bytes && rt_lookup_handle_raw(st, e->handle) != e->slot) return false;
    }
    return true;
}

/* Begin a staged arena upload: validate and allocate exactly as the one-shot path does, then keep
 * the private descriptor snapshot for the continuation parts. */
static const char *rt_bulk_stage_begin(RtState *st, uint64_t size, uint64_t ticket, bool into) {
    RtBulkPending *p = &rt_bulk_pending;
    memset(p, 0, sizeof(*p));
    p->b.size = (size_t)size;
    uint8_t *buf = NULL;
    bool pinned = false;
    RtBulkStage *g = &rt_bulk_stage;
    if (st->is_cuda && !g->stage_event && st->cu.cuEventCreate(&g->stage_event, 2u) != CUDA_SUCCESS) {
        g->stage_event = NULL;
        return "ERR_UNSUPPORTED staged bulk upload needs a CUDA event";
    }
    const char *err = rt_bulk_input(st, RT_BULK_SHARED, ticket, 0, into, &p->b, &buf, &pinned, NULL);
    if (!err && st->is_cuda && !pinned) err = "ERR_UNSUPPORTED staged bulk upload needs a pinned arena";
    if (!err && !into) err = rt_bulk_alloc_slots(st, &p->b, &p->allocated);
    if (err) {
        rt_bulk_unwind(st, &p->b, p->allocated);
        return err;
    }
    if (into) rt_bulk_invalidate(st, &p->b);
    p->ticket = ticket;
    p->into = into;
    p->stream = st->cu.stream;
    p->done = 8u + p->b.count * RT_BULK_DESC;
    p->active = true;
    return NULL;
}

/* Finish a staged upload: join once and publish handles, or unwind like the one-shot path. */
static const char *rt_bulk_stage_finish(RtState *st, RtBulkPending *p) {
    p->active = false;
    if (!st->is_cuda || rt_cuda_sync(st) == CUDA_SUCCESS) return NULL;
    rt_bulk_unwind(st, &p->b, p->allocated);
    return "ERR_SESSION_POISONED staged bulk DMA sync failed";
}

/* Serve one staged part. Intermediate parts reply "OK <id>" right after enqueueing. */
static void rt_bulk_stage_part(RtState *st, int fd, uint64_t id, uint64_t size, uint64_t ticket,
                               uint64_t upto, bool into) {
    RtBulkPending *p = &rt_bulk_pending;
    const char *err = NULL;
    if (!rt_bulk_stage_matches(st, p, size, ticket, upto, into)) {
        rt_bulk_stage_abort(st);
        err = st->poisoned ? "ERR_SESSION_POISONED abandoned staged bulk update"
                           : rt_bulk_stage_begin(st, size, ticket, into);
    }
    if (!err) {
        CUresult rc = rt_bulk_stage_enqueue(st, p, rt_bulk_arena_in.base + RT_BULK_TICKET, (size_t)upto);
        if (rc != CUDA_SUCCESS) {
            rt_bulk_stage_abort(st);
            if (!rt_bulk_cuda_rejected(rc)) st->poisoned = true;
            err = st->poisoned ? "ERR_SESSION_POISONED staged bulk copy failed" : "ERR_CUDA staged bulk copy rejected";
        } else if (upto == size) {
            err = rt_bulk_stage_finish(st, p);
        }
    }
    if (err) rt_bulk_error(fd, id, err);
    else if (upto < size) send_ok(fd, id, NULL);
    else rt_bulk_reply_handles(st, fd, id, &p->b, p->allocated);
}

static const char RT_BULK_PIPE_NA[] = "-";

/* True when every non-empty tensor in the batch lives on the CUDA device. */
static bool rt_bulk_device_only(const RtState *st, const RtBulkBatch *b) {
    if (!st->is_cuda) return false;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (e->bytes && !(e->slot->is_cuda && e->slot->dev_ptr)) return false;
    }
    return true;
}

/* Double-buffered pinned H2D from an unregistered upload arena: copies piece k into staging half
 * (k & 1) once that half's previous DMA has finished, then enqueues H2D async on st->cu.stream. */
static const char *rt_bulk_ul_pipe(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool into) {
    RtBulkStage *g = &rt_bulk_stage;
    uint8_t *stage = rt_bulk_pin(st, 2u * RT_BULK_PIPE_CHUNK, true);
    for (unsigned i = 0; stage && i < 2u; ++i) {
        if (!g->pipe_ev[i] && st->cu.cuEventCreate(&g->pipe_ev[i], 2u) != CUDA_SUCCESS) g->pipe_ev[i] = NULL;
        if (!g->pipe_ev[i]) stage = NULL;
    }
    if (!stage) return RT_BULK_PIPE_NA;
    CUresult rc = CUDA_SUCCESS;
    unsigned k = 0;
    bool queued = false;
    for (size_t i = 0; i < b->count && rc == CUDA_SUCCESS; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        for (size_t off = 0; off < e->bytes && rc == CUDA_SUCCESS; off += RT_BULK_PIPE_CHUNK, ++k) {
            size_t n = e->bytes - off < RT_BULK_PIPE_CHUNK ? e->bytes - off : RT_BULK_PIPE_CHUNK;
            if (k >= 2u) rc = st->cu.cuEventSynchronize(g->pipe_ev[k & 1u]);
            if (rc != CUDA_SUCCESS) break;
            uint8_t *dst_h = stage + (size_t)(k & 1u) * RT_BULK_PIPE_CHUNK;
            memcpy(dst_h, buf + e->off + off, n);
            rc = st->cu.cuMemcpyHtoDAsync_v2(e->slot->dev_ptr + off, dst_h, n, st->cu.stream);
            if (rc == CUDA_SUCCESS) {
                queued = true;
                rc = st->cu.cuEventRecord(g->pipe_ev[k & 1u], st->cu.stream);
            }
        }
    }
    if (rc == CUDA_SUCCESS && k > 0u) rc = st->cu.cuEventSynchronize(g->pipe_ev[(k - 1u) & 1u]);
    if (rc == CUDA_SUCCESS) {
        if (k > 0u) st->cuda_syncs++;
        return NULL;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS || (into && queued) || !rt_bulk_cuda_rejected(rc)) st->poisoned = true;
    return st->poisoned ? "ERR_SESSION_POISONED bulk staged upload failed" : "ERR_CUDA bulk staged upload rejected";
}

/* Use the staged pipeline for a large device-only upload from an unregistered arena. */
static bool rt_bulk_ul_pipe_ok(const RtState *st, const RtBulkBatch *b) {
    return rt_bulk_device_only(st, b) && st->cu.cuMemcpyHtoDAsync_v2 && rt_bulk_stage.arena_pin != 3 &&
           b->size - (8u + b->count * RT_BULK_DESC) >= RT_BULK_PIPE_MIN;
}

/* Submit a large pinned H2D on the dedicated h2d_stream, fencing against st->cu.stream / d2h_stream
 * whenever any target slot may still be in use by in-flight compute or async D2H (zero WAR race),
 * while overlapping freely on idle double-buffered slots. Hands off to st->cu.stream via h2d_done_ev.
 * When defer_join is false, joins h2d_done_ev before returning; when true, returns *out_ev so the
 * caller can launch compute on st->cu.stream first and join h2d_done_ev before replying. */
static const char *rt_bulk_copy_h2d_overlap_ex(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool into,
                                               bool defer_join, CUevent *out_ev, uint64_t *out_wait_epoch) {
    if (out_ev) *out_ev = NULL;
    if (out_wait_epoch) *out_wait_epoch = 0;
    if (st->has_user_streams) return RT_BULK_PIPE_NA;
    CUstream h2d_s = NULL;
    CUevent h2d_ev = NULL, d2h_done_ev = NULL, comp_ev = NULL;
    if (!rt_streams_ensure_copy(st, &h2d_s, NULL, &h2d_ev, NULL, &d2h_done_ev, &comp_ev)) return RT_BULK_PIPE_NA;
    CUdeviceptr srcs[RT_BULK_COUNT], dsts[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT], n = 0;
    bool need_comp_wait = st->comp_any_slot_epoch > st->comp_completed_epoch;
    bool need_d2h_wait = false;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (!e->bytes) continue;
        if (e->slot->last_use_epoch > st->comp_completed_epoch) need_comp_wait = true;
        if (rt_bulk_stage.d2h_pending && !need_d2h_wait) {
            for (size_t j = 0; j < rt_bulk_stage.d2h_pending_count; ++j) {
                if (rt_bulk_stage.d2h_pending_handles[j] == e->handle) {
                    need_d2h_wait = true;
                    break;
                }
            }
        }
        srcs[n] = (CUdeviceptr)(uintptr_t)(buf + e->off);
        dsts[n] = e->slot->dev_ptr;
        sizes[n++] = e->bytes;
    }
    if (!n) return NULL;
    CUresult rc = CUDA_SUCCESS;
    uint64_t wait_epoch = 0;
    if (need_comp_wait) {
        wait_epoch = st->comp_epoch ? st->comp_epoch : 1u;
        rc = st->cu.cuEventRecord(comp_ev, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = rt_streams_wait_event(st, h2d_s, comp_ev);
    }
    if (rc == CUDA_SUCCESS && need_d2h_wait && d2h_done_ev) {
        rc = rt_streams_wait_event(st, h2d_s, d2h_done_ev);
    }
    bool queued = false;
    if (rc == CUDA_SUCCESS && n > 1u && rt_bulk_stage.copy_batch) {
        RtBulkCopyAttrs attr = {.order = 1};
        size_t first = 0;
        rc = rt_bulk_stage.copy_batch(dsts, srcs, sizes, n, &attr, &first, 1, h2d_s);
        if (rc == CUDA_SUCCESS) queued = true;
        else if (rt_bulk_cuda_rejected(rc)) {
            rt_bulk_stage.copy_batch = NULL;
            rc = CUDA_SUCCESS;
        } else {
            queued = true;
        }
    }
    if (rc == CUDA_SUCCESS && !queued) {
        for (size_t i = 0; i < n; ++i) {
            rc = st->cu.cuMemcpyHtoDAsync_v2(dsts[i], (const void *)(uintptr_t)srcs[i], sizes[i], h2d_s);
            if (rc != CUDA_SUCCESS) break;
            queued = true;
        }
    }
    if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(h2d_ev, h2d_s);
    if (rc == CUDA_SUCCESS) rc = rt_streams_wait_event(st, st->cu.stream, h2d_ev);
    if (rc == CUDA_SUCCESS) {
        if (defer_join) {
            if (need_comp_wait) st->comp_epoch = wait_epoch + 1u;
            if (out_ev) *out_ev = h2d_ev;
            if (out_wait_epoch) *out_wait_epoch = need_comp_wait ? wait_epoch : 0;
            return NULL;
        }
        rc = st->cu.cuEventSynchronize(h2d_ev);
        if (rc == CUDA_SUCCESS) {
            st->cuda_syncs++;
            if (need_comp_wait && wait_epoch > st->comp_completed_epoch) {
                st->comp_completed_epoch = wait_epoch;
                if (st->comp_epoch <= wait_epoch) st->comp_epoch = wait_epoch + 1u;
            }
            return NULL;
        }
    }
    if (st->cu.cuStreamSynchronize(h2d_s) != CUDA_SUCCESS || (into && queued) || !rt_bulk_cuda_rejected(rc))
        st->poisoned = true;
    return st->poisoned ? "ERR_SESSION_POISONED bulk overlap upload failed" : "ERR_CUDA bulk overlap upload rejected";
}

/* Synchronous wrapper for UPLOAD_MULTI_INTO_ARENA_OVERLAP. */
static const char *rt_bulk_copy_h2d_overlap(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool into) {
    return rt_bulk_copy_h2d_overlap_ex(st, b, buf, into, false, NULL, NULL);
}

/* Prepare all new slots before copying and unwind only slots this request actually allocated. */
static void rt_bulk_upload(RtState *st, int fd, uint64_t id, char **toks, int ntoks, bool into, bool overlap,
                           RtBulkLane lane) {
    uint64_t size = 0, ticket = 0, upto = 0, ulbuf_id = 0;
    const char *text = NULL;
    if (!rt_bulk_upload_args(lane, toks, ntoks, &size, &ticket, &upto, &ulbuf_id, &text)) {
        rt_bulk_stage_abort(st);
        rt_bulk_error(fd, id, "ERR_PARSE invalid bulk upload size or ticket");
        return;
    }
    /* The overlap lane has no staged parts: a frame declared written only up to <upto> must not publish. */
    if (overlap && upto < size) {
        rt_bulk_stage_abort(st);
        rt_bulk_error(fd, id, "ERR_PARSE overlap bulk upload takes no staged part");
        return;
    }
    if (!overlap && ulbuf_id == 0 && lane == RT_BULK_SHARED &&
        (upto < size || rt_bulk_stage_matches(st, &rt_bulk_pending, size, ticket, upto, into))) {
        rt_bulk_stage_part(st, fd, id, size, ticket, upto, into);
        return;
    }
    rt_bulk_stage_abort(st);
    if (st->poisoned) {
        rt_bulk_error(fd, id, "ERR_SESSION_POISONED abandoned staged bulk update");
        return;
    }
    RtBulkBatch b = {.size = (size_t)size};
    uint8_t *buf = NULL;
    bool pinned = false;
    uint64_t start = rt_bulk_now();
    const char *err = rt_bulk_input(st, lane, ticket, ulbuf_id, into, &b, &buf, &pinned, text);
    uint64_t parsed = rt_bulk_now();
    size_t allocated = 0;
    if (!err && !into) err = rt_bulk_alloc_slots(st, &b, &allocated);
    uint64_t slots = rt_bulk_now();
    if (!err) {
        if (into) rt_bulk_invalidate(st, &b);
        err = RT_BULK_PIPE_NA;
        if (lane == RT_BULK_SHARED && pinned && into && overlap && b.size > RT_BULK_INLINE &&
            rt_bulk_device_only(st, &b)) {
            err = rt_bulk_copy_h2d_overlap(st, &b, buf, into);
        } else if (lane == RT_BULK_SHARED && !pinned && rt_bulk_ul_pipe_ok(st, &b)) {
            err = rt_bulk_ul_pipe(st, &b, buf, into);
            pinned = err != RT_BULK_PIPE_NA;
        }
        if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, &b, buf, true, pinned, into);
    }
    uint64_t copied = rt_bulk_now();
    if (lane == RT_BULK_BLOB && !pinned) free(buf);
    if (err) {
        rt_bulk_unwind(st, &b, allocated);
        rt_bulk_error(fd, id, err);
        return;
    }
    rt_bulk_reply_handles(st, fd, id, &b, allocated);
    if (rt_bulk_profile) {
        RtBulkTiming *t = &rt_bulk_timing[0];
        t->calls++;
        t->pinned += pinned;
        t->prepare += parsed - start;
        t->slots += slots - parsed;
        t->copy += copied - slots;
        t->publish += rt_bulk_now() - copied;
    }
}

/* SHM binary frame 0x03 (see rt_shm.h): an in-place MLB1 update that sits in the shared request buffer,
 * so the client needs no septet encoding, file or extra syscall. Like the ring lane, only the descriptor
 * table is snapshotted and validated; payload bytes are copied straight to the targets (a racing peer can
 * change only its own payload). Writes "OK h1 .. hn\n" or "ERR 0 0 <code> <msg>\n"; *ok reports success. */
static uint32_t rt_bulk_shm_into(RtState *st, const uint8_t *frame, size_t size, uint8_t *resp, uint32_t cap,
                                 bool *ok) {
    *ok = false;
    rt_bulk_stage_abort(st);
    const char *err = NULL;
    RtBulkBatch b = {.size = size};
    if (st->is_inproc || st->is_metal) err = "ERR_UNSUPPORTED bulk RPC requires a CPU or CUDA daemon";
    else if (st->cu.is_capturing) err = "ERR_CAPTURE bulk I/O is not allowed during CUDA Graph capture";
    else if (st->poisoned) err = "ERR_SESSION_POISONED session is poisoned";
    else if (size < 8u || size > RT_BULK_INLINE) err = "ERR_INVALID_ARG binary bulk frame size";
    if (!err) {
        uint8_t head[RT_BULK_TABLE];
        memcpy(head, frame, 8u);
        uint32_t count = rt_device_le32(head + 4);
        size_t nhead = count <= RT_BULK_COUNT ? 8u + count * RT_BULK_DESC : 8u;
        if (nhead <= size && count <= RT_BULK_COUNT) memcpy(head + 8u, frame + 8u, nhead - 8u);
        err = rt_bulk_parse(st, head, size, true, &b);
    }
    if (!err) {
        rt_bulk_invalidate(st, &b);
        err = rt_bulk_copy(st, &b, (uint8_t *)(uintptr_t)frame, true, false, true);
    }
    char out[RT_BULK_COUNT * 21u + 128u];
    size_t len;
    if (err) {
        const char *sp = strchr(err, ' ');
        int n = sp ? snprintf(out, sizeof(out), "ERR 0 0 %.*s %s\n", (int)(sp - err), err, sp + 1)
                   : snprintf(out, sizeof(out), "ERR 0 0 ERR_INTERNAL invalid bulk error\n");
        len = n < 0 ? 0u : (size_t)n < sizeof(out) ? (size_t)n : sizeof(out) - 1u;
    } else {
        memcpy(out, "OK", 2u);
        len = 2u;
        for (size_t i = 0; i < b.count; ++i) {
            out[len++] = ' ';
            len += rt_fmt_u64(out + len, b.entries[i].handle);
        }
        out[len++] = '\n';
        *ok = true;
    }
    if (len > cap) len = cap;
    memcpy(resp, out, len);
    return (uint32_t)len;
}

/* Output prefetch for frame 0x03 with RT_SHM_BULK_INTO_READ: armed only while the RPC daemon's SHM loop
 * serves such a frame (never by the multi-session FFI library). A CUDA Graph replay then queues the D2H of
 * its first output into pinned staging before its own join; ready records the handle and byte count. */
static struct { bool armed; uint64_t h; size_t bytes; } rt_bulk_prefetch;

/* Arm or disarm the prefetch and forget any earlier one. */
static void rt_bulk_prefetch_arm(bool on) {
    rt_bulk_prefetch.armed = on;
    rt_bulk_prefetch.h = 0;
    rt_bulk_prefetch.bytes = 0;
}

/* Queue the D2H of a replay output on the current stream (the caller joins it). Best effort: when staging is
 * unavailable or the enqueue fails nothing is recorded and the append path downloads the tensor itself. */
static void rt_bulk_prefetch_output(RtState *st, CUdeviceptr src, size_t nbytes, uint64_t h) {
    if (!rt_bulk_prefetch.armed || !st->is_cuda || !src || nbytes == 0 || nbytes > RT_BULK_DL_INLINE || !st->cu.stream) return;
    rt_bulk_prefetch.armed = false;
    uint8_t *pin = rt_bulk_pin(st, nbytes, false);
    if (pin && st->cu.cuMemcpyDtoHAsync_v2(pin, src, nbytes, st->cu.stream) == CUDA_SUCCESS) {
        rt_bulk_prefetch.h = h;
        rt_bulk_prefetch.bytes = nbytes;
    }
}

/* Frame 0x03 with RT_SHM_BULK_INTO_READ: after the chained request replied "OK <id> <handle> ..." on one
 * line, append the raw bytes of that first output tensor (at most RT_BULK_DL_INLINE) to the same reply,
 * so a serving run needs no separate download round trip. The DMA lands in pinned staging when available.
 * On any failure the reply is left as the plain line and the client downloads the handle itself. */
static uint32_t rt_bulk_shm_append_output(RtState *st, uint8_t *resp, uint32_t n, uint32_t cap) {
    if (n > cap) return cap;
    if (n < 6u || memcmp(resp, "OK ", 3) != 0 || resp[n - 1u] != '\n' || st->poisoned || st->cu.is_capturing) return n;
    uint32_t i = 3u;
    while (i < n && resp[i] >= '0' && resp[i] <= '9') ++i;
    if (i == 3u || i >= n || resp[i] != ' ') return n;
    uint64_t h = 0;
    uint32_t d = ++i;
    while (i < n && resp[i] >= '0' && resp[i] <= '9' && h <= (UINT64_MAX - 9u) / 10u) h = h * 10u + (uint64_t)(resp[i++] - '0');
    if (i == d || i >= n || (resp[i] != ' ' && resp[i] != '\n')) return n;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || s->nbytes > RT_BULK_DL_INLINE || s->nbytes > (size_t)cap - n) return n;
    if (rt_bulk_prefetch.bytes && rt_bulk_prefetch.h == h && rt_bulk_prefetch.bytes == s->nbytes && rt_bulk_stage.ptr) {
        memcpy(resp + n, rt_bulk_stage.ptr, s->nbytes); /* joined by the replay that queued it */
        return n + (uint32_t)s->nbytes;
    }
    RtBulkBatch b = {.count = 1u, .size = s->nbytes};
    b.entries[0] = (RtBulkEntry){.slot = s, .handle = h, .numel = s->numel, .off = 0u, .bytes = s->nbytes, .dt = s->dtype};
    uint8_t *pin = rt_bulk_pin(st, s->nbytes ? s->nbytes : 1u, false);
    uint8_t *buf = pin ? pin : rt_bulk_text_buf;
    if (s->nbytes && rt_bulk_copy(st, &b, buf, false, pin != NULL, false)) return n;
    if (s->nbytes) memcpy(resp + n, buf, s->nbytes);
    return n + (uint32_t)s->nbytes;
}

/* Assemble the reply descriptor table for 1..RT_BULK_COUNT live handles before staging any output bytes. */
static const char *rt_bulk_describe_hs(RtState *st, const uint64_t *hs, size_t n, RtBulkBatch *b) {
    if (n == 0 || n > RT_BULK_COUNT) return "ERR_PARSE invalid bulk handle count";
    b->count = n;
    b->size = 8u + b->count * RT_BULK_DESC;
    for (size_t i = 0; i < b->count; ++i) {
        RtBulkEntry *e = &b->entries[i];
        e->handle = hs[i];
        RtSlot *s = e->slot = rt_lookup_handle_raw(st, e->handle);
        if (!s) return "ERR_STALE_HANDLE stale bulk download handle";
        e->dt = s->dtype;
        e->numel = s->numel;
        e->bytes = s->nbytes;
        if (!rt_bulk_extent(&b->size, e->bytes, &e->off, RT_BULK_CAP)) return "ERR_TOO_LARGE bulk download exceeds cap";
    }
    return NULL;
}

/* Assemble the reply descriptor table from live slots before staging any output bytes. */
static const char *rt_bulk_describe(RtState *st, char **toks, int ntoks, RtBulkBatch *b) {
    if (ntoks <= 0 || (unsigned)ntoks > RT_BULK_COUNT) return "ERR_PARSE invalid bulk handle count";
    b->count = (size_t)ntoks;
    b->size = 8u + b->count * RT_BULK_DESC;
    for (size_t i = 0; i < b->count; ++i) {
        RtBulkEntry *e = &b->entries[i];
        if (!rt_parse_u64(toks[i], &e->handle)) return "ERR_PARSE invalid bulk handle";
        RtSlot *s = e->slot = rt_lookup_handle_raw(st, e->handle);
        if (!s) return "ERR_STALE_HANDLE stale bulk download handle";
        e->dt = s->dtype;
        e->numel = s->numel;
        e->bytes = s->nbytes;
        if (!rt_bulk_extent(&b->size, e->bytes, &e->off, RT_BULK_CAP)) return "ERR_TOO_LARGE bulk download exceeds cap";
    }
    return NULL;
}

/* Emit portable LE metadata and clear only padding, not bytes that DMA overwrites. */
static void rt_bulk_metadata(const RtBulkBatch *b, uint8_t *buf) {
    rt_bulk_put32(buf, RT_BULK_MAGIC);
    rt_bulk_put32(buf + 4, (uint32_t)b->count);
    size_t end = 8u + b->count * RT_BULK_DESC;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        uint8_t *d = buf + 8u + i * RT_BULK_DESC;
        rt_bulk_put32(d, (uint32_t)e->dt);
        rt_bulk_put32(d + 4, 0);
        rt_bulk_put64(d + 8, (uint64_t)e->numel);
        rt_bulk_put32(d + 16, (uint32_t)e->off);
        rt_bulk_put32(d + 20, (uint32_t)e->bytes);
        rt_bulk_put64(d + 24, e->handle);
        memset(buf + end, 0, e->off - end);
        end = e->off + e->bytes;
    }
}

/* Never publish a partially written output. The single response file is bounded and reaped on shutdown. */
static bool rt_bulk_write_blob(RtState *st, const uint8_t *buf, size_t size) {
    (void)unlinkat(st->dir_fd, RT_BULK_OUTPUT, 0);
    int fd = openat(st->dir_fd, RT_BULK_OUTPUT, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return false;
    bool ok = rt_write_file_all(fd, buf, size);
    if (close(fd) != 0) ok = false;
    if (!ok) (void)unlinkat(st->dir_fd, RT_BULK_OUTPUT, 0);
    return ok;
}

/* Wait for staged piece k (half k & 1), then copy it to its place in the arena. */
static CUresult rt_bulk_pipe_drain(RtState *st, const uint8_t *stage, unsigned k, uint8_t *dst, size_t n) {
    CUresult rc = st->cu.cuEventSynchronize(rt_bulk_stage.pipe_ev[k & 1u]);
    if (rc == CUDA_SUCCESS) memcpy(dst, stage + (size_t)(k & 1u) * RT_BULK_PIPE_CHUNK, n);
    return rc;
}

/* Double-buffered pinned D2H into an unregistered arena: piece k is copied out while piece k + 1 is in
 * flight, and a half is refilled only after its previous piece was copied out. Returns NULL when done,
 * RT_BULK_PIPE_NA when staging is unavailable (nothing was enqueued), or a V1 error after joining. */
static const char *rt_bulk_dl_pipe(RtState *st, const RtBulkBatch *b, uint8_t *buf) {
    RtBulkStage *g = &rt_bulk_stage;
    uint8_t *stage = rt_bulk_pin(st, 2u * RT_BULK_PIPE_CHUNK, false);
    for (unsigned i = 0; stage && i < 2u; ++i) {
        if (!g->pipe_ev[i] && st->cu.cuEventCreate(&g->pipe_ev[i], 2u) != CUDA_SUCCESS) g->pipe_ev[i] = NULL;
        if (!g->pipe_ev[i]) stage = NULL;
    }
    if (!stage) return RT_BULK_PIPE_NA;
    CUresult rc = CUDA_SUCCESS;
    uint8_t *pend = NULL;
    size_t pend_n = 0;
    unsigned k = 0;
    for (size_t i = 0; i < b->count && rc == CUDA_SUCCESS; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        for (size_t off = 0; off < e->bytes && rc == CUDA_SUCCESS; off += RT_BULK_PIPE_CHUNK, ++k) {
            size_t n = e->bytes - off < RT_BULK_PIPE_CHUNK ? e->bytes - off : RT_BULK_PIPE_CHUNK;
            rc = st->cu.cuMemcpyDtoHAsync_v2(stage + (size_t)(k & 1u) * RT_BULK_PIPE_CHUNK, e->slot->dev_ptr + off, n,
                                             st->cu.stream);
            if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(g->pipe_ev[k & 1u], st->cu.stream);
            if (rc == CUDA_SUCCESS && pend) rc = rt_bulk_pipe_drain(st, stage, k - 1u, pend, pend_n);
            pend = buf + e->off + off;
            pend_n = n;
        }
    }
    if (rc == CUDA_SUCCESS && pend) rc = rt_bulk_pipe_drain(st, stage, k - 1u, pend, pend_n);
    if (rc == CUDA_SUCCESS) return NULL;
    /* Join before anyone may reuse the staging halves; a download never tears a tensor slot. */
    if (rt_cuda_sync(st) != CUDA_SUCCESS || !rt_bulk_cuda_rejected(rc)) st->poisoned = true;
    return st->poisoned ? "ERR_SESSION_POISONED bulk staged download failed" : "ERR_CUDA bulk staged download rejected";
}

/* Use the staged pipeline for a large device-only download into an unregistered arena. */
static bool rt_bulk_dl_pipe_ok(const RtState *st, const RtBulkBatch *b) {
    if (!st->is_cuda || !st->cu.cuMemcpyDtoHAsync_v2 || rt_bulk_stage.arena_pin == 3 ||
        b->size - (8u + b->count * RT_BULK_DESC) < RT_BULK_PIPE_MIN)
        return false;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (e->bytes && !(e->slot->is_cuda && e->slot->dev_ptr)) return false;
    }
    return true;
}

/* DMA into the arena, or publish a legacy blob only after all output copies have completed. */
static void rt_bulk_download(RtState *st, int fd, uint64_t id, char **toks, int ntoks, bool shared) {
    if (!rt_bulk_d2h_drain(st)) {
        rt_bulk_error(fd, id, "ERR_SESSION_POISONED pending async download failed");
        return;
    }
    if (shared) {
        rt_bulk_stage.d2h_pending_size = 0;
        rt_bulk_stage.d2h_pending_token = 0;
    }
    uint64_t start = rt_bulk_now();
    RtBulkBatch b;
    const char *err = rt_bulk_describe(st, toks, ntoks, &b);
    if (err) {
        rt_bulk_error(fd, id, err);
        return;
    }
    if (shared && !rt_bulk_arena_out.base) {
        rt_bulk_error(fd, id, "ERR_INVALID_ARG bulk arena is not reserved");
        return;
    }
    uint8_t *pin = shared ? NULL : rt_bulk_pin(st, b.size, false);
    bool pinned = shared ? rt_bulk_arena_pin(st, b.size, false) : pin != NULL;
    uint8_t *buf = shared ? rt_bulk_arena_out.base + RT_BULK_TICKET : (pin ? pin : malloc(b.size));
    if (!buf) {
        rt_bulk_error(fd, id, "ERR_OOM bulk host buffer allocation failed");
        return;
    }
    /* Retire every earlier view of the arena before any of its bytes change (see the header). */
    if (shared) rt_bulk_put64(rt_bulk_arena_out.base, ++rt_bulk_dl_seq);
    rt_bulk_metadata(&b, buf);
    uint64_t parsed = rt_bulk_now();
    err = RT_BULK_PIPE_NA;
    if (shared && !pinned && rt_bulk_dl_pipe_ok(st, &b)) {
        err = rt_bulk_dl_pipe(st, &b, buf);
        pinned = err != RT_BULK_PIPE_NA;
    }
    if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, &b, buf, false, pinned, false);
    uint64_t copied = rt_bulk_now();
    if (!err && !shared && !rt_bulk_write_blob(st, buf, b.size)) err = "ERR_IO writing bulk download blob failed";
    if (!shared && !pin) free(buf);
    if (err) rt_bulk_error(fd, id, err);
    else send_ok_u64(fd, id, b.size);
    if (rt_bulk_profile && !err) {
        RtBulkTiming *t = &rt_bulk_timing[1];
        t->calls++;
        t->pinned += pinned;
        t->prepare += parsed - start;
        t->copy += copied - parsed;
        t->publish += rt_bulk_now() - copied;
    }
}

/* Return a small frame in the SHM response itself ("OK <id> " frame "."), so the client needs no
 * file open or read; the sentinel keeps a trailing CR/LF payload byte intact. Larger frames take
 * the reserved arena path and reply with the frame size, exactly like DOWNLOAD_MULTI_ARENA. */
static void rt_bulk_download_inline(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    RtBulkBatch b;
    const char *err = st->shm_resp_capture ? rt_bulk_describe(st, toks, ntoks, &b)
                                           : "ERR_UNSUPPORTED inline bulk download needs the SHM ring";
    if (err) {
        rt_bulk_error(fd, id, err);
        return;
    }
    char head[32] = "OK ";
    size_t hn = 3u + rt_fmt_u64(head + 3, id);
    head[hn++] = ' ';
    if (b.size > RT_BULK_DL_INLINE || st->shm_resp_pos > (size_t)st->shm_resp_cap ||
        hn + b.size + 1u > (size_t)st->shm_resp_cap - st->shm_resp_pos) {
        rt_bulk_download(st, fd, id, toks, ntoks, true);
        return;
    }
    uint8_t *pin = rt_bulk_pin(st, b.size, false);
    uint8_t *buf = pin ? pin : rt_bulk_text_buf;
    rt_bulk_metadata(&b, buf);
    err = rt_bulk_copy(st, &b, buf, false, pin != NULL, false);
    if (!err && st->poisoned) err = "ERR_SESSION_POISONED bulk download failed";
    if (err) rt_bulk_error(fd, id, err);
    else if (send_all(fd, head, hn) && send_all(fd, (const char *)buf, b.size)) (void)send_all(fd, ".", 1);
}

/* Reset, enable or retrieve cumulative stage nanoseconds (up then down) for a warmed workload. */
static void rt_bulk_profile_rpc(int fd, uint64_t id, char **toks, int ntoks) {
    if (ntoks == 1 && strcmp(toks[0], "reset") == 0) {
        memset(rt_bulk_timing, 0, sizeof(rt_bulk_timing));
        rt_bulk_profile = true;
        send_ok(fd, id, NULL);
    } else if (ntoks == 0) {
        rt_bulk_profile = false;
        char reply[512];
        reply[0] = '\0';
        size_t off = 0;
        for (unsigned i = 0; i < 2u && off < sizeof(reply); ++i) {
            const RtBulkTiming *t = &rt_bulk_timing[i];
            int r = snprintf(reply + off, sizeof(reply) - off,
                "%s%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64,
                i ? " / " : "", t->calls, t->pinned, t->prepare, t->slots, t->copy, t->publish);
            if (r > 0) {
                size_t adv = (size_t)r;
                off += adv < sizeof(reply) - off ? adv : sizeof(reply) - off;
            }
        }
        send_ok(fd, id, reply);
    } else rt_bulk_error(fd, id, "ERR_PARSE expected UPLOAD_MULTI_PROFILE [reset]");
}

/* Reply "OK <id> <size> <token>" for DOWNLOAD_MULTI_ARENA_ASYNC / WAIT. */
static void rt_bulk_reply_pair(int fd, uint64_t id, uint64_t a, uint64_t b) {
    char payload[48];
    snprintf(payload, sizeof(payload), "%" PRIu64 " %" PRIu64, a, b);
    send_ok(fd, id, payload);
}

/* Enqueue an async D2H into the pinned output arena on d2h_stream after st->cu.stream completes
 * prior compute (via d2h_ready_ev), ordering st->cu.stream behind d2h_done_ev (zero host stall)
 * so later mutations never tear the in-flight snapshot. Replies "<size> <token>". */
static void rt_bulk_download_async(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    if (!rt_bulk_d2h_drain(st)) {
        rt_bulk_error(fd, id, "ERR_SESSION_POISONED pending async download failed");
        return;
    }
    rt_bulk_stage.d2h_pending_size = 0;
    rt_bulk_stage.d2h_pending_token = 0;
    RtBulkBatch b;
    const char *err = rt_bulk_describe(st, toks, ntoks, &b);
    if (err) {
        rt_bulk_error(fd, id, err);
        return;
    }
    if (!rt_bulk_arena_out.base) {
        rt_bulk_error(fd, id, "ERR_INVALID_ARG bulk arena is not reserved");
        return;
    }
    bool pinned = rt_bulk_arena_pin(st, b.size, false);
    uint8_t *buf = rt_bulk_arena_out.base + RT_BULK_TICKET;
    rt_bulk_put64(rt_bulk_arena_out.base, ++rt_bulk_dl_seq);
    rt_bulk_metadata(&b, buf);
    CUstream d2h_s = NULL;
    CUevent ready_ev = NULL, done_ev = NULL;
    if (pinned && !st->has_user_streams && rt_bulk_device_only(st, &b) &&
        rt_streams_ensure_copy(st, NULL, &d2h_s, NULL, &ready_ev, &done_ev, NULL)) {
        CUdeviceptr srcs[RT_BULK_COUNT], dsts[RT_BULK_COUNT];
        size_t sizes[RT_BULK_COUNT], n = 0;
        for (size_t i = 0; i < b.count; ++i) {
            const RtBulkEntry *e = &b.entries[i];
            if (!e->bytes) continue;
            srcs[n] = e->slot->dev_ptr;
            dsts[n] = (CUdeviceptr)(uintptr_t)(buf + e->off);
            sizes[n++] = e->bytes;
        }
        if (!n) {
            uint64_t tok = ++rt_bulk_stage.d2h_token_seq;
            rt_bulk_stage.d2h_pending = false;
            rt_bulk_stage.d2h_pending_size = b.size;
            rt_bulk_stage.d2h_pending_token = tok;
            rt_bulk_reply_pair(fd, id, b.size, tok);
            return;
        }
        uint64_t ready_epoch = st->comp_epoch ? st->comp_epoch : 1u;
        CUresult rc = st->cu.cuEventRecord(ready_ev, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = rt_streams_wait_event(st, d2h_s, ready_ev);
        bool queued = false;
        if (rc == CUDA_SUCCESS && n > 1u && rt_bulk_stage.copy_batch) {
            RtBulkCopyAttrs attr = {.order = 1};
            size_t first = 0;
            rc = rt_bulk_stage.copy_batch(dsts, srcs, sizes, n, &attr, &first, 1, d2h_s);
            if (rc == CUDA_SUCCESS) queued = true;
            else if (rt_bulk_cuda_rejected(rc)) {
                rt_bulk_stage.copy_batch = NULL;
                rc = CUDA_SUCCESS;
            } else {
                queued = true;
            }
        }
        if (rc == CUDA_SUCCESS && !queued) {
            for (size_t i = 0; i < n; ++i) {
                rc = st->cu.cuMemcpyDtoHAsync_v2((void *)(uintptr_t)dsts[i], srcs[i], sizes[i], d2h_s);
                if (rc != CUDA_SUCCESS) break;
                queued = true;
            }
        }
        if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(done_ev, d2h_s);
        if (rc == CUDA_SUCCESS) rc = rt_streams_wait_event(st, st->cu.stream, done_ev);
        if (rc == CUDA_SUCCESS) {
            uint64_t tok = ++rt_bulk_stage.d2h_token_seq;
            st->comp_epoch = ready_epoch + 1u;
            rt_bulk_stage.d2h_ready_epoch = ready_epoch;
            rt_bulk_stage.d2h_pending = true;
            rt_bulk_stage.d2h_pending_size = b.size;
            rt_bulk_stage.d2h_pending_token = tok;
            rt_bulk_stage.d2h_pending_count = b.count;
            for (size_t i = 0; i < b.count; ++i) rt_bulk_stage.d2h_pending_handles[i] = b.entries[i].handle;
            rt_bulk_reply_pair(fd, id, b.size, tok);
            return;
        }
        if (st->cu.cuStreamSynchronize(d2h_s) != CUDA_SUCCESS || !rt_bulk_cuda_rejected(rc)) st->poisoned = true;
        rt_bulk_error(fd, id, st->poisoned ? "ERR_SESSION_POISONED bulk async download failed"
                                           : "ERR_CUDA bulk async download rejected");
        return;
    }
    err = RT_BULK_PIPE_NA;
    if (!pinned && rt_bulk_dl_pipe_ok(st, &b)) {
        err = rt_bulk_dl_pipe(st, &b, buf);
        pinned = err != RT_BULK_PIPE_NA;
    }
    if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, &b, buf, false, pinned, false);
    if (err) {
        rt_bulk_error(fd, id, err);
    } else {
        uint64_t tok = ++rt_bulk_stage.d2h_token_seq;
        rt_bulk_stage.d2h_pending = false;
        rt_bulk_stage.d2h_pending_size = b.size;
        rt_bulk_stage.d2h_pending_token = tok;
        rt_bulk_reply_pair(fd, id, b.size, tok);
    }
}

/* Wait for the most recent DOWNLOAD_MULTI_ARENA_ASYNC to land in the output arena. */
static void rt_bulk_download_wait(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    uint64_t want_tok = 0;
    if (ntoks > 1 || (ntoks == 1 && (!rt_parse_u64(toks[0], &want_tok) || want_tok == 0))) {
        rt_bulk_error(fd, id, "ERR_PARSE expected DOWNLOAD_MULTI_ARENA_WAIT [token]");
        return;
    }
    if (ntoks == 1 && want_tok != rt_bulk_stage.d2h_pending_token) {
        rt_bulk_error(fd, id, "ERR_INVALID_ARG stale or mismatched async download wait token");
        return;
    }
    size_t sz = rt_bulk_stage.d2h_pending_size;
    uint64_t tok = rt_bulk_stage.d2h_pending_token;
    if (!rt_bulk_d2h_drain(st)) {
        rt_bulk_stage.d2h_pending_size = 0;
        rt_bulk_stage.d2h_pending_token = 0;
        rt_bulk_error(fd, id, "ERR_SESSION_POISONED bulk async download wait failed");
        return;
    }
    rt_bulk_stage.d2h_pending_size = 0;
    rt_bulk_stage.d2h_pending_token = 0;
    if (ntoks == 1) rt_bulk_reply_pair(fd, id, sz, tok);
    else send_ok_u64(fd, id, sz);
}

/* ---------------------------------------------------------------------------------------------
 * CR9-W3 fused single-roundtrip lanes: UL_RUN_DL (the BULK_RUN_UL_DL verb).
 *
 *   UL_RUN_DL sync <size> <ticket> @<ulbuf> <plan_id> <ni> <in_h...>
 *   UL_RUN_DL pipe <size> <ticket> @<ulbuf> <plan_id> <ni> <in_h...>
 *   UL_RUN_DL drain
 *
 * The UlBuf frame is an in-place MLB1 update (descriptor handles are the targets). sync enqueues the
 * pinned H2D, the plan (PLAN_RUN ASYNC, so a CUDA Graph replay never joins) and the pinned D2H of every
 * plan output into the download arena on st->cu.stream, then joins once. pipe is a three-stage pipeline:
 * it enqueues the D2H of the previous step's outputs on d2h_stream (behind that step's compute event),
 * uploads this step on h2d_stream when the frame is large (fenced exactly like
 * UPLOAD_MULTI_INTO_ARENA_OVERLAP) or in order on st->cu.stream, launches this step's plan, and joins
 * only the previous download, so H2D(i), compute(i) and D2H(i - 1) overlap and the reply goes out while
 * step i still runs. drain downloads the last pending step. Every reply is "<size> <stamp> <n> <h...>":
 * the frame size and stamp now in the download arena ("0 0 0" when a pipe step had no previous step),
 * then the output handles named by its descriptors. Outputs are released by the daemon once their bytes
 * are in the arena; pending pipeline outputs are daemon owned (epoch 0) and survive EPOCH_POP.
 * --------------------------------------------------------------------------------------------- */
typedef struct {
    bool active;      /* a pipe step's outputs await download */
    bool comp_recorded;
    size_t n;
    uint64_t hs[RT_BULK_COUNT];
    uint64_t epoch;   /* compute epoch closed right after that step's plan launch */
    CUevent comp_ev;  /* recorded on st->cu.stream after that step's plan */
    CUevent dl_ev;    /* recorded on d2h_stream after its download */
} RtBulkPipe;
static RtBulkPipe rt_bulk_pipe;

/* Release the outputs the pipeline still owns. Only called once no copy reads them any more. */
static void rt_bulk_pipe_release(RtState *st) {
    RtBulkPipe *q = &rt_bulk_pipe;
    for (size_t i = 0; i < q->n; ++i)
        if (rt_lookup_handle_raw(st, q->hs[i])) rt_free_slot_idx(st, rt_handle_slot(q->hs[i]));
    q->active = false;
    q->comp_recorded = false;
    q->n = 0;
}

/* Session teardown: the slot table is released separately; destroy the pipeline events if joined. */
static void rt_bulk_pipe_cleanup(RtState *st, bool drained) {
    RtBulkPipe *q = &rt_bulk_pipe;
    if (drained && st->is_cuda && st->cu.cuEventDestroy_v2) {
        if (q->comp_ev) (void)st->cu.cuEventDestroy_v2(q->comp_ev);
        if (q->dl_ev) (void)st->cu.cuEventDestroy_v2(q->dl_ev);
    }
    *q = (RtBulkPipe){0};
}

/* Enqueue every non-empty tensor of a device-only batch between pinned host memory and the device on one
 * stream, as one batched copy when available. *queued reports whether any copy may have started. */
static CUresult rt_bulk_dma_enqueue(RtState *st, const RtBulkBatch *b, uint8_t *buf, bool upload, CUstream s,
                                    bool *queued) {
    CUdeviceptr srcs[RT_BULK_COUNT], dsts[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT], n = 0;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (!e->bytes) continue;
        CUdeviceptr host = (CUdeviceptr)(uintptr_t)(buf + e->off);
        srcs[n] = upload ? host : e->slot->dev_ptr;
        dsts[n] = upload ? e->slot->dev_ptr : host;
        sizes[n++] = e->bytes;
    }
    *queued = false;
    if (n > 1u && rt_bulk_stage.copy_batch) {
        RtBulkCopyAttrs attr = {.order = 1};
        size_t first = 0;
        CUresult rc = rt_bulk_stage.copy_batch(dsts, srcs, sizes, n, &attr, &first, 1, s);
        if (rc == CUDA_SUCCESS || !rt_bulk_cuda_rejected(rc)) {
            *queued = true;
            return rc;
        }
        rt_bulk_stage.copy_batch = NULL;
    }
    for (size_t i = 0; i < n; ++i) {
        CUresult rc = upload ? st->cu.cuMemcpyHtoDAsync_v2(dsts[i], (const void *)(uintptr_t)srcs[i], sizes[i], s)
                             : st->cu.cuMemcpyDtoHAsync_v2((void *)(uintptr_t)dsts[i], srcs[i], sizes[i], s);
        if (rc != CUDA_SUCCESS) return rc;
        *queued = true;
    }
    return CUDA_SUCCESS;
}

/* Lazily create one pipeline event (disable timing, like every other handoff event). */
static bool rt_bulk_pipe_event(RtState *st, CUevent *ev) {
    if (!*ev && st->cu.cuEventCreate(ev, 2u) != CUDA_SUCCESS) *ev = NULL;
    return *ev != NULL;
}

/* Stamp the download arena (retiring every earlier view) and write the reply descriptor table. */
static uint8_t *rt_bulk_dl_begin(const RtBulkBatch *b) {
    rt_bulk_stage.d2h_pending_size = 0;
    rt_bulk_stage.d2h_pending_token = 0;
    uint8_t *buf = rt_bulk_arena_out.base + RT_BULK_TICKET;
    rt_bulk_put64(rt_bulk_arena_out.base, ++rt_bulk_dl_seq);
    rt_bulk_metadata(b, buf);
    return buf;
}

/* Download a batch into the arena and join (staged or pageable fallbacks for an unregistered arena). */
static const char *rt_bulk_dl_joined(RtState *st, RtBulkBatch *b, uint8_t *buf, bool pinned) {
    const char *err = RT_BULK_PIPE_NA;
    if (!pinned && rt_bulk_dl_pipe_ok(st, b)) err = rt_bulk_dl_pipe(st, b, buf);
    if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, b, buf, false, pinned, false);
    return err;
}

/* Pipe stage 3 for the previous step: enqueue its D2H on d2h_stream behind its compute event. Returns
 * NULL with *async set once queued (the caller joins q->dl_ev), or after a joined fallback download. */
static const char *rt_bulk_pipe_dl_start(RtState *st, RtBulkBatch *pb, bool *async) {
    RtBulkPipe *q = &rt_bulk_pipe;
    *async = false;
    const char *err = rt_bulk_describe_hs(st, q->hs, q->n, pb);
    /* Only a stale handle is rewritten; ERR_TOO_LARGE (outputs over the cap) and the rest pass through. */
    if (err && strncmp(err, "ERR_STALE_HANDLE", 16) == 0) return "ERR_STALE_HANDLE pipelined output was released";
    if (err) return err;
    bool pinned = rt_bulk_arena_pin(st, pb->size, false);
    uint8_t *buf = rt_bulk_dl_begin(pb);
    CUstream d2h_s = NULL;
    if (pinned && !st->has_user_streams && rt_bulk_device_only(st, pb) && q->comp_recorded &&
        rt_bulk_pipe_event(st, &q->dl_ev) && rt_streams_ensure_copy(st, NULL, &d2h_s, NULL, NULL, NULL, NULL)) {
        bool queued = false;
        CUresult rc = rt_streams_wait_event(st, d2h_s, q->comp_ev);
        if (rc == CUDA_SUCCESS) rc = rt_bulk_dma_enqueue(st, pb, buf, false, d2h_s, &queued);
        if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(q->dl_ev, d2h_s);
        if (rc == CUDA_SUCCESS) {
            *async = true;
            return NULL;
        }
        if (st->cu.cuStreamSynchronize(d2h_s) != CUDA_SUCCESS || queued || !rt_bulk_cuda_rejected(rc)) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED pipelined download failed";
        }
    }
    /* The joined fallback copies on the current stream; the step may have run on an earlier one. */
    if (st->is_cuda && q->comp_recorded) {
        if (st->cu.cuEventSynchronize(q->comp_ev) != CUDA_SUCCESS) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED pipelined compute join failed";
        }
        st->cuda_syncs++;
    }
    return rt_bulk_dl_joined(st, pb, buf, pinned);
}

/* Join the previous step's download (if queued), retire its compute epoch and release its outputs. */
static bool rt_bulk_pipe_dl_finish(RtState *st, bool async) {
    RtBulkPipe *q = &rt_bulk_pipe;
    bool ok = true;
    if (async) {
        ok = st->cu.cuEventSynchronize(q->dl_ev) == CUDA_SUCCESS;
        if (!ok) st->poisoned = true;
        else {
            st->cuda_syncs++;
            /* The download waited for the step's compute event, so everything it closed is complete. */
            if (!st->has_user_streams && q->epoch > st->comp_completed_epoch) st->comp_completed_epoch = q->epoch;
        }
    }
    if (ok) rt_bulk_pipe_release(st);
    return ok;
}

/* Copy this step's in-place upload. sync and small frames go in order on st->cu.stream (no join for a
 * registered UlBuf in sync mode: the final join covers it); a large pipe frame overlaps on h2d_stream
 * and defers its h2d_ev join until after the plan launch so compute starts with zero CPU wakeup lag. */
static const char *rt_bulk_fused_upload_ex(RtState *st, RtBulkBatch *b, uint8_t *buf, bool pinned, bool pipe,
                                           CUevent *h2d_ev, uint64_t *h2d_wait_epoch) {
    if (h2d_ev) *h2d_ev = NULL;
    if (h2d_wait_epoch) *h2d_wait_epoch = 0;
    const char *err = RT_BULK_PIPE_NA;
    bool dev = rt_bulk_device_only(st, b);
    if (pipe && pinned && dev && b->size > RT_BULK_INLINE) {
        err = rt_bulk_copy_h2d_overlap_ex(st, b, buf, true, h2d_ev != NULL, h2d_ev, h2d_wait_epoch);
    } else if (!pipe && pinned && dev && st->cu.stream) {
        bool queued = false;
        CUresult rc = rt_bulk_dma_enqueue(st, b, buf, true, st->cu.stream, &queued);
        if (rc == CUDA_SUCCESS) return NULL;
        if (queued || !rt_bulk_cuda_rejected(rc) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED fused bulk upload failed";
        }
    } else if (!pinned && rt_bulk_ul_pipe_ok(st, b)) {
        err = rt_bulk_ul_pipe(st, b, buf, true);
    }
    if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, b, buf, true, pinned, true);
    return err;
}

static const char *rt_bulk_fused_upload(RtState *st, RtBulkBatch *b, uint8_t *buf, bool pinned, bool pipe) {
    return rt_bulk_fused_upload_ex(st, b, buf, pinned, pipe, NULL, NULL);
}

/* Per-session non-aliasing scratch for fused bulk UL_RUN_DL handlers (owned by RtState.bulk_scratch). */
typedef struct {
    char *ptoks[RT_PLAN_MAX_IO + 16];
    RtSlot *in_slots[RT_PLAN_MAX_IO];
    RtBulkBatch b;
    RtBulkBatch ob;
    RtBulkBatch cg_ob;
} RtBulkScratch;

static inline RtBulkScratch *rt_bulk_ensure_scratch(RtState *st) {
    if (!st) return NULL;
    if (st->bulk_scratch) return (RtBulkScratch *)st->bulk_scratch;
    if (RT_SCRATCH_OOM_HIT(5)) return NULL;
    RtBulkScratch *bs = (RtBulkScratch *)malloc(sizeof(*bs));
    if (!bs) return NULL;
    st->bulk_scratch = bs;
    return bs;
}

/* Run the plan through PLAN_RUN ASYNC with the per-session result sink armed; on success *n_out
 * output handles are in ps->sink.hs. On failure code, msg and at describe the error (no reply was sent). */
static bool rt_bulk_fused_plan(RtState *st, uint64_t id, char **toks, int ntoks, const char **code,
                               const char **msg, int *at) {
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!bs || !ps) {
        *code = "ERR_OOM";
        *msg = "fused bulk scratch allocation failed";
        *at = 0;
        return false;
    }
    char **ptoks = bs->ptoks;
    char id_tok[24];
    int n = 0;
    (void)snprintf(id_tok, sizeof(id_tok), "%" PRIu64, id);
    ptoks[n++] = (char *)"V1";
    ptoks[n++] = id_tok;
    ptoks[n++] = (char *)"PLAN_RUN";
    for (int i = 0; i < ntoks; ++i) ptoks[n++] = toks[i];
    ptoks[n++] = (char *)"0";
    ptoks[n++] = (char *)"ASYNC";
    *at = 0;
    if (!rt_plan_check_mmap_allowed(st, ptoks, n)) {
        *code = "ERR_INVALID_ARG";
        *msg = RT_MMAP_OP_ERR;
        return false;
    }
    RtPlanSink *k = &ps->sink;
    memset(k, 0, sizeof(*k));
    k->active = true;
    handle_plan_run(st, -1, id, ptoks, n);
    k->active = false;
    if (k->failed || st->poisoned) {
        *code = k->failed ? k->code : "ERR_SESSION_POISONED";
        *msg = k->failed ? k->msg : "fused plan run failed";
        *at = k->failed_at;
        if (!k->failed) {
            for (int i = 0; i < k->n_out; ++i)
                if (rt_lookup_handle_raw(st, k->hs[i])) rt_free_slot_idx(st, rt_handle_slot(k->hs[i]));
        }
        return false;
    }
    if (k->n_out <= 0 || (unsigned)k->n_out > RT_BULK_COUNT) {
        for (int i = 0; i < k->n_out; ++i)
            if (rt_lookup_handle_raw(st, k->hs[i])) rt_free_slot_idx(st, rt_handle_slot(k->hs[i]));
        *code = "ERR_INVALID_ARG";
        *msg = "fused bulk run needs 1..256 plan outputs";
        return false;
    }
    return true;
}

/* Reply "<size> <stamp> <n> <h...>" for the frame now in the download arena. */
static void rt_bulk_fused_reply(int fd, uint64_t id, const RtBulkBatch *b) {
    char reply[RT_BULK_COUNT * 21u + 64u];
    size_t len = 0;
    if (!b) {
        memcpy(reply, "0 0 0", 6u);
    } else {
        len = (size_t)snprintf(reply, sizeof(reply), "%zu %" PRIu64 " %zu", b->size, rt_bulk_dl_seq, b->count);
        for (size_t i = 0; i < b->count; ++i) {
            reply[len++] = ' ';
            len += rt_fmt_u64(reply + len, b->entries[i].handle);
        }
        reply[len] = '\0';
    }
    send_ok(fd, id, reply);
}

/* The upload part of a fused request: snapshot and validate the UlBuf frame, refusing any target that a
 * pending pipelined download still reads (the pipeline owns those outputs). */
static const char *rt_bulk_fused_input(RtState *st, char **toks, RtBulkBatch *b, uint8_t **buf, bool *pinned) {
    uint64_t size = 0, ticket = 0, upto = 0, ulbuf_id = 0;
    const char *text = NULL;
    if (!rt_bulk_upload_args(RT_BULK_SHARED, toks, 3, &size, &ticket, &upto, &ulbuf_id, &text) || ulbuf_id == 0)
        return "ERR_PARSE fused bulk run expects <size> <ticket> @<ulbuf>";
    b->size = (size_t)size;
    const char *err = rt_bulk_input(st, RT_BULK_SHARED, ticket, ulbuf_id, true, b, buf, pinned, NULL);
    if (err) return err;
    const RtBulkPipe *q = &rt_bulk_pipe;
    for (size_t i = 0; q->active && i < b->count; ++i)
        for (size_t j = 0; j < q->n; ++j)
            if (b->entries[i].handle == q->hs[j]) return "ERR_INVALID_ARG upload target is a pending pipelined output";
    rt_bulk_invalidate(st, b);
    return NULL;
}

/* Report an error after making sure no copy still reads or writes host memory the client may reuse. */
static void rt_bulk_fused_fail(RtState *st, int fd, uint64_t id, int at, const char *code, const char *msg) {
    if (st->is_cuda && !st->poisoned && (rt_cuda_sync(st) != CUDA_SUCCESS || !rt_streams_sync_copy(st)))
        st->poisoned = true;
    send_err(fd, id, at, code, msg);
}

/* Split a "CODE message" bulk error for send_err. */
static void rt_bulk_fused_fail_str(RtState *st, int fd, uint64_t id, const char *err) {
    char code[64];
    const char *sp = strchr(err, ' ');
    size_t n = sp ? (size_t)(sp - err) : strlen(err);
    if (n >= sizeof(code)) n = sizeof(code) - 1u;
    memcpy(code, err, n);
    code[n] = '\0';
    rt_bulk_fused_fail(st, fd, id, 0, code, sp ? sp + 1 : "bulk error");
}

/* Enqueue D2H directly from explicit device pointers (e.g. pl->cg_out_bufs) into a pinned arena. */
static CUresult rt_bulk_dma_d2h_ptrs(RtState *st, const RtBulkBatch *b, const CUdeviceptr *src_ptrs,
                                     uint8_t *buf, CUstream s, bool *queued) {
    CUdeviceptr srcs[RT_BULK_COUNT], dsts[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT], n = 0;
    for (size_t i = 0; i < b->count; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        if (!e->bytes) continue;
        srcs[n] = src_ptrs[i];
        dsts[n] = (CUdeviceptr)(uintptr_t)(buf + e->off);
        sizes[n++] = e->bytes;
    }
    *queued = false;
    if (!n) return CUDA_SUCCESS;
    if (n > 1u && rt_bulk_stage.copy_batch) {
        RtBulkCopyAttrs attr = {.order = 1};
        size_t first = 0;
        CUresult rc = rt_bulk_stage.copy_batch(dsts, srcs, sizes, n, &attr, &first, 1, s);
        if (rc == CUDA_SUCCESS || !rt_bulk_cuda_rejected(rc)) {
            *queued = true;
            return rc;
        }
        rt_bulk_stage.copy_batch = NULL;
    }
    for (size_t i = 0; i < n; ++i) {
        CUresult rc = st->cu.cuMemcpyDtoHAsync_v2((void *)(uintptr_t)dsts[i], srcs[i], sizes[i], s);
        if (rc != CUDA_SUCCESS) return rc;
        *queued = true;
    }
    return CUDA_SUCCESS;
}

/* CR10-W4 direct zero-copy sync fast path: when the plan already has a matching live CUDA Graph,
 * enqueue H2D -> stage_inputs (0-op when bound) -> cuGraphLaunch -> D2H directly from pl->cg_out_bufs
 * into the pinned DlBuf on st->cu.stream and join once. Eliminates rt_alloc_slot, the D2D output copy
 * (e.g. 13.6 MB at TBE26 B=2048), rt_free_slot_idx, and PLAN_RUN token re-parsing. Returns false with
 * zero state mutation whenever any precondition misses, falling back to handle_plan_run cleanly. */
static bool rt_bulk_fused_sync_cg_direct(RtState *st, int fd, uint64_t id, RtBulkBatch *b, uint8_t *buf,
                                         bool pinned, char **ptoks, int nptoks) {
    RtBulkStage *g = &rt_bulk_stage;
    if (!g->direct_cg) {
        const char *e = getenv("ALIEN_ML_BULK_DIRECT_CG");
        g->direct_cg = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (g->direct_cg >= 2 || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !st->cu.stream ||
        !rt_plan_async_allowed(st) || !pinned || !rt_bulk_device_only(st, b) || nptoks < 2)
        return false;
    int plan_id = 0;
    uint64_t ni = 0;
    RtCompiledPlan *pl = NULL;
    if (!rt_parse_int(ptoks[0], &plan_id) || !(pl = rt_plan_lookup(st, plan_id))) return false;
    if (!rt_parse_u64(ptoks[1], &ni) || ni > RT_PLAN_MAX_IO || ni != (uint64_t)pl->n_inputs ||
        nptoks != 2 + (int)ni)
        return false;
    if (pl->has_paged_append || !pl->cgraph_enable || st->plan_cgraph_mode < 0 || pl->cg_disabled ||
        !pl->cg_captured || pl->cg_bind_pending || pl->cg_n_out <= 0 || (unsigned)pl->cg_n_out > RT_BULK_COUNT ||
        rt_plan_has_dirty_zero_once(pl))
        return false;
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    if (!bs) return false;
    RtSlot **in_slots = bs->in_slots;
    for (uint64_t i = 0; i < ni; ++i) {
        uint64_t h = 0;
        if (!rt_parse_u64(ptoks[2 + i], &h) || !(in_slots[i] = rt_lookup_handle_peek(st, h))) return false;
        if (!in_slots[i]->is_cuda || in_slots[i]->is_mmap) return false;
        if (pl->cg_in_bound[i] && in_slots[i]->dev_ptr != pl->cg_in_ptrs[i]) return false;
    }
    if (!rt_plan_cg_sig_match(st, pl, in_slots, (int)ni) || !rt_plan_ref_handles_live(st, pl) ||
        rt_plan_input_aliases_update(st, pl, in_slots, (int)ni))
        return false;
    RtBulkBatch *ob = &bs->cg_ob;
    CUdeviceptr src_ptrs[RT_BULK_COUNT];
    ob->count = (size_t)pl->cg_n_out;
    ob->size = 8u + ob->count * RT_BULK_DESC;
    for (size_t j = 0; j < ob->count; ++j) {
        RtBulkEntry *e = &ob->entries[j];
        /* Synthetic slot-0 handle: positive, distinct, and guaranteed ERR_STALE_HANDLE if passed back. */
        e->handle = ((uint64_t)(1u + j) << RT_HANDLE_SLOT_BITS);
        e->slot = NULL;
        e->dt = pl->cg_out_dtype[j];
        e->numel = pl->cg_out_numel[j];
        e->bytes = pl->cg_out_nbytes[j];
        src_ptrs[j] = e->bytes ? rt_plan_cg_out_src(pl, (int)j) : 0;
        if ((e->bytes && !src_ptrs[j]) || !rt_bulk_extent(&ob->size, e->bytes, &e->off, RT_BULK_CAP)) return false;
    }
    if (!rt_bulk_arena_pin(st, ob->size, false)) return false;

    /* Committed to the direct zero-copy path. Stamp input use epochs to match handle_plan_run. */
    uint64_t ep = st->comp_epoch ? st->comp_epoch : 1u;
    for (uint64_t i = 0; i < ni; ++i) in_slots[i]->last_use_epoch = ep;
    if (pl->cg_async_pending && !rt_plan_async_wait_stream(st, pl, st->cu.stream)) {
        rt_bulk_fused_fail(st, fd, id, 0, "ERR_SESSION_POISONED", "join of the plan's async replay failed");
        return true;
    }
    bool h2d_q = false;
    CUresult rc = rt_bulk_dma_enqueue(st, b, buf, true, st->cu.stream, &h2d_q);
    if (rc != CUDA_SUCCESS) {
        if (!h2d_q && rt_bulk_cuda_rejected(rc) && rt_cuda_sync(st) == CUDA_SUCCESS) return false;
        st->poisoned = true;
        rt_bulk_fused_fail(st, fd, id, 0, "ERR_SESSION_POISONED", "fused direct upload failed");
        return true;
    }
    bool staged = rt_plan_cg_stage_inputs(st, pl, in_slots);
    bool launched = staged && st->cu.cuGraphLaunch(pl->cg_exec, st->cu.stream) == CUDA_SUCCESS;
    uint8_t *dst = launched ? rt_bulk_dl_begin(ob) : NULL;
    bool d2h_q = false;
    CUresult drc = launched ? rt_bulk_dma_d2h_ptrs(st, ob, src_ptrs, dst, st->cu.stream, &d2h_q) : CUDA_SUCCESS;
    if (launched && drc == CUDA_SUCCESS && rt_cuda_sync(st) == CUDA_SUCCESS) {
        if (pl->cg_async_pending && pl->cg_async_stream == st->cu.stream) {
            pl->cg_async_pending = false;
            pl->cg_async_stream = NULL;
            pl->cg_async_ev_recorded = false;
        }
        pl->cg_replays++;
        rt_plan_cg_track_ptrs(pl, in_slots, (int)ni);
        rt_bulk_fused_reply(fd, id, ob);
        return true;
    }
    bool synced = rt_cuda_sync(st) == CUDA_SUCCESS;
    rt_plan_cg_destroy(st, pl);
    pl->cg_disabled = true;
    rt_plan_scratch_mark_dirty(pl);
    bool d2h_fatal = launched && (drc == CUDA_SUCCESS || d2h_q || !rt_bulk_cuda_rejected(drc));
    if (!synced || st->poisoned || (launched && pl->cg_mutates_ext) || d2h_fatal) {
        st->poisoned = true;
        rt_bulk_fused_fail(st, fd, id, pl->n_ops, "ERR_SESSION_POISONED",
                           "fused direct CUDA Graph replay or download failed");
        return true;
    }
    return false;
}

/* sync: H2D, plan and D2H all queued on st->cu.stream, one join, outputs released, one reply. */
static void rt_bulk_fused_sync(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    if (!bs) {
        rt_bulk_fused_fail(st, fd, id, 0, "ERR_OOM", "fused bulk scratch allocation failed");
        return;
    }
    RtBulkBatch *b = &bs->b, *ob = &bs->ob;
    uint8_t *buf = NULL;
    bool pinned = false;
    const char *err = rt_bulk_fused_input(st, toks, b, &buf, &pinned);
    if (err) {
        rt_bulk_fused_fail_str(st, fd, id, err);
        return;
    }
    if (rt_bulk_fused_sync_cg_direct(st, fd, id, b, buf, pinned, toks + 3, ntoks - 3)) return;
    err = rt_bulk_fused_upload(st, b, buf, pinned, false);
    if (err) {
        rt_bulk_fused_fail_str(st, fd, id, err);
        return;
    }
    const char *code = NULL, *msg = NULL;
    int at = 0;
    if (!rt_bulk_fused_plan(st, id, toks + 3, ntoks - 3, &code, &msg, &at)) {
        rt_bulk_fused_fail(st, fd, id, at, code, msg);
        return;
    }
    RtPlanSink *sink = &((RtPlanScratch *)st->plan_scratch)->sink;
    err = rt_bulk_describe_hs(st, sink->hs, (size_t)sink->n_out, ob);
    if (!err) {
        bool dpin = rt_bulk_arena_pin(st, ob->size, false);
        uint8_t *dst = rt_bulk_dl_begin(ob);
        bool queued = false, tried = dpin && rt_bulk_device_only(st, ob) && st->cu.stream;
        CUresult rc = tried ? rt_bulk_dma_enqueue(st, ob, dst, false, st->cu.stream, &queued) : CUDA_SUCCESS;
        if (tried && rc == CUDA_SUCCESS) err = rt_cuda_sync(st) == CUDA_SUCCESS ? NULL : "ERR_SESSION_POISONED fused bulk join failed";
        else if (tried && (queued || !rt_bulk_cuda_rejected(rc))) {
            st->poisoned = true;
            err = "ERR_SESSION_POISONED fused bulk download failed";
        } else err = rt_bulk_dl_joined(st, ob, dst, dpin);
    }
    for (int i = 0; i < sink->n_out; ++i)
        if (rt_lookup_handle_raw(st, sink->hs[i])) rt_free_slot_idx(st, rt_handle_slot(sink->hs[i]));
    if (err) rt_bulk_fused_fail_str(st, fd, id, err);
    else rt_bulk_fused_reply(fd, id, ob);
}

/* pipe / drain: D2H(previous) on d2h_stream || H2D(this) || compute(this); joins only the D2H (+ deferred H2D). */
static void rt_bulk_fused_pipe(RtState *st, int fd, uint64_t id, char **toks, int ntoks, bool drain) {
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    if (!bs) {
        rt_bulk_fused_fail(st, fd, id, 0, "ERR_OOM", "fused bulk scratch allocation failed");
        return;
    }
    RtBulkBatch *b = &bs->b, *pb = &bs->ob;
    RtBulkPipe *q = &rt_bulk_pipe;
    bool had_prev = q->active, dl_async = false;
    const char *err = NULL;
    uint8_t *buf = NULL;
    bool pinned = false;
    CUevent h2d_ev = NULL;
    uint64_t h2d_wait_epoch = 0;
    if (!drain) err = rt_bulk_fused_input(st, toks, b, &buf, &pinned);
    if (err) {
        rt_bulk_fused_fail_str(st, fd, id, err);
        return;
    }
    if (had_prev) err = rt_bulk_pipe_dl_start(st, pb, &dl_async);
    if (!err && !drain) err = rt_bulk_fused_upload_ex(st, b, buf, pinned, true, &h2d_ev, &h2d_wait_epoch);
    const char *code = NULL, *msg = NULL;
    int at = 0;
    bool ran = !err && !drain && rt_bulk_fused_plan(st, id, toks + 3, ntoks - 3, &code, &msg, &at);
    bool h2d_ok = true;
    if (h2d_ev) {
        h2d_ok = st->cu.cuEventSynchronize(h2d_ev) == CUDA_SUCCESS;
        if (!h2d_ok) st->poisoned = true;
        else {
            st->cuda_syncs++;
            if (h2d_wait_epoch > st->comp_completed_epoch) st->comp_completed_epoch = h2d_wait_epoch;
        }
    }
    bool joined = rt_bulk_pipe_dl_finish(st, dl_async);
    if (!err && !drain && !ran) err = "";
    if (!h2d_ok && !err) err = "ERR_SESSION_POISONED pipelined upload join failed";
    if (!joined && !err) err = "ERR_SESSION_POISONED pipelined download join failed";
    RtPlanSink *sink = ran ? &((RtPlanScratch *)st->plan_scratch)->sink : NULL;
    if (ran && !err) {
        q->n = (size_t)sink->n_out;
        for (size_t i = 0; i < q->n; ++i) {
            q->hs[i] = sink->hs[i];
            st->slots[rt_handle_slot(q->hs[i])].epoch = 0;
        }
        q->comp_recorded = st->is_cuda && rt_bulk_pipe_event(st, &q->comp_ev) &&
                           st->cu.cuEventRecord(q->comp_ev, st->cu.stream) == CUDA_SUCCESS;
        uint64_t ep = st->comp_epoch ? st->comp_epoch : 1u;
        q->epoch = ep;
        st->comp_epoch = ep + 1u;
        q->active = true;
    } else if (ran) {
        for (int i = 0; i < sink->n_out; ++i)
            if (rt_lookup_handle_raw(st, sink->hs[i])) rt_free_slot_idx(st, rt_handle_slot(sink->hs[i]));
    }
    if (err && err[0]) rt_bulk_fused_fail_str(st, fd, id, err);
    else if (err) rt_bulk_fused_fail(st, fd, id, at, code, msg);
    else rt_bulk_fused_reply(fd, id, had_prev ? pb : NULL);
}

/* Parse the fused verb's mode and fixed tokens, then serve it. */
static void rt_bulk_run_ul_dl(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    bool drain = ntoks == 1 && strcmp(toks[0], "drain") == 0;
    bool pipe = ntoks >= 1 && strcmp(toks[0], "pipe") == 0;
    bool sync = ntoks >= 1 && strcmp(toks[0], "sync") == 0;
    uint64_t ni = 0;
    if (!drain && (!(pipe || sync) || ntoks < 6 || !rt_parse_u64(toks[5], &ni) || ni > RT_PLAN_MAX_IO ||
                   ntoks != 6 + (int)ni)) {
        rt_bulk_error(fd, id, "ERR_PARSE expected UL_RUN_DL sync|pipe <size> <ticket> @<ulbuf> <plan> <ni> <in...> | drain");
        return;
    }
    if (!drain) {
        int plan_id = 0;
        RtCompiledPlan *pl = rt_parse_int(toks[4], &plan_id) ? rt_plan_lookup(st, plan_id) : NULL;
        /* Both the reply descriptor table and the pipe's pending handles are bulk-sized. */
        if (pl && (pl->n_outputs <= 0 || (unsigned)pl->n_outputs > RT_BULK_COUNT)) {
            rt_bulk_error(fd, id, "ERR_INVALID_ARG plan output count is outside the bulk protocol limits");
            return;
        }
    }
    if (!rt_bulk_arena_out.base) {
        rt_bulk_error(fd, id, "ERR_INVALID_ARG bulk arena is not reserved");
        return;
    }
    if (!rt_bulk_d2h_drain(st)) {
        rt_bulk_error(fd, id, "ERR_SESSION_POISONED pending async download failed");
        return;
    }
    if (sync) rt_bulk_fused_sync(st, fd, id, toks + 1, ntoks - 1);
    else rt_bulk_fused_pipe(st, fd, id, toks + 1, ntoks - 1, drain);
}

/* Slow-path verb dispatch: don't add parsing or allocation to unrelated V1 requests. */
RT_NOINLINE static bool rt_bulk_dispatch(RtState *st, int fd, uint64_t id, const char *verb, char *rest) {
    bool download = strcmp(verb, "DOWNLOAD_MULTI") == 0;
    bool dl_shared = strcmp(verb, "DOWNLOAD_MULTI_ARENA") == 0;
    bool dl_async = strcmp(verb, "DOWNLOAD_MULTI_ARENA_ASYNC") == 0;
    bool dl_wait = strcmp(verb, "DOWNLOAD_MULTI_ARENA_WAIT") == 0;
    bool dl_inline = strcmp(verb, "DOWNLOAD_MULTI_INLINE") == 0;
    bool reserve = strcmp(verb, "UPLOAD_MULTI_RESERVE") == 0;
    bool profile = strcmp(verb, "UPLOAD_MULTI_PROFILE") == 0;
    bool into = strcmp(verb, "UPLOAD_MULTI_INTO") == 0;
    bool fused = strcmp(verb, "UL_RUN_DL") == 0;
    bool overlap = false;
    RtBulkLane lane = RT_BULK_BLOB;
    if (strcmp(verb, "UPLOAD_MULTI_RING") == 0 || strcmp(verb, "UPLOAD_MULTI_INTO_RING") == 0) {
        into = strcmp(verb, "UPLOAD_MULTI_INTO_RING") == 0;
        lane = RT_BULK_RING;
    } else if (strcmp(verb, "UPLOAD_MULTI_ARENA") == 0 || strcmp(verb, "UPLOAD_MULTI_INTO_ARENA") == 0 ||
               strcmp(verb, "UPLOAD_MULTI_INTO_ARENA_OVERLAP") == 0) {
        into = strcmp(verb, "UPLOAD_MULTI_ARENA") != 0;
        overlap = strcmp(verb, "UPLOAD_MULTI_INTO_ARENA_OVERLAP") == 0;
        lane = RT_BULK_SHARED;
    } else if (strcmp(verb, "UPLOAD_MULTI_TEXT") == 0 || strcmp(verb, "UPLOAD_MULTI_INTO_TEXT") == 0) {
        into = strcmp(verb, "UPLOAD_MULTI_INTO_TEXT") == 0;
        lane = RT_BULK_TEXT;
    } else if (!download && !dl_shared && !dl_async && !dl_wait && !dl_inline && !reserve && !profile && !into &&
               !fused && strcmp(verb, "UPLOAD_MULTI") != 0) return false;
    if (st->is_inproc || st->is_metal) {
        send_err(fd, id, 0, "ERR_UNSUPPORTED", "bulk RPC requires a CPU or CUDA daemon");
    } else if (st->cu.is_capturing) {
        send_err(fd, id, 0, "ERR_CAPTURE", "bulk I/O is not allowed during CUDA Graph capture");
    } else {
        char *toks[RT_BULK_COUNT];
        int ntoks = split_ws(rest, toks, RT_BULK_COUNT);
        if (profile || reserve || download || dl_shared || dl_async || dl_wait || dl_inline || fused)
            rt_bulk_stage_abort(st);
        if (st->poisoned) send_err(fd, id, 0, "ERR_SESSION_POISONED", "abandoned staged bulk update");
        else if (profile) {
            rt_bulk_ulbuf_reap(st);
            rt_bulk_profile_rpc(fd, id, toks, ntoks);
        }
        else if (reserve) {
            uint64_t hint_cap = 0;
            bool hint_ok = ntoks == 1 || (ntoks == 2 && rt_parse_u64(toks[1], &hint_cap) && hint_cap <= RT_BULK_CAP);
            if (hint_ok && strcmp(toks[0], "ulbuf") == 0) {
                uint64_t uid = 0;
                if (!rt_bulk_ulbuf_open(st, &uid, (size_t)hint_cap))
                    rt_bulk_error(fd, id, "ERR_UNSUPPORTED bulk upload buffer unavailable");
                else send_ok_u64(fd, id, uid);
            } else if (!hint_ok || (strcmp(toks[0], "in") != 0 && strcmp(toks[0], "out") != 0))
                rt_bulk_error(fd, id, "ERR_PARSE expected UPLOAD_MULTI_RESERVE in|out|ulbuf [cap]");
            else if (!rt_bulk_arena_open(st, strcmp(toks[0], "in") == 0, (size_t)hint_cap))
                rt_bulk_error(fd, id, "ERR_UNSUPPORTED bulk arena unavailable");
            else send_ok(fd, id, NULL);
        } else if (fused) rt_bulk_run_ul_dl(st, fd, id, toks, ntoks);
        else if (dl_wait) rt_bulk_download_wait(st, fd, id, toks, ntoks);
        else if (dl_async) rt_bulk_download_async(st, fd, id, toks, ntoks);
        else if (dl_inline) rt_bulk_download_inline(st, fd, id, toks, ntoks);
        else if (download || dl_shared) rt_bulk_download(st, fd, id, toks, ntoks, dl_shared);
        else rt_bulk_upload(st, fd, id, toks, ntoks, into, overlap, lane);
    }
    return true;
}

#endif /* ALIEN_ML_RT_BULK_IO_H */
