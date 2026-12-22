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

#include <stddef.h>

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
#define RT_PIN_PORTABLE 1u
#define RT_BULK_TEXT_MAX (64u * 1024u)
#define RT_BULK_DL_INLINE (32u * 1024u)
#define RT_BULK_SCATTER_CHUNK 8192u
#define RT_BULK_SCATTER_THREADS 256u
#define RT_BULK_BATCH_MAX 4u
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
#define RT_BULK_PARAM_ROWS 8u
#define RT_BULK_PARAM_DATA (8u + 16u * RT_BULK_PARAM_ROWS)
#define RT_BULK_SCATTER_ROWS (RT_BULK_COUNT + RT_BULK_INLINE / RT_BULK_SCATTER_CHUNK)
#define RT_BULK_SCATTER_CAP (RT_BULK_INLINE + 16u * RT_BULK_SCATTER_ROWS + 7u)

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_bulk_io_ptx.h"
#endif

    /* ---------------------------------------------------------------------------
     * Pinned flat C-ABI structs shared with rt_bulk_io_leaves.aln
     * ------------------------------------------------------------------------- */
    typedef struct {
    int order;
    struct { int type, id; } src, dst;
    unsigned int flags;
} RtBulkCopyAttrs;
_Static_assert(sizeof(RtBulkCopyAttrs) == 24, "CUDA batch copy attribute layout");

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
    uint64_t slot_id, dev_ptr, nbytes;
    int64_t numel, dtype;
    uint64_t flags, last_use_epoch;
} RtBulkSlotMeta;

typedef struct {
    RtBulkEntry entries[RT_BULK_COUNT];
    uint32_t hash_scr[512];
    uint64_t parse_total_size, parse_into;
    size_t count, size;
} RtBulkBatch;

typedef struct {
    uint64_t entry_idx, slot_off, buf_off, copy_len;
} RtBulkStageSlice;
typedef struct {
    uint64_t active, registered, lru_tick;
} RtBulkUlBufDesc;
typedef struct {
    uint64_t prepare, slots, copy, publish, calls, pinned;
} RtBulkTiming;

typedef struct {
    CUdeviceptr dsts[RT_BULK_COUNT];
    CUdeviceptr srcs[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT];
    uint64_t count;
    int64_t need_comp_wait, need_d2h_wait;
} RtBulkDmaLists;

typedef struct {
    uint64_t buf_addr, comp_any_epoch, comp_done_epoch, d2h_cnt;
    uint64_t d2h_handles[RT_BULK_COUNT];
    uint64_t slot_epochs[RT_BULK_COUNT];
} RtBulkOverlapCfg;

_Static_assert(sizeof(RtDtype) == 4 && sizeof(void *) == 8 && sizeof(size_t) == 8 && sizeof(CUdeviceptr) == 8,
               "64-bit bulk ABI assumptions");
_Static_assert(sizeof(RtBulkEntry) == 56 && offsetof(RtBulkEntry, dev_ptr) == 8 && offsetof(RtBulkEntry, dt) == 48 &&
                   offsetof(RtBulkEntry, flags) == 52,
               "BioEntry layout");
_Static_assert(sizeof(RtBulkSlotMeta) == 56 && offsetof(RtBulkSlotMeta, last_use_epoch) == 48, "BioSlotMeta layout");
_Static_assert(offsetof(RtBulkBatch, hash_scr) == 14336 && offsetof(RtBulkBatch, parse_total_size) == 16384 &&
                   offsetof(RtBulkBatch, parse_into) == 16392,
               "RtBulkBatch parse prefix layout");
_Static_assert(sizeof(RtBulkStageSlice) == 32 && sizeof(RtBulkUlBufDesc) == 24 && sizeof(RtBulkTiming) == 48,
               "BioStageSlice/UlBufDesc/Timing layout");
_Static_assert(sizeof(RtBulkDmaLists) == 6168 && offsetof(RtBulkDmaLists, srcs) == 2048 &&
                   offsetof(RtBulkDmaLists, sizes) == 4096 && offsetof(RtBulkDmaLists, count) == 6144,
               "BioDmaLists layout");
_Static_assert(sizeof(RtBulkOverlapCfg) == 4128 && offsetof(RtBulkOverlapCfg, d2h_handles) == 32 &&
                   offsetof(RtBulkOverlapCfg, slot_epochs) == 2080,
               "BioOverlapCfg layout");

#ifndef ALIEN_ML_HAVE_W3A_LEAVES
#error "ext/ml/rt_bulk_io.h requires -DALIEN_ML_HAVE_W3A_LEAVES + rt_bulk_io_leaves.o"
#endif
extern int64_t bio_as_parse_header(const uint8_t *buf, int64_t len, int64_t total_size);
extern int64_t bio_as_parse_batch(const uint8_t *head, int64_t head_len, const uint8_t *metas, int64_t metas_len,
                                  uint8_t *ents_scr, int64_t ents_scr_len);
extern int64_t bio_as_describe(const uint8_t *metas, int64_t metas_len, uint8_t *ents, int64_t ents_len);
extern int64_t bio_as_emit_metadata(const uint8_t *ents, int64_t ents_len, uint8_t *buf, int64_t buf_len);
extern int64_t bio_as_decode_septets(const uint8_t *tok, int64_t tok_len, uint8_t *out, int64_t out_len, int64_t n);
extern int64_t bio_as_device_only(const uint8_t *ents, int64_t ents_len);
extern int64_t bio_as_build_scatter(const uint8_t *ents, int64_t ents_len, uint8_t *host, int64_t host_len,
                                    int64_t sz_pay);
extern int64_t bio_as_param_fits(const uint8_t *ents, int64_t ents_len);
extern int64_t bio_as_pack_param_block(const uint8_t *ents, int64_t ents_len, const uint8_t *src, int64_t src_len,
                                       uint8_t *blk_cur, int64_t blk_cur_len);
extern int64_t bio_as_build_dma_lists(const uint8_t *ents, int64_t ents_len, uint8_t *out, int64_t out_len,
                                      int64_t buf_addr, int64_t upload);
extern int64_t bio_as_plan_h2d_overlap(const uint8_t *ents, int64_t ents_len, const uint8_t *cfg, int64_t cfg_len,
                                       uint8_t *out, int64_t out_len);
extern int64_t bio_as_plan_stage_slices(const uint8_t *ents, int64_t ents_len, uint8_t *slices, int64_t slices_len,
                                        int64_t done, int64_t upto);
extern int64_t bio_as_arena_pin_cap(int64_t want, int64_t registered);
extern int64_t bio_as_pin_cap(int64_t want, int64_t cur_cap);
extern int64_t bio_as_prealloc_target(int64_t want, int64_t cur_pre);
extern int64_t bio_as_ulbuf_victim(const uint8_t *descs, int64_t descs_len, int64_t skip_idx);
extern int64_t bio_as_parse_ok_first_handle(const uint8_t *resp, int64_t resp_len);
extern int64_t bio_as_fmt_handles_reply(const uint8_t *ents, int64_t ents_len, uint8_t *out, int64_t out_len,
                                        int64_t req_id, int64_t mode);
extern int64_t bio_as_fmt_fused_reply(const uint8_t *ents, int64_t ents_len, uint8_t *out, int64_t out_len,
                                      int64_t fsize, int64_t stamp);
extern int64_t bio_as_fmt_profile(const uint8_t *timings, int64_t timings_len, uint8_t *out, int64_t out_len);
extern int64_t bio_as_check_pipe_conflict(const uint8_t *ents, int64_t ents_len, const uint8_t *pipe_hs,
                                          int64_t pipe_hs_len, uint8_t *scr, int64_t scr_len);
extern int64_t bio_as_stage_guard_flags(const uint8_t *verb, int64_t verb_len);
extern int64_t bio_as_match_verb(const uint8_t *verb, int64_t verb_len);
extern int64_t bio_as_match_subcmd(const uint8_t *tok, int64_t tok_len);

/* ---------------------------------------------------------------------------
 * Daemon-single-threaded state (never used by multi-session FFI library)
 * ------------------------------------------------------------------------- */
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
static RtBulkTiming rt_bulk_timing[2];
static bool rt_bulk_profile;
static struct {
    bool armed;
    uint64_t h;
    size_t bytes;
} rt_bulk_prefetch;
_Alignas(64) static uint8_t rt_bulk_text_buf[RT_BULK_TEXT_MAX];
static const char RT_BULK_PIPE_NA[] = "-";

/* Use explicit endian loads/stores even when a descriptor is not naturally aligned. */
static uint64_t rt_bulk_get64(const uint8_t *p) {
    return rt_device_le32(p) | ((uint64_t)rt_device_le32(p + 4) << 32);
}
static void rt_bulk_put64(uint8_t *p, uint64_t v) {
    for (unsigned i = 0; i < 8u; ++i)
        p[i] = (uint8_t)(v >> (8u * i));
}
/* Only immediate invalid-value / unsupported errors can be retried after a clean join. */
static bool rt_bulk_cuda_rejected(CUresult rc) {
    return rc == 1 || rc == 801;
}

static RtBulkSlotMeta rt_bulk_slot_meta(const RtSlot *s) {
    if (!s) return (RtBulkSlotMeta){0, 0, 0, 0, -1, 0, 0};
    uint64_t fl = (s->is_cuda ? 1u : 0u) | ((s->is_mmap || rt_slot_is_readonly(s) || s->is_kv_pool) ? 2u : 0u);
    return (RtBulkSlotMeta){
        (uint64_t)(uintptr_t)s, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes, s->numel, (int64_t)s->dtype, fl,
        s->last_use_epoch};
}

/* True when every non-empty tensor in the batch lives on the CUDA device. */
static bool rt_bulk_device_only(const RtState *st, const RtBulkBatch *b) {
    return st->is_cuda &&
           bio_as_device_only((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry))) != 0;
}

/* ---------------------------------------------------------------------------
 * Arena & CUDA resource lifecycle
 * ------------------------------------------------------------------------- */
static void rt_bulk_arena_close(RtBulkArena *a, bool drained) {
    if (a->base && (!a->registered || (drained && rt_bulk_stage.unreg(a->base) == CUDA_SUCCESS)))
        (void)munmap(a->base, RT_BULK_ARENA_SIZE);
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

/* Release after draining the active stream and while the CUDA driver/context are still live. */
static void rt_bulk_cleanup(RtState *st) {
    if (st->is_inproc) return;
    RtBulkStage *p = &rt_bulk_stage;
    bool can_cu = !st->is_cuda || (st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck);
    bool drained = can_cu && rt_bulk_d2h_drain(st);
    if (drained && st->is_cuda) drained = rt_streams_sync_copy(st);
    if (drained && st->is_cuda) drained = rt_cuda_sync(st) == CUDA_SUCCESS;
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
        if (p->stage_event) (void)st->cu.cuEventDestroy_v2(p->stage_event);
        for (unsigned i = 0; i < 2u; ++i)
            if (p->pipe_ev[i]) (void)st->cu.cuEventDestroy_v2(p->pipe_ev[i]);
        if (st->is_cuda && st->cu.cuEventDestroy_v2) {
            if (rt_bulk_pipe.comp_ev) (void)st->cu.cuEventDestroy_v2(rt_bulk_pipe.comp_ev);
            if (rt_bulk_pipe.dl_ev) (void)st->cu.cuEventDestroy_v2(rt_bulk_pipe.dl_ev);
        }
    }
    rt_bulk_pipe = (RtBulkPipe){0};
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
    rt_bulk_ulbuf_seq = rt_bulk_ulbuf_lru = rt_bulk_ring_ticket = 0;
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
    if (st->is_inproc || st->poisoned || !st->is_cuda || st->cu.is_capturing ||
        (upload ? !st->cu.cuMemcpyHtoDAsync_v2 : !st->cu.cuMemcpyDtoHAsync_v2))
        return NULL;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->alloc || !p->release) return NULL;
    int64_t cap_r = bio_as_pin_cap((int64_t)want, (int64_t)p->cap);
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

/* Pre-allocate 2 MiB tmpfs THP hugepages via fallocate BEFORE any 4 KiB fault or pwrite can split
 * them, so cuMemHostRegister pins contiguous 2 MiB DMA segments (PCIe line-rate H2D/D2H). Best-effort:
 * falls back cleanly to standard 4 KiB memfd pages on ENOSYS/EOPNOTSUPP/ENOSPC or CPU-only daemons. */
static void rt_bulk_arena_prealloc(const RtState *st, int fd, size_t *prealloc, size_t want) {
#if defined(__linux__) && defined(SYS_fallocate)
    if (!st->is_cuda || fd < 0) return;
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->arena_prealloc) {
        const char *e = getenv("ALIEN_ML_BULK_PREALLOC");
        p->arena_prealloc = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (p->arena_prealloc >= 2) return;
    int64_t tgt = bio_as_prealloc_target((int64_t)want, (int64_t)*prealloc);
    if (tgt > 0 && syscall(SYS_fallocate, fd, 0, (off_t)*prealloc, (off_t)((size_t)tgt - *prealloc)) == 0)
        *prealloc = (size_t)tgt;
#else
    (void)st;
    (void)fd;
    (void)prealloc;
    (void)want;
#endif
}

static bool rt_bulk_memfd_open_sealed(RtState *st, const char *mfd_tag, const char *link_name, size_t hint_cap,
                                      RtBulkArena *out) {
#if defined(__linux__) && defined(MFD_ALLOW_SEALING) && defined(F_ADD_SEALS)
    int fd = memfd_create(mfd_tag, MFD_CLOEXEC | MFD_ALLOW_SEALING);
    if (fd < 0) return false;
    void *base = MAP_FAILED;
    size_t pre = 0;
    char target[64];
    snprintf(target, sizeof(target), "/proc/%ld/fd/%d", (long)getpid(), fd);
    if (fchmod(fd, 0600) == 0 && ftruncate(fd, RT_BULK_ARENA_SIZE) == 0) {
        rt_bulk_arena_prealloc(st, fd, &pre, hint_cap > 0 ? hint_cap + RT_BULK_TICKET : RT_BULK_PREALLOC_INIT);
        if (fcntl(fd, F_ADD_SEALS, F_SEAL_SHRINK | F_SEAL_GROW | F_SEAL_SEAL) == 0) {
            base = mmap(NULL, RT_BULK_ARENA_SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
#if defined(MADV_HUGEPAGE)
            if (base != MAP_FAILED && st->is_cuda) {
                RtBulkStage *p = &rt_bulk_stage;
                if (!p->arena_prealloc) {
                    const char *e = getenv("ALIEN_ML_BULK_PREALLOC");
                    p->arena_prealloc = (e && strcmp(e, "0") == 0) ? 2 : 1;
                }
                if (p->arena_prealloc == 1) (void)madvise(base, RT_BULK_ARENA_SIZE, MADV_HUGEPAGE);
            }
#endif
            if (base != MAP_FAILED && symlinkat(target, st->dir_fd, link_name) == 0) {
                out->fd = fd;
                out->base = (uint8_t *)base;
                out->prealloc = pre;
                return true;
            }
        }
    }
    if (base != MAP_FAILED) (void)munmap(base, RT_BULK_ARENA_SIZE);
    close(fd);
#else
    (void)st;
    (void)mfd_tag;
    (void)link_name;
    (void)hint_cap;
    (void)out;
#endif
    return false;
}

/* A sealed memfd acts like tmpfs but cannot be resized through the peer's descriptor. On CUDA
 * daemons, pre-allocate 2 MiB tmpfs THP pages before sealing so DMA runs at PCIe line rate. */
static bool rt_bulk_arena_open(RtState *st, bool upload, size_t hint_cap) {
    RtBulkArena *a = upload ? &rt_bulk_arena_in : &rt_bulk_arena_out;
    if (a->base) {
        if (hint_cap > 0) rt_bulk_arena_prealloc(st, a->fd, &a->prealloc, hint_cap + RT_BULK_TICKET);
        return true;
    }
    return rt_bulk_memfd_open_sealed(st, "alien-ml-bulk", upload ? RT_BULK_ARENA_IN : RT_BULK_ARENA_OUT, hint_cap, a);
}

/* Reclaim any per-UlBuf memfd whose session symlink was unlinked by rt-ul-buf-free.
 * Skip while capturing a CUDA Graph so a registered arena is never dropped without unpinning. */
static void rt_bulk_ulbuf_reap(RtState *st) {
    if (st->dir_fd < 0 || st->cu.is_capturing) return;
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
        RtBulkUlBuf *u = &rt_bulk_ulbufs[i];
        struct stat sb;
        if (!u->active || (fstatat(st->dir_fd, u->name, &sb, AT_SYMLINK_NOFOLLOW) == 0 || errno != ENOENT)) continue;
        bool drained = !(u->arena.registered && st->is_cuda && !st->poisoned) ||
                       (rt_streams_sync_copy(st) && rt_cuda_sync(st) == CUDA_SUCCESS);
        rt_bulk_arena_close(&u->arena, drained);
        memset(u, 0, sizeof(*u));
        u->arena.fd = -1;
    }
}

/* Allocate a fresh caller-owned sealed memfd for one UlBuf, completely isolated from other UlBufs. */
static bool rt_bulk_ulbuf_open(RtState *st, uint64_t *out_id, size_t hint_cap) {
    rt_bulk_ulbuf_reap(st);
    RtBulkUlBuf *slot = NULL;
    for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i)
        if (!rt_bulk_ulbufs[i].active) {
            slot = &rt_bulk_ulbufs[i];
            break;
        }
    if (!slot) return false;
    uint64_t uid = ++rt_bulk_ulbuf_seq;
    char name[40];
    snprintf(name, sizeof(name), "bulk-ulbuf-%" PRIu64 ".bin", uid);
    RtBulkArena a = {.fd = -1};
    if (!rt_bulk_memfd_open_sealed(st, "alien-ml-ulbuf", name, hint_cap, &a)) return false;
    memset(slot, 0, sizeof(*slot));
    slot->arena = a;
    slot->id = uid;
    slot->lru_tick = ++rt_bulk_ulbuf_lru;
    memcpy(slot->name, name, sizeof(slot->name));
    slot->active = true;
    *out_id = uid;
    return true;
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
    int64_t cap_r = bio_as_arena_pin_cap((int64_t)want, (int64_t)a->registered);
    if (cap_r == 0) return true;
    rt_bulk_cuda_probe(st);
    RtBulkStage *p = &rt_bulk_stage;
    if (!p->arena_pin) {
        const char *e = getenv("ALIEN_ML_BULK_PIN_ARENA");
        p->arena_pin = !e ? 1 : strcmp(e, "0") == 0 ? 2 : strcmp(e, "pageable") == 0 ? 3 : 1;
    }
    if (p->arena_pin >= 2 || !p->reg || !p->unreg) return false;
    if (is_ulbuf && !a->registered) {
        RtBulkUlBufDesc descs[RT_BULK_ULBUF_MAX];
        int64_t skip = -1;
        for (unsigned i = 0; i < RT_BULK_ULBUF_MAX; ++i) {
            if (&rt_bulk_ulbufs[i].arena == a) skip = (int64_t)i;
            descs[i] = (RtBulkUlBufDesc){rt_bulk_ulbufs[i].active ? 1u : 0u,
                                         rt_bulk_ulbufs[i].arena.registered ? 1u : 0u, rt_bulk_ulbufs[i].lru_tick};
        }
        int64_t vr = bio_as_ulbuf_victim((const uint8_t *)descs, (int64_t)sizeof(descs), skip);
        unsigned pinned_n = (unsigned)(vr >> 8), vic = (unsigned)(vr & 255);
        if (pinned_n >= RT_BULK_ULBUF_PIN_MAX && vic < RT_BULK_ULBUF_MAX) {
            if (!rt_streams_sync_copy(st) || rt_cuda_sync(st) != CUDA_SUCCESS ||
                p->unreg(rt_bulk_ulbufs[vic].arena.base) != CUDA_SUCCESS)
                return false;
            rt_bulk_ulbufs[vic].arena.registered = 0;
        }
    }
    rt_bulk_arena_prealloc(st, a->fd, &a->prealloc, (size_t)cap_r);
    if (a->registered && p->unreg(a->base) != CUDA_SUCCESS) return false;
    a->registered = 0;
    if (p->reg(a->base, (size_t)cap_r, RT_PIN_PORTABLE) != CUDA_SUCCESS) return false;
    a->registered = (size_t)cap_r;
    return true;
}

/* Register only after validating the frame or output handles, once per lane at steady state. */
static bool rt_bulk_arena_pin(RtState *st, size_t want, bool upload) {
    return rt_bulk_arena_pin_one(st, upload ? &rt_bulk_arena_in : &rt_bulk_arena_out, want, upload, false);
}

/* ---------------------------------------------------------------------------
 * Single-tensor FD upload/download helpers (called from alien_ml_rt.c)
 * ------------------------------------------------------------------------- */
/* Read the second half while the first half is being transferred. Join both before either
 * half is overwritten, including if the second read or enqueue fails. */
static bool rt_bulk_upload_pair(RtState *st, CUdeviceptr dst, size_t size, int fd, uint8_t *buf, bool *cuda_err) {
    const size_t half = RT_IO_CHUNK_BYTES / 2u;
    size_t a = size < half ? size : half, b = size - a;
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
    size_t a = size < half ? size : half, b = size - a;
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
    uint8_t *tmp = pinned ? pinned : (uint8_t *)malloc(chunk);
    if (!tmp) return false;
    bool ok = true;
    for (size_t off = 0; off < size;) {
        size_t n = (size - off) < chunk ? (size - off) : chunk;
        if (pinned && size > RT_BULK_CAP) {
            if (!rt_bulk_upload_pair(st, dst + off, n, fd, tmp, cuda_err)) { ok = false; break; }
            off += n;
            continue;
        }
        if (!rt_read_fd_exact(fd, tmp, n)) { ok = false; break; }
        CUresult rc = pinned ? st->cu.cuMemcpyHtoDAsync_v2(dst + off, tmp, n, st->cu.stream)
                             : rt_cuda_upload_bytes_cap_safe(st, dst + off, tmp, n);
        if ((!pinned ? false : rt_cuda_sync(st) != CUDA_SUCCESS) || rc != CUDA_SUCCESS) {
            *cuda_err = true;
            ok = false;
            break;
        }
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
    uint8_t *tmp = pinned ? pinned : (uint8_t *)malloc(chunk);
    if (!tmp) return false;
    CUevent first = NULL;
    if (pinned && size > RT_BULK_CAP && st->cu.cuEventCreate(&first, 2u) != CUDA_SUCCESS) first = NULL;
    bool ok = true;
    for (size_t off = 0; off < size;) {
        size_t n = (size - off) < chunk ? (size - off) : chunk;
        if (first) {
            if (!rt_bulk_download_pair(st, src + off, n, fd, tmp, first)) { ok = false; break; }
            off += n;
            continue;
        }
        CUresult rc = pinned ? st->cu.cuMemcpyDtoHAsync_v2(tmp, src + off, n, st->cu.stream)
                             : st->cu.cuMemcpyDtoH_v2(tmp, src + off, n);
        if ((!pinned ? false : rt_cuda_sync(st) != CUDA_SUCCESS) || rc != CUDA_SUCCESS ||
            !rt_write_file_all(fd, tmp, n)) {
            ok = false;
            break;
        }
        off += n;
    }
    if (first) (void)st->cu.cuEventDestroy_v2(first);
    if (!pinned) free(tmp);
    return ok;
}

/* ---------------------------------------------------------------------------
 * Wire parsing & metadata wrappers (delegated to bio_as_*)
 * ------------------------------------------------------------------------- */
static const char *rt_bulk_parse_err(int64_t r) {
    static const char *const tbl[] = {NULL,
                                      "ERR_PARSE invalid bulk header",
                                      "ERR_PARSE invalid bulk count",
                                      "ERR_PARSE truncated bulk descriptors",
                                      "ERR_INVALID_ARG invalid bulk dtype/reserved",
                                      "ERR_INVALID_ARG bulk numel overflow",
                                      "ERR_INVALID_ARG invalid bulk byte offset/length",
                                      "ERR_INVALID_ARG new upload has a target handle",
                                      "ERR_STALE_HANDLE stale bulk upload target",
                                      "ERR_INVALID_ARG invalid bulk upload target",
                                      "ERR_INVALID_ARG duplicate bulk upload target",
                                      "ERR_INVALID_ARG trailing bulk bytes"};
    int64_t k = -r;
    return (k >= 1 && (size_t)k < sizeof(tbl) / sizeof(tbl[0])) ? tbl[k] : "ERR_PARSE invalid bulk header";
}

/* Validate the entire private snapshot before allocating or mutating anything. */
static const char *rt_bulk_parse(RtState *st, const uint8_t *head, size_t head_len, size_t size, bool into,
                                 RtBulkBatch *b) {
    int64_t cnt = bio_as_parse_header(head, (int64_t)head_len, (int64_t)size);
    if (cnt < 0) return rt_bulk_parse_err(cnt);
    RtBulkSlotMeta metas[RT_BULK_COUNT];
    if (into) {
        if (head_len < 8u + (size_t)cnt * RT_BULK_DESC) return rt_bulk_parse_err(-3);
        for (int64_t i = 0; i < cnt; ++i)
            metas[i] =
                rt_bulk_slot_meta(rt_lookup_handle_raw(st, rt_bulk_get64(head + 8u + (size_t)i * RT_BULK_DESC + 24u)));
    }
    b->parse_total_size = (uint64_t)size;
    b->parse_into = into ? 1u : 0u;
    int64_t r = bio_as_parse_batch(head, (int64_t)head_len, (const uint8_t *)metas,
                                   (int64_t)((size_t)(into ? cnt : 0) * sizeof(metas[0])), (uint8_t *)b, 16400);
    if (r < 0) return rt_bulk_parse_err(r);
    b->count = (size_t)r;
    return NULL;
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

/* ---------------------------------------------------------------------------
 * Unified CUDA DMA submission & small-upload ring / scatter / param-block
 * ------------------------------------------------------------------------- */
static CUresult rt_bulk_submit_dma(RtState *st, RtBulkDmaLists *dl, bool upload, CUstream stream, bool allow_batch,
                                   bool *queued) {
    *queued = false;
    if (!dl->count) return CUDA_SUCCESS;
    if (allow_batch && dl->count > 1u && rt_bulk_stage.copy_batch) {
        RtBulkCopyAttrs attr = {.order = 1};
        size_t first = 0;
        CUresult rc =
            rt_bulk_stage.copy_batch(dl->dsts, dl->srcs, dl->sizes, (size_t)dl->count, &attr, &first, 1, stream);
        if (rc == CUDA_SUCCESS || !rt_bulk_cuda_rejected(rc)) {
            *queued = true;
            return rc;
        }
        rt_bulk_stage.copy_batch = NULL;
    }
    for (uint64_t i = 0; i < dl->count; ++i) {
        CUresult rc =
            upload
                ? st->cu.cuMemcpyHtoDAsync_v2(dl->dsts[i], (const void *)(uintptr_t)dl->srcs[i], dl->sizes[i], stream)
                : st->cu.cuMemcpyDtoHAsync_v2((void *)(uintptr_t)dl->dsts[i], dl->srcs[i], dl->sizes[i], stream);
        if (rc != CUDA_SUCCESS) return rc;
        *queued = true;
    }
    return CUDA_SUCCESS;
}

/* Enqueue every non-empty tensor of a device-only batch between pinned host memory and the device on one
 * stream, as one batched copy when available. *queued reports whether any copy may have started. */
static CUresult rt_bulk_dma_enqueue(RtState *st, const RtBulkBatch *b, uint8_t *buf, bool upload, CUstream s,
                                    bool *queued) {
    RtBulkDmaLists dl;
    if (bio_as_build_dma_lists((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)), (uint8_t *)&dl,
                               (int64_t)sizeof(dl), (int64_t)(uint64_t)(uintptr_t)buf, upload ? 1 : 0) < 0)
        return (CUresult)1;
    return rt_bulk_submit_dma(st, &dl, upload, s, true, queued);
}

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
        r->host = (uint8_t *)host;
        if (st->cu.cuMemAlloc_v2(&r->dev, RT_BULK_SCATTER_CAP) != CUDA_SUCCESS) {
            r->dev = 0;
            return false;
        }
        if (st->cu.cuEventCreate(&r->ev, 2u) != CUDA_SUCCESS) {
            r->ev = NULL;
            return false;
        }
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

/* Transfer the slot's payload and its private address table in one DMA, then scatter on the GPU.
 * An untrusted peer never supplies a device pointer or extent: the table is built here. */
static CUresult rt_bulk_scatter(RtState *st, const RtBulkSlotBuf *r, const RtBulkBatch *b, size_t payload,
                                bool *queued) {
    int64_t sr =
        bio_as_build_scatter((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)), r->host,
                             (int64_t)RT_BULK_SCATTER_CAP, (int64_t)(((uint64_t)b->size << 32) | (uint64_t)payload));
    if (sr < 0) return (CUresult)1;
    unsigned int n = (unsigned int)((uint64_t)sr >> 32);
    size_t table = (size_t)((uint64_t)sr & 0xffffffffu);
    if (!n) return CUDA_SUCCESS;
    CUdeviceptr dev = r->dev, tbl = r->dev + table;
    void *args[] = {&dev, &tbl};
    CUresult rc = st->cu.cuMemcpyHtoDAsync_v2(r->dev, r->host, table + 16u * n, st->cu.stream);
    if (rc != CUDA_SUCCESS) return rc;
    *queued = true;
    rc = st->cu.cuLaunchKernel(rt_bulk_stage.scatter_fn, n, 1u, 1u, RT_BULK_SCATTER_THREADS, 1u, 1u, 0, st->cu.stream,
                               args, NULL);
    if (rc == CUDA_SUCCESS) st->cuda_launches++;
    return rc;
}

/* Launch the parameter-block kernel for every block of rows: the driver snapshots each block at
 * launch, so this path needs no pinned slot and no completion event. Chunks stay 8-byte aligned. */
static CUresult rt_bulk_param_upload(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool *queued) {
    _Alignas(8) uint8_t blk_cur[RT_BULK_PARAM_BYTES + 16u];
    memset(blk_cur + RT_BULK_PARAM_BYTES, 0, 16u);
    for (;;) {
        int64_t rows = bio_as_pack_param_block((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                               buf, (int64_t)b->size, blk_cur, (int64_t)sizeof(blk_cur));
        if (rows < 0) return (CUresult)1;
        if (rows == 0) return CUDA_SUCCESS;
        void *args[] = {blk_cur};
        CUresult rc = st->cu.cuLaunchKernel(rt_bulk_stage.param_fn, (unsigned int)rows, 1u, 1u, 128u, 1u, 1u, 0,
                                            st->cu.stream, args, NULL);
        if (rc != CUDA_SUCCESS) return rc;
        *queued = true;
        st->cuda_launches++;
    }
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
    if (p->param_fn && bio_as_param_fits((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)))) {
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
    if (scatter) {
        rc = rt_bulk_scatter(st, r, b, payload, queued);
        if (rc != CUDA_SUCCESS) p->scatter_fn = NULL;
    } else {
        RtBulkDmaLists dl;
        (void)bio_as_build_dma_lists((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                     (uint8_t *)&dl, (int64_t)sizeof(dl),
                                     (int64_t)((uint64_t)(uintptr_t)r->host - (uint64_t)payload), 1);
        bool allow_batch = dl.count > 1u && (b->size - payload) / dl.count >= 32768u;
        rc = rt_bulk_submit_dma(st, &dl, true, st->cu.stream, allow_batch, queued);
    }
    if (rc == CUDA_SUCCESS && *queued) {
        rc = st->cu.cuEventRecord(r->ev, st->cu.stream);
        r->busy = rc == CUDA_SUCCESS;
        r->stream = st->cu.stream;
        r->seq = ++p->seq;
    }
    return rc;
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
    bool device_only = rt_bulk_device_only(st, b);
    if (device_only && upload && b->size <= RT_BULK_INLINE && st->cu.stream && rt_bulk_ring_prepare(st)) {
        bool queued = false;
        CUresult r = rt_bulk_small_async(st, b, buf, &queued);
        if (r == CUDA_SUCCESS && (!st->has_user_streams || !queued || rt_cuda_sync(st) == CUDA_SUCCESS)) {
            if (queued && !st->has_user_streams) rt_bulk_note_queued(st, b);
            return NULL;
        }
        if (r == CUDA_SUCCESS) return "ERR_SESSION_POISONED bulk small upload join failed";
        bool joined = !queued || rt_cuda_sync(st) == CUDA_SUCCESS;
        if (!joined || (into && queued) || !rt_bulk_cuda_rejected(r)) st->poisoned = true;
        if (st->poisoned) return "ERR_SESSION_POISONED bulk small upload failed";
    }
    if (device_only && pinned && b->count > 1u && st->cu.stream && rt_bulk_stage.copy_batch) {
        bool q = false;
        CUresult r = rt_bulk_dma_enqueue(st, b, buf, upload, st->cu.stream, &q);
        CUresult sy = rt_cuda_sync(st);
        if (sy == CUDA_SUCCESS && r == CUDA_SUCCESS) return NULL;
        if (sy != CUDA_SUCCESS || st->poisoned || !rt_bulk_cuda_rejected(r)) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED bulk batch copy failed";
        }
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
            rc = upload ? (pinned ? st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, p, e->bytes, st->cu.stream)
                                  : st->cu.cuMemcpyHtoD_v2(s->dev_ptr, p, e->bytes))
                        : (pinned ? st->cu.cuMemcpyDtoHAsync_v2(p, s->dev_ptr, e->bytes, st->cu.stream)
                                  : st->cu.cuMemcpyDtoH_v2(p, s->dev_ptr, e->bytes));
            if (rc != CUDA_SUCCESS) break;
            queued = true;
        } else if (upload)
            memcpy(s->host_ptr, p, e->bytes);
        else if (s->is_mmap) {
            if (!rt_memcpy_sigbus_guarded(p, s->host_ptr, e->bytes)) return "ERR_IO bulk mmap read failed";
        } else
            memcpy(p, s->host_ptr, e->bytes);
    }
    if ((queued || rc != CUDA_SUCCESS) &&
        ((pinned && rt_cuda_sync(st) != CUDA_SUCCESS) || (!pinned && upload && !rt_bulk_join_pageable_upload(st))))
        return "ERR_SESSION_POISONED bulk DMA sync failed";
    if (rc == CUDA_SUCCESS) return NULL;
    if ((into && queued) || !rt_bulk_cuda_rejected(rc)) st->poisoned = true;
    return st->poisoned ? "ERR_SESSION_POISONED bulk copy failed" : "ERR_CUDA bulk copy rejected";
}

/* ---------------------------------------------------------------------------
 * Input acquisition, slot allocation, staged & pipelined upload
 * ------------------------------------------------------------------------- */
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

/* Locate private or shared input, and snapshot every byte that will be interpreted as metadata.
 * Read at most the descriptor table before allocating or pinning staging for legacy requests. */
static const char *rt_bulk_input(RtState *st, RtBulkLane lane, uint64_t ticket, uint64_t ulbuf_id, bool into,
                                 RtBulkBatch *b, uint8_t **buf, bool *pinned, const char *text) {
    if (lane == RT_BULK_TEXT) {
        if (b->size > RT_BULK_TEXT_MAX) return "ERR_INVALID_ARG bulk text frame exceeds 64 KiB";
        *pinned = false;
        *buf = rt_bulk_text_buf;
        if (bio_as_decode_septets((const uint8_t *)text, (int64_t)strlen(text), *buf, (int64_t)RT_BULK_TEXT_MAX,
                                  (int64_t)b->size) < 0)
            return "ERR_PARSE invalid bulk text frame";
        return rt_bulk_parse(st, *buf, b->size, b->size, into, b);
    }
    uint8_t head[RT_BULK_TABLE];
    size_t nhead = 8u;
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
        } else if (ulbuf_id > 0) {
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
    int64_t hc = bio_as_parse_header(head, 8, (int64_t)b->size);
    if (hc > 0) {
        nhead = 8u + (size_t)hc * RT_BULK_DESC;
        if (input < 0) memcpy(head + 8u, *buf + 8u, nhead - 8u);
        else if (!rt_read_fd_exact(input, head + 8u, nhead - 8u)) {
            close(input);
            return "ERR_IO truncated bulk upload metadata";
        }
    }
    const char *err = rt_bulk_parse(st, head, nhead, b->size, into, b);
    if (lane == RT_BULK_BLOB) {
        if (!err) {
            uint8_t *pin = rt_bulk_pin(st, b->size, true);
            *pinned = pin != NULL;
            *buf = pin ? pin : (uint8_t *)malloc(b->size);
            if (!*buf) err = "ERR_OOM bulk host buffer allocation failed";
            else {
                memcpy(*buf, head, nhead);
                if (!rt_read_fd_exact(input, *buf + nhead, b->size - nhead)) err = "ERR_IO truncated bulk upload";
            }
        }
        close(input);
    } else if (!err && lane == RT_BULK_SHARED) {
        *pinned =
            ul_arena ? rt_bulk_arena_pin_one(st, ul_arena, b->size, true, true) : rt_bulk_arena_pin(st, b->size, true);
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
        e->dev_ptr = e->slot->dev_ptr;
        e->flags = e->slot->is_cuda ? 1u : 0u;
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
    int64_t len = bio_as_fmt_handles_reply((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                           (uint8_t *)reply, (int64_t)sizeof(reply), (int64_t)id, 0);
    if (len <= 0 || !send_all(fd, reply, (size_t)len)) rt_bulk_unwind(st, b, allocated);
}

/* Join and forget a staged upload that will not be finished. The event outlives a stream the client
 * may have freed meanwhile. New slots are released; a target that may already hold part of the new
 * bytes poisons the session instead of exposing a torn in-place update. */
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

/* Called for every request: abandon a staged in-place update on unrelated verbs, drain
 * any in-flight async D2H before a verb that can free slots, sync, switch streams, or enter
 * graph capture, and reap unlinked per-UlBuf arenas on SYNC. */
static inline void rt_bulk_stage_guard(RtState *st, const char *verb) {
    int64_t fl = bio_as_stage_guard_flags((const uint8_t *)verb, (int64_t)strlen(verb));
    if (rt_bulk_pending.active && rt_bulk_pending.into && (fl & 1)) rt_bulk_stage_abort(st);
    if (rt_bulk_stage.d2h_pending && (fl & 2)) (void)rt_bulk_d2h_drain(st);
    if (fl & 4) rt_bulk_ulbuf_reap(st);
}

/* Enqueue copies for frame bytes [p->done, upto) from the registered arena (or memcpy on a CPU
 * daemon), then mark the point an abort must join. The last part joins before replying. */
static CUresult rt_bulk_stage_enqueue(RtState *st, RtBulkPending *p, const uint8_t *buf, size_t upto) {
    RtBulkStageSlice sl[RT_BULK_COUNT];
    int64_t ns = bio_as_plan_stage_slices((const uint8_t *)p->b.entries, (int64_t)(p->b.count * sizeof(RtBulkEntry)),
                                          (uint8_t *)sl, (int64_t)sizeof(sl), (int64_t)p->done, (int64_t)upto);
    if (ns <= 0) {
        if (upto > p->done) p->done = upto;
        return ns < 0 ? (CUresult)1 : CUDA_SUCCESS;
    }
    CUresult rc = CUDA_SUCCESS;
    for (int64_t i = 0; i < ns && rc == CUDA_SUCCESS; ++i) {
        const RtBulkEntry *e = &p->b.entries[sl[i].entry_idx];
        p->queued = true;
        if (e->slot->is_cuda)
            rc = st->cu.cuMemcpyHtoDAsync_v2(e->slot->dev_ptr + sl[i].slot_off, buf + sl[i].buf_off,
                                             (size_t)sl[i].copy_len, st->cu.stream);
        else
            memcpy((uint8_t *)e->slot->host_ptr + sl[i].slot_off, buf + sl[i].buf_off, (size_t)sl[i].copy_len);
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
    for (size_t i = 0; i < p->b.count; ++i)
        if (p->b.entries[i].bytes && rt_lookup_handle_raw(st, p->b.entries[i].handle) != p->b.entries[i].slot)
            return false;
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
    if (st->is_cuda && !rt_bulk_stage.stage_event &&
        st->cu.cuEventCreate(&rt_bulk_stage.stage_event, 2u) != CUDA_SUCCESS) {
        rt_bulk_stage.stage_event = NULL;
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

/* Serve one staged part. Intermediate parts reply "OK <id>" right after enqueueing. */
static void rt_bulk_stage_part(RtState *st, int fd, uint64_t id, uint64_t size, uint64_t ticket, uint64_t upto,
                               bool into) {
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
            p->active = false;
            if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
                rt_bulk_unwind(st, &p->b, p->allocated);
                err = "ERR_SESSION_POISONED staged bulk DMA sync failed";
            }
        }
    }
    if (err) rt_bulk_error(fd, id, err);
    else if (upto < size) send_ok(fd, id, NULL);
    else rt_bulk_reply_handles(st, fd, id, &p->b, p->allocated);
}

static uint8_t *rt_bulk_pipe_stage_ready(RtState *st, bool upload) {
    RtBulkStage *g = &rt_bulk_stage;
    uint8_t *stage = rt_bulk_pin(st, 2u * RT_BULK_PIPE_CHUNK, upload);
    for (unsigned i = 0; stage && i < 2u; ++i) {
        if (!g->pipe_ev[i] && st->cu.cuEventCreate(&g->pipe_ev[i], 2u) != CUDA_SUCCESS) g->pipe_ev[i] = NULL;
        if (!g->pipe_ev[i]) stage = NULL;
    }
    return stage;
}

static bool rt_bulk_pipe_eligible(const RtState *st, const RtBulkBatch *b, bool upload) {
    return rt_bulk_device_only(st, b) &&
           (upload ? st->cu.cuMemcpyHtoDAsync_v2 != NULL : st->cu.cuMemcpyDtoHAsync_v2 != NULL) &&
           rt_bulk_stage.arena_pin != 3 && b->size - (8u + b->count * RT_BULK_DESC) >= RT_BULK_PIPE_MIN;
}

/* Double-buffered pinned H2D from an unregistered upload arena: copies piece k into staging half
 * (k & 1) once that half's previous DMA has finished, then enqueues H2D async on st->cu.stream. */
static const char *rt_bulk_ul_pipe(RtState *st, const RtBulkBatch *b, const uint8_t *buf, bool into) {
    RtBulkStage *g = &rt_bulk_stage;
    uint8_t *stage = rt_bulk_pipe_stage_ready(st, true);
    if (!stage) return RT_BULK_PIPE_NA;
    CUresult rc = CUDA_SUCCESS;
    unsigned k = 0;
    bool queued = false;
    for (size_t i = 0; i < b->count && rc == CUDA_SUCCESS; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        for (size_t off = 0; off < e->bytes && rc == CUDA_SUCCESS; off += RT_BULK_PIPE_CHUNK, ++k) {
            size_t n = (e->bytes - off) < RT_BULK_PIPE_CHUNK ? (e->bytes - off) : RT_BULK_PIPE_CHUNK;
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
    RtBulkOverlapCfg cfg;
    cfg.buf_addr = (uint64_t)(uintptr_t)buf;
    cfg.comp_any_epoch = st->comp_any_slot_epoch;
    cfg.comp_done_epoch = st->comp_completed_epoch;
    cfg.d2h_cnt = rt_bulk_stage.d2h_pending ? (uint64_t)rt_bulk_stage.d2h_pending_count : 0u;
    if (cfg.d2h_cnt > 0)
        memcpy(cfg.d2h_handles, rt_bulk_stage.d2h_pending_handles, (size_t)cfg.d2h_cnt * sizeof(uint64_t));
    for (size_t i = 0; i < b->count; ++i)
        cfg.slot_epochs[i] = b->entries[i].slot ? b->entries[i].slot->last_use_epoch : 0u;
    RtBulkDmaLists dl;
    int64_t nr =
        bio_as_plan_h2d_overlap((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                (const uint8_t *)&cfg, (int64_t)sizeof(cfg), (uint8_t *)&dl, (int64_t)sizeof(dl));
    if (nr <= 0) return nr == 0 ? NULL : RT_BULK_PIPE_NA;
    CUresult rc = CUDA_SUCCESS;
    uint64_t wait_epoch = 0;
    if (dl.need_comp_wait) {
        wait_epoch = st->comp_epoch ? st->comp_epoch : 1u;
        rc = st->cu.cuEventRecord(comp_ev, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = rt_streams_wait_event(st, h2d_s, comp_ev);
    }
    if (rc == CUDA_SUCCESS && dl.need_d2h_wait && d2h_done_ev) rc = rt_streams_wait_event(st, h2d_s, d2h_done_ev);
    bool queued = false;
    if (rc == CUDA_SUCCESS) rc = rt_bulk_submit_dma(st, &dl, true, h2d_s, true, &queued);
    if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(h2d_ev, h2d_s);
    if (rc == CUDA_SUCCESS) rc = rt_streams_wait_event(st, st->cu.stream, h2d_ev);
    if (rc == CUDA_SUCCESS) {
        if (defer_join) {
            if (dl.need_comp_wait) st->comp_epoch = wait_epoch + 1u;
            if (out_ev) *out_ev = h2d_ev;
            if (out_wait_epoch) *out_wait_epoch = dl.need_comp_wait ? wait_epoch : 0u;
            return NULL;
        }
        rc = st->cu.cuEventSynchronize(h2d_ev);
        if (rc == CUDA_SUCCESS) {
            st->cuda_syncs++;
            if (dl.need_comp_wait && wait_epoch > st->comp_completed_epoch) {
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
            rt_bulk_device_only(st, &b))
            err = rt_bulk_copy_h2d_overlap_ex(st, &b, buf, into, false, NULL, NULL);
        else if (lane == RT_BULK_SHARED && !pinned && rt_bulk_pipe_eligible(st, &b, true)) {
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
        int64_t hc = bio_as_parse_header(head, 8, (int64_t)size);
        size_t nhead = hc > 0 ? 8u + (size_t)hc * RT_BULK_DESC : 8u;
        if (hc > 0) memcpy(head + 8u, frame + 8u, nhead - 8u);
        err = rt_bulk_parse(st, head, nhead, size, true, &b);
    }
    if (!err) {
        rt_bulk_invalidate(st, &b);
        err = rt_bulk_copy(st, &b, (uint8_t *)(uintptr_t)frame, true, false, true);
    }
    char out[RT_BULK_COUNT * 21u + 128u];
    size_t len = 0;
    if (err) {
        const char *sp = strchr(err, ' ');
        int n = sp ? snprintf(out, sizeof(out), "ERR 0 0 %.*s %s\n", (int)(sp - err), err, sp + 1)
                   : snprintf(out, sizeof(out), "ERR 0 0 ERR_INTERNAL invalid bulk error\n");
        len = n < 0 ? 0u : (size_t)n < sizeof(out) ? (size_t)n : sizeof(out) - 1u;
    } else {
        int64_t r = bio_as_fmt_handles_reply((const uint8_t *)b.entries, (int64_t)(b.count * sizeof(RtBulkEntry)),
                                             (uint8_t *)out, (int64_t)sizeof(out), 0, 1);
        len = r > 0 ? (size_t)r : 0u;
        *ok = r > 0;
    }
    if (len > cap) len = cap;
    memcpy(resp, out, len);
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
    if (st->poisoned || st->cu.is_capturing) return n;
    int64_t hr = bio_as_parse_ok_first_handle(resp, (int64_t)n);
    if (hr <= 0) return n;
    uint64_t h = (uint64_t)hr;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || s->nbytes > RT_BULK_DL_INLINE || s->nbytes > (size_t)cap - n) return n;
    if (rt_bulk_prefetch.bytes && rt_bulk_prefetch.h == h && rt_bulk_prefetch.bytes == s->nbytes && rt_bulk_stage.ptr) {
        memcpy(resp + n, rt_bulk_stage.ptr, s->nbytes);
        return n + (uint32_t)s->nbytes;
    }
    RtBulkBatch b = {.count = 1u, .size = s->nbytes};
    b.entries[0] = (RtBulkEntry){s, s->dev_ptr, h, s->numel, 0u, s->nbytes, s->dtype, s->is_cuda ? 1u : 0u};
    uint8_t *pin = rt_bulk_pin(st, s->nbytes ? s->nbytes : 1u, false);
    uint8_t *buf = pin ? pin : rt_bulk_text_buf;
    if (s->nbytes && rt_bulk_copy(st, &b, buf, false, pin != NULL, false)) return n;
    if (s->nbytes) memcpy(resp + n, buf, s->nbytes);
    return n + (uint32_t)s->nbytes;
}

/* ---------------------------------------------------------------------------
 * Download, inline download, async/wait download, and profile RPC
 * ------------------------------------------------------------------------- */
static const char *rt_bulk_describe_hs(RtState *st, const uint64_t *hs, size_t n, RtBulkBatch *b) {
    if (n == 0 || n > RT_BULK_COUNT) return "ERR_PARSE invalid bulk handle count";
    RtBulkSlotMeta metas[RT_BULK_COUNT];
    for (size_t i = 0; i < n; ++i) {
        b->entries[i].handle = hs[i];
        metas[i] = rt_bulk_slot_meta(rt_lookup_handle_raw(st, hs[i]));
    }
    int64_t sz = bio_as_describe((const uint8_t *)metas, (int64_t)(n * sizeof(metas[0])), (uint8_t *)b->entries,
                                 (int64_t)(n * sizeof(RtBulkEntry)));
    if (sz == -2) return "ERR_STALE_HANDLE stale bulk download handle";
    if (sz == -3) return "ERR_TOO_LARGE bulk download exceeds cap";
    if (sz < 0) return "ERR_PARSE invalid bulk handle count";
    b->count = n;
    b->size = (size_t)sz;
    return NULL;
}

/* Assemble the reply descriptor table from live slots before staging any output bytes. */
static const char *rt_bulk_describe(RtState *st, char **toks, int ntoks, RtBulkBatch *b) {
    if (ntoks <= 0 || (unsigned)ntoks > RT_BULK_COUNT) return "ERR_PARSE invalid bulk handle count";
    uint64_t hs[RT_BULK_COUNT];
    for (int i = 0; i < ntoks; ++i)
        if (!rt_parse_u64(toks[i], &hs[i])) return "ERR_PARSE invalid bulk handle";
    return rt_bulk_describe_hs(st, hs, (size_t)ntoks, b);
}

/* Emit portable LE metadata and clear only padding, not bytes that DMA overwrites. */
static void rt_bulk_metadata(const RtBulkBatch *b, uint8_t *buf) {
    (void)bio_as_emit_metadata((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)), buf,
                               (int64_t)b->size);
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

/* Double-buffered pinned D2H into an unregistered arena: piece k is copied out while piece k + 1 is in
 * flight, and a half is refilled only after its previous piece was copied out. Returns NULL when done,
 * RT_BULK_PIPE_NA when staging is unavailable (nothing was enqueued), or a V1 error after joining. */
static const char *rt_bulk_dl_pipe(RtState *st, const RtBulkBatch *b, uint8_t *buf) {
    RtBulkStage *g = &rt_bulk_stage;
    uint8_t *stage = rt_bulk_pipe_stage_ready(st, false);
    if (!stage) return RT_BULK_PIPE_NA;
    CUresult rc = CUDA_SUCCESS;
    uint8_t *pend = NULL;
    size_t pend_n = 0;
    unsigned k = 0;
    for (size_t i = 0; i < b->count && rc == CUDA_SUCCESS; ++i) {
        const RtBulkEntry *e = &b->entries[i];
        for (size_t off = 0; off < e->bytes && rc == CUDA_SUCCESS; off += RT_BULK_PIPE_CHUNK, ++k) {
            size_t n = (e->bytes - off) < RT_BULK_PIPE_CHUNK ? (e->bytes - off) : RT_BULK_PIPE_CHUNK;
            rc = st->cu.cuMemcpyDtoHAsync_v2(stage + (size_t)(k & 1u) * RT_BULK_PIPE_CHUNK, e->slot->dev_ptr + off, n,
                                             st->cu.stream);
            if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(g->pipe_ev[k & 1u], st->cu.stream);
            if (rc == CUDA_SUCCESS && pend) {
                rc = st->cu.cuEventSynchronize(g->pipe_ev[(k - 1u) & 1u]);
                if (rc == CUDA_SUCCESS) memcpy(pend, stage + (size_t)((k - 1u) & 1u) * RT_BULK_PIPE_CHUNK, pend_n);
            }
            pend = buf + e->off + off;
            pend_n = n;
        }
    }
    if (rc == CUDA_SUCCESS && pend) {
        rc = st->cu.cuEventSynchronize(g->pipe_ev[(k - 1u) & 1u]);
        if (rc == CUDA_SUCCESS) memcpy(pend, stage + (size_t)((k - 1u) & 1u) * RT_BULK_PIPE_CHUNK, pend_n);
    }
    if (rc == CUDA_SUCCESS) return NULL;
    if (rt_cuda_sync(st) != CUDA_SUCCESS || !rt_bulk_cuda_rejected(rc)) st->poisoned = true;
    return st->poisoned ? "ERR_SESSION_POISONED bulk staged download failed" : "ERR_CUDA bulk staged download rejected";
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
    if (!pinned && rt_bulk_pipe_eligible(st, b, false)) err = rt_bulk_dl_pipe(st, b, buf);
    if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, b, buf, false, pinned, false);
    return err;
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
    uint8_t *buf = shared ? rt_bulk_dl_begin(&b) : (pin ? pin : (uint8_t *)malloc(b.size));
    if (!buf) {
        rt_bulk_error(fd, id, "ERR_OOM bulk host buffer allocation failed");
        return;
    }
    if (!shared) rt_bulk_metadata(&b, buf);
    uint64_t parsed = rt_bulk_now();
    err = shared ? rt_bulk_dl_joined(st, &b, buf, pinned) : rt_bulk_copy(st, &b, buf, false, pinned, false);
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
    if (ntoks == 1 && bio_as_match_subcmd((const uint8_t *)toks[0], (int64_t)strlen(toks[0])) == 4) {
        memset(rt_bulk_timing, 0, sizeof(rt_bulk_timing));
        rt_bulk_profile = true;
        send_ok(fd, id, NULL);
    } else if (ntoks == 0) {
        rt_bulk_profile = false;
        char reply[512] = {0};
        (void)bio_as_fmt_profile((const uint8_t *)rt_bulk_timing, (int64_t)sizeof(rt_bulk_timing), (uint8_t *)reply,
                                 (int64_t)sizeof(reply));
        send_ok(fd, id, reply);
    } else
        rt_bulk_error(fd, id, "ERR_PARSE expected UPLOAD_MULTI_PROFILE [reset]");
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
    uint8_t *buf = rt_bulk_dl_begin(&b);
    CUstream d2h_s = NULL;
    CUevent ready_ev = NULL, done_ev = NULL;
    if (pinned && !st->has_user_streams && rt_bulk_device_only(st, &b) &&
        rt_streams_ensure_copy(st, NULL, &d2h_s, NULL, &ready_ev, &done_ev, NULL)) {
        RtBulkDmaLists dl;
        int64_t n = bio_as_build_dma_lists((const uint8_t *)b.entries, (int64_t)(b.count * sizeof(RtBulkEntry)),
                                           (uint8_t *)&dl, (int64_t)sizeof(dl), (int64_t)(uint64_t)(uintptr_t)buf, 0);
        if (n == 0) {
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
        if (rc == CUDA_SUCCESS) rc = rt_bulk_submit_dma(st, &dl, false, d2h_s, true, &queued);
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
        rt_bulk_error(fd, id,
                      st->poisoned ? "ERR_SESSION_POISONED bulk async download failed"
                                   : "ERR_CUDA bulk async download rejected");
        return;
    }
    err = rt_bulk_dl_joined(st, &b, buf, pinned);
    if (err)
        rt_bulk_error(fd, id, err);
    else {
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
    bool ok = rt_bulk_d2h_drain(st);
    rt_bulk_stage.d2h_pending_size = 0;
    rt_bulk_stage.d2h_pending_token = 0;
    if (!ok)
        rt_bulk_error(fd, id, "ERR_SESSION_POISONED bulk async download wait failed");
    else if (ntoks == 1)
        rt_bulk_reply_pair(fd, id, sz, tok);
    else send_ok_u64(fd, id, sz);
}

/* ---------------------------------------------------------------------------
 * CR9-W3 / CR10-W4 fused single-roundtrip lanes: UL_RUN_DL
 * ------------------------------------------------------------------------- */
static void rt_bulk_pipe_release(RtState *st) {
    RtBulkPipe *q = &rt_bulk_pipe;
    for (size_t i = 0; i < q->n; ++i)
        if (rt_lookup_handle_raw(st, q->hs[i])) rt_free_slot_idx(st, rt_handle_slot(q->hs[i]));
    q->active = false;
    q->comp_recorded = false;
    q->n = 0;
}

/* Lazily create one pipeline event (disable timing, like every other handoff event). */
static bool rt_bulk_pipe_event(RtState *st, CUevent *ev) {
    if (!*ev && st->cu.cuEventCreate(ev, 2u) != CUDA_SUCCESS) *ev = NULL;
    return *ev != NULL;
}

/* Pipe stage 3 for the previous step: enqueue its D2H on d2h_stream behind its compute event. Returns
 * NULL with *async set once queued (the caller joins q->dl_ev), or after a joined fallback download. */
static const char *rt_bulk_pipe_dl_start(RtState *st, RtBulkBatch *pb, bool *async) {
    RtBulkPipe *q = &rt_bulk_pipe;
    *async = false;
    const char *err = rt_bulk_describe_hs(st, q->hs, q->n, pb);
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
    if (pipe && pinned && dev && b->size > RT_BULK_INLINE)
        err = rt_bulk_copy_h2d_overlap_ex(st, b, buf, true, h2d_ev != NULL, h2d_ev, h2d_wait_epoch);
    else if (!pipe && pinned && dev && st->cu.stream) {
        bool queued = false;
        CUresult rc = rt_bulk_dma_enqueue(st, b, buf, true, st->cu.stream, &queued);
        if (rc == CUDA_SUCCESS) return NULL;
        if (queued || !rt_bulk_cuda_rejected(rc) || rt_cuda_sync(st) != CUDA_SUCCESS) {
            st->poisoned = true;
            return "ERR_SESSION_POISONED fused bulk upload failed";
        }
    } else if (!pinned && rt_bulk_pipe_eligible(st, b, true))
        err = rt_bulk_ul_pipe(st, b, buf, true);
    if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, b, buf, true, pinned, true);
    return err;
}

typedef struct {
    char *ptoks[RT_PLAN_MAX_IO + 16];
    RtSlot *in_slots[RT_PLAN_MAX_IO];
    RtBulkBatch b, ob, cg_ob;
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
static bool rt_bulk_fused_plan(RtState *st, uint64_t id, char **toks, int ntoks, const char **code, const char **msg,
                               int *at) {
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    RtPlanScratch *ps = rt_plan_ensure_scratch(st);
    if (!bs || !ps) {
        *code = "ERR_OOM";
        *msg = "fused bulk scratch allocation failed";
        *at = 0;
        return false;
    }
    char **ptoks = bs->ptoks, id_tok[24];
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
        if (!k->failed)
            for (int i = 0; i < k->n_out; ++i)
                if (rt_lookup_handle_raw(st, k->hs[i])) rt_free_slot_idx(st, rt_handle_slot(k->hs[i]));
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
    if (!b)
        memcpy(reply, "0 0 0", 6u);
    else
        (void)bio_as_fmt_fused_reply((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                     (uint8_t *)reply, (int64_t)sizeof(reply), (int64_t)b->size,
                                     (int64_t)rt_bulk_dl_seq);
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
    if (rt_bulk_pipe.active &&
        bio_as_check_pipe_conflict((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                   (const uint8_t *)rt_bulk_pipe.hs, (int64_t)(rt_bulk_pipe.n * sizeof(uint64_t)),
                                   (uint8_t *)b->hash_scr, (int64_t)sizeof(b->hash_scr)))
        return "ERR_INVALID_ARG upload target is a pending pipelined output";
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
    if (!rt_parse_u64(ptoks[1], &ni) || ni > RT_PLAN_MAX_IO || ni != (uint64_t)pl->n_inputs || nptoks != 2 + (int)ni)
        return false;
    if (pl->has_paged_append || !pl->cgraph_enable || st->plan_cgraph_mode < 0 || pl->cg_disabled || !pl->cg_captured ||
        pl->cg_bind_pending || pl->cg_n_out <= 0 || (unsigned)pl->cg_n_out > RT_BULK_COUNT ||
        rt_plan_has_dirty_zero_once(pl))
        return false;
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    if (!bs) return false;
    RtSlot **in_slots = bs->in_slots;
    for (uint64_t i = 0; i < ni; ++i) {
        uint64_t h = 0;
        if (!rt_parse_u64(ptoks[2 + i], &h) || !(in_slots[i] = rt_lookup_handle_peek(st, h)) || in_slots[i]->is_optim_state)
            return false;
        if (!in_slots[i]->is_cuda || in_slots[i]->is_mmap ||
            (pl->cg_in_bound[i] && in_slots[i]->dev_ptr != pl->cg_in_ptrs[i]))
            return false;
    }
    if (!rt_plan_cg_sig_match(st, pl, in_slots, (int)ni) || !rt_plan_ref_handles_live(st, pl) ||
        rt_plan_input_aliases_update(st, pl, in_slots, (int)ni))
        return false;
    RtBulkBatch *ob = &bs->cg_ob;
    RtBulkSlotMeta metas[RT_BULK_COUNT];
    size_t nout = (size_t)pl->cg_n_out;
    for (size_t j = 0; j < nout; ++j) {
        CUdeviceptr dp = pl->cg_out_nbytes[j] ? rt_plan_cg_out_src(pl, (int)j) : 0;
        if (pl->cg_out_nbytes[j] && !dp) return false;
        ob->entries[j].handle = ((uint64_t)(1u + j) << RT_HANDLE_SLOT_BITS);
        metas[j] = (RtBulkSlotMeta){
            1u, (uint64_t)dp, (uint64_t)pl->cg_out_nbytes[j], pl->cg_out_numel[j], (int64_t)pl->cg_out_dtype[j], 1u,
            0u};
    }
    int64_t osz = bio_as_describe((const uint8_t *)metas, (int64_t)(nout * sizeof(metas[0])), (uint8_t *)ob->entries,
                                  (int64_t)(nout * sizeof(RtBulkEntry)));
    if (osz < 0) return false;
    ob->count = nout;
    ob->size = (size_t)osz;
    { char oec[64] = {0}, oeb[256] = {0}; if (rt_plan_optim_rounds_step(st, pl, false, oec, oeb, sizeof(oeb)) <= 0) return false; }
    if (!rt_bulk_arena_pin(st, ob->size, false)) return false;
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
    if (launched) { char oec[64] = {0}, oeb[256] = {0}; (void)rt_plan_optim_rounds_step(st, pl, true, oec, oeb, sizeof(oeb)); }
    uint8_t *dst = launched ? rt_bulk_dl_begin(ob) : NULL;
    bool d2h_q = false;
    CUresult drc = launched ? rt_bulk_dma_enqueue(st, ob, dst, false, st->cu.stream, &d2h_q) : CUDA_SUCCESS;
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
    if (!synced || st->poisoned || (launched && pl->cg_mutates_ext) ||
        (launched && (drc == CUDA_SUCCESS || d2h_q || !rt_bulk_cuda_rejected(drc)))) {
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
    err = rt_bulk_fused_upload_ex(st, b, buf, pinned, false, NULL, NULL);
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
        } else
            err = rt_bulk_dl_joined(st, ob, dst, dpin);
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
    bool had_prev = q->active, dl_async = false, pinned = false;
    const char *err = NULL;
    uint8_t *buf = NULL;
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
    int64_t sm = ntoks >= 1 ? bio_as_match_subcmd((const uint8_t *)toks[0], (int64_t)strlen(toks[0])) : 0;
    bool drain = (ntoks == 1 && sm == 1), pipe = (sm == 2), sync = (sm == 3);
    uint64_t ni = 0;
    if (!drain &&
        (!(pipe || sync) || ntoks < 6 || !rt_parse_u64(toks[5], &ni) || ni > RT_PLAN_MAX_IO || ntoks != 6 + (int)ni)) {
        rt_bulk_error(fd, id, "ERR_PARSE expected UL_RUN_DL sync|pipe <size> <ticket> @<ulbuf> <plan> <ni> <in...> | drain");
        return;
    }
    if (!drain) {
        int plan_id = 0;
        RtCompiledPlan *pl = rt_parse_int(toks[4], &plan_id) ? rt_plan_lookup(st, plan_id) : NULL;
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

/* ---------------------------------------------------------------------------
 * Slow-path bulk verb dispatcher (classified by bio_as_match_verb)
 * ------------------------------------------------------------------------- */
RT_NOINLINE static bool rt_bulk_dispatch(RtState *st, int fd, uint64_t id, const char *verb, char *rest) {
    int64_t vm = bio_as_match_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vm == 0) return false;
    int kind = (int)(vm & 15);
    RtBulkLane lane = (RtBulkLane)((vm >> 4) & 3);
    bool into = ((vm >> 6) & 1) != 0, overlap = ((vm >> 7) & 1) != 0;
    if (st->is_inproc || st->is_metal)
        send_err(fd, id, 0, "ERR_UNSUPPORTED", "bulk RPC requires a CPU or CUDA daemon");
    else if (st->cu.is_capturing)
        send_err(fd, id, 0, "ERR_CAPTURE", "bulk I/O is not allowed during CUDA Graph capture");
    else {
        char *toks[RT_BULK_COUNT];
        int ntoks = split_ws(rest, toks, RT_BULK_COUNT);
        if (kind >= 2) rt_bulk_stage_abort(st);
        if (st->poisoned) send_err(fd, id, 0, "ERR_SESSION_POISONED", "abandoned staged bulk update");
        else if (kind == 8) {
            rt_bulk_ulbuf_reap(st);
            rt_bulk_profile_rpc(fd, id, toks, ntoks);
        } else if (kind == 7) {
            uint64_t hint_cap = 0;
            bool hint_ok = ntoks == 1 || (ntoks == 2 && rt_parse_u64(toks[1], &hint_cap) && hint_cap <= RT_BULK_CAP);
            int64_t sc =
                (hint_ok && ntoks >= 1) ? bio_as_match_subcmd((const uint8_t *)toks[0], (int64_t)strlen(toks[0])) : 0;
            if (sc == 5) {
                uint64_t uid = 0;
                if (!rt_bulk_ulbuf_open(st, &uid, (size_t)hint_cap))
                    rt_bulk_error(fd, id, "ERR_UNSUPPORTED bulk upload buffer unavailable");
                else send_ok_u64(fd, id, uid);
            } else if (sc != 6 && sc != 7)
                rt_bulk_error(fd, id, "ERR_PARSE expected UPLOAD_MULTI_RESERVE in|out|ulbuf [cap]");
            else if (!rt_bulk_arena_open(st, sc == 6, (size_t)hint_cap))
                rt_bulk_error(fd, id, "ERR_UNSUPPORTED bulk arena unavailable");
            else send_ok(fd, id, NULL);
        } else if (kind == 9)
            rt_bulk_run_ul_dl(st, fd, id, toks, ntoks);
        else if (kind == 5)
            rt_bulk_download_wait(st, fd, id, toks, ntoks);
        else if (kind == 4)
            rt_bulk_download_async(st, fd, id, toks, ntoks);
        else if (kind == 6)
            rt_bulk_download_inline(st, fd, id, toks, ntoks);
        else if (kind == 2 || kind == 3)
            rt_bulk_download(st, fd, id, toks, ntoks, kind == 3);
        else rt_bulk_upload(st, fd, id, toks, ntoks, into, overlap, lane);
    }
    return true;
}

#endif /* ALIEN_ML_RT_BULK_IO_H */
