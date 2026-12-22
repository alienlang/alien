#ifndef ALIEN_ML_RT_PARQUET_OPS_H
#define ALIEN_ML_RT_PARQUET_OPS_H

#include <stddef.h>

/* Native CPU columnar input (thin C POSIX I/O, buffer, slot & RPC shell).
 * All Thrift Compact, Snappy, CRC-32/IEEE, Parquet schema/footer/chunk/page/dict/
 * RLE-bitpack data-page decoding, and Arrow IPC FlatBuffers/view validation live
 * in freestanding Typed Alien-S (ext/ml/kernels/rt_parquet_leaves.aln). */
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

typedef struct { const uint8_t *p; size_t n; } PqSpan;
typedef enum { PQ_BAD, PQ_I32, PQ_I64, PQ_F32, PQ_F64, PQ_BYTES } PqType;
static const char *const pq_types[] = {"unsupported", "i32", "i64", "f32", "f64", "bytes"};
static unsigned pq_width(PqType t) { return t == PQ_I32 || t == PQ_F32 ? 4 : 8; }
typedef enum {
    PQ_OK, PQ_INVALID, PQ_ALLOC, PQ_IO, PQ_CHANGED, PQ_SCHEMA, PQ_TYPE, PQ_CODEC,
    PQ_ENCODING, PQ_NULL, PQ_VERSION, PQ_GROUP_LIMIT, PQ_META_LIMIT, PQ_PAGE_LIMIT,
    PQ_ARROW_LIMIT, PQ_EXTERNAL, PQ_ARROW_LAYOUT, PQ_NEED_GROUPS = 100
} PqStatus;

/* Pinned flat layouts matching struct-layout definitions in rt_parquet_leaves.aln. */
typedef struct { int64_t status, rows, cols, ngroups, version, e0, e1; } PqFooterHdr;
typedef struct {
    int64_t name_off, name_len, p0_off, p0_len, p1_off, p1_len, p2_off, p2_len;
    uint32_t type, list_w, depth, def, empty, arrow_null;
    int64_t bits;
} PqColDesc;
typedef struct { uint64_t row, rows, meta_off, meta_len; } PqGroupDesc;
typedef struct {
    int64_t data_off, data_len, str_off, str_len, list_off, list_len, count;
    uint16_t sw, lw;
    uint32_t nulls;
} PqViewDesc;
typedef struct {
    uint8_t work[584];
    PqFooterHdr hdr;
    PqColDesc col[PQ_COLS];
    PqViewDesc view[PQ_COLS];
} PqSchemaBuf;
typedef struct {
    uint8_t work[584];
    int64_t meta_off, meta_len, col_idx, g_rows, data_end;
    int64_t codec, type, cells, size, data, dict, external, status;
} PqChunkCtx;
typedef struct {
    uint8_t work[584];
    int64_t kind, raw, compressed, n, enc, def, rep, rows, nulls;
    uint32_t crc, flags;
    int64_t head_len, status;
} PqPageCtx;
typedef struct {
    int64_t col_type, col_list, col_def, col_empty;
    int64_t p_n, p_enc, p_def, p_rep, p_rows, p_nulls, p_v2;
    int64_t has_dict, dict_count, v2_lev_len, pos_rows, pos_in_list;
    int64_t limit, begin_row, need_row, end_row, count;
    int64_t prefetch, dst_data_n, dst_str_n, dst_list_n;
    int64_t add_data, add_str, add_list, kept, first_plain, val_off;
    int64_t new_rows, new_in_list, new_count, status;
    uint8_t rle_scratch[264];
} PqDpCtx;
typedef struct {
    uint8_t work[584];
    int64_t kind, body_size, rows, nodes_off, nodes_len, bufs_off, bufs_len, status;
} PqArrowMsgCtx;
typedef struct { int64_t mode, type, alg, seed, buckets, first, last, sw; } PqEmitCtx;

_Static_assert(sizeof(PqColDesc) == 96 && sizeof(PqGroupDesc) == 32 && sizeof(PqViewDesc) == 64 && sizeof(PqEmitCtx) == 64, "Pq desc sizes");
_Static_assert(offsetof(PqSchemaBuf, hdr) == 584 && offsetof(PqSchemaBuf, col) == 640 &&
               offsetof(PqSchemaBuf, view) == 6784 && sizeof(PqSchemaBuf) == 10880, "PqSchemaBuf layout");
_Static_assert(offsetof(PqChunkCtx, meta_off) == 584 && sizeof(PqChunkCtx) == 688, "PqChunkCtx layout");
_Static_assert(offsetof(PqPageCtx, kind) == 584 && offsetof(PqPageCtx, crc) == 656 && sizeof(PqPageCtx) == 680, "PqPageCtx layout");
_Static_assert(offsetof(PqDpCtx, status) == 272 && sizeof(PqDpCtx) == 544, "PqDpCtx layout");
_Static_assert(offsetof(PqArrowMsgCtx, kind) == 584 && sizeof(PqArrowMsgCtx) == 648, "PqArrowMsgCtx layout");

#ifdef ALIEN_ML_HAVE_PARQUET_DYNEMB_LEAVES
extern int64_t pq_as_crc32(const uint8_t *b, int64_t n, const uint8_t *nibble_tab, int64_t tab_len);
extern int64_t pq_as_snappy(const uint8_t *in, int64_t in_n, uint8_t *out, int64_t out_n);
extern int64_t pq_as_find_group(const uint8_t *g, int64_t gn, int64_t ng, int64_t row);
extern int64_t pq_as_parse_dict(const uint8_t *p, int64_t pn, uint8_t *o, int64_t on, int64_t n, int64_t ew);
extern int64_t pq_as_parse_footer(const uint8_t *m, int64_t mn, uint8_t *sb, int64_t sbn, uint8_t *g, int64_t gn);
extern int64_t pq_as_parse_chunk(const uint8_t *m, int64_t mn, const uint8_t *c, int64_t cn, uint8_t *ctx, int64_t ctxn);
extern int64_t pq_as_parse_page_hdr(const uint8_t *b, int64_t bn, uint8_t *ctx, int64_t ctxn);
extern int64_t pq_as_dp_plan(uint8_t *ctx, int64_t ctxn, const uint8_t *b, int64_t bn, const uint8_t *d, int64_t dn);
extern int64_t pq_as_dp_fill(uint8_t *ctx, int64_t ctxn, const uint8_t *s, int64_t sn, uint8_t *d, int64_t dn);
extern int64_t pq_as_dp_gather_bytes(const uint8_t *d, int64_t dn, uint8_t *ds, int64_t dsn, uint8_t *dd, int64_t ddn);
extern int64_t pq_as_arrow_parse_footer(const uint8_t *m, int64_t mn, uint8_t *sb, int64_t sbn, uint8_t *b, int64_t bn);
extern int64_t pq_as_arrow_parse_msg(const uint8_t *m, int64_t mn, uint8_t *sb, int64_t sbn, uint8_t *msg, int64_t msgn);
extern int64_t pq_as_arrow_validate_views(const uint8_t *m, int64_t mn, const uint8_t *b, int64_t bn, uint8_t *sb, int64_t sbn);
extern int64_t pq_as_emit_offsets(const uint8_t *l, int64_t ln, uint8_t *o, int64_t on, int64_t lws, int64_t n);
extern int64_t pq_as_emit_vals(const uint8_t *ctx, int64_t ctxn, const uint8_t *d, int64_t dn, uint8_t *o, int64_t on);
extern int64_t pq_as_hex_codec(const uint8_t *s, int64_t sn, uint8_t *d, int64_t dn, int64_t is_enc);
#else
static inline int64_t pq_as_crc32(const uint8_t *a, int64_t b, const uint8_t *t, int64_t l) { (void)a; (void)b; (void)t; (void)l; abort(); }
static inline int64_t pq_as_snappy(const uint8_t *a, int64_t b, uint8_t *c, int64_t d) { (void)a; (void)b; (void)c; (void)d; abort(); }
static inline int64_t pq_as_find_group(const uint8_t *a, int64_t b, int64_t c, int64_t d) { (void)a; (void)b; (void)c; (void)d; abort(); }
static inline int64_t pq_as_parse_dict(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_parse_footer(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_parse_chunk(const uint8_t *a, int64_t b, const uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_parse_page_hdr(const uint8_t *a, int64_t b, uint8_t *c, int64_t d) { (void)a; (void)b; (void)c; (void)d; abort(); }
static inline int64_t pq_as_dp_plan(uint8_t *a, int64_t b, const uint8_t *c, int64_t d, const uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_dp_fill(uint8_t *a, int64_t b, const uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_dp_gather_bytes(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_arrow_parse_footer(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_arrow_parse_msg(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_arrow_validate_views(const uint8_t *a, int64_t b, const uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_emit_offsets(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_emit_vals(const uint8_t *a, int64_t b, const uint8_t *c, int64_t d, uint8_t *e, int64_t f) { (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; abort(); }
static inline int64_t pq_as_hex_codec(const uint8_t *a, int64_t b, uint8_t *c, int64_t d, int64_t e) { (void)a; (void)b; (void)c; (void)d; (void)e; abort(); }
#endif

/* 16-entry CRC-32/IEEE (0xEDB88320) nibble table handed to the pq_as_crc32 leaf (two table steps per byte). */
static const uint32_t pq_crc_nibble_tab[16] = {
    0x00000000u, 0x1db71064u, 0x3b6e20c8u, 0x26d930acu, 0x76dc4190u, 0x6b6b51f4u, 0x4db26158u, 0x5005713cu,
    0xedb88320u, 0xf00f9344u, 0xd6d6a3e8u, 0xcb61b38cu, 0x9b64c2b0u, 0x86d3d2d4u, 0xa00ae278u, 0xbdbdf21cu,
};

static uint64_t pq_word(const uint8_t *p, unsigned w) {
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
    if (w == 8) { uint64_t x; memcpy(&x, p, 8); return x; }
    if (w == 4) { uint32_t x; memcpy(&x, p, 4); return x; }
#endif
    return fp_le(p, w);
}

typedef struct { uint8_t *p; size_t n, cap; } PqBuf;
typedef struct { PqBuf data, str, list; size_t prefetch; } PqCache;
typedef struct { uint64_t pos, rows, cells; bool has_data, in_list; } PqPosition;
typedef struct {
    int64_t codec, type, cells, size, data, dict;
    PqPosition first, anchor, resume, next;
    PqBuf dict_buf;
    uint64_t dict_count;
    PqCache window;
    uint64_t begin, end;
    bool initialized, has_dict, dict_cached, ready;
} PqDecode;
typedef struct { PqSpan data, str, list; unsigned sw, lw; uint64_t count; bool nulls; } PqView;
typedef struct {
    int fd;
    bool arrow;
    uint64_t id, rows;
    size_t cols, ngroups, capgroups, cached, used, dict_used, data_end, file_size, input_at, prefetch_cap;
    PqSchemaBuf sb;
    PqGroupDesc *groups;
    PqDecode decode[PQ_COLS];
    PqBuf meta, input, raw;
    const void *owner;
} PqReader;

static void pq_buf_free(PqReader *r, PqBuf *b) { r->used -= b->cap; free(b->p); *b = (PqBuf){0}; }
static void pq_cache_free(PqReader *r, PqCache *c) {
    pq_buf_free(r, &c->data); pq_buf_free(r, &c->str); pq_buf_free(r, &c->list);
}
static void pq_clear(PqReader *r) {
    for (size_t i = 0; i < r->cols; ++i) {
        pq_buf_free(r, &r->decode[i].dict_buf);
        pq_cache_free(r, &r->decode[i].window);
        r->decode[i] = (PqDecode){0};
    }
    r->dict_used = 0;
    r->prefetch_cap = PQ_PREFETCH;
}
static void pq_destroy(PqReader *r) {
    pq_clear(r);
    free(r->groups);
    pq_buf_free(r, &r->meta); pq_buf_free(r, &r->input); pq_buf_free(r, &r->raw);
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
    b->cap = cap; b->p = p;
    return true;
}
static PqStatus pq_read(const PqReader *r, size_t at, void *dst, size_t n) {
    if (at > r->file_size || n > r->file_size - at) return PQ_INVALID;
    uint8_t *p = dst;
    while (n) {
        ssize_t got = pread(r->fd, p, n, (off_t)at);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return got ? PQ_IO : PQ_CHANGED;
        at += (size_t)got; p += got; n -= (size_t)got;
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
static bool pq_grow_cache(PqReader *r, PqCache *a, PqBuf *b, size_t extra) {
    if (!extra || extra <= b->cap - b->n) return true;
    size_t other = a->data.cap + a->str.cap + a->list.cap - b->cap;
    size_t ceiling = a->prefetch && other <= a->prefetch ? a->prefetch - other : PQ_MEMORY;
    return pq_grow(r, b, extra, ceiling);
}
static bool pq_append(PqReader *r, PqCache *a, PqBuf *b, const void *p, size_t n) {
    if (!n) return true;
    if (!pq_grow_cache(r, a, b, n)) return false;
    memcpy(b->p + b->n, p, n);
    b->n += n;
    return true;
}
static bool pq_offset(PqReader *r, PqCache *a, PqBuf *b, uint64_t x) {
    uint8_t raw[8];
    for (unsigned i = 0; i < 8; ++i) raw[i] = (uint8_t)(x >> (i * 8));
    return pq_append(r, a, b, raw, 8);
}
static PqStatus pq_group_push(PqReader *r, uint64_t rows, uint64_t meta_off, uint64_t meta_len) {
    if (rows > INT64_MAX - r->rows || r->ngroups == PQ_GROUPS) return PQ_GROUP_LIMIT;
    if (r->ngroups == r->capgroups) {
        size_t cap = r->capgroups ? r->capgroups * 2 : 16;
        PqGroupDesc *p = realloc(r->groups, cap * sizeof(*p));
        if (!p) return PQ_ALLOC;
        r->groups = p; r->capgroups = cap;
    }
    r->groups[r->ngroups++] = (PqGroupDesc){r->rows, rows, meta_off, meta_len};
    r->rows += rows;
    return PQ_OK;
}

static PqStatus pq_footer(PqReader *r) {
    size_t size = r->file_size;
    if (size < 12) return PQ_INVALID;
    uint8_t head[4], tail[8];
    PqStatus s = pq_read(r, 0, head, 4);
    if (s != PQ_OK || (s = pq_read(r, size - 8, tail, 8)) != PQ_OK) return s;
    if (memcmp(head, "PAR1", 4) || memcmp(tail + 4, "PAR1", 4)) return PQ_INVALID;
    size_t n = (size_t)pq_word(tail, 4);
    if (!n || n > size - 12) return PQ_INVALID;
    if (n > PQ_PAGE) return PQ_META_LIMIT;
    r->data_end = size - 8 - n;
    if ((s = pq_load(r, &r->meta, r->data_end, n)) != PQ_OK) return s;
    r->capgroups = 64;
    r->groups = (PqGroupDesc *)malloc(r->capgroups * sizeof(*r->groups));
    if (!r->groups) return PQ_ALLOC;
    int64_t rc = pq_as_parse_footer(r->meta.p, (int64_t)n, (uint8_t *)&r->sb, (int64_t)sizeof(r->sb),
                                    (uint8_t *)r->groups, (int64_t)(r->capgroups * sizeof(*r->groups)));
    if (rc == PQ_NEED_GROUPS) {
        size_t need = (size_t)r->sb.hdr.ngroups;
        PqGroupDesc *p = (PqGroupDesc *)realloc(r->groups, need * sizeof(*r->groups));
        if (!p) return PQ_ALLOC;
        r->groups = p; r->capgroups = need;
        rc = pq_as_parse_footer(r->meta.p, (int64_t)n, (uint8_t *)&r->sb, (int64_t)sizeof(r->sb),
                                (uint8_t *)r->groups, (int64_t)(need * sizeof(*r->groups)));
    }
    if (rc != PQ_OK) return (PqStatus)rc;
    r->cols = (size_t)r->sb.hdr.cols;
    r->ngroups = (size_t)r->sb.hdr.ngroups;
    r->rows = (uint64_t)r->sb.hdr.rows;
    return PQ_OK;
}

static PqStatus pq_chunk_init(PqReader *r, PqGroupDesc g, size_t index, PqDecode *d) {
    PqChunkCtx cc;
    memset(&cc, 0, sizeof(cc));
    cc.meta_off = (int64_t)g.meta_off; cc.meta_len = (int64_t)g.meta_len;
    cc.col_idx = (int64_t)index; cc.g_rows = (int64_t)g.rows; cc.data_end = (int64_t)r->data_end;
    int64_t rc = pq_as_parse_chunk(r->meta.p, (int64_t)r->meta.n, (const uint8_t *)&r->sb.col[index],
                                   (int64_t)sizeof(PqColDesc), (uint8_t *)&cc, (int64_t)sizeof(cc));
    if (rc != PQ_OK) return (PqStatus)rc;
    d->codec = cc.codec; d->type = cc.type; d->cells = cc.cells;
    d->size = cc.size; d->data = cc.data; d->dict = cc.dict;
    uint64_t start = (uint64_t)(d->dict >= 0 ? d->dict : d->data);
    d->first = d->anchor = d->resume = d->next = (PqPosition){.pos = start};
    d->initialized = true;
    return PQ_OK;
}

static PqStatus pq_page_bytes(PqReader *r, size_t at, size_t n, PqSpan *out) {
    PqBuf *b = &r->input;
    size_t skip = at >= r->input_at ? at - r->input_at : SIZE_MAX;
    if (skip <= b->n && n <= b->n - skip) { *out = (PqSpan){b->p + skip, n}; return PQ_OK; }
    if (skip <= b->n) {
        size_t keep = b->n - skip;
        if (keep && skip) memmove(b->p, b->p + skip, keep);
        b->n = keep;
    } else b->n = 0;
    r->input_at = at;
    if (!pq_grow(r, b, n - b->n, PQ_MEMORY)) return PQ_ALLOC;
    PqStatus s = pq_read(r, at + b->n, b->p + b->n, n - b->n);
    if (s != PQ_OK) return s;
    b->n = n; *out = (PqSpan){b->p, n};
    return PQ_OK;
}
static PqStatus pq_load_page(PqReader *r, size_t at, size_t limit, PqPageCtx *pc, PqSpan *body, uint64_t *next) {
    size_t available = limit - at, max = available < PQ_PAGE ? available : PQ_PAGE;
    size_t n = available <= (1u << 20) ? available : 4096, head = 0;
    PqSpan bytes;
    for (;;) {
        PqStatus s = pq_page_bytes(r, at, n, &bytes);
        if (s != PQ_OK) return s;
        if (pq_as_parse_page_hdr(bytes.p, (int64_t)bytes.n, (uint8_t *)pc, (int64_t)sizeof(*pc))) {
            head = (size_t)pc->head_len; break;
        }
        if (n == max) return max == available ? PQ_INVALID : PQ_META_LIMIT;
        n = n > max / 2 ? max : n * 2;
    }
    if ((uint64_t)pc->compressed > available - head) return PQ_INVALID;
    if (pc->raw > PQ_PAGE || pc->compressed > PQ_PAGE || pc->n > PQ_CELLS) return PQ_PAGE_LIMIT;
    size_t size = head + (size_t)pc->compressed;
    if (size > bytes.n) { PqStatus s = pq_page_bytes(r, at, size, &bytes); if (s != PQ_OK) return s; }
    *body = (PqSpan){bytes.p + head, size - head};
    if ((pc->flags & 1u) && (uint32_t)pq_as_crc32(body->p, (int64_t)body->n, (const uint8_t *)pq_crc_nibble_tab, (int64_t)sizeof pq_crc_nibble_tab) != pc->crc) return PQ_INVALID;
    *next = at + size;
    return PQ_OK;
}

static PqStatus pq_data_page(PqReader *r, const PqColDesc *col, const PqPageCtx *pc,
                             PqSpan page_buf, size_t v2_lev_len, PqDecode *d, PqPosition *pos,
                             uint64_t limit, uint64_t begin, uint64_t need, uint64_t *end, uint64_t *count) {
    PqCache *dst = &d->window;
    PqDpCtx dp;
    memset(&dp, 0, sizeof(dp));
    dp.col_type = col->type; dp.col_list = col->list_w; dp.col_def = col->def; dp.col_empty = col->empty;
    dp.p_n = pc->n; dp.p_enc = pc->enc; dp.p_def = pc->def; dp.p_rep = pc->rep;
    dp.p_rows = pc->rows; dp.p_nulls = pc->nulls; dp.p_v2 = (pc->flags & 4u) ? 1 : 0;
    dp.has_dict = d->has_dict ? 1 : 0; dp.dict_count = (int64_t)d->dict_count; dp.v2_lev_len = (int64_t)v2_lev_len;
    dp.pos_rows = (int64_t)pos->rows; dp.pos_in_list = pos->in_list ? 1 : 0;
    dp.limit = (int64_t)limit; dp.begin_row = (int64_t)begin; dp.need_row = (int64_t)need;
    dp.end_row = (int64_t)*end; dp.count = (int64_t)*count; dp.prefetch = (int64_t)dst->prefetch;
    dp.dst_data_n = (int64_t)dst->data.n; dp.dst_str_n = (int64_t)dst->str.n; dp.dst_list_n = (int64_t)dst->list.n;
    const uint8_t *dbp = d->dict_buf.p ? d->dict_buf.p : (const uint8_t *)"";
    int64_t rc = pq_as_dp_plan((uint8_t *)&dp, (int64_t)sizeof(dp), page_buf.p, (int64_t)page_buf.n, dbp, (int64_t)d->dict_buf.n);
    if (rc != PQ_OK) return (PqStatus)rc;
    if (!pq_grow_cache(r, dst, &dst->data, (size_t)dp.add_data) ||
        !pq_grow_cache(r, dst, &dst->str, (size_t)dp.add_str) ||
        !pq_grow_cache(r, dst, &dst->list, (size_t)dp.add_list)) return PQ_ALLOC;
    if (dp.add_list > 0) {
        dp.status = 0;
        (void)pq_as_dp_fill((uint8_t *)&dp, (int64_t)sizeof(dp), page_buf.p, (int64_t)page_buf.n, dst->list.p + dst->list.n, dp.add_list);
        dst->list.n += (size_t)dp.add_list;
    }
    if (dp.kept > 0) {
        bool indexed = pc->enc != 0;
        if (!indexed && col->type != PQ_BYTES) {
            unsigned w = pq_width((PqType)col->type);
            memcpy(dst->data.p + dst->data.n, page_buf.p + (size_t)dp.val_off + (size_t)dp.first_plain * w, (size_t)dp.add_data);
        } else if (!indexed) {
            dp.status = 1;
            (void)pq_as_dp_fill((uint8_t *)&dp, (int64_t)sizeof(dp), page_buf.p, (int64_t)page_buf.n, dst->data.p + dst->data.n, dp.add_data);
            dp.status = 2;
            (void)pq_as_dp_fill((uint8_t *)&dp, (int64_t)sizeof(dp), page_buf.p, (int64_t)page_buf.n, dst->str.p + dst->str.n, dp.add_str);
        } else if (col->type != PQ_BYTES) {
            dp.status = 3;
            (void)pq_as_dp_fill((uint8_t *)&dp, (int64_t)sizeof(dp), page_buf.p, (int64_t)page_buf.n, dst->data.p + dst->data.n, dp.add_data);
            dp.status = 4;
            (void)pq_as_dp_fill((uint8_t *)&dp, (int64_t)sizeof(dp), dbp, (int64_t)d->dict_buf.n, dst->data.p + dst->data.n, dp.add_data);
        } else {
            dp.status = ((dp.kept * 4) << 4) | 3;
            (void)pq_as_dp_fill((uint8_t *)&dp, (int64_t)sizeof(dp), page_buf.p, (int64_t)page_buf.n, dst->str.p + dst->str.n, dp.add_str);
            uint64_t hdr2[2] = {(uint64_t)dst->data.n, (uint64_t)dp.kept};
            memcpy(d->dict_buf.p + 8, hdr2, 16);
            (void)pq_as_dp_gather_bytes(d->dict_buf.p, (int64_t)d->dict_buf.n, dst->str.p + dst->str.n, dp.add_str, dst->data.p + dst->data.n, dp.add_data);
        }
        dst->data.n += (size_t)dp.add_data;
        dst->str.n += (size_t)dp.add_str;
    }
    *end = (uint64_t)dp.end_row; pos->rows = (uint64_t)dp.new_rows;
    pos->in_list = dp.new_in_list != 0; *count = (uint64_t)dp.new_count;
    return PQ_OK;
}

static PqStatus pq_decode_window(PqReader *r, PqGroupDesc g, size_t index,
                                 uint64_t begin, uint64_t need, uint64_t end, size_t prefetch) {
    PqDecode *d = &r->decode[index];
    const PqColDesc *col = &r->sb.col[index];
    if (!d->initialized) { PqStatus s = pq_chunk_init(r, g, index, d); if (s != PQ_OK) return s; }
    uint64_t start = (uint64_t)(d->dict >= 0 ? d->dict : d->data), limit = start + (uint64_t)d->size;
    PqPosition pos = d->first;
    if (d->anchor.rows <= begin && d->anchor.pos > pos.pos) pos = d->anchor;
    if (d->resume.rows <= begin && d->resume.pos > pos.pos) pos = d->resume;
    if (d->next.rows <= begin && d->next.pos > pos.pos) pos = d->next;
    PqPosition anchor = pos, resume = pos, next = pos, target = pos;
    bool reload = d->first.pos > start && !d->has_dict;
    if (reload) pos = (PqPosition){.pos = start};
    PqCache *dst = &d->window;
    dst->data.n = dst->str.n = dst->list.n = 0;
    dst->prefetch = col->list_w || col->type == PQ_BYTES ? prefetch : 0;
    if (col->type == PQ_BYTES && !pq_offset(r, dst, &dst->str, 0)) return PQ_ALLOC;
    uint64_t count = 0;
    while (pos.pos < limit) {
        PqPageCtx pc; PqSpan body;
        uint64_t at = pos.pos;
        if (!reload) {
            if (pos.rows <= begin) anchor = pos;
            if (pos.rows <= need) resume = pos;
            if (pos.rows <= end) next = pos;
        }
        PqStatus s = pq_load_page(r, (size_t)at, (size_t)limit, &pc, &body, &pos.pos);
        if (s != PQ_OK) return s;
        bool is_v2 = (pc.flags & 4u) != 0, is_dict = (pc.flags & 8u) != 0, comp_vals = (pc.flags & 16u) != 0;
        if (reload && (!is_dict || pos.pos != d->first.pos)) return PQ_INVALID;
        if (pc.kind == 1) continue;
        if (pc.n < 0 || pc.enc < 0) return PQ_INVALID;
        if (is_dict) {
            if (d->has_dict || pos.has_data || at != start) return PQ_INVALID;
            if (pc.enc != 0 && pc.enc != 2) return PQ_ENCODING;
        } else {
            bool inline_dict = d->has_dict && (d->dict < 0 || d->dict == d->data);
            if (at < (uint64_t)d->data || (!pos.has_data && !inline_dict && at != (uint64_t)d->data) ||
                (d->dict >= 0 && !d->has_dict) || (uint64_t)pc.n > (uint64_t)d->cells - pos.cells) return PQ_INVALID;
        }
        size_t lev_len = 0, raw = (size_t)pc.raw;
        PqSpan input = body, page_buf = body;
        if (is_v2) {
            if (pc.rep < 0 || pc.def < 0) return PQ_INVALID;
            uint64_t len = (uint64_t)pc.rep + (uint64_t)pc.def;
            if (len > raw || len > body.n) return PQ_INVALID;
            lev_len = (size_t)len; input.p += len; input.n -= len; raw -= len;
        }
        if (d->codec == 1 && (!is_v2 || comp_vals)) {
            if (input.n || raw) {
                r->raw.n = 0;
                if (!pq_grow(r, &r->raw, lev_len + (raw ? raw : 1), PQ_MEMORY)) return PQ_ALLOC;
                if (lev_len) memcpy(r->raw.p, body.p, lev_len);
                if (!pq_as_snappy(input.p, (int64_t)input.n, r->raw.p + lev_len, (int64_t)raw)) return PQ_INVALID;
                page_buf = (PqSpan){r->raw.p, lev_len + raw};
                input = (PqSpan){r->raw.p + lev_len, raw};
            } else page_buf = (PqSpan){body.p, lev_len};
        } else if (input.n != raw) return PQ_INVALID;
        if (is_dict) {
            unsigned w = pq_width((PqType)col->type);
            size_t need_b = 0;
            if (col->type != PQ_BYTES) {
                if ((uint64_t)pc.n > input.n / w || input.n != (size_t)pc.n * w) return PQ_INVALID;
                need_b = input.n;
            } else {
                if ((uint64_t)pc.n > input.n / 4) return PQ_INVALID;
                need_b = 24u + ((size_t)pc.n + 1u) * 8u + (input.n - (size_t)pc.n * 4u);
            }
            d->dict_buf.n = 0;
            if (!pq_grow(r, &d->dict_buf, need_b ? need_b : 1, PQ_MEMORY)) return PQ_ALLOC;
            int64_t rc = pq_as_parse_dict(input.p, (int64_t)input.n, d->dict_buf.p, (int64_t)need_b,
                                          pc.n, col->type == PQ_BYTES ? 0 : (int64_t)w);
            if (rc != PQ_OK) { pq_buf_free(r, &d->dict_buf); return (PqStatus)rc; }
            d->dict_buf.n = need_b; d->dict_count = (uint64_t)pc.n; d->has_dict = true;
            if (reload) { pos = target; reload = false; } else d->first = anchor = resume = next = pos;
        } else {
            s = pq_data_page(r, col, &pc, page_buf, lev_len, d, &pos, g.rows, begin, need, &end, &count);
            if (s != PQ_OK) return s;
            pos.cells += (uint64_t)pc.n; pos.has_data = true;
            if (pos.rows == need) resume = pos;
            if (pos.rows == end) next = pos;
            if (end < g.rows && (pos.rows > end || (!col->list_w && pos.rows == end))) break;
        }
    }
    if (pos.pos == limit && (pos.rows != g.rows || pos.cells != (uint64_t)d->cells || (d->dict >= 0 && !d->has_dict)))
        return PQ_INVALID;
    if (col->list_w) {
        if (dst->list.n / 8 != end - begin) return PQ_INVALID;
        if (!pq_offset(r, dst, &dst->list, count)) return PQ_ALLOC;
    } else if (count != end - begin) return PQ_INVALID;
    d->anchor = anchor; d->resume = resume; d->next = next; d->begin = begin; d->end = end; d->ready = true;
    return PQ_OK;
}
static void pq_drop_window(PqReader *r, PqDecode *d) { pq_cache_free(r, &d->window); d->ready = false; }
static PqStatus pq_decode(PqReader *r, PqGroupDesc g, size_t index, uint64_t begin, uint64_t need, uint64_t end, size_t prefetch) {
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
        size_t bytes = d->dict_buf.cap;
        if (bytes <= PQ_DICT_CACHE - r->dict_used) { r->dict_used += bytes; d->dict_cached = true; }
        else { pq_buf_free(r, &d->dict_buf); d->has_dict = false; }
    }
    return s;
}

/* Arrow IPC thin I/O wrappers around pq_as_arrow_* leaves. */
static PqStatus pq_arrow_read_msg(PqReader *r, PqBuf *buf, size_t at, bool want_schema,
                                  PqArrowMsgCtx *mc, size_t *out_meta_sz, size_t *out_body_at, size_t *out_next) {
    size_t limit = r->data_end;
    uint8_t prefix[4];
    if (at > limit || limit - at < 4) return PQ_INVALID;
    PqStatus s = pq_read(r, at, prefix, 4);
    if (s != PQ_OK) return s;
    uint64_t len = pq_word(prefix, 4);
    size_t start = at + 4;
    if (len == UINT32_MAX) {
        if (limit - start < 4) return PQ_INVALID;
        if ((s = pq_read(r, start, prefix, 4)) != PQ_OK) return s;
        len = pq_word(prefix, 4); start += 4;
    }
    memset(mc, 0, sizeof(*mc));
    *out_next = start; *out_meta_sz = 0; *out_body_at = start;
    if (!len) return PQ_OK;
    if (len > limit - start) return PQ_INVALID;
    if (len > PQ_PAGE) return PQ_META_LIMIT;
    if ((s = pq_load(r, buf, start, (size_t)len)) != PQ_OK) return s;
    *out_body_at = start + (size_t)len;
    mc->status = want_schema ? 1 : 0;
    mc->body_size = (int64_t)(limit - *out_body_at);
    int64_t rc = pq_as_arrow_parse_msg(buf->p, (int64_t)buf->n, (uint8_t *)&r->sb, (int64_t)sizeof(r->sb),
                                       (uint8_t *)mc, (int64_t)sizeof(*mc));
    if (rc != PQ_OK) return (PqStatus)rc;
    *out_meta_sz = *out_body_at - at;
    *out_next = *out_body_at + (size_t)mc->body_size;
    return PQ_OK;
}
static PqStatus pq_arrow_open(PqReader *r) {
    size_t size = r->file_size, msz, bat, nxt;
    PqArrowMsgCtx mc;
    uint8_t head[6], tail[10];
    if (size < 6) return PQ_INVALID;
    PqStatus s = pq_read(r, 0, head, 6);
    if (s != PQ_OK) return s;
    r->data_end = size;
    if (!memcmp(head, "ARROW1", 6)) {
        if (size < 18 || (s = pq_read(r, size - 10, tail, 10)) != PQ_OK) return size < 18 ? PQ_INVALID : s;
        if (memcmp(tail + 4, "ARROW1", 6)) return PQ_INVALID;
        uint64_t n = pq_word(tail, 4);
        if (!n || n > size - 18) return PQ_INVALID;
        if (n > PQ_PAGE) return PQ_META_LIMIT;
        r->data_end = size - 10 - (size_t)n;
        if ((s = pq_load(r, &r->meta, r->data_end, (size_t)n)) != PQ_OK) return s;
        uint8_t dummy[24];
        int64_t rc = pq_as_arrow_parse_footer(r->meta.p, (int64_t)n, (uint8_t *)&r->sb, (int64_t)sizeof(r->sb), dummy, 0);
        if (rc != PQ_OK && rc != PQ_NEED_GROUPS) return (PqStatus)rc;
        r->cols = (size_t)r->sb.hdr.cols;
        size_t bo = (size_t)r->sb.hdr.e0, bl = (size_t)r->sb.hdr.e1, end = 8;
        for (size_t i = 0; i < bl; i += 24) {
            const uint8_t *b = r->meta.p + bo + i;
            uint64_t start = pq_word(b, 8);
            if (start < end || start > r->data_end) return PQ_INVALID;
            if ((s = pq_arrow_read_msg(r, &r->raw, (size_t)start, false, &mc, &msz, &bat, &nxt)) != PQ_OK) return s;
            if (!mc.kind || msz != pq_word(b + 8, 4) || (uint64_t)mc.body_size != pq_word(b + 16, 8)) return PQ_INVALID;
            if ((s = pq_group_push(r, (uint64_t)mc.rows, start, 0)) != PQ_OK) return s;
            end = nxt;
        }
    } else {
        if ((s = pq_arrow_read_msg(r, &r->meta, 0, true, &mc, &msz, &bat, &nxt)) != PQ_OK) return s;
        if (!mc.kind) return PQ_INVALID;
        r->cols = (size_t)r->sb.hdr.cols;
        for (size_t at = nxt; at < size; at = nxt) {
            if ((s = pq_arrow_read_msg(r, &r->raw, at, false, &mc, &msz, &bat, &nxt)) != PQ_OK) return s;
            if (!mc.kind) return nxt == size ? PQ_OK : PQ_INVALID;
            if ((s = pq_group_push(r, (uint64_t)mc.rows, at, 0)) != PQ_OK) return s;
        }
    }
    return PQ_OK;
}
static PqStatus pq_arrow_views(PqReader *r, PqGroupDesc g) {
    r->cached = SIZE_MAX;
    PqArrowMsgCtx mc; size_t msz, bat, nxt;
    PqStatus s = pq_arrow_read_msg(r, &r->raw, (size_t)g.meta_off, false, &mc, &msz, &bat, &nxt);
    if (s != PQ_OK) return s;
    if (!mc.kind || (uint64_t)mc.rows != g.rows) return PQ_INVALID;
    if ((s = pq_load(r, &r->input, bat, (size_t)mc.body_size)) != PQ_OK) return s;
    int64_t args[5] = {mc.nodes_off, mc.nodes_len, mc.bufs_off, mc.bufs_len, (int64_t)g.rows};
    memcpy(r->sb.work, args, sizeof(args));
    return (PqStatus)pq_as_arrow_validate_views(r->raw.p, (int64_t)r->raw.n, r->input.p, (int64_t)r->input.n,
                                                (uint8_t *)&r->sb, (int64_t)sizeof(r->sb));
}

/* Projection parsing and tensor emission (dense/prep f32 + raw/ids/mod/hash CSR). */
typedef enum { PP_RAW, PP_DENSE, PP_PREP, PP_IDS, PP_MOD, PP_HASH } PqMode;
typedef struct { size_t col; PqMode mode; FpHash alg; uint64_t seed, buckets; FpDenseCol cfg; } PqProject;
static char *pq_token(char **rest) {
    char *s = *rest;
    if (s) { char *e = strchr(s, ','); if (e) *e++ = '\0'; *rest = e; }
    return s;
}
static bool pq_projection(PqReader *r, char *text, PqProject *p, PqStatus *status) {
    uint64_t col;
    char *idx = pq_token(&text), *mode = pq_token(&text);
    if (!mode || !rt_parse_u64(idx, &col) || col >= r->cols) return false;
    const PqColDesc *c = &r->sb.col[col];
    if (c->type == PQ_BAD) { *status = PQ_TYPE; return false; }
    p->col = (size_t)col;
    if (!strcmp(mode, "raw")) p->mode = PP_RAW;
    else if (!strcmp(mode, "dense")) p->mode = PP_DENSE;
    else if (!strcmp(mode, "prep")) {
        p->mode = PP_PREP;
        double a[8];
        for (size_t i = 0; i < 8; ++i) {
            uint64_t bits;
            if (!rt_parse_u64(pq_token(&text), &bits)) return false;
            memcpy(&a[i], &bits, 8);
            if (!isfinite(a[i])) return false;
        }
        if (a[1] > a[2] || (a[3] != 0 && a[3] != 1) || a[7] <= 0 || (a[4] != 0 && a[4] != 1 && a[4] != 2)) return false;
        double scale = a[4] == 2 ? a[6] - a[5] : a[6];
        if (a[4] && (!isfinite(scale) || scale < 0)) return false;
        p->cfg = (FpDenseCol){a[0], a[1], a[2], a[5], fmax(scale, a[7]), a[3] != 0, a[4] != 0};
    } else if (!strcmp(mode, "ids")) p->mode = PP_IDS;
    else if (!strcmp(mode, "mod")) {
        p->mode = PP_MOD;
        if (!rt_parse_u64(pq_token(&text), &p->buckets) || !p->buckets || p->buckets > INT64_MAX) return false;
    } else {
        p->mode = PP_HASH;
        if (!strcmp(mode, "murmur32")) p->alg = FP_MUR32;
        else if (!strcmp(mode, "murmur128")) p->alg = FP_MUR128;
        else if (!strcmp(mode, "xxh64")) p->alg = FP_XXH64;
        else return false;
        if (!rt_parse_u64(pq_token(&text), &p->seed) || (p->alg != FP_XXH64 && p->seed > UINT32_MAX) ||
            !rt_parse_u64(pq_token(&text), &p->buckets) || !p->buckets || p->buckets > INT64_MAX) return false;
    }
    if (text) return false;
    if (p->mode == PP_HASH) return c->type == PQ_BYTES || c->type == PQ_I32 || c->type == PQ_I64;
    if (p->mode == PP_MOD || p->mode == PP_IDS) return c->type == PQ_I32 || c->type == PQ_I64;
    return !c->list_w && c->type != PQ_BYTES;
}
static bool pq_dense_mode(PqMode m) { return m == PP_DENSE || m == PP_PREP; }
static int64_t pq_signed(uint64_t bits, unsigned w) {
    if (w == 4) return bits <= INT32_MAX ? (int64_t)bits : (int64_t)bits - (INT64_C(1) << 32);
    return bits <= INT64_MAX ? (int64_t)bits : -1 - (int64_t)(UINT64_MAX - bits);
}
static double pq_number(PqType t, uint64_t bits) {
    if (t == PQ_F32) { uint32_t b = (uint32_t)bits; float x; memcpy(&x, &b, 4); return x; }
    if (t == PQ_F64) { double x; memcpy(&x, &bits, 8); return x; }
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
        if (p->mode == PP_DENSE && t == PQ_F32) { uint32_t b = (uint32_t)bits; memcpy(out + i * stride, &b, 4); continue; }
        if (p->mode == PP_DENSE && t == PQ_I64) { out[i * stride] = (float)pq_signed(bits, 8); continue; }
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
typedef struct { RtState *st; size_t bytes, count; int slots[1 + 2 * PQ_COLS]; } PqOutputs;
static void *pq_tensor(PqOutputs *o, RtDtype dt, size_t n, uint64_t *h) {
    unsigned w = dt == DT_F32 || dt == DT_I32 ? 4 : 8;
    if (n > (PQ_MEMORY - o->bytes) / w || o->count == 1 + 2 * PQ_COLS) return NULL;
    char err[128];
    int slot = rt_alloc_slot_ex(o->st, dt, (int64_t)n, false, h, err, sizeof(err));
    if (slot < 0) return NULL;
    o->slots[o->count++] = slot; o->bytes += n * w;
    return o->st->slots[slot].host_ptr;
}
static void pq_outputs_free(PqOutputs *o) { while (o->count) rt_free_slot_idx(o->st, o->slots[--o->count]); }
static bool pq_offset_range(PqSpan b, unsigned w, size_t start, size_t n) {
    return (w == 4 || w == 8) && start < b.n / w && n < b.n / w - start;
}
static uint64_t pq_list_at(PqView v, size_t i) { return v.lw ? pq_word(v.list.p + i * v.lw, v.lw) : i; }
static PqStatus pq_emit(PqOutputs *o, PqType t, PqView v, const PqProject *p,
                        size_t start, size_t n, uint64_t *val, size_t *count, uint64_t *off) {
    unsigned w = pq_width(t);
    if (p->mode == PP_RAW) {
        if (t == PQ_BYTES || t == PQ_BAD || !n || !pq_scalar_range(v, start, n, w)) return PQ_INVALID;
        RtDtype dt = t == PQ_F32 ? DT_F32 : t == PQ_F64 ? DT_F64 : t == PQ_I32 ? DT_I32 : DT_I64;
        void *out = pq_tensor(o, dt, n, val);
        if (!out) return PQ_ALLOC;
        memcpy(out, v.data.p + start * w, n * w);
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
    if (pq_as_emit_offsets(v.list.p ? v.list.p : (const uint8_t *)"", (int64_t)v.list.n,
                           (uint8_t *)offsets, (int64_t)((n + 1) * 8),
                           ((int64_t)start << 4) | (int64_t)v.lw, (int64_t)n) != 0) return PQ_INVALID;
    if (t == PQ_BYTES) {
        if (*count) {
            const uint8_t *base = v.data.p ? v.data.p : (const uint8_t *)"";
            uint64_t lo = pq_word(v.str.p + first * v.sw, v.sw);
            if (lo > v.data.n) return PQ_INVALID;
            for (size_t i = first; i < last; ++i) {
                uint64_t hi = pq_word(v.str.p + (i + 1) * v.sw, v.sw);
                if (hi < lo || hi > v.data.n) return PQ_INVALID;
                values[i - first] = fp_bucket(fp_hash_bytes(p->alg, base + lo, (size_t)(hi - lo), p->seed), p->buckets);
                lo = hi;
            }
        }
    } else if (*count) {
        PqEmitCtx ec = {(int64_t)p->mode, (int64_t)t, (int64_t)p->alg, (int64_t)p->seed,
                        (int64_t)p->buckets, (int64_t)first, (int64_t)last, 0};
        if (pq_as_emit_vals((const uint8_t *)&ec, (int64_t)sizeof(ec), v.data.p, (int64_t)v.data.n,
                            (uint8_t *)values, (int64_t)(*count * 8)) != 0) return PQ_INVALID;
    }
    return PQ_OK;
}

static PqReader pq_readers[PQ_OPEN_MAX];
static uint64_t pq_next_id = 1;
static void pq_cleanup(void) { for (size_t i = 0; i < PQ_OPEN_MAX; ++i) pq_destroy(&pq_readers[i]); }
static void pq_cleanup_owner(const void *owner) {
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i) if (pq_readers[i].id && pq_readers[i].owner == owner) pq_destroy(&pq_readers[i]);
}
static PqStatus pq_open_ref(PqReader *r, bool arrow, const RtPathRef *ref) {
    int fd = rt_pg_open_read(ref);
    if (fd < 0) return PQ_IO;
    struct stat sb;
    if (fstat(fd, &sb) || !S_ISREG(sb.st_mode) || sb.st_size <= 0 || (uintmax_t)sb.st_size > PTRDIFF_MAX) {
        close(fd); return PQ_INVALID;
    }
    r->fd = fd; r->file_size = (size_t)sb.st_size; r->arrow = arrow; r->cached = SIZE_MAX;
    PqStatus s = arrow ? pq_arrow_open(r) : pq_footer(r);
    if (s != PQ_OK) pq_destroy(r);
    return s;
}
static void pq_error(int fd, uint64_t req, PqStatus s, bool arrow, bool opening) {
    static const char *const msgs[] = {
        NULL, NULL, "columnar reader allocation or 256 MiB memory limit",
        "cannot open or read columnar input", "columnar input changed size while open",
        "unsupported columnar schema shape, byte order or column count", "unsupported column type",
        "unsupported Parquet codec (only UNCOMPRESSED and SNAPPY)", "unsupported Parquet page encoding",
        "null value in a projected scalar or list item", "unsupported columnar file version",
        "columnar row-group/RecordBatch count or total row limit exceeded", "columnar metadata exceeds 64 MiB",
        "Parquet page exceeds 64 MiB or 8,388,608 cells", "Arrow RecordBatch exceeds 256 MiB or 8,388,608 rows",
        "external or encrypted Parquet column chunks are unsupported",
        "Arrow IPC dictionaries or variadic buffers are unsupported"
    };
    const char *code = s >= PQ_SCHEMA ? "ERR_UNSUPPORTED" : (s == PQ_IO || s == PQ_CHANGED) ? "ERR_IO" :
                       s == PQ_ALLOC ? "ERR_ALLOC" : "ERR_INVALID_ARG";
    const char *msg = (s == PQ_CODEC && arrow) ? "unsupported Arrow IPC compression codec"
                    : (s < (PqStatus)(sizeof(msgs) / sizeof(msgs[0])) && msgs[s]) ? msgs[s]
                    : (opening ? "invalid columnar file metadata" : "invalid column data, selected value or batch range");
    send_err(fd, req, 0, code, msg);
}
static void pq_schema_reply(int fd, uint64_t req, const PqReader *r) {
    char out[64 + PQ_COLS * (PQ_NAME * 2 + 32)];
    size_t used = (size_t)snprintf(out, sizeof(out), "%" PRIu64 " %zu", r->rows, r->cols);
    for (size_t i = 0; i < r->cols; ++i) {
        const PqColDesc *c = &r->sb.col[i];
        out[used++] = ' ';
        int64_t hw = pq_as_hex_codec(r->meta.p + c->name_off, c->name_len, (uint8_t *)out + used, (int64_t)(sizeof(out) - used), 1);
        if (hw > 0) used += (size_t)hw;
        used += (size_t)snprintf(out + used, sizeof(out) - used, " %s %u", pq_types[c->type], c->list_w != 0);
    }
    send_ok(fd, req, out);
}
static PqView pq_get_view(const PqReader *r, size_t index, PqType t) {
    if (r->arrow) {
        const PqViewDesc *vd = &r->sb.view[index];
        const uint8_t *bp = r->input.p;
        return (PqView){{vd->data_len ? bp + vd->data_off : NULL, (size_t)vd->data_len},
                        {vd->str_len ? bp + vd->str_off : NULL, (size_t)vd->str_len},
                        {vd->list_len ? bp + vd->list_off : NULL, (size_t)vd->list_len},
                        vd->sw, vd->lw, (uint64_t)vd->count, vd->nulls != 0};
    }
    const PqCache *a = &r->decode[index].window;
    return (PqView){{a->data.p, a->data.n}, {a->str.p, a->str.n}, {a->list.p, a->list.n},
                    8, a->list.n ? 8u : 0u, t == PQ_BYTES ? a->str.n / 8 - 1 : a->data.n / pq_width(t), false};
}
static void pq_batch_reply(RtState *st, int fd, uint64_t req, PqReader *r, uint64_t row, uint64_t want,
                           const PqProject *proj, size_t nproj) {
    struct stat sb;
    if (fstat(r->fd, &sb)) { pq_error(fd, req, PQ_IO, r->arrow, false); return; }
    if ((uintmax_t)sb.st_size != r->file_size) { pq_error(fd, req, PQ_CHANGED, r->arrow, false); return; }
    if (row == r->rows) { send_ok(fd, req, "0 0 0"); return; }
    size_t lo = (size_t)pq_as_find_group((const uint8_t *)r->groups, (int64_t)(r->ngroups * sizeof(*r->groups)),
                                         (int64_t)r->ngroups, (int64_t)row);
    PqGroupDesc g = r->groups[lo];
    uint64_t offset = row - g.row, left = g.rows - offset;
    if (!r->arrow && left > PQ_WINDOW - offset % PQ_WINDOW) left = PQ_WINDOW - offset % PQ_WINDOW;
    size_t n = (size_t)(left < want ? left : want);
    PqOutputs outputs = {.st = st};
    PqStatus s = PQ_OK;
    if (lo != r->cached) {
        if (r->arrow) { if ((s = pq_arrow_views(r, g)) != PQ_OK) goto error; }
        else pq_clear(r);
        r->cached = lo;
    }
    size_t d = 0, wide = 0;
    bool seen[PQ_COLS] = {0};
    for (size_t i = 0; i < nproj; ++i) {
        size_t idx = proj[i].col;
        d += pq_dense_mode(proj[i].mode);
        if (!seen[idx] && (r->sb.col[idx].list_w || r->sb.col[idx].type == PQ_BYTES)) ++wide;
        seen[idx] = true;
    }
    size_t prefetch = wide ? PQ_MEMORY / (4 * wide) : PQ_PREFETCH;
    if (prefetch < (256u << 10)) prefetch = 256u << 10;
    if (prefetch > PQ_PREFETCH) prefetch = PQ_PREFETCH;
    uint64_t dense = 0; float *matrix = NULL;
    if (d && !(matrix = pq_tensor(&outputs, DT_F32, n * d, &dense))) { s = PQ_ALLOC; goto error; }
    char out[64 + PQ_COLS * 64];
    size_t used = (size_t)snprintf(out, sizeof(out), "%zu %" PRIu64 " %zu", n, dense, d), j = 0;
    for (size_t i = 0; i < nproj; ++i) {
        size_t idx = proj[i].col;
        PqType t = (PqType)r->sb.col[idx].type;
        size_t begin = (size_t)offset;
        if (r->arrow) { if (r->sb.view[idx].nulls) { s = PQ_NULL; goto error; } }
        else {
            if ((s = pq_decode(r, g, idx, offset, offset + n, offset + left, prefetch)) != PQ_OK) goto error;
            begin = (size_t)(offset - r->decode[idx].begin);
        }
        PqView v = pq_get_view(r, idx, t);
        if (pq_dense_mode(proj[i].mode)) {
            if (!pq_emit_dense(t, v, &proj[i], begin, n, matrix + j++, d)) { s = PQ_INVALID; goto error; }
        } else {
            uint64_t h, off = 0; size_t count;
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
    bool arrow = !strncmp(verb, "ARROW_", 6);
    if (!arrow && strncmp(verb, "PARQUET_", 8)) return false;
    const char *op = verb + (arrow ? 6 : 8);
    bool opening = !strcmp(op, "OPEN"), schema = !strcmp(op, "SCHEMA");
    bool close_p = !strcmp(op, "CLOSE"), read_p = !strcmp(op, "READ_BATCH");
    if (!opening && !schema && !close_p && !read_p) return false;
    if (st->is_cuda) { send_err(fd, req, 0, "ERR_UNSUPPORTED", "columnar reader requires a CPU session"); return true; }
    char *tokens[PQ_COLS + 3];
    int n = split_ws(rest, tokens, PQ_COLS + 3);
    if (n < 1 || (read_p ? n < 4 : n != 1)) goto args;
    if (opening) {
        char path[4096];
        size_t bytes = strnlen(tokens[0], sizeof(path) * 2);
        if (pq_as_hex_codec((const uint8_t *)tokens[0], (int64_t)bytes, (uint8_t *)path, (int64_t)sizeof(path), 0) < 0) goto args;
        RtPathRef ref; const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) { send_err(fd, req, 0, pcode, pmsg); return true; }
        for (size_t i = 0; i < PQ_OPEN_MAX; ++i) if (!pq_readers[i].id) {
            PqStatus s = pq_open_ref(&pq_readers[i], arrow, &ref);
            rt_pg_release(&ref);
            if (s != PQ_OK) pq_error(fd, req, s, arrow, true);
            else { pq_readers[i].id = pq_next_id++; pq_readers[i].owner = g_rt_reg_owner; send_ok_u64(fd, req, pq_readers[i].id); }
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
        if (close_p) { pq_destroy(r); send_ok(fd, req, NULL); }
        else if (schema) pq_schema_reply(fd, req, r);
        else {
            uint64_t row, want; PqProject proj[PQ_COLS];
            if (!rt_parse_u64(tokens[1], &row) || row > r->rows || !rt_parse_u64(tokens[2], &want) || !want || want > PQ_BATCH) goto args;
            for (int j = 3; j < n; ++j) {
                PqStatus s = PQ_INVALID;
                if (!pq_projection(r, tokens[j], &proj[j - 3], &s)) {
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
