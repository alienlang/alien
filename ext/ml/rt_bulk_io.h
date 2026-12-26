#ifndef ALIEN_ML_RT_BULK_IO_H
#define ALIEN_ML_RT_BULK_IO_H

/* SPSC bulk I/O. Snapshot shared descriptors before interpreting any bytes. The client
 * serializes publication, RPC and response consumption. For the wire contract and
 * slot/epoch planning see kernels/rt_st_bulkio_leaves.aln. Tiny device uploads can
 * return after enqueue on the session stream; user streams and large copies join.
 * Arena downloads stamp offset zero before writing; retire views at the next stamp.
 * Pipelined UL_RUN_DL overlaps the previous download with this upload and compute. */

#include <stddef.h>

#define RT_BULK_INPUT "bulk-in.bin"
#define RT_BULK_OUTPUT "bulk-out.bin"
#define RT_BULK_ARENA_IN "bulk-arena-in.bin"
#define RT_BULK_ARENA_OUT "bulk-arena-out.bin"
#define RT_BULK_INLINE (256u * 1024u)
#define RT_BULK_TICKET 8u
#define RT_BULK_DESC 32u
#define RT_BULK_CAP (64u * 1024u * 1024u)
#define RT_PIN_MIN (64u * 1024u)
#define RT_PIN_PORTABLE 1u
#define RT_BULK_TEXT_MAX (64u * 1024u)
#define RT_BULK_DL_INLINE (32u * 1024u)
#define RT_BULK_SCATTER_CHUNK 8192u
#define RT_BULK_PIPE_MIN (256u * 1024u)
#define RT_BULK_PIPE_CHUNK (512u * 1024u)
#define RT_BULK_SLOTS 8u
#define RT_BULK_ULBUF_MAX 32u
#define RT_BULK_ULBUF_PIN_MAX 8u
#define RT_BULK_HUGE_ALIGN (2u * 1024u * 1024u)
#define RT_BULK_PREALLOC_INIT (16u * 1024u * 1024u)
#define RT_BULK_ARENA_SIZE (RT_BULK_CAP + RT_BULK_HUGE_ALIGN)
#define RT_BULK_TABLE (8u + RT_BULK_COUNT * RT_BULK_DESC)
#define RT_BULK_PARAM_BYTES 4096u
#define RT_BULK_SCATTER_ROWS (RT_BULK_COUNT + RT_BULK_INLINE / RT_BULK_SCATTER_CHUNK)
#define RT_BULK_SCATTER_CAP (RT_BULK_INLINE + 16u * RT_BULK_SCATTER_ROWS + 7u)

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_bulk_io_ptx.h"
#endif

/* CUDA submission and the live MLB1 descriptor ABI. */
typedef struct {
    RtSlot *slot;
    CUdeviceptr dev_ptr;
    uint64_t handle;
    int64_t numel;
    size_t off, bytes;
    RtDtype dt;
    uint32_t flags; /* bit 0 = is_cuda */
} RtBulkEntry;

typedef struct {
    RtBulkEntry entries[RT_BULK_COUNT];
    uint32_t hash_scr[512];
    size_t count, size;
} RtBulkBatch;

/* The leaves address these records by offset. */
#define RT_AT(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtDtype) == 4 && sizeof(void *) == 8 && sizeof(size_t) == 8 && sizeof(CUdeviceptr) == 8 &&
                   sizeof(RtBulkEntry) == 56 && RT_AT(RtBulkEntry, dev_ptr, 8) && RT_AT(RtBulkEntry, handle, 16) &&
                   RT_AT(RtBulkEntry, numel, 24) && RT_AT(RtBulkEntry, off, 32) && RT_AT(RtBulkEntry, bytes, 40) &&
                   RT_AT(RtBulkEntry, dt, 48) && RT_AT(RtBulkEntry, flags, 52), "BioEntry layout");
_Static_assert(RT_AT(RtBulkBatch, hash_scr, 14336) && RT_AT(RtBulkBatch, count, 16384) &&
                   sizeof(RtBulkDmaLists) == 6168 && RT_AT(RtBulkDmaLists, srcs, 2048) &&
                   RT_AT(RtBulkDmaLists, sizes, 4096) && RT_AT(RtBulkDmaLists, count, 6144),
               "MLB1 scratch and BioDmaLists layout");
_Static_assert(RT_BULK_COUNT == 256u && RT_BULK_INLINE == 262144u && RT_BULK_DL_INLINE == 32768u &&
                   RT_BULK_CAP == 67108864u && RT_BULK_ULBUF_MAX == 32u && RT_BULK_SLOTS == 8u &&
                   RT_BULK_PIPE_CHUNK == 524288u && RT_PLAN_MAX_IO == 4096 && RT_AT(RtSlot, epoch, 16),
               "limits shared with the bulk leaves");

#ifndef ALIEN_ML_HAVE_W3A_LEAVES
#error "ext/ml/rt_bulk_io.h requires -DALIEN_ML_HAVE_W3A_LEAVES + rt_st_bulkio_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error "ext/ml/rt_bulk_io.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES and rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif
/* Typed Alien-S slices lower to adjacent address and byte-count arguments. */
#define BIO_IN const uint8_t *, int64_t
#define BIO_OUT uint8_t *, int64_t
#define BIO_LEAF extern __attribute__((visibility("hidden"))) int64_t
BIO_LEAF w8e_bio_ulbuf_op(BIO_OUT, BIO_OUT, BIO_OUT), w8e_bio_parse_args(BIO_IN, BIO_IN, BIO_OUT),
    w8e_bio_resolve_slots(BIO_OUT, BIO_IN, BIO_OUT, BIO_IN),
    w8e_bio_fmt_misc(int64_t, int64_t, int64_t, int64_t, int64_t, BIO_OUT),
    stio_cg(BIO_IN, BIO_IN, BIO_IN, BIO_IN, BIO_OUT),
    stio_overlap(BIO_IN, BIO_IN, int64_t, int64_t, int64_t, int64_t, BIO_IN, BIO_OUT, BIO_OUT),
    w8e_bio_state_op(BIO_OUT, BIO_OUT, BIO_OUT),
    stio_inputs(BIO_OUT, int64_t, BIO_IN, BIO_IN, BIO_IN, BIO_OUT, int64_t), stio_poison(int64_t, int64_t, int64_t),
    stio_dma(BIO_IN, BIO_OUT), stio_pipe(BIO_IN, BIO_IN, BIO_OUT), stio_part(BIO_IN, BIO_IN, BIO_OUT),
    stio_fd(BIO_OUT), stio_tail(int64_t, int64_t),
    stio_copy(BIO_IN, BIO_OUT, BIO_OUT, BIO_IN, BIO_OUT, BIO_OUT, BIO_OUT, BIO_OUT), stio_ticket(BIO_IN, int64_t, int64_t),
    stio_stamp(BIO_OUT, int64_t, BIO_IN), stio_new(BIO_IN, int64_t, BIO_OUT),
    stio_batch(BIO_IN, int64_t, BIO_IN, int64_t, int64_t, BIO_OUT), bio_as_parse_header(BIO_IN, int64_t),
    bio_as_emit_metadata(BIO_IN, BIO_OUT), bio_as_decode_septets(BIO_IN, BIO_OUT, int64_t),
    bio_as_device_only(BIO_IN), bio_as_build_dma_lists(BIO_IN, BIO_OUT, int64_t, int64_t),
    bio_as_arena_pin_cap(int64_t, int64_t), bio_as_pin_cap(int64_t, int64_t),
    bio_as_prealloc_target(int64_t, int64_t), stio_evict(BIO_IN, int64_t), bio_as_parse_ok_first_handle(BIO_IN),
    bio_as_fmt_handles_reply(BIO_IN, BIO_OUT, int64_t, int64_t),
    bio_as_fmt_fused_reply(BIO_IN, BIO_OUT, int64_t, int64_t), bio_as_fmt_profile(BIO_IN, BIO_OUT),
    bio_as_check_pipe_conflict(BIO_IN, BIO_IN, BIO_OUT), bio_as_stage_guard_flags(BIO_IN), bio_as_match_verb(BIO_IN),
    bio_as_match_subcmd(BIO_IN);
#undef BIO_IN
#undef BIO_OUT
#undef BIO_LEAF

#define BIO_READ(x) (const uint8_t *)&(x), sizeof(x)
#define BIO_WRITE(x) (uint8_t *)&(x), sizeof(x)
#define BIO_TEXT(s) (const uint8_t *)(s), (int64_t)strlen(s)
#define BIO_ENTRIES(b) (const uint8_t *)(b)->entries, (int64_t)((b)->count * sizeof(RtBulkEntry))

/* Daemon-single-threaded state (never used by multi-session FFI library) */
typedef struct {
    uint8_t *host;
    CUdeviceptr dev;
    CUevent ev;
    CUstream stream;
    uint64_t seq;
    bool busy;
} RtBulkSlotBuf;

typedef struct {
    void *ptr;
    size_t cap;
    CUresult (*alloc)(void **, size_t, unsigned int);
    CUresult (*release)(void *);
    RtBulkCopyFn copy_batch;
    CUresult (*reg)(void *, size_t, unsigned int);
    CUresult (*unreg)(void *);
    CUresult (*query)(CUevent);
    CUmodule scatter_mod;
    CUfunction scatter_fn, param_fn;
    CUevent stage_event;
    RtBulkSlotBuf ring[RT_BULK_SLOTS];
    unsigned next_slot;
    uint64_t seq, done_seq;
    CUstream done_stream;
    CUevent pipe_ev[2];
    int arena_pin, arena_prealloc, direct_cg;
    bool d2h_pending;
    size_t d2h_pending_size, d2h_pending_count;
    uint64_t d2h_pending_token, d2h_token_seq, d2h_ready_epoch;
    uint64_t d2h_pending_handles[RT_BULK_COUNT];
    bool ring_probed, ring_ok, probed;
} RtBulkStage;

_Static_assert(sizeof(RtBulkSlotBuf) == 48 && RT_AT(RtBulkSlotBuf, dev, 8) && RT_AT(RtBulkSlotBuf, ev, 16) &&
                   RT_AT(RtBulkSlotBuf, stream, 24) && RT_AT(RtBulkSlotBuf, seq, 32) &&
                   RT_AT(RtBulkSlotBuf, busy, 40) && RT_AT(RtBulkStage, copy_batch, 32) &&
                   RT_AT(RtBulkStage, query, 56) && RT_AT(RtBulkStage, scatter_fn, 72) &&
                   RT_AT(RtBulkStage, param_fn, 80) && RT_AT(RtBulkStage, ring, 96) &&
                   RT_AT(RtBulkStage, next_slot, 480) && RT_AT(RtBulkStage, seq, 488) &&
                   RT_AT(RtBulkStage, done_seq, 496) && RT_AT(RtBulkStage, done_stream, 504) &&
                   RT_AT(RtBulkStage, pipe_ev, 512),
               "RtBulkStage layout for the copy programs");

typedef struct {
    uint8_t *base;
    int fd;
    size_t registered, prealloc;
    uint64_t last_ticket;
} RtBulkArena;
typedef struct {
    RtBulkArena arena;
    uint64_t id, lru_tick;
    char name[40];
    bool active;
} RtBulkUlBuf;
_Static_assert(sizeof(RtBulkUlBuf) == 104 && RT_AT(RtBulkUlBuf, arena.registered, 16) && RT_AT(RtBulkUlBuf, id, 40) &&
                   RT_AT(RtBulkUlBuf, lru_tick, 48) && RT_AT(RtBulkUlBuf, name, 56) && RT_AT(RtBulkUlBuf, active, 96),
               "RtBulkUlBuf layout mismatch");
#undef RT_AT
typedef struct {
    RtBulkBatch b;
    uint64_t ticket;
    size_t done, allocated;
    CUstream stream;
    bool active, into, queued, event_recorded;
} RtBulkPending;
typedef struct {
    bool active, comp_recorded;
    size_t n;
    uint64_t hs[RT_BULK_COUNT], epoch;
    CUevent comp_ev, dl_ev;
} RtBulkPipe;

static RtBulkArena rt_bulk_arena_in = {.fd = -1}, rt_bulk_arena_out = {.fd = -1};
static RtBulkUlBuf rt_bulk_ulbufs[RT_BULK_ULBUF_MAX];
static uint64_t rt_bulk_ulbuf_seq, rt_bulk_ulbuf_lru, rt_bulk_ring_ticket, rt_bulk_dl_seq;
static RtBulkStage rt_bulk_stage;
static RtBulkPending rt_bulk_pending;
static RtBulkPipe rt_bulk_pipe;
static uint64_t rt_bulk_timing[2][6]; /* prepare, slots, copy, publish ns, calls, pinned calls for up and down */
static bool rt_bulk_profile;
static struct {
    bool armed;
    uint64_t h;
    size_t bytes;
} rt_bulk_prefetch;
_Alignas(64) static uint8_t rt_bulk_text_buf[RT_BULK_TEXT_MAX];
static const char RT_BULK_PIPE_NA[] = "-";

/* Shared policy after a failed device copy: poison unless it was rejected outright, joined and not torn. */
static const char *rt_bulk_dma_err(RtState *st, CUresult rc, bool torn, bool joined, const char *fail_msg,
                                   const char *rej_msg) {
    if (stio_poison(rc, torn, joined)) st->poisoned = true;
    return st->poisoned ? fail_msg : rej_msg;
}

static void rt_bulk_free_hs(RtState *st, const uint64_t *hs, size_t n) {
    for (size_t i = n; i > 0; --i)
        if (rt_lookup_handle_raw(st, hs[i - 1])) rt_free_slot_idx(st, rt_handle_slot(hs[i - 1]));
}

/* Add the four stage durations between t[0..4]. */
static void rt_bulk_prof_add(int idx, bool pinned, const uint64_t t[5]) {
    uint64_t io[8] = {1, (uint64_t)idx, pinned, t[0], t[1], t[2], t[3], t[4]};
    uint8_t z = 0;
    if (rt_bulk_profile) (void)w8e_bio_state_op(BIO_WRITE(rt_bulk_timing), &z, 0, BIO_WRITE(io));
}

static int64_t rt_bulk_pack_toks_parse(char **toks, int ntoks, int64_t kind, int64_t a, int64_t b,
                                       uint64_t *io, size_t io_bytes) {
    uint8_t flat[6144];
    W8eStSpan spans[256];
    int cap = ntoks < 256 ? ntoks : 256;
    size_t pos = rt_stio_pack(toks, cap, 24, flat, spans);
    io[0] = (uint64_t)kind;
    io[1] = (uint64_t)a;
    io[2] = (uint64_t)b;
    return w8e_bio_parse_args(flat, pos, (const uint8_t *)spans, (int64_t)cap * 8, (uint8_t *)io, io_bytes);
}

/* True when every non-empty tensor in the batch lives on the CUDA device. */
static bool rt_bulk_device_only(const RtState *st, const RtBulkBatch *b) {
    return st->is_cuda && bio_as_device_only(BIO_ENTRIES(b)) != 0;
}

/* Arena & CUDA resource lifecycle */
static void rt_bulk_arena_close(RtBulkArena *a, bool drained) {
    if (a->base && (!a->registered || (drained && rt_bulk_stage.unreg(a->base) == CUDA_SUCCESS)))
        (void)munmap(a->base, RT_BULK_ARENA_SIZE);
    if (a->fd >= 0) close(a->fd);
    *a = (RtBulkArena){.fd = -1};
}

static void rt_bulk_ulbuf_drop(RtBulkUlBuf *u, bool drained) {
    rt_bulk_arena_close(&u->arena, drained);
    *u = (RtBulkUlBuf){.arena = {.fd = -1}};
}

static bool rt_bulk_join_ev(RtState *st, CUevent ev, uint64_t ep, bool check_user_streams, bool bump_comp_epoch) {
    if (st->cu.cuEventSynchronize(ev) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    st->cuda_syncs++;
    if ((!check_user_streams || !st->has_user_streams) && ep > st->comp_completed_epoch) {
        st->comp_completed_epoch = ep;
        if (bump_comp_epoch && st->comp_epoch <= ep) st->comp_epoch = ep + 1u;
    }
    return true;
}

/* Lazily create one handoff event without timing. */
static bool rt_bulk_event(RtState *st, CUevent *ev) {
    if (!*ev && st->cu.cuEventCreate(ev, 2u) != CUDA_SUCCESS) *ev = NULL;
    return *ev != NULL;
}

/* Join every stream that may still use shared host memory. */
static bool rt_bulk_quiesce(RtState *st) {
    return rt_streams_sync_copy(st) && rt_cuda_sync(st) == CUDA_SUCCESS;
}

/* Drain an in-flight async D2H on d2h_stream before reusing the output arena or freeing slots. */
static bool rt_bulk_d2h_drain(RtState *st) {
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->d2h_pending) return !st->poisoned;
    p->d2h_pending = false;
    p->d2h_pending_count = 0;
    if (!st->is_cuda || st->poisoned) return !st->poisoned;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    return (ss && ss->d2h_done_ev) ? rt_bulk_join_ev(st, ss->d2h_done_ev, p->d2h_ready_epoch, true, false)
                                   : rt_streams_sync_copy(st);
}

/* Release after draining the active stream and while the CUDA driver/context are still live. */
static void rt_bulk_cleanup(RtState *st) {
    if (st->is_inproc) return;
    RtBulkStage *p = &rt_bulk_stage;
    bool can_cu = !st->is_cuda || (st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck);
    bool drained = can_cu && rt_bulk_d2h_drain(st);
    if (drained && st->is_cuda) drained = rt_bulk_quiesce(st);
    for (unsigned i = 0; drained && i < RT_BULK_SLOTS; ++i)
        drained = !p->ring[i].busy || st->cu.cuEventSynchronize(p->ring[i].ev) == CUDA_SUCCESS;
    if (drained && st->is_cuda && rt_bulk_pending.active && rt_bulk_pending.queued && rt_bulk_pending.event_recorded)
        drained = st->cu.cuEventSynchronize(p->stage_event) == CUDA_SUCCESS;
    memset(&rt_bulk_pending, 0, sizeof(rt_bulk_pending));
    if (drained) {
        if (p->ptr) (void)p->release(p->ptr);
        for (unsigned i = 0; i < RT_BULK_SLOTS; ++i) {
            if (p->ring[i].host) (void)p->release(p->ring[i].host);
            if (p->ring[i].dev) (void)st->cu.cuMemFree_v2(p->ring[i].dev);
            if (p->ring[i].ev) (void)st->cu.cuEventDestroy_v2(p->ring[i].ev);
        }
        if (p->scatter_mod) (void)st->cu.cuModuleUnload(p->scatter_mod);
        CUevent evs[5] = {p->stage_event, p->pipe_ev[0], p->pipe_ev[1], rt_bulk_pipe.comp_ev, rt_bulk_pipe.dl_ev};
        if (st->is_cuda && st->cu.cuEventDestroy_v2)
            for (int i = 0; i < 5; ++i) if (evs[i]) (void)st->cu.cuEventDestroy_v2(evs[i]);
    }
    rt_bulk_pipe = (RtBulkPipe){0};
    rt_bulk_arena_close(&rt_bulk_arena_in, drained);
    rt_bulk_arena_close(&rt_bulk_arena_out, drained);
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
        RtBulkUlBuf *u = &rt_bulk_ulbufs[i];
        if (!u->active) continue;
        if (st->dir_fd >= 0 && u->name[0]) (void)unlinkat(st->dir_fd, u->name, 0);
        rt_bulk_ulbuf_drop(u, drained);
    }
    rt_bulk_ulbuf_seq = rt_bulk_ulbuf_lru = rt_bulk_ring_ticket = 0;
    *p = (RtBulkStage){0};
    if (st->dir_fd >= 0) {
        static const char *const fns[4] = {RT_BULK_INPUT, RT_BULK_OUTPUT, RT_BULK_ARENA_IN, RT_BULK_ARENA_OUT};
        for (int i = 0; i < 4; ++i) (void)unlinkat(st->dir_fd, fns[i], 0);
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
    if (st->is_inproc || st->poisoned || !st->is_cuda || st->cu.is_capturing ||
        (upload ? !st->cu.cuMemcpyHtoDAsync_v2 : !st->cu.cuMemcpyDtoHAsync_v2))
        return NULL;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->alloc || !p->release) return NULL;
    int64_t cap_r = bio_as_pin_cap(want, p->cap);
    if (cap_r < 0) return NULL;
    if (cap_r == 0) return (uint8_t *)p->ptr;
    if (p->ptr && p->release(p->ptr) != CUDA_SUCCESS) return NULL;
    p->ptr = NULL;
    p->cap = 0;
    void *next = NULL;
    if (p->alloc(&next, (size_t)cap_r, RT_PIN_PORTABLE) != CUDA_SUCCESS || !next) return NULL;
    p->ptr = next;
    p->cap = (size_t)cap_r;
    return (uint8_t *)p->ptr;
}

#if defined(__linux__) && defined(SYS_fallocate) && defined(MFD_ALLOW_SEALING) && defined(F_ADD_SEALS)
/* Try 2 MiB tmpfs pages before the first 4 KiB fault or pwrite fragments the DMA mapping. */
static void rt_bulk_arena_prealloc(const RtState *st, RtBulkArena *a, size_t want) {
    if (!rt_bulk_stage.arena_prealloc) {
        const char *e = getenv("ALIEN_ML_BULK_PREALLOC");
        rt_bulk_stage.arena_prealloc = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (!st->is_cuda || a->fd < 0 || rt_bulk_stage.arena_prealloc != 1) return;
    int64_t tgt = bio_as_prealloc_target((int64_t)want, (int64_t)a->prealloc);
    if (tgt > 0 && syscall(SYS_fallocate, a->fd, 0, (off_t)a->prealloc, (off_t)((size_t)tgt - a->prealloc)) == 0)
        a->prealloc = (size_t)tgt;
}

static bool rt_bulk_memfd_open_sealed(RtState *st, const char *tag, const char *link_name, size_t hint_cap,
                                      RtBulkArena *out) {
    RtBulkArena a = {.fd = memfd_create(tag, MFD_CLOEXEC | MFD_ALLOW_SEALING)};
    char target[64];
    if (a.fd < 0) return false;
    snprintf(target, sizeof(target), "/proc/%ld/fd/%d", (long)getpid(), a.fd);
    if (fchmod(a.fd, 0600) == 0 && ftruncate(a.fd, RT_BULK_ARENA_SIZE) == 0) {
        rt_bulk_arena_prealloc(st, &a, hint_cap > 0 ? hint_cap + RT_BULK_TICKET : RT_BULK_PREALLOC_INIT);
        void *base = MAP_FAILED;
        if (fcntl(a.fd, F_ADD_SEALS, F_SEAL_SHRINK | F_SEAL_GROW | F_SEAL_SEAL) == 0)
            base = mmap(NULL, RT_BULK_ARENA_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, a.fd, 0);
        a.base = base == MAP_FAILED ? NULL : (uint8_t *)base;
#if defined(MADV_HUGEPAGE)
        if (a.base && st->is_cuda && rt_bulk_stage.arena_prealloc == 1)
            (void)madvise(base, RT_BULK_ARENA_SIZE, MADV_HUGEPAGE);
#endif
        if (a.base && symlinkat(target, st->dir_fd, link_name) == 0) {
            *out = a;
            return true;
        }
    }
    rt_bulk_arena_close(&a, false);
    return false;
}
#else
static void rt_bulk_arena_prealloc(const RtState *st, RtBulkArena *a, size_t want) { (void)st; (void)a; (void)want; }
static bool rt_bulk_memfd_open_sealed(RtState *st, const char *tag, const char *link_name, size_t hint_cap,
                                      RtBulkArena *out) {
    (void)st; (void)tag; (void)link_name; (void)hint_cap; (void)out;
    return false;
}
#endif

/* Seal after preallocation so the peer cannot resize the mapping. */
static bool rt_bulk_arena_open(RtState *st, bool upload, size_t hint_cap) {
    RtBulkArena *a = upload ? &rt_bulk_arena_in : &rt_bulk_arena_out;
    if (a->base) {
        if (hint_cap > 0) rt_bulk_arena_prealloc(st, a, hint_cap + RT_BULK_TICKET);
        return true;
    }
    return rt_bulk_memfd_open_sealed(st, "alien-ml-bulk", upload ? RT_BULK_ARENA_IN : RT_BULK_ARENA_OUT, hint_cap, a);
}

/* Reap unlinked arenas outside capture, when unregistering them is safe. */
static void rt_bulk_ulbuf_reap(RtState *st) {
    if (st->dir_fd < 0 || st->cu.is_capturing) return;
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
        RtBulkUlBuf *u = &rt_bulk_ulbufs[i];
        struct stat sb;
        if (!u->active || (fstatat(st->dir_fd, u->name, &sb, AT_SYMLINK_NOFOLLOW) == 0 || errno != ENOENT)) continue;
        rt_bulk_ulbuf_drop(u, !(u->arena.registered && st->is_cuda && !st->poisoned) || rt_bulk_quiesce(st));
    }
}

/* Allocate a fresh caller-owned sealed memfd for one UlBuf, completely isolated from other UlBufs. */
static bool rt_bulk_ulbuf_open(RtState *st, uint64_t *out_id, size_t hint_cap) {
    rt_bulk_ulbuf_reap(st);
    uint64_t uid = rt_bulk_ulbuf_seq + 1u;
    uint64_t uio[4] = {0, uid, 0, 0};
    char name[40];
    int64_t idx = w8e_bio_ulbuf_op(BIO_WRITE(rt_bulk_ulbufs), (uint8_t *)uio, 32, BIO_WRITE(name));
    if (idx < 0) return false;
    rt_bulk_ulbuf_seq = uid;
    RtBulkArena a = {.fd = -1};
    if (!rt_bulk_memfd_open_sealed(st, "alien-ml-ulbuf", name, hint_cap, &a)) return false;
    rt_bulk_ulbufs[idx] = (RtBulkUlBuf){.arena = a, .id = uid, .lru_tick = ++rt_bulk_ulbuf_lru, .active = true};
    memcpy(rt_bulk_ulbufs[idx].name, name, sizeof(name));
    *out_id = uid;
    return true;
}

/* Look up a live per-UlBuf arena by id and bump its LRU timestamp. */
static RtBulkUlBuf *rt_bulk_ulbuf_find(uint64_t id) {
    uint64_t uio[4] = {1, id, rt_bulk_ulbuf_lru + 1u, 0};
    uint8_t dummy = 0;
    int64_t idx = w8e_bio_ulbuf_op(BIO_WRITE(rt_bulk_ulbufs), (uint8_t *)uio, 32, &dummy, 0);
    if (idx < 0) return NULL;
    rt_bulk_ulbuf_lru++;
    return &rt_bulk_ulbufs[idx];
}

/* Register an arena with CUDA on demand, enforcing the bounded LRU pin limit across per-UlBuf arenas. */
static bool rt_bulk_arena_pin_one(RtState *st, RtBulkArena *a, size_t want, bool upload) {
    if (!st->is_cuda || (upload ? !st->cu.cuMemcpyHtoDAsync_v2 : !st->cu.cuMemcpyDtoHAsync_v2)) return false;
    int64_t cap_r = bio_as_arena_pin_cap(want, a->registered);
    if (cap_r == 0) return true;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->arena_pin) {
        const char *e = getenv("ALIEN_ML_BULK_PIN_ARENA");
        p->arena_pin = !e ? 1 : strcmp(e, "0") == 0 ? 2 : strcmp(e, "pageable") == 0 ? 3 : 1;
    }
    if (p->arena_pin >= 2 || !p->reg || !p->unreg) return false;
    int64_t old = a != &rt_bulk_arena_in && a != &rt_bulk_arena_out && !a->registered
                      ? stio_evict(BIO_READ(rt_bulk_ulbufs), (int64_t)((uintptr_t)a - (uintptr_t)rt_bulk_ulbufs)) : -1;
    if (old >= 0) {
        if (!rt_bulk_quiesce(st) || p->unreg(rt_bulk_ulbufs[old].arena.base) != CUDA_SUCCESS) return false;
        rt_bulk_ulbufs[old].arena.registered = 0;
    }
    rt_bulk_arena_prealloc(st, a, (size_t)cap_r);
    if (a->registered && p->unreg(a->base) != CUDA_SUCCESS) return false;
    a->registered = 0;
    if (p->reg(a->base, (size_t)cap_r, RT_PIN_PORTABLE) != CUDA_SUCCESS) return false;
    a->registered = (size_t)cap_r;
    return true;
}

/* Move a whole file or slot. Above RT_BULK_CAP a pinned window overlaps the second read with the first
 * upload, or the first write with the second download. */
static bool rt_cuda_fd_xfer(RtState *st, CUdeviceptr dev, size_t size, int fd, bool upload, bool *cuda_err) {
    /* Size the staging for the whole window before allocating it, so 16..64 MiB moves in one piece. */
    size_t window = size <= RT_BULK_CAP ? size : RT_IO_CHUNK_BYTES;
    uint8_t *pinned = window >= RT_PIN_MIN ? rt_bulk_pin(st, window, upload) : NULL;
    if (!upload && !pinned && rt_cuda_sync(st) != CUDA_SUCCESS) return false;
    if (!size) return true;
    if (!pinned && window > RT_IO_CHUNK_BYTES) window = RT_IO_CHUNK_BYTES;
    uint8_t *tmp = pinned ? pinned : (uint8_t *)malloc(window);
    if (!tmp) return false;
    CUevent first = NULL;
    bool pair = pinned && size > RT_BULK_CAP;
    if (pair && !upload && st->cu.cuEventCreate(&first, 2u) != CUDA_SUCCESS) pair = false;
    uint64_t m[40] = {[18] = (uintptr_t)st->cu.stream,
                      [21] = (upload ? 1u : 0u) | (pinned ? 2u : 0u) | (pair ? 4u : 0u), dev, size,
                      [26] = (uintptr_t)tmp, (uint64_t)fd, (uintptr_t)first, 0, window, RT_IO_CHUNK_BYTES / 2u};
    while (stio_fd(BIO_WRITE(m))) rt_io_step(st, m, NULL);
    if (pair && !upload) (void)st->cu.cuEventDestroy_v2(first);
    if (!pinned) free(tmp);
    if (cuda_err && m[33]) *cuda_err = true;
    return m[8] != 0;
}

static bool rt_cuda_upload_from_fd(RtState *st, CUdeviceptr dst, size_t size, int fd, bool *cuda_err) {
    return rt_cuda_fd_xfer(st, dst, size, fd, true, cuda_err);
}

static bool rt_cuda_download_to_fd(RtState *st, CUdeviceptr src, size_t size, int fd) {
    return rt_cuda_fd_xfer(st, src, size, fd, false, NULL);
}

/* Wire parsing & metadata wrappers (delegated to bio_as_*) */
static const char *rt_bulk_parse_err(int64_t r) {
    static const char *const tbl[] = {
        NULL, "ERR_PARSE invalid bulk header", "ERR_PARSE invalid bulk count",
        "ERR_PARSE truncated bulk descriptors", "ERR_INVALID_ARG invalid bulk dtype/reserved",
        "ERR_INVALID_ARG bulk numel overflow", "ERR_INVALID_ARG invalid bulk byte offset/length",
        "ERR_INVALID_ARG new upload has a target handle", "ERR_STALE_HANDLE stale bulk upload target",
        "ERR_INVALID_ARG invalid bulk upload target", "ERR_INVALID_ARG duplicate bulk upload target",
        "ERR_INVALID_ARG trailing bulk bytes"
    };
    int64_t k = -r;
    return (k >= 1 && (size_t)k < sizeof(tbl) / sizeof(tbl[0])) ? tbl[k] : "ERR_PARSE invalid bulk header";
}

/* Validate the entire private snapshot before allocating or mutating anything. */
static const char *rt_bulk_parse(RtState *st, const uint8_t *head, size_t head_len, size_t size, bool into,
                                 RtBulkBatch *b) {
    int64_t r = into ? stio_batch(BIO_READ(st->slots), (uintptr_t)st->slots, head, head_len, size, 1,
                                  (uint8_t *)b, offsetof(RtBulkBatch, count))
                     : stio_new(head, head_len, size, BIO_WRITE(b->entries));
    if (r < 0) return rt_bulk_parse_err(r);
    b->count = (size_t)r;
    return NULL;
}

static const char *rt_bulk_snap_parse(RtState *st, const uint8_t *frame, size_t size, bool into, RtBulkBatch *b) {
    uint8_t head[RT_BULK_TABLE];
    if (size < 8) return rt_bulk_parse_err(-1);
    memcpy(head, frame, 8u);
    int64_t count = bio_as_parse_header(head, 8, (int64_t)size);
    size_t nhead = 8u + (count > 0 ? (size_t)count * RT_BULK_DESC : 0u);
    memcpy(head + 8u, frame + 8u, nhead - 8u);
    return rt_bulk_parse(st, head, nhead, size, into, b);
}

/* Return "CODE message" via the common V1 response path (including CUDA capture abort and poisoning). */
static void rt_bulk_error(int fd, uint64_t id, int at, const char *reason) {
    char code[48];
    const char *msg = strchr(reason, ' ');
    if (msg) snprintf(code, sizeof(code), "%.*s", (int)(msg - reason), reason);
    send_err(fd, id, at, msg && msg > reason ? code : "ERR_INTERNAL", msg ? msg + 1 : "invalid bulk error");
}

/* Submit lists on cs between optional fences. *queued means a copy may have started. */
static CUresult rt_bulk_stream_dma(RtState *st, CUstream cs, CUevent pre_rec, CUevent pre_wait, CUevent pre_wait2,
                                   RtBulkDmaLists *dl, bool upload, CUevent post_rec, bool wait_comp, bool *queued) {
    uint64_t cur = (uintptr_t)st->cu.stream;
    uint64_t m[40] = {[10] = (uintptr_t)rt_bulk_stage.copy_batch, upload, (uintptr_t)cs, (uintptr_t)pre_rec,
                      (uintptr_t)pre_wait, (uintptr_t)pre_wait2, (uintptr_t)post_rec, wait_comp ? cur : 0, cur,
                      (uintptr_t)dl};
    while (stio_dma(BIO_READ(*dl), BIO_WRITE(m))) rt_io_step(st, m, dl);
    if (!m[10]) rt_bulk_stage.copy_batch = NULL;
    *queued = m[9] != 0;
    return (CUresult)m[8];
}

/* Submit a pinned device-only batch on one stream. *queued means a copy may have started. */
static CUresult rt_bulk_dma_enqueue(RtState *st, const RtBulkBatch *b, uint8_t *buf, bool upload, CUstream s,
                                    bool *queued) {
    RtBulkDmaLists dl;
    if (bio_as_build_dma_lists(BIO_ENTRIES(b), BIO_WRITE(dl), (uintptr_t)buf, upload ? 1 : 0) < 0) return (CUresult)1;
    return rt_bulk_stream_dma(st, s, NULL, NULL, NULL, &dl, upload, NULL, false, queued);
}

/* Allocate staging, events and scatter code once. Cleanup owns partial allocations. */
static bool rt_bulk_ring_prepare(RtState *st) {
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (p->ring_probed) return p->ring_ok;
    p->ring_probed = true;
    if (!p->alloc || !p->release || !st->cu.cuMemcpyHtoDAsync_v2 || !st->cu.stream) return false;
    for (unsigned i = 0; i < RT_BULK_SLOTS; ++i) {
        void *host = NULL;
        CUdeviceptr dev = 0;
        if (p->alloc(&host, RT_BULK_SCATTER_CAP, RT_PIN_PORTABLE) != CUDA_SUCCESS || !host) return false;
        p->ring[i].host = (uint8_t *)host;
        if (st->cu.cuMemAlloc_v2(&dev, RT_BULK_SCATTER_CAP) != CUDA_SUCCESS) return false;
        p->ring[i].dev = dev;
        if (!rt_bulk_event(st, &p->ring[i].ev)) return false;
    }
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
    CUfunction fn = NULL, pfn = NULL;
    if (st->cu.cuModuleLoadDataEx(&p->scatter_mod, RT_BULK_SCATTER_PTX, 0, NULL, NULL) == CUDA_SUCCESS) {
        if (st->cu.cuModuleGetFunction(&fn, p->scatter_mod, "alien_bulk_scatter") == CUDA_SUCCESS) p->scatter_fn = fn;
        if (st->cu.cuModuleGetFunction(&pfn, p->scatter_mod, "alien_bulk_param_scatter") == CUDA_SUCCESS)
            p->param_fn = pfn;
    }
#endif
    p->ring_ok = true;
    return true;
}

/* Copy a batch between live slots and host memory, joined unless it is a small device upload.
 * Failed in-place writes poison the session. */
static const char *rt_bulk_copy(RtState *st, RtBulkBatch *b, uint8_t *buf, bool upload, bool pinned, bool into) {
    static const char *const errs[] = {NULL, "ERR_SESSION_POISONED bulk small upload join failed",
        "ERR_SESSION_POISONED bulk small upload failed", "ERR_SESSION_POISONED bulk batch copy failed",
        "ERR_SESSION_POISONED bulk pre-copy sync failed", "ERR_IO bulk mmap read failed",
        "ERR_SESSION_POISONED bulk DMA sync failed", "ERR_SESSION_POISONED bulk copy failed",
        "ERR_CUDA bulk copy rejected", "ERR_INTERNAL invalid bulk batch"};
    RtBulkStage *p = &rt_bulk_stage;
    bool dev = rt_bulk_device_only(st, b);
    bool ring = dev && upload && b->size <= RT_BULK_INLINE && st->cu.stream && rt_bulk_ring_prepare(st);
    RtBulkDmaLists dl;
    uint64_t pblk[514];
    uint8_t *host = ring ? p->ring[p->next_slot].host : (uint8_t *)pblk;
    uint64_t flags = (upload ? 1u : 0u) | (pinned ? 2u : 0u) | (into ? 4u : 0u) | (st->has_user_streams ? 8u : 0u) |
                     (ring ? 16u : 0u) | (st->is_cuda ? 32u : 0u) | (dev ? 64u : 0u) | (st->poisoned ? 128u : 0u);
    uint64_t m[40] = {[18] = (uintptr_t)st->cu.stream, (uintptr_t)&dl, [21] = flags, (uintptr_t)buf,
                      (uintptr_t)st->slots, [26] = st->comp_epoch, (uintptr_t)(m + 28), [38] = (uintptr_t)pblk};
    while (stio_copy(BIO_ENTRIES(b), BIO_WRITE(*p), BIO_WRITE(st->slots), buf, b->size, host,
                     ring ? RT_BULK_SCATTER_CAP : 0, BIO_WRITE(dl), BIO_WRITE(pblk), BIO_WRITE(m)))
        rt_io_step(st, m, &dl);
    if (m[35]) st->poisoned = true;
    return errs[m[34]];
}

/* Input acquisition, slot allocation, staged & pipelined upload */
typedef enum { RT_BULK_BLOB = 0, RT_BULK_RING = 1, RT_BULK_SHARED = 2, RT_BULK_TEXT = 3 } RtBulkLane;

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

/* Read a claimed blob. The descriptors must validate before anything is allocated or pinned. */
static const char *rt_bulk_input_blob(RtState *st, bool into, RtBulkBatch *b, uint8_t **buf, bool *pinned) {
    uint8_t head[RT_BULK_TABLE];
    int fd = rt_bulk_claim(st, b->size);
    if (fd < 0) return "ERR_IO missing, truncated or invalid bulk upload blob";
    bool ok = rt_read_fd_exact(fd, head, 8u);
    int64_t count = ok ? bio_as_parse_header(head, 8, (int64_t)b->size) : 0;
    size_t nhead = 8u + (count > 0 ? (size_t)count * RT_BULK_DESC : 0u);
    ok = ok && rt_read_fd_exact(fd, head + 8u, nhead - 8u);
    const char *err = ok ? rt_bulk_parse(st, head, nhead, b->size, into, b) : "ERR_IO truncated bulk upload metadata";
    if (!err) {
        uint8_t *pin = rt_bulk_pin(st, b->size, true);
        *pinned = pin != NULL;
        *buf = pin ? pin : (uint8_t *)malloc(b->size);
        if (!*buf) err = "ERR_OOM bulk host buffer allocation failed";
        else {
            memcpy(*buf, head, nhead);
            if (!rt_read_fd_exact(fd, *buf + nhead, b->size - nhead)) err = "ERR_IO truncated bulk upload";
        }
    }
    close(fd);
    return err;
}

/* Snapshot and validate the descriptors of a frame on any lane, then pin the memory it arrived in. */
static const char *rt_bulk_input(RtState *st, RtBulkLane lane, uint64_t ticket, uint64_t ulbuf_id, bool into,
                                 RtBulkBatch *b, uint8_t **buf, bool *pinned, const char *text) {
    if (lane == RT_BULK_BLOB) return rt_bulk_input_blob(st, into, b, buf, pinned);
    if (lane == RT_BULK_TEXT) {
        if (b->size > RT_BULK_TEXT_MAX) return "ERR_INVALID_ARG bulk text frame exceeds 64 KiB";
        *buf = rt_bulk_text_buf;
        if (bio_as_decode_septets(BIO_TEXT(text), BIO_WRITE(rt_bulk_text_buf), (int64_t)b->size) < 0)
            return "ERR_PARSE invalid bulk text frame";
        return rt_bulk_parse(st, *buf, b->size, b->size, into, b);
    }
    RtBulkUlBuf *ub = ulbuf_id ? rt_bulk_ulbuf_find(ulbuf_id) : NULL;
    RtBulkArena *a = ub ? &ub->arena : &rt_bulk_arena_in;
    uint8_t *base = a->base;
    uint64_t *last = &a->last_ticket;
    if (ulbuf_id && !ub) return "ERR_INVALID_ARG unknown or released upload buffer";
    if (lane == RT_BULK_RING) {
        int64_t tail = st->shm_active ? stio_tail((int64_t)b->size, (int64_t)st->shm_req_cap) : -1;
        if (tail < 0) return "ERR_INVALID_ARG bulk frame does not fit in the SHM request tail";
        base = (uint8_t *)st->shm_base + st->shm_req_off + (size_t)tail;
        last = &rt_bulk_ring_ticket;
    }
    if (!base) return "ERR_INVALID_ARG bulk arena is not reserved";
    if (!stio_ticket(base, RT_BULK_TICKET, (int64_t)ticket, (int64_t)*last))
        return "ERR_INVALID_ARG stale bulk upload ticket";
    *last = ticket;
    *buf = base + RT_BULK_TICKET;
    const char *err = rt_bulk_snap_parse(st, *buf, b->size, into, b);
    if (!err && lane == RT_BULK_SHARED) *pinned = rt_bulk_arena_pin_one(st, a, b->size, true);
    return err;
}

/* Overwriting a CPU pack or its source invalidates cached values, not caller-owned handles. */
static void rt_bulk_invalidate(RtState *st, const RtBulkBatch *b) {
    ht_dense_invalidate(st);
    if (st->is_cuda || !atomic_load_explicit(&rt_wpack_live, memory_order_relaxed)) return;
    pthread_mutex_lock(&rt_wpack_mu);
    int64_t retired = 0;
    for (size_t j = 0; j < b->count; ++j) {
        const RtBulkEntry *e = &b->entries[j];
        RtWPackEnt req = { st, 0, e->handle, 0, 0, NULL, e->slot->host_ptr, 0, 0, 0, 0 };
        retired += gemm_as_wpack_invalidate(BIO_WRITE(rt_wpack_reg), BIO_READ(req));
    }
    if (retired > 0) atomic_fetch_sub_explicit(&rt_wpack_live, (int)retired, memory_order_relaxed);
    pthread_mutex_unlock(&rt_wpack_mu);
}

static uint64_t rt_bulk_now(void) {
    struct timespec ts;
    if (!rt_bulk_profile || clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

/* Allocate one slot per new tensor; on failure *allocated still counts the slots to unwind. */
static const char *rt_bulk_alloc_slots(RtState *st, RtBulkBatch *b, size_t *allocated) {
    for (; *allocated < b->count; ++*allocated) {
        RtBulkEntry *e = &b->entries[*allocated];
        char detail[128];
        int idx = rt_alloc_slot_ex(st, e->dt, e->numel, false, &e->handle, detail, sizeof(detail));
        if (idx < 0) return "ERR_OOM bulk tensor allocation failed";
        e->slot = &st->slots[idx];
        e->dev_ptr = e->slot->dev_ptr;
        e->flags = e->slot->is_cuda ? 1u : 0u;
    }
    return NULL;
}

/* Recheck generations: a staged slot may have been freed and reused between parts. */
static void rt_bulk_unwind(RtState *st, RtBulkBatch *b, size_t allocated) {
    while (allocated) {
        uint64_t h = b->entries[--allocated].handle;
        if (rt_lookup_handle_raw(st, h)) rt_free_slot_idx(st, rt_handle_slot(h));
    }
}

/* Publish the handles in input order; a failed send unwinds slots the client never learned. */
static void rt_bulk_reply_handles(RtState *st, int fd, uint64_t id, RtBulkBatch *b, size_t allocated) {
    char reply[RT_BULK_COUNT * 21u + 65u];
    int64_t len = bio_as_fmt_handles_reply(BIO_ENTRIES(b), BIO_WRITE(reply), id, 0);
    if (len <= 0 || !send_all(fd, reply, (size_t)len)) rt_bulk_unwind(st, b, allocated);
}

/* Join by event (the stream may be gone). Roll back new slots; poison torn in-place writes. */
static void rt_bulk_stage_abort(RtState *st) {
    RtBulkPending *p = &rt_bulk_pending;
    if (!p->active) return;
    p->active = false;
    bool joined = !st->is_cuda || !p->queued ||
                  (p->event_recorded ? st->cu.cuEventSynchronize(rt_bulk_stage.stage_event) == CUDA_SUCCESS
                                     : rt_cuda_sync(st) == CUDA_SUCCESS);
    if (!joined || (p->into && p->queued)) st->poisoned = true;
    rt_bulk_unwind(st, &p->b, p->allocated);
}

/* Fence staged writes and async reads before unrelated verbs can change slot or stream lifetimes. */
static inline void rt_bulk_stage_guard(RtState *st, const char *verb) {
    int64_t fl = bio_as_stage_guard_flags(BIO_TEXT(verb));
    if (rt_bulk_pending.active && rt_bulk_pending.into && (fl & 1)) rt_bulk_stage_abort(st);
    if (rt_bulk_stage.d2h_pending && (fl & 2)) (void)rt_bulk_d2h_drain(st);
    if (fl & 4) rt_bulk_ulbuf_reap(st);
}

/* Copy [done, upto) and record the event an abort must join. The last part joins before replying. */
static CUresult rt_bulk_stage_enqueue(RtState *st, RtBulkPending *p, const uint8_t *buf, size_t upto) {
    uint64_t m[40] = {[18] = (uintptr_t)st->cu.stream, [21] = st->is_cuda, (uintptr_t)buf, (uintptr_t)st->slots,
                      [26] = (uintptr_t)rt_bulk_stage.stage_event, [29] = p->done, upto};
    while (stio_part(BIO_ENTRIES(&p->b), BIO_READ(st->slots), BIO_WRITE(m))) rt_io_step(st, m, NULL);
    if (m[33]) p->queued = true;
    if (m[32] && st->is_cuda) p->event_recorded = m[34] != 0;
    if (upto > p->done) p->done = upto;
    return (CUresult)m[8];
}

/* A continuation must name the same frame, stream and still-live slots as its first part. */
static bool rt_bulk_stage_matches(RtState *st, const RtBulkPending *p, uint64_t size, uint64_t ticket,
                                  uint64_t upto, bool into) {
    uint64_t io[15] = {2, p->active, p->ticket, p->into, p->b.size, p->done, (uintptr_t)p->stream, p->b.count, size,
                       ticket, upto, into, st->is_cuda, (uintptr_t)st->cu.stream, (uintptr_t)st->slots};
    uint8_t z = 0;
    return w8e_bio_resolve_slots(BIO_WRITE(st->slots), BIO_ENTRIES(&p->b), &z, 0, BIO_READ(io)) != 0;
}

/* Retain the first private snapshot across parts. Acknowledge intermediate parts at enqueue. */
static const char *rt_bulk_stage_part(RtState *st, int fd, uint64_t id, uint64_t size, uint64_t ticket, uint64_t upto,
                                      bool into) {
    RtBulkPending *p = &rt_bulk_pending;
    if (!rt_bulk_stage_matches(st, p, size, ticket, upto, into)) {
        rt_bulk_stage_abort(st);
        if (st->poisoned) return "ERR_SESSION_POISONED abandoned staged bulk update";
        *p = (RtBulkPending){.b = {.size = (size_t)size}, .ticket = ticket, .into = into, .stream = st->cu.stream};
        uint8_t *buf = NULL;
        bool pinned = false;
        if (st->is_cuda && !rt_bulk_event(st, &rt_bulk_stage.stage_event))
            return "ERR_UNSUPPORTED staged bulk upload needs a CUDA event";
        const char *err = rt_bulk_input(st, RT_BULK_SHARED, ticket, 0, into, &p->b, &buf, &pinned, NULL);
        if (!err && st->is_cuda && !pinned) err = "ERR_UNSUPPORTED staged bulk upload needs a pinned arena";
        if (!err && !into) err = rt_bulk_alloc_slots(st, &p->b, &p->allocated);
        if (err) {
            rt_bulk_unwind(st, &p->b, p->allocated);
            return err;
        }
        if (into) rt_bulk_invalidate(st, &p->b);
        p->done = 8u + p->b.count * RT_BULK_DESC;
        p->active = true;
    }
    CUresult rc = rt_bulk_stage_enqueue(st, p, rt_bulk_arena_in.base + RT_BULK_TICKET, (size_t)upto);
    if (rc != CUDA_SUCCESS) {
        rt_bulk_stage_abort(st);
        return rt_bulk_dma_err(st, rc, false, true, "ERR_SESSION_POISONED staged bulk copy failed",
                               "ERR_CUDA staged bulk copy rejected");
    }
    if (upto < size) {
        send_ok(fd, id, NULL);
        return NULL;
    }
    p->active = false;
    if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
        rt_bulk_unwind(st, &p->b, p->allocated);
        return "ERR_SESSION_POISONED staged bulk DMA sync failed";
    }
    rt_bulk_reply_handles(st, fd, id, &p->b, p->allocated);
    return NULL;
}

/* Alternate pinned halves, joining before reuse. RT_BULK_PIPE_NA means no DMA was enqueued;
 * otherwise return NULL on success or a V1 error after joining. */
static const char *rt_bulk_pipe_xfer(RtState *st, const RtBulkBatch *b, uint8_t *buf, bool upload, bool into) {
    RtBulkStage *g = &rt_bulk_stage;
    if (!rt_bulk_device_only(st, b) || !(upload ? !!st->cu.cuMemcpyHtoDAsync_v2 : !!st->cu.cuMemcpyDtoHAsync_v2) ||
        g->arena_pin == 3 || b->size < 8u + b->count * RT_BULK_DESC + RT_BULK_PIPE_MIN)
        return RT_BULK_PIPE_NA;
    uint8_t *stage = rt_bulk_pin(st, 2u * RT_BULK_PIPE_CHUNK, upload);
    if (!stage || !rt_bulk_event(st, &g->pipe_ev[0]) || !rt_bulk_event(st, &g->pipe_ev[1])) return RT_BULK_PIPE_NA;
    uint64_t m[40] = {[18] = (uintptr_t)st->cu.stream, [21] = upload, (uintptr_t)buf, [26] = (uintptr_t)stage};
    while (stio_pipe(BIO_ENTRIES(b), BIO_READ(*g), BIO_WRITE(m))) rt_io_step(st, m, NULL);
    if (m[8] == 0) {
        if (upload) st->cuda_syncs++;
        return NULL;
    }
    return rt_bulk_dma_err(st, (CUresult)m[8], upload && into && m[33], rt_cuda_sync(st) == CUDA_SUCCESS,
                           upload ? "ERR_SESSION_POISONED bulk staged upload failed"
                                  : "ERR_SESSION_POISONED bulk staged download failed",
                           upload ? "ERR_CUDA bulk staged upload rejected" : "ERR_CUDA bulk staged download rejected");
}

/* Fence H2D against active compute and D2H readers. With out_ev the caller owns the returned event and
 * must join it (retiring *out_epoch) before replying, not necessarily before launching compute. */
static const char *rt_bulk_copy_h2d_overlap(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool into,
                                            CUevent *out_ev, uint64_t *out_epoch) {
    CUstream h2d_s = NULL;
    CUevent h2d_ev = NULL, d2h_done_ev = NULL, comp_ev = NULL;
    if (st->has_user_streams || !rt_streams_ensure_copy(st, &h2d_s, NULL, &h2d_ev, NULL, &d2h_done_ev, &comp_ev))
        return RT_BULK_PIPE_NA;
    size_t reading = rt_bulk_stage.d2h_pending ? rt_bulk_stage.d2h_pending_count : 0;
    RtBulkDmaLists dl;
    uint8_t cfg[4128];
    int64_t n = stio_overlap(BIO_READ(st->slots), BIO_ENTRIES(b), (int64_t)b->count, (int64_t)(uintptr_t)buf,
                             (int64_t)st->comp_any_slot_epoch, (int64_t)st->comp_completed_epoch,
                             (const uint8_t *)rt_bulk_stage.d2h_pending_handles, (int64_t)(reading * 8u),
                             BIO_WRITE(cfg), BIO_WRITE(dl));
    if (n <= 0) return n == 0 ? NULL : RT_BULK_PIPE_NA;
    uint64_t epoch = dl.need_comp_wait ? (st->comp_epoch ? st->comp_epoch : 1u) : 0u;
    bool queued = false;
    CUresult rc = rt_bulk_stream_dma(st, h2d_s, dl.need_comp_wait ? comp_ev : NULL, NULL,
                                     dl.need_d2h_wait ? d2h_done_ev : NULL, &dl, true, h2d_ev, true, &queued);
    if (rc == CUDA_SUCCESS && out_ev) {
        if (epoch) st->comp_epoch = epoch + 1u;
        *out_ev = h2d_ev;
        *out_epoch = epoch;
        return NULL;
    }
    if (rc == CUDA_SUCCESS && rt_bulk_join_ev(st, h2d_ev, epoch, false, true)) return NULL;
    return rt_bulk_dma_err(st, rc == CUDA_SUCCESS ? (CUresult)1 : rc, into && queued,
                           st->cu.cuStreamSynchronize(h2d_s) == CUDA_SUCCESS,
                           "ERR_SESSION_POISONED bulk overlap upload failed", "ERR_CUDA bulk overlap upload rejected");
}

/* Prepare all new slots before copying and unwind only slots this request actually allocated. */
static const char *rt_bulk_upload(RtState *st, int fd, uint64_t id, char **toks, int ntoks, bool into, bool overlap,
                                  RtBulkLane lane) {
    uint64_t uio[8] = {0};
    bool parsed = rt_bulk_pack_toks_parse(toks, ntoks, 0, (int64_t)lane, ntoks, uio, sizeof(uio)) == 0;
    uint64_t size = uio[3], ticket = uio[4], upto = uio[5], ulbuf_id = uio[6];
    if (parsed && !overlap && ulbuf_id == 0 && lane == RT_BULK_SHARED &&
        (upto < size || rt_bulk_stage_matches(st, &rt_bulk_pending, size, ticket, upto, into)))
        return rt_bulk_stage_part(st, fd, id, size, ticket, upto, into);
    rt_bulk_stage_abort(st);
    if (!parsed) return "ERR_PARSE invalid bulk upload size or ticket";
    if (overlap && upto < size) return "ERR_PARSE overlap bulk upload takes no staged part";
    if (st->poisoned) return "ERR_SESSION_POISONED abandoned staged bulk update";
    RtBulkBatch b = {.size = (size_t)size};
    uint8_t *buf = NULL;
    bool pinned = false;
    size_t allocated = 0;
    uint64_t t[5] = {rt_bulk_now()};
    const char *err =
        rt_bulk_input(st, lane, ticket, ulbuf_id, into, &b, &buf, &pinned, lane == RT_BULK_TEXT ? toks[1] : NULL);
    t[1] = rt_bulk_now();
    if (!err && !into) err = rt_bulk_alloc_slots(st, &b, &allocated);
    t[2] = rt_bulk_now();
    if (!err) {
        if (into) rt_bulk_invalidate(st, &b);
        err = RT_BULK_PIPE_NA;
        if (lane == RT_BULK_SHARED && pinned && into && overlap && b.size > RT_BULK_INLINE &&
            rt_bulk_device_only(st, &b))
            err = rt_bulk_copy_h2d_overlap(st, &b, buf, into, NULL, NULL);
        else if (lane == RT_BULK_SHARED && !pinned) {
            err = rt_bulk_pipe_xfer(st, &b, buf, true, into);
            pinned = err != RT_BULK_PIPE_NA;
        }
        if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, &b, buf, true, pinned, into);
    }
    t[3] = rt_bulk_now();
    if (lane == RT_BULK_BLOB && !pinned) free(buf);
    if (err) {
        rt_bulk_unwind(st, &b, allocated);
        return err;
    }
    rt_bulk_reply_handles(st, fd, id, &b, allocated);
    t[4] = rt_bulk_now();
    rt_bulk_prof_add(0, pinned, t);
    return NULL;
}

/* SHM 0x03: only payload bytes remain shared after validation. A peer racing the copy can
 * change its own data but never the destination, extent or handle echoed in the reply. */
static uint32_t rt_bulk_shm_into(RtState *st, const uint8_t *frame, size_t size, uint8_t *resp, uint32_t cap,
                                 bool *ok) {
    rt_bulk_stage_abort(st);
    RtBulkBatch b = {.size = size};
    const char *err = st->is_inproc || st->is_metal ? "ERR_UNSUPPORTED bulk RPC requires a CPU or CUDA daemon"
                    : st->cu.is_capturing ? "ERR_CAPTURE bulk I/O is not allowed during CUDA Graph capture"
                    : st->poisoned ? "ERR_SESSION_POISONED session is poisoned"
                    : size < 8u || size > RT_BULK_INLINE ? "ERR_INVALID_ARG binary bulk frame size"
                    : rt_bulk_snap_parse(st, frame, size, true, &b);
    if (!err) {
        rt_bulk_invalidate(st, &b);
        err = rt_bulk_copy(st, &b, (uint8_t *)(uintptr_t)frame, true, false, true);
    }
    char out[RT_BULK_COUNT * 21u + 128u];
    int64_t len = err ? snprintf(out, sizeof(out), "ERR 0 0 %s\n", err)
                      : bio_as_fmt_handles_reply(BIO_ENTRIES(&b), BIO_WRITE(out), 0, 1);
    *ok = !err && len > 0;
    if (len <= 0) return 0;
    if (len > (int64_t)cap) len = cap;
    memcpy(resp, out, (size_t)len);
    return (uint32_t)len;
}

/* Arm or disarm the prefetch and forget any earlier one. */
static void rt_bulk_prefetch_arm(bool on) {
    rt_bulk_prefetch.armed = on;
    rt_bulk_prefetch.h = 0;
    rt_bulk_prefetch.bytes = 0;
}

/* Queue the D2H of a replay output on the current stream (the caller joins it). Best effort: when staging is
 * unavailable or the enqueue fails nothing is recorded and the append path downloads the tensor itself. */
static void rt_bulk_prefetch_output(RtState *st, CUdeviceptr src, size_t nbytes, uint64_t h) {
    if (!rt_bulk_prefetch.armed || !st->is_cuda || !src || nbytes == 0 || nbytes > RT_BULK_DL_INLINE || !st->cu.stream)
        return;
    rt_bulk_prefetch.armed = false;
    uint8_t *pin = rt_bulk_pin(st, nbytes, false);
    if (pin && st->cu.cuMemcpyDtoHAsync_v2(pin, src, nbytes, st->cu.stream) == CUDA_SUCCESS) {
        rt_bulk_prefetch.h = h;
        rt_bulk_prefetch.bytes = nbytes;
    }
}

/* Append the first output to a chained SHM reply when it fits. On failure leave the plain
 * reply intact so the client can download by handle. */
static uint32_t rt_bulk_shm_append_output(RtState *st, uint8_t *resp, uint32_t n, uint32_t cap) {
    if (n > cap) return cap;
    int64_t h = st->poisoned || st->cu.is_capturing ? 0 : bio_as_parse_ok_first_handle(resp, n);
    RtBulkBatch b = {.count = 1u};
    uint64_t io[8] = {5, (uint64_t)h, n, cap, rt_bulk_prefetch.h, rt_bulk_prefetch.bytes, rt_bulk_stage.ptr != NULL,
                      (uintptr_t)st->slots};
    int64_t act = h > 0 ? w8e_bio_state_op(BIO_WRITE(st->slots), BIO_WRITE(b.entries[0]), BIO_WRITE(io)) : 0;
    if (act <= 0 || !io[1]) return n;
    b.size = (size_t)io[1];
    uint8_t *pin = act == 2 ? rt_bulk_stage.ptr : rt_bulk_pin(st, b.size, false), *buf = pin ? pin : rt_bulk_text_buf;
    if (act != 2 && rt_bulk_copy(st, &b, buf, false, pin != NULL, false)) return n;
    memcpy(resp + n, buf, b.size);
    return n + (uint32_t)b.size;
}

/* Assemble the reply descriptor table from live slots before staging any output bytes. */
static const char *rt_bulk_describe_hs(RtState *st, const uint64_t *hs, size_t n, RtBulkBatch *b) {
    int64_t size = n && n <= RT_BULK_COUNT
                       ? stio_batch(BIO_READ(st->slots), (int64_t)(uintptr_t)st->slots, (const uint8_t *)hs,
                                    (int64_t)(n * 8u), 0, 2, (uint8_t *)b, offsetof(RtBulkBatch, count))
                       : -1;
    if (size == -2) return "ERR_STALE_HANDLE stale bulk download handle";
    if (size == -3) return "ERR_TOO_LARGE bulk download exceeds cap";
    if (size < 0) return "ERR_PARSE invalid bulk handle count";
    b->count = n;
    b->size = (size_t)size;
    return NULL;
}

/* Emit portable LE metadata and clear only padding, not bytes that DMA overwrites. */
static void rt_bulk_metadata(const RtBulkBatch *b, uint8_t *buf) {
    (void)bio_as_emit_metadata(BIO_ENTRIES(b), buf, (int64_t)b->size);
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

/* Stamp the download arena (retiring every earlier view) and write the reply descriptor table. */
static uint8_t *rt_bulk_dl_begin(const RtBulkBatch *b) {
    rt_bulk_stage.d2h_pending_size = 0;
    rt_bulk_stage.d2h_pending_token = 0;
    (void)stio_stamp(rt_bulk_arena_out.base, (int64_t)(RT_BULK_TICKET + b->size), (int64_t)++rt_bulk_dl_seq,
                     BIO_ENTRIES(b));
    return rt_bulk_arena_out.base + RT_BULK_TICKET;
}

/* Download a batch into the arena and join (staged or pageable fallbacks for an unregistered arena). */
static const char *rt_bulk_dl_joined(RtState *st, RtBulkBatch *b, uint8_t *buf, bool pinned) {
    const char *err = !pinned ? rt_bulk_pipe_xfer(st, b, buf, false, false) : RT_BULK_PIPE_NA;
    return err == RT_BULK_PIPE_NA ? rt_bulk_copy(st, b, buf, false, pinned, false) : err;
}

/* Reply "OK <id> <size> <token>" for DOWNLOAD_MULTI_ARENA_ASYNC / WAIT. */
static void rt_bulk_reply_pair(int fd, uint64_t id, uint64_t a, uint64_t b) {
    char payload[48];
    (void)w8e_bio_fmt_misc(0, (int64_t)a, (int64_t)b, 0, 0, BIO_WRITE(payload));
    send_ok(fd, id, payload);
}

/* Hand out the token of a download that is in flight (its handles stay fenced) or already joined. */
static void rt_bulk_d2h_record(int fd, uint64_t id, const RtBulkBatch *b, bool pending, uint64_t ready_epoch) {
    RtBulkStage *p = &rt_bulk_stage;
    uint64_t io[8] = {3, b->count, p->d2h_token_seq, pending};
    p->d2h_token_seq = (uint64_t)w8e_bio_state_op(BIO_WRITE(p->d2h_pending_handles), (uint8_t *)(uintptr_t)b->entries,
                                                  (int64_t)(b->count * sizeof(RtBulkEntry)), BIO_WRITE(io));
    p->d2h_pending = pending;
    p->d2h_pending_size = b->size;
    p->d2h_pending_token = p->d2h_token_seq;
    if (pending) {
        p->d2h_ready_epoch = ready_epoch;
        p->d2h_pending_count = b->count;
    }
    rt_bulk_reply_pair(fd, id, b->size, p->d2h_token_seq);
}

/* Inline SHM reply "OK <id> <frame>.", or fits = false to use the arena instead. */
static const char *rt_bulk_download_inline(RtState *st, int fd, uint64_t id, RtBulkBatch *b, bool *fits) {
    char head[32];
    uint8_t z = 0;
    size_t hn = (size_t)w8e_bio_fmt_misc(1, (int64_t)id, 0, 0, 0, BIO_WRITE(head));
    *fits = w8e_bio_fmt_misc(3, (int64_t)b->size, st->shm_resp_pos, st->shm_resp_cap, (int64_t)hn, &z, 0) != 0;
    if (!*fits) return NULL;
    uint8_t *pin = rt_bulk_pin(st, b->size, false), *buf = pin ? pin : rt_bulk_text_buf;
    rt_bulk_metadata(b, buf);
    const char *err = rt_bulk_copy(st, b, buf, false, pin != NULL, false);
    if (!err && st->poisoned) err = "ERR_SESSION_POISONED bulk download failed";
    if (!err && send_all(fd, head, hn) && send_all(fd, (const char *)buf, b->size)) (void)send_all(fd, ".", 1);
    return err;
}

/* Queue the arena download on d2h_stream behind the compute stream, or return RT_BULK_PIPE_NA to join instead. */
static const char *rt_bulk_download_async(RtState *st, int fd, uint64_t id, const RtBulkBatch *b, uint8_t *buf) {
    CUstream d2h_s = NULL;
    CUevent ready_ev = NULL, done_ev = NULL;
    RtBulkDmaLists dl;
    if (st->has_user_streams || !rt_bulk_device_only(st, b) ||
        !rt_streams_ensure_copy(st, NULL, &d2h_s, NULL, &ready_ev, &done_ev, NULL)) return RT_BULK_PIPE_NA;
    int64_t n = bio_as_build_dma_lists(BIO_ENTRIES(b), BIO_WRITE(dl), (int64_t)(uintptr_t)buf, 0);
    uint64_t epoch = st->comp_epoch ? st->comp_epoch : 1u;
    bool queued = false;
    CUresult rc =
        n == 0 ? CUDA_SUCCESS : rt_bulk_stream_dma(st, d2h_s, ready_ev, NULL, NULL, &dl, false, done_ev, true, &queued);
    if (rc != CUDA_SUCCESS)
        return rt_bulk_dma_err(st, rc, false, st->cu.cuStreamSynchronize(d2h_s) == CUDA_SUCCESS,
                               "ERR_SESSION_POISONED bulk async download failed",
                               "ERR_CUDA bulk async download rejected");
    if (n) st->comp_epoch = epoch + 1u;
    rt_bulk_d2h_record(fd, id, b, n != 0, epoch);
    return NULL;
}

/* Modes: 0 blob, 1 arena, 2 async with token and compute fence, 3 inline SHM with arena fallback. */
static const char *rt_bulk_download_exec(RtState *st, int fd, uint64_t id, char **toks, int ntoks, int mode) {
    if (mode != 3 && !rt_bulk_d2h_drain(st)) return "ERR_SESSION_POISONED pending async download failed";
    if (mode == 3 && !st->shm_resp_capture) return "ERR_UNSUPPORTED inline bulk download needs the SHM ring";
    if (mode == 1) rt_bulk_stage.d2h_pending_size = rt_bulk_stage.d2h_pending_token = 0;
    uint64_t t[5] = {rt_bulk_now()}, io[4 + RT_BULK_COUNT];
    RtBulkBatch b;
    if (ntoks <= 0 || (unsigned)ntoks > RT_BULK_COUNT) return "ERR_PARSE invalid bulk handle count";
    if (rt_bulk_pack_toks_parse(toks, ntoks, 4, ntoks, 0, io, sizeof(io)) != ntoks)
        return "ERR_PARSE invalid bulk handle";
    const char *err = rt_bulk_describe_hs(st, io + 4, (size_t)ntoks, &b);
    if (!err && (mode == 1 || mode == 2) && !rt_bulk_arena_out.base) err = "ERR_INVALID_ARG bulk arena is not reserved";
    if (err) return err;
    if (mode == 3) {
        bool fits = false;
        err = rt_bulk_download_inline(st, fd, id, &b, &fits);
        return fits ? err : rt_bulk_download_exec(st, fd, id, toks, ntoks, 1);
    }
    uint8_t *pin = mode ? NULL : rt_bulk_pin(st, b.size, false);
    bool pinned = mode ? rt_bulk_arena_pin_one(st, &rt_bulk_arena_out, b.size, false) : pin != NULL;
    uint8_t *buf = mode ? rt_bulk_dl_begin(&b) : pin ? pin : (uint8_t *)malloc(b.size);
    if (!buf) return "ERR_OOM bulk host buffer allocation failed";
    if (mode == 2) {
        err = pinned ? rt_bulk_download_async(st, fd, id, &b, buf) : RT_BULK_PIPE_NA;
        if (err != RT_BULK_PIPE_NA) return err;
    }
    if (!mode) rt_bulk_metadata(&b, buf);
    t[1] = t[2] = rt_bulk_now();
    err = mode ? rt_bulk_dl_joined(st, &b, buf, pinned) : rt_bulk_copy(st, &b, buf, false, pinned, false);
    t[3] = rt_bulk_now();
    if (!err && !mode && !rt_bulk_write_blob(st, buf, b.size)) err = "ERR_IO writing bulk download blob failed";
    if (!mode && !pin) free(buf);
    if (err) return err;
    if (mode == 2) rt_bulk_d2h_record(fd, id, &b, false, 0);
    else {
        send_ok_u64(fd, id, b.size);
        t[4] = rt_bulk_now();
        rt_bulk_prof_add(1, pinned, t);
    }
    return NULL;
}

/* Reset, enable or retrieve cumulative stage nanoseconds (up then down) for a warmed workload. */
static const char *rt_bulk_profile_rpc(int fd, uint64_t id, char **toks, int ntoks) {
    char reply[512] = {0};
    bool reset = ntoks == 1 && bio_as_match_subcmd(BIO_TEXT(toks[0])) == 4;
    if (ntoks && !reset) return "ERR_PARSE expected UPLOAD_MULTI_PROFILE [reset]";
    rt_bulk_profile = reset;
    if (reset) memset(rt_bulk_timing, 0, sizeof(rt_bulk_timing));
    else (void)bio_as_fmt_profile(BIO_READ(rt_bulk_timing), BIO_WRITE(reply));
    send_ok(fd, id, reset ? NULL : reply);
    return NULL;
}

/* Wait for the most recent DOWNLOAD_MULTI_ARENA_ASYNC to land in the output arena. */
static const char *rt_bulk_download_wait(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    RtBulkStage *p = &rt_bulk_stage;
    uint64_t io[8] = {0}, tok = p->d2h_pending_token;
    if (rt_bulk_pack_toks_parse(toks, ntoks, 2, ntoks, 0, io, sizeof(io)) != 0)
        return "ERR_PARSE expected DOWNLOAD_MULTI_ARENA_WAIT [token]";
    if (ntoks == 1 && io[2] != tok) return "ERR_INVALID_ARG stale or mismatched async download wait token";
    size_t size = p->d2h_pending_size;
    bool ok = rt_bulk_d2h_drain(st);
    p->d2h_pending_size = p->d2h_pending_token = 0;
    if (!ok) return "ERR_SESSION_POISONED bulk async download wait failed";
    if (ntoks == 1) rt_bulk_reply_pair(fd, id, size, tok);
    else send_ok_u64(fd, id, size);
    return NULL;
}

/* UL_RUN_DL. Pipe stage 3 for the previous step: enqueue its D2H on d2h_stream behind its compute event. Returns
 * NULL with *async set once queued (the caller joins q->dl_ev), or after a joined fallback download. */
static const char *rt_bulk_pipe_dl_start(RtState *st, RtBulkBatch *pb, bool *async) {
    RtBulkPipe *q = &rt_bulk_pipe;
    const char *err = rt_bulk_describe_hs(st, q->hs, q->n, pb);
    if (err) return strncmp(err, "ERR_STALE_HANDLE", 16) == 0 ? "ERR_STALE_HANDLE pipelined output was released" : err;
    bool pinned = rt_bulk_arena_pin_one(st, &rt_bulk_arena_out, pb->size, false);
    uint8_t *buf = rt_bulk_dl_begin(pb);
    CUstream d2h_s = NULL;
    if (pinned && !st->has_user_streams && rt_bulk_device_only(st, pb) && q->comp_recorded &&
        rt_bulk_event(st, &q->dl_ev) && rt_streams_ensure_copy(st, NULL, &d2h_s, NULL, NULL, NULL, NULL)) {
        RtBulkDmaLists dl;
        bool queued = false;
        CUresult rc = bio_as_build_dma_lists(BIO_ENTRIES(pb), BIO_WRITE(dl), (int64_t)(uintptr_t)buf, 0) < 0
                          ? (CUresult)1
                          : rt_bulk_stream_dma(st, d2h_s, NULL, q->comp_ev, NULL, &dl, false, q->dl_ev, false, &queued);
        *async = rc == CUDA_SUCCESS;
        if (*async) return NULL;
        err = rt_bulk_dma_err(st, rc, queued, st->cu.cuStreamSynchronize(d2h_s) == CUDA_SUCCESS,
                              "ERR_SESSION_POISONED pipelined download failed", "ERR_CUDA pipelined download rejected");
        if (st->poisoned) return err;
    }
    if (st->is_cuda && q->comp_recorded && !rt_bulk_join_ev(st, q->comp_ev, 0, false, false))
        return "ERR_SESSION_POISONED pipelined compute join failed";
    return rt_bulk_dl_joined(st, pb, buf, pinned);
}

/* Join the previous step's download (if queued), retire its compute epoch and release its outputs. */
static bool rt_bulk_pipe_dl_finish(RtState *st, bool async) {
    RtBulkPipe *q = &rt_bulk_pipe;
    if (async && !rt_bulk_join_ev(st, q->dl_ev, q->epoch, true, false)) return false;
    rt_bulk_free_hs(st, q->hs, q->n);
    q->active = q->comp_recorded = false;
    q->n = 0;
    return true;
}

/* Copy this step's in-place upload. sync and small frames go in order on st->cu.stream (no join for a
 * registered UlBuf in sync mode: the final join covers it); a large pipe frame overlaps on h2d_stream
 * and defers its h2d_ev join until after the plan launch so compute starts with zero CPU wakeup lag. */
static const char *rt_bulk_fused_upload(RtState *st, RtBulkBatch *b, uint8_t *buf, bool pinned, bool pipe,
                                        CUevent *h2d_ev, uint64_t *h2d_epoch) {
    const char *err = RT_BULK_PIPE_NA;
    bool dev = rt_bulk_device_only(st, b), queued = false;
    if (pipe && pinned && dev && b->size > RT_BULK_INLINE)
        err = rt_bulk_copy_h2d_overlap(st, b, buf, true, h2d_ev, h2d_epoch);
    else if (!pipe && pinned && dev && st->cu.stream) {
        CUresult rc = rt_bulk_dma_enqueue(st, b, buf, true, st->cu.stream, &queued);
        if (rc == CUDA_SUCCESS) return NULL;
        if (stio_poison(rc, queued, 1) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED fused bulk upload failed";
        }
    } else if (!pinned) err = rt_bulk_pipe_xfer(st, b, buf, true, true);
    return err == RT_BULK_PIPE_NA ? rt_bulk_copy(st, b, buf, true, pinned, true) : err;
}

typedef struct {
    char *ptoks[RT_PLAN_MAX_IO + 16];
    RtSlot *in_slots[RT_PLAN_MAX_IO];
    uint64_t in_hs[RT_PLAN_MAX_IO];
    RtBulkBatch b, ob, cg_ob;
    char err[512];
} RtBulkScratch;

static inline RtBulkScratch *rt_bulk_ensure_scratch(RtState *st) {
    if (st && !st->bulk_scratch && !RT_SCRATCH_OOM_HIT(5)) st->bulk_scratch = malloc(sizeof(RtBulkScratch));
    return st ? (RtBulkScratch *)st->bulk_scratch : NULL;
}

/* Run the plan through PLAN_RUN ASYNC with the per-session result sink armed. On success the output
 * handles are in the sink. On failure no reply was sent: return the error and the op it names in *at. */
static const char *rt_bulk_fused_plan(RtState *st, uint64_t id, char **toks, int ntoks, int *at) {
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!bs || !ps) return "ERR_OOM fused bulk scratch allocation failed";
    char id_tok[24];
    int n = 0;
    (void)w8e_bio_fmt_misc(2, (int64_t)id, 0, 0, 0, BIO_WRITE(id_tok));
    bs->ptoks[n++] = (char *)"V1";
    bs->ptoks[n++] = id_tok;
    bs->ptoks[n++] = (char *)"PLAN_RUN";
    for (int i = 0; i < ntoks; ++i) bs->ptoks[n++] = toks[i];
    bs->ptoks[n++] = (char *)"0";
    bs->ptoks[n++] = (char *)"ASYNC";
    if (!rt_plan_check_mmap_allowed(st, bs->ptoks, n)) {
        snprintf(bs->err, sizeof(bs->err), "ERR_INVALID_ARG %s", RT_MMAP_OP_ERR);
        return bs->err;
    }
    RtPlanSink *k = &ps->sink;
    memset(k, 0, sizeof(*k));
    k->active = true;
    handle_plan_run(st, -1, id, bs->ptoks, n);
    k->active = false;
    *at = k->failed || st->poisoned ? k->failed_at : 0;
    if (k->failed) {
        snprintf(bs->err, sizeof(bs->err), "%s %s", k->code, k->msg);
        return bs->err;
    }
    if (!st->poisoned && k->n_out > 0 && (unsigned)k->n_out <= RT_BULK_COUNT) return NULL;
    rt_bulk_free_hs(st, k->hs, (size_t)k->n_out);
    return st->poisoned ? "ERR_SESSION_POISONED fused plan run failed"
                        : "ERR_INVALID_ARG fused bulk run needs 1..256 plan outputs";
}

/* Reply "<size> <stamp> <n> <h...>" for the frame now in the download arena. */
static void rt_bulk_fused_reply(int fd, uint64_t id, const RtBulkBatch *b) {
    char reply[RT_BULK_COUNT * 21u + 64u] = "0 0 0";
    if (b) (void)bio_as_fmt_fused_reply(BIO_ENTRIES(b), BIO_WRITE(reply), (int64_t)b->size, (int64_t)rt_bulk_dl_seq);
    send_ok(fd, id, reply);
}

/* The upload part of a fused request: snapshot and validate the UlBuf frame, refusing any target that a
 * pending pipelined download still reads (the pipeline owns those outputs). */
static const char *rt_bulk_fused_input(RtState *st, char **toks, RtBulkBatch *b, uint8_t **buf, bool *pinned) {
    uint64_t uio[8] = {0};
    if (rt_bulk_pack_toks_parse(toks, 3, 0, (int64_t)RT_BULK_SHARED, 3, uio, sizeof(uio)) != 0 || uio[6] == 0)
        return "ERR_PARSE fused bulk run expects <size> <ticket> @<ulbuf>";
    b->size = (size_t)uio[3];
    const char *err = rt_bulk_input(st, RT_BULK_SHARED, uio[4], uio[6], true, b, buf, pinned, NULL);
    if (err) return err;
    if (rt_bulk_pipe.active && bio_as_check_pipe_conflict(BIO_ENTRIES(b), (const uint8_t *)rt_bulk_pipe.hs,
                                                          (int64_t)(rt_bulk_pipe.n * 8u), BIO_WRITE(b->hash_scr)))
        return "ERR_INVALID_ARG upload target is a pending pipelined output";
    rt_bulk_invalidate(st, b);
    return NULL;
}

/* True when a captured graph can take this request without touching a slot: inputs bound, outputs fit. */
static bool rt_bulk_fused_direct_ready(RtState *st, RtBulkScratch *bs, const RtCompiledPlan *pl, uint64_t ni,
                                       char **in_toks) {
    RtBulkStage *g = &rt_bulk_stage;
    if (!g->direct_cg) {
        const char *e = getenv("ALIEN_ML_BULK_DIRECT_CG");
        g->direct_cg = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (g->direct_cg >= 2 || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !st->cu.stream ||
        !rt_plan_async_allowed(st) || !rt_bulk_device_only(st, &bs->b) || !pl || ni != (uint64_t)pl->n_inputs ||
        pl->has_paged_append || !pl->cgraph_enable || st->plan_cgraph_mode < 0 || pl->cg_disabled || !pl->cg_captured ||
        pl->cg_bind_pending || pl->cg_n_out <= 0 || (unsigned)pl->cg_n_out > RT_BULK_COUNT ||
        rt_plan_has_dirty_zero_once(pl))
        return false;
    for (uint64_t i = 0; i < ni; ++i)
        if (!rt_parse_u64(in_toks[i], &bs->in_hs[i])) return false;
    return true;
}

/* Resolve the graph's inputs. A nonzero epoch stamps them as used by the launch. */
static bool rt_bulk_fused_direct_bind(RtState *st, RtBulkScratch *bs, const RtCompiledPlan *pl, uint64_t ni,
                                      uint64_t epoch) {
    return stio_inputs(BIO_WRITE(st->slots), (int64_t)(uintptr_t)st->slots, (const uint8_t *)bs->in_hs, (int64_t)ni * 8,
                       BIO_READ(pl->cg_in_ptrs), BIO_READ(pl->cg_in_bound), BIO_WRITE(bs->in_slots),
                       (int64_t)epoch) >= 0;
}

/* A matching graph can download directly from its output buffers with one join and no slot copies.
 * Return RT_BULK_PIPE_NA before anything is submitted (or after a clean rollback) so handle_plan_run can take over. */
static const char *rt_bulk_fused_direct(RtState *st, int fd, uint64_t id, RtBulkScratch *bs, uint8_t *buf,
                                        RtCompiledPlan *pl, uint64_t ni, char **in_toks, int *at) {
    RtSlot **in = bs->in_slots;
    RtBulkBatch *ob = &bs->cg_ob;
    if (!rt_bulk_fused_direct_ready(st, bs, pl, ni, in_toks) || !rt_bulk_fused_direct_bind(st, bs, pl, ni, 0) ||
        !rt_plan_cg_sig_match(st, pl, in, (int)ni) || !rt_plan_ref_handles_live(st, pl) ||
        rt_plan_input_aliases_update(st, pl, in, (int)ni))
        return RT_BULK_PIPE_NA;
    CUdeviceptr ptrs[RT_BULK_COUNT];
    ob->count = (size_t)pl->cg_n_out;
    for (size_t j = 0; j < ob->count; ++j) ptrs[j] = pl->cg_out_nbytes[j] ? rt_plan_cg_out_src(pl, (int)j) : 0;
    int64_t size = stio_cg((const uint8_t *)ptrs, (int64_t)(ob->count * 8u), BIO_READ(pl->cg_out_nbytes),
                           BIO_READ(pl->cg_out_numel), BIO_READ(pl->cg_out_dtype), BIO_WRITE(ob->entries));
    RtPlanOptimTxn txn = {0};
    char oec[64] = {0}, oeb[256] = {0};
    if (size < 0 || rt_plan_optim_rounds_prepare(st, pl, &txn, oec, oeb, sizeof(oeb)) <= 0) return RT_BULK_PIPE_NA;
    ob->size = (size_t)size;
    if (!rt_bulk_arena_pin_one(st, &rt_bulk_arena_out, ob->size, false)) return RT_BULK_PIPE_NA;
    (void)rt_bulk_fused_direct_bind(st, bs, pl, ni, st->comp_epoch ? st->comp_epoch : 1u);
    if (pl->cg_async_pending && !rt_plan_async_wait_stream(st, pl, st->cu.stream))
        return "ERR_SESSION_POISONED join of the plan's async replay failed";
    bool sent = false, landing = false;
    CUresult rc = rt_bulk_dma_enqueue(st, &bs->b, buf, true, st->cu.stream, &sent);
    if (rc != CUDA_SUCCESS) {
        if (!stio_poison(rc, sent, 1) && rt_cuda_sync(st) == CUDA_SUCCESS) return RT_BULK_PIPE_NA;
        st->poisoned = true;
        return "ERR_SESSION_POISONED fused direct upload failed";
    }
    bool launched =
        rt_plan_cg_stage_inputs(st, pl, in) && st->cu.cuGraphLaunch(pl->cg_exec, st->cu.stream) == CUDA_SUCCESS;
    if (launched) {
        rt_plan_optim_rounds_apply(&txn);
        rc = rt_bulk_dma_enqueue(st, ob, rt_bulk_dl_begin(ob), false, st->cu.stream, &landing);
        if (rc == CUDA_SUCCESS && rt_cuda_sync(st) == CUDA_SUCCESS) {
            if (pl->cg_async_pending && pl->cg_async_stream == st->cu.stream) {
                pl->cg_async_pending = pl->cg_async_ev_recorded = false;
                pl->cg_async_stream = NULL;
            }
            pl->cg_replays++;
            rt_plan_cg_track_ptrs(pl, in, (int)ni);
            rt_bulk_fused_reply(fd, id, ob);
            return NULL;
        }
    }
    bool synced = rt_cuda_sync(st) == CUDA_SUCCESS;
    rt_plan_cg_destroy(st, pl);
    pl->cg_disabled = true;
    rt_plan_scratch_mark_dirty(pl);
    if (synced && !st->poisoned && (!launched || (!pl->cg_mutates_ext && !stio_poison(rc, landing, 1))))
        return RT_BULK_PIPE_NA;
    st->poisoned = true;
    *at = pl->n_ops;
    return "ERR_SESSION_POISONED fused direct CUDA Graph replay or download failed";
}

/* sync: H2D, plan and D2H all queued on st->cu.stream, one join, outputs released, one reply. */
static const char *rt_bulk_fused_sync(RtState *st, int fd, uint64_t id, RtBulkScratch *bs, uint8_t *buf, bool pinned,
                                      RtCompiledPlan *pl, uint64_t ni, char **toks, int ntoks, int *at) {
    const char *err = pinned ? rt_bulk_fused_direct(st, fd, id, bs, buf, pl, ni, toks + 2, at) : RT_BULK_PIPE_NA;
    if (err != RT_BULK_PIPE_NA) return err;
    err = rt_bulk_fused_upload(st, &bs->b, buf, pinned, false, NULL, NULL);
    if (!err) err = rt_bulk_fused_plan(st, id, toks, ntoks, at);
    if (err) return err;
    RtPlanSink *sink = &((RtPlanScratch *)st->plan_scratch)->sink;
    RtBulkBatch *ob = &bs->ob;
    err = rt_bulk_describe_hs(st, sink->hs, (size_t)sink->n_out, ob);
    if (!err) {
        bool dpin = rt_bulk_arena_pin_one(st, &rt_bulk_arena_out, ob->size, false), queued = false;
        uint8_t *dst = rt_bulk_dl_begin(ob);
        CUresult rc = (CUresult)1;
        if (dpin && rt_bulk_device_only(st, ob) && st->cu.stream)
            rc = rt_bulk_dma_enqueue(st, ob, dst, false, st->cu.stream, &queued);
        if (rc == CUDA_SUCCESS)
            err = rt_cuda_sync(st) == CUDA_SUCCESS ? NULL : "ERR_SESSION_POISONED fused bulk join failed";
        else if (stio_poison(rc, queued, 1)) {
            st->poisoned = true;
            err = "ERR_SESSION_POISONED fused bulk download failed";
        } else err = rt_bulk_dl_joined(st, ob, dst, dpin);
    }
    rt_bulk_free_hs(st, sink->hs, (size_t)sink->n_out);
    if (!err) rt_bulk_fused_reply(fd, id, ob);
    return err;
}

/* pipe / drain: D2H(previous) on d2h_stream || H2D(this) || compute(this); joins only the D2H (+ deferred H2D). */
static const char *rt_bulk_fused_pipe(RtState *st, int fd, uint64_t id, RtBulkScratch *bs, uint8_t *buf, bool pinned,
                                      char **toks, int ntoks, bool drain, int *at) {
    RtBulkPipe *q = &rt_bulk_pipe;
    bool had_prev = q->active, dl_async = false;
    CUevent h2d_ev = NULL;
    uint64_t h2d_epoch = 0;
    const char *err = had_prev ? rt_bulk_pipe_dl_start(st, &bs->ob, &dl_async) : NULL;
    if (!err && !drain) err = rt_bulk_fused_upload(st, &bs->b, buf, pinned, true, &h2d_ev, &h2d_epoch);
    bool ran = !err && !drain && !(err = rt_bulk_fused_plan(st, id, toks, ntoks, at));
    if (h2d_ev && !rt_bulk_join_ev(st, h2d_ev, h2d_epoch, false, false) && !err)
        err = "ERR_SESSION_POISONED pipelined upload join failed";
    if (!rt_bulk_pipe_dl_finish(st, dl_async) && !err) err = "ERR_SESSION_POISONED pipelined download join failed";
    if (ran) {
        RtPlanSink *sink = &((RtPlanScratch *)st->plan_scratch)->sink;
        uint64_t io[3 + RT_BULK_COUNT] = {6, (uint64_t)sink->n_out, st->comp_epoch};
        memcpy(io + 3, sink->hs, (size_t)sink->n_out * 8u);
        if (!err && w8e_bio_state_op(BIO_WRITE(st->slots), BIO_WRITE(q->hs), BIO_WRITE(io)) != (int64_t)sink->n_out)
            err = "ERR_INVALID_ARG pipelined output state commit failed";
        if (err) rt_bulk_free_hs(st, sink->hs, (size_t)sink->n_out);
        else {
            q->n = (size_t)sink->n_out;
            q->comp_recorded = st->is_cuda && rt_bulk_event(st, &q->comp_ev) &&
                               st->cu.cuEventRecord(q->comp_ev, st->cu.stream) == CUDA_SUCCESS;
            q->epoch = io[1];
            st->comp_epoch = io[2];
            q->active = true;
        }
    }
    if (!err) rt_bulk_fused_reply(fd, id, had_prev ? &bs->ob : NULL);
    return err;
}

/* Parse the fused verb's mode and fixed tokens, then serve it. */
static const char *rt_bulk_run_ul_dl(RtState *st, int fd, uint64_t id, char **toks, int ntoks, int *at) {
    int64_t sm = ntoks >= 1 ? bio_as_match_subcmd(BIO_TEXT(toks[0])) : 0;
    uint64_t uio[8] = {0};
    if (rt_bulk_pack_toks_parse(toks, ntoks, 3, ntoks, sm, uio, sizeof(uio)) != 0)
        return "ERR_PARSE expected UL_RUN_DL sync|pipe <size> <ticket> @<ulbuf> <plan> <ni> <in...> | drain";
    bool drain = ntoks == 1 && sm == 1, pinned = false;
    RtCompiledPlan *pl = (!drain && uio[3]) ? rt_plan_lookup(st, (int)(int64_t)uio[4]) : NULL;
    if (pl && (pl->n_outputs <= 0 || (unsigned)pl->n_outputs > RT_BULK_COUNT))
        return "ERR_INVALID_ARG plan output count is outside the bulk protocol limits";
    if (!rt_bulk_arena_out.base) return "ERR_INVALID_ARG bulk arena is not reserved";
    if (!rt_bulk_d2h_drain(st)) return "ERR_SESSION_POISONED pending async download failed";
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    uint8_t *buf = NULL;
    const char *err = !bs     ? "ERR_OOM fused bulk scratch allocation failed"
                      : drain ? NULL
                              : rt_bulk_fused_input(st, toks + 1, &bs->b, &buf, &pinned);
    if (!err) err = sm == 3 ? rt_bulk_fused_sync(st, fd, id, bs, buf, pinned, pl, uio[5], toks + 4, ntoks - 4, at)
                            : rt_bulk_fused_pipe(st, fd, id, bs, buf, pinned, toks + 4, ntoks - 4, drain, at);
    /* No copy may still use host memory once the client learns of the failure. */
    if (err && st->is_cuda && !st->poisoned && (rt_cuda_sync(st) != CUDA_SUCCESS || !rt_streams_sync_copy(st)))
        st->poisoned = true;
    return err;
}

static const char *rt_bulk_reserve_rpc(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    uint64_t rio[8] = {0}, uid = 0;
    bool ok = rt_bulk_pack_toks_parse(toks, ntoks, 1, ntoks, 0, rio, sizeof(rio)) == 0;
    int64_t sc = (ok && ntoks >= 1) ? bio_as_match_subcmd(BIO_TEXT(toks[0])) : 0;
    if (sc < 5 || sc > 7) return "ERR_PARSE expected UPLOAD_MULTI_RESERVE in|out|ulbuf [cap]";
    if (sc == 5 && !rt_bulk_ulbuf_open(st, &uid, (size_t)rio[2]))
        return "ERR_UNSUPPORTED bulk upload buffer unavailable";
    if (sc != 5 && !rt_bulk_arena_open(st, sc == 6, (size_t)rio[2])) return "ERR_UNSUPPORTED bulk arena unavailable";
    if (sc == 5) send_ok_u64(fd, id, uid);
    else send_ok(fd, id, NULL);
    return NULL;
}

/* Slow-path bulk verb dispatcher (classified by bio_as_match_verb) */
RT_NOINLINE static bool rt_bulk_dispatch(RtState *st, int fd, uint64_t id, const char *verb, char *rest) {
    int64_t vm = bio_as_match_verb(BIO_TEXT(verb));
    if (vm == 0) return false;
    int kind = (int)(vm & 15), at = 0;
    const char *err = NULL;
    if (st->is_inproc || st->is_metal) err = "ERR_UNSUPPORTED bulk RPC requires a CPU or CUDA daemon";
    else if (st->cu.is_capturing) err = "ERR_CAPTURE bulk I/O is not allowed during CUDA Graph capture";
    else {
        char *toks[RT_BULK_COUNT];
        int ntoks = split_ws(rest, toks, RT_BULK_COUNT);
        if (kind >= 2) rt_bulk_stage_abort(st);
        if (st->poisoned) err = "ERR_SESSION_POISONED abandoned staged bulk update";
        else switch (kind) {
        case 2: err = rt_bulk_download_exec(st, fd, id, toks, ntoks, 0); break;
        case 3: err = rt_bulk_download_exec(st, fd, id, toks, ntoks, 1); break;
        case 4: err = rt_bulk_download_exec(st, fd, id, toks, ntoks, 2); break;
        case 5: err = rt_bulk_download_wait(st, fd, id, toks, ntoks); break;
        case 6: err = rt_bulk_download_exec(st, fd, id, toks, ntoks, 3); break;
        case 7: err = rt_bulk_reserve_rpc(st, fd, id, toks, ntoks); break;
        case 8:
            rt_bulk_ulbuf_reap(st);
            err = rt_bulk_profile_rpc(fd, id, toks, ntoks);
            break;
        case 9: err = rt_bulk_run_ul_dl(st, fd, id, toks, ntoks, &at); break;
        default:
            err = rt_bulk_upload(st, fd, id, toks, ntoks, ((vm >> 6) & 1) != 0, ((vm >> 7) & 1) != 0,
                                 (RtBulkLane)((vm >> 4) & 3));
        }
    }
    if (err) rt_bulk_error(fd, id, at, err);
    return true;
}

#undef BIO_READ
#undef BIO_WRITE
#undef BIO_TEXT
#undef BIO_ENTRIES
#endif /* ALIEN_ML_RT_BULK_IO_H */
