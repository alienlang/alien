/* bench/alien_os/alienfs_rivals_c.c -- Honest matched-workload rival storage benchmarks
 * comparing SQLite3 (in-memory prepared statements + WAL on temp storage) against AlienFS
 * Native x86-64 (-O2) on identical 4 KiB read, 1 KiB insert, 100-object snapshot, 100-object
 * indexed tag query, and 100x1 KiB cold open/integrity replay workloads.
 *
 * Compile: cc -O3 -std=c11 -Wall -Wextra -Werror bench/alien_os/alienfs_rivals_c.c -lsqlite3 -o /tmp/alienfs_rivals
 * Usage:   alienfs_rivals [--samples N]
 */
#define _POSIX_C_SOURCE 200809L
#include <sqlite3.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

/* Replacement puts run before the timed ones: enough that the WAL has checkpointed and is being reused, and that the AlienFS
 * side, which runs the same number, has touched its whole nursery. */
#define PUT_WARMUPS 4016

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_f64(const void *a, const void *b) {
  double x = *(const double *)a, y = *(const double *)b;
  return (x > y) - (x < y);
}

static double pct(const double *sorted, int n, int num, int den) {
  int idx = ((n - 1) * num) / den;
  if (idx < 0) idx = 0;
  if (idx >= n) idx = n - 1;
  return sorted[idx];
}

static char g_wal_dir[256] = "";
static char g_wal_db[280] = "";

static void cleanup_wal_dir(void) {
  if (g_wal_db[0] != '\0') {
    char walp[300], shmp[300];
    snprintf(walp, sizeof(walp), "%s-wal", g_wal_db);
    snprintf(shmp, sizeof(shmp), "%s-shm", g_wal_db);
    unlink(g_wal_db);
    unlink(walp);
    unlink(shmp);
    g_wal_db[0] = '\0';
  }
  if (g_wal_dir[0] != '\0') {
    rmdir(g_wal_dir);
    g_wal_dir[0] = '\0';
  }
}

static void die_msg(int code, const char *msg) {
  fprintf(stderr, "alienfs_rivals error: %s\n", msg);
  exit(code);
}

static void die_sql(sqlite3 *db, const char *ctx) {
  fprintf(stderr, "alienfs_rivals sqlite3 error (%s): %s\n", ctx, db ? sqlite3_errmsg(db) : "null db");
  exit(2);
}

static void exec_sql(sqlite3 *db, const char *sql) {
  char *err = NULL;
  if (sqlite3_exec(db, sql, NULL, NULL, &err) != SQLITE_OK) {
    fprintf(stderr, "alienfs_rivals exec error: %s (%s)\n", err ? err : "unknown", sql);
    sqlite3_free(err);
    exit(2);
  }
}

static void fill_payload(uint8_t *buf, size_t n, uint8_t seed) {
  for (size_t i = 0; i < n; i++) buf[i] = (uint8_t)((seed + i * 31U) & 0xFFU);
}

static void run_sqlite_mem_bench(int samples, double *out_p50, double *out_p99, uint64_t *out_sinks) {
  sqlite3 *db = NULL;
  if (sqlite3_open(":memory:", &db) != SQLITE_OK) die_sql(db, "open :memory:");
  exec_sql(db, "PRAGMA synchronous=OFF; PRAGMA locking_mode=EXCLUSIVE; PRAGMA temp_store=MEMORY;");
  exec_sql(db, "CREATE TABLE objs (id INTEGER PRIMARY KEY, tag TEXT NOT NULL, data BLOB NOT NULL);");
  exec_sql(db, "CREATE INDEX idx_objs_tag ON objs(tag);");
  exec_sql(db, "CREATE TABLE snaps (snap_id INTEGER NOT NULL, obj_id INTEGER NOT NULL, tag TEXT NOT NULL, data BLOB NOT NULL);");
  exec_sql(db, "CREATE INDEX idx_snaps_sid ON snaps(snap_id);");

  uint8_t blob4k[4096];
  uint8_t blob1k[1024];
  fill_payload(blob4k, sizeof(blob4k), 42);
  fill_payload(blob1k, sizeof(blob1k), 77);

  /* Seed 100 x 1 KiB objects + 1 x 4 KiB object (id=1000). */
  sqlite3_stmt *ins = NULL;
  if (sqlite3_prepare_v2(db, "INSERT INTO objs(id, tag, data) VALUES(?1, ?2, ?3);", -1, &ins, NULL) != SQLITE_OK)
    die_sql(db, "prep seed");
  exec_sql(db, "BEGIN;");
  for (int i = 1; i <= 100; i++) {
    const char *tag = (i % 5 == 0) ? "mars" : "earth";
    blob1k[0] = (uint8_t)i;
    sqlite3_bind_int64(ins, 1, i);
    sqlite3_bind_text(ins, 2, tag, -1, SQLITE_STATIC);
    sqlite3_bind_blob(ins, 3, blob1k, (int)sizeof(blob1k), SQLITE_STATIC);
    if (sqlite3_step(ins) != SQLITE_DONE) die_sql(db, "seed step");
    sqlite3_reset(ins);
  }
  sqlite3_bind_int64(ins, 1, 1000);
  sqlite3_bind_text(ins, 2, "blob4k", -1, SQLITE_STATIC);
  sqlite3_bind_blob(ins, 3, blob4k, (int)sizeof(blob4k), SQLITE_STATIC);
  if (sqlite3_step(ins) != SQLITE_DONE) die_sql(db, "seed 4k");
  sqlite3_finalize(ins);
  exec_sql(db, "COMMIT;");

  double *arr = (double *)malloc((size_t)samples * sizeof(double));
  if (!arr) die_msg(3, "out of memory");

  /* 1. Hot 4 KiB read (batch 500, prepared statement). */
  sqlite3_stmt *rd = NULL;
  if (sqlite3_prepare_v2(db, "SELECT data FROM objs WHERE id=?1;", -1, &rd, NULL) != SQLITE_OK)
    die_sql(db, "prep rd");
  uint64_t sink = 0;
  const int rd_batch = 500;
  for (int w = 0; w < 5; w++) {
    for (int i = 0; i < rd_batch; i++) {
      sqlite3_bind_int64(rd, 1, 1000);
      if (sqlite3_step(rd) != SQLITE_ROW) die_sql(db, "rd warm");
      const uint8_t *p = (const uint8_t *)sqlite3_column_blob(rd, 0);
      int len = sqlite3_column_bytes(rd, 0);
      sink += (uint64_t)len + (uint64_t)p[i & 4095];
      sqlite3_reset(rd);
    }
  }
  for (int s = 0; s < samples; s++) {
    uint64_t t0 = now_ns();
    for (int i = 0; i < rd_batch; i++) {
      sqlite3_bind_int64(rd, 1, 1000);
      if (sqlite3_step(rd) != SQLITE_ROW) die_sql(db, "rd step");
      const uint8_t *p = (const uint8_t *)sqlite3_column_blob(rd, 0);
      int len = sqlite3_column_bytes(rd, 0);
      sink += (uint64_t)len + (uint64_t)p[i & 4095];
      sqlite3_reset(rd);
    }
    arr[s] = (double)(now_ns() - t0) / (double)rd_batch;
  }
  sqlite3_finalize(rd);
  qsort(arr, (size_t)samples, sizeof(double), cmp_f64);
  out_p50[0] = pct(arr, samples, 1, 2);
  out_p99[0] = pct(arr, samples, 99, 100);
  out_sinks[0] = sink;

  /* The put table has no secondary index and holds only 1 KiB rows, matching the untagged AlienFS objects. */
  exec_sql(db, "CREATE TABLE puts (id INTEGER PRIMARY KEY, tag TEXT NOT NULL, data BLOB NOT NULL);");
  exec_sql(db, "INSERT INTO puts SELECT id, tag, data FROM objs WHERE id <= 100;");

  /* 2. Inline 1 KiB put (INSERT OR REPLACE; PUT_WARMUPS warm-ups, so every timed put replaces an existing row). */
  sqlite3_stmt *put = NULL;
  if (sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO puts(id, tag, data) VALUES(?1, 'put', ?2);", -1, &put, NULL) != SQLITE_OK)
    die_sql(db, "prep put");
  sink = 0;
  for (int w = 0; w < PUT_WARMUPS; w++) {
    blob1k[1] = (uint8_t)w;
    sqlite3_bind_int64(put, 1, 2000 + (w & 7));
    sqlite3_bind_blob(put, 2, blob1k, (int)sizeof(blob1k), SQLITE_STATIC);
    if (sqlite3_step(put) != SQLITE_DONE) die_sql(db, "put warm");
    sqlite3_reset(put);
  }
  for (int s = 0; s < samples; s++) {
    uint64_t t0 = now_ns();
    blob1k[1] = (uint8_t)s;
    sqlite3_bind_int64(put, 1, 2000 + (s & 7));
    sqlite3_bind_blob(put, 2, blob1k, (int)sizeof(blob1k), SQLITE_STATIC);
    if (sqlite3_step(put) != SQLITE_DONE) die_sql(db, "put step");
    sqlite3_reset(put);
    arr[s] = (double)(now_ns() - t0);
    sink += (uint64_t)(s + 1);
  }
  sqlite3_finalize(put);
  qsort(arr, (size_t)samples, sizeof(double), cmp_f64);
  out_p50[1] = pct(arr, samples, 1, 2);
  out_p99[1] = pct(arr, samples, 99, 100);
  out_sinks[1] = sink;

  /* 3. Atomic 100-object point-in-time snapshot (SQLite3 table copy inside a transaction, then delete). */
  sqlite3_stmt *sn_ins = NULL, *sn_del = NULL;
  if (sqlite3_prepare_v2(db, "INSERT INTO snaps(snap_id, obj_id, tag, data) SELECT ?1, id, tag, data FROM objs WHERE id <= 100;", -1, &sn_ins, NULL) != SQLITE_OK)
    die_sql(db, "prep snap ins");
  if (sqlite3_prepare_v2(db, "DELETE FROM snaps WHERE snap_id=?1;", -1, &sn_del, NULL) != SQLITE_OK)
    die_sql(db, "prep snap del");
  sink = 0;
  for (int w = 0; w < 5; w++) {
    sqlite3_bind_int64(sn_ins, 1, w + 1);
    if (sqlite3_step(sn_ins) != SQLITE_DONE) die_sql(db, "snap warm");
    sqlite3_reset(sn_ins);
    sqlite3_bind_int64(sn_del, 1, w + 1);
    if (sqlite3_step(sn_del) != SQLITE_DONE) die_sql(db, "snap del warm");
    sqlite3_reset(sn_del);
  }
  for (int s = 0; s < samples; s++) {
    uint64_t t0 = now_ns();
    sqlite3_bind_int64(sn_ins, 1, s + 100);
    if (sqlite3_step(sn_ins) != SQLITE_DONE) die_sql(db, "snap step");
    sqlite3_reset(sn_ins);
    arr[s] = (double)(now_ns() - t0);
    sink += (uint64_t)sqlite3_changes(db);
    sqlite3_bind_int64(sn_del, 1, s + 100);
    if (sqlite3_step(sn_del) != SQLITE_DONE) die_sql(db, "snap del");
    sqlite3_reset(sn_del);
  }
  sqlite3_finalize(sn_ins);
  sqlite3_finalize(sn_del);
  qsort(arr, (size_t)samples, sizeof(double), cmp_f64);
  out_p50[2] = pct(arr, samples, 1, 2);
  out_p99[2] = pct(arr, samples, 99, 100);
  out_sinks[2] = sink;

  /* 4. Indexed tag query over 100 objects (returns 20 matching rows, batch 200). */
  sqlite3_stmt *q = NULL;
  if (sqlite3_prepare_v2(db, "SELECT id FROM objs WHERE tag='mars' ORDER BY id ASC;", -1, &q, NULL) != SQLITE_OK)
    die_sql(db, "prep query");
  sink = 0;
  const int q_batch = 200;
  for (int w = 0; w < 5; w++) {
    for (int i = 0; i < q_batch; i++) {
      int cnt = 0;
      while (sqlite3_step(q) == SQLITE_ROW) { sink += (uint64_t)sqlite3_column_int64(q, 0); cnt++; }
      if (cnt != 20) die_msg(4, "query_tag_100obj row count mismatch (warm)");
      sqlite3_reset(q);
    }
  }
  for (int s = 0; s < samples; s++) {
    uint64_t t0 = now_ns();
    for (int i = 0; i < q_batch; i++) {
      int cnt = 0;
      while (sqlite3_step(q) == SQLITE_ROW) { sink += (uint64_t)sqlite3_column_int64(q, 0); cnt++; }
      if (cnt != 20) die_msg(4, "query_tag_100obj row count mismatch");
      sqlite3_reset(q);
    }
    arr[s] = (double)(now_ns() - t0) / (double)q_batch;
  }
  sqlite3_finalize(q);
  qsort(arr, (size_t)samples, sizeof(double), cmp_f64);
  out_p50[3] = pct(arr, samples, 1, 2);
  out_p99[3] = pct(arr, samples, 99, 100);
  out_sinks[3] = sink;

  free(arr);
  sqlite3_close(db);
}

static void run_sqlite_wal_bench(int samples, double *put_p50, double *put_p99,
                                 double *wsnap_p50, double *wsnap_p99,
                                 double *rep_p50, double *rep_p99,
                                 uint64_t *sinks, const char **wal_kind_out) {
  char tmpl_shm[] = "/dev/shm/afs_sqlite_wal_XXXXXX";
  char tmpl_tmp[] = "/tmp/afs_sqlite_wal_XXXXXX";
  char *dir = NULL;
  if (access("/dev/shm", W_OK | X_OK) == 0) {
    dir = mkdtemp(tmpl_shm);
    if (dir) *wal_kind_out = "tmpfs";
  }
  if (!dir) {
    dir = mkdtemp(tmpl_tmp);
    if (!dir) die_msg(5, "mkdtemp failed");
    *wal_kind_out = "disk";
  }
  snprintf(g_wal_dir, sizeof(g_wal_dir), "%s", dir);
  snprintf(g_wal_db, sizeof(g_wal_db), "%s/bench.db", dir);
  atexit(cleanup_wal_dir);

  sqlite3 *db = NULL;
  if (sqlite3_open(g_wal_db, &db) != SQLITE_OK) die_sql(db, "open wal");
  exec_sql(db, "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;");
  exec_sql(db, "CREATE TABLE objs (id INTEGER PRIMARY KEY, tag TEXT NOT NULL, data BLOB NOT NULL);");

  uint8_t blob1k[1024];
  fill_payload(blob1k, sizeof(blob1k), 91);

  sqlite3_stmt *ins = NULL;
  if (sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO objs(id, tag, data) VALUES(?1, 'wal', ?2);", -1, &ins, NULL) != SQLITE_OK)
    die_sql(db, "prep wal ins");
  for (int i = 1; i <= 100; i++) {
    blob1k[0] = (uint8_t)i;
    sqlite3_bind_int64(ins, 1, i);
    sqlite3_bind_blob(ins, 2, blob1k, (int)sizeof(blob1k), SQLITE_STATIC);
    if (sqlite3_step(ins) != SQLITE_DONE) die_sql(db, "wal seed");
    sqlite3_reset(ins);
  }

  double *arr = (double *)malloc((size_t)samples * sizeof(double));
  if (!arr) die_msg(3, "out of memory (wal)");

  /* WAL synchronous=NORMAL 1 KiB replacement put, PUT_WARMUPS warm-ups as above (no per-commit fsync; page-cache/tmpfs syscall overhead). */
  uint64_t sink = 0;
  for (int w = 0; w < PUT_WARMUPS; w++) {
    blob1k[2] = (uint8_t)w;
    sqlite3_bind_int64(ins, 1, 500 + (w & 7));
    sqlite3_bind_blob(ins, 2, blob1k, (int)sizeof(blob1k), SQLITE_STATIC);
    if (sqlite3_step(ins) != SQLITE_DONE) die_sql(db, "wal put warm");
    sqlite3_reset(ins);
  }
  for (int s = 0; s < samples; s++) {
    uint64_t t0 = now_ns();
    blob1k[2] = (uint8_t)s;
    sqlite3_bind_int64(ins, 1, 500 + (s & 7));
    sqlite3_bind_blob(ins, 2, blob1k, (int)sizeof(blob1k), SQLITE_STATIC);
    if (sqlite3_step(ins) != SQLITE_DONE) die_sql(db, "wal put");
    sqlite3_reset(ins);
    arr[s] = (double)(now_ns() - t0);
    sink += (uint64_t)(s + 1);
  }
  sqlite3_finalize(ins);
  qsort(arr, (size_t)samples, sizeof(double), cmp_f64);
  *put_p50 = pct(arr, samples, 1, 2);
  *put_p99 = pct(arr, samples, 99, 100);
  sinks[0] = sink;

  /* Restore the 100-row population: the put benchmark above added 8 ids. */
  exec_sql(db, "DELETE FROM objs WHERE id > 100;");

  /* Minimal prepared O(1) WAL point-in-time read-mark snapshot (prepared BEGIN / SELECT 1 LIMIT 1 / COMMIT; batch 200). */
  sqlite3_stmt *st_beg = NULL, *st_com = NULL, *st_w1 = NULL;
  if (sqlite3_prepare_v2(db, "BEGIN;", -1, &st_beg, NULL) != SQLITE_OK) die_sql(db, "prep begin");
  if (sqlite3_prepare_v2(db, "COMMIT;", -1, &st_com, NULL) != SQLITE_OK) die_sql(db, "prep commit");
  if (sqlite3_prepare_v2(db, "SELECT 1 FROM objs LIMIT 1;", -1, &st_w1, NULL) != SQLITE_OK)
    die_sql(db, "prep w1");
  sink = 0;
  const int ws_batch = 200;
  for (int w = 0; w < 5; w++) {
    for (int i = 0; i < ws_batch; i++) {
      if (sqlite3_step(st_beg) != SQLITE_DONE) die_sql(db, "beg warm");
      sqlite3_reset(st_beg);
      if (sqlite3_step(st_w1) != SQLITE_ROW) die_sql(db, "w1 warm");
      if (sqlite3_column_int(st_w1, 0) != 1) die_msg(7, "wsnap value mismatch (warm)");
      sqlite3_reset(st_w1);
      if (sqlite3_step(st_com) != SQLITE_DONE) die_sql(db, "com warm");
      sqlite3_reset(st_com);
    }
  }
  for (int s = 0; s < samples; s++) {
    uint64_t t0 = now_ns();
    for (int i = 0; i < ws_batch; i++) {
      if (sqlite3_step(st_beg) != SQLITE_DONE) die_sql(db, "beg");
      sqlite3_reset(st_beg);
      if (sqlite3_step(st_w1) != SQLITE_ROW) die_sql(db, "w1");
      int v = sqlite3_column_int(st_w1, 0);
      if (v != 1) die_msg(7, "wsnap value mismatch");
      sink += (uint64_t)v;
      sqlite3_reset(st_w1);
      if (sqlite3_step(st_com) != SQLITE_DONE) die_sql(db, "com");
      sqlite3_reset(st_com);
    }
    arr[s] = (double)(now_ns() - t0) / (double)ws_batch;
  }
  sqlite3_finalize(st_w1);
  sqlite3_finalize(st_com);
  sqlite3_finalize(st_beg);
  sqlite3_close(db);
  qsort(arr, (size_t)samples, sizeof(double), cmp_f64);
  *wsnap_p50 = pct(arr, samples, 1, 2);
  *wsnap_p99 = pct(arr, samples, 99, 100);
  sinks[2] = sink;

  /* Reopen + PRAGMA integrity_check + scan 100 x 1 KiB rows (full sample count; post-close checkpointed DB). */
  sink = 0;
  for (int s = 0; s < samples; s++) {
    uint64_t t0 = now_ns();
    sqlite3 *db2 = NULL;
    if (sqlite3_open(g_wal_db, &db2) != SQLITE_OK) die_sql(db2, "reopen");
    sqlite3_stmt *chk = NULL;
    if (sqlite3_prepare_v2(db2, "PRAGMA integrity_check;", -1, &chk, NULL) != SQLITE_OK) die_sql(db2, "ic");
    if (sqlite3_step(chk) != SQLITE_ROW) die_sql(db2, "ic step");
    sqlite3_finalize(chk);
    sqlite3_stmt *sc = NULL;
    if (sqlite3_prepare_v2(db2, "SELECT id, length(data) FROM objs WHERE id <= 100;", -1, &sc, NULL) != SQLITE_OK) die_sql(db2, "sc");
    int cnt = 0;
    while (sqlite3_step(sc) == SQLITE_ROW) { sink += (uint64_t)sqlite3_column_int64(sc, 1); cnt++; }
    if (cnt != 100) die_msg(6, "reopen row count mismatch");
    sqlite3_finalize(sc);
    sqlite3_close(db2);
    arr[s] = (double)(now_ns() - t0);
  }
  qsort(arr, (size_t)samples, sizeof(double), cmp_f64);
  *rep_p50 = pct(arr, samples, 1, 2);
  *rep_p99 = pct(arr, samples, 99, 100);
  sinks[1] = sink;

  free(arr);
  cleanup_wal_dir();
}

int main(int argc, char **argv) {
  int samples = 100;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--samples") == 0 && i + 1 < argc) {
      samples = atoi(argv[++i]);
      if (samples < 20) samples = 20;
    }
  }
  double m_p50[4], m_p99[4];
  uint64_t m_sinks[4];
  run_sqlite_mem_bench(samples, m_p50, m_p99, m_sinks);
  double w_put_p50 = 0, w_put_p99 = 0, w_snap_p50 = 0, w_snap_p99 = 0, w_rep_p50 = 0, w_rep_p99 = 0;
  uint64_t w_sinks[3];
  const char *wal_kind = "disk";
  run_sqlite_wal_bench(samples, &w_put_p50, &w_put_p99, &w_snap_p50, &w_snap_p99, &w_rep_p50, &w_rep_p99, w_sinks, &wal_kind);

  printf("{\"schema\":\"alienfs-rivals-sqlite3-v1\",\"sqlite3_version\":\"%s\",\"samples\":%d,"
         "\"wal_dir_kind\":\"%s\","
         "\"sqlite3_mem\":{"
         "\"hot_read_4k\":{\"p50_ns\":%.2f,\"p99_ns\":%.2f,\"sink\":%llu},"
         "\"inline_put_1k\":{\"p50_ns\":%.2f,\"p99_ns\":%.2f,\"sink\":%llu},"
         "\"snapshot_100obj_table_copy\":{\"p50_ns\":%.2f,\"p99_ns\":%.2f,\"sink\":%llu},"
         "\"query_tag_100obj\":{\"p50_ns\":%.2f,\"p99_ns\":%.2f,\"sink\":%llu}"
         "},\"sqlite3_wal_sync_normal\":{"
         "\"inline_put_1k\":{\"p50_ns\":%.2f,\"p99_ns\":%.2f,\"sink\":%llu},"
         "\"wal_read_snapshot_100obj\":{\"p50_ns\":%.2f,\"p99_ns\":%.2f,\"sink\":%llu},"
         "\"cold_reopen_100x1k\":{\"p50_ns\":%.2f,\"p99_ns\":%.2f,\"sink\":%llu}"
         "}}\n",
         sqlite3_libversion(), samples, wal_kind,
         m_p50[0], m_p99[0], (unsigned long long)m_sinks[0],
         m_p50[1], m_p99[1], (unsigned long long)m_sinks[1],
         m_p50[2], m_p99[2], (unsigned long long)m_sinks[2],
         m_p50[3], m_p99[3], (unsigned long long)m_sinks[3],
         w_put_p50, w_put_p99, (unsigned long long)w_sinks[0],
         w_snap_p50, w_snap_p99, (unsigned long long)w_sinks[2],
         w_rep_p50, w_rep_p99, (unsigned long long)w_sinks[1]);
  return 0;
}
