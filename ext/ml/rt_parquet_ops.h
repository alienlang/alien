#ifndef ALIEN_ML_RT_PARQUET_OPS_H
#define ALIEN_ML_RT_PARQUET_OPS_H

#include <stddef.h>

/* Native CPU columnar input. Files must remain immutable while open. Positional
 * reads turn a short read into an error rather than a fault in mapped memory.
 * Output tensors own their storage and survive CLOSE. Step programs in
 * kernels/rt_parquet_{wire,arrow}_leaves.aln own every bound, offset and position:
 * C only allocates, reads and copies what they name. Dense numeric-to-f32 loops stay
 * in hardware C casts to avoid software FP overhead. */
#define PQ_COLS 64
#define PQ_NAME 128
#define PQ_OPEN_MAX 8
#define PQ_MEMORY (256u << 20)
#define PQ_PREFETCH (8u << 20)
#define PQ_DICT_CACHE (16u << 20)

typedef struct {
    const uint8_t *p;
    size_t n;
} PqSpan;
typedef enum { PQ_BAD = 0, PQ_I32 = 1, PQ_I64 = 2, PQ_F32 = 3, PQ_F64 = 4, PQ_BYTES = 5 } PqType;
static unsigned pq_width(PqType t) { return t == PQ_I32 || t == PQ_F32 ? 4 : 8; }

/* The leaves return these and further codes up to 16. see pq_error for the rest. */
typedef enum { PQ_OK = 0, PQ_INVALID = 1, PQ_ALLOC = 2, PQ_IO = 3, PQ_CHANGED = 4, PQ_TYPE = 6, PQ_NULL = 9 } PqStatus;
typedef enum { PP_RAW = 0, PP_DENSE = 1, PP_PREP = 2, PP_IDS = 3, PP_MOD = 4, PP_HASH = 5 } PqMode;

/* Pinned flat C-ABI structs shared with rt_parquet_{wire,arrow}_leaves.aln. */
typedef struct {
    uint64_t name_off, name_len, path[6];
    uint32_t type_id, list_w, depth, def, empty_lv, arrow_null;
    uint64_t bits;
} PqColDesc;
typedef struct { uint64_t row, rows, meta_off, meta_len; } PqGroup;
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
} PqProject;
typedef struct { uint8_t *p; size_t n, cap; } PqBuf;
typedef struct { PqBuf b[3]; size_t prefetch; } PqCache; /* values, string ends, list starts */
typedef struct {
    uint64_t chunk[8], position[16];
    PqCache window, dict;
    uint64_t begin, end;
    bool initialized, has_dict, dict_cached, ready;
} PqDecode;
typedef struct {
    PqSpan data, str, list;
    unsigned sw, lw;
    uint64_t count, nulls;
} PqView;
/* The leaves see everything before buf. */
typedef struct {
    uint64_t arrow, rows, cols, ngroups, capgroups, data_end, file_size, input_at, indexed;
    PqColDesc col[PQ_COLS];
    uint64_t chunk_offs[PQ_COLS];
    PqDecode decode[PQ_COLS];
    PqView views[PQ_COLS];
    PqBuf buf[3]; /* metadata, input, inflated page or Arrow message */
    PqGroup *groups;
    int fd;
    uint64_t id;
    size_t cached, used, dict_used, prefetch_cap;
    const void *owner;
} PqReader;
/* Page scratch: C reads the append cursors and the copies that the decoder deferred. */
typedef struct {
    uint64_t head[24], total, n[3], src_off, src_n, cursors[8], indexed, width, runs[48], copies;
    struct { uint64_t dst, src, n; } copy[32];
} PqPage;
/* One program run: the request, the operands of the operation it asks for, then private words. */
typedef enum { PQ_FILL = 1, PQ_PEEK, PQ_WORD, PQ_COPY, PQ_INFLATE, PQ_DECODE, PQ_GROUPS } PqOp;
typedef struct {
    uint64_t state, index, begin, need, end, prefetch;
    PqGroup group;
    uint64_t skip, keep, at, n, buf, dict, word, base, vals_buf, vals, vals_n, levels_buf, levels, levels_n;
    uint8_t bytes[24];
    uint64_t own[31];
    PqPage page;
} PqWork;
/* Files and Arrow batches parse their metadata in more room, which page decoding must not pay for. */
typedef struct { PqWork w; uint64_t scratch[707]; } PqMetaWork;

#define PQ_AT(t, f, off) (offsetof(t, f) == (off))
#define PQ_FOUR(t, off, step, a, b, c, d) \
    (PQ_AT(t, a, off) && PQ_AT(t, b, off + step) && PQ_AT(t, c, off + 2 * step) && PQ_AT(t, d, off + 3 * step))
_Static_assert(PQ_COLS == 64 && PQ_NAME == 128 && PQ_BAD == 0 && PQ_I32 == 1 && PQ_I64 == 2 && PQ_F32 == 3 &&
                   PQ_F64 == 4 && PQ_BYTES == 5 && PP_RAW == 0 && PP_DENSE == 1 && PP_PREP == 2 && PP_IDS == 3 &&
                   PP_MOD == 4 && PP_HASH == 5 && FP_MUR32 == 0 && FP_MUR128 == 1 && FP_XXH64 == 2 &&
                   PQ_MEMORY == 268435456 && PQ_PREFETCH == 8388608 && sizeof(FpHash) == 4 && sizeof(PqMode) == 4,
               "Parquet/Arrow enums and limits");
_Static_assert(sizeof(PqColDesc) == 96 && PQ_AT(PqColDesc, name_len, 8) && PQ_AT(PqColDesc, path, 16) &&
                   PQ_FOUR(PqColDesc, 64, 4, type_id, list_w, depth, def) && PQ_AT(PqColDesc, empty_lv, 80) &&
                   PQ_AT(PqColDesc, arrow_null, 84) && PQ_AT(PqColDesc, bits, 88) && sizeof(PqGroup) == 32 &&
                   PQ_FOUR(PqGroup, 0, 8, row, rows, meta_off, meta_len) && sizeof(PqProject) == 104 &&
                   PQ_AT(PqProject, col, 8) && PQ_AT(PqProject, mode, 16) && PQ_AT(PqProject, alg, 20) &&
                   PQ_AT(PqProject, seed, 24) && PQ_AT(PqProject, buckets, 32) && PQ_AT(PqProject, a, 40),
               "schema, group and projection ABI");
_Static_assert(sizeof(void *) == 8 && sizeof(PqDecode) == 376 && PQ_AT(PqDecode, position, 64) &&
                   PQ_AT(PqDecode, window, 192) && PQ_AT(PqDecode, window.prefetch, 264) && PQ_AT(PqDecode, dict, 272) &&
                   PQ_AT(PqDecode, begin, 352) && PQ_AT(PqDecode, end, 360) && sizeof(bool) == 1 &&
                   PQ_FOUR(PqDecode, 368, 1, initialized, has_dict, dict_cached, ready) &&
                   sizeof(PqView) == 72 && PQ_AT(PqView, sw, 48) && PQ_AT(PqView, lw, 52) && PQ_AT(PqView, count, 56) &&
                   PQ_FOUR(PqReader, 0, 8, arrow, rows, cols, ngroups) && PQ_AT(PqReader, col, 72) &&
                   PQ_FOUR(PqReader, 32, 8, capgroups, data_end, file_size, input_at) && PQ_AT(PqReader, indexed, 64) &&
                   PQ_AT(PqReader, chunk_offs, 6216) && PQ_AT(PqReader, decode, 6728) && PQ_AT(PqReader, views, 30792),
               "reader ABI");
_Static_assert(sizeof(PqPage) == 1480 && PQ_FOUR(PqPage, 192, 8, total, n[0], n[1], n[2]) && PQ_AT(PqPage, src_off, 224) &&
                   PQ_AT(PqPage, indexed, 304) && PQ_AT(PqPage, copies, 704) && PQ_AT(PqPage, copy, 712) &&
                   PQ_FOUR(PqWork, 0, 8, state, index, begin, need) && PQ_AT(PqWork, group, 48) &&
                   PQ_FOUR(PqWork, 80, 8, skip, keep, at, n) && PQ_FOUR(PqWork, 112, 8, buf, dict, word, base) &&
                   PQ_AT(PqWork, vals_buf, 144) && PQ_AT(PqWork, levels_buf, 168) && PQ_AT(PqWork, bytes, 192) &&
                   PQ_AT(PqWork, own, 216) && PQ_AT(PqWork, page, 464) && sizeof(PqWork) == 1944 && sizeof(PqMetaWork) == 7600,
               "work record ABI");
#undef PQ_FOUR
#undef PQ_AT

#ifndef ALIEN_ML_HAVE_W7A_LEAVES
#error "ext/ml/rt_parquet_ops.h requires -DALIEN_ML_HAVE_W7A_LEAVES + rt_parquet_{wire,arrow}_leaves.o"
#endif
#define PQ_RO const uint8_t *, int64_t
#define PQ_RW uint8_t *, int64_t
typedef int64_t PqStep(PQ_RW, PQ_RW, PQ_RO, PQ_RO, PQ_RO, PQ_RW);
extern PqStep pqw_footer, pqw_window, pqa_open, pqa_batch;
extern int64_t pq_as_snappy(PQ_RO, PQ_RW);
extern int64_t pq_as_grow_cap(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t pqw_decode_page(PQ_RW, PQ_RO, PQ_RO, PQ_RO, PQ_RO, PQ_RW, PQ_RW, PQ_RW);
extern int64_t pqa_csr_plan(PQ_RO, PQ_RW, int64_t, int64_t, int64_t, int64_t);
extern int64_t pqa_csr_bytes(PQ_RO, PQ_RO, int64_t, PQ_RO, PQ_RW);
extern int64_t pqa_as_emit_offsets(PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_as_emit_int_proj(PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_project_column(PQ_RO, PQ_RO, PQ_RW);
extern int64_t pqa_batch_plan(PQ_RO, PQ_RO, PQ_RO, int64_t, int64_t, int64_t, PQ_RW);
extern int64_t pqa_as_match_verb(PQ_RO);
extern int64_t pqa_as_format_schema(int64_t, PQ_RO, int64_t, PQ_RO, PQ_RW);
extern int64_t pqa_as_err_code(int64_t, int64_t, int64_t);
extern int64_t pqa_as_parse_cmd(int64_t, PQ_RO, PQ_RW, PQ_RW);
#undef PQ_RO
#undef PQ_RW
#define PQ_SPAN(b) pq_nn((b).p), (int64_t)(b).n
#define PQ_ROOM(b) (b).p, (int64_t)(b).cap
#define PQ_OUT(x) (uint8_t *)&(x), (int64_t)sizeof(x)

static inline const uint8_t *pq_nn(const uint8_t *p) { return p ? p : (const uint8_t *)""; }
static uint64_t pq_word(const uint8_t *p, unsigned w) { return w == 4 ? fp_le32(p) : fp_le64(p); }

static void pq_buf_free(PqReader *r, PqBuf *b) {
    r->used -= b->cap;
    free(b->p);
    *b = (PqBuf){0};
}
static void pq_cache_free(PqReader *r, PqCache *c) {
    for (int i = 0; i < 3; ++i) pq_buf_free(r, &c->b[i]);
}
static void pq_clear(PqReader *r) {
    for (size_t i = 0; i < r->cols; ++i) {
        pq_cache_free(r, &r->decode[i].dict);
        pq_cache_free(r, &r->decode[i].window);
        r->decode[i] = (PqDecode){0};
    }
    r->indexed = 0;
    r->dict_used = 0;
    r->prefetch_cap = PQ_PREFETCH;
}
static void pq_destroy(PqReader *r) {
    pq_clear(r);
    free(r->groups);
    for (int i = 0; i < 3; ++i) pq_buf_free(r, &r->buf[i]);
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
static inline bool pq_append(PqReader *r, PqCache *a, unsigned part, const void *p, size_t n) {
    PqBuf *b = &a->b[part];
    if (!n) return true;
    if (__builtin_expect(n > b->cap - b->n, 0)) {
        size_t other = a->b[0].cap + a->b[1].cap + a->b[2].cap - b->cap;
        size_t ceiling = a->prefetch && other <= a->prefetch ? a->prefetch - other : PQ_MEMORY;
        if (!pq_grow(r, b, n, ceiling)) return false;
    }
    memcpy(b->p + b->n, p, n);
    b->n += n;
    return true;
}

/* Decode one page into a cache. The leaf yields only for growth and bulk copies. No borrowed output
 * pointer survives realloc, and a retry resumes after the last validated level or id. */
static PqStatus pq_decode_page(PqReader *r, PqWork *w, PqCache *c) {
    PqPage *p = &w->page;
    const PqBuf *dict = r->decode[w->index].dict.b;
    const uint8_t *vals = r->buf[w->vals_buf].p + w->vals, *levels = r->buf[w->levels_buf].p + w->levels;
    for (int64_t rc = -5; rc;) {
        for (int i = 0; i < 3; ++i) p->n[i] = c->b[i].n;
        rc = pqw_decode_page(PQ_OUT(*p), levels, (int64_t)w->levels_n, vals, (int64_t)w->vals_n, PQ_SPAN(dict[0]),
                             PQ_SPAN(dict[1]), PQ_ROOM(c->b[0]), PQ_ROOM(c->b[1]), PQ_ROOM(c->b[2]));
        if (rc > 0) return (PqStatus)rc;
        for (int i = 0; i < 3; ++i) c->b[i].n = p->n[i];
        const uint8_t *src = p->indexed ? dict[0].p : vals;
        for (uint64_t i = 0; i < p->copies; ++i) memcpy(c->b[0].p + p->copy[i].dst, src + p->copy[i].src, p->copy[i].n);
        if (rc == -2 && !pq_append(r, c, 2, &p->total, 8)) return PQ_ALLOC;
        if (rc != -1 && rc != -3) continue;
        if (p->src_n && !pq_append(r, c, 0, src + p->src_off, p->src_n)) return PQ_ALLOC;
        if (rc == -3) break;
        if (!p->width && !pq_append(r, c, 1, &c->b[0].n, 8)) return PQ_ALLOC;
    }
    return PQ_OK;
}

/* Carry out the operation a program asked for. */
static PqStatus pq_step(PqReader *r, PqWork *w, int64_t op) {
    PqBuf *b = &r->buf[w->buf];
    PqCache *c = w->dict ? &r->decode[w->index].dict : &r->decode[w->index].window;
    PqStatus s = PQ_OK;
    switch (op) {
    case PQ_FILL: /* keep a tail of the buffer and read the rest */
        if (w->keep && w->skip) memmove(b->p, b->p + w->skip, w->keep);
        b->n = w->keep;
        if (!pq_grow(r, b, w->n, PQ_MEMORY)) return PQ_ALLOC;
        s = pq_read(r, w->at, b->p + b->n, w->n);
        if (s == PQ_OK) b->n += w->n;
        w->base = (uintptr_t)b->p;
        return s;
    case PQ_PEEK: return pq_read(r, w->at, w->bytes + w->skip, w->n);
    case PQ_WORD: return pq_append(r, c, (unsigned)w->buf, &w->word, 8) ? PQ_OK : PQ_ALLOC;
    case PQ_COPY: return pq_append(r, c, 0, r->buf[w->vals_buf].p + w->at, w->n) ? PQ_OK : PQ_ALLOC;
    case PQ_INFLATE:
        b->n = 0;
        if (!pq_grow(r, b, w->n ? w->n : 1, PQ_MEMORY)) return PQ_ALLOC;
        return pq_as_snappy(r->buf[1].p + w->vals, (int64_t)w->vals_n, b->p, (int64_t)w->n) ? PQ_OK : PQ_INVALID;
    case PQ_DECODE: return pq_decode_page(r, w, c);
    default: {
        PqGroup *g = realloc(r->groups, w->n * sizeof(*g));
        if (!g) return PQ_ALLOC;
        r->groups = g;
        r->capgroups = w->n;
        return PQ_OK;
    }
    }
}

/* Run a program to its end. A failed dictionary page must not leave part of a dictionary behind. */
static PqStatus pq_run(PqReader *r, PqWork *w, size_t size, PqStep *program) {
    PqStatus s = PQ_OK;
    int64_t op = 0;
    while (s == PQ_OK && (op = program((uint8_t *)r, offsetof(PqReader, buf), (uint8_t *)w, (int64_t)size, PQ_SPAN(r->buf[0]),
                                       PQ_SPAN(r->buf[1]), PQ_SPAN(r->buf[2]), (uint8_t *)r->groups,
                                       (int64_t)(r->capgroups * sizeof(*r->groups)))) > 0)
        s = pq_step(r, w, op);
    if (s == PQ_OK) s = (PqStatus)-op;
    if (s != PQ_OK && w->dict) pq_cache_free(r, &r->decode[w->index].dict);
    return s;
}

static PqStatus pq_decode_window(PqReader *r, PqGroup g, size_t index, uint64_t begin, uint64_t need, uint64_t end,
                                 size_t prefetch) {
    PqWork w;
    memset(&w, 0, offsetof(PqWork, page));
    w.index = index;
    w.begin = begin;
    w.need = need;
    w.end = end;
    w.prefetch = prefetch;
    w.group = g;
    return pq_run(r, &w, sizeof(w), pqw_window);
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
        for (size_t i = 0; i < r->cols; ++i) {
            pq_cache_free(r, &r->decode[i].window);
            r->decode[i].ready = false;
        }
        if (need < end || r->used < used) s = pq_decode_window(r, g, index, begin, need, need, 0);
    }
    if (s != PQ_OK) {
        pq_cache_free(r, &d->window);
        d->ready = false;
    }
    if (d->has_dict && !d->dict_cached) {
        size_t bytes = d->dict.b[0].cap + d->dict.b[1].cap;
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

/* Frame and index a file. A Parquet footer is indexed by its own program. */
RT_NOINLINE static PqStatus pq_open_metadata(PqReader *r) {
    PqMetaWork m;
    memset(&m, 0, offsetof(PqWork, page));
    PqStatus s = pq_run(r, &m.w, sizeof(m), pqa_open);
    return s == PQ_OK && !r->arrow ? pq_run(r, &m.w, sizeof(m), pqw_footer) : s;
}

RT_NOINLINE static PqStatus pq_arrow_views(PqReader *r, PqGroup g) {
    PqMetaWork m;
    m.w.index = m.w.buf = m.w.dict = m.w.n = 0; /* the program sets the rest before it reads it */
    m.w.state = 30;
    m.w.group = g;
    r->cached = SIZE_MAX;
    return pq_run(r, &m.w, sizeof(m), pqa_batch);
}

static PqView pq_view(PqType t, const PqBuf *b) {
    uint64_t n = t == PQ_BYTES ? b[1].n / 8 - 1 : b[0].n / pq_width(t);
    return (PqView){{b[0].p, b[0].n}, {b[1].p, b[1].n}, {b[2].p, b[2].n}, 8, b[2].n ? 8u : 0u, n, 0};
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
RT_NOINLINE static bool pq_emit_dense(PqType t, PqView v, const PqProject *p, size_t start, size_t n, float *out,
                                      size_t stride) {
    unsigned w = pq_width(t);
    if (t == PQ_BYTES || t == PQ_BAD || !pq_scalar_range(v, start, n, w)) return false;
    if (!n) return true;
    const uint8_t *src = v.data.p + start * w;
    if (p->mode == PP_DENSE) {
        if (t == PQ_F32) {
            for (size_t i = 0; i < n; ++i) {
                memcpy(out + i * stride, src + i * 4, 4);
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
        memcpy(out, src, n * w);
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
    if (p->mode == PP_IDS && w == 8 && t != PQ_BYTES) {
        memcpy(values, v.data.p + plan[3] * 8, *count * 8);
        return PQ_OK;
    }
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
        if (!r->arrow) pq_clear(r);
        else if ((s = pq_arrow_views(r, g)) != PQ_OK) goto error;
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
        PqView v = r->arrow ? r->views[index] : pq_view(t, r->decode[index].window.b);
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

/* Requests with large buffers have frames of their own. These two return false for bad arguments. */
RT_NOINLINE static bool pq_schema_reply(int fd, uint64_t req, const PqReader *r) {
    char out[64 + PQ_COLS * (PQ_NAME * 2 + 32)];
    if (pqa_as_format_schema((int64_t)r->rows, (const uint8_t *)r->col, (int64_t)(r->cols * sizeof(*r->col)),
                             (int64_t)r->cols, PQ_SPAN(r->buf[0]), (uint8_t *)out, (int64_t)sizeof(out)) < 0)
        return false;
    send_ok(fd, req, out);
    return true;
}

RT_NOINLINE static bool pq_read_batch(RtState *st, int fd, uint64_t req, PqReader *r, uint64_t row, uint64_t want,
                                      const char *q) {
    PqProject proj[PQ_COLS];
    size_t nproj = 0;
    while (*q) {
        while (*q == ' ' || *q == '\t') ++q;
        if (!*q) break;
        const char *s0 = q;
        while (*q && *q != ' ' && *q != '\t') ++q;
        PqStatus s = PQ_INVALID;
        if (nproj >= PQ_COLS || !pq_projection(r->col, r->cols, s0, (size_t)(q - s0), &proj[nproj++], &s)) {
            if (s == PQ_INVALID) return false;
            pq_error(fd, req, s, r->arrow, false);
            return true;
        }
    }
    pq_batch_reply(st, fd, req, r, row, want, proj, nproj);
    return true;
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
        if (op == 2 ? !pq_schema_reply(fd, req, r)
                    : cr != 0 || hdr[1] > r->rows || !pq_read_batch(st, fd, req, r, hdr[1], hdr[2], rest + hdr[3]))
            goto args;
        return true;
    }
    send_err(fd, req, 0, "ERR_STALE_HANDLE", "unknown columnar reader");
    return true;
args:
    send_err(fd, req, 0, "ERR_INVALID_ARG", "invalid columnar command or projection");
    return true;
}
#undef PQ_SPAN
#undef PQ_ROOM
#undef PQ_OUT
#endif
