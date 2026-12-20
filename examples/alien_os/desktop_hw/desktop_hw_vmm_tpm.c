/* examples/alien_os/desktop_hw/desktop_hw_vmm_tpm.c -- Non-variadic openat/stat POSIX boundary shims */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

_Static_assert(sizeof(struct timespec) == 16u && offsetof(struct timespec, tv_sec) == 0u &&
               offsetof(struct timespec, tv_nsec) == 8u && CLOCK_REALTIME == 0 && CLOCK_MONOTONIC == 1 &&
               sizeof(struct pollfd) == 8u && offsetof(struct pollfd, fd) == 0u &&
               offsetof(struct pollfd, events) == 4u && offsetof(struct pollfd, revents) == 6u &&
               sizeof(struct sockaddr_un) == 110u && offsetof(struct sockaddr_un, sun_family) == 0u &&
               offsetof(struct sockaddr_un, sun_path) == 2u && AF_UNIX == 1 && SOCK_STREAM == 1 &&
               SOCK_NONBLOCK == 2048 && SOCK_CLOEXEC == 524288 &&
               sizeof(struct ucred) == 12u && offsetof(struct ucred, uid) == 4u &&
               SOL_SOCKET == 1 && SO_PEERCRED == 17 &&
               POLLIN == 1 && POLLOUT == 4 && POLLERR == 8 && POLLHUP == 16 && POLLNVAL == 32 &&
               ENOENT == 2 && EINTR == 4 && EAGAIN == 11 && EWOULDBLOCK == 11 &&
               MSG_NOSIGNAL == 16384 && SIGALRM == 14,
               "Linux POSIX/socket ABI constants must match desktop_hw_vmm_posix.aln");

int dhw_openat_nv(int dirfd, const char *path, int kind, int *err_out) {
    if (err_out) *err_out = 0;
    if (!path || !path[0]) { if (err_out) *err_out = EINVAL; return -1; }
    int dfd = (dirfd < 0) ? AT_FDCWD : dirfd;
    int flags = O_RDONLY | O_NOFOLLOW | O_CLOEXEC;
    mode_t mode = 0;
    if (kind == 1) flags = O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK;
    else if (kind == 2) flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC;
    else if (kind == 3) { flags = O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC; mode = 0600; }
    else if (kind == 4) { flags = O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC; mode = 0600; }
    else if (kind == 5) flags = O_RDWR | O_CLOEXEC;
    int fd = openat(dfd, path, flags, mode);
    if (fd < 0 && err_out) *err_out = errno;
    return fd;
}

int dhw_fstat_info(int fd, uint64_t *size_out, int *err_out) {
    if (size_out) *size_out = 0;
    if (err_out) *err_out = 0;
    struct stat st;
    if (fstat(fd, &st) != 0) { if (err_out) *err_out = errno; return -1; }
    if (S_ISREG(st.st_mode)) {
        if (st.st_size < 0) return 0;
        if (size_out) *size_out = (uint64_t)st.st_size;
        return 1;
    }
    if (S_ISDIR(st.st_mode)) return (st.st_uid == geteuid() && (st.st_mode & 0022u) == 0u) ? 2 : 0;
    return 0;
}

int dhw_lstat_exists(const char *path) {
    struct stat st;
    return (path && lstat(path, &st) == 0) ? 1 : 0;
}
