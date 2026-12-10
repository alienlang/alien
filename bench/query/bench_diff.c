/* C Myers O(ND) linear-space diff + GNU boundary shifting + unified diff comparator. */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    const char *ptr;
    size_t len;
    uint64_t hash;
    int64_t id;
} Line;

typedef struct {
    Line *items;
    int64_t len;
    int64_t cap;
} LineVec;

typedef struct {
    int64_t x0, x1, y0, y1;
} Box;

typedef struct {
    char *data;
    size_t len;
    size_t cap;
} Buf;

static void buf_grow(Buf *b, size_t need) {
    if (b->len + need <= b->cap) return;
    size_t nc = b->cap ? b->cap * 2 : 65536;
    while (nc < b->len + need) nc *= 2;
    b->data = (char *)realloc(b->data, nc);
    if (!b->data) { perror("realloc"); exit(1); }
    b->cap = nc;
}

static void buf_push(Buf *b, const char *s, size_t n) {
    buf_grow(b, n);
    memcpy(b->data + b->len, s, n);
    b->len += n;
}

static void buf_push_c(Buf *b, char c) {
    buf_grow(b, 1);
    b->data[b->len++] = c;
}

static char *read_all(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); exit(1); }
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    rewind(f);
    char *buf = (char *)malloc((size_t)sz + 1);
    if (!buf) { perror("malloc"); exit(1); }
    if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) { perror("fread"); exit(1); }
    buf[sz] = '\0';
    fclose(f);
    *out_len = (size_t)sz;
    return buf;
}

static uint64_t fnv1a(const char *p, size_t n) {
    uint64_t h = 14695981039346656037ULL;
    for (size_t i = 0; i < n; i++) {
        h ^= (unsigned char)p[i];
        h *= 1099511628211ULL;
    }
    return h;
}

static LineVec split_lines(const char *s, size_t n) {
    LineVec v = {NULL, 0, 1024};
    v.items = (Line *)malloc((size_t)v.cap * sizeof(Line));
    size_t i = 0;
    while (i < n) {
        const char *nl = (const char *)memchr(s + i, '\n', n - i);
        size_t e = nl ? (size_t)(nl - s) + 1 : n;
        if (v.len == v.cap) {
            v.cap *= 2;
            v.items = (Line *)realloc(v.items, (size_t)v.cap * sizeof(Line));
        }
        v.items[v.len++] = (Line){s + i, e - i, fnv1a(s + i, e - i), -1};
        i = e;
    }
    return v;
}

typedef struct {
    const char *ptr;
    size_t len;
    uint64_t hash;
    int64_t id;
} Slot;

static int64_t intern_both(LineVec *a, LineVec *b) {
    size_t total = (size_t)(a->len + b->len);
    size_t cap = 64;
    while (cap < total * 2 + 16) cap <<= 1;
    Slot *tab = (Slot *)calloc(cap, sizeof(Slot));
    size_t mask = cap - 1;
    int64_t next_id = 0;
    LineVec *vecs[2] = {a, b};
    for (int side = 0; side < 2; side++) {
        LineVec *lv = vecs[side];
        for (int64_t i = 0; i < lv->len; i++) {
            Line *ln = &lv->items[i];
            size_t idx = (size_t)ln->hash & mask;
            for (;;) {
                if (tab[idx].ptr == NULL) {
                    tab[idx] = (Slot){ln->ptr, ln->len, ln->hash, next_id};
                    ln->id = next_id++;
                    break;
                }
                if (tab[idx].hash == ln->hash && tab[idx].len == ln->len &&
                    memcmp(tab[idx].ptr, ln->ptr, ln->len) == 0) {
                    ln->id = tab[idx].id;
                    break;
                }
                idx = (idx + 1) & mask;
            }
        }
    }
    free(tab);
    return next_id;
}

static void myers_box(const int64_t *xv, const int64_t *yv, const int64_t *xi, const int64_t *yi,
                      int64_t m, int64_t bo, int64_t *vv, uint8_t *ma, uint8_t *mb,
                      int64_t x0, int64_t x1, int64_t y0, int64_t y1) {
    const int64_t BIG = INT64_MAX / 4;
    while (x0 < x1 && y0 < y1 && xv[x0] == yv[y0]) { x0++; y0++; }
    while (x0 < x1 && y0 < y1 && xv[x1 - 1] == yv[y1 - 1]) { x1--; y1--; }
    if (x0 == x1) {
        for (int64_t y = y0; y < y1; y++) mb[yi[y]] = 1;
        return;
    }
    if (y0 == y1) {
        for (int64_t x = x0; x < x1; x++) ma[xi[x]] = 1;
        return;
    }
    int64_t off = m + 1;
    int64_t *vf = vv + off;
    int64_t *vb = vv + bo + off;
    int64_t fmid = x0 - y0, bmid = x1 - y1;
    int64_t fmin = fmid, fmax = fmid, bmin = bmid, bmax = bmid;
    int odd = (int)((fmid - bmid) & 1);
    vf[fmid] = x0;
    vb[bmid] = x1;
    int64_t xm = -1, ym = -1;
    for (;;) {
        if (fmin > x0 - y1) vf[--fmin - 1] = -1; else ++fmin;
        if (fmax < x1 - y0) vf[++fmax + 1] = -1; else --fmax;
        for (int64_t d = fmax; d >= fmin; d -= 2) {
            int64_t tlo = vf[d - 1], thi = vf[d + 1];
            int64_t del = (tlo >= 0 && tlo < x1) ? (tlo + 1) : -1;
            int64_t ins = (thi >= 0 && thi - d <= y1) ? thi : -1;
            int64_t x = del >= ins ? del : ins;
            if (x >= 0) {
                int64_t y = x - d;
                while (x < x1 && y < y1 && xv[x] == yv[y]) { x++; y++; }
            }
            vf[d] = x;
            if (odd && x >= 0 && bmin <= d && d <= bmax && vb[d] <= x) {
                xm = x; ym = x - d; goto split;
            }
        }
        if (bmin > x0 - y1) vb[--bmin - 1] = BIG; else ++bmin;
        if (bmax < x1 - y0) vb[++bmax + 1] = BIG; else --bmax;
        for (int64_t d = bmax; d >= bmin; d -= 2) {
            int64_t tlo = vb[d - 1], thi = vb[d + 1];
            int64_t up = (tlo < BIG && tlo - d >= y0) ? tlo : BIG;
            int64_t left = (thi < BIG && thi > x0) ? (thi - 1) : BIG;
            int64_t x = up <= left ? up : left;
            if (x < BIG) {
                int64_t y = x - d;
                while (x > x0 && y > y0 && xv[x - 1] == yv[y - 1]) { x--; y--; }
            }
            vb[d] = x;
            if (!odd && x < BIG && fmin <= d && d <= fmax && x <= vf[d]) {
                xm = x; ym = x - d; goto split;
            }
        }
    }
split:
    myers_box(xv, yv, xi, yi, m, bo, vv, ma, mb, x0, xm, y0, ym);
    myers_box(xv, yv, xi, yi, m, bo, vv, ma, mb, xm, x1, ym, y1);
}

static void shift_side(const LineVec *lv, uint8_t *flags, const uint8_t *other) {
    int64_t i = 0, j = 0, iend = lv->len;
    for (;;) {
        while (i < iend && !flags[i]) {
            i++;
            while (other[j]) j++;
            j++;
        }
        if (i == iend) break;
        int64_t start = i;
        while (flags[++i]) {}
        while (other[j]) j++;
        int64_t runlength, corresponding;
        do {
            runlength = i - start;
            while (start > 0 && lv->items[start - 1].id == lv->items[i - 1].id) {
                flags[--start] = 1;
                flags[--i] = 0;
                while (start > 0 && flags[start - 1]) start--;
                while (other[--j]) {}
            }
            corresponding = other[j - 1] ? i : iend;
            while (i < iend && lv->items[start].id == lv->items[i].id) {
                flags[start++] = 0;
                flags[i++] = 1;
                while (flags[i]) i++;
                while (other[++j]) corresponding = i;
            }
        } while (runlength != i - start);
        while (corresponding < i) {
            flags[--start] = 1;
            flags[--i] = 0;
            while (other[--j]) {}
        }
    }
}

static void push_range(Buf *out, int64_t s, int64_t c) {
    char tmp[64];
    int n = (c == 1) ? snprintf(tmp, sizeof(tmp), "%lld", (long long)s)
                     : snprintf(tmp, sizeof(tmp), "%lld,%lld", (long long)s, (long long)c);
    buf_push(out, tmp, (size_t)n);
}

static void push_hline(Buf *out, char pfx, Line ln) {
    buf_push_c(out, pfx);
    buf_push(out, ln.ptr, ln.len);
    if (ln.len == 0 || ln.ptr[ln.len - 1] != '\n') {
        static const char m[] = "\n\\ No newline at end of file\n";
        buf_push(out, m, sizeof(m) - 1);
    }
}

static void emit_result(const char *buf, size_t len, const char *verify_path) {
    if (verify_path) {
        FILE *f = fopen(verify_path, "wb");
        if (!f) { perror(verify_path); exit(1); }
        if (len > 0 && fwrite(buf, 1, len, f) != len) { perror("fwrite"); exit(1); }
        if (fclose(f) != 0) { perror("fclose"); exit(1); }
        return;
    }
    if (len == 0) { fputs("empty output\n", stderr); exit(1); }
    static const char hex[] = "0123456789abcdef";
    char sample[129];
    for (int i = 0; i < 64; i++) {
        size_t idx = (size_t)i * (len - 1) / 63;
        unsigned char c = (unsigned char)buf[idx];
        sample[2 * i] = hex[c >> 4];
        sample[2 * i + 1] = hex[c & 15];
    }
    sample[128] = '\0';
    printf("%zu:%s\n", len, sample);
}

int main(int argc, char **argv) {
    if (argc < 3) {
        fputs("usage: bench_diff diff-5pct|diff-20pct DIR [VERIFY_PATH]\n", stderr);
        return 1;
    }
    const char *tag = (strcmp(argv[1], "diff-5pct") == 0) ? "diff5"
                    : (strcmp(argv[1], "diff-20pct") == 0) ? "diff20" : NULL;
    if (!tag) { fputs("unknown diff workload\n", stderr); return 1; }
    char pold[4096], pnew[4096];
    snprintf(pold, sizeof(pold), "%s/%s_old.txt", argv[2], tag);
    snprintf(pnew, sizeof(pnew), "%s/%s_new.txt", argv[2], tag);

    size_t len_a = 0, len_b = 0;
    char *raw_a = read_all(pold, &len_a);
    char *raw_b = read_all(pnew, &len_b);
    LineVec a = split_lines(raw_a, len_a);
    LineVec b = split_lines(raw_b, len_b);
    int64_t distinct = intern_both(&a, &b);

    int64_t *cnt = (int64_t *)calloc((size_t)(2 * distinct + 2), sizeof(int64_t));
    for (int64_t i = 0; i < a.len; i++) cnt[2 * a.items[i].id]++;
    for (int64_t i = 0; i < b.len; i++) cnt[2 * b.items[i].id + 1]++;

    uint8_t *ma_buf = (uint8_t *)calloc((size_t)(a.len + 2), 1);
    uint8_t *mb_buf = (uint8_t *)calloc((size_t)(b.len + 2), 1);
    uint8_t *ma = ma_buf + 1, *mb = mb_buf + 1;

    int64_t *xv = (int64_t *)malloc((size_t)(a.len + 1) * sizeof(int64_t));
    int64_t *xi = (int64_t *)malloc((size_t)(a.len + 1) * sizeof(int64_t));
    int64_t *yv = (int64_t *)malloc((size_t)(b.len + 1) * sizeof(int64_t));
    int64_t *yi = (int64_t *)malloc((size_t)(b.len + 1) * sizeof(int64_t));
    int64_t cn = 0, cm = 0;
    for (int64_t i = 0; i < a.len; i++) {
        if (cnt[2 * a.items[i].id + 1] > 0) { xv[cn] = a.items[i].id; xi[cn] = i; cn++; }
        else ma[i] = 1;
    }
    for (int64_t i = 0; i < b.len; i++) {
        if (cnt[2 * b.items[i].id] > 0) { yv[cm] = b.items[i].id; yi[cm] = i; cm++; }
        else mb[i] = 1;
    }
    int64_t bo = cn + cm + 3;
    int64_t *vv = (int64_t *)calloc((size_t)(2 * bo), sizeof(int64_t));
    myers_box(xv, yv, xi, yi, cm, bo, vv, ma, mb, 0, cn, 0, cm);
    shift_side(&a, ma, mb);
    shift_side(&b, mb, ma);

    Box *changes = (Box *)malloc((size_t)(a.len + b.len + 1) * sizeof(Box));
    int64_t nch = 0;
    int64_t i = 0, j = 0;
    while (i < a.len || j < b.len) {
        if (i < a.len && !ma[i] && j < b.len && !mb[j]) { i++; j++; continue; }
        int64_t x0 = i, y0 = j;
        while (i < a.len && ma[i]) i++;
        while (j < b.len && mb[j]) j++;
        changes[nch++] = (Box){x0, i, y0, j};
    }

    Buf out = {NULL, 0, 0};
    if (nch > 0) {
        buf_push(&out, "--- a\n+++ b\n", 12);
        const int64_t ctx = 3;
        int64_t g = 0;
        while (g < nch) {
            int64_t e = g + 1;
            while (e < nch && changes[e].x0 - changes[e - 1].x1 < 2 * ctx + 1) e++;
            int64_t s0 = changes[g].x0 - ctx; if (s0 < 0) s0 = 0;
            int64_t s1 = changes[g].y0 - ctx; if (s1 < 0) s1 = 0;
            int64_t e0 = changes[e - 1].x1 + ctx; if (e0 > a.len) e0 = a.len;
            int64_t e1 = changes[e - 1].y1 + ctx; if (e1 > b.len) e1 = b.len;
            int64_t oc = e0 - s0, nc = e1 - s1;
            buf_push(&out, "@@ -", 4);
            push_range(&out, oc == 0 ? s0 : s0 + 1, oc);
            buf_push(&out, " +", 2);
            push_range(&out, nc == 0 ? s1 : s1 + 1, nc);
            buf_push(&out, " @@\n", 4);
            int64_t p0 = s0;
            for (int64_t k = g; k < e; k++) {
                for (int64_t u = p0; u < changes[k].x0; u++) push_hline(&out, ' ', a.items[u]);
                for (int64_t u = changes[k].x0; u < changes[k].x1; u++) push_hline(&out, '-', a.items[u]);
                for (int64_t u = changes[k].y0; u < changes[k].y1; u++) push_hline(&out, '+', b.items[u]);
                p0 = changes[k].x1;
            }
            for (int64_t u = p0; u < e0; u++) push_hline(&out, ' ', a.items[u]);
            g = e;
        }
    }

    emit_result(out.data, out.len, argc > 3 ? argv[3] : NULL);
    free(out.data); free(changes); free(vv); free(xv); free(xi); free(yv); free(yi);
    free(ma_buf); free(mb_buf); free(cnt); free(a.items); free(b.items); free(raw_a); free(raw_b);
    return 0;
}
