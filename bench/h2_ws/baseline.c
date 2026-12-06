/* bench/h2_ws/baseline.c -- C reference arm of the HPACK / HTTP/2 frame / WebSocket benchmark.
 * Usage: baseline hpack - [OUT] | baseline h2frames FILE [OUT] | baseline ws FILE [OUT]
 * Implements the same canonical algorithms as driver.aln (see README.md): HPACK with a 4096-octet dynamic table,
 * Huffman only when strictly shorter, static-first exact/name matches, incremental indexing of every field that fits
 * (never-indexed for authorization); RFC 9113 frame validation with connection/stream receive windows replenished at
 * half a window; RFC 6455 masking of 64 x 1 MiB binary frames, then parsing and unmasking. Prints
 * "<signature> ns=<codec nanoseconds>", or writes the full output to OUT. */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static void die(const char *m) { fprintf(stderr, "baseline.c: %s\n", m); exit(1); }
static int64_t now_ns(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec; }

/* ---------------- growable byte buffer ---------------- */
typedef struct { uint8_t *p; size_t n, cap; } Buf;
static void buf_reserve(Buf *b, size_t extra) {
    if (b->n + extra <= b->cap) return;
    size_t c = b->cap ? b->cap : 256;
    while (c < b->n + extra) c *= 2;
    b->p = realloc(b->p, c);
    if (!b->p) die("out of memory");
    b->cap = c;
}
static void buf_put(Buf *b, const void *s, size_t n) { buf_reserve(b, n); if (n) memcpy(b->p + b->n, s, n); b->n += n; }
static void buf_byte(Buf *b, uint8_t c) { buf_reserve(b, 1); b->p[b->n++] = c; }

/* ---------------- HPACK: Huffman (RFC 7541 Appendix B) ---------------- */
static const uint32_t HC[257] = {
    0x1ff8,0x7fffd8,0xfffffe2,0xfffffe3,0xfffffe4,0xfffffe5,0xfffffe6,0xfffffe7,0xfffffe8,0xffffea,0x3ffffffc,0xfffffe9,0xfffffea,0x3ffffffd,0xfffffeb,0xfffffec,
    0xfffffed,0xfffffee,0xfffffef,0xffffff0,0xffffff1,0xffffff2,0x3ffffffe,0xffffff3,0xffffff4,0xffffff5,0xffffff6,0xffffff7,0xffffff8,0xffffff9,0xffffffa,0xffffffb,
    0x14,0x3f8,0x3f9,0xffa,0x1ff9,0x15,0xf8,0x7fa,0x3fa,0x3fb,0xf9,0x7fb,0xfa,0x16,0x17,0x18,
    0x0,0x1,0x2,0x19,0x1a,0x1b,0x1c,0x1d,0x1e,0x1f,0x5c,0xfb,0x7ffc,0x20,0xffb,0x3fc,
    0x1ffa,0x21,0x5d,0x5e,0x5f,0x60,0x61,0x62,0x63,0x64,0x65,0x66,0x67,0x68,0x69,0x6a,
    0x6b,0x6c,0x6d,0x6e,0x6f,0x70,0x71,0x72,0xfc,0x73,0xfd,0x1ffb,0x7fff0,0x1ffc,0x3ffc,0x22,
    0x7ffd,0x3,0x23,0x4,0x24,0x5,0x25,0x26,0x27,0x6,0x74,0x75,0x28,0x29,0x2a,0x7,
    0x2b,0x76,0x2c,0x8,0x9,0x2d,0x77,0x78,0x79,0x7a,0x7b,0x7ffe,0x7fc,0x3ffd,0x1ffd,0xffffffc,
    0xfffe6,0x3fffd2,0xfffe7,0xfffe8,0x3fffd3,0x3fffd4,0x3fffd5,0x7fffd9,0x3fffd6,0x7fffda,0x7fffdb,0x7fffdc,0x7fffdd,0x7fffde,0xffffeb,0x7fffdf,
    0xffffec,0xffffed,0x3fffd7,0x7fffe0,0xffffee,0x7fffe1,0x7fffe2,0x7fffe3,0x7fffe4,0x1fffdc,0x3fffd8,0x7fffe5,0x3fffd9,0x7fffe6,0x7fffe7,0xffffef,
    0x3fffda,0x1fffdd,0xfffe9,0x3fffdb,0x3fffdc,0x7fffe8,0x7fffe9,0x1fffde,0x7fffea,0x3fffdd,0x3fffde,0xfffff0,0x1fffdf,0x3fffdf,0x7fffeb,0x7fffec,
    0x1fffe0,0x1fffe1,0x3fffe0,0x1fffe2,0x7fffed,0x3fffe1,0x7fffee,0x7fffef,0xfffea,0x3fffe2,0x3fffe3,0x3fffe4,0x7ffff0,0x3fffe5,0x3fffe6,0x7ffff1,
    0x3ffffe0,0x3ffffe1,0xfffeb,0x7fff1,0x3fffe7,0x7ffff2,0x3fffe8,0x1ffffec,0x3ffffe2,0x3ffffe3,0x3ffffe4,0x7ffffde,0x7ffffdf,0x3ffffe5,0xfffff1,0x1ffffed,
    0x7fff2,0x1fffe3,0x3ffffe6,0x7ffffe0,0x7ffffe1,0x3ffffe7,0x7ffffe2,0xfffff2,0x1fffe4,0x1fffe5,0x3ffffe8,0x3ffffe9,0xffffffd,0x7ffffe3,0x7ffffe4,0x7ffffe5,
    0xfffec,0xfffff3,0xfffed,0x1fffe6,0x3fffe9,0x1fffe7,0x1fffe8,0x7ffff3,0x3fffea,0x3fffeb,0x1ffffee,0x1ffffef,0xfffff4,0xfffff5,0x3ffffea,0x7ffff4,
    0x3ffffeb,0x7ffffe6,0x3ffffec,0x3ffffed,0x7ffffe7,0x7ffffe8,0x7ffffe9,0x7ffffea,0x7ffffeb,0xffffffe,0x7ffffec,0x7ffffed,0x7ffffee,0x7ffffef,0x7fffff0,0x3ffffee,
    0x3fffffff};
static const uint8_t HL[257] = {
    13,23,28,28,28,28,28,28,28,24,30,28,28,30,28,28,28,28,28,28,28,28,30,28,28,28,28,28,28,28,28,28,
    6,10,10,12,13,6,8,11,10,10,8,11,8,6,6,6,5,5,5,6,6,6,6,6,6,6,7,8,15,6,12,10,
    13,6,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,8,7,8,13,19,13,14,6,
    15,5,6,5,6,5,6,6,6,5,7,7,6,6,6,5,6,7,6,5,5,6,7,7,7,7,7,15,11,14,13,28,
    20,22,20,20,22,22,22,23,22,23,23,23,23,23,24,23,24,24,22,23,24,23,23,23,23,21,22,23,22,23,23,24,
    22,21,20,22,22,23,23,21,23,22,22,24,21,22,23,23,21,21,22,21,23,22,23,23,20,22,22,22,23,22,22,23,
    26,26,20,19,22,23,22,25,26,26,26,27,27,26,24,25,19,21,26,27,27,26,27,24,21,21,26,26,28,27,27,27,
    20,24,20,21,22,21,21,23,22,22,25,25,24,24,26,23,26,27,26,26,27,27,27,27,27,28,27,27,27,27,27,26,
    30};

static size_t huff_len(const uint8_t *s, size_t n) {
    uint64_t bits = 0;
    for (size_t i = 0; i < n; i++) bits += HL[s[i]];
    return (size_t)((bits + 7) >> 3);
}
static void huff_enc(Buf *b, const uint8_t *s, size_t n) {
    uint64_t acc = 0; int nb = 0;
    buf_reserve(b, n * 4 + 8);
    for (size_t i = 0; i < n; i++) {
        acc = (acc << HL[s[i]]) | HC[s[i]];
        nb += HL[s[i]];
        while (nb >= 8) { nb -= 8; b->p[b->n++] = (uint8_t)(acc >> nb); }
    }
    if (nb > 0) b->p[b->n++] = (uint8_t)((acc << (8 - nb)) | (0xffu >> nb));
}
/* Decode tree as a 4-bit nibble state machine built from the canonical code (nghttp2 style). */
typedef struct { uint16_t next; uint8_t sym, flags; } HState; /* flags: 1 emit, 2 accept, 4 fail */
static HState HT[256][16];
static int hnodes;
static int htree[1024][2]; static int hsym[1024];
static void huff_build(void) {
    for (int i = 0; i < 1024; i++) { htree[i][0] = htree[i][1] = -1; hsym[i] = -1; }
    hnodes = 1;
    for (int s = 0; s < 257; s++) {
        int node = 0;
        for (int k = HL[s] - 1; k >= 0; k--) {
            int bit = (HC[s] >> k) & 1;
            if (htree[node][bit] < 0) htree[node][bit] = hnodes++;
            node = htree[node][bit];
        }
        hsym[node] = s;
    }
    /* internal nodes 0..255 map to state ids; leaves are emitted */
    int id[1024]; int n = 0;
    for (int i = 0; i < hnodes; i++) id[i] = (hsym[i] < 0) ? n++ : -1;
    /* accept: the path from the root to this node is all ones and shorter than 8 bits */
    int depth[1024], ones[1024];
    depth[0] = 0; ones[0] = 1;
    for (int i = 0; i < hnodes; i++) for (int b = 0; b < 2; b++) if (htree[i][b] >= 0) {
        depth[htree[i][b]] = depth[i] + 1; ones[htree[i][b]] = ones[i] && b == 1;
    }
    for (int i = 0; i < hnodes; i++) {
        if (hsym[i] >= 0) continue;
        for (int nib = 0; nib < 16; nib++) {
            int node = i; uint8_t flags = 0, sym = 0; int fail = 0;
            for (int k = 3; k >= 0; k--) {
                node = htree[node][(nib >> k) & 1];
                if (node < 0) { fail = 1; break; }
                if (hsym[node] >= 0) {
                    if (hsym[node] == 256) { fail = 1; break; }
                    sym = (uint8_t)hsym[node]; flags |= 1; node = 0;
                }
            }
            HState *st = &HT[id[i]][nib];
            if (fail) { st->flags = 4; st->next = 0; st->sym = 0; continue; }
            st->next = (uint16_t)id[node]; st->sym = sym;
            st->flags = flags | ((ones[node] && depth[node] < 8) ? 2 : 0);
        }
    }
}
static int huff_dec(Buf *out, const uint8_t *s, size_t n) {
    int state = 0; int accept = 1;
    buf_reserve(out, n * 2 + 8);
    for (size_t i = 0; i < n; i++) {
        uint8_t c = s[i];
        const HState *a = &HT[state][c >> 4];
        if (a->flags & 4) return -1;
        if (a->flags & 1) out->p[out->n++] = a->sym;
        const HState *b = &HT[a->next][c & 15];
        if (b->flags & 4) return -1;
        if (b->flags & 1) out->p[out->n++] = b->sym;
        state = b->next; accept = (b->flags & 2) != 0;
    }
    return accept ? 0 : -1;
}

/* ---------------- HPACK: tables ---------------- */
static const char *SN[61] = {":authority",":method",":method",":path",":path",":scheme",":scheme",":status",":status",":status",
    ":status",":status",":status",":status","accept-charset","accept-encoding","accept-language","accept-ranges","accept",
    "access-control-allow-origin","age","allow","authorization","cache-control","content-disposition","content-encoding",
    "content-language","content-length","content-location","content-range","content-type","cookie","date","etag","expect",
    "expires","from","host","if-match","if-modified-since","if-none-match","if-range","if-unmodified-since","last-modified",
    "link","location","max-forwards","proxy-authenticate","proxy-authorization","range","referer","refresh","retry-after",
    "server","set-cookie","strict-transport-security","transfer-encoding","user-agent","vary","via","www-authenticate"};
static const char *SV[61] = {"","GET","POST","/","/index.html","http","https","200","204","206","304","400","404","500","",
    "gzip, deflate"};

/* Dynamic entries chained per hash bucket (newest first) by name and by name+value, nghttp2 style: a chain link is
 * an absolute insertion id, stale once it falls out of the live window, so eviction needs no unlinking. */
typedef struct { char *name, *value; size_t nlen, vlen; uint64_t nh, ph, id, nnext, pnext; } Entry;
typedef struct { Entry e[256]; uint64_t inserted; int count; size_t size, cap; uint64_t nb[256], pb[256]; } Table; /* slot = id & 255 */
static size_t SNL[61], SVL[61]; static uint64_t SNH[61], SVH[61]; static int SFIRST[256];
static uint64_t fnv(const char *s, size_t n) { uint64_t h = 1469598103934665603ull; for (size_t i = 0; i < n; i++) { h ^= (uint8_t)s[i]; h *= 1099511628211ull; } return h; }
static uint64_t pair_hash(uint64_t nh, uint64_t vh) { return (nh ^ (vh * 0x9e3779b97f4a7c15ull)) * 1099511628211ull; }
static const char *sval(int i) { return i < 16 ? SV[i] : ""; }
static void static_init(void) {
    for (int i = 0; i < 256; i++) SFIRST[i] = -1;
    for (int i = 60; i >= 0; i--) {
        SNL[i] = strlen(SN[i]); SVL[i] = strlen(sval(i)); SNH[i] = fnv(SN[i], SNL[i]); SVH[i] = fnv(sval(i), SVL[i]);
    }
    for (int i = 0; i < 61; i++) {                      /* open addressing on the name hash, first index per name */
        if (i > 0 && SNH[i] == SNH[i - 1]) continue;
        size_t b = SNH[i] & 255; while (SFIRST[b] >= 0) b = (b + 1) & 255; SFIRST[b] = i;
    }
}
static size_t esize(const Entry *e) { return e->nlen + e->vlen + 32; }
static Entry *tget(Table *t, int d) { return &t->e[(t->inserted - (uint64_t)d) & 255]; }
static void tevict(Table *t, size_t target) {
    while (t->size > target && t->count > 0) {
        Entry *o = &t->e[(t->inserted - (uint64_t)t->count + 1) & 255];
        t->size -= esize(o); t->count--;
        free(o->name); free(o->value); o->name = o->value = NULL;
    }
}
static void tinsert(Table *t, const char *n, size_t nl, const char *v, size_t vl, uint64_t nh, uint64_t vh) {
    size_t sz = nl + vl + 32;
    if (sz > t->cap) { tevict(t, 0); return; }
    tevict(t, t->cap - sz);
    t->inserted++;
    Entry *e = &t->e[t->inserted & 255];
    e->name = malloc(nl + 1); e->value = malloc(vl + 1);
    if (!e->name || !e->value) die("out of memory");
    memcpy(e->name, n, nl); memcpy(e->value, v, vl); e->nlen = nl; e->vlen = vl;
    e->nh = nh; e->ph = pair_hash(nh, vh); e->id = t->inserted;
    e->nnext = t->nb[nh & 255]; t->nb[nh & 255] = e->id;
    e->pnext = t->pb[e->ph & 255]; t->pb[e->ph & 255] = e->id;
    t->count++; t->size += sz;
}

static void push_int(Buf *b, uint8_t flags, int n, uint64_t v) {
    uint64_t mx = (1u << n) - 1;
    if (v < mx) { buf_byte(b, (uint8_t)(flags | v)); return; }
    buf_byte(b, (uint8_t)(flags | mx)); v -= mx;
    while (v >= 128) { buf_byte(b, (uint8_t)((v & 127) | 128)); v >>= 7; }
    buf_byte(b, (uint8_t)v);
}
static void push_str(Buf *b, const char *s, size_t n) {
    size_t hl = huff_len((const uint8_t *)s, n);
    if (hl < n) { push_int(b, 128, 7, hl); huff_enc(b, (const uint8_t *)s, n); }
    else { push_int(b, 0, 7, n); buf_put(b, s, n); }
}
/* Live entry for absolute id, or NULL once evicted (chains end at the first stale link). */
static Entry *live(Table *t, uint64_t id) {
    if (id == 0 || id + (uint64_t)t->count <= t->inserted) return NULL;
    Entry *e = &t->e[id & 255];
    return e->id == id ? e : NULL;
}
/* exact and name lookups: static first (lowest index), then the newest dynamic entry */
static void lookup(Table *t, const char *n, size_t nl, const char *v, size_t vl, uint64_t nh, uint64_t vh, int *ex, int *nx) {
    *ex = 0; *nx = 0;
    for (size_t b = nh & 255; SFIRST[b] >= 0; b = (b + 1) & 255) {
        int i = SFIRST[b];
        if (SNH[i] != nh || SNL[i] != nl || memcmp(SN[i], n, nl) != 0) continue;
        *nx = i + 1;
        for (int j = i; j < 61 && SNH[j] == nh; j++)
            if (SVH[j] == vh && SVL[j] == vl && memcmp(sval(j), v, vl) == 0) { *ex = j + 1; return; }
        break;
    }
    uint64_t ph = pair_hash(nh, vh);
    for (Entry *e = live(t, t->pb[ph & 255]); e; e = live(t, e->pnext))
        if (e->ph == ph && e->nlen == nl && e->vlen == vl && memcmp(e->name, n, nl) == 0 && memcmp(e->value, v, vl) == 0) {
            *ex = 62 + (int)(t->inserted - e->id); return;
        }
    if (!*nx)
        for (Entry *e = live(t, t->nb[nh & 255]); e; e = live(t, e->nnext))
            if (e->nh == nh && e->nlen == nl && memcmp(e->name, n, nl) == 0) { *nx = 62 + (int)(t->inserted - e->id); return; }
}
typedef struct { const char *n; size_t nl; const char *v; size_t vl; int never; } Field;
static void encode(Table *t, Buf *b, const Field *fs, int nf) {
    for (int i = 0; i < nf; i++) {
        const Field *f = &fs[i]; int ex, nx;
        uint64_t nh = fnv(f->n, f->nl), vh = fnv(f->v, f->vl);
        lookup(t, f->n, f->nl, f->v, f->vl, nh, vh, &ex, &nx);
        if (f->never) {
            push_int(b, 16, 4, (uint64_t)nx); if (!nx) push_str(b, f->n, f->nl); push_str(b, f->v, f->vl);
        } else if (ex) {
            push_int(b, 128, 7, (uint64_t)ex);
        } else if (f->nl + f->vl + 32 > t->cap) {
            push_int(b, 0, 4, (uint64_t)nx); if (!nx) push_str(b, f->n, f->nl); push_str(b, f->v, f->vl);
        } else {
            push_int(b, 64, 6, (uint64_t)nx); if (!nx) push_str(b, f->n, f->nl); push_str(b, f->v, f->vl);
            tinsert(t, f->n, f->nl, f->v, f->vl, nh, vh);
        }
    }
}
static int read_int(const uint8_t *s, size_t *p, size_t end, int n, uint64_t *out) {
    uint64_t mx = (1u << n) - 1, v = s[*p] & mx; (*p)++;
    if (v < mx) { *out = v; return 0; }
    for (int k = 0, sh = 0; k < 5; k++, sh += 7) {
        if (*p >= end) return -1;
        uint8_t c = s[(*p)++];
        v += (uint64_t)(c & 127) << sh;
        if (v > 0x7fffffff) return -1;
        if (c < 128) { *out = v; return 0; }
    }
    return -1;
}
static int read_str(const uint8_t *s, size_t *p, size_t end, Buf *tmp, const char **out, size_t *ol) {
    if (*p >= end) return -1;
    int h = s[*p] >= 128; uint64_t n;
    if (read_int(s, p, end, 7, &n) || n > end - *p) return -1;
    if (!h) { *out = (const char *)s + *p; *ol = n; *p += n; return 0; }
    size_t start = tmp->n;
    if (huff_dec(tmp, s + *p, n)) return -1;
    *p += n; *out = (const char *)tmp->p + start; *ol = tmp->n - start;  /* tmp is pre-reserved: no realloc mid-block */
    return 0;
}
typedef struct { size_t fields, bytes; } DStat;
static int decode(Table *t, const uint8_t *s, size_t n, Buf *tmp, DStat *st) {
    size_t p = 0; tmp->n = 0; buf_reserve(tmp, n * 2 + 64);
    while (p < n) {
        uint8_t c = s[p]; uint64_t ix;
        if (c >= 128) {
            if (read_int(s, &p, n, 7, &ix) || ix == 0) return -1;
            const char *nm, *v; size_t nl, vl;
            if (ix <= 61) { nm = SN[ix - 1]; nl = SNL[ix - 1]; v = sval((int)ix - 1); vl = SVL[ix - 1]; }
            else { if (ix - 62 >= (uint64_t)t->count) return -1; Entry *e = tget(t, (int)(ix - 62)); nm = e->name; nl = e->nlen; v = e->value; vl = e->vlen; }
            (void)nm; (void)v; st->fields++; st->bytes += nl + vl;
        } else if (c >= 32 && c < 64) {
            if (read_int(s, &p, n, 5, &ix) || ix > 4096) return -1;
            t->cap = ix; tevict(t, ix);
        } else {
            int n4 = c >= 64 ? 6 : 4;
            if (read_int(s, &p, n, n4, &ix)) return -1;
            const char *nm, *v; size_t nl, vl;
            if (ix == 0) { if (read_str(s, &p, n, tmp, &nm, &nl)) return -1; }
            else if (ix <= 61) { nm = SN[ix - 1]; nl = SNL[ix - 1]; }
            else { if (ix - 62 >= (uint64_t)t->count) return -1; Entry *e = tget(t, (int)(ix - 62)); nm = e->name; nl = e->nlen; }
            char *nmc = NULL;
            if (ix > 61) { nmc = malloc(nl + 1); memcpy(nmc, nm, nl); nm = nmc; } /* the entry may be evicted below */
            if (read_str(s, &p, n, tmp, &v, &vl)) { free(nmc); return -1; }
            st->fields++; st->bytes += nl + vl;
            if (c >= 64) tinsert(t, nm, nl, v, vl, 0, 0);  /* decoder tables are never searched */
            free(nmc);
        }
    }
    return 0;
}
static void hex8(char *o, uint32_t v) { static const char d[] = "0123456789abcdef"; for (int i = 7; i >= 0; i--) { o[i] = d[v & 15]; v >>= 4; } }
static int run_hpack(const char *outpath) {
    huff_build(); static_init();
    static Table enc, dec; enc.cap = dec.cap = 4096;
    Buf blocks = {0}, blk = {0}, tmp = {0};
    size_t encb = 0; DStat st = {0, 0};
    char path[64], auth[64], rid[32], cookie[64], clen[16];
    int64_t t0 = now_ns();
    for (uint32_t i = 0; i < 50000; i++) {
        int post = (i & 3) == 0;
        int pl = snprintf(path, sizeof path, "/v1/users/%u/orders?page=%u", i % 1000, i % 7);
        memcpy(auth, "Bearer ", 7); hex8(auth + 7, (i / 100) * 2654435761u); hex8(auth + 15, (i / 100) * 40503u);
        hex8(rid, i * 2246822519u); hex8(rid + 8, i * 3266489917u);
        memcpy(cookie, "session=", 8); hex8(cookie + 8, (i / 1000) * 668265263u); memcpy(cookie + 16, "; theme=dark", 12);
        int cl = snprintf(clen, sizeof clen, "%u", 100 + i % 900);
        Field fs[13] = {
            {":method", 7, post ? "POST" : "GET", post ? 4u : 3u, 0}, {":scheme", 7, "https", 5, 0},
            {":authority", 10, "api.example.com", 15, 0}, {":path", 5, path, (size_t)pl, 0},
            {"user-agent", 10, "example-client/2.4.1 (linux; x86_64)", 36, 0}, {"accept", 6, "application/json", 16, 0},
            {"accept-encoding", 15, "gzip, deflate, br", 17, 0}, {"accept-language", 15, "en-US,en;q=0.9", 14, 0},
            {"authorization", 13, auth, 23, 1}, {"x-request-id", 12, rid, 16, 0}, {"cookie", 6, cookie, 28, 0},
            {"content-type", 12, "application/json", 16, 0}, {"content-length", 14, clen, (size_t)cl, 0}};
        blk.n = 0;
        encode(&enc, &blk, fs, post ? 13 : 11);
        encb += blk.n;
        if (outpath) buf_put(&blocks, blk.p, blk.n);
        if (decode(&dec, blk.p, blk.n, &tmp, &st)) die("hpack decode failed");
    }
    int64_t dt = now_ns() - t0;
    if (outpath) { FILE *f = fopen(outpath, "wb"); if (!f || fwrite(blocks.p, 1, blocks.n, f) != blocks.n) die("write"); fclose(f); }
    else printf("hpack 50000 %zu %zu %zu ns=%lld\n", encb, st.fields, st.bytes, (long long)dt);
    tevict(&enc, 0); tevict(&dec, 0); free(blocks.p); free(blk.p); free(tmp.p);
    return 0;
}

/* ---------------- HTTP/2 frames ---------------- */
static uint32_t be32(const uint8_t *p) { return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3]; }
static void frame_hdr(Buf *b, uint32_t len, uint8_t ty, uint8_t fl, uint32_t sid) {
    uint8_t h[9] = {(uint8_t)(len >> 16), (uint8_t)(len >> 8), (uint8_t)len, ty, fl,
                    (uint8_t)(sid >> 24 & 0x7f), (uint8_t)(sid >> 16), (uint8_t)(sid >> 8), (uint8_t)sid};
    buf_put(b, h, 9);
}
static void window_update(Buf *b, uint32_t sid, uint32_t inc) {
    frame_hdr(b, 4, 8, 0, sid); uint8_t p[4] = {(uint8_t)(inc >> 24 & 0x7f), (uint8_t)(inc >> 16), (uint8_t)(inc >> 8), (uint8_t)inc}; buf_put(b, p, 4);
}
static uint8_t *read_all(const char *path, size_t *n) {
    FILE *f = fopen(path, "rb"); if (!f) die("open input");
    fseek(f, 0, SEEK_END); long sz = ftell(f); fseek(f, 0, SEEK_SET);
    uint8_t *p = malloc((size_t)sz + 1); if (!p) die("out of memory");
    if (fread(p, 1, (size_t)sz, f) != (size_t)sz) die("read input");
    fclose(f); *n = (size_t)sz; return p;
}
static int run_h2(const char *in, const char *outpath) {
    size_t n; uint8_t *s = read_all(in, &n);
    static int64_t recv[256], pend[256], send[256];
    for (int i = 0; i < 256; i++) { recv[i] = 65535; pend[i] = 0; send[i] = 65535; }
    int64_t crecv = 65535, cpend = 0, csend = 65535;
    size_t frames = 0, emitted = 0, data = 0;
    Buf out = {0};
    static const uint8_t RESP[5] = {136, 15, 13, 1, '0'};
    int64_t t0 = now_ns();
    size_t p = 0;
    while (p < n) {
        if (n - p < 9) die("truncated");
        uint32_t len = (uint32_t)s[p] << 16 | (uint32_t)s[p + 1] << 8 | s[p + 2];
        uint8_t ty = s[p + 3], fl = s[p + 4]; uint32_t sid = be32(s + p + 5) & 0x7fffffff;
        if (len > 16384) die("frame too large");
        if (n - p - 9 < len) die("truncated");
        const uint8_t *pl = s + p + 9;
        switch (ty) {
        case 0: {
            if (sid == 0) die("DATA on stream 0");
            size_t dl = len;
            if (fl & 8) { if (len == 0 || pl[0] >= len) die("bad padding"); dl = len - 1 - pl[0]; }
            int k = (int)(sid >> 1);
            crecv -= len; recv[k] -= len;
            if (crecv < 0 || recv[k] < 0) die("flow control");
            cpend += len; pend[k] += len;
            if (cpend >= 32768) { window_update(&out, 0, (uint32_t)cpend); crecv += cpend; cpend = 0; emitted++; }
            if (pend[k] >= 32768) { window_update(&out, sid, (uint32_t)pend[k]); recv[k] += pend[k]; pend[k] = 0; emitted++; }
            data += dl; break;
        }
        case 1: {
            if (sid == 0) die("HEADERS on stream 0");
            size_t hdr = (fl & 8 ? 1 : 0) + (fl & 32 ? 5 : 0);
            if (len < hdr) die("short HEADERS");
            size_t pad = fl & 8 ? pl[0] : 0;
            if (hdr + pad > len) die("bad padding");
            frame_hdr(&out, 5, 1, 4, sid); buf_put(&out, RESP, 5); emitted++; break;
        }
        case 2: if (sid == 0 || len != 5 || (be32(pl) & 0x7fffffff) == sid) die("bad PRIORITY"); break;
        case 3: if (sid == 0 || len != 4) die("bad RST_STREAM"); break;
        case 4:
            if (sid != 0) die("SETTINGS on a stream");
            if (fl & 1) { if (len) die("SETTINGS ACK with payload"); break; }
            if (len % 6) die("SETTINGS length");
            for (size_t q = 0; q < len; q += 6) {
                uint16_t id = (uint16_t)(pl[q] << 8 | pl[q + 1]); uint32_t v = be32(pl + q + 2);
                if ((id == 2 && v > 1) || (id == 4 && v > 0x7fffffff) || (id == 5 && (v < 16384 || v > 16777215))) die("bad setting");
            }
            frame_hdr(&out, 0, 4, 1, 0); emitted++; break;
        case 6:
            if (sid != 0 || len != 8) die("bad PING");
            if (!(fl & 1)) { frame_hdr(&out, 8, 6, 1, 0); buf_put(&out, pl, 8); emitted++; }
            break;
        case 7: if (sid != 0 || len < 8) die("bad GOAWAY"); break;
        case 8: {
            if (len != 4) die("bad WINDOW_UPDATE");
            uint32_t inc = be32(pl) & 0x7fffffff;
            if (inc == 0) die("zero increment");
            if (sid == 0) { csend += inc; if (csend > 0x7fffffff) die("overflow"); }
            else { int k = (int)(sid >> 1); send[k] += inc; if (send[k] > 0x7fffffff) die("overflow"); }
            break;
        }
        case 9: if (sid == 0) die("CONTINUATION on stream 0"); break;
        default: break;
        }
        frames++; p += 9 + len;
    }
    int64_t dt = now_ns() - t0;
    if (outpath) { FILE *f = fopen(outpath, "wb"); if (!f || fwrite(out.p, 1, out.n, f) != out.n) die("write"); fclose(f); }
    else printf("h2 %zu %zu %zu %zu ns=%lld\n", frames, emitted, out.n, data, (long long)dt);
    free(out.p); free(s); return 0;
}

/* ---------------- WebSocket ---------------- */
static void mask_copy(uint8_t *dst, const uint8_t *src, size_t n, const uint8_t key[4]) {
    uint32_t k32; memcpy(&k32, key, 4);
    uint64_t k64 = (uint64_t)k32 << 32 | k32;
    size_t i = 0;
    for (; i + 8 <= n; i += 8) { uint64_t w; memcpy(&w, src + i, 8); w ^= k64; memcpy(dst + i, &w, 8); }
    for (; i < n; i++) dst[i] = src[i] ^ key[i & 3];
}
static int run_ws(const char *in, const char *outpath) {
    size_t n; uint8_t *input = read_all(in, &n);
    if (n != 67108864) die("ws.bin must be 64 MiB");
    const size_t F = 1048576, FL = 1048576 + 14;
    uint8_t *wire = malloc(64 * FL), *plain = malloc(n);
    if (!wire || !plain) die("out of memory");
    int64_t t0 = now_ns();
    for (uint32_t k = 0; k < 64; k++) {
        uint8_t *w = wire + k * FL; uint32_t kv = k * 2654435761u + 12345u;
        uint8_t key[4] = {(uint8_t)kv, (uint8_t)(kv >> 8), (uint8_t)(kv >> 16), (uint8_t)(kv >> 24)};
        w[0] = 0x82; w[1] = 0xff; memset(w + 2, 0, 8); w[7] = (uint8_t)(F >> 16); w[8] = (uint8_t)(F >> 8); w[9] = (uint8_t)F;
        memcpy(w + 10, key, 4);
        mask_copy(w + 14, input + k * F, F, key);
    }
    size_t off = 0;
    for (uint32_t k = 0; k < 64; k++) {
        const uint8_t *w = wire + k * FL;
        uint8_t b0 = w[0], b1 = w[1];
        if ((b0 & 0x70) || (b0 & 0x0f) != 2 || !(b0 & 0x80) || !(b1 & 0x80)) die("bad frame header");
        size_t l7 = b1 & 127, hl, len;
        if (l7 < 126) { len = l7; hl = 2; }
        else if (l7 == 126) { len = (size_t)w[2] << 8 | w[3]; if (len < 126) die("non-minimal"); hl = 4; }
        else { uint64_t v = 0; for (int i = 0; i < 8; i++) v = v << 8 | w[2 + i]; if (v >> 63) die("msb"); if (v < 65536) die("non-minimal"); if (v > F) die("too big"); len = (size_t)v; hl = 10; }
        mask_copy(plain + off, w + hl + 4, len, w + hl);
        off += len;
    }
    int ok = off == n && memcmp(plain, input, n) == 0;
    int64_t dt = now_ns() - t0;
    if (outpath) { FILE *f = fopen(outpath, "wb"); if (!f || fwrite(wire, 1, 64 * FL, f) != 64 * FL) die("write"); fclose(f); }
    else printf("ws 64 %zu %zu %d ns=%lld\n", (size_t)(64 * FL), off, ok, (long long)dt);
    free(wire); free(plain); free(input); return 0;
}

int main(int argc, char **argv) {
    if (argc < 3) die("usage: baseline hpack|h2frames|ws FILE|- [OUT]");
    const char *out = argc > 3 ? argv[3] : NULL;
    if (!strcmp(argv[1], "hpack")) return run_hpack(out);
    if (!strcmp(argv[1], "h2frames")) return run_h2(argv[2], out);
    if (!strcmp(argv[1], "ws")) return run_ws(argv[2], out);
    die("unknown workload");
    return 1;
}
