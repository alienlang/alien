/*
 * Isolated-Process Vector Reopen & Memory Benchmark for Proposal 5 Part 1 (Wave P2-1a)
 * (docs/ALIEN-EXT-BYTES-R2-P2-ADDENDUM.md section 5.1).
 *
 * Measures two matched C-host arms on the identical finalized 10k x 384-dim ADMH v1 file:
 *   1. alien_admh_v1_mmap       : adm_db_vec_reopen_file(ADM_VEC_IMPORT_INPLACE_IMMUTABLE) over POSIX mmap
 *   2. alien_admh_v1_heap_view  : identical binary with mmap_override = 2 (heap ext-bytes-from-str VectorSegView)
 * Plus optional separate timing modes:
 *   - --certify-lanes           : ADM_VEC_IMPORT_INPLACE_IMMUTABLE | ADM_VEC_IMPORT_CERTIFY_LANES
 *   - --copy-on-mutable         : ADM_VEC_IMPORT_COPY_ON_MUTABLE
 *
 * Samples /proc/self/status (VmHWM, RssAnon, RssFile) right after open and after 50 ANN queries,
 * verifies Recall@10 against the frozen exact oracle, and emits deterministic 64-bit FNV-1a parity hash.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

typedef struct Buf {
    uint8_t *data;
    size_t len;
    size_t cap;
} Buf;

static void buf_init(Buf *b, size_t cap) {
    b->data = (uint8_t *)malloc(cap);
    b->len = 0u;
    b->cap = cap;
}

static void buf_free(Buf *b) {
    free(b->data);
    b->data = NULL;
    b->len = b->cap = 0u;
}

static void buf_put(Buf *b, const void *p, size_t n) {
    if (b->len + n > b->cap) {
        size_t nc = b->cap * 2u;
        while (nc < b->len + n) nc *= 2u;
        b->data = (uint8_t *)realloc(b->data, nc);
        b->cap = nc;
    }
    if (n > 0u) memcpy(b->data + b->len, p, n);
    b->len += n;
}

static void buf_u8(Buf *b, uint8_t v) { buf_put(b, &v, 1u); }
static void buf_u32(Buf *b, uint32_t v) { uint8_t t[4]; adm_put_le32(t, v); buf_put(b, t, 4u); }
static void buf_i64(Buf *b, int64_t v) { uint8_t t[8]; adm_put_le64(t, (uint64_t)v); buf_put(b, t, 8u); }
static void mv_null(Buf *b) { buf_u8(b, 0u); }
static void mv_bool(Buf *b, bool v) { buf_u8(b, v ? 2u : 1u); }
static void mv_int(Buf *b, int64_t v) { buf_u8(b, 3u); buf_i64(b, v); }
static void mv_real(Buf *b, double v) {
    uint64_t bits = 0u;
    memcpy(&bits, &v, 8u);
    buf_u8(b, 4u);
    buf_i64(b, (int64_t)bits);
}
static void mv_str(Buf *b, const char *s) { size_t n = strlen(s); buf_u8(b, 5u); buf_u32(b, (uint32_t)n); buf_put(b, s, n); }
static void mv_bytes(Buf *b, const void *p, size_t n) { buf_u8(b, 6u); buf_u32(b, (uint32_t)n); buf_put(b, p, n); }
static void mv_list(Buf *b, uint32_t n) { buf_u8(b, 7u); buf_u32(b, n); }

static void finish_admq(Buf *out, uint32_t op, const Buf *body) {
    out->len = 0u;
    uint32_t tot = (uint32_t)(16u + body->len + 4u);
    buf_put(out, "ADMQ", 4u);
    buf_u32(out, 1u);
    buf_u32(out, tot);
    buf_u32(out, op);
    buf_put(out, body->data, body->len);
    uint32_t crc = adm_crc32c(out->data, out->len);
    buf_u32(out, crc);
}

typedef struct MvCur {
    const uint8_t *p;
    size_t len;
    size_t pos;
} MvCur;

static bool mv_rd_list(MvCur *c, uint32_t *cnt) {
    if (c->pos + 5u > c->len || c->p[c->pos] != 7u) return false;
    *cnt = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    return true;
}

static bool mv_rd_int(MvCur *c, int64_t *v) {
    if (c->pos + 9u > c->len || c->p[c->pos] != 3u) return false;
    *v = (int64_t)adm_get_le64(c->p + c->pos + 1u);
    c->pos += 9u;
    return true;
}

static bool mv_rd_real(MvCur *c, double *v, uint64_t *bits_out) {
    if (c->pos + 9u > c->len || c->p[c->pos] != 4u) return false;
    uint64_t bits = adm_get_le64(c->p + c->pos + 1u);
    memcpy(v, &bits, 8u);
    if (bits_out != NULL) *bits_out = bits;
    c->pos += 9u;
    return true;
}

static double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

typedef struct MemSnap {
    uint64_t vm_hwm_kib;
    uint64_t rss_anon_kib;
    uint64_t rss_file_kib;
} MemSnap;

static MemSnap sample_proc_status(void) {
    MemSnap m = {0u, 0u, 0u};
#if defined(__APPLE__)
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0 && ru.ru_maxrss > 0) {
        m.vm_hwm_kib = (uint64_t)ru.ru_maxrss / 1024u;
    }
    return m;
#else
    FILE *fp = fopen("/proc/self/status", "r");
    if (fp == NULL) return m;
    char line[256];
    while (fgets(line, sizeof(line), fp) != NULL) {
        if (strncmp(line, "VmHWM:", 6u) == 0) {
            (void)sscanf(line + 6, "%" SCNu64, &m.vm_hwm_kib);
        } else if (strncmp(line, "RssAnon:", 8u) == 0) {
            (void)sscanf(line + 8, "%" SCNu64, &m.rss_anon_kib);
        } else if (strncmp(line, "RssFile:", 8u) == 0) {
            (void)sscanf(line + 8, "%" SCNu64, &m.rss_file_kib);
        }
    }
    fclose(fp);
    return m;
#endif
}

static int cmp_double(const void *a, const void *b) {
    double da = *(const double *)a;
    double db = *(const double *)b;
    return (da < db) ? -1 : ((da > db) ? 1 : 0);
}

static uint64_t fnv1a_u64(uint64_t h, uint64_t v) {
    for (int i = 0; i < 8; i++) {
        h ^= (v >> (i * 8)) & 0xFFu;
        h *= UINT64_C(1099511628211);
    }
    return h;
}

static void build_create_vec_db(Buf *out) {
    Buf body;
    buf_init(&body, 512u);
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1); mv_str(&body, "vecs"); mv_int(&body, 1); mv_str(&body, "id");
      mv_int(&body, 0); mv_int(&body, 0);
      mv_list(&body, 2u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "tag"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 64);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_NONE);
    mv_int(&body, ADM_DUR_CLASS_NONE);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    mv_int(&body, 65536);
    mv_int(&body, 1);
    mv_bytes(&body, "vecbench", 8u);
    mv_int(&body, 1);
    finish_admq(out, 1u, &body);
    buf_free(&body);
}

/* Binary query/oracle file format written by run_r2_vector_bench.aln:
 * u32 nq, u32 dim, u32 k, u32 ef_search,
 * followed by nq * dim f64 LE query lanes,
 * followed by nq * k i64 LE oracle top-k PKs,
 * followed by nq * k u64 LE oracle top-k exact f64 score bits. */
typedef struct QueryFixture {
    uint32_t nq;
    uint32_t dim;
    uint32_t k;
    uint32_t ef_search;
    double *queries;
    int64_t *oracle_pks;
    uint64_t *oracle_bits;
} QueryFixture;

static bool load_queries(const char *path, QueryFixture *qf) {
    memset(qf, 0, sizeof(*qf));
    FILE *fp = fopen(path, "rb");
    if (fp == NULL) return false;
    uint8_t hdr[16];
    if (fread(hdr, 1u, 16u, fp) != 16u) {
        fclose(fp);
        return false;
    }
    qf->nq = adm_get_le32(hdr);
    qf->dim = adm_get_le32(hdr + 4u);
    qf->k = adm_get_le32(hdr + 8u);
    qf->ef_search = adm_get_le32(hdr + 12u);
    size_t qcnt = (size_t)qf->nq * (size_t)qf->dim;
    size_t ocnt = (size_t)qf->nq * (size_t)qf->k;
    qf->queries = (double *)malloc(qcnt * sizeof(double));
    qf->oracle_pks = (int64_t *)malloc(ocnt * sizeof(int64_t));
    qf->oracle_bits = (uint64_t *)malloc(ocnt * sizeof(uint64_t));
    if (qf->queries == NULL || qf->oracle_pks == NULL || qf->oracle_bits == NULL) {
        free(qf->queries);
        free(qf->oracle_pks);
        free(qf->oracle_bits);
        fclose(fp);
        return false;
    }
    if (fread(qf->queries, sizeof(double), qcnt, fp) != qcnt ||
        fread(qf->oracle_pks, sizeof(int64_t), ocnt, fp) != ocnt ||
        fread(qf->oracle_bits, sizeof(uint64_t), ocnt, fp) != ocnt) {
        free(qf->queries);
        free(qf->oracle_pks);
        free(qf->oracle_bits);
        fclose(fp);
        return false;
    }
    fclose(fp);
    return true;
}

static void free_queries(QueryFixture *qf) {
    free(qf->queries);
    free(qf->oracle_pks);
    free(qf->oracle_bits);
}

/* Evict admh_path from OS page cache and count remaining resident pages via mincore(). */
static int64_t evict_and_mincore(const char *path) {
    int efd = open(path, O_RDONLY | O_CLOEXEC);
    if (efd < 0) return -1;
    struct stat st;
    if (fstat(efd, &st) < 0 || st.st_size <= 0) {
        close(efd);
        return -1;
    }
#if defined(__APPLE__)
    /* Darwin lacks posix_fadvise(POSIX_FADV_DONTNEED); F_NOCACHE + msync(MS_INVALIDATE)
     * is best-effort and actual residual residency is reported honestly via mincore(). */
    (void)fsync(efd);
    (void)fcntl(efd, F_NOCACHE, 1);
#else
    (void)posix_fadvise(efd, 0, 0, POSIX_FADV_DONTNEED);
#endif
    size_t sz = (size_t)st.st_size;
    long pgsz = sysconf(_SC_PAGESIZE);
    size_t pg = (pgsz >= 4096) ? (size_t)pgsz : 4096u;
    size_t npg = (sz + pg - 1u) / pg;
    void *p = mmap(NULL, sz, PROT_READ, MAP_PRIVATE, efd, 0);
    close(efd);
    if (p == MAP_FAILED) return -1;
#if defined(__APPLE__)
    (void)msync(p, sz, MS_INVALIDATE);
    char *vec = (char *)calloc(npg, 1u);
#else
    unsigned char *vec = (unsigned char *)calloc(npg, 1u);
#endif
    if (vec == NULL) {
        munmap(p, sz);
        return -1;
    }
    int64_t res = 0;
    if (mincore(p, sz, vec) == 0) {
        for (size_t i = 0u; i < npg; i++) {
            if ((((unsigned char)vec[i]) & 1u) != 0u) res++;
        }
    } else {
        res = -1;
    }
    free(vec);
    munmap(p, sz);
    return res;
}

int main(int argc, char **argv) {
    if (argc < 5) {
        fprintf(stderr, "usage: %s <db_dir> <admh_path> <queries_bin> <mode: mmap|heap_view|certify|copy> [--evict]\n",
                argv[0]);
        return 2;
    }
    const char *db_dir = argv[1];
    const char *admh_path = argv[2];
    const char *q_path = argv[3];
    const char *mode = argv[4];
    bool evict = (argc >= 6 && strcmp(argv[5], "--evict") == 0);

    bool use_heap_view = (strcmp(mode, "heap_view") == 0);
    uint32_t import_flags = ADM_VEC_IMPORT_INPLACE_IMMUTABLE;
    if (strcmp(mode, "certify") == 0) {
        import_flags = ADM_VEC_IMPORT_INPLACE_IMMUTABLE | ADM_VEC_IMPORT_CERTIFY_LANES;
    } else if (strcmp(mode, "copy") == 0) {
        import_flags = ADM_VEC_IMPORT_COPY_ON_MUTABLE;
    }

    QueryFixture qf;
    if (!load_queries(q_path, &qf)) {
        fprintf(stderr, "failed to load queries from %s\n", q_path);
        return 3;
    }

    int64_t mincore_res = -1;
    if (evict) {
        mincore_res = evict_and_mincore(admh_path);
    }

    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", db_dir);
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = db_dir;
    cfg.process_budget_bytes = UINT64_C(256) * 1024u * 1024u;

    AdmShell *sh = NULL;
    if (adm_shell_create_direct(&cfg, &sh) != ADM_OK) {
        fprintf(stderr, "adm_shell_create_direct failed\n");
        free_queries(&qf);
        return 4;
    }
    bool need_writable = (strcmp(mode, "copy") == 0);
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    /* Ensure host DB shell exists (excluded from reopen timer, matching common timing boundary). */
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf cmsg;
    buf_init(&cmsg, 1024u);
    build_create_vec_db(&cmsg);
    (void)adm_db_create(sh, "r2vec_bench", ADM_DUR_MODE_NONE, UINT64_C(64) * 1024u * 1024u,
                        cmsg.data, cmsg.len, resp, 262144u, &rlen);
    buf_free(&cmsg);

    if (!need_writable) {
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
    }
    AdmOpenOpts opts;
    memset(&opts, 0, sizeof(opts));
    opts.require_writable = need_writable ? 1 : 0;
    opts.mmap_override = use_heap_view ? 2 : 1;
    AdmDbHandle *db = NULL;
    int32_t w = 0, deg = 0;
    int32_t ost = adm_db_open_with_opts(sh, "r2vec_bench", &opts, &db, &w, &deg);
    if (ost != ADM_OK) {
        fprintf(stderr, "adm_db_open_with_opts failed: %d\n", ost);
        free(resp);
        (void)adm_shell_destroy(sh);
        free_queries(&qf);
        return 5;
    }

    /* Pre-encode all 50 ANN OP-VECTOR-SEARCH ADMQ frames + exact=true probe for query 0 outside timing. */
    Buf *qmsgs = (Buf *)calloc(qf.nq, sizeof(Buf));
    Buf ex0_msg;
    buf_init(&ex0_msg, 4096u);
    Buf body;
    buf_init(&body, 4096u);
    for (uint32_t qi = 0u; qi < qf.nq; qi++) {
        body.len = 0u;
        mv_list(&body, 8u);
        mv_int(&body, 1);
        mv_list(&body, qf.dim);
        for (uint32_t j = 0u; j < qf.dim; j++) {
            mv_real(&body, qf.queries[(size_t)qi * qf.dim + j]);
        }
        mv_int(&body, (int64_t)qf.k);
        mv_int(&body, (int64_t)qf.ef_search);
        mv_bool(&body, false);
        mv_null(&body);
        mv_null(&body);
        mv_real(&body, 60.0);
        buf_init(&qmsgs[qi], 4096u);
        finish_admq(&qmsgs[qi], 21u, &body);
        if (qi == 0u) {
            body.len = 0u;
            mv_list(&body, 8u);
            mv_int(&body, 1);
            mv_list(&body, qf.dim);
            for (uint32_t j = 0u; j < qf.dim; j++) {
                mv_real(&body, qf.queries[j]);
            }
            mv_int(&body, (int64_t)qf.k);
            mv_int(&body, (int64_t)qf.ef_search);
            mv_bool(&body, true);
            mv_null(&body);
            mv_null(&body);
            mv_real(&body, 60.0);
            finish_admq(&ex0_msg, 21u, &body);
        }
    }
    buf_free(&body);

    /* Timed reopen: file open -> usable index ready for search! */
    int64_t live_cnt = 0, shard_cnt = 0;
    double t0 = now_ms();
    int32_t rst = adm_db_vec_reopen_file(db, 1, 1, admh_path, UINT64_C(64) * 1024u * 1024u,
                                         import_flags, &live_cnt, &shard_cnt);
    double open_ms = now_ms() - t0;
    if (rst != ADM_OK) {
        fprintf(stderr, "adm_db_vec_reopen_file failed: %d\n", rst);
        buf_free(&ex0_msg);
        for (uint32_t qi = 0u; qi < qf.nq; qi++) buf_free(&qmsgs[qi]);
        free(qmsgs);
        free(resp);
        (void)adm_db_close(db);
        (void)adm_shell_destroy(sh);
        free_queries(&qf);
        return 6;
    }
    MemSnap m_open = sample_proc_status();

    /* Run 50 ANN queries, recording per-query latency, Recall@10, shared-PK bit parity, and FNV-1a parity hash. */
    double *qlats = (double *)malloc(qf.nq * sizeof(double));
    uint64_t parity_hash = UINT64_C(14695981039346656037);
    uint64_t recall_hits = 0u;
    uint64_t recall_total = (uint64_t)qf.nq * (uint64_t)qf.k;
    bool shared_pk_score_parity = true;

    for (uint32_t qi = 0u; qi < qf.nq; qi++) {
        double qt0 = now_ms();
        int32_t qst = adm_db_exec_raw(db, qmsgs[qi].data, qmsgs[qi].len, resp, 262144u, &rlen);
        double qdt = now_ms() - qt0;
        qlats[qi] = qdt;
        if (qst != ADM_OK || rlen < 20u || adm_get_le32(resp + 12u) != 0u) {
            fprintf(stderr, "query %u failed: qst=%d admr=%u\n", qi, qst, rlen >= 16u ? adm_get_le32(resp + 12u) : 999u);
            return 7;
        }
        MvCur cur = { resp + 16u, rlen - 20u, 0u };
        uint32_t oc = 0u, hc = 0u;
        if (!mv_rd_list(&cur, &oc) || oc != 1u || !mv_rd_list(&cur, &hc)) {
            fprintf(stderr, "bad query response shape\n");
            return 8;
        }
        const int64_t *ora = qf.oracle_pks + (size_t)qi * qf.k;
        const uint64_t *obits = qf.oracle_bits + (size_t)qi * qf.k;
        for (uint32_t hi = 0u; hi < hc; hi++) {
            uint32_t pc = 0u;
            int64_t pk = 0;
            double sc = 0.0;
            uint64_t bits = 0u;
            if (!mv_rd_list(&cur, &pc) || pc != 2u || !mv_rd_int(&cur, &pk) || !mv_rd_real(&cur, &sc, &bits)) {
                fprintf(stderr, "bad hit pair\n");
                return 9;
            }
            parity_hash = fnv1a_u64(parity_hash, (uint64_t)pk);
            parity_hash = fnv1a_u64(parity_hash, bits);
            for (uint32_t oi = 0u; oi < qf.k; oi++) {
                if (ora[oi] == pk) {
                    recall_hits++;
                    if (obits[oi] != bits) {
                        shared_pk_score_parity = false;
                    }
                    break;
                }
            }
        }
    }
    MemSnap m_after = sample_proc_status();

    /* Verify exact=true ordered (pk, f64_bits(score)) parity against exact oracle on query 0! */
    bool exact_parity_ok = false;
    {
        int32_t est = adm_db_exec_raw(db, ex0_msg.data, ex0_msg.len, resp, 262144u, &rlen);
        if (est == ADM_OK && rlen >= 20u && adm_get_le32(resp + 12u) == 0u) {
            MvCur cur = { resp + 16u, rlen - 20u, 0u };
            uint32_t oc = 0u, hc = 0u;
            if (mv_rd_list(&cur, &oc) && oc == 1u && mv_rd_list(&cur, &hc) && hc == qf.k) {
                exact_parity_ok = true;
                for (uint32_t hi = 0u; hi < hc; hi++) {
                    uint32_t pc = 0u;
                    int64_t pk = 0;
                    double sc = 0.0;
                    uint64_t bits = 0u;
                    if (!mv_rd_list(&cur, &pc) || pc != 2u || !mv_rd_int(&cur, &pk) || !mv_rd_real(&cur, &sc, &bits) ||
                        pk != qf.oracle_pks[hi] || bits != qf.oracle_bits[hi]) {
                        exact_parity_ok = false;
                        break;
                    }
                }
            }
        }
    }

    qsort(qlats, qf.nq, sizeof(double), cmp_double);
    double p50 = qlats[qf.nq / 2u];
    uint32_t p99_idx = (uint32_t)((qf.nq * 99u) / 100u);
    if (p99_idx >= qf.nq) p99_idx = qf.nq - 1u;
    double p99 = qlats[p99_idx];
    double recall = (double)recall_hits / (double)recall_total;

    printf("{\"arm\":\"%s\",\"evicted\":%s,\"mincore_res\":%" PRId64 ",\"live\":%" PRId64 ",\"shards\":%" PRId64 ","
           "\"open_ms\":%.3f,\"ann_p50_ms\":%.3f,\"ann_p99_ms\":%.3f,\"recall_at_10\":%.4f,"
           "\"open_rss_anon_kib\":%" PRIu64 ",\"open_rss_file_kib\":%" PRIu64 ",\"open_vm_hwm_kib\":%" PRIu64 ","
           "\"after_rss_anon_kib\":%" PRIu64 ",\"after_vm_hwm_kib\":%" PRIu64 ","
           "\"exact_parity_ok\":%s,\"shared_pk_score_parity_ok\":%s,"
           "\"parity_hash\":\"%016" PRIx64 "\"}\n",
           mode, evict ? "true" : "false", mincore_res, live_cnt, shard_cnt, open_ms, p50, p99, recall,
           m_open.rss_anon_kib, m_open.rss_file_kib, m_open.vm_hwm_kib,
           m_after.rss_anon_kib, m_after.vm_hwm_kib,
           exact_parity_ok ? "true" : "false", shared_pk_score_parity ? "true" : "false",
           parity_hash);

    free(qlats);
    buf_free(&ex0_msg);
    for (uint32_t qi = 0u; qi < qf.nq; qi++) buf_free(&qmsgs[qi]);
    free(qmsgs);
    free(resp);
    (void)adm_db_close(db);
    (void)adm_shell_destroy(sh);
    free_queries(&qf);
    return 0;
}
