/*
 * AlienDB Mobile Platform Qualification Checks (Storage Design Section 12).
 *
 * Standalone strict-C11 test suite validating real OS/filesystem invariants on
 * Linux, macOS/iOS (APFS), and Android 15 (AArch64):
 *   1. dirlock-check / apple-dirlock-check: flock(LOCK_EX|LOCK_NB) on a directory fd
 *      excludes a second independent open file description and a forked child process.
 *   2. boot-id-check: adm_store_boot_id() (kern.bootsessionuuid on Darwin,
 *      /proc/sys/kernel/random/boot_id on Linux/Android) returns a stable valid ID,
 *      plus .intent-failed-* boot-scoping semantics.
 *   3. dirflush-check / apple-dirflush-spike: directory fsync (and F_FULLFSYNC on
 *      Darwin APFS) after entry creation and after entry unlink.
 *   4. android-class-detect: live root durability class probe plus /proc/self/mountinfo
 *      allowlist and fail-closed checks (API 26/30+ bind mounts, checkpoint=disable,
 *      nobarrier, fuse/tmpfs).
 *   5. apple-hooks-check (Darwin only, [SKIP] elsewhere): NSURLIsExcludedFromBackupKey,
 *      NSFileProtectionCompleteUntilFirstUserAuthentication, and available-memory probe.
 *   6. touch-bridge-db-smoke: touch.bridge.db.v1 storeId (1..64 bytes, rejecting 65..120
 *      standalone names), queryTag (rejecting ".."), and zero-payload hint emission.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#if defined(__APPLE__) && !defined(_DARWIN_C_SOURCE)
#define _DARWIN_C_SOURCE
#endif

#include "adm_core.h"
#include "adm_store.h"
#include "adm_apple_hooks.h"

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int g_pass = 0;
static int g_skip = 0;
static int g_fail = 0;

#define CHECK_GOTO(cond, msg, lbl)                                                             \
    do {                                                                                       \
        if (!(cond)) {                                                                         \
            fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));                  \
            g_fail++;                                                                          \
            goto lbl;                                                                          \
        }                                                                                      \
    } while (0)

#define CHECK_TRUE(cond, msg)                                                                  \
    do {                                                                                       \
        if (!(cond)) {                                                                         \
            fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));                  \
            g_fail++;                                                                          \
            return;                                                                            \
        }                                                                                      \
    } while (0)

static uint64_t monotonic_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        return 0u;
    }
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static const char *platform_tag(void) {
#if defined(__APPLE__)
    return "darwin";
#elif defined(__ANDROID__)
    return "android";
#elif defined(__linux__)
    return "linux";
#else
    return "posix";
#endif
}

static const char *dur_class_name(uint8_t cls) {
    switch (cls) {
        case ADM_DUR_CLASS_POWER: return "power-safe";
        case ADM_DUR_CLASS_TERM: return "termination-safe";
        case ADM_DUR_CLASS_NONE: return "none";
        default: return "unknown";
    }
}

static void check_dirlock(const char *base_dir) {
    char dpath[1024]; int fd1 = -1, fd2 = -1; bool made_dir = false;
    int n = snprintf(dpath, sizeof(dpath), "%s/dirlock_test", base_dir);
    CHECK_GOTO(n > 0 && (size_t)n < sizeof(dpath), "dirlock path length", cleanup);
    CHECK_GOTO(mkdir(dpath, 0700) == 0, "mkdir dirlock_test", cleanup);
    made_dir = true;
    fd1 = open(dpath, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    CHECK_GOTO(fd1 >= 0 && flock(fd1, LOCK_EX | LOCK_NB) == 0, "open+flock dir fd1", cleanup);
    fd2 = open(dpath, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    CHECK_GOTO(fd2 >= 0, "open dir fd2", cleanup);
    errno = 0; int rc2 = flock(fd2, LOCK_EX | LOCK_NB), err2 = errno;
    CHECK_GOTO(rc2 != 0 && (err2 == EWOULDBLOCK || err2 == EAGAIN), "flock on second open file description must fail EWOULDBLOCK", cleanup);

    pid_t pid = fork(); CHECK_GOTO(pid >= 0, "fork for cross-process dirlock check", cleanup);
    if (pid == 0) {
        int cfd = open(dpath, O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (cfd < 0) _exit(2);
        errno = 0; int crc = flock(cfd, LOCK_EX | LOCK_NB), cerr = errno; close(cfd);
        _exit((crc != 0 && (cerr == EWOULDBLOCK || cerr == EAGAIN)) ? 0 : 3);
    }
    int status = 0; pid_t wr = -1;
    do { wr = waitpid(pid, &status, 0); } while (wr < 0 && errno == EINTR);
    CHECK_GOTO(wr == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0, "forked child must observe EWOULDBLOCK on directory flock", cleanup);
    CHECK_GOTO(close(fd1) == 0, "close dir fd1", cleanup); fd1 = -1;
    CHECK_GOTO(flock(fd2, LOCK_EX | LOCK_NB) == 0 && close(fd2) == 0, "flock+close fd2 after fd1 close", cleanup); fd2 = -1;
    CHECK_GOTO(rmdir(dpath) == 0, "rmdir dirlock_test", cleanup); made_dir = false;
    g_pass++;
#if defined(__APPLE__)
    printf("[PASS] apple-dirlock-check (platform=%s, same_proc=excluded, cross_proc=excluded)\n", platform_tag());
#else
    printf("[PASS] dirlock-check (platform=%s, same_proc=excluded, cross_proc=excluded)\n", platform_tag());
#endif
    return;
cleanup:
    if (fd1 >= 0) (void)close(fd1);
    if (fd2 >= 0) (void)close(fd2);
    if (made_dir) (void)rmdir(dpath);
}

static void check_boot_id(const char *base_dir) {
    char rpath[1024], id1[ADM_MAX_BOOT_BYTES + 1] = {0}, id2[ADM_MAX_BOOT_BYTES + 1] = {0}, fk[256], fu[256];
    int n = snprintf(rpath, sizeof(rpath), "%s/bootid_root", base_dir);
    CHECK_TRUE(n > 0 && (size_t)n < sizeof(rpath) && mkdir(rpath, 0700) == 0, "mkdir bootid_root");
    AdmStore s1, s2;
    CHECK_TRUE(adm_store_init(&s1, rpath, rpath) == ADM_OK && adm_store_init(&s2, rpath, rpath) == ADM_OK, "adm_store_init s1/s2");
    CHECK_TRUE(adm_store_boot_id(&s1, id1, sizeof(id1)) && adm_store_boot_id(&s2, id2, sizeof(id2)) &&
                   adm_boot_id_valid(id1) && strcmp(id1, id2) == 0, "stable valid boot_id");
#if defined(__APPLE__)
    char id3[ADM_MAX_BOOT_BYTES + 1] = {0};
    CHECK_TRUE(adm_apple_read_boot_id(id3, sizeof(id3)) && strcmp(id1, id3) == 0, "adm_apple_read_boot_id parity");
#endif
    CHECK_TRUE(adm_intent_failed_filename(true, id1, fk, sizeof(fk)) == ADM_OK &&
                   adm_intent_failed_filename(false, NULL, fu, sizeof(fu)) == ADM_OK &&
                   adm_intent_failed_active(fk, true, id1) && !adm_intent_failed_active(fk, true, "different-boot-id-0000") &&
                   adm_intent_failed_active(fu, true, id1) && adm_intent_failed_active(fu, false, NULL), "intent-failed boot-scoping");
    adm_store_destroy(&s2); adm_store_destroy(&s1);
    CHECK_TRUE(rmdir(rpath) == 0, "rmdir bootid_root");
    g_pass++;
    printf("[PASS] boot-id-check (platform=%s, boot_id_len=%zu, stable=true)\n", platform_tag(), strlen(id1));
}

static void check_dirflush(const char *base_dir) {
    char dpath[1024], fpath[1060];
    int n1 = snprintf(dpath, sizeof(dpath), "%s/dirflush_test", base_dir);
    int n2 = snprintf(fpath, sizeof(fpath), "%s/entry.bin", dpath);
    CHECK_TRUE(n1 > 0 && (size_t)n1 < sizeof(dpath) && n2 > 0 && (size_t)n2 < sizeof(fpath) && mkdir(dpath, 0700) == 0, "mkdir dirflush_test");
    int dfd = open(dpath, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    int ffd = (dfd >= 0) ? open(fpath, O_CREAT | O_RDWR | O_TRUNC | O_CLOEXEC, 0600) : -1;
    const char payload[16] = "ADMP_QUAL_FLUSH";
    bool wf_ok = (dfd >= 0 && ffd >= 0 && write(ffd, payload, 16u) == 16 && fsync(ffd) == 0);
    if (ffd >= 0) wf_ok = (close(ffd) == 0) && wf_ok;
    CHECK_TRUE(wf_ok, "create+fsync entry.bin");
    if (dfd < 0) { (void)rmdir(dpath); return; }
    uint64_t t0 = monotonic_ns(); CHECK_TRUE(fsync(dfd) == 0, "fsync dir after create"); uint64_t fsync_create_us = (monotonic_ns() - t0) / 1000u;
#if defined(__APPLE__)
    uint64_t t1 = monotonic_ns(); CHECK_TRUE(fcntl(dfd, F_FULLFSYNC) == 0, "F_FULLFSYNC dir after create"); uint64_t fullfsync_create_us = (monotonic_ns() - t1) / 1000u;
#endif
    CHECK_TRUE(unlink(fpath) == 0, "unlink entry.bin");
    uint64_t t2 = monotonic_ns(); CHECK_TRUE(fsync(dfd) == 0, "fsync dir after unlink"); uint64_t fsync_unlink_us = (monotonic_ns() - t2) / 1000u;
#if defined(__APPLE__)
    uint64_t t3 = monotonic_ns(); CHECK_TRUE(fcntl(dfd, F_FULLFSYNC) == 0, "F_FULLFSYNC dir after unlink"); uint64_t fullfsync_unlink_us = (monotonic_ns() - t3) / 1000u;
#endif
    CHECK_TRUE(close(dfd) == 0 && rmdir(dpath) == 0, "close+rmdir dirflush_test");
    g_pass++;
#if defined(__APPLE__)
    printf("[PASS] apple-dirflush-spike (platform=%s, create_fsync_us=%" PRIu64 ", unlink_fsync_us=%" PRIu64
           ", create_fullfsync_us=%" PRIu64 ", unlink_fullfsync_us=%" PRIu64 ", note=host_apfs_syscall_not_powercut)\n",
           platform_tag(), fsync_create_us, fsync_unlink_us, fullfsync_create_us, fullfsync_unlink_us);
#else
    printf("[PASS] dirflush-check (platform=%s, create_fsync_us=%" PRIu64 ", unlink_fsync_us=%" PRIu64 ")\n",
           platform_tag(), fsync_create_us, fsync_unlink_us);
#endif
}

static void check_android_class_detect(const char *base_dir) {
    char rpath[1024];
    int n = snprintf(rpath, sizeof(rpath), "%s/class_root", base_dir);
    CHECK_TRUE(n > 0 && (size_t)n < sizeof(rpath), "class_root path");
    CHECK_TRUE(mkdir(rpath, 0700) == 0, "mkdir class_root");
    AdmStore store;
    CHECK_TRUE(adm_store_init(&store, rpath, rpath) == ADM_OK, "adm_store_init class_root");
    uint8_t live_cls = adm_store_detect_class(&store);
    CHECK_TRUE(live_cls == ADM_DUR_CLASS_TERM || live_cls == ADM_DUR_CLASS_POWER, "live durability class must be term or power");

    static const struct { const char *mi; unsigned long maj, min; uint8_t want; const char *lbl; } kMi[] = {
        {"42 1 253:4 / /data rw,nosuid,nodev,noatime - ext4 /dev/block/dm-4 rw,seclabel,data=ordered\n", 253, 4, ADM_DUR_CLASS_POWER, "ext4 allowlisted -> power-safe"},
        {"42 1 253:4 / /data rw,nobarrier - ext4 /dev/block/dm-4 rw,data=ordered\n", 253, 4, ADM_DUR_CLASS_TERM, "ext4 nobarrier -> termination-safe"},
        {"42 1 253:4 / /data rw - ext4 /dev/block/dm-4 rw,barrier=0,data=ordered\n", 253, 4, ADM_DUR_CLASS_TERM, "ext4 barrier=0 -> termination-safe"},
        {"99 42 253:12 /user/0/com.example.app /data/user/0/com.example.app rw,nosuid,nodev - f2fs /dev/block/dm-12 rw,lazytime,fsync_mode=posix\n", 253, 12, ADM_DUR_CLASS_POWER, "f2fs fsync_mode=posix bind-mount -> power-safe"},
        {"99 42 253:12 / /data rw,nosuid - f2fs /dev/block/dm-12 rw,checkpoint=disable,fsync_mode=posix\n", 253, 12, ADM_DUR_CLASS_TERM, "f2fs checkpoint=disable -> termination-safe"},
        {"99 42 253:12 / /data rw - f2fs /dev/block/dm-12 rw,fsync_mode=nobarrier\n", 253, 12, ADM_DUR_CLASS_TERM, "f2fs fsync_mode=nobarrier -> termination-safe"},
        {"10 1 0:31 / /tmp rw - tmpfs tmpfs rw\n11 1 0:44 / /storage/emulated rw - fuse /dev/fuse rw\n", 0, 31, ADM_DUR_CLASS_TERM, "tmpfs -> termination-safe"},
        {"10 1 0:31 / /tmp rw - tmpfs tmpfs rw\n11 1 0:44 / /storage/emulated rw - fuse /dev/fuse rw\n", 0, 44, ADM_DUR_CLASS_TERM, "fuse -> termination-safe"},
        {"10 1 0:31 / /tmp rw - tmpfs tmpfs rw\n11 1 0:44 / /storage/emulated rw - fuse /dev/fuse rw\n", 99, 99, ADM_DUR_CLASS_TERM, "missing dev -> termination-safe"},
    };
    for (size_t i = 0; i < sizeof(kMi) / sizeof(kMi[0]); i++) {
        CHECK_TRUE(adm_store_parse_mountinfo_class(kMi[i].mi, kMi[i].maj, kMi[i].min) == kMi[i].want, kMi[i].lbl);
    }
    adm_store_destroy(&store);
    CHECK_TRUE(rmdir(rpath) == 0, "rmdir class_root");
    g_pass++;
    printf("[PASS] android-class-detect (platform=%s, live_class=%s, allowlist_cases=9)\n",
           platform_tag(), dur_class_name(live_cls));
}

static void check_apple_hooks(const char *base_dir) {
#if defined(__APPLE__)
    char dpath[1024];
    bool made_dir = false;
    int n = snprintf(dpath, sizeof(dpath), "%s/apple_hooks_root", base_dir);
    CHECK_GOTO(n > 0 && (size_t)n < sizeof(dpath), "apple_hooks path", cleanup);
    CHECK_GOTO(mkdir(dpath, 0700) == 0, "mkdir apple_hooks_root", cleanup);
    made_dir = true;

    CHECK_GOTO(adm_apple_exclude_backup(dpath) == ADM_OK,
               "adm_apple_exclude_backup(NSURLIsExcludedFromBackupKey)", cleanup);
    CHECK_GOTO(adm_apple_set_protection(dpath) == ADM_OK,
               "adm_apple_set_protection", cleanup);
    uint64_t avail = adm_apple_proc_available_memory();
    CHECK_GOTO(rmdir(dpath) == 0, "rmdir apple_hooks_root", cleanup);
    made_dir = false;

    g_pass++;
    if (avail == UINT64_MAX) {
        g_skip++;
        printf("[PASS] apple-hooks-check (platform=%s, backup_excluded=ok, protection=ok)\n",
               platform_tag());
        printf("[SKIP] apple-avail-memory-probe: os_proc_available_memory unavailable on macOS/Simulator (returned UINT64_MAX)\n");
    } else {
        printf("[PASS] apple-hooks-check (platform=%s, backup_excluded=ok, protection=ok, avail_mem=%" PRIu64 ")\n",
               platform_tag(), avail);
    }
    return;

cleanup:
    if (made_dir) {
        (void)rmdir(dpath);
    }
#else
    (void)base_dir;
    g_skip++;
    printf("[SKIP] apple-hooks-check: macOS/iOS host required (detected %s)\n", platform_tag());
#endif
}

typedef struct HintCapture {
    int calls;
    char store_id[128];
    char query_tag[128];
    uint64_t gen;
} HintCapture;

static void capture_hint_cb(void *ctx, const char *sid, const char *qtag, uint64_t gen) {
    HintCapture *c = (HintCapture *)ctx;
    c->calls++;
    snprintf(c->store_id, sizeof(c->store_id), "%s", sid ? sid : "");
    snprintf(c->query_tag, sizeof(c->query_tag), "%s", qtag ? qtag : "");
    c->gen = gen;
}

static void check_touch_bridge_smoke(void) {
    char s64[65], s65[66], s120[121];
    memset(s64, 'a', 64); s64[64] = '\0';
    memset(s65, 'b', 65); s65[65] = '\0';
    memset(s120, 'c', 120); s120[120] = '\0';
    CHECK_TRUE(adm_bridge_validate_store_id("a") == ADM_OK && adm_bridge_validate_store_id("Feed_Store-01") == ADM_OK &&
                   adm_bridge_validate_store_id(s64) == ADM_OK, "valid storeIds");
    CHECK_TRUE(adm_raw_name_valid(s65) && adm_raw_name_valid(s120), "standalone raw name accepts 65/120 bytes");
    const char *bad_ids[] = { s65, s120, "", NULL, "bad.name", "bad/name", "bad name" };
    for (size_t i = 0; i < sizeof(bad_ids) / sizeof(bad_ids[0]); i++) {
        CHECK_TRUE(adm_bridge_validate_store_id(bad_ids[i]) != ADM_OK, "bridge rejects invalid storeId");
    }
    CHECK_TRUE(adm_bridge_query_tag_valid("feed.list:v1") && adm_bridge_query_tag_valid(s64), "valid queryTags");
    const char *bad_tags[] = { s65, "", "a..b", "..", "a/b" };
    for (size_t i = 0; i < sizeof(bad_tags) / sizeof(bad_tags[0]); i++) {
        CHECK_TRUE(!adm_bridge_query_tag_valid(bad_tags[i]), "invalid queryTag rejected");
    }
    HintCapture cap = {0};
    CHECK_TRUE(adm_bridge_emit_hint("notes_db", "recent.items:v2", 42u, capture_hint_cb, &cap) == ADM_OK, "adm_bridge_emit_hint valid");
    CHECK_TRUE(cap.calls == 1 && strcmp(cap.store_id, "notes_db") == 0 && strcmp(cap.query_tag, "recent.items:v2") == 0 && cap.gen == 42u,
               "hint callback received exact metadata");
    CHECK_TRUE(adm_bridge_emit_hint(s65, "recent.items:v2", 43u, capture_hint_cb, &cap) != ADM_OK &&
                   adm_bridge_emit_hint("notes_db", "bad..tag", 44u, capture_hint_cb, &cap) != ADM_OK && cap.calls == 1,
               "invalid emit_hint rejected without invoking callback");
    g_pass++;
    printf("[PASS] touch-bridge-db-smoke (platform=%s, store_id_max=64, rejected_65_120=true)\n", platform_tag());
}

int main(int argc, char **argv) {
    char tmp_tmpl[512];
    const char *base_dir = NULL;
    bool owned_tmp = false;

    if (argc >= 2 && argv[1] != NULL && argv[1][0] != '\0') {
        base_dir = argv[1];
    } else {
        const char *tmp = getenv("TMPDIR");
        if (tmp == NULL || tmp[0] == '\0') {
            tmp = "/tmp";
        }
        int n = snprintf(tmp_tmpl, sizeof(tmp_tmpl), "%s/adm_pqual.XXXXXX", tmp);
        if (n <= 0 || (size_t)n >= sizeof(tmp_tmpl)) {
            fprintf(stderr, "[FAIL] tmp path overflow\n");
            return 1;
        }
        base_dir = mkdtemp(tmp_tmpl);
        if (base_dir == NULL) {
            perror("mkdtemp");
            return 1;
        }
        owned_tmp = true;
    }

    check_dirlock(base_dir);
    check_boot_id(base_dir);
    check_dirflush(base_dir);
    check_android_class_detect(base_dir);
    check_apple_hooks(base_dir);
    check_touch_bridge_smoke();

    if (owned_tmp) {
        (void)rmdir(base_dir);
    }

    if (g_fail > 0) {
        fprintf(stderr, "[FAIL] platform_qual_checks (%d passed, %d skipped, %d failed)\n",
                g_pass, g_skip, g_fail);
        return 1;
    }
    printf("[PASS] platform_qual_checks (%d passed, %d skipped, 0 failed)\n", g_pass, g_skip);
    return 0;
}
