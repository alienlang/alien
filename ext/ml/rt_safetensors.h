#ifndef ALIEN_ML_RT_SAFETENSORS_H
#define ALIEN_ML_RT_SAFETENSORS_H

/* -------------------------------------------------------------------------
 * Zero-copy safetensors loader / writer (Wave 3 B1)
 *
 * File layout: u64 LE header length N, N bytes of UTF-8 JSON, then the raw tensor bytes.
 * The file is mmap'd read-only. The header is validated strictly before any tensor can
 * be addressed:
 *   - 2 <= N <= 100 MiB and N <= file size - 8; the JSON starts with '{' and may only be
 *     followed by whitespace padding;
 *   - one top-level object, member names are validated UTF-8 JSON strings of at most 4096 bytes
 *     (escapes and surrogate pairs decoded, raw control characters / U+0000 / overlong forms
 *     rejected); metadata strings are validated the same way and bounded only by the header size;
 *   - "__metadata__" must map strings to strings; every other member is a tensor object
 *     with exactly the keys "dtype", "shape" and "data_offsets" (each once);
 *   - dtype is a safetensors dtype, rank <= 8, dims and offsets are plain JSON unsigned
 *     integers (no sign, fraction, exponent or leading zeros), prod(shape) * itemsize is
 *     computed with overflow checks and must equal end - begin;
 *   - tensor names are unique, and the data offsets tile [0, data_len) exactly in order
 *     (no gaps, overlaps or trailing bytes: the reference implementation's rule).
 * Reads from the mapping run under a SIGBUS guard and re-check the file size, so a file
 * truncated after SAFETENSORS_OPEN fails the request instead of killing the daemon.
 *
 * Uploads stream the mapping through two pinned staging buffers (cuMemAllocHost) with
 * cuMemcpyHtoDAsync double buffering on the session stream. LOAD_QUANT_W4 quantizes
 * rows on the GPU (symmetric INT4, per-group FP32 scale = amax / 7, zero point 8) and
 * packs them with the S18 W4T packer, so the result feeds W4T_GEMV and L3_W4_GEMM directly.
 *
 * RPC verbs (rt_safetensors_try_dispatch). Path and name tokens are percent-decoded;
 * "#<i>" addresses tensor i in header order.
 *   SAFETENSORS_OPEN path                      -> "fid ntensors data_bytes header_bytes"
 *   SAFETENSORS_LIST fid start max             -> "total next {i:name:DTYPE:d0xd1:nbytes}..."
 *   SAFETENSORS_INFO fid name                  -> "i DTYPE rank d0xd1 nbytes file_offset"
 *   SAFETENSORS_LOAD fid name dtype|raw        -> new slot handle (f32/bf16/f16 converted on GPU)
 *   SAFETENSORS_LOAD_INTO fid name dst elem_off-> copies into an existing slot at an element offset
 *   SAFETENSORS_LOAD_QUANT_W4 fid packed scales codes group name...  (rows concatenated)
 *   SAFETENSORS_CLOSE fid
 *   SAFETENSORS_SAVE_BEGIN path               -> "wid"
 *   SAFETENSORS_SAVE_ADD wid name[:d0xd1...] handle
 *   SAFETENSORS_SAVE_COMMIT wid               -> "total_bytes" (tmp file + rename)
 *   SAFETENSORS_SAVE_ABORT wid
 *   SAFETENSORS_STAT                          -> open files, writers, bytes/time loaded, pinned bytes
 * None of these verbs may run during CUDA Graph capture.
 *
 * File paths (OPEN, SAVE_BEGIN/COMMIT) are confined by rt_path_guard.h: relative paths resolve beneath the session
 * directory, and absolute paths must lie under the session dir, /tmp, $TMPDIR or $ALIEN_ML_PATH_ROOTS, with no ".."
 * and no symlinks below the root (ALIEN_ML_ALLOW_UNSAFE_PATHS=1 restores unconfined paths). Saved files are created
 * 0600 and only replace an absent file or a regular file the daemon owns. SAVE_ADD keeps a running lower bound of the
 * header size and rejects a writer whose header would exceed the 100 MiB loader limit; duplicate names are found
 * through a hash index.
 *
 * Pure-Alien PTX emitted into build-time overlay rt_safetensors_ptx.h by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_safetensors.aln;
 * 2 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include "rt_path_guard.h"
#include <setjmp.h>
#include <stddef.h>
#include <sys/mman.h>

#define RT_ST_MAX_FILES 16
#define RT_ST_MAX_SHARDS 256u
#define RT_ST_MAX_WRITERS 4
#define RT_ST_MAX_WRITER_TENSORS 65536
#define RT_ST_MAX_HEADER (100ULL * 1024ULL * 1024ULL)
#define RT_ST_MAX_TENSORS 1048576u
#define RT_ST_MAX_RANK 8
#define RT_ST_MAX_NAME 4096u
#define RT_ST_CHUNK ((size_t)32 * 1024 * 1024)
#define RT_ST_PAYLOAD 65536
#define RT_ST_IDX_POOL_HDR 141600u

#ifndef RT_CUDA_ERROR_DIST_TIMEOUT
#define RT_CUDA_ERROR_DIST_TIMEOUT ((CUresult)0x7fff0d17)
#endif

#if defined(__GNUC__) || defined(__clang__)
#define RT_ST_UNUSED __attribute__((unused))
#else
#define RT_ST_UNUSED
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_safetensors_ptx.h"
#endif

/* ---------------------------------------------------------------------------
 * Pinned flat C-ABI structs shared with rt_safetensors_*leaves.aln
 * ------------------------------------------------------------------------- */
typedef struct {
    uint64_t pos, out_len;
    int64_t err_code;
    uint64_t val;
} RtStpLexState;
typedef struct {
    int64_t err_code;
    uint64_t n_tensors, name_bytes, n_shards, shard_bytes;
} RtStpPrescanOut;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, shard, dtype, rank;
    uint64_t shape[RT_ST_MAX_RANK], numel, begin, end;
} RtStpTensorRec;
typedef struct {
    int64_t err_code;
    uint64_t err_idx, err_a, err_b;
} RtStpParseDiag;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, shard;
} RtStpIdxEnt;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, pad;
} RtStpShardRec;

typedef struct {
    int64_t src_dtype, dst_dtype, dst_flags;
    uint64_t dst_numel, t_numel, elem_off, t_nbytes, pad;
} RtStLoadReq;
typedef struct {
    int64_t err_code, same, sc, dc;
    uint64_t threads;
} RtStLoadPlan;
typedef struct {
    uint64_t rows, src_row_bytes, col_byte_off, copy_bytes, dst_row_bytes, map_len_rem;
} RtStStridedReq;
typedef struct {
    uint64_t base_len;
    int64_t sliced;
    uint64_t r0, nr, c0, nc;
} RtStQuantTok;
typedef struct {
    int64_t dtype, rank;
    uint64_t s0, s1, nr, nc;
} RtStQuantSrcDesc;
typedef struct {
    uint64_t slot_id, dev_ptr, nbytes, numel;
    int64_t flags_dt;
} RtStQuantSlotDesc;
typedef struct {
    int64_t group, nnames;
    RtStQuantSlotDesc packed, scales, codes;
} RtStQuantW4Req;
typedef struct {
    int64_t err_code, err_idx;
    uint64_t n_rows, k_cols, padded_k, words, code_words, nscales, max_bytes;
} RtStQuantW4Plan;
typedef struct {
    int64_t group, t_dtype, t_rank;
    uint64_t t_s0, t_s1, r0, nr, c0, nc;
    RtStQuantSlotDesc codes, scales;
} RtStQuantSliceReq;
typedef struct {
    int64_t err_code, sdt;
    uint64_t code_words, nscales, es, dst_row_bytes, src_row_bytes, chunk_rows;
    int64_t full_cols;
} RtStQuantSlicePlan;
typedef struct {
    int64_t t_dtype, t_rank;
    uint64_t t_s0, t_s1, r0, nr, c0, nc, dst_numel;
    int64_t dst_dtype, dst_flags;
    uint64_t pad;
} RtStLoadSliceReq;
typedef struct {
    int64_t err_code;
    uint64_t es, src_row_bytes, copy_bytes;
    int64_t full_cols;
} RtStLoadSlicePlan;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, rank;
    uint64_t shape[RT_ST_MAX_RANK], handle;
} RtStWriterRec;
typedef struct {
    char *name;
    uint32_t name_len;
    uint8_t rank;
    uint64_t shape[RT_ST_MAX_RANK];
    uint64_t handle;
} RtStWriterEntry;
typedef struct {
    int64_t dtype;
    uint64_t numel, nbytes;
} RtStWriteSlot;
typedef struct {
    int64_t err_code;
    uint64_t err_idx, err_a, err_b, header_len, data_bytes;
} RtStWritePlan;
typedef struct {
    uint64_t idx;
    uint32_t dtype, rank;
    uint64_t shape[RT_ST_MAX_RANK], nbytes, file_off;
} RtStFmtTensor;

_Static_assert(sizeof(RtStpLexState) == 32 && offsetof(RtStpLexState, val) == 24, "StpLexState layout");
_Static_assert(sizeof(RtStpPrescanOut) == 40 && offsetof(RtStpPrescanOut, shard_bytes) == 32, "StpPrescanOut layout");
_Static_assert(sizeof(RtStpTensorRec) == 112 && offsetof(RtStpTensorRec, shape) == 24 &&
                   offsetof(RtStpTensorRec, end) == 104,
               "StpTensorRec layout");
_Static_assert(sizeof(RtStpParseDiag) == 32 && offsetof(RtStpParseDiag, err_b) == 24, "StpParseDiag layout");
_Static_assert(sizeof(RtStpIdxEnt) == 16 && offsetof(RtStpIdxEnt, shard) == 12, "StpIdxEnt layout");
_Static_assert(sizeof(RtStpShardRec) == 16 && offsetof(RtStpShardRec, name_len) == 8, "StpShardRec layout");
_Static_assert(sizeof(RtStLoadReq) == 64 && sizeof(RtStLoadPlan) == 40, "StLoadReq/Plan layout");
_Static_assert(sizeof(RtStStridedReq) == 48 && sizeof(RtStQuantTok) == 48, "StStridedReq/StQuantTok layout");
_Static_assert(sizeof(RtStQuantSrcDesc) == 48 && sizeof(RtStQuantSlotDesc) == 40, "StQuantSrc/SlotDesc layout");
_Static_assert(sizeof(RtStQuantW4Req) == 136 && offsetof(RtStQuantW4Req, packed) == 16 && sizeof(RtStQuantW4Plan) == 72,
               "StQuantW4Req/Plan layout");
_Static_assert(sizeof(RtStQuantSliceReq) == 152 && offsetof(RtStQuantSliceReq, codes) == 72 &&
                   sizeof(RtStQuantSlicePlan) == 72,
               "StQuantSliceReq/Plan layout");
_Static_assert(sizeof(RtStLoadSliceReq) == 96 && sizeof(RtStLoadSlicePlan) == 40, "StLoadSliceReq/Plan layout");
_Static_assert(sizeof(RtStWriterRec) == 88 && offsetof(RtStWriterRec, shape) == 16 &&
                   offsetof(RtStWriterRec, handle) == 80,
               "StWriterEntry layout");
_Static_assert(sizeof(RtStWriteSlot) == 24 && sizeof(RtStWritePlan) == 48, "StWriteSlot/Plan layout");
_Static_assert(sizeof(RtStFmtTensor) == 96 && offsetof(RtStFmtTensor, shape) == 16 &&
                   offsetof(RtStFmtTensor, file_off) == 88,
               "StFmtTensor layout");

#ifndef ALIEN_ML_HAVE_W3A_LEAVES
#error                                                                                                                 \
    "ext/ml/rt_safetensors.h requires -DALIEN_ML_HAVE_W3A_LEAVES + rt_safetensors_parse_leaves.o + rt_safetensors_leaves.o"
#endif
extern int64_t stp_as_pct_decode(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len);
extern int64_t stp_as_utf8_len(const uint8_t *in, int64_t in_len, int64_t pos);
extern int64_t stp_as_utf8_valid(const uint8_t *in, int64_t in_len);
extern int64_t stp_as_parse_hlen(const uint8_t *lenb, int64_t lenb_len, int64_t fsize);
extern int64_t stp_as_json_ws(const uint8_t *in, int64_t in_len, int64_t pos);
extern int64_t stp_as_json_string(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len, uint8_t *st,
                                  int64_t st_len);
extern int64_t stp_as_json_skip_val(const uint8_t *in, int64_t in_len, uint8_t *st, int64_t st_len, int64_t depth);
extern int64_t stp_as_hdr_prescan(const uint8_t *h, int64_t h_len, uint8_t *out, int64_t out_len);
extern int64_t stp_as_hdr_parse(const uint8_t *h, int64_t h_len, uint8_t *recs, int64_t recs_len, uint8_t *names,
                                int64_t names_len);
extern int64_t stp_as_hdr_validate_tile(uint8_t *recs, int64_t recs_len, uint8_t *order, int64_t order_len,
                                        uint8_t *diag, int64_t diag_len);
extern int64_t stp_as_sort_dedup_names(const uint8_t *recs, int64_t recs_len, const uint8_t *names, int64_t names_len,
                                       uint8_t *order, int64_t order_len);
extern int64_t stp_as_sort_dedup_idx(const uint8_t *ents, int64_t ents_len, const uint8_t *names, int64_t names_len,
                                     uint8_t *order, int64_t order_len);
extern int64_t stp_as_idx_prescan(const uint8_t *j, int64_t j_len, uint8_t *out, int64_t out_len);
extern int64_t stp_as_idx_parse(const uint8_t *j, int64_t j_len, uint8_t *ents, int64_t ents_len, uint8_t *pools,
                                int64_t pools_len);

extern int64_t st_as_float_code(int64_t dt);
extern int64_t st_as_raw_dtype(int64_t di);
extern int64_t st_as_match_verb(const uint8_t *op, int64_t len);
extern int64_t st_as_slots_overlap(int64_t ida, int64_t pa, int64_t na, int64_t idb, int64_t pb, int64_t nb);
extern int64_t st_as_plan_strided_rows(const uint8_t *req, int64_t req_len);
extern int64_t st_as_plan_load_tensor(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_parse_quant_tok(const uint8_t *tok, int64_t tok_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_validate_quant_win(int64_t s0, int64_t s1, int64_t r0, int64_t nr, int64_t c0, int64_t nc);
extern int64_t st_as_plan_quant_w4(const uint8_t *req, int64_t req_len, const uint8_t *srcs, int64_t srcs_len,
                                   uint8_t *out, int64_t out_len);
extern int64_t st_as_plan_quant_w4_slice(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_plan_load_slice(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_json_escaped_len(const uint8_t *s, int64_t len);
extern int64_t st_as_parse_shape_spec(const uint8_t *spec, int64_t spec_len, uint8_t *ent, int64_t ent_len);
extern int64_t st_as_writer_find(const uint8_t *idx, int64_t idx_len, const uint8_t *ents, int64_t ents_len,
                                 const uint8_t *pool, int64_t pool_len);
extern int64_t st_as_writer_rehash(uint8_t *idx, int64_t idx_len, const uint8_t *ents, int64_t ents_len,
                                   const uint8_t *pool, int64_t pool_len);
extern int64_t st_as_writer_put(uint8_t *idx, int64_t idx_len, const uint8_t *ents, int64_t ents_len,
                                const uint8_t *pool, int64_t pool_len);
extern int64_t st_as_writer_plan_header(uint8_t *ents, int64_t ents_len, const uint8_t *pool, int64_t pool_len,
                                        uint8_t *sp, int64_t sp_len);
extern int64_t st_as_writer_emit_header(const uint8_t *ents, int64_t ents_len, const uint8_t *sp, int64_t sp_len,
                                        uint8_t *out, int64_t out_len);
extern int64_t st_as_fmt_list_entry(const uint8_t *name, int64_t name_len, const uint8_t *meta, int64_t meta_len,
                                    uint8_t *out, int64_t out_len);
extern int64_t st_as_fmt_info(const uint8_t *meta, int64_t meta_len, uint8_t *out, int64_t out_len);

/* ---------------------------------------------------------------------------
 * Dtype metadata (referenced by external loader headers)
 * ------------------------------------------------------------------------- */
typedef struct {
    const char *name;
    uint8_t size;
    int rt;
} RtStDtypeInfo;

static const RtStDtypeInfo rt_st_dtypes[] = {
    {"BOOL", 1, DT_BOOL}, {"U8", 1, DT_U8}, {"I8", 1, -1}, {"F8_E4M3", 1, DT_U8}, {"F8_E5M2", 1, -1},
    {"I16", 2, -1}, {"U16", 2, -1}, {"F16", 2, DT_F16}, {"BF16", 2, DT_BF16}, {"I32", 4, DT_I32},
    {"U32", 4, DT_U32}, {"F32", 4, DT_F32}, {"I64", 8, DT_I64}, {"U64", 8, DT_U64}, {"F64", 8, DT_F64},
};
#define RT_ST_NDTYPES ((int)(sizeof(rt_st_dtypes) / sizeof(rt_st_dtypes[0])))

/* f32 / bf16 / f16 kernel codes for st_convert and st_quant_w4, or -1. */
static int rt_st_float_code(RtDtype dt) {
    return (int)st_as_float_code((int64_t)dt);
}
/* True iff two live CUDA slots refer to the same slot or overlapping byte ranges (incl. distinct DLPack views). */
static inline bool rt_st_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    return st_as_slots_overlap((int64_t)(uintptr_t)a, (int64_t)(uint64_t)a->dev_ptr, (int64_t)(uint64_t)a->nbytes,
                               (int64_t)(uintptr_t)b, (int64_t)(uint64_t)b->dev_ptr, (int64_t)(uint64_t)b->nbytes) != 0;
}

/* ---------------------------------------------------------------------------
 * State
 * ------------------------------------------------------------------------- */
typedef struct {
    char *name;
    uint32_t name_len, shard;
    uint8_t dtype, rank;
    uint64_t shape[RT_ST_MAX_RANK], numel, begin, end;
} RtStTensor;

typedef struct {
    int fd;
    uint8_t *map;
    size_t map_len;
    uint64_t header_len, data_off, data_len;
} RtStShard;

typedef struct {
    bool in_use;
    uint32_t gen;
    RtStShard *shards;
    uint32_t nshards;
    uint64_t header_len, data_len;
    RtStTensor *tensors;
    uint32_t n;
    uint32_t *by_name;
    char *name_pool;
} RtStFile;

typedef struct {
    bool in_use;
    uint32_t gen;
    char path[PATH_MAX];
    RtStWriterRec *entries;
    uint32_t n, cap;
    uint32_t *name_index; /* hcap u32 slots + 4 u32 scratch trailer for st_as_writer_find */
    uint32_t hcap;
    char *name_pool;
    size_t name_len, name_cap;
    uint64_t header_min;
} RtStWriter;

typedef struct {
    RtStFile files[RT_ST_MAX_FILES];
    RtStWriter writers[RT_ST_MAX_WRITERS];
    uint32_t next_gen;
    CUresult (*cuMemAllocHost_v2)(void **, size_t);
    CUresult (*cuMemFreeHost)(void *);
    void *pinned[2];
    CUevent ev[2];
    bool ev_pending[2], pinned_tried;
    CUmodule mod;
    CUfunction fn_convert, fn_quant;
    uint64_t tensors_loaded, bytes_loaded, bytes_saved;
    double load_seconds;
} RtStState;

#ifndef RT_STATE_HAS_SAFETENSORS
#define RT_ST_SIDETABLE_CAP 64
static pthread_mutex_t g_rt_st_mu = PTHREAD_MUTEX_INITIALIZER;
static struct {
    const RtState *owner;
    RtStState *state;
} g_rt_st_slots[RT_ST_SIDETABLE_CAP];

static RtStState *rt_st_side_get(const RtState *st) {
    pthread_mutex_lock(&g_rt_st_mu);
    RtStState *out = NULL;
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i)
        if (g_rt_st_slots[i].owner == st) {
            out = g_rt_st_slots[i].state;
            break;
        }
    pthread_mutex_unlock(&g_rt_st_mu);
    return out;
}

/* Atomic get-or-insert: returns the state already registered for st (the caller frees its unused fresh), else
 * registers fresh and returns it; NULL when the table is full. */
static RtStState *rt_st_side_get_or_insert(const RtState *st, RtStState *fresh) {
    pthread_mutex_lock(&g_rt_st_mu);
    int free_idx = -1;
    RtStState *out = NULL;
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        if (g_rt_st_slots[i].owner == st) {
            out = g_rt_st_slots[i].state;
            break;
        }
        if (free_idx < 0 && g_rt_st_slots[i].owner == NULL) free_idx = i;
    }
    if (!out && free_idx >= 0) {
        g_rt_st_slots[free_idx].owner = st;
        g_rt_st_slots[free_idx].state = fresh;
        out = fresh;
    }
    pthread_mutex_unlock(&g_rt_st_mu);
    return out;
}

/* Detaches and returns st's state (NULL if none), so teardown frees memory no other lookup can still reach. */
static RtStState *rt_st_side_take(const RtState *st) {
    pthread_mutex_lock(&g_rt_st_mu);
    RtStState *out = NULL;
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        if (g_rt_st_slots[i].owner == st) {
            out = g_rt_st_slots[i].state;
            g_rt_st_slots[i].owner = NULL;
            g_rt_st_slots[i].state = NULL;
            break;
        }
    }
    pthread_mutex_unlock(&g_rt_st_mu);
    return out;
}
#endif

RT_ST_UNUSED static RtStState *rt_st_state(RtState *st) {
#ifdef RT_STATE_HAS_SAFETENSORS
    if (!st->safetensors) {
        RtStState *s = (RtStState *)calloc(1, sizeof(RtStState));
        if (!s) return NULL;
        s->next_gen = 1;
        st->safetensors = s;
    }
    return (RtStState *)st->safetensors;
#else
    RtStState *s = rt_st_side_get(st);
    if (!s) {
        RtStState *fresh = (RtStState *)calloc(1, sizeof(RtStState));
        if (!fresh) return NULL;
        fresh->next_gen = 1;
        s = rt_st_side_get_or_insert(st, fresh);
        if (s != fresh) free(fresh);
    }
    return s;
#endif
}

static double rt_st_now(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

#define RT_ST_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

/* ---------------------------------------------------------------------------
 * SIGBUS guard + thin Alien-S wrappers for percent/UTF-8/JSON lexing
 * ------------------------------------------------------------------------- */
static bool rt_st_guarded_copy(void *dst, const void *src, size_t n) {
    return rt_memcpy_sigbus_guarded(dst, src, n);
}

/* Copies `rows` rows of n bytes (source stride src_stride, destination stride dst_stride) out of a mapping under ONE
 * SIGBUS guard. Returns false if the pages vanished. */
static bool rt_st_guarded_copy_rows(uint8_t *dst, size_t dst_stride, const uint8_t *src, size_t src_stride, size_t n,
                                    uint64_t rows) {
    if (rows == 0 || n == 0) return true;
    if (!rt_sigbus_init()) return false;
    volatile bool ok = false;
    RT_SIGBUS_TRY_BEGIN()
        for (uint64_t i = 0; i < rows; ++i) memcpy(dst + i * dst_stride, src + i * src_stride, n);
        ok = true;
    RT_SIGBUS_CATCH()
        ok = false;
    RT_SIGBUS_TRY_END()
    return ok;
}

RT_ST_UNUSED static int rt_st_hexval(char c) {
    return (c >= '0' && c <= '9')   ? c - '0'
           : (c >= 'a' && c <= 'f') ? c - 'a' + 10
           : (c >= 'A' && c <= 'F') ? c - 'A' + 10
                                    : -1;
}

RT_ST_UNUSED static size_t rt_st_utf8_len(const uint8_t *p, const uint8_t *end) {
    return (size_t)stp_as_utf8_len(p, (int64_t)(end - p), 0);
}

/* Decodes %XX escapes into out (NUL-terminated); rejects %00, bad escapes and overflow. */
static bool rt_st_pct_decode(const char *in, char *out, size_t outsz, size_t *out_len) {
    int64_t r = stp_as_pct_decode((const uint8_t *)in, (int64_t)strlen(in), (uint8_t *)out, (int64_t)outsz);
    if (r < 0) return false;
    if (out_len) *out_len = (size_t)r;
    return true;
}

typedef struct {
    const uint8_t *p, *end;
    char err[160];
} RtStLex;

static const char *rt_st_parse_err_str(int64_t c) {
    static const char *const tbl[] = {"parse error",
                                      "expected string",
                                      "raw control character in string",
                                      "truncated escape",
                                      "bad \\u escape",
                                      "unpaired high surrogate",
                                      "unpaired low surrogate",
                                      "U+0000 in string",
                                      "invalid escape",
                                      "invalid UTF-8 in string",
                                      "string too long",
                                      "unterminated string",
                                      "expected unsigned integer",
                                      "leading zero in integer",
                                      "integer overflow",
                                      "non-integer number",
                                      "header must start with '{'",
                                      "expected ':' after member name",
                                      "duplicate __metadata__",
                                      "__metadata__ must be an object",
                                      "expected ':' in __metadata__",
                                      "__metadata__ values must be strings",
                                      "expected '}' after __metadata__",
                                      "too many tensors",
                                      "tensor entry must be an object",
                                      "empty tensor entry",
                                      "expected ':' in tensor entry",
                                      "duplicate dtype",
                                      "unknown dtype",
                                      "duplicate shape",
                                      "shape must be an array",
                                      "rank exceeds 8",
                                      "expected ']' after shape",
                                      "duplicate data_offsets",
                                      "data_offsets must be an array",
                                      "data_offsets needs two integers",
                                      "data_offsets needs exactly two integers",
                                      "unknown key in tensor entry",
                                      "expected '}' after tensor entry",
                                      "tensor entry needs dtype, shape and data_offsets",
                                      "expected '}' or ',' in header",
                                      "trailing bytes after header object",
                                      "shape product overflows",
                                      "tensor byte size overflows",
                                      "data_offsets outside the data section",
                                      "data_offsets span mismatch",
                                      "data_offsets gap or overlap",
                                      "unreferenced trailing bytes",
                                      "duplicate tensor name",
                                      "metadata nesting too deep",
                                      "unexpected end of JSON value",
                                      "expected ':' in metadata object",
                                      "expected '}' in metadata object",
                                      "expected ']' in metadata array",
                                      "bad JSON number",
                                      "bad JSON fraction",
                                      "bad JSON exponent",
                                      "invalid JSON value",
                                      "index JSON must start with '{'",
                                      "expected ':' in index JSON",
                                      "duplicate metadata key",
                                      "duplicate weight_map key",
                                      "weight_map must be an object",
                                      "expected ':' in weight_map",
                                      "unsafe or invalid shard filename in weight_map",
                                      "too many shards in weight_map",
                                      "too many tensors in weight_map",
                                      "expected '}' or ',' in weight_map",
                                      "unknown top-level key in index JSON",
                                      "expected '}' or ',' in index JSON",
                                      "trailing bytes after index JSON object",
                                      "index JSON must contain a non-empty weight_map",
                                      "invalid buffer capacity"};
    return (c >= 0 && (size_t)c < sizeof(tbl) / sizeof(tbl[0])) ? tbl[c] : "parse error";
}

static bool rt_st_fail(RtStLex *lx, const char *msg) {
    if (!lx->err[0]) snprintf(lx->err, sizeof(lx->err), "%s", msg);
    return false;
}

static void rt_st_ws(RtStLex *lx) {
    lx->p += (size_t)stp_as_json_ws(lx->p, (int64_t)(lx->end - lx->p), 0);
}

static bool rt_st_expect(RtStLex *lx, char c, const char *msg) {
    rt_st_ws(lx);
    if (lx->p >= lx->end || *lx->p != (uint8_t)c) return rt_st_fail(lx, msg);
    lx->p++;
    return true;
}

static bool rt_st_peek(RtStLex *lx, char c) {
    rt_st_ws(lx);
    return lx->p < lx->end && *lx->p == (uint8_t)c;
}

/* Parses one JSON string. When out is non-NULL it receives a malloc'd NUL-terminated copy. */
static bool rt_st_string(RtStLex *lx, char **out, uint32_t *out_len) {
    uint8_t tmp[RT_ST_MAX_NAME + 1];
    RtStpLexState ls = {0, 0, 0, out ? 1u : 0u};
    if (stp_as_json_string(lx->p, (int64_t)(lx->end - lx->p), tmp, out ? (int64_t)sizeof(tmp) : 0, (uint8_t *)&ls,
                           (int64_t)sizeof(ls)) < 0)
        return rt_st_fail(lx, rt_st_parse_err_str(ls.err_code));
    lx->p += (size_t)ls.pos;
    if (out) {
        char *buf = (char *)malloc((size_t)ls.out_len + 1u);
        if (!buf) return rt_st_fail(lx, "out of memory");
        memcpy(buf, tmp, (size_t)ls.out_len + 1u);
        *out = buf;
    }
    if (out_len) *out_len = (uint32_t)ls.out_len;
    return true;
}

/* Skips any valid RFC 8259 JSON value (bounded recursion depth) for the index "metadata" block. */
static bool rt_st_skip_json_val(RtStLex *lx, int depth) {
    RtStpLexState ls = {0, 0, 0, 0};
    if (stp_as_json_skip_val(lx->p, (int64_t)(lx->end - lx->p), (uint8_t *)&ls, (int64_t)sizeof(ls), (int64_t)depth) <
        0)
        return rt_st_fail(lx, rt_st_parse_err_str(ls.err_code));
    lx->p += (size_t)ls.pos;
    return true;
}

/* ---------------------------------------------------------------------------
 * Header parser (delegated to stp_as_hdr_* & stp_as_sort_dedup_names)
 * ------------------------------------------------------------------------- */
static bool rt_st_parse_header(const uint8_t *h, size_t hlen, uint64_t data_len, RtStTensor **out_t, uint32_t *out_n,
                               uint32_t **out_by_name, char **out_pool, char *err, size_t errsz) {
    RtStpPrescanOut pre;
    memset(&pre, 0, sizeof(pre));
    if (stp_as_hdr_prescan(h, (int64_t)hlen, (uint8_t *)&pre, (int64_t)sizeof(pre)) < 0) {
        snprintf(err, errsz, "invalid safetensors header: %s", rt_st_parse_err_str(pre.err_code));
        return false;
    }
    uint32_t n = (uint32_t)pre.n_tensors;
    size_t n_alloc = n ? (size_t)n : 1u, pool_sz = pre.name_bytes ? (size_t)pre.name_bytes : 1u;
    RtStpTensorRec *recs = (RtStpTensorRec *)calloc(n_alloc, sizeof(*recs));
    char *pool = (char *)malloc(pool_sz);
    uint32_t *order = (uint32_t *)malloc(n_alloc * 2u * sizeof(uint32_t));
    RtStTensor *ts = (RtStTensor *)calloc(n_alloc, sizeof(*ts));
    if (!recs || !pool || !order || !ts) {
        snprintf(err, errsz, "invalid safetensors header: out of memory");
        free(recs);
        free(pool);
        free(order);
        free(ts);
        return false;
    }
    bool ok = true;
    int64_t pr = stp_as_hdr_parse(h, (int64_t)hlen, (uint8_t *)recs, (int64_t)(n_alloc * sizeof(*recs)),
                                  (uint8_t *)pool, (int64_t)pool_sz);
    if (pr < 0 || (uint64_t)pr != (uint64_t)n) {
        snprintf(err, errsz, "invalid safetensors header: %s", rt_st_parse_err_str(pr < 0 ? -pr : 0));
        ok = false;
    }
    if (ok) {
        RtStpParseDiag diag = {0, 0, data_len, (uint64_t)n};
        if (stp_as_hdr_validate_tile((uint8_t *)recs, (int64_t)(n_alloc * sizeof(*recs)), (uint8_t *)order,
                                     (int64_t)(n_alloc * 2u * sizeof(uint32_t)), (uint8_t *)&diag,
                                     (int64_t)sizeof(diag)) < 0) {
            if (diag.err_code == 44)
                snprintf(err, errsz,
                         "invalid safetensors header: tensor %" PRIu64 " data_offsets outside the data section",
                         diag.err_idx);
            else if (diag.err_code == 45)
                snprintf(err, errsz,
                         "invalid safetensors header: tensor %" PRIu64 " data_offsets span %" PRIu64
                         " bytes, shape needs %" PRIu64,
                         diag.err_idx, diag.err_a, diag.err_b);
            else if (diag.err_code == 46)
                snprintf(err, errsz, "invalid safetensors header: data_offsets leave a gap or overlap at byte %" PRIu64,
                         diag.err_a);
            else if (diag.err_code == 47)
                snprintf(err, errsz,
                         "invalid safetensors header: data section has %" PRIu64 " unreferenced trailing bytes",
                         diag.err_a);
            else
                snprintf(err, errsz, "invalid safetensors header: %s", rt_st_parse_err_str(diag.err_code));
            ok = false;
        }
    }
    if (ok && n > 0 &&
        stp_as_sort_dedup_names((const uint8_t *)recs, (int64_t)((size_t)n * sizeof(*recs)), (const uint8_t *)pool,
                                (int64_t)pool_sz, (uint8_t *)order, (int64_t)((size_t)n * 2u * sizeof(uint32_t))) < 0) {
        snprintf(err, errsz, "invalid safetensors header: duplicate tensor name");
        ok = false;
    }
    if (ok) {
        for (uint32_t i = 0; i < n; ++i) {
            ts[i].name = pool + recs[i].name_off;
            ts[i].name_len = recs[i].name_len;
            ts[i].shard = recs[i].shard;
            ts[i].dtype = (uint8_t)recs[i].dtype;
            ts[i].rank = (uint8_t)recs[i].rank;
            memcpy(ts[i].shape, recs[i].shape, sizeof(ts[i].shape));
            ts[i].numel = recs[i].numel;
            ts[i].begin = recs[i].begin;
            ts[i].end = recs[i].end;
        }
        uint32_t *shrunk = (uint32_t *)realloc(order, n_alloc * sizeof(uint32_t));
        if (shrunk) order = shrunk;
        free(recs);
        *out_t = ts;
        *out_n = n;
        *out_by_name = order;
        *out_pool = pool;
        return true;
    }
    free(recs);
    free(pool);
    free(order);
    free(ts);
    return false;
}

/* ---------------------------------------------------------------------------
 * File table & lookup (single file or multi-shard HF index.json)
 * ------------------------------------------------------------------------- */
static void rt_st_close_shard(RtStShard *sh) {
    if (!sh) return;
    if (sh->map && sh->map != MAP_FAILED) munmap(sh->map, sh->map_len);
    if (sh->fd >= 0) close(sh->fd);
    sh->map = NULL;
    sh->map_len = 0;
    sh->fd = -1;
}

static void rt_st_close_file(RtStFile *f) {
    if (!f->in_use) return;
    if (f->shards) {
        for (uint32_t i = 0; i < f->nshards; ++i) rt_st_close_shard(&f->shards[i]);
        free(f->shards);
    }
    free(f->tensors);
    free(f->name_pool);
    free(f->by_name);
    uint32_t gen = f->gen;
    memset(f, 0, sizeof(*f));
    f->gen = gen;
}

static RtStFile *rt_st_file(RtStState *s, const char *tok) {
    uint64_t fid = 0;
    if (!rt_parse_u64(tok, &fid) || fid == 0) return NULL;
    RtStFile *f = &s->files[(fid - 1u) % RT_ST_MAX_FILES];
    return (f->in_use && f->gen == (fid - 1u) / RT_ST_MAX_FILES) ? f : NULL;
}

static int rt_st_bsearch_name(const RtStTensor *ts, const uint32_t *by_name, uint32_t n,
                              const char *name, size_t len) {
    uint32_t lo = 0, hi = n;
    while (lo < hi) {
        uint32_t mid = lo + (hi - lo) / 2u;
        const RtStTensor *a = &ts[by_name[mid]];
        size_t m = a->name_len < len ? a->name_len : len;
        int c = memcmp(a->name, name, m);
        if (c == 0) c = a->name_len < len ? -1 : a->name_len > len ? 1 : 0;
        if (c == 0) return (int)by_name[mid];
        if (c < 0)
            lo = mid + 1u;
        else
            hi = mid;
    }
    return -1;
}

static int rt_st_lookup(const RtStFile *f, const char *tok) {
    if (tok[0] == '#') {
        uint64_t i = 0;
        return (rt_parse_u64(tok + 1, &i) && i < f->n) ? (int)i : -1;
    }
    char name[RT_ST_MAX_NAME + 1];
    size_t len = 0;
    if (!rt_st_pct_decode(tok, name, sizeof(name), &len)) return -1;
    return rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, len);
}

/* Opens, mmaps, and strictly validates a single .safetensors file into out_sh / out_ts / out_n / out_by. The path is
 * resolved with the rt_path_guard.h confinement (persist-asan): every open failure uses a fixed message, so the reply
 * is not an existence oracle; O_NONBLOCK keeps a FIFO from wedging the single-threaded daemon and S_ISREG rejects it. */
static bool rt_st_open_shard_file(RtState *st, const char *path, const char *verb, RtStShard *out_sh,
                                  RtStTensor **out_ts, uint32_t *out_n, uint32_t **out_by, char **out_pool,
                                  char *errcode, char *errbuf, size_t errsz) {
    memset(out_sh, 0, sizeof(*out_sh));
    out_sh->fd = -1;
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
        RT_ST_ERR(pcode, "%s: %s", verb, pmsg);
        return false;
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) {
        RT_ST_ERR("ERR_IO", "%s: %s", verb, RT_PG_MSG_OPEN);
        return false;
    }
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 8) {
        close(fd);
        RT_ST_ERR("ERR_INVALID_ARG", "%s: not a regular file of at least 8 bytes", verb);
        return false;
    }
    size_t fsize = (size_t)sb.st_size;
    uint8_t *map = (uint8_t *)mmap(NULL, fsize, PROT_READ, MAP_SHARED, fd, 0);
    if (map == MAP_FAILED) {
        close(fd);
        RT_ST_ERR("ERR_IO", "%s: mmap failed: %s", verb, strerror(errno));
        return false;
    }
    uint8_t lenb[8];
    bool ok = rt_st_guarded_copy(lenb, map, 8);
    int64_t hlen_r = ok ? stp_as_parse_hlen(lenb, 8, (int64_t)fsize) : -1;
    char perr[256] = {0};
    uint8_t *hcopy = NULL;
    RtStTensor *ts = NULL;
    uint32_t n = 0, *by_name = NULL;
    char *pool = NULL;
    if (!ok) {
        snprintf(perr, sizeof(perr), "file truncated while reading the header length");
    } else if (hlen_r < 0) {
        uint64_t raw_hl = 0;
        for (int i = 7; i >= 0; --i)
            raw_hl = (raw_hl << 8) | lenb[i];
        snprintf(perr, sizeof(perr), "header length %" PRIu64 " invalid for a %zu-byte file", raw_hl, fsize);
        ok = false;
    } else {
        hcopy = (uint8_t *)malloc((size_t)hlen_r);
        if (!hcopy) {
            snprintf(perr, sizeof(perr), "out of memory");
            ok = false;
        } else if (!rt_st_guarded_copy(hcopy, map + 8, (size_t)hlen_r)) {
            snprintf(perr, sizeof(perr), "file truncated while reading the header");
            ok = false;
        } else {
            ok = rt_st_parse_header(hcopy, (size_t)hlen_r, (uint64_t)fsize - 8u - (uint64_t)hlen_r, &ts, &n, &by_name,
                                    &pool, perr, sizeof(perr));
        }
    }
    free(hcopy);
    if (!ok) {
        munmap(map, fsize);
        close(fd);
        RT_ST_ERR("ERR_INVALID_ARG", "%s: %.200s", verb, perr);
        return false;
    }
    (void)madvise(map, fsize, MADV_SEQUENTIAL);
    out_sh->fd = fd;
    out_sh->map = map;
    out_sh->map_len = fsize;
    out_sh->header_len = (uint64_t)hlen_r;
    out_sh->data_off = 8u + (uint64_t)hlen_r;
    out_sh->data_len = (uint64_t)fsize - 8u - (uint64_t)hlen_r;
    *out_ts = ts;
    *out_n = n;
    *out_by = by_name;
    *out_pool = pool;
    return true;
}

/* Opens a single .safetensors file into a standalone RtStFile (caller closes with rt_st_close_file). */
static bool rt_st_open_single_into(RtState *st, const char *path, RtStFile *f, char *errcode, char *errbuf, size_t errsz) {
    RtStShard *shards = (RtStShard *)calloc(1, sizeof(RtStShard));
    if (!shards) {
        RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN: out of memory");
        return false;
    }
    RtStTensor *ts = NULL;
    uint32_t n = 0, *by_name = NULL;
    char *pool = NULL;
    if (!rt_st_open_shard_file(st, path, "SAFETENSORS_OPEN", &shards[0], &ts, &n, &by_name, &pool, errcode, errbuf,
                               errsz)) {
        free(shards);
        return false;
    }
    uint32_t gen = f->gen;
    memset(f, 0, sizeof(*f));
    f->in_use = true;
    f->gen = gen;
    f->shards = shards;
    f->nshards = 1;
    f->header_len = shards[0].header_len;
    f->data_len = shards[0].data_len;
    f->tensors = ts;
    f->n = n;
    f->by_name = by_name;
    f->name_pool = pool;
    return true;
}

/* Opens a HuggingFace model.safetensors.index.json and all referenced shards into a standalone RtStFile. */
static bool rt_st_open_index_into(RtState *st, const char *path, RtStFile *f, char *errcode, char *errbuf,
                                  size_t errsz) {
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
        RT_ST_ERR(pcode, "SAFETENSORS_OPEN_INDEX: %s", pmsg);
        return false;
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) {
        RT_ST_ERR("ERR_IO", "SAFETENSORS_OPEN_INDEX: %s", RT_PG_MSG_OPEN);
        return false;
    }
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 2 || (uint64_t)sb.st_size > RT_ST_MAX_HEADER) {
        close(fd);
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: not a valid index JSON file");
        return false;
    }
    size_t fsize = (size_t)sb.st_size, got = 0;
    uint8_t *jbuf = (uint8_t *)malloc(fsize);
    if (!jbuf) {
        close(fd);
        RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
        return false;
    }
    while (got < fsize) {
        ssize_t r = read(fd, jbuf + got, fsize - got);
        if (r < 0 && errno == EINTR) continue;
        if (r <= 0) break;
        got += (size_t)r;
    }
    close(fd);
    if (got != fsize) {
        free(jbuf);
        RT_ST_ERR("ERR_IO", "SAFETENSORS_OPEN_INDEX: short read on the index file");
        return false;
    }

    RtStpPrescanOut pre;
    memset(&pre, 0, sizeof(pre));
    if (stp_as_idx_prescan(jbuf, (int64_t)fsize, (uint8_t *)&pre, (int64_t)sizeof(pre)) < 0) {
        free(jbuf);
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: %.200s", rt_st_parse_err_str(pre.err_code));
        return false;
    }
    uint32_t nentries = (uint32_t)pre.n_tensors;
    size_t pools_sz = RT_ST_IDX_POOL_HDR + (size_t)pre.name_bytes;
    RtStpIdxEnt *ents = (RtStpIdxEnt *)malloc((size_t)nentries * sizeof(*ents));
    uint8_t *pools = (uint8_t *)malloc(pools_sz);
    if (!ents || !pools) {
        free(jbuf);
        free(ents);
        free(pools);
        RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
        return false;
    }
    int64_t ns_r = stp_as_idx_parse(jbuf, (int64_t)fsize, (uint8_t *)ents, (int64_t)((size_t)nentries * sizeof(*ents)),
                                    pools, (int64_t)pools_sz);
    free(jbuf);
    if (ns_r <= 0) {
        free(ents);
        free(pools);
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: %.200s", rt_st_parse_err_str(ns_r < 0 ? -ns_r : 0));
        return false;
    }
    uint32_t nshards = (uint32_t)ns_r;
    const RtStpShardRec *srecs = (const RtStpShardRec *)(pools + 2048);
    const char *slash = strrchr(path, '/');
    size_t dir_len = slash ? (size_t)(slash - path + 1) : 0;

    RtStShard *shards = (RtStShard *)calloc(nshards, sizeof(*shards));
    RtStTensor **sh_ts = (RtStTensor **)calloc(nshards, sizeof(*sh_ts));
    uint32_t *sh_n = (uint32_t *)calloc(nshards, sizeof(*sh_n));
    uint32_t **sh_by = (uint32_t **)calloc(nshards, sizeof(*sh_by));
    char **sh_pool = (char **)calloc(nshards, sizeof(*sh_pool));
    RtStTensor *ts = NULL;
    uint32_t *by_name = NULL, opened = 0;
    char *name_pool = NULL;
    uint64_t total_data = 0, total_hdr = 0;
    bool ok = (shards && sh_ts && sh_n && sh_by && sh_pool);
    if (!ok) RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");

    for (uint32_t i = 0; ok && i < nshards; ++i) {
        shards[i].fd = -1;
        const char *sn = (const char *)(pools + srecs[i].name_off);
        char spath[PATH_MAX];
        if (dir_len + srecs[i].name_len + 1u > sizeof(spath)) {
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: shard path too long");
            ok = false;
            break;
        }
        memcpy(spath, path, dir_len);
        memcpy(spath + dir_len, sn, srecs[i].name_len + 1u);
        if (!rt_st_open_shard_file(st, spath, "SAFETENSORS_OPEN_INDEX", &shards[i], &sh_ts[i], &sh_n[i], &sh_by[i],
                                   &sh_pool[i], errcode, errbuf, errsz)) {
            ok = false;
            break;
        }
        opened = i + 1u;
        total_data += shards[i].data_len;
        total_hdr += shards[i].header_len;
    }
    if (ok) {
        ts = (RtStTensor *)calloc(nentries, sizeof(*ts));
        by_name = (uint32_t *)malloc((size_t)nentries * 2u * sizeof(uint32_t));
        name_pool = (char *)malloc((size_t)pre.name_bytes);
        if (!ts || !by_name || !name_pool) {
            RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
            ok = false;
        } else {
            memcpy(name_pool, pools + RT_ST_IDX_POOL_HDR, (size_t)pre.name_bytes);
        }
    }
    for (uint32_t i = 0; ok && i < nentries; ++i) {
        uint32_t si = ents[i].shard;
        uint64_t noff = ents[i].name_off - RT_ST_IDX_POOL_HDR;
        const char *tn = name_pool + noff;
        int ti = rt_st_bsearch_name(sh_ts[si], sh_by[si], sh_n[si], tn, ents[i].name_len);
        if (ti < 0) {
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: tensor %.120s not found in shard %.80s", tn,
                      (const char *)(pools + srecs[si].name_off));
            ok = false;
            break;
        }
        ts[i] = sh_ts[si][ti];
        ts[i].name = name_pool + noff;
        ts[i].shard = si;
    }
    if (ok) {
        int64_t dr = stp_as_sort_dedup_idx((const uint8_t *)ents, (int64_t)((size_t)nentries * sizeof(*ents)),
                                           (const uint8_t *)name_pool, (int64_t)pre.name_bytes, (uint8_t *)by_name,
                                           (int64_t)((size_t)nentries * 2u * sizeof(uint32_t)));
        if (dr < 0) {
            uint32_t dup_i = (uint32_t)(-dr - 1);
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: duplicate tensor %.160s in weight_map",
                      dup_i < nentries ? ts[dup_i].name : "");
            ok = false;
        }
    }
    for (uint32_t i = 0; i < nshards; ++i) {
        if (sh_ts) free(sh_ts[i]);
        if (sh_pool) free(sh_pool[i]);
        if (sh_by) free(sh_by[i]);
    }
    free(sh_ts);
    free(sh_n);
    free(sh_by);
    free(sh_pool);
    free(ents);
    free(pools);
    if (!ok) {
        if (shards) {
            for (uint32_t i = 0; i < opened; ++i)
                rt_st_close_shard(&shards[i]);
            free(shards);
        }
        free(ts);
        free(name_pool);
        free(by_name);
        return false;
    }
    uint32_t *shrunk = (uint32_t *)realloc(by_name, (size_t)nentries * sizeof(uint32_t));
    if (shrunk) by_name = shrunk;
    uint32_t gen = f->gen;
    memset(f, 0, sizeof(*f));
    f->in_use = true;
    f->gen = gen;
    f->shards = shards;
    f->nshards = nshards;
    f->header_len = total_hdr;
    f->data_len = total_data;
    f->tensors = ts;
    f->n = nentries;
    f->by_name = by_name;
    f->name_pool = name_pool;
    return true;
}

static bool rt_st_open_common(RtState *st, RtStState *s, const char *path_tok, bool is_idx, char *payload, size_t psz,
                              char *errcode, char *errbuf, size_t errsz) {
    const char *verb = is_idx ? "SAFETENSORS_OPEN_INDEX" : "SAFETENSORS_OPEN";
    char path[PATH_MAX];
    if (!rt_st_pct_decode(path_tok, path, sizeof(path), NULL) || !path[0]) {
        RT_ST_ERR("ERR_INVALID_ARG", "%s: bad path token", verb);
        return false;
    }
    int slot = -1;
    for (int i = 0; i < RT_ST_MAX_FILES; ++i)
        if (!s->files[i].in_use) {
            slot = i;
            break;
        }
    if (slot < 0) {
        RT_ST_ERR("ERR_OOM", "%s: too many open files (max %d)", verb, RT_ST_MAX_FILES);
        return false;
    }
    RtStFile *f = &s->files[slot];
    if (!(is_idx ? rt_st_open_index_into(st, path, f, errcode, errbuf, errsz)
                 : rt_st_open_single_into(st, path, f, errcode, errbuf, errsz)))
        return false;
    f->gen++;
    uint64_t fid = (uint64_t)f->gen * RT_ST_MAX_FILES + (uint64_t)slot + 1u;
    snprintf(payload, psz, "%" PRIu64 " %u %" PRIu64 " %" PRIu64, fid, f->n, f->data_len, f->header_len);
    return true;
}

/* Fails when the shard file shrank below the mapped size since open. */
static bool rt_st_check_size(const RtStShard *sh, char *errcode, char *errbuf, size_t errsz) {
    struct stat sb;
    if (fstat(sh->fd, &sb) != 0 || sb.st_size < 0 || (uint64_t)sb.st_size < (uint64_t)sh->map_len) {
        RT_ST_ERR("ERR_IO", "safetensors file was truncated after it was opened");
        return false;
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * CUDA helpers: module, pinned staging, parallel pread & chunked upload
 * ------------------------------------------------------------------------- */
static bool rt_st_cuda_ok(const RtState *st) {
    return rt_w4t_supported(st);
}

static bool rt_st_ensure_module(RtState *st, RtStState *s, char *errcode, char *errbuf, size_t errsz) {
    if (s->mod) return true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    RT_ST_ERR("ERR_NO_CUDA", "safetensors built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_ST_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "cuModuleLoadDataEx(safetensors) failed: %d", r);
        return false;
    }
    if (st->cu.cuModuleGetFunction(&s->fn_convert, mod, "st_convert") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&s->fn_quant, mod, "st_quant_w4") != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        RT_ST_ERR("ERR_CUDA", "cuModuleGetFunction(safetensors) failed");
        return false;
    }
    s->mod = mod;
    return true;
#endif
}

static void rt_st_pinned_init(RtState *st, RtStState *s) {
    if (s->pinned_tried) return;
    s->pinned_tried = true;
    if (!st->cu.dl_handle || !st->cu.cuEventCreate) return;
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemAllocHost_v2", &s->cuMemAllocHost_v2);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &s->cuMemFreeHost);
    if (!s->cuMemAllocHost_v2 || !s->cuMemFreeHost || !st->cu.cuMemcpyHtoDAsync_v2) return;
    for (int i = 0; i < 2; ++i) {
        if (s->cuMemAllocHost_v2(&s->pinned[i], RT_ST_CHUNK) != CUDA_SUCCESS) s->pinned[i] = NULL;
        if (st->cu.cuEventCreate(&s->ev[i], 0x2) != CUDA_SUCCESS) s->ev[i] = NULL;
    }
    if (!s->pinned[0] || !s->pinned[1] || !s->ev[0] || !s->ev[1]) {
        for (int i = 0; i < 2; ++i) {
            if (s->pinned[i]) s->cuMemFreeHost(s->pinned[i]);
            if (s->ev[i]) st->cu.cuEventDestroy_v2(s->ev[i]);
            s->pinned[i] = NULL;
            s->ev[i] = NULL;
        }
    }
}

static bool rt_st_wait_buf(RtState *st, RtStState *s, int b) {
    if (!s->ev_pending[b]) return true;
    s->ev_pending[b] = false;
    if (st->cu.cuEventSynchronize(s->ev[b]) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    return true;
}

typedef struct {
    int fd;
    uint8_t *dst;
    uint64_t file_off;
    size_t nbytes;
    int bad[64];
} RtStParPreadArgs;

#ifdef ALIEN_ML_RT_TEST_HOOKS
__attribute__((visibility("default"))) size_t g_rt_st_test_fail_after_bytes = 0;
#endif

/* Reads exact len bytes at file offset off via pread(2), retrying EINTR; returns false on EOF/truncation/error. */
static bool rt_st_pread_exact(int fd, uint8_t *dst, uint64_t off, size_t len) {
    size_t done = 0;
#ifdef ALIEN_ML_RT_TEST_HOOKS
    size_t inject_lim = g_rt_st_test_fail_after_bytes;
#endif
    while (done < len) {
        size_t chunk = len - done;
        if (chunk > (size_t)0x40000000u) chunk = (size_t)0x40000000u;
#ifdef ALIEN_ML_RT_TEST_HOOKS
        if (inject_lim > 0u && done + chunk > inject_lim) {
            if (done >= inject_lim) return false;
            chunk = inject_lim - done;
        }
#endif
        ssize_t r = pread(fd, dst + done, chunk, (off_t)(off + (uint64_t)done));
        if (r > 0) {
            done += (size_t)r;
#ifdef ALIEN_ML_RT_TEST_HOOKS
            if (inject_lim > 0u && done >= inject_lim) return false;
#endif
        } else if (r < 0 && errno == EINTR)
            continue;
        else
            return false;
    }
    return true;
}

static void rt_st_par_pread_worker(void *arg, int tid, int nt) {
    RtStParPreadArgs *a = (RtStParPreadArgs *)arg;
    size_t off0 = ((a->nbytes * (size_t)tid) / (size_t)nt) & ~(size_t)4095u;
    size_t off1 = (tid + 1 == nt) ? a->nbytes : (((a->nbytes * (size_t)(tid + 1)) / (size_t)nt) & ~(size_t)4095u);
    if (off1 > off0 && !rt_st_pread_exact(a->fd, a->dst + off0, a->file_off + (uint64_t)off0, off1 - off0))
        a->bad[tid] = 1;
}

static bool rt_st_upload(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t nbytes,
                         CUdeviceptr dst, void *hdst, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (off > sh->map_len || nbytes > sh->map_len - off) {
        RT_ST_ERR("ERR_INVALID_ARG", "tensor range outside the mapping");
        return false;
    }
    const uint8_t *src = sh->map + off;
    double t0 = rt_st_now();
    if (hdst) {
#ifdef MADV_HUGEPAGE
        if (nbytes >= (2u << 20)) {
            uintptr_t a0 = (uintptr_t)hdst & ~(uintptr_t)4095u;
            (void)madvise((void *)a0, (size_t)nbytes + ((uintptr_t)hdst - a0), MADV_HUGEPAGE);
        }
#endif
        bool ok = true;
        if (nbytes >= (1u << 20)) {
            rt_pool_init(&st->pool);
            int nt = st->pool.nthreads > 8 ? 8 : st->pool.nthreads;
            if (nt > 1) {
                RtStParPreadArgs pa = {sh->fd, (uint8_t *)hdst, off, (size_t)nbytes, {0}};
                rt_pool_run(&st->pool, nt, rt_st_par_pread_worker, &pa);
                for (int i = 0; i < nt; ++i) if (pa.bad[i]) ok = false;
            } else
                ok = rt_st_pread_exact(sh->fd, (uint8_t *)hdst, off, (size_t)nbytes);
        } else
            ok = rt_st_pread_exact(sh->fd, (uint8_t *)hdst, off, (size_t)nbytes);
        if (!ok) {
            RT_ST_ERR("ERR_IO", "safetensors file was truncated or unreadable during load");
            return false;
        }
    } else {
        (void)madvise((void *)((uintptr_t)src & ~(uintptr_t)4095), (size_t)nbytes + ((uintptr_t)src & 4095), MADV_WILLNEED);
        rt_st_pinned_init(st, s);
        if (s->pinned[0]) {
            uint64_t done = 0;
            int b = 0;
            while (done < nbytes) {
                size_t len = (size_t)((nbytes - done) < RT_ST_CHUNK ? (nbytes - done) : RT_ST_CHUNK);
                if (!rt_st_wait_buf(st, s, b)) {
                    RT_ST_ERR("ERR_SESSION_POISONED", "staging event sync failed");
                    return false;
                }
                if (!rt_st_guarded_copy(s->pinned[b], src + done, len)) {
                    RT_ST_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
                    return false;
                }
                CUresult r = st->cu.cuMemcpyHtoDAsync_v2(dst + done, s->pinned[b], len, st->cu.stream);
                if (r == CUDA_SUCCESS) r = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
                if (r != CUDA_SUCCESS) {
                    st->poisoned = true;
                    RT_ST_ERR("ERR_CUDA", "staged upload failed: %d", r);
                    return false;
                }
                s->ev_pending[b] = true;
                done += len;
                b ^= 1;
            }
        } else {
            uint8_t *tmp = (uint8_t *)malloc(RT_ST_CHUNK);
            if (!tmp) {
                RT_ST_ERR("ERR_OOM", "staging buffer allocation failed");
                return false;
            }
            uint64_t done = 0;
            bool ok = true;
            while (ok && done < nbytes) {
                size_t len = (size_t)((nbytes - done) < RT_ST_CHUNK ? (nbytes - done) : RT_ST_CHUNK);
                if (!rt_st_guarded_copy(tmp, src + done, len)) {
                    RT_ST_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
                    ok = false;
                } else if ((st->cu.cuMemcpyHtoDAsync_v2
                                ? st->cu.cuMemcpyHtoDAsync_v2(dst + done, tmp, len, st->cu.stream)
                                : st->cu.cuMemcpyHtoD_v2(dst + done, tmp, len)) != CUDA_SUCCESS ||
                           rt_cuda_sync(st) != CUDA_SUCCESS) {
                    RT_ST_ERR("ERR_CUDA", "staged upload failed");
                    ok = false;
                }
                done += len;
            }
            free(tmp);
            if (!ok) return false;
        }
    }
    s->bytes_loaded += nbytes;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

RT_ST_UNUSED static bool rt_st_upload_strided_rows(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off,
                                      uint64_t rows, uint64_t src_row_bytes, uint64_t col_byte_off,
                                      uint64_t copy_bytes, uint64_t dst_row_bytes, CUdeviceptr dst,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (rows == 0) return true;
    if (off > sh->map_len) {
        RT_ST_ERR("ERR_INVALID_ARG", "strided tensor slice outside the mapping");
        return false;
    }
    RtStStridedReq sreq = {rows, src_row_bytes, col_byte_off, copy_bytes, dst_row_bytes, (uint64_t)sh->map_len - off};
    int64_t max_rows_r = st_as_plan_strided_rows((const uint8_t *)&sreq, (int64_t)sizeof(sreq));
    if (max_rows_r <= 0) {
        RT_ST_ERR("ERR_INVALID_ARG", "%s",
                  max_rows_r == -2   ? "strided tensor slice outside the mapping"
                  : max_rows_r == -3 ? "strided row exceeds staging chunk"
                                     : "invalid strided slice geometry");
        return false;
    }
    uint64_t max_rows = (uint64_t)max_rows_r;
    const uint8_t *src = sh->map + off;
    double t0 = rt_st_now();
    rt_st_pinned_init(st, s);
    uint8_t *heap_tmp = s->pinned[0] ? NULL : (uint8_t *)malloc(RT_ST_CHUNK);
    if (!s->pinned[0] && !heap_tmp) {
        RT_ST_ERR("ERR_OOM", "staging buffer allocation failed");
        return false;
    }
    int b = 0;
    uint64_t r = 0;
    bool ok = true;
    while (ok && r < rows) {
        uint64_t take = (rows - r) < max_rows ? (rows - r) : max_rows;
        uint8_t *buf = s->pinned[0] ? (uint8_t *)s->pinned[b] : heap_tmp;
        if (s->pinned[0] && !rt_st_wait_buf(st, s, b)) {
            RT_ST_ERR("ERR_SESSION_POISONED", "staging event sync failed");
            ok = false;
            break;
        }
        if (!rt_st_guarded_copy_rows(buf, (size_t)dst_row_bytes, src + r * src_row_bytes + col_byte_off,
                                     (size_t)src_row_bytes, (size_t)copy_bytes, take)) {
            RT_ST_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
            ok = false;
            break;
        }
        for (uint64_t i = 0; dst_row_bytes > copy_bytes && i < take; ++i)
            memset(buf + i * dst_row_bytes + copy_bytes, 0, (size_t)(dst_row_bytes - copy_bytes));
        size_t len = (size_t)(take * dst_row_bytes);
        CUdeviceptr dp = dst + (CUdeviceptr)(r * dst_row_bytes);
        if (s->pinned[0]) {
            CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(dp, buf, len, st->cu.stream);
            if (cr == CUDA_SUCCESS) cr = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
            if (cr != CUDA_SUCCESS) {
                st->poisoned = true;
                RT_ST_ERR("ERR_CUDA", "staged strided upload failed: %d", cr);
                ok = false;
                break;
            }
            s->ev_pending[b] = true;
            b ^= 1;
        } else if ((st->cu.cuMemcpyHtoDAsync_v2 ? st->cu.cuMemcpyHtoDAsync_v2(dp, buf, len, st->cu.stream)
                                                : st->cu.cuMemcpyHtoD_v2(dp, buf, len)) != CUDA_SUCCESS ||
                   rt_cuda_sync(st) != CUDA_SUCCESS) {
            RT_ST_ERR("ERR_CUDA", "staged strided upload failed");
            ok = false;
            break;
        }
        r += take;
    }
    free(heap_tmp);
    if (ok) {
        s->bytes_loaded += rows * copy_bytes;
        s->load_seconds += rt_st_now() - t0;
    }
    return ok;
}

static int rt_st_launch(RtState *st, CUfunction fn, uint64_t threads, void **params, char *errcode, char *errbuf,
                        size_t errsz) {
    uint64_t gx = (threads + 255u) / 256u;
    if (gx == 0) return 1;
    if (gx > 0x7fffffffULL) gx = 0x7fffffffULL;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "safetensors kernel launch failed: %d", r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* ---------------------------------------------------------------------------
 * LOAD / LOAD_INTO / LOAD_QUANT_W4 / LOAD_QUANT_W4_SLICE / LOAD_SLICE_INTO
 * ------------------------------------------------------------------------- */
static RtStQuantSlotDesc rt_st_slot_desc(const RtSlot *s) {
    if (!s) return (RtStQuantSlotDesc){0, 0, 0, 0, 255};
    int64_t f = (int64_t)s->dtype | (s->is_cuda ? 256 : 0) |
                ((s->is_mmap || rt_slot_is_readonly(s) || s->is_kv_pool) ? 512 : 0);
    return (RtStQuantSlotDesc){(uint64_t)(uintptr_t)s, (uint64_t)s->dev_ptr, (uint64_t)s->nbytes, (uint64_t)s->numel,
                               f};
}

/* ---------------------------------------------------------------------------
 * LOAD / LOAD_INTO / LOAD_QUANT_W4
 * ------------------------------------------------------------------------- */
static bool rt_st_load_tensor(RtState *st, RtStState *s, RtStFile *f, const RtStTensor *t, RtSlot *dst,
                              uint64_t elem_off, bool atomic_stage, char *errcode, char *errbuf, size_t errsz) {
    int64_t df = (dst->is_cuda ? 1 : 0) | ((dst->is_mmap || rt_slot_is_readonly(dst) || dst->is_kv_pool) ? 2 : 0);
    RtStLoadReq req = {(int64_t)t->dtype, (int64_t)dst->dtype, df, (uint64_t)dst->numel, t->numel,
                       elem_off,          t->end - t->begin,   0};
    RtStLoadPlan pl;
    memset(&pl, 0, sizeof(pl));
    if (st_as_plan_load_tensor((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        if (pl.err_code == 1)
            RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        else if (pl.err_code == 2)
            RT_ST_ERR("ERR_DTYPE", "cannot load %s tensor into a slot of dtype %d", rt_st_dtypes[t->dtype].name,
                      (int)dst->dtype);
        else if (pl.err_code == 3)
            RT_ST_ERR("ERR_INVALID_ARG", "tensor (%" PRIu64 " elements) does not fit the slot at offset %" PRIu64,
                      t->numel, elem_off);
        else
            RT_ST_ERR("ERR_UNSUPPORTED", "dtype conversion requires a CUDA session");
        return false;
    }
    if (t->numel == 0) return true;
    size_t es = rt_dtype_size(dst->dtype);
    uint64_t nbytes = t->end - t->begin;
    const RtStShard *sh = &f->shards[t->shard];
    if (!dst->is_cuda) {
        uint8_t *h = (uint8_t *)dst->host_ptr + elem_off * es;
        if (atomic_stage) {
            uint8_t *stg = (uint8_t *)malloc((size_t)nbytes);
            if (!stg) {
                RT_ST_ERR("ERR_OOM", "SAFETENSORS_LOAD_INTO staging buffer OOM");
                return false;
            }
            bool ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, 0, stg, errcode, errbuf, errsz);
            if (ok) memcpy(h, stg, (size_t)nbytes);
            free(stg);
            return ok;
        }
        return rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, 0, h, errcode, errbuf, errsz);
    }
    CUdeviceptr d = dst->dev_ptr + (CUdeviceptr)(elem_off * es);
    if (pl.same) return rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, d, NULL, errcode, errbuf, errsz);
    if (!rt_st_cuda_ok(st) || !rt_st_ensure_module(st, s, errcode, errbuf, errsz)) {
        if (errcode && !errcode[0]) RT_ST_ERR("ERR_UNSUPPORTED", "dtype conversion requires a real CUDA device");
        return false;
    }
    CUdeviceptr tmp = 0;
    size_t talloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)nbytes, &tmp, &talloc)) {
        RT_ST_ERR("ERR_OOM", "temporary device buffer allocation failed");
        return false;
    }
    bool ok = rt_st_upload(st, s, sh, sh->data_off + t->begin, nbytes, tmp, NULL, errcode, errbuf, errsz);
    if (ok) {
        uint64_t n = t->numel;
        int sc = (int)pl.sc, dc = (int)pl.dc;
        void *params[] = {&tmp, &d, &n, &sc, &dc};
        ok = rt_st_launch(st, s->fn_convert, pl.threads, params, errcode, errbuf, errsz) > 0;
    }
    rt_cuda_free_dev(st, tmp, talloc);
    return ok;
}

typedef struct {
    int idx;
    uint64_t r0, nr, c0, nc;
} RtStQuantSrc;

/* Resolves a name token, splitting an optional "@r0:nr:c0:nc" window (decimal, all four fields) off the end. */
static int rt_st_quant_src(const RtStFile *f, const char *tok, RtStQuantSrc *src) {
    memset(src, 0, sizeof(*src));
    src->idx = -1;
    RtStQuantTok qt;
    memset(&qt, 0, sizeof(qt));
    st_as_parse_quant_tok((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)&qt, (int64_t)sizeof(qt));
    if (qt.sliced) {
        char base[RT_ST_MAX_NAME * 3 + 1];
        if (qt.base_len >= sizeof(base)) return -1;
        memcpy(base, tok, (size_t)qt.base_len);
        base[qt.base_len] = '\0';
        src->idx = rt_st_lookup(f, base);
    } else
        src->idx = rt_st_lookup(f, tok);
    if (src->idx < 0) return -1;
    const RtStTensor *t = &f->tensors[src->idx];
    if (t->rank != 2) return src->idx;
    if (!qt.sliced) {
        src->nr = t->shape[0];
        src->nc = t->shape[1];
        return src->idx;
    }
    if (st_as_validate_quant_win((int64_t)t->shape[0], (int64_t)t->shape[1], (int64_t)qt.r0, (int64_t)qt.nr,
                                 (int64_t)qt.c0, (int64_t)qt.nc) < 0)
        return -2;
    src->r0 = qt.r0;
    src->nr = qt.nr;
    src->c0 = qt.c0;
    src->nc = qt.nc;
    return src->idx;
}

static bool rt_st_quant_upload(RtState *st, RtStState *s, const RtStFile *f, const RtStQuantSrc *q, CUdeviceptr raw,
                               char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *t = &f->tensors[q->idx];
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t es = (uint64_t)rt_st_dtypes[t->dtype].size, row_bytes = t->shape[1] * es;
    uint64_t off = sh->data_off + t->begin + q->r0 * row_bytes;
    if (q->c0 == 0 && q->nc == t->shape[1])
        return rt_st_upload(st, s, sh, off, q->nr * row_bytes, raw, NULL, errcode, errbuf, errsz);
    return rt_st_upload_strided_rows(st, s, sh, off, q->nr, row_bytes, q->c0 * es, q->nc * es, q->nc * es, raw,
                                     errcode, errbuf, errsz);
}

static bool rt_st_quant_read_flag(RtState *st, CUdeviceptr err, const char *nf_msg, char *errcode, char *errbuf,
                                  size_t errsz) {
    uint32_t flag = 0;
    bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
    if (cp && sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned) {
        RT_ST_ERR("ERR_DIST_TIMEOUT", "quantization error-flag readback timed out behind a comm join");
        return false;
    }
    if (!cp || sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_ST_ERR("ERR_SESSION_POISONED", "quantization error-flag readback failed");
        return false;
    }
    if (flag) {
        RT_ST_ERR("ERR_INVALID_ARG", "%s", nf_msg);
        return false;
    }
    return true;
}

static bool rt_st_quant_w4(RtState *st, RtStState *s, RtStFile *f, char **names, int nnames, RtSlot *packed,
                           RtSlot *scales, RtSlot *codes, int group, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_ST_ERR("ERR_UNSUPPORTED", "SAFETENSORS_LOAD_QUANT_W4 requires an sm_80+ CUDA device");
        return false;
    }
    if (group != 32 && group != 64 && group != 128) {
        RT_ST_ERR("ERR_INVALID_ARG", "group must be 32, 64 or 128");
        return false;
    }
    if (nnames < 1 || nnames > 64) {
        RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_LOAD_QUANT_W4 takes 1 to 64 tensor names");
        return false;
    }
    RtStQuantSrc src[64];
    RtStQuantSrcDesc sdesc[64];
    for (int i = 0; i < nnames; ++i) {
        int ti = rt_st_quant_src(f, names[i], &src[i]);
        if (ti == -2) {
            RT_ST_ERR("ERR_INVALID_ARG", "slice of %.200s outside the tensor (or empty)", names[i]);
            return false;
        }
        if (ti < 0) {
            RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", names[i]);
            return false;
        }
        const RtStTensor *t = &f->tensors[ti];
        sdesc[i] = (RtStQuantSrcDesc){t->dtype, t->rank, t->shape[0], t->shape[1], src[i].nr, src[i].nc};
    }
    RtStQuantW4Req req = {group, nnames, rt_st_slot_desc(packed), rt_st_slot_desc(scales), rt_st_slot_desc(codes)};
    RtStQuantW4Plan pl;
    memset(&pl, 0, sizeof(pl));
    if (st_as_plan_quant_w4((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sdesc,
                            (int64_t)((size_t)nnames * sizeof(sdesc[0])), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        if (pl.err_code == 3)
            RT_ST_ERR("ERR_INVALID_ARG", "tensor %.200s must be a 2-D f32/bf16/f16 matrix", names[pl.err_idx]);
        else if (pl.err_code == 4)
            RT_ST_ERR("ERR_INVALID_ARG", "tensors must share K and have rows");
        else if (pl.err_code == 5)
            RT_ST_ERR("ERR_INVALID_ARG", "total rows N must stay below 2^31");
        else if (pl.err_code == 6)
            RT_ST_ERR("ERR_INVALID_ARG", "K must be a positive multiple of the group size");
        else if (pl.err_code == 7)
            RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        else
            RT_ST_ERR("ERR_INVALID_ARG",
                      "packed must be u32[%" PRIu64 "], scales f32[%" PRIu64 "], codes 0 or u32[%" PRIu64 "]", pl.words,
                      pl.nscales, pl.code_words);
        return false;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return false;
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok =
        rt_cuda_alloc_dev(st, (size_t)pl.max_bytes, &raw, &raw_alloc) && rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (ok && !codes) ok = rt_cuda_alloc_dev(st, (size_t)(pl.code_words * 4u), &cbuf, &cbuf_alloc);
    if (!ok) RT_ST_ERR("ERR_OOM", "temporary device buffers for quantization could not be allocated");
    CUdeviceptr pc = codes ? codes->dev_ptr : cbuf, ps = scales->dev_ptr, pp = packed->dev_ptr;
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "cuMemsetD32Async failed");
        ok = false;
    }
    uint32_t row_off = 0, n32 = (uint32_t)pl.n_rows, k32 = (uint32_t)pl.k_cols, g32 = (uint32_t)group,
             pk32 = (uint32_t)pl.padded_k;
    for (int i = 0; ok && i < nnames; ++i) {
        const RtStTensor *t = &f->tensors[src[i].idx];
        ok = rt_st_quant_upload(st, s, f, &src[i], raw, errcode, errbuf, errsz);
        if (!ok) break;
        int sdt = rt_st_float_code((RtDtype)rt_st_dtypes[t->dtype].rt);
        uint32_t rows = (uint32_t)src[i].nr;
        void *params[] = {&raw, &sdt, &pc, &ps, &rows, &k32, &g32, &row_off, &err};
        ok = rt_st_launch(st, s->fn_quant, (uint64_t)rows * (k32 / g32) * 32u, params, errcode, errbuf, errsz) > 0;
        row_off += rows;
    }
    if (ok) {
        void *params[] = {&pc, &pp, &n32, &k32, &pk32};
        ok = rt_st_launch(st, st->cu.fn_w4t_pack, pl.words, params, errcode, errbuf, errsz) > 0;
    }
    if (ok) ok = rt_st_quant_read_flag(st, err, "non-finite weights found while quantizing", errcode, errbuf, errsz);
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)nnames;
    return ok;
}

static bool rt_st_quant_w4_slice(RtState *st, RtStState *s, RtStFile *f, const char *name, RtSlot *codes,
                                 RtSlot *scales, int group, uint64_t row_off, uint64_t nrows, uint64_t col_off,
                                 uint64_t ncols, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_ST_ERR("ERR_UNSUPPORTED", "SAFETENSORS_LOAD_QUANT_W4_SLICE requires an sm_80+ CUDA device");
        return false;
    }
    int ti = rt_st_lookup(f, name);
    if (ti < 0) {
        RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", name);
        return false;
    }
    const RtStTensor *t = &f->tensors[ti];
    RtStQuantSliceReq req = {group,
                             t->dtype,
                             t->rank,
                             t->shape[0],
                             t->shape[1],
                             row_off,
                             nrows,
                             col_off,
                             ncols,
                             rt_st_slot_desc(codes),
                             rt_st_slot_desc(scales)};
    RtStQuantSlicePlan pl;
    memset(&pl, 0, sizeof(pl));
    if (st_as_plan_quant_w4_slice((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl)) <
        0) {
        if (pl.err_code == 1)
            RT_ST_ERR("ERR_INVALID_ARG", "group must be 32, 64 or 128");
        else if (pl.err_code == 2)
            RT_ST_ERR("ERR_INVALID_ARG", "tensor %.200s must be a 2-D f32/bf16/f16 matrix", name);
        else if (pl.err_code == 3)
            RT_ST_ERR("ERR_INVALID_ARG", "invalid W4 slice geometry for %.200s", name);
        else if (pl.err_code == 4)
            RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        else
            RT_ST_ERR("ERR_INVALID_ARG", "codes must be u32/i32[%" PRIu64 "], scales f32[%" PRIu64 "]", pl.code_words,
                      pl.nscales);
        return false;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz)) return false;
    CUdeviceptr raw = 0, err = 0;
    size_t raw_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)(pl.chunk_rows * pl.dst_row_bytes), &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) RT_ST_ERR("ERR_OOM", "temporary device buffers for slice quantization could not be allocated");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "cuMemsetD32Async failed");
        ok = false;
    }
    const RtStShard *sh = &f->shards[t->shard];
    CUdeviceptr pc = codes->dev_ptr, ps = scales->dev_ptr;
    int sdt = (int)pl.sdt;
    uint32_t k32 = (uint32_t)ncols, g32 = (uint32_t)group, cr32 = (uint32_t)pl.chunk_rows;
    for (uint32_t r0 = 0; ok && r0 < (uint32_t)nrows; r0 += cr32) {
        uint32_t take = ((uint32_t)nrows - r0) < cr32 ? ((uint32_t)nrows - r0) : cr32;
        uint64_t off = sh->data_off + t->begin + (row_off + (uint64_t)r0) * pl.src_row_bytes;
        ok = pl.full_cols
                 ? rt_st_upload(st, s, sh, off, (uint64_t)take * pl.dst_row_bytes, raw, NULL, errcode, errbuf, errsz)
                 : rt_st_upload_strided_rows(st, s, sh, off, take, pl.src_row_bytes, col_off * pl.es, pl.dst_row_bytes,
                                             pl.dst_row_bytes, raw, errcode, errbuf, errsz);
        if (!ok) break;
        void *params[] = {&raw, &sdt, &pc, &ps, &take, &k32, &g32, &r0, &err};
        ok = rt_st_launch(st, s->fn_quant, (uint64_t)take * (uint64_t)(k32 / g32) * 32u, params, errcode, errbuf,
                          errsz) > 0;
    }
    if (ok)
        ok = rt_st_quant_read_flag(st, err, "non-finite weights found while quantizing slice", errcode, errbuf, errsz);
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded++;
    return ok;
}

static bool rt_st_load_slice_into(RtState *st, RtStState *s, RtStFile *f, const char *name, RtSlot *dst,
                                  uint64_t row_off, uint64_t nrows, uint64_t col_off, uint64_t ncols,
                                  char *errcode, char *errbuf, size_t errsz) {
    int ti = rt_st_lookup(f, name);
    if (ti < 0) {
        RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", name);
        return false;
    }
    const RtStTensor *t = &f->tensors[ti];
    int64_t df = (dst->is_cuda ? 1 : 0) | ((dst->is_mmap || rt_slot_is_readonly(dst) || dst->is_kv_pool) ? 2 : 0);
    RtStLoadSliceReq req = {t->dtype, t->rank, t->shape[0],          t->shape[1],         row_off, nrows,
                            col_off,  ncols,   (uint64_t)dst->numel, (int64_t)dst->dtype, df,      0};
    RtStLoadSlicePlan pl;
    memset(&pl, 0, sizeof(pl));
    if (st_as_plan_load_slice((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        if (pl.err_code == 1)
            RT_ST_ERR("ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot");
        else if (pl.err_code == 2)
            RT_ST_ERR("ERR_DTYPE", "SAFETENSORS_LOAD_SLICE_INTO requires a 2-D tensor matching the CUDA slot dtype");
        else
            RT_ST_ERR("ERR_INVALID_ARG", "slice [%" PRIu64 "+%" PRIu64 ", %" PRIu64 "+%" PRIu64 "] invalid for %.200s",
                      row_off, nrows, col_off, ncols, name);
        return false;
    }
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t off = sh->data_off + t->begin + row_off * pl.src_row_bytes;
    bool ok = pl.full_cols
                  ? rt_st_upload(st, s, sh, off, nrows * pl.copy_bytes, dst->dev_ptr, NULL, errcode, errbuf, errsz)
                  : rt_st_upload_strided_rows(st, s, sh, off, nrows, pl.src_row_bytes, col_off * pl.es, pl.copy_bytes,
                                              pl.copy_bytes, dst->dev_ptr, errcode, errbuf, errsz);
    if (ok) s->tensors_loaded++;
    return ok;
}

/* ---------------------------------------------------------------------------
 * Writer (FNV-1a hash index, header plan & serialization delegated to st_as_*)
 * ------------------------------------------------------------------------- */
#define RT_ST_ENTRY_MIN_JSON 50u

/* ---------------------------------------------------------------------------
 * Writer
 * ------------------------------------------------------------------------- */
static void rt_st_writer_reset(RtStWriter *w) {
    free(w->entries);
    free(w->name_index);
    free(w->name_pool);
    uint32_t gen = w->gen;
    memset(w, 0, sizeof(*w));
    w->gen = gen;
}

static RtStWriter *rt_st_writer(RtStState *s, const char *tok) {
    uint64_t wid = 0;
    if (!rt_parse_u64(tok, &wid) || wid == 0) return NULL;
    RtStWriter *w = &s->writers[(wid - 1u) % RT_ST_MAX_WRITERS];
    return (w->in_use && w->gen == (wid - 1u) / RT_ST_MAX_WRITERS) ? w : NULL;
}

/* Keeps the index at most half full for n entries, rehashing on growth. */
static bool rt_st_writer_index_reserve(RtStWriter *w, uint32_t n) {
    if (w->hcap >= 2u * n && w->hcap) return true;
    uint32_t nc = w->hcap ? w->hcap : 128u;
    while (nc < 2u * n) nc *= 2u;
    uint32_t *ni = (uint32_t *)calloc((size_t)nc + 4u, sizeof(*ni));
    if (!ni) return false;
    free(w->name_index);
    w->name_index = ni;
    w->hcap = nc;
    if (w->n > 0)
        (void)st_as_writer_rehash((uint8_t *)w->name_index, (int64_t)((size_t)nc * 4u), (const uint8_t *)w->entries,
                                  (int64_t)((size_t)w->n * sizeof(*w->entries)), (const uint8_t *)w->name_pool,
                                  (int64_t)w->name_len);
    return true;
}

static bool rt_st_write_all(int fd, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    while (len > 0) {
        ssize_t n = write(fd, p, len);
        if (n < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        p += n;
        len -= (size_t)n;
    }
    return true;
}

static bool rt_st_commit(RtState *st, RtStState *s, RtStWriter *w, char *payload, size_t psz,
                         char *errcode, char *errbuf, size_t errsz) {
    size_t sl_bytes = (size_t)w->n * sizeof(RtStWriteSlot);
    size_t sp_cap = sl_bytes + (w->name_len > sizeof(RtStWritePlan) ? w->name_len : sizeof(RtStWritePlan)) + 64u;
    uint8_t *sp = (uint8_t *)calloc(1, sp_cap);
    if (!sp) {
        RT_ST_ERR("ERR_OOM", "header construction failed");
        return false;
    }
    RtStWriteSlot *slots = (RtStWriteSlot *)sp;
    for (uint32_t i = 0; i < w->n; ++i) {
        RtSlot *sl = rt_lookup_handle(st, w->entries[i].handle);
        slots[i] = sl ? (RtStWriteSlot){(int64_t)sl->dtype, (uint64_t)sl->numel, (uint64_t)sl->nbytes}
                      : (RtStWriteSlot){-1, 0, 0};
    }
    uint8_t dummy_ent[sizeof(RtStWriterRec)] = {0}, dummy_pool[1] = {0};
    const uint8_t *pool_p = w->name_pool ? (const uint8_t *)w->name_pool : dummy_pool;
    uint8_t *ents_p = w->entries ? (uint8_t *)w->entries : dummy_ent;
    int64_t pr = st_as_writer_plan_header(ents_p, (int64_t)((size_t)w->n * sizeof(RtStWriterRec)), pool_p,
                                          (int64_t)w->name_len, sp, (int64_t)(sl_bytes + sizeof(RtStWritePlan)));
    RtStWritePlan plan;
    memcpy(&plan, sp + sl_bytes, sizeof(plan));
    if (pr < 0) {
        free(sp);
        if (plan.err_code == 1)
            RT_ST_ERR("ERR_STALE_HANDLE", "tensor %" PRIu64 " of the writer references a freed slot", plan.err_idx);
        else if (plan.err_code == 2)
            RT_ST_ERR("ERR_DTYPE", "slot dtype %" PRIu64 " has no safetensors dtype", plan.err_a);
        else if (plan.err_code == 3)
            RT_ST_ERR("ERR_INVALID_ARG", "shape of tensor %" PRIu64 " overflows 64-bit element counts", plan.err_idx);
        else if (plan.err_code == 4)
            RT_ST_ERR("ERR_INVALID_ARG", "shape of tensor %" PRIu64 " has %" PRIu64 " elements, slot has %" PRIu64,
                      plan.err_idx, plan.err_a, plan.err_b);
        else
            RT_ST_ERR("ERR_INVALID_ARG", "header of %" PRIu64 " bytes exceeds the 100 MiB loader limit",
                      plan.header_len);
        return false;
    }
    if (w->name_len > 0) memcpy(sp + sl_bytes, w->name_pool, w->name_len);
    size_t full_hdr_sz = 8u + (size_t)plan.header_len;
    uint8_t *hdr = (uint8_t *)malloc(full_hdr_sz);
    if (!hdr || st_as_writer_emit_header(ents_p, (int64_t)((size_t)w->n * sizeof(RtStWriterRec)), sp,
                                         (int64_t)(sl_bytes + w->name_len), hdr,
                                         (int64_t)full_hdr_sz) != (int64_t)full_hdr_sz) {
        free(sp);
        free(hdr);
        RT_ST_ERR("ERR_OOM", "header construction failed");
        return false;
    }
    free(sp);
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg)) {
        free(hdr);
        RT_ST_ERR(pcode, "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
        return false;
    }
    char tmp_path[NAME_MAX + 1];
    int fd = rt_pg_create_tmp(&ref, (unsigned long long)w->gen * RT_ST_MAX_WRITERS + (unsigned long long)(w - s->writers),
                              tmp_path, sizeof(tmp_path));
    if (fd < 0) {
        free(hdr);
        rt_pg_release(&ref);
        RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: cannot create the output file in its directory");
        return false;
    }
    bool ok = rt_st_write_all(fd, hdr, full_hdr_sz);
    free(hdr);
    if (!ok) RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
    bool need_sync = false;
    for (uint32_t i = 0; ok && i < w->n; ++i) {
        RtSlot *sl = rt_lookup_handle(st, w->entries[i].handle);
        if (!sl->is_cuda) {
            ok = rt_st_write_all(fd, sl->host_ptr, sl->nbytes);
            if (!ok) RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
            continue;
        }
        if (!need_sync) {
            if (rt_cuda_sync(st) != CUDA_SUCCESS) {
                RT_ST_ERR("ERR_SESSION_POISONED", "stream sync before save failed");
                ok = false;
                break;
            }
            need_sync = true;
        }
        rt_st_pinned_init(st, s);
        uint8_t *heap = s->pinned[0] ? NULL : (uint8_t *)malloc(RT_ST_CHUNK);
        void *buf = s->pinned[0] ? s->pinned[0] : heap;
        if (!buf) {
            RT_ST_ERR("ERR_OOM", "download buffer allocation failed");
            ok = false;
            break;
        }
        for (int b = 0; ok && b < 2; ++b)
            if (!rt_st_wait_buf(st, s, b)) {
                RT_ST_ERR("ERR_SESSION_POISONED", "staging buffer event wait failed during save");
                ok = false;
            }
        for (size_t done = 0; ok && done < sl->nbytes;) {
            size_t len = (sl->nbytes - done) < RT_ST_CHUNK ? (sl->nbytes - done) : RT_ST_CHUNK;
            if (st->cu.cuMemcpyDtoH_v2(buf, sl->dev_ptr + done, len) != CUDA_SUCCESS) {
                st->poisoned = true;
                RT_ST_ERR("ERR_SESSION_POISONED", "cuMemcpyDtoH failed during save");
                ok = false;
            } else if (!rt_st_write_all(fd, buf, len)) {
                RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
                ok = false;
            }
            done += len;
        }
        free(heap);
    }
    if (close(fd) != 0 && ok) {
        RT_ST_ERR("ERR_IO", "close failed: %s", strerror(errno));
        ok = false;
    }
    if (ok && !rt_pg_commit_tmp(&ref, tmp_path, &pmsg)) {
        RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
        rt_pg_release(&ref);
        return false;
    }
    if (!ok) {
        unlinkat(ref.dirfd, tmp_path, 0);
        rt_pg_release(&ref);
        return false;
    }
    rt_pg_release(&ref);
    uint64_t total = (uint64_t)full_hdr_sz + plan.data_bytes;
    s->bytes_saved += total;
    snprintf(payload, psz, "%" PRIu64, total);
    return true;
}

static bool rt_st_parse_spec_rec(const char *tok, RtStWriterRec *e, char *name_out, size_t *name_len_out) {
    char buf[RT_ST_MAX_NAME * 3 + 512];
    size_t tl = strlen(tok);
    if (tl >= sizeof(buf)) return false;
    memcpy(buf, tok, tl + 1u);
    char *colon = strchr(buf, ':');
    e->rank = 0xffu;
    if (colon) {
        *colon = '\0';
        if (st_as_parse_shape_spec((const uint8_t *)(colon + 1), (int64_t)strlen(colon + 1), (uint8_t *)e,
                                   (int64_t)sizeof(*e)) < 0)
            return false;
    }
    size_t nl = 0;
    if (!rt_st_pct_decode(buf, name_out, RT_ST_MAX_NAME + 1u, &nl) || nl == 0 ||
        (nl == 12u && memcmp(name_out, "__metadata__", 12u) == 0) ||
        !stp_as_utf8_valid((const uint8_t *)name_out, (int64_t)nl))
        return false;
    *name_len_out = nl;
    return true;
}

RT_ST_UNUSED static bool rt_st_parse_spec(const char *tok, RtStWriterEntry *e) {
    RtStWriterRec rec;
    memset(&rec, 0, sizeof(rec));
    char name_out[RT_ST_MAX_NAME + 1];
    size_t nl = 0;
    if (!rt_st_parse_spec_rec(tok, &rec, name_out, &nl)) return false;
    e->name = strdup(name_out);
    if (!e->name) return false;
    e->name_len = (uint32_t)nl;
    e->rank = (uint8_t)rec.rank;
    memcpy(e->shape, rec.shape, sizeof(e->shape));
    return true;
}

/* ---------------------------------------------------------------------------
 * Teardown & fork drop
 * ------------------------------------------------------------------------- */
RT_ST_UNUSED static void rt_safetensors_teardown(RtState *st) {
    rt_pg_cleanup_session(st);
#ifdef RT_STATE_HAS_SAFETENSORS
    RtStState *s = (RtStState *)st->safetensors;
    st->safetensors = NULL;
#else
    RtStState *s = rt_st_side_take(st);
#endif
    if (!s) return;
    for (int i = 0; i < RT_ST_MAX_FILES; ++i) rt_st_close_file(&s->files[i]);
    for (int i = 0; i < RT_ST_MAX_WRITERS; ++i) rt_st_writer_reset(&s->writers[i]);
    if (st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
        if (st->cu.stream) (void)rt_cuda_sync(st);
        for (int b = 0; b < 2; ++b) {
            if (s->ev_pending[b] && s->ev[b] && st->cu.cuEventSynchronize)
                (void)st->cu.cuEventSynchronize(s->ev[b]);
            if (s->ev[b] && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(s->ev[b]);
            if (s->pinned[b] && s->cuMemFreeHost) (void)s->cuMemFreeHost(s->pinned[b]);
        }
        if (s->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(s->mod);
    } else if (st->cu.is_capturing || st->cu.capture_stuck) {
        for (int b = 0; b < 2; ++b)
            if (s->pinned[b]) (void)rt_cublas_defer_stuck_handle(s->pinned[b]);
        if (s->mod) (void)rt_cublas_defer_stuck_handle((void *)s->mod);
    }
    free(s);
}

RT_ST_UNUSED static void rt_safetensors_fork_drop_all(void) {
#ifndef RT_STATE_HAS_SAFETENSORS
    pthread_mutex_lock(&g_rt_st_mu);
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        RtStState *s = g_rt_st_slots[i].state;
        g_rt_st_slots[i].owner = NULL;
        g_rt_st_slots[i].state = NULL;
        if (!s) continue;
        for (int f = 0; f < RT_ST_MAX_FILES; ++f) rt_st_close_file(&s->files[f]);
        for (int w = 0; w < RT_ST_MAX_WRITERS; ++w) rt_st_writer_reset(&s->writers[w]);
        free(s);
    }
    pthread_mutex_unlock(&g_rt_st_mu);
#endif
}

/* ---------------------------------------------------------------------------
 * Dispatcher: 1 = handled OK, -1 = handled error, 0 = not a SAFETENSORS_ verb
 * ------------------------------------------------------------------------- */
RT_NOINLINE RT_ST_UNUSED static int rt_safetensors_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "SAFETENSORS_", 12) != 0) return 0;
    payload[0] = '\0';
    if (st->is_cuda && st->cu.is_capturing) {
        RT_ST_ERR("ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
        return -1;
    }
    RtStState *s = rt_st_state(st);
    if (!s) {
        RT_ST_ERR("ERR_OOM", "safetensors state allocation failed");
        return -1;
    }
    const char *op = verb + 12;
    int64_t vid = st_as_match_verb((const uint8_t *)op, (int64_t)strlen(op));
    if (vid == 1 || vid == 2) {
        if (ntoks != 4) {
            RT_ST_ERR("ERR_PARSE", "%s expects path", verb);
            return -1;
        }
        return rt_st_open_common(st, s, toks[3], vid == 2, payload, psz, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 3) {
        int nf = 0, nw = 0;
        for (int i = 0; i < RT_ST_MAX_FILES; ++i) nf += s->files[i].in_use;
        for (int i = 0; i < RT_ST_MAX_WRITERS; ++i) nw += s->writers[i].in_use;
        snprintf(payload, psz, "open_files=%d open_writers=%d tensors_loaded=%" PRIu64 " bytes_loaded=%" PRIu64
                 " load_ms=%.3f load_gbps=%.3f bytes_saved=%" PRIu64 " pinned_bytes=%zu",
                 nf, nw, s->tensors_loaded, s->bytes_loaded, s->load_seconds * 1e3,
                 s->load_seconds > 0 ? (double)s->bytes_loaded / s->load_seconds / 1e9 : 0.0, s->bytes_saved,
                 s->pinned[0] ? 2 * RT_ST_CHUNK : (size_t)0);
        return 1;
    }
    if (vid == 4) {
        if (ntoks != 4) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_SAVE_BEGIN expects path"); return -1; }
        int slot = -1;
        for (int i = 0; i < RT_ST_MAX_WRITERS; ++i)
            if (!s->writers[i].in_use) {
                slot = i;
                break;
            }
        if (slot < 0) { RT_ST_ERR("ERR_OOM", "too many open writers"); return -1; }
        RtStWriter *w = &s->writers[slot];
        if (!rt_st_pct_decode(toks[3], w->path, sizeof(w->path) - 64, NULL) || !w->path[0]) {
            w->path[0] = '\0';
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_BEGIN: bad path token");
            return -1;
        }
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg)) {
            w->path[0] = '\0';
            RT_ST_ERR(pcode, "SAFETENSORS_SAVE_BEGIN: %s", pmsg);
            return -1;
        }
        rt_pg_release(&ref);
        w->in_use = true;
        w->gen++;
        snprintf(payload, psz, "%" PRIu64, (uint64_t)w->gen * RT_ST_MAX_WRITERS + (uint64_t)slot + 1u);
        return 1;
    }
    if (vid >= 5 && vid <= 7) {
        if (ntoks != (vid == 5 ? 6 : 4)) {
            RT_ST_ERR("ERR_PARSE", "%s",
                      vid == 5 ? "SAFETENSORS_SAVE_ADD expects wid name[:shape] handle" : "expects wid");
            return -1;
        }
        RtStWriter *w = rt_st_writer(s, toks[3]);
        if (!w) { RT_ST_ERR("ERR_INVALID_ARG", "stale or unknown writer id"); return -1; }
        if (vid == 7) {
            rt_st_writer_reset(w);
            return 1;
        }
        if (vid == 6) {
            bool ok = rt_st_commit(st, s, w, payload, psz, errcode, errbuf, errsz);
            rt_st_writer_reset(w);
            return ok ? 1 : -1;
        }
        uint64_t h = 0;
        RtStWriterRec e;
        memset(&e, 0, sizeof(e));
        char name_buf[RT_ST_MAX_NAME + 1];
        size_t nl = 0;
        if (!rt_parse_u64(toks[5], &h) || !rt_lookup_handle(st, h)) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_SAVE_ADD: invalid handle");
            return -1;
        }
        if (!rt_st_parse_spec_rec(toks[4], &e, name_buf, &nl)) {
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: bad name[:d0xd1...] spec");
            return -1;
        }
        if (w->name_len + nl + 1u > w->name_cap) {
            size_t nc = w->name_cap ? w->name_cap : 1024u;
            while (nc < w->name_len + nl + 1u)
                nc *= 2u;
            char *np = (char *)realloc(w->name_pool, nc);
            if (!np) {
                RT_ST_ERR("ERR_OOM", "writer name pool growth failed");
                return -1;
            }
            w->name_pool = np;
            w->name_cap = nc;
        }
        memcpy(w->name_pool + w->name_len, name_buf, nl + 1u);
        if (w->hcap > 0) {
            uint64_t key_meta[2] = {(uint64_t)w->name_len, (uint64_t)nl};
            memcpy((uint8_t *)w->name_index + (size_t)w->hcap * 4u, key_meta, 16u);
            if (st_as_writer_find((const uint8_t *)w->name_index, (int64_t)((size_t)w->hcap * 4u + 16u),
                                  (const uint8_t *)w->entries, (int64_t)((size_t)w->n * sizeof(*w->entries)),
                                  (const uint8_t *)w->name_pool, (int64_t)(w->name_len + nl + 1u))) {
                RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: duplicate tensor name");
                return -1;
            }
        }
        if (w->n >= RT_ST_MAX_WRITER_TENSORS) {
            RT_ST_ERR("ERR_OOM", "writer holds too many tensors");
            return -1;
        }
        uint64_t need = w->header_min + (uint64_t)st_as_json_escaped_len((const uint8_t *)name_buf, (int64_t)nl) +
                        RT_ST_ENTRY_MIN_JSON;
        if (need > RT_ST_MAX_HEADER) {
            RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: header would exceed the 100 MiB loader limit");
            return -1;
        }
        if (!rt_st_writer_index_reserve(w, w->n + 1u)) {
            RT_ST_ERR("ERR_OOM", "writer index growth failed");
            return -1;
        }
        if (w->n == w->cap) {
            uint32_t nc = w->cap ? w->cap * 2u : 64u;
            RtStWriterRec *ne = (RtStWriterRec *)realloc(w->entries, (size_t)nc * sizeof(*ne));
            if (!ne) {
                RT_ST_ERR("ERR_OOM", "writer growth failed");
                return -1;
            }
            w->entries = ne;
            w->cap = nc;
        }
        e.name_off = (uint64_t)w->name_len;
        e.name_len = (uint32_t)nl;
        e.handle = h;
        w->name_len += nl + 1u;
        w->entries[w->n++] = e;
        (void)st_as_writer_put((uint8_t *)w->name_index, (int64_t)((size_t)w->hcap * 4u), (const uint8_t *)w->entries,
                               (int64_t)((size_t)w->n * sizeof(*w->entries)), (const uint8_t *)w->name_pool,
                               (int64_t)w->name_len);
        w->header_min = need;
        return 1;
    }
    if (ntoks < 4) { RT_ST_ERR("ERR_PARSE", "%s expects a file id", verb); return -1; }
    RtStFile *f = rt_st_file(s, toks[3]);
    if (!f) { RT_ST_ERR("ERR_INVALID_ARG", "stale or unknown safetensors file id"); return -1; }
    if (vid == 8) {
        if (ntoks != 4) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_CLOSE expects fid"); return -1; }
        rt_st_close_file(f);
        return 1;
    }
    if (vid == 9) {
        uint64_t start = 0, max = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[4], &start) || !rt_parse_u64(toks[5], &max)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LIST expects fid start max");
            return -1;
        }
        int p0 = snprintf(payload, psz, "%u ", f->n);
        if (p0 < 0 || (size_t)p0 >= psz || psz - (size_t)p0 <= 24u) {
            RT_ST_ERR("ERR_INTERNAL", "payload too small");
            return -1;
        }
        size_t pos = (size_t)p0, next_pos = pos + 24u, bsz = psz - next_pos, bp = 0;
        char *body = payload + next_pos;
        body[0] = '\0';
        uint64_t i = start;
        for (; i < f->n && i - start < max; ++i) {
            const RtStTensor *t = &f->tensors[i];
            RtStFmtTensor fm = {i, t->dtype, t->rank, {0}, t->end - t->begin, bp ? 1u : 0u};
            memcpy(fm.shape, t->shape, sizeof(fm.shape));
            int64_t w = st_as_fmt_list_entry((const uint8_t *)t->name, (int64_t)t->name_len, (const uint8_t *)&fm,
                                             (int64_t)sizeof(fm), (uint8_t *)(body + bp), (int64_t)(bsz - bp));
            if (w < 0) {
                body[bp] = '\0';
                break;
            }
            bp += (size_t)w;
        }
        if (i == start && start < f->n && max > 0) {
            RT_ST_ERR("ERR_INTERNAL", "SAFETENSORS_LIST: entry %" PRIu64 " does not fit the reply", start);
            return -1;
        }
        char nexts[24];
        int nl = snprintf(nexts, sizeof(nexts), "%" PRIu64, i);
        if (nl <= 0 || (size_t)nl >= sizeof(nexts)) {
            RT_ST_ERR("ERR_INTERNAL", "SAFETENSORS_LIST: next index formatting failed");
            return -1;
        }
        memmove(payload + pos + (size_t)nl + (bp ? 1u : 0u), body, bp + 1u);
        memcpy(payload + pos, nexts, (size_t)nl);
        if (bp) payload[pos + (size_t)nl] = ' ';
        return 1;
    }
    if (vid == 10) {
        if (ntoks != 5) { RT_ST_ERR("ERR_PARSE", "SAFETENSORS_INFO expects fid name"); return -1; }
        int i = rt_st_lookup(f, toks[4]);
        if (i < 0) { RT_ST_ERR("ERR_NOT_FOUND", "tensor not found"); return -1; }
        const RtStTensor *t = &f->tensors[i];
        RtStFmtTensor fm = {(uint64_t)i, t->dtype,          t->rank,
                            {0},         t->end - t->begin, f->shards[t->shard].data_off + t->begin};
        memcpy(fm.shape, t->shape, sizeof(fm.shape));
        if (st_as_fmt_info((const uint8_t *)&fm, (int64_t)sizeof(fm), (uint8_t *)payload, (int64_t)psz) < 0)
            payload[0] = '\0';
        return 1;
    }
    if (vid == 11 || vid == 12) {
        bool into = (vid == 12);
        if (ntoks != (into ? 7 : 6)) {
            RT_ST_ERR("ERR_PARSE", "%s", into ? "SAFETENSORS_LOAD_INTO expects fid name dst elem_off"
                                             : "SAFETENSORS_LOAD expects fid name dtype|raw");
            return -1;
        }
        int i = rt_st_lookup(f, toks[4]);
        if (i < 0) { RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", toks[4]); return -1; }
        const RtStTensor *t = &f->tensors[i];
        if (into) {
            uint64_t h = 0, eo = 0;
            RtSlot *dst = NULL;
            if (!rt_parse_u64(toks[5], &h) || !(dst = rt_lookup_handle(st, h)) || !rt_parse_u64(toks[6], &eo)) {
                RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_INTO: invalid destination or offset");
                return -1;
            }
            if (!rt_st_load_tensor(st, s, f, t, dst, eo, true, errcode, errbuf, errsz)) return -1;
            if (!dst->is_cuda) rt_wpack_invalidate_slot(st, h, dst->host_ptr);
            s->tensors_loaded++;
            return 1;
        }
        RtDtype dt;
        if (strcmp(toks[5], "raw") == 0) {
            int64_t rdt = st_as_raw_dtype((int64_t)t->dtype);
            if (rdt < 0) {
                RT_ST_ERR("ERR_DTYPE", "%s tensors have no runtime dtype", rt_st_dtypes[t->dtype].name);
                return -1;
            }
            dt = (RtDtype)rdt;
        } else if (!rt_parse_dtype(toks[5], &dt)) {
            RT_ST_ERR("ERR_PARSE", "bad dtype");
            return -1;
        }
        if (t->numel > (uint64_t)INT64_MAX) { RT_ST_ERR("ERR_INVALID_ARG", "tensor too large"); return -1; }
        uint64_t h = 0;
        char aerr[128];
        int slot = rt_alloc_slot_ex(st, dt, (int64_t)t->numel, false, &h, aerr, sizeof(aerr));
        if (slot < 0) { RT_ST_ERR("ERR_OOM", "%s", aerr); return -1; }
        if (!rt_st_load_tensor(st, s, f, t, &st->slots[slot], 0, false, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, slot);
            return -1;
        }
        s->tensors_loaded++;
        snprintf(payload, psz, "%" PRIu64, h);
        return 1;
    }
    if (vid == 13) {
        uint64_t hp = 0, hs = 0, hc = 0;
        int group = 0;
        if (ntoks < 9 || !rt_parse_u64(toks[4], &hp) || !rt_parse_u64(toks[5], &hs) || !rt_parse_u64(toks[6], &hc) ||
            !rt_parse_int(toks[7], &group)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LOAD_QUANT_W4 expects fid packed scales codes|0 group name...");
            return -1;
        }
        RtSlot *packed = rt_lookup_handle(st, hp), *scales = rt_lookup_handle(st, hs);
        RtSlot *codes = hc ? rt_lookup_handle(st, hc) : NULL;
        if (!packed || !scales || (hc && !codes)) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_QUANT_W4: invalid handle");
            return -1;
        }
        return rt_st_quant_w4(st, s, f, toks + 8, ntoks - 8, packed, scales, codes, group, errcode, errbuf, errsz) ? 1
                                                                                                                   : -1;
    }
    if (vid == 14) {
        uint64_t hc = 0, hs = 0, r0 = 0, nr = 0, c0 = 0, nc = 0;
        int group = 0;
        if (ntoks != 12 || !rt_parse_u64(toks[4], &hc) || !rt_parse_u64(toks[5], &hs) ||
            !rt_parse_int(toks[6], &group) || !rt_parse_u64(toks[7], &r0) || !rt_parse_u64(toks[8], &nr) ||
            !rt_parse_u64(toks[9], &c0) || !rt_parse_u64(toks[10], &nc)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LOAD_QUANT_W4_SLICE expects fid codes scales group r0 nr c0 nc name");
            return -1;
        }
        RtSlot *codes = rt_lookup_handle(st, hc), *scales = rt_lookup_handle(st, hs);
        if (!codes || !scales) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_QUANT_W4_SLICE: invalid handle");
            return -1;
        }
        return rt_st_quant_w4_slice(st, s, f, toks[11], codes, scales, group, r0, nr, c0, nc, errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (vid == 15) {
        uint64_t hd = 0, r0 = 0, nr = 0, c0 = 0, nc = 0;
        if (ntoks != 10 || !rt_parse_u64(toks[5], &hd) || !rt_parse_u64(toks[6], &r0) || !rt_parse_u64(toks[7], &nr) ||
            !rt_parse_u64(toks[8], &c0) || !rt_parse_u64(toks[9], &nc)) {
            RT_ST_ERR("ERR_PARSE", "SAFETENSORS_LOAD_SLICE_INTO expects fid name dst r0 nr c0 nc");
            return -1;
        }
        RtSlot *dst = rt_lookup_handle(st, hd);
        if (!dst) {
            RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_SLICE_INTO: invalid destination");
            return -1;
        }
        return rt_st_load_slice_into(st, s, f, toks[4], dst, r0, nr, c0, nc, errcode, errbuf, errsz) ? 1 : -1;
    }
    RT_ST_ERR("ERR_PARSE", "unknown SAFETENSORS verb");
    return -1;
}

#endif /* ALIEN_ML_RT_SAFETENSORS_H */
