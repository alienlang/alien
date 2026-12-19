#ifndef ALIEN_ML_RT_PARQUET_OPS_H
#define ALIEN_ML_RT_PARQUET_OPS_H

/* Native CPU columnar input. Files must remain immutable while open. Positional
 * reads turn a short read into an error rather than a fault in mapped memory.
 * Output tensors own their storage and survive CLOSE. Parquet caches projected
 * row windows with page checkpoints; Arrow views borrow a checked batch body. */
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
typedef struct { PqSpan s; bool bad; } PqCursor;
static bool pq_span(PqSpan src, uint64_t off, uint64_t len, PqSpan *dst) {
    if (off > src.n || len > src.n - off) return false;
    *dst = (PqSpan){off ? src.p + (size_t)off : src.p, (size_t)len};
    return true;
}
static PqSpan pq_take(PqCursor *c, uint64_t n) {
    PqSpan s = {0};
    if (c->bad || !pq_span(c->s, 0, n, &s)) { c->bad = true; return s; }
    if (s.n) c->s.p += s.n;
    c->s.n -= s.n;
    return s;
}
static uint64_t pq_word(const uint8_t *p, unsigned w) {
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
    if (w == 8) { uint64_t x; memcpy(&x, p, 8); return x; }
    if (w == 4) { uint32_t x; memcpy(&x, p, 4); return x; }
#endif
    return fp_le(p, w);
}
static uint64_t pq_get(PqCursor *c, unsigned w) {
    PqSpan s = pq_take(c, w);
    return s.p ? pq_word(s.p, w) : 0;
}
static uint64_t pq_var(PqCursor *c) {
    uint64_t x = 0;
    for (unsigned shift = 0; shift < 64 && !c->bad; shift += 7) {
        uint64_t b = pq_get(c, 1);
        if (shift == 63 && b > 1) break;
        x |= (b & 127) << shift;
        if (!(b & 128)) return x;
    }
    c->bad = true;
    return 0;
}
static int64_t pq_zig(uint64_t x) { return (int64_t)(x >> 1) ^ -(int64_t)(x & 1); }

/* Thrift Compact Protocol. Stop is 0; booleans in struct fields have no
 * payload, unlike collection elements. Unknown fields are budgeted by depth
 * and by the bytes consumed, including maps of booleans. */
enum { PT_TRUE = 1, PT_FALSE, PT_BYTE, PT_I16, PT_I32, PT_I64, PT_DOUBLE,
       PT_BINARY, PT_LIST, PT_SET, PT_MAP, PT_STRUCT };
static unsigned pq_field(PqCursor *c, int *id) {
    unsigned tag = (unsigned)pq_get(c, 1);
    if (!tag) return 0;
    int64_t f = tag >> 4 ? *id + (tag >> 4) : pq_zig(pq_var(c));
    if (f <= 0 || f > INT16_MAX || !(tag & 15) || (tag & 15) > PT_STRUCT) c->bad = true;
    else *id = (int)f;
    return c->bad ? 0 : tag & 15;
}
static uint64_t pq_count(PqCursor *c, unsigned *type) {
    unsigned tag = (unsigned)pq_get(c, 1);
    uint64_t n = tag >> 4;
    *type = tag & 15;
    if (n == 15) n = pq_var(c);
    if (!*type || *type > PT_STRUCT || n > c->s.n) c->bad = true;
    return c->bad ? 0 : n;
}
static void pq_skip(PqCursor *c, unsigned t, unsigned depth, bool elem) {
    if (depth > 32 || c->bad) { c->bad = true; return; }
    switch (t) {
        case PT_TRUE: case PT_FALSE:
            if (elem) { uint64_t b = pq_get(c, 1); if (b > 2) c->bad = true; /* legacy false may be 0 */ }
            break;
        case PT_BYTE: pq_take(c, 1); break;
        case PT_DOUBLE: pq_take(c, 8); break;
        case PT_I16: case PT_I32: case PT_I64: pq_var(c); break;
        case PT_BINARY: { uint64_t n = pq_var(c); pq_take(c, n); break; }
        case PT_LIST: case PT_SET: {
            uint64_t n = pq_count(c, &t);
            for (uint64_t i = 0; i < n && !c->bad; ++i) pq_skip(c, t, depth + 1, true);
            break;
        }
        case PT_MAP: {
            uint64_t n = pq_var(c);
            if (!n) break;
            unsigned types = (unsigned)pq_get(c, 1);
            if (n > c->s.n / 2) { c->bad = true; break; }
            for (uint64_t i = 0; i < n && !c->bad; ++i) {
                pq_skip(c, types >> 4, depth + 1, true);
                pq_skip(c, types & 15, depth + 1, true);
            }
            break;
        }
        case PT_STRUCT: {
            int id = 0;
            while ((t = pq_field(c, &id))) pq_skip(c, t, depth + 1, false);
            break;
        }
        default: c->bad = true;
    }
}
static int64_t pq_int(PqCursor *c, unsigned t, unsigned want) {
    if (t != want) { c->bad = true; return -1; }
    int64_t x = pq_zig(pq_var(c));
    if (want == PT_I32 && (x < INT32_MIN || x > INT32_MAX)) c->bad = true;
    return x;
}
static PqSpan pq_binary(PqCursor *c, unsigned t) {
    if (t != PT_BINARY) c->bad = true;
    uint64_t n = pq_var(c);
    return pq_take(c, n);
}
static uint64_t pq_list(PqCursor *c, unsigned t, unsigned want) {
    if (t != PT_LIST) { c->bad = true; return 0; }
    uint64_t n = pq_count(c, &t);
    if (t != want) c->bad = true;
    return n;
}

/* Raw Snappy block, including overlapping copies. Copy in non-overlapping
 * chunks so short-offset repeats do not depend on memcpy overlap behavior. */
static bool pq_snappy(PqSpan in, uint8_t *out, size_t n) {
    PqCursor c = {in, false};
    if (pq_var(&c) != n) return false;
    size_t used = 0;
    while (c.s.n && !c.bad) {
        unsigned tag = (unsigned)pq_get(&c, 1), kind = tag & 3;
        uint64_t count = tag >> 2, off = 0;
        if (!kind) {
            if (count >= 60) count = pq_get(&c, (unsigned)count - 59);
            ++count;
            PqSpan s = pq_take(&c, count);
            if (!s.p || count > n - used) return false;
            memcpy(out + used, s.p, s.n);
        } else {
            if (kind == 1) {
                off = ((tag & 224) << 3) | pq_get(&c, 1);
                count = ((tag >> 2) & 7) + 4;
            } else { off = pq_get(&c, kind == 2 ? 2 : 4); ++count; }
            if (c.bad || !off || off > used || count > n - used) return false;
            if (off == 1) memset(out + used, out[used - 1], (size_t)count);
            else if (count <= off) memcpy(out + used, out + used - (size_t)off, (size_t)count);
            else {
                /* The preceding offset bytes are the period. Double the
                 * available prefix after each non-overlapping copy. */
                uint8_t *base = out + used - (size_t)off;
                size_t made = 0, left = (size_t)count;
                while (left) {
                    size_t avail = (size_t)off + made;
                    size_t step = left < avail ? left : avail;
                    memcpy(out + used + made, base, step);
                    made += step;
                    left -= step;
                }
            }
        }
        used += (size_t)count;
    }
    return !c.bad && used == n;
}

/* Hybrid RLE/bit-pack runs. Bit-packed groups are multiples of eight;
 * at most seven final padding values may remain. Width zero is valid. */
typedef struct {
    PqCursor c;
    PqSpan packed;
    uint64_t left, pos, repeated, remaining;
    unsigned width;
    bool bits;
} PqRun;
static uint64_t pq_run(PqRun *r) {
    if (r->c.bad || !r->remaining) { r->c.bad = true; return 0; }
    if (!r->left) {
        uint64_t tag = pq_var(&r->c), n = tag >> 1;
        r->bits = (tag & 1) != 0;
        r->pos = 0;
        if (!n || (r->bits ? n > (r->remaining + 7) / 8 : n > r->remaining)) {
            r->c.bad = true; return 0;
        }
        if (r->bits) { r->packed = pq_take(&r->c, n * r->width); r->left = n * 8; }
        else { r->repeated = pq_get(&r->c, (r->width + 7) / 8); r->left = n; }
    }
    --r->left;
    --r->remaining;
    if (r->c.bad) return 0;
    uint64_t mask = (UINT64_C(1) << r->width) - 1;
    if (!r->bits) {
        if (r->repeated > mask) r->c.bad = true;
        return r->repeated;
    }
    if (!r->width) return 0;
    size_t bit = (size_t)r->pos++ * r->width;
    return (pq_word(r->packed.p + bit / 8, (r->width + bit % 8 + 7) / 8) >> (bit % 8)) & mask;
}
static bool pq_run_end(const PqRun *r) {
    return !r->c.bad && !r->c.s.n && !r->remaining && r->left <= (r->bits ? 7u : 0u);
}

typedef enum { PQ_BAD, PQ_I32, PQ_I64, PQ_F32, PQ_F64, PQ_BYTES } PqType;
static const char *const pq_types[] = {"unsupported", "i32", "i64", "f32", "f64", "bytes"};
static unsigned pq_width(PqType t) { return t == PQ_I32 || t == PQ_F32 ? 4 : 8; }
typedef struct {
    PqSpan name, path[3];
    PqType type;
    unsigned list, depth, def, empty;
    uint64_t bits;
    bool arrow_null;
} PqColumn;
typedef struct { uint64_t row, rows; PqSpan meta; size_t at; } PqGroup;
typedef struct { uint8_t *p; size_t n, cap; } PqBuf;
typedef struct { PqBuf data, str, list; size_t prefetch; } PqCache;
typedef struct { int64_t codec, type, cells, size, data, dict; bool external; } PqChunk;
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
typedef struct { PqSpan data, str, list; unsigned sw, lw; uint64_t count; bool nulls; } PqView;
typedef struct {
    int fd;
    bool arrow;
    uint64_t id, rows;
    size_t cols, ngroups, capgroups, cached, used, dict_used, data_end, file_size, input_at;
    size_t prefetch_cap;
    PqColumn col[PQ_COLS];
    PqGroup *groups;
    PqDecode decode[PQ_COLS];
    PqView views[PQ_COLS];
    PqBuf meta, input, raw;
    const void *owner; /* opening in-process context (g_rt_reg_owner), NULL in the daemon */
} PqReader;
typedef enum {
    PQ_OK, PQ_INVALID, PQ_ALLOC, PQ_IO, PQ_CHANGED, PQ_SCHEMA, PQ_TYPE, PQ_CODEC,
    PQ_ENCODING, PQ_NULL, PQ_VERSION, PQ_GROUP_LIMIT, PQ_META_LIMIT, PQ_PAGE_LIMIT,
    PQ_ARROW_LIMIT, PQ_EXTERNAL, PQ_ARROW_LAYOUT
} PqStatus;
static bool pq_equal(PqSpan a, PqSpan b) { return a.n == b.n && (!a.n || !memcmp(a.p, b.p, a.n)); }
static bool pq_name_ok(PqSpan s) { return s.n && s.n <= PQ_NAME && !memchr(s.p, 0, s.n); }
static bool pq_names_unique(PqReader *r) {
    for (size_t i = 0; i < r->cols; ++i) {
        if (!pq_name_ok(r->col[i].name)) return false;
        for (size_t j = 0; j < i; ++j) if (pq_equal(r->col[i].name, r->col[j].name)) return false;
    }
    return true;
}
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
    pq_buf_free(r, &c->data); pq_buf_free(r, &c->str); pq_buf_free(r, &c->list);
}
static void pq_clear(PqReader *r) {
    for (size_t i = 0; i < r->cols; ++i) {
        PqDecode *d = &r->decode[i];
        pq_cache_free(r, &d->dict);
        pq_cache_free(r, &d->window);
        *d = (PqDecode){0};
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
    /* Don't double past the window budget. A complete row may require more. */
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
/* Read only validated ranges of the original file, failing on a short read. */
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

/* Parquet schema and footer. Accept canonical LIST, the older two-level
 * LIST with a repeated primitive, and unannotated repeated primitives. */
typedef struct { int64_t type, rep, children; PqSpan name; bool list, unsupported; } PqElem;
static bool pq_signed_annotation(PqCursor *c) {
    int id = 0;
    bool signed_p = false, seen = false;
    for (unsigned t; (t = pq_field(c, &id));) {
        if (id == 2) {
            if (seen || (t != PT_TRUE && t != PT_FALSE)) c->bad = true;
            seen = true;
            signed_p = t == PT_TRUE;
        } else pq_skip(c, t, 0, false);
    }
    if (!seen) c->bad = true;
    return signed_p;
}
static PqElem pq_elem(PqCursor *c) {
    PqElem e = {.type = -1, .rep = -1};
    int id = 0;
    for (unsigned t; (t = pq_field(c, &id));) {
        switch (id) {
            case 1: e.type = pq_int(c, t, PT_I32); break;
            case 3: e.rep = pq_int(c, t, PT_I32); break;
            case 4: e.name = pq_binary(c, t); break;
            case 5: e.children = pq_int(c, t, PT_I32); break;
            case 6: {
                int64_t converted = pq_int(c, t, PT_I32);
                e.list |= converted == 3;
                /* DECIMAL, DATE, TIME, TIMESTAMP, and UINT_8 through UINT_64. */
                e.unsupported |= converted >= 5 && converted <= 14;
                break;
            }
            case 10: {
                if (t != PT_STRUCT) { c->bad = true; break; }
                int lid = 0;
                unsigned lt;
                while ((lt = pq_field(c, &lid))) {
                    if (lid == 10) { /* LogicalType.INTEGER */
                        if (lt != PT_STRUCT) { c->bad = true; break; }
                        e.unsupported |= !pq_signed_annotation(c);
                    } else {
                        e.list |= lid == 3 && lt == PT_STRUCT;
                        e.unsupported |= (lid >= 5 && lid <= 8) || lid == 11; /* UNKNOWN (null) */
                        pq_skip(c, lt, 0, false);
                    }
                }
                break;
            }
            default: pq_skip(c, t, 0, false);
        }
    }
    return e;
}
static PqStatus pq_schema(PqReader *r, PqCursor *c, unsigned t) {
    uint64_t n = pq_list(c, t, PT_STRUCT);
    if (c->bad || !n) return PQ_INVALID;
    PqElem root = pq_elem(c);
    if (c->bad || root.type != -1 || root.children < 0 || (uint64_t)root.children >= n) return PQ_INVALID;
    if (root.children > PQ_COLS) return PQ_SCHEMA;
    r->cols = (size_t)root.children;
    uint64_t seen = 1;
    for (size_t i = 0; i < r->cols; ++i) {
        PqElem e = pq_elem(c);
        ++seen;
        PqColumn *p = &r->col[i];
        if (c->bad || e.rep < 0 || e.rep > 2 || !pq_name_ok(e.name)) return PQ_INVALID;
        p->name = p->path[0] = e.name;
        p->depth = 1;
        p->def = e.rep != 0;
        if (e.children) {
            if (e.type != -1 || e.children != 1 || !e.list || e.rep == 2) return PQ_SCHEMA;
            if (seen >= n) return PQ_INVALID;
            PqElem repeated = pq_elem(c);
            ++seen;
            if (c->bad || !pq_name_ok(repeated.name)) return PQ_INVALID;
            if (repeated.rep != 2) return PQ_SCHEMA;
            p->list = 8;
            p->path[1] = repeated.name;
            p->depth = 2;
            ++p->def;
            if (repeated.type >= 0 && !repeated.children) e = repeated;
            else {
                if (repeated.children != 1 || repeated.type != -1) return PQ_SCHEMA;
                if (seen >= n) return PQ_INVALID;
                PqElem leaf = pq_elem(c);
                ++seen;
                if (c->bad || !pq_name_ok(leaf.name)) return PQ_INVALID;
                if (leaf.children || leaf.rep < 0 || leaf.rep > 1) return PQ_SCHEMA;
                p->path[2] = leaf.name;
                p->depth = 3;
                p->def += (unsigned)leaf.rep;
                e = leaf;
            }
        } else if (e.rep == 2) { p->list = 8; }
        p->empty = p->list ? p->def - (p->depth == 3 ? (unsigned)e.rep : 0) : 0;
        if (e.unsupported) continue;
        switch (e.type) {
            case 1: p->type = PQ_I32; break;
            case 2: p->type = PQ_I64; break;
            case 4: p->type = PQ_F32; break;
            case 5: p->type = PQ_F64; break;
            case 6: p->type = PQ_BYTES; break;
            default: p->type = PQ_BAD;
        }
    }
    return !c->bad && seen == n && pq_names_unique(r) ? PQ_OK : PQ_INVALID;
}
static PqStatus pq_footer(PqReader *r) {
    size_t size = r->file_size;
    if (size < 12) return PQ_INVALID;
    uint8_t head[4], tail[8];
    PqStatus s = pq_read(r, 0, head, sizeof(head));
    if (s != PQ_OK) return s;
    if ((s = pq_read(r, size - sizeof(tail), tail, sizeof(tail))) != PQ_OK) return s;
    if (memcmp(head, "PAR1", 4) || memcmp(tail + 4, "PAR1", 4)) return PQ_INVALID;
    size_t n = (size_t)pq_word(tail, 4);
    if (!n || n > size - 12) return PQ_INVALID;
    if (n > PQ_PAGE) return PQ_META_LIMIT;
    r->data_end = size - 8 - n;
    if ((s = pq_load(r, &r->meta, r->data_end, n)) != PQ_OK) return s;
    PqCursor c = {{r->meta.p, n}, false};
    bool schema = false, groups = false;
    int id = 0;
    int64_t rows = -1, version = -1;
    for (unsigned t; (t = pq_field(&c, &id));) {
        if (id == 1) version = pq_int(&c, t, PT_I32);
        else if (id == 2) {
            if (schema) return PQ_INVALID;
            s = pq_schema(r, &c, t);
            if (s != PQ_OK) return s;
            schema = true;
        } else if (id == 3) rows = pq_int(&c, t, PT_I64);
        else if (id == 4) {
            if (groups || !schema) return PQ_INVALID;
            uint64_t ng = pq_list(&c, t, PT_STRUCT);
            if (ng > PQ_GROUPS) return PQ_GROUP_LIMIT;
            for (uint64_t i = 0; i < ng && !c.bad; ++i) {
                PqSpan cols = {0};
                int64_t nr = -1;
                int gid = 0;
                for (unsigned gt; (gt = pq_field(&c, &gid));) {
                    if (gid == 1) {
                        if (cols.p) return PQ_INVALID;
                        uint64_t nc = pq_list(&c, gt, PT_STRUCT);
                        if (nc != r->cols || c.bad) return PQ_INVALID;
                        cols = c.s;
                        for (uint64_t j = 0; j < nc; ++j) pq_skip(&c, PT_STRUCT, 0, false);
                        cols.n -= c.s.n;
                    } else if (gid == 3) nr = pq_int(&c, gt, PT_I64);
                    else pq_skip(&c, gt, 0, false);
                }
                if (c.bad || nr < 0 || !cols.p) return PQ_INVALID;
                s = pq_group(r, (uint64_t)nr, cols, 0);
                if (s != PQ_OK) return s;
            }
            groups = true;
        } else pq_skip(&c, t, 0, false);
    }
    if (c.bad || c.s.n || !schema || !groups || rows < 0 || (uint64_t)rows != r->rows || version < 1) return PQ_INVALID;
    return version <= 2 ? PQ_OK : PQ_VERSION;
}

/* Column chunk metadata references exactly one in-file leaf. The footer
 * traversal validates framing; only selected chunks need a supported codec. */
static bool pq_chunk(PqCursor *c, const PqColumn *col, PqChunk *m) {
    *m = (PqChunk){-1, -1, -1, -1, -1, -1, false};
    bool found = false, path = false;
    int id = 0;
    for (unsigned t; (t = pq_field(c, &id));) {
        if (id == 1 || id == 8 || id == 9) m->external = true; /* external or encrypted */
        if (id != 3) { pq_skip(c, t, 0, false); continue; }
        if (t != PT_STRUCT || found) return false;
        found = true;
        int mid = 0;
        for (unsigned mt; (mt = pq_field(c, &mid));) {
            switch (mid) {
                case 1: m->type = pq_int(c, mt, PT_I32); break;
                case 3: {
                    uint64_t n = pq_list(c, mt, PT_BINARY);
                    if (path || n != col->depth) return false;
                    for (unsigned i = 0; i < n; ++i) {
                        PqSpan name = pq_binary(c, PT_BINARY);
                        if (c->bad || !pq_equal(name, col->path[i])) return false;
                    }
                    path = true;
                    break;
                }
                case 4: m->codec = pq_int(c, mt, PT_I32); break;
                case 5: m->cells = pq_int(c, mt, PT_I64); break;
                case 7: m->size = pq_int(c, mt, PT_I64); break;
                case 9: m->data = pq_int(c, mt, PT_I64); break;
                case 11:
                    m->dict = pq_int(c, mt, PT_I64);
                    if (!m->dict) m->dict = -1; /* legacy absent offset */
                    else if (m->dict < 4) c->bad = true;
                    break;
                default: pq_skip(c, mt, 0, false);
            }
        }
    }
    return !c->bad && (m->external || (path && m->type >= 0 && m->codec >= 0 && m->cells >= 0 &&
           m->size >= 0 && m->data >= 4 && (m->dict < 0 || m->dict <= m->data)));
}

typedef struct {
    int64_t kind, raw, compressed, n, enc, def, rep, rows, nulls;
    uint32_t crc;
    bool has_crc, v1, v2, dict, compress_values;
} PqPage;

/* Parquet uses CRC-32/IEEE (not CRC32C) over the stored page body. */
static uint32_t pq_crc32(PqSpan body) {
    static const uint32_t table[16] = {
        0x00000000u, 0x1db71064u, 0x3b6e20c8u, 0x26d930acu,
        0x76dc4190u, 0x6b6b51f4u, 0x4db26158u, 0x5005713cu,
        0xedb88320u, 0xf00f9344u, 0xd6d6a3e8u, 0xcb61b38cu,
        0x9b64c2b0u, 0x86d3d2d4u, 0xa00ae278u, 0xbdbdf21cu,
    };
    uint32_t crc = UINT32_MAX;
    for (size_t i = 0; i < body.n; ++i) {
        crc ^= body.p[i];
        crc = (crc >> 4) ^ table[crc & 15u];
        crc = (crc >> 4) ^ table[crc & 15u];
    }
    return ~crc;
}
static void pq_page_inner(PqCursor *c, PqPage *p, int kind) {
    int id = 0;
    for (unsigned t; (t = pq_field(c, &id));) {
        if (id == 1) p->n = pq_int(c, t, PT_I32);
        else if (kind == 0 && id >= 2 && id <= 4) {
            int64_t *target = id == 2 ? &p->enc : id == 3 ? &p->def : &p->rep;
            *target = pq_int(c, t, PT_I32);
        } else if (kind == 2 && id == 2) p->enc = pq_int(c, t, PT_I32);
        else if (kind == 3 && id >= 2 && id <= 6) {
            int64_t *target = id == 2 ? &p->nulls : id == 3 ? &p->rows : id == 4 ? &p->enc : id == 5 ? &p->def : &p->rep;
            *target = pq_int(c, t, PT_I32);
        } else if (kind == 3 && id == 7) {
            if (t != PT_TRUE && t != PT_FALSE) c->bad = true;
            p->compress_values = t == PT_TRUE;
        } else pq_skip(c, t, 0, false);
    }
}
static bool pq_page(PqCursor *c, PqPage *p) {
    *p = (PqPage){.kind = -1, .raw = -1, .compressed = -1, .n = -1, .enc = -1,
                  .def = -1, .rep = -1, .rows = -1, .nulls = -1, .compress_values = true};
    int id = 0;
    for (unsigned t; (t = pq_field(c, &id));) {
        if (id >= 1 && id <= 3) {
            p->kind = id == 1 ? pq_int(c, t, PT_I32) : p->kind;
            if (id == 2) p->raw = pq_int(c, t, PT_I32);
            if (id == 3) p->compressed = pq_int(c, t, PT_I32);
        } else if (id == 4) {
            if (p->has_crc) return false;
            p->crc = (uint32_t)pq_int(c, t, PT_I32);
            p->has_crc = true;
        } else if (id == 5 || id == 7 || id == 8) {
            if (t != PT_STRUCT || p->v1 || p->v2 || p->dict) return false;
            p->v1 = id == 5; p->v2 = id == 8; p->dict = id == 7;
            pq_page_inner(c, p, id == 5 ? 0 : id == 7 ? 2 : 3);
        } else pq_skip(c, t, 0, false);
    }
    return !c->bad && p->kind >= 0 && p->raw >= 0 && p->compressed >= 0 &&
           ((p->kind == 0 && p->v1) || (p->kind == 1 && !p->v1 && !p->v2 && !p->dict) ||
            (p->kind == 2 && p->dict) || (p->kind == 3 && p->v2));
}

static PqView pq_view(PqType t, const PqCache *a) {
    return (PqView){{a->data.p, a->data.n}, {a->str.p, a->str.n}, {a->list.p, a->list.n}, 8, a->list.n ? 8u : 0u,
        t == PQ_BYTES ? a->str.n / 8 - 1 : a->data.n / pq_width(t), false};
}
static PqSpan pq_value(PqType t, PqView v, size_t i) {
    if (t != PQ_BYTES) {
        unsigned w = pq_width(t);
        return (PqSpan){v.data.p + i * w, w};
    }
    size_t begin = (size_t)pq_word(v.str.p + i * v.sw, v.sw);
    size_t end = (size_t)pq_word(v.str.p + (i + 1) * v.sw, v.sw);
    /* An all-empty byte column can have no allocated data buffer. */
    return (PqSpan){v.data.p ? v.data.p + begin : (const uint8_t *)"", end - begin};
}
static bool pq_put_value(PqReader *r, PqType t, PqCache *a, PqSpan val) {
    return pq_append(r, a, &a->data, val.p, val.n) &&
           (t != PQ_BYTES || pq_offset(r, a, &a->str, a->data.n));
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

static PqRun pq_levels(PqCursor *body, unsigned max, uint64_t n, bool v2, int64_t bytes) {
    PqRun r = {.remaining = max ? n : 0, .width = max > 1 ? 2u : max};
    if (!max) { if (v2 && bytes) body->bad = true; return r; }
    uint64_t len = v2 ? (uint64_t)bytes : pq_get(body, 4);
    r.c.s = pq_take(body, len);
    r.c.bad = body->bad;
    return r;
}
static PqStatus pq_data_page(PqReader *r, const PqColumn *col, const PqPage *p,
                             PqSpan levels, PqSpan values, PqDecode *d, PqPosition *pos,
                             uint64_t limit, uint64_t begin, uint64_t need, uint64_t *end, uint64_t *count) {
    PqCache *dst = &d->window;
    uint64_t rows = pos->rows;
    const PqType type = col->type;
    uint64_t n = (uint64_t)p->n;
    PqCursor c = {levels, false};
    if (!p->v2 && ((col->list && p->rep != 3) || (col->def && p->def != 3))) return PQ_ENCODING;
    PqRun rep = pq_levels(&c, col->list != 0, n, p->v2, p->rep);
    PqRun def = pq_levels(&c, col->def, n, p->v2, p->def);
    if (c.bad || (p->v2 && c.s.n)) return PQ_INVALID;
    c.s = p->v2 ? values : c.s;
    if (p->enc != 0 && p->enc != 2 && p->enc != 8) return PQ_ENCODING;
    bool indexed = p->enc != 0;
    bool fixed_plain = !indexed && type != PQ_BYTES;
    if (indexed && !d->has_dict) return PQ_INVALID;
    /* Scalar PLAIN stores a contiguous run when all definitions are present. */
    if (fixed_plain && !col->list) {
        for (uint64_t i = 0; col->def && i < n; ++i) {
            uint64_t dl = pq_run(&def);
            if (def.c.bad || dl > col->def) return PQ_INVALID;
            if (dl < col->def) return PQ_NULL;
        }
        unsigned w = pq_width(type);
        if (!pq_run_end(&def) || c.s.n != n * w || n > limit - rows ||
            (p->v2 && (p->nulls != 0 || p->rows < 0 || (uint64_t)p->rows != n))) return PQ_INVALID;
        uint64_t first = rows > begin ? rows : begin;
        pos->rows = rows + n;
        uint64_t last = pos->rows < *end ? pos->rows : *end;
        if (first >= last) return PQ_OK;
        *count += last - first;
        return pq_append(r, dst, &dst->data, c.s.p + (first - rows) * w, (last - first) * w) ? PQ_OK : PQ_ALLOC;
    }
    uint64_t present = n;
    if (col->def && indexed) {
        PqRun scan = def;
        present = 0;
        for (uint64_t i = 0; i < n && !scan.c.bad; ++i) {
            uint64_t dl = pq_run(&scan);
            if (dl > col->def) return PQ_INVALID;
            present += dl == col->def;
        }
        if (!pq_run_end(&scan)) return PQ_INVALID;
    }
    if (p->v2 && (p->nulls < 0 || p->rows < 0)) return PQ_INVALID;
    PqRun ids = {0};
    PqView dv = {0};
    if (indexed) {
        /* Some writers omit the dictionary bit-width on all-null pages. */
        unsigned w = c.s.n ? (unsigned)pq_get(&c, 1) : 0;
        if (w > 32 || c.bad || (present && !c.s.n)) return PQ_INVALID;
        ids = (PqRun){.c = c, .remaining = present, .width = w};
        dv = pq_view(type, &d->dict);
    }
    uint64_t written = 0, first = 0, kept = 0, total = *count;
    bool wide = col->list || type == PQ_BYTES;
    unsigned w = pq_width(type);
    bool in_list = pos->in_list, keep = rows > begin && rows <= *end;
    for (uint64_t i = 0; i < n; ++i) {
        uint64_t rl = col->list ? pq_run(&rep) : 0, dl = col->def ? pq_run(&def) : 0;
        if (rep.c.bad || def.c.bad || rl > 1 || dl > col->def) return PQ_INVALID;
        if (!rl) {
            if (rows >= limit) return PQ_INVALID;
            keep = rows >= begin && rows < *end;
            /* End speculative prefetch only between complete records, including
             * V1 records that continue onto this page. Requested rows are not
             * subject to this target. PLAIN's pending bulk copy counts too. */
            if (wide && keep && rows >= need &&
                dst->data.n + dst->str.n + dst->list.n + (fixed_plain ? kept * w : 0) >= dst->prefetch) {
                *end = rows;
                keep = false;
            }
            if (col->list && keep && !pq_offset(r, dst, &dst->list, total)) return PQ_ALLOC;
            ++rows;
            in_list = dl >= col->empty;
        } else if (!rows || !in_list || dl < col->empty || (p->v2 && i == 0)) return PQ_INVALID;
        if (dl != col->def) {
            if (col->list && dl < col->empty) continue; /* empty or null list */
            return PQ_NULL;
        }
        if (keep) {
            if (fixed_plain && !kept) first = written;
            ++kept;
            ++total;
        }
        ++written;
        if (fixed_plain) continue; /* copy the selected run after validating the levels */
        PqSpan value;
        if (indexed) {
            uint64_t key = pq_run(&ids);
            if (ids.c.bad || key >= dv.count) return PQ_INVALID;
            value = pq_value(type, dv, (size_t)key);
        } else {
            value = pq_plain(&c, type);
            if (c.bad) return PQ_INVALID;
        }
        if (keep && !pq_put_value(r, type, dst, value)) return PQ_ALLOC;
    }
    if (p->v2 && ((uint64_t)p->rows != rows - pos->rows || (uint64_t)p->nulls != n - written)) return PQ_INVALID;
    if (!pq_run_end(&rep) || !pq_run_end(&def)) return PQ_INVALID;
    pos->rows = rows;
    pos->in_list = in_list;
    *count = total;
    if (fixed_plain) {
        if (c.s.n != written * w) return PQ_INVALID;
        return !kept || pq_append(r, dst, &dst->data, c.s.p + first * w, kept * w) ? PQ_OK : PQ_ALLOC;
    }
    return (indexed ? pq_run_end(&ids) : !c.s.n) ? PQ_OK : PQ_INVALID;
}

static PqStatus pq_chunk_init(PqReader *r, PqGroup g, size_t index, PqDecode *d) {
    const PqColumn *col = &r->col[index];
    PqCursor meta = {g.meta, false};
    for (size_t i = 0; i < index; ++i) pq_skip(&meta, PT_STRUCT, 0, false);
    PqChunk *m = &d->chunk;
    if (!pq_chunk(&meta, col, m)) return PQ_INVALID;
    if (m->external) return PQ_EXTERNAL;
    if (m->codec > 1) return PQ_CODEC;
    static const int types[] = {-1, 1, 2, 4, 5, 6};
    if (types[col->type] != m->type || (uint64_t)m->cells < g.rows) return PQ_INVALID;
    uint64_t start = (uint64_t)(m->dict >= 0 ? m->dict : m->data);
    if (start > r->data_end || (uint64_t)m->size > r->data_end - start ||
        (uint64_t)m->data - start > (uint64_t)m->size) return PQ_INVALID;
    d->first = d->anchor = d->resume = d->next = (PqPosition){.pos = start};
    d->initialized = true;
    return PQ_OK;
}

/* Fill one reusable page buffer. Read ahead for small chunks to amortize
 * positional I/O, without pinning compressed input for every column. */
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
static PqStatus pq_load_page(PqReader *r, size_t at, size_t limit, PqPage *p, PqSpan *body, uint64_t *next) {
    size_t available = limit - at, max = available < PQ_PAGE ? available : PQ_PAGE;
    size_t n = available <= (1u << 20) ? available : 4096, head;
    PqSpan bytes;
    for (;;) {
        PqStatus s = pq_page_bytes(r, at, n, &bytes);
        if (s != PQ_OK) return s;
        PqCursor c = {bytes, false};
        if (pq_page(&c, p)) { head = n - c.s.n; break; }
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
    if (p->has_crc && pq_crc32(*body) != p->crc) return PQ_INVALID;
    *next = at + size;
    return PQ_OK;
}

/* Keep page checkpoints at the window start, requested end, and prefetched
 * end. The middle checkpoint handles the common case where the next request
 * starts in the prefetch but needs more rows than it holds. */
static PqStatus pq_decode_window(PqReader *r, PqGroup g, size_t index,
                                 uint64_t begin, uint64_t need, uint64_t end, size_t prefetch) {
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
    /* Oversized dictionaries are decoded on demand, then the normal page
     * checkpoint is restored without scanning the intervening data pages. */
    bool reload = d->first.pos > start && !d->has_dict;
    if (reload) pos = (PqPosition){.pos = start};
    PqCache *dst = &d->window;
    dst->data.n = dst->str.n = dst->list.n = 0;
    dst->prefetch = col->list || col->type == PQ_BYTES ? prefetch : 0;
    if (col->type == PQ_BYTES && !pq_offset(r, dst, &dst->str, 0)) return PQ_ALLOC;
    uint64_t count = 0;
    while (pos.pos < limit) {
        PqPage p;
        PqSpan body;
        uint64_t at = pos.pos;
        if (!reload) {
            if (pos.rows <= begin) anchor = pos;
            if (pos.rows <= need) resume = pos;
            if (pos.rows <= end) next = pos;
        }
        PqStatus s = pq_load_page(r, (size_t)at, (size_t)limit, &p, &body, &pos.pos);
        if (s != PQ_OK) return s;
        if (reload && (!p.dict || pos.pos != d->first.pos)) return PQ_INVALID;
        if (p.kind == 1) continue; /* obsolete INDEX_PAGE, not data */
        if (p.n < 0 || p.enc < 0) return PQ_INVALID;
        if (p.dict) {
            if (d->has_dict || pos.has_data || at != start) return PQ_INVALID;
            if (p.enc != 0 && p.enc != 2) return PQ_ENCODING;
        } else {
            bool inline_dict = d->has_dict && (m.dict < 0 || m.dict == m.data);
            if (at < (uint64_t)m.data || (!pos.has_data && !inline_dict && at != (uint64_t)m.data) ||
                (m.dict >= 0 && !d->has_dict) || (uint64_t)p.n > (uint64_t)m.cells - pos.cells) return PQ_INVALID;
        }
        PqSpan lev = body, input = body;
        size_t raw = (size_t)p.raw;
        if (p.v2) {
            if (p.rep < 0 || p.def < 0) return PQ_INVALID;
            uint64_t len = (uint64_t)p.rep + (uint64_t)p.def;
            if (len > raw || len > body.n) return PQ_INVALID;
            lev.n = (size_t)len;
            input.p += len; input.n -= len;
            raw -= (size_t)len;
        }
        if (m.codec == 1 && (!p.v2 || p.compress_values)) {
            /* Empty V2 value sections may have no Snappy block at all. */
            if (input.n || raw) {
                r->raw.n = 0;
                if (!pq_grow(r, &r->raw, raw ? raw : 1, PQ_MEMORY)) return PQ_ALLOC;
                if (!pq_snappy(input, r->raw.p, raw)) return PQ_INVALID;
                input = (PqSpan){r->raw.p, raw};
            }
        } else if (input.n != raw) return PQ_INVALID;
        if (p.dict) {
            s = pq_dictionary(r, col->type, input, (uint64_t)p.n, &d->dict);
            if (s != PQ_OK) { pq_cache_free(r, &d->dict); return s; }
            d->has_dict = true;
            if (reload) { pos = target; reload = false; }
            else d->first = anchor = resume = next = pos;
        } else {
            s = pq_data_page(r, col, &p, p.v2 ? lev : input, input, d, &pos, g.rows, begin, need, &end, &count);
            if (s != PQ_OK) return s;
            pos.cells += (uint64_t)p.n;
            pos.has_data = true;
            /* A V1 list may continue at the start of the next page. */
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
        /* Retry only the requested rows. Reclaim buffers, not dictionaries or
         * checkpoints, so a later read never has to restart an evicted chunk. */
        size_t used = r->used;
        for (size_t i = 0; i < r->cols; ++i) pq_drop_window(r, &r->decode[i]);
        if (need < end || r->used < used) s = pq_decode_window(r, g, index, begin, need, need, 0);
    }
    if (s != PQ_OK) pq_drop_window(r, d);
    if (d->has_dict && !d->dict_cached) {
        /* Admit dictionaries to a bounded cache. Large dictionaries must not
         * accumulate and leave no room for decoding even a single row. */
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

/* Arrow IPC FlatBuffers. Every offset is relative to a bounded metadata
 * region, including the signed displacement to a deduplicated vtable. */
typedef struct { PqSpan mem, vt, obj; size_t pos; } PqFb;
static bool pq_fb_table(PqSpan m, size_t pos, PqFb *out) {
    PqSpan head, vt, obj;
    if (!pq_span(m, pos, 4, &head)) return false;
    uint64_t u = pq_word(head.p, 4);
    int64_t shift = u < (UINT64_C(1) << 31) ? (int64_t)u : (int64_t)u - (INT64_C(1) << 32);
    uint64_t base;
    if (!shift || (shift > 0 && (uint64_t)shift > pos)) return false;
    base = shift > 0 ? pos - (uint64_t)shift : pos + (uint64_t)(-shift);
    if (!pq_span(m, base, 4, &head)) return false;
    uint64_t nv = pq_word(head.p, 2), no = pq_word(head.p + 2, 2);
    if (nv < 4 || (nv & 1) || no < 4 || !pq_span(m, base, nv, &vt) || !pq_span(m, pos, no, &obj)) return false;
    if (base < pos ? nv > pos - base : no > base - pos) return false;
    *out = (PqFb){m, vt, obj, pos};
    return true;
}
static bool pq_fb_target(PqSpan m, uint64_t pos, uint64_t *out) {
    PqSpan s;
    if (!pq_span(m, pos, 4, &s)) return false;
    uint64_t off = pq_word(s.p, 4);
    if (off < 4 || off > m.n - pos) return false;
    *out = pos + off;
    return true;
}
static bool pq_fb_root(PqSpan m, PqFb *out) {
    uint64_t x;
    return pq_fb_target(m, 0, &x) && pq_fb_table(m, (size_t)x, out);
}
static bool pq_fb_field(PqFb t, unsigned index, unsigned w, uint64_t *out) {
    size_t i = 4 + 2 * index;
    *out = 0;
    if (i >= t.vt.n) return true;
    uint64_t off = pq_word(t.vt.p + i, 2);
    if (!off) return true;
    if (off < 4 || off > t.obj.n || w > t.obj.n - off) return false;
    *out = t.pos + off;
    return true;
}
static bool pq_fb_num(PqFb t, unsigned field, unsigned w, uint64_t *out) {
    uint64_t pos;
    if (!pq_fb_field(t, field, w, &pos)) return false;
    *out = pos ? pq_word(t.mem.p + pos, w) : 0;
    return true;
}
static bool pq_fb_ref(PqFb t, unsigned i, uint64_t *out) {
    uint64_t pos;
    if (!pq_fb_field(t, i, 4, &pos)) return false;
    *out = 0;
    return !pos || pq_fb_target(t.mem, pos, out);
}
static bool pq_fb_child(PqFb t, unsigned i, PqFb *out) {
    uint64_t x;
    return pq_fb_ref(t, i, &x) && x && pq_fb_table(t.mem, (size_t)x, out);
}
static bool pq_fb_vec(PqFb t, unsigned i, unsigned w, PqSpan *out) {
    uint64_t x;
    *out = (PqSpan){0};
    if (!pq_fb_ref(t, i, &x)) return false;
    if (!x) return true;
    PqSpan n;
    return pq_span(t.mem, x, 4, &n) && pq_span(t.mem, x + 4, pq_word(n.p, 4) * w, out);
}
static bool pq_fb_member(PqFb t, PqSpan v, size_t i, PqFb *out) {
    uint64_t x;
    return i < v.n / 4 && pq_fb_target(t.mem, (size_t)(v.p - t.mem.p) + i * 4, &x) &&
           pq_fb_table(t.mem, (size_t)x, out);
}
static bool pq_arrow_name_ok(PqSpan s, bool leaf) {
    return (leaf || s.n) && s.n <= PQ_NAME && (!s.n || !memchr(s.p, 0, s.n));
}
static PqStatus pq_arrow_field(PqFb f, PqColumn *col, bool leaf) {
    uint64_t id, dict, nullable;
    PqSpan name, kids;
    PqFb type;
    if (!pq_fb_vec(f, 0, 1, &name) || !pq_arrow_name_ok(name, leaf) ||
        !pq_fb_num(f, 1, 1, &nullable) || nullable > 1 || !pq_fb_num(f, 2, 1, &id) ||
        !pq_fb_child(f, 3, &type) || !pq_fb_ref(f, 4, &dict) || !pq_fb_vec(f, 5, 4, &kids)) return PQ_INVALID;
    if (dict) return PQ_ARROW_LAYOUT;
    if (!leaf) col->name = name;
    if (id == 12 || id == 21) { /* List / LargeList */
        if (leaf || kids.n != 4) return PQ_SCHEMA;
        PqFb child;
        if (!pq_fb_member(f, kids, 0, &child)) return PQ_INVALID;
        col->list = id == 12 ? 4 : 8;
        return pq_arrow_field(child, col, true);
    }
    if (kids.n) return PQ_SCHEMA;
    uint64_t width, is_signed, pos;
    switch (id) {
        case 1: col->arrow_null = true; break; /* Null has a FieldNode but no buffers. */
        case 2: /* Int */
            if (!pq_fb_num(type, 0, 4, &width) || !pq_fb_num(type, 1, 1, &is_signed) || is_signed > 1) return PQ_INVALID;
            if (width != 8 && width != 16 && width != 32 && width != 64) return PQ_INVALID;
            col->bits = (unsigned)width;
            if (is_signed && width >= 32) col->type = width == 32 ? PQ_I32 : PQ_I64;
            break;
        case 3: /* FloatingPoint */
            if (!pq_fb_num(type, 0, 2, &width)) return PQ_INVALID;
            if (width > 2) return PQ_INVALID;
            col->bits = 16u << width;
            if (width) col->type = width == 1 ? PQ_F32 : PQ_F64;
            break;
        case 4: case 5: case 19: case 20: /* Binary/Utf8 and Large variants */
            col->type = PQ_BYTES;
            col->depth = id < 19 ? 4 : 8; /* Arrow byte-offset width */
            break;
        /* These layouts have a validity bitmap and one fixed-width buffer,
         * so they can be skipped even though the values are not projectable. */
        case 6: col->bits = 1; break; /* Bool */
        case 7: /* Decimal, bitWidth defaults to 128. */
            if (!pq_fb_field(type, 2, 4, &pos)) return PQ_INVALID;
            width = pos ? pq_word(type.mem.p + pos, 4) : 128;
            if (width != 32 && width != 64 && width != 128 && width != 256) return PQ_INVALID;
            col->bits = (unsigned)width;
            break;
        case 8: /* Date, unit defaults to MILLISECOND (64-bit). */
            if (!pq_fb_field(type, 0, 2, &pos)) return PQ_INVALID;
            width = pos ? pq_word(type.mem.p + pos, 2) : 1;
            if (width > 1) return PQ_INVALID;
            col->bits = width ? 64 : 32;
            break;
        case 9: /* Time, unit defaults to MILLISECOND and bitWidth to 32. */
            if (!pq_fb_field(type, 0, 2, &pos)) return PQ_INVALID;
            width = pos ? pq_word(type.mem.p + pos, 2) : 1;
            if (!pq_fb_field(type, 1, 4, &pos)) return PQ_INVALID;
            col->bits = pos ? pq_word(type.mem.p + pos, 4) : 32;
            if (width > 3 || col->bits != (width < 2 ? 32u : 64u)) return PQ_INVALID;
            break;
        case 10: col->bits = 64; break; /* Timestamp */
        case 18: /* Duration, any of the four TimeUnit values. */
            if (!pq_fb_num(type, 0, 2, &width) || width > 3) return PQ_INVALID;
            col->bits = 64;
            break;
        case 11: /* Interval: YEAR_MONTH, DAY_TIME, MONTH_DAY_NANO. */
            if (!pq_fb_num(type, 0, 2, &width) || width > 2) return PQ_INVALID;
            col->bits = 32u << width;
            break;
        case 15: /* FixedSizeBinary: byteWidth is a nonnegative int32. */
            if (!pq_fb_num(type, 0, 4, &width) || width > INT32_MAX) return PQ_INVALID;
            col->bits = width * 8;
            break;
        default: return PQ_TYPE;
    }
    return PQ_OK;
}
static PqStatus pq_arrow_schema(PqReader *r, PqFb schema) {
    uint64_t endian;
    PqSpan fields;
    if (!pq_fb_num(schema, 0, 2, &endian) || !pq_fb_vec(schema, 1, 4, &fields)) return PQ_INVALID;
    if (endian || fields.n / 4 > PQ_COLS) return PQ_SCHEMA;
    r->cols = fields.n / 4;
    for (size_t i = 0; i < r->cols; ++i) {
        PqFb f;
        if (!pq_fb_member(schema, fields, i, &f)) return PQ_INVALID;
        PqStatus s = pq_arrow_field(f, &r->col[i], false);
        if (s != PQ_OK) return s;
    }
    return pq_names_unique(r) ? PQ_OK : PQ_INVALID;
}

typedef struct { size_t next, meta_size, body_at, body_size; PqFb header; uint64_t kind; } PqMessage;
/* Accept continuation-marker and legacy four-byte framing, reading only metadata. */
static PqStatus pq_arrow_message(PqReader *r, PqBuf *buf, size_t at, PqMessage *m) {
    size_t limit = r->data_end;
    uint8_t prefix[4];
    if (at > limit || limit - at < 4) return PQ_INVALID;
    PqStatus s = pq_read(r, at, prefix, sizeof(prefix));
    if (s != PQ_OK) return s;
    uint64_t len = pq_word(prefix, 4);
    size_t start = at + 4;
    if (len == UINT32_MAX) {
        if (limit - start < 4) return PQ_INVALID;
        if ((s = pq_read(r, start, prefix, sizeof(prefix))) != PQ_OK) return s;
        len = pq_word(prefix, 4);
        start += 4;
    }
    *m = (PqMessage){.next = start};
    if (!len) return PQ_OK;
    if (len > limit - start) return PQ_INVALID;
    if (len > PQ_PAGE) return PQ_META_LIMIT;
    if ((s = pq_load(r, buf, start, (size_t)len)) != PQ_OK) return s;
    PqFb msg;
    uint64_t version, body;
    m->body_at = start + (size_t)len;
    if (!pq_fb_root((PqSpan){buf->p, buf->n}, &msg) ||
        !pq_fb_num(msg, 0, 2, &version) || !pq_fb_num(msg, 1, 1, &m->kind) || !m->kind ||
        !pq_fb_child(msg, 2, &m->header) || !pq_fb_num(msg, 3, 8, &body) ||
        body > limit - m->body_at) return PQ_INVALID;
    if (version != 3 && version != 4) return PQ_VERSION;
    m->meta_size = m->body_at - at;
    m->body_size = (size_t)body;
    m->next = m->body_at + m->body_size;
    return PQ_OK;
}
static PqStatus pq_arrow_record(PqMessage m, uint64_t *rows) {
    if (m.kind != 3) return PQ_ARROW_LAYOUT;
    uint64_t compress;
    PqSpan variadic;
    if (!pq_fb_num(m.header, 0, 8, rows) || *rows > INT64_MAX ||
        !pq_fb_ref(m.header, 3, &compress) || !pq_fb_vec(m.header, 4, 8, &variadic)) return PQ_INVALID;
    if (compress) return PQ_CODEC;
    if (variadic.n) return PQ_ARROW_LAYOUT;
    if (*rows > PQ_CELLS || m.body_size > PQ_ARROW_BODY) return PQ_ARROW_LIMIT;
    return PQ_OK;
}
static PqStatus pq_arrow_group(PqReader *r, PqMessage m, size_t at) {
    uint64_t rows;
    PqStatus s = pq_arrow_record(m, &rows);
    return s == PQ_OK ? pq_group(r, rows, (PqSpan){0}, at) : s;
}
static PqStatus pq_arrow_open(PqReader *r) {
    size_t size = r->file_size;
    PqMessage m;
    uint8_t head[6], tail[10];
    if (size < sizeof(head)) return PQ_INVALID;
    PqStatus s = pq_read(r, 0, head, sizeof(head));
    if (s != PQ_OK) return s;
    r->data_end = size;
    if (!memcmp(head, "ARROW1", 6)) {
        if (size < 18) return PQ_INVALID;
        if ((s = pq_read(r, size - sizeof(tail), tail, sizeof(tail))) != PQ_OK) return s;
        if (memcmp(tail + 4, "ARROW1", 6)) return PQ_INVALID;
        uint64_t n = pq_word(tail, 4);
        if (!n || n > size - 18) return PQ_INVALID;
        if (n > PQ_PAGE) return PQ_META_LIMIT;
        r->data_end = size - 10 - (size_t)n;
        if ((s = pq_load(r, &r->meta, r->data_end, (size_t)n)) != PQ_OK) return s;
        PqFb footer, schema;
        PqSpan dict, blocks;
        uint64_t version;
        if (!pq_fb_root((PqSpan){r->meta.p, r->meta.n}, &footer) ||
            !pq_fb_num(footer, 0, 2, &version) || !pq_fb_child(footer, 1, &schema) ||
            !pq_fb_vec(footer, 2, 24, &dict) || !pq_fb_vec(footer, 3, 24, &blocks)) return PQ_INVALID;
        if (version != 3 && version != 4) return PQ_VERSION;
        if (dict.n) return PQ_ARROW_LAYOUT;
        if (blocks.n / 24 > PQ_GROUPS) return PQ_GROUP_LIMIT;
        if ((s = pq_arrow_schema(r, schema)) != PQ_OK) return s;
        size_t end = 8;
        for (size_t i = 0; i < blocks.n; i += 24) {
            const uint8_t *b = blocks.p + i;
            uint64_t start = pq_word(b, 8);
            if (start < end || start > r->data_end) return PQ_INVALID;
            if ((s = pq_arrow_message(r, &r->raw, (size_t)start, &m)) != PQ_OK) return s;
            if (!m.kind || m.meta_size != pq_word(b + 8, 4) || m.body_size != pq_word(b + 16, 8)) return PQ_INVALID;
            if ((s = pq_arrow_group(r, m, (size_t)start)) != PQ_OK) return s;
            end = m.next;
        }
    } else {
        if ((s = pq_arrow_message(r, &r->meta, 0, &m)) != PQ_OK) return s;
        if (m.kind != 1 || m.body_size) return PQ_INVALID;
        if ((s = pq_arrow_schema(r, m.header)) != PQ_OK) return s;
        size_t at = m.next;
        while (at < size) {
            if ((s = pq_arrow_message(r, &r->raw, at, &m)) != PQ_OK) return s;
            if (!m.kind) return m.next == size ? PQ_OK : PQ_INVALID;
            if ((s = pq_arrow_group(r, m, at)) != PQ_OK) return s;
            at = m.next;
        }
    }
    return PQ_OK;
}

typedef struct { PqCursor nodes, bufs; PqSpan body; uint64_t end; } PqArrow;
static bool pq_arrow_buf(PqArrow *a, PqSpan *out) {
    uint64_t off = pq_get(&a->bufs, 8), len = pq_get(&a->bufs, 8);
    if (a->bufs.bad || !pq_span(a->body, off, len, out) || (len && off < a->end)) return false;
    if (len) a->end = off + len; /* Legacy empty buffers may use offset zero. */
    return true;
}
static bool pq_arrow_node(PqArrow *a, uint64_t *n, uint64_t *nulls) {
    *n = pq_get(&a->nodes, 8);
    *nulls = pq_get(&a->nodes, 8);
    return !a->nodes.bad && *n <= PQ_CELLS && *nulls <= *n;
}
static bool pq_arrow_valid(PqArrow *a, uint64_t n, uint64_t nulls, PqSpan *valid) {
    return pq_arrow_buf(a, valid) && ((!nulls && !valid->n) || valid->n >= (n + 7) / 8);
}
static bool pq_arrow_offsets(PqSpan data, uint64_t count, unsigned w, uint64_t max) {
    /* Arrow permits a 0-byte offsets buffer for length-0 variable-size/list arrays. */
    if (!count && !data.n) return true;
    if ((count + 1) * w > data.n) return false;
    uint64_t last = pq_word(data.p, w);
    if (last > max) return false;
    for (uint64_t i = 1; i <= count; ++i) {
        uint64_t x = pq_word(data.p + i * w, w);
        if (x < last || x > max) return false;
        last = x;
    }
    return true;
}
static bool pq_arrow_nulls(PqSpan valid, uint64_t n, uint64_t nulls, PqSpan offs, unsigned w, bool *has) {
    if (!valid.n) return nulls == 0;
    uint64_t count = 0;
    for (uint64_t i = 0; i < n; ++i) {
        if (valid.p[i / 8] & (1u << (i % 8))) continue;
        ++count;
        if (!w || pq_word(offs.p + i * w, w) != pq_word(offs.p + (i + 1) * w, w)) *has = true;
    }
    return nulls == count;
}
static PqStatus pq_arrow_views(PqReader *r, PqGroup g) {
    /* Loading this batch can move or overwrite input. No old view remains
     * addressable after a short read or a failure validating any column. */
    r->cached = SIZE_MAX;
    PqMessage m;
    uint64_t rows;
    PqStatus s = pq_arrow_message(r, &r->raw, g.at, &m);
    if (s != PQ_OK) return s;
    if ((s = pq_arrow_record(m, &rows)) != PQ_OK) return s;
    if (rows != g.rows) return PQ_INVALID;
    PqSpan nodes, bufs;
    if (!pq_fb_vec(m.header, 1, 16, &nodes) || !pq_fb_vec(m.header, 2, 16, &bufs)) return PQ_INVALID;
    if ((s = pq_load(r, &r->input, m.body_at, m.body_size)) != PQ_OK) return s;
    PqArrow a = {{nodes, false}, {bufs, false}, {r->input.p, r->input.n}, 0};
    for (size_t i = 0; i < r->cols; ++i) {
        const PqColumn *col = &r->col[i];
        PqView v = {.lw = col->list, .sw = col->depth};
        uint64_t n, nulls, nl = 0;
        PqSpan valid, list_valid = {0};
        if (v.lw) {
            if (!pq_arrow_node(&a, &n, &nl) || n != g.rows || !pq_arrow_valid(&a, n, nl, &list_valid) ||
                !pq_arrow_buf(&a, &v.list)) return PQ_INVALID;
        }
        if (!pq_arrow_node(&a, &n, &nulls)) return PQ_INVALID;
        if (v.lw) {
            if (!pq_arrow_offsets(v.list, g.rows, v.lw, n) ||
                !pq_arrow_nulls(list_valid, g.rows, nl, v.list, v.lw, &v.nulls)) return PQ_INVALID;
        } else if (n != g.rows) return PQ_INVALID;
        if (col->arrow_null) {
            if (nulls != n) return PQ_INVALID;
            continue;
        }
        if (!pq_arrow_valid(&a, n, nulls, &valid)) return PQ_INVALID;
        if (col->type == PQ_BYTES && !pq_arrow_buf(&a, &v.str)) return PQ_INVALID;
        if (!pq_arrow_buf(&a, &v.data)) return PQ_INVALID;
        if (col->type == PQ_BYTES) {
            if (!pq_arrow_offsets(v.str, n, v.sw, v.data.n)) return PQ_INVALID;
        } else if ((n * col->bits + 7) / 8 > v.data.n) return PQ_INVALID;
        if (!pq_arrow_nulls(valid, n, nulls, (PqSpan){0}, 0, &v.nulls)) return PQ_INVALID;
        v.count = n;
        r->views[i] = v;
    }
    return !a.nodes.s.n && !a.bufs.s.n ? PQ_OK : PQ_INVALID;
}

/* One projection token is index,mode[,parameters]. Raw retains the physical
 * scalar dtype. Ids (including lists) always emit normalized i64 CSR; hash
 * modes reuse featprep's exact byte/id hash and unsigned bucket reduction. */
typedef enum { PP_RAW, PP_DENSE, PP_PREP, PP_IDS, PP_MOD, PP_HASH } PqMode;
typedef struct {
    size_t col;
    PqMode mode;
    FpHash alg;
    uint64_t seed, buckets;
    FpDenseCol cfg;
} PqProject;
static char *pq_token(char **rest) {
    char *s = *rest;
    if (s) {
        char *end = strchr(s, ',');
        if (end) *end++ = '\0';
        *rest = end;
    }
    return s;
}
static bool pq_projection(PqReader *r, char *text, PqProject *p, PqStatus *status) {
    uint64_t col;
    char *idx = pq_token(&text), *mode = pq_token(&text);
    if (!mode || !rt_parse_u64(idx, &col) || col >= r->cols) return false;
    const PqColumn *c = &r->col[col];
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
        if (a[1] > a[2] || (a[3] != 0 && a[3] != 1) || a[7] <= 0 ||
            (a[4] != 0 && a[4] != 1 && a[4] != 2)) return false;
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
    return !c->list && c->type != PQ_BYTES;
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
/* Use subtraction/division so a stale or inconsistent view cannot overflow an extent check. */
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
            out[i * stride] = (float)pq_signed(bits, 8); /* No intermediate f64 rounding. */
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
/* Offsets are validated at import and checked again before accessing any data. */
static bool pq_offset_range(PqSpan b, unsigned w, size_t start, size_t n) {
    return (w == 4 || w == 8) && start < b.n / w && n < b.n / w - start;
}
static uint64_t pq_list_at(PqView v, size_t i) {
    return v.lw ? pq_word(v.list.p + i * v.lw, v.lw) : i;
}
static PqStatus pq_emit(PqOutputs *o, PqType t, PqView v, const PqProject *p,
                        size_t start, size_t n, uint64_t *val, size_t *count, uint64_t *off) {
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
            if (w == 4) { uint32_t b = (uint32_t)raw; memcpy((uint8_t *)out + i * w, &b, 4); }
            else memcpy((uint8_t *)out + i * w, &raw, 8);
        }
#endif
        *count = n;
        return PQ_OK;
    }
    if (t == PQ_BAD || (v.lw ? !pq_offset_range(v.list, v.lw, start, n) :
                       (start > v.count || n > v.count - start))) return PQ_INVALID;
    uint64_t first = pq_list_at(v, start), last = pq_list_at(v, start + n);
    if (first > last || last > v.count || last > SIZE_MAX) return PQ_INVALID;
    *count = (size_t)(last - first);
    if (t == PQ_BYTES ? (*count && !pq_offset_range(v.str, v.sw, (size_t)first, *count)) : last > v.data.n / w)
        return PQ_INVALID;
    uint64_t *values = pq_tensor(o, DT_I64, *count, val);
    int64_t *offsets = pq_tensor(o, DT_I64, n + 1, off);
    if (!values || !offsets) return PQ_ALLOC;
    if (!v.lw) {
        for (size_t i = 0; i <= n; ++i) offsets[i] = (int64_t)i;
    } else {
        uint64_t prev = first;
        for (size_t i = 0; i <= n; ++i) {
            uint64_t k = pq_list_at(v, start + i);
            if (k < prev || k > last) return PQ_INVALID;
            offsets[i] = (int64_t)(k - first);
            prev = k;
        }
    }
    if (p->mode == PP_IDS && t == PQ_I64) {
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
        if (*count) memcpy(values, v.data.p + first * 8, *count * 8);
#else
        for (size_t i = first; i < last; ++i) values[i - first] = pq_word(v.data.p + i * 8, 8);
#endif
    } else if (t == PQ_BYTES) {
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
    } else for (size_t i = first; i < last; ++i) {
        int64_t id = pq_signed(pq_word(v.data.p + i * w, w), w);
        uint64_t result;
        if (p->mode == PP_HASH) result = fp_bucket(fp_hash_id(p->alg, (uint64_t)id, p->seed), p->buckets);
        else if (p->mode == PP_MOD && (uint64_t)id >= p->buckets) {
            int64_t rem = id % (int64_t)p->buckets;
            result = (uint64_t)(rem < 0 ? rem + (int64_t)p->buckets : rem);
        } else result = (uint64_t)id; /* Already-normalized IDs need no division. */
        values[i - first] = result;
    }
    return PQ_OK;
}

/* Reader IDs are never recycled in a daemon. Tensors use the normal slot
 * lifecycle (including epochs); reader close never invalidates a tensor. */
static PqReader pq_readers[PQ_OPEN_MAX];
static uint64_t pq_next_id = 1;
static void pq_cleanup(void) {
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i) pq_destroy(&pq_readers[i]);
}
/* Closes the readers one in-process context opened (its destroy while other contexts stay live). */
static void pq_cleanup_owner(const void *owner) {
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i) {
        if (pq_readers[i].id && pq_readers[i].owner == owner) pq_destroy(&pq_readers[i]);
    }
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
    const char *code = s >= PQ_SCHEMA ? "ERR_UNSUPPORTED" : (s == PQ_IO || s == PQ_CHANGED) ? "ERR_IO" :
                       s == PQ_ALLOC ? "ERR_ALLOC" : "ERR_INVALID_ARG";
    const char *msg;
    switch (s) {
        case PQ_IO: msg = "cannot open or read columnar input"; break;
        case PQ_CHANGED: msg = "columnar input changed size while open"; break;
        case PQ_ALLOC: msg = "columnar reader allocation or 256 MiB memory limit"; break;
        case PQ_SCHEMA: msg = "unsupported columnar schema shape, byte order or column count"; break;
        case PQ_TYPE: msg = "unsupported column type"; break;
        case PQ_CODEC: msg = arrow ? "unsupported Arrow IPC compression codec" :
                                     "unsupported Parquet codec (only UNCOMPRESSED and SNAPPY)"; break;
        case PQ_ENCODING: msg = "unsupported Parquet page encoding"; break;
        case PQ_NULL: msg = "null value in a projected scalar or list item"; break;
        case PQ_VERSION: msg = "unsupported columnar file version"; break;
        case PQ_GROUP_LIMIT: msg = "columnar row-group/RecordBatch count or total row limit exceeded"; break;
        case PQ_META_LIMIT: msg = "columnar metadata exceeds 64 MiB"; break;
        case PQ_PAGE_LIMIT: msg = "Parquet page exceeds 64 MiB or 8,388,608 cells"; break;
        case PQ_ARROW_LIMIT: msg = "Arrow RecordBatch exceeds 256 MiB or 8,388,608 rows"; break;
        case PQ_EXTERNAL: msg = "external or encrypted Parquet column chunks are unsupported"; break;
        case PQ_ARROW_LAYOUT: msg = "Arrow IPC dictionaries or variadic buffers are unsupported"; break;
        default: msg = opening ? "invalid columnar file metadata" : "invalid column data, selected value or batch range";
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
    if (fstat(r->fd, &sb)) { pq_error(fd, req, PQ_IO, r->arrow, false); return; }
    if ((uintmax_t)sb.st_size != r->file_size) { pq_error(fd, req, PQ_CHANGED, r->arrow, false); return; }
    if (row == r->rows) { send_ok(fd, req, "0 0 0"); return; }
    size_t lo = 0, hi = r->ngroups;
    while (lo < hi) {
        size_t mid = lo + (hi - lo) / 2;
        PqGroup b = r->groups[mid];
        if (b.row + b.rows <= row) lo = mid + 1; else hi = mid;
    }
    PqGroup g = r->groups[lo];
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
        size_t index = proj[i].col;
        d += pq_dense_mode(proj[i].mode);
        if (!seen[index] && (r->col[index].list || r->col[index].type == PQ_BYTES)) ++wide;
        seen[index] = true;
    }
    /* Reserve space for required rows, dictionaries and shared page buffers. */
    size_t prefetch = wide ? PQ_MEMORY / (4 * wide) : PQ_PREFETCH;
    if (prefetch < (256u << 10)) prefetch = 256u << 10;
    if (prefetch > PQ_PREFETCH) prefetch = PQ_PREFETCH;
    uint64_t dense = 0;
    float *matrix = NULL;
    if (d) {
        matrix = pq_tensor(&outputs, DT_F32, n * d, &dense);
        if (!matrix) { s = PQ_ALLOC; goto error; }
    }
    char out[64 + PQ_COLS * 64];
    size_t used = (size_t)snprintf(out, sizeof(out), "%zu %" PRIu64 " %zu", n, dense, d);
    size_t j = 0;
    for (size_t i = 0; i < nproj; ++i) {
        size_t index = proj[i].col;
        PqType t = r->col[index].type;
        size_t begin = (size_t)offset;
        if (r->arrow) {
            if (r->views[index].nulls) { s = PQ_NULL; goto error; }
        } else {
            s = pq_decode(r, g, index, offset, offset + n, offset + left, prefetch);
            if (s != PQ_OK) goto error;
            begin = (size_t)(offset - r->decode[index].begin);
        }
        PqView v = r->arrow ? r->views[index] : pq_view(t, &r->decode[index].window);
        if (pq_dense_mode(proj[i].mode)) {
            if (!pq_emit_dense(t, v, &proj[i], begin, n, matrix + j++, d)) { s = PQ_INVALID; goto error; }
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
        if (!bytes || (bytes & 1) || bytes / 2 >= sizeof(path)) goto args;
        for (size_t i = 0; i < bytes / 2; ++i) {
            int a = rt_hex_nibble(tokens[0][2 * i]), b = rt_hex_nibble(tokens[0][2 * i + 1]);
            if (a < 0 || b < 0 || !(a | b)) goto args;
            path[i] = (char)((a << 4) | b);
        }
        path[bytes / 2] = '\0';
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
            send_err(fd, req, 0, pcode, pmsg);
            return true;
        }
        for (size_t i = 0; i < PQ_OPEN_MAX; ++i) if (!pq_readers[i].id) {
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
        if (close_p) { pq_destroy(r); send_ok(fd, req, NULL); }
        else if (schema) pq_schema_reply(fd, req, r);
        else {
            uint64_t row, want;
            PqProject proj[PQ_COLS];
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
