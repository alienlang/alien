/*
 * bench/db_mobile/bench_r2_reopen.c -- The timed query loops of the R2 reopen benchmark (r2_reopen_driver.aln).
 *
 * A C call from hosted Alien runs about 35 instructions more than one from C, and Typed Alien-S cannot call C. SQLite
 * needs eight or more calls per query and the engine one, so loops in Alien would slow SQLite more than the engine. These
 * loops stay in C for both engines. Requests, response parsing and hashes come from r2_leaf_s.als, everything else is in
 * r2_reopen_driver.aln.
 *
 * A function that times queries returns ns, or -1 - i if query i failed or returned a malformed or missing row.
 */
#include "adm_core.h"
#include "r2_leaf_s.h"

#include <sqlite3.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define QUERIES 100
#define ROW_CAP 1024u
#define RESP_CAP 65536u
#define MAX_IDS 20

/* A row that a query returned. The text belongs to the response buffer or to the statement. The driver reads this struct
 * and R2Query through r2_abi.aln, whose offsets and widths r2_build.aln compares with these. */
typedef struct R2Row {
    int64_t pk, score;
    const uint8_t *text;
    int64_t len;
} R2Row;

/* A record of r2_corpus.aln's query table, which the driver has validated: fts ends with a NUL. */
typedef struct R2Query {
    uint8_t unranked, len, raw[30];
    char fts[32];
} R2Query;

static int64_t now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        perror("clock_gettime");
        exit(1);
    }
    return (int64_t)ts.tv_sec * 1000000000 + (int64_t)ts.tv_nsec;
}

static bool engine_row(AdmDbHandle *db, int64_t pk, uint8_t *buf, R2Row *row) {
    int64_t out[4];
    size_t n = 0u;
    if (adm_db_get_pk(db, 1, pk, buf, ROW_CAP, &n) != ADM_OK || n > ROW_CAP ||
        r2_row_parse(buf, (int64_t)n, (uint8_t *)out, sizeof(out)) != 1) return false;
    *row = (R2Row){.pk = out[0], .score = out[1], .text = buf + out[2], .len = out[3]};
    return true;
}

static bool sqlite_row(sqlite3_stmt *st, int64_t pk, R2Row *row) {
    if (sqlite3_reset(st) != SQLITE_OK || sqlite3_bind_int64(st, 1, pk) != SQLITE_OK || sqlite3_step(st) != SQLITE_ROW)
        return false;
    row->pk = sqlite3_column_int64(st, 0);
    row->text = sqlite3_column_text(st, 1);
    row->len = sqlite3_column_bytes(st, 1);
    row->score = sqlite3_column_int64(st, 2);
    return row->text != NULL;
}

/* One point query by whichever engine is given; the other one is NULL. */
static inline bool point(AdmDbHandle *db, sqlite3_stmt *st, int64_t pk, uint8_t *buf, R2Row *row) {
    return db != NULL ? engine_row(db, pk, buf, row) : sqlite_row(st, pk, row);
}

/* Time the query for pk and leave its row in *row, which the caller hashes after it has sampled the page faults. */
int64_t r2_first_row(AdmDbHandle *db, sqlite3_stmt *st, int64_t pk, uint8_t *buf, R2Row *row) {
    int64_t t0 = now_ns();
    if (!point(db, st, pk, buf, row)) return -1;
    return now_ns() - t0;
}

/* Time 100 point queries spread over nrows rows and fold their rows into *hash. */
int64_t r2_rows(AdmDbHandle *db, sqlite3_stmt *st, int64_t nrows, uint8_t *buf, uint64_t *hash) {
    int64_t t0 = now_ns();
    for (int64_t i = 0; i < QUERIES; i++) {
        R2Row row;
        if (!point(db, st, 1 + (i * (nrows / QUERIES)) % nrows, buf, &row)) return -1 - i;
        r2_fold_row(row.text, row.len, row.pk, row.score, (uint8_t *)hash, 8);
    }
    return now_ns() - t0;
}

/* Frame the search request for q in msg and return its length. */
static size_t search_request(const R2Query *q, uint8_t *msg, size_t cap) {
    size_t n = (size_t)r2_search_req(msg, (int64_t)cap, q->raw, q->len, q->unranked);
    adm_put_le32(msg + n, adm_crc32c(msg, n));
    return n + 4u;
}

/* Send a framed request and store the ids in ids; returns their number, or -1. */
static int64_t engine_ids(AdmDbHandle *db, const R2Query *q, const uint8_t *msg, size_t len, uint8_t *resp, int64_t *ids) {
    size_t n = 0u;
    if (adm_db_exec_raw(db, msg, len, resp, RESP_CAP, &n) != ADM_OK || n < 21u || n > RESP_CAP) return -1;
    return r2_search_parse(resp, (int64_t)n, adm_crc32c(resp, n - 4u), q->unranked, (uint8_t *)ids, MAX_IDS * 8);
}

static int64_t sqlite_ids(sqlite3_stmt *ranked, sqlite3_stmt *plain, const R2Query *q, int64_t *ids) {
    sqlite3_stmt *st = q->unranked ? plain : ranked;
    int64_t n = 0;
    int rc;
    if (sqlite3_reset(st) != SQLITE_OK || sqlite3_bind_text(st, 1, q->fts, -1, SQLITE_STATIC) != SQLITE_OK) return -1;
    while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
        if (n >= MAX_IDS) return -1;
        ids[n++] = sqlite3_column_int64(st, 0);
    }
    return rc == SQLITE_DONE ? n : -1;
}

/* Time the search for q and fold its ids into *hash. The engine's request is framed before the clock starts. */
int64_t r2_first_search(AdmDbHandle *db, sqlite3_stmt *ranked, sqlite3_stmt *plain, const R2Query *q, uint8_t *resp,
                        uint64_t *hash) {
    uint8_t msg[128];
    int64_t ids[MAX_IDS];
    size_t len = db != NULL ? search_request(q, msg, sizeof(msg)) : 0u;
    int64_t t0 = now_ns();
    int64_t n = db != NULL ? engine_ids(db, q, msg, len, resp, ids) : sqlite_ids(ranked, plain, q, ids);
    int64_t ns = now_ns() - t0;
    if (n < 0) return -1;
    r2_fold_ids((const uint8_t *)ids, sizeof(ids), n, (uint8_t *)hash, 8);
    return ns;
}

/* Time the searches for the 100 records at qs, with the framing of requests, and fold their ids into *hash. */
int64_t r2_searches(AdmDbHandle *db, sqlite3_stmt *ranked, sqlite3_stmt *plain, const R2Query *qs, uint8_t *resp,
                    uint64_t *hash) {
    int64_t t0 = now_ns();
    for (int64_t i = 0; i < QUERIES; i++) {
        uint8_t msg[128];
        int64_t ids[MAX_IDS], n;
        if (db != NULL) {
            size_t len = search_request(&qs[i], msg, sizeof(msg));
            n = engine_ids(db, &qs[i], msg, len, resp, ids);
        } else {
            n = sqlite_ids(ranked, plain, &qs[i], ids);
        }
        if (n < 0) return -1 - i;
        r2_fold_ids((const uint8_t *)ids, sizeof(ids), n, (uint8_t *)hash, 8);
    }
    return now_ns() - t0;
}
