/*
 * mini_alien.c -- High-performance C11 implementation of the 4-workload
 * Mini-Alien benchmark suite (parse-audit, eval-symbolic, parallel-batch,
 * live-codegen).
 *
 * Build:
 *   gcc -O2 -std=c11 -Wall -Wextra -pthread mini_alien.c -ldl -o mini_alien
 */

#define _POSIX_C_SOURCE 200809L

#include <dlfcn.h>
#include <errno.h>
#include <inttypes.h>
#include <limits.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

/* =========================================================================
 * 1. Core Utilities & Error Handling
 * ========================================================================= */

static void die(const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    fprintf(stderr, "mini_alien: error: ");
    vfprintf(stderr, fmt, ap);
    fprintf(stderr, "\n");
    va_end(ap);
    exit(1);
}

static void *xmalloc(size_t n) {
    void *p = malloc(n ? n : 1u);
    if (!p) die("out of memory (%zu bytes)", n);
    return p;
}

static void *xcalloc(size_t nmemb, size_t size) {
    void *p = calloc(nmemb ? nmemb : 1u, size ? size : 1u);
    if (!p) die("out of memory (%zu x %zu bytes)", nmemb, size);
    return p;
}

static void *xrealloc(void *ptr, size_t n) {
    void *p = realloc(ptr, n ? n : 1u);
    if (!p) die("out of memory (realloc %zu bytes)", n);
    return p;
}

static inline uint64_t fnv1a_bytes(const char *data, size_t len) {
    uint64_t h = 14695981039346656037ULL;
    for (size_t i = 0; i < len; i++) {
        h ^= (uint64_t)(unsigned char)data[i];
        h *= 1099511628211ULL;
    }
    return h;
}

static inline uint64_t splitmix64(uint64_t x) {
    x += 0x9e3779b97f4a7c15ULL;
    x = (x ^ (x >> 30)) * 0xbf58476d1ce4e5b9ULL;
    x = (x ^ (x >> 27)) * 0x94d049bb133111ebULL;
    return x ^ (x >> 31);
}

static inline uint32_t popcount32(uint32_t x) {
    x = x - ((x >> 1) & 0x55555555u);
    x = (x & 0x33333333u) + ((x >> 2) & 0x33333333u);
    return (((x + (x >> 4)) & 0x0F0F0F0Fu) * 0x01010101u) >> 24;
}

static inline bool ascii_is_ws(unsigned char c) {
    return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\v' || c == '\f';
}

static inline bool ascii_is_delim(unsigned char c) {
    return ascii_is_ws(c) || c == '(' || c == ')' || c == ';' || c == '"' || c == '\'';
}

static inline char ascii_tolower(unsigned char c) {
    if (c >= 'A' && c <= 'Z') return (char)(c + ('a' - 'A'));
    return (char)c;
}

typedef struct CharBuf {
    char *data;
    size_t len;
    size_t cap;
} CharBuf;

static void cbuf_init(CharBuf *b, size_t init_cap) {
    b->len = 0;
    b->cap = init_cap ? init_cap : 256u;
    b->data = (char *)xmalloc(b->cap);
}

static void cbuf_free(CharBuf *b) {
    free(b->data);
    b->data = NULL;
    b->len = 0;
    b->cap = 0;
}

static void cbuf_reserve(CharBuf *b, size_t need) {
    if (need <= b->cap) return;
    size_t ncap = b->cap ? b->cap : 256u;
    while (ncap < need) ncap *= 2u;
    b->data = (char *)xrealloc(b->data, ncap);
    b->cap = ncap;
}

static inline void cbuf_push(CharBuf *b, char c) {
    if (b->len + 1u >= b->cap) cbuf_reserve(b, b->len + 2u);
    b->data[b->len++] = c;
}

static void cbuf_append(CharBuf *b, const char *s, size_t n) {
    if (b->len + n + 1u > b->cap) cbuf_reserve(b, b->len + n + 1u);
    if (n > 0) memcpy(b->data + b->len, s, n);
    b->len += n;
}

static void cbuf_append_cstr(CharBuf *b, const char *s) {
    cbuf_append(b, s, strlen(s));
}

static char *read_entire_file(const char *path, size_t *out_len, CharBuf *reuse) {
    FILE *fp = fopen(path, "rb");
    if (!fp) die("cannot open file '%s': %s", path, strerror(errno));

    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        die("fseek failed on '%s'", path);
    }
    long sz = ftell(fp);
    if (sz < 0) {
        fclose(fp);
        die("ftell failed on '%s'", path);
    }
    if (fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp);
        die("fseek rewind failed on '%s'", path);
    }

    size_t n = (size_t)sz;
    char *buf;
    if (reuse) {
        cbuf_reserve(reuse, n + 1u);
        buf = reuse->data;
        reuse->len = n;
    } else {
        buf = (char *)xmalloc(n + 1u);
    }

    size_t got = (n > 0) ? fread(buf, 1u, n, fp) : 0u;
    fclose(fp);
    if (got != n) {
        if (!reuse) free(buf);
        die("short read on '%s' (%zu of %zu bytes)", path, got, n);
    }
    buf[n] = '\0';
    *out_len = n;
    return buf;
}

/* =========================================================================
 * 2. Chunked Bump Arena Allocator (Thread-Local, Zero Leaks)
 * ========================================================================= */

typedef struct ArenaChunk {
    struct ArenaChunk *next;
    size_t cap;
    size_t used;
    /* Align flexible array to max_align_t / 8 bytes */
    uint64_t data[];
} ArenaChunk;

typedef struct Arena {
    ArenaChunk *first;
    ArenaChunk *cur;
    size_t default_cap;
} Arena;

static ArenaChunk *arena_new_chunk(size_t byte_cap) {
    size_t aligned_cap = (byte_cap + 7u) & ~(size_t)7u;
    ArenaChunk *c = (ArenaChunk *)xmalloc(sizeof(ArenaChunk) + aligned_cap);
    c->next = NULL;
    c->cap = aligned_cap;
    c->used = 0;
    return c;
}

static void arena_init(Arena *a, size_t default_cap) {
    a->default_cap = default_cap ? default_cap : (256u * 1024u);
    a->first = arena_new_chunk(a->default_cap);
    a->cur = a->first;
}

static inline void *arena_alloc(Arena *a, size_t size) {
    size_t n = (size + 7u) & ~(size_t)7u;
    if (n == 0) n = 8u;
    ArenaChunk *c = a->cur;
    if (c->used + n <= c->cap) {
        unsigned char *ptr = (unsigned char *)c->data + c->used;
        c->used += n;
        return ptr;
    }
    /* Advance to existing next chunk if already allocated from prior reset */
    while (c->next != NULL) {
        c = c->next;
        c->used = 0;
        if (n <= c->cap) {
            a->cur = c;
            c->used = n;
            return (unsigned char *)c->data;
        }
    }
    size_t cap = a->default_cap;
    if (n > cap) cap = n;
    ArenaChunk *nc = arena_new_chunk(cap);
    c->next = nc;
    a->cur = nc;
    nc->used = n;
    return (unsigned char *)nc->data;
}

static void arena_reset(Arena *a) {
    for (ArenaChunk *c = a->first; c != NULL; c = c->next) {
        c->used = 0;
    }
    a->cur = a->first;
}

static void arena_free(Arena *a) {
    ArenaChunk *c = a->first;
    while (c != NULL) {
        ArenaChunk *nxt = c->next;
        free(c);
        c = nxt;
    }
    a->first = NULL;
    a->cur = NULL;
}

/* =========================================================================
 * 3. Value, Symbol, Environment & Interning Table
 * ========================================================================= */

typedef enum ValTag {
    VAL_NIL = 0,
    VAL_INT,
    VAL_BIGINT,
    VAL_SYM,
    VAL_STR,
    VAL_CONS,
    VAL_VEC,
    VAL_CLOSURE,
    VAL_MAP
} ValTag;

typedef enum SpecialKind {
    SP_NONE = 0,
    SP_QUOTE,
    SP_IF,
    SP_LET,
    SP_LET_STAR,
    SP_AND,
    SP_OR,
    SP_COND,
    SP_CASE,
    SP_LAMBDA,
    SP_PROGN,
    SP_SETQ,
    SP_WHILE,
    SP_CATCH_RETURN,
    SP_RETURN_VAL,
    SP_VALUES,
    SP_MV_LET,
    SP_DEFUN,
    SP_DEFUN_LOCAL,
    SP_DEFVAR,
    SP_EXPORT,
    SP_STRUCT
} SpecialKind;

typedef enum BuiltinId {
    BI_NONE = 0,
    BI_ADD,
    BI_SUB,
    BI_MUL,
    BI_DIV,
    BI_MOD,
    BI_LT,
    BI_GT,
    BI_LE,
    BI_GE,
    BI_NUM_EQ,
    BI_CONS,
    BI_CAR,
    BI_CDR,
    BI_CADR,
    BI_CDDR,
    BI_CAAR,
    BI_CDAR,
    BI_LIST,
    BI_NULL,
    BI_NOT,
    BI_PAIRP,
    BI_SYMBOLP,
    BI_STRINGP,
    BI_NUMBERP,
    BI_FUNCTIONP,
    BI_VECP,
    BI_MAPP,
    BI_EQ,
    BI_EQUAL,
    BI_APPEND,
    BI_REVERSE,
    BI_LENGTH,
    BI_NTH,
    BI_ELT,
    BI_ASSOC,
    BI_MEMBER,
    BI_STRING_LENGTH,
    BI_STRING_REF,
    BI_SUBSTRING,
    BI_STRING_APPEND,
    BI_STRING_DOWNCASE,
    BI_CHAR_CODE,
    BI_CHAR_CODE_AT,
    BI_SYMBOL_TO_STRING,
    BI_STRING_TO_SYMBOL,
    BI_STRING_TO_NUMBER,
    BI_NUMBER_TO_STRING,
    BI_MAKE_MAP,
    BI_MAP_GET,
    BI_MAP_PUT,
    BI_MAP_LEN,
    BI_MAP_HAS,
    BI_FUNCALL,
    BI_APPLY,
    BI_ERROR,
    BI_VEC,
    BI_VEC_REF,
    BI_VEC_LEN,
    BI_PRINT
} BuiltinId;

enum {
    SYM_BUILTIN = 1u << 0,
    SYM_SPECIAL = 1u << 1,
    SYM_DEFUN   = 1u << 2,
    SYM_GLOBAL  = 1u << 3,
    SYM_CONST   = 1u << 4
};

typedef struct Sym Sym;
typedef struct Str Str;
typedef struct Cons Cons;
typedef struct Vec Vec;
typedef struct Closure Closure;
typedef struct Map Map;
typedef struct Env Env;
typedef struct Defun Defun;

typedef struct Val {
    uint32_t tag;
    uint32_t aux;
    union {
        int64_t i;
        Sym *sym;
        Str *str;
        Cons *cons;
        Vec *vec;
        Closure *cl;
        Map *map;
    } as;
} Val;

struct Sym {
    uint64_t hash;
    uint32_t len;
    uint32_t flags;
    int32_t arity;
    uint32_t bound_count;
    uint16_t special;
    uint16_t builtin;
    Defun *defun;
    char name[];
};

struct Str {
    uint64_t hash;
    uint32_t len;
    char data[];
};

struct Cons {
    Val car;
    Val cdr;
};

struct Vec {
    uint32_t len;
    Val items[];
};

struct Env {
    Env *parent;
    Sym *const *syms;
    uint32_t n;
    Val vals[];
};

struct Defun {
    Sym *name;
    Sym **params;
    uint32_t nparams;
    Val body;
};

struct Closure {
    Sym **params;
    uint32_t nparams;
    Val body;
    Env *env;
};

static inline Val val_nil(void) {
    Val v = { .tag = VAL_NIL, .aux = 0, .as = { .i = 0 } };
    return v;
}

static inline Val val_int(int64_t x) {
    Val v = { .tag = VAL_INT, .aux = 0, .as = { .i = x } };
    return v;
}

static inline Val val_sym(Sym *s) {
    Val v = { .tag = VAL_SYM, .aux = 0, .as = { .sym = s } };
    return v;
}

static inline Val val_str(Str *s) {
    Val v = { .tag = VAL_STR, .aux = 0, .as = { .str = s } };
    return v;
}

static inline Val val_bigint(Str *s) {
    Val v = { .tag = VAL_BIGINT, .aux = 0, .as = { .str = s } };
    return v;
}

static inline Val val_cons(Arena *a, Val car, Val cdr) {
    Cons *c = (Cons *)arena_alloc(a, sizeof(Cons));
    c->car = car;
    c->cdr = cdr;
    Val v = { .tag = VAL_CONS, .aux = 0, .as = { .cons = c } };
    return v;
}

static inline Val val_vec(Vec *vec) {
    Val v = { .tag = VAL_VEC, .aux = 0, .as = { .vec = vec } };
    return v;
}

static inline Val val_closure(Closure *cl) {
    Val v = { .tag = VAL_CLOSURE, .aux = 0, .as = { .cl = cl } };
    return v;
}

static inline Val val_map(Map *m) {
    Val v = { .tag = VAL_MAP, .aux = 0, .as = { .map = m } };
    return v;
}

static inline Str *make_str(Arena *a, const char *s, size_t len) {
    Str *st = (Str *)arena_alloc(a, sizeof(Str) + len + 1u);
    st->hash = fnv1a_bytes(s, len);
    st->len = (uint32_t)len;
    if (len > 0) memcpy(st->data, s, len);
    st->data[len] = '\0';
    return st;
}

/* Open-addressing hash table for symbol interning */
typedef struct SymTable {
    Sym **buckets;
    size_t cap;   /* power of 2 */
    size_t count;
    Arena *arena;
} SymTable;

static void symtab_init(SymTable *t, Arena *arena, size_t init_cap) {
    size_t cap = 1024u;
    while (cap < init_cap) cap *= 2u;
    t->buckets = (Sym **)xcalloc(cap, sizeof(Sym *));
    t->cap = cap;
    t->count = 0;
    t->arena = arena;
}

static void symtab_reset(SymTable *t) {
    memset(t->buckets, 0, t->cap * sizeof(Sym *));
    t->count = 0;
}

static void symtab_free(SymTable *t) {
    free(t->buckets);
    t->buckets = NULL;
    t->cap = 0;
    t->count = 0;
}

static void symtab_grow(SymTable *t) {
    size_t ncap = t->cap * 2u;
    Sym **nb = (Sym **)xcalloc(ncap, sizeof(Sym *));
    size_t mask = ncap - 1u;
    for (size_t i = 0; i < t->cap; i++) {
        Sym *s = t->buckets[i];
        if (!s) continue;
        size_t idx = (size_t)s->hash & mask;
        while (nb[idx] != NULL) idx = (idx + 1u) & mask;
        nb[idx] = s;
    }
    free(t->buckets);
    t->buckets = nb;
    t->cap = ncap;
}

static Sym *symtab_intern_n(SymTable *t, const char *name, size_t len) {
    if ((t->count + 1u) * 10u >= t->cap * 7u) {
        symtab_grow(t);
    }
    uint64_t h = fnv1a_bytes(name, len);
    size_t mask = t->cap - 1u;
    size_t idx = (size_t)h & mask;
    for (;;) {
        Sym *cur = t->buckets[idx];
        if (!cur) break;
        if (cur->hash == h && cur->len == len && memcmp(cur->name, name, len) == 0) {
            return cur;
        }
        idx = (idx + 1u) & mask;
    }
    Sym *s = (Sym *)arena_alloc(t->arena, sizeof(Sym) + len + 1u);
    s->hash = h;
    s->len = (uint32_t)len;
    s->flags = 0;
    s->arity = -1;
    s->bound_count = 0;
    s->special = SP_NONE;
    s->builtin = BI_NONE;
    s->defun = NULL;
    if (len > 0) memcpy(s->name, name, len);
    s->name[len] = '\0';
    t->buckets[idx] = s;
    t->count++;
    return s;
}

static Sym *symtab_intern(SymTable *t, const char *name) {
    return symtab_intern_n(t, name, strlen(name));
}

/* Structural equality and hashing for Val */
static bool val_eq(Val a, Val b) {
    if (a.tag != b.tag) return false;
    switch (a.tag) {
    case VAL_NIL:     return true;
    case VAL_INT:     return a.as.i == b.as.i;
    case VAL_SYM:     return a.as.sym == b.as.sym;
    case VAL_STR:     return a.as.str == b.as.str;
    case VAL_BIGINT:  return a.as.str->len == b.as.str->len &&
                             memcmp(a.as.str->data, b.as.str->data, a.as.str->len) == 0;
    case VAL_CONS:    return a.as.cons == b.as.cons;
    case VAL_VEC:     return a.as.vec == b.as.vec;
    case VAL_CLOSURE: return a.as.cl == b.as.cl;
    case VAL_MAP:     return a.as.map == b.as.map;
    default:          return false;
    }
}

static bool val_equal(Val a, Val b) {
    for (;;) {
        if (a.tag != b.tag) return false;
        switch (a.tag) {
        case VAL_NIL:     return true;
        case VAL_INT:     return a.as.i == b.as.i;
        case VAL_SYM:     return a.as.sym == b.as.sym;
        case VAL_STR:
        case VAL_BIGINT:
            if (a.as.str == b.as.str) return true;
            return a.as.str->hash == b.as.str->hash &&
                   a.as.str->len == b.as.str->len &&
                   memcmp(a.as.str->data, b.as.str->data, a.as.str->len) == 0;
        case VAL_CONS:
            if (a.as.cons == b.as.cons) return true;
            if (!val_equal(a.as.cons->car, b.as.cons->car)) return false;
            a = a.as.cons->cdr;
            b = b.as.cons->cdr;
            continue;
        case VAL_VEC:
            if (a.as.vec == b.as.vec) return true;
            if (a.as.vec->len != b.as.vec->len) return false;
            for (uint32_t i = 0; i < a.as.vec->len; i++) {
                if (!val_equal(a.as.vec->items[i], b.as.vec->items[i])) return false;
            }
            return true;
        case VAL_CLOSURE: return a.as.cl == b.as.cl;
        case VAL_MAP:     return a.as.map == b.as.map;
        default:          return false;
        }
    }
}

static uint64_t val_hash(Val v) {
    switch (v.tag) {
    case VAL_NIL:     return 0x9e3779b97f4a7c15ULL;
    case VAL_INT:     return splitmix64((uint64_t)v.as.i ^ 0x1111111111111111ULL);
    case VAL_SYM:     return v.as.sym->hash ^ 0x2222222222222222ULL;
    case VAL_STR:     return v.as.str->hash;
    case VAL_BIGINT:  return v.as.str->hash ^ 0x3333333333333333ULL;
    case VAL_CONS: {
        uint64_t h = 0x517cc1b727220a95ULL;
        Val cur = v;
        while (cur.tag == VAL_CONS) {
            h = splitmix64(h ^ val_hash(cur.as.cons->car));
            cur = cur.as.cons->cdr;
        }
        if (cur.tag != VAL_NIL) h = splitmix64(h ^ val_hash(cur));
        return h;
    }
    case VAL_VEC: {
        uint64_t h = 0x6a09e667f3bcc909ULL;
        for (uint32_t i = 0; i < v.as.vec->len; i++) {
            h = splitmix64(h ^ val_hash(v.as.vec->items[i]));
        }
        return h;
    }
    default:
        return splitmix64((uint64_t)(uintptr_t)v.as.cl);
    }
}

/* =========================================================================
 * 4. Persistent 32-Way HAMT (Immutable Hash Map)
 * ========================================================================= */

typedef enum HamtKind {
    HAMT_BRANCH = 0,
    HAMT_LEAF,
    HAMT_COLLISION
} HamtKind;

typedef struct HamtEntry {
    Val key;
    Val val;
} HamtEntry;

typedef struct HamtNode HamtNode;

struct HamtNode {
    uint8_t kind;
    uint32_t bitmap;
    uint32_t count;
    uint64_t hash;
    union {
        HamtEntry leaf;
        HamtNode **children;
        HamtEntry *entries;
    } u;
};

struct Map {
    HamtNode *root;
    uint32_t len;
};

static HamtNode *hamt_make_leaf(Arena *a, uint64_t h, Val key, Val val) {
    HamtNode *n = (HamtNode *)arena_alloc(a, sizeof(HamtNode));
    n->kind = HAMT_LEAF;
    n->bitmap = 0;
    n->count = 1;
    n->hash = h;
    n->u.leaf.key = key;
    n->u.leaf.val = val;
    return n;
}

static HamtNode *hamt_make_branch(Arena *a, uint32_t bitmap, uint32_t nkids) {
    HamtNode *n = (HamtNode *)arena_alloc(a, sizeof(HamtNode));
    n->kind = HAMT_BRANCH;
    n->bitmap = bitmap;
    n->count = nkids;
    n->hash = 0;
    n->u.children = (HamtNode **)arena_alloc(a, (size_t)nkids * sizeof(HamtNode *));
    return n;
}

static HamtNode *hamt_merge_two(Arena *a, HamtNode *n1, uint64_t h1,
                                HamtNode *n2, uint64_t h2, uint32_t shift) {
    uint32_t c1 = (uint32_t)((h1 >> shift) & 31u);
    uint32_t c2 = (uint32_t)((h2 >> shift) & 31u);
    if (c1 == c2) {
        HamtNode *child = hamt_merge_two(a, n1, h1, n2, h2, shift + 5u);
        HamtNode *br = hamt_make_branch(a, 1u << c1, 1u);
        br->u.children[0] = child;
        return br;
    }
    HamtNode *br = hamt_make_branch(a, (1u << c1) | (1u << c2), 2u);
    if (c1 < c2) {
        br->u.children[0] = n1;
        br->u.children[1] = n2;
    } else {
        br->u.children[0] = n2;
        br->u.children[1] = n1;
    }
    return br;
}

static HamtNode *hamt_put(Arena *a, HamtNode *node, uint64_t h,
                          Val key, Val val, uint32_t shift, bool *added) {
    if (!node) {
        *added = true;
        return hamt_make_leaf(a, h, key, val);
    }
    if (node->kind == HAMT_LEAF) {
        if (node->hash == h) {
            if (val_equal(node->u.leaf.key, key)) {
                *added = false;
                return hamt_make_leaf(a, h, key, val);
            }
            /* True 64-bit hash collision */
            *added = true;
            HamtNode *col = (HamtNode *)arena_alloc(a, sizeof(HamtNode));
            col->kind = HAMT_COLLISION;
            col->bitmap = 0;
            col->count = 2;
            col->hash = h;
            col->u.entries = (HamtEntry *)arena_alloc(a, 2u * sizeof(HamtEntry));
            col->u.entries[0] = node->u.leaf;
            col->u.entries[1].key = key;
            col->u.entries[1].val = val;
            return col;
        }
        *added = true;
        HamtNode *leaf = hamt_make_leaf(a, h, key, val);
        return hamt_merge_two(a, node, node->hash, leaf, h, shift);
    }
    if (node->kind == HAMT_COLLISION) {
        if (node->hash == h) {
            for (uint32_t i = 0; i < node->count; i++) {
                if (val_equal(node->u.entries[i].key, key)) {
                    *added = false;
                    HamtNode *col = (HamtNode *)arena_alloc(a, sizeof(HamtNode));
                    *col = *node;
                    col->u.entries = (HamtEntry *)arena_alloc(
                        a, (size_t)node->count * sizeof(HamtEntry));
                    memcpy(col->u.entries, node->u.entries,
                           (size_t)node->count * sizeof(HamtEntry));
                    col->u.entries[i].val = val;
                    return col;
                }
            }
            *added = true;
            uint32_t nc = node->count + 1u;
            HamtNode *col = (HamtNode *)arena_alloc(a, sizeof(HamtNode));
            col->kind = HAMT_COLLISION;
            col->bitmap = 0;
            col->count = nc;
            col->hash = h;
            col->u.entries = (HamtEntry *)arena_alloc(a, (size_t)nc * sizeof(HamtEntry));
            memcpy(col->u.entries, node->u.entries,
                   (size_t)node->count * sizeof(HamtEntry));
            col->u.entries[node->count].key = key;
            col->u.entries[node->count].val = val;
            return col;
        }
        *added = true;
        HamtNode *leaf = hamt_make_leaf(a, h, key, val);
        return hamt_merge_two(a, node, node->hash, leaf, h, shift);
    }
    /* HAMT_BRANCH */
    uint32_t chunk = (uint32_t)((h >> shift) & 31u);
    uint32_t bit = 1u << chunk;
    uint32_t idx = popcount32(node->bitmap & (bit - 1u));
    uint32_t nkids = node->count;
    if (node->bitmap & bit) {
        HamtNode *updated = hamt_put(a, node->u.children[idx], h, key, val,
                                     shift + 5u, added);
        HamtNode *br = hamt_make_branch(a, node->bitmap, nkids);
        memcpy(br->u.children, node->u.children, (size_t)nkids * sizeof(HamtNode *));
        br->u.children[idx] = updated;
        return br;
    } else {
        *added = true;
        HamtNode *leaf = hamt_make_leaf(a, h, key, val);
        HamtNode *br = hamt_make_branch(a, node->bitmap | bit, nkids + 1u);
        if (idx > 0) {
            memcpy(br->u.children, node->u.children, (size_t)idx * sizeof(HamtNode *));
        }
        br->u.children[idx] = leaf;
        if (idx < nkids) {
            memcpy(br->u.children + idx + 1u, node->u.children + idx,
                   (size_t)(nkids - idx) * sizeof(HamtNode *));
        }
        return br;
    }
}

static bool hamt_lookup(const HamtNode *node, uint64_t h, Val key, Val *out) {
    uint32_t shift = 0;
    while (node != NULL) {
        if (node->kind == HAMT_BRANCH) {
            uint32_t bit = 1u << ((h >> shift) & 31u);
            if (!(node->bitmap & bit)) return false;
            uint32_t idx = popcount32(node->bitmap & (bit - 1u));
            node = node->u.children[idx];
            shift += 5u;
        } else if (node->kind == HAMT_LEAF) {
            if (node->hash == h && val_equal(node->u.leaf.key, key)) {
                *out = node->u.leaf.val;
                return true;
            }
            return false;
        } else {
            if (node->hash != h) return false;
            for (uint32_t i = 0; i < node->count; i++) {
                if (val_equal(node->u.entries[i].key, key)) {
                    *out = node->u.entries[i].val;
                    return true;
                }
            }
            return false;
        }
    }
    return false;
}

static Map *map_make(Arena *a) {
    Map *m = (Map *)arena_alloc(a, sizeof(Map));
    m->root = NULL;
    m->len = 0;
    return m;
}

static Map *map_put(Arena *a, const Map *m, Val key, Val val) {
    bool added = false;
    uint64_t h = val_hash(key);
    HamtNode *nroot = hamt_put(a, m->root, h, key, val, 0u, &added);
    Map *nm = (Map *)arena_alloc(a, sizeof(Map));
    nm->root = nroot;
    nm->len = m->len + (added ? 1u : 0u);
    return nm;
}

static bool map_get(const Map *m, Val key, Val *out) {
    if (!m->root) return false;
    return hamt_lookup(m->root, val_hash(key), key, out);
}

/* =========================================================================
 * 5. Fast S-Expression Parser, Node Counter & Formatter
 * ========================================================================= */

typedef struct ValStack {
    Val *data;
    size_t len;
    size_t cap;
} ValStack;

static void vstack_init(ValStack *s, size_t init_cap) {
    s->len = 0;
    s->cap = init_cap ? init_cap : 256u;
    s->data = (Val *)xmalloc(s->cap * sizeof(Val));
}

static void vstack_free(ValStack *s) {
    free(s->data);
    s->data = NULL;
    s->len = 0;
    s->cap = 0;
}

static inline void vstack_push(ValStack *s, Val v) {
    if (s->len == s->cap) {
        s->cap *= 2u;
        s->data = (Val *)xrealloc(s->data, s->cap * sizeof(Val));
    }
    s->data[s->len++] = v;
}

typedef struct Parser {
    const char *src;
    size_t len;
    size_t pos;
    Arena *arena;
    SymTable *syms;
    Sym *sym_quote;
    Sym *sym_dot;
    CharBuf scratch;
    ValStack vstack;
} Parser;

static void parser_init(Parser *p, Arena *arena, SymTable *syms) {
    p->src = NULL;
    p->len = 0;
    p->pos = 0;
    p->arena = arena;
    p->syms = syms;
    p->sym_quote = symtab_intern(syms, "quote");
    p->sym_dot = symtab_intern(syms, ".");
    cbuf_init(&p->scratch, 1024u);
    vstack_init(&p->vstack, 1024u);
}

static void parser_rebind_syms(Parser *p) {
    p->sym_quote = symtab_intern(p->syms, "quote");
    p->sym_dot = symtab_intern(p->syms, ".");
}

static void parser_free(Parser *p) {
    cbuf_free(&p->scratch);
    vstack_free(&p->vstack);
}

static inline void skip_ws_and_comments(Parser *p) {
    const char *s = p->src;
    size_t n = p->len;
    size_t i = p->pos;
    while (i < n) {
        unsigned char c = (unsigned char)s[i];
        if (ascii_is_ws(c)) {
            i++;
        } else if (c == ';') {
            i++;
            while (i < n && s[i] != '\n') i++;
        } else {
            break;
        }
    }
    p->pos = i;
}

static Val parse_string(Parser *p) {
    const char *s = p->src;
    size_t n = p->len;
    size_t i = p->pos + 1u; /* skip opening '"' */
    p->scratch.len = 0;

    while (i < n) {
        char c = s[i];
        if (c == '"') {
            p->pos = i + 1u;
            return val_str(make_str(p->arena, p->scratch.data, p->scratch.len));
        }
        if (c == '\\' && i + 1u < n) {
            char esc = s[i + 1u];
            i += 2u;
            switch (esc) {
            case 'n':  cbuf_push(&p->scratch, '\n'); break;
            case 't':  cbuf_push(&p->scratch, '\t'); break;
            case 'r':  cbuf_push(&p->scratch, '\r'); break;
            case '"':  cbuf_push(&p->scratch, '"');  break;
            case '\\': cbuf_push(&p->scratch, '\\'); break;
            default:   cbuf_push(&p->scratch, esc);  break;
            }
        } else {
            cbuf_push(&p->scratch, c);
            i++;
        }
    }
    die("unterminated string literal");
    return val_nil();
}

static Val parse_atom(Parser *p) {
    const char *s = p->src;
    size_t n = p->len;
    size_t start = p->pos;
    size_t i = start;
    while (i < n && !ascii_is_delim((unsigned char)s[i])) {
        i++;
    }
    p->pos = i;
    size_t tlen = i - start;
    const char *tok = s + start;

    /* Check integer: optional '-' followed by one or more ASCII digits */
    size_t dstart = 0;
    bool neg = false;
    if (tok[0] == '-' && tlen > 1u) {
        neg = true;
        dstart = 1u;
    }
    bool all_digits = (dstart < tlen);
    for (size_t k = dstart; k < tlen; k++) {
        if (tok[k] < '0' || tok[k] > '9') {
            all_digits = false;
            break;
        }
    }
    if (all_digits) {
        uint64_t limit = neg ? ((uint64_t)INT64_MAX + 1ULL) : (uint64_t)INT64_MAX;
        uint64_t mag = 0;
        bool overflow = false;
        for (size_t k = dstart; k < tlen; k++) {
            uint64_t d = (uint64_t)(tok[k] - '0');
            if (mag > (limit - d) / 10ULL) {
                overflow = true;
                break;
            }
            mag = mag * 10ULL + d;
        }
        if (overflow) {
            return val_bigint(make_str(p->arena, tok, tlen));
        }
        int64_t iv;
        if (!neg) {
            iv = (int64_t)mag;
        } else if (mag == (uint64_t)INT64_MAX + 1ULL) {
            iv = INT64_MIN;
        } else {
            iv = -(int64_t)mag;
        }
        return val_int(iv);
    }

    /* Lowercase symbol */
    p->scratch.len = 0;
    cbuf_reserve(&p->scratch, tlen + 1u);
    for (size_t k = 0; k < tlen; k++) {
        p->scratch.data[k] = ascii_tolower((unsigned char)tok[k]);
    }
    p->scratch.len = tlen;
    p->scratch.data[tlen] = '\0';

    if (tlen == 3u && memcmp(p->scratch.data, "nil", 3u) == 0) {
        return val_nil();
    }
    Sym *sym = symtab_intern_n(p->syms, p->scratch.data, tlen);
    return val_sym(sym);
}

static Val parse_expr(Parser *p);

static Val parse_list(Parser *p) {
    p->pos++; /* skip '(' */
    size_t base = p->vstack.len;
    for (;;) {
        skip_ws_and_comments(p);
        if (p->pos >= p->len) die("unexpected EOF inside list");
        if (p->src[p->pos] == ')') {
            p->pos++;
            break;
        }
        Val item = parse_expr(p);
        vstack_push(&p->vstack, item);
    }
    size_t count = p->vstack.len - base;
    Val *elems = p->vstack.data + base;
    Val res = val_nil();
    if (count > 0) {
        size_t proper_count = count;
        if (count >= 3u &&
            elems[count - 2u].tag == VAL_SYM &&
            elems[count - 2u].as.sym == p->sym_dot) {
            res = elems[count - 1u];
            proper_count = count - 2u;
        }
        for (size_t k = proper_count; k > 0; k--) {
            res = val_cons(p->arena, elems[k - 1u], res);
        }
    }
    p->vstack.len = base;
    return res;
}

static Val parse_vector(Parser *p) {
    p->pos += 2u; /* skip "#(" */
    size_t base = p->vstack.len;
    for (;;) {
        skip_ws_and_comments(p);
        if (p->pos >= p->len) die("unexpected EOF inside vector literal");
        if (p->src[p->pos] == ')') {
            p->pos++;
            break;
        }
        Val item = parse_expr(p);
        vstack_push(&p->vstack, item);
    }
    size_t count = p->vstack.len - base;
    Vec *vec = (Vec *)arena_alloc(p->arena, sizeof(Vec) + count * sizeof(Val));
    vec->len = (uint32_t)count;
    if (count > 0) {
        memcpy(vec->items, p->vstack.data + base, count * sizeof(Val));
    }
    p->vstack.len = base;
    return val_vec(vec);
}

static Val parse_expr(Parser *p) {
    skip_ws_and_comments(p);
    if (p->pos >= p->len) die("unexpected EOF");
    char c = p->src[p->pos];
    if (c == '(') {
        return parse_list(p);
    }
    if (c == '\'') {
        p->pos++;
        Val quoted = parse_expr(p);
        return val_cons(p->arena, val_sym(p->sym_quote),
                        val_cons(p->arena, quoted, val_nil()));
    }
    if (c == '#' && p->pos + 1u < p->len && p->src[p->pos + 1u] == '(') {
        return parse_vector(p);
    }
    if (c == '"') {
        return parse_string(p);
    }
    if (c == ')') {
        die("unexpected ')' at offset %zu", p->pos);
    }
    return parse_atom(p);
}

static Val *parse_all(Parser *p, const char *src, size_t len, size_t *out_count) {
    p->src = src;
    p->len = len;
    p->pos = 0;
    size_t base = p->vstack.len;
    for (;;) {
        skip_ws_and_comments(p);
        if (p->pos >= p->len) break;
        Val form = parse_expr(p);
        vstack_push(&p->vstack, form);
    }
    size_t n = p->vstack.len - base;
    Val *forms = (Val *)arena_alloc(p->arena, (n ? n : 1u) * sizeof(Val));
    if (n > 0) {
        memcpy(forms, p->vstack.data + base, n * sizeof(Val));
    }
    p->vstack.len = base;
    *out_count = n;
    return forms;
}

static int64_t count_nodes(Val v) {
    switch (v.tag) {
    case VAL_CONS: {
        int64_t total = 1;
        Val cur = v;
        while (cur.tag == VAL_CONS) {
            total += count_nodes(cur.as.cons->car);
            cur = cur.as.cons->cdr;
        }
        if (cur.tag != VAL_NIL) {
            total += count_nodes(cur);
        }
        return total;
    }
    case VAL_VEC: {
        int64_t total = 1;
        const Vec *vec = v.as.vec;
        for (uint32_t i = 0; i < vec->len; i++) {
            total += count_nodes(vec->items[i]);
        }
        return total;
    }
    default:
        return 1;
    }
}

static void format_sexp(CharBuf *out, Val v) {
    char numbuf[32];
    switch (v.tag) {
    case VAL_NIL:
        cbuf_append(out, "nil", 3u);
        break;
    case VAL_INT: {
        int n = snprintf(numbuf, sizeof(numbuf), "%" PRId64, v.as.i);
        if (n > 0) cbuf_append(out, numbuf, (size_t)n);
        break;
    }
    case VAL_BIGINT:
        cbuf_append(out, v.as.str->data, v.as.str->len);
        break;
    case VAL_SYM:
        cbuf_append(out, v.as.sym->name, v.as.sym->len);
        break;
    case VAL_STR:
        cbuf_push(out, '"');
        for (uint32_t i = 0; i < v.as.str->len; i++) {
            char c = v.as.str->data[i];
            switch (c) {
            case '"':  cbuf_append(out, "\\\"", 2u); break;
            case '\\': cbuf_append(out, "\\\\", 2u); break;
            case '\n': cbuf_append(out, "\\n", 2u);  break;
            case '\t': cbuf_append(out, "\\t", 2u);  break;
            case '\r': cbuf_append(out, "\\r", 2u);  break;
            default:   cbuf_push(out, c);            break;
            }
        }
        cbuf_push(out, '"');
        break;
    case VAL_CONS: {
        cbuf_push(out, '(');
        Val cur = v;
        bool first = true;
        while (cur.tag == VAL_CONS) {
            if (!first) cbuf_push(out, ' ');
            first = false;
            format_sexp(out, cur.as.cons->car);
            cur = cur.as.cons->cdr;
        }
        if (cur.tag != VAL_NIL) {
            cbuf_append(out, " . ", 3u);
            format_sexp(out, cur);
        }
        cbuf_push(out, ')');
        break;
    }
    case VAL_VEC:
        cbuf_append(out, "#(", 2u);
        for (uint32_t i = 0; i < v.as.vec->len; i++) {
            if (i > 0) cbuf_push(out, ' ');
            format_sexp(out, v.as.vec->items[i]);
        }
        cbuf_push(out, ')');
        break;
    case VAL_CLOSURE:
        cbuf_append_cstr(out, "#<closure>");
        break;
    case VAL_MAP:
        cbuf_append_cstr(out, "#<map>");
        break;
    }
}

/* =========================================================================
 * 6. Workload 1: parse-audit <aln-file>
 * ========================================================================= */

static const char *const ALIEN_BUILTINS[] = {
    "cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list",
    "null", "not", "pairp", "symbolp", "stringp", "numberp", "functionp",
    "eq", "equal", "append", "reverse", "length", "nth", "elt", "assoc",
    "member", "+", "-", "*", "/", "mod", "<", ">", "<=", ">=", "=",
    "string-length", "string-ref", "substring", "string-append",
    "string-downcase", "char-code", "symbol-to-string", "string-to-symbol",
    "string-to-number", "number-to-string", "format-sexp", "parse-lisp",
    "format-program", "print", "print-err", "read-file", "write-file",
    "cli-args", "apply", "funcall", "error", "vec", "vec-ref", "vec-set",
    "vec-len", "vecp", "make-map", "map-get", "map-put", "map-del",
    "map-has", "map-len", "map-keys", "mapp", "bytes-byte", "bytes-u32",
    "bytes-u64", "bytes-concat", "bytes-patch-u32", "bytes-write-file",
    "bytes-u32-at", "bytes-u64-at", "char-code-at", "string-eq-at",
    "string-find", "string-join", "xa-jit-call", "fx+", "fx-", "fx*",
    "fx/", "fxmod", "fx<", "fx>", "fx<=", "fx>=", "fx=", "fxand", "fxor",
    "fxxor", "fxshl", "fxshr", "spawn", "self", "pidp", "send", "recv",
    "recv-timeout", "monitor", "node-listen", "node-connect", "make-pid",
    "sys-argv", "sys-stat", "sys-mkdir", "sys-rename", "sys-unlink",
    "sys-time-ns", "sys-readdir", "sys-exec",
    "len", "at", "put", "str", "sym", "int", "cat", "sub", "byte",
    "get", "has", "del", "map"
};

typedef struct SpecialSpec {
    const char *name;
    SpecialKind kind;
} SpecialSpec;

static const SpecialSpec ALIEN_SPECIALS[] = {
    { "quote",        SP_QUOTE        },
    { "if",           SP_IF           },
    { "let",          SP_LET          },
    { "let*",         SP_LET_STAR     },
    { "and",          SP_AND          },
    { "or",           SP_OR           },
    { "cond",         SP_COND         },
    { "case",         SP_CASE         },
    { "lambda",       SP_LAMBDA       },
    { "progn",        SP_PROGN        },
    { "setq",         SP_SETQ         },
    { "while",        SP_WHILE        },
    { "catch-return", SP_CATCH_RETURN },
    { "return-val",   SP_RETURN_VAL   },
    { "values",       SP_VALUES       },
    { "mv-let",       SP_MV_LET       },
    { "bind",         SP_MV_LET       },
    { "defun",        SP_DEFUN        },
    { "defun-local",  SP_DEFUN_LOCAL  },
    { "def",          SP_DEFUN        },
    { "def-",         SP_DEFUN_LOCAL  },
    { "struct",       SP_STRUCT       },
    { "defvar",       SP_DEFVAR       },
    { "export",       SP_EXPORT       }
};

static void register_audit_symbols(SymTable *syms) {
    size_t nbi = sizeof(ALIEN_BUILTINS) / sizeof(ALIEN_BUILTINS[0]);
    for (size_t i = 0; i < nbi; i++) {
        Sym *s = symtab_intern(syms, ALIEN_BUILTINS[i]);
        s->flags |= SYM_BUILTIN;
    }
    size_t nsp = sizeof(ALIEN_SPECIALS) / sizeof(ALIEN_SPECIALS[0]);
    for (size_t i = 0; i < nsp; i++) {
        Sym *s = symtab_intern(syms, ALIEN_SPECIALS[i].name);
        s->flags |= SYM_SPECIAL;
        s->special = (uint16_t)ALIEN_SPECIALS[i].kind;
    }
    Sym *st = symtab_intern(syms, "t");
    st->flags |= SYM_CONST;
    Sym *snil = symtab_intern(syms, "nil");
    snil->flags |= SYM_CONST;
}

static int32_t list_len(Val v) {
    int32_t n = 0;
    while (v.tag == VAL_CONS) {
        n++;
        v = v.as.cons->cdr;
    }
    return n;
}

static void audit_bind_list(Val syms, int delta) {
    while (syms.tag == VAL_CONS) {
        Val item = syms.as.cons->car;
        if (item.tag == VAL_SYM) {
            if (delta > 0) item.as.sym->bound_count++;
            else item.as.sym->bound_count--;
        }
        syms = syms.as.cons->cdr;
    }
}

static void audit_expr(Val expr, int64_t *issues);

static void audit_expr_list(Val list, int64_t *issues) {
    while (list.tag == VAL_CONS) {
        audit_expr(list.as.cons->car, issues);
        list = list.as.cons->cdr;
    }
    if (list.tag != VAL_NIL) {
        audit_expr(list, issues);
    }
}

static void audit_expr(Val expr, int64_t *issues) {
    if (expr.tag == VAL_SYM) {
        Sym *s = expr.as.sym;
        if (s->bound_count == 0 &&
            !(s->flags & (SYM_DEFUN | SYM_GLOBAL | SYM_BUILTIN | SYM_CONST))) {
            (*issues)++;
        }
        return;
    }
    if (expr.tag == VAL_VEC) {
        const Vec *vec = expr.as.vec;
        for (uint32_t i = 0; i < vec->len; i++) {
            audit_expr(vec->items[i], issues);
        }
        return;
    }
    if (expr.tag != VAL_CONS) {
        return;
    }

    Val head = expr.as.cons->car;
    Val args = expr.as.cons->cdr;

    if (head.tag != VAL_SYM) {
        audit_expr(head, issues);
        audit_expr_list(args, issues);
        return;
    }

    Sym *hs = head.as.sym;
    if (hs->flags & SYM_SPECIAL) {
        switch ((SpecialKind)hs->special) {
        case SP_QUOTE:
            return;

        case SP_LET: {
            if (args.tag != VAL_CONS) return;
            Val bindings = args.as.cons->car;
            Val body = args.as.cons->cdr;
            /* Parallel: check all init expressions first */
            for (Val b = bindings; b.tag == VAL_CONS; b = b.as.cons->cdr) {
                Val pair = b.as.cons->car;
                if (pair.tag == VAL_CONS && pair.as.cons->cdr.tag == VAL_CONS) {
                    audit_expr(pair.as.cons->cdr.as.cons->car, issues);
                }
            }
            /* Then bind all variables */
            for (Val b = bindings; b.tag == VAL_CONS; b = b.as.cons->cdr) {
                Val pair = b.as.cons->car;
                Val vsym = (pair.tag == VAL_CONS) ? pair.as.cons->car : pair;
                if (vsym.tag == VAL_SYM) vsym.as.sym->bound_count++;
            }
            audit_expr_list(body, issues);
            for (Val b = bindings; b.tag == VAL_CONS; b = b.as.cons->cdr) {
                Val pair = b.as.cons->car;
                Val vsym = (pair.tag == VAL_CONS) ? pair.as.cons->car : pair;
                if (vsym.tag == VAL_SYM) vsym.as.sym->bound_count--;
            }
            return;
        }

        case SP_LET_STAR: {
            if (args.tag != VAL_CONS) return;
            Val bindings = args.as.cons->car;
            Val body = args.as.cons->cdr;
            /* Sequential: check init then immediately bind */
            for (Val b = bindings; b.tag == VAL_CONS; b = b.as.cons->cdr) {
                Val pair = b.as.cons->car;
                if (pair.tag == VAL_CONS) {
                    if (pair.as.cons->cdr.tag == VAL_CONS) {
                        audit_expr(pair.as.cons->cdr.as.cons->car, issues);
                    }
                    if (pair.as.cons->car.tag == VAL_SYM) {
                        pair.as.cons->car.as.sym->bound_count++;
                    }
                } else if (pair.tag == VAL_SYM) {
                    pair.as.sym->bound_count++;
                }
            }
            audit_expr_list(body, issues);
            for (Val b = bindings; b.tag == VAL_CONS; b = b.as.cons->cdr) {
                Val pair = b.as.cons->car;
                Val vsym = (pair.tag == VAL_CONS) ? pair.as.cons->car : pair;
                if (vsym.tag == VAL_SYM) vsym.as.sym->bound_count--;
            }
            return;
        }

        case SP_LAMBDA: {
            if (args.tag != VAL_CONS) return;
            Val params = args.as.cons->car;
            Val body = args.as.cons->cdr;
            audit_bind_list(params, +1);
            audit_expr_list(body, issues);
            audit_bind_list(params, -1);
            return;
        }

        case SP_MV_LET: {
            if (args.tag != VAL_CONS) return;
            Val vars = args.as.cons->car;
            Val rest = args.as.cons->cdr;
            if (rest.tag != VAL_CONS) return;
            audit_expr(rest.as.cons->car, issues);
            audit_bind_list(vars, +1);
            audit_expr_list(rest.as.cons->cdr, issues);
            audit_bind_list(vars, -1);
            return;
        }

        case SP_CASE: {
            if (args.tag != VAL_CONS) return;
            audit_expr(args.as.cons->car, issues);
            for (Val cl = args.as.cons->cdr; cl.tag == VAL_CONS; cl = cl.as.cons->cdr) {
                Val clause = cl.as.cons->car;
                if (clause.tag == VAL_CONS) {
                    /* Skip datum (car), check branch body (cdr) */
                    audit_expr_list(clause.as.cons->cdr, issues);
                }
            }
            return;
        }

        case SP_COND: {
            for (Val cl = args; cl.tag == VAL_CONS; cl = cl.as.cons->cdr) {
                Val clause = cl.as.cons->car;
                if (clause.tag == VAL_CONS) {
                    audit_expr_list(clause, issues);
                } else {
                    audit_expr(clause, issues);
                }
            }
            return;
        }

        default:
            audit_expr_list(args, issues);
            return;
        }
    }

    /* Function call */
    int32_t nargs = list_len(args);
    if (hs->bound_count > 0) {
        (*issues)++; /* call-local */
    } else if (hs->flags & SYM_DEFUN) {
        if (nargs != hs->arity) {
            (*issues)++; /* arity mismatch */
        }
    } else if (!(hs->flags & SYM_BUILTIN)) {
        (*issues)++; /* unknown callee */
    }
    audit_expr_list(args, issues);
}

static int cmd_parse_audit(const char *path) {
    Arena arena;
    arena_init(&arena, 1024u * 1024u);
    SymTable syms;
    symtab_init(&syms, &arena, 4096u);
    register_audit_symbols(&syms);

    Parser parser;
    parser_init(&parser, &arena, &syms);

    size_t src_len = 0;
    char *src = read_entire_file(path, &src_len, NULL);
    size_t nforms = 0;
    Val *forms = parse_all(&parser, src, src_len, &nforms);

    /* Pass 1: collect defuns, defvars, and node counts */
    int64_t defuns = 0;
    int64_t nodes = 0;
    for (size_t i = 0; i < nforms; i++) {
        Val f = forms[i];
        nodes += count_nodes(f);
        if (f.tag == VAL_CONS && f.as.cons->car.tag == VAL_SYM) {
            Sym *h = f.as.cons->car.as.sym;
            Val rest = f.as.cons->cdr;
            if ((h->special == SP_DEFUN || h->special == SP_DEFUN_LOCAL) &&
                rest.tag == VAL_CONS && rest.as.cons->car.tag == VAL_SYM &&
                rest.as.cons->cdr.tag == VAL_CONS) {
                defuns++;
                Sym *fname = rest.as.cons->car.as.sym;
                Val params = rest.as.cons->cdr.as.cons->car;
                fname->flags |= SYM_DEFUN;
                fname->arity = list_len(params);
            } else if (h->special == SP_DEFVAR &&
                       rest.tag == VAL_CONS && rest.as.cons->car.tag == VAL_SYM) {
                rest.as.cons->car.as.sym->flags |= SYM_GLOBAL;
            }
        }
    }

    /* Pass 2: static lexical & call audit over all defun/defun-local bodies */
    int64_t issues = 0;
    for (size_t i = 0; i < nforms; i++) {
        Val f = forms[i];
        if (f.tag == VAL_CONS && f.as.cons->car.tag == VAL_SYM) {
            Sym *h = f.as.cons->car.as.sym;
            if (h->special == SP_DEFUN || h->special == SP_DEFUN_LOCAL) {
                Val r1 = f.as.cons->cdr;
                if (r1.tag != VAL_CONS || r1.as.cons->car.tag != VAL_SYM) continue;
                Val r2 = r1.as.cons->cdr;
                if (r2.tag != VAL_CONS) continue;
                Val params = r2.as.cons->car;
                Val body = r2.as.cons->cdr;
                audit_bind_list(params, +1);
                audit_expr_list(body, &issues);
                audit_bind_list(params, -1);
            }
        }
    }

    printf("AUDIT defuns=%" PRId64 " forms=%zu nodes=%" PRId64 " issues=%" PRId64 "\n",
           defuns, nforms, nodes, issues);

    free(src);
    parser_free(&parser);
    symtab_free(&syms);
    arena_free(&arena);
    return 0;
}

/* =========================================================================
 * 7. Workload 2: eval-symbolic <workload_eval.aln> (TCO + Closures + HAMT)
 * ========================================================================= */

typedef struct BuiltinSpec {
    const char *name;
    BuiltinId id;
} BuiltinSpec;

static const BuiltinSpec EVAL_BUILTINS[] = {
    { "+",                BI_ADD              },
    { "fx+",              BI_ADD              },
    { "-",                BI_SUB              },
    { "fx-",              BI_SUB              },
    { "*",                BI_MUL              },
    { "fx*",              BI_MUL              },
    { "/",                BI_DIV              },
    { "fx/",              BI_DIV              },
    { "mod",              BI_MOD              },
    { "fxmod",            BI_MOD              },
    { "<",                BI_LT               },
    { "fx<",              BI_LT               },
    { ">",                BI_GT               },
    { "fx>",              BI_GT               },
    { "<=",               BI_LE               },
    { "fx<=",             BI_LE               },
    { ">=",               BI_GE               },
    { "fx>=",             BI_GE               },
    { "=",                BI_NUM_EQ           },
    { "fx=",              BI_NUM_EQ           },
    { "cons",             BI_CONS             },
    { "car",              BI_CAR              },
    { "cdr",              BI_CDR              },
    { "cadr",             BI_CADR             },
    { "cddr",             BI_CDDR             },
    { "caar",             BI_CAAR             },
    { "cdar",             BI_CDAR             },
    { "list",             BI_LIST             },
    { "null",             BI_NULL             },
    { "not",              BI_NOT              },
    { "pairp",            BI_PAIRP            },
    { "symbolp",          BI_SYMBOLP          },
    { "stringp",          BI_STRINGP          },
    { "numberp",          BI_NUMBERP          },
    { "functionp",        BI_FUNCTIONP        },
    { "vecp",             BI_VECP             },
    { "mapp",             BI_MAPP             },
    { "eq",               BI_EQ               },
    { "equal",            BI_EQUAL            },
    { "append",           BI_APPEND           },
    { "reverse",          BI_REVERSE          },
    { "length",           BI_LENGTH           },
    { "nth",              BI_NTH              },
    { "elt",              BI_ELT              },
    { "assoc",            BI_ASSOC            },
    { "member",           BI_MEMBER           },
    { "string-length",    BI_STRING_LENGTH    },
    { "string-ref",       BI_STRING_REF       },
    { "substring",        BI_SUBSTRING        },
    { "string-append",    BI_STRING_APPEND    },
    { "string-downcase",  BI_STRING_DOWNCASE  },
    { "char-code",        BI_CHAR_CODE        },
    { "char-code-at",     BI_CHAR_CODE_AT     },
    { "symbol-to-string", BI_SYMBOL_TO_STRING },
    { "string-to-symbol", BI_STRING_TO_SYMBOL },
    { "string-to-number", BI_STRING_TO_NUMBER },
    { "number-to-string", BI_NUMBER_TO_STRING },
    { "make-map",         BI_MAKE_MAP         },
    { "map-get",          BI_MAP_GET          },
    { "map-put",          BI_MAP_PUT          },
    { "map-len",          BI_MAP_LEN          },
    { "map-has",          BI_MAP_HAS          },
    { "funcall",          BI_FUNCALL          },
    { "apply",            BI_APPLY            },
    { "error",            BI_ERROR            },
    { "vec",              BI_VEC              },
    { "vec-ref",          BI_VEC_REF          },
    { "vec-len",          BI_VEC_LEN          },
    { "print",            BI_PRINT            }
};

typedef struct EvalCtx {
    Arena *arena;
    SymTable *syms;
    Sym *sym_t;
    Sym *sym_nil;
} EvalCtx;

static inline Val val_bool(const EvalCtx *ctx, bool cond) {
    return cond ? val_sym(ctx->sym_t) : val_nil();
}

static inline int64_t expect_int(Val v, const char *op) {
    if (v.tag != VAL_INT) die("%s expects integer", op);
    return v.as.i;
}

static inline Str *expect_str(Val v, const char *op) {
    if (v.tag != VAL_STR) die("%s expects string", op);
    return v.as.str;
}

static inline Map *expect_map(Val v, const char *op) {
    if (v.tag != VAL_MAP) die("%s expects map", op);
    return v.as.map;
}

static Sym **collect_param_syms(Arena *a, Val params, uint32_t *out_n) {
    int32_t n = list_len(params);
    *out_n = (uint32_t)n;
    if (n == 0) return NULL;
    Sym **arr = (Sym **)arena_alloc(a, (size_t)n * sizeof(Sym *));
    int32_t i = 0;
    for (Val cur = params; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
        if (cur.as.cons->car.tag != VAL_SYM) die("parameter must be a symbol");
        arr[i++] = cur.as.cons->car.as.sym;
    }
    return arr;
}

static inline Env *make_env_frame(Arena *a, Env *parent, Sym *const *syms,
                                  const Val *vals, uint32_t n) {
    if (n == 0) return parent;
    Env *e = (Env *)arena_alloc(a, sizeof(Env) + (size_t)n * sizeof(Val));
    e->parent = parent;
    e->syms = syms;
    e->n = n;
    memcpy(e->vals, vals, (size_t)n * sizeof(Val));
    return e;
}

static Val eval_expr(EvalCtx *ctx, Val expr, Env *env);

static Val eval_body_to_tail(EvalCtx *ctx, Val body, Env *env) {
    if (body.tag != VAL_CONS) return val_nil();
    while (body.as.cons->cdr.tag == VAL_CONS) {
        (void)eval_expr(ctx, body.as.cons->car, env);
        body = body.as.cons->cdr;
    }
    return body.as.cons->car;
}

static Val list_reverse(Arena *a, Val xs) {
    Val acc = val_nil();
    while (xs.tag == VAL_CONS) {
        acc = val_cons(a, xs.as.cons->car, acc);
        xs = xs.as.cons->cdr;
    }
    return acc;
}

static Val list_append_two(Arena *a, Val xs, Val ys) {
    if (xs.tag != VAL_CONS) return ys;
    Val rev = list_reverse(a, xs);
    Val acc = ys;
    while (rev.tag == VAL_CONS) {
        acc = val_cons(a, rev.as.cons->car, acc);
        rev = rev.as.cons->cdr;
    }
    return acc;
}

static Val call_builtin(EvalCtx *ctx, BuiltinId bi, const Val *args, uint32_t nargs);

static Val call_callable(EvalCtx *ctx, Val fn, const Val *args, uint32_t nargs) {
    if (fn.tag == VAL_CLOSURE) {
        Closure *cl = fn.as.cl;
        if (nargs != cl->nparams) {
            die("closure arity mismatch: expected %" PRIu32 ", got %" PRIu32,
                cl->nparams, nargs);
        }
        Env *nenv = make_env_frame(ctx->arena, cl->env, cl->params, args, nargs);
        Val tail = eval_body_to_tail(ctx, cl->body, nenv);
        return eval_expr(ctx, tail, nenv);
    }
    if (fn.tag == VAL_SYM) {
        Sym *s = fn.as.sym;
        if (s->defun) {
            Defun *d = s->defun;
            if (nargs != d->nparams) {
                die("function '%s' arity mismatch: expected %" PRIu32 ", got %" PRIu32,
                    s->name, d->nparams, nargs);
            }
            Env *nenv = make_env_frame(ctx->arena, NULL, d->params, args, nargs);
            Val tail = eval_body_to_tail(ctx, d->body, nenv);
            return eval_expr(ctx, tail, nenv);
        }
        if (s->builtin != BI_NONE) {
            return call_builtin(ctx, (BuiltinId)s->builtin, args, nargs);
        }
    }
    die("object is not callable");
    return val_nil();
}

static Val call_builtin(EvalCtx *ctx, BuiltinId bi, const Val *args, uint32_t nargs) {
    switch (bi) {
    case BI_ADD: {
        int64_t sum = 0;
        for (uint32_t i = 0; i < nargs; i++) sum += expect_int(args[i], "+");
        return val_int(sum);
    }
    case BI_SUB: {
        if (nargs == 0) die("- expects at least 1 argument");
        int64_t acc = expect_int(args[0], "-");
        if (nargs == 1) return val_int(-acc);
        for (uint32_t i = 1; i < nargs; i++) acc -= expect_int(args[i], "-");
        return val_int(acc);
    }
    case BI_MUL: {
        int64_t prod = 1;
        for (uint32_t i = 0; i < nargs; i++) prod *= expect_int(args[i], "*");
        return val_int(prod);
    }
    case BI_DIV: {
        if (nargs != 2) die("/ expects 2 arguments");
        int64_t a = expect_int(args[0], "/");
        int64_t b = expect_int(args[1], "/");
        if (b == 0) die("division by zero");
        int64_t q = a / b;
        int64_t r = a % b;
        if (r != 0 && ((r < 0) != (b < 0))) q--;
        return val_int(q);
    }
    case BI_MOD: {
        if (nargs != 2) die("mod expects 2 arguments");
        int64_t a = expect_int(args[0], "mod");
        int64_t b = expect_int(args[1], "mod");
        if (b == 0) die("modulo by zero");
        int64_t r = a % b;
        if (r != 0 && ((r < 0) != (b < 0))) r += b;
        return val_int(r);
    }
    case BI_LT:
        if (nargs != 2) die("< expects 2 arguments");
        return val_bool(ctx, expect_int(args[0], "<") < expect_int(args[1], "<"));
    case BI_GT:
        if (nargs != 2) die("> expects 2 arguments");
        return val_bool(ctx, expect_int(args[0], ">") > expect_int(args[1], ">"));
    case BI_LE:
        if (nargs != 2) die("<= expects 2 arguments");
        return val_bool(ctx, expect_int(args[0], "<=") <= expect_int(args[1], "<="));
    case BI_GE:
        if (nargs != 2) die(">= expects 2 arguments");
        return val_bool(ctx, expect_int(args[0], ">=") >= expect_int(args[1], ">="));
    case BI_NUM_EQ:
        if (nargs != 2) die("= expects 2 arguments");
        return val_bool(ctx, expect_int(args[0], "=") == expect_int(args[1], "="));

    case BI_CONS:
        if (nargs != 2) die("cons expects 2 arguments");
        return val_cons(ctx->arena, args[0], args[1]);
    case BI_CAR:
        if (nargs != 1) die("car expects 1 argument");
        if (args[0].tag == VAL_NIL) return val_nil();
        if (args[0].tag != VAL_CONS) die("car expects pair");
        return args[0].as.cons->car;
    case BI_CDR:
        if (nargs != 1) die("cdr expects 1 argument");
        if (args[0].tag == VAL_NIL) return val_nil();
        if (args[0].tag != VAL_CONS) die("cdr expects pair");
        return args[0].as.cons->cdr;
    case BI_CADR: {
        if (nargs != 1) die("cadr expects 1 argument");
        Val x = args[0];
        if (x.tag != VAL_CONS) return val_nil();
        x = x.as.cons->cdr;
        if (x.tag != VAL_CONS) return val_nil();
        return x.as.cons->car;
    }
    case BI_CDDR: {
        if (nargs != 1) die("cddr expects 1 argument");
        Val x = args[0];
        if (x.tag != VAL_CONS) return val_nil();
        x = x.as.cons->cdr;
        if (x.tag != VAL_CONS) return val_nil();
        return x.as.cons->cdr;
    }
    case BI_CAAR: {
        if (nargs != 1) die("caar expects 1 argument");
        Val x = args[0];
        if (x.tag != VAL_CONS) return val_nil();
        x = x.as.cons->car;
        if (x.tag != VAL_CONS) return val_nil();
        return x.as.cons->car;
    }
    case BI_CDAR: {
        if (nargs != 1) die("cdar expects 1 argument");
        Val x = args[0];
        if (x.tag != VAL_CONS) return val_nil();
        x = x.as.cons->car;
        if (x.tag != VAL_CONS) return val_nil();
        return x.as.cons->cdr;
    }
    case BI_LIST: {
        Val acc = val_nil();
        for (uint32_t i = nargs; i > 0; i--) {
            acc = val_cons(ctx->arena, args[i - 1u], acc);
        }
        return acc;
    }
    case BI_NULL:
    case BI_NOT:
        if (nargs != 1) die("null/not expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_NIL);
    case BI_PAIRP:
        if (nargs != 1) die("pairp expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_CONS);
    case BI_SYMBOLP:
        if (nargs != 1) die("symbolp expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_SYM);
    case BI_STRINGP:
        if (nargs != 1) die("stringp expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_STR);
    case BI_NUMBERP:
        if (nargs != 1) die("numberp expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_INT || args[0].tag == VAL_BIGINT);
    case BI_FUNCTIONP:
        if (nargs != 1) die("functionp expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_CLOSURE);
    case BI_VECP:
        if (nargs != 1) die("vecp expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_VEC);
    case BI_MAPP:
        if (nargs != 1) die("mapp expects 1 argument");
        return val_bool(ctx, args[0].tag == VAL_MAP);
    case BI_EQ:
        if (nargs != 2) die("eq expects 2 arguments");
        return val_bool(ctx, val_eq(args[0], args[1]));
    case BI_EQUAL:
        if (nargs != 2) die("equal expects 2 arguments");
        return val_bool(ctx, val_equal(args[0], args[1]));
    case BI_APPEND: {
        if (nargs == 0) return val_nil();
        Val acc = args[nargs - 1u];
        for (uint32_t i = nargs - 1u; i > 0; i--) {
            acc = list_append_two(ctx->arena, args[i - 1u], acc);
        }
        return acc;
    }
    case BI_REVERSE:
        if (nargs != 1) die("reverse expects 1 argument");
        return list_reverse(ctx->arena, args[0]);
    case BI_LENGTH:
        if (nargs != 1) die("length expects 1 argument");
        if (args[0].tag == VAL_VEC) return val_int((int64_t)args[0].as.vec->len);
        if (args[0].tag == VAL_STR) return val_int((int64_t)args[0].as.str->len);
        return val_int((int64_t)list_len(args[0]));
    case BI_NTH: {
        if (nargs != 2) die("nth expects 2 arguments");
        int64_t idx = expect_int(args[0], "nth");
        if (idx < 0) return val_nil();
        Val cur = args[1];
        while (idx > 0 && cur.tag == VAL_CONS) {
            cur = cur.as.cons->cdr;
            idx--;
        }
        return (cur.tag == VAL_CONS) ? cur.as.cons->car : val_nil();
    }
    case BI_ELT: {
        if (nargs != 2) die("elt expects 2 arguments");
        int64_t idx = expect_int(args[1], "elt");
        if (args[0].tag == VAL_VEC) {
            if (idx < 0 || (uint64_t)idx >= args[0].as.vec->len) return val_nil();
            return args[0].as.vec->items[idx];
        }
        if (idx < 0) return val_nil();
        Val cur = args[0];
        while (idx > 0 && cur.tag == VAL_CONS) {
            cur = cur.as.cons->cdr;
            idx--;
        }
        return (cur.tag == VAL_CONS) ? cur.as.cons->car : val_nil();
    }
    case BI_ASSOC: {
        if (nargs != 2) die("assoc expects 2 arguments");
        Val key = args[0];
        for (Val cur = args[1]; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
            Val entry = cur.as.cons->car;
            if (entry.tag == VAL_CONS && val_equal(entry.as.cons->car, key)) {
                return entry;
            }
        }
        return val_nil();
    }
    case BI_MEMBER: {
        if (nargs != 2) die("member expects 2 arguments");
        Val key = args[0];
        for (Val cur = args[1]; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
            if (val_equal(cur.as.cons->car, key)) return cur;
        }
        return val_nil();
    }
    case BI_STRING_LENGTH:
        if (nargs != 1) die("string-length expects 1 argument");
        return val_int((int64_t)expect_str(args[0], "string-length")->len);
    case BI_STRING_REF: {
        if (nargs != 2) die("string-ref expects 2 arguments");
        Str *s = expect_str(args[0], "string-ref");
        int64_t idx = expect_int(args[1], "string-ref");
        if (idx < 0) idx += (int64_t)s->len;
        if (idx < 0 || (uint64_t)idx >= s->len) die("string-ref out of bounds");
        return val_str(make_str(ctx->arena, s->data + idx, 1u));
    }
    case BI_SUBSTRING: {
        if (nargs != 3) die("substring expects 3 arguments");
        Str *s = expect_str(args[0], "substring");
        int64_t a = expect_int(args[1], "substring");
        int64_t b = expect_int(args[2], "substring");
        if (a < 0) a = 0;
        if (b > (int64_t)s->len) b = (int64_t)s->len;
        if (b < a) b = a;
        return val_str(make_str(ctx->arena, s->data + a, (size_t)(b - a)));
    }
    case BI_STRING_APPEND: {
        size_t total = 0;
        for (uint32_t i = 0; i < nargs; i++) {
            total += expect_str(args[i], "string-append")->len;
        }
        Str *out = (Str *)arena_alloc(ctx->arena, sizeof(Str) + total + 1u);
        size_t off = 0;
        for (uint32_t i = 0; i < nargs; i++) {
            Str *part = args[i].as.str;
            if (part->len > 0) {
                memcpy(out->data + off, part->data, part->len);
                off += part->len;
            }
        }
        out->data[total] = '\0';
        out->len = (uint32_t)total;
        out->hash = fnv1a_bytes(out->data, total);
        return val_str(out);
    }
    case BI_STRING_DOWNCASE: {
        if (nargs != 1) die("string-downcase expects 1 argument");
        Str *s = expect_str(args[0], "string-downcase");
        Str *out = (Str *)arena_alloc(ctx->arena, sizeof(Str) + s->len + 1u);
        for (uint32_t i = 0; i < s->len; i++) {
            out->data[i] = ascii_tolower((unsigned char)s->data[i]);
        }
        out->data[s->len] = '\0';
        out->len = s->len;
        out->hash = fnv1a_bytes(out->data, s->len);
        return val_str(out);
    }
    case BI_CHAR_CODE: {
        if (nargs != 1) die("char-code expects 1 argument");
        Str *s = expect_str(args[0], "char-code");
        if (s->len == 0) die("char-code on empty string");
        return val_int((int64_t)(unsigned char)s->data[0]);
    }
    case BI_CHAR_CODE_AT: {
        if (nargs != 2) die("char-code-at expects 2 arguments");
        Str *s = expect_str(args[0], "char-code-at");
        int64_t idx = expect_int(args[1], "char-code-at");
        if (idx < 0) idx += (int64_t)s->len;
        if (idx < 0 || (uint64_t)idx >= s->len) die("char-code-at out of bounds");
        return val_int((int64_t)(unsigned char)s->data[idx]);
    }
    case BI_SYMBOL_TO_STRING:
        if (nargs != 1 || args[0].tag != VAL_SYM) die("symbol-to-string expects symbol");
        return val_str(make_str(ctx->arena, args[0].as.sym->name, args[0].as.sym->len));
    case BI_STRING_TO_SYMBOL: {
        if (nargs != 1) die("string-to-symbol expects 1 argument");
        Str *s = expect_str(args[0], "string-to-symbol");
        return val_sym(symtab_intern_n(ctx->syms, s->data, s->len));
    }
    case BI_STRING_TO_NUMBER: {
        if (nargs != 1) die("string-to-number expects 1 argument");
        Str *s = expect_str(args[0], "string-to-number");
        char *endp = NULL;
        long long v = strtoll(s->data, &endp, 10);
        if (!endp || *endp != '\0') return val_nil();
        return val_int((int64_t)v);
    }
    case BI_NUMBER_TO_STRING: {
        if (nargs != 1) die("number-to-string expects 1 argument");
        if (args[0].tag == VAL_BIGINT) return val_str(args[0].as.str);
        int64_t v = expect_int(args[0], "number-to-string");
        char buf[32];
        int n = snprintf(buf, sizeof(buf), "%" PRId64, v);
        return val_str(make_str(ctx->arena, buf, (size_t)n));
    }
    case BI_MAKE_MAP:
        return val_map(map_make(ctx->arena));
    case BI_MAP_GET: {
        if (nargs < 2 || nargs > 3) die("map-get expects 2 or 3 arguments");
        Map *m = expect_map(args[0], "map-get");
        Val out = val_nil();
        if (map_get(m, args[1], &out)) return out;
        return (nargs == 3) ? args[2] : val_nil();
    }
    case BI_MAP_PUT: {
        if (nargs != 3) die("map-put expects 3 arguments");
        Map *m = expect_map(args[0], "map-put");
        return val_map(map_put(ctx->arena, m, args[1], args[2]));
    }
    case BI_MAP_LEN:
        if (nargs != 1) die("map-len expects 1 argument");
        return val_int((int64_t)expect_map(args[0], "map-len")->len);
    case BI_MAP_HAS: {
        if (nargs != 2) die("map-has expects 2 arguments");
        Map *m = expect_map(args[0], "map-has");
        Val dummy = val_nil();
        return val_bool(ctx, map_get(m, args[1], &dummy));
    }
    case BI_FUNCALL:
        if (nargs < 1) die("funcall expects at least 1 argument");
        return call_callable(ctx, args[0], args + 1, nargs - 1u);
    case BI_APPLY: {
        if (nargs < 2) die("apply expects at least 2 arguments");
        Val last = args[nargs - 1u];
        uint32_t tail_len = (uint32_t)list_len(last);
        uint32_t total = (nargs - 2u) + tail_len;
        Val stack_a[16];
        Val *a = (total <= 16u) ? stack_a : (Val *)xmalloc(total * sizeof(Val));
        uint32_t k = 0;
        for (uint32_t i = 1; i + 1u < nargs; i++) a[k++] = args[i];
        for (Val cur = last; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
            a[k++] = cur.as.cons->car;
        }
        Val res = call_callable(ctx, args[0], a, total);
        if (a != stack_a) free(a);
        return res;
    }
    case BI_VEC: {
        Vec *vec = (Vec *)arena_alloc(ctx->arena, sizeof(Vec) + (size_t)nargs * sizeof(Val));
        vec->len = nargs;
        if (nargs > 0) memcpy(vec->items, args, (size_t)nargs * sizeof(Val));
        return val_vec(vec);
    }
    case BI_VEC_REF: {
        if (nargs != 2 || args[0].tag != VAL_VEC) die("vec-ref expects (vec idx)");
        int64_t idx = expect_int(args[1], "vec-ref");
        if (idx < 0 || (uint64_t)idx >= args[0].as.vec->len) die("vec-ref out of bounds");
        return args[0].as.vec->items[idx];
    }
    case BI_VEC_LEN:
        if (nargs != 1 || args[0].tag != VAL_VEC) die("vec-len expects vec");
        return val_int((int64_t)args[0].as.vec->len);
    case BI_PRINT: {
        if (nargs != 1) die("print expects 1 argument");
        if (args[0].tag == VAL_STR) {
            puts(args[0].as.str->data);
        } else {
            CharBuf cb;
            cbuf_init(&cb, 64u);
            format_sexp(&cb, args[0]);
            cbuf_push(&cb, '\0');
            puts(cb.data);
            cbuf_free(&cb);
        }
        return val_nil();
    }
    case BI_ERROR:
        if (nargs >= 1 && args[0].tag == VAL_STR) die("lisp error: %s", args[0].as.str->data);
        die("lisp error");
        return val_nil();
    default:
        die("unimplemented builtin %d", (int)bi);
        return val_nil();
    }
}

/* Tail-call-optimized evaluator loop (O(1) C stack across arbitrary tail depth) */
static Val eval_expr(EvalCtx *ctx, Val expr, Env *env) {
    for (;;) {
        switch (expr.tag) {
        case VAL_NIL:
        case VAL_INT:
        case VAL_BIGINT:
        case VAL_STR:
        case VAL_VEC:
        case VAL_CLOSURE:
        case VAL_MAP:
            return expr;

        case VAL_SYM: {
            Sym *s = expr.as.sym;
            if (s == ctx->sym_t) return val_sym(ctx->sym_t);
            if (s == ctx->sym_nil) return val_nil();
            for (Env *e = env; e != NULL; e = e->parent) {
                for (uint32_t i = 0; i < e->n; i++) {
                    if (e->syms[i] == s) return e->vals[i];
                }
            }
            if (s->defun || s->builtin != BI_NONE) {
                return val_sym(s);
            }
            die("unbound variable: %s", s->name);
            return val_nil();
        }

        case VAL_CONS:
            break;
        }

        Val head = expr.as.cons->car;
        Val args = expr.as.cons->cdr;

        if (head.tag == VAL_SYM) {
            Sym *hs = head.as.sym;
            if (hs->special != SP_NONE) {
                switch ((SpecialKind)hs->special) {
                case SP_QUOTE:
                    return (args.tag == VAL_CONS) ? args.as.cons->car : val_nil();

                case SP_IF: {
                    if (args.tag != VAL_CONS) return val_nil();
                    Val cond = eval_expr(ctx, args.as.cons->car, env);
                    Val r1 = args.as.cons->cdr;
                    if (r1.tag != VAL_CONS) return val_nil();
                    if (cond.tag != VAL_NIL) {
                        expr = r1.as.cons->car;
                        continue; /* TCO */
                    }
                    Val r2 = r1.as.cons->cdr;
                    if (r2.tag != VAL_CONS) return val_nil();
                    expr = r2.as.cons->car;
                    continue; /* TCO */
                }

                case SP_PROGN:
                    expr = eval_body_to_tail(ctx, args, env);
                    continue; /* TCO */

                case SP_AND: {
                    if (args.tag != VAL_CONS) return val_sym(ctx->sym_t);
                    while (args.as.cons->cdr.tag == VAL_CONS) {
                        Val v = eval_expr(ctx, args.as.cons->car, env);
                        if (v.tag == VAL_NIL) return val_nil();
                        args = args.as.cons->cdr;
                    }
                    expr = args.as.cons->car;
                    continue; /* TCO */
                }

                case SP_OR: {
                    if (args.tag != VAL_CONS) return val_nil();
                    while (args.as.cons->cdr.tag == VAL_CONS) {
                        Val v = eval_expr(ctx, args.as.cons->car, env);
                        if (v.tag != VAL_NIL) return v;
                        args = args.as.cons->cdr;
                    }
                    expr = args.as.cons->car;
                    continue; /* TCO */
                }

                case SP_COND: {
                    Val matched_body = val_nil();
                    bool found = false;
                    for (Val cl = args; cl.tag == VAL_CONS; cl = cl.as.cons->cdr) {
                        Val clause = cl.as.cons->car;
                        if (clause.tag != VAL_CONS) continue;
                        Val test = eval_expr(ctx, clause.as.cons->car, env);
                        if (test.tag != VAL_NIL) {
                            Val rest = clause.as.cons->cdr;
                            if (rest.tag != VAL_CONS) return test;
                            matched_body = rest;
                            found = true;
                            break;
                        }
                    }
                    if (!found) return val_nil();
                    expr = eval_body_to_tail(ctx, matched_body, env);
                    continue; /* TCO */
                }

                case SP_LET: {
                    if (args.tag != VAL_CONS) return val_nil();
                    Val bindings = args.as.cons->car;
                    Val body = args.as.cons->cdr;
                    uint32_t nb = (uint32_t)list_len(bindings);
                    Env *nenv = env;
                    if (nb > 0) {
                        Sym **bsym = (Sym **)arena_alloc(ctx->arena, (size_t)nb * sizeof(Sym *));
                        Env *frame = (Env *)arena_alloc(
                            ctx->arena, sizeof(Env) + (size_t)nb * sizeof(Val));
                        frame->parent = env;
                        frame->syms = bsym;
                        frame->n = nb;
                        uint32_t i = 0;
                        for (Val b = bindings; b.tag == VAL_CONS; b = b.as.cons->cdr) {
                            Val pair = b.as.cons->car;
                            if (pair.tag != VAL_CONS || pair.as.cons->car.tag != VAL_SYM) {
                                die("invalid let binding");
                            }
                            bsym[i] = pair.as.cons->car.as.sym;
                            Val init = (pair.as.cons->cdr.tag == VAL_CONS)
                                       ? pair.as.cons->cdr.as.cons->car
                                       : val_nil();
                            frame->vals[i] = eval_expr(ctx, init, env);
                            i++;
                        }
                        nenv = frame;
                    }
                    env = nenv;
                    expr = eval_body_to_tail(ctx, body, env);
                    continue; /* TCO */
                }

                case SP_LET_STAR: {
                    if (args.tag != VAL_CONS) return val_nil();
                    Val bindings = args.as.cons->car;
                    Val body = args.as.cons->cdr;
                    Env *cur_env = env;
                    for (Val b = bindings; b.tag == VAL_CONS; b = b.as.cons->cdr) {
                        Val pair = b.as.cons->car;
                        if (pair.tag != VAL_CONS || pair.as.cons->car.tag != VAL_SYM) {
                            die("invalid let* binding");
                        }
                        Sym **bsym = (Sym **)arena_alloc(ctx->arena, sizeof(Sym *));
                        bsym[0] = pair.as.cons->car.as.sym;
                        Val init = (pair.as.cons->cdr.tag == VAL_CONS)
                                   ? pair.as.cons->cdr.as.cons->car
                                   : val_nil();
                        Val v = eval_expr(ctx, init, cur_env);
                        cur_env = make_env_frame(ctx->arena, cur_env, bsym, &v, 1u);
                    }
                    env = cur_env;
                    expr = eval_body_to_tail(ctx, body, env);
                    continue; /* TCO */
                }

                case SP_LAMBDA: {
                    if (args.tag != VAL_CONS) die("invalid lambda");
                    Closure *cl = (Closure *)arena_alloc(ctx->arena, sizeof(Closure));
                    cl->params = collect_param_syms(ctx->arena, args.as.cons->car, &cl->nparams);
                    cl->body = args.as.cons->cdr;
                    cl->env = env;
                    return val_closure(cl);
                }

                case SP_DEFUN:
                case SP_DEFUN_LOCAL: {
                    if (args.tag != VAL_CONS || args.as.cons->car.tag != VAL_SYM ||
                        args.as.cons->cdr.tag != VAL_CONS) {
                        die("invalid defun");
                    }
                    Sym *fname = args.as.cons->car.as.sym;
                    Val r2 = args.as.cons->cdr;
                    Defun *d = (Defun *)arena_alloc(ctx->arena, sizeof(Defun));
                    d->name = fname;
                    d->params = collect_param_syms(ctx->arena, r2.as.cons->car, &d->nparams);
                    d->body = r2.as.cons->cdr;
                    fname->defun = d;
                    return val_sym(fname);
                }

                default:
                    die("unsupported special form in evaluator: %s", hs->name);
                }
            }

            /* Fast-path tail-call for top-level defun */
            if (hs->defun != NULL) {
                Defun *d = hs->defun;
                uint32_t nargs = d->nparams;
                if (nargs == 0) {
                    if (args.tag != VAL_NIL) {
                        die("function '%s' expects 0 args", hs->name);
                    }
                    env = NULL;
                    expr = eval_body_to_tail(ctx, d->body, env);
                    continue; /* TCO */
                }
                Env *frame = (Env *)arena_alloc(
                    ctx->arena, sizeof(Env) + (size_t)nargs * sizeof(Val));
                frame->parent = NULL;
                frame->syms = d->params;
                frame->n = nargs;
                uint32_t i = 0;
                for (Val cur = args; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
                    if (i >= nargs) die("too many args to '%s'", hs->name);
                    frame->vals[i++] = eval_expr(ctx, cur.as.cons->car, env);
                }
                if (i != nargs) die("too few args to '%s'", hs->name);
                env = frame;
                expr = eval_body_to_tail(ctx, d->body, env);
                continue; /* TCO */
            }

            /* Tail-call-optimized funcall */
            if (hs->builtin == BI_FUNCALL) {
                if (args.tag != VAL_CONS) die("funcall expects at least 1 argument");
                Val fn = eval_expr(ctx, args.as.cons->car, env);
                Val fargs = args.as.cons->cdr;
                if (fn.tag == VAL_CLOSURE) {
                    Closure *cl = fn.as.cl;
                    uint32_t nargs = cl->nparams;
                    Env *nenv = cl->env;
                    if (nargs > 0) {
                        Env *frame = (Env *)arena_alloc(
                            ctx->arena, sizeof(Env) + (size_t)nargs * sizeof(Val));
                        frame->parent = cl->env;
                        frame->syms = cl->params;
                        frame->n = nargs;
                        uint32_t i = 0;
                        for (Val cur = fargs; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
                            if (i >= nargs) die("too many args in funcall");
                            frame->vals[i++] = eval_expr(ctx, cur.as.cons->car, env);
                        }
                        if (i != nargs) die("too few args in funcall");
                        nenv = frame;
                    } else if (fargs.tag != VAL_NIL) {
                        die("too many args in funcall");
                    }
                    env = nenv;
                    expr = eval_body_to_tail(ctx, cl->body, env);
                    continue; /* TCO */
                }
                if (fn.tag == VAL_SYM && fn.as.sym->defun != NULL) {
                    Defun *d = fn.as.sym->defun;
                    uint32_t nargs = d->nparams;
                    Env *nenv = NULL;
                    if (nargs > 0) {
                        Env *frame = (Env *)arena_alloc(
                            ctx->arena, sizeof(Env) + (size_t)nargs * sizeof(Val));
                        frame->parent = NULL;
                        frame->syms = d->params;
                        frame->n = nargs;
                        uint32_t i = 0;
                        for (Val cur = fargs; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
                            if (i >= nargs) die("too many args in funcall");
                            frame->vals[i++] = eval_expr(ctx, cur.as.cons->car, env);
                        }
                        if (i != nargs) die("too few args in funcall");
                        nenv = frame;
                    }
                    env = nenv;
                    expr = eval_body_to_tail(ctx, d->body, env);
                    continue; /* TCO */
                }
                /* Fallback: builtin passed to funcall */
                uint32_t nargs = (uint32_t)list_len(fargs);
                Val stack_a[16];
                Val *a = (nargs <= 16u) ? stack_a : (Val *)xmalloc(nargs * sizeof(Val));
                uint32_t i = 0;
                for (Val cur = fargs; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
                    a[i++] = eval_expr(ctx, cur.as.cons->car, env);
                }
                Val res = call_callable(ctx, fn, a, nargs);
                if (a != stack_a) free(a);
                return res;
            }

            /* Direct builtin call with stack arg buffer (zero heap alloc) */
            if (hs->builtin != BI_NONE) {
                Val stack_a[16];
                uint32_t nargs = 0;
                for (Val cur = args; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) nargs++;
                Val *a = (nargs <= 16u) ? stack_a : (Val *)xmalloc(nargs * sizeof(Val));
                uint32_t i = 0;
                for (Val cur = args; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
                    a[i++] = eval_expr(ctx, cur.as.cons->car, env);
                }
                Val res = call_builtin(ctx, (BuiltinId)hs->builtin, a, nargs);
                if (a != stack_a) free(a);
                return res;
            }
        }

        /* General callable expression in head position */
        Val fn = eval_expr(ctx, head, env);
        if (fn.tag == VAL_CLOSURE) {
            Closure *cl = fn.as.cl;
            uint32_t nargs = cl->nparams;
            Env *nenv = cl->env;
            if (nargs > 0) {
                Env *frame = (Env *)arena_alloc(
                    ctx->arena, sizeof(Env) + (size_t)nargs * sizeof(Val));
                frame->parent = cl->env;
                frame->syms = cl->params;
                frame->n = nargs;
                uint32_t i = 0;
                for (Val cur = args; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
                    if (i >= nargs) die("too many args to closure");
                    frame->vals[i++] = eval_expr(ctx, cur.as.cons->car, env);
                }
                if (i != nargs) die("too few args to closure");
                nenv = frame;
            }
            env = nenv;
            expr = eval_body_to_tail(ctx, cl->body, env);
            continue; /* TCO */
        }
        uint32_t nargs = (uint32_t)list_len(args);
        Val stack_a[16];
        Val *a = (nargs <= 16u) ? stack_a : (Val *)xmalloc(nargs * sizeof(Val));
        uint32_t i = 0;
        for (Val cur = args; cur.tag == VAL_CONS; cur = cur.as.cons->cdr) {
            a[i++] = eval_expr(ctx, cur.as.cons->car, env);
        }
        Val res = call_callable(ctx, fn, a, nargs);
        if (a != stack_a) free(a);
        return res;
    }
}

static int cmd_eval_symbolic(const char *path) {
    Arena arena;
    arena_init(&arena, 2u * 1024u * 1024u);
    SymTable syms;
    symtab_init(&syms, &arena, 1024u);

    /* Register special forms & evaluator builtins */
    size_t nsp = sizeof(ALIEN_SPECIALS) / sizeof(ALIEN_SPECIALS[0]);
    for (size_t i = 0; i < nsp; i++) {
        Sym *s = symtab_intern(&syms, ALIEN_SPECIALS[i].name);
        s->flags |= SYM_SPECIAL;
        s->special = (uint16_t)ALIEN_SPECIALS[i].kind;
    }
    size_t nbi = sizeof(EVAL_BUILTINS) / sizeof(EVAL_BUILTINS[0]);
    for (size_t i = 0; i < nbi; i++) {
        Sym *s = symtab_intern(&syms, EVAL_BUILTINS[i].name);
        s->flags |= SYM_BUILTIN;
        s->builtin = (uint16_t)EVAL_BUILTINS[i].id;
    }

    EvalCtx ctx;
    ctx.arena = &arena;
    ctx.syms = &syms;
    ctx.sym_t = symtab_intern(&syms, "t");
    ctx.sym_nil = symtab_intern(&syms, "nil");

    Parser parser;
    parser_init(&parser, &arena, &syms);

    size_t src_len = 0;
    char *src = read_entire_file(path, &src_len, NULL);
    size_t nforms = 0;
    Val *forms = parse_all(&parser, src, src_len, &nforms);

    for (size_t i = 0; i < nforms; i++) {
        (void)eval_expr(&ctx, forms[i], NULL);
    }

    Sym *entry = symtab_intern(&syms, "bench-main");
    if (!entry->defun) die("bench-main not defined in '%s'", path);
    Val call_form = val_cons(&arena, val_sym(entry), val_nil());
    Val result = eval_expr(&ctx, call_form, NULL);

    CharBuf out;
    cbuf_init(&out, 128u);
    format_sexp(&out, result);
    cbuf_push(&out, '\0');
    printf("EVAL %s\n", out.data);

    cbuf_free(&out);
    free(src);
    parser_free(&parser);
    symtab_free(&syms);
    arena_free(&arena);
    return 0;
}

/* =========================================================================
 * 8. Workload 3: parallel-batch <repo-root> <workers>
 * ========================================================================= */

#define PAR_FILE_COUNT 18

static const char *const PAR_FILES[PAR_FILE_COUNT] = {
    "src/xa_ir_asm.aln",
    "src/xa_stdlib.aln",
    "src/xa_stdlib_embed.aln",
    "src/xa_air.aln",
    "src/xa_air_lower.aln",
    "src/xa_air_rt_w1_data.aln",
    "src/xa_be_x64.aln",
    "src/xa_be_a64.aln",
    "src/xa_comp_mac.aln",
    "src/xa_comp_traits.aln",
    "src/xa_comp_types.aln",
    "src/xa_comp_o2.aln",
    "src/xa_comp_caps.aln",
    "src/xa_comp_mod.aln",
    "tools/xa_cli.aln",
    "tools/xa_xao_linker.aln",
    "tools/xa_eval_ext.aln",
    "tools/xa_self_test.aln"
};

#define PAR_TOTAL_JOBS (PAR_FILE_COUNT * 4)

typedef struct ParShared {
    char *paths[PAR_FILE_COUNT];
    _Atomic int next_job;
} ParShared;

typedef struct ParWorker {
    ParShared *shared;
    int64_t defuns;
    int64_t forms;
    int64_t nodes;
} ParWorker;

static void *par_worker_main(void *arg) {
    ParWorker *w = (ParWorker *)arg;
    ParShared *sh = w->shared;

    Arena arena;
    arena_init(&arena, 1024u * 1024u);
    SymTable syms;
    symtab_init(&syms, &arena, 4096u);
    Parser parser;
    parser_init(&parser, &arena, &syms);

    CharBuf filebuf;
    cbuf_init(&filebuf, 64u * 1024u);

    int64_t defuns = 0;
    int64_t forms = 0;
    int64_t nodes = 0;

    for (;;) {
        int job = atomic_fetch_add_explicit(&sh->next_job, 1, memory_order_relaxed);
        if (job >= PAR_TOTAL_JOBS) break;

        arena_reset(&arena);
        symtab_reset(&syms);
        parser_rebind_syms(&parser);
        Sym *sym_defun = symtab_intern(&syms, "defun");
        Sym *sym_defun_local = symtab_intern(&syms, "defun-local");
        Sym *sym_def = symtab_intern(&syms, "def");
        Sym *sym_def_local = symtab_intern(&syms, "def-");

        size_t src_len = 0;
        char *src = read_entire_file(sh->paths[job % PAR_FILE_COUNT], &src_len, &filebuf);
        size_t nf = 0;
        Val *parsed = parse_all(&parser, src, src_len, &nf);

        forms += (int64_t)nf;
        for (size_t i = 0; i < nf; i++) {
            Val f = parsed[i];
            nodes += count_nodes(f);
            if (f.tag == VAL_CONS && f.as.cons->car.tag == VAL_SYM) {
                Sym *h = f.as.cons->car.as.sym;
                if (h == sym_defun || h == sym_defun_local || h == sym_def || h == sym_def_local) {
                    defuns++;
                }
            }
        }
    }

    w->defuns = defuns;
    w->forms = forms;
    w->nodes = nodes;

    cbuf_free(&filebuf);
    parser_free(&parser);
    symtab_free(&syms);
    arena_free(&arena);
    return NULL;
}

static int cmd_parallel_batch(const char *repo_root, int workers) {
    if (workers < 1) workers = 1;
    if (workers > PAR_TOTAL_JOBS) workers = PAR_TOTAL_JOBS;

    ParShared shared;
    atomic_init(&shared.next_job, 0);

    size_t rlen = strlen(repo_root);
    while (rlen > 1u && repo_root[rlen - 1u] == '/') rlen--;

    for (int i = 0; i < PAR_FILE_COUNT; i++) {
        size_t plen = strlen(PAR_FILES[i]);
        char *full = (char *)xmalloc(rlen + 1u + plen + 1u);
        memcpy(full, repo_root, rlen);
        full[rlen] = '/';
        memcpy(full + rlen + 1u, PAR_FILES[i], plen + 1u);
        shared.paths[i] = full;
    }

    pthread_t *threads = (pthread_t *)xmalloc((size_t)workers * sizeof(pthread_t));
    ParWorker *wdata = (ParWorker *)xcalloc((size_t)workers, sizeof(ParWorker));

    for (int i = 0; i < workers; i++) {
        wdata[i].shared = &shared;
        int rc = pthread_create(&threads[i], NULL, par_worker_main, &wdata[i]);
        if (rc != 0) die("pthread_create failed: %s", strerror(rc));
    }

    int64_t total_defuns = 0;
    int64_t total_forms = 0;
    int64_t total_nodes = 0;
    for (int i = 0; i < workers; i++) {
        int rc = pthread_join(threads[i], NULL);
        if (rc != 0) die("pthread_join failed: %s", strerror(rc));
        total_defuns += wdata[i].defuns;
        total_forms += wdata[i].forms;
        total_nodes += wdata[i].nodes;
    }

    printf("PAR files=%d defuns=%" PRId64 " forms=%" PRId64 " nodes=%" PRId64 "\n",
           PAR_TOTAL_JOBS, total_defuns, total_forms, total_nodes);

    free(wdata);
    free(threads);
    for (int i = 0; i < PAR_FILE_COUNT; i++) free(shared.paths[i]);
    return 0;
}

/* =========================================================================
 * 9. Workload 4: live-codegen <n-funcs> <iters-per-func>
 * ========================================================================= */

typedef int64_t (*GenFn)(int64_t);

static int run_gcc_shared(const char *src_path, const char *so_path) {
    pid_t pid = fork();
    if (pid < 0) return -1;
    if (pid == 0) {
        char *argv[] = {
            "gcc", "-O2", "-shared", "-fPIC",
            (char *)src_path, "-o", (char *)so_path, NULL
        };
        execvp("gcc", argv);
        _exit(127);
    }
    int status = 0;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) return -1;
    }
    if (WIFEXITED(status) && WEXITSTATUS(status) == 0) return 0;
    return -1;
}

static int cmd_live_codegen(int64_t n_funcs, int64_t iters) {
    long pid = (long)getpid();
    int64_t checksum = 0;

    for (int64_t k = 0; k < n_funcs; k++) {
        char src_path[128];
        char so_path[128];
        char fn_name[64];

        snprintf(src_path, sizeof(src_path), "/tmp/ma_c_gen_%ld_%" PRId64 ".c", pid, k);
        snprintf(so_path, sizeof(so_path), "/tmp/ma_c_gen_%ld_%" PRId64 ".so", pid, k);
        snprintf(fn_name, sizeof(fn_name), "gen_fn_%" PRId64, k);

        FILE *fp = fopen(src_path, "wb");
        if (!fp) die("cannot create '%s': %s", src_path, strerror(errno));

        fprintf(fp,
                "#include <stdint.h>\n"
                "int64_t %s(int64_t n) {\n"
                "    int64_t acc = %" PRId64 ";\n"
                "    int64_t m = %" PRId64 ";\n"
                "    int64_t c = %" PRId64 ";\n"
                "    int64_t d = %" PRId64 ";\n"
                "    for (int64_t i = 0; i < n; i++) {\n"
                "        if (acc %% d == 0) {\n"
                "            acc = (acc * m + c + i * 3) %% 1048576;\n"
                "        } else {\n"
                "            acc = (acc * (m + 2) + c + i) %% 1048576;\n"
                "        }\n"
                "    }\n"
                "    return acc;\n"
                "}\n",
                fn_name, k + 7, k * 7 + 13, k * 11 + 31, k + 3);
        if (fclose(fp) != 0) {
            unlink(src_path);
            die("failed writing '%s'", src_path);
        }

        if (run_gcc_shared(src_path, so_path) != 0) {
            unlink(src_path);
            unlink(so_path);
            die("gcc compilation failed for '%s'", src_path);
        }

        void *handle = dlopen(so_path, RTLD_NOW | RTLD_LOCAL);
        if (!handle) {
            const char *err = dlerror();
            unlink(src_path);
            unlink(so_path);
            die("dlopen failed for '%s': %s", so_path, err ? err : "unknown error");
        }

        dlerror();
        void *sym = dlsym(handle, fn_name);
        const char *derr = dlerror();
        if (derr != NULL || sym == NULL) {
            dlclose(handle);
            unlink(src_path);
            unlink(so_path);
            die("dlsym failed for '%s': %s", fn_name, derr ? derr : "null symbol");
        }

        GenFn fn = NULL;
        memcpy(&fn, &sym, sizeof(fn));
        checksum += fn(iters);

        dlclose(handle);
        unlink(src_path);
        unlink(so_path);
    }

    printf("CODEGEN n=%" PRId64 " checksum=%" PRId64 "\n", n_funcs, checksum);
    return 0;
}

/* =========================================================================
 * 10. CLI Entrypoint
 * ========================================================================= */

static int64_t parse_cli_int64(const char *s, const char *label) {
    char *endp = NULL;
    errno = 0;
    long long v = strtoll(s, &endp, 10);
    if (errno != 0 || !endp || *endp != '\0' || s[0] == '\0') {
        die("invalid integer for %s: '%s'", label, s);
    }
    return (int64_t)v;
}

static void usage(void) {
    fprintf(stderr,
            "Usage:\n"
            "  mini_alien parse-audit <aln-file>\n"
            "  mini_alien eval-symbolic <bench/workload_eval.aln>\n"
            "  mini_alien parallel-batch <repo-root> <workers>\n"
            "  mini_alien live-codegen <n-funcs> <iters-per-func>\n");
    exit(2);
}

int main(int argc, char **argv) {
    if (argc < 2) usage();
    const char *cmd = argv[1];

    if (strcmp(cmd, "parse-audit") == 0) {
        if (argc != 3) usage();
        return cmd_parse_audit(argv[2]);
    }
    if (strcmp(cmd, "eval-symbolic") == 0) {
        if (argc != 3) usage();
        return cmd_eval_symbolic(argv[2]);
    }
    if (strcmp(cmd, "parallel-batch") == 0) {
        if (argc != 4) usage();
        int64_t workers = parse_cli_int64(argv[3], "workers");
        return cmd_parallel_batch(argv[2], (int)workers);
    }
    if (strcmp(cmd, "live-codegen") == 0) {
        if (argc != 4) usage();
        int64_t n_funcs = parse_cli_int64(argv[2], "n-funcs");
        int64_t iters = parse_cli_int64(argv[3], "iters-per-func");
        if (n_funcs < 0 || iters < 0) die("n-funcs and iters-per-func must be non-negative");
        return cmd_live_codegen(n_funcs, iters);
    }

    usage();
    return 2;
}
