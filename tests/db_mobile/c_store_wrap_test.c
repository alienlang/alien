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

#include "adm_test_helpers.h"

extern int __real_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
extern struct dirent *__real_readdir(DIR *dirp);
extern ssize_t __real_pread(int fd, void *buf, size_t count, off_t offset);

int __wrap_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
struct dirent *__wrap_readdir(DIR *dirp);
ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset);

#define count_open_fds adm_test_count_open_fds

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
    adm_test_make_create_files(slot0, gen_buf, log_buf, ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, cf);
}

static void rm_rf_dir(const char *path) {
    DIR *d = opendir(path);
    if (d == NULL) { (void)unlink(path); return; }
    struct dirent *de;
    while ((de = __real_readdir(d)) != NULL) {
        if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
        char sub[1536]; snprintf(sub, sizeof(sub), "%s/%s", path, de->d_name);
        struct stat st;
        if (lstat(sub, &st) == 0 && S_ISDIR(st.st_mode)) rm_rf_dir(sub); else (void)unlink(sub);
    }
    closedir(d); (void)rmdir(path);
}

static void create_empty_file(const char *path) {
    int fd = open(path, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
    CHECK(fd >= 0, "create_empty_file");
    if (fd >= 0) close(fd);
}

static void set_fstatat_hook(const char *tgt, int err, int once, int max_hits) {
    g_fstatat_target = tgt; g_fstatat_errno = err; g_fstatat_once = once; g_fstatat_hits = 0; g_fstatat_max_hits = max_hits;
}

static void test_wrapped_fstatat_enoent_and_eio(const char *tmpdir, AdmCreateFiles *cf) {
    char root[512], eid[32], gp[1024], dp[1024], sp[1024];
    snprintf(root, sizeof(root), "%s/wrap_fstatat", tmpdir);
    CHECK(mkdir(root, 0700) == 0, "wrap: mkdir wrap_fstatat");
    AdmStore st; CHECK(adm_store_init(&st, root, tmpdir) == ADM_OK, "wrap: init wrap_fstatat");

    CHECK(adm_store_create_edition(&st, "wghost", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, cf, eid, sizeof(eid)) == ADM_OK, "wrap: create wghost");
    snprintf(gp, sizeof(gp), "%s/wghost/ed-%s/ghost_wrap.tmp", root, eid);
    snprintf(dp, sizeof(dp), "%s/wghost/ed-%s/.destroying", root, eid);
    snprintf(sp, sizeof(sp), "%s/wghost/ed-%s/sibling_wrap.tmp", root, eid);
    create_empty_file(gp);

    set_fstatat_hook("ghost_wrap.tmp", ENOENT, 0, 8);
    CHECK(adm_store_destroy_name(&st, "wghost") == ADM_ERR_PERSIST_FAILED, "wrap: persistent real fstatat ENOENT returns PERSIST_FAILED");
    CHECK(g_fstatat_hits >= 1 && g_fstatat_hits <= 3, "wrap: persistent real fstatat ENOENT does not spin");
    CHECK(access(dp, F_OK) == 0, "wrap: .destroying marker stays intact after zero-progress delete failure");
    g_fstatat_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wghost") == ADM_ERR_PERSIST_FAILED, "wrap: repeat persistent real fstatat ENOENT returns PERSIST_FAILED");
    CHECK(g_fstatat_hits == 1, "wrap: repeat persistent ENOENT stops after exactly 1 fstatat hit");

    create_empty_file(sp);
    set_fstatat_hook("ghost_wrap.tmp", ENOENT, 1, 8);
    CHECK(adm_store_destroy_name(&st, "wghost") == ADM_OK, "wrap: transient real fstatat ENOENT with sibling completes OK");
    CHECK(g_fstatat_hits == 1, "wrap: transient ENOENT fired once");

    CHECK(adm_store_create_edition(&st, "wbatch", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, cf, eid, sizeof(eid)) == ADM_OK, "wrap: create wbatch");
    snprintf(gp, sizeof(gp), "%s/wbatch/ed-%s/ghost_batch.tmp", root, eid); create_empty_file(gp);
    for (int i = 0; i < 70; i++) {
        char fp[1024]; snprintf(fp, sizeof(fp), "%s/wbatch/ed-%s/f%03d.tmp", root, eid, i);
        int fd = open(fp, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600); if (fd >= 0) close(fd);
    }
    set_fstatat_hook("ghost_batch.tmp", ENOENT, 0, 10);
    CHECK(adm_store_destroy_name(&st, "wbatch") == ADM_ERR_PERSIST_FAILED, "wrap: 70 real files + persistent ENOENT returns PERSIST_FAILED");
    CHECK(g_fstatat_hits >= 1 && g_fstatat_hits <= 4, "wrap: 70 real files + persistent ENOENT terminates without spinning");
    g_fstatat_target = NULL;
    CHECK(adm_store_destroy_name(&st, "wbatch") == ADM_OK, "wrap: wbatch cleans up OK after clearing ENOENT hook");

    CHECK(adm_store_create_edition(&st, "weio", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, cf, eid, sizeof(eid)) == ADM_OK, "wrap: create weio");
    snprintf(gp, sizeof(gp), "%s/weio/ed-%s/eio_wrap.tmp", root, eid); create_empty_file(gp);
    set_fstatat_hook("eio_wrap.tmp", EIO, 1, 8);
    CHECK(adm_store_destroy_name(&st, "weio") == ADM_ERR_PERSIST_FAILED, "wrap: real fstatat EIO returns PERSIST_FAILED");
    CHECK(g_fstatat_hits == 1, "wrap: real fstatat EIO fired once");
    CHECK(adm_store_destroy_name(&st, "weio") == ADM_OK, "wrap: weio cleans up OK on retry");
    g_fstatat_target = NULL; adm_store_destroy(&st);
}

static void test_wrapped_readdir_long_names(const char *tmpdir, AdmCreateFiles *cf) {
    char root[512], eid[32], tp[1024], vp[1024], vtp[1200];
    snprintf(root, sizeof(root), "%s/wrap_readdir", tmpdir);
    CHECK(mkdir(root, 0700) == 0, "wrap: mkdir wrap_readdir");
    AdmStore st; CHECK(adm_store_init(&st, root, tmpdir) == ADM_OK, "wrap: init wrap_readdir");

    CHECK(adm_store_create_edition(&st, "wlong", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, cf, eid, sizeof(eid)) == ADM_OK, "wrap: create wlong");
    snprintf(tp, sizeof(tp), "%s/wlong/ed-%s/long_trigger.tmp", root, eid); create_empty_file(tp);
    g_readdir_trigger = "long_trigger.tmp"; g_readdir_long_len = 256u; g_readdir_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wlong") == ADM_ERR_CORRUPT, "wrap: 256-byte d_name in edition root returns CORRUPT");
    CHECK(g_readdir_hits >= 1 && g_readdir_hits <= 2, "wrap: 256-byte readdir hook fired");
    g_readdir_long_len = 1023u; g_readdir_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wlong") == ADM_ERR_CORRUPT, "wrap: 1023-byte d_name in edition root returns CORRUPT");
    CHECK(g_readdir_hits == 1, "wrap: 1023-byte readdir hook fired");
    g_readdir_trigger = NULL; g_readdir_long_len = 0u;
    CHECK(adm_store_destroy_name(&st, "wlong") == ADM_OK, "wrap: wlong destroys OK after clearing readdir hook");

    CHECK(adm_store_create_edition(&st, "wlong_vs", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, cf, eid, sizeof(eid)) == ADM_OK, "wrap: create wlong_vs");
    snprintf(vp, sizeof(vp), "%s/wlong_vs/ed-%s/vec_staging", root, eid);
    CHECK(mkdir(vp, 0700) == 0, "wrap: mkdir vec_staging");
    snprintf(vtp, sizeof(vtp), "%s/vs_long_trigger.tmp", vp); create_empty_file(vtp);
    g_readdir_trigger = "vs_long_trigger.tmp"; g_readdir_long_len = 256u; g_readdir_hits = 0;
    CHECK(adm_store_destroy_name(&st, "wlong_vs") == ADM_ERR_CORRUPT, "wrap: 256-byte d_name in vec_staging returns CORRUPT");
    CHECK(g_readdir_hits == 1, "wrap: vec_staging readdir hook fired");
    g_readdir_trigger = NULL; g_readdir_long_len = 0u;
    CHECK(adm_store_destroy_name(&st, "wlong_vs") == ADM_OK, "wrap: wlong_vs destroys OK after clearing readdir hook");
    adm_store_destroy(&st);
}

static void test_wrapped_short_pread(const char *tmpdir, AdmCreateFiles *cf) {
    char root[512], eid[ADM_EDITION_ID_BYTES + 1u], logp[1024], dp[1024], ndir[1024], ed_dir[64];
    snprintf(root, sizeof(root), "%s/wrap_pread", tmpdir);
    CHECK(mkdir(root, 0700) == 0, "wrap-pread: mkdir wrap_pread");
    AdmStore st; CHECK(adm_store_init(&st, root, tmpdir) == ADM_OK, "wrap-pread: init");
    CHECK(adm_store_create_edition(&st, "wsp", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, cf, eid, sizeof(eid)) == ADM_OK, "wrap-pread: create wsp");

    snprintf(logp, sizeof(logp), "%s/wsp/ed-%s/log-1.adml", root, eid);
    uint8_t expected[136], rbuf[4096], dbuf[256];
    memset(expected, 0x5A, 36u);
    for (size_t i = 0u; i < 100u; i++) expected[36u + i] = (uint8_t)(0x10u + (i & 0x7Fu));
    CHECK(adm_test_write_file_flags(logp, O_WRONLY | O_CLOEXEC, expected, sizeof(expected)),
          "wrap-pread: write 136B log-1.adml fixture");

    AdmStoreOpenOpts oo = {0}; AdmStoreHandle h; uint64_t out_sz = 0u; size_t out_rd = 0u, dlen = 0u;
    CHECK(adm_store_open_edition(&st, "wsp", &oo, &h) == ADM_OK, "wrap-pread: open wsp");
    g_pread_max_chunk = 36u; g_pread_short_hits = 0;
    AdmStatus rst = adm_store_handle_read_small_ro(&h, "log-1.adml", 65536u, rbuf, sizeof(rbuf), &out_sz, &out_rd);
    g_pread_max_chunk = 0u;
    CHECK(rst == ADM_OK && out_sz == 136u && out_rd == 136u && memcmp(rbuf, expected, 136u) == 0 && g_pread_short_hits >= 4,
          "wrap-pread: 36B short WAL pread reads all 136B to true EOF with 0 frame loss");
    adm_store_handle_close(&h);

    AdmDestroyRec drec = { .mode = ADM_DUR_MODE_NONE, .cls = ADM_DUR_CLASS_NONE };
    snprintf(drec.ed_id, sizeof(drec.ed_id), "%s", eid); snprintf(drec.enc_name, sizeof(drec.enc_name), "%s", "wsp");
    CHECK(adm_admd_encode(&drec, dbuf, sizeof(dbuf), &dlen) == ADM_OK && dlen > 32u, "wrap-pread: encode valid ADMD .destroying record");
    snprintf(dp, sizeof(dp), "%s/wsp/ed-%s/.destroying", root, eid);
    CHECK(adm_test_write_file_flags(dp, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, dbuf, dlen),
          "wrap-pread: write .destroying");

    snprintf(ndir, sizeof(ndir), "%s/wsp", root); snprintf(ed_dir, sizeof(ed_dir), "ed-%s", eid);
    int nfd = open(ndir, O_RDONLY | O_DIRECTORY | O_CLOEXEC); CHECK(nfd >= 0, "wrap-pread: open name dir");
    AdmEdClass cls; g_pread_max_chunk = 8u; g_pread_short_hits = 0;
    AdmStatus cst = adm_store_classify_edition(&st, nfd, "wsp", ed_dir, &cls);
    g_pread_max_chunk = 0u; if (nfd >= 0) close(nfd);
    CHECK(cst == ADM_OK && cls.state == ADM_ED_DESTROYING && cls.has_destroying && g_pread_short_hits >= 4,
          "wrap-pread: 8B short .destroying pread classifies ADM_ED_DESTROYING cleanly");
    g_pread_max_chunk = 8u; g_pread_short_hits = 0;
    AdmStatus ost = adm_store_open_edition(&st, "wsp", &oo, &h); g_pread_max_chunk = 0u;
    CHECK(ost == ADM_ERR_NOT_FOUND && g_pread_short_hits >= 4, "wrap-pread: 8B short .destroying pread rejects open with ADM_ERR_NOT_FOUND (no resurrection)");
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
