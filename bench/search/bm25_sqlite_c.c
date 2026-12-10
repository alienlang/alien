/* bench/search/bm25_sqlite_c.c -- Direct C SQLite3 FTS5 bm25() benchmark arm (50k docs, 1k queries). */
#include <sqlite3.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

static char **read_lines(const char *path, size_t *out_n, char **out_buf) {
  FILE *f = fopen(path, "rb");
  if (!f) { perror(path); exit(1); }
  fseek(f, 0, SEEK_END);
  long sz = ftell(f);
  fseek(f, 0, SEEK_SET);
  char *buf = (char *)malloc((size_t)sz + 1);
  if (fread(buf, 1, (size_t)sz, f) != (size_t)sz) { perror("fread"); exit(1); }
  buf[sz] = '\0';
  fclose(f);
  size_t cap = 1024, n = 0;
  char **lines = (char **)malloc(cap * sizeof(char *));
  char *p = buf;
  while (*p) {
    char *nl = strchr(p, '\n');
    if (nl) *nl = '\0';
    if (*p) {
      if (n == cap) { cap *= 2; lines = (char **)realloc(lines, cap * sizeof(char *)); }
      lines[n++] = p;
    }
    if (!nl) break;
    p = nl + 1;
  }
  *out_n = n;
  *out_buf = buf;
  return lines;
}

static uint64_t mix60(uint64_t h, uint64_t x) {
  return ((h ^ (x & 0xffffffffULL)) * 1099511628211ULL) & 0x0fffffffffffffffULL;
}

int main(int argc, char **argv) {
  const char *dir = (argc > 1) ? argv[1] : "/tmp/alien_search_bench";
  char pdocs[512], pqs[512];
  snprintf(pdocs, sizeof(pdocs), "%s/bm25_docs.txt", dir);
  snprintf(pqs, sizeof(pqs), "%s/bm25_queries.txt", dir);
  size_t nd = 0, nq = 0;
  char *docs_buf = NULL, *qs_buf = NULL;
  char **docs = read_lines(pdocs, &nd, &docs_buf);
  char **qs = read_lines(pqs, &nq, &qs_buf);

  /* Pre-format FTS5 OR queries outside query timer */
  char **fts_qs = (char **)malloc(nq * sizeof(char *));
  for (size_t i = 0; i < nq; i++) {
    size_t l = strlen(qs[i]);
    char *o = (char *)malloc(l * 4 + 16);
    char *dst = o;
    const char *s = qs[i];
    int first = 1;
    while (*s) {
      while (*s == ' ') s++;
      if (!*s) break;
      if (!first) { memcpy(dst, " OR ", 4); dst += 4; }
      first = 0;
      while (*s && *s != ' ') *dst++ = *s++;
    }
    *dst = '\0';
    fts_qs[i] = o;
  }

  sqlite3 *db = NULL;
  if (sqlite3_open(":memory:", &db) != SQLITE_OK) { fprintf(stderr, "open fail\n"); return 1; }

  double t0 = now_ms();
  sqlite3_exec(db, "CREATE VIRTUAL TABLE docs USING fts5(body)", NULL, NULL, NULL);
  sqlite3_exec(db, "BEGIN", NULL, NULL, NULL);
  sqlite3_stmt *ins = NULL;
  sqlite3_prepare_v2(db, "INSERT INTO docs(rowid, body) VALUES (?, ?)", -1, &ins, NULL);
  for (size_t i = 0; i < nd; i++) {
    sqlite3_bind_int64(ins, 1, (sqlite3_int64)i);
    sqlite3_bind_text(ins, 2, docs[i], -1, SQLITE_STATIC);
    sqlite3_step(ins);
    sqlite3_reset(ins);
  }
  sqlite3_finalize(ins);
  sqlite3_exec(db, "COMMIT", NULL, NULL, NULL);
  double t1 = now_ms();

  sqlite3_stmt *qst = NULL;
  sqlite3_prepare_v2(
      db,
      "SELECT rowid FROM docs WHERE docs MATCH ? ORDER BY bm25(docs) ASC, rowid ASC LIMIT 10",
      -1, &qst, NULL);
  uint64_t hits = 0, chk = 146959810393466560ULL;
  for (size_t i = 0; i < nq; i++) {
    sqlite3_bind_text(qst, 1, fts_qs[i], -1, SQLITE_STATIC);
    while (sqlite3_step(qst) == SQLITE_ROW) {
      uint64_t id = (uint64_t)sqlite3_column_int64(qst, 0);
      chk = mix60(chk, id);
      hits++;
    }
    sqlite3_reset(qst);
  }
  sqlite3_finalize(qst);
  double t2 = now_ms();

  double bms = t1 - t0, qms = t2 - t1;
  double qps = (qms > 0.0) ? ((double)nq * 1000.0 / qms) : 0.0;
  printf("RESULT arm=c_sqlite_fts5 build_ms=%.2f query_ms=%.2f qps=%.1f hits=%llu checksum=%llu\n",
         bms, qms, qps, (unsigned long long)hits, (unsigned long long)chk);
  sqlite3_close(db);
  for (size_t i = 0; i < nq; i++) free(fts_qs[i]);
  free(fts_qs);
  free(qs);
  free(qs_buf);
  free(docs);
  free(docs_buf);
  return 0;
}
