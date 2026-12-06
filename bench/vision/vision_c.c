/* bench/vision/vision_c.c -- C11 -O3 -march=native reference arm for 2048x2048 CV benchmark.
 * Implements the exact same algorithms (Separable Gaussian sigma=3.0, Canny sigma=1.4 low=35 high=95,
 * Lanczos-3 2048->1024, Otsu + 8-conn Union-Find CC + Harris corners) cleanly under ASan+UBSan+LSan. */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define W 2048
#define H 2048
#define NPIX (W * H)
#define PI_VAL 3.141592653589793

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e3 + (double)ts.tv_nsec * 1e-6;
}

static inline int clamp_i(int x, int lo, int hi) {
  return x < lo ? lo : (x > hi ? hi : x);
}

static inline uint8_t round_u8(double x) {
  if (!(x == x) || x <= 0.0) return 0;
  if (x >= 255.0) return 255;
  int v = (int)(x + 0.5);
  return (uint8_t)(v < 0 ? 0 : (v > 255 ? 255 : v));
}

static uint32_t fnv32_u8(const uint8_t *buf, size_t n) {
  uint32_t h = 2166136261u;
  for (size_t i = 0; i < n; i++) {
    h ^= (uint32_t)buf[i];
    h *= 16777619u;
  }
  return h;
}

static uint32_t fnv32_i32(const int32_t *buf, size_t n) {
  uint32_t h = 2166136261u;
  for (size_t i = 0; i < n; i++) {
    h ^= (uint32_t)buf[i];
    h *= 16777619u;
  }
  return h;
}

static uint8_t *make_bench_img(void) {
  uint8_t *src = (uint8_t *)malloc((size_t)NPIX);
  if (!src) abort();
  int64_t st = 20261206;
  for (int y = 0; y < H; y++) {
    int ym = y & 255;
    for (int x = 0; x < W; x++) {
      st = (st * 1103515245LL + 12345LL) & 2147483647LL;
      int noise = (int)((st >> 16) % 13) - 6;
      int xm = x & 255;
      int base;
      if (xm >= 40 && xm < 140 && ym >= 40 && ym < 140) base = 220;
      else if (xm >= 160 && xm < 220 && ym >= 160 && ym < 220) base = 25;
      else base = 60 + (((x + y) * 110) >> 12);
      int raw = base + noise;
      src[(size_t)y * W + (size_t)x] = (uint8_t)clamp_i(raw, 0, 255);
    }
  }
  return src;
}

static void build_gauss_half(double sigma, double *kh, int *out_r) {
  int r = (int)ceil(3.0 * sigma);
  if (r < 1) r = 1;
  double inv2s2 = -0.5 / (sigma * sigma);
  double sum = 1.0;
  kh[0] = 1.0;
  for (int j = 1; j <= r; j++) {
    double w = exp((double)(j * j) * inv2s2);
    kh[j] = w;
    sum += 2.0 * w;
  }
  double inv = 1.0 / sum;
  for (int j = 0; j <= r; j++) kh[j] *= inv;
  *out_r = r;
}

static void gauss_blur_f64_from_u8(const uint8_t *src, double *tmp, double *dst, int w, int h, double sigma) {
  double kh[64];
  int r = 0;
  build_gauss_half(sigma, kh, &r);
  double k0 = kh[0];
  for (int y = 0; y < h; y++) {
    const uint8_t *sr = src + (size_t)y * (size_t)w;
    double *tr = tmp + (size_t)y * (size_t)w;
    for (int x = 0; x < w; x++) {
      double acc = (double)sr[x] * k0;
      for (int j = 1; j <= r; j++) {
        int xm = x - j < 0 ? 0 : x - j;
        int xp = x + j >= w ? w - 1 : x + j;
        acc += kh[j] * (double)sr[xm];
        acc += kh[j] * (double)sr[xp];
      }
      tr[x] = acc;
    }
  }
  for (int y = 0; y < h; y++) {
    double *dr = dst + (size_t)y * (size_t)w;
    const double *r0 = tmp + (size_t)y * (size_t)w;
    for (int x = 0; x < w; x++) dr[x] = r0[x] * k0;
    for (int j = 1; j <= r; j++) {
      int ym = y - j < 0 ? 0 : y - j;
      int yp = y + j >= h ? h - 1 : y + j;
      const double *rm = tmp + (size_t)ym * (size_t)w;
      const double *rp = tmp + (size_t)yp * (size_t)w;
      double kj = kh[j];
      for (int x = 0; x < w; x++) {
        dr[x] += kj * rm[x];
        dr[x] += kj * rp[x];
      }
    }
  }
}

static void gauss_blur_f64_buf(const double *src, double *tmp, double *dst, int w, int h, double sigma) {
  double kh[64];
  int r = 0;
  build_gauss_half(sigma, kh, &r);
  double k0 = kh[0];
  for (int y = 0; y < h; y++) {
    const double *sr = src + (size_t)y * (size_t)w;
    double *tr = tmp + (size_t)y * (size_t)w;
    for (int x = 0; x < w; x++) {
      double acc = sr[x] * k0;
      for (int j = 1; j <= r; j++) {
        int xm = x - j < 0 ? 0 : x - j;
        int xp = x + j >= w ? w - 1 : x + j;
        acc += kh[j] * sr[xm];
        acc += kh[j] * sr[xp];
      }
      tr[x] = acc;
    }
  }
  for (int y = 0; y < h; y++) {
    double *dr = dst + (size_t)y * (size_t)w;
    const double *r0 = tmp + (size_t)y * (size_t)w;
    for (int x = 0; x < w; x++) dr[x] = r0[x] * k0;
    for (int j = 1; j <= r; j++) {
      int ym = y - j < 0 ? 0 : y - j;
      int yp = y + j >= h ? h - 1 : y + j;
      const double *rm = tmp + (size_t)ym * (size_t)w;
      const double *rp = tmp + (size_t)yp * (size_t)w;
      double kj = kh[j];
      for (int x = 0; x < w; x++) {
        dr[x] += kj * rm[x];
        dr[x] += kj * rp[x];
      }
    }
  }
}

static void run_gauss(const uint8_t *src, uint8_t *dst) {
  double *tmp = (double *)malloc((size_t)NPIX * sizeof(double));
  double *out = (double *)malloc((size_t)NPIX * sizeof(double));
  if (!tmp || !out) abort();
  gauss_blur_f64_from_u8(src, tmp, out, W, H, 3.0);
  for (int i = 0; i < NPIX; i++) dst[i] = round_u8(out[i]);
  free(tmp);
  free(out);
}

static void run_canny(const uint8_t *src, uint8_t *edges) {
  double *tmp = (double *)malloc((size_t)NPIX * sizeof(double));
  double *blur = (double *)malloc((size_t)NPIX * sizeof(double));
  double *m2 = (double *)calloc((size_t)NPIX, sizeof(double));
  uint8_t *dir = (uint8_t *)calloc((size_t)NPIX, 1);
  int32_t *stk = (int32_t *)malloc((size_t)NPIX * sizeof(int32_t));
  if (!tmp || !blur || !m2 || !dir || !stk) abort();
  gauss_blur_f64_from_u8(src, tmp, blur, W, H, 1.4);
  for (int y = 1; y < H - 1; y++) {
    const double *r0 = blur + (size_t)(y - 1) * W;
    const double *r1 = blur + (size_t)y * W;
    const double *r2 = blur + (size_t)(y + 1) * W;
    double *mr = m2 + (size_t)y * W;
    uint8_t *dr = dir + (size_t)y * W;
    for (int x = 1; x < W - 1; x++) {
      double gx = (r0[x + 1] - r0[x - 1]) + (r2[x + 1] - r2[x - 1]) + 2.0 * (r1[x + 1] - r1[x - 1]);
      double gy = (r2[x - 1] - r0[x - 1]) + (r2[x + 1] - r0[x + 1]) + 2.0 * (r2[x] - r0[x]);
      mr[x] = gx * gx + gy * gy;
      double ax = fabs(gx), ay = fabs(gy);
      uint8_t d;
      if (ay <= 0.41421356237309505 * ax) d = 0;
      else if (ay >= 2.414213562373095 * ax) d = 2;
      else if (gx * gy > 0.0) d = 1;
      else d = 3;
      dr[x] = d;
    }
  }
  memset(edges, 0, (size_t)NPIX);
  double low2 = 35.0 * 35.0, high2 = 95.0 * 95.0;
  int sp = 0;
  for (int y = 1; y < H - 1; y++) {
    for (int x = 1; x < W - 1; x++) {
      int c = y * W + x;
      double v = m2[c];
      if (v < low2) continue;
      uint8_t d = dir[c];
      double n1, n2;
      if (d == 0) { n1 = m2[c - 1]; n2 = m2[c + 1]; }
      else if (d == 1) { n1 = m2[c - W - 1]; n2 = m2[c + W + 1]; }
      else if (d == 2) { n1 = m2[c - W]; n2 = m2[c + W]; }
      else { n1 = m2[c - W + 1]; n2 = m2[c + W - 1]; }
      if (v >= n1 && v >= n2) {
        if (v >= high2) { edges[c] = 255; stk[sp++] = c; }
        else edges[c] = 128;
      }
    }
  }
  const int offs[8] = {-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1};
  while (sp > 0) {
    int idx = stk[--sp];
    int y = idx / W, x = idx - y * W;
    if (x <= 0 || x >= W - 1 || y <= 0 || y >= H - 1) continue;
    for (int k = 0; k < 8; k++) {
      int nb = idx + offs[k];
      if (edges[nb] == 128) { edges[nb] = 255; stk[sp++] = nb; }
    }
  }
  for (int i = 0; i < NPIX; i++) if (edges[i] == 128) edges[i] = 0;
  free(tmp); free(blur); free(m2); free(dir); free(stk);
}

static double sinc_pi(double x) {
  double ax = fabs(x);
  if (ax < 1e-12) return 1.0;
  double px = PI_VAL * ax;
  return sin(px) / px;
}

static double lanczos3(double x) {
  double ax = fabs(x);
  return ax < 3.0 ? sinc_pi(ax) * sinc_pi(ax * (1.0 / 3.0)) : 0.0;
}

static void run_lanczos(const uint8_t *src, uint8_t *dst) {
  int dw = 1024, dh = 1024;
  double ratio = 2.0, support = 6.0, inv_scale = 0.5;
  int max_taps = 15;
  int *lefts = (int *)malloc((size_t)dw * sizeof(int));
  int *counts = (int *)malloc((size_t)dw * sizeof(int));
  double *weights = (double *)calloc((size_t)dw * (size_t)max_taps, sizeof(double));
  double *tmp = (double *)malloc((size_t)H * (size_t)dw * sizeof(double));
  if (!lefts || !counts || !weights || !tmp) abort();
  for (int i = 0; i < dw; i++) {
    double center = ((double)i + 0.5) * ratio - 0.5;
    int left = clamp_i((int)floor(center - support), 0, W - 1);
    int right = clamp_i((int)ceil(center + support), 0, W - 1);
    int cnt = right - left + 1;
    if (cnt > max_taps) cnt = max_taps;
    lefts[i] = left;
    counts[i] = cnt;
    double sum = 0.0;
    for (int k = 0; k < cnt; k++) {
      double wt = lanczos3(((double)(left + k) - center) * inv_scale);
      weights[(size_t)i * (size_t)max_taps + (size_t)k] = wt;
      sum += wt;
    }
    double inv = 1.0 / sum;
    for (int k = 0; k < cnt; k++) weights[(size_t)i * (size_t)max_taps + (size_t)k] *= inv;
  }
  for (int y = 0; y < H; y++) {
    const uint8_t *sr = src + (size_t)y * W;
    double *tr = tmp + (size_t)y * (size_t)dw;
    for (int x = 0; x < dw; x++) {
      int l = lefts[x], cnt = counts[x];
      const double *wt = weights + (size_t)x * (size_t)max_taps;
      double acc = 0.0;
      for (int k = 0; k < cnt; k++) acc += wt[k] * (double)sr[l + k];
      tr[x] = acc;
    }
  }
  double *row = (double *)malloc((size_t)dw * sizeof(double));
  if (!row) abort();
  for (int y = 0; y < dh; y++) {
    int l = lefts[y], cnt = counts[y];
    const double *wt = weights + (size_t)y * (size_t)max_taps;
    memset(row, 0, (size_t)dw * sizeof(double));
    for (int k = 0; k < cnt; k++) {
      const double *tr = tmp + (size_t)(l + k) * (size_t)dw;
      double wv = wt[k];
      for (int x = 0; x < dw; x++) row[x] += wv * tr[x];
    }
    uint8_t *dr = dst + (size_t)y * (size_t)dw;
    for (int x = 0; x < dw; x++) dr[x] = round_u8(row[x]);
  }
  free(row); free(tmp); free(weights); free(counts); free(lefts);
}

typedef struct { int x, y; double r; } Corner;

static int cmp_corner(const void *pa, const void *pb) {
  const Corner *a = (const Corner *)pa, *b = (const Corner *)pb;
  if (a->r > b->r) return -1;
  if (a->r < b->r) return 1;
  if (a->y != b->y) return a->y < b->y ? -1 : 1;
  return a->x < b->x ? -1 : (a->x > b->x ? 1 : 0);
}

static void uf_union(int32_t *parent, int a, int b) {
  while (a != b) {
    int pa = parent[a], pb = parent[b];
    if (pa == a && pb == b) {
      if (a < b) parent[b] = a; else parent[a] = b;
      return;
    }
    if (pa != a) { int gpa = parent[pa]; parent[a] = gpa; a = gpa; }
    else { int gpb = parent[pb]; parent[b] = gpb; b = gpb; }
  }
}

static void run_cc_harris(const uint8_t *src, int *out_cc, int *out_nc, uint32_t *out_hash) {
  int64_t hist[256] = {0};
  for (int i = 0; i < NPIX; i++) hist[src[i]]++;
  double sum_all = 0.0;
  for (int b = 0; b < 256; b++) sum_all += (double)b * (double)hist[b];
  double w0 = 0.0, sum0 = 0.0, best_var = -1.0;
  int otsu = 0;
  for (int t = 0; t < 256; t++) {
    w0 += (double)hist[t];
    sum0 += (double)t * (double)hist[t];
    double w1 = (double)NPIX - w0;
    if (w0 > 0.0 && w1 > 0.0) {
      double diff = sum0 / w0 - (sum_all - sum0) / w1;
      double vb = w0 * w1 * diff * diff;
      if (vb > best_var) { best_var = vb; otsu = t; }
    }
  }
  int32_t *labels = (int32_t *)calloc((size_t)NPIX, sizeof(int32_t));
  int32_t *parent = (int32_t *)calloc((size_t)(NPIX / 2 + 16), sizeof(int32_t));
  if (!labels || !parent) abort();
  int next_id = 1;
  for (int y = 0; y < H; y++) {
    for (int x = 0; x < W; x++) {
      int idx = y * W + x;
      if (src[idx] <= otsu) continue;
      int ll = x > 0 ? labels[idx - 1] : 0;
      int lu = y > 0 ? labels[idx - W] : 0;
      int lul = (y > 0 && x > 0) ? labels[idx - W - 1] : 0;
      int lur = (y > 0 && x + 1 < W) ? labels[idx - W + 1] : 0;
      int base = ll ? ll : (lu ? lu : (lul ? lul : lur));
      if (!base) {
        labels[idx] = next_id;
        parent[next_id] = next_id;
        next_id++;
      } else {
        if (lu && lu != base) uf_union(parent, base, lu);
        if (lul && lul != base) uf_union(parent, base, lul);
        if (lur && lur != base) uf_union(parent, base, lur);
        labels[idx] = base;
      }
    }
  }
  int32_t *remap = (int32_t *)calloc((size_t)next_id, sizeof(int32_t));
  if (!remap) abort();
  int cnt = 0;
  for (int i = 1; i < next_id; i++) {
    if (parent[i] == i) remap[i] = ++cnt;
    else remap[i] = remap[parent[i]];
  }
  for (int i = 0; i < NPIX; i++) if (labels[i]) labels[i] = remap[labels[i]];
  uint32_t lh = fnv32_i32(labels, (size_t)NPIX);
  free(remap); free(parent); free(labels);

  double *ixx = (double *)malloc((size_t)NPIX * sizeof(double));
  double *iyy = (double *)malloc((size_t)NPIX * sizeof(double));
  double *ixy = (double *)malloc((size_t)NPIX * sizeof(double));
  double *tmp = (double *)malloc((size_t)NPIX * sizeof(double));
  double *sxx = (double *)malloc((size_t)NPIX * sizeof(double));
  double *syy = (double *)malloc((size_t)NPIX * sizeof(double));
  double *sxy = (double *)malloc((size_t)NPIX * sizeof(double));
  double *rmap = (double *)malloc((size_t)NPIX * sizeof(double));
  if (!ixx || !iyy || !ixy || !tmp || !sxx || !syy || !sxy || !rmap) abort();
  const double sc = 4.901960784313726e-4;
  for (int y = 0; y < H; y++) {
    int ym = y > 0 ? y - 1 : 0, yp = y + 1 < H ? y + 1 : H - 1;
    const uint8_t *r0 = src + (size_t)ym * W, *r1 = src + (size_t)y * W, *r2 = src + (size_t)yp * W;
    for (int x = 0; x < W; x++) {
      int xm = x > 0 ? x - 1 : 0, xp = x + 1 < W ? x + 1 : W - 1;
      double ix = (double)((r0[xp] - r0[xm]) + (r2[xp] - r2[xm]) + 2 * (r1[xp] - r1[xm])) * sc;
      double iy = (double)((r2[xm] - r0[xm]) + (r2[xp] - r0[xp]) + 2 * (r2[x] - r0[x])) * sc;
      size_t idx = (size_t)y * W + (size_t)x;
      ixx[idx] = ix * ix; iyy[idx] = iy * iy; ixy[idx] = ix * iy;
    }
  }
  gauss_blur_f64_buf(ixx, tmp, sxx, W, H, 1.5);
  gauss_blur_f64_buf(iyy, tmp, syy, W, H, 1.5);
  gauss_blur_f64_buf(ixy, tmp, sxy, W, H, 1.5);
  for (int i = 0; i < NPIX; i++) {
    double a = sxx[i], b = syy[i], d = sxy[i];
    double tr = a + b;
    rmap[i] = (a * b - d * d) - 0.04 * tr * tr;
  }
  size_t cap = 4096, nc = 0;
  Corner *cs = (Corner *)malloc(cap * sizeof(Corner));
  if (!cs) abort();
  for (int y = 1; y < H - 1; y++) {
    for (int x = 1; x < W - 1; x++) {
      double v = rmap[(size_t)y * W + (size_t)x];
      if (v <= 1e-4) continue;
      int ok = 1;
      for (int dy = -1; dy <= 1 && ok; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          double nv = rmap[(size_t)(y + dy) * W + (size_t)(x + dx)];
          if ((dy < 0 || (dy == 0 && dx < 0)) ? (nv >= v) : (nv > v)) { ok = 0; break; }
        }
      }
      if (ok) {
        if (nc == cap) { cap *= 2; cs = (Corner *)realloc(cs, cap * sizeof(Corner)); if (!cs) abort(); }
        cs[nc].x = x; cs[nc].y = y; cs[nc].r = v; nc++;
      }
    }
  }
  qsort(cs, nc, sizeof(Corner), cmp_corner);
  if (nc > 100000) nc = 100000;
  size_t k = nc < 100 ? nc : 100;
  uint32_t ch = lh;
  for (size_t i = 0; i < k; i++) {
    ch = (ch ^ (uint32_t)cs[i].x) * 16777619u;
    ch = (ch ^ (uint32_t)cs[i].y) * 16777619u;
  }
  *out_cc = cnt;
  *out_nc = (int)nc;
  *out_hash = ch;
  free(cs); free(rmap); free(sxy); free(syy); free(sxx); free(tmp); free(ixy); free(iyy); free(ixx);
}

int main(int argc, char **argv) {
  const char *wl = argc > 1 ? argv[1] : "all";
  int reps = argc > 2 ? atoi(argv[2]) : 1;
  if (reps < 1) reps = 1;
  uint8_t *src = make_bench_img();
  if (strcmp(wl, "all") == 0 || strcmp(wl, "gauss") == 0) {
    uint8_t *dst = (uint8_t *)malloc((size_t)NPIX);
    run_gauss(src, dst);
    double t0 = now_ms();
    for (int r = 0; r < reps; r++) run_gauss(src, dst);
    double ms = (now_ms() - t0) / (double)reps;
    long long s = 0; for (int i = 0; i < NPIX; i++) s += dst[i];
    printf("WL=gauss MS=%.4f HASH=%08x SUM=%lld\n", ms, fnv32_u8(dst, (size_t)NPIX), s);
    free(dst);
  }
  if (strcmp(wl, "all") == 0 || strcmp(wl, "canny") == 0) {
    uint8_t *dst = (uint8_t *)malloc((size_t)NPIX);
    run_canny(src, dst);
    double t0 = now_ms();
    for (int r = 0; r < reps; r++) run_canny(src, dst);
    double ms = (now_ms() - t0) / (double)reps;
    long long e = 0; for (int i = 0; i < NPIX; i++) e += dst[i] == 255;
    printf("WL=canny MS=%.4f HASH=%08x EDGES=%lld\n", ms, fnv32_u8(dst, (size_t)NPIX), e);
    free(dst);
  }
  if (strcmp(wl, "all") == 0 || strcmp(wl, "lanczos") == 0) {
    uint8_t *dst = (uint8_t *)malloc(1024u * 1024u);
    run_lanczos(src, dst);
    double t0 = now_ms();
    for (int r = 0; r < reps; r++) run_lanczos(src, dst);
    double ms = (now_ms() - t0) / (double)reps;
    long long s = 0; for (int i = 0; i < 1024 * 1024; i++) s += dst[i];
    printf("WL=lanczos MS=%.4f HASH=%08x SUM=%lld\n", ms, fnv32_u8(dst, 1024u * 1024u), s);
    free(dst);
  }
  if (strcmp(wl, "all") == 0 || strcmp(wl, "cc_harris") == 0) {
    int cc = 0, nc = 0; uint32_t h = 0;
    run_cc_harris(src, &cc, &nc, &h);
    double t0 = now_ms();
    for (int r = 0; r < reps; r++) run_cc_harris(src, &cc, &nc, &h);
    double ms = (now_ms() - t0) / (double)reps;
    printf("WL=cc_harris MS=%.4f HASH=%08x CC=%d CORNERS=%d\n", ms, h, cc, nc);
  }
  free(src);
  return 0;
}
