/*
 * AlienDB Mobile Native C11 Core: End-to-End Multi-Profile Engine Integration
 * (profile_core_native, profile_search_native, profile_full_native) & Multi-Process
 * fork()/SIGKILL flock Exclusion + Crash-Recovery Test.
 *
 * Links ext/db_mobile/core/{adm_crc32c,adm_store_posix,adm_core}.c directly with
 * compiled lib/db_mobile/profile_{core,search,full}_native.o.
 *
 * Modes:
 *   - Default (profile 1 = core): full core E2E, undersized-buffer drain, close/reopen,
 *     fork()/SIGKILL cross-process flock exclusion + recovery, destroy.
 *   - Default (profile 2 = search): create DB, insert docs, register search index, live
 *     OP-SEARCH (ranked + keystroke cache hit) & OP-SEARCH-MATCHES (unranked), flush &
 *     encode ADMF/ADMD segments, checkpoint STRUCT-KIND-SEARCH to manifest, close, reopen,
 *     verify persisted search results survive reopen!
 *   - Default (profile 3 = full): create DB, insert docs, register search + vector sidecar,
 *     vec-put, live OP-SEARCH & OP-VECTOR-SEARCH, checkpoint, close, reopen cleanly, destroy.
 *   - `--keep-root <dir>`: (profile 2) keep the search-indexed DB under <dir> for cross-profile
 *     rejection testing.
 *   - `--expect-reject <dir> <db_name>`: (profile 1) open <db_name> under <dir> and assert
 *     adm_db_open fails closed with ADM_ERR_UNSUPPORTED_PLATFORM (STATUS-UNSUPPORTED-PROFILE).
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <sys/stat.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

extern int32_t alien_lib_init(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);
extern const char *alien_last_error(void);
extern int64_t adm_profile_level(void);
extern int64_t adm_serve_loop(void *ctx);
extern int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint64_t res_id);
extern int32_t alien_ext_bytes_unpin(int64_t slot_tok);
extern int32_t alien_ext_bytes_revoke(int64_t slot_tok);
extern int32_t alien_ext_bytes_va_reserve(uint64_t byte_len, uint64_t *out_res_id);
extern int32_t alien_ext_bytes_va_release(uint64_t res_id);
extern int64_t adm_open_r1(void);
extern int64_t adm_close_r1(int64_t h);
__attribute__((weak)) int64_t adm_vec_bind_incarnation_r1(int64_t h, int64_t inc_id);
__attribute__((weak)) int64_t adm_vec_reopen_ext_r1(int64_t h, const void *meta_ptr, int64_t meta_len,
                                                    int64_t slot_tok, void *dst_ptr, int64_t cap);

static bool find_single_ed_dir(const char *name_dir, char *out, size_t cap);

static int g_checks = 0;
static int g_fails = 0;

#define CHECK(cond, msg)                                                                  \
    do {                                                                                  \
        g_checks++;                                                                       \
        if (!(cond)) {                                                                    \
            fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));             \
            g_fails++;                                                                    \
        }                                                                                 \
    } while (0)

/* --------------------------------------------------------------------------
 * Minimal ADMQ/ADMR Mv encoder & decoder (matching lib/db_mobile/proto.aln)
 * -------------------------------------------------------------------------- */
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
    b->len = 0u;
    b->cap = 0u;
}

static void buf_reserve(Buf *b, size_t add) {
    if (b->len + add <= b->cap) {
        return;
    }
    size_t ncap = b->cap * 2u + add + 256u;
    b->data = (uint8_t *)realloc(b->data, ncap);
    b->cap = ncap;
}

static void buf_put(Buf *b, const void *p, size_t n) {
    buf_reserve(b, n);
    memcpy(b->data + b->len, p, n);
    b->len += n;
}

static void buf_u8(Buf *b, uint8_t v) { buf_put(b, &v, 1u); }
static void buf_u32(Buf *b, uint32_t v) {
    uint8_t t[4];
    adm_put_le32(t, v);
    buf_put(b, t, 4u);
}
static void buf_i64(Buf *b, int64_t v) {
    uint8_t t[8];
    adm_put_le64(t, (uint64_t)v);
    buf_put(b, t, 8u);
}

static void mv_null(Buf *b) { buf_u8(b, 0u); }
static void mv_bool(Buf *b, bool v) { buf_u8(b, v ? 2u : 1u); }
static void mv_int(Buf *b, int64_t v) { buf_u8(b, 3u); buf_i64(b, v); }
static void mv_real(Buf *b, double v) {
    uint64_t bits = 0u;
    memcpy(&bits, &v, sizeof(bits));
    buf_u8(b, 4u);
    uint8_t t[8];
    adm_put_le64(t, bits);
    buf_put(b, t, 8u);
}
static void mv_str(Buf *b, const char *s) {
    uint32_t n = (uint32_t)strlen(s);
    buf_u8(b, 5u);
    buf_u32(b, n);
    buf_put(b, s, n);
}
static void mv_bytes(Buf *b, const uint8_t *p, size_t n) {
    buf_u8(b, 6u);
    buf_u32(b, (uint32_t)n);
    if (n > 0u) buf_put(b, p, n);
}
static void mv_list(Buf *b, uint32_t cnt) { buf_u8(b, 7u); buf_u32(b, cnt); }

static void finish_admq(Buf *msg, uint32_t op, const Buf *body) {
    msg->len = 0u;
    uint32_t total = (uint32_t)(16u + body->len + 4u);
    buf_put(msg, "ADMQ", 4u);
    buf_u32(msg, 1u);
    buf_u32(msg, total);
    buf_u32(msg, op);
    buf_put(msg, body->data, body->len);
    uint32_t crc = adm_crc32c(msg->data, msg->len);
    buf_u32(msg, crc);
}

typedef struct MvCur {
    const uint8_t *p;
    size_t len;
    size_t pos;
} MvCur;

static bool admr_header_ok(const uint8_t *resp, size_t len, uint32_t *out_status, MvCur *cur) {
    if (len < 21u || memcmp(resp, "ADMR", 4u) != 0) return false;
    if (adm_get_le32(resp + 4) != 1u || adm_get_le32(resp + 8) != (uint32_t)len) return false;
    if (adm_get_le32(resp + len - 4u) != adm_crc32c(resp, len - 4u)) return false;
    *out_status = adm_get_le32(resp + 12);
    cur->p = resp + 16;
    cur->len = len - 20u;
    cur->pos = 0u;
    return true;
}

static bool mv_rd_list(MvCur *c, uint32_t *cnt) {
    if (c->pos + 5u > c->len || c->p[c->pos] != 7u) return false;
    *cnt = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    return true;
}

static bool mv_rd_bool(MvCur *c, bool *v) {
    if (c->pos + 1u > c->len || (c->p[c->pos] != 1u && c->p[c->pos] != 2u)) return false;
    *v = (c->p[c->pos] == 2u);
    c->pos += 1u;
    return true;
}

static bool mv_rd_int(MvCur *c, int64_t *v) {
    if (c->pos + 9u > c->len || c->p[c->pos] != 3u) return false;
    *v = (int64_t)adm_get_le64(c->p + c->pos + 1u);
    c->pos += 9u;
    return true;
}

static bool mv_rd_real(MvCur *c, double *v) {
    if (c->pos + 9u > c->len || c->p[c->pos] != 4u) return false;
    uint64_t bits = adm_get_le64(c->p + c->pos + 1u);
    memcpy(v, &bits, sizeof(*v));
    c->pos += 9u;
    return true;
}

static bool mv_rd_bytes_or_str(MvCur *c, uint8_t want_tag, const uint8_t **out_p, size_t *out_n) {
    if (c->pos + 5u > c->len || c->p[c->pos] != want_tag) return false;
    uint32_t n = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    if (c->pos + n > c->len) return false;
    *out_p = c->p + c->pos;
    *out_n = n;
    c->pos += n;
    return true;
}

static bool exec_ok(AdmDbHandle *db, uint32_t op, const Buf *body, uint8_t *resp, size_t rcap,
                    size_t *rlen, MvCur *cur) {
    Buf msg;
    buf_init(&msg, body->len + 32u);
    finish_admq(&msg, op, body);
    int32_t st = adm_db_exec_raw(db, msg.data, msg.len, resp, rcap, rlen);
    buf_free(&msg);
    if (st != ADM_OK) return false;
    uint32_t status = 999u;
    if (!admr_header_ok(resp, *rlen, &status, cur)) return false;
    if (status != 0u) {
        fprintf(stderr, "ADMR op=%u status=%u\n", op, status);
        return false;
    }
    return true;
}

static void build_create_3col_table(Buf *msg, const char *tbl_name, const uint8_t salt[8]) {
    Buf body;
    buf_init(&body, 2048u);
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1);
      mv_str(&body, tbl_name);
      mv_int(&body, 1);
      mv_str(&body, "id");
      mv_int(&body, 0);
      mv_int(&body, 0);
      mv_list(&body, 3u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "title"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 3); mv_str(&body, "rank"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_FULL);
    mv_int(&body, ADM_DUR_CLASS_POWER);
    mv_int(&body, INT64_C(8) * 1024 * 1024);
    mv_int(&body, 0);
    mv_int(&body, 1);
    mv_bytes(&body, salt, 8u);
    mv_int(&body, 1);
    finish_admq(msg, 1u, &body);
    buf_free(&body);
}

static bool do_checkpoint(AdmDbHandle *db, int64_t ckpt_id, uint8_t *resp, size_t rcap) {
    (void)ckpt_id;
    size_t rlen = 0u;
    return adm_db_maintain_checkpoint(db, resp, rcap, &rlen) == ADM_OK;
}

typedef struct DurFenceCtx {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    bool entered;
    bool release;
    uint64_t *heap_magic;
    uint64_t observed_after_sleep;
    AdmDbHandle *db;
    bool unreg_returned_early;
} DurFenceCtx;

static void dur_fence_cb(void *u, uint64_t from_lsn, uint64_t to_lsn) {
    (void)from_lsn;
    (void)to_lsn;
    DurFenceCtx *c = (DurFenceCtx *)u;
    pthread_mutex_lock(&c->mu);
    c->entered = true;
    pthread_cond_broadcast(&c->cv);
    while (!c->release) {
        pthread_cond_wait(&c->cv, &c->mu);
    }
    pthread_mutex_unlock(&c->mu);
    /* Read heap-allocated context AFTER unreg thread started waiting; must still be intact! */
    c->observed_after_sleep = *(c->heap_magic);
}

static void *dur_unreg_thread(void *u) {
    DurFenceCtx *c = (DurFenceCtx *)u;
    pthread_mutex_lock(&c->mu);
    while (!c->entered) {
        pthread_cond_wait(&c->cv, &c->mu);
    }
    pthread_mutex_unlock(&c->mu);
    /* Unregister MUST block until dur_fence_cb exits; then freeing heap_magic is 100% UAF-free. */
    (void)adm_db_set_durability_lost_cb(c->db, NULL, NULL);
    pthread_mutex_lock(&c->mu);
    if (!c->release) {
        c->unreg_returned_early = true;
    }
    pthread_mutex_unlock(&c->mu);
    *(c->heap_magic) = UINT64_C(0xDEADDEADDEADDEAD);
    free(c->heap_magic);
    c->heap_magic = NULL;
    return NULL;
}

static void *dur_release_thread(void *u) {
    DurFenceCtx *c = (DurFenceCtx *)u;
    pthread_mutex_lock(&c->mu);
    while (!c->entered) {
        pthread_cond_wait(&c->cv, &c->mu);
    }
    pthread_mutex_unlock(&c->mu);
    /* Give unreg_thread time to enter adm_db_set_durability_lost_cb and block on the fence. */
    struct timespec ts = { 0, 25000000L }; /* 25 ms */
    nanosleep(&ts, NULL);
    pthread_mutex_lock(&c->mu);
    c->release = true;
    pthread_cond_broadcast(&c->cv);
    pthread_mutex_unlock(&c->mu);
    return NULL;
}

static void rm_rf_dir(const char *path) {
    if (path == NULL || path[0] == '\0') return;
    struct stat st;
    if (lstat(path, &st) != 0) return;
    if (!S_ISDIR(st.st_mode)) {
        (void)unlink(path);
        return;
    }
    DIR *d = opendir(path);
    if (d != NULL) {
        struct dirent *ent = NULL;
        while ((ent = readdir(d)) != NULL) {
            if (strcmp(ent->d_name, ".") == 0 || strcmp(ent->d_name, "..") == 0) continue;
            char child[2048];
            int n = snprintf(child, sizeof(child), "%s/%s", path, ent->d_name);
            if (n > 0 && (size_t)n < sizeof(child)) {
                rm_rf_dir(child);
            }
        }
        closedir(d);
    }
    (void)rmdir(path);
}

struct DirectCrossThreadCtx {
    AdmShell *sh;
    AdmDbHandle *db;
    int32_t rc_get;
    int32_t rc_close;
    int32_t rc_destroy;
};

static void *wrong_thread_direct_all_fn(void *arg) {
    struct DirectCrossThreadCtx *c = (struct DirectCrossThreadCtx *)arg;
    uint8_t buf[64];
    size_t n = 0u;
    c->rc_get = adm_db_get_pk(c->db, 1, 42, buf, sizeof(buf), &n);
    c->rc_close = adm_db_close(c->db);
    c->rc_destroy = adm_shell_destroy(c->sh);
    return NULL;
}

struct SelfCloseCbCtx {
    AdmDbHandle *db;
    int32_t close_rc;
    int calls;
};

static void self_close_dur_cb(void *vctx, uint64_t from_lsn, uint64_t to_lsn) {
    struct SelfCloseCbCtx *c = (struct SelfCloseCbCtx *)vctx;
    (void)from_lsn;
    (void)to_lsn;
    c->calls++;
    c->close_rc = adm_db_close(c->db);
}

/* Locate the single edition directory path "<root>/<db_name>/ed-*" for on-disk audit assertions. */
static bool defopen_find_ed_dir(const char *root, const char *db_name, char *out, size_t out_cap) {
    char ndir[768];
    if (snprintf(ndir, sizeof(ndir), "%s/%s", root, db_name) >= (int)sizeof(ndir)) return false;
    DIR *d = opendir(ndir);
    if (d == NULL) return false;
    bool found = false;
    struct dirent *de;
    while ((de = readdir(d)) != NULL) {
        if (strncmp(de->d_name, "ed-", 3u) == 0) {
            if (snprintf(out, out_cap, "%s/%s", ndir, de->d_name) < (int)out_cap) {
                found = true;
            }
            break;
        }
    }
    closedir(d);
    return found;
}

/* Read maximum valid manifest generation across manifest.0 and manifest.1 directly from disk. */
static uint64_t read_disk_max_manifest_gen(const char *ed_dir) {
    uint64_t best = 0u;
    const char *names[2] = { "manifest.0", "manifest.1" };
    for (int i = 0; i < 2; i++) {
        char p[1536];
        if (snprintf(p, sizeof(p), "%s/%s", ed_dir, names[i]) >= (int)sizeof(p)) continue;
        int fd = open(p, O_RDONLY);
        if (fd < 0) continue;
        uint8_t buf[65536];
        ssize_t n = read(fd, buf, sizeof(buf));
        close(fd);
        AdmSlotHeader hdr;
        if (n == 65536 && adm_admn_slot_header(buf, 65536u, &hdr) == ADM_OK && hdr.generation > best) {
            best = hdr.generation;
        }
    }
    return best;
}

/* Count log-*.adml files in ed_dir and report total size of the single log if count == 1. */
static int count_disk_logs(const char *ed_dir, off_t *out_single_size) {
    if (out_single_size != NULL) *out_single_size = -1;
    DIR *d = opendir(ed_dir);
    if (d == NULL) return -1;
    int cnt = 0;
    off_t last_sz = -1;
    struct dirent *de;
    while ((de = readdir(d)) != NULL) {
        if (strncmp(de->d_name, "log-", 4u) == 0 && strstr(de->d_name, ".adml") != NULL) {
            char p[1536];
            if (snprintf(p, sizeof(p), "%s/%s", ed_dir, de->d_name) >= (int)sizeof(p)) continue;
            struct stat st;
            if (stat(p, &st) == 0) {
                last_sz = st.st_size;
                cnt++;
            }
        }
    }
    closedir(d);
    if (cnt == 1 && out_single_size != NULL) *out_single_size = last_sz;
    return cnt;
}

static void defopen_tamper_hook(AdmDbHandle *h, const char *seg_name, void *ctx) {
    (void)h;
    const char *ed_dir = (const char *)ctx;
    char p[1536];
    if (snprintf(p, sizeof(p), "%s/%s", ed_dir, seg_name) >= (int)sizeof(p)) return;
    int fd = open(p, O_RDWR);
    if (fd >= 0) {
        uint8_t b = 0u;
        if (pread(fd, &b, 1u, 100) == 1) {
            b ^= 0xFFu;
            (void)pwrite(fd, &b, 1u, 100);
        }
        close(fd);
    }
}

static void run_deferred_reopen_and_cutover_tests(AdmShell *dsh, const char *root) {
    CHECK(adm_shell_set_mmap_enabled(dsh, true) == ADM_OK, "defopen: enable mmap on direct shell");
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg;
    buf_init(&body, 65536u);
    buf_init(&msg, 65536u);

    uint8_t salt[8] = { 31, 32, 33, 34, 35, 36, 37, 38 };
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1); mv_str(&body, "items"); mv_int(&body, 1); mv_str(&body, "id");
      mv_int(&body, 0); mv_int(&body, 0);
      mv_list(&body, 2u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "body"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 256);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1); mv_int(&body, ADM_DUR_MODE_FULL); mv_int(&body, ADM_DUR_CLASS_POWER);
    mv_int(&body, UINT64_C(16) * 1024u * 1024u); mv_int(&body, 0); mv_int(&body, 1);
    mv_bytes(&body, salt, sizeof(salt)); mv_int(&body, 1);
    finish_admq(&msg, 1u, &body);
    CHECK(adm_db_create(dsh, "def_cutover_db", ADM_DUR_MODE_FULL, UINT64_C(16) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "defopen: adm_db_create");

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    CHECK(adm_db_open(dsh, "def_cutover_db", 1, &db, &w, &d) == ADM_OK && w == 1, "defopen: initial open");
    CHECK(adm_db_set_seg_format(db, 2) == ADM_OK, "defopen: set ADMS v2");

    /* Seed 1,600 rows (~160 KiB -> >= 3 ADMS v2 64 KiB blocks so lazy corruption targets block >= 1). */
    char vbuf[96];
    for (int batch = 0; batch < 16; batch++) {
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 100u);
        for (int j = 0; j < 100; j++) {
            int64_t pk = (int64_t)(batch * 100 + j + 1);
            snprintf(vbuf, sizeof(vbuf), "defopen-payload-row-%06lld-0123456789abcdef0123456789abcdef",
                     (long long)pk);
            mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
            mv_list(&body, 2u); mv_int(&body, pk);
              mv_list(&body, 2u); mv_int(&body, pk); mv_str(&body, vbuf);
        }
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
              "defopen: seed batch write");
    }

    /* 1. Atomic checkpoint active-log cutover: covered WAL deleted, single fresh 36-byte log active. */
    CHECK(adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) == ADM_OK,
          "defopen: checkpoint with atomic log cutover");
    CHECK(adm_db_close(db) == ADM_OK, "defopen: close after checkpoint");
    db = NULL;

    char ed_dir[1100];
    CHECK(defopen_find_ed_dir(root, "def_cutover_db", ed_dir, sizeof(ed_dir)), "defopen: locate ed_dir");
    off_t single_log_sz = -1;
    CHECK(count_disk_logs(ed_dir, &single_log_sz) == 1 && single_log_sz == 36,
          "defopen: checkpoint atomically cut over to single 36-byte header-only active log");
    uint64_t gen_post_ckpt = read_disk_max_manifest_gen(ed_dir);
    CHECK(gen_post_ckpt >= 2u, "defopen: post-checkpoint disk manifest gen >= 2");

    /* 2. Deferred clean writable reopen: reads succeed AND close emits 0 manifest writes & 0 new logs. */
    AdmOpenOptsV2 opts;
    memset(&opts, 0, sizeof(opts));
    opts.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    opts.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    opts.require_writable = 1;
    opts.mmap_override = 1;
    opts.open_verify = ADM_OPEN_VERIFY_LAZY_BLOCK;
    opts.seg_format_override = 2;

    CHECK(adm_db_open_with_opts2(dsh, "def_cutover_db", &opts, &db, &w, &d) == ADM_OK && w == 1 && d == 0,
          "defopen: deferred writable lazy_block reopen");
    CHECK(read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt && count_disk_logs(ed_dir, &single_log_sz) == 1,
          "defopen: deferred reopen emitted 0 manifest writes and 0 log rotations");

    uint8_t rbuf[512];
    size_t got = 0u;
    CHECK(adm_db_get_pk(db, 1, 1500, rbuf, sizeof(rbuf), &got) == ADM_OK && got > 0u,
          "defopen: direct R1 get_pk succeeds in PHASE-READY-DEFERRED");
    CHECK(adm_db_range_pk(db, 1, 10, 20, 20, resp, 262144u, &rlen) == ADM_OK && rlen > 0u,
          "defopen: direct R1 range_pk succeeds in PHASE-READY-DEFERRED");
    body.len = 0u; mv_list(&body, 0u); finish_admq(&msg, 7u, &body);
    CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "defopen: OP-STATS succeeds in PHASE-READY-DEFERRED");
    {
        /* H2: OP-STATS MUST normalize PHASE-READY-DEFERRED -> phase=4 (PHASE-READY) and read_only=false! */
        uint32_t sst = 999u, outer_c = 0u, s1_c = 0u;
        int64_t s_ph = -1, s_prof = -1, s_dm = -1, s_dc = -1;
        bool s_ro = true;
        MvCur scur;
        CHECK(admr_header_ok(resp, rlen, &sst, &scur) && sst == 0u &&
                  mv_rd_list(&scur, &outer_c) && outer_c == 2u &&
                  mv_rd_list(&scur, &s1_c) && s1_c == 8u &&
                  mv_rd_int(&scur, &s_ph) && mv_rd_int(&scur, &s_prof) &&
                  mv_rd_int(&scur, &s_dm) && mv_rd_int(&scur, &s_dc) &&
                  mv_rd_bool(&scur, &s_ro) && s_ph == 4 && !s_ro,
              "defopen: H2 OP-STATS normalizes PHASE-READY-DEFERRED to phase=4 and read_only=false");
    }
    body.len = 0u; mv_list(&body, 0u); finish_admq(&msg, 8u, &body);
    CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "defopen: OP-POLL succeeds in PHASE-READY-DEFERRED");
    {
        /* H2: OP-POLL MUST normalize PHASE-READY-DEFERRED -> read_only=false! */
        uint32_t pst = 999u, p_c = 0u, dirty_c = 0u;
        bool p_pois = true, p_ro = true, p_fence = true;
        MvCur pcur;
        CHECK(admr_header_ok(resp, rlen, &pst, &pcur) && pst == 0u &&
                  mv_rd_list(&pcur, &p_c) && p_c == 4u &&
                  mv_rd_list(&pcur, &dirty_c) && dirty_c == 0u &&
                  mv_rd_bool(&pcur, &p_pois) && mv_rd_bool(&pcur, &p_ro) && mv_rd_bool(&pcur, &p_fence) &&
                  !p_pois && !p_ro && !p_fence,
              "defopen: H2 OP-POLL normalizes PHASE-READY-DEFERRED to read_only=false");
    }
    {
        /* L4: adm_db_manifest_generation is a pure read-only getter (0 disk writes, 0 fsyncs!). */
        uint64_t fl0 = adm_shell_store(dsh)->faults.flush_file_count;
        uint64_t dfl0 = adm_shell_store(dsh)->faults.flush_dir_count;
        uint64_t got_gen = 0u;
        CHECK(adm_db_manifest_generation(db, &got_gen) == ADM_OK && got_gen == gen_post_ckpt &&
                  adm_shell_store(dsh)->faults.flush_file_count == fl0 &&
                  adm_shell_store(dsh)->faults.flush_dir_count == dfl0 &&
                  read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt,
              "defopen: L4 adm_db_manifest_generation does NOT force materialization or disk syncs");
    }
    {
        /* Framing/CRC + allowlist regression on healthy deferred handle: garbage, bad CRC, unknown op 999,
         * and lifecycle op 1 MUST NOT materialize or bump manifest generation! */
        uint64_t fl0 = adm_shell_store(dsh)->faults.flush_file_count;
        uint64_t dfl0 = adm_shell_store(dsh)->faults.flush_dir_count;
        uint8_t garb[24];
        memset(garb, 'X', sizeof(garb));
        uint32_t est = 999u;
        MvCur ecur;
        CHECK(adm_db_exec_raw(db, garb, sizeof(garb), resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 2u,
              "defopen: garbage frame returns ProtoBadLength (2) without materializing");
        /* Unknown op 999 with valid ADMQ framing/CRC -> ProtoBadCode (6), 0 disk syncs! */
        body.len = 0u; mv_list(&body, 0u); finish_admq(&msg, 999u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 6u,
              "defopen: unknown op 999 returns ProtoBadCode (6) without materializing");
        /* Corrupted CRC on OP-SUBSCRIBE (32) -> ProtoBadCrc (5), 0 disk syncs! */
        body.len = 0u; mv_list(&body, 0u); finish_admq(&msg, 32u, &body);
        msg.data[msg.len - 1u] ^= 0xFFu;
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 5u,
              "defopen: bad CRC on op 32 returns ProtoBadCrc (5) without materializing");
        /* Lifecycle OP-CREATE (1) and OP-OPEN-END (6) blocked fail-closed by adm_exec_raw_disallowed! */
        body.len = 0u; mv_list(&body, 0u); finish_admq(&msg, 1u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
              "defopen: raw OP-CREATE (1) blocked with ADM_ERR_BAD_ARG without materializing");
        {
            const uint8_t oe_salt[8] = {9u, 8u, 7u, 6u, 5u, 4u, 3u, 2u};
            body.len = 0u; mv_list(&body, 2u); mv_int(&body, 99); mv_bytes(&body, oe_salt, 8u);
            finish_admq(&msg, 6u, &body);
            CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
                  "defopen: raw OP-OPEN-END (6) blocked with ADM_ERR_BAD_ARG (zero phase desync)");
        }
        /* OP-SUBSCRIPTION-RESULT (34) missing sub -> ADMR 302, 0 disk syncs! */
        body.len = 0u; mv_list(&body, 1u); mv_int(&body, 999); finish_admq(&msg, 34u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 302u,
              "defopen: OP-SUBSCRIPTION-RESULT missing sub returns ADMR 302 without materializing");
        /* OP-MAINTAIN unknown act 999 -> ADMR 901, 0 disk syncs! */
        body.len = 0u; mv_list(&body, 1u); mv_int(&body, 999); finish_admq(&msg, 70u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 901u,
              "defopen: OP-MAINTAIN unknown act 999 returns ADMR 901 without materializing");
        /* OP-CHECKPOINT-READ-CHUNK (71) and OP-CHECKPOINT-ATTACH-EXT (72) without active ckpt -> ADMR 106, 0 syncs! */
        body.len = 0u; mv_list(&body, 3u); mv_str(&body, "seg-1-0.adms"); mv_int(&body, 0); mv_int(&body, 1024);
        finish_admq(&msg, 71u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 106u,
              "defopen: OP-CHECKPOINT-READ-CHUNK (71) idle returns ADMR 106 without materializing");
        {
            const uint8_t dummy_seg[4] = {1u, 2u, 3u, 4u};
            body.len = 0u; mv_list(&body, 2u); mv_str(&body, "seg-1-0.adms"); mv_bytes(&body, dummy_seg, 4u);
            finish_admq(&msg, 72u, &body);
            CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                      admr_header_ok(resp, rlen, &est, &ecur) && est == 106u,
                  "defopen: OP-CHECKPOINT-ATTACH-EXT (72) idle returns ADMR 106 without materializing");
        }
        /* OP-MAINTAIN close act 6 & 7 -> ADMR 0, 0 disk syncs! */
        body.len = 0u; mv_list(&body, 1u); mv_int(&body, 6); finish_admq(&msg, 70u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 0u,
              "defopen: OP-MAINTAIN close act 6 returns ADMR 0 without materializing");
        body.len = 0u; mv_list(&body, 1u); mv_int(&body, 7); finish_admq(&msg, 70u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &est, &ecur) && est == 0u,
              "defopen: OP-MAINTAIN close act 7 returns ADMR 0 without materializing");
        CHECK(adm_shell_store(dsh)->faults.flush_file_count == fl0 &&
                  adm_shell_store(dsh)->faults.flush_dir_count == dfl0 &&
                  read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt,
              "defopen: invalid/unknown/lifecycle/close raw ops performed 0 disk syncs & 0 manifest bump");
    }
    CHECK(adm_db_close(db) == ADM_OK, "defopen: close deferred handle with 0 mutations");
    db = NULL;
    CHECK(read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt && count_disk_logs(ed_dir, &single_log_sz) == 1 &&
              single_log_sz == 36,
          "defopen: read+close on deferred handle left disk manifest gen and 36B log untouched");

    /* 3. Deferred reopen -> raw OP-OPEN-END blocked, bad-CRC write returns ADMR 5 with 0 syncs,
     *    stale free-space drop (4 KiB) returns ADMR 110 with 0 manifest bump ->
     *    subsequent get_pk + restored-space write materialize open-end cleanly! */
    CHECK(adm_db_open_with_opts2(dsh, "def_cutover_db", &opts, &db, &w, &d) == ADM_OK && w == 1,
          "defopen: reopen for materialization test");
    {
        uint64_t fl0 = adm_shell_store(dsh)->faults.flush_file_count;
        uint64_t dfl0 = adm_shell_store(dsh)->faults.flush_dir_count;
        const uint8_t oe_salt[8] = {1u, 2u, 3u, 4u, 5u, 6u, 7u, 8u};
        body.len = 0u; mv_list(&body, 2u); mv_int(&body, 77); mv_bytes(&body, oe_salt, 8u);
        finish_admq(&msg, 6u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
              "defopen: raw OP-OPEN-END before write blocked with ADM_ERR_BAD_ARG");
        /* Bad-CRC adm_db_write_raw MUST return ADMR 5 (ProtoBadCrc) with 0 disk syncs & gen unchanged! */
        body.len = 0u; mv_list(&body, 2u); mv_list(&body, 0u); mv_int(&body, INT64_C(64) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        msg.data[msg.len - 1u] ^= 0xFFu;
        uint32_t bc_st = 999u;
        MvCur bc_cur;
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &bc_st, &bc_cur) && bc_st == 5u,
              "defopen: bad-CRC adm_db_write_raw returns ADMR 5 (ProtoBadCrc) without materializing");
        CHECK(adm_shell_store(dsh)->faults.flush_file_count == fl0 &&
                  adm_shell_store(dsh)->faults.flush_dir_count == dfl0 &&
                  read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt,
              "defopen: raw OP-OPEN-END + bad-CRC write kept manifest gen unchanged with 0 syncs");
    }
    CHECK(adm_db_get_pk(db, 1, 42, rbuf, sizeof(rbuf), &got) == ADM_OK, "defopen: read before first write");
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 9999);
        mv_list(&body, 2u); mv_int(&body, 9999); mv_str(&body, "after-deferred-materialize");
    mv_int(&body, INT64_C(100) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    {
        uint64_t fl0 = adm_shell_store(dsh)->faults.flush_file_count;
        uint64_t dfl0 = adm_shell_store(dsh)->faults.flush_dir_count;
        adm_shell_store(dsh)->faults.override_free_space = 4096;
        uint32_t sf_st = 999u;
        MvCur sf_cur;
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &sf_st, &sf_cur) && sf_st == 110u,
              "defopen: live free-space drop to 4 KiB returns ADMR 110 (EngAdmitStorageFull)");
        CHECK(adm_shell_store(dsh)->faults.flush_file_count == fl0 &&
                  adm_shell_store(dsh)->faults.flush_dir_count == dfl0 &&
                  read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt,
              "defopen: storage-full deferred rejection performed 0 disk syncs & 0 manifest bump");
        adm_shell_store(dsh)->faults.override_free_space = -1;
    }
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
          "defopen: first durable write materializes deferred open-end cleanly after space restored");
    CHECK(read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt + 1u,
          "defopen: first write materialized manifest gen + 1 on disk");

    /* 4. Failed checkpoint cutover (post-flush tamper readback rejection) abandons cleanly without losing WAL row 9999. */
    adm_test_set_ckpt_post_flush_hook(defopen_tamper_hook, ed_dir);
    int32_t bad_ckpt = adm_db_maintain_checkpoint(db, resp, 262144u, &rlen);
    adm_test_set_ckpt_post_flush_hook(NULL, NULL);
    CHECK(bad_ckpt == ADM_ERR_CORRUPT, "defopen: tampered checkpoint cutover fails closed with ADM_ERR_CORRUPT");
    CHECK(read_disk_max_manifest_gen(ed_dir) == gen_post_ckpt + 1u,
          "defopen: failed checkpoint cutover published ZERO manifest bump");
    CHECK(adm_db_close(db) == ADM_OK, "defopen: close after failed checkpoint");
    db = NULL;

    /* Reopen with FULL verify to prove both pre-checkpoint rows and WAL row 9999 survived cleanly! */
    AdmOpenOptsV2 full_opts = opts;
    full_opts.open_verify = ADM_OPEN_VERIFY_FULL;
    CHECK(adm_db_open_with_opts2(dsh, "def_cutover_db", &full_opts, &db, &w, &d) == ADM_OK && w == 1,
          "defopen: full-verify reopen after write+failed-ckpt succeeds");
    CHECK(adm_db_get_pk(db, 1, 1500, rbuf, sizeof(rbuf), &got) == ADM_OK &&
              adm_db_get_pk(db, 1, 9999, rbuf, sizeof(rbuf), &got) == ADM_OK,
          "defopen: full-verify reopen recovered both checkpointed row 1500 and WAL row 9999");
    /* Cleanly checkpoint row 9999 so a fresh lazy-block segment exists for corruption test #5. */
    CHECK(adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) == ADM_OK,
          "defopen: clean checkpoint after recovery");
    CHECK(adm_db_close(db) == ADM_OK, "defopen: close before lazy corruption test");
    db = NULL;

    /* 5. Flip 1 byte in unverified block >= 1 of seg-*-0.adms: deferred lazy_block reopen must fail closed on read. */
    char seg_path[1536] = { 0 };
    DIR *sd = opendir(ed_dir);
    if (sd != NULL) {
        struct dirent *de;
        while ((de = readdir(sd)) != NULL) {
            if (strncmp(de->d_name, "seg-", 4u) == 0 && strstr(de->d_name, "-0.adms") != NULL) {
                (void)snprintf(seg_path, sizeof(seg_path), "%s/%s", ed_dir, de->d_name);
            }
        }
        closedir(sd);
    }
    CHECK(seg_path[0] != '\0', "defopen: located row segment for lazy corruption test");
    int sfd = open(seg_path, O_RDWR);
    struct stat sst;
    CHECK(sfd >= 0 && fstat(sfd, &sst) == 0 && sst.st_size > 80000, "defopen: row segment > 80 KiB");
    if (sfd >= 0 && sst.st_size > 80000) {
        uint8_t b = 0u;
        off_t flip_off = (off_t)(sst.st_size - 4096); /* inside last payload block, well before ADMB footer */
        if (flip_off < 70000) flip_off = 70000;
        CHECK(pread(sfd, &b, 1u, flip_off) == 1, "defopen: read target byte");
        b ^= 0xFFu;
        CHECK(pwrite(sfd, &b, 1u, flip_off) == 1, "defopen: flip 1 byte in unverified lazy block");
        close(sfd);
    }
    CHECK(adm_db_open_with_opts2(dsh, "def_cutover_db", &opts, &db, &w, &d) == ADM_OK && w == 1,
          "defopen: deferred lazy_block open defers block >= 1 check until read");
    int32_t cor_rc = adm_db_get_pk(db, 1, 9999, rbuf, sizeof(rbuf), &got);
    if (cor_rc == ADM_OK) {
        /* Scan range across all rows to guarantee touching the flipped block! */
        cor_rc = adm_db_range_pk(db, 1, 1, 9999, 2000, resp, 262144u, &rlen);
    }
    CHECK(cor_rc == ADM_ERR_CORRUPT, "defopen: lazy read of corrupted block fails closed with ADM_ERR_CORRUPT");
    uint64_t gen_pre_qwrite = read_disk_max_manifest_gen(ed_dir);
    uint64_t qfl0 = adm_shell_store(dsh)->faults.flush_file_count;
    uint64_t qdfl0 = adm_shell_store(dsh)->faults.flush_dir_count;
    MvCur qcur;
    uint32_t qst = 0u;
    /* On quarantined deferred handle, garbage frame MUST return ProtoBadMagic (2), NOT fake 914! */
    {
        uint8_t garb[24];
        memset(garb, 'X', sizeof(garb));
        uint32_t gst = 999u;
        MvCur gcur;
        CHECK(adm_db_exec_raw(db, garb, sizeof(garb), resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &gst, &gcur) && gst == 2u,
              "defopen: garbage frame on quarantined deferred handle returns ProtoBadLength (2), never fake 914");
    }
    /* Undersized resp_cap (< 21 B) on genuine 914 reply MUST stash reply for adm_db_read_response! */
    {
        uint8_t tiny[4];
        size_t need_len = 0u;
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, tiny, sizeof(tiny), &need_len) ==
                  ADM_ERR_CAPACITY_EXCEEDED && need_len == 21u,
              "defopen: undersized resp_cap on quarantined deferred write returns CAPACITY_EXCEEDED (need=21)");
        CHECK(adm_db_read_response(db, resp, 262144u, &rlen) == ADM_OK && rlen == 21u &&
                  admr_header_ok(resp, rlen, &qst, &qcur) && qst == 914u,
              "defopen: adm_db_read_response retrieves stashed 21B ADMR STATUS-CORRUPT (914) cleanly");
    }
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
              admr_header_ok(resp, rlen, &qst, &qcur) && qst == 914u,
          "defopen: subsequent write on lazy-corrupted deferred handle returns ADMR STATUS-CORRUPT (914)");
    CHECK(read_disk_max_manifest_gen(ed_dir) == gen_pre_qwrite &&
              adm_shell_store(dsh)->faults.flush_file_count == qfl0 &&
              adm_shell_store(dsh)->faults.flush_dir_count == qdfl0,
          "defopen: M1 rejected write on quarantined deferred handle performs 0 disk syncs & 0 manifest bump");
    CHECK(adm_db_close(db) == ADM_OK, "defopen: close corrupted handle cleanly");
    CHECK(adm_db_destroy(dsh, "def_cutover_db") == ADM_OK, "defopen: destroy test db");

    /* 6. C2 regression: SyncReplica writable deferred reopen + synced write + checkpoint + reopen! */
    {
        uint8_t ssalt[8] = { 41, 42, 43, 44, 45, 46, 47, 48 };
        body.len = 0u;
        mv_list(&body, 9u);
        mv_list(&body, 1u);
          mv_list(&body, 7u);
          mv_int(&body, 1); mv_str(&body, "sitems"); mv_int(&body, 1); mv_str(&body, "id");
          mv_int(&body, 1); mv_int(&body, 1); /* SyncCell synced table */
          mv_list(&body, 2u);
            mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
            mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
            mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
            mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "body"); mv_int(&body, 3);
            mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 256);
            mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_int(&body, 1); mv_int(&body, ADM_DUR_MODE_FULL); mv_int(&body, ADM_DUR_CLASS_POWER);
        mv_int(&body, UINT64_C(16) * 1024u * 1024u); mv_int(&body, 0); mv_int(&body, 1);
        mv_bytes(&body, ssalt, sizeof(ssalt)); mv_int(&body, 1);
        finish_admq(&msg, 1u, &body);
        CHECK(adm_db_create(dsh, "def_sync_db", ADM_DUR_MODE_FULL, UINT64_C(16) * 1024u * 1024u,
                            msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "defopen-c2: create synced db");

        AdmDbHandle *sdb = NULL;
        CHECK(adm_db_open(dsh, "def_sync_db", 1, &sdb, &w, &d) == ADM_OK && w == 1, "defopen-c2: initial open");
        CHECK(adm_db_set_seg_format(sdb, 2) == ADM_OK, "defopen-c2: set ADMS v2");
        /* Bind sync group 42, insert row 1, checkpoint (atomic cutover to 36B header-only log + ADRG), close! */
        body.len = 0u;
        mv_list(&body, 2u); mv_int(&body, 42); mv_int(&body, INT64_C(64) * 1024 * 1024);
        finish_admq(&msg, 48u, &body);
        uint32_t cgst = 999u;
        MvCur cgcur;
        CHECK(adm_db_sync_step_durable(sdb, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &cgst, &cgcur) && cgst == 0u,
              "defopen-c2: OP-SYNC-CREATE-GROUP succeeds");
        body.len = 0u;
        mv_list(&body, 3u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 1);
            mv_list(&body, 2u); mv_int(&body, 1); mv_str(&body, "synced-row-1");
        mv_int(&body, INT64_C(64) * 1024 * 1024);
        mv_int(&body, 1000);
        finish_admq(&msg, 16u, &body);
        uint32_t sw1st = 999u;
        CHECK(adm_db_write_raw(sdb, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &sw1st, &cgcur) && sw1st == 0u,
              "defopen-c2: write synced row 1");
        CHECK(adm_db_maintain_checkpoint(sdb, resp, 262144u, &rlen) == ADM_OK, "defopen-c2: checkpoint ADRG+cutover");
        CHECK(adm_db_close(sdb) == ADM_OK, "defopen-c2: close after checkpoint");
        sdb = NULL;

        char sed_dir[1100];
        CHECK(defopen_find_ed_dir(root, "def_sync_db", sed_dir, sizeof(sed_dir)), "defopen-c2: locate ed_dir");
        uint64_t sgen0 = read_disk_max_manifest_gen(sed_dir);
        CHECK(adm_db_open_with_opts2(dsh, "def_sync_db", &opts, &sdb, &w, &d) == ADM_OK && w == 1 && d == 0,
              "defopen-c2: deferred writable reopen of synced DB");
        CHECK(read_disk_max_manifest_gen(sed_dir) == sgen0,
              "defopen-c2: deferred synced reopen emitted 0 manifest writes");
        /* Write synced row 2 (exercises SyncReplica local upsert after deferred materialization!). */
        body.len = 0u;
        mv_list(&body, 3u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 2);
            mv_list(&body, 2u); mv_int(&body, 2); mv_str(&body, "synced-row-2-after-deferred");
        mv_int(&body, INT64_C(64) * 1024 * 1024);
        mv_int(&body, 2000);
        finish_admq(&msg, 16u, &body);
        uint32_t sw2st = 999u;
        CHECK(adm_db_write_raw(sdb, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &sw2st, &cgcur) && sw2st == 0u,
              "defopen-c2: SyncReplica write succeeds on deferred writable reopen (not locked read-only!)");
        CHECK(read_disk_max_manifest_gen(sed_dir) == sgen0 + 1u,
              "defopen-c2: synced write materialized deferred open-end gen + 1");
        CHECK(adm_db_get_pk(sdb, 1, 2, rbuf, sizeof(rbuf), &got) == ADM_OK && got > 0u,
              "defopen-c2: read back synced row 2");
        CHECK(adm_db_close(sdb) == ADM_OK, "defopen-c2: close synced db");
        CHECK(adm_db_destroy(dsh, "def_sync_db") == ADM_OK, "defopen-c2: destroy synced db");
    }

    buf_free(&body);
    buf_free(&msg);
    free(resp);
}

static void run_direct_shell_test(const AdmConfig *cfg) {
    AdmShell *dsh = NULL;
    CHECK(adm_shell_create_direct(cfg, &dsh) == ADM_OK && dsh != NULL, "adm_shell_create_direct");
    adm_shell_store(dsh)->faults.override_class = ADM_DUR_CLASS_POWER;

    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);

    uint8_t salt[8] = {11, 22, 33, 44, 55, 66, 77, 88};
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1); mv_str(&body, "items"); mv_int(&body, 1); mv_str(&body, "id");
      mv_int(&body, 0); mv_int(&body, 0);
      mv_list(&body, 2u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "name"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 256);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1); mv_int(&body, ADM_DUR_MODE_FULL); mv_int(&body, ADM_DUR_CLASS_POWER);
    mv_int(&body, UINT64_C(8) * 1024u * 1024u); mv_int(&body, 0); mv_int(&body, 1);
    mv_bytes(&body, salt, sizeof(salt)); mv_int(&body, 1);
    finish_admq(&msg, 1u, &body);
    CHECK(adm_db_create(dsh, "direct_r1_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "direct shell adm_db_create");

    AdmDbHandle *ddb = NULL;
    int32_t dw = 0, dd = 0;
    CHECK(adm_db_open(dsh, "direct_r1_db", 1, &ddb, &dw, &dd) == ADM_OK && dw == 1,
          "direct shell adm_db_open");

    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 42);
        mv_list(&body, 2u); mv_int(&body, 42); mv_str(&body, "direct-r1");
    mv_int(&body, INT64_C(100) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    CHECK(adm_db_write_raw(ddb, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
          "direct shell adm_db_write_raw");

    size_t dlen = 0u;
    CHECK(adm_db_get_pk(ddb, 1, 42, resp, 262144u, &dlen) == ADM_OK && dlen > 7u,
          "direct shell adm_db_get_pk succeeds on owner thread");
    size_t rglen = 0u;
    CHECK(adm_db_range_pk(ddb, 1, 40, 45, 10, resp, 262144u, &rglen) == ADM_OK && rglen > 5u,
          "direct shell adm_db_range_pk succeeds on owner thread");

    /* Disjoint short-buffer size-probe ABI regression (must report CAPACITY_EXCEEDED + exact 7 / 5, NOT POISONED/BAD_RECORD). */
    size_t need_get = 0u, need_rng = 0u;
    CHECK(adm_db_get_pk(ddb, 1, 999999, NULL, 0u, &need_get) == ADM_ERR_CAPACITY_EXCEEDED && need_get == 7u,
          "short-buf probe on missing PK returns CAPACITY_EXCEEDED with exact len=7");
    CHECK(adm_db_range_pk(ddb, 1, 500, 510, 10, NULL, 0u, &need_rng) == ADM_ERR_CAPACITY_EXCEEDED && need_rng == 5u,
          "short-buf probe on empty range returns CAPACITY_EXCEEDED with exact len=5");
    CHECK(adm_db_get_pk(ddb, 999, 42, resp, 262144u, &dlen) == ADM_ERR_NOT_FOUND,
          "direct get on missing table returns ADM_ERR_NOT_FOUND");

    /* Overflow-safe delta range scan across extreme i61 bounds (must return PK=42 without trapping). */
    const int64_t i61_min = -(INT64_C(1) << 60);
    const int64_t i61_max = (INT64_C(1) << 60) - 1;
    CHECK(adm_db_range_pk(ddb, 1, i61_min, i61_max, 50, resp, 262144u, &rglen) == ADM_OK && rglen > 5u,
          "wide delta range [-2^60 .. 2^60-1] returns visible rows");
    CHECK(adm_db_range_pk(ddb, 1, i61_min, i61_max - 199, 50, resp, 262144u, &rglen) == ADM_OK && rglen > 5u,
          "wide delta range [-2^60 .. 2^60-200] returns visible rows without strbuf trap");
    CHECK(adm_db_range_pk(ddb, 1, i61_min - 1, 100, 50, resp, 262144u, &rglen) == ADM_ERR_BAD_ARG,
          "out-of-i61 lo rejected with ADM_ERR_BAD_ARG");

    /* Non-owner thread must fail closed with ADM_ERR_LOCKED on get, close, AND destroy without mutating state. */
    struct DirectCrossThreadCtx cctx = { dsh, ddb, 0, 0, 0 };
    pthread_t wth;
    CHECK(pthread_create(&wth, NULL, wrong_thread_direct_all_fn, &cctx) == 0, "spawn wrong-thread direct check");
    pthread_join(wth, NULL);
    CHECK(cctx.rc_get == ADM_ERR_LOCKED && cctx.rc_close == ADM_ERR_LOCKED && cctx.rc_destroy == ADM_ERR_LOCKED,
          "direct shell fails closed with ADM_ERR_LOCKED on non-owner get/close/destroy");
    CHECK(adm_db_get_pk(ddb, 1, 42, resp, 262144u, &dlen) == ADM_OK && dlen > 7u,
          "direct handle remains intact on owner thread after rejected non-owner close");

    /* When running on profile_full (level == 3), test direct-mode R1 FFI owner binding, short-cap, null-dst,
     * and cross-handle slot_tok rejection with explicit slot_tok liveness assertions (Opus M4; Sol #1, #15). */
    if (adm_db_profile_level(dsh) >= 3 && adm_vec_reopen_ext_r1 != NULL && adm_vec_bind_incarnation_r1 != NULL) {
        int64_t h_a = adm_open_r1();
        int64_t h_b = adm_open_r1();
        CHECK(h_a > 0 && h_b > 0 && h_a != h_b, "direct-p2vec: open two live R1 handles on same TC");
        CHECK(adm_vec_bind_incarnation_r1(h_a, 999999) == 0 &&
                  adm_vec_bind_incarnation_r1(h_b, 888888) == 0,
              "direct-p2vec: bind distinct incarnation tags to h_a and h_b");
        /* Re-binding h_a to a different incarnation tag must fail closed! */
        CHECK(adm_vec_bind_incarnation_r1(h_a, 777777) == ADM_ABI_ERR_BAD_HANDLE,
              "direct-p2vec: re-binding incarnation tag to different value rejected");

        uint8_t dummy_admh[92];
        memset(dummy_admh, 0, sizeof(dummy_admh));
        memcpy(dummy_admh, "ADMH", 4u);
        adm_put_le32(dummy_admh + 4u, 1u);
        adm_put_le32(dummy_admh + 8u, 1u);
        adm_put_le32(dummy_admh + 12u, 1u);
        adm_put_le32(dummy_admh + 16u, 4u);
        adm_put_le32(dummy_admh + 24u, 16u);
        adm_put_le32(dummy_admh + 28u, 100u);
        adm_put_le32(dummy_admh + 32u, 0xFFFFFFFFu);
        adm_put_le32(dummy_admh + 36u, 0xFFFFFFFFu);
        adm_put_le32(dummy_admh + 48u, 80u);
        adm_put_le32(dummy_admh + 52u, 80u);
        adm_put_le32(dummy_admh + 56u, 88u);
        adm_put_le32(dummy_admh + 60u, 88u);
        adm_put_le32(dummy_admh + 88u, adm_crc32c(dummy_admh, 88u));

        int64_t tok = alien_ext_bytes_register(dummy_admh, sizeof(dummy_admh), 999999u, 0u, 0u);
        CHECK(tok > 0, "direct-p2vec: register test ext-bytes slot_tok");

        uint8_t meta[64];
        memset(meta, 0, sizeof(meta));
        adm_put_le64(meta + 0u, 999999u);
        adm_put_le64(meta + 8u, 55u);
        adm_put_le64(meta + 16u, 1u);
        adm_put_le64(meta + 24u, 4194304u);
        adm_put_le32(meta + 32u, 1u);
        const char *imp = "vec-import-99-55";
        memcpy(meta + 36u, imp, strlen(imp));
        size_t mlen = 36u + strlen(imp);

        uint8_t ack[512];
        /* Short ack buffer (< 512) -> ADM_ABI_ERR_RANGE (-4), handle & slot_tok stay live! */
        CHECK(adm_vec_reopen_ext_r1(h_a, meta, (int64_t)mlen, tok, ack, 256) == ADM_ABI_ERR_RANGE,
              "direct-p2vec: short cap (<512) returns ADM_ABI_ERR_RANGE before take/wrap");
        /* Null dst -> ADM_ABI_ERR_SPAN (-2), handle & slot_tok stay live! */
        CHECK(adm_vec_reopen_ext_r1(h_a, meta, (int64_t)mlen, tok, NULL, 512) == ADM_ABI_ERR_SPAN,
              "direct-p2vec: null dst returns ADM_ABI_ERR_SPAN before take/wrap");
        /* Cross-handle owner rejection (h_a meta/tok passed to h_b) -> ADM_ABI_ERR_BAD_HANDLE (-1)! */
        CHECK(adm_vec_reopen_ext_r1(h_b, meta, (int64_t)mlen, tok, ack, 512) == ADM_ABI_ERR_BAD_HANDLE,
              "direct-p2vec: cross-handle owner mismatch rejected with ADM_ABI_ERR_BAD_HANDLE");
        /* Even on matching h_a, missing trusted host one-use pending bind -> ADM_ABI_ERR_BAD_HANDLE (-1)! */
        CHECK(adm_vec_reopen_ext_r1(h_a, meta, (int64_t)mlen, tok, ack, 512) == ADM_ABI_ERR_BAD_HANDLE,
              "direct-p2vec: missing trusted pending bind on h_a rejected with ADM_ABI_ERR_BAD_HANDLE");
        /* Verify both handles remain IDLE and slot_tok is still live (unpin + revoke == 0)! */
        CHECK(adm_close_r1(h_a) == 0 && adm_close_r1(h_b) == 0,
              "direct-p2vec: both handles remained clean IDLE and closed cleanly");
        CHECK(alien_ext_bytes_unpin(tok) == 0 && alien_ext_bytes_revoke(tok) == 0,
              "direct-p2vec: slot_tok remained live and revocable cleanly after all rejected calls");
    }

    /* Reentrant self-close inside durability-loss callback must return ADM_ERR_LOCKED without deadlock/UAF. */
    struct SelfCloseCbCtx scctx = { ddb, 0, 0 };
    CHECK(adm_db_set_durability_lost_cb(ddb, self_close_dur_cb, &scctx) == ADM_OK,
          "register self-close durability-loss callback");
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 43);
        mv_list(&body, 2u); mv_int(&body, 43); mv_str(&body, "dur-loss-test");
    mv_int(&body, INT64_C(100) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    adm_shell_store(dsh)->faults.fail_op = ADM_FAULT_FILE_FLUSH;
    adm_shell_store(dsh)->faults.fail_countdown = 0;
    adm_shell_store(dsh)->faults.fail_once = true;
    int32_t wloss_rc = adm_db_write_raw(ddb, msg.data, msg.len, 1, resp, 262144u, &rlen);
    adm_shell_store(dsh)->faults.fail_op = ADM_FAULT_NONE;
    CHECK(wloss_rc == ADM_ERR_DURABILITY_LOST || wloss_rc == ADM_ERR_IO,
          "write with fail_fsync reports durability loss");
    CHECK(scctx.calls >= 1 && scctx.close_rc == ADM_ERR_LOCKED,
          "self-close inside durability-loss callback returned ADM_ERR_LOCKED without deadlock/UAF");
    CHECK(adm_db_set_durability_lost_cb(ddb, NULL, NULL) == ADM_OK, "clear durability-loss callback");

    CHECK(adm_db_close(ddb) == ADM_OK, "direct shell close db");
    CHECK(adm_db_destroy(dsh, "direct_r1_db") == ADM_OK, "direct shell destroy db");
    run_deferred_reopen_and_cutover_tests(dsh, cfg->root_dir);
    CHECK(adm_shell_destroy(dsh) == ADM_OK, "direct shell destroy");
    buf_free(&body);
    buf_free(&msg);
    free(resp);
}

/* --------------------------------------------------------------------------
 * Profile 1 (core) end-to-end + fork()/SIGKILL flock recovery
 * -------------------------------------------------------------------------- */
static void run_core_tests(AdmShell *sh, const char *root, const char *tmpdir) {
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);

    uint8_t salt1[8];
    CHECK(adm_shell_random_bytes(salt1, sizeof(salt1)) == ADM_OK, "random salt");
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1);
      mv_str(&body, "items");
      mv_int(&body, 1);
      mv_str(&body, "id");
      mv_int(&body, 0);
      mv_int(&body, 0);
      mv_list(&body, 2u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "title"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_FULL);
    mv_int(&body, ADM_DUR_CLASS_POWER);
    mv_int(&body, INT64_C(8) * 1024 * 1024);
    mv_int(&body, 0);
    mv_int(&body, 1);
    mv_bytes(&body, salt1, sizeof(salt1));
    mv_int(&body, 1);
    finish_admq(&msg, 1u, &body);

    CHECK(adm_db_create(sh, "real_e2e_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "public adm_db_create executes OP-CREATE + S4 storage");
    CHECK(rlen >= ADM_ADMP_MIN_BYTES, "adm_db_create returned ADMR response");
    CHECK(adm_shell_reserved_slots(sh) == 0u && adm_shell_reserved_bytes(sh) == 0u,
          "adm_db_create released reservations");

    AdmDbHandle *db = NULL;
    int32_t writable = 0, degraded = 0;
    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_OK,
          "public adm_db_open completes full recovery internally");
    CHECK(db != NULL && writable == 1 && degraded == 0, "opened handle is writable and not degraded");
    CHECK(adm_shell_destroy(sh) == ADM_ERR_LOCKED, "adm_shell_destroy rejects while DB open");

    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u);
      mv_int(&body, 1);
      mv_int(&body, 1);
      mv_list(&body, 2u);
        mv_int(&body, 42);
        mv_list(&body, 2u);
          mv_int(&body, 42);
          mv_str(&body, "hello-native-core");
    mv_int(&body, INT64_C(100) * 1024 * 1024);

    MvCur cur;
    uint32_t cnt = 0u;
    finish_admq(&msg, 16u, &body);
    /* Regression (Opus M1): adm_db_exec_raw MUST reject raw OP-WRITE, OP-PERSISTED, OP-FLUSHED, and OP-MAINTAIN 1/2! */
    CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
          "adm_db_exec_raw rejects raw OP-WRITE (16) fail-closed");
    {
        Buf b2, m2;
        buf_init(&b2, 64u); buf_init(&m2, 96u);
        mv_list(&b2, 1u); mv_int(&b2, 1);
        finish_admq(&m2, 64u, &b2);
        CHECK(adm_db_exec_raw(db, m2.data, m2.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
              "adm_db_exec_raw rejects raw OP-PERSISTED (64)");
        finish_admq(&m2, 65u, &b2);
        CHECK(adm_db_exec_raw(db, m2.data, m2.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
              "adm_db_exec_raw rejects raw OP-FLUSHED (65)");
        b2.len = 0u; mv_list(&b2, 3u); mv_int(&b2, 1); mv_int(&b2, 9); mv_int(&b2, INT64_C(64) * 1024 * 1024);
        finish_admq(&m2, 70u, &b2);
        CHECK(adm_db_exec_raw(db, m2.data, m2.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
              "adm_db_exec_raw rejects raw OP-MAINTAIN action 1 (ckpt-start)");
        b2.len = 0u; mv_list(&b2, 3u); mv_int(&b2, 2); mv_int(&b2, 9); mv_bytes(&b2, salt1, 8u);
        finish_admq(&m2, 70u, &b2);
        CHECK(adm_db_exec_raw(db, m2.data, m2.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
              "adm_db_exec_raw rejects raw OP-MAINTAIN action 2 (rotate-start)");
        buf_free(&m2); buf_free(&b2);
    }

    uint32_t wst0 = 999u;
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
              admr_header_ok(resp, rlen, &wst0, &cur) && wst0 == 0u,
          "real engine adm_db_write_raw immediately after adm_db_open");

    /* Test undersized response buffer on OP-GET -> CAPACITY_EXCEEDED -> adm_db_read_response drains cleanly! */
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    finish_admq(&msg, 18u, &body);
    uint8_t tiny[8];
    size_t need_len = 0u;
    CHECK(adm_db_exec_raw(db, msg.data, msg.len, tiny, sizeof(tiny), &need_len) == ADM_ERR_CAPACITY_EXCEEDED &&
              need_len >= ADM_ADMP_MIN_BYTES,
          "undersized resp_cap returns CAPACITY_EXCEEDED with exact needed length");
    size_t drained_len = 0u;
    CHECK(adm_db_read_response(db, resp, 262144u, &drained_len) == ADM_OK && drained_len == need_len,
          "adm_db_read_response drains pending response cleanly without wedging slot");
    uint32_t st_code = 999u;
    bool found = false;
    CHECK(admr_header_ok(resp, drained_len, &st_code, &cur) && st_code == 0u &&
              mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found,
          "row 42 decoded from drained response");

    CHECK(adm_db_close(db) == ADM_OK, "close real_e2e_db");
    db = NULL;
    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_OK,
          "reopen real_e2e_db completes log-2 replay internally");
    CHECK(writable == 1 && degraded == 0, "reopened handle writable");

    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "real engine OP-GET #2 after reopen");
    found = false;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found,
          "row 42 survived close & public adm_db_open reopen");

    /* Direct R1 in-process read APIs: adm_db_get_pk & adm_db_range_pk (hit, miss, undersized, bad range). */
    {
        size_t glen = 0u;
        CHECK(adm_db_get_pk(db, 1, 42, resp, 262144u, &glen) == ADM_OK && glen > 7u,
              "adm_db_get_pk returns hit for pk=42");
        MvCur gcur = { resp, glen, 0u };
        uint32_t gcnt = 0u, gpair = 0u, gcols = 0u;
        bool gfound = false;
        int64_t gpk = 0, grpk = 0;
        CHECK(mv_rd_list(&gcur, &gcnt) && gcnt == 2u && mv_rd_bool(&gcur, &gfound) && gfound &&
                  mv_rd_list(&gcur, &gpair) && gpair == 2u && mv_rd_int(&gcur, &gpk) && gpk == 42 &&
                  mv_rd_list(&gcur, &gcols) && gcols == 2u && mv_rd_int(&gcur, &grpk) && grpk == 42,
              "adm_db_get_pk decoded pk=42 cleanly");
        size_t mlen = 0u;
        CHECK(adm_db_get_pk(db, 1, 999, resp, 262144u, &mlen) == ADM_OK && mlen == 7u,
              "adm_db_get_pk returns 7-byte miss for pk=999");
        uint8_t tiny_g[4];
        size_t need_g = 0u;
        CHECK(adm_db_get_pk(db, 1, 42, tiny_g, sizeof(tiny_g), &need_g) == ADM_ERR_CAPACITY_EXCEEDED &&
                  need_g == glen,
              "adm_db_get_pk undersized buffer returns CAPACITY_EXCEEDED with exact need");

        size_t rglen = 0u;
        CHECK(adm_db_range_pk(db, 1, 40, 45, 50, resp, 262144u, &rglen) == ADM_OK && rglen > 5u,
              "adm_db_range_pk [40..45] succeeds");
        MvCur rgcur = { resp, rglen, 0u };
        uint32_t rgcnt = 0u;
        CHECK(mv_rd_list(&rgcur, &rgcnt) && rgcnt == 1u,
              "adm_db_range_pk [40..45] returned 1 row");
        size_t need_rg = 0u;
        CHECK(adm_db_range_pk(db, 1, 40, 45, 50, tiny_g, sizeof(tiny_g), &need_rg) == ADM_ERR_CAPACITY_EXCEEDED &&
                  need_rg == rglen,
              "adm_db_range_pk undersized buffer returns CAPACITY_EXCEEDED with exact need");
        CHECK(adm_db_range_pk(db, 1, 50, 40, 50, resp, 262144u, &rglen) == ADM_ERR_BAD_ARG,
              "adm_db_range_pk rejects lo > hi with BAD_ARG");
    }
    CHECK(adm_db_close(db) == ADM_OK, "close reopened real_e2e_db");

    /* Part B: Real multi-process fork() / kill(SIGKILL) cross-process flock exclusion & crash recovery! */
    int pfd[2] = {-1, -1};
    bool pipe_ok = (pipe(pfd) == 0);
    CHECK(pipe_ok, "pipe for fork sync");
    if (pipe_ok) {
        pid_t pid = fork();
        if (pid == 0) {
            close(pfd[0]);
            AdmStore child_st;
            if (adm_store_init(&child_st, root, tmpdir) != ADM_OK) _exit(2);
            child_st.faults.override_class = ADM_DUR_CLASS_POWER;
            AdmStoreHandle ch;
            AdmStoreOpenOpts coo = {true, false};
            if (adm_store_open_edition(&child_st, "real_e2e_db", &coo, &ch) != ADM_OK) _exit(3);
            char ready = 'R';
            ssize_t wn = write(pfd[1], &ready, 1u);
            (void)wn;
            close(pfd[1]);
            for (;;) pause();
            _exit(0);
        }
        close(pfd[1]);
        if (pid > 0) {
            char ready = 0;
            CHECK(read(pfd[0], &ready, 1u) == 1 && ready == 'R', "child acquired cross-process flock");
            close(pfd[0]);

            AdmDbHandle *locked_db = NULL;
            CHECK(adm_db_open(sh, "real_e2e_db", 1, &locked_db, &writable, &degraded) == ADM_ERR_LOCKED,
                  "cross-process flock blocks parent open with ADM_ERR_LOCKED");

            CHECK(kill(pid, SIGKILL) == 0, "SIGKILL child");
            int wstatus = 0;
            CHECK(waitpid(pid, &wstatus, 0) == pid && WIFSIGNALED(wstatus) && WTERMSIG(wstatus) == SIGKILL,
                  "child killed by SIGKILL");
        } else {
            close(pfd[0]);
            CHECK(0, "fork failed for cross-process flock test");
        }
    }

    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_OK,
          "parent opens & recovers after SIGKILL");
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "row 42 readable after SIGKILL recovery");
    CHECK(adm_db_close(db) == ADM_OK, "close after SIGKILL recovery");

    CHECK(adm_db_destroy(sh, "real_e2e_db") == ADM_OK, "destroy real_e2e_db");
    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_ERR_NOT_FOUND,
          "open after destroy -> NOT_FOUND");

    /* --- Storage-command pump E2E: adm_db_write_raw -> adm_db_flush -> adm_db_maintain_checkpoint -> reopen --- */
    {
        uint8_t psalt[8];
        CHECK(adm_shell_random_bytes(psalt, sizeof(psalt)) == ADM_OK, "pump: random salt");
        body.len = 0u;
        mv_list(&body, 9u);
        mv_list(&body, 1u);
          mv_list(&body, 7u);
          mv_int(&body, 1); mv_str(&body, "notes"); mv_int(&body, 1); mv_str(&body, "id");
          mv_int(&body, 0); mv_int(&body, 0);
          mv_list(&body, 2u);
            mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
            mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
            mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
            mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "body"); mv_int(&body, 3);
            mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
            mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_int(&body, 1);
        mv_int(&body, ADM_DUR_MODE_NORMAL);
        mv_int(&body, ADM_DUR_CLASS_POWER);
        mv_int(&body, INT64_C(8) * 1024 * 1024);
        mv_int(&body, 0);
        mv_int(&body, 11);
        mv_bytes(&body, psalt, sizeof(psalt));
        mv_int(&body, 1);
        finish_admq(&msg, 1u, &body);

        CHECK(adm_db_create(sh, "pump_normal_db", ADM_DUR_MODE_NORMAL, UINT64_C(8) * 1024u * 1024u,
                            msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "pump: create normal-mode db");

        AdmDbHandle *pdb = NULL;
        CHECK(adm_db_open(sh, "pump_normal_db", 1, &pdb, &writable, &degraded) == ADM_OK,
              "pump: open normal-mode db");

        /* Write row pk=100 without explicit flush -> published=1, durable=0, then adm_db_flush -> flushed=1. */
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 100);
            mv_list(&body, 2u); mv_int(&body, 100); mv_str(&body, "pump-row-100");
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(pdb, msg.data, msg.len, 0, resp, 262144u, &rlen) == ADM_OK,
              "pump: adm_db_write_raw (normal, no explicit flush)");
        uint32_t wst = 999u;
        int64_t pub_lsn = 0, dur_fr = 0;
        CHECK(admr_header_ok(resp, rlen, &wst, &cur) && wst == 0u &&
                  mv_rd_list(&cur, &cnt) && cnt == 3u &&
                  mv_rd_int(&cur, &pub_lsn) && pub_lsn == 1 &&
                  mv_rd_int(&cur, &dur_fr) && dur_fr == 0,
              "pump: normal-mode write published=1 durable=0 before flush");

        uint64_t fl_lsn = 0u;
        CHECK(adm_db_flush(pdb, &fl_lsn) == ADM_OK && fl_lsn == 1u, "pump: adm_db_flush advances to lsn=1");

        /* Write row pk=101 with explicit_flush=1 -> published=2, durable=2. */
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 101);
            mv_list(&body, 2u); mv_int(&body, 101); mv_str(&body, "pump-row-101");
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(pdb, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
              "pump: adm_db_write_raw (normal, explicit_flush=1)");
        CHECK(admr_header_ok(resp, rlen, &wst, &cur) && wst == 0u &&
                  mv_rd_list(&cur, &cnt) && cnt == 3u &&
                  mv_rd_int(&cur, &pub_lsn) && pub_lsn == 2 &&
                  mv_rd_int(&cur, &dur_fr) && dur_fr == 2,
              "pump: explicit_flush=1 publishes and flushes lsn=2");

        /* Run full durable checkpoint via adm_db_maintain_checkpoint, close, reopen, verify both rows. */
        CHECK(adm_db_maintain_checkpoint(pdb, resp, 262144u, &rlen) == ADM_OK,
              "pump: adm_db_maintain_checkpoint");
        CHECK(admr_header_ok(resp, rlen, &wst, &cur) && wst == 0u,
              "pump: checkpoint returned OK ADMR");
        CHECK(adm_db_close(pdb) == ADM_OK, "pump: close after checkpoint");

        pdb = NULL;
        CHECK(adm_db_open(sh, "pump_normal_db", 1, &pdb, &writable, &degraded) == ADM_OK,
              "pump: reopen after checkpoint");
        body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 100);
        CHECK(exec_ok(pdb, 18u, &body, resp, 262144u, &rlen, &cur), "pump: OP-GET 100 after reopen");
        bool f100 = false;
        CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &f100) && f100,
              "pump: pk=100 survived checkpoint+reopen");
        body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 101);
        CHECK(exec_ok(pdb, 18u, &body, resp, 262144u, &rlen, &cur), "pump: OP-GET 101 after reopen");
        bool f101 = false;
        CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &f101) && f101,
              "pump: pk=101 survived checkpoint+reopen");

        /* Regression (Sol HIGH-3): adm_db_set_durability_lost_cb(db, NULL, NULL) MUST fence in-flight callback! */
        {
            DurFenceCtx fc;
            memset(&fc, 0, sizeof(fc));
            pthread_mutex_init(&fc.mu, NULL);
            pthread_cond_init(&fc.cv, NULL);
            fc.heap_magic = (uint64_t *)malloc(sizeof(uint64_t));
            *(fc.heap_magic) = UINT64_C(0xCAFEBABE12345678);
            fc.db = pdb;
            CHECK(adm_db_set_durability_lost_cb(pdb, dur_fence_cb, &fc) == ADM_OK,
                  "fence: register pausing durability-lost cb");

            body.len = 0u;
            mv_list(&body, 2u);
            mv_list(&body, 1u);
              mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
              mv_list(&body, 2u); mv_int(&body, 102);
                mv_list(&body, 2u); mv_int(&body, 102); mv_str(&body, "fence-row");
            mv_int(&body, INT64_C(100) * 1024 * 1024);
            finish_admq(&msg, 16u, &body);
            CHECK(adm_db_write_raw(pdb, msg.data, msg.len, 0, resp, 262144u, &rlen) == ADM_OK,
                  "fence: stage unflushed row 102");

            pthread_t th_unreg, th_rel;
            CHECK(pthread_create(&th_unreg, NULL, dur_unreg_thread, &fc) == 0, "fence: spawn unreg thread");
            CHECK(pthread_create(&th_rel, NULL, dur_release_thread, &fc) == 0, "fence: spawn release thread");

            AdmStore *fstore = adm_shell_store(sh);
            fstore->faults.fail_op = ADM_FAULT_FILE_FLUSH;
            fstore->faults.fail_errno = EIO;
            fstore->faults.fail_countdown = 0;
            fstore->faults.fail_once = true;
            uint64_t fl_fail = 0u;
            CHECK(adm_db_flush(pdb, &fl_fail) == ADM_ERR_DURABILITY_LOST,
                  "fence: injected flush failure returns ADM_ERR_DURABILITY_LOST");
            fstore->faults.fail_op = ADM_FAULT_NONE;
            fstore->faults.fail_once = false;

            pthread_join(th_rel, NULL);
            pthread_join(th_unreg, NULL);
            CHECK(fc.entered && !fc.unreg_returned_early &&
                      fc.observed_after_sleep == UINT64_C(0xCAFEBABE12345678) &&
                      fc.heap_magic == NULL,
                  "fence: unreg blocked until callback exited (0 UAF)");
            pthread_cond_destroy(&fc.cv);
            pthread_mutex_destroy(&fc.mu);
        }

        CHECK(adm_db_close(pdb) == ADM_OK, "pump: final close");
        CHECK(adm_db_destroy(sh, "pump_normal_db") == ADM_OK, "pump: destroy normal db");
    }

    /* --- None-mode zero-flush invariant across write_raw, flush, checkpoint, close --- */
    {
        uint8_t nsalt[8];
        CHECK(adm_shell_random_bytes(nsalt, sizeof(nsalt)) == ADM_OK, "none: random salt");
        body.len = 0u;
        mv_list(&body, 9u);
        mv_list(&body, 1u);
          mv_list(&body, 7u);
          mv_int(&body, 1); mv_str(&body, "scratch"); mv_int(&body, 1); mv_str(&body, "id");
          mv_int(&body, 0); mv_int(&body, 0);
          mv_list(&body, 2u);
            mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
            mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
            mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
            mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "v"); mv_int(&body, 3);
            mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
            mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_int(&body, 1);
        mv_int(&body, ADM_DUR_MODE_NONE);
        mv_int(&body, ADM_DUR_CLASS_NONE);
        mv_int(&body, INT64_C(8) * 1024 * 1024);
        mv_int(&body, 0);
        mv_int(&body, 12);
        mv_bytes(&body, nsalt, sizeof(nsalt));
        mv_int(&body, 1);
        finish_admq(&msg, 1u, &body);

        AdmStore *st_store = adm_shell_store(sh);
        st_store->faults.flush_file_count = 0u;
        CHECK(adm_db_create(sh, "pump_none_db", ADM_DUR_MODE_NONE, UINT64_C(8) * 1024u * 1024u,
                            msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "none: create none-mode db");
        AdmDbHandle *ndb = NULL;
        CHECK(adm_db_open(sh, "pump_none_db", 1, &ndb, &writable, &degraded) == ADM_OK,
              "none: open none-mode db");

        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 7);
            mv_list(&body, 2u); mv_int(&body, 7); mv_str(&body, "ephemeral");
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(ndb, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
              "none: adm_db_write_raw");
        uint64_t fl0 = 99u;
        CHECK(adm_db_flush(ndb, &fl0) == ADM_OK && fl0 == 0u, "none: adm_db_flush is no-op (0)");
        CHECK(adm_db_maintain_checkpoint(ndb, resp, 262144u, &rlen) == ADM_OK,
              "none: adm_db_maintain_checkpoint");
        CHECK(adm_db_close(ndb) == ADM_OK, "none: close");
        CHECK(st_store->faults.flush_file_count == 0u, "none: zero file flush syscalls across lifecycle");
        CHECK(adm_db_destroy(sh, "pump_none_db") == ADM_OK, "none: destroy");
    }

    /* --- Two-replica durable CRDT sync convergence via adm_db_sync_step_durable --- */
    {
        uint8_t sa[8], sb[8];
        CHECK(adm_shell_random_bytes(sa, sizeof(sa)) == ADM_OK, "sync: salt A");
        CHECK(adm_shell_random_bytes(sb, sizeof(sb)) == ADM_OK, "sync: salt B");

        const char *rep_names[2] = { "sync_rep_a", "sync_rep_b" };
        int64_t rep_ids[2] = { 101, 202 };
        const uint8_t *salts[2] = { sa, sb };
        for (int r = 0; r < 2; r++) {
            body.len = 0u;
            mv_list(&body, 9u);
            mv_list(&body, 1u);
              mv_list(&body, 7u);
              mv_int(&body, 1); mv_str(&body, "tasks"); mv_int(&body, 1); mv_str(&body, "id");
              mv_int(&body, 1); /* SyncCell */ mv_int(&body, 0);
              mv_list(&body, 2u);
                mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
                mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
                mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
                mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "title"); mv_int(&body, 3);
                mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 256);
                mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
            mv_int(&body, 1);
            mv_int(&body, ADM_DUR_MODE_FULL);
            mv_int(&body, ADM_DUR_CLASS_POWER);
            mv_int(&body, INT64_C(8) * 1024 * 1024);
            mv_int(&body, 0);
            mv_int(&body, rep_ids[r]);
            mv_bytes(&body, salts[r], 8u);
            mv_int(&body, 1);
            finish_admq(&msg, 1u, &body);
            CHECK(adm_db_create(sh, rep_names[r], ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                                msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
                  "sync: create synced replica");
        }

        AdmDbHandle *dba = NULL, *dbb = NULL;
        CHECK(adm_db_open(sh, "sync_rep_a", 1, &dba, &writable, &degraded) == ADM_OK, "sync: open A");
        CHECK(adm_db_open(sh, "sync_rep_b", 1, &dbb, &writable, &degraded) == ADM_OK, "sync: open B");

        /* Bind group 777 durably on A (OP-SYNC-CREATE-GROUP=48) and B (OP-SYNC-JOIN=49). */
        body.len = 0u;
        mv_list(&body, 2u); mv_int(&body, 777); mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 48u, &body);
        CHECK(adm_db_sync_step_durable(dba, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "sync: A create group 777 durable");
        uint32_t sst = 999u;
        CHECK(admr_header_ok(resp, rlen, &sst, &cur) && sst == 0u, "sync: A create group OK");

        finish_admq(&msg, 49u, &body);
        CHECK(adm_db_sync_step_durable(dbb, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "sync: B join group 777 durable");
        CHECK(admr_header_ok(resp, rlen, &sst, &cur) && sst == 0u, "sync: B join group OK");

        /* Write pk=1 on A and pk=2 on B via adm_db_write_raw. */
        body.len = 0u;
        mv_list(&body, 3u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 1);
            mv_list(&body, 2u); mv_int(&body, 1); mv_str(&body, "from-replica-A");
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        mv_int(&body, 1000);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(dba, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
              "sync: A write pk=1");

        body.len = 0u;
        mv_list(&body, 3u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 2);
            mv_list(&body, 2u); mv_int(&body, 2); mv_str(&body, "from-replica-B");
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        mv_int(&body, 1001);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(dbb, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
              "sync: B write pk=2");

        /* Start requester sync pass on A -> drive round trips with B via adm_db_sync_step_durable! */
        body.len = 0u;
        mv_list(&body, 3u); mv_str(&body, "repB"); mv_int(&body, 1); mv_int(&body, 16);
        finish_admq(&msg, 50u, &body);
        CHECK(adm_db_sync_step_durable(dba, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "sync: A OP-SYNC-PASS");

        int64_t kind = 0;
        const uint8_t *wire_p = NULL;
        size_t wire_n = 0u;
        CHECK(admr_header_ok(resp, rlen, &sst, &cur) && sst == 0u &&
                  mv_rd_list(&cur, &cnt) && cnt == 6u &&
                  mv_rd_int(&cur, &kind) && kind == 1 &&
                  mv_rd_bytes_or_str(&cur, 6u, &wire_p, &wire_n) && wire_n > 0u,
              "sync: A pass emitted initial ADMC request");

        for (int rt = 0; rt < 16 && kind == 1 && wire_n > 0u; rt++) {
            uint8_t *req_copy = (uint8_t *)malloc(wire_n);
            memcpy(req_copy, wire_p, wire_n);

            /* Responder B processes A's request (role=0). */
            body.len = 0u;
            mv_list(&body, 6u);
            mv_int(&body, 0); mv_str(&body, "repA"); mv_bytes(&body, req_copy, wire_n);
            mv_int(&body, 2000 + rt); mv_int(&body, 256); mv_int(&body, INT64_C(100) * 1024 * 1024);
            free(req_copy);
            finish_admq(&msg, 51u, &body);
            CHECK(adm_db_sync_step_durable(dbb, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
                  "sync: B responder sync_step_durable");
            const uint8_t *rw_p = NULL;
            size_t rw_n = 0u;
            CHECK(admr_header_ok(resp, rlen, &sst, &cur) && sst == 0u &&
                      mv_rd_list(&cur, &cnt) && cnt == 6u &&
                      mv_rd_bytes_or_str(&cur, 6u, &rw_p, &rw_n) && rw_n > 0u,
                  "sync: B emitted ADMC response");

            uint8_t *resp_copy = (uint8_t *)malloc(rw_n);
            memcpy(resp_copy, rw_p, rw_n);

            /* Requester A consumes B's response (role=1). */
            body.len = 0u;
            mv_list(&body, 6u);
            mv_int(&body, 1); mv_str(&body, "repB"); mv_bytes(&body, resp_copy, rw_n);
            mv_int(&body, 2100 + rt); mv_int(&body, 256); mv_int(&body, INT64_C(100) * 1024 * 1024);
            free(resp_copy);
            finish_admq(&msg, 51u, &body);
            CHECK(adm_db_sync_step_durable(dba, msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
                  "sync: A requester sync_step_durable");
            CHECK(admr_header_ok(resp, rlen, &sst, &cur) && sst == 0u &&
                      mv_rd_list(&cur, &cnt) && cnt == 6u && mv_rd_int(&cur, &kind),
                  "sync: A requester step decoded");
            wire_p = NULL;
            wire_n = 0u;
            if (kind == 1) {
                CHECK(mv_rd_bytes_or_str(&cur, 6u, &wire_p, &wire_n) && wire_n > 0u,
                      "sync: A next request wire");
            }
        }
        CHECK(kind == 2, "sync: two-replica pass converged (kind=2 Done)");

        /* Checkpoint both synced replicas (writes ADMS + ADRG register segments), close, reopen, verify! */
        CHECK(adm_db_maintain_checkpoint(dba, resp, 262144u, &rlen) == ADM_OK, "sync: checkpoint A (with ADRG)");
        CHECK(adm_db_maintain_checkpoint(dbb, resp, 262144u, &rlen) == ADM_OK, "sync: checkpoint B (with ADRG)");
        CHECK(adm_db_close(dba) == ADM_OK, "sync: close A");
        CHECK(adm_db_close(dbb) == ADM_OK, "sync: close B");
        dba = NULL;
        dbb = NULL;

        CHECK(adm_db_open(sh, "sync_rep_a", 1, &dba, &writable, &degraded) == ADM_OK, "sync: reopen A");
        CHECK(adm_db_open(sh, "sync_rep_b", 1, &dbb, &writable, &degraded) == ADM_OK, "sync: reopen B");
        AdmDbHandle *both[2] = { dba, dbb };
        for (int r = 0; r < 2; r++) {
            for (int64_t pk = 1; pk <= 2; pk++) {
                body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, pk);
                CHECK(exec_ok(both[r], 18u, &body, resp, 262144u, &rlen, &cur), "sync: OP-GET after reopen");
                bool ok_f = false;
                CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &ok_f) && ok_f,
                      "sync: both replicas hold pk=1 and pk=2 after checkpoint+reopen");
            }
        }
        /* LOW-4 & LOW-5 pins: adm_db_sync_step_durable and adm_db_maintain_checkpoint must clear stale
         * pending_pump_resp and preserve non-OK ADMR responses on undersized and NULL/0 buffers! */
        {
            uint8_t tiny[4];
            size_t need_w = 0u, need_s = 0u, need_s0 = 0u, need_c = 0u, need_c0 = 0u;
            /* Seed stale OK pending_pump_resp on dba via undersized write of pk=3. */
            body.len = 0u;
            mv_list(&body, 3u);
            mv_list(&body, 1u);
              mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
              mv_list(&body, 2u); mv_int(&body, 3);
                mv_list(&body, 2u); mv_int(&body, 3); mv_str(&body, "stale-seed-sync");
            mv_int(&body, INT64_C(100) * 1024 * 1024);
            mv_int(&body, 3000);
            finish_admq(&msg, 16u, &body);
            CHECK(adm_db_write_raw(dba, msg.data, msg.len, 1, tiny, sizeof(tiny), &need_w) ==
                      ADM_ERR_CAPACITY_EXCEEDED && need_w >= 16u,
                  "sync: seed stale pending_pump_resp via undersized write");
            /* Duplicate OP-SYNC-CREATE-GROUP returns non-OK ADMR: undersized & NULL/0 must preserve it. */
            body.len = 0u;
            mv_list(&body, 2u); mv_int(&body, 888); mv_int(&body, INT64_C(100) * 1024 * 1024);
            finish_admq(&msg, 48u, &body);
            CHECK(adm_db_sync_step_durable(dba, msg.data, msg.len, tiny, sizeof(tiny), &need_s) ==
                      ADM_ERR_CAPACITY_EXCEEDED && need_s >= 16u,
                  "sync: undersized non-OK adm_db_sync_step_durable returns CAPACITY_EXCEEDED");
            CHECK(adm_db_read_response(dba, resp, 262144u, &rlen) == ADM_OK && rlen == need_s &&
                      admr_header_ok(resp, rlen, &sst, &cur) && sst != 0u,
                  "sync: adm_db_read_response delivers non-OK sync status, never stale OK status=0");
            CHECK(adm_db_sync_step_durable(dba, msg.data, msg.len, NULL, 0u, &need_s0) ==
                      ADM_ERR_CAPACITY_EXCEEDED && need_s0 == need_s,
                  "sync: NULL/0 non-OK adm_db_sync_step_durable preserves response");
            CHECK(adm_db_read_response(dba, resp, 262144u, &rlen) == ADM_OK && rlen == need_s &&
                      admr_header_ok(resp, rlen, &sst, &cur) && sst != 0u,
                  "sync: adm_db_read_response drains NULL/0 non-OK sync status");
            /* Seed stale OK pending_pump_resp on dba, then inject 0 free_space so adm_db_maintain_checkpoint
             * receives non-OK ADMR (STATUS-STORAGE-FULL) from ckpt-start and preserves it on undersized & NULL/0! */
            body.len = 0u;
            mv_list(&body, 3u);
            mv_list(&body, 1u);
              mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
              mv_list(&body, 2u); mv_int(&body, 4);
                mv_list(&body, 2u); mv_int(&body, 4); mv_str(&body, "stale-seed-ckpt");
            mv_int(&body, INT64_C(100) * 1024 * 1024);
            mv_int(&body, 3001);
            finish_admq(&msg, 16u, &body);
            CHECK(adm_db_write_raw(dba, msg.data, msg.len, 1, tiny, sizeof(tiny), &need_w) ==
                      ADM_ERR_CAPACITY_EXCEEDED && need_w >= 16u,
                  "ckpt: seed stale pending_pump_resp via undersized write");
            AdmStore *cstore = adm_shell_store(sh);
            cstore->faults.override_free_space = 0;
            CHECK(adm_db_maintain_checkpoint(dba, tiny, sizeof(tiny), &need_c) == ADM_ERR_CAPACITY_EXCEEDED &&
                      need_c >= 16u,
                  "ckpt: undersized non-OK adm_db_maintain_checkpoint returns CAPACITY_EXCEEDED");
            CHECK(adm_db_read_response(dba, resp, 262144u, &rlen) == ADM_OK && rlen == need_c &&
                      admr_header_ok(resp, rlen, &sst, &cur) && sst != 0u,
                  "ckpt: adm_db_read_response delivers non-OK ckpt status, never stale OK status=0");
            CHECK(adm_db_maintain_checkpoint(dba, NULL, 0u, &need_c0) == ADM_ERR_CAPACITY_EXCEEDED &&
                      need_c0 == need_c,
                  "ckpt: NULL/0 non-OK adm_db_maintain_checkpoint preserves response");
            CHECK(adm_db_read_response(dba, resp, 262144u, &rlen) == ADM_OK && rlen == need_c &&
                      admr_header_ok(resp, rlen, &sst, &cur) && sst != 0u,
                  "ckpt: adm_db_read_response drains NULL/0 non-OK ckpt status");
            cstore->faults.override_free_space = -1;
        }
        CHECK(adm_db_close(dba) == ADM_OK, "sync: final close A");
        CHECK(adm_db_close(dbb) == ADM_OK, "sync: final close B");
        CHECK(adm_db_destroy(sh, "sync_rep_a") == ADM_OK, "sync: destroy A");
        CHECK(adm_db_destroy(sh, "sync_rep_b") == ADM_OK, "sync: destroy B");
    }

    buf_free(&body);
    buf_free(&msg);
    free(resp);
}

/* --------------------------------------------------------------------------
 * Profile 2 (search) end-to-end: OP-SEARCH + OP-SEARCH-MATCHES + persist/reopen
 * -------------------------------------------------------------------------- */
/* Write an ADMS v1 segment file (<80B header> + payload + 4B CRC32C) into ed_dir for C1 persisted search fixture. */
static bool write_adms_v1_fixture_seg(const char *ed_dir, const char *seg_name, uint8_t kind,
                                      const uint8_t schema_fp[32], uint32_t schema_ver,
                                      uint32_t owner_id, uint32_t def_ver, uint64_t cut_lsn,
                                      uint64_t ckpt_id, const uint8_t *payload, size_t plen,
                                      uint64_t *out_len, uint32_t *out_crc) {
    size_t tot = 80u + plen + 4u;
    uint8_t *buf = (uint8_t *)calloc(1u, tot);
    if (buf == NULL) return false;
    memcpy(buf, "ADMS", 4u);
    adm_put_le32(buf + 4u, 1u);
    buf[8] = kind;
    memcpy(buf + 12u, schema_fp, 32u);
    adm_put_le32(buf + 44u, schema_ver);
    adm_put_le32(buf + 48u, owner_id);
    adm_put_le32(buf + 52u, def_ver);
    adm_put_le64(buf + 56u, cut_lsn);
    adm_put_le64(buf + 64u, (uint64_t)plen);
    adm_put_le64(buf + 72u, ckpt_id);
    if (plen > 0u) memcpy(buf + 80u, payload, plen);
    uint32_t crc = adm_crc32c(buf, 80u + plen);
    adm_put_le32(buf + 80u + plen, crc);
    char path[1536];
    bool ok = false;
    if (snprintf(path, sizeof(path), "%s/%s", ed_dir, seg_name) < (int)sizeof(path)) {
        int fd = open(path, O_CREAT | O_TRUNC | O_WRONLY, 0600);
        if (fd >= 0) {
            ok = (write(fd, buf, tot) == (ssize_t)tot);
            close(fd);
        }
    }
    free(buf);
    if (ok) {
        *out_len = (uint64_t)tot;
        *out_crc = crc;
    }
    return ok;
}

/* Append 2 SegEntry records (ADMF + ADMD) into the highest-generation ADMN v1 slot in ed_dir and re-CRC. */
static bool patch_manifest_append_search_segs(const char *ed_dir, const char *admf_name, uint64_t admf_len,
                                              uint32_t admf_crc, const char *admd_name, uint64_t admd_len,
                                              uint32_t admd_crc, uint64_t *out_cut_lsn, uint32_t *out_sver,
                                              uint8_t out_fp[32], bool dry_read_only) {
    const char *names[2] = { "manifest.0", "manifest.1" };
    int best_i = -1;
    uint64_t best_g = 0u;
    uint8_t *slot = (uint8_t *)malloc(65536u);
    uint8_t *tmp = (uint8_t *)malloc(65536u);
    if (slot == NULL || tmp == NULL) { free(slot); free(tmp); return false; }
    for (int i = 0; i < 2; i++) {
        char p[1536];
        if (snprintf(p, sizeof(p), "%s/%s", ed_dir, names[i]) >= (int)sizeof(p)) continue;
        int fd = open(p, O_RDONLY);
        if (fd < 0) continue;
        ssize_t n = read(fd, tmp, 65536u);
        close(fd);
        AdmSlotHeader hdr;
        if (n == 65536 && adm_admn_slot_header(tmp, 65536u, &hdr) == ADM_OK && hdr.generation > best_g) {
            best_g = hdr.generation;
            best_i = i;
            memcpy(slot, tmp, 65536u);
        }
    }
    free(tmp);
    if (best_i < 0) { free(slot); return false; }
    if (out_fp != NULL) memcpy(out_fp, slot + 28u, 32u);
    if (out_sver != NULL) *out_sver = adm_get_le32(slot + 60u);
    if (out_cut_lsn != NULL) *out_cut_lsn = adm_get_le64(slot + 64u);
    if (dry_read_only) { free(slot); return true; }

    /* ADMN header is 96 B: ns@88(u16), ng@90(u16), nl@92(u16), pad@94(u16). Struct=12B, Seg=72B, Log=64B. */
    uint16_t ns = (uint16_t)(slot[88] | ((uint16_t)slot[89] << 8));
    uint16_t ng = (uint16_t)(slot[90] | ((uint16_t)slot[91] << 8));
    uint16_t nl = (uint16_t)(slot[92] | ((uint16_t)slot[93] << 8));
    uint64_t cut_lsn = adm_get_le64(slot + 64u);
    size_t off_segs = 96u + (size_t)ns * 12u;
    size_t off_logs = off_segs + (size_t)ng * 72u;
    size_t log_bytes = (size_t)nl * 64u;
    if (off_logs + log_bytes + 144u > 65532u) { free(slot); return false; }
    /* Shift logs forward by 2 * 72 = 144 bytes to insert ADMF + ADMD SegEntry records. */
    memmove(slot + off_logs + 144u, slot + off_logs, log_bytes);
    uint8_t *e1 = slot + off_logs;
    memset(e1, 0, 144u);
    const char *snames[2] = { admf_name, admd_name };
    const uint8_t skinds[2] = { 4u, 5u }; /* SEG-KIND-SEARCH=4, SEG-KIND-SEARCH-DEL=5 */
    const uint64_t slens[2] = { admf_len, admd_len };
    const uint32_t scrcs[2] = { admf_crc, admd_crc };
    for (int k = 0; k < 2; k++) {
        uint8_t *e = e1 + (size_t)k * 72u;
        size_t nlen = strlen(snames[k]);
        e[0] = skinds[k];
        e[4] = (uint8_t)(nlen & 0xFFu);
        e[5] = (uint8_t)((nlen >> 8) & 0xFFu);
        memcpy(e + 6u, snames[k], nlen);
        adm_put_le64(e + 40u, slens[k]);
        adm_put_le32(e + 48u, scrcs[k]);
        adm_put_le64(e + 56u, cut_lsn);
        adm_put_le32(e + 64u, 1u); /* owner_id = tid 1 */
        adm_put_le32(e + 68u, 1u); /* def_version = 1 */
    }
    uint16_t ng2 = (uint16_t)(ng + 2u);
    slot[90] = (uint8_t)(ng2 & 0xFFu);
    slot[91] = (uint8_t)((ng2 >> 8) & 0xFFu);
    memset(slot + off_logs + 144u + log_bytes, 0, 65532u - (off_logs + 144u + log_bytes));
    adm_put_le32(slot + 65532u, adm_crc32c(slot, 65532u));

    char p[1536];
    bool ok = false;
    if (snprintf(p, sizeof(p), "%s/%s", ed_dir, names[best_i]) < (int)sizeof(p)) {
        int fd = open(p, O_RDWR);
        if (fd >= 0) {
            ok = (pwrite(fd, slot, 65536u, 0) == 65536);
            close(fd);
        }
    }
    free(slot);
    return ok;
}

/* Deferred Search/Full regression: real persisted Search/Full fixture (ADMF + ADMD segments at gen >= 2 with single 36B
 * header-only log) -> deferred writable open -> OP-SEARCH OK -> 3 writes OK -> checkpoint OK -> generation advances! */
static void run_search_deferred_admf_test(AdmShell *sh, const char *root, const char *db_name) {
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg, defs;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);
    buf_init(&defs, 256u);

    uint8_t salt[8] = { 51, 52, 53, 54, 55, 56, 57, 58 };
    build_create_3col_table(&msg, "docs", salt);
    CHECK(adm_db_create(sh, db_name, ADM_DUR_MODE_FULL, UINT64_C(16) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "c1-defsearch: create db");

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    CHECK(adm_db_open(sh, db_name, 1, &db, &w, &d) == ADM_OK && w == 1, "c1-defsearch: open");
    CHECK(adm_db_set_seg_format(db, 2) == ADM_OK, "c1-defsearch: set ADMS v2");

    /* Insert 2 docs, register SearchDef, flush delta, encode ADMF+ADMD, and checkpoint with WAL cutover! */
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 2u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 1);
        mv_list(&body, 3u); mv_int(&body, 1); mv_str(&body, "quantum alpha engine"); mv_int(&body, 50);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 2);
        mv_list(&body, 3u); mv_int(&body, 2); mv_str(&body, "quantum beta mobile"); mv_int(&body, 90);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    MvCur cur;
    uint32_t stc = 999u;
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
              admr_header_ok(resp, rlen, &stc, &cur) && stc == 0u,
          "c1-defsearch: seed 2 docs");

    body.len = 0u;
    mv_list(&body, 7u);
    mv_int(&body, 10); mv_int(&body, 1); mv_int(&body, 1);
    mv_list(&body, 1u); mv_list(&body, 2u); mv_int(&body, 1); mv_real(&body, 1.0);
    mv_bool(&body, true); mv_int(&body, 2); mv_bool(&body, true);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: register search def");

    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 11); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: flush search delta");

    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 13); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: encode ADMF+ADMD");
    uint32_t ecnt = 0u, pcnt = 0u, tcnt = 0u;
    int64_t sgen = 0, nsid = 0, segid = 0;
    const uint8_t *admf_p = NULL, *admd_p = NULL;
    size_t admf_n = 0u, admd_n = 0u;
    CHECK(mv_rd_list(&cur, &ecnt) && ecnt == 3u && mv_rd_int(&cur, &sgen) && mv_rd_int(&cur, &nsid) &&
              mv_rd_list(&cur, &pcnt) && pcnt == 1u && mv_rd_list(&cur, &tcnt) && tcnt == 3u &&
              mv_rd_int(&cur, &segid) && mv_rd_bytes_or_str(&cur, 6u, &admf_p, &admf_n) &&
              mv_rd_bytes_or_str(&cur, 6u, &admd_p, &admd_n) && admf_n > 0u && admd_n > 0u,
          "c1-defsearch: extract encoded ADMF+ADMD bytes");
    uint8_t *admf_copy = (uint8_t *)malloc(admf_n);
    uint8_t *admd_copy = (uint8_t *)malloc(admd_n);
    CHECK(admf_copy != NULL && admd_copy != NULL, "c1-defsearch: alloc ADMF+ADMD copies");
    if (admf_copy != NULL) memcpy(admf_copy, admf_p, admf_n);
    if (admd_copy != NULL) memcpy(admd_copy, admd_p, admd_n);

    CHECK(adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) == ADM_OK,
          "c1-defsearch: checkpoint with atomic WAL cutover");
    CHECK(adm_db_close(db) == ADM_OK, "c1-defsearch: close to install ADMF+ADMD fixture");
    db = NULL;

    /* Install real ADMS v1 ADMF + ADMD segments into the gen >= 2 edition with single 36B header-only log! */
    char ed_dir[1100];
    CHECK(defopen_find_ed_dir(root, db_name, ed_dir, sizeof(ed_dir)), "c1-defsearch: locate ed_dir");
    uint64_t cut_lsn = 0u, admf_flen = 0u, admd_flen = 0u;
    uint32_t sver = 0u, admf_crc = 0u, admd_crc = 0u;
    uint8_t sfp[32];
    CHECK(patch_manifest_append_search_segs(ed_dir, NULL, 0u, 0u, NULL, 0u, 0u, &cut_lsn, &sver, sfp, true),
          "c1-defsearch: read manifest metadata");
    CHECK(write_adms_v1_fixture_seg(ed_dir, "seg-1-1.adms", 4u, sfp, sver, 1u, 1u, cut_lsn, 1u,
                                    admf_copy, admf_n, &admf_flen, &admf_crc),
          "c1-defsearch: write seg-1-1.adms (ADMF)");
    CHECK(write_adms_v1_fixture_seg(ed_dir, "seg-1-2.adms", 5u, sfp, sver, 1u, 1u, cut_lsn, 1u,
                                    admd_copy, admd_n, &admd_flen, &admd_crc),
          "c1-defsearch: write seg-1-2.adms (ADMD)");
    CHECK(patch_manifest_append_search_segs(ed_dir, "seg-1-1.adms", admf_flen, admf_crc,
                                            "seg-1-2.adms", admd_flen, admd_crc, NULL, NULL, NULL, false),
          "c1-defsearch: append ADMF+ADMD SegEntries to manifest");
    free(admf_copy);
    free(admd_copy);

    off_t lsz = -1;
    uint64_t gen0 = read_disk_max_manifest_gen(ed_dir);
    CHECK(gen0 >= 2u && count_disk_logs(ed_dir, &lsz) == 1 && lsz == 36,
          "c1-defsearch: fixture has gen >= 2 + single 36B header-only log");

    /* Deferred writable open with OP-OPEN-DEFS -> 0 manifest bump -> OP-SEARCH OK -> 3 writes OK -> ckpt OK! */
    mv_list(&defs, 1u);
    mv_list(&defs, 6u);
      mv_int(&defs, 1); mv_int(&defs, 1);
      mv_list(&defs, 1u); mv_list(&defs, 2u); mv_int(&defs, 1); mv_real(&defs, 1.0);
      mv_bool(&defs, true); mv_int(&defs, 2); mv_bool(&defs, true);
    AdmOpenOptsV2 sopts;
    memset(&sopts, 0, sizeof(sopts));
    sopts.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    sopts.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    sopts.require_writable = 1;
    sopts.mmap_override = 1;
    sopts.open_defs_mv = defs.data;
    sopts.open_defs_mv_len = defs.len;
    sopts.open_verify = ADM_OPEN_VERIFY_LAZY_BLOCK;
    sopts.seg_format_override = 2;

    CHECK(adm_db_open_with_opts2(sh, db_name, &sopts, &db, &w, &d) == ADM_OK && db != NULL && w == 1 && d == 0,
          "c1-defsearch: deferred writable open of persisted ADMF+ADMD fixture succeeds");
    CHECK(read_disk_max_manifest_gen(ed_dir) == gen0,
          "c1-defsearch: deferred open emitted 0 manifest writes");

    /* Search OK on deferred handle! */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "quantum"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, false);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: OP-SEARCH succeeds in deferred phase");
    uint32_t sc0 = 0u, hc0 = 0u;
    int64_t shid = 0, slsn = 0;
    CHECK(mv_rd_list(&cur, &sc0) && sc0 == 5u && mv_rd_int(&cur, &shid) && mv_rd_int(&cur, &slsn) &&
              mv_rd_list(&cur, &hc0) && hc0 == 2u,
          "c1-defsearch: OP-SEARCH returns both persisted ADMF docs");

    /* 3 writes OK on deferred Search/Full handle (MUST materialize cleanly, NEVER fake 914 or 908!). */
    const char *wtexts[3] = { "quantum gamma three", "quantum delta four", "quantum epsilon five" };
    for (int wi = 0; wi < 3; wi++) {
        int64_t wpk = (int64_t)(3 + wi);
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, wpk);
            mv_list(&body, 3u); mv_int(&body, wpk); mv_str(&body, wtexts[wi]); mv_int(&body, 100 + wi);
        mv_int(&body, INT64_C(64) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        uint32_t wst = 999u;
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
                  admr_header_ok(resp, rlen, &wst, &cur) && wst == 0u,
              "c1-defsearch: write succeeds after deferred Search/Full open");
    }
    uint64_t gen_after_w = 0u;
    CHECK(adm_db_manifest_generation(db, &gen_after_w) == ADM_OK && gen_after_w == gen0 + 1u,
          "c1-defsearch: first write materialized manifest gen + 1");

    /* Search finds all 5 docs (2 persisted ADMF + 3 new writes)! */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "quantum"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, false);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: OP-SEARCH after 3 writes");
    sc0 = 0u; hc0 = 0u;
    CHECK(mv_rd_list(&cur, &sc0) && sc0 == 5u && mv_rd_int(&cur, &shid) && mv_rd_int(&cur, &slsn) &&
              mv_rd_list(&cur, &hc0) && hc0 == 5u,
          "c1-defsearch: OP-SEARCH returns all 5 docs");

    /* Flush + encode + reopen search segs, then checkpoint -> generation advances! */
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 11); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: flush search delta post-write");
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 13); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: encode search segs post-write");
    /* Pass raw Mv list element [2] (pairs) from action 13 straight into action 14 [14, tid, gen, nsid, pairs]. */
    int64_t g2 = 0, ns2 = 0;
    uint32_t ec2 = 0u;
    CHECK(mv_rd_list(&cur, &ec2) && ec2 == 3u && mv_rd_int(&cur, &g2) && mv_rd_int(&cur, &ns2),
          "c1-defsearch: parse action 13 header");
    size_t pairs_off = cur.pos;
    size_t pairs_len = cur.len - pairs_off;
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 14); mv_int(&body, 1); mv_int(&body, g2); mv_int(&body, ns2);
    buf_put(&body, cur.p + pairs_off, pairs_len);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "c1-defsearch: action 14 reopen search segs");
    CHECK(adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) == ADM_OK,
          "c1-defsearch: checkpoint succeeds after 3 writes on deferred Search/Full handle");
    uint64_t gen_after_ck = 0u;
    CHECK(adm_db_manifest_generation(db, &gen_after_ck) == ADM_OK && gen_after_ck == gen_after_w + 1u,
          "c1-defsearch: checkpoint advances manifest generation");

    CHECK(adm_db_close(db) == ADM_OK, "c1-defsearch: close");
    CHECK(adm_db_destroy(sh, db_name) == ADM_OK, "c1-defsearch: destroy");
    buf_free(&defs);
    buf_free(&body);
    buf_free(&msg);
    free(resp);
}

static void run_search_tests(AdmShell *sh, const char *root, const char *db_name, bool keep_db) {
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);

    uint8_t salt[8];
    CHECK(adm_shell_random_bytes(salt, sizeof(salt)) == ADM_OK, "search: random salt");
    build_create_3col_table(&msg, "docs", salt);

    CHECK(adm_db_create(sh, db_name, ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "search: adm_db_create");

    AdmDbHandle *db = NULL;
    int32_t writable = 0, degraded = 0;
    CHECK(adm_db_open(sh, db_name, 1, &db, &writable, &degraded) == ADM_OK, "search: adm_db_open");
    CHECK(db != NULL && writable == 1 && degraded == 0, "search: writable & not degraded");

    /* Insert 3 docs in one transaction via OP-WRITE. */
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 3u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 1);
        mv_list(&body, 3u); mv_int(&body, 1); mv_str(&body, "alpine database engine"); mv_int(&body, 100);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 2);
        mv_list(&body, 3u); mv_int(&body, 2); mv_str(&body, "alpha search index"); mv_int(&body, 50);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 3);
        mv_list(&body, 3u); mv_int(&body, 3); mv_str(&body, "zebra mobile storage"); mv_int(&body, 200);
    mv_int(&body, INT64_C(100) * 1024 * 1024);

    MvCur cur;
    uint32_t cnt = 0u;
    uint32_t swst = 999u;
    finish_admq(&msg, 16u, &body);
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK &&
              admr_header_ok(resp, rlen, &swst, &cur) && swst == 0u,
          "search: adm_db_write_raw 3 docs");

    /* Register search index via OP-MAINTAIN action 10: [10, tid=1, def_ver=1, [[1, 2.0]], true, 2, true]. */
    body.len = 0u;
    mv_list(&body, 7u);
    mv_int(&body, 10);
    mv_int(&body, 1);
    mv_int(&body, 1);
    mv_list(&body, 1u);
      mv_list(&body, 2u); mv_int(&body, 1); mv_real(&body, 2.0);
    mv_bool(&body, true);
    mv_int(&body, 2);
    mv_bool(&body, true);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "search: register search index");
    int64_t live_n = 0, sgen = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_int(&cur, &live_n) && mv_rd_int(&cur, &sgen) &&
              live_n == 3,
          "search: register backfilled 3 docs");

    /* Live OP-SEARCH (ranked, unr=false) for "alp" -> 2 hits (pk 1 & pk 2). */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "alp"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, false);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "search: OP-SEARCH ranked 'alp'");
    int64_t hid = 0, slsn = 0;
    uint32_t hcnt = 0u;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 5u && mv_rd_int(&cur, &hid) && mv_rd_int(&cur, &slsn) &&
              mv_rd_list(&cur, &hcnt) && hcnt == 2u,
          "search: ranked 'alp' returns 2 hits");

    /* Live OP-SEARCH keystroke continuation "alpi" -> 1 hit (pk=1) + cache_hit=true! */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "alpi"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, false);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "search: OP-SEARCH ranked 'alpi'");
    uint32_t hit_pair_cnt = 0u;
    int64_t top_pk = 0;
    double top_score = 0.0;
    bool cache_hit = false;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 5u && mv_rd_int(&cur, &hid) && mv_rd_int(&cur, &slsn) &&
              mv_rd_list(&cur, &hcnt) && hcnt == 1u &&
              mv_rd_list(&cur, &hit_pair_cnt) && hit_pair_cnt == 2u &&
              mv_rd_int(&cur, &top_pk) && top_pk == 1 && mv_rd_real(&cur, &top_score) &&
              mv_rd_bool(&cur, &cache_hit) && cache_hit,
          "search: ranked 'alpi' returns pk=1 with cache_hit=true");

    /* Live OP-SEARCH-MATCHES (unranked, unr=true) for "alp" -> 2 PKs (1 and 2). */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "alp"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, true);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "search: OP-SEARCH-MATCHES 'alp'");
    int64_t pk_a = 0, pk_b = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 5u && mv_rd_int(&cur, &hid) && mv_rd_int(&cur, &slsn) &&
              mv_rd_list(&cur, &hcnt) && hcnt == 2u && mv_rd_int(&cur, &pk_a) && mv_rd_int(&cur, &pk_b) &&
              ((pk_a == 1 && pk_b == 2) || (pk_a == 2 && pk_b == 1)),
          "search: OP-SEARCH-MATCHES returns exact PKs {1, 2}");

    /* Flush search delta (act 11) + checkpoint (persists STRUCT-KIND-SEARCH in manifest!). */
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 11); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "search: flush delta segment");
    CHECK(do_checkpoint(db, 1, resp, 262144u), "search: checkpoint persists STRUCT-KIND-SEARCH in manifest");

    /* Close and reopen via public adm_db_open! */
    CHECK(adm_db_close(db) == ADM_OK, "search: close before reopen");
    db = NULL;
    CHECK(adm_db_open(sh, db_name, 1, &db, &writable, &degraded) == ADM_OK,
          "search: reopen after checkpoint");
    CHECK(db != NULL && writable == 1 && degraded == 0, "search: reopened handle writable");

    /* Re-register search index on reopened DB (backfills from persisted checkpoint+logs!). */
    body.len = 0u;
    mv_list(&body, 7u);
    mv_int(&body, 10);
    mv_int(&body, 1);
    mv_int(&body, 1);
    mv_list(&body, 1u);
      mv_list(&body, 2u); mv_int(&body, 1); mv_real(&body, 2.0);
    mv_bool(&body, true);
    mv_int(&body, 2);
    mv_bool(&body, true);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "search: register after reopen");
    live_n = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_int(&cur, &live_n) && live_n == 3,
          "search: reopened index has all 3 persisted docs");

    /* Verify persisted search results survive reopen via both OP-SEARCH and OP-SEARCH-MATCHES! */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "alpi"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, false);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "search: OP-SEARCH after reopen");
    top_pk = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 5u && mv_rd_int(&cur, &hid) && mv_rd_int(&cur, &slsn) &&
              mv_rd_list(&cur, &hcnt) && hcnt == 1u &&
              mv_rd_list(&cur, &hit_pair_cnt) && hit_pair_cnt == 2u &&
              mv_rd_int(&cur, &top_pk) && top_pk == 1,
          "search: persisted ranked hit pk=1 survived reopen");

    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "alp"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, true);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "search: OP-SEARCH-MATCHES after reopen");
    pk_a = 0; pk_b = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 5u && mv_rd_int(&cur, &hid) && mv_rd_int(&cur, &slsn) &&
              mv_rd_list(&cur, &hcnt) && hcnt == 2u && mv_rd_int(&cur, &pk_a) && mv_rd_int(&cur, &pk_b) &&
              ((pk_a == 1 && pk_b == 2) || (pk_a == 2 && pk_b == 1)),
          "search: persisted OP-SEARCH-MATCHES {1, 2} survived reopen");

    CHECK(adm_db_close(db) == ADM_OK, "search: final close");
    if (!keep_db) {
        CHECK(adm_db_destroy(sh, db_name) == ADM_OK, "search: destroy");
    }

    /* R2 OP-OPEN-DEFS pre-replay SearchDef recovery + mmap_override=1 via adm_db_open_with_opts. */
    {
        uint8_t od_salt[8];
        CHECK(adm_shell_random_bytes(od_salt, sizeof(od_salt)) == ADM_OK, "search-od: random salt");
        build_create_3col_table(&msg, "od_docs", od_salt);
        CHECK(adm_db_create(sh, "search_open_defs_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                            msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "search-od: create db");
        AdmDbHandle *odb = NULL;
        CHECK(adm_db_open(sh, "search_open_defs_db", 1, &odb, &writable, &degraded) == ADM_OK,
              "search-od: open db");
        /* Register SearchDef on empty table -> checkpoint (cut_rows=0 + STRUCT-KIND-SEARCH). */
        body.len = 0u;
        mv_list(&body, 7u);
        mv_int(&body, 10); mv_int(&body, 1); mv_int(&body, 1);
        mv_list(&body, 1u); mv_list(&body, 2u); mv_int(&body, 1); mv_real(&body, 2.0);
        mv_bool(&body, true); mv_int(&body, 2); mv_bool(&body, true);
        CHECK(exec_ok(odb, 70u, &body, resp, 262144u, &rlen, &cur), "search-od: register def on empty table");
        CHECK(adm_db_maintain_checkpoint(odb, resp, 262144u, &rlen) == ADM_OK,
              "search-od: checkpoint empty table with STRUCT-KIND-SEARCH");
        /* Write 2 post-cut rows into ADML log so OP-OPEN-DEFS replay populates SearchIndex automatically. */
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 2u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 1);
            mv_list(&body, 3u); mv_int(&body, 1); mv_str(&body, "alpine summit trail"); mv_int(&body, 50);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 2);
            mv_list(&body, 3u); mv_int(&body, 2); mv_str(&body, "alpine glacier peak"); mv_int(&body, 90);
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(odb, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
              "search-od: write 2 post-cut rows");
        CHECK(adm_db_close(odb) == ADM_OK, "search-od: close before adm_db_open_with_opts");
        odb = NULL;

        /* Mismatched def-version in open_defs_mv MUST fail closed. */
        Buf bad_defs;
        buf_init(&bad_defs, 128u);
        mv_list(&bad_defs, 1u);
        mv_list(&bad_defs, 6u);
          mv_int(&bad_defs, 1); mv_int(&bad_defs, 2);
          mv_list(&bad_defs, 1u); mv_list(&bad_defs, 2u); mv_int(&bad_defs, 1); mv_real(&bad_defs, 2.0);
          mv_bool(&bad_defs, true); mv_int(&bad_defs, 2); mv_bool(&bad_defs, true);
        AdmOpenOpts bad_opts;
        memset(&bad_opts, 0, sizeof(bad_opts));
        bad_opts.require_writable = 1;
        bad_opts.mmap_override = 1;
        bad_opts.open_defs_mv = bad_defs.data;
        bad_opts.open_defs_mv_len = bad_defs.len;
        CHECK(adm_db_open_with_opts(sh, "search_open_defs_db", &bad_opts, &odb, &writable, &degraded) != ADM_OK &&
                  odb == NULL,
              "search-od: mismatched OP-OPEN-DEFS def-version fails closed");
        buf_free(&bad_defs);

        /* Matching OP-OPEN-DEFS recovers SearchIndex immediately on open (zero manual act-10 call!). */
        Buf good_defs;
        buf_init(&good_defs, 128u);
        mv_list(&good_defs, 1u);
        mv_list(&good_defs, 6u);
          mv_int(&good_defs, 1); mv_int(&good_defs, 1);
          mv_list(&good_defs, 1u); mv_list(&good_defs, 2u); mv_int(&good_defs, 1); mv_real(&good_defs, 2.0);
          mv_bool(&good_defs, true); mv_int(&good_defs, 2); mv_bool(&good_defs, true);
        AdmOpenOpts good_opts;
        memset(&good_opts, 0, sizeof(good_opts));
        good_opts.require_writable = 1;
        good_opts.mmap_override = 1;
        good_opts.open_defs_mv = good_defs.data;
        good_opts.open_defs_mv_len = good_defs.len;
        CHECK(adm_db_open_with_opts(sh, "search_open_defs_db", &good_opts, &odb, &writable, &degraded) == ADM_OK &&
                  odb != NULL,
              "search-od: adm_db_open_with_opts with matching OP-OPEN-DEFS succeeds");
        buf_free(&good_defs);
        CHECK(adm_db_mapped_segment_count(odb) >= 1u,
              "search-od: mmap_override=1 maps >= 1 segment on reopened search db");

        body.len = 0u;
        mv_list(&body, 5u);
        mv_int(&body, 1); mv_str(&body, "alpine"); mv_int(&body, 10); mv_bool(&body, false); mv_bool(&body, false);
        CHECK(exec_ok(odb, 20u, &body, resp, 262144u, &rlen, &cur),
              "search-od: immediate OP-SEARCH succeeds after OP-OPEN-DEFS without act-10 re-register");
        uint32_t od_c = 0u, od_hc = 0u, od_p1 = 0u, od_p2 = 0u;
        int64_t od_hid = 0, od_lsn = 0, od_pk1 = 0, od_pk2 = 0;
        double od_sc1 = 0.0, od_sc2 = 0.0;
        CHECK(mv_rd_list(&cur, &od_c) && od_c == 5u &&
                  mv_rd_int(&cur, &od_hid) && mv_rd_int(&cur, &od_lsn) &&
                  mv_rd_list(&cur, &od_hc) && od_hc == 2u &&
                  mv_rd_list(&cur, &od_p1) && od_p1 == 2u &&
                  mv_rd_int(&cur, &od_pk1) && od_pk1 == 2 && mv_rd_real(&cur, &od_sc1) &&
                  mv_rd_list(&cur, &od_p2) && od_p2 == 2u &&
                  mv_rd_int(&cur, &od_pk2) && od_pk2 == 1 && mv_rd_real(&cur, &od_sc2),
              "search-od: OP-OPEN-DEFS replay ranks pk=2 ahead of pk=1");

        CHECK(adm_db_close(odb) == ADM_OK, "search-od: close");
        CHECK(adm_db_destroy(sh, "search_open_defs_db") == ADM_OK, "search-od: destroy");
    }

    /* Deferred Search/Full regression on profile_search_native with real persisted ADMF+ADMD fixture! */
    run_search_deferred_admf_test(sh, root, "search_c1_defopen_db");

    buf_free(&body);
    buf_free(&msg);
    free(resp);
}

/* --------------------------------------------------------------------------
 * Profile 3 (full) end-to-end: search + vector sidecar + checkpoint + reopen
 * -------------------------------------------------------------------------- */
typedef struct ConcurrentReaderArg {
    AdmDbHandle *db;
    int iters;
    int errors;
} ConcurrentReaderArg;

static void *concurrent_reader_thread(void *varg) {
    ConcurrentReaderArg *a = (ConcurrentReaderArg *)varg;
    uint8_t *rbuf = (uint8_t *)malloc(65536u);
    Buf body, msg;
    buf_init(&body, 64u);
    buf_init(&msg, 128u);
    if (rbuf == NULL) {
        a->errors++;
        return NULL;
    }
    for (int i = 0; i < a->iters; i++) {
        body.len = 0u;
        mv_list(&body, 2u);
        mv_int(&body, 1);
        mv_int(&body, 10);
        finish_admq(&msg, 18u, &body);
        size_t rlen = 0u;
        int32_t st = adm_db_exec_raw(a->db, msg.data, msg.len, rbuf, 65536u, &rlen);
        uint32_t ast = 999u;
        MvCur cur;
        if (st != ADM_OK || !admr_header_ok(rbuf, rlen, &ast, &cur) || ast != 0u) {
            a->errors++;
        }
        if ((i % 4) == 0) {
            if (adm_db_flush(a->db, NULL) != ADM_OK) {
                a->errors++;
            }
        }
    }
    buf_free(&msg);
    buf_free(&body);
    free(rbuf);
    return NULL;
}

static void run_full_tests(AdmShell *sh) {
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);

    uint8_t salt[8];
    CHECK(adm_shell_random_bytes(salt, sizeof(salt)) == ADM_OK, "full: random salt");
    build_create_3col_table(&msg, "items", salt);

    CHECK(adm_db_create(sh, "full_e2e_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "full: adm_db_create");

    AdmDbHandle *db = NULL;
    int32_t writable = 0, degraded = 0;
    CHECK(adm_db_open(sh, "full_e2e_db", 1, &db, &writable, &degraded) == ADM_OK, "full: adm_db_open");
    CHECK(db != NULL && writable == 1 && degraded == 0, "full: writable & not degraded");

    /* Insert 2 rows (pk=10 and pk=20) via adm_db_write_raw! */
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 2u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 10);
        mv_list(&body, 3u); mv_int(&body, 10); mv_str(&body, "quantum vector engine"); mv_int(&body, 10);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 20);
        mv_list(&body, 3u); mv_int(&body, 20); mv_str(&body, "solar wind turbine"); mv_int(&body, 20);
    mv_int(&body, INT64_C(100) * 1024 * 1024);

    MvCur cur;
    uint32_t cnt = 0u;
    finish_admq(&msg, 16u, &body);
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
          "full: adm_db_write_raw 2 rows");
    uint32_t fst = 999u;
    CHECK(admr_header_ok(resp, rlen, &fst, &cur) && fst == 0u, "full: adm_db_write_raw OK");

    /* Register search index (sid=1 on tid=1). */
    body.len = 0u;
    mv_list(&body, 7u);
    mv_int(&body, 10); mv_int(&body, 1); mv_int(&body, 1);
    mv_list(&body, 1u); mv_list(&body, 2u); mv_int(&body, 1); mv_real(&body, 1.0);
    mv_bool(&body, false); mv_int(&body, 0); mv_bool(&body, false);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: register search index");

    /* Register vector sidecar (act 20: [20, sid=2, metric=2(Cosine), dim=4, max_bytes=4MiB, tid=1]). */
    body.len = 0u;
    mv_list(&body, 6u);
    mv_int(&body, 20); mv_int(&body, 2); mv_int(&body, 2); mv_int(&body, 4);
    mv_int(&body, INT64_C(4) * 1024 * 1024); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: register vector sidecar");

    /* Put vectors for pk=10 and pk=20 (act 21). */
    body.len = 0u;
    mv_list(&body, 6u);
    mv_int(&body, 21); mv_int(&body, 2); mv_int(&body, 10);
    mv_list(&body, 4u); mv_real(&body, 1.0); mv_real(&body, 0.0); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 1); mv_int(&body, 0);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: vec-put pk=10");

    body.len = 0u;
    mv_list(&body, 6u);
    mv_int(&body, 21); mv_int(&body, 2); mv_int(&body, 20);
    mv_list(&body, 4u); mv_real(&body, 0.0); mv_real(&body, 1.0); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 0);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: vec-put pk=20");

    /* Promote vector delta into an HNSW shard (act 23) so act 25 emits an ADMH v1 HNSW graph snapshot! */
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 23); mv_int(&body, 2);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: vec-promote-delta into HNSW shard");

    /* Execute OP-SEARCH for "quant" -> pk=10. */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "quant"); mv_int(&body, 5); mv_bool(&body, false); mv_bool(&body, false);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "full: OP-SEARCH 'quant'");

    /* Execute OP-VECTOR-SEARCH (op=21) near [0.95, 0.05, 0, 0] -> capture exact + HNSW scores for ADMH parity. */
    body.len = 0u;
    mv_list(&body, 8u);
    mv_int(&body, 2);
    mv_list(&body, 4u); mv_real(&body, 0.95); mv_real(&body, 0.05); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 16); mv_bool(&body, true);
    mv_null(&body); mv_null(&body); mv_real(&body, 60.0);
    CHECK(exec_ok(db, 21u, &body, resp, 262144u, &rlen, &cur), "full: OP-VECTOR-SEARCH");
    uint32_t outer_c = 0u, hits_c = 0u, pair_c = 0u, pair_c2 = 0u;
    int64_t v_pk = 0, v_pk2 = 0;
    double v_sc = 0.0, v_sc2 = 0.0;
    CHECK(mv_rd_list(&cur, &outer_c) && outer_c == 1u &&
              mv_rd_list(&cur, &hits_c) && hits_c == 2u &&
              mv_rd_list(&cur, &pair_c) && pair_c == 2u &&
              mv_rd_int(&cur, &v_pk) && v_pk == 10 && mv_rd_real(&cur, &v_sc) &&
              mv_rd_list(&cur, &pair_c2) && pair_c2 == 2u &&
              mv_rd_int(&cur, &v_pk2) && v_pk2 == 20 && mv_rd_real(&cur, &v_sc2),
          "full: OP-VECTOR-SEARCH top hits are pk=10 then pk=20");
    double pre_exact_sc1 = v_sc, pre_exact_sc2 = v_sc2;

    body.len = 0u;
    mv_list(&body, 8u);
    mv_int(&body, 2);
    mv_list(&body, 4u); mv_real(&body, 0.95); mv_real(&body, 0.05); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 16); mv_bool(&body, false);
    mv_null(&body); mv_null(&body); mv_real(&body, 60.0);
    CHECK(exec_ok(db, 21u, &body, resp, 262144u, &rlen, &cur), "full: OP-VECTOR-SEARCH HNSW before ADMH save");
    int64_t pre_hnsw_pk1 = 0, pre_hnsw_pk2 = 0;
    double pre_hnsw_sc1 = 0.0, pre_hnsw_sc2 = 0.0;
    CHECK(mv_rd_list(&cur, &outer_c) && outer_c == 1u &&
              mv_rd_list(&cur, &hits_c) && hits_c == 2u &&
              mv_rd_list(&cur, &pair_c) && pair_c == 2u &&
              mv_rd_int(&cur, &pre_hnsw_pk1) && pre_hnsw_pk1 == 10 && mv_rd_real(&cur, &pre_hnsw_sc1) &&
              mv_rd_list(&cur, &pair_c2) && pair_c2 == 2u &&
              mv_rd_int(&cur, &pre_hnsw_pk2) && pre_hnsw_pk2 == 20 && mv_rd_real(&cur, &pre_hnsw_sc2),
          "full: OP-VECTOR-SEARCH HNSW before ADMH save returns pk=10 then pk=20");

    /* Flush & encode search segments (act 11 + 13) and vector sidecar (act 25 -> ADMH v1) before checkpoint! */
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 11); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: search flush-delta");

    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 13); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: search encode-segs");
    uint32_t enc_c = 0u, pairs_c = 0u, sp_c = 0u;
    int64_t s_gen = 0, s_next_id = 0, s_seg_id = 0;
    const uint8_t *admf_p = NULL, *admd_p = NULL;
    size_t admf_n = 0u, admd_n = 0u;
    CHECK(mv_rd_list(&cur, &enc_c) && enc_c == 3u &&
              mv_rd_int(&cur, &s_gen) && mv_rd_int(&cur, &s_next_id) &&
              mv_rd_list(&cur, &pairs_c) && pairs_c == 1u &&
              mv_rd_list(&cur, &sp_c) && sp_c == 3u &&
              mv_rd_int(&cur, &s_seg_id) &&
              mv_rd_bytes_or_str(&cur, 6u, &admf_p, &admf_n) && admf_n > 0u &&
              mv_rd_bytes_or_str(&cur, 6u, &admd_p, &admd_n) && admd_n > 0u,
          "full: parsed encoded ADMF/ADMD search segment");
    uint8_t *admf_copy = (uint8_t *)malloc(admf_n > 0u ? admf_n : 1u);
    uint8_t *admd_copy = (uint8_t *)malloc(admd_n > 0u ? admd_n : 1u);
    if (admf_copy != NULL && admf_n > 0u) memcpy(admf_copy, admf_p, admf_n);
    if (admd_copy != NULL && admd_n > 0u) memcpy(admd_copy, admd_p, admd_n);

    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 25); mv_int(&body, 2);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: vector encode-seg (ADMH v1)");
    uint32_t venc_c = 0u;
    const uint8_t *admv_p = NULL;
    size_t admv_n = 0u;
    CHECK(mv_rd_list(&cur, &venc_c) && venc_c == 1u &&
              mv_rd_bytes_or_str(&cur, 6u, &admv_p, &admv_n) &&
              admv_n >= 4u && memcmp(admv_p, "ADMH", 4u) == 0,
          "full: action 25 emits ADMH v1 snapshot with 'ADMH' magic");
    uint8_t *admv_copy = (uint8_t *)malloc(admv_n > 0u ? admv_n : 1u);
    if (admv_copy != NULL && admv_n > 0u) memcpy(admv_copy, admv_p, admv_n);

    /* Checkpoint both STRUCT-KIND-SEARCH + STRUCT-KIND-VECTOR via adm_db_maintain_checkpoint! */
    CHECK(adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) == ADM_OK,
          "full: adm_db_maintain_checkpoint with search + vector structs");
    CHECK(adm_db_close(db) == ADM_OK, "full: close before reopen");
    db = NULL;
    CHECK(adm_db_open(sh, "full_e2e_db", 1, &db, &writable, &degraded) == ADM_OK,
          "full: reopen with search + vector manifest succeeds");
    CHECK(db != NULL && writable == 1 && degraded == 0, "full: reopened handle writable");

    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 10);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "full: OP-GET pk=10 after reopen");
    bool found = false;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found,
          "full: pk=10 survived reopen");

    /* Restore search (act 10 + act 14) and vector (act 26 ADMH v1) sidecars and assert LIVE bit-identical queries! */
    body.len = 0u;
    mv_list(&body, 7u);
    mv_int(&body, 10); mv_int(&body, 1); mv_int(&body, 1);
    mv_list(&body, 1u); mv_list(&body, 2u); mv_int(&body, 1); mv_real(&body, 1.0);
    mv_bool(&body, false); mv_int(&body, 0); mv_bool(&body, false);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: re-register search def after reopen");

    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 14); mv_int(&body, 1); mv_int(&body, s_gen); mv_int(&body, s_next_id);
    mv_list(&body, 1u); mv_list(&body, 3u); mv_int(&body, s_seg_id);
    mv_bytes(&body, admf_copy, admf_n); mv_bytes(&body, admd_copy, admd_n);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: search reopen-segs after reopen");

    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 26); mv_int(&body, 2); mv_int(&body, INT64_C(4) * 1024 * 1024);
    mv_bytes(&body, admv_copy, admv_n); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "full: vector reopen-seg (ADMH v1) after reopen");
    uint32_t vload_c = 0u;
    int64_t vload_live = 0, vload_shards = 0;
    CHECK(mv_rd_list(&cur, &vload_c) && vload_c == 2u &&
              mv_rd_int(&cur, &vload_live) && vload_live == 2 &&
              mv_rd_int(&cur, &vload_shards) && vload_shards == 1,
          "full: action 26 ADMH v1 load reports live_count=2, shard_count=1");

    free(admf_copy);
    free(admd_copy);
    free(admv_copy);

    /* Assert LIVE OP-SEARCH after checkpoint -> close -> reopen! */
    body.len = 0u;
    mv_list(&body, 5u);
    mv_int(&body, 1); mv_str(&body, "quant"); mv_int(&body, 5); mv_bool(&body, false); mv_bool(&body, false);
    CHECK(exec_ok(db, 20u, &body, resp, 262144u, &rlen, &cur), "full: LIVE OP-SEARCH 'quant' after reopen");
    uint32_t sr_c = 0u, sh_c = 0u, shp_c = 0u;
    int64_t sr_hid = 0, sr_lsn = 0, sr_pk = 0;
    double sr_sc = 0.0;
    CHECK(mv_rd_list(&cur, &sr_c) && sr_c == 5u &&
              mv_rd_int(&cur, &sr_hid) && mv_rd_int(&cur, &sr_lsn) &&
              mv_rd_list(&cur, &sh_c) && sh_c == 1u &&
              mv_rd_list(&cur, &shp_c) && shp_c == 2u &&
              mv_rd_int(&cur, &sr_pk) && sr_pk == 10 && mv_rd_real(&cur, &sr_sc),
          "full: LIVE OP-SEARCH after reopen returns pk=10");

    /* Assert BIT-IDENTICAL LIVE OP-VECTOR-SEARCH (exact & HNSW) after ADMH v1 save -> reopen -> load! */
    body.len = 0u;
    mv_list(&body, 8u);
    mv_int(&body, 2);
    mv_list(&body, 4u); mv_real(&body, 0.95); mv_real(&body, 0.05); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 16); mv_bool(&body, true);
    mv_null(&body); mv_null(&body); mv_real(&body, 60.0);
    CHECK(exec_ok(db, 21u, &body, resp, 262144u, &rlen, &cur), "full: LIVE OP-VECTOR-SEARCH exact after ADMH load");
    outer_c = 0u; hits_c = 0u; pair_c = 0u; pair_c2 = 0u; v_pk = 0; v_pk2 = 0; v_sc = 0.0; v_sc2 = 0.0;
    CHECK(mv_rd_list(&cur, &outer_c) && outer_c == 1u &&
              mv_rd_list(&cur, &hits_c) && hits_c == 2u &&
              mv_rd_list(&cur, &pair_c) && pair_c == 2u &&
              mv_rd_int(&cur, &v_pk) && v_pk == 10 && mv_rd_real(&cur, &v_sc) &&
              mv_rd_list(&cur, &pair_c2) && pair_c2 == 2u &&
              mv_rd_int(&cur, &v_pk2) && v_pk2 == 20 && mv_rd_real(&cur, &v_sc2) &&
              memcmp(&v_sc, &pre_exact_sc1, sizeof(double)) == 0 &&
              memcmp(&v_sc2, &pre_exact_sc2, sizeof(double)) == 0,
          "full: ADMH v1 exact OP-VECTOR-SEARCH scores are bit-identical after reopen");

    body.len = 0u;
    mv_list(&body, 8u);
    mv_int(&body, 2);
    mv_list(&body, 4u); mv_real(&body, 0.95); mv_real(&body, 0.05); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 16); mv_bool(&body, false);
    mv_null(&body); mv_null(&body); mv_real(&body, 60.0);
    CHECK(exec_ok(db, 21u, &body, resp, 262144u, &rlen, &cur), "full: LIVE OP-VECTOR-SEARCH HNSW after ADMH load");
    outer_c = 0u; hits_c = 0u; pair_c = 0u; pair_c2 = 0u; v_pk = 0; v_pk2 = 0; v_sc = 0.0; v_sc2 = 0.0;
    CHECK(mv_rd_list(&cur, &outer_c) && outer_c == 1u &&
              mv_rd_list(&cur, &hits_c) && hits_c == 2u &&
              mv_rd_list(&cur, &pair_c) && pair_c == 2u &&
              mv_rd_int(&cur, &v_pk) && v_pk == pre_hnsw_pk1 && mv_rd_real(&cur, &v_sc) &&
              mv_rd_list(&cur, &pair_c2) && pair_c2 == 2u &&
              mv_rd_int(&cur, &v_pk2) && v_pk2 == pre_hnsw_pk2 && mv_rd_real(&cur, &v_sc2) &&
              memcmp(&v_sc, &pre_hnsw_sc1, sizeof(double)) == 0 &&
              memcmp(&v_sc2, &pre_hnsw_sc2, sizeof(double)) == 0,
          "full: ADMH v1 HNSW OP-VECTOR-SEARCH results are bit-identical after reopen");

    /* Regression (Item 7): undersized resp_cap on adm_db_write_raw preserves committed ADMR for adm_db_read_response! */
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 30);
        mv_list(&body, 3u); mv_int(&body, 30); mv_str(&body, "small-buffer-pump-recovery"); mv_int(&body, 30);
    mv_int(&body, INT64_C(100) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    uint8_t tiny[4];
    size_t need_len = 0u;
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, tiny, sizeof(tiny), &need_len) == ADM_ERR_CAPACITY_EXCEEDED &&
              need_len >= 16u,
          "full: undersized adm_db_write_raw returns CAPACITY_EXCEEDED with need_len");
    size_t need_len2 = 0u;
    CHECK(adm_db_read_response(db, tiny, sizeof(tiny), &need_len2) == ADM_ERR_CAPACITY_EXCEEDED &&
              need_len2 == need_len,
          "full: undersized adm_db_read_response keeps preserved pump response");
    size_t probe_len = 0u;
    CHECK(adm_db_read_response(db, NULL, 0u, &probe_len) == ADM_ERR_CAPACITY_EXCEEDED &&
              probe_len == need_len,
          "full: NULL/0 adm_db_read_response size-probe keeps preserved pump response");
    CHECK(adm_db_read_response(db, resp, 262144u, &rlen) == ADM_OK && rlen == need_len &&
              admr_header_ok(resp, rlen, &fst, &cur) && fst == 0u,
          "full: adm_db_read_response drains preserved committed pump response cleanly");
    /* Stale pending_pump_resp must be cleared & non-OK undersized ADMR preserved on duplicate-key write! */
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 31);
        mv_list(&body, 3u); mv_int(&body, 31); mv_str(&body, "stale-pump-seed"); mv_int(&body, 31);
    mv_int(&body, INT64_C(100) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, tiny, sizeof(tiny), &need_len) == ADM_ERR_CAPACITY_EXCEEDED &&
              need_len >= 16u,
          "full: seed pk=31 with undersized buf preserves OK pump response");
    /* Re-send duplicate pk=31 with undersized buf: engine returns STATUS-DUPLICATE-KEY (911). */
    size_t dup_need = 0u;
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, tiny, sizeof(tiny), &dup_need) == ADM_ERR_CAPACITY_EXCEEDED &&
              dup_need >= 16u,
          "full: duplicate pk=31 with undersized buf returns CAPACITY_EXCEEDED");
    CHECK(adm_db_read_response(db, resp, 262144u, &rlen) == ADM_OK && rlen == dup_need &&
              admr_header_ok(resp, rlen, &fst, &cur) && fst == 911u,
          "full: adm_db_read_response delivers duplicate-key status=911, never stale OK status=0");
    size_t null_need = 0u;
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, NULL, 0u, &null_need) == ADM_ERR_CAPACITY_EXCEEDED &&
              null_need == dup_need,
          "full: NULL/0 adm_db_write_raw preserves the duplicate-key response, never a false ADM_OK");
    CHECK(adm_db_read_response(db, resp, 262144u, &rlen) == ADM_OK && rlen == dup_need &&
              admr_header_ok(resp, rlen, &fst, &cur) && fst == 911u,
          "full: adm_db_read_response drains the NULL/0 adm_db_write_raw duplicate-key response");
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 30);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "full: OP-GET pk=30 after pump recovery");
    found = false;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found,
          "full: pk=30 committed once and readable");

    /* Regression (Item 1): concurrent per-handle serialization across threads (op_mu). */
    ConcurrentReaderArg ra1 = { db, 12, 0 };
    ConcurrentReaderArg ra2 = { db, 12, 0 };
    pthread_t th1, th2;
    CHECK(pthread_create(&th1, NULL, concurrent_reader_thread, &ra1) == 0, "full: spawn concurrent worker 1");
    CHECK(pthread_create(&th2, NULL, concurrent_reader_thread, &ra2) == 0, "full: spawn concurrent worker 2");
    pthread_join(th1, NULL);
    pthread_join(th2, NULL);
    CHECK(ra1.errors == 0 && ra2.errors == 0, "full: concurrent per-handle ops had 0 errors");

    CHECK(adm_db_close(db) == ADM_OK, "full: final close");
    CHECK(adm_db_destroy(sh, "full_e2e_db") == ADM_OK, "full: destroy");

    buf_free(&body);
    buf_free(&msg);
    free(resp);
}

/* External test hook from adm_core.c for barrier-controlled mid-flight ckpt_in_flight & post-flush readback tamper. */
/* Declared in adm_core.h under ADM_ENABLE_TEST_HOOKS. */

typedef struct CkptTamperCtx {
    int mode; /* 1=flip payload, 2=flip trailer, 3=append byte, 4=barrier, 5=CRC-valid bad ADRS dir, 6=ADRG-only flip */
    pthread_mutex_t mu;
    pthread_cond_t cv;
    bool entered;
    bool release;
} CkptTamperCtx;

static void ckpt_tamper_hook(AdmDbHandle *h, const char *seg_name, void *vctx) {
    CkptTamperCtx *ctx = (CkptTamperCtx *)vctx;
    if (ctx == NULL || h == NULL || seg_name == NULL) return;
    AdmStoreHandle *sth = adm_db_store_handle(h);
    if (ctx->mode == 4) {
        pthread_mutex_lock(&ctx->mu);
        ctx->entered = true;
        pthread_cond_signal(&ctx->cv);
        while (!ctx->release) {
            pthread_cond_wait(&ctx->cv, &ctx->mu);
        }
        pthread_mutex_unlock(&ctx->mu);
        return;
    }
    if (ctx->mode == 6) {
        /* Corrupt ONLY ADRG register segment (seg-*-2.adms), leaving ROWS segment untouched! */
        size_t slen = strlen(seg_name);
        if (slen < 7u || strcmp(seg_name + slen - 7u, "-2.adms") != 0) return;
    }
    if (sth == NULL || sth->ed_fd < 0) return;
    int fd = openat(sth->ed_fd, seg_name, O_RDWR | O_CLOEXEC | O_NOFOLLOW);
    if (fd < 0) return;
    struct stat st;
    if (fstat(fd, &st) == 0 && st.st_size >= 84) {
        if (ctx->mode == 1 || ctx->mode == 6) {
            uint8_t b = 0u;
            off_t pos = (st.st_size > 200) ? 120 : 80;
            if (pread(fd, &b, 1u, pos) == 1) {
                b ^= 0x01u;
                (void)pwrite(fd, &b, 1u, pos);
            }
        } else if (ctx->mode == 2) {
            uint8_t b = 0u;
            off_t pos = st.st_size - 1;
            if (pread(fd, &b, 1u, pos) == 1) {
                b ^= 0x01u;
                (void)pwrite(fd, &b, 1u, pos);
            }
        } else if (ctx->mode == 3) {
            uint8_t z = 0x5Au;
            (void)pwrite(fd, &z, 1u, st.st_size);
        } else if (ctx->mode == 7) {
            /* Flip ciphertext byte AND recompute trailing 4-byte outer ADME CRC32C -> isolates AEAD AUTH_FAILED! */
            uint8_t *buf = (uint8_t *)malloc((size_t)st.st_size);
            if (buf != NULL && pread(fd, buf, (size_t)st.st_size, 0) == st.st_size && st.st_size > 128) {
                buf[120] ^= 0x01u;
                uint32_t ncrc = adm_crc32c(buf, (size_t)st.st_size - 4u);
                adm_put_le32(buf + (size_t)st.st_size - 4u, ncrc);
                (void)pwrite(fd, buf, (size_t)st.st_size, 0);
            }
            free(buf);
        } else if (ctx->mode == 5) {
            /* CRC-consistent malformed ADRS directory: corrupt nrows in dir entry 0 and recompute block 0 & meta CRC! */
            uint8_t *buf = (uint8_t *)malloc((size_t)st.st_size);
            if (buf != NULL && pread(fd, buf, (size_t)st.st_size, 0) == st.st_size) {
                uint32_t ver = adm_get_le32(buf + 4u);
                uint64_t pay_len = adm_get_le64(buf + 64u);
                if (ver == 2u && pay_len >= 48u && memcmp(buf + 80u, "ADRS", 4u) == 0) {
                    uint32_t dir_off = adm_get_le32(buf + 80u + 12u);
                    if (dir_off + 24u <= pay_len && dir_off + 24u <= 65536u) {
                        /* Corrupt nrows to 999999 (breaks offs_off == pk_off + nrows * 8) while keeping ALL CRCs valid! */
                        adm_put_le32(buf + 80u + dir_off + 8u, 999999u);
                        size_t b0_len = (pay_len > 65536u) ? 65536u : (size_t)pay_len;
                        uint32_t b0_crc = adm_crc32c(buf + 80u, b0_len);
                        uint32_t nb = (uint32_t)((pay_len + 65535u) >> 16);
                        size_t ft_off = (size_t)(80u + pay_len);
                        size_t ft_len = 20u + (size_t)nb * 4u;
                        adm_put_le32(buf + ft_off + 16u, b0_crc);
                        uint32_t mcrc = adm_crc32c_update(adm_crc32c(buf, 80u), buf + ft_off, ft_len - 4u);
                        adm_put_le32(buf + ft_off + ft_len - 4u, mcrc);
                        (void)pwrite(fd, buf, (size_t)st.st_size, 0);
                    }
                }
            }
            free(buf);
        } else if (ctx->mode == 7) {
            /* CRC-consistent ADRS v2 payload with end_off < pay_len (trailing unindexed byte) & matching offs[nrows]. */
            uint8_t *buf = (uint8_t *)malloc((size_t)st.st_size);
            if (buf != NULL && pread(fd, buf, (size_t)st.st_size, 0) == st.st_size) {
                uint32_t ver = adm_get_le32(buf + 4u);
                uint64_t pay_len = adm_get_le64(buf + 64u);
                if (ver == 2u && pay_len >= 48u && memcmp(buf + 80u, "ADRS", 4u) == 0) {
                    uint32_t dir_off = adm_get_le32(buf + 80u + 12u);
                    uint32_t nrows = adm_get_le32(buf + 80u + dir_off + 8u);
                    uint32_t offs_off = adm_get_le32(buf + 80u + dir_off + 16u);
                    uint32_t end_off = adm_get_le32(buf + 80u + dir_off + 20u);
                    uint32_t last_off_pos = offs_off + nrows * 4u;
                    if (nrows > 0u && end_off == (uint32_t)pay_len && last_off_pos + 4u <= pay_len) {
                        uint32_t prev_off = adm_get_le32(buf + 80u + offs_off + (nrows - 1u) * 4u);
                        if (end_off > prev_off + 2u) {
                            adm_put_le32(buf + 80u + dir_off + 20u, end_off - 1u);
                            adm_put_le32(buf + 80u + last_off_pos, end_off - 1u);
                            uint32_t nb = (uint32_t)((pay_len + 65535u) >> 16);
                            size_t ft_off = (size_t)(80u + pay_len);
                            size_t ft_len = 20u + (size_t)nb * 4u;
                            for (uint32_t b = 0u; b < nb; b++) {
                                uint64_t boff = (uint64_t)b << 16;
                                size_t blen = (size_t)((pay_len - boff > 65536u) ? 65536u : (pay_len - boff));
                                adm_put_le32(buf + ft_off + 16u + (size_t)b * 4u, adm_crc32c(buf + 80u + boff, blen));
                            }
                            uint32_t mcrc = adm_crc32c_update(adm_crc32c(buf, 80u), buf + ft_off, ft_len - 4u);
                            adm_put_le32(buf + ft_off + ft_len - 4u, mcrc);
                            (void)pwrite(fd, buf, (size_t)st.st_size, 0);
                        }
                    }
                }
            }
            free(buf);
        }
        (void)fsync(fd);
    }
    (void)close(fd);
}

#ifdef ADM_HAS_SEAL
static void build_dummy_admc_c(uint8_t out[68], uint8_t kind, uint64_t gid) {
    memset(out, 0, 68u);
    out[0] = 'A'; out[1] = 'D'; out[2] = 'M'; out[3] = 'C';
    out[4] = 1u; out[5] = kind;
    adm_put_le64(out + 8u, gid);
    for (size_t i = 0u; i < 32u; i++) out[16u + i] = (uint8_t)('0' + (i % 10u));
    adm_put_le64(out + 48u, 1u);
    adm_put_le64(out + 56u, 1u);
    adm_put_le32(out + 64u, adm_crc32c(out, 64u));
}

static uint32_t seal_write_row_op_c(AdmDbHandle *db, int64_t op_kind, int64_t pk, const char *title, int64_t rank,
                                    int32_t explicit_flush, uint8_t *resp, size_t rcap) {
    Buf body, req;
    buf_init(&body, strlen(title) + 256u);
    buf_init(&req, strlen(title) + 320u);
    mv_list(&body, 3u);
    mv_list(&body, 1u);
      mv_list(&body, 3u);
      mv_int(&body, op_kind); /* 1=insert, 2=upsert */
      mv_int(&body, 1); /* tid */
      mv_list(&body, 2u);
        mv_int(&body, pk);
        mv_list(&body, 3u);
          mv_int(&body, pk);
          mv_str(&body, title);
          mv_int(&body, rank);
    mv_int(&body, INT64_C(256) * 1024 * 1024);
    mv_int(&body, 1000 + pk);
    finish_admq(&req, 16u, &body);
    buf_free(&body);
    size_t rlen = 0u;
    int32_t st = adm_db_write_raw(db, req.data, req.len, explicit_flush, resp, rcap, &rlen);
    buf_free(&req);
    uint32_t ast = 999u;
    MvCur cur;
    if (st != ADM_OK || !admr_header_ok(resp, rlen, &ast, &cur)) {
        return 999u;
    }
    return ast;
}

static uint32_t seal_write_row_status_c(AdmDbHandle *db, int64_t pk, const char *title, int64_t rank,
                                        int32_t explicit_flush, uint8_t *resp, size_t rcap) {
    return seal_write_row_op_c(db, 1, pk, title, rank, explicit_flush, resp, rcap);
}

static uint32_t seal_delete_row_status_c(AdmDbHandle *db, int64_t pk, int32_t explicit_flush,
                                         uint8_t *resp, size_t rcap) {
    Buf body, req;
    buf_init(&body, 128u);
    buf_init(&req, 192u);
    mv_list(&body, 3u);
    mv_list(&body, 1u);
      mv_list(&body, 3u);
      mv_int(&body, 4); /* delete */
      mv_int(&body, 1); /* tid */
      mv_int(&body, pk);
    mv_int(&body, INT64_C(256) * 1024 * 1024);
    mv_int(&body, 2000 + pk);
    finish_admq(&req, 16u, &body);
    buf_free(&body);
    size_t rlen = 0u;
    int32_t st = adm_db_write_raw(db, req.data, req.len, explicit_flush, resp, rcap, &rlen);
    buf_free(&req);
    uint32_t ast = 999u;
    MvCur cur;
    if (st != ADM_OK || !admr_header_ok(resp, rlen, &ast, &cur)) {
        return 999u;
    }
    return ast;
}

static bool seal_get_row_c(AdmDbHandle *db, int64_t pk, const char *expect_title, int64_t expect_rank,
                           uint8_t *resp, size_t rcap);

static void run_sealed_reopen_ceiling_case(AdmShell *sh, const AdmSealKeyConfig *scfg, const char *db_name,
                                           uint64_t heap_budget, size_t row_payload_bytes, uint8_t *resp) {
    uint8_t salt_c[8] = {41, 42, 43, 44, 45, 46, 47, 48};
    Buf cbody, cmsg;
    buf_init(&cbody, 1024u);
    buf_init(&cmsg, 2048u);
    mv_list(&cbody, 9u);
    mv_list(&cbody, 1u);
      mv_list(&cbody, 7u);
      mv_int(&cbody, 1); mv_str(&cbody, "capitems"); mv_int(&cbody, 1); mv_str(&cbody, "id");
      mv_int(&cbody, 0); mv_int(&cbody, 0);
      mv_list(&cbody, 3u);
        mv_list(&cbody, 9u);
        mv_int(&cbody, 1); mv_str(&cbody, "id"); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_bool(&cbody, false); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
        mv_list(&cbody, 9u);
        mv_int(&cbody, 2); mv_str(&cbody, "payload"); mv_int(&cbody, 3);
        mv_bool(&cbody, false); mv_bool(&cbody, true); mv_int(&cbody, 262144);
        mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
        mv_list(&cbody, 9u);
        mv_int(&cbody, 3); mv_str(&cbody, "rank"); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_bool(&cbody, false); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
    mv_int(&cbody, 1);
    mv_int(&cbody, ADM_DUR_MODE_NORMAL);
    mv_int(&cbody, ADM_DUR_CLASS_POWER);
    mv_int(&cbody, (int64_t)heap_budget);
    mv_int(&cbody, 0);
    mv_int(&cbody, 1);
    mv_bytes(&cbody, salt_c, sizeof(salt_c));
    mv_int(&cbody, 1);
    finish_admq(&cmsg, 1u, &cbody);

    size_t rlen = 0u;
    CHECK(adm_db_create_sealed(sh, db_name, ADM_DUR_MODE_NORMAL, heap_budget, scfg,
                               cmsg.data, cmsg.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
          "seal-cap: create sealed DB");
    AdmDbHandle *db = NULL;
    int32_t sw = 0, sd = 0;
    CHECK(adm_db_open_sealed(sh, db_name, 1, scfg, &db, &sw, &sd) == ADM_OK && db != NULL && sw == 1,
          "seal-cap: initial writable open");

    char *buf = (char *)malloc(row_payload_bytes + 1u);
    CHECK(buf != NULL, "seal-cap: alloc row payload");
    if (buf != NULL && db != NULL) {
        for (size_t i = 0u; i < row_payload_bytes; i++) {
            buf[i] = (char)('A' + (i % 26u));
        }
        buf[row_payload_bytes] = '\0';

        /* Fill right up to the eng-stage-write / eng-ckpt-start admission ceiling (status 111). */
        int64_t written = 0;
        uint32_t stop_st = 0u;
        for (int64_t pk = 1; pk <= 400; pk++) {
            buf[0] = (char)('A' + (pk % 26));
            buf[row_payload_bytes - 1u] = (char)('a' + (pk % 26));
            uint32_t ast = seal_write_row_status_c(db, pk, buf, pk * 7, 0, resp, ADM_ADMR_MAX_BYTES);
            if (ast != 0u) {
                stop_st = ast;
                break;
            }
            written = pk;
            if ((pk % 10) == 0) {
                uint64_t fl = 0u;
                CHECK(adm_db_flush(db, &fl) == ADM_OK, "seal-cap: periodic flush");
            }
        }
        uint64_t fl = 0u;
        CHECK(adm_db_flush(db, &fl) == ADM_OK, "seal-cap: final flush before checkpoint");
        CHECK(written >= 4 && stop_st == 111u,
              "seal-cap: filled sealed DB right to EngAdmitCapacityExceeded (111) ceiling");
        CHECK((uint64_t)written * (uint64_t)row_payload_bytes > UINT64_C(1048576),
              "seal-cap: checkpoint segment exceeds 1 MiB OP-LOAD-CHUNK threshold");
        CHECK(adm_db_maintain_checkpoint(db, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
              "seal-cap: checkpoint at admission ceiling succeeds");
        CHECK(adm_db_close(db) == ADM_OK, "seal-cap: close after ceiling checkpoint");
        db = NULL;

        /* 1. True READ-ONLY reopen (override_class = NONE, require_writable = 0): MUST succeed without -11! */
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
        int32_t ro_st = adm_db_open_sealed(sh, db_name, 0, scfg, &db, &sw, &sd);
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;
        CHECK(ro_st == ADM_OK && db != NULL && sw == 0 && sd == 1,
              "seal-cap: read-only reopen at ceiling succeeds cleanly");
        if (db != NULL) {
            int64_t checks[3] = {1, (written / 2 > 0) ? (written / 2) : 1, written};
            for (int ci = 0; ci < 3; ci++) {
                int64_t pk = checks[ci];
                buf[0] = (char)('A' + (pk % 26));
                buf[row_payload_bytes - 1u] = (char)('a' + (pk % 26));
                CHECK(seal_get_row_c(db, pk, buf, pk * 7, resp, ADM_ADMR_MAX_BYTES),
                      "seal-cap: read-only row integrity matches");
            }
            CHECK(adm_db_close(db) == ADM_OK, "seal-cap: close after RO reopen");
            db = NULL;
        }

        /* 2. READ-WRITE reopen (require_writable = 1): MUST succeed, verify integrity, update + re-checkpoint! */
        CHECK(adm_db_open_sealed(sh, db_name, 1, scfg, &db, &sw, &sd) == ADM_OK && db != NULL && sw == 1 && sd == 0,
              "seal-cap: read-write reopen at ceiling succeeds cleanly");
        if (db != NULL) {
            buf[0] = (char)('A' + (written % 26));
            buf[row_payload_bytes - 1u] = (char)('a' + (written % 26));
            CHECK(seal_get_row_c(db, written, buf, written * 7, resp, ADM_ADMR_MAX_BYTES),
                  "seal-cap: read-write last row integrity matches");
            /* Delete row 1 (reclaiming res-ckpt headroom), then write updated row 1 into post-ckpt WAL! */
            CHECK(seal_delete_row_status_c(db, 1, 1, resp, ADM_ADMR_MAX_BYTES) == 0u,
                  "seal-cap: post-reopen delete at ceiling succeeds");
            CHECK(seal_write_row_status_c(db, 1, "post-reopen-updated-row-1", 999, 1, resp, ADM_ADMR_MAX_BYTES) == 0u,
                  "seal-cap: post-reopen WAL write succeeds");
            CHECK(adm_db_close(db) == ADM_OK, "seal-cap: close with post-ckpt WAL");
            db = NULL;

            /* 3. Reopen again with BOTH ceiling sealed segment AND post-checkpoint WAL replay! */
            CHECK(adm_db_open_sealed(sh, db_name, 1, scfg, &db, &sw, &sd) == ADM_OK && db != NULL && sw == 1,
                  "seal-cap: reopen with ceiling segment + post-ckpt WAL succeeds");
            if (db != NULL) {
                CHECK(seal_get_row_c(db, 1, "post-reopen-updated-row-1", 999, resp, ADM_ADMR_MAX_BYTES),
                      "seal-cap: WAL-replayed row 1 integrity matches");
                buf[0] = (char)('A' + (written % 26));
                buf[row_payload_bytes - 1u] = (char)('a' + (written % 26));
                CHECK(seal_get_row_c(db, written, buf, written * 7, resp, ADM_ADMR_MAX_BYTES),
                      "seal-cap: checkpointed last row intact alongside WAL");
                CHECK(adm_db_close(db) == ADM_OK, "seal-cap: final close");
                db = NULL;
            }
        }
    }
    free(buf);
    CHECK(adm_db_destroy(sh, db_name) == ADM_OK, "seal-cap: destroy");
    buf_free(&cbody);
    buf_free(&cmsg);
}

/* Regression: overwrite/delete-heavy WAL workloads exceeding heap_budget MUST reopen cleanly
 * (RO & RW) across sealed and unsealed (mmap_override=2) modes in both NORMAL and FULL durability! */
static void run_overwrite_wal_reopen_case(AdmShell *sh, const AdmSealKeyConfig *scfg, const char *db_name,
                                          uint64_t heap_budget, size_t row_bytes, int32_t dur_mode,
                                          int overwrite_ops, bool use_seal, uint8_t *resp) {
    uint8_t salt_w[8] = {71, 72, 73, 74, 75, 76, 77, 78};
    Buf cbody, cmsg;
    buf_init(&cbody, 1024u);
    buf_init(&cmsg, 2048u);
    mv_list(&cbody, 9u);
    mv_list(&cbody, 1u);
      mv_list(&cbody, 7u);
      mv_int(&cbody, 1); mv_str(&cbody, "ovitems"); mv_int(&cbody, 1); mv_str(&cbody, "id");
      mv_int(&cbody, 0); mv_int(&cbody, 0);
      mv_list(&cbody, 3u);
        mv_list(&cbody, 9u);
        mv_int(&cbody, 1); mv_str(&cbody, "id"); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_bool(&cbody, false); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
        mv_list(&cbody, 9u);
        mv_int(&cbody, 2); mv_str(&cbody, "payload"); mv_int(&cbody, 3);
        mv_bool(&cbody, false); mv_bool(&cbody, true); mv_int(&cbody, 262144);
        mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
        mv_list(&cbody, 9u);
        mv_int(&cbody, 3); mv_str(&cbody, "rank"); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_bool(&cbody, false); mv_int(&cbody, 0);
        mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
    mv_int(&cbody, 1);
    mv_int(&cbody, dur_mode);
    mv_int(&cbody, ADM_DUR_CLASS_POWER);
    mv_int(&cbody, (int64_t)heap_budget);
    mv_int(&cbody, 0);
    mv_int(&cbody, 1);
    mv_bytes(&cbody, salt_w, sizeof(salt_w));
    mv_int(&cbody, 1);
    finish_admq(&cmsg, 1u, &cbody);

    size_t rlen = 0u;
    int32_t cst = use_seal
        ? adm_db_create_sealed(sh, db_name, dur_mode, heap_budget, scfg, cmsg.data, cmsg.len,
                               resp, ADM_ADMR_MAX_BYTES, &rlen)
        : adm_db_create(sh, db_name, dur_mode, heap_budget, cmsg.data, cmsg.len,
                        resp, ADM_ADMR_MAX_BYTES, &rlen);
    CHECK(cst == ADM_OK, "ov-wal: create DB");

    AdmOpenOpts opts;
    memset(&opts, 0, sizeof(opts));
    opts.require_writable = 1;
    opts.mmap_override = use_seal ? 0 : 2;
    AdmDbHandle *db = NULL;
    int32_t sw = 0, sd = 0;
    int32_t ost = use_seal
        ? adm_db_open_sealed(sh, db_name, 1, scfg, &db, &sw, &sd)
        : adm_db_open_with_opts(sh, db_name, &opts, &db, &sw, &sd);
    CHECK(ost == ADM_OK && db != NULL && sw == 1, "ov-wal: initial open");

    char *buf = (char *)malloc(row_bytes + 1u);
    CHECK(buf != NULL, "ov-wal: alloc row payload");
    int64_t nrows = (int64_t)((heap_budget * 30u / 100u) / (uint64_t)(row_bytes + 256u));
    if (nrows < 3) nrows = 3;
    int64_t *last_ver = (int64_t *)calloc((size_t)(nrows + 1), sizeof(int64_t));
    CHECK(last_ver != NULL, "ov-wal: alloc version table");
    if (buf != NULL && last_ver != NULL && db != NULL) {
        for (size_t i = 0u; i < row_bytes; i++) buf[i] = (char)('A' + (i % 26u));
        buf[row_bytes] = '\0';
        for (int64_t pk = 1; pk <= nrows; pk++) {
            buf[0] = (char)('A' + (pk % 26));
            buf[row_bytes - 1u] = (char)('a' + (pk % 26));
            CHECK(seal_write_row_status_c(db, pk, buf, pk, (dur_mode == ADM_DUR_MODE_FULL) ? 1 : 0,
                                          resp, ADM_ADMR_MAX_BYTES) == 0u,
                  "ov-wal: initial 30% fill row");
            last_ver[pk] = pk;
        }
        uint64_t fl = 0u;
        CHECK(adm_db_flush(db, &fl) == ADM_OK, "ov-wal: flush before checkpoint");
        CHECK(adm_db_maintain_checkpoint(db, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
              "ov-wal: checkpoint at 30% fill");
        /* Overwrite + delete churn pushing listed WAL well past 2x heap_budget (with log rotations!). */
        for (int step = 1; step <= overwrite_ops; step++) {
            int64_t pk = (int64_t)((step % (int)nrows) + 1);
            int64_t ver = 1000 + step;
            buf[0] = (char)('A' + (ver % 26));
            buf[row_bytes - 1u] = (char)('a' + ((ver / 26) % 26));
            uint32_t wst = seal_write_row_op_c(db, 2, pk, buf, ver, (dur_mode == ADM_DUR_MODE_FULL) ? 1 : 0,
                                               resp, ADM_ADMR_MAX_BYTES);
            CHECK(wst == 0u, "ov-wal: overwrite admitted cleanly");
            last_ver[pk] = ver;
            if (dur_mode == ADM_DUR_MODE_NORMAL && (step % 2) == 0) {
                CHECK(adm_db_flush(db, &fl) == ADM_OK, "ov-wal: periodic flush");
            }
        }
        CHECK(adm_db_flush(db, &fl) == ADM_OK, "ov-wal: final flush");
        CHECK(adm_db_close(db) == ADM_OK, "ov-wal: clean close");
        db = NULL;

        /* 1. True READ-ONLY reopen MUST succeed (0 -11 bricks) & match every sampled row! */
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
        opts.require_writable = 0;
        int32_t ro_st = use_seal
            ? adm_db_open_sealed(sh, db_name, 0, scfg, &db, &sw, &sd)
            : adm_db_open_with_opts(sh, db_name, &opts, &db, &sw, &sd);
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;
        CHECK(ro_st == ADM_OK && db != NULL && sw == 0, "ov-wal: RO reopen succeeds without -11 brick");
        if (db != NULL) {
            int64_t probes[3] = {1, (nrows / 2 > 0) ? (nrows / 2) : 1, nrows};
            for (int pi = 0; pi < 3; pi++) {
                int64_t pk = probes[pi];
                int64_t ver = last_ver[pk];
                buf[0] = (char)('A' + (ver % 26));
                buf[row_bytes - 1u] = (char)('a' + ((ver / 26) % 26));
                CHECK(seal_get_row_c(db, pk, buf, ver, resp, ADM_ADMR_MAX_BYTES),
                      "ov-wal: RO row matches latest overwritten version");
            }
            CHECK(adm_db_close(db) == ADM_OK, "ov-wal: close after RO reopen");
            db = NULL;
        }

        /* 2. READ-WRITE reopen MUST succeed (0 -11 bricks) & match latest version! */
        opts.require_writable = 1;
        int32_t rw_st = use_seal
            ? adm_db_open_sealed(sh, db_name, 1, scfg, &db, &sw, &sd)
            : adm_db_open_with_opts(sh, db_name, &opts, &db, &sw, &sd);
        CHECK(rw_st == ADM_OK && db != NULL && sw == 1, "ov-wal: RW reopen succeeds without -11 brick");
        if (db != NULL) {
            int64_t ver = last_ver[nrows];
            buf[0] = (char)('A' + (ver % 26));
            buf[row_bytes - 1u] = (char)('a' + ((ver / 26) % 26));
            CHECK(seal_get_row_c(db, nrows, buf, ver, resp, ADM_ADMR_MAX_BYTES),
                  "ov-wal: RW row matches latest overwritten version");
            CHECK(adm_db_close(db) == ADM_OK, "ov-wal: final close");
            db = NULL;
        }
    }
    free(last_ver);
    free(buf);
    CHECK(adm_db_destroy(sh, db_name) == ADM_OK, "ov-wal: destroy");
    buf_free(&cbody);
    buf_free(&cmsg);
}

static bool seal_write_row_c(AdmDbHandle *db, int64_t pk, const char *title, int64_t rank,
                             uint8_t *resp, size_t rcap) {
    Buf body, req;
    buf_init(&body, 256u);
    buf_init(&req, 320u);
    mv_list(&body, 3u);
    mv_list(&body, 1u);
      mv_list(&body, 3u);
      mv_int(&body, 1); /* insert */
      mv_int(&body, 1); /* tid */
      mv_list(&body, 2u);
        mv_int(&body, pk);
        mv_list(&body, 3u);
          mv_int(&body, pk);
          mv_str(&body, title);
          mv_int(&body, rank);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    mv_int(&body, 1000 + pk);
    finish_admq(&req, 16u, &body);
    buf_free(&body);
    size_t rlen = 0u;
    int32_t st = adm_db_write_raw(db, req.data, req.len, 1, resp, rcap, &rlen);
    buf_free(&req);
    uint32_t ast = 999u;
    MvCur cur;
    return st == ADM_OK && admr_header_ok(resp, rlen, &ast, &cur) && ast == 0u;
}

static bool seal_get_row_c(AdmDbHandle *db, int64_t pk, const char *expect_title, int64_t expect_rank,
                           uint8_t *resp, size_t rcap) {
    Buf body;
    buf_init(&body, 64u);
    mv_list(&body, 2u);
    mv_int(&body, 1);
    mv_int(&body, pk);
    size_t rlen = 0u;
    MvCur cur;
    bool ok = exec_ok(db, 18u, &body, resp, rcap, &rlen, &cur);
    buf_free(&body);
    if (!ok) return false;
    uint32_t cnt = 0u, rcnt = 0u, vcnt = 0u;
    bool found = false;
    int64_t got_pk = 0, got_id = 0, got_rank = 0;
    const uint8_t *tp = NULL;
    size_t tn = 0u;
    if (!mv_rd_list(&cur, &cnt) || cnt != 2u || !mv_rd_bool(&cur, &found) || !found) return false;
    if (!mv_rd_list(&cur, &rcnt) || rcnt != 2u || !mv_rd_int(&cur, &got_pk) || got_pk != pk) return false;
    if (!mv_rd_list(&cur, &vcnt) || vcnt != 3u || !mv_rd_int(&cur, &got_id) || got_id != pk) return false;
    if (!mv_rd_bytes_or_str(&cur, 5u, &tp, &tn) || tn != strlen(expect_title) ||
        memcmp(tp, expect_title, tn) != 0) return false;
    if (!mv_rd_int(&cur, &got_rank) || got_rank != expect_rank) return false;
    return true;
}

/* Compute an order-independent fingerprint over all files under dir_path (path + size + CRC32C). */
static uint64_t hash_dir_tree_rec(const char *dir_path, const char *rel_prefix) {
    DIR *dp = opendir(dir_path);
    if (dp == NULL) return 0u;
    uint64_t acc = 0u;
    struct dirent *de = NULL;
    while ((de = readdir(dp)) != NULL) {
        if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
        char full[1024], rel[1024];
        snprintf(full, sizeof(full), "%s/%s", dir_path, de->d_name);
        snprintf(rel, sizeof(rel), "%s/%s", rel_prefix, de->d_name);
        struct stat st;
        if (stat(full, &st) != 0) continue;
        if (S_ISDIR(st.st_mode)) {
            uint64_t sub = hash_dir_tree_rec(full, rel);
            acc += (sub ^ (uint64_t)adm_crc32c((const uint8_t *)rel, strlen(rel)));
        } else if (S_ISREG(st.st_mode)) {
            uint32_t fcrc = 0u;
            FILE *fp = fopen(full, "rb");
            if (fp != NULL) {
                uint8_t *buf = (uint8_t *)malloc((size_t)(st.st_size > 0 ? st.st_size : 1));
                if (buf != NULL) {
                    size_t nr = fread(buf, 1u, (size_t)st.st_size, fp);
                    fcrc = adm_crc32c(buf, nr);
                    free(buf);
                }
                fclose(fp);
            }
            uint32_t pcrc = adm_crc32c((const uint8_t *)rel, strlen(rel));
            uint64_t entry = (((uint64_t)pcrc << 32) | (uint64_t)fcrc) ^ ((uint64_t)st.st_size * 0x9E3779B97F4A7C15ULL);
            acc += entry;
        }
    }
    closedir(dp);
    return acc;
}

static void build_create_sync_table_c(Buf *msg, const char *tbl_name, int64_t replica_id, const uint8_t salt[8]) {
    Buf body;
    buf_init(&body, 2048u);
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1);
      mv_str(&body, tbl_name);
      mv_int(&body, 1);
      mv_str(&body, "id");
      mv_int(&body, 1); /* sync_granularity = cell */
      mv_int(&body, 0); /* extra_local_structs = 0 */
      mv_list(&body, 3u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "title"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 256);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 3); mv_str(&body, "rank"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_FULL);
    mv_int(&body, ADM_DUR_CLASS_POWER);
    mv_int(&body, INT64_C(8) * 1024 * 1024);
    mv_int(&body, replica_id);
    mv_int(&body, 1);
    mv_bytes(&body, salt, 8u);
    mv_int(&body, 1);
    finish_admq(msg, 1u, &body);
    buf_free(&body);
}

typedef struct SealXThreadCtx {
    AdmDbHandle *db;
    bool ok;
} SealXThreadCtx;

static void *seal_xthread_worker(void *arg) {
    SealXThreadCtx *ctx = (SealXThreadCtx *)arg;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    if (resp == NULL) {
        ctx->ok = false;
        return NULL;
    }
    bool ok = seal_write_row_c(ctx->db, 5, "xthread-row-5", 50, resp, ADM_ADMR_MAX_BYTES);
    if (ok) {
        ok = seal_get_row_c(ctx->db, 5, "xthread-row-5", 50, resp, ADM_ADMR_MAX_BYTES);
    }
    if (ok) {
        uint8_t admc[68], env[256], pt[128];
        size_t env_n = 0u, pt_n = 0u;
        build_dummy_admc_c(admc, 1u, 42u);
        ok = (adm_db_sync_seal(ctx->db, ADM_ADME_SYNC_DIR_REQ, admc, sizeof(admc),
                               env, sizeof(env), &env_n) == ADM_OK) &&
             (adm_db_sync_open(ctx->db, ADM_ADME_SYNC_DIR_REQ, env, env_n,
                               pt, sizeof(pt), &pt_n) == ADM_OK) &&
             pt_n == sizeof(admc) && memcmp(pt, admc, sizeof(admc)) == 0;
    }
    if (ok) {
        ok = (adm_db_close(ctx->db) == ADM_OK);
    }
    free(resp);
    ctx->ok = ok;
    return NULL;
}

static void run_sealed_e2e_tests(AdmShell *sh, const char *root_dir) {
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    CHECK(resp != NULL, "seal: alloc resp");

    uint8_t db_id[32], dek_ar[32], dek_sy[32], wrong_ar[32];
    for (size_t i = 0u; i < 32u; i++) {
        db_id[i] = (uint8_t)(0x11u + i);
        dek_ar[i] = (uint8_t)(0x41u + i);
        dek_sy[i] = (uint8_t)(0x81u + i);
        wrong_ar[i] = (uint8_t)(0xC1u + i);
    }

    AdmSealKeyConfig scfg;
    memset(&scfg, 0, sizeof(scfg));
    scfg.db_id = db_id;
    scfg.db_id_len = sizeof(db_id);
    scfg.dek_atrest = dek_ar;
    scfg.dek_atrest_len = sizeof(dek_ar);
    scfg.group_id = 42u;
    scfg.dek_sync = dek_sy;
    scfg.dek_sync_len = sizeof(dek_sy);

    /* 1. Reject all-zero key fail-closed on create. */
    uint8_t zero_key[32];
    memset(zero_key, 0, sizeof(zero_key));
    AdmSealKeyConfig zcfg = scfg;
    zcfg.dek_atrest = zero_key;
    Buf cre;
    buf_init(&cre, 2048u);
    uint8_t salt8[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    build_create_3col_table(&cre, "sealed_items", salt8);
    size_t rlen = 0u;
    CHECK(adm_db_create_sealed(sh, "seal_zero_db", ADM_DUR_MODE_FULL, 0u, &zcfg,
                               cre.data, cre.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_ERR_WRONG_KEY,
          "seal: all-zero DEK rejected fail-closed");

    /* 2. Create sealed DB -> open -> write -> flush -> checkpoint -> write -> sync -> close. */
    CHECK(adm_db_create_sealed(sh, "sealed_c_db", ADM_DUR_MODE_FULL, 0u, &scfg,
                               cre.data, cre.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
          "seal: adm_db_create_sealed ok");

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    uint64_t mgen = 0u;
    CHECK(adm_db_open_sealed(sh, "sealed_c_db", 1, &scfg, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
          "seal: adm_db_open_sealed ok");
    CHECK(adm_db_manifest_generation(db, &mgen) == ADM_OK && mgen >= 2u,
          "seal: adm_db_manifest_generation >= 2 after writable open");
    CHECK(seal_write_row_c(db, 1, "sealed-row-1", 10, resp, ADM_ADMR_MAX_BYTES), "seal: write row 1");
    CHECK(seal_write_row_c(db, 2, "sealed-row-2", 20, resp, ADM_ADMR_MAX_BYTES), "seal: write row 2");
    CHECK(do_checkpoint(db, 1, resp, ADM_ADMR_MAX_BYTES), "seal: maintain_checkpoint ok");
    uint64_t mgen_ckpt = 0u;
    CHECK(adm_db_manifest_generation(db, &mgen_ckpt) == ADM_OK && mgen_ckpt > mgen,
          "seal: manifest_generation advances after checkpoint");
    CHECK(seal_write_row_c(db, 3, "post-ckpt-3", 30, resp, ADM_ADMR_MAX_BYTES), "seal: write row 3 post-ckpt");

    /* 3. Sealed ADMC sync envelope round-trip + tamper & wrong-direction rejection. */
    uint8_t req_admc[68], resp_admc[68];
    build_dummy_admc_c(req_admc, 1u, 42u);
    build_dummy_admc_c(resp_admc, 2u, 42u);
    uint8_t env_req[256], env_resp[256], out_pt[256];
    size_t env_req_n = 0u, env_resp_n = 0u, out_pt_n = 0u;
    CHECK(adm_db_sync_seal(db, ADM_ADME_SYNC_DIR_REQ, req_admc, sizeof(req_admc),
                           env_req, sizeof(env_req), &env_req_n) == ADM_OK && env_req_n == 68u + 64u,
          "seal: adm_db_sync_seal Req ok");
    CHECK(adm_db_sync_seal(db, ADM_ADME_SYNC_DIR_RESP, resp_admc, sizeof(resp_admc),
                           env_resp, sizeof(env_resp), &env_resp_n) == ADM_OK && env_resp_n == 68u + 64u,
          "seal: adm_db_sync_seal Resp ok");
    CHECK(adm_db_sync_open(db, ADM_ADME_SYNC_DIR_REQ, env_req, env_req_n,
                           out_pt, sizeof(out_pt), &out_pt_n) == ADM_OK &&
          out_pt_n == sizeof(req_admc) && memcmp(out_pt, req_admc, sizeof(req_admc)) == 0,
          "seal: adm_db_sync_open Req round-trip bit-exact");
    CHECK(adm_db_sync_open(db, ADM_ADME_SYNC_DIR_RESP, env_resp, env_resp_n,
                           out_pt, sizeof(out_pt), &out_pt_n) == ADM_OK &&
          out_pt_n == sizeof(resp_admc) && memcmp(out_pt, resp_admc, sizeof(resp_admc)) == 0,
          "seal: adm_db_sync_open Resp round-trip bit-exact");
    CHECK(adm_db_sync_open(db, ADM_ADME_SYNC_DIR_RESP, env_req, env_req_n,
                           out_pt, sizeof(out_pt), &out_pt_n) != ADM_OK,
          "seal: wrong sync direction rejected fail-closed");
    env_req[env_req_n - 1u] ^= 0xFFu;
    CHECK(adm_db_sync_open(db, ADM_ADME_SYNC_DIR_REQ, env_req, env_req_n,
                           out_pt, sizeof(out_pt), &out_pt_n) == ADM_ERR_AUTH_FAILED,
          "seal: tampered sync ciphertext rejected with ADM_ERR_AUTH_FAILED");

    /* 3b. Sealed-handle vector guards (Opus M4): COPY_ON_MUTABLE rejected BEFORE vec_staging/ creation,
     *     adm_db_vec_export_file rejected unconditionally, INPLACE_IMMUTABLE permitted without creating vec_staging/. */
    if (adm_db_profile_level(sh) >= 3) {
        char s_enc[256], s_ndir[512], s_eddir[800], s_stg[900];
        CHECK(adm_encode_name("sealed_c_db", s_enc, sizeof(s_enc)) == ADM_OK, "seal-vec: encode name");
        snprintf(s_ndir, sizeof(s_ndir), "%s/%s", root_dir, s_enc);
        CHECK(find_single_ed_dir(s_ndir, s_eddir, sizeof(s_eddir)), "seal-vec: find edition dir");
        snprintf(s_stg, sizeof(s_stg), "%s/vec_staging", s_eddir);

        /* Write a canonical empty 92-byte ADMH v1 file outside root_dir. */
        char ext_admh[512], ext_out[512];
        snprintf(ext_admh, sizeof(ext_admh), "/tmp/adm_seal_vec_%lu.admh", (unsigned long)getpid());
        snprintf(ext_out, sizeof(ext_out), "/tmp/adm_seal_vec_out_%lu.admh", (unsigned long)getpid());
        uint8_t emp92[92];
        memset(emp92, 0, sizeof(emp92));
        memcpy(emp92, "ADMH", 4u);
        adm_put_le32(emp92 + 4u, 1u);
        adm_put_le32(emp92 + 8u, 1u);
        adm_put_le32(emp92 + 12u, 1u);
        adm_put_le32(emp92 + 16u, 4u);
        adm_put_le32(emp92 + 24u, 16u);
        adm_put_le32(emp92 + 28u, 100u);
        adm_put_le32(emp92 + 32u, 0xFFFFFFFFu);
        adm_put_le32(emp92 + 36u, 0xFFFFFFFFu);
        adm_put_le32(emp92 + 48u, 80u);
        adm_put_le32(emp92 + 52u, 80u);
        adm_put_le32(emp92 + 56u, 88u);
        adm_put_le32(emp92 + 60u, 88u);
        adm_put_le32(emp92 + 88u, adm_crc32c(emp92, 88u));
        FILE *sfp = fopen(ext_admh, "wb");
        CHECK(sfp != NULL && fwrite(emp92, 1u, sizeof(emp92), sfp) == sizeof(emp92) && fclose(sfp) == 0,
              "seal-vec: write canonical empty ADMH v1 fixture");

        struct stat st_s;
        CHECK(stat(s_stg, &st_s) != 0 && errno == ENOENT, "seal-vec: vec_staging absent before test");
        int64_t slc = -1, ssc = -1;
        CHECK(adm_db_vec_reopen_file(db, 50, 1, ext_admh, 4194304u, ADM_VEC_IMPORT_COPY_ON_MUTABLE,
                                     &slc, &ssc) == ADM_ERR_BAD_ARG,
              "seal-vec: COPY_ON_MUTABLE rejected on sealed handle with ADM_ERR_BAD_ARG");
        CHECK(stat(s_stg, &st_s) != 0 && errno == ENOENT,
              "seal-vec: vec_staging/ NOT created when COPY_ON_MUTABLE rejected on sealed handle");
        CHECK(adm_db_vec_export_file(db, 50, ext_out) == ADM_ERR_BAD_ARG,
              "seal-vec: adm_db_vec_export_file rejected unconditionally on sealed handle");
        CHECK(stat(ext_out, &st_s) != 0 && errno == ENOENT,
              "seal-vec: rejected export created no plaintext file");
        CHECK(adm_db_vec_reopen_file(db, 50, 1, ext_admh, 4194304u, ADM_VEC_IMPORT_INPLACE_IMMUTABLE,
                                     &slc, &ssc) == ADM_OK && slc == 0 && ssc == 0,
              "seal-vec: INPLACE_IMMUTABLE succeeds on sealed handle");
        CHECK(stat(s_stg, &st_s) != 0 && errno == ENOENT,
              "seal-vec: INPLACE_IMMUTABLE created no vec_staging/ dir");
        CHECK(adm_db_vec_drop(db, 50) == ADM_OK, "seal-vec: drop on sealed handle ok");
        (void)unlink(ext_admh);
        (void)unlink(ext_out);
    }

    CHECK(adm_db_close(db) == ADM_OK, "seal: close db1");
    db = NULL;

    /* 4. Snapshot storage directory hash BEFORE rejected opens to prove byte-for-byte zero mutation! */
    uint64_t hash_before = hash_dir_tree_rec(root_dir, "");

    /* Unsealed open of sealed DB MUST fail closed with ADM_ERR_UNSUPPORTED_PROFILE. */
    CHECK(adm_db_open(sh, "sealed_c_db", 1, &db, &w, &d) == ADM_ERR_UNSUPPORTED_PROFILE && db == NULL,
          "seal: unsealed open of sealed DB fails closed");

    /* 5. Wrong-key open MUST fail closed with ADM_ERR_AUTH_FAILED without mutating state. */
    AdmSealKeyConfig wcfg = scfg;
    wcfg.dek_atrest = wrong_ar;
    int32_t wrc = adm_db_open_sealed(sh, "sealed_c_db", 1, &wcfg, &db, &w, &d);
    CHECK((wrc == ADM_ERR_AUTH_FAILED || wrc == ADM_ERR_WRONG_KEY) && db == NULL,
          "seal: wrong-key open fails closed");

    /* min_generation rollback floor above current generation MUST fail closed. */
    AdmSealKeyConfig rbcfg = scfg;
    rbcfg.min_generation = mgen_ckpt + 10u;
    CHECK(adm_db_open_sealed(sh, "sealed_c_db", 1, &rbcfg, &db, &w, &d) == ADM_ERR_AUTH_FAILED && db == NULL,
          "seal: min_generation rollback floor rejects stale manifest");

    /* Out-of-range min_generation (UINT64_MAX) MUST fail closed with ADM_ERR_BAD_ARG. */
    AdmSealKeyConfig oobcfg = scfg;
    oobcfg.min_generation = UINT64_MAX;
    CHECK(adm_db_open_sealed(sh, "sealed_c_db", 1, &oobcfg, &db, &w, &d) == ADM_ERR_BAD_ARG && db == NULL,
          "seal: UINT64_MAX min_generation rejected with ADM_ERR_BAD_ARG");

    uint64_t hash_after = hash_dir_tree_rec(root_dir, "");
    CHECK(hash_after == hash_before, "seal: rejected opens mutated ZERO bytes on disk");

    /* 6. Reopen with correct key and min_generation == mgen_ckpt; verify exact row parity. */
    AdmSealKeyConfig okmincfg = scfg;
    okmincfg.min_generation = mgen_ckpt;
    CHECK(adm_db_open_sealed(sh, "sealed_c_db", 1, &okmincfg, &db, &w, &d) == ADM_OK && db != NULL,
          "seal: reopen with correct key and valid min_generation ok");
    CHECK(seal_get_row_c(db, 1, "sealed-row-1", 10, resp, ADM_ADMR_MAX_BYTES), "seal: row 1 parity");
    CHECK(seal_get_row_c(db, 2, "sealed-row-2", 20, resp, ADM_ADMR_MAX_BYTES), "seal: row 2 parity");
    CHECK(seal_get_row_c(db, 3, "post-ckpt-3", 30, resp, ADM_ADMR_MAX_BYTES), "seal: row 3 parity");

    /* 7. Sealed crash-recovery: write row 4, append torn tail bytes to active log, reopen -> row 4 survives! */
    CHECK(seal_write_row_c(db, 4, "before-crash-4", 40, resp, ADM_ADMR_MAX_BYTES), "seal: write row 4");
    uint8_t torn_tail[6] = {0xDE, 0xAD, 0xBE, 0xEF, 0x01, 0x02};
    AdmStoreHandle *sth = adm_db_store_handle(db);
    CHECK(adm_store_handle_append_log(sth, 3u, 999u, torn_tail, sizeof(torn_tail)) == ADM_OK,
          "seal: append torn tail to active log");
    CHECK(adm_db_close(db) == ADM_OK, "seal: close db2 after torn tail");
    db = NULL;

    CHECK(adm_db_open_sealed(sh, "sealed_c_db", 1, &scfg, &db, &w, &d) == ADM_OK && db != NULL,
          "seal: crash-recovery reopen ignores torn tail and recovers valid frames");
    CHECK(seal_get_row_c(db, 1, "sealed-row-1", 10, resp, ADM_ADMR_MAX_BYTES), "seal: post-crash row 1");
    CHECK(seal_get_row_c(db, 3, "post-ckpt-3", 30, resp, ADM_ADMR_MAX_BYTES), "seal: post-crash row 3");
    CHECK(seal_get_row_c(db, 4, "before-crash-4", 40, resp, ADM_ADMR_MAX_BYTES), "seal: post-crash row 4");

    /* 8. Cross-thread native test: opened on Thread A, write + sync_seal/open + close on Thread B! */
    SealXThreadCtx xt;
    xt.db = db;
    xt.ok = false;
    pthread_t th;
    CHECK(pthread_create(&th, NULL, seal_xthread_worker, &xt) == 0, "seal: spawn cross-thread worker");
    CHECK(pthread_join(th, NULL) == 0 && xt.ok, "seal: cross-thread write/sync/close succeeded");
    db = NULL;

    CHECK(adm_db_open_sealed(sh, "sealed_c_db", 1, &scfg, &db, &w, &d) == ADM_OK && db != NULL,
          "seal: reopen after cross-thread close ok");
    CHECK(seal_get_row_c(db, 5, "xthread-row-5", 50, resp, ADM_ADMR_MAX_BYTES), "seal: row 5 survived cross-thread");
    CHECK(adm_db_close(db) == ADM_OK, "seal: close db4");
    db = NULL;

    CHECK(adm_db_destroy(sh, "sealed_c_db") == ADM_OK, "seal: destroy sealed_c_db");

    /* 9. openSealed against an unsealed plaintext DB MUST fail closed! */
    CHECK(adm_db_create(sh, "plain_c_db", ADM_DUR_MODE_FULL, 0u,
                        cre.data, cre.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
          "seal: create plaintext DB ok");
    buf_free(&cre);
    int32_t ps_rc = adm_db_open_sealed(sh, "plain_c_db", 1, &scfg, &db, &w, &d);
    CHECK(ps_rc != ADM_OK && db == NULL, "seal: adm_db_open_sealed on plaintext DB fails closed");
    CHECK(adm_db_destroy(sh, "plain_c_db") == ADM_OK, "seal: destroy plain_c_db");

    /* 10. Real two-replica bidirectional sealed sync (sync_pass_sealed + sync_step_sealed) + plaintext downgrade refusal! */
    uint8_t db_id_a[32], db_id_b[32], dek_ar_a[32], dek_ar_b[32], shared_sy[32];
    for (size_t i = 0u; i < 32u; i++) {
        db_id_a[i] = (uint8_t)(0x21u + i);
        db_id_b[i] = (uint8_t)(0x31u + i);
        dek_ar_a[i] = (uint8_t)(0x51u + i);
        dek_ar_b[i] = (uint8_t)(0x61u + i);
        shared_sy[i] = (uint8_t)(0x91u + i);
    }
    AdmSealKeyConfig scfg_a, scfg_b;
    memset(&scfg_a, 0, sizeof(scfg_a));
    memset(&scfg_b, 0, sizeof(scfg_b));
    scfg_a.db_id = db_id_a; scfg_a.db_id_len = 32u;
    scfg_a.dek_atrest = dek_ar_a; scfg_a.dek_atrest_len = 32u;
    scfg_a.group_id = 777u; scfg_a.dek_sync = shared_sy; scfg_a.dek_sync_len = 32u;
    scfg_b.db_id = db_id_b; scfg_b.db_id_len = 32u;
    scfg_b.dek_atrest = dek_ar_b; scfg_b.dek_atrest_len = 32u;
    scfg_b.group_id = 777u; scfg_b.dek_sync = shared_sy; scfg_b.dek_sync_len = 32u;

    Buf cre_a, cre_b;
    buf_init(&cre_a, 2048u);
    buf_init(&cre_b, 2048u);
    build_create_sync_table_c(&cre_a, "tasks", 101, salt8);
    build_create_sync_table_c(&cre_b, "tasks", 202, salt8);
    CHECK(adm_db_create_sealed(sh, "sealed_sync_a", ADM_DUR_MODE_FULL, 0u, &scfg_a,
                               cre_a.data, cre_a.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
          "seal-sync: create replica A ok");
    CHECK(adm_db_create_sealed(sh, "sealed_sync_b", ADM_DUR_MODE_FULL, 0u, &scfg_b,
                               cre_b.data, cre_b.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
          "seal-sync: create replica B ok");
    buf_free(&cre_a);
    buf_free(&cre_b);

    AdmDbHandle *dbA = NULL, *dbB = NULL;
    CHECK(adm_db_open_sealed(sh, "sealed_sync_a", 1, &scfg_a, &dbA, &w, &d) == ADM_OK && dbA != NULL,
          "seal-sync: open replica A ok");
    CHECK(adm_db_open_sealed(sh, "sealed_sync_b", 1, &scfg_b, &dbB, &w, &d) == ADM_OK && dbB != NULL,
          "seal-sync: open replica B ok");

    /* Bind sync group 777 on A (OP-SYNC-CREATE-GROUP=48) and B (OP-SYNC-JOIN=49). */
    Buf sg_body, sg_req;
    buf_init(&sg_body, 64u); buf_init(&sg_req, 128u);
    mv_list(&sg_body, 2u); mv_int(&sg_body, 777); mv_int(&sg_body, INT64_C(64) * 1024 * 1024);
    finish_admq(&sg_req, 48u, &sg_body);
    CHECK(adm_db_sync_step_durable(dbA, sg_req.data, sg_req.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
          "seal-sync: sync_create_group A ok");
    sg_req.len = 0u;
    finish_admq(&sg_req, 49u, &sg_body);
    CHECK(adm_db_sync_step_durable(dbB, sg_req.data, sg_req.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
          "seal-sync: sync_join B ok");
    buf_free(&sg_body); buf_free(&sg_req);

    CHECK(seal_write_row_c(dbA, 1, "from-c-A", 11, resp, ADM_ADMR_MAX_BYTES), "seal-sync: write row 1 on A");
    CHECK(seal_write_row_c(dbB, 2, "from-c-B", 22, resp, ADM_ADMR_MAX_BYTES), "seal-sync: write row 2 on B");

    /* Plaintext downgrade refusal: adm_db_sync_step_durable with OP-SYNC-PASS(50) on sealed handle MUST fail closed! */
    Buf pp_body, pp_req;
    buf_init(&pp_body, 64u); buf_init(&pp_req, 128u);
    mv_list(&pp_body, 3u); mv_str(&pp_body, "repB"); mv_int(&pp_body, 1); mv_int(&pp_body, 16);
    finish_admq(&pp_req, 50u, &pp_body);
    CHECK(adm_db_sync_step_durable(dbA, pp_req.data, pp_req.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_ERR_UNSUPPORTED_PROFILE,
          "seal-sync: plaintext adm_db_sync_step_durable(OP-SYNC-PASS) refused on sealed DB");
    buf_free(&pp_body); buf_free(&pp_req);

    /* Run full bidirectional sealed sync pass A <-> B until kind == 2 (Done). */
    uint8_t *wire_a = (uint8_t *)malloc(256u * 1024u);
    uint8_t *wire_b = (uint8_t *)malloc(256u * 1024u);
    CHECK(wire_a != NULL && wire_b != NULL, "seal-sync: alloc wire buffers");
    size_t wire_a_n = 0u, wire_b_n = 0u;
    int32_t kind_a = 0, skew_a = 0, chg_b = 0, skew_b = 0;
    /* Regression (Codex M8): undersized output buffer on adm_db_sync_pass_sealed preserves exact sealed response
     * in pending_pump_resp and reports exact required length so adm_db_read_response drains it cleanly! */
    {
        uint8_t tiny[8];
        size_t need_n = 0u;
        int32_t sb_st = adm_db_sync_pass_sealed(dbA, "repB", 1, 16, tiny, sizeof(tiny), &need_n, &kind_a, &skew_a);
        CHECK(sb_st == ADM_ERR_CAPACITY_EXCEEDED && need_n > sizeof(tiny) && need_n <= 256u * 1024u,
              "seal-sync: short out buf returns CAPACITY_EXCEEDED with exact required sealed length");
        CHECK(adm_db_read_response(dbA, wire_a, 256u * 1024u, &wire_a_n) == ADM_OK &&
              wire_a_n == need_n && kind_a == 1 && wire_a_n > 4u && memcmp(wire_a, "ADME", 4u) == 0,
              "seal-sync: adm_db_read_response drained exact committed ADME sealed response");
    }

    for (int rt = 0; rt < 16 && kind_a == 1 && wire_a_n > 0u; rt++) {
        CHECK(adm_db_sync_step_sealed(dbB, 0, "repA", wire_a, wire_a_n, 2000 + rt, 256,
                                      wire_b, 256u * 1024u, &wire_b_n, &chg_b, &skew_b) == ADM_OK &&
              wire_b_n > 4u && memcmp(wire_b, "ADME", 4u) == 0,
              "seal-sync: responder adm_db_sync_step_sealed ok");
        CHECK(adm_db_sync_step_sealed(dbA, 1, "repB", wire_b, wire_b_n, 2100 + rt, 256,
                                      wire_a, 256u * 1024u, &wire_a_n, &kind_a, &skew_a) == ADM_OK,
              "seal-sync: initiator adm_db_sync_step_sealed ok");
    }
    CHECK(kind_a == 2, "seal-sync: bidirectional sealed sync converged to Done (kind=2)");
    CHECK(seal_get_row_c(dbA, 2, "from-c-B", 22, resp, ADM_ADMR_MAX_BYTES), "seal-sync: A received row 2 from B");
    CHECK(seal_get_row_c(dbB, 1, "from-c-A", 11, resp, ADM_ADMR_MAX_BYTES), "seal-sync: B received row 1 from A");

    free(wire_a);
    free(wire_b);
    CHECK(adm_db_close(dbA) == ADM_OK, "seal-sync: close A");
    CHECK(adm_db_close(dbB) == ADM_OK, "seal-sync: close B");
    CHECK(adm_db_destroy(sh, "sealed_sync_a") == ADM_OK, "seal-sync: destroy A");
    CHECK(adm_db_destroy(sh, "sealed_sync_b") == ADM_OK, "seal-sync: destroy B");

    /* Regression (Opus C2 / Sol #10): sealed checkpoint > 3 MiB streams plaintext before sealing and reopens! */
    {
        uint8_t salt_big[8] = {91, 92, 93, 94, 95, 96, 97, 98};
        Buf cbody, cmsg;
        buf_init(&cbody, 1024u);
        buf_init(&cmsg, 2048u);
        mv_list(&cbody, 9u);
        mv_list(&cbody, 1u);
          mv_list(&cbody, 7u);
          mv_int(&cbody, 1); mv_str(&cbody, "bigseal"); mv_int(&cbody, 1); mv_str(&cbody, "id");
          mv_int(&cbody, 0); mv_int(&cbody, 0);
          mv_list(&cbody, 3u);
            mv_list(&cbody, 9u);
            mv_int(&cbody, 1); mv_str(&cbody, "id"); mv_int(&cbody, 0);
            mv_bool(&cbody, false); mv_bool(&cbody, false); mv_int(&cbody, 0);
            mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
            mv_list(&cbody, 9u);
            mv_int(&cbody, 2); mv_str(&cbody, "payload"); mv_int(&cbody, 3);
            mv_bool(&cbody, false); mv_bool(&cbody, true); mv_int(&cbody, 262144);
            mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
            mv_list(&cbody, 9u);
            mv_int(&cbody, 3); mv_str(&cbody, "rank"); mv_int(&cbody, 0);
            mv_bool(&cbody, false); mv_bool(&cbody, false); mv_int(&cbody, 0);
            mv_bool(&cbody, false); mv_int(&cbody, 0); mv_int(&cbody, 0);
        mv_int(&cbody, 1);
        mv_int(&cbody, ADM_DUR_MODE_NORMAL);
        mv_int(&cbody, ADM_DUR_CLASS_POWER);
        mv_int(&cbody, INT64_C(32) * 1024 * 1024);
        mv_int(&cbody, 0);
        mv_int(&cbody, 1);
        mv_bytes(&cbody, salt_big, sizeof(salt_big));
        mv_int(&cbody, 1);
        finish_admq(&cmsg, 1u, &cbody);
        size_t blen = 0u;
        CHECK(adm_db_create_sealed(sh, "sealed_big_3m", ADM_DUR_MODE_NORMAL, UINT64_C(32) * 1024u * 1024u,
                                   &scfg, cmsg.data, cmsg.len, resp, ADM_ADMR_MAX_BYTES, &blen) == ADM_OK,
              "seal-3m: create sealed DB");
        AdmDbHandle *sdb = NULL;
        int32_t sw = 0, sd = 0;
        CHECK(adm_db_open_sealed(sh, "sealed_big_3m", 1, &scfg, &sdb, &sw, &sd) == ADM_OK,
              "seal-3m: open sealed DB");
        /* Write 14 rows * 250 KiB = ~3.5 MiB (> 3 MiB inline checkpoint cutoff). */
        char *big_txt = (char *)malloc(256001u);
        if (big_txt != NULL) {
            memset(big_txt, 'S', 256000u);
            big_txt[256000u] = '\0';
            for (int64_t pk = 1; pk <= 14; pk++) {
                big_txt[0] = (char)('A' + (pk % 26));
                CHECK(seal_write_row_c(sdb, pk, big_txt, pk * 10, resp, ADM_ADMR_MAX_BYTES),
                      "seal-3m: write 250 KiB row");
            }
            uint64_t sfl = 0u;
            CHECK(adm_db_flush(sdb, &sfl) == ADM_OK, "seal-3m: flush before >3MiB checkpoint");
            /* Sealed handle rejects seg_format == 2 and tampered ADME v1 ciphertext readback with 0 manifest bump! */
            CHECK(adm_db_set_seg_format(sdb, 2) == ADM_ERR_BAD_ARG,
                  "seal-3m: adm_db_set_seg_format(2) rejected on sealed handle");
            {
                uint64_t sgen0 = 0u, sgen1 = 0u;
                CHECK(adm_db_manifest_generation(sdb, &sgen0) == ADM_OK, "seal-3m: read gen before tamper");
                CkptTamperCtx stctx;
                memset(&stctx, 0, sizeof(stctx));
                stctx.mode = 1;
                adm_test_set_ckpt_post_flush_hook(ckpt_tamper_hook, &stctx);
                int32_t tst = adm_db_maintain_checkpoint(sdb, resp, ADM_ADMR_MAX_BYTES, &blen);
                adm_test_set_ckpt_post_flush_hook(NULL, NULL);
                CHECK(tst == ADM_ERR_CORRUPT,
                      "seal-3m: tampered ADME v1 checkpoint readback fails closed");
                CHECK(adm_db_manifest_generation(sdb, &sgen1) == ADM_OK && sgen1 == sgen0,
                      "seal-3m: tampered ADME v1 checkpoint publishes ZERO manifest slot");
                stctx.mode = 7;
                adm_test_set_ckpt_post_flush_hook(ckpt_tamper_hook, &stctx);
                int32_t ast = adm_db_maintain_checkpoint(sdb, resp, ADM_ADMR_MAX_BYTES, &blen);
                adm_test_set_ckpt_post_flush_hook(NULL, NULL);
                CHECK(ast == ADM_ERR_AUTH_FAILED,
                      "seal-3m: CRC-consistent AEAD-tampered checkpoint readback returns AUTH_FAILED");
                CHECK(adm_db_manifest_generation(sdb, &sgen1) == ADM_OK && sgen1 == sgen0,
                      "seal-3m: AEAD-tampered checkpoint publishes ZERO manifest slot");
            }
            CHECK(adm_db_maintain_checkpoint(sdb, resp, ADM_ADMR_MAX_BYTES, &blen) == ADM_OK,
                  "seal-3m: >3 MiB streamed sealed checkpoint succeeds");
            CHECK(adm_db_close(sdb) == ADM_OK, "seal-3m: close after >3MiB checkpoint");
            sdb = NULL;
            CHECK(adm_db_open_sealed(sh, "sealed_big_3m", 1, &scfg, &sdb, &sw, &sd) == ADM_OK,
                  "seal-3m: reopen sealed DB with >3 MiB segment via OP-LOAD-CHUNK");
            big_txt[0] = (char)('A' + (7 % 26));
            CHECK(seal_get_row_c(sdb, 7, big_txt, 70, resp, ADM_ADMR_MAX_BYTES),
                  "seal-3m: verify row 7 integrity after >3 MiB sealed checkpoint & reopen");
            CHECK(adm_db_close(sdb) == ADM_OK, "seal-3m: final close");
            free(big_txt);
        }
        CHECK(adm_db_destroy(sh, "sealed_big_3m") == ADM_OK, "seal-3m: destroy");
        buf_free(&cbody);
        buf_free(&cmsg);
    }

    /* Regression: sealed DB checkpointed right up to eng-ckpt-start ceiling MUST reopen cleanly (RO & RW)
     * across 2.5 MiB (small fast budget > 1 MiB chunk boundary), 32 MiB, 40 MiB, and 48 MiB heap budgets! */
    run_sealed_reopen_ceiling_case(sh, &scfg, "sealed_cap_2m5", UINT64_C(2621440), 256000u, resp);
    run_sealed_reopen_ceiling_case(sh, &scfg, "sealed_cap_32m", UINT64_C(32) * 1024u * 1024u, 256000u, resp);
    run_sealed_reopen_ceiling_case(sh, &scfg, "sealed_cap_40m", UINT64_C(40) * 1024u * 1024u, 256000u, resp);
    run_sealed_reopen_ceiling_case(sh, &scfg, "sealed_cap_48m", UINT64_C(48) * 1024u * 1024u, 256000u, resp);

    /* Regression: 30% fill + checkpoint + overwrite-heavy WAL (> 2x heap_budget across log rotations)
     * reopens cleanly RO & RW in sealed (NORMAL & FULL) and unsealed mmap_override=2 (FULL) modes! */
    run_overwrite_wal_reopen_case(sh, &scfg, "ov_wal_seal_2m5", UINT64_C(2621440), 250000u,
                                  ADM_DUR_MODE_NORMAL, 24, true, resp);
    run_overwrite_wal_reopen_case(sh, &scfg, "ov_wal_seal_32m", UINT64_C(32) * 1024u * 1024u, 200000u,
                                  ADM_DUR_MODE_FULL, 300, true, resp);
    run_overwrite_wal_reopen_case(sh, &scfg, "ov_wal_plain_32m", UINT64_C(32) * 1024u * 1024u, 200000u,
                                  ADM_DUR_MODE_FULL, 300, false, resp);

    adm_seal_wipe_bytes(db_id_a, sizeof(db_id_a));
    adm_seal_wipe_bytes(db_id_b, sizeof(db_id_b));
    adm_seal_wipe_bytes(dek_ar_a, sizeof(dek_ar_a));
    adm_seal_wipe_bytes(dek_ar_b, sizeof(dek_ar_b));
    adm_seal_wipe_bytes(shared_sy, sizeof(shared_sy));
    adm_seal_wipe_bytes(db_id, sizeof(db_id));
    adm_seal_wipe_bytes(dek_ar, sizeof(dek_ar));
    adm_seal_wipe_bytes(dek_sy, sizeof(dek_sy));
    adm_seal_wipe_bytes(wrong_ar, sizeof(wrong_ar));
    free(resp);
}
#endif

extern int32_t alien_ext_bytes_set_va_cap(uint64_t cap_bytes);

/* R2 POSIX mmap integration tests: mapped checkpoint + reopen, mmap_override 0/1/2 semantics,
 * va_cap=0 checkpoint attach-failure abort (Opus C1 / Sol #1), FIFO/symlink rejection, DUR-MODE-NONE ckpt. */
static void run_r2_mmap_tests(AdmShell *sh) {
    CHECK(adm_shell_mmap_enabled(sh) == true, "R2: shell mmap_enabled defaults to true in R1 direct mode");

    Buf body, msg;
    buf_init(&body, 512u);
    buf_init(&msg, 1024u);
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    uint8_t salt1[8] = {11, 22, 33, 44, 55, 66, 77, 88};

    /* 1. Create DUR-MODE-NONE DB -> write -> checkpoint (0 flushes!) -> same-handle lookup -> reopen mapped! */
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1);
      mv_str(&body, "r2_items");
      mv_int(&body, 1);
      mv_str(&body, "id");
      mv_int(&body, 0);
      mv_int(&body, 0);
      mv_list(&body, 2u);
        mv_list(&body, 9u);
        mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u);
        mv_int(&body, 2); mv_str(&body, "body"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 512);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_NONE);
    mv_int(&body, ADM_DUR_CLASS_NONE);
    mv_int(&body, INT64_C(8) * 1024 * 1024);
    mv_int(&body, 0);
    mv_int(&body, 1);
    mv_bytes(&body, salt1, sizeof(salt1));
    mv_int(&body, 1);
    finish_admq(&msg, 1u, &body);

    CHECK(adm_db_create(sh, "r2_mmap_none_db", ADM_DUR_MODE_NONE, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "R2: create DUR-MODE-NONE db");

    AdmDbHandle *db = NULL;
    int32_t writable = 0, degraded = 0;
    CHECK(adm_db_open(sh, "r2_mmap_none_db", 1, &db, &writable, &degraded) == ADM_OK,
          "R2: open DUR-MODE-NONE db");

    for (int64_t pk = 1; pk <= 10; pk++) {
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
          mv_list(&body, 3u);
          mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u);
            mv_int(&body, pk);
            mv_list(&body, 2u); mv_int(&body, pk); mv_str(&body, "mapped-row-payload-data");
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 0, resp, 262144u, &rlen) == ADM_OK,
              "R2: insert row before mapped checkpoint");
    }

    uint64_t fl_before = adm_shell_store(sh)->faults.flush_file_count;
    uint64_t dfl_before = adm_shell_store(sh)->faults.flush_dir_count;
    CHECK(adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) == ADM_OK,
          "R2: DUR-MODE-NONE mapped checkpoint succeeds");
    CHECK(adm_shell_store(sh)->faults.flush_file_count == fl_before &&
          adm_shell_store(sh)->faults.flush_dir_count == dfl_before,
          "R2: DUR-MODE-NONE checkpoint performs 0 file flushes and 0 dir flushes");
    CHECK(adm_db_mapped_segment_count(db) >= 1u,
          "R2: mapped checkpoint attaches replacement ADRS via ext-bytes");

    /* Immediate same-handle point lookup after checkpoint rebase (zero ext-bytes: revoked traps!). */
    uint8_t pk_buf[1024];
    size_t pk_len = 0u;
    CHECK(adm_db_get_pk(db, 1, 7, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "R2: same-handle point lookup succeeds immediately after mapped checkpoint rebase");

    /* Test POSIX mmap symlink (O_NOFOLLOW) and FIFO (O_NONBLOCK) fail-closed rejection directly on ed_fd! */
    {
        AdmStoreHandle *sth = adm_db_store_handle(db);
        void *mb = NULL;
        size_t ml = 0u;
        if (sth != NULL && sth->ed_fd >= 0) {
            CHECK(symlinkat("seg-1-0.adms", sth->ed_fd, "seg-99-0.adms") == 0, "R2: create symlink fixture");
            CHECK(adm_store_handle_mmap_segment(sth, "seg-99-0.adms", 128u, ADM_SEG_KIND_ROWS, &mb, &ml) == ADM_ERR_CORRUPT,
                  "R2: mmap rejects symlink with O_NOFOLLOW (ADM_ERR_CORRUPT)");
            (void)unlinkat(sth->ed_fd, "seg-99-0.adms", 0);

            CHECK(mkfifoat(sth->ed_fd, "seg-98-0.adms", 0600) == 0, "R2: create FIFO fixture");
            CHECK(adm_store_handle_mmap_segment(sth, "seg-98-0.adms", 128u, ADM_SEG_KIND_ROWS, &mb, &ml) == ADM_ERR_CORRUPT,
                  "R2: mmap rejects FIFO non-blocking without hanging (ADM_ERR_CORRUPT)");
            (void)unlinkat(sth->ed_fd, "seg-98-0.adms", 0);
        }
    }

    CHECK(adm_db_close(db) == ADM_OK, "R2: close DUR-MODE-NONE db");

    /* 2. Reopen with zero-initialized AdmOpenOpts (mmap_override = 0 -> follows shell default = true)! */
    AdmOpenOpts opts_def;
    memset(&opts_def, 0, sizeof(opts_def));
    opts_def.require_writable = 1;
    AdmDbHandle *db2 = NULL;
    CHECK(adm_db_open_with_opts(sh, "r2_mmap_none_db", &opts_def, &db2, &writable, &degraded) == ADM_OK,
          "R2: zero-init AdmOpenOpts (mmap_override=0) follows shell default");
    CHECK(adm_db_mapped_segment_count(db2) >= 1u, "R2: zero-init AdmOpenOpts maps >= 1 segment when shell mmap on");
    CHECK(adm_db_get_pk(db2, 1, 7, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "R2: point lookup succeeds on reopened mmap-backed RowSegView");

    /* 2b. Regression (Opus C1 / Sol #1): force VA cap = 0 so replacement attach fails during checkpoint.
     * Checkpoint MUST abort cleanly before manifest publish, keeping old mapping live with zero revoked traps! */
    (void)alien_ext_bytes_set_va_cap(0u);
    int32_t va0_st = adm_db_maintain_checkpoint(db2, resp, 262144u, &rlen);
    (void)alien_ext_bytes_set_va_cap(UINT64_C(512) * 1024u * 1024u);
    CHECK(va0_st == ADM_ERR_CAPACITY_EXCEEDED,
          "R2: checkpoint aborts cleanly before manifest publish when VA cap=0 blocks replacement attach");
    CHECK(adm_db_get_pk(db2, 1, 7, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "R2: point lookup succeeds with zero ext-bytes:revoked traps after aborted replacement attach");
    CHECK(adm_db_close(db2) == ADM_OK, "R2: close reopened mmap db");

    /* 3. Reopen with mmap_override = 2 (force mmap off control arm): 0 mapped segments, identical query! */
    AdmOpenOpts opts_off;
    memset(&opts_off, 0, sizeof(opts_off));
    opts_off.require_writable = 1;
    opts_off.mmap_override = 2;
    AdmDbHandle *db3 = NULL;
    CHECK(adm_db_open_with_opts(sh, "r2_mmap_none_db", &opts_off, &db3, &writable, &degraded) == ADM_OK,
          "R2: reopen with mmap_override = 2 succeeds");
    CHECK(adm_db_mapped_segment_count(db3) == 0u, "R2: mmap_override = 2 maps 0 segments");
    CHECK(adm_db_get_pk(db3, 1, 7, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "R2: point lookup parity on mmap_override = 2 fallback");
    CHECK(adm_db_close(db3) == ADM_OK, "R2: close mmap_override = 2 db");

    /* 4. Shell mmap toggle (false) + mmap_override = 0 (maps 0) vs mmap_override = 1 (force ON maps >= 1)
     *    + adm_db_request_ckpt_cancel returns ADM_ERR_BUSY and leaves DB cleanly checkpointable! */
    CHECK(adm_shell_set_mmap_enabled(sh, false) == ADM_OK && adm_shell_mmap_enabled(sh) == false,
          "R2: adm_shell_set_mmap_enabled(false) updates shell default");
    AdmDbHandle *db4 = NULL;
    CHECK(adm_db_open_with_opts(sh, "r2_mmap_none_db", &opts_def, &db4, &writable, &degraded) == ADM_OK,
          "R2: reopen with shell mmap=false and mmap_override=0 succeeds");
    CHECK(adm_db_mapped_segment_count(db4) == 0u,
          "R2: shell mmap=false + mmap_override=0 maps 0 segments");
    CHECK(adm_db_close(db4) == ADM_OK, "R2: close shell mmap=false db");

    AdmOpenOpts opts_on;
    memset(&opts_on, 0, sizeof(opts_on));
    opts_on.require_writable = 1;
    opts_on.mmap_override = 1;
    AdmDbHandle *db5 = NULL;
    CHECK(adm_db_open_with_opts(sh, "r2_mmap_none_db", &opts_on, &db5, &writable, &degraded) == ADM_OK,
          "R2: reopen with shell mmap=false and mmap_override=1 (force on) succeeds");
    CHECK(adm_db_mapped_segment_count(db5) >= 1u,
          "R2: mmap_override=1 maps >= 1 segment even when shell mmap is false");

    adm_db_request_ckpt_cancel(db5);
    CHECK(adm_db_maintain_checkpoint(db5, resp, 262144u, &rlen) == ADM_ERR_BUSY,
          "R2: adm_db_request_ckpt_cancel causes maintain_checkpoint to return ADM_ERR_BUSY");
    CHECK(adm_db_get_pk(db5, 1, 7, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "R2: point lookup remains healthy after cancelled checkpoint");
    CHECK(adm_db_maintain_checkpoint(db5, resp, 262144u, &rlen) == ADM_OK,
          "R2: subsequent maintain_checkpoint succeeds cleanly after cancel flag clears");
    CHECK(adm_db_close(db5) == ADM_OK, "R2: close mmap_override=1 db");

    CHECK(adm_shell_set_mmap_enabled(sh, true) == ADM_OK && adm_shell_mmap_enabled(sh) == true,
          "R2: restore adm_shell_set_mmap_enabled(true)");

    CHECK(adm_db_destroy(sh, "r2_mmap_none_db") == ADM_OK, "R2: destroy r2_mmap_none_db");
    free(resp);
    buf_free(&body);
    buf_free(&msg);
}

static bool find_single_ed_dir(const char *name_dir, char *out, size_t cap) {
    DIR *d = opendir(name_dir);
    if (d == NULL) return false;
    bool found = false;
    struct dirent *de;
    while ((de = readdir(d)) != NULL) {
        if (strncmp(de->d_name, "ed-", 3u) == 0 && strlen(name_dir) + 1u + strlen(de->d_name) < cap) {
            snprintf(out, cap, "%s/%s", name_dir, de->d_name);
            found = true;
            break;
        }
    }
    closedir(d);
    return found;
}

static bool vec_search_top1(AdmDbHandle *db, int64_t sid, double q0, double q1,
                            uint8_t *resp, size_t rcap, int64_t *out_pk) {
    Buf body, msg;
    buf_init(&body, 512u);
    buf_init(&msg, 512u);
    mv_list(&body, 8u);
    mv_int(&body, sid);
    mv_list(&body, 4u); mv_real(&body, q0); mv_real(&body, q1); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 16); mv_bool(&body, false);
    mv_null(&body); mv_null(&body); mv_real(&body, 60.0);
    MvCur cur;
    size_t rlen = 0u;
    bool ok = exec_ok(db, 21u, &body, resp, rcap, &rlen, &cur);
    uint32_t oc = 0u, hc = 0u, pc = 0u;
    int64_t pk = 0;
    double sc = 0.0;
    if (ok) {
        ok = mv_rd_list(&cur, &oc) && oc == 1u && mv_rd_list(&cur, &hc) && hc >= 1u &&
             mv_rd_list(&cur, &pc) && pc == 2u && mv_rd_int(&cur, &pk) && mv_rd_real(&cur, &sc);
    }
    buf_free(&body);
    buf_free(&msg);
    if (ok && out_pk != NULL) *out_pk = pk;
    return ok;
}

/* Barrier-controlled concurrent reopen vs raw act=27 short-buffer race harness (Opus M4; Sol #15). */
struct P2VecRaceCtx {
    AdmDbHandle *db;
    const char *path;
    const uint8_t *raw27;
    size_t raw27_len;
    pthread_mutex_t mu;
    pthread_cond_t cv;
    int ready;
    int go;
    int32_t rc_reopen;
    int32_t rc_raw;
};

static void *p2vec_race_reopen_fn(void *arg) {
    struct P2VecRaceCtx *c = (struct P2VecRaceCtx *)arg;
    pthread_mutex_lock(&c->mu);
    c->ready++;
    pthread_cond_broadcast(&c->cv);
    while (!c->go) pthread_cond_wait(&c->cv, &c->mu);
    pthread_mutex_unlock(&c->mu);
    int64_t lc = 0, sc = 0;
    c->rc_reopen = adm_db_vec_reopen_file(c->db, 12, 1, c->path, 4194304u,
                                          ADM_VEC_IMPORT_INPLACE_IMMUTABLE, &lc, &sc);
    return NULL;
}

static void *p2vec_race_raw27_fn(void *arg) {
    struct P2VecRaceCtx *c = (struct P2VecRaceCtx *)arg;
    pthread_mutex_lock(&c->mu);
    c->ready++;
    pthread_cond_broadcast(&c->cv);
    while (!c->go) pthread_cond_wait(&c->cv, &c->mu);
    pthread_mutex_unlock(&c->mu);
    uint8_t tiny[8];
    size_t out_n = 0u;
    c->rc_raw = adm_db_exec_raw(c->db, c->raw27, c->raw27_len, tiny, sizeof(tiny), &out_n);
    return NULL;
}

/* Child-process serve-loop fallback test (Sol #7) + heap-fallback aggregate budget test (Sol #4).
 * Runs in a fresh pre-init child process before parent adm_shell_create so alien_lib_init is clean. */
static void run_p2vec_serve_loop_child(const char *tmpdir) {
    char sdir[640], sroot[700];
    snprintf(sdir, sizeof(sdir), "%s/srv_vec", tmpdir);
    snprintf(sroot, sizeof(sroot), "%s/AlienDB-Mobile-v1", sdir);
    CHECK(mkdir(sdir, 0700) == 0, "p2vec-srv: mkdir");

    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = sroot;
    cfg.container_dir = sdir;
    cfg.process_budget_bytes = UINT64_C(64) * 1024u * 1024u;

    AdmEngineOps ops;
    memset(&ops, 0, sizeof(ops));
    ops.lib_init = alien_lib_init;
    ops.thread_detach = alien_lib_thread_detach;
    ops.lib_shutdown = alien_lib_shutdown;
    ops.last_error = alien_last_error;
    ops.profile_level = adm_profile_level;
    ops.serve_loop = adm_serve_loop;

    AdmShell *sh = NULL;
    CHECK(adm_shell_create_with_ops(&cfg, &ops, &sh) == ADM_OK && sh != NULL,
          "p2vec-srv: adm_shell_create_with_ops(adm_serve_loop) ok");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);
    uint8_t salt[8] = {5, 6, 7, 8, 1, 2, 3, 4};
    build_create_3col_table(&msg, "items", salt);
    CHECK(adm_db_create(sh, "srv_vec_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "p2vec-srv: create db");

    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    CHECK(adm_db_open(sh, "srv_vec_db", 1, &db, &w, &d) == ADM_OK && db != NULL,
          "p2vec-srv: open db on serve-loop shell");

    /* Insert 2 rows, build sidecar sid=2, export via serve-loop adm_db_vec_export_file, then reopen as sid=3! */
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 2u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 10);
        mv_list(&body, 3u); mv_int(&body, 10); mv_str(&body, "alpha"); mv_int(&body, 1);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 20);
        mv_list(&body, 3u); mv_int(&body, 20); mv_str(&body, "beta"); mv_int(&body, 2);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK, "p2vec-srv: write 2 rows");

    MvCur cur;
    body.len = 0u; mv_list(&body, 6u);
    mv_int(&body, 20); mv_int(&body, 2); mv_int(&body, 2); mv_int(&body, 4);
    mv_int(&body, INT64_C(4) * 1024 * 1024); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec-srv: register vec sid=2");
    body.len = 0u; mv_list(&body, 6u);
    mv_int(&body, 21); mv_int(&body, 2); mv_int(&body, 10);
    mv_list(&body, 4u); mv_real(&body, 1.0); mv_real(&body, 0.0); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 1); mv_int(&body, 0);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec-srv: vec-put pk=10");
    body.len = 0u; mv_list(&body, 6u);
    mv_int(&body, 21); mv_int(&body, 2); mv_int(&body, 20);
    mv_list(&body, 4u); mv_real(&body, 0.0); mv_real(&body, 1.0); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 0);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec-srv: vec-put pk=20");
    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 23); mv_int(&body, 2);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec-srv: promote delta");

    char srv_exp[700];
    snprintf(srv_exp, sizeof(srv_exp), "%s/srv_out.admh", sdir);
    CHECK(adm_db_vec_export_file(db, 2, srv_exp) == ADM_OK,
          "p2vec-srv: serve-loop adm_db_vec_export_file succeeds");

    int64_t lc = 0, sc = 0;
    CHECK(adm_db_vec_reopen_file(db, 3, 77, srv_exp, 4194304u, ADM_VEC_IMPORT_INPLACE_IMMUTABLE,
                                 &lc, &sc) == ADM_OK && lc == 2 && sc == 1,
          "p2vec-srv: serve-loop heap fallback reopen succeeds with bound tid=77");
    int64_t top1 = 0;
    CHECK(vec_search_top1(db, 3, 0.95, 0.05, resp, 262144u, &top1) && top1 == 10,
          "p2vec-srv: serve-loop search returns pk=10");
    uint32_t rsh = 0u;
    uint64_t rlv = 0u;
    CHECK(adm_db_vec_rebuild(db, 3, &rsh, &rlv) == ADM_OK && rsh == 1u && rlv == 2u,
          "p2vec-srv: serve-loop adm_db_vec_rebuild succeeds");
    CHECK(adm_db_vec_drop(db, 3) == ADM_OK, "p2vec-srv: serve-loop adm_db_vec_drop succeeds");
    CHECK(adm_db_close(db) == ADM_OK, "p2vec-srv: close db");
    CHECK(adm_shell_reserved_bytes(sh) == 0u, "p2vec-srv: 0 leaked reserved bytes after close");
    CHECK(adm_db_destroy(sh, "srv_vec_db") == ADM_OK, "p2vec-srv: destroy db");
    CHECK(adm_shell_destroy(sh) == ADM_OK, "p2vec-srv: destroy shell");
    buf_free(&body);
    buf_free(&msg);
    free(resp);
}

static void run_r2_p2_vector_host_tests(AdmShell *sh, const char *root, const char *tmpdir) {
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);

    uint8_t salt[8];
    CHECK(adm_shell_random_bytes(salt, sizeof(salt)) == ADM_OK, "p2vec: random salt");
    build_create_3col_table(&msg, "items", salt);
    CHECK(adm_db_create(sh, "p2_vec_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "p2vec: adm_db_create");

    AdmDbHandle *db = NULL;
    int32_t writable = 0, degraded = 0;
    CHECK(adm_db_open(sh, "p2_vec_db", 1, &db, &writable, &degraded) == ADM_OK && writable == 1,
          "p2vec: open writable");

    /* Insert 2 rows (pk=10, pk=20) and register search index sid=1 + vector sidecar sid=2. */
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 2u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 10);
        mv_list(&body, 3u); mv_int(&body, 10); mv_str(&body, "alpha"); mv_int(&body, 1);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 20);
        mv_list(&body, 3u); mv_int(&body, 20); mv_str(&body, "beta"); mv_int(&body, 2);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    CHECK(adm_db_write_raw(db, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK, "p2vec: write 2 rows");

    MvCur cur;
    body.len = 0u; mv_list(&body, 7u);
    mv_int(&body, 10); mv_int(&body, 1); mv_int(&body, 1);
    mv_list(&body, 1u); mv_list(&body, 2u); mv_int(&body, 1); mv_real(&body, 1.0);
    mv_bool(&body, false); mv_int(&body, 0); mv_bool(&body, false);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec: register search sid=1");

    body.len = 0u; mv_list(&body, 6u);
    mv_int(&body, 20); mv_int(&body, 2); mv_int(&body, 2); mv_int(&body, 4);
    mv_int(&body, INT64_C(4) * 1024 * 1024); mv_int(&body, 1);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec: register vec sid=2");

    body.len = 0u; mv_list(&body, 6u);
    mv_int(&body, 21); mv_int(&body, 2); mv_int(&body, 10);
    mv_list(&body, 4u); mv_real(&body, 1.0); mv_real(&body, 0.0); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 1); mv_int(&body, 0);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec: vec-put pk=10");

    body.len = 0u; mv_list(&body, 6u);
    mv_int(&body, 21); mv_int(&body, 2); mv_int(&body, 20);
    mv_list(&body, 4u); mv_real(&body, 0.0); mv_real(&body, 1.0); mv_real(&body, 0.0); mv_real(&body, 0.0);
    mv_int(&body, 2); mv_int(&body, 0);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec: vec-put pk=20");

    body.len = 0u; mv_list(&body, 2u); mv_int(&body, 23); mv_int(&body, 2);
    CHECK(exec_ok(db, 70u, &body, resp, 262144u, &rlen, &cur), "p2vec: promote delta");

    /* 1. Export certified ADMH v1 to external directory with colliding basename imp-1-7.admh. */
    char ext_dir[512], exp_path[640], alt_path[1024];
    snprintf(ext_dir, sizeof(ext_dir), "%s/vec_ext", tmpdir);
    CHECK(mkdir(ext_dir, 0700) == 0, "p2vec: mkdir vec_ext");
    snprintf(exp_path, sizeof(exp_path), "%s/imp-1-7.admh", ext_dir);
    snprintf(alt_path, sizeof(alt_path), "%s/alt.admh", ext_dir);
    CHECK(adm_db_vec_export_file(db, 2, exp_path) == ADM_OK, "p2vec: adm_db_vec_export_file ok");
    CHECK(adm_db_vec_export_file(db, INT64_C(4294967297), alt_path) == ADM_ERR_BAD_ARG,
          "p2vec: export rejects sid > UINT32_MAX with ADM_ERR_BAD_ARG");

    /* 2. Reopen via COPY_ON_MUTABLE (creates private vec_staging/ copy, maps it, op_mu guards raw act 20/24/26/27). */
    uint32_t m_before = adm_db_mapped_segment_count(db);
    int64_t live_c = 0, shard_c = 0;
    CHECK(adm_db_vec_reopen_file(db, 3, 1, exp_path, UINT64_C(4) * 1024u * 1024u,
                                 ADM_VEC_IMPORT_COPY_ON_MUTABLE, &live_c, &shard_c) == ADM_OK &&
              live_c == 2 && shard_c == 1,
          "p2vec: reopen COPY_ON_MUTABLE succeeds");
    CHECK(adm_db_mapped_segment_count(db) == m_before + 1u, "p2vec: mapped_segment_count incremented");
    int64_t top1 = 0;
    CHECK(vec_search_top1(db, 3, 0.95, 0.05, resp, 262144u, &top1) && top1 == 10,
          "p2vec: search on COPY_ON_MUTABLE mapped view returns pk=10");

    /* Unknown import_flags rejected. */
    CHECK(adm_db_vec_reopen_file(db, 3, 1, exp_path, UINT64_C(4) * 1024u * 1024u,
                                 4u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: unknown import_flags rejected");

    /* STRUCT-KIND-SEARCH sid=1 collision rejected with zero slot leak. */
    CHECK(adm_db_vec_reopen_file(db, 1, 1, exp_path, UINT64_C(4) * 1024u * 1024u,
                                 ADM_VEC_IMPORT_INPLACE_IMMUTABLE, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: search sid collision fails closed");
    CHECK(adm_db_mapped_segment_count(db) == m_before + 1u, "p2vec: failed attach leaked 0 mapped slots");

    /* op_mu-serialized host-mapped guard rejects raw OP-MAINTAIN actions {20, 24, 26, 27} AND act 30! */
    static const int64_t blocked_acts[5] = {20, 24, 26, 27, 30};
    for (int i = 0; i < 5; i++) {
        body.len = 0u; mv_list(&body, 2u); mv_int(&body, blocked_acts[i]); mv_int(&body, 3);
        finish_admq(&msg, 70u, &body);
        CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
              "p2vec: raw OP-MAINTAIN act {20,24,26,27,30} blocked while host-mapped vector active");
    }

    /* Replace sid=3 with CERTIFY_LANES: retires old mapping cleanly (mapped count stays m_before + 1). */
    CHECK(adm_db_vec_reopen_file(db, 3, 1, exp_path, UINT64_C(4) * 1024u * 1024u,
                                 ADM_VEC_IMPORT_COPY_ON_MUTABLE | ADM_VEC_IMPORT_CERTIFY_LANES,
                                 &live_c, &shard_c) == ADM_OK &&
              live_c == 2 && shard_c == 1,
          "p2vec: sid replacement with CERTIFY_LANES succeeds");
    CHECK(adm_db_mapped_segment_count(db) == m_before + 1u, "p2vec: sid replacement retired old mapping");

    /* Quota rejection on COPY_ON_MUTABLE when free space < file size. */
    adm_shell_store(sh)->faults.override_free_space = 16;
    CHECK(adm_db_vec_reopen_file(db, 4, 1, exp_path, UINT64_C(4) * 1024u * 1024u,
                                 ADM_VEC_IMPORT_COPY_ON_MUTABLE, &live_c, &shard_c) == ADM_ERR_QUOTA_FULL,
          "p2vec: COPY_ON_MUTABLE fails closed with ADM_ERR_QUOTA_FULL when disk low");
    adm_shell_store(sh)->faults.override_free_space = -1;

    /* adm_db_vec_rebuild materializes to heap and retires mapped view! */
    uint32_t reb_sh = 0u;
    uint64_t reb_live = 0u;
    CHECK(adm_db_vec_rebuild(db, 3, &reb_sh, &reb_live) == ADM_OK && reb_sh == 1u && reb_live == 2u,
          "p2vec: adm_db_vec_rebuild materializes to heap shard");
    CHECK(adm_db_mapped_segment_count(db) == m_before, "p2vec: rebuild revoked mapped view");
    CHECK(vec_search_top1(db, 3, 0.05, 0.95, resp, 262144u, &top1) && top1 == 20,
          "p2vec: search after rebuild returns pk=20");

    /* 3. INPLACE_IMMUTABLE: caller file is NEVER unlinked across replace, drop, or close! */
    CHECK(adm_db_vec_reopen_file(db, 5, 1, exp_path, UINT64_C(4) * 1024u * 1024u,
                                 ADM_VEC_IMPORT_INPLACE_IMMUTABLE, &live_c, &shard_c) == ADM_OK,
          "p2vec: reopen INPLACE_IMMUTABLE succeeds");
    CHECK(adm_db_mapped_segment_count(db) == m_before + 1u, "p2vec: INPLACE_IMMUTABLE mapped");
    CHECK(adm_db_vec_drop(db, 5) == ADM_OK, "p2vec: adm_db_vec_drop ok");
    CHECK(adm_db_mapped_segment_count(db) == m_before, "p2vec: drop revoked INPLACE_IMMUTABLE mapping");
    struct stat st_keep;
    CHECK(stat(exp_path, &st_keep) == 0, "p2vec: INPLACE_IMMUTABLE caller file NEVER unlinked on drop");

    /* 4. Path security & OS-native ancestry checks: empty/dot/symlink/FIFO/nested-edition/0111-ancestor! */
    char enc_name[256], name_dir[512], ed_dir[800], nested_dir[900], sym_parent[640], sym_leaf[700], fifo_path[700];
    CHECK(adm_encode_name("p2_vec_db", enc_name, sizeof(enc_name)) == ADM_OK, "p2vec: encode name");
    snprintf(name_dir, sizeof(name_dir), "%s/%s", root, enc_name);
    CHECK(find_single_ed_dir(name_dir, ed_dir, sizeof(ed_dir)), "p2vec: locate edition dir");

    CHECK(adm_db_vec_reopen_file(db, 6, 1, "", 4194304u, 1u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: empty path rejected");
    CHECK(adm_db_vec_reopen_file(db, 6, 1, ext_dir, 4194304u, 1u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: directory path rejected");
    snprintf(alt_path, sizeof(alt_path), "%s/.", ext_dir);
    CHECK(adm_db_vec_reopen_file(db, 6, 1, alt_path, 4194304u, 1u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: dot leaf rejected");
    snprintf(alt_path, sizeof(alt_path), "%s/..", ext_dir);
    CHECK(adm_db_vec_export_file(db, 2, alt_path) == ADM_ERR_BAD_ARG, "p2vec: dotdot leaf rejected on export");

    snprintf(sym_leaf, sizeof(sym_leaf), "%s/sym_leaf.admh", ext_dir);
    CHECK(symlink(exp_path, sym_leaf) == 0, "p2vec: create symlink leaf");
    CHECK(adm_db_vec_reopen_file(db, 6, 1, sym_leaf, 4194304u, 1u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: symlinked leaf rejected on import (O_NOFOLLOW)");
    CHECK(adm_db_vec_export_file(db, 2, sym_leaf) == ADM_ERR_BAD_ARG,
          "p2vec: existing symlinked leaf rejected on export (AT_SYMLINK_NOFOLLOW)");

    /* Atomic non-following renameat: if symlink races into place after preflight, target is untouched! */
    char race_tgt[640], race_sym[640];
    snprintf(race_tgt, sizeof(race_tgt), "%s/race_target.txt", ext_dir);
    snprintf(race_sym, sizeof(race_sym), "%s/race_sym.admh", ext_dir);
    FILE *tfp = fopen(race_tgt, "wb");
    CHECK(tfp != NULL && fwrite("UNTOUCHED", 1u, 9u, tfp) == 9u && fclose(tfp) == 0, "p2vec: write race target");
    CHECK(symlink(race_tgt, race_sym) == 0, "p2vec: create race symlink");
    int epfd = open(ext_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    CHECK(epfd >= 0 && adm_store_vec_export_commit(epfd, "race_sym.admh", (const uint8_t *)"NEWDATA", 7u) == ADM_OK,
          "p2vec: atomic renameat replaces symlink entry without following");
    if (epfd >= 0) close(epfd);
    char tbuf[16] = {0};
    tfp = fopen(race_tgt, "rb");
    CHECK(tfp != NULL && fread(tbuf, 1u, 9u, tfp) == 9u && fclose(tfp) == 0 && memcmp(tbuf, "UNTOUCHED", 9u) == 0,
          "p2vec: symlink target remained completely untouched");

    snprintf(fifo_path, sizeof(fifo_path), "%s/test.fifo", ext_dir);
    CHECK(mkfifo(fifo_path, 0600) == 0, "p2vec: create FIFO");
    CHECK(adm_db_vec_reopen_file(db, 6, 1, fifo_path, 4194304u, 1u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: FIFO rejected on import");

    /* Nested <edition_dir>/nested relative path & symlinked parent into <edition_dir> rejected! */
    snprintf(nested_dir, sizeof(nested_dir), "%s/nested", ed_dir);
    CHECK(mkdir(nested_dir, 0700) == 0, "p2vec: mkdir nested inside edition dir");
    char saved_cwd[1024];
    CHECK(getcwd(saved_cwd, sizeof(saved_cwd)) != NULL && chdir(nested_dir) == 0, "p2vec: chdir into nested");
    CHECK(adm_db_vec_reopen_file(db, 6, 1, "rel.admh", 4194304u, 1u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: relative import inside <edition_dir>/nested rejected");
    CHECK(adm_db_vec_export_file(db, 2, "rel_out.admh") == ADM_ERR_BAD_ARG,
          "p2vec: relative export inside <edition_dir>/nested rejected");
    CHECK(chdir(saved_cwd) == 0, "p2vec: restore cwd");
    CHECK(rmdir(nested_dir) == 0, "p2vec: cleanup nested dir");

    snprintf(sym_parent, sizeof(sym_parent), "%s/link_to_ed", tmpdir);
    CHECK(symlink(ed_dir, sym_parent) == 0, "p2vec: create symlinked parent to edition dir");
    snprintf(alt_path, sizeof(alt_path), "%s/x.admh", sym_parent);
    CHECK(adm_db_vec_reopen_file(db, 6, 1, alt_path, 4194304u, 1u, &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: symlinked parent pointing into <edition_dir> rejected on import");
    CHECK(adm_db_vec_export_file(db, 2, alt_path) == ADM_ERR_BAD_ARG,
          "p2vec: symlinked parent pointing into <edition_dir> rejected on export");

    /* Linux 0111 (--x) search-only ancestor test (simulating Android /data/user/0): import & export MUST SUCCEED! */
    char anc_dir[512], sub_dir[640], anc_exp[700];
    snprintf(anc_dir, sizeof(anc_dir), "%s/anc_0111", tmpdir);
    snprintf(sub_dir, sizeof(sub_dir), "%s/sub", anc_dir);
    snprintf(anc_exp, sizeof(anc_exp), "%s/ok.admh", sub_dir);
    CHECK(mkdir(anc_dir, 0700) == 0 && mkdir(sub_dir, 0700) == 0, "p2vec: create 0111 ancestor dirs");
    CHECK(chmod(anc_dir, 0111) == 0, "p2vec: chmod ancestor 0111 (search-only)");
    CHECK(adm_db_vec_export_file(db, 2, anc_exp) == ADM_OK,
          "p2vec: export beneath 0111 traverse-only ancestor SUCCEEDS");
    CHECK(adm_db_vec_reopen_file(db, 6, 1, anc_exp, 4194304u, ADM_VEC_IMPORT_INPLACE_IMMUTABLE,
                                 &live_c, &shard_c) == ADM_OK && live_c == 2 && shard_c == 1,
          "p2vec: import beneath 0111 traverse-only ancestor SUCCEEDS");
    CHECK(adm_db_vec_drop(db, 6) == ADM_OK, "p2vec: drop sid=6 after 0111 test");
    CHECK(chmod(anc_dir, 0700) == 0, "p2vec: restore ancestor 0700");

    /* Pinned edition (st_dev, st_ino) rejects managed path even when ed_fd < 0 on Linux! */
    {
        AdmStoreHandle *sh_h = adm_db_store_handle(db);
        int saved_ed = sh_h->ed_fd;
        sh_h->ed_fd = -1;
        int tpfd = -1;
        char tleaf[64];
        snprintf(alt_path, sizeof(alt_path), "%s/manifest.0", ed_dir);
        CHECK(adm_store_vec_split_and_check_parent(sh_h, alt_path, true, 3u, &tpfd, tleaf, sizeof(tleaf)) ==
                  ADM_ERR_BAD_ARG,
              "p2vec: ed_fd < 0 still rejects <edition_dir> via pinned (st_dev, st_ino) on Linux");
        if (tpfd >= 0) close(tpfd);
        sh_h->ed_fd = saved_ed;
    }

    /* Peak transient FD exhaustion test (23-FD budget: reserve_fds=20 with >= 4 open FDs -> ADM_ERR_CAPACITY_EXCEEDED). */
    {
        AdmStoreHandle *sh_h = adm_db_store_handle(db);
        uint32_t cur_fds = adm_store_handle_open_fd_count(sh_h);
        int tpfd = -1;
        char tleaf[64];
        CHECK(cur_fds >= 4u &&
                  adm_store_vec_split_and_check_parent(sh_h, exp_path, true, 24u - cur_fds,
                                                       &tpfd, tleaf, sizeof(tleaf)) == ADM_ERR_CAPACITY_EXCEEDED,
              "p2vec: peak transient FD exhaustion returns ADM_ERR_CAPACITY_EXCEEDED");
        if (tpfd >= 0) close(tpfd);
        tpfd = -1;
        CHECK(adm_store_vec_split_and_check_parent(sh_h, exp_path, true, UINT32_MAX,
                                                   &tpfd, tleaf, sizeof(tleaf)) == ADM_ERR_CAPACITY_EXCEEDED,
              "p2vec: UINT32_MAX reserve_fds must not wrap past 23-FD budget");
        if (tpfd >= 0) close(tpfd);
    }

    /* 4b. Export temp-name aliasing regression (Sol #8): request exact next .adm_vec_exp_<pid>_<seq>.tmp as leaf! */
    {
        int epfd2 = open(ext_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        CHECK(epfd2 >= 0, "p2vec: open ext_dir for temp-name alias check");
        if (epfd2 >= 0) {
            /* Probe several consecutive candidate seq numbers as destination leaves to ensure no aliasing. */
            unsigned long mypid = (unsigned long)getpid();
            for (unsigned long s = 1u; s <= 12u; s++) {
                char alias_leaf[128];
                snprintf(alias_leaf, sizeof(alias_leaf), ".adm_vec_exp_%lu_%lu.tmp", mypid, s);
                CHECK(adm_store_vec_export_commit(epfd2, alias_leaf, (const uint8_t *)"ALIASOK!", 8u) == ADM_OK,
                      "p2vec: export commit succeeds cleanly even when leaf matches temp pattern");
                char full_a[700];
                snprintf(full_a, sizeof(full_a), "%s/%s", ext_dir, alias_leaf);
                char chk_b[16] = {0};
                FILE *afp = fopen(full_a, "rb");
                CHECK(afp != NULL && fread(chk_b, 1u, 8u, afp) == 8u && fclose(afp) == 0 &&
                          memcmp(chk_b, "ALIASOK!", 8u) == 0,
                      "p2vec: temp-pattern destination contains exact committed bytes");
                (void)unlink(full_a);
            }
            close(epfd2);
        }
    }

    /* 4c. Staging directory fsync failure cleanup (Sol #17): inject ADM_FAULT_DIR_FLUSH on vec_staging -> ADM_ERR_IO! */
    {
        adm_shell_store(sh)->faults.fail_op = ADM_FAULT_DIR_FLUSH;
        adm_shell_store(sh)->faults.fail_match_name = "vec_staging";
        adm_shell_store(sh)->faults.fail_countdown = 0;
        adm_shell_store(sh)->faults.fail_once = true;
        CHECK(adm_db_vec_reopen_file(db, 14, 1, exp_path, 4194304u, ADM_VEC_IMPORT_COPY_ON_MUTABLE,
                                     &live_c, &shard_c) == ADM_ERR_IO,
              "p2vec: staging dir fsync failure aborts with ADM_ERR_IO");
        adm_shell_store(sh)->faults.fail_op = ADM_FAULT_NONE;
        adm_shell_store(sh)->faults.fail_match_name = NULL;
    }

    /* 4d. Missing-SID rebuild returns ADM_ERR_NOT_FOUND (Sol #14), and barrier-controlled concurrent
     *     adm_db_vec_reopen_file vs raw act=27 short-buffer race leaks 0 mapped slots (Opus M4; Sol #15)! */
    CHECK(adm_db_vec_rebuild(db, 999, &reb_sh, &reb_live) == ADM_ERR_NOT_FOUND,
          "p2vec: missing-sid adm_db_vec_rebuild returns ADM_ERR_NOT_FOUND");
    {
        Buf b27, m27;
        buf_init(&b27, 64u);
        buf_init(&m27, 64u);
        mv_list(&b27, 2u);
        mv_int(&b27, 27);
        mv_int(&b27, 12);
        finish_admq(&m27, 70u, &b27);
        uint32_t m_pre_race = adm_db_mapped_segment_count(db);
        for (int iter = 0; iter < 6; iter++) {
            struct P2VecRaceCtx rctx;
            memset(&rctx, 0, sizeof(rctx));
            rctx.db = db;
            rctx.path = exp_path;
            rctx.raw27 = m27.data;
            rctx.raw27_len = m27.len;
            pthread_mutex_init(&rctx.mu, NULL);
            pthread_cond_init(&rctx.cv, NULL);
            pthread_t t_a, t_b;
            CHECK(pthread_create(&t_a, NULL, p2vec_race_reopen_fn, &rctx) == 0 &&
                      pthread_create(&t_b, NULL, p2vec_race_raw27_fn, &rctx) == 0,
                  "p2vec: spawn barrier race threads");
            pthread_mutex_lock(&rctx.mu);
            while (rctx.ready < 2) pthread_cond_wait(&rctx.cv, &rctx.mu);
            rctx.go = 1;
            pthread_cond_broadcast(&rctx.cv);
            pthread_mutex_unlock(&rctx.mu);
            pthread_join(t_a, NULL);
            pthread_join(t_b, NULL);
            pthread_cond_destroy(&rctx.cv);
            pthread_mutex_destroy(&rctx.mu);
            /* Either reopen won op_mu first (rc_reopen == ADM_OK, rc_raw == ADM_ERR_BAD_ARG blocked by
             * op_mu guard), OR raw act=27 won first with short buf (rc_raw == ADM_ERR_CAPACITY_EXCEEDED
             * leaving slot PENDING -> rc_reopen == ADM_ERR_LOCKED with 0 leaked mappings)! */
            if (rctx.rc_raw == ADM_ERR_CAPACITY_EXCEEDED) {
                size_t dlen2 = 0u;
                (void)adm_db_read_response(db, resp, 262144u, &dlen2);
            }
            CHECK((rctx.rc_reopen == ADM_OK && rctx.rc_raw == ADM_ERR_BAD_ARG) ||
                      (rctx.rc_raw == ADM_ERR_CAPACITY_EXCEEDED &&
                       (rctx.rc_reopen == ADM_ERR_LOCKED || rctx.rc_reopen == ADM_OK)),
                  "p2vec-race: concurrent reopen and short-buf act=27 cleanly serialized");
            if (rctx.rc_reopen == ADM_OK) {
                CHECK(adm_db_mapped_segment_count(db) == m_pre_race + 1u,
                      "p2vec-race: mapped count exact after concurrent reopen");
                CHECK(adm_db_vec_drop(db, 12) == ADM_OK && adm_db_mapped_segment_count(db) == m_pre_race,
                      "p2vec-race: drop cleanly revoked mapping with 0 leaks");
            } else {
                CHECK(adm_db_mapped_segment_count(db) == m_pre_race,
                      "p2vec-race: pending-rejected reopen leaked 0 mapped slots");
            }
        }
        buf_free(&b27);
        buf_free(&m27);
    }

    /* 5. Close DB, plant crash orphan inside vec_staging/, verify writable reopen sweeps ONLY vec_staging/! */
    CHECK(adm_db_close(db) == ADM_OK, "p2vec: close writable db");
    char stg_dir[900], orphan_file[960];
    snprintf(stg_dir, sizeof(stg_dir), "%s/vec_staging", ed_dir);
    (void)mkdir(stg_dir, 0700);
    snprintf(orphan_file, sizeof(orphan_file), "%s/imp-999-9.admh", stg_dir);
    FILE *ofp = fopen(orphan_file, "wb");
    CHECK(ofp != NULL && fwrite("ORPHAN", 1u, 6u, ofp) == 6u && fclose(ofp) == 0, "p2vec: plant vec_staging orphan");

    /* 6. Read-only open: COPY_ON_MUTABLE rejected, INPLACE_IMMUTABLE + OP-VECTOR-SEARCH + drop SUCCEED! */
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
    AdmDbHandle *db_ro = NULL;
    CHECK(adm_db_open(sh, "p2_vec_db", 0, &db_ro, &writable, &degraded) == ADM_OK && writable == 0,
          "p2vec: open read-only db");
    CHECK(adm_db_vec_reopen_file(db_ro, 7, 1, exp_path, 4194304u, ADM_VEC_IMPORT_COPY_ON_MUTABLE,
                                 &live_c, &shard_c) == ADM_ERR_BAD_ARG,
          "p2vec: COPY_ON_MUTABLE rejected on read-only handle");
    CHECK(adm_db_vec_reopen_file(db_ro, 7, 1, exp_path, 4194304u, ADM_VEC_IMPORT_INPLACE_IMMUTABLE,
                                 &live_c, &shard_c) == ADM_OK && live_c == 2 && shard_c == 1,
          "p2vec: INPLACE_IMMUTABLE succeeds on read-only handle");
    CHECK(adm_db_vec_rebuild(db_ro, 7, &reb_sh, &reb_live) == ADM_ERR_BAD_ARG,
          "p2vec: adm_db_vec_rebuild on read-only handle returns ADM_ERR_BAD_ARG (Sol #14)");
    CHECK(vec_search_top1(db_ro, 7, 0.95, 0.05, resp, 262144u, &top1) && top1 == 10,
          "p2vec: OP-VECTOR-SEARCH succeeds on read-only handle");
    CHECK(adm_db_vec_drop(db_ro, 7) == ADM_OK, "p2vec: drop succeeds on read-only handle");
    CHECK(adm_db_close(db_ro) == ADM_OK, "p2vec: close read-only db");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    /* 7. Writable reopen sweeps vec_staging/ orphan while preserving caller's ext_dir/imp-1-7.admh! */
    AdmOpenOpts opts_nommap;
    memset(&opts_nommap, 0, sizeof(opts_nommap));
    opts_nommap.require_writable = 1;
    opts_nommap.mmap_override = 2; /* Also test heap-attachment fallback (mmap_override=2)! */
    AdmDbHandle *db_hm = NULL;
    CHECK(adm_db_open_with_opts(sh, "p2_vec_db", &opts_nommap, &db_hm, &writable, &degraded) == ADM_OK,
          "p2vec: open writable with mmap_override=2");
    CHECK(stat(orphan_file, &st_keep) != 0 && errno == ENOENT,
          "p2vec: writable open under exclusive flock swept vec_staging orphan");
    CHECK(stat(exp_path, &st_keep) == 0,
          "p2vec: caller file with matching basename imp-1-7.admh outside vec_staging NEVER swept");
    CHECK(adm_db_vec_reopen_file(db_hm, 8, 1, exp_path, 4194304u, ADM_VEC_IMPORT_INPLACE_IMMUTABLE,
                                 &live_c, &shard_c) == ADM_OK && live_c == 2 && shard_c == 1,
          "p2vec: heap-attachment fallback (mmap_override=2) succeeds");
    CHECK(adm_db_mapped_segment_count(db_hm) == 0u, "p2vec: mmap_override=2 holds 0 mapped segments");
    CHECK(vec_search_top1(db_hm, 8, 0.05, 0.95, resp, 262144u, &top1) && top1 == 20,
          "p2vec: search on heap-attachment fallback returns pk=20");
    /* Verify heap-fallback aggregate budget releases cleanly on drop and close (Sol #4). */
    uint64_t res_with_heap = adm_shell_reserved_bytes(sh);
    CHECK(adm_db_vec_drop(db_hm, 8) == ADM_OK, "p2vec: drop heap-fallback sid=8");
    CHECK(adm_shell_reserved_bytes(sh) < res_with_heap,
          "p2vec: heap-fallback reserved bytes released on drop (Sol #4)");
    CHECK(adm_db_close(db_hm) == ADM_OK, "p2vec: close heap-fallback db");

    /* 8. Explicit [SKIP] reporting for platform-only live device checks (Opus M4). */
#if !defined(__ANDROID__)
    printf("[SKIP] p2vec Android getFilesDir() live device check: non-Android host\n");
#endif
#if !defined(__APPLE__)
    printf("[SKIP] p2vec iOS Simulator Documents & case-insensitive APFS check: non-Apple host\n");
#endif

    CHECK(adm_db_destroy(sh, "p2_vec_db") == ADM_OK, "p2vec: destroy p2_vec_db (incl vec_staging)");
    free(resp);
    buf_free(&body);
    buf_free(&msg);
}

typedef struct BusyThreadArg {
    AdmDbHandle *db;
    int32_t rc;
} BusyThreadArg;

static void *run_ckpt_thread(void *varg) {
    BusyThreadArg *a = (BusyThreadArg *)varg;
    uint8_t *rb = (uint8_t *)malloc(262144u);
    size_t rl = 0u;
    a->rc = adm_db_maintain_checkpoint(a->db, rb, 262144u, &rl);
    free(rb);
    return NULL;
}

static void build_create_sync_table_p2(Buf *msg, const char *tbl_name, int64_t replica_id, const uint8_t salt[8]) {
    Buf body;
    buf_init(&body, 2048u);
    mv_list(&body, 9u);
    mv_list(&body, 1u);
      mv_list(&body, 7u);
      mv_int(&body, 1);
      mv_str(&body, tbl_name);
      mv_int(&body, 1);
      mv_str(&body, "id");
      mv_int(&body, 1); /* sync_granularity = cell */
      mv_int(&body, 0);
      mv_list(&body, 3u);
        mv_list(&body, 9u); mv_int(&body, 1); mv_str(&body, "id"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 2); mv_str(&body, "title"); mv_int(&body, 3);
        mv_bool(&body, false); mv_bool(&body, true); mv_int(&body, 256);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
        mv_list(&body, 9u); mv_int(&body, 3); mv_str(&body, "rank"); mv_int(&body, 0);
        mv_bool(&body, false); mv_bool(&body, false); mv_int(&body, 0);
        mv_bool(&body, false); mv_int(&body, 0); mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_FULL);
    mv_int(&body, ADM_DUR_CLASS_POWER);
    mv_int(&body, INT64_C(8) * 1024 * 1024);
    mv_int(&body, replica_id);
    mv_int(&body, 1);
    mv_bytes(&body, salt, 8u);
    mv_int(&body, 1);
    finish_admq(msg, 1u, &body);
    buf_free(&body);
}

static void run_r2_p2_adms_v2_tests(AdmShell *sh) {
    Buf body, msg;
    buf_init(&body, 65536u);
    buf_init(&msg, 65536u);
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;

    /* 1. Create DUR-MODE-FULL DB, write 300 ~512B rows (~160 KiB -> >=3 64KiB blocks). */
    const uint8_t salt[8] = {41, 42, 43, 44, 45, 46, 47, 48};
    build_create_3col_table(&msg, "items", salt);
    CHECK(adm_db_create(sh, "r2_p2_v2_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                        msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
          "P2: create r2_p2_v2_db");

    /* 2. AdmOpenOptsV2 ABI validation: bad struct_size, bad abi_version, bad open_verify, bad seg_format. */
    AdmOpenOptsV2 bad_v2;
    memset(&bad_v2, 0, sizeof(bad_v2));
    AdmDbHandle *db_bad = NULL;
    int32_t w = 0, d = 0;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &bad_v2, &db_bad, &w, &d) == ADM_ERR_BAD_ARG,
          "P2: AdmOpenOptsV2 rejects struct_size==0");
    bad_v2.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    bad_v2.abi_version = 99u;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &bad_v2, &db_bad, &w, &d) == ADM_ERR_BAD_ARG,
          "P2: AdmOpenOptsV2 rejects bad abi_version");
    bad_v2.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    bad_v2.open_verify = 9;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &bad_v2, &db_bad, &w, &d) == ADM_ERR_BAD_ARG,
          "P2: AdmOpenOptsV2 rejects bad open_verify");
    bad_v2.open_verify = 0;
    bad_v2.seg_format_override = 7;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &bad_v2, &db_bad, &w, &d) == ADM_ERR_BAD_ARG,
          "P2: AdmOpenOptsV2 rejects bad seg_format_override");

    /* 3. Open via AdmOpenOptsV2 (writable, mmap=1), verify raw act==30 blocked, switch seg_format -> 2,
     *    write 300 rows, checkpoint ADMS v2! */
    AdmOpenOptsV2 opts_w;
    memset(&opts_w, 0, sizeof(opts_w));
    opts_w.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    opts_w.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    opts_w.require_writable = 1;
    opts_w.mmap_override = 1;
    AdmDbHandle *db = NULL;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &opts_w, &db, &w, &d) == ADM_OK && db != NULL,
          "P2: adm_db_open_with_opts2 writable open succeeds");

    body.len = 0u;
    mv_list(&body, 3u);
    mv_int(&body, 30); mv_int(&body, 2); mv_int(&body, INT64_C(64) * 1024 * 1024);
    finish_admq(&msg, 70u, &body);
    CHECK(adm_db_exec_raw(db, msg.data, msg.len, resp, 262144u, &rlen) == ADM_ERR_BAD_ARG,
          "P2: adm_db_exec_raw unconditionally blocks OP-MAINTAIN act == 30");

    CHECK(adm_db_set_seg_format(db, 2) == ADM_OK, "P2: adm_db_set_seg_format(2) succeeds");
    CHECK(adm_db_set_seg_format(db, 9) == ADM_ERR_BAD_ARG, "P2: adm_db_set_seg_format(9) fails bad arg");

    char pad[513];
    memset(pad, 'q', 512u);
    pad[512] = '\0';
    for (int64_t b0 = 1; b0 <= 300; b0 += 100) {
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 100u);
        for (int64_t k = b0; k < b0 + 100; k++) {
            mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
            mv_list(&body, 2u); mv_int(&body, k);
            mv_list(&body, 3u); mv_int(&body, k); mv_str(&body, pad); mv_int(&body, k * 3);
        }
        mv_int(&body, INT64_C(64) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 0, resp, 262144u, &rlen) == ADM_OK,
              "P2: write 100-row batch");
    }
    uint64_t fl = 0u;
    CHECK(adm_db_flush(db, &fl) == ADM_OK, "P2: flush before ADMS v2 checkpoint");

    /* 4. Barrier-controlled mid-flight checkpoint test: pause checkpoint mid-flight and call
     *    adm_db_set_seg_format(1) from another thread -> MUST immediately return ADM_ERR_BUSY! */
    CkptTamperCtx bctx;
    memset(&bctx, 0, sizeof(bctx));
    bctx.mode = 4;
    pthread_mutex_init(&bctx.mu, NULL);
    pthread_cond_init(&bctx.cv, NULL);
    adm_test_set_ckpt_post_flush_hook(ckpt_tamper_hook, &bctx);

    BusyThreadArg targ = { db, -999 };
    pthread_t cth;
    CHECK(pthread_create(&cth, NULL, run_ckpt_thread, &targ) == 0, "P2: spawn checkpoint thread");
    pthread_mutex_lock(&bctx.mu);
    while (!bctx.entered) {
        pthread_cond_wait(&bctx.cv, &bctx.mu);
    }
    pthread_mutex_unlock(&bctx.mu);

    CHECK(adm_db_set_seg_format(db, 1) == ADM_ERR_BUSY,
          "P2: mid-flight adm_db_set_seg_format returns ADM_ERR_BUSY immediately before op_mu");

    pthread_mutex_lock(&bctx.mu);
    bctx.release = true;
    pthread_cond_signal(&bctx.cv);
    pthread_mutex_unlock(&bctx.mu);
    (void)pthread_join(cth, NULL);
    adm_test_set_ckpt_post_flush_hook(NULL, NULL);
    pthread_cond_destroy(&bctx.cv);
    pthread_mutex_destroy(&bctx.mu);
    CHECK(targ.rc == ADM_OK, "P2: paused ADMS v2 checkpoint completed cleanly");
    CHECK(adm_db_close(db) == ADM_OK, "P2: close after ADMS v2 checkpoint");

    /* 5. Reopen with ADM_OPEN_VERIFY_LAZY_BLOCK (mmap_override=1) & verify reads + ZERO MADV_WILLNEED (Opus L6)! */
    adm_test_reset_madv_counts();
    AdmOpenOptsV2 opts_lazy;
    memset(&opts_lazy, 0, sizeof(opts_lazy));
    opts_lazy.struct_size = (uint32_t)sizeof(AdmOpenOptsV2);
    opts_lazy.abi_version = ADM_OPEN_OPTS_V2_VERSION;
    opts_lazy.require_writable = 1;
    opts_lazy.mmap_override = 1;
    opts_lazy.open_verify = ADM_OPEN_VERIFY_LAZY_BLOCK;
    opts_lazy.seg_format_override = 2;
    AdmDbHandle *db_lazy = NULL;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &opts_lazy, &db_lazy, &w, &d) == ADM_OK && db_lazy != NULL,
          "P2: reopen ADMS v2 with ADM_OPEN_VERIFY_LAZY_BLOCK succeeds");
    {
        uint64_t n_norm = 0u, n_rand = 0u, n_will = 0u;
        adm_test_get_madv_counts(&n_norm, &n_rand, &n_will);
        CHECK(n_will == 0u && n_norm >= 1u,
              "P2: lazy mmap open issues ZERO MADV_WILLNEED calls and defaults to MADV_NORMAL (Opus L6)");
    }
    uint8_t pk_buf[2048];
    size_t pk_len = 0u;
    CHECK(adm_db_get_pk(db_lazy, 1, 1, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "P2: lazy-block adm_db_get_pk(1) succeeds");
    CHECK(adm_db_get_pk(db_lazy, 1, 250, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "P2: lazy-block adm_db_get_pk(250) succeeds");
    uint8_t rng_buf[16384];
    size_t rng_len = 0u;
    CHECK(adm_db_range_pk(db_lazy, 1, 10, 15, 10, rng_buf, sizeof(rng_buf), &rng_len) == ADM_OK && rng_len > 0u,
          "P2: lazy-block adm_db_range_pk(10..15) succeeds");
    CHECK(adm_db_close(db_lazy) == ADM_OK, "P2: close lazy-block db");

    /* 5b. Sol #2 end-to-end native non-mmap (heap) lazy reopen -> 3 checkpoints -> GET/RANGE/WRITE/4th ckpt! */
    AdmOpenOptsV2 opts_heap_lazy = opts_lazy;
    opts_heap_lazy.mmap_override = 2;
    AdmDbHandle *db_hl = NULL;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &opts_heap_lazy, &db_hl, &w, &d) == ADM_OK && db_hl != NULL,
          "P2: Sol #2 heap lazy reopen succeeds");
    for (int ci = 0; ci < 3; ci++) {
        CHECK(adm_db_maintain_checkpoint(db_hl, resp, 262144u, &rlen) == ADM_OK,
              "P2: Sol #2 heap lazy checkpoint succeeds");
    }
    CHECK(adm_db_get_pk(db_hl, 1, 140, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "P2: Sol #2 GET after 3 heap checkpoints succeeds (no 914)");
    CHECK(adm_db_range_pk(db_hl, 1, 1, 10, 5, rng_buf, sizeof(rng_buf), &rng_len) == ADM_OK && rng_len > 0u,
          "P2: Sol #2 RANGE after 3 heap checkpoints succeeds");
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 777);
      mv_list(&body, 3u); mv_int(&body, 777); mv_str(&body, "after3"); mv_int(&body, 7);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    CHECK(adm_db_write_raw(db_hl, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
          "P2: Sol #2 WRITE after 3 heap checkpoints succeeds");
    CHECK(adm_db_maintain_checkpoint(db_hl, resp, 262144u, &rlen) == ADM_OK,
          "P2: Sol #2 4th heap checkpoint succeeds");
    CHECK(adm_db_close(db_hl) == ADM_OK, "P2: Sol #2 close heap lazy db");

    /* 5c. Opus M4: read-only adm_db_set_seg_format returns ADM_ERR_BAD_ARG (NEVER ADM_ERR_CORRUPT)! */
    {
        AdmOpenOptsV2 opts_ro = opts_lazy;
        opts_ro.require_writable = 0;
        int64_t prev_fs = adm_shell_store(sh)->faults.override_free_space;
        adm_shell_store(sh)->faults.override_free_space = 0;
        AdmDbHandle *db_ro = NULL;
        int32_t rw_ro = 1, deg_ro = 0;
        CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &opts_ro, &db_ro, &rw_ro, &deg_ro) == ADM_OK &&
                  db_ro != NULL && rw_ro == 0,
              "P2: open read-only handle for Opus M4 check");
        adm_shell_store(sh)->faults.override_free_space = prev_fs;
        CHECK(adm_db_set_seg_format(db_ro, 1) == ADM_ERR_BAD_ARG,
              "P2: Opus M4 read-only adm_db_set_seg_format returns ADM_ERR_BAD_ARG (not CORRUPT)");
        CHECK(adm_db_close(db_ro) == ADM_OK, "P2: close read-only handle");
    }

    /* 6. Unsealed non-mmap (mmap_override=2) pre-publication 64 KiB readback fault-injection tests
     *    (payload flip, trailer-only flip, trailing byte past EOF, AND CRC-consistent bad ADRS dir!) -> 0 manifest bump! */
    AdmOpenOptsV2 opts_nommap = opts_w;
    opts_nommap.mmap_override = 2;
    opts_nommap.seg_format_override = 2;
    AdmDbHandle *db_nm = NULL;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &opts_nommap, &db_nm, &w, &d) == ADM_OK,
          "P2: open non-mmap (mmap_override=2) for readback fault-injection");
    CHECK(adm_db_set_seg_format(db_nm, 2) == ADM_OK,
          "P2: materialize deferred open-end before readback tamper generation check");
    uint64_t gen_before = 0u, gen_after = 0u;
    CHECK(adm_db_manifest_generation(db_nm, &gen_before) == ADM_OK, "P2: read manifest_gen before tamper");

    const int tamper_modes[5] = { 1, 2, 3, 5, 7 };
    for (int mi = 0; mi < 5; mi++) {
        CkptTamperCtx tctx;
        memset(&tctx, 0, sizeof(tctx));
        tctx.mode = tamper_modes[mi];
        adm_test_set_ckpt_post_flush_hook(ckpt_tamper_hook, &tctx);
        int32_t cst = adm_db_maintain_checkpoint(db_nm, resp, 262144u, &rlen);
        adm_test_set_ckpt_post_flush_hook(NULL, NULL);
        CHECK(cst == ADM_ERR_CORRUPT, "P2: non-mmap ADMS v2 readback rejects post-flush tamper / bad ADRS dir");
        CHECK(adm_db_manifest_generation(db_nm, &gen_after) == ADM_OK && gen_after == gen_before,
              "P2: failed readback publishes ZERO manifest slot");
    }
    CHECK(adm_db_maintain_checkpoint(db_nm, resp, 262144u, &rlen) == ADM_OK,
          "P2: healthy non-mmap ADMS v2 checkpoint passes 64 KiB readback");
    CHECK(adm_db_manifest_generation(db_nm, &gen_after) == ADM_OK && gen_after == gen_before + 1u,
          "P2: healthy non-mmap ADMS v2 checkpoint bumps manifest_gen");

    CHECK(adm_db_set_seg_format(db_nm, 1) == ADM_OK, "P2: switch back to ADMS v1");
    gen_before = gen_after;
    {
        CkptTamperCtx tctx;
        memset(&tctx, 0, sizeof(tctx));
        tctx.mode = 2;
        adm_test_set_ckpt_post_flush_hook(ckpt_tamper_hook, &tctx);
        CHECK(adm_db_maintain_checkpoint(db_nm, resp, 262144u, &rlen) == ADM_ERR_CORRUPT,
              "P2: non-mmap ADMS v1 readback rejects trailer-only bit flip");
        adm_test_set_ckpt_post_flush_hook(NULL, NULL);
        CHECK(adm_db_manifest_generation(db_nm, &gen_after) == ADM_OK && gen_after == gen_before,
              "P2: failed ADMS v1 readback publishes ZERO manifest slot");
    }
    CHECK(adm_db_set_seg_format(db_nm, 2) == ADM_OK, "P2: switch back to ADMS v2");
    CHECK(adm_db_maintain_checkpoint(db_nm, resp, 262144u, &rlen) == ADM_OK,
          "P2: final clean ADMS v2 checkpoint");
    {
        AdmStoreHandle *sth = adm_db_store_handle(db_nm);
        char fnames[64][64];
        size_t fcnt = 0u;
        char latest_seg[64] = {0};
        if (sth != NULL && adm_store_handle_list_engine_files(sth, fnames, 64u, &fcnt) == ADM_OK) {
            for (size_t i = 0u; i < fcnt; i++) {
                if (strncmp(fnames[i], "seg-", 4u) == 0 && strcmp(fnames[i], latest_seg) > 0) {
                    strncpy(latest_seg, fnames[i], sizeof(latest_seg) - 1u);
                }
            }
        }
        CHECK(latest_seg[0] != '\0', "P2: located latest ADMS v2 segment on disk");
        int fd = openat(sth->ed_fd, latest_seg, O_RDWR | O_CLOEXEC | O_NOFOLLOW);
        CHECK(fd >= 0, "P2: open latest segment to inject mid-block bit flip");
        if (fd >= 0) {
            uint8_t b = 0u;
            CHECK(pread(fd, &b, 1u, (off_t)(80 + 75000)) == 1, "P2: read block-1 byte");
            b ^= 0x01u;
            CHECK(pwrite(fd, &b, 1u, (off_t)(80 + 75000)) == 1, "P2: write flipped block-1 byte");
            (void)fsync(fd);
            (void)close(fd);
        }
    }
    CHECK(adm_db_close(db_nm) == ADM_OK, "P2: close before corrupted lazy reopen");

    /* 7. FULL open rejects mid-block flip upfront; LAZY_BLOCK opens, pk=1 succeeds, pk=140 returns ADM_ERR_CORRUPT
     *    and latches degraded read-only quarantine rejecting subsequent write & checkpoint! */
    AdmOpenOptsV2 opts_full = opts_lazy;
    opts_full.open_verify = ADM_OPEN_VERIFY_FULL;
    AdmDbHandle *db_f = NULL;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &opts_full, &db_f, &w, &d) == ADM_ERR_CORRUPT && db_f == NULL,
          "P2: ADM_OPEN_VERIFY_FULL rejects mid-block bit flip at open");

    AdmDbHandle *db_q = NULL;
    CHECK(adm_db_open_with_opts2(sh, "r2_p2_v2_db", &opts_lazy, &db_q, &w, &d) == ADM_OK && db_q != NULL,
          "P2: ADM_OPEN_VERIFY_LAZY_BLOCK opens with untouched mid-block flip");
    /* Sol #4 / Opus M7: short-buffer direct R1 call commits vcache; limit=1 range does NOT touch corrupt block 1! */
    {
        uint8_t tiny[2];
        size_t need = 0u;
        CHECK(adm_db_get_pk(db_q, 1, 1, tiny, sizeof(tiny), &need) == ADM_ERR_CAPACITY_EXCEEDED && need > 2u,
              "P2: direct R1 lazy short-buffer returns CAPACITY_EXCEEDED with exact length");
        CHECK(adm_db_range_pk(db_q, 1, 1, 300, 1, rng_buf, sizeof(rng_buf), &rng_len) == ADM_OK && rng_len > 0u,
              "P2: direct R1 lazy range(1..300, limit=1) stops before corrupt block 1 (no PageAll detour!)");
    }
    CHECK(adm_db_get_pk(db_q, 1, 1, pk_buf, sizeof(pk_buf), &pk_len) == ADM_OK && pk_len > 0u,
          "P2: lazy-block read from healthy block 0 succeeds");
    CHECK(adm_db_get_pk(db_q, 1, 140, pk_buf, sizeof(pk_buf), &pk_len) == ADM_ERR_CORRUPT,
          "P2: lazy-block read touching flipped block 1 returns ADM_ERR_CORRUPT");
    body.len = 0u;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
      mv_list(&body, 2u); mv_int(&body, 999);
      mv_list(&body, 3u); mv_int(&body, 999); mv_str(&body, "blocked"); mv_int(&body, 1);
    mv_int(&body, INT64_C(64) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    MvCur qcur;
    uint32_t qst = 0u;
    CHECK(adm_db_write_raw(db_q, msg.data, msg.len, 0, resp, 262144u, &rlen) == ADM_OK &&
              admr_header_ok(resp, rlen, &qst, &qcur) && qst == 914u,
          "P2: degraded quarantine rejects subsequent write with ADMR STATUS-CORRUPT (914)");
    qst = 0u;
    CHECK(adm_db_maintain_checkpoint(db_q, resp, 262144u, &rlen) == ADM_OK &&
              admr_header_ok(resp, rlen, &qst, &qcur) && qst == 914u,
          "P2: degraded quarantine rejects subsequent checkpoint with ADMR STATUS-CORRUPT (914)");
    CHECK(adm_db_close(db_q) == ADM_OK, "P2: close quarantined lazy-block handle cleanly");

    /* 8. Sol #5: ADRG register segment post-flush tamper MUST fail checkpoint & leave manifest unchanged! */
    {
        const uint8_t rg_salt[8] = {51, 52, 53, 54, 55, 56, 57, 58};
        build_create_sync_table_p2(&msg, "sync_notes", 2001, rg_salt);
        CHECK(adm_db_create(sh, "r2_p2_adrg_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                            msg.data, msg.len, resp, 262144u, &rlen) == ADM_OK,
              "P2: Sol #5 create synced ADRG test DB");
        AdmDbHandle *db_rg = NULL;
        CHECK(adm_db_open_with_opts2(sh, "r2_p2_adrg_db", &opts_w, &db_rg, &w, &d) == ADM_OK && db_rg != NULL,
              "P2: Sol #5 open synced ADRG test DB");
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
          mv_list(&body, 3u); mv_int(&body, 1); mv_int(&body, 1);
          mv_list(&body, 2u); mv_int(&body, 1);
          mv_list(&body, 3u); mv_int(&body, 1); mv_str(&body, "synced-val"); mv_int(&body, 7);
        mv_int(&body, INT64_C(32) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(db_rg, msg.data, msg.len, 1, resp, 262144u, &rlen) == ADM_OK,
              "P2: Sol #5 write synced row");
        uint64_t rg_gen0 = 0u, rg_gen1 = 0u;
        CHECK(adm_db_manifest_generation(db_rg, &rg_gen0) == ADM_OK, "P2: Sol #5 read manifest_gen before ADRG tamper");
        CkptTamperCtx rg_ctx;
        memset(&rg_ctx, 0, sizeof(rg_ctx));
        rg_ctx.mode = 6; /* Tamper ONLY seg-*-2.adms (ADRG)! */
        adm_test_set_ckpt_post_flush_hook(ckpt_tamper_hook, &rg_ctx);
        CHECK(adm_db_maintain_checkpoint(db_rg, resp, 262144u, &rlen) == ADM_ERR_CORRUPT,
              "P2: Sol #5 tampered ADRG register segment rejected BEFORE OP-WRITTEN & manifest");
        adm_test_set_ckpt_post_flush_hook(NULL, NULL);
        CHECK(adm_db_manifest_generation(db_rg, &rg_gen1) == ADM_OK && rg_gen1 == rg_gen0,
              "P2: Sol #5 tampered ADRG leaves manifest slots unchanged");
        CHECK(adm_db_maintain_checkpoint(db_rg, resp, 262144u, &rlen) == ADM_OK,
              "P2: Sol #5 clean synced checkpoint with ADRG succeeds");
        CHECK(adm_db_close(db_rg) == ADM_OK, "P2: Sol #5 close ADRG test DB");
        CHECK(adm_db_destroy(sh, "r2_p2_adrg_db") == ADM_OK, "P2: Sol #5 destroy ADRG test DB");
    }

    CHECK(adm_db_destroy(sh, "r2_p2_v2_db") == ADM_OK, "P2: destroy r2_p2_v2_db");
    free(resp);
    buf_free(&body);
    buf_free(&msg);
}

int main(int argc, char **argv) {
    /* Optional mode: --expect-reject <container_dir> <db_name> */
    if (argc == 4 && strcmp(argv[1], "--expect-reject") == 0) {
        const char *cdir = argv[2];
        const char *dbname = argv[3];
        char root[512];
        snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", cdir);

        AdmConfig cfg;
        memset(&cfg, 0, sizeof(cfg));
        cfg.root_dir = root;
        cfg.container_dir = cdir;
        AdmShell *sh = NULL;
        CHECK(adm_shell_create(&cfg, &sh) == ADM_OK, "reject-check: shell_create");
        CHECK(adm_db_profile_level(sh) == 1, "reject-check: profile_core_native level == 1");
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        int32_t rc = adm_db_open(sh, dbname, 1, &db, &w, &d);
        CHECK(rc == ADM_ERR_UNSUPPORTED_PLATFORM && db == NULL,
              "profile_core_native fails closed with unsupported-profile on search-indexed DB");
        CHECK(adm_shell_reserved_slots(sh) == 0u && adm_shell_reserved_bytes(sh) == 0u,
              "reject-check: open failure released all reservations");
        CHECK(adm_shell_destroy(sh) == ADM_OK, "reject-check: shell_destroy");

        if (g_fails != 0) {
            fprintf(stderr, "[FAIL] c_core_integration_test(reject): %d/%d checks failed\n", g_fails, g_checks);
            return 1;
        }
        printf("[PASS] c_core_integration_test(profile_core_rejects_search) (%d checks, 0 failures)\n", g_checks);
        return 0;
    }

    bool keep_root = (argc == 3 && strcmp(argv[1], "--keep-root") == 0);
    char tmpdir_buf[] = "/tmp/adm_int_XXXXXX";
    const char *tmpdir = NULL;
    if (keep_root) {
        tmpdir = argv[2];
    } else {
        if (mkdtemp(tmpdir_buf) == NULL) {
            fprintf(stderr, "[FAIL] mkdtemp failed\n");
            return 1;
        }
        tmpdir = tmpdir_buf;
    }

    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = tmpdir;

    /* Test adm_shell_create_direct and serve-loop vector fallback in fresh pre-init child processes
     * (alien_lib_shutdown is one-shot per process). */
    if (!keep_root) {
        pid_t dpid = fork();
        if (dpid == 0) {
            g_fails = 0;
            g_checks = 0;
            run_direct_shell_test(&cfg);
            _exit((g_fails == 0) ? 0 : 1);
        }
        int dwst = 0;
        CHECK(dpid > 0 && waitpid(dpid, &dwst, 0) == dpid && WIFEXITED(dwst) && WEXITSTATUS(dwst) == 0,
              "direct R1 shell child suite passed");

        if (adm_profile_level() >= 3) {
            pid_t spid = fork();
            if (spid == 0) {
                g_fails = 0;
                g_checks = 0;
                run_p2vec_serve_loop_child(tmpdir);
                _exit((g_fails == 0) ? 0 : 1);
            }
            int swst = 0;
            CHECK(spid > 0 && waitpid(spid, &swst, 0) == spid && WIFEXITED(swst) && WEXITSTATUS(swst) == 0,
                  "p2vec: serve-loop shell heap fallback child suite passed (Sol #7)");
        }
    }

    AdmShell *sh = NULL;
    CHECK(adm_shell_create(&cfg, &sh) == ADM_OK, "real native shell_create");
    int32_t prof = adm_db_profile_level(sh);
    CHECK(prof >= 1 && prof <= 3, "valid profile level 1..3");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    const char *prof_name = (prof == 1) ? "core" : ((prof == 2) ? "search" : "full");
#ifdef ADM_HAS_SEAL
    if (argc == 2 && strcmp(argv[1], "--seal-only") == 0) {
        run_sealed_e2e_tests(sh, root);
    } else
#endif
    if (prof == 1) {
        run_core_tests(sh, root, tmpdir);
        run_r2_mmap_tests(sh);
        run_r2_p2_adms_v2_tests(sh);
#ifdef ADM_HAS_SEAL
        run_sealed_e2e_tests(sh, root);
#endif
    } else if (prof == 2) {
        run_search_tests(sh, root, "search_e2e_db", keep_root);
    } else {
        run_full_tests(sh);
        run_search_deferred_admf_test(sh, root, "full_c1_defopen_db");
        run_r2_p2_vector_host_tests(sh, root, tmpdir);
    }

    CHECK(adm_shell_destroy(sh) == ADM_OK, "adm_shell_destroy ok after all DBs closed");
    if (!keep_root) {
        rm_rf_dir(tmpdir);
    }

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] c_core_integration_test(%s): %d/%d checks failed\n", prof_name, g_fails, g_checks);
        return 1;
    }
    printf("[PASS] c_core_integration_test(%s) (%d checks, 0 failures)\n", prof_name, g_checks);
    return 0;
}
