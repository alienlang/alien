/* C entry points of the Alien POSIX fault suite: a hook variable of the store and the sync calls that the linker wraps. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.h"
#include <sys/types.h>

/* The store defines this hook only in ADM_TEST_FAULT_INJECT builds. */
typedef ssize_t (*AdmTestPwriteHookFn)(int, const char *, const uint8_t *, size_t, uint64_t, int *);
extern AdmTestPwriteHookFn g_adm_test_pwrite_hook;
void adm_fault_set_pwrite(AdmTestPwriteHookFn hook) { g_adm_test_pwrite_hook = hook; }

/* Called with the descriptor after each successful real sync; data is true for fdatasync. */
typedef void (*AdmTestSyncHook)(int fd, bool data);
#if defined(ADM_TEST_WRAP_SYNC)
static AdmTestSyncHook g_sync_hook;
bool adm_fault_set_sync(AdmTestSyncHook hook) { g_sync_hook = hook; return true; }
extern int __real_fsync(int fd);
extern int __real_fdatasync(int fd);
int __wrap_fsync(int fd) {
    int rc = __real_fsync(fd);
    if (rc == 0 && g_sync_hook != NULL) g_sync_hook(fd, false);
    return rc;
}
int __wrap_fdatasync(int fd) {
    int rc = __real_fdatasync(fd);
    if (rc == 0 && g_sync_hook != NULL) g_sync_hook(fd, true);
    return rc;
}
#else
bool adm_fault_set_sync(AdmTestSyncHook hook) { (void)hook; return false; }
#endif
