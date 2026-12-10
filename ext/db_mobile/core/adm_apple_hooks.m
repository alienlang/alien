/*
 * AlienDB Mobile Native C11 Core: Apple platform Objective-C hooks.
 * Guarded by #ifdef __APPLE__ so non-Apple builds compile cleanly with pure C11.
 */
#include "adm_apple_hooks.h"

#ifdef __APPLE__

#import <Foundation/Foundation.h>
#import <TargetConditionals.h>
#include <sys/sysctl.h>
#include <string.h>

#if TARGET_OS_IPHONE && !TARGET_OS_SIMULATOR && !TARGET_OS_MACCATALYST
#include <os/proc.h>
#endif

AdmStatus adm_apple_exclude_backup(const char *path) {
    if (path == NULL || path[0] == '\0') {
        return ADM_ERR_BAD_ARG;
    }
    @autoreleasepool {
        NSString *nsPath = [NSString stringWithUTF8String:path];
        if (nsPath == nil) {
            return ADM_ERR_BAD_ARG;
        }
        NSURL *url = [NSURL fileURLWithPath:nsPath];
        NSError *err = nil;
        BOOL ok = [url setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:&err];
        return ok ? ADM_OK : ADM_ERR_PERSIST_FAILED;
    }
}

AdmStatus adm_apple_set_protection(const char *path) {
    if (path == NULL || path[0] == '\0') {
        return ADM_ERR_BAD_ARG;
    }
#if TARGET_OS_IPHONE && !TARGET_OS_MACCATALYST
    @autoreleasepool {
        NSString *nsPath = [NSString stringWithUTF8String:path];
        if (nsPath == nil) {
            return ADM_ERR_BAD_ARG;
        }
        NSDictionary *attrs = @{NSFileProtectionKey: NSFileProtectionCompleteUntilFirstUserAuthentication};
        NSError *err = nil;
        BOOL ok = [[NSFileManager defaultManager] setAttributes:attrs ofItemAtPath:nsPath error:&err];
        return ok ? ADM_OK : ADM_ERR_PERSIST_FAILED;
    }
#else
    (void)path;
    return ADM_OK;
#endif
}

uint64_t adm_apple_proc_available_memory(void) {
#if TARGET_OS_IPHONE && !TARGET_OS_SIMULATOR && !TARGET_OS_MACCATALYST
    if (@available(iOS 13.0, *)) {
        size_t avail = os_proc_available_memory();
        /* os_proc_available_memory() returns 0 when no jetsam limit is reported. */
        return (avail > 0u) ? (uint64_t)avail : UINT64_MAX;
    }
    return UINT64_MAX;
#else
    return UINT64_MAX;
#endif
}

bool adm_apple_read_boot_id(char *out, size_t cap) {
    if (out == NULL || cap < 2u) {
        return false;
    }
    char buf[ADM_MAX_BOOT_BYTES + 1];
    size_t len = sizeof(buf);
    if (sysctlbyname("kern.bootsessionuuid", buf, &len, NULL, 0) != 0 || len == 0u) {
        return false;
    }
    if (len >= sizeof(buf)) {
        len = sizeof(buf) - 1u;
    }
    buf[len] = '\0';
    while (len > 0u && (buf[len - 1u] == '\n' || buf[len - 1u] == '\r' || buf[len - 1u] == '\0')) {
        buf[--len] = '\0';
    }
    if (!adm_boot_id_valid(buf) || len + 1u > cap) {
        return false;
    }
    memcpy(out, buf, len + 1u);
    return true;
}

#endif /* __APPLE__ */
