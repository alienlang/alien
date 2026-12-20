/* tests/db_mobile/c_store_wrap_test.c -- Link-time wrapped fstatat/readdir tests for POSIX store delete guards.
 *
 * Linked with: -Wl,--wrap=fstatat -Wl,--wrap=readdir
 * Verifies:
 *   1. Real fstatat ENOENT on a listed entry does not mark was_present=true (zero-progress pass returns
 *      ADM_ERR_PERSIST_FAILED instead of spinning forever), both alone and alongside multi-batch files.
 *   2. Transient real fstatat ENOENT alongside a sibling completes ADM_OK; real fstatat EIO returns
 *      ADM_ERR_PERSIST_FAILED.
 *   3. Overlong dirent d_name (>= 256 bytes, e.g. 256 and 1023 bytes on Apple filesystems) is rejected
 *      with ADM_ERR_CORRUPT in both edition root and vec_staging without buffer overflow or spinning.
 */
#define _POSIX_C_SOURCE 200809L
#include "adm_core.h"
#include "adm_store.h"
#include "adm_types.h"
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

extern int __real_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
extern struct dirent *__real_readdir(DIR *dirp);
extern ssize_t __real_pread(int fd, void *buf, size_t count, off_t offset);

int __wrap_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
struct dirent *__wrap_readdir(DIR *dirp);
ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset);

static int g_checks = 0;
static int g_fails = 0;

#define CHECK(cond, msg)                                                                           \
    do {                                                                                           \
        g_checks++;                                                                                \
        if (!(cond)) {                                                                             \
            g_fails++;                                                                             \
            fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));                      \
        }                                                                                          \
    } while (0)

/* ---- Link-time fstatat hook ---- */
static const char *g_fstatat_target = NULL;
static int g_fstatat_errno = 0;
static int g_fstatat_once = 0;
static int g_fstatat_hits = 0;
static int g_fstatat_max_hits = 0;

int __wrap_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags) {
    if (g_fstatat_target != NULL && pathname != NULL && strcmp(pathname, g_fstatat_target) == 0) {
        g_fstatat_hits++;
        if (g_fstatat_max_hits > 0 && g_fstatat_hits > g_fstatat_max_hits) {
            errno = EIO;
            return -1;
        }
        int err = g_fstatat_errno;
        if (g_fstatat_once) {
            g_fstatat_target = NULL;
            g_fstatat_once = 0;
        }
        errno = err;
        return -1;
    }
    return __real_fstatat(dirfd, pathname, statbuf, flags);
}

/* ---- Link-time readdir hook (emulates Apple long d_name >= 256 bytes) ---- */
typedef union {
    struct dirent de;
    char raw[sizeof(struct dirent) + 2048u];
} FakeDirentBuf;

static FakeDirentBuf g_fake_dirent;
static const char *g_readdir_trigger = NULL;
static size_t g_readdir_long_len = 0u;
static int g_readdir_hits = 0;

struct dirent *__wrap_readdir(DIR *dirp) {
    struct dirent *de = __real_readdir(dirp);
    if (de != NULL && g_readdir_trigger != NULL && g_readdir_long_len > 0u &&
        g_readdir_long_len <= 1024u && strcmp(de->d_name, g_readdir_trigger) == 0) {
        g_readdir_hits++;
        memset(g_fake_dirent.raw, 0, sizeof(g_fake_dirent.raw));
        size_t hdr_sz = offsetof(struct dirent, d_name);
        memcpy(g_fake_dirent.raw, de, hdr_sz);
        char *dst = g_fake_dirent.raw + hdr_sz;
        memset(dst, 'L', g_readdir_long_len);
        dst[g_readdir_long_len] = '\0';
        return &g_fake_dirent.de;
    }
    return de;
}

/* ---- Link-time pread hook (emulates POSIX short pread before true EOF) ---- */
static size_t g_pread_max_chunk = 0u;
static int g_pread_short_hits = 0;

ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset) {
    if (g_pread_max_chunk > 0u && count > g_pread_max_chunk) {
        ssize_t n = __real_pread(fd, buf, g_pread_max_chunk, offset);
        if (n > 0) g_pread_short_hits++;
        return n;
    }
    return __real_pread(fd, buf, count, offset);
}

static void make_create_files(uint8_t *slot0, uint8_t *gen_buf, uint8_t *log_buf, AdmCreateFiles *cf) {
    memset(slot0, 0, ADM_ADMN_SLOT_BYTES);
    memcpy(slot0, "ADMN", 4u);
    adm_put_le32(slot0 + 4, ADM_ADMN_VERSION);
    adm_put_le64(slot0 + 8, 1u);
    slot0[16] = ADM_DUR_MODE_NONE;
    slot0[17] = ADM_DUR_CLASS_NONE;
    adm_put_le64(slot0 + 20, 4194304u);
    uint32_t crc = adm_crc32c(slot0, ADM_ADMN_SLOT_BYTES - 4u);
    adm_put_le32(slot0 + ADM_ADMN_SLOT_BYTES - 4u, crc);

    memset(gen_buf, 0xA5, 64u);
    memset(log_buf, 0x5A, ADM_ADML_HEADER_BYTES);

    memset(cf, 0, sizeof(*cf));
    cf->manifest0 = slot0;
    cf->manifest0_len = ADM_ADMN_SLOT_BYTES;
    cf->genesis = gen_buf;
    cf->genesis_len = 64u;
    cf->log1_hdr = log_buf;
    cf->log1_hdr_len = ADM_ADML_HEADER_BYTES;
}

static int count_open_fds(void) {
    int n = 0;
    for (int fd = 0; fd < 1024; fd++) {
        if (fcntl(fd, F_GETFD) >= 0) {
            n++;
        }
    }
    return n;
}

static void rm_rf_dir(const char *path) {
    DIR *d = opendir(path);
    if (d == NULL) {
        (void)unlink(path);
        return;
    }
    struct dirent *de;
    while ((de = __real_readdir(d)) != NULL) {
        if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) {
            continue;
        }
        char sub[1536];
        snprintf(sub, sizeof(sub), "%s/%s", path, de->d_name);
        struct stat st;
        if (lstat(sub, &st) == 0 && S_ISDIR(st.st_mode)) {
            rm_rf_dir(sub);
        } else {
            (void)unlink(sub);
        }
    }
    closedir(d);
    (void)rmdir(path);
}

static void create_empty_file(const char *path) {
    int fd = open(path, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
    CHECK(fd >= 0, "create_empty_file");
    if (fd >= 0) {
        close(fd);
    }
}

static void test_wrapped_fstatat_enoent_and_eio(const char *tmpdir, AdmCreateFiles *cf) {
    char root[512];
    snprintf(root, sizeof(root), "%s/wrap_fstatat", tmpdir);
    CHECK(mkdir(root, 0700) == 0, "wrap: mkdir wrap_fstatat");

    AdmStore st;
    CHECK(adm_store_init(&st, root, tmpdir) == ADM_OK, "wrap: init wrap_fstatat");

    /* 1. Persistent real fstatat ENOENT fails closed without spinning, both initially and on repeat. */
    char eid[32];
    CHECK(adm_store_create_edition(&st, "wghost", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                   4194304u, cf, eid, sizeof(eid)) == ADM_OK,
          "wrap: create wghost");
    char gp[1024], dp[1024];
    snprintf(gp, sizeof(gp), "%s/wghost/ed-%s/ghost_wrap.tmp", root, eid);
    snprintf(dp, sizeof(dp), "%s/wghost/ed-%s/.destroying", root, eid);
    create_empty_file(gp);

    g_fstatat_target = "ghost_wrap.tmp";
    g_fstatat_errno = ENOENT;
    g_fstatat_once = 0;
    g_fstatat_hits = 0;
    g_fstatat_max_hits = 8;
    CHECK(adm_store_destroy_name(&st, "wghost") == ADM_ERR_PERSIST_FAILED,
          "wrap: persistent real fstatat ENOENT returns PERSIST_FAILED");
    CHECK(g_fstatat_hits >= 1 && g_fstatat_hits <= 3,
          "wrap: persistent real fstatat ENOENT does not spin");
    CHECK(access(dp, F_OK) == 0,
          "wrap: .destroying marker stays intact after zero-progress delete failure");

    /* Repeat destroy when only ghost_wrap.tmp remains: must stop in 1 pass (exactly 1 hit). */
    g_fstatat_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wghost") == ADM_ERR_PERSIST_FAILED,
          "wrap: repeat persistent real fstatat ENOENT returns PERSIST_FAILED");
    CHECK(g_fstatat_hits == 1, "wrap: repeat persistent ENOENT stops after exactly 1 fstatat hit");

    /* 2. Transient real fstatat ENOENT with a sibling entry makes progress and completes OK. */
    char sp[1024];
    snprintf(sp, sizeof(sp), "%s/wghost/ed-%s/sibling_wrap.tmp", root, eid);
    create_empty_file(sp);
    g_fstatat_target = "ghost_wrap.tmp";
    g_fstatat_errno = ENOENT;
    g_fstatat_once = 1;
    g_fstatat_hits = 0;
    g_fstatat_max_hits = 8;
    CHECK(adm_store_destroy_name(&st, "wghost") == ADM_OK,
          "wrap: transient real fstatat ENOENT with sibling completes OK");
    CHECK(g_fstatat_hits == 1, "wrap: transient ENOENT fired once");

    /* 3. Persistent real fstatat ENOENT alongside 70 real files fails closed without spinning. */
    CHECK(adm_store_create_edition(&st, "wbatch", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                   4194304u, cf, eid, sizeof(eid)) == ADM_OK,
          "wrap: create wbatch");
    snprintf(gp, sizeof(gp), "%s/wbatch/ed-%s/ghost_batch.tmp", root, eid);
    create_empty_file(gp);
    for (int i = 0; i < 70; i++) {
        char fp[1024];
        snprintf(fp, sizeof(fp), "%s/wbatch/ed-%s/f%03d.tmp", root, eid, i);
        int fd = open(fp, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
        if (fd >= 0) close(fd);
    }
    g_fstatat_target = "ghost_batch.tmp";
    g_fstatat_errno = ENOENT;
    g_fstatat_once = 0;
    g_fstatat_hits = 0;
    g_fstatat_max_hits = 10;
    CHECK(adm_store_destroy_name(&st, "wbatch") == ADM_ERR_PERSIST_FAILED,
          "wrap: 70 real files + persistent ENOENT returns PERSIST_FAILED");
    CHECK(g_fstatat_hits >= 1 && g_fstatat_hits <= 4,
          "wrap: 70 real files + persistent ENOENT terminates without spinning");
    g_fstatat_target = NULL;
    CHECK(adm_store_destroy_name(&st, "wbatch") == ADM_OK,
          "wrap: wbatch cleans up OK after clearing ENOENT hook");

    /* 4. Real fstatat EIO returns PERSIST_FAILED cleanly. */
    CHECK(adm_store_create_edition(&st, "weio", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                   4194304u, cf, eid, sizeof(eid)) == ADM_OK,
          "wrap: create weio");
    snprintf(gp, sizeof(gp), "%s/weio/ed-%s/eio_wrap.tmp", root, eid);
    create_empty_file(gp);
    g_fstatat_target = "eio_wrap.tmp";
    g_fstatat_errno = EIO;
    g_fstatat_once = 1;
    g_fstatat_hits = 0;
    g_fstatat_max_hits = 8;
    CHECK(adm_store_destroy_name(&st, "weio") == ADM_ERR_PERSIST_FAILED,
          "wrap: real fstatat EIO returns PERSIST_FAILED");
    CHECK(g_fstatat_hits == 1, "wrap: real fstatat EIO fired once");
    CHECK(adm_store_destroy_name(&st, "weio") == ADM_OK,
          "wrap: weio cleans up OK on retry");

    g_fstatat_target = NULL;
    adm_store_destroy(&st);
}

static void test_wrapped_readdir_long_names(const char *tmpdir, AdmCreateFiles *cf) {
    char root[512];
    snprintf(root, sizeof(root), "%s/wrap_readdir", tmpdir);
    CHECK(mkdir(root, 0700) == 0, "wrap: mkdir wrap_readdir");

    AdmStore st;
    CHECK(adm_store_init(&st, root, tmpdir) == ADM_OK, "wrap: init wrap_readdir");

    /* 1. Overlong d_name (256 and 1023 bytes) in edition root returns ADM_ERR_CORRUPT. */
    char eid[32];
    CHECK(adm_store_create_edition(&st, "wlong", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                   4194304u, cf, eid, sizeof(eid)) == ADM_OK,
          "wrap: create wlong");
    char tp[1024];
    snprintf(tp, sizeof(tp), "%s/wlong/ed-%s/long_trigger.tmp", root, eid);
    create_empty_file(tp);

    g_readdir_trigger = "long_trigger.tmp";
    g_readdir_long_len = 256u;
    g_readdir_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wlong") == ADM_ERR_CORRUPT,
          "wrap: 256-byte d_name in edition root returns CORRUPT");
    CHECK(g_readdir_hits >= 1 && g_readdir_hits <= 2, "wrap: 256-byte readdir hook fired");

    g_readdir_long_len = 1023u;
    g_readdir_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wlong") == ADM_ERR_CORRUPT,
          "wrap: 1023-byte d_name in edition root returns CORRUPT");
    CHECK(g_readdir_hits == 1, "wrap: 1023-byte readdir hook fired");

    g_readdir_trigger = NULL;
    g_readdir_long_len = 0u;
    CHECK(adm_store_destroy_name(&st, "wlong") == ADM_OK,
          "wrap: wlong destroys OK after clearing readdir hook");

    /* 2. Overlong d_name (256 bytes) inside vec_staging returns ADM_ERR_CORRUPT. */
    CHECK(adm_store_create_edition(&st, "wlong_vs", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                   4194304u, cf, eid, sizeof(eid)) == ADM_OK,
          "wrap: create wlong_vs");
    char vp[1024], vtp[1200];
    snprintf(vp, sizeof(vp), "%s/wlong_vs/ed-%s/vec_staging", root, eid);
    CHECK(mkdir(vp, 0700) == 0, "wrap: mkdir vec_staging");
    snprintf(vtp, sizeof(vtp), "%s/vs_long_trigger.tmp", vp);
    create_empty_file(vtp);

    g_readdir_trigger = "vs_long_trigger.tmp";
    g_readdir_long_len = 256u;
    g_readdir_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wlong_vs") == ADM_ERR_CORRUPT,
          "wrap: 256-byte d_name in vec_staging returns CORRUPT");
    CHECK(g_readdir_hits == 1, "wrap: vec_staging readdir hook fired");

    g_readdir_trigger = NULL;
    g_readdir_long_len = 0u;
    CHECK(adm_store_destroy_name(&st, "wlong_vs") == ADM_OK,
          "wrap: wlong_vs destroys OK after clearing readdir hook");

    adm_store_destroy(&st);
}

/* Short-pread regression: 36B short WAL pread and 8B short .destroying pread MUST loop to true EOF! */
static void test_wrapped_short_pread(const char *tmpdir, AdmCreateFiles *cf) {
    char root[512];
    snprintf(root, sizeof(root), "%s/wrap_pread", tmpdir);
    CHECK(mkdir(root, 0700) == 0, "wrap-pread: mkdir wrap_pread");

    AdmStore st;
    CHECK(adm_store_init(&st, root, tmpdir) == ADM_OK, "wrap-pread: init");
    char eid[ADM_EDITION_ID_BYTES + 1u];
    CHECK(adm_store_create_edition(&st, "wsp", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                   4194304u, cf, eid, sizeof(eid)) == ADM_OK,
          "wrap-pread: create wsp");

    /* 1. Append 100B WAL frame payload after the 36B header (136B total), cap pread to 36B! */
    char logp[1024];
    snprintf(logp, sizeof(logp), "%s/wsp/ed-%s/log-1.adml", root, eid);
    uint8_t expected[136];
    memset(expected, 0x5A, 36u);
    for (size_t i = 0u; i < 100u; i++) expected[36u + i] = (uint8_t)(0x10u + (i & 0x7Fu));
    int lfd = open(logp, O_WRONLY | O_TRUNC | O_CLOEXEC);
    CHECK(lfd >= 0 && write(lfd, expected, sizeof(expected)) == (ssize_t)sizeof(expected),
          "wrap-pread: write 136B log-1.adml fixture");
    if (lfd >= 0) close(lfd);

    AdmStoreOpenOpts oo;
    memset(&oo, 0, sizeof(oo));
    AdmStoreHandle h;
    CHECK(adm_store_open_edition(&st, "wsp", &oo, &h) == ADM_OK, "wrap-pread: open wsp");

    uint8_t rbuf[4096];
    uint64_t out_sz = 0u;
    size_t out_rd = 0u;
    g_pread_max_chunk = 36u;
    g_pread_short_hits = 0;
    AdmStatus rst = adm_store_handle_read_small_ro(&h, "log-1.adml", 65536u, rbuf, sizeof(rbuf), &out_sz, &out_rd);
    g_pread_max_chunk = 0u;
    CHECK(rst == ADM_OK && out_sz == 136u && out_rd == 136u && memcmp(rbuf, expected, 136u) == 0 &&
              g_pread_short_hits >= 4,
          "wrap-pread: 36B short WAL pread reads all 136B to true EOF with 0 frame loss");
    adm_store_handle_close(&h);

    /* 2. Write valid ADMD .destroying record (~70B), cap pread to 8B! */
    AdmDestroyRec drec;
    memset(&drec, 0, sizeof(drec));
    drec.mode = ADM_DUR_MODE_NONE;
    drec.cls = ADM_DUR_CLASS_NONE;
    snprintf(drec.ed_id, sizeof(drec.ed_id), "%s", eid);
    snprintf(drec.enc_name, sizeof(drec.enc_name), "%s", "wsp");
    uint8_t dbuf[256];
    size_t dlen = 0u;
    CHECK(adm_admd_encode(&drec, dbuf, sizeof(dbuf), &dlen) == ADM_OK && dlen > 32u,
          "wrap-pread: encode valid ADMD .destroying record");
    char dp[1024];
    snprintf(dp, sizeof(dp), "%s/wsp/ed-%s/.destroying", root, eid);
    int dfd = open(dp, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
    CHECK(dfd >= 0 && write(dfd, dbuf, dlen) == (ssize_t)dlen, "wrap-pread: write .destroying");
    if (dfd >= 0) close(dfd);

    char ndir[1024], ed_dir[64];
    snprintf(ndir, sizeof(ndir), "%s/wsp", root);
    snprintf(ed_dir, sizeof(ed_dir), "ed-%s", eid);
    int nfd = open(ndir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    CHECK(nfd >= 0, "wrap-pread: open name dir");
    AdmEdClass cls;
    g_pread_max_chunk = 8u;
    g_pread_short_hits = 0;
    AdmStatus cst = adm_store_classify_edition(&st, nfd, "wsp", ed_dir, &cls);
    g_pread_max_chunk = 0u;
    if (nfd >= 0) close(nfd);
    CHECK(cst == ADM_OK && cls.state == ADM_ED_DESTROYING && cls.has_destroying && g_pread_short_hits >= 4,
          "wrap-pread: 8B short .destroying pread classifies ADM_ED_DESTROYING cleanly");

    /* Open under 8B short pread MUST honor .destroying (finishes destruction -> NOT_FOUND, never resurrects!). */
    g_pread_max_chunk = 8u;
    g_pread_short_hits = 0;
    AdmStatus ost = adm_store_open_edition(&st, "wsp", &oo, &h);
    g_pread_max_chunk = 0u;
    CHECK(ost == ADM_ERR_NOT_FOUND && g_pread_short_hits >= 4,
          "wrap-pread: 8B short .destroying pread rejects open with ADM_ERR_NOT_FOUND (no resurrection)");
    adm_store_destroy(&st);
}

int main(void) {
    int base_fds = count_open_fds();
    char tmpdir[] = "/tmp/adm_wrap_XXXXXX";
    if (mkdtemp(tmpdir) == NULL) {
        fprintf(stderr, "mkdtemp failed: %s\n", strerror(errno));
        return 1;
    }

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_buf[64];
    uint8_t log_buf[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_buf, log_buf, &cf);

    test_wrapped_fstatat_enoent_and_eio(tmpdir, &cf);
    test_wrapped_readdir_long_names(tmpdir, &cf);
    test_wrapped_short_pread(tmpdir, &cf);

    free(slot0);
    rm_rf_dir(tmpdir);
    CHECK(count_open_fds() == base_fds, "wrap: zero FD leaks");

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] c_store_wrap_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] c_store_wrap_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
