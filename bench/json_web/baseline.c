/* C comparator for bench/json_web: a handwritten libc-only JSON parser and serializer for the json and jsonl
 * workloads (no third-party library such as yyjson is assumed to be installed). Values parse into a compact
 * arena tree (16-byte nodes, contiguous children, strings borrowed from the input unless they hold escapes,
 * UTF-8 validated); doubles print in their shortest round-trip form via %.15g/%.16g/%.17g with a strtod check.
 * Usage: baseline WORK INPUT [VERIFY_FILE] */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { J_NULL, J_FALSE, J_TRUE, J_INT, J_DBL, J_STR, J_ARR, J_OBJ };

typedef struct Node Node;
struct Node {
    uint32_t kind, len; /* len: string bytes, array items, or object members (2*len kids) */
    union { int64_t i; double d; const char *s; Node *kids; } u;
};

static void fail(const char *why) {
    fprintf(stderr, "json_web c: %s\n", why);
    exit(2);
}

/* Bump arena in 1 MiB chunks, reset between JSONL records. */
typedef struct Chunk { struct Chunk *next; size_t used, cap; char data[]; } Chunk;
static Chunk *arena;

static void *alloc(size_t n) {
    n = (n + 15) & ~(size_t)15;
    if (!arena || arena->used + n > arena->cap) {
        size_t cap = n > (1u << 20) ? n : (1u << 20);
        Chunk *c = malloc(sizeof(Chunk) + cap);
        if (!c) fail("out of memory");
        c->next = arena;
        c->used = 0;
        c->cap = cap;
        arena = c;
    }
    void *p = arena->data + arena->used;
    arena->used += n;
    return p;
}

/* Releases every arena chunk and the scratch stack before exit (keeps leak checkers quiet). */
static void release_all(void);

static void arena_reset(void) {
    while (arena && arena->next) {
        Chunk *n = arena->next;
        free(arena);
        arena = n;
    }
    if (arena) arena->used = 0;
}

/* Scratch stack of finished children; a container copies its run out when it closes. */
static Node *stack;
static size_t sp, scap;

static void release_all(void) {
    while (arena) {
        Chunk *n = arena->next;
        free(arena);
        arena = n;
    }
    free(stack);
    stack = NULL;
    sp = scap = 0;
}

static void push(Node n) {
    if (sp == scap) {
        scap = scap ? scap * 2 : 4096;
        stack = realloc(stack, scap * sizeof(Node));
        if (!stack) fail("out of memory");
    }
    stack[sp++] = n;
}

typedef struct { const unsigned char *p, *end; } P;

static void ws(P *s) {
    while (s->p < s->end && (*s->p == ' ' || *s->p == '\n' || *s->p == '\t' || *s->p == '\r')) s->p++;
}

static int hex4(const unsigned char *p) {
    int v = 0;
    for (int i = 0; i < 4; i++) {
        int c = p[i], d;
        if (c >= '0' && c <= '9') d = c - '0';
        else if (c >= 'a' && c <= 'f') d = c - 'a' + 10;
        else if (c >= 'A' && c <= 'F') d = c - 'A' + 10;
        else return -1;
        v = v << 4 | d;
    }
    return v;
}

/* Length of one valid non-ASCII UTF-8 scalar at p, or 0. */
static int utf8_len(const unsigned char *p, const unsigned char *end) {
    unsigned c = p[0];
    if (c >= 0xC2 && c <= 0xDF) return end - p >= 2 && (p[1] & 0xC0) == 0x80 ? 2 : 0;
    if (c >= 0xE0 && c <= 0xEF) {
        unsigned lo = c == 0xE0 ? 0xA0 : 0x80, hi = c == 0xED ? 0x9F : 0xBF;
        return end - p >= 3 && p[1] >= lo && p[1] <= hi && (p[2] & 0xC0) == 0x80 ? 3 : 0;
    }
    if (c >= 0xF0 && c <= 0xF4) {
        unsigned lo = c == 0xF0 ? 0x90 : 0x80, hi = c == 0xF4 ? 0x8F : 0xBF;
        return end - p >= 4 && p[1] >= lo && p[1] <= hi && (p[2] & 0xC0) == 0x80 && (p[3] & 0xC0) == 0x80 ? 4 : 0;
    }
    return 0;
}

static unsigned char *put_utf8(unsigned char *o, unsigned cp) {
    if (cp < 0x80) *o++ = (unsigned char)cp;
    else if (cp < 0x800) { *o++ = 0xC0 | cp >> 6; *o++ = 0x80 | (cp & 63); }
    else if (cp < 0x10000) { *o++ = 0xE0 | cp >> 12; *o++ = 0x80 | (cp >> 6 & 63); *o++ = 0x80 | (cp & 63); }
    else { *o++ = 0xF0 | cp >> 18; *o++ = 0x80 | (cp >> 12 & 63); *o++ = 0x80 | (cp >> 6 & 63); *o++ = 0x80 | (cp & 63); }
    return o;
}

/* Parses a string after its opening quote: borrowed when escape-free, else decoded into the arena. */
static Node string_node(P *s) {
    const unsigned char *start = s->p, *q = s->p;
    for (;;) {
        if (q >= s->end) fail("unterminated string");
        unsigned c = *q;
        if (c == '"') {
            s->p = q + 1;
            return (Node){J_STR, (uint32_t)(q - start), {.s = (const char *)start}};
        }
        if (c == '\\') break;
        if (c < 0x20) fail("control character in string");
        if (c < 0x80) q++;
        else {
            int k = utf8_len(q, s->end);
            if (!k) fail("invalid UTF-8");
            q += k;
        }
    }
    unsigned char *buf = alloc((size_t)(s->end - start)), *o = buf;
    memcpy(o, start, (size_t)(q - start));
    o += q - start;
    for (;;) {
        if (q >= s->end) fail("unterminated string");
        unsigned c = *q;
        if (c == '"') break;
        if (c == '\\') {
            if (q + 1 >= s->end) fail("bad escape");
            unsigned e = q[1];
            q += 2;
            switch (e) {
                case '"': *o++ = '"'; break;
                case '\\': *o++ = '\\'; break;
                case '/': *o++ = '/'; break;
                case 'b': *o++ = '\b'; break;
                case 'f': *o++ = '\f'; break;
                case 'n': *o++ = '\n'; break;
                case 'r': *o++ = '\r'; break;
                case 't': *o++ = '\t'; break;
                case 'u': {
                    if (s->end - q < 4) fail("bad \\u escape");
                    int u = hex4(q);
                    q += 4;
                    if (u < 0) fail("bad \\u escape");
                    if (u >= 0xD800 && u <= 0xDBFF) {
                        if (s->end - q < 6 || q[0] != '\\' || q[1] != 'u') fail("lone surrogate");
                        int l = hex4(q + 2);
                        if (l < 0xDC00 || l > 0xDFFF) fail("bad low surrogate");
                        q += 6;
                        u = 0x10000 + ((u - 0xD800) << 10) + (l - 0xDC00);
                    } else if (u >= 0xDC00 && u <= 0xDFFF) fail("lone surrogate");
                    o = put_utf8(o, (unsigned)u);
                    break;
                }
                default: fail("bad escape");
            }
        } else if (c < 0x20) fail("control character in string");
        else if (c < 0x80) *o++ = (unsigned char)*q++;
        else {
            int k = utf8_len(q, s->end);
            if (!k) fail("invalid UTF-8");
            memcpy(o, q, (size_t)k);
            o += k;
            q += k;
        }
    }
    s->p = q + 1;
    return (Node){J_STR, (uint32_t)(o - buf), {.s = (const char *)buf}};
}

static Node number_node(P *s) {
    const unsigned char *b = s->p, *q = s->p;
    int neg = *q == '-';
    if (neg) q++;
    if (q >= s->end || *q < '0' || *q > '9') fail("bad number");
    if (*q == '0' && q + 1 < s->end && q[1] >= '0' && q[1] <= '9') fail("leading zero");
    int64_t v = 0;
    const unsigned char *d0 = q;
    /* Only the first 18 digits accumulate (no int64_t overflow); longer integers take the strtod path below. */
    for (; q < s->end && *q >= '0' && *q <= '9'; q++)
        if (q - d0 < 18) v = v * 10 + (*q - '0');
    if ((q >= s->end || (*q != '.' && *q != 'e' && *q != 'E')) && q - d0 <= 18) {
        s->p = q;
        return (Node){J_INT, 0, {.i = neg ? -v : v}};
    }
    char *e;
    double d = strtod((const char *)b, &e);
    if ((const unsigned char *)e == b) fail("bad number");
    s->p = (const unsigned char *)e;
    return (Node){J_DBL, 0, {.d = d}};
}

static Node value(P *s, int depth);

static Node finish(size_t base, uint32_t kind, uint32_t len) {
    size_t n = sp - base;
    Node *kids = alloc(n * sizeof(Node));
    if (n) memcpy(kids, stack + base, n * sizeof(Node));
    sp = base;
    return (Node){kind, len, {.kids = kids}};
}

static Node value(P *s, int depth) {
    if (s->p >= s->end) fail("unexpected end");
    unsigned c = *s->p;
    if (c == '"') { s->p++; return string_node(s); }
    if (c == '{' || c == '[') {
        if (depth >= 128) fail("too deep");
        s->p++;
        ws(s);
        size_t base = sp;
        uint32_t n = 0;
        int obj = c == '{';
        if (s->p < s->end && *s->p == (obj ? '}' : ']')) { s->p++; return finish(base, obj ? J_OBJ : J_ARR, 0); }
        for (;;) {
            if (obj) {
                if (s->p >= s->end || *s->p != '"') fail("expected key");
                s->p++;
                push(string_node(s));
                ws(s);
                if (s->p >= s->end || *s->p != ':') fail("expected colon");
                s->p++;
                ws(s);
            }
            push(value(s, depth + 1));
            n++;
            ws(s);
            if (s->p >= s->end) fail("unterminated container");
            if (*s->p == ',') { s->p++; ws(s); continue; }
            if (*s->p == (obj ? '}' : ']')) { s->p++; return finish(base, obj ? J_OBJ : J_ARR, n); }
            fail("expected comma");
        }
    }
    if (c == 't' && s->end - s->p >= 4 && !memcmp(s->p, "true", 4)) { s->p += 4; return (Node){J_TRUE, 0, {0}}; }
    if (c == 'f' && s->end - s->p >= 5 && !memcmp(s->p, "false", 5)) { s->p += 5; return (Node){J_FALSE, 0, {0}}; }
    if (c == 'n' && s->end - s->p >= 4 && !memcmp(s->p, "null", 4)) { s->p += 4; return (Node){J_NULL, 0, {0}}; }
    return number_node(s);
}

static Node parse_doc(const unsigned char *b, const unsigned char *e) {
    P s = {b, e};
    ws(&s);
    Node v = value(&s, 0);
    ws(&s);
    if (s.p != s.end) fail("trailing characters");
    return v;
}

typedef struct { unsigned char *b; size_t n, cap; } Buf;

static void reserve(Buf *o, size_t k) {
    if (o->n + k <= o->cap) return;
    while (o->n + k > o->cap) o->cap = o->cap ? o->cap * 2 : 1 << 16;
    o->b = realloc(o->b, o->cap);
    if (!o->b) fail("out of memory");
}

static void put(Buf *o, const void *p, size_t k) {
    reserve(o, k);
    memcpy(o->b + o->n, p, k);
    o->n += k;
}

static void put_str(Buf *o, const unsigned char *s, size_t n) {
    reserve(o, n * 6 + 2);
    unsigned char *w = o->b + o->n;
    *w++ = '"';
    for (size_t i = 0; i < n; i++) {
        unsigned c = s[i];
        if (c >= 0x20 && c != '"' && c != '\\') { *w++ = (unsigned char)c; continue; }
        *w++ = '\\';
        switch (c) {
            case '"': *w++ = '"'; break;
            case '\\': *w++ = '\\'; break;
            case '\n': *w++ = 'n'; break;
            case '\r': *w++ = 'r'; break;
            case '\t': *w++ = 't'; break;
            case '\b': *w++ = 'b'; break;
            case '\f': *w++ = 'f'; break;
            default: w += sprintf((char *)w, "u%04x", c);
        }
    }
    *w++ = '"';
    o->n = (size_t)(w - o->b);
}

static void put_int(Buf *o, int64_t v) {
    char t[24];
    int i = 24;
    uint64_t u = v < 0 ? 0 - (uint64_t)v : (uint64_t)v;
    do { t[--i] = (char)('0' + u % 10); u /= 10; } while (u);
    if (v < 0) t[--i] = '-';
    put(o, t + i, (size_t)(24 - i));
}

static void put_dbl(Buf *o, double d) {
    char t[40];
    int n = 0;
    for (int prec = 15; prec <= 17; prec++) {
        n = snprintf(t, sizeof t, "%.*g", prec, d);
        if (prec == 17 || strtod(t, NULL) == d) break;
    }
    put(o, t, (size_t)n);
}

static void emit(Buf *o, const Node *v) {
    switch (v->kind) {
        case J_NULL: put(o, "null", 4); break;
        case J_FALSE: put(o, "false", 5); break;
        case J_TRUE: put(o, "true", 4); break;
        case J_INT: put_int(o, v->u.i); break;
        case J_DBL: put_dbl(o, v->u.d); break;
        case J_STR: put_str(o, (const unsigned char *)v->u.s, v->len); break;
        case J_ARR:
            put(o, "[", 1);
            for (uint32_t i = 0; i < v->len; i++) {
                if (i) put(o, ",", 1);
                emit(o, &v->u.kids[i]);
            }
            put(o, "]", 1);
            break;
        default:
            put(o, "{", 1);
            for (uint32_t i = 0; i < v->len; i++) {
                if (i) put(o, ",", 1);
                const Node *k = &v->u.kids[2 * i];
                put_str(o, (const unsigned char *)k->u.s, k->len);
                put(o, ":", 1);
                emit(o, &v->u.kids[2 * i + 1]);
            }
            put(o, "}", 1);
    }
}

static const Node *member(const Node *obj, const char *key) {
    if (obj->kind != J_OBJ) return NULL;
    size_t kl = strlen(key);
    for (uint32_t i = 0; i < obj->len; i++) {
        const Node *k = &obj->u.kids[2 * i];
        if (k->len == kl && !memcmp(k->u.s, key, kl)) return &obj->u.kids[2 * i + 1];
    }
    return NULL;
}

static int str_is(const Node *v, const char *s) {
    return v && v->kind == J_STR && v->len == strlen(s) && !memcmp(v->u.s, s, v->len);
}

/* Keeps warnings, errors, server failures and requests slower than 950 ms. */
static int keep_log(const Node *r) {
    const Node *level = member(r, "level"), *http = member(r, "http"), *lat = member(r, "latency_ms");
    const Node *status = http ? member(http, "status") : NULL;
    return str_is(level, "warn") || str_is(level, "error") || (status && status->kind == J_INT && status->u.i >= 500) ||
           (lat && lat->kind == J_DBL && lat->u.d >= 950.0);
}

static void run(const char *work, const unsigned char *in, size_t n, Buf *out) {
    if (!strcmp(work, "json") || !strcmp(work, "sjson")) {
        Node v = parse_doc(in, in + n);
        emit(out, &v);
    } else if (!strcmp(work, "jsonl")) {
        const unsigned char *p = in, *end = in + n;
        while (p < end) {
            const unsigned char *nl = memchr(p, '\n', (size_t)(end - p));
            if (!nl) nl = end;
            if (nl > p) {
                Node v = parse_doc(p, nl);
                if (keep_log(&v)) {
                    emit(out, &v);
                    put(out, "\n", 1);
                }
                arena_reset();
            }
            p = nl + 1;
        }
    } else fail("workload not implemented by the C arm");
}

static long signature(const unsigned char *b, size_t n) {
    long acc = 0;
    if (!n) return 0;
    for (size_t i = 0; i < 64; i++) acc = (acc * 33 + b[i * (n - 1) / 63]) % 2147483648L;
    return acc;
}

int main(int argc, char **argv) {
    if (argc < 3) fail("usage: baseline WORK INPUT [VERIFY_FILE]");
    FILE *f = fopen(argv[2], "rb");
    if (!f) fail("cannot open input");
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    unsigned char *in = malloc((size_t)n + 1);
    if (!in || fread(in, 1, (size_t)n, f) != (size_t)n) fail("cannot read input");
    in[n] = 0;
    fclose(f);
    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    Buf out = {0};
    run(argv[1], in, (size_t)n, &out);
    clock_gettime(CLOCK_MONOTONIC, &t1);
    long long ns = (long long)(t1.tv_sec - t0.tv_sec) * 1000000000LL + (t1.tv_nsec - t0.tv_nsec);
    if (argc > 3) {
        FILE *v = fopen(argv[3], "wb");
        if (!v || fwrite(out.b, 1, out.n, v) != out.n) fail("cannot write verification file");
        fclose(v);
    } else {
        printf("%zu:%ld %lld\n", out.n, signature(out.b, out.n), ns);
    }
    free(out.b);
    free(in);
    release_all();
    return 0;
}
