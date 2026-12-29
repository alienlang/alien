/* AlienDB Mobile POSIX storage adapter. See docs/designs/db/alien-db-mobile-storage-design.md. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_store.h"
#include "adm_leaf_s.h"

/* Typed Alien-S leaf forward declarations (hidden, verbatim from adm_leaf_s.h callers). */
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
int64_t adm_s_adme_log_hdr_valid(const uint8_t *hdr_base, int64_t hdr_len, int64_t calc_crc);
int64_t adm_s_admn_fast_pair_decide(const uint8_t *g_hdr_base, int64_t g_hdr_len, const uint8_t *o_hdr_base, int64_t o_hdr_len, int64_t has_other);
int64_t adm_s_adrs_prefetch_targets(const uint8_t *hbuf_base, int64_t hbuf_len, int64_t file_sz, uint64_t *out_blocks);
int64_t adm_s_boot_id_op(uint8_t *dst_base, int64_t dst_len, const uint8_t *src_base, int64_t src_len, int64_t mode, int64_t flag);
int64_t adm_s_check_io_span(int64_t off, int64_t n);
int64_t adm_s_create_check_editions(const uint8_t *classes, int64_t clen, int64_t ed_cnt);
int64_t adm_s_destroy_plan_editions(const uint8_t *classes_base, int64_t classes_len, int64_t ed_cnt, int64_t adp_cls, int64_t strong_cls, uint8_t *out_mc);
int64_t adm_s_early_flush_op(uint8_t *tab_base, int64_t tab_len, const uint8_t *fname_base, int64_t fname_len, int64_t new_seq, int64_t mode);
int64_t adm_s_ed_flow(int64_t q, int64_t rc);
int64_t adm_s_ed_scan_classify_name(const uint8_t *dn_base, int64_t dn_len);
int64_t adm_s_ed_scan_step(const uint8_t *dn_base, int64_t dn_len, uint8_t *eng_base, int64_t eng_len, int64_t *state);
int64_t adm_s_file_step(uint8_t *h_base, int64_t h_len, const uint8_t *nm_base, int64_t nm_len, uint8_t *w_base, int64_t w_len, int64_t rc);
int64_t adm_s_fmt_log_name(int64_t seq, uint8_t *dst_base, int64_t dst_len);
int64_t adm_s_getdents64_next(const uint8_t *dbuf_base, int64_t dbuf_len, int64_t pos, int64_t *out);
int64_t adm_s_hex16_encode(const uint8_t *rnd8_base, int64_t rnd8_len, uint8_t *out_base, int64_t out_len, int64_t with_prefix);
int64_t adm_s_inproc_lock_op(uint8_t *locks_base, int64_t locks_len, const uint8_t *enc_name_base, int64_t enc_name_len, int64_t mode);
int64_t adm_s_log_ledger_op(uint8_t *logs_base, int64_t logs_len, int64_t log_seq, int64_t active_seq, int64_t init_off, int64_t mode);
int64_t adm_s_lru_cache_op(const uint8_t *cache_base, int64_t cache_len, const uint8_t *fname_base, int64_t fname_len, int64_t mode, int64_t *out);
int64_t adm_s_open_adopt(uint8_t *h_base, int64_t h_len, const uint8_t *ed_base, int64_t ed_len, int64_t ro, int64_t need, int64_t probed, int64_t quar);
int64_t adm_s_open_ed_eval(const uint8_t *ed_base, int64_t ed_len, int64_t mode, const int64_t *vals, int64_t *out);
int64_t adm_s_path_norm_and_contain(uint8_t *root_base, int64_t root_len, int64_t rlen, uint8_t *cont_base, int64_t cont_len, int64_t clen);
int64_t adm_s_path_split_parent(const uint8_t *path_base, int64_t path_len, int64_t leaf_cap, int64_t *out);
int64_t adm_s_prepare_plan(const uint8_t *h_base, int64_t h_len, int64_t armed);
int64_t adm_s_quar_has(const uint8_t *tab_base, int64_t tab_len, const uint8_t *enc_name_base, int64_t enc_name_len, const uint8_t *ed_id_base, int64_t ed_id_len);
int64_t adm_s_quar_mark(uint8_t *tab_base, int64_t tab_len, const uint8_t *enc_name_base, int64_t enc_name_len, const uint8_t *ed_id_base, int64_t ed_id_len);
int64_t adm_s_root_dir_plan(const uint8_t *root_base, int64_t root_len, const uint8_t *cont_base, int64_t cont_len, int64_t *out);
int64_t adm_s_seg_prefetch_spans(int64_t ssz, int64_t *out);
int64_t adm_s_statvfs_avail_bytes(int64_t bavail, int64_t frsize);
int64_t adm_s_store_fmt_name(uint8_t *dst_base, int64_t dst_len, int64_t mode, const int64_t *vals, const uint8_t *avoid_base, int64_t avoid_len);
int64_t adm_s_store_handle_guard(int64_t mode, const uint8_t *a_base, int64_t a_len, const uint8_t *b_base, int64_t b_len, const int64_t *vals);
int64_t adm_s_store_policy(int64_t mode, const int64_t *vals, int64_t *out);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <unistd.h>

#ifdef __APPLE__
#include <TargetConditionals.h>
#include <sys/sysctl.h>
#include <sys/xattr.h>
#if TARGET_OS_IPHONE && !TARGET_OS_SIMULATOR && !TARGET_OS_MACCATALYST
#include <os/proc.h>
#endif
#endif

#if defined(__linux__)
#include <sys/syscall.h>
#include <sys/random.h>
#include <sys/sysmacros.h>
#endif

#if defined(__APPLE__) && !defined(st_mtim)
#define st_mtim st_mtimespec
#endif
#if !O_NOFOLLOW || !O_CLOEXEC
#error "AlienDB Mobile POSIX storage requires O_NOFOLLOW and O_CLOEXEC"
#endif
#if !defined(__APPLE__) && !(defined(__linux__) && defined(O_PATH))
#error "AlienDB Mobile POSIX target requires Linux/Android O_PATH or Apple F_GETPATH (vec parent ancestry check)"
#endif

/* Portable non-Apple stubs for the private Apple hooks in adm_leaf_s.h; Apple implementation below. */
#ifndef __APPLE__
AdmStatus adm_apple_exclude_backup(const char *path) { (void)path; return ADM_OK; }
AdmStatus adm_apple_set_protection(const char *path) { (void)path; return ADM_OK; }
uint64_t adm_apple_proc_available_memory(void) { return UINT64_MAX; }
bool adm_apple_read_boot_id(char *out, size_t cap) { (void)out; (void)cap; return false; }
uint8_t adm_store_strongest_root_class(void) { return ADM_DUR_CLASS_POWER; }
#else
uint8_t adm_store_strongest_root_class(void) { return ADM_DUR_CLASS_TERM; }

/* Darwin SDK calls use the allocation-free policy in adm_apple_hooks_s.als. */
extern int64_t adm_apple_s_path_status(const uint8_t *path);
extern int64_t adm_apple_s_backup_plist(uint8_t *out, int64_t cap);
extern int64_t adm_apple_s_boot_id(uint8_t *out, int64_t cap, const uint8_t *raw, int64_t len);
extern uint64_t adm_apple_s_memory(uint64_t avail);

AdmStatus adm_apple_exclude_backup(const char *path) {
    AdmStatus status = (AdmStatus)adm_apple_s_path_status((const uint8_t *)path);
    if (status != ADM_OK) return status;
    uint8_t plist[61];
    int64_t len = adm_apple_s_backup_plist(plist, sizeof(plist));
    return len > 0 &&
           setxattr(path, "com.apple.metadata:com_apple_backup_excludeItem", plist, (size_t)len, 0, 0) == 0
               ? ADM_OK : ADM_ERR_PERSIST_FAILED;
}

AdmStatus adm_apple_set_protection(const char *path) {
    AdmStatus status = (AdmStatus)adm_apple_s_path_status((const uint8_t *)path);
    if (status != ADM_OK) return status;
#if TARGET_OS_IPHONE && !TARGET_OS_MACCATALYST && defined(F_SETPROTECTIONCLASS)
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return ADM_ERR_PERSIST_FAILED;
    /* PROTECTION_CLASS_C == NSFileProtectionCompleteUntilFirstUserAuthentication. */
    int rc = fcntl(fd, F_SETPROTECTIONCLASS, 3);
#if TARGET_OS_SIMULATOR
    int err = errno;
    if (rc != 0 && (err == ENOTSUP || err == ENOTTY || err == EINVAL)) rc = 0;
#endif
    close(fd);
    return rc == 0 ? ADM_OK : ADM_ERR_PERSIST_FAILED;
#else
    return ADM_OK;
#endif
}

uint64_t adm_apple_proc_available_memory(void) {
#if TARGET_OS_IPHONE && !TARGET_OS_SIMULATOR && !TARGET_OS_MACCATALYST
    if (__builtin_available(iOS 13.0, *)) return adm_apple_s_memory(os_proc_available_memory());
#endif
    return UINT64_MAX;
}

bool adm_apple_read_boot_id(char *out, size_t cap) {
    uint8_t buf[ADM_MAX_BOOT_BYTES + 1];
    size_t len = sizeof(buf);
    return cap <= INT64_MAX && sysctlbyname("kern.bootsessionuuid", buf, &len, NULL, 0) == 0 &&
           len <= sizeof(buf) && adm_apple_s_boot_id((uint8_t *)out, (int64_t)cap, buf, (int64_t)len) != 0;
}

#ifdef __aarch64__
/* Cores before A10 lack CRC32C. Probe before the first public codec call. */
__attribute__((constructor)) static void adm_apple_cpu(void) {
    int hw = 0;
    size_t len = sizeof(hw);
    (void)adm_codec_s_cpu(sysctlbyname("hw.optional.armv8_crc32", &hw, &len, NULL, 0) == 0 &&
                         len == sizeof(hw) && hw != 0);
}
#endif
#endif

/* Fault injection and descriptor-relative POSIX I/O. */

static bool fault_should_fail(AdmStore *store, AdmFaultOp op, const char *name, int *out_err) {
    if (!store || store->faults.fail_op != op) return false;
    AdmFaultHooks *f = &store->faults;
    int err = adm_sp_s_fault((uint32_t *)&f->fail_countdown, (const uint8_t *)name, (const uint8_t *)f->fail_match_name, f->fail_errno);
    if (err && f->fail_once) f->fail_op = ADM_FAULT_NONE;
    if (err && out_err) *out_err = err;
    return err != 0;
}

/* All descriptor-relative storage opens reject symlinks; nonexclusive file opens add O_NONBLOCK for FIFOs. */
static __attribute__((noinline)) int open_nf(int dir, const char *name, int flags) {
    return openat(dir, name, flags | O_CLOEXEC | O_NOFOLLOW, 0600);
}
#define open_dir_nf(d, n) open_nf(d, n, O_RDONLY | O_DIRECTORY)
#define open_ro_nf(d, n) open_nf(d, n, O_RDONLY | O_NONBLOCK)

/* Retire a transient fd without letting a close error replace the operation's result. */
static __attribute__((noinline)) int close_result(int fd, int result) {
    if (fd >= 0) close(fd);
    return result;
}

/* Share the close-and-invalidate sequence across pin transfers and open rollback. */
static __attribute__((noinline)) void close_fd_p(int *fd) {
    *fd = close_result(*fd, -1);
}

/* Zero-GC Alien-S name class: 1 = edition dir, 2 = S4-created engine file, 3 = later engine file, 0 = other/NULL. */
static __attribute__((noinline)) int64_t name_class(const char *n) {
    return n ? adm_sp_s_name_class((const uint8_t *)n, strnlen(n, 33)) : 0;
}

static void emit_step(AdmStore *store, const char *step_tag, const char *enc_name, const char *ed_id) {
    if (store != NULL && store->faults.step_hook != NULL) store->faults.step_hook(store->faults.step_hook_ctx, step_tag, enc_name, ed_id);
}

/* Platform errno values in adm_sp_s_errno_status slot order; the per-site policy (sites 0..19) lives in the leaf. */
static const int32_t k_errnos[17] = { ENOENT, ENOSPC, EDQUOT, ELOOP, ENOTDIR, EISDIR, ENXIO, EINVAL, ENOMEM,
                                      EAGAIN, EWOULDBLOCK, EOPNOTSUPP, ENOLCK, EEXIST, ESPIPE, EBADF, EROFS };

static __attribute__((noinline)) AdmStatus errno_status(int64_t site, int err) {
    return (AdmStatus)adm_sp_s_errno_status(site, err, (const uint8_t *)k_errnos, (int64_t)sizeof(k_errnos));
}

static inline int set_err(int *out_err, int e) { if (out_err != NULL) *out_err = e; return -1; }

#ifdef ADM_TEST_FAULT_INJECT
ssize_t (*g_adm_test_pwrite_hook)(int, const char *, const uint8_t *, size_t, uint64_t, int *) = NULL;
#endif

/* Only handle writes poison on failure. New-file callers must still flush torn best-effort markers. A NULL buf
 * writes len zeros, one page per call. */
static AdmStatus write_all(AdmStore *s, AdmStoreHandle *h, int fd, const char *name, const uint8_t *buf,
                           size_t len, uint64_t off) {
    uint8_t zeros[4096];
    if (!buf) memset(zeros, 0, sizeof(zeros));
    int err = adm_s_check_io_span(off, len) ? 0 : EOVERFLOW;
    if (!err) fault_should_fail(s, ADM_FAULT_FILE_WRITE, name, &err);
    for (size_t done = 0; !err && done < len; ) {
        const uint8_t *p = buf ? buf + done : zeros;
        size_t want = buf || len - done < sizeof(zeros) ? len - done : sizeof(zeros);
        ssize_t n;
#ifdef ADM_TEST_FAULT_INJECT
        if (g_adm_test_pwrite_hook != NULL) {
            int herr = 0;
            n = g_adm_test_pwrite_hook(fd, name, p, want, off + (uint64_t)done, &herr);
            if (n < 0) errno = (herr != 0) ? herr : EIO;
            else if ((size_t)n > want) { errno = EIO; n = -1; }
        } else
#endif
            n = pwrite(fd, p, want, (off_t)(off + done));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) err = n ? errno : EIO;
        else done += (size_t)n;
    }
    if (!err) return ADM_OK;
    if (h) h->poisoned = true;
    return errno_status(3, err);
}

static const uint64_t k_off_cur = UINT64_MAX; /* read at the descriptor's own offset */
enum { RANDOM_SOURCE = -2 }; /* Linux getrandom uses the same partial read and EINTR loop. */

/* Read at off or the current offset. Return 0 full, 1 short (EOF), -1 error (count untouched). */
static int pread_all(int fd, uint8_t *buf, size_t len, uint64_t off, size_t *out_read, int *out_err) {
    if (off != k_off_cur && !adm_s_check_io_span(off, len)) return set_err(out_err, EOVERFLOW);
    size_t done = 0;
    while (done < len) {
        ssize_t n =
#if defined(__linux__) && !defined(__ANDROID__)
            fd == RANDOM_SOURCE ? getrandom(buf + done, len - done, 0) :
#endif
            (off == k_off_cur) ? read(fd, buf + done, len - done) : pread(fd, buf + done, len - done, off + done);
        if (n < 0) { if (errno == EINTR) continue; return set_err(out_err, errno); }
        if (n == 0) break;
        done += (size_t)n;
    }
    if (out_read != NULL) *out_read = done;
    return done != len;
}

static int flush_fd_kind(AdmStore *store, int fd, const char *name, bool is_dir, int *out_err) {
    if (store != NULL) { if (is_dir) store->faults.flush_dir_count++; else store->faults.flush_file_count++; }
    int rc;
    if (fault_should_fail(store, is_dir ? ADM_FAULT_DIR_FLUSH : ADM_FAULT_FILE_FLUSH, name, out_err)) return -1;
#if defined(__APPLE__)
    do { rc = fsync(fd); } while (rc < 0 && errno == EINTR);
#else
    do { rc = is_dir ? fsync(fd) : fdatasync(fd); } while (rc < 0 && errno == EINTR);
#endif
    return (rc < 0) ? set_err(out_err, errno) : rc;
}
static int flush_dir_fd(AdmStore *store, int dirfd, const char *name, int *out_err) { return flush_fd_kind(store, dirfd, name, true, out_err); }

/* The pins of adm_s_file_step ignore open failure (-1), never a bad stat. Latch creation before stat, even on
 * rejection. Site 17 is file_size only: it uses fstatat directly, never this open path. */
enum { PIN_MANIFEST = -1, PIN_LOG = -2 };
static int open_reg_in_ed(int ed_fd, const char *fname, int acc, int site, uint64_t *out_sz, bool *dirty) {
    struct stat st;
    bool missed = dirty && (acc & O_CREAT) && fstatat(ed_fd, fname, &st, AT_SYMLINK_NOFOLLOW) < 0 && errno == ENOENT;
    int fd = open_nf(ed_fd, fname, acc | O_NONBLOCK);
    if (fd < 0) return site < 0 ? -1 : errno_status(site, errno);
    if (missed) *dirty = true;
    int rc = fstat(fd, &st) ? adm_sp_s_reg_stat(site, -1, 0, 0, out_sz)
                            : adm_sp_s_reg_stat(site, !!S_ISREG(st.st_mode), st.st_nlink, st.st_size, out_sz);
    return rc ? close_result(fd, rc) : fd;
}

/* Only directories and verified regular files may participate in a barrier. */
static int flush_named(AdmStore *store, int dirfd, const char *name, bool is_dir) {
    int fd = is_dir ? open_dir_nf(dirfd, name) : open_reg_in_ed(dirfd, name, O_RDONLY, 7, NULL, NULL);
    return fd < 0 ? -1 : close_result(fd, flush_fd_kind(store, fd, name, is_dir, NULL));
}

/* Verify entry type via fstatat(AT_SYMLINK_NOFOLLOW) before unlinkat (section 3.2): 1 found, 0 absent, else a status. */
static int safe_unlinkat(AdmStore *store, int dirfd, const char *name, bool want_dir) {
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_STAT, name, &ferr)) return errno_status(15, ferr);
    struct stat st;
    if (fstatat(dirfd, name, &st, AT_SYMLINK_NOFOLLOW) < 0) return errno_status(15, errno);
    if (S_ISLNK(st.st_mode) || (want_dir ? !S_ISDIR(st.st_mode) : !S_ISREG(st.st_mode))) return ADM_ERR_CORRUPT;
    if (fault_should_fail(store, ADM_FAULT_UNLINK, name, &ferr)) return ADM_ERR_PERSIST_FAILED;
    int rc = unlinkat(dirfd, name, want_dir ? AT_REMOVEDIR : 0) < 0 ? errno_status(15, errno) : ADM_OK;
    return rc ? rc : 1;
}

/* Effective boot id (the override in mode 1, unknown in mode 2, else the cached boot), borrowed in place: *out and
 * its length, or NULL and -1 when the boot is unknown (an unterminated or invalid override reads as unknown). */
static int64_t eff_boot(const AdmStore *store, const uint8_t **out) {
    const char *src = (store->faults.override_boot_mode == 1) ? store->faults.override_boot_id : store->boot_id;
    int64_t sl = (int64_t)strnlen(src, ADM_MAX_BOOT_BYTES + 1u);
    bool ok = (store->faults.override_boot_mode == 1) ? adm_sp_s_boot_ok((const uint8_t *)src, sl) != 0
            : ((store->faults.override_boot_mode != 2) && store->boot_known);
    *out = ok ? (const uint8_t *)src : NULL;
    return ok ? sl : -1;
}

/* Initialization, CSPRNG, boot identity and durability class detection. */

/* Procfs and device reads use the descriptor offset and the same full/short/error result as pread_all. */
static int read_path(const char *path, uint8_t *buf, size_t cap, size_t *got) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    return fd < 0 ? -1 : close_result(fd, pread_all(fd, buf, cap, k_off_cur, got, NULL));
}

static bool read_linux_boot_id(char *out, size_t cap) {
#if defined(__linux__)
    uint8_t buf[ADM_MAX_BOOT_BYTES + 7];
    size_t len = 0;
    return read_path("/proc/sys/kernel/random/boot_id", buf, sizeof(buf), &len) >= 0 &&
           adm_sp_s_boot_take((uint8_t *)out, (int64_t)cap, buf, (int64_t)len) > 0;
#else
    return adm_apple_read_boot_id(out, cap);
#endif
}

AdmStatus adm_store_init(AdmStore *store, const char *root_path, const char *container_path) {
    if (store == NULL || root_path == NULL || root_path[0] == '\0') return ADM_ERR_BAD_ARG;
    size_t rlen = strlen(root_path), clen = (container_path != NULL) ? strlen(container_path) : 0u;
    if (rlen >= sizeof(store->root_path) || clen >= sizeof(store->container_path)) return ADM_ERR_BAD_ARG;
    memset(store, 0, sizeof(*store));
    memcpy(store->root_path, root_path, rlen + 1u);
    if (clen > 0u) memcpy(store->container_path, container_path, clen + 1u);
    if (adm_s_path_norm_and_contain((uint8_t *)store->root_path, (int64_t)sizeof(store->root_path), (int64_t)rlen,
                                    (uint8_t *)store->container_path, (int64_t)sizeof(store->container_path), (int64_t)clen) == 0) {
        memset(store, 0, sizeof(*store));
        return ADM_ERR_BAD_ARG;
    }
    if (pthread_mutex_init(&store->mu, NULL) != 0) return ADM_ERR_IO;
    store->slot_scratch = calloc(1u, ADM_SLOT_FRAME_HEAD + ADM_ADMN_SLOT_BYTES + ADM_SLOT_FRAME_TAIL);
    store->boot_known = read_linux_boot_id(store->boot_id, sizeof(store->boot_id));
    adm_store_reset_faults(store);
    return ADM_OK;
}

void adm_store_destroy(AdmStore *store) {
    if (store == NULL) return;
    free(store->slot_scratch); pthread_mutex_destroy(&store->mu); memset(store, 0, sizeof(*store));
}

uint8_t *adm_store_borrow_slot_buf(AdmStore *store) {
    if (store != NULL && store->slot_scratch != NULL) {
        pthread_mutex_lock(&store->mu);
        uint8_t *p = (!store->slot_scratch_in_use) ? (store->slot_scratch_in_use = true, store->slot_scratch) : NULL;
        pthread_mutex_unlock(&store->mu);
        if (p != NULL) return p;
    }
    return malloc(ADM_SLOT_FRAME_HEAD + ADM_ADMN_SLOT_BYTES + ADM_SLOT_FRAME_TAIL);
}

__attribute__((noinline)) void adm_store_release_slot_buf(AdmStore *store, uint8_t *buf) {
    if (buf == NULL) return;
    if (store != NULL && buf == store->slot_scratch) {
        pthread_mutex_lock(&store->mu); store->slot_scratch_in_use = false; pthread_mutex_unlock(&store->mu); return;
    }
    free(buf);
}

void adm_store_reset_faults(AdmStore *store) {
    if (store) store->faults = (AdmFaultHooks){ .override_class = -1, .override_free_space = -1 };
}

bool adm_store_boot_id(const AdmStore *store, char *out, size_t out_cap) {
    if (store == NULL || out == NULL || out_cap == 0u) return false;
    const uint8_t *b = NULL;
    int64_t bl = eff_boot(store, &b);
    return adm_s_boot_id_op((uint8_t *)out, (int64_t)out_cap, b, (bl > 0) ? bl : 0, 1, bl >= 0) != 0;
}

AdmStatus adm_store_random_bytes(uint8_t *out, size_t len) {
    if (!len || !out) return len ? ADM_ERR_BAD_ARG : ADM_OK;
#if defined(__APPLE__) || defined(__ANDROID__)
    arc4random_buf(out, len);
    return ADM_OK;
#elif defined(__linux__)
    if (!pread_all(RANDOM_SOURCE, out, len, k_off_cur, NULL, NULL)) return ADM_OK;
#endif
    return read_path("/dev/urandom", out, len, NULL) == 0 ? ADM_OK : ADM_ERR_IO;
}

/* Parse /proc/self/mountinfo content for (dev_major, dev_minor) via pure-Alien adm_hc_parse_mountinfo_class. */
uint8_t adm_store_parse_mountinfo_class(const char *text, unsigned long maj, unsigned long min) {
    return text ? (uint8_t)adm_hc_parse_mountinfo_class(text, strlen(text), maj, min) : ADM_DUR_CLASS_TERM;
}

/* Deepest existing directory at or above the store's normalized root_path into out. */
static bool find_nearest_existing_dir(const AdmStore *store, char out[1024]) {
    int64_t n = stpcpy(out, store->root_path) - out;
    struct stat st;
    while (n > 0 && (stat(out, &st) != 0 || !S_ISDIR(st.st_mode)))
        n = adm_sp_s_ancestry_step((uint8_t *)out, 1024, n, (const uint8_t *)out, n, (const uint8_t *)"/", 1);
    return n > 0;
}

uint8_t adm_store_detect_class(AdmStore *store) {
    if (store == NULL) return ADM_DUR_CLASS_TERM;
    store->faults.class_probe_count++;
    if (store->faults.override_class >= 0) return (uint8_t)store->faults.override_class;
#if defined(__linux__) && !defined(__APPLE__)
    char probe_dir[1024];
    struct stat st;
    if (!find_nearest_existing_dir(store, probe_dir) || stat(probe_dir, &st) != 0) return ADM_DUR_CLASS_TERM;
    const char *path = store->faults.override_mountinfo;
    size_t total = 0, cap = 65536u;
    char *buf = malloc(cap);
    uint8_t cls = buf && read_path(path ? path : "/proc/self/mountinfo", (uint8_t *)buf, cap, &total) == 1
        ? (uint8_t)adm_hc_parse_mountinfo_class(buf, strnlen(buf, total), major(st.st_dev), minor(st.st_dev))
        : ADM_DUR_CLASS_TERM;
    free(buf);
    return cls;
#else
    return ADM_DUR_CLASS_TERM;
#endif
}

/* Try the borrowed fd first, then probe the nearest ancestor with a temporary fd. */
static uint64_t free_space(AdmStore *s, int fd) {
    if (!s) return 0;
    if (s->faults.override_free_space >= 0) return s->faults.override_free_space;
    struct statvfs v;
    if (fd < 0 || fstatvfs(fd, &v) || !v.f_frsize) {
        char dir[1024];
        if (!find_nearest_existing_dir(s, dir) || (fd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC)) < 0) return 0;
        if (!close_result(fd, fstatvfs(fd, &v) == 0 && v.f_frsize)) return 0;
    }
    return adm_s_statvfs_avail_bytes(v.f_bavail, v.f_frsize);
}

uint64_t adm_store_free_space(AdmStore *s) { return free_space(s, -1); }
uint64_t adm_store_handle_free_space(const AdmStoreHandle *h) {
    return h ? free_space(h->store, h->ed_fd >= 0 ? h->ed_fd : h->root_fd) : 0;
}

/* Quarantine and in-process lock registries (sections 6.3, 6.4). */

_Static_assert(sizeof(off_t) >= 8u, "64-bit off_t required");
_Static_assert(sizeof(AdmQuarEntry) == 259u && offsetof(AdmQuarEntry, enc_name) == 1u && offsetof(AdmQuarEntry, ed_id) == 242u, "AdmQuarEntry layout");
_Static_assert(sizeof(AdmLockEntry) == 242u && offsetof(AdmLockEntry, enc_name) == 1u, "AdmLockEntry layout");
/* ptr is the type of a pointer to the field: unlike the field itself, it keeps the length of an array. */
#define AT(t, field, byte, ptr) (offsetof(t, field) == (byte) && _Generic(&((t *)0)->field, ptr: 1, default: 0))
#define H_AT(field, byte, ptr) AT(AdmStoreHandle, field, byte, ptr)
_Static_assert(AT(AdmCacheSlot, used, 0, bool *) && AT(AdmCacheSlot, fd, 4, int *) && AT(AdmCacheSlot, writable, 8, bool *) &&
               AT(AdmCacheSlot, dirty, 9, bool *) && AT(AdmCacheSlot, lru_tick, 16, uint64_t *) &&
               AT(AdmCacheSlot, name, 24, char (*)[64]), "AdmCacheSlot layout"); /* 88 bytes: cache and lru_clock below */
_Static_assert(H_AT(poisoned, 417, bool *) && H_AT(dir_dirty, 418, bool *) && H_AT(ed_fd, 428, int *) &&
               H_AT(m0_fd, 432, int *) && H_AT(m1_fd, 436, int *) && H_AT(active_log_fd, 440, int *) &&
               H_AT(cache, 480, AdmCacheSlot (*)[16]) && H_AT(lru_clock, 1888, uint64_t *), "adm_s_file_step layout");
_Static_assert(ADM_MAX_INPROC_LOCKS == 128u && EIO == 5 && ADM_FAULT_NONE == 0, "POSIX lock and fault constants");

void adm_store_quar_mark(AdmQuarEntry *tab, bool *overflow, const char *enc_name, const char *ed_id) {
    if (tab == NULL || overflow == NULL || *overflow || enc_name == NULL || enc_name[0] == '\0' || ed_id == NULL || ed_id[0] == '\0') return;
    if (adm_s_quar_mark((uint8_t *)tab, (int64_t)(ADM_QUAR_CAP * sizeof(AdmQuarEntry)),
                        (const uint8_t *)enc_name, (int64_t)strlen(enc_name), (const uint8_t *)ed_id, (int64_t)strlen(ed_id)) != 0) *overflow = true;
}

bool adm_store_quar_has(const AdmQuarEntry *tab, bool overflow, const char *enc_name, const char *ed_id) {
    if (overflow || tab == NULL) return true;
    if (enc_name == NULL || (ed_id != NULL && ed_id[0] == '\0')) return false;
    return adm_s_quar_has((const uint8_t *)tab, (int64_t)(ADM_QUAR_CAP * sizeof(AdmQuarEntry)),
                          (const uint8_t *)enc_name, (int64_t)strlen(enc_name), (const uint8_t *)ed_id, ed_id ? (int64_t)strlen(ed_id) : 0) != 0;
}

/* Locked registry op on table k (0 = data, 1 = intent, 2 = unmap); NULL store/name/id reads as quarantined. */
static __attribute__((noinline)) bool quar_op(AdmStore *s, int k, bool mark, const char *n, const char *e) {
    if (!s || !n || !e) return true;
    AdmQuarEntry *tab = (k == 0) ? s->data_quar : (k == 1) ? s->intent_quar : s->unmap_quar;
    bool *ov = (k == 0) ? &s->data_quar_overflow : (k == 1) ? &s->intent_quar_overflow : &s->unmap_quar_overflow;
    pthread_mutex_lock(&s->mu);
    bool r = mark ? (adm_store_quar_mark(tab, ov, n, e), true) : adm_store_quar_has(tab, *ov, n, e);
    pthread_mutex_unlock(&s->mu);
    return r;
}

void adm_store_mark_data_quarantine(AdmStore *s, const char *n, const char *e) { (void)quar_op(s, 0, true, n, e); }
bool adm_store_is_data_quarantined(AdmStore *s, const char *n, const char *e) { return quar_op(s, 0, false, n, e); }
void adm_store_mark_intent_quarantine(AdmStore *s, const char *n, const char *e) { (void)quar_op(s, 1, true, n, e); }
bool adm_store_is_intent_quarantined(AdmStore *s, const char *n, const char *e) { return quar_op(s, 1, false, n, e); }
void adm_store_mark_unmap_quarantine(AdmStore *s, const char *n, const char *e) { (void)quar_op(s, 2, true, n, e); }
bool adm_store_is_unmap_quarantined(AdmStore *s, const char *n, const char *e) { return quar_op(s, 2, false, n, e); }

/* Section 6.3 in-process name lock under store->mu: mode 0 = acquire, 1 = release. */
static AdmStatus inproc_lock_op(AdmStore *store, const char *enc_name, int64_t mode) {
    pthread_mutex_lock(&store->mu);
    AdmStatus st = (AdmStatus)adm_s_inproc_lock_op((uint8_t *)store->locks, (int64_t)sizeof(store->locks),
                                                   (const uint8_t *)enc_name, (int64_t)strlen(enc_name), mode);
    pthread_mutex_unlock(&store->mu);
    return st;
}

/* Record I/O and quarantine persistence (sections 3.2, 6.4). */

typedef enum ReadState { READ_ABSENT = 0, READ_OK = 1, READ_UNREADABLE = 2 } ReadState;

enum { READ_SHORT_PROBE = -1, READ_EXACT = 1 };
_Static_assert(sizeof(size_t) == sizeof(uint64_t), "bounded-read output ABI");

static AdmStatus read_bounded(int fd, uint8_t *buf, size_t cap, uint64_t max, uint64_t *size, size_t *got) {
    int err = 0;
    size_t n = 0, more = 0;
    int rc = cap >= 64 && max >= cap ? pread_all(fd, buf, cap, 0, &n, &err) : 0;
    if (rc < 0) return errno_status(18, err);
    if (rc && n) return adm_sp_s_read_bound(READ_SHORT_PROBE, n, 0, 0, size, (uint8_t *)got, sizeof(*got));
    struct stat st;
    if (fstat(fd, &st)) return ADM_ERR_IO;
    int plan = adm_sp_s_read_bound(S_ISREG(st.st_mode), st.st_size, max, cap, size, (uint8_t *)got, sizeof(*got));
    if (plan <= 0) return (AdmStatus)plan;
    if (plan == READ_EXACT) return pread_all(fd, buf, *size, 0, got, NULL) < 0 ? ADM_ERR_IO : ADM_OK;
    uint8_t extra;
    rc = pread_all(fd, buf, cap, 0, &n, NULL);
    if (rc == 0) rc = pread_all(fd, &extra, 1, cap, &more, NULL);
    if (rc < 0) return ADM_ERR_IO;
    if (got) *got = n + more;
    return ADM_OK;
}

static ReadState read_file_bounded(AdmStore *store, int dir, const char *name, uint8_t *buf, size_t cap, size_t *got) {
    if (got) *got = 0;
    if (fault_should_fail(store, ADM_FAULT_REC_READ, name, NULL)) return READ_UNREADABLE;
    int fd = open_ro_nf(dir, name);
    if (fd < 0) return errno == ENOENT ? READ_ABSENT : READ_UNREADABLE;
    uint64_t max = store && store->faults.fail_op != ADM_FAULT_NONE ? 0 : 512;
    return close_result(fd, read_bounded(fd, buf, cap, max, NULL, got)) == ADM_OK ? READ_OK : READ_UNREADABLE;
}

/* flush: 0 none, 1 file flush after a full write, 2 best-effort marker (O_WRONLY; the file flush runs even after a
 * failed or short write, before close, then the dir flush: the pre-Wave-12F .write-failed sequence).
 * Returns a status, or 1 when only the file flush failed. */
static int write_new_file(AdmStore *store, int dirfd, const char *name, const uint8_t *data, size_t len, int flush) {
    int werr = 0;
    if (fault_should_fail(store, ADM_FAULT_CREATE, name, &werr)) return errno_status(3, werr);
    int fd = open_nf(dirfd, name, O_CREAT | O_EXCL | (flush > 1 ? O_WRONLY : O_RDWR));
    if (fd < 0) return errno_status(3, errno);
    AdmStatus st = len ? write_all(store, NULL, fd, name, data, len, 0) : ADM_OK;
    bool ffail = (flush > 1 || (flush == 1 && !st)) && flush_fd_kind(store, fd, name, false, NULL) < 0;
    close(fd);
    if (flush > 1) (void)flush_dir_fd(store, dirfd, name, NULL);
    return st ? (int)st : ffail;
}

/* Decode .write-failed and compare against current boot: 0=same boot, 1=different boot, -1=absent/corrupt. */
static int read_disk_wf_boot_cmp(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id) {
    const uint8_t *b = NULL;
    int64_t bl = eff_boot(store, &b);
    uint8_t buf[512]; size_t blen = 0u; AdmWriteFailedRec wf;
    if (read_file_bounded(store, ed_fd, ".write-failed", buf, sizeof(buf), &blen) != READ_OK ||
        blen > sizeof(buf) || adm_admf_decode(buf, blen, ed_id, enc_name, &wf) != ADM_OK) return -1;
    return (int)adm_s_boot_id_op((uint8_t *)b, (bl > 0) ? bl : 0, (const uint8_t *)wf.boot_id,
                                 wf.boot_known ? (int64_t)strlen(wf.boot_id) : 0, 2,
                                 (bl >= 0 ? 1 : 0) | (wf.boot_known ? 2 : 0));
}

/* Persist .write-failed (ADMF) and mark in-memory data-quarantine registry (section 6.4). */
static void record_data_quarantine(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id) {
    adm_store_mark_data_quarantine(store, enc_name, ed_id);
    if (ed_fd < 0 || read_disk_wf_boot_cmp(store, ed_fd, enc_name, ed_id) == 0) return;
    (void)safe_unlinkat(store, ed_fd, ".write-failed", false);
    AdmWriteFailedRec rec = { .boot_known = false }; /* the effective boot lands in rec ("" when unknown) */
    rec.boot_known = adm_store_boot_id(store, rec.boot_id, sizeof(rec.boot_id));
    uint8_t buf[512]; size_t blen = 0u;
    strcpy(rec.ed_id, ed_id); strcpy(rec.enc_name, enc_name);
    if (adm_admf_encode(&rec, buf, sizeof(buf), &blen) != ADM_OK) return;
    /* Best effort: a torn marker is still file- and dir-flushed and reads as quarantined. */
    (void)write_new_file(NULL, ed_fd, ".write-failed", buf, blen, 2);
}

/* Persist atomic zero-byte .intent-failed-<boot_id> and mark intent-quarantine registry (section 6.4). */
static void record_intent_quarantine(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id) {
    adm_store_mark_intent_quarantine(store, enc_name, ed_id);
    if (ed_fd < 0) return;
    const uint8_t *b = NULL;
    char fname[ADM_MAX_BOOT_BYTES + 32]; /* zero-GC Alien-S name: ".intent-failed-" + the boot id or "unknown" */
    int64_t bl = eff_boot(store, &b);
    int fd = (adm_sp_s_intent_name((uint8_t *)fname, (int64_t)sizeof(fname), b, bl) > 0)
             ? open_nf(ed_fd, fname, O_CREAT | O_WRONLY | O_NONBLOCK) : -1;
    if (fd >= 0) { close(fd); (void)flush_dir_fd(NULL, ed_fd, fname, NULL); }
}

/* Check .write-failed on disk for open quarantine (returns true if quarantined, sets diff_boot if stale). */
static bool check_disk_write_failed(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id, bool *out_diff_boot) {
    struct stat st;
    *out_diff_boot = false;
    if (fstatat(ed_fd, ".write-failed", &st, AT_SYMLINK_NOFOLLOW) < 0) return (errno != ENOENT);
    if (S_ISREG(st.st_mode) && read_disk_wf_boot_cmp(store, ed_fd, enc_name, ed_id) == 1) *out_diff_boot = true;
    return !*out_diff_boot;
}

/* Walk directory entries via Linux getdents64 (or portable fdopendir/readdir); callback returns 0=continue, 1=stop, <0=err. */
typedef int (*AdmDirVisitFn)(const uint8_t *name, size_t len, void *ctx);

static int walk_dir_entries(int dirfd, bool rewind_first, AdmDirVisitFn fn, void *ctx) {
#if defined(__linux__) && defined(SYS_getdents64)
#define ADM_FAST_SCAN true
    if (rewind_first && lseek(dirfd, 0, SEEK_SET) == (off_t)-1) return -1;
    const size_t cap = 4096;
    uint8_t *dbuf = malloc(cap); /* The delete caller already holds a 16 KiB batch. */
    if (!dbuf) return -1;
    int rc = 0;
    while (!rc) {
        long n = syscall(SYS_getdents64, dirfd, dbuf, cap);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { rc = (int)n; break; }
        int64_t ge[3] = {0};
        while ((rc = adm_s_getdents64_next(dbuf, n, ge[2], ge)) > 0)
            if ((rc = fn(dbuf + ge[0], ge[1], ctx))) break;
    }
    free(dbuf);
#else
#define ADM_FAST_SCAN false
    (void)rewind_first;
    int dupfd = dup(dirfd);
    DIR *dir = dupfd < 0 ? NULL : fdopendir(dupfd);
    if (!dir) return close_result(dupfd, -1);
    rewinddir(dir);
    int rc;
    do {
        errno = 0;
        struct dirent *de = readdir(dir);
        if (!de) { rc = errno ? -1 : 0; break; }
        rc = fn((const uint8_t *)de->d_name, strlen(de->d_name), ctx);
    } while (!rc);
    closedir(dir);
#endif
    return rc > 0 ? 0 : rc;
}

/* Stop with -1 at an active .intent-failed-* marker. Measure the effective boot once per walk. */
typedef struct IntentQuarCtx { const uint8_t *b; int64_t bl; } IntentQuarCtx;
static int intent_quar_visit(const uint8_t *nm, size_t n, void *ctx) {
    const IntentQuarCtx *q = ctx;
    return nm[0] == '.' && adm_sp_s_intent_active(nm, n, q->b, q->bl) ? -1 : 0;
}

/* Check active native intent-flush quarantine on an inherited .destroying edition (section 5 check 2). */
static bool check_active_intent_quarantine(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id) {
    if (adm_store_is_intent_quarantined(store, enc_name, ed_id) ||
        fault_should_fail(store, ADM_FAULT_READDIR, ed_id, NULL)) return true;
    IntentQuarCtx q = { NULL, 0 };
    q.bl = eff_boot(store, &q.b);
    return walk_dir_entries(ed_fd, true, intent_quar_visit, &q) != 0;
}

/* Section 3.2: six-state edition classifier and evidence of use. */

typedef struct {
    AdmStoreHandle *h;
    char *best_row_seg;
    bool lazy;
    int64_t st[6];
} EdScanVisitCtx;

static int ed_scan_visit(const uint8_t *nm, size_t n, void *ctx) {
    EdScanVisitCtx *c = ctx;
    c->st[4] = adm_s_ed_scan_classify_name(nm, n);
    c->st[5] = adm_sp_s_scan(nm, n, c->st[4], c->lazy);
    if (c->st[5] < 0) return 0;
    if (adm_s_ed_scan_step(nm, n, (uint8_t *)c->h->cached_eng_files, sizeof(c->h->cached_eng_files), c->st))
        memcpy(c->best_row_seg, nm, n + 1);
    return 0;
}

typedef struct EdManPref { /* fd, m: index k = manifest.<k>; m and the plan bits: see adm_sp_s_man_plan */
    int fd[2], idx_sfd;
    int64_t m[2][5], plan;
} EdManPref;
_Static_assert(sizeof(((EdManPref *)0)->m[0]) == 40, "manifest plan row ABI");

static void open_manifest_pref_fd(int ed_fd, int k, bool want_rw, EdManPref *p) {
    const char *name = k ? "manifest.1" : "manifest.0";
    int fd = want_rw ? open_nf(ed_fd, name, O_RDWR | O_NONBLOCK) : -1;
    p->m[k][0] = (fd >= 0) ? 5 : 1;
    if (fd < 0 && (!want_rw || errno == EACCES || errno == EROFS)) fd = open_ro_nf(ed_fd, name);
    p->fd[k] = fd;
    struct stat st;
    if (fd < 0) p->m[k][0] = (errno == ENOENT) ? 2 : 0;
    else if (fstat(fd, &st) == 0)
        adm_sp_s_man_stat((uint8_t *)p->m[k], sizeof(p->m[k]), S_ISREG(st.st_mode),
                          st.st_size, st.st_nlink, st.st_mtim.tv_sec, st.st_mtim.tv_nsec);
}

/* Prefetch the manifests seen by the scan (scan bits sm 5, 6) and the lazy-v2 segment into p and h. */
static void ed_prefetch_manifest_and_seg(int ed_fd, uint32_t sm, bool want_rw_man, const char *best_row_seg,
                                         AdmStoreHandle *h, EdManPref *p) {
    for (int k = 0; k < 2; k++)
        if ((sm & (32u << k)) != 0u) open_manifest_pref_fd(ed_fd, k, want_rw_man, p);
    p->plan = adm_sp_s_man_plan((const uint8_t *)p->m, (int64_t)sizeof(p->m));
    /* Lazy-v2 premap of best_row_seg; a cold segment (or no premap attempt at all) also prefetches the manifests. */
    uint64_t ssz = 0;
    int sfd = *best_row_seg ? open_reg_in_ed(ed_fd, best_row_seg, O_RDONLY, 7, &ssz, NULL) : -1;
    void *pm = ssz >= ADM_ADMS_V2_MIN_BYTES && ssz <= ADM_ADMS_V2_MAX_FILE_BYTES
               ? mmap(NULL, ssz, PROT_READ, MAP_PRIVATE, sfd, 0) : MAP_FAILED;
    char p0 = 0; /* void * fits Linux and Apple mincore vec types */
    bool cold = pm != MAP_FAILED && !(mincore(pm, 4096u, (void *)&p0) == 0 && (((unsigned char)p0) & 1u) != 0u);
    int64_t sp[5] = {0};
    if (cold) (void)adm_s_seg_prefetch_spans((int64_t)ssz, sp);
#if defined(POSIX_FADV_WILLNEED) && !defined(ADM_NO_POSIX_FADVISE)
    for (int k = 0; k < 2 && (!*best_row_seg || cold); k++) { /* whole first slot, other header page */
        off_t span = k == !!(p->plan & 2) ? ADM_ADMN_SLOT_BYTES : 4096;
        if (p->fd[k] >= 0) posix_fadvise(p->fd[k], 0, span, POSIX_FADV_WILLNEED);
    }
    if (sp[0]) posix_fadvise(sfd, 0, sp[0], POSIX_FADV_WILLNEED);
    if (sp[2]) posix_fadvise(sfd, sp[1], sp[2], POSIX_FADV_WILLNEED);
    if (sp[3]) p->idx_sfd = sfd; /* retain until the manifest read, using premmap_len */
#endif
    if (sp[4] != 0) (void)madvise(pm, ssz, MADV_RANDOM); /* sp stays 0 unless cold */
    if (pm != MAP_FAILED) {
        strcpy(h->premmap_name, best_row_seg);
        h->premmap_base = pm;
        h->premmap_len = ssz;
        h->premmap_adaptive_random = sp[4] != 0;
    }
    if (sfd >= 0 && sfd != p->idx_sfd) close(sfd);
}

/* Read the guessed winner whole and the other header, fetching its tail only if the guess was wrong.
 * Return the speculative record kind (5 or 6), or -1 to retry on the slow path. */
static int fast_slot(const EdManPref *p, uint8_t *pay) {
    int win = (p->plan & 2) != 0, oth = p->fd[1 - win];
    uint8_t hdr[32];
    if (pread_all(p->fd[win], pay, ADM_ADMN_SLOT_BYTES, 0, NULL, NULL) ||
        (oth >= 0 && pread_all(oth, hdr, 32, 0, NULL, NULL))) return -1;
    int64_t dec = adm_s_admn_fast_pair_decide(pay, 32, hdr, oth >= 0 ? 32 : 0, oth >= 0);
    if (dec <= 0) return dec < 0 ? -1 : 5 + win;
    memcpy(pay, hdr, 32);
    return pread_all(oth, pay + 32, ADM_ADMN_SLOT_BYTES - 32, 32, NULL, NULL) ? -1 : 6 - win;
}

/* The first five names follow the record leaf's kind order. A speculative read never taints the slow retry. */
static const char *const ed_files[] = {".destroying", ".created", ".stable", "manifest.0", "manifest.1", "log-1.adml"};
static bool inspect_record(AdmStore *s, int fd, const char *enc, AdmEdClass *ed, int k, AdmStoreHandle *h,
                           const EdManPref *p) {
    uint8_t buf[512], *slot = k < 3 ? NULL : adm_store_borrow_slot_buf(p ? s : NULL);
    uint8_t *b = slot ? slot + ADM_SLOT_FRAME_HEAD : buf;
    size_t n = slot ? ADM_ADMN_SLOT_BYTES : sizeof(buf);
    ReadState rs = k >= 3 && !slot ? READ_UNREADABLE : p ? READ_OK : read_file_bounded(s, fd, ed_files[k], b, n, &n);
    if (p) k = slot ? fast_slot(p, b) : -1;
    int dec = adm_sp_s_record_decoder(k, rs, n, slot != NULL);
    AdmStatus rc = ADM_ERR_CORRUPT;
    if (dec == 0) rc = adm_admd_decode(b, n, ed->ed_id, enc, &ed->destroy_rec);
    else if (dec == 1) rc = adm_admk_decode(b, n, ed->ed_id, enc, &ed->created_rec);
    else if (dec == 2) rc = adm_admt_decode(b, n, ed->ed_id, enc, &ed->stable_rec);
    else if (dec >= 3) rc = adm_admn_slot_header(b, n, dec == 3 ? &ed->slot0_hdr : &ed->slot1_hdr);
    int plan = adm_sp_s_record((uint8_t *)ed, sizeof(*ed), k, rs, n, rc == ADM_OK);
    if (slot && h && plan) {
        bool first = k == 3 || k == 5;
        *(first ? &h->cached_m0 : &h->cached_m1) = slot;
        *(first ? &h->cached_m0_len : &h->cached_m1_len) = n;
    } else adm_store_release_slot_buf(s, slot);
    return plan == 1;
}

static int ev_use_visit(const uint8_t *nm, size_t n, void *ctx) {
    if (adm_sp_s_name_class(nm, n) != 3) return 0;
    *(bool *)ctx = true;
    return 1;
}

/* Section 3.2 evidence of use (log-1.adml header read, engine-file scan) and the zero-GC Alien-S 6-state verdict. */
static void ed_settle_state(AdmStore *store, int ed_fd, const char *ed_dir, uint32_t sm, bool scan, AdmEdClass *out) {
    struct stat lst;
    bool unr = fault_should_fail(store, ADM_FAULT_STAT, "log-1.adml", NULL);
    int lr = (!unr && (sm & 128u) != 0u) ? fstatat(ed_fd, "log-1.adml", &lst, AT_SYMLINK_NOFOLLOW) : -2;
    int64_t lk = (lr == 0) ? (S_ISREG(lst.st_mode) ? 2 : 1) : (lr == -1 && errno != ENOENT) ? 3 : 0;
    int64_t lsz = (lr == 0) ? (int64_t)lst.st_size : 0;
    if (lk == 2 && lsz == ADM_ADME_LOG_HEADER_BYTES) {
        uint8_t lhdr[ADM_ADME_LOG_HEADER_BYTES]; size_t hlen = 0u;
        ReadState rs = read_file_bounded(store, ed_fd, "log-1.adml", lhdr, sizeof(lhdr), &hlen);
        if (rs == READ_UNREADABLE) unr = true;
        else if (rs != READ_OK || hlen != ADM_ADME_LOG_HEADER_BYTES ||
                 adm_s_adme_log_hdr_valid(lhdr, (int64_t)hlen, (int64_t)adm_crc32c(lhdr, 96u)) == 0) out->evidence_of_use = true;
    }
    if (fault_should_fail(store, ADM_FAULT_READDIR, ed_dir, NULL) ||
        (scan && walk_dir_entries(ed_fd, true, ev_use_visit, &out->evidence_of_use) < 0)) unr = true;
    out->state = (AdmEdStateKind)adm_sp_s_ed_verdict((uint8_t *)out, (int64_t)sizeof(*out), lk, lsz, scan, unr);
}

/* Identity is optional for a sole edition. A reopened directory must never inherit stale identity. */
static void ed_identity(int fd, AdmEdClass *ed) {
    struct stat st;
    ed->ed_stat_valid = fstat(fd, &st) == 0;
    ed->ed_dev = ed->ed_stat_valid ? (uint64_t)st.st_dev : 0;
    ed->ed_ino = ed->ed_stat_valid ? (uint64_t)st.st_ino : 0;
}

/* With h, one scan fills its empty open caches and the entries-seen mask (see adm_sp_s_scan). */
static AdmStatus classify_edition_internal(AdmStore *store, int name_fd, const char *enc_name, const char *ed_dir,
                                           AdmEdClass *out, int *out_ed_fd, bool hint_lazy_v2, bool want_rw_man,
                                           AdmStoreHandle *h, uint32_t *saw) {
    if (out_ed_fd != NULL) *out_ed_fd = -1;
    if (!store || name_fd < 0 || !enc_name || !out || name_class(ed_dir) != 1) return ADM_ERR_BAD_ARG;
    memset(out, 0, sizeof(*out));
    memcpy(out->ed_id, ed_dir + 3, ADM_EDITION_ID_BYTES + 1u);

    int ed_fd = open_dir_nf(name_fd, ed_dir);
    if (ed_fd < 0) { AdmStatus est = errno_status(1, errno); if (est != ADM_OK) return est; out->state = ADM_ED_UNREADABLE_META; return ADM_OK; }
    ed_identity(ed_fd, out);

    char best_row_seg[64] = {0}; uint32_t sm = 0xFFu; /* all bits = probe on disk unless the scan succeeds */
    if (ADM_FAST_SCAN && h && store->faults.fail_op == ADM_FAULT_NONE) {
        EdScanVisitCtx vc = { h, best_row_seg, hint_lazy_v2, {0} };
        if (walk_dir_entries(ed_fd, false, ed_scan_visit, &vc) == 0) {
            sm = (uint32_t)vc.st[0];
            h->cached_eng_cnt = (size_t)vc.st[1];
            h->cached_eng_valid = (vc.st[2] == 0);
        } else best_row_seg[0] = '\0';
    }
    if (saw != NULL) *saw = sm;
    if ((sm & 1u) && inspect_record(store, ed_fd, enc_name, out, 0, NULL, NULL)) return close_result(ed_fd, ADM_OK);
    EdManPref mp = { .fd = { -1, -1 }, .idx_sfd = -1, .m = { { 2 }, { 2 } } };
    if (h != NULL && !out->destroying_unreadable && store->faults.fail_op == ADM_FAULT_NONE && (sm & 6u) == 6u)
        ed_prefetch_manifest_and_seg(ed_fd, sm, want_rw_man, best_row_seg, h, &mp);
    for (int k = 1; k <= 2; k++)
        if (sm & (1u << k)) inspect_record(store, ed_fd, enc_name, out, k, NULL, NULL);

    bool pair = out->has_created && out->has_stable;
    bool fast_slot_ok = pair && (mp.plan & 1) != 0 && inspect_record(store, ed_fd, enc_name, out, 3, h, &mp);
    for (int k = 0; k < 2; k++) { /* a pinnable prefetched manifest fd moves into h, any other one closes */
        if (fast_slot_ok && (mp.plan & (4 << k)) != 0) *(k ? &h->m1_fd : &h->m0_fd) = mp.fd[k];
        else close_fd_p(&mp.fd[k]);
    }
#if defined(POSIX_FADV_WILLNEED) && !defined(ADM_NO_POSIX_FADVISE)
    if (mp.idx_sfd >= 0) { /* seg_prefetch_spans retained a cold segment of at least 256 KiB. */
        uint8_t hdr[512];
        uint64_t blks[16];
        size_t got = 0;
        pread_all(mp.idx_sfd, hdr, sizeof(hdr), 80, &got, NULL);
        int64_t n = adm_s_adrs_prefetch_targets(hdr, got, h->premmap_len, blks);
        for (int64_t i = 0; i < n; i++) posix_fadvise(mp.idx_sfd, blks[2 * i], blks[2 * i + 1], POSIX_FADV_WILLNEED);
        close(mp.idx_sfd);
    }
#endif
    for (int k = 3; k <= 4 && !fast_slot_ok; k++) inspect_record(store, ed_fd, enc_name, out, k, h, NULL);
    ed_settle_state(store, ed_fd, ed_dir, sm, !h || !pair || store->faults.fail_op != ADM_FAULT_NONE, out);
    if (out_ed_fd != NULL) *out_ed_fd = ed_fd; else close(ed_fd);
    return ADM_OK;
}

AdmStatus adm_store_classify_edition(AdmStore *store, int name_fd, const char *enc_name,
                                     const char *ed_dir, AdmEdClass *out) {
    return classify_edition_internal(store, name_fd, enc_name, ed_dir, out, NULL, false, false, NULL, NULL);
}

/* Section 5: barriers, finishing destruction and garbage removal. */

static AdmStatus ancestry_flush(AdmStore *store, uint8_t cls) {
    if (cls == ADM_DUR_CLASS_NONE) return ADM_OK;
    pthread_mutex_lock(&store->mu);
    bool done = (store->ancestry_flushed_class >= cls);
    pthread_mutex_unlock(&store->mu);
    if (done || !strchr(store->root_path, '/')) return ADM_OK;

    /* Flush each ancestor of root_path up to (and including) container_path or "/" via the Alien-S path walk. */
    _Static_assert(sizeof(store->container_path) == sizeof(store->root_path), "ancestry cur buffer bounds both paths");
    char cur[sizeof(store->root_path)];
    const uint8_t *rp = (const uint8_t *)store->root_path, *cp = (const uint8_t *)store->container_path;
    int64_t rl = strlen(store->root_path), cl = strlen(store->container_path), n = -1;
    for (int depth = 0; (n = adm_sp_s_ancestry_step((uint8_t *)cur, sizeof(cur), n, rp, rl, cp, cl)) > 0; depth++)
        if (depth >= 32 || flush_named(store, AT_FDCWD, cur, true) < 0) return ADM_ERR_PERSIST_FAILED;
    if (n < 0) return ADM_ERR_PERSIST_FAILED;
    pthread_mutex_lock(&store->mu);
    if (store->ancestry_flushed_class < cls) store->ancestry_flushed_class = cls;
    pthread_mutex_unlock(&store->mu);
    return ADM_OK;
}

/* List into a fixed-stride table, omitting keep (NULL: none). The stride selects the name policy. */
typedef struct ListRowsCtx {
    uint8_t *rows;
    const char *keep;
    int64_t rows_len;
    int32_t cnt, stride;
} ListRowsCtx;

/* Push matching entries except dot names: -3 table full, -4 name too long. Delete batches take all classes. */
static int list_rows_visit(const uint8_t *nm, size_t n, void *ctx) {
    ListRowsCtx *c = ctx;
    if (c->keep && strcmp((const char *)nm, c->keep) == 0) return 0;
    int64_t r = adm_sp_s_list(c->rows, c->rows_len, c->cnt, c->stride, nm, n);
    if (r < 0) return (int)r;
    c->cnt = (int32_t)r;
    return 0;
}

static AdmStatus delete_edition_contents_except_depth(AdmStore *store, int ed_fd, const char *keep_name, bool allow_vec_staging) {
    for (;;) {
        char batch[64][256];
        ListRowsCtx c = { (uint8_t *)batch, keep_name, sizeof(batch), 0, sizeof(batch[0]) };
        int rc = walk_dir_entries(ed_fd, true, list_rows_visit, &c);
        if (rc < 0 && rc != -3) return (rc == -4) ? ADM_ERR_CORRUPT : ADM_ERR_PERSIST_FAILED;
        if (c.cnt == 0) return ADM_OK; /* -3: a full batch, the next pass lists the rest */
        size_t removed = 0u;
        for (int32_t i = 0; i < c.cnt; i++) {
            int sfd = (allow_vec_staging && strcmp(batch[i], "vec_staging") == 0) ? open_dir_nf(ed_fd, "vec_staging") : -1;
            int st = (sfd >= 0) ? delete_edition_contents_except_depth(store, sfd, NULL, false) : ADM_OK;
            if (sfd >= 0) close(sfd);
            if (st == ADM_OK) st = safe_unlinkat(store, ed_fd, batch[i], sfd >= 0);
            if (st < 0) return (AdmStatus)st;
            removed += (size_t)st;
        }
        if (removed == 0u) return ADM_ERR_PERSIST_FAILED;
    }
}

static AdmStatus remove_garbage_edition(AdmStore *store, int name_fd, const char *ed_dir) {
    int ed_fd = open_dir_nf(name_fd, ed_dir);
    if (ed_fd < 0) return errno_status(15, errno);
    int st = close_result(ed_fd, delete_edition_contents_except_depth(store, ed_fd, NULL, true));
    if (st == ADM_OK) st = safe_unlinkat(store, name_fd, ed_dir, true);
    return st < 0 ? (AdmStatus)st : ADM_OK;
}

/* Stream-enumerate ed-* directories inside name_fd; fails closed with ADM_ERR_CAPACITY_EXCEEDED on overflow. */
static AdmStatus list_edition_dirs_opt(AdmStore *store, int name_fd, bool fresh_fd,
                                       char dirs[][ADM_EDITION_DIR_BYTES + 1], size_t cap, size_t *out_count) {
    *out_count = 0u;
    if (fault_should_fail(store, ADM_FAULT_READDIR, "name-dir", NULL)) return ADM_ERR_PERSIST_FAILED;
    ListRowsCtx ctx = { (uint8_t *)dirs, NULL, cap * sizeof(*dirs), 0, sizeof(*dirs) };
    int rc = walk_dir_entries(name_fd, !fresh_fd, list_rows_visit, &ctx);
    *out_count = (size_t)ctx.cnt;
    return (rc == -3) ? ADM_ERR_CAPACITY_EXCEEDED : (rc == 0) ? ADM_OK : ADM_ERR_PERSIST_FAILED;
}

/* Walk a relative/absolute path component-by-component with O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC. */
static AdmStatus walk_components_nofollow(int cur_fd, const char *rel, bool create_missing, int *out_fd) {
    char comp[256];
    int64_t n = strlen(rel), pos = 0;
    for (;;) {
        struct stat st;
        if (fstat(cur_fd, &st) || !S_ISDIR(st.st_mode)) return close_result(cur_fd, ADM_ERR_CORRUPT);
        pos = adm_sp_s_comp_next((uint8_t *)comp, sizeof(comp), (const uint8_t *)rel, n, pos);
        if (pos < 0) return close_result(cur_fd, ADM_ERR_BAD_ARG); /* dot or oversized component */
        if (!pos) break;
        int next_fd = open_dir_nf(cur_fd, comp);
        if (next_fd < 0 && errno == ENOENT && create_missing) /* -2: mkdirat failed (write status of its errno) */
            next_fd = (mkdirat(cur_fd, comp, 0700) == 0 || errno == EEXIST) ? open_dir_nf(cur_fd, comp) : -2;
        if (next_fd < 0) return close_result(cur_fd, errno_status((next_fd == -2) ? 3 : 12 + create_missing, errno));
        cur_fd = close_result(cur_fd, next_fd);
    }
    *out_fd = cur_fd;
    return ADM_OK;
}

/* Open root_path component-by-component using O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC (never follow symlinks at any level). */
static AdmStatus open_root_dir_nofollow(const AdmStore *store, bool create_missing, int *out_fd) {
    const char *root = store->root_path, *cont = store->container_path;
    int64_t rp[3] = {0};
    int64_t pk = adm_s_root_dir_plan((const uint8_t *)root, strlen(root), (const uint8_t *)cont, strlen(cont), rp);
    if (pk < 0) return ADM_ERR_BAD_ARG;
    if (rp[1] && !create_missing) {
        *out_fd = open(root, O_RDONLY | O_DIRECTORY | (rp[2] ? O_NOFOLLOW : 0) | O_CLOEXEC);
        if (*out_fd >= 0) return ADM_OK;
        AdmStatus st = errno_status(0, errno);
        if (st != ADM_ERR_PERSIST_FAILED) return st;
    }
    int cur_fd = open(pk == 0 ? cont : pk == 1 ? "/" : ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (cur_fd < 0) return (pk == 0 && !create_missing) ? errno_status(16, errno) : ADM_ERR_PERSIST_FAILED;
    return walk_components_nofollow(cur_fd, root + (size_t)rp[0], create_missing, out_fd);
}

/* Edition protocols: S4 creation, section 5.2 preparation, S7 and S9 destruction. */

/* fd holds the edition, name and root dir. dir is "ed-" and the edition id. */
typedef struct EdFlow {
    AdmStore *s;
    const char *name, *dir;
    int fd[3];
    uint8_t mode, cls;
    uint64_t budget;
    const AdmCreateFiles *files; /* creation only */
} EdFlow;

/* Kinds 0, 1 and 3 are the adm_sp_s_retire ops of the same number. */
enum { FLOW_CHECK, FLOW_INTENT, FLOW_DESTROY = 3, FLOW_PREPARE, FLOW_CREATE, FLOW_PREFLIGHT = 8 };

/* Arguments of the ed_flow_rows requests in adm_store_leaf_s.aln, in index order. */
static const char *const k_flow_names[] = {
    "genesis.adms", "log-1.adml", "manifest.0", "manifest.1", ".created", ".stable", ".destroying",
    "edition-dir", "name-dir", "root-dir", "create-init-dir", "create-stable-dir", "unlink-torn-stable",
    "stabilize-dir", "unlink-invalid-destroying", "destroying-dir", "post-del-edition-dir", "name-dir-post-rmdir",
    "create.before_created", "create.after_created", "create.before_stable", "open.after_creation_barrier",
    "destroy.after_barrier", "destroy.before_post_del_dirsync", "destroy.before_unlink_destroying" };
_Static_assert(sizeof(k_flow_names) == 25 * sizeof(*k_flow_names), "ed_flow_rows arguments");

/* Encode and create a .created, .stable or .destroying marker with the write_new_file result. */
static int write_ed_marker(const EdFlow *f, const char *file) {
    uint8_t buf[512];
    size_t len = 0;
    AdmStatus st;
    if (file[1] == 'd') {
        AdmDestroyRec rec = { .mode = f->mode, .cls = f->cls };
        strcpy(rec.ed_id, f->dir + 3);
        strcpy(rec.enc_name, f->name);
        st = adm_admd_encode(&rec, buf, sizeof(buf), &len);
    } else {
        AdmCreationRec rec = { .mode = f->mode, .cls = f->cls, .heap_budget = f->budget };
        strcpy(rec.ed_id, f->dir + 3);
        strcpy(rec.enc_name, f->name);
        st = (file[1] == 's' ? adm_admt_encode : adm_admk_encode)(&rec, buf, sizeof(buf), &len);
    }
    return st ? (int)st : write_new_file(f->s, f->fd[0], file, buf, len, f->mode != ADM_DUR_MODE_NONE);
}

/* Run the requests of one protocol: adm_s_ed_flow owns their order, durability conditions and failure policy. */
static __attribute__((noinline)) AdmStatus run_flow(EdFlow *f, int64_t kind, int64_t flags) {
    AdmStore *s = f->s;
    const char *id = f->dir + 3;
    bool sync = f->mode != ADM_DUR_MODE_NONE;
    int64_t rc = 0, q = (flags | sync) << 24 | kind << 8;
    while ((q = adm_s_ed_flow(q, rc)) > 0) {
        int op = q & 255, a = (q >> 8) & 255;
        const char *arg = k_flow_names[a];
        rc = 0;
        switch (op) {
        case 1: emit_step(s, arg, f->name, id); break;
        case 2: rc = ancestry_flush(s, f->cls); break;
        case 3: rc = flush_named(s, f->fd[0], arg, false); break;
        case 4: case 5: case 6: rc = flush_dir_fd(s, f->fd[op - 4], arg, NULL); break;
        case 7: rc = safe_unlinkat(s, f->fd[0], arg, false); break;
        case 8: rc = delete_edition_contents_except_depth(s, f->fd[0], arg, true); break;
        case 9: close_fd_p(&f->fd[0]); rc = safe_unlinkat(s, f->fd[1], f->dir, true); break;
        case 10: {
            const AdmCreateFiles *c = f->files;
            const uint8_t *data[] = { c->genesis, c->log1_hdr, c->manifest0, NULL }; /* NULL: an invalid slot of zeros */
            const size_t len[] = { c->genesis_len, c->log1_hdr_len, c->manifest0_len, ADM_ADMN_SLOT_BYTES };
            rc = write_new_file(s, f->fd[0], arg, data[a], len[a], sync);
            break;
        }
        case 11: rc = write_ed_marker(f, arg); break;
        case 12: rc = adm_store_detect_class(s) < f->cls; break;
        case 13: adm_store_mark_intent_quarantine(s, f->name, id); break;
        case 14: record_data_quarantine(s, f->fd[0], f->name, id); break;
        case 15: record_intent_quarantine(s, f->fd[0], f->name, id); break;
        case 16: rc = check_active_intent_quarantine(s, f->fd[0], f->name, id); break;
        default: rc = ADM_ERR_PERSIST_FAILED; /* a table op without a case here must not pass */
        }
    }
    return (AdmStatus)q;
}

/* Run a protocol on f->dir inside the open name dir. Only a destruction accepts an edition that is already gone. */
static AdmStatus open_and_run(EdFlow *f, int64_t kind, int64_t flags) {
    f->fd[0] = open_dir_nf(f->fd[1], f->dir);
    if (f->fd[0] < 0) return kind == FLOW_DESTROY ? errno_status(15, errno) : ADM_ERR_PERSIST_FAILED;
    AdmStatus st = run_flow(f, kind, flags);
    close_fd_p(&f->fd[0]);
    return st;
}

/* Fresh handle of store with every fd -1. */
static void handle_init(AdmStoreHandle *h, AdmStore *store) {
    memset(h, 0, sizeof(*h));
    h->store = store;
    (void)adm_sp_s_handle_state((uint8_t *)h, sizeof(*h), 1);
}

/* Name-dir scope of S4 create, S7 open, and S9 destroy: name lock + root/name dir fds (enc_name: caller storage). */
typedef struct { AdmStore *store; char *enc_name; int root_fd, name_fd; bool lock_held; } AdmNameDirScope;
/* Release s on every path: close the name and root dir fds, then drop the in-process name lock. */
static inline void name_dir_scope_close(AdmNameDirScope *s) {
    close_fd_p(&s->name_fd);
    close_fd_p(&s->root_fd);
    if (s->lock_held && s->store != NULL) (void)inproc_lock_op(s->store, s->enc_name, 1);
    s->lock_held = false;
}

/* Name lock + root/enc_name dir open + flock (mode: 0=open, 1=create, 2=destroy) into the fresh, unlocked scope s. */
static AdmStatus store_open_locked_name_dir(AdmNameDirScope *s, const char *raw_name, int mode) {
    AdmStatus st = adm_encode_name(raw_name, s->enc_name, ADM_MAX_ENC_NAME_BYTES + 1u);
    if (st != ADM_OK) return st;
    if ((st = inproc_lock_op(s->store, s->enc_name, 0)) != ADM_OK) return st;
    s->lock_held = true;
    st = open_root_dir_nofollow(s->store, mode == 1, &s->root_fd);
    if (st != ADM_OK) return (mode == 2 && st == ADM_ERR_NOT_FOUND) ? ADM_OK : st;
    /* Alien-S plan: k = fstatat outcome (0 dir, 1 non-dir, 2 ENOENT, 3 error); 1 = open, 2 = mkdir + open. */
    struct stat nst;
    int64_t k = (mode == 0) ? 0 : (fstatat(s->root_fd, s->enc_name, &nst, AT_SYMLINK_NOFOLLOW) != 0)
                ? ((errno == ENOENT) ? 2 : 3) : (S_ISDIR(nst.st_mode) ? 0 : 1);
    int64_t plan = adm_sp_s_name_dir_plan(mode, 0, k);
    if (plan <= 0) return (AdmStatus)plan;
    if (plan == 2 && mkdirat(s->root_fd, s->enc_name, 0700) < 0 && errno != EEXIST) return errno_status(3, errno);
    if ((s->name_fd = open_dir_nf(s->root_fd, s->enc_name)) < 0)
        return (mode == 0) ? errno_status(0, errno)
                           : (AdmStatus)adm_sp_s_name_dir_plan(mode, 1, (errno == ENOTDIR || errno == ELOOP) ? 0 : 1);
    while (flock(s->name_fd, LOCK_EX | LOCK_NB) < 0)
        if (errno != EINTR) return errno_status(9, errno);
    return ADM_OK;
}

/* S4 and S9 own the same bounded snapshot while holding the name lock. */
typedef struct EdBatch { AdmEdClass rows[64]; char dirs[64][ADM_EDITION_DIR_BYTES + 1]; } EdBatch;
static AdmStatus retire_editions(AdmNameDirScope *nd, EdBatch *b, bool create);

AdmStatus adm_store_create_edition(AdmStore *store, const char *raw_name, uint8_t dur_mode,
                                   uint8_t dur_class, uint64_t heap_budget,
                                   const AdmCreateFiles *files, char *out_ed_id, size_t out_ed_cap) {
    int64_t cv[] = { store && raw_name && files && files->genesis && files->log1_hdr && files->manifest0,
                     files ? files->manifest0_len : 0, adm_durability_valid(dur_mode, dur_class),
                     (int64_t)heap_budget, dur_mode };
    int64_t cr = adm_s_store_policy(2, cv, NULL);
    if (cr < 0) return (AdmStatus)cr;
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    AdmNameDirScope nd = { store, enc_name, -1, -1, false };
    AdmStatus st = adm_encode_name(raw_name, enc_name, sizeof(enc_name));
    if (st != ADM_OK) return st;
    if (cr == 1 && adm_store_detect_class(store) < dur_class) return ADM_ERR_DURABILITY_UNAVAILABLE;
    if ((st = store_open_locked_name_dir(&nd, raw_name, 1)) != ADM_OK) goto fail_unlock;
    EdBatch batch;
    if ((st = retire_editions(&nd, &batch, true)) != ADM_OK) goto fail_unlock;
    store->faults.backup_exclude_count++;
    if (fault_should_fail(store, ADM_FAULT_BACKUP_EXCLUDE, "root", NULL) ||
        adm_apple_exclude_backup(store->root_path) != ADM_OK) { st = ADM_ERR_PERSIST_FAILED; goto fail_unlock; }
    (void)adm_apple_set_protection(store->root_path);

    char ed_dir[ADM_EDITION_DIR_BYTES + 1], ed_full[1400];
    uint8_t rnd[8]; /* fresh "ed-" + 16 lowercase hex edition directory name */
    if ((st = adm_store_random_bytes(rnd, sizeof(rnd))) != ADM_OK) goto fail_unlock;
    (void)adm_s_hex16_encode(rnd, 8, (uint8_t *)ed_dir, ADM_EDITION_DIR_BYTES + 1, 1);
    if (mkdirat(nd.name_fd, ed_dir, 0700) != 0) {
        st = errno_status(3, errno);
        goto fail_unlock;
    }
    snprintf(ed_full, sizeof(ed_full), "%s/%s/%s", store->root_path, enc_name, ed_dir);
    store->faults.backup_exclude_count++;
    if (fault_should_fail(store, ADM_FAULT_BACKUP_EXCLUDE, ed_dir, NULL) ||
        adm_apple_exclude_backup(ed_full) != ADM_OK) { st = ADM_ERR_PERSIST_FAILED; goto fail_unlock; }
    EdFlow f = { store, enc_name, ed_dir, { -1, nd.name_fd, nd.root_fd }, dur_mode, dur_class, heap_budget, files };
    st = open_and_run(&f, FLOW_CREATE, 0);
    if (st == ADM_OK && out_ed_id != NULL && out_ed_cap > ADM_EDITION_ID_BYTES) memcpy(out_ed_id, ed_dir + 3, ADM_EDITION_ID_BYTES + 1u);

fail_unlock:
    name_dir_scope_close(&nd);
    return st;
}

/* S7/S8 open and handle operations (sections 5.2, 3.3, 6.2). */

/* Release the candidate's manifest pins, premmap, cached slots, engine listing and edition fd together. */
static void handle_drop_products(AdmStoreHandle *h) {
    close_fd_p(&h->m0_fd);
    close_fd_p(&h->m1_fd);
    adm_store_handle_discard_premmap(h);
    adm_store_release_slot_buf(h->store, h->cached_m0);
    adm_store_release_slot_buf(h->store, h->cached_m1);
    (void)adm_sp_s_handle_state((uint8_t *)h, sizeof(*h), 5);
    close_fd_p(&h->ed_fd);
}

/* Keep only the first live candidate's products. Continue after duplicates: a later classification error wins. */
static int open_select_ed(AdmStoreHandle *h, bool lazy, bool rw, char dirs[][ADM_EDITION_DIR_BYTES + 1],
                          size_t *count, AdmEdClass *sel, uint32_t *saw) {
    AdmStore *s = h->store;
    AdmStatus st = list_edition_dirs_opt(s, h->name_fd, true, dirs, 64, count);
    int pick = ADM_ERR_NOT_FOUND;
    for (size_t i = 0; i < *count && st == ADM_OK; i++) {
        AdmEdClass other;
        bool first = pick == ADM_ERR_NOT_FOUND;
        AdmEdClass *ed = first ? sel : &other;
        st = classify_edition_internal(s, h->name_fd, h->enc_name, dirs[i], ed, first ? &h->ed_fd : NULL,
                                       lazy, rw, first ? h : NULL, first ? saw : NULL);
        if (st == ADM_OK) pick = (int)adm_sp_s_pick(pick, i, *count, ed->state, h->ed_fd, ed->ed_stat_valid);
        if (st == ADM_OK && pick == ADM_ERR_NOT_FOUND) handle_drop_products(h);
    }
    if (st != ADM_OK || pick == ADM_ERR_CORRUPT) handle_drop_products(h);
    if (st != ADM_OK) return st;
    for (size_t i = 0; pick == ADM_ERR_NOT_FOUND && i < *count; i++) {
        if (adm_store_is_unmap_quarantined(s, h->enc_name, dirs[i] + 3)) return ADM_ERR_IO;
        (void)remove_garbage_edition(s, h->name_fd, dirs[i]);
    }
    return pick;
}

/* Section 3.3: 16-entry LRU and 448-entry succeeded early-flush table (23 fd limit). */

_Static_assert(sizeof(AdmEarlyFlushEntry) == 80u && offsetof(AdmEarlyFlushEntry, seq) == 8u && offsetof(AdmEarlyFlushEntry, name) == 16u, "AdmEarlyFlushEntry layout");

/* Record (rec) fname in the early-flush table (allocated on first use), or consume it: true if it was there. */
static bool early_flush(AdmStoreHandle *h, const char *fname, bool rec) {
    if (rec && h->early_flushed == NULL) h->early_flushed = calloc(ADM_EARLY_FLUSH_CAP, sizeof(*h->early_flushed));
    if (h->early_flushed == NULL) return false;
    return adm_s_early_flush_op((uint8_t *)h->early_flushed, ADM_EARLY_FLUSH_CAP * sizeof(*h->early_flushed),
                                (const uint8_t *)fname, strlen(fname), rec ? ++h->early_seq : 0, !rec);
}

/* Kinds of adm_s_file_step in adm_store_leaf_s.aln. */
enum { IO_GET, IO_WRITE, IO_CREATE, IO_FLUSH, IO_CLOSE, IO_ADMIT, IO_SLOT0, IO_SYNC = 8, IO_SYNC_CLOSE, IO_ADMIT_FLUSH,
       IO_UNPIN, IO_PIN };

/* Run one file operation. The leaf owns the order, the cache slots, the manifest pins and the failure policy. The
 * caller sets the kind, descriptor, log plan and scan mask in w[0], w[1], w[4] and w[3]. The leaf's header lists every
 * word. off is the log sequence for admission and pins. Returns a status, or the descriptor for IO_GET. */
static int run_io(AdmStoreHandle *h, const char *name, int64_t w[7], const uint8_t *buf, size_t len, uint64_t off) {
    AdmStore *s = h->store;
    const uint8_t *nm = (const uint8_t *)name;
    int64_t rc = 0, n = w[0] <= IO_ADMIT ? strlen(name) : 0;
    int op, pin = -1;
    if (w[0] < IO_CLOSE)
        pin = (int)adm_sp_s_pinned_fd(nm, n, h->m0_fd, h->m1_fd, h->active_log_fd, h->active_log_seq);
    if (pin >= 0) {
        w[1] = pin;
        rc = 16;
    } else if (w[0] <= IO_ADMIT) {
        rc = adm_s_lru_cache_op((const uint8_t *)h->cache, sizeof(h->cache), nm, n, 0, &w[2]);
        const AdmCacheSlot *sl = &h->cache[w[2]];
        if (rc >= 0) rc |= sl->used << 1 | sl->dirty << 2 | sl->writable << 3;
    }
    w[3] |= h->poisoned | (h->dur_mode != ADM_DUR_MODE_NONE) << 1 | h->dir_dirty << 2 | !h->writable << 6 |
            (h->early_flushed != NULL) << 7;
    while ((op = (int)adm_s_file_step((uint8_t *)h, sizeof(*h), nm, n, (uint8_t *)w, 7 * sizeof(*w), rc)) > 0) {
        int fd = (int)w[1];
        struct stat st;
        rc = 0;
        switch (op) {
        case 3: rc = flush_fd_kind(s, fd, h->cache[w[2]].name, false, NULL); break;
        case 4: (void)early_flush(h, h->cache[w[2]].name, true); break;
        case 5: rc = early_flush(h, name, false); break;
        case 6: close((int)w[4]); break;
        case 7: {
            int acc = (w[4] & 1 ? O_RDWR : O_RDONLY) | (w[4] & 2 ? O_CREAT : 0) | (w[4] & 4 ? O_EXCL : 0), site = (int)w[5];
            rc = open_reg_in_ed(h->ed_fd, site < 0 ? ed_files[3 + w[2]] : name, acc, site, (uint64_t *)&w[5],
                                acc & O_EXCL ? NULL : &h->dir_dirty);
            break;
        }
        case 8: rc = write_all(s, h, fd, name, buf, len, off); break;
        case 9: rc = fstat(fd, &st); w[5] = rc ? 0 : st.st_size; break;
        case 10:
            while ((rc = ftruncate(fd, ADM_ADMN_SLOT_BYTES)) < 0 && errno == EINTR) {}
            if (rc < 0) rc = errno_status(3, errno);
            break;
        case 11: rc = flush_fd_kind(s, fd, name, false, NULL); break;
        case 12: rc = flush_dir_fd(s, h->ed_fd, "edition-dir-dirty", NULL); break;
        case 13: record_data_quarantine(s, h->ed_fd, h->enc_name, h->ed_id); break;
        case 14: rc = adm_s_log_ledger_op((uint8_t *)h->logs, sizeof(h->logs), off, h->active_log_seq, w[5], 1); break;
        case 15: adm_store_handle_set_active_log(h, off); h->active_log_fd = fd; break;
        default: rc = ADM_ERR_PERSIST_FAILED; /* a request without a case here must not pass */
        }
    }
    return op || w[0] != IO_GET ? op : (int)w[1];
}

/* S7: evaluate the unique edition before adopting, rechecking or reopening its directory. */
static AdmStatus open_locked_edition(AdmStoreHandle *h, const AdmStoreOpenOpts *opts, bool lazy) {
    AdmStore *s = h->store;
    const char *name = h->enc_name;
    char dirs[64][ADM_EDITION_DIR_BYTES + 1];
    size_t n;
    AdmEdClass ed;
    uint32_t saw = 0xFFu;
    int pick = open_select_ed(h, lazy, !opts->read_only_requested, dirs, &n, &ed, &saw);
    if (pick < 0) return (AdmStatus)pick;
    h->had_garbage_eds = n > 1;
    const char *dir = dirs[pick & 63];
    if (adm_store_is_unmap_quarantined(s, name, ed.ed_id)) return ADM_ERR_IO;
    int64_t ev[3] = {0};
    int64_t rc = adm_s_open_ed_eval((const uint8_t *)&ed, sizeof(ed), 0, NULL, ev);
    if (rc == 1) { /* A destroying edition was already closed by the classifier. */
        EdFlow f = { s, name, dir, { -1, h->name_fd, h->root_fd }, ed.destroy_rec.mode, ed.destroy_rec.cls, 0, NULL };
        AdmStatus st = open_and_run(&f, FLOW_DESTROY, FLOW_PREFLIGHT);
        return st == ADM_OK ? ADM_ERR_NOT_FOUND : st;
    }
    if (rc) return (AdmStatus)rc;
    if (pick & 64) {
        struct stat st;
        if (fstatat(h->name_fd, dir, &st, AT_SYMLINK_NOFOLLOW) || !S_ISDIR(st.st_mode) ||
            (uint64_t)st.st_dev != ed.ed_dev || (uint64_t)st.st_ino != ed.ed_ino) return ADM_ERR_PERSIST_FAILED;
    } else if (pick & 128) {
        handle_drop_products(h);
        h->ed_fd = open_dir_nf(h->name_fd, dir);
        if (h->ed_fd < 0) return ADM_ERR_PERSIST_FAILED;
        ed_identity(h->ed_fd, &ed);
        saw = 0xFFu; /* Probe on disk without the scan products. */
    }
    int cls = ed.created_rec.mode != ADM_DUR_MODE_NONE ? adm_store_detect_class(s) : 0;
    bool quar = adm_store_is_data_quarantined(s, name, ed.ed_id) || ((saw & 8) &&
                check_disk_write_failed(s, h->ed_fd, name, ed.ed_id, &h->had_diff_boot_wf));
    rc = adm_s_open_adopt((uint8_t *)h, sizeof(*h), (const uint8_t *)&ed, sizeof(ed), opts->read_only_requested,
                          opts->require_writable, cls, quar);
    if (rc) return (AdmStatus)rc;
    if (h->writable && (saw & 16)) {
        int fd = open_dir_nf(h->ed_fd, "vec_staging");
        if (fd >= 0) (void)close_result(fd, delete_edition_contents_except_depth(s, fd, NULL, false));
    }
    return run_io(h, "", (int64_t[7]){ h->writable ? IO_PIN : IO_UNPIN, -1, 0, saw << 8 }, NULL, 0, 1);
}

AdmStatus adm_store_open_edition_v2(AdmStore *store, const char *raw_name, const AdmStoreOpenOpts *opts,
                                    bool hint_lazy_v2, AdmStoreHandle *out) {
    if (!store || !raw_name || !opts || !out) return ADM_ERR_BAD_ARG;
    if (opts->require_writable && opts->read_only_requested) return ADM_ERR_BAD_ARG;
    handle_init(out, store);
    AdmNameDirScope nd = { store, out->enc_name, -1, -1, false };
    AdmStatus st = store_open_locked_name_dir(&nd, raw_name, 0);
    out->root_fd = nd.root_fd;
    out->name_fd = nd.name_fd;
    out->lock_held = nd.lock_held;
    if (out->lock_held) strcpy(out->raw_name, raw_name);
    if (st == ADM_OK) st = open_locked_edition(out, opts, hint_lazy_v2);
    if (st != ADM_OK) adm_store_handle_close(out);
    return st;
}

AdmStatus adm_store_open_edition(AdmStore *store, const char *raw_name, const AdmStoreOpenOpts *opts,
                                 AdmStoreHandle *out) {
    return adm_store_open_edition_v2(store, raw_name, opts, false, out);
}

/* Section 5.2 step 6: run creation barrier, stabilize .stable, clean different-boot .write-failed & garbage. */
AdmStatus adm_store_handle_prepare_mutation(AdmStoreHandle *h) {
    if (h == NULL || h->store == NULL) return ADM_ERR_BAD_ARG;
    int64_t pm = adm_s_prepare_plan((const uint8_t *)h, sizeof(*h), h->store->faults.fail_op != ADM_FAULT_NONE);
    if (pm <= 0) return (AdmStatus)pm;
    char dir[ADM_EDITION_DIR_BYTES + 1] = "ed-";
    strcpy(dir + 3, h->ed_id);
    EdFlow f = { h->store, h->enc_name, dir, { h->ed_fd, h->name_fd, h->root_fd }, h->dur_mode, h->dur_class,
                 h->heap_budget, NULL };
    AdmStatus st = adm_sp_s_handle_state((uint8_t *)h, sizeof(*h), 2 + (run_flow(&f, FLOW_PREPARE, pm) != ADM_OK));
    if (st != ADM_OK) return st;
    bool diff_boot = false; /* pm bit 8: drop a .write-failed proven to come from a different boot */
    if ((pm & 8) != 0 && !check_disk_write_failed(h->store, h->ed_fd, h->enc_name, h->ed_id, &diff_boot) && diff_boot)
        (void)safe_unlinkat(h->store, h->ed_fd, ".write-failed", false);
    if ((pm & 16) != 0) { /* sweep the other editions' garbage (none when the listing fails) */
        char ed_dirs[64][ADM_EDITION_DIR_BYTES + 1]; size_t ed_cnt = 0;
        if (list_edition_dirs_opt(h->store, h->name_fd, false, ed_dirs, 64u, &ed_cnt) != ADM_OK) ed_cnt = 0;
        for (size_t i = 0; i < ed_cnt; i++) {
            AdmEdClass c;
            if (strcmp(ed_dirs[i] + 3, h->ed_id) != 0 &&
                adm_store_classify_edition(h->store, h->name_fd, h->enc_name, ed_dirs[i], &c) == ADM_OK &&
                c.state == ADM_ED_GARBAGE) (void)remove_garbage_edition(h->store, h->name_fd, ed_dirs[i]);
        }
    }
    h->mutation_prepared = true;
    return ADM_OK;
}

AdmStatus adm_store_handle_read_file(AdmStoreHandle *h, const char *fname, uint64_t off,
                                     uint8_t *buf, size_t len, size_t *out_read) {
    if (!h || name_class(fname) < 2 || (!buf && len) || !adm_s_check_io_span(off, len)) return ADM_ERR_BAD_ARG;
    int fd = run_io(h, fname, (int64_t[7]){ IO_GET }, NULL, 0, 0);
    return fd < 0 ? (AdmStatus)fd : pread_all(fd, buf, len, off, out_read, NULL) < 0 ? ADM_ERR_IO : ADM_OK;
}

AdmStatus adm_store_handle_read_small_ro(AdmStoreHandle *h, const char *name, uint64_t max,
                                         uint8_t *buf, size_t cap, uint64_t *size, size_t *got) {
    if (!h || h->ed_fd < 0 || name_class(name) < 2 || (!buf && cap) || !size || !got) return ADM_ERR_BAD_ARG;
    *size = 0;
    *got = 0;
    if (h->store && h->store->faults.fail_op != ADM_FAULT_NONE) return ADM_ERR_BUSY;
    int fd = open_ro_nf(h->ed_fd, name);
    return fd < 0 ? errno_status(2, errno) : close_result(fd, read_bounded(fd, buf, cap, max, size, got));
}

#ifdef ADM_ENABLE_TEST_HOOKS
static _Atomic uint64_t g_adm_madv_calls[3]; /* MADV_NORMAL, MADV_RANDOM, MADV_WILLNEED test-hook counts */

void adm_test_reset_madv_counts(void) {
    for (int i = 0; i < 3; i++) atomic_store_explicit(&g_adm_madv_calls[i], 0u, memory_order_relaxed);
}

void adm_test_get_madv_counts(uint64_t *normal_out, uint64_t *random_out, uint64_t *willneed_out) {
    uint64_t *outs[3] = { normal_out, random_out, willneed_out };
    for (int i = 0; i < 3; i++)
        if (outs[i] != NULL) *outs[i] = atomic_load_explicit(&g_adm_madv_calls[i], memory_order_relaxed);
}

#define record_madv_hook(r) ((void)atomic_fetch_add_explicit(&g_adm_madv_calls[!!(r)], 1u, memory_order_relaxed))
#else
#define record_madv_hook(r) ((void)(r))
#endif

AdmStatus adm_store_handle_mmap_segment(AdmStoreHandle *h, const char *name, uint64_t n,
                                        int kind, void **base, size_t *len) {
    if (!h || h->ed_fd < 0 || name_class(name) < 2 || !base || !len) return ADM_ERR_BAD_ARG;
    *base = NULL;
    *len = 0;
    int64_t gv[7] = { 4, 0, 0, 0, n, kind, adm_store_handle_open_fd_count(h) };
    AdmStatus st = (AdmStatus)adm_s_store_handle_guard(3, NULL, 0, NULL, 0, gv);
    if (st != ADM_OK) return st;
    uint64_t size;
    int fd = open_reg_in_ed(h->ed_fd, name, O_RDONLY, 7, &size, NULL);
    if (fd < 0) return (AdmStatus)fd;
    void *p = size == n ? mmap(NULL, n, PROT_READ, MAP_PRIVATE, fd, 0) : MAP_FAILED;
    int err = errno;
    close(fd);
    if (size != n) return ADM_ERR_CORRUPT;
    if (p == MAP_FAILED) return errno_status(4, err);
    if (kind & ADM_MMAP_FLAG_RANDOM) (void)madvise(p, n, MADV_RANDOM);
    record_madv_hook(kind & ADM_MMAP_FLAG_RANDOM);
    *base = p;
    *len = n;
    return ADM_OK;
}

void adm_store_handle_discard_premmap(AdmStoreHandle *h) {
    if (h == NULL) return;
    if (h->premmap_base != NULL) (void)munmap(h->premmap_base, h->premmap_len);
    h->premmap_base = NULL; h->premmap_len = 0u; h->premmap_name[0] = '\0'; h->premmap_adaptive_random = false;
}

AdmStatus adm_store_handle_take_premmap(AdmStoreHandle *h, const char *name, uint64_t n, int kind,
                                        void **base, size_t *len, bool *adaptive) {
    if (adaptive) *adaptive = false;
    if (!h) return ADM_ERR_BAD_ARG;
    int64_t pv[] = { h->premmap_base != NULL, h->premmap_len, n, kind };
    const char *old = h->premmap_name;
    bool take = name && base && len && adm_s_store_handle_guard(1, (const uint8_t *)old, strlen(old),
                                                               (const uint8_t *)name, strlen(name), pv);
    if (take) {
        *base = h->premmap_base;
        *len = h->premmap_len;
        if (adaptive) *adaptive = h->premmap_adaptive_random;
        record_madv_hook(h->premmap_adaptive_random);
        h->premmap_base = NULL; /* handed out: the discard only resets the other fields */
    }
    adm_store_handle_discard_premmap(h);
    return take ? ADM_OK : adm_store_handle_mmap_segment(h, name, n, kind, base, len);
}

AdmStatus adm_store_handle_file_size(AdmStoreHandle *h, const char *fname, uint64_t *out_size) {
    if (h == NULL || name_class(fname) < 2 || out_size == NULL) return ADM_ERR_BAD_ARG;
    struct stat st;
    if (fstatat(h->ed_fd, fname, &st, AT_SYMLINK_NOFOLLOW) < 0) return errno_status(17, errno);
    return adm_sp_s_reg_stat(17, !!S_ISREG(st.st_mode), st.st_nlink, st.st_size, out_size);
}

AdmStatus adm_store_handle_write_file(AdmStoreHandle *h, const char *name, uint64_t off,
                                      const uint8_t *buf, size_t len, bool create) {
    if (!h || name_class(name) < 2 || (!buf && len) || !adm_s_check_io_span(off, len)) return ADM_ERR_BAD_ARG;
    return run_io(h, name, (int64_t[7]){ create ? IO_CREATE : IO_WRITE }, buf, len, off);
}

_Static_assert(sizeof(AdmLogLedger) == 40u && AT(AdmLogLedger, active, 0, bool *) && AT(AdmLogLedger, log_seq, 8, uint64_t *) &&
               AT(AdmLogLedger, end_offset, 16, uint64_t *) && AT(AdmLogLedger, appended_lsn, 24, uint64_t *) &&
               AT(AdmLogLedger, flushed_lsn, 32, uint64_t *), "AdmLogLedger layout");

/* NULL frame requests a flush. Only append rotates the single pin (<= 23 fds), and only success moves the ledger. An
 * append to the pinned log finds its row and writes without a step of the leaf. */
static AdmStatus log_io(AdmStoreHandle *h, uint64_t seq, const uint8_t *frame, size_t n, uint64_t lsn, uint64_t *out) {
    if (!h) return ADM_ERR_BAD_ARG;
    uint8_t *logs = (uint8_t *)h->logs;
    int64_t plan = adm_sp_s_log_plan(seq, h->active_log_fd < 0 ? 0 : h->active_log_seq, frame != NULL, lsn, n,
                                     h->poisoned, h->writable);
    if (plan < 0) return (AdmStatus)plan;
    char name[64];
    (void)adm_s_fmt_log_name(seq, (uint8_t *)name, sizeof(name));
    int64_t w[7] = { frame ? IO_ADMIT : IO_ADMIT_FLUSH, h->active_log_fd, 0, 0, plan };
    int64_t idx = plan ? -1 : adm_s_log_ledger_op(logs, sizeof(h->logs), seq, 0, 0, 0);
    AdmStatus st = idx < 0 ? run_io(h, name, w, NULL, 0, seq) : ADM_OK;
    if (st != ADM_OK) return st;
    if (idx < 0) idx = w[2];
    int64_t pos = frame ? adm_sp_s_log_step(logs, sizeof(h->logs), idx, 0, n, lsn) : 0;
    if (pos < 0) return ADM_ERR_BAD_ARG;
    st = frame ? write_all(h->store, h, (int)w[1], name, frame, n, pos)
               : run_io(h, name, (int64_t[7]){ plan ? IO_SYNC_CLOSE : IO_SYNC, w[1] }, NULL, 0, 0);
    if (st != ADM_OK) return st;
    pos = adm_sp_s_log_step(logs, sizeof(h->logs), idx, frame ? 1 : 3, n, lsn); /* the new end or the flushed LSN */
    if (out) *out = (uint64_t)pos;
    return ADM_OK;
}

AdmStatus adm_store_handle_append_log(AdmStoreHandle *h, uint64_t seq, uint64_t lsn, const uint8_t *p, size_t n) {
    return p ? log_io(h, seq, p, n, lsn, NULL) : ADM_ERR_BAD_ARG;
}

AdmStatus adm_store_handle_flush_log(AdmStoreHandle *h, uint64_t seq, uint64_t *out) {
    return log_io(h, seq, NULL, 0, 0, out);
}

AdmStatus adm_store_handle_flush_file(AdmStoreHandle *h, const char *fname) {
    if (!h || name_class(fname) < 2) return ADM_ERR_BAD_ARG;
    return run_io(h, fname, (int64_t[7]){ IO_FLUSH }, NULL, 0, 0);
}

AdmStatus adm_store_handle_close_file(AdmStoreHandle *h, const char *fname) {
    if (h == NULL || name_class(fname) < 2) return ADM_ERR_BAD_ARG;
    (void)run_io(h, fname, (int64_t[7]){ IO_CLOSE }, NULL, 0, 0);
    return ADM_OK;
}

AdmStatus adm_store_handle_write_manifest_slot(AdmStoreHandle *h, int k, const uint8_t *buf, size_t len) {
    if (!h || !buf || k < 0 || k > 1 || len != ADM_ADMN_SLOT_BYTES) return ADM_ERR_BAD_ARG;
    return run_io(h, ed_files[3 + k], (int64_t[7]){ IO_SLOT0 + k }, buf, len, 0);
}

void adm_store_handle_set_active_log(AdmStoreHandle *h, uint64_t log_seq) {
    if (h == NULL || log_seq == 0u) return;
    if (h->active_log_seq != log_seq) close_fd_p(&h->active_log_fd);
    h->active_log_seq = log_seq;
}

AdmStatus adm_store_handle_delete_file(AdmStoreHandle *h, const char *fname) {
    if (!h || !fname) return ADM_ERR_BAD_ARG;
    int64_t seq = adm_sp_s_delete((const uint8_t *)fname, strnlen(fname, 33), h->active_log_seq,
                                  h->poisoned, h->writable, h->mutation_prepared);
    if (seq < 0) return (AdmStatus)seq;
    (void)run_io(h, fname, (int64_t[7]){ IO_CLOSE }, NULL, 0, 0);
    if (seq) (void)adm_s_log_ledger_op((uint8_t *)h->logs, sizeof(h->logs), seq, 0, 0, 2);
    int st = safe_unlinkat(h->store, h->ed_fd, fname, false);
    return st < 0 ? (AdmStatus)st : ADM_OK;
}

AdmStatus adm_store_handle_list_engine_files(AdmStoreHandle *h, char names[][64], size_t cap, size_t *out_count) {
    if (!h || !out_count || (!names && cap)) return ADM_ERR_BAD_ARG;
    int64_t rows_len = cap > INT64_MAX / sizeof(*names) ? INT64_MAX : cap * sizeof(*names);
    int64_t cr = !h->cached_eng_valid ? -1 : /* A failed one-shot handoff rescans the directory. */
        adm_sp_s_rows_copy((uint8_t *)names, rows_len, (const uint8_t *)h->cached_eng_files,
                           sizeof(h->cached_eng_files), h->cached_eng_cnt, sizeof(*names));
    h->cached_eng_valid = false;
    ListRowsCtx ctx = { (uint8_t *)names, NULL, rows_len, (cr > 0) ? (int32_t)cr : 0, sizeof(*names) };
    int rc = (cr >= 0) ? 0 : walk_dir_entries(h->ed_fd, true, list_rows_visit, &ctx);
    *out_count = (size_t)ctx.cnt;
    return (rc == -3) ? ADM_ERR_CAPACITY_EXCEEDED : (rc == 0) ? ADM_OK : ADM_ERR_IO;
}

uint32_t adm_store_handle_open_fd_count(const AdmStoreHandle *h) {
    if (h == NULL) return 0u;
    int64_t fds[6] = { h->root_fd, h->name_fd, h->ed_fd, h->m0_fd, h->m1_fd, h->active_log_fd };
    return (uint32_t)adm_s_store_handle_guard(0, (const uint8_t *)h->cache, (int64_t)sizeof(h->cache), NULL, 0, fds);
}

void adm_store_handle_close(AdmStoreHandle *h) {
    if (h == NULL) return;
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++)
        if (h->cache[i].used) close(h->cache[i].fd);
    close_result(adm_sp_s_handle_state((uint8_t *)h, sizeof(*h), 0), 0);
    handle_drop_products(h);
    free(h->early_flushed);
    AdmNameDirScope nd = { h->store, h->enc_name, h->root_fd, h->name_fd, h->lock_held };
    name_dir_scope_close(&nd);
    (void)adm_sp_s_handle_state((uint8_t *)h, sizeof(*h), 4);
}

/* S9 destruction (section 5.3). */

#define ED_AT(field, byte) (offsetof(AdmEdClass, field) == (byte))
_Static_assert(sizeof(AdmEdClass) == 944 && ED_AT(state, 0) && ED_AT(has_destroying, 21) &&
               ED_AT(destroying_unreadable, 22) && READ_OK == 1 && READ_UNREADABLE == 2 &&
               ED_AT(destroy_rec.mode, 23) && ED_AT(destroy_rec.cls, 24) &&
               ED_AT(has_created, 283) && ED_AT(created_unreadable, 284) && ED_AT(created_rec.mode, 288) &&
               ED_AT(created_rec.cls, 289) && ED_AT(created_rec.heap_budget, 296) &&
               ED_AT(has_stable, 568) && ED_AT(stable_unreadable, 569) && ED_AT(stable_rec.mode, 576) &&
               ED_AT(stable_rec.cls, 577) && ED_AT(stable_rec.heap_budget, 584) && ED_AT(evidence_of_use, 856) &&
               ED_AT(slot0_valid, 857) && ED_AT(slot0_unreadable, 858) && ED_AT(slot0_hdr, 864) &&
               ED_AT(slot1_valid, 888) && ED_AT(slot1_unreadable, 889) && ED_AT(slot1_hdr, 896) &&
               ED_AT(slot0_hdr.generation, 864) && ED_AT(slot0_hdr.dur_mode, 872) && ED_AT(slot0_hdr.dur_class, 873) &&
               ED_AT(slot0_hdr.heap_budget, 880) && sizeof(AdmEdStateKind) == 4 && sizeof(bool) == 1 &&
               ADM_ED_DESTROYING == 1 && ADM_ED_UNREADABLE_META == 2 && ADM_ED_STABLE == 3 &&
               ADM_ED_UNSTABLE == 4 && ADM_ED_CORRUPT == 5 && ADM_ED_GARBAGE == 6 && ADM_MMAP_FLAG_RANDOM == 0x0200 &&
               ADM_ERR_DURABILITY_UNAVAILABLE == -8 && sizeof(void *) == 8u && sizeof(long) == 8u &&
               AT(AdmSlotHeader, generation, 0, uint64_t *) && AT(AdmSlotHeader, heap_budget, 16, int64_t *) &&
               AT(AdmCreationRec, heap_budget, 8, uint64_t *),
               "AdmEdClass & store_leaf_s constants + LP64 signedness");
_Static_assert(sizeof(AdmStoreHandle) == 4736 && H_AT(ed_id, 370, char (*)[17]) && H_AT(dur_mode, 387, uint8_t *) &&
               H_AT(dur_class, 388, uint8_t *) && H_AT(heap_budget, 392, uint64_t *) &&
               H_AT(selected_manifest_gen, 408, uint64_t *) && H_AT(mutation_prepared, 416, bool *) &&
               H_AT(ed_stat_valid, 456, bool *) && H_AT(ed_dev, 464, uint64_t *) && H_AT(ed_ino, 472, uint64_t *) &&
               H_AT(had_diff_boot_wf, 2584, bool *) && H_AT(had_garbage_eds, 2585, bool *) && ED_AT(ed_id, 4) &&
               ED_AT(ed_stat_valid, 920) && ED_AT(ed_dev, 928) && ED_AT(ed_ino, 936), "S7 admission layout");
_Static_assert(AT(AdmFaultHooks, fail_countdown, 180, int *) && sizeof(int) == 4 && sizeof(size_t) == 8 && ADM_MAX_LOGS == 16 &&
               H_AT(writable, 400, bool *) && H_AT(dur_degraded, 401, bool *) && H_AT(was_unstable, 402, bool *) && H_AT(stable_valid, 403, bool *) &&
               H_AT(lock_held, 419, bool *) && H_AT(root_fd, 420, int *) && H_AT(name_fd, 424, int *) &&
               H_AT(active_log_seq, 448, uint64_t *) && H_AT(early_flushed, 1896, AdmEarlyFlushEntry **) &&
               H_AT(logs, 1912, AdmLogLedger (*)[16]) && H_AT(cached_m0, 2552, uint8_t **) && H_AT(cached_m1, 2568, uint8_t **) &&
               H_AT(cached_m0_len, 2560, size_t *) && H_AT(cached_m1_len, 2576, size_t *) && H_AT(cached_eng_valid, 2586, bool *),
               "POSIX fault and handle layout");
#undef ED_AT
#undef AT
#undef H_AT

/* S4 refuses live editions immediately and preflights each inherited intent in FLOW_DESTROY. S9 checks
 * unmap quarantine before classification and preflights the entire batch before writing any new intent. */
static AdmStatus retire_editions(AdmNameDirScope *nd, EdBatch *b, bool create) {
    AdmStore *store = nd->store;
    const char *name = nd->enc_name;
    int fd = nd->name_fd;
    size_t n = 0;
    AdmStatus st = list_edition_dirs_opt(store, fd, false, b->dirs, 64, &n);
    if (st != ADM_OK || n == 0) return st;
    for (size_t i = 0; !create && i < n; i++)
        if (adm_store_is_unmap_quarantined(store, name, b->dirs[i] + 3)) return ADM_ERR_IO;
    for (size_t i = 0; i < n; i++) {
        AdmEdClass *r = &b->rows[i];
        st = adm_store_classify_edition(store, fd, name, b->dirs[i], r);
        if (st == ADM_OK && create) st = (AdmStatus)adm_s_create_check_editions((const uint8_t *)r, sizeof(*r), 1);
        if (st != ADM_OK) return st;
    }
    uint8_t mc[128] = {0}, act[64], ops[128];
    const uint8_t *rows = (const uint8_t *)b->rows;
    int64_t cb = (int64_t)(n * sizeof(*b->rows)), dplan = !create;
    for (int pass = 0; pass < 2 && dplan == 1; pass++)
        dplan = adm_s_destroy_plan_editions(rows, cb, n, pass ? adm_store_detect_class(store) : -1,
                                            adm_store_strongest_root_class(), mc);
    if (dplan != 0) return (AdmStatus)dplan;
    int64_t count = adm_sp_s_destroy_actions(rows, cb, n, mc, sizeof(mc), act, sizeof(act));
    int64_t end = adm_sp_s_retire(act, count, ops, sizeof(ops));
    if (end < 0) return ADM_ERR_CORRUPT;
    for (int64_t p = 0; p < end && st == ADM_OK; p++) {
        int i = ops[p] & 63, op = ops[p] >> 6;
        const AdmDestroyRec *r = &b->rows[i].destroy_rec; /* mc repeats an inherited record, but only for S9 */
        EdFlow f = { store, name, b->dirs[i], { -1, fd, nd->root_fd }, create ? r->mode : mc[2 * i],
                     create ? r->cls : mc[2 * i + 1], 0, NULL };
        st = op == 2 ? remove_garbage_edition(store, fd, f.dir) : open_and_run(&f, op, create ? FLOW_PREFLIGHT : 0);
    }
    return st;
}

/* noinline: its ~62 KiB EdBatch must not stack on create's frame in a caller (Clang instrumentation). */
__attribute__((noinline)) AdmStatus adm_store_destroy_name(AdmStore *store, const char *raw_name) {
    if (store == NULL || raw_name == NULL) return ADM_ERR_BAD_ARG;
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    AdmNameDirScope nd = { store, enc_name, -1, -1, false };
    AdmStatus st = store_open_locked_name_dir(&nd, raw_name, 2);
    EdBatch batch;
    if (st == ADM_OK && nd.name_fd >= 0) st = retire_editions(&nd, &batch, false);
    name_dir_scope_close(&nd);
    return st;
}

/* Standalone ADMH v1 vector import/export (addendum section 2.5). */

static AdmStatus vec_check_parent_outside_managed(const AdmStoreHandle *h, int pfd) {
#if defined(__APPLE__)
    char p_canon[PATH_MAX], e_canon[PATH_MAX];
    if (fcntl(pfd, F_GETPATH, p_canon) < 0 || fcntl(h->ed_fd, F_GETPATH, e_canon) < 0) return ADM_ERR_BAD_ARG;
    size_t plen = strlen(p_canon), elen = strlen(e_canon);
    if (!plen || !elen || (elen == 1 && *e_canon == '/')) return ADM_ERR_BAD_ARG;
    return adm_s_path_norm_and_contain((uint8_t *)p_canon, PATH_MAX, plen, (uint8_t *)e_canon, PATH_MAX, elen)
           ? ADM_ERR_BAD_ARG : ADM_OK;
#else
    struct stat st, vs;
    int fd = h->ed_fd;
    bool cached = h->ed_stat_valid, known = cached || (fd >= 0 && fstat(fd, &st) == 0);
    bool stage = fd >= 0 && fstatat(fd, "vec_staging", &vs, AT_SYMLINK_NOFOLLOW) == 0;
    if (!known) return ADM_ERR_BAD_ARG;
    uint64_t ids[6] = { cached ? h->ed_dev : st.st_dev, cached ? h->ed_ino : st.st_ino,
                        stage ? vs.st_dev : 0, stage ? vs.st_ino : 0 };
    for (int d = 0, cur = pfd; ; d++) { /* The caller retains pfd. */
        int step = fstat(cur, &st) ? -1 : adm_sp_s_ascend((uint8_t *)ids, sizeof(ids), stage, d, st.st_dev, st.st_ino);
        int next = step > 0 ? openat(cur, "..", O_PATH | O_DIRECTORY | O_CLOEXEC) : -1;
        if (cur != pfd) close(cur);
        if (next < 0) return step == 0 ? ADM_OK : ADM_ERR_BAD_ARG;
        cur = next;
    }
#endif
}

AdmStatus adm_store_vec_split_and_check_parent(const AdmStoreHandle *h, const char *path,
                                               bool allow_opath_fallback, uint32_t reserve_fds,
                                               int *out_parent_fd, char *out_leaf, size_t leaf_cap) {
    if (!h || !path || !path[0] || !out_parent_fd || !out_leaf || leaf_cap < 4u) return ADM_ERR_BAD_ARG;
    *out_parent_fd = -1; out_leaf[0] = '\0';
    int64_t pv[4] = {0};
    if (adm_s_path_split_parent((const uint8_t *)path, (int64_t)strlen(path), (int64_t)leaf_cap, pv) == 0) return ADM_ERR_BAD_ARG;
    if ((uint64_t)reserve_fds + adm_store_handle_open_fd_count(h) > 23) return ADM_ERR_CAPACITY_EXCEEDED;
    char *pdir = pv[0] == 2 ? strndup(path, (size_t)pv[1]) : NULL;
    const char *dir = pv[0] == 2 ? pdir : (pv[0] == 0) ? "." : "/";
    if (!dir) return ADM_ERR_CAPACITY_EXCEEDED;
    int pfd = openat(AT_FDCWD, dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
#if defined(__linux__) && defined(O_PATH)
    if (pfd < 0 && allow_opath_fallback && pv[0] != 1 && errno == EACCES)
        pfd = openat(AT_FDCWD, dir, O_PATH | O_DIRECTORY | O_CLOEXEC);
#else
    (void)allow_opath_fallback;
#endif
    AdmStatus ast = pfd < 0 ? errno_status(5, errno) : vec_check_parent_outside_managed(h, pfd);
    free(pdir);
    if (ast != ADM_OK) return close_result(pfd, ast);
    memcpy(out_leaf, path + (size_t)pv[2], (size_t)pv[3] + 1u);
    *out_parent_fd = pfd; return ADM_OK;
}

static bool vec_copy_fd_exact(int sfd, int dfd, uint64_t fsz, uint8_t *cbuf) {
    for (uint64_t copied = 0u; copied < fsz; ) {
        size_t want = ((fsz - copied) > 65536u) ? 65536u : (size_t)(fsz - copied);
        if (pread_all(sfd, cbuf, want, k_off_cur, NULL, NULL) != 0 ||
            write_all(NULL, NULL, dfd, "vec_staging", cbuf, want, copied)) return false;
        copied += (uint64_t)want;
    }
    return pread_all(sfd, (uint8_t[1]){0}, 1, k_off_cur, NULL, NULL) == 1;
}

static __attribute__((noinline)) int vec_open_unique_excl(int dirfd, uint64_t seq, int64_t sid,
                                                        const char *avoid, char name[96]) {
    static _Atomic uint64_t exp_seq;
    size_t n = avoid ? strlen(avoid) : 0;
    for (uint64_t i = 0; i < 256; i++) {
        int64_t fv[] = { avoid ? seq : seq + i, avoid ? (int64_t)(atomic_fetch_add(&exp_seq, 1) + 1) : sid };
        int64_t rc = adm_s_store_fmt_name((uint8_t *)name, 96, avoid ? 2 : 0, fv, (const uint8_t *)avoid, n);
        if (rc < 0) break;
        if (!rc) continue;
        int fd = open_nf(dirfd, name, O_CREAT | O_EXCL | O_WRONLY);
        if (fd >= 0 || errno != EEXIST) return fd;
    }
    return -1;
}

AdmStatus adm_store_vec_open_and_stage(AdmStoreHandle *h, const char *path, bool copy_to_staging,
                                       uint64_t seq, int64_t sid, uint64_t *out_size, int *out_fd,
                                       char *out_stage_name, size_t stage_cap) {
    if (h == NULL || path == NULL || out_size == NULL || out_fd == NULL) return ADM_ERR_BAD_ARG;
    *out_size = 0u; *out_fd = -1;
    if (out_stage_name != NULL && stage_cap > 0u) out_stage_name[0] = '\0';
    int pfd;
    char leaf[256];
    AdmStatus st = adm_store_vec_split_and_check_parent(h, path, true, 3 + copy_to_staging, &pfd, leaf, sizeof(leaf));
    if (st != ADM_OK) return st;
    int sfd = open_ro_nf(pfd, leaf);
    if (sfd < 0) return close_result(pfd, errno_status(8, errno));
    close(pfd);
    struct stat sb;
    int kind = fstat(sfd, &sb) ? -1 : !!S_ISREG(sb.st_mode);
    uint64_t fsz = kind == 1 ? (uint64_t)sb.st_size : 0;
    size_t cap = h->writable && h->ed_fd >= 0 && h->store && out_stage_name ? stage_cap : 0;
    int plan = (int)adm_sp_s_vec_stat(copy_to_staging, kind, fsz, cap);
    if (plan < 0) return close_result(sfd, plan);
    if (plan) {
        if (adm_store_free_space(h->store) < fsz) return close_result(sfd, ADM_ERR_QUOTA_FULL);
        if (mkdirat(h->ed_fd, "vec_staging", 0700) && errno != EEXIST) return close_result(sfd, ADM_ERR_IO);
        int dir = open_dir_nf(h->ed_fd, "vec_staging"), err = 0;
        int dst = dir < 0 ? -1 : vec_open_unique_excl(dir, seq, sid, NULL, leaf);
        if (dst < 0) return close_result(dir, close_result(sfd, ADM_ERR_IO));
        uint8_t *buf = malloc(65536);
        if (!buf) st = ADM_ERR_CAPACITY_EXCEEDED;
        else if (!vec_copy_fd_exact(sfd, dst, fsz, buf) || fchmod(dst, 0400) || fsync(dst)) st = ADM_ERR_IO;
        free(buf);
        close(sfd);
        close(dst);
        if (!st && flush_dir_fd(h->store, dir, "vec_staging", &err)) st = errno_status(19, err);
        sfd = st ? -1 : open_ro_nf(dir, leaf);
        if (!st && sfd < 0) st = ADM_ERR_IO;
        if (!st) st = fstat(sfd, &sb) ? ADM_ERR_CORRUPT : adm_sp_s_vec_stat(2, !!S_ISREG(sb.st_mode), sb.st_size, fsz);
        if (st) unlinkat(dir, leaf, 0);
        close(dir);
        if (st) return close_result(sfd, st);
        strcpy(out_stage_name, leaf);
    }
    *out_size = fsz;
    *out_fd = sfd;
    return ADM_OK;
}

void adm_store_vec_unlink_staged(AdmStoreHandle *h, const char *stage_name) {
    if (h == NULL || h->ed_fd < 0 || stage_name == NULL || stage_name[0] == '\0') return;
    int sdir_fd = open_dir_nf(h->ed_fd, "vec_staging");
    if (sdir_fd >= 0) { (void)unlinkat(sdir_fd, stage_name, 0); close(sdir_fd); }
}

AdmStatus adm_store_vec_export_preflight(const AdmStoreHandle *h, const char *out_path,
                                         int *out_parent_fd, char *out_leaf, size_t leaf_cap) {
    int pfd = -1;
    AdmStatus st = adm_store_vec_split_and_check_parent(h, out_path, false, 3u, &pfd, out_leaf, leaf_cap);
    if (st != ADM_OK) return st;
    struct stat lst;
    int fr = fstatat(pfd, out_leaf, &lst, AT_SYMLINK_NOFOLLOW);
    st = adm_sp_s_vec_stat(3, fr ? (errno == ENOENT ? -2 : -1) : !!S_ISREG(lst.st_mode), 0, 0);
    if (st) out_leaf[0] = '\0';
    else *out_parent_fd = pfd;
    return st ? close_result(pfd, st) : ADM_OK;
}

AdmStatus adm_store_vec_export_commit(int parent_fd, const char *leaf, const uint8_t *data, size_t len) {
    if (parent_fd < 0 || leaf == NULL || leaf[0] == '\0' || (data == NULL && len > 0u)) return ADM_ERR_BAD_ARG;
    char tmp_leaf[96];
    int tfd = vec_open_unique_excl(parent_fd, (unsigned long)getpid(), 0, leaf, tmp_leaf);
    if (tfd < 0) return ADM_ERR_IO;
    bool ok = write_all(NULL, NULL, tfd, tmp_leaf, data, len, 0) == 0 && fsync(tfd) == 0;
    close(tfd);
    if (ok && renameat(parent_fd, tmp_leaf, parent_fd, leaf) == 0)
        return fsync(parent_fd) < 0 ? errno_status(19, errno) : ADM_OK;
    AdmStatus st = ok ? errno_status(6, errno) : ADM_ERR_IO;
    (void)unlinkat(parent_fd, tmp_leaf, 0);
    return st;
}
