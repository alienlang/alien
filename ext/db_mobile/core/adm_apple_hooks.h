/*
 * AlienDB Mobile Native C11 Core: Apple platform hooks (iOS/macOS).
 * Provides backup exclusion (S10), data protection, available memory admission
 * (non-simulator iOS), and kern.bootsessionuuid boot identifier.
 * On non-Apple POSIX platforms, adm_store_posix.c supplies portable C11 stubs.
 */
#ifndef ADM_APPLE_HOOKS_H
#define ADM_APPLE_HOOKS_H

#include "adm_types.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Set NSURLIsExcludedFromBackupKey = YES on path (Storage Design section 6.7). */
AdmStatus adm_apple_exclude_backup(const char *path);

/* Apply NSFileProtectionCompleteUntilFirstUserAuthentication on path (section 12). */
AdmStatus adm_apple_set_protection(const char *path);

/* Return os_proc_available_memory() on non-simulator iOS devices, else UINT64_MAX (section 8). */
uint64_t adm_apple_proc_available_memory(void);

/* Read kern.bootsessionuuid into out[0..cap-1]; returns true if valid (section 6.4). */
bool adm_apple_read_boot_id(char *out, size_t cap);

#ifdef __cplusplus
}
#endif

#endif /* ADM_APPLE_HOOKS_H */
