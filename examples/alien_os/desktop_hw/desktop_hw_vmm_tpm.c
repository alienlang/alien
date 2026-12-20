/* examples/alien_os/desktop_hw/desktop_hw_vmm_tpm.c -- Atomic file & dirfd-pinned POSIX boundary shims */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

int read_all_fd(int fd, uint8_t *buf, size_t n) {
    for (size_t got = 0; got < n;) {
        ssize_t r = read(fd, buf + got, n - got);
        if (r < 0) { if (errno == EINTR) continue; return -1; }
        if (r == 0) return -1;
        got += (size_t)r;
    }
    return 0;
}

int write_all_fd(int fd, const uint8_t *buf, size_t n) {
    for (size_t put = 0; put < n;) {
        ssize_t w = write(fd, buf + put, n - put);
        if (w < 0) { if (errno == EINTR) continue; return -1; }
        put += (size_t)w;
    }
    return 0;
}

static int fsync_parent_dir(const char *path) {
    char dir[PATH_MAX];
    const char *slash = strrchr(path, '/');
    if (!slash) { dir[0] = '.'; dir[1] = '\0'; }
    else if (slash == path) { dir[0] = '/'; dir[1] = '\0'; }
    else {
        size_t dlen = (size_t)(slash - path);
        if (dlen >= sizeof dir) return -1;
        memcpy(dir, path, dlen);
        dir[dlen] = '\0';
    }
    int dfd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (dfd < 0) return -1;
    int frc = fsync(dfd), crc = close(dfd);
    return (frc == 0 && crc == 0) ? 0 : -1;
}

int atomic_write_file(const char *path, const uint8_t *buf, size_t n) {
    static unsigned tmp_seq = 0;
    if (!path || !path[0]) return 0;
    char tmp[PATH_MAX];
    int pn = snprintf(tmp, sizeof tmp, "%s.tmp.%ld.%u", path, (long)getpid(), tmp_seq++);
    if (pn <= 0 || (size_t)pn >= sizeof tmp) return -1;
    int fd = open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    int wrc = write_all_fd(fd, buf, n);
    int frc = (wrc == 0) ? fsync(fd) : -1;
    int crc = close(fd);
    if (wrc != 0 || frc != 0 || crc != 0 || rename(tmp, path) != 0) { (void)unlink(tmp); return -1; }
    return fsync_parent_dir(path);
}

int64_t dhw_read_exact_file_nofollow(const char *path, uint8_t *buf, uint64_t exact_len) {
    if (!path || !buf) return -1;
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    int ok = (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_size >= 0 &&
              (uint64_t)st.st_size == exact_len && read_all_fd(fd, buf, (size_t)exact_len) == 0);
    close(fd);
    return ok ? 0 : -1;
}

int dhw_path_exists_lstat(const char *path) {
    struct stat st;
    return (path && lstat(path, &st) == 0) ? 1 : 0;
}

int dhw_blk_open_dir(const char *dir) {
    if (!dir) return -1;
    int fd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    return (fd < 0) ? -(errno ? errno : 1) : fd;
}

int dhw_blk_load_at(int dirfd, const char *base, uint8_t *buf, uint64_t max_bytes) {
    if (dirfd < 0 || !base || !buf) return -1;
    int fd = openat(dirfd, base, O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return (errno == ENOENT) ? 0 : -(100 + (errno ? errno : 1));
    struct stat st;
    int rc = 0;
    if (fstat(fd, &st) != 0) {
        rc = -(100 + (errno ? errno : 1));
    } else if (!S_ISREG(st.st_mode) || st.st_size < 0 ||
               (uint64_t)st.st_size > max_bytes || ((uint64_t)st.st_size % DHW_BLK_SECTOR_SIZE) != 0u) {
        rc = -1;
    } else if (st.st_size > 0 && read_all_fd(fd, buf, (size_t)st.st_size) != 0) {
        rc = -(100 + (errno ? errno : 1));
    }
    close(fd);
    return rc;
}

int dhw_blk_flush_at(int dirfd, const char *base, const uint8_t *buf, uint64_t nbytes) {
    static unsigned tmp_seq = 0;
    if (dirfd < 0 || !base || !base[0] || !buf) return -1;
    char tmp[320];
    int pn = snprintf(tmp, sizeof tmp, "%s.tmp.%ld.%u", base, (long)getpid(), tmp_seq++);
    if (pn <= 0 || (size_t)pn >= sizeof tmp) return -1;
    int fd = openat(dirfd, tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    int wrc = write_all_fd(fd, buf, (size_t)nbytes);
    int frc = (wrc == 0) ? fsync(fd) : -1;
    int crc = close(fd);
    if (wrc != 0 || frc != 0 || crc != 0 || renameat(dirfd, tmp, dirfd, base) != 0) {
        (void)unlinkat(dirfd, tmp, 0);
        return -1;
    }
    return fsync(dirfd);
}

void dhw_close_fd(int fd) {
    if (fd >= 0) close(fd);
}

int dhw_write_ppm_p6(const char *path, const char *hdr, uint64_t hlen,
                     const uint8_t *rgb, uint64_t rlen) {
    if (!path || !hdr || !rgb) return -1;
    int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    int rc = write_all_fd(fd, (const uint8_t *)hdr, (size_t)hlen);
    if (rc == 0) rc = write_all_fd(fd, rgb, (size_t)rlen);
    close(fd);
    return rc;
}
