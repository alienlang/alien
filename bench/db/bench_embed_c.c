/* bench/db/bench_embed_c.c -- Head-to-head embedded C-ABI AlienDB vs SQLite3 -O3 benchmark
 *
 * Links the x86-64 --lib .o from lib/db/embed_mods/embed_c.aln directly into the same process
 * as SQLite3, calling alien_lib_init -> alndb_* -> alien_lib_shutdown.
 *
 * Build (Linux x86-64):
 *   build/alien -O2 --lib --lib-dir lib --file lib/db/embed_mods/embed_c.aln \
 *     --out-obj /tmp/embed.o --emit-header /tmp/alndb.h
 *   cc -O3 -I/tmp bench/db/bench_embed_c.c /tmp/embed.o \
 *     /lib64/libsqlite3.so.0 -pthread -lm -o /tmp/bench_embed_c
 *   /tmp/bench_embed_c
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

/* ---- Alien library C-ABI (from --emit-header) ---- */
#ifdef ALNDB_HEADER
#include "alndb.h"
#else
extern uint32_t alien_abi_version(void);
extern int32_t  alien_lib_init(void);
extern int32_t  alien_lib_thread_detach(void);
extern int32_t  alien_lib_shutdown(void);
extern const char *alien_last_error(void);

extern int64_t alndb_bench_pk_500k(int64_t n_rows, int64_t n_lookups);
extern int64_t alndb_bench_idx_50k(int64_t n_rows, int64_t n_queries);
extern int64_t alndb_bench_graph_200k(int64_t n_nodes, int64_t n_edges);
extern int64_t alndb_wal_crc32c(int64_t len);
extern int64_t alndb_validate_transfer(int64_t src_bal, int64_t dst_bal, int64_t amount);
extern int64_t alndb_query_sum_ge(int64_t n_rows, int64_t threshold);
extern int64_t alndb_bench_agg_ge(int64_t n_rows, int64_t threshold, int64_t n_iters);
#endif

/* ---- Minimal SQLite3 C API declarations ---- */
typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
#define SQLITE_OK 0
#define SQLITE_ROW 100
#define SQLITE_DONE 101
extern int sqlite3_open(const char *filename, sqlite3 **ppDb);
extern int sqlite3_close(sqlite3 *db);
extern int sqlite3_exec(sqlite3 *, const char *, void *, void *, char **);
extern int sqlite3_prepare_v2(sqlite3 *, const char *, int, sqlite3_stmt **, const char **);
extern int sqlite3_bind_int64(sqlite3_stmt *, int, int64_t);
extern int sqlite3_step(sqlite3_stmt *);
extern int sqlite3_reset(sqlite3_stmt *);
extern int sqlite3_finalize(sqlite3_stmt *);
extern int64_t sqlite3_column_int64(sqlite3_stmt *, int);

static inline double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

static inline int64_t gen_bal(int64_t id) { return ((id * 7919LL + 13LL) % 100000LL); }
static inline int64_t gen_code(int64_t id) { return ((id * 31337LL + 7LL) % 50000LL); }

static sqlite3 *g_db = NULL;
static int g_alien_inited = 0;

static void cleanup_and_exit(int code) {
    if (g_db) { sqlite3_close(g_db); g_db = NULL; }
    if (g_alien_inited) {
        alien_lib_thread_detach();
        alien_lib_shutdown();
        g_alien_inited = 0;
    }
    exit(code);
}

static void die_sql(int rc, const char *ctx) {
    if (rc != SQLITE_OK) {
        fprintf(stderr, "sqlite err %d at %s\n", rc, ctx);
        cleanup_and_exit(1);
    }
}

static void check_alien_err(const char *ctx) {
    const char *err = alien_last_error();
    if (err) {
        fprintf(stderr, "FAIL: alien error after %s: %s\n", ctx, err);
        cleanup_and_exit(1);
    }
}

/* ---- SQLite3 W1: 500k PK lookups over 50k rows ---- */
static int64_t sqlite_bench_pk(sqlite3 *db, int64_t n_rows, int64_t n_lookups) {
    sqlite3_stmt *q = NULL;
    die_sql(sqlite3_prepare_v2(db, "SELECT balance FROM acct WHERE id = ?1", -1, &q, NULL), "pk");
    int64_t chk = 0;
    for (int64_t i = 0; i < n_lookups; i++) {
        int64_t k = (i * 2654435761LL) % n_rows;
        sqlite3_bind_int64(q, 1, k);
        if (sqlite3_step(q) == SQLITE_ROW) chk += sqlite3_column_int64(q, 0);
        sqlite3_reset(q);
    }
    sqlite3_finalize(q);
    return chk;
}

/* ---- SQLite3 W2: 50k secondary index lookups ---- */
static int64_t sqlite_bench_idx(sqlite3 *db, int64_t n_mod, int64_t n_queries) {
    sqlite3_stmt *q = NULL;
    die_sql(sqlite3_prepare_v2(db, "SELECT balance FROM acct WHERE code = ?1", -1, &q, NULL), "idx");
    int64_t chk = 0;
    for (int64_t i = 0; i < n_queries; i++) {
        int64_t c = (i * 12345LL) % n_mod;
        sqlite3_bind_int64(q, 1, c);
        while (sqlite3_step(q) == SQLITE_ROW) chk += sqlite3_column_int64(q, 0);
        sqlite3_reset(q);
    }
    sqlite3_finalize(q);
    return chk;
}

/* ---- SQLite3 W3: 20x filtered aggregation ---- */
static int64_t sqlite_bench_agg(sqlite3 *db) {
    sqlite3_stmt *q = NULL;
    die_sql(sqlite3_prepare_v2(db, "SELECT SUM(balance) FROM acct WHERE balance >= ?1", -1, &q, NULL), "agg");
    int64_t chk = 0;
    for (int i = 0; i < 20; i++) {
        sqlite3_bind_int64(q, 1, 50000);
        if (sqlite3_step(q) == SQLITE_ROW) chk += sqlite3_column_int64(q, 0);
        sqlite3_reset(q);
    }
    sqlite3_finalize(q);
    return chk;
}

/* ---- SQLite3 populate ---- */
static sqlite3 *sqlite_populate(const char *path, int64_t n_rows) {
    if (strcmp(path, ":memory:") != 0) unlink(path);
    sqlite3 *db = NULL;
    die_sql(sqlite3_open(path, &db), "open");
    die_sql(sqlite3_exec(db, "PRAGMA synchronous=OFF;", NULL, NULL, NULL), "pragma");
    die_sql(sqlite3_exec(db,
        "CREATE TABLE acct (id INTEGER PRIMARY KEY, code INTEGER NOT NULL, "
        "balance INTEGER NOT NULL, tier INTEGER NOT NULL);"
        "CREATE INDEX idx_code ON acct(code);", NULL, NULL, NULL), "ddl");
    sqlite3_stmt *ins = NULL;
    die_sql(sqlite3_prepare_v2(db, "INSERT INTO acct VALUES (?1, ?2, ?3, ?4)", -1, &ins, NULL), "ins");
    die_sql(sqlite3_exec(db, "BEGIN", NULL, NULL, NULL), "begin");
    for (int64_t i = 0; i < n_rows; i++) {
        sqlite3_bind_int64(ins, 1, i);
        sqlite3_bind_int64(ins, 2, gen_code(i));
        sqlite3_bind_int64(ins, 3, gen_bal(i));
        sqlite3_bind_int64(ins, 4, i & 3);
        if (sqlite3_step(ins) != SQLITE_DONE) {
            die_sql(1, "insert step");
        }
        sqlite3_reset(ins);
    }
    die_sql(sqlite3_exec(db, "COMMIT", NULL, NULL, NULL), "commit");
    sqlite3_finalize(ins);
    return db;
}

int main(void) {
    const int64_t N_ROWS = 50000;

    printf("=== AlienDB Embedded C-ABI Benchmark (same process) ===\n\n");

    /* ---- Alien library init ---- */
    printf("alien_abi_version = %u\n", alien_abi_version());
    if (alien_lib_init() != 0) {
        fprintf(stderr, "alien_lib_init failed: %s\n",
                alien_last_error() ? alien_last_error() : "unknown");
        return 1;
    }
    g_alien_inited = 1;
    printf("alien_lib_init: OK\n\n");

    /* ---- Bad-input smoke tests (must return 0 without trapping) ---- */
    printf("--- Bad-input validation (expect all 0, no traps) ---\n");
    int64_t bv;
    bv = alndb_bench_pk_500k(0, 10);    check_alien_err("pk(0,10)");
    printf("  alndb_bench_pk_500k(0,10)       = %lld\n", (long long)bv);
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input pk\n"); cleanup_and_exit(1); }

    bv = alndb_bench_pk_500k(-5, 10);   check_alien_err("pk(-5,10)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input pk neg\n"); cleanup_and_exit(1); }

    bv = alndb_bench_idx_50k(0, 10);    check_alien_err("idx(0,10)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input idx\n"); cleanup_and_exit(1); }

    bv = alndb_bench_graph_200k(0, 10);   check_alien_err("graph(0,10)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input graph\n"); cleanup_and_exit(1); }

    bv = alndb_bench_graph_200k(-5, 10);  check_alien_err("graph(-5,10)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input graph neg\n"); cleanup_and_exit(1); }

    bv = alndb_wal_crc32c(-1);          check_alien_err("crc(-1)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input crc neg\n"); cleanup_and_exit(1); }

    bv = alndb_wal_crc32c(0);           check_alien_err("crc(0)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input crc zero\n"); cleanup_and_exit(1); }

    bv = alndb_query_sum_ge(-1, 0);     check_alien_err("sum_ge(-1,0)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input sum_ge neg\n"); cleanup_and_exit(1); }

    bv = alndb_query_sum_ge(33554433, 0); check_alien_err("sum_ge(33554433,0)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input sum_ge overflow\n"); cleanup_and_exit(1); }

    bv = alndb_bench_agg_ge(N_ROWS, 50000, 0); check_alien_err("agg(n,50k,0)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input agg zero iters\n"); cleanup_and_exit(1); }

    bv = alndb_bench_agg_ge(0, 50000, 20); check_alien_err("agg(0,50k,20)");
    if (bv != 0) { fprintf(stderr, "FAIL: bad-input agg zero rows\n"); cleanup_and_exit(1); }

    /* validate_transfer: negative dst_bal must return 0 */
    bv = alndb_validate_transfer(100, -50, 50); check_alien_err("vt(100,-50,50)");
    printf("  alndb_validate_transfer(100,-50,50)  = %lld (expect 0)\n", (long long)bv);
    if (bv != 0) { fprintf(stderr, "FAIL: validate_transfer neg dst\n"); cleanup_and_exit(1); }

    printf("  All bad-input checks: OK\n\n");

    /* ---- Helper smoke tests ---- */
    int64_t crc = alndb_wal_crc32c(1024);
    check_alien_err("crc32c(1024)");
    printf("alndb_wal_crc32c(1024)      = %lld\n", (long long)crc);

    int64_t vt1 = alndb_validate_transfer(1000, 500, 300);
    int64_t vt2 = alndb_validate_transfer(100, 500, 300);
    check_alien_err("validate_transfer");
    printf("alndb_validate_transfer(1000,500,300) = %lld (expect 1)\n", (long long)vt1);
    printf("alndb_validate_transfer(100,500,300)  = %lld (expect 0)\n", (long long)vt2);
    if (vt1 != 1 || vt2 != 0) {
        fprintf(stderr, "FAIL: validate_transfer\n");
        cleanup_and_exit(1);
    }

    int64_t qsg = alndb_query_sum_ge(N_ROWS, 50000);
    check_alien_err("query_sum_ge");
    printf("alndb_query_sum_ge(50000, 50000) = %lld\n\n", (long long)qsg);

    /* ---- W1: PK lookups (AlienDB: build+query, SQLite3: query-only) ---- */
    printf("--- W1: 500k PK lookups over %lld rows (AlienDB: build+query, SQLite3: query-only) ---\n",
           (long long)N_ROWS);

    double t0 = now_ms();
    int64_t alien_w1 = alndb_bench_pk_500k(N_ROWS, 500000);
    double alien_w1_ms = now_ms() - t0;
    check_alien_err("W1 pk");

    g_db = sqlite_populate(":memory:", N_ROWS);
    t0 = now_ms();
    int64_t sq_w1 = sqlite_bench_pk(g_db, N_ROWS, 500000);
    double sq_w1_ms = now_ms() - t0;

    printf("  AlienDB: %7.2f ms  checksum=%lld\n", alien_w1_ms, (long long)alien_w1);
    printf("  SQLite3: %7.2f ms  checksum=%lld\n", sq_w1_ms, (long long)sq_w1);
    if (alien_w1 != sq_w1) {
        fprintf(stderr, "FAIL: W1 checksum mismatch alien=%lld sq=%lld\n",
                (long long)alien_w1, (long long)sq_w1);
        cleanup_and_exit(1);
    }
    printf("  Checksums match: OK\n\n");

    /* ---- W2: Secondary index lookups (AlienDB: build+query, SQLite3: query-only) ---- */
    printf("--- W2: 50k secondary index lookups (AlienDB: build+query, SQLite3: query-only) ---\n");

    t0 = now_ms();
    int64_t alien_w2 = alndb_bench_idx_50k(N_ROWS, 50000);
    double alien_w2_ms = now_ms() - t0;
    check_alien_err("W2 idx");

    t0 = now_ms();
    int64_t sq_w2 = sqlite_bench_idx(g_db, N_ROWS, 50000);
    double sq_w2_ms = now_ms() - t0;

    printf("  AlienDB: %7.2f ms  checksum=%lld\n", alien_w2_ms, (long long)alien_w2);
    printf("  SQLite3: %7.2f ms  checksum=%lld\n", sq_w2_ms, (long long)sq_w2);
    if (alien_w2 != sq_w2) {
        fprintf(stderr, "FAIL: W2 checksum mismatch alien=%lld sq=%lld\n",
                (long long)alien_w2, (long long)sq_w2);
        cleanup_and_exit(1);
    }
    printf("  Checksums match: OK\n\n");

    /* ---- W3: 20x columnar filtered aggregation (1M genuine row visits) ---- */
    printf("--- W3: 20x columnar filtered aggregation (1M row visits) ---\n");

    t0 = now_ms();
    int64_t alien_w3_sum = alndb_bench_agg_ge(N_ROWS, 50000, 20);
    double alien_w3_ms = now_ms() - t0;
    check_alien_err("W3 agg");

    t0 = now_ms();
    int64_t sq_w3 = sqlite_bench_agg(g_db);
    double sq_w3_ms = now_ms() - t0;

    printf("  AlienDB: %7.2f ms  checksum=%lld\n", alien_w3_ms, (long long)alien_w3_sum);
    printf("  SQLite3: %7.2f ms  checksum=%lld\n", sq_w3_ms, (long long)sq_w3);
    if (alien_w3_sum != sq_w3) {
        fprintf(stderr, "FAIL: W3 checksum mismatch alien=%lld sq=%lld\n",
                (long long)alien_w3_sum, (long long)sq_w3);
        cleanup_and_exit(1);
    }
    printf("  Checksums match: OK\n\n");

    /* ---- W7: AlienGraph entity-link graph ---- */
    printf("--- W7: AlienGraph 10k nodes, 200k edges ---\n");

    t0 = now_ms();
    int64_t alien_graph = alndb_bench_graph_200k(10000, 200000);
    double alien_graph_ms = now_ms() - t0;
    check_alien_err("W7 graph");

    printf("  AlienDB AlienGraph: %7.2f ms  checksum=%lld\n", alien_graph_ms, (long long)alien_graph);
    if (alien_graph == 0) {
        fprintf(stderr, "FAIL: W7 AlienGraph checksum is zero\n");
        cleanup_and_exit(1);
    }
    printf("  Checksum non-zero: OK\n\n");

    /* ---- Cleanup ---- */
    sqlite3_close(g_db);
    g_db = NULL;
    if (alien_lib_thread_detach() != 0) {
        fprintf(stderr, "alien_lib_thread_detach failed\n");
        g_alien_inited = 0;
        return 1;
    }
    if (alien_lib_shutdown() != 0) {
        fprintf(stderr, "alien_lib_shutdown failed\n");
        g_alien_inited = 0;
        return 1;
    }
    g_alien_inited = 0;
    printf("alien_lib_shutdown: OK\n");
    printf("\n=== All embedded C-ABI checks PASSED ===\n");
    return 0;
}
