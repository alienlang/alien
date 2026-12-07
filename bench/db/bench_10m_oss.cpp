/*
 * bench/db/bench_10m_oss.cpp
 * RocksDB and LMDB baselines for bench/db/bench_10m_pager.aln (exp.db.pager_schema): RocksDB pairs with its 16 MiB
 * bounded-pool entry point (main), LMDB with the opt-in read-only mmap entry point (mmap). Run at 1,000,000 and
 * 10,000,000 rows; bench/db/results_pager_w11.json holds the Wave 11-2 medians.
 *
 * The same n rows (default 10,000,000; argv[1] overrides), probes and checksums as the Alien benchmark:
 *   row     pk -> (ts = pk / 4, cat = "c" + 3 digits, score f64, flag bool), stored as the same compact encoding
 *           exp.db.pager_schema writes (u16 count, then tag + payload per value)
 *   index   secondary key (ts, pk) -> empty value, maintained in the same write batch / transaction as the row
 *   load    batches of 10,000 rows, one commit (WriteBatch / write txn) each, no fsync
 *   ckpt    RocksDB Flush / LMDB mdb_env_sync(force), reported separately
 *   get     1,000,000 random pk lookups decoding ts (sum of ts)
 *   idxeq   100,000 ts equality lookups through the index (sum of pks)
 *   idxrng  10,000 ranges of 25 ts values (sum of pks)
 *   scan    10,000 pk range scans of 100 rows (sum of pks)
 * RocksDB: 16 MiB LRU block cache, 16 MiB memtable, no compression, WAL sync=false. LMDB: MDB_NOSYNC |
 * MDB_NOMETASYNC (no private pool: the OS page cache holds the map). VmHWM is printed for each engine's process.
 *
 * Build (enable engines via -DHAVE_*):
 *   g++ -O3 -std=c++17 -pthread -DHAVE_LMDB -DHAVE_ROCKSDB -I<deps>/include bench/db/bench_10m_oss.cpp \
 *       <deps>/lib/librocksdb.a <deps>/lib/liblmdb.a -ldl -lm -o /tmp/bench_10m_oss
 * Run one engine per process so each VmHWM is its own: /tmp/bench_10m_oss 10000000 rocksdb (or lmdb).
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

int64_t g_rows = 10000000;

inline double now_ms() {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return static_cast<double>(ts.tv_sec) * 1000.0 + static_cast<double>(ts.tv_nsec) / 1e6;
}

// Same probe function as bench_10m_pager.aln.
inline int64_t probe(int64_t i, int64_t n) {
    uint64_t h1 = (static_cast<uint64_t>(i) * 69069ULL + 1ULL) & 0xFFFFFFFFULL;
    uint64_t h2 = (((h1 ^ (h1 >> 15)) * 69069ULL) + 12345ULL) & 0xFFFFFFFFULL;
    return static_cast<int64_t>((h2 ^ (h2 >> 13)) % static_cast<uint64_t>(n));
}

// Compact row encoding of exp.db.pager_schema for the benchmark row pk.
std::string encode_row(int64_t pk) {
    std::string s;
    s.reserve(40);
    auto u16 = [&](uint16_t v) { s.append(reinterpret_cast<const char *>(&v), 2); };
    auto u32 = [&](uint32_t v) { s.append(reinterpret_cast<const char *>(&v), 4); };
    auto u64 = [&](uint64_t v) { s.append(reinterpret_cast<const char *>(&v), 8); };
    u16(4);
    s.push_back(1);
    u64(static_cast<uint64_t>(pk / 4));
    char cat[8];
    std::snprintf(cat, sizeof cat, "c%03d", static_cast<int>((pk * 7919) % 1000));
    s.push_back(3);
    u32(4);
    s.append(cat, 4);
    double score = 0.5 * static_cast<double>(pk % 1000);
    uint64_t bits;
    std::memcpy(&bits, &score, 8);
    s.push_back(2);
    u64(bits);
    s.push_back((pk % 3) == 0 ? 5 : 4);
    return s;
}

inline int64_t row_ts(const char *p) {
    int64_t v;
    std::memcpy(&v, p + 3, 8);
    return v;
}

inline void be32(char *d, uint32_t v) {
    d[0] = static_cast<char>(v >> 24); d[1] = static_cast<char>(v >> 16);
    d[2] = static_cast<char>(v >> 8); d[3] = static_cast<char>(v);
}

inline void be64(char *d, uint64_t v) {
    be32(d, static_cast<uint32_t>(v >> 32));
    be32(d + 4, static_cast<uint32_t>(v));
}

inline uint32_t rd_be32(const char *d) {
    const unsigned char *u = reinterpret_cast<const unsigned char *>(d);
    return (uint32_t(u[0]) << 24) | (uint32_t(u[1]) << 16) | (uint32_t(u[2]) << 8) | uint32_t(u[3]);
}

inline uint64_t rd_be64(const char *d) { return (uint64_t(rd_be32(d)) << 32) | rd_be32(d + 4); }

long vm_hwm_kib() {
    FILE *f = std::fopen("/proc/self/status", "r");
    if (!f) return -1;
    char line[256];
    long v = -1;
    while (std::fgets(line, sizeof line, f)) {
        if (std::strncmp(line, "VmHWM:", 6) == 0) v = std::strtol(line + 6, nullptr, 10);
    }
    std::fclose(f);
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

std::string make_tmp(const char *prefix) {
    std::string tmpl = std::string("/tmp/") + prefix + "_XXXXXX";
    std::vector<char> buf(tmpl.begin(), tmpl.end());
    buf.push_back('\0');
    if (!mkdtemp(buf.data())) {
        std::perror("mkdtemp");
        std::exit(1);
    }
    return buf.data();
}

void report(const char *name, double load, double ckpt, double get, int64_t gchk, double eq, int64_t echk, double rng,
            int64_t rchk, double scan, int64_t schk) {
    std::printf("%s %" PRId64 " rows | load=%.2f ms | ckpt=%.2f ms | get1M=%.2f ms (chk=%" PRId64 ") | idxeq100k=%.2f ms"
                " (chk=%" PRId64 ") | idxrng10kx25=%.2f ms (chk=%" PRId64 ") | scan10kx100=%.2f ms (chk=%" PRId64
                ") | VmHWM=%ld MiB\n",
                name, g_rows, load, ckpt, get, gchk, eq, echk, rng, rchk, scan, schk, vm_hwm_kib() / 1024);
}

#ifdef HAVE_ROCKSDB
void die_rdb(const rocksdb::Status &s, const char *ctx) {
    if (!s.ok()) {
        std::fprintf(stderr, "rocksdb error at %s: %s\n", ctx, s.ToString().c_str());
        std::exit(1);
    }
}

// Rows under 'p' + BE32(pk); index entries under 'i' + BE64(ts) + BE32(pk).
void run_rocksdb() {
    std::string dir = make_tmp("bench10m_rocksdb");
    rocksdb::Options opts;
    opts.create_if_missing = true;
    opts.compression = rocksdb::kNoCompression;
    opts.write_buffer_size = 16ULL << 20;
    rocksdb::BlockBasedTableOptions t_opts;
    t_opts.block_cache = rocksdb::NewLRUCache(16ULL << 20);
    opts.table_factory.reset(rocksdb::NewBlockBasedTableFactory(t_opts));
    rocksdb::DB *db = nullptr;
    die_rdb(rocksdb::DB::Open(opts, dir + "/db", &db), "open");
    rocksdb::WriteOptions wo;
    wo.sync = false;
    double t0 = now_ms();
    for (int64_t b = 0; b < g_rows; b += 10000) {
        rocksdb::WriteBatch batch;
        int64_t e = b + 10000 < g_rows ? b + 10000 : g_rows;
        for (int64_t pk = b; pk < e; pk++) {
            char k[5] = {'p'};
            be32(k + 1, static_cast<uint32_t>(pk));
            batch.Put(rocksdb::Slice(k, 5), encode_row(pk));
            char ik[13] = {'i'};
            be64(ik + 1, static_cast<uint64_t>(pk / 4));
            be32(ik + 9, static_cast<uint32_t>(pk));
            batch.Put(rocksdb::Slice(ik, 13), rocksdb::Slice());
        }
        die_rdb(db->Write(wo, &batch), "write");
    }
    double t1 = now_ms();
    die_rdb(db->Flush(rocksdb::FlushOptions()), "flush");
    double t2 = now_ms();
    rocksdb::ReadOptions ro;
    std::string val;
    int64_t gchk = 0;
    for (int64_t i = 0; i < 1000000; i++) {
        int64_t pk = probe(i, g_rows);
        char k[5] = {'p'};
        be32(k + 1, static_cast<uint32_t>(pk));
        if (db->Get(ro, rocksdb::Slice(k, 5), &val).ok() && val.size() >= 11) gchk += row_ts(val.data());
        else gchk -= 1000000000;
    }
    double t3 = now_ms();
    int64_t nts = (g_rows + 3) / 4;
    auto idx_sum = [&](rocksdb::Iterator *it, int64_t lo, int64_t hi) {
        char ik[9] = {'i'};
        be64(ik + 1, static_cast<uint64_t>(lo));
        int64_t s = 0;
        for (it->Seek(rocksdb::Slice(ik, 9)); it->Valid(); it->Next()) {
            rocksdb::Slice key = it->key();
            if (key.size() != 13 || key[0] != 'i' || static_cast<int64_t>(rd_be64(key.data() + 1)) > hi) break;
            s += rd_be32(key.data() + 9);
        }
        return s;
    };
    rocksdb::Iterator *it = db->NewIterator(ro);
    int64_t echk = 0;
    for (int64_t i = 0; i < 100000; i++) {
        int64_t v = probe(i, nts);
        echk += idx_sum(it, v, v);
    }
    double t4 = now_ms();
    int64_t rchk = 0;
    for (int64_t i = 0; i < 10000; i++) {
        int64_t lo = probe(i, nts - 25);
        rchk += idx_sum(it, lo, lo + 24);
    }
    double t5 = now_ms();
    int64_t schk = 0;
    for (int64_t i = 0; i < 10000; i++) {
        int64_t lo = probe(i, g_rows - 100);
        char k[5] = {'p'};
        be32(k + 1, static_cast<uint32_t>(lo));
        int64_t c = 0;
        for (it->Seek(rocksdb::Slice(k, 5)); it->Valid() && c < 100; it->Next(), c++) {
            rocksdb::Slice key = it->key();
            if (key.size() != 5 || key[0] != 'p') break;
            schk += rd_be32(key.data() + 1);
        }
    }
    double t6 = now_ms();
    delete it;
    report("RocksDB 9.7.3 (16 MiB cache+memtable)", t1 - t0, t2 - t1, t3 - t2, gchk, t4 - t3, echk, t5 - t4, rchk,
           t6 - t5, schk);
    delete db;
    remove_recursive(dir);
}
#endif

#ifdef HAVE_LMDB
void die_mdb(int rc, const char *ctx) {
    if (rc != 0) {
        std::fprintf(stderr, "lmdb error at %s: %s\n", ctx, mdb_strerror(rc));
        std::exit(1);
    }
}

// Rows in DBI "rows" keyed by BE32(pk); the index DBI "ts" keyed by BE64(ts) + BE32(pk) with empty values.
void run_lmdb() {
    std::string dir = make_tmp("bench10m_lmdb");
    MDB_env *env = nullptr;
    die_mdb(mdb_env_create(&env), "create");
    die_mdb(mdb_env_set_maxdbs(env, 4), "maxdbs");
    die_mdb(mdb_env_set_mapsize(env, 16ULL << 30), "mapsize");
    die_mdb(mdb_env_open(env, dir.c_str(), MDB_NOSYNC | MDB_NOMETASYNC, 0644), "open");
    MDB_dbi rows, ts;
    MDB_txn *txn = nullptr;
    die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "txn");
    die_mdb(mdb_dbi_open(txn, "rows", MDB_CREATE, &rows), "dbi rows");
    die_mdb(mdb_dbi_open(txn, "ts", MDB_CREATE, &ts), "dbi ts");
    die_mdb(mdb_txn_commit(txn), "commit");
    double t0 = now_ms();
    for (int64_t b = 0; b < g_rows; b += 10000) {
        die_mdb(mdb_txn_begin(env, nullptr, 0, &txn), "txn");
        int64_t e = b + 10000 < g_rows ? b + 10000 : g_rows;
        for (int64_t pk = b; pk < e; pk++) {
            char k[4];
            be32(k, static_cast<uint32_t>(pk));
            std::string v = encode_row(pk);
            MDB_val mk{4, k}, mv{v.size(), const_cast<char *>(v.data())};
            die_mdb(mdb_put(txn, rows, &mk, &mv, MDB_APPEND), "put row");
            char ik[12];
            be64(ik, static_cast<uint64_t>(pk / 4));
            be32(ik + 8, static_cast<uint32_t>(pk));
            MDB_val ikv{12, ik}, empty{0, nullptr};
            die_mdb(mdb_put(txn, ts, &ikv, &empty, MDB_APPEND), "put idx");
        }
        die_mdb(mdb_txn_commit(txn), "commit");
    }
    double t1 = now_ms();
    die_mdb(mdb_env_sync(env, 1), "sync");
    double t2 = now_ms();
    die_mdb(mdb_txn_begin(env, nullptr, MDB_RDONLY, &txn), "rtxn");
    int64_t gchk = 0;
    for (int64_t i = 0; i < 1000000; i++) {
        int64_t pk = probe(i, g_rows);
        char k[4];
        be32(k, static_cast<uint32_t>(pk));
        MDB_val mk{4, k}, mv;
        if (mdb_get(txn, rows, &mk, &mv) == 0 && mv.mv_size >= 11) gchk += row_ts(static_cast<const char *>(mv.mv_data));
        else gchk -= 1000000000;
    }
    double t3 = now_ms();
    int64_t nts = (g_rows + 3) / 4;
    MDB_cursor *cur = nullptr;
    die_mdb(mdb_cursor_open(txn, ts, &cur), "cursor");
    auto idx_sum = [&](int64_t lo, int64_t hi) {
        char ik[8];
        be64(ik, static_cast<uint64_t>(lo));
        MDB_val mk{8, ik}, mv;
        int64_t s = 0;
        for (int rc = mdb_cursor_get(cur, &mk, &mv, MDB_SET_RANGE); rc == 0; rc = mdb_cursor_get(cur, &mk, &mv, MDB_NEXT)) {
            const char *kp = static_cast<const char *>(mk.mv_data);
            if (mk.mv_size != 12 || static_cast<int64_t>(rd_be64(kp)) > hi) break;
            s += rd_be32(kp + 8);
        }
        return s;
    };
    int64_t echk = 0;
    for (int64_t i = 0; i < 100000; i++) {
        int64_t v = probe(i, nts);
        echk += idx_sum(v, v);
    }
    double t4 = now_ms();
    int64_t rchk = 0;
    for (int64_t i = 0; i < 10000; i++) {
        int64_t lo = probe(i, nts - 25);
        rchk += idx_sum(lo, lo + 24);
    }
    double t5 = now_ms();
    mdb_cursor_close(cur);
    die_mdb(mdb_cursor_open(txn, rows, &cur), "cursor rows");
    int64_t schk = 0;
    for (int64_t i = 0; i < 10000; i++) {
        int64_t lo = probe(i, g_rows - 100);
        char k[4];
        be32(k, static_cast<uint32_t>(lo));
        MDB_val mk{4, k}, mv;
        int c = 0;
        for (int rc = mdb_cursor_get(cur, &mk, &mv, MDB_SET_RANGE); rc == 0 && c < 100;
             rc = mdb_cursor_get(cur, &mk, &mv, MDB_NEXT), c++) {
            schk += rd_be32(static_cast<const char *>(mk.mv_data));
        }
    }
    double t6 = now_ms();
    mdb_cursor_close(cur);
    mdb_txn_abort(txn);
    report("LMDB 0.9.33 (mmap, NOSYNC)", t1 - t0, t2 - t1, t3 - t2, gchk, t4 - t3, echk, t5 - t4, rchk, t6 - t5, schk);
    mdb_env_close(env);
    remove_recursive(dir);
}
#endif

}  // namespace

int main(int argc, char **argv) {
    if (argc > 1) g_rows = std::strtoll(argv[1], nullptr, 10);
    if (g_rows < 100000) g_rows = 10000000;
    std::string only = argc > 2 ? argv[2] : "";
#ifdef HAVE_ROCKSDB
    if (only.empty() || only == "rocksdb") run_rocksdb();
#endif
#ifdef HAVE_LMDB
    if (only.empty() || only == "lmdb") run_lmdb();
#endif
    return 0;
}
