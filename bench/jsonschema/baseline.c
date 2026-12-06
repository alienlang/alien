/* C comparator for bench/jsonschema: JSON parser, JSON Schema subset validator compiled to a node tree (POSIX ERE
 * patterns), RFC 6902 diff/apply and the ten benchmark queries as native code. libc only; every allocation comes from
 * one arena that is freed before exit, so AddressSanitizer, LeakSanitizer and UBSan builds run clean.
 * Usage: baseline <verify|validate|patch|query> <fixture-dir> */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <regex.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#include "../exp_xlang/sha256_c.h"
#pragma GCC diagnostic pop

static void fail(const char *m) { fprintf(stderr, "baseline.c: %s\n", m); exit(EXIT_FAILURE); }

/* ---------------------------------------------------------------------------------------------- arena */
typedef struct Block { struct Block *next; size_t used, cap; unsigned char data[]; } Block;
static Block *arena;
static void *alloc(size_t n) {
    n = (n + 15) & ~(size_t)15;
    if (!arena || arena->used + n > arena->cap) {
        size_t cap = n > (1u << 20) ? n : (1u << 20);
        Block *b = malloc(sizeof(Block) + cap);
        if (!b) fail("out of memory");
        b->next = arena; b->used = 0; b->cap = cap; arena = b;
    }
    void *p = arena->data + arena->used;
    arena->used += n;
    return p;
}
static void arena_free(void) { while (arena) { Block *n = arena->next; free(arena); arena = n; } }

/* ---------------------------------------------------------------------------------------------- values */
enum { JN, JB, JD, JS, JA, JO };
typedef struct J J;
struct J { int t; bool b; double d; char *s; size_t len; J **v; char **k; size_t n, cap; };

static J *mk(int t) { J *j = alloc(sizeof *j); memset(j, 0, sizeof *j); j->t = t; return j; }
static J *mk_num(double d) { J *j = mk(JD); j->d = d; return j; }
static J *mk_bool(bool b) { J *j = mk(JB); j->b = b; return j; }
static void push(J *c, char *key, J *v) {
    if (c->n == c->cap) {
        size_t cap = c->cap ? c->cap * 2 : 4;
        J **nv = alloc(cap * sizeof *nv);
        if (c->n) memcpy(nv, c->v, c->n * sizeof *nv);
        c->v = nv;
        if (c->t == JO) {
            char **nk = alloc(cap * sizeof *nk);
            if (c->n) memcpy(nk, c->k, c->n * sizeof *nk);
            c->k = nk;
        }
        c->cap = cap;
    }
    if (c->t == JO) c->k[c->n] = key;
    c->v[c->n++] = v;
}
static long find(const J *o, const char *key) {
    if (!o || o->t != JO) return -1;
    for (size_t i = 0; i < o->n; i++) if (!strcmp(o->k[i], key)) return (long)i;
    return -1;
}
static J *get(const J *o, const char *key) { long i = find(o, key); return i < 0 ? NULL : o->v[i]; }

/* ---------------------------------------------------------------------------------------------- parser */
typedef struct { const char *p, *end; } P;
static void ws(P *s) { while (s->p < s->end && (*s->p == ' ' || *s->p == '\t' || *s->p == '\n' || *s->p == '\r')) s->p++; }
static void put_utf8(char *out, size_t *n, unsigned cp) {
    if (cp < 0x80) out[(*n)++] = (char)cp;
    else if (cp < 0x800) { out[(*n)++] = (char)(0xc0 | (cp >> 6)); out[(*n)++] = (char)(0x80 | (cp & 63)); }
    else if (cp < 0x10000) { out[(*n)++] = (char)(0xe0 | (cp >> 12)); out[(*n)++] = (char)(0x80 | ((cp >> 6) & 63)); out[(*n)++] = (char)(0x80 | (cp & 63)); }
    else { out[(*n)++] = (char)(0xf0 | (cp >> 18)); out[(*n)++] = (char)(0x80 | ((cp >> 12) & 63)); out[(*n)++] = (char)(0x80 | ((cp >> 6) & 63)); out[(*n)++] = (char)(0x80 | (cp & 63)); }
}
static unsigned hex4(P *s) {
    unsigned v = 0;
    for (int i = 0; i < 4; i++) {
        if (s->p >= s->end) fail("bad escape");
        char c = *s->p++;
        v = v * 16 + (unsigned)(c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : (fail("bad hex"), 0));
    }
    return v;
}
static char *pstr(P *s, size_t *len) {
    if (*s->p != '"') fail("expected string");
    s->p++;
    const char *q = s->p;
    while (q < s->end && *q != '"') q += (*q == '\\') ? 2 : 1;
    char *out = alloc((size_t)(q - s->p) + 1);
    size_t n = 0;
    while (s->p < s->end && *s->p != '"') {
        char c = *s->p++;
        if (c != '\\') { out[n++] = c; continue; }
        c = *s->p++;
        switch (c) {
            case 'n': out[n++] = '\n'; break;
            case 't': out[n++] = '\t'; break;
            case 'r': out[n++] = '\r'; break;
            case 'b': out[n++] = '\b'; break;
            case 'f': out[n++] = '\f'; break;
            case 'u': {
                unsigned cp = hex4(s);
                if (cp >= 0xd800 && cp < 0xdc00 && s->p + 1 < s->end && s->p[0] == '\\' && s->p[1] == 'u') {
                    s->p += 2;
                    cp = 0x10000 + ((cp - 0xd800) << 10) + (hex4(s) - 0xdc00);
                }
                put_utf8(out, &n, cp);
                break;
            }
            default: out[n++] = c;
        }
    }
    if (s->p >= s->end) fail("unterminated string");
    s->p++;
    out[n] = 0;
    *len = n;
    return out;
}
static J *pval(P *s, int depth) {
    if (depth > 128) fail("nesting");
    ws(s);
    if (s->p >= s->end) fail("unexpected end");
    char c = *s->p;
    if (c == '{' || c == '[') {
        J *j = mk(c == '{' ? JO : JA);
        s->p++;
        ws(s);
        if (*s->p == (c == '{' ? '}' : ']')) { s->p++; return j; }
        for (;;) {
            char *key = NULL;
            ws(s);
            if (c == '{') {
                size_t kl;
                key = pstr(s, &kl);
                ws(s);
                if (*s->p++ != ':') fail("expected colon");
            }
            push(j, key, pval(s, depth + 1));
            ws(s);
            if (*s->p == ',') { s->p++; continue; }
            if (*s->p == (c == '{' ? '}' : ']')) { s->p++; return j; }
            fail("expected , or close");
        }
    }
    if (c == '"') { J *j = mk(JS); j->s = pstr(s, &j->len); return j; }
    if (!strncmp(s->p, "true", 4)) { s->p += 4; return mk_bool(true); }
    if (!strncmp(s->p, "false", 5)) { s->p += 5; return mk_bool(false); }
    if (!strncmp(s->p, "null", 4)) { s->p += 4; return mk(JN); }
    char *e;
    double d = strtod(s->p, &e);
    if (e == s->p) fail("bad value");
    s->p = e;
    return mk_num(d);
}
static J *parse(const char *p, size_t n) { P s = {p, p + n}; return pval(&s, 0); }

/* ---------------------------------------------------------------------------------------------- equality */
static bool same(const J *a, const J *b) {
    if (a->t != b->t) return false;
    switch (a->t) {
        case JN: return true;
        case JB: return a->b == b->b;
        case JD: return a->d == b->d;
        case JS: return a->len == b->len && !memcmp(a->s, b->s, a->len);
        case JA:
            if (a->n != b->n) return false;
            for (size_t i = 0; i < a->n; i++) if (!same(a->v[i], b->v[i])) return false;
            return true;
        default:
            if (a->n != b->n) return false;
            for (size_t i = 0; i < a->n; i++) { J *w = get(b, a->k[i]); if (!w || !same(a->v[i], w)) return false; }
            return true;
    }
}
static size_t codepoints(const J *s) { size_t n = 0; for (size_t i = 0; i < s->len; i++) n += ((unsigned char)s->s[i] & 0xc0) != 0x80; return n; }

/* ---------------------------------------------------------------------------------------------- schema */
enum { T_NULL = 1, T_BOOL = 2, T_INT = 4, T_NUM = 8, T_STR = 16, T_ARR = 32, T_OBJ = 64 };
typedef struct S S;
struct S {
    int kind; /* 0 false, 1 true, 2 object */
    int types; J *en; J *cn;
    bool hmin, hmax, hxmin, hxmax, hmul; double min, max, xmin, xmax, mul;
    long minlen, maxlen, minit, maxit; bool uniq; bool hpat; regex_t pat;
    S *items; J *req;
    size_t np; char **pn; S **ps; S *addl; bool haddl;
    size_t nall, nany, none; S **all, **any, **one; S *not_;
    const char *ref; S *refto;
};
static J *root_schema;
static S **regexes[64];
static size_t nregex;
static S *compile(const J *s);
static S *resolve(const char *ref) {
    const J *node = root_schema;
    char buf[256];
    const char *p = ref + 1;
    while (*p == '/') {
        p++;
        size_t n = strcspn(p, "/");
        if (n >= sizeof buf) fail("ref token too long");
        memcpy(buf, p, n);
        buf[n] = 0;
        node = get(node, buf);
        if (!node) fail("unresolvable $ref");
        p += n;
    }
    return compile(node);
}
static int type_bit(const char *t) {
    return !strcmp(t, "null") ? T_NULL : !strcmp(t, "boolean") ? T_BOOL : !strcmp(t, "integer") ? T_INT : !strcmp(t, "number") ? T_NUM
         : !strcmp(t, "string") ? T_STR : !strcmp(t, "array") ? T_ARR : T_OBJ;
}
static S **sublist(const J *a, size_t *n) {
    S **out = alloc(a->n * sizeof *out);
    for (size_t i = 0; i < a->n; i++) out[i] = compile(a->v[i]);
    *n = a->n;
    return out;
}
static S *compile(const J *s) {
    S *c = alloc(sizeof *c);
    memset(c, 0, sizeof *c);
    if (s->t == JB) { c->kind = s->b ? 1 : 0; return c; }
    c->kind = 2;
    c->minlen = c->minit = -1; c->maxlen = c->maxit = -1;
    J *v;
    if ((v = get(s, "$ref"))) c->ref = v->s;
    if ((v = get(s, "type"))) {
        if (v->t == JS) c->types = type_bit(v->s);
        else for (size_t i = 0; i < v->n; i++) c->types |= type_bit(v->v[i]->s);
    }
    c->en = get(s, "enum");
    c->cn = get(s, "const");
    if ((v = get(s, "minimum"))) { c->hmin = true; c->min = v->d; }
    if ((v = get(s, "maximum"))) { c->hmax = true; c->max = v->d; }
    if ((v = get(s, "exclusiveMinimum"))) { c->hxmin = true; c->xmin = v->d; }
    if ((v = get(s, "exclusiveMaximum"))) { c->hxmax = true; c->xmax = v->d; }
    if ((v = get(s, "multipleOf"))) { c->hmul = true; c->mul = v->d; }
    if ((v = get(s, "minLength"))) c->minlen = (long)v->d;
    if ((v = get(s, "maxLength"))) c->maxlen = (long)v->d;
    if ((v = get(s, "minItems"))) c->minit = (long)v->d;
    if ((v = get(s, "maxItems"))) c->maxit = (long)v->d;
    if ((v = get(s, "uniqueItems"))) c->uniq = v->b;
    if ((v = get(s, "pattern"))) {
        if (regcomp(&c->pat, v->s, REG_EXTENDED | REG_NOSUB)) fail("bad pattern");
        c->hpat = true;
        if (nregex < 64) regexes[nregex++] = (S **)c;
    }
    if ((v = get(s, "items"))) c->items = compile(v);
    c->req = get(s, "required");
    if ((v = get(s, "properties"))) {
        c->np = v->n;
        c->pn = v->k;
        c->ps = alloc(v->n * sizeof *c->ps);
        for (size_t i = 0; i < v->n; i++) c->ps[i] = compile(v->v[i]);
    }
    if ((v = get(s, "additionalProperties"))) { c->haddl = true; c->addl = compile(v); }
    if ((v = get(s, "allOf"))) c->all = sublist(v, &c->nall);
    if ((v = get(s, "anyOf"))) c->any = sublist(v, &c->nany);
    if ((v = get(s, "oneOf"))) c->one = sublist(v, &c->none);
    if ((v = get(s, "not"))) c->not_ = compile(v);
    return c;
}
static bool valid(S *c, const J *x) {
    if (c->kind != 2) return c->kind == 1;
    if (c->ref) { if (!c->refto) c->refto = resolve(c->ref); if (!valid(c->refto, x)) return false; }
    if (c->types) {
        int t = x->t == JN ? T_NULL : x->t == JB ? T_BOOL : x->t == JS ? T_STR : x->t == JA ? T_ARR : x->t == JO ? T_OBJ : 0;
        bool ok = t ? (c->types & t) != 0 : ((c->types & T_NUM) || ((c->types & T_INT) && x->d == floor(x->d)));
        if (!ok) return false;
    }
    if (c->en) { bool hit = false; for (size_t i = 0; i < c->en->n && !hit; i++) hit = same(x, c->en->v[i]); if (!hit) return false; }
    if (c->cn && !same(x, c->cn)) return false;
    if (x->t == JD) {
        if (c->hmin && !(x->d >= c->min)) return false;
        if (c->hmax && !(x->d <= c->max)) return false;
        if (c->hxmin && !(x->d > c->xmin)) return false;
        if (c->hxmax && !(x->d < c->xmax)) return false;
        if (c->hmul) { double q = x->d / c->mul; if (q != floor(q)) return false; }
    } else if (x->t == JS) {
        if (c->minlen >= 0 || c->maxlen >= 0) {
            long n = (long)codepoints(x);
            if ((c->minlen >= 0 && n < c->minlen) || (c->maxlen >= 0 && n > c->maxlen)) return false;
        }
        if (c->hpat && regexec(&c->pat, x->s, 0, NULL, 0)) return false;
    } else if (x->t == JA) {
        if (c->minit >= 0 && (long)x->n < c->minit) return false;
        if (c->maxit >= 0 && (long)x->n > c->maxit) return false;
        if (c->uniq) for (size_t i = 0; i < x->n; i++) for (size_t j = i + 1; j < x->n; j++) if (same(x->v[i], x->v[j])) return false;
        if (c->items) for (size_t i = 0; i < x->n; i++) if (!valid(c->items, x->v[i])) return false;
    } else if (x->t == JO) {
        if (c->req) for (size_t i = 0; i < c->req->n; i++) if (find(x, c->req->v[i]->s) < 0) return false;
        if (c->np || c->haddl) {
            for (size_t i = 0; i < x->n; i++) {
                size_t j = 0;
                while (j < c->np && strcmp(c->pn[j], x->k[i])) j++;
                if (j < c->np) { if (!valid(c->ps[j], x->v[i])) return false; }
                else if (c->haddl && !valid(c->addl, x->v[i])) return false;
            }
        }
    }
    for (size_t i = 0; i < c->nall; i++) if (!valid(c->all[i], x)) return false;
    if (c->nany) { bool hit = false; for (size_t i = 0; i < c->nany && !hit; i++) hit = valid(c->any[i], x); if (!hit) return false; }
    if (c->none) { size_t n = 0; for (size_t i = 0; i < c->none; i++) n += valid(c->one[i], x); if (n != 1) return false; }
    if (c->not_ && valid(c->not_, x)) return false;
    return true;
}

/* ---------------------------------------------------------------------------------------------- patch */
typedef struct { int op; char *path; J *value; } Op; /* op: 0 add, 1 remove, 2 replace */
typedef struct { Op *v; size_t n, cap; } Ops;
static void op_push(Ops *o, int op, char *path, J *value) {
    if (o->n == o->cap) { size_t cap = o->cap ? o->cap * 2 : 16; Op *nv = alloc(cap * sizeof *nv); if (o->n) memcpy(nv, o->v, o->n * sizeof *nv); o->v = nv; o->cap = cap; }
    o->v[o->n++] = (Op){op, path, value};
}
static char *join(const char *path, const char *tok) {
    size_t a = strlen(path), extra = 0;
    for (const char *t = tok; *t; t++) extra += (*t == '~' || *t == '/');
    char *out = alloc(a + strlen(tok) + extra + 2), *w = out;
    memcpy(w, path, a); w += a; *w++ = '/';
    for (const char *t = tok; *t; t++) {
        if (*t == '~') { *w++ = '~'; *w++ = '0'; } else if (*t == '/') { *w++ = '~'; *w++ = '1'; } else *w++ = *t;
    }
    *w = 0;
    return out;
}
static char *join_index(const char *path, size_t i) { char buf[32]; snprintf(buf, sizeof buf, "%zu", i); return join(path, buf); }
static void diff(const J *a, const J *b, const char *path, Ops *ops) {
    if (a->t == JO && b->t == JO) {
        for (size_t i = 0; i < a->n; i++) if (find(b, a->k[i]) < 0) op_push(ops, 1, join(path, a->k[i]), NULL);
        for (size_t i = 0; i < b->n; i++) {
            J *av = get(a, b->k[i]);
            if (!av) op_push(ops, 0, join(path, b->k[i]), b->v[i]);
            else diff(av, b->v[i], join(path, b->k[i]), ops);
        }
    } else if (a->t == JA && b->t == JA) {
        size_t n = a->n < b->n ? a->n : b->n;
        for (size_t i = 0; i < n; i++) diff(a->v[i], b->v[i], join_index(path, i), ops);
        for (size_t i = n; i < b->n; i++) op_push(ops, 0, join_index(path, i), b->v[i]);
        for (size_t i = a->n; i > n; i--) op_push(ops, 1, join_index(path, i - 1), NULL);
    } else if (!same(a, b)) {
        op_push(ops, 2, (char *)path, (J *)b);
    }
}
static J *deep_copy(const J *x) {
    J *j = mk(x->t);
    j->b = x->b; j->d = x->d; j->s = x->s; j->len = x->len;
    if (x->t == JA || x->t == JO) for (size_t i = 0; i < x->n; i++) push(j, x->t == JO ? x->k[i] : NULL, deep_copy(x->v[i]));
    return j;
}
static char *next_tok(const char **p) {
    const char *s = *p + 1;
    size_t n = strcspn(s, "/");
    char *out = alloc(n + 1), *w = out;
    for (size_t i = 0; i < n; i++) {
        if (s[i] == '~' && i + 1 < n) { *w++ = s[i + 1] == '1' ? '/' : '~'; i++; } else *w++ = s[i];
    }
    *w = 0;
    *p = s + n;
    return out;
}
static J *apply(const J *doc, const Ops *ops) {
    J *root = deep_copy(doc);
    for (size_t k = 0; k < ops->n; k++) {
        const Op *o = &ops->v[k];
        if (!*o->path) { root = deep_copy(o->value); continue; }
        const char *p = o->path;
        J *parent = root;
        char *tok = next_tok(&p);
        while (*p) {
            parent = parent->t == JA ? parent->v[atol(tok)] : get(parent, tok);
            if (!parent) fail("missing path");
            tok = next_tok(&p);
        }
        if (parent->t == JO) {
            long i = find(parent, tok);
            if (o->op == 1) { if (i < 0) fail("remove missing"); memmove(parent->v + i, parent->v + i + 1, (parent->n - (size_t)i - 1) * sizeof *parent->v);
                              memmove(parent->k + i, parent->k + i + 1, (parent->n - (size_t)i - 1) * sizeof *parent->k); parent->n--; }
            else if (i >= 0) parent->v[i] = deep_copy(o->value);
            else push(parent, tok, deep_copy(o->value));
        } else {
            size_t i = strcmp(tok, "-") ? (size_t)atol(tok) : parent->n;
            if (o->op == 0) {
                push(parent, NULL, NULL);
                memmove(parent->v + i + 1, parent->v + i, (parent->n - 1 - i) * sizeof *parent->v);
                parent->v[i] = deep_copy(o->value);
            } else if (o->op == 1) {
                memmove(parent->v + i, parent->v + i + 1, (parent->n - i - 1) * sizeof *parent->v);
                parent->n--;
            } else parent->v[i] = deep_copy(o->value);
        }
    }
    return root;
}

/* ---------------------------------------------------------------------------------------------- queries */
static J *field(const J *x, const char *k) { return x && x->t == JO ? get(x, k) : NULL; }
static bool is_num(const J *x) { return x && x->t == JD; }
static J *nul(void) { return mk(JN); }
static J *orn(J *x) { return x ? x : nul(); }
static int by_price(const void *a, const void *b) {
    const J *x = *(J *const *)a, *y = *(J *const *)b;
    double p = field(x, "price")->d, q = field(y, "price")->d;
    return p < q ? -1 : p > q ? 1 : 0;
}
static J *query(const J *d, int i) {
    J *items = field(d, "items");
    size_t n = items && items->t == JA ? items->n : 0;
    switch (i) {
        case 0: {
            if (!items || items->t != JA) return nul();
            J *out = mk(JA);
            for (size_t k = 0; k < n; k++) { J *q = field(items->v[k], "qty"), *s = field(items->v[k], "sku"); if (is_num(q) && q->d > 2 && s && s->t != JN) push(out, NULL, s); }
            return out;
        }
        case 1: { double s = 0; for (size_t k = 0; k < n; k++) { J *q = field(items->v[k], "qty"); if (q && q->t != JN) s += q->d; } return mk_num(s); }
        case 2: return orn(field(field(d, "customer"), "email"));
        case 3: { J *m = NULL; for (size_t k = 0; k < n; k++) { J *p = field(items->v[k], "price"); if (is_num(p) && (!m || p->d > m->d)) m = p; } return orn(m); }
        case 4: return mk_num((double)n);
        case 5: {
            if (!n) return nul();
            J **s = alloc(n * sizeof *s);
            memcpy(s, items->v, n * sizeof *s);
            for (size_t a = 1; a < n; a++) { J *t = s[a]; size_t b = a; while (b > 0 && by_price(&s[b - 1], &t) > 0) { s[b] = s[b - 1]; b--; } s[b] = t; }
            return orn(field(s[0], "sku"));
        }
        case 6: {
            J *o = mk(JO);
            push(o, "id", orn(field(d, "id")));
            push(o, "n", mk_num((double)n));
            push(o, "vip", orn(field(field(d, "customer"), "vip")));
            return o;
        }
        case 7: { double c = 0; for (size_t k = 0; k < n; k++) { J *p = field(items->v[k], "price"), *q = field(items->v[k], "qty"); if (is_num(p) && p->d >= 10 && is_num(q) && q->d < 5) c++; } return mk_num(c); }
        case 8: {
            J *t = field(d, "tags");
            if (t && t->t == JA) for (size_t k = 0; k < t->n; k++) if (t->v[k]->t == JS && !strcmp(t->v[k]->s, "gift")) return mk_bool(true);
            return mk_bool(false);
        }
        default: {
            J *st = field(d, "status"), *t = field(d, "total");
            if (!st || st->t != JS || strcmp(st->s, "paid")) return mk_bool(false);
            return is_num(t) ? mk_bool(t->d > 100) : nul();
        }
    }
}

/* ---------------------------------------------------------------------------------------------- canonical output */
typedef struct { char *p; size_t n, cap; } Buf;
static void bput(Buf *b, const char *s, size_t n) {
    if (b->n + n > b->cap) {
        size_t cap = b->cap ? b->cap * 2 : 1 << 16;
        while (cap < b->n + n) cap *= 2;
        char *np = alloc(cap);
        if (b->n) memcpy(np, b->p, b->n);
        b->p = np; b->cap = cap;
    }
    memcpy(b->p + b->n, s, n);
    b->n += n;
}
static void bstr(Buf *b, const char *s) { bput(b, s, strlen(s)); }
static void quote(Buf *b, const char *s, size_t n) {
    bput(b, "\"", 1);
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)s[i];
        char tmp[8];
        if (c == '"') bstr(b, "\\\"");
        else if (c == '\\') bstr(b, "\\\\");
        else if (c == '\n') bstr(b, "\\n");
        else if (c == '\r') bstr(b, "\\r");
        else if (c == '\t') bstr(b, "\\t");
        else if (c == '\b') bstr(b, "\\b");
        else if (c == '\f') bstr(b, "\\f");
        else if (c < 0x20) { snprintf(tmp, sizeof tmp, "\\u%04x", c); bstr(b, tmp); }
        else bput(b, (const char *)&s[i], 1);
    }
    bput(b, "\"", 1);
}
static void number(Buf *b, double d) {
    char tmp[40];
    if (d == floor(d) && fabs(d) < 9e15) { snprintf(tmp, sizeof tmp, "%lld", (long long)d); bstr(b, tmp); return; }
    for (int p = 1; p <= 17; p++) { snprintf(tmp, sizeof tmp, "%.*g", p, d); if (strtod(tmp, NULL) == d) break; }
    bstr(b, tmp);
}
static int key_cmp(const void *a, const void *b) { return strcmp(**(char *const *const *)a, **(char *const *const *)b); }
static void canon(const J *x, Buf *b) {
    switch (x->t) {
        case JN: bstr(b, "null"); break;
        case JB: bstr(b, x->b ? "true" : "false"); break;
        case JD: number(b, x->d); break;
        case JS: quote(b, x->s, x->len); break;
        case JA:
            bput(b, "[", 1);
            for (size_t i = 0; i < x->n; i++) { if (i) bput(b, ",", 1); canon(x->v[i], b); }
            bput(b, "]", 1);
            break;
        default: {
            char ***idx = alloc((x->n ? x->n : 1) * sizeof *idx);
            for (size_t i = 0; i < x->n; i++) idx[i] = &x->k[i];
            qsort(idx, x->n, sizeof *idx, key_cmp);
            bput(b, "{", 1);
            for (size_t i = 0; i < x->n; i++) {
                if (i) bput(b, ",", 1);
                quote(b, *idx[i], strlen(*idx[i]));
                bput(b, ":", 1);
                canon(x->v[idx[i] - x->k], b);
            }
            bput(b, "}", 1);
        }
    }
}
static void hexdigest(const char *p, size_t n, char out[65]) {
    unsigned char d[32];
    sha_digest(NULL, (const unsigned char *)p, n, d);
    for (int i = 0; i < 32; i++) snprintf(out + 2 * i, 3, "%02x", d[i]);
}

/* ---------------------------------------------------------------------------------------------- driver */
typedef struct { J **v; size_t n; } Lines;
static char *read_all(const char *path, size_t *n) {
    FILE *f = fopen(path, "rb");
    if (!f) fail("cannot open fixture");
    fseek(f, 0, SEEK_END);
    long len = ftell(f);
    fseek(f, 0, SEEK_SET);
    char *p = alloc((size_t)len + 1);
    if (fread(p, 1, (size_t)len, f) != (size_t)len) fail("short read");
    fclose(f);
    p[len] = 0;
    *n = (size_t)len;
    return p;
}
static Lines load(const char *path) {
    size_t n, count = 0;
    char *p = read_all(path, &n);
    for (size_t i = 0; i < n; i++) count += p[i] == '\n';
    Lines l = {alloc((count + 1) * sizeof(J *)), 0};
    for (char *s = p; s < p + n;) {
        char *e = memchr(s, '\n', (size_t)(p + n - s));
        if (!e) e = p + n;
        if (e > s) l.v[l.n++] = parse(s, (size_t)(e - s));
        s = e + 1;
    }
    return l;
}
static double now_ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec * 1e3 + (double)t.tv_nsec / 1e6; }

int main(int argc, char **argv) {
    if (argc != 3) fail("usage: baseline <action> <dir>");
    const char *action = argv[1];
    char path[4096];
    size_t sn;
    snprintf(path, sizeof path, "%s/schema.json", argv[2]);
    char *st = read_all(path, &sn);
    root_schema = parse(st, sn);
    snprintf(path, sizeof path, "%s/orders.jsonl", argv[2]);
    Lines orders = load(path);
    Lines pairs = {NULL, 0};
    bool verify = !strcmp(action, "verify");
    if (verify || !strcmp(action, "patch")) { snprintf(path, sizeof path, "%s/pairs.jsonl", argv[2]); pairs = load(path); }
    double t0 = now_ms();
    char hex[65];
    if (verify || !strcmp(action, "validate")) {
        S *s = compile(root_schema);
        char *verdict = alloc(orders.n + 1);
        size_t nv = 0;
        for (size_t i = 0; i < orders.n; i++) { bool ok = valid(s, orders.v[i]); verdict[i] = ok ? '1' : '0'; nv += ok; }
        if (verify) { hexdigest(verdict, orders.n, hex); printf("validate %zu %s\n", nv, hex); }
    }
    if (verify || !strcmp(action, "patch")) {
        Buf b = {0};
        for (size_t i = 0; i < pairs.n; i++) {
            J *a = pairs.v[i]->v[0], *bb = pairs.v[i]->v[1];
            Ops ops = {0};
            diff(a, bb, "", &ops);
            J *r = apply(a, &ops);
            if (!same(r, bb)) fail("round trip mismatch");
            if (verify) { canon(r, &b); bput(&b, "\n", 1); }
        }
        if (verify) { hexdigest(b.p, b.n, hex); printf("patch %zu %s\n", pairs.n, hex); }
    }
    if (verify || !strcmp(action, "query")) {
        Buf b = {0};
        size_t n = orders.n < 2000 ? orders.n : 2000, count = 0;
        for (size_t i = 0; i < n; i++) for (int q = 0; q < 10; q++) { J *r = query(orders.v[i], q); count++; if (verify) { canon(r, &b); bput(&b, "\n", 1); } }
        if (verify) { hexdigest(b.p, b.n, hex); printf("query %zu %s\n", count, hex); }
    }
    if (!verify) printf("%.3f\n", now_ms() - t0);
    for (size_t i = 0; i < nregex; i++) regfree(&((S *)regexes[i])->pat);
    arena_free();
    return 0;
}
