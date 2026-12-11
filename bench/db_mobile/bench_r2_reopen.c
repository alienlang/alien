/*
 * Matched 4-Arm Isolated-Process Reopen & Memory Benchmark for Runtime Request R2
 * (docs/ALIEN-EXT-BYTES-R2-DESIGN.md section 8.1).
 *
 * Arms:
 *   1. alien_mmap_on     : AlienDB Mobile R1 direct + POSIX mmap (mmap_enabled = true)
 *   2. alien_mmap_off    : AlienDB Mobile R1 direct (identical binary, mmap_enabled = false)
 *   3. sqlite3_mmap_0    : SQLite3 WAL (PRAGMA mmap_size = 0, PRAGMA cache_size = -2000)
 *   4. sqlite3_mmap_512m : SQLite3 WAL (PRAGMA mmap_size = 536870912, PRAGMA cache_size = -2000)
 *
 * Samples /proc/self/status (VmHWM, RssAnon, RssFile) at 3 fixed points in each fresh process:
 *   (1) after open, (2) after 1st point query, (3) after 100 matched point queries,
 * and computes an exact 64-bit FNV-1a parity hash across all 100 queries.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <sqlite3.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

typedef struct Buf {
    uint8_t *data;
    size_t len;
    size_t cap;
} Buf;

static void buf_init(Buf *b, size_t cap) {
    b->data = (uint8_t *)malloc(cap);
    b->len = 0u;
    b->cap = cap;
}

static void buf_free(Buf *b) {
    free(b->data);
    b->data = NULL;
    b->len = b->cap = 0u;
}

static void buf_put(Buf *b, const void *p, size_t n) {
    if (b->len + n > b->cap) {
        size_t nc = b->cap * 2u;
        while (nc < b->len + n) nc *= 2u;
        b->data = (uint8_t *)realloc(b->data, nc);
        b->cap = nc;
    }
    if (n > 0u) memcpy(b->data + b->len, p, n);
    b->len += n;
}

static void buf_u8(Buf *b, uint8_t v) { buf_put(b, &v, 1u); }
static void buf_u32(Buf *b, uint32_t v) { uint8_t t[4]; adm_put_le32(t, v); buf_put(b, t, 4u); }
static void buf_i64(Buf *b, int64_t v) { uint8_t t[8]; adm_put_le64(t, (uint64_t)v); buf_put(b, t, 8u); }
static void mv_bool(Buf *b, bool v) { buf_u8(b, v ? 2u : 1u); }
static void mv_int(Buf *b, int64_t v) { buf_u8(b, 3u); buf_i64(b, v); }
static void mv_real(Buf *b, double v) {
    uint64_t bits = 0u;
    memcpy(&bits, &v, 8u);
    buf_u8(b, 4u);
    buf_i64(b, (int64_t)bits);
}
static void mv_str(Buf *b, const char *s) { size_t n = strlen(s); buf_u8(b, 5u); buf_u32(b, (uint32_t)n); buf_put(b, s, n); }
static void mv_bytes(Buf *b, const void *p, size_t n) { buf_u8(b, 6u); buf_u32(b, (uint32_t)n); buf_put(b, p, n); }
static void mv_list(Buf *b, uint32_t n) { buf_u8(b, 7u); buf_u32(b, n); }

static void finish_admq(Buf *out, uint32_t op, const Buf *body) {
    out->len = 0u;
    uint32_t tot = (uint32_t)(16u + body->len + 4u);
    buf_put(out, "ADMQ", 4u);
    buf_u32(out, 1u);
    buf_u32(out, tot);
    buf_u32(out, op);
    buf_put(out, body->data, body->len);
    uint32_t crc = adm_crc32c(out->data, out->len);
    buf_u32(out, crc);
}

static double now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec / 1e6;
}

typedef struct MemSnap {
    uint64_t vm_hwm_kib;
    uint64_t rss_anon_kib;
    uint64_t rss_file_kib;
} MemSnap;

static MemSnap sample_proc_status(void) {
    MemSnap m = {0u, 0u, 0u};
#if defined(__APPLE__)
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0 && ru.ru_maxrss > 0) {
        m.vm_hwm_kib = (uint64_t)ru.ru_maxrss / 1024u;
    }
    return m;
#else
    FILE *fp = fopen("/proc/self/status", "r");
    if (fp == NULL) return m;
    char line[256];
    while (fgets(line, sizeof(line), fp) != NULL) {
        if (strncmp(line, "VmHWM:", 6u) == 0) {
            (void)sscanf(line + 6, "%" SCNu64, &m.vm_hwm_kib);
        } else if (strncmp(line, "RssAnon:", 8u) == 0) {
            (void)sscanf(line + 8, "%" SCNu64, &m.rss_anon_kib);
        } else if (strncmp(line, "RssFile:", 8u) == 0) {
            (void)sscanf(line + 8, "%" SCNu64, &m.rss_file_kib);
        }
    }
    fclose(fp);
    return m;
#endif
}

static uint64_t fnv1a_u64(uint64_t h, uint64_t v) {
    for (int i = 0; i < 8; i++) {
        h ^= (v >> (i * 8)) & 0xffu;
        h *= UINT64_C(1099511628211);
    }
    return h;
}

static uint64_t fnv1a_bytes(uint64_t h, const uint8_t *p, size_t n) {
    for (size_t i = 0u; i < n; i++) {
        h ^= (uint64_t)p[i];
        h *= UINT64_C(1099511628211);
    }
    return h;
}

static void make_row_body(int64_t pk, char *out, size_t cap) {
    snprintf(out, cap, "doc-%07" PRId64 "-quantum-mobile-segment-payload-text-%07" PRId64 "-end",
             pk, (int64_t)((pk * INT64_C(2654435761)) & INT64_C(0xfffffff)));
}

/* Parse adm_db_get_pk raw Mv body: [found:bool, [pk:int, [pk:int, body:str, score:int]]]. */
static bool parse_alien_row(const uint8_t *buf, size_t len, int64_t *out_pk, int64_t *out_score,
                            const uint8_t **out_body, size_t *out_blen) {
    size_t pos = 0u;
    if (pos + 5u > len || buf[pos] != 7u) return false;
    uint32_t n = adm_get_le32(buf + pos + 1u);
    pos += 5u;
    if (n != 2u || pos >= len || buf[pos] != 2u) return false;
    pos += 1u;
    /* Outer DbRow list: [pk:int, [col0, col1, col2]]. */
    if (pos + 5u > len || buf[pos] != 7u || adm_get_le32(buf + pos + 1u) != 2u) return false;
    pos += 5u;
    if (pos + 9u > len || buf[pos] != 3u) return false;
    pos += 9u;
    if (pos + 5u > len || buf[pos] != 7u) return false;
    uint32_t nc = adm_get_le32(buf + pos + 1u);
    pos += 5u;
    if (nc != 3u || pos + 9u > len || buf[pos] != 3u) return false;
    *out_pk = (int64_t)adm_get_le64(buf + pos + 1u);
    pos += 9u;
    if (pos + 5u > len || buf[pos] != 5u) return false;
    uint32_t slen = adm_get_le32(buf + pos + 1u);
    pos += 5u;
    if (pos + slen > len) return false;
    *out_body = buf + pos;
    *out_blen = (size_t)slen;
    pos += slen;
    if (pos + 9u > len || buf[pos] != 3u) return false;
    *out_score = (int64_t)adm_get_le64(buf + pos + 1u);
    return true;
}

/* Evict page cache for one regular file and verify residency via mincore(). Returns -1 on any error. */
static int64_t evict_one_file(const char *path) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) {
        close(fd);
        return -1;
    }
    if (st.st_size <= 0) {
        close(fd);
        return 0;
    }
#if defined(__APPLE__)
    /* Darwin lacks posix_fadvise(POSIX_FADV_DONTNEED); F_NOCACHE + msync(MS_INVALIDATE)
     * is best-effort and actual residual residency is reported honestly via mincore(). */
    (void)fsync(fd);
    (void)fcntl(fd, F_NOCACHE, 1);
#else
    (void)fdatasync(fd);
    if (posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED) != 0) {
        close(fd);
        return -1;
    }
#endif
    long pgsz = sysconf(_SC_PAGESIZE);
    size_t pg = (pgsz > 0) ? (size_t)pgsz : 4096u;
    size_t sz = (size_t)st.st_size;
    void *m = mmap(NULL, sz, PROT_READ, MAP_PRIVATE, fd, 0);
    if (m == MAP_FAILED) {
        close(fd);
        return -1;
    }
    size_t npg = (sz + pg - 1u) / pg;
#if defined(__APPLE__)
    (void)msync(m, sz, MS_INVALIDATE);
    char *vec = (char *)calloc(npg, 1u);
#else
    unsigned char *vec = (unsigned char *)calloc(npg, 1u);
#endif
    if (vec == NULL) {
        munmap(m, sz);
        close(fd);
        return -1;
    }
    int64_t resident = 0;
    if (mincore(m, sz, vec) != 0) {
        free(vec);
        munmap(m, sz);
        close(fd);
        return -1;
    }
    for (size_t i = 0u; i < npg; i++) {
        if (((unsigned char)vec[i]) & 1u) resident++;
    }
    free(vec);
    munmap(m, sz);
    close(fd);
    return resident;
}

static int64_t evict_dir_recursive(const char *dir) {
    DIR *dp = opendir(dir);
    if (dp == NULL) return -1;
    int64_t res = 0;
    struct dirent *de;
    while ((de = readdir(dp)) != NULL) {
        if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
        char p[1024];
        snprintf(p, sizeof(p), "%s/%s", dir, de->d_name);
        struct stat st;
        if (lstat(p, &st) != 0) {
            closedir(dp);
            return -1;
        }
        int64_t sub = 0;
        if (S_ISDIR(st.st_mode)) {
            sub = evict_dir_recursive(p);
        } else if (S_ISREG(st.st_mode)) {
            sub = evict_one_file(p);
        }
        if (sub < 0) {
            closedir(dp);
            return -1;
        }
        res += sub;
    }
    closedir(dp);
    return res;
}

static int build_one_alien_db(AdmShell *sh, const char *db_name, int64_t nrows, int32_t seg_format,
                              Buf *body, Buf *msg, uint8_t *resp) {
    size_t rlen = 0u;
    uint8_t salt1[8] = {1, 2, 3, 4, 5, 6, 7, 8};

    body->len = 0u;
    mv_list(body, 9u);
    mv_list(body, 1u);
      mv_list(body, 7u);
      mv_int(body, 1); mv_str(body, "bench"); mv_int(body, 1); mv_str(body, "id");
      mv_int(body, 0); mv_int(body, 0);
      mv_list(body, 3u);
        mv_list(body, 9u);
        mv_int(body, 1); mv_str(body, "id"); mv_int(body, 0);
        mv_bool(body, false); mv_bool(body, false); mv_int(body, 0);
        mv_bool(body, false); mv_int(body, 0); mv_int(body, 0);
        mv_list(body, 9u);
        mv_int(body, 2); mv_str(body, "body"); mv_int(body, 3);
        mv_bool(body, false); mv_bool(body, true); mv_int(body, 512);
        mv_bool(body, false); mv_int(body, 0); mv_int(body, 0);
        mv_list(body, 9u);
        mv_int(body, 3); mv_str(body, "score"); mv_int(body, 0);
        mv_bool(body, false); mv_bool(body, false); mv_int(body, 0);
        mv_bool(body, false); mv_int(body, 0); mv_int(body, 0);
    mv_int(body, 1);
    mv_int(body, ADM_DUR_MODE_NORMAL);
    mv_int(body, ADM_DUR_CLASS_POWER);
    mv_int(body, INT64_C(64) * 1024 * 1024);
    mv_int(body, 0);
    mv_int(body, 1);
    mv_bytes(body, salt1, sizeof(salt1));
    mv_int(body, 1);
    finish_admq(msg, 1u, body);

    if (adm_db_create(sh, db_name, ADM_DUR_MODE_NORMAL, UINT64_C(64) * 1024u * 1024u,
                      msg->data, msg->len, resp, 262144u, &rlen) != ADM_OK) {
        fprintf(stderr, "build: adm_db_create(%s) failed\n", db_name);
        return 1;
    }

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    if (adm_db_open(sh, db_name, 1, &db, &w, &d) != ADM_OK) {
        fprintf(stderr, "build: adm_db_open(%s) failed\n", db_name);
        return 1;
    }
    if (seg_format == 2 && adm_db_set_seg_format(db, 2) != ADM_OK) {
        fprintf(stderr, "build: adm_db_set_seg_format(%s, 2) failed\n", db_name);
        return 1;
    }

    const int64_t batch = 250;
    char text[128];
    for (int64_t pk = 1; pk <= nrows; pk += batch) {
        int64_t end = (pk + batch - 1 <= nrows) ? (pk + batch - 1) : nrows;
        uint32_t cnt = (uint32_t)(end - pk + 1);
        body->len = 0u;
        mv_list(body, 2u);
        mv_list(body, cnt);
        for (int64_t k = pk; k <= end; k++) {
            make_row_body(k, text, sizeof(text));
            int64_t sc = (k * 37) % 100000;
            mv_list(body, 3u);
            mv_int(body, 1); mv_int(body, 1);
            mv_list(body, 2u);
              mv_int(body, k);
              mv_list(body, 3u); mv_int(body, k); mv_str(body, text); mv_int(body, sc);
        }
        mv_int(body, INT64_C(256) * 1024 * 1024);
        finish_admq(msg, 16u, body);
        int32_t wst = adm_db_write_raw(db, msg->data, msg->len, 0, resp, 262144u, &rlen);
        if (wst != ADM_OK) {
            fprintf(stderr, "build: adm_db_write_raw(%s) failed at pk=%" PRId64 " st=%d\n", db_name, pk, wst);
            return 1;
        }
    }
    uint64_t fl = 0u;
    if (adm_db_flush(db, &fl) != ADM_OK || adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) != ADM_OK) {
        fprintf(stderr, "build: flush/checkpoint(%s) failed\n", db_name);
        return 1;
    }
    (void)adm_db_close(db);
    /* Reopen once writable + checkpoint again to rotate & drop pre-checkpoint log-1.adml. */
    db = NULL;
    AdmOpenOptsV2 ropts;
    memset(&ropts, 0, sizeof(ropts));
    ropts.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    ropts.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    ropts.require_writable = 1;
    ropts.seg_format_override = seg_format;
    if (adm_db_open_with_opts2(sh, db_name, &ropts, &db, &w, &d) != ADM_OK ||
        adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) != ADM_OK) {
        fprintf(stderr, "build: post-rotate checkpoint(%s) failed\n", db_name);
        return 1;
    }
    (void)adm_db_close(db);
    return 0;
}

static int build_databases(const char *dir, int64_t nrows) {
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", dir);
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = dir;
    cfg.process_budget_bytes = UINT64_C(256) * 1024u * 1024u;

    AdmShell *sh = NULL;
    if (adm_shell_create_direct(&cfg, &sh) != ADM_OK) {
        fprintf(stderr, "build: adm_shell_create_direct failed\n");
        return 1;
    }
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    Buf body, msg;
    buf_init(&body, 65536u);
    buf_init(&msg, 131072u);
    uint8_t *resp = (uint8_t *)malloc(262144u);

    if (build_one_alien_db(sh, "r2bench", nrows, 1, &body, &msg, resp) != 0 ||
        build_one_alien_db(sh, "r2bench_v2", nrows, 2, &body, &msg, resp) != 0) {
        free(resp);
        buf_free(&body);
        buf_free(&msg);
        (void)adm_shell_destroy(sh);
        return 1;
    }
    (void)adm_shell_destroy(sh);
    free(resp);
    buf_free(&body);
    buf_free(&msg);

    char text[128];

    /* Build matched SQLite3 WAL database with identical rows. */
    char sqpath[512];
    snprintf(sqpath, sizeof(sqpath), "%s/bench.sqlite", dir);
    sqlite3 *sdb = NULL;
    if (sqlite3_open(sqpath, &sdb) != SQLITE_OK) return 1;
    if (sqlite3_exec(sdb, "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;"
                          "CREATE TABLE bench(id INTEGER PRIMARY KEY, body TEXT NOT NULL, score INTEGER NOT NULL);"
                          "BEGIN;", NULL, NULL, NULL) != SQLITE_OK) return 1;
    sqlite3_stmt *ins = NULL;
    if (sqlite3_prepare_v2(sdb, "INSERT INTO bench(id, body, score) VALUES(?,?,?)", -1, &ins, NULL) != SQLITE_OK) return 1;
    for (int64_t k = 1; k <= nrows; k++) {
        make_row_body(k, text, sizeof(text));
        int64_t sc = (k * 37) % 100000;
        sqlite3_reset(ins);
        sqlite3_bind_int64(ins, 1, k);
        sqlite3_bind_text(ins, 2, text, -1, SQLITE_STATIC);
        sqlite3_bind_int64(ins, 3, sc);
        if (sqlite3_step(ins) != SQLITE_DONE) return 1;
    }
    sqlite3_finalize(ins);
    if (sqlite3_exec(sdb, "COMMIT; PRAGMA wal_checkpoint(TRUNCATE);", NULL, NULL, NULL) != SQLITE_OK) return 1;
    sqlite3_close(sdb);
    return 0;
}

static bool sq_set_and_verify_mmap(sqlite3 *sdb, int64_t want_bytes, int64_t *out_eff) {
    char sql[128];
    snprintf(sql, sizeof(sql), "PRAGMA mmap_size=%" PRId64 "; PRAGMA cache_size=-2000;", want_bytes);
    if (sqlite3_exec(sdb, sql, NULL, NULL, NULL) != SQLITE_OK) {
        fprintf(stderr, "sqlite PRAGMA mmap_size failed: %s\n", sqlite3_errmsg(sdb));
        return false;
    }
    sqlite3_stmt *st = NULL;
    if (sqlite3_prepare_v2(sdb, "PRAGMA mmap_size;", -1, &st, NULL) != SQLITE_OK) return false;
    int rc = sqlite3_step(st);
    int64_t eff = (rc == SQLITE_ROW) ? sqlite3_column_int64(st, 0) : -1;
    sqlite3_finalize(st);
    if (rc != SQLITE_ROW) return false;
    if (want_bytes == 0 && eff != 0) {
        fprintf(stderr, "sqlite PRAGMA mmap_size expected 0, got %" PRId64 "\n", eff);
        return false;
    }
    if (want_bytes > 0 && eff < want_bytes) {
        fprintf(stderr, "sqlite PRAGMA mmap_size unsupported/capped: wanted %" PRId64 ", got %" PRId64 "\n",
                want_bytes, eff);
        return false;
    }
    *out_eff = eff;
    return true;
}

static int run_alien_arm_v2(const char *dir, int64_t nrows, const char *db_name, const char *arm_name,
                            bool mmap_on, int32_t open_verify, bool force_random) {
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", dir);
    if (force_random) {
        (void)setenv("ADM_BENCH_MADV_RANDOM", "1", 1);
    } else {
        (void)unsetenv("ADM_BENCH_MADV_RANDOM");
    }
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = dir;
    cfg.process_budget_bytes = UINT64_C(256) * 1024u * 1024u;

    AdmShell *sh = NULL;
    if (adm_shell_create_direct(&cfg, &sh) != ADM_OK) return 1;
    /* Non-mutating read-only open (matches SQLite3 SQLITE_OPEN_READONLY; 0 fsyncs, fixture stays immutable). */
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
    (void)adm_shell_set_mmap_enabled(sh, mmap_on);

    AdmOpenOptsV2 opts;
    memset(&opts, 0, sizeof(opts));
    opts.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    opts.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    opts.require_writable = 0;
    opts.mmap_override = mmap_on ? 1 : 2;
    opts.open_verify = open_verify;

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    struct rusage ru0, ru_open, ru_q1, ru_q100;
    (void)getrusage(RUSAGE_SELF, &ru0);
    double t0 = now_ms();
    if (adm_db_open_with_opts2(sh, db_name, &opts, &db, &w, &d) != ADM_OK) {
        fprintf(stderr, "run_alien_arm_v2(%s): open failed\n", arm_name);
        return 1;
    }
    double open_ms = now_ms() - t0;
    (void)getrusage(RUSAGE_SELF, &ru_open);
    MemSnap m_open = sample_proc_status();
    uint32_t mapped_cnt = adm_db_mapped_segment_count(db);

    uint8_t pk_buf[1024];
    size_t pk_len = 0u;
    int64_t rpk = 0, rsc = 0;
    const uint8_t *rbody = NULL;
    size_t rblen = 0u;
    double tq1 = now_ms();
    if (adm_db_get_pk(db, 1, nrows / 2, pk_buf, sizeof(pk_buf), &pk_len) != ADM_OK ||
        !parse_alien_row(pk_buf, pk_len, &rpk, &rsc, &rbody, &rblen)) {
        fprintf(stderr, "run_alien_arm_v2(%s): 1st query failed\n", arm_name);
        return 1;
    }
    double q1_ms = now_ms() - tq1;
    (void)getrusage(RUSAGE_SELF, &ru_q1);
    uint64_t q1_h = UINT64_C(14695981039346656037);
    q1_h = fnv1a_u64(q1_h, (uint64_t)rpk);
    q1_h = fnv1a_u64(q1_h, (uint64_t)rsc);
    q1_h = fnv1a_u64(q1_h, (uint64_t)rblen);
    q1_h = fnv1a_bytes(q1_h, rbody, rblen);
    MemSnap m_q1 = sample_proc_status();

    uint64_t h = UINT64_C(14695981039346656037);
    double tq100 = now_ms();
    for (int i = 0; i < 100; i++) {
        int64_t qpk = 1 + ((int64_t)i * (nrows / 100)) % nrows;
        if (adm_db_get_pk(db, 1, qpk, pk_buf, sizeof(pk_buf), &pk_len) != ADM_OK ||
            !parse_alien_row(pk_buf, pk_len, &rpk, &rsc, &rbody, &rblen)) {
            fprintf(stderr, "run_alien_arm_v2(%s): query %d failed\n", arm_name, i);
            return 1;
        }
        h = fnv1a_u64(h, (uint64_t)rpk);
        h = fnv1a_u64(h, (uint64_t)rsc);
        h = fnv1a_u64(h, (uint64_t)rblen);
        h = fnv1a_bytes(h, rbody, rblen);
    }
    double q100_ms = now_ms() - tq100;
    (void)getrusage(RUSAGE_SELF, &ru_q100);
    MemSnap m_q100 = sample_proc_status();

    /* Warm 2nd 100-query pass (all touched blocks now verified in VerifiedCache). */
    double tq100w = now_ms();
    uint64_t hw = UINT64_C(14695981039346656037);
    for (int i = 0; i < 100; i++) {
        int64_t qpk = 1 + ((int64_t)i * (nrows / 100)) % nrows;
        if (adm_db_get_pk(db, 1, qpk, pk_buf, sizeof(pk_buf), &pk_len) != ADM_OK ||
            !parse_alien_row(pk_buf, pk_len, &rpk, &rsc, &rbody, &rblen)) {
            fprintf(stderr, "run_alien_arm_v2(%s): warm query %d failed\n", arm_name, i);
            return 1;
        }
        hw = fnv1a_u64(hw, (uint64_t)rpk);
        hw = fnv1a_u64(hw, (uint64_t)rsc);
        hw = fnv1a_u64(hw, (uint64_t)rblen);
        hw = fnv1a_bytes(hw, rbody, rblen);
    }
    double q100_warm_ms = now_ms() - tq100w;
    if (hw != h) {
        fprintf(stderr, "run_alien_arm_v2(%s): warm hash mismatch\n", arm_name);
        return 1;
    }

    (void)adm_db_close(db);
    (void)adm_shell_destroy(sh);

    printf("{\"arm\":\"%s\",\"rows\":%" PRId64 ",\"open_ms\":%.3f,\"q1_ms\":%.3f,\"open_plus_q1_ms\":%.3f,"
           "\"q100_ms\":%.3f,\"q100_warm_ms\":%.3f,\"open_plus_q1_plus_q100_ms\":%.3f,"
           "\"open_minflt\":%ld,\"open_majflt\":%ld,\"q1_minflt\":%ld,\"q100_minflt\":%ld,"
           "\"mapped_segs\":%u,\"q1_parity_hash\":\"%016" PRIx64 "\",\"parity_hash\":\"%016" PRIx64 "\","
           "\"open_hwm_kib\":%" PRIu64 ",\"open_anon_kib\":%" PRIu64 ",\"open_file_kib\":%" PRIu64 ","
           "\"q1_hwm_kib\":%" PRIu64 ",\"q1_anon_kib\":%" PRIu64 ",\"q1_file_kib\":%" PRIu64 ","
           "\"q100_hwm_kib\":%" PRIu64 ",\"q100_anon_kib\":%" PRIu64 ",\"q100_file_kib\":%" PRIu64 "}\n",
           arm_name, nrows, open_ms, q1_ms, open_ms + q1_ms, q100_ms, q100_warm_ms, open_ms + q1_ms + q100_ms,
           (long)(ru_open.ru_minflt - ru0.ru_minflt), (long)(ru_open.ru_majflt - ru0.ru_majflt),
           (long)(ru_q1.ru_minflt - ru_open.ru_minflt), (long)(ru_q100.ru_minflt - ru_q1.ru_minflt),
           mapped_cnt, q1_h, h,
           m_open.vm_hwm_kib, m_open.rss_anon_kib, m_open.rss_file_kib,
           m_q1.vm_hwm_kib, m_q1.rss_anon_kib, m_q1.rss_file_kib,
           m_q100.vm_hwm_kib, m_q100.rss_anon_kib, m_q100.rss_file_kib);
    return 0;
}

static int run_alien_arm(const char *dir, int64_t nrows, bool mmap_on) {
    return run_alien_arm_v2(dir, nrows, "r2bench", mmap_on ? "alien_mmap_on" : "alien_mmap_off",
                            mmap_on, ADM_OPEN_VERIFY_FULL, false);
}

static int run_sqlite_arm(const char *dir, int64_t nrows, bool mmap_512m) {
    char sqpath[512];
    snprintf(sqpath, sizeof(sqpath), "%s/bench.sqlite", dir);

    sqlite3 *sdb = NULL;
    int64_t eff_mmap = -1;
    struct rusage ru0, ru_open, ru_q1, ru_q100;
    (void)getrusage(RUSAGE_SELF, &ru0);
    double t0 = now_ms();
    if (sqlite3_open_v2(sqpath, &sdb, SQLITE_OPEN_READONLY, NULL) != SQLITE_OK) return 1;
    if (!sq_set_and_verify_mmap(sdb, mmap_512m ? INT64_C(536870912) : INT64_C(0), &eff_mmap)) {
        sqlite3_close(sdb);
        return 1;
    }
    double t_prep0 = now_ms();
    sqlite3_stmt *sel = NULL;
    if (sqlite3_prepare_v2(sdb, "SELECT id, body, score FROM bench WHERE id=?", -1, &sel, NULL) != SQLITE_OK) {
        sqlite3_close(sdb);
        return 1;
    }
    double prepare_ms = now_ms() - t_prep0;
    double open_ms = now_ms() - t0;
    (void)getrusage(RUSAGE_SELF, &ru_open);
    MemSnap m_open = sample_proc_status();

    double tq1 = now_ms();
    sqlite3_reset(sel);
    sqlite3_bind_int64(sel, 1, nrows / 2);
    if (sqlite3_step(sel) != SQLITE_ROW) return 1;
    int64_t q1_pk = sqlite3_column_int64(sel, 0);
    const unsigned char *q1_txt = sqlite3_column_text(sel, 1);
    size_t q1_blen = (size_t)sqlite3_column_bytes(sel, 1);
    int64_t q1_sc = sqlite3_column_int64(sel, 2);
    double q1_ms = now_ms() - tq1;
    (void)getrusage(RUSAGE_SELF, &ru_q1);
    uint64_t q1_h = UINT64_C(14695981039346656037);
    q1_h = fnv1a_u64(q1_h, (uint64_t)q1_pk);
    q1_h = fnv1a_u64(q1_h, (uint64_t)q1_sc);
    q1_h = fnv1a_u64(q1_h, (uint64_t)q1_blen);
    if (q1_blen > 0u && q1_txt != NULL) {
        q1_h = fnv1a_bytes(q1_h, (const uint8_t *)q1_txt, q1_blen);
    }
    MemSnap m_q1 = sample_proc_status();

    uint64_t h = UINT64_C(14695981039346656037);
    double tq100 = now_ms();
    for (int i = 0; i < 100; i++) {
        int64_t qpk = 1 + ((int64_t)i * (nrows / 100)) % nrows;
        sqlite3_reset(sel);
        sqlite3_bind_int64(sel, 1, qpk);
        if (sqlite3_step(sel) != SQLITE_ROW) return 1;
        int64_t rpk = sqlite3_column_int64(sel, 0);
        const unsigned char *txt = sqlite3_column_text(sel, 1);
        size_t rblen = (size_t)sqlite3_column_bytes(sel, 1);
        int64_t rsc = sqlite3_column_int64(sel, 2);
        h = fnv1a_u64(h, (uint64_t)rpk);
        h = fnv1a_u64(h, (uint64_t)rsc);
        h = fnv1a_u64(h, (uint64_t)rblen);
        if (rblen > 0u && txt != NULL) {
            h = fnv1a_bytes(h, (const uint8_t *)txt, rblen);
        }
    }
    double q100_ms = now_ms() - tq100;
    (void)getrusage(RUSAGE_SELF, &ru_q100);
    MemSnap m_q100 = sample_proc_status();

    sqlite3_finalize(sel);
    sqlite3_close(sdb);

    printf("{\"arm\":\"%s\",\"rows\":%" PRId64 ",\"open_ms\":%.3f,\"prepare_ms\":%.3f,\"q1_ms\":%.3f,\"open_plus_q1_ms\":%.3f,"
           "\"q100_ms\":%.3f,\"open_plus_q1_plus_q100_ms\":%.3f,"
           "\"open_minflt\":%ld,\"open_majflt\":%ld,\"q1_minflt\":%ld,\"q100_minflt\":%ld,"
           "\"mapped_segs\":0,\"sqlite_mmap_bytes\":%" PRId64 ",\"q1_parity_hash\":\"%016" PRIx64 "\",\"parity_hash\":\"%016" PRIx64 "\","
           "\"open_hwm_kib\":%" PRIu64 ",\"open_anon_kib\":%" PRIu64 ",\"open_file_kib\":%" PRIu64 ","
           "\"q1_hwm_kib\":%" PRIu64 ",\"q1_anon_kib\":%" PRIu64 ",\"q1_file_kib\":%" PRIu64 ","
           "\"q100_hwm_kib\":%" PRIu64 ",\"q100_anon_kib\":%" PRIu64 ",\"q100_file_kib\":%" PRIu64 "}\n",
           mmap_512m ? "sqlite3_mmap_512m" : "sqlite3_mmap_0", nrows, open_ms, prepare_ms, q1_ms, open_ms + q1_ms, q100_ms,
           open_ms + q1_ms + q100_ms,
           (long)(ru_open.ru_minflt - ru0.ru_minflt), (long)(ru_open.ru_majflt - ru0.ru_majflt),
           (long)(ru_q1.ru_minflt - ru_open.ru_minflt), (long)(ru_q100.ru_minflt - ru_q1.ru_minflt),
           eff_mmap, q1_h, h,
           m_open.vm_hwm_kib, m_open.rss_anon_kib, m_open.rss_file_kib,
           m_q1.vm_hwm_kib, m_q1.rss_anon_kib, m_q1.rss_file_kib,
           m_q100.vm_hwm_kib, m_q100.rss_anon_kib, m_q100.rss_file_kib);
    return 0;
}

/* --------------------------------------------------------------------------
 * Matched 100k Full-Text Search Corpus, Queries, Fixture Builder & 4-Arm Runner
 * -------------------------------------------------------------------------- */
#define SEARCH_VOCAB_SIZE 50000u
#define SEARCH_N_QUERIES  100

static uint32_t s_xorshift32(uint32_t *st) {
    uint32_t x = *st;
    x ^= (x << 13);
    x ^= (x >> 17);
    x ^= (x << 5);
    *st = x;
    return x;
}

static uint32_t s_zipf_vocab(uint32_t *st) {
    uint64_t u = (uint64_t)(s_xorshift32(st) & 0xffffu);
    return (uint32_t)((u * u * (uint64_t)SEARCH_VOCAB_SIZE) >> 32);
}

static size_t s_fmt_word(uint32_t v, char *out) {
    out[0] = (char)('a' + (v % 26u));
    out[1] = (char)('a' + ((v / 26u) % 26u));
    out[2] = (char)('a' + ((v / 676u) % 26u));
    out[3] = (char)('a' + ((v / 17576u) % 26u));
    uint32_t extra = 1u + (v % 4u);
    uint32_t h = v * 2654435761u;
    for (uint32_t i = 0u; i < extra; i++) {
        out[4u + i] = (char)('a' + ((h >> (i * 5u)) % 26u));
    }
    out[4u + extra] = '\0';
    return 4u + (size_t)extra;
}

static size_t s_gen_doc_body(uint32_t *st, char *buf, size_t cap) {
    size_t pos = 0u;
    for (uint32_t i = 0u; i < 8u; i++) {
        if (i > 0u && pos + 1u < cap) buf[pos++] = ' ';
        char w[16];
        size_t wl = s_fmt_word(s_zipf_vocab(st), w);
        if (pos + wl < cap) {
            memcpy(buf + pos, w, wl);
            pos += wl;
        }
    }
    buf[pos] = '\0';
    return pos;
}

typedef struct SearchQuery {
    char raw[48];
    char fts5[64];
    bool unranked;
} SearchQuery;

static void gen_search_queries(SearchQuery out[SEARCH_N_QUERIES]) {
    uint32_t st = 0x51a7b00du;
    for (int i = 0; i < SEARCH_N_QUERIES; i++) {
        char w1[16], w2[16];
        size_t l1 = s_fmt_word(s_zipf_vocab(&st), w1);
        (void)s_fmt_word(s_zipf_vocab(&st), w2);
        if (i < 50) {
            /* 1-2 char single-token prefix -> static-ranked (score DESC, id ASC LIMIT 20). */
            size_t k = (i % 2 == 0) ? 1u : 2u;
            memcpy(out[i].raw, w1, k);
            out[i].raw[k] = '\0';
            snprintf(out[i].fts5, sizeof(out[i].fts5), "%s*", out[i].raw);
            out[i].unranked = false;
        } else if (i < 75) {
            /* 3-4 char single-token prefix -> unranked match (id ASC LIMIT 20). */
            size_t k = (i % 2 == 0) ? 3u : 4u;
            if (k > l1) k = l1;
            memcpy(out[i].raw, w1, k);
            out[i].raw[k] = '\0';
            snprintf(out[i].fts5, sizeof(out[i].fts5), "%s*", out[i].raw);
            out[i].unranked = true;
        } else {
            /* Exact single-token query -> unranked match (id ASC LIMIT 20); trailing space marks exact in Alien. */
            snprintf(out[i].raw, sizeof(out[i].raw), "%s ", w1);
            snprintf(out[i].fts5, sizeof(out[i].fts5), "%s", w1);
            out[i].unranked = true;
        }
    }
}

static bool parse_search_resp(const uint8_t *resp, size_t rlen, bool unranked,
                              int64_t *out_pks, uint32_t cap_pks, uint32_t *out_cnt) {
    if (rlen < 21u || memcmp(resp, "ADMR", 4u) != 0) return false;
    if (adm_get_le32(resp + 4u) != 1u || adm_get_le32(resp + 8u) != (uint32_t)rlen) return false;
    if (adm_get_le32(resp + 12u) != 0u) return false;
    if (adm_crc32c(resp, rlen - 4u) != adm_get_le32(resp + rlen - 4u)) return false;
    size_t pos = 16u;
    size_t end = rlen - 4u;
    /* [hid:int, lsn:int, hits-list, cache_hit:bool, gen:int] */
    if (pos + 5u > end || resp[pos] != 7u || adm_get_le32(resp + pos + 1u) != 5u) return false;
    pos += 5u;
    if (pos + 18u > end || resp[pos] != 3u || resp[pos + 9u] != 3u) return false;
    pos += 18u;
    if (pos + 5u > end || resp[pos] != 7u) return false;
    uint32_t n = adm_get_le32(resp + pos + 1u);
    pos += 5u;
    if (n > 20u || n > cap_pks) return false;
    for (uint32_t i = 0u; i < n; i++) {
        if (unranked) {
            if (pos + 9u > end || resp[pos] != 3u) return false;
            out_pks[i] = (int64_t)adm_get_le64(resp + pos + 1u);
            pos += 9u;
        } else {
            /* [pk:int, score:real] */
            if (pos + 5u > end || resp[pos] != 7u || adm_get_le32(resp + pos + 1u) != 2u) return false;
            pos += 5u;
            if (pos + 18u > end || resp[pos] != 3u || resp[pos + 9u] != 4u) return false;
            out_pks[i] = (int64_t)adm_get_le64(resp + pos + 1u);
            pos += 18u;
        }
    }
    /* Validate trailing [cache_hit:bool, gen:int] and zero trailing bytes. */
    if (pos + 10u != end) return false;
    if (resp[pos] != 1u && resp[pos] != 2u) return false;
    if (resp[pos + 1u] != 3u) return false;
    *out_cnt = n;
    return true;
}

static int build_search_databases(const char *dir, int64_t nrows) {
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", dir);
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = dir;
    cfg.process_budget_bytes = UINT64_C(256) * 1024u * 1024u;

    AdmShell *sh = NULL;
    if (adm_shell_create_direct(&cfg, &sh) != ADM_OK) {
        fprintf(stderr, "build-search: adm_shell_create_direct failed\n");
        return 1;
    }
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 8192u);
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    uint8_t salt1[8] = {11, 22, 33, 44, 55, 66, 77, 88};

    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1); mv_str(&body, "docs"); mv_int(&body, 1); mv_str(&body, "id");
      mv_int(&body, 0); mv_int(&body, 1);
      mv_list(&body, 3u);
        mv_list(&body, 9u);
        mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u);
        mv_int(&body, 2); mv_str(&body, "body"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 512);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u);
        mv_int(&body, 3); mv_str(&body, "score"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_NORMAL);
    mv_int(&body, ADM_DUR_CLASS_POWER);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    mv_int(&body, 0);
    mv_int(&body, 1);
    mv_bytes(&body, salt1, sizeof(salt1));
    mv_int(&body, 1);
    finish_admq(&msg, 1u, &body);

    if (adm_db_create(sh, "r2search", ADM_DUR_MODE_NORMAL, UINT64_C(64) * 1024u * 1024u,
                      msg.data, msg.len, resp, 262144u, &rlen) != ADM_OK) {
        fprintf(stderr, "build-search: adm_db_create failed\n");
        return 1;
    }
    (void)adm_shell_destroy(sh);
    free(resp);
    buf_free(&body);
    buf_free(&msg);

    /* Build matched SQLite3 WAL + FTS5 database with identical deterministic Zipf docs. */
    char sqpath[512];
    snprintf(sqpath, sizeof(sqpath), "%s/bench_search.sqlite", dir);
    sqlite3 *sdb = NULL;
    if (sqlite3_open(sqpath, &sdb) != SQLITE_OK) return 1;
    if (sqlite3_exec(sdb, "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL;"
                          "CREATE TABLE docs(id INTEGER PRIMARY KEY, body TEXT NOT NULL, score INTEGER NOT NULL);"
                          "CREATE VIRTUAL TABLE docs_fts USING fts5(body, content='docs', content_rowid='id',"
                          " prefix='1 2 3', tokenize='unicode61');"
                          "BEGIN;", NULL, NULL, NULL) != SQLITE_OK) {
        fprintf(stderr, "build-search: sqlite schema failed: %s\n", sqlite3_errmsg(sdb));
        return 1;
    }
    sqlite3_stmt *ins_doc = NULL, *ins_fts = NULL;
    if (sqlite3_prepare_v2(sdb, "INSERT INTO docs(id, body, score) VALUES(?,?,?)", -1, &ins_doc, NULL) != SQLITE_OK ||
        sqlite3_prepare_v2(sdb, "INSERT INTO docs_fts(rowid, body) VALUES(?,?)", -1, &ins_fts, NULL) != SQLITE_OK) {
        return 1;
    }
    uint32_t rng = 0x12345678u;
    char text[256];
    for (int64_t k = 1; k <= nrows; k++) {
        s_gen_doc_body(&rng, text, sizeof(text));
        int64_t sc = (k * 37) % 100000;
        sqlite3_reset(ins_doc);
        sqlite3_bind_int64(ins_doc, 1, k);
        sqlite3_bind_text(ins_doc, 2, text, -1, SQLITE_STATIC);
        sqlite3_bind_int64(ins_doc, 3, sc);
        if (sqlite3_step(ins_doc) != SQLITE_DONE) return 1;
        sqlite3_reset(ins_fts);
        sqlite3_bind_int64(ins_fts, 1, k);
        sqlite3_bind_text(ins_fts, 2, text, -1, SQLITE_STATIC);
        if (sqlite3_step(ins_fts) != SQLITE_DONE) return 1;
    }
    sqlite3_finalize(ins_doc);
    sqlite3_finalize(ins_fts);
    if (sqlite3_exec(sdb, "COMMIT; PRAGMA wal_checkpoint(TRUNCATE);", NULL, NULL, NULL) != SQLITE_OK) return 1;
    sqlite3_close(sdb);
    return 0;
}

static int run_alien_search_arm(const char *dir, int64_t nrows, bool mmap_on) {
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", dir);
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = dir;
    cfg.process_budget_bytes = UINT64_C(256) * 1024u * 1024u;

    AdmShell *sh = NULL;
    if (adm_shell_create_direct(&cfg, &sh) != ADM_OK) return 1;
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
    (void)adm_shell_set_mmap_enabled(sh, mmap_on);

    /* OP-OPEN-DEFS body: [[tid=1, def_ver=1, [[col_idx=1, weight=1.0]], rank_has_col=true, rank_col=2, rank_desc=true]]. */
    Buf defs, body, msg;
    buf_init(&defs, 128u);
    buf_init(&body, 256u);
    buf_init(&msg, 512u);
    mv_list(&defs, 1u);
      mv_list(&defs, 6u);
      mv_int(&defs, 1);
      mv_int(&defs, 1);
      mv_list(&defs, 1u);
        mv_list(&defs, 2u); mv_int(&defs, 1); mv_real(&defs, 1.0);
      mv_bool(&defs, true);
      mv_int(&defs, 2);
      mv_bool(&defs, true);

    AdmOpenOptsV2 opts;
    memset(&opts, 0, sizeof(opts));
    opts.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    opts.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    opts.require_writable = 0;
    opts.mmap_override = mmap_on ? 1 : 2;
    opts.open_defs_mv = defs.data;
    opts.open_defs_mv_len = defs.len;
    opts.open_verify = ADM_OPEN_VERIFY_LAZY_BLOCK;

    SearchQuery qs[SEARCH_N_QUERIES];
    gen_search_queries(qs);

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    double t0 = now_ms();
    int32_t ost = adm_db_open_with_opts2(sh, "r2search", &opts, &db, &w, &d);
    if (ost != ADM_OK) {
        fprintf(stderr, "run_alien_search_arm: open failed st=%d\n", ost);
        return 1;
    }
    double open_ms = now_ms() - t0;
    MemSnap m_open = sample_proc_status();
    uint32_t mapped_cnt = adm_db_mapped_segment_count(db);

    uint8_t resp[65536];
    size_t rlen = 0u;
    int64_t pks[32];
    uint32_t npks = 0u;

    /* Query 1 (index 0): consume and hash ordered IDs for separate q1 parity verification. */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, qs[0].raw); mv_int(&body, 20);
    mv_bool(&body, false); mv_bool(&body, qs[0].unranked);
    finish_admq(&msg, 20u, &body);
    double tq1 = now_ms();
    if (adm_db_exec_raw(db, msg.data, msg.len, resp, sizeof(resp), &rlen) != ADM_OK ||
        !parse_search_resp(resp, rlen, qs[0].unranked, pks, 32u, &npks)) {
        fprintf(stderr, "run_alien_search_arm: 1st search query failed\n");
        return 1;
    }
    double q1_ms = now_ms() - tq1;
    uint64_t q1_h = UINT64_C(14695981039346656037);
    q1_h = fnv1a_u64(q1_h, (uint64_t)npks);
    for (uint32_t j = 0u; j < npks; j++) {
        q1_h = fnv1a_u64(q1_h, (uint64_t)pks[j]);
    }
    MemSnap m_q1 = sample_proc_status();

    /* 100 matched search queries + exact FNV-1a parity hash over all matched doc IDs. */
    uint64_t h = UINT64_C(14695981039346656037);
    double tq100 = now_ms();
    for (int i = 0; i < SEARCH_N_QUERIES; i++) {
        body.len = 0u;
        mv_list(&body, 5u);
        mv_int(&body, 1); mv_str(&body, qs[i].raw); mv_int(&body, 20);
        mv_bool(&body, false); mv_bool(&body, qs[i].unranked);
        finish_admq(&msg, 20u, &body);
        if (adm_db_exec_raw(db, msg.data, msg.len, resp, sizeof(resp), &rlen) != ADM_OK ||
            !parse_search_resp(resp, rlen, qs[i].unranked, pks, 32u, &npks)) {
            fprintf(stderr, "run_alien_search_arm: search query %d failed\n", i);
            return 1;
        }
        h = fnv1a_u64(h, (uint64_t)npks);
        for (uint32_t j = 0u; j < npks; j++) {
            h = fnv1a_u64(h, (uint64_t)pks[j]);
        }
    }
    double q100_ms = now_ms() - tq100;
    MemSnap m_q100 = sample_proc_status();

    buf_free(&defs);
    buf_free(&body);
    buf_free(&msg);
    (void)adm_db_close(db);
    (void)adm_shell_destroy(sh);

    printf("{\"arm\":\"%s\",\"rows\":%" PRId64 ",\"open_ms\":%.3f,\"q1_ms\":%.3f,\"open_plus_q1_ms\":%.3f,\"q100_ms\":%.3f,"
           "\"mapped_segs\":%u,\"q1_parity_hash\":\"%016" PRIx64 "\",\"parity_hash\":\"%016" PRIx64 "\","
           "\"open_hwm_kib\":%" PRIu64 ",\"open_anon_kib\":%" PRIu64 ",\"open_file_kib\":%" PRIu64 ","
           "\"q1_hwm_kib\":%" PRIu64 ",\"q1_anon_kib\":%" PRIu64 ",\"q1_file_kib\":%" PRIu64 ","
           "\"q100_hwm_kib\":%" PRIu64 ",\"q100_anon_kib\":%" PRIu64 ",\"q100_file_kib\":%" PRIu64 "}\n",
           mmap_on ? "alien_mmap_on" : "alien_mmap_off", nrows, open_ms, q1_ms, open_ms + q1_ms, q100_ms,
           mapped_cnt, q1_h, h,
           m_open.vm_hwm_kib, m_open.rss_anon_kib, m_open.rss_file_kib,
           m_q1.vm_hwm_kib, m_q1.rss_anon_kib, m_q1.rss_file_kib,
           m_q100.vm_hwm_kib, m_q100.rss_anon_kib, m_q100.rss_file_kib);
    return 0;
}

static int run_sqlite_search_arm(const char *dir, int64_t nrows, bool mmap_512m) {
    char sqpath[512];
    snprintf(sqpath, sizeof(sqpath), "%s/bench_search.sqlite", dir);

    SearchQuery qs[SEARCH_N_QUERIES];
    gen_search_queries(qs);

    sqlite3 *sdb = NULL;
    int64_t eff_mmap = -1;
    double t0 = now_ms();
    if (sqlite3_open_v2(sqpath, &sdb, SQLITE_OPEN_READONLY, NULL) != SQLITE_OK) return 1;
    if (!sq_set_and_verify_mmap(sdb, mmap_512m ? INT64_C(536870912) : INT64_C(0), &eff_mmap)) {
        sqlite3_close(sdb);
        return 1;
    }
    sqlite3_stmt *st_srank = NULL, *st_match = NULL;
    if (sqlite3_prepare_v2(sdb,
            "SELECT docs.id FROM docs_fts JOIN docs ON docs.id = docs_fts.rowid "
            "WHERE docs_fts MATCH ?1 ORDER BY docs.score DESC, docs.id ASC LIMIT 20;",
            -1, &st_srank, NULL) != SQLITE_OK ||
        sqlite3_prepare_v2(sdb,
            "SELECT rowid FROM docs_fts WHERE docs_fts MATCH ?1 ORDER BY rowid ASC LIMIT 20;",
            -1, &st_match, NULL) != SQLITE_OK) {
        fprintf(stderr, "run_sqlite_search_arm: prepare failed: %s\n", sqlite3_errmsg(sdb));
        sqlite3_finalize(st_srank);
        sqlite3_finalize(st_match);
        sqlite3_close(sdb);
        return 1;
    }
    double open_ms = now_ms() - t0;
    MemSnap m_open = sample_proc_status();

    double tq1 = now_ms();
    sqlite3_stmt *s0 = qs[0].unranked ? st_match : st_srank;
    sqlite3_reset(s0);
    sqlite3_bind_text(s0, 1, qs[0].fts5, -1, SQLITE_STATIC);
    int64_t q1_pks[32];
    uint32_t q1_npks = 0u;
    int rc;
    while ((rc = sqlite3_step(s0)) == SQLITE_ROW) {
        if (q1_npks >= 20u) return 1;
        q1_pks[q1_npks++] = sqlite3_column_int64(s0, 0);
    }
    if (rc != SQLITE_DONE) return 1;
    double q1_ms = now_ms() - tq1;
    uint64_t q1_h = UINT64_C(14695981039346656037);
    q1_h = fnv1a_u64(q1_h, (uint64_t)q1_npks);
    for (uint32_t j = 0u; j < q1_npks; j++) {
        q1_h = fnv1a_u64(q1_h, (uint64_t)q1_pks[j]);
    }
    MemSnap m_q1 = sample_proc_status();

    uint64_t h = UINT64_C(14695981039346656037);
    double tq100 = now_ms();
    for (int i = 0; i < SEARCH_N_QUERIES; i++) {
        sqlite3_stmt *st = qs[i].unranked ? st_match : st_srank;
        sqlite3_reset(st);
        sqlite3_bind_text(st, 1, qs[i].fts5, -1, SQLITE_STATIC);
        int64_t pks[32];
        uint32_t npks = 0u;
        while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
            if (npks >= 20u) return 1;
            pks[npks++] = sqlite3_column_int64(st, 0);
        }
        if (rc != SQLITE_DONE) return 1;
        h = fnv1a_u64(h, (uint64_t)npks);
        for (uint32_t j = 0u; j < npks; j++) {
            h = fnv1a_u64(h, (uint64_t)pks[j]);
        }
    }
    double q100_ms = now_ms() - tq100;
    MemSnap m_q100 = sample_proc_status();

    sqlite3_finalize(st_srank);
    sqlite3_finalize(st_match);
    sqlite3_close(sdb);

    printf("{\"arm\":\"%s\",\"rows\":%" PRId64 ",\"open_ms\":%.3f,\"q1_ms\":%.3f,\"open_plus_q1_ms\":%.3f,\"q100_ms\":%.3f,"
           "\"mapped_segs\":0,\"sqlite_mmap_bytes\":%" PRId64 ",\"q1_parity_hash\":\"%016" PRIx64 "\",\"parity_hash\":\"%016" PRIx64 "\","
           "\"open_hwm_kib\":%" PRIu64 ",\"open_anon_kib\":%" PRIu64 ",\"open_file_kib\":%" PRIu64 ","
           "\"q1_hwm_kib\":%" PRIu64 ",\"q1_anon_kib\":%" PRIu64 ",\"q1_file_kib\":%" PRIu64 ","
           "\"q100_hwm_kib\":%" PRIu64 ",\"q100_anon_kib\":%" PRIu64 ",\"q100_file_kib\":%" PRIu64 "}\n",
           mmap_512m ? "sqlite3_fts5_mmap_512m" : "sqlite3_fts5_mmap_0", nrows, open_ms, q1_ms, open_ms + q1_ms, q100_ms,
           eff_mmap, q1_h, h,
           m_open.vm_hwm_kib, m_open.rss_anon_kib, m_open.rss_file_kib,
           m_q1.vm_hwm_kib, m_q1.rss_anon_kib, m_q1.rss_file_kib,
           m_q100.vm_hwm_kib, m_q100.rss_anon_kib, m_q100.rss_file_kib);
    return 0;
}

int main(int argc, char **argv) {
    const char *mode = NULL;
    const char *arm = NULL;
    const char *dir = NULL;
    int64_t nrows = 10000;
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--mode") == 0 && i + 1 < argc) mode = argv[++i];
        else if (strcmp(argv[i], "--arm") == 0 && i + 1 < argc) arm = argv[++i];
        else if (strcmp(argv[i], "--dir") == 0 && i + 1 < argc) dir = argv[++i];
        else if (strcmp(argv[i], "--rows") == 0 && i + 1 < argc) nrows = strtoll(argv[++i], NULL, 10);
    }
    if (mode == NULL || dir == NULL) {
        fprintf(stderr, "usage: bench_r2_reopen --mode <build|build-search|evict|run|run-search> --dir <d> [--rows <N>] [--arm <arm>]\n");
        return 2;
    }
    if (strcmp(mode, "evict") == 0) {
        int64_t res = evict_dir_recursive(dir);
        printf("{\"mincore_res\":%" PRId64 "}\n", res);
        return (res == 0) ? 0 : 1;
    }
    if (nrows < 100) {
        return 2;
    }
    if (strcmp(mode, "build") == 0) {
        return build_databases(dir, nrows);
    }
    if (strcmp(mode, "build-search") == 0) {
        return build_search_databases(dir, nrows);
    }
    if (strcmp(mode, "run") == 0 && arm != NULL) {
        if (strcmp(arm, "alien_mmap_on") == 0) return run_alien_arm(dir, nrows, true);
        if (strcmp(arm, "alien_mmap_off") == 0) return run_alien_arm(dir, nrows, false);
        if (strcmp(arm, "alien_v1_mmap_random") == 0)
            return run_alien_arm_v2(dir, nrows, "r2bench", arm, true, ADM_OPEN_VERIFY_FULL, true);
        if (strcmp(arm, "alien_v1_mmap_normal") == 0)
            return run_alien_arm_v2(dir, nrows, "r2bench", arm, true, ADM_OPEN_VERIFY_FULL, false);
        if (strcmp(arm, "alien_v2_full_mmap_on") == 0)
            return run_alien_arm_v2(dir, nrows, "r2bench_v2", arm, true, ADM_OPEN_VERIFY_FULL, false);
        if (strcmp(arm, "alien_v2_lazy_mmap_on") == 0)
            return run_alien_arm_v2(dir, nrows, "r2bench_v2", arm, true, ADM_OPEN_VERIFY_LAZY_BLOCK, false);
        if (strcmp(arm, "sqlite3_mmap_0") == 0) return run_sqlite_arm(dir, nrows, false);
        if (strcmp(arm, "sqlite3_mmap_512m") == 0) return run_sqlite_arm(dir, nrows, true);
    }
    if (strcmp(mode, "run-search") == 0 && arm != NULL) {
        if (strcmp(arm, "alien_mmap_on") == 0) return run_alien_search_arm(dir, nrows, true);
        if (strcmp(arm, "alien_mmap_off") == 0) return run_alien_search_arm(dir, nrows, false);
        if (strcmp(arm, "sqlite3_fts5_mmap_0") == 0) return run_sqlite_search_arm(dir, nrows, false);
        if (strcmp(arm, "sqlite3_fts5_mmap_512m") == 0) return run_sqlite_search_arm(dir, nrows, true);
    }
    return 2;
}
