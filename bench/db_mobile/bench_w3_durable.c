/*
 * bench/db_mobile/bench_w3_durable.c -- Equal-work W3 Durable POSIX OLTP Benchmark.
 *
 * Apples-to-apples comparison on the same 10,000-row table with full POSIX fsync:
 *   - AlienDB Mobile: real adm_db_create/adm_db_open/adm_db_exec_raw + adm_store_posix.c
 *     WAL fdatasync/fsync (durability=full, linked with profile_core_native.o).
 *   - SQLite3: WAL mode + PRAGMA synchronous=FULL.
 *
 * Measures:
 *   1. 2,000 point PK reads (OP-GET vs SELECT WHERE id = ?)
 *   2. 500 x 50-row PK range scans (OP-QUERY AccPkRange vs SELECT WHERE id BETWEEN ? AND ? LIMIT 50)
 *   3. 100 single-row durable commits (1 row/txn with fsync)
 *   4. 1,000-row batched durable commit (1 txn with fsync)
 *   5. Cold reopen from disk + post-reopen point verification
 *   6. Peak VmHWM (KiB from /proc/self/status)
 *
 * Usage: bench_w3_durable <alien|sqlite> <work_dir>
 * Outputs strict single-line JSON on stdout.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

#include <inttypes.h>
#include <sqlite3.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define SEED_ROWS        10000
#define SEED_BATCH       1000
#define N_POINT_READS    2000
#define N_RANGE_SCANS    500
#define RANGE_WIDTH      50
#define N_SINGLE_COMMITS 100
#define BATCH_COMMIT_N   1000

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static uint64_t read_vmhwm_kb(void) {
    FILE *f = fopen("/proc/self/status", "r");
    if (f == NULL) return 0u;
    char line[256];
    uint64_t kb = 0u;
    while (fgets(line, sizeof(line), f) != NULL) {
        if (strncmp(line, "VmHWM:", 6u) == 0) {
            unsigned long long v = 0ull;
            if (sscanf(line + 6, "%llu", &v) == 1) kb = (uint64_t)v;
            break;
        }
    }
    fclose(f);
    return kb;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a;
    uint64_t y = *(const uint64_t *)b;
    return (x < y) ? -1 : ((x > y) ? 1 : 0);
}

static double pct_us(uint64_t *arr, size_t n, double p) {
    if (n == 0u) return 0.0;
    qsort(arr, n, sizeof(uint64_t), cmp_u64);
    size_t idx = (size_t)(p * (double)(n - 1u));
    return (double)arr[idx] / 1000.0;
}

static uint32_t xorshift32(uint32_t *state) {
    uint32_t x = *state;
    x ^= (x << 13);
    x ^= (x >> 17);
    x ^= (x << 5);
    *state = x;
    return x;
}

static void make_row_body(int64_t pk, char *out, size_t cap) {
    snprintf(out, cap, "item-%06" PRId64 "-payload-v1-durable-oltp-record-%04" PRId64,
             pk, (pk * 7919) % 10000);
}

static int64_t make_row_val(int64_t pk) {
    return (pk * 2654435761LL) & 0x7FFFFFFFLL;
}

/* --------------------------------------------------------------------------
 * Minimal ADMQ/ADMR helpers for AlienDB Mobile
 * -------------------------------------------------------------------------- */
typedef struct Buf {
    uint8_t *data;
    size_t len;
    size_t cap;
} Buf;

static void die(const char *msg);

static void *xmalloc(size_t n) {
    void *p = malloc(n > 0u ? n : 1u);
    if (p == NULL) die("OOM malloc");
    return p;
}

static uint64_t fnv1a_mix_u64(uint64_t h, uint64_t v) {
    for (int i = 0; i < 8; i++) {
        h ^= (v >> (i * 8)) & 0xFFu;
        h *= UINT64_C(1099511628211);
    }
    return h;
}

static uint64_t fnv1a_mix_bytes(uint64_t h, const uint8_t *p, size_t n) {
    h = fnv1a_mix_u64(h, (uint64_t)n);
    for (size_t i = 0u; i < n; i++) {
        h ^= (uint64_t)p[i];
        h *= UINT64_C(1099511628211);
    }
    return h;
}

static uint64_t hash_row(uint64_t h, int64_t pk, int64_t val, const uint8_t *body, size_t blen) {
    h = fnv1a_mix_u64(h, (uint64_t)pk);
    h = fnv1a_mix_u64(h, (uint64_t)val);
    return fnv1a_mix_bytes(h, body, blen);
}

static void sq_check(sqlite3 *db, int rc, int want, const char *ctx) {
    if (rc != want) {
        fprintf(stderr, "[BENCH-FAIL] sqlite %s rc=%d want=%d (%s)\n", ctx, rc, want,
                db ? sqlite3_errmsg(db) : "?");
        exit(1);
    }
}

static void buf_init(Buf *b, size_t cap) {
    b->data = (uint8_t *)xmalloc(cap);
    b->len = 0u;
    b->cap = cap;
}

static void buf_free(Buf *b) {
    free(b->data);
    b->data = NULL;
    b->len = 0u;
    b->cap = 0u;
}

static void buf_reserve(Buf *b, size_t add) {
    if (add > SIZE_MAX - b->len) die("buf_reserve overflow");
    if (b->len + add <= b->cap) return;
    if (b->cap > (SIZE_MAX - add - 4096u) / 2u) die("buf_reserve cap overflow");
    size_t ncap = b->cap * 2u + add + 4096u;
    uint8_t *np = (uint8_t *)realloc(b->data, ncap);
    if (np == NULL) die("OOM realloc");
    b->data = np;
    b->cap = ncap;
}

static void buf_put(Buf *b, const void *p, size_t n) {
    buf_reserve(b, n);
    memcpy(b->data + b->len, p, n);
    b->len += n;
}

static void buf_u8(Buf *b, uint8_t v) { buf_put(b, &v, 1u); }
static void buf_u32(Buf *b, uint32_t v) {
    uint8_t t[4];
    adm_put_le32(t, v);
    buf_put(b, t, 4u);
}
static void buf_i64(Buf *b, int64_t v) {
    uint8_t t[8];
    adm_put_le64(t, (uint64_t)v);
    buf_put(b, t, 8u);
}

static void mv_bool(Buf *b, bool v) { buf_u8(b, v ? 2u : 1u); }
static void mv_int(Buf *b, int64_t v) { buf_u8(b, 3u); buf_i64(b, v); }
static void mv_str(Buf *b, const char *s) {
    uint32_t n = (uint32_t)strlen(s);
    buf_u8(b, 5u);
    buf_u32(b, n);
    buf_put(b, s, n);
}
static void mv_bytes(Buf *b, const uint8_t *p, size_t n) {
    buf_u8(b, 6u);
    buf_u32(b, (uint32_t)n);
    if (n > 0u) buf_put(b, p, n);
}
static void mv_list(Buf *b, uint32_t cnt) { buf_u8(b, 7u); buf_u32(b, cnt); }

static void finish_admq(Buf *msg, uint32_t op, const Buf *body) {
    msg->len = 0u;
    uint32_t total = (uint32_t)(16u + body->len + 4u);
    buf_put(msg, "ADMQ", 4u);
    buf_u32(msg, 1u);
    buf_u32(msg, total);
    buf_u32(msg, op);
    buf_put(msg, body->data, body->len);
    uint32_t crc = adm_crc32c(msg->data, msg->len);
    buf_u32(msg, crc);
}

typedef struct MvCur {
    const uint8_t *p;
    size_t len;
    size_t pos;
} MvCur;

static bool admr_ok(const uint8_t *resp, size_t len, MvCur *cur) {
    if (len < 21u || memcmp(resp, "ADMR", 4u) != 0) return false;
    if (adm_get_le32(resp + 4) != 1u || adm_get_le32(resp + 8) != (uint32_t)len) return false;
    if (adm_get_le32(resp + len - 4u) != adm_crc32c(resp, len - 4u)) return false;
    if (adm_get_le32(resp + 12) != 0u) return false;
    cur->p = resp + 16;
    cur->len = len - 20u;
    cur->pos = 0u;
    return true;
}

static bool mv_rd_list(MvCur *c, uint32_t *cnt) {
    if (c->pos + 5u > c->len || c->p[c->pos] != 7u) return false;
    *cnt = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    return true;
}

static bool mv_rd_bool(MvCur *c, bool *v) {
    if (c->pos + 1u > c->len || (c->p[c->pos] != 1u && c->p[c->pos] != 2u)) return false;
    *v = (c->p[c->pos] == 2u);
    c->pos += 1u;
    return true;
}

static bool mv_rd_int(MvCur *c, int64_t *v) {
    if (c->pos + 9u > c->len || c->p[c->pos] != 3u) return false;
    *v = (int64_t)adm_get_le64(c->p + c->pos + 1u);
    c->pos += 9u;
    return true;
}

static bool mv_rd_span(MvCur *c, uint8_t tag, const uint8_t **out_p, size_t *out_n) {
    if (c->pos + 5u > c->len || c->p[c->pos] != tag) return false;
    uint32_t n = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    if (c->pos + n > c->len) return false;
    *out_p = c->p + c->pos;
    *out_n = n;
    c->pos += n;
    return true;
}

static void die(const char *msg) {
    fprintf(stderr, "[BENCH-FAIL] %s\n", msg);
    exit(1);
}

static void alien_insert_batch(AdmDbHandle *db, uint64_t log_seq, int64_t start_pk, int count,
                               Buf *body, Buf *msg, uint8_t *resp, size_t rcap) {
    (void)log_seq;
    body->len = 0u;
    mv_list(body, 2u);
    mv_list(body, (uint32_t)count);
    char text[96];
    for (int i = 0; i < count; i++) {
        int64_t pk = start_pk + i;
        make_row_body(pk, text, sizeof(text));
        mv_list(body, 3u);
        mv_int(body, 1); /* insert */
        mv_int(body, 1); /* tid=1 */
        mv_list(body, 2u);
          mv_int(body, pk);
          mv_list(body, 3u);
            mv_int(body, pk);
            mv_int(body, make_row_val(pk));
            mv_str(body, text);
    }
    mv_int(body, INT64_C(256) * 1024 * 1024);

    finish_admq(msg, 16u, body);
    size_t rlen = 0u;
    MvCur cur;
    if (adm_db_write_raw(db, msg->data, msg->len, 1, resp, rcap, &rlen) != ADM_OK ||
        !admr_ok(resp, rlen, &cur)) {
        die("adm_db_write_raw");
    }
}

static void alien_checkpoint(AdmDbHandle *db, int64_t ckpt_id, Buf *body, Buf *msg,
                             uint8_t *resp, size_t rcap) {
    (void)ckpt_id;
    (void)body;
    (void)msg;
    size_t rlen = 0u;
    if (adm_db_maintain_checkpoint(db, resp, rcap, &rlen) != ADM_OK) {
        die("adm_db_maintain_checkpoint");
    }
}

static void run_alien(const char *wdir) {
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", wdir);

    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = wdir;
    cfg.process_budget_bytes = UINT64_C(128) * 1024u * 1024u;
    AdmShell *sh = NULL;
    if (adm_shell_create_direct(&cfg, &sh) != ADM_OK) die("adm_shell_create_direct");
    if (adm_shell_set_mmap_enabled(sh, true) != ADM_OK) die("adm_shell_set_mmap_enabled");
    uint8_t det_cls = adm_store_detect_class(adm_shell_store(sh));
    uint8_t run_cls = (det_cls >= ADM_DUR_CLASS_TERM) ? det_cls : ADM_DUR_CLASS_TERM;
    adm_shell_store(sh)->faults.override_class = (int)run_cls;

    size_t rcap = 2u * 1024u * 1024u;
    uint8_t *resp = (uint8_t *)xmalloc(rcap);
    Buf body, msg;
    buf_init(&body, 262144u);
    buf_init(&msg, 262144u);

    uint8_t salt[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1); mv_str(&body, "items"); mv_int(&body, 1); mv_str(&body, "id");
      mv_int(&body, 0); mv_int(&body, 0);
      mv_list(&body, 3u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "val"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 3); mv_str(&body, "body"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 256);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_FULL);
    mv_int(&body, (int64_t)run_cls);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    mv_int(&body, 0);
    mv_int(&body, 1);
    mv_bytes(&body, salt, sizeof(salt));
    mv_int(&body, 1);
    finish_admq(&msg, 1u, &body);

    size_t rlen = 0u;
    if (adm_db_create(sh, "w3_bench", ADM_DUR_MODE_FULL, UINT64_C(64) * 1024u * 1024u,
                      msg.data, msg.len, resp, rcap, &rlen) != ADM_OK) {
        die("adm_db_create");
    }

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    if (adm_db_open(sh, "w3_bench", 1, &db, &w, &d) != ADM_OK || w != 1 || d != 0) die("adm_db_open");

    /* Seed 10,000 rows in 10 durable 1,000-row batches. */
    uint64_t t_seed0 = now_ns();
    for (int off = 0; off < SEED_ROWS; off += SEED_BATCH) {
        alien_insert_batch(db, 2u, (int64_t)(off + 1), SEED_BATCH, &body, &msg, resp, rcap);
    }
    double seed_ms = (double)(now_ns() - t_seed0) / 1e6;

    /* 1. Point PK reads (2,000 deterministic lookups; timer covers direct R1 lookup + full row decode). */
    uint64_t *pt_lat = (uint64_t *)xmalloc(N_POINT_READS * sizeof(uint64_t));
    uint32_t rng = 0xCAFEBABEu;
    uint64_t pt_hash = UINT64_C(14695981039346656037);
    uint64_t t_pt0 = now_ns();
    for (int i = 0; i < N_POINT_READS; i++) {
        int64_t pk = (int64_t)(xorshift32(&rng) % SEED_ROWS) + 1;
        uint64_t t0 = now_ns();
        size_t blen = 0u;
        if (adm_db_get_pk(db, 1, pk, resp, rcap, &blen) != ADM_OK) {
            die("adm_db_get_pk");
        }
        MvCur cur = { resp, blen, 0u };

        uint32_t cnt = 0u, rpair = 0u, rcnt = 0u;
        bool found = false;
        int64_t pk_key = 0, rpk = 0, rval = 0;
        const uint8_t *bp = NULL;
        size_t bn = 0u;
        if (!mv_rd_list(&cur, &cnt) || cnt != 2u || !mv_rd_bool(&cur, &found) || !found ||
            !mv_rd_list(&cur, &rpair) || rpair != 2u || !mv_rd_int(&cur, &pk_key) ||
            !mv_rd_list(&cur, &rcnt) || rcnt != 3u || !mv_rd_int(&cur, &rpk) ||
            !mv_rd_int(&cur, &rval) || !mv_rd_span(&cur, 5u, &bp, &bn) ||
            pk_key != pk || rpk != pk || cur.pos != cur.len) {
            die("decode OP-GET");
        }
        pt_lat[i] = now_ns() - t0;
        pt_hash = hash_row(pt_hash, rpk, rval, bp, bn);
    }
    double pt_total_s = (double)(now_ns() - t_pt0) / 1e9;
    double pt_p50 = pct_us(pt_lat, N_POINT_READS, 0.50);
    double pt_p99 = pct_us(pt_lat, N_POINT_READS, 0.99);
    double pt_ops = (double)N_POINT_READS / pt_total_s;

    /* 2. 50-row PK range scans (500 scans; timer covers direct R1 range scan + full row decode + order check). */
    uint64_t *rg_lat = (uint64_t *)xmalloc(N_RANGE_SCANS * sizeof(uint64_t));
    rng = 0xDEADBEEFu;
    uint64_t rg_hash = UINT64_C(14695981039346656037);
    uint64_t t_rg0 = now_ns();
    for (int i = 0; i < N_RANGE_SCANS; i++) {
        int64_t lo = (int64_t)(xorshift32(&rng) % (SEED_ROWS - RANGE_WIDTH)) + 1;
        int64_t hi = lo + RANGE_WIDTH - 1;

        uint64_t t0 = now_ns();
        size_t blen = 0u;
        if (adm_db_range_pk(db, 1, lo, hi, RANGE_WIDTH, resp, rcap, &blen) != ADM_OK) {
            die("adm_db_range_pk");
        }
        MvCur cur = { resp, blen, 0u };

        uint32_t rows_c = 0u;
        if (!mv_rd_list(&cur, &rows_c) || rows_c != RANGE_WIDTH) {
            die("decode OP-QUERY header");
        }
        int64_t prev_pk = lo - 1;
        for (uint32_t j = 0u; j < rows_c; j++) {
            uint32_t rpair = 0u, cols = 0u;
            int64_t pk_key = 0, rpk = 0, rval = 0;
            const uint8_t *bp = NULL;
            size_t bn = 0u;
            if (!mv_rd_list(&cur, &rpair) || rpair != 2u || !mv_rd_int(&cur, &pk_key) ||
                !mv_rd_list(&cur, &cols) || cols != 3u || !mv_rd_int(&cur, &rpk) ||
                !mv_rd_int(&cur, &rval) || !mv_rd_span(&cur, 5u, &bp, &bn) ||
                pk_key != rpk || rpk <= prev_pk || rpk < lo || rpk > hi) {
                die("decode OP-QUERY row");
            }
            prev_pk = rpk;
            rg_hash = hash_row(rg_hash, rpk, rval, bp, bn);
        }
        if (cur.pos != cur.len) {
            die("decode OP-QUERY trailing bytes");
        }
        rg_lat[i] = now_ns() - t0;
    }
    double rg_total_s = (double)(now_ns() - t_rg0) / 1e9;
    double rg_p50 = pct_us(rg_lat, N_RANGE_SCANS, 0.50);
    double rg_p99 = pct_us(rg_lat, N_RANGE_SCANS, 0.99);
    double rg_ops = (double)N_RANGE_SCANS / rg_total_s;

    /* 3. 100 single-row durable commits (full WAL fdatasync per row). */
    uint64_t *sc_lat = (uint64_t *)xmalloc(N_SINGLE_COMMITS * sizeof(uint64_t));
    uint64_t t_sc0 = now_ns();
    for (int i = 0; i < N_SINGLE_COMMITS; i++) {
        uint64_t t0 = now_ns();
        alien_insert_batch(db, 2u, (int64_t)(SEED_ROWS + 1 + i), 1, &body, &msg, resp, rcap);
        sc_lat[i] = now_ns() - t0;
    }
    double sc_total_s = (double)(now_ns() - t_sc0) / 1e9;
    double sc_p50_ms = pct_us(sc_lat, N_SINGLE_COMMITS, 0.50) / 1000.0;
    double sc_p99_ms = pct_us(sc_lat, N_SINGLE_COMMITS, 0.99) / 1000.0;
    double sc_ops = (double)N_SINGLE_COMMITS / sc_total_s;

    /* 4. 1,000-row batched durable commit (single WAL fsync). */
    uint64_t t_bc0 = now_ns();
    alien_insert_batch(db, 2u, (int64_t)(SEED_ROWS + N_SINGLE_COMMITS + 1), BATCH_COMMIT_N,
                       &body, &msg, resp, rcap);
    double bc_ms = (double)(now_ns() - t_bc0) / 1e6;
    double bc_rows_s = (double)BATCH_COMMIT_N / (bc_ms / 1000.0);

    /* 5. Checkpoint to ADRS v2 row segment (matching sqlite3_close WAL checkpoint), close, cold reopen + verify PK=11100. */
    if (adm_db_set_seg_format(db, 2) != ADM_OK) die("adm_db_set_seg_format");
    alien_checkpoint(db, 1, &body, &msg, resp, rcap);
    if (adm_db_close(db) != ADM_OK) die("adm_db_close");
    db = NULL;

    AdmOpenOptsV2 ropts;
    memset(&ropts, 0, sizeof(ropts));
    ropts.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    ropts.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    ropts.require_writable = 1;
    ropts.open_verify = ADM_OPEN_VERIFY_LAZY_BLOCK;
    ropts.seg_format_override = 2;

    uint64_t t_re0 = now_ns();
    if (adm_db_open_with_opts2(sh, "w3_bench", &ropts, &db, &w, &d) != ADM_OK || w != 1 || d != 0) {
        die("adm_db_open_with_opts2 reopen");
    }
    int64_t last_pk = SEED_ROWS + N_SINGLE_COMMITS + BATCH_COMMIT_N;
    size_t re_blen = 0u;
    if (adm_db_get_pk(db, 1, last_pk, resp, rcap, &re_blen) != ADM_OK) {
        die("adm_db_get_pk reopen");
    }
    MvCur cur = { resp, re_blen, 0u };
    double reopen_ms = (double)(now_ns() - t_re0) / 1e6;

    uint32_t cnt = 0u, rpair = 0u, rcnt = 0u;
    bool found = false;
    int64_t pk_key = 0, rpk = 0, rval = 0;
    const uint8_t *bp = NULL;
    size_t bn = 0u;
    bool reopen_ok = mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found &&
                     mv_rd_list(&cur, &rpair) && rpair == 2u && mv_rd_int(&cur, &pk_key) &&
                     mv_rd_list(&cur, &rcnt) && rcnt == 3u && mv_rd_int(&cur, &rpk) &&
                     mv_rd_int(&cur, &rval) && mv_rd_span(&cur, 5u, &bp, &bn) &&
                     rpk == last_pk && rval == make_row_val(last_pk);
    if (!reopen_ok) die("alien reopen verify failed");

    /* Full post-reopen row digest across all 1..last_pk rows (matches SQLite full reopen scan). */
    uint64_t reopen_digest = UINT64_C(14695981039346656037);
    for (int64_t lo = 1; lo <= last_pk; lo += 200) {
        int64_t hi = lo + 199;
        if (hi > last_pk) hi = last_pk;
        size_t blen = 0u;
        if (adm_db_range_pk(db, 1, lo, hi, 200, resp, rcap, &blen) != ADM_OK) {
            die("alien reopen range digest");
        }
        MvCur rcur = { resp, blen, 0u };
        uint32_t rows_c = 0u;
        if (!mv_rd_list(&rcur, &rows_c) || (int64_t)rows_c != (hi - lo + 1)) {
            die("alien reopen digest row count");
        }
        for (uint32_t j = 0u; j < rows_c; j++) {
            uint32_t rp2 = 0u, cols = 0u;
            int64_t pkk = 0, dk = 0, dv = 0;
            const uint8_t *dbp = NULL;
            size_t dbn = 0u;
            if (!mv_rd_list(&rcur, &rp2) || rp2 != 2u || !mv_rd_int(&rcur, &pkk) ||
                !mv_rd_list(&rcur, &cols) || cols != 3u || !mv_rd_int(&rcur, &dk) ||
                !mv_rd_int(&rcur, &dv) || !mv_rd_span(&rcur, 5u, &dbp, &dbn) ||
                pkk != dk || dk != lo + (int64_t)j) {
                die("alien reopen digest row decode");
            }
            reopen_digest = hash_row(reopen_digest, dk, dv, dbp, dbn);
        }
        if (rcur.pos != rcur.len) die("alien reopen digest trailing");
    }

    if (adm_db_close(db) != ADM_OK) die("adm_db_close pre-full-reopen");
    db = NULL;

    /* Separate full-verification cold reopen (ADM_OPEN_VERIFY_FULL) for transparent comparison. */
    AdmOpenOptsV2 fopts = ropts;
    fopts.open_verify = ADM_OPEN_VERIFY_FULL;
    uint64_t t_fr0 = now_ns();
    if (adm_db_open_with_opts2(sh, "w3_bench", &fopts, &db, &w, &d) != ADM_OK || w != 1 || d != 0) {
        die("adm_db_open_with_opts2 full reopen");
    }
    size_t fr_blen = 0u;
    if (adm_db_get_pk(db, 1, last_pk, resp, rcap, &fr_blen) != ADM_OK) {
        die("adm_db_get_pk full reopen");
    }
    double reopen_full_verify_ms = (double)(now_ns() - t_fr0) / 1e6;

    /* 6. Symmetric first durable single-row commit on a fresh reopened handle (pre-builds ADMQ request
     *    before timer, matching SQLite's pre-prepared/bound statement on a fresh reopened handle). */
    if (adm_db_close(db) != ADM_OK) die("adm_db_close pre-first-commit");
    db = NULL;
    if (adm_db_open_with_opts2(sh, "w3_bench", &ropts, &db, &w, &d) != ADM_OK || w != 1 || d != 0) {
        die("adm_db_open_with_opts2 pre-first-commit");
    }
    {
        char fc_body[160];
        int64_t fc_pk = last_pk + 1;
        make_row_body(fc_pk, fc_body, sizeof(fc_body));
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
          mv_list(&body, 3u);
          mv_int(&body, 1);
          mv_int(&body, 1);
          mv_list(&body, 2u);
            mv_int(&body, fc_pk);
            mv_list(&body, 3u);
            mv_int(&body, fc_pk);
            mv_int(&body, make_row_val(fc_pk));
            mv_str(&body, fc_body);
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
    }
    size_t fc_rlen = 0u;
    uint64_t t_fc0 = now_ns();
    if (adm_db_write_raw(db, msg.data, msg.len, 1, resp, rcap, &fc_rlen) != ADM_OK) {
        die("adm_db_write_raw reopen first commit");
    }
    double reopen_first_commit_ms = (double)(now_ns() - t_fc0) / 1e6;
    if (fc_rlen < 20u || adm_get_le32(resp + 12u) != 0u) die("alien reopen first commit status");

    uint64_t vmhwm_kb = read_vmhwm_kb();

    if (adm_db_close(db) != ADM_OK) die("adm_db_close final");
    if (adm_shell_destroy(sh) != ADM_OK) die("adm_shell_destroy");
    free(sc_lat);
    free(rg_lat);
    free(pt_lat);
    buf_free(&body);
    buf_free(&msg);
    free(resp);

    printf("{\"engine\":\"alien_db_mobile\",\"durability\":\"full\",\"read_api\":\"direct_r1\",\"mmap_enabled\":true,"
           "\"seg_format\":2,\"reopen_verify_mode\":\"lazy_block\","
           "\"seed_rows\":%d,\"seed_ms\":%.3f,"
           "\"point_get_p50_us\":%.2f,\"point_get_p99_us\":%.2f,\"point_get_ops_s\":%.1f,"
           "\"range50_p50_us\":%.2f,\"range50_p99_us\":%.2f,\"range50_ops_s\":%.1f,"
           "\"single_commit_p50_ms\":%.3f,\"single_commit_p99_ms\":%.3f,\"single_commit_ops_s\":%.1f,"
           "\"batch1000_commit_ms\":%.3f,\"batch1000_rows_s\":%.1f,"
           "\"reopen_ms\":%.3f,\"reopen_full_verify_ms\":%.3f,\"reopen_first_commit_ms\":%.3f,\"reopen_ok\":true,"
           "\"reopen_page_cache\":\"uncontrolled_warm\","
           "\"reopen_digest\":\"%" PRIu64 "\",\"vmhwm_kb\":%" PRIu64 ","
           "\"point_hash\":\"%" PRIu64 "\",\"range_hash\":\"%" PRIu64 "\"}\n",
           SEED_ROWS, seed_ms, pt_p50, pt_p99, pt_ops, rg_p50, rg_p99, rg_ops,
           sc_p50_ms, sc_p99_ms, sc_ops, bc_ms, bc_rows_s, reopen_ms, reopen_full_verify_ms,
           reopen_first_commit_ms, reopen_digest, vmhwm_kb, pt_hash, rg_hash);
}

/* --------------------------------------------------------------------------
 * SQLite3 WAL + PRAGMA synchronous=FULL rival
 * -------------------------------------------------------------------------- */
static void sq_exec(sqlite3 *db, const char *sql) {
    char *err = NULL;
    if (sqlite3_exec(db, sql, NULL, NULL, &err) != SQLITE_OK) {
        fprintf(stderr, "[BENCH-FAIL] sqlite exec: %s (%s)\n", sql, err ? err : "?");
        sqlite3_free(err);
        exit(1);
    }
}

static void sq_enable_wal(sqlite3 *db) {
    sqlite3_stmt *st = NULL;
    if (sqlite3_prepare_v2(db, "PRAGMA journal_mode=WAL;", -1, &st, NULL) != SQLITE_OK) {
        die("prepare PRAGMA journal_mode=WAL");
    }
    sq_check(db, sqlite3_step(st), SQLITE_ROW, "step PRAGMA journal_mode=WAL");
    const char *mode = (const char *)sqlite3_column_text(st, 0);
    if (mode == NULL || strcmp(mode, "wal") != 0) {
        fprintf(stderr, "[BENCH-FAIL] expected WAL journal_mode, got: %s\n", mode ? mode : "NULL");
        sqlite3_finalize(st);
        exit(1);
    }
    sq_check(db, sqlite3_finalize(st), SQLITE_OK, "finalize PRAGMA journal_mode=WAL");
}

static void run_sqlite(const char *wdir) {
    char db_path[512];
    snprintf(db_path, sizeof(db_path), "%s/sqlite_w3.db", wdir);

    sqlite3 *db = NULL;
    if (sqlite3_open(db_path, &db) != SQLITE_OK) die("sqlite3_open");
    sq_enable_wal(db);
    sq_exec(db, "PRAGMA synchronous=FULL;");
    /* Match AlienDB Mobile mmap configuration so both engines use mmap fairly. */
    sq_exec(db, "PRAGMA mmap_size=67108864;");
    /* Disable WAL autocheckpoint so both engines measure pure WAL append+fdatasync without asymmetric checkpoints. */
    sq_exec(db, "PRAGMA wal_autocheckpoint=0;");
    sq_exec(db, "CREATE TABLE items (id INTEGER PRIMARY KEY, val INTEGER NOT NULL, body TEXT NOT NULL);");

    sqlite3_stmt *st_ins = NULL;
    if (sqlite3_prepare_v2(db, "INSERT INTO items(id, val, body) VALUES(?, ?, ?);", -1, &st_ins, NULL) != SQLITE_OK) {
        die("prepare insert");
    }

    /* Seed 10,000 rows in 10 durable 1,000-row batches. */
    char text[96];
    uint64_t t_seed0 = now_ns();
    for (int off = 0; off < SEED_ROWS; off += SEED_BATCH) {
        sq_exec(db, "BEGIN IMMEDIATE;");
        for (int i = 0; i < SEED_BATCH; i++) {
            int64_t pk = (int64_t)(off + 1 + i);
            make_row_body(pk, text, sizeof(text));
            sq_check(db, sqlite3_reset(st_ins), SQLITE_OK, "seed reset");
            sq_check(db, sqlite3_bind_int64(st_ins, 1, pk), SQLITE_OK, "seed bind 1");
            sq_check(db, sqlite3_bind_int64(st_ins, 2, make_row_val(pk)), SQLITE_OK, "seed bind 2");
            sq_check(db, sqlite3_bind_text(st_ins, 3, text, -1, SQLITE_STATIC), SQLITE_OK, "seed bind 3");
            sq_check(db, sqlite3_step(st_ins), SQLITE_DONE, "seed step");
        }
        sq_exec(db, "COMMIT;");
    }
    double seed_ms = (double)(now_ns() - t_seed0) / 1e6;

    /* 1. Point PK reads (2,000 deterministic lookups). */
    sqlite3_stmt *st_get = NULL;
    if (sqlite3_prepare_v2(db, "SELECT id, val, body FROM items WHERE id = ?;", -1, &st_get, NULL) != SQLITE_OK) {
        die("prepare get");
    }
    uint64_t *pt_lat = (uint64_t *)xmalloc(N_POINT_READS * sizeof(uint64_t));
    uint32_t rng = 0xCAFEBABEu;
    uint64_t pt_hash = UINT64_C(14695981039346656037);
    uint64_t t_pt0 = now_ns();
    for (int i = 0; i < N_POINT_READS; i++) {
        int64_t pk = (int64_t)(xorshift32(&rng) % SEED_ROWS) + 1;
        uint64_t t0 = now_ns();
        sq_check(db, sqlite3_reset(st_get), SQLITE_OK, "get reset");
        sq_check(db, sqlite3_bind_int64(st_get, 1, pk), SQLITE_OK, "get bind");
        sq_check(db, sqlite3_step(st_get), SQLITE_ROW, "sqlite point get");
        int64_t rpk = sqlite3_column_int64(st_get, 0);
        int64_t rval = sqlite3_column_int64(st_get, 1);
        const uint8_t *bp = (const uint8_t *)sqlite3_column_text(st_get, 2);
        int bn = sqlite3_column_bytes(st_get, 2);
        if (rpk != pk || bp == NULL || bn < 0) die("sqlite point get mismatch");
        pt_lat[i] = now_ns() - t0;
        pt_hash = hash_row(pt_hash, rpk, rval, bp, (size_t)bn);
    }
    double pt_total_s = (double)(now_ns() - t_pt0) / 1e9;
    double pt_p50 = pct_us(pt_lat, N_POINT_READS, 0.50);
    double pt_p99 = pct_us(pt_lat, N_POINT_READS, 0.99);
    double pt_ops = (double)N_POINT_READS / pt_total_s;

    /* 2. 50-row PK range scans (500 scans). */
    sqlite3_stmt *st_rng = NULL;
    if (sqlite3_prepare_v2(db, "SELECT id, val, body FROM items WHERE id >= ? AND id <= ? ORDER BY id LIMIT 50;",
                           -1, &st_rng, NULL) != SQLITE_OK) {
        die("prepare range");
    }
    uint64_t *rg_lat = (uint64_t *)xmalloc(N_RANGE_SCANS * sizeof(uint64_t));
    rng = 0xDEADBEEFu;
    uint64_t rg_hash = UINT64_C(14695981039346656037);
    uint64_t t_rg0 = now_ns();
    for (int i = 0; i < N_RANGE_SCANS; i++) {
        int64_t lo = (int64_t)(xorshift32(&rng) % (SEED_ROWS - RANGE_WIDTH)) + 1;
        int64_t hi = lo + RANGE_WIDTH - 1;
        uint64_t t0 = now_ns();
        sq_check(db, sqlite3_reset(st_rng), SQLITE_OK, "rng reset");
        sq_check(db, sqlite3_bind_int64(st_rng, 1, lo), SQLITE_OK, "rng bind lo");
        sq_check(db, sqlite3_bind_int64(st_rng, 2, hi), SQLITE_OK, "rng bind hi");
        int rows = 0;
        int rc = SQLITE_OK;
        int64_t prev_pk = lo - 1;
        while ((rc = sqlite3_step(st_rng)) == SQLITE_ROW) {
            int64_t rpk = sqlite3_column_int64(st_rng, 0);
            int64_t rval = sqlite3_column_int64(st_rng, 1);
            const uint8_t *bp = (const uint8_t *)sqlite3_column_text(st_rng, 2);
            int bn = sqlite3_column_bytes(st_rng, 2);
            if (bp == NULL || bn < 0 || rpk <= prev_pk || rpk < lo || rpk > hi) die("sqlite range row invalid");
            prev_pk = rpk;
            rg_hash = hash_row(rg_hash, rpk, rval, bp, (size_t)bn);
            rows++;
        }
        sq_check(db, rc, SQLITE_DONE, "sqlite range done");
        rg_lat[i] = now_ns() - t0;
        if (rows != RANGE_WIDTH) die("sqlite range row count");
    }
    double rg_total_s = (double)(now_ns() - t_rg0) / 1e9;
    double rg_p50 = pct_us(rg_lat, N_RANGE_SCANS, 0.50);
    double rg_p99 = pct_us(rg_lat, N_RANGE_SCANS, 0.99);
    double rg_ops = (double)N_RANGE_SCANS / rg_total_s;

    /* 3. 100 single-row durable commits (WAL + synchronous=FULL). */
    uint64_t *sc_lat = (uint64_t *)xmalloc(N_SINGLE_COMMITS * sizeof(uint64_t));
    uint64_t t_sc0 = now_ns();
    for (int i = 0; i < N_SINGLE_COMMITS; i++) {
        int64_t pk = (int64_t)(SEED_ROWS + 1 + i);
        make_row_body(pk, text, sizeof(text));
        uint64_t t0 = now_ns();
        sq_exec(db, "BEGIN IMMEDIATE;");
        sq_check(db, sqlite3_reset(st_ins), SQLITE_OK, "sc reset");
        sq_check(db, sqlite3_bind_int64(st_ins, 1, pk), SQLITE_OK, "sc bind 1");
        sq_check(db, sqlite3_bind_int64(st_ins, 2, make_row_val(pk)), SQLITE_OK, "sc bind 2");
        sq_check(db, sqlite3_bind_text(st_ins, 3, text, -1, SQLITE_STATIC), SQLITE_OK, "sc bind 3");
        sq_check(db, sqlite3_step(st_ins), SQLITE_DONE, "single commit step");
        sq_exec(db, "COMMIT;");
        sc_lat[i] = now_ns() - t0;
    }
    double sc_total_s = (double)(now_ns() - t_sc0) / 1e9;
    double sc_p50_ms = pct_us(sc_lat, N_SINGLE_COMMITS, 0.50) / 1000.0;
    double sc_p99_ms = pct_us(sc_lat, N_SINGLE_COMMITS, 0.99) / 1000.0;
    double sc_ops = (double)N_SINGLE_COMMITS / sc_total_s;

    /* 4. 1,000-row batched durable commit (single WAL fsync). */
    uint64_t t_bc0 = now_ns();
    sq_exec(db, "BEGIN IMMEDIATE;");
    for (int i = 0; i < BATCH_COMMIT_N; i++) {
        int64_t pk = (int64_t)(SEED_ROWS + N_SINGLE_COMMITS + 1 + i);
        make_row_body(pk, text, sizeof(text));
        sq_check(db, sqlite3_reset(st_ins), SQLITE_OK, "bc reset");
        sq_check(db, sqlite3_bind_int64(st_ins, 1, pk), SQLITE_OK, "bc bind 1");
        sq_check(db, sqlite3_bind_int64(st_ins, 2, make_row_val(pk)), SQLITE_OK, "bc bind 2");
        sq_check(db, sqlite3_bind_text(st_ins, 3, text, -1, SQLITE_STATIC), SQLITE_OK, "bc bind 3");
        sq_check(db, sqlite3_step(st_ins), SQLITE_DONE, "batch commit step");
    }
    sq_exec(db, "COMMIT;");
    double bc_ms = (double)(now_ns() - t_bc0) / 1e6;
    double bc_rows_s = (double)BATCH_COMMIT_N / (bc_ms / 1000.0);

    sq_check(db, sqlite3_finalize(st_ins), SQLITE_OK, "finalize ins");
    sq_check(db, sqlite3_finalize(st_get), SQLITE_OK, "finalize get");
    sq_check(db, sqlite3_finalize(st_rng), SQLITE_OK, "finalize rng");
    /* Explicit WAL checkpoint before close so both engines checkpoint explicitly before cold reopen. */
    int log_frames = -1, ckpt_frames = -1;
    int ck_rc = sqlite3_wal_checkpoint_v2(db, NULL, SQLITE_CHECKPOINT_TRUNCATE, &log_frames, &ckpt_frames);
    if (ck_rc != SQLITE_OK || log_frames < 0 || ckpt_frames != log_frames) {
        fprintf(stderr, "[BENCH-FAIL] sqlite3_wal_checkpoint_v2 rc=%d log=%d ckpt=%d\n", ck_rc, log_frames, ckpt_frames);
        exit(1);
    }
    if (sqlite3_close(db) != SQLITE_OK) die("sqlite3_close pre-reopen");
    db = NULL;

    /* 5. Reopen (uncontrolled page cache) + verify PK=11100 + full post-reopen row digest across 1..last_pk. */
    uint64_t t_re0 = now_ns();
    if (sqlite3_open(db_path, &db) != SQLITE_OK) die("sqlite3_open reopen");
    sq_enable_wal(db);
    sq_exec(db, "PRAGMA synchronous=FULL;");
    sq_exec(db, "PRAGMA mmap_size=67108864;");
    sq_exec(db, "PRAGMA wal_autocheckpoint=0;");
    if (sqlite3_prepare_v2(db, "SELECT id, val, body FROM items WHERE id = ?;", -1, &st_get, NULL) != SQLITE_OK) {
        die("prepare reopen get");
    }
    int64_t last_pk = SEED_ROWS + N_SINGLE_COMMITS + BATCH_COMMIT_N;
    sq_check(db, sqlite3_bind_int64(st_get, 1, last_pk), SQLITE_OK, "reopen bind");
    bool reopen_ok = false;
    if (sqlite3_step(st_get) == SQLITE_ROW) {
        int64_t rpk = sqlite3_column_int64(st_get, 0);
        int64_t rval = sqlite3_column_int64(st_get, 1);
        const uint8_t *bp = (const uint8_t *)sqlite3_column_text(st_get, 2);
        int bn = sqlite3_column_bytes(st_get, 2);
        reopen_ok = (rpk == last_pk && rval == make_row_val(last_pk) && bp != NULL && bn > 0);
    }
    double reopen_ms = (double)(now_ns() - t_re0) / 1e6;
    if (!reopen_ok) die("sqlite reopen verify failed");

    sqlite3_stmt *st_all = NULL;
    if (sqlite3_prepare_v2(db, "SELECT id, val, body FROM items ORDER BY id ASC;", -1, &st_all, NULL) != SQLITE_OK) {
        die("prepare reopen digest");
    }
    uint64_t reopen_digest = UINT64_C(14695981039346656037);
    int64_t seen_rows = 0;
    int arc = SQLITE_OK;
    while ((arc = sqlite3_step(st_all)) == SQLITE_ROW) {
        int64_t dk = sqlite3_column_int64(st_all, 0);
        int64_t dv = sqlite3_column_int64(st_all, 1);
        const uint8_t *dbp = (const uint8_t *)sqlite3_column_text(st_all, 2);
        int dbn = sqlite3_column_bytes(st_all, 2);
        seen_rows++;
        if (dk != seen_rows || dbp == NULL || dbn < 0) die("sqlite reopen digest row mismatch");
        reopen_digest = hash_row(reopen_digest, dk, dv, dbp, (size_t)dbn);
    }
    sq_check(db, arc, SQLITE_DONE, "sqlite reopen digest done");
    if (seen_rows != last_pk) die("sqlite reopen digest row count");
    sq_check(db, sqlite3_finalize(st_all), SQLITE_OK, "finalize reopen digest");

    /* 6. Symmetric first durable single-row commit on a fresh reopened handle (pre-prepares & binds stmt
     *    before timer, matching Alien's pre-encoded ADMQ request on a fresh reopened handle). */
    sq_check(db, sqlite3_finalize(st_get), SQLITE_OK, "finalize reopen get");
    st_get = NULL;
    if (sqlite3_close(db) != SQLITE_OK) die("sqlite3_close pre-first-commit");
    db = NULL;
    if (sqlite3_open(db_path, &db) != SQLITE_OK) die("sqlite3_open pre-first-commit");
    sq_enable_wal(db);
    sq_exec(db, "PRAGMA synchronous=FULL;");
    sq_exec(db, "PRAGMA mmap_size=67108864;");
    sq_exec(db, "PRAGMA wal_autocheckpoint=0;");
    sqlite3_stmt *st_fc = NULL;
    if (sqlite3_prepare_v2(db, "INSERT INTO items(id, val, body) VALUES(?, ?, ?);", -1, &st_fc, NULL) != SQLITE_OK) {
        die("prepare reopen first commit");
    }
    char fc_body[160];
    int64_t fc_pk = last_pk + 1;
    make_row_body(fc_pk, fc_body, sizeof(fc_body));
    sq_check(db, sqlite3_bind_int64(st_fc, 1, fc_pk), SQLITE_OK, "fc bind pk");
    sq_check(db, sqlite3_bind_int64(st_fc, 2, make_row_val(fc_pk)), SQLITE_OK, "fc bind val");
    sq_check(db, sqlite3_bind_text(st_fc, 3, fc_body, -1, SQLITE_STATIC), SQLITE_OK, "fc bind body");
    uint64_t t_fc0 = now_ns();
    sq_check(db, sqlite3_step(st_fc), SQLITE_DONE, "fc step");
    double reopen_first_commit_ms = (double)(now_ns() - t_fc0) / 1e6;
    sq_check(db, sqlite3_finalize(st_fc), SQLITE_OK, "finalize reopen first commit");

    uint64_t vmhwm_kb = read_vmhwm_kb();

    if (sqlite3_close(db) != SQLITE_OK) die("sqlite3_close final");
    free(sc_lat);
    free(rg_lat);
    free(pt_lat);

    printf("{\"engine\":\"sqlite3_wal_full\",\"durability\":\"full\",\"mmap_size\":67108864,\"seed_rows\":%d,\"seed_ms\":%.3f,"
           "\"point_get_p50_us\":%.2f,\"point_get_p99_us\":%.2f,\"point_get_ops_s\":%.1f,"
           "\"range50_p50_us\":%.2f,\"range50_p99_us\":%.2f,\"range50_ops_s\":%.1f,"
           "\"single_commit_p50_ms\":%.3f,\"single_commit_p99_ms\":%.3f,\"single_commit_ops_s\":%.1f,"
           "\"batch1000_commit_ms\":%.3f,\"batch1000_rows_s\":%.1f,"
           "\"reopen_ms\":%.3f,\"reopen_first_commit_ms\":%.3f,\"reopen_ok\":true,\"reopen_page_cache\":\"uncontrolled_warm\","
           "\"reopen_digest\":\"%" PRIu64 "\",\"vmhwm_kb\":%" PRIu64 ","
           "\"point_hash\":\"%" PRIu64 "\",\"range_hash\":\"%" PRIu64 "\"}\n",
           SEED_ROWS, seed_ms, pt_p50, pt_p99, pt_ops, rg_p50, rg_p99, rg_ops,
           sc_p50_ms, sc_p99_ms, sc_ops, bc_ms, bc_rows_s, reopen_ms, reopen_first_commit_ms,
           reopen_digest, vmhwm_kb, pt_hash, rg_hash);
}

int main(int argc, char **argv) {
    if (argc != 3) {
        fprintf(stderr, "Usage: %s <alien|sqlite> <work_dir>\n", argv[0]);
        return 2;
    }
    if (strcmp(argv[1], "alien") == 0) {
        run_alien(argv[2]);
    } else if (strcmp(argv[1], "sqlite") == 0) {
        run_sqlite(argv[2]);
    } else {
        fprintf(stderr, "Unknown engine: %s\n", argv[1]);
        return 2;
    }
    return 0;
}
