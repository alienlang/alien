/*
 * AlienDB Mobile Native C11 Core: End-to-End Engine Integration & Multi-Process
 * fork()/SIGKILL flock Exclusion + Crash-Recovery Test.
 *
 * Links ext/db_mobile/core/{adm_crc32c,adm_store_posix,adm_core}.c directly with
 * compiled lib/db_mobile/profile_core_native.o.
 *
 * Verifies that public adm_db_create and adm_db_open perform the FULL engine
 * OP-CREATE and bounded OP-OPEN-SELECT..OP-OPEN-END..OP-MANIFEST-PUBLISHED
 * recovery protocols internally (zero manual handshake in caller code), plus
 * undersized-buffer adm_db_exec_raw -> adm_db_read_response recovery and
 * fork()/SIGKILL cross-process flock exclusion.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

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
    b->len = 0;
    b->cap = cap;
}

static void buf_free(Buf *b) {
    free(b->data);
    b->data = NULL;
    b->len = 0;
    b->cap = 0;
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

static void mv_bool(Buf *b, bool v) { buf_u8(b, v ? 2u : 1u); }
static void mv_int(Buf *b, int64_t v) { buf_u8(b, 3u); buf_i64(b, v); }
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
    msg->len = 0;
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
    cur->pos = 0;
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

static void rm_rf_dir(const char *path) {
    char cmd[1200];
    snprintf(cmd, sizeof(cmd), "rm -rf '%s'", path);
    int r = system(cmd);
    (void)r;
}

int main(void) {
    char tmpdir[] = "/tmp/adm_int_XXXXXX";
    if (mkdtemp(tmpdir) == NULL) {
        fprintf(stderr, "[FAIL] mkdtemp failed\n");
        return 1;
    }
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = tmpdir;
    AdmShell *sh = NULL;
    CHECK(adm_shell_create(&cfg, &sh) == ADM_OK, "real native shell_create");
    CHECK(adm_db_profile_level(sh) == 1, "real profile_core_native level == 1");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0;
    Buf body, msg;
    buf_init(&body, 4096u);
    buf_init(&msg, 4096u);

    /* Build OP-CREATE (op=1) request and call public adm_db_create directly (no scratch DB!). */
    uint8_t salt1[8];
    CHECK(adm_shell_random_bytes(salt1, sizeof(salt1)) == ADM_OK, "random salt");
    mv_list(&body, 9u);
    mv_list(&body, 1u); /* 1 table: items */
      mv_list(&body, 7u);
      mv_int(&body, 1);         /* tid=1 */
      mv_str(&body, "items");   /* name */
      mv_int(&body, 1);         /* version */
      mv_str(&body, "id");      /* pk_col */
      mv_int(&body, 0);         /* sync_gran = local */
      mv_int(&body, 0);         /* extra_local_structs */
      mv_list(&body, 2u);       /* 2 columns: id(i64), title(str) */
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

    /* Open real_e2e_db via public adm_db_open ONLY (no manual handshake!). */
    AdmDbHandle *db = NULL;
    int32_t writable = 0, degraded = 0;
    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_OK,
          "public adm_db_open completes full recovery internally");
    CHECK(db != NULL && writable == 1 && degraded == 0, "opened handle is writable and not degraded");

    /* Shell destruction MUST fail with ADM_ERR_LOCKED while db is still open (M3). */
    CHECK(adm_shell_destroy(sh) == ADM_ERR_LOCKED, "adm_shell_destroy rejects while DB open");

    /* Immediately issue OP-WRITE (op=16): [[[1(insert), tid=1, [pk=42, [42, "hello-native-core"]]]], free=100MiB] */
    body.len = 0;
    mv_list(&body, 2u);
    mv_list(&body, 1u);
      mv_list(&body, 3u);
      mv_int(&body, 1); /* insert */
      mv_int(&body, 1); /* tid */
      mv_list(&body, 2u);
        mv_int(&body, 42);
        mv_list(&body, 2u);
          mv_int(&body, 42);
          mv_str(&body, "hello-native-core");
    mv_int(&body, INT64_C(100) * 1024 * 1024);

    MvCur cur;
    uint32_t cnt = 0;
    CHECK(exec_ok(db, 16u, &body, resp, 262144u, &rlen, &cur), "real engine OP-WRITE immediately after adm_db_open");

    int64_t lsn = 0;
    const uint8_t *frame_p = NULL;
    size_t frame_n = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 4u && mv_rd_int(&cur, &lsn) &&
              mv_rd_bytes_or_str(&cur, 6u, &frame_p, &frame_n) && lsn >= 1 && frame_n > 0u,
          "decode OP-WRITE lsn & frame");

    /* Append frame to log-2.adml (active log after open #1) and flush! */
    AdmStoreHandle *dh = adm_db_store_handle(db);
    uint64_t fl_lsn = 0;
    CHECK(adm_store_handle_append_log(dh, 2u, (uint64_t)lsn, frame_p, frame_n) == ADM_OK, "append log-2");
    CHECK(adm_store_handle_flush_log(dh, 2u, &fl_lsn) == ADM_OK && fl_lsn == (uint64_t)lsn, "flush log-2");

    /* OP-PERSISTED (op=64) & OP-FLUSHED (op=65). */
    body.len = 0; mv_list(&body, 1u); mv_int(&body, lsn);
    CHECK(exec_ok(db, 64u, &body, resp, 262144u, &rlen, &cur), "real engine OP-PERSISTED");
    CHECK(exec_ok(db, 65u, &body, resp, 262144u, &rlen, &cur), "real engine OP-FLUSHED");

    /* Test undersized response buffer on OP-GET -> CAPACITY_EXCEEDED -> adm_db_read_response drains cleanly! */
    body.len = 0; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    finish_admq(&msg, 18u, &body);
    uint8_t tiny[8];
    size_t need_len = 0;
    CHECK(adm_db_exec_raw(db, msg.data, msg.len, tiny, sizeof(tiny), &need_len) == ADM_ERR_CAPACITY_EXCEEDED &&
              need_len >= ADM_ADMP_MIN_BYTES,
          "undersized resp_cap returns CAPACITY_EXCEEDED with exact needed length");
    size_t drained_len = 0;
    CHECK(adm_db_read_response(db, resp, 262144u, &drained_len) == ADM_OK && drained_len == need_len,
          "adm_db_read_response drains pending response cleanly without wedging slot");
    uint32_t st_code = 999u;
    bool found = false;
    CHECK(admr_header_ok(resp, drained_len, &st_code, &cur) && st_code == 0u &&
              mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found,
          "row 42 decoded from drained response");

    /* Close and reopen real_e2e_db from disk via public adm_db_open ONLY! */
    CHECK(adm_db_close(db) == ADM_OK, "close real_e2e_db");
    db = NULL;
    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_OK,
          "reopen real_e2e_db completes log-2 replay internally");
    CHECK(writable == 1 && degraded == 0, "reopened handle writable");

    body.len = 0; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "real engine OP-GET #2 after reopen");
    found = false;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found,
          "row 42 survived close & public adm_db_open reopen");
    CHECK(adm_db_close(db) == ADM_OK, "close reopened real_e2e_db");

    /* Part B: Real multi-process fork() / kill(SIGKILL) cross-process flock exclusion & crash recovery! */
    int pfd[2];
    CHECK(pipe(pfd) == 0, "pipe for fork sync");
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
    char ready = 0;
    CHECK(read(pfd[0], &ready, 1u) == 1 && ready == 'R', "child acquired cross-process flock");
    close(pfd[0]);

    /* Parent MUST receive ADM_ERR_LOCKED while child holds flock! */
    AdmDbHandle *locked_db = NULL;
    CHECK(adm_db_open(sh, "real_e2e_db", 1, &locked_db, &writable, &degraded) == ADM_ERR_LOCKED,
          "cross-process flock blocks parent open with ADM_ERR_LOCKED");

    /* SIGKILL child -> kernel releases flock -> parent opens & recovers cleanly via public adm_db_open! */
    CHECK(kill(pid, SIGKILL) == 0, "SIGKILL child");
    int wstatus = 0;
    CHECK(waitpid(pid, &wstatus, 0) == pid && WIFSIGNALED(wstatus) && WTERMSIG(wstatus) == SIGKILL,
          "child killed by SIGKILL");

    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_OK,
          "parent opens & recovers after SIGKILL");
    body.len = 0; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "row 42 readable after SIGKILL recovery");
    CHECK(adm_db_close(db) == ADM_OK, "close after SIGKILL recovery");

    /* Destroy real_e2e_db -> subsequent open returns ADM_ERR_NOT_FOUND. */
    CHECK(adm_db_destroy(sh, "real_e2e_db") == ADM_OK, "destroy real_e2e_db");
    CHECK(adm_db_open(sh, "real_e2e_db", 1, &db, &writable, &degraded) == ADM_ERR_NOT_FOUND,
          "open after destroy -> NOT_FOUND");

    buf_free(&body);
    buf_free(&msg);
    free(resp);
    CHECK(adm_shell_destroy(sh) == ADM_OK, "adm_shell_destroy ok after all DBs closed");
    rm_rf_dir(tmpdir);

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] c_core_integration_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] c_core_integration_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
