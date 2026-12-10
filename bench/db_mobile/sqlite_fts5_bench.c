/*
 * bench/db_mobile/sqlite_fts5_bench.c -- SQLite3 WAL + FTS5 matched & product benchmark rival
 * Implements the identical deterministic xorshift32 Zipf corpus and typed keystroke query log as
 * bench/db_mobile/alien_dbm_bench.aln (docs/ALIEN-DB-MOBILE-DESIGN.md sections 12.2-12.4).
 * Build: cc -O3 -std=c11 -Wall -Wextra -Werror sqlite_fts5_bench.c -lsqlite3 -lm -o sqlite_fts5_bench
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <sqlite3.h>

#define VOCAB_SIZE 50000u

static uint32_t g_rng = 0x12345678u;

static uint32_t rng_next(void) {
    uint32_t x = g_rng;
    x ^= (x << 13);
    x ^= (x >> 17);
    x ^= (x << 5);
    g_rng = x;
    return x;
}

static uint32_t zipf_vocab(void) {
    uint64_t u = (uint64_t)(rng_next() & 0xffffu);
    return (uint32_t)((u * u * (uint64_t)VOCAB_SIZE) >> 32);
}

static size_t fmt_word(uint32_t v, char *out) {
    out[0] = (char)('a' + (v % 26u));
    out[1] = (char)('a' + ((v / 26u) % 26u));
    out[2] = (char)('a' + ((v / 676u) % 26u));
    out[3] = (char)('a' + ((v / 17576u) % 26u));
    uint32_t extra = 1u + (v % 4u);
    uint32_t h = v * 2654435761u;
    for (uint32_t i = 0; i < extra; i++) {
        out[4u + i] = (char)('a' + ((h >> (i * 5u)) % 26u));
    }
    out[4u + extra] = '\0';
    return 4u + extra;
}

static size_t gen_words(uint32_t count, char *buf, size_t cap) {
    size_t pos = 0;
    for (uint32_t i = 0; i < count; i++) {
        if (i > 0 && pos + 1 < cap) buf[pos++] = ' ';
        char w[16];
        size_t wl = fmt_word(zipf_vocab(), w);
        if (pos + wl < cap) {
            memcpy(buf + pos, w, wl);
            pos += wl;
        }
    }
    buf[pos] = '\0';
    return pos;
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static uint64_t read_vmhwm_kb(void) {
    FILE *f = fopen("/proc/self/status", "r");
    if (!f) return 0;
    char line[256];
    uint64_t kb = 0;
    while (fgets(line, sizeof(line), f)) {
        if (strncmp(line, "VmHWM:", 6) == 0) {
            unsigned long long v = 0;
            if (sscanf(line + 6, "%llu", &v) == 1) kb = (uint64_t)v;
            break;
        }
    }
    fclose(f);
    return kb;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x < y) ? -1 : ((x > y) ? 1 : 0);
}

static double pct_us(uint64_t *arr, size_t n, double p) {
    if (n == 0) return 0.0;
    qsort(arr, n, sizeof(uint64_t), cmp_u64);
    size_t idx = (size_t)(p * (double)(n - 1));
    return (double)arr[idx] / 1000.0;
}

/* Render a query string into FTS5 MATCH syntax matching section 12.3:
 * exact earlier tokens, last token a prefix only when no trailing space follows. */
static void to_fts5_query(const char *q, char *out, size_t cap) {
    size_t n = strlen(q);
    int trailing_sp = (n > 0 && q[n - 1] == ' ');
    size_t pos = 0, i = 0;
    int first = 1;
    while (i < n) {
        while (i < n && q[i] == ' ') i++;
        if (i >= n) break;
        size_t s = i;
        while (i < n && q[i] != ' ') i++;
        int is_last = 1;
        for (size_t j = i; j < n; j++) {
            if (q[j] != ' ') { is_last = 0; break; }
        }
        if (!first && pos + 1 < cap) out[pos++] = ' ';
        first = 0;
        if (pos + (i - s) + 2 < cap) {
            memcpy(out + pos, q + s, i - s);
            pos += (i - s);
            if (is_last && !trailing_sp) out[pos++] = '*';
        }
    }
    out[pos] = '\0';
}

typedef struct {
    char text[64];
    int last_len;
    int single_tok;
} KeystrokeQ;

static size_t gen_queries(size_t n_queries, KeystrokeQ **out_qs) {
    /* Deterministic independent PRNG stream for queries matching alien_dbm_bench.aln */
    g_rng = 0x51a7b00du;
    size_t cap = n_queries * 16u + 16u;
    KeystrokeQ *qs = (KeystrokeQ *)calloc(cap, sizeof(KeystrokeQ));
    if (!qs) exit(2);
    size_t cnt = 0;
    for (size_t q = 0; q < n_queries; q++) {
        char w1[16], w2[16];
        size_t l1 = fmt_word(zipf_vocab(), w1);
        size_t l2 = fmt_word(zipf_vocab(), w2);
        /* 1..min(l1, 5) prefixes of first word */
        size_t m1 = l1 < 5 ? l1 : 5;
        for (size_t k = 1; k <= m1; k++) {
            memcpy(qs[cnt].text, w1, k);
            qs[cnt].text[k] = '\0';
            qs[cnt].last_len = (int)k;
            qs[cnt].single_tok = 1;
            cnt++;
        }
        /* exact w1 + trailing space + 1..min(l2, 3) prefixes of second word */
        size_t m2 = l2 < 3 ? l2 : 3;
        for (size_t k = 1; k <= m2; k++) {
            memcpy(qs[cnt].text, w1, l1);
            qs[cnt].text[l1] = ' ';
            memcpy(qs[cnt].text + l1 + 1, w2, k);
            qs[cnt].text[l1 + 1 + k] = '\0';
            qs[cnt].last_len = (int)k;
            qs[cnt].single_tok = 0;
            cnt++;
        }
    }
    *out_qs = qs;
    return cnt;
}

static void exec_sql(sqlite3 *db, const char *sql) {
    char *err = NULL;
    if (sqlite3_exec(db, sql, NULL, NULL, &err) != SQLITE_OK) {
        fprintf(stderr, "SQLite error (%s): %s\n", sql, err ? err : "?");
        sqlite3_free(err);
        exit(1);
    }
}

static void check_rc(sqlite3 *db, int rc, int want, const char *ctx) {
    if (rc != want) {
        fprintf(stderr, "SQLite rc=%d (expected %d) at %s: %s\n", rc, want, ctx,
                db ? sqlite3_errmsg(db) : "?");
        exit(1);
    }
}

static size_t parse_bounded_size(const char *s, size_t lo, size_t hi, const char *name) {
    if (!s || *s == '\0' || *s == '-') {
        fprintf(stderr, "Invalid %s: '%s'\n", name, s ? s : "(null)");
        exit(2);
    }
    char *end = NULL;
    errno = 0;
    unsigned long long v = strtoull(s, &end, 10);
    if (errno != 0 || !end || *end != '\0' || v < lo || v > hi) {
        fprintf(stderr, "Out-of-range %s: '%s' (expected [%zu, %zu])\n", name, s, lo, hi);
        exit(2);
    }
    return (size_t)v;
}

int main(int argc, char **argv) {
    if (argc < 5) {
        fprintf(stderr, "Usage: %s <db_path> <n_docs> <n_queries> <sync_mode:full|normal|off> [reopen_only]\n", argv[0]);
        return 2;
    }
    const char *db_path = argv[1];
    size_t n_docs = parse_bounded_size(argv[2], 1, 2000000, "n_docs");
    size_t n_queries = parse_bounded_size(argv[3], 1, 500000, "n_queries");
    const char *sync_mode = argv[4];
    int reopen_only = (argc >= 6 && strcmp(argv[5], "reopen") == 0);

    KeystrokeQ *qs = NULL;
    size_t n_ks = gen_queries(n_queries, &qs);
    if (!qs || n_ks == 0) {
        fprintf(stderr, "gen_queries failed\n");
        return 1;
    }

    sqlite3 *db = NULL;
    uint64_t t_open0 = now_ns();
    if (sqlite3_open(db_path, &db) != SQLITE_OK) {
        fprintf(stderr, "sqlite3_open failed\n");
        free(qs);
        return 1;
    }
    exec_sql(db, "PRAGMA journal_mode=WAL;");
    if (strcmp(sync_mode, "full") == 0) exec_sql(db, "PRAGMA synchronous=FULL;");
    else if (strcmp(sync_mode, "normal") == 0) exec_sql(db, "PRAGMA synchronous=NORMAL;");
    else exec_sql(db, "PRAGMA synchronous=OFF;");

    double w1_ms = 0.0;
    if (!reopen_only) {
        exec_sql(db, "DROP TABLE IF EXISTS docs; DROP TABLE IF EXISTS docs_fts;");
        exec_sql(db, "CREATE TABLE docs (id INTEGER PRIMARY KEY, ts INTEGER NOT NULL, title TEXT NOT NULL, body TEXT NOT NULL);");
        exec_sql(db, "CREATE VIRTUAL TABLE docs_fts USING fts5(title, body, content='docs', content_rowid='id', prefix='1 2 3', tokenize='unicode61');");

        sqlite3_stmt *ins_doc = NULL, *ins_fts = NULL;
        check_rc(db, sqlite3_prepare_v2(db, "INSERT INTO docs(id, ts, title, body) VALUES(?1, ?2, ?3, ?4);", -1, &ins_doc, NULL), SQLITE_OK, "prep ins_doc");
        check_rc(db, sqlite3_prepare_v2(db, "INSERT INTO docs_fts(rowid, title, body) VALUES(?1, ?2, ?3);", -1, &ins_fts, NULL), SQLITE_OK, "prep ins_fts");

        g_rng = 0x12345678u;
        char title[256], body[1024];
        uint64_t t0 = now_ns();
        exec_sql(db, "BEGIN;");
        for (size_t i = 1; i <= n_docs; i++) {
            int64_t ts = (int64_t)(rng_next() % 1000000000u);
            uint32_t tl = 3u + (rng_next() % 6u);
            uint32_t bl = 20u + (rng_next() % 41u);
            gen_words(tl, title, sizeof(title));
            gen_words(bl, body, sizeof(body));
            check_rc(db, sqlite3_bind_int64(ins_doc, 1, (sqlite3_int64)i), SQLITE_OK, "bind doc 1");
            check_rc(db, sqlite3_bind_int64(ins_doc, 2, ts), SQLITE_OK, "bind doc 2");
            check_rc(db, sqlite3_bind_text(ins_doc, 3, title, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind doc 3");
            check_rc(db, sqlite3_bind_text(ins_doc, 4, body, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind doc 4");
            check_rc(db, sqlite3_step(ins_doc), SQLITE_DONE, "step ins_doc");
            check_rc(db, sqlite3_reset(ins_doc), SQLITE_OK, "reset ins_doc");

            check_rc(db, sqlite3_bind_int64(ins_fts, 1, (sqlite3_int64)i), SQLITE_OK, "bind fts 1");
            check_rc(db, sqlite3_bind_text(ins_fts, 2, title, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind fts 2");
            check_rc(db, sqlite3_bind_text(ins_fts, 3, body, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind fts 3");
            check_rc(db, sqlite3_step(ins_fts), SQLITE_DONE, "step ins_fts");
            check_rc(db, sqlite3_reset(ins_fts), SQLITE_OK, "reset ins_fts");
        }
        exec_sql(db, "COMMIT;");
        w1_ms = (double)(now_ns() - t0) / 1e6;
        sqlite3_finalize(ins_doc);
        sqlite3_finalize(ins_fts);
    }

    /* Prepare matched & product search statements */
    sqlite3_stmt *st_match = NULL, *st_srank = NULL, *st_bm25 = NULL, *st_pk = NULL, *st_rng = NULL, *st_upd = NULL;
    check_rc(db, sqlite3_prepare_v2(db, "SELECT rowid FROM docs_fts WHERE docs_fts MATCH ?1 ORDER BY rowid ASC LIMIT 20;", -1, &st_match, NULL), SQLITE_OK, "prep match");
    check_rc(db, sqlite3_prepare_v2(db, "SELECT docs.id FROM docs_fts JOIN docs ON docs.id = docs_fts.rowid WHERE docs_fts MATCH ?1 ORDER BY docs.ts DESC, docs.id ASC LIMIT 20;", -1, &st_srank, NULL), SQLITE_OK, "prep srank");
    check_rc(db, sqlite3_prepare_v2(db, "SELECT rowid FROM docs_fts WHERE docs_fts MATCH ?1 ORDER BY bm25(docs_fts, 2.0, 1.0), rowid ASC LIMIT 20;", -1, &st_bm25, NULL), SQLITE_OK, "prep bm25");
    check_rc(db, sqlite3_prepare_v2(db, "SELECT ts, title FROM docs WHERE id = ?1;", -1, &st_pk, NULL), SQLITE_OK, "prep pk");
    check_rc(db, sqlite3_prepare_v2(db, "SELECT id, ts FROM docs WHERE id BETWEEN ?1 AND ?2 ORDER BY id ASC LIMIT 50;", -1, &st_rng, NULL), SQLITE_OK, "prep rng");
    check_rc(db, sqlite3_prepare_v2(db, "UPDATE docs SET ts = ?1 WHERE id = ?2;", -1, &st_upd, NULL), SQLITE_OK, "prep upd");

    /* Measure W5 cold-open time to first search result if reopen_only */
    char ftsq[128];
    to_fts5_query(qs[0].text, ftsq, sizeof(ftsq));
    check_rc(db, sqlite3_bind_text(st_match, 1, ftsq, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind open match");
    int s_rc;
    while ((s_rc = sqlite3_step(st_match)) == SQLITE_ROW) {}
    check_rc(db, s_rc, SQLITE_DONE, "step open match");
    check_rc(db, sqlite3_reset(st_match), SQLITE_OK, "reset open match");
    double w5_open_ms = (double)(now_ns() - t_open0) / 1e6;

    if (reopen_only) {
        printf("{\"w5_cold_open_ms\":%.3f,\"vmhwm_kb\":%" PRIu64 "}\n", w5_open_ms, read_vmhwm_kb());
        sqlite3_finalize(st_match); sqlite3_finalize(st_srank); sqlite3_finalize(st_bm25);
        sqlite3_finalize(st_pk); sqlite3_finalize(st_rng); sqlite3_finalize(st_upd);
        sqlite3_close(db);
        free(qs);
        return 0;
    }

    uint64_t *lat_m12 = (uint64_t *)calloc(n_ks, sizeof(uint64_t));
    uint64_t *lat_m3 = (uint64_t *)calloc(n_ks, sizeof(uint64_t));
    uint64_t *lat_sr = (uint64_t *)calloc(n_ks, sizeof(uint64_t));
    uint64_t *lat_bm = (uint64_t *)calloc(n_ks, sizeof(uint64_t));
    if (!lat_m12 || !lat_m3 || !lat_sr || !lat_bm) {
        fprintf(stderr, "OOM allocating latency arrays\n");
        exit(1);
    }
    size_t c_m12 = 0, c_m3 = 0, c_sr = 0, c_bm = 0;
    uint64_t match_hash = 0;
    uint64_t srank_hash = 0;

    for (size_t i = 0; i < n_ks; i++) {
        to_fts5_query(qs[i].text, ftsq, sizeof(ftsq));
        uint64_t t0 = now_ns();
        check_rc(db, sqlite3_bind_text(st_match, 1, ftsq, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind match");
        while ((s_rc = sqlite3_step(st_match)) == SQLITE_ROW) {
            uint64_t id = (uint64_t)sqlite3_column_int64(st_match, 0);
            match_hash = ((match_hash ^ id) * 16777619ULL) & 0x0fffffffffffffffULL;
        }
        check_rc(db, s_rc, SQLITE_DONE, "step match");
        check_rc(db, sqlite3_reset(st_match), SQLITE_OK, "reset match");
        uint64_t dt = now_ns() - t0;
        if (qs[i].last_len <= 2) lat_m12[c_m12++] = dt; else lat_m3[c_m3++] = dt;

        if (qs[i].single_tok && qs[i].last_len <= 2) {
            uint64_t ts0 = now_ns();
            check_rc(db, sqlite3_bind_text(st_srank, 1, ftsq, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind srank");
            while ((s_rc = sqlite3_step(st_srank)) == SQLITE_ROW) {
                uint64_t id = (uint64_t)sqlite3_column_int64(st_srank, 0);
                srank_hash = ((srank_hash ^ id) * 16777619ULL) & 0x0fffffffffffffffULL;
            }
            check_rc(db, s_rc, SQLITE_DONE, "step srank");
            check_rc(db, sqlite3_reset(st_srank), SQLITE_OK, "reset srank");
            lat_sr[c_sr++] = now_ns() - ts0;
        }

        uint64_t tb0 = now_ns();
        check_rc(db, sqlite3_bind_text(st_bm25, 1, ftsq, -1, SQLITE_TRANSIENT), SQLITE_OK, "bind bm25");
        while ((s_rc = sqlite3_step(st_bm25)) == SQLITE_ROW) {}
        check_rc(db, s_rc, SQLITE_DONE, "step bm25");
        check_rc(db, sqlite3_reset(st_bm25), SQLITE_OK, "reset bm25");
        lat_bm[c_bm++] = now_ns() - tb0;
    }

    /* W3 OLTP: 10,000 point reads, 1,000 range reads (50 rows), 1,000 batched updates */
    uint64_t t_pk0 = now_ns();
    uint64_t pk_acc = 0;
    for (size_t i = 0; i < 10000; i++) {
        int64_t id = (int64_t)((i * 997u) % n_docs) + 1;
        check_rc(db, sqlite3_bind_int64(st_pk, 1, id), SQLITE_OK, "bind pk");
        s_rc = sqlite3_step(st_pk);
        if (s_rc == SQLITE_ROW) pk_acc += (uint64_t)sqlite3_column_int64(st_pk, 0);
        else check_rc(db, s_rc, SQLITE_DONE, "step pk");
        check_rc(db, sqlite3_reset(st_pk), SQLITE_OK, "reset pk");
    }
    double w3_pk_us = (double)(now_ns() - t_pk0) / 1000.0 / 10000.0;

    uint64_t t_rg0 = now_ns();
    for (size_t i = 0; i < 1000; i++) {
        int64_t lo = (int64_t)((i * 73u) % (n_docs > 60 ? n_docs - 60 : 1)) + 1;
        check_rc(db, sqlite3_bind_int64(st_rng, 1, lo), SQLITE_OK, "bind rng lo");
        check_rc(db, sqlite3_bind_int64(st_rng, 2, lo + 49), SQLITE_OK, "bind rng hi");
        while ((s_rc = sqlite3_step(st_rng)) == SQLITE_ROW) pk_acc += (uint64_t)sqlite3_column_int64(st_rng, 0);
        check_rc(db, s_rc, SQLITE_DONE, "step rng");
        check_rc(db, sqlite3_reset(st_rng), SQLITE_OK, "reset rng");
    }
    double w3_range_us = (double)(now_ns() - t_rg0) / 1000.0 / 1000.0;

    uint64_t t_up0 = now_ns();
    exec_sql(db, "BEGIN;");
    for (size_t i = 0; i < 1000; i++) {
        int64_t id = (int64_t)((i * 131u) % n_docs) + 1;
        check_rc(db, sqlite3_bind_int64(st_upd, 1, (int64_t)(900000000u + i)), SQLITE_OK, "bind upd 1");
        check_rc(db, sqlite3_bind_int64(st_upd, 2, id), SQLITE_OK, "bind upd 2");
        check_rc(db, sqlite3_step(st_upd), SQLITE_DONE, "step upd");
        check_rc(db, sqlite3_reset(st_upd), SQLITE_OK, "reset upd");
    }
    exec_sql(db, "COMMIT;");
    double w3_batch_upd_ms = (double)(now_ns() - t_up0) / 1e6;

    printf("{\"engine\":\"sqlite3-fts5\",\"version\":\"%s\",\"n_docs\":%zu,\"n_keystrokes\":%zu,"
           "\"w1_bulk_load_ms\":%.3f,"
           "\"w2_match_12_p50_us\":%.2f,\"w2_match_12_p99_us\":%.2f,"
           "\"w2_match_3p_p50_us\":%.2f,\"w2_match_3p_p99_us\":%.2f,"
           "\"w2_srank_12_p50_us\":%.2f,\"w2_srank_12_p99_us\":%.2f,"
           "\"w2_bm25_p50_us\":%.2f,\"w2_bm25_p99_us\":%.2f,"
           "\"w3_pk_read_us\":%.3f,\"w3_range50_us\":%.3f,\"w3_batch1k_upd_ms\":%.3f,"
           "\"match_hash\":\"%" PRIu64 "\",\"srank_hash\":\"%" PRIu64 "\",\"pk_acc\":%" PRIu64 ",\"vmhwm_kb\":%" PRIu64 "}\n",
           sqlite3_libversion(), n_docs, n_ks, w1_ms,
           pct_us(lat_m12, c_m12, 0.50), pct_us(lat_m12, c_m12, 0.99),
           pct_us(lat_m3, c_m3, 0.50), pct_us(lat_m3, c_m3, 0.99),
           pct_us(lat_sr, c_sr, 0.50), pct_us(lat_sr, c_sr, 0.99),
           pct_us(lat_bm, c_bm, 0.50), pct_us(lat_bm, c_bm, 0.99),
           w3_pk_us, w3_range_us, w3_batch_upd_ms,
           match_hash, srank_hash, pk_acc, read_vmhwm_kb());

    free(lat_m12); free(lat_m3); free(lat_sr); free(lat_bm); free(qs);
    sqlite3_finalize(st_match); sqlite3_finalize(st_srank); sqlite3_finalize(st_bm25);
    sqlite3_finalize(st_pk); sqlite3_finalize(st_rng); sqlite3_finalize(st_upd);
    sqlite3_close(db);
    return 0;
}
