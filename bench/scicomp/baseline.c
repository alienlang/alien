/* bench/scicomp/baseline.c -- C -O3 baseline for the exp.sparse / exp.ode / exp.interp benchmark.
 * Build: gcc -O3 -march=native -std=c11 -fopenmp baseline.c -o baseline -lm
 * Usage: ./baseline <workload> <reps>
 * Mirrors bench/scicomp/bench_scicomp.aln: same inputs, algorithms, step controllers and checksums. */
#define _POSIX_C_SOURCE 199309L
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e9 + (double)ts.tv_nsec;
}

static void emit(const char *name, double ns, int reps, double ck, double res) {
  printf("WORKLOAD %s MS %.6f CHECKSUM %.17g RESIDUAL %.17g\n", name, ns / (reps * 1e6), ck, res);
}

/* ---------------- CSR Poisson 2D ---------------- */
typedef struct { int n; int nnz; int *p; int *ind; double *dat; } Csr;

static Csr poisson(int nx, int ny) {
  Csr a;
  int n = nx * ny;
  a.n = n;
  a.nnz = 5 * n - 2 * (nx + ny);
  a.p = malloc(sizeof(int) * (n + 1));
  a.ind = malloc(sizeof(int) * a.nnz);
  a.dat = malloc(sizeof(double) * a.nnz);
  int w = 0;
  for (int k = 0; k < n; k++) {
    int i = k / ny, j = k % ny;
    a.p[k] = w;
    if (i > 0) { a.ind[w] = k - ny; a.dat[w++] = -1.0; }
    if (j > 0) { a.ind[w] = k - 1; a.dat[w++] = -1.0; }
    a.ind[w] = k; a.dat[w++] = 4.0;
    if (j < ny - 1) { a.ind[w] = k + 1; a.dat[w++] = -1.0; }
    if (i < nx - 1) { a.ind[w] = k + ny; a.dat[w++] = -1.0; }
  }
  a.p[n] = w;
  return a;
}

static void csr_free(Csr *a) { free(a->p); free(a->ind); free(a->dat); }

static void spmv(const Csr *a, const double *x, double *y) {
  for (int i = 0; i < a->n; i++) {
    double s = 0.0;
    for (int k = a->p[i]; k < a->p[i + 1]; k++) s += a->dat[k] * x[a->ind[k]];
    y[i] = s;
  }
}

static void spmv_par(const Csr *a, const double *x, double *y) {
#pragma omp parallel for num_threads(8) schedule(static)
  for (int i = 0; i < a->n; i++) {
    double s = 0.0;
    for (int k = a->p[i]; k < a->p[i + 1]; k++) s += a->dat[k] * x[a->ind[k]];
    y[i] = s;
  }
}

static double dot(const double *a, const double *b, int n) {
  double s = 0.0;
  for (int i = 0; i < n; i++) s += a[i] * b[i];
  return s;
}

/* Jacobi PCG returning iterations; x must be zeroed. */
static int pcg(const Csr *a, const double *b, double *x, double rtol, int maxit) {
  int n = a->n;
  double *r = malloc(sizeof(double) * n), *z = malloc(sizeof(double) * n), *p = malloc(sizeof(double) * n),
         *q = malloc(sizeof(double) * n), *dinv = malloc(sizeof(double) * n);
  for (int i = 0; i < n; i++) {
    double d = 0.0;
    for (int k = a->p[i]; k < a->p[i + 1]; k++) if (a->ind[k] == i) d = a->dat[k];
    dinv[i] = 1.0 / d;
  }
  memcpy(r, b, sizeof(double) * n);
  double thresh = rtol * sqrt(dot(b, b, n));
  int it = 0;
  if (sqrt(dot(r, r, n)) > thresh) {
    for (int i = 0; i < n; i++) z[i] = dinv[i] * r[i];
    double rz = dot(r, z, n);
    memcpy(p, z, sizeof(double) * n);
    while (it < maxit) {
      spmv(a, p, q);
      double pq = dot(p, q, n);
      double alpha = rz / pq;
      for (int i = 0; i < n; i++) x[i] += alpha * p[i];
      for (int i = 0; i < n; i++) r[i] -= alpha * q[i];
      double rn = sqrt(dot(r, r, n));
      it++;
      if (!(rn > thresh)) break;
      for (int i = 0; i < n; i++) z[i] = dinv[i] * r[i];
      double rz1 = dot(r, z, n);
      double beta = rz1 / rz;
      for (int i = 0; i < n; i++) p[i] = z[i] + beta * p[i];
      rz = rz1;
    }
  }
  free(r); free(z); free(p); free(q); free(dinv);
  return it;
}

static void run_pcg(int reps) {
  Csr a = poisson(200, 200);
  int n = a.n;
  double *b = malloc(sizeof(double) * n), *x = calloc(n, sizeof(double)), *res = malloc(sizeof(double) * n);
  for (int i = 0; i < n; i++) b[i] = 1.0;
  int it = pcg(&a, b, x, 1e-10, 10000);
  double t0 = now_ns();
  for (int k = 0; k < reps; k++) { memset(x, 0, sizeof(double) * n); it = pcg(&a, b, x, 1e-10, 10000); }
  double t1 = now_ns();
  spmv(&a, x, res);
  double rr = 0.0, sx = 0.0;
  for (int i = 0; i < n; i++) { rr += (b[i] - res[i]) * (b[i] - res[i]); sx += x[i]; }
  emit("pcg_poisson200", t1 - t0, reps, sx + it, sqrt(rr) / 200.0);
  free(b); free(x); free(res); csr_free(&a);
}

static void run_spmv(const char *name, int par, int reps) {
  Csr a = poisson(200, 200);
  int n = a.n;
  double *x = malloc(sizeof(double) * n), *y = malloc(sizeof(double) * n);
  for (int k = 0; k < n; k++) x[k] = 1.0 + 0.1 * (double)(k % 7);
  for (int k = 0; k < 10; k++) { if (par) spmv_par(&a, x, y); else spmv(&a, x, y); }
  double acc = 0.0;
  double t0 = now_ns();
  for (long k = 100L * reps; k > 0; k--) {
    if (par) spmv_par(&a, x, y); else spmv(&a, x, y);
    acc += y[(k * 7919) % 40000];
  }
  double t1 = now_ns();
  spmv(&a, x, y);
  double s = 0.0;
  for (int i = 0; i < n; i++) s += y[i];
  emit(name, t1 - t0, reps, acc + s, 0.0);
  free(x); free(y); csr_free(&a);
}

/* ---------------- shared ODE helpers (scipy.integrate conventions) ---------------- */
typedef void (*Rhs)(double t, const double *y, double *f);

static double rms_scaled(const double *v, const double *s, int n) {
  double acc = 0.0;
  for (int i = 0; i < n; i++) { double q = v[i] / s[i]; acc += q * q; }
  return sqrt(acc) / sqrt((double)n);
}

static double maxf(double a, double b) { return a > b ? a : b; }
static double minf(double a, double b) { return a < b ? a : b; }

static double select_initial_step(Rhs f, double t0, const double *y0, double t1, const double *f0, int n,
                                  double order, double rtol, double atol) {
  double scale[8], y1[8], f1[8], df[8];
  double span = fabs(t1 - t0);
  for (int i = 0; i < n; i++) scale[i] = atol + maxf(fabs(y0[i]), fabs(y0[i])) * rtol;
  double d0 = rms_scaled(y0, scale, n), d1 = rms_scaled(f0, scale, n);
  double h0 = (d0 < 1e-5 || d1 < 1e-5) ? 1e-6 : 0.01 * (d0 / d1);
  h0 = minf(h0, span);
  for (int i = 0; i < n; i++) y1[i] = h0 * f0[i] + y0[i];
  f(t0 + h0, y1, f1);
  for (int i = 0; i < n; i++) df[i] = f1[i] - f0[i];
  double d2 = rms_scaled(df, scale, n) / h0;
  double h1 = (!(d1 > 1e-15) && !(d2 > 1e-15)) ? maxf(1e-6, h0 * 0.001) : pow(0.01 / maxf(d1, d2), 1.0 / (order + 1.0));
  return minf(minf(minf(100.0 * h0, h1), span), INFINITY);
}

static double err_norm(const double *e, const double *y, const double *y1, int n, double rtol, double atol) {
  double s[8];
  for (int i = 0; i < n; i++) s[i] = atol + maxf(fabs(y[i]), fabs(y1[i])) * rtol;
  return rms_scaled(e, s, n);
}

static double min_step(double t) {
  double u = fabs(t) * 2.220446049250313e-16;
  return 10.0 * (u > 4.9406564584124654e-324 ? u : 4.9406564584124654e-324);
}

/* ---------------- RODAS3 (mirrors lib/exp/ode_stiff.aln) ---------------- */
static double cbrt_newton(double x) {
  double g = 1.0;
  for (;;) {
    if (x > 8.0 * (g * (g * g))) g *= 2.0;
    else if (x < 0.125 * (g * (g * g))) g *= 0.5;
    else break;
  }
  for (int i = 0; i < 8; i++) g = (2.0 * g + x / (g * g)) / 3.0;
  return g;
}

static void vdp(double t, const double *y, double *f) {
  (void)t;
  f[0] = y[1];
  f[1] = 1000.0 * ((1.0 - y[0] * y[0]) * y[1]) - y[0];
}

static void vdp_jac(double t, const double *y, double *j) {
  (void)t;
  j[0] = 0.0; j[1] = 1.0; j[2] = -2000.0 * (y[0] * y[1]) - 1.0; j[3] = 1000.0 * (1.0 - y[0] * y[0]);
}

/* 2x2 partial-pivoting LU of m (row-major) into lu + piv; returns 0 when singular. */
static int lu2(const double *m, double *lu, int *piv) {
  double a00 = m[0], a01 = m[1], a10 = m[2], a11 = m[3];
  if (fabs(a10) > fabs(a00)) { piv[0] = 1; piv[1] = 0; double t0 = a00, t1 = a01; a00 = a10; a01 = a11; a10 = t0; a11 = t1; }
  else { piv[0] = 0; piv[1] = 1; }
  if (a00 == 0.0) return 0;
  double l = a10 / a00;
  double u11 = a11 - l * a01;
  if (u11 == 0.0) return 0;
  lu[0] = a00; lu[1] = a01; lu[2] = l; lu[3] = u11;
  return 1;
}

static void lu2_solve(const double *lu, const int *piv, const double *b, double *x) {
  double z0 = b[piv[0]];
  double z1 = b[piv[1]] - lu[2] * z0;
  x[1] = z1 / lu[3];
  x[0] = (z0 - lu[1] * x[1]) / lu[0];
}

typedef struct { double y0; long naccept; } VdpOut;

static VdpOut rodas3_vdp(void) {
  const int n = 2;
  double t = 0.0, t1 = 3000.0, rtol = 1e-6, atol = 1e-9;
  double y[2] = {2.0, 0.0}, f0[2], jm[2 * 2], dfdt[2] = {0.0, 0.0}, ft[2];
  vdp(t, y, f0);
  double h = select_initial_step(vdp, t, y, t1, f0, n, 2.0, rtol, atol);
  int rej_last = 0, rej_more = 0, has_j = 0;
  long nacc = 0;
  while (t < t1) {
    double mins = min_step(t);
    double habs0 = h;
    if (!(habs0 > mins)) break;
    if (!has_j) {
      vdp_jac(t, y, jm);
      double dt = 1.4901161193847656e-08 * maxf(1e-5, fabs(t));
      double dte = (t + dt) - t;
      vdp(t + dte, y, ft);
      for (int i = 0; i < n; i++) dfdt[i] = (ft[i] - f0[i]) * (1.0 / dte);
      has_j = 1;
    }
    double tn = t + habs0;
    if (tn > t1) tn = t1;
    double hh = tn - t;
    h = fabs(hh);
    double m[4], lu[4];
    int piv[2];
    for (int i = 0; i < 4; i++) m[i] = jm[i] * -1.0;
    m[0] += 1.0 / (hh * 0.5);
    m[3] += 1.0 / (hh * 0.5);
    if (!lu2(m, lu, piv)) { h *= rej_more ? 0.1 : 0.5; rej_more = rej_last; rej_last = 1; continue; }
    double hi = 1.0 / hh, rhs[2], k1[2], k2[2], k3[2], k4[2], y3[2], y4[2], f3[2], f4[2], yn[2];
    for (int i = 0; i < n; i++) rhs[i] = (hh * 0.5) * dfdt[i] + f0[i];
    lu2_solve(lu, piv, rhs, k1);
    for (int i = 0; i < n; i++) rhs[i] = (hh * 1.5) * dfdt[i] + ((4.0 * hi) * k1[i] + f0[i]);
    lu2_solve(lu, piv, rhs, k2);
    for (int i = 0; i < n; i++) y3[i] = 2.0 * k1[i] + y[i];
    vdp(t + hh, y3, f3);
    for (int i = 0; i < n; i++) rhs[i] = (-hi) * k2[i] + (hi * k1[i] + f3[i]);
    lu2_solve(lu, piv, rhs, k3);
    for (int i = 0; i < n; i++) y4[i] = 1.0 * k3[i] + (2.0 * k1[i] + y[i]);
    vdp(t + hh, y4, f4);
    for (int i = 0; i < n; i++) rhs[i] = ((-8.0 / 3.0) * hi) * k3[i] + ((-hi) * k2[i] + (hi * k1[i] + f4[i]));
    lu2_solve(lu, piv, rhs, k4);
    for (int i = 0; i < n; i++) yn[i] = 1.0 * k4[i] + y4[i];
    double err = maxf(1e-10, err_norm(k4, y, yn, n, rtol, atol));
    if (isfinite(err) && !(err > 1.0)) {
      double fn[2];
      vdp(tn, yn, fn);
      double fac = minf(6.0, maxf(0.2, 0.9 / cbrt_newton(err)));
      double hn0 = h * fac;
      double hn = rej_last ? minf(hn0, h) : hn0;
      t = tn; y[0] = yn[0]; y[1] = yn[1]; f0[0] = fn[0]; f0[1] = fn[1];
      h = hn; rej_last = 0; rej_more = 0; has_j = 0; nacc++;
    } else {
      double fac = isfinite(err) ? maxf(0.2, 0.9 / cbrt_newton(err)) : 0.2;
      h *= rej_more ? 0.1 : fac;
      rej_more = rej_last; rej_last = 1;
    }
  }
  VdpOut o = {y[0], nacc};
  return o;
}

static void run_vdp(int reps) {
  VdpOut o = rodas3_vdp();
  double t0 = now_ns();
  for (int k = 0; k < reps; k++) o = rodas3_vdp();
  double t1 = now_ns();
  emit("vdp_rodas3", t1 - t0, reps, o.y0 + 1e-6 * (double)o.naccept, 0.0);
}

/* ---------------- Dormand-Prince RK45, scipy controller (mirrors lib/exp/ode_rk.aln, beta = 0) ---------------- */
static void lorenz(double t, const double *y, double *f) {
  (void)t;
  f[0] = 10.0 * (y[1] - y[0]);
  f[1] = y[0] * (28.0 - y[2]) - y[1];
  f[2] = y[0] * y[1] - (8.0 / 3.0) * y[2];
}

static const double RA[5][5] = {
  {1.0 / 5.0},
  {3.0 / 40.0, 9.0 / 40.0},
  {44.0 / 45.0, -56.0 / 15.0, 32.0 / 9.0},
  {19372.0 / 6561.0, -25360.0 / 2187.0, 64448.0 / 6561.0, -212.0 / 729.0},
  {9017.0 / 3168.0, -355.0 / 33.0, 46732.0 / 5247.0, 49.0 / 176.0, -5103.0 / 18656.0}};
static const double RB[6] = {35.0 / 384.0, 0.0, 500.0 / 1113.0, 125.0 / 192.0, -2187.0 / 6784.0, 11.0 / 84.0};
static const double RC[6] = {0.0, 1.0 / 5.0, 3.0 / 10.0, 4.0 / 5.0, 8.0 / 9.0, 1.0};
static const double RE[7] = {-71.0 / 57600.0, 0.0, 71.0 / 16695.0, -71.0 / 1920.0, 17253.0 / 339200.0, -22.0 / 525.0, 1.0 / 40.0};

typedef struct { double y[3]; long naccept; } RkOut;

static RkOut rk45(Rhs f, const double *y0, double t1, double rtol, double atol) {
  const int n = 3;
  double t = 0.0, y[3], fy[3], k[7][3], ys[3], yn[3], e[3];
  memcpy(y, y0, sizeof(y));
  f(t, y, fy);
  double habs = select_initial_step(f, t, y, t1, fy, n, 4.0, rtol, atol);
  int rejected = 0;
  long nacc = 0;
  while (t < t1) {
    double mins = min_step(t);
    if (!rejected) { if (habs > INFINITY) habs = INFINITY; else if (habs < mins) habs = mins; }
    if (habs < mins) break;
    double tn = t + habs;
    if (tn > t1) tn = t1;
    double h = tn - t;
    memcpy(k[0], fy, sizeof(fy));
    for (int s = 1; s <= 5; s++) {
      double acc[3] = {0.0, 0.0, 0.0};
      for (int j = 0; j < s; j++) for (int i = 0; i < n; i++) acc[i] = RA[s - 1][j] * k[j][i] + acc[i];
      for (int i = 0; i < n; i++) ys[i] = y[i] + acc[i] * h;
      f(t + RC[s] * h, ys, k[s]);
    }
    double acc[3] = {0.0, 0.0, 0.0};
    for (int j = 0; j < 6; j++) if (RB[j] != 0.0) for (int i = 0; i < n; i++) acc[i] = RB[j] * k[j][i] + acc[i];
    for (int i = 0; i < n; i++) yn[i] = h * acc[i] + y[i];
    f(t + h, yn, k[6]);
    double ea[3] = {0.0, 0.0, 0.0};
    for (int j = 0; j < 7; j++) if (RE[j] != 0.0) for (int i = 0; i < n; i++) ea[i] = RE[j] * k[j][i] + ea[i];
    for (int i = 0; i < n; i++) e[i] = ea[i] * h;
    double err = err_norm(e, y, yn, n, rtol, atol);
    double ah = fabs(h);
    if (err < 1.0) {
      double fac = err == 0.0 ? 10.0 : minf(10.0, 0.9 * pow(err, -0.2));
      if (rejected) fac = minf(1.0, fac);
      t = tn; memcpy(y, yn, sizeof(y)); memcpy(fy, k[6], sizeof(fy));
      habs = ah * fac; rejected = 0; nacc++;
    } else {
      habs = ah * (isfinite(err) ? maxf(0.2, 0.9 * pow(err, -0.2)) : 0.2);
      rejected = 1;
    }
  }
  RkOut o;
  memcpy(o.y, y, sizeof(y));
  o.naccept = nacc;
  return o;
}

static double lorenz_batch(long *steps) {
  double acc = 0.0;
  *steps = 0;
  for (int k = 0; k < 20; k++) {
    double y0[3] = {1.0 + 0.01 * (double)k, 1.0, 1.0};
    RkOut o = rk45(lorenz, y0, 20.0, 1e-9, 1e-12);
    acc += (o.y[0] + o.y[1]) + o.y[2];
    *steps += o.naccept;
  }
  return acc;
}

static void run_lorenz(int reps) {
  long steps;
  double ck = lorenz_batch(&steps);
  double t0 = now_ns();
  for (int k = 0; k < reps; k++) ck = lorenz_batch(&steps);
  double t1 = now_ns();
  emit("lorenz_rk45", t1 - t0, reps, ck + 1e-6 * (double)steps, 0.0);
}

/* ---------------- not-a-knot cubic spline (mirrors lib/exp/interp_spline.aln) ---------------- */
static void spline_build(const double *x, const double *y, int n, double *c) {
  int m = n - 1;
  double *dx = malloc(sizeof(double) * m), *sl = malloc(sizeof(double) * m), *sub = malloc(sizeof(double) * n),
         *dg = malloc(sizeof(double) * n), *sup = malloc(sizeof(double) * n), *rhs = malloc(sizeof(double) * n),
         *d = malloc(sizeof(double) * n);
  for (int i = 0; i < m; i++) dx[i] = x[i + 1] - x[i];
  for (int i = 0; i < m; i++) sl[i] = (y[i + 1] - y[i]) / dx[i];
  for (int i = 1; i < n - 1; i++) {
    double h0 = dx[i - 1], h1 = dx[i];
    sub[i] = h1; dg[i] = 2.0 * (h0 + h1); sup[i] = h0;
    rhs[i] = 3.0 * (h1 * sl[i - 1] + h0 * sl[i]);
  }
  double h0 = dx[0], h1 = dx[1], dd = x[2] - x[0];
  dg[0] = h1; sup[0] = dd; rhs[0] = (((h0 + 2.0 * dd) * h1) * sl[0] + (h0 * h0) * sl[1]) / dd;
  double hl = dx[n - 2], hp = dx[n - 3], de = x[n - 1] - x[n - 3];
  dg[n - 1] = hp; sub[n - 1] = de; rhs[n - 1] = ((hl * hl) * sl[n - 3] + ((2.0 * de + hl) * hp) * sl[n - 2]) / de;
  for (int i = 1; i < n; i++) {
    double w = sub[i] / dg[i - 1];
    dg[i] = dg[i] - w * sup[i - 1];
    rhs[i] = rhs[i] - w * rhs[i - 1];
  }
  d[n - 1] = rhs[n - 1] / dg[n - 1];
  for (int i = n - 2; i >= 0; i--) d[i] = (rhs[i] - sup[i] * d[i + 1]) / dg[i];
  for (int i = 0; i < m; i++) {
    double h = dx[i], s = sl[i], di = d[i];
    double tt = ((di + d[i + 1]) - 2.0 * s) / h;
    c[4 * i] = tt / h; c[4 * i + 1] = (s - di) / h - tt; c[4 * i + 2] = di; c[4 * i + 3] = y[i];
  }
  free(dx); free(sl); free(sub); free(dg); free(sup); free(rhs); free(d);
}

static int find_interval(const double *x, int n, double v, int hint) {
  if (!(v < x[n - 1])) return n - 2;
  if (v < x[0]) return 0;
  if (hint >= 0 && hint < n - 1 && !(v < x[hint])) {
    if (v < x[hint + 1]) return hint;
    if (hint + 1 < n - 1 && v < x[hint + 2]) return hint + 1;
  }
  int lo = 0, hi = n - 2;
  while (lo < hi) { int mid = lo + (hi - lo + 1) / 2; if (x[mid] > v) hi = mid - 1; else lo = mid; }
  return lo;
}

static void run_spline(int reps) {
  int n = 100000, mq = 500000;
  double *x = malloc(sizeof(double) * n), *y = malloc(sizeof(double) * n), *q = malloc(sizeof(double) * mq),
         *c = malloc(sizeof(double) * 4 * (n - 1)), *out = malloc(sizeof(double) * mq);
  for (int i = 0; i < n; i++) {
    x[i] = (double)i + (0.25 * (double)((7919L * i) % 13)) / 13.0;
    y[i] = 0.01 * (double)(i % 97) + 0.003 * (double)((31L * i) % 89);
  }
  for (int j = 0; j < mq; j++) q[j] = x[0] + ((x[n - 1] - x[0]) * (double)j) / (double)mq;
  double ck = 0.0;
  double t0 = 0.0;
  for (int r = -1; r < reps; r++) {
    if (r == 0) t0 = now_ns();
    spline_build(x, y, n, c);
    int hint = 0;
    for (int j = 0; j < mq; j++) {
      int i = find_interval(x, n, q[j], hint);
      hint = i;
      double s = q[j] - x[i];
      const double *ci = c + 4 * i;
      out[j] = ((ci[0] * s + ci[1]) * s + ci[2]) * s + ci[3];
    }
    double sum = 0.0;
    for (int j = 0; j < mq; j++) sum += out[j];
    ck = sum;
  }
  double t1 = now_ns();
  emit("spline_100k", t1 - t0, reps, ck, 0.0);
  free(x); free(y); free(q); free(c); free(out);
}

/* ---------------- adaptive GK15 (mirrors lib/exp/interp_quad.aln) ---------------- */
static const double XGK[8] = {0.991455371120812639206854697526329, 0.949107912342758524526189684047851,
                              0.864864423359769072789712788640926, 0.741531185599394439863864773280788,
                              0.586087235467691130294144845693013, 0.405845151377397166906606412076961,
                              0.207784955007898467600689403773245, 0.0};
static const double WGK[8] = {0.022935322010529224963732008058970, 0.063092092629978553290700663189204,
                              0.104790010322250183839876322541518, 0.140653259715525918745189590510238,
                              0.169004726639267902826583426598550, 0.190350578064785409913256402421014,
                              0.204432940075298892414161999234649, 0.209482141084727828012999174891714};
static const double WG[4] = {0.129484966168869693270611432679082, 0.279705391489276667901467771423780,
                             0.381830050505118944950369775488975, 0.417959183673469387755102040816327};

static double qc;
static double integrand(double x) { return 1.0 / (1.0 + qc * (x * x)) + sqrt(x); }

static void gk15(double a, double b, double *val, double *err) {
  double c = 0.5 * (a + b), h = 0.5 * (b - a), dh = fabs(h), fc = integrand(c);
  double resk = fc * WGK[7], resg = fc * WG[3], resabs = fabs(fc * WGK[7]), fm[7], fp[7];
  for (int k = 0; k < 7; k++) {
    double absc = h * XGK[k], f1 = integrand(c - absc), f2 = integrand(c + absc), fs = f1 + f2;
    resk += WGK[k] * fs;
    if (k % 2 == 1) resg += WG[k / 2] * fs;
    resabs += WGK[k] * (fabs(f1) + fabs(f2));
    fm[k] = f1; fp[k] = f2;
  }
  double mean = resk * 0.5, asc = WGK[7] * fabs(fc - mean);
  for (int k = 0; k < 7; k++) asc += WGK[k] * (fabs(fm[k] - mean) + fabs(fp[k] - mean));
  double resasc = dh * asc;
  resabs = dh * resabs;
  double e0 = fabs((resk - resg) * h), e1 = e0;
  if (resasc != 0.0 && e0 != 0.0) { double q = (200.0 * e0) / resasc; e1 = resasc * (q < 1.0 ? q * sqrt(q) : 1.0); }
  if (resabs > 2.2250738585072014e-308 / (50.0 * 2.220446049250313e-16)) {
    double fl = (50.0 * 2.220446049250313e-16) * resabs;
    if (fl > e1) e1 = fl;
  }
  *val = resk * h;
  *err = e1;
}

/* Max-error heap of {a, b, value, error} records with running totals (mirrors lib/exp/interp_quad.aln). */
typedef struct { double a, b, v, e; } Seg;

static void seg_swap(Seg *h, int i, int j) { Seg t = h[i]; h[i] = h[j]; h[j] = t; }

static double quad(double a, double b, double eps, int limit) {
  Seg h[256];
  int n = 1;
  h[0].a = a; h[0].b = b; gk15(a, b, &h[0].v, &h[0].e);
  double val = h[0].v, err = h[0].e;
  for (;;) {
    double tol = eps * fabs(val) > eps ? eps * fabs(val) : eps;
    if (!(err > tol) || n >= limit) break;
    double lo = h[0].a, hi = h[0].b, wv = h[0].v, we = h[0].e, mid = 0.5 * (lo + hi);
    if (!(mid > lo) || !(mid < hi) || we == 0.0) break;
    Seg l = {lo, mid, 0.0, 0.0}, r = {mid, hi, 0.0, 0.0};
    gk15(lo, mid, &l.v, &l.e);
    gk15(mid, hi, &r.v, &r.e);
    h[0] = l;
    for (int i = 0;;) {
      int c1 = 2 * i + 1, c2 = c1 + 1;
      int c = (c2 < n && h[c2].e > h[c1].e) ? c2 : c1;
      if (c < n && h[c].e > h[i].e) { seg_swap(h, i, c); i = c; } else break;
    }
    h[n] = r;
    for (int i = n; i > 0;) {
      int p = (i - 1) / 2;
      if (h[p].e < h[i].e) { seg_swap(h, i, p); i = p; } else break;
    }
    n++;
    val = (val - wv) + (l.v + r.v);
    err = (err - we) + (l.e + r.e);
  }
  double sum = 0.0;
  for (int i = 0; i < n; i++) sum += h[i].v;
  return sum;
}

static double quad_batch(void) {
  double acc = 0.0;
  for (int k = 0; k < 1000; k++) {
    qc = 1.0 + 0.01 * (double)k;
    acc += quad(0.0, 1.0 + (double)k / 100.0, 1e-10, 200);
  }
  return acc;
}

static void run_quad(int reps) {
  double ck = quad_batch();
  double t0 = now_ns();
  for (int k = 0; k < reps; k++) ck = quad_batch();
  double t1 = now_ns();
  emit("quad_1000", t1 - t0, reps, ck, 0.0);
}

int main(int argc, char **argv) {
  const char *wl = argc > 1 ? argv[1] : "pcg_poisson200";
  int reps = argc > 2 ? atoi(argv[2]) : 3;
  if (reps < 1) reps = 3;
  if (!strcmp(wl, "pcg_poisson200")) run_pcg(reps);
  else if (!strcmp(wl, "spmv_1c")) run_spmv("spmv_1c", 0, reps);
  else if (!strcmp(wl, "spmv_8c")) run_spmv("spmv_8c", 1, reps);
  else if (!strcmp(wl, "vdp_rodas3")) run_vdp(reps);
  else if (!strcmp(wl, "lorenz_rk45")) run_lorenz(reps);
  else if (!strcmp(wl, "spline_100k")) run_spline(reps);
  else if (!strcmp(wl, "quad_1000")) run_quad(reps);
  else { fprintf(stderr, "unknown workload %s\n", wl); return 2; }
  return 0;
}
