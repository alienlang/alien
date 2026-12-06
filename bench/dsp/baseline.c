// bench/dsp/baseline.c -- C -O3 baseline arm for bench/dsp: 8th-order SOS IIR (TDF-II), 129-tap direct FIR,
// FFT overlap-add convolution with a 16,384-tap IR, and 44.1 kHz -> 48 kHz polyphase resampling followed by a
// 128-band mel spectrogram (1 thread, or 8 POSIX threads for the resample + mel stages).
// Usage: baseline <iir|fir|fftconv|resmel|resmel8> <data-dir> <reps>
// Reads the shared inputs written by bench/dsp/alien_arm.aln (raw little-endian doubles), times reps runs after
// one warm-up, prints "RESULT <workload> <median-ms> <checksum>" and writes out_c_<workload>.bin for parity checks.
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static const double PI = 3.14159265358979323846;

static double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1e3 + (double)ts.tv_nsec / 1e6;
}

static double *read_f64(const char *dir, const char *name, size_t *count) {
    char path[4096];
    snprintf(path, sizeof path, "%s/%s", dir, name);
    FILE *f = fopen(path, "rb");
    if (!f) { fprintf(stderr, "cannot open %s\n", path); exit(2); }
    fseek(f, 0, SEEK_END);
    long bytes = ftell(f);
    fseek(f, 0, SEEK_SET);
    size_t n = (size_t)bytes / 8;
    double *v = malloc((n ? n : 1) * sizeof(double));
    if (!v || fread(v, 8, n, f) != n) { fprintf(stderr, "short read %s\n", path); exit(2); }
    fclose(f);
    *count = n;
    return v;
}

static void write_f64(const char *dir, const char *name, const double *v, size_t n) {
    char path[4096];
    snprintf(path, sizeof path, "%s/%s", dir, name);
    FILE *f = fopen(path, "wb");
    if (!f || fwrite(v, 8, n, f) != n) { fprintf(stderr, "cannot write %s\n", path); exit(2); }
    fclose(f);
}

static int cmp_d(const void *a, const void *b) {
    double x = *(const double *)a, y = *(const double *)b;
    return (x > y) - (x < y);
}

// ---------------------------------------------------------------------------
// IIR and FIR
// ---------------------------------------------------------------------------

static void sosfilt(const double *sos, int ns, const double *x, double *y, size_t n) {
    memcpy(y, x, n * sizeof(double));
    for (int s = 0; s < ns; s++) {
        const double b0 = sos[6 * s], b1 = sos[6 * s + 1], b2 = sos[6 * s + 2];
        const double a1 = sos[6 * s + 4], a2 = sos[6 * s + 5];
        double z1 = 0.0, z2 = 0.0;
        for (size_t i = 0; i < n; i++) {
            const double xi = y[i];
            const double yi = b0 * xi + z1;
            z1 = b1 * xi - a1 * yi + z2;
            z2 = b2 * xi - a2 * yi;
            y[i] = yi;
        }
    }
}

// sum h[k] * x[j - k] for k in [k0, k1) with four accumulators (lanes k0 + 4q + r, remainder into s0), the
// summation order of exp.dsp's dot products.
static inline double dot4(const double *h, const double *x, long j, long k0, long k1) {
    double s0 = 0.0, s1 = 0.0, s2 = 0.0, s3 = 0.0;
    const long cnt = k1 - k0;
    if (cnt <= 0) return 0.0;
    const long k4 = k0 + (cnt - (cnt & 3));
    long k = k0;
    for (; k < k4; k += 4) {
        s0 += h[k] * x[j - k];
        s1 += h[k + 1] * x[j - k - 1];
        s2 += h[k + 2] * x[j - k - 2];
        s3 += h[k + 3] * x[j - k - 3];
    }
    for (; k < k1; k++) s0 += h[k] * x[j - k];
    return (s0 + s1) + (s2 + s3);
}

static void fir_filter(const double *h, size_t nt, const double *x, double *y, size_t n) {
    for (size_t j = 0; j < n; j++) y[j] = dot4(h, x, (long)j, 0, (long)(j + 1 < nt ? j + 1 : nt));
}

// ---------------------------------------------------------------------------
// Radix-2 complex FFT with real-FFT packing
// ---------------------------------------------------------------------------

typedef struct { int n; double *wr, *wi; int *rev; } Fft;

static Fft fft_plan(int n) {
    Fft p = { n, malloc(sizeof(double) * (size_t)(n / 2 + 1)), malloc(sizeof(double) * (size_t)(n / 2 + 1)),
              malloc(sizeof(int) * (size_t)n) };
    for (int k = 0; k < n / 2; k++) {
        p.wr[k] = cos(-2.0 * PI * k / n);
        p.wi[k] = sin(-2.0 * PI * k / n);
    }
    int bits = 0;
    while ((1 << bits) < n) bits++;
    for (int i = 0; i < n; i++) {
        int r = 0;
        for (int b = 0; b < bits; b++) r |= ((i >> b) & 1) << (bits - 1 - b);
        p.rev[i] = r;
    }
    return p;
}

static void fft_free(Fft *p) { free(p->wr); free(p->wi); free(p->rev); }

// In-place forward transform of (re, im) of length p->n.
static void fft_exec(const Fft *p, double *re, double *im) {
    const int n = p->n;
    for (int i = 0; i < n; i++) {
        const int r = p->rev[i];
        if (r > i) {
            double t = re[i]; re[i] = re[r]; re[r] = t;
            t = im[i]; im[i] = im[r]; im[r] = t;
        }
    }
    for (int len = 2; len <= n; len <<= 1) {
        const int half = len >> 1, step = n / len;
        for (int i = 0; i < n; i += len) {
            for (int k = 0; k < half; k++) {
                const double wr = p->wr[k * step], wi = p->wi[k * step];
                const int a = i + k, b = a + half;
                const double tr = re[b] * wr - im[b] * wi, ti = re[b] * wi + im[b] * wr;
                re[b] = re[a] - tr; im[b] = im[a] - ti;
                re[a] += tr; im[a] += ti;
            }
        }
    }
}

typedef struct { int n; Fft half; double *cr, *ci, *zr, *zi; } Rfft;

static Rfft rfft_plan(int n) {
    Rfft p = { n, fft_plan(n / 2), malloc(sizeof(double) * (size_t)(n / 2 + 1)), malloc(sizeof(double) * (size_t)(n / 2 + 1)),
               malloc(sizeof(double) * (size_t)(n / 2)), malloc(sizeof(double) * (size_t)(n / 2)) };
    for (int k = 0; k <= n / 2; k++) {
        p.cr[k] = cos(-2.0 * PI * k / n);
        p.ci[k] = sin(-2.0 * PI * k / n);
    }
    return p;
}

static void rfft_free(Rfft *p) { fft_free(&p->half); free(p->cr); free(p->ci); free(p->zr); free(p->zi); }

// Spectrum (or[0..m], oi[0..m]) of real x[0..n) with m = n / 2.
static void rfft_exec(Rfft *p, const double *x, double *or_, double *oi) {
    const int m = p->n / 2;
    for (int k = 0; k < m; k++) { p->zr[k] = x[2 * k]; p->zi[k] = x[2 * k + 1]; }
    fft_exec(&p->half, p->zr, p->zi);
    or_[0] = p->zr[0] + p->zi[0]; oi[0] = 0.0;
    or_[m] = p->zr[0] - p->zi[0]; oi[m] = 0.0;
    for (int k = 1; k < m; k++) {
        const double ar = p->zr[k], ai = p->zi[k], br = p->zr[m - k], bi = -p->zi[m - k];
        const double er = 0.5 * (ar + br), ei = 0.5 * (ai + bi);
        const double odr = 0.5 * (ai - bi), odi = -0.5 * (ar - br);
        const double wr = p->cr[k], wi = p->ci[k];
        or_[k] = er + wr * odr - wi * odi;
        oi[k] = ei + wr * odi + wi * odr;
    }
}

// Real signal x[0..n) from its half spectrum (sr, si)[0..m] (inverse of rfft_exec, scaled by 1/n).
static void irfft_exec(Rfft *p, const double *sr, const double *si, double *x) {
    const int m = p->n / 2;
    for (int k = 0; k < m; k++) {
        const double ar = sr[k], ai = si[k], br = sr[m - k], bi = -si[m - k];
        const double er = 0.5 * (ar + br), ei = 0.5 * (ai + bi);
        const double dr = 0.5 * (ar - br), di = 0.5 * (ai - bi);
        const double wr = p->cr[k], wi = -p->ci[k];
        const double odr = dr * wr - di * wi, odi = dr * wi + di * wr;
        p->zr[k] = er - odi;
        p->zi[k] = -(ei + odr);
    }
    fft_exec(&p->half, p->zr, p->zi);
    const double s = 1.0 / m;
    for (int k = 0; k < m; k++) { x[2 * k] = p->zr[k] * s; x[2 * k + 1] = -p->zi[k] * s; }
}

// ---------------------------------------------------------------------------
// Overlap-add convolution
// ---------------------------------------------------------------------------

static void fft_convolve(const double *x, size_t n, const double *h, size_t k, double *y) {
    int m = 1;
    while ((size_t)m < 4 * k) m <<= 1;
    const size_t l = (size_t)m - k + 1, total = n + k - 1;
    Rfft p = rfft_plan(m);
    double *buf = calloc((size_t)m, sizeof(double)), *hr = malloc(sizeof(double) * (size_t)(m / 2 + 1)),
           *hi = malloc(sizeof(double) * (size_t)(m / 2 + 1)), *xr = malloc(sizeof(double) * (size_t)(m / 2 + 1)),
           *xi = malloc(sizeof(double) * (size_t)(m / 2 + 1)), *yb = malloc(sizeof(double) * (size_t)m);
    memcpy(buf, h, k * sizeof(double));
    rfft_exec(&p, buf, hr, hi);
    memset(y, 0, total * sizeof(double));
    for (size_t start = 0; start < n; start += l) {
        const size_t cnt = start + l < n ? l : n - start;
        memset(buf, 0, sizeof(double) * (size_t)m);
        memcpy(buf, x + start, cnt * sizeof(double));
        rfft_exec(&p, buf, xr, xi);
        for (int b = 0; b <= m / 2; b++) {
            const double r = xr[b] * hr[b] - xi[b] * hi[b], i = xr[b] * hi[b] + xi[b] * hr[b];
            xr[b] = r; xi[b] = i;
        }
        irfft_exec(&p, xr, xi, yb);
        const size_t keep = start + (size_t)m < total ? (size_t)m : total - start;
        for (size_t i = 0; i < keep; i++) y[start + i] += yb[i];
    }
    free(buf); free(hr); free(hi); free(xr); free(xi); free(yb);
    rfft_free(&p);
}

// ---------------------------------------------------------------------------
// Polyphase resampling and mel spectrogram
// ---------------------------------------------------------------------------

typedef struct {
    const double *x; size_t n_in; int up, down; long pre; double **ph; int *plen;
    double *y; size_t k0, k1;
} ResJob;

static void *res_worker(void *arg) {
    ResJob *j = arg;
    for (size_t k = j->k0; k < j->k1; k++) {
        const long q = ((long)k + j->pre) * j->down, ip = q / j->up;
        const int p = (int)(q % j->up);
        const double *h = j->ph[p];
        long t0 = ip >= (long)j->n_in ? ip - (long)j->n_in + 1 : 0, tn = ip + 1 < j->plen[p] ? ip + 1 : j->plen[p];
        j->y[k] = dot4(h, j->x, ip, t0, tn);
    }
    return NULL;
}

typedef struct {
    const double *sig, *win, *fb; const int *lo, *hi; int nfft, hop, nb, nm; double *out; int f0, f1;
} MelJob;

static void *mel_worker(void *arg) {
    MelJob *j = arg;
    Rfft p = rfft_plan(j->nfft);
    double *seg = malloc(sizeof(double) * (size_t)j->nfft), *sr = malloc(sizeof(double) * (size_t)j->nb),
           *si = malloc(sizeof(double) * (size_t)j->nb), *pw = malloc(sizeof(double) * (size_t)j->nb);
    for (int f = j->f0; f < j->f1; f++) {
        const double *s = j->sig + (size_t)f * (size_t)j->hop;
        for (int i = 0; i < j->nfft; i++) seg[i] = s[i] * j->win[i];
        rfft_exec(&p, seg, sr, si);
        for (int b = 0; b < j->nb; b++) pw[b] = sr[b] * sr[b] + si[b] * si[b];
        for (int m = 0; m < j->nm; m++) {
            const double *row = j->fb + (size_t)m * (size_t)j->nb;
            double acc = 0.0;
            for (int b = j->lo[m]; b < j->hi[m]; b++) acc += row[b] * pw[b];
            j->out[(size_t)f * (size_t)j->nm + (size_t)m] = acc;
        }
    }
    free(seg); free(sr); free(si); free(pw);
    rfft_free(&p);
    return NULL;
}

typedef struct {
    const double *x; size_t n; const double *hp; size_t lhp; int up, down; long pre; size_t n_out;
    const double *win, *fb; int nfft, hop, nm;
} ResMel;

static double *resmel(const ResMel *r, int threads, size_t *out_len) {
    double **ph = malloc(sizeof(double *) * (size_t)r->up);
    int *plen = malloc(sizeof(int) * (size_t)r->up);
    for (int p = 0; p < r->up; p++) {
        plen[p] = (size_t)p < r->lhp ? (int)((r->lhp - 1 - (size_t)p) / (size_t)r->up + 1) : 0;
        ph[p] = malloc(sizeof(double) * (size_t)(plen[p] ? plen[p] : 1));
        for (int t = 0; t < plen[p]; t++) ph[p][t] = r->hp[p + (size_t)t * (size_t)r->up];
    }
    double *y = malloc(sizeof(double) * r->n_out);
    pthread_t tid[64];
    ResJob rj[64];
    for (int t = 0; t < threads; t++) {
        rj[t] = (ResJob){ r->x, r->n, r->up, r->down, r->pre, ph, plen, y, r->n_out * (size_t)t / (size_t)threads,
                          r->n_out * (size_t)(t + 1) / (size_t)threads };
        if (threads > 1) pthread_create(&tid[t], NULL, res_worker, &rj[t]); else res_worker(&rj[t]);
    }
    if (threads > 1) for (int t = 0; t < threads; t++) pthread_join(tid[t], NULL);
    const int pad = r->nfft / 2, nb = pad + 1;
    const size_t m = r->n_out + (size_t)(2 * pad);
    const int frames = (int)(1 + (m - (size_t)r->nfft) / (size_t)r->hop);
    double *sig = calloc(m, sizeof(double));
    memcpy(sig + pad, y, r->n_out * sizeof(double));
    int *lo = malloc(sizeof(int) * (size_t)r->nm), *hi = malloc(sizeof(int) * (size_t)r->nm);
    for (int b = 0; b < r->nm; b++) {
        const double *row = r->fb + (size_t)b * (size_t)nb;
        int a = 0, z = nb - 1;
        while (a < nb && row[a] == 0.0) a++;
        while (z >= a && row[z] == 0.0) z--;
        lo[b] = a; hi[b] = z + 1 > a ? z + 1 : a;
    }
    double *out = malloc(sizeof(double) * (size_t)frames * (size_t)r->nm);
    MelJob mj[64];
    for (int t = 0; t < threads; t++) {
        mj[t] = (MelJob){ sig, r->win, r->fb, lo, hi, r->nfft, r->hop, nb, r->nm, out, frames * t / threads,
                          frames * (t + 1) / threads };
        if (threads > 1) pthread_create(&tid[t], NULL, mel_worker, &mj[t]); else mel_worker(&mj[t]);
    }
    if (threads > 1) for (int t = 0; t < threads; t++) pthread_join(tid[t], NULL);
    for (int p = 0; p < r->up; p++) free(ph[p]);
    free(ph); free(plen); free(y); free(sig); free(lo); free(hi);
    *out_len = (size_t)frames * (size_t)r->nm;
    return out;
}

int main(int argc, char **argv) {
    if (argc < 4) { fprintf(stderr, "usage: baseline <workload> <dir> <reps>\n"); return 2; }
    const char *wl = argv[1], *dir = argv[2];
    const int reps = atoi(argv[3]) > 0 ? atoi(argv[3]) : 1;
    size_t n, ns, nt, nk, nh, nw, nf, np;
    double *x = read_f64(dir, "x.bin", &n), *sos = read_f64(dir, "sos.bin", &ns), *fir = read_f64(dir, "fir.bin", &nt);
    double *ir = read_f64(dir, "ir.bin", &nk), *hp = read_f64(dir, "hq.bin", &nh), *win = read_f64(dir, "win.bin", &nw);
    double *fb = read_f64(dir, "melfb.bin", &nf), *par = read_f64(dir, "params.bin", &np);
    ResMel rm = { x, n, hp, nh, (int)par[0], (int)par[1], (long)par[2], (size_t)par[3], win, fb, (int)nw, 512, (int)par[4] };
    double *times = malloc(sizeof(double) * (size_t)reps), *out = NULL;
    size_t out_len = 0;
    for (int r = -1; r < reps; r++) {
        free(out);
        const double t0 = now_ms();
        if (strcmp(wl, "iir") == 0) { out = malloc(n * sizeof(double)); out_len = n; sosfilt(sos, (int)(ns / 6), x, out, n); }
        else if (strcmp(wl, "fir") == 0) { out = malloc(n * sizeof(double)); out_len = n; fir_filter(fir, nt, x, out, n); }
        else if (strcmp(wl, "fftconv") == 0) { out_len = n + nk - 1; out = malloc(out_len * sizeof(double)); fft_convolve(x, n, ir, nk, out); }
        else if (strcmp(wl, "resmel") == 0) out = resmel(&rm, 1, &out_len);
        else if (strcmp(wl, "resmel8") == 0) out = resmel(&rm, 8, &out_len);
        else { fprintf(stderr, "unknown workload %s\n", wl); return 2; }
        const double t1 = now_ms();
        if (r >= 0) times[r] = t1 - t0;
    }
    qsort(times, (size_t)reps, sizeof(double), cmp_d);
    double sum = 0.0;
    for (size_t i = 0; i < out_len; i++) sum += out[i];
    char name[256];
    snprintf(name, sizeof name, "out_c_%s.bin", wl);
    write_f64(dir, name, out, out_len);
    printf("RESULT %s %.3f %.17g\n", wl, times[reps / 2], sum);
    free(out); free(times); free(x); free(sos); free(fir); free(ir); free(hp); free(win); free(fb); free(par);
    return 0;
}
