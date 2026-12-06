/* Packed graph-analytics reference, using the shared benchmark protocol. */
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct {
  int n, m, *off, *adj;
  double *w;
} Graph;
static void die(const char *msg) {
  fputs(msg, stderr);
  fputc('\n', stderr);
  exit(1);
}
static void *alloc(size_t n, size_t size) {
  void *p = calloc(n ? n : 1, size);
  if (!p)
    die("allocation failure");
  return p;
}
static int *ints(int n) { return alloc((size_t)n, sizeof(int)); }
static double *doubles(int n) { return alloc((size_t)n, sizeof(double)); }
static uint32_t read32(FILE *f) {
  unsigned char b[4];
  if (fread(b, 1, 4, f) != 4)
    die("short fixture");
  return (uint32_t)b[0] | (uint32_t)b[1] << 8 | (uint32_t)b[2] << 16 |
         (uint32_t)b[3] << 24;
}
static Graph read_graph(const char *path, int both) {
  FILE *f = fopen(path, "rb");
  if (!f)
    die("cannot open fixture");
  uint32_t n = read32(f), m = read32(f);
  if (!n || n > 50000 || m > 400000)
    die("bad fixture size");
  Graph g = {(int)n, (int)m * (both ? 2 : 1), ints((int)n + 1), NULL, NULL};
  int *u = ints((int)m), *v = ints((int)m);
  for (uint32_t i = 0; i < m; ++i) {
    uint32_t x = read32(f), y = read32(f);
    if (x >= n || y >= n)
      die("bad vertex");
    u[i] = (int)x;
    v[i] = (int)y;
    ++g.off[x + 1];
    if (both)
      ++g.off[y + 1];
  }
  if (fgetc(f) != EOF || fclose(f) != 0)
    die("bad fixture tail");
  for (uint32_t i = 1; i <= n; ++i)
    g.off[i] += g.off[i - 1];
  int *pos = ints((int)n);
  memcpy(pos, g.off, n * sizeof(*pos));
  g.adj = ints(g.m);
  for (uint32_t i = 0; i < m; ++i) {
    g.adj[pos[u[i]]++] = v[i];
    if (both)
      g.adj[pos[v[i]]++] = u[i];
  }
  free(pos);
  free(v);
  free(u);
  return g;
}
static void free_graph(Graph g) {
  free(g.off);
  free(g.adj);
  free(g.w);
}
static int deg(Graph g, int u) { return g.off[u + 1] - g.off[u]; }
static double weight(Graph g, int p) { return g.w ? g.w[p] : 1.; }
static uint32_t mix(uint32_t h, int64_t x) {
  return (h ^ (uint32_t)x) * UINT32_C(16777619);
}
static uint32_t qmix(uint32_t h, double x, double scale) {
  return mix(h, (int64_t)(x * scale + (x < 0 ? -0.5 : 0.5)));
}
static void kahan(double v, double *sum, double *carry) {
  double y = v - *carry, s = *sum + y;
  *carry = (s - *sum) - y;
  *sum = s;
}
static double mass(int n, const double *a) {
  double sum = 0., e = 0.;
  for (int i = 0; i < n; ++i)
    kahan(a[i], &sum, &e);
  return sum;
}
static void rank_step(Graph g, const double *a, double *b, int normalize) {
  double dangling = 0., err = 0.;
  for (int i = 0; i < g.n; ++i)
    if (!deg(g, i))
      kahan(a[i], &dangling, &err);
  double base = (1. / g.n) * ((1. - 0.85) + 0.85 * dangling);
  for (int i = 0; i < g.n; ++i)
    b[i] = base;
  for (int u = 0; u < g.n; ++u)
    if (deg(g, u)) {
      double v = (0.85 * a[u]) / deg(g, u);
      for (int p = g.off[u]; p < g.off[u + 1]; ++p)
        b[g.adj[p]] += v;
    }
  if (normalize) {
    double s = mass(g.n, b);
    for (int i = 0; i < g.n; ++i)
      b[i] /= s;
  }
}
static double difference(int n, const double *a, const double *b) {
  double sum = 0., e = 0.;
  for (int i = 0; i < n; ++i)
    kahan(fabs(a[i] - b[i]), &sum, &e);
  return sum;
}
static uint32_t rank(Graph g) {
  double *a = doubles(g.n), *b = doubles(g.n), *scratch = doubles(g.n);
  for (int i = 0; i < g.n; ++i)
    a[i] = 1. / g.n;
  uint32_t h = 2166136261u;
  int ok = 0;
  for (int t = 0; t < 1000; ++t) {
    rank_step(g, a, b, 1);
    if (difference(g.n, a, b) < 1e-10) {
      rank_step(g, a, scratch, 0);
      if (difference(g.n, a, scratch) < 1e-10 &&
          fabs(mass(g.n, a) - 1.) < 1e-13) {
        ok = 1;
        break;
      }
    }
    double *swap = a;
    a = b;
    b = swap;
  }
  if (!ok)
    die("PageRank did not converge");
  for (int v = 0; v < g.n; ++v)
    h = qmix(h, a[v], 1e11);
  free(a);
  free(b);
  free(scratch);
  return h;
}
static void brandes_row(Graph g, int s, double *dep) {
  int *q = ints(g.n);
  double *dist = doubles(g.n), *sig = doubles(g.n);
  for (int i = 0; i < g.n; ++i) {
    dist[i] = 1e200;
    dep[i] = 0.;
  }
  int tail = 1;
  q[0] = s;
  dist[s] = 0.;
  sig[s] = 1.;
  for (int i = 0; i < tail; ++i) {
    int u = q[i];
    double d = dist[u] + 1.;
    for (int p = g.off[u]; p < g.off[u + 1]; ++p) {
      int v = g.adj[p];
      if (d < dist[v]) {
        dist[v] = d;
        sig[v] = sig[u];
        q[tail++] = v;
      } else if (d == dist[v])
        sig[v] += sig[u];
    }
  }
  for (int i = tail - 1; i > 0; --i) {
    int u = q[i];
    double d = dist[u] + 1., sum = 0.;
    for (int p = g.off[u]; p < g.off[u + 1]; ++p) {
      int v = g.adj[p];
      if (d == dist[v])
        sum += (sig[u] / sig[v]) * (1. + dep[v]);
    }
    dep[u] = sum;
  }
  free(q);
  free(dist);
  free(sig);
}
typedef struct {
  Graph g;
  int start, workers;
  double *rows;
  pthread_barrier_t begin, done;
} Batch;
typedef struct {
  Batch *batch;
  int i;
} Job;
static void *source_loop(void *info) {
  Job *j = info;
  Batch *b = j->batch;
  for (;;) {
    pthread_barrier_wait(&b->begin);
    if (b->start == b->g.n)
      break;
    int s = b->start + j->i;
    if (s < b->g.n)
      brandes_row(b->g, s, b->rows + (size_t)j->i * b->g.n);
    pthread_barrier_wait(&b->done);
  }
  return NULL;
}
/* Worker lifecycle is outside the timed interval, as in Alien's warmed pool. */
typedef struct {
  Batch batch;
  pthread_t threads[8];
  Job jobs[8];
} Pool;
static void pool_start(Pool *pool, Graph g) {
  Batch *b = &pool->batch;
  *b = (Batch){.g = g, .start = 0, .workers = 8, .rows = doubles(g.n * 8)};
  if (pthread_barrier_init(&b->begin, NULL, 9) ||
      pthread_barrier_init(&b->done, NULL, 9))
    die("barrier failure");
  for (int i = 0; i < 8; ++i) {
    pool->jobs[i] = (Job){b, i};
    if (pthread_create(&pool->threads[i], NULL, source_loop, &pool->jobs[i]))
      die("thread failure");
  }
}
static void pool_stop(Pool *pool) {
  Batch *b = &pool->batch;
  b->start = b->g.n;
  pthread_barrier_wait(&b->begin);
  for (int i = 0; i < 8; ++i)
    pthread_join(pool->threads[i], NULL);
  pthread_barrier_destroy(&b->begin);
  pthread_barrier_destroy(&b->done);
  free(b->rows);
}
static uint32_t brandes(Graph g, Pool *pool) {
  Batch *b = pool ? &pool->batch : NULL;
  int workers = b ? b->workers : 1;
  double *rows = b ? b->rows : doubles(g.n), *out = doubles(g.n);
  for (int s = 0; s < g.n; s += workers) {
    if (!b)
      brandes_row(g, s, rows);
    else {
      b->start = s;
      pthread_barrier_wait(&b->begin);
      pthread_barrier_wait(&b->done);
    }
    for (int j = 0; j < workers && s + j < g.n; ++j)
      for (int v = 0; v < g.n; ++v)
        out[v] += rows[(size_t)j * g.n + v];
  }
  uint32_t h = 2166136261u;
  for (int v = 0; v < g.n; ++v)
    h = qmix(h, 0.5 * out[v], 1e5);
  if (!b)
    free(rows);
  free(out);
  return h;
}
static uint32_t triangles(Graph g) {
  int *d = ints(g.n + 1), *a = ints(g.m / 2), *seen = ints(g.n),
      *cnt = ints(g.n), k = 0;
  for (int u = 0; u < g.n; ++u) {
    int du = deg(g, u);
    seen[u] = -1;
    for (int p = g.off[u]; p < g.off[u + 1]; ++p) {
      int v = g.adj[p], dv = deg(g, v);
      if (du < dv || (du == dv && u < v))
        a[k++] = v;
    }
    d[u + 1] = k;
  }
  int64_t total = 0;
  for (int u = 0; u < g.n; ++u) {
    for (int p = d[u]; p < d[u + 1]; ++p)
      seen[a[p]] = u;
    for (int p = d[u]; p < d[u + 1]; ++p) {
      int v = a[p];
      for (int j = d[v]; j < d[v + 1]; ++j) {
        int w = a[j];
        if (seen[w] == u) {
          ++cnt[u];
          ++cnt[v];
          ++cnt[w];
        }
      }
    }
  }
  for (int u = 0; u < g.n; ++u)
    total += cnt[u];
  uint32_t h = mix(2166136261u, total / 3);
  for (int u = 0; u < g.n; ++u)
    h = mix(h, cnt[u]);
  free(d);
  free(a);
  free(seen);
  free(cnt);
  return h;
}
static uint32_t kcore(Graph g, uint32_t h) {
  int *bin = ints(g.n + 1), *d = ints(g.n), *pos = ints(g.n), *vert = ints(g.n),
      cnt = 0;
  for (int u = 0; u < g.n; ++u)
    ++bin[d[u] = deg(g, u)];
  for (int k = 0; k < g.n; ++k) {
    int next = cnt + bin[k];
    bin[k] = cnt;
    cnt = next;
  }
  for (int u = 0; u < g.n; ++u) {
    int i = bin[d[u]]++;
    vert[i] = u;
    pos[u] = i;
  }
  for (int i = g.n; i > 0; --i)
    bin[i] = bin[i - 1];
  bin[0] = 0;
  for (int i = 0; i < g.n; ++i) {
    int u = vert[i], du = d[u];
    for (int p = g.off[u]; p < g.off[u + 1]; ++p) {
      int v = g.adj[p], dv = d[v];
      if (dv <= du)
        continue;
      int iv = pos[v], j = bin[dv]++, w = vert[j];
      if (iv != j) {
        vert[iv] = w;
        vert[j] = v;
        pos[w] = iv;
        pos[v] = j;
      }
      --d[v];
    }
  }
  for (int u = 0; u < g.n; ++u)
    h = mix(h, d[u]);
  free(bin);
  free(d);
  free(pos);
  free(vert);
  return h;
}
static double strength(Graph g, int u) {
  if (!g.w)
    return deg(g, u);
  double x = 0.;
  for (int p = g.off[u]; p < g.off[u + 1]; ++p)
    x += g.w[p];
  return x;
}
static double modularity(Graph g, const int *labels) {
  double *vol = doubles(g.n), total = 0., internal = 0., null_model = 0.;
  for (int u = 0; u < g.n; ++u)
    total += strength(g, u);
  if (!total) {
    free(vol);
    return 0.;
  }
  for (int u = 0; u < g.n; ++u) {
    vol[labels[u]] += strength(g, u) / total;
    for (int p = g.off[u]; p < g.off[u + 1]; ++p)
      if (labels[u] == labels[g.adj[p]])
        internal += weight(g, p);
  }
  for (int u = 0; u < g.n; ++u)
    null_model += vol[u] * vol[u];
  free(vol);
  return internal / total - null_model;
}
static void local_moves(Graph g, int *labels) {
  double *d = doubles(g.n), *vol = doubles(g.n), *tmp = doubles(g.n),
         total = 0.;
  for (int u = 0; u < g.n; ++u)
    total += (d[u] = strength(g, u));
  for (int u = 0; u < g.n; ++u)
    vol[u] = d[u] / total;
  for (int sweep = 0; sweep < 100; ++sweep) {
    int moved = 0;
    for (int u = 0; u < g.n; ++u) {
      int own = labels[u], best = own;
      double du = d[u] / total, removed = vol[own] - du;
      for (int p = g.off[u]; p < g.off[u + 1]; ++p) {
        int v = g.adj[p];
        if (v != u)
          tmp[labels[v]] += weight(g, p);
      }
      double score = tmp[own] / total - du * removed;
      tmp[own] = 0.;
      for (int p = g.off[u]; p < g.off[u + 1]; ++p) {
        int v = g.adj[p], c = labels[v];
        if (v == u || c == own || tmp[c] == 0.)
          continue;
        double x = tmp[c] / total - du * vol[c];
        tmp[c] = 0.;
        if (x > score + 1e-15) {
          best = c;
          score = x;
        }
      }
      if (best != own) {
        vol[own] = removed;
        vol[best] += du;
        labels[u] = best;
        moved = 1;
      }
    }
    if (!moved)
      break;
  }
  free(d);
  free(vol);
  free(tmp);
}
static Graph quotient(Graph g, const int *labels, int k) {
  Graph q = {k, 0, ints(k + 1), ints(g.m), doubles(g.m)};
  int *head = ints(k), *next = ints(g.n), *idx = ints(k);
  for (int i = 0; i < k; ++i)
    head[i] = idx[i] = -1;
  for (int u = g.n - 1; u >= 0; --u) {
    int c = labels[u];
    next[u] = head[c];
    head[c] = u;
  }
  for (int c = 0; c < k; ++c) {
    int start = q.m;
    for (int u = head[c]; u >= 0; u = next[u])
      for (int p = g.off[u]; p < g.off[u + 1]; ++p) {
        int x = labels[g.adj[p]], i = idx[x];
        double w = weight(g, p);
        if (i >= start)
          q.w[i] += w;
        else {
          idx[x] = q.m;
          q.adj[q.m] = x;
          q.w[q.m++] = w;
        }
      }
    q.off[c + 1] = q.m;
  }
  free(head);
  free(next);
  free(idx);
  return q;
}
static uint32_t communities(Graph root) {
  uint32_t h = kcore(root, triangles(root));
  Graph g = root;
  int *prev = ints(root.n), *next = ints(root.n), k = root.n;
  for (int u = 0; u < root.n; ++u)
    prev[u] = u;
  double score = modularity(root, prev);
  for (int level = 0; level < 32 && g.m; ++level) {
    int *label = ints(g.n), *seen = ints(g.n), count = 0;
    for (int u = 0; u < g.n; ++u) {
      label[u] = u;
      seen[u] = -1;
    }
    local_moves(g, label);
    for (int u = 0; u < g.n; ++u) {
      int c = label[u];
      if (seen[c] < 0)
        seen[c] = count++;
      label[u] = seen[c];
    }
    for (int u = 0; u < root.n; ++u)
      next[u] = label[prev[u]];
    double q = modularity(root, next);
    if (q < score) {
      free(label);
      free(seen);
      break;
    }
    k = count;
    score = q;
    int *swap = prev;
    prev = next;
    next = swap;
    if (count >= g.n || count <= 1 || level == 31) {
      free(label);
      free(seen);
      break;
    }
    Graph coarse = quotient(g, label, count);
    if (g.off != root.off)
      free_graph(g);
    g = coarse;
    free(label);
    free(seen);
  }
  if (g.off != root.off)
    free_graph(g);
  for (int u = 0; u < root.n; ++u)
    h = mix(h, prev[u]);
  free(prev);
  free(next);
  return qmix(mix(h, k), score, 1e11);
}
static uint32_t run(Graph g, const char *kind, Pool *pool) {
  if (!strcmp(kind, "rank"))
    return rank(g);
  if (!strcmp(kind, "brandes1"))
    return brandes(g, NULL);
  if (!strcmp(kind, "brandes8"))
    return brandes(g, pool);
  if (!strcmp(kind, "communities"))
    return communities(g);
  die("unknown workload");
  return 0;
}
static double milliseconds(void) {
  struct timespec t;
  if (clock_gettime(CLOCK_MONOTONIC, &t))
    die("bad clock");
  return t.tv_sec * 1000. + t.tv_nsec * 1e-6;
}
int main(int argc, char **argv) {
  if (argc != 3)
    die("usage: baseline workload fixture");
  Graph g = read_graph(argv[2], strcmp(argv[1], "rank") != 0);
  Pool storage;
  Pool *pool = !strcmp(argv[1], "brandes8") ? &storage : NULL;
  if (pool)
    pool_start(pool, g);
  uint32_t h = run(g, argv[1], pool);
  double dur[3];
  for (int i = 0; i < 3; ++i) {
    double t = milliseconds();
    uint32_t x = run(g, argv[1], pool);
    dur[i] = milliseconds() - t;
    if (x != h)
      die("unstable checksum");
  }
  printf("CHECK %" PRIu32 " %.6f %.6f %.6f\n", h, dur[0], dur[1], dur[2]);
  if (pool)
    pool_stop(pool);
  free_graph(g);
  return 0;
}
