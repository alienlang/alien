/* bench/db/bench_graph_c.c -- C -O3 SQLite3 AlienGraph entity-link schema baseline (W7)
 * Compile: gcc -O3 bench/db/bench_graph_c.c /lib64/libsqlite3.so.0 -o /tmp/bench_graph_c
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <time.h>

typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
#define SQLITE_OK 0
#define SQLITE_ROW 100
#define SQLITE_DONE 101
extern int sqlite3_open(const char *filename, sqlite3 **ppDb);
extern int sqlite3_close(sqlite3 *db);
extern int sqlite3_exec(sqlite3 *db, const char *sql, void *cb, void *arg, char **errmsg);
extern int sqlite3_prepare_v2(sqlite3 *db, const char *zSql, int nByte, sqlite3_stmt **ppStmt, const char **pzTail);
extern int sqlite3_bind_int64(sqlite3_stmt *stmt, int idx, int64_t val);
extern int sqlite3_step(sqlite3_stmt *stmt);
extern int sqlite3_reset(sqlite3_stmt *stmt);
extern int sqlite3_finalize(sqlite3_stmt *stmt);
extern int64_t sqlite3_column_int64(sqlite3_stmt *stmt, int iCol);

static inline double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

static void die(int rc, const char *m) { if (rc != SQLITE_OK) { fprintf(stderr, "err %d: %s\n", rc, m); exit(1); } }

int main(void) {
    sqlite3 *db = NULL;
    die(sqlite3_open(":memory:", &db), "open");
    die(sqlite3_exec(db,
        "CREATE TABLE graph_objects (id INTEGER PRIMARY KEY, otype INTEGER NOT NULL, version INTEGER NOT NULL, score INTEGER NOT NULL);"
        "CREATE TABLE graph_edges (id1 INTEGER NOT NULL, atype INTEGER NOT NULL, id2 INTEGER NOT NULL, time INTEGER NOT NULL, PRIMARY KEY (id1, atype, id2));"
        "CREATE INDEX idx_graph_range ON graph_edges (id1, atype, time DESC, id2 DESC);", NULL, NULL, NULL), "ddl");

    const int64_t U = 10000;
    const int64_t DEG = 20;
    sqlite3_stmt *inso = NULL, *insa = NULL;
    die(sqlite3_prepare_v2(db, "INSERT INTO graph_objects VALUES (?1, 1, 1, ?2)", -1, &inso, NULL), "inso");
    die(sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO graph_edges VALUES (?1, 1, ?2, ?3)", -1, &insa, NULL), "insa");

    double t0 = now_ms();
    die(sqlite3_exec(db, "BEGIN", NULL, NULL, NULL), "beg");
    for (int64_t u = 0; u < U; u++) {
        sqlite3_bind_int64(inso, 1, u);
        sqlite3_bind_int64(inso, 2, (u * 7919LL + 13LL) % 100000LL);
        sqlite3_step(inso); sqlite3_reset(inso);
        for (int64_t d = 0; d < DEG; d++) {
            int64_t v = (u + 1 + d * 37LL) % U;
            int64_t ts = 1000000LL + u * 31LL + d * 17LL;
            sqlite3_bind_int64(insa, 1, u);
            sqlite3_bind_int64(insa, 2, v);
            sqlite3_bind_int64(insa, 3, ts);
            sqlite3_step(insa); sqlite3_reset(insa);
        }
    }
    die(sqlite3_exec(db, "COMMIT", NULL, NULL, NULL), "com");
    double load_ms = now_ms() - t0;

    /* G1: 200,000 obj_get */
    sqlite3_stmt *qobj = NULL;
    die(sqlite3_prepare_v2(db, "SELECT score FROM graph_objects WHERE id = ?1", -1, &qobj, NULL), "qobj");
    int64_t chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        sqlite3_bind_int64(qobj, 1, (i * 2654435761LL) % U);
        if (sqlite3_step(qobj) == SQLITE_ROW) chk1 += sqlite3_column_int64(qobj, 0);
        sqlite3_reset(qobj);
    }
    double t1_ms = now_ms() - t0;

    /* G2: 50,000 edge_range(id1, 1, 0, 10) */
    sqlite3_stmt *qrng = NULL;
    die(sqlite3_prepare_v2(db, "SELECT id2 FROM graph_edges WHERE id1 = ?1 AND atype = 1 ORDER BY time DESC, id2 DESC LIMIT 10", -1, &qrng, NULL), "qrng");
    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        sqlite3_bind_int64(qrng, 1, (i * 7919LL) % U);
        while (sqlite3_step(qrng) == SQLITE_ROW) chk2 += sqlite3_column_int64(qrng, 0);
        sqlite3_reset(qrng);
    }
    double t2_ms = now_ms() - t0;

    /* G3: 200,000 edge_count(id1, 1) */
    sqlite3_stmt *qcnt = NULL;
    die(sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM graph_edges WHERE id1 = ?1 AND atype = 1", -1, &qcnt, NULL), "qcnt");
    int64_t chk3 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        sqlite3_bind_int64(qcnt, 1, (i * 7919LL) % U);
        if (sqlite3_step(qcnt) == SQLITE_ROW) chk3 += sqlite3_column_int64(qcnt, 0);
        sqlite3_reset(qcnt);
    }
    double t3_ms = now_ms() - t0;

    /* G4: 5,000 2-hop neighbor traversals (top-5 x top-5) */
    sqlite3_stmt *qhop2 = NULL;
    die(sqlite3_prepare_v2(db, "SELECT id2 FROM graph_edges WHERE id1 = ?1 AND atype = 1 ORDER BY time DESC, id2 DESC LIMIT 5", -1, &qhop2, NULL), "qhop2");
    int64_t chk4 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 5000; i++) {
        int64_t root = (i * 313LL) % U;
        int64_t h1[5]; int n1 = 0;
        sqlite3_bind_int64(qhop2, 1, root);
        while (sqlite3_step(qhop2) == SQLITE_ROW && n1 < 5) h1[n1++] = sqlite3_column_int64(qhop2, 0);
        sqlite3_reset(qhop2);
        for (int j = 0; j < n1; j++) {
            sqlite3_bind_int64(qhop2, 1, h1[j]);
            while (sqlite3_step(qhop2) == SQLITE_ROW) chk4 += sqlite3_column_int64(qhop2, 0);
            sqlite3_reset(qhop2);
        }
    }
    double t4_ms = now_ms() - t0;

    printf("SQLite3 AlienGraph :memory: (C) | load200k=%6.2f ms | G1_obj200k=%6.2f ms (chk=%lld) | G2_rng50k=%6.2f ms (chk=%lld) | G3_cnt200k=%6.2f ms (chk=%lld) | G4_2hop5k=%6.2f ms (chk=%lld)\n",
           load_ms, t1_ms, (long long)chk1, t2_ms, (long long)chk2, t3_ms, (long long)chk3, t4_ms, (long long)chk4);

    sqlite3_finalize(inso); sqlite3_finalize(insa); sqlite3_finalize(qobj);
    sqlite3_finalize(qrng); sqlite3_finalize(qcnt); sqlite3_finalize(qhop2);
    sqlite3_close(db);
    return 0;
}
