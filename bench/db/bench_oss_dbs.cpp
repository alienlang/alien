/*
 * bench/db/bench_oss_dbs.cpp
 * Multi-Database Open-Source Benchmark Suite for AlienDB.
 *
 * Compares SQLite3, LMDB, DuckDB, RocksDB, LevelDB, and Valkey/Redis OSS
 * head-to-head against AlienDB on identical deterministic datasets, queries,
 * and verified bit-exact checksums (W1, W2, W3, W4a, W4b, and W7 AlienGraph).
 *
 * Example build command (enable available engines via -DHAVE_*):
 *   g++ -O3 -std=c++17 -Wall -Wextra -pthread \
 *       -DHAVE_SQLITE3 -DHAVE_LMDB -DHAVE_DUCKDB \
 *       -DHAVE_ROCKSDB -DHAVE_LEVELDB -DHAVE_VALKEY \
 *       -I<deps>/include -L<deps>/lib -Wl,-rpath,<deps>/lib \
 *       bench/db/bench_oss_dbs.cpp \
 *       -lsqlite3 -llmdb -lduckdb -lrocksdb -lleveldb \
 *       -lz -lbz2 -llz4 -lzstd -lsnappy -ldl -lm \
 *       -o /tmp/bench_oss_dbs
 */

#include <arpa/inet.h>
#include <cerrno>
#include <cinttypes>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <string>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include <vector>

#ifdef HAVE_SQLITE3
#if __has_include(<sqlite3.h>)
#include <sqlite3.h>
#else
extern "C" {
typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
#define SQLITE_OK 0
#define SQLITE_ROW 100
#define SQLITE_DONE 101
int sqlite3_open(const char *filename, sqlite3 **ppDb);
int sqlite3_close(sqlite3 *db);
int sqlite3_exec(sqlite3 *db, const char *sql, void *cb, void *arg, char **errmsg);
int sqlite3_prepare_v2(sqlite3 *db, const char *zSql, int nByte, sqlite3_stmt **ppStmt, const char **pzTail);
int sqlite3_bind_int64(sqlite3_stmt *stmt, int idx, int64_t val);
int sqlite3_step(sqlite3_stmt *stmt);
int sqlite3_reset(sqlite3_stmt *stmt);
int sqlite3_finalize(sqlite3_stmt *stmt);
int64_t sqlite3_column_int64(sqlite3_stmt *stmt, int iCol);
}
#endif
#endif

#ifdef HAVE_LMDB
#include <lmdb.h>
#endif

#ifdef HAVE_DUCKDB
#include <duckdb.h>
#endif

#ifdef HAVE_ROCKSDB
#include <rocksdb/cache.h>
#include <rocksdb/db.h>
#include <rocksdb/filter_policy.h>
#include <rocksdb/options.h>
#include <rocksdb/table.h>
#include <rocksdb/write_batch.h>
#endif

#ifdef HAVE_LEVELDB
#include <leveldb/cache.h>
#include <leveldb/db.h>
#include <leveldb/filter_policy.h>
#include <leveldb/options.h>
#include <leveldb/write_batch.h>
#endif

namespace {

// Expected bit-exact checksums shared with bench_aliendb.aln and bench_graph_alndb.aln.
constexpr int64_t kAccountsN = 50000;
constexpr int64_t kChkW1 = 24997750000LL;
constexpr int64_t kChkW2 = 2499075000LL;
constexpr int64_t kChkW3 = 37493998820LL;

constexpr int64_t kGraphNodes = 10000;
constexpr int64_t kGraphDeg = 20;
constexpr int64_t kChkT1 = 9996700000LL;
constexpr int64_t kChkT2 = 2499750000LL;
constexpr int64_t kChkT3 = 4000000LL;
constexpr int64_t kChkT4 = 624387500LL;

inline double now_ms() {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return static_cast<double>(ts.tv_sec) * 1000.0 + static_cast<double>(ts.tv_nsec) / 1e6;
}

inline int64_t gen_bal(int64_t id) { return (id * 7919LL + 13LL) % 100000LL; }
inline int64_t gen_code(int64_t id) { return (id * 31337LL + 7LL) % 50000LL; }

struct AcctPayload {
    int64_t code;
    int64_t balance;
    int64_t tier;
};

inline void encode_be64(uint8_t *dst, uint64_t v) {
    dst[0] = static_cast<uint8_t>(v >> 56);
    dst[1] = static_cast<uint8_t>(v >> 48);
    dst[2] = static_cast<uint8_t>(v >> 40);
    dst[3] = static_cast<uint8_t>(v >> 32);
    dst[4] = static_cast<uint8_t>(v >> 24);
    dst[5] = static_cast<uint8_t>(v >> 16);
    dst[6] = static_cast<uint8_t>(v >> 8);
    dst[7] = static_cast<uint8_t>(v);
}

[[maybe_unused]] void assert_chk(const char *engine, const char *wl, int64_t got, int64_t expected) {
    if (got != expected) {
        std::fprintf(stderr, "CHECKSUM MISMATCH [%s %s]: got=%" PRId64 " expected=%" PRId64 "\n",
                     engine, wl, got, expected);
        std::exit(1);
    }
}

[[maybe_unused]] void remove_recursive(const std::string &path) {
    struct stat st;
    if (lstat(path.c_str(), &st) != 0) return;
    if (S_ISDIR(st.st_mode)) {
        DIR *d = opendir(path.c_str());
        if (d) {
            struct dirent *ent;
            while ((ent = readdir(d)) != nullptr) {
                if (std::strcmp(ent->d_name, ".") == 0 || std::strcmp(ent->d_name, "..") == 0) continue;
                remove_recursive(path + "/" + ent->d_name);
            }
            closedir(d);
        }
        rmdir(path.c_str());
    } else {
        unlink(path.c_str());
    }
}

class TempDir {
public:
    explicit TempDir(const char *prefix) {
        const char *tmp = std::getenv("TMPDIR");
        if (!tmp || !tmp[0]) tmp = "/tmp";
        std::string tmpl = std::string(tmp) + "/" + prefix + "_XXXXXX";
        std::vector<char> buf(tmpl.begin(), tmpl.end());
        buf.push_back('\0');
        char *res = mkdtemp(buf.data());
        if (!res) {
            std::perror("mkdtemp");
            std::exit(1);
        }
        path_ = res;
    }
    ~TempDir() {
        if (!path_.empty()) remove_recursive(path_);
    }
    const std::string &path() const { return path_; }

private:
    std::string path_;
};

// ============================================================================
// 1. SQLite3 3.46.1
// ============================================================================
#ifdef HAVE_SQLITE3

void die_sql(int rc, const char *ctx) {
    if (rc != SQLITE_OK) {
        std::fprintf(stderr, "sqlite3 error %d at %s\n", rc, ctx);
        std::exit(1);
    }
}

void run_sqlite_accounts(const char *label, const std::string &path, const char *pragma_sql) {
    sqlite3 *db = nullptr;
    die_sql(sqlite3_open(path.c_str(), &db), "open");
    if (pragma_sql && pragma_sql[0]) {
        die_sql(sqlite3_exec(db, pragma_sql, nullptr, nullptr, nullptr), "pragma");
    }
    die_sql(sqlite3_exec(
                db,
                "CREATE TABLE acct (id INTEGER PRIMARY KEY, code INTEGER NOT NULL, "
                "balance INTEGER NOT NULL, tier INTEGER NOT NULL);"
                "CREATE INDEX idx_code ON acct(code);",
                nullptr, nullptr, nullptr),
            "ddl");

    sqlite3_stmt *ins = nullptr;
    die_sql(sqlite3_prepare_v2(db, "INSERT INTO acct VALUES (?1, ?2, ?3, ?4)", -1, &ins, nullptr), "prep ins");

    // W4a: Bulk insert 50k rows
    double t0 = now_ms();
    die_sql(sqlite3_exec(db, "BEGIN", nullptr, nullptr, nullptr), "begin");
    for (int64_t i = 0; i < kAccountsN; i++) {
        sqlite3_bind_int64(ins, 1, i);
        sqlite3_bind_int64(ins, 2, gen_code(i));
        sqlite3_bind_int64(ins, 3, gen_bal(i));
        sqlite3_bind_int64(ins, 4, i & 3);
        if (sqlite3_step(ins) != SQLITE_DONE) std::exit(2);
        sqlite3_reset(ins);
    }
    die_sql(sqlite3_exec(db, "COMMIT", nullptr, nullptr, nullptr), "commit");
    double w4a_ms = now_ms() - t0;

    // W1: 500k PK lookups
    sqlite3_stmt *pkq = nullptr;
    die_sql(sqlite3_prepare_v2(db, "SELECT balance FROM acct WHERE id = ?1", -1, &pkq, nullptr), "prep pk");
    int64_t chk1 = 0;
    for (int64_t i = 0; i < 10000; i++) {
        int64_t k = (i * 2654435761LL) % kAccountsN;
        sqlite3_bind_int64(pkq, 1, k);
        if (sqlite3_step(pkq) == SQLITE_ROW) chk1 += sqlite3_column_int64(pkq, 0);
        sqlite3_reset(pkq);
    }
    chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        int64_t k = (i * 2654435761LL) % kAccountsN;
        sqlite3_bind_int64(pkq, 1, k);
        if (sqlite3_step(pkq) == SQLITE_ROW) chk1 += sqlite3_column_int64(pkq, 0);
        sqlite3_reset(pkq);
    }
    double w1_ms = now_ms() - t0;
    assert_chk(label, "W1", chk1, kChkW1);

    // W2: 50k secondary index equality lookups
    sqlite3_stmt *idxq = nullptr;
    die_sql(sqlite3_prepare_v2(db, "SELECT balance FROM acct WHERE code = ?1", -1, &idxq, nullptr), "prep idx");
    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        int64_t c = (i * 12345LL) % kAccountsN;
        sqlite3_bind_int64(idxq, 1, c);
        while (sqlite3_step(idxq) == SQLITE_ROW) chk2 += sqlite3_column_int64(idxq, 0);
        sqlite3_reset(idxq);
    }
    double w2_ms = now_ms() - t0;
    assert_chk(label, "W2", chk2, kChkW2);

    // W3: 20x filtered aggregate (1,000,000 row visits)
    sqlite3_stmt *aggq = nullptr;
    die_sql(sqlite3_prepare_v2(db, "SELECT SUM(balance) FROM acct WHERE balance >= ?1", -1, &aggq, nullptr),
            "prep agg");
    int64_t chk3 = 0;
    t0 = now_ms();
    for (int iter = 0; iter < 20; iter++) {
        sqlite3_bind_int64(aggq, 1, 50000);
        if (sqlite3_step(aggq) == SQLITE_ROW) chk3 += sqlite3_column_int64(aggq, 0);
        sqlite3_reset(aggq);
    }
    double w3_ms = now_ms() - t0;
    assert_chk(label, "W3", chk3, kChkW3);

    // W4b: 2,000 single-row write transactions
    sqlite3_stmt *updq = nullptr;
    die_sql(sqlite3_prepare_v2(db, "UPDATE acct SET balance = ?1 WHERE id = ?2", -1, &updq, nullptr), "prep upd");
    t0 = now_ms();
    for (int64_t i = 0; i < 2000; i++) {
        sqlite3_bind_int64(updq, 1, (i * 17LL) % 100000LL);
        sqlite3_bind_int64(updq, 2, i);
        if (sqlite3_step(updq) != SQLITE_DONE) std::exit(3);
        sqlite3_reset(updq);
    }
    double w4b_ms = now_ms() - t0;

    std::printf(
        "%-26s | W1=%.2f | W2=%.2f | W3=%.2f | W4a=%.2f | W4b=%.2f\n",
        label, w1_ms, w2_ms, w3_ms, w4a_ms, w4b_ms);

    sqlite3_finalize(ins);
    sqlite3_finalize(pkq);
    sqlite3_finalize(idxq);
    sqlite3_finalize(aggq);
    sqlite3_finalize(updq);
    sqlite3_close(db);
}

void run_sqlite_graph() {
    sqlite3 *db = nullptr;
    die_sql(sqlite3_open(":memory:", &db), "graph open");
    die_sql(sqlite3_exec(
                db,
                "CREATE TABLE graph_objects (id INTEGER PRIMARY KEY, otype INTEGER NOT NULL, "
                "version INTEGER NOT NULL, score INTEGER NOT NULL);"
                "CREATE TABLE graph_edges (id1 INTEGER NOT NULL, atype INTEGER NOT NULL, "
                "id2 INTEGER NOT NULL, time INTEGER NOT NULL, PRIMARY KEY (id1, atype, id2));"
                "CREATE INDEX idx_graph_range ON graph_edges (id1, atype, time DESC, id2 DESC);",
                nullptr, nullptr, nullptr),
            "graph ddl");

    sqlite3_stmt *inso = nullptr, *insa = nullptr;
    die_sql(sqlite3_prepare_v2(db, "INSERT INTO graph_objects VALUES (?1, 1, 1, ?2)", -1, &inso, nullptr), "inso");
    die_sql(sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO graph_edges VALUES (?1, 1, ?2, ?3)", -1, &insa, nullptr),
            "insa");

    double t0 = now_ms();
    die_sql(sqlite3_exec(db, "BEGIN", nullptr, nullptr, nullptr), "beg");
    for (int64_t u = 0; u < kGraphNodes; u++) {
        sqlite3_bind_int64(inso, 1, u);
        sqlite3_bind_int64(inso, 2, gen_bal(u));
        sqlite3_step(inso);
        sqlite3_reset(inso);
        for (int64_t d = 0; d < kGraphDeg; d++) {
            int64_t v = (u + 1 + d * 37LL) % kGraphNodes;
            int64_t ts = 1000000LL + u * 31LL + d * 17LL;
            sqlite3_bind_int64(insa, 1, u);
            sqlite3_bind_int64(insa, 2, v);
            sqlite3_bind_int64(insa, 3, ts);
            sqlite3_step(insa);
            sqlite3_reset(insa);
        }
    }
    die_sql(sqlite3_exec(db, "COMMIT", nullptr, nullptr, nullptr), "com");
    double load_ms = now_ms() - t0;

    sqlite3_stmt *qobj = nullptr;
    die_sql(sqlite3_prepare_v2(db, "SELECT score FROM graph_objects WHERE id = ?1", -1, &qobj, nullptr), "qobj");
    int64_t chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        sqlite3_bind_int64(qobj, 1, (i * 2654435761LL) % kGraphNodes);
        if (sqlite3_step(qobj) == SQLITE_ROW) chk1 += sqlite3_column_int64(qobj, 0);
        sqlite3_reset(qobj);
    }
    double t1_ms = now_ms() - t0;
    assert_chk("SQLite3 Graph", "T1", chk1, kChkT1);

    sqlite3_stmt *qrng = nullptr;
    die_sql(sqlite3_prepare_v2(
                db, "SELECT id2 FROM graph_edges WHERE id1 = ?1 AND atype = 1 ORDER BY time DESC, id2 DESC LIMIT 10",
                -1, &qrng, nullptr),
            "qrng");
    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        sqlite3_bind_int64(qrng, 1, (i * 7919LL) % kGraphNodes);
        while (sqlite3_step(qrng) == SQLITE_ROW) chk2 += sqlite3_column_int64(qrng, 0);
        sqlite3_reset(qrng);
    }
    double t2_ms = now_ms() - t0;
    assert_chk("SQLite3 Graph", "T2", chk2, kChkT2);

    sqlite3_stmt *qcnt = nullptr;
    die_sql(sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM graph_edges WHERE id1 = ?1 AND atype = 1", -1, &qcnt, nullptr),
            "qcnt");
    int64_t chk3 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        sqlite3_bind_int64(qcnt, 1, (i * 7919LL) % kGraphNodes);
        if (sqlite3_step(qcnt) == SQLITE_ROW) chk3 += sqlite3_column_int64(qcnt, 0);
        sqlite3_reset(qcnt);
    }
    double t3_ms = now_ms() - t0;
    assert_chk("SQLite3 Graph", "T3", chk3, kChkT3);

    sqlite3_stmt *qfof = nullptr;
    die_sql(sqlite3_prepare_v2(
                db, "SELECT id2 FROM graph_edges WHERE id1 = ?1 AND atype = 1 ORDER BY time DESC, id2 DESC LIMIT 5",
                -1, &qfof, nullptr),
            "qfof");
    int64_t chk4 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 5000; i++) {
        int64_t root = (i * 313LL) % kGraphNodes;
        int64_t h1[5];
        int n1 = 0;
        sqlite3_bind_int64(qfof, 1, root);
        while (sqlite3_step(qfof) == SQLITE_ROW && n1 < 5) h1[n1++] = sqlite3_column_int64(qfof, 0);
        sqlite3_reset(qfof);
        for (int j = 0; j < n1; j++) {
            sqlite3_bind_int64(qfof, 1, h1[j]);
            while (sqlite3_step(qfof) == SQLITE_ROW) chk4 += sqlite3_column_int64(qfof, 0);
            sqlite3_reset(qfof);
        }
    }
    double t4_ms = now_ms() - t0;
    assert_chk("SQLite3 Graph", "T4", chk4, kChkT4);

    std::printf(
        "%-26s | T0=%.2f | T1=%.2f | T2=%.2f | T3=%.2f | T4=%.2f\n",
        "SQLite3 Graph (:memory:)", load_ms, t1_ms, t2_ms, t3_ms, t4_ms);

    sqlite3_finalize(inso);
    sqlite3_finalize(insa);
    sqlite3_finalize(qobj);
    sqlite3_finalize(qrng);
    sqlite3_finalize(qcnt);
    sqlite3_finalize(qfof);
    sqlite3_close(db);
}

#endif  // HAVE_SQLITE3

// ============================================================================
// 2. LMDB 0.9.33
// ============================================================================
#ifdef HAVE_LMDB

void die_mdb(int rc, const char *ctx) {
    if (rc != 0) {
        std::fprintf(stderr, "lmdb error %d (%s) at %s\n", rc, mdb_strerror(rc), ctx);
        std::exit(1);
    }
}

void run_lmdb_accounts() {
    TempDir dir_nosync("oss_lmdb_ns");
    MDB_env *env = nullptr;
    die_mdb(mdb_env_create(&env), "create");
    die_mdb(mdb_env_set_mapsize(env, 256ULL * 1024ULL * 1024ULL), "mapsize");
    die_mdb(mdb_env_set_maxdbs(env, 8), "maxdbs");
    die_mdb(mdb_env_open(env, dir_nosync.path().c_str(), MDB_NOSYNC | MDB_NOMETASYNC, 0644), "open");

    MDB_txn *txn = nullptr;
    MDB_dbi dbi_pk = 0, dbi_idx = 0;
    die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "begin ddl");
    die_mdb(mdb_dbi_open(txn, "pk", MDB_CREATE, &dbi_pk), "dbi pk");
    die_mdb(mdb_dbi_open(txn, "idx_code", MDB_CREATE, &dbi_idx), "dbi idx");
    die_mdb(mdb_txn_commit(txn), "commit ddl");

    // W4a: Bulk insert 50k rows + secondary index
    double t0 = now_ms();
    die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "begin w4a");
    for (int64_t i = 0; i < kAccountsN; i++) {
        uint8_t kbuf[8];
        encode_be64(kbuf, static_cast<uint64_t>(i));
        AcctPayload val{gen_code(i), gen_bal(i), i & 3};
        MDB_val k{sizeof(kbuf), kbuf};
        MDB_val d{sizeof(val), &val};
        die_mdb(mdb_put(txn, dbi_pk, &k, &d, 0), "put pk");

        uint8_t ikbuf[16];
        encode_be64(ikbuf, static_cast<uint64_t>(val.code));
        encode_be64(ikbuf + 8, static_cast<uint64_t>(i));
        MDB_val ik{sizeof(ikbuf), ikbuf};
        MDB_val id{0, nullptr};
        die_mdb(mdb_put(txn, dbi_idx, &ik, &id, 0), "put idx");
    }
    die_mdb(mdb_txn_commit(txn), "commit w4a");
    double w4a_ms = now_ms() - t0;

    // W1: 500k PK lookups inside MDB_RDONLY txn
    die_mdb(mdb_txn_begin(env, nullptr, MDB_RDONLY, &txn), "begin w1");
    int64_t chk1 = 0;
    for (int64_t i = 0; i < 10000; i++) {
        uint8_t kbuf[8];
        encode_be64(kbuf, static_cast<uint64_t>((i * 2654435761LL) % kAccountsN));
        MDB_val k{sizeof(kbuf), kbuf}, d{0, nullptr};
        if (mdb_get(txn, dbi_pk, &k, &d) == 0) {
            chk1 += static_cast<const AcctPayload *>(d.mv_data)->balance;
        }
    }
    chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        uint8_t kbuf[8];
        encode_be64(kbuf, static_cast<uint64_t>((i * 2654435761LL) % kAccountsN));
        MDB_val k{sizeof(kbuf), kbuf}, d{0, nullptr};
        if (mdb_get(txn, dbi_pk, &k, &d) == 0) {
            chk1 += static_cast<const AcctPayload *>(d.mv_data)->balance;
        }
    }
    double w1_ms = now_ms() - t0;
    assert_chk("LMDB", "W1", chk1, kChkW1);

    // W2: 50k secondary index lookups via cursor prefix scan + PK lookup
    MDB_cursor *cur = nullptr;
    die_mdb(mdb_cursor_open(txn, dbi_idx, &cur), "cur idx");
    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        uint8_t pfx[16];
        encode_be64(pfx, static_cast<uint64_t>((i * 12345LL) % kAccountsN));
        encode_be64(pfx + 8, 0);
        MDB_val k{sizeof(pfx), pfx}, d{0, nullptr};
        int rc = mdb_cursor_get(cur, &k, &d, MDB_SET_RANGE);
        while (rc == 0 && k.mv_size == 16 && std::memcmp(k.mv_data, pfx, 8) == 0) {
            const uint8_t *kp = static_cast<const uint8_t *>(k.mv_data);
            MDB_val pk{8, const_cast<uint8_t *>(kp + 8)}, pd{0, nullptr};
            if (mdb_get(txn, dbi_pk, &pk, &pd) == 0) {
                chk2 += static_cast<const AcctPayload *>(pd.mv_data)->balance;
            }
            rc = mdb_cursor_get(cur, &k, &d, MDB_NEXT);
        }
    }
    double w2_ms = now_ms() - t0;
    mdb_cursor_close(cur);
    assert_chk("LMDB", "W2", chk2, kChkW2);

    // W3: 20x cursor scan over 50k rows (1,000,000 row visits)
    die_mdb(mdb_cursor_open(txn, dbi_pk, &cur), "cur pk");
    int64_t chk3 = 0;
    t0 = now_ms();
    for (int iter = 0; iter < 20; iter++) {
        MDB_val k{0, nullptr}, d{0, nullptr};
        int rc = mdb_cursor_get(cur, &k, &d, MDB_FIRST);
        while (rc == 0) {
            int64_t bal = static_cast<const AcctPayload *>(d.mv_data)->balance;
            if (bal >= 50000) chk3 += bal;
            rc = mdb_cursor_get(cur, &k, &d, MDB_NEXT);
        }
    }
    double w3_ms = now_ms() - t0;
    mdb_cursor_close(cur);
    mdb_txn_abort(txn);
    assert_chk("LMDB", "W3", chk3, kChkW3);

    // W4b (NOSYNC): 2,000 single-row write transactions
    t0 = now_ms();
    for (int64_t i = 0; i < 2000; i++) {
        uint8_t kbuf[8];
        encode_be64(kbuf, static_cast<uint64_t>(i));
        AcctPayload val{gen_code(i), (i * 17LL) % 100000LL, i & 3};
        die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "begin w4b ns");
        MDB_val k{sizeof(kbuf), kbuf}, d{sizeof(val), &val};
        die_mdb(mdb_put(txn, dbi_pk, &k, &d, 0), "put w4b ns");
        die_mdb(mdb_txn_commit(txn), "commit w4b ns");
    }
    double w4b_ns_ms = now_ms() - t0;
    mdb_env_close(env);

    // W4b (SYNC): 2,000 single-row durable fsync transactions
    TempDir dir_sync("oss_lmdb_sync");
    MDB_env *env_s = nullptr;
    die_mdb(mdb_env_create(&env_s), "create s");
    die_mdb(mdb_env_set_mapsize(env_s, 128ULL * 1024ULL * 1024ULL), "mapsize s");
    die_mdb(mdb_env_open(env_s, dir_sync.path().c_str(), 0, 0644), "open s");
    MDB_dbi dbi_s = 0;
    die_mdb(mdb_txn_begin(env_s, nullptr, 0, &txn), "beg s pre");
    die_mdb(mdb_dbi_open(txn, nullptr, 0, &dbi_s), "dbi s");
    for (int64_t i = 0; i < 2000; i++) {
        uint8_t kbuf[8];
        encode_be64(kbuf, static_cast<uint64_t>(i));
        AcctPayload val{gen_code(i), gen_bal(i), i & 3};
        MDB_val k{sizeof(kbuf), kbuf}, d{sizeof(val), &val};
        die_mdb(mdb_put(txn, dbi_s, &k, &d, 0), "pre s");
    }
    die_mdb(mdb_txn_commit(txn), "com s pre");

    t0 = now_ms();
    for (int64_t i = 0; i < 2000; i++) {
        uint8_t kbuf[8];
        encode_be64(kbuf, static_cast<uint64_t>(i));
        AcctPayload val{gen_code(i), (i * 17LL) % 100000LL, i & 3};
        die_mdb(mdb_txn_begin(env_s, nullptr, 0, &txn), "beg s");
        MDB_val k{sizeof(kbuf), kbuf}, d{sizeof(val), &val};
        die_mdb(mdb_put(txn, dbi_s, &k, &d, 0), "put s");
        die_mdb(mdb_txn_commit(txn), "com s");
    }
    double w4b_sync_ms = now_ms() - t0;
    mdb_env_close(env_s);

    std::printf(
        "%-26s | W1=%.2f | W2=%.2f | W3=%.2f | W4a=%.2f | W4b=%.2f\n",
        "LMDB 0.9.33 (NOSYNC)", w1_ms, w2_ms, w3_ms, w4a_ms, w4b_ns_ms);
    std::printf(
        "%-26s | W1=- | W2=- | W3=- | W4a=- | W4b=%.2f\n",
        "LMDB 0.9.33 (SYNC)", w4b_sync_ms);
}

void run_lmdb_graph() {
    TempDir dir("oss_lmdb_graph");
    MDB_env *env = nullptr;
    die_mdb(mdb_env_create(&env), "graph create");
    die_mdb(mdb_env_set_mapsize(env, 256ULL * 1024ULL * 1024ULL), "graph mapsize");
    die_mdb(mdb_env_set_maxdbs(env, 8), "graph maxdbs");
    die_mdb(mdb_env_open(env, dir.path().c_str(), MDB_NOSYNC | MDB_NOMETASYNC, 0644), "graph open");

    MDB_txn *txn = nullptr;
    MDB_dbi dbi_obj = 0, dbi_assoc = 0, dbi_cnt = 0;
    die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "graph ddl");
    die_mdb(mdb_dbi_open(txn, "obj", MDB_CREATE, &dbi_obj), "dbi obj");
    die_mdb(mdb_dbi_open(txn, "assoc", MDB_CREATE, &dbi_assoc), "dbi assoc");
    die_mdb(mdb_dbi_open(txn, "cnt", MDB_CREATE, &dbi_cnt), "dbi cnt");
    die_mdb(mdb_txn_commit(txn), "graph ddl com");

    double t0 = now_ms();
    die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "graph load");
    for (int64_t u = 0; u < kGraphNodes; u++) {
        uint8_t uk[8];
        encode_be64(uk, static_cast<uint64_t>(u));
        int64_t sc = gen_bal(u);
        MDB_val k{sizeof(uk), uk}, d{sizeof(sc), &sc};
        die_mdb(mdb_put(txn, dbi_obj, &k, &d, 0), "put obj");

        int64_t cnt = kGraphDeg;
        MDB_val cd{sizeof(cnt), &cnt};
        die_mdb(mdb_put(txn, dbi_cnt, &k, &cd, 0), "put cnt");

        for (int64_t deg = 0; deg < kGraphDeg; deg++) {
            int64_t v = (u + 1 + deg * 37LL) % kGraphNodes;
            int64_t ts = 1000000LL + u * 31LL + deg * 17LL;
            uint8_t ak[24];
            encode_be64(ak, static_cast<uint64_t>(u));
            encode_be64(ak + 8, ~static_cast<uint64_t>(ts));
            encode_be64(ak + 16, ~static_cast<uint64_t>(v));
            MDB_val amk{sizeof(ak), ak}, amd{sizeof(v), &v};
            die_mdb(mdb_put(txn, dbi_assoc, &amk, &amd, 0), "put assoc");
        }
    }
    die_mdb(mdb_txn_commit(txn), "graph load com");
    double load_ms = now_ms() - t0;

    die_mdb(mdb_txn_begin(env, nullptr, MDB_RDONLY, &txn), "graph rd");
    int64_t chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        uint8_t uk[8];
        encode_be64(uk, static_cast<uint64_t>((i * 2654435761LL) % kGraphNodes));
        MDB_val k{sizeof(uk), uk}, d{0, nullptr};
        if (mdb_get(txn, dbi_obj, &k, &d) == 0) chk1 += *static_cast<const int64_t *>(d.mv_data);
    }
    double t1_ms = now_ms() - t0;
    assert_chk("LMDB Graph", "T1", chk1, kChkT1);

    MDB_cursor *cur = nullptr;
    die_mdb(mdb_cursor_open(txn, dbi_assoc, &cur), "graph cur");
    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        uint8_t pfx[24];
        encode_be64(pfx, static_cast<uint64_t>((i * 7919LL) % kGraphNodes));
        std::memset(pfx + 8, 0, 16);
        MDB_val k{sizeof(pfx), pfx}, d{0, nullptr};
        int rc = mdb_cursor_get(cur, &k, &d, MDB_SET_RANGE);
        for (int got = 0; got < 10 && rc == 0 && k.mv_size == 24 && std::memcmp(k.mv_data, pfx, 8) == 0; got++) {
            chk2 += *static_cast<const int64_t *>(d.mv_data);
            rc = mdb_cursor_get(cur, &k, &d, MDB_NEXT);
        }
    }
    double t2_ms = now_ms() - t0;
    assert_chk("LMDB Graph", "T2", chk2, kChkT2);

    int64_t chk3 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        uint8_t uk[8];
        encode_be64(uk, static_cast<uint64_t>((i * 7919LL) % kGraphNodes));
        MDB_val k{sizeof(uk), uk}, d{0, nullptr};
        if (mdb_get(txn, dbi_cnt, &k, &d) == 0) chk3 += *static_cast<const int64_t *>(d.mv_data);
    }
    double t3_ms = now_ms() - t0;
    assert_chk("LMDB Graph", "T3", chk3, kChkT3);

    int64_t chk4 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 5000; i++) {
        uint8_t pfx[24];
        encode_be64(pfx, static_cast<uint64_t>((i * 313LL) % kGraphNodes));
        std::memset(pfx + 8, 0, 16);
        int64_t h1[5];
        int n1 = 0;
        MDB_val k{sizeof(pfx), pfx}, d{0, nullptr};
        int rc = mdb_cursor_get(cur, &k, &d, MDB_SET_RANGE);
        while (n1 < 5 && rc == 0 && k.mv_size == 24 && std::memcmp(k.mv_data, pfx, 8) == 0) {
            h1[n1++] = *static_cast<const int64_t *>(d.mv_data);
            rc = mdb_cursor_get(cur, &k, &d, MDB_NEXT);
        }
        for (int j = 0; j < n1; j++) {
            encode_be64(pfx, static_cast<uint64_t>(h1[j]));
            std::memset(pfx + 8, 0, 16);
            k = MDB_val{sizeof(pfx), pfx};
            rc = mdb_cursor_get(cur, &k, &d, MDB_SET_RANGE);
            for (int got = 0; got < 5 && rc == 0 && k.mv_size == 24 && std::memcmp(k.mv_data, pfx, 8) == 0; got++) {
                chk4 += *static_cast<const int64_t *>(d.mv_data);
                rc = mdb_cursor_get(cur, &k, &d, MDB_NEXT);
            }
        }
    }
    double t4_ms = now_ms() - t0;
    assert_chk("LMDB Graph", "T4", chk4, kChkT4);

    mdb_cursor_close(cur);
    mdb_txn_abort(txn);
    mdb_env_close(env);

    std::printf(
        "%-26s | T0=%.2f | T1=%.2f | T2=%.2f | T3=%.2f | T4=%.2f\n",
        "LMDB 0.9.33 Graph", load_ms, t1_ms, t2_ms, t3_ms, t4_ms);
}

#endif  // HAVE_LMDB

// ============================================================================
// 3. DuckDB v1.1.3 (:memory:)
// ============================================================================
#ifdef HAVE_DUCKDB

void die_duck(duckdb_state st, const char *ctx) {
    if (st != DuckDBSuccess) {
        std::fprintf(stderr, "duckdb error at %s\n", ctx);
        std::exit(1);
    }
}

void duck_exec(duckdb_connection conn, const char *sql) {
    duckdb_result res;
    if (duckdb_query(conn, sql, &res) != DuckDBSuccess) {
        std::fprintf(stderr, "duckdb query error (%s): %s\n", sql, duckdb_result_error(&res));
        duckdb_destroy_result(&res);
        std::exit(1);
    }
    duckdb_destroy_result(&res);
}

int64_t duck_sum_i64_col0(duckdb_result *res) {
    int64_t acc = 0;
    for (;;) {
        duckdb_data_chunk chunk = duckdb_fetch_chunk(*res);
        if (!chunk) break;
        idx_t nrows = duckdb_data_chunk_get_size(chunk);
        if (nrows > 0) {
            duckdb_vector vec = duckdb_data_chunk_get_vector(chunk, 0);
            const int64_t *data = static_cast<const int64_t *>(duckdb_vector_get_data(vec));
            for (idx_t r = 0; r < nrows; r++) acc += data[r];
        }
        duckdb_destroy_data_chunk(&chunk);
    }
    return acc;
}

void run_duckdb_accounts() {
    duckdb_database db = nullptr;
    duckdb_connection conn = nullptr;
    die_duck(duckdb_open(nullptr, &db), "open");
    die_duck(duckdb_connect(db, &conn), "connect");

    duck_exec(conn,
              "CREATE TABLE acct (id BIGINT PRIMARY KEY, code BIGINT NOT NULL, "
              "balance BIGINT NOT NULL, tier BIGINT NOT NULL);");

    // W4a: Bulk ingest 50k rows via Appender + secondary index
    double t0 = now_ms();
    duckdb_appender app = nullptr;
    die_duck(duckdb_appender_create(conn, nullptr, "acct", &app), "appender create");
    for (int64_t i = 0; i < kAccountsN; i++) {
        duckdb_append_int64(app, i);
        duckdb_append_int64(app, gen_code(i));
        duckdb_append_int64(app, gen_bal(i));
        duckdb_append_int64(app, i & 3);
        die_duck(duckdb_appender_end_row(app), "end row");
    }
    die_duck(duckdb_appender_close(app), "appender close");
    duckdb_appender_destroy(&app);
    duck_exec(conn, "CREATE INDEX idx_code ON acct(code);");
    double w4a_ms = now_ms() - t0;

    // W3: 20x vectorized columnar filtered aggregation (1,000,000 row visits)
    duckdb_prepared_statement aggq = nullptr;
    die_duck(duckdb_prepare(conn, "SELECT CAST(SUM(balance) AS BIGINT) FROM acct WHERE balance >= ?", &aggq),
             "prep agg");
    // Warmup 1 run
    {
        duckdb_result res;
        duckdb_bind_int64(aggq, 1, 50000);
        die_duck(duckdb_execute_prepared(aggq, &res), "exec agg warm");
        duckdb_destroy_result(&res);
    }
    int64_t chk3 = 0;
    t0 = now_ms();
    for (int iter = 0; iter < 20; iter++) {
        duckdb_result res;
        duckdb_bind_int64(aggq, 1, 50000);
        die_duck(duckdb_execute_prepared(aggq, &res), "exec agg");
        chk3 += duck_sum_i64_col0(&res);
        duckdb_destroy_result(&res);
    }
    double w3_ms = now_ms() - t0;
    assert_chk("DuckDB", "W3", chk3, kChkW3);

    // W1: 500k PK point lookups (prepared)
    duckdb_prepared_statement pkq = nullptr;
    die_duck(duckdb_prepare(conn, "SELECT balance FROM acct WHERE id = ?", &pkq), "prep pk");
    int64_t chk1 = 0;
    for (int64_t i = 0; i < 1000; i++) {
        duckdb_result res;
        duckdb_bind_int64(pkq, 1, (i * 2654435761LL) % kAccountsN);
        die_duck(duckdb_execute_prepared(pkq, &res), "exec pk warm");
        duckdb_destroy_result(&res);
    }
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        duckdb_result res;
        duckdb_bind_int64(pkq, 1, (i * 2654435761LL) % kAccountsN);
        die_duck(duckdb_execute_prepared(pkq, &res), "exec pk");
        chk1 += duck_sum_i64_col0(&res);
        duckdb_destroy_result(&res);
    }
    double w1_ms = now_ms() - t0;
    assert_chk("DuckDB", "W1", chk1, kChkW1);

    // W2: 50k secondary index lookups (prepared)
    duckdb_prepared_statement idxq = nullptr;
    die_duck(duckdb_prepare(conn, "SELECT balance FROM acct WHERE code = ?", &idxq), "prep idx");
    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        duckdb_result res;
        duckdb_bind_int64(idxq, 1, (i * 12345LL) % kAccountsN);
        die_duck(duckdb_execute_prepared(idxq, &res), "exec idx");
        chk2 += duck_sum_i64_col0(&res);
        duckdb_destroy_result(&res);
    }
    double w2_ms = now_ms() - t0;
    assert_chk("DuckDB", "W2", chk2, kChkW2);

    // W4b: 2,000 single-row write transactions
    duckdb_prepared_statement updq = nullptr;
    die_duck(duckdb_prepare(conn, "UPDATE acct SET balance = ? WHERE id = ?", &updq), "prep upd");
    t0 = now_ms();
    for (int64_t i = 0; i < 2000; i++) {
        duckdb_result res;
        duckdb_bind_int64(updq, 1, (i * 17LL) % 100000LL);
        duckdb_bind_int64(updq, 2, i);
        die_duck(duckdb_execute_prepared(updq, &res), "exec upd");
        duckdb_destroy_result(&res);
    }
    double w4b_ms = now_ms() - t0;

    std::printf(
        "%-26s | W1=%.2f | W2=%.2f | W3=%.2f | W4a=%.2f | W4b=%.2f\n",
        "DuckDB 1.1.3 (:memory:)", w1_ms, w2_ms, w3_ms, w4a_ms, w4b_ms);

    duckdb_destroy_prepare(&aggq);
    duckdb_destroy_prepare(&pkq);
    duckdb_destroy_prepare(&idxq);
    duckdb_destroy_prepare(&updq);
    duckdb_disconnect(&conn);
    duckdb_close(&db);
}

void run_duckdb_graph() {
    duckdb_database db = nullptr;
    duckdb_connection conn = nullptr;
    die_duck(duckdb_open(nullptr, &db), "graph open");
    die_duck(duckdb_connect(db, &conn), "graph conn");

    duck_exec(conn,
              "CREATE TABLE graph_objects (id BIGINT PRIMARY KEY, otype BIGINT NOT NULL, "
              "version BIGINT NOT NULL, score BIGINT NOT NULL);"
              "CREATE TABLE graph_edges (id1 BIGINT NOT NULL, atype BIGINT NOT NULL, "
              "id2 BIGINT NOT NULL, time BIGINT NOT NULL);");

    double t0 = now_ms();
    duckdb_appender app_o = nullptr, app_a = nullptr;
    die_duck(duckdb_appender_create(conn, nullptr, "graph_objects", &app_o), "app o");
    die_duck(duckdb_appender_create(conn, nullptr, "graph_edges", &app_a), "app a");
    for (int64_t u = 0; u < kGraphNodes; u++) {
        duckdb_append_int64(app_o, u);
        duckdb_append_int64(app_o, 1);
        duckdb_append_int64(app_o, 1);
        duckdb_append_int64(app_o, gen_bal(u));
        die_duck(duckdb_appender_end_row(app_o), "end o");
        for (int64_t deg = 0; deg < kGraphDeg; deg++) {
            int64_t v = (u + 1 + deg * 37LL) % kGraphNodes;
            int64_t ts = 1000000LL + u * 31LL + deg * 17LL;
            duckdb_append_int64(app_a, u);
            duckdb_append_int64(app_a, 1);
            duckdb_append_int64(app_a, v);
            duckdb_append_int64(app_a, ts);
            die_duck(duckdb_appender_end_row(app_a), "end a");
        }
    }
    die_duck(duckdb_appender_close(app_o), "close o");
    die_duck(duckdb_appender_close(app_a), "close a");
    duckdb_appender_destroy(&app_o);
    duckdb_appender_destroy(&app_a);
    duck_exec(conn, "CREATE INDEX idx_graph_id1 ON graph_edges (id1);");
    double load_ms = now_ms() - t0;

    duckdb_prepared_statement qobj = nullptr, qrng = nullptr, qcnt = nullptr, qfof = nullptr;
    die_duck(duckdb_prepare(conn, "SELECT score FROM graph_objects WHERE id = ?", &qobj), "qobj");
    die_duck(duckdb_prepare(
                 conn,
                 "SELECT id2 FROM graph_edges WHERE id1 = ? AND atype = 1 ORDER BY time DESC, id2 DESC LIMIT 10",
                 &qrng),
             "qrng");
    die_duck(duckdb_prepare(conn, "SELECT CAST(COUNT(*) AS BIGINT) FROM graph_edges WHERE id1 = ? AND atype = 1",
                            &qcnt),
             "qcnt");
    die_duck(duckdb_prepare(
                 conn,
                 "SELECT id2 FROM graph_edges WHERE id1 = ? AND atype = 1 ORDER BY time DESC, id2 DESC LIMIT 5",
                 &qfof),
             "qfof");

    int64_t chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        duckdb_result res;
        duckdb_bind_int64(qobj, 1, (i * 2654435761LL) % kGraphNodes);
        die_duck(duckdb_execute_prepared(qobj, &res), "t1");
        chk1 += duck_sum_i64_col0(&res);
        duckdb_destroy_result(&res);
    }
    double t1_ms = now_ms() - t0;
    assert_chk("DuckDB Graph", "T1", chk1, kChkT1);

    int64_t chk2 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 50000; i++) {
        duckdb_result res;
        duckdb_bind_int64(qrng, 1, (i * 7919LL) % kGraphNodes);
        die_duck(duckdb_execute_prepared(qrng, &res), "t2");
        chk2 += duck_sum_i64_col0(&res);
        duckdb_destroy_result(&res);
    }
    double t2_ms = now_ms() - t0;
    assert_chk("DuckDB Graph", "T2", chk2, kChkT2);

    int64_t chk3 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        duckdb_result res;
        duckdb_bind_int64(qcnt, 1, (i * 7919LL) % kGraphNodes);
        die_duck(duckdb_execute_prepared(qcnt, &res), "t3");
        chk3 += duck_sum_i64_col0(&res);
        duckdb_destroy_result(&res);
    }
    double t3_ms = now_ms() - t0;
    assert_chk("DuckDB Graph", "T3", chk3, kChkT3);

    int64_t chk4 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 5000; i++) {
        int64_t root = (i * 313LL) % kGraphNodes;
        int64_t h1[5];
        int n1 = 0;
        {
            duckdb_result res;
            duckdb_bind_int64(qfof, 1, root);
            die_duck(duckdb_execute_prepared(qfof, &res), "t4 h1");
            for (;;) {
                duckdb_data_chunk chunk = duckdb_fetch_chunk(res);
                if (!chunk) break;
                idx_t nr = duckdb_data_chunk_get_size(chunk);
                const int64_t *data =
                    static_cast<const int64_t *>(duckdb_vector_get_data(duckdb_data_chunk_get_vector(chunk, 0)));
                for (idx_t r = 0; r < nr && n1 < 5; r++) h1[n1++] = data[r];
                duckdb_destroy_data_chunk(&chunk);
            }
            duckdb_destroy_result(&res);
        }
        for (int j = 0; j < n1; j++) {
            duckdb_result res;
            duckdb_bind_int64(qfof, 1, h1[j]);
            die_duck(duckdb_execute_prepared(qfof, &res), "t4 h2");
            chk4 += duck_sum_i64_col0(&res);
            duckdb_destroy_result(&res);
        }
    }
    double t4_ms = now_ms() - t0;
    assert_chk("DuckDB Graph", "T4", chk4, kChkT4);

    std::printf(
        "%-26s | T0=%.2f | T1=%.2f | T2=%.2f | T3=%.2f | T4=%.2f\n",
        "DuckDB 1.1.3 Graph", load_ms, t1_ms, t2_ms, t3_ms, t4_ms);

    duckdb_destroy_prepare(&qobj);
    duckdb_destroy_prepare(&qrng);
    duckdb_destroy_prepare(&qcnt);
    duckdb_destroy_prepare(&qfof);
    duckdb_disconnect(&conn);
    duckdb_close(&db);
}

#endif  // HAVE_DUCKDB

// ============================================================================
// 4. RocksDB v9.7.3
// ============================================================================
#ifdef HAVE_ROCKSDB

void die_rocks(const rocksdb::Status &s, const char *ctx) {
    if (!s.ok()) {
        std::fprintf(stderr, "rocksdb error at %s: %s\n", ctx, s.ToString().c_str());
        std::exit(1);
    }
}

rocksdb::Options make_rocks_options() {
    rocksdb::Options opts;
    opts.create_if_missing = true;
    opts.compression = rocksdb::kNoCompression;
    rocksdb::BlockBasedTableOptions t_opts;
    t_opts.block_cache = rocksdb::NewLRUCache(64ULL * 1024ULL * 1024ULL);
    t_opts.filter_policy.reset(rocksdb::NewBloomFilterPolicy(10, false));
    opts.table_factory.reset(rocksdb::NewBlockBasedTableFactory(t_opts));
    return opts;
}

void run_rocksdb_accounts() {
    TempDir dir("oss_rocks_acct");
    rocksdb::Options opts = make_rocks_options();
    rocksdb::DB *db = nullptr;
    die_rocks(rocksdb::DB::Open(opts, dir.path(), &db), "open");

    // W4a: Bulk insert 50k rows + secondary index via WriteBatch
    double t0 = now_ms();
    {
        rocksdb::WriteBatch batch;
        for (int64_t i = 0; i < kAccountsN; i++) {
            uint8_t pk[9];
            pk[0] = 'P';
            encode_be64(pk + 1, static_cast<uint64_t>(i));
            AcctPayload val{gen_code(i), gen_bal(i), i & 3};
            batch.Put(rocksdb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)),
                      rocksdb::Slice(reinterpret_cast<const char *>(&val), sizeof(val)));

            uint8_t ik[17];
            ik[0] = 'I';
            encode_be64(ik + 1, static_cast<uint64_t>(val.code));
            encode_be64(ik + 9, static_cast<uint64_t>(i));
            batch.Put(rocksdb::Slice(reinterpret_cast<const char *>(ik), sizeof(ik)), rocksdb::Slice());
        }
        rocksdb::WriteOptions wo;
        wo.sync = false;
        die_rocks(db->Write(wo, &batch), "w4a write");
    }
    double w4a_ms = now_ms() - t0;

    rocksdb::ReadOptions ro;
    std::string val_buf;
    // W1: 500k PK lookups
    int64_t chk1 = 0;
    for (int64_t i = 0; i < 10000; i++) {
        uint8_t pk[9];
        pk[0] = 'P';
        encode_be64(pk + 1, static_cast<uint64_t>((i * 2654435761LL) % kAccountsN));
        if (db->Get(ro, rocksdb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)), &val_buf).ok()) {
            chk1 += reinterpret_cast<const AcctPayload *>(val_buf.data())->balance;
        }
    }
    chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        uint8_t pk[9];
        pk[0] = 'P';
        encode_be64(pk + 1, static_cast<uint64_t>((i * 2654435761LL) % kAccountsN));
        if (db->Get(ro, rocksdb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)), &val_buf).ok()) {
            chk1 += reinterpret_cast<const AcctPayload *>(val_buf.data())->balance;
        }
    }
    double w1_ms = now_ms() - t0;
    assert_chk("RocksDB", "W1", chk1, kChkW1);

    // W2: 50k secondary index lookups
    int64_t chk2 = 0;
    {
        rocksdb::Iterator *it = db->NewIterator(ro);
        t0 = now_ms();
        for (int64_t i = 0; i < 50000; i++) {
            uint8_t pfx[9];
            pfx[0] = 'I';
            encode_be64(pfx + 1, static_cast<uint64_t>((i * 12345LL) % kAccountsN));
            rocksdb::Slice ps(reinterpret_cast<const char *>(pfx), sizeof(pfx));
            for (it->Seek(ps); it->Valid() && it->key().starts_with(ps); it->Next()) {
                uint8_t pk[9];
                pk[0] = 'P';
                std::memcpy(pk + 1, it->key().data() + 9, 8);
                if (db->Get(ro, rocksdb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)), &val_buf).ok()) {
                    chk2 += reinterpret_cast<const AcctPayload *>(val_buf.data())->balance;
                }
            }
        }
        delete it;
    }
    double w2_ms = now_ms() - t0;
    assert_chk("RocksDB", "W2", chk2, kChkW2);

    // W3: 20x full scan over PK prefix (1,000,000 row visits)
    int64_t chk3 = 0;
    {
        rocksdb::Iterator *it = db->NewIterator(ro);
        t0 = now_ms();
        for (int iter = 0; iter < 20; iter++) {
            for (it->Seek("P"); it->Valid() && !it->key().empty() && it->key()[0] == 'P'; it->Next()) {
                int64_t bal = reinterpret_cast<const AcctPayload *>(it->value().data())->balance;
                if (bal >= 50000) chk3 += bal;
            }
        }
        delete it;
    }
    double w3_ms = now_ms() - t0;
    assert_chk("RocksDB", "W3", chk3, kChkW3);

    // W4b (sync=false): 2,000 single-row writes
    {
        rocksdb::WriteOptions wo;
        wo.sync = false;
        t0 = now_ms();
        for (int64_t i = 0; i < 2000; i++) {
            uint8_t pk[9];
            pk[0] = 'P';
            encode_be64(pk + 1, static_cast<uint64_t>(i));
            AcctPayload val{gen_code(i), (i * 17LL) % 100000LL, i & 3};
            die_rocks(db->Put(wo, rocksdb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)),
                              rocksdb::Slice(reinterpret_cast<const char *>(&val), sizeof(val))),
                      "w4b nosync");
        }
    }
    double w4b_nosync_ms = now_ms() - t0;

    // W4b (sync=true): 2,000 single-row WAL-fsynced writes
    {
        rocksdb::WriteOptions wo;
        wo.sync = true;
        t0 = now_ms();
        for (int64_t i = 0; i < 2000; i++) {
            uint8_t pk[9];
            pk[0] = 'P';
            encode_be64(pk + 1, static_cast<uint64_t>(i));
            AcctPayload val{gen_code(i), (i * 17LL) % 100000LL, i & 3};
            die_rocks(db->Put(wo, rocksdb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)),
                              rocksdb::Slice(reinterpret_cast<const char *>(&val), sizeof(val))),
                      "w4b sync");
        }
    }
    double w4b_sync_ms = now_ms() - t0;

    delete db;

    std::printf(
        "%-26s | W1=%.2f | W2=%.2f | W3=%.2f | W4a=%.2f | W4b=%.2f\n",
        "RocksDB 9.7.3 (sync=off)", w1_ms, w2_ms, w3_ms, w4a_ms, w4b_nosync_ms);
    std::printf(
        "%-26s | W1=- | W2=- | W3=- | W4a=- | W4b=%.2f\n",
        "RocksDB 9.7.3 (sync=on)", w4b_sync_ms);
}

void run_rocksdb_graph() {
    TempDir dir("oss_rocks_graph");
    rocksdb::Options opts = make_rocks_options();
    rocksdb::DB *db = nullptr;
    die_rocks(rocksdb::DB::Open(opts, dir.path(), &db), "graph open");

    double t0 = now_ms();
    {
        rocksdb::WriteBatch batch;
        for (int64_t u = 0; u < kGraphNodes; u++) {
            uint8_t ok[9];
            ok[0] = 'O';
            encode_be64(ok + 1, static_cast<uint64_t>(u));
            int64_t sc = gen_bal(u);
            batch.Put(rocksdb::Slice(reinterpret_cast<const char *>(ok), sizeof(ok)),
                      rocksdb::Slice(reinterpret_cast<const char *>(&sc), sizeof(sc)));

            uint8_t ck[9];
            ck[0] = 'C';
            encode_be64(ck + 1, static_cast<uint64_t>(u));
            int64_t cnt = kGraphDeg;
            batch.Put(rocksdb::Slice(reinterpret_cast<const char *>(ck), sizeof(ck)),
                      rocksdb::Slice(reinterpret_cast<const char *>(&cnt), sizeof(cnt)));

            for (int64_t deg = 0; deg < kGraphDeg; deg++) {
                int64_t v = (u + 1 + deg * 37LL) % kGraphNodes;
                int64_t ts = 1000000LL + u * 31LL + deg * 17LL;
                uint8_t ak[25];
                ak[0] = 'A';
                encode_be64(ak + 1, static_cast<uint64_t>(u));
                encode_be64(ak + 9, ~static_cast<uint64_t>(ts));
                encode_be64(ak + 17, ~static_cast<uint64_t>(v));
                batch.Put(rocksdb::Slice(reinterpret_cast<const char *>(ak), sizeof(ak)),
                          rocksdb::Slice(reinterpret_cast<const char *>(&v), sizeof(v)));
            }
        }
        rocksdb::WriteOptions wo;
        wo.sync = false;
        die_rocks(db->Write(wo, &batch), "graph load");
    }
    double load_ms = now_ms() - t0;

    rocksdb::ReadOptions ro;
    std::string val_buf;
    int64_t chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        uint8_t ok[9];
        ok[0] = 'O';
        encode_be64(ok + 1, static_cast<uint64_t>((i * 2654435761LL) % kGraphNodes));
        if (db->Get(ro, rocksdb::Slice(reinterpret_cast<const char *>(ok), sizeof(ok)), &val_buf).ok()) {
            chk1 += *reinterpret_cast<const int64_t *>(val_buf.data());
        }
    }
    double t1_ms = now_ms() - t0;
    assert_chk("RocksDB Graph", "T1", chk1, kChkT1);

    int64_t chk2 = 0;
    {
        rocksdb::Iterator *it = db->NewIterator(ro);
        t0 = now_ms();
        for (int64_t i = 0; i < 50000; i++) {
            uint8_t pfx[9];
            pfx[0] = 'A';
            encode_be64(pfx + 1, static_cast<uint64_t>((i * 7919LL) % kGraphNodes));
            rocksdb::Slice ps(reinterpret_cast<const char *>(pfx), sizeof(pfx));
            int got = 0;
            for (it->Seek(ps); got < 10 && it->Valid() && it->key().starts_with(ps); it->Next(), got++) {
                chk2 += *reinterpret_cast<const int64_t *>(it->value().data());
            }
        }
        delete it;
    }
    double t2_ms = now_ms() - t0;
    assert_chk("RocksDB Graph", "T2", chk2, kChkT2);

    int64_t chk3 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 200000; i++) {
        uint8_t ck[9];
        ck[0] = 'C';
        encode_be64(ck + 1, static_cast<uint64_t>((i * 7919LL) % kGraphNodes));
        if (db->Get(ro, rocksdb::Slice(reinterpret_cast<const char *>(ck), sizeof(ck)), &val_buf).ok()) {
            chk3 += *reinterpret_cast<const int64_t *>(val_buf.data());
        }
    }
    double t3_ms = now_ms() - t0;
    assert_chk("RocksDB Graph", "T3", chk3, kChkT3);

    int64_t chk4 = 0;
    {
        rocksdb::Iterator *it = db->NewIterator(ro);
        t0 = now_ms();
        for (int64_t i = 0; i < 5000; i++) {
            uint8_t pfx[9];
            pfx[0] = 'A';
            encode_be64(pfx + 1, static_cast<uint64_t>((i * 313LL) % kGraphNodes));
            rocksdb::Slice ps(reinterpret_cast<const char *>(pfx), sizeof(pfx));
            int64_t h1[5];
            int n1 = 0;
            for (it->Seek(ps); n1 < 5 && it->Valid() && it->key().starts_with(ps); it->Next()) {
                h1[n1++] = *reinterpret_cast<const int64_t *>(it->value().data());
            }
            for (int j = 0; j < n1; j++) {
                encode_be64(pfx + 1, static_cast<uint64_t>(h1[j]));
                rocksdb::Slice ps2(reinterpret_cast<const char *>(pfx), sizeof(pfx));
                int got = 0;
                for (it->Seek(ps2); got < 5 && it->Valid() && it->key().starts_with(ps2); it->Next(), got++) {
                    chk4 += *reinterpret_cast<const int64_t *>(it->value().data());
                }
            }
        }
        delete it;
    }
    double t4_ms = now_ms() - t0;
    assert_chk("RocksDB Graph", "T4", chk4, kChkT4);

    delete db;

    std::printf(
        "%-26s | T0=%.2f | T1=%.2f | T2=%.2f | T3=%.2f | T4=%.2f\n",
        "RocksDB 9.7.3 Graph", load_ms, t1_ms, t2_ms, t3_ms, t4_ms);
}

#endif  // HAVE_ROCKSDB

// ============================================================================
// 5. LevelDB 1.23
// ============================================================================
#ifdef HAVE_LEVELDB

void die_ldb(const leveldb::Status &s, const char *ctx) {
    if (!s.ok()) {
        std::fprintf(stderr, "leveldb error at %s: %s\n", ctx, s.ToString().c_str());
        std::exit(1);
    }
}

void run_leveldb_accounts() {
    TempDir dir("oss_leveldb_acct");
    leveldb::Options opts;
    opts.create_if_missing = true;
    opts.compression = leveldb::kNoCompression;
    opts.block_cache = leveldb::NewLRUCache(64ULL * 1024ULL * 1024ULL);
    opts.filter_policy = leveldb::NewBloomFilterPolicy(10);

    leveldb::DB *db = nullptr;
    die_ldb(leveldb::DB::Open(opts, dir.path(), &db), "open");

    // W4a: Bulk insert 50k rows + secondary index
    double t0 = now_ms();
    {
        leveldb::WriteBatch batch;
        for (int64_t i = 0; i < kAccountsN; i++) {
            uint8_t pk[9];
            pk[0] = 'P';
            encode_be64(pk + 1, static_cast<uint64_t>(i));
            AcctPayload val{gen_code(i), gen_bal(i), i & 3};
            batch.Put(leveldb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)),
                      leveldb::Slice(reinterpret_cast<const char *>(&val), sizeof(val)));

            uint8_t ik[17];
            ik[0] = 'I';
            encode_be64(ik + 1, static_cast<uint64_t>(val.code));
            encode_be64(ik + 9, static_cast<uint64_t>(i));
            batch.Put(leveldb::Slice(reinterpret_cast<const char *>(ik), sizeof(ik)), leveldb::Slice());
        }
        leveldb::WriteOptions wo;
        wo.sync = false;
        die_ldb(db->Write(wo, &batch), "w4a write");
    }
    double w4a_ms = now_ms() - t0;

    leveldb::ReadOptions ro;
    std::string val_buf;
    int64_t chk1 = 0;
    for (int64_t i = 0; i < 10000; i++) {
        uint8_t pk[9];
        pk[0] = 'P';
        encode_be64(pk + 1, static_cast<uint64_t>((i * 2654435761LL) % kAccountsN));
        if (db->Get(ro, leveldb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)), &val_buf).ok()) {
            chk1 += reinterpret_cast<const AcctPayload *>(val_buf.data())->balance;
        }
    }
    chk1 = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        uint8_t pk[9];
        pk[0] = 'P';
        encode_be64(pk + 1, static_cast<uint64_t>((i * 2654435761LL) % kAccountsN));
        if (db->Get(ro, leveldb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)), &val_buf).ok()) {
            chk1 += reinterpret_cast<const AcctPayload *>(val_buf.data())->balance;
        }
    }
    double w1_ms = now_ms() - t0;
    assert_chk("LevelDB", "W1", chk1, kChkW1);

    int64_t chk2 = 0;
    {
        leveldb::Iterator *it = db->NewIterator(ro);
        t0 = now_ms();
        for (int64_t i = 0; i < 50000; i++) {
            uint8_t pfx[9];
            pfx[0] = 'I';
            encode_be64(pfx + 1, static_cast<uint64_t>((i * 12345LL) % kAccountsN));
            leveldb::Slice ps(reinterpret_cast<const char *>(pfx), sizeof(pfx));
            for (it->Seek(ps); it->Valid() && it->key().starts_with(ps); it->Next()) {
                uint8_t pk[9];
                pk[0] = 'P';
                std::memcpy(pk + 1, it->key().data() + 9, 8);
                if (db->Get(ro, leveldb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)), &val_buf).ok()) {
                    chk2 += reinterpret_cast<const AcctPayload *>(val_buf.data())->balance;
                }
            }
        }
        delete it;
    }
    double w2_ms = now_ms() - t0;
    assert_chk("LevelDB", "W2", chk2, kChkW2);

    int64_t chk3 = 0;
    {
        leveldb::Iterator *it = db->NewIterator(ro);
        t0 = now_ms();
        for (int iter = 0; iter < 20; iter++) {
            for (it->Seek("P"); it->Valid() && !it->key().empty() && it->key()[0] == 'P'; it->Next()) {
                int64_t bal = reinterpret_cast<const AcctPayload *>(it->value().data())->balance;
                if (bal >= 50000) chk3 += bal;
            }
        }
        delete it;
    }
    double w3_ms = now_ms() - t0;
    assert_chk("LevelDB", "W3", chk3, kChkW3);

    {
        leveldb::WriteOptions wo;
        wo.sync = false;
        t0 = now_ms();
        for (int64_t i = 0; i < 2000; i++) {
            uint8_t pk[9];
            pk[0] = 'P';
            encode_be64(pk + 1, static_cast<uint64_t>(i));
            AcctPayload val{gen_code(i), (i * 17LL) % 100000LL, i & 3};
            die_ldb(db->Put(wo, leveldb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)),
                            leveldb::Slice(reinterpret_cast<const char *>(&val), sizeof(val))),
                    "w4b nosync");
        }
    }
    double w4b_nosync_ms = now_ms() - t0;

    {
        leveldb::WriteOptions wo;
        wo.sync = true;
        t0 = now_ms();
        for (int64_t i = 0; i < 2000; i++) {
            uint8_t pk[9];
            pk[0] = 'P';
            encode_be64(pk + 1, static_cast<uint64_t>(i));
            AcctPayload val{gen_code(i), (i * 17LL) % 100000LL, i & 3};
            die_ldb(db->Put(wo, leveldb::Slice(reinterpret_cast<const char *>(pk), sizeof(pk)),
                            leveldb::Slice(reinterpret_cast<const char *>(&val), sizeof(val))),
                    "w4b sync");
        }
    }
    double w4b_sync_ms = now_ms() - t0;

    delete db;
    delete opts.block_cache;
    delete opts.filter_policy;

    std::printf(
        "%-26s | W1=%.2f | W2=%.2f | W3=%.2f | W4a=%.2f | W4b=%.2f\n",
        "LevelDB 1.23 (sync=off)", w1_ms, w2_ms, w3_ms, w4a_ms, w4b_nosync_ms);
    std::printf(
        "%-26s | W1=- | W2=- | W3=- | W4a=- | W4b=%.2f\n",
        "LevelDB 1.23 (sync=on)", w4b_sync_ms);
}

#endif  // HAVE_LEVELDB

// ============================================================================
// 6. Valkey / Redis OSS 8.0.1 (loopback TCP, pipelined and single-RTT)
// ============================================================================
#ifdef HAVE_VALKEY

uint16_t pick_free_port() {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) {
        std::perror("socket");
        std::exit(1);
    }
    int one = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
    struct sockaddr_in addr {};
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = 0;
    if (bind(fd, reinterpret_cast<struct sockaddr *>(&addr), sizeof(addr)) != 0) {
        std::perror("bind");
        close(fd);
        std::exit(1);
    }
    socklen_t len = sizeof(addr);
    if (getsockname(fd, reinterpret_cast<struct sockaddr *>(&addr), &len) != 0) {
        std::perror("getsockname");
        close(fd);
        std::exit(1);
    }
    uint16_t port = ntohs(addr.sin_port);
    close(fd);
    return port;
}

class RespClient {
public:
    explicit RespClient(uint16_t port) : fd_(-1), rpos_(0), rlen_(0) {
        fd_ = socket(AF_INET, SOCK_STREAM, 0);
        if (fd_ < 0) {
            std::perror("socket");
            std::exit(1);
        }
        int one = 1;
        setsockopt(fd_, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
        struct sockaddr_in addr {};
        addr.sin_family = AF_INET;
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        addr.sin_port = htons(port);
        if (connect(fd_, reinterpret_cast<struct sockaddr *>(&addr), sizeof(addr)) != 0) {
            close(fd_);
            fd_ = -1;
        }
    }
    ~RespClient() {
        if (fd_ >= 0) close(fd_);
    }
    bool ok() const { return fd_ >= 0; }

    void send_all(const char *buf, size_t len) {
        size_t off = 0;
        while (off < len) {
            ssize_t n = send(fd_, buf + off, len - off, 0);
            if (n <= 0) {
                if (n < 0 && errno == EINTR) continue;
                std::fprintf(stderr, "valkey send failed\n");
                std::exit(1);
            }
            off += static_cast<size_t>(n);
        }
    }

    char read_byte() {
        if (rpos_ == rlen_) {
            for (;;) {
                ssize_t n = recv(fd_, rbuf_, sizeof(rbuf_), 0);
                if (n <= 0) {
                    if (n < 0 && errno == EINTR) continue;
                    std::fprintf(stderr, "valkey recv failed\n");
                    std::exit(1);
                }
                rpos_ = 0;
                rlen_ = static_cast<size_t>(n);
                break;
            }
        }
        return rbuf_[rpos_++];
    }

    void read_line(std::string &out) {
        out.clear();
        for (;;) {
            char c = read_byte();
            if (c == '\r') {
                (void)read_byte();  // '\n'
                return;
            }
            out.push_back(c);
        }
    }

    void read_exact(char *dst, size_t n) {
        size_t off = 0;
        while (off < n) {
            if (rpos_ < rlen_) {
                size_t avail = rlen_ - rpos_;
                size_t take = avail < (n - off) ? avail : (n - off);
                std::memcpy(dst + off, rbuf_ + rpos_, take);
                rpos_ += take;
                off += take;
            } else {
                ssize_t r = recv(fd_, rbuf_, sizeof(rbuf_), 0);
                if (r <= 0) {
                    if (r < 0 && errno == EINTR) continue;
                    std::fprintf(stderr, "valkey recv exact failed\n");
                    std::exit(1);
                }
                rpos_ = 0;
                rlen_ = static_cast<size_t>(r);
            }
        }
    }

    void expect_simple_or_int() {
        std::string line;
        read_line(line);
        if (line.empty() || (line[0] != '+' && line[0] != ':')) {
            std::fprintf(stderr, "valkey unexpected reply: %s\n", line.c_str());
            std::exit(1);
        }
    }

    int64_t read_int_reply() {
        std::string line;
        read_line(line);
        if (line.empty() || line[0] != ':') {
            std::fprintf(stderr, "valkey expected int reply, got: %s\n", line.c_str());
            std::exit(1);
        }
        return std::strtoll(line.c_str() + 1, nullptr, 10);
    }

    int64_t read_bulk_i64() {
        std::string line;
        read_line(line);
        if (line.empty() || line[0] != '$') {
            std::fprintf(stderr, "valkey expected bulk reply, got: %s\n", line.c_str());
            std::exit(1);
        }
        int64_t len = std::strtoll(line.c_str() + 1, nullptr, 10);
        if (len < 0) return 0;
        char tmp[64];
        size_t ulen = static_cast<size_t>(len);
        if (ulen >= sizeof(tmp)) {
            std::fprintf(stderr, "valkey bulk too large: %" PRId64 "\n", len);
            std::exit(1);
        }
        read_exact(tmp, ulen);
        tmp[ulen] = '\0';
        char crlf[2];
        read_exact(crlf, 2);
        return std::strtoll(tmp, nullptr, 10);
    }

    void read_array_i64(std::vector<int64_t> &out) {
        out.clear();
        std::string line;
        read_line(line);
        if (line.empty() || line[0] != '*') {
            std::fprintf(stderr, "valkey expected array reply, got: %s\n", line.c_str());
            std::exit(1);
        }
        int64_t cnt = std::strtoll(line.c_str() + 1, nullptr, 10);
        for (int64_t i = 0; i < cnt; i++) {
            out.push_back(read_bulk_i64());
        }
    }

private:
    int fd_;
    char rbuf_[65536];
    size_t rpos_;
    size_t rlen_;
};

class ValkeyServer {
public:
    ValkeyServer() : port_(pick_free_port()), pid_(-1) {
        const char *bin = std::getenv("VALKEY_SERVER_BIN");
        if (!bin || !bin[0]) bin = "valkey-server";
        std::string port_s = std::to_string(port_);
        pid_ = fork();
        if (pid_ < 0) {
            std::perror("fork");
            std::exit(1);
        }
        if (pid_ == 0) {
            int devnull = open("/dev/null", O_RDWR);
            if (devnull >= 0) {
                dup2(devnull, STDOUT_FILENO);
                dup2(devnull, STDERR_FILENO);
                close(devnull);
            }
            execlp(bin, bin, "--port", port_s.c_str(), "--bind", "127.0.0.1", "--save", "", "--appendonly", "no",
                   "--protected-mode", "no", "--loglevel", "warning", static_cast<char *>(nullptr));
            _exit(127);
        }
        // Wait until server accepts PING -> +PONG.
        for (int attempt = 0; attempt < 200; attempt++) {
            usleep(25000);
            RespClient cli(port_);
            if (cli.ok()) {
                const char *ping = "*1\r\n$4\r\nPING\r\n";
                cli.send_all(ping, std::strlen(ping));
                std::string line;
                cli.read_line(line);
                if (line == "+PONG") return;
            }
        }
        stop();
        std::fprintf(stderr, "valkey-server failed to start on port %u\n", port_);
        std::exit(1);
    }

    ~ValkeyServer() { stop(); }

    uint16_t port() const { return port_; }

    void stop() {
        if (pid_ > 0) {
            kill(pid_, SIGTERM);
            int status = 0;
            for (int i = 0; i < 40; i++) {
                if (waitpid(pid_, &status, WNOHANG) == pid_) {
                    pid_ = -1;
                    return;
                }
                usleep(50000);
            }
            kill(pid_, SIGKILL);
            waitpid(pid_, &status, 0);
            pid_ = -1;
        }
    }

private:
    uint16_t port_;
    pid_t pid_;
};

inline void append_resp_arg(std::string &buf, const char *s, size_t len) {
    char hdr[32];
    int n = std::snprintf(hdr, sizeof(hdr), "$%zu\r\n", len);
    buf.append(hdr, static_cast<size_t>(n));
    buf.append(s, len);
    buf.append("\r\n", 2);
}

inline void append_resp_i64(std::string &buf, int64_t v) {
    char num[32];
    int n = std::snprintf(num, sizeof(num), "%" PRId64, v);
    append_resp_arg(buf, num, static_cast<size_t>(n));
}

void run_valkey_suite() {
    ValkeyServer srv;
    RespClient cli(srv.port());
    if (!cli.ok()) {
        std::fprintf(stderr, "valkey connect failed\n");
        std::exit(1);
    }

    // ---- Accounts W4a (50k pipelined SET), W1 (pipelined & single-RTT), W4b (pipelined & single-RTT) ----
    std::string pbuf;
    pbuf.reserve(1 << 20);
    constexpr int64_t kPipe = 500;

    double t0 = now_ms();
    for (int64_t base = 0; base < kAccountsN; base += kPipe) {
        int64_t end = (base + kPipe < kAccountsN) ? (base + kPipe) : kAccountsN;
        pbuf.clear();
        for (int64_t i = base; i < end; i++) {
            char key[32];
            int klen = std::snprintf(key, sizeof(key), "a:%" PRId64, i);
            pbuf.append("*3\r\n$3\r\nSET\r\n");
            append_resp_arg(pbuf, key, static_cast<size_t>(klen));
            append_resp_i64(pbuf, gen_bal(i));
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (int64_t i = base; i < end; i++) cli.expect_simple_or_int();
    }
    double w4a_ms = now_ms() - t0;

    // W1 pipelined (500k GET in batches of 500)
    int64_t chk1_pipe = 0;
    t0 = now_ms();
    for (int64_t base = 0; base < 500000; base += kPipe) {
        int64_t end = (base + kPipe < 500000) ? (base + kPipe) : 500000;
        pbuf.clear();
        for (int64_t i = base; i < end; i++) {
            char key[32];
            int64_t k = (i * 2654435761LL) % kAccountsN;
            int klen = std::snprintf(key, sizeof(key), "a:%" PRId64, k);
            pbuf.append("*2\r\n$3\r\nGET\r\n");
            append_resp_arg(pbuf, key, static_cast<size_t>(klen));
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (int64_t i = base; i < end; i++) chk1_pipe += cli.read_bulk_i64();
    }
    double w1_pipe_ms = now_ms() - t0;
    assert_chk("Valkey (pipelined)", "W1", chk1_pipe, kChkW1);

    // W1 single-RTT (500k GET one-by-one over loopback TCP)
    int64_t chk1_rtt = 0;
    t0 = now_ms();
    for (int64_t i = 0; i < 500000; i++) {
        char key[32];
        int64_t k = (i * 2654435761LL) % kAccountsN;
        int klen = std::snprintf(key, sizeof(key), "a:%" PRId64, k);
        pbuf.clear();
        pbuf.append("*2\r\n$3\r\nGET\r\n");
        append_resp_arg(pbuf, key, static_cast<size_t>(klen));
        cli.send_all(pbuf.data(), pbuf.size());
        chk1_rtt += cli.read_bulk_i64();
    }
    double w1_rtt_ms = now_ms() - t0;
    assert_chk("Valkey (1-RTT)", "W1", chk1_rtt, kChkW1);

    // W4b pipelined (2,000 SET in batches of 200)
    t0 = now_ms();
    for (int64_t base = 0; base < 2000; base += 200) {
        pbuf.clear();
        for (int64_t i = base; i < base + 200; i++) {
            char key[32];
            int klen = std::snprintf(key, sizeof(key), "a:%" PRId64, i);
            pbuf.append("*3\r\n$3\r\nSET\r\n");
            append_resp_arg(pbuf, key, static_cast<size_t>(klen));
            append_resp_i64(pbuf, (i * 17LL) % 100000LL);
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (int64_t i = base; i < base + 200; i++) cli.expect_simple_or_int();
    }
    double w4b_pipe_ms = now_ms() - t0;

    // W4b single-RTT (2,000 SET one-by-one)
    t0 = now_ms();
    for (int64_t i = 0; i < 2000; i++) {
        char key[32];
        int klen = std::snprintf(key, sizeof(key), "a:%" PRId64, i);
        pbuf.clear();
        pbuf.append("*3\r\n$3\r\nSET\r\n");
        append_resp_arg(pbuf, key, static_cast<size_t>(klen));
        append_resp_i64(pbuf, (i * 17LL) % 100000LL);
        cli.send_all(pbuf.data(), pbuf.size());
        cli.expect_simple_or_int();
    }
    double w4b_rtt_ms = now_ms() - t0;

    std::printf(
        "%-26s | W1=%.2f | W2=- | W3=- | W4a=%.2f | W4b=%.2f\n",
        "Valkey 8.0.1 (pipelined)", w1_pipe_ms, w4a_ms, w4b_pipe_ms);
    std::printf(
        "%-26s | W1=%.2f | W2=- | W3=- | W4a=- | W4b=%.2f\n",
        "Valkey 8.0.1 (1-RTT)", w1_rtt_ms, w4b_rtt_ms);

    // ---- W7 AlienGraph Entity-Link Graph on Valkey (HGET / ZREVRANGE / ZCARD pipelined) ----
    const char *flush = "*1\r\n$7\r\nFLUSHDB\r\n";
    cli.send_all(flush, std::strlen(flush));
    cli.expect_simple_or_int();

    t0 = now_ms();
    for (int64_t base = 0; base < kGraphNodes; base += 100) {
        int64_t end = (base + 100 < kGraphNodes) ? (base + 100) : kGraphNodes;
        pbuf.clear();
        for (int64_t u = base; u < end; u++) {
            pbuf.append("*4\r\n$4\r\nHSET\r\n$3\r\nobj\r\n");
            append_resp_i64(pbuf, u);
            append_resp_i64(pbuf, gen_bal(u));

            // ZADD adj:<u> score1 member1 ... (2 + 2*20 = 42 args)
            char akey[32];
            int alen = std::snprintf(akey, sizeof(akey), "adj:%" PRId64, u);
            pbuf.append("*42\r\n$4\r\nZADD\r\n");
            append_resp_arg(pbuf, akey, static_cast<size_t>(alen));
            for (int64_t deg = 0; deg < kGraphDeg; deg++) {
                int64_t v = (u + 1 + deg * 37LL) % kGraphNodes;
                int64_t ts = 1000000LL + u * 31LL + deg * 17LL;
                append_resp_i64(pbuf, ts);
                append_resp_i64(pbuf, v);
            }
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (int64_t u = base; u < end; u++) {
            cli.expect_simple_or_int();
            cli.expect_simple_or_int();
        }
    }
    double graph_load_ms = now_ms() - t0;

    // T1: 200k HGET obj <u> (pipelined)
    int64_t chk1 = 0;
    t0 = now_ms();
    for (int64_t base = 0; base < 200000; base += kPipe) {
        int64_t end = (base + kPipe < 200000) ? (base + kPipe) : 200000;
        pbuf.clear();
        for (int64_t i = base; i < end; i++) {
            pbuf.append("*3\r\n$4\r\nHGET\r\n$3\r\nobj\r\n");
            append_resp_i64(pbuf, (i * 2654435761LL) % kGraphNodes);
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (int64_t i = base; i < end; i++) chk1 += cli.read_bulk_i64();
    }
    double t1_ms = now_ms() - t0;
    assert_chk("Valkey Graph", "T1", chk1, kChkT1);

    // T2: 50k ZREVRANGE adj:<u> 0 9 (pipelined)
    int64_t chk2 = 0;
    std::vector<int64_t> tmp_arr;
    t0 = now_ms();
    for (int64_t base = 0; base < 50000; base += 250) {
        int64_t end = (base + 250 < 50000) ? (base + 250) : 50000;
        pbuf.clear();
        for (int64_t i = base; i < end; i++) {
            char akey[32];
            int64_t u = (i * 7919LL) % kGraphNodes;
            int alen = std::snprintf(akey, sizeof(akey), "adj:%" PRId64, u);
            pbuf.append("*4\r\n$9\r\nZREVRANGE\r\n");
            append_resp_arg(pbuf, akey, static_cast<size_t>(alen));
            pbuf.append("$1\r\n0\r\n$1\r\n9\r\n");
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (int64_t i = base; i < end; i++) {
            cli.read_array_i64(tmp_arr);
            for (int64_t v : tmp_arr) chk2 += v;
        }
    }
    double t2_ms = now_ms() - t0;
    assert_chk("Valkey Graph", "T2", chk2, kChkT2);

    // T3: 200k ZCARD adj:<u> (pipelined)
    int64_t chk3 = 0;
    t0 = now_ms();
    for (int64_t base = 0; base < 200000; base += kPipe) {
        int64_t end = (base + kPipe < 200000) ? (base + kPipe) : 200000;
        pbuf.clear();
        for (int64_t i = base; i < end; i++) {
            char akey[32];
            int64_t u = (i * 7919LL) % kGraphNodes;
            int alen = std::snprintf(akey, sizeof(akey), "adj:%" PRId64, u);
            pbuf.append("*2\r\n$5\r\nZCARD\r\n");
            append_resp_arg(pbuf, akey, static_cast<size_t>(alen));
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (int64_t i = base; i < end; i++) chk3 += cli.read_int_reply();
    }
    double t3_ms = now_ms() - t0;
    assert_chk("Valkey Graph", "T3", chk3, kChkT3);

    // T4: 5k 2-hop traversal (pipelined in batches of 100 roots: hop1 then hop2)
    int64_t chk4 = 0;
    std::vector<int64_t> hop1_all;
    hop1_all.reserve(500);
    t0 = now_ms();
    for (int64_t base = 0; base < 5000; base += 100) {
        int64_t end = (base + 100 < 5000) ? (base + 100) : 5000;
        pbuf.clear();
        for (int64_t i = base; i < end; i++) {
            char akey[32];
            int64_t u = (i * 313LL) % kGraphNodes;
            int alen = std::snprintf(akey, sizeof(akey), "adj:%" PRId64, u);
            pbuf.append("*4\r\n$9\r\nZREVRANGE\r\n");
            append_resp_arg(pbuf, akey, static_cast<size_t>(alen));
            pbuf.append("$1\r\n0\r\n$1\r\n4\r\n");
        }
        cli.send_all(pbuf.data(), pbuf.size());
        hop1_all.clear();
        for (int64_t i = base; i < end; i++) {
            cli.read_array_i64(tmp_arr);
            for (int64_t v : tmp_arr) hop1_all.push_back(v);
        }
        pbuf.clear();
        for (int64_t v : hop1_all) {
            char akey[32];
            int alen = std::snprintf(akey, sizeof(akey), "adj:%" PRId64, v);
            pbuf.append("*4\r\n$9\r\nZREVRANGE\r\n");
            append_resp_arg(pbuf, akey, static_cast<size_t>(alen));
            pbuf.append("$1\r\n0\r\n$1\r\n4\r\n");
        }
        cli.send_all(pbuf.data(), pbuf.size());
        for (size_t k = 0; k < hop1_all.size(); k++) {
            cli.read_array_i64(tmp_arr);
            for (int64_t v : tmp_arr) chk4 += v;
        }
    }
    double t4_ms = now_ms() - t0;
    assert_chk("Valkey Graph", "T4", chk4, kChkT4);

    std::printf(
        "%-26s | T0=%.2f | T1=%.2f | T2=%.2f | T3=%.2f | T4=%.2f\n",
        "Valkey 8.0.1 Graph (pipe)", graph_load_ms, t1_ms, t2_ms, t3_ms, t4_ms);
}

#endif  // HAVE_VALKEY

}  // namespace

int main(int argc, char **argv) {
    std::string only = "all";
    for (int i = 1; i < argc; i++) {
        if (std::strcmp(argv[i], "--only") == 0 && i + 1 < argc) {
            only = argv[++i];
        }
    }
    auto want = [&](const char *name) { return only == "all" || only == name; };
    (void)want;

    std::printf("=== OSS Multi-Database Benchmark Suite (ms; all checksums strictly verified) ===\n");

#ifdef HAVE_SQLITE3
    if (want("sqlite")) {
        TempDir dir("oss_sqlite");
        run_sqlite_accounts("SQLite3 :memory:", ":memory:", "");
        run_sqlite_accounts("SQLite3 WAL sync=OFF", dir.path() + "/sq_off.db",
                            "PRAGMA journal_mode=WAL; PRAGMA synchronous=OFF;");
        run_sqlite_accounts("SQLite3 WAL sync=NORMAL", dir.path() + "/sq_norm.db",
                            "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;");
        run_sqlite_graph();
    }
#endif

#ifdef HAVE_LMDB
    if (want("lmdb")) {
        run_lmdb_accounts();
        run_lmdb_graph();
    }
#endif

#ifdef HAVE_DUCKDB
    if (want("duckdb")) {
        run_duckdb_accounts();
        run_duckdb_graph();
    }
#endif

#ifdef HAVE_ROCKSDB
    if (want("rocksdb")) {
        run_rocksdb_accounts();
        run_rocksdb_graph();
    }
#endif

#ifdef HAVE_LEVELDB
    if (want("leveldb")) {
        run_leveldb_accounts();
    }
#endif

#ifdef HAVE_VALKEY
    if (want("valkey")) {
        run_valkey_suite();
    }
#endif

    return 0;
}
