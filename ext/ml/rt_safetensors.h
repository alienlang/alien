#ifndef ALIEN_ML_RT_SAFETENSORS_H
#define ALIEN_ML_RT_SAFETENSORS_H

/* SafeTensors I/O and ownership. See kernels/rt_st_bulkio_leaves.aln for the wire rules.
 * Open a confined, read-only mapping and parse only the private header snapshot. Recheck
 * size and guard mapped reads against SIGBUS even after a successful open. Writer commits
 * go through rt_path_guard.h (0600 temporary, atomic replacement). No RPC during capture.
 * Uploads stream through two pinned buffers. Conversion and W4T packing stay on device. */

#include "rt_common.h"
#include "rt_path_guard.h"
#include <setjmp.h>
#include <stddef.h>
#include <sys/mman.h>

#define RT_ST_MAX_FILES 16
#define RT_ST_MAX_WRITERS 4
#define RT_ST_MAX_HEADER (100ULL * 1024ULL * 1024ULL)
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

/* {name_off, name_len, shard} of an index entry and {off, len} of an RPC token. */
typedef struct { uint64_t name_off; uint32_t name_len, shard; } RtStpIdxEnt;
typedef struct { uint32_t off, slen; } W8eStSpan;
_Static_assert(sizeof(RtStpIdxEnt) == 16 && offsetof(RtStpIdxEnt, shard) == 12 && sizeof(W8eStSpan) == 8 &&
                   offsetof(W8eStSpan, slen) == 4, "StpIdxEnt and W8eStSpan layout");

#ifndef ALIEN_ML_HAVE_W3A_LEAVES
#error "ext/ml/rt_safetensors.h requires -DALIEN_ML_HAVE_W3A_LEAVES + rt_st_bulkio_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error "ext/ml/rt_safetensors.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES + rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
                   offsetof(RtSlot, in_use) == 0 && offsetof(RtSlot, gen) == 8 && offsetof(RtSlot, dtype) == 20 &&
                   offsetof(RtSlot, numel) == 24 && offsetof(RtSlot, nbytes) == 32 &&
                   offsetof(RtSlot, is_cuda) == 48 && offsetof(RtSlot, is_kv_pool) == 49 &&
                   offsetof(RtSlot, is_mmap) == 52 && offsetof(RtSlot, is_readonly) == 54 &&
                   offsetof(RtSlot, is_optim_state) == 56 && offsetof(RtSlot, host_ptr) == 96 &&
                   offsetof(RtSlot, dev_ptr) == 104 && offsetof(RtSlot, last_use_epoch) == 160,
               "RtSlot ABI layout for W8E safetensors leaves");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 &&
                   DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "RtDtype enum pin for W8E safetensors leaves");
/* Typed Alien-S slices lower to adjacent address and byte-count arguments. */
#define STIO_IN const uint8_t *, int64_t
#define STIO_OUT uint8_t *, int64_t
#define STIO_LEAF extern __attribute__((visibility("hidden"))) int64_t
STIO_LEAF stio_header(STIO_IN, STIO_OUT, STIO_OUT, int64_t, STIO_OUT, STIO_OUT),
    stio_spec(STIO_IN, STIO_OUT, STIO_OUT), stio_writer(STIO_IN, STIO_IN, STIO_IN, STIO_IN, STIO_OUT),
    stio_lookup(STIO_IN, STIO_IN, STIO_IN, int64_t, STIO_IN, STIO_OUT, STIO_OUT),
    stio_list(STIO_IN, STIO_IN, int64_t, int64_t, int64_t, int64_t, STIO_OUT, STIO_OUT),
    stio_info(STIO_IN, int64_t, int64_t, STIO_OUT, STIO_OUT), stio_feed(STIO_OUT),
    stio_save(STIO_IN, STIO_IN, STIO_OUT), stio_load(STIO_OUT, STIO_IN, STIO_OUT),
    stio_window(STIO_IN, STIO_IN, STIO_IN, STIO_OUT), stio_quant(STIO_IN, STIO_IN, STIO_IN, STIO_OUT),
    stio_quant_plan(STIO_IN, STIO_IN, STIO_IN, STIO_OUT, STIO_OUT),
    w8e_st_sidetable_op(STIO_OUT, int64_t, int64_t, int64_t), w8e_st_table_op(STIO_IN, STIO_IN, STIO_OUT),
    w8e_st_parse_verb_args(STIO_IN, STIO_IN, STIO_OUT), w8e_st_pread_partition(int64_t, int64_t, int64_t, STIO_OUT),
    w8e_st_upload_plan(STIO_IN, STIO_OUT), w8e_st_join_shard_path(STIO_IN, STIO_IN, STIO_OUT),
    w8e_st_index_bucket_shards(STIO_IN, STIO_OUT, STIO_OUT),
    w8e_st_bind_shard_tensors(STIO_IN, STIO_IN, STIO_IN, STIO_IN, STIO_IN, STIO_IN, STIO_OUT, STIO_IN),
    w8e_st_resolve_slots(STIO_OUT, STIO_IN, STIO_OUT, STIO_IN), stp_as_pct_decode(STIO_IN, STIO_OUT),
    stp_as_parse_hlen(STIO_IN, int64_t), stp_as_json_ws(STIO_IN, int64_t),
    stp_as_json_string(STIO_IN, STIO_OUT, STIO_OUT), stp_as_json_skip_val(STIO_IN, STIO_OUT, int64_t),
    stp_as_hdr_prescan(STIO_IN, STIO_OUT), stp_as_sort_dedup_idx(STIO_IN, STIO_IN, STIO_OUT),
    stp_as_idx_prescan(STIO_IN, STIO_OUT), stp_as_idx_parse(STIO_IN, STIO_OUT, STIO_OUT), st_as_float_code(int64_t),
    st_as_raw_dtype(int64_t), st_as_match_verb(STIO_IN),
    st_as_slots_overlap(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t), st_as_plan_strided_rows(STIO_IN),
    st_as_writer_rehash(STIO_OUT, STIO_IN, STIO_IN), st_as_writer_put(STIO_OUT, STIO_IN, STIO_IN),
    st_as_writer_plan_header(STIO_OUT, STIO_IN, STIO_OUT), st_as_writer_emit_header(STIO_IN, STIO_IN, STIO_OUT);
#undef STIO_IN
#undef STIO_OUT
#undef STIO_LEAF

#define STIO_READ(x) (const uint8_t *)&(x), sizeof(x)
#define STIO_WRITE(x) (uint8_t *)&(x), sizeof(x)
#define STIO_RECORDS(w) (const uint8_t *)(w)->entries, (int64_t)((w)->n * sizeof(*(w)->entries))
#define STIO_TENSORS(f) (const uint8_t *)(f)->tensors, (int64_t)((f)->n * sizeof(*(f)->tensors))
#define STIO_SHARDS(f) (const uint8_t *)(f)->shards, (int64_t)((f)->nshards * sizeof(*(f)->shards))
#define STIO_POOL(f) (const uint8_t *)(f)->name_pool, (int64_t)(f)->name_pool_len, (int64_t)(uintptr_t)(f)->name_pool
#define STIO_TEXT(s) (const uint8_t *)(s), (int64_t)strlen(s)
/* Error reply of the RPC being served. */
#define RT_ST_EP char *errcode, char *errbuf, size_t errsz
#define RT_ST_EA errcode, errbuf, errsz

/* Dtype metadata (referenced by external loader headers) */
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

/* f32 / bf16 / f16 kernel codes for st_convert and st_quant_w4, or -1. */
static int rt_st_float_code(RtDtype dt) {
    return (int)st_as_float_code(dt);
}
/* True iff two live CUDA slots refer to the same slot or overlapping byte ranges (incl. distinct DLPack views). */
static inline bool rt_st_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    return st_as_slots_overlap((uintptr_t)a, (int64_t)(uint64_t)a->dev_ptr, (int64_t)(uint64_t)a->nbytes,
        (uintptr_t)b, (int64_t)(uint64_t)b->dev_ptr, (int64_t)(uint64_t)b->nbytes) != 0;
}

/* State */
typedef struct {
    char *name;
    uint32_t name_len, shard;
    uint8_t dtype, rank;
    uint64_t shape[RT_ST_MAX_RANK], numel, begin, end;
} RtStTensor;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, rank;
    uint64_t shape[RT_ST_MAX_RANK], handle;
} RtStWriterRec;
_Static_assert(sizeof(RtStWriterRec) == 88 && offsetof(RtStWriterRec, rank) == 12 &&
                   offsetof(RtStWriterRec, shape) == 16 && offsetof(RtStWriterRec, handle) == 80,
               "StWriterEntry layout");
_Static_assert(sizeof(RtStTensor) == 112 && offsetof(RtStTensor, name) == 0 && offsetof(RtStTensor, name_len) == 8 &&
                   offsetof(RtStTensor, shard) == 12 && offsetof(RtStTensor, dtype) == 16 &&
                   offsetof(RtStTensor, rank) == 17 && offsetof(RtStTensor, shape) == 24 &&
                   offsetof(RtStTensor, numel) == 88 && offsetof(RtStTensor, begin) == 96 &&
                   offsetof(RtStTensor, end) == 104, "RtStTensor ABI layout");

typedef struct {
    int fd;
    uint8_t *map;
    size_t map_len;
    uint64_t header_len, data_off, data_len;
} RtStShard;
_Static_assert(sizeof(RtStShard) == 48 && offsetof(RtStShard, data_off) == 32, "RtStShard ABI layout");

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
    size_t name_pool_len;
} RtStFile;
_Static_assert(sizeof(RtStFile) == 80 && offsetof(RtStFile, in_use) == 0 && offsetof(RtStFile, gen) == 4,
               "RtStFile ABI layout");

typedef struct {
    bool in_use;
    uint32_t gen;
    char path[PATH_MAX];
    RtStWriterRec *entries;
    uint32_t n, cap;
    uint32_t *name_index; /* hcap 1-based entry numbers, at most half full */
    uint32_t hcap;
    char *name_pool;
    size_t name_len, name_cap;
    uint64_t header_min;
} RtStWriter;
_Static_assert(sizeof(RtStWriter) >= 8 && sizeof(RtStWriter) <= 65536 && offsetof(RtStWriter, in_use) == 0 &&
                   offsetof(RtStWriter, gen) == 4, "RtStWriter ABI layout");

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

#define RT_ST_SIDETABLE_CAP 64
static pthread_mutex_t g_rt_st_mu = PTHREAD_MUTEX_INITIALIZER;
typedef struct { const RtState *owner; RtStState *state; } RtStSideSlot;
_Static_assert(sizeof(RtStSideSlot) == 16 && offsetof(RtStSideSlot, owner) == 0 &&
                   offsetof(RtStSideSlot, state) == 8, "RtStSideSlot ABI layout");
static RtStSideSlot g_rt_st_slots[RT_ST_SIDETABLE_CAP];

/* Atomic sidetable ops: op=0 get, op=1 get-or-insert (returns existing state so caller frees unused fresh,
 * else registers fresh; NULL when table full), op=2 take (detaches state so teardown frees unreachable memory). */
static RtStState *rt_st_side_op(const RtState *st, RtStState *fresh, int64_t op) {
    pthread_mutex_lock(&g_rt_st_mu);
    int64_t r = w8e_st_sidetable_op(STIO_WRITE(g_rt_st_slots), (uintptr_t)st, (uintptr_t)fresh, op);
    pthread_mutex_unlock(&g_rt_st_mu);
    return (RtStState *)(uintptr_t)(uint64_t)r;
}
RT_ST_UNUSED static RtStState *rt_st_side_get(const RtState *st) {
    return rt_st_side_op(st, NULL, 0);
}
RT_ST_UNUSED static RtStState *rt_st_side_take(const RtState *st) {
    return rt_st_side_op(st, NULL, 2);
}

RT_ST_UNUSED static RtStState *rt_st_state(RtState *st) {
    RtStState *s = rt_st_side_get(st);
    if (s) return s;
    RtStState *fresh = (RtStState *)calloc(1, sizeof(RtStState));
    if (!fresh) return NULL;
    fresh->next_gen = 1;
    s = rt_st_side_op(st, fresh, 1);
    if (s != fresh) free(fresh);
    return s;
}

static double rt_st_now(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

#if defined(__GNUC__) || defined(__clang__)
__attribute__((format(printf, 5, 6)))
#endif
static bool rt_st_errf(char *errcode, char *errbuf, size_t errsz, const char *code, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return false;
}
#define RT_ST_ERR(code, ...) rt_st_errf(errcode, errbuf, errsz, (code), __VA_ARGS__)
#define RT_ST_ERRI(code, ...) (RT_ST_ERR((code), __VA_ARGS__) ? 1 : -1)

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

/* CUDA batched copy entry point (optional), its attribute record, and typed DMA lists. */
#define RT_BULK_COUNT 256u
typedef struct {
    CUdeviceptr dsts[RT_BULK_COUNT], srcs[RT_BULK_COUNT];
    size_t sizes[RT_BULK_COUNT];
    uint64_t count;
    int64_t need_comp_wait, need_d2h_wait;
} RtBulkDmaLists;
typedef struct {
    int order;
    struct { int type, id; } src, dst;
    unsigned int flags;
} RtBulkCopyAttrs;
_Static_assert(sizeof(RtBulkCopyAttrs) == 24, "CUDA batch copy attribute layout");
typedef CUresult (*RtBulkCopyFn)(CUdeviceptr *, CUdeviceptr *, size_t *, size_t, RtBulkCopyAttrs *, size_t *, size_t,
                                 CUstream);

/* Execute the step a leaf program planned in m = {op, a, b, n, h, result, ...}. The leaves in
 * kernels/rt_st_bulkio_leaves.aln own order, offsets, retries and fallbacks; C only makes the call. */
static void rt_io_step(RtState *st, uint64_t *m, RtBulkDmaLists *dl) {
    void *a = (void *)(uintptr_t)m[1], *b = (void *)(uintptr_t)m[2];
    const size_t n = (size_t)m[3];
    CUstream h = (CUstream)(uintptr_t)m[4];
    CUresult r = CUDA_SUCCESS;
    switch (m[0]) {
    case 1: r = st->cu.cuMemcpyHtoDAsync_v2(m[1], b, n, h); break;
    case 2: r = st->cu.cuMemcpyDtoHAsync_v2(a, m[2], n, h); break;
    case 3: r = rt_cuda_upload_bytes_cap_safe(st, m[1], b, n); break;
    case 4: r = st->cu.cuMemcpyDtoH_v2(a, m[2], n); break;
    case 5: r = st->cu.cuEventRecord((CUevent)a, h); break;
    case 6: r = st->cu.cuEventSynchronize((CUevent)a); break;
    case 7: r = rt_streams_wait_event(st, h, (CUevent)a); break;
    case 8: r = rt_cuda_sync(st); break;
    case 9:
        r = st->cu.cuStreamSynchronize(NULL);
        if (r == CUDA_SUCCESS) st->cuda_syncs++;
        else st->poisoned = true;
        break;
    case 10: memcpy(a, b, n); break;
    case 11: r = !rt_read_fd_exact((int)m[4], a, n); break;
    case 12: r = !rt_write_file_all((int)m[4], a, n); break;
    case 13:
        r = !rt_st_guarded_copy_rows(a, (size_t)m[24], b, (size_t)m[25], n, m[4]);
        for (uint64_t i = 0; !r && m[24] > n && i < m[4]; ++i)
            memset((uint8_t *)a + i * m[24] + n, 0, (size_t)m[24] - n);
        break;
    case 14: {
        RtBulkCopyAttrs attr = {.order = 1};
        size_t first = 0;
        r = dl ? ((RtBulkCopyFn)(uintptr_t)m[2])(dl->dsts, dl->srcs, dl->sizes, n, &attr, &first, 1, h) : (CUresult)1;
        break;
    }
    case 15: {
        void *args[2] = {a, (uint64_t *)a + 1};
        r = st->cu.cuLaunchKernel((CUfunction)b, (unsigned)n, 1u, 1u, (unsigned)m[4], 1u, 1u, 0, st->cu.stream, args,
                                  NULL);
        if (r == CUDA_SUCCESS) st->cuda_launches++;
        break;
    }
    default: r = ((CUresult (*)(CUevent))(uintptr_t)m[2])((CUevent)a); break;
    }
    m[5] = (uint64_t)r;
}

/* Decodes %XX escapes into out (NUL-terminated); rejects %00, bad escapes and overflow. */
static bool rt_st_pct_decode(const char *in, char *out, size_t outsz, size_t *out_len) {
    int64_t r = stp_as_pct_decode(STIO_TEXT(in), (uint8_t *)out, outsz);
    if (r < 0) return false;
    if (out_len) *out_len = (size_t)r;
    return true;
}

typedef struct { const uint8_t *p, *end; char err[160]; } RtStLex;

/* Text of a parser error. Codes 44..47 are formats for up to three header diagnostics. */
static const char *rt_st_parse_err_str(int64_t c) {
    static const char *const tbl[] = {
        "parse error", "expected string", "raw control character in string", "truncated escape", "bad \\u escape",
        "unpaired high surrogate", "unpaired low surrogate", "U+0000 in string", "invalid escape",
        "invalid UTF-8 in string", "string too long", "unterminated string", "expected unsigned integer",
        "leading zero in integer", "integer overflow", "non-integer number", "header must start with '{'",
        "expected ':' after member name", "duplicate __metadata__", "__metadata__ must be an object",
        "expected ':' in __metadata__", "__metadata__ values must be strings", "expected '}' after __metadata__",
        "too many tensors", "tensor entry must be an object", "empty tensor entry", "expected ':' in tensor entry",
        "duplicate dtype", "unknown dtype", "duplicate shape", "shape must be an array", "rank exceeds 8",
        "expected ']' after shape", "duplicate data_offsets", "data_offsets must be an array",
        "data_offsets needs two integers", "data_offsets needs exactly two integers",
        "unknown key in tensor entry", "expected '}' after tensor entry",
        "tensor entry needs dtype, shape and data_offsets", "expected '}' or ',' in header",
        "trailing bytes after header object", "shape product overflows", "tensor byte size overflows",
        "tensor %" PRIu64 " data_offsets outside the data section",
        "tensor %" PRIu64 " data_offsets span %" PRIu64 " bytes, shape needs %" PRIu64,
        "data_offsets leave a gap or overlap at byte %" PRIu64,
        "data section has %" PRIu64 " unreferenced trailing bytes", "duplicate tensor name",
        "metadata nesting too deep", "unexpected end of JSON value", "expected ':' in metadata object",
        "expected '}' in metadata object",
        "expected ']' in metadata array", "bad JSON number", "bad JSON fraction", "bad JSON exponent",
        "invalid JSON value", "index JSON must start with '{'", "expected ':' in index JSON",
        "duplicate metadata key", "duplicate weight_map key", "weight_map must be an object",
        "expected ':' in weight_map", "unsafe or invalid shard filename in weight_map",
        "too many shards in weight_map", "too many tensors in weight_map", "expected '}' or ',' in weight_map",
        "unknown top-level key in index JSON", "expected '}' or ',' in index JSON",
        "trailing bytes after index JSON object", "index JSON must contain a non-empty weight_map",
        "invalid buffer capacity"
    };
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
    uint64_t ls[4] = {0, 0, 0, out ? 1u : 0u}; /* position, length, error, want bytes */
    if (stp_as_json_string(lx->p, (int64_t)(lx->end - lx->p), tmp, out ? sizeof(tmp) : 0,
        STIO_WRITE(ls)) < 0) return rt_st_fail(lx, rt_st_parse_err_str((int64_t)ls[2]));
    lx->p += (size_t)ls[0];
    if (out) {
        char *buf = (char *)malloc((size_t)ls[1] + 1u);
        if (!buf) return rt_st_fail(lx, "out of memory");
        memcpy(buf, tmp, (size_t)ls[1] + 1u);
        *out = buf;
    }
    if (out_len) *out_len = (uint32_t)ls[1];
    return true;
}

/* Skips any valid RFC 8259 JSON value (bounded recursion depth) for the index "metadata" block. */
static bool rt_st_skip_json_val(RtStLex *lx, int depth) {
    uint64_t ls[4] = {0};
    if (stp_as_json_skip_val(lx->p, (int64_t)(lx->end - lx->p), STIO_WRITE(ls), depth) < 0) return rt_st_fail(lx,
        rt_st_parse_err_str((int64_t)ls[2]));
    lx->p += (size_t)ls[0];
    return true;
}

/* File table & lookup (single file or multi-shard HF index.json) */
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

/* Operate on the open-file or open-writer table: 0 resolve an id, 1 find a free slot, 2 count, 3 encode an id. */
static int64_t rt_st_tbl_op(const RtStState *s, bool writer, const char *tok, int64_t op, int64_t slot, uint32_t gen) {
    uint64_t io[7] = {(uint64_t)op, writer ? RT_ST_MAX_WRITERS : RT_ST_MAX_FILES,
                      writer ? sizeof(RtStWriter) : sizeof(RtStFile), 0, 4, (uint64_t)slot, gen};
    return w8e_st_table_op(writer ? (const uint8_t *)s->writers : (const uint8_t *)s->files,
                           writer ? sizeof(s->writers) : sizeof(s->files), STIO_TEXT(tok ? tok : ""), STIO_WRITE(io));
}

static RtStFile *rt_st_file(RtStState *s, const char *tok) {
    int64_t i = rt_st_tbl_op(s, false, tok, 0, 0, 0);
    return i >= 0 ? &s->files[i] : NULL;
}

/* External 5-arg signature retained for rt_cuda_llama3_tp4.h and rt_cuda_kimi_fp8.h. */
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

typedef struct { int idx; uint64_t r0, nr, c0, nc; } RtStQuantSrc;
_Static_assert(sizeof(RtStQuantSrc) == 40 && offsetof(RtStQuantSrc, r0) == 8, "quant source ABI");

static int rt_st_quant_src(const RtStFile *f, const char *tok, RtStQuantSrc *q) {
    uint8_t scratch[RT_ST_MAX_NAME + 1];
    return (int)stio_lookup(STIO_TENSORS(f), (const uint8_t *)f->by_name, f->n * sizeof(*f->by_name), STIO_POOL(f),
                            STIO_TEXT(tok), scratch, sizeof(scratch), q ? (uint8_t *)q : scratch, q ? sizeof(*q) : 0);
}

static int rt_st_lookup(const RtStFile *f, const char *tok) {
    return rt_st_quant_src(f, tok, NULL);
}

#ifdef ALIEN_ML_RT_TEST_HOOKS
__attribute__((visibility("default"))) size_t g_rt_st_test_fail_after_bytes = 0;
#endif

/* Reads exact len bytes at file offset off via pread(2), retrying EINTR; returns false on EOF/truncation/error. */
static bool rt_st_pread_exact(int fd, uint8_t *dst, uint64_t off, size_t len) {
    size_t done = 0, want = len;
    bool ok = true;
#ifdef ALIEN_ML_RT_TEST_HOOKS
    ok = g_rt_st_test_fail_after_bytes == 0 || len < g_rt_st_test_fail_after_bytes;
    if (!ok) want = g_rt_st_test_fail_after_bytes;
#endif
    while (done < want) {
        size_t chunk = want - done > 0x40000000u ? 0x40000000u : want - done;
        ssize_t r = pread(fd, dst + done, chunk, (off_t)(off + done));
        if (r > 0) done += (size_t)r;
        else if (r == 0 || errno != EINTR) return false;
    }
    return ok;
}

static bool rt_st_open_reg_fd_buf(RtState *st, const char *path, const char *verb, off_t min_sz, uint64_t max_sz,
                                  int *fd_out, size_t *sz_out, RT_ST_EP) {
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) return RT_ST_ERR(pcode, "%s: %s", verb, pmsg);
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return RT_ST_ERR("ERR_IO", "%s: %s", verb, RT_PG_MSG_OPEN);
    struct stat sb;
    *fd_out = fd;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < min_sz || (max_sz && (uint64_t)sb.st_size > max_sz))
        return RT_ST_ERR("ERR_INVALID_ARG", "%s: not a valid regular file", verb);
    *sz_out = (size_t)sb.st_size;
    return true;
}

/* Index a private header snapshot into f, whose shard is already mapped. The caller frees f on failure. */
static bool rt_st_parse_header(const uint8_t *h, size_t hlen, RtStFile *f, char *err, size_t errsz) {
    uint64_t pre[5] = {0}, diag[4] = {0, 0, f->data_len, 0}; /* error, tensors, name bytes; error, three values */
    int64_t rc = 0;
    if (stp_as_hdr_prescan(h, (int64_t)hlen, STIO_WRITE(pre)) < 0) rc = pre[0] ? (int64_t)pre[0] : -1;
    size_t n = (size_t)pre[1], room = n ? n : 1u;
    if (!rc) {
        f->n = (uint32_t)n;
        f->name_pool_len = pre[2] ? (size_t)pre[2] : 1u;
        f->name_pool = (char *)malloc(f->name_pool_len);
        f->by_name = (uint32_t *)malloc(room * 2u * sizeof(*f->by_name));
        f->tensors = (RtStTensor *)calloc(room, sizeof(*f->tensors));
        if (!f->name_pool || !f->by_name || !f->tensors) {
            snprintf(err, errsz, "invalid safetensors header: out of memory");
            return false;
        }
        diag[3] = n;
        rc = stio_header(h, (int64_t)hlen, (uint8_t *)f->tensors, (int64_t)(n * sizeof(*f->tensors)),
                         (uint8_t *)STIO_POOL(f), (uint8_t *)f->by_name, (int64_t)(n * 2u * sizeof(*f->by_name)),
                         STIO_WRITE(diag));
    }
    if (rc) {
        char why[128];
        snprintf(why, sizeof(why), rt_st_parse_err_str(rc), diag[1], diag[2], diag[3]);
        snprintf(err, errsz, "invalid safetensors header: %s", why);
        return false;
    }
    uint32_t *shrunk = (uint32_t *)realloc(f->by_name, room * sizeof(*shrunk));
    if (shrunk) f->by_name = shrunk;
    return true;
}

/* Map and index one .safetensors file. rt_path_guard.h confines the path, and every open failure has
 * a fixed message so the reply is not an existence oracle. O_NONBLOCK keeps a FIFO from wedging the
 * single-threaded daemon and S_ISREG rejects it. */
static bool rt_st_open_shard_file(RtState *st, const char *path, const char *verb, RtStFile *out, RT_ST_EP) {
    RtStShard *sh = (RtStShard *)calloc(1, sizeof(*sh));
    if (!sh) return RT_ST_ERR("ERR_OOM", "%s: out of memory", verb);
    RtStFile f = {.in_use = true, .gen = out->gen, .shards = sh, .nshards = 1};
    char why[256] = {0};
    uint8_t len8[8], *copy = NULL;
    sh->fd = -1;
    bool ok = rt_st_open_reg_fd_buf(st, path, verb, 8, 0, &sh->fd, &sh->map_len, RT_ST_EA);
    if (ok && (sh->map = (uint8_t *)mmap(NULL, sh->map_len, PROT_READ, MAP_SHARED, sh->fd, 0)) == MAP_FAILED)
        ok = RT_ST_ERR("ERR_IO", "%s: mmap failed: %s", verb, strerror(errno));
    if (ok) {
        bool got = rt_st_guarded_copy(len8, sh->map, 8);
        int64_t hlen = got ? stp_as_parse_hlen(len8, 8, (int64_t)sh->map_len) : -1;
        if (!got) snprintf(why, sizeof(why), "file truncated while reading the header length");
        else if (hlen < 0) snprintf(why, sizeof(why), "header length invalid for a %zu-byte file", sh->map_len);
        else if (!(copy = (uint8_t *)malloc((size_t)hlen))) snprintf(why, sizeof(why), "out of memory");
        else if (!rt_st_guarded_copy(copy, sh->map + 8, (size_t)hlen))
            snprintf(why, sizeof(why), "file truncated while reading the header");
        else {
            f.header_len = sh->header_len = (uint64_t)hlen;
            sh->data_off = 8u + (uint64_t)hlen;
            f.data_len = sh->data_len = sh->map_len - sh->data_off;
            (void)rt_st_parse_header(copy, (size_t)hlen, &f, why, sizeof(why));
        }
        free(copy);
        if (why[0]) ok = RT_ST_ERR("ERR_INVALID_ARG", "%s: %.200s", verb, why);
    }
    if (!ok) {
        rt_st_close_file(&f);
        return false;
    }
    (void)madvise(sh->map, sh->map_len, MADV_SEQUENTIAL);
    *out = f;
    return true;
}

/* Opens a single .safetensors file into a standalone RtStFile (caller closes with rt_st_close_file). */
static bool rt_st_open_single_into(RtState *st, const char *path, RtStFile *f, RT_ST_EP) {
    return rt_st_open_shard_file(st, path, "SAFETENSORS_OPEN", f, RT_ST_EA);
}

/* Opens a HuggingFace model.safetensors.index.json and all referenced shards into a standalone RtStFile. */
static bool rt_st_open_index_into(RtState *st, const char *path, RtStFile *out, RT_ST_EP) {
#define RT_ST_IDX(code, ...) do { (void)RT_ST_ERR(code, "SAFETENSORS_OPEN_INDEX: " __VA_ARGS__); goto done; } while (0)
    RtStFile f = {.in_use = true, .gen = out->gen}, one = {0};
    uint64_t pre[5] = {0}; /* error, tensors, name bytes */
    uint8_t *json = NULL, *pool = NULL;
    RtStpIdxEnt *ents = NULL;
    uint32_t *next = NULL, heads[256];
    size_t size = 0;
    int fd = -1;
    bool ok = false;
    if (!rt_st_open_reg_fd_buf(st, path, "SAFETENSORS_OPEN_INDEX", 2, RT_ST_MAX_HEADER, &fd, &size, RT_ST_EA))
        goto done;
    if (!(json = (uint8_t *)malloc(size))) RT_ST_IDX("ERR_OOM", "out of memory");
    if (!rt_st_pread_exact(fd, json, 0, size)) RT_ST_IDX("ERR_IO", "short read on the index file");
    if (stp_as_idx_prescan(json, (int64_t)size, STIO_WRITE(pre)) < 0)
        RT_ST_IDX("ERR_INVALID_ARG", "%.200s", rt_st_parse_err_str((int64_t)pre[0]));
    const size_t n = (size_t)pre[1], names = (size_t)pre[2], pool_len = RT_ST_IDX_POOL_HDR + names;
    ents = (RtStpIdxEnt *)malloc(n * sizeof(*ents));
    next = (uint32_t *)malloc(n * sizeof(*next));
    pool = (uint8_t *)malloc(pool_len);
    f.tensors = (RtStTensor *)calloc(n, sizeof(*f.tensors));
    f.by_name = (uint32_t *)malloc(n * 2u * sizeof(*f.by_name));
    f.name_pool = (char *)malloc(names);
    if (!ents || !next || !pool || !f.tensors || !f.by_name || !f.name_pool) RT_ST_IDX("ERR_OOM", "out of memory");
    const uint8_t *eb = (const uint8_t *)ents, *nb = (const uint8_t *)next;
    const int64_t el = (int64_t)(n * sizeof(*ents)), nl = (int64_t)(n * sizeof(*next));
    int64_t ns = stp_as_idx_parse(json, (int64_t)size, (uint8_t *)ents, el, pool, (int64_t)pool_len);
    if (ns <= 0) RT_ST_IDX("ERR_INVALID_ARG", "%.200s", rt_st_parse_err_str(-ns));
    memcpy(f.name_pool, pool + RT_ST_IDX_POOL_HDR, names);
    f.n = (uint32_t)n;
    f.name_pool_len = names;
    if (w8e_st_index_bucket_shards(eb, el, (uint8_t *)heads, ns * 4, (uint8_t *)next, nl) < 0)
        RT_ST_IDX("ERR_INVALID_ARG", "invalid shard mapping");
    if (!(f.shards = (RtStShard *)calloc((size_t)ns, sizeof(*f.shards)))) RT_ST_IDX("ERR_OOM", "out of memory");
    for (int64_t i = 0; i < ns; ++i) {
        uint64_t name_at;
        char spath[PATH_MAX];
        memcpy(&name_at, pool + 2048 + i * 16, sizeof(name_at));
        const char *name = (const char *)pool + name_at;
        if (w8e_st_join_shard_path(STIO_TEXT(path), STIO_TEXT(name), STIO_WRITE(spath)) < 0)
            RT_ST_IDX("ERR_INVALID_ARG", "shard path too long");
        if (!rt_st_open_shard_file(st, spath, "SAFETENSORS_OPEN_INDEX", &one, RT_ST_EA)) goto done;
        uint64_t io[6] = {heads[i], n, one.n, (uintptr_t)one.name_pool, (uintptr_t)f.name_pool, (uint64_t)i};
        int64_t rc = w8e_st_bind_shard_tensors(eb, el, nb, nl, STIO_TENSORS(&one), (const uint8_t *)one.by_name,
                                               (int64_t)one.n * 4, (const uint8_t *)one.name_pool,
                                               (int64_t)one.name_pool_len, (const uint8_t *)f.name_pool, (int64_t)names,
                                               (uint8_t *)f.tensors, (int64_t)(n * sizeof(*f.tensors)), STIO_READ(io));
        f.data_len += one.data_len;
        f.header_len += one.header_len;
        f.shards[f.nshards++] = one.shards[0];
        one.nshards = 0; /* the mapping now belongs to f */
        rt_st_close_file(&one);
        if (rc < 0) {
            uint64_t at = (uint64_t)(-rc - 1);
            RT_ST_IDX("ERR_INVALID_ARG", "tensor %.120s not found in shard %.80s",
                      at < n ? f.name_pool + (ents[at].name_off - RT_ST_IDX_POOL_HDR) : "", name);
        }
    }
    int64_t dup =
        stp_as_sort_dedup_idx(eb, el, (const uint8_t *)f.name_pool, (int64_t)names, (uint8_t *)f.by_name, nl * 2);
    if (dup < 0)
        RT_ST_IDX("ERR_INVALID_ARG", "duplicate tensor %.160s in weight_map",
                  (uint64_t)-dup <= n ? f.tensors[-dup - 1].name : "");
    uint32_t *shrunk = (uint32_t *)realloc(f.by_name, (size_t)nl);
    if (shrunk) f.by_name = shrunk;
    ok = true;
done:
#undef RT_ST_IDX
    if (fd >= 0) close(fd);
    free(json);
    free(ents);
    free(next);
    free(pool);
    if (ok) *out = f;
    else rt_st_close_file(&f);
    return ok;
}

static bool rt_st_open_common(RtState *st, RtStState *s, const char *path_tok, bool is_idx, char *payload, size_t psz,
                              RT_ST_EP) {
    const char *verb = is_idx ? "SAFETENSORS_OPEN_INDEX" : "SAFETENSORS_OPEN";
    char path[PATH_MAX];
    if (!rt_st_pct_decode(path_tok, path, sizeof(path), NULL) || !path[0])
        return RT_ST_ERR("ERR_INVALID_ARG", "%s: bad path token", verb);
    int64_t slot = rt_st_tbl_op(s, false, NULL, 1, 0, 0);
    if (slot < 0) return RT_ST_ERR("ERR_OOM", "%s: too many open files (max %d)", verb, RT_ST_MAX_FILES);
    RtStFile *f = &s->files[slot];
    if (!(is_idx ? rt_st_open_index_into : rt_st_open_single_into)(st, path, f, RT_ST_EA)) return false;
    f->gen++;
    snprintf(payload, psz, "%" PRId64 " %u %" PRIu64 " %" PRIu64, rt_st_tbl_op(s, false, NULL, 3, slot, f->gen), f->n,
             f->data_len, f->header_len);
    return true;
}

/* Fails when the shard file shrank below the mapped size since open. */
static bool rt_st_check_size(const RtStShard *sh, char *errcode, char *errbuf, size_t errsz) {
    struct stat sb;
    if (fstat(sh->fd, &sb) != 0 || sb.st_size < 0 || (uint64_t)sb.st_size < (uint64_t)sh->map_len)
        return RT_ST_ERR("ERR_IO", "safetensors file was truncated after it was opened");
    return true;
}

/* CUDA helpers: module, pinned staging, parallel pread & chunked upload */
static bool rt_st_cuda_ok(const RtState *st) {
    return rt_w4t_supported(st);
}

static bool rt_st_ensure_module(RtState *st, RtStState *s, char *errcode, char *errbuf, size_t errsz) {
    if (s->mod) return true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    return RT_ST_ERR("ERR_NO_CUDA", "safetensors built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_ST_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) return RT_ST_ERR("ERR_CUDA", "cuModuleLoadDataEx(safetensors) failed: %d", r);
    if (st->cu.cuModuleGetFunction(&s->fn_convert, mod, "st_convert") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&s->fn_quant, mod, "st_quant_w4") != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        return RT_ST_ERR("ERR_CUDA", "cuModuleGetFunction(safetensors) failed");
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
    bool ok = true;
    for (int i = 0; i < 2; ++i) {
        if (s->cuMemAllocHost_v2(&s->pinned[i], RT_ST_CHUNK) != CUDA_SUCCESS) s->pinned[i] = NULL;
        if (st->cu.cuEventCreate(&s->ev[i], 0x2) != CUDA_SUCCESS) s->ev[i] = NULL;
        ok = ok && s->pinned[i] && s->ev[i];
    }
    for (int i = 0; !ok && i < 2; ++i) {
        if (s->pinned[i]) s->cuMemFreeHost(s->pinned[i]);
        if (s->ev[i]) st->cu.cuEventDestroy_v2(s->ev[i]);
        s->pinned[i] = NULL;
        s->ev[i] = NULL;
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

static void rt_st_par_pread_worker(void *arg, int tid, int nt) {
    RtStParPreadArgs *a = (RtStParPreadArgs *)arg;
    uint64_t rng[2] = {0, 0};
    if (w8e_st_pread_partition((int64_t)a->nbytes, tid, nt, STIO_WRITE(rng)) == 1 &&
        !rt_st_pread_exact(a->fd, a->dst + rng[0], a->file_off + rng[0], (size_t)(rng[1] - rng[0])))
        a->bad[tid] = 1;
}

/* Stream a mapping to the device: rows == 0 copies bytes, else bytes per row at two strides. Pinned
 * buffers stay in flight for the caller's join. The heap buffer is joined after every step. */
static bool rt_st_stage_h2d(RtState *st, RtStState *s, const uint8_t *src, CUdeviceptr dst, uint64_t total,
                            uint64_t step, uint64_t src_stride, uint64_t row, uint64_t dst_stride, RT_ST_EP) {
    static const char *const errs[][2] = {{NULL, NULL}, {"ERR_SESSION_POISONED", "staging event sync failed"},
        {"ERR_IO", "safetensors file pages vanished during load (truncated?)"},
        {"ERR_CUDA", "staged upload failed: %d"}, {"ERR_CUDA", "staged upload failed"}};
    rt_st_pinned_init(st, s);
    bool pinned = s->pinned[0] != NULL;
    void *heap = pinned ? NULL : malloc(RT_ST_CHUNK);
    if (!pinned && !heap) return RT_ST_ERR("ERR_OOM", "staging buffer allocation failed");
    uint64_t m[40] = {[10] = (uintptr_t)(pinned ? s->pinned[0] : heap), (uintptr_t)s->pinned[1], (uintptr_t)s->ev[0],
                      (uintptr_t)s->ev[1], pinned && s->ev_pending[0], pinned && s->ev_pending[1],
                      [18] = (uintptr_t)st->cu.stream,
                      [21] = (pinned ? 2u : 0u) | (st->cu.cuMemcpyHtoDAsync_v2 ? 8u : 0u), (uintptr_t)src, total,
                      dst_stride, src_stride, dst, [30] = step, row};
    while (stio_feed(STIO_WRITE(m))) rt_io_step(st, m, NULL);
    free(heap);
    for (int b = 0; pinned && b < 2; ++b) s->ev_pending[b] = m[14 + b] != 0;
    if (m[35]) st->poisoned = true;
    return m[34] ? RT_ST_ERR(errs[m[34]][0], errs[m[34]][1], (int)m[8]) : true;
}

static bool rt_st_upload(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t nbytes,
                         CUdeviceptr dst, void *hdst, RT_ST_EP) {
    if (!rt_st_check_size(sh, RT_ST_EA)) return false;
    const uint8_t *src = sh->map + off;
    if (hdst && nbytes >= (1u << 20)) rt_pool_init(&st->pool);
    uint64_t in[6] = {sh->map_len, off, nbytes, (uintptr_t)hdst, (uintptr_t)src,
                      (uint64_t)(st->pool.nthreads > 0 ? st->pool.nthreads : 1)};
    uint64_t plan[5] = {0}; /* page-aligned address and length, use huge pages, read in parallel, threads */
    if (w8e_st_upload_plan(STIO_READ(in), STIO_WRITE(plan)) < 0)
        return RT_ST_ERR("ERR_INVALID_ARG", "tensor range outside the mapping");
    double t0 = rt_st_now();
    if (hdst) {
        RtStParPreadArgs pa = {.fd = sh->fd, .dst = (uint8_t *)hdst, .file_off = off, .nbytes = (size_t)nbytes};
#ifdef MADV_HUGEPAGE
        if (plan[2]) (void)madvise((void *)(uintptr_t)plan[0], (size_t)plan[1], MADV_HUGEPAGE);
#endif
        if (plan[3]) rt_pool_run(&st->pool, (int)plan[4], rt_st_par_pread_worker, &pa);
        else pa.bad[0] = !rt_st_pread_exact(sh->fd, pa.dst, off, pa.nbytes);
        for (int i = 0; i < 64; ++i)
            if (pa.bad[i]) return RT_ST_ERR("ERR_IO", "safetensors file was truncated or unreadable during load");
    } else {
        (void)madvise((void *)(uintptr_t)plan[0], (size_t)plan[1], MADV_WILLNEED);
        if (!rt_st_stage_h2d(st, s, src, dst, nbytes, RT_ST_CHUNK, 0, 0, 0, RT_ST_EA)) return false;
    }
    s->bytes_loaded += nbytes;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

static bool rt_st_upload_strided_rows(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t rows,
                                      uint64_t src_row_bytes, uint64_t col_byte_off, uint64_t copy_bytes,
                                      uint64_t dst_row_bytes, CUdeviceptr dst, RT_ST_EP) {
    if (!rt_st_check_size(sh, RT_ST_EA)) return false;
    if (rows == 0) return true;
    if (off > sh->map_len) return RT_ST_ERR("ERR_INVALID_ARG", "strided tensor slice outside the mapping");
    uint64_t req[6] = {rows, src_row_bytes, col_byte_off, copy_bytes, dst_row_bytes, sh->map_len - off};
    int64_t step = st_as_plan_strided_rows(STIO_READ(req));
    if (step <= 0)
        return RT_ST_ERR("ERR_INVALID_ARG", "%s",
                         step == -2   ? "strided tensor slice outside the mapping"
                         : step == -3 ? "strided row exceeds staging chunk"
                                      : "invalid strided slice geometry");
    double t0 = rt_st_now();
    if (!rt_st_stage_h2d(st, s, sh->map + off + col_byte_off, dst, rows, (uint64_t)step, src_row_bytes, copy_bytes,
                         dst_row_bytes, RT_ST_EA))
        return false;
    s->bytes_loaded += rows * copy_bytes;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

static int rt_st_launch(RtState *st, CUfunction fn, uint64_t threads, void **params, RT_ST_EP) {
    if (threads == 0) return 1;
    uint64_t gx = (threads - 1u) / 256u + 1u;
    CUresult r = st->cu.cuLaunchKernel(fn, gx > INT_MAX ? INT_MAX : (unsigned int)gx, 1u, 1u, 256u, 1u, 1u, 0,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return RT_ST_ERRI("ERR_CUDA", "safetensors kernel launch failed: %d", r);
    st->cuda_launches++;
    return 1;
}

/* LOAD / LOAD_INTO. In-place host loads stage privately so a short read leaves the target untouched. */
static bool rt_st_load_tensor(RtState *st, RtStState *s, RtStFile *f, const RtStTensor *t, uint64_t dst_h,
                              uint64_t elem_off, bool atomic_stage, RT_ST_EP) {
    static const char *const errs[][2] = {{"ERR_INVALID_ARG", "cannot overwrite an mmap or kv-pool slot"},
        {"ERR_DTYPE", "dtype mismatch for load"}, {"ERR_INVALID_ARG", "tensor does not fit slot at offset"},
        {"ERR_UNSUPPORTED", "dtype conversion requires a CUDA session"}, {"ERR_INVALID_ARG", "load failed"},
        {"ERR_INVALID_ARG", "load failed"},
        {"ERR_STALE_HANDLE", "SAFETENSORS_LOAD_INTO: invalid destination or offset"},
        {"ERR_INVALID_ARG", "tensor does not fit slot at offset"}};
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t q[9] = {0, dst_h, st->comp_epoch, sh->data_off, elem_off};
    int64_t rc = stio_load(STIO_WRITE(st->slots), STIO_READ(*t), STIO_WRITE(q));
    if (rc < 0) return RT_ST_ERR(errs[-rc - 1][0], "%s", errs[-rc - 1][1]);
    if (t->numel == 0) return true;
    void *host = (void *)(uintptr_t)q[1];
    size_t nbytes = (size_t)q[3];
    if (!q[0] && !atomic_stage) return rt_st_upload(st, s, sh, q[2], nbytes, 0, host, RT_ST_EA);
    if (!q[0]) {
        void *stage = malloc(nbytes);
        if (!stage) return RT_ST_ERR("ERR_OOM", "SAFETENSORS_LOAD_INTO staging buffer OOM");
        bool ok = rt_st_upload(st, s, sh, q[2], nbytes, 0, stage, RT_ST_EA);
        if (ok) {
            memcpy(host, stage, nbytes);
            rt_wpack_invalidate_slot(st, dst_h, (void *)(uintptr_t)q[4]);
        }
        free(stage);
        return ok;
    }
    CUdeviceptr tmp = 0;
    size_t talloc = 0;
    if (q[5]) return rt_st_upload(st, s, sh, q[2], nbytes, (CUdeviceptr)q[1], NULL, RT_ST_EA);
    if (!rt_st_cuda_ok(st)) return RT_ST_ERR("ERR_UNSUPPORTED", "dtype conversion requires a real CUDA device");
    if (!rt_st_ensure_module(st, s, RT_ST_EA)) return false;
    if (!rt_cuda_alloc_dev(st, nbytes, &tmp, &talloc))
        return RT_ST_ERR("ERR_OOM", "temporary device buffer allocation failed");
    bool ok = rt_st_upload(st, s, sh, q[2], nbytes, tmp, NULL, RT_ST_EA);
    if (ok) {
        void *params[] = {&tmp, &q[1], (void *)(uintptr_t)&t->numel, &q[6], &q[7]};
        ok = rt_st_launch(st, s->fn_convert, q[8], params, RT_ST_EA) > 0;
    }
    rt_cuda_free_dev(st, tmp, talloc);
    return ok;
}

/* Upload the window planned in q = {shard, offset, bytes or rows, stride, column, row bytes}. */
static bool rt_st_upload_window(RtState *st, RtStState *s, const RtStFile *f, const uint64_t *q, bool full,
                                CUdeviceptr dst, RT_ST_EP) {
    const RtStShard *sh = &f->shards[q[0]];
    return full ? rt_st_upload(st, s, sh, q[1], q[2], dst, NULL, RT_ST_EA)
                : rt_st_upload_strided_rows(st, s, sh, q[1], q[2], q[3], q[4], q[5], q[5], dst, RT_ST_EA);
}

/* External 8-arg signature retained for rt_cuda_deepseek_mla.h. */
static bool rt_st_quant_upload(RtState *st, RtStState *s, const RtStFile *f, const RtStQuantSrc *q, CUdeviceptr raw,
                               RT_ST_EP) {
    uint64_t w[6];
    int64_t kind = stio_window(STIO_TENSORS(f), STIO_SHARDS(f), STIO_READ(*q), STIO_WRITE(w));
    if (kind < 0) return RT_ST_ERR("ERR_INVALID_ARG", "invalid quant upload geometry");
    return rt_st_upload_window(st, s, f, w, kind == 1, raw, RT_ST_EA);
}

/* Read back the kernels' non-finite flag with the one join of the whole request. */
static bool rt_st_quant_join(RtState *st, CUdeviceptr err, RT_ST_EP) {
    uint32_t flag = 0;
    bool sent =
        st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
    CUresult r = sent ? rt_cuda_sync(st) : CUDA_SUCCESS;
    if (sent && r == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned)
        return RT_ST_ERR("ERR_DIST_TIMEOUT", "quantization error-flag readback timed out behind a comm join");
    if (!sent || r != CUDA_SUCCESS) {
        st->poisoned = true;
        return RT_ST_ERR("ERR_SESSION_POISONED", "quantization error-flag readback failed");
    }
    return !flag || RT_ST_ERR("ERR_INVALID_ARG", "non-finite weights found while quantizing");
}

/* LOAD_QUANT_W4 (hs = packed, scales, optional codes) and, with a window, LOAD_QUANT_W4_SLICE (codes, scales). */
static bool rt_st_quant_w4(RtState *st, RtStState *s, RtStFile *f, char **names, int nn, const uint64_t *hs,
                           int64_t group, const uint64_t *window, RT_ST_EP) {
    static const char *const errs[2][8] = {
        {"invalid quant target", "invalid quant target", "tensor must be a 2-D f32/bf16/f16 matrix",
         "tensors must share K and have rows", "total rows N must stay below 2^31",
         "K must be a positive multiple of the group size", "cannot overwrite an mmap or kv-pool slot",
         "invalid quant target"},
        {"group must be 32, 64 or 128", "tensor must be a 2-D f32/bf16/f16 matrix", "invalid W4 slice geometry",
         "cannot overwrite an mmap or kv-pool slot", "invalid codes/scales", "invalid codes/scales",
         "invalid codes/scales", "invalid codes/scales"}};
    const char *verb = window ? "SAFETENSORS_LOAD_QUANT_W4_SLICE" : "SAFETENSORS_LOAD_QUANT_W4";
    const int nh = window ? 2 : 3;
    uint64_t sd[15] = {0}, rio[4] = {1, (uint64_t)nh, (uintptr_t)st->slots, st->comp_epoch}, scr[403];
    uint64_t q[37] = {[14] = (uint64_t)group, [22] = (uint64_t)nn, [27] = window != NULL};
    RtStQuantSrc src[64];
    if (!hs[0] || !hs[1] ||
        w8e_st_resolve_slots(STIO_WRITE(st->slots), (const uint8_t *)hs, nh * 8, STIO_WRITE(sd), STIO_READ(rio)) < 0)
        return RT_ST_ERR("ERR_STALE_HANDLE", "%s: invalid handle", verb);
    if (!rt_st_cuda_ok(st)) return RT_ST_ERR("ERR_UNSUPPORTED", "%s requires an sm_80+ CUDA device", verb);
    if (!window && ((group != 32 && group != 64 && group != 128) || nn < 1 || nn > 64))
        return RT_ST_ERR("ERR_INVALID_ARG", "invalid group or tensor count for SAFETENSORS_LOAD_QUANT_W4");
    for (int i = 0; i < nn; ++i) {
        int ti = rt_st_quant_src(f, names[i], window ? NULL : &src[i]);
        if (ti < 0 && window) return RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", names[i]);
        if (ti < 0)
            return RT_ST_ERR(ti == -2 ? "ERR_INVALID_ARG" : "ERR_NOT_FOUND", "tensor/slice %.200s invalid or not found",
                             names[i]);
        if (window) src[i] = (RtStQuantSrc){ti, window[0], window[1], window[2], window[3]};
    }
    const uint8_t *sb = (const uint8_t *)src;
    const int64_t sl = nn * (int64_t)sizeof(*src);
    int64_t rc = stio_quant_plan(STIO_TENSORS(f), sb, sl, STIO_READ(sd), STIO_WRITE(scr), STIO_WRITE(q));
    if (rc < 0 && window) return RT_ST_ERR("ERR_INVALID_ARG", "%s (%.120s)", errs[1][(-rc - 1) & 7], names[0]);
    if (rc < 0)
        return RT_ST_ERR("ERR_INVALID_ARG", "%s (words=%" PRIu64 " scales=%" PRIu64 ")", errs[0][(-rc - 1) & 7], q[0],
                         q[1]);
    if (!rt_st_ensure_module(st, s, RT_ST_EA) || (!window && !rt_w4t_ensure_module(st, RT_ST_EA))) return false;
    CUdeviceptr raw = 0, codes = 0, err = 0;
    size_t ra = 0, ca = 0, ea = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)q[0], &raw, &ra) && rt_cuda_alloc_dev(st, 4, &err, &ea) &&
              (!q[1] || rt_cuda_alloc_dev(st, (size_t)q[1], &codes, &ca));
    if (!ok) RT_ST_ERR("ERR_OOM", "temporary device buffers for quantization could not be allocated");
    else if (st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS)
        ok = RT_ST_ERR("ERR_CUDA", "cuMemsetD32Async failed");
    q[8] = raw;
    q[10] = q[17] = window ? sd[1] : codes ? codes : sd[11];
    q[11] = sd[6];
    q[16] = err;
    q[18] = sd[1];
    for (int64_t k = 1; ok && (k = stio_quant(STIO_TENSORS(f), STIO_SHARDS(f), sb, sl, STIO_WRITE(q))) != 0;) {
        void *params[9];
        for (int i = 0; i < 9; ++i) params[i] = &q[(k == 4 ? 17 : 8) + i];
        ok = k < 0 ? RT_ST_ERR("ERR_INVALID_ARG", "invalid quant upload geometry")
           : k < 3 ? rt_st_upload_window(st, s, f, q, k == 1, raw, RT_ST_EA)
                   : rt_st_launch(st, k == 3 ? s->fn_quant : st->cu.fn_w4t_pack, q[1], params, RT_ST_EA) > 0;
    }
    ok = ok && rt_st_quant_join(st, err, RT_ST_EA);
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, ra);
    if (codes) rt_cuda_free_dev(st, codes, ca);
    if (err) rt_cuda_free_dev(st, err, ea);
    if (ok) s->tensors_loaded += (uint64_t)nn;
    return ok;
}

/* LOAD_SLICE_INTO: a = destination, row, rows, column, columns. */
static bool rt_st_load_slice_into(RtState *st, RtStState *s, RtStFile *f, const char *name, const uint64_t *a,
                                  RT_ST_EP) {
    if (!rt_lookup_handle(st, a[0]))
        return RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_SLICE_INTO: invalid destination");
    int ti = rt_st_lookup(f, name);
    if (ti < 0) return RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", name);
    const RtStTensor *t = &f->tensors[ti];
    uint64_t q[9] = {1, a[0], st->comp_epoch, f->shards[t->shard].data_off, a[1], a[2], a[3], a[4]};
    int64_t rc = stio_load(STIO_WRITE(st->slots), STIO_READ(*t), STIO_WRITE(q));
    if (rc < 0) return RT_ST_ERR(rc == -2 ? "ERR_DTYPE" : "ERR_INVALID_ARG", "invalid slice/slot for %.200s", name);
    uint64_t w[6] = {t->shard, q[2], q[3], q[4], q[5], q[6]};
    if (!rt_st_upload_window(st, s, f, w, q[7] != 0, (CUdeviceptr)q[1], RT_ST_EA)) return false;
    s->tensors_loaded++;
    return true;
}

/* Writer: hash index, header plan and serialization live in the st_as_* leaves. */
static void rt_st_writer_reset(RtStWriter *w) {
    free(w->entries);
    free(w->name_index);
    free(w->name_pool);
    uint32_t gen = w->gen;
    memset(w, 0, sizeof(*w));
    w->gen = gen;
}

/* Build the length-prefixed JSON header of w and its payload size, or NULL with the error set. */
static uint8_t *rt_st_save_header(RtState *st, RtStWriter *w, size_t *hlen, uint64_t *data, RT_ST_EP) {
    static const struct { const char *code, *fmt; } errs[] = {{"ERR_OOM", "header construction failed"},
        {"ERR_STALE_HANDLE", "tensor %" PRIu64 " of the writer references a freed slot"},
        {"ERR_DTYPE", "slot dtype %" PRIu64 " has no safetensors dtype"},
        {"ERR_INVALID_ARG", "shape of tensor %" PRIu64 " overflows 64-bit element counts"},
        {"ERR_INVALID_ARG", "shape of tensor %" PRIu64 " has %" PRIu64 " elements, slot has %" PRIu64},
        {"ERR_INVALID_ARG", "header of %" PRIu64 " bytes exceeds the 100 MiB loader limit"}};
    uint64_t rio[4] = {0, w->n, st->comp_epoch, 0}, plan[6] = {0}; /* error, entry, two values, header, payload */
    size_t slots = (size_t)w->n * 24u; /* one {dtype, elements, bytes} record per tensor, then the plan or the names */
    uint8_t *tmp = (uint8_t *)calloc(1, slots + sizeof(plan) + w->name_len), *hdr = NULL, *ents = (uint8_t *)w->entries;
    if (tmp) {
        (void)w8e_st_resolve_slots(STIO_WRITE(st->slots), STIO_RECORDS(w), tmp, (int64_t)slots, STIO_READ(rio));
        (void)st_as_writer_plan_header(ents, w->n * (int64_t)sizeof(*w->entries), (const uint8_t *)w->name_pool,
                                       (int64_t)w->name_len, tmp, (int64_t)(slots + sizeof(plan)));
        memcpy(plan, tmp + slots, sizeof(plan));
    }
    if (tmp && !plan[0]) {
        *hlen = 8u + (size_t)plan[4];
        *data = plan[5];
        if (w->name_len) memcpy(tmp + slots, w->name_pool, w->name_len);
        hdr = (uint8_t *)malloc(*hlen);
        if (hdr && st_as_writer_emit_header(STIO_RECORDS(w), tmp, (int64_t)(slots + w->name_len), hdr,
                                            (int64_t)*hlen) != (int64_t)*hlen) {
            free(hdr);
            hdr = NULL;
        }
    }
    free(tmp);
    size_t e = plan[0] > 5 ? 5 : (size_t)plan[0];
    if (!hdr) (void)RT_ST_ERR(errs[e].code, errs[e].fmt, plan[e == 2 ? 2 : e == 5 ? 4 : 1], plan[2], plan[3]);
    return hdr;
}

/* Write every tensor, downloading device ones through the pinned buffer or a heap one. */
static bool rt_st_save_payload(RtState *st, RtStState *s, const RtStWriter *w, int fd, RT_ST_EP) {
    void *heap = NULL;
    uint64_t m[40] = {[27] = (uint64_t)fd, [31] = RT_ST_CHUNK};
    int64_t k;
    while ((k = stio_save(STIO_RECORDS(w), STIO_READ(st->slots), STIO_WRITE(m))) != 0) {
        if (k == 1) {
            rt_io_step(st, m, NULL);
            continue;
        }
        if (rt_cuda_sync(st) != CUDA_SUCCESS)
            return RT_ST_ERR("ERR_SESSION_POISONED", "stream sync before save failed");
        rt_st_pinned_init(st, s);
        if (!rt_st_wait_buf(st, s, 0) || !rt_st_wait_buf(st, s, 1))
            return RT_ST_ERR("ERR_SESSION_POISONED", "staging buffer event wait failed during save");
        if (!s->pinned[0] && !(heap = malloc(RT_ST_CHUNK)))
            return RT_ST_ERR("ERR_OOM", "download buffer allocation failed");
        m[26] = (uintptr_t)(heap ? heap : s->pinned[0]);
    }
    if (m[34] == 1) (void)RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
    free(heap);
    if (m[34] == 2) {
        st->poisoned = true;
        (void)RT_ST_ERR("ERR_SESSION_POISONED", "cuMemcpyDtoH failed during save");
    } else if (m[34] == 3) (void)RT_ST_ERR("ERR_STALE_HANDLE", "a tensor of the writer references a freed slot");
    return m[34] == 0;
}

static bool rt_st_commit(RtState *st, RtStState *s, RtStWriter *w, char *payload, size_t psz, RT_ST_EP) {
    char tmp_path[NAME_MAX + 1] = {0};
    const char *pcode = NULL, *pmsg = NULL;
    uint64_t data = 0;
    size_t hlen = 0;
    RtPathRef ref;
    uint8_t *hdr = rt_st_save_header(st, w, &hlen, &data, RT_ST_EA);
    if (!hdr) return false;
    if (!rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg)) {
        free(hdr);
        return RT_ST_ERR(pcode, "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
    }
    int fd =
        rt_pg_create_tmp(&ref, (unsigned long long)w->gen * RT_ST_MAX_WRITERS + (unsigned long long)(w - s->writers),
                         tmp_path, sizeof(tmp_path));
    bool ok = fd >= 0 || RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: cannot create the output file in its directory");
    if (ok && !rt_write_file_all(fd, hdr, hlen)) ok = RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
    free(hdr);
    ok = ok && rt_st_save_payload(st, s, w, fd, RT_ST_EA);
    if (fd >= 0 && close(fd) != 0 && ok) ok = RT_ST_ERR("ERR_IO", "close failed: %s", strerror(errno));
    if (ok && !rt_pg_commit_tmp(&ref, tmp_path, &pmsg)) ok = RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
    if (!ok && fd >= 0) unlinkat(ref.dirfd, tmp_path, 0);
    rt_pg_release(&ref);
    if (!ok) return false;
    s->bytes_saved += hlen + data;
    snprintf(payload, psz, "%" PRIu64, hlen + data);
    return true;
}

/* Teardown & fork drop */
RT_ST_UNUSED static void rt_safetensors_teardown(RtState *st) {
    rt_pg_cleanup_session(st);
    RtStState *s = rt_st_side_take(st);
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
    pthread_mutex_lock(&g_rt_st_mu);
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        RtStState *s = g_rt_st_slots[i].state;
        g_rt_st_slots[i] = (RtStSideSlot){NULL, NULL};
        if (!s) continue;
        for (int f = 0; f < RT_ST_MAX_FILES; ++f) rt_st_close_file(&s->files[f]);
        for (int w = 0; w < RT_ST_MAX_WRITERS; ++w) rt_st_writer_reset(&s->writers[w]);
        free(s);
    }
    pthread_mutex_unlock(&g_rt_st_mu);
}

/* Both RPCs bound each token by its share of a fixed array. Overlong numeric fields
 * become a non-number for SafeTensors and an absent span for bulk, never a prefix. */
static size_t rt_stio_pack(char **toks, int count, size_t width, uint8_t *flat, W8eStSpan *sp) {
    size_t pos = 0;
    for (int i = 0; i < count; ++i) {
        const char *tok = toks[i] ? toks[i] : "";
        size_t n = strnlen(tok, width + 1);
        if (n > width) {
            tok = "!";
            n = width == 63;
        }
        sp[i] = (W8eStSpan){n ? (uint32_t)pos : 0, (uint32_t)n};
        memcpy(flat + pos, tok, n);
        pos += n;
    }
    return pos;
}

static int64_t rt_st_parse_verb_toks(int64_t vid, char **toks, int ntoks, uint64_t out[16]) {
    uint8_t flat[16 * 63];
    W8eStSpan sp[16];
    int ncap = ntoks < 16 ? ntoks : 16;
    size_t pos = rt_stio_pack(toks, ncap, 63, flat, sp);
    memset(out, 0, 128u);
    out[0] = (uint64_t)vid;
    out[1] = (uint64_t)ntoks;
    return w8e_st_parse_verb_args(flat, pos, (const uint8_t *)sp, (int64_t)((size_t)ncap * 8u), (uint8_t *)out, 128);
}

static bool rt_st_grow(void *slot, size_t bytes) {
    void *old, *grown;
    memcpy(&old, slot, sizeof(old));
    if ((grown = realloc(old, bytes))) memcpy(slot, &grown, sizeof(grown));
    return grown != NULL;
}

/* Commit the candidate only after reserving space for all three writer arrays. */
static int rt_st_add(RtState *st, RtStWriter *w, const char *spec, uint64_t handle, int64_t vrc, RT_ST_EP) {
    static const char *const errs[][2] = {{"ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: duplicate tensor name"},
        {"ERR_OOM", "writer holds too many tensors"},
        {"ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: header would exceed the 100 MiB loader limit"},
        {"ERR_OOM", "writer name pool growth failed"}};
    RtStWriterRec e = {0};
    char name[RT_ST_MAX_NAME + 1];
    if (vrc < 0 || !rt_lookup_handle(st, handle))
        return RT_ST_ERRI("ERR_STALE_HANDLE", "SAFETENSORS_SAVE_ADD: invalid handle");
    int64_t nl = stio_spec(STIO_TEXT(spec), STIO_WRITE(e), STIO_WRITE(name));
    if (nl < 0) return RT_ST_ERRI("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: bad name[:d0xd1...] spec");
    uint64_t g[5] = {w->name_cap, w->hcap, w->cap, w->header_min, w->name_len};
    int64_t rc =
        stio_writer((const uint8_t *)w->name_index, w->hcap * (int64_t)4, STIO_RECORDS(w),
                    (const uint8_t *)w->name_pool, (int64_t)w->name_len, (const uint8_t *)name, nl, STIO_WRITE(g));
    if (rc < 0) return RT_ST_ERRI(errs[-rc - 1][0], "%s", errs[-rc - 1][1]);
    if (g[0] > w->name_cap && !rt_st_grow(&w->name_pool, (size_t)g[0]))
        return RT_ST_ERRI("ERR_OOM", "writer name pool growth failed");
    w->name_cap = (size_t)g[0];
    if (g[1] > w->hcap) {
        if (!rt_st_grow(&w->name_index, (size_t)g[1] * 4u)) return RT_ST_ERRI("ERR_OOM", "writer index growth failed");
        w->hcap = (uint32_t)g[1];
        (void)st_as_writer_rehash((uint8_t *)w->name_index, w->hcap * (int64_t)4, STIO_RECORDS(w),
                                  (const uint8_t *)w->name_pool, (int64_t)w->name_len);
    }
    if (g[2] > w->cap && !rt_st_grow(&w->entries, (size_t)g[2] * sizeof(e)))
        return RT_ST_ERRI("ERR_OOM", "writer growth failed");
    w->cap = (uint32_t)g[2];
    memcpy(w->name_pool + w->name_len, name, (size_t)nl + 1u);
    e.name_off = w->name_len;
    e.handle = handle;
    w->entries[w->n++] = e;
    w->header_min = g[3];
    w->name_len = (size_t)g[4];
    (void)st_as_writer_put((uint8_t *)w->name_index, w->hcap * (int64_t)4, STIO_RECORDS(w),
                           (const uint8_t *)w->name_pool, (int64_t)w->name_len);
    return 1;
}

static int rt_st_begin(RtState *st, RtStState *s, const char *tok, char *payload, size_t psz, RT_ST_EP) {
    int64_t slot = rt_st_tbl_op(s, true, NULL, 1, 0, 0);
    if (slot < 0) return RT_ST_ERRI("ERR_OOM", "too many open writers");
    RtStWriter *w = &s->writers[slot];
    RtPathRef ref;
    const char *pcode = "ERR_INVALID_ARG", *pmsg = "bad path token";
    if (!rt_st_pct_decode(tok, w->path, sizeof(w->path) - 64, NULL) || !w->path[0] ||
        !rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg)) {
        w->path[0] = '\0';
        return RT_ST_ERRI(pcode, "SAFETENSORS_SAVE_BEGIN: %s", pmsg);
    }
    rt_pg_release(&ref);
    w->in_use = true;
    w->gen++;
    snprintf(payload, psz, "%" PRId64, rt_st_tbl_op(s, true, NULL, 3, slot, w->gen));
    return 1;
}

/* LOAD (into a new slot of dtype va[2]) and LOAD_INTO (handle va[2], element offset va[3]). */
static int rt_st_load(RtState *st, RtStState *s, RtStFile *f, const char *name, bool into, const uint64_t *va,
                      int64_t vrc, char *payload, size_t psz, RT_ST_EP) {
    int i = rt_st_lookup(f, name);
    if (i < 0) return RT_ST_ERRI("ERR_NOT_FOUND", "tensor %.200s not found", name);
    const RtStTensor *t = &f->tensors[i];
    if (into) {
        if (vrc < 0) return RT_ST_ERRI("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_INTO: invalid destination or offset");
        if (!rt_st_load_tensor(st, s, f, t, va[2], va[3], true, RT_ST_EA)) return -1;
        s->tensors_loaded++;
        return 1;
    }
    if (vrc == -2) return RT_ST_ERRI("ERR_PARSE", "bad dtype");
    int64_t dt = va[2] == 10u ? st_as_raw_dtype(t->dtype) : (int64_t)va[2];
    if (dt < 0) return RT_ST_ERRI("ERR_DTYPE", "%s tensors have no runtime dtype", rt_st_dtypes[t->dtype].name);
    if (t->numel > (uint64_t)INT64_MAX) return RT_ST_ERRI("ERR_INVALID_ARG", "tensor too large");
    uint64_t h = 0;
    char aerr[128];
    int slot = rt_alloc_slot_ex(st, (RtDtype)dt, (int64_t)t->numel, false, &h, aerr, sizeof(aerr));
    if (slot < 0) return RT_ST_ERRI("ERR_OOM", "%s", aerr);
    if (!rt_st_load_tensor(st, s, f, t, h, 0, false, RT_ST_EA)) {
        rt_free_slot_idx(st, slot);
        return -1;
    }
    s->tensors_loaded++;
    snprintf(payload, psz, "%" PRIu64, h);
    return 1;
}

/* Dispatcher: 1 = handled OK, -1 = handled error, 0 = not a SAFETENSORS_ verb */
RT_NOINLINE RT_ST_UNUSED static int rt_safetensors_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                                char *payload, size_t psz, RT_ST_EP) {
    if (strncmp(verb, "SAFETENSORS_", 12) != 0) return 0;
    payload[0] = '\0';
    if (st->is_cuda && st->cu.is_capturing)
        return RT_ST_ERRI("ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
    RtStState *s = rt_st_state(st);
    if (!s) return RT_ST_ERRI("ERR_OOM", "safetensors state allocation failed");
    int64_t vid = st_as_match_verb(STIO_TEXT(verb + 12));
    if (vid <= 0) return RT_ST_ERRI("ERR_PARSE", "unknown SAFETENSORS verb");
    /* Verbs past 7 name an open file. Report a stale one before malformed arguments. */
    if (vid > 7 && ntoks < 4) return RT_ST_ERRI("ERR_PARSE", "%s expects a file id", verb);
    RtStFile *f = vid > 7 ? rt_st_file(s, toks[3]) : NULL;
    if (vid > 7 && !f) return RT_ST_ERRI("ERR_INVALID_ARG", "stale or unknown safetensors file id");
    uint64_t va[16];
    int64_t vrc = rt_st_parse_verb_toks(vid, toks, ntoks, va);
    if (vrc == -1) return RT_ST_ERRI("ERR_PARSE", "%s: invalid arguments", verb);
    int64_t wi = vid >= 5 && vid <= 7 ? rt_st_tbl_op(s, true, toks[3], 0, 0, 0) : 0;
    if (wi < 0) return RT_ST_ERRI("ERR_INVALID_ARG", "stale or unknown writer id");
    RtStWriter *w = &s->writers[wi];
    switch (vid) {
    case 1:
    case 2: return rt_st_open_common(st, s, toks[3], vid == 2, payload, psz, RT_ST_EA) ? 1 : -1;
    case 3:
        snprintf(payload, psz,
                 "open_files=%d open_writers=%d tensors_loaded=%" PRIu64 " bytes_loaded=%" PRIu64
                 " load_ms=%.3f load_gbps=%.3f bytes_saved=%" PRIu64 " pinned_bytes=%zu",
                 (int)rt_st_tbl_op(s, false, NULL, 2, 0, 0), (int)rt_st_tbl_op(s, true, NULL, 2, 0, 0),
                 s->tensors_loaded, s->bytes_loaded, s->load_seconds * 1e3,
                 s->load_seconds > 0 ? (double)s->bytes_loaded / s->load_seconds / 1e9 : 0.0, s->bytes_saved,
                 s->pinned[0] ? 2 * RT_ST_CHUNK : (size_t)0);
        return 1;
    case 4: return rt_st_begin(st, s, toks[3], payload, psz, RT_ST_EA);
    case 5: return rt_st_add(st, w, toks[4], va[2], vrc, RT_ST_EA);
    case 6: {
        bool ok = rt_st_commit(st, s, w, payload, psz, RT_ST_EA);
        rt_st_writer_reset(w);
        return ok ? 1 : -1;
    }
    case 7: rt_st_writer_reset(w); return 1;
    case 8: rt_st_close_file(f); return 1;
    case 9: {
        uint8_t meta[96];
        int64_t r = stio_list(STIO_TENSORS(f), STIO_POOL(f), f->n, (int64_t)va[2], (int64_t)va[3], (uint8_t *)payload,
                              (int64_t)psz, STIO_WRITE(meta));
        if (r == -1) return RT_ST_ERRI("ERR_INTERNAL", "payload too small");
        if (r == -2)
            return RT_ST_ERRI("ERR_INTERNAL", "SAFETENSORS_LIST: entry %" PRIu64 " does not fit the reply", va[2]);
        if (r < 0)
            return RT_ST_ERRI("ERR_INTERNAL", "SAFETENSORS_LIST: entry %" PRIu64 " format prep failed",
                              (uint64_t)(-3 - r));
        return 1;
    }
    case 10: {
        uint8_t meta[96];
        int i = rt_st_lookup(f, toks[4]);
        if (i < 0) return RT_ST_ERRI("ERR_NOT_FOUND", "tensor not found");
        if (stio_info(STIO_TENSORS(f), i, (int64_t)(f->shards[f->tensors[i].shard].data_off + f->tensors[i].begin),
                      (uint8_t *)payload, (int64_t)psz, STIO_WRITE(meta)) < 0) payload[0] = '\0';
        return 1;
    }
    case 11:
    case 12: return rt_st_load(st, s, f, toks[4], vid == 12, va, vrc, payload, psz, RT_ST_EA);
    case 13: return rt_st_quant_w4(st, s, f, toks + 8, (int)va[6], va + 2, (int64_t)va[5], NULL, RT_ST_EA) ? 1 : -1;
    case 14: return rt_st_quant_w4(st, s, f, toks + 11, 1, va + 2, (int64_t)va[4], va + 5, RT_ST_EA) ? 1 : -1;
    default: return rt_st_load_slice_into(st, s, f, toks[4], va + 2, RT_ST_EA) ? 1 : -1;
    }
}

#undef STIO_READ
#undef STIO_WRITE
#undef STIO_RECORDS
#undef STIO_TENSORS
#undef STIO_SHARDS
#undef STIO_POOL
#undef STIO_TEXT
#endif /* ALIEN_ML_RT_SAFETENSORS_H */
