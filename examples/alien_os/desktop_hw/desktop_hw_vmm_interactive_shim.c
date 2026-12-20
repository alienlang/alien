/* examples/alien_os/desktop_hw/desktop_hw_vmm_interactive_shim.c -- Off-loop SNAP writer pthread
 * (lifecycle, atomic SAK/stat, submit/poll/stall, AF_UNIX bind & SO_PEERCRED live in Pure Alien + Alien-S). */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

_Static_assert(sizeof(SnapState) == 240u &&
               offsetof(SnapState, active_sak_gen) == 0u &&
               offsetof(SnapState, snap_post_load_hits) == 8u &&
               offsetof(SnapState, snap_stop) == 16u &&
               offsetof(SnapState, snap_seq) == 24u &&
               offsetof(SnapState, snap_rgb) == 32u &&
               offsetof(SnapState, snap_dir_fd) == 40u &&
               offsetof(SnapState, snap_thread_started) == 44u &&
               offsetof(SnapState, snap_busy) == 48u &&
               offsetof(SnapState, snap_done) == 52u &&
               offsetof(SnapState, snap_result) == 56u &&
               offsetof(SnapState, snap_job_sak_gen) == 60u &&
               offsetof(SnapState, snap_stall_pre_linkat_ms) == 64u &&
               offsetof(SnapState, snap_stall_post_load_ms) == 68u &&
               offsetof(SnapState, snap_name) == 72u &&
               offsetof(SnapState, snap_thread) == 144u &&
               offsetof(SnapState, snap_mu) == 152u &&
               offsetof(SnapState, snap_cv) == 192u &&
               sizeof(pthread_mutex_t) == 40u && sizeof(pthread_cond_t) == 48u &&
               sizeof(pthread_t) == 8u,
               "SnapState layout must match desktop_hw_vmm_snap.aln and desktop_hw_vmm_atomics.aln");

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
            int stopped = (atomic_load_explicit(&ss->snap_stop, memory_order_acquire) != 0);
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
                uint32_t cur_gen = (uint32_t)atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire);
                if (cur_gen != job_gen || atomic_load_explicit(&ss->snap_stop, memory_order_acquire)) {
                    (void)unlinkat(ss->snap_dir_fd, tmp, 0);
                    res = DHW_SNAP_ST_ABORTED;
                } else {
                    if (stall_post > 0) {
                        atomic_fetch_add_explicit(&ss->snap_post_load_hits, 1ull, memory_order_acq_rel);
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
                        } else if ((uint32_t)atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire) != job_gen) {
                            (void)unlinkat(ss->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_ABORTED;
                        } else if (fsync(ss->snap_dir_fd) != 0) {
                            (void)unlinkat(ss->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_IOERR;
                        } else if ((uint32_t)atomic_load_explicit(&ss->active_sak_gen, memory_order_acquire) != job_gen) {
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

int dhw_snap_spawn_thread(SnapState *ss) {
    return pthread_create(&ss->snap_thread, NULL, snap_writer_main, ss) == 0 ? 0 : -1;
}
