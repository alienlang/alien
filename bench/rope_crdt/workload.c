/* bench/rope_crdt/workload.c -- C arm of the exp.rope / exp.crdt_rga benchmark (same algorithms as Alien).
 * Usage: workload rope | rga   (prints "ms=<kernel ms> sha256=<digest> ..." like the Alien arm)
 * The persistent rope uses reference counting (old versions stay valid while referenced) and frees every node and
 * buffer before exit, so the arm is clean under ASan, UBSan and LSan. */
#define _POSIX_C_SOURCE 199309L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static uint32_t xs(uint32_t x) { x ^= x << 13; x ^= x >> 17; x ^= x << 5; return x; }
static double now_ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
static void *xmalloc(size_t n) { void *p = malloc(n ? n : 1); if (!p) { fputs("out of memory\n", stderr); exit(2); } return p; }

/* ---------------------------------------------------------------- SHA-256 */
static const uint32_t K256[64] = {
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,
  0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,
  0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,
  0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,
  0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,
  0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2};
#define ROR(x, n) (((x) >> (n)) | ((x) << (32 - (n))))
static void sha_block(uint32_t h[8], const unsigned char *p) {
  uint32_t w[64], a, b, c, d, e, f, g, k, t1, t2;
  for (int i = 0; i < 16; i++) w[i] = (uint32_t)p[4*i] << 24 | (uint32_t)p[4*i+1] << 16 | (uint32_t)p[4*i+2] << 8 | p[4*i+3];
  for (int i = 16; i < 64; i++) {
    uint32_t s0 = ROR(w[i-15], 7) ^ ROR(w[i-15], 18) ^ (w[i-15] >> 3), s1 = ROR(w[i-2], 17) ^ ROR(w[i-2], 19) ^ (w[i-2] >> 10);
    w[i] = w[i-16] + s0 + w[i-7] + s1;
  }
  a = h[0]; b = h[1]; c = h[2]; d = h[3]; e = h[4]; f = h[5]; g = h[6]; k = h[7];
  for (int i = 0; i < 64; i++) {
    t1 = k + (ROR(e, 6) ^ ROR(e, 11) ^ ROR(e, 25)) + ((e & f) ^ (~e & g)) + K256[i] + w[i];
    t2 = (ROR(a, 2) ^ ROR(a, 13) ^ ROR(a, 22)) + ((a & b) ^ (a & c) ^ (b & c));
    k = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
  }
  h[0] += a; h[1] += b; h[2] += c; h[3] += d; h[4] += e; h[5] += f; h[6] += g; h[7] += k;
}
static void sha256_hex(const unsigned char *m, size_t n, char out[65]) {
  uint32_t h[8] = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
  unsigned char blk[128]; size_t i = 0;
  for (; i + 64 <= n; i += 64) sha_block(h, m + i);
  size_t r = n - i; memcpy(blk, m + i, r); blk[r++] = 0x80;
  size_t tot = r <= 56 ? 64 : 128; memset(blk + r, 0, tot - r);
  uint64_t bits = (uint64_t)n * 8;
  for (int j = 0; j < 8; j++) blk[tot - 1 - j] = (unsigned char)(bits >> (8 * j));
  sha_block(h, blk); if (tot == 128) sha_block(h, blk + 64);
  for (int j = 0; j < 8; j++) sprintf(out + 8 * j, "%08x", h[j]);
}

/* ---------------------------------------------------------------- persistent refcounted AVL rope */
enum { MAXL = 1024, MINL = 256, TGT = 768 };
typedef struct R { int rc, h; long n, c, l; struct R *a, *b; unsigned char *s; } R;
static R EMPTY_LEAF = {1, 1, 0, 0, 0, NULL, NULL, NULL};
static R *ref(R *r) { r->rc++; return r; }
static void unref(R *r) {
  if (--r->rc > 0 || r == &EMPTY_LEAF) return;
  if (r->a) { unref(r->a); unref(r->b); } else free(r->s);
  free(r);
}
static R *empty(void) { return ref(&EMPTY_LEAF); }
static long chars_in(const unsigned char *s, long n) { long c = 0; for (long i = 0; i < n; i++) c += (s[i] & 0xc0) != 0x80; return c; }
static long nls_in(const unsigned char *s, long n) { long c = 0; for (long i = 0; i < n; i++) c += s[i] == '\n'; return c; }
static R *mkleaf_counts(unsigned char *s, long n, long c, long l) { /* takes ownership of s */
  R *r = xmalloc(sizeof *r); r->rc = 1; r->h = 1; r->n = n; r->c = c; r->l = l; r->a = r->b = NULL; r->s = s;
  return r;
}
static R *mkleaf(unsigned char *s, long n) { return mkleaf_counts(s, n, chars_in(s, n), nls_in(s, n)); }
static unsigned char *dup(const unsigned char *s, long n) { unsigned char *p = xmalloc((size_t)n); if (n) memcpy(p, s, (size_t)n); return p; }
static R *mknode(R *a, R *b) { /* consumes a and b */
  R *r = xmalloc(sizeof *r); r->rc = 1; r->h = 1 + (a->h > b->h ? a->h : b->h);
  r->n = a->n + b->n; r->c = a->c + b->c; r->l = a->l + b->l; r->a = a; r->b = b; r->s = NULL;
  return r;
}
static R *bal(R *a, R *b) { /* consumes */
  if (a->h > b->h + 1) {
    R *x = ref(a->a), *y = ref(a->b); unref(a);
    if (x->h >= y->h) return mknode(x, mknode(y, b));
    R *y1 = ref(y->a), *y2 = ref(y->b); unref(y);
    return mknode(mknode(x, y1), mknode(y2, b));
  }
  if (b->h > a->h + 1) {
    R *x = ref(b->a), *y = ref(b->b); unref(b);
    if (y->h >= x->h) return mknode(mknode(a, x), y);
    R *x1 = ref(x->a), *x2 = ref(x->b); unref(x);
    return mknode(mknode(a, x1), mknode(x2, y));
  }
  return mknode(a, b);
}
static R *join(R *a, R *b) { /* consumes */
  if (a->n == 0) { unref(a); return b; }
  if (b->n == 0) { unref(b); return a; }
  if (a->h > b->h + 1) { R *x = ref(a->a), *y = ref(a->b); unref(a); return bal(x, join(y, b)); }
  if (b->h > a->h + 1) { R *x = ref(b->a), *y = ref(b->b); unref(b); return bal(join(a, x), y); }
  return mknode(a, b);
}
static R *last_leaf(R *r) { while (r->a) r = r->b; return r; }
static R *first_leaf(R *r) { while (r->a) r = r->a; return r; }
static R *drop_last(R *r) { return r->a ? join(ref(r->a), drop_last(r->b)) : empty(); }   /* borrows */
static R *drop_first(R *r) { return r->a ? join(drop_first(r->a), ref(r->b)) : empty(); } /* borrows */
static long back_to_boundary(const unsigned char *s, long n, long i) { while (i > 0 && i < n && (s[i] & 0xc0) == 0x80) i--; return i; }
static R *build(R **v, long lo, long hi) { if (hi - lo == 1) return v[lo]; long m = (lo + hi) / 2; return mknode(build(v, lo, m), build(v, m, hi)); }
static R *of_str(const unsigned char *s, long n) { /* borrows s */
  if (n == 0) return empty();
  long cap = n / (TGT - 3) + 2, k = 0; R **v = xmalloc(sizeof(R *) * (size_t)cap);
  for (long i = 0; i < n;) {
    long want = i + TGT, e = want + MINL >= n ? n : back_to_boundary(s, n, want);
    v[k++] = mkleaf(dup(s + i, e - i), e - i); i = e;
  }
  R *r = build(v, 0, k); free(v); return r;
}
static R *leaves_of(unsigned char *s, long n) { if (n <= MAXL) return mkleaf(s, n); R *r = of_str(s, n); free(s); return r; } /* consumes s */
static unsigned char *cat3(const unsigned char *a, long an, const unsigned char *b, long bn, const unsigned char *c, long cn) {
  unsigned char *p = xmalloc((size_t)(an + bn + cn));
  if (an) memcpy(p, a, (size_t)an);
  if (bn) memcpy(p + an, b, (size_t)bn);
  if (cn) memcpy(p + an + bn, c, (size_t)cn);
  return p;
}
static R *seam(R *a, unsigned char *c, long cn, R *b) { /* consumes all */
  if (cn >= MINL || a->n == 0 || b->n == 0) return join(join(a, leaves_of(c, cn)), b);
  R *lt = last_leaf(a); unsigned char *c2 = cat3(lt->s, lt->n, c, cn, NULL, 0); long c2n = lt->n + cn; free(c);
  R *a2 = drop_last(a); unref(a);
  return join(join(a2, leaves_of(c2, c2n)), b);
}
static R *concat(R *a, R *b) { /* consumes */
  if (a->n == 0) { unref(a); return b; }
  if (b->n == 0) { unref(b); return a; }
  R *x = last_leaf(a), *y = first_leaf(b);
  if (x->n >= MINL && y->n >= MINL) return join(a, b);
  unsigned char *c = cat3(x->s, x->n, y->s, y->n, NULL, 0); long cn = x->n + y->n;
  R *a2 = drop_last(a), *b2 = drop_first(b); unref(a); unref(b);
  return seam(a2, c, cn, b2);
}
static void split_at(R *r, long i, R **p, R **q) { /* borrows r; owned results */
  if (!r->a) {
    if (i <= 0) { *p = empty(); *q = ref(r); return; }
    if (i >= r->n) { *p = ref(r); *q = empty(); return; }
    *p = mkleaf(dup(r->s, i), i); *q = mkleaf(dup(r->s + i, r->n - i), r->n - i); return;
  }
  long na = r->a->n; R *t;
  if (i == na) { *p = ref(r->a); *q = ref(r->b); return; }
  if (i < na) { split_at(r->a, i, p, &t); *q = join(t, ref(r->b)); return; }
  split_at(r->b, i - na, &t, q); *p = join(ref(r->a), t);
}
static R *ins_leaf(R *r, long i, const unsigned char *s, long sn, long cs, long ls) { /* borrows */
  if (!r->a) {
    unsigned char *t = cat3(r->s, i, s, sn, r->s + i, r->n - i);
    if (r->n + sn <= MAXL) return mkleaf_counts(t, r->n + sn, r->c + cs, r->l + ls);
    return leaves_of(t, r->n + sn);
  }
  if (i < r->a->n) { R *x = ins_leaf(r->a, i, s, sn, cs, ls); return x->h == r->a->h ? mknode(x, ref(r->b)) : join(x, ref(r->b)); }
  R *x = ins_leaf(r->b, i - r->a->n, s, sn, cs, ls);
  return x->h == r->b->h ? mknode(ref(r->a), x) : join(ref(r->a), x);
}
static R *rope_insert(R *r, long i, const unsigned char *s, long sn) { /* borrows */
  if (sn == 0) return ref(r);
  if (r->n == 0) return of_str(s, sn);
  if (sn <= MAXL) return ins_leaf(r, i, s, sn, chars_in(s, sn), nls_in(s, sn));
  R *p, *q; split_at(r, i, &p, &q);
  return concat(concat(p, of_str(s, sn)), q);
}
static R *del_leaf(R *r, long i, long j, int fst, int lst) { /* borrows; NULL when the general path is needed */
  if (!r->a) {
    long m = r->n - (j - i);
    if (m > 0 && (fst || lst || m >= MINL))
      return mkleaf_counts(cat3(r->s, i, r->s + j, r->n - j, NULL, 0), m, r->c - chars_in(r->s + i, j - i), r->l - nls_in(r->s + i, j - i));
    return NULL;
  }
  long na = r->a->n; R *x;
  if (j <= na) { x = del_leaf(r->a, i, j, fst, 0); return x ? mknode(x, ref(r->b)) : NULL; }
  if (i >= na) { x = del_leaf(r->b, i - na, j - na, 0, lst); return x ? mknode(ref(r->a), x) : NULL; }
  return NULL;
}
static R *rope_delete(R *r, long i, long j) { /* borrows */
  if (i == j) return ref(r);
  R *f = del_leaf(r, i, j, 1, 1);
  if (f) return f;
  R *p, *q, *q1, *q2; split_at(r, i, &p, &q); split_at(q, j - i, &q1, &q2); unref(q); unref(q1);
  return concat(p, q2);
}
static long c2b(R *r, long ci) {
  long acc = 0;
  while (r->a) { if (ci < r->a->c) r = r->a; else { ci -= r->a->c; acc += r->a->n; r = r->b; } }
  for (long i = 0;;) { /* ASCII words are skipped 8 bytes at a time (the counterpart of Alien's SIMD scanner) */
    uint64_t w;
    if (ci >= 8 && i + 8 <= r->n) { memcpy(&w, r->s + i, 8); if (!(w & 0x8080808080808080ull)) { i += 8; ci -= 8; continue; } }
    if (i >= r->n) return acc + r->n;
    if ((r->s[i] & 0xc0) == 0x80) { i++; continue; }
    if (ci == 0) return acc + i;
    ci--; i++;
  }
}
static long l2b(R *r, long k) {
  long acc = 0;
  while (r->a) { if (k <= r->a->l) r = r->a; else { k -= r->a->l; acc += r->a->n; r = r->b; } }
  long p = -1;
  for (long t = 0; t < k; t++) p = (long)((unsigned char *)memchr(r->s + p + 1, '\n', (size_t)(r->n - p - 1)) - r->s);
  return acc + p + 1;
}
static void substr(R *r, long i, long j, unsigned char *out, long *on) {
  if (i >= j || i >= r->n || j <= 0) return;
  if (!r->a) { long lo = i < 0 ? 0 : i, hi = j > r->n ? r->n : j; memcpy(out + *on, r->s + lo, (size_t)(hi - lo)); *on += hi - lo; return; }
  substr(r->a, i, j, out, on); substr(r->b, i - r->a->n, j - r->a->n, out, on);
}
static const char *WORDS[16] = {"the ", "quick ", "brown ", "fox ", "jumps\n", "\xc3\xa9", "\xe2\x82\xac", "\xf0\x9f\x98\x80", "over ",
  "lazy ", "dog\n", "\r\n", "\xce\xbb ", "data ", "rope ", "ok\n"};
static const char *SNIPS[8] = {"a", "hello ", "\n", "\xc3\xa9", "\xe2\x82\xac\x78", "\xf0\x9f\x98\x80\n", "line\r\n", "zz"};
static int rope_main(void) {
  unsigned char *doc = xmalloc(1048576); long dn = 0; uint32_t x = 2463534242u;
  for (;;) { x = xs(x); const char *w = WORDS[x % 16]; long wn = (long)strlen(w); if (dn + wn > 1048576) break; memcpy(doc + dn, w, (size_t)wn); dn += wn; }
  double t0 = now_ms();
  R *r = of_str(doc, dn), *snaps[16]; int ns = 0; x = 88172645u; uint32_t csum = 0;
  unsigned char *lbuf = xmalloc(1 << 22);
  for (long i = 0; i < 100000; i++) {
    if (i % 10000 == 0) snaps[ns++] = ref(r);
    uint32_t x1 = xs(x), x2 = xs(x1), x3 = xs(x2); x = x3;
    long op = x1 % 100, nc = r->c; R *nr = NULL;
    if (op < 45) {
      const char *t = SNIPS[x3 % 8];
      nr = rope_insert(r, c2b(r, (long)(x2 % (uint32_t)(nc + 1))), (const unsigned char *)t, (long)strlen(t));
    } else if (op < 90) {
      if (nc > 0) { long ci = (long)(x2 % (uint32_t)nc), cj = ci + 1 + (long)(x3 % 8); if (cj > nc) cj = nc; nr = rope_delete(r, c2b(r, ci), c2b(r, cj)); }
    } else {
      long k = (long)(x2 % (uint32_t)(r->l + 1)), st = k == 0 ? 0 : l2b(r, k), en = k == r->l ? r->n : l2b(r, k + 1), ln = 0;
      substr(r, st, en, lbuf, &ln);
      csum = csum * 31u + (uint32_t)ln + (ln > 0 ? lbuf[0] : 0u);
    }
    if (nr) { unref(r); r = nr; }
  }
  double ms = now_ms() - t0;
  unsigned char *txt = xmalloc((size_t)r->n); long tn = 0; substr(r, 0, r->n, txt, &tn);
  long snapsum = 0; for (int i = 0; i < ns; i++) { snapsum += snaps[i]->n; unref(snaps[i]); }
  char hex[65]; sha256_hex(txt, (size_t)tn, hex);
  printf("ms=%.3f sha256=%s checksum=%u snapsum=%ld len=%ld\n", ms, hex, csum, snapsum, tn);
  unref(r); free(txt); free(lbuf); free(doc);
  return 0;
}

/* ---------------------------------------------------------------- RGA (blocks of <= 64 elements) */
enum { BMAX = 64, BHALF = 32 };
typedef struct { int64_t id, key, origin; unsigned char dead, chn; char ch[4]; } Elem;
typedef struct { int ser, n, vis; Elem *els; } Blk;
typedef struct { Blk *blks; int nb, vis; } Chunk;
enum { CMAX = 64 };
typedef struct { int t; int64_t r, s, l, dep; int tn, ncp; char text[16]; } Op; /* text: up to 3 code points */
typedef struct { int64_t *keys; int64_t *vals; Op *ops; long cap, n; } Map; /* open addressing; key 0 never used */
static void map_init(Map *m, int with_ops) { m->cap = 1024; m->n = 0; m->keys = calloc((size_t)m->cap, 8); m->vals = calloc((size_t)m->cap, 8); m->ops = with_ops ? calloc((size_t)m->cap, sizeof(Op)) : NULL; }
static void map_free(Map *m) { free(m->keys); free(m->vals); free(m->ops); }
static long map_slot(Map *m, int64_t k) { uint64_t h = (uint64_t)k * 0x9e3779b97f4a7c15ull; long i = (long)(h >> 20) & (m->cap - 1); while (m->keys[i] && m->keys[i] != k) i = (i + 1) & (m->cap - 1); return i; }
static void map_put(Map *m, int64_t k, int64_t v, const Op *op);
static void map_grow(Map *m) {
  Map o = *m; m->cap *= 2; m->n = 0; m->keys = calloc((size_t)m->cap, 8); m->vals = calloc((size_t)m->cap, 8); m->ops = o.ops ? calloc((size_t)m->cap, sizeof(Op)) : NULL;
  for (long i = 0; i < o.cap; i++) if (o.keys[i]) map_put(m, o.keys[i], o.vals[i], o.ops ? &o.ops[i] : NULL);
  map_free(&o);
}
static void map_put(Map *m, int64_t k, int64_t v, const Op *op) {
  if ((m->n + 1) * 2 > m->cap) map_grow(m);
  long i = map_slot(m, k); if (!m->keys[i]) m->n++;
  m->keys[i] = k; m->vals[i] = v; if (op) m->ops[i] = *op;
}
static long map_find(Map *m, int64_t k) { long i = map_slot(m, k); return m->keys[i] ? i : -1; }
static void map_del(Map *m, long i) { /* backward-shift deletion keeps probe chains intact */
  long j = i; m->keys[i] = 0; m->n--;
  for (;;) {
    j = (j + 1) & (m->cap - 1); if (!m->keys[j]) return;
    long h = (long)(((uint64_t)m->keys[j] * 0x9e3779b97f4a7c15ull) >> 20) & (m->cap - 1);
    if ((j > i && (h <= i || h > j)) || (j < i && h <= i && h > j)) {
      m->keys[i] = m->keys[j]; m->vals[i] = m->vals[j]; if (m->ops) m->ops[i] = m->ops[j]; m->keys[j] = 0; i = j;
    }
  }
}
typedef struct { long ci, bi, off; } Pos;
typedef struct { int64_t r, clock, vc[8]; Chunk *chunks; long nc; int *bci, *bbi; long nbpos; Map where, pending; long prep[8]; long nvis; } Rga;
static int64_t pid(int64_t r, int64_t s) { return r << 36 | s; }
static void rga_init(Rga *d, int64_t r) { memset(d, 0, sizeof *d); d->r = r; map_init(&d->where, 0); map_init(&d->pending, 1); }
static void rga_free(Rga *d) {
  for (long c = 0; c < d->nc; c++) { for (int b = 0; b < d->chunks[c].nb; b++) free(d->chunks[c].blks[b].els); free(d->chunks[c].blks); }
  free(d->chunks); free(d->bci); free(d->bbi); map_free(&d->where); map_free(&d->pending);
}
static Blk *blk_at(Rga *d, long ci, long bi) { return &d->chunks[ci].blks[bi]; }
static int find(Rga *d, int64_t id, Pos *p) {
  long s = map_find(&d->where, id); if (s < 0) return 0;
  long ser = d->where.vals[s]; p->ci = d->bci[ser]; p->bi = d->bbi[ser]; Blk *b = blk_at(d, p->ci, p->bi);
  for (long o = 0; o < b->n; o++) if (b->els[o].id == id) { p->off = o; return 1; }
  return 0;
}
static int next_blk(Rga *d, long *ci, long *bi) {
  if (*bi + 1 < d->chunks[*ci].nb) { (*bi)++; return 1; }
  if (*ci + 1 < d->nc) { (*ci)++; *bi = 0; return 1; }
  return 0;
}
static void skip(Rga *d, Pos *p, int64_t key) {
  for (;;) {
    Blk *b = blk_at(d, p->ci, p->bi);
    if (p->off < b->n) { if (b->els[p->off].key > key) { p->off++; continue; } return; }
    long ci = p->ci, bi = p->bi;
    if (next_blk(d, &ci, &bi) && blk_at(d, ci, bi)->els[0].key > key) { p->ci = ci; p->bi = bi; p->off = 1; continue; }
    return;
  }
}
/* Cuts els (n) into pieces of at most BHALF; first serial ser0, then nxt..; returns the piece count and next serial. */
static long cut_blocks(const Elem *els, long n, int ser0, int nxt, Blk *out, int *next_ser) {
  long pk = (n + BHALF - 1) / BHALF, sz = (n + pk - 1) / pk, cnt = 0; int ser = ser0;
  for (long i = 0; i < n; i += sz, cnt++) {
    long e = i + sz > n ? n : i + sz; Blk *b = &out[cnt];
    b->ser = ser; b->n = (int)(e - i); b->els = xmalloc(sizeof(Elem) * (size_t)b->n); memcpy(b->els, els + i, sizeof(Elem) * (size_t)b->n);
    b->vis = 0; for (int j = 0; j < b->n; j++) b->vis += !b->els[j].dead;
    ser = nxt; nxt++;
  }
  *next_ser = ser; return cnt;
}
static void relayout(Rga *d, Blk *pieces, long np, int nser) {
  for (long p = 0; p < np; p++) for (int j = 0; j < pieces[p].n; j++) map_put(&d->where, pieces[p].els[j].id, pieces[p].ser, NULL);
  free(d->bci); free(d->bbi); d->nbpos = nser; d->bci = xmalloc(sizeof(int) * (size_t)nser); d->bbi = xmalloc(sizeof(int) * (size_t)nser);
  for (long c = 0; c < d->nc; c++) for (int b = 0; b < d->chunks[c].nb; b++) { d->bci[d->chunks[c].blks[b].ser] = (int)c; d->bbi[d->chunks[c].blks[b].ser] = b; }
}
/* Replaces chunk ci by chunks of at most CMAX/2 blocks over blks (nb), taking ownership of the block structs. */
static void regroup_into(Rga *d, long ci, Blk *blks, long nb, int replace) {
  long half = CMAX / 2, cnt = (nb + half - 1) / half;
  d->chunks = realloc(d->chunks, sizeof(Chunk) * (size_t)(d->nc + cnt));
  long tail = d->nc - ci - (replace ? 1 : 0);
  if (replace) free(d->chunks[ci].blks);
  memmove(d->chunks + ci + cnt, d->chunks + ci + (replace ? 1 : 0), sizeof(Chunk) * (size_t)tail);
  for (long k = 0; k < cnt; k++) {
    long s0 = k * half, e = s0 + half > nb ? nb : s0 + half; Chunk *c = &d->chunks[ci + k];
    c->nb = (int)(e - s0); c->blks = xmalloc(sizeof(Blk) * (size_t)CMAX * 2); memcpy(c->blks, blks + s0, sizeof(Blk) * (size_t)c->nb);
    c->vis = 0; for (int b = 0; b < c->nb; b++) c->vis += c->blks[b].vis;
  }
  d->nc += cnt - (replace ? 1 : 0);
}
static void insert_at(Rga *d, Pos p, Elem *nw, int k) {
  d->nvis += k;
  if (d->nc == 0) {
    Blk pieces[4]; int nser; long np = cut_blocks(nw, k, 0, 1, pieces, &nser);
    regroup_into(d, 0, pieces, np, 0); relayout(d, pieces, np, nser); return;
  }
  Chunk *c = &d->chunks[p.ci]; Blk *b = &c->blks[p.bi]; long n = b->n + k;
  Elem *els = xmalloc(sizeof(Elem) * (size_t)n);
  memcpy(els, b->els, sizeof(Elem) * (size_t)p.off); memcpy(els + p.off, nw, sizeof(Elem) * (size_t)k);
  memcpy(els + p.off + k, b->els + p.off, sizeof(Elem) * (size_t)(b->n - p.off));
  if (n <= BMAX) {
    free(b->els); b->els = els; b->n = (int)n; b->vis += k; c->vis += k;
    for (int j = 0; j < k; j++) map_put(&d->where, nw[j].id, b->ser, NULL);
    return;
  }
  Blk pieces[8]; int nser; long np = cut_blocks(els, n, b->ser, (int)d->nbpos, pieces, &nser); free(els); free(b->els);
  long nb = c->nb - 1 + np;
  if (nb <= CMAX * 2) { /* blocks array has room for 2 * CMAX */
    memmove(c->blks + p.bi + np, c->blks + p.bi + 1, sizeof(Blk) * (size_t)(c->nb - p.bi - 1));
    memcpy(c->blks + p.bi, pieces, sizeof(Blk) * (size_t)np); c->nb = (int)nb; c->vis += k;
  }
  if (nb > CMAX) { Blk *tmp = xmalloc(sizeof(Blk) * (size_t)nb); memcpy(tmp, c->blks, sizeof(Blk) * (size_t)nb); regroup_into(d, p.ci, tmp, nb, 1); free(tmp); }
  relayout(d, pieces, np, nser);
}
static int cp_len(unsigned char b) { return b < 0x80 ? 1 : b < 0xe0 ? 2 : b < 0xf0 ? 3 : 4; }
static void integrate(Rga *d, const Op *op, const Pos *q) {
  int64_t last, top;
  if (op->t == 1) {
    Elem nw[3]; int64_t prev = op->dep; int k = 0;
    for (int i = 0; i < op->tn; k++) {
      int cl = cp_len((unsigned char)op->text[i]); int64_t id = pid(op->r, op->s + k);
      nw[k].id = id; nw[k].key = (op->l + k) << 24 | op->r; nw[k].origin = prev; nw[k].dead = 0; nw[k].chn = (unsigned char)cl;
      memcpy(nw[k].ch, op->text + i, (size_t)cl); prev = id; i += cl;
    }
    Pos p = {0, 0, 0};
    if (d->nc > 0) { if (q) { p = *q; p.off++; } skip(d, &p, nw[0].key); }
    insert_at(d, p, nw, k);
    last = op->s + k - 1; top = op->l + k - 1;
  } else {
    Chunk *c = &d->chunks[q->ci]; Blk *b = &c->blks[q->bi];
    if (!b->els[q->off].dead) { b->els[q->off].dead = 1; b->vis--; c->vis--; d->nvis--; }
    last = op->s; top = op->l;
  }
  d->vc[op->r] = last; if (top > d->clock) d->clock = top;
}
enum { DUP, BAD, WAIT, READY };
static int readiness(Rga *d, const Op *op, Pos *q, int *hasq) {
  int64_t k = op->t == 1 ? op->ncp : 1, have = d->vc[op->r]; *hasq = 0;
  if (op->s + k - 1 <= have) return DUP;
  if (op->s <= have) return BAD;
  if (op->s > have + 1) return WAIT;
  if (op->dep == 0) return READY;
  if (!find(d, op->dep, q)) return WAIT;
  if (op->l > (blk_at(d, q->ci, q->bi)->els[q->off].key >> 24)) { *hasq = 1; return READY; }
  return BAD;
}
static Op trim(Rga *d, const Op *op) {
  Op o = *op; int64_t have = d->vc[op->r];
  if (op->t == 1 && op->s <= have && have < op->s + op->ncp - 1) {
    int64_t n = have - op->s + 1; int i = 0;
    for (int64_t c = 0; c < n; c++) i += cp_len((unsigned char)op->text[i]);
    o.s = op->s + n; o.l = op->l + n; o.dep = pid(op->r, op->s + n - 1); o.tn = op->tn - i; o.ncp = op->ncp - (int)n;
    memmove(o.text, op->text + i, (size_t)o.tn);
  }
  return o;
}
static void enqueue(Rga *d, const Op *op) {
  if (op->t == 2) { if (map_find(&d->pending, pid(op->r, op->s)) < 0) { map_put(&d->pending, pid(op->r, op->s), 0, op); d->prep[op->r]++; } return; }
  for (int j = 0, i = 0; i < op->tn; j++) {
    int cl = cp_len((unsigned char)op->text[i]); Op u = {1, op->r, op->s + j, op->l + j, j == 0 ? op->dep : pid(op->r, op->s + j - 1), cl, 1, {0}};
    memcpy(u.text, op->text + i, (size_t)cl); i += cl;
    if (map_find(&d->pending, pid(u.r, u.s)) < 0) { map_put(&d->pending, pid(u.r, u.s), 0, &u); d->prep[u.r]++; }
  }
}
static void drain(Rga *d) {
  for (int moved = 1; moved;) {
    moved = 0;
    for (int r = 0; r < 8; r++) {
      while (d->prep[r] > 0) {
        long i = map_find(&d->pending, pid(r, d->vc[r] + 1)); if (i < 0) break;
        Op op = d->pending.ops[i]; Pos q; int hq; int rd = readiness(d, &op, &q, &hq); if (rd == WAIT) break;
        map_del(&d->pending, i); d->prep[r]--;
        if (rd == READY) { integrate(d, &op, hq ? &q : NULL); moved = 1; }
      }
    }
  }
}
static void apply(Rga *d, const Op *op0) {
  Op op = trim(d, op0); Pos q; int hq; int rd = readiness(d, &op, &q, &hq);
  if (rd == READY) { integrate(d, &op, hq ? &q : NULL); drain(d); } else if (rd == WAIT) enqueue(d, &op);
}
static Pos vis_pos(Rga *d, long i) {
  for (long c = 0; c < d->nc; c++) {
    Chunk *ch = &d->chunks[c]; if (i >= ch->vis) { i -= ch->vis; continue; }
    for (long b = 0; b < ch->nb; b++) {
      Blk *k = &ch->blks[b]; if (i >= k->vis) { i -= k->vis; continue; }
      for (long o = 0; o < k->n; o++) if (!k->els[o].dead) { if (i == 0) { Pos p = {c, b, o}; return p; } i--; }
    }
  }
  abort();
}
typedef struct { Op *v; long n, cap; } OpVec;
static void push_op(OpVec *v, const Op *op) { if (v->n == v->cap) { v->cap = v->cap ? v->cap * 2 : 256; v->v = realloc(v->v, sizeof(Op) * (size_t)v->cap); } v->v[v->n++] = *op; }
static const char *RSNIPS[6] = {"a", "bc", "\xc3\xa9", "\xf0\x9f\x98\x80z", "\n", "xyz"};
static int ncp_of(const char *s) { int n = 0; for (int i = 0; s[i]; i += cp_len((unsigned char)s[i])) n++; return n; }
static void local_insert(Rga *d, long pos, const char *t, OpVec *out) {
  int64_t o = 0; if (pos > 0) { Pos p = vis_pos(d, pos - 1); o = blk_at(d, p.ci, p.bi)->els[p.off].id; }
  Op op = {1, d->r, d->vc[d->r] + 1, d->clock + 1, o, (int)strlen(t), ncp_of(t), {0}}; memcpy(op.text, t, strlen(t));
  apply(d, &op); push_op(out, &op);
}
static void local_delete(Rga *d, long pos, long n, OpVec *out) {
  int64_t ids[2]; long k = 0; Pos p = vis_pos(d, pos);
  while (k < n) {
    Blk *b = blk_at(d, p.ci, p.bi);
    if (p.off >= b->n) { next_blk(d, &p.ci, &p.bi); p.off = 0; continue; }
    if (!b->els[p.off].dead) ids[k++] = b->els[p.off].id;
    p.off++;
  }
  for (long j = 0; j < k; j++) { Op op = {2, d->r, d->vc[d->r] + 1, d->clock + 1, ids[j], 0, 0, {0}}; apply(d, &op); push_op(out, &op); }
}
static char *rga_text(Rga *d, long *len) {
  long n = 0;
  for (long c = 0; c < d->nc; c++) for (int b = 0; b < d->chunks[c].nb; b++) for (int o = 0; o < d->chunks[c].blks[b].n; o++) n += 4;
  char *s = xmalloc((size_t)n + 1); long p = 0;
  for (long c = 0; c < d->nc; c++) for (int b = 0; b < d->chunks[c].nb; b++) for (int o = 0; o < d->chunks[c].blks[b].n; o++) {
    Elem *e = &d->chunks[c].blks[b].els[o]; if (!e->dead) { memcpy(s + p, e->ch, e->chn); p += e->chn; }
  }
  s[p] = 0; *len = p; return s;
}
static long rga_elems(Rga *d) { long n = 0; for (long c = 0; c < d->nc; c++) for (int b = 0; b < d->chunks[c].nb; b++) n += d->chunks[c].blks[b].n; return n; }
static uint32_t gx;
static void deliver(Rga *reps, OpVec *prev, int i) {
  OpVec v = {0}; for (long j = 0; j < prev[(i + 1) % 3].n; j++) push_op(&v, &prev[(i + 1) % 3].v[j]);
  for (long j = 0; j < prev[(i + 2) % 3].n; j++) push_op(&v, &prev[(i + 2) % 3].v[j]);
  for (long k = v.n - 1; k > 0; k--) { gx = xs(gx); long j = (long)(gx % (uint32_t)(k + 1)); Op t = v.v[k]; v.v[k] = v.v[j]; v.v[j] = t; }
  for (long j = 0; j < v.n; j++) apply(&reps[i], &v.v[j]);
  free(v.v);
}
static int rga_main(void) {
  double t0 = now_ms(); Rga reps[3]; OpVec cur[3] = {{0}}, prev[3] = {{0}}; long edits = 0;
  for (int i = 0; i < 3; i++) rga_init(&reps[i], i + 1);
  gx = 2463534242u;
  while (edits < 50000) {
    for (int i = 0; i < 3; i++) for (int e = 0; e < 25; e++) {
      Rga *d = &reps[i]; uint32_t x1 = xs(gx), x2 = xs(x1), x3 = xs(x2); gx = x3; long n = d->nvis;
      if (n == 0 || x1 % 100 < 60) local_insert(d, (long)(x2 % (uint32_t)(n + 1)), RSNIPS[x3 % 6], &cur[i]);
      else { long p = (long)(x2 % (uint32_t)n), k = p + 2 > n ? 1 : 1 + (long)(x3 % 2); local_delete(d, p, k, &cur[i]); }
      edits++;
    }
    for (int i = 0; i < 3; i++) deliver(reps, prev, i);
    for (int i = 0; i < 3; i++) { free(prev[i].v); prev[i] = cur[i]; cur[i].v = NULL; cur[i].n = cur[i].cap = 0; }
  }
  for (int i = 0; i < 3; i++) deliver(reps, prev, i);
  double ms = now_ms() - t0;
  long la, lb, lc; char *ta = rga_text(&reps[0], &la), *tb = rga_text(&reps[1], &lb), *tc = rga_text(&reps[2], &lc);
  int conv = la == lb && la == lc && !memcmp(ta, tb, (size_t)la) && !memcmp(ta, tc, (size_t)la);
  long elems = rga_elems(&reps[0]);
  char hex[65]; sha256_hex((unsigned char *)ta, (size_t)la, hex);
  printf("ms=%.3f sha256=%s converged=%d chars=%ld elems=%ld edits=%ld\n", ms, hex, conv, reps[0].nvis, elems, edits);
  free(ta); free(tb); free(tc);
  for (int i = 0; i < 3; i++) { rga_free(&reps[i]); free(prev[i].v); free(cur[i].v); }
  return 0;
}

int main(int argc, char **argv) { return argc > 1 && !strcmp(argv[1], "rga") ? rga_main() : rope_main(); }
