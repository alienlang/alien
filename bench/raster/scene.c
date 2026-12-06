/* bench/raster/scene.c -- C -O3 head-to-head analytic anti-aliased scanline rasterizer
 * Matches bench/raster/scene.aln identically (1024x1024, 500 4-cubic-Bezier shapes,
 * solid/linear/radial gradients, anti-aliased strokes, Porter-Duff source-over, SHA-256).
 */
#define _POSIX_C_SOURCE 199309L
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define W 1024
#define H 1024
#define STRIP_H 64
#define PI 3.141592653589793

typedef struct { double x0, y0, x1, y1; } Edge;
typedef struct { double x, y; } Pt;

static inline uint32_t lcg_next(uint32_t s) { return (s * 1103515245u + 12345u) & 0x7fffffffu; }
static inline double lcg_f64(uint32_t s) { return (double)s / 2147483648.0; }
static inline int clamp_i(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }
static inline int div255(int v) { int t = v + 128; return (t + (t >> 8)) >> 8; }
static inline int safe_round(double x, int lo, int hi) {
    int v = (int)(x < 0.0 ? x - 0.5 : x + 0.5);
    return clamp_i(v, lo, hi);
}

/* FIPS 180-4 SHA-256 for pixel buffer verification */
static const uint32_t K256[64] = {
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
};
static inline uint32_t rotr(uint32_t x, int n) { return (x >> n) | (x << (32 - n)); }
static void sha256_block(uint32_t st[8], const uint8_t blk[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; i++)
        w[i] = ((uint32_t)blk[i*4]<<24)|((uint32_t)blk[i*4+1]<<16)|((uint32_t)blk[i*4+2]<<8)|blk[i*4+3];
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = rotr(w[i-15],7)^rotr(w[i-15],18)^(w[i-15]>>3);
        uint32_t s1 = rotr(w[i-2],17)^rotr(w[i-2],19)^(w[i-2]>>10);
        w[i] = w[i-16] + s0 + w[i-7] + s1;
    }
    uint32_t a=st[0],b=st[1],c=st[2],d=st[3],e=st[4],f=st[5],g=st[6],h=st[7];
    for (int i = 0; i < 64; i++) {
        uint32_t S1 = rotr(e,6)^rotr(e,11)^rotr(e,25);
        uint32_t ch = (e&f)^((~e)&g);
        uint32_t t1 = h + S1 + ch + K256[i] + w[i];
        uint32_t S0 = rotr(a,2)^rotr(a,13)^rotr(a,22);
        uint32_t maj = (a&b)^(a&c)^(b&c);
        uint32_t t2 = S0 + maj;
        h=g; g=f; f=e; e=d+t1; d=c; c=b; b=a; a=t1+t2;
    }
    st[0]+=a; st[1]+=b; st[2]+=c; st[3]+=d; st[4]+=e; st[5]+=f; st[6]+=g; st[7]+=h;
}
static void sha256_hex(const uint8_t *data, size_t len, char out[65]) {
    uint32_t st[8] = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
    size_t i = 0;
    for (; i + 64 <= len; i += 64) sha256_block(st, data + i);
    uint8_t pad[128]; memset(pad, 0, sizeof(pad));
    size_t rem = len - i;
    memcpy(pad, data + i, rem);
    pad[rem] = 0x80;
    size_t plen = rem < 56 ? 64 : 128;
    uint64_t bits = (uint64_t)len * 8;
    for (int j = 0; j < 8; j++) pad[plen - 1 - j] = (uint8_t)(bits >> (j * 8));
    for (size_t j = 0; j < plen; j += 64) sha256_block(st, pad + j);
    for (int j = 0; j < 8; j++) sprintf(out + j * 8, "%08x", st[j]);
    out[64] = 0;
}

static inline void blend_pixel(uint8_t *buf, int off, int sr, int sg, int sb, int ea) {
    if (ea <= 0) return;
    if (ea >= 255) { buf[off]=sr; buf[off+1]=sg; buf[off+2]=sb; buf[off+3]=255; return; }
    int da = buf[off+3];
    if (da == 0) { buf[off]=sr; buf[off+1]=sg; buf[off+2]=sb; buf[off+3]=ea; return; }
    if (da == 255) {
        int inv = 255 - ea;
        buf[off]   = (uint8_t)div255(sr * ea + buf[off]   * inv);
        buf[off+1] = (uint8_t)div255(sg * ea + buf[off+1] * inv);
        buf[off+2] = (uint8_t)div255(sb * ea + buf[off+2] * inv);
        return;
    }
    int inv = 255 - ea;
    int da_rem = div255(da * inv);
    int oa = ea + da_rem;
    int half = oa >> 1;
    buf[off]   = (uint8_t)clamp_i((sr * ea + buf[off]   * da_rem + half) / oa, 0, 255);
    buf[off+1] = (uint8_t)clamp_i((sg * ea + buf[off+1] * da_rem + half) / oa, 0, 255);
    buf[off+2] = (uint8_t)clamp_i((sb * ea + buf[off+2] * da_rem + half) / oa, 0, 255);
    buf[off+3] = (uint8_t)clamp_i(oa, 0, 255);
}

static void accum_row_seg(double *delta, int row_off, int bx0, int bx1, double fbx0, double fbx1,
                          double sx0, double sx1, double sh) {
    double lx = sx0 < sx1 ? sx0 : sx1;
    double rx = sx0 < sx1 ? sx1 : sx0;
    if (rx <= fbx0) { delta[row_off] += sh; return; }
    if (lx >= fbx1) return;
    double span = rx - lx;
    if (span < 1e-9) {
        double mid = 0.5 * (lx + rx);
        if (mid < fbx0) { delta[row_off] += sh; return; }
        if (mid >= fbx1) return;
        int ix = clamp_i((int)floor(mid), bx0, bx1 - 1);
        double fx = mid - (double)ix;
        if (fx < 0.0) fx = 0.0; else if (fx > 1.0) fx = 1.0;
        double a_in = sh * (1.0 - fx);
        int idx = row_off + (ix - bx0);
        delta[idx] += a_in;
        delta[idx + 1] += sh - a_in;
        return;
    }
    double sh_per_x = sh / span;
    int ix0 = clamp_i((int)floor(lx), bx0 - 1, bx1);
    int ix1 = clamp_i((int)floor(rx), bx0 - 1, bx1);
    if (ix0 == ix1 && ix0 >= bx0 && ix0 < bx1) {
        double mid = 0.5 * (lx + rx);
        double fx = mid - (double)ix0;
        if (fx < 0.0) fx = 0.0; else if (fx > 1.0) fx = 1.0;
        double a_in = sh * (1.0 - fx);
        int idx = row_off + (ix0 - bx0);
        delta[idx] += a_in;
        delta[idx + 1] += sh - a_in;
        return;
    }
    double cx = lx;
    if (lx < fbx0) { delta[row_off] += (fbx0 - lx) * sh_per_x; cx = fbx0; }
    double ex = rx > fbx1 ? fbx1 : rx;
    int ix = clamp_i((int)floor(cx), bx0, bx1 - 1);
    while (cx < ex && ix < bx1) {
        double nx = (double)(ix + 1);
        if (ex < nx) nx = ex;
        double sub_h = (nx - cx) * sh_per_x;
        double fx = 0.5 * (cx + nx) - (double)ix;
        double a_in = sub_h * (1.0 - fx);
        int idx = row_off + (ix - bx0);
        delta[idx] += a_in;
        delta[idx + 1] += sub_h - a_in;
        cx = nx;
        ix++;
    }
}

static void build_lut_2stop(uint8_t lut[1024], int r0, int g0, int b0, int a0,
                            int r1, int g1, int b1, int a1) {
    for (int i = 0; i < 256; i++) {
        double f = (double)i / 255.0, u = 1.0 - f;
        double pa = u * a0 + f * a1;
        int oa = safe_round(pa, 0, 255);
        if (oa == 0) { lut[i*4]=lut[i*4+1]=lut[i*4+2]=lut[i*4+3]=0; }
        else {
            double inv = 1.0 / pa;
            lut[i*4]   = (uint8_t)safe_round((u * r0 * a0 + f * r1 * a1) * inv, 0, 255);
            lut[i*4+1] = (uint8_t)safe_round((u * g0 * a0 + f * g1 * a1) * inv, 0, 255);
            lut[i*4+2] = (uint8_t)safe_round((u * b0 * a0 + f * b1 * a1) * inv, 0, 255);
            lut[i*4+3] = (uint8_t)oa;
        }
    }
}

static double g_delta[STRIP_H * (W + 1)];

static void raster_edges(uint8_t *buf, const Edge *edges, int ecnt,
                         double mnx, double mny, double mxx, double mxy,
                         int kind, int sr, int sg, int sb, int sa,
                         double gx0, double gy0, double dtdx, double dtdy,
                         double rcx, double rcy, double rr, const uint8_t *lut) {
    if (ecnt <= 0) return;
    int bx0 = clamp_i((int)floor(mnx), 0, W);
    int by0 = clamp_i((int)floor(mny), 0, H);
    int bx1 = clamp_i((int)ceil(mxx), 0, W);
    int by1 = clamp_i((int)ceil(mxy), 0, H);
    int bw = bx1 - bx0;
    if (bw <= 0 || by1 <= by0) return;
    int stride = bw + 1;
    double fbx0 = (double)bx0, fbx1 = (double)bx1;
    for (int sy0 = by0; sy0 < by1; sy0 += STRIP_H) {
        int sy1 = sy0 + STRIP_H < by1 ? sy0 + STRIP_H : by1;
        int rh = sy1 - sy0;
        double fsy0 = (double)sy0, fsy1 = (double)sy1;
        memset(g_delta, 0, (size_t)rh * (size_t)stride * sizeof(double));
        for (int k = 0; k < ecnt; k++) {
            double x0 = edges[k].x0, y0 = edges[k].y0, x1 = edges[k].x1, y1 = edges[k].y1;
            if (y0 == y1) continue;
            int down = y1 > y0;
            double ax0 = down ? x0 : x1, ay0 = down ? y0 : y1;
            double bx0p = down ? x1 : x0, by0p = down ? y1 : y0;
            double dir = down ? 1.0 : -1.0;
            if (by0p <= fsy0 || ay0 >= fsy1) continue;
            double dx_dy = (bx0p - ax0) / (by0p - ay0);
            double ay = ay0 < fsy0 ? fsy0 : ay0;
            double ax = ay0 < fsy0 ? ax0 + (fsy0 - ay0) * dx_dy : ax0;
            double by = by0p > fsy1 ? fsy1 : by0p;
            double bx = by0p > fsy1 ? ax0 + (fsy1 - ay0) * dx_dy : bx0p;
            int ys = clamp_i((int)floor(ay), sy0, sy1 - 1);
            int ye = clamp_i((int)ceil(by), sy0, sy1);
            for (int y = ys; y < ye; y++) {
                double fy = (double)y, fy1 = (double)(y + 1);
                double ry0 = ay > fy ? ay : fy;
                double ry1 = by < fy1 ? by : fy1;
                double h = ry1 - ry0;
                if (h <= 0.0) continue;
                double sx0 = ax + (ry0 - ay) * dx_dy;
                double sx1 = (ry1 == by) ? bx : ax + (ry1 - ay) * dx_dy;
                accum_row_seg(g_delta, (y - sy0) * stride, bx0, bx1, fbx0, fbx1, sx0, sx1, dir * h);
            }
        }
        for (int ry = 0; ry < rh; ry++) {
            int y = sy0 + ry;
            int pi = (y * W + bx0) * 4;
            int di = ry * stride;
            double acc = 0.0;
            if (kind == 0) {
                double fsa = (double)sa;
                for (int x = 0; x < bw; x++, pi += 4) {
                    acc += g_delta[di + x];
                    double cov = fabs(acc); if (cov > 1.0) cov = 1.0;
                    if (cov <= 0.00195) continue;
                    int ea = cov >= 0.99805 ? sa : safe_round(fsa * cov, 0, 255);
                    blend_pixel(buf, pi, sr, sg, sb, ea);
                }
            } else if (kind == 1) {
                double tc = ((double)bx0 + 0.5 - gx0) * dtdx + ((double)y + 0.5 - gy0) * dtdy;
                for (int x = 0; x < bw; x++, pi += 4, tc += dtdx) {
                    acc += g_delta[di + x];
                    double cov = fabs(acc); if (cov > 1.0) cov = 1.0;
                    if (cov <= 0.00195) continue;
                    double u = tc < 0.0 ? 0.0 : (tc > 1.0 ? 1.0 : tc);
                    int loff = safe_round(u * 255.0, 0, 255) * 4;
                    int lsa = lut[loff+3];
                    int ea = cov >= 0.99805 ? lsa : safe_round((double)lsa * cov, 0, 255);
                    blend_pixel(buf, pi, lut[loff], lut[loff+1], lut[loff+2], ea);
                }
            } else {
                double py = (double)y + 0.5;
                for (int x = 0; x < bw; x++, pi += 4) {
                    acc += g_delta[di + x];
                    double cov = fabs(acc); if (cov > 1.0) cov = 1.0;
                    if (cov <= 0.00195) continue;
                    double tv = hypot((double)(bx0 + x) + 0.5 - rcx, py - rcy) / rr;
                    double u = tv < 0.0 ? 0.0 : (tv > 1.0 ? 1.0 : tv);
                    int loff = safe_round(u * 255.0, 0, 255) * 4;
                    int lsa = lut[loff+3];
                    int ea = cov >= 0.99805 ? lsa : safe_round((double)lsa * cov, 0, 255);
                    blend_pixel(buf, pi, lut[loff], lut[loff+1], lut[loff+2], ea);
                }
            }
        }
    }
}

static int cubic_steps(double x0, double y0, double c1x, double c1y, double c2x, double c2y, double x1, double y1) {
    double d1 = hypot(x0 + c2x - 2.0 * c1x, y0 + c2y - 2.0 * c1y);
    double d2 = hypot(c1x + x1 - 2.0 * c2x, c1y + y1 - 2.0 * c2y);
    double d = d1 > d2 ? d1 : d2;
    return clamp_i((int)ceil(sqrt(0.75 * d / 0.15)), 1, 256);
}

static void add_edge(Edge *es, int *ec, double *mnx, double *mny, double *mxx, double *mxy,
                     double ax, double ay, double bx, double by) {
    if (ay == by) return;
    int k = (*ec)++;
    es[k].x0 = ax; es[k].y0 = ay; es[k].x1 = bx; es[k].y1 = by;
    double lox = ax < bx ? ax : bx, hix = ax > bx ? ax : bx;
    double loy = ay < by ? ay : by, hiy = ay > by ? ay : by;
    if (k == 0) { *mnx = lox; *mny = loy; *mxx = hix; *mxy = hiy; }
    else { if (lox < *mnx) *mnx = lox; if (loy < *mny) *mny = loy; if (hix > *mxx) *mxx = hix; if (hiy > *mxy) *mxy = hiy; }
}

static void add_poly_edges(Edge *es, int *ec, double *mnx, double *mny, double *mxx, double *mxy,
                           const Pt *pts, int n) {
    for (int i = 0; i < n; i++) {
        int j = (i + 1 == n) ? 0 : i + 1;
        add_edge(es, ec, mnx, mny, mxx, mxy, pts[i].x, pts[i].y, pts[j].x, pts[j].y);
    }
}

static void stroke_closed_sub(const Pt *raw, int rn, double hw, Edge *es, int *ec,
                              double *mnx, double *mny, double *mxx, double *mxy) {
    Pt pts[2048];
    int n = 0;
    for (int i = 0; i < rn; i++) {
        if (n == 0 || hypot(raw[i].x - pts[n-1].x, raw[i].y - pts[n-1].y) >= 1e-7) pts[n++] = raw[i];
    }
    if (n > 1 && hypot(pts[n-1].x - pts[0].x, pts[n-1].y - pts[0].y) < 1e-7) n--;
    for (int i = 0; i < n; i++) {
        int j = (i + 1 == n) ? 0 : i + 1;
        double x0 = pts[i].x, y0 = pts[i].y, x1 = pts[j].x, y1 = pts[j].y;
        double dx = x1 - x0, dy = y1 - y0, sl = hypot(dx, dy);
        if (sl < 1e-9) continue;
        double tx = dx / sl, ty = dy / sl;
        double nx = -ty * hw, ny = tx * hw;
        Pt q[4] = {{x0-nx,y0-ny},{x1-nx,y1-ny},{x1+nx,y1+ny},{x0+nx,y0+ny}};
        add_poly_edges(es, ec, mnx, mny, mxx, mxy, q, 4);
        int k = (j + 1 == n) ? 0 : j + 1;
        double dx2 = pts[k].x - x1, dy2 = pts[k].y - y1, sl2 = hypot(dx2, dy2);
        if (sl2 > 1e-9) {
            double t1x = dx2 / sl2, t1y = dy2 / sl2;
            double cross = tx * t1y - ty * t1x;
            double dot = tx * t1x + ty * t1y;
            if (fabs(cross) >= 1e-7 || dot <= 0.0) {
                double sgn = cross < 0.0 ? 1.0 : -1.0;
                double n0x = sgn * (-ty), n0y = sgn * tx;
                double n1x = sgn * (-t1y), n1y = sgn * t1x;
                double a0 = atan2(n0y, n0x), a1 = atan2(n1y, n1x);
                double da = a1 - a0;
                if (cross > 0.0 && da < 0.0) da += 2.0 * PI;
                else if (cross < 0.0 && da > 0.0) da -= 2.0 * PI;
                double ada = fabs(da);
                int steps = clamp_i((int)ceil(ada * 0.5 * sqrt(hw > 1.0 ? hw : 1.0)), 2, 24);
                double start = da < 0.0 ? a0 + da : a0;
                double stp = ada / (double)steps;
                Pt fan[32];
                fan[0].x = x1; fan[0].y = y1;
                for (int m = 0; m <= steps; m++) {
                    double ang = start + (double)m * stp;
                    fan[m + 1].x = x1 + hw * cos(ang);
                    fan[m + 1].y = y1 + hw * sin(ang);
                }
                add_poly_edges(es, ec, mnx, mny, mxx, mxy, fan, steps + 2);
            }
        }
    }
}

static Edge g_edges[65536];
static Pt g_pts[2048];

int main(void) {
    uint8_t *buf = (uint8_t *)malloc((size_t)W * H * 4);
    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    for (int i = 0; i < W * H * 4; i += 4) { buf[i]=248; buf[i+1]=250; buf[i+2]=252; buf[i+3]=255; }
    uint32_t st = 42;
    uint8_t lut[1024];
    for (int i = 0; i < 500; i++) {
        uint32_t s1=lcg_next(st), s2=lcg_next(s1), s3=lcg_next(s2), s4=lcg_next(s3);
        uint32_t s5=lcg_next(s4), s6=lcg_next(s5), s7=lcg_next(s6);
        st = s7;
        double cx = 64.0 + lcg_f64(s1) * 896.0;
        double cy = 64.0 + lcg_f64(s2) * 896.0;
        double rad = 24.0 + lcg_f64(s3) * 76.0;
        double ang = lcg_f64(s4) * 6.283185307179586;
        int cr = (int)(s5 % 256), cg = (int)(s6 % 256), cb = (int)(s7 % 256);
        int ca = 110 + (int)((s7 >> 8) % 130);
        double a[4] = {ang, ang + 1.5707963267948966, ang + 3.141592653589793, ang + 4.71238898038469};
        double r_in = rad * 0.55, r_ct = rad * 1.15;
        double px[4] = {cx+rad*cos(a[0]), cx+r_in*cos(a[1]), cx+rad*cos(a[2]), cx+r_in*cos(a[3])};
        double py[4] = {cy+rad*sin(a[0]), cy+r_in*sin(a[1]), cy+rad*sin(a[2]), cy+r_in*sin(a[3])};
        double c1x[4], c1y[4], c2x[4], c2y[4];
        for (int s = 0; s < 4; s++) {
            int nx = (s + 1) & 3;
            c1x[s] = cx + r_ct * cos(a[s] + 0.5); c1y[s] = cy + r_ct * sin(a[s] + 0.5);
            c2x[s] = cx + r_ct * cos(a[nx] - 0.5); c2y[s] = cy + r_ct * sin(a[nx] - 0.5);
        }
        int ec = 0, pn = 0;
        double mnx=0, mny=0, mxx=0, mxy=0;
        g_pts[pn++] = (Pt){px[0], py[0]};
        double curx = px[0], cury = py[0];
        for (int s = 0; s < 4; s++) {
            int nx = (s + 1) & 3;
            int steps = cubic_steps(px[s], py[s], c1x[s], c1y[s], c2x[s], c2y[s], px[nx], py[nx]);
            for (int m = 1; m <= steps; m++) {
                double t = (m == steps) ? 1.0 : (double)m / (double)steps;
                double u = 1.0 - t, u2 = u*u, u3 = u2*u, t2 = t*t, t3 = t2*t;
                double b1 = 3.0*u2*t, b2 = 3.0*u*t2;
                double nx1 = u3*px[s] + b1*c1x[s] + b2*c2x[s] + t3*px[nx];
                double ny1 = u3*py[s] + b1*c1y[s] + b2*c2y[s] + t3*py[nx];
                add_edge(g_edges, &ec, &mnx, &mny, &mxx, &mxy, curx, cury, nx1, ny1);
                g_pts[pn++] = (Pt){nx1, ny1};
                curx = nx1; cury = ny1;
            }
        }
        int kind = i % 3;
        if (kind == 0) {
            raster_edges(buf, g_edges, ec, mnx, mny, mxx, mxy, 0, cr, cg, cb, ca, 0,0,0,0, 0,0,1, NULL);
        } else if (kind == 1) {
            build_lut_2stop(lut, cr, cg, cb, ca, 255-cr, 255-cg, 255-cb, ca);
            double x0 = cx - rad, y0 = cy - rad, dx = 2.0*rad, dy = 2.0*rad;
            double inv = 1.0 / (dx*dx + dy*dy);
            raster_edges(buf, g_edges, ec, mnx, mny, mxx, mxy, 1, 0,0,0,0, x0, y0, dx*inv, dy*inv, 0,0,1, lut);
        } else {
            build_lut_2stop(lut, 255, 255, 255, ca, cr, cg, cb, ca);
            raster_edges(buf, g_edges, ec, mnx, mny, mxx, mxy, 2, 0,0,0,0, 0,0,0,0, cx, cy, rad, lut);
        }
        if ((i & 1) == 0) {
            int sec = 0; double smnx=0, smny=0, smxx=0, smxy=0;
            stroke_closed_sub(g_pts, pn, 1.0, g_edges, &sec, &smnx, &smny, &smxx, &smxy);
            raster_edges(buf, g_edges, sec, smnx, smny, smxx, smxy, 0, 15, 23, 42, 180, 0,0,0,0, 0,0,1, NULL);
        }
    }
    clock_gettime(CLOCK_MONOTONIC, &t1);
    double ms = (double)(t1.tv_sec - t0.tv_sec) * 1000.0 + (double)(t1.tv_nsec - t0.tv_nsec) / 1e6;
    char hex[65];
    sha256_hex(buf, (size_t)W * H * 4, hex);
    printf("SCENE_OK ms=%.3f sha256=%s\n", ms, hex);
    free(buf);
    return 0;
}
