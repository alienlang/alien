/* bench/pathfind/baseline.c -- C11 reference baseline for bench/pathfind/run.aln.
 * Implements 4-ary heap 8-way strict A*, Jump Point Search (JPS), Bidirectional Dijkstra,
 * and Stall-on-Demand Contraction Hierarchies with exact iterative shortcut unpacking.
 * Clean under -Wall -Wextra -Werror and AddressSanitizer + UBSan + LeakSanitizer. */
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static const int64_t CARD_COST = 93222358LL;
static const int64_t DIAG_COST = 131836323LL;
static const int64_t DIAG_DIFF = 38613965LL;
static const int64_t INF64 = 576460752303423488LL;
static const int64_t HASH_MOD = 2147483647LL;

static void die(const char *msg) {
    fprintf(stderr, "pathfind C error: %s\n", msg);
    exit(1);
}

static uint64_t now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) die("clock_gettime failed");
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static uint8_t *read_all(const char *dir, const char *name, size_t *out_len) {
    size_t plen = strlen(dir) + strlen(name) + 2;
    char *path = (char *)malloc(plen);
    if (!path) die("oom path");
    snprintf(path, plen, "%s/%s", dir, name);
    FILE *f = fopen(path, "rb");
    free(path);
    if (!f) die("fopen failed");
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); die("fseek failed"); }
    long sz = ftell(f);
    if (sz < 0) { fclose(f); die("ftell failed"); }
    rewind(f);
    uint8_t *buf = (uint8_t *)malloc((size_t)sz + 1);
    if (!buf) { fclose(f); die("oom read"); }
    if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) { free(buf); fclose(f); die("fread failed"); }
    fclose(f);
    *out_len = (size_t)sz;
    return buf;
}

static uint32_t rd_u32(const uint8_t *p) {
    uint32_t v;
    memcpy(&v, p, 4);
    return v;
}

static int32_t rd_i32(const uint8_t *p) {
    int32_t v;
    memcpy(&v, p, 4);
    return v;
}

/* 4-ary min-heap matching Alien's stride-2 4-ary hole-sifting heap. */
typedef struct {
    int64_t *k;
    int32_t *v;
    size_t sz;
    size_t cap;
} Heap4;

static void heap_init(Heap4 *h, size_t cap) {
    h->k = (int64_t *)malloc(cap * sizeof(int64_t));
    h->v = (int32_t *)malloc(cap * sizeof(int32_t));
    if (!h->k || !h->v) die("oom heap");
    h->sz = 0;
    h->cap = cap;
}

static void heap_free(Heap4 *h) {
    free(h->k);
    free(h->v);
}

static inline void heap_push(Heap4 *h, int64_t key, int32_t val) {
    if (h->sz == h->cap) {
        size_t ncap = h->cap * 2;
        int64_t *nk = (int64_t *)realloc(h->k, ncap * sizeof(int64_t));
        int32_t *nv = (int32_t *)realloc(h->v, ncap * sizeof(int32_t));
        if (!nk || !nv) die("oom heap grow");
        h->k = nk;
        h->v = nv;
        h->cap = ncap;
    }
    size_t idx = h->sz++;
    while (idx > 0) {
        size_t par = (idx - 1) >> 2;
        if (key < h->k[par]) {
            h->k[idx] = h->k[par];
            h->v[idx] = h->v[par];
            idx = par;
        } else {
            break;
        }
    }
    h->k[idx] = key;
    h->v[idx] = val;
}

static inline void heap_pop(Heap4 *h, int64_t *out_k, int32_t *out_v) {
    *out_k = h->k[0];
    *out_v = h->v[0];
    size_t nsz = --h->sz;
    if (nsz == 0) return;
    int64_t lk = h->k[nsz];
    int32_t lv = h->v[nsz];
    size_t idx = 0;
    for (;;) {
        size_t c0 = (idx << 2) + 1;
        if (c0 >= nsz) break;
        size_t bi = c0;
        int64_t bk = h->k[c0];
        size_t end = c0 + 4 < nsz ? c0 + 4 : nsz;
        for (size_t c = c0 + 1; c < end; c++) {
            if (h->k[c] < bk) { bk = h->k[c]; bi = c; }
        }
        if (bk < lk) {
            h->k[idx] = bk;
            h->v[idx] = h->v[bi];
            idx = bi;
        } else {
            break;
        }
    }
    h->k[idx] = lk;
    h->v[idx] = lv;
}

static inline int64_t octile(int x, int y, int gx, int gy) {
    int dx = x > gx ? x - gx : gx - x;
    int dy = y > gy ? y - gy : gy - y;
    int mn = dx < dy ? dx : dy;
    int mx = dx > dy ? dx : dy;
    return (int64_t)mx * CARD_COST + (int64_t)mn * DIAG_DIFF;
}

static double recon_grid_cost(const int32_t *par, int goal, int stride, int expand_jumps, int32_t *px, int32_t *py) {
    int plen = 1;
    int cur = goal;
    while (par[cur] >= 0) {
        int p = par[cur];
        if (!expand_jumps) {
            plen++;
        } else {
            int cy = cur / stride, cx = cur - cy * stride;
            int py0 = p / stride, px0 = p - py0 * stride;
            int dx = cx > px0 ? cx - px0 : px0 - cx;
            int dy = cy > py0 ? cy - py0 : py0 - cy;
            plen += dx > dy ? dx : dy;
        }
        cur = p;
    }
    int idx = plen - 1;
    cur = goal;
    while (par[cur] >= 0) {
        int cy = cur / stride, cx = cur - cy * stride;
        int p = par[cur];
        if (!expand_jumps) {
            px[idx] = cx - 1;
            py[idx] = cy - 1;
            idx--;
        } else {
            int py0 = p / stride, px0 = p - py0 * stride;
            int dx = px0 > cx ? 1 : (px0 < cx ? -1 : 0);
            int dy = py0 > cy ? 1 : (py0 < cy ? -1 : 0);
            int d = (cx > px0 ? cx - px0 : px0 - cx);
            int dy_abs = (cy > py0 ? cy - py0 : py0 - cy);
            if (dy_abs > d) d = dy_abs;
            int vx = cx - 1, vy = cy - 1;
            for (int k = 0; k < d; k++) {
                px[idx] = vx;
                py[idx] = vy;
                vx += dx;
                vy += dy;
                idx--;
            }
        }
        cur = p;
    }
    int sy = cur / stride, sx = cur - sy * stride;
    px[0] = sx - 1;
    py[0] = sy - 1;
    int64_t ncard = 0, ndiag = 0;
    for (int i = 1; i < plen; i++) {
        if (px[i] != px[i - 1] && py[i] != py[i - 1]) ndiag++;
        else ncard++;
    }
    return (double)ncard + (double)ndiag * sqrt(2.0);
}

static void run_grid_astar(const char *dir) {
    size_t blen = 0;
    uint8_t *raw = read_all(dir, "grid.bin", &blen);
    int w = (int)rd_u32(raw), h = (int)rd_u32(raw + 4), q = (int)rd_u32(raw + 8);
    int s = w + 2, pn = s * (h + 2);
    uint8_t *pad = (uint8_t *)malloc((size_t)pn);
    if (!pad) die("oom pad");
    memset(pad, 1, (size_t)pn);
    const uint8_t *cells = raw + 12;
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) pad[(y + 1) * s + (x + 1)] = cells[y * w + x] ? 1 : 0;
    }
    const uint8_t *qp = raw + 12 + (size_t)w * (size_t)h;
    int32_t *sxs = (int32_t *)malloc((size_t)q * 4);
    int32_t *sys = (int32_t *)malloc((size_t)q * 4);
    int32_t *gxs = (int32_t *)malloc((size_t)q * 4);
    int32_t *gys = (int32_t *)malloc((size_t)q * 4);
    double *costs = (double *)malloc((size_t)q * sizeof(double));
    uint8_t *found = (uint8_t *)calloc((size_t)q, 1);
    int64_t *gdist = (int64_t *)calloc((size_t)pn, sizeof(int64_t));
    int32_t *state = (int32_t *)calloc((size_t)pn, sizeof(int32_t));
    int32_t *par = (int32_t *)calloc((size_t)pn, sizeof(int32_t));
    int32_t *px = (int32_t *)malloc((size_t)pn * 4);
    int32_t *py = (int32_t *)malloc((size_t)pn * 4);
    if (!sxs || !sys || !gxs || !gys || !costs || !found || !gdist || !state || !par || !px || !py) die("oom grid");
    for (int i = 0; i < q; i++) {
        sxs[i] = (int32_t)rd_u32(qp + (size_t)i * 4);
        sys[i] = (int32_t)rd_u32(qp + (size_t)(q + i) * 4);
        gxs[i] = (int32_t)rd_u32(qp + (size_t)(2 * q + i) * 4);
        gys[i] = (int32_t)rd_u32(qp + (size_t)(3 * q + i) * 4);
    }
    Heap4 heap;
    heap_init(&heap, 4096);
    const int dxs[8] = {0, 0, -1, 1, -1, 1, -1, 1};
    const int dys[8] = {-1, 1, 0, 0, -1, -1, 1, 1};
    const int doff[8] = {-s, s, -1, 1, -s - 1, -s + 1, s - 1, s + 1};
    const int cmask_req[8] = {0, 0, 0, 0, 5, 9, 6, 10};

    uint64_t t0 = now_ns();
    int32_t stamp = 2;
    for (int qi = 0; qi < q; qi++, stamp += 2) {
        int sx = sxs[qi] + 1, sy = sys[qi] + 1, gx = gxs[qi] + 1, gy = gys[qi] + 1;
        int sp = sy * s + sx, gp = gy * s + gx;
        if (pad[sp] || pad[gp]) { found[qi] = 0; costs[qi] = 0.0; continue; }
        if (sp == gp) { found[qi] = 1; costs[qi] = 0.0; continue; }
        heap.sz = 0;
        gdist[sp] = 0;
        state[sp] = stamp;
        par[sp] = -1;
        heap_push(&heap, octile(sx, sy, gx, gy), sp);
        int ok = 0;
        while (heap.sz > 0) {
            int64_t fk;
            int32_t u;
            heap_pop(&heap, &fk, &u);
            if (state[u] == stamp + 1) continue;
            if (u == gp) { ok = 1; break; }
            state[u] = stamp + 1;
            int64_t gu = gdist[u];
            int uy = u / s, ux = u - uy * s;
            int cm = 0;
            for (int d = 0; d < 8; d++) {
                int nv = u + doff[d];
                int walk = (pad[nv] == 0);
                if (d < 4) {
                    if (!walk) continue;
                    cm |= (1 << d);
                } else {
                    if (!walk || (cm & cmask_req[d]) != cmask_req[d]) continue;
                }
                int32_t st = state[nv];
                int64_t ng = gu + (d < 4 ? CARD_COST : DIAG_COST);
                if (st == stamp + 1 || (st == stamp && ng >= gdist[nv])) continue;
                gdist[nv] = ng;
                state[nv] = stamp;
                par[nv] = u;
                heap_push(&heap, ng + octile(ux + dxs[d], uy + dys[d], gx, gy), nv);
            }
        }
        found[qi] = (uint8_t)ok;
        costs[qi] = ok ? recon_grid_cost(par, gp, s, 0, px, py) : 0.0;
    }
    uint64_t dt = now_ns() - t0;

    int64_t hval = 0;
    for (int i = 0; i < q; i++) {
        int64_t v = found[i] ? (1 + (int64_t)(costs[i] * 1000000.0 + 0.5)) : 0;
        hval = (hval * 131 + (v % HASH_MOD)) % HASH_MOD;
    }
    printf("%" PRId64 " %" PRIu64 "\n", hval, dt);
    heap_free(&heap);
    free(px); free(py); free(par); free(state); free(gdist);
    free(found); free(costs); free(gys); free(gxs); free(sys); free(sxs);
    free(pad); free(raw);
}

static inline int jps_jump_h(const uint8_t *pad, int p, int dx, int goal, int s) {
    while (pad[p] == 0) {
        if (p == goal) return p;
        if ((pad[p - dx - s] && !pad[p - s]) || (pad[p - dx + s] && !pad[p + s])) return p;
        p += dx;
    }
    return -1;
}

static inline int jps_jump_v(const uint8_t *pad, int p, int ds, int goal) {
    while (pad[p] == 0) {
        if (p == goal) return p;
        if ((pad[p - ds - 1] && !pad[p - 1]) || (pad[p - ds + 1] && !pad[p + 1])) return p;
        p += ds;
    }
    return -1;
}

static inline int jps_jump_d(const uint8_t *pad, int p, int dx, int ds, int goal, int s) {
    for (;;) {
        if (p == goal) return p;
        if (!pad[p + dx] && jps_jump_h(pad, p + dx, dx, goal, s) >= 0) return p;
        if (!pad[p + ds] && jps_jump_v(pad, p + ds, ds, goal) >= 0) return p;
        int np = p + dx + ds;
        if (!pad[np] && !pad[p + dx] && !pad[p + ds]) p = np;
        else return -1;
    }
}

static inline int jps_bit(int dx, int dy) {
    if (dx == 0) return dy < 0 ? 1 : 2;
    if (dy == 0) return dx < 0 ? 4 : 8;
    if (dy < 0) return dx < 0 ? 16 : 32;
    return dx < 0 ? 64 : 128;
}

static inline int jps_mask(const uint8_t *pad, int u, int ux, int uy, int par, int s) {
    if (par < 0) {
        int n = !pad[u - s], so = !pad[u + s], w = !pad[u - 1], e = !pad[u + 1];
        int m = (n ? 1 : 0) | (so ? 2 : 0) | (w ? 4 : 0) | (e ? 8 : 0);
        if (!pad[u - s - 1] && n && w) m |= 16;
        if (!pad[u - s + 1] && n && e) m |= 32;
        if (!pad[u + s - 1] && so && w) m |= 64;
        if (!pad[u + s + 1] && so && e) m |= 128;
        return m;
    }
    int py = par / s, px = par - py * s;
    int dx = ux > px ? 1 : (ux < px ? -1 : 0);
    int dy = uy > py ? 1 : (uy < py ? -1 : 0);
    if (dy == 0) {
        int fwd = !pad[u + dx];
        int m = fwd ? jps_bit(dx, 0) : 0;
        if (pad[u - dx - s] && !pad[u - s]) {
            m |= jps_bit(0, -1);
            if (fwd && !pad[u + dx - s]) m |= jps_bit(dx, -1);
        }
        if (pad[u - dx + s] && !pad[u + s]) {
            m |= jps_bit(0, 1);
            if (fwd && !pad[u + dx + s]) m |= jps_bit(dx, 1);
        }
        return m;
    }
    if (dx == 0) {
        int ds = dy * s;
        int fwd = !pad[u + ds];
        int m = fwd ? jps_bit(0, dy) : 0;
        if (pad[u - ds - 1] && !pad[u - 1]) {
            m |= jps_bit(-1, 0);
            if (fwd && !pad[u + ds - 1]) m |= jps_bit(-1, dy);
        }
        if (pad[u - ds + 1] && !pad[u + 1]) {
            m |= jps_bit(1, 0);
            if (fwd && !pad[u + ds + 1]) m |= jps_bit(1, dy);
        }
        return m;
    }
    int ds = dy * s;
    int hok = !pad[u + dx], vok = !pad[u + ds];
    int m = (hok ? jps_bit(dx, 0) : 0) | (vok ? jps_bit(0, dy) : 0);
    if (hok && vok && !pad[u + dx + ds]) m |= jps_bit(dx, dy);
    return m;
}

static void run_grid_jps(const char *dir) {
    size_t blen = 0;
    uint8_t *raw = read_all(dir, "grid.bin", &blen);
    int w = (int)rd_u32(raw), h = (int)rd_u32(raw + 4), q = (int)rd_u32(raw + 8);
    int s = w + 2, pn = s * (h + 2);
    uint8_t *pad = (uint8_t *)malloc((size_t)pn);
    if (!pad) die("oom pad");
    memset(pad, 1, (size_t)pn);
    const uint8_t *cells = raw + 12;
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) pad[(y + 1) * s + (x + 1)] = cells[y * w + x] ? 1 : 0;
    }
    const uint8_t *qp = raw + 12 + (size_t)w * (size_t)h;
    int32_t *sxs = (int32_t *)malloc((size_t)q * 4);
    int32_t *sys = (int32_t *)malloc((size_t)q * 4);
    int32_t *gxs = (int32_t *)malloc((size_t)q * 4);
    int32_t *gys = (int32_t *)malloc((size_t)q * 4);
    double *costs = (double *)malloc((size_t)q * sizeof(double));
    uint8_t *found = (uint8_t *)calloc((size_t)q, 1);
    int64_t *gdist = (int64_t *)calloc((size_t)pn, sizeof(int64_t));
    int32_t *state = (int32_t *)calloc((size_t)pn, sizeof(int32_t));
    int32_t *par = (int32_t *)calloc((size_t)pn, sizeof(int32_t));
    int32_t *px = (int32_t *)malloc((size_t)pn * 4);
    int32_t *py = (int32_t *)malloc((size_t)pn * 4);
    if (!sxs || !sys || !gxs || !gys || !costs || !found || !gdist || !state || !par || !px || !py) die("oom jps");
    for (int i = 0; i < q; i++) {
        sxs[i] = (int32_t)rd_u32(qp + (size_t)i * 4);
        sys[i] = (int32_t)rd_u32(qp + (size_t)(q + i) * 4);
        gxs[i] = (int32_t)rd_u32(qp + (size_t)(2 * q + i) * 4);
        gys[i] = (int32_t)rd_u32(qp + (size_t)(3 * q + i) * 4);
    }
    Heap4 heap;
    heap_init(&heap, 1024);
    const int dxs[8] = {0, 0, -1, 1, -1, 1, -1, 1};
    const int dys[8] = {-1, 1, 0, 0, -1, -1, 1, 1};

    uint64_t t0 = now_ns();
    int32_t stamp = 2;
    for (int qi = 0; qi < q; qi++, stamp += 2) {
        int sx = sxs[qi] + 1, sy = sys[qi] + 1, gx = gxs[qi] + 1, gy = gys[qi] + 1;
        int sp = sy * s + sx, gp = gy * s + gx;
        if (pad[sp] || pad[gp]) { found[qi] = 0; costs[qi] = 0.0; continue; }
        if (sp == gp) { found[qi] = 1; costs[qi] = 0.0; continue; }
        heap.sz = 0;
        gdist[sp] = 0;
        state[sp] = stamp;
        par[sp] = -1;
        heap_push(&heap, octile(sx, sy, gx, gy), sp);
        int ok = 0;
        while (heap.sz > 0) {
            int64_t fk;
            int32_t u;
            heap_pop(&heap, &fk, &u);
            if (state[u] == stamp + 1) continue;
            if (u == gp) { ok = 1; break; }
            state[u] = stamp + 1;
            int64_t gu = gdist[u];
            int uy = u / s, ux = u - uy * s;
            int dm = jps_mask(pad, u, ux, uy, par[u], s);
            for (int d = 0; d < 8; d++) {
                if ((dm & (1 << d)) == 0) continue;
                int dx = dxs[d], dy = dys[d];
                int jp = (dy == 0) ? jps_jump_h(pad, u + dx, dx, gp, s)
                       : (dx == 0) ? jps_jump_v(pad, u + dy * s, dy * s, gp)
                                   : jps_jump_d(pad, u + dx + dy * s, dx, dy * s, gp, s);
                if (jp < 0) continue;
                int jy = jp / s, jx = jp - jy * s;
                int adx = jx > ux ? jx - ux : ux - jx;
                int ady = jy > uy ? jy - uy : uy - jy;
                int64_t ng = gu + ((adx == 0 || ady == 0) ? (int64_t)(adx + ady) * CARD_COST
                                                          : (int64_t)adx * DIAG_COST);
                int32_t st = state[jp];
                if (st == stamp + 1 || (st == stamp && ng >= gdist[jp])) continue;
                gdist[jp] = ng;
                state[jp] = stamp;
                par[jp] = u;
                heap_push(&heap, ng + octile(jx, jy, gx, gy), jp);
            }
        }
        found[qi] = (uint8_t)ok;
        costs[qi] = ok ? recon_grid_cost(par, gp, s, 1, px, py) : 0.0;
    }
    uint64_t dt = now_ns() - t0;

    int64_t hval = 0;
    for (int i = 0; i < q; i++) {
        int64_t v = found[i] ? (1 + (int64_t)(costs[i] * 1000000.0 + 0.5)) : 0;
        hval = (hval * 131 + (v % HASH_MOD)) % HASH_MOD;
    }
    printf("%" PRId64 " %" PRIu64 "\n", hval, dt);
    heap_free(&heap);
    free(px); free(py); free(par); free(state); free(gdist);
    free(found); free(costs); free(gys); free(gxs); free(sys); free(sxs);
    free(pad); free(raw);
}

static void run_road_bidir(const char *dir) {
    size_t blen = 0;
    uint8_t *raw = read_all(dir, "road.bin", &blen);
    int n = (int)rd_u32(raw), m = (int)rd_u32(raw + 4), qb = (int)rd_u32(raw + 8), qc = (int)rd_u32(raw + 12);
    const uint8_t *p_u = raw + 16;
    const uint8_t *p_v = p_u + (size_t)m * 4;
    const uint8_t *p_w = p_v + (size_t)m * 4;
    const uint8_t *p_s = p_w + (size_t)m * 4;
    const uint8_t *p_t = p_s + (size_t)qc * 4;

    int32_t *foff = (int32_t *)calloc((size_t)(n + 1), 4);
    int32_t *roff = (int32_t *)calloc((size_t)(n + 1), 4);
    int32_t *fto = (int32_t *)malloc((size_t)m * 4);
    int64_t *fw = (int64_t *)malloc((size_t)m * 8);
    int32_t *rto = (int32_t *)malloc((size_t)m * 4);
    int64_t *rw = (int64_t *)malloc((size_t)m * 8);
    int32_t *cur = (int32_t *)malloc((size_t)(n + 1) * 4);
    if (!foff || !roff || !fto || !fw || !rto || !rw || !cur) die("oom csr");
    for (int i = 0; i < m; i++) {
        foff[rd_u32(p_u + (size_t)i * 4) + 1]++;
        roff[rd_u32(p_v + (size_t)i * 4) + 1]++;
    }
    for (int i = 0; i < n; i++) { foff[i + 1] += foff[i]; roff[i + 1] += roff[i]; }
    memcpy(cur, foff, (size_t)(n + 1) * 4);
    for (int i = 0; i < m; i++) {
        int u = (int)rd_u32(p_u + (size_t)i * 4), v = (int)rd_u32(p_v + (size_t)i * 4);
        int pos = cur[u]++;
        fto[pos] = v;
        fw[pos] = (int64_t)rd_u32(p_w + (size_t)i * 4);
    }
    memcpy(cur, roff, (size_t)(n + 1) * 4);
    for (int i = 0; i < m; i++) {
        int u = (int)rd_u32(p_u + (size_t)i * 4), v = (int)rd_u32(p_v + (size_t)i * 4);
        int pos = cur[v]++;
        rto[pos] = u;
        rw[pos] = (int64_t)rd_u32(p_w + (size_t)i * 4);
    }
    free(cur);

    int32_t *srcs = (int32_t *)malloc((size_t)qb * 4);
    int32_t *dsts = (int32_t *)malloc((size_t)qb * 4);
    int64_t *ans = (int64_t *)malloc((size_t)qb * 8);
    int64_t *df = (int64_t *)calloc((size_t)n, 8);
    int64_t *db = (int64_t *)calloc((size_t)n, 8);
    int32_t *stf = (int32_t *)calloc((size_t)n, 4);
    int32_t *stb = (int32_t *)calloc((size_t)n, 4);
    int32_t *parf = (int32_t *)calloc((size_t)n, 4);
    int32_t *parb = (int32_t *)calloc((size_t)n, 4);
    int32_t *pbuf = (int32_t *)malloc((size_t)n * 4);
    if (!srcs || !dsts || !ans || !df || !db || !stf || !stb || !parf || !parb || !pbuf) die("oom bidir");
    for (int i = 0; i < qb; i++) {
        srcs[i] = (int32_t)rd_u32(p_s + (size_t)i * 4);
        dsts[i] = (int32_t)rd_u32(p_t + (size_t)i * 4);
    }
    Heap4 hf, hb;
    heap_init(&hf, 4096);
    heap_init(&hb, 4096);

    uint64_t t0 = now_ns();
    int32_t stamp = 2;
    volatile int64_t path_sink = 0;
    for (int qi = 0; qi < qb; qi++, stamp += 2) {
        int s = srcs[qi], t = dsts[qi];
        if (s == t) { ans[qi] = 0; continue; }
        hf.sz = 0; hb.sz = 0;
        df[s] = 0; stf[s] = stamp; parf[s] = -1;
        db[t] = 0; stb[t] = stamp; parb[t] = -1;
        heap_push(&hf, 0, s);
        heap_push(&hb, 0, t);
        int64_t mu = INF64;
        int meet_u = -1, meet_v = -1;
        for (;;) {
            while (hf.sz > 0 && stf[hf.v[0]] == stamp + 1) { int64_t dk; int32_t dv; heap_pop(&hf, &dk, &dv); }
            while (hb.sz > 0 && stb[hb.v[0]] == stamp + 1) { int64_t dk; int32_t dv; heap_pop(&hb, &dk, &dv); }
            if (hf.sz == 0 || hb.sz == 0 || hf.k[0] + hb.k[0] >= mu) break;
            if (hf.k[0] <= hb.k[0]) {
                int64_t du; int32_t u;
                heap_pop(&hf, &du, &u);
                stf[u] = stamp + 1;
                if (stb[u] == stamp + 1 && du + db[u] < mu) { mu = du + db[u]; meet_u = u; meet_v = u; }
                for (int ei = foff[u], hi = foff[u + 1]; ei < hi; ei++) {
                    int v = fto[ei];
                    int64_t nd = du + fw[ei];
                    if (stb[v] == stamp + 1 && nd + db[v] < mu) { mu = nd + db[v]; meet_u = u; meet_v = v; }
                    if (stf[v] == stamp + 1 || (stf[v] == stamp && nd >= df[v])) continue;
                    df[v] = nd; stf[v] = stamp; parf[v] = u;
                    heap_push(&hf, nd, v);
                }
            } else {
                int64_t dv; int32_t v;
                heap_pop(&hb, &dv, &v);
                stb[v] = stamp + 1;
                if (stf[v] == stamp + 1 && df[v] + dv < mu) { mu = df[v] + dv; meet_u = v; meet_v = v; }
                for (int ei = roff[v], hi = roff[v + 1]; ei < hi; ei++) {
                    int u = rto[ei];
                    int64_t nd = dv + rw[ei];
                    if (stf[u] == stamp + 1 && df[u] + nd < mu) { mu = df[u] + nd; meet_u = u; meet_v = v; }
                    if (stb[u] == stamp + 1 || (stb[u] == stamp && nd >= db[u])) continue;
                    db[u] = nd; stb[u] = stamp; parb[u] = v;
                    heap_push(&hb, nd, u);
                }
            }
        }
        if (meet_u >= 0) {
            int flen = 0;
            for (int x = meet_u; x >= 0; x = parf[x]) pbuf[flen++] = x;
            for (int l = 0, r = flen - 1; l < r; l++, r--) { int32_t tmp = pbuf[l]; pbuf[l] = pbuf[r]; pbuf[r] = tmp; }
            for (int x = (meet_u == meet_v ? parb[meet_v] : meet_v); x >= 0; x = parb[x]) pbuf[flen++] = x;
            path_sink += flen;
            ans[qi] = mu;
        } else {
            ans[qi] = -1;
        }
    }
    uint64_t dt = now_ns() - t0;
    (void)path_sink;

    int64_t hval = 0;
    for (int i = 0; i < qb; i++) {
        int64_t v = ans[i] >= 0 ? (ans[i] + 1) : 0;
        hval = (hval * 131 + (v % HASH_MOD)) % HASH_MOD;
    }
    printf("%" PRId64 " %" PRIu64 "\n", hval, dt);
    heap_free(&hf); heap_free(&hb);
    free(pbuf); free(parb); free(parf); free(stb); free(stf); free(db); free(df);
    free(ans); free(dsts); free(srcs);
    free(rw); free(rto); free(fw); free(fto); free(roff); free(foff); free(raw);
}

static inline int csr_find(const int32_t *to, int lo, int hi, int target) {
    while (lo < hi) {
        int mid = (lo + hi) >> 1;
        int tv = to[mid];
        if (tv == target) return mid;
        if (tv < target) lo = mid + 1;
        else hi = mid;
    }
    return -1;
}

static void run_road_ch(const char *dir) {
    size_t rlen = 0, clen = 0;
    uint8_t *rraw = read_all(dir, "road.bin", &rlen);
    uint8_t *craw = read_all(dir, "ch.bin", &clen);
    int m_orig = (int)rd_u32(rraw + 4), qc = (int)rd_u32(rraw + 12);
    const uint8_t *p_s = rraw + 16 + (size_t)m_orig * 12;
    const uint8_t *p_t = p_s + (size_t)qc * 4;
    int32_t *srcs = (int32_t *)malloc((size_t)qc * 4);
    int32_t *dsts = (int32_t *)malloc((size_t)qc * 4);
    if (!srcs || !dsts) die("oom ch q");
    for (int i = 0; i < qc; i++) {
        srcs[i] = (int32_t)rd_u32(p_s + (size_t)i * 4);
        dsts[i] = (int32_t)rd_u32(p_t + (size_t)i * 4);
    }
    free(rraw);

    int n = (int)rd_u32(craw), fm = (int)rd_u32(craw + 4), rm = (int)rd_u32(craw + 8);
    const uint8_t *p = craw + 12;
    int32_t *foff = (int32_t *)malloc((size_t)(n + 1) * 4);
    int32_t *fto = (int32_t *)malloc((size_t)fm * 4);
    int64_t *fw = (int64_t *)malloc((size_t)fm * 8);
    int32_t *fmid = (int32_t *)malloc((size_t)fm * 4);
    int32_t *roff = (int32_t *)malloc((size_t)(n + 1) * 4);
    int32_t *rto = (int32_t *)malloc((size_t)rm * 4);
    int64_t *rw = (int64_t *)malloc((size_t)rm * 8);
    int32_t *rmid = (int32_t *)malloc((size_t)rm * 4);
    if (!foff || !fto || !fw || !fmid || !roff || !rto || !rw || !rmid) die("oom ch csr");
    for (int i = 0; i <= n; i++, p += 4) foff[i] = (int32_t)rd_u32(p);
    for (int i = 0; i < fm; i++, p += 4) fto[i] = (int32_t)rd_u32(p);
    for (int i = 0; i < fm; i++, p += 4) fw[i] = (int64_t)rd_u32(p);
    for (int i = 0; i < fm; i++, p += 4) fmid[i] = rd_i32(p);
    for (int i = 0; i <= n; i++, p += 4) roff[i] = (int32_t)rd_u32(p);
    for (int i = 0; i < rm; i++, p += 4) rto[i] = (int32_t)rd_u32(p);
    for (int i = 0; i < rm; i++, p += 4) rw[i] = (int64_t)rd_u32(p);
    for (int i = 0; i < rm; i++, p += 4) rmid[i] = rd_i32(p);
    free(craw);

    int64_t *ans = (int64_t *)malloc((size_t)qc * 8);
    int64_t *df = (int64_t *)calloc((size_t)n, 8);
    int64_t *db = (int64_t *)calloc((size_t)n, 8);
    int32_t *stf = (int32_t *)calloc((size_t)n, 4);
    int32_t *stb = (int32_t *)calloc((size_t)n, 4);
    int32_t *parf = (int32_t *)calloc((size_t)n, 4);
    int32_t *parb = (int32_t *)calloc((size_t)n, 4);
    int32_t *edf = (int32_t *)calloc((size_t)n, 4);
    int32_t *edb = (int32_t *)calloc((size_t)n, 4);
    int32_t *sa = (int32_t *)malloc((size_t)(n + 16) * 4);
    int32_t *sb = (int32_t *)malloc((size_t)(n + 16) * 4);
    int32_t *se = (int32_t *)malloc((size_t)(n + 16) * 4);
    int32_t *ta = (int32_t *)malloc((size_t)(n + 16) * 4);
    int32_t *tb = (int32_t *)malloc((size_t)(n + 16) * 4);
    int32_t *te = (int32_t *)malloc((size_t)(n + 16) * 4);
    int32_t *pbuf = (int32_t *)malloc((size_t)(n + 16) * 4);
    if (!ans || !df || !db || !stf || !stb || !parf || !parb || !edf || !edb ||
        !sa || !sb || !se || !ta || !tb || !te || !pbuf) die("oom ch ws");
    Heap4 hf, hb;
    heap_init(&hf, 1024);
    heap_init(&hb, 1024);

    uint64_t t0 = now_ns();
    int32_t stamp = 2;
    volatile int64_t path_sink = 0;
    for (int qi = 0; qi < qc; qi++, stamp += 2) {
        int s = srcs[qi], t = dsts[qi];
        if (s == t) { ans[qi] = 0; continue; }
        hf.sz = 0; hb.sz = 0;
        df[s] = 0; stf[s] = stamp; parf[s] = -1; edf[s] = -1;
        db[t] = 0; stb[t] = stamp; parb[t] = -1; edb[t] = -1;
        heap_push(&hf, 0, s);
        heap_push(&hb, 0, t);
        int64_t mu = INF64;
        int meet = -1;
        int turn = 1;
        for (;;) {
            int fok = (hf.sz > 0 && hf.k[0] < mu);
            int bok = (hb.sz > 0 && hb.k[0] < mu);
            if (!fok && !bok) break;
            if (fok && (!bok || turn)) {
                int64_t dk; int32_t u;
                heap_pop(&hf, &dk, &u);
                turn = 0;
                if (stf[u] == stamp + 1) continue;
                stf[u] = stamp + 1;
                int64_t du = df[u];
                if (stb[u] >= stamp && du + db[u] < mu) { mu = du + db[u]; meet = u; }
                int stalled = 0;
                for (int ei = roff[u], hi = roff[u + 1]; ei < hi; ei++) {
                    int x = rto[ei];
                    if (stf[x] >= stamp && df[x] + rw[ei] < du) { stalled = 1; break; }
                }
                if (stalled) continue;
                for (int ei = foff[u], hi = foff[u + 1]; ei < hi; ei++) {
                    int v = fto[ei];
                    int64_t nd = du + fw[ei];
                    if (nd >= mu || stf[v] == stamp + 1 || (stf[v] == stamp && nd >= df[v])) continue;
                    df[v] = nd; stf[v] = stamp; parf[v] = u; edf[v] = ei;
                    heap_push(&hf, nd, v);
                }
            } else {
                int64_t dk; int32_t v;
                heap_pop(&hb, &dk, &v);
                turn = 1;
                if (stb[v] == stamp + 1) continue;
                stb[v] = stamp + 1;
                int64_t dv = db[v];
                if (stf[v] >= stamp && df[v] + dv < mu) { mu = df[v] + dv; meet = v; }
                int stalled = 0;
                for (int ei = foff[v], hi = foff[v + 1]; ei < hi; ei++) {
                    int y = fto[ei];
                    if (stb[y] >= stamp && db[y] + fw[ei] < dv) { stalled = 1; break; }
                }
                if (stalled) continue;
                for (int ei = roff[v], hi = roff[v + 1]; ei < hi; ei++) {
                    int u = rto[ei];
                    int64_t nd = dv + rw[ei];
                    if (nd >= mu || stb[u] == stamp + 1 || (stb[u] == stamp && nd >= db[u])) continue;
                    db[u] = nd; stb[u] = stamp; parb[u] = v; edb[u] = ei;
                    heap_push(&hb, nd, u);
                }
            }
        }
        if (meet >= 0) {
            int tc = 0;
            for (int c = meet; parb[c] >= 0; c = parb[c]) {
                ta[tc] = c; tb[tc] = parb[c]; te[tc] = (edb[c] << 1) | 1; tc++;
            }
            int sp = 0;
            for (int i = tc - 1; i >= 0; i--) { sa[sp] = ta[i]; sb[sp] = tb[i]; se[sp] = te[i]; sp++; }
            for (int c = meet; parf[c] >= 0; c = parf[c]) {
                sa[sp] = parf[c]; sb[sp] = c; se[sp] = (edf[c] << 1); sp++;
            }
            int olen = 0;
            pbuf[olen++] = s;
            while (sp > 0 && olen < n + 1) {
                sp--;
                int a = sa[sp], b = sb[sp], er = se[sp];
                int eid = er >> 1, is_rev = er & 1;
                int mid = is_rev ? rmid[eid] : fmid[eid];
                if (mid < 0) {
                    pbuf[olen++] = b;
                } else {
                    int e1 = csr_find(rto, roff[mid], roff[mid + 1], a);
                    int e2 = csr_find(fto, foff[mid], foff[mid + 1], b);
                    if (e1 < 0 || e2 < 0) break;
                    sa[sp] = mid; sb[sp] = b; se[sp] = (e2 << 1); sp++;
                    sa[sp] = a; sb[sp] = mid; se[sp] = (e1 << 1) | 1; sp++;
                }
            }
            path_sink += olen;
            ans[qi] = mu;
        } else {
            ans[qi] = -1;
        }
    }
    uint64_t dt = now_ns() - t0;
    (void)path_sink;

    int64_t hval = 0;
    for (int i = 0; i < qc; i++) {
        int64_t v = ans[i] >= 0 ? (ans[i] + 1) : 0;
        hval = (hval * 131 + (v % HASH_MOD)) % HASH_MOD;
    }
    printf("%" PRId64 " %" PRIu64 "\n", hval, dt);
    heap_free(&hf); heap_free(&hb);
    free(pbuf); free(te); free(tb); free(ta); free(se); free(sb); free(sa);
    free(edb); free(edf); free(parb); free(parf); free(stb); free(stf); free(db); free(df);
    free(ans); free(rmid); free(rw); free(rto); free(roff); free(fmid); free(fw); free(fto); free(foff);
    free(dsts); free(srcs);
}

int main(int argc, char **argv) {
    if (argc < 3) die("usage: baseline <grid_astar|grid_jps|road_bidir|road_ch> <dir>");
    if (strcmp(argv[1], "grid_astar") == 0) run_grid_astar(argv[2]);
    else if (strcmp(argv[1], "grid_jps") == 0) run_grid_jps(argv[2]);
    else if (strcmp(argv[1], "road_bidir") == 0) run_road_bidir(argv[2]);
    else if (strcmp(argv[1], "road_ch") == 0) run_road_ch(argv[2]);
    else die("unknown workload");
    return 0;
}
