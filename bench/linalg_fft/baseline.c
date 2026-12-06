/* Clean C11 -O3 benchmark baseline for FFT, RFFT, 2D-FFT, GEMM (1c & 8c), LU, Cholesky, QR. */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static const double TWO_PI = 6.283185307179586476925286766559;

static double now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1e9 + (double)ts.tv_nsec;
}

static void gen_vec(double *out, int n, uint32_t seed) {
    uint32_t s = seed;
    for (int i = 0; i < n; i++) {
        s = (s * 1103515245u + 12345u) & 0x7fffffffu;
        out[i] = (double)(s % 20000u) / 10000.0 - 1.0;
    }
}

typedef struct {
    int n;
    double *tw_re;
    double *tw_im;
    int *bitrev;
} FftPlan;

static FftPlan make_plan(int n) {
    FftPlan p;
    p.n = n;
    p.tw_re = (double *)malloc((size_t)n * sizeof(double));
    p.tw_im = (double *)malloc((size_t)n * sizeof(double));
    p.bitrev = (int *)malloc((size_t)n * sizeof(int));
    int bits = 0;
    for (int t = n; t > 1; t >>= 1) bits++;
    for (int i = 0; i < n; i++) {
        int r = 0, x = i;
        for (int b = 0; b < bits; b++) { r = (r << 1) | (x & 1); x >>= 1; }
        p.bitrev[i] = r;
        double ang = TWO_PI * (double)i / (double)n;
        p.tw_re[i] = cos(ang);
        p.tw_im[i] = -sin(ang);
    }
    return p;
}

static void free_plan(FftPlan *p) { free(p->tw_re); free(p->tw_im); free(p->bitrev); }

static void fft_exec(const double *in_re, const double *in_im, double *re, double *im, const FftPlan *p) {
    int n = p->n;
    const int *br = p->bitrev;
    const double *wre = p->tw_re, *wim = p->tw_im;
    for (int i = 0; i < n; i++) {
        int bi = br[i];
        re[i] = in_re[bi];
        im[i] = in_im[bi];
    }
    for (int len = 2; len <= n; len <<= 1) {
        int half = len >> 1;
        int step = n / len;
        for (int i = 0; i < n; i += len) {
            for (int j = 0; j < half; j++) {
                int ti = j * step;
                double wr = wre[ti], wi = wim[ti];
                int u = i + j, v = u + half;
                double vr = re[v], vi = im[v];
                double tr = vr * wr - vi * wi;
                double ti2 = vr * wi + vi * wr;
                double ur = re[u], ui = im[u];
                re[u] = ur + tr; im[u] = ui + ti2;
                re[v] = ur - tr; im[v] = ui - ti2;
            }
        }
    }
}

static void rfft_exec(const double *x, int n, double *ore, double *oim, const FftPlan *half_plan,
                      const double *rw_re, const double *rw_im, double *zre, double *zim, double *fre, double *fim) {
    int m = n >> 1;
    for (int k = 0; k < m; k++) {
        zre[k] = x[2 * k];
        zim[k] = x[2 * k + 1];
    }
    fft_exec(zre, zim, fre, fim, half_plan);
    ore[0] = fre[0] + fim[0]; oim[0] = 0.0;
    ore[m] = fre[0] - fim[0]; oim[m] = 0.0;
    for (int k = 1; k <= (m >> 1); k++) {
        int mk = m - k;
        double zr1 = fre[k], zi1 = fim[k], zr2 = fre[mk], zi2 = fim[mk];
        double er = 0.5 * (zr1 + zr2), ei = 0.5 * (zi1 - zi2);
        double or0 = 0.5 * (zi1 + zi2), oi0 = 0.5 * (zr2 - zr1);
        double wr = rw_re[k], wi = rw_im[k];
        double tr = wr * or0 - wi * oi0;
        double ti = wr * oi0 + wi * or0;
        ore[k] = er + tr; oim[k] = ei + ti;
        ore[mk] = er - tr; oim[mk] = ti - ei;
    }
}

static void transpose_blocked_c(const double *src, double *dst, int n) {
    const int BS = 16;
    for (int i0 = 0; i0 < n; i0 += BS) {
        int i1 = i0 + BS < n ? i0 + BS : n;
        for (int j0 = 0; j0 < n; j0 += BS) {
            int j1 = j0 + BS < n ? j0 + BS : n;
            for (int i = i0; i < i1; i++) {
                const double *si = src + (size_t)i * n;
                for (int j = j0; j < j1; j++) dst[(size_t)j * n + i] = si[j];
            }
        }
    }
}

static void fft2_exec(const double *in_re, const double *in_im, double *re, double *im, int n, const FftPlan *p,
                      double *tmp_re, double *tmp_im, double *col_in_r, double *col_in_i, double *col_out_r, double *col_out_i) {
    (void)col_in_r; (void)col_in_i; (void)col_out_r; (void)col_out_i;
    for (int r = 0; r < n; r++) {
        fft_exec(in_re + (size_t)r * n, in_im + (size_t)r * n, tmp_re + (size_t)r * n, tmp_im + (size_t)r * n, p);
    }
    transpose_blocked_c(tmp_re, re, n);
    transpose_blocked_c(tmp_im, im, n);
    for (int r = 0; r < n; r++) {
        fft_exec(re + (size_t)r * n, im + (size_t)r * n, tmp_re + (size_t)r * n, tmp_im + (size_t)r * n, p);
    }
    transpose_blocked_c(tmp_re, re, n);
    transpose_blocked_c(tmp_im, im, n);
}

static void gemm_blocked(const double *a, const double *b, double *c, int n, int r0, int r1) {
    memset(c + (size_t)r0 * n, 0, (size_t)(r1 - r0) * n * sizeof(double));
    const int BS = 32;
    for (int ii = r0; ii < r1; ii += BS) {
        int i1 = ii + BS < r1 ? ii + BS : r1;
        for (int kk = 0; kk < n; kk += BS) {
            int k1 = kk + BS < n ? kk + BS : n;
            for (int jj = 0; jj < n; jj += BS) {
                int j1 = jj + BS < n ? jj + BS : n;
                for (int i = ii; i < i1; i++) {
                    double *ci = c + i * n;
                    const double *ai = a + i * n;
                    for (int k = kk; k < k1; k++) {
                        double aik = ai[k];
                        const double *bk = b + k * n;
                        for (int j = jj; j < j1; j++) ci[j] += aik * bk[j];
                    }
                }
            }
        }
    }
}

typedef struct { const double *a; const double *b; double *c; int n; int r0; int r1; } GemmTask;
static void *gemm_worker(void *arg) {
    GemmTask *t = (GemmTask *)arg;
    gemm_blocked(t->a, t->b, t->c, t->n, t->r0, t->r1);
    return NULL;
}

static void gemm_par(const double *a, const double *b, double *c, int n) {
    pthread_t th[8];
    GemmTask tasks[8];
    for (int t = 0; t < 8; t++) {
        tasks[t].a = a; tasks[t].b = b; tasks[t].c = c; tasks[t].n = n;
        tasks[t].r0 = (t * n) / 8;
        tasks[t].r1 = ((t + 1) * n) / 8;
        pthread_create(&th[t], NULL, gemm_worker, &tasks[t]);
    }
    for (int t = 0; t < 8; t++) pthread_join(th[t], NULL);
}

static void lu_solve(const double *a_in, const double *b_in, double *x, int n, double *lu, int *piv) {
    memcpy(lu, a_in, (size_t)n * n * sizeof(double));
    for (int i = 0; i < n; i++) piv[i] = i;
    for (int k = 0; k < n; k++) {
        int p = k; double mx = fabs(lu[k * n + k]);
        for (int i = k + 1; i < n; i++) {
            double v = fabs(lu[i * n + k]);
            if (v > mx) { mx = v; p = i; }
        }
        if (p != k) {
            int tp = piv[k]; piv[k] = piv[p]; piv[p] = tp;
            for (int j = 0; j < n; j++) {
                double tmp = lu[k * n + j]; lu[k * n + j] = lu[p * n + j]; lu[p * n + j] = tmp;
            }
        }
        double inv_pv = 1.0 / lu[k * n + k];
        for (int i = k + 1; i < n; i++) {
            double mult = lu[i * n + k] * inv_pv;
            lu[i * n + k] = mult;
            double *li = lu + i * n;
            const double *lk = lu + k * n;
            for (int j = k + 1; j < n; j++) li[j] -= mult * lk[j];
        }
    }
    for (int i = 0; i < n; i++) x[i] = b_in[piv[i]];
    for (int i = 0; i < n; i++) {
        double s = x[i];
        const double *li = lu + i * n;
        for (int j = 0; j < i; j++) s -= li[j] * x[j];
        x[i] = s;
    }
    for (int i = n - 1; i >= 0; i--) {
        double s = x[i];
        const double *li = lu + i * n;
        for (int j = i + 1; j < n; j++) s -= li[j] * x[j];
        x[i] = s / li[i];
    }
}

static void chol_exec(const double *a, double *l, int n) {
    memset(l, 0, (size_t)n * n * sizeof(double));
    for (int i = 0; i < n; i++) {
        double *li = l + i * n;
        for (int j = 0; j < i; j++) {
            const double *lj = l + j * n;
            double s = 0.0;
            for (int k = 0; k < j; k++) s += li[k] * lj[k];
            li[j] = (a[i * n + j] - s) / lj[j];
        }
        double s = 0.0;
        for (int k = 0; k < i; k++) s += li[k] * li[k];
        li[i] = sqrt(a[i * n + i] - s);
    }
}

static void qr_exec(const double *a_in, double *q, double *r, int n, double *v) {
    memcpy(r, a_in, (size_t)n * n * sizeof(double));
    memset(q, 0, (size_t)n * n * sizeof(double));
    for (int i = 0; i < n; i++) q[i * n + i] = 1.0;
    double *w = (double *)malloc((size_t)n * sizeof(double));
    for (int k = 0; k < n; k++) {
        double ss = 0.0;
        for (int i = k; i < n; i++) { double val = r[i * n + k]; v[i] = val; ss += val * val; }
        double norm = sqrt(ss);
        double x0 = v[k];
        double rkk = x0 < 0.0 ? norm : -norm;
        v[k] = x0 - rkk;
        double vss = 0.0;
        for (int i = k; i < n; i++) vss += v[i] * v[i];
        double beta = vss > 0.0 ? 2.0 / vss : 0.0;
        /* Row-contiguous w = v^T * R[:, k..n-1] then rank-1 R -= beta * v * w^T */
        for (int j = k; j < n; j++) w[j] = 0.0;
        for (int i = k; i < n; i++) {
            double vi = v[i];
            const double *ri = r + i * n;
            for (int j = k; j < n; j++) w[j] += vi * ri[j];
        }
        for (int i = k; i < n; i++) {
            double sc = beta * v[i];
            double *ri = r + i * n;
            for (int j = k; j < n; j++) ri[j] -= sc * w[j];
        }
        for (int j = 0; j < n; j++) {
            double *qj = q + j * n;
            double dot = 0.0;
            for (int i = k; i < n; i++) dot += qj[i] * v[i];
            double sc = beta * dot;
            for (int i = k; i < n; i++) qj[i] -= sc * v[i];
        }
    }
    free(w);
}

int main(int argc, char **argv) {
    const char *wl = argc > 1 ? argv[1] : "fft_64k";
    int reps = argc > 2 ? atoi(argv[2]) : 3;
    if (reps < 1) reps = 1;

    if (strcmp(wl, "fft_64k") == 0 || strcmp(wl, "fft_1m") == 0) {
        int n = strcmp(wl, "fft_64k") == 0 ? 65536 : 1048576;
        uint32_t s1 = n == 65536 ? 101u : 103u, s2 = n == 65536 ? 102u : 104u;
        double *ire = malloc((size_t)n * 8), *iim = malloc((size_t)n * 8);
        double *ore = malloc((size_t)n * 8), *oim = malloc((size_t)n * 8);
        gen_vec(ire, n, s1); gen_vec(iim, n, s2);
        FftPlan p = make_plan(n);
        fft_exec(ire, iim, ore, oim, &p);
        double t0 = now_ns();
        for (int r = 0; r < reps; r++) fft_exec(ire, iim, ore, oim, &p);
        double t1 = now_ns();
        double ck = ore[0] + oim[0] + (ore[17] - oim[17]) + ore[n / 2] + ore[n - 1];
        double et = 0.0, ef = 0.0;
        for (int i = 0; i < n; i++) { et += ire[i]*ire[i] + iim[i]*iim[i]; ef += ore[i]*ore[i] + oim[i]*oim[i]; }
        double res = fabs(et - ef / (double)n) / et;
        printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, (t1 - t0) / (reps * 1e6), ck, res);
        free_plan(&p); free(ire); free(iim); free(ore); free(oim);
    } else if (strcmp(wl, "rfft_1m") == 0) {
        int n = 1048576, m = n >> 1;
        double *x = malloc((size_t)n * 8);
        double *ore = malloc((size_t)(m + 1) * 8), *oim = malloc((size_t)(m + 1) * 8);
        double *zre = malloc((size_t)m * 8), *zim = malloc((size_t)m * 8);
        double *fre = malloc((size_t)m * 8), *fim = malloc((size_t)m * 8);
        double *rw_re = malloc((size_t)(m + 1) * 8), *rw_im = malloc((size_t)(m + 1) * 8);
        gen_vec(x, n, 105u);
        for (int k = 0; k <= m; k++) { double a = TWO_PI * k / n; rw_re[k] = cos(a); rw_im[k] = -sin(a); }
        FftPlan p = make_plan(m);
        rfft_exec(x, n, ore, oim, &p, rw_re, rw_im, zre, zim, fre, fim);
        double t0 = now_ns();
        for (int r = 0; r < reps; r++) rfft_exec(x, n, ore, oim, &p, rw_re, rw_im, zre, zim, fre, fim);
        double t1 = now_ns();
        double ck = ore[0] + (ore[17] - oim[17]) + ore[m];
        double et = 0.0, ef = 0.0;
        for (int i = 0; i < n; i++) et += x[i] * x[i];
        for (int i = 0; i <= m; i++) ef += ore[i]*ore[i] + oim[i]*oim[i];
        ef = (2.0 * ef - ore[0]*ore[0] - ore[m]*ore[m]) / (double)n;
        printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, (t1 - t0) / (reps * 1e6), ck, fabs(et - ef) / et);
        free_plan(&p); free(x); free(ore); free(oim); free(zre); free(zim); free(fre); free(fim); free(rw_re); free(rw_im);
    } else if (strcmp(wl, "fft2_512") == 0) {
        int m = 512, tot = m * m;
        double *ire = malloc((size_t)tot * 8), *iim = malloc((size_t)tot * 8);
        double *ore = malloc((size_t)tot * 8), *oim = malloc((size_t)tot * 8);
        double *tre = malloc((size_t)tot * 8), *tim = malloc((size_t)tot * 8);
        double *cr = malloc((size_t)m * 8), *ci = malloc((size_t)m * 8), *dr = malloc((size_t)m * 8), *di = malloc((size_t)m * 8);
        gen_vec(ire, tot, 106u); gen_vec(iim, tot, 107u);
        FftPlan p = make_plan(m);
        fft2_exec(ire, iim, ore, oim, m, &p, tre, tim, cr, ci, dr, di);
        double t0 = now_ns();
        for (int r = 0; r < reps; r++) fft2_exec(ire, iim, ore, oim, m, &p, tre, tim, cr, ci, dr, di);
        double t1 = now_ns();
        double ck = ore[0] + oim[0] + (ore[513] - oim[513]) + ore[tot - 1];
        double et = 0.0, ef = 0.0;
        for (int i = 0; i < tot; i++) { et += ire[i]*ire[i] + iim[i]*iim[i]; ef += ore[i]*ore[i] + oim[i]*oim[i]; }
        printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, (t1 - t0) / (reps * 1e6), ck, fabs(et - ef / tot) / et);
        free_plan(&p); free(ire); free(iim); free(ore); free(oim); free(tre); free(tim); free(cr); free(ci); free(dr); free(di);
    } else if (strncmp(wl, "gemm_", 5) == 0) {
        int n = strstr(wl, "256") ? 256 : 512;
        int par = strstr(wl, "8c") != NULL;
        uint32_t s1 = n == 256 ? 201u : 203u, s2 = n == 256 ? 202u : 204u;
        double *a = malloc((size_t)n * n * 8), *b = malloc((size_t)n * n * 8), *c = malloc((size_t)n * n * 8);
        gen_vec(a, n * n, s1); gen_vec(b, n * n, s2);
        if (par) gemm_par(a, b, c, n); else gemm_blocked(a, b, c, n, 0, n);
        double t0 = now_ns();
        for (int r = 0; r < reps; r++) {
            if (par) gemm_par(a, b, c, n); else gemm_blocked(a, b, c, n, 0, n);
        }
        double t1 = now_ns();
        double sum = 0.0; for (int i = 0; i < n * n; i++) sum += c[i];
        double ck = sum + (c[0] - c[n * n - 1]);
        printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL 0.0\n", wl, (t1 - t0) / (reps * 1e6), ck);
        free(a); free(b); free(c);
    } else if (strcmp(wl, "lu_solve_256") == 0) {
        int n = 256;
        double *a = malloc((size_t)n * n * 8), *lu = malloc((size_t)n * n * 8);
        double *b = malloc((size_t)n * 8), *x = malloc((size_t)n * 8);
        int *piv = malloc((size_t)n * sizeof(int));
        gen_vec(a, n * n, 301u); gen_vec(b, n, 302u);
        lu_solve(a, b, x, n, lu, piv);
        double t0 = now_ns();
        for (int r = 0; r < reps; r++) lu_solve(a, b, x, n, lu, piv);
        double t1 = now_ns();
        double sum = 0.0, rn = 0.0, bn = 0.0;
        for (int i = 0; i < n; i++) {
            sum += x[i]; bn += b[i] * b[i];
            double ax = 0.0; for (int j = 0; j < n; j++) ax += a[i * n + j] * x[j];
            double d = ax - b[i]; rn += d * d;
        }
        printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, (t1 - t0) / (reps * 1e6), sum + x[0] - x[n - 1], sqrt(rn / bn));
        free(a); free(lu); free(b); free(x); free(piv);
    } else if (strcmp(wl, "chol_256") == 0) {
        int n = 256;
        double *m = malloc((size_t)n * n * 8), *mt = malloc((size_t)n * n * 8), *spd = malloc((size_t)n * n * 8), *l = malloc((size_t)n * n * 8);
        gen_vec(m, n * n, 401u);
        for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) mt[j * n + i] = m[i * n + j];
        gemm_blocked(mt, m, spd, n, 0, n);
        for (int i = 0; i < n; i++) spd[i * n + i] += (double)n;
        chol_exec(spd, l, n);
        double t0 = now_ns();
        for (int r = 0; r < reps; r++) chol_exec(spd, l, n);
        double t1 = now_ns();
        double sum = 0.0, rn = 0.0, an = 0.0;
        for (int i = 0; i < n * n; i++) { sum += l[i]; an += spd[i] * spd[i]; }
        for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) {
            double s = 0.0; int lim = i < j ? i : j;
            for (int k = 0; k <= lim; k++) s += l[i * n + k] * l[j * n + k];
            double d = spd[i * n + j] - s; rn += d * d;
        }
        printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, (t1 - t0) / (reps * 1e6), sum + l[0] + l[n * n - 1], sqrt(rn / an));
        free(m); free(mt); free(spd); free(l);
    } else if (strcmp(wl, "qr_256") == 0) {
        int n = 256;
        double *a = malloc((size_t)n * n * 8), *q = malloc((size_t)n * n * 8), *rm = malloc((size_t)n * n * 8), *v = malloc((size_t)n * 8);
        gen_vec(a, n * n, 501u);
        qr_exec(a, q, rm, n, v);
        double t0 = now_ns();
        for (int r = 0; r < reps; r++) qr_exec(a, q, rm, n, v);
        double t1 = now_ns();
        double ck = 0.0, an = 0.0, rn = 0.0;
        for (int i = 0; i < n; i++) ck += fabs(rm[i * n + i]);
        for (int i = 0; i < n * n; i++) an += a[i] * a[i];
        double *qrp = malloc((size_t)n * n * 8);
        gemm_blocked(q, rm, qrp, n, 0, n);
        for (int i = 0; i < n * n; i++) { double d = a[i] - qrp[i]; rn += d * d; }
        printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, (t1 - t0) / (reps * 1e6), ck, sqrt(rn / an));
        free(a); free(q); free(rm); free(v); free(qrp);
    }
    return 0;
}
