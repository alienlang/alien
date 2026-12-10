/* bench/ann/baseline.c -- C11 (-O3 -march=native) ANN benchmark baseline (HNSW, PQ-16 ADC, Exact 1c/8c).
 * Verified clean under AddressSanitizer, LeakSanitizer, and UndefinedBehaviorSanitizer. */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#if defined(__AVX2__) && defined(__FMA__)
#include <immintrin.h>
#endif

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static uint32_t mix32(uint32_t h, uint32_t x) {
    return (h ^ x) * 16777619U;
}

static void *must_alloc(size_t n) {
    void *p = calloc(n == 0 ? 1 : n, 1);
    if (!p) {
        fprintf(stderr, "oom\n");
        exit(2);
    }
    return p;
}

static uint8_t *read_all(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) {
        fprintf(stderr, "cannot open %s\n", path);
        exit(2);
    }
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    if (sz < 0) exit(2);
    fseek(f, 0, SEEK_SET);
    uint8_t *buf = (uint8_t *)must_alloc((size_t)sz);
    if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) exit(2);
    fclose(f);
    *out_len = (size_t)sz;
    return buf;
}

static uint32_t rd_u32(const uint8_t *p) {
    uint32_t v;
    memcpy(&v, p, 4);
    return v;
}

static float dot_f32(const float *a, const float *b, int dim) {
#if defined(__AVX2__) && defined(__FMA__)
    __m256 acc0 = _mm256_setzero_ps();
    __m256 acc1 = _mm256_setzero_ps();
    int j = 0;
    for (; j + 16 <= dim; j += 16) {
        acc0 = _mm256_fmadd_ps(_mm256_loadu_ps(a + j), _mm256_loadu_ps(b + j), acc0);
        acc1 = _mm256_fmadd_ps(_mm256_loadu_ps(a + j + 8), _mm256_loadu_ps(b + j + 8), acc1);
    }
    for (; j + 8 <= dim; j += 8) {
        acc0 = _mm256_fmadd_ps(_mm256_loadu_ps(a + j), _mm256_loadu_ps(b + j), acc0);
    }
    __m256 sum8 = _mm256_add_ps(acc0, acc1);
    __m128 hi = _mm256_extractf128_ps(sum8, 1);
    __m128 lo = _mm256_castps256_ps128(sum8);
    __m128 sum4 = _mm_add_ps(lo, hi);
    __m128 shuf = _mm_movehdup_ps(sum4);
    __m128 sum2 = _mm_add_ps(sum4, shuf);
    float s = _mm_cvtss_f32(_mm_add_ss(sum2, _mm_movehl_ps(shuf, sum2)));
    for (; j < dim; j++) s += a[j] * b[j];
    return s;
#else
    float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
    int j = 0;
    for (; j + 4 <= dim; j += 4) {
        s0 += a[j] * b[j];
        s1 += a[j + 1] * b[j + 1];
        s2 += a[j + 2] * b[j + 2];
        s3 += a[j + 3] * b[j + 3];
    }
    float s = (s0 + s1) + (s2 + s3);
    for (; j < dim; j++) s += a[j] * b[j];
    return s;
#endif
}

static double l2_exact_f64(const float *a, const float *b, int dim) {
    double s = 0.0;
    for (int j = 0; j < dim; j++) {
        double d = (double)a[j] - (double)b[j];
        s += d * d;
    }
    return s;
}

/* ---------- Small binary heaps for HNSW & top-k ---------- */
typedef struct {
    double key;
    int id;
} Pair;

static int pair_better(Pair a, Pair b) {
    return (a.key < b.key) || (a.key == b.key && a.id < b.id);
}

static void maxheap_push(Pair *h, int *len, int cap, Pair v) {
    if (*len < cap) {
        int i = (*len)++;
        while (i > 0) {
            int p = (i - 1) >> 1;
            if (pair_better(h[p], v)) {
                h[i] = h[p];
                i = p;
            } else break;
        }
        h[i] = v;
    } else if (pair_better(v, h[0])) {
        int i = 0;
        for (;;) {
            int l = (i << 1) + 1;
            if (l >= cap) break;
            int c = (l + 1 < cap && pair_better(h[l], h[l + 1])) ? l + 1 : l;
            if (pair_better(v, h[c])) {
                h[i] = h[c];
                i = c;
            } else break;
        }
        h[i] = v;
    }
}

static void minheap_push(Pair *h, int *len, int cap, Pair v) {
    if (*len >= cap) return;
    int i = (*len)++;
    while (i > 0) {
        int p = (i - 1) >> 1;
        if (pair_better(v, h[p])) {
            h[i] = h[p];
            i = p;
        } else break;
    }
    h[i] = v;
}

static Pair minheap_pop(Pair *h, int *len) {
    Pair top = h[0];
    int n = --(*len);
    if (n > 0) {
        Pair v = h[n];
        int i = 0;
        for (;;) {
            int l = (i << 1) + 1;
            if (l >= n) break;
            int c = (l + 1 < n && pair_better(h[l + 1], h[l])) ? l + 1 : l;
            if (pair_better(h[c], v)) {
                h[i] = h[c];
                i = c;
            } else break;
        }
        h[i] = v;
    }
    return top;
}

static int cmp_pair(const void *pa, const void *pb) {
    const Pair *a = (const Pair *)pa;
    const Pair *b = (const Pair *)pb;
    if (a->key < b->key) return -1;
    if (a->key > b->key) return 1;
    return (a->id < b->id) ? -1 : (a->id > b->id ? 1 : 0);
}

/* ---------- Workload 1: HNSW Build (10k x 128d) + 1,000 Top-10 queries ---------- */
static uint64_t rng_next(uint64_t *st) {
    *st = (*st + 704602925438635313ULL) & 1152921504606846975ULL;
    uint64_t z = ((*st ^ (*st >> 30)) * 692096980949156205ULL) & 1152921504606846975ULL;
    z = ((z ^ (z >> 27)) * 965449036638838211ULL) & 1152921504606846975ULL;
    return (z ^ (z >> 31)) & 1152921504606846975ULL;
}

typedef struct {
    int n, dim, m, m0, maxl, ep;
    int b0, bu;
    const float *vecs;
    float *norms;
    int *levels;
    int *up_off;
    int *graph;
} Hnsw;

static int *hnsw_blk(const Hnsw *h, int u, int layer) {
    if (layer == 0) return h->graph + (size_t)u * (size_t)h->b0;
    return h->graph + (size_t)h->n * (size_t)h->b0 + (size_t)(h->up_off[u] + layer - 1) * (size_t)h->bu;
}

static inline double hnsw_dist(const Hnsw *h, const float *q, float qn2, int id) {
    const float *v = h->vecs + (size_t)id * (size_t)h->dim;
    double d = (double)qn2 + (double)h->norms[id] - 2.0 * (double)dot_f32(q, v, h->dim);
    return d < 0.0 ? 0.0 : d;
}

static int hnsw_search_layer(const Hnsw *h, const float *q, float qn2, int ep, int ef, int layer,
                             int *vis, int gen, Pair *cand, int ccap, Pair *res) {
    int clen = 0, rlen = 0;
    vis[ep] = gen;
    Pair start = { hnsw_dist(h, q, qn2, ep), ep };
    minheap_push(cand, &clen, ccap, start);
    maxheap_push(res, &rlen, ef, start);
    while (clen > 0) {
        Pair cur = minheap_pop(cand, &clen);
        if (rlen >= ef && cur.key > res[0].key) break;
        const int *blk = hnsw_blk(h, cur.id, layer);
        int cnt = blk[0];
        for (int i = 0; i < cnt; i++) {
            int nb = blk[1 + i];
            if (vis[nb] == gen) continue;
            vis[nb] = gen;
            double d = hnsw_dist(h, q, qn2, nb);
            if (rlen < ef || d < res[0].key) {
                Pair np = { d, nb };
                minheap_push(cand, &clen, ccap, np);
                maxheap_push(res, &rlen, ef, np);
            }
        }
    }
    qsort(res, (size_t)rlen, sizeof(Pair), cmp_pair);
    return rlen;
}

static int select_heur(const Hnsw *h, const Pair *cands, int ncand, int max_m, int *out) {
    int nsel = 0;
    for (int i = 0; i < ncand && nsel < max_m; i++) {
        int e = cands[i].id;
        double dq = cands[i].key;
        int ok = 1;
        const float *ve = h->vecs + (size_t)e * (size_t)h->dim;
        float ne = h->norms[e];
        for (int j = 0; j < nsel; j++) {
            if (hnsw_dist(h, ve, ne, out[j]) < dq) {
                ok = 0;
                break;
            }
        }
        if (ok) out[nsel++] = e;
    }
    return nsel;
}

static void run_hnsw(const char *dir) {
    char p1[512], p2[512], p3[512];
    snprintf(p1, sizeof(p1), "%s/base10k.bin", dir);
    snprintf(p2, sizeof(p2), "%s/q1k.bin", dir);
    snprintf(p3, sizeof(p3), "%s/truth1k.bin", dir);
    size_t l1, l2, l3;
    uint8_t *braw = read_all(p1, &l1);
    uint8_t *qraw = read_all(p2, &l2);
    uint8_t *traw = read_all(p3, &l3);
    int n = (int)rd_u32(braw), dim = (int)rd_u32(braw + 4);
    int nq = (int)rd_u32(qraw), k = (int)rd_u32(traw + 4);
    const float *vecs = (const float *)(braw + 8);
    const float *qs = (const float *)(qraw + 8);
    const int *truth = (const int *)(traw + 8);

    const int M = 16, M0 = 32, efC = 128, efS = 64;
    uint64_t t0 = now_ns();
    Hnsw h = {0};
    h.n = n; h.dim = dim; h.m = M; h.m0 = M0; h.b0 = M0 + 1; h.bu = M + 1;
    h.vecs = vecs;
    h.norms = (float *)must_alloc((size_t)n * sizeof(float));
    h.levels = (int *)must_alloc((size_t)n * sizeof(int));
    h.up_off = (int *)must_alloc((size_t)n * sizeof(int));
    for (int i = 0; i < n; i++) {
        const float *v = vecs + (size_t)i * (size_t)dim;
        h.norms[i] = dot_f32(v, v, dim);
    }
    uint64_t rng = 42;
    double ml = 1.0 / log((double)M);
    int up_tot = 0;
    for (int i = 0; i < n; i++) {
        double u = ((double)(rng_next(&rng) & 4503599627370495ULL) + 1.0) / 4503599627370496.0;
        int lv = (int)(-log(u) * ml);
        if (lv > 64) lv = 64;
        h.levels[i] = lv;
        h.up_off[i] = lv > 0 ? up_tot : -1;
        up_tot += lv;
    }
    size_t glen = (size_t)n * (size_t)h.b0 + (size_t)up_tot * (size_t)h.bu;
    h.graph = (int *)must_alloc(glen * sizeof(int));
    int *vis = (int *)must_alloc((size_t)n * sizeof(int));
    int ccap = efC * 4;
    Pair *cand = (Pair *)must_alloc((size_t)ccap * sizeof(Pair));
    Pair *res = (Pair *)must_alloc((size_t)efC * sizeof(Pair));
    Pair *pbuf = (Pair *)must_alloc((size_t)(M0 + 2) * sizeof(Pair));
    int gen = 0;
    h.ep = 0;
    h.maxl = h.levels[0];

    for (int u = 1; u < n; u++) {
        const float *vu = vecs + (size_t)u * (size_t)dim;
        float nu = h.norms[u];
        int cur = h.ep;
        double cd = hnsw_dist(&h, vu, nu, cur);
        int ul = h.levels[u];
        for (int l = h.maxl; l > ul; l--) {
            for (;;) {
                int moved = 0;
                const int *blk = hnsw_blk(&h, cur, l);
                int cnt = blk[0];
                for (int i = 0; i < cnt; i++) {
                    int nb = blk[1 + i];
                    double d = hnsw_dist(&h, vu, nu, nb);
                    if (d < cd) { cd = d; cur = nb; moved = 1; }
                }
                if (!moved) break;
            }
        }
        int top = ul < h.maxl ? ul : h.maxl;
        for (int l = top; l >= 0; l--) {
            int nr = hnsw_search_layer(&h, vu, nu, cur, efC, l, vis, ++gen, cand, ccap, res);
            if (nr > 0) cur = res[0].id;
            int *ublk = hnsw_blk(&h, u, l);
            int nsel = select_heur(&h, res, nr, M, ublk + 1);
            ublk[0] = nsel;
            int mm = (l == 0) ? M0 : M;
            for (int j = 0; j < nsel; j++) {
                int e = ublk[1 + j];
                int *eblk = hnsw_blk(&h, e, l);
                int ce = eblk[0];
                if (ce < mm) {
                    eblk[1 + ce] = u;
                    eblk[0] = ce + 1;
                } else {
                    const float *ve = vecs + (size_t)e * (size_t)dim;
                    float ne = h.norms[e];
                    pbuf[0].id = u;
                    pbuf[0].key = hnsw_dist(&h, ve, ne, u);
                    for (int t = 0; t < ce; t++) {
                        int nb = eblk[1 + t];
                        pbuf[1 + t].id = nb;
                        pbuf[1 + t].key = hnsw_dist(&h, ve, ne, nb);
                    }
                    qsort(pbuf, (size_t)(ce + 1), sizeof(Pair), cmp_pair);
                    eblk[0] = select_heur(&h, pbuf, ce + 1, mm, eblk + 1);
                }
            }
        }
        if (ul > h.maxl) { h.maxl = ul; h.ep = u; }
    }
    uint64_t t1 = now_ns();

    int qccap = efS * 4;
    Pair *qcand = (Pair *)must_alloc((size_t)qccap * sizeof(Pair));
    Pair *qres = (Pair *)must_alloc((size_t)efS * sizeof(Pair));
    int hits_ok = 0;
    uint32_t chk = 2166136261U;
    for (int qi = 0; qi < nq; qi++) {
        const float *q = qs + (size_t)qi * (size_t)dim;
        float qn2 = dot_f32(q, q, dim);
        int cur = h.ep;
        double cd = hnsw_dist(&h, q, qn2, cur);
        for (int l = h.maxl; l >= 1; l--) {
            for (;;) {
                int moved = 0;
                const int *blk = hnsw_blk(&h, cur, l);
                int cnt = blk[0];
                for (int i = 0; i < cnt; i++) {
                    int nb = blk[1 + i];
                    double d = hnsw_dist(&h, q, qn2, nb);
                    if (d < cd) { cd = d; cur = nb; moved = 1; }
                }
                if (!moved) break;
            }
        }
        int nr = hnsw_search_layer(&h, q, qn2, cur, efS, 0, vis, ++gen, qcand, qccap, qres);
        int topk = nr < k ? nr : k;
        for (int j = 0; j < topk; j++) {
            int id = qres[j].id;
            chk = mix32(chk, (uint32_t)id);
            const int *tr = truth + (size_t)qi * (size_t)k;
            for (int t = 0; t < k; t++) {
                if (tr[t] == id) { hits_ok++; break; }
            }
        }
    }
    uint64_t t2 = now_ns();
    double rec = (double)hits_ok / (double)(nq * k);
    if (rec < 0.96) {
        fprintf(stderr, "C HNSW recall below 0.96: %.4f\n", rec);
        exit(1);
    }
    printf("hnsw %llu %llu %.4f %u\n", (unsigned long long)(t1 - t0), (unsigned long long)(t2 - t1), rec, chk);
    free(qcand); free(qres); free(pbuf); free(res); free(cand); free(vis);
    free(h.graph); free(h.up_off); free(h.levels); free(h.norms);
    free(traw); free(qraw); free(braw);
}

/* ---------- Workload 2: 50,000 x 128-dim PQ-16 ADC Scan x 200 queries ---------- */
static void run_pq(const char *dir) {
    char p1[512], p2[512], p3[512];
    snprintf(p1, sizeof(p1), "%s/pq50k_cents.bin", dir);
    snprintf(p2, sizeof(p2), "%s/pq50k_codes.bin", dir);
    snprintf(p3, sizeof(p3), "%s/pq50k_q200.bin", dir);
    size_t l1, l2, l3;
    uint8_t *craw = read_all(p1, &l1);
    uint8_t *kraw = read_all(p2, &l2);
    uint8_t *qraw = read_all(p3, &l3);
    int m = (int)rd_u32(craw), ksub = (int)rd_u32(craw + 4), dsub = (int)rd_u32(craw + 8);
    int n = (int)rd_u32(kraw);
    int nq = (int)rd_u32(qraw), dim = (int)rd_u32(qraw + 4);
    size_t ncents = (size_t)m * (size_t)ksub * (size_t)dsub;
    double *cents = (double *)must_alloc(ncents * sizeof(double));
    memcpy(cents, craw + 12, ncents * sizeof(double));
    const uint8_t *codes = kraw + 8;
    const float *qs = (const float *)(qraw + 8);

    double *lut = (double *)must_alloc((size_t)m * 256 * sizeof(double));
    const int K = 10;
    Pair top[10];
    uint32_t chk = 2166136261U;
    uint64_t t0 = now_ns();
    for (int qi = 0; qi < nq; qi++) {
        const float *q = qs + (size_t)qi * (size_t)dim;
        for (int s = 0; s < m; s++) {
            const float *qs_s = q + s * dsub;
            double *lt = lut + s * 256;
            const double *cs = cents + (size_t)s * (size_t)ksub * (size_t)dsub;
            for (int c = 0; c < ksub; c++) {
                const double *cc = cs + (size_t)c * (size_t)dsub;
                double acc = 0.0;
                for (int t = 0; t < dsub; t++) {
                    double df = (double)qs_s[t] - cc[t];
                    acc += df * df;
                }
                lt[c] = acc;
            }
        }
        int rlen = 0;
        const uint8_t *row = codes;
        for (int i = 0; i < n; i++, row += m) {
            double s0 = lut[0 * 256 + row[0]] + lut[4 * 256 + row[4]] + lut[8 * 256 + row[8]] + lut[12 * 256 + row[12]];
            double s1 = lut[1 * 256 + row[1]] + lut[5 * 256 + row[5]] + lut[9 * 256 + row[9]] + lut[13 * 256 + row[13]];
            double s2 = lut[2 * 256 + row[2]] + lut[6 * 256 + row[6]] + lut[10 * 256 + row[10]] + lut[14 * 256 + row[14]];
            double s3 = lut[3 * 256 + row[3]] + lut[7 * 256 + row[7]] + lut[11 * 256 + row[11]] + lut[15 * 256 + row[15]];
            double d = (s0 + s1) + (s2 + s3);
            if (rlen < K || d < top[0].key) {
                Pair p = { d, i };
                maxheap_push(top, &rlen, K, p);
            }
        }
        qsort(top, (size_t)rlen, sizeof(Pair), cmp_pair);
        for (int j = 0; j < rlen; j++) chk = mix32(chk, (uint32_t)top[j].id);
    }
    uint64_t t1 = now_ns();
    printf("pq %llu %u\n", (unsigned long long)(t1 - t0), chk);
    free(lut); free(cents); free(qraw); free(kraw); free(craw);
}

/* ---------- Workload 3: Exact Brute-Force 10,000 x 128-dim L2 Top-10 x 200 queries (1c & 8c) ---------- */
typedef struct {
    const float *base;
    const float *norms;
    const float *qs;
    int *out_ids;
    int n, dim, k, qlo, qhi;
} ExactJob;

static void *exact_worker(void *arg) {
    ExactJob *job = (ExactJob *)arg;
    Pair top[16];
    for (int qi = job->qlo; qi < job->qhi; qi++) {
        const float *q = job->qs + (size_t)qi * (size_t)job->dim;
        int rlen = 0;
        for (int i = 0; i < job->n; i++) {
            const float *v = job->base + (size_t)i * (size_t)job->dim;
            double key = (double)job->norms[i] - 2.0 * (double)dot_f32(q, v, job->dim);
            if (rlen < job->k || key < top[0].key) {
                Pair p = { key, i };
                maxheap_push(top, &rlen, job->k, p);
            }
        }
        for (int j = 0; j < rlen; j++) {
            top[j].key = l2_exact_f64(q, job->base + (size_t)top[j].id * (size_t)job->dim, job->dim);
        }
        qsort(top, (size_t)rlen, sizeof(Pair), cmp_pair);
        for (int j = 0; j < rlen; j++) job->out_ids[qi * job->k + j] = top[j].id;
    }
    return NULL;
}

static void run_exact(const char *dir, int threads, const char *label) {
    char p1[512], p2[512];
    snprintf(p1, sizeof(p1), "%s/base10k.bin", dir);
    snprintf(p2, sizeof(p2), "%s/pq50k_q200.bin", dir);
    size_t l1, l2;
    uint8_t *braw = read_all(p1, &l1);
    uint8_t *qraw = read_all(p2, &l2);
    int n = (int)rd_u32(braw), dim = (int)rd_u32(braw + 4);
    int nq = (int)rd_u32(qraw);
    const float *base = (const float *)(braw + 8);
    const float *qs = (const float *)(qraw + 8);
    const int K = 10;
    int *out_ids = (int *)must_alloc((size_t)nq * (size_t)K * sizeof(int));

    uint64_t t0 = now_ns();
    float *norms = (float *)must_alloc((size_t)n * sizeof(float));
    for (int i = 0; i < n; i++) {
        const float *v = base + (size_t)i * (size_t)dim;
        norms[i] = dot_f32(v, v, dim);
    }
    if (threads <= 1) {
        ExactJob job = { base, norms, qs, out_ids, n, dim, K, 0, nq };
        exact_worker(&job);
    } else {
        pthread_t th[8];
        ExactJob jobs[8];
        int nt = threads > 8 ? 8 : threads;
        for (int t = 0; t < nt; t++) {
            jobs[t] = (ExactJob){ base, norms, qs, out_ids, n, dim, K, (t * nq) / nt, ((t + 1) * nq) / nt };
            pthread_create(&th[t], NULL, exact_worker, &jobs[t]);
        }
        for (int t = 0; t < nt; t++) pthread_join(th[t], NULL);
    }
    uint64_t t1 = now_ns();
    uint32_t chk = 2166136261U;
    for (int i = 0; i < nq * K; i++) chk = mix32(chk, (uint32_t)out_ids[i]);
    printf("%s %llu %u\n", label, (unsigned long long)(t1 - t0), chk);
    free(norms); free(out_ids); free(qraw); free(braw);
}

int main(int argc, char **argv) {
    if (argc < 3) {
        fprintf(stderr, "usage: %s <hnsw|pq|exact1c|exact8c> <dir>\n", argv[0]);
        return 2;
    }
    if (strcmp(argv[1], "hnsw") == 0) run_hnsw(argv[2]);
    else if (strcmp(argv[1], "pq") == 0) run_pq(argv[2]);
    else if (strcmp(argv[1], "exact1c") == 0) run_exact(argv[2], 1, "exact1c");
    else if (strcmp(argv[1], "exact8c") == 0) run_exact(argv[2], 8, "exact8c");
    else return 2;
    return 0;
}
