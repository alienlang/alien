/*
 * AlienDB Mobile Native C11 Core: Apple platform hooks (macOS + iOS).
 * Uses pure POSIX Darwin syscalls (`setxattr`, `fcntl(F_SETPROTECTIONCLASS)`, `sysctlbyname`,
 * `os_proc_available_memory`) instead of Objective-C/CoreFoundation `NSURL` / `NSFileManager`
 * so every hook is 100% fork-safe (zero CoreFoundation fork()-without-exec() abort) and zero-alloc.
 * Guarded by #ifdef __APPLE__ so non-Apple builds compile cleanly with pure C11.
 */
#include "adm_apple_hooks.h"

#ifdef __APPLE__

#include <TargetConditionals.h>
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/sysctl.h>
#include <sys/xattr.h>
#include <unistd.h>

#if TARGET_OS_IPHONE && !TARGET_OS_SIMULATOR && !TARGET_OS_MACCATALYST
#include <os/proc.h>
#endif

/* Exact Apple binary plist (`bplist00`) encoding string `"com.apple.backupd"` (61 bytes),
 * matching `NSURLIsExcludedFromBackupKey` / `CSBackupSetItemExcluded` on macOS & iOS APFS. */
static const uint8_t ADM_APPLE_BACKUP_EXCLUDE_PLIST[61] = {
    0x62, 0x70, 0x6c, 0x69, 0x73, 0x74, 0x30, 0x30, 0x5f, 0x10, 0x11, 0x63, 0x6f, 0x6d, 0x2e, 0x61,
    0x70, 0x70, 0x6c, 0x65, 0x2e, 0x62, 0x61, 0x63, 0x6b, 0x75, 0x70, 0x64, 0x08, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x1c
};

AdmStatus adm_apple_exclude_backup(const char *path) {
    if (path == NULL || path[0] == '\0') {
        return ADM_ERR_BAD_ARG;
    }
    int rc = setxattr(path, "com.apple.metadata:com_apple_backup_excludeItem",
                      ADM_APPLE_BACKUP_EXCLUDE_PLIST, sizeof(ADM_APPLE_BACKUP_EXCLUDE_PLIST),
                      0u, 0);
    return (rc == 0) ? ADM_OK : ADM_ERR_PERSIST_FAILED;
}

AdmStatus adm_apple_set_protection(const char *path) {
    if (path == NULL || path[0] == '\0') {
        return ADM_ERR_BAD_ARG;
    }
#if TARGET_OS_IPHONE && !TARGET_OS_MACCATALYST && defined(F_SETPROTECTIONCLASS)
    /* PROTECTION_CLASS_C == 3 == NSFileProtectionCompleteUntilFirstUserAuthentication. */
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        return ADM_ERR_PERSIST_FAILED;
    }
    int rc = fcntl(fd, F_SETPROTECTIONCLASS, 3);
    int saved_err = errno;
    close(fd);
    /* iOS Simulator APFS on macOS host returns ENOTSUP/ENOTTY for iOS data-protection classes; treat as benign. */
#if TARGET_OS_SIMULATOR
    if (rc != 0 && (saved_err == ENOTSUP || saved_err == ENOTTY || saved_err == EINVAL)) {
        return ADM_OK;
    }
#endif
    (void)saved_err;
    return (rc == 0) ? ADM_OK : ADM_ERR_PERSIST_FAILED;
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
