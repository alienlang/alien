/* bench/search/hnsw_c.c -- C -O3 -march=native HNSW (Cosine, M=16, efC=128, efS=64, Algorithm 4 heuristic). */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

static uint64_t splitmix64(uint64_t *st) {
  uint64_t z = (*st += 0x9e3779b97f4a7c15ULL);
  z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
  z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
  return z ^ (z >> 31);
}

/* Fair 4-accumulator f64 dot product (matches Alien's 4-lane AVX2 f32-vec-dot without -ffast-math). */
static double dot_f32(const float *a, const float *b, int dim) {
  double s0 = 0.0, s1 = 0.0, s2 = 0.0, s3 = 0.0;
  int i = 0;
  for (; i + 3 < dim; i += 4) {
    s0 += (double)a[i] * (double)b[i];
    s1 += (double)a[i + 1] * (double)b[i + 1];
    s2 += (double)a[i + 2] * (double)b[i + 2];
    s3 += (double)a[i + 3] * (double)b[i + 3];
  }
  double s = (s0 + s1) + (s2 + s3);
  for (; i < dim; i++) s += (double)a[i] * (double)b[i];
  return s;
}

typedef struct {
  int id;
  double dist;
} Cand;

static inline int better_c(double da, int ia, double db, int ib) {
  return da < db || (da == db && ia < ib);
}
static inline int worse_c(double da, int ia, double db, int ib) {
  return da > db || (da == db && ia > ib);
}

typedef struct {
  Cand *data;
  int len, cap;
} Heap;

static void heap_push_min(Heap *h, int id, double d) {
  if (h->len == h->cap) {
    h->cap *= 2;
    h->data = (Cand *)realloc(h->data, (size_t)h->cap * sizeof(Cand));
  }
  int p = h->len++;
  while (p > 0) {
    int par = (p - 1) >> 1;
    if (better_c(d, id, h->data[par].dist, h->data[par].id)) {
      h->data[p] = h->data[par];
      p = par;
    } else break;
  }
  h->data[p].id = id;
  h->data[p].dist = d;
}

static Cand heap_pop_min(Heap *h) {
  Cand top = h->data[0];
  Cand last = h->data[--h->len];
  if (h->len > 0) {
    int p = 0;
    for (;;) {
      int l = (p << 1) + 1;
      if (l >= h->len) break;
      int r = l + 1;
      int ch = (r < h->len && better_c(h->data[r].dist, h->data[r].id, h->data[l].dist, h->data[l].id)) ? r : l;
      if (better_c(h->data[ch].dist, h->data[ch].id, last.dist, last.id)) {
        h->data[p] = h->data[ch];
        p = ch;
      } else break;
    }
    h->data[p] = last;
  }
  return top;
}

static void heap_push_max(Heap *h, int id, double d, int ef) {
  if (h->len < ef) {
    int p = h->len++;
    while (p > 0) {
      int par = (p - 1) >> 1;
      if (worse_c(d, id, h->data[par].dist, h->data[par].id)) {
        h->data[p] = h->data[par];
        p = par;
      } else break;
    }
    h->data[p].id = id;
    h->data[p].dist = d;
  } else if (better_c(d, id, h->data[0].dist, h->data[0].id)) {
    int p = 0;
    for (;;) {
      int l = (p << 1) + 1;
      if (l >= h->len) break;
      int r = l + 1;
      int ch = (r < h->len && worse_c(h->data[r].dist, h->data[r].id, h->data[l].dist, h->data[l].id)) ? r : l;
      if (worse_c(h->data[ch].dist, h->data[ch].id, d, id)) {
        h->data[p] = h->data[ch];
        p = ch;
      } else break;
    }
    h->data[p].id = id;
    h->data[p].dist = d;
  }
}

static Cand heap_pop_max(Heap *h) {
  Cand top = h->data[0];
  Cand last = h->data[--h->len];
  if (h->len > 0) {
    int p = 0;
    for (;;) {
      int l = (p << 1) + 1;
      if (l >= h->len) break;
      int r = l + 1;
      int ch = (r < h->len && worse_c(h->data[r].dist, h->data[r].id, h->data[l].dist, h->data[l].id)) ? r : l;
      if (worse_c(h->data[ch].dist, h->data[ch].id, last.dist, last.id)) {
        h->data[p] = h->data[ch];
        p = ch;
      } else break;
    }
    h->data[p] = last;
  }
  return top;
}

typedef struct {
  int n, dim, m, m0, max_layer, ep;
  const float *vecs;
  double *invs;
  int *node_level, *up_off, *l0, *up;
} Hnsw;

static inline double dist_q(const Hnsw *h, const float *q, double qinv, int id) {
  double vinv = h->invs[id];
  if (qinv == 0.0 || vinv == 0.0) return 1.0;
  return 1.0 - dot_f32(q, h->vecs + (size_t)id * h->dim, h->dim) * (qinv * vinv);
}

static inline double dist_nodes(const Hnsw *h, int a, int b) {
  return dist_q(h, h->vecs + (size_t)a * h->dim, h->invs[a], b);
}

static inline int *adj_ptr(Hnsw *h, int u, int lvl) {
  if (lvl == 0) return h->l0 + (size_t)u * (h->m0 + 1);
  return h->up + (size_t)(h->up_off[u] + lvl - 1) * (h->m + 1);
}

static int select_heur(const Hnsw *h, const Cand *cands, int nc, int max_m, int *out) {
  int sel = 0, disc_n = 0;
  int disc[64];
  for (int i = 0; i < nc && sel < max_m; i++) {
    int e = cands[i].id;
    double de = cands[i].dist;
    int good = 1;
    for (int j = 0; j < sel; j++) {
      if (!(dist_nodes(h, e, out[j]) > de)) { good = 0; break; }
    }
    if (good) out[sel++] = e;
    else if (disc_n < max_m) disc[disc_n++] = e;
  }
  for (int i = 0; i < disc_n && sel < max_m; i++) out[sel++] = disc[i];
  return sel;
}

static void search_layer(Hnsw *h, const float *q, double qinv, int ep, double epd, int lvl, int ef,
                         int *vis, int *gen_p, Heap *cand, Heap *res) {
  int gen = ++(*gen_p);
  vis[ep] = gen;
  cand->len = 0;
  res->len = 0;
  heap_push_min(cand, ep, epd);
  heap_push_max(res, ep, epd, ef);
  while (cand->len > 0) {
    Cand c = heap_pop_min(cand);
    if (res->len >= ef && c.dist > res->data[0].dist) break;
    int *adj = adj_ptr(h, c.id, lvl);
    int deg = adj[0];
    for (int j = 1; j <= deg; j++) {
      int nb = adj[j];
      if (vis[nb] == gen) continue;
      vis[nb] = gen;
      double nd = dist_q(h, q, qinv, nb);
      if (res->len < ef || better_c(nd, nb, res->data[0].dist, res->data[0].id)) {
        heap_push_min(cand, nb, nd);
        heap_push_max(res, nb, nd, ef);
      }
    }
  }
}

static Hnsw build_hnsw(const float *vecs, int n, int dim, int m, int efc, uint64_t seed) {
  Hnsw h;
  h.n = n; h.dim = dim; h.m = m; h.m0 = 2 * m; h.vecs = vecs;
  h.invs = (double *)malloc((size_t)n * sizeof(double));
  h.node_level = (int *)malloc((size_t)n * sizeof(int));
  h.up_off = (int *)malloc((size_t)n * sizeof(int));
  double ml = 1.0 / log((double)m);
  uint64_t rng = seed;
  int up_slots = 0;
  for (int i = 0; i < n; i++) {
    double n2 = dot_f32(vecs + (size_t)i * dim, vecs + (size_t)i * dim, dim);
    h.invs[i] = n2 > 0.0 ? 1.0 / sqrt(n2) : 0.0;
    uint64_t r = splitmix64(&rng);
    double u = (double)((r >> 11) + 1) / 9007199254740992.0;
    int lv = (int)(-log(u) * ml);
    if (lv < 0) lv = 0;
    if (lv > 32) lv = 32;
    h.node_level[i] = lv;
    if (lv > 0) { h.up_off[i] = up_slots; up_slots += lv; } else h.up_off[i] = -1;
  }
  h.l0 = (int *)calloc((size_t)n * (h.m0 + 1), sizeof(int));
  h.up = (int *)calloc((size_t)(up_slots > 0 ? up_slots : 1) * (h.m + 1), sizeof(int));
  h.ep = 0;
  h.max_layer = h.node_level[0];

  int *vis = (int *)calloc((size_t)n, sizeof(int));
  int gen = 0;
  Heap cand = {(Cand *)malloc((size_t)(efc * 8 + 64) * sizeof(Cand)), 0, efc * 8 + 64};
  Heap res = {(Cand *)malloc((size_t)(efc + 8) * sizeof(Cand)), 0, efc + 8};
  Cand *sorted = (Cand *)malloc((size_t)(efc + 64) * sizeof(Cand));
  int sel[64], rsel[64];

  for (int cur = 1; cur < n; cur++) {
    const float *qv = vecs + (size_t)cur * dim;
    double qinv = h.invs[cur];
    int cur_lv = h.node_level[cur];
    int ep = h.ep;
    double epd = dist_q(&h, qv, qinv, ep);
    for (int lvl = h.max_layer; lvl > cur_lv; lvl--) {
      for (;;) {
        int changed = 0;
        int *adj = adj_ptr(&h, ep, lvl);
        int deg = adj[0];
        for (int j = 1; j <= deg; j++) {
          int nb = adj[j];
          double nd = dist_q(&h, qv, qinv, nb);
          if (better_c(nd, nb, epd, ep)) { ep = nb; epd = nd; changed = 1; }
        }
        if (!changed) break;
      }
    }
    int top_l = cur_lv < h.max_layer ? cur_lv : h.max_layer;
    for (int lvl = top_l; lvl >= 0; lvl--) {
      search_layer(&h, qv, qinv, ep, epd, lvl, efc, vis, &gen, &cand, &res);
      int nc = res.len;
      for (int i = nc - 1; i >= 0; i--) sorted[i] = heap_pop_max(&res);
      ep = sorted[0].id;
      epd = sorted[0].dist;
      int max_m = (lvl == 0) ? h.m0 : h.m;
      int ns = select_heur(&h, sorted, nc, h.m, sel);
      int *cadj = adj_ptr(&h, cur, lvl);
      cadj[0] = ns;
      for (int i = 0; i < ns; i++) cadj[i + 1] = sel[i];
      for (int i = 0; i < ns; i++) {
        int nb = sel[i];
        int *nadj = adj_ptr(&h, nb, lvl);
        int deg = nadj[0];
        if (deg < max_m) {
          nadj[deg + 1] = cur;
          nadj[0] = deg + 1;
        } else {
          Cand rc[64];
          for (int j = 0; j < deg; j++) {
            int x = nadj[j + 1];
            rc[j].id = x; rc[j].dist = dist_nodes(&h, nb, x);
          }
          rc[deg].id = cur; rc[deg].dist = dist_nodes(&h, nb, cur);
          int rn = deg + 1;
          for (int a = 1; a < rn; a++) {
            Cand key = rc[a];
            int b = a - 1;
            while (b >= 0 && better_c(key.dist, key.id, rc[b].dist, rc[b].id)) { rc[b + 1] = rc[b]; b--; }
            rc[b + 1] = key;
          }
          int rns = select_heur(&h, rc, rn, max_m, rsel);
          nadj[0] = rns;
          for (int j = 0; j < rns; j++) nadj[j + 1] = rsel[j];
        }
      }
    }
    if (cur_lv > h.max_layer) { h.ep = cur; h.max_layer = cur_lv; }
  }
  free(vis); free(cand.data); free(res.data); free(sorted);
  return h;
}

static float *read_vecs(const char *path, int *out_n, int *out_dim) {
  FILE *f = fopen(path, "rb");
  if (!f) { perror(path); exit(1); }
  uint32_t hdr[2];
  if (fread(hdr, 4, 2, f) != 2) exit(1);
  *out_n = (int)hdr[0]; *out_dim = (int)hdr[1];
  size_t cnt = (size_t)hdr[0] * hdr[1];
  float *v = (float *)malloc(cnt * sizeof(float));
  if (fread(v, 4, cnt, f) != cnt) exit(1);
  fclose(f);
  return v;
}

static uint32_t *read_truth(const char *path, int *out_nq, int *out_k) {
  FILE *f = fopen(path, "rb");
  if (!f) { perror(path); exit(1); }
  uint32_t hdr[2];
  if (fread(hdr, 4, 2, f) != 2) exit(1);
  *out_nq = (int)hdr[0]; *out_k = (int)hdr[1];
  size_t cnt = (size_t)hdr[0] * hdr[1];
  uint32_t *t = (uint32_t *)malloc(cnt * 4);
  if (fread(t, 4, cnt, f) != cnt) exit(1);
  fclose(f);
  return t;
}

static uint64_t mix60(uint64_t h, uint64_t x) {
  return ((h ^ (x & 0xffffffffULL)) * 1099511628211ULL) & 0x0fffffffffffffffULL;
}

int main(int argc, char **argv) {
  const char *dir = (argc > 1) ? argv[1] : "/tmp/alien_search_bench";
  char pb[512], pq[512], pt[512];
  snprintf(pb, sizeof(pb), "%s/hnsw_base.bin", dir);
  snprintf(pq, sizeof(pq), "%s/hnsw_queries.bin", dir);
  snprintf(pt, sizeof(pt), "%s/hnsw_truth.bin", dir);
  int n, dim, nq, qdim, tnq, k;
  float *base = read_vecs(pb, &n, &dim);
  float *qs = read_vecs(pq, &nq, &qdim);
  uint32_t *truth = read_truth(pt, &tnq, &k);

  double t0 = now_ms();
  Hnsw h = build_hnsw(base, n, dim, 16, 128, 42);
  double t1 = now_ms();

  int ef = 64;
  int *vis = (int *)calloc((size_t)n, sizeof(int));
  int gen = 0;
  Heap cand = {(Cand *)malloc((size_t)(ef * 8 + 64) * sizeof(Cand)), 0, ef * 8 + 64};
  Heap res = {(Cand *)malloc((size_t)(ef + 8) * sizeof(Cand)), 0, ef + 8};
  int *all_out = (int *)malloc((size_t)nq * k * sizeof(int));
  Cand tmp[128];

  for (int qi = 0; qi < nq; qi++) {
    const float *qv = qs + (size_t)qi * dim;
    double n2 = dot_f32(qv, qv, dim);
    double qinv = n2 > 0.0 ? 1.0 / sqrt(n2) : 0.0;
    int ep = h.ep;
    double epd = dist_q(&h, qv, qinv, ep);
    for (int lvl = h.max_layer; lvl >= 1; lvl--) {
      for (;;) {
        int changed = 0;
        int *adj = adj_ptr(&h, ep, lvl);
        int deg = adj[0];
        for (int j = 1; j <= deg; j++) {
          int nb = adj[j];
          double nd = dist_q(&h, qv, qinv, nb);
          if (better_c(nd, nb, epd, ep)) { ep = nb; epd = nd; changed = 1; }
        }
        if (!changed) break;
      }
    }
    search_layer(&h, qv, qinv, ep, epd, 0, ef, vis, &gen, &cand, &res);
    int rlen = res.len;
    for (int i = rlen - 1; i >= 0; i--) tmp[i] = heap_pop_max(&res);
    for (int j = 0; j < k; j++) all_out[qi * k + j] = (j < rlen) ? tmp[j].id : -1;
  }
  double t2 = now_ms();

  double rec_sum = 0.0;
  uint64_t chk = 146959810393466560ULL;
  for (int qi = 0; qi < nq; qi++) {
    int hit = 0;
    for (int j = 0; j < k; j++) {
      int id = all_out[qi * k + j];
      chk = mix60(chk, (uint64_t)id);
      for (int u = 0; u < k; u++) {
        if ((uint32_t)id == truth[qi * k + u]) { hit++; break; }
      }
    }
    rec_sum += (double)hit / (double)k;
  }
  double bms = t1 - t0, qms = t2 - t1;
  double qps = (qms > 0.0) ? ((double)nq * 1000.0 / qms) : 0.0;
  printf("RESULT arm=c_hnsw_o3 build_ms=%.2f query_ms=%.2f qps=%.1f recall10=%.4f checksum=%llu\n",
         bms, qms, qps, rec_sum / (double)nq, (unsigned long long)chk);
  free(all_out);
  free(res.data);
  free(cand.data);
  free(vis);
  free(h.l0);
  free(h.up);
  free(h.up_off);
  free(h.node_level);
  free(h.invs);
  free(truth);
  free(qs);
  free(base);
  return 0;
}
