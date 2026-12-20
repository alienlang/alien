/* examples/alien_os/desktop_hw/desktop_hw_vmm_interactive_shim.c -- Razor-thin POSIX/pthread/socket/atomic
 * kernel-boundary shim for desktop_hw_vmm_interactive.aln (zero command/script parsing or reply policy). */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

int validate_safe_dir(const char *path) {
    if (!path || path[0] == '\0') return -1;
    int fd = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISDIR(st.st_mode) ||
        st.st_uid != geteuid() || (st.st_mode & 0022u) != 0u) {
        close(fd);
        return -1;
    }
    return fd;
}

static _Thread_local int g_last_io_errno = 0;

int64_t dhw_read_reg_file_nofollow(const char *path, uint8_t *buf, uint64_t max_sz) {
    g_last_io_errno = 0;
    if (!path || !buf) return -1;
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        g_last_io_errno = errno;
        return -2;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0 || (uint64_t)st.st_size > max_sz) {
        close(fd);
        return -1;
    }
    size_t sz = (size_t)st.st_size;
    if (sz > 0 && read_all_fd(fd, buf, sz) != 0) {
        close(fd);
        return -1;
    }
    close(fd);
    return (int64_t)sz;
}

const char *dhw_last_io_err(void) {
    return strerror(g_last_io_errno);
}

static void stall_ms_interruptible(InteractiveState *is, int ms) {
    if (ms <= 0) return;
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return;
    uint64_t total_ns = (uint64_t)ts.tv_nsec + (uint64_t)ms * 1000000ull;
    ts.tv_sec += (time_t)(total_ns / 1000000000ull);
    ts.tv_nsec = (long)(total_ns % 1000000000ull);
    pthread_mutex_lock(&is->snap_mu);
    while (!atomic_load_explicit(&is->snap_stop, memory_order_acquire)) {
        if (pthread_cond_timedwait(&is->snap_cv, &is->snap_mu, &ts) == ETIMEDOUT) break;
    }
    pthread_mutex_unlock(&is->snap_mu);
}

void dhw_sock_close_client(InteractiveState *is) {
    if (is->client_fd >= 0) {
        close(is->client_fd);
        is->client_fd = -1;
    }
}

static int send_all_sock(int fd, const uint8_t *buf, size_t n) {
    size_t off = 0;
    int retries = 0;
    while (off < n) {
        ssize_t w = send(fd, buf + off, n - off, MSG_NOSIGNAL);
        if (w > 0) { off += (size_t)w; retries = 0; continue; }
        if (w < 0 && errno == EINTR) continue;
        if (w < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            if (++retries > 20) return -1;
            struct pollfd pfd = {.fd = fd, .events = POLLOUT, .revents = 0};
            if (poll(&pfd, 1, 10) <= 0 || (pfd.revents & (POLLERR | POLLHUP | POLLNVAL))) return -1;
            continue;
        }
        return -1;
    }
    return 0;
}

int dhw_send_reply(InteractiveState *is, const char *msg) {
    if (is->client_fd >= 0) {
        if (send_all_sock(is->client_fd, (const uint8_t *)msg, strlen(msg)) != 0) {
            dhw_sock_close_client(is);
            return -1;
        }
    } else if (is->script_mode) {
        fputs(msg, stdout);
        fflush(stdout);
    }
    return 0;
}

int dhw_sock_accept(InteractiveState *is) {
    if (is->listen_fd < 0 || is->client_fd >= 0) return 0;
    struct pollfd pfd = {.fd = is->listen_fd, .events = POLLIN, .revents = 0};
    if (poll(&pfd, 1, 0) <= 0 || !(pfd.revents & POLLIN)) return 0;
    int cfd = accept4(is->listen_fd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC);
    if (cfd < 0) return 0;
    struct ucred cred;
    socklen_t clen = sizeof cred;
    if (getsockopt(cfd, SOL_SOCKET, SO_PEERCRED, &cred, &clen) == 0 && cred.uid == geteuid()) {
        is->client_fd = cfd;
        return 1;
    }
    close(cfd);
    return 0;
}

int64_t dhw_sock_read(InteractiveState *is, uint8_t *buf, uint64_t cap) {
    if (is->client_fd < 0) return 0;
    struct pollfd pfd = {.fd = is->client_fd, .events = POLLIN, .revents = 0};
    if (poll(&pfd, 1, 0) <= 0 || !(pfd.revents & (POLLIN | POLLHUP | POLLERR | POLLNVAL))) return 0;
    if (cap == 0) {
        if (pfd.revents & (POLLHUP | POLLERR | POLLNVAL)) { dhw_sock_close_client(is); return -1; }
        return 0;
    }
    ssize_t r = read(is->client_fd, buf, (size_t)cap);
    if (r > 0) return (int64_t)r;
    if (r == 0 || (r < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
        dhw_sock_close_client(is);
        return -1;
    }
    return 0;
}

static void *snap_writer_main(void *arg) {
    InteractiveState *is = (InteractiveState *)arg;
    sigset_t aset;
    sigemptyset(&aset);
    sigaddset(&aset, SIGALRM);
    pthread_sigmask(SIG_BLOCK, &aset, NULL);
    const size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    for (;;) {
        pthread_mutex_lock(&is->snap_mu);
        while ((!is->snap_busy || is->snap_done) && !atomic_load_explicit(&is->snap_stop, memory_order_acquire)) {
            pthread_cond_wait(&is->snap_cv, &is->snap_mu);
        }
        if (atomic_load_explicit(&is->snap_stop, memory_order_acquire)) {
            pthread_mutex_unlock(&is->snap_mu);
            break;
        }
        char target[72];
        memcpy(target, is->snap_name, sizeof target);
        uint32_t job_gen = is->snap_job_sak_gen;
        uint64_t seq = ++is->snap_seq;
        int stall_pre = is->snap_stall_pre_linkat_ms;
        int stall_post = is->snap_stall_post_load_ms;
        is->snap_stall_pre_linkat_ms = 0;
        is->snap_stall_post_load_ms = 0;
        pthread_mutex_unlock(&is->snap_mu);

        int res = DHW_SNAP_ST_IOERR;
        char tmp[128], hdr[64];
        snprintf(tmp, sizeof tmp, ".tmp.%ld.%" PRIu64, (long)getpid(), seq);
        int hlen = snprintf(hdr, sizeof hdr, "P6\n%u %u\n255\n", DHW_SCREEN_W, DHW_SCREEN_H);
        int fd = openat(is->snap_dir_fd, tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (fd >= 0 && hlen > 0) {
            int wrc = write_all_fd(fd, (const uint8_t *)hdr, (size_t)hlen);
            if (wrc == 0) wrc = write_all_fd(fd, is->snap_rgb, rgb_bytes);
            int stopped = atomic_load_explicit(&is->snap_stop, memory_order_acquire);
            if (wrc == 0 && !stopped && fsync(fd) != 0) wrc = -1;
            if (close(fd) != 0) wrc = -1;
            if (stopped) {
                (void)unlinkat(is->snap_dir_fd, tmp, 0);
                res = DHW_SNAP_ST_ABORTED;
            } else if (wrc != 0) {
                (void)unlinkat(is->snap_dir_fd, tmp, 0);
                res = DHW_SNAP_ST_IOERR;
            } else {
                if (stall_pre > 0) stall_ms_interruptible(is, stall_pre);
                uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
                if (cur_gen != job_gen || atomic_load_explicit(&is->snap_stop, memory_order_acquire)) {
                    (void)unlinkat(is->snap_dir_fd, tmp, 0);
                    res = DHW_SNAP_ST_ABORTED;
                } else {
                    if (stall_post > 0) {
                        atomic_fetch_add_explicit(&is->snap_post_load_hits, 1u, memory_order_acq_rel);
                        stall_ms_interruptible(is, stall_post);
                    }
                    if (atomic_load_explicit(&is->snap_stop, memory_order_acquire)) {
                        (void)unlinkat(is->snap_dir_fd, tmp, 0);
                        res = DHW_SNAP_ST_ABORTED;
                    } else {
                        int lrc = linkat(is->snap_dir_fd, tmp, is->snap_dir_fd, target, 0);
                        int lerr = errno;
                        (void)unlinkat(is->snap_dir_fd, tmp, 0);
                        if (lrc != 0) {
                            res = (lerr == EEXIST) ? DHW_SNAP_ST_EXISTS : DHW_SNAP_ST_IOERR;
                        } else if (atomic_load_explicit(&is->active_sak_gen, memory_order_acquire) != job_gen) {
                            (void)unlinkat(is->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_ABORTED;
                        } else if (fsync(is->snap_dir_fd) != 0) {
                            (void)unlinkat(is->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_IOERR;
                        } else if (atomic_load_explicit(&is->active_sak_gen, memory_order_acquire) != job_gen) {
                            (void)unlinkat(is->snap_dir_fd, target, 0);
                            res = DHW_SNAP_ST_ABORTED;
                        } else {
                            res = DHW_SNAP_ST_OK;
                        }
                    }
                }
            }
        } else if (fd >= 0) {
            (void)close(fd);
            (void)unlinkat(is->snap_dir_fd, tmp, 0);
        }
        pthread_mutex_lock(&is->snap_mu);
        is->snap_result = res;
        is->snap_done = 1;
        pthread_mutex_unlock(&is->snap_mu);
    }
    return NULL;
}

static int bind_anchored_unix_sock(InteractiveState *is, const char *sock_path) {
    const char *slash = strrchr(sock_path, '/');
    char dir_buf[512];
    const char *base = NULL;
    if (!slash) {
        snprintf(dir_buf, sizeof dir_buf, ".");
        base = sock_path;
    } else {
        size_t dlen = (size_t)(slash - sock_path);
        if (dlen == 0 || dlen >= sizeof dir_buf) return -1;
        memcpy(dir_buf, sock_path, dlen);
        dir_buf[dlen] = '\0';
        base = slash + 1;
    }
    if (!base || base[0] == '\0' || strcmp(base, ".") == 0 || strcmp(base, "..") == 0 ||
        strchr(base, '/') != NULL || strlen(base) >= sizeof(is->sock_base)) return -1;
    int dfd = validate_safe_dir(dir_buf);
    if (dfd < 0) return -1;
    int lfd = socket(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (lfd < 0) { close(dfd); return -1; }
    struct sockaddr_un addr;
    memset(&addr, 0, sizeof addr);
    addr.sun_family = AF_UNIX;
    if (strlen(base) >= sizeof(addr.sun_path)) { close(lfd); close(dfd); return -1; }
    memcpy(addr.sun_path, base, strlen(base) + 1);
    int saved_cwd = open(".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (saved_cwd < 0) { close(lfd); close(dfd); return -1; }
    if (fchdir(dfd) != 0) { close(saved_cwd); close(lfd); close(dfd); return -1; }
    mode_t old_um = umask(0177);
    int brc = bind(lfd, (struct sockaddr *)&addr, (socklen_t)sizeof(addr));
    umask(old_um);
    int chc = fchdir(saved_cwd);
    close(saved_cwd);
    if (brc != 0 || chc != 0 || listen(lfd, 4) != 0) {
        if (brc == 0) (void)unlinkat(dfd, base, 0);
        close(lfd); close(dfd); return -1;
    }
    is->sock_dir_fd = dfd;
    is->listen_fd = lfd;
    memcpy(is->sock_base, base, strlen(base) + 1);
    return 0;
}

int interactive_init(InteractiveState *is, const VmmOpts *o) {
    memset(is, 0, sizeof *is);
    is->sock_dir_fd = -1;
    is->snap_dir_fd = -1;
    is->listen_fd = -1;
    is->client_fd = -1;
    is->ptr_auth = o->ptr_auth ? 1 : 0;
    is->script_mode = o->input_script ? 1 : 0;
    atomic_init(&is->active_sak_gen, 0u);
    atomic_init(&is->snap_post_load_hits, 0u);
    atomic_init(&is->snap_stop, 0);
    if (!o->interactive_sock && !o->input_script) return 0;
    is->enabled = 1;
    if (o->snap_dir) {
        is->snap_dir_fd = validate_safe_dir(o->snap_dir);
        if (is->snap_dir_fd < 0) {
            fprintf(stderr, "desktop_hw_vmm: unsafe --snap-dir %s\n", o->snap_dir);
            return -1;
        }
        is->snap_rgb = (uint8_t *)malloc((size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
        if (!is->snap_rgb) { close(is->snap_dir_fd); is->snap_dir_fd = -1; return -1; }
        pthread_condattr_t cattr;
        if (pthread_mutex_init(&is->snap_mu, NULL) != 0) {
            free(is->snap_rgb); is->snap_rgb = NULL; close(is->snap_dir_fd); is->snap_dir_fd = -1; return -1;
        }
        if (pthread_condattr_init(&cattr) != 0 ||
            pthread_condattr_setclock(&cattr, CLOCK_MONOTONIC) != 0 ||
            pthread_cond_init(&is->snap_cv, &cattr) != 0) {
            (void)pthread_condattr_destroy(&cattr);
            pthread_mutex_destroy(&is->snap_mu);
            free(is->snap_rgb); is->snap_rgb = NULL; close(is->snap_dir_fd); is->snap_dir_fd = -1; return -1;
        }
        (void)pthread_condattr_destroy(&cattr);
        if (pthread_create(&is->snap_thread, NULL, snap_writer_main, is) != 0) {
            pthread_cond_destroy(&is->snap_cv); pthread_mutex_destroy(&is->snap_mu);
            free(is->snap_rgb); is->snap_rgb = NULL; close(is->snap_dir_fd); is->snap_dir_fd = -1; return -1;
        }
        is->snap_thread_started = 1;
    }
    if (o->interactive_sock && bind_anchored_unix_sock(is, o->interactive_sock) != 0) {
        fprintf(stderr, "desktop_hw_vmm: cannot bind safe --interactive-sock %s\n", o->interactive_sock);
        interactive_cleanup(is);
        return -1;
    }
    return 0;
}

void interactive_cleanup(InteractiveState *is) {
    int thread_joined = 1;
    if (is->snap_thread_started) {
        pthread_mutex_lock(&is->snap_mu);
        atomic_store_explicit(&is->snap_stop, 1, memory_order_release);
        pthread_cond_broadcast(&is->snap_cv);
        pthread_mutex_unlock(&is->snap_mu);
        struct timespec jts;
        if (clock_gettime(CLOCK_REALTIME, &jts) == 0) {
            uint64_t total_ns = (uint64_t)jts.tv_nsec + 200000000ull;
            jts.tv_sec += (time_t)(total_ns / 1000000000ull);
            jts.tv_nsec = (long)(total_ns % 1000000000ull);
            if (pthread_timedjoin_np(is->snap_thread, NULL, &jts) != 0) {
                (void)pthread_detach(is->snap_thread);
                thread_joined = 0;
            }
        } else {
            (void)pthread_join(is->snap_thread, NULL);
        }
        if (thread_joined) { pthread_mutex_destroy(&is->snap_mu); pthread_cond_destroy(&is->snap_cv); }
        is->snap_thread_started = 0;
    }
    if (thread_joined && is->snap_rgb) { free(is->snap_rgb); is->snap_rgb = NULL; }
    dhw_sock_close_client(is);
    if (is->listen_fd >= 0) { close(is->listen_fd); is->listen_fd = -1; }
    if (is->sock_dir_fd >= 0) {
        if (is->sock_base[0] != '\0') (void)unlinkat(is->sock_dir_fd, is->sock_base, 0);
        close(is->sock_dir_fd);
        is->sock_dir_fd = -1;
    }
    if (thread_joined && is->snap_dir_fd >= 0) { close(is->snap_dir_fd); is->snap_dir_fd = -1; }
    is->enabled = 0;
}

void interactive_trigger_sak(InteractiveState *is) {
    (void)atomic_fetch_add_explicit(&is->active_sak_gen, 1u, memory_order_acq_rel);
    is->fifo_head = 0u;
    is->fifo_len = 0u;
    is->claimed_valid = 0;
    is->timer_redraw_pending = 0;
    memset(&is->claimed_ev, 0, sizeof is->claimed_ev);
    if (!is->lock_pending) {
        is->lock_pending = 1;
        is->lock_deadline_ns = now_ns() + 500000000ull;
    }
}

int interactive_check_watchdog(InteractiveState *is) {
    if (!is->enabled || !is->lock_pending) return 0;
    if (now_ns() >= is->lock_deadline_ns) {
        is->lock_pending = 0;
        is->watchdog_tripped = 1;
        is->quit_requested = 1;
        (void)dhw_send_reply(is, "(err watchdog_lock_timeout)\n");
        return -1;
    }
    return 0;
}

int dhw_fifo_enqueue(InteractiveState *is, uint32_t type, uint32_t code, uint32_t val,
                     uint32_t time_ms, uint32_t *seq_out) {
    if (is->fifo_len >= DHW_INP_FIFO_CAP || is->next_ev_seq >= 0x7FFFFFFEu) return -1;
    uint32_t seq = ++is->next_ev_seq;
    uint32_t idx = (is->fifo_head + is->fifo_len) % DHW_INP_FIFO_CAP;
    is->fifo[idx] = (InpEvent){type, code, val, time_ms, seq,
                               atomic_load_explicit(&is->active_sak_gen, memory_order_acquire)};
    ++is->fifo_len;
    if (seq_out) *seq_out = seq;
    return 0;
}

int64_t dhw_is_claim_ev(InteractiveState *is) {
    if (is->fifo_len > 0u) {
        is->claimed_ev = is->fifo[is->fifo_head];
        is->fifo_head = (is->fifo_head + 1u) % DHW_INP_FIFO_CAP;
        --is->fifo_len;
        is->claimed_valid = 1;
        return (int64_t)is->claimed_ev.time_ms;
    }
    is->claimed_valid = 0;
    memset(&is->claimed_ev, 0, sizeof is->claimed_ev);
    return -1;
}

uint64_t dhw_is_get(const InteractiveState *is, int field) {
    switch (field) {
    case 0: return (uint64_t)is->fifo_len;
    case 1: return (uint64_t)is->next_ev_seq;
    case 2: return (uint64_t)is->ptr_auth;
    case 3: return (uint64_t)atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
    case 4: return (uint64_t)is->lock_completed_gen;
    case 5: return (uint64_t)is->route_commit_ok;
    case 6: return (uint64_t)is->route_commit_drop;
    case 7: return (uint64_t)is->eintr_count;
    case 8: return (uint64_t)atomic_load_explicit(&is->snap_post_load_hits, memory_order_acquire);
    case 9: return (uint64_t)(is->client_fd >= 0 ? 1 : 0);
    case 10: return (uint64_t)is->quit_requested;
    case 11: return (uint64_t)is->snap_thread_started;
    case 12: return (uint64_t)is->enabled;
    case 13: return (uint64_t)is->lock_pending;
    case 14: return is->lock_deadline_ns;
    case 15: return (uint64_t)is->sak_hook;
    case 16: return (uint64_t)is->timer_redraw_pending;
    case 17: return (uint64_t)is->watchdog_tripped;
    case 18: return (uint64_t)is->claimed_valid;
    case 19: return (uint64_t)is->claimed_ev.type;
    case 20: return (uint64_t)is->claimed_ev.code;
    case 21: return (uint64_t)is->claimed_ev.val;
    case 22: return (uint64_t)is->claimed_ev.time_ms;
    case 23: return (uint64_t)is->claimed_ev.ev_seq;
    case 24: return (uint64_t)is->claimed_ev.ev_sak_gen;
    default: return 0;
    }
}

void dhw_is_set(InteractiveState *is, int field, uint64_t val) {
    switch (field) {
    case 4: is->lock_completed_gen = (uint32_t)val; break;
    case 5: ++is->route_commit_ok; break;
    case 6: ++is->route_commit_drop; break;
    case 10: is->quit_requested = (int)val; break;
    case 13: is->lock_pending = (int)val; break;
    case 15: is->sak_hook = (int)val; break;
    case 16: is->timer_redraw_pending = (int)val; break;
    default: break;
    }
}

int dhw_snap_submit(InteractiveState *is, int have_scanout, uint32_t scanout_sak_gen,
                    const uint8_t *scanout_rgb, const char *name) {
    if (is->snap_dir_fd < 0 || !is->snap_thread_started) return -1;
    uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
    if (is->lock_pending || !have_scanout || !scanout_rgb || scanout_sak_gen != cur_gen) return -2;
    pthread_mutex_lock(&is->snap_mu);
    if (is->snap_busy || is->snap_done) { pthread_mutex_unlock(&is->snap_mu); return -3; }
    memcpy(is->snap_rgb, scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
    snprintf(is->snap_name, sizeof is->snap_name, "%s", name);
    is->snap_job_sak_gen = scanout_sak_gen;
    int tgt = (is->snap_stall_post_load_ms > 0)
                  ? (int)(atomic_load_explicit(&is->snap_post_load_hits, memory_order_acquire) + 1u)
                  : 0;
    is->snap_done = 0;
    is->snap_result = DHW_SNAP_ST_NONE;
    is->snap_busy = 1;
    pthread_cond_signal(&is->snap_cv);
    pthread_mutex_unlock(&is->snap_mu);
    return tgt;
}

int dhw_snap_poll_done(InteractiveState *is, uint32_t *out_gen, char *out_name, uint64_t name_cap) {
    if (!is->snap_thread_started || pthread_mutex_trylock(&is->snap_mu) != 0) return DHW_SNAP_ST_NONE;
    int res = DHW_SNAP_ST_NONE;
    if (is->snap_done) {
        res = is->snap_result;
        if (out_gen) *out_gen = is->snap_job_sak_gen;
        if (out_name && name_cap > 0) snprintf(out_name, (size_t)name_cap, "%s", is->snap_name);
        is->snap_done = 0;
        is->snap_busy = 0;
        pthread_cond_signal(&is->snap_cv);
    }
    pthread_mutex_unlock(&is->snap_mu);
    return res;
}

int dhw_snap_set_stall(InteractiveState *is, int kind, int ms) {
    if (!is->snap_thread_started) return -1;
    pthread_mutex_lock(&is->snap_mu);
    if (kind == 1) is->snap_stall_pre_linkat_ms = ms;
    else if (kind == 2) is->snap_stall_post_load_ms = ms;
    pthread_mutex_unlock(&is->snap_mu);
    return 0;
}

int dhw_snap_is_active(InteractiveState *is) {
    if (!is->snap_thread_started) return 0;
    pthread_mutex_lock(&is->snap_mu);
    int active = (is->snap_busy || is->snap_done);
    pthread_mutex_unlock(&is->snap_mu);
    return active;
}

void dhw_snap_unlink(InteractiveState *is, const char *name) {
    if (is->snap_dir_fd >= 0 && name && name[0] != '\0') (void)unlinkat(is->snap_dir_fd, name, 0);
}
