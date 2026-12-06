/*
 * bench/db/bench_fts_oss.c -- SQLite 3.46.1 FTS5 + JSON Head-to-Head Baseline
 * Build: gcc -O3 bench/db/bench_fts_oss.c /usr/lib64/libsqlite3.so.0.8.6 -o /tmp/bench_fts_oss
 * Run:   taskset -c 6 /tmp/bench_fts_oss
 */

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;

#define SQLITE_OK 0
#define SQLITE_ROW 100
#define SQLITE_DONE 101
#define SQLITE_STATIC ((void (*)(void *))0)
#define SQLITE_TRANSIENT ((void (*)(void *))-1)

extern const char *sqlite3_libversion(void);
extern int sqlite3_open(const char *filename, sqlite3 **ppDb);
extern int sqlite3_close(sqlite3 *db);
extern int sqlite3_exec(sqlite3 *db, const char *sql,
                        int (*cb)(void *, int, char **, char **), void *arg,
                        char **errmsg);
extern int sqlite3_prepare_v2(sqlite3 *db, const char *zSql, int nByte,
                              sqlite3_stmt **ppStmt, const char **pzTail);
extern int sqlite3_bind_text(sqlite3_stmt *stmt, int idx, const char *val,
                             int n, void (*dtor)(void *));
extern int sqlite3_bind_int64(sqlite3_stmt *stmt, int idx, int64_t val);
extern int sqlite3_step(sqlite3_stmt *stmt);
extern int sqlite3_reset(sqlite3_stmt *stmt);
extern int sqlite3_finalize(sqlite3_stmt *stmt);
extern int64_t sqlite3_column_int64(sqlite3_stmt *stmt, int iCol);
extern const char *sqlite3_errmsg(sqlite3 *db);

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

static inline uint32_t lcg_next(uint32_t st) {
  return (uint32_t)(((uint64_t)st * 1103515245ULL + 12345ULL) & 0x3fffffffULL);
}

static const char *SYLL[16] = {
    "al", "en", "db", "or", "in", "ar", "te", "st",
    "qu", "ry", "vx", "pk", "tr", "ix", "lo", "gm"};

static char VOCAB[5000][16];

static void init_vocab(void) {
  for (int w = 0; w < 5000; w++) {
    int s1 = w & 15;
    int s2 = (w >> 4) & 15;
    int c0 = 'a' + (w % 26);
    int c1 = 'a' + ((w / 26) % 26);
    int c2 = 'a' + ((w / 676) % 26);
    snprintf(VOCAB[w], sizeof(VOCAB[w]), "%s%s%c%c%c", SYLL[s1], SYLL[s2], c0, c1, c2);
  }
}

static char **gen_corpus(int ndocs) {
  char **docs = (char **)malloc((size_t)ndocs * sizeof(char *));
  uint32_t st = 1234567;
  char buf[2048];
  for (int d = 0; d < ndocs; d++) {
    st = lcg_next(st);
    int wcnt = 40 + (int)(st % 41);
    int pos = 0;
    for (int i = 0; i < wcnt; i++) {
      st = lcg_next(st);
      uint64_t u = st & 16383ULL;
      int w = (int)((((u * u) >> 14) * 5000ULL) >> 14);
      if (w >= 5000) w = 4999;
      if (i > 0) buf[pos++] = ' ';
      const char *word = VOCAB[w];
      int wl = (int)strlen(word);
      memcpy(buf + pos, word, (size_t)wl);
      pos += wl;
    }
    buf[pos] = '\0';
    docs[d] = (char *)malloc((size_t)pos + 1);
    memcpy(docs[d], buf, (size_t)pos + 1);
  }
  return docs;
}

static int cmp_double(const void *a, const void *b) {
  double da = *(const double *)a;
  double db = *(const double *)b;
  return (da < db) ? -1 : (da > db) ? 1 : 0;
}

static double median5(double v[5]) {
  qsort(v, 5, sizeof(double), cmp_double);
  return v[2];
}

int main(void) {
  const int NDOCS = 20000;
  const int NQ = 500;
  const int NJDOCS = 10000;
  const int NJQ = 1000;

  init_vocab();
  char **docs = gen_corpus(NDOCS);

  printf("=== SQLite %s FTS5 + JSON Benchmark (20k FTS docs, 5-run median) ===\n",
         sqlite3_libversion());

  double build_ms[5], q1_ms[5], q2_ms[5], q3_ms[5], jbuild_ms[5], jq_ms[5];
  double jidx_build_ms[5], jidx_q_ms[5];
  int64_t sink = 0;

  for (int run = 0; run < 5; run++) {
    sqlite3 *db = NULL;
    char *err = NULL;
    if (sqlite3_open(":memory:", &db) != SQLITE_OK) {
      fprintf(stderr, "open failed\n");
      return 1;
    }
    sqlite3_exec(db, "PRAGMA synchronous=OFF; PRAGMA journal_mode=OFF;", NULL, NULL, &err);
    sqlite3_exec(db, "CREATE VIRTUAL TABLE docs USING fts5(body);", NULL, NULL, &err);

    double t0 = now_ms();
    sqlite3_exec(db, "BEGIN;", NULL, NULL, &err);
    sqlite3_stmt *ins = NULL;
    sqlite3_prepare_v2(db, "INSERT INTO docs(rowid, body) VALUES(?, ?);", -1, &ins, NULL);
    for (int d = 0; d < NDOCS; d++) {
      sqlite3_bind_int64(ins, 1, d);
      sqlite3_bind_text(ins, 2, docs[d], -1, SQLITE_STATIC);
      sqlite3_step(ins);
      sqlite3_reset(ins);
    }
    sqlite3_finalize(ins);
    sqlite3_exec(db, "COMMIT;", NULL, NULL, &err);
    build_ms[run] = now_ms() - t0;

    sqlite3_stmt *qstmt = NULL;
    sqlite3_prepare_v2(
        db,
        "SELECT rowid FROM docs WHERE docs MATCH ? ORDER BY bm25(docs) LIMIT 10;",
        -1, &qstmt, NULL);

    /* 1-term BM25 Top-10 */
    char qbuf[128];
    t0 = now_ms();
    for (int q = 0; q < NQ; q++) {
      int w = (q * 7 + 50) % 4000;
      sqlite3_bind_text(qstmt, 1, VOCAB[w], -1, SQLITE_STATIC);
      while (sqlite3_step(qstmt) == SQLITE_ROW) {
        sink += sqlite3_column_int64(qstmt, 0);
      }
      sqlite3_reset(qstmt);
    }
    q1_ms[run] = now_ms() - t0;

    /* 2-term AND BM25 Top-10 */
    t0 = now_ms();
    for (int q = 0; q < NQ; q++) {
      int w1 = (q * 5 + 10) % 1500;
      int w2 = (q * 11 + 30) % 2500;
      snprintf(qbuf, sizeof(qbuf), "%s AND %s", VOCAB[w1], VOCAB[w2]);
      sqlite3_bind_text(qstmt, 1, qbuf, -1, SQLITE_STATIC);
      while (sqlite3_step(qstmt) == SQLITE_ROW) {
        sink += sqlite3_column_int64(qstmt, 0);
      }
      sqlite3_reset(qstmt);
    }
    q2_ms[run] = now_ms() - t0;

    /* 3-term OR BM25 Top-10 */
    t0 = now_ms();
    for (int q = 0; q < NQ; q++) {
      int w1 = (q * 7 + 20) % 3000;
      int w2 = (q * 13 + 100) % 3500;
      int w3 = (q * 17 + 200) % 4000;
      snprintf(qbuf, sizeof(qbuf), "%s OR %s OR %s", VOCAB[w1], VOCAB[w2], VOCAB[w3]);
      sqlite3_bind_text(qstmt, 1, qbuf, -1, SQLITE_STATIC);
      while (sqlite3_step(qstmt) == SQLITE_ROW) {
        sink += sqlite3_column_int64(qstmt, 0);
      }
      sqlite3_reset(qstmt);
    }
    q3_ms[run] = now_ms() - t0;
    sqlite3_finalize(qstmt);

    /* JSON table + json_extract containment queries */
    sqlite3_exec(db, "CREATE TABLE jdocs(id INTEGER PRIMARY KEY, doc TEXT);", NULL, NULL, &err);
    char jbuf[256];
    t0 = now_ms();
    sqlite3_exec(db, "BEGIN;", NULL, NULL, &err);
    sqlite3_stmt *jins = NULL;
    sqlite3_prepare_v2(db, "INSERT INTO jdocs(id, doc) VALUES(?, ?);", -1, &jins, NULL);
    for (int d = 0; d < NJDOCS; d++) {
      snprintf(jbuf, sizeof(jbuf),
               "{\"id\":%d,\"category\":\"cat_%d\",\"region\":\"reg_%d\","
               "\"active\":%s,\"score\":%d,\"tags\":[\"t_%d\",\"t_%d\"],"
               "\"meta\":{\"tier\":%d,\"owner\":\"u_%d\"}}",
               d, d % 50, d % 20, (d & 1) ? "true" : "false", (d * 7) % 1000,
               d % 100, (d * 3 + 7) % 100, d % 5, d % 200);
      sqlite3_bind_int64(jins, 1, d);
      sqlite3_bind_text(jins, 2, jbuf, -1, SQLITE_TRANSIENT);
      sqlite3_step(jins);
      sqlite3_reset(jins);
    }
    sqlite3_finalize(jins);
    sqlite3_exec(db, "COMMIT;", NULL, NULL, &err);
    jbuild_ms[run] = now_ms() - t0;

    sqlite3_stmt *jq = NULL;
    sqlite3_prepare_v2(
        db,
        "SELECT id FROM jdocs WHERE json_extract(doc,'$.category')=? "
        "AND json_extract(doc,'$.region')=? AND json_extract(doc,'$.meta.tier')=?;",
        -1, &jq, NULL);
    char cbuf[32], rbuf[32];
    t0 = now_ms();
    for (int q = 0; q < NJQ; q++) {
      snprintf(cbuf, sizeof(cbuf), "cat_%d", q % 50);
      snprintf(rbuf, sizeof(rbuf), "reg_%d", q % 20);
      sqlite3_bind_text(jq, 1, cbuf, -1, SQLITE_STATIC);
      sqlite3_bind_text(jq, 2, rbuf, -1, SQLITE_STATIC);
      sqlite3_bind_int64(jq, 3, q % 5);
      while (sqlite3_step(jq) == SQLITE_ROW) {
        sink += sqlite3_column_int64(jq, 0);
      }
      sqlite3_reset(jq);
    }
    jq_ms[run] = now_ms() - t0;
    sqlite3_finalize(jq);

    /* Expression-indexed SQLite JSON arm */
    t0 = now_ms();
    sqlite3_exec(
        db,
        "CREATE INDEX idx_jdocs_cat_reg_tier ON jdocs("
        "json_extract(doc,'$.category'),"
        "json_extract(doc,'$.region'),"
        "json_extract(doc,'$.meta.tier'));",
        NULL, NULL, &err);
    jidx_build_ms[run] = now_ms() - t0;

    sqlite3_stmt *jq_idx = NULL;
    sqlite3_prepare_v2(
        db,
        "SELECT id FROM jdocs WHERE json_extract(doc,'$.category')=? "
        "AND json_extract(doc,'$.region')=? AND json_extract(doc,'$.meta.tier')=?;",
        -1, &jq_idx, NULL);
    t0 = now_ms();
    for (int q = 0; q < NJQ; q++) {
      snprintf(cbuf, sizeof(cbuf), "cat_%d", q % 50);
      snprintf(rbuf, sizeof(rbuf), "reg_%d", q % 20);
      sqlite3_bind_text(jq_idx, 1, cbuf, -1, SQLITE_STATIC);
      sqlite3_bind_text(jq_idx, 2, rbuf, -1, SQLITE_STATIC);
      sqlite3_bind_int64(jq_idx, 3, q % 5);
      while (sqlite3_step(jq_idx) == SQLITE_ROW) {
        sink += sqlite3_column_int64(jq_idx, 0);
      }
      sqlite3_reset(jq_idx);
    }
    jidx_q_ms[run] = now_ms() - t0;
    sqlite3_finalize(jq_idx);

    sqlite3_close(db);
  }

  double mb = median5(build_ms);
  double m1 = median5(q1_ms);
  double m2 = median5(q2_ms);
  double m3 = median5(q3_ms);
  double mjb = median5(jbuild_ms);
  double mjq = median5(jq_ms);
  double mjib = median5(jidx_build_ms);
  double mjiq = median5(jidx_q_ms);

  printf("FTS5 Build (20k docs):     %8.2f ms\n", mb);
  printf("1-term BM25 Top-10 (500q): %8.2f ms (%8.0f QPS, %.3f ms/q)\n",
         m1, NQ / (m1 / 1000.0), m1 / NQ);
  printf("2-term AND Top-10  (500q): %8.2f ms (%8.0f QPS, %.3f ms/q)\n",
         m2, NQ / (m2 / 1000.0), m2 / NQ);
  printf("3-term OR Top-10   (500q): %8.2f ms (%8.0f QPS, %.3f ms/q)\n",
         m3, NQ / (m3 / 1000.0), m3 / NQ);
  printf("JSON Load (10k docs):      %8.2f ms\n", mjb);
  printf("JSON Extract Unidx (1000q):%8.2f ms (%8.0f QPS, %.3f ms/q)\n",
         mjq, NJQ / (mjq / 1000.0), mjq / NJQ);
  printf("JSON Expr-Idx Build (10k): %8.2f ms\n", mjib);
  printf("JSON Expr-Idx Query(1000q):%8.2f ms (%8.0f QPS, %.3f ms/q)\n",
         mjiq, NJQ / (mjiq / 1000.0), mjiq / NJQ);
  printf("(sink=%lld)\n", (long long)sink);

  for (int d = 0; d < NDOCS; d++) free(docs[d]);
  free(docs);
  return 0;
}
