#ifndef ALIEN_ML_RT_PARQUET_OPS_H
#define ALIEN_ML_RT_PARQUET_OPS_H

#include <stddef.h>

/* Native CPU columnar input. Files must remain immutable while open. Positional
 * reads turn a short read into an error rather than a fault in mapped memory.
 * Output tensors own their storage and survive CLOSE. Wire/Thrift/Snappy/RLE/
 * CRC-32/Arrow FlatBuffers/hashing/projection logic executes in zero-UND
 * freestanding Typed Alien-S leaves (rt_parquet_{wire,arrow}_leaves.aln). */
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
typedef struct {
    PqSpan s;
    bool bad;
} PqCursor;
typedef enum { PQ_BAD = 0, PQ_I32 = 1, PQ_I64 = 2, PQ_F32 = 3, PQ_F64 = 4, PQ_BYTES = 5 } PqType;
static const char *const pq_types[] = {"unsupported", "i32", "i64", "f32", "f64", "bytes"};
static unsigned pq_width(PqType t) {
    return t == PQ_I32 || t == PQ_F32 ? 4 : 8;
}

typedef enum {
    PQ_OK = 0,
    PQ_INVALID = 1,
    PQ_ALLOC = 2,
    PQ_IO = 3,
    PQ_CHANGED = 4,
    PQ_SCHEMA = 5,
    PQ_TYPE = 6,
    PQ_CODEC = 7,
    PQ_ENCODING = 8,
    PQ_NULL = 9,
    PQ_VERSION = 10,
    PQ_GROUP_LIMIT = 11,
    PQ_META_LIMIT = 12,
    PQ_PAGE_LIMIT = 13,
    PQ_ARROW_LIMIT = 14,
    PQ_EXTERNAL = 15,
    PQ_ARROW_LAYOUT = 16
} PqStatus;
typedef enum { PP_RAW = 0, PP_DENSE = 1, PP_PREP = 2, PP_IDS = 3, PP_MOD = 4, PP_HASH = 5 } PqMode;

/* Pinned flat C-ABI structs shared with rt_parquet_{wire,arrow}_leaves.aln. */
typedef struct {
    uint64_t pos, end, p_off, p_len, left, bit_pos, repeated, remaining;
    uint32_t width, flags;
} PqRunState;
typedef struct {
    uint64_t cur_pos, cur_end, max_lv, n_vals;
    uint32_t is_v2, bad_in;
    int64_t v2_bytes;
} PqLevelsReq;
typedef struct {
    uint64_t n_vals, max_def, reject_null, out_present;
} PqDefScanIO;
typedef struct {
    uint64_t name_off, name_len, p0_off, p0_len, p1_off, p1_len, p2_off, p2_len;
    uint32_t type_id, list_w, depth, def, empty_lv, arrow_null;
    uint64_t bits;
} PqColDesc;
typedef struct {
    uint64_t row, rows, meta_off, meta_len;
} PqGroupDesc;
typedef struct {
    int64_t status;
    uint64_t ncols, ngroups, total_rows, groups_off;
} PqFooterIO;
typedef struct {
    PqFooterIO hdr;
    uint8_t scratch[952];
    PqColDesc cols[PQ_COLS];
} PqFooterWork;
typedef struct {
    uint64_t col_idx, col_type, g_rows, data_end;
    int64_t start_off;
} PqChunkReq;
typedef struct {
    int64_t codec, type, cells, size, data, dict, external, status;
} PqChunk;
typedef struct {
    PqChunkReq req;
    PqColDesc col;
    PqChunk out;
    uint8_t scratch[632];
} PqChunkWork;
typedef struct {
    int64_t kind, raw, compressed, n, enc, def, rep, rows, nulls;
    uint32_t crc, flags;
    uint64_t head_len;
    int64_t status;
    uint8_t scratch[616];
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
    uint64_t nodes_off, nodes_len, bufs_off, bufs_len, ncols, g_rows;
    int64_t status;
    uint64_t pad;
} PqaViewsReq;
typedef struct {
    uint32_t type_id, list_w, depth, arrow_null;
    uint64_t bits;
} PqaColMini;
typedef struct {
    uint64_t data_off, data_len, str_off, str_len, list_off, list_len;
    uint32_t sw, lw;
    uint64_t count, nulls;
} PqaViewOut;
typedef struct {
    PqaViewsReq req;
    PqaColMini cols[PQ_COLS];
    PqaViewOut views[PQ_COLS];
} PqaViewsWork;
typedef struct {
    uint64_t lw, start, n, first, last;
} PqaOffReq;
typedef struct {
    uint64_t w, mode, alg, first, last, seed, buckets;
} PqaIntProjReq;
typedef struct {
    int64_t status;
    uint64_t col;
    uint32_t mode, alg;
    uint64_t seed, buckets, a[8];
} PqaProjOut;
typedef struct {
    uint64_t row, rows;
    PqSpan meta;
    size_t at;
} PqGroup;

_Static_assert(PQ_COLS == 64 && PQ_NAME == 128 && PQ_GROUPS == 65536 && PQ_CELLS == (8u << 20) &&
                   PQ_ARROW_BODY == (256u << 20) && PQ_BAD == 0 && PQ_I32 == 1 && PQ_I64 == 2 && PQ_F32 == 3 &&
                   PQ_F64 == 4 && PQ_BYTES == 5 && PQ_OK == 0 && PQ_INVALID == 1 && PQ_SCHEMA == 5 && PQ_TYPE == 6 &&
                   PQ_CODEC == 7 && PQ_NULL == 9 && PQ_VERSION == 10 && PQ_GROUP_LIMIT == 11 && PQ_ARROW_LIMIT == 14 &&
                   PQ_EXTERNAL == 15 && PQ_ARROW_LAYOUT == 16 && PP_RAW == 0 && PP_DENSE == 1 && PP_PREP == 2 &&
                   PP_IDS == 3 && PP_MOD == 4 && PP_HASH == 5 && FP_MUR32 == 0 && FP_MUR128 == 1 && FP_XXH64 == 2,
               "Parquet/Arrow enums and limits");
_Static_assert(sizeof(PqRunState) == 72 && offsetof(PqRunState, pos) == 0 && offsetof(PqRunState, end) == 8 &&
                   offsetof(PqRunState, p_off) == 16 && offsetof(PqRunState, p_len) == 24 &&
                   offsetof(PqRunState, left) == 32 && offsetof(PqRunState, bit_pos) == 40 &&
                   offsetof(PqRunState, repeated) == 48 && offsetof(PqRunState, remaining) == 56 &&
                   offsetof(PqRunState, width) == 64 && offsetof(PqRunState, flags) == 68 &&
                   sizeof(PqLevelsReq) == 48 && offsetof(PqLevelsReq, cur_pos) == 0 &&
                   offsetof(PqLevelsReq, cur_end) == 8 && offsetof(PqLevelsReq, max_lv) == 16 &&
                   offsetof(PqLevelsReq, n_vals) == 24 && offsetof(PqLevelsReq, is_v2) == 32 &&
                   offsetof(PqLevelsReq, bad_in) == 36 && offsetof(PqLevelsReq, v2_bytes) == 40 &&
                   sizeof(PqDefScanIO) == 32 && offsetof(PqDefScanIO, n_vals) == 0 &&
                   offsetof(PqDefScanIO, max_def) == 8 && offsetof(PqDefScanIO, reject_null) == 16 &&
                   offsetof(PqDefScanIO, out_present) == 24 && sizeof(PqColDesc) == 96 &&
                   offsetof(PqColDesc, name_off) == 0 && offsetof(PqColDesc, name_len) == 8 &&
                   offsetof(PqColDesc, p0_off) == 16 && offsetof(PqColDesc, p0_len) == 24 &&
                   offsetof(PqColDesc, p1_off) == 32 && offsetof(PqColDesc, p1_len) == 40 &&
                   offsetof(PqColDesc, p2_off) == 48 && offsetof(PqColDesc, p2_len) == 56 &&
                   offsetof(PqColDesc, type_id) == 64 && offsetof(PqColDesc, list_w) == 68 &&
                   offsetof(PqColDesc, depth) == 72 && offsetof(PqColDesc, def) == 76 &&
                   offsetof(PqColDesc, empty_lv) == 80 && offsetof(PqColDesc, arrow_null) == 84 &&
                   offsetof(PqColDesc, bits) == 88 && sizeof(PqGroupDesc) == 32 &&
                   offsetof(PqGroupDesc, row) == 0 && offsetof(PqGroupDesc, rows) == 8 &&
                   offsetof(PqGroupDesc, meta_off) == 16 && offsetof(PqGroupDesc, meta_len) == 24 &&
                   sizeof(PqFooterIO) == 40 && offsetof(PqFooterIO, status) == 0 && offsetof(PqFooterIO, ncols) == 8 &&
                   offsetof(PqFooterIO, ngroups) == 16 && offsetof(PqFooterIO, total_rows) == 24 &&
                   offsetof(PqFooterIO, groups_off) == 32 && sizeof(PqFooterWork) == 7136 &&
                   offsetof(PqFooterWork, hdr) == 0 && offsetof(PqFooterWork, scratch) == 40 &&
                   offsetof(PqFooterWork, cols) == 992 && sizeof(PqChunkReq) == 40 &&
                   offsetof(PqChunkReq, col_idx) == 0 && offsetof(PqChunkReq, col_type) == 8 &&
                   offsetof(PqChunkReq, g_rows) == 16 && offsetof(PqChunkReq, data_end) == 24 &&
                   offsetof(PqChunkReq, start_off) == 32 && sizeof(PqChunk) == 64 &&
                   offsetof(PqChunk, codec) == 0 && offsetof(PqChunk, type) == 8 && offsetof(PqChunk, cells) == 16 &&
                   offsetof(PqChunk, size) == 24 && offsetof(PqChunk, data) == 32 && offsetof(PqChunk, dict) == 40 &&
                   offsetof(PqChunk, external) == 48 && offsetof(PqChunk, status) == 56 &&
                   sizeof(PqChunkWork) == 832 && offsetof(PqChunkWork, req) == 0 && offsetof(PqChunkWork, col) == 40 &&
                   offsetof(PqChunkWork, out) == 136 && offsetof(PqChunkWork, scratch) == 200 &&
                   sizeof(PqPageWork) == 712 && offsetof(PqPageWork, kind) == 0 && offsetof(PqPageWork, raw) == 8 &&
                   offsetof(PqPageWork, compressed) == 16 && offsetof(PqPageWork, n) == 24 &&
                   offsetof(PqPageWork, enc) == 32 && offsetof(PqPageWork, def) == 40 &&
                   offsetof(PqPageWork, rep) == 48 && offsetof(PqPageWork, rows) == 56 &&
                   offsetof(PqPageWork, nulls) == 64 && offsetof(PqPageWork, crc) == 72 &&
                   offsetof(PqPageWork, flags) == 76 && offsetof(PqPageWork, head_len) == 80 &&
                   offsetof(PqPageWork, status) == 88 && offsetof(PqPageWork, scratch) == 96 &&
                   sizeof(PqaMsgWork) == 208 && offsetof(PqaMsgWork, status) == 0 &&
                   offsetof(PqaMsgWork, rec_status) == 8 && offsetof(PqaMsgWork, kind) == 16 &&
                   offsetof(PqaMsgWork, header_pos) == 24 && offsetof(PqaMsgWork, body_size) == 32 &&
                   offsetof(PqaMsgWork, rows) == 40 && offsetof(PqaMsgWork, nodes_off) == 48 &&
                   offsetof(PqaMsgWork, nodes_len) == 56 && offsetof(PqaMsgWork, bufs_off) == 64 &&
                   offsetof(PqaMsgWork, bufs_len) == 72 && offsetof(PqaMsgWork, scratch) == 80 &&
                   sizeof(PqaSchemaWork) == 6400 && offsetof(PqaSchemaWork, status) == 0 &&
                   offsetof(PqaSchemaWork, ncols) == 8 && offsetof(PqaSchemaWork, blocks_off) == 16 &&
                   offsetof(PqaSchemaWork, blocks_len) == 24 && offsetof(PqaSchemaWork, schema_pos) == 32 &&
                   offsetof(PqaSchemaWork, scratch) == 40 && offsetof(PqaSchemaWork, cols) == 256 &&
                   sizeof(PqaViewsReq) == 64 &&
                   offsetof(PqaViewsReq, nodes_off) == 0 && offsetof(PqaViewsReq, nodes_len) == 8 &&
                   offsetof(PqaViewsReq, bufs_off) == 16 && offsetof(PqaViewsReq, bufs_len) == 24 &&
                   offsetof(PqaViewsReq, ncols) == 32 && offsetof(PqaViewsReq, g_rows) == 40 &&
                   offsetof(PqaViewsReq, status) == 48 && offsetof(PqaViewsReq, pad) == 56 &&
                   sizeof(PqaColMini) == 24 &&
                   offsetof(PqaColMini, type_id) == 0 && offsetof(PqaColMini, list_w) == 4 &&
                   offsetof(PqaColMini, depth) == 8 && offsetof(PqaColMini, arrow_null) == 12 &&
                   offsetof(PqaColMini, bits) == 16 && sizeof(PqaViewOut) == 72 &&
                   offsetof(PqaViewOut, data_off) == 0 && offsetof(PqaViewOut, data_len) == 8 &&
                   offsetof(PqaViewOut, str_off) == 16 && offsetof(PqaViewOut, str_len) == 24 &&
                   offsetof(PqaViewOut, list_off) == 32 && offsetof(PqaViewOut, list_len) == 40 &&
                   offsetof(PqaViewOut, sw) == 48 && offsetof(PqaViewOut, lw) == 52 &&
                   offsetof(PqaViewOut, count) == 56 && offsetof(PqaViewOut, nulls) == 64 &&
                   sizeof(PqaViewsWork) == 6208 && offsetof(PqaViewsWork, req) == 0 &&
                   offsetof(PqaViewsWork, cols) == 64 && offsetof(PqaViewsWork, views) == 1600 &&
                   sizeof(PqaOffReq) == 40 &&
                   offsetof(PqaOffReq, lw) == 0 && offsetof(PqaOffReq, start) == 8 && offsetof(PqaOffReq, n) == 16 &&
                   offsetof(PqaOffReq, first) == 24 && offsetof(PqaOffReq, last) == 32 &&
                   sizeof(PqaIntProjReq) == 56 && offsetof(PqaIntProjReq, w) == 0 &&
                   offsetof(PqaIntProjReq, mode) == 8 && offsetof(PqaIntProjReq, alg) == 16 &&
                   offsetof(PqaIntProjReq, first) == 24 && offsetof(PqaIntProjReq, last) == 32 &&
                   offsetof(PqaIntProjReq, seed) == 40 && offsetof(PqaIntProjReq, buckets) == 48 &&
                   sizeof(PqaProjOut) == 104 && offsetof(PqaProjOut, status) == 0 && offsetof(PqaProjOut, col) == 8 &&
                   offsetof(PqaProjOut, mode) == 16 && offsetof(PqaProjOut, alg) == 20 &&
                   offsetof(PqaProjOut, seed) == 24 && offsetof(PqaProjOut, buckets) == 32 &&
                   offsetof(PqaProjOut, a) == 40 && sizeof(PqGroup) == 40 && offsetof(PqGroup, row) == 0 &&
                   offsetof(PqGroup, rows) == 8 && offsetof(PqGroup, meta) == 16 && offsetof(PqGroup, at) == 32,
               "Parquet/Arrow leaf ABI layouts");

#ifndef ALIEN_ML_HAVE_W7A_LEAVES
#error "ext/ml/rt_parquet_ops.h requires -DALIEN_ML_HAVE_W7A_LEAVES + rt_parquet_{wire,arrow}_leaves.o"
#endif
extern int64_t pq_as_snappy(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len);
extern int64_t pq_as_crc32(const uint8_t *body, int64_t len);
extern int64_t pq_as_run_init(uint8_t *st, int64_t st_len, const uint8_t *src, int64_t src_len, uint8_t *req,
                              int64_t req_len);
extern int64_t pq_as_run_next(uint8_t *st, int64_t st_len, const uint8_t *src, int64_t src_len);
extern int64_t pq_as_run_end(const uint8_t *st, int64_t st_len);
extern int64_t pq_as_run_scan_def(uint8_t *st, int64_t st_len, const uint8_t *src, int64_t src_len, uint8_t *io,
                                  int64_t io_len);
extern int64_t pq_as_parse_footer_meta(const uint8_t *meta, int64_t m_len, uint8_t *io, int64_t io_len);
extern int64_t pq_as_parse_footer_groups(const uint8_t *meta, int64_t m_len, uint8_t *groups, int64_t g_len,
                                         uint8_t *io, int64_t io_len);
extern int64_t pq_as_index_group_chunks(const uint8_t *gm, int64_t gm_len, uint8_t *offs_out, int64_t o_len,
                                        uint8_t *sc, int64_t sc_len, int64_t ncols);
extern int64_t pq_as_parse_chunk(const uint8_t *gm, int64_t gm_len, const uint8_t *mb, int64_t mb_len, uint8_t *io,
                                 int64_t io_len);
extern int64_t pq_as_parse_page_hdr(const uint8_t *bytes, int64_t len, uint8_t *out, int64_t out_len);
extern int64_t pqa_as_arrow_parse_msg(const uint8_t *buf, int64_t len, int64_t data_end, int64_t body_at, uint8_t *io,
                                      int64_t io_len);
extern int64_t pqa_as_arrow_parse_schema(const uint8_t *buf, int64_t len, uint8_t *io, int64_t io_len);
extern int64_t pqa_as_arrow_parse_footer(const uint8_t *meta, int64_t len, uint8_t *io, int64_t io_len);
extern int64_t pqa_as_arrow_validate_views(const uint8_t *hdr, int64_t h_len, const uint8_t *body, int64_t b_len,
                                           uint8_t *io, int64_t io_len);
extern int64_t pqa_as_hash_bytes_bucket(const uint8_t *p, int64_t len, int64_t alg, int64_t seed, int64_t buckets);
extern int64_t pqa_as_emit_offsets(const uint8_t *list_buf, int64_t l_len, const uint8_t *req, int64_t r_len,
                                   uint8_t *out_offs, int64_t o_len);
extern int64_t pqa_as_emit_int_proj(const uint8_t *data_buf, int64_t d_len, const uint8_t *req, int64_t r_len,
                                    uint8_t *out_vals, int64_t o_len);
extern int64_t pqa_as_parse_projection(const uint8_t *tok, int64_t t_len, const uint8_t *cm, int64_t cm_len,
                                       uint8_t *out, int64_t o_len);
extern int64_t pqa_as_parse_hex_path(const uint8_t *hex, int64_t h_len, uint8_t *out, int64_t o_len);
extern int64_t pqa_as_find_group(const uint8_t *groups, int64_t g_len, int64_t ngroups, int64_t row);
extern int64_t pqa_as_match_verb(const uint8_t *verb, int64_t v_len);

static inline const uint8_t *pq_nn(const uint8_t *p) {
    return p ? p : (const uint8_t *)"";
}
static bool pq_span(PqSpan src, uint64_t off, uint64_t len, PqSpan *dst) {
    if (off > src.n || len > src.n - off) return false;
    *dst = (PqSpan){off ? src.p + (size_t)off : src.p, (size_t)len};
    return true;
}
static PqSpan pq_take(PqCursor *c, uint64_t n) {
    PqSpan s = {0};
    if (c->bad || !pq_span(c->s, 0, n, &s)) {
        c->bad = true;
        return s;
    }
    if (s.n) c->s.p += s.n;
    c->s.n -= s.n;
    return s;
}
static uint64_t pq_word(const uint8_t *p, unsigned w) {
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
    if (w == 8) {
        uint64_t x;
        memcpy(&x, p, 8);
        return x;
    }
    if (w == 4) {
        uint32_t x;
        memcpy(&x, p, 4);
        return x;
    }
#endif
    return fp_le(p, w);
}
static uint64_t pq_get(PqCursor *c, unsigned w) {
    PqSpan s = pq_take(c, w);
    return s.p ? pq_word(s.p, w) : 0;
}

typedef struct {
    PqSpan name;
    PqType type;
    unsigned list, depth, def, empty;
    uint64_t bits;
    bool arrow_null;
} PqColumn;
typedef struct {
    uint8_t *p;
    size_t n, cap;
} PqBuf;
typedef struct {
    PqBuf data, str, list;
    size_t prefetch;
} PqCache;
typedef struct {
    uint64_t pos, rows, cells;
    bool has_data, in_list;
} PqPosition;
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
    PqColumn col[PQ_COLS];
    PqColDesc col_desc[PQ_COLS];
    uint32_t col_proj_meta[PQ_COLS * 2];
    uint64_t chunk_offs[PQ_COLS];
    bool chunk_offs_valid;
    PqGroup *groups;
    PqDecode decode[PQ_COLS];
    PqView views[PQ_COLS];
    PqBuf meta, input, raw;
    const void *owner;
} PqReader;

static PqStatus pq_group(PqReader *r, uint64_t rows, PqSpan meta, size_t at) {
    if (rows > INT64_MAX - r->rows || r->ngroups == PQ_GROUPS) return PQ_GROUP_LIMIT;
    if (r->ngroups == r->capgroups) {
        size_t cap = r->capgroups ? r->capgroups * 2 : 16;
        PqGroup *p = realloc(r->groups, cap * sizeof(*p));
        if (!p) return PQ_ALLOC;
        r->groups = p;
        r->capgroups = cap;
    }
    r->groups[r->ngroups++] = (PqGroup){r->rows, rows, meta, at};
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
    if (extra > PQ_MEMORY - b->n) return false;
    size_t need = b->n + extra;
    if (need <= b->cap) return true;
    size_t cap = b->cap ? b->cap * 2 : 64;
    if (cap < need) cap = need;
    if (b->cap <= ceiling && cap > ceiling) cap = need > ceiling ? need : ceiling;
    if (cap - b->cap > PQ_MEMORY - r->used) cap = need;
    if (cap - b->cap > PQ_MEMORY - r->used) return false;
    uint8_t *p = realloc(b->p, cap);
    if (!p) return false;
    r->used += cap - b->cap;
    b->cap = cap;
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
static bool pq_append(PqReader *r, PqCache *a, PqBuf *b, const void *p, size_t n) {
    if (!n) return true;
    if (n > b->cap - b->n) {
        size_t other = a->data.cap + a->str.cap + a->list.cap - b->cap;
        size_t ceiling = a->prefetch && other <= a->prefetch ? a->prefetch - other : PQ_MEMORY;
        if (!pq_grow(r, b, n, ceiling)) return false;
    }
    memcpy(b->p + b->n, p, n);
    b->n += n;
    return true;
}
static bool pq_offset(PqReader *r, PqCache *a, PqBuf *b, uint64_t x) {
    uint8_t raw[8];
    for (unsigned i = 0; i < 8; ++i) raw[i] = (uint8_t)(x >> (i * 8));
    return pq_append(r, a, b, raw, 8);
}

static void pq_cols_from_descs(PqReader *r, const PqColDesc *descs, size_t ncols) {
    r->cols = ncols;
    for (size_t i = 0; i < ncols; ++i) {
        r->col_desc[i] = descs[i];
        r->col_proj_meta[2 * i] = descs[i].type_id;
        r->col_proj_meta[2 * i + 1] = descs[i].list_w;
        r->col[i] = (PqColumn){.name = {r->meta.p + descs[i].name_off, (size_t)descs[i].name_len},
                               .type = (PqType)descs[i].type_id,
                               .list = descs[i].list_w,
                               .depth = descs[i].depth,
                               .def = descs[i].def,
                               .empty = descs[i].empty_lv,
                               .bits = descs[i].bits,
                               .arrow_null = descs[i].arrow_null != 0};
    }
}

static PqStatus pq_footer(PqReader *r) {
    size_t size = r->file_size;
    if (size < 12) return PQ_INVALID;
    uint8_t head[4], tail[8];
    PqStatus s = pq_read(r, 0, head, sizeof(head));
    if (s != PQ_OK || (s = pq_read(r, size - sizeof(tail), tail, sizeof(tail))) != PQ_OK) return s;
    if (memcmp(head, "PAR1", 4) || memcmp(tail + 4, "PAR1", 4)) return PQ_INVALID;
    size_t n = (size_t)pq_word(tail, 4);
    if (!n || n > size - 12) return PQ_INVALID;
    if (n > PQ_PAGE) return PQ_META_LIMIT;
    r->data_end = size - 8 - n;
    if ((s = pq_load(r, &r->meta, r->data_end, n)) != PQ_OK) return s;
    PqFooterWork fw;
    memset(&fw, 0, sizeof(fw));
    s = (PqStatus)pq_as_parse_footer_meta(r->meta.p, (int64_t)n, (uint8_t *)&fw, (int64_t)sizeof(fw));
    if (s != PQ_OK) return s;
    pq_cols_from_descs(r, fw.cols, (size_t)fw.hdr.ncols);
    r->rows = fw.hdr.total_rows;
    if (fw.hdr.ngroups) {
        size_t ng = (size_t)fw.hdr.ngroups;
        PqGroup *grps = malloc(ng * sizeof(*grps));
        PqGroupDesc *gds = malloc(ng * sizeof(*gds));
        if (!grps || !gds) {
            free(grps);
            free(gds);
            return PQ_ALLOC;
        }
        int64_t gr = pq_as_parse_footer_groups(r->meta.p, (int64_t)n, (uint8_t *)gds, (int64_t)(ng * sizeof(*gds)),
                                               (uint8_t *)&fw, (int64_t)sizeof(fw));
        if (gr != 0) {
            free(grps);
            free(gds);
            return PQ_INVALID;
        }
        for (size_t i = 0; i < ng; ++i) {
            grps[i] = (PqGroup){gds[i].row, gds[i].rows, {r->meta.p + gds[i].meta_off, (size_t)gds[i].meta_len}, 0};
        }
        free(gds);
        r->groups = grps;
        r->ngroups = r->capgroups = ng;
    }
    return PQ_OK;
}

static PqView pq_view(PqType t, const PqCache *a) {
    return (PqView){{a->data.p, a->data.n},
                    {a->str.p, a->str.n},
                    {a->list.p, a->list.n},
                    8,
                    a->list.n ? 8u : 0u,
                    t == PQ_BYTES ? a->str.n / 8 - 1 : a->data.n / pq_width(t),
                    false};
}
static PqSpan pq_value(PqType t, PqView v, size_t i) {
    if (t != PQ_BYTES) {
        unsigned w = pq_width(t);
        return (PqSpan){v.data.p + i * w, w};
    }
    size_t begin = (size_t)pq_word(v.str.p + i * v.sw, v.sw);
    size_t end = (size_t)pq_word(v.str.p + (i + 1) * v.sw, v.sw);
    return (PqSpan){v.data.p ? v.data.p + begin : (const uint8_t *)"", end - begin};
}
static bool pq_put_value(PqReader *r, PqType t, PqCache *a, PqSpan val) {
    return pq_append(r, a, &a->data, val.p, val.n) && (t != PQ_BYTES || pq_offset(r, a, &a->str, a->data.n));
}
static PqSpan pq_plain(PqCursor *c, PqType t) {
    uint64_t n = t == PQ_BYTES ? pq_get(c, 4) : pq_width(t);
    return pq_take(c, n);
}
static PqStatus pq_dictionary(PqReader *r, PqType t, PqSpan payload, uint64_t n, PqCache *dict) {
    if (t != PQ_BYTES) {
        if (payload.n != n * pq_width(t)) return PQ_INVALID;
        return pq_append(r, dict, &dict->data, payload.p, payload.n) ? PQ_OK : PQ_ALLOC;
    }
    if (n > payload.n / 4) return PQ_INVALID;
    if (!pq_offset(r, dict, &dict->str, 0)) return PQ_ALLOC;
    PqCursor c = {payload, false};
    for (uint64_t i = 0; i < n; ++i) {
        PqSpan v = pq_plain(&c, t);
        if (c.bad) return PQ_INVALID;
        if (!pq_put_value(r, t, dict, v)) return PQ_ALLOC;
    }
    return c.s.n ? PQ_INVALID : PQ_OK;
}

static PqStatus pq_data_page(PqReader *r, const PqColumn *col, const PqPageWork *p, PqSpan levels, PqSpan values,
                             PqDecode *d, PqPosition *pos, uint64_t limit, uint64_t begin, uint64_t need, uint64_t *end,
                             uint64_t *count) {
    PqCache *dst = &d->window;
    uint64_t rows = pos->rows, n = (uint64_t)p->n;
    const PqType type = col->type;
    bool v2 = (p->flags & 4u) != 0;
    if (!v2 && ((col->list && p->rep != 3) || (col->def && p->def != 3))) return PQ_ENCODING;
    PqRunState rep = {0}, def = {0};
    PqLevelsReq lreq = {0, levels.n, col->list != 0, n, v2 ? 1u : 0u, 0u, p->rep};
    const uint8_t *lp = pq_nn(levels.p);
    (void)pq_as_run_init((uint8_t *)&rep, (int64_t)sizeof(rep), lp, (int64_t)levels.n, (uint8_t *)&lreq,
                         (int64_t)sizeof(lreq));
    lreq.max_lv = col->def;
    lreq.v2_bytes = p->def;
    (void)pq_as_run_init((uint8_t *)&def, (int64_t)sizeof(def), lp, (int64_t)levels.n, (uint8_t *)&lreq,
                         (int64_t)sizeof(lreq));
    if (lreq.bad_in || (v2 && lreq.cur_pos != lreq.cur_end)) return PQ_INVALID;
    PqCursor c = {v2 ? values : (PqSpan){levels.p ? levels.p + lreq.cur_pos : NULL, levels.n - (size_t)lreq.cur_pos},
                  false};
    if (p->enc != 0 && p->enc != 2 && p->enc != 8) return PQ_ENCODING;
    bool indexed = p->enc != 0, fixed_plain = !indexed && type != PQ_BYTES;
    if (indexed && !d->has_dict) return PQ_INVALID;
    if (fixed_plain && !col->list) {
        if (col->def) {
            PqDefScanIO sio = {n, col->def, 1, 0};
            PqStatus ds = (PqStatus)pq_as_run_scan_def((uint8_t *)&def, (int64_t)sizeof(def), lp, (int64_t)levels.n,
                                                       (uint8_t *)&sio, (int64_t)sizeof(sio));
            if (ds != PQ_OK) return ds;
        } else if (!pq_as_run_end((const uint8_t *)&def, (int64_t)sizeof(def))) return PQ_INVALID;
        unsigned w = pq_width(type);
        if (c.s.n != n * w || n > limit - rows || (v2 && (p->nulls != 0 || p->rows < 0 || (uint64_t)p->rows != n)))
            return PQ_INVALID;
        uint64_t first = rows > begin ? rows : begin;
        pos->rows = rows + n;
        uint64_t last = pos->rows < *end ? pos->rows : *end;
        if (first >= last) return PQ_OK;
        *count += last - first;
        return pq_append(r, dst, &dst->data, c.s.p + (first - rows) * w, (last - first) * w) ? PQ_OK : PQ_ALLOC;
    }
    uint64_t present = n;
    if (col->def && indexed) {
        PqRunState scan = def;
        PqDefScanIO sio = {n, col->def, 0, 0};
        if (pq_as_run_scan_def((uint8_t *)&scan, (int64_t)sizeof(scan), lp, (int64_t)levels.n, (uint8_t *)&sio,
                               (int64_t)sizeof(sio)) != 0)
            return PQ_INVALID;
        present = sio.out_present;
    }
    if (v2 && (p->nulls < 0 || p->rows < 0)) return PQ_INVALID;
    PqRunState ids = {0};
    PqSpan ids_src = {0};
    PqView dv = {0};
    if (indexed) {
        unsigned w = c.s.n ? (unsigned)pq_get(&c, 1) : 0;
        if (w > 32 || c.bad || (present && !c.s.n)) return PQ_INVALID;
        ids_src = c.s;
        ids = (PqRunState){.pos = 0, .end = ids_src.n, .remaining = present, .width = w};
        dv = pq_view(type, &d->dict);
    }
    uint64_t written = 0, first = 0, kept = 0, total = *count;
    bool wide = col->list || type == PQ_BYTES, in_list = pos->in_list, keep = rows > begin && rows <= *end;
    unsigned w = pq_width(type);
    const uint8_t *isp = pq_nn(ids_src.p);
    for (uint64_t i = 0; i < n; ++i) {
        uint64_t rl =
            col->list ? (uint64_t)pq_as_run_next((uint8_t *)&rep, (int64_t)sizeof(rep), lp, (int64_t)levels.n) : 0;
        uint64_t dl =
            col->def ? (uint64_t)pq_as_run_next((uint8_t *)&def, (int64_t)sizeof(def), lp, (int64_t)levels.n) : 0;
        if (((rep.flags | def.flags) & 2u) || rl > 1 || dl > col->def) return PQ_INVALID;
        if (!rl) {
            if (rows >= limit) return PQ_INVALID;
            keep = rows >= begin && rows < *end;
            if (wide && keep && rows >= need &&
                dst->data.n + dst->str.n + dst->list.n + (fixed_plain ? kept * w : 0) >= dst->prefetch) {
                *end = rows;
                keep = false;
            }
            if (col->list && keep && !pq_offset(r, dst, &dst->list, total)) return PQ_ALLOC;
            ++rows;
            in_list = dl >= col->empty;
        } else if (!rows || !in_list || dl < col->empty || (v2 && i == 0)) return PQ_INVALID;
        if (dl != col->def) {
            if (col->list && dl < col->empty) continue;
            return PQ_NULL;
        }
        if (keep) {
            if (fixed_plain && !kept) first = written;
            ++kept;
            ++total;
        }
        ++written;
        if (fixed_plain) continue;
        PqSpan value;
        if (indexed) {
            uint64_t key = (uint64_t)pq_as_run_next((uint8_t *)&ids, (int64_t)sizeof(ids), isp, (int64_t)ids_src.n);
            if ((ids.flags & 2u) || key >= dv.count) return PQ_INVALID;
            value = pq_value(type, dv, (size_t)key);
        } else {
            value = pq_plain(&c, type);
            if (c.bad) return PQ_INVALID;
        }
        if (keep && !pq_put_value(r, type, dst, value)) return PQ_ALLOC;
    }
    if (v2 && ((uint64_t)p->rows != rows - pos->rows || (uint64_t)p->nulls != n - written)) return PQ_INVALID;
    if (!pq_as_run_end((const uint8_t *)&rep, (int64_t)sizeof(rep)) ||
        !pq_as_run_end((const uint8_t *)&def, (int64_t)sizeof(def)))
        return PQ_INVALID;
    pos->rows = rows;
    pos->in_list = in_list;
    *count = total;
    if (fixed_plain) {
        if (c.s.n != written * w) return PQ_INVALID;
        return !kept || pq_append(r, dst, &dst->data, c.s.p + first * w, kept * w) ? PQ_OK : PQ_ALLOC;
    }
    return (indexed ? pq_as_run_end((const uint8_t *)&ids, (int64_t)sizeof(ids)) != 0 : !c.s.n) ? PQ_OK : PQ_INVALID;
}

static PqStatus pq_chunk_init(PqReader *r, PqGroup g, size_t index, PqDecode *d) {
    PqChunkWork cw;
    memset(&cw, 0, sizeof(cw));
    cw.req = (PqChunkReq){index, (uint64_t)r->col[index].type, g.rows, r->data_end,
                          r->chunk_offs_valid ? (int64_t)r->chunk_offs[index] : -1};
    cw.col = r->col_desc[index];
    PqStatus s = (PqStatus)pq_as_parse_chunk(pq_nn(g.meta.p), (int64_t)g.meta.n, pq_nn(r->meta.p), (int64_t)r->meta.n,
                                             (uint8_t *)&cw, (int64_t)sizeof(cw));
    if (s != PQ_OK) return s;
    d->chunk = cw.out;
    uint64_t start = (uint64_t)(cw.out.dict >= 0 ? cw.out.dict : cw.out.data);
    d->first = d->anchor = d->resume = d->next = (PqPosition){.pos = start};
    d->initialized = true;
    return PQ_OK;
}

static PqStatus pq_page_bytes(PqReader *r, size_t at, size_t n, PqSpan *out) {
    PqBuf *b = &r->input;
    size_t skip = at >= r->input_at ? at - r->input_at : SIZE_MAX;
    if (skip <= b->n && n <= b->n - skip) {
        *out = (PqSpan){b->p + skip, n};
        return PQ_OK;
    }
    if (skip <= b->n) {
        size_t keep = b->n - skip;
        if (keep && skip) memmove(b->p, b->p + skip, keep);
        b->n = keep;
    } else b->n = 0;
    r->input_at = at;
    if (!pq_grow(r, b, n - b->n, PQ_MEMORY)) return PQ_ALLOC;
    PqStatus s = pq_read(r, at + b->n, b->p + b->n, n - b->n);
    if (s != PQ_OK) return s;
    b->n = n;
    *out = (PqSpan){b->p, n};
    return PQ_OK;
}
static PqStatus pq_load_page(PqReader *r, size_t at, size_t limit, PqPageWork *p, PqSpan *body, uint64_t *next) {
    size_t available = limit - at, max = available < PQ_PAGE ? available : PQ_PAGE;
    size_t n = available <= (1u << 20) ? available : 4096, head;
    PqSpan bytes;
    for (;;) {
        PqStatus s = pq_page_bytes(r, at, n, &bytes);
        if (s != PQ_OK) return s;
        if (pq_as_parse_page_hdr(pq_nn(bytes.p), (int64_t)bytes.n, (uint8_t *)p, (int64_t)sizeof(*p))) {
            head = (size_t)p->head_len;
            break;
        }
        if (n == max) return max == available ? PQ_INVALID : PQ_META_LIMIT;
        n = n > max / 2 ? max : n * 2;
    }
    if ((uint64_t)p->compressed > available - head) return PQ_INVALID;
    if (p->raw > PQ_PAGE || p->compressed > PQ_PAGE || p->n > PQ_CELLS) return PQ_PAGE_LIMIT;
    size_t size = head + (size_t)p->compressed;
    if (size > bytes.n) {
        PqStatus s = pq_page_bytes(r, at, size, &bytes);
        if (s != PQ_OK) return s;
    }
    *body = (PqSpan){bytes.p + head, size - head};
    if ((p->flags & 1u) && (uint32_t)pq_as_crc32(pq_nn(body->p), (int64_t)body->n) != p->crc) return PQ_INVALID;
    *next = at + size;
    return PQ_OK;
}

static PqStatus pq_decode_window(PqReader *r, PqGroup g, size_t index, uint64_t begin, uint64_t need, uint64_t end,
                                 size_t prefetch) {
    PqDecode *d = &r->decode[index];
    const PqColumn *col = &r->col[index];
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
    dst->prefetch = col->list || col->type == PQ_BYTES ? prefetch : 0;
    if (col->type == PQ_BYTES && !pq_offset(r, dst, &dst->str, 0)) return PQ_ALLOC;
    uint64_t count = 0;
    while (pos.pos < limit) {
        PqPageWork p;
        PqSpan body;
        uint64_t at = pos.pos;
        if (!reload) {
            if (pos.rows <= begin) anchor = pos;
            if (pos.rows <= need) resume = pos;
            if (pos.rows <= end) next = pos;
        }
        PqStatus s = pq_load_page(r, (size_t)at, (size_t)limit, &p, &body, &pos.pos);
        if (s != PQ_OK) return s;
        bool is_dict = (p.flags & 8u) != 0, is_v2 = (p.flags & 4u) != 0, comp_vals = (p.flags & 16u) != 0;
        if (reload && (!is_dict || pos.pos != d->first.pos)) return PQ_INVALID;
        if (p.kind == 1) continue;
        if (p.n < 0 || p.enc < 0) return PQ_INVALID;
        if (is_dict) {
            if (d->has_dict || pos.has_data || at != start) return PQ_INVALID;
            if (p.enc != 0 && p.enc != 2) return PQ_ENCODING;
        } else {
            bool inline_dict = d->has_dict && (m.dict < 0 || m.dict == m.data);
            if (at < (uint64_t)m.data || (!pos.has_data && !inline_dict && at != (uint64_t)m.data) ||
                (m.dict >= 0 && !d->has_dict) || (uint64_t)p.n > (uint64_t)m.cells - pos.cells)
                return PQ_INVALID;
        }
        PqSpan lev = body, input = body;
        size_t raw = (size_t)p.raw;
        if (is_v2) {
            if (p.rep < 0 || p.def < 0) return PQ_INVALID;
            uint64_t len = (uint64_t)p.rep + (uint64_t)p.def;
            if (len > raw || len > body.n) return PQ_INVALID;
            lev.n = (size_t)len;
            input.p += len;
            input.n -= len;
            raw -= (size_t)len;
        }
        if (m.codec == 1 && (!is_v2 || comp_vals)) {
            if (input.n || raw) {
                r->raw.n = 0;
                if (!pq_grow(r, &r->raw, raw ? raw : 1, PQ_MEMORY)) return PQ_ALLOC;
                if (!pq_as_snappy(pq_nn(input.p), (int64_t)input.n, r->raw.p, (int64_t)raw)) return PQ_INVALID;
                input = (PqSpan){r->raw.p, raw};
            }
        } else if (input.n != raw) return PQ_INVALID;
        if (is_dict) {
            s = pq_dictionary(r, col->type, input, (uint64_t)p.n, &d->dict);
            if (s != PQ_OK) {
                pq_cache_free(r, &d->dict);
                return s;
            }
            d->has_dict = true;
            if (reload) {
                pos = target;
                reload = false;
            } else d->first = anchor = resume = next = pos;
        } else {
            s = pq_data_page(r, col, &p, is_v2 ? lev : input, input, d, &pos, g.rows, begin, need, &end, &count);
            if (s != PQ_OK) return s;
            pos.cells += (uint64_t)p.n;
            pos.has_data = true;
            if (pos.rows == need) resume = pos;
            if (pos.rows == end) next = pos;
            if (end < g.rows && (pos.rows > end || (!col->list && pos.rows == end))) break;
        }
    }
    if (pos.pos == limit && (pos.rows != g.rows || pos.cells != (uint64_t)m.cells || (m.dict >= 0 && !d->has_dict)))
        return PQ_INVALID;
    if (col->list) {
        if (dst->list.n / 8 != end - begin) return PQ_INVALID;
        if (!pq_offset(r, dst, &dst->list, count)) return PQ_ALLOC;
    } else if (count != end - begin) return PQ_INVALID;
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
    uint8_t prefix[4];
    if (at > limit || limit - at < 4) return PQ_INVALID;
    PqStatus s = pq_read(r, at, prefix, sizeof(prefix));
    if (s != PQ_OK) return s;
    uint64_t len = pq_word(prefix, 4);
    size_t start = at + 4;
    if (len == UINT32_MAX) {
        if (limit - start < 4 || (s = pq_read(r, start, prefix, sizeof(prefix))) != PQ_OK) return s ? s : PQ_INVALID;
        len = pq_word(prefix, 4);
        start += 4;
    }
    memset(m, 0, sizeof(*m));
    m->next = start;
    if (!len) return PQ_OK;
    if (len > limit - start) return PQ_INVALID;
    if (len > PQ_PAGE) return PQ_META_LIMIT;
    if ((s = pq_load(r, buf, start, (size_t)len)) != PQ_OK) return s;
    m->body_at = start + (size_t)len;
    s = (PqStatus)pqa_as_arrow_parse_msg(pq_nn(buf->p), (int64_t)buf->n, (int64_t)limit, (int64_t)m->body_at,
                                         (uint8_t *)&m->msg, (int64_t)sizeof(m->msg));
    if (s != PQ_OK) return s;
    m->meta_size = m->body_at - at;
    m->body_size = (size_t)m->msg.body_size;
    m->next = m->body_at + m->body_size;
    return PQ_OK;
}
static PqStatus pq_arrow_open(PqReader *r) {
    size_t size = r->file_size;
    PqMessage m;
    uint8_t head[6], tail[10];
    if (size < sizeof(head)) return PQ_INVALID;
    PqStatus s = pq_read(r, 0, head, sizeof(head));
    if (s != PQ_OK) return s;
    r->data_end = size;
    PqaSchemaWork sw;
    memset(&sw, 0, sizeof(sw));
    if (!memcmp(head, "ARROW1", 6)) {
        if (size < 18 || (s = pq_read(r, size - sizeof(tail), tail, sizeof(tail))) != PQ_OK) return s ? s : PQ_INVALID;
        if (memcmp(tail + 4, "ARROW1", 6)) return PQ_INVALID;
        uint64_t n = pq_word(tail, 4);
        if (!n || n > size - 18) return PQ_INVALID;
        if (n > PQ_PAGE) return PQ_META_LIMIT;
        r->data_end = size - 10 - (size_t)n;
        if ((s = pq_load(r, &r->meta, r->data_end, (size_t)n)) != PQ_OK) return s;
        s = (PqStatus)pqa_as_arrow_parse_footer(r->meta.p, (int64_t)r->meta.n, (uint8_t *)&sw, (int64_t)sizeof(sw));
        if (s != PQ_OK) return s;
        pq_cols_from_descs(r, sw.cols, (size_t)sw.ncols);
        size_t end = 8;
        const uint8_t *blocks = r->meta.p + sw.blocks_off;
        for (size_t i = 0; i < sw.blocks_len; i += 24) {
            const uint8_t *b = blocks + i;
            uint64_t start = pq_word(b, 8);
            if (start < end || start > r->data_end) return PQ_INVALID;
            if ((s = pq_arrow_message(r, &r->raw, (size_t)start, &m)) != PQ_OK) return s;
            if (!m.msg.kind || m.meta_size != pq_word(b + 8, 4) || m.body_size != pq_word(b + 16, 8)) return PQ_INVALID;
            if (m.msg.rec_status != PQ_OK) return (PqStatus)m.msg.rec_status;
            if ((s = pq_group(r, m.msg.rows, (PqSpan){0}, (size_t)start)) != PQ_OK) return s;
            end = m.next;
        }
    } else {
        if ((s = pq_arrow_message(r, &r->meta, 0, &m)) != PQ_OK) return s;
        if (m.msg.kind != 1 || m.body_size) return PQ_INVALID;
        sw.schema_pos = m.msg.header_pos;
        s = (PqStatus)pqa_as_arrow_parse_schema(r->meta.p, (int64_t)r->meta.n, (uint8_t *)&sw, (int64_t)sizeof(sw));
        if (s != PQ_OK) return s;
        pq_cols_from_descs(r, sw.cols, (size_t)sw.ncols);
        size_t at = m.next;
        while (at < size) {
            if ((s = pq_arrow_message(r, &r->raw, at, &m)) != PQ_OK) return s;
            if (!m.msg.kind) return m.next == size ? PQ_OK : PQ_INVALID;
            if (m.msg.rec_status != PQ_OK) return (PqStatus)m.msg.rec_status;
            if ((s = pq_group(r, m.msg.rows, (PqSpan){0}, at)) != PQ_OK) return s;
            at = m.next;
        }
    }
    return PQ_OK;
}
static PqStatus pq_arrow_views(PqReader *r, PqGroup g) {
    r->cached = SIZE_MAX;
    PqMessage m;
    PqStatus s = pq_arrow_message(r, &r->raw, g.at, &m);
    if (s != PQ_OK) return s;
    if (m.msg.rec_status != PQ_OK) return (PqStatus)m.msg.rec_status;
    if (m.msg.rows != g.rows || m.msg.nodes_off == UINT64_MAX || m.msg.bufs_off == UINT64_MAX) return PQ_INVALID;
    if ((s = pq_load(r, &r->input, m.body_at, m.body_size)) != PQ_OK) return s;
    PqaViewsWork vw;
    memset(&vw, 0, sizeof(vw));
    vw.req = (PqaViewsReq){m.msg.nodes_off, m.msg.nodes_len, m.msg.bufs_off, m.msg.bufs_len, r->cols, g.rows, 0, 0};
    for (size_t i = 0; i < r->cols; ++i) {
        vw.cols[i] = (PqaColMini){(uint32_t)r->col[i].type, r->col[i].list, r->col[i].depth,
                                  r->col[i].arrow_null ? 1u : 0u, r->col[i].bits};
    }
    if (pqa_as_arrow_validate_views(pq_nn(r->raw.p), (int64_t)r->raw.n, pq_nn(r->input.p), (int64_t)r->input.n,
                                    (uint8_t *)&vw, (int64_t)sizeof(vw)) != 0)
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

typedef struct {
    size_t col;
    PqMode mode;
    FpHash alg;
    uint64_t seed, buckets;
    FpDenseCol cfg;
} PqProject;
static bool pq_projection(const uint32_t *cm, size_t ncols, const char *text, PqProject *p, PqStatus *status) {
    PqaProjOut po;
    memset(&po, 0, sizeof(po));
    int64_t rc = pqa_as_parse_projection((const uint8_t *)text, (int64_t)strlen(text), (const uint8_t *)cm,
                                         (int64_t)(ncols * 8u), (uint8_t *)&po, (int64_t)sizeof(po));
    if (rc != 0) {
        if (rc == PQ_TYPE) *status = PQ_TYPE;
        return false;
    }
    p->col = (size_t)po.col;
    p->mode = (PqMode)po.mode;
    p->alg = (FpHash)po.alg;
    p->seed = po.seed;
    p->buckets = po.buckets;
    if (p->mode == PP_PREP) {
        double a[8];
        memcpy(a, po.a, sizeof(a));
        double scale = a[4] == 2 ? a[6] - a[5] : a[6];
        if (a[4] && (!isfinite(scale) || scale < 0)) return false;
        p->cfg = (FpDenseCol){a[0], a[1], a[2], a[5], fmax(scale, a[7]), a[3] != 0, a[4] != 0};
    }
    return true;
}
static bool pq_dense_mode(PqMode m) {
    return m == PP_DENSE || m == PP_PREP;
}
static int64_t pq_signed(uint64_t bits, unsigned w) {
    if (w == 4) return bits <= INT32_MAX ? (int64_t)bits : (int64_t)bits - (INT64_C(1) << 32);
    return bits <= INT64_MAX ? (int64_t)bits : -1 - (int64_t)(UINT64_MAX - bits);
}
static double pq_number(PqType t, uint64_t bits) {
    if (t == PQ_F32) {
        uint32_t b = (uint32_t)bits;
        float x;
        memcpy(&x, &b, 4);
        return x;
    }
    if (t == PQ_F64) {
        double x;
        memcpy(&x, &bits, 8);
        return x;
    }
    return (double)pq_signed(bits, pq_width(t));
}
static bool pq_scalar_range(PqView v, size_t start, size_t n, unsigned w) {
    size_t cells = v.data.n / w;
    return !v.lw && start <= v.count && n <= v.count - start && start <= cells && n <= cells - start;
}
static bool pq_emit_dense(PqType t, PqView v, const PqProject *p, size_t start, size_t n, float *out, size_t stride) {
    unsigned w = pq_width(t);
    if (t == PQ_BYTES || t == PQ_BAD || !pq_scalar_range(v, start, n, w)) return false;
    if (!n) return true;
    const uint8_t *src = v.data.p + start * w;
    for (size_t i = 0; i < n; ++i) {
        uint64_t bits = pq_word(src + i * w, w);
        if (p->mode == PP_DENSE && t == PQ_F32) {
            uint32_t b = (uint32_t)bits;
            memcpy(out + i * stride, &b, 4);
            continue;
        }
        if (p->mode == PP_DENSE && t == PQ_I64) {
            out[i * stride] = (float)pq_signed(bits, 8);
            continue;
        }
        double x = pq_number(t, bits);
        if (p->mode == PP_PREP) {
            FpDenseCol c = p->cfg;
            if (!isfinite(x)) x = c.fill;
            if (x < c.lo) x = c.lo;
            if (x > c.hi) x = c.hi;
            if (c.log) x = log1p(x > 0 ? x : 0);
            if (c.norm) x = (x - c.center) / c.denom;
            if (!isfinite(x)) return false;
        }
        if (isfinite(x) && (x > FLT_MAX || x < -FLT_MAX)) return false;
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
static bool pq_offset_range(PqSpan b, unsigned w, size_t start, size_t n) {
    return (w == 4 || w == 8) && start < b.n / w && n < b.n / w - start;
}
static uint64_t pq_list_at(PqView v, size_t i) {
    return v.lw ? pq_word(v.list.p + i * v.lw, v.lw) : i;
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
            } else memcpy((uint8_t *)out + i * w, &raw, 8);
        }
#endif
        *count = n;
        return PQ_OK;
    }
    if (t == PQ_BAD || (v.lw ? !pq_offset_range(v.list, v.lw, start, n) : (start > v.count || n > v.count - start)))
        return PQ_INVALID;
    uint64_t first = pq_list_at(v, start), last = pq_list_at(v, start + n);
    if (first > last || last > v.count || last > SIZE_MAX) return PQ_INVALID;
    *count = (size_t)(last - first);
    if (t == PQ_BYTES ? (*count && !pq_offset_range(v.str, v.sw, (size_t)first, *count)) : last > v.data.n / w)
        return PQ_INVALID;
    uint64_t *values = pq_tensor(o, DT_I64, *count, val);
    int64_t *offsets = pq_tensor(o, DT_I64, n + 1, off);
    if (!values || !offsets) return PQ_ALLOC;
    PqaOffReq oreq = {v.lw, start, n, first, last};
    if (!pqa_as_emit_offsets(pq_nn(v.list.p), (int64_t)v.list.n, (const uint8_t *)&oreq, (int64_t)sizeof(oreq),
                             (uint8_t *)offsets, (int64_t)((n + 1) * sizeof(int64_t))))
        return PQ_INVALID;
    if (t == PQ_BYTES) {
        if (*count) {
            const uint8_t *base = pq_nn(v.data.p);
            uint64_t lo = pq_word(v.str.p + first * v.sw, v.sw);
            if (lo > v.data.n) return PQ_INVALID;
            for (size_t i = first; i < last; ++i) {
                uint64_t hi = pq_word(v.str.p + (i + 1) * v.sw, v.sw);
                if (hi < lo || hi > v.data.n) return PQ_INVALID;
                values[i - first] = (uint64_t)pqa_as_hash_bytes_bucket(base + lo, (int64_t)(hi - lo), (int64_t)p->alg,
                                                                       (int64_t)p->seed, (int64_t)p->buckets);
                lo = hi;
            }
        }
    } else if (*count) {
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
        if (p->mode == PP_IDS && w == 8) {
            memcpy(values, pq_nn(v.data.p) + first * 8u, *count * 8u);
        } else
#endif
        {
            PqaIntProjReq ireq = {w, (uint64_t)p->mode, (uint64_t)p->alg, first, last, p->seed, p->buckets};
            if (!pqa_as_emit_int_proj(pq_nn(v.data.p), (int64_t)v.data.n, (const uint8_t *)&ireq, (int64_t)sizeof(ireq),
                                      (uint8_t *)values, (int64_t)(*count * sizeof(uint64_t))))
                return PQ_INVALID;
        }
    }
    return PQ_OK;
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
    PqStatus s = arrow ? pq_arrow_open(r) : pq_footer(r);
    if (s != PQ_OK) pq_destroy(r);
    return s;
}
static void pq_error(int fd, uint64_t req, PqStatus s, bool arrow, bool opening) {
    const char *code = s >= PQ_SCHEMA                    ? "ERR_UNSUPPORTED"
                       : (s == PQ_IO || s == PQ_CHANGED) ? "ERR_IO"
                       : s == PQ_ALLOC                   ? "ERR_ALLOC"
                                                         : "ERR_INVALID_ARG";
    const char *msg;
    switch (s) {
    case PQ_IO:
        msg = "cannot open or read columnar input";
        break;
    case PQ_CHANGED:
        msg = "columnar input changed size while open";
        break;
    case PQ_ALLOC:
        msg = "columnar reader allocation or 256 MiB memory limit";
        break;
    case PQ_SCHEMA:
        msg = "unsupported columnar schema shape, byte order or column count";
        break;
    case PQ_TYPE:
        msg = "unsupported column type";
        break;
    case PQ_CODEC:
        msg = arrow ? "unsupported Arrow IPC compression codec"
                    : "unsupported Parquet codec (only UNCOMPRESSED and SNAPPY)";
        break;
    case PQ_ENCODING:
        msg = "unsupported Parquet page encoding";
        break;
    case PQ_NULL:
        msg = "null value in a projected scalar or list item";
        break;
    case PQ_VERSION:
        msg = "unsupported columnar file version";
        break;
    case PQ_GROUP_LIMIT:
        msg = "columnar row-group/RecordBatch count or total row limit exceeded";
        break;
    case PQ_META_LIMIT:
        msg = "columnar metadata exceeds 64 MiB";
        break;
    case PQ_PAGE_LIMIT:
        msg = "Parquet page exceeds 64 MiB or 8,388,608 cells";
        break;
    case PQ_ARROW_LIMIT:
        msg = "Arrow RecordBatch exceeds 256 MiB or 8,388,608 rows";
        break;
    case PQ_EXTERNAL:
        msg = "external or encrypted Parquet column chunks are unsupported";
        break;
    case PQ_ARROW_LAYOUT:
        msg = "Arrow IPC dictionaries or variadic buffers are unsupported";
        break;
    default:
        msg = opening ? "invalid columnar file metadata" : "invalid column data, selected value or batch range";
    }
    send_err(fd, req, 0, code, msg);
}
static void pq_schema_reply(int fd, uint64_t req, const PqReader *r) {
    char out[64 + PQ_COLS * (PQ_NAME * 2 + 32)];
    size_t used = (size_t)snprintf(out, sizeof(out), "%" PRIu64 " %zu", r->rows, r->cols);
    static const char hex[] = "0123456789abcdef";
    for (size_t i = 0; i < r->cols; ++i) {
        const PqColumn *c = &r->col[i];
        out[used++] = ' ';
        for (size_t j = 0; j < c->name.n; ++j) {
            unsigned b = c->name.p[j];
            out[used++] = hex[b >> 4];
            out[used++] = hex[b & 15];
        }
        used += (size_t)snprintf(out + used, sizeof(out) - used, " %s %u", pq_types[c->type], c->list != 0);
    }
    send_ok(fd, req, out);
}
static void pq_batch_reply(RtState *st, int fd, uint64_t req, PqReader *r, uint64_t row, uint64_t want,
                           const PqProject *proj, size_t nproj) {
    struct stat sb;
    if (fstat(r->fd, &sb)) {
        pq_error(fd, req, PQ_IO, r->arrow, false);
        return;
    }
    if ((uintmax_t)sb.st_size != r->file_size) {
        pq_error(fd, req, PQ_CHANGED, r->arrow, false);
        return;
    }
    if (row == r->rows) {
        send_ok(fd, req, "0 0 0");
        return;
    }
    size_t lo = (size_t)pqa_as_find_group((const uint8_t *)r->groups, (int64_t)(r->ngroups * sizeof(PqGroup)),
                                          (int64_t)r->ngroups, (int64_t)row);
    PqGroup g = r->groups[lo];
    uint64_t offset = row - g.row, left = g.rows - offset;
    if (!r->arrow && left > PQ_WINDOW - offset % PQ_WINDOW) left = PQ_WINDOW - offset % PQ_WINDOW;
    size_t n = (size_t)(left < want ? left : want);
    PqOutputs outputs = {.st = st};
    PqStatus s = PQ_OK;
    if (lo != r->cached) {
        if (r->arrow) {
            if ((s = pq_arrow_views(r, g)) != PQ_OK) goto error;
        } else {
            pq_clear(r);
            uint8_t sc[552];
            r->chunk_offs_valid =
                pq_as_index_group_chunks(pq_nn(g.meta.p), (int64_t)g.meta.n, (uint8_t *)r->chunk_offs,
                                         (int64_t)(r->cols * sizeof(uint64_t)), sc, (int64_t)sizeof(sc),
                                         (int64_t)r->cols) == 0;
        }
        r->cached = lo;
    }
    size_t d = 0, wide = 0;
    bool seen[PQ_COLS] = {0};
    for (size_t i = 0; i < nproj; ++i) {
        size_t index = proj[i].col;
        d += pq_dense_mode(proj[i].mode);
        if (!seen[index] && (r->col[index].list || r->col[index].type == PQ_BYTES)) ++wide;
        seen[index] = true;
    }
    size_t prefetch = wide ? PQ_MEMORY / (4 * wide) : PQ_PREFETCH;
    if (prefetch < (256u << 10)) prefetch = 256u << 10;
    if (prefetch > PQ_PREFETCH) prefetch = PQ_PREFETCH;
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
        PqType t = r->col[index].type;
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
        if (pq_dense_mode(proj[i].mode)) {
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
    char *tokens[PQ_COLS + 3];
    int n = split_ws(rest, tokens, PQ_COLS + 3);
    if (n < 1 || (op == 4 ? n < 4 : n != 1)) goto args;
    if (op == 1) {
        char path[4096];
        if (pqa_as_parse_hex_path((const uint8_t *)tokens[0], (int64_t)strlen(tokens[0]), (uint8_t *)path,
                                  (int64_t)sizeof(path)) < 0)
            goto args;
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
                if (s != PQ_OK) pq_error(fd, req, s, arrow, true);
                else {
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
    uint64_t id;
    if (!rt_parse_u64(tokens[0], &id) || !id) goto args;
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i) {
        PqReader *r = &pq_readers[i];
        if (r->id != id || r->arrow != arrow || r->owner != g_rt_reg_owner) continue;
        if (op == 3) {
            pq_destroy(r);
            send_ok(fd, req, NULL);
        } else if (op == 2) pq_schema_reply(fd, req, r);
        else {
            uint64_t row, want;
            PqProject proj[PQ_COLS];
            if (!rt_parse_u64(tokens[1], &row) || row > r->rows || !rt_parse_u64(tokens[2], &want) || !want ||
                want > PQ_BATCH)
                goto args;
            for (int j = 3; j < n; ++j) {
                PqStatus s = PQ_INVALID;
                if (!pq_projection(r->col_proj_meta, r->cols, tokens[j], &proj[j - 3], &s)) {
                    if (s == PQ_INVALID) goto args;
                    pq_error(fd, req, s, arrow, false);
                    return true;
                }
            }
            pq_batch_reply(st, fd, req, r, row, want, proj, (size_t)n - 3);
        }
        return true;
    }
    send_err(fd, req, 0, "ERR_STALE_HANDLE", "unknown columnar reader");
    return true;
args:
    send_err(fd, req, 0, "ERR_INVALID_ARG", "invalid columnar command or projection");
    return true;
}
#endif
