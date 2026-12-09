/*
 * AlienDB Mobile Native C11 Core: End-to-End Engine Integration & Multi-Process
 * fork()/SIGKILL flock Exclusion + Crash-Recovery Test.
 *
 * Links ext/db_mobile/core/{adm_crc32c,adm_store_posix,adm_core}.c directly with
 * compiled lib/db_mobile/profile_core_native.o.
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

static bool mv_skip(MvCur *c) {
    if (c->pos >= c->len) return false;
    uint8_t tag = c->p[c->pos++];
    if (tag == 0u || tag == 1u || tag == 2u) return true;
    if (tag == 3u || tag == 4u) {
        if (c->pos + 8u > c->len) return false;
        c->pos += 8u;
        return true;
    }
    if (tag == 5u || tag == 6u) {
        if (c->pos + 4u > c->len) return false;
        uint32_t n = adm_get_le32(c->p + c->pos);
        c->pos += 4u;
        if (c->pos + n > c->len) return false;
        c->pos += n;
        return true;
    }
    if (tag == 7u) {
        if (c->pos + 4u > c->len) return false;
        uint32_t cnt = adm_get_le32(c->p + c->pos);
        c->pos += 4u;
        for (uint32_t i = 0; i < cnt; i++) {
            if (!mv_skip(c)) return false;
        }
        return true;
    }
    return false;
}

static bool exec_ok(AdmDb *db, uint32_t op, const Buf *body, uint8_t *resp, size_t rcap,
                    size_t *rlen, MvCur *cur) {
    Buf msg;
    buf_init(&msg, body->len + 32u);
    finish_admq(&msg, op, body);
    AdmStatus st = adm_db_exec_raw(db, msg.data, msg.len, resp, rcap, rlen);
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

/* Complete full OP-OPEN-SELECT -> OP-OPEN-BEGIN -> OP-INSPECT -> OP-LOAD -> OP-OPEN-END -> OP-MANIFEST-PUBLISHED. */
static bool run_open_handshake(AdmDb *db, uint64_t next_log_seq, uint8_t *resp, size_t rcap) {
    AdmStoreHandle *h = adm_db_store_handle(db);
    uint8_t *s0 = (uint8_t *)calloc(1u, ADM_ADMN_SLOT_BYTES);
    uint8_t *s1 = (uint8_t *)calloc(1u, ADM_ADMN_SLOT_BYTES);
    size_t n0 = 0, n1 = 0;
    (void)adm_store_handle_read_file(h, "manifest.0", 0u, s0, ADM_ADMN_SLOT_BYTES, &n0);
    (void)adm_store_handle_read_file(h, "manifest.1", 0u, s1, ADM_ADMN_SLOT_BYTES, &n1);

    Buf body;
    buf_init(&body, 140000u);
    MvCur cur;
    size_t rlen = 0;

    /* 1. OP-OPEN-SELECT (op=2): [slot0, slot1] */
    mv_list(&body, 2u);
    mv_bytes(&body, s0, n0);
    mv_bytes(&body, s1, n1);
    free(s0);
    free(s1);
    if (!exec_ok(db, 2u, &body, resp, rcap, &rlen, &cur)) { buf_free(&body); return false; }

    /* 2. OP-OPEN-BEGIN (op=3): [exp_sv=1, req_w=true, adp_w=true, adp_cls=2, free=100MiB, gc=0, hid=1] */
    body.len = 0;
    mv_list(&body, 7u);
    mv_int(&body, 1);
    mv_bool(&body, true);
    mv_bool(&body, h->writable);
    mv_int(&body, 2);
    mv_int(&body, INT64_C(100) * 1024 * 1024);
    mv_int(&body, 0);
    mv_int(&body, 1);
    if (!exec_ok(db, 3u, &body, resp, rcap, &rlen, &cur)) { buf_free(&body); return false; }

    /* 3. OP-INSPECT (op=4): [dir_files, [], 64] */
    char fnames[64][64];
    size_t fcnt = 0;
    if (adm_store_handle_list_engine_files(h, fnames, 64u, &fcnt) != ADM_OK) { buf_free(&body); return false; }
    body.len = 0;
    mv_list(&body, 3u);
    mv_list(&body, (uint32_t)fcnt);
    for (size_t i = 0; i < fcnt; i++) mv_str(&body, fnames[i]);
    mv_list(&body, 0u);
    mv_int(&body, 64);
    if (!exec_ok(db, 4u, &body, resp, rcap, &rlen, &cur)) { buf_free(&body); return false; }

    /* Parse req_files (index 3 of OP-INSPECT response list of 6). */
    uint32_t cnt = 0;
    if (!mv_rd_list(&cur, &cnt) || cnt != 6u) { buf_free(&body); return false; }
    mv_skip(&cur); mv_skip(&cur); mv_skip(&cur);
    uint32_t req_cnt = 0;
    if (!mv_rd_list(&cur, &req_cnt)) { buf_free(&body); return false; }
    char req_files[32][64];
    for (uint32_t i = 0; i < req_cnt && i < 32u; i++) {
        const uint8_t *sp = NULL; size_t sn = 0;
        if (!mv_rd_bytes_or_str(&cur, 5u, &sp, &sn) || sn >= 64u) { buf_free(&body); return false; }
        memcpy(req_files[i], sp, sn);
        req_files[i][sn] = '\0';
    }

    /* 4. OP-LOAD (op=5): load each required seg/log, then finalize. */
    for (uint32_t i = 0; i < req_cnt; i++) {
        uint64_t fsz = 0;
        if (adm_store_handle_file_size(h, req_files[i], &fsz) != ADM_OK) { buf_free(&body); return false; }
        uint8_t *fbuf = (uint8_t *)malloc((size_t)(fsz > 0 ? fsz : 1u));
        size_t got = 0;
        if (adm_store_handle_read_file(h, req_files[i], 0u, fbuf, (size_t)fsz, &got) != ADM_OK) {
            free(fbuf); buf_free(&body); return false;
        }
        int64_t fk = (strncmp(req_files[i], "log-", 4u) == 0) ? 1 : 0;
        body.len = 0;
        mv_list(&body, 4u);
        mv_int(&body, fk);
        mv_str(&body, req_files[i]);
        mv_bytes(&body, fbuf, got);
        mv_bool(&body, (i + 1u == req_cnt));
        free(fbuf);
        if (!exec_ok(db, 5u, &body, resp, rcap, &rlen, &cur)) { buf_free(&body); return false; }
    }

    /* 5. OP-OPEN-END (op=6): [new_log_seq, 8-byte salt] */
    uint8_t nsalt[8];
    adm_shell_random_bytes(nsalt, sizeof(nsalt));
    body.len = 0;
    mv_list(&body, 2u);
    mv_int(&body, (int64_t)next_log_seq);
    mv_bytes(&body, nsalt, sizeof(nsalt));
    if (!exec_ok(db, 6u, &body, resp, rcap, &rlen, &cur)) { buf_free(&body); return false; }

    /* Response: [writable, degraded, target_slot, manifest_bytes, new_log_name, new_log_hdr, obs, fence] */
    if (!mv_rd_list(&cur, &cnt) || cnt != 8u) { buf_free(&body); return false; }
    bool w = false, deg = false;
    int64_t tslot = -1;
    const uint8_t *mb = NULL, *lname = NULL, *lhdr = NULL;
    size_t mb_n = 0, lname_n = 0, lhdr_n = 0;
    if (!mv_rd_bool(&cur, &w) || !mv_rd_bool(&cur, &deg) || !mv_rd_int(&cur, &tslot) ||
        !mv_rd_bytes_or_str(&cur, 6u, &mb, &mb_n) || !mv_rd_bytes_or_str(&cur, 5u, &lname, &lname_n) ||
        !mv_rd_bytes_or_str(&cur, 6u, &lhdr, &lhdr_n)) {
        buf_free(&body); return false;
    }
    if (w && tslot >= 0 && mb_n == ADM_ADMN_SLOT_BYTES) {
        if (adm_store_handle_prepare_mutation(h) != ADM_OK) { buf_free(&body); return false; }
        char lstr[64];
        memcpy(lstr, lname, lname_n);
        lstr[lname_n] = '\0';
        if (adm_store_handle_write_file(h, lstr, 0u, lhdr, lhdr_n, true) != ADM_OK ||
            adm_store_handle_flush_file(h, lstr) != ADM_OK) {
            buf_free(&body); return false;
        }
        if (adm_store_handle_write_manifest_slot(h, (int)tslot, mb, mb_n) != ADM_OK) {
            buf_free(&body); return false;
        }
        AdmSlotHeader shdr;
        if (adm_admn_slot_header(mb, mb_n, &shdr) != ADM_OK) { buf_free(&body); return false; }
        /* 6. OP-MANIFEST-PUBLISHED (op=68): [gen] */
        body.len = 0;
        mv_list(&body, 1u);
        mv_int(&body, (int64_t)shdr.generation);
        if (!exec_ok(db, 68u, &body, resp, rcap, &rlen, &cur)) { buf_free(&body); return false; }
    }
    buf_free(&body);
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
    cfg.root_path = root;
    cfg.container_path = tmpdir;
    AdmShell *sh = NULL;
    CHECK(adm_shell_create(&cfg, &sh) == ADM_OK, "real native shell_create");
    CHECK(adm_db_profile_level(sh) == 1, "real profile_core_native level == 1");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    /* Create a bootstrap handle on the serve loop to run OP-CREATE and obtain real initial files. */
    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0;
    Buf body;
    buf_init(&body, 4096u);

    /* First create a dummy edition via engine OP-CREATE by using a temporary open handle or direct serve_loop.
     * Here we create a tiny seed DB to get an AdmDb handle, OR call adm_db_create after OP-CREATE! */
    uint8_t *seed_slot = (uint8_t *)calloc(1u, ADM_ADMN_SLOT_BYTES);
    memcpy(seed_slot, "ADMN", 4u);
    adm_put_le32(seed_slot + 4, 1u);
    adm_put_le64(seed_slot + 8, 1u);
    seed_slot[16] = ADM_DUR_MODE_FULL;
    seed_slot[17] = ADM_DUR_CLASS_POWER;
    adm_put_le64(seed_slot + 20, UINT64_C(8) * 1024u * 1024u);
    adm_put_le32(seed_slot + ADM_ADMN_SLOT_BYTES - 4u, adm_crc32c(seed_slot, ADM_ADMN_SLOT_BYTES - 4u));
    uint8_t seed_g[16] = {0}, seed_l[ADM_ADML_HEADER_BYTES] = {0};
    AdmCreateFiles scf = {seed_g, sizeof(seed_g), seed_l, sizeof(seed_l), seed_slot, ADM_ADMN_SLOT_BYTES};
    CHECK(adm_db_create(sh, "scratch_boot", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER,
                        UINT64_C(8) * 1024u * 1024u, &scf) == ADM_OK,
          "create scratch_boot");
    free(seed_slot);

    AdmStoreOpenOpts oo = {true, false};
    AdmDb *cr_db = NULL;
    CHECK(adm_db_open(sh, "scratch_boot", &oo, &cr_db) == ADM_OK, "open scratch_boot for OP-CREATE");

    /* OP-CREATE (op=1): [tables, schema-ver=1, mode=2, cls=2, heap-budget=8MiB, gc=0, rid=1, salt8, hid=1] */
    uint8_t salt1[8];
    adm_shell_random_bytes(salt1, sizeof(salt1));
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

    MvCur cur;
    CHECK(exec_ok(cr_db, 1u, &body, resp, 262144u, &rlen, &cur), "real engine OP-CREATE");
    uint32_t cnt = 0;
    const uint8_t *gen_p = NULL, *log1_p = NULL, *m0_p = NULL;
    size_t gen_n = 0, log1_n = 0, m0_n = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 5u &&
              mv_rd_bytes_or_str(&cur, 6u, &gen_p, &gen_n) &&
              mv_rd_bytes_or_str(&cur, 6u, &log1_p, &log1_n) &&
              mv_rd_bytes_or_str(&cur, 6u, &m0_p, &m0_n),
          "decode OP-CREATE initial files");

    AdmCreateFiles real_cf = {gen_p, gen_n, log1_p, log1_n, m0_p, m0_n};
    CHECK(adm_db_create(sh, "real_e2e_db", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER,
                        UINT64_C(8) * 1024u * 1024u, &real_cf) == ADM_OK,
          "S4 create real_e2e_db");
    CHECK(adm_db_close(cr_db) == ADM_OK, "close scratch_boot");
    CHECK(adm_db_destroy(sh, "scratch_boot") == ADM_OK, "destroy scratch_boot");

    /* Open real_e2e_db -> run handshake -> OP-WRITE -> append/flush -> OP-PERSISTED/OP-FLUSHED -> OP-GET. */
    AdmDb *db = NULL;
    CHECK(adm_db_open(sh, "real_e2e_db", &oo, &db) == ADM_OK, "open real_e2e_db");
    CHECK(run_open_handshake(db, 2u, resp, 262144u), "open handshake #1 (log-2.adml)");

    /* OP-WRITE (op=16): [[[1(insert), tid=1, [pk=42, [42, "hello-native-core"]]]], free=100MiB] */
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
    CHECK(exec_ok(db, 16u, &body, resp, 262144u, &rlen, &cur), "real engine OP-WRITE");

    int64_t lsn = 0;
    const uint8_t *frame_p = NULL;
    size_t frame_n = 0;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 4u && mv_rd_int(&cur, &lsn) &&
              mv_rd_bytes_or_str(&cur, 6u, &frame_p, &frame_n) && lsn >= 1 && frame_n > 0u,
          "decode OP-WRITE lsn & frame");

    /* Append frame to log-2.adml and flush! */
    AdmStoreHandle *dh = adm_db_store_handle(db);
    uint64_t fl_lsn = 0;
    CHECK(adm_store_handle_append_log(dh, 2u, (uint64_t)lsn, frame_p, frame_n) == ADM_OK, "append log-2");
    CHECK(adm_store_handle_flush_log(dh, 2u, &fl_lsn) == ADM_OK && fl_lsn == (uint64_t)lsn, "flush log-2");

    /* OP-PERSISTED (op=64) & OP-FLUSHED (op=65). */
    body.len = 0; mv_list(&body, 1u); mv_int(&body, lsn);
    CHECK(exec_ok(db, 64u, &body, resp, 262144u, &rlen, &cur), "real engine OP-PERSISTED");
    CHECK(exec_ok(db, 65u, &body, resp, 262144u, &rlen, &cur), "real engine OP-FLUSHED");

    /* OP-GET (op=18): [tid=1, pk=42]. */
    body.len = 0; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "real engine OP-GET #1");
    bool found = false;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found, "row 42 visible before close");

    /* Close and reopen real_e2e_db from disk! */
    CHECK(adm_db_close(db) == ADM_OK, "close real_e2e_db");
    db = NULL;
    CHECK(adm_db_open(sh, "real_e2e_db", &oo, &db) == ADM_OK, "reopen real_e2e_db");
    CHECK(run_open_handshake(db, 3u, resp, 262144u), "open handshake #2 (replay log-2 -> log-3)");

    body.len = 0; mv_list(&body, 2u); mv_int(&body, 1); mv_int(&body, 42);
    CHECK(exec_ok(db, 18u, &body, resp, 262144u, &rlen, &cur), "real engine OP-GET #2 after reopen");
    found = false;
    CHECK(mv_rd_list(&cur, &cnt) && cnt == 2u && mv_rd_bool(&cur, &found) && found,
          "row 42 survived close & reopen");
    CHECK(adm_db_close(db) == ADM_OK, "close reopened real_e2e_db");

    /* Part B: Real multi-process fork() / kill(SIGKILL) cross-process flock exclusion & crash recovery! */
    int pfd[2];
    CHECK(pipe(pfd) == 0, "pipe for fork sync");
    pid_t pid = fork();
    if (pid == 0) {
        /* Child process: open real_e2e_db directly via AdmStore (acquires OS flock), notify parent, block. */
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
    AdmDb *locked_db = NULL;
    CHECK(adm_db_open(sh, "real_e2e_db", &oo, &locked_db) == ADM_ERR_LOCKED,
          "cross-process flock blocks parent open with ADM_ERR_LOCKED");

    /* SIGKILL child -> kernel releases flock -> parent opens & recovers cleanly! */
    CHECK(kill(pid, SIGKILL) == 0, "SIGKILL child");
    int wstatus = 0;
    CHECK(waitpid(pid, &wstatus, 0) == pid && WIFSIGNALED(wstatus) && WTERMSIG(wstatus) == SIGKILL,
          "child killed by SIGKILL");

    CHECK(adm_db_open(sh, "real_e2e_db", &oo, &db) == ADM_OK, "parent opens after SIGKILL");
    CHECK(run_open_handshake(db, 4u, resp, 262144u), "open handshake #3 after SIGKILL");
    CHECK(adm_db_close(db) == ADM_OK, "close after SIGKILL recovery");

    /* Destroy real_e2e_db -> subsequent open returns ADM_ERR_NOT_FOUND. */
    CHECK(adm_db_destroy(sh, "real_e2e_db") == ADM_OK, "destroy real_e2e_db");
    CHECK(adm_db_open(sh, "real_e2e_db", &oo, &db) == ADM_ERR_NOT_FOUND, "open after destroy -> NOT_FOUND");

    buf_free(&body);
    free(resp);
    adm_shell_destroy(sh);
    rm_rf_dir(tmpdir);

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] c_core_integration_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] c_core_integration_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
