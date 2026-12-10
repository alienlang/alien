/* SQLite 3.45+ comparison for bench_jsonb_expr.aln. Link with SQLite or its amalgamation.
 * Example: cc -O3 -I<amalgamation> bench/db/bench_jsonb_expr_sqlite.c <amalgamation>/sqlite3.c -lm -lpthread -o jsonb-sqlite
 * (or link a static libsqlite3.a of 3.45+). Equality probes and 10-key range probes are timed separately.
 */
#define _POSIX_C_SOURCE 200809L
#include <sqlite3.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static void check(sqlite3 *db, int rc, int expected) {
    if (rc != expected) {
        fprintf(stderr, "SQLite error %d (expected %d): %s\n", rc, expected, sqlite3_errmsg(db));
        exit(1);
    }
}

static int64_t now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        perror("clock_gettime");
        exit(1);
    }
    return (int64_t)ts.tv_sec * 1000000000 + ts.tv_nsec;
}

/* Prepared predicates mirror the fixed containment templates in the Alien benchmark.
 * Use indexed scalar predicates, then require both array fields on the same object. */
static int64_t containment_probe(sqlite3 *db, const char *sql, char keys[5000][6]) {
    sqlite3_stmt *q = NULL;
    check(db, sqlite3_prepare_v2(db, sql, -1, &q, NULL), SQLITE_OK);
    int64_t start = now_ns();
    for (int i = 0; i < 10000; i++) {
        int id = i * 151 % 5000;
        check(db, sqlite3_bind_text(q, 1, keys[id], 5, SQLITE_STATIC), SQLITE_OK);
        check(db, sqlite3_step(q), SQLITE_ROW);
        if (sqlite3_column_int(q, 0) != id) exit(2);
        check(db, sqlite3_step(q), SQLITE_DONE);
        check(db, sqlite3_reset(q), SQLITE_OK);
    }
    int64_t elapsed = now_ns() - start;
    check(db, sqlite3_finalize(q), SQLITE_OK);
    return elapsed / 10000;
}

/* The second row per city is an array correlation decoy, not another match. */
static int containment(void) {
    sqlite3 *db = NULL;
    if (sqlite3_libversion_number() != 3054001) {
        fprintf(stderr, "Expected SQLite 3.54.1, got %s\n", sqlite3_libversion());
        return 1;
    }
    check(db, sqlite3_open(":memory:", &db), SQLITE_OK);
    check(db, sqlite3_exec(db,
        "CREATE TABLE docs(id INTEGER PRIMARY KEY, j BLOB NOT NULL);"
        "WITH RECURSIVE seq(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM seq WHERE i<9999)"
        " INSERT INTO docs SELECT i, jsonb(json_object("
        " 'user', json_object('city',printf('%d',10000+i%5000),'role',iif(i<5000,'admin','visitor')),"
        " 'active', json(iif(i<5000,'true','false')),"
        " 'items', json(iif(i<5000,'[{\"k\":\"needle\",\"v\":7},{\"k\":\"other\",\"v\":8}]',"
        " '[{\"k\":\"needle\",\"v\":8},{\"k\":\"other\",\"v\":7}]')))) FROM seq;"
        "CREATE INDEX nested ON docs(json_extract(j,'$.user.city'),json_extract(j,'$.user.role'),json_type(j,'$.active'));"
        "CREATE INDEX city ON docs(json_extract(j,'$.user.city'));", NULL, NULL, NULL), SQLITE_OK);
    const char *nested = "SELECT id FROM docs INDEXED BY nested WHERE json_extract(j,'$.user.city')=?1"
        " AND json_extract(j,'$.user.role')='admin' AND json_type(j,'$.active')='true'";
    const char *tree = "SELECT id FROM docs INDEXED BY city WHERE json_extract(j,'$.user.city')=?1"
        " AND json_type(j,'$.active')='true' AND EXISTS(SELECT 1 FROM json_tree(j,'$.user') AS x"
        " WHERE x.path='$.user' AND x.key='role' AND x.type='text' AND x.atom='admin')";
    const char *arrays = "SELECT id FROM docs INDEXED BY city WHERE json_extract(j,'$.user.city')=?1"
        " AND EXISTS(SELECT 1 FROM json_tree(j,'$.items') AS x WHERE x.path='$.items' AND x.type='object'"
        " AND json_extract(x.value,'$.k')='needle' AND json_extract(x.value,'$.v')=7)";
    char keys[5000][6];
    for (int i = 0; i < 5000; i++) snprintf(keys[i], sizeof keys[i], "%d", i + 10000);
    int64_t a = containment_probe(db, nested, keys);
    int64_t b = containment_probe(db, arrays, keys);
    int64_t c = containment_probe(db, tree, keys);
    printf("%lld %lld %lld\n", (long long)a, (long long)b, (long long)c);
    check(db, sqlite3_close(db), SQLITE_OK);
    return 0;
}

int main(int argc, char **argv) {
    if (argc == 2 && strcmp(argv[1], "--containment") == 0) return containment();
    sqlite3 *db = NULL;
    sqlite3_stmt *query = NULL;
    check(db, sqlite3_open(":memory:", &db), SQLITE_OK);
    check(db, sqlite3_exec(db,
        "CREATE TABLE docs(id INTEGER PRIMARY KEY, j BLOB NOT NULL);"
        "WITH RECURSIVE seq(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM seq WHERE i<9999)"
        " INSERT INTO docs SELECT i, jsonb(json_object('city', printf('%d', 10000+i%5000))) FROM seq;"
        "CREATE INDEX city ON docs(json_extract(j,'$.city'));", NULL, NULL, NULL), SQLITE_OK);
    /* Require the expression index, rather than accidentally timing a table scan. */
    check(db, sqlite3_prepare_v2(db, "SELECT id FROM docs INDEXED BY city WHERE json_extract(j,'$.city')=?",
                                -1, &query, NULL), SQLITE_OK);
    int hits = 0;
    int64_t start = now_ns();
    for (int i = 0; i < 10000; i++) {
        char key[16];
        snprintf(key, sizeof key, "%d", 10000 + i * 151 % 5000);
        check(db, sqlite3_bind_text(query, 1, key, -1, SQLITE_STATIC), SQLITE_OK);
        int rc;
        while ((rc = sqlite3_step(query)) == SQLITE_ROW) {
            hits++;
        }
        check(db, rc, SQLITE_DONE);
        check(db, sqlite3_reset(query), SQLITE_OK);
        check(db, sqlite3_clear_bindings(query), SQLITE_OK);
    }
    int64_t elapsed = now_ns() - start;
    check(db, sqlite3_finalize(query), SQLITE_OK);
    /* Ranges of 10 consecutive keys (20 matches each), as range10_ns in bench_jsonb_expr.aln. */
    sqlite3_stmt *range = NULL;
    check(db, sqlite3_prepare_v2(db, "SELECT id FROM docs INDEXED BY city WHERE json_extract(j,'$.city') BETWEEN ? AND ?",
                                -1, &range, NULL), SQLITE_OK);
    int rhits = 0;
    int64_t rstart = now_ns();
    for (int i = 0; i < 10000; i++) {
        char lo[16], hi[16];
        int k = 10000 + i * 151 % 4990;
        snprintf(lo, sizeof lo, "%d", k);
        snprintf(hi, sizeof hi, "%d", k + 9);
        check(db, sqlite3_bind_text(range, 1, lo, -1, SQLITE_STATIC), SQLITE_OK);
        check(db, sqlite3_bind_text(range, 2, hi, -1, SQLITE_STATIC), SQLITE_OK);
        int rc;
        while ((rc = sqlite3_step(range)) == SQLITE_ROW) {
            rhits++;
        }
        check(db, rc, SQLITE_DONE);
        check(db, sqlite3_reset(range), SQLITE_OK);
    }
    int64_t relapsed = now_ns() - rstart;
    check(db, sqlite3_finalize(range), SQLITE_OK);
    printf("SQLite %s JSONB index_ns=%lld range10_ns=%lld hits=%d\n", sqlite3_libversion(), (long long)(elapsed / 10000),
           (long long)(relapsed / 10000), hits);
    check(db, sqlite3_close(db), SQLITE_OK);
    return hits == 20000 && rhits == 200000 ? 0 : 1;
}
