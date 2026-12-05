#ifndef ALIEN_ML_RT_PARQUET_OPS_H
#define ALIEN_ML_RT_PARQUET_OPS_H

/* Native CPU columnar input. Files must remain immutable while open (as with
 * any mmap reader). Output tensors own their storage and survive CLOSE.
 * Bounds below limit metadata work and decompression/amplification per reader.
 * Schema/index parsing does not touch column bodies; Parquet caches one group,
 * while Arrow views point into the mapping until the requested slice is emitted. */
#define PQ_COLS 64
#define PQ_NAME 128
#define PQ_OPEN_MAX 8
#define PQ_GROUPS 65536
#define PQ_BATCH (1u << 20)
#define PQ_MEMORY (256u << 20)
#define PQ_PAGE (64u << 20)
#define PQ_CELLS (8u << 20)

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
            if (elem) { uint64_t b = pq_get(c, 1); if (b != 1 && b != 2) c->bad = true; }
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
} PqColumn;
typedef struct { uint64_t row, rows; PqSpan meta, body; } PqGroup;
typedef struct { uint8_t *p; size_t n, cap; } PqBuf;
typedef struct {
    PqBuf data, str, list;
    bool ready;
} PqCache;
typedef struct { PqSpan data, str, list; unsigned sw, lw; uint64_t count; bool nulls; } PqView;
typedef struct {
    PqSpan file;
    bool arrow;
    uint64_t id, rows;
    size_t cols, ngroups, capgroups, cached, used, data_end;
    PqColumn col[PQ_COLS];
    PqGroup *groups;
    PqCache cache[PQ_COLS];
    PqView views[PQ_COLS];
} PqReader;
typedef enum { PQ_OK, PQ_INVALID, PQ_UNSUPPORTED, PQ_ALLOC, PQ_IO } PqStatus;
static bool pq_equal(PqSpan a, PqSpan b) { return a.n == b.n && !memcmp(a.p, b.p, a.n); }
static bool pq_name_ok(PqSpan s) { return s.n && s.n <= PQ_NAME && !memchr(s.p, 0, s.n); }
static bool pq_names_unique(PqReader *r) {
    for (size_t i = 0; i < r->cols; ++i) {
        if (!pq_name_ok(r->col[i].name)) return false;
        for (size_t j = 0; j < i; ++j) if (pq_equal(r->col[i].name, r->col[j].name)) return false;
    }
    return true;
}
static PqStatus pq_group(PqReader *r, uint64_t rows, PqSpan meta, PqSpan body) {
    if (rows > PQ_CELLS || r->rows > INT64_MAX - rows || r->ngroups == PQ_GROUPS) return PQ_UNSUPPORTED;
    if (r->ngroups == r->capgroups) {
        size_t cap = r->capgroups ? r->capgroups * 2 : 16;
        PqGroup *p = realloc(r->groups, cap * sizeof(*p));
        if (!p) return PQ_ALLOC;
        r->groups = p;
        r->capgroups = cap;
    }
    r->groups[r->ngroups++] = (PqGroup){r->rows, rows, meta, body};
    r->rows += rows;
    return PQ_OK;
}
static void pq_cache_free(PqReader *r, PqCache *c) {
    r->used -= c->data.cap + c->str.cap + c->list.cap;
    free(c->data.p); free(c->str.p); free(c->list.p);
    *c = (PqCache){0};
}
static void pq_clear(PqReader *r) {
    for (size_t i = 0; i < r->cols; ++i) pq_cache_free(r, &r->cache[i]);
}
static void pq_destroy(PqReader *r) {
    pq_clear(r);
    free(r->groups);
    if (r->file.n) munmap((void *)r->file.p, r->file.n);
    *r = (PqReader){0};
}
static bool pq_grow(PqReader *r, PqBuf *b, size_t extra) {
    if (extra > PQ_MEMORY - b->n) return false;
    size_t need = b->n + extra;
    if (need <= b->cap) return true;
    size_t cap = b->cap ? b->cap * 2 : 64;
    if (cap < need) cap = need;
    if (cap - b->cap > PQ_MEMORY - r->used) cap = need;
    if (cap - b->cap > PQ_MEMORY - r->used) return false;
    uint8_t *p = realloc(b->p, cap);
    if (!p) return false;
    r->used += cap - b->cap;
    b->cap = cap;
    b->p = p;
    return true;
}
static bool pq_append(PqReader *r, PqBuf *b, const void *p, size_t n) {
    if (!n) return true;
    if (!pq_grow(r, b, n)) return false;
    memcpy(b->p + b->n, p, n);
    b->n += n;
    return true;
}
static bool pq_offset(PqReader *r, PqBuf *b, uint64_t x) {
    uint8_t raw[8];
    for (unsigned i = 0; i < 8; ++i) raw[i] = (uint8_t)(x >> (i * 8));
    return pq_append(r, b, raw, 8);
}

/* Parquet schema and footer. Accept canonical LIST, the older two-level
 * LIST with a repeated primitive, and unannotated repeated primitives. */
typedef struct { int64_t type, rep, children, logical; PqSpan name; } PqElem;
static PqElem pq_elem(PqCursor *c) {
    PqElem e = {-1, -1, 0, -1, {0}};
    int id = 0;
    for (unsigned t; (t = pq_field(c, &id));) {
        switch (id) {
            case 1: e.type = pq_int(c, t, PT_I32); break;
            case 3: e.rep = pq_int(c, t, PT_I32); break;
            case 4: e.name = pq_binary(c, t); break;
            case 5: e.children = pq_int(c, t, PT_I32); break;
            case 6: e.logical = pq_int(c, t, PT_I32); break;
            case 10: {
                if (t != PT_STRUCT) { c->bad = true; break; }
                int lid = 0;
                unsigned lt;
                while ((lt = pq_field(c, &lid))) {
                    if (lid == 3 && lt == PT_STRUCT) e.logical = 3; /* LogicalType.LIST */
                    pq_skip(c, lt, 0, false);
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
    if (root.children > PQ_COLS) return PQ_UNSUPPORTED;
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
            if (e.type != -1 || e.children != 1 || e.logical != 3 || e.rep == 2) return PQ_UNSUPPORTED;
            if (seen >= n) return PQ_INVALID;
            PqElem repeated = pq_elem(c);
            ++seen;
            if (c->bad || !pq_name_ok(repeated.name)) return PQ_INVALID;
            if (repeated.rep != 2) return PQ_UNSUPPORTED;
            p->list = 8;
            p->path[1] = repeated.name;
            p->depth = 2;
            ++p->def;
            if (repeated.type >= 0 && !repeated.children) e = repeated;
            else {
                if (repeated.children != 1 || repeated.type != -1) return PQ_UNSUPPORTED;
                if (seen >= n) return PQ_INVALID;
                PqElem leaf = pq_elem(c);
                ++seen;
                if (c->bad || !pq_name_ok(leaf.name)) return PQ_INVALID;
                if (leaf.children || leaf.rep < 0 || leaf.rep > 1) return PQ_UNSUPPORTED;
                p->path[2] = leaf.name;
                p->depth = 3;
                p->def += (unsigned)leaf.rep;
                e = leaf;
            }
        } else if (e.rep == 2) { p->list = 8; }
        p->empty = p->list ? p->def - (p->depth == 3 ? (unsigned)e.rep : 0) : 0;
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
    PqSpan f = r->file;
    if (f.n < 12 || memcmp(f.p, "PAR1", 4) || memcmp(f.p + f.n - 4, "PAR1", 4)) return PQ_INVALID;
    size_t n = (size_t)pq_word(f.p + f.n - 8, 4);
    if (!n || n > f.n - 12) return PQ_INVALID;
    if (n > PQ_PAGE) return PQ_UNSUPPORTED;
    r->data_end = f.n - 8 - n;
    PqCursor c = {{f.p + r->data_end, n}, false};
    bool schema = false, groups = false;
    int id = 0;
    int64_t rows = -1, version = -1;
    for (unsigned t; (t = pq_field(&c, &id));) {
        if (id == 1) version = pq_int(&c, t, PT_I32);
        else if (id == 2) {
            if (schema) return PQ_INVALID;
            PqStatus s = pq_schema(r, &c, t);
            if (s != PQ_OK) return s;
            schema = true;
        } else if (id == 3) rows = pq_int(&c, t, PT_I64);
        else if (id == 4) {
            if (groups || !schema) return PQ_INVALID;
            uint64_t ng = pq_list(&c, t, PT_STRUCT);
            if (ng > PQ_GROUPS) return PQ_UNSUPPORTED;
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
                PqStatus s = pq_group(r, (uint64_t)nr, cols, (PqSpan){0});
                if (s != PQ_OK) return s;
            }
            groups = true;
        } else pq_skip(&c, t, 0, false);
    }
    if (c.bad || c.s.n || !schema || !groups || rows < 0 || (uint64_t)rows != r->rows || version < 1) return PQ_INVALID;
    return version <= 2 ? PQ_OK : PQ_UNSUPPORTED;
}

/* Column chunk metadata references exactly one in-file leaf. The footer
 * traversal validates framing; only selected chunks need a supported codec. */
typedef struct { int64_t codec, type, cells, size, data, dict; bool external; } PqChunk;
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
                case 11: m->dict = pq_int(c, mt, PT_I64); if (m->dict < 4) c->bad = true; break;
                default: pq_skip(c, mt, 0, false);
            }
        }
    }
    return !c->bad && (m->external || (path && m->type >= 0 && m->codec >= 0 && m->cells >= 0 &&
           m->size >= 0 && m->data >= 4 && (m->dict < 0 || m->dict < m->data)));
}

typedef struct {
    int64_t kind, raw, compressed, n, enc, def, rep, rows, nulls;
    bool v1, v2, dict, compress_values;
} PqPage;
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
    *p = (PqPage){-1, -1, -1, -1, -1, -1, -1, -1, -1, false, false, false, true};
    int id = 0;
    for (unsigned t; (t = pq_field(c, &id));) {
        if (id >= 1 && id <= 3) {
            p->kind = id == 1 ? pq_int(c, t, PT_I32) : p->kind;
            if (id == 2) p->raw = pq_int(c, t, PT_I32);
            if (id == 3) p->compressed = pq_int(c, t, PT_I32);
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
    return pq_append(r, &a->data, val.p, val.n) &&
           (t != PQ_BYTES || pq_offset(r, &a->str, a->data.n));
}
static PqSpan pq_plain(PqCursor *c, PqType t) {
    uint64_t n = t == PQ_BYTES ? pq_get(c, 4) : pq_width(t);
    return pq_take(c, n);
}
static PqStatus pq_dictionary(PqReader *r, PqType t, PqSpan payload, uint64_t n, PqCache *dict) {
    if (t != PQ_BYTES) {
        if (payload.n != n * pq_width(t)) return PQ_INVALID;
        return pq_append(r, &dict->data, payload.p, payload.n) ? PQ_OK : PQ_ALLOC;
    }
    if (n > payload.n / 4) return PQ_INVALID;
    if (!pq_offset(r, &dict->str, 0)) return PQ_ALLOC;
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
                             PqSpan levels, PqSpan values, const PqCache *dict, bool has_dict,
                             PqCache *dst, uint64_t limit, uint64_t *rows, uint64_t *count, bool *in_list) {
    const PqType type = col->type;
    uint64_t n = (uint64_t)p->n;
    PqCursor c = {levels, false};
    if (!p->v2 && ((col->list && p->rep != 3) || (col->def && p->def != 3))) return PQ_UNSUPPORTED;
    PqRun rep = pq_levels(&c, col->list != 0, n, p->v2, p->rep);
    PqRun def = pq_levels(&c, col->def, n, p->v2, p->def);
    if (c.bad || (p->v2 && c.s.n)) return PQ_INVALID;
    c.s = p->v2 ? values : c.s;
    if (p->enc != 0 && p->enc != 2 && p->enc != 8) return PQ_UNSUPPORTED;
    bool indexed = p->enc != 0;
    bool fixed_plain = !indexed && type != PQ_BYTES;
    if (indexed && !has_dict) return PQ_INVALID;
    /* Scalar PLAIN stores a contiguous run when all definitions are present. */
    if (fixed_plain && !col->list) {
        for (uint64_t i = 0; col->def && i < n; ++i) {
            uint64_t dl = pq_run(&def);
            if (def.c.bad || dl > col->def) return PQ_INVALID;
            if (dl < col->def) return PQ_UNSUPPORTED;
        }
        if (!pq_run_end(&def) || c.s.n != n * pq_width(type) || n > limit - *rows ||
            (p->v2 && (p->nulls != 0 || p->rows < 0 || (uint64_t)p->rows != n))) return PQ_INVALID;
        *rows += n;
        *count += n;
        return pq_append(r, &dst->data, c.s.p, c.s.n) ? PQ_OK : PQ_ALLOC;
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
        dv = pq_view(type, dict);
    }
    uint64_t before = *rows, old_count = *count;
    for (uint64_t i = 0; i < n; ++i) {
        uint64_t rl = col->list ? pq_run(&rep) : 0, dl = col->def ? pq_run(&def) : 0;
        if (rep.c.bad || def.c.bad || rl > 1 || dl > col->def) return PQ_INVALID;
        if (!rl) {
            if (*rows >= limit) return PQ_INVALID;
            if (col->list && !pq_offset(r, &dst->list, *count)) return PQ_ALLOC;
            ++*rows;
            *in_list = dl >= col->empty;
        } else if (!*rows || !*in_list || dl < col->empty || (p->v2 && i == 0)) return PQ_INVALID;
        if (dl != col->def) {
            if (col->list && dl < col->empty) continue; /* empty or null list */
            return PQ_UNSUPPORTED; /* scalar or list item is null */
        }
        ++*count;
        if (fixed_plain) continue; /* append the entire PLAIN value span after the level walk */
        PqSpan value;
        if (indexed) {
            uint64_t key = pq_run(&ids);
            if (ids.c.bad || key >= dv.count) return PQ_INVALID;
            value = pq_value(type, dv, (size_t)key);
        } else {
            value = pq_plain(&c, type);
            if (c.bad) return PQ_INVALID;
        }
        if (!pq_put_value(r, type, dst, value)) return PQ_ALLOC;
    }
    uint64_t written = *count - old_count;
    if (p->v2 && ((uint64_t)p->rows != *rows - before || (uint64_t)p->nulls != n - written)) return PQ_INVALID;
    if (!pq_run_end(&rep) || !pq_run_end(&def)) return PQ_INVALID;
    if (fixed_plain) {
        if (c.s.n != written * pq_width(type)) return PQ_INVALID;
        return pq_append(r, &dst->data, c.s.p, c.s.n) ? PQ_OK : PQ_ALLOC;
    }
    return (indexed ? pq_run_end(&ids) : !c.s.n) ? PQ_OK : PQ_INVALID;
}

static PqStatus pq_decode(PqReader *r, PqGroup g, size_t index) {
    PqCache *dst = &r->cache[index];
    if (dst->ready) return PQ_OK;
    const PqColumn *col = &r->col[index];
    PqCursor meta = {g.meta, false};
    for (size_t i = 0; i < index; ++i) pq_skip(&meta, PT_STRUCT, 0, false);
    PqChunk m;
    if (!pq_chunk(&meta, col, &m)) return PQ_INVALID;
    if (m.external || m.codec > 1 || m.cells > PQ_CELLS) return PQ_UNSUPPORTED;
    static const int types[] = {-1, 1, 2, 4, 5, 6};
    if (types[col->type] != m.type || (uint64_t)m.cells < g.rows) return PQ_INVALID;
    uint64_t start = (uint64_t)(m.dict >= 0 ? m.dict : m.data);
    PqSpan chunk;
    if (!pq_span((PqSpan){r->file.p, r->data_end}, start, (uint64_t)m.size, &chunk) ||
        (uint64_t)m.data - start > chunk.n) return PQ_INVALID;
    PqCursor c = {chunk, false};
    PqCache dict = {0};
    PqStatus result = PQ_INVALID;
    bool has_dict = false, has_data = false, in_list = false;
    uint64_t rows = 0, count = 0, cells = 0;
    if (col->type == PQ_BYTES && !pq_offset(r, &dst->str, 0)) return PQ_ALLOC;
    while (c.s.n) {
        uint64_t pos = start + chunk.n - c.s.n;
        PqPage p;
        if (!pq_page(&c, &p)) goto done;
        PqSpan body = pq_take(&c, (uint64_t)p.compressed);
        if (c.bad) goto done;
        if (p.kind == 1) continue; /* obsolete INDEX_PAGE, not data */
        if (p.n < 0 || p.enc < 0 || (p.dict && (has_dict || has_data || m.dict < 0 || (uint64_t)m.dict != pos)) ||
            (!p.dict && (pos < (uint64_t)m.data || (!has_data && pos != (uint64_t)m.data)))) goto done;
        if (p.raw > PQ_PAGE || p.compressed > PQ_PAGE || p.n > PQ_CELLS) { result = PQ_UNSUPPORTED; goto done; }
        if (!p.dict && (uint64_t)p.n > (uint64_t)m.cells - cells) goto done;
        if (p.dict && p.enc != 0 && p.enc != 2) { result = PQ_UNSUPPORTED; goto done; }
        PqSpan lev = body, input = body;
        size_t raw = (size_t)p.raw;
        if (p.v2) {
            if (p.rep < 0 || p.def < 0) goto done;
            uint64_t len = (uint64_t)p.rep + (uint64_t)p.def;
            if (len > raw || !pq_span(body, 0, len, &lev) || !pq_span(body, len, body.n - len, &input)) goto done;
            raw -= (size_t)len;
        }
        uint8_t *tmp = NULL;
        if (m.codec == 1 && (!p.v2 || p.compress_values)) {
            /* Empty V2 value sections may have no Snappy block at all. */
            if (input.n || raw) {
                tmp = malloc(raw ? raw : 1);
                if (!tmp) { result = PQ_ALLOC; goto done; }
                if (!pq_snappy(input, tmp, raw)) { free(tmp); goto done; }
                input = (PqSpan){tmp, raw};
            }
        } else if (input.n != raw) goto done;
        PqStatus s;
        if (p.dict) {
            s = pq_dictionary(r, col->type, input, (uint64_t)p.n, &dict);
            has_dict = true;
        } else {
            s = pq_data_page(r, col, &p, p.v2 ? lev : input, input, &dict, has_dict, dst,
                             g.rows, &rows, &count, &in_list);
            cells += (uint64_t)p.n;
            has_data = true;
        }
        free(tmp);
        if (s != PQ_OK) { result = s; goto done; }
    }
    if (rows != g.rows || cells != (uint64_t)m.cells || (m.dict >= 0 && !has_dict)) goto done;
    if (col->list && !pq_offset(r, &dst->list, count)) { result = PQ_ALLOC; goto done; }
    dst->ready = true;
    result = PQ_OK;
done:
    pq_cache_free(r, &dict);
    if (result != PQ_OK) pq_cache_free(r, dst);
    return result;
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
static PqStatus pq_arrow_field(PqFb f, PqColumn *col, bool leaf) {
    uint64_t id, dict, nullable;
    PqSpan name, kids;
    PqFb type;
    if (!pq_fb_vec(f, 0, 1, &name) || !pq_name_ok(name) ||
        !pq_fb_num(f, 1, 1, &nullable) || nullable > 1 || !pq_fb_num(f, 2, 1, &id) ||
        !pq_fb_child(f, 3, &type) || !pq_fb_ref(f, 4, &dict) || !pq_fb_vec(f, 5, 4, &kids)) return PQ_INVALID;
    if (dict) return PQ_UNSUPPORTED;
    if (!leaf) col->name = name;
    if (id == 12 || id == 21) { /* List / LargeList */
        if (leaf || kids.n != 4) return PQ_UNSUPPORTED;
        PqFb child;
        if (!pq_fb_member(f, kids, 0, &child)) return PQ_INVALID;
        col->list = id == 12 ? 4 : 8;
        return pq_arrow_field(child, col, true);
    }
    if (kids.n) return PQ_UNSUPPORTED;
    uint64_t width, is_signed;
    switch (id) {
        case 2: /* Int */
            if (!pq_fb_num(type, 0, 4, &width) || !pq_fb_num(type, 1, 1, &is_signed) || is_signed > 1) return PQ_INVALID;
            if (!is_signed || (width != 32 && width != 64)) return PQ_UNSUPPORTED;
            col->type = width == 32 ? PQ_I32 : PQ_I64;
            break;
        case 3: /* FloatingPoint */
            if (!pq_fb_num(type, 0, 2, &width)) return PQ_INVALID;
            if (width != 1 && width != 2) return PQ_UNSUPPORTED;
            col->type = width == 1 ? PQ_F32 : PQ_F64;
            break;
        case 4: case 5: case 19: case 20: /* Binary/Utf8 and Large variants */
            col->type = PQ_BYTES;
            col->depth = id < 19 ? 4 : 8; /* Arrow byte-offset width */
            break;
        default: return PQ_UNSUPPORTED;
    }
    return PQ_OK;
}
static PqStatus pq_arrow_schema(PqReader *r, PqFb schema) {
    uint64_t endian;
    PqSpan fields;
    if (!pq_fb_num(schema, 0, 2, &endian) || !pq_fb_vec(schema, 1, 4, &fields)) return PQ_INVALID;
    if (endian || fields.n / 4 > PQ_COLS) return PQ_UNSUPPORTED;
    r->cols = fields.n / 4;
    for (size_t i = 0; i < r->cols; ++i) {
        PqFb f;
        if (!pq_fb_member(schema, fields, i, &f)) return PQ_INVALID;
        PqStatus s = pq_arrow_field(f, &r->col[i], false);
        if (s != PQ_OK) return s;
    }
    return pq_names_unique(r) ? PQ_OK : PQ_INVALID;
}

typedef struct { PqSpan meta, body; size_t next, meta_size; PqFb header; uint64_t kind; } PqMessage;
/* Accept continuation-marker and legacy four-byte message framing. */
static PqStatus pq_arrow_message(PqSpan f, size_t at, PqMessage *m) {
    PqSpan prefix;
    if (!pq_span(f, at, 4, &prefix)) return PQ_INVALID;
    uint64_t len = pq_word(prefix.p, 4), start = at + 4;
    if (len == UINT32_MAX) {
        if (!pq_span(f, start, 4, &prefix)) return PQ_INVALID;
        len = pq_word(prefix.p, 4);
        start += 4;
    }
    *m = (PqMessage){.next = (size_t)start};
    if (!len) return PQ_OK;
    if (!pq_span(f, start, len, &m->meta)) return PQ_INVALID;
    if (len > PQ_PAGE) return PQ_UNSUPPORTED;
    PqFb msg;
    uint64_t version, body;
    if (!pq_fb_root(m->meta, &msg) ||
        !pq_fb_num(msg, 0, 2, &version) || !pq_fb_num(msg, 1, 1, &m->kind) || !m->kind ||
        !pq_fb_child(msg, 2, &m->header) || !pq_fb_num(msg, 3, 8, &body) ||
        body > INT64_MAX || !pq_span(f, start + len, body, &m->body)) return PQ_INVALID;
    if (version != 3 && version != 4) return PQ_UNSUPPORTED;
    m->meta_size = (size_t)(start + len - at);
    m->next = (size_t)(start + len + body);
    return PQ_OK;
}
static PqStatus pq_arrow_record(PqReader *r, PqMessage m) {
    if (m.kind != 3) return PQ_UNSUPPORTED;
    uint64_t rows, compress;
    PqSpan variadic;
    if (!pq_fb_num(m.header, 0, 8, &rows) || rows > INT64_MAX ||
        !pq_fb_ref(m.header, 3, &compress) || !pq_fb_vec(m.header, 4, 8, &variadic)) return PQ_INVALID;
    if (compress || variadic.n) return PQ_UNSUPPORTED;
    return pq_group(r, rows, m.meta, m.body);
}
static PqStatus pq_arrow_open(PqReader *r) {
    PqSpan f = r->file;
    PqMessage m;
    PqStatus s;
    if (f.n >= 6 && !memcmp(f.p, "ARROW1", 6)) {
        if (f.n < 18 || memcmp(f.p + f.n - 6, "ARROW1", 6)) return PQ_INVALID;
        uint64_t n = pq_word(f.p + f.n - 10, 4);
        if (!n || n > f.n - 18) return PQ_INVALID;
        if (n > PQ_PAGE) return PQ_UNSUPPORTED;
        f.n -= 10 + (size_t)n;
        PqFb footer, schema;
        PqSpan dict, blocks;
        uint64_t version;
        if (!pq_fb_root((PqSpan){f.p + f.n, (size_t)n}, &footer) ||
            !pq_fb_num(footer, 0, 2, &version) || !pq_fb_child(footer, 1, &schema) ||
            !pq_fb_vec(footer, 2, 24, &dict) || !pq_fb_vec(footer, 3, 24, &blocks)) return PQ_INVALID;
        if ((version != 3 && version != 4) || dict.n || blocks.n / 24 > PQ_GROUPS) return PQ_UNSUPPORTED;
        if ((s = pq_arrow_schema(r, schema)) != PQ_OK) return s;
        size_t end = 8;
        for (size_t i = 0; i < blocks.n; i += 24) {
            const uint8_t *b = blocks.p + i;
            uint64_t start = pq_word(b, 8);
            if (start < end || start > f.n) return PQ_INVALID;
            if ((s = pq_arrow_message(f, (size_t)start, &m)) != PQ_OK) return s;
            if (!m.kind || m.meta_size != pq_word(b + 8, 4) || m.body.n != pq_word(b + 16, 8)) return PQ_INVALID;
            if ((s = pq_arrow_record(r, m)) != PQ_OK) return s;
            end = m.next;
        }
    } else {
        if ((s = pq_arrow_message(f, 0, &m)) != PQ_OK) return s;
        if (m.kind != 1 || m.body.n) return PQ_INVALID;
        if ((s = pq_arrow_schema(r, m.header)) != PQ_OK) return s;
        size_t at = m.next;
        while (at < f.n) {
            if ((s = pq_arrow_message(f, at, &m)) != PQ_OK) return s;
            if (!m.kind) return m.next == f.n ? PQ_OK : PQ_INVALID;
            if ((s = pq_arrow_record(r, m)) != PQ_OK) return s;
            at = m.next;
        }
    }
    return PQ_OK;
}

typedef struct { PqCursor nodes, bufs; PqSpan body; uint64_t end; } PqArrow;
static bool pq_arrow_buf(PqArrow *a, PqSpan *out) {
    uint64_t off = pq_get(&a->bufs, 8), len = pq_get(&a->bufs, 8);
    if (a->bufs.bad || off < a->end || !pq_span(a->body, off, len, out)) return false;
    a->end = off + len;
    return true;
}
static bool pq_arrow_node(PqArrow *a, uint64_t *n, uint64_t *nulls, PqSpan *valid) {
    *n = pq_get(&a->nodes, 8);
    *nulls = pq_get(&a->nodes, 8);
    if (a->nodes.bad || *n > PQ_CELLS || *nulls > *n || !pq_arrow_buf(a, valid)) return false;
    return (!*nulls && !valid->n) || valid->n >= (*n + 7) / 8;
}
static bool pq_arrow_offsets(PqSpan data, uint64_t count, unsigned w, uint64_t max) {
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
    PqFb message, batch;
    PqSpan nodes, bufs;
    if (!pq_fb_root(g.meta, &message) || !pq_fb_child(message, 2, &batch) ||
        !pq_fb_vec(batch, 1, 16, &nodes) || !pq_fb_vec(batch, 2, 16, &bufs)) return PQ_INVALID;
    PqArrow a = {{nodes, false}, {bufs, false}, g.body, 0};
    for (size_t i = 0; i < r->cols; ++i) {
        const PqColumn *col = &r->col[i];
        PqView v = {.lw = col->list, .sw = col->depth};
        uint64_t n, nulls, nl = 0;
        PqSpan valid, list_valid = {0};
        if (v.lw) {
            if (!pq_arrow_node(&a, &n, &nl, &list_valid) || n != g.rows || !pq_arrow_buf(&a, &v.list)) return PQ_INVALID;
        }
        if (!pq_arrow_node(&a, &n, &nulls, &valid)) return PQ_INVALID;
        if (v.lw) {
            if (!pq_arrow_offsets(v.list, g.rows, v.lw, n) ||
                !pq_arrow_nulls(list_valid, g.rows, nl, v.list, v.lw, &v.nulls)) return PQ_INVALID;
        } else if (n != g.rows) return PQ_INVALID;
        if (col->type == PQ_BYTES && !pq_arrow_buf(&a, &v.str)) return PQ_INVALID;
        if (!pq_arrow_buf(&a, &v.data)) return PQ_INVALID;
        if (col->type == PQ_BYTES) {
            if (!pq_arrow_offsets(v.str, n, v.sw, v.data.n)) return PQ_INVALID;
        } else if (n * pq_width(col->type) > v.data.n) return PQ_INVALID;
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
static bool pq_projection(PqReader *r, char *text, PqProject *p) {
    uint64_t col;
    char *idx = pq_token(&text), *mode = pq_token(&text);
    if (!mode || !rt_parse_u64(idx, &col) || col >= r->cols) return false;
    const PqColumn *c = &r->col[col];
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
    if (text || c->type == PQ_BAD) return false;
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
static bool pq_emit_dense(PqType t, PqView v, const PqProject *p, size_t start, size_t n, float *out, size_t stride) {
    unsigned w = pq_width(t);
    const uint8_t *src = v.data.p + start * w;
    for (size_t i = 0; i < n; ++i) {
        uint64_t bits = pq_word(src + i * w, w);
        if (p->mode == PP_DENSE && t == PQ_F32) {
            uint32_t b = (uint32_t)bits;
            memcpy(out + i * stride, &b, 4);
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
static size_t pq_list_at(PqView v, size_t i) {
    return v.lw ? (size_t)pq_word(v.list.p + i * v.lw, v.lw) : i;
}
static PqStatus pq_emit(PqOutputs *o, PqType t, PqView v, const PqProject *p,
                        size_t start, size_t n, uint64_t *val, size_t *count, uint64_t *off) {
    unsigned w = pq_width(t);
    if (p->mode == PP_RAW) {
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
    size_t first = pq_list_at(v, start), last = pq_list_at(v, start + n);
    if (first > last || last > v.count) return PQ_INVALID;
    *count = last - first;
    uint64_t *values = pq_tensor(o, DT_I64, *count, val);
    int64_t *offsets = pq_tensor(o, DT_I64, n + 1, off);
    if (!values || !offsets) return PQ_ALLOC;
    for (size_t i = 0; i <= n; ++i) offsets[i] = (int64_t)(pq_list_at(v, start + i) - first);
    if (p->mode == PP_IDS && t == PQ_I64) {
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
        if (*count) memcpy(values, v.data.p + first * 8, *count * 8);
#else
        for (size_t i = first; i < last; ++i) values[i - first] = pq_word(v.data.p + i * 8, 8);
#endif
    } else for (size_t i = first; i < last; ++i) {
        PqSpan x = pq_value(t, v, i);
        uint64_t result;
        if (t == PQ_BYTES) result = fp_bucket(fp_hash_bytes(p->alg, x.p, x.n, p->seed), p->buckets);
        else {
            int64_t id = pq_signed(pq_word(x.p, w), w);
            if (p->mode == PP_HASH) result = fp_bucket(fp_hash_id(p->alg, (uint64_t)id, p->seed), p->buckets);
            else if (p->mode == PP_MOD) {
                int64_t rem = id % (int64_t)p->buckets;
                result = (uint64_t)(rem < 0 ? rem + (int64_t)p->buckets : rem);
            } else result = (uint64_t)id;
        }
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
static PqStatus pq_open_path(PqReader *r, bool arrow, const char *path) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return PQ_IO;
    struct stat sb;
    if (fstat(fd, &sb) || !S_ISREG(sb.st_mode) || sb.st_size <= 0 || (uintmax_t)sb.st_size > PTRDIFF_MAX) {
        close(fd);
        return PQ_INVALID;
    }
    size_t n = (size_t)sb.st_size;
    void *map = mmap(NULL, n, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (map == MAP_FAILED) return PQ_IO;
    r->file = (PqSpan){map, n};
    r->arrow = arrow;
    r->cached = SIZE_MAX;
    PqStatus s = arrow ? pq_arrow_open(r) : pq_footer(r);
    if (s != PQ_OK) pq_destroy(r);
    return s;
}
static void pq_error(int fd, uint64_t req, PqStatus s, bool arrow, bool opening) {
    const char *code = s == PQ_UNSUPPORTED ? "ERR_UNSUPPORTED" : s == PQ_IO ? "ERR_IO" :
                       s == PQ_ALLOC ? "ERR_ALLOC" : "ERR_INVALID_ARG";
    const char *msg = s == PQ_IO ? "cannot open or mmap columnar input" :
                      s == PQ_ALLOC ? "columnar reader allocation or memory limit" :
                      s == PQ_UNSUPPORTED ? (arrow ? "unsupported Arrow IPC schema, compression, version, null value or size" :
                                             "unsupported Parquet schema, codec (only UNCOMPRESSED and SNAPPY), encoding, null value or size") :
                      opening ? "invalid columnar file metadata" : "invalid column data, selected value or batch range";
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
    if (row == r->rows) { send_ok(fd, req, "0 0 0"); return; }
    size_t lo = 0, hi = r->ngroups;
    while (lo < hi) {
        size_t mid = lo + (hi - lo) / 2;
        PqGroup b = r->groups[mid];
        if (b.row + b.rows <= row) lo = mid + 1; else hi = mid;
    }
    PqGroup g = r->groups[lo];
    size_t begin = (size_t)(row - g.row), n = (size_t)(g.rows - begin);
    if (n > want) n = (size_t)want;
    PqOutputs outputs = {.st = st};
    PqStatus s = PQ_OK;
    if (lo != r->cached) {
        if (r->arrow) { if ((s = pq_arrow_views(r, g)) != PQ_OK) goto error; }
        else pq_clear(r);
        r->cached = lo;
    }
    size_t d = 0;
    for (size_t i = 0; i < nproj; ++i) {
        size_t index = proj[i].col;
        if (r->arrow) {
            if (r->views[index].nulls) { s = PQ_UNSUPPORTED; goto error; }
        } else if ((s = pq_decode(r, g, index)) != PQ_OK) goto error;
        d += pq_dense_mode(proj[i].mode);
    }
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
        PqView v = r->arrow ? r->views[index] : pq_view(t, &r->cache[index]);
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

static bool pq_dispatch(RtState *st, int fd, uint64_t req, const char *verb, char *rest) {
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
        for (size_t i = 0; i < PQ_OPEN_MAX; ++i) if (!pq_readers[i].id) {
            PqStatus s = pq_open_path(&pq_readers[i], arrow, path);
            if (s != PQ_OK) pq_error(fd, req, s, arrow, true);
            else { pq_readers[i].id = pq_next_id++; send_ok_u64(fd, req, pq_readers[i].id); }
            return true;
        }
        send_err(fd, req, 0, "ERR_ALLOC", "too many open columnar readers");
        return true;
    }
    uint64_t id;
    if (!rt_parse_u64(tokens[0], &id) || !id) goto args;
    for (size_t i = 0; i < PQ_OPEN_MAX; ++i) {
        PqReader *r = &pq_readers[i];
        if (r->id != id || r->arrow != arrow) continue;
        if (close_p) { pq_destroy(r); send_ok(fd, req, NULL); }
        else if (schema) pq_schema_reply(fd, req, r);
        else {
            uint64_t row, want;
            PqProject proj[PQ_COLS];
            if (!rt_parse_u64(tokens[1], &row) || row > r->rows || !rt_parse_u64(tokens[2], &want) || !want || want > PQ_BATCH) goto args;
            for (int j = 3; j < n; ++j)
                if (!pq_projection(r, tokens[j], &proj[j - 3])) goto args;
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
