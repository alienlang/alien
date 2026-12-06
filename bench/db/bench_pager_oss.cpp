/*
 * bench/db/bench_pager_oss.cpp
 * Larger-than-pool OLTP baselines for bench/db/bench_pager_alndb.aln (exp.db.pager, 16 MiB buffer pool).
 *
 * The same 1,000,000 (i64 key, i64 value) rows, load order, probe keys and checksums as the Alien benchmark:
 *   load    1,000,000 inserts in a scattered key order, one commit per 10,000
 *   get     1,000,000 pseudo-random point lookups
 *   scan    10,000 range scans of 100 consecutive keys
 *   update  200,000 pseudo-random value updates, one commit per 1,000
 *
 * Engines and memory budgets:
 *   SQLite3   rowid B-tree (k INTEGER PRIMARY KEY), 4 KiB pages, cache_size = 16 MiB, WAL, synchronous=OFF
 *   LMDB      mmap B+tree, MDB_NOSYNC | MDB_NOMETASYNC (no private pool: the OS page cache holds the whole map)
 *   RocksDB   LSM, 16 MiB LRU block cache, 16 MiB memtable, no compression, WAL with sync=false
 * None of them fsyncs a commit, matching exp.db.pager opened with sync 0 (every commit is one OS write).
 *
 * Build (enable available engines via -DHAVE_*):
 *   g++ -O3 -std=c++17 -pthread -DHAVE_SQLITE3 -DHAVE_LMDB -DHAVE_ROCKSDB \
 *       -I<deps>/include -L<deps>/lib -Wl,-rpath,<deps>/lib bench/db/bench_pager_oss.cpp \
 *       /usr/lib64/libsqlite3.so.0 -llmdb -lrocksdb -lz -lbz2 -llz4 -lzstd -lsnappy -luring -ldl -lm \
 *       -o /tmp/bench_pager_oss
 */

#include <cinttypes>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <string>
#include <sys/stat.h>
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

#ifdef HAVE_ROCKSDB
#include <rocksdb/cache.h>
#include <rocksdb/db.h>
#include <rocksdb/options.h>
#include <rocksdb/table.h>
#include <rocksdb/write_batch.h>
#endif

namespace {

constexpr int64_t kRows = 1000000;
constexpr int64_t kGets = 1000000;
constexpr int64_t kScans = 10000;
constexpr int64_t kUpdates = 200000;

inline double now_ms() {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return static_cast<double>(ts.tv_sec) * 1000.0 + static_cast<double>(ts.tv_nsec) / 1e6;
}

// Same functions as bench_pager_alndb.aln.
inline int64_t load_key(int64_t i) { return (i * 7919LL) % kRows; }
inline int64_t val0(int64_t k) { return (k * 7919LL + 13LL) % 100000LL; }
inline int64_t probe_key(int64_t i) {
    uint64_t h1 = (static_cast<uint64_t>(i) * 69069ULL + 1ULL) & 0xFFFFFFFFULL;
    uint64_t h2 = (((h1 ^ (h1 >> 15)) * 69069ULL) + 12345ULL) & 0xFFFFFFFFULL;
    return static_cast<int64_t>((h2 ^ (h2 >> 13)) % static_cast<uint64_t>(kRows));
}
inline int64_t scan_lo(int64_t i) { return probe_key(i) % (kRows - 100); }
inline int64_t update_key(int64_t i) { return probe_key(i + 5000000); }

inline void encode_be64(uint8_t *dst, uint64_t v) {
    for (int b = 7; b >= 0; b--) {
        dst[b] = static_cast<uint8_t>(v);
        v >>= 8;
    }
}

inline int64_t decode_le64(const void *p) {
    int64_t v;
    std::memcpy(&v, p, sizeof(v));
    return v;
}

void remove_recursive(const std::string &path) {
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
        if (!mkdtemp(buf.data())) {
            std::perror("mkdtemp");
            std::exit(1);
        }
        path_ = buf.data();
    }
    ~TempDir() { remove_recursive(path_); }
    const std::string &path() const { return path_; }

private:
    std::string path_;
};

struct Result {
    double load_ms, get_ms, scan_ms, upd_ms;
    int64_t get_chk, scan_chk;
};

void print_result(const char *label, const Result &r) {
    std::printf("%-34s | load1M=%.2f ms | get1M=%.2f ms (chk=%" PRId64 ") | scan10kx100=%.2f ms (chk=%" PRId64
                ") | update200k=%.2f ms\n",
                label, r.load_ms, r.get_ms, r.get_chk, r.scan_ms, r.scan_chk, r.upd_ms);
}

#ifdef HAVE_SQLITE3
void die_sql(int rc, const char *ctx) {
    if (rc != SQLITE_OK) {
        std::fprintf(stderr, "sqlite3 error %d at %s\n", rc, ctx);
        std::exit(1);
    }
}

void exec_sql(sqlite3 *db, const char *sql) { die_sql(sqlite3_exec(db, sql, nullptr, nullptr, nullptr), sql); }

void run_sqlite() {
    TempDir dir("pager_oss_sqlite");
    sqlite3 *db = nullptr;
    die_sql(sqlite3_open((dir.path() + "/t.db").c_str(), &db), "open");
    exec_sql(db, "PRAGMA page_size=4096; PRAGMA journal_mode=WAL; PRAGMA synchronous=OFF; PRAGMA cache_size=-16384;");
    exec_sql(db, "CREATE TABLE t (k INTEGER PRIMARY KEY, v INTEGER NOT NULL)");
    sqlite3_stmt *ins = nullptr, *get = nullptr, *scan = nullptr, *upd = nullptr;
    die_sql(sqlite3_prepare_v2(db, "INSERT INTO t VALUES (?1, ?2)", -1, &ins, nullptr), "prep ins");
    die_sql(sqlite3_prepare_v2(db, "SELECT v FROM t WHERE k = ?1", -1, &get, nullptr), "prep get");
    die_sql(sqlite3_prepare_v2(db, "SELECT v FROM t WHERE k BETWEEN ?1 AND ?2", -1, &scan, nullptr), "prep scan");
    die_sql(sqlite3_prepare_v2(db, "UPDATE t SET v = ?2 WHERE k = ?1", -1, &upd, nullptr), "prep upd");
    Result r{};
    double t0 = now_ms();
    exec_sql(db, "BEGIN");
    for (int64_t i = 0; i < kRows; i++) {
        int64_t k = load_key(i);
        sqlite3_bind_int64(ins, 1, k);
        sqlite3_bind_int64(ins, 2, val0(k));
        if (sqlite3_step(ins) != SQLITE_DONE) std::exit(2);
        sqlite3_reset(ins);
        if (i % 10000 == 9999) {
            exec_sql(db, "COMMIT");
            exec_sql(db, "BEGIN");
        }
    }
    exec_sql(db, "COMMIT");
    r.load_ms = now_ms() - t0;
    t0 = now_ms();
    for (int64_t i = 0; i < kGets; i++) {
        sqlite3_bind_int64(get, 1, probe_key(i));
        if (sqlite3_step(get) == SQLITE_ROW) r.get_chk += sqlite3_column_int64(get, 0);
        sqlite3_reset(get);
    }
    r.get_ms = now_ms() - t0;
    t0 = now_ms();
    for (int64_t i = 0; i < kScans; i++) {
        int64_t lo = scan_lo(i);
        sqlite3_bind_int64(scan, 1, lo);
        sqlite3_bind_int64(scan, 2, lo + 99);
        while (sqlite3_step(scan) == SQLITE_ROW) r.scan_chk += sqlite3_column_int64(scan, 0);
        sqlite3_reset(scan);
    }
    r.scan_ms = now_ms() - t0;
    t0 = now_ms();
    exec_sql(db, "BEGIN");
    for (int64_t i = 0; i < kUpdates; i++) {
        int64_t k = update_key(i);
        sqlite3_bind_int64(upd, 1, k);
        sqlite3_bind_int64(upd, 2, val0(k) + 1);
        if (sqlite3_step(upd) != SQLITE_DONE) std::exit(3);
        sqlite3_reset(upd);
        if (i % 1000 == 999) {
            exec_sql(db, "COMMIT");
            exec_sql(db, "BEGIN");
        }
    }
    exec_sql(db, "COMMIT");
    r.upd_ms = now_ms() - t0;
    sqlite3_finalize(ins);
    sqlite3_finalize(get);
    sqlite3_finalize(scan);
    sqlite3_finalize(upd);
    sqlite3_close(db);
    print_result("SQLite3 (16 MiB cache, WAL, sync=OFF)", r);
}
#endif

#ifdef HAVE_LMDB
void die_mdb(int rc, const char *ctx) {
    if (rc != MDB_SUCCESS) {
        std::fprintf(stderr, "lmdb error %s at %s\n", mdb_strerror(rc), ctx);
        std::exit(1);
    }
}

void run_lmdb() {
    TempDir dir("pager_oss_lmdb");
    MDB_env *env = nullptr;
    MDB_dbi dbi;
    die_mdb(mdb_env_create(&env), "create");
    die_mdb(mdb_env_set_mapsize(env, 1ULL << 30), "mapsize");
    die_mdb(mdb_env_open(env, dir.path().c_str(), MDB_NOSYNC | MDB_NOMETASYNC, 0644), "open");
    Result r{};
    uint8_t kb[8];
    MDB_val key{8, kb}, val;
    MDB_txn *txn = nullptr;
    double t0 = now_ms();
    die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "begin");
    die_mdb(mdb_dbi_open(txn, nullptr, 0, &dbi), "dbi");
    for (int64_t i = 0; i < kRows; i++) {
        int64_t k = load_key(i), v = val0(k);
        encode_be64(kb, static_cast<uint64_t>(k));
        val.mv_size = 8;
        val.mv_data = &v;
        die_mdb(mdb_put(txn, dbi, &key, &val, 0), "put");
        if (i % 10000 == 9999) {
            die_mdb(mdb_txn_commit(txn), "commit");
            die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "begin");
        }
    }
    die_mdb(mdb_txn_commit(txn), "commit");
    r.load_ms = now_ms() - t0;
    t0 = now_ms();
    die_mdb(mdb_txn_begin(env, nullptr, MDB_RDONLY, &txn), "rbegin");
    for (int64_t i = 0; i < kGets; i++) {
        encode_be64(kb, static_cast<uint64_t>(probe_key(i)));
        if (mdb_get(txn, dbi, &key, &val) == MDB_SUCCESS) r.get_chk += decode_le64(val.mv_data);
    }
    r.get_ms = now_ms() - t0;
    t0 = now_ms();
    MDB_cursor *cur = nullptr;
    die_mdb(mdb_cursor_open(txn, dbi, &cur), "cursor");
    for (int64_t i = 0; i < kScans; i++) {
        int64_t lo = scan_lo(i);
        encode_be64(kb, static_cast<uint64_t>(lo));
        MDB_val ck{8, kb}, cv;
        int rc = mdb_cursor_get(cur, &ck, &cv, MDB_SET_RANGE);
        for (int n = 0; rc == MDB_SUCCESS && n < 100; n++) {
            r.scan_chk += decode_le64(cv.mv_data);
            rc = mdb_cursor_get(cur, &ck, &cv, MDB_NEXT);
        }
    }
    mdb_cursor_close(cur);
    mdb_txn_abort(txn);
    r.scan_ms = now_ms() - t0;
    t0 = now_ms();
    die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "begin");
    for (int64_t i = 0; i < kUpdates; i++) {
        int64_t k = update_key(i), v = val0(k) + 1;
        encode_be64(kb, static_cast<uint64_t>(k));
        val.mv_size = 8;
        val.mv_data = &v;
        die_mdb(mdb_put(txn, dbi, &key, &val, 0), "upd");
        if (i % 1000 == 999) {
            die_mdb(mdb_txn_commit(txn), "commit");
            die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "begin");
        }
    }
    die_mdb(mdb_txn_commit(txn), "commit");
    r.upd_ms = now_ms() - t0;
    mdb_env_close(env);
    print_result("LMDB 0.9.33 (mmap, NOSYNC)", r);
}
#endif

#ifdef HAVE_ROCKSDB
void die_rocks(const rocksdb::Status &s, const char *ctx) {
    if (!s.ok()) {
        std::fprintf(stderr, "rocksdb error %s at %s\n", s.ToString().c_str(), ctx);
        std::exit(1);
    }
}

void run_rocksdb() {
    TempDir dir("pager_oss_rocks");
    rocksdb::Options opts;
    opts.create_if_missing = true;
    opts.compression = rocksdb::kNoCompression;
    opts.write_buffer_size = 16ULL << 20;
    rocksdb::BlockBasedTableOptions t_opts;
    t_opts.block_cache = rocksdb::NewLRUCache(16ULL << 20);
    opts.table_factory.reset(rocksdb::NewBlockBasedTableFactory(t_opts));
    rocksdb::DB *db = nullptr;
    die_rocks(rocksdb::DB::Open(opts, dir.path(), &db), "open");
    rocksdb::WriteOptions wo;
    wo.sync = false;
    Result r{};
    uint8_t kb[8];
    double t0 = now_ms();
    rocksdb::WriteBatch batch;
    for (int64_t i = 0; i < kRows; i++) {
        int64_t k = load_key(i), v = val0(k);
        encode_be64(kb, static_cast<uint64_t>(k));
        batch.Put(rocksdb::Slice(reinterpret_cast<const char *>(kb), 8),
                  rocksdb::Slice(reinterpret_cast<const char *>(&v), 8));
        if (i % 10000 == 9999) {
            die_rocks(db->Write(wo, &batch), "load");
            batch.Clear();
        }
    }
    die_rocks(db->Write(wo, &batch), "load");
    batch.Clear();
    r.load_ms = now_ms() - t0;
    rocksdb::ReadOptions ro;
    std::string vb;
    t0 = now_ms();
    for (int64_t i = 0; i < kGets; i++) {
        encode_be64(kb, static_cast<uint64_t>(probe_key(i)));
        if (db->Get(ro, rocksdb::Slice(reinterpret_cast<const char *>(kb), 8), &vb).ok()) {
            r.get_chk += decode_le64(vb.data());
        }
    }
    r.get_ms = now_ms() - t0;
    t0 = now_ms();
    rocksdb::Iterator *it = db->NewIterator(ro);
    for (int64_t i = 0; i < kScans; i++) {
        int64_t lo = scan_lo(i);
        encode_be64(kb, static_cast<uint64_t>(lo));
        it->Seek(rocksdb::Slice(reinterpret_cast<const char *>(kb), 8));
        for (int n = 0; it->Valid() && n < 100; n++, it->Next()) r.scan_chk += decode_le64(it->value().data());
    }
    delete it;
    r.scan_ms = now_ms() - t0;
    t0 = now_ms();
    for (int64_t i = 0; i < kUpdates; i++) {
        int64_t k = update_key(i), v = val0(k) + 1;
        encode_be64(kb, static_cast<uint64_t>(k));
        batch.Put(rocksdb::Slice(reinterpret_cast<const char *>(kb), 8),
                  rocksdb::Slice(reinterpret_cast<const char *>(&v), 8));
        if (i % 1000 == 999) {
            die_rocks(db->Write(wo, &batch), "upd");
            batch.Clear();
        }
    }
    die_rocks(db->Write(wo, &batch), "upd");
    r.upd_ms = now_ms() - t0;
    delete db;
    print_result("RocksDB 9.7.3 (16 MiB cache+memtable)", r);
}
#endif

}  // namespace

int main() {
#ifdef HAVE_SQLITE3
    run_sqlite();
#endif
#ifdef HAVE_LMDB
    run_lmdb();
#endif
#ifdef HAVE_ROCKSDB
    run_rocksdb();
#endif
    return 0;
}
