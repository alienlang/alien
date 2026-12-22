/* C ABI and POSIX callback adapter for the Alien POSIX fault suite. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.h"
#include <errno.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

_Static_assert(sizeof(void *) == 8u && sizeof(ssize_t) == 8u && sizeof(off_t) == 8u &&
               sizeof(size_t) == 8u && sizeof(int) == 4u && sizeof(bool) == 1u,
               "POSIX fault suite requires a 64-bit C ABI");
/* AdmConfig, AdmSealKeyConfig, AdmSlotHeader, AdmStoreHandle and AdmCreateFiles
 * offsets are checked in the linked adm_test_posix_shim.c. */

/* Production exposes this hook only in ADM_TEST_FAULT_INJECT builds. */
typedef ssize_t (*AdmTestPwriteHookFn)(int, const char *, const uint8_t *, size_t, uint64_t, int *);
extern AdmTestPwriteHookFn g_adm_test_pwrite_hook;
static void *adm_fault_write_ctx;

void adm_fault_set_pwrite(AdmTestPwriteHookFn hook, void *ctx) {
    adm_fault_write_ctx = ctx;
    g_adm_test_pwrite_hook = hook;
}
void adm_fault_clear_pwrite(void) { adm_fault_set_pwrite(NULL, NULL); }
void *adm_fault_pwrite_state(void) { return adm_fault_write_ctx; }
int adm_fault_errno(bool quota) { return quota ? ENOSPC : EIO; }

ssize_t adm_fault_pwrite(int fd, const void *buf, size_t n, uint64_t off, int *err) {
    ssize_t rc = pwrite(fd, buf, n, (off_t)off);
    if (rc < 0) *err = errno;
    return rc;
}
ssize_t adm_fault_pread(int fd, void *buf, size_t n, uint64_t off, int *err) {
    ssize_t rc = pread(fd, buf, n, (off_t)off);
    if (rc < 0) *err = errno;
    return rc;
}

AdmStatus adm_fault_open_store(AdmStore *st, const char *name, bool rw, AdmStoreHandle *h) {
    const AdmStoreOpenOpts opts = {rw, false};
    return adm_store_open_edition(st, name, &opts, h);
}
void adm_fault_set_class(AdmStore *st, int cls) { st->faults.override_class = cls; }
void adm_fault_reset(AdmStore *st) {
    adm_store_reset_faults(st);
    adm_fault_set_class(st, ADM_DUR_CLASS_POWER);
}
void adm_fault_boot(AdmStore *st, const char *boot) {
    adm_fault_set_class(st, ADM_DUR_CLASS_POWER);
    if (boot[0] != '\0') {
        st->faults.override_boot_mode = 1;
        snprintf(st->faults.override_boot_id, sizeof(st->faults.override_boot_id), "%s", boot);
    }
}
void adm_fault_arm(AdmStore *st, bool flush, const char *name, int err) {
    st->faults.fail_op = flush ? ADM_FAULT_FILE_FLUSH : ADM_FAULT_FILE_WRITE;
    st->faults.fail_match_name = name;
    st->faults.fail_errno = err;
    st->faults.fail_countdown = 0;
    st->faults.fail_once = true;
}
bool adm_fault_active_log(const AdmStoreHandle *h, uint64_t seq) {
    return h->active_log_fd >= 0 && h->active_log_seq == seq;
}
void adm_fault_set_step(AdmStore *st, AdmStepHookFn hook, void *ctx) {
    st->faults.step_hook = hook;
    st->faults.step_hook_ctx = ctx;
}
void adm_fault_wipe(void *p, size_t n) { adm_seal_wipe_bytes(p, n); }
int adm_fault_kill(int pid) {
    /* Only target a confirmed child PID, never a process group or wildcard. */
    if (pid <= 0) { errno = EINVAL; return -1; }
    return kill(pid, SIGKILL);
}
bool adm_fault_was_killed(int status) { return WIFSIGNALED(status) && WTERMSIG(status) == SIGKILL; }
bool adm_fault_exited_success(int status) { return WIFEXITED(status) && WEXITSTATUS(status) == 0; }
bool adm_fault_is_eintr(int err) { return err == EINTR; }

/* Keep the native clock and pollfd representations on the C side of the ABI. */
static int64_t monotonic_ms(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return -1;
    return (int64_t)ts.tv_sec * 1000 + (int64_t)(ts.tv_nsec / 1000000L);
}
bool adm_fault_read_notification(int fd, void *buf, size_t len) {
    const char *env = getenv("ADM_FAULT_TIMEOUT_MS");
    long timeout = env ? strtol(env, NULL, 10) : 0;
    if (timeout < 5000 || timeout > 600000) timeout = 45000;
    int64_t now = monotonic_ms();
    if (now < 0) return false;
    int64_t deadline = now + timeout;
    uint8_t *p = buf;
    while (len > 0) {
        now = monotonic_ms();
        if (now < 0 || now >= deadline) return false;
        struct pollfd pfd = {.fd = fd, .events = POLLIN};
        int pr = poll(&pfd, 1u, (int)(deadline - now));
        if (pr < 0 && errno == EINTR) continue;
        if (pr <= 0) return false;
        ssize_t n = read(fd, p, len);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return false;
        p += n;
        len -= (size_t)n;
    }
    return true;
}
bool adm_fault_write_notification(int fd, const void *buf, size_t len) {
    const uint8_t *p = buf;
    while (len > 0) {
        ssize_t n = write(fd, p, len);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return false;
        p += n;
        len -= (size_t)n;
    }
    return true;
}

/* Notify Alien after successful real syncs; do not replace the production I/O. */
typedef void (*AdmTestSyncHook)(int fd, bool directory);
#if defined(ADM_TEST_WRAP_SYNC)
static AdmTestSyncHook adm_fault_sync_hook;
void adm_fault_set_sync(AdmTestSyncHook hook) { adm_fault_sync_hook = hook; }
bool adm_fault_sync_available(void) { return true; }
extern int __real_fsync(int fd);
extern int __real_fdatasync(int fd);
int __wrap_fsync(int fd) {
    int rc = __real_fsync(fd);
    if (rc == 0 && adm_fault_sync_hook != NULL) {
        struct stat st;
        if (fstat(fd, &st) == 0 && S_ISDIR(st.st_mode)) adm_fault_sync_hook(fd, true);
    }
    return rc;
}
int __wrap_fdatasync(int fd) {
    int rc = __real_fdatasync(fd);
    if (rc == 0 && adm_fault_sync_hook != NULL) adm_fault_sync_hook(fd, false);
    return rc;
}
#else
void adm_fault_set_sync(AdmTestSyncHook hook) { (void)hook; }
bool adm_fault_sync_available(void) { return false; }
#endif
