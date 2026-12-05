/* bench/db/bench_c_baselines.c -- Apples-to-apples C -O3 SQLite3 3.46.1 & LMDB baselines for AlienDB
 * Compile: gcc -O3 -pthread bench/db/bench_c_baselines.c /lib64/libsqlite3.so.0 /lib64/liblmdb.so.0.0.0 -o /tmp/bench_c
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <pthread.h>
#include <sys/stat.h>
#include <sys/resource.h>
#include <unistd.h>

/* Minimal SQLite3 C API declarations (matched to /lib64/libsqlite3.so.0) */
typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
#define SQLITE_OK 0
#define SQLITE_ROW 100
#define SQLITE_DONE 101
#define SQLITE_STATIC ((void(*)(void*))0)
extern int sqlite3_open(const char *filename, sqlite3 **ppDb);
extern int sqlite3_close(sqlite3 *db);
extern int sqlite3_exec(sqlite3 *db, const char *sql, void *cb, void *arg, char **errmsg);
extern int sqlite3_prepare_v2(sqlite3 *db, const char *zSql, int nByte, sqlite3_stmt **ppStmt, const char **pzTail);
extern int sqlite3_bind_int64(sqlite3_stmt *stmt, int idx, int64_t val);
extern int sqlite3_bind_text(sqlite3_stmt *stmt, int idx, const char *val, int n, void(*dtor)(void*));
extern int sqlite3_step(sqlite3_stmt *stmt);
extern int sqlite3_reset(sqlite3_stmt *stmt);
extern int sqlite3_finalize(sqlite3_stmt *stmt);
extern int64_t sqlite3_column_int64(sqlite3_stmt *stmt, int iCol);

/* Minimal LMDB C API declarations (matched to /lib64/liblmdb.so.0.0.0) */
typedef struct MDB_env MDB_env;
typedef struct MDB_txn MDB_txn;
typedef unsigned int MDB_dbi;
typedef struct MDB_val { size_t mv_size; void *mv_data; } MDB_val;
#define MDB_NOSYNC 0x10000
#define MDB_RDONLY 0x20000
#define MDB_NOMETASYNC 0x40000
extern int mdb_env_create(MDB_env **env);
extern int mdb_env_set_mapsize(MDB_env *env, size_t size);
extern int mdb_env_open(MDB_env *env, const char *path, unsigned int flags, mode_t mode);
extern void mdb_env_close(MDB_env *env);
extern int mdb_txn_begin(MDB_env *env, MDB_txn *parent, unsigned int flags, MDB_txn **txn);
extern int mdb_txn_commit(MDB_txn *txn);
extern void mdb_txn_abort(MDB_txn *txn);
extern int mdb_dbi_open(MDB_txn *txn, const char *name, unsigned int flags, MDB_dbi *dbi);
extern int mdb_get(MDB_txn *txn, MDB_dbi dbi, MDB_val *key, MDB_val *data);
extern int mdb_put(MDB_txn *txn, MDB_dbi dbi, MDB_val *key, MDB_val *data, unsigned int flags);

static inline double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

static inline int64_t gen_bal(int64_t id) { return ((id * 7919LL + 13LL) % 100000LL); }
static inline int64_t gen_code(int64_t id) { return ((id * 31337LL + 7LL) % 50000LL); }

static void die_sql(int rc, const char *ctx) {
    if (rc != SQLITE_OK) { fprintf(stderr, "sqlite err %d at %s\n", rc, ctx); exit(1); }
}

static void run_sqlite_suite(const char *label, const char *path, const char *pragma_sql) {
    if (strcmp(path, ":memory:") != 0) {
        unlink(path);
        char wal[256], shm[256];
        snprintf(wal, sizeof(wal), "%s-wal", path);
        snprintf(shm, sizeof(shm), "%s-shm", path);
        unlink(wal); unlink(shm);
    }
    sqlite3 *db = NULL;
    die_sql(sqlite3_open(path, &db), "open");
    if (pragma_sql && pragma_sql[0]) die_sql(sqlite3_exec(db, pragma_sql, NULL, NULL, NULL), "pragma");
    die_sql(sqlite3_exec(db,
        "CREATE TABLE acct (id INTEGER PRIMARY KEY, code INTEGER NOT NULL, balance INTEGER NOT NULL, tier INTEGER NOT NULL);"
        "CREATE INDEX idx_code ON acct(code);", NULL, NULL, NULL), "ddl");

    const int64_t N = 50000;
    sqlite3_stmt *ins = NULL;
    die_sql(sqlite3_prepare_v2(db, "INSERT INTO acct VALUES (?1, ?2, ?3, ?4)", -1, &ins, NULL), "prep ins");

    /* W4a: Bulk insert 50k rows in 1 transaction */
    double t0 = now_ms();
    die_sql(sqlite3_exec(db, "BEGIN", NULL, NULL, NULL), "begin");
    for (int64_t i = 0; i < N; i++) {
        sqlite3_bind_int64(ins, 1, i);
        sqlite3_bind_int64(ins, 2, gen_code(i));
        sqlite3_bind_int64(ins, 3, gen_bal(i));
        sqlite3_bind_int64(ins, 4, i & 3);
        if (sqlite3_step(ins) != SQLITE_DONE) exit(2);
        sqlite3_reset(ins);
    }
    die_sql(sqlite3_exec(db, "COMMIT", NULL, NULL, NULL), "commit");
    double w4a_ms = now_ms() - t0;

    /* W1: 500,000 point PK lookups (prepared stmt, warm cache) */
    sqlite3_stmt *pkq = NULL;
    die_sql(sqlite3_prepare_v2(db, "SELECT balance FROM acct WHERE id = ?1", -1, &pkq, NULL), "prep pk");
    int64_t chk1 = 0;
    /* warmup */
    for (int64_t i = 0; i < 10000; i++) {
        int64_t k = (i * 2654435761LL) % N;
        sqlite3_bind_int64(pkq, 1, k);
        if (sqlite3_step(pkq) == SQLITE_ROW) chk1 += sqlite3_column_int64(pkq, 0);
        sqlite3_reset(pkq);
    }
    chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        int64_t k = (i * 2654435761LL) % N;
        sqlite3_bind_int64(pkq, 1, k);
        if (sqlite3_step(pkq) == SQLITE_ROW) chk1 += sqlite3_column_int64(pkq, 0);
        sqlite3_reset(pkq);
    }
    double w1_ms = now_ms() - t0;

    /* W2: 50,000 secondary index equality lookups (prepared stmt) */
    sqlite3_stmt *idxq = NULL;
    die_sql(sqlite3_prepare_v2(db, "SELECT balance FROM acct WHERE code = ?1", -1, &idxq, NULL), "prep idx");
    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        int64_t c = (i * 12345LL) % 50000LL;
        sqlite3_bind_int64(idxq, 1, c);
        while (sqlite3_step(idxq) == SQLITE_ROW) chk2 += sqlite3_column_int64(idxq, 0);
        sqlite3_reset(idxq);
    }
    double w2_ms = now_ms() - t0;

    /* W3: 20x filtered aggregation over 50k rows (1,000,000 row visits) */
    sqlite3_stmt *aggq = NULL;
    die_sql(sqlite3_prepare_v2(db, "SELECT SUM(balance) FROM acct WHERE balance >= ?1", -1, &aggq, NULL), "prep agg");
    int64_t chk3 = 0;
    t0 = now_ms();
    for (int iter = 0; iter < 20; iter++) {
        sqlite3_bind_int64(aggq, 1, 50000);
        if (sqlite3_step(aggq) == SQLITE_ROW) chk3 += sqlite3_column_int64(aggq, 0);
        sqlite3_reset(aggq);
    }
    double w3_ms = now_ms() - t0;

    /* W4b: 2,000 single-row autocommit transactions (updating existing rows) */
    sqlite3_stmt *updq = NULL;
    die_sql(sqlite3_prepare_v2(db, "UPDATE acct SET balance = ?1 WHERE id = ?2", -1, &updq, NULL), "prep upd");
    t0 = now_ms();
    for (int64_t i = 0; i < 2000; i++) {
        sqlite3_bind_int64(updq, 1, (i * 17LL) % 100000LL);
        sqlite3_bind_int64(updq, 2, i);
        if (sqlite3_step(updq) != SQLITE_DONE) exit(3);
        sqlite3_reset(updq);
    }
    double w4b_ms = now_ms() - t0;

    printf("%-24s | W1_pk500k=%7.2f ms (chk=%lld) | W2_idx50k=%6.2f ms (chk=%lld) | W3_agg1M=%6.2f ms (chk=%lld) | W4a_bulk50k=%6.2f ms | W4b_2k_tx=%7.2f ms\n",
           label, w1_ms, (long long)chk1, w2_ms, (long long)chk2, w3_ms, (long long)chk3, w4a_ms, w4b_ms);

    sqlite3_finalize(ins); sqlite3_finalize(pkq); sqlite3_finalize(idxq);
    sqlite3_finalize(aggq); sqlite3_finalize(updq);
    sqlite3_close(db);
}

typedef struct {
    int shard_id;
    char path[128];
    sqlite3 *db;
    sqlite3_stmt *q;
    pthread_barrier_t *bar;
    int64_t sum;
} ShardArg;

static void *sqlite_shard_worker(void *arg) {
    ShardArg *a = (ShardArg*)arg;
    pthread_barrier_wait(a->bar);
    int64_t acc = 0;
    for (int64_t i = 0; i < 20000; i++) {
        int64_t k = (i * 7919LL) % 6250LL;
        sqlite3_bind_int64(a->q, 1, k);
        if (sqlite3_step(a->q) == SQLITE_ROW) acc += sqlite3_column_int64(a->q, 0);
        sqlite3_reset(a->q);
    }
    a->sum = acc;
    return NULL;
}

static void run_sqlite_8shard(void) {
    ShardArg args[8];
    pthread_t th[8];
    pthread_barrier_t bar;
    pthread_barrier_init(&bar, NULL, 9);
    for (int s = 0; s < 8; s++) {
        args[s].shard_id = s;
        args[s].bar = &bar;
        snprintf(args[s].path, sizeof(args[s].path), "/tmp/aliendb-67cdb48a/sq_sh_%d.db", s);
        unlink(args[s].path);
        sqlite3 *db = NULL;
        die_sql(sqlite3_open(args[s].path, &db), "sh init");
        die_sql(sqlite3_exec(db, "PRAGMA journal_mode=WAL; PRAGMA synchronous=OFF; CREATE TABLE acct (id INTEGER PRIMARY KEY, balance INTEGER);", NULL, NULL, NULL), "sh ddl");
        sqlite3_stmt *ins = NULL;
        die_sql(sqlite3_prepare_v2(db, "INSERT INTO acct VALUES (?1, ?2)", -1, &ins, NULL), "sh ins");
        die_sql(sqlite3_exec(db, "BEGIN", NULL, NULL, NULL), "sh beg");
        for (int64_t i = 0; i < 6250; i++) {
            sqlite3_bind_int64(ins, 1, i);
            sqlite3_bind_int64(ins, 2, gen_bal(i * 8 + s));
            sqlite3_step(ins);
            sqlite3_reset(ins);
        }
        die_sql(sqlite3_exec(db, "COMMIT", NULL, NULL, NULL), "sh com");
        sqlite3_finalize(ins);
        args[s].db = db;
        die_sql(sqlite3_prepare_v2(db, "SELECT balance FROM acct WHERE id = ?1", -1, &args[s].q, NULL), "sh prep");
        /* warmup 1k lookups per shard */
        for (int64_t i = 0; i < 1000; i++) {
            sqlite3_bind_int64(args[s].q, 1, (i * 7919LL) % 6250LL);
            sqlite3_step(args[s].q);
            sqlite3_reset(args[s].q);
        }
        pthread_create(&th[s], NULL, sqlite_shard_worker, &args[s]);
    }
    double t0 = now_ms();
    pthread_barrier_wait(&bar);
    int64_t tot = 0;
    for (int s = 0; s < 8; s++) { pthread_join(th[s], NULL); tot += args[s].sum; }
    double ms = now_ms() - t0;
    for (int s = 0; s < 8; s++) { sqlite3_finalize(args[s].q); sqlite3_close(args[s].db); }
    pthread_barrier_destroy(&bar);
    printf("%-24s | W5_8shard_160k=%6.2f ms (chk=%lld)\n", "SQLite3 8-file pthreads", ms, (long long)tot);
}

static void run_lmdb_suite(const char *dir) {
    mkdir(dir, 0755);
    char dpath[256], lpath[256];
    snprintf(dpath, sizeof(dpath), "%s/data.mdb", dir);
    snprintf(lpath, sizeof(lpath), "%s/lock.mdb", dir);
    unlink(dpath); unlink(lpath);

    MDB_env *env = NULL;
    if (mdb_env_create(&env) != 0) exit(10);
    mdb_env_set_mapsize(env, 128ULL * 1024ULL * 1024ULL);
    if (mdb_env_open(env, dir, MDB_NOSYNC | MDB_NOMETASYNC, 0644) != 0) exit(11);

    const int64_t N = 50000;
    MDB_txn *txn = NULL;
    MDB_dbi dbi = 0;
    mdb_txn_begin(env, NULL, 0, &txn);
    mdb_dbi_open(txn, NULL, 0, &dbi);

    /* W4a: Bulk insert 50k rows */
    double t0 = now_ms();
    for (int64_t i = 0; i < N; i++) {
        int64_t v = gen_bal(i);
        MDB_val k = { sizeof(i), &i }, d = { sizeof(v), &v };
        mdb_put(txn, dbi, &k, &d, 0);
    }
    mdb_txn_commit(txn);
    double w4a_ms = now_ms() - t0;

    /* W1: 500k PK lookups inside read-only txn */
    mdb_txn_begin(env, NULL, MDB_RDONLY, &txn);
    int64_t chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        int64_t kk = (i * 2654435761LL) % N;
        MDB_val k = { sizeof(kk), &kk }, d = { 0, NULL };
        if (mdb_get(txn, dbi, &k, &d) == 0) chk1 += *(int64_t*)d.mv_data;
    }
    double w1_ms = now_ms() - t0;
    mdb_txn_abort(txn);

    /* W4b: 2,000 single-row write transactions (MDB_NOSYNC) */
    t0 = now_ms();
    for (int64_t i = 0; i < 2000; i++) {
        int64_t v = (i * 17LL) % 100000LL;
        mdb_txn_begin(env, NULL, 0, &txn);
        MDB_val k = { sizeof(i), &i }, d = { sizeof(v), &v };
        mdb_put(txn, dbi, &k, &d, 0);
        mdb_txn_commit(txn);
    }
    double w4b_ms = now_ms() - t0;

    printf("%-24s | W1_pk500k=%7.2f ms (chk=%lld) | W4a_bulk50k=%6.2f ms | W4b_2k_tx=%7.2f ms\n",
           "LMDB C -O3 (NOSYNC)", w1_ms, (long long)chk1, w4a_ms, w4b_ms);
    mdb_env_close(env);
}

int main(void) {
    run_sqlite_suite("SQLite3 :memory:", ":memory:", "");
    run_sqlite_suite("SQLite3 WAL sync=OFF", "/tmp/aliendb-67cdb48a/sq_off.db",
                     "PRAGMA journal_mode=WAL; PRAGMA synchronous=OFF;");
    run_sqlite_suite("SQLite3 WAL sync=NORMAL", "/tmp/aliendb-67cdb48a/sq_norm.db",
                     "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;");
    run_lmdb_suite("/tmp/aliendb-67cdb48a/lmdb_bench");
    run_sqlite_8shard();
    struct rusage ru;
    getrusage(RUSAGE_SELF, &ru);
    printf("C baseline peak RSS: %ld KiB\n", ru.ru_maxrss);
    return 0;
}
