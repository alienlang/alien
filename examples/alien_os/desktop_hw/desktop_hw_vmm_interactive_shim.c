/* examples/alien_os/desktop_hw/desktop_hw_vmm_interactive_shim.c -- Razor-thin off-loop SNAP pthread,
 * atomic SAK generation, anchored AF_UNIX bind, and SO_PEERCRED accept boundary shim. */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

static int write_all_fd(int fd, const uint8_t *buf, size_t n) {
    for (size_t put = 0; put < n;) {
        ssize_t w = write(fd, buf + put, n - put);
        if (w < 0) { if (errno == EINTR) continue; return -1; }
        put += (size_t)w;
    }
    return 0;
}

static void stall_ms_interruptible(SnapState *ss, int ms) {
    if (ms <= 0) return;
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return;
    uint64_t total_ns = (uint64_t)ts.tv_nsec + (uint64_t)ms * 1000000ull;
    ts.tv_sec += (time_t)(total_ns / 1000000000ull);
    ts.tv_nsec = (long)(total_ns % 1000000000ull);
    pthread_mutex_lock(&ss->snap_mu);
    while (!atomic_load_explicit(&ss->snap_stop, memory_order_acquire)) {
        if (pthread_cond_timedwait(&ss->snap_cv, &ss->snap_mu, &ts) == ETIMEDOUT) break;
    }
    pthread_mutex_unlock(&ss->snap_mu);
}

static void *snap_writer_main(void *arg) {
    SnapState *ss = (SnapState *)arg;
    sigset_t aset;
    sigemptyset(&aset);
    sigaddset(&aset, SIGALRM);
    pthread_sigmask(SIG_BLOCK, &aset, NULL);
    const size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    for (;;) {
        pthread_mutex_lock(&ss->snap_mu);
        while ((!ss->snap_busy || ss->snap_done) && !atomic_load_explicit(&ss->snap_stop, memory_order_acquire)) {
            pthread_cond_wait(&ss->snap_cv, &ss->snap_mu);
        }
        if (atomic_load_explicit(&ss->snap_stop, memory_order_acquire)) {
            pthread_mutex_unlock(&ss->snap_mu);
            break;
        }
        char target[72];
        memcpy(target, ss->snap_name, sizeof target);
        uint32_t job_gen = ss->snap_job_sak_gen;
        uint64_t seq = ++ss->snap_seq;
        int stall_pre = ss->snap_stall_pre_linkat_ms;
        int stall_post = ss->snap_stall_post_load_ms;
        ss->snap_stall_pre_linkat_ms = 0;
        ss->snap_stall_post_load_ms = 0;
        pthread_mutex_unlock(&ss->snap_mu);

        int res = DHW_SNAP_ST_IOERR;
        char tmp[128], hdr[64];
        snprintf(tmp, sizeof tmp, ".tmp.%ld.%" PRIu64, (long)getpid(), seq);
        int hlen = snprintf(hdr, sizeof hdr, "P6\n%u %u\n255\n", DHW_SCREEN_W, DHW_SCREEN_H);
        int fd = openat(ss->snap_dir_fd, tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (fd >= 0 && hlen > 0) {
            int wrc = write_all_fd(fd, (const uint8_t *)hdr, (size_t)hlen);
            if (wrc == 0) wrc = write_all_fd(fd, ss->snap_rgb, rgb_bytes);
            int stopped = atomic_load_explicit(&ss->snap_stop, memory_order_acquire);
            if (wrc == 0 && !stopped && fsync(fd) != 0) wrc = -1;
            if (close(fd) != 0) wrc = -1;
            if (stopped) {
                (void)unlinkat(ss->snap_dir_fd, tmp, 0);
                res = DHW_SNAP_ST_ABORTED;
            } else if (wrc != 0) {
                (void)unlinkat(ss->snap_dir_fd, tmp, 0);
                res = DHW_SNAP_ST_IOERR;
            } else {
                if (stall_pre > 0) stall_ms_interruptible(ss, stall_pre);
                uint32_t cur_gen = atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire);
                if (cur_gen != job_gen || atomic_load_explicit(&ss->snap_stop, memory_order_acquire)) {
                    (void)unlinkat(ss->snap_dir_fd, tmp, 0);
                    res = DHW_SNAP_ST_ABORTED;
                } else {
                    if (stall_post > 0) {
                        atomic_fetch_add_explicit(&ss->snap_post_load_hits, 1u, memory_order_acq_rel);
                        stall_ms_interruptible(ss, stall_post);
                    }
                    if (atomic_load_explicit(&ss->snap_stop, memory_order_acquire)) {
                        (void)unlinkat(ss->snap_dir_fd, tmp, 0);
                        res = DHW_SNAP_ST_ABORTED;
                    } else {
                        int lrc = linkat(ss->snap_dir_fd, tmp, ss->snap_dir_fd, target, 0);
                        int lerr = errno;
                        (void)unlinkat(ss->snap_dir_fd, tmp, 0);
                        if (lrc != 0) {
                            res = (lerr == EEXIST) ? DHW_SNAP_ST_EXISTS : DHW_SNAP_ST_IOERR;
                        } else if (atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire) != job_gen) {
                            (void)unlinkat(ss->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_ABORTED;
                        } else if (fsync(ss->snap_dir_fd) != 0) {
                            (void)unlinkat(ss->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_IOERR;
                        } else if (atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire) != job_gen) {
                            (void)unlinkat(ss->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_ABORTED;
                        } else {
                            res = DHW_SNAP_ST_OK;
                        }
                    }
                }
            }
        } else if (fd >= 0) {
            (void)close(fd);
            (void)unlinkat(ss->snap_dir_fd, tmp, 0);
        }
        pthread_mutex_lock(&ss->snap_mu);
        ss->snap_result = res;
        ss->snap_done = 1;
        pthread_mutex_unlock(&ss->snap_mu);
    }
    return NULL;
}

int dhw_bind_unix_in_dir(int dfd, const char *base) {
    if (dfd < 0 || !base || !base[0]) return -1;
    struct sockaddr_un addr;
    memset(&addr, 0, sizeof addr);
    addr.sun_family = AF_UNIX;
    if (strlen(base) >= sizeof(addr.sun_path)) return -1;
    memcpy(addr.sun_path, base, strlen(base) + 1);
    int lfd = socket(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (lfd < 0) return -1;
    int saved_cwd = open(".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (saved_cwd < 0 || fchdir(dfd) != 0) {
        if (saved_cwd >= 0) close(saved_cwd);
        close(lfd);
        return -1;
    }
    mode_t old_um = umask(0177);
    int brc = bind(lfd, (struct sockaddr *)&addr, (socklen_t)sizeof(addr));
    umask(old_um);
    int chc = fchdir(saved_cwd);
    close(saved_cwd);
    if (brc != 0 || chc != 0 || listen(lfd, 4) != 0) {
        if (brc == 0) (void)unlinkat(dfd, base, 0);
        close(lfd);
        return -1;
    }
    return lfd;
}

int dhw_accept_peercred(int lfd) {
    int cfd = accept4(lfd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC);
    if (cfd < 0) return -1;
    struct ucred cred;
    socklen_t clen = sizeof cred;
    if (getsockopt(cfd, SOL_SOCKET, SO_PEERCRED, &cred, &clen) == 0 && cred.uid == geteuid()) return cfd;
    close(cfd);
    return -1;
}

int dhw_snap_init(SnapState *ss, const char *snap_dir) {
    memset(ss, 0, sizeof *ss);
    ss->snap_dir_fd = -1;
    atomic_init(&ss->active_sak_gen, 0u);
    atomic_init(&ss->snap_post_load_hits, 0u);
    atomic_init(&ss->snap_stop, 0);
    if (!snap_dir || !snap_dir[0]) return 0;
    int dfd = dhw_openat_nv(-1, snap_dir, 2, NULL);
    if (dfd < 0 || dhw_fstat_info(dfd, NULL, NULL) != 2) {
        if (dfd >= 0) close(dfd);
        fprintf(stderr, "desktop_hw_vmm: unsafe --snap-dir %s\n", snap_dir);
        return -1;
    }
    ss->snap_dir_fd = dfd;
    ss->snap_rgb = (uint8_t *)malloc((size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
    if (!ss->snap_rgb) { close(dfd); ss->snap_dir_fd = -1; return -1; }
    pthread_condattr_t cattr;
    if (pthread_mutex_init(&ss->snap_mu, NULL) != 0) {
        free(ss->snap_rgb); ss->snap_rgb = NULL; close(dfd); ss->snap_dir_fd = -1; return -1;
    }
    if (pthread_condattr_init(&cattr) != 0 || pthread_condattr_setclock(&cattr, CLOCK_MONOTONIC) != 0 ||
        pthread_cond_init(&ss->snap_cv, &cattr) != 0) {
        (void)pthread_condattr_destroy(&cattr);
        pthread_mutex_destroy(&ss->snap_mu);
        free(ss->snap_rgb); ss->snap_rgb = NULL; close(dfd); ss->snap_dir_fd = -1; return -1;
    }
    (void)pthread_condattr_destroy(&cattr);
    if (pthread_create(&ss->snap_thread, NULL, snap_writer_main, ss) != 0) {
        pthread_cond_destroy(&ss->snap_cv); pthread_mutex_destroy(&ss->snap_mu);
        free(ss->snap_rgb); ss->snap_rgb = NULL; close(dfd); ss->snap_dir_fd = -1; return -1;
    }
    ss->snap_thread_started = 1;
    return 0;
}

void dhw_snap_cleanup(SnapState *ss) {
    int thread_joined = 1;
    if (ss->snap_thread_started) {
        pthread_mutex_lock(&ss->snap_mu);
        atomic_store_explicit(&ss->snap_stop, 1, memory_order_release);
        pthread_cond_broadcast(&ss->snap_cv);
        pthread_mutex_unlock(&ss->snap_mu);
        struct timespec jts;
        if (clock_gettime(CLOCK_REALTIME, &jts) == 0) {
            uint64_t total_ns = (uint64_t)jts.tv_nsec + 200000000ull;
            jts.tv_sec += (time_t)(total_ns / 1000000000ull);
            jts.tv_nsec = (long)(total_ns % 1000000000ull);
            if (pthread_timedjoin_np(ss->snap_thread, NULL, &jts) != 0) {
                (void)pthread_detach(ss->snap_thread);
                thread_joined = 0;
            }
        } else {
            (void)pthread_join(ss->snap_thread, NULL);
        }
        if (thread_joined) { pthread_mutex_destroy(&ss->snap_mu); pthread_cond_destroy(&ss->snap_cv); }
        ss->snap_thread_started = 0;
    }
    if (thread_joined && ss->snap_rgb) { free(ss->snap_rgb); ss->snap_rgb = NULL; }
    if (thread_joined && ss->snap_dir_fd >= 0) { close(ss->snap_dir_fd); ss->snap_dir_fd = -1; }
}

uint32_t dhw_sak_inc(SnapState *ss) {
    return atomic_fetch_add_explicit(&ss->active_sak_gen, 1u, memory_order_acq_rel) + 1u;
}

uint64_t dhw_snap_stat(const SnapState *ss, int field) {
    if (field == 0) return (uint64_t)atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire);
    if (field == 1) return (uint64_t)atomic_load_explicit(&ss->snap_post_load_hits, memory_order_acquire);
    if (field == 2) return (uint64_t)ss->snap_thread_started;
    if (field == 3) return (uint64_t)(int64_t)ss->snap_dir_fd;
    return 0;
}

int dhw_snap_submit(SnapState *ss, uint32_t scanout_sak_gen, const uint8_t *scanout_rgb, const char *name) {
    if (ss->snap_dir_fd < 0 || !ss->snap_thread_started) return -1;
    if (!scanout_rgb || scanout_sak_gen != atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire)) return -2;
    pthread_mutex_lock(&ss->snap_mu);
    if (ss->snap_busy || ss->snap_done) { pthread_mutex_unlock(&ss->snap_mu); return -3; }
    memcpy(ss->snap_rgb, scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
    snprintf(ss->snap_name, sizeof ss->snap_name, "%s", name);
    ss->snap_job_sak_gen = scanout_sak_gen;
    int tgt = (ss->snap_stall_post_load_ms > 0)
                  ? (int)(atomic_load_explicit(&ss->snap_post_load_hits, memory_order_acquire) + 1u)
                  : 0;
    ss->snap_done = 0;
    ss->snap_result = DHW_SNAP_ST_NONE;
    ss->snap_busy = 1;
    pthread_cond_signal(&ss->snap_cv);
    pthread_mutex_unlock(&ss->snap_mu);
    return tgt;
}

int dhw_snap_poll_done(SnapState *ss, uint32_t *out_gen, char *out_name, uint64_t name_cap) {
    if (!ss->snap_thread_started || pthread_mutex_trylock(&ss->snap_mu) != 0) return DHW_SNAP_ST_NONE;
    int res = DHW_SNAP_ST_NONE;
    if (ss->snap_done) {
        res = ss->snap_result;
        if (out_gen) *out_gen = ss->snap_job_sak_gen;
        if (out_name && name_cap > 0) snprintf(out_name, (size_t)name_cap, "%s", ss->snap_name);
        ss->snap_done = 0;
        ss->snap_busy = 0;
        pthread_cond_signal(&ss->snap_cv);
    }
    pthread_mutex_unlock(&ss->snap_mu);
    return res;
}

int dhw_snap_set_stall(SnapState *ss, int kind, int ms) {
    if (!ss->snap_thread_started) return -1;
    pthread_mutex_lock(&ss->snap_mu);
    if (kind == 1) ss->snap_stall_pre_linkat_ms = ms;
    else if (kind == 2) ss->snap_stall_post_load_ms = ms;
    pthread_mutex_unlock(&ss->snap_mu);
    return 0;
}

int dhw_snap_is_active(SnapState *ss) {
    if (!ss->snap_thread_started) return 0;
    pthread_mutex_lock(&ss->snap_mu);
    int active = (ss->snap_busy || ss->snap_done);
    pthread_mutex_unlock(&ss->snap_mu);
    return active;
}
