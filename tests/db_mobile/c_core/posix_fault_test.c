/* C entry points of the Alien POSIX fault suite: a hook variable of the store and the sync calls that the linker wraps. */
#ifndef _GNU_SOURCE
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
#define SYNC_WRAP(name, data) \
    extern int __real_##name(int fd); \
    int __wrap_##name(int fd) { \
        int rc = __real_##name(fd); \
        if (rc == 0 && g_sync_hook) g_sync_hook(fd, data); \
        return rc; \
    }
SYNC_WRAP(fsync, false)
SYNC_WRAP(fdatasync, true)
#else
bool adm_fault_set_sync(AdmTestSyncHook hook) { (void)hook; return false; }
#endif
