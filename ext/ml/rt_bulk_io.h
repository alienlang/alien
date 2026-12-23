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
_Static_assert(sizeof(RtBulkSlotMeta) == 56 && offsetof(RtBulkSlotMeta, slot_id) == 0 &&
                   offsetof(RtBulkSlotMeta, dev_ptr) == 8 && offsetof(RtBulkSlotMeta, nbytes) == 16 &&
                   offsetof(RtBulkSlotMeta, numel) == 24 && offsetof(RtBulkSlotMeta, dtype) == 32 &&
                   offsetof(RtBulkSlotMeta, flags) == 40 && offsetof(RtBulkSlotMeta, last_use_epoch) == 48,
               "BioSlotMeta layout");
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
#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error "ext/ml/rt_bulk_io.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES and rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif
extern int64_t w8e_bio_ulbuf_op(uint8_t *ulbufs, int64_t ulen, uint8_t *io, int64_t ilen, uint8_t *out, int64_t olen);
extern int64_t w8e_bio_parse_args(const uint8_t *flat, int64_t flen, const uint8_t *spans, int64_t slen,
                                  uint8_t *io, int64_t ilen);
extern int64_t w8e_bio_resolve_slots(uint8_t *st_slots, int64_t slen, const uint8_t *src, int64_t srclen,
                                     uint8_t *out, int64_t olen, const uint8_t *io, int64_t ilen);
extern int64_t w8e_bio_split_err(const uint8_t *msg, int64_t mlen, uint8_t *out, int64_t olen,
                                 const uint8_t *io, int64_t ilen);
extern int64_t w8e_bio_pipe_next(const uint8_t *entries, int64_t elen, uint8_t *cursor, int64_t clen,
                                 uint8_t *out, int64_t olen);
extern int64_t w8e_bio_ring_plan(const uint8_t *ring, int64_t rlen, uint8_t *io, int64_t ilen);
extern int64_t w8e_bio_fmt_misc(int64_t op, int64_t a0, int64_t a1, int64_t a2, int64_t a3,
                                uint8_t *out, int64_t olen);
extern int64_t w8e_bio_cg_direct_plan(const uint8_t *cg_outs, int64_t clen, int64_t nout,
                                      uint8_t *metas, int64_t mlen, uint8_t *ents, int64_t elen);
extern int64_t w8e_bio_state_op(uint8_t *state, int64_t slen, uint8_t *aux, int64_t alen, uint8_t *io, int64_t ilen);
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
                   offsetof(RtSlot, in_use) == 0 && offsetof(RtSlot, gen) == 8 && offsetof(RtSlot, epoch) == 16 &&
                   offsetof(RtSlot, dtype) == 20 && offsetof(RtSlot, numel) == 24 && offsetof(RtSlot, nbytes) == 32 &&
                   offsetof(RtSlot, is_cuda) == 48 && offsetof(RtSlot, is_kv_pool) == 49 &&
                   offsetof(RtSlot, is_mmap) == 52 && offsetof(RtSlot, is_readonly) == 54 &&
                   offsetof(RtSlot, is_optim_state) == 56 && offsetof(RtSlot, dev_ptr) == 104 &&
                   offsetof(RtSlot, last_use_epoch) == 160,
               "RtSlot ABI layout for W8E bulk_io leaves");
_Static_assert(RT_BULK_COUNT == 256u && RT_BULK_INLINE == 262144u && RT_BULK_DL_INLINE == 32768u &&
                   RT_BULK_CAP == 67108864u && RT_BULK_ULBUF_MAX == 32u && RT_BULK_SLOTS == 8u &&
                   RT_BULK_PIPE_MIN == 262144u && RT_BULK_PIPE_CHUNK == 524288u && RT_PLAN_MAX_IO == 4096 &&
                   offsetof(RtBulkEntry, slot) == 0 && offsetof(RtBulkEntry, handle) == 16 &&
                   offsetof(RtBulkEntry, numel) == 24 && offsetof(RtBulkEntry, off) == 32 &&
                   offsetof(RtBulkEntry, bytes) == 40 && offsetof(RtBulkTiming, prepare) == 0 &&
                   offsetof(RtBulkTiming, slots) == 8 && offsetof(RtBulkTiming, copy) == 16 &&
                   offsetof(RtBulkTiming, publish) == 24 && offsetof(RtBulkTiming, calls) == 32 &&
                   offsetof(RtBulkTiming, pinned) == 40 && offsetof(RtBulkUlBufDesc, active) == 0 &&
                   offsetof(RtBulkUlBufDesc, registered) == 8 && offsetof(RtBulkUlBufDesc, lru_tick) == 16,
               "RtBulk W8E constants and struct offsets pin");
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
_Static_assert(sizeof(RtBulkUlBuf) == 104 && offsetof(RtBulkUlBuf, arena) == 0 &&
                   offsetof(RtBulkUlBuf, arena.registered) == 16 && offsetof(RtBulkUlBuf, id) == 40 &&
                   offsetof(RtBulkUlBuf, lru_tick) == 48 && offsetof(RtBulkUlBuf, name) == 56 &&
                   offsetof(RtBulkUlBuf, active) == 96,
               "RtBulkUlBuf layout mismatch");
_Static_assert(sizeof(RtBulkSlotBuf) == 48 && offsetof(RtBulkSlotBuf, host) == 0 &&
                   offsetof(RtBulkSlotBuf, dev) == 8 && offsetof(RtBulkSlotBuf, ev) == 16 &&
                   offsetof(RtBulkSlotBuf, stream) == 24 && offsetof(RtBulkSlotBuf, seq) == 32 &&
                   offsetof(RtBulkSlotBuf, busy) == 40,
               "RtBulkSlotBuf layout mismatch");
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

/* Unified poison/error policy after a failed CUDA bulk copy (reused across all copy/pipe/overlap/stage lanes). */
static const char *rt_bulk_dma_err(RtState *st, CUresult rc, bool into, bool queued, bool joined,
                                   const char *fail_msg, const char *rej_msg) {
    uint64_t io[8] = {0, (uint64_t)(int64_t)rc, into ? 1u : 0u, queued ? 1u : 0u, joined ? 1u : 0u,
                      st->poisoned ? 1u : 0u, 0, 0};
    uint8_t z = 0;
    if (w8e_bio_state_op(&z, 0, &z, 0, (uint8_t *)io, 64) != 0) st->poisoned = true;
    return st->poisoned ? fail_msg : rej_msg;
}

static void rt_bulk_free_hs(RtState *st, const uint64_t *hs, size_t n) {
    for (size_t i = n; i > 0; --i)
        if (rt_lookup_handle_raw(st, hs[i - 1])) rt_free_slot_idx(st, rt_handle_slot(hs[i - 1]));
}

static void rt_bulk_prof_add(int idx, bool pinned, uint64_t t0, uint64_t t1, uint64_t t2, uint64_t t3, uint64_t t4) {
    if (!rt_bulk_profile) return;
    uint64_t io[8] = {1, (uint64_t)idx, pinned ? 1u : 0u, t0, t1, t2, t3, t4};
    uint8_t z = 0;
    (void)w8e_bio_state_op((uint8_t *)rt_bulk_timing, (int64_t)sizeof(rt_bulk_timing), &z, 0, (uint8_t *)io, 64);
}

static int64_t rt_bulk_pack_toks_parse(char **toks, int ntoks, int64_t kind, int64_t a, int64_t b,
                                       uint64_t *io, size_t io_bytes) {
    uint8_t flat[6144];
    uint32_t spans[512];
    int cap = ntoks < 256 ? ntoks : 256;
    size_t pos = 0;
    for (int i = 0; i < cap; ++i) {
        size_t sl = toks[i] ? strlen(toks[i]) : 0;
        bool fit = sl <= 24u && pos + sl <= sizeof(flat);
        spans[2 * i] = fit ? (uint32_t)pos : 0u;
        spans[2 * i + 1] = fit ? (uint32_t)sl : 0u;
        if (fit && sl) {
            memcpy(flat + pos, toks[i], sl);
            pos += sl;
        }
    }
    io[0] = (uint64_t)kind;
    io[1] = (uint64_t)a;
    io[2] = (uint64_t)b;
    return w8e_bio_parse_args(flat, (int64_t)pos, (const uint8_t *)spans, (int64_t)cap * 8,
                              (uint8_t *)io, (int64_t)io_bytes);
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
        rt_bulk_arena_close(&u->arena, drained);
        if (st->dir_fd >= 0 && u->name[0]) (void)unlinkat(st->dir_fd, u->name, 0);
        memset(u, 0, sizeof(*u));
        u->arena.fd = -1;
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
    if (!rt_bulk_stage.arena_prealloc) {
        const char *e = getenv("ALIEN_ML_BULK_PREALLOC");
        rt_bulk_stage.arena_prealloc = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (!st->is_cuda || fd < 0 || rt_bulk_stage.arena_prealloc != 1) return;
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
            if (base != MAP_FAILED && st->is_cuda && rt_bulk_stage.arena_prealloc == 1)
                (void)madvise(base, RT_BULK_ARENA_SIZE, MADV_HUGEPAGE);
#endif
            if (base != MAP_FAILED && symlinkat(target, st->dir_fd, link_name) == 0) {
                *out = (RtBulkArena){(uint8_t *)base, fd, 0, pre, 0};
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
    uint64_t uid = rt_bulk_ulbuf_seq + 1u;
    uint64_t uio[4] = {0, uid, 0, 0};
    char name[40];
    int64_t idx = w8e_bio_ulbuf_op((uint8_t *)rt_bulk_ulbufs, (int64_t)sizeof(rt_bulk_ulbufs),
                                   (uint8_t *)uio, 32, (uint8_t *)name, (int64_t)sizeof(name));
    if (idx < 0) return false;
    rt_bulk_ulbuf_seq = uid;
    RtBulkArena a = {.fd = -1};
    if (!rt_bulk_memfd_open_sealed(st, "alien-ml-ulbuf", name, hint_cap, &a)) return false;
    RtBulkUlBuf *slot = &rt_bulk_ulbufs[idx];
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
    uint64_t uio[4] = {1, id, rt_bulk_ulbuf_lru + 1u, 0};
    uint8_t dummy = 0;
    int64_t idx = w8e_bio_ulbuf_op((uint8_t *)rt_bulk_ulbufs, (int64_t)sizeof(rt_bulk_ulbufs),
                                   (uint8_t *)uio, 32, &dummy, 0);
    if (idx < 0) return NULL;
    rt_bulk_ulbuf_lru++;
    return &rt_bulk_ulbufs[idx];
}

/* Register an arena with CUDA on demand, enforcing the bounded LRU pin limit across per-UlBuf arenas. */
static bool rt_bulk_arena_pin_one(RtState *st, RtBulkArena *a, size_t want, bool upload, bool is_ulbuf) {
    if (!a) a = upload ? &rt_bulk_arena_in : &rt_bulk_arena_out;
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
        uint64_t uio[4] = {2, (uint64_t)(uintptr_t)rt_bulk_ulbufs, (uint64_t)(uintptr_t)a, 0};
        int64_t skip = w8e_bio_ulbuf_op((uint8_t *)rt_bulk_ulbufs, (int64_t)sizeof(rt_bulk_ulbufs),
                                        (uint8_t *)uio, 32, (uint8_t *)descs, (int64_t)sizeof(descs));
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

/* ---------------------------------------------------------------------------
 * Single-tensor FD upload/download helpers (called from alien_ml_rt.c)
 * ------------------------------------------------------------------------- */
/* Unified FD<->CUDA chunked transfer driven by w8e_bio_pipe_next (op=1).
 * For large pinned uploads, reads the second half while the first half transfers and joins both before either
 * half is overwritten (including on second-read or enqueue failure). For large pinned downloads, records an
 * event after the first DMA so the first file write overlaps the second DMA. */
static bool rt_cuda_fd_xfer(RtState *st, CUdeviceptr dev, size_t size, int fd, bool upload, bool *cuda_err) {
    /* Query required staging capacity with pin=1 BEFORE allocating pinned memory so 16..64 MiB
     * transfers allocate the full transfer chunk instead of clamping to RT_IO_CHUNK_BYTES. */
    uint64_t cur[6] = {1, size, 0, 1, RT_BULK_CAP, RT_IO_CHUNK_BYTES}, po[6] = {0};
    uint8_t z = 0;
    if (w8e_bio_pipe_next(&z, 0, (uint8_t *)cur, 48, (uint8_t *)po, 48) < 0) return false;
    size_t want_chunk = (size_t)po[0];
    uint8_t *pinned = want_chunk >= RT_PIN_MIN ? rt_bulk_pin(st, want_chunk, upload) : NULL;
    if (!upload && !pinned && rt_cuda_sync(st) != CUDA_SUCCESS) return false;
    if (!size) return true;
    cur[3] = pinned ? 1u : 0u;
    if (w8e_bio_pipe_next(&z, 0, (uint8_t *)cur, 48, (uint8_t *)po, 48) <= 0) return false;
    size_t alloc_cap = pinned ? rt_bulk_stage.cap : (size_t)po[0];
    if (alloc_cap < (size_t)po[0]) return false;
    uint8_t *tmp = pinned ? pinned : (uint8_t *)malloc(alloc_cap);
    if (!tmp) return false;
    CUevent first = NULL;
    if (!upload && po[2] && st->cu.cuEventCreate(&first, 2u) != CUDA_SUCCESS) first = NULL;
    bool ok = true;
    for (size_t off = 0; ok && off < size;) {
        cur[2] = off;
        if (w8e_bio_pipe_next(&z, 0, (uint8_t *)cur, 48, (uint8_t *)po, 48) <= 0) {
            ok = false;
            break;
        }
        size_t n = (size_t)po[1], a = (size_t)po[3], b = (size_t)po[4], half = (size_t)po[5];
        if (n == 0 || n > alloc_cap || a > alloc_cap || (b && (half > alloc_cap || b > alloc_cap - half))) {
            ok = false;
            break;
        }
        if (upload && po[2]) {
            if (!rt_read_fd_exact(fd, tmp, a)) {
                ok = false;
                break;
            }
            CUresult rc = st->cu.cuMemcpyHtoDAsync_v2(dev + off, tmp, a, st->cu.stream);
            bool rok = (rc != CUDA_SUCCESS || !b) ? true : rt_read_fd_exact(fd, tmp + half, b);
            if (rc == CUDA_SUCCESS && b && rok)
                rc = st->cu.cuMemcpyHtoDAsync_v2(dev + off + a, tmp + half, b, st->cu.stream);
            bool sy = rt_cuda_sync(st) == CUDA_SUCCESS;
            if (cuda_err) *cuda_err = !sy || rc != CUDA_SUCCESS;
            ok = sy && rc == CUDA_SUCCESS && rok;
        } else if (!upload && first) {
            CUresult rc = st->cu.cuMemcpyDtoHAsync_v2(tmp, dev + off, a, st->cu.stream);
            if (b) {
                if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(first, st->cu.stream);
                if (rc == CUDA_SUCCESS) rc = st->cu.cuMemcpyDtoHAsync_v2(tmp + half, dev + off + a, b, st->cu.stream);
                if (rc == CUDA_SUCCESS) rc = st->cu.cuEventSynchronize(first);
                bool w0 = rc == CUDA_SUCCESS && rt_write_file_all(fd, tmp, a);
                ok = rt_cuda_sync(st) == CUDA_SUCCESS && w0 && rt_write_file_all(fd, tmp + half, b);
            } else {
                ok = rt_cuda_sync(st) == CUDA_SUCCESS && rc == CUDA_SUCCESS && rt_write_file_all(fd, tmp, a);
            }
        } else {
            if (upload && !rt_read_fd_exact(fd, tmp, n)) {
                ok = false;
                break;
            }
            CUresult rc = upload
                              ? (pinned ? st->cu.cuMemcpyHtoDAsync_v2(dev + off, tmp, n, st->cu.stream)
                                        : rt_cuda_upload_bytes_cap_safe(st, dev + off, tmp, n))
                              : (pinned ? st->cu.cuMemcpyDtoHAsync_v2(tmp, dev + off, n, st->cu.stream)
                                        : st->cu.cuMemcpyDtoH_v2(tmp, dev + off, n));
            if ((pinned && rt_cuda_sync(st) != CUDA_SUCCESS) || rc != CUDA_SUCCESS) {
                if (upload && cuda_err) *cuda_err = true;
                ok = false;
            } else if (!upload && !rt_write_file_all(fd, tmp, n))
                ok = false;
        }
        off += n;
    }
    if (first) (void)st->cu.cuEventDestroy_v2(first);
    if (!pinned) free(tmp);
    return ok;
}

/* Reads directly into reusable pinned storage for large uploads, with no pageable bounce copy. */
static bool rt_cuda_upload_from_fd(RtState *st, CUdeviceptr dst, size_t size, int fd, bool *cuda_err) {
    return rt_cuda_fd_xfer(st, dst, size, fd, true, cuda_err);
}

/* Enqueues DMA on the selected stream, so no pre-sync is needed on the pinned path. */
static bool rt_cuda_download_to_fd(RtState *st, CUdeviceptr src, size_t size, int fd) {
    return rt_cuda_fd_xfer(st, src, size, fd, false, NULL);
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
        uint64_t rio[3] = {0, (uint64_t)cnt, (uint64_t)(uintptr_t)st->slots};
        if (w8e_bio_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), head, (int64_t)head_len,
                                  (uint8_t *)metas, (int64_t)sizeof(metas), (const uint8_t *)rio, 24) < 0)
            return rt_bulk_parse_err(-3);
    }
    b->parse_total_size = (uint64_t)size;
    b->parse_into = into ? 1u : 0u;
    int64_t r = bio_as_parse_batch(head, (int64_t)head_len, (const uint8_t *)metas,
                                   (int64_t)((size_t)(into ? cnt : 0) * sizeof(metas[0])), (uint8_t *)b, 16400);
    if (r < 0) return rt_bulk_parse_err(r);
    b->count = (size_t)r;
    return NULL;
}

static const char *rt_bulk_snap_parse(RtState *st, const uint8_t *frame, size_t size, bool into, RtBulkBatch *b) {
    uint8_t head[RT_BULK_TABLE];
    memcpy(head, frame, 8u);
    int64_t hc = bio_as_parse_header(head, 8, (int64_t)size);
    size_t nhead = hc > 0 ? 8u + (size_t)hc * RT_BULK_DESC : 8u;
    if (hc > 0) memcpy(head + 8u, frame + 8u, nhead - 8u);
    return rt_bulk_parse(st, head, nhead, size, into, b);
}

/* Return errors via the common V1 response path (including CUDA capture abort and poisoning). */
static void rt_bulk_error(int fd, uint64_t id, const char *reason) {
    char code[48];
    uint64_t io[2] = {0, sizeof(code)};
    int64_t doff = w8e_bio_split_err((const uint8_t *)reason, (int64_t)strlen(reason),
                                     (uint8_t *)code, (int64_t)sizeof(code), (const uint8_t *)io, 16);
    if (doff < 0) send_err(fd, id, 0, "ERR_INTERNAL", "invalid bulk error");
    else send_err(fd, id, 0, code, reason + doff);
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

static CUresult rt_bulk_stream_dma(RtState *st, CUstream cs, CUevent pre_rec, CUevent pre_wait, CUevent pre_wait2,
                                   RtBulkDmaLists *dl, bool upload, CUevent post_rec, bool wait_comp, bool *queued) {
    CUresult rc = CUDA_SUCCESS;
    if (pre_rec) {
        rc = st->cu.cuEventRecord(pre_rec, st->cu.stream);
        if (rc == CUDA_SUCCESS) rc = rt_streams_wait_event(st, cs, pre_rec);
    }
    if (rc == CUDA_SUCCESS && pre_wait) rc = rt_streams_wait_event(st, cs, pre_wait);
    if (rc == CUDA_SUCCESS && pre_wait2) rc = rt_streams_wait_event(st, cs, pre_wait2);
    if (rc == CUDA_SUCCESS) rc = rt_bulk_submit_dma(st, dl, upload, cs, true, queued);
    if (rc == CUDA_SUCCESS && post_rec) rc = st->cu.cuEventRecord(post_rec, cs);
    if (rc == CUDA_SUCCESS && wait_comp && post_rec) rc = rt_streams_wait_event(st, st->cu.stream, post_rec);
    return rc;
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
        if (st->cu.cuModuleGetFunction(&pfn, p->scatter_mod, "alien_bulk_param_scatter") == CUDA_SUCCESS) p->param_fn = pfn;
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
    uint64_t io[7] = {0, p->next_slot, (uint64_t)(uintptr_t)p->done_stream, p->done_seq, p->query ? 1u : 0u, 0, 0};
    int64_t act = w8e_bio_ring_plan((const uint8_t *)p->ring, (int64_t)sizeof(p->ring), (uint8_t *)io, 56);
    if (act == 0) return CUDA_SUCCESS;
    if (act == 1 && p->query(p->ring[io[5]].ev) == CUDA_SUCCESS) {
        p->done_seq = p->ring[io[5]].seq;
        p->done_stream = p->ring[io[5]].stream;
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
    if (p->param_fn && bio_as_param_fits((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)))) {
        CUresult prc = rt_bulk_param_upload(st, b, buf, queued);
        if (prc != CUDA_SUCCESS) p->param_fn = NULL;
        return prc;
    }
    RtBulkSlotBuf *r = &p->ring[p->next_slot];
    CUresult rc = rt_bulk_slot_wait(st, r);
    if (rc != CUDA_SUCCESS) return rc;
    uint64_t io[7] = {1, b->count, b->size, p->next_slot, p->scatter_fn ? 1u : 0u, (uint64_t)(uintptr_t)r->host, 0};
    (void)w8e_bio_ring_plan((const uint8_t *)p->ring, (int64_t)sizeof(p->ring), (uint8_t *)io, 56);
    r->busy = false;
    p->next_slot = (unsigned)io[4];
    memcpy(r->host, buf + io[1], (size_t)io[2]);
    if (io[3]) {
        rc = rt_bulk_scatter(st, r, b, (size_t)io[1], queued);
        if (rc != CUDA_SUCCESS) p->scatter_fn = NULL;
    } else {
        RtBulkDmaLists dl;
        (void)bio_as_build_dma_lists((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                     (uint8_t *)&dl, (int64_t)sizeof(dl), (int64_t)io[5], 1);
        rc = rt_bulk_submit_dma(st, &dl, true, st->cu.stream, dl.count > 1u && io[2] / dl.count >= 32768u, queued);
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
    uint64_t io[3] = {3, b->count, st->comp_epoch};
    uint8_t z = 0;
    (void)w8e_bio_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                (const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                &z, 0, (const uint8_t *)io, 24);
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

/* Pinned batches enqueue all copies and join once; failed in-place writes poison. */
static const char *rt_bulk_copy(RtState *st, RtBulkBatch *b, uint8_t *buf, bool upload, bool pinned, bool into) {
    bool device_only = rt_bulk_device_only(st, b), wrote = false;
    if (device_only && upload && b->size <= RT_BULK_INLINE && st->cu.stream && rt_bulk_ring_prepare(st)) {
        bool queued = false;
        CUresult r = rt_bulk_small_async(st, b, buf, &queued);
        if (r == CUDA_SUCCESS && (!st->has_user_streams || !queued || rt_cuda_sync(st) == CUDA_SUCCESS)) {
            if (queued && !st->has_user_streams) rt_bulk_note_queued(st, b);
            return NULL;
        }
        if (r == CUDA_SUCCESS) return "ERR_SESSION_POISONED bulk small upload join failed";
        (void)rt_bulk_dma_err(st, r, into, queued, !queued || rt_cuda_sync(st) == CUDA_SUCCESS,
                              "ERR_SESSION_POISONED bulk small upload failed", "ERR_CUDA bulk small upload rejected");
        if (st->poisoned) return "ERR_SESSION_POISONED bulk small upload failed";
    }
    if (device_only && pinned && b->count > 1u && st->cu.stream && rt_bulk_stage.copy_batch) {
        bool q = false;
        CUresult r = rt_bulk_dma_enqueue(st, b, buf, upload, st->cu.stream, &q);
        CUresult sy = rt_cuda_sync(st);
        if (sy == CUDA_SUCCESS && r == CUDA_SUCCESS) return NULL;
        wrote |= q;
        const char *berr = rt_bulk_dma_err(st, r, false, false, sy == CUDA_SUCCESS,
            "ERR_SESSION_POISONED bulk batch copy failed", "ERR_CUDA bulk batch copy rejected");
        if (st->poisoned) return berr;
    }
    if (st->is_cuda && !pinned && rt_cuda_sync(st) != CUDA_SUCCESS)
        return "ERR_SESSION_POISONED bulk pre-copy sync failed";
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
            queued = wrote = true;
        } else if (upload) {
            memcpy(s->host_ptr, p, e->bytes);
        } else if (s->is_mmap && !rt_memcpy_sigbus_guarded(p, s->host_ptr, e->bytes)) {
            return "ERR_IO bulk mmap read failed";
        } else if (!s->is_mmap) {
            memcpy(p, s->host_ptr, e->bytes);
        }
    }
    if ((queued || rc != CUDA_SUCCESS) &&
        ((pinned && rt_cuda_sync(st) != CUDA_SUCCESS) || (!pinned && upload && !rt_bulk_join_pageable_upload(st))))
        return "ERR_SESSION_POISONED bulk DMA sync failed";
    return rc == CUDA_SUCCESS ? NULL : rt_bulk_dma_err(st, rc, into, wrote, true,
        "ERR_SESSION_POISONED bulk copy failed", "ERR_CUDA bulk copy rejected");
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
    if (lane == RT_BULK_BLOB) {
        uint8_t head[RT_BULK_TABLE];
        int input = rt_bulk_claim(st, b->size);
        if (input < 0) return "ERR_IO missing, truncated or invalid bulk upload blob";
        bool hok = rt_read_fd_exact(input, head, 8u);
        int64_t hc = hok ? bio_as_parse_header(head, 8, (int64_t)b->size) : 0;
        size_t nhead = hc > 0 ? 8u + (size_t)hc * RT_BULK_DESC : 8u;
        const char *err = (!hok || (hc > 0 && !rt_read_fd_exact(input, head + 8u, nhead - 8u)))
                              ? "ERR_IO truncated bulk upload metadata"
                              : rt_bulk_parse(st, head, nhead, b->size, into, b);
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
        return err;
    }
    RtBulkArena *ul_arena = NULL;
    uint8_t *base = rt_bulk_arena_in.base;
    uint64_t *last = &rt_bulk_arena_in.last_ticket;
    if (lane == RT_BULK_RING) {
        uint64_t rio[7] = {2, st->shm_active ? 1u : 0u, b->size, st->shm_req_cap, 0, 0, 0};
        if (w8e_bio_ring_plan((const uint8_t *)rt_bulk_stage.ring, (int64_t)sizeof(rt_bulk_stage.ring),
                              (uint8_t *)rio, 56) < 0)
            return "ERR_INVALID_ARG bulk frame does not fit in the SHM request tail";
        base = (uint8_t *)st->shm_base + st->shm_req_off + (size_t)rio[1];
        last = &rt_bulk_ring_ticket;
    } else if (ulbuf_id > 0) {
        RtBulkUlBuf *ub = rt_bulk_ulbuf_find(ulbuf_id);
        if (!ub) return "ERR_INVALID_ARG unknown or released upload buffer";
        ul_arena = &ub->arena;
        base = ul_arena->base;
        last = &ul_arena->last_ticket;
    }
    if (!base) return "ERR_INVALID_ARG bulk arena is not reserved";
    uint64_t tio[7] = {3, ticket, *last, rt_bulk_get64(base), 0, 0, 0};
    if (w8e_bio_ring_plan((const uint8_t *)rt_bulk_stage.ring, (int64_t)sizeof(rt_bulk_stage.ring),
                          (uint8_t *)tio, 56) < 0)
        return "ERR_INVALID_ARG stale bulk upload ticket";
    *last = ticket;
    *buf = base + RT_BULK_TICKET;
    const char *err = rt_bulk_snap_parse(st, *buf, b->size, into, b);
    if (!err && lane == RT_BULK_SHARED) *pinned = rt_bulk_arena_pin_one(st, ul_arena, b->size, true, ul_arena != NULL);
    return err;
}

/* A CPU pack caches its source values, not just its pointer. Invalidate affected snapshots
 * without freeing caller-owned pack handles (including when the pack itself is overwritten). */
static void rt_bulk_invalidate(RtState *st, const RtBulkBatch *b) {
    ht_dense_invalidate(st);
    if (st->is_cuda || !atomic_load_explicit(&rt_wpack_live, memory_order_relaxed)) return;
    pthread_mutex_lock(&rt_wpack_mu);
    int64_t retired = 0;
    for (size_t j = 0; j < b->count; ++j) {
        const RtBulkEntry *e = &b->entries[j];
        RtWPackEnt req = { st, 0, e->handle, 0, 0, NULL, e->slot->host_ptr, 0, 0, 0, 0 };
        retired += gemm_as_wpack_invalidate((uint8_t *)&rt_wpack_reg, (int64_t)sizeof(rt_wpack_reg),
                                            (const uint8_t *)&req, (int64_t)sizeof(req));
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
    uint64_t io[15] = {2, p->active ? 1u : 0u, p->ticket, p->into ? 1u : 0u, p->b.size, p->done,
                       (uint64_t)(uintptr_t)p->stream, p->b.count, size, ticket, upto, into ? 1u : 0u,
                       st->is_cuda ? 1u : 0u, (uint64_t)(uintptr_t)st->cu.stream, (uint64_t)(uintptr_t)st->slots};
    uint8_t z = 0;
    return w8e_bio_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)p->b.entries,
                                 (int64_t)(p->b.count * sizeof(RtBulkEntry)), &z, 0, (const uint8_t *)io, 120) != 0;
}

/* Serve one staged part. Intermediate parts reply "OK <id>" right after enqueueing.
 * A new staged upload validates and allocates exactly as the one-shot path does, keeping
 * the private descriptor snapshot for continuation parts. */
static const char *rt_bulk_stage_part(RtState *st, int fd, uint64_t id, uint64_t size, uint64_t ticket, uint64_t upto,
                                      bool into) {
    RtBulkPending *p = &rt_bulk_pending;
    const char *err = NULL;
    if (!rt_bulk_stage_matches(st, p, size, ticket, upto, into)) {
        rt_bulk_stage_abort(st);
        if (st->poisoned) return "ERR_SESSION_POISONED abandoned staged bulk update";
        memset(p, 0, sizeof(*p));
        p->b.size = (size_t)size;
        uint8_t *buf = NULL;
        bool pinned = false;
        if (st->is_cuda && !rt_bulk_stage.stage_event &&
            st->cu.cuEventCreate(&rt_bulk_stage.stage_event, 2u) != CUDA_SUCCESS) {
            rt_bulk_stage.stage_event = NULL;
            return "ERR_UNSUPPORTED staged bulk upload needs a CUDA event";
        }
        err = rt_bulk_input(st, RT_BULK_SHARED, ticket, 0, into, &p->b, &buf, &pinned, NULL);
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
    }
    CUresult rc = rt_bulk_stage_enqueue(st, p, rt_bulk_arena_in.base + RT_BULK_TICKET, (size_t)upto);
    if (rc != CUDA_SUCCESS) {
        rt_bulk_stage_abort(st);
        return rt_bulk_dma_err(st, rc, false, false, true,
                               "ERR_SESSION_POISONED staged bulk copy failed", "ERR_CUDA staged bulk copy rejected");
    }
    if (upto == size) {
        p->active = false;
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_bulk_unwind(st, &p->b, p->allocated);
            return "ERR_SESSION_POISONED staged bulk DMA sync failed";
        }
        rt_bulk_reply_handles(st, fd, id, &p->b, p->allocated);
    } else {
        send_ok(fd, id, NULL);
    }
    return NULL;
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

/* Unified double-buffered pinned H2D/D2H for an unregistered arena, scheduled by w8e_bio_pipe_next (op=0).
 * Upload copies piece k into staging half (k & 1) once that half's previous DMA has finished, then enqueues
 * H2D async on st->cu.stream. Download copies out piece k - 1 while piece k is in flight, refilling a half
 * only after its previous piece was copied out. Returns NULL when done, RT_BULK_PIPE_NA when staging is
 * unavailable (nothing was enqueued), or a V1 error after joining. */
static const char *rt_bulk_pipe_xfer(RtState *st, const RtBulkBatch *b, uint8_t *buf, bool upload, bool into) {
    uint64_t eio[8] = {2, rt_bulk_device_only(st, b) ? 1u : 0u,
                       (upload ? st->cu.cuMemcpyHtoDAsync_v2 != NULL : st->cu.cuMemcpyDtoHAsync_v2 != NULL) ? 1u : 0u,
                       (uint64_t)(int64_t)rt_bulk_stage.arena_pin, b->size, b->count, 0, 0};
    uint8_t ez = 0;
    if (!w8e_bio_state_op(&ez, 0, &ez, 0, (uint8_t *)eio, 64)) return RT_BULK_PIPE_NA;
    RtBulkStage *g = &rt_bulk_stage;
    uint8_t *stage = rt_bulk_pipe_stage_ready(st, upload);
    if (!stage) return RT_BULK_PIPE_NA;
    uint64_t cur[6] = {0, b->count, 0, 0, 0, 0}, po[6] = {0};
    CUresult rc = CUDA_SUCCESS;
    uint8_t *pend = NULL;
    size_t pend_n = 0;
    unsigned k = 0;
    bool queued = false;
    while (rc == CUDA_SUCCESS &&
           w8e_bio_pipe_next((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                             (uint8_t *)cur, 48, (uint8_t *)po, 48) == 1) {
        CUdeviceptr dev = (CUdeviceptr)po[0];
        size_t boff = (size_t)po[1], n = (size_t)po[2];
        unsigned half = (unsigned)po[3];
        k = (unsigned)po[4] + 1u;
        uint8_t *sh = stage + (size_t)half * RT_BULK_PIPE_CHUNK;
        if (upload) {
            if (po[4] >= 2u) rc = st->cu.cuEventSynchronize(g->pipe_ev[half]);
            if (rc == CUDA_SUCCESS) {
                memcpy(sh, buf + boff, n);
                rc = st->cu.cuMemcpyHtoDAsync_v2(dev, sh, n, st->cu.stream);
            }
            if (rc == CUDA_SUCCESS) {
                queued = true;
                rc = st->cu.cuEventRecord(g->pipe_ev[half], st->cu.stream);
            }
        } else {
            rc = st->cu.cuMemcpyDtoHAsync_v2(sh, dev, n, st->cu.stream);
            if (rc == CUDA_SUCCESS) rc = st->cu.cuEventRecord(g->pipe_ev[half], st->cu.stream);
            if (rc == CUDA_SUCCESS && pend) {
                rc = st->cu.cuEventSynchronize(g->pipe_ev[(k - 2u) & 1u]);
                if (rc == CUDA_SUCCESS) memcpy(pend, stage + (size_t)((k - 2u) & 1u) * RT_BULK_PIPE_CHUNK, pend_n);
            }
            pend = buf + boff;
            pend_n = n;
        }
    }
    if (rc == CUDA_SUCCESS && k > 0u) {
        rc = st->cu.cuEventSynchronize(g->pipe_ev[(k - 1u) & 1u]);
        if (rc == CUDA_SUCCESS && !upload && pend)
            memcpy(pend, stage + (size_t)((k - 1u) & 1u) * RT_BULK_PIPE_CHUNK, pend_n);
    }
    if (rc == CUDA_SUCCESS) {
        if (upload && k > 0u) st->cuda_syncs++;
        return NULL;
    }
    return rt_bulk_dma_err(st, rc, upload && into, queued, rt_cuda_sync(st) == CUDA_SUCCESS,
                           upload ? "ERR_SESSION_POISONED bulk staged upload failed"
                                  : "ERR_SESSION_POISONED bulk staged download failed",
                           upload ? "ERR_CUDA bulk staged upload rejected" : "ERR_CUDA bulk staged download rejected");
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
    uint64_t oio[6 + RT_BULK_COUNT];
    uint64_t d2h_cnt = rt_bulk_stage.d2h_pending ? (uint64_t)rt_bulk_stage.d2h_pending_count : 0u;
    oio[0] = 5;
    oio[1] = b->count;
    oio[2] = (uint64_t)(uintptr_t)buf;
    oio[3] = st->comp_any_slot_epoch;
    oio[4] = st->comp_completed_epoch;
    oio[5] = d2h_cnt;
    if (d2h_cnt > 0) memcpy(oio + 6, rt_bulk_stage.d2h_pending_handles, (size_t)d2h_cnt * sizeof(uint64_t));
    if (w8e_bio_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)b->entries,
                              (int64_t)(b->count * sizeof(RtBulkEntry)), (uint8_t *)&cfg, (int64_t)sizeof(cfg),
                              (const uint8_t *)oio, (int64_t)((6u + d2h_cnt) * 8u)) < 0)
        return RT_BULK_PIPE_NA;
    RtBulkDmaLists dl;
    int64_t nr =
        bio_as_plan_h2d_overlap((const uint8_t *)b->entries, (int64_t)(b->count * sizeof(RtBulkEntry)),
                                (const uint8_t *)&cfg, (int64_t)sizeof(cfg), (uint8_t *)&dl, (int64_t)sizeof(dl));
    if (nr <= 0) return nr == 0 ? NULL : RT_BULK_PIPE_NA;
    uint64_t wait_epoch = dl.need_comp_wait ? (st->comp_epoch ? st->comp_epoch : 1u) : 0u;
    bool queued = false;
    CUresult rc = rt_bulk_stream_dma(st, h2d_s, dl.need_comp_wait ? comp_ev : NULL, NULL,
                                     dl.need_d2h_wait ? d2h_done_ev : NULL, &dl, true, h2d_ev, true, &queued);
    if (rc == CUDA_SUCCESS) {
        if (defer_join) {
            if (dl.need_comp_wait) st->comp_epoch = wait_epoch + 1u;
            if (out_ev) *out_ev = h2d_ev;
            if (out_wait_epoch) *out_wait_epoch = wait_epoch;
            return NULL;
        }
        if (rt_bulk_join_ev(st, h2d_ev, wait_epoch, false, true)) return NULL;
        rc = (CUresult)1;
    }
    return rt_bulk_dma_err(st, rc, into, queued, st->cu.cuStreamSynchronize(h2d_s) == CUDA_SUCCESS,
                           "ERR_SESSION_POISONED bulk overlap upload failed", "ERR_CUDA bulk overlap upload rejected");
}

/* Prepare all new slots before copying and unwind only slots this request actually allocated. */
static const char *rt_bulk_upload(RtState *st, int fd, uint64_t id, char **toks, int ntoks, bool into, bool overlap,
                                  RtBulkLane lane) {
    uint64_t uio[8] = {0};
    if (rt_bulk_pack_toks_parse(toks, ntoks, 0, (int64_t)lane, ntoks, uio, sizeof(uio)) != 0) {
        rt_bulk_stage_abort(st);
        return "ERR_PARSE invalid bulk upload size or ticket";
    }
    uint64_t size = uio[3], ticket = uio[4], upto = uio[5], ulbuf_id = uio[6];
    const char *text = lane == RT_BULK_TEXT ? toks[1] : NULL;
    if (overlap && upto < size) {
        rt_bulk_stage_abort(st);
        return "ERR_PARSE overlap bulk upload takes no staged part";
    }
    if (!overlap && ulbuf_id == 0 && lane == RT_BULK_SHARED &&
        (upto < size || rt_bulk_stage_matches(st, &rt_bulk_pending, size, ticket, upto, into)))
        return rt_bulk_stage_part(st, fd, id, size, ticket, upto, into);
    rt_bulk_stage_abort(st);
    if (st->poisoned) return "ERR_SESSION_POISONED abandoned staged bulk update";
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
        else if (lane == RT_BULK_SHARED && !pinned) {
            err = rt_bulk_pipe_xfer(st, &b, buf, true, into);
            pinned = err != RT_BULK_PIPE_NA;
        }
        if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, &b, buf, true, pinned, into);
    }
    uint64_t copied = rt_bulk_now();
    if (lane == RT_BULK_BLOB && !pinned) free(buf);
    if (err) {
        rt_bulk_unwind(st, &b, allocated);
        return err;
    }
    rt_bulk_reply_handles(st, fd, id, &b, allocated);
    rt_bulk_prof_add(0, pinned, start, parsed, slots, copied, rt_bulk_now());
    return NULL;
}

/* SHM binary frame 0x03 (see rt_shm.h): an in-place MLB1 update that sits in the shared request buffer,
 * so the client needs no septet encoding, file or extra syscall. Like the ring lane, only the descriptor
 * table is snapshotted and validated; payload bytes are copied straight to the targets (a racing peer can
 * change only its own payload). Writes "OK h1 .. hn\n" or "ERR 0 0 <code> <msg>\n"; *ok reports success. */
static uint32_t rt_bulk_shm_into(RtState *st, const uint8_t *frame, size_t size, uint8_t *resp, uint32_t cap,
                                 bool *ok) {
    *ok = false;
    rt_bulk_stage_abort(st);
    uint64_t sio[8] = {4, st->is_inproc ? 1u : 0u, st->is_metal ? 1u : 0u, st->cu.is_capturing ? 1u : 0u,
                       st->poisoned ? 1u : 0u, size, 0, 0};
    uint8_t z = 0;
    static const char *const shm_errs[5] = {NULL, "ERR_UNSUPPORTED bulk RPC requires a CPU or CUDA daemon",
        "ERR_CAPTURE bulk I/O is not allowed during CUDA Graph capture",
        "ERR_SESSION_POISONED session is poisoned", "ERR_INVALID_ARG binary bulk frame size"};
    const char *err = shm_errs[w8e_bio_state_op(&z, 0, &z, 0, (uint8_t *)sio, 64)];
    RtBulkBatch b = {.size = size};
    if (!err) err = rt_bulk_snap_parse(st, frame, size, true, &b);
    if (!err) {
        rt_bulk_invalidate(st, &b);
        err = rt_bulk_copy(st, &b, (uint8_t *)(uintptr_t)frame, true, false, true);
    }
    char out[RT_BULK_COUNT * 21u + 128u];
    size_t len = 0;
    if (err) {
        uint64_t io[2] = {2, 0};
        int64_t r = w8e_bio_split_err((const uint8_t *)err, (int64_t)strlen(err),
                                      (uint8_t *)out, (int64_t)sizeof(out), (const uint8_t *)io, 16);
        len = r > 0 ? (size_t)r : 0u;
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
    RtBulkBatch b = {.count = 1u, .size = 0};
    uint64_t io[8] = {5, (uint64_t)hr, n, cap, rt_bulk_prefetch.h, rt_bulk_prefetch.bytes,
                      rt_bulk_stage.ptr ? 1u : 0u, (uint64_t)(uintptr_t)st->slots};
    int64_t act = w8e_bio_state_op((uint8_t *)st->slots, (int64_t)sizeof(st->slots),
                                   (uint8_t *)&b.entries[0], (int64_t)sizeof(RtBulkEntry), (uint8_t *)io, 64);
    if (act <= 0) return n;
    size_t nb = (size_t)io[1];
    if (act == 2) {
        memcpy(resp + n, rt_bulk_stage.ptr, nb);
        return n + (uint32_t)nb;
    }
    b.size = nb;
    uint8_t *pin = rt_bulk_pin(st, nb ? nb : 1u, false);
    uint8_t *buf = pin ? pin : rt_bulk_text_buf;
    if (nb && rt_bulk_copy(st, &b, buf, false, pin != NULL, false)) return n;
    if (nb) memcpy(resp + n, buf, nb);
    return n + (uint32_t)nb;
}

/* ---------------------------------------------------------------------------
 * Download, inline download, async/wait download, and profile RPC
 * ------------------------------------------------------------------------- */
static const char *rt_bulk_describe_hs(RtState *st, const uint64_t *hs, size_t n, RtBulkBatch *b) {
    if (n == 0 || n > RT_BULK_COUNT) return "ERR_PARSE invalid bulk handle count";
    RtBulkSlotMeta metas[RT_BULK_COUNT];
    uint64_t rio[3] = {1, n, (uint64_t)(uintptr_t)st->slots};
    if (w8e_bio_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)hs,
                              (int64_t)(n * sizeof(uint64_t)), (uint8_t *)metas, (int64_t)sizeof(metas),
                              (const uint8_t *)rio, 24) != (int64_t)n)
        return "ERR_PARSE invalid bulk handle count";
    for (size_t i = 0; i < n; ++i) b->entries[i].handle = hs[i];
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
    uint64_t io[4 + RT_BULK_COUNT];
    if (rt_bulk_pack_toks_parse(toks, ntoks, 4, ntoks, 0, io, sizeof(io)) != ntoks)
        return "ERR_PARSE invalid bulk handle";
    return rt_bulk_describe_hs(st, io + 4, (size_t)ntoks, b);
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
    const char *err = !pinned ? rt_bulk_pipe_xfer(st, b, buf, false, false) : RT_BULK_PIPE_NA;
    return err == RT_BULK_PIPE_NA ? rt_bulk_copy(st, b, buf, false, pinned, false) : err;
}

/* Reply "OK <id> <size> <token>" for DOWNLOAD_MULTI_ARENA_ASYNC / WAIT. */
static void rt_bulk_reply_pair(int fd, uint64_t id, uint64_t a, uint64_t b) {
    char payload[48];
    (void)w8e_bio_fmt_misc(0, (int64_t)a, (int64_t)b, 0, 0, (uint8_t *)payload, (int64_t)sizeof(payload));
    send_ok(fd, id, payload);
}

static void rt_bulk_d2h_record_done(int fd, uint64_t id, size_t size, bool pending, uint64_t ready_ep,
                                    const RtBulkBatch *b) {
    uint64_t io[8] = {3, b ? b->count : 0u, rt_bulk_stage.d2h_token_seq, (pending && b) ? 1u : 0u, 0, 0, 0, 0};
    uint8_t z = 0;
    uint64_t tok = (uint64_t)w8e_bio_state_op(
        (uint8_t *)rt_bulk_stage.d2h_pending_handles, (int64_t)sizeof(rt_bulk_stage.d2h_pending_handles),
        b ? (uint8_t *)(uintptr_t)b->entries : &z, b ? (int64_t)(b->count * sizeof(RtBulkEntry)) : 0,
        (uint8_t *)io, 64);
    rt_bulk_stage.d2h_token_seq = tok;
    rt_bulk_stage.d2h_pending = pending;
    rt_bulk_stage.d2h_pending_size = size;
    rt_bulk_stage.d2h_pending_token = tok;
    if (pending && b) {
        rt_bulk_stage.d2h_ready_epoch = ready_ep;
        rt_bulk_stage.d2h_pending_count = b->count;
    }
    rt_bulk_reply_pair(fd, id, size, tok);
}

/* Unified download handler: mode 0=blob, 1=arena, 2=async (d2h_stream with wait token, ordering st->cu.stream
 * behind d2h_done_ev so later mutations never tear an in-flight snapshot), 3=inline SHM ("OK <id> " frame ".",
 * falling back to arena when larger than RT_BULK_DL_INLINE or remaining SHM response space). */
static const char *rt_bulk_download_exec(RtState *st, int fd, uint64_t id, char **toks, int ntoks, int mode) {
    if (mode != 3 && !rt_bulk_d2h_drain(st)) return "ERR_SESSION_POISONED pending async download failed";
    if (mode == 1) {
        rt_bulk_stage.d2h_pending_size = 0;
        rt_bulk_stage.d2h_pending_token = 0;
    }
    uint64_t start = mode <= 1 ? rt_bulk_now() : 0u;
    RtBulkBatch b;
    const char *err = (mode == 3 && !st->shm_resp_capture)
                          ? "ERR_UNSUPPORTED inline bulk download needs the SHM ring"
                          : rt_bulk_describe(st, toks, ntoks, &b);
    if (!err && (mode == 1 || mode == 2) && !rt_bulk_arena_out.base) err = "ERR_INVALID_ARG bulk arena is not reserved";
    if (err) return err;
    if (mode == 3) {
        char head[32];
        uint8_t z = 0;
        size_t hn = (size_t)w8e_bio_fmt_misc(1, (int64_t)id, 0, 0, 0, (uint8_t *)head, (int64_t)sizeof(head));
        if (!w8e_bio_fmt_misc(3, (int64_t)b.size, (int64_t)st->shm_resp_pos, (int64_t)st->shm_resp_cap, (int64_t)hn, &z, 0))
            return rt_bulk_download_exec(st, fd, id, toks, ntoks, 1);
        uint8_t *pin = rt_bulk_pin(st, b.size, false);
        uint8_t *buf = pin ? pin : rt_bulk_text_buf;
        rt_bulk_metadata(&b, buf);
        err = rt_bulk_copy(st, &b, buf, false, pin != NULL, false);
        if (!err && st->poisoned) err = "ERR_SESSION_POISONED bulk download failed";
        if (err) return err;
        if (send_all(fd, head, hn) && send_all(fd, (const char *)buf, b.size)) (void)send_all(fd, ".", 1);
        return NULL;
    }
    bool shared = (mode != 0);
    uint8_t *pin = shared ? NULL : rt_bulk_pin(st, b.size, false);
    bool pinned = shared ? rt_bulk_arena_pin_one(st, NULL, b.size, false, false) : pin != NULL;
    uint8_t *buf = shared ? rt_bulk_dl_begin(&b) : (pin ? pin : (uint8_t *)malloc(b.size));
    if (!buf) return "ERR_OOM bulk host buffer allocation failed";
    if (mode == 2) {
        CUstream d2h_s = NULL;
        CUevent ready_ev = NULL, done_ev = NULL;
        if (pinned && !st->has_user_streams && rt_bulk_device_only(st, &b) &&
            rt_streams_ensure_copy(st, NULL, &d2h_s, NULL, &ready_ev, &done_ev, NULL)) {
            RtBulkDmaLists dl;
            if (bio_as_build_dma_lists((const uint8_t *)b.entries, (int64_t)(b.count * sizeof(RtBulkEntry)),
                                       (uint8_t *)&dl, (int64_t)sizeof(dl), (int64_t)(uint64_t)(uintptr_t)buf, 0) == 0) {
                rt_bulk_d2h_record_done(fd, id, b.size, false, 0, NULL);
                return NULL;
            }
            uint64_t ready_epoch = st->comp_epoch ? st->comp_epoch : 1u;
            bool queued = false;
            CUresult rc = rt_bulk_stream_dma(st, d2h_s, ready_ev, NULL, NULL, &dl, false, done_ev, true, &queued);
            if (rc == CUDA_SUCCESS) {
                st->comp_epoch = ready_epoch + 1u;
                rt_bulk_d2h_record_done(fd, id, b.size, true, ready_epoch, &b);
                return NULL;
            }
            return rt_bulk_dma_err(st, rc, false, false, st->cu.cuStreamSynchronize(d2h_s) == CUDA_SUCCESS,
                                   "ERR_SESSION_POISONED bulk async download failed",
                                   "ERR_CUDA bulk async download rejected");
        }
    }
    if (!shared) rt_bulk_metadata(&b, buf);
    uint64_t parsed = mode <= 1 ? rt_bulk_now() : 0u;
    err = shared ? rt_bulk_dl_joined(st, &b, buf, pinned) : rt_bulk_copy(st, &b, buf, false, pinned, false);
    uint64_t copied = mode <= 1 ? rt_bulk_now() : 0u;
    if (!err && !shared && !rt_bulk_write_blob(st, buf, b.size)) err = "ERR_IO writing bulk download blob failed";
    if (!shared && !pin) free(buf);
    if (err) return err;
    if (mode == 2) {
        rt_bulk_d2h_record_done(fd, id, b.size, false, 0, NULL);
    } else {
        send_ok_u64(fd, id, b.size);
        rt_bulk_prof_add(1, pinned, start, parsed, parsed, copied, rt_bulk_now());
    }
    return NULL;
}

/* Reset, enable or retrieve cumulative stage nanoseconds (up then down) for a warmed workload. */
static const char *rt_bulk_profile_rpc(int fd, uint64_t id, char **toks, int ntoks) {
    if (ntoks == 1 && bio_as_match_subcmd((const uint8_t *)toks[0], (int64_t)strlen(toks[0])) == 4) {
        memset(rt_bulk_timing, 0, sizeof(rt_bulk_timing));
        rt_bulk_profile = true;
        send_ok(fd, id, NULL);
        return NULL;
    }
    if (ntoks != 0) return "ERR_PARSE expected UPLOAD_MULTI_PROFILE [reset]";
    rt_bulk_profile = false;
    char reply[512] = {0};
    (void)bio_as_fmt_profile((const uint8_t *)rt_bulk_timing, (int64_t)sizeof(rt_bulk_timing), (uint8_t *)reply,
                             (int64_t)sizeof(reply));
    send_ok(fd, id, reply);
    return NULL;
}

/* Wait for the most recent DOWNLOAD_MULTI_ARENA_ASYNC to land in the output arena. */
static const char *rt_bulk_download_wait(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    uint64_t io[8] = {0};
    if (rt_bulk_pack_toks_parse(toks, ntoks, 2, ntoks, 0, io, sizeof(io)) != 0)
        return "ERR_PARSE expected DOWNLOAD_MULTI_ARENA_WAIT [token]";
    if (ntoks == 1 && io[2] != rt_bulk_stage.d2h_pending_token)
        return "ERR_INVALID_ARG stale or mismatched async download wait token";
    size_t sz = rt_bulk_stage.d2h_pending_size;
    uint64_t tok = rt_bulk_stage.d2h_pending_token;
    bool ok = rt_bulk_d2h_drain(st);
    rt_bulk_stage.d2h_pending_size = 0;
    rt_bulk_stage.d2h_pending_token = 0;
    if (!ok) return "ERR_SESSION_POISONED bulk async download wait failed";
    if (ntoks == 1) rt_bulk_reply_pair(fd, id, sz, tok);
    else send_ok_u64(fd, id, sz);
    return NULL;
}

/* ---------------------------------------------------------------------------
 * CR9-W3 / CR10-W4 fused single-roundtrip lanes: UL_RUN_DL
 * ------------------------------------------------------------------------- */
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
    bool pinned = rt_bulk_arena_pin_one(st, NULL, pb->size, false, false);
    uint8_t *buf = rt_bulk_dl_begin(pb);
    CUstream d2h_s = NULL;
    if (pinned && !st->has_user_streams && rt_bulk_device_only(st, pb) && q->comp_recorded &&
        rt_bulk_pipe_event(st, &q->dl_ev) && rt_streams_ensure_copy(st, NULL, &d2h_s, NULL, NULL, NULL, NULL)) {
        RtBulkDmaLists dl;
        bool queued = false;
        CUresult rc = bio_as_build_dma_lists((const uint8_t *)pb->entries, (int64_t)(pb->count * sizeof(RtBulkEntry)),
                                             (uint8_t *)&dl, (int64_t)sizeof(dl), (int64_t)(uint64_t)(uintptr_t)buf, 0) < 0
                          ? (CUresult)1
                          : rt_bulk_stream_dma(st, d2h_s, NULL, q->comp_ev, NULL, &dl, false, q->dl_ev, false, &queued);
        if (rc == CUDA_SUCCESS) {
            *async = true;
            return NULL;
        }
        const char *perr = rt_bulk_dma_err(st, rc, true, queued, st->cu.cuStreamSynchronize(d2h_s) == CUDA_SUCCESS,
                                           "ERR_SESSION_POISONED pipelined download failed",
                                           "ERR_CUDA pipelined download rejected");
        if (st->poisoned) return perr;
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
    bool ok = !async || rt_bulk_join_ev(st, q->dl_ev, q->epoch, true, false);
    if (ok) {
        rt_bulk_free_hs(st, q->hs, q->n);
        q->active = false;
        q->comp_recorded = false;
        q->n = 0;
    }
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
    } else if (!pinned)
        err = rt_bulk_pipe_xfer(st, b, buf, true, true);
    if (err == RT_BULK_PIPE_NA) err = rt_bulk_copy(st, b, buf, true, pinned, true);
    return err;
}

typedef struct {
    char *ptoks[RT_PLAN_MAX_IO + 16];
    RtSlot *in_slots[RT_PLAN_MAX_IO];
    uint64_t in_hs[RT_PLAN_MAX_IO];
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
    (void)w8e_bio_fmt_misc(2, (int64_t)id, 0, 0, 0, (uint8_t *)id_tok, (int64_t)sizeof(id_tok));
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
        if (!k->failed) rt_bulk_free_hs(st, k->hs, (size_t)k->n_out);
        return false;
    }
    if (k->n_out <= 0 || (unsigned)k->n_out > RT_BULK_COUNT) {
        rt_bulk_free_hs(st, k->hs, (size_t)k->n_out);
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
    uint64_t uio[8] = {0};
    if (rt_bulk_pack_toks_parse(toks, 3, 0, (int64_t)RT_BULK_SHARED, 3, uio, sizeof(uio)) != 0 || uio[6] == 0)
        return "ERR_PARSE fused bulk run expects <size> <ticket> @<ulbuf>";
    b->size = (size_t)uio[3];
    const char *err = rt_bulk_input(st, RT_BULK_SHARED, uio[4], uio[6], true, b, buf, pinned, NULL);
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
    uint64_t io[2] = {1, sizeof(code)};
    int64_t doff = w8e_bio_split_err((const uint8_t *)err, (int64_t)strlen(err),
                                     (uint8_t *)code, (int64_t)sizeof(code), (const uint8_t *)io, 16);
    rt_bulk_fused_fail(st, fd, id, 0, code, doff >= 0 ? err + doff : "bulk error");
}

/* CR10-W4 direct zero-copy sync fast path: when the plan already has a matching live CUDA Graph,
 * enqueue H2D -> stage_inputs (0-op when bound) -> cuGraphLaunch -> D2H directly from pl->cg_out_bufs
 * into the pinned DlBuf on st->cu.stream and join once. Eliminates rt_alloc_slot, the D2D output copy
 * (e.g. 13.6 MB at TBE26 B=2048), rt_free_slot_idx, and PLAN_RUN token re-parsing. Returns false with
 * zero state mutation whenever any precondition misses, falling back to handle_plan_run cleanly. */
static bool rt_bulk_fused_sync_cg_direct(RtState *st, int fd, uint64_t id, RtBulkScratch *bs, RtBulkBatch *b,
                                         uint8_t *buf, bool pinned, RtCompiledPlan *pl, uint64_t ni, char **in_toks) {
    RtBulkStage *g = &rt_bulk_stage;
    if (!g->direct_cg) {
        const char *e = getenv("ALIEN_ML_BULK_DIRECT_CG");
        g->direct_cg = (e && strcmp(e, "0") == 0) ? 2 : 1;
    }
    if (g->direct_cg >= 2 || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || !st->cu.stream ||
        !rt_plan_async_allowed(st) || !pinned || !rt_bulk_device_only(st, b) || !pl ||
        ni != (uint64_t)pl->n_inputs || pl->has_paged_append || !pl->cgraph_enable || st->plan_cgraph_mode < 0 ||
        pl->cg_disabled || !pl->cg_captured || pl->cg_bind_pending || pl->cg_n_out <= 0 ||
        (unsigned)pl->cg_n_out > RT_BULK_COUNT || rt_plan_has_dirty_zero_once(pl))
        return false;
    RtSlot **in_slots = bs->in_slots;
    for (uint64_t i = 0; i < ni; ++i)
        if (!rt_parse_u64(in_toks[i], &bs->in_hs[i])) return false;
    uint64_t rio[4] = {4, ni, (uint64_t)(uintptr_t)st->slots, 0};
    if (w8e_bio_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)bs->in_hs,
                              (int64_t)(ni * 8u), (uint8_t *)in_slots, (int64_t)(ni * sizeof(*in_slots)),
                              (const uint8_t *)rio, 32) < 0)
        return false;
    for (uint64_t i = 0; i < ni; ++i)
        if (pl->cg_in_bound[i] && in_slots[i]->dev_ptr != pl->cg_in_ptrs[i]) return false;
    if (!rt_plan_cg_sig_match(st, pl, in_slots, (int)ni) || !rt_plan_ref_handles_live(st, pl) ||
        rt_plan_input_aliases_update(st, pl, in_slots, (int)ni))
        return false;
    RtBulkBatch *ob = &bs->cg_ob;
    RtBulkSlotMeta metas[RT_BULK_COUNT];
    uint64_t cg_outs[RT_BULK_COUNT * 4];
    size_t nout = (size_t)pl->cg_n_out;
    for (size_t j = 0; j < nout; ++j) {
        cg_outs[4 * j] = pl->cg_out_nbytes[j] ? (uint64_t)rt_plan_cg_out_src(pl, (int)j) : 0u;
        cg_outs[4 * j + 1] = (uint64_t)pl->cg_out_nbytes[j];
        cg_outs[4 * j + 2] = (uint64_t)pl->cg_out_numel[j];
        cg_outs[4 * j + 3] = (uint64_t)pl->cg_out_dtype[j];
    }
    int64_t osz = w8e_bio_cg_direct_plan((const uint8_t *)cg_outs, (int64_t)(nout * 32u), (int64_t)nout,
                                         (uint8_t *)metas, (int64_t)sizeof(metas),
                                         (uint8_t *)ob->entries, (int64_t)(nout * sizeof(RtBulkEntry))) == (int64_t)nout
                      ? bio_as_describe((const uint8_t *)metas, (int64_t)(nout * sizeof(metas[0])),
                                        (uint8_t *)ob->entries, (int64_t)(nout * sizeof(RtBulkEntry)))
                      : -1;
    if (osz < 0) return false;
    ob->count = nout;
    ob->size = (size_t)osz;
    RtPlanOptimTxn optim_txn = {0};
    char oec[64] = {0}, oeb[256] = {0};
    if (rt_plan_optim_rounds_prepare(st, pl, &optim_txn, oec, oeb, sizeof(oeb)) <= 0 ||
        !rt_bulk_arena_pin_one(st, NULL, ob->size, false, false))
        return false;
    rio[3] = st->comp_epoch ? st->comp_epoch : 1u;
    (void)w8e_bio_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)bs->in_hs,
                                (int64_t)(ni * 8u), (uint8_t *)in_slots, (int64_t)(ni * sizeof(*in_slots)),
                                (const uint8_t *)rio, 32);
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
    if (launched) rt_plan_optim_rounds_apply(&optim_txn);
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
static void rt_bulk_fused_sync(RtState *st, int fd, uint64_t id, RtBulkScratch *bs, RtBulkBatch *b, uint8_t *buf,
                               bool pinned, RtCompiledPlan *pl, uint64_t ni, char **toks, int ntoks) {
    if (rt_bulk_fused_sync_cg_direct(st, fd, id, bs, b, buf, pinned, pl, ni, toks + 2)) return;
    const char *err = rt_bulk_fused_upload_ex(st, b, buf, pinned, false, NULL, NULL);
    if (err) {
        rt_bulk_fused_fail_str(st, fd, id, err);
        return;
    }
    const char *code = NULL, *msg = NULL;
    int at = 0;
    if (!rt_bulk_fused_plan(st, id, toks, ntoks, &code, &msg, &at)) {
        rt_bulk_fused_fail(st, fd, id, at, code, msg);
        return;
    }
    RtPlanSink *sink = &((RtPlanScratch *)st->plan_scratch)->sink;
    RtBulkBatch *ob = &bs->ob;
    err = rt_bulk_describe_hs(st, sink->hs, (size_t)sink->n_out, ob);
    if (!err) {
        bool dpin = rt_bulk_arena_pin_one(st, NULL, ob->size, false, false);
        uint8_t *dst = rt_bulk_dl_begin(ob);
        bool queued = false, tried = dpin && rt_bulk_device_only(st, ob) && st->cu.stream;
        CUresult rc = tried ? rt_bulk_dma_enqueue(st, ob, dst, false, st->cu.stream, &queued) : CUDA_SUCCESS;
        if (tried && rc == CUDA_SUCCESS)
            err = rt_cuda_sync(st) == CUDA_SUCCESS ? NULL : "ERR_SESSION_POISONED fused bulk join failed";
        else if (tried && (queued || !rt_bulk_cuda_rejected(rc))) {
            st->poisoned = true;
            err = "ERR_SESSION_POISONED fused bulk download failed";
        } else err = rt_bulk_dl_joined(st, ob, dst, dpin);
    }
    rt_bulk_free_hs(st, sink->hs, (size_t)sink->n_out);
    if (err) rt_bulk_fused_fail_str(st, fd, id, err);
    else rt_bulk_fused_reply(fd, id, ob);
}

/* pipe / drain: D2H(previous) on d2h_stream || H2D(this) || compute(this); joins only the D2H (+ deferred H2D). */
static void rt_bulk_fused_pipe(RtState *st, int fd, uint64_t id, RtBulkScratch *bs, RtBulkBatch *b, uint8_t *buf,
                               bool pinned, char **toks, int ntoks, bool drain) {
    RtBulkBatch *pb = &bs->ob;
    RtBulkPipe *q = &rt_bulk_pipe;
    bool had_prev = q->active, dl_async = false;
    const char *err = had_prev ? rt_bulk_pipe_dl_start(st, pb, &dl_async) : NULL;
    CUevent h2d_ev = NULL;
    uint64_t h2d_wait_epoch = 0;
    if (!err && !drain) err = rt_bulk_fused_upload_ex(st, b, buf, pinned, true, &h2d_ev, &h2d_wait_epoch);
    const char *code = NULL, *msg = NULL;
    int at = 0;
    bool ran = !err && !drain && rt_bulk_fused_plan(st, id, toks, ntoks, &code, &msg, &at);
    bool h2d_ok = !h2d_ev || rt_bulk_join_ev(st, h2d_ev, h2d_wait_epoch, false, false);
    bool joined = rt_bulk_pipe_dl_finish(st, dl_async);
    if (!err && !drain && !ran) err = "";
    if (!h2d_ok && !err) err = "ERR_SESSION_POISONED pipelined upload join failed";
    if (!joined && !err) err = "ERR_SESSION_POISONED pipelined download join failed";
    RtPlanSink *sink = ran ? &((RtPlanScratch *)st->plan_scratch)->sink : NULL;
    if (ran && !err) {
        uint64_t pio[3 + RT_BULK_COUNT];
        pio[0] = 6;
        pio[1] = (uint64_t)sink->n_out;
        pio[2] = st->comp_epoch;
        memcpy(pio + 3, sink->hs, (size_t)sink->n_out * sizeof(uint64_t));
        if (w8e_bio_state_op((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (uint8_t *)q->hs,
                             (int64_t)sizeof(q->hs), (uint8_t *)pio, (int64_t)sizeof(pio)) != (int64_t)sink->n_out) {
            rt_bulk_free_hs(st, sink->hs, (size_t)sink->n_out);
            err = "ERR_INVALID_ARG pipelined output state commit failed";
        } else {
            q->n = (size_t)sink->n_out;
            q->comp_recorded = st->is_cuda && rt_bulk_pipe_event(st, &q->comp_ev) &&
                               st->cu.cuEventRecord(q->comp_ev, st->cu.stream) == CUDA_SUCCESS;
            q->epoch = pio[1];
            st->comp_epoch = pio[2];
            q->active = true;
        }
    } else if (ran) rt_bulk_free_hs(st, sink->hs, (size_t)sink->n_out);
    if (err && err[0]) rt_bulk_fused_fail_str(st, fd, id, err);
    else if (err) rt_bulk_fused_fail(st, fd, id, at, code, msg);
    else rt_bulk_fused_reply(fd, id, had_prev ? pb : NULL);
}

/* Parse the fused verb's mode and fixed tokens, then serve it. */
static const char *rt_bulk_run_ul_dl(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    int64_t sm = ntoks >= 1 ? bio_as_match_subcmd((const uint8_t *)toks[0], (int64_t)strlen(toks[0])) : 0;
    uint64_t uio[8] = {0};
    if (rt_bulk_pack_toks_parse(toks, ntoks, 3, ntoks, sm, uio, sizeof(uio)) != 0)
        return "ERR_PARSE expected UL_RUN_DL sync|pipe <size> <ticket> @<ulbuf> <plan> <ni> <in...> | drain";
    bool drain = (ntoks == 1 && sm == 1), sync = (sm == 3);
    RtCompiledPlan *pl = (!drain && uio[3]) ? rt_plan_lookup(st, (int)(int64_t)uio[4]) : NULL;
    if (pl && (pl->n_outputs <= 0 || (unsigned)pl->n_outputs > RT_BULK_COUNT))
        return "ERR_INVALID_ARG plan output count is outside the bulk protocol limits";
    if (!rt_bulk_arena_out.base) return "ERR_INVALID_ARG bulk arena is not reserved";
    if (!rt_bulk_d2h_drain(st)) return "ERR_SESSION_POISONED pending async download failed";
    RtBulkScratch *bs = rt_bulk_ensure_scratch(st);
    if (!bs) {
        rt_bulk_fused_fail(st, fd, id, 0, "ERR_OOM", "fused bulk scratch allocation failed");
        return NULL;
    }
    uint8_t *buf = NULL;
    bool pinned = false;
    const char *err = drain ? NULL : rt_bulk_fused_input(st, toks + 1, &bs->b, &buf, &pinned);
    if (err) {
        rt_bulk_fused_fail_str(st, fd, id, err);
        return NULL;
    }
    if (sync) rt_bulk_fused_sync(st, fd, id, bs, &bs->b, buf, pinned, pl, uio[5], toks + 4, ntoks - 4);
    else rt_bulk_fused_pipe(st, fd, id, bs, &bs->b, buf, pinned, toks + 4, ntoks - 4, drain);
    return NULL;
}

static const char *rt_bulk_reserve_rpc(RtState *st, int fd, uint64_t id, char **toks, int ntoks) {
    uint64_t rio[8] = {0};
    bool ok = rt_bulk_pack_toks_parse(toks, ntoks, 1, ntoks, 0, rio, sizeof(rio)) == 0;
    int64_t sc = (ok && ntoks >= 1) ? bio_as_match_subcmd((const uint8_t *)toks[0], (int64_t)strlen(toks[0])) : 0;
    if (sc == 5) {
        uint64_t uid = 0;
        if (!rt_bulk_ulbuf_open(st, &uid, (size_t)rio[2])) return "ERR_UNSUPPORTED bulk upload buffer unavailable";
        send_ok_u64(fd, id, uid);
        return NULL;
    }
    if (sc != 6 && sc != 7) return "ERR_PARSE expected UPLOAD_MULTI_RESERVE in|out|ulbuf [cap]";
    if (!rt_bulk_arena_open(st, sc == 6, (size_t)rio[2])) return "ERR_UNSUPPORTED bulk arena unavailable";
    send_ok(fd, id, NULL);
    return NULL;
}

/* ---------------------------------------------------------------------------
 * Slow-path bulk verb dispatcher (classified by bio_as_match_verb)
 * ------------------------------------------------------------------------- */
RT_NOINLINE static bool rt_bulk_dispatch(RtState *st, int fd, uint64_t id, const char *verb, char *rest) {
    int64_t vm = bio_as_match_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vm == 0) return false;
    int kind = (int)(vm & 15);
    const char *err = NULL;
    if (st->is_inproc || st->is_metal) err = "ERR_UNSUPPORTED bulk RPC requires a CPU or CUDA daemon";
    else if (st->cu.is_capturing) err = "ERR_CAPTURE bulk I/O is not allowed during CUDA Graph capture";
    else {
        char *toks[RT_BULK_COUNT];
        int ntoks = split_ws(rest, toks, RT_BULK_COUNT);
        if (kind >= 2) rt_bulk_stage_abort(st);
        if (st->poisoned) err = "ERR_SESSION_POISONED abandoned staged bulk update";
        else if (kind == 8) {
            rt_bulk_ulbuf_reap(st);
            err = rt_bulk_profile_rpc(fd, id, toks, ntoks);
        }
        else if (kind == 7) err = rt_bulk_reserve_rpc(st, fd, id, toks, ntoks);
        else if (kind == 9) err = rt_bulk_run_ul_dl(st, fd, id, toks, ntoks);
        else if (kind == 5) err = rt_bulk_download_wait(st, fd, id, toks, ntoks);
        else if (kind == 4) err = rt_bulk_download_exec(st, fd, id, toks, ntoks, 2);
        else if (kind == 6) err = rt_bulk_download_exec(st, fd, id, toks, ntoks, 3);
        else if (kind == 2 || kind == 3) err = rt_bulk_download_exec(st, fd, id, toks, ntoks, kind == 3 ? 1 : 0);
        else err = rt_bulk_upload(st, fd, id, toks, ntoks, ((vm >> 6) & 1) != 0, ((vm >> 7) & 1) != 0, (RtBulkLane)((vm >> 4) & 3));
    }
    if (err) rt_bulk_error(fd, id, err);
    return true;
}

#endif /* ALIEN_ML_RT_BULK_IO_H */
