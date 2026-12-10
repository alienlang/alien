/* C libsqlite3 comparator for the SQL workload (:memory:, exact script execution). */
#define _GNU_SOURCE
#include <sqlite3.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    char *data;
    size_t len;
    size_t cap;
} Buf;

static void buf_grow(Buf *b, size_t need) {
    if (b->len + need <= b->cap) return;
    size_t ncap = b->cap ? b->cap * 2 : 32768;
    while (ncap < b->len + need) ncap *= 2;
    char *p = (char *)realloc(b->data, ncap);
    if (!p) { perror("realloc"); exit(1); }
    b->data = p;
    b->cap = ncap;
}

static void buf_push(Buf *b, const char *s, size_t n) {
    buf_grow(b, n);
    memcpy(b->data + b->len, s, n);
    b->len += n;
}

static void buf_push_c(Buf *b, char c) {
    buf_grow(b, 1);
    b->data[b->len++] = c;
}

static char *read_all(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); exit(1); }
    if (fseek(f, 0, SEEK_END) != 0) { perror("fseek"); exit(1); }
    long sz = ftell(f);
    if (sz < 0) { perror("ftell"); exit(1); }
    rewind(f);
    char *buf = (char *)malloc((size_t)sz + 1);
    if (!buf) { perror("malloc"); exit(1); }
    if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) { perror("fread"); exit(1); }
    buf[sz] = '\0';
    fclose(f);
    *out_len = (size_t)sz;
    return buf;
}

static void emit_result(const char *buf, size_t len, const char *verify_path) {
    if (verify_path) {
        FILE *f = fopen(verify_path, "wb");
        if (!f) { perror(verify_path); exit(1); }
        if (len > 0 && fwrite(buf, 1, len, f) != len) { perror("fwrite"); exit(1); }
        if (fclose(f) != 0) { perror("fclose"); exit(1); }
        return;
    }
    if (len == 0) { fputs("empty output\n", stderr); exit(1); }
    static const char hex[] = "0123456789abcdef";
    char sample[129];
    for (int i = 0; i < 64; i++) {
        size_t idx = (size_t)i * (len - 1) / 63;
        unsigned char c = (unsigned char)buf[idx];
        sample[2 * i] = hex[c >> 4];
        sample[2 * i + 1] = hex[c & 15];
    }
    sample[128] = '\0';
    printf("%zu:%s\n", len, sample);
}

int main(int argc, char **argv) {
    if (argc < 3 || strcmp(argv[1], "sql") != 0) {
        fputs("usage: bench_sql sql DIR [VERIFY_PATH]\n", stderr);
        return 1;
    }
    char path[4096];
    snprintf(path, sizeof(path), "%s/sql.sql", argv[2]);
    size_t sql_len = 0;
    char *script = read_all(path, &sql_len);

    sqlite3 *db = NULL;
    if (sqlite3_open(":memory:", &db) != SQLITE_OK) {
        fprintf(stderr, "sqlite3_open failed\n");
        return 1;
    }

    Buf out = {NULL, 0, 0};
    const char *p = script;
    const char *end = script + sql_len;
    while (p < end) {
        while (p < end && (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r' || *p == ';')) p++;
        if (p >= end) break;
        sqlite3_stmt *stmt = NULL;
        const char *tail = NULL;
        int rc = sqlite3_prepare_v2(db, p, (int)(end - p), &stmt, &tail);
        if (rc != SQLITE_OK) {
            fprintf(stderr, "sqlite3_prepare_v2: %s\n", sqlite3_errmsg(db));
            return 1;
        }
        if (stmt) {
            int ncols = sqlite3_column_count(stmt);
            if (ncols > 0) {
                buf_push(&out, "# ", 2);
                for (int c = 0; c < ncols; c++) {
                    if (c > 0) buf_push_c(&out, '\t');
                    const char *cn = sqlite3_column_name(stmt, c);
                    if (cn) buf_push(&out, cn, strlen(cn));
                }
                buf_push_c(&out, '\n');
            }
            while ((rc = sqlite3_step(stmt)) == SQLITE_ROW) {
                for (int c = 0; c < ncols; c++) {
                    if (c > 0) buf_push_c(&out, '\t');
                    int t = sqlite3_column_type(stmt, c);
                    if (t == SQLITE_NULL) {
                        buf_push(&out, "NULL", 4);
                    } else {
                        const unsigned char *txt = sqlite3_column_text(stmt, c);
                        int n = sqlite3_column_bytes(stmt, c);
                        if (txt && n > 0) buf_push(&out, (const char *)txt, (size_t)n);
                    }
                }
                buf_push_c(&out, '\n');
            }
            if (rc != SQLITE_DONE) {
                fprintf(stderr, "sqlite3_step: %s\n", sqlite3_errmsg(db));
                return 1;
            }
            sqlite3_finalize(stmt);
        }
        p = tail ? tail : end;
    }

    emit_result(out.data, out.len, argc > 3 ? argv[3] : NULL);
    sqlite3_close(db);
    free(out.data);
    free(script);
    return 0;
}
