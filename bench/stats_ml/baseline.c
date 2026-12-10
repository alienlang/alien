/* Independent C baseline for the classical ML workloads. */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static void *alloc(size_t n, size_t sz) {
  void *p = calloc(n, sz);
  if (!p)
    abort();
  return p;
}
static uint64_t now(void) {
  struct timespec t;
  if (clock_gettime(CLOCK_MONOTONIC, &t))
    abort();
  return (uint64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}
static void emit(double x) { printf(" %.17g", x); }
/* Escape the output to the optimizer before stopping a timed region. */
static inline void keep(const void *p) {
  __asm__ volatile("" : : "g"(p) : "memory");
}
static uint64_t rng(uint64_t s) { return s * 48271 % 2147483647; }
static double *matrix(int rows, int d, uint64_t seed, int planted) {
  double *a = alloc(rows * d, sizeof(double));
  for (int i = 0; i < rows; ++i)
    for (int j = 0; j < d; ++j) {
      seed = rng(seed);
      int k = i % 16;
      a[i * d + j] =
          planted
              ? 2 * ((((37 * (k + 1) * (j + 3)) ^ (11 * (k + 3) * (k + 7))) %
                      19) -
                     9) +
                    ((int)(seed & 1023) - 512) / 512.0
              : ((int)(seed & 65535) - 32768) / 32768.0;
    }
  return a;
}
static inline double ds(const double *a, const double *b, int n) {
  double sum = 0;
  for (int i = 0; i < n; ++i) {
    double d = a[i] - b[i];
    sum += d * d;
  }
  return sum;
}

static void kmeans(int verify) {
  enum { N = 50000, D = 32, K = 16 };
  const double *x = matrix(N, D, 57621, 1);
  uint64_t start = now(), s = rng(43);
  double *nearest = alloc(N, sizeof(double)), c[K][D], loss = 0;
  int *ids = alloc(N, sizeof(int)), row = s % N;
  for (int k = 0; k < K; ++k) {
    memcpy(c[k], x + row * D, sizeof c[k]);
    if (k + 1 == K)
      break;
    double total = 0;
    for (int i = 0; i < N; ++i) {
      double z = ds(x + i * D, c[k], D);
      if (!k || z < nearest[i])
        nearest[i] = z;
      total += nearest[i];
    }
    s = rng(s);
    double u = total * ((double)s / 2147483647.0);
    row = (k + 1) % N;
    if (total > 0)
      for (int i = 0; i < N; ++i)
        if (nearest[i] > 0) {
          row = i;
          if (u < nearest[i])
            break;
          u -= nearest[i];
        }
  }
  for (int iter = 0; iter <= 20; ++iter) {
    double seps[K][K], sum[K][D] = {{0}};
    int count[K] = {0};
    for (int i = 0; i < K; ++i)
      for (int j = 0; j < K; ++j)
        seps[i][j] = ds(c[i], c[j], D);
    loss = 0;
    for (int i = 0; i < N; ++i) {
      int k = ids[i];
      double best = ds(x + i * D, c[k], D);
      for (int j = 0; j < K; ++j)
        if (k != j && !(4.00000000001 * best < seps[k][j])) {
          double z = ds(x + i * D, c[j], D);
          if (z < best || (z == best && j < k)) {
            best = z;
            k = j;
          }
        }
      ids[i] = k;
      loss += best;
      if (iter < 20) {
        ++count[k];
        for (int j = 0; j < D; ++j)
          sum[k][j] += x[i * D + j];
      }
    }
    if (iter < 20)
      for (int k = 0; k < K; ++k)
        if (count[k])
          for (int j = 0; j < D; ++j)
            c[k][j] = sum[k][j] / count[k];
  }
  keep(ids);
  keep(c);
  keep(&loss);
  uint64_t end = now();
  if (verify) {
    for (int i = 0; i < N; ++i)
      emit(ids[i]);
    for (int k = 0; k < K; ++k)
      for (int j = 0; j < D; ++j)
        emit(c[k][j]);
    emit(loss);
  } else {
    emit(end - start);
    emit(0);
  }
  free(nearest);
  free(ids);
  free((void *)x);
}

enum { KD_D = 8, KD_K = 10 };
typedef struct {
  int id;
  double dist;
} Hit;
static int less(const double *x, int j, int a, int b) {
  double u = x[a * KD_D + j], v = x[b * KD_D + j];
  return u < v || (u == v && a < b);
}
static void swap(int *a, int *b) {
  int t = *a;
  *a = *b;
  *b = t;
}
static void select_index(const double *x, int *ids, int j, int l, int r,
                         int k) {
  while (r - l > 1) {
    int m = l + (r - l) / 2, p = ids[m], w = l;
    swap(ids + m, ids + r - 1);
    for (int i = l; i < r - 1; ++i)
      if (less(x, j, ids[i], p))
        swap(ids + w++, ids + i);
    swap(ids + w, ids + r - 1);
    if (w == k)
      return;
    if (w > k)
      r = w;
    else
      l = w + 1;
  }
}
static void kd_build(const double *x, int *ids, int j, int l, int r) {
  if (r - l <= 1)
    return;
  int m = l + (r - l) / 2, k = (j + 1) % KD_D;
  select_index(x, ids, j, l, r, m);
  kd_build(x, ids, k, l, m);
  kd_build(x, ids, k, m + 1, r);
}
static void kd_query(const double *x, const int *ids, const double *q, int j,
                     int l, int r, Hit *h) {
  if (r <= l)
    return;
  int m = l + (r - l) / 2, id = ids[m], k = (j + 1) % KD_D;
  const double *p = x + id * KD_D;
  double z = ds(p, q, KD_D), gap = q[j] - p[j];
  int pos = KD_K;
  while (pos && (z < h[pos - 1].dist ||
                 (z == h[pos - 1].dist && id < h[pos - 1].id))) {
    if (pos < KD_K)
      h[pos] = h[pos - 1];
    --pos;
  }
  if (pos < KD_K)
    h[pos] = (Hit){id, z};
  if (gap < 0) {
    kd_query(x, ids, q, k, l, m, h);
    if (gap * gap <= h[KD_K - 1].dist)
      kd_query(x, ids, q, k, m + 1, r, h);
  } else {
    kd_query(x, ids, q, k, m + 1, r, h);
    if (gap * gap <= h[KD_K - 1].dist)
      kd_query(x, ids, q, k, l, m, h);
  }
}
static void kd(int verify) {
  enum { N = 50000, Q = 2000 };
  double *x = matrix(N, KD_D, 57621, 0), *q = matrix(Q, KD_D, 8675309, 0);
  uint64_t begin = now();
  int *ids = alloc(N, sizeof(int));
  for (int i = 0; i < N; ++i)
    ids[i] = i;
  kd_build(x, ids, 0, 0, N);
  uint64_t mid = now();
  Hit(*out)[KD_K] = alloc(Q, sizeof *out);
  for (int i = 0; i < Q; ++i) {
    for (int j = 0; j < KD_K; ++j)
      out[i][j] = (Hit){-1, INFINITY};
    kd_query(x, ids, q + i * KD_D, 0, 0, N, out[i]);
  }
  keep(out);
  uint64_t end = now();
  if (verify)
    for (int i = 0; i < Q; ++i) {
      for (int j = 0; j < KD_K; ++j)
        emit(out[i][j].id);
      for (int j = 0; j < KD_K; ++j)
        emit(out[i][j].dist);
    }
  else {
    emit(mid - begin);
    emit(end - mid);
  }
  free(ids);
  free(out);
  free(x);
  free(q);
}

enum { B_N = 20000, B_D = 16, B_T = 50 };
typedef struct {
  int f, l, r;
  double v;
} Node;
typedef struct {
  Node v[127];
  int used;
  double rate;
} Tree;
typedef struct {
  int n;
  double g;
} Bucket;
static int dbl_cmp(const void *a, const void *b) {
  double x = *(const double *)a, y = *(const double *)b;
  return (x > y) - (x < y);
}
static uint8_t *bin_matrix(const double *x, double cut[B_D][255]) {
  double *col = alloc(B_N, sizeof(double));
  uint8_t *b = alloc(B_N * B_D, 1);
  for (int j = 0; j < B_D; ++j) {
    for (int i = 0; i < B_N; ++i)
      col[i] = x[i * B_D + j];
    qsort(col, B_N, sizeof(double), dbl_cmp);
    for (int k = 1; k < 256; ++k)
      cut[j][k - 1] = col[(k * B_N - 1) / 256];
    for (int i = 0; i < B_N; ++i) {
      int lo = 0, hi = 255;
      while (lo < hi) {
        int m = (lo + hi) / 2;
        if (x[i * B_D + j] > cut[j][m])
          lo = m + 1;
        else
          hi = m;
      }
      b[i * B_D + j] = lo;
    }
  }
  free(col);
  return b;
}
static inline double gain(double g, int h) { return g * (g / (h + 1.0)); }
static int grow(Tree *tree, const double cut[B_D][255], const uint8_t *bins,
                const double *g, const int *ids, int n, int depth) {
  int id = tree->used++;
  double total = 0;
  for (int i = 0; i < n; ++i)
    total += g[ids[i]];
  tree->v[id] = (Node){-1, 0, 0, -total / (n + 1.0)};
  if (!depth || n < 16)
    return id;
  double base = gain(total, n) + 1e-7, best = 0;
  int bf = -1, bb = -1, left = 0;
  Bucket(*h)[256] = alloc(B_D, sizeof *h);
  for (int i = 0; i < n; ++i) {
    int r = ids[i];
    double d = g[r];
    for (int j = 0; j < B_D; ++j) {
      Bucket *b = &h[j][bins[r * B_D + j]];
      b->g += d;
      ++b->n;
    }
  }
  for (int j = 0; j < B_D; ++j) {
    int c = 0;
    double a = 0;
    for (int k = 0; k < 255; ++k) {
      a += h[j][k].g;
      c += h[j][k].n;
      if (c >= 8 && n - c >= 8) {
        double val = (gain(a, c) + gain(total - a, n - c)) - base;
        if (val > best) {
          best = val;
          bf = j;
          bb = k;
          left = c;
        }
      }
    }
  }
  free(h);
  if (bf < 0)
    return id;
  int *split = alloc(n, sizeof(int)), l = 0, r = left;
  for (int i = 0; i < n; ++i) {
    int row = ids[i];
    split[bins[row * B_D + bf] <= bb ? l++ : r++] = row;
  }
  l = grow(tree, cut, bins, g, split, left, depth - 1);
  r = grow(tree, cut, bins, g, split + left, n - left, depth - 1);
  tree->v[id] = (Node){bf, l, r, cut[bf][bb]};
  free(split);
  return id;
}
static inline double tree_score(const Tree *tree, const double *x) {
  const Node *v = &tree->v[0];
  while (v->f >= 0)
    v = &tree->v[x[v->f] > v->v ? v->r : v->l];
  return v->v;
}
static void gbdt(int verify) {
  double *x = matrix(B_N, B_D, 57621, 0), *y = alloc(B_N, sizeof(double));
  for (int i = 0; i < B_N; ++i) {
    double a = x[i * B_D], b = x[i * B_D + 1];
    y[i] = ((a * a + a * b) + b * b) + (x[i * B_D + 2] > 0 ? 0.5 : 0.0);
  }
  uint64_t begin = now();
  double mu = y[0], ls[B_T + 1] = {0}, cut[B_D][255];
  for (int i = 1; i < B_N; ++i)
    mu += (y[i] - mu) / (i + 1);
  uint8_t *bins = bin_matrix(x, cut);
  double *p = alloc(B_N, sizeof(double)), *g = alloc(B_N, sizeof(double)),
         *d = alloc(B_N, sizeof(double));
  int *ids = alloc(B_N, sizeof(int));
  Tree *trees = alloc(B_T, sizeof(Tree));
  for (int i = 0; i < B_N; ++i) {
    p[i] = mu;
    ids[i] = i;
    double z = mu - y[i];
    ls[0] += z * z;
  }
  ls[0] /= B_N;
  for (int k = 0; k < B_T; ++k) {
    Tree *tree = &trees[k];
    for (int i = 0; i < B_N; ++i)
      g[i] = p[i] - y[i];
    grow(tree, cut, bins, g, ids, B_N, 6);
    for (int i = 0; i < B_N; ++i)
      d[i] = tree_score(tree, x + i * B_D);
    double rate = 0.2;
    for (int j = 0; j < 24; ++j) {
      double z = 0;
      for (int i = 0; i < B_N; ++i) {
        double e = (p[i] + rate * d[i]) - y[i];
        z += e * e;
      }
      if (z / B_N < ls[k]) {
        ls[k + 1] = z / B_N;
        tree->rate = rate;
        break;
      }
      rate *= 0.5;
    }
    if (!tree->rate)
      abort();
    for (int i = 0; i < B_N; ++i)
      p[i] += tree->rate * d[i];
  }
  uint64_t mid = now();
  for (int i = 0; i < B_N; ++i) {
    double f = mu;
    for (int k = 0; k < B_T; ++k)
      f += trees[k].rate * tree_score(&trees[k], x + i * B_D);
    p[i] = f;
  }
  keep(p);
  uint64_t end = now();
  if (verify) {
    for (int i = 0; i <= B_T; ++i)
      emit(ls[i]);
    for (int i = 0; i < B_N; ++i)
      emit(p[i]);
  } else {
    emit(mid - begin);
    emit(end - mid);
  }
  free(x);
  free(y);
  free(bins);
  free(p);
  free(g);
  free(d);
  free(ids);
  free(trees);
}

enum { L_D = 100, L_M = 12, L_N = 500 };
typedef struct {
  double x[L_D], g[L_D], f, a, d;
} Step;
typedef struct {
  double s[L_D], y[L_D], sy;
} Pair;
static void eval(Step *s) {
  double last = 0, sum = 0;
  for (int i = 0; i < L_D - 1; ++i) {
    double a = s->x[i], r = s->x[i + 1] - a * a, u = a - 1;
    sum += u * u + 100 * (r * r);
    s->g[i] = last + (2 * u - (400 * a) * r);
    last = 200 * r;
  }
  s->g[L_D - 1] = last;
  s->f = sum;
}
static inline double dot(const double *a, const double *b) {
  double u = 0, v = 0, w = 0, z = 0;
  for (int i = 0; i < L_D; i += 4) {
    u += a[i] * b[i];
    v += a[i + 1] * b[i + 1];
    w += a[i + 2] * b[i + 2];
    z += a[i + 3] * b[i + 3];
  }
  return (u + v) + (w + z);
}
static void trial(Step *out, const Step *zero, const double *d, double a) {
  for (int i = 0; i < L_D; ++i)
    out->x[i] = zero->x[i] + a * d[i];
  eval(out);
  out->a = a;
  out->d = dot(out->g, d);
}
static int armijo(const Step *v, const Step *base) {
  return isfinite(v->f) && isfinite(v->d) &&
         v->f <= base->f + 0.0001 * (v->a * base->d);
}
static int zoom(Step *out, const Step *base, const double *d, Step lo,
                Step hi) {
  for (int i = 0; i < 64; ++i) {
    double a = lo.a + 0.5 * (hi.a - lo.a);
    if (a == lo.a || a == hi.a)
      break;
    trial(out, base, d, a);
    if (!armijo(out, base) || out->f >= lo.f)
      hi = *out;
    else {
      if (fabs(out->d) <= -0.9 * base->d)
        return 1;
      if ((out->d < 0) == (hi.a < lo.a))
        hi = lo;
      lo = *out;
    }
  }
  return 0;
}
static int search(Step *out, Step zero, const double *d) {
  zero.a = 0;
  zero.d = dot(zero.g, d);
  if (!(zero.d < 0) || !isfinite(zero.d))
    return 0;
  Step prev = zero;
  double a = 1;
  for (int i = 0; i < 48; ++i, a *= 2) {
    trial(out, &zero, d, a);
    if (!armijo(out, &zero) || (i && out->f >= prev.f))
      return zoom(out, &zero, d, prev, *out);
    if (fabs(out->d) <= -0.9 * zero.d)
      return 1;
    if (out->d >= 0)
      return zoom(out, &zero, d, *out, prev);
    prev = *out;
  }
  return 0;
}
static void solve(Step *cur) {
  Pair pairs[L_M];
  int head = 0, m = 0;
  eval(cur);
  for (int it = 0; it < 5000; ++it) {
    double q[L_D], a[L_M], mx = 0;
    for (int i = 0; i < L_D; ++i) {
      q[i] = -cur->g[i];
      mx = fmax(mx, fabs(q[i]));
    }
    if (mx <= 1e-7)
      return;
    for (int k = 0; k < m; ++k) {
      const Pair *p = &pairs[(head + L_M - 1 - k) % L_M];
      a[k] = dot(p->s, q) / p->sy;
      for (int i = 0; i < L_D; ++i)
        q[i] -= a[k] * p->y[i];
    }
    if (m) {
      const Pair *p = &pairs[(head + L_M - 1) % L_M];
      double scale = p->sy / dot(p->y, p->y);
      for (int i = 0; i < L_D; ++i)
        q[i] *= scale;
    }
    for (int k = m - 1; k >= 0; --k) {
      const Pair *p = &pairs[(head + L_M - 1 - k) % L_M];
      double b = a[k] - dot(p->y, q) / p->sy;
      for (int i = 0; i < L_D; ++i)
        q[i] += b * p->s[i];
    }
    Step next;
    if (!search(&next, *cur, q)) {
      if (!m)
        abort();
      m = 0;
      --it;
      continue;
    }
    Pair p;
    for (int i = 0; i < L_D; ++i) {
      p.s[i] = next.x[i] - cur->x[i];
      p.y[i] = next.g[i] - cur->g[i];
    }
    p.sy = dot(p.s, p.y);
    if (p.sy > 0 && dot(p.y, p.y) > 0) {
      pairs[head] = p;
      head = (head + 1) % L_M;
      if (m < L_M)
        ++m;
    }
    *cur = next;
  }
  abort();
}
static void lbfgs(int verify) {
  Step *xs = alloc(L_N, sizeof(Step));
  for (int i = 0; i < L_N; ++i) {
    double *x = matrix(1, L_D, 5001 + 977 * i, 0);
    for (int j = 0; j < L_D; ++j)
      xs[i].x[j] = 0.75 + 0.0625 * x[j];
    free(x);
  }
  uint64_t start = now();
  for (int i = 0; i < L_N; ++i)
    solve(&xs[i]);
  keep(xs);
  uint64_t stop = now();
  if (verify)
    for (int i = 0; i < L_N; ++i) {
      emit(xs[i].f);
      for (int j = 0; j < L_D; ++j)
        emit(xs[i].x[j]);
    }
  else {
    emit(stop - start);
    emit(0);
  }
  free(xs);
}
int main(int argc, char **argv) {
  if (argc != 3)
    return 2;
  int verify = !strcmp(argv[2], "verify");
  putchar('(');
  if (!strcmp(argv[1], "kmeans"))
    kmeans(verify);
  else if (!strcmp(argv[1], "kd"))
    kd(verify);
  else if (!strcmp(argv[1], "gbdt"))
    gbdt(verify);
  else if (!strcmp(argv[1], "lbfgs"))
    lbfgs(verify);
  else
    return 2;
  puts(")");
  return 0;
}
