/* Standalone C11 wire decoders and emitters for the benchmark subset. */
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Preorder tape: collection lengths count elements (or pairs), string offsets borrow input. */
enum Kind { U, N, B, S, A, M, T, FALSE, TRUE, NIL, F, PMSG, PPACK, PVAR, PZIG, PFIX };
typedef struct { uint64_t v; uint32_t n, off, tag; enum Kind kind; } Node;
typedef struct { Node *v; size_t len, cap; } Tape;
typedef struct { const uint8_t *buf; size_t p, len; } Reader;
typedef struct { uint8_t *buf; size_t p, cap; } Writer;

static void fail(const char *s) { fprintf(stderr, "%s\n", s); exit(1); }

static const uint8_t *take(Reader *r, size_t n) {
    if (n > r->len - r->p) fail("truncated input");
    const uint8_t *s = r->buf + r->p;
    r->p += n;
    return s;
}
static uint8_t byte(Reader *r) { return *take(r, 1); }
static uint64_t word(Reader *r, unsigned n, bool le) {
    const uint8_t *s = take(r, n);
    uint64_t v = 0;
    for (unsigned i = 0; i < n; ++i) v = (v << 8) | s[le ? n - 1 - i : i];
    return v;
}
static uint64_t var(Reader *r) {
    uint64_t v = 0;
    for (unsigned i = 0; i <= 63; i += 7) {
        uint8_t b = byte(r);
        if (i == 63 && b > 1) fail("overflowing varint");
        v |= (uint64_t)(b & 127) << i;
        if (b < 128) return v;
    }
    fail("bad varint");
    return 0;
}
static unsigned varsize(uint64_t v) {
    unsigned n = 1;
    while (v >= 128) { ++n; v >>= 7; }
    return n;
}
static uint64_t zz(uint64_t signed_bits) { return (signed_bits << 1) ^ (0 - (signed_bits >> 63)); }

static void push(Writer *w, unsigned x) {
    if (w->p == w->cap) fail("output capacity exceeded");
    w->buf[w->p++] = (uint8_t)x;
}
static void append(Writer *w, const uint8_t *s, size_t n) {
    if (n > w->cap - w->p) fail("output capacity exceeded");
    memcpy(w->buf + w->p, s, n);
    w->p += n;
}
static void putword(Writer *w, uint64_t v, unsigned n, bool le) {
    for (unsigned i = 0; i < n; ++i) push(w, v >> (8 * (le ? i : n - 1 - i)));
}
static void putvar(Writer *w, uint64_t v) {
    while (v >= 128) { push(w, (v & 127) | 128); v >>= 7; }
    push(w, v);
}

static size_t node(Tape *t, Node v) {
    if (t->len == t->cap) {
        t->cap = t->cap ? t->cap * 2 : 4096;
        Node *p = realloc(t->v, t->cap * sizeof(*p));
        if (!p) fail("allocating tape");
        t->v = p;
    }
    t->v[t->len] = v;
    return t->len++;
}
static bool valid_utf8(const uint8_t *s, size_t n) {
    for (size_t i = 0; i < n;) {
        unsigned b = s[i++];
        if (b < 128) continue;
        if (b < 194 || b > 244) return false;
        unsigned k = b < 224 ? 1 : b < 240 ? 2 : 3;
        if (k > n - i) return false;
        unsigned lo = b == 224 ? 160 : b == 240 ? 144 : 128;
        unsigned hi = b == 237 ? 159 : b == 244 ? 143 : 191;
        if (s[i] < lo || s[i++] > hi) return false;
        for (unsigned j = 1; j < k; ++j) if ((s[i++] & 192) != 128) return false;
    }
    return true;
}
static void readstr(Reader *r, Tape *t, enum Kind k, uint64_t n, unsigned tag) {
    if (n > r->len - r->p) fail("invalid string length");
    unsigned off = r->p;
    const uint8_t *s = take(r, n);
    if (k == S && !valid_utf8(s, n)) fail("invalid UTF-8");
    node(t, (Node){.kind=k, .n=n, .off=off, .tag=tag});
}

static size_t pb_decode(Reader *r, Tape *t, size_t end, unsigned level, unsigned tag) {
    size_t start = node(t, (Node){.kind=PMSG, .tag=tag});
    size_t size = 0;
    while (r->p < end) {
        uint64_t raw = var(r);
        if (!raw || raw > UINT32_MAX) fail("invalid protobuf tag");
        unsigned f = raw;
        size += varsize(f);
        switch (f & 7) {
        case 0: {
            uint64_t v = var(r);
            size += varsize(v);
            bool z = level == 1 && f == 16;
            node(t, (Node){.kind=z ? PZIG : PVAR, .tag=f, .v=z ? (v >> 1) ^ (0 - (v & 1)) : v});
            break;
        }
        case 1: case 5: {
            unsigned w = (f & 7) == 1 ? 8 : 4;
            node(t, (Node){.kind=PFIX, .tag=f, .n=w, .v=word(r, w, true)});
            size += w;
            break;
        }
        case 2: {
            uint64_t n = var(r);
            if (r->p > end || n > end - r->p) fail("truncated length-delimited field");
            size_t stop = r->p + n;
            if ((level == 0 && f == 10) || (level == 1 && f == 74)) {
                n = pb_decode(r, t, stop, level + 1, f);
            } else if (level == 1 && f == 50) {
                size_t pack = node(t, (Node){.kind=PPACK, .tag=f});
                n = 0;
                while (r->p < stop) {
                    uint64_t v = var(r);
                    node(t, (Node){.kind=PVAR, .v=v});
                    n += varsize(v);
                }
                if (r->p != stop) fail("packed varint overruns boundary");
                t->v[pack].n = n;
                t->v[pack].off = t->len;
            } else {
                readstr(r, t, ((level == 1 && f == 58) || (level == 2 && f == 10)) ? S : B, n, f);
            }
            size += varsize(n) + n;
            break;
        }
        default: fail("unsupported protobuf wire type");
        }
    }
    if (r->p != end) fail("protobuf message overruns boundary");
    t->v[start].n = size;
    t->v[start].off = t->len;
    return size;
}

static void pb_encode(Writer *w, const uint8_t *s, const Tape *t) {
    for (size_t i = 1; i < t->len; ++i) {
        Node x = t->v[i];
        if (x.tag) putvar(w, x.tag);
        switch (x.kind) {
        case PMSG: case PPACK: putvar(w, x.n); break;
        case PVAR: putvar(w, x.v); break;
        case PZIG: putvar(w, zz(x.v)); break;
        case PFIX: putword(w, x.v, x.n, true); break;
        case S: case B: putvar(w, x.n); append(w, s + x.off, x.n); break;
        default: fail("bad protobuf tape");
        }
    }
}

static void readitem(Reader *r, Tape *t, bool cbor);
static void container(Reader *r, Tape *t, enum Kind k, uint64_t n, bool indef, bool cb) {
    size_t h = node(t, (Node){.kind=k});
    Node prev = {0};
    size_t count = 0;
    while (indef ? (r->p < r->len && r->buf[r->p] != 255) : count < n) {
        size_t key = t->len;
        readitem(r, t, cb);
        if (k == M) {
            Node x = t->v[key];
            if (x.kind != S) fail("expected text key");
            if (count) {
                size_t m = prev.n < x.n ? prev.n : x.n;
                int order = cb && prev.n != x.n ? (prev.n < x.n ? -1 : 1) : memcmp(r->buf + prev.off, r->buf + x.off, m);
                if (order > 0 || (!order && prev.n >= x.n)) fail("expected ordered unique keys");
            }
            prev = x;
            readitem(r, t, cb);
        }
        ++count;
    }
    if (indef && byte(r) != 255) fail("expected break");
    t->v[h].n = count;
}
static void mp_read(Reader *r, Tape *t, unsigned b) {
    if (b < 128) node(t, (Node){.kind=U, .v=b});
    else if (b >= 224) node(t, (Node){.kind=N, .v=255-b});
    else if (b < 160) container(r, t, b < 144 ? M : A, b & 15, false, false);
    else if (b < 192) readstr(r, t, S, b & 31, 0);
    else if (b == 192) node(t, (Node){.kind=NIL});
    else if (b == 194 || b == 195) node(t, (Node){.kind=b == 194 ? FALSE : TRUE});
    else if (b >= 196 && b <= 198) readstr(r, t, B, word(r, 1u << (b - 196), false), 0);
    else if (b == 203) node(t, (Node){.kind=F, .v=word(r, 8, false)});
    else if (b >= 204 && b <= 207) node(t, (Node){.kind=U, .v=word(r, 1u << (b - 204), false)});
    else if (b >= 208 && b <= 211) {
        unsigned bits = 8u << (b - 208);
        uint64_t x = word(r, bits / 8, false);
        bool neg = x >> (bits - 1);
        node(t, (Node){.kind=neg ? N : U, .v=neg ? x ^ (UINT64_MAX >> (64 - bits)) : x});
    } else if (b >= 217 && b <= 219) readstr(r, t, S, word(r, 1u << (b - 217), false), 0);
    else if (b >= 220 && b <= 223) container(r, t, b < 222 ? A : M, word(r, 2u << (b & 1), false), false, false);
    else fail("unsupported MessagePack tag");
}
static void readitem(Reader *r, Tape *t, bool cb) {
    unsigned b = byte(r);
    if (!cb) { mp_read(r, t, b); return; }
    unsigned k = b >> 5, ai = b & 31;
    if (b >= 244 && b <= 246) { node(t, (Node){.kind=FALSE + (b - 244)}); return; }
    if (b == 251) { node(t, (Node){.kind=F, .v=word(r, 8, false)}); return; }
    if (ai == 31 && (k == A || k == M)) { container(r, t, k, 0, true, cb); return; }
    if (ai >= 28 || k > T) fail("unsupported CBOR head");
    uint64_t n = ai < 24 ? ai : word(r, 1u << (ai - 24), false);
    switch (k) {
    case U: case N: node(t, (Node){.kind=k, .v=n}); break;
    case B: case S: readstr(r, t, k, n, 0); break;
    case A: case M: container(r, t, k, n, false, cb); break;
    case T: node(t, (Node){.kind=k, .v=n}); readitem(r, t, cb); break;
    }
}
static void head(Writer *w, bool cb, enum Kind k, uint64_t n) {
    unsigned p = n < 256 ? 0 : n < 65536 ? 1 : n <= UINT32_MAX ? 2 : 3;
    if (cb) {
        if (n < 24) { push(w, (k << 5) | n); return; }
        push(w, (k << 5) | (24 + p));
    } else {
        static const unsigned tags[] = {204, 208, 196, 217};
        if (k == U && n < 128) { push(w, n); return; }
        if (k == N && n < 32) { push(w, 255 - n); return; }
        if (k == S && n < 32) { push(w, 160 + n); return; }
        if ((k == A || k == M) && n < 16) { push(w, (k == A ? 144 : 128) + n); return; }
        if (k == N) { p = n < 128 ? 0 : n < 32768 ? 1 : n < UINT64_C(2147483648) ? 2 : 3; n = ~n; }
        if (k == A || k == M) { if (!p) p = 1; push(w, (k == A ? 220 : 222) + p - 1); }
        else push(w, tags[k] + p);
    }
    putword(w, n, 1u << p, false);
}
static void encode(Writer *w, const uint8_t *s, const Tape *t, bool cb) {
    for (size_t i = 0; i < t->len; ++i) {
        Node x = t->v[i];
        switch (x.kind) {
        case U: case N: case T: head(w, cb, x.kind, x.v); break;
        case S: case B: head(w, cb, x.kind, x.n); append(w, s + x.off, x.n); break;
        case A: case M: head(w, cb, x.kind, x.n); break;
        case F: push(w, cb ? 251 : 203); putword(w, x.v, 8, false); break;
        case FALSE: push(w, cb ? 244 : 194); break;
        case TRUE: push(w, cb ? 245 : 195); break;
        case NIL: push(w, cb ? 246 : 192); break;
        default: fail("bad item tape");
        }
    }
}

int main(int argc, char **argv) {
    if (argc != 3 && argc != 4) fail("usage: baseline CODEC INPUT [OUTPUT]");
    FILE *in = fopen(argv[2], "rb");
    if (!in || fseek(in, 0, SEEK_END)) fail("opening fixture");
    long n = ftell(in);
    if (n <= 0 || n > (1 << 26) || fseek(in, 0, SEEK_SET)) fail("invalid fixture size");
    uint8_t *input = malloc(n), *out = malloc(n);
    if (!input || !out || fread(input, 1, n, in) != (size_t)n || fclose(in)) fail("reading fixture");
    Reader r = {.buf=input, .len=n};
    Writer w = {.buf=out, .cap=n};
    Tape t = {0};
    if (!strcmp(argv[1], "protobuf")) {
        pb_decode(&r, &t, n, 0, 0);
        pb_encode(&w, input, &t);
    } else {
        bool cb = !strcmp(argv[1], "cbor") || !strcmp(argv[1], "cbor-det");
        if (!cb && strcmp(argv[1], "msgpack")) fail("unknown wire workload");
        readitem(&r, &t, cb);
        encode(&w, input, &t, cb);
    }
    if (r.p != r.len || !w.p) fail("invalid payload boundary");
    if (argc == 4) {
        FILE *f = fopen(argv[3], "wb");
        if (!f || fwrite(out, 1, w.p, f) != w.p || fclose(f)) fail("writing result");
    } else {
        unsigned digest = 0;
        for (unsigned i = 0; i < 64; ++i) digest = (digest * 33 + out[i * (w.p - 1) / 63]) & 0x7fffffff;
        printf("%zu %u\n", w.p, digest);
    }
    free(t.v); free(out); free(input);
    return 0;
}
