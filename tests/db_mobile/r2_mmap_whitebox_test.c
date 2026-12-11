/* White-box regression suite for AlienDB Mobile R2 POSIX mmap error-mapping & capacity guards in adm_core.c.
 * Includes adm_core.c directly to exercise static map_admr_status, engine attach/load rejection paths, and
 * ADM_MAX_SEG_META capacity pre-checks against the real native profile_core_native.o engine.
 * Executed by tests/db_mobile/c_core_test.aln (make test-db-mobile). */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.c"

#include <dirent.h>
#include <sys/stat.h>

static int g_checks = 0, g_fails = 0;
#define CHECK(cond, msg) do { \
    g_checks++; \
    if (!(cond)) { \
        fprintf(stderr, "  [CHECK-FAIL] line %d: %s\n", __LINE__, (msg)); \
        g_fails++; \
    } \
} while (0)

typedef struct WbBuf {
    uint8_t *data;
    size_t len;
    size_t cap;
} WbBuf;

static void buf_init(WbBuf *b, size_t cap) {
    b->data = (uint8_t *)malloc(cap);
    b->len = 0u;
    b->cap = cap;
}
static void buf_free(WbBuf *b) {
    free(b->data);
    b->data = NULL;
    b->len = b->cap = 0u;
}
static void buf_put(WbBuf *b, const void *p, size_t n) {
    if (b->len + n > b->cap) {
        b->cap = b->cap * 2u + n + 256u;
        b->data = (uint8_t *)realloc(b->data, b->cap);
    }
    memcpy(b->data + b->len, p, n);
    b->len += n;
}
static void buf_u8(WbBuf *b, uint8_t v) { buf_put(b, &v, 1u); }
static void buf_u32(WbBuf *b, uint32_t v) {
    uint8_t t[4];
    adm_put_le32(t, v);
    buf_put(b, t, 4u);
}
static void buf_i64(WbBuf *b, int64_t v) {
    uint8_t t[8];
    adm_put_le64(t, (uint64_t)v);
    buf_put(b, t, 8u);
}
static void mv_bool(WbBuf *b, bool v) { buf_u8(b, v ? 2u : 1u); }
static void mv_int(WbBuf *b, int64_t v) {
    buf_u8(b, 3u);
    buf_i64(b, v);
}
static void mv_str(WbBuf *b, const char *s) {
    uint32_t n = (uint32_t)strlen(s);
    buf_u8(b, 5u);
    buf_u32(b, n);
    buf_put(b, s, n);
}
static void mv_bytes(WbBuf *b, const uint8_t *p, size_t n) {
    buf_u8(b, 6u);
    buf_u32(b, (uint32_t)n);
    if (n) buf_put(b, p, n);
}
static void mv_list(WbBuf *b, uint32_t cnt) {
    buf_u8(b, 7u);
    buf_u32(b, cnt);
}
static void finish_admq(WbBuf *msg, uint32_t op, const WbBuf *body) {
    msg->len = 0u;
    buf_put(msg, "ADMQ", 4u);
    buf_u32(msg, 1u);
    buf_u32(msg, (uint32_t)(16u + body->len + 4u));
    buf_u32(msg, op);
    buf_put(msg, body->data, body->len);
    buf_u32(msg, adm_crc32c(msg->data, msg->len));
}

static void rm_rf_tree(const char *path) {
    struct stat st;
    if (lstat(path, &st) != 0) return;
    if (S_ISDIR(st.st_mode)) {
        DIR *d = opendir(path);
        if (d) {
            struct dirent *de;
            while ((de = readdir(d)) != NULL) {
                if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
                char child[1024];
                int n = snprintf(child, sizeof(child), "%s/%s", path, de->d_name);
                if (n > 0 && (size_t)n < sizeof(child)) rm_rf_tree(child);
            }
            closedir(d);
        }
        (void)rmdir(path);
    } else {
        (void)unlink(path);
    }
}

static int64_t (*real_ckpt_attach)(int64_t, const void *, int64_t, int64_t, void *, int64_t);
static int64_t (*real_load_ext)(int64_t, const void *, int64_t, int64_t, void *, int64_t);
static int g_ckpt_calls = 0, g_load_calls = 0, g_load_fake_left = 0;
static uint32_t g_fake_status = 0u;

static int64_t fake_reply(void *dst, int64_t cap, uint32_t status) {
    uint8_t *d = (uint8_t *)dst;
    if (cap < 21) return -1;
    memset(d, 0, 21u);
    memcpy(d, "ADMR", 4u);
    adm_put_le32(d + 4, ADM_ADMP_VERSION);
    adm_put_le32(d + 8, 21u);
    adm_put_le32(d + 12, status);
    d[16] = 0u;
    adm_put_le32(d + 17, adm_crc32c(d, 17u));
    return 21;
}

static int64_t stub_ckpt_attach(int64_t h, const void *np, int64_t nl, int64_t tok, void *dst, int64_t cap) {
    g_ckpt_calls++;
    if (g_fake_status != 0u) return fake_reply(dst, cap, g_fake_status);
    return real_ckpt_attach(h, np, nl, tok, dst, cap);
}

static int64_t stub_load_ext(int64_t h, const void *np, int64_t nl, int64_t tok, void *dst, int64_t cap) {
    g_load_calls++;
    if (g_fake_status != 0u && g_load_fake_left > 0) {
        g_load_fake_left--;
        return fake_reply(dst, cap, g_fake_status);
    }
    return real_load_ext(h, np, nl, tok, dst, cap);
}

static uint8_t *g_resp = NULL;
static size_t g_rlen = 0u;

static void create_db(AdmShell *sh, const char *name) {
    WbBuf body, msg;
    buf_init(&body, 512u);
    buf_init(&msg, 1024u);
    uint8_t salt1[8] = {11, 22, 33, 44, 55, 66, 77, 88};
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
    mv_int(&body, 1);
    mv_str(&body, "id");
    mv_int(&body, 0);
    mv_bool(&body, false);
    mv_bool(&body, false);
    mv_int(&body, 0);
    mv_bool(&body, false);
    mv_int(&body, 0);
    mv_int(&body, 0);
    mv_list(&body, 9u);
    mv_int(&body, 2);
    mv_str(&body, "body");
    mv_int(&body, 3);
    mv_bool(&body, false);
    mv_bool(&body, true);
    mv_int(&body, 512);
    mv_bool(&body, false);
    mv_int(&body, 0);
    mv_int(&body, 0);
    mv_int(&body, 1);
    mv_int(&body, ADM_DUR_MODE_NONE);
    mv_int(&body, ADM_DUR_CLASS_NONE);
    mv_int(&body, INT64_C(8) * 1024 * 1024);
    mv_int(&body, 0);
    mv_int(&body, 1);
    mv_bytes(&body, salt1, sizeof(salt1));
    mv_int(&body, 1);
    finish_admq(&msg, 1u, &body);
    int32_t rc = adm_db_create(sh, name, ADM_DUR_MODE_NONE, UINT64_C(8) * 1024u * 1024u,
                               msg.data, msg.len, g_resp, 262144u, &g_rlen);
    CHECK(rc == ADM_OK, "create db");
    buf_free(&body);
    buf_free(&msg);
}

static void write_rows(AdmDbHandle *db, int64_t lo, int64_t hi) {
    WbBuf body, msg;
    buf_init(&body, 512u);
    buf_init(&msg, 1024u);
    for (int64_t pk = lo; pk <= hi; pk++) {
        body.len = 0u;
        mv_list(&body, 2u);
        mv_list(&body, 1u);
        mv_list(&body, 3u);
        mv_int(&body, 1);
        mv_int(&body, 1);
        mv_list(&body, 2u);
        mv_int(&body, pk);
        mv_list(&body, 2u);
        mv_int(&body, pk);
        mv_str(&body, "mapped-row-payload-data-for-r2-whitebox");
        mv_int(&body, INT64_C(100) * 1024 * 1024);
        finish_admq(&msg, 16u, &body);
        CHECK(adm_db_write_raw(db, msg.data, msg.len, 0, g_resp, 262144u, &g_rlen) == ADM_OK, "write row");
    }
    buf_free(&body);
    buf_free(&msg);
}

static bool pk_ok(AdmDbHandle *db, int64_t pk) {
    uint8_t b[1024];
    size_t n = 0u;
    return adm_db_get_pk(db, 1, pk, b, sizeof(b), &n) == ADM_OK && n > 0u;
}

static AdmDbHandle *open_db(AdmShell *sh, const char *name, int32_t *rc_out) {
    AdmDbHandle *db = NULL;
    int32_t w = 0, d = 0;
    int32_t rc = adm_db_open(sh, name, 1, &db, &w, &d);
    if (rc_out) *rc_out = rc;
    return (rc == ADM_OK) ? db : NULL;
}

int main(void) {
    static const struct {
        uint32_t s;
        int32_t map_rc;
        int32_t ckpt_rc;
        int32_t open_rc;
        bool open_fallback;
    } kCases[] = {
        {101u, ADM_ERR_BAD_ARG,              ADM_ERR_BAD_ARG,                ADM_OK,                       true},
        {102u, ADM_ERR_BAD_ARG,              ADM_ERR_BAD_ARG,                ADM_OK,                       true},
        {105u, ADM_ERR_POISONED,             ADM_ERR_POISONED,               ADM_ERR_POISONED,             false},
        {106u, ADM_ERR_BUSY,                 ADM_ERR_BUSY,                   ADM_OK,                       true},
        {110u, ADM_ERR_QUOTA_FULL,           ADM_ERR_QUOTA_FULL,             ADM_OK,                       true},
        {111u, ADM_ERR_CAPACITY_EXCEEDED,    ADM_ERR_CAPACITY_EXCEEDED,      ADM_OK,                       true},
        {112u, ADM_ERR_CORRUPT,              ADM_ERR_CORRUPT,                ADM_ERR_CORRUPT,              false},
        {901u, ADM_ERR_BAD_ARG,              ADM_ERR_BAD_ARG,                ADM_OK,                       true},
        {902u, ADM_ERR_CORRUPT,              ADM_ERR_CORRUPT,                ADM_ERR_CORRUPT,              false},
        {904u, ADM_ERR_UNSUPPORTED_PLATFORM, ADM_ERR_UNSUPPORTED_PROFILE,    ADM_ERR_UNSUPPORTED_PROFILE,  false},
        {905u, ADM_ERR_DURABILITY_UNAVAILABLE, ADM_ERR_DURABILITY_UNAVAILABLE, ADM_OK,                     true},
        {909u, ADM_ERR_POISONED,             ADM_ERR_POISONED,               ADM_ERR_POISONED,             false},
        {912u, ADM_ERR_NOT_FOUND,            ADM_ERR_NOT_FOUND,              ADM_OK,                       true},
        {913u, ADM_ERR_BUSY,                 ADM_ERR_BUSY,                   ADM_OK,                       true},
        {914u, ADM_ERR_CORRUPT,              ADM_ERR_CORRUPT,                ADM_ERR_CORRUPT,              false},
        {999u, ADM_ERR_CORRUPT,              ADM_ERR_CORRUPT,                ADM_ERR_CORRUPT,              false},
    };

    char tmpl[600];
    const char *td = getenv("TMPDIR");
    snprintf(tmpl, sizeof(tmpl), "%s/adm_r2wbXXXXXX", (td && td[0]) ? td : "/tmp");
    char *tmpdir = mkdtemp(tmpl);
    if (!tmpdir) {
        fprintf(stderr, "mkdtemp failed\n");
        return 2;
    }
    char root[700];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = tmpdir;
    AdmShell *sh = NULL;
    if (adm_shell_create(&cfg, &sh) != ADM_OK) {
        fprintf(stderr, "shell_create failed\n");
        rm_rf_tree(tmpdir);
        return 2;
    }
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;
    g_resp = (uint8_t *)malloc(262144u);
    CHECK(adm_shell_mmap_enabled(sh) && sh->use_r1_direct, "mmap and r1_direct active");

    /* P1: map_admr_status exact mapping including 913 -> ADM_ERR_BUSY. */
    for (size_t i = 0; i < sizeof(kCases) / sizeof(kCases[0]); i++) {
        CHECK(map_admr_status(kCases[i].s) == kCases[i].map_rc, "P1 map_admr_status exact");
    }

    real_ckpt_attach = sh->r1_ckpt_attach_ext;
    real_load_ext = sh->r1_load_ext;
    sh->r1_ckpt_attach_ext = stub_ckpt_attach;
    sh->r1_load_ext = stub_load_ext;

    /* P2: checkpoint replacement attach rejection preserves real ADMR error & leaks no mappings. */
    create_db(sh, "r2_wb_db");
    int32_t orc = 0;
    AdmDbHandle *db = open_db(sh, "r2_wb_db", &orc);
    CHECK(db != NULL && orc == ADM_OK, "open db");
    write_rows(db, 1, 20);
    g_fake_status = 0u;
    g_ckpt_calls = 0;
    CHECK(adm_db_maintain_checkpoint(db, g_resp, 262144u, &g_rlen) == ADM_OK, "baseline checkpoint");
    CHECK(g_ckpt_calls == 1 && adm_db_mapped_segment_count(db) == 1u, "baseline mapped 1 seg");

    for (size_t i = 0; i < sizeof(kCases) / sizeof(kCases[0]); i++) {
        uint32_t before = adm_db_mapped_segment_count(db);
        int64_t pk0 = 100 + (int64_t)i * 10;
        write_rows(db, pk0, pk0 + 2);
        g_fake_status = kCases[i].s;
        g_ckpt_calls = 0;
        int32_t rc = adm_db_maintain_checkpoint(db, g_resp, 262144u, &g_rlen);
        int calls_fail = g_ckpt_calls;
        g_fake_status = 0u;
        uint32_t after = adm_db_mapped_segment_count(db);
        CHECK(rc == kCases[i].ckpt_rc, "P2 ckpt-attach mapped error code");
        CHECK(calls_fail == 1 && after == before, "P2 single attach call and no leaked mapping");
        CHECK(pk_ok(db, 7) && pk_ok(db, pk0), "P2 live lookups intact after rejected ckpt");
        g_ckpt_calls = 0;
        CHECK(adm_db_maintain_checkpoint(db, g_resp, 262144u, &g_rlen) == ADM_OK && g_ckpt_calls == 1,
              "P2 next real checkpoint succeeds");
    }
    CHECK(adm_db_close(db) == ADM_OK, "close after P2");

    /* P3: open-path load-ext rejects corrupt/poisoned/unsupported-profile and falls back on transient statuses. */
    for (size_t i = 0; i < sizeof(kCases) / sizeof(kCases[0]); i++) {
        g_fake_status = kCases[i].s;
        g_load_fake_left = 1;
        g_load_calls = 0;
        int32_t rc = 0;
        AdmDbHandle *d2 = open_db(sh, "r2_wb_db", &rc);
        g_fake_status = 0u;
        CHECK(rc == kCases[i].open_rc && g_load_calls == 1, "P3 open load-ext status");
        if (kCases[i].open_fallback) {
            CHECK(d2 != NULL && adm_db_mapped_segment_count(d2) == 0u && pk_ok(d2, 7) && pk_ok(d2, 100),
                  "P3 fallback chunked load keeps rows");
            CHECK(adm_db_close(d2) == ADM_OK, "close after P3 fallback");
        } else {
            CHECK(d2 == NULL, "P3 fatal status fails open");
        }
    }

    /* P4: checkpoint with full mapped-segment table fails closed before calling engine attach. */
    db = open_db(sh, "r2_wb_db", &orc);
    CHECK(db != NULL && orc == ADM_OK, "reopen for P4");
    if (db) {
        write_rows(db, 900, 905);
        uint32_t save_n = db->mapped_seg_count;
        static char save_names[ADM_MAX_SEG_META][64];
        static int64_t save_toks[ADM_MAX_SEG_META];
        for (uint32_t i = 0; i < save_n; i++) {
            memcpy(save_names[i], db->mapped_segs[i].name, 64u);
            save_toks[i] = db->mapped_segs[i].slot_tok;
        }
        CHECK(db_ensure_mapped_cap(db, ADM_MAX_SEG_META), "P4 reserve full mapped_segs table");
        for (uint32_t i = save_n; i < ADM_MAX_SEG_META; i++) {
            snprintf(db->mapped_segs[i].name, sizeof(db->mapped_segs[i].name), "zz-wb-fake-%u.adms", i);
            db->mapped_segs[i].slot_tok = INT64_C(0x7fff000000) + (int64_t)i;
        }
        db->mapped_seg_count = ADM_MAX_SEG_META;
        g_fake_status = 0u;
        g_ckpt_calls = 0;
        int32_t rc = adm_db_maintain_checkpoint(db, g_resp, 262144u, &g_rlen);
        CHECK(rc == ADM_ERR_CAPACITY_EXCEEDED, "P4 full table returns CAPACITY_EXCEEDED");
        CHECK(g_ckpt_calls == 0 && db->mapped_seg_count == ADM_MAX_SEG_META,
              "P4 fails closed with zero engine attach calls");
        CHECK(pk_ok(db, 7) && pk_ok(db, 900), "P4 live lookups intact");
        db->mapped_seg_count = save_n;
        for (uint32_t i = 0; i < save_n; i++) {
            memcpy(db->mapped_segs[i].name, save_names[i], 64u);
            db->mapped_segs[i].slot_tok = save_toks[i];
        }
        g_ckpt_calls = 0;
        CHECK(adm_db_maintain_checkpoint(db, g_resp, 262144u, &g_rlen) == ADM_OK && g_ckpt_calls == 1 &&
                  adm_db_mapped_segment_count(db) == 1u,
              "P4 restored table checkpoints cleanly");
        CHECK(adm_db_close(db) == ADM_OK, "close after P4");
    }

    CHECK(adm_db_destroy(sh, "r2_wb_db") == ADM_OK, "destroy db");
    CHECK(adm_shell_destroy(sh) == ADM_OK, "destroy shell");
    rm_rf_tree(tmpdir);
    free(g_resp);
    if (g_fails == 0) {
        printf("[PASS] r2_mmap_whitebox_test: %d checks passed\n", g_checks);
        return 0;
    }
    fprintf(stderr, "[FAIL] r2_mmap_whitebox_test: %d of %d checks failed\n", g_fails, g_checks);
    return 1;
}
