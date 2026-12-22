/* Shared fixed-signature POSIX, header-derived layout, and uint8_t C-ABI shim for tests/db_mobile/. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.h"
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#if defined(__linux__)
#include <sys/sysmacros.h>
#endif

/* Compile-time ABI layout verification for every struct size/offset literal relied on by Pure-Alien suites. */
_Static_assert(sizeof(size_t) == 8u && sizeof(void *) == 8u, "64-bit LP64 ABI required");
_Static_assert(sizeof(struct timespec) == 16u && offsetof(struct timespec, tv_sec) == 0u &&
               offsetof(struct timespec, tv_nsec) == 8u &&
               sizeof(((struct timespec *)0)->tv_sec) == 8u &&
               sizeof(((struct timespec *)0)->tv_nsec) == 8u, "struct timespec layout mismatch");
_Static_assert(sizeof(struct utsname) <= 2048u && offsetof(struct utsname, sysname) == 0u,
               "struct utsname layout mismatch");
_Static_assert(offsetof(AdmFaultHooks, override_class) == 0u && offsetof(AdmFaultHooks, override_free_space) == 8u &&
               offsetof(AdmFaultHooks, override_boot_mode) == 16u && offsetof(AdmFaultHooks, override_boot_id) == 20u &&
               offsetof(AdmFaultHooks, override_mountinfo) == 152u && offsetof(AdmFaultHooks, fail_op) == 160u &&
               offsetof(AdmFaultHooks, fail_match_name) == 168u && offsetof(AdmFaultHooks, fail_errno) == 176u &&
               offsetof(AdmFaultHooks, fail_countdown) == 180u && offsetof(AdmFaultHooks, fail_once) == 184u &&
               offsetof(AdmFaultHooks, flush_file_count) == 208u && offsetof(AdmFaultHooks, flush_dir_count) == 216u &&
               offsetof(AdmFaultHooks, class_probe_count) == 224u, "AdmFaultHooks layout mismatch");
_Static_assert(offsetof(AdmStoreHandle, enc_name) == 129u && offsetof(AdmStoreHandle, ed_id) == 370u &&
               offsetof(AdmStoreHandle, writable) == 400u && offsetof(AdmStoreHandle, dur_degraded) == 401u &&
               offsetof(AdmStoreHandle, was_unstable) == 402u && offsetof(AdmStoreHandle, stable_valid) == 403u &&
               offsetof(AdmStoreHandle, poisoned) == 417u && offsetof(AdmStoreHandle, dir_dirty) == 418u &&
               offsetof(AdmStoreHandle, m0_fd) == 432u && offsetof(AdmStoreHandle, m1_fd) == 436u &&
               offsetof(AdmStoreHandle, ed_stat_valid) == 456u, "AdmStoreHandle layout mismatch");
_Static_assert(sizeof(AdmCreateFiles) == 48u && offsetof(AdmCreateFiles, genesis) == 0u &&
               offsetof(AdmCreateFiles, genesis_len) == 8u && offsetof(AdmCreateFiles, log1_hdr) == 16u &&
               offsetof(AdmCreateFiles, log1_hdr_len) == 24u && offsetof(AdmCreateFiles, manifest0) == 32u &&
               offsetof(AdmCreateFiles, manifest0_len) == 40u, "AdmCreateFiles layout mismatch");
_Static_assert(sizeof(AdmStoreOpenOpts) <= 8u && offsetof(AdmStoreOpenOpts, require_writable) == 0u &&
               offsetof(AdmStoreOpenOpts, read_only_requested) == 1u, "AdmStoreOpenOpts layout mismatch");
_Static_assert(sizeof(AdmCreationRec) <= 280u && offsetof(AdmCreationRec, mode) == 0u &&
               offsetof(AdmCreationRec, cls) == 1u && offsetof(AdmCreationRec, heap_budget) == 8u &&
               offsetof(AdmCreationRec, ed_id) == 16u && offsetof(AdmCreationRec, enc_name) == 33u, "AdmCreationRec layout mismatch");
_Static_assert(sizeof(AdmDestroyRec) == 260u && offsetof(AdmDestroyRec, mode) == 0u && offsetof(AdmDestroyRec, cls) == 1u &&
               offsetof(AdmDestroyRec, ed_id) == 2u && offsetof(AdmDestroyRec, enc_name) == 19u, "AdmDestroyRec layout mismatch");
_Static_assert(sizeof(AdmWriteFailedRec) == 388u && offsetof(AdmWriteFailedRec, boot_known) == 0u &&
               offsetof(AdmWriteFailedRec, boot_id) == 1u && offsetof(AdmWriteFailedRec, ed_id) == 130u &&
               offsetof(AdmWriteFailedRec, enc_name) == 147u, "AdmWriteFailedRec layout mismatch");
_Static_assert(sizeof(AdmSlotHeader) == 24u && offsetof(AdmSlotHeader, generation) == 0u &&
               offsetof(AdmSlotHeader, dur_mode) == 8u && offsetof(AdmSlotHeader, dur_class) == 9u &&
               offsetof(AdmSlotHeader, heap_budget) == 16u, "AdmSlotHeader layout mismatch");
_Static_assert(sizeof(AdmEdClass) <= 944u && offsetof(AdmEdClass, state) == 0u &&
               offsetof(AdmEdClass, has_destroying) == 21u && offsetof(AdmEdClass, evidence_of_use) == 856u, "AdmEdClass layout mismatch");
_Static_assert(sizeof(AdmConfig) == 32u && offsetof(AdmConfig, root_dir) == 0u && offsetof(AdmConfig, container_dir) == 8u &&
               offsetof(AdmConfig, process_budget_bytes) == 16u && offsetof(AdmConfig, max_open_slots) == 24u &&
               offsetof(AdmConfig, reserved) == 28u, "AdmConfig layout mismatch");
_Static_assert(sizeof(AdmSealKeyConfig) == 64u && offsetof(AdmSealKeyConfig, db_id) == 0u &&
               offsetof(AdmSealKeyConfig, db_id_len) == 8u && offsetof(AdmSealKeyConfig, dek_atrest) == 16u &&
               offsetof(AdmSealKeyConfig, dek_atrest_len) == 24u && offsetof(AdmSealKeyConfig, group_id) == 32u &&
               offsetof(AdmSealKeyConfig, dek_sync) == 40u && offsetof(AdmSealKeyConfig, dek_sync_len) == 48u &&
               offsetof(AdmSealKeyConfig, min_generation) == 56u, "AdmSealKeyConfig layout mismatch");
_Static_assert(sizeof(AdmOpenOpts) == 24u && offsetof(AdmOpenOpts, require_writable) == 0u &&
               offsetof(AdmOpenOpts, mmap_override) == 4u && offsetof(AdmOpenOpts, open_defs_mv) == 8u &&
               offsetof(AdmOpenOpts, open_defs_mv_len) == 16u, "AdmOpenOpts layout mismatch");
_Static_assert(sizeof(AdmOpenOptsV2) == 40u && offsetof(AdmOpenOptsV2, struct_size) == 0u &&
               offsetof(AdmOpenOptsV2, abi_version) == 4u && offsetof(AdmOpenOptsV2, require_writable) == 8u &&
               offsetof(AdmOpenOptsV2, mmap_override) == 12u && offsetof(AdmOpenOptsV2, open_defs_mv) == 16u &&
               offsetof(AdmOpenOptsV2, open_defs_mv_len) == 24u && offsetof(AdmOpenOptsV2, open_verify) == 32u &&
               offsetof(AdmOpenOptsV2, seg_format_override) == 36u, "AdmOpenOptsV2 layout mismatch");

int adm_t_open(const char *p, int flags, uint32_t mode) { return open(p, flags, (mode_t)mode); }
int adm_t_openat(int dfd, const char *nm, int flags, uint32_t mode) { return openat(dfd, nm, flags, (mode_t)mode); }
int adm_t_fcntl_cmd(int fd, int cmd) { return fcntl(fd, cmd); }
int adm_t_unlinkat(int dfd, const char *nm, int is_dir) { return unlinkat(dfd, nm, is_dir ? AT_REMOVEDIR : 0); }

int adm_t_flag(int id) {
    switch (id) {
        case 1: return O_RDONLY | O_DIRECTORY | O_CLOEXEC;
        case 2: return O_CREAT | O_TRUNC | O_WRONLY | O_NOFOLLOW | O_CLOEXEC;
        case 3: return O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC;
        case 4: return O_WRONLY | O_CLOEXEC;
        case 5: return O_CREAT | O_RDWR | O_TRUNC | O_CLOEXEC;
        case 6: return O_RDONLY | O_CLOEXEC | O_NOFOLLOW;
        case 7: return O_RDWR | O_CLOEXEC | O_NOFOLLOW;
        case 8: return F_GETFD;
        case 9:
#if defined(__APPLE__) && defined(F_FULLFSYNC)
            return F_FULLFSYNC;
#else
            return -1;
#endif
        case 10: return (int)CLOCK_MONOTONIC;
        case 11: return AT_REMOVEDIR;
        case 12: return LOCK_EX | LOCK_NB;
        case 13: return O_CREAT | O_WRONLY | O_TRUNC | O_CLOEXEC;
        case 14: return O_RDONLY | O_CLOEXEC;
        case 15: return O_WRONLY | O_APPEND;
        default: return -1;
    }
}

int adm_t_errno_is_wouldblock(int e) { return (e == EWOULDBLOCK || e == EAGAIN) ? 1 : 0; }
int adm_t_flock_try_ex(int fd, int *out_errno) {
    int rc = flock(fd, LOCK_EX | LOCK_NB);
    if (out_errno) *out_errno = (rc == 0) ? 0 : errno;
    return rc;
}
int adm_t_waitpid_eintr(int pid, int *out_st) {
    int st = 0;
    pid_t r;
    do { r = waitpid((pid_t)pid, &st, 0); } while (r < 0 && errno == EINTR);
    if (out_st) *out_st = st;
    return (int)r;
}
const char *adm_t_tmpdir(void) {
    const char *t = getenv("TMPDIR");
    return (t != NULL && t[0] != '\0') ? t : "/tmp";
}

/* Error-distinguishing POSIX directory iterator: 1=entry, 0=clean EOF, -1=error (errno!=0 or overflow). */
void *adm_t_opendir(const char *p) { return (void *)opendir(p); }
int adm_t_readdir_next(void *dp, char *out_name, size_t cap) {
    if (!dp || !out_name || cap == 0u) return -1;
    errno = 0;
    struct dirent *de = readdir((DIR *)dp);
    if (!de) return (errno == 0) ? 0 : -1;
    size_t n = strlen(de->d_name);
    if (n + 1u > cap) return -1;
    memcpy(out_name, de->d_name, n + 1u);
    return 1;
}
int adm_t_closedir(void *dp) { return dp ? closedir((DIR *)dp) : -1; }

/* Classify path without following symlinks: 0=ENOENT, 1=REG, 2=DIR, 3=LNK, 4=OTHER, -1=ERR. */
int adm_t_lstat_kind(const char *p, int64_t *out_sz) {
    struct stat st;
    if (out_sz) *out_sz = 0;
    if (lstat(p, &st) != 0) return (errno == ENOENT) ? 0 : -1;
    if (out_sz) *out_sz = (int64_t)st.st_size;
    if (S_ISLNK(st.st_mode)) return 3;
    if (S_ISDIR(st.st_mode)) return 2;
    if (S_ISREG(st.st_mode)) return 1;
    return 4;
}
int64_t adm_t_file_size(const char *p) { struct stat st; return (stat(p, &st) == 0) ? (int64_t)st.st_size : -1; }
int adm_t_is_reg_0600_nlink1(const char *p) {
    struct stat st;
    return (stat(p, &st) == 0 && S_ISREG(st.st_mode) && (st.st_mode & 0777) == 0600 && st.st_nlink == 1) ? 1 : 0;
}
int adm_t_dev_maj_min(const char *p, uint64_t *out2) {
#if defined(__linux__)
    struct stat st;
    if (stat(p, &st) != 0) return 0;
    out2[0] = (uint64_t)major(st.st_dev); out2[1] = (uint64_t)minor(st.st_dev);
    return 1;
#else
    (void)p; (void)out2; return 0;
#endif
}
int adm_t_flip_byte_at(const char *p, int64_t off, int mask) {
    int fd = open(p, O_RDWR | O_CLOEXEC | O_NOFOLLOW);
    if (fd < 0) return 0;
    uint8_t b = 0u;
    int ok = (pread(fd, &b, 1u, (off_t)off) == 1);
    if (ok) { b ^= (uint8_t)mask; ok = (pwrite(fd, &b, 1u, (off_t)off) == 1); (void)fsync(fd); }
    close(fd);
    return ok;
}
int32_t adm_t_write_slot_umask0(AdmStoreHandle *h, int idx, const uint8_t *s, size_t n) {
    mode_t old = umask(0);
    int32_t rc = adm_store_handle_write_manifest_slot(h, idx, s, n);
    umask(old);
    return rc;
}

/* Header-derived struct layouts and uint8_t C-ABI widening wrappers. */
size_t adm_t_sizeof_store(void) { return sizeof(AdmStore); }
size_t adm_t_sizeof_store_handle(void) { return sizeof(AdmStoreHandle); }
size_t adm_t_offsetof_faults(void) { return offsetof(AdmStore, faults); }
size_t adm_t_offsetof_ed_fd(void) { return offsetof(AdmStoreHandle, ed_fd); }
int adm_t_handle_cached_m(const AdmStoreHandle *h, uint64_t *out4) {
    if (!h || !out4) return 0;
    out4[0] = (uint64_t)(uintptr_t)h->cached_m0; out4[1] = (uint64_t)h->cached_m0_len;
    out4[2] = (uint64_t)(uintptr_t)h->cached_m1; out4[3] = (uint64_t)h->cached_m1_len;
    return 1;
}
int adm_t_store_root_ready(const AdmStore *st) { return st ? (int)st->ancestry_flushed_class : 0; }
void adm_t_handle_set_empty_ef_cache(AdmStoreHandle *h) {
    if (h) { h->cached_eng_valid = true; h->cached_eng_cnt = 0u; }
}
int32_t adm_t_store_create_edition(AdmStore *st, const char *nm, uint32_t dm, uint32_t dc, uint64_t hb,
                                   const AdmCreateFiles *cf, char *oid, size_t ocap) {
    return (int32_t)adm_store_create_edition(st, nm, (uint8_t)dm, (uint8_t)dc, hb, cf, oid, ocap);
}
uint32_t adm_t_store_detect_class(AdmStore *st) { return (uint32_t)adm_store_detect_class(st); }
uint32_t adm_t_store_parse_mountinfo_class(const char *txt, uint64_t maj, uint64_t min) {
    return (uint32_t)adm_store_parse_mountinfo_class(txt, (unsigned long)maj, (unsigned long)min);
}

static int g_fuzz_force_fail = 0;
void adm_t_fuzz_set_force_fail(int v) { g_fuzz_force_fail = (v != 0); }
int adm_t_fuzz_get_force_fail(void) { return g_fuzz_force_fail; }

#ifdef ADM_FUZZ_LIBFUZZER
extern int32_t alien_lib_init(void);
extern int32_t adm_fuzz_one_input(const uint8_t *data, size_t size);
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    static int s_init = 0;
    if (data == NULL && size > 0u) abort();
    if (size > 1048576u) return 0;
    if (!s_init) {
        if (alien_lib_init() != 0) abort();
        s_init = 1;
    }
    if (adm_fuzz_one_input(data, size) != 0) abort();
    return 0;
}
#endif
