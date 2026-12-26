#ifndef ALIEN_ML_RT_PARQUET_OPS_H
#define ALIEN_ML_RT_PARQUET_OPS_H

#include <stddef.h>

/* Native CPU columnar input. Files must remain immutable while open. Positional
 * reads turn a short read into an error rather than a fault in mapped memory.
 * Output tensors own their storage and survive CLOSE. Wire/Thrift/Snappy/RLE/
 * CRC-32/Arrow FlatBuffers/hashing/projection/schema/framing logic executes in
 * zero-UND freestanding Typed Alien-S leaves; dense numeric-to-f32 loops stay in
 * hardware C casts to avoid software FP overhead. */
#define PQ_COLS 64
#define PQ_NAME 128
#define PQ_OPEN_MAX 8
#define PQ_GROUPS 65536
#define PQ_BATCH (1u << 20)
#define PQ_MEMORY (256u << 20)
#define PQ_PAGE (64u << 20)
#define PQ_CELLS (8u << 20)
#define PQ_WINDOW (64u << 10)
#define PQ_PREFETCH (8u << 20)
#define PQ_DICT_CACHE (16u << 20)
#define PQ_ARROW_BODY (256u << 20)

typedef struct {
    const uint8_t *p;
    size_t n;
} PqSpan;
typedef enum { PQ_BAD = 0, PQ_I32 = 1, PQ_I64 = 2, PQ_F32 = 3, PQ_F64 = 4, PQ_BYTES = 5 } PqType;
static unsigned pq_width(PqType t) { return t == PQ_I32 || t == PQ_F32 ? 4 : 8; }

typedef enum {
    PQ_OK = 0, PQ_INVALID = 1, PQ_ALLOC = 2, PQ_IO = 3, PQ_CHANGED = 4, PQ_SCHEMA = 5,
    PQ_TYPE = 6, PQ_CODEC = 7, PQ_ENCODING = 8, PQ_NULL = 9, PQ_VERSION = 10,
    PQ_GROUP_LIMIT = 11, PQ_META_LIMIT = 12, PQ_PAGE_LIMIT = 13, PQ_ARROW_LIMIT = 14,
    PQ_EXTERNAL = 15, PQ_ARROW_LAYOUT = 16
} PqStatus;
typedef enum { PP_RAW = 0, PP_DENSE = 1, PP_PREP = 2, PP_IDS = 3, PP_MOD = 4, PP_HASH = 5 } PqMode;

/* Pinned flat C-ABI structs shared with rt_parquet_{wire,arrow}_leaves.aln. */
typedef struct {
    uint64_t name_off, name_len, p0_off, p0_len, p1_off, p1_len, p2_off, p2_len;
    uint32_t type_id, list_w, depth, def, empty_lv, arrow_null;
    uint64_t bits;
} PqColDesc;
typedef struct { uint64_t row, rows, meta_off, meta_len; } PqGroup;
typedef struct { int64_t status; uint64_t ncols, ngroups, total_rows, groups_off; } PqFooterIO;
typedef struct { PqFooterIO hdr; uint8_t scratch[952]; PqColDesc cols[PQ_COLS]; } PqFooterWork;
typedef struct { uint64_t col_idx, col_type, g_rows, data_end; int64_t start_off; } PqChunkReq;
typedef struct { int64_t codec, type, cells, size, data, dict, external, status; } PqChunk;
typedef struct { PqChunkReq req; PqColDesc col; PqChunk out; uint8_t scratch[632]; } PqChunkWork;
/* Page header scratch becomes a resumable gather window once parsing ends. */
typedef struct {
    uint64_t type_id, lists, max_def, empty, has_dict, limit, begin, need, stop, prefetch;
    uint64_t rows, in_list, total, data_n, str_n, list_n, src_off, src_n;
    uint64_t phase, cell, cursor, written, first, kept, base_rows, pending, indexed, width;
} PqwWindow;
typedef struct {
    int64_t kind, raw, compressed, n, enc, def, rep, rows, nulls;
    uint32_t crc, flags;
    uint64_t head_len;
    int64_t status;
    PqwWindow window;
    uint8_t scratch[216];
    struct { uint64_t dst, src, n; } copy[7];
    uint64_t copies;
} PqPageWork;
typedef struct {
    int64_t status, rec_status;
    uint64_t kind, header_pos, body_size, rows, nodes_off, nodes_len, bufs_off, bufs_len;
    uint8_t scratch[128];
} PqaMsgWork;
typedef struct {
    int64_t status;
    uint64_t ncols, blocks_off, blocks_len, schema_pos;
    uint8_t scratch[216];
    PqColDesc cols[PQ_COLS];
} PqaSchemaWork;
typedef struct {
    uint64_t data_off, data_len, str_off, str_len, list_off, list_len;
    uint32_t sw, lw;
    uint64_t count, nulls;
} PqaViewOut;
typedef struct { uint8_t scratch[1600]; PqaViewOut views[PQ_COLS]; } PqaViewsWork;
typedef struct {
    int64_t status;
    uint64_t col;
    PqMode mode;
    FpHash alg;
    uint64_t seed, buckets;
    union {
        double a[8];
        FpDenseCol cfg;
    };
} PqaProjOut;
typedef PqaProjOut PqProject;

/* Verify contiguous four-field runs as well as the mixed-width boundaries. */
_Static_assert(PQ_COLS == 64 && PQ_NAME == 128 && PQ_GROUPS == 65536 && PQ_CELLS == (8u << 20) &&
                   PQ_ARROW_BODY == (256u << 20) && PQ_BAD == 0 && PQ_I32 == 1 && PQ_I64 == 2 && PQ_F32 == 3 &&
                   PQ_F64 == 4 && PQ_BYTES == 5 && PQ_OK == 0 && PQ_INVALID == 1 && PQ_SCHEMA == 5 && PQ_TYPE == 6 &&
                   PQ_CODEC == 7 && PQ_NULL == 9 && PQ_VERSION == 10 && PQ_GROUP_LIMIT == 11 && PQ_ARROW_LIMIT == 14 &&
                   PQ_EXTERNAL == 15 && PQ_ARROW_LAYOUT == 16 && PP_RAW == 0 && PP_DENSE == 1 && PP_PREP == 2 &&
                   PP_IDS == 3 && PP_MOD == 4 && PP_HASH == 5 && FP_MUR32 == 0 && FP_MUR128 == 1 && FP_XXH64 == 2,
               "Parquet/Arrow enums and limits");
#define PQ_AT(t, f, off) (offsetof(t, f) == (off))
#define PQ_FOUR(t, off, step, a, b, c, d) \
    (PQ_AT(t, a, off) && PQ_AT(t, b, off + step) && PQ_AT(t, c, off + 2 * step) && PQ_AT(t, d, off + 3 * step))
_Static_assert(sizeof(PqwWindow) == 224 && PQ_FOUR(PqwWindow, 0, 8, type_id, lists, max_def, empty) &&
                   PQ_FOUR(PqwWindow, 32, 8, has_dict, limit, begin, need) &&
                   PQ_FOUR(PqwWindow, 64, 8, stop, prefetch, rows, in_list) &&
                   PQ_FOUR(PqwWindow, 96, 8, total, data_n, str_n, list_n) &&
                   PQ_FOUR(PqwWindow, 128, 8, src_off, src_n, phase, cell) &&
                   PQ_FOUR(PqwWindow, 160, 8, cursor, written, first, kept) &&
                   PQ_FOUR(PqwWindow, 192, 8, base_rows, pending, indexed, width),
               "page window ABI");
_Static_assert(sizeof(PqColDesc) == 96 && PQ_FOUR(PqColDesc, 0, 8, name_off, name_len, p0_off, p0_len) &&
                   PQ_FOUR(PqColDesc, 32, 8, p1_off, p1_len, p2_off, p2_len) &&
                   PQ_FOUR(PqColDesc, 64, 4, type_id, list_w, depth, def) && PQ_AT(PqColDesc, empty_lv, 80) &&
                   PQ_AT(PqColDesc, arrow_null, 84) && PQ_AT(PqColDesc, bits, 88) && sizeof(PqGroup) == 32 &&
                   PQ_FOUR(PqGroup, 0, 8, row, rows, meta_off, meta_len) && sizeof(PqFooterIO) == 40 &&
                   PQ_AT(PqFooterIO, status, 0) && PQ_FOUR(PqFooterIO, 8, 8, ncols, ngroups, total_rows, groups_off) &&
                   sizeof(PqFooterWork) == 7136 && PQ_AT(PqFooterWork, hdr, 0) && PQ_AT(PqFooterWork, scratch, 40) &&
                   PQ_AT(PqFooterWork, cols, 992),
               "schema and footer ABI");
_Static_assert(sizeof(PqChunkReq) == 40 && PQ_FOUR(PqChunkReq, 0, 8, col_idx, col_type, g_rows, data_end) &&
                   PQ_AT(PqChunkReq, start_off, 32) && sizeof(PqChunk) == 64 &&
                   PQ_FOUR(PqChunk, 0, 8, codec, type, cells, size) &&
                   PQ_FOUR(PqChunk, 32, 8, data, dict, external, status) && sizeof(PqChunkWork) == 832 &&
                   PQ_AT(PqChunkWork, req, 0) && PQ_AT(PqChunkWork, col, 40) && PQ_AT(PqChunkWork, out, 136) &&
                   PQ_AT(PqChunkWork, scratch, 200) && sizeof(PqPageWork) == 712 &&
                   PQ_FOUR(PqPageWork, 0, 8, kind, raw, compressed, n) &&
                   PQ_FOUR(PqPageWork, 32, 8, enc, def, rep, rows) && PQ_AT(PqPageWork, nulls, 64) &&
                   PQ_AT(PqPageWork, crc, 72) && PQ_AT(PqPageWork, flags, 76) && PQ_AT(PqPageWork, head_len, 80) &&
                   PQ_AT(PqPageWork, status, 88) && PQ_AT(PqPageWork, window, 96) && PQ_AT(PqPageWork, scratch, 320) &&
                   PQ_AT(PqPageWork, copy, 536) && PQ_AT(PqPageWork, copy[1], 560) && PQ_AT(PqPageWork, copies, 704),
               "chunk and page ABI");
_Static_assert(sizeof(PqaMsgWork) == 208 && PQ_FOUR(PqaMsgWork, 0, 8, status, rec_status, kind, header_pos) &&
                   PQ_AT(PqaMsgWork, body_size, 32) && PQ_AT(PqaMsgWork, rows, 40) && PQ_AT(PqaMsgWork, scratch, 80) &&
                   PQ_FOUR(PqaMsgWork, 48, 8, nodes_off, nodes_len, bufs_off, bufs_len) &&
                   sizeof(PqaSchemaWork) == 6400 && PQ_AT(PqaSchemaWork, status, 0) &&
                   PQ_FOUR(PqaSchemaWork, 8, 8, ncols, blocks_off, blocks_len, schema_pos) &&
                   PQ_AT(PqaSchemaWork, scratch, 40) && PQ_AT(PqaSchemaWork, cols, 256) && sizeof(PqaViewOut) == 72 &&
                   PQ_FOUR(PqaViewOut, 0, 8, data_off, data_len, str_off, str_len) &&
                   PQ_AT(PqaViewOut, list_off, 32) && PQ_AT(PqaViewOut, list_len, 40) && PQ_AT(PqaViewOut, sw, 48) &&
                   PQ_AT(PqaViewOut, lw, 52) && PQ_AT(PqaViewOut, count, 56) && PQ_AT(PqaViewOut, nulls, 64) &&
                   sizeof(PqaViewsWork) == 6208 && PQ_AT(PqaViewsWork, scratch, 0) &&
                   PQ_AT(PqaViewsWork, views, 1600) && sizeof(PqaProjOut) == 104 && PQ_AT(PqaProjOut, status, 0) &&
                   PQ_AT(PqaProjOut, col, 8) && PQ_AT(PqaProjOut, mode, 16) && PQ_AT(PqaProjOut, alg, 20) &&
                   PQ_AT(PqaProjOut, seed, 24) && PQ_AT(PqaProjOut, buckets, 32) && PQ_AT(PqaProjOut, a, 40),
               "Arrow and projection ABI");
_Static_assert(sizeof(FpHash) == 4 && sizeof(PqMode) == 4 && PQ_MEMORY == 268435456 && PQ_PAGE == 67108864 &&
                   PQ_PAGE_LIMIT == 13 && PQ_ENCODING == 8 && PQ_META_LIMIT == 12 && PQ_WINDOW == 65536 &&
                   PQ_PREFETCH == 8388608 && PQ_BATCH == 1048576,
               "projection batch ABI");
#undef PQ_FOUR
#undef PQ_AT

#ifndef ALIEN_ML_HAVE_W7A_LEAVES
#error "ext/ml/rt_parquet_ops.h requires -DALIEN_ML_HAVE_W7A_LEAVES + rt_parquet_{wire,arrow}_leaves.o"
#endif
#define PQ_RO const uint8_t *, int64_t
#define PQ_RW uint8_t *, int64_t
extern int64_t pq_as_snappy(PQ_RO, PQ_RW);
extern int64_t pq_as_grow_cap(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t pq_as_page_buf_plan(int64_t, int64_t, int64_t, int64_t, PQ_RW);
extern int64_t pq_as_plain_plan(PQ_RO, PQ_RW);
extern int64_t pq_as_window_finish(PQ_RO);
extern int64_t pqw_page_body(PQ_RO, PQ_RO, PQ_RO, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t pqw_decode_page(PQ_RW, PQ_RO, PQ_RO, PQ_RO, PQ_RO, PQ_RW, PQ_RW, PQ_RW);
extern int64_t pq_as_parse_footer_meta(PQ_RO, PQ_RW);
extern int64_t pq_as_parse_footer_groups(PQ_RO, PQ_RW, PQ_RW);
extern int64_t pq_as_index_group_chunks(PQ_RO, PQ_RW, PQ_RW, int64_t);
extern int64_t pq_as_parse_chunk(PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqw_page_extent(PQ_RO, int64_t, PQ_RW);
extern int64_t pqa_as_arrow_parse_msg(PQ_RO, int64_t, int64_t, PQ_RW);
extern int64_t pqa_as_arrow_parse_schema(PQ_RO, PQ_RW);
extern int64_t pqa_as_arrow_parse_footer(PQ_RO, PQ_RW);
extern int64_t pqa_as_open_probe(int64_t, int64_t, PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_as_arrow_msg_hdr(PQ_RO, int64_t, int64_t, PQ_RW);
extern int64_t pqa_as_arrow_block_check(PQ_RO, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, PQ_RW);
extern int64_t pqa_record_views(PQ_RO, PQ_RO, PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_csr_plan(PQ_RO, PQ_RW, int64_t, int64_t, int64_t, int64_t);
extern int64_t pqa_csr_bytes(PQ_RO, PQ_RO, int64_t, PQ_RO, PQ_RW);
extern int64_t pqa_as_emit_offsets(PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_as_emit_int_proj(PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_project_column(PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_as_parse_hex_path(PQ_RO, PQ_RW);
extern int64_t pqa_batch_plan(PQ_RO, PQ_RO, PQ_RO, int64_t, int64_t, int64_t, PQ_RW);
extern int64_t pqa_as_match_verb(PQ_RO);
extern int64_t pqa_as_format_schema(int64_t, PQ_RO, int64_t, PQ_RO, PQ_RW);
extern int64_t pqa_as_err_code(int64_t, int64_t, int64_t);
extern int64_t pqa_as_parse_cmd(int64_t, PQ_RO, PQ_RW, PQ_RW);
#undef PQ_RO
#undef PQ_RW
#define PQ_SPAN(b) pq_nn((b).p), (int64_t)(b).n
#define PQ_OUT(x) (uint8_t *)&(x), (int64_t)sizeof(x)

static inline const uint8_t *pq_nn(const uint8_t *p) { return p ? p : (const uint8_t *)""; }
static uint64_t pq_word(const uint8_t *p, unsigned w) { return w == 4 ? fp_le32(p) : fp_le64(p); }

typedef struct { uint8_t *p; size_t n, cap; } PqBuf;
typedef struct { PqBuf data, str, list; size_t prefetch; } PqCache;
typedef struct { uint64_t pos, rows, cells; bool has_data, in_list; } PqPosition;
typedef struct {
    PqChunk chunk;
    PqPosition first, anchor, resume, next;
    PqCache dict, window;
    uint64_t begin, end;
    bool initialized, has_dict, dict_cached, ready;
} PqDecode;
typedef struct {
    PqSpan data, str, list;
    unsigned sw, lw;
    uint64_t count;
    bool nulls;
} PqView;
typedef struct {
    int fd;
    bool arrow;
    uint64_t id, rows;
    size_t cols, ngroups, capgroups, cached, used, dict_used, data_end, file_size, input_at, prefetch_cap;
    PqColDesc col[PQ_COLS];
    uint64_t chunk_offs[PQ_COLS];
    bool chunk_offs_valid;
    PqGroup *groups;
    PqDecode decode[PQ_COLS];
    PqView views[PQ_COLS];
    PqBuf meta, input, raw;
    const void *owner;
} PqReader;

static PqStatus pq_group(PqReader *r, uint64_t rows, size_t at) {
    if (rows > INT64_MAX - r->rows || r->ngroups == PQ_GROUPS) return PQ_GROUP_LIMIT;
    if (r->ngroups == r->capgroups) {
        size_t cap = r->capgroups ? r->capgroups * 2 : 16;
        PqGroup *p = realloc(r->groups, cap * sizeof(*p));
        if (!p) return PQ_ALLOC;
        r->groups = p;
        r->capgroups = cap;
    }
    r->groups[r->ngroups++] = (PqGroup){r->rows, rows, at, 0};
    r->rows += rows;
    return PQ_OK;
}
static void pq_buf_free(PqReader *r, PqBuf *b) {
    r->used -= b->cap;
    free(b->p);
    *b = (PqBuf){0};
}
static void pq_cache_free(PqReader *r, PqCache *c) {
    pq_buf_free(r, &c->data);
    pq_buf_free(r, &c->str);
    pq_buf_free(r, &c->list);
}
static void pq_clear(PqReader *r) {
    for (size_t i = 0; i < r->cols; ++i) {
        pq_cache_free(r, &r->decode[i].dict);
        pq_cache_free(r, &r->decode[i].window);
        r->decode[i] = (PqDecode){0};
    }
    r->dict_used = 0;
    r->prefetch_cap = PQ_PREFETCH;
}
static void pq_destroy(PqReader *r) {
    pq_clear(r);
    free(r->groups);
    pq_buf_free(r, &r->meta);
    pq_buf_free(r, &r->input);
    pq_buf_free(r, &r->raw);
    if (r->file_size) close(r->fd);
    *r = (PqReader){0};
}
static bool pq_grow(PqReader *r, PqBuf *b, size_t extra, size_t ceiling) {
    int64_t cap = pq_as_grow_cap((int64_t)b->n, (int64_t)b->cap, (int64_t)r->used, (int64_t)extra, (int64_t)ceiling);
    if (cap <= 0) return cap == 0;
    uint8_t *p = realloc(b->p, (size_t)cap);
    if (!p) return false;
    r->used += (size_t)cap - b->cap;
    b->cap = (size_t)cap;
    b->p = p;
    return true;
}
static PqStatus pq_read(const PqReader *r, size_t at, void *dst, size_t n) {
    if (at > r->file_size || n > r->file_size - at) return PQ_INVALID;
    uint8_t *p = dst;
    while (n) {
        ssize_t got = pread(r->fd, p, n, (off_t)at);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return got ? PQ_IO : PQ_CHANGED;
        at += (size_t)got;
        p += got;
        n -= (size_t)got;
    }
    return PQ_OK;
}
static PqStatus pq_load(PqReader *r, PqBuf *b, size_t at, size_t n) {
    b->n = 0;
    if (!pq_grow(r, b, n, PQ_MEMORY)) return PQ_ALLOC;
    PqStatus s = pq_read(r, at, b->p, n);
    if (s == PQ_OK) b->n = n;
    return s;
}
static inline bool pq_append(PqReader *r, PqCache *a, PqBuf *b, const void *p, size_t n) {
    if (!n) return true;
    if (__builtin_expect(n > b->cap - b->n, 0)) {
        size_t other = a->data.cap + a->str.cap + a->list.cap - b->cap;
        size_t ceiling = a->prefetch && other <= a->prefetch ? a->prefetch - other : PQ_MEMORY;
        if (!pq_grow(r, b, n, ceiling)) return false;
    }
    memcpy(b->p + b->n, p, n);
    b->n += n;
    return true;
}
static bool pq_offset(PqReader *r, PqCache *a, PqBuf *b, uint64_t x) {
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
    x = __builtin_bswap64(x);
#endif
    return pq_append(r, a, b, &x, sizeof(x));
}

static PqStatus pq_footer(PqReader *r) {
    PqFooterWork fw = {0};
    PqStatus s = (PqStatus)pq_as_parse_footer_meta(PQ_SPAN(r->meta), PQ_OUT(fw));
    if (s != PQ_OK) return s;
    r->cols = fw.hdr.ncols;
    memcpy(r->col, fw.cols, r->cols * sizeof(*r->col));
    r->rows = fw.hdr.total_rows;
    size_t ng = fw.hdr.ngroups;
    if (ng) {
        r->groups = malloc(ng * sizeof(*r->groups));
        if (!r->groups) return PQ_ALLOC;
        if (pq_as_parse_footer_groups(PQ_SPAN(r->meta), (uint8_t *)r->groups, ng * sizeof(*r->groups), PQ_OUT(fw)))
            return PQ_INVALID;
        r->ngroups = r->capgroups = ng;
    }
    return PQ_OK;
}

static PqView pq_view(PqType t, const PqCache *a) {
    uint64_t n = t == PQ_BYTES ? a->str.n / 8 - 1 : a->data.n / pq_width(t);
    return (PqView){
        {a->data.p, a->data.n}, {a->str.p, a->str.n}, {a->list.p, a->list.n}, 8, a->list.n ? 8u : 0u, n, false};
}

/* Yield to the owner only for growth or bulk copies. No borrowed output pointer
 * survives realloc, and a retry resumes after the last validated level or id. */
static PqStatus pq_decode_page(PqReader *r, const PqColDesc *c, PqPageWork *p, PqSpan levels, PqSpan vals, PqDecode *d,
                               PqPosition *pos, uint64_t limit, uint64_t begin, uint64_t need, uint64_t *end,
                               uint64_t *count) {
    bool dict = (p->flags & 8u) != 0;
    PqCache *dst = dict ? &d->dict : &d->window;
    PqBuf *data = &dst->data, *str = &dst->str, *list = &dst->list;
    /* Plain non-nested payloads and dictionaries are bulk copies; strings validate per-item lengths. */
    if (dict || (!p->enc && !c->list_w && !c->def)) {
        int64_t pio[8] = {c->type_id, dict,           (int64_t)vals.n, (int64_t)pos->rows,
                          (int64_t)limit, (int64_t)begin, (int64_t)*end,   c->empty_lv};
        int64_t pr = pq_as_plain_plan((const uint8_t *)p, sizeof(*p), PQ_OUT(pio));
        if (pr == 1) return PQ_INVALID;
        if (pr == 0) {
            if (pio[1] && !pq_append(r, dst, data, vals.p + pio[0], (size_t)pio[1])) return PQ_ALLOC;
            *count += (uint64_t)pio[2];
            if (!dict) pos->rows = (uint64_t)pio[3];
            return PQ_OK;
        }
        if (dict && !pq_offset(r, dst, str, 0)) return PQ_ALLOC;
        uint64_t rows = pos->rows;
        for (int64_t i = 0; i < p->n; ++i, ++rows) {
            if ((!dict && rows >= limit) || vals.n < 4) return PQ_INVALID;
            size_t len = fp_le32(vals.p);
            if (len > vals.n - 4) return PQ_INVALID;
            if (!dict && rows >= need && rows < *end && data->n + str->n >= dst->prefetch) *end = rows;
            if (dict || (rows >= begin && rows < *end)) {
                if (!pq_append(r, dst, data, vals.p + 4, len) || !pq_offset(r, dst, str, data->n)) return PQ_ALLOC;
                if (!dict) ++*count;
            }
            vals.p += 4 + len;
            vals.n -= 4 + len;
        }
        if (vals.n) return PQ_INVALID;
        if (!dict) {
            pos->rows = (uint64_t)pio[3];
            if (pio[4] >= 0) pos->in_list = pio[4] != 0;
        }
        return PQ_OK;
    }
    const PqBuf *dd = &d->dict.data, *ds = &d->dict.str;
    PqwWindow *q = &p->window;
    *q = (PqwWindow){.type_id = c->type_id,
                     .lists = c->list_w != 0,
                     .max_def = c->def,
                     .empty = c->empty_lv,
                     .has_dict = d->has_dict,
                     .limit = limit,
                     .begin = begin,
                     .need = need,
                     .stop = *end,
                     .prefetch = dst->prefetch,
                     .rows = pos->rows,
                     .in_list = pos->in_list,
                     .total = *count};
    for (;;) {
        q->data_n = data->n;
        q->str_n = str->n;
        q->list_n = list->n;
        int64_t rc = pqw_decode_page(PQ_OUT(*p), PQ_SPAN(levels), PQ_SPAN(vals), PQ_SPAN(*dd), PQ_SPAN(*ds), data->p,
                                     data->cap, str->p, str->cap, list->p, list->cap);
        if (rc > 0) return (PqStatus)rc;
        if (rc == -4) { /* No nulls: the page is a required column after its level prefix. */
            PqColDesc flat = {.type_id = PQ_BYTES, .empty_lv = c->empty_lv > c->def};
            vals = (PqSpan){vals.p ? vals.p + q->cursor : NULL, vals.n - q->cursor};
            PqPageWork page = *p;
            page.rep = page.def = 0;
            return pq_decode_page(r, &flat, &page, levels, vals, d, pos, limit, begin, need, end, count);
        }
        data->n = q->data_n;
        str->n = q->str_n;
        list->n = q->list_n;
        const uint8_t *src = q->indexed ? dd->p : vals.p;
        for (uint64_t i = 0; i < p->copies; ++i) memcpy(data->p + p->copy[i].dst, src + p->copy[i].src, p->copy[i].n);
        if (rc == -5) continue;
        if (rc == -2) {
            if (!pq_offset(r, dst, list, q->total)) return PQ_ALLOC;
        } else if (rc) {
            if (q->src_n && !pq_append(r, dst, data, src + q->src_off, q->src_n)) return PQ_ALLOC;
            if (rc == -3) break;
            if (c->type_id == PQ_BYTES && !pq_offset(r, dst, str, data->n)) return PQ_ALLOC;
        } else {
            break;
        }
    }
    pos->rows = q->rows;
    pos->in_list = q->in_list != 0;
    *end = q->stop;
    *count = q->total;
    return PQ_OK;
}

static PqStatus pq_chunk_init(PqReader *r, PqGroup g, size_t index, PqDecode *d) {
    PqChunkWork cw = {
        .req = {index, (uint64_t)r->col[index].type_id, g.rows, r->data_end,
                r->chunk_offs_valid ? (int64_t)r->chunk_offs[index] : -1},
        .col = r->col[index],
    };
    PqStatus s = (PqStatus)pq_as_parse_chunk(r->meta.p + g.meta_off, g.meta_len, PQ_SPAN(r->meta), PQ_OUT(cw));
    if (s != PQ_OK) return s;
    d->chunk = cw.out;
    uint64_t start = (uint64_t)(cw.out.dict >= 0 ? cw.out.dict : cw.out.data);
    d->first = d->anchor = d->resume = d->next = (PqPosition){.pos = start};
    d->initialized = true;
    return PQ_OK;
}

static PqStatus pq_page_bytes(PqReader *r, size_t at, size_t n, PqSpan *out) {
    PqBuf *b = &r->input;
    int64_t bp[4];
    int64_t hit = pq_as_page_buf_plan((int64_t)at, (int64_t)n, (int64_t)r->input_at, (int64_t)b->n, PQ_OUT(bp));
    if (hit < 0) return PQ_INVALID;
    if (hit == 1) {
        *out = (PqSpan){b->p + bp[0], n};
        return PQ_OK;
    }
    if (bp[1] && bp[0]) memmove(b->p, b->p + bp[0], (size_t)bp[1]);
    b->n = (size_t)bp[1];
    r->input_at = at;
    if (!pq_grow(r, b, (size_t)bp[3], PQ_MEMORY)) return PQ_ALLOC;
    PqStatus s = pq_read(r, (size_t)bp[2], b->p + b->n, (size_t)bp[3]);
    if (s != PQ_OK) return s;
    b->n = n;
    *out = (PqSpan){b->p, n};
    return PQ_OK;
}

static PqStatus pq_load_page(PqReader *r, size_t at, size_t limit, PqPageWork *p, PqSpan *body, uint64_t *next) {
    size_t available = limit - at, max = available < PQ_PAGE ? available : PQ_PAGE;
    size_t n = available <= (1u << 20) ? available : 4096;
    PqSpan bytes;
    for (;;) {
        PqStatus s = pq_page_bytes(r, at, n, &bytes);
        if (s != PQ_OK) return s;
        int64_t size = pqw_page_extent(bytes.p, bytes.n, available, (uint8_t *)p, sizeof(*p));
        if (size < 0) return (PqStatus)-size;
        if (size) {
            if ((size_t)size > n && (s = pq_page_bytes(r, at, size, &bytes)) != PQ_OK) return s;
            *body = (PqSpan){bytes.p + p->head_len, (size_t)p->compressed};
            *next = at + size;
            return PQ_OK;
        }
        n = n > max / 2 ? max : n * 2;
    }
}

static PqStatus pq_decode_window(PqReader *r, PqGroup g, size_t index, uint64_t begin, uint64_t need, uint64_t end,
                                 size_t prefetch) {
    PqDecode *d = &r->decode[index];
    const PqColDesc *col = &r->col[index];
    if (!d->initialized) {
        PqStatus s = pq_chunk_init(r, g, index, d);
        if (s != PQ_OK) return s;
    }
    PqChunk m = d->chunk;
    uint64_t start = (uint64_t)(m.dict >= 0 ? m.dict : m.data), limit = start + (uint64_t)m.size;
    PqPosition pos = d->first;
    if (d->anchor.rows <= begin && d->anchor.pos > pos.pos) pos = d->anchor;
    if (d->resume.rows <= begin && d->resume.pos > pos.pos) pos = d->resume;
    if (d->next.rows <= begin && d->next.pos > pos.pos) pos = d->next;
    PqPosition anchor = pos, resume = pos, next = pos, target = pos;
    bool reload = d->first.pos > start && !d->has_dict;
    if (reload) pos = (PqPosition){.pos = start};
    PqCache *dst = &d->window;
    dst->data.n = dst->str.n = dst->list.n = 0;
    dst->prefetch = col->list_w || col->type_id == PQ_BYTES ? prefetch : 0;
    if (col->type_id == PQ_BYTES && !pq_offset(r, dst, &dst->str, 0)) return PQ_ALLOC;
    uint64_t count = 0;
    while (pos.pos < limit) {
        PqPageWork p;
        PqSpan body = {0};
        uint64_t at = pos.pos;
        if (!reload) {
            if (pos.rows <= begin) anchor = pos;
            if (pos.rows <= need) resume = pos;
            if (pos.rows <= end) next = pos;
        }
        PqStatus s = pq_load_page(r, (size_t)at, (size_t)limit, &p, &body, &pos.pos);
        if (s != PQ_OK) return s;
        int64_t layout = pqw_page_body(body.p, body.n, (const uint8_t *)&p, sizeof(p), (const uint8_t *)&m, sizeof(m),
                                       at, pos.cells, pos.has_data, d->has_dict, reload ? d->first.pos : 0);
        if (layout < 0) return (PqStatus)-layout;
        if (p.kind == 1) continue;
        bool is_dict = (p.flags & 8u) != 0;
        size_t prefix = (uint32_t)layout, raw = (size_t)p.raw - prefix;
        PqSpan lev = {body.p, prefix}, input = {body.p + prefix, body.n - prefix};
        if (layout >> 32) {
            r->raw.n = 0;
            if (!pq_grow(r, &r->raw, raw ? raw : 1, PQ_MEMORY)) return PQ_ALLOC;
            if (!pq_as_snappy(input.p, input.n, r->raw.p, raw)) return PQ_INVALID;
            input = (PqSpan){r->raw.p, raw};
        }
        s = pq_decode_page(r, col, &p, (p.flags & 4u) ? lev : input, input, d, &pos, g.rows, begin, need, &end, &count);
        if (s != PQ_OK) {
            if (is_dict) pq_cache_free(r, &d->dict);
            return s;
        }
        if (is_dict) {
            d->has_dict = true;
            if (reload) {
                pos = target;
                reload = false;
            } else {
                d->first = anchor = resume = next = pos;
            }
        } else {
            pos.cells += (uint64_t)p.n;
            pos.has_data = true;
            if (pos.rows == need) resume = pos;
            if (pos.rows == end) next = pos;
            if (end < g.rows && (pos.rows > end || (!col->list_w && pos.rows == end))) break;
        }
    }
    int64_t wf[13] = {(int64_t)pos.pos, (int64_t)limit, (int64_t)pos.rows,    (int64_t)g.rows, (int64_t)pos.cells,
                      m.cells,          m.dict,         d->has_dict,          col->list_w != 0, (int64_t)dst->list.n,
                      (int64_t)begin,   (int64_t)end,   (int64_t)count};
    if (pq_as_window_finish((const uint8_t *)wf, sizeof(wf))) return PQ_INVALID;
    if (col->list_w && !pq_offset(r, dst, &dst->list, count)) return PQ_ALLOC;
    d->anchor = anchor;
    d->resume = resume;
    d->next = next;
    d->begin = begin;
    d->end = end;
    d->ready = true;
    return PQ_OK;
}

static void pq_drop_window(PqReader *r, PqDecode *d) {
    pq_cache_free(r, &d->window);
    d->ready = false;
}

static PqStatus pq_decode(PqReader *r, PqGroup g, size_t index, uint64_t begin, uint64_t need, uint64_t end,
                          size_t prefetch) {
    PqDecode *d = &r->decode[index];
    if (d->ready && d->begin <= begin && need <= d->end) return PQ_OK;
    d->ready = false;
    if (prefetch > r->prefetch_cap) prefetch = r->prefetch_cap;
    if (!prefetch) end = need;
    PqStatus s = pq_decode_window(r, g, index, begin, need, end, prefetch);
    if (s == PQ_ALLOC) {
        r->prefetch_cap = prefetch / 2;
        size_t used = r->used;
        for (size_t i = 0; i < r->cols; ++i) pq_drop_window(r, &r->decode[i]);
        if (need < end || r->used < used) s = pq_decode_window(r, g, index, begin, need, need, 0);
    }
    if (s != PQ_OK) pq_drop_window(r, d);
    if (d->has_dict && !d->dict_cached) {
        size_t bytes = d->dict.data.cap + d->dict.str.cap;
        if (bytes <= PQ_DICT_CACHE - r->dict_used) {
            r->dict_used += bytes;
            d->dict_cached = true;
        } else {
            pq_cache_free(r, &d->dict);
            d->has_dict = false;
        }
    }
    return s;
}

typedef struct {
    size_t next, meta_size, body_at, body_size;
    PqaMsgWork msg;
} PqMessage;

static PqStatus pq_arrow_message(PqReader *r, PqBuf *buf, size_t at, PqMessage *m) {
    size_t limit = r->data_end;
    uint8_t pfx[8];
    int64_t pl = 4;
    if (at > limit || limit - at < 4) return PQ_INVALID;
    PqStatus s = pq_read(r, at, pfx, 4);
    if (s != PQ_OK) return s;
    if (fp_le32(pfx) == UINT32_MAX) {
        if (limit - at < 8 || (s = pq_read(r, at + 4, pfx + 4, 4)) != PQ_OK) return s ? s : PQ_INVALID;
        pl = 8;
    }
    int64_t ho[3];
    int64_t hr = pqa_as_arrow_msg_hdr(pfx, pl, (int64_t)at, (int64_t)limit, PQ_OUT(ho));
    if (hr < 0) return (PqStatus)-hr;
    memset(m, 0, sizeof(*m));
    m->next = (size_t)ho[0];
    if (hr == 0) return PQ_OK;
    if ((s = pq_load(r, buf, (size_t)ho[0], (size_t)ho[1])) != PQ_OK) return s;
    m->body_at = (size_t)ho[2];
    if ((s = (PqStatus)pqa_as_arrow_parse_msg(PQ_SPAN(*buf), limit, m->body_at, PQ_OUT(m->msg))) != PQ_OK) return s;
    m->meta_size = m->body_at - at;
    m->body_size = (size_t)m->msg.body_size;
    m->next = m->body_at + m->body_size;
    return PQ_OK;
}

/* Files have a length-prefixed footer; an Arrow stream starts with its schema message. */
static PqStatus pq_open_metadata(PqReader *r) {
    size_t size = r->file_size, magic = r->arrow ? 6 : 4;
    uint8_t head[6], tail[10];
    int64_t po[2];
    if (size < (r->arrow ? magic : 12u)) return PQ_INVALID;
    PqStatus s = pq_read(r, 0, head, magic);
    if (s != PQ_OK) return s;
    int64_t pr = pqa_as_open_probe(r->arrow, (int64_t)size, head, (int64_t)magic, NULL, 0, PQ_OUT(po));
    if (pr < 0) return (PqStatus)-pr;
    bool file = pr == 1;
    PqaSchemaWork sw = {0};
    PqMessage m;
    size_t end = 8;
    if (file) {
        if ((s = pq_read(r, (size_t)po[0], tail, (size_t)po[1])) != PQ_OK) return s;
        pr = pqa_as_open_probe(r->arrow, (int64_t)size, head, (int64_t)magic, tail, po[1], PQ_OUT(po));
        if (pr < 0) return (PqStatus)-pr;
        r->data_end = (size_t)po[0];
        if ((s = pq_load(r, &r->meta, r->data_end, (size_t)po[1])) != PQ_OK) return s;
        if (!r->arrow) return pq_footer(r);
        s = (PqStatus)pqa_as_arrow_parse_footer(PQ_SPAN(r->meta), PQ_OUT(sw));
    } else {
        r->data_end = size;
        if ((s = pq_arrow_message(r, &r->meta, 0, &m)) != PQ_OK) return s;
        if (m.msg.kind != 1 || m.body_size) return PQ_INVALID;
        sw.schema_pos = m.msg.header_pos;
        end = m.next;
        s = (PqStatus)pqa_as_arrow_parse_schema(PQ_SPAN(r->meta), PQ_OUT(sw));
    }
    if (s != PQ_OK) return s;
    r->cols = sw.ncols;
    memcpy(r->col, sw.cols, r->cols * sizeof(*r->col));
    for (size_t i = 0; file ? i < sw.blocks_len : end < size; i += 24) {
        int64_t at64 = (int64_t)end;
        if (file && pqa_as_arrow_block_check(PQ_SPAN(r->meta), (int64_t)(sw.blocks_off + i), 0, (int64_t)end,
                                             (int64_t)r->data_end, 0, 0, PQ_OUT(at64)) < 0)
            return PQ_INVALID;
        if ((s = pq_arrow_message(r, &r->raw, (size_t)at64, &m)) != PQ_OK) return s;
        if (!m.msg.kind) return !file && m.next == size ? PQ_OK : PQ_INVALID;
        if (file && pqa_as_arrow_block_check(PQ_SPAN(r->meta), (int64_t)(sw.blocks_off + i), 1, 0, 0,
                                             (int64_t)m.meta_size, (int64_t)m.body_size, NULL, 0) < 0)
            return PQ_INVALID;
        if (m.msg.rec_status != PQ_OK) return (PqStatus)m.msg.rec_status;
        if ((s = pq_group(r, m.msg.rows, (size_t)at64)) != PQ_OK) return s;
        end = m.next;
    }
    return PQ_OK;
}

static PqStatus pq_arrow_views(PqReader *r, PqGroup g) {
    r->cached = SIZE_MAX;
    PqMessage m;
    PqStatus s = pq_arrow_message(r, &r->raw, g.meta_off, &m);
    if (s != PQ_OK) return s;
    if (m.msg.rec_status != PQ_OK) return (PqStatus)m.msg.rec_status;
    if (m.msg.rows != g.rows || m.msg.nodes_off == UINT64_MAX || m.msg.bufs_off == UINT64_MAX) return PQ_INVALID;
    if ((s = pq_load(r, &r->input, m.body_at, m.body_size)) != PQ_OK) return s;
    PqaViewsWork vw;
    if (pqa_record_views(PQ_SPAN(r->raw), PQ_SPAN(r->input), (const uint8_t *)r->col, r->cols * sizeof(*r->col),
                         (const uint8_t *)&m.msg, sizeof(m.msg), PQ_OUT(vw)))
        return PQ_INVALID;
    const uint8_t *bp = r->input.p;
    for (size_t i = 0; i < r->cols; ++i) {
        if (r->col[i].arrow_null) continue;
        const PqaViewOut *vo = &vw.views[i];
        r->views[i] = (PqView){{bp ? bp + vo->data_off : NULL, (size_t)vo->data_len},
                               {bp ? bp + vo->str_off : NULL, (size_t)vo->str_len},
                               {bp ? bp + vo->list_off : NULL, (size_t)vo->list_len},
                               vo->sw,
                               vo->lw,
                               vo->count,
                               vo->nulls != 0};
    }
    return PQ_OK;
}

static bool pq_projection(const PqColDesc *cm, size_t ncols, const char *text, size_t tlen, PqProject *p,
                          PqStatus *status) {
    *p = (PqProject){0};
    int64_t rc =
        pqa_project_column((const uint8_t *)text, (int64_t)tlen, (const uint8_t *)cm, ncols * sizeof(*cm), PQ_OUT(*p));
    if (rc != 0) {
        if (rc == PQ_TYPE) *status = PQ_TYPE;
        return false;
    }
    if (p->mode == PP_PREP) {
        const double *a = p->a;
        double scale = a[4] == 2 ? a[6] - a[5] : a[6];
        if (a[4] && (!isfinite(scale) || scale < 0)) return false;
        p->cfg = (FpDenseCol){a[0], a[1], a[2], a[5], fmax(scale, a[7]), a[3] != 0, a[4] != 0};
    }
    return true;
}

static int64_t pq_signed(uint64_t bits, unsigned w) {
    if (w == 4) return bits <= INT32_MAX ? (int64_t)bits : (int64_t)bits - (INT64_C(1) << 32);
    return bits <= INT64_MAX ? (int64_t)bits : -1 - (int64_t)(UINT64_MAX - bits);
}

static double pq_number(PqType t, uint64_t bits) {
    if (t == PQ_F32) return rt_f32_from_bits((uint32_t)bits);
    if (t == PQ_F64) return rt_f64_from_bits(bits);
    return (double)pq_signed(bits, pq_width(t));
}

static bool pq_scalar_range(PqView v, size_t start, size_t n, unsigned w) {
    size_t cells = v.data.n / w;
    return !v.lw && start <= v.count && n <= v.count - start && start <= cells && n <= cells - start;
}

/* Dense numeric-to-f32 conversion stays in hardware C casts (avoiding software FP in freestanding leaves). */
static bool pq_emit_dense(PqType t, PqView v, const PqProject *p, size_t start, size_t n, float *out, size_t stride) {
    unsigned w = pq_width(t);
    if (t == PQ_BYTES || t == PQ_BAD || !pq_scalar_range(v, start, n, w)) return false;
    if (!n) return true;
    const uint8_t *src = v.data.p + start * w;
    if (p->mode == PP_DENSE) {
        if (t == PQ_F32) {
            for (size_t i = 0; i < n; ++i) {
                uint32_t b = fp_le32(src + i * 4);
                memcpy(out + i * stride, &b, 4);
            }
            return true;
        }
        if (t == PQ_I32) {
            for (size_t i = 0; i < n; ++i) {
                uint32_t u = fp_le32(src + i * 4);
                int32_t iv;
                memcpy(&iv, &u, 4);
                out[i * stride] = (float)iv;
            }
            return true;
        }
        if (t == PQ_I64) {
            for (size_t i = 0; i < n; ++i) {
                uint64_t u = fp_le64(src + i * 8);
                int64_t iv;
                memcpy(&iv, &u, 8);
                out[i * stride] = (float)iv;
            }
            return true;
        }
        for (size_t i = 0; i < n; ++i) {
            double x = rt_f64_from_bits(fp_le64(src + i * 8));
            if (isfinite(x) && (x > FLT_MAX || x < -FLT_MAX)) return false;
            out[i * stride] = (float)x;
        }
        return true;
    }
    FpDenseCol c = p->cfg;
    for (size_t i = 0; i < n; ++i) {
        double x = pq_number(t, pq_word(src + i * w, w));
        if (!isfinite(x)) x = c.fill;
        if (x < c.lo) x = c.lo;
        if (x > c.hi) x = c.hi;
        if (c.log) x = log1p(x > 0 ? x : 0);
        if (c.norm) x = (x - c.center) / c.denom;
        if (!isfinite(x) || x > FLT_MAX || x < -FLT_MAX) return false;
        out[i * stride] = (float)x;
    }
    return true;
}

typedef struct {
    RtState *st;
    size_t bytes, count;
    int slots[1 + 2 * PQ_COLS];
} PqOutputs;

static void *pq_tensor(PqOutputs *o, RtDtype dt, size_t n, uint64_t *h) {
    unsigned w = dt == DT_F32 || dt == DT_I32 ? 4 : 8;
    if (n > (PQ_MEMORY - o->bytes) / w || o->count == 1 + 2 * PQ_COLS) return NULL;
    char err[128];
    int slot = rt_alloc_slot_ex(o->st, dt, (int64_t)n, false, h, err, sizeof(err));
    if (slot < 0) return NULL;
    o->slots[o->count++] = slot;
    o->bytes += n * w;
    return o->st->slots[slot].host_ptr;
}

static void pq_outputs_free(PqOutputs *o) {
    while (o->count) rt_free_slot_idx(o->st, o->slots[--o->count]);
}

static PqStatus pq_emit(PqOutputs *o, PqType t, PqView v, const PqProject *p, size_t start, size_t n, uint64_t *val,
                        size_t *count, uint64_t *off) {
    unsigned w = pq_width(t);
    if (p->mode == PP_RAW) {
        if (t == PQ_BYTES || t == PQ_BAD || !n || !pq_scalar_range(v, start, n, w)) return PQ_INVALID;
        RtDtype dt = t == PQ_F32 ? DT_F32 : t == PQ_F64 ? DT_F64 : t == PQ_I32 ? DT_I32 : DT_I64;
        void *out = pq_tensor(o, dt, n, val);
        if (!out) return PQ_ALLOC;
        const uint8_t *src = v.data.p + start * w;
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
        memcpy(out, src, n * w);
#else
        for (size_t i = 0; i < n; ++i) {
            uint64_t raw = pq_word(src + i * w, w);
            if (w == 4) {
                uint32_t b = (uint32_t)raw;
                memcpy((uint8_t *)out + i * w, &b, 4);
            } else {
                memcpy((uint8_t *)out + i * w, &raw, 8);
            }
        }
#endif
        *count = n;
        return PQ_OK;
    }
    /* Contiguous PqaOffReq and PqaIntProjReq, joined on the validated range. */
    uint64_t plan[12] = {v.lw, start, n, 0, 0, t == PQ_BYTES ? 0 : w, p->mode, p->alg, 0, 0, p->seed, p->buckets};
    int64_t size = pqa_csr_plan(PQ_SPAN(v.list), PQ_OUT(plan), v.count, v.data.n, v.sw, v.str.n);
    if (t == PQ_BAD || size < 0) return PQ_INVALID;
    *count = size;
    uint8_t *values = pq_tensor(o, DT_I64, *count, val);
    uint8_t *offsets = pq_tensor(o, DT_I64, n + 1, off);
    if (!values || !offsets) return PQ_ALLOC;
    if (!pqa_as_emit_offsets(PQ_SPAN(v.list), (const uint8_t *)plan, 40, offsets, (n + 1) * 8)) return PQ_INVALID;
    if (!size) return PQ_OK;
    const uint8_t *req = (const uint8_t *)(plan + 5);
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
    if (p->mode == PP_IDS && w == 8 && t != PQ_BYTES) {
        memcpy(values, v.data.p + plan[3] * 8, *count * 8);
        return PQ_OK;
    }
#endif
    bool ok = t == PQ_BYTES ? pqa_csr_bytes(PQ_SPAN(v.data), PQ_SPAN(v.str), v.sw, req, 56, values, *count * 8)
                            : pqa_as_emit_int_proj(PQ_SPAN(v.data), req, 56, values, *count * 8);
    return ok ? PQ_OK : PQ_INVALID;
}

static PqReader pq_readers[PQ_OPEN_MAX];
static uint64_t pq_next_id = 1;

static void pq_cleanup(void) {
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i) pq_destroy(&pq_readers[i]);
}

static void pq_cleanup_owner(const void *owner) {
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i)
        if (pq_readers[i].id && pq_readers[i].owner == owner) pq_destroy(&pq_readers[i]);
}

static PqStatus pq_open_ref(PqReader *r, bool arrow, const RtPathRef *ref) {
    int fd = rt_pg_open_read(ref);
    if (fd < 0) return PQ_IO;
    struct stat sb;
    if (fstat(fd, &sb) || !S_ISREG(sb.st_mode) || sb.st_size <= 0 || (uintmax_t)sb.st_size > PTRDIFF_MAX) {
        close(fd);
        return PQ_INVALID;
    }
    r->fd = fd;
    r->file_size = (size_t)sb.st_size;
    r->arrow = arrow;
    r->cached = SIZE_MAX;
    PqStatus s = pq_open_metadata(r);
    if (s != PQ_OK) pq_destroy(r);
    return s;
}

static void pq_error(int fd, uint64_t req, PqStatus s, bool arrow, bool opening) {
    static const char *const k_codes[4] = {"ERR_INVALID_ARG", "ERR_ALLOC", "ERR_IO", "ERR_UNSUPPORTED"};
    static const char *const k_msgs[18] = {
        "invalid columnar file metadata",
        "invalid column data, selected value or batch range",
        "columnar reader allocation or 256 MiB memory limit",
        "cannot open or read columnar input",
        "columnar input changed size while open",
        "unsupported columnar schema shape, byte order or column count",
        "unsupported column type",
        "unsupported Parquet codec (only UNCOMPRESSED and SNAPPY)",
        "unsupported Parquet page encoding",
        "null value in a projected scalar or list item",
        "unsupported columnar file version",
        "columnar row-group/RecordBatch count or total row limit exceeded",
        "columnar metadata exceeds 64 MiB",
        "Parquet page exceeds 64 MiB or 8,388,608 cells",
        "Arrow RecordBatch exceeds 256 MiB or 8,388,608 rows",
        "external or encrypted Parquet column chunks are unsupported",
        "Arrow IPC dictionaries or variadic buffers are unsupported",
        "unsupported Arrow IPC compression codec",
    };
    int64_t ec = pqa_as_err_code((int64_t)s, arrow, opening);
    send_err(fd, req, 0, k_codes[ec >> 8], k_msgs[ec & 255]);
}

static void pq_batch_reply(RtState *st, int fd, uint64_t req, PqReader *r, uint64_t row, uint64_t want,
                           const PqProject *proj, size_t nproj) {
    struct stat sb;
    PqStatus s = fstat(r->fd, &sb) ? PQ_IO : (uintmax_t)sb.st_size != r->file_size ? PQ_CHANGED : PQ_OK;
    if (s != PQ_OK) {
        pq_error(fd, req, s, r->arrow, false);
        return;
    }
    if (row == r->rows) {
        send_ok(fd, req, "0 0 0");
        return;
    }
    uint64_t plan[5];
    int64_t group = pqa_batch_plan((const uint8_t *)r->groups, r->ngroups * sizeof(PqGroup), (const uint8_t *)r->col,
                                   r->cols * sizeof(*r->col), (const uint8_t *)proj, nproj * sizeof(*proj), row, want,
                                   r->arrow, PQ_OUT(plan));
    if (group < 0) {
        pq_error(fd, req, PQ_INVALID, r->arrow, false);
        return;
    }
    size_t lo = (size_t)group, offset = plan[0], left = plan[1], n = plan[2], d = plan[3], prefetch = plan[4];
    PqGroup g = r->groups[lo];
    PqOutputs outputs = {.st = st};
    if (lo != r->cached) {
        if (r->arrow) {
            if ((s = pq_arrow_views(r, g)) != PQ_OK) goto error;
        } else {
            pq_clear(r);
            uint8_t sc[552];
            r->chunk_offs_valid =
                pq_as_index_group_chunks(r->meta.p + g.meta_off, (int64_t)g.meta_len, (uint8_t *)r->chunk_offs,
                                         (int64_t)(r->cols * sizeof(uint64_t)), sc, (int64_t)sizeof(sc),
                                         (int64_t)r->cols) == 0;
        }
        r->cached = lo;
    }
    uint64_t dense = 0;
    float *matrix = NULL;
    if (d) {
        matrix = pq_tensor(&outputs, DT_F32, n * d, &dense);
        if (!matrix) {
            s = PQ_ALLOC;
            goto error;
        }
    }
    char out[64 + PQ_COLS * 64];
    size_t used = (size_t)snprintf(out, sizeof(out), "%zu %" PRIu64 " %zu", n, dense, d);
    size_t j = 0;
    for (size_t i = 0; i < nproj; ++i) {
        size_t index = proj[i].col;
        PqType t = r->col[index].type_id;
        size_t begin = (size_t)offset;
        if (r->arrow) {
            if (r->views[index].nulls) {
                s = PQ_NULL;
                goto error;
            }
        } else {
            s = pq_decode(r, g, index, offset, offset + n, offset + left, prefetch);
            if (s != PQ_OK) goto error;
            begin = (size_t)(offset - r->decode[index].begin);
        }
        PqView v = r->arrow ? r->views[index] : pq_view(t, &r->decode[index].window);
        if (proj[i].mode == PP_DENSE || proj[i].mode == PP_PREP) {
            if (!pq_emit_dense(t, v, &proj[i], begin, n, matrix + j++, d)) {
                s = PQ_INVALID;
                goto error;
            }
        } else {
            uint64_t h, off = 0;
            size_t count;
            if ((s = pq_emit(&outputs, t, v, &proj[i], begin, n, &h, &count, &off)) != PQ_OK) goto error;
            used += (size_t)snprintf(out + used, sizeof(out) - used, " %" PRIu64 " %zu %" PRIu64, h, count, off);
        }
    }
    send_ok(fd, req, out);
    return;
error:
    pq_outputs_free(&outputs);
    pq_error(fd, req, s, r->arrow, false);
}

RT_NOINLINE static bool pq_dispatch(RtState *st, int fd, uint64_t req, const char *verb, char *rest) {
    int64_t vid = pqa_as_match_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid == 0) return false;
    bool arrow = vid > 4;
    int op = (int)(arrow ? vid - 4 : vid); /* 1=OPEN, 2=SCHEMA, 3=CLOSE, 4=READ_BATCH */
    if (st->is_cuda) {
        send_err(fd, req, 0, "ERR_UNSUPPORTED", "columnar reader requires a CPU session");
        return true;
    }
    uint64_t hdr[4] = {0};
    char path[4096];
    int64_t cr = pqa_as_parse_cmd(op, (const uint8_t *)pq_nn((const uint8_t *)rest), rest ? (int64_t)strlen(rest) : 0,
                                  PQ_OUT(hdr), op == 1 ? (uint8_t *)path : NULL, op == 1 ? (int64_t)sizeof(path) : 0);
    if (cr < 0) goto args;
    if (op == 1) {
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
            send_err(fd, req, 0, pcode, pmsg);
            return true;
        }
        for (size_t i = 0; i < PQ_OPEN_MAX; ++i)
            if (!pq_readers[i].id) {
                PqStatus s = pq_open_ref(&pq_readers[i], arrow, &ref);
                rt_pg_release(&ref);
                if (s != PQ_OK) {
                    pq_error(fd, req, s, arrow, true);
                } else {
                    pq_readers[i].id = pq_next_id++;
                    pq_readers[i].owner = g_rt_reg_owner;
                    send_ok_u64(fd, req, pq_readers[i].id);
                }
                return true;
            }
        rt_pg_release(&ref);
        send_err(fd, req, 0, "ERR_ALLOC", "too many open columnar readers");
        return true;
    }
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i) {
        PqReader *r = &pq_readers[i];
        if (r->id != hdr[0] || r->arrow != arrow || r->owner != g_rt_reg_owner) continue;
        if (op == 3) {
            pq_destroy(r);
            send_ok(fd, req, NULL);
            return true;
        }
        if (op == 2) {
            char out[64 + PQ_COLS * (PQ_NAME * 2 + 32)];
            if (pqa_as_format_schema((int64_t)r->rows, (const uint8_t *)r->col, (int64_t)(r->cols * sizeof(*r->col)),
                                     (int64_t)r->cols, PQ_SPAN(r->meta), (uint8_t *)out, (int64_t)sizeof(out)) < 0)
                goto args;
            send_ok(fd, req, out);
            return true;
        }
        if (cr != 0 || hdr[1] > r->rows) goto args;
        PqProject proj[PQ_COLS];
        size_t nproj = 0;
        const char *q = rest + hdr[3];
        while (*q) {
            while (*q == ' ' || *q == '\t') ++q;
            if (!*q) break;
            const char *s0 = q;
            while (*q && *q != ' ' && *q != '\t') ++q;
            PqStatus s = PQ_INVALID;
            if (nproj >= PQ_COLS || !pq_projection(r->col, r->cols, s0, (size_t)(q - s0), &proj[nproj++], &s)) {
                if (s == PQ_INVALID) goto args;
                pq_error(fd, req, s, arrow, false);
                return true;
            }
        }
        pq_batch_reply(st, fd, req, r, hdr[1], hdr[2], proj, nproj);
        return true;
    }
    send_err(fd, req, 0, "ERR_STALE_HANDLE", "unknown columnar reader");
    return true;
args:
    send_err(fd, req, 0, "ERR_INVALID_ARG", "invalid columnar command or projection");
    return true;
}
#undef PQ_SPAN
#undef PQ_OUT
#endif
