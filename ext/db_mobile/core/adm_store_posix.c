/*
 * AlienDB Mobile Native C11 Core: POSIX S1-S10 storage adapter.
 *
 * Implements docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md sections 3, 4, 5, 6, 11:
 *   - Descriptor-relative openat/fstatat/unlinkat with O_CLOEXEC, O_NOFOLLOW,
 *     AT_SYMLINK_NOFOLLOW, and pre-unlink type verification.
 *   - Exact section 3.2 6-state edition classifier + evidence-of-use check.
 *   - Section 4 durability class detection (/proc/self/mountinfo allowlist on Linux).
 *   - Section 5 lifecycle protocols (ancestry/creation/destruction barriers,
 *     2-check finishing-destruction gate, S4 create, S7/S8 open, S9 destroy).
 *   - Section 6.3 flock + in-process mutex exclusion.
 *   - Section 6.4 cached boot_id, 64-entry data & intent quarantine registries
 *     with fail-closed overflow latches, .write-failed (ADMF), atomic
 *     zero-byte .intent-failed-<boot_id> / .intent-failed-unknown.
 *   - Section 3.3 16-handle LRU cache (<= 23 FDs total), dirty-eviction early
 *     flush, 448-entry succeeded early-flush table, short-pwrite retry, poisoning.
 *   - Section 6.5 free space (fstatvfs) + deterministic fault-injection hooks.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_store.h"
#include "adm_apple_hooks.h"

#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#ifdef ADM_ENABLE_TEST_HOOKS
#include <stdatomic.h>
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#if defined(__linux__)
#include <sys/syscall.h>
#endif
#include <sys/types.h>
#include <unistd.h>

#if defined(__linux__)
#include <sys/random.h>
#include <sys/sysmacros.h>
#endif

#ifndef O_CLOEXEC
#define O_CLOEXEC 0
#endif
#if !defined(O_NOFOLLOW) || (O_NOFOLLOW == 0)
#error "AlienDB Mobile POSIX mmap target requires real O_NOFOLLOW != 0"
#endif

/* Portable non-Apple stubs for adm_apple_hooks.h (Apple builds link adm_apple_hooks.m). */
#ifndef __APPLE__
AdmStatus adm_apple_exclude_backup(const char *path) {
    (void)path;
    return ADM_OK;
}
AdmStatus adm_apple_set_protection(const char *path) {
    (void)path;
    return ADM_OK;
}
uint64_t adm_apple_proc_available_memory(void) {
    return UINT64_MAX;
}
bool adm_apple_read_boot_id(char *out, size_t cap) {
    (void)out;
    (void)cap;
    return false;
}
#endif

/* --------------------------------------------------------------------------
 * Fault-injection and low-level POSIX I/O helpers
 * -------------------------------------------------------------------------- */

static bool fault_should_fail(AdmStore *store, AdmFaultOp op, const char *name, int *out_err) {
    if (store == NULL || store->faults.fail_op != op) {
        return false;
    }
    if (store->faults.fail_match_name != NULL && store->faults.fail_match_name[0] != '\0') {
        if (name == NULL || strstr(name, store->faults.fail_match_name) == NULL) {
            return false;
        }
    }
    if (store->faults.fail_countdown > 0) {
        store->faults.fail_countdown--;
        return false;
    }
    if (out_err != NULL) {
        *out_err = (store->faults.fail_errno != 0) ? store->faults.fail_errno : EIO;
    }
    if (store->faults.fail_once) {
        store->faults.fail_op = ADM_FAULT_NONE;
    }
    return true;
}

static void emit_step(AdmStore *store, const char *step_tag, const char *enc_name, const char *ed_id) {
    if (store != NULL && store->faults.step_hook != NULL) {
        store->faults.step_hook(store->faults.step_hook_ctx, step_tag, enc_name, ed_id);
    }
}

static AdmStatus errno_to_write_status(int err) {
    if (err == ENOSPC || err == EDQUOT) {
        return ADM_ERR_QUOTA_FULL;
    }
    return ADM_ERR_PERSIST_FAILED;
}

static uint64_t adm_off_max(void) {
    return (sizeof(off_t) >= 8u) ? (uint64_t)INT64_MAX : (uint64_t)INT32_MAX;
}

static bool check_io_span(uint64_t off, size_t len) {
    uint64_t omax = adm_off_max();
    if (off > omax) {
        return false;
    }
    if ((uint64_t)len > omax - off) {
        return false;
    }
    return true;
}

#ifdef ADM_TEST_FAULT_INJECT
typedef ssize_t (*AdmTestPwriteHookFn)(int fd, const char *name, const uint8_t *buf, size_t len, uint64_t off,
                                       int *out_errno);
AdmTestPwriteHookFn g_adm_test_pwrite_hook = NULL;
#endif

static int pwrite_all(AdmStore *store, int fd, const char *name, const uint8_t *buf, size_t len, uint64_t off,
                      int *out_err) {
    if (!check_io_span(off, len)) {
        if (out_err != NULL) {
            *out_err = EOVERFLOW;
        }
        return -1;
    }
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_FILE_WRITE, name, &ferr)) {
        if (out_err != NULL) {
            *out_err = ferr;
        }
        return -1;
    }
    size_t done = 0;
    while (done < len) {
        ssize_t n;
#ifdef ADM_TEST_FAULT_INJECT
        if (g_adm_test_pwrite_hook != NULL) {
            int herr = 0;
            n = g_adm_test_pwrite_hook(fd, name, buf + done, len - done, off + (uint64_t)done, &herr);
            if (n < 0) {
                errno = (herr != 0) ? herr : EIO;
            } else if ((size_t)n > len - done) {
                errno = EIO;
                n = -1;
            }
        } else {
            n = pwrite(fd, buf + done, len - done, (off_t)(off + (uint64_t)done));
        }
#else
        n = pwrite(fd, buf + done, len - done, (off_t)(off + (uint64_t)done));
#endif
        if (n < 0) {
            if (errno == EINTR) {
                continue;
            }
            if (out_err != NULL) {
                *out_err = errno;
            }
            return -1;
        }
        if (n == 0) {
            if (out_err != NULL) {
                *out_err = EIO;
            }
            return -1;
        }
        done += (size_t)n;
    }
    return 0;
}

static int pread_all(int fd, uint8_t *buf, size_t len, uint64_t off, size_t *out_read, int *out_err) {
    if (!check_io_span(off, len)) {
        if (out_err != NULL) {
            *out_err = EOVERFLOW;
        }
        return -1;
    }
    size_t done = 0;
    while (done < len) {
        ssize_t n = pread(fd, buf + done, len - done, (off_t)(off + (uint64_t)done));
        if (n < 0) {
            if (errno == EINTR) {
                continue;
            }
            if (out_err != NULL) {
                *out_err = errno;
            }
            return -1;
        }
        if (n == 0) {
            break;
        }
        done += (size_t)n;
    }
    if (out_read != NULL) {
        *out_read = done;
    }
    return 0;
}

static int flush_file_fd(AdmStore *store, int fd, const char *name, int *out_err) {
    if (store != NULL) {
        store->faults.flush_file_count++;
    }
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_FILE_FLUSH, name, &ferr)) {
        if (out_err != NULL) {
            *out_err = ferr;
        }
        return -1;
    }
    int rc;
    do {
#if defined(__APPLE__)
        rc = fsync(fd);
#else
        rc = fdatasync(fd);
#endif
    } while (rc < 0 && errno == EINTR);
    if (rc < 0 && out_err != NULL) {
        *out_err = errno;
    }
    return rc;
}

static int flush_dir_fd(AdmStore *store, int dirfd, const char *name, int *out_err) {
    if (store != NULL) {
        store->faults.flush_dir_count++;
    }
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_DIR_FLUSH, name, &ferr)) {
        if (out_err != NULL) {
            *out_err = ferr;
        }
        return -1;
    }
    int rc;
    do {
        rc = fsync(dirfd);
    } while (rc < 0 && errno == EINTR);
    if (rc < 0 && out_err != NULL) {
        *out_err = errno;
    }
    return rc;
}

static int flush_dir_path(AdmStore *store, const char *path, int *out_err) {
    int fd = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        if (out_err != NULL) {
            *out_err = errno;
        }
        return -1;
    }
    int rc = flush_dir_fd(store, fd, path, out_err);
    close(fd);
    return rc;
}

/* Verify entry type via fstatat(AT_SYMLINK_NOFOLLOW) before unlinkat (section 3.2). */
static AdmStatus safe_unlinkat(AdmStore *store, int dirfd, const char *name, bool want_dir, bool *was_present) {
    if (was_present != NULL) {
        *was_present = false;
    }
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_STAT, name, &ferr)) {
        return (ferr == ENOENT) ? ADM_OK : ADM_ERR_PERSIST_FAILED;
    }
    struct stat st;
    if (fstatat(dirfd, name, &st, AT_SYMLINK_NOFOLLOW) < 0) {
        if (errno == ENOENT) {
            return ADM_OK;
        }
        return ADM_ERR_PERSIST_FAILED;
    }
    if (was_present != NULL) {
        *was_present = true;
    }
    if (S_ISLNK(st.st_mode)) {
        return ADM_ERR_CORRUPT;
    }
    if (want_dir) {
        if (!S_ISDIR(st.st_mode)) {
            return ADM_ERR_CORRUPT;
        }
    } else {
        if (!S_ISREG(st.st_mode)) {
            return ADM_ERR_CORRUPT;
        }
    }
    if (fault_should_fail(store, ADM_FAULT_UNLINK, name, &ferr)) {
        return ADM_ERR_PERSIST_FAILED;
    }
    if (unlinkat(dirfd, name, want_dir ? AT_REMOVEDIR : 0) < 0) {
        if (errno == ENOENT) {
            return ADM_OK;
        }
        return ADM_ERR_PERSIST_FAILED;
    }
    return ADM_OK;
}

static void get_effective_boot(const AdmStore *store, bool *out_known, char *out_id, size_t cap) {
    if (store->faults.override_boot_mode == 2) {
        *out_known = false;
        if (cap > 0) {
            out_id[0] = '\0';
        }
        return;
    }
    if (store->faults.override_boot_mode == 1) {
        bool ok = adm_boot_id_valid(store->faults.override_boot_id);
        *out_known = ok;
        if (ok && cap > strlen(store->faults.override_boot_id)) {
            strcpy(out_id, store->faults.override_boot_id);
        } else if (cap > 0) {
            out_id[0] = '\0';
        }
        return;
    }
    *out_known = store->boot_known;
    if (store->boot_known && cap > strlen(store->boot_id)) {
        strcpy(out_id, store->boot_id);
    } else if (cap > 0) {
        out_id[0] = '\0';
    }
}

/* --------------------------------------------------------------------------
 * Initialization, CSPRNG, boot_id, and mountinfo durability class detection
 * -------------------------------------------------------------------------- */

static bool read_linux_boot_id(char *out, size_t cap) {
#if defined(__linux__)
    int fd = open("/proc/sys/kernel/random/boot_id", O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        return false;
    }
    char buf[ADM_MAX_BOOT_BYTES + 8];
    size_t len = 0u;
    while (len < sizeof(buf) - 1u) {
        ssize_t n = read(fd, buf + len, sizeof(buf) - 1u - len);
        if (n < 0) {
            if (errno == EINTR) {
                continue;
            }
            close(fd);
            return false;
        }
        if (n == 0) {
            break;
        }
        len += (size_t)n;
    }
    close(fd);
    if (len == 0u) {
        return false;
    }
    buf[len] = '\0';
    while (len > 0u && (buf[len - 1u] == '\n' || buf[len - 1u] == '\r' || buf[len - 1u] == ' ')) {
        buf[--len] = '\0';
    }
    if (!adm_boot_id_valid(buf) || len + 1u > cap) {
        return false;
    }
    memcpy(out, buf, len + 1u);
    return true;
#else
    return adm_apple_read_boot_id(out, cap);
#endif
}

AdmStatus adm_store_init(AdmStore *store, const char *root_path, const char *container_path) {
    if (store == NULL || root_path == NULL || root_path[0] == '\0') {
        return ADM_ERR_BAD_ARG;
    }
    size_t rlen = strlen(root_path);
    if (rlen >= sizeof(store->root_path)) {
        return ADM_ERR_BAD_ARG;
    }
    memset(store, 0, sizeof(*store));
    memcpy(store->root_path, root_path, rlen + 1u);
    while (rlen > 1u && store->root_path[rlen - 1u] == '/') {
        store->root_path[--rlen] = '\0';
    }
    if (container_path != NULL && container_path[0] != '\0') {
        size_t clen = strlen(container_path);
        if (clen >= sizeof(store->container_path)) {
            return ADM_ERR_BAD_ARG;
        }
        memcpy(store->container_path, container_path, clen + 1u);
        while (clen > 1u && store->container_path[clen - 1u] == '/') {
            store->container_path[--clen] = '\0';
        }
        /* Reject root_path outside container_path (strict component-boundary prefix check). */
        if (clen > rlen || strncmp(store->root_path, store->container_path, clen) != 0 ||
            (clen > 1u && store->root_path[clen] != '\0' && store->root_path[clen] != '/')) {
            memset(store, 0, sizeof(*store));
            return ADM_ERR_BAD_ARG;
        }
    }
    if (pthread_mutex_init(&store->mu, NULL) != 0) {
        return ADM_ERR_IO;
    }
    {
        size_t sc_len = ADM_SLOT_FRAME_HEAD + ADM_ADMN_SLOT_BYTES + ADM_SLOT_FRAME_TAIL;
        store->slot_scratch = (uint8_t *)malloc(sc_len);
        if (store->slot_scratch != NULL) {
            memset(store->slot_scratch, 0, sc_len);
        }
    }
    store->slot_scratch_in_use = false;
    store->boot_known = read_linux_boot_id(store->boot_id, sizeof(store->boot_id));
    adm_store_reset_faults(store);
    return ADM_OK;
}

void adm_store_destroy(AdmStore *store) {
    if (store == NULL) return;
    free(store->slot_scratch);
    store->slot_scratch = NULL;
    pthread_mutex_destroy(&store->mu);
    memset(store, 0, sizeof(*store));
}

uint8_t *adm_store_borrow_slot_buf(AdmStore *store) {
    if (store != NULL && store->slot_scratch != NULL) {
        pthread_mutex_lock(&store->mu);
        if (!store->slot_scratch_in_use) {
            store->slot_scratch_in_use = true;
            uint8_t *p = store->slot_scratch;
            pthread_mutex_unlock(&store->mu);
            return p;
        }
        pthread_mutex_unlock(&store->mu);
    }
    return (uint8_t *)malloc(ADM_SLOT_FRAME_HEAD + ADM_ADMN_SLOT_BYTES + ADM_SLOT_FRAME_TAIL);
}

void adm_store_release_slot_buf(AdmStore *store, uint8_t *buf) {
    if (buf == NULL) return;
    if (store != NULL && buf == store->slot_scratch) {
        pthread_mutex_lock(&store->mu);
        store->slot_scratch_in_use = false;
        pthread_mutex_unlock(&store->mu);
        return;
    }
    free(buf);
}

void adm_store_reset_faults(AdmStore *store) {
    if (store == NULL) return;
    memset(&store->faults, 0, sizeof(store->faults));
    store->faults.override_class = -1;
    store->faults.override_free_space = -1;
    store->faults.override_boot_mode = 0;
}

bool adm_store_boot_id(const AdmStore *store, char *out, size_t out_cap) {
    if (store == NULL || out == NULL || out_cap == 0u) {
        return false;
    }
    bool known = false;
    get_effective_boot(store, &known, out, out_cap);
    return known;
}

AdmStatus adm_store_random_bytes(uint8_t *out, size_t len) {
    if (out == NULL && len > 0u) {
        return ADM_ERR_BAD_ARG;
    }
    if (len == 0u) {
        return ADM_OK;
    }
#if defined(__APPLE__) || defined(__ANDROID__)
    arc4random_buf(out, len);
    return ADM_OK;
#elif defined(__linux__)
    size_t done = 0;
    while (done < len) {
        ssize_t n = getrandom(out + done, len - done, 0);
        if (n < 0) {
            if (errno == EINTR) {
                continue;
            }
            break;
        }
        done += (size_t)n;
    }
    if (done == len) {
        return ADM_OK;
    }
#endif
    int fd = open("/dev/urandom", O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        return ADM_ERR_IO;
    }
    size_t got = 0;
    while (got < len) {
        ssize_t n = read(fd, out + got, len - got);
        if (n < 0) {
            if (errno == EINTR) {
                continue;
            }
            close(fd);
            return ADM_ERR_IO;
        }
        if (n == 0) {
            close(fd);
            return ADM_ERR_IO;
        }
        got += (size_t)n;
    }
    close(fd);
    return ADM_OK;
}

uint8_t adm_store_strongest_root_class(void) {
#if defined(__APPLE__)
    return ADM_DUR_CLASS_TERM;
#else
    return ADM_DUR_CLASS_POWER;
#endif
}

static bool csv_has_token_opt(const char *opts, const char *tok, bool allow_colon) {
    if (opts == NULL || tok == NULL) return false;
    size_t tlen = strlen(tok);
    for (const char *p = opts; *p != '\0'; ) {
        const char *comma = strchr(p, ',');
        size_t slen = (comma != NULL) ? (size_t)(comma - p) : strlen(p);
        if ((slen == tlen || (allow_colon && slen > tlen && p[tlen] == ':')) && memcmp(p, tok, tlen) == 0) {
            return true;
        }
        if (comma == NULL) break;
        p = comma + 1;
    }
    return false;
}

static bool csv_has_token(const char *opts, const char *tok) { return csv_has_token_opt(opts, tok, false); }
static bool csv_has_token_or_colon_arg(const char *opts, const char *tok) { return csv_has_token_opt(opts, tok, true); }

/* Parse /proc/self/mountinfo content for (dev_major, dev_minor) per section 4 allowlist.
 * Fails closed to ADM_DUR_CLASS_TERM if any matching mount entry degrades barriers, omits
 * required options, uses an unallowlisted fstype, is truncated without trailing newline,
 * or cannot be parsed cleanly. */
uint8_t adm_store_parse_mountinfo_class(const char *mountinfo_text, unsigned long dev_major, unsigned long dev_minor) {
    if (mountinfo_text == NULL) {
        return ADM_DUR_CLASS_TERM;
    }
    char want_dev[64];
    snprintf(want_dev, sizeof(want_dev), "%lu:%lu", dev_major, dev_minor);
    size_t want_len = strlen(want_dev);
    bool found = false;
    const char *line = mountinfo_text;
    while (*line != '\0') {
        const char *nl = strchr(line, '\n');
        if (nl == NULL) {
            return ADM_DUR_CLASS_TERM;
        }
        size_t llen = (size_t)(nl - line);
        if (llen > 0u) {
            if (llen >= 2048u) {
                for (size_t pos = 0u; pos + want_len <= llen; pos++) {
                    if (memcmp(line + pos, want_dev, want_len) == 0 &&
                        (pos == 0u || line[pos - 1u] == ' ') &&
                        (pos + want_len == llen || line[pos + want_len] == ' ')) {
                        return ADM_DUR_CLASS_TERM;
                    }
                }
            } else {
                char buf[2048];
                memcpy(buf, line, llen);
                buf[llen] = '\0';
                /* Fields: 1:id 2:parent 3:major:minor 4:root 5:mount 6:mount_opts ... "-" fstype src super_opts */
                char *save = NULL;
                char *f1 = strtok_r(buf, " ", &save);
                char *f2 = strtok_r(NULL, " ", &save);
                char *f3 = strtok_r(NULL, " ", &save);
                char *f4 = strtok_r(NULL, " ", &save);
                char *f5 = strtok_r(NULL, " ", &save);
                char *f6 = strtok_r(NULL, " ", &save);
                (void)f1;
                (void)f2;
                (void)f4;
                (void)f5;
                if (f3 != NULL && strcmp(f3, want_dev) == 0) {
                    if (f6 == NULL) {
                        return ADM_DUR_CLASS_TERM;
                    }
                    char *tok = strtok_r(NULL, " ", &save);
                    while (tok != NULL && strcmp(tok, "-") != 0) {
                        tok = strtok_r(NULL, " ", &save);
                    }
                    char *fstype = (tok != NULL) ? strtok_r(NULL, " ", &save) : NULL;
                    char *src = (fstype != NULL) ? strtok_r(NULL, " ", &save) : NULL;
                    char *sopts = (src != NULL) ? strtok_r(NULL, " ", &save) : NULL;
                    (void)src;
                    if (fstype == NULL || sopts == NULL) {
                        return ADM_DUR_CLASS_TERM;
                    }
                    bool nobar = csv_has_token(f6, "nobarrier") || csv_has_token(f6, "barrier=0") ||
                                 csv_has_token(sopts, "nobarrier") || csv_has_token(sopts, "barrier=0");
                    bool line_power = false;
                    if (strcmp(fstype, "ext4") == 0) {
                        line_power = !nobar;
                    } else if (strcmp(fstype, "f2fs") == 0) {
                        bool ckpt_off = csv_has_token_or_colon_arg(f6, "checkpoint=disable") ||
                                        csv_has_token_or_colon_arg(sopts, "checkpoint=disable");
                        bool fsync_ok = csv_has_token(f6, "fsync_mode=posix") ||
                                        csv_has_token(f6, "fsync_mode=strict") ||
                                        csv_has_token(sopts, "fsync_mode=posix") ||
                                        csv_has_token(sopts, "fsync_mode=strict");
                        line_power = (!nobar && !ckpt_off && fsync_ok);
                    }
                    if (!line_power) {
                        return ADM_DUR_CLASS_TERM;
                    }
                    found = true;
                }
            }
        }
        line = nl + 1;
    }
    return found ? ADM_DUR_CLASS_POWER : ADM_DUR_CLASS_TERM;
}

static bool find_nearest_existing_dir(const char *path, char *out, size_t out_cap) {
    size_t n = strlen(path);
    if (n == 0u || n >= out_cap) {
        return false;
    }
    memcpy(out, path, n + 1u);
    while (true) {
        struct stat st;
        if (stat(out, &st) == 0 && S_ISDIR(st.st_mode)) {
            return true;
        }
        char *slash = strrchr(out, '/');
        if (slash == NULL) {
            return false;
        }
        if (slash == out) {
            out[1] = '\0';
            return stat(out, &st) == 0 && S_ISDIR(st.st_mode);
        }
        *slash = '\0';
    }
}

uint8_t adm_store_detect_class(AdmStore *store) {
    if (store == NULL) {
        return ADM_DUR_CLASS_TERM;
    }
    store->faults.class_probe_count++;
    if (store->faults.override_class >= 0) {
        return (uint8_t)store->faults.override_class;
    }
#if defined(__APPLE__)
    return ADM_DUR_CLASS_TERM;
#elif defined(__linux__)
    char probe_dir[1024];
    if (!find_nearest_existing_dir(store->root_path, probe_dir, sizeof(probe_dir))) {
        return ADM_DUR_CLASS_TERM;
    }
    struct stat st;
    if (stat(probe_dir, &st) != 0) {
        return ADM_DUR_CLASS_TERM;
    }
    const char *mi_path = (store->faults.override_mountinfo != NULL) ? store->faults.override_mountinfo
                                                                     : "/proc/self/mountinfo";
    int fd = open(mi_path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        return ADM_DUR_CLASS_TERM;
    }
    const size_t cap = 65536u;
    char *buf = (char *)malloc(cap + 1u);
    if (buf == NULL) {
        close(fd);
        return ADM_DUR_CLASS_TERM;
    }
    size_t total = 0u;
    while (total < cap) {
        ssize_t n = read(fd, buf + total, cap - total);
        if (n < 0) {
            if (errno == EINTR) {
                continue;
            }
            free(buf);
            close(fd);
            return ADM_DUR_CLASS_TERM;
        }
        if (n == 0) {
            break;
        }
        total += (size_t)n;
    }
    close(fd);
    if (total >= cap) {
        free(buf);
        return ADM_DUR_CLASS_TERM;
    }
    buf[total] = '\0';
    uint8_t cls = adm_store_parse_mountinfo_class(buf, (unsigned long)major(st.st_dev),
                                                  (unsigned long)minor(st.st_dev));
    free(buf);
    return cls;
#else
    return ADM_DUR_CLASS_TERM;
#endif
}

uint64_t adm_store_free_space(AdmStore *store) {
    if (store == NULL) {
        return 0u;
    }
    if (store->faults.override_free_space >= 0) {
        return (uint64_t)store->faults.override_free_space;
    }
    char probe_dir[1024];
    if (!find_nearest_existing_dir(store->root_path, probe_dir, sizeof(probe_dir))) {
        return 0u;
    }
    int fd = open(probe_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (fd < 0) {
        return 0u;
    }
    struct statvfs vfs;
    int rc = fstatvfs(fd, &vfs);
    close(fd);
    if (rc != 0 || vfs.f_frsize == 0u) {
        return 0u;
    }
    uint64_t avail = (uint64_t)vfs.f_bavail;
    uint64_t frsize = (uint64_t)vfs.f_frsize;
    if (avail > ADM_U60_MAX / frsize) {
        return ADM_U60_MAX;
    }
    return avail * frsize;
}

uint64_t adm_store_handle_free_space(const AdmStoreHandle *h) {
    if (h == NULL || h->store == NULL) {
        return 0u;
    }
    if (h->store->faults.override_free_space >= 0) {
        return (uint64_t)h->store->faults.override_free_space;
    }
    int pfd = (h->ed_fd >= 0) ? h->ed_fd : h->root_fd;
    if (pfd < 0) {
        return adm_store_free_space(h->store);
    }
    struct statvfs vfs;
    if (fstatvfs(pfd, &vfs) != 0 || vfs.f_frsize == 0u) {
        return adm_store_free_space(h->store);
    }
    uint64_t avail = (uint64_t)vfs.f_bavail;
    uint64_t frsize = (uint64_t)vfs.f_frsize;
    if (avail > ADM_U60_MAX / frsize) {
        return ADM_U60_MAX;
    }
    return avail * frsize;
}

/* --------------------------------------------------------------------------
 * Quarantine & in-process lock registries (sections 6.3, 6.4)
 * -------------------------------------------------------------------------- */

static void mark_quar(AdmQuarEntry *tab, bool *overflow, const char *enc_name, const char *ed_id) {
    if (*overflow) {
        return;
    }
    for (size_t i = 0; i < ADM_QUAR_CAP; i++) {
        if (tab[i].used && strcmp(tab[i].enc_name, enc_name) == 0 && strcmp(tab[i].ed_id, ed_id) == 0) {
            return;
        }
    }
    for (size_t i = 0; i < ADM_QUAR_CAP; i++) {
        if (!tab[i].used) {
            tab[i].used = true;
            strncpy(tab[i].enc_name, enc_name, ADM_MAX_ENC_NAME_BYTES);
            tab[i].enc_name[ADM_MAX_ENC_NAME_BYTES] = '\0';
            strncpy(tab[i].ed_id, ed_id, ADM_EDITION_ID_BYTES);
            tab[i].ed_id[ADM_EDITION_ID_BYTES] = '\0';
            return;
        }
    }
    *overflow = true;
}

static bool is_quar(const AdmQuarEntry *tab, bool overflow, const char *enc_name, const char *ed_id) {
    if (overflow) {
        return true;
    }
    for (size_t i = 0; i < ADM_QUAR_CAP; i++) {
        if (tab[i].used && strcmp(tab[i].enc_name, enc_name) == 0 && strcmp(tab[i].ed_id, ed_id) == 0) {
            return true;
        }
    }
    return false;
}

static void mark_quar_locked(AdmStore *store, AdmQuarEntry *tab, bool *overflow,
                             const char *enc_name, const char *ed_id) {
    if (store == NULL || enc_name == NULL || ed_id == NULL) return;
    pthread_mutex_lock(&store->mu);
    mark_quar(tab, overflow, enc_name, ed_id);
    pthread_mutex_unlock(&store->mu);
}

static bool is_quar_locked(AdmStore *store, const AdmQuarEntry *tab, const bool *overflow,
                           const char *enc_name, const char *ed_id) {
    if (store == NULL || enc_name == NULL || ed_id == NULL) return true;
    pthread_mutex_lock(&store->mu);
    bool r = is_quar(tab, *overflow, enc_name, ed_id);
    pthread_mutex_unlock(&store->mu);
    return r;
}

void adm_store_mark_data_quarantine(AdmStore *s, const char *n, const char *e) {
    mark_quar_locked(s, s ? s->data_quar : NULL, s ? &s->data_quar_overflow : NULL, n, e);
}
bool adm_store_is_data_quarantined(AdmStore *s, const char *n, const char *e) {
    return is_quar_locked(s, s ? s->data_quar : NULL, s ? &s->data_quar_overflow : NULL, n, e);
}
void adm_store_mark_intent_quarantine(AdmStore *s, const char *n, const char *e) {
    mark_quar_locked(s, s ? s->intent_quar : NULL, s ? &s->intent_quar_overflow : NULL, n, e);
}
bool adm_store_is_intent_quarantined(AdmStore *s, const char *n, const char *e) {
    return is_quar_locked(s, s ? s->intent_quar : NULL, s ? &s->intent_quar_overflow : NULL, n, e);
}
void adm_store_mark_unmap_quarantine(AdmStore *s, const char *n, const char *e) {
    mark_quar_locked(s, s ? s->unmap_quar : NULL, s ? &s->unmap_quar_overflow : NULL, n, e);
}
bool adm_store_is_unmap_quarantined(AdmStore *s, const char *n, const char *e) {
    return is_quar_locked(s, s ? s->unmap_quar : NULL, s ? &s->unmap_quar_overflow : NULL, n, e);
}

static AdmStatus inproc_lock_acquire(AdmStore *store, const char *enc_name) {
    pthread_mutex_lock(&store->mu);
    for (size_t i = 0; i < ADM_MAX_INPROC_LOCKS; i++) {
        if (store->locks[i].used && strcmp(store->locks[i].enc_name, enc_name) == 0) {
            pthread_mutex_unlock(&store->mu);
            return ADM_ERR_LOCKED;
        }
    }
    for (size_t i = 0; i < ADM_MAX_INPROC_LOCKS; i++) {
        if (!store->locks[i].used) {
            store->locks[i].used = true;
            strncpy(store->locks[i].enc_name, enc_name, ADM_MAX_ENC_NAME_BYTES);
            store->locks[i].enc_name[ADM_MAX_ENC_NAME_BYTES] = '\0';
            pthread_mutex_unlock(&store->mu);
            return ADM_OK;
        }
    }
    pthread_mutex_unlock(&store->mu);
    return ADM_ERR_CAPACITY_EXCEEDED;
}

static void inproc_lock_release(AdmStore *store, const char *enc_name) {
    pthread_mutex_lock(&store->mu);
    for (size_t i = 0; i < ADM_MAX_INPROC_LOCKS; i++) {
        if (store->locks[i].used && strcmp(store->locks[i].enc_name, enc_name) == 0) {
            store->locks[i].used = false;
            store->locks[i].enc_name[0] = '\0';
            break;
        }
    }
    pthread_mutex_unlock(&store->mu);
}

static AdmStatus flock_dir_nb(int dirfd) {
    int rc;
    do {
        rc = flock(dirfd, LOCK_EX | LOCK_NB);
    } while (rc < 0 && errno == EINTR);
    if (rc < 0) {
        if (errno == EWOULDBLOCK || errno == EAGAIN) {
            return ADM_ERR_LOCKED;
        }
        if (errno == EOPNOTSUPP || errno == ENOLCK || errno == EINVAL) {
            return ADM_ERR_UNSUPPORTED_PLATFORM;
        }
        return ADM_ERR_PERSIST_FAILED;
    }
    return ADM_OK;
}

/* --------------------------------------------------------------------------
 * Record I/O and quarantine persistence (sections 3.2, 6.4)
 * -------------------------------------------------------------------------- */

typedef enum ReadState {
    READ_ABSENT = 0,
    READ_OK = 1,
    READ_UNREADABLE = 2
} ReadState;

static ReadState read_file_bounded(AdmStore *store, int dirfd, const char *name, uint8_t *buf, size_t max_len,
                                   size_t *out_len) {
    if (out_len != NULL) {
        *out_len = 0u;
    }
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_REC_READ, name, &ferr)) {
        return READ_UNREADABLE;
    }
    int fd = openat(dirfd, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0) {
        if (errno == ENOENT) {
            return READ_ABSENT;
        }
        return READ_UNREADABLE;
    }
    /* Fast read for small regular marker records (.created/.stable/.destroying):
     * pread_all loops until true EOF (n == 0) or max_len, rejecting dirs (EISDIR) and FIFOs (ESPIPE). */
    if (max_len >= 64u && max_len <= 512u && (store == NULL || store->faults.fail_op == ADM_FAULT_NONE)) {
        size_t fg = 0u;
        int fe = 0;
        if (pread_all(fd, buf, max_len, 0u, &fg, &fe) < 0) {
            close(fd);
            return READ_UNREADABLE;
        }
        if (fg > 0u && fg < max_len) {
            close(fd);
            if (out_len != NULL) *out_len = fg;
            return READ_OK;
        }
    }
    struct stat st;
    if (fstat(fd, &st) < 0 || !S_ISREG(st.st_mode)) {
        close(fd);
        return READ_UNREADABLE;
    }
    if ((uint64_t)st.st_size > (uint64_t)max_len) {
        close(fd);
        if (out_len != NULL) {
            *out_len = max_len + 1u;
        }
        return READ_OK;
    }
    size_t want = (size_t)st.st_size;
    size_t got = 0u;
    int rerr = 0;
    if (want < max_len) {
        /* Read up to want + 1 via pread_all (handles short reads) to prove EOF and detect concurrent growth. */
        size_t probe = want + 1u;
        if (pread_all(fd, buf, probe, 0u, &got, &rerr) < 0) {
            close(fd);
            return READ_UNREADABLE;
        }
        if (got <= want) {
            /* EOF reached at got <= want */
        } else {
            /* File grew after fstat; read remainder up to max_len + 1 to preserve exact oversized detection. */
            size_t more = 0u;
            if (got < max_len && pread_all(fd, buf + got, max_len - got, (uint64_t)got, &more, &rerr) < 0) {
                close(fd);
                return READ_UNREADABLE;
            }
            got += more;
            if (got == max_len) {
                uint8_t extra = 0u;
                ssize_t ex = -1;
                do {
                    ex = pread(fd, &extra, 1u, (off_t)max_len);
                } while (ex < 0 && errno == EINTR);
                if (ex < 0) {
                    close(fd);
                    return READ_UNREADABLE;
                }
                if (ex > 0) got = max_len + 1u;
            }
        }
    } else {
        if (want > 0u && pread_all(fd, buf, max_len, 0u, &got, &rerr) < 0) {
            close(fd);
            return READ_UNREADABLE;
        }
        if (got == max_len) {
            uint8_t extra = 0u;
            ssize_t ex = -1;
            do {
                ex = pread(fd, &extra, 1u, (off_t)max_len);
            } while (ex < 0 && errno == EINTR);
            if (ex < 0) {
                close(fd);
                return READ_UNREADABLE;
            }
            if (ex > 0) got = max_len + 1u;
        }
    }
    close(fd);
    if (out_len != NULL) {
        *out_len = got;
    }
    return READ_OK;
}

static AdmStatus write_new_file(AdmStore *store, int dirfd, const char *name, const uint8_t *data, size_t len,
                                bool do_flush, bool *out_flush_failed) {
    if (out_flush_failed != NULL) {
        *out_flush_failed = false;
    }
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_CREATE, name, &ferr)) {
        return errno_to_write_status(ferr);
    }
    int fd = openat(dirfd, name, O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (fd < 0) {
        return errno_to_write_status(errno);
    }
    int werr = 0;
    if (len > 0u && pwrite_all(store, fd, name, data, len, 0u, &werr) < 0) {
        close(fd);
        return errno_to_write_status(werr);
    }
    if (do_flush) {
        int flerr = 0;
        if (flush_file_fd(store, fd, name, &flerr) < 0) {
            close(fd);
            if (out_flush_failed != NULL) {
                *out_flush_failed = true;
            }
            return ADM_ERR_PERSIST_FAILED;
        }
    }
    close(fd);
    return ADM_OK;
}

/* Persist .write-failed (ADMF) and mark in-memory data-quarantine registry (section 6.4). */
static void record_data_quarantine(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id) {
    adm_store_mark_data_quarantine(store, enc_name, ed_id);
    if (ed_fd < 0) {
        return;
    }
    bool cur_known = false;
    char cur_boot[ADM_MAX_BOOT_BYTES + 1];
    get_effective_boot(store, &cur_known, cur_boot, sizeof(cur_boot));

    /* If .write-failed is already valid for the current boot, keep it untouched. */
    uint8_t existing[512];
    size_t elen = 0;
    if (read_file_bounded(store, ed_fd, ".write-failed", existing, sizeof(existing), &elen) == READ_OK &&
        elen <= sizeof(existing)) {
        AdmWriteFailedRec wf;
        if (adm_admf_decode(existing, elen, ed_id, enc_name, &wf) == ADM_OK) {
            if ((!cur_known && !wf.boot_known) ||
                (cur_known && wf.boot_known && strcmp(wf.boot_id, cur_boot) == 0)) {
                return;
            }
        }
    }
    (void)safe_unlinkat(store, ed_fd, ".write-failed", false, NULL);
    AdmWriteFailedRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.boot_known = cur_known;
    if (cur_known) {
        strcpy(rec.boot_id, cur_boot);
    }
    strcpy(rec.ed_id, ed_id);
    strcpy(rec.enc_name, enc_name);
    uint8_t buf[512];
    size_t blen = 0;
    if (adm_admf_encode(&rec, buf, sizeof(buf), &blen) != ADM_OK) {
        return;
    }
    int fd = openat(ed_fd, ".write-failed", O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (fd >= 0) {
        (void)pwrite_all(NULL, fd, ".write-failed", buf, blen, 0u, NULL);
        (void)flush_file_fd(NULL, fd, ".write-failed", NULL);
        close(fd);
        (void)flush_dir_fd(NULL, ed_fd, ".write-failed", NULL);
    }
}

/* Persist atomic zero-byte .intent-failed-<boot_id> and mark intent-quarantine registry (section 6.4). */
static void record_intent_quarantine(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id) {
    adm_store_mark_intent_quarantine(store, enc_name, ed_id);
    if (ed_fd < 0) {
        return;
    }
    bool cur_known = false;
    char cur_boot[ADM_MAX_BOOT_BYTES + 1];
    get_effective_boot(store, &cur_known, cur_boot, sizeof(cur_boot));
    char fname[ADM_MAX_BOOT_BYTES + 32];
    if (adm_intent_failed_filename(cur_known, cur_boot, fname, sizeof(fname)) != ADM_OK) {
        return;
    }
    int fd = openat(ed_fd, fname, O_CREAT | O_WRONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600);
    if (fd >= 0) {
        close(fd);
        (void)flush_dir_fd(NULL, ed_fd, fname, NULL);
    }
}

/* Check .write-failed on disk for open quarantine (returns true if quarantined, sets diff_boot if stale). */
static bool check_disk_write_failed(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id,
                                    bool *out_diff_boot) {
    if (out_diff_boot != NULL) {
        *out_diff_boot = false;
    }
    struct stat st;
    if (fstatat(ed_fd, ".write-failed", &st, AT_SYMLINK_NOFOLLOW) < 0) {
        if (errno == ENOENT) {
            return false;
        }
        return true; /* Unreadable lookup -> conservative quarantine. */
    }
    if (!S_ISREG(st.st_mode)) {
        return true;
    }
    uint8_t buf[512];
    size_t blen = 0;
    ReadState rs = read_file_bounded(store, ed_fd, ".write-failed", buf, sizeof(buf), &blen);
    if (rs != READ_OK || blen > sizeof(buf)) {
        return true;
    }
    AdmWriteFailedRec wf;
    if (adm_admf_decode(buf, blen, ed_id, enc_name, &wf) != ADM_OK) {
        return true;
    }
    bool cur_known = false;
    char cur_boot[ADM_MAX_BOOT_BYTES + 1];
    get_effective_boot(store, &cur_known, cur_boot, sizeof(cur_boot));
    if (wf.boot_known && cur_known && strcmp(wf.boot_id, cur_boot) != 0) {
        if (out_diff_boot != NULL) {
            *out_diff_boot = true;
        }
        return false;
    }
    return true;
}

/* Check active native intent-flush quarantine on an inherited .destroying edition (section 5 check 2). */
static bool check_active_intent_quarantine(AdmStore *store, int ed_fd, const char *enc_name, const char *ed_id) {
    if (adm_store_is_intent_quarantined(store, enc_name, ed_id)) {
        return true;
    }
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_READDIR, ed_id, &ferr)) {
        return true;
    }
    int dupfd = dup(ed_fd);
    if (dupfd < 0) {
        return true;
    }
    DIR *dir = fdopendir(dupfd);
    if (dir == NULL) {
        close(dupfd);
        return true;
    }
    rewinddir(dir);
    bool cur_known = false;
    char cur_boot[ADM_MAX_BOOT_BYTES + 1];
    get_effective_boot(store, &cur_known, cur_boot, sizeof(cur_boot));

    bool active = false;
    struct dirent *de;
    while ((de = readdir(dir)) != NULL) {
        if (strncmp(de->d_name, ".intent-failed-", 15) == 0) {
            if (adm_intent_failed_active(de->d_name, cur_known, cur_boot)) {
                active = true;
                break;
            }
        }
    }
    closedir(dir);
    return active;
}

/* --------------------------------------------------------------------------
 * Section 3.2 6-state edition classifier + evidence-of-use check
 * -------------------------------------------------------------------------- */

static void inspect_slot(AdmStore *store, int ed_fd, const char *fname, bool *out_valid,
                         bool *out_unreadable, AdmSlotHeader *out_hdr,
                         uint8_t **out_buf, size_t *out_len) {
    *out_valid = false;
    *out_unreadable = false;
    if (out_buf != NULL) *out_buf = NULL;
    if (out_len != NULL) *out_len = 0u;
    uint8_t *slot = (uint8_t *)malloc(ADM_SLOT_FRAME_HEAD + ADM_ADMN_SLOT_BYTES + ADM_SLOT_FRAME_TAIL);
    if (slot == NULL) {
        *out_unreadable = true;
        return;
    }
    uint8_t *payload = slot + ADM_SLOT_FRAME_HEAD;
    size_t got = 0;
    ReadState rs = read_file_bounded(store, ed_fd, fname, payload, ADM_ADMN_SLOT_BYTES, &got);
    if (rs == READ_UNREADABLE) {
        *out_unreadable = true;
    } else if (rs == READ_OK) {
        if (got == ADM_ADMN_SLOT_BYTES && adm_admn_slot_header(payload, got, out_hdr) == ADM_OK) {
            *out_valid = true;
        }
        if (out_buf != NULL && out_len != NULL && got <= ADM_ADMN_SLOT_BYTES) {
            *out_buf = slot;
            *out_len = got;
            return;
        }
    }
    free(slot);
}

/* Single-getdents64 edition scan & parallel lazy-v2 prefetch side-channel (kept off AdmEdClass stack array). */
typedef struct AdmEdScanCache {
    bool scan_ok;
    bool saw_destroying;
    bool saw_created;
    bool saw_stable;
    bool saw_m0;
    bool saw_m1;
    bool saw_log1;
    bool saw_wf;
    bool saw_vec_staging;
    bool eng_complete;
    size_t eng_cnt;
    char eng_files[32][64];
    char premmap_name[64];
    void *premmap_base;
    size_t premmap_len;
    bool premmap_adaptive_random;
    int pre_m0_fd;
    int pre_m1_fd;
} AdmEdScanCache;

static void ed_scan_cleanup(AdmEdScanCache *sc) {
    if (sc == NULL) return;
    if (sc->pre_m0_fd >= 0) { close(sc->pre_m0_fd); sc->pre_m0_fd = -1; }
    if (sc->pre_m1_fd >= 0) { close(sc->pre_m1_fd); sc->pre_m1_fd = -1; }
    if (sc->premmap_base != NULL) { (void)munmap(sc->premmap_base, sc->premmap_len); sc->premmap_base = NULL; sc->premmap_len = 0u; }
}

#if defined(__linux__) && defined(SYS_getdents64)
/* Parse checkpoint id from a canonical row-segment filename "seg-<digits>-0.adms"; returns 0 if non-matching. */
static uint64_t parse_row_seg_ckpt_id_name(const char *s) {
    if (s == NULL || strncmp(s, "seg-", 4u) != 0) return 0u;
    const char *p = s + 4u;
    if (*p < '1' || *p > '9') return 0u;
    uint64_t v = 0u;
    while (*p >= '0' && *p <= '9') {
        if (v > (ADM_U60_MAX / 10u)) return 0u;
        v = v * 10u + (uint64_t)(*p - '0');
        p++;
    }
    return (strcmp(p, "-0.adms") == 0) ? v : 0u;
}
#endif

/* Open one manifest slot for open classification (O_RDWR when writable open requested, falling back to O_RDONLY). */
static int open_manifest_pref_fd(int ed_fd, const char *name, bool want_rw, bool *out_rw,
                                 struct stat *out_st, bool *out_st_ok, int *out_err) {
    int ro_fl = O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK;
    int fd = -1;
    if (want_rw) {
        fd = openat(ed_fd, name, O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
        if (fd >= 0) *out_rw = true;
        else if (errno == EACCES || errno == EROFS) fd = openat(ed_fd, name, ro_fl);
    } else {
        fd = openat(ed_fd, name, ro_fl);
    }
    *out_err = (fd < 0) ? errno : 0;
    if (fd >= 0 && fstat(fd, out_st) == 0) *out_st_ok = true;
    return fd;
}

#if defined(POSIX_FADV_WILLNEED)
static void fadvise_manifest_pair(int fd0, int fd1, bool m1_newer) {
    if (fd0 >= 0) (void)posix_fadvise(fd0, 0, (off_t)(m1_newer ? 4096u : ADM_ADMN_SLOT_BYTES), POSIX_FADV_WILLNEED);
    if (fd1 >= 0) (void)posix_fadvise(fd1, 0, (off_t)((!m1_newer && fd0 >= 0) ? 4096u : ADM_ADMN_SLOT_BYTES), POSIX_FADV_WILLNEED);
}
#endif

static AdmStatus classify_edition_internal(AdmStore *store, int name_fd, const char *enc_name,
                                           const char *ed_dir, AdmEdClass *out,
                                           uint8_t **out_s0, size_t *out_n0,
                                           uint8_t **out_s1, size_t *out_n1,
                                           int *out_ed_fd, bool hint_lazy_v2,
                                           bool want_rw_man, AdmEdScanCache *out_scan) {
    if (out_s0 != NULL) *out_s0 = NULL;
    if (out_n0 != NULL) *out_n0 = 0u;
    if (out_s1 != NULL) *out_s1 = NULL;
    if (out_n1 != NULL) *out_n1 = 0u;
    if (out_ed_fd != NULL) *out_ed_fd = -1;
    if (out_scan != NULL) {
        memset(out_scan, 0, sizeof(*out_scan));
        out_scan->pre_m0_fd = -1;
        out_scan->pre_m1_fd = -1;
    }
    if (store == NULL || name_fd < 0 || enc_name == NULL || ed_dir == NULL || out == NULL ||
        !adm_edition_dir_valid(ed_dir)) {
        return ADM_ERR_BAD_ARG;
    }
    memset(out, 0, sizeof(*out));
    memcpy(out->ed_id, ed_dir + 3, ADM_EDITION_ID_BYTES + 1u);

    int ed_fd = openat(name_fd, ed_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (ed_fd < 0) {
        if (errno == ENOTDIR || errno == ELOOP) {
            return ADM_ERR_CORRUPT;
        }
        if (errno == ENOENT) {
            return ADM_ERR_PERSIST_FAILED;
        }
        out->state = ADM_ED_UNREADABLE_META;
        return ADM_OK;
    }
    {
        struct stat ed_st;
        if (fstat(ed_fd, &ed_st) == 0) {
            out->ed_stat_valid = true;
            out->ed_dev = (uint64_t)ed_st.st_dev;
            out->ed_ino = (uint64_t)ed_st.st_ino;
        }
    }

    /* Fast single-getdents64 directory scan on Linux when no fault hooks are armed:
     * discovers exact presence of metadata markers, caches engine filenames for OP-INSPECT, and identifies
     * the candidate latest row segment so manifest.0/manifest.1 and lazy-v2 head+tail prefetch in parallel! */
    char best_row_seg[64];
    best_row_seg[0] = '\0';
    bool scan_ok = false;
    bool saw_destroying = true, saw_created = true, saw_stable = true;
    bool saw_m0 = true, saw_m1 = true, saw_log1 = true;
#if defined(__linux__) && defined(SYS_getdents64)
    uint64_t best_row_cid = 0u;
    if (out_scan != NULL && store->faults.fail_op == ADM_FAULT_NONE) {
        uint8_t dbuf[4096];
        bool ok = true;
        bool eng_full = false;
        saw_destroying = false;
        saw_created = false;
        saw_stable = false;
        saw_m0 = false;
        saw_m1 = false;
        saw_log1 = false;
        for (;;) {
            long nread = syscall(SYS_getdents64, ed_fd, dbuf, (size_t)sizeof(dbuf));
            if (nread < 0) {
                if (errno == EINTR) continue;
                ok = false;
                break;
            }
            if (nread == 0) break;
            size_t pos = 0u;
            while (pos + 19u <= (size_t)nread) {
                uint16_t reclen = 0u;
                memcpy(&reclen, dbuf + pos + 16u, sizeof(reclen));
                if (reclen <= 19u || pos + (size_t)reclen > (size_t)nread) {
                    ok = false;
                    break;
                }
                const char *dn = (const char *)(dbuf + pos + 19u);
                if (memchr(dn, '\0', (size_t)reclen - 19u) == NULL) {
                    ok = false;
                    break;
                }
                if (dn[0] == '.') {
                    if (strcmp(dn, ".destroying") == 0) saw_destroying = true;
                    else if (strcmp(dn, ".created") == 0) saw_created = true;
                    else if (strcmp(dn, ".stable") == 0) saw_stable = true;
                    else if (strcmp(dn, ".write-failed") == 0) out_scan->saw_wf = true;
                } else if (strcmp(dn, "vec_staging") == 0) {
                    out_scan->saw_vec_staging = true;
                } else if (adm_engine_file_name_valid(dn)) {
                    if (strcmp(dn, "manifest.0") == 0) saw_m0 = true;
                    else if (strcmp(dn, "manifest.1") == 0) saw_m1 = true;
                    else if (strcmp(dn, "log-1.adml") == 0) saw_log1 = true;
                    else if (hint_lazy_v2 && dn[0] == 's') {
                        uint64_t cid = parse_row_seg_ckpt_id_name(dn);
                        if (cid > best_row_cid && strlen(dn) < sizeof(best_row_seg)) {
                            best_row_cid = cid;
                            strcpy(best_row_seg, dn);
                        }
                    }
                    if (!eng_full) {
                        size_t dlen = strlen(dn);
                        if (out_scan->eng_cnt < 32u && dlen < 64u) {
                            memcpy(out_scan->eng_files[out_scan->eng_cnt], dn, dlen + 1u);
                            out_scan->eng_cnt++;
                        } else {
                            eng_full = true;
                        }
                    }
                }
                pos += (size_t)reclen;
            }
            if (!ok) break;
        }
        if (ok) {
            scan_ok = true;
            out_scan->scan_ok = true;
            out_scan->saw_destroying = saw_destroying;
            out_scan->saw_created = saw_created;
            out_scan->saw_stable = saw_stable;
            out_scan->saw_m0 = saw_m0;
            out_scan->saw_m1 = saw_m1;
            out_scan->saw_log1 = saw_log1;
            out_scan->eng_complete = !eng_full;
        } else {
            saw_destroying = saw_created = saw_stable = saw_m0 = saw_m1 = saw_log1 = true;
            best_row_seg[0] = '\0';
        }
    }
#endif

    uint8_t rbuf[512];
    size_t rlen = 0;

    /* 1. Inspect .destroying first (valid .destroying takes precedence over everything). */
    if (!scan_ok || saw_destroying) {
        ReadState rsd = read_file_bounded(store, ed_fd, ".destroying", rbuf, sizeof(rbuf), &rlen);
        if (rsd == READ_UNREADABLE) {
            out->destroying_unreadable = true;
        } else if (rsd == READ_OK && rlen <= sizeof(rbuf)) {
            if (adm_admd_decode(rbuf, rlen, out->ed_id, enc_name, &out->destroy_rec) == ADM_OK) {
                out->has_destroying = true;
                out->state = ADM_ED_DESTROYING;
                close(ed_fd);
                return ADM_OK;
            }
        }
    }

    /* 1b. Parallel async NVMe prefetch burst: open manifest.0/manifest.1 (in O_RDWR when writable open requested
     * so open_edition reuses them with 0 redundant openat/fstat!) and candidate lazy-v2 row segment BEFORE blocking
     * on .created/.stable reads so all cold disk reads overlap at NVMe queue depth >= 3! */
    int fd0 = -1, fd1 = -1;
    int e0 = ENOENT, e1 = ENOENT;
    bool fd0_rw = false, fd1_rw = false;
    struct stat st0, st1;
    bool st0_ok = false, st1_ok = false;
    bool m1_newer = false;
    bool preopened_man = false;
#if defined(POSIX_FADV_WILLNEED)
    int idx_sfd = -1;
    size_t idx_sfd_sz = 0u;
#endif
    if (out_s0 != NULL && out_s1 != NULL && !out->destroying_unreadable &&
        store->faults.fail_op == ADM_FAULT_NONE && (!scan_ok || (saw_created && saw_stable))) {
        preopened_man = true;
        if (!scan_ok || saw_m0) fd0 = open_manifest_pref_fd(ed_fd, "manifest.0", want_rw_man, &fd0_rw, &st0, &st0_ok, &e0);
        if (!scan_ok || saw_m1) fd1 = open_manifest_pref_fd(ed_fd, "manifest.1", want_rw_man, &fd1_rw, &st1, &st1_ok, &e1);
        /* Predict winning manifest slot from mtime: prefetch 64 KiB on likely winner, only 4 KiB on loser. */
#if defined(__APPLE__)
        m1_newer = (st0_ok && st1_ok) &&
            ((st1.st_mtimespec.tv_sec > st0.st_mtimespec.tv_sec) ||
             (st1.st_mtimespec.tv_sec == st0.st_mtimespec.tv_sec && st1.st_mtimespec.tv_nsec > st0.st_mtimespec.tv_nsec));
#else
        m1_newer = (st0_ok && st1_ok) &&
            ((st1.st_mtim.tv_sec > st0.st_mtim.tv_sec) ||
             (st1.st_mtim.tv_sec == st0.st_mtim.tv_sec && st1.st_mtim.tv_nsec > st0.st_mtim.tv_nsec));
#endif
        bool seg_is_warm = false;
        if (hint_lazy_v2 && out_scan != NULL && best_row_seg[0] != '\0') {
            int sfd = openat(ed_fd, best_row_seg, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
            if (sfd >= 0) {
                struct stat sst;
                if (fstat(sfd, &sst) == 0 && S_ISREG(sst.st_mode) &&
                    sst.st_size >= (off_t)ADM_ADMS_V2_MIN_BYTES &&
                    (uint64_t)sst.st_size <= (uint64_t)ADM_ADMS_V2_MAX_FILE_BYTES) {
                    size_t ssz = (size_t)sst.st_size;
                    void *pm = mmap(NULL, ssz, PROT_READ, MAP_PRIVATE, sfd, 0);
                    if (pm != MAP_FAILED) {
#if defined(__APPLE__)
                        char p0 = 0;
#else
                        unsigned char p0 = 0;
#endif
                        if (mincore(pm, 4096u, &p0) == 0 && (((unsigned char)p0) & 1u) != 0u) seg_is_warm = true;
                        bool adapt_rand = false;
                        if (!seg_is_warm) {
#if defined(POSIX_FADV_WILLNEED)
                            fadvise_manifest_pair(fd0, fd1, m1_newer);
                            size_t head_len = (ssz < 65616u) ? ssz : 65616u;
                            (void)posix_fadvise(sfd, 0, (off_t)head_len, POSIX_FADV_WILLNEED);
                            size_t ft_max = (ssz > 4116u) ? 4116u : ssz;
                            size_t tail_off = (ssz - ft_max) & ~(size_t)4095u;
                            if (tail_off >= head_len) {
                                (void)posix_fadvise(sfd, (off_t)tail_off, (off_t)(ssz - tail_off), POSIX_FADV_WILLNEED);
                            }
                            if (ssz >= 262144u) { idx_sfd = sfd; idx_sfd_sz = ssz; sfd = -1; }
#endif
#if defined(MADV_RANDOM)
                            if (ssz >= 262144u) { (void)madvise(pm, ssz, MADV_RANDOM); adapt_rand = true; }
#endif
                        }
                        strcpy(out_scan->premmap_name, best_row_seg);
                        out_scan->premmap_base = pm;
                        out_scan->premmap_len = ssz;
                        out_scan->premmap_adaptive_random = adapt_rand;
                    }
                }
                if (sfd >= 0) close(sfd);
            }
        } else if (!seg_is_warm) {
#if defined(POSIX_FADV_WILLNEED)
            fadvise_manifest_pair(fd0, fd1, m1_newer);
#endif
        }
    }

    /* 2. Inspect .created and .stable (overlapped with background manifest + lazy-v2 NVMe prefetch!). */
    if (!scan_ok || saw_created) {
        ReadState rsc = read_file_bounded(store, ed_fd, ".created", rbuf, sizeof(rbuf), &rlen);
        if (rsc == READ_UNREADABLE) {
            out->created_unreadable = true;
        } else if (rsc == READ_OK && rlen <= sizeof(rbuf)) {
            if (adm_admk_decode(rbuf, rlen, out->ed_id, enc_name, &out->created_rec) == ADM_OK) {
                out->has_created = true;
            }
        }
    }
    if (!scan_ok || saw_stable) {
        ReadState rss = read_file_bounded(store, ed_fd, ".stable", rbuf, sizeof(rbuf), &rlen);
        if (rss == READ_UNREADABLE) {
            out->stable_unreadable = true;
        } else if (rss == READ_OK && rlen <= sizeof(rbuf)) {
            if (adm_admt_decode(rbuf, rlen, out->ed_id, enc_name, &out->stable_rec) == ADM_OK) {
                out->has_stable = true;
            }
        }
    }

    /* 3. Inspect manifest.0 and manifest.1: read likely-winner slot in 1 pread(64 KiB) directly into borrowed
     * slot_scratch and the other slot's 32 B header in 1 pread(32 B) (2 preads instead of 3, 0 extra malloc). */
    bool fast_slot_ok = false;
    if (preopened_man && out->has_created && out->has_stable) {
        bool s0_pres = (fd0 >= 0), s1_pres = (fd1 >= 0);
        bool io_anom = (!s0_pres && e0 != ENOENT) || (!s1_pres && e1 != ENOENT);
        if (!io_anom && s0_pres && (!st0_ok || !S_ISREG(st0.st_mode) || (uint64_t)st0.st_size != ADM_ADMN_SLOT_BYTES)) {
            io_anom = true;
        }
        if (!io_anom && s1_pres && (!st1_ok || !S_ISREG(st1.st_mode) || (uint64_t)st1.st_size != ADM_ADMN_SLOT_BYTES)) {
            io_anom = true;
        }
        if (!io_anom && (s0_pres || s1_pres)) {
            bool guess1 = s1_pres && (!s0_pres || m1_newer);
            int gfd = guess1 ? fd1 : fd0;
            int ofd = guess1 ? fd0 : fd1;
            bool opres = guess1 ? s0_pres : s1_pres;
            uint8_t *slot = adm_store_borrow_slot_buf(store);
            if (slot != NULL) {
                uint8_t *pay = slot + ADM_SLOT_FRAME_HEAD;
                size_t got_g = 0u;
                bool g_ok = (pread_all(gfd, pay, ADM_ADMN_SLOT_BYTES, 0u, &got_g, NULL) == 0 &&
                             got_g == ADM_ADMN_SLOT_BYTES && memcmp(pay, "ADMN", 4u) == 0 &&
                             adm_get_le32(pay + 4u) == 1u);
                uint16_t fg = g_ok ? adm_get_le16(pay + 18u) : 0u;
                if (g_ok && (fg & 1u) != 0u && (fg & 0x000Eu) != 0u) g_ok = false; /* sealed */
                uint64_t gg = g_ok ? adm_get_le64(pay + 8u) : 0u;

                uint8_t ho[32];
                bool o_ok = false;
                uint64_t go = 0u;
                if (g_ok && opres) {
                    size_t got_o = 0u;
                    if (pread_all(ofd, ho, 32u, 0u, &got_o, NULL) == 0 && got_o == 32u &&
                        memcmp(ho, "ADMN", 4u) == 0 && adm_get_le32(ho + 4u) == 1u) {
                        uint16_t fo = adm_get_le16(ho + 18u);
                        if ((fo & 1u) != 0u && (fo & 0x000Eu) != 0u) g_ok = false;
                        else { o_ok = true; go = adm_get_le64(ho + 8u); }
                    } else {
                        g_ok = false;
                    }
                }
                if (g_ok && opres && o_ok && gg == go) g_ok = false;
                if (g_ok) {
                    int win = guess1 ? 1 : 0;
                    if (opres && o_ok && go > gg) {
                        win = 1 - win;
                        memcpy(pay, ho, 32u);
                        size_t got2 = 0u;
                        if (pread_all(ofd, pay + 32u, ADM_ADMN_SLOT_BYTES - 32u, 32u, &got2, NULL) != 0 ||
                            got2 != ADM_ADMN_SLOT_BYTES - 32u) {
                            g_ok = false;
                        }
                    }
                    AdmSlotHeader whdr;
                    if (g_ok && adm_admn_slot_header(pay, ADM_ADMN_SLOT_BYTES, &whdr) == ADM_OK) {
                        if (win == 0) { out->slot0_valid = true; out->slot0_hdr = whdr; *out_s0 = slot; *out_n0 = ADM_ADMN_SLOT_BYTES; }
                        else { out->slot1_valid = true; out->slot1_hdr = whdr; *out_s1 = slot; *out_n1 = ADM_ADMN_SLOT_BYTES; }
                        fast_slot_ok = true;
                    }
                }
                if (!fast_slot_ok) adm_store_release_slot_buf(store, slot);
            }
        }
    }
    /* Hand off already-opened O_RDWR manifest FDs (with verified st_nlink == 1) for writable open reuse. */
    if (out_scan != NULL && want_rw_man && fast_slot_ok) {
        if (fd0 >= 0 && fd0_rw && st0_ok && S_ISREG(st0.st_mode) && st0.st_nlink == 1) {
            out_scan->pre_m0_fd = fd0;
            fd0 = -1;
        }
        if (fd1 >= 0 && fd1_rw && st1_ok && S_ISREG(st1.st_mode) && st1.st_nlink == 1) {
            out_scan->pre_m1_fd = fd1;
            fd1 = -1;
        }
    }
    if (fd0 >= 0) close(fd0);
    if (fd1 >= 0) close(fd1);
#if defined(POSIX_FADV_WILLNEED)
    if (idx_sfd >= 0) {
        /* Advisory binary-search root prefetch (128 KiB total = 2x 64 KiB blocks) right after manifest reads:
         * SIGBUS-proof pread of Page 0 ADRS dir (already landed from t=0 fadvise); prefetching ONLY the root PK
         * + root offsets blocks overlaps completely with OP-OPEN-SELECT..OP-OPEN-END while costing ~25 us! */
        uint8_t hbuf[512];
        size_t hgot = 0u;
        if (idx_sfd_sz >= 65616u &&
            pread_all(idx_sfd, hbuf, sizeof(hbuf), 80u, &hgot, NULL) == 0 && hgot >= 48u &&
            memcmp(hbuf, "ADRS", 4u) == 0 && adm_get_le32(hbuf + 4u) == 2u) {
            uint32_t nt = adm_get_le32(hbuf + 8u);
            uint32_t dir_off = adm_get_le32(hbuf + 12u);
            if (nt > 0u && dir_off >= 24u && dir_off + 24u <= hgot) {
                uint32_t lim = (nt > 4u) ? 4u : nt;
                for (uint32_t t = 0u; t < lim; t++) {
                    uint64_t eoff = (uint64_t)dir_off + (uint64_t)t * 24u;
                    if (eoff + 24u > hgot) break;
                    const uint8_t *e = hbuf + eoff;
                    uint32_t nrows = adm_get_le32(e + 8u);
                    uint32_t pk_off = adm_get_le32(e + 12u);
                    uint32_t offs_off = adm_get_le32(e + 16u);
                    if (nrows < 1024u) continue;
                    uint64_t mid = (uint64_t)(nrows / 2u);
                    uint64_t tgts[2] = {
                        (uint64_t)pk_off + mid * 8u,
                        (uint64_t)offs_off + mid * 4u
                    };
                    for (int k = 0; k < 2; k++) {
                        uint64_t bstart = 80u + (tgts[k] & ~(uint64_t)65535u);
                        if (bstart < 65616u || bstart >= idx_sfd_sz) continue;
                        size_t bend = (size_t)(bstart + 65536u);
                        if (bend > idx_sfd_sz) bend = idx_sfd_sz;
                        (void)posix_fadvise(idx_sfd, (off_t)bstart, (off_t)(bend - (size_t)bstart),
                                            POSIX_FADV_WILLNEED);
                    }
                }
            }
        }
        close(idx_sfd);
    }
#endif
    if (!fast_slot_ok) {
        inspect_slot(store, ed_fd, "manifest.0", &out->slot0_valid, &out->slot0_unreadable, &out->slot0_hdr, out_s0, out_n0);
        inspect_slot(store, ed_fd, "manifest.1", &out->slot1_valid, &out->slot1_unreadable, &out->slot1_hdr, out_s1, out_n1);
    }

    /* 4. Evidence-of-use check: slot1 valid, slot0 gen >= 2, log-1.adml > 36 B, or post-create engine file.
     * Note: skip fstatat("log-1.adml") only when single-getdents64 cleanly proved log-1.adml is absent. */
    bool ev_unreadable = false;
    if (out->slot1_valid || (out->slot0_valid && out->slot0_hdr.generation >= 2u)) {
        out->evidence_of_use = true;
    }
    bool need_ev_scan = (out_s0 == NULL) || !(out->has_created && out->has_stable) ||
                        store->faults.fail_op != ADM_FAULT_NONE;
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_STAT, "log-1.adml", &ferr)) {
        ev_unreadable = true;
    } else if (!scan_ok || saw_log1) {
        struct stat lst;
        if (fstatat(ed_fd, "log-1.adml", &lst, AT_SYMLINK_NOFOLLOW) == 0) {
            if (!S_ISREG(lst.st_mode)) {
                ev_unreadable = true;
            } else if ((uint64_t)lst.st_size > ADM_ADML_HEADER_BYTES &&
                       (need_ev_scan || (uint64_t)lst.st_size == ADM_ADME_LOG_HEADER_BYTES)) {
                bool sealed_hdr_only = false;
                if ((uint64_t)lst.st_size == ADM_ADME_LOG_HEADER_BYTES) {
                    uint8_t lhdr[ADM_ADME_LOG_HEADER_BYTES];
                    size_t hlen = 0u;
                    ReadState rs_lh = read_file_bounded(store, ed_fd, "log-1.adml", lhdr, sizeof(lhdr), &hlen);
                    if (rs_lh == READ_UNREADABLE) {
                        ev_unreadable = true;
                    } else if (rs_lh == READ_OK && hlen == sizeof(lhdr) &&
                               memcmp(lhdr, "ADME", 4u) == 0 && lhdr[4] == 1u &&
                               lhdr[5] == ADM_ADME_ROLE_LOG && lhdr[6] == 1u && lhdr[7] == 0u &&
                               adm_get_le32(lhdr + 96u) == adm_crc32c(lhdr, 96u)) {
                        sealed_hdr_only = true;
                    }
                }
                if (!sealed_hdr_only) {
                    out->evidence_of_use = true;
                }
            }
        } else if (errno != ENOENT) {
            ev_unreadable = true;
        }
    }

    if (fault_should_fail(store, ADM_FAULT_READDIR, ed_dir, &ferr)) {
        ev_unreadable = true;
    } else if (need_ev_scan) {
        int dupfd = dup(ed_fd);
        if (dupfd < 0) {
            ev_unreadable = true;
        } else {
            DIR *dir = fdopendir(dupfd);
            if (dir == NULL) {
                close(dupfd);
                ev_unreadable = true;
            } else {
                rewinddir(dir);
                struct dirent *de;
                while ((de = readdir(dir)) != NULL) {
                    if (adm_post_create_engine_file(de->d_name)) {
                        out->evidence_of_use = true;
                        break;
                    }
                }
                closedir(dir);
            }
        }
    }

    if (out_ed_fd != NULL) {
        *out_ed_fd = ed_fd;
    } else {
        close(ed_fd);
    }

    /* Apply strict section 3.2 priority order (M8: .created and .stable must agree). */
    if (out->destroying_unreadable || out->created_unreadable || out->stable_unreadable ||
        out->slot0_unreadable || out->slot1_unreadable || ev_unreadable) {
        out->state = ADM_ED_UNREADABLE_META;
    } else if (out->has_created && out->has_stable) {
        if (out->created_rec.mode == out->stable_rec.mode &&
            out->created_rec.cls == out->stable_rec.cls &&
            out->created_rec.heap_budget == out->stable_rec.heap_budget) {
            out->state = ADM_ED_STABLE;
        } else {
            out->state = ADM_ED_CORRUPT;
        }
    } else if (out->has_created && !out->has_stable && !out->evidence_of_use) {
        out->state = ADM_ED_UNSTABLE;
    } else if (out->has_created || out->has_stable || out->evidence_of_use) {
        out->state = ADM_ED_CORRUPT;
    } else {
        out->state = ADM_ED_GARBAGE;
    }
    return ADM_OK;
}

AdmStatus adm_store_classify_edition(AdmStore *store, int name_fd, const char *enc_name,
                                     const char *ed_dir, AdmEdClass *out) {
    return classify_edition_internal(store, name_fd, enc_name, ed_dir, out, NULL, NULL, NULL, NULL, NULL, false, false, NULL);
}

/* --------------------------------------------------------------------------
 * Section 5 barriers, finishing destruction, and garbage removal
 * -------------------------------------------------------------------------- */

static AdmStatus ancestry_flush(AdmStore *store, uint8_t cls) {
    if (cls == ADM_DUR_CLASS_NONE) {
        return ADM_OK;
    }
    pthread_mutex_lock(&store->mu);
    if (store->ancestry_flushed_class >= cls) {
        pthread_mutex_unlock(&store->mu);
        return ADM_OK;
    }
    pthread_mutex_unlock(&store->mu);

    /* When root_path equals container_path, no parent sits strictly inside the container
     * (root_fd itself is flushed by creation_barrier/destruction_barrier); never climb above container_path. */
    if (store->container_path[0] != '\0' && strcmp(store->root_path, store->container_path) == 0) {
        pthread_mutex_lock(&store->mu);
        if (store->ancestry_flushed_class < cls) {
            store->ancestry_flushed_class = cls;
        }
        pthread_mutex_unlock(&store->mu);
        return ADM_OK;
    }

    /* Flush parent of root_path up to container_path (inclusive). */
    char cur[1024];
    strcpy(cur, store->root_path);
    char *slash = strrchr(cur, '/');
    if (slash == NULL) {
        return ADM_OK;
    }
    if (slash == cur) {
        cur[1] = '\0';
    } else {
        *slash = '\0';
    }
    bool reached = false;
    for (int depth = 0; depth < 32; depth++) {
        int ferr = 0;
        if (flush_dir_path(store, cur, &ferr) < 0) {
            return ADM_ERR_PERSIST_FAILED;
        }
        if (store->container_path[0] == '\0' || strcmp(cur, store->container_path) == 0 || strcmp(cur, "/") == 0) {
            reached = true;
            break;
        }
        slash = strrchr(cur, '/');
        if (slash == NULL) {
            reached = true;
            break;
        }
        if (slash == cur) {
            cur[1] = '\0';
        } else {
            *slash = '\0';
        }
    }
    if (!reached) {
        return ADM_ERR_PERSIST_FAILED;
    }
    pthread_mutex_lock(&store->mu);
    if (store->ancestry_flushed_class < cls) {
        store->ancestry_flushed_class = cls;
    }
    pthread_mutex_unlock(&store->mu);
    return ADM_OK;
}

static AdmStatus flush_named_file_in_dir(AdmStore *store, int dirfd, const char *fname) {
    int fd = openat(dirfd, fname, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0) {
        return ADM_ERR_PERSIST_FAILED;
    }
    struct stat fst;
    if (fstat(fd, &fst) < 0 || !S_ISREG(fst.st_mode)) {
        close(fd);
        return ADM_ERR_PERSIST_FAILED;
    }
    int ferr = 0;
    int rc = flush_file_fd(store, fd, fname, &ferr);
    close(fd);
    return (rc == 0) ? ADM_OK : ADM_ERR_PERSIST_FAILED;
}

static AdmStatus creation_barrier(AdmStore *store, int root_fd, int name_fd, int ed_fd,
                                  uint8_t mode, uint8_t cls, bool flush_stable) {
    if (mode == ADM_DUR_MODE_NONE) {
        return ADM_OK;
    }
    AdmStatus st = ancestry_flush(store, cls);
    if (st != ADM_OK) {
        return st;
    }
    st = flush_named_file_in_dir(store, ed_fd, ".created");
    if (st != ADM_OK) {
        return st;
    }
    if (flush_stable) {
        st = flush_named_file_in_dir(store, ed_fd, ".stable");
        if (st != ADM_OK) {
            return st;
        }
    }
    if (flush_dir_fd(store, ed_fd, "edition-dir", NULL) < 0) {
        return ADM_ERR_PERSIST_FAILED;
    }
    if (flush_dir_fd(store, name_fd, "name-dir", NULL) < 0) {
        return ADM_ERR_PERSIST_FAILED;
    }
    if (flush_dir_fd(store, root_fd, "root-dir", NULL) < 0) {
        return ADM_ERR_PERSIST_FAILED;
    }
    return ADM_OK;
}

static AdmStatus destruction_barrier(AdmStore *store, int root_fd, int name_fd, int ed_fd,
                                     const char *enc_name, const char *ed_id, uint8_t mode, uint8_t cls) {
    if (mode == ADM_DUR_MODE_NONE) {
        return ADM_OK;
    }
    if (ancestry_flush(store, cls) != ADM_OK ||
        flush_named_file_in_dir(store, ed_fd, ".destroying") != ADM_OK ||
        flush_dir_fd(store, ed_fd, "edition-dir", NULL) < 0 ||
        flush_dir_fd(store, name_fd, "name-dir", NULL) < 0 ||
        flush_dir_fd(store, root_fd, "root-dir", NULL) < 0) {
        record_intent_quarantine(store, ed_fd, enc_name, ed_id);
        return ADM_ERR_PERSIST_FAILED;
    }
    return ADM_OK;
}

static AdmStatus delete_edition_contents_except_depth(AdmStore *store, int ed_fd, const char *keep_name,
                                                      bool allow_vec_staging) {
    for (;;) {
        int dupfd = dup(ed_fd);
        if (dupfd < 0) {
            return ADM_ERR_PERSIST_FAILED;
        }
        DIR *dir = fdopendir(dupfd);
        if (dir == NULL) {
            close(dupfd);
            return ADM_ERR_PERSIST_FAILED;
        }
        rewinddir(dir);
        char batch[64][256];
        size_t bcnt = 0u;
        bool name_too_long = false;
        struct dirent *de;
        while (bcnt < 64u && (de = readdir(dir)) != NULL) {
            if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) {
                continue;
            }
            if (keep_name != NULL && strcmp(de->d_name, keep_name) == 0) {
                continue;
            }
            size_t nlen = strlen(de->d_name);
            if (nlen >= sizeof(batch[bcnt])) {
                name_too_long = true;
                break;
            }
            memcpy(batch[bcnt], de->d_name, nlen + 1u);
            bcnt++;
        }
        closedir(dir);
        if (name_too_long) {
            return ADM_ERR_CORRUPT;
        }
        if (bcnt == 0u) {
            return ADM_OK;
        }
        size_t removed = 0u;
        for (size_t i = 0u; i < bcnt; i++) {
            const char *target = batch[i];
            bool was_present = false;
            AdmStatus st = ADM_OK;
            if (allow_vec_staging && strcmp(target, "vec_staging") == 0) {
                int sfd = openat(ed_fd, "vec_staging", O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
                if (sfd >= 0) {
                    st = delete_edition_contents_except_depth(store, sfd, NULL, false);
                    close(sfd);
                    if (st != ADM_OK) {
                        return st;
                    }
                    st = safe_unlinkat(store, ed_fd, "vec_staging", true, &was_present);
                } else {
                    st = safe_unlinkat(store, ed_fd, target, false, &was_present);
                }
            } else {
                st = safe_unlinkat(store, ed_fd, target, false, &was_present);
            }
            if (st != ADM_OK) {
                return st;
            }
            if (was_present) {
                removed++;
            }
        }
        if (removed == 0u) {
            return ADM_ERR_PERSIST_FAILED;
        }
    }
}

static AdmStatus delete_edition_contents_except(AdmStore *store, int ed_fd, const char *keep_name) {
    return delete_edition_contents_except_depth(store, ed_fd, keep_name, true);
}

static AdmStatus remove_garbage_edition(AdmStore *store, int name_fd, const char *ed_dir) {
    int ed_fd = openat(name_fd, ed_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (ed_fd < 0) {
        if (errno == ENOENT) {
            return ADM_OK;
        }
        return ADM_ERR_PERSIST_FAILED;
    }
    AdmStatus st = delete_edition_contents_except(store, ed_fd, NULL);
    close(ed_fd);
    if (st != ADM_OK) {
        return st;
    }
    return safe_unlinkat(store, name_fd, ed_dir, true, NULL);
}

/* Finish a destroying edition (section 5: 2-check gate, barrier, delete .created first, dirfsync, unlink .destroying). */
static AdmStatus finish_destruction(AdmStore *store, int root_fd, int name_fd, const char *enc_name,
                                    const char *ed_dir, const AdmDestroyRec *rec, bool inherited_intent,
                                    bool preflight_done) {
    int ed_fd = openat(name_fd, ed_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (ed_fd < 0) {
        return (errno == ENOENT) ? ADM_OK : ADM_ERR_PERSIST_FAILED;
    }
    if (rec->mode != ADM_DUR_MODE_NONE && !preflight_done) {
        /* Check 1: durability class. */
        uint8_t adp_cls = adm_store_detect_class(store);
        if (adp_cls < rec->cls) {
            close(ed_fd);
            return ADM_ERR_DURABILITY_UNAVAILABLE;
        }
        /* Check 2: native intent-flush quarantine on inherited .destroying. */
        if (inherited_intent && check_active_intent_quarantine(store, ed_fd, enc_name, rec->ed_id)) {
            close(ed_fd);
            return ADM_ERR_PERSIST_FAILED;
        }
    }
    AdmStatus st = destruction_barrier(store, root_fd, name_fd, ed_fd, enc_name, rec->ed_id, rec->mode, rec->cls);
    if (st != ADM_OK) {
        close(ed_fd);
        return st;
    }
    emit_step(store, "destroy.after_barrier", enc_name, rec->ed_id);

    /* Delete .created first, then .stable, engine files, .write-failed, and .intent-failed-*. */
    st = safe_unlinkat(store, ed_fd, ".created", false, NULL);
    if (st == ADM_OK) {
        st = safe_unlinkat(store, ed_fd, ".stable", false, NULL);
    }
    if (st == ADM_OK) {
        st = delete_edition_contents_except(store, ed_fd, ".destroying");
    }
    if (st != ADM_OK) {
        close(ed_fd);
        return st;
    }
    emit_step(store, "destroy.before_post_del_dirsync", enc_name, rec->ed_id);

    /* Post-deletion edition dirfsync before unlinking .destroying (records .intent-failed-* on failure). */
    if (rec->mode != ADM_DUR_MODE_NONE) {
        if (flush_dir_fd(store, ed_fd, "post-del-edition-dir", NULL) < 0) {
            record_intent_quarantine(store, ed_fd, enc_name, rec->ed_id);
            close(ed_fd);
            return ADM_ERR_PERSIST_FAILED;
        }
    }
    emit_step(store, "destroy.before_unlink_destroying", enc_name, rec->ed_id);

    st = safe_unlinkat(store, ed_fd, ".destroying", false, NULL);
    close(ed_fd);
    if (st != ADM_OK) {
        return st;
    }
    st = safe_unlinkat(store, name_fd, ed_dir, true, NULL);
    if (st != ADM_OK) {
        return st;
    }
    if (rec->mode != ADM_DUR_MODE_NONE) {
        if (flush_dir_fd(store, name_fd, "name-dir-post-rmdir", NULL) < 0) {
            adm_store_mark_intent_quarantine(store, enc_name, rec->ed_id);
            return ADM_ERR_PERSIST_FAILED;
        }
    }
    return ADM_OK;
}

/* Stream-enumerate ed-* directories inside name_fd; fails closed with ADM_ERR_CAPACITY_EXCEEDED on overflow. */
static AdmStatus list_edition_dirs_opt(AdmStore *store, int name_fd, bool fresh_fd,
                                       char dirs[][ADM_EDITION_DIR_BYTES + 1], size_t cap, size_t *out_count) {
    *out_count = 0u;
    int ferr = 0;
    if (fault_should_fail(store, ADM_FAULT_READDIR, "name-dir", &ferr)) {
        return ADM_ERR_PERSIST_FAILED;
    }
#if defined(__linux__) && defined(SYS_getdents64)
    if (!fresh_fd && lseek(name_fd, 0, SEEK_SET) == (off_t)-1) {
        return ADM_ERR_PERSIST_FAILED;
    }
    uint8_t dbuf[4096];
    for (;;) {
        long nread = syscall(SYS_getdents64, name_fd, dbuf, (size_t)sizeof(dbuf));
        if (nread < 0) {
            if (errno == EINTR) continue;
            return ADM_ERR_PERSIST_FAILED;
        }
        if (nread == 0) break;
        size_t pos = 0u;
        while (pos + 19u <= (size_t)nread) {
            uint16_t reclen = 0u;
            memcpy(&reclen, dbuf + pos + 16u, sizeof(reclen));
            if (reclen <= 19u || pos + (size_t)reclen > (size_t)nread) break;
            const char *dname = (const char *)(dbuf + pos + 19u);
            if (memchr(dname, '\0', (size_t)reclen - 19u) == NULL) break;
            if (!(dname[0] == '.' && (dname[1] == '\0' || (dname[1] == '.' && dname[2] == '\0'))) &&
                adm_edition_dir_valid(dname)) {
                if (*out_count >= cap) return ADM_ERR_CAPACITY_EXCEEDED;
                memcpy(dirs[*out_count], dname, ADM_EDITION_DIR_BYTES + 1u);
                (*out_count)++;
            }
            pos += (size_t)reclen;
        }
    }
    return ADM_OK;
#else
    (void)fresh_fd;
    int dupfd = dup(name_fd);
    if (dupfd < 0) {
        return ADM_ERR_PERSIST_FAILED;
    }
    DIR *dir = fdopendir(dupfd);
    if (dir == NULL) {
        close(dupfd);
        return ADM_ERR_PERSIST_FAILED;
    }
    rewinddir(dir);
    struct dirent *de;
    while ((de = readdir(dir)) != NULL) {
        if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) {
            continue;
        }
        if (adm_edition_dir_valid(de->d_name)) {
            if (*out_count >= cap) {
                closedir(dir);
                return ADM_ERR_CAPACITY_EXCEEDED;
            }
            memcpy(dirs[*out_count], de->d_name, ADM_EDITION_DIR_BYTES + 1u);
            (*out_count)++;
        }
    }
    closedir(dir);
    return ADM_OK;
#endif
}

static AdmStatus list_edition_dirs(AdmStore *store, int name_fd, char dirs[][ADM_EDITION_DIR_BYTES + 1],
                                   size_t cap, size_t *out_count) {
    return list_edition_dirs_opt(store, name_fd, false, dirs, cap, out_count);
}

/* Walk a relative/absolute path component-by-component with O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC. */
static AdmStatus walk_components_nofollow(int start_fd, const char *rel, bool create_missing, int *out_fd) {
    int cur_fd = start_fd;
    while (*rel == '/') {
        rel++;
    }
    while (*rel != '\0') {
        const char *slash = strchr(rel, '/');
        size_t clen = (slash != NULL) ? (size_t)(slash - rel) : strlen(rel);
        if (clen == 0u || clen >= 256u ||
            (clen == 1u && rel[0] == '.') ||
            (clen == 2u && rel[0] == '.' && rel[1] == '.')) {
            close(cur_fd);
            return ADM_ERR_BAD_ARG;
        }
        char comp[256];
        memcpy(comp, rel, clen);
        comp[clen] = '\0';

        int next_fd = openat(cur_fd, comp, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        if (next_fd < 0) {
            if (errno == ENOENT) {
                if (!create_missing) {
                    close(cur_fd);
                    return ADM_ERR_NOT_FOUND;
                }
                if (mkdirat(cur_fd, comp, 0700) != 0 && errno != EEXIST) {
                    int err = errno;
                    close(cur_fd);
                    return errno_to_write_status(err);
                }
                next_fd = openat(cur_fd, comp, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
                if (next_fd < 0) {
                    int err = errno;
                    close(cur_fd);
                    return (err == ELOOP || err == ENOTDIR) ? ADM_ERR_CORRUPT : ADM_ERR_PERSIST_FAILED;
                }
            } else if (errno == ELOOP || errno == ENOTDIR) {
                close(cur_fd);
                return ADM_ERR_CORRUPT;
            } else {
                close(cur_fd);
                return ADM_ERR_PERSIST_FAILED;
            }
        }
        struct stat st;
        if (fstat(next_fd, &st) < 0 || !S_ISDIR(st.st_mode)) {
            close(next_fd);
            close(cur_fd);
            return ADM_ERR_CORRUPT;
        }
        close(cur_fd);
        cur_fd = next_fd;
        if (slash == NULL) {
            break;
        }
        rel = slash + 1;
        while (*rel == '/') {
            rel++;
        }
    }
    *out_fd = cur_fd;
    return ADM_OK;
}

/* Open root_path component-by-component using O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC (never follow symlinks at any level). */
static AdmStatus open_root_dir_nofollow(const AdmStore *store, bool create_missing, int *out_fd) {
    if (store == NULL || out_fd == NULL || store->root_path[0] == '\0') {
        return ADM_ERR_BAD_ARG;
    }
    *out_fd = -1;
    const char *root = store->root_path;
    const char *cont = store->container_path;
    const char *rel = NULL;
    int cur_fd = -1;

    if (cont[0] != '\0') {
        size_t clen = strlen(cont);
        if (strncmp(root, cont, clen) == 0 && (root[clen] == '\0' || root[clen] == '/')) {
            /* Fast single-syscall open when root is cont itself or a single direct child component
             * (e.g. "<container>/AlienDB-Mobile-v1"): O_DIRECTORY|O_NOFOLLOW enforces no-symlink on the
             * child while still allowing OS-owned symlinks above container_path; falls back on any error. */
            const char *r = root + clen;
            while (*r == '/') r++;
            bool single_leaf = (*r == '\0') || (strchr(r, '/') == NULL &&
                                !(r[0] == '.' && (r[1] == '\0' || (r[1] == '.' && r[2] == '\0'))));
            if (single_leaf && !create_missing) {
                int rfd = open(root, O_RDONLY | O_DIRECTORY | (*r != '\0' ? O_NOFOLLOW : 0) | O_CLOEXEC);
                if (rfd >= 0) {
                    *out_fd = rfd;
                    return ADM_OK;
                }
                if (errno == ELOOP || errno == ENOTDIR) {
                    return ADM_ERR_CORRUPT;
                }
                if (errno == ENOENT) {
                    return ADM_ERR_NOT_FOUND;
                }
            }
            /* OS app containers on Apple (/var -> /private/var, /tmp -> /private/tmp) and Android (/data/data)
             * traverse OS-owned symlinks; resolve container_path itself, then walk every component below with O_NOFOLLOW. */
            cur_fd = open(cont, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
            if (cur_fd < 0) {
                if (errno == ENOENT) {
                    return create_missing ? ADM_ERR_PERSIST_FAILED : ADM_ERR_NOT_FOUND;
                }
                return ADM_ERR_PERSIST_FAILED;
            }
            rel = root + clen;
        }
    }

    if (cur_fd < 0) {
        if (root[0] == '/') {
            cur_fd = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
            rel = root + 1;
        } else {
            cur_fd = open(".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
            rel = root;
        }
        if (cur_fd < 0) {
            return ADM_ERR_PERSIST_FAILED;
        }
    }

    struct stat st;
    if (fstat(cur_fd, &st) < 0 || !S_ISDIR(st.st_mode)) {
        close(cur_fd);
        return ADM_ERR_CORRUPT;
    }

    return walk_components_nofollow(cur_fd, rel, create_missing, out_fd);
}

static AdmStatus generate_edition_id(char out[ADM_EDITION_ID_BYTES + 1]) {
    static const char k_hex[17] = "0123456789abcdef";
    uint8_t rnd[8];
    AdmStatus st = adm_store_random_bytes(rnd, sizeof(rnd));
    if (st != ADM_OK) {
        return st;
    }
    for (size_t i = 0; i < 8u; i++) {
        out[i * 2u] = k_hex[(rnd[i] >> 4) & 0x0Fu];
        out[i * 2u + 1u] = k_hex[rnd[i] & 0x0Fu];
    }
    out[ADM_EDITION_ID_BYTES] = '\0';
    return ADM_OK;
}

/* --------------------------------------------------------------------------
 * S4 Creation (section 5.1)
 * -------------------------------------------------------------------------- */

AdmStatus adm_store_create_edition(AdmStore *store, const char *raw_name, uint8_t dur_mode,
                                   uint8_t dur_class, uint64_t heap_budget,
                                   const AdmCreateFiles *files, char *out_ed_id, size_t out_ed_cap) {
    if (store == NULL || raw_name == NULL || files == NULL || files->genesis == NULL ||
        files->log1_hdr == NULL || files->manifest0 == NULL ||
        files->manifest0_len != ADM_ADMN_SLOT_BYTES ||
        !adm_durability_valid(dur_mode, dur_class) || heap_budget < 1u || heap_budget > ADM_U60_MAX) {
        return ADM_ERR_BAD_ARG;
    }
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    AdmStatus st = adm_encode_name(raw_name, enc_name, sizeof(enc_name));
    if (st != ADM_OK) {
        return st;
    }
    /* Step 1: check class for full/normal (none skips probe). */
    if (dur_mode != ADM_DUR_MODE_NONE) {
        uint8_t adp_cls = adm_store_detect_class(store);
        if (adp_cls < dur_class) {
            return ADM_ERR_DURABILITY_UNAVAILABLE;
        }
    }
    /* Step 2: acquire in-process lock, ensure root & name dir, take flock. */
    st = inproc_lock_acquire(store, enc_name);
    if (st != ADM_OK) {
        return st;
    }
    int root_fd = -1;
    int name_fd = -1;
    st = open_root_dir_nofollow(store, true, &root_fd);
    if (st != ADM_OK) {
        goto fail_unlock;
    }
    struct stat nst;
    if (fstatat(root_fd, enc_name, &nst, AT_SYMLINK_NOFOLLOW) == 0) {
        if (!S_ISDIR(nst.st_mode)) {
            st = ADM_ERR_EXISTS;
            goto fail_unlock;
        }
    } else if (errno == ENOENT) {
        if (mkdirat(root_fd, enc_name, 0700) != 0 && errno != EEXIST) {
            st = errno_to_write_status(errno);
            goto fail_unlock;
        }
    } else {
        st = ADM_ERR_PERSIST_FAILED;
        goto fail_unlock;
    }
    name_fd = openat(root_fd, enc_name, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (name_fd < 0) {
        st = (errno == ENOTDIR || errno == ELOOP) ? ADM_ERR_EXISTS : ADM_ERR_PERSIST_FAILED;
        goto fail_unlock;
    }
    st = flock_dir_nb(name_fd);
    if (st != ADM_OK) {
        goto fail_unlock;
    }

    /* Step 3: classify existing editions; reject stable/unstable/corrupt/unreadable-meta; clean destroying/garbage. */
    char ed_dirs[64][ADM_EDITION_DIR_BYTES + 1];
    size_t ed_cnt = 0;
    st = list_edition_dirs(store, name_fd, ed_dirs, 64u, &ed_cnt);
    if (st != ADM_OK) {
        goto fail_unlock;
    }
    AdmEdClass classes[64];
    for (size_t i = 0; i < ed_cnt; i++) {
        st = adm_store_classify_edition(store, name_fd, enc_name, ed_dirs[i], &classes[i]);
        if (st != ADM_OK) {
            goto fail_unlock;
        }
        if (classes[i].state == ADM_ED_UNREADABLE_META) {
            st = ADM_ERR_PERSIST_FAILED;
            goto fail_unlock;
        }
        if (classes[i].state == ADM_ED_STABLE || classes[i].state == ADM_ED_UNSTABLE ||
            classes[i].state == ADM_ED_CORRUPT) {
            st = ADM_ERR_EXISTS;
            goto fail_unlock;
        }
    }
    for (size_t i = 0; i < ed_cnt; i++) {
        if (classes[i].state == ADM_ED_DESTROYING) {
            st = finish_destruction(store, root_fd, name_fd, enc_name, ed_dirs[i],
                                    &classes[i].destroy_rec, true, false);
            if (st != ADM_OK) {
                goto fail_unlock;
            }
        } else if (classes[i].state == ADM_ED_GARBAGE) {
            st = remove_garbage_edition(store, name_fd, ed_dirs[i]);
            if (st != ADM_OK) {
                goto fail_unlock;
            }
        }
    }

    /* Step 4: apply iOS backup exclusion on root, create fresh ed-<id>, apply exclusion, write initial files. */
    {
        int ferr = 0;
        store->faults.backup_exclude_count++;
        if (fault_should_fail(store, ADM_FAULT_BACKUP_EXCLUDE, "root", &ferr) ||
            adm_apple_exclude_backup(store->root_path) != ADM_OK) {
            st = ADM_ERR_PERSIST_FAILED;
            goto fail_unlock;
        }
        (void)adm_apple_set_protection(store->root_path);
    }
    char ed_id[ADM_EDITION_ID_BYTES + 1];
    char ed_dir[ADM_EDITION_DIR_BYTES + 1];
    st = generate_edition_id(ed_id);
    if (st != ADM_OK) {
        goto fail_unlock;
    }
    memcpy(ed_dir, "ed-", 3u);
    memcpy(ed_dir + 3u, ed_id, ADM_EDITION_ID_BYTES + 1u);
    if (mkdirat(name_fd, ed_dir, 0700) != 0) {
        st = errno_to_write_status(errno);
        goto fail_unlock;
    }
    {
        char ed_full[1400];
        snprintf(ed_full, sizeof(ed_full), "%s/%s/%s", store->root_path, enc_name, ed_dir);
        int ferr = 0;
        store->faults.backup_exclude_count++;
        if (fault_should_fail(store, ADM_FAULT_BACKUP_EXCLUDE, ed_dir, &ferr) ||
            adm_apple_exclude_backup(ed_full) != ADM_OK) {
            st = ADM_ERR_PERSIST_FAILED;
            goto fail_unlock;
        }
    }
    int ed_fd = openat(name_fd, ed_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (ed_fd < 0) {
        st = ADM_ERR_PERSIST_FAILED;
        goto fail_unlock;
    }

    bool do_flush = (dur_mode != ADM_DUR_MODE_NONE);
    bool fl_fail = false;
    uint8_t *inv_slot1 = (uint8_t *)calloc(1u, ADM_ADMN_SLOT_BYTES);
    if (inv_slot1 == NULL) {
        close(ed_fd);
        st = ADM_ERR_CAPACITY_EXCEEDED;
        goto fail_unlock;
    }
    st = write_new_file(store, ed_fd, "genesis.adms", files->genesis, files->genesis_len, do_flush, &fl_fail);
    if (st == ADM_OK) {
        st = write_new_file(store, ed_fd, "log-1.adml", files->log1_hdr, files->log1_hdr_len, do_flush, &fl_fail);
    }
    if (st == ADM_OK) {
        st = write_new_file(store, ed_fd, "manifest.0", files->manifest0, files->manifest0_len, do_flush, &fl_fail);
    }
    if (st == ADM_OK) {
        st = write_new_file(store, ed_fd, "manifest.1", inv_slot1, ADM_ADMN_SLOT_BYTES, do_flush, &fl_fail);
    }
    free(inv_slot1);
    if (st != ADM_OK) {
        close(ed_fd);
        goto fail_unlock;
    }
    if (do_flush && flush_dir_fd(store, ed_fd, "create-init-dir", NULL) < 0) {
        close(ed_fd);
        st = ADM_ERR_PERSIST_FAILED;
        goto fail_unlock;
    }
    emit_step(store, "create.before_created", enc_name, ed_id);

    /* Step 5: write .created (ADMK) and run creation barrier. */
    AdmCreationRec crec;
    memset(&crec, 0, sizeof(crec));
    crec.mode = dur_mode;
    crec.cls = dur_class;
    crec.heap_budget = heap_budget;
    strcpy(crec.ed_id, ed_id);
    strcpy(crec.enc_name, enc_name);

    uint8_t rec_buf[512];
    size_t rec_len = 0;
    st = adm_admk_encode(&crec, rec_buf, sizeof(rec_buf), &rec_len);
    if (st == ADM_OK) {
        st = write_new_file(store, ed_fd, ".created", rec_buf, rec_len, do_flush, &fl_fail);
    }
    if (st != ADM_OK) {
        if (fl_fail) {
            record_data_quarantine(store, ed_fd, enc_name, ed_id);
        }
        close(ed_fd);
        goto fail_unlock;
    }
    emit_step(store, "create.after_created", enc_name, ed_id);

    if (do_flush) {
        st = creation_barrier(store, root_fd, name_fd, ed_fd, dur_mode, dur_class, false);
        if (st != ADM_OK) {
            record_data_quarantine(store, ed_fd, enc_name, ed_id);
            close(ed_fd);
            goto fail_unlock;
        }
    }
    emit_step(store, "create.before_stable", enc_name, ed_id);

    /* Step 6: write .stable (ADMT) and flush .stable + edition dir. */
    st = adm_admt_encode(&crec, rec_buf, sizeof(rec_buf), &rec_len);
    if (st == ADM_OK) {
        st = write_new_file(store, ed_fd, ".stable", rec_buf, rec_len, do_flush, &fl_fail);
    }
    if (st == ADM_OK && do_flush) {
        if (flush_dir_fd(store, ed_fd, "create-stable-dir", NULL) < 0) {
            fl_fail = true;
            st = ADM_ERR_PERSIST_FAILED;
        }
    }
    if (st != ADM_OK) {
        if (fl_fail) {
            record_data_quarantine(store, ed_fd, enc_name, ed_id);
        }
        close(ed_fd);
        goto fail_unlock;
    }
    close(ed_fd);
    if (out_ed_id != NULL && out_ed_cap > ADM_EDITION_ID_BYTES) {
        memcpy(out_ed_id, ed_id, ADM_EDITION_ID_BYTES + 1u);
    }
    close(name_fd);
    close(root_fd);
    inproc_lock_release(store, enc_name);
    return ADM_OK;

fail_unlock:
    if (name_fd >= 0) {
        close(name_fd);
    }
    if (root_fd >= 0) {
        close(root_fd);
    }
    inproc_lock_release(store, enc_name);
    return st;
}

/* --------------------------------------------------------------------------
 * S7/S8 Opening (section 5.2) and Open Handle Operations (sections 3.3, 6.2)
 * -------------------------------------------------------------------------- */

static void handle_init_fds(AdmStoreHandle *h) {
    memset(h, 0, sizeof(*h));
    h->root_fd = -1;
    h->name_fd = -1;
    h->ed_fd = -1;
    h->m0_fd = -1;
    h->m1_fd = -1;
    h->active_log_fd = -1;
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        h->cache[i].fd = -1;
    }
}

AdmStatus adm_store_open_edition_v2(AdmStore *store, const char *raw_name, const AdmStoreOpenOpts *opts,
                                    bool hint_lazy_v2, AdmStoreHandle *out) {
    if (store == NULL || raw_name == NULL || opts == NULL || out == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (opts->require_writable && opts->read_only_requested) {
        return ADM_ERR_BAD_ARG;
    }
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    AdmStatus st = adm_encode_name(raw_name, enc_name, sizeof(enc_name));
    if (st != ADM_OK) {
        return st;
    }
    handle_init_fds(out);
    out->store = store;
    strcpy(out->raw_name, raw_name);
    strcpy(out->enc_name, enc_name);

    st = inproc_lock_acquire(store, enc_name);
    if (st != ADM_OK) {
        return st;
    }
    out->lock_held = true;

    /* Missing root or name directory fails with not-found and writes nothing; symlinks fail CORRUPT. */
    st = open_root_dir_nofollow(store, false, &out->root_fd);
    if (st != ADM_OK) {
        goto fail;
    }
    out->name_fd = openat(out->root_fd, enc_name, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (out->name_fd < 0) {
        if (errno == ENOENT) {
            st = ADM_ERR_NOT_FOUND;
        } else if (errno == ENOTDIR || errno == ELOOP) {
            st = ADM_ERR_CORRUPT;
        } else {
            st = ADM_ERR_PERSIST_FAILED;
        }
        goto fail;
    }
    st = flock_dir_nb(out->name_fd);
    if (st != ADM_OK) {
        goto fail;
    }

    char ed_dirs[64][ADM_EDITION_DIR_BYTES + 1];
    size_t ed_cnt = 0;
    st = list_edition_dirs_opt(store, out->name_fd, true, ed_dirs, 64u, &ed_cnt);
    if (st != ADM_OK) {
        goto fail;
    }
    AdmEdClass sel_cls;
    memset(&sel_cls, 0, sizeof(sel_cls));
    size_t non_garbage_idx = 0;
    size_t non_garbage_cnt = 0;
    uint8_t *sel_s0 = NULL;
    size_t sel_n0 = 0u;
    uint8_t *sel_s1 = NULL;
    size_t sel_n1 = 0u;
    int sel_ed_fd = -1;
    AdmEdScanCache sel_scan;
    memset(&sel_scan, 0, sizeof(sel_scan));
    sel_scan.pre_m0_fd = -1;
    sel_scan.pre_m1_fd = -1;
    bool want_rw_man = (!opts->read_only_requested);
    for (size_t i = 0; i < ed_cnt; i++) {
        uint8_t *cand_s0 = NULL, *cand_s1 = NULL;
        size_t cand_n0 = 0u, cand_n1 = 0u;
        int cand_ed_fd = -1;
        AdmEdClass cand_cls;
        AdmEdScanCache cand_scan;
        st = classify_edition_internal(store, out->name_fd, enc_name, ed_dirs[i], &cand_cls,
                                       &cand_s0, &cand_n0, &cand_s1, &cand_n1, &cand_ed_fd,
                                       hint_lazy_v2 && (non_garbage_cnt == 0u),
                                       want_rw_man && (non_garbage_cnt == 0u), &cand_scan);
        if (st != ADM_OK) {
            ed_scan_cleanup(&cand_scan);
            ed_scan_cleanup(&sel_scan);
            if (cand_ed_fd >= 0) close(cand_ed_fd);
            if (sel_ed_fd >= 0) close(sel_ed_fd);
            adm_store_release_slot_buf(store, cand_s0);
            adm_store_release_slot_buf(store, cand_s1);
            adm_store_release_slot_buf(store, sel_s0);
            adm_store_release_slot_buf(store, sel_s1);
            goto fail;
        }
        if (cand_cls.state != ADM_ED_GARBAGE) {
            if (non_garbage_cnt == 0u) {
                sel_cls = cand_cls;
                sel_s0 = cand_s0;
                sel_n0 = cand_n0;
                sel_s1 = cand_s1;
                sel_n1 = cand_n1;
                sel_ed_fd = cand_ed_fd;
                sel_scan = cand_scan;
            } else {
                ed_scan_cleanup(&cand_scan);
                if (cand_ed_fd >= 0) close(cand_ed_fd);
                adm_store_release_slot_buf(store, cand_s0);
                adm_store_release_slot_buf(store, cand_s1);
            }
            non_garbage_idx = i;
            non_garbage_cnt++;
        } else {
            ed_scan_cleanup(&cand_scan);
            if (cand_ed_fd >= 0) close(cand_ed_fd);
            adm_store_release_slot_buf(store, cand_s0);
            adm_store_release_slot_buf(store, cand_s1);
        }
    }
    if (non_garbage_cnt > 1u) {
        ed_scan_cleanup(&sel_scan);
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        adm_store_release_slot_buf(store, sel_s0);
        adm_store_release_slot_buf(store, sel_s1);
        st = ADM_ERR_CORRUPT;
        goto fail;
    }
    if (non_garbage_cnt == 0u) {
        ed_scan_cleanup(&sel_scan);
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        adm_store_release_slot_buf(store, sel_s0);
        adm_store_release_slot_buf(store, sel_s1);
        for (size_t i = 0; i < ed_cnt; i++) {
            const char *eid = (strncmp(ed_dirs[i], "ed-", 3u) == 0) ? (ed_dirs[i] + 3u) : ed_dirs[i];
            if (adm_store_is_unmap_quarantined(store, enc_name, eid)) {
                st = ADM_ERR_IO;
                goto fail;
            }
            (void)remove_garbage_edition(store, out->name_fd, ed_dirs[i]);
        }
        st = ADM_ERR_NOT_FOUND;
        goto fail;
    }
    out->cached_m0 = sel_s0;
    out->cached_m0_len = sel_n0;
    out->cached_m1 = sel_s1;
    out->cached_m1_len = sel_n1;
    out->had_garbage_eds = (ed_cnt > 1u);
    out->m0_fd = sel_scan.pre_m0_fd;
    out->m1_fd = sel_scan.pre_m1_fd;
    if (sel_scan.premmap_base != NULL) {
        strcpy(out->premmap_name, sel_scan.premmap_name);
        out->premmap_base = sel_scan.premmap_base;
        out->premmap_len = sel_scan.premmap_len;
        out->premmap_adaptive_random = sel_scan.premmap_adaptive_random;
    }
    if (sel_scan.scan_ok && sel_scan.eng_complete) {
        out->cached_eng_valid = true;
        out->cached_eng_cnt = sel_scan.eng_cnt;
        for (size_t i = 0u; i < sel_scan.eng_cnt; i++) {
            memcpy(out->cached_eng_files[i], sel_scan.eng_files[i], 64u);
        }
    }

    const AdmEdClass *ed = &sel_cls;
    const char *ed_dir = ed_dirs[non_garbage_idx];
    {
        const char *eid = (strncmp(ed_dir, "ed-", 3u) == 0) ? (ed_dir + 3u) : ed_dir;
        if (adm_store_is_unmap_quarantined(store, enc_name, eid)) {
            if (sel_ed_fd >= 0) close(sel_ed_fd);
            st = ADM_ERR_IO;
            goto fail;
        }
    }
    if (ed->state == ADM_ED_UNREADABLE_META) {
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        st = ADM_ERR_PERSIST_FAILED;
        goto fail;
    }
    if (ed->state == ADM_ED_CORRUPT) {
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        st = ADM_ERR_CORRUPT;
        goto fail;
    }
    if (ed->state == ADM_ED_DESTROYING) {
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        st = finish_destruction(store, out->root_fd, out->name_fd, enc_name, ed_dir,
                                &ed->destroy_rec, true, false);
        if (st == ADM_OK) {
            st = ADM_ERR_NOT_FOUND;
        }
        goto fail;
    }

    /* Stable or Unstable: validate .created == .stable (if valid) and manifest slot parameters. */
    if (ed->has_stable) {
        if (ed->created_rec.mode != ed->stable_rec.mode ||
            ed->created_rec.cls != ed->stable_rec.cls ||
            ed->created_rec.heap_budget != ed->stable_rec.heap_budget) {
            if (sel_ed_fd >= 0) close(sel_ed_fd);
            st = ADM_ERR_CORRUPT;
            goto fail;
        }
    }
    if (!ed->slot0_valid && !ed->slot1_valid) {
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        st = ADM_ERR_CORRUPT;
        goto fail;
    }
    const AdmSlotHeader *sel = NULL;
    if (ed->slot0_valid && ed->slot1_valid) {
        sel = (ed->slot1_hdr.generation > ed->slot0_hdr.generation) ? &ed->slot1_hdr : &ed->slot0_hdr;
    } else {
        sel = ed->slot0_valid ? &ed->slot0_hdr : &ed->slot1_hdr;
    }
    if (sel->dur_mode != ed->created_rec.mode || sel->dur_class != ed->created_rec.cls ||
        sel->heap_budget < 1 || (uint64_t)sel->heap_budget != ed->created_rec.heap_budget) {
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        st = ADM_ERR_CORRUPT;
        goto fail;
    }

    if (sel_ed_fd >= 0 && (ed->ed_stat_valid || ed_cnt == 1u)) {
        if (ed_cnt > 1u) {
            struct stat chk_st;
            if (fstatat(out->name_fd, ed_dir, &chk_st, AT_SYMLINK_NOFOLLOW) != 0 ||
                !S_ISDIR(chk_st.st_mode) ||
                (uint64_t)chk_st.st_dev != ed->ed_dev || (uint64_t)chk_st.st_ino != ed->ed_ino) {
                close(sel_ed_fd);
                st = ADM_ERR_PERSIST_FAILED;
                goto fail;
            }
        }
        out->ed_fd = sel_ed_fd;
        out->ed_stat_valid = ed->ed_stat_valid;
        out->ed_dev = ed->ed_dev;
        out->ed_ino = ed->ed_ino;
    } else {
        if (sel_ed_fd >= 0) close(sel_ed_fd);
        out->ed_fd = openat(out->name_fd, ed_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
        if (out->ed_fd < 0) {
            st = ADM_ERR_PERSIST_FAILED;
            goto fail;
        }
        struct stat ed_st;
        if (fstat(out->ed_fd, &ed_st) == 0) {
            out->ed_stat_valid = true;
            out->ed_dev = (uint64_t)ed_st.st_dev;
            out->ed_ino = (uint64_t)ed_st.st_ino;
        }
        if (!ed->ed_stat_valid || !out->ed_stat_valid ||
            out->ed_dev != ed->ed_dev || out->ed_ino != ed->ed_ino) {
            if (out->m0_fd >= 0) { close(out->m0_fd); out->m0_fd = -1; }
            if (out->m1_fd >= 0) { close(out->m1_fd); out->m1_fd = -1; }
            sel_scan.scan_ok = false;
            adm_store_release_slot_buf(store, out->cached_m0);
            out->cached_m0 = NULL;
            out->cached_m0_len = 0u;
            adm_store_release_slot_buf(store, out->cached_m1);
            out->cached_m1 = NULL;
            out->cached_m1_len = 0u;
            out->cached_eng_valid = false;
            adm_store_handle_discard_premmap(out);
        }
    }
    strcpy(out->ed_id, ed->ed_id);
    out->dur_mode = ed->created_rec.mode;
    out->dur_class = ed->created_rec.cls;
    out->heap_budget = ed->created_rec.heap_budget;
    out->was_unstable = (ed->state == ADM_ED_UNSTABLE);
    out->stable_valid = ed->has_stable;
    out->selected_manifest_gen = sel->generation;

    /* Gate: class & data quarantine (none skips class probe). */
    bool cls_ok = true;
    if (out->dur_mode != ADM_DUR_MODE_NONE) {
        uint8_t adp_cls = adm_store_detect_class(store);
        cls_ok = (adp_cls >= out->dur_class);
    }
    bool diff_boot_wf = false;
    bool skip_wf_stat = (sel_scan.scan_ok && !sel_scan.saw_wf && store->faults.fail_op == ADM_FAULT_NONE);
    bool quar = adm_store_is_data_quarantined(store, enc_name, out->ed_id) ||
                (!skip_wf_stat && check_disk_write_failed(store, out->ed_fd, enc_name, out->ed_id, &diff_boot_wf));
    out->had_diff_boot_wf = diff_boot_wf;
    out->dur_degraded = (!cls_ok || quar);
    out->writable = (!opts->read_only_requested && !out->dur_degraded);

    if (opts->require_writable && !out->writable) {
        st = ADM_ERR_DURABILITY_UNAVAILABLE;
        goto fail;
    }
    if (out->was_unstable && !out->writable) {
        st = ADM_ERR_DURABILITY_UNAVAILABLE;
        goto fail;
    }

    /* Crash orphan reclamation for private vec_staging/: strictly under exclusive flock on writable open
     * (Addendum section 2.5: zero active mappings can exist in this edition yet). */
    if (out->writable && out->ed_fd >= 0 &&
        (!sel_scan.scan_ok || sel_scan.saw_vec_staging || store->faults.fail_op != ADM_FAULT_NONE)) {
        int sfd = openat(out->ed_fd, "vec_staging", O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
        if (sfd >= 0) {
            (void)delete_edition_contents_except_depth(store, sfd, NULL, false);
            close(sfd);
        }
    }

    /* Open pinned manifest and active-log descriptors on writable opens (read-only opens never mutate them).
     * Reuses pre-opened O_RDWR manifest FDs from classify_edition_internal when already verified (0 extra syscalls!). */
    if (!out->writable) {
        if (out->m0_fd >= 0) { close(out->m0_fd); out->m0_fd = -1; }
        if (out->m1_fd >= 0) { close(out->m1_fd); out->m1_fd = -1; }
    } else {
        int mflags = O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK;
        struct stat mst;
        int *mfds[2] = { &out->m0_fd, &out->m1_fd };
        const char *mnames[2] = { "manifest.0", "manifest.1" };
        bool msaw[2] = { sel_scan.saw_m0, sel_scan.saw_m1 };
        for (int mi = 0; mi < 2; mi++) {
            if (*mfds[mi] < 0 && (!sel_scan.scan_ok || msaw[mi] || store->faults.fail_op != ADM_FAULT_NONE)) {
                int fd = openat(out->ed_fd, mnames[mi], mflags);
                if (fd >= 0) {
                    if (fstat(fd, &mst) != 0 || !S_ISREG(mst.st_mode) || mst.st_nlink != 1) {
                        close(fd);
                        st = ADM_ERR_CORRUPT;
                        goto fail;
                    }
                    *mfds[mi] = fd;
                }
            }
        }
        if (out->m0_fd < 0 && out->m1_fd < 0) {
            st = ADM_ERR_CORRUPT;
            goto fail;
        }
        if (!sel_scan.scan_ok || sel_scan.saw_log1 || store->faults.fail_op != ADM_FAULT_NONE) {
            int lfd = openat(out->ed_fd, "log-1.adml", mflags);
            if (lfd >= 0) {
                struct stat lst;
                if (fstat(lfd, &lst) != 0 || !S_ISREG(lst.st_mode)) {
                    close(lfd);
                    st = ADM_ERR_CORRUPT;
                    goto fail;
                }
                out->active_log_fd = lfd;
                out->active_log_seq = 1u;
                out->logs[0].active = true;
                out->logs[0].log_seq = 1u;
                out->logs[0].end_offset = (uint64_t)lst.st_size;
            }
        }
    }
    return ADM_OK;

fail:
    adm_store_handle_close(out);
    return st;
}

AdmStatus adm_store_open_edition(AdmStore *store, const char *raw_name, const AdmStoreOpenOpts *opts,
                                 AdmStoreHandle *out) {
    return adm_store_open_edition_v2(store, raw_name, opts, false, out);
}

/* Section 5.2 step 6: run creation barrier, stabilize .stable, clean different-boot .write-failed & garbage. */
AdmStatus adm_store_handle_prepare_mutation(AdmStoreHandle *h) {
    if (h == NULL || h->store == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->poisoned) {
        return ADM_ERR_POISONED;
    }
    if (!h->writable) {
        return ADM_ERR_DURABILITY_DEGRADED;
    }
    if (h->mutation_prepared) {
        return ADM_OK;
    }
    bool do_flush = (h->dur_mode != ADM_DUR_MODE_NONE);
    /* Once an edition holds valid .created + .stable AND a durable manifest at generation >= 2, creation step 5
     * and at least one prior open's full creation_barrier have already durably persisted .created, .stable,
     * and the edition/name/root directory chain. Skip re-flushing immutable creation metadata on reopen
     * (leaving only the new WAL header + dir fsync + bumped manifest slot fdatasync = 3 syncs). */
    bool need_barrier = (!h->stable_valid || h->was_unstable || h->selected_manifest_gen < 2u);
    if (need_barrier) {
        AdmStatus st = creation_barrier(h->store, h->root_fd, h->name_fd, h->ed_fd,
                                        h->dur_mode, h->dur_class, h->stable_valid);
        if (st != ADM_OK) {
            record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
            if (h->was_unstable) {
                return ADM_ERR_PERSIST_FAILED;
            }
            h->writable = false;
            h->dur_degraded = true;
            return ADM_ERR_DURABILITY_DEGRADED;
        }
    }
    emit_step(h->store, "open.after_creation_barrier", h->enc_name, h->ed_id);

    if (!h->stable_valid) {
        bool was_present = false;
        AdmStatus st = safe_unlinkat(h->store, h->ed_fd, ".stable", false, &was_present);
        if (st == ADM_OK && was_present && do_flush) {
            if (flush_dir_fd(h->store, h->ed_fd, "unlink-torn-stable", NULL) < 0) {
                st = ADM_ERR_PERSIST_FAILED;
            }
        }
        if (st == ADM_OK) {
            AdmCreationRec crec;
            memset(&crec, 0, sizeof(crec));
            crec.mode = h->dur_mode;
            crec.cls = h->dur_class;
            crec.heap_budget = h->heap_budget;
            strcpy(crec.ed_id, h->ed_id);
            strcpy(crec.enc_name, h->enc_name);
            uint8_t sbuf[512];
            size_t slen = 0;
            bool fl_fail = false;
            st = adm_admt_encode(&crec, sbuf, sizeof(sbuf), &slen);
            if (st == ADM_OK) {
                st = write_new_file(h->store, h->ed_fd, ".stable", sbuf, slen, do_flush, &fl_fail);
            }
            if (st == ADM_OK && do_flush && flush_dir_fd(h->store, h->ed_fd, "stabilize-dir", NULL) < 0) {
                fl_fail = true;
                st = ADM_ERR_PERSIST_FAILED;
            }
            if (st != ADM_OK && fl_fail) {
                record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
            }
        }
        if (st != ADM_OK) {
            if (h->was_unstable) {
                return ADM_ERR_PERSIST_FAILED;
            }
            h->writable = false;
            h->dur_degraded = true;
            return ADM_ERR_DURABILITY_DEGRADED;
        }
        h->stable_valid = true;
    }

    /* Delete different-boot .write-failed if present (skip redundant syscall if open scan proved absent). */
    if (!h->cached_eng_valid || h->had_diff_boot_wf || h->store->faults.fail_op != ADM_FAULT_NONE) {
        bool diff_boot = false;
        if (!check_disk_write_failed(h->store, h->ed_fd, h->enc_name, h->ed_id, &diff_boot) && diff_boot) {
            (void)safe_unlinkat(h->store, h->ed_fd, ".write-failed", false, NULL);
        }
    }
    /* Remove any garbage editions (failure does not fail open; skip redundant readdir if open scan proved none). */
    if (!h->cached_eng_valid || h->had_garbage_eds || h->store->faults.fail_op != ADM_FAULT_NONE) {
        char ed_dirs[64][ADM_EDITION_DIR_BYTES + 1];
        size_t ed_cnt = 0;
        if (list_edition_dirs(h->store, h->name_fd, ed_dirs, 64u, &ed_cnt) == ADM_OK) {
            for (size_t i = 0; i < ed_cnt; i++) {
                if (strcmp(ed_dirs[i] + 3, h->ed_id) != 0) {
                    AdmEdClass c;
                    if (adm_store_classify_edition(h->store, h->name_fd, h->enc_name, ed_dirs[i], &c) == ADM_OK &&
                        c.state == ADM_ED_GARBAGE) {
                        (void)remove_garbage_edition(h->store, h->name_fd, ed_dirs[i]);
                    }
                }
            }
        }
    }
    h->mutation_prepared = true;
    return ADM_OK;
}

/* --------------------------------------------------------------------------
 * 16-entry LRU cache + 448-entry succeeded early-flush table (section 3.3)
 * -------------------------------------------------------------------------- */

static void early_flush_record(AdmStoreHandle *h, const char *fname) {
    if (h->early_flushed == NULL) {
        h->early_flushed = (AdmEarlyFlushEntry *)calloc(ADM_EARLY_FLUSH_CAP, sizeof(AdmEarlyFlushEntry));
        if (h->early_flushed == NULL) {
            return;
        }
    }
    for (size_t i = 0; i < ADM_EARLY_FLUSH_CAP; i++) {
        if (h->early_flushed[i].used && strcmp(h->early_flushed[i].name, fname) == 0) {
            h->early_flushed[i].seq = ++h->early_seq;
            return;
        }
    }
    size_t slot = 0;
    uint64_t oldest = UINT64_MAX;
    for (size_t i = 0; i < ADM_EARLY_FLUSH_CAP; i++) {
        if (!h->early_flushed[i].used) {
            slot = i;
            break;
        }
        if (h->early_flushed[i].seq < oldest) {
            oldest = h->early_flushed[i].seq;
            slot = i;
        }
    }
    h->early_flushed[slot].used = true;
    h->early_flushed[slot].seq = ++h->early_seq;
    strncpy(h->early_flushed[slot].name, fname, sizeof(h->early_flushed[slot].name) - 1u);
    h->early_flushed[slot].name[sizeof(h->early_flushed[slot].name) - 1u] = '\0';
}

static bool early_flush_consume(AdmStoreHandle *h, const char *fname) {
    if (h->early_flushed == NULL) {
        return false;
    }
    for (size_t i = 0; i < ADM_EARLY_FLUSH_CAP; i++) {
        if (h->early_flushed[i].used && strcmp(h->early_flushed[i].name, fname) == 0) {
            h->early_flushed[i].used = false;
            h->early_flushed[i].name[0] = '\0';
            return true;
        }
    }
    return false;
}

static void early_flush_retire(AdmStoreHandle *h, const char *fname) {
    (void)early_flush_consume(h, fname);
}

static AdmStatus cache_evict_slot(AdmStoreHandle *h, size_t idx) {
    AdmCacheSlot *s = &h->cache[idx];
    if (!s->used) {
        return ADM_OK;
    }
    if (s->dirty && h->dur_mode != ADM_DUR_MODE_NONE) {
        int ferr = 0;
        if (flush_file_fd(h->store, s->fd, s->name, &ferr) < 0) {
            close(s->fd);
            s->fd = -1;
            s->used = false;
            h->poisoned = true;
            record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
            return ADM_ERR_PERSIST_FAILED;
        }
        early_flush_record(h, s->name);
    }
    close(s->fd);
    s->fd = -1;
    s->used = false;
    s->writable = false;
    s->dirty = false;
    s->name[0] = '\0';
    return ADM_OK;
}

static AdmStatus cache_get_fd(AdmStoreHandle *h, const char *fname, bool for_write, bool create_if_missing,
                              int *out_fd, AdmCacheSlot **out_slot) {
    if (out_slot != NULL) {
        *out_slot = NULL;
    }
    if (strcmp(fname, "manifest.0") == 0 && h->m0_fd >= 0) {
        *out_fd = h->m0_fd;
        return ADM_OK;
    }
    if (strcmp(fname, "manifest.1") == 0 && h->m1_fd >= 0) {
        *out_fd = h->m1_fd;
        return ADM_OK;
    }
    if (h->active_log_fd >= 0 && h->active_log_seq > 0u) {
        char active_name[64];
        snprintf(active_name, sizeof(active_name), "log-%llu.adml", (unsigned long long)h->active_log_seq);
        if (strcmp(fname, active_name) == 0) {
            *out_fd = h->active_log_fd;
            return ADM_OK;
        }
    }
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        if (h->cache[i].used && strcmp(h->cache[i].name, fname) == 0) {
            if (for_write && !h->cache[i].writable) {
                int nfd = openat(h->ed_fd, fname, O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600);
                if (nfd < 0) {
                    if (errno == ENOENT) {
                        return ADM_ERR_NOT_FOUND;
                    }
                    if (errno == ELOOP) {
                        return ADM_ERR_CORRUPT;
                    }
                    return errno_to_write_status(errno);
                }
                struct stat nst;
                if (fstat(nfd, &nst) < 0 || !S_ISREG(nst.st_mode)) {
                    close(nfd);
                    return ADM_ERR_CORRUPT;
                }
                close(h->cache[i].fd);
                h->cache[i].fd = nfd;
                h->cache[i].writable = true;
            }
            h->cache[i].lru_tick = ++h->lru_clock;
            *out_fd = h->cache[i].fd;
            if (out_slot != NULL) {
                *out_slot = &h->cache[i];
            }
            return ADM_OK;
        }
    }
    /* Find free slot or evict LRU. */
    size_t victim = ADM_HANDLE_CACHE_CAP;
    uint64_t oldest = UINT64_MAX;
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        if (!h->cache[i].used) {
            victim = i;
            break;
        }
        if (h->cache[i].lru_tick < oldest) {
            oldest = h->cache[i].lru_tick;
            victim = i;
        }
    }
    if (h->cache[victim].used) {
        AdmStatus est = cache_evict_slot(h, victim);
        if (est != ADM_OK) {
            return est;
        }
    }
    int flags = (for_write ? O_RDWR : O_RDONLY) | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK;
    bool created_now = false;
    int fd = -1;
    if (create_if_missing) {
        struct stat st;
        if (fstatat(h->ed_fd, fname, &st, AT_SYMLINK_NOFOLLOW) < 0 && errno == ENOENT) {
            created_now = true;
        }
        flags |= O_CREAT;
    }
    fd = openat(h->ed_fd, fname, flags, 0600);
    if (fd < 0) {
        if (errno == ENOENT) {
            return ADM_ERR_NOT_FOUND;
        }
        if (errno == ELOOP) {
            return ADM_ERR_CORRUPT;
        }
        return errno_to_write_status(errno);
    }
    {
        struct stat fst;
        if (fstat(fd, &fst) < 0 || !S_ISREG(fst.st_mode)) {
            close(fd);
            return ADM_ERR_CORRUPT;
        }
    }
    if (created_now) {
        h->dir_dirty = true;
    }
    h->cache[victim].used = true;
    h->cache[victim].fd = fd;
    h->cache[victim].writable = for_write;
    h->cache[victim].dirty = false;
    h->cache[victim].lru_tick = ++h->lru_clock;
    strncpy(h->cache[victim].name, fname, sizeof(h->cache[victim].name) - 1u);
    h->cache[victim].name[sizeof(h->cache[victim].name) - 1u] = '\0';
    *out_fd = fd;
    if (out_slot != NULL) {
        *out_slot = &h->cache[victim];
    }
    return ADM_OK;
}

AdmStatus adm_store_handle_read_file(AdmStoreHandle *h, const char *fname, uint64_t off,
                                     uint8_t *buf, size_t len, size_t *out_read) {
    if (h == NULL || fname == NULL || !adm_engine_file_name_valid(fname) || (buf == NULL && len > 0u) ||
        !check_io_span(off, len)) {
        return ADM_ERR_BAD_ARG;
    }
    int fd = -1;
    AdmStatus st = cache_get_fd(h, fname, false, false, &fd, NULL);
    if (st != ADM_OK) {
        return st;
    }
    int rerr = 0;
    if (pread_all(fd, buf, len, off, out_read, &rerr) < 0) {
        return ADM_ERR_IO;
    }
    return ADM_OK;
}

/* Single-open bounded read for small immutable/read-only open files: 1 openat + 1 fstat + 1 pread + close,
 * skipping redundant fstatat and LRU cache insertion. If file size > cap (but <= max_bytes), sets *out_size
 * and returns ADM_ERR_CAPACITY_EXCEEDED so caller falls back to full heap/chunked load with exact size known. */
AdmStatus adm_store_handle_read_small_ro(AdmStoreHandle *h, const char *fname, uint64_t max_bytes,
                                         uint8_t *buf, size_t cap, uint64_t *out_size, size_t *out_read) {
    if (h == NULL || h->ed_fd < 0 || fname == NULL || !adm_engine_file_name_valid(fname) ||
        (buf == NULL && cap > 0u) || out_size == NULL || out_read == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    *out_size = 0u;
    *out_read = 0u;
    if (h->store != NULL && h->store->faults.fail_op != ADM_FAULT_NONE) {
        return ADM_ERR_BUSY;
    }
    int fd = openat(h->ed_fd, fname, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0) {
        if (errno == ENOENT) return ADM_ERR_NOT_FOUND;
        if (errno == ELOOP || errno == ENXIO || errno == EISDIR) return ADM_ERR_CORRUPT;
        return ADM_ERR_IO;
    }
    /* Fast read for small regular files (genesis.adms, small logs): pread_all loops to true EOF (n == 0),
     * rejecting dirs (EISDIR) and FIFOs/pipes/sockets (ESPIPE) and never truncating on short pread! */
    if (cap >= 64u && max_bytes >= (uint64_t)cap) {
        size_t fg = 0u;
        int fe = 0;
        if (pread_all(fd, buf, cap, 0u, &fg, &fe) < 0) {
            close(fd);
            return (fe == EISDIR || fe == ESPIPE) ? ADM_ERR_CORRUPT : ADM_ERR_IO;
        }
        if (fg > 0u && fg < cap) {
            close(fd);
            *out_size = (uint64_t)fg;
            *out_read = fg;
            return ADM_OK;
        }
    }
    struct stat st;
    if (fstat(fd, &st) < 0) {
        close(fd);
        return ADM_ERR_IO;
    }
    if (!S_ISREG(st.st_mode) || st.st_size < 0 || (uint64_t)st.st_size > max_bytes) {
        close(fd);
        return ADM_ERR_CORRUPT;
    }
    uint64_t fsz = (uint64_t)st.st_size;
    *out_size = fsz;
    if (fsz > (uint64_t)cap) {
        close(fd);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    if (fsz > 0u) {
        int rerr = 0;
        if (pread_all(fd, buf, (size_t)fsz, 0u, out_read, &rerr) < 0) {
            close(fd);
            return ADM_ERR_IO;
        }
    }
    close(fd);
    return ADM_OK;
}

#ifdef ADM_ENABLE_TEST_HOOKS
static _Atomic uint64_t g_adm_madv_normal_calls = 0u;
static _Atomic uint64_t g_adm_madv_random_calls = 0u;
static _Atomic uint64_t g_adm_madv_willneed_calls = 0u;

void adm_test_reset_madv_counts(void) {
    atomic_store_explicit(&g_adm_madv_normal_calls, 0u, memory_order_relaxed);
    atomic_store_explicit(&g_adm_madv_random_calls, 0u, memory_order_relaxed);
    atomic_store_explicit(&g_adm_madv_willneed_calls, 0u, memory_order_relaxed);
}

void adm_test_get_madv_counts(uint64_t *normal_out, uint64_t *random_out, uint64_t *willneed_out) {
    if (normal_out != NULL) *normal_out = atomic_load_explicit(&g_adm_madv_normal_calls, memory_order_relaxed);
    if (random_out != NULL) *random_out = atomic_load_explicit(&g_adm_madv_random_calls, memory_order_relaxed);
    if (willneed_out != NULL) *willneed_out = atomic_load_explicit(&g_adm_madv_willneed_calls, memory_order_relaxed);
}
#endif

AdmStatus adm_store_handle_mmap_segment(AdmStoreHandle *h, const char *fname, uint64_t expected_len,
                                        int seg_kind, void **out_base, size_t *out_len) {
    if (h == NULL || h->ed_fd < 0 || fname == NULL || out_base == NULL || out_len == NULL ||
        !adm_engine_file_name_valid(fname)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_base = NULL;
    *out_len = 0u;
    int base_kind = seg_kind & 0xFF;
    bool allow_v2_cap = ((seg_kind & ADM_MMAP_FLAG_V2_CAP) != 0) && (base_kind == ADM_SEG_KIND_ROWS);
    bool use_random = ((seg_kind & ADM_MMAP_FLAG_RANDOM) != 0);
    uint64_t max_bytes = allow_v2_cap ? (uint64_t)ADM_ADMS_V2_MAX_FILE_BYTES : (uint64_t)ADM_ADMS_MAX_FILE_BYTES;
    if (expected_len < ADM_ADMS_MIN_BYTES || expected_len > max_bytes) {
        return ADM_ERR_CORRUPT;
    }
    /* Account for 1 transient FD against the 23-FD budget (6 pinned + 16 LRU + 1 transient). */
    if (adm_store_handle_open_fd_count(h) >= 23u) {
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    int fd = openat(h->ed_fd, fname, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0) {
        if (errno == ENOENT) {
            return ADM_ERR_NOT_FOUND;
        }
        if (errno == ELOOP || errno == ENXIO) {
            return ADM_ERR_CORRUPT;
        }
        return ADM_ERR_IO;
    }
    struct stat st;
    if (fstat(fd, &st) < 0) {
        (void)close(fd);
        return ADM_ERR_IO;
    }
    if (!S_ISREG(st.st_mode) || st.st_size < (off_t)ADM_ADMS_MIN_BYTES ||
        (uint64_t)st.st_size > max_bytes || (uint64_t)st.st_size != expected_len) {
        (void)close(fd);
        return ADM_ERR_CORRUPT;
    }
    size_t map_len = (size_t)st.st_size;
    void *base = mmap(NULL, map_len, PROT_READ, MAP_PRIVATE, fd, 0);
    int saved_errno = errno;
    /* Close fd immediately so mapped segments retain 0 FDs against the 23-FD budget. */
    (void)close(fd);
    if (base == MAP_FAILED) {
        return (saved_errno == ENOMEM) ? ADM_ERR_CAPACITY_EXCEEDED : ADM_ERR_IO;
    }
#if defined(MADV_RANDOM) && defined(MADV_NORMAL)
    /* MADV_NORMAL is already the kernel default for fresh mappings; only issue madvise when MADV_RANDOM is requested. */
    if (use_random) {
        (void)madvise(base, map_len, MADV_RANDOM);
    }
#ifdef ADM_ENABLE_TEST_HOOKS
    if (use_random) {
        atomic_fetch_add_explicit(&g_adm_madv_random_calls, 1u, memory_order_relaxed);
    } else {
        atomic_fetch_add_explicit(&g_adm_madv_normal_calls, 1u, memory_order_relaxed);
    }
#endif
#else
    (void)use_random;
#endif
    *out_base = base;
    *out_len = map_len;
    return ADM_OK;
}

void adm_store_handle_discard_premmap(AdmStoreHandle *h) {
    if (h != NULL && h->premmap_base != NULL) {
        (void)munmap(h->premmap_base, h->premmap_len);
        h->premmap_base = NULL;
        h->premmap_len = 0u;
        h->premmap_name[0] = '\0';
        h->premmap_adaptive_random = false;
    }
}

AdmStatus adm_store_handle_take_premmap(AdmStoreHandle *h, const char *fname, uint64_t expected_len,
                                        int seg_kind, void **out_base, size_t *out_len,
                                        bool *out_adaptive_random) {
    if (out_adaptive_random != NULL) *out_adaptive_random = false;
    if (h != NULL && fname != NULL && out_base != NULL && out_len != NULL &&
        h->premmap_base != NULL && strcmp(h->premmap_name, fname) == 0 &&
        (uint64_t)h->premmap_len == expected_len && (seg_kind & ADM_MMAP_FLAG_RANDOM) == 0) {
        int base_kind = seg_kind & 0xFF;
        bool allow_v2_cap = ((seg_kind & ADM_MMAP_FLAG_V2_CAP) != 0) && (base_kind == ADM_SEG_KIND_ROWS);
        uint64_t max_bytes = allow_v2_cap ? (uint64_t)ADM_ADMS_V2_MAX_FILE_BYTES : (uint64_t)ADM_ADMS_MAX_FILE_BYTES;
        if (expected_len >= ADM_ADMS_MIN_BYTES && expected_len <= max_bytes) {
            bool was_ar = h->premmap_adaptive_random;
            *out_base = h->premmap_base;
            *out_len = h->premmap_len;
            if (out_adaptive_random != NULL) *out_adaptive_random = was_ar;
            h->premmap_base = NULL;
            h->premmap_len = 0u;
            h->premmap_name[0] = '\0';
            h->premmap_adaptive_random = false;
#if defined(MADV_RANDOM) && defined(MADV_NORMAL) && defined(ADM_ENABLE_TEST_HOOKS)
            if (was_ar) {
                atomic_fetch_add_explicit(&g_adm_madv_random_calls, 1u, memory_order_relaxed);
            } else {
                atomic_fetch_add_explicit(&g_adm_madv_normal_calls, 1u, memory_order_relaxed);
            }
#endif
            return ADM_OK;
        }
    }
    adm_store_handle_discard_premmap(h);
    return adm_store_handle_mmap_segment(h, fname, expected_len, seg_kind, out_base, out_len);
}

AdmStatus adm_store_handle_file_size(AdmStoreHandle *h, const char *fname, uint64_t *out_size) {
    if (h == NULL || fname == NULL || out_size == NULL || !adm_engine_file_name_valid(fname)) {
        return ADM_ERR_BAD_ARG;
    }
    struct stat st;
    if (fstatat(h->ed_fd, fname, &st, AT_SYMLINK_NOFOLLOW) < 0) {
        return (errno == ENOENT) ? ADM_ERR_NOT_FOUND : ADM_ERR_IO;
    }
    if (!S_ISREG(st.st_mode)) {
        return ADM_ERR_CORRUPT;
    }
    *out_size = (uint64_t)st.st_size;
    return ADM_OK;
}

AdmStatus adm_store_handle_write_file(AdmStoreHandle *h, const char *fname, uint64_t off,
                                      const uint8_t *buf, size_t len, bool create_if_missing) {
    if (h == NULL || fname == NULL || !adm_engine_file_name_valid(fname) || (buf == NULL && len > 0u) ||
        !check_io_span(off, len)) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->poisoned) {
        return ADM_ERR_POISONED;
    }
    if (!h->writable) {
        return ADM_ERR_DURABILITY_DEGRADED;
    }
    int fd = -1;
    AdmCacheSlot *slot = NULL;
    AdmStatus st = cache_get_fd(h, fname, true, create_if_missing, &fd, &slot);
    if (st != ADM_OK) {
        return st;
    }
    early_flush_retire(h, fname);
    int werr = 0;
    if (pwrite_all(h->store, fd, fname, buf, len, off, &werr) < 0) {
        h->poisoned = true;
        return errno_to_write_status(werr);
    }
    if (slot != NULL) {
        slot->dirty = true;
    }
    return ADM_OK;
}

static AdmLogLedger *find_log_ledger(AdmStoreHandle *h, uint64_t log_seq) {
    for (size_t i = 0; i < ADM_MAX_LOGS; i++) {
        if (h->logs[i].active && h->logs[i].log_seq == log_seq) {
            return &h->logs[i];
        }
    }
    return NULL;
}

static AdmLogLedger *alloc_log_ledger(AdmStoreHandle *h, uint64_t log_seq, uint64_t init_off) {
    AdmLogLedger *existing = find_log_ledger(h, log_seq);
    if (existing != NULL) {
        return existing;
    }
    for (size_t i = 0; i < ADM_MAX_LOGS; i++) {
        if (!h->logs[i].active) {
            h->logs[i].active = true;
            h->logs[i].log_seq = log_seq;
            h->logs[i].end_offset = init_off;
            h->logs[i].appended_lsn = 0u;
            h->logs[i].flushed_lsn = 0u;
            return &h->logs[i];
        }
    }
    /* Reuse a fully-flushed inactive ledger slot when rotating past ADM_MAX_LOGS. */
    for (size_t i = 0; i < ADM_MAX_LOGS; i++) {
        if (h->logs[i].active && h->logs[i].log_seq != h->active_log_seq &&
            h->logs[i].flushed_lsn >= h->logs[i].appended_lsn) {
            h->logs[i].log_seq = log_seq;
            h->logs[i].end_offset = init_off;
            h->logs[i].appended_lsn = 0u;
            h->logs[i].flushed_lsn = 0u;
            return &h->logs[i];
        }
    }
    return NULL;
}

static void close_lru_slot_by_name(AdmStoreHandle *h, const char *fname) {
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        if (h->cache[i].used && strcmp(h->cache[i].name, fname) == 0) {
            close(h->cache[i].fd);
            h->cache[i].fd = -1;
            h->cache[i].used = false;
            h->cache[i].writable = false;
            h->cache[i].dirty = false;
            h->cache[i].name[0] = '\0';
        }
    }
}

/* Pin ONLY the active log FD (H5); close previous active log on rotation so total FDs stay <= 23. */
static AdmStatus activate_log_fd(AdmStoreHandle *h, uint64_t log_seq, bool create_if_missing,
                                 AdmLogLedger **out_lg) {
    char fname[64];
    snprintf(fname, sizeof(fname), "log-%llu.adml", (unsigned long long)log_seq);

    if (h->active_log_fd >= 0 && h->active_log_seq == log_seq) {
        struct stat lst;
        uint64_t sz = (fstat(h->active_log_fd, &lst) == 0) ? (uint64_t)lst.st_size : 0u;
        AdmLogLedger *lg = alloc_log_ledger(h, log_seq, sz);
        if (lg == NULL) {
            return ADM_ERR_CAPACITY_EXCEEDED;
        }
        *out_lg = lg;
        return ADM_OK;
    }

    int flags = O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK | (create_if_missing ? O_CREAT : 0);
    bool created_now = false;
    if (create_if_missing) {
        struct stat st;
        if (fstatat(h->ed_fd, fname, &st, AT_SYMLINK_NOFOLLOW) < 0 && errno == ENOENT) {
            created_now = true;
        }
    }
    int fd = openat(h->ed_fd, fname, flags, 0600);
    if (fd < 0) {
        if (errno == ENOENT) {
            return ADM_ERR_NOT_FOUND;
        }
        if (errno == ELOOP || errno == EISDIR) {
            return ADM_ERR_CORRUPT;
        }
        return errno_to_write_status(errno);
    }
    struct stat lst;
    if (fstat(fd, &lst) < 0 || !S_ISREG(lst.st_mode)) {
        close(fd);
        return ADM_ERR_CORRUPT;
    }
    uint64_t sz = (uint64_t)lst.st_size;
    AdmLogLedger *lg = alloc_log_ledger(h, log_seq, sz);
    if (lg == NULL) {
        close(fd);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }
    if (created_now) {
        h->dir_dirty = true;
    }
    /* Close previous active log FD and any cached LRU FD only after the new log FD & ledger are ready. */
    close_lru_slot_by_name(h, fname);
    if (h->active_log_fd >= 0) {
        close(h->active_log_fd);
    }
    h->active_log_fd = fd;
    h->active_log_seq = log_seq;
    *out_lg = lg;
    return ADM_OK;
}

AdmStatus adm_store_handle_append_log(AdmStoreHandle *h, uint64_t log_seq, uint64_t lsn,
                                      const uint8_t *frame, size_t frame_len) {
    if (h == NULL || log_seq == 0u || log_seq > ADM_U60_MAX || lsn > ADM_U60_MAX ||
        frame == NULL || frame_len == 0u) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->poisoned) {
        return ADM_ERR_POISONED;
    }
    if (!h->writable) {
        return ADM_ERR_DURABILITY_DEGRADED;
    }
    AdmLogLedger *lg = NULL;
    AdmStatus st = activate_log_fd(h, log_seq, true, &lg);
    if (st != ADM_OK) {
        return st;
    }
    if (!check_io_span(lg->end_offset, frame_len)) {
        return ADM_ERR_BAD_ARG;
    }
    char fname[64];
    snprintf(fname, sizeof(fname), "log-%llu.adml", (unsigned long long)log_seq);
    int werr = 0;
    if (pwrite_all(h->store, h->active_log_fd, fname, frame, frame_len, lg->end_offset, &werr) < 0) {
        h->poisoned = true;
        return errno_to_write_status(werr);
    }
    lg->end_offset += (uint64_t)frame_len;
    if (lsn > lg->appended_lsn) {
        lg->appended_lsn = lsn;
    }
    return ADM_OK;
}

AdmStatus adm_store_handle_flush_log(AdmStoreHandle *h, uint64_t log_seq, uint64_t *out_flushed_lsn) {
    if (h == NULL || log_seq == 0u || log_seq > ADM_U60_MAX) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->poisoned) {
        return ADM_ERR_POISONED;
    }
    AdmLogLedger *lg = find_log_ledger(h, log_seq);
    char fname[64];
    snprintf(fname, sizeof(fname), "log-%llu.adml", (unsigned long long)log_seq);
    bool is_active = (h->active_log_fd >= 0 && h->active_log_seq == log_seq);
    int fd = -1;
    bool transient_fd = false;

    if (is_active) {
        fd = h->active_log_fd;
        if (lg == NULL) {
            struct stat lst;
            uint64_t sz = (fstat(fd, &lst) == 0) ? (uint64_t)lst.st_size : 0u;
            lg = alloc_log_ledger(h, log_seq, sz);
        }
    } else {
        /* Inactive log: open transiently (at most +1 FD, closed before return -> strictly <= 23 FDs). */
        fd = openat(h->ed_fd, fname, O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
        if (fd < 0) {
            return (errno == ENOENT) ? ADM_ERR_NOT_FOUND : ADM_ERR_PERSIST_FAILED;
        }
        struct stat lst;
        if (fstat(fd, &lst) < 0 || !S_ISREG(lst.st_mode)) {
            close(fd);
            return ADM_ERR_CORRUPT;
        }
        transient_fd = true;
        if (lg == NULL) {
            uint64_t sz = (uint64_t)lst.st_size;
            lg = alloc_log_ledger(h, log_seq, sz);
        }
    }

    uint64_t target_lsn = (lg != NULL) ? lg->appended_lsn : 0u;
    if (h->dur_mode != ADM_DUR_MODE_NONE) {
        if (flush_file_fd(h->store, fd, fname, NULL) < 0) {
            if (transient_fd) {
                close(fd);
            }
            h->poisoned = true;
            record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
            return ADM_ERR_PERSIST_FAILED;
        }
        if (h->dir_dirty) {
            if (flush_dir_fd(h->store, h->ed_fd, "edition-dir-dirty", NULL) < 0) {
                if (transient_fd) {
                    close(fd);
                }
                h->poisoned = true;
                record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
                return ADM_ERR_PERSIST_FAILED;
            }
            h->dir_dirty = false;
        }
    }
    if (transient_fd) {
        close(fd);
    }
    if (lg != NULL) {
        lg->flushed_lsn = target_lsn;
    }
    if (out_flushed_lsn != NULL) {
        *out_flushed_lsn = target_lsn;
    }
    return ADM_OK;
}

AdmStatus adm_store_handle_flush_file(AdmStoreHandle *h, const char *fname) {
    if (h == NULL || fname == NULL || !adm_engine_file_name_valid(fname)) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->poisoned) {
        return ADM_ERR_POISONED;
    }
    if (h->dur_mode == ADM_DUR_MODE_NONE) {
        early_flush_retire(h, fname);
        return ADM_OK;
    }
    /* If already early-flushed with no subsequent writes, retire entry without syscall (section 3.3). */
    if (early_flush_consume(h, fname)) {
        if (h->dir_dirty) {
            if (flush_dir_fd(h->store, h->ed_fd, "edition-dir-dirty", NULL) < 0) {
                h->poisoned = true;
                record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
                return ADM_ERR_PERSIST_FAILED;
            }
            h->dir_dirty = false;
        }
        return ADM_OK;
    }
    int fd = -1;
    AdmCacheSlot *slot = NULL;
    AdmStatus st = cache_get_fd(h, fname, false, false, &fd, &slot);
    if (st != ADM_OK) {
        return st;
    }
    if (flush_file_fd(h->store, fd, fname, NULL) < 0) {
        h->poisoned = true;
        record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
        return ADM_ERR_PERSIST_FAILED;
    }
    if (slot != NULL) {
        slot->dirty = false;
    }
    if (h->dir_dirty) {
        if (flush_dir_fd(h->store, h->ed_fd, "edition-dir-dirty", NULL) < 0) {
            h->poisoned = true;
            record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
            return ADM_ERR_PERSIST_FAILED;
        }
        h->dir_dirty = false;
    }
    return ADM_OK;
}

AdmStatus adm_store_handle_close_file(AdmStoreHandle *h, const char *fname) {
    if (h == NULL || fname == NULL || !adm_engine_file_name_valid(fname)) {
        return ADM_ERR_BAD_ARG;
    }
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        if (h->cache[i].used && strcmp(h->cache[i].name, fname) == 0) {
            if (h->cache[i].fd >= 0) {
                (void)close(h->cache[i].fd);
            }
            h->cache[i].used = false;
            h->cache[i].fd = -1;
            h->cache[i].writable = false;
            h->cache[i].dirty = false;
            h->cache[i].name[0] = '\0';
        }
    }
    early_flush_retire(h, fname);
    return ADM_OK;
}

AdmStatus adm_store_handle_write_manifest_slot(AdmStoreHandle *h, int slot_idx,
                                               const uint8_t *slot_bytes, size_t len) {
    if (h == NULL || (slot_idx != 0 && slot_idx != 1) || slot_bytes == NULL || len != ADM_ADMN_SLOT_BYTES) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->poisoned) {
        return ADM_ERR_POISONED;
    }
    if (!h->writable) {
        return ADM_ERR_DURABILITY_DEGRADED;
    }
    int fd = (slot_idx == 0) ? h->m0_fd : h->m1_fd;
    const char *fname = (slot_idx == 0) ? "manifest.0" : "manifest.1";
    if (fd < 0) {
        if (h->ed_fd < 0) {
            return ADM_ERR_IO;
        }
        int nfd = openat(h->ed_fd, fname, O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600);
        if (nfd < 0) {
            if (errno == ELOOP || errno == EISDIR || errno == EEXIST) {
                return ADM_ERR_CORRUPT;
            }
            return errno_to_write_status(errno);
        }
        struct stat mst;
        if (fstat(nfd, &mst) != 0 || !S_ISREG(mst.st_mode)) {
            close(nfd);
            return ADM_ERR_CORRUPT;
        }
        if (slot_idx == 0) {
            h->m0_fd = nfd;
        } else {
            h->m1_fd = nfd;
        }
        h->dir_dirty = true;
        fd = nfd;
    }
    int werr = 0;
    if (pwrite_all(h->store, fd, fname, slot_bytes, len, 0u, &werr) < 0) {
        h->poisoned = true;
        return errno_to_write_status(werr);
    }
    struct stat mst;
    if (fstat(fd, &mst) != 0 || (uint64_t)mst.st_size != ADM_ADMN_SLOT_BYTES) {
        int tr_rc = 0;
        do {
            tr_rc = ftruncate(fd, (off_t)ADM_ADMN_SLOT_BYTES);
        } while (tr_rc < 0 && errno == EINTR);
        if (tr_rc < 0) {
            int terr = errno;
            h->poisoned = true;
            return errno_to_write_status(terr);
        }
    }
    if (h->dur_mode != ADM_DUR_MODE_NONE) {
        if (flush_file_fd(h->store, fd, fname, NULL) < 0) {
            h->poisoned = true;
            record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
            return ADM_ERR_PERSIST_FAILED;
        }
        if (h->dir_dirty) {
            if (flush_dir_fd(h->store, h->ed_fd, "edition-dir-dirty", NULL) < 0) {
                h->poisoned = true;
                record_data_quarantine(h->store, h->ed_fd, h->enc_name, h->ed_id);
                return ADM_ERR_PERSIST_FAILED;
            }
            h->dir_dirty = false;
        }
    }
    return ADM_OK;
}

void adm_store_handle_set_active_log(AdmStoreHandle *h, uint64_t log_seq) {
    if (h == NULL || log_seq == 0u) {
        return;
    }
    if (h->active_log_fd >= 0 && h->active_log_seq != log_seq) {
        (void)close(h->active_log_fd);
        h->active_log_fd = -1;
    }
    h->active_log_seq = log_seq;
}

AdmStatus adm_store_handle_delete_file(AdmStoreHandle *h, const char *fname) {
    if (h == NULL || fname == NULL || !adm_engine_file_name_valid(fname)) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->poisoned) {
        return ADM_ERR_POISONED;
    }
    if (!h->writable || !h->mutation_prepared) {
        return ADM_ERR_DURABILITY_DEGRADED;
    }
    /* Refuse deleting pinned manifests, genesis, or the currently active log (H3). */
    if (strcmp(fname, "manifest.0") == 0 || strcmp(fname, "manifest.1") == 0 ||
        strcmp(fname, "genesis.adms") == 0) {
        return ADM_ERR_BAD_ARG;
    }
    if (h->active_log_seq > 0u) {
        char active_name[64];
        snprintf(active_name, sizeof(active_name), "log-%llu.adml", (unsigned long long)h->active_log_seq);
        if (strcmp(fname, active_name) == 0) {
            return ADM_ERR_BAD_ARG;
        }
    }
    /* Close cached handle & retire any matching inactive log ledger before type-checked unlink. */
    close_lru_slot_by_name(h, fname);
    early_flush_retire(h, fname);
    if (strncmp(fname, "log-", 4u) == 0) {
        for (size_t i = 0; i < ADM_MAX_LOGS; i++) {
            if (h->logs[i].active) {
                char lname[64];
                snprintf(lname, sizeof(lname), "log-%llu.adml", (unsigned long long)h->logs[i].log_seq);
                if (strcmp(fname, lname) == 0) {
                    h->logs[i].active = false;
                }
            }
        }
    }
    return safe_unlinkat(h->store, h->ed_fd, fname, false, NULL);
}

AdmStatus adm_store_handle_list_engine_files(AdmStoreHandle *h, char names[][64], size_t cap, size_t *out_count) {
    if (h == NULL || out_count == NULL || (names == NULL && cap > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    *out_count = 0u;
    if (h->cached_eng_valid) {
        h->cached_eng_valid = false;
        if (h->cached_eng_cnt <= cap) {
            for (size_t i = 0u; i < h->cached_eng_cnt; i++) {
                memcpy(names[i], h->cached_eng_files[i], 64u);
            }
            *out_count = h->cached_eng_cnt;
            return ADM_OK;
        }
    }
#if defined(__linux__) && defined(SYS_getdents64)
    if (lseek(h->ed_fd, 0, SEEK_SET) == (off_t)-1) {
        return ADM_ERR_IO;
    }
    uint8_t dbuf[4096];
    for (;;) {
        long nread = syscall(SYS_getdents64, h->ed_fd, dbuf, (size_t)sizeof(dbuf));
        if (nread < 0) {
            if (errno == EINTR) continue;
            return ADM_ERR_IO;
        }
        if (nread == 0) break;
        size_t pos = 0u;
        while (pos + 19u <= (size_t)nread) {
            uint16_t reclen = 0u;
            memcpy(&reclen, dbuf + pos + 16u, sizeof(reclen));
            if (reclen <= 19u || pos + (size_t)reclen > (size_t)nread) break;
            const char *dname = (const char *)(dbuf + pos + 19u);
            if (memchr(dname, '\0', (size_t)reclen - 19u) == NULL) break;
            if (adm_engine_file_name_valid(dname)) {
                if (*out_count >= cap) return ADM_ERR_CAPACITY_EXCEEDED;
                size_t dn = strlen(dname);
                if (dn >= 64u) dn = 63u;
                memcpy(names[*out_count], dname, dn);
                names[*out_count][dn] = '\0';
                (*out_count)++;
            }
            pos += (size_t)reclen;
        }
    }
    return ADM_OK;
#else
    int dupfd = dup(h->ed_fd);
    if (dupfd < 0) {
        return ADM_ERR_IO;
    }
    DIR *dir = fdopendir(dupfd);
    if (dir == NULL) {
        close(dupfd);
        return ADM_ERR_IO;
    }
    rewinddir(dir);
    struct dirent *de;
    while ((de = readdir(dir)) != NULL) {
        if (adm_engine_file_name_valid(de->d_name)) {
            if (*out_count >= cap) {
                closedir(dir);
                return ADM_ERR_CAPACITY_EXCEEDED;
            }
            size_t dn = strlen(de->d_name);
            if (dn >= 64u) {
                dn = 63u;
            }
            memcpy(names[*out_count], de->d_name, dn);
            names[*out_count][dn] = '\0';
            (*out_count)++;
        }
    }
    closedir(dir);
    return ADM_OK;
#endif
}

uint32_t adm_store_handle_open_fd_count(const AdmStoreHandle *h) {
    if (h == NULL) {
        return 0u;
    }
    uint32_t n = 0u;
    if (h->root_fd >= 0) n++;
    if (h->name_fd >= 0) n++;
    if (h->ed_fd >= 0) n++;
    if (h->m0_fd >= 0) n++;
    if (h->m1_fd >= 0) n++;
    if (h->active_log_fd >= 0) n++;
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        if (h->cache[i].used && h->cache[i].fd >= 0) {
            n++;
        }
    }
    return n;
}

void adm_store_handle_close(AdmStoreHandle *h) {
    if (h == NULL) {
        return;
    }
    for (size_t i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        if (h->cache[i].used && h->cache[i].fd >= 0) {
            close(h->cache[i].fd);
            h->cache[i].fd = -1;
            h->cache[i].used = false;
        }
    }
    for (size_t i = 0; i < ADM_MAX_LOGS; i++) {
        h->logs[i].active = false;
    }
    if (h->active_log_fd >= 0) {
        close(h->active_log_fd);
        h->active_log_fd = -1;
    }
    h->active_log_seq = 0u;
    if (h->m0_fd >= 0) {
        close(h->m0_fd);
        h->m0_fd = -1;
    }
    if (h->m1_fd >= 0) {
        close(h->m1_fd);
        h->m1_fd = -1;
    }
    if (h->ed_fd >= 0) {
        close(h->ed_fd);
        h->ed_fd = -1;
    }
    if (h->name_fd >= 0) {
        close(h->name_fd); /* Releases flock. */
        h->name_fd = -1;
    }
    if (h->root_fd >= 0) {
        close(h->root_fd);
        h->root_fd = -1;
    }
    adm_store_handle_discard_premmap(h);
    free(h->early_flushed);
    h->early_flushed = NULL;
    if (h->cached_m0 != NULL) {
        adm_store_release_slot_buf(h->store, h->cached_m0);
        h->cached_m0 = NULL;
    }
    h->cached_m0_len = 0u;
    if (h->cached_m1 != NULL) {
        adm_store_release_slot_buf(h->store, h->cached_m1);
        h->cached_m1 = NULL;
    }
    h->cached_m1_len = 0u;
    if (h->lock_held && h->store != NULL) {
        inproc_lock_release(h->store, h->enc_name);
        h->lock_held = false;
    }
}

/* --------------------------------------------------------------------------
 * S9 Destruction (section 5.3)
 * -------------------------------------------------------------------------- */

static uint8_t max_dur_class(uint8_t a, uint8_t b) {
    return (a > b) ? a : b;
}

AdmStatus adm_store_destroy_name(AdmStore *store, const char *raw_name) {
    if (store == NULL || raw_name == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    AdmStatus st = adm_encode_name(raw_name, enc_name, sizeof(enc_name));
    if (st != ADM_OK) {
        return st;
    }
    st = inproc_lock_acquire(store, enc_name);
    if (st != ADM_OK) {
        return st;
    }
    int root_fd = -1;
    int name_fd = -1;
    st = open_root_dir_nofollow(store, false, &root_fd);
    if (st == ADM_ERR_NOT_FOUND) {
        st = ADM_OK;
        goto out;
    }
    if (st != ADM_OK) {
        goto out;
    }
    struct stat nst;
    if (fstatat(root_fd, enc_name, &nst, AT_SYMLINK_NOFOLLOW) < 0) {
        st = (errno == ENOENT) ? ADM_OK : ADM_ERR_PERSIST_FAILED;
        goto out;
    }
    if (!S_ISDIR(nst.st_mode)) {
        st = ADM_ERR_CORRUPT;
        goto out;
    }
    name_fd = openat(root_fd, enc_name, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (name_fd < 0) {
        st = (errno == ENOTDIR || errno == ELOOP) ? ADM_ERR_CORRUPT : ADM_ERR_PERSIST_FAILED;
        goto out;
    }
    st = flock_dir_nb(name_fd);
    if (st != ADM_OK) {
        goto out;
    }

    char ed_dirs[64][ADM_EDITION_DIR_BYTES + 1];
    size_t ed_cnt = 0;
    st = list_edition_dirs(store, name_fd, ed_dirs, 64u, &ed_cnt);
    if (st != ADM_OK) {
        goto out;
    }
    if (ed_cnt == 0u) {
        st = ADM_OK;
        goto out;
    }
    /* Refuse destruction if any edition under this name is unmap-quarantined (Sol #4, under name lock + flock). */
    for (size_t i = 0; i < ed_cnt; i++) {
        const char *eid = (strncmp(ed_dirs[i], "ed-", 3u) == 0) ? (ed_dirs[i] + 3u) : ed_dirs[i];
        if (adm_store_is_unmap_quarantined(store, enc_name, eid)) {
            st = ADM_ERR_IO;
            goto out;
        }
    }

    AdmEdClass classes[64];
    uint8_t req_mode[64];
    uint8_t req_cls[64];
    bool need_class_check[64];
    bool is_fresh_intent[64];
    bool any_needs_class = false;
    bool any_unreadable_destroying = false;

    for (size_t i = 0; i < ed_cnt; i++) {
        req_mode[i] = ADM_DUR_MODE_NONE;
        req_cls[i] = ADM_DUR_CLASS_NONE;
        need_class_check[i] = false;
        is_fresh_intent[i] = false;
        st = adm_store_classify_edition(store, name_fd, enc_name, ed_dirs[i], &classes[i]);
        if (st != ADM_OK) {
            goto out;
        }
        const AdmEdClass *ed = &classes[i];
        if (ed->state == ADM_ED_GARBAGE) {
            continue;
        }
        if (ed->state == ADM_ED_DESTROYING) {
            req_mode[i] = ed->destroy_rec.mode;
            req_cls[i] = ed->destroy_rec.cls;
            if (req_mode[i] != ADM_DUR_MODE_NONE) {
                need_class_check[i] = true;
                any_needs_class = true;
            }
        } else if (ed->destroying_unreadable) {
            any_unreadable_destroying = true;
        } else {
            /* Fresh destruction: slot header gate + S9 no-valid-slot fallback (section 5.3 step 2). */
            bool s0v = ed->slot0_valid, s1v = ed->slot1_valid;
            bool s0u = ed->slot0_unreadable, s1u = ed->slot1_unreadable;
            if (!s0u && !s1u && !s0v && !s1v) {
                /* No-valid-slot fallback. */
                bool says_none = (ed->has_created && ed->created_rec.mode == ADM_DUR_MODE_NONE &&
                                  !(ed->has_stable && ed->stable_rec.mode != ADM_DUR_MODE_NONE)) ||
                                 (ed->has_stable && ed->stable_rec.mode == ADM_DUR_MODE_NONE &&
                                  !(ed->has_created && ed->created_rec.mode != ADM_DUR_MODE_NONE));
                if (says_none) {
                    req_mode[i] = ADM_DUR_MODE_NONE;
                    req_cls[i] = ADM_DUR_CLASS_NONE;
                } else {
                    /* Gate at adapter's own class so even weaker adapter destroys it. */
                    req_mode[i] = ADM_DUR_MODE_FULL;
                    req_cls[i] = ADM_DUR_CLASS_TERM; /* Resolved to adp_cls below. */
                    need_class_check[i] = true;
                    any_needs_class = true;
                }
            } else if (!s0u && !s1u && (s0v || s1v)) {
                uint8_t best_cls = ADM_DUR_CLASS_NONE;
                uint8_t best_mode = ADM_DUR_MODE_NONE;
                if (s0v) {
                    best_cls = max_dur_class(best_cls, ed->slot0_hdr.dur_class);
                    best_mode = ed->slot0_hdr.dur_mode;
                }
                if (s1v) {
                    if (!s0v || ed->slot1_hdr.generation > ed->slot0_hdr.generation) {
                        best_mode = ed->slot1_hdr.dur_mode;
                    }
                    best_cls = max_dur_class(best_cls, ed->slot1_hdr.dur_class);
                }
                if (ed->has_created) {
                    best_cls = max_dur_class(best_cls, ed->created_rec.cls);
                }
                if (ed->has_stable) {
                    best_cls = max_dur_class(best_cls, ed->stable_rec.cls);
                }
                if (best_cls == ADM_DUR_CLASS_NONE) {
                    req_mode[i] = ADM_DUR_MODE_NONE;
                    req_cls[i] = ADM_DUR_CLASS_NONE;
                } else {
                    req_mode[i] = (best_mode == ADM_DUR_MODE_NONE) ? ADM_DUR_MODE_FULL : best_mode;
                    req_cls[i] = best_cls;
                    need_class_check[i] = true;
                    any_needs_class = true;
                }
            } else {
                /* Either slot unreadable: use valid sources if any, else strongest root class. */
                bool have_src = ed->has_created || ed->has_stable || s0v || s1v;
                if (have_src) {
                    uint8_t best_cls = ADM_DUR_CLASS_NONE;
                    uint8_t best_mode = ADM_DUR_MODE_NONE;
                    if (s0v) {
                        best_cls = max_dur_class(best_cls, ed->slot0_hdr.dur_class);
                        best_mode = ed->slot0_hdr.dur_mode;
                    }
                    if (s1v) {
                        best_cls = max_dur_class(best_cls, ed->slot1_hdr.dur_class);
                        best_mode = ed->slot1_hdr.dur_mode;
                    }
                    if (ed->has_created) {
                        best_cls = max_dur_class(best_cls, ed->created_rec.cls);
                        if (best_mode == ADM_DUR_MODE_NONE) best_mode = ed->created_rec.mode;
                    }
                    if (ed->has_stable) {
                        best_cls = max_dur_class(best_cls, ed->stable_rec.cls);
                        if (best_mode == ADM_DUR_MODE_NONE) best_mode = ed->stable_rec.mode;
                    }
                    if (best_cls == ADM_DUR_CLASS_NONE) {
                        req_mode[i] = ADM_DUR_MODE_NONE;
                        req_cls[i] = ADM_DUR_CLASS_NONE;
                    } else {
                        req_mode[i] = (best_mode == ADM_DUR_MODE_NONE) ? ADM_DUR_MODE_FULL : best_mode;
                        req_cls[i] = best_cls;
                        need_class_check[i] = true;
                        any_needs_class = true;
                    }
                } else {
                    req_mode[i] = ADM_DUR_MODE_FULL;
                    req_cls[i] = adm_store_strongest_root_class();
                    need_class_check[i] = true;
                    any_needs_class = true;
                }
            }
        }
    }

    /* Step 2a: check durability class across ALL non-garbage editions BEFORE intent quarantine. */
    uint8_t adp_cls = ADM_DUR_CLASS_NONE;
    if (any_needs_class) {
        adp_cls = adm_store_detect_class(store);
        for (size_t i = 0; i < ed_cnt; i++) {
            if (!need_class_check[i]) {
                continue;
            }
            /* Resolve no-valid-slot fallback to adapter's own class. */
            const AdmEdClass *ed = &classes[i];
            if (ed->state != ADM_ED_DESTROYING && !ed->slot0_unreadable && !ed->slot1_unreadable &&
                !ed->slot0_valid && !ed->slot1_valid) {
                req_cls[i] = adp_cls;
            }
            if (adp_cls < req_cls[i]) {
                st = ADM_ERR_DURABILITY_UNAVAILABLE;
                goto out;
            }
        }
    }

    /* Step 2b: check unreadable .destroying and native intent quarantine on inherited .destroying. */
    if (any_unreadable_destroying) {
        st = ADM_ERR_PERSIST_FAILED;
        goto out;
    }
    for (size_t i = 0; i < ed_cnt; i++) {
        if (classes[i].state == ADM_ED_DESTROYING && req_mode[i] != ADM_DUR_MODE_NONE) {
            int ed_fd = openat(name_fd, ed_dirs[i], O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
            if (ed_fd < 0) {
                st = ADM_ERR_PERSIST_FAILED;
                goto out;
            }
            bool iq = check_active_intent_quarantine(store, ed_fd, enc_name, classes[i].ed_id);
            close(ed_fd);
            if (iq) {
                st = ADM_ERR_PERSIST_FAILED;
                goto out;
            }
        }
    }

    /* Step 3: write fresh .destroying for every non-garbage edition not yet destroying. */
    for (size_t i = 0; i < ed_cnt; i++) {
        if (classes[i].state == ADM_ED_GARBAGE || classes[i].state == ADM_ED_DESTROYING) {
            continue;
        }
        int ed_fd = openat(name_fd, ed_dirs[i], O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
        if (ed_fd < 0) {
            st = ADM_ERR_PERSIST_FAILED;
            goto out;
        }
        bool do_flush = (req_mode[i] != ADM_DUR_MODE_NONE);
        bool had_invalid = false;
        st = safe_unlinkat(store, ed_fd, ".destroying", false, &had_invalid);
        if (st == ADM_OK && had_invalid && do_flush) {
            /* Pre-intent invalid-record unlink flush failure writes NO .intent-failed-*. */
            if (flush_dir_fd(store, ed_fd, "unlink-invalid-destroying", NULL) < 0) {
                close(ed_fd);
                st = ADM_ERR_PERSIST_FAILED;
                goto out;
            }
        }
        if (st != ADM_OK) {
            close(ed_fd);
            goto out;
        }
        AdmDestroyRec drec;
        memset(&drec, 0, sizeof(drec));
        drec.mode = req_mode[i];
        drec.cls = req_cls[i];
        strcpy(drec.ed_id, classes[i].ed_id);
        strcpy(drec.enc_name, enc_name);
        uint8_t dbuf[512];
        size_t dlen = 0;
        bool fl_fail = false;
        st = adm_admd_encode(&drec, dbuf, sizeof(dbuf), &dlen);
        if (st == ADM_OK) {
            st = write_new_file(store, ed_fd, ".destroying", dbuf, dlen, do_flush, &fl_fail);
        }
        if (st == ADM_OK && do_flush) {
            if (flush_dir_fd(store, ed_fd, "destroying-dir", NULL) < 0) {
                fl_fail = true;
                st = ADM_ERR_PERSIST_FAILED;
            }
        }
        if (st != ADM_OK) {
            if (fl_fail) {
                record_intent_quarantine(store, ed_fd, enc_name, classes[i].ed_id);
            }
            close(ed_fd);
            goto out;
        }
        close(ed_fd);
        classes[i].destroy_rec = drec;
        is_fresh_intent[i] = true;
    }

    /* Step 4: finish all destroying editions and remove garbage. */
    for (size_t i = 0; i < ed_cnt; i++) {
        if (classes[i].state == ADM_ED_GARBAGE) {
            st = remove_garbage_edition(store, name_fd, ed_dirs[i]);
            if (st != ADM_OK) {
                goto out;
            }
        } else {
            st = finish_destruction(store, root_fd, name_fd, enc_name, ed_dirs[i],
                                    &classes[i].destroy_rec, !is_fresh_intent[i], true);
            if (st != ADM_OK) {
                goto out;
            }
        }
    }
    st = ADM_OK;

out:
    if (name_fd >= 0) {
        close(name_fd);
    }
    if (root_fd >= 0) {
        close(root_fd);
    }
    inproc_lock_release(store, enc_name);
    return st;
}

/* --------------------------------------------------------------------------
 * Standalone ADMH v1 Vector Import/Export POSIX Helpers (Addendum section 2.5)
 * -------------------------------------------------------------------------- */

static uint64_t g_vec_exp_seq = 0u;

#if !defined(__APPLE__)
static bool vec_stat_matches_managed(const struct stat *st, bool has_ed, uint64_t ed_dev, uint64_t ed_ino,
                                     bool has_vs, uint64_t vs_dev, uint64_t vs_ino) {
    if (has_ed && (uint64_t)st->st_dev == ed_dev && (uint64_t)st->st_ino == ed_ino) {
        return true;
    }
    if (has_vs && (uint64_t)st->st_dev == vs_dev && (uint64_t)st->st_ino == vs_ino) {
        return true;
    }
    return false;
}
#endif

static bool vec_names_eq_ci(const char *a, const char *b) {
    if (a == NULL || b == NULL) return false;
    while (*a != '\0' && *b != '\0') {
        unsigned char ca = (unsigned char)*a++;
        unsigned char cb = (unsigned char)*b++;
        if (ca >= 'A' && ca <= 'Z') ca = (unsigned char)(ca + ('a' - 'A'));
        if (cb >= 'A' && cb <= 'Z') cb = (unsigned char)(cb + ('a' - 'A'));
        if (ca != cb) return false;
    }
    return (*a == '\0' && *b == '\0');
}

static AdmStatus vec_check_parent_outside_managed(const AdmStoreHandle *h, int pfd) {
    if (h == NULL || pfd < 0) {
        return ADM_ERR_BAD_ARG;
    }
#if defined(__APPLE__)
    /* Apple/iOS/macOS: require live pinned ed_fd >= 0 and resolve both FDs fresh via F_GETPATH. */
    if (h->ed_fd < 0) {
        return ADM_ERR_BAD_ARG;
    }
    char p_canon[PATH_MAX];
    char e_canon[PATH_MAX];
    if (fcntl(pfd, F_GETPATH, p_canon) < 0 || fcntl(h->ed_fd, F_GETPATH, e_canon) < 0) {
        return ADM_ERR_BAD_ARG;
    }
    size_t plen = strlen(p_canon);
    size_t elen = strlen(e_canon);
    while (plen > 1u && p_canon[plen - 1u] == '/') p_canon[--plen] = '\0';
    while (elen > 1u && e_canon[elen - 1u] == '/') e_canon[--elen] = '\0';
    if (strcmp(p_canon, e_canon) == 0) {
        return ADM_ERR_BAD_ARG;
    }
    if (elen > 0u && plen > elen && strncmp(p_canon, e_canon, elen) == 0 && p_canon[elen] == '/') {
        return ADM_ERR_BAD_ARG;
    }
    return ADM_OK;
#elif defined(__linux__) && defined(O_PATH)
    /* Linux/Android: pin edition (st_dev, st_ino) (works even when ed_fd < 0) + O_PATH climb through 0111 ancestors. */
    bool has_ed = h->ed_stat_valid;
    uint64_t ed_dev = h->ed_dev;
    uint64_t ed_ino = h->ed_ino;
    bool has_vs = false;
    uint64_t vs_dev = 0u, vs_ino = 0u;
    if (h->ed_fd >= 0) {
        struct stat est;
        if (!has_ed && fstat(h->ed_fd, &est) == 0) {
            has_ed = true;
            ed_dev = (uint64_t)est.st_dev;
            ed_ino = (uint64_t)est.st_ino;
        }
        struct stat vst;
        if (fstatat(h->ed_fd, "vec_staging", &vst, AT_SYMLINK_NOFOLLOW) == 0) {
            has_vs = true;
            vs_dev = (uint64_t)vst.st_dev;
            vs_ino = (uint64_t)vst.st_ino;
        }
    }
    if (!has_ed) {
        return ADM_ERR_BAD_ARG;
    }
    struct stat cur_st;
    if (fstat(pfd, &cur_st) < 0) {
        return ADM_ERR_BAD_ARG;
    }
    if (vec_stat_matches_managed(&cur_st, has_ed, ed_dev, ed_ino, has_vs, vs_dev, vs_ino)) {
        return ADM_ERR_BAD_ARG;
    }
    int cur_fd = pfd;
    for (int depth = 0; depth < 4096; depth++) {
        int next_fd = openat(cur_fd, "..", O_PATH | O_DIRECTORY | O_CLOEXEC);
        if (next_fd < 0) {
            if (cur_fd != pfd) close(cur_fd);
            return ADM_ERR_BAD_ARG;
        }
        struct stat next_st;
        if (fstat(next_fd, &next_st) < 0) {
            close(next_fd);
            if (cur_fd != pfd) close(cur_fd);
            return ADM_ERR_BAD_ARG;
        }
        if (vec_stat_matches_managed(&next_st, has_ed, ed_dev, ed_ino, has_vs, vs_dev, vs_ino)) {
            close(next_fd);
            if (cur_fd != pfd) close(cur_fd);
            return ADM_ERR_BAD_ARG;
        }
        bool at_root = (next_st.st_dev == cur_st.st_dev && next_st.st_ino == cur_st.st_ino);
        if (cur_fd != pfd) close(cur_fd);
        if (at_root) {
            close(next_fd);
            return ADM_OK;
        }
        cur_fd = next_fd;
        cur_st = next_st;
    }
    if (cur_fd != pfd) close(cur_fd);
    return ADM_ERR_BAD_ARG;
#else
    /* Fallback POSIX: metadata-only fstatat("..", "../..", ...) climb against pinned edition (st_dev, st_ino). */
    bool has_ed = h->ed_stat_valid;
    uint64_t ed_dev = h->ed_dev;
    uint64_t ed_ino = h->ed_ino;
    bool has_vs = false;
    uint64_t vs_dev = 0u, vs_ino = 0u;
    if (h->ed_fd >= 0) {
        struct stat est;
        if (!has_ed && fstat(h->ed_fd, &est) == 0) {
            has_ed = true;
            ed_dev = (uint64_t)est.st_dev;
            ed_ino = (uint64_t)est.st_ino;
        }
        struct stat vst;
        if (fstatat(h->ed_fd, "vec_staging", &vst, AT_SYMLINK_NOFOLLOW) == 0) {
            has_vs = true;
            vs_dev = (uint64_t)vst.st_dev;
            vs_ino = (uint64_t)vst.st_ino;
        }
    }
    if (!has_ed) {
        return ADM_ERR_BAD_ARG;
    }
    struct stat cur_st;
    if (fstat(pfd, &cur_st) < 0) {
        return ADM_ERR_BAD_ARG;
    }
    if (vec_stat_matches_managed(&cur_st, has_ed, ed_dev, ed_ino, has_vs, vs_dev, vs_ino)) {
        return ADM_ERR_BAD_ARG;
    }
    char rel[4096];
    rel[0] = '\0';
    for (int depth = 0; depth < 1024; depth++) {
        size_t rlen = strlen(rel);
        if (rlen + 4u >= sizeof(rel)) {
            return ADM_ERR_BAD_ARG;
        }
        if (rlen > 0u) {
            rel[rlen++] = '/';
        }
        rel[rlen++] = '.';
        rel[rlen++] = '.';
        rel[rlen] = '\0';
        struct stat next_st;
        if (fstatat(pfd, rel, &next_st, 0) < 0) {
            return ADM_ERR_BAD_ARG;
        }
        if (vec_stat_matches_managed(&next_st, has_ed, ed_dev, ed_ino, has_vs, vs_dev, vs_ino)) {
            return ADM_ERR_BAD_ARG;
        }
        if (next_st.st_dev == cur_st.st_dev && next_st.st_ino == cur_st.st_ino) {
            return ADM_OK;
        }
        cur_st = next_st;
    }
    return ADM_ERR_BAD_ARG;
#endif
}

AdmStatus adm_store_vec_split_and_check_parent(const AdmStoreHandle *h, const char *path,
                                               bool allow_opath_fallback, uint32_t reserve_fds,
                                               int *out_parent_fd, char *out_leaf, size_t leaf_cap) {
    if (h == NULL || path == NULL || path[0] == '\0' || out_parent_fd == NULL ||
        out_leaf == NULL || leaf_cap < 4u) {
        return ADM_ERR_BAD_ARG;
    }
    *out_parent_fd = -1;
    out_leaf[0] = '\0';

    const char *slash = strrchr(path, '/');
    const char *leaf = (slash != NULL) ? (slash + 1) : path;
    size_t llen = strlen(leaf);
    if (llen == 0u || llen >= leaf_cap || strcmp(leaf, ".") == 0 || strcmp(leaf, "..") == 0) {
        return ADM_ERR_BAD_ARG;
    }
    for (size_t i = 0u; i < llen; i++) {
        if (leaf[i] == '/') {
            return ADM_ERR_BAD_ARG;
        }
    }

    uint32_t open_fds = adm_store_handle_open_fd_count(h);
    if (open_fds > 23u || reserve_fds > 23u - open_fds) {
        return ADM_ERR_CAPACITY_EXCEEDED;
    }

    int pfd = -1;
    int open_err = 0;
    if (slash == NULL) {
        pfd = openat(AT_FDCWD, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
#if defined(__linux__) && defined(O_PATH)
        if (pfd < 0 && allow_opath_fallback && errno == EACCES) {
            pfd = openat(AT_FDCWD, ".", O_PATH | O_DIRECTORY | O_CLOEXEC);
        }
#else
        (void)allow_opath_fallback;
#endif
        open_err = errno;
    } else if (slash == path) {
        pfd = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        open_err = errno;
    } else {
        size_t dlen = (size_t)(slash - path);
        char *pdir = (char *)malloc(dlen + 1u);
        if (pdir == NULL) {
            return ADM_ERR_CAPACITY_EXCEEDED;
        }
        memcpy(pdir, path, dlen);
        pdir[dlen] = '\0';
        pfd = open(pdir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
#if defined(__linux__) && defined(O_PATH)
        if (pfd < 0 && allow_opath_fallback && errno == EACCES) {
            pfd = open(pdir, O_PATH | O_DIRECTORY | O_CLOEXEC);
        }
#endif
        open_err = errno;
        free(pdir);
    }
    if (pfd < 0) {
        return (open_err == ENOENT) ? ADM_ERR_NOT_FOUND
                                    : ((open_err == ENOTDIR || open_err == ELOOP) ? ADM_ERR_BAD_ARG : ADM_ERR_IO);
    }

    AdmStatus ast = vec_check_parent_outside_managed(h, pfd);
    if (ast != ADM_OK) {
        close(pfd);
        return ast;
    }

    memcpy(out_leaf, leaf, llen + 1u);
    *out_parent_fd = pfd;
    return ADM_OK;
}

static int vec_write_all_fd(int fd, const uint8_t *buf, size_t len) {
    size_t off = 0u;
    while (off < len) {
        ssize_t w = write(fd, buf + off, len - off);
        if (w < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (w == 0) {
            errno = EIO;
            return -1;
        }
        off += (size_t)w;
    }
    return 0;
}

AdmStatus adm_store_vec_open_and_stage(AdmStoreHandle *h, const char *path, bool copy_to_staging,
                                       uint64_t seq, int64_t sid, uint64_t *out_size, int *out_fd,
                                       char *out_stage_name, size_t stage_cap) {
    if (h == NULL || path == NULL || out_size == NULL || out_fd == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    *out_size = 0u;
    *out_fd = -1;
    if (out_stage_name != NULL && stage_cap > 0u) {
        out_stage_name[0] = '\0';
    }

    int pfd = -1;
    char leaf[256];
    uint32_t res_fds = copy_to_staging ? 4u : 3u;
    AdmStatus st = adm_store_vec_split_and_check_parent(h, path, true, res_fds, &pfd, leaf, sizeof(leaf));
    if (st != ADM_OK) {
        return st;
    }

    int sfd = openat(pfd, leaf, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    int oerr = errno;
    close(pfd);
    if (sfd < 0) {
        if (oerr == ENOENT) return ADM_ERR_NOT_FOUND;
        if (oerr == ELOOP || oerr == ENXIO || oerr == EISDIR) return ADM_ERR_BAD_ARG;
        return ADM_ERR_IO;
    }

    struct stat sst;
    if (fstat(sfd, &sst) < 0) {
        close(sfd);
        return ADM_ERR_IO;
    }
    if (!S_ISREG(sst.st_mode)) {
        close(sfd);
        return ADM_ERR_BAD_ARG;
    }
    if (sst.st_size < (off_t)ADM_ADMH_MIN_FILE_BYTES || (uint64_t)sst.st_size > ADM_ADMH_MAX_FILE_BYTES) {
        close(sfd);
        return ADM_ERR_CORRUPT;
    }
    uint64_t fsz = (uint64_t)sst.st_size;

    if (!copy_to_staging) {
        *out_size = fsz;
        *out_fd = sfd;
        return ADM_OK;
    }

    if (!h->writable || h->ed_fd < 0 || h->store == NULL || out_stage_name == NULL || stage_cap < 64u) {
        close(sfd);
        return ADM_ERR_BAD_ARG;
    }

    /* Check available disk quota BEFORE creating vec_staging/ or any staging file. */
    uint64_t free_b = adm_store_free_space(h->store);
    if (free_b < fsz) {
        close(sfd);
        return ADM_ERR_QUOTA_FULL;
    }

    if (mkdirat(h->ed_fd, "vec_staging", 0700) < 0 && errno != EEXIST) {
        close(sfd);
        return ADM_ERR_IO;
    }
    int sdir_fd = openat(h->ed_fd, "vec_staging", O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (sdir_fd < 0) {
        close(sfd);
        return ADM_ERR_IO;
    }

    char sname[96];
    int dfd = -1;
    for (uint64_t attempt = 0u; attempt < 256u; attempt++) {
        snprintf(sname, sizeof(sname), "imp-%llu-%lld.admh",
                 (unsigned long long)(seq + attempt), (long long)sid);
        dfd = openat(sdir_fd, sname, O_CREAT | O_EXCL | O_NOFOLLOW | O_WRONLY | O_CLOEXEC, 0600);
        if (dfd >= 0) break;
        if (errno != EEXIST) break;
    }
    if (dfd < 0) {
        close(sdir_fd);
        close(sfd);
        return ADM_ERR_IO;
    }

    uint8_t *cbuf = (uint8_t *)malloc(65536u);
    if (cbuf == NULL) {
        close(dfd);
        (void)unlinkat(sdir_fd, sname, 0);
        close(sdir_fd);
        close(sfd);
        return ADM_ERR_CAPACITY_EXCEEDED;
    }

    uint64_t copied = 0u;
    bool copy_ok = true;
    while (copied < fsz) {
        size_t want = ((fsz - copied) > 65536u) ? 65536u : (size_t)(fsz - copied);
        ssize_t r = read(sfd, cbuf, want);
        if (r < 0) {
            if (errno == EINTR) continue;
            copy_ok = false;
            break;
        }
        if (r == 0) {
            copy_ok = false;
            break;
        }
        if (vec_write_all_fd(dfd, cbuf, (size_t)r) < 0) {
            copy_ok = false;
            break;
        }
        copied += (uint64_t)r;
    }
    /* Strict EOF check: source must not have grown past fsz mid-copy. */
    if (copy_ok) {
        uint8_t extra = 0u;
        ssize_t er;
        do {
            er = read(sfd, &extra, 1u);
        } while (er < 0 && errno == EINTR);
        if (er != 0) {
            copy_ok = false;
        }
    }
    free(cbuf);
    close(sfd);

    if (!copy_ok || fchmod(dfd, 0400) < 0 || fsync(dfd) < 0) {
        close(dfd);
        (void)unlinkat(sdir_fd, sname, 0);
        close(sdir_fd);
        return ADM_ERR_IO;
    }
    close(dfd);
    int derr = 0;
    if (flush_dir_fd(h->store, sdir_fd, "vec_staging", &derr) < 0 &&
        derr != EINVAL && derr != EBADF && derr != EROFS) {
        (void)unlinkat(sdir_fd, sname, 0);
        close(sdir_fd);
        return ADM_ERR_IO;
    }

    int mfd = openat(sdir_fd, sname, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (mfd < 0) {
        (void)unlinkat(sdir_fd, sname, 0);
        close(sdir_fd);
        return ADM_ERR_IO;
    }
    struct stat mst;
    if (fstat(mfd, &mst) < 0 || !S_ISREG(mst.st_mode) || (uint64_t)mst.st_size != fsz) {
        close(mfd);
        (void)unlinkat(sdir_fd, sname, 0);
        close(sdir_fd);
        return ADM_ERR_CORRUPT;
    }
    close(sdir_fd);

    snprintf(out_stage_name, stage_cap, "%s", sname);
    *out_size = fsz;
    *out_fd = mfd;
    return ADM_OK;
}

void adm_store_vec_unlink_staged(AdmStoreHandle *h, const char *stage_name) {
    if (h == NULL || h->ed_fd < 0 || stage_name == NULL || stage_name[0] == '\0') {
        return;
    }
    int sdir_fd = openat(h->ed_fd, "vec_staging", O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
    if (sdir_fd < 0) {
        return;
    }
    (void)unlinkat(sdir_fd, stage_name, 0);
    close(sdir_fd);
}

AdmStatus adm_store_vec_export_preflight(const AdmStoreHandle *h, const char *out_path,
                                         int *out_parent_fd, char *out_leaf, size_t leaf_cap) {
    int pfd = -1;
    AdmStatus st = adm_store_vec_split_and_check_parent(h, out_path, false, 3u, &pfd, out_leaf, leaf_cap);
    if (st != ADM_OK) {
        return st;
    }
    /* Upfront AT_SYMLINK_NOFOLLOW check: reject existing symlink or non-regular destination leaf. */
    struct stat lst;
    if (fstatat(pfd, out_leaf, &lst, AT_SYMLINK_NOFOLLOW) == 0) {
        if (!S_ISREG(lst.st_mode)) {
            close(pfd);
            out_leaf[0] = '\0';
            return ADM_ERR_BAD_ARG;
        }
    } else if (errno != ENOENT) {
        close(pfd);
        out_leaf[0] = '\0';
        return ADM_ERR_IO;
    }
    *out_parent_fd = pfd;
    return ADM_OK;
}

AdmStatus adm_store_vec_export_commit(int parent_fd, const char *leaf,
                                      const uint8_t *data, size_t len) {
    if (parent_fd < 0 || leaf == NULL || leaf[0] == '\0' || (data == NULL && len > 0u)) {
        return ADM_ERR_BAD_ARG;
    }
    char tmp_leaf[128];
    int tfd = -1;
    unsigned long pid = (unsigned long)getpid();
    for (uint64_t attempt = 0u; attempt < 256u; attempt++) {
        uint64_t seq = __sync_add_and_fetch(&g_vec_exp_seq, 1u);
        snprintf(tmp_leaf, sizeof(tmp_leaf), ".adm_vec_exp_%lu_%llu.tmp",
                 pid, (unsigned long long)seq);
        if (vec_names_eq_ci(tmp_leaf, leaf)) {
            snprintf(tmp_leaf, sizeof(tmp_leaf), ".adm_vec_exp_%lu_%llu_x.tmp",
                     pid, (unsigned long long)seq);
            if (vec_names_eq_ci(tmp_leaf, leaf)) {
                continue;
            }
        }
        tfd = openat(parent_fd, tmp_leaf, O_CREAT | O_EXCL | O_NOFOLLOW | O_WRONLY | O_CLOEXEC, 0600);
        if (tfd >= 0) break;
        if (errno != EEXIST) break;
    }
    if (tfd < 0) {
        return ADM_ERR_IO;
    }
    if ((len > 0u && vec_write_all_fd(tfd, data, len) < 0) || fsync(tfd) < 0) {
        close(tfd);
        (void)unlinkat(parent_fd, tmp_leaf, 0);
        return ADM_ERR_IO;
    }
    close(tfd);
    /* Atomic non-following renameat: replaces any raced destination entry without following symlinks. */
    if (renameat(parent_fd, tmp_leaf, parent_fd, leaf) < 0) {
        int rerr = errno;
        (void)unlinkat(parent_fd, tmp_leaf, 0);
        return (rerr == EISDIR || rerr == ENOTDIR || rerr == EINVAL) ? ADM_ERR_BAD_ARG : ADM_ERR_IO;
    }
    if (fsync(parent_fd) < 0 && errno != EINVAL && errno != EBADF && errno != EROFS) {
        return ADM_ERR_IO;
    }
    return ADM_OK;
}
