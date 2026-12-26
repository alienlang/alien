/*
 * bench/db_mobile/sqlite_fts5_bench.c -- The timed loops of the SQLite WAL and FTS5 reference benchmark,
 * whose driver is ref_fts.aln.
 *
 * SQLite is the baseline here, and these loops stay in C so that it pays no more for its driver than it did
 * when the whole benchmark was C: a call from hosted Alien costs more than one from C, Typed Alien-S cannot
 * call C at all, and a document needs eleven SQLite calls while a search needs one per row it returns. The
 * corpus, the query rendering and the result hash come from ref_leaf_s.als, a plain C call each, and
 * everything else is in ref_fts.aln.
 *
 * A loop returns 0 or -1 when SQLite fails, returns more rows than its LIMIT allows, or ends in an error
 * after the last row, and the driver then ends the run without a report.
 */
#define _POSIX_C_SOURCE 200809L

#include "ref_leaf_s.h"

#include <sqlite3.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

/* Rows the search statements return at most, and rows one range read returns at most. */
#define SEARCH_ROWS 20
#define RANGE_ROWS 50

int64_t ref_fts_now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        perror("clock_gettime");
        exit(1);
    }
    return (int64_t)ts.tv_sec * 1000000000 + (int64_t)ts.tv_nsec;
}

/* Insert documents 1..n_docs into the table and its FTS5 index through the prepared statements, generating
 * each document where the C benchmark did, inside the bulk load timer. The caller holds the transaction. */
int32_t ref_fts_bulk(sqlite3_stmt *doc, sqlite3_stmt *fts, int64_t n_docs) {
    uint32_t state = 0x12345678u;
    char title[256], body[1024];
    for (int64_t i = 1; i <= n_docs; i++) {
        int64_t ts = ref_fts_doc(&state, (uint8_t *)title, sizeof(title), (uint8_t *)body, sizeof(body));
        if (sqlite3_bind_int64(doc, 1, i) != SQLITE_OK || sqlite3_bind_int64(doc, 2, ts) != SQLITE_OK ||
            sqlite3_bind_text(doc, 3, title, -1, SQLITE_TRANSIENT) != SQLITE_OK ||
            sqlite3_bind_text(doc, 4, body, -1, SQLITE_TRANSIENT) != SQLITE_OK ||
            sqlite3_step(doc) != SQLITE_DONE || sqlite3_reset(doc) != SQLITE_OK) return 0;
        if (sqlite3_bind_int64(fts, 1, i) != SQLITE_OK ||
            sqlite3_bind_text(fts, 2, title, -1, SQLITE_TRANSIENT) != SQLITE_OK ||
            sqlite3_bind_text(fts, 3, body, -1, SQLITE_TRANSIENT) != SQLITE_OK ||
            sqlite3_step(fts) != SQLITE_DONE || sqlite3_reset(fts) != SQLITE_OK) return 0;
    }
    return 1;
}

/* Run one search for q and, unless hash is NULL, extend *hash by the identifiers it returned. Hashing the
 * gathered rows after the reset puts the same work inside a caller's timer as hashing each row did. */
static bool search(sqlite3_stmt *st, const char *q, int64_t *hash) {
    int64_t ids[SEARCH_ROWS];
    int64_t n = 0;
    int rc;
    if (sqlite3_bind_text(st, 1, q, -1, SQLITE_TRANSIENT) != SQLITE_OK) return false;
    while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
        if (n >= SEARCH_ROWS) return false;
        /* A search whose rows nobody keeps does not read its column, as it did not before. */
        ids[n++] = hash == NULL ? 0 : sqlite3_column_int64(st, 0);
    }
    if (rc != SQLITE_DONE || sqlite3_reset(st) != SQLITE_OK) return false;
    return hash == NULL || ref_fts_fold(hash, (const uint8_t *)ids, sizeof(ids), n) == n;
}

/* The first search after opening, which the open timer covers and nobody times on its own. */
int32_t ref_fts_first(sqlite3_stmt *st, const char *q) {
    return search(st, q, NULL);
}

/* One timed search, in nanoseconds, or -1. */
int64_t ref_fts_search(sqlite3_stmt *st, const char *q, int64_t *hash) {
    int64_t t0 = ref_fts_now_ns();
    if (!search(st, q, hash)) return -1;
    return ref_fts_now_ns() - t0;
}

/* Time 10,000 point reads spread over n_docs documents and add their timestamps to *acc. A key that is not
 * there is a done statement, which the C benchmark accepted, although every key here was inserted. */
int64_t ref_fts_pk(sqlite3_stmt *st, int64_t n_docs, uint64_t *acc) {
    int64_t t0 = ref_fts_now_ns();
    for (int64_t i = 0; i < 10000; i++) {
        int64_t id = (i * 997) % n_docs + 1;
        int rc;
        if (sqlite3_bind_int64(st, 1, id) != SQLITE_OK) return -1;
        rc = sqlite3_step(st);
        if (rc == SQLITE_ROW) *acc += (uint64_t)sqlite3_column_int64(st, 0);
        else if (rc != SQLITE_DONE) return -1;
        if (sqlite3_reset(st) != SQLITE_OK) return -1;
    }
    return ref_fts_now_ns() - t0;
}

/* Time 1,000 range reads of 50 keys each and add the keys they returned to *acc. */
int64_t ref_fts_range(sqlite3_stmt *st, int64_t n_docs, uint64_t *acc) {
    int64_t span = n_docs > 60 ? n_docs - 60 : 1;
    int64_t t0 = ref_fts_now_ns();
    for (int64_t i = 0; i < 1000; i++) {
        int64_t lo = (i * 73) % span + 1, rows = 0;
        int rc;
        if (sqlite3_bind_int64(st, 1, lo) != SQLITE_OK || sqlite3_bind_int64(st, 2, lo + 49) != SQLITE_OK)
            return -1;
        while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
            if (++rows > RANGE_ROWS) return -1;
            *acc += (uint64_t)sqlite3_column_int64(st, 0);
        }
        if (rc != SQLITE_DONE || sqlite3_reset(st) != SQLITE_OK) return -1;
    }
    return ref_fts_now_ns() - t0;
}

/* Update 1,000 documents spread over n_docs. The caller holds the transaction and its timer. */
int32_t ref_fts_update(sqlite3_stmt *st, int64_t n_docs) {
    for (int64_t i = 0; i < 1000; i++) {
        int64_t id = (i * 131) % n_docs + 1;
        if (sqlite3_bind_int64(st, 1, 900000000 + i) != SQLITE_OK ||
            sqlite3_bind_int64(st, 2, id) != SQLITE_OK || sqlite3_step(st) != SQLITE_DONE ||
            sqlite3_reset(st) != SQLITE_OK) return 0;
    }
    return 1;
}
