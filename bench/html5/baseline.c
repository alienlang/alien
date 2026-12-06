/* C11 -O3 baseline for bench/html5: parse, 200 querySelectorAll queries, and allowlist sanitize + serialize.
 * Implements the benchmark document profile (well-formed HTML5 with explicit end tags, raw-text script/style/
 * iframe, RCDATA title/textarea, named and numeric character references) with an arena DOM, a right-to-left
 * CSS selector matcher (type, universal, #id, .class, attribute operators, :not, structural pseudo-classes,
 * :nth-*(An+B), the four combinators and selector lists) and the same allowlist rules as exp.html5_sanitize.
 * Usage: baseline <dir> <parse|query|sanitize> <verify|time>
 */
#define _POSIX_C_SOURCE 199309L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct { char *p; size_t n, cap; } Buf;

static void die(const char *m) { fprintf(stderr, "baseline: %s\n", m); exit(1); }

static void buf_reserve(Buf *b, size_t extra) {
  if (b->n + extra <= b->cap) return;
  size_t c = b->cap ? b->cap * 2 : 4096;
  while (c < b->n + extra) c *= 2;
  char *q = realloc(b->p, c);
  if (!q) die("out of memory");
  b->p = q; b->cap = c;
}
static void buf_put(Buf *b, const char *s, size_t n) { buf_reserve(b, n); memcpy(b->p + b->n, s, n); b->n += n; }
static void buf_puts(Buf *b, const char *s) { buf_put(b, s, strlen(s)); }
static void buf_putc(Buf *b, char c) { buf_reserve(b, 1); b->p[b->n++] = c; }

/* ---------- DOM ---------- */
enum { K_DOC, K_ELEM, K_TEXT, K_COMMENT, K_DOCTYPE };
typedef struct {
  int kind, tag, parent, first, last, next, prev;
  int attr0, nattr;      /* attribute records */
  size_t s0, slen;       /* text/comment/doctype data in pool */
  int esib, nelem;       /* element sibling position, element child count */
} Node;
typedef struct { size_t n0, nlen, v0, vlen; } Attr;
typedef struct {
  Node *nodes; int nn, ncap;
  Attr *attrs; int na, nacap;
  Buf pool;
  int *elems; int ne;    /* element ids in document order */
  int *eindex;           /* node id -> element index */
} Doc;

/* tag interning: open-addressing FNV-1a table */
#define MAXTAGS 4096
#define TAGSLOTS 8192
static char *tag_names[MAXTAGS];
static size_t tag_lens[MAXTAGS];
static int tag_slot[TAGSLOTS];
static int ntags;
static uint32_t fnv(const char *s, size_t n) { uint32_t h = 2166136261u; for (size_t i = 0; i < n; i++) { h ^= (unsigned char)s[i]; h *= 16777619u; } return h; }
static int tag_lookup(const char *s, size_t n) {
  for (uint32_t h = fnv(s, n) & (TAGSLOTS - 1);; h = (h + 1) & (TAGSLOTS - 1)) {
    int t = tag_slot[h] - 1;
    if (t < 0) return -1;
    if (tag_lens[t] == n && memcmp(tag_names[t], s, n) == 0) return t;
  }
}
static int tag_intern(const char *s, size_t n) {
  int t = tag_lookup(s, n);
  if (t >= 0) return t;
  if (ntags >= MAXTAGS) die("too many tag names");
  char *c = malloc(n + 1);
  if (!c) die("out of memory");
  memcpy(c, s, n); c[n] = 0;
  tag_names[ntags] = c; tag_lens[ntags] = n;
  uint32_t h = fnv(s, n) & (TAGSLOTS - 1);
  while (tag_slot[h]) h = (h + 1) & (TAGSLOTS - 1);
  tag_slot[h] = ntags + 1;
  return ntags++;
}
static int T_SCRIPT, T_STYLE, T_IFRAME, T_TITLE, T_TEXTAREA, T_HTML, T_HEAD, T_BODY;

static int is_void(int t) {
  static const char *v[] = {"area","base","br","col","embed","hr","img","input","link","meta","source","track","wbr","param","keygen",0};
  for (int i = 0; v[i]; i++) if (strcmp(tag_names[t], v[i]) == 0) return 1;
  return 0;
}
static unsigned char void_tab[MAXTAGS], raw_tab[MAXTAGS];   /* raw_tab: 1 RAWTEXT, 2 RCDATA */

static int node_new(Doc *d, int kind) {
  if (d->nn == d->ncap) {
    d->ncap = d->ncap ? d->ncap * 2 : 1024;
    d->nodes = realloc(d->nodes, sizeof(Node) * (size_t)d->ncap);
    if (!d->nodes) die("out of memory");
  }
  Node *x = &d->nodes[d->nn];
  memset(x, 0, sizeof *x);
  x->kind = kind; x->tag = -1; x->parent = x->first = x->last = x->next = x->prev = -1;
  return d->nn++;
}
static void append_child(Doc *d, int p, int c) {
  Node *P = &d->nodes[p], *C = &d->nodes[c];
  C->parent = p; C->prev = P->last; C->next = -1;
  if (P->last >= 0) d->nodes[P->last].next = c; else P->first = c;
  P->last = c;
}

/* ---------- character references ---------- */
static void put_utf8(Buf *b, uint32_t cp) {
  char t[4];
  if (cp < 0x80) { buf_putc(b, (char)cp); return; }
  if (cp < 0x800) { t[0] = (char)(0xC0 | (cp >> 6)); t[1] = (char)(0x80 | (cp & 63)); buf_put(b, t, 2); return; }
  if (cp < 0x10000) { t[0] = (char)(0xE0 | (cp >> 12)); t[1] = (char)(0x80 | ((cp >> 6) & 63)); t[2] = (char)(0x80 | (cp & 63)); buf_put(b, t, 3); return; }
  t[0] = (char)(0xF0 | (cp >> 18)); t[1] = (char)(0x80 | ((cp >> 12) & 63)); t[2] = (char)(0x80 | ((cp >> 6) & 63)); t[3] = (char)(0x80 | (cp & 63));
  buf_put(b, t, 4);
}
static const struct { const char *name; uint32_t cp; } ents[] = {
  {"amp",38},{"lt",60},{"gt",62},{"quot",34},{"apos",39},{"nbsp",160},{"copy",169},{"mdash",8212},{"ndash",8211},
  {"hellip",8230},{"ldquo",8220},{"rdquo",8221},{"lsquo",8216},{"rsquo",8217},{0,0}};
/* Decodes s[a..b) into the pool, returning its offset. */
static size_t decode(Doc *d, const char *s, size_t a, size_t b) {
  size_t off = d->pool.n;
  size_t i = a;
  while (i < b) {
    const char *amp = memchr(s + i, '&', b - i);
    size_t j = amp ? (size_t)(amp - s) : b;
    buf_put(&d->pool, s + i, j - i);
    if (j >= b) break;
    i = j + 1;
    if (i < b && s[i] == '#') {
      size_t k = i + 1; uint32_t v = 0; int hex = 0, digits = 0;
      if (k < b && (s[k] == 'x' || s[k] == 'X')) { hex = 1; k++; }
      while (k < b) {
        char c = s[k]; int dv;
        if (c >= '0' && c <= '9') dv = c - '0';
        else if (hex && c >= 'a' && c <= 'f') dv = c - 'a' + 10;
        else if (hex && c >= 'A' && c <= 'F') dv = c - 'A' + 10;
        else break;
        if (v < 0x110000) v = v * (hex ? 16u : 10u) + (uint32_t)dv;
        digits++; k++;
      }
      if (digits && k < b && s[k] == ';') {
        if (v == 0 || v > 0x10FFFF || (v >= 0xD800 && v <= 0xDFFF)) v = 0xFFFD;
        put_utf8(&d->pool, v); i = k + 1; continue;
      }
      buf_putc(&d->pool, '&'); continue;
    }
    int done = 0;
    for (int e = 0; ents[e].name; e++) {
      size_t L = strlen(ents[e].name);
      if (i + L < b && memcmp(s + i, ents[e].name, L) == 0 && s[i + L] == ';') {
        put_utf8(&d->pool, ents[e].cp); i += L + 1; done = 1; break;
      }
    }
    if (!done) buf_putc(&d->pool, '&');
  }
  return off;
}

/* ---------- parser ---------- */
static int is_ws(char c) { return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\f'; }
static char lower(char c) { return (c >= 'A' && c <= 'Z') ? (char)(c + 32) : c; }

static void add_text(Doc *d, int parent, const char *s, size_t a, size_t b, int raw) {
  if (a >= b) return;
  int last = d->nodes[parent].last;
  size_t off = raw ? (buf_put(&d->pool, s + a, b - a), d->pool.n - (b - a)) : decode(d, s, a, b);
  size_t len = d->pool.n - off;
  if (last >= 0 && d->nodes[last].kind == K_TEXT && d->nodes[last].s0 + d->nodes[last].slen == off) {
    d->nodes[last].slen += len; return;
  }
  int t = node_new(d, K_TEXT);
  d->nodes[t].s0 = off; d->nodes[t].slen = len;
  append_child(d, parent, t);
}

/* Finds the end of raw text for element tag t starting at i: the next "</name" followed by ws, '/' or '>'. */
static size_t raw_end(const char *s, size_t n, size_t i, int t) {
  const char *nm = tag_names[t]; size_t L = strlen(nm);
  while (i < n) {
    const char *lt = memchr(s + i, '<', n - i);
    if (!lt) return n;
    size_t j = (size_t)(lt - s);
    if (j + 2 + L <= n && s[j + 1] == '/') {
      size_t k = 0;
      while (k < L && lower(s[j + 2 + k]) == nm[k]) k++;
      if (k == L && (j + 2 + L == n || is_ws(s[j + 2 + L]) || s[j + 2 + L] == '/' || s[j + 2 + L] == '>')) return j;
    }
    i = j + 1;
  }
  return n;
}

static int stack[4096];

/* Parses s into d; frag skips doctype/html/head/body tags (body-context fragment of the benchmark profile). */
static void parse(Doc *d, const char *s, size_t n, int frag) {
  d->nn = 0; d->na = 0; d->pool.n = 0;
  int doc = node_new(d, K_DOC);
  int sp = 0; stack[sp++] = doc;
  size_t i = 0;
  char namebuf[256];
  while (i < n) {
    if (s[i] != '<') {
      const char *lt = memchr(s + i, '<', n - i);
      size_t j = lt ? (size_t)(lt - s) : n;
      add_text(d, stack[sp - 1], s, i, j, 0);
      i = j; continue;
    }
    if (i + 4 <= n && memcmp(s + i, "<!--", 4) == 0) {
      const char *e = strstr(s + i + 4, "-->");
      size_t j = e ? (size_t)(e - s) : n;
      {
        int c = node_new(d, K_COMMENT);
        size_t off = d->pool.n; buf_put(&d->pool, s + i + 4, j - (i + 4));
        d->nodes[c].s0 = off; d->nodes[c].slen = j - (i + 4);
        append_child(d, stack[sp - 1], c);
      }
      i = e ? j + 3 : n; continue;
    }
    if (i + 2 < n && s[i + 1] == '!') {
      const char *gt = memchr(s + i, '>', n - i);
      size_t j = gt ? (size_t)(gt - s) : n;
      if (!frag) {
        size_t k = i + 9; while (k < j && is_ws(s[k])) k++;
        size_t k2 = k; while (k2 < j && !is_ws(s[k2])) k2++;
        int c = node_new(d, K_DOCTYPE);
        size_t off = d->pool.n;
        for (size_t q = k; q < k2; q++) buf_putc(&d->pool, lower(s[q]));
        d->nodes[c].s0 = off; d->nodes[c].slen = k2 - k;
        append_child(d, doc, c);
      }
      i = j + 1; continue;
    }
    int end = (i + 1 < n && s[i + 1] == '/');
    size_t k = i + 1 + (size_t)end, nl = 0;
    while (k < n && !is_ws(s[k]) && s[k] != '>' && s[k] != '/') { if (nl < sizeof namebuf) namebuf[nl++] = lower(s[k]); k++; }
    int t = tag_intern(namebuf, nl);
    int skip = frag && (t == T_HTML || t == T_HEAD || t == T_BODY);
    if (end) {
      const char *gt = memchr(s + k, '>', n - k);
      i = gt ? (size_t)(gt - s) + 1 : n;
      if (skip) continue;
      for (int q = sp - 1; q > 0; q--) if (d->nodes[stack[q]].tag == t) { sp = q; break; }
      continue;
    }
    int el = skip ? -1 : node_new(d, K_ELEM);
    if (!skip) { d->nodes[el].tag = t; d->nodes[el].attr0 = d->na; }
    /* attributes */
    for (;;) {
      while (k < n && (is_ws(s[k]) || s[k] == '/')) k++;
      if (k >= n || s[k] == '>') break;
      size_t a0 = k;
      while (k < n && !is_ws(s[k]) && s[k] != '=' && s[k] != '>' && s[k] != '/') k++;
      size_t a1 = k;
      while (k < n && is_ws(s[k])) k++;
      size_t v0 = 0, v1 = 0; int hasv = 0;
      if (k < n && s[k] == '=') {
        k++; while (k < n && is_ws(s[k])) k++;
        if (k < n && (s[k] == '"' || s[k] == '\'')) {
          char q = s[k]; const char *e = memchr(s + k + 1, q, n - k - 1);
          v0 = k + 1; v1 = e ? (size_t)(e - s) : n; k = e ? v1 + 1 : n;
        } else { v0 = k; while (k < n && !is_ws(s[k]) && s[k] != '>') k++; v1 = k; }
        hasv = 1;
      }
      if (skip) continue;
      int dup = 0;
      for (int q = d->nodes[el].attr0; q < d->na; q++) {
        Attr *A = &d->attrs[q];
        if (A->nlen == a1 - a0) { size_t z = 0; while (z < A->nlen && d->pool.p[A->n0 + z] == lower(s[a0 + z])) z++; if (z == A->nlen) { dup = 1; break; } }
      }
      if (dup) continue;
      if (d->na == d->nacap) {
        d->nacap = d->nacap ? d->nacap * 2 : 1024;
        d->attrs = realloc(d->attrs, sizeof(Attr) * (size_t)d->nacap);
        if (!d->attrs) die("out of memory");
      }
      Attr *A = &d->attrs[d->na++];
      A->n0 = d->pool.n; for (size_t z = a0; z < a1; z++) buf_putc(&d->pool, lower(s[z])); A->nlen = a1 - a0;
      if (hasv) { A->v0 = decode(d, s, v0, v1); A->vlen = d->pool.n - A->v0; } else { A->v0 = d->pool.n; A->vlen = 0; }
    }
    i = k < n ? k + 1 : n;
    if (skip) continue;
    d->nodes[el].nattr = d->na - d->nodes[el].attr0;
    append_child(d, stack[sp - 1], el);
    if (void_tab[t]) continue;
    if (raw_tab[t]) {
      size_t j = raw_end(s, n, i, t);
      add_text(d, el, s, i, j, raw_tab[t] == 1);
      const char *gt = j < n ? memchr(s + j, '>', n - j) : NULL;
      i = gt ? (size_t)(gt - s) + 1 : n;
      continue;
    }
    if (sp >= 4096) die("nesting too deep");
    stack[sp++] = el;
  }
  /* element index and sibling positions */
  d->ne = 0;
  d->elems = realloc(d->elems, sizeof(int) * (size_t)(d->nn + 1));
  d->eindex = realloc(d->eindex, sizeof(int) * (size_t)(d->nn + 1));
  if (!d->elems || !d->eindex) die("out of memory");
  int cur = d->nodes[doc].first;
  while (cur >= 0) {
    Node *x = &d->nodes[cur];
    if (x->kind == K_ELEM) {
      d->eindex[cur] = d->ne; d->elems[d->ne++] = cur;
      Node *p = &d->nodes[x->parent];
      x->esib = ++p->nelem;
    }
    if (x->first >= 0) { cur = x->first; continue; }
    while (cur >= 0 && d->nodes[cur].next < 0) cur = d->nodes[cur].parent;
    if (cur >= 0) cur = d->nodes[cur].next;
  }
}

/* ---------- serialization ---------- */
static void esc(Buf *o, const char *s, size_t n, int attr) {
  size_t i = 0, run = 0;
  for (; i < n; i++) {
    unsigned char c = (unsigned char)s[i];
    const char *r = NULL; size_t skip = 1;
    if (c == '&') r = "&amp;";
    else if (c == '<') r = "&lt;";
    else if (c == '>') r = "&gt;";
    else if (attr && c == '"') r = "&quot;";
    else if (c == 0xC2 && i + 1 < n && (unsigned char)s[i + 1] == 0xA0) { r = "&nbsp;"; skip = 2; }
    if (r) { buf_put(o, s + run, i - run); buf_puts(o, r); i += skip - 1; run = i + 1; }
  }
  buf_put(o, s + run, n - run);
}
static void close_tag(Buf *o, int tag) { buf_puts(o, "</"); buf_put(o, tag_names[tag], tag_lens[tag]); buf_putc(o, '>'); }
static void serialize(Doc *d, Buf *o) {
  int cur = d->nodes[0].first;
  const char *P = d->pool.p;
  while (cur >= 0) {
    Node *x = &d->nodes[cur];
    if (x->kind == K_ELEM) {
      buf_putc(o, '<'); buf_put(o, tag_names[x->tag], tag_lens[x->tag]);
      for (int q = 0; q < x->nattr; q++) {
        Attr *A = &d->attrs[x->attr0 + q];
        buf_putc(o, ' '); buf_put(o, P + A->n0, A->nlen); buf_puts(o, "=\""); esc(o, P + A->v0, A->vlen, 1); buf_putc(o, '"');
      }
      buf_putc(o, '>');
      if (!void_tab[x->tag] && x->first >= 0) { cur = x->first; continue; }
    } else if (x->kind == K_TEXT) {
      int p = x->parent;
      if (d->nodes[p].kind == K_ELEM && raw_tab[d->nodes[p].tag] == 1) buf_put(o, P + x->s0, x->slen);
      else esc(o, P + x->s0, x->slen, 0);
    } else if (x->kind == K_COMMENT) {
      buf_puts(o, "<!--"); buf_put(o, P + x->s0, x->slen); buf_puts(o, "-->");
    } else if (x->kind == K_DOCTYPE) {
      buf_puts(o, "<!DOCTYPE "); buf_put(o, P + x->s0, x->slen); buf_putc(o, '>');
    }
    for (;;) {   /* close finished elements, then continue at the next sibling */
      Node *y = &d->nodes[cur];
      if (y->kind == K_ELEM && !void_tab[y->tag]) close_tag(o, y->tag);
      if (y->next >= 0) { cur = y->next; break; }
      cur = y->parent;
      if (cur <= 0) { cur = -1; break; }
    }
  }
}

/* ---------- selectors ---------- */
enum { S_TAG, S_ID, S_CLASS, S_ATTR, S_FIRST, S_LAST, S_ONLY, S_EMPTY, S_FIRSTT, S_LASTT, S_NTH, S_NTHL, S_NTHT, S_NTHLT, S_NOT };
typedef struct Simple {
  int kind, tag, op, a, b;   /* op: 0 exists 1 = 2 ~= 3 |= 4 ^= 5 $= 6 *= */
  char name[64]; char val[128]; size_t nlen, vlen;
  int inner, ninner;         /* :not argument simples in not_pool */
} Simple;
static Simple not_pool[2048];
static int not_n;
typedef struct { Simple s[8]; int ns; } Compound;
typedef struct { Compound c[8]; int comb[8]; int nc; } Complex;     /* c[0] = rightmost (subject) */
typedef struct { Complex x[4]; int nx; } Selector;

static size_t sel_ident(const char *q, size_t i, char *out, size_t cap, size_t *len) {
  size_t k = 0;
  while (q[i] && (q[i] == '-' || q[i] == '_' || (q[i] >= '0' && q[i] <= '9') || ((q[i] | 32) >= 'a' && (q[i] | 32) <= 'z') || (unsigned char)q[i] >= 128)) {
    if (k + 1 < cap) out[k++] = q[i];
    i++;
  }
  out[k] = 0; *len = k; return i;
}
static size_t parse_anb(const char *q, size_t i, int *a, int *b) {
  while (q[i] == ' ') i++;
  if (strncmp(q + i, "odd", 3) == 0) { *a = 2; *b = 1; return i + 3; }
  if (strncmp(q + i, "even", 4) == 0) { *a = 2; *b = 0; return i + 4; }
  int sign = 1; if (q[i] == '-') { sign = -1; i++; } else if (q[i] == '+') i++;
  int v = 0, digits = 0; while (q[i] >= '0' && q[i] <= '9') { v = v * 10 + (q[i] - '0'); i++; digits++; }
  if (q[i] == 'n') {
    *a = digits ? sign * v : sign; i++;
    while (q[i] == ' ') i++;
    if (q[i] == '+' || q[i] == '-') {
      int s2 = q[i] == '-' ? -1 : 1; i++; while (q[i] == ' ') i++;
      int w = 0; while (q[i] >= '0' && q[i] <= '9') { w = w * 10 + (q[i] - '0'); i++; }
      *b = s2 * w;
    } else *b = 0;
  } else { *a = 0; *b = sign * v; }
  while (q[i] == ' ') i++;
  return i;
}
static size_t parse_simple(const char *q, size_t i, Simple *s);
static size_t parse_compound(const char *q, size_t i, Compound *c) {
  c->ns = 0;
  if (q[i] == '*') i++;
  else if ((q[i] | 32) >= 'a' && (q[i] | 32) <= 'z') {
    Simple *s = &c->s[c->ns++]; memset(s, 0, sizeof *s); s->kind = S_TAG;
    i = sel_ident(q, i, s->name, sizeof s->name, &s->nlen);
    s->tag = tag_lookup(s->name, s->nlen);
    if (s->tag < 0) s->tag = -2;
  }
  while (q[i] == '#' || q[i] == '.' || q[i] == '[' || q[i] == ':') {
    if (c->ns >= 8) die("compound too long");
    i = parse_simple(q, i, &c->s[c->ns++]);
  }
  return i;
}
static size_t parse_simple(const char *q, size_t i, Simple *s) {
  memset(s, 0, sizeof *s);
  if (q[i] == '#') { s->kind = S_ID; return sel_ident(q, i + 1, s->name, sizeof s->name, &s->nlen); }
  if (q[i] == '.') { s->kind = S_CLASS; return sel_ident(q, i + 1, s->name, sizeof s->name, &s->nlen); }
  if (q[i] == '[') {
    s->kind = S_ATTR; i = sel_ident(q, i + 1, s->name, sizeof s->name, &s->nlen);
    if (q[i] == ']') { s->op = 0; return i + 1; }
    char o = q[i];
    if (o == '=') { s->op = 1; i++; }
    else { s->op = o == '~' ? 2 : o == '|' ? 3 : o == '^' ? 4 : o == '$' ? 5 : 6; i += 2; }
    char qc = q[i]; i++;
    size_t k = 0; while (q[i] && q[i] != qc) { if (k + 1 < sizeof s->val) s->val[k++] = q[i]; i++; }
    s->val[k] = 0; s->vlen = k; i++;
    while (q[i] == ' ') i++;
    return q[i] == ']' ? i + 1 : i;
  }
  /* pseudo-class */
  char nm[32]; size_t nl; i = sel_ident(q, i + 1, nm, sizeof nm, &nl);
  if (strcmp(nm, "first-child") == 0) s->kind = S_FIRST;
  else if (strcmp(nm, "last-child") == 0) s->kind = S_LAST;
  else if (strcmp(nm, "only-child") == 0) s->kind = S_ONLY;
  else if (strcmp(nm, "empty") == 0) s->kind = S_EMPTY;
  else if (strcmp(nm, "first-of-type") == 0) s->kind = S_FIRSTT;
  else if (strcmp(nm, "last-of-type") == 0) s->kind = S_LASTT;
  else if (strcmp(nm, "not") == 0) {
    s->kind = S_NOT; Compound tmp; i = parse_compound(q, i + 1, &tmp);
    if (not_n + tmp.ns > 2048) die("too many :not arguments");
    s->inner = not_n; s->ninner = tmp.ns;
    memcpy(&not_pool[not_n], tmp.s, sizeof(Simple) * (size_t)tmp.ns); not_n += tmp.ns;
    return q[i] == ')' ? i + 1 : i;
  } else {
    s->kind = strcmp(nm, "nth-child") == 0 ? S_NTH : strcmp(nm, "nth-last-child") == 0 ? S_NTHL
            : strcmp(nm, "nth-of-type") == 0 ? S_NTHT : S_NTHLT;
    i = parse_anb(q, i + 1, &s->a, &s->b);
    return q[i] == ')' ? i + 1 : i;
  }
  return i;
}
static void parse_selector(const char *q, Selector *sel) {
  size_t i = 0; sel->nx = 0;
  for (;;) {
    Complex *cx = &sel->x[sel->nx++];
    Compound parts[8]; int combs[8]; int np = 0;
    while (q[i] == ' ') i++;
    i = parse_compound(q, i, &parts[np++]);
    for (;;) {
      size_t j = i; while (q[j] == ' ') j++;
      if (!q[j] || q[j] == ',') { i = j; break; }
      int c = 0;
      if (q[j] == '>') { c = 1; j++; } else if (q[j] == '+') { c = 2; j++; } else if (q[j] == '~') { c = 3; j++; }
      while (q[j] == ' ') j++;
      combs[np - 1] = c;
      i = parse_compound(q, j, &parts[np++]);
    }
    cx->nc = np;
    for (int k = 0; k < np; k++) { cx->c[k] = parts[np - 1 - k]; if (k < np - 1) cx->comb[k] = combs[np - 2 - k]; }
    if (q[i] == ',') { i++; continue; }
    break;
  }
}

static int attr_find(Doc *d, int e, const char *nm, size_t nl) {
  Node *x = &d->nodes[e];
  for (int q = 0; q < x->nattr; q++) {
    Attr *A = &d->attrs[x->attr0 + q];
    if (A->nlen == nl && memcmp(d->pool.p + A->n0, nm, nl) == 0) return x->attr0 + q;
  }
  return -1;
}
static int has_token(const char *v, size_t n, const char *w, size_t wl) {
  size_t i = 0;
  while (i < n) {
    while (i < n && is_ws(v[i])) i++;
    size_t j = i; while (j < n && !is_ws(v[j])) j++;
    if (j > i && j - i == wl && memcmp(v + i, w, wl) == 0) return 1;
    i = j;
  }
  return 0;
}
static int prev_elem(Doc *d, int e) { int p = d->nodes[e].prev; while (p >= 0 && d->nodes[p].kind != K_ELEM) p = d->nodes[p].prev; return p; }
static int next_elem(Doc *d, int e) { int p = d->nodes[e].next; while (p >= 0 && d->nodes[p].kind != K_ELEM) p = d->nodes[p].next; return p; }
static int parent_elem(Doc *d, int e) { int p = d->nodes[e].parent; return (p >= 0 && d->nodes[p].kind == K_ELEM) ? p : -1; }
static int nth_ok(int a, int b, int i) {
  if (a == 0) return i == b;
  if (a > 0) return i >= b && (i - b) % a == 0;
  return i <= b && (b - i) % (-a) == 0;
}
static void type_pos(Doc *d, int e, int *idx, int *cnt) {
  int t = d->nodes[e].tag, before = 0, after = 0;
  for (int s = prev_elem(d, e); s >= 0; s = prev_elem(d, s)) if (d->nodes[s].tag == t) before++;
  for (int s = next_elem(d, e); s >= 0; s = next_elem(d, s)) if (d->nodes[s].tag == t) after++;
  *idx = before + 1; *cnt = before + after + 1;
}
static int match_simple(Doc *d, const Simple *s, int e) {
  Node *x = &d->nodes[e];
  const char *P = d->pool.p;
  int p = x->parent, cnt = p >= 0 ? d->nodes[p].nelem : 1, ti, tc, r;
  switch (s->kind) {
  case S_TAG: return x->tag == s->tag;
  case S_ID: r = attr_find(d, e, "id", 2); return r >= 0 && d->attrs[r].vlen == s->nlen && memcmp(P + d->attrs[r].v0, s->name, s->nlen) == 0;
  case S_CLASS: r = attr_find(d, e, "class", 5); return r >= 0 && has_token(P + d->attrs[r].v0, d->attrs[r].vlen, s->name, s->nlen);
  case S_ATTR: {
    r = attr_find(d, e, s->name, s->nlen);
    if (r < 0) return 0;
    const char *v = P + d->attrs[r].v0; size_t n = d->attrs[r].vlen, w = s->vlen;
    switch (s->op) {
    case 0: return 1;
    case 1: return n == w && memcmp(v, s->val, w) == 0;
    case 2: return w > 0 && has_token(v, n, s->val, w);
    case 3: return (n == w && memcmp(v, s->val, w) == 0) || (n > w && memcmp(v, s->val, w) == 0 && v[w] == '-');
    case 4: return w > 0 && n >= w && memcmp(v, s->val, w) == 0;
    case 5: return w > 0 && n >= w && memcmp(v + n - w, s->val, w) == 0;
    default: if (w == 0 || n < w) return 0; for (size_t i = 0; i + w <= n; i++) if (memcmp(v + i, s->val, w) == 0) return 1; return 0;
    }
  }
  case S_FIRST: return x->esib == 1;
  case S_LAST: return x->esib == cnt;
  case S_ONLY: return cnt == 1;
  case S_EMPTY: for (int c = x->first; c >= 0; c = d->nodes[c].next) if (d->nodes[c].kind == K_ELEM || d->nodes[c].kind == K_TEXT) return 0; return 1;
  case S_FIRSTT: type_pos(d, e, &ti, &tc); return ti == 1;
  case S_LASTT: type_pos(d, e, &ti, &tc); return ti == tc;
  case S_NTH: return nth_ok(s->a, s->b, x->esib);
  case S_NTHL: return nth_ok(s->a, s->b, cnt - x->esib + 1);
  case S_NTHT: type_pos(d, e, &ti, &tc); return nth_ok(s->a, s->b, ti);
  case S_NTHLT: type_pos(d, e, &ti, &tc); return nth_ok(s->a, s->b, tc - ti + 1);
  case S_NOT: for (int k = 0; k < s->ninner; k++) if (!match_simple(d, &not_pool[s->inner + k], e)) return 1; return 0;
  }
  return 0;
}
static int match_compound(Doc *d, const Compound *c, int e) {
  for (int k = 0; k < c->ns; k++) if (!match_simple(d, &c->s[k], e)) return 0;
  return 1;
}
static int match_from(Doc *d, const Complex *cx, int k, int e) {
  if (!match_compound(d, &cx->c[k], e)) return 0;
  if (k == cx->nc - 1) return 1;
  switch (cx->comb[k]) {
  case 0: for (int a = parent_elem(d, e); a >= 0; a = parent_elem(d, a)) if (match_from(d, cx, k + 1, a)) return 1; return 0;
  case 1: { int a = parent_elem(d, e); return a >= 0 && match_from(d, cx, k + 1, a); }
  case 2: { int a = prev_elem(d, e); return a >= 0 && match_from(d, cx, k + 1, a); }
  default: for (int a = prev_elem(d, e); a >= 0; a = prev_elem(d, a)) if (match_from(d, cx, k + 1, a)) return 1; return 0;
  }
}
static int run_query(Doc *d, const Selector *sel, Buf *out) {
  int count = 0;
  Buf idx = {0, 0, 0};
  for (int i = 0; i < d->ne; i++) {
    int e = d->elems[i], ok = 0;
    for (int k = 0; k < sel->nx && !ok; k++) ok = match_from(d, &sel->x[k], 0, e);
    if (ok) {
      if (out) { char t[24]; int l = snprintf(t, sizeof t, count ? ",%d" : "%d", i); buf_put(&idx, t, (size_t)l); }
      count++;
    }
  }
  if (out) {
    char t[24]; int l = snprintf(t, sizeof t, "%d:", count);
    buf_put(out, t, (size_t)l); if (idx.n) buf_put(out, idx.p, idx.n);
  }
  free(idx.p);
  return count;
}

/* ---------- sanitizer ---------- */
static const char *allow_tags[] = {"a","abbr","acronym","address","article","aside","b","bdi","bdo","big","blockquote","br","caption","center",
  "cite","code","col","colgroup","data","dd","del","details","dfn","div","dl","dt","em","figcaption","figure","footer","h1","h2","h3","h4",
  "h5","h6","header","hgroup","hr","i","img","ins","kbd","li","main","mark","nav","ol","p","picture","pre","q","rp","rt","ruby","s","samp",
  "section","small","span","strike","strong","sub","summary","sup","table","tbody","td","tfoot","th","thead","time","tr","tt","u","ul","var","wbr",0};
static const char *forbid_tags[] = {"script","style","iframe","frame","frameset","object","embed","applet","noscript","noembed","noframes",
  "template","svg","math","xmp","plaintext","title","textarea","select","head","base","link","meta","param",0};
static const char *allow_attrs[] = {"abbr","align","alt","cite","class","colspan","datetime","dir","headers","height","href","hreflang","id",
  "lang","rel","reversed","rowspan","scope","span","src","start","title","type","valign","value","width",0};
static const char *url_attrs[] = {"href","src","cite","action","formaction","background","poster","longdesc","lowsrc","data","codebase",
  "xlink:href","ping","manifest","dynsrc",0};
static unsigned char cls_tab[MAXTAGS];   /* 0 unwrap, 1 keep, 2 drop with content */
static int in_list(const char *const *l, const char *s, size_t n) {
  for (int i = 0; l[i]; i++) if (strlen(l[i]) == n && memcmp(l[i], s, n) == 0) return 1;
  return 0;
}
static int url_safe(const char *v, size_t n) {
  char tmp[4096]; size_t m = 0;
  for (size_t i = 0; i < n && m < sizeof tmp; i++) if (v[i] != '\t' && v[i] != '\n' && v[i] != '\r') tmp[m++] = v[i];
  size_t a = 0; while (a < m && (unsigned char)tmp[a] <= 32) a++;
  if (a >= m || !(((tmp[a] | 32) >= 'a') && ((tmp[a] | 32) <= 'z'))) return 1;
  size_t e = a;
  while (e < m && (((tmp[e] | 32) >= 'a' && (tmp[e] | 32) <= 'z') || (tmp[e] >= '0' && tmp[e] <= '9') || tmp[e] == '+' || tmp[e] == '-' || tmp[e] == '.')) e++;
  if (e >= m || tmp[e] != ':') return 1;
  char sch[16]; size_t L = e - a; if (L >= sizeof sch) return 0;
  for (size_t i = 0; i < L; i++) sch[i] = lower(tmp[a + i]);
  return (L == 4 && memcmp(sch, "http", 4) == 0) || (L == 5 && memcmp(sch, "https", 5) == 0) || (L == 6 && memcmp(sch, "mailto", 6) == 0);
}
static void sanitize(Doc *d, Buf *o) {
  int cur = d->nodes[0].first;
  const char *P = d->pool.p;
  while (cur >= 0) {
    Node *x = &d->nodes[cur];
    if (x->kind == K_ELEM && cls_tab[x->tag] != 2) {
      if (cls_tab[x->tag] == 1) {
        buf_putc(o, '<'); buf_put(o, tag_names[x->tag], tag_lens[x->tag]);
        for (int q = 0; q < x->nattr; q++) {
          Attr *A = &d->attrs[x->attr0 + q];
          const char *nm = P + A->n0;
          if (A->nlen >= 2 && (nm[0] | 32) == 'o' && (nm[1] | 32) == 'n') continue;
          if (!in_list(allow_attrs, nm, A->nlen)) continue;
          if (in_list(url_attrs, nm, A->nlen) && !url_safe(P + A->v0, A->vlen)) continue;
          buf_putc(o, ' '); buf_put(o, nm, A->nlen); buf_puts(o, "=\""); esc(o, P + A->v0, A->vlen, 1); buf_putc(o, '"');
        }
        buf_putc(o, '>');
      }
      if (!void_tab[x->tag] && x->first >= 0) { cur = x->first; continue; }
    } else if (x->kind == K_TEXT) esc(o, P + x->s0, x->slen, 0);
    for (;;) {   /* close kept elements, then continue at the next sibling */
      Node *y = &d->nodes[cur];
      if (y->kind == K_ELEM && cls_tab[y->tag] == 1 && !void_tab[y->tag]) close_tag(o, y->tag);
      if (y->next >= 0) { cur = y->next; break; }
      cur = y->parent;
      if (cur <= 0) { cur = -1; break; }
    }
  }
}

/* ---------- driver ---------- */
static char *read_file(const char *path, size_t *n) {
  FILE *f = fopen(path, "rb");
  if (!f) die("cannot open input");
  fseek(f, 0, SEEK_END); long L = ftell(f); fseek(f, 0, SEEK_SET);
  char *p = malloc((size_t)L + 1);
  if (!p || fread(p, 1, (size_t)L, f) != (size_t)L) die("read failed");
  p[L] = 0; fclose(f); *n = (size_t)L; return p;
}
static void write_file(const char *path, const char *p, size_t n) {
  FILE *f = fopen(path, "wb");
  if (!f || fwrite(p, 1, n, f) != n) die("write failed");
  fclose(f);
}
static double now_ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (double)t.tv_sec * 1e3 + (double)t.tv_nsec / 1e6; }

static void init_tags(void) {
  T_SCRIPT = tag_intern("script", 6); T_STYLE = tag_intern("style", 5); T_IFRAME = tag_intern("iframe", 6);
  T_TITLE = tag_intern("title", 5); T_TEXTAREA = tag_intern("textarea", 8);
  T_HTML = tag_intern("html", 4); T_HEAD = tag_intern("head", 4); T_BODY = tag_intern("body", 4);
}
static void classify_tags(void) {
  for (int t = 0; t < ntags; t++) {
    void_tab[t] = (unsigned char)is_void(t);
    raw_tab[t] = (t == T_SCRIPT || t == T_STYLE || t == T_IFRAME) ? 1 : (t == T_TITLE || t == T_TEXTAREA) ? 2 : 0;
    size_t L = strlen(tag_names[t]);
    cls_tab[t] = in_list(forbid_tags, tag_names[t], L) ? 2 : in_list(allow_tags, tag_names[t], L) ? 1 : 0;
  }
}

int main(int argc, char **argv) {
  if (argc < 4) die("usage: baseline <dir> <parse|query|sanitize> <verify|time>");
  char path[4096];
  snprintf(path, sizeof path, "%s/doc.html", argv[1]);
  size_t n; char *src = read_file(path, &n);
  init_tags();
  /* intern every tag name of the document up front so the per-tag tables cover them (the raw-text tables must be
     set before this first parse, so classify the fixed names first) */
  classify_tags();
  {
    Doc pre = {0}; parse(&pre, src, n, 0); classify_tags();
    free(pre.nodes); free(pre.attrs); free(pre.pool.p); free(pre.elems); free(pre.eindex);
  }
  Doc d = {0};
  const char *wl = argv[2]; int verify = strcmp(argv[3], "verify") == 0;
  if (strcmp(wl, "parse") == 0) {
    if (verify) {
      parse(&d, src, n, 0); Buf o = {0}; serialize(&d, &o);
      snprintf(path, sizeof path, "%s/c-parse.out", argv[1]); write_file(path, o.p, o.n);
      printf("VERIFY_OK parse %zu\n", o.n); free(o.p);
    } else {
      parse(&d, src, n, 0);
      double t0 = now_ms(); long acc = 0;
      for (int r = 0; r < 5; r++) { parse(&d, src, n, 0); acc += d.nn; }
      double t1 = now_ms();
      printf("%.3f\n", acc > 0 ? (t1 - t0) / 5.0 : 0.0);
    }
  } else if (strcmp(wl, "query") == 0) {
    snprintf(path, sizeof path, "%s/queries.txt", argv[1]);
    size_t qn; char *qs = read_file(path, &qn);
    parse(&d, src, n, 0);
    Selector *sels = calloc(256, sizeof(Selector)); int ns = 0;
    if (!sels) die("out of memory");
    for (char *line = qs; line && *line && ns < 256;) {
      char *nl = strchr(line, '\n'); if (nl) *nl = 0;
      parse_selector(line, &sels[ns++]);
      line = nl ? nl + 1 : NULL;
    }
    if (verify) {
      Buf o = {0};
      for (int k = 0; k < ns; k++) { run_query(&d, &sels[k], &o); if (k + 1 < ns) buf_putc(&o, '\n'); }
      snprintf(path, sizeof path, "%s/c-query.out", argv[1]); write_file(path, o.p, o.n);
      printf("VERIFY_OK query %zu\n", o.n); free(o.p);
    } else {
      long acc = 0;
      for (int k = 0; k < ns; k++) acc += run_query(&d, &sels[k], NULL);
      double t0 = now_ms();
      for (int r = 0; r < 3; r++) for (int k = 0; k < ns; k++) acc += run_query(&d, &sels[k], NULL);
      double t1 = now_ms();
      printf("%.3f\n", acc > 0 ? (t1 - t0) / 3.0 : 0.0);
    }
    free(sels); free(qs);
  } else {
    if (verify) {
      parse(&d, src, n, 1); Buf o = {0}; sanitize(&d, &o);
      snprintf(path, sizeof path, "%s/c-sanitize.out", argv[1]); write_file(path, o.p, o.n);
      printf("VERIFY_OK sanitize %zu\n", o.n); free(o.p);
    } else {
      Buf o = {0}; parse(&d, src, n, 1); sanitize(&d, &o);
      double t0 = now_ms(); size_t acc = 0;
      for (int r = 0; r < 5; r++) { o.n = 0; parse(&d, src, n, 1); sanitize(&d, &o); acc += o.n; }
      double t1 = now_ms();
      printf("%.3f\n", acc > 0 ? (t1 - t0) / 5.0 : 0.0);
      free(o.p);
    }
  }
  free(d.nodes); free(d.attrs); free(d.pool.p); free(d.elems); free(d.eindex); free(src);
  for (int t = 0; t < ntags; t++) free(tag_names[t]);
  return 0;
}
