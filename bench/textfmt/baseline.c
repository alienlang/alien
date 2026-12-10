/* Self-contained C11 (-O3) comparators for YAML, TOML, XML (with namespaces), and Markdown. */
#define _GNU_SOURCE
#include <ctype.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static int64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

typedef struct {
    char *data;
    size_t len;
    size_t cap;
} Buf;

static void buf_init(Buf *b, size_t cap) {
    b->cap = cap < 64 ? 64 : cap;
    b->data = (char *)malloc(b->cap);
    b->len = 0;
}

static void buf_grow(Buf *b, size_t need) {
    if (b->len + need <= b->cap) return;
    size_t nc = b->cap * 2;
    while (nc < b->len + need) nc *= 2;
    b->data = (char *)realloc(b->data, nc);
    b->cap = nc;
}

static inline void buf_putc(Buf *b, char c) {
    if (b->len + 1 > b->cap) buf_grow(b, 1);
    b->data[b->len++] = c;
}

static inline void buf_put(Buf *b, const char *s, size_t n) {
    if (n == 0) return;
    if (b->len + n > b->cap) buf_grow(b, n);
    memcpy(b->data + b->len, s, n);
    b->len += n;
}

static inline void buf_puts(Buf *b, const char *s) { buf_put(b, s, strlen(s)); }

static void buf_put_i64(Buf *b, int64_t v) {
    char tmp[32];
    int n = snprintf(tmp, sizeof(tmp), "%lld", (long long)v);
    buf_put(b, tmp, (size_t)n);
}

static void buf_put_qstr(Buf *b, const char *s, size_t n) {
    buf_putc(b, '"');
    size_t start = 0;
    for (size_t i = 0; i < n; i++) {
        const char *rep = NULL;
        switch (s[i]) {
            case '\\': rep = "\\\\"; break;
            case '"':  rep = "\\\""; break;
            case '\n': rep = "\\n"; break;
            case '\r': rep = "\\r"; break;
            case '\t': rep = "\\t"; break;
            default: break;
        }
        if (rep) {
            if (i > start) buf_put(b, s + start, i - start);
            buf_put(b, rep, 2);
            start = i + 1;
        }
    }
    if (n > start) buf_put(b, s + start, n - start);
    buf_putc(b, '"');
}

static char *read_entire_file(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); exit(1); }
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    fseek(f, 0, SEEK_SET);
    char *buf = (char *)malloc((size_t)sz + 1);
    if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) { fclose(f); exit(1); }
    buf[sz] = '\0';
    fclose(f);
    *out_len = (size_t)sz;
    return buf;
}

static char *dup_span(const char *s, size_t n) {
    char *r = (char *)malloc(n + 1);
    memcpy(r, s, n);
    r[n] = '\0';
    return r;
}

/* ---------- Shared DOM for YAML & TOML ---------- */

typedef enum { V_NULL, V_BOOL, V_INT, V_FLOAT, V_STR, V_DT, V_SEQ, V_MAP } ValKind;

typedef struct Val Val;
typedef struct { char *key; size_t klen; Val *val; } KV;

struct Val {
    ValKind kind;
    bool b;
    int64_t iv;
    double fv;
    char *s;
    size_t slen;
    Val **seq;
    size_t seq_len, seq_cap;
    KV *kvs;
    size_t kv_len, kv_cap;
};

static Val *val_new(ValKind k) {
    Val *v = (Val *)calloc(1, sizeof(Val));
    v->kind = k;
    return v;
}

static void val_seq_push(Val *seq, Val *item) {
    if (seq->seq_len == seq->seq_cap) {
        seq->seq_cap = seq->seq_cap ? seq->seq_cap * 2 : 8;
        seq->seq = (Val **)realloc(seq->seq, seq->seq_cap * sizeof(Val *));
    }
    seq->seq[seq->seq_len++] = item;
}

static Val *val_map_get(Val *m, const char *k, size_t klen) {
    for (size_t i = 0; i < m->kv_len; i++) {
        if (m->kvs[i].klen == klen && memcmp(m->kvs[i].key, k, klen) == 0) return m->kvs[i].val;
    }
    return NULL;
}

static void val_map_set(Val *m, char *k, size_t klen, Val *v) {
    for (size_t i = 0; i < m->kv_len; i++) {
        if (m->kvs[i].klen == klen && memcmp(m->kvs[i].key, k, klen) == 0) {
            m->kvs[i].val = v;
            return;
        }
    }
    if (m->kv_len == m->kv_cap) {
        m->kv_cap = m->kv_cap ? m->kv_cap * 2 : 8;
        m->kvs = (KV *)realloc(m->kvs, m->kv_cap * sizeof(KV));
    }
    m->kvs[m->kv_len++] = (KV){ k, klen, v };
}

static void dump_val(Buf *b, Val *v) {
    switch (v->kind) {
        case V_NULL: buf_putc(b, 'N'); break;
        case V_BOOL: buf_putc(b, v->b ? 'T' : 'F'); break;
        case V_INT:  buf_putc(b, 'I'); buf_put_i64(b, v->iv); break;
        case V_FLOAT: {
            double sc = v->fv * 1000.0;
            int64_t mi = (int64_t)(sc < 0.0 ? sc - 0.5 : sc + 0.5);
            buf_putc(b, 'D'); buf_put_i64(b, mi); break;
        }
        case V_STR: buf_putc(b, 'S'); buf_put_qstr(b, v->s, v->slen); break;
        case V_DT:  buf_putc(b, 'T'); buf_put_qstr(b, v->s, v->slen); break;
        case V_SEQ:
            buf_putc(b, '[');
            for (size_t i = 0; i < v->seq_len; i++) {
                if (i) buf_putc(b, ',');
                dump_val(b, v->seq[i]);
            }
            buf_putc(b, ']');
            break;
        case V_MAP:
            buf_putc(b, '{');
            for (size_t i = 0; i < v->kv_len; i++) {
                if (i) buf_putc(b, ',');
                buf_put_qstr(b, v->kvs[i].key, v->kvs[i].klen);
                buf_putc(b, ':');
                dump_val(b, v->kvs[i].val);
            }
            buf_putc(b, '}');
            break;
    }
}

/* ---------- YAML Parser ---------- */

typedef struct { char *name; size_t len; Val *val; } YAnchor;
typedef struct {
    const char *s;
    size_t pos, n;
    YAnchor *anc;
    size_t anc_len, anc_cap;
} YParser;

static void y_skip_blanks(YParser *p) {
    while (p->pos < p->n) {
        size_t ls = p->pos;
        while (p->pos < p->n && (p->s[p->pos] == ' ' || p->s[p->pos] == '\t')) p->pos++;
        if (p->pos >= p->n) return;
        if (p->s[p->pos] == '#') while (p->pos < p->n && p->s[p->pos] != '\n') p->pos++;
        if (p->pos < p->n && p->s[p->pos] == '\n') { p->pos++; continue; }
        p->pos = ls;
        return;
    }
}

static size_t y_indent(YParser *p, size_t *at) {
    size_t i = p->pos;
    while (i < p->n && p->s[i] == ' ') i++;
    *at = i;
    return i - p->pos;
}

static char *y_dquote(YParser *p, size_t *out_len) {
    p->pos++;
    Buf b; buf_init(&b, 64);
    size_t start = p->pos;
    while (p->pos < p->n) {
        char c = p->s[p->pos];
        if (c == '"') {
            if (p->pos > start) buf_put(&b, p->s + start, p->pos - start);
            p->pos++;
            buf_putc(&b, '\0');
            *out_len = b.len - 1;
            return b.data;
        }
        if (c == '\\') {
            if (p->pos > start) buf_put(&b, p->s + start, p->pos - start);
            p->pos++;
            if (p->pos < p->n) {
                char e = p->s[p->pos++];
                switch (e) {
                    case 'n': buf_putc(&b, '\n'); break;
                    case 't': buf_putc(&b, '\t'); break;
                    case 'r': buf_putc(&b, '\r'); break;
                    case '"': buf_putc(&b, '"'); break;
                    case '\\': buf_putc(&b, '\\'); break;
                    default: buf_putc(&b, e); break;
                }
            }
            start = p->pos;
            continue;
        }
        p->pos++;
    }
    buf_putc(&b, '\0');
    *out_len = b.len - 1;
    return b.data;
}

static char *y_squote(YParser *p, size_t *out_len) {
    p->pos++;
    Buf b; buf_init(&b, 64);
    size_t start = p->pos;
    while (p->pos < p->n) {
        if (p->s[p->pos] == '\'') {
            if (p->pos > start) buf_put(&b, p->s + start, p->pos - start);
            if (p->pos + 1 < p->n && p->s[p->pos + 1] == '\'') {
                buf_putc(&b, '\'');
                p->pos += 2;
                start = p->pos;
                continue;
            }
            p->pos++;
            buf_putc(&b, '\0');
            *out_len = b.len - 1;
            return b.data;
        }
        p->pos++;
    }
    buf_putc(&b, '\0');
    *out_len = b.len - 1;
    return b.data;
}

static Val *y_resolve_scalar(const char *s, size_t n) {
    while (n > 0 && (s[0] == ' ' || s[0] == '\t')) { s++; n--; }
    while (n > 0 && (s[n - 1] == ' ' || s[n - 1] == '\t' || s[n - 1] == '\r')) n--;
    if (n == 0 || (n == 1 && s[0] == '~') ||
        (n == 4 && (memcmp(s, "null", 4) == 0 || memcmp(s, "Null", 4) == 0 || memcmp(s, "NULL", 4) == 0)))
        return val_new(V_NULL);
    if (n == 4 && (memcmp(s, "true", 4) == 0 || memcmp(s, "True", 4) == 0 || memcmp(s, "TRUE", 4) == 0)) {
        Val *v = val_new(V_BOOL); v->b = true; return v;
    }
    if (n == 5 && (memcmp(s, "false", 5) == 0 || memcmp(s, "False", 5) == 0 || memcmp(s, "FALSE", 5) == 0)) {
        Val *v = val_new(V_BOOL); v->b = false; return v;
    }
    if ((s[0] >= '0' && s[0] <= '9') || ((s[0] == '-' || s[0] == '+') && n > 1 && s[1] >= '0' && s[1] <= '9')) {
        bool neg = (s[0] == '-');
        size_t i = (s[0] == '-' || s[0] == '+') ? 1 : 0;
        int64_t acc = 0;
        bool all_dig = true;
        for (; i < n; i++) {
            if (s[i] >= '0' && s[i] <= '9') acc = acc * 10 + (s[i] - '0');
            else { all_dig = false; break; }
        }
        if (all_dig) { Val *v = val_new(V_INT); v->iv = neg ? -acc : acc; return v; }
        if (memchr(s, '.', n) || memchr(s, 'e', n) || memchr(s, 'E', n)) {
            char tmp[64];
            if (n < sizeof(tmp)) {
                memcpy(tmp, s, n); tmp[n] = '\0';
                char *end = NULL;
                double d = strtod(tmp, &end);
                if (end == tmp + n) { Val *v = val_new(V_FLOAT); v->fv = d; return v; }
            }
        }
    }
    Val *v = val_new(V_STR);
    v->s = dup_span(s, n);
    v->slen = n;
    return v;
}

static void y_skip_flow_ws(YParser *p) {
    while (p->pos < p->n && (p->s[p->pos] == ' ' || p->s[p->pos] == '\t' || p->s[p->pos] == '\n' || p->s[p->pos] == '\r'))
        p->pos++;
}

static Val *y_parse_flow(YParser *p) {
    y_skip_flow_ws(p);
    if (p->pos >= p->n) return val_new(V_NULL);
    char c = p->s[p->pos];
    if (c == '[') {
        p->pos++;
        Val *seq = val_new(V_SEQ);
        for (;;) {
            y_skip_flow_ws(p);
            if (p->pos >= p->n || p->s[p->pos] == ']') { if (p->pos < p->n) p->pos++; return seq; }
            val_seq_push(seq, y_parse_flow(p));
            y_skip_flow_ws(p);
            if (p->pos < p->n && p->s[p->pos] == ',') p->pos++;
        }
    }
    if (c == '{') {
        p->pos++;
        Val *m = val_new(V_MAP);
        for (;;) {
            y_skip_flow_ws(p);
            if (p->pos >= p->n || p->s[p->pos] == '}') { if (p->pos < p->n) p->pos++; return m; }
            char *k; size_t kl;
            if (p->s[p->pos] == '"') k = y_dquote(p, &kl);
            else if (p->s[p->pos] == '\'') k = y_squote(p, &kl);
            else {
                size_t st = p->pos;
                while (p->pos < p->n && p->s[p->pos] != ':' && p->s[p->pos] != ',' && p->s[p->pos] != '}') p->pos++;
                size_t en = p->pos;
                while (en > st && p->s[en - 1] == ' ') en--;
                kl = en - st;
                k = dup_span(p->s + st, kl);
            }
            y_skip_flow_ws(p);
            if (p->pos < p->n && p->s[p->pos] == ':') p->pos++;
            val_map_set(m, k, kl, y_parse_flow(p));
            y_skip_flow_ws(p);
            if (p->pos < p->n && p->s[p->pos] == ',') p->pos++;
        }
    }
    if (c == '"') { Val *v = val_new(V_STR); v->s = y_dquote(p, &v->slen); return v; }
    if (c == '\'') { Val *v = val_new(V_STR); v->s = y_squote(p, &v->slen); return v; }
    size_t st = p->pos;
    while (p->pos < p->n && p->s[p->pos] != ',' && p->s[p->pos] != ']' && p->s[p->pos] != '}' && p->s[p->pos] != '\n') p->pos++;
    return y_resolve_scalar(p->s + st, p->pos - st);
}

static char *y_block_scalar(YParser *p, int parent_indent, bool folded, size_t *out_len) {
    while (p->pos < p->n && p->s[p->pos] != '\n') p->pos++;
    if (p->pos < p->n) p->pos++;
    int cind = -1;
    size_t scan = p->pos;
    while (scan < p->n) {
        size_t ls = scan;
        while (scan < p->n && p->s[scan] == ' ') scan++;
        if (scan >= p->n) break;
        if (p->s[scan] == '\n') { scan++; continue; }
        if ((int)(scan - ls) > parent_indent) cind = (int)(scan - ls);
        break;
    }
    if (cind < 0) { *out_len = 0; return dup_span("", 0); }
    Buf b; buf_init(&b, 256);
    int pend = 0;
    bool started = false;
    while (p->pos < p->n) {
        size_t ls = p->pos, sp = ls;
        while (sp < p->n && p->s[sp] == ' ') sp++;
        const char *nl = (const char *)memchr(p->s + sp, '\n', p->n - sp);
        size_t eol = nl ? (size_t)(nl - p->s) : p->n;
        if (sp == eol) {
            pend++;
            p->pos = eol < p->n ? eol + 1 : eol;
            continue;
        }
        if ((int)(sp - ls) < cind) break;
        if (started) {
            if (!folded) { for (int k = 0; k <= pend; k++) buf_putc(&b, '\n'); }
            else if (pend == 0) buf_putc(&b, ' ');
            else { for (int k = 0; k < pend; k++) buf_putc(&b, '\n'); }
        } else {
            for (int k = 0; k < pend; k++) buf_putc(&b, '\n');
            started = true;
        }
        pend = 0;
        buf_put(&b, p->s + ls + (size_t)cind, eol - (ls + (size_t)cind));
        p->pos = eol < p->n ? eol + 1 : eol;
    }
    if (started) buf_putc(&b, '\n');
    buf_putc(&b, '\0');
    *out_len = b.len - 1;
    return b.data;
}

static Val *y_parse_block(YParser *p, int min_indent);
static Val *y_parse_map(YParser *p, int map_indent, bool first_inline);

static bool y_line_has_colon(YParser *p, size_t i) {
    while (i < p->n && p->s[i] != '\n') {
        char c = p->s[i];
        if (c == ':' && (i + 1 >= p->n || p->s[i + 1] == ' ' || p->s[i + 1] == '\t' || p->s[i + 1] == '\n')) return true;
        if (c == '"' || c == '\'' || c == '[' || c == '{') return false;
        i++;
    }
    return false;
}

static Val *y_parse_inline_val(YParser *p, int parent_indent) {
    char c = p->s[p->pos];
    Val *v = NULL;
    if (c == '|') { v = val_new(V_STR); v->s = y_block_scalar(p, parent_indent, false, &v->slen); return v; }
    if (c == '>') { v = val_new(V_STR); v->s = y_block_scalar(p, parent_indent, true, &v->slen); return v; }
    if (c == '*') {
        p->pos++;
        size_t st = p->pos;
        while (p->pos < p->n && p->s[p->pos] != ' ' && p->s[p->pos] != '\t' && p->s[p->pos] != '\n') p->pos++;
        size_t al = p->pos - st;
        for (size_t i = 0; i < p->anc_len; i++) {
            if (p->anc[i].len == al && memcmp(p->anc[i].name, p->s + st, al) == 0) { v = p->anc[i].val; break; }
        }
        if (!v) v = val_new(V_NULL);
    } else if (c == '[' || c == '{') {
        v = y_parse_flow(p);
    } else if (c == '"') {
        v = val_new(V_STR); v->s = y_dquote(p, &v->slen);
    } else if (c == '\'') {
        v = val_new(V_STR); v->s = y_squote(p, &v->slen);
    } else {
        size_t st = p->pos;
        const char *nl = (const char *)memchr(p->s + st, '\n', p->n - st);
        p->pos = nl ? (size_t)(nl - p->s) : p->n;
        v = y_resolve_scalar(p->s + st, p->pos - st);
    }
    while (p->pos < p->n && p->s[p->pos] != '\n') p->pos++;
    if (p->pos < p->n) p->pos++;
    return v;
}

static Val *y_parse_seq(YParser *p, int seq_indent) {
    Val *seq = val_new(V_SEQ);
    for (;;) {
        y_skip_blanks(p);
        if (p->pos >= p->n) break;
        size_t at;
        int ind = (int)y_indent(p, &at);
        if (ind != seq_indent || p->s[at] != '-' || (at + 1 < p->n && p->s[at + 1] != ' ' && p->s[at + 1] != '\n')) break;
        size_t line_start = p->pos;
        p->pos = at + 1;
        while (p->pos < p->n && p->s[p->pos] == ' ') p->pos++;
        if (p->pos < p->n && p->s[p->pos] == '\n') {
            p->pos++;
            val_seq_push(seq, y_parse_block(p, seq_indent + 1));
            continue;
        }
        int col = (int)(p->pos - line_start);
        if (y_line_has_colon(p, p->pos)) val_seq_push(seq, y_parse_map(p, col, true));
        else val_seq_push(seq, y_parse_inline_val(p, seq_indent));
    }
    return seq;
}

static void y_parse_map_entry(YParser *p, Val *m, int map_indent) {
    size_t st = p->pos;
    while (p->pos < p->n && p->s[p->pos] != ':' && p->s[p->pos] != '\n') p->pos++;
    size_t en = p->pos;
    while (en > st && (p->s[en - 1] == ' ' || p->s[en - 1] == '\t')) en--;
    char *k = dup_span(p->s + st, en - st);
    size_t kl = en - st;
    if (p->pos < p->n && p->s[p->pos] == ':') p->pos++;
    while (p->pos < p->n && (p->s[p->pos] == ' ' || p->s[p->pos] == '\t')) p->pos++;
    const char *aname = NULL; size_t alen = 0;
    if (p->pos < p->n && p->s[p->pos] == '&') {
        p->pos++;
        aname = p->s + p->pos;
        while (p->pos < p->n && p->s[p->pos] != ' ' && p->s[p->pos] != '\t' && p->s[p->pos] != '\n') p->pos++;
        alen = (size_t)((p->s + p->pos) - aname);
        while (p->pos < p->n && (p->s[p->pos] == ' ' || p->s[p->pos] == '\t')) p->pos++;
    }
    Val *val = NULL;
    if (p->pos >= p->n || p->s[p->pos] == '\n') {
        if (p->pos < p->n) p->pos++;
        y_skip_blanks(p);
        if (p->pos < p->n) {
            size_t nat;
            int nind = (int)y_indent(p, &nat);
            if (nind > map_indent) val = y_parse_block(p, nind);
            else if (nind == map_indent && p->s[nat] == '-' && (nat + 1 >= p->n || p->s[nat + 1] == ' ' || p->s[nat + 1] == '\n'))
                val = y_parse_seq(p, map_indent);
            else val = val_new(V_NULL);
        } else val = val_new(V_NULL);
    } else {
        val = y_parse_inline_val(p, map_indent);
    }
    if (aname) {
        if (p->anc_len == p->anc_cap) {
            p->anc_cap = p->anc_cap ? p->anc_cap * 2 : 16;
            p->anc = (YAnchor *)realloc(p->anc, p->anc_cap * sizeof(YAnchor));
        }
        p->anc[p->anc_len++] = (YAnchor){ dup_span(aname, alen), alen, val };
    }
    val_map_set(m, k, kl, val);
}

static Val *y_parse_map(YParser *p, int map_indent, bool first_inline) {
    Val *m = val_new(V_MAP);
    if (first_inline) y_parse_map_entry(p, m, map_indent);
    for (;;) {
        y_skip_blanks(p);
        if (p->pos >= p->n) break;
        size_t at;
        int ind = (int)y_indent(p, &at);
        if (ind != map_indent) break;
        p->pos = at;
        y_parse_map_entry(p, m, map_indent);
    }
    return m;
}

static Val *y_parse_block(YParser *p, int min_indent) {
    y_skip_blanks(p);
    if (p->pos >= p->n) return val_new(V_NULL);
    size_t at;
    int ind = (int)y_indent(p, &at);
    if (ind < min_indent) return val_new(V_NULL);
    if (p->s[at] == '-' && (at + 1 >= p->n || p->s[at + 1] == ' ' || p->s[at + 1] == '\n')) return y_parse_seq(p, ind);
    return y_parse_map(p, ind, false);
}

/* ---------- TOML Parser ---------- */

typedef struct { const char *s; size_t pos, n; } TParser;

static void t_skip_ws(TParser *p) {
    while (p->pos < p->n && (p->s[p->pos] == ' ' || p->s[p->pos] == '\t')) p->pos++;
}

static void t_skip_all(TParser *p) {
    while (p->pos < p->n) {
        char c = p->s[p->pos];
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r') { p->pos++; continue; }
        if (c == '#') {
            const char *nl = (const char *)memchr(p->s + p->pos, '\n', p->n - p->pos);
            p->pos = nl ? (size_t)(nl - p->s) : p->n;
            continue;
        }
        break;
    }
}

static char *t_basic_str(TParser *p, bool ml, size_t *out_len) {
    if (ml) { p->pos += 3; if (p->pos < p->n && p->s[p->pos] == '\n') p->pos++; }
    else p->pos++;
    Buf b; buf_init(&b, 64);
    size_t start = p->pos;
    while (p->pos < p->n) {
        char c = p->s[p->pos];
        if (c == '"') {
            if (!ml) {
                if (p->pos > start) buf_put(&b, p->s + start, p->pos - start);
                p->pos++;
                buf_putc(&b, '\0'); *out_len = b.len - 1; return b.data;
            }
            if (p->pos + 2 < p->n && p->s[p->pos + 1] == '"' && p->s[p->pos + 2] == '"') {
                if (p->pos > start) buf_put(&b, p->s + start, p->pos - start);
                p->pos += 3;
                buf_putc(&b, '\0'); *out_len = b.len - 1; return b.data;
            }
        }
        if (c == '\\') {
            if (p->pos > start) buf_put(&b, p->s + start, p->pos - start);
            p->pos++;
            if (p->pos < p->n) {
                char e = p->s[p->pos++];
                switch (e) {
                    case 'n': buf_putc(&b, '\n'); break;
                    case 't': buf_putc(&b, '\t'); break;
                    case 'r': buf_putc(&b, '\r'); break;
                    case '"': buf_putc(&b, '"'); break;
                    case '\\': buf_putc(&b, '\\'); break;
                    default: buf_putc(&b, e); break;
                }
            }
            start = p->pos;
            continue;
        }
        p->pos++;
    }
    buf_putc(&b, '\0'); *out_len = b.len - 1; return b.data;
}

static char *t_lit_str(TParser *p, bool ml, size_t *out_len) {
    if (ml) {
        p->pos += 3;
        if (p->pos < p->n && p->s[p->pos] == '\n') p->pos++;
        size_t st = p->pos;
        while (p->pos + 2 < p->n) {
            if (p->s[p->pos] == '\'' && p->s[p->pos + 1] == '\'' && p->s[p->pos + 2] == '\'') {
                *out_len = p->pos - st;
                char *r = dup_span(p->s + st, *out_len);
                p->pos += 3;
                return r;
            }
            p->pos++;
        }
        *out_len = p->n - st;
        return dup_span(p->s + st, *out_len);
    }
    p->pos++;
    size_t st = p->pos;
    const char *q = (const char *)memchr(p->s + st, '\'', p->n - st);
    p->pos = q ? (size_t)(q - p->s) : p->n;
    *out_len = p->pos - st;
    char *r = dup_span(p->s + st, *out_len);
    if (p->pos < p->n) p->pos++;
    return r;
}

typedef struct { char *segs[16]; size_t lens[16]; int count; } TPath;

static TPath t_key_path(TParser *p) {
    TPath tp; tp.count = 0;
    for (;;) {
        t_skip_ws(p);
        char *k; size_t kl;
        if (p->s[p->pos] == '"') k = t_basic_str(p, false, &kl);
        else if (p->s[p->pos] == '\'') k = t_lit_str(p, false, &kl);
        else {
            size_t st = p->pos;
            while (p->pos < p->n) {
                unsigned char c = (unsigned char)p->s[p->pos];
                if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '-')
                    p->pos++;
                else break;
            }
            kl = p->pos - st;
            k = dup_span(p->s + st, kl);
        }
        tp.segs[tp.count] = k; tp.lens[tp.count] = kl; tp.count++;
        t_skip_ws(p);
        if (p->pos < p->n && p->s[p->pos] == '.') { p->pos++; continue; }
        break;
    }
    return tp;
}

static void t_insert_dotted(Val *cur, TPath *tp, Val *v) {
    for (int i = 0; i < tp->count - 1; i++) {
        Val *nxt = val_map_get(cur, tp->segs[i], tp->lens[i]);
        if (!nxt) { nxt = val_new(V_MAP); val_map_set(cur, tp->segs[i], tp->lens[i], nxt); }
        cur = nxt;
    }
    val_map_set(cur, tp->segs[tp->count - 1], tp->lens[tp->count - 1], v);
}

static char *t_norm_dt(const char *s, size_t n, size_t *out_len) {
    const char *dot = (const char *)memchr(s, '.', n);
    if (!dot) { *out_len = n; return dup_span(s, n); }
    size_t dp = (size_t)(dot - s);
    size_t end = dp + 1;
    while (end < n && s[end] >= '0' && s[end] <= '9') end++;
    size_t fend = end;
    while (fend > dp + 1 && s[fend - 1] == '0') fend--;
    Buf b; buf_init(&b, n + 1);
    if (fend == dp + 1) { buf_put(&b, s, dp); buf_put(&b, s + end, n - end); }
    else { buf_put(&b, s, fend); buf_put(&b, s + end, n - end); }
    buf_putc(&b, '\0'); *out_len = b.len - 1; return b.data;
}

static Val *t_parse_value(TParser *p) {
    t_skip_ws(p);
    char c = p->s[p->pos];
    if (c == '"') {
        bool ml = p->pos + 2 < p->n && p->s[p->pos + 1] == '"' && p->s[p->pos + 2] == '"';
        Val *v = val_new(V_STR); v->s = t_basic_str(p, ml, &v->slen); return v;
    }
    if (c == '\'') {
        bool ml = p->pos + 2 < p->n && p->s[p->pos + 1] == '\'' && p->s[p->pos + 2] == '\'';
        Val *v = val_new(V_STR); v->s = t_lit_str(p, ml, &v->slen); return v;
    }
    if (c == '[') {
        p->pos++;
        Val *arr = val_new(V_SEQ);
        for (;;) {
            t_skip_all(p);
            if (p->pos >= p->n || p->s[p->pos] == ']') { if (p->pos < p->n) p->pos++; return arr; }
            val_seq_push(arr, t_parse_value(p));
            t_skip_all(p);
            if (p->pos < p->n && p->s[p->pos] == ',') p->pos++;
        }
    }
    if (c == '{') {
        p->pos++;
        Val *m = val_new(V_MAP);
        for (;;) {
            t_skip_ws(p);
            if (p->pos >= p->n || p->s[p->pos] == '}') { if (p->pos < p->n) p->pos++; return m; }
            TPath kp = t_key_path(p);
            t_skip_ws(p);
            if (p->pos < p->n && p->s[p->pos] == '=') p->pos++;
            t_insert_dotted(m, &kp, t_parse_value(p));
            t_skip_ws(p);
            if (p->pos < p->n && p->s[p->pos] == ',') p->pos++;
        }
    }
    size_t st = p->pos;
    while (p->pos < p->n) {
        char ch = p->s[p->pos];
        if (ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' || ch == ',' || ch == ']' || ch == '}' || ch == '#') break;
        p->pos++;
    }
    const char *tok = p->s + st;
    size_t tl = p->pos - st;
    if (tl == 4 && memcmp(tok, "true", 4) == 0) { Val *v = val_new(V_BOOL); v->b = true; return v; }
    if (tl == 5 && memcmp(tok, "false", 5) == 0) { Val *v = val_new(V_BOOL); v->b = false; return v; }
    if ((tl >= 10 && tok[4] == '-' && tok[7] == '-') || (tl >= 8 && tok[2] == ':' && tok[5] == ':')) {
        Val *v = val_new(V_DT); v->s = t_norm_dt(tok, tl, &v->slen); return v;
    }
    char clean[64]; size_t cl = 0;
    for (size_t i = 0; i < tl && cl < 63; i++) if (tok[i] != '_') clean[cl++] = tok[i];
    clean[cl] = '\0';
    if (cl > 2 && clean[0] == '0' && clean[1] == 'x') { Val *v = val_new(V_INT); v->iv = strtoll(clean + 2, NULL, 16); return v; }
    if (cl > 2 && clean[0] == '0' && clean[1] == 'o') { Val *v = val_new(V_INT); v->iv = strtoll(clean + 2, NULL, 8); return v; }
    if (cl > 2 && clean[0] == '0' && clean[1] == 'b') { Val *v = val_new(V_INT); v->iv = strtoll(clean + 2, NULL, 2); return v; }
    if (memchr(clean, '.', cl) || memchr(clean, 'e', cl) || memchr(clean, 'E', cl)) {
        Val *v = val_new(V_FLOAT); v->fv = strtod(clean, NULL); return v;
    }
    Val *v = val_new(V_INT); v->iv = strtoll(clean, NULL, 10); return v;
}

static Val *parse_toml_c(const char *s, size_t n) {
    TParser p = { s, 0, n };
    Val *root = val_new(V_MAP);
    Val *cur = root;
    for (;;) {
        t_skip_all(&p);
        if (p.pos >= p.n) break;
        if (p.s[p.pos] == '[') {
            bool aot = (p.pos + 1 < p.n && p.s[p.pos + 1] == '[');
            p.pos += aot ? 2 : 1;
            TPath hp = t_key_path(&p);
            t_skip_ws(&p);
            p.pos += aot ? 2 : 1;
            Val *t = root;
            for (int i = 0; i < hp.count - 1; i++) {
                Val *nxt = val_map_get(t, hp.segs[i], hp.lens[i]);
                if (!nxt) { nxt = val_new(V_MAP); val_map_set(t, hp.segs[i], hp.lens[i], nxt); }
                else if (nxt->kind == V_SEQ) nxt = nxt->seq[nxt->seq_len - 1];
                t = nxt;
            }
            int last = hp.count - 1;
            if (aot) {
                Val *arr = val_map_get(t, hp.segs[last], hp.lens[last]);
                if (!arr) { arr = val_new(V_SEQ); val_map_set(t, hp.segs[last], hp.lens[last], arr); }
                Val *elem = val_new(V_MAP);
                val_seq_push(arr, elem);
                cur = elem;
            } else {
                Val *nxt = val_map_get(t, hp.segs[last], hp.lens[last]);
                if (!nxt) { nxt = val_new(V_MAP); val_map_set(t, hp.segs[last], hp.lens[last], nxt); }
                cur = nxt;
            }
            continue;
        }
        TPath kp = t_key_path(&p);
        t_skip_ws(&p);
        if (p.pos < p.n && p.s[p.pos] == '=') p.pos++;
        t_insert_dotted(cur, &kp, t_parse_value(&p));
    }
    return root;
}

/* ---------- XML 1.0 + Namespaces Parser ---------- */

typedef struct { char *uri; size_t ulen; char *local; size_t llen; char *val; size_t vlen; } XAttr;
typedef struct XElem XElem;
typedef struct { bool is_text; char *text; size_t tlen; XElem *elem; } XChild;
struct XElem {
    char *uri; size_t ulen;
    char *local; size_t llen;
    XAttr *attrs; size_t alen, acap;
    XChild *children; size_t clen, ccap;
};

typedef struct { char *pfx; size_t plen; char *uri; size_t ulen; } NsBind;
typedef struct { const char *s; size_t pos, n; NsBind ns[64]; int ns_len; } XParser;

static void x_skip_ws(XParser *p) {
    while (p->pos < p->n) {
        char c = p->s[p->pos];
        if (c == ' ' || c == '\t' || c == '\n' || c == '\r') p->pos++;
        else break;
    }
}

static size_t x_name_end(XParser *p) {
    size_t i = p->pos;
    while (i < p->n) {
        unsigned char c = (unsigned char)p->s[i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') ||
            c == '_' || c == '-' || c == '.' || c == ':') i++;
        else break;
    }
    return i;
}

static void x_push_utf8(Buf *b, uint32_t cp) {
    if (cp < 0x80) buf_putc(b, (char)cp);
    else if (cp < 0x800) { buf_putc(b, (char)(0xC0 | (cp >> 6))); buf_putc(b, (char)(0x80 | (cp & 63))); }
    else if (cp < 0x10000) {
        buf_putc(b, (char)(0xE0 | (cp >> 12)));
        buf_putc(b, (char)(0x80 | ((cp >> 6) & 63)));
        buf_putc(b, (char)(0x80 | (cp & 63)));
    } else {
        buf_putc(b, (char)(0xF0 | (cp >> 18)));
        buf_putc(b, (char)(0x80 | ((cp >> 12) & 63)));
        buf_putc(b, (char)(0x80 | ((cp >> 6) & 63)));
        buf_putc(b, (char)(0x80 | (cp & 63)));
    }
}

static void x_decode_ref(XParser *p, Buf *b) {
    size_t i = p->pos + 1;
    if (i + 4 <= p->n && memcmp(p->s + i, "amp;", 4) == 0) { buf_putc(b, '&'); p->pos = i + 4; return; }
    if (i + 3 <= p->n && memcmp(p->s + i, "lt;", 3) == 0) { buf_putc(b, '<'); p->pos = i + 3; return; }
    if (i + 3 <= p->n && memcmp(p->s + i, "gt;", 3) == 0) { buf_putc(b, '>'); p->pos = i + 3; return; }
    if (i + 5 <= p->n && memcmp(p->s + i, "quot;", 5) == 0) { buf_putc(b, '"'); p->pos = i + 5; return; }
    if (i + 5 <= p->n && memcmp(p->s + i, "apos;", 5) == 0) { buf_putc(b, '\''); p->pos = i + 5; return; }
    if (i < p->n && p->s[i] == '#') {
        i++;
        bool hex = (i < p->n && p->s[i] == 'x');
        if (hex) i++;
        uint32_t cp = 0;
        while (i < p->n && p->s[i] != ';') {
            char c = p->s[i++];
            if (hex) {
                uint32_t d = (c >= '0' && c <= '9') ? (uint32_t)(c - '0') :
                             (c >= 'a' && c <= 'f') ? (uint32_t)(c - 'a' + 10) : (uint32_t)(c - 'A' + 10);
                cp = (cp << 4) | d;
            } else cp = cp * 10 + (uint32_t)(c - '0');
        }
        if (i < p->n && p->s[i] == ';') i++;
        x_push_utf8(b, cp);
        p->pos = i;
        return;
    }
    buf_putc(b, '&'); p->pos++;
}

static char *x_read_attr_val(XParser *p, size_t *out_len) {
    char q = p->s[p->pos++];
    size_t st = p->pos;
    size_t i = st;
    while (i < p->n && p->s[i] != q && p->s[i] != '&' && p->s[i] != '\r' && p->s[i] != '\n' && p->s[i] != '\t') i++;
    if (i < p->n && p->s[i] == q) {
        p->pos = i + 1;
        *out_len = i - st;
        return dup_span(p->s + st, i - st);
    }
    Buf b; buf_init(&b, 64);
    p->pos = st;
    size_t run = st;
    while (p->pos < p->n && p->s[p->pos] != q) {
        char c = p->s[p->pos];
        if (c == '&') {
            if (p->pos > run) buf_put(&b, p->s + run, p->pos - run);
            x_decode_ref(p, &b);
            run = p->pos;
        } else if (c == '\r' || c == '\n' || c == '\t') {
            if (p->pos > run) buf_put(&b, p->s + run, p->pos - run);
            buf_putc(&b, ' ');
            if (c == '\r' && p->pos + 1 < p->n && p->s[p->pos + 1] == '\n') p->pos += 2; else p->pos++;
            run = p->pos;
        } else p->pos++;
    }
    if (p->pos > run) buf_put(&b, p->s + run, p->pos - run);
    if (p->pos < p->n) p->pos++;
    buf_putc(&b, '\0');
    *out_len = b.len - 1;
    return b.data;
}

static void x_lookup_ns(XParser *p, const char *pfx, size_t plen, char **uri, size_t *ulen) {
    for (int i = p->ns_len - 1; i >= 0; i--) {
        if (p->ns[i].plen == plen && (plen == 0 || memcmp(p->ns[i].pfx, pfx, plen) == 0)) {
            *uri = p->ns[i].uri; *ulen = p->ns[i].ulen; return;
        }
    }
    *uri = ""; *ulen = 0;
}

static void x_add_text(XElem *el, const char *txt, size_t len) {
    if (len == 0) return;
    if (el->clen > 0 && el->children[el->clen - 1].is_text) {
        XChild *ch = &el->children[el->clen - 1];
        ch->text = (char *)realloc(ch->text, ch->tlen + len + 1);
        memcpy(ch->text + ch->tlen, txt, len);
        ch->tlen += len;
        ch->text[ch->tlen] = '\0';
        return;
    }
    if (el->clen == el->ccap) {
        el->ccap = el->ccap ? el->ccap * 2 : 8;
        el->children = (XChild *)realloc(el->children, el->ccap * sizeof(XChild));
    }
    el->children[el->clen++] = (XChild){ true, dup_span(txt, len), len, NULL };
}

static XElem *x_parse_elem(XParser *p) {
    p->pos++; /* '<' */
    size_t nstart = p->pos, nend = x_name_end(p);
    p->pos = nend;
    int saved_ns = p->ns_len;
    typedef struct { const char *k; size_t kl; char *v; size_t vl; } RawAttr;
    RawAttr raw[32]; int rlen = 0;
    for (;;) {
        x_skip_ws(p);
        if (p->pos >= p->n || p->s[p->pos] == '>' || p->s[p->pos] == '/') break;
        size_t ks = p->pos, ke = x_name_end(p);
        p->pos = ke;
        x_skip_ws(p);
        if (p->pos < p->n && p->s[p->pos] == '=') p->pos++;
        x_skip_ws(p);
        size_t vl;
        char *val = x_read_attr_val(p, &vl);
        size_t kl = ke - ks;
        if (kl == 5 && memcmp(p->s + ks, "xmlns", 5) == 0) {
            p->ns[p->ns_len++] = (NsBind){ "", 0, val, vl };
        } else if (kl > 6 && memcmp(p->s + ks, "xmlns:", 6) == 0) {
            p->ns[p->ns_len++] = (NsBind){ dup_span(p->s + ks + 6, kl - 6), kl - 6, val, vl };
        } else if (rlen < 32) {
            raw[rlen++] = (RawAttr){ p->s + ks, kl, val, vl };
        }
    }
    XElem *el = (XElem *)calloc(1, sizeof(XElem));
    const char *colon = (const char *)memchr(p->s + nstart, ':', nend - nstart);
    if (colon) {
        size_t pl = (size_t)(colon - (p->s + nstart));
        x_lookup_ns(p, p->s + nstart, pl, &el->uri, &el->ulen);
        el->llen = (size_t)((p->s + nend) - (colon + 1));
        el->local = dup_span(colon + 1, el->llen);
    } else {
        x_lookup_ns(p, "", 0, &el->uri, &el->ulen);
        el->llen = nend - nstart;
        el->local = dup_span(p->s + nstart, el->llen);
    }
    if (rlen > 0) {
        el->attrs = (XAttr *)malloc((size_t)rlen * sizeof(XAttr));
        el->acap = (size_t)rlen;
        for (int i = 0; i < rlen; i++) {
            const char *ac = (const char *)memchr(raw[i].k, ':', raw[i].kl);
            char *au = ""; size_t aul = 0;
            char *al; size_t all;
            if (ac) {
                size_t pl = (size_t)(ac - raw[i].k);
                x_lookup_ns(p, raw[i].k, pl, &au, &aul);
                all = raw[i].kl - pl - 1;
                al = dup_span(ac + 1, all);
            } else {
                all = raw[i].kl;
                al = dup_span(raw[i].k, all);
            }
            el->attrs[el->alen++] = (XAttr){ au, aul, al, all, raw[i].v, raw[i].vl };
        }
    }
    if (p->pos + 1 < p->n && p->s[p->pos] == '/' && p->s[p->pos + 1] == '>') {
        p->pos += 2;
        p->ns_len = saved_ns;
        return el;
    }
    if (p->pos < p->n && p->s[p->pos] == '>') p->pos++;
    while (p->pos < p->n) {
        if (p->s[p->pos] == '<') {
            if (p->pos + 1 < p->n && p->s[p->pos + 1] == '/') {
                const char *gt = (const char *)memchr(p->s + p->pos, '>', p->n - p->pos);
                p->pos = gt ? (size_t)(gt - p->s) + 1 : p->n;
                break;
            }
            if (p->pos + 4 <= p->n && memcmp(p->s + p->pos, "<!--", 4) == 0) {
                const char *end = strstr(p->s + p->pos + 4, "-->");
                p->pos = end ? (size_t)(end - p->s) + 3 : p->n;
                continue;
            }
            if (p->pos + 9 <= p->n && memcmp(p->s + p->pos, "<![CDATA[", 9) == 0) {
                size_t cs = p->pos + 9;
                const char *end = strstr(p->s + cs, "]]>");
                size_t ce = end ? (size_t)(end - p->s) : p->n;
                x_add_text(el, p->s + cs, ce - cs);
                p->pos = end ? ce + 3 : p->n;
                continue;
            }
            XElem *child = x_parse_elem(p);
            if (el->clen == el->ccap) {
                el->ccap = el->ccap ? el->ccap * 2 : 8;
                el->children = (XChild *)realloc(el->children, el->ccap * sizeof(XChild));
            }
            el->children[el->clen++] = (XChild){ false, NULL, 0, child };
        } else {
            size_t st = p->pos, i = st;
            while (i < p->n && p->s[i] != '<' && p->s[i] != '&' && p->s[i] != '\r') i++;
            if (i < p->n && p->s[i] == '<') {
                x_add_text(el, p->s + st, i - st);
                p->pos = i;
            } else {
                Buf b; buf_init(&b, 64);
                size_t run = st;
                while (p->pos < p->n && p->s[p->pos] != '<') {
                    char c = p->s[p->pos];
                    if (c == '&') {
                        if (p->pos > run) buf_put(&b, p->s + run, p->pos - run);
                        x_decode_ref(p, &b);
                        run = p->pos;
                    } else if (c == '\r') {
                        if (p->pos > run) buf_put(&b, p->s + run, p->pos - run);
                        buf_putc(&b, '\n');
                        if (p->pos + 1 < p->n && p->s[p->pos + 1] == '\n') p->pos += 2; else p->pos++;
                        run = p->pos;
                    } else p->pos++;
                }
                if (p->pos > run) buf_put(&b, p->s + run, p->pos - run);
                x_add_text(el, b.data, b.len);
                free(b.data);
            }
        }
    }
    p->ns_len = saved_ns;
    return el;
}

static XElem *parse_xml_c(const char *s, size_t n) {
    XParser p = { s, 0, n, {{0}}, 0 };
    for (;;) {
        x_skip_ws(&p);
        if (p.pos + 2 <= p.n && p.s[p.pos] == '<' && p.s[p.pos + 1] == '?') {
            const char *end = strstr(p.s + p.pos + 2, "?>");
            p.pos = end ? (size_t)(end - p.s) + 2 : p.n;
        } else if (p.pos + 4 <= p.n && memcmp(p.s + p.pos, "<!--", 4) == 0) {
            const char *end = strstr(p.s + p.pos + 4, "-->");
            p.pos = end ? (size_t)(end - p.s) + 3 : p.n;
        } else break;
    }
    return x_parse_elem(&p);
}

static void dump_xml_name(Buf *b, const char *u, size_t ul, const char *l, size_t ll) {
    if (ul > 0) { buf_putc(b, '{'); buf_put(b, u, ul); buf_putc(b, '}'); }
    buf_put(b, l, ll);
}

static void dump_xml_elem(Buf *b, XElem *el) {
    buf_put(b, "E:", 2);
    dump_xml_name(b, el->uri, el->ulen, el->local, el->llen);
    for (size_t i = 0; i < el->alen; i++) {
        buf_putc(b, ' ');
        dump_xml_name(b, el->attrs[i].uri, el->attrs[i].ulen, el->attrs[i].local, el->attrs[i].llen);
        buf_putc(b, '=');
        buf_put_qstr(b, el->attrs[i].val, el->attrs[i].vlen);
    }
    buf_putc(b, '\n');
    for (size_t i = 0; i < el->clen; i++) {
        if (el->children[i].is_text) {
            buf_put(b, "T:", 2);
            buf_put_qstr(b, el->children[i].text, el->children[i].tlen);
            buf_putc(b, '\n');
        } else dump_xml_elem(b, el->children[i].elem);
    }
    buf_put(b, "/E\n", 3);
}

static size_t xml_text_len(XElem *el) {
    size_t tot = 0;
    for (size_t i = 0; i < el->clen; i++) {
        if (el->children[i].is_text) tot += el->children[i].tlen;
        else tot += xml_text_len(el->children[i].elem);
    }
    return tot;
}

static size_t xml_elem_count(XElem *el) {
    size_t n = 0;
    for (size_t i = 0; i < el->clen; i++) if (!el->children[i].is_text) n++;
    return n;
}

/* ---------- Markdown to HTML ---------- */

typedef struct { char *key; size_t klen; char *url; size_t ulen; char *title; size_t tlen; } MdRef;

static void md_esc_html(Buf *b, const char *s, size_t n) {
    size_t st = 0;
    for (size_t i = 0; i < n; i++) {
        const char *rep = NULL; size_t rl = 0;
        switch (s[i]) {
            case '&':  rep = "&amp;";  rl = 5; break;
            case '<':  rep = "&lt;";   rl = 4; break;
            case '>':  rep = "&gt;";   rl = 4; break;
            case '"':  rep = "&quot;"; rl = 6; break;
            case '\'': rep = "&#39;";  rl = 5; break;
            default: break;
        }
        if (rep) {
            if (i > st) buf_put(b, s + st, i - st);
            buf_put(b, rep, rl);
            st = i + 1;
        }
    }
    if (n > st) buf_put(b, s + st, n - st);
}

static bool md_is_punct(char c) {
    return (c >= '!' && c <= '/') || (c >= ':' && c <= '@') || (c >= '[' && c <= '`') || (c >= '{' && c <= '~');
}

static void md_split_url_title(const char *s, size_t n, const char **u, size_t *ul, const char **t, size_t *tl) {
    while (n > 0 && s[0] == ' ') { s++; n--; }
    while (n > 0 && s[n - 1] == ' ') n--;
    const char *sp = (const char *)memchr(s, ' ', n);
    if (!sp) { *u = s; *ul = n; *t = ""; *tl = 0; return; }
    *u = s; *ul = (size_t)(sp - s);
    const char *rs = sp + 1; size_t rn = n - *ul - 1;
    while (rn > 0 && rs[0] == ' ') { rs++; rn--; }
    if (rn >= 2 && rs[0] == '"' && rs[rn - 1] == '"') { *t = rs + 1; *tl = rn - 2; }
    else { *t = ""; *tl = 0; }
}

static void md_render_inline(Buf *b, const char *s, size_t n, MdRef *refs, size_t rcnt) {
    size_t i = 0;
    while (i < n) {
        char c = s[i];
        if (c == '\\' && i + 1 < n && md_is_punct(s[i + 1])) {
            md_esc_html(b, s + i + 1, 1); i += 2; continue;
        }
        if (c == '&') {
            if (i + 2 < n && s[i + 1] == '#') {
                bool hex = (s[i + 2] == 'x' || s[i + 2] == 'X');
                size_t j = i + (hex ? 3 : 2), st = j;
                while (j < n && s[j] != ';' && j - st < 8) j++;
                if (j < n && s[j] == ';' && j > st) {
                    char tmp[16]; memcpy(tmp, s + st, j - st); tmp[j - st] = '\0';
                    uint32_t cp = (uint32_t)strtoul(tmp, NULL, hex ? 16 : 10);
                    Buf u; buf_init(&u, 8); x_push_utf8(&u, cp);
                    md_esc_html(b, u.data, u.len); free(u.data);
                    i = j + 1; continue;
                }
            } else {
                const char *semi = (const char *)memchr(s + i + 1, ';', n - i - 1 < 16 ? n - i - 1 : 16);
                if (semi) {
                    size_t nl = (size_t)(semi - (s + i + 1));
                    const char *nm = s + i + 1;
                    if (nl == 3 && memcmp(nm, "amp", 3) == 0) { buf_put(b, "&amp;", 5); i += 5; continue; }
                    if (nl == 2 && memcmp(nm, "lt", 2) == 0) { buf_put(b, "&lt;", 4); i += 4; continue; }
                    if (nl == 2 && memcmp(nm, "gt", 2) == 0) { buf_put(b, "&gt;", 4); i += 4; continue; }
                    if (nl == 4 && memcmp(nm, "quot", 4) == 0) { buf_put(b, "&quot;", 6); i += 6; continue; }
                    if (nl == 5 && memcmp(nm, "mdash", 5) == 0) { buf_put(b, "\xE2\x80\x94", 3); i += 7; continue; }
                    if (nl == 5 && memcmp(nm, "ndash", 5) == 0) { buf_put(b, "\xE2\x80\x93", 3); i += 7; continue; }
                }
            }
            buf_put(b, "&amp;", 5); i++; continue;
        }
        if (c == '`') {
            const char *end = (const char *)memchr(s + i + 1, '`', n - i - 1);
            if (end) {
                size_t el = (size_t)(end - (s + i + 1));
                buf_put(b, "<code>", 6); md_esc_html(b, s + i + 1, el); buf_put(b, "</code>", 7);
                i = (size_t)(end - s) + 1; continue;
            }
        }
        if (c == '*' && i + 1 < n && s[i + 1] == '*') {
            const char *end = (const char *)memmem(s + i + 2, n - i - 2, "**", 2);
            if (end) {
                buf_put(b, "<strong>", 8); md_render_inline(b, s + i + 2, (size_t)(end - (s + i + 2)), refs, rcnt); buf_put(b, "</strong>", 9);
                i = (size_t)(end - s) + 2; continue;
            }
        }
        if (c == '*') {
            const char *end = (const char *)memchr(s + i + 1, '*', n - i - 1);
            if (end) {
                buf_put(b, "<em>", 4); md_render_inline(b, s + i + 1, (size_t)(end - (s + i + 1)), refs, rcnt); buf_put(b, "</em>", 5);
                i = (size_t)(end - s) + 1; continue;
            }
        }
        if (c == '~' && i + 1 < n && s[i + 1] == '~') {
            const char *end = (const char *)memmem(s + i + 2, n - i - 2, "~~", 2);
            if (end) {
                buf_put(b, "<del>", 5); md_render_inline(b, s + i + 2, (size_t)(end - (s + i + 2)), refs, rcnt); buf_put(b, "</del>", 6);
                i = (size_t)(end - s) + 2; continue;
            }
        }
        if (c == '<') {
            if ((i + 9 < n && memcmp(s + i + 1, "https://", 8) == 0) || (i + 8 < n && memcmp(s + i + 1, "http://", 7) == 0)) {
                const char *gt = (const char *)memchr(s + i + 1, '>', n - i - 1);
                if (gt) {
                    size_t ul = (size_t)(gt - (s + i + 1));
                    buf_put(b, "<a href=\"", 9); md_esc_html(b, s + i + 1, ul); buf_put(b, "\">", 2);
                    md_esc_html(b, s + i + 1, ul); buf_put(b, "</a>", 4);
                    i = (size_t)(gt - s) + 1; continue;
                }
            }
            buf_put(b, "&lt;", 4); i++; continue;
        }
        if (c == '!' && i + 1 < n && s[i + 1] == '[') {
            const char *rb = (const char *)memchr(s + i + 2, ']', n - i - 2);
            if (rb && (size_t)(rb - s) + 1 < n && rb[1] == '(') {
                size_t p0 = (size_t)(rb - s) + 2;
                const char *rp = (const char *)memchr(s + p0, ')', n - p0);
                if (rp) {
                    const char *u, *t; size_t ul, tl;
                    md_split_url_title(s + p0, (size_t)(rp - (s + p0)), &u, &ul, &t, &tl);
                    buf_put(b, "<img src=\"", 10); md_esc_html(b, u, ul);
                    buf_put(b, "\" alt=\"", 7); md_esc_html(b, s + i + 2, (size_t)(rb - (s + i + 2)));
                    buf_putc(b, '"');
                    if (tl > 0) { buf_put(b, " title=\"", 8); md_esc_html(b, t, tl); buf_putc(b, '"'); }
                    buf_put(b, " />", 3);
                    i = (size_t)(rp - s) + 1; continue;
                }
            }
        }
        if (c == '[') {
            const char *rb = (const char *)memchr(s + i + 1, ']', n - i - 1);
            if (rb) {
                size_t after = (size_t)(rb - s) + 1;
                if (after < n && s[after] == '(') {
                    const char *rp = (const char *)memchr(s + after + 1, ')', n - after - 1);
                    if (rp) {
                        const char *u, *t; size_t ul, tl;
                        md_split_url_title(s + after + 1, (size_t)(rp - (s + after + 1)), &u, &ul, &t, &tl);
                        buf_put(b, "<a href=\"", 9); md_esc_html(b, u, ul); buf_putc(b, '"');
                        if (tl > 0) { buf_put(b, " title=\"", 8); md_esc_html(b, t, tl); buf_putc(b, '"'); }
                        buf_putc(b, '>'); md_render_inline(b, s + i + 1, (size_t)(rb - (s + i + 1)), refs, rcnt);
                        buf_put(b, "</a>", 4);
                        i = (size_t)(rp - s) + 1; continue;
                    }
                } else if (after < n && s[after] == '[') {
                    const char *rb2 = (const char *)memchr(s + after + 1, ']', n - after - 1);
                    if (rb2) {
                        size_t kl = (size_t)(rb2 - (s + after + 1));
                        for (size_t r = 0; r < rcnt; r++) {
                            if (refs[r].klen == kl && memcmp(refs[r].key, s + after + 1, kl) == 0) {
                                buf_put(b, "<a href=\"", 9); md_esc_html(b, refs[r].url, refs[r].ulen); buf_putc(b, '"');
                                if (refs[r].tlen > 0) { buf_put(b, " title=\"", 8); md_esc_html(b, refs[r].title, refs[r].tlen); buf_putc(b, '"'); }
                                buf_putc(b, '>'); md_render_inline(b, s + i + 1, (size_t)(rb - (s + i + 1)), refs, rcnt);
                                buf_put(b, "</a>", 4);
                                i = (size_t)(rb2 - s) + 1;
                                goto next_char;
                            }
                        }
                    }
                }
            }
        }
        size_t j = i + 1;
        while (j < n) {
            char ch = s[j];
            if (ch == '\\' || ch == '&' || ch == '`' || ch == '*' || ch == '~' || ch == '<' || ch == '>' || ch == '"' || ch == '\'' || ch == '!' || ch == '[') break;
            j++;
        }
        md_esc_html(b, s + i, j - i);
        i = j;
        next_char:;
    }
}

typedef struct { const char *p; size_t n; } Span;

static Span trim_span(const char *p, size_t n) {
    while (n > 0 && (*p == ' ' || *p == '\t')) { p++; n--; }
    while (n > 0 && (p[n - 1] == ' ' || p[n - 1] == '\t')) n--;
    return (Span){ p, n };
}

static int split_pipe_spans(Span ln, Span *out, int cap) {
    Span t = trim_span(ln.p, ln.n);
    if (t.n > 0 && t.p[0] == '|') { t.p++; t.n--; }
    if (t.n > 0 && t.p[t.n - 1] == '|') t.n--;
    int cnt = 0;
    size_t st = 0;
    for (size_t i = 0; i <= t.n; i++) {
        if (i == t.n || t.p[i] == '|') {
            if (cnt < cap) out[cnt++] = trim_span(t.p + st, i - st);
            st = i + 1;
        }
    }
    return cnt;
}

static char *render_markdown_c(const char *src, size_t n, size_t *out_len) {
    size_t lcap = 32768, lcnt = 0;
    Span *lines = (Span *)malloc(lcap * sizeof(Span));
    MdRef refs[64]; size_t rcnt = 0;
    size_t pos = 0;
    while (pos < n) {
        const char *nl = (const char *)memchr(src + pos, '\n', n - pos);
        size_t end = nl ? (size_t)(nl - src) : n;
        size_t ll = end - pos;
        if (ll > 3 && src[pos] == '[') {
            const char *ci = (const char *)memmem(src + pos, ll, "]: ", 3);
            if (ci && rcnt < 64) {
                size_t kl = (size_t)(ci - (src + pos + 1));
                const char *u, *t; size_t ul, tl;
                md_split_url_title(ci + 3, (size_t)((src + end) - (ci + 3)), &u, &ul, &t, &tl);
                refs[rcnt++] = (MdRef){ dup_span(src + pos + 1, kl), kl, dup_span(u, ul), ul, dup_span(t, tl), tl };
                pos = nl ? end + 1 : n;
                continue;
            }
        }
        if (lcnt == lcap) { lcap *= 2; lines = (Span *)realloc(lines, lcap * sizeof(Span)); }
        lines[lcnt++] = (Span){ src + pos, ll };
        pos = nl ? end + 1 : n;
    }
    Buf b; buf_init(&b, n * 2);
    size_t i = 0;
    while (i < lcnt) {
        Span ln = lines[i];
        Span tr = trim_span(ln.p, ln.n);
        if (tr.n == 0) { i++; continue; }
        if (tr.n == 3 && memcmp(tr.p, "---", 3) == 0) { buf_put(&b, "<hr />\n", 7); i++; continue; }
        if (tr.p[0] == '#') {
            size_t lvl = 0;
            while (lvl < tr.n && tr.p[lvl] == '#') lvl++;
            if (lvl >= 1 && lvl <= 6 && (lvl == tr.n || tr.p[lvl] == ' ')) {
                Span c = trim_span(tr.p + lvl, tr.n - lvl);
                buf_put(&b, "<h", 2); buf_putc(&b, (char)('0' + lvl)); buf_putc(&b, '>');
                md_render_inline(&b, c.p, c.n, refs, rcnt);
                buf_put(&b, "</h", 3); buf_putc(&b, (char)('0' + lvl)); buf_put(&b, ">\n", 2);
                i++; continue;
            }
        }
        if (tr.n >= 3 && memcmp(tr.p, "```", 3) == 0) {
            Span lang = trim_span(tr.p + 3, tr.n - 3);
            buf_put(&b, "<pre><code", 10);
            if (lang.n > 0) { buf_put(&b, " class=\"language-", 17); md_esc_html(&b, lang.p, lang.n); buf_putc(&b, '"'); }
            buf_putc(&b, '>');
            i++;
            while (i < lcnt) {
                Span cl = trim_span(lines[i].p, lines[i].n);
                if (cl.n == 3 && memcmp(cl.p, "```", 3) == 0) { i++; break; }
                md_esc_html(&b, lines[i].p, lines[i].n); buf_putc(&b, '\n');
                i++;
            }
            buf_put(&b, "</code></pre>\n", 14);
            continue;
        }
        if (tr.n >= 2 && tr.p[0] == '>' && tr.p[1] == ' ') {
            buf_put(&b, "<blockquote>\n<p>", 16);
            md_render_inline(&b, tr.p + 2, tr.n - 2, refs, rcnt);
            buf_put(&b, "</p>\n</blockquote>\n", 19);
            i++; continue;
        }
        if (tr.p[0] == '|' && i + 1 < lcnt && trim_span(lines[i + 1].p, lines[i + 1].n).n > 0 && trim_span(lines[i + 1].p, lines[i + 1].n).p[0] == '|') {
            Span hdr[16], dels[16];
            int hc = split_pipe_spans(ln, hdr, 16);
            int dc = split_pipe_spans(lines[i + 1], dels, 16);
            const char *al[16];
            for (int k = 0; k < dc; k++) {
                bool l = dels[k].n > 0 && dels[k].p[0] == ':';
                bool r = dels[k].n > 0 && dels[k].p[dels[k].n - 1] == ':';
                al[k] = (l && r) ? " align=\"center\"" : l ? " align=\"left\"" : r ? " align=\"right\"" : "";
            }
            buf_put(&b, "<table>\n<thead>\n<tr>\n", 21);
            for (int k = 0; k < hc; k++) {
                buf_put(&b, "<th", 3); if (k < dc) buf_puts(&b, al[k]); buf_putc(&b, '>');
                md_render_inline(&b, hdr[k].p, hdr[k].n, refs, rcnt);
                buf_put(&b, "</th>\n", 6);
            }
            buf_put(&b, "</tr>\n</thead>\n<tbody>\n", 23);
            i += 2;
            while (i < lcnt) {
                Span rtr = trim_span(lines[i].p, lines[i].n);
                if (rtr.n == 0 || rtr.p[0] != '|') break;
                Span cells[16];
                int cc = split_pipe_spans(lines[i], cells, 16);
                buf_put(&b, "<tr>\n", 5);
                for (int k = 0; k < dc; k++) {
                    buf_put(&b, "<td", 3); buf_puts(&b, al[k]); buf_putc(&b, '>');
                    if (k < cc) md_render_inline(&b, cells[k].p, cells[k].n, refs, rcnt);
                    buf_put(&b, "</td>\n", 6);
                }
                buf_put(&b, "</tr>\n", 6);
                i++;
            }
            buf_put(&b, "</tbody>\n</table>\n", 18);
            continue;
        }
        if (ln.n >= 2 && ln.p[0] == '-' && ln.p[1] == ' ') {
            buf_put(&b, "<ul>\n", 5);
            while (i < lcnt && lines[i].n >= 2 && lines[i].p[0] == '-' && lines[i].p[1] == ' ') {
                const char *it = lines[i].p + 2; size_t il = lines[i].n - 2;
                const char *cb = "";
                if (il >= 4 && (memcmp(it, "[x] ", 4) == 0 || memcmp(it, "[X] ", 4) == 0)) {
                    cb = "<input type=\"checkbox\" checked=\"\" disabled=\"\" /> "; it += 4; il -= 4;
                } else if (il >= 4 && memcmp(it, "[ ] ", 4) == 0) {
                    cb = "<input type=\"checkbox\" disabled=\"\" /> "; it += 4; il -= 4;
                }
                buf_put(&b, "<li>", 4); buf_puts(&b, cb); md_render_inline(&b, it, il, refs, rcnt);
                i++;
                if (i < lcnt && lines[i].n >= 4 && memcmp(lines[i].p, "  - ", 4) == 0) {
                    buf_put(&b, "\n<ul>\n", 6);
                    while (i < lcnt && lines[i].n >= 4 && memcmp(lines[i].p, "  - ", 4) == 0) {
                        buf_put(&b, "<li>", 4); md_render_inline(&b, lines[i].p + 4, lines[i].n - 4, refs, rcnt); buf_put(&b, "</li>\n", 6);
                        i++;
                    }
                    buf_put(&b, "</ul>\n", 6);
                }
                buf_put(&b, "</li>\n", 6);
            }
            buf_put(&b, "</ul>\n", 6);
            continue;
        }
        buf_put(&b, "<p>", 3);
        bool first = true;
        while (i < lcnt) {
            Span ptr = trim_span(lines[i].p, lines[i].n);
            if (ptr.n == 0) break;
            if (!first) buf_putc(&b, '\n');
            md_render_inline(&b, ptr.p, ptr.n, refs, rcnt);
            first = false;
            i++;
        }
        buf_put(&b, "</p>\n", 5);
    }
    free(lines);
    *out_len = b.len;
    return b.data;
}

static void write_file_all(const char *path, const char *data, size_t n) {
    FILE *f = fopen(path, "wb");
    if (!f) { perror(path); exit(1); }
    if (n > 0 && fwrite(data, 1, n, f) != n) { fclose(f); exit(1); }
    fclose(f);
}

int main(int argc, char **argv) {
    if (argc < 3) { fputs("usage: c-base WORKLOAD INPUT [VERIFY_OUT]\n", stderr); return 2; }
    const char *work = argv[1], *inpath = argv[2], *verify = argc >= 4 ? argv[3] : "";
    size_t n = 0;
    char *src = read_entire_file(inpath, &n);
    if (strcmp(work, "yaml") == 0) {
        int64_t t0 = now_ns();
        YParser yp = { src, 0, n, NULL, 0, 0 };
        Val *doc = y_parse_block(&yp, 0);
        int64_t t1 = now_ns();
        Val *svcs = val_map_get(doc, "services", 8);
        int64_t acc = 0;
        for (size_t i = 0; i < svcs->seq_len; i += 32) {
            Val *it = svcs->seq[i];
            acc += (int64_t)val_map_get(it, "name", 4)->slen + val_map_get(it, "replicas", 8)->iv + (int64_t)val_map_get(it, "deploy_script", 13)->slen;
        }
        if (verify[0]) { Buf b; buf_init(&b, n); dump_val(&b, doc); write_file_all(verify, b.data, b.len); free(b.data); }
        printf("yaml:%zu:%lld %lld\n", svcs->seq_len, (long long)acc, (long long)((t1 - t0) / 1000));
    } else if (strcmp(work, "toml") == 0) {
        int64_t t0 = now_ns();
        Val *doc = parse_toml_c(src, n);
        int64_t t1 = now_ns();
        Val *pkgs = val_map_get(doc, "packages", 8);
        int64_t acc = 0;
        for (size_t i = 0; i < pkgs->seq_len; i += 32) {
            Val *it = pkgs->seq[i];
            acc += (int64_t)val_map_get(it, "name", 4)->slen + (int64_t)val_map_get(it, "notes", 5)->slen + (val_map_get(it, "max_items", 9)->iv % 10000);
        }
        if (verify[0]) { Buf b; buf_init(&b, n); dump_val(&b, doc); write_file_all(verify, b.data, b.len); free(b.data); }
        printf("toml:%zu:%lld %lld\n", pkgs->seq_len, (long long)acc, (long long)((t1 - t0) / 1000));
    } else if (strcmp(work, "xml") == 0) {
        int64_t t0 = now_ns();
        XElem *root = parse_xml_c(src, n);
        int64_t t1 = now_ns();
        size_t cnt = 0, idx = 0;
        size_t acc = 0;
        for (size_t i = 0; i < root->clen; i++) {
            if (!root->children[i].is_text) {
                if ((idx & 31) == 0) {
                    XElem *el = root->children[i].elem;
                    acc += el->alen + xml_elem_count(el) + xml_text_len(el);
                }
                idx++; cnt++;
            }
        }
        if (verify[0]) { Buf b; buf_init(&b, n); dump_xml_elem(&b, root); write_file_all(verify, b.data, b.len); free(b.data); }
        printf("xml:%zu:%zu %lld\n", cnt, acc, (long long)((t1 - t0) / 1000));
    } else if (strcmp(work, "markdown") == 0) {
        int64_t t0 = now_ns();
        size_t hlen = 0;
        char *html = render_markdown_c(src, n, &hlen);
        int64_t t1 = now_ns();
        if (verify[0]) write_file_all(verify, html, hlen);
        static const char hex[] = "0123456789abcdef";
        char sample[129];
        for (size_t k = 0; k < 64 && hlen > 0; k++) {
            unsigned char c = (unsigned char)html[(k * hlen) / 64];
            sample[k * 2] = hex[c >> 4];
            sample[k * 2 + 1] = hex[c & 15];
        }
        sample[hlen > 0 ? 128 : 0] = '\0';
        printf("%s:%zu %lld\n", sample, hlen, (long long)((t1 - t0) / 1000));
        free(html);
    } else {
        fputs("unknown workload\n", stderr); return 2;
    }
    free(src);
    return 0;
}
