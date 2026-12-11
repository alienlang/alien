/* examples/alien_os/desktop_hw/desktop_hw_vmm_interactive.c -- Trusted-VMM interactive fixture,
 * safe directory custody, anchored Unix socket (SO_PEERCRED), lock-free SAK, & off-loop atomic SNAP. */
#include "desktop_hw_vmm_internal.h"

#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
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

static int valid_snap_name(const char *name) {
    if (!name || name[0] == '\0') return 0;
    unsigned char c0 = (unsigned char)name[0];
    if (!isalnum(c0)) return 0; /* Rejects leading '.', '/', etc. */
    size_t n = 0;
    while (name[n] != '\0') {
        unsigned char c = (unsigned char)name[n];
        if (n >= 64u) return 0;
        if (!(isalnum(c) || c == '.' || c == '_' || c == '-')) return 0;
        ++n;
    }
    return (n >= 1u && n <= 64u);
}

/* Interruptible stall on snap_cv: honors full delay while running, wakes immediately on snap_stop. */
static void stall_ms_interruptible(InteractiveState *is, int ms) {
    if (ms <= 0) return;
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return;
    uint64_t add_ns = (uint64_t)ms * 1000000ull;
    uint64_t total_ns = (uint64_t)ts.tv_nsec + add_ns;
    ts.tv_sec += (time_t)(total_ns / 1000000000ull);
    ts.tv_nsec = (long)(total_ns % 1000000000ull);
    pthread_mutex_lock(&is->snap_mu);
    while (!atomic_load_explicit(&is->snap_stop, memory_order_acquire)) {
        int rc = pthread_cond_timedwait(&is->snap_cv, &is->snap_mu, &ts);
        if (rc == ETIMEDOUT) break;
    }
    pthread_mutex_unlock(&is->snap_mu);
}

static void close_client(InteractiveState *is) {
    if (is->client_fd >= 0) {
        close(is->client_fd);
        is->client_fd = -1;
    }
    is->client_rx_len = 0;
    is->client_rx_discard = 0;
    is->pending_head = 0;
    is->pending_len = 0;
    is->wait_kind = 0;
    is->wait_target = 0u;
    is->wait_flushes_base = 0u;
}

static int send_all_sock(int fd, const uint8_t *buf, size_t n) {
    size_t off = 0;
    int retries = 0;
    while (off < n) {
        ssize_t w = send(fd, buf + off, n - off, MSG_NOSIGNAL);
        if (w > 0) {
            off += (size_t)w;
            retries = 0;
            continue;
        }
        if (w < 0 && errno == EINTR) continue;
        if (w < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            if (++retries > 20) return -1;
            struct pollfd pfd = {.fd = fd, .events = POLLOUT, .revents = 0};
            int pr = poll(&pfd, 1, 10);
            if (pr <= 0 || (pfd.revents & (POLLERR | POLLHUP | POLLNVAL))) return -1;
            continue;
        }
        return -1;
    }
    return 0;
}

static void send_reply(InteractiveState *is, const char *msg) {
    if (is->client_fd >= 0) {
        size_t n = strlen(msg);
        if (send_all_sock(is->client_fd, (const uint8_t *)msg, n) != 0) {
            close_client(is);
        }
    } else if (is->script_lines) {
        fputs(msg, stdout);
        fflush(stdout);
    }
}

/* ---- Strict range-safe command token parsers (zero sscanf) ---- */
static int parse_tok_u32(const char **pp, uint32_t *out) {
    const char *s = *pp;
    if (!s || s[0] < '0' || s[0] > '9') return -1;
    char *end = NULL;
    errno = 0;
    uintmax_t v = strtoumax(s, &end, 10);
    if (errno != 0 || !end || end == s || v > UINT32_MAX) return -1;
    if (*end != '\0' && *end != ' ') return -1;
    *out = (uint32_t)v;
    *pp = (*end == ' ') ? (end + 1) : end;
    return 0;
}

static int parse_tok_i32(const char **pp, int32_t *out) {
    const char *s = *pp;
    if (!s) return -1;
    if (s[0] == '-') {
        if (s[1] < '0' || s[1] > '9') return -1;
    } else if (s[0] < '0' || s[0] > '9') {
        return -1;
    }
    char *end = NULL;
    errno = 0;
    intmax_t v = strtoimax(s, &end, 10);
    if (errno != 0 || !end || end == s || v < INT32_MIN || v > INT32_MAX) return -1;
    if (*end != '\0' && *end != ' ') return -1;
    *out = (int32_t)v;
    *pp = (*end == ' ') ? (end + 1) : end;
    return 0;
}

static int parse_tok_word(const char **pp, char *out, size_t out_sz) {
    const char *s = *pp;
    if (!s || *s == '\0' || *s == ' ') return -1;
    size_t n = 0;
    while (s[n] != '\0' && s[n] != ' ') {
        if (n + 1u >= out_sz) return -1;
        out[n] = s[n];
        ++n;
    }
    out[n] = '\0';
    *pp = (s[n] == ' ') ? (s + n + 1) : (s + n);
    return 0;
}

static int parse_tok_end(const char *p) {
    return (p && *p == '\0') ? 0 : -1;
}

static void *snap_writer_main(void *arg) {
    InteractiveState *is = (InteractiveState *)arg;
    /* Keep SIGALRM blocked in writer thread. */
    sigset_t aset;
    sigemptyset(&aset);
    sigaddset(&aset, SIGALRM);
    pthread_sigmask(SIG_BLOCK, &aset, NULL);

    const size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    for (;;) {
        pthread_mutex_lock(&is->snap_mu);
        /* Wait until a fresh job is queued (snap_busy == 1 && snap_done == 0) or stop requested. */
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
        char tmp[128];
        snprintf(tmp, sizeof tmp, ".tmp.%ld.%" PRIu64, (long)getpid(), seq);

        char hdr[64];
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
                /* Re-check active_sak_gen atomically before no-replace linkat(). */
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
                        } else {
                            /* Post-linkat generation re-check: clean up newly created file if SAK moved. */
                            uint32_t post_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
                            if (post_gen != job_gen) {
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
            }
        } else if (fd >= 0) {
            (void)close(fd);
            (void)unlinkat(is->snap_dir_fd, tmp, 0);
        }

        /* Keep snap_busy = 1 until VMM consumes snap_done and sends the reply (Sol M7). */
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
        strchr(base, '/') != NULL || strlen(base) >= sizeof(is->sock_base)) {
        return -1;
    }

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

    if (fchdir(dfd) != 0) {
        close(saved_cwd); close(lfd); close(dfd); return -1;
    }
    /* NEVER pre-unlink an arbitrary existing basename; fail closed if base already exists (Sol M6). */
    mode_t old_um = umask(0177);
    int brc = bind(lfd, (struct sockaddr *)&addr, (socklen_t)sizeof(addr));
    umask(old_um);
    int chc = fchdir(saved_cwd);
    close(saved_cwd);
    if (brc != 0 || chc != 0 || listen(lfd, 4) != 0) {
        if (brc == 0) (void)unlinkat(dfd, base, 0);
        close(lfd);
        close(dfd);
        return -1;
    }

    is->sock_dir_fd = dfd;
    is->listen_fd = lfd;
    memcpy(is->sock_base, base, strlen(base) + 1);
    return 0;
}

static int load_input_script(InteractiveState *is, const char *path) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0 || st.st_size > 1024 * 1024) {
        close(fd); return -1;
    }
    size_t sz = (size_t)st.st_size;
    char *buf = (char *)malloc(sz + 1u);
    if (!buf) { close(fd); return -1; }
    if (sz > 0 && read_all_fd(fd, (uint8_t *)buf, sz) != 0) { free(buf); close(fd); return -1; }
    close(fd);
    buf[sz] = '\0';

    int cap = 64, cnt = 0;
    char **lines = (char **)malloc((size_t)cap * sizeof(char *));
    if (!lines) { free(buf); return -1; }
    char *p = buf;
    while (*p != '\0') {
        char *nl = strchr(p, '\n');
        size_t llen = nl ? (size_t)(nl - p) : strlen(p);
        while (llen > 0 && (p[llen - 1] == '\r' || p[llen - 1] == ' ')) --llen;
        if (llen > 0 && p[0] != '#') {
            if (cnt >= cap) {
                cap *= 2;
                char **nlines = (char **)realloc(lines, (size_t)cap * sizeof(char *));
                if (!nlines) {
                    for (int j = 0; j < cnt; ++j) free(lines[j]);
                    free(lines); free(buf); return -1;
                }
                lines = nlines;
            }
            lines[cnt] = (char *)malloc(llen + 1u);
            if (!lines[cnt]) {
                for (int j = 0; j < cnt; ++j) free(lines[j]);
                free(lines); free(buf); return -1;
            }
            memcpy(lines[cnt], p, llen);
            lines[cnt][llen] = '\0';
            ++cnt;
        }
        p = nl ? (nl + 1) : (p + strlen(p));
    }
    free(buf);
    is->script_lines = lines;
    is->script_count = cnt;
    is->script_idx = 0;
    return 0;
}

int interactive_init(InteractiveState *is, const VmmOpts *o) {
    memset(is, 0, sizeof *is);
    is->sock_dir_fd = -1;
    is->snap_dir_fd = -1;
    is->listen_fd = -1;
    is->client_fd = -1;
    is->ptr_auth = o->ptr_auth ? 1 : 0;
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
        size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
        is->snap_rgb = (uint8_t *)malloc(rgb_bytes);
        if (!is->snap_rgb) { close(is->snap_dir_fd); is->snap_dir_fd = -1; return -1; }
        pthread_condattr_t cattr;
        if (pthread_mutex_init(&is->snap_mu, NULL) != 0) {
            free(is->snap_rgb); is->snap_rgb = NULL;
            close(is->snap_dir_fd); is->snap_dir_fd = -1;
            return -1;
        }
        if (pthread_condattr_init(&cattr) != 0 ||
            pthread_condattr_setclock(&cattr, CLOCK_MONOTONIC) != 0 ||
            pthread_cond_init(&is->snap_cv, &cattr) != 0) {
            (void)pthread_condattr_destroy(&cattr);
            pthread_mutex_destroy(&is->snap_mu);
            free(is->snap_rgb); is->snap_rgb = NULL;
            close(is->snap_dir_fd); is->snap_dir_fd = -1;
            return -1;
        }
        (void)pthread_condattr_destroy(&cattr);
        if (pthread_create(&is->snap_thread, NULL, snap_writer_main, is) != 0) {
            pthread_cond_destroy(&is->snap_cv);
            pthread_mutex_destroy(&is->snap_mu);
            free(is->snap_rgb); is->snap_rgb = NULL;
            close(is->snap_dir_fd); is->snap_dir_fd = -1;
            return -1;
        }
        is->snap_thread_started = 1;
    }
    if (o->interactive_sock) {
        if (bind_anchored_unix_sock(is, o->interactive_sock) != 0) {
            fprintf(stderr, "desktop_hw_vmm: cannot bind safe --interactive-sock %s\n", o->interactive_sock);
            interactive_cleanup(is);
            return -1;
        }
    }
    if (o->input_script) {
        if (load_input_script(is, o->input_script) != 0) {
            fprintf(stderr, "desktop_hw_vmm: cannot load --input-script %s\n", o->input_script);
            interactive_cleanup(is);
            return -1;
        }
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
            uint64_t total_ns = (uint64_t)jts.tv_nsec + 200000000ull; /* 200 ms bounded join */
            jts.tv_sec += (time_t)(total_ns / 1000000000ull);
            jts.tv_nsec = (long)(total_ns % 1000000000ull);
            if (pthread_timedjoin_np(is->snap_thread, NULL, &jts) != 0) {
                (void)pthread_detach(is->snap_thread);
                thread_joined = 0;
            }
        } else {
            (void)pthread_join(is->snap_thread, NULL);
        }
        if (thread_joined) {
            pthread_mutex_destroy(&is->snap_mu);
            pthread_cond_destroy(&is->snap_cv);
        }
        is->snap_thread_started = 0;
    }
    if (thread_joined && is->snap_rgb) { free(is->snap_rgb); is->snap_rgb = NULL; }
    close_client(is);
    if (is->listen_fd >= 0) { close(is->listen_fd); is->listen_fd = -1; }
    if (is->sock_dir_fd >= 0) {
        if (is->sock_base[0] != '\0') (void)unlinkat(is->sock_dir_fd, is->sock_base, 0);
        close(is->sock_dir_fd);
        is->sock_dir_fd = -1;
    }
    if (thread_joined && is->snap_dir_fd >= 0) { close(is->snap_dir_fd); is->snap_dir_fd = -1; }
    if (is->script_lines) {
        for (int i = 0; i < is->script_count; ++i) free(is->script_lines[i]);
        free(is->script_lines);
        is->script_lines = NULL;
    }
    is->enabled = 0;
}

/* Lock-free priority SAK cut: NEVER acquires snap_mu or blocks on filesystem I/O. */
void interactive_trigger_sak(InteractiveState *is) {
    uint32_t new_gen = atomic_fetch_add_explicit(&is->active_sak_gen, 1u, memory_order_acq_rel) + 1u;
    is->fifo_head = 0u;
    is->fifo_len = 0u;
    is->claimed_valid = 0;
    is->timer_redraw_pending = 0;
    memset(&is->claimed_ev, 0, sizeof is->claimed_ev);
    /* Preserve earliest active lock watchdog deadline on repeated SAKs (Opus M3). */
    if (!is->lock_pending) {
        is->lock_pending = 1;
        is->lock_deadline_ns = now_ns() + 500000000ull; /* 500 ms lock watchdog */
    }
    (void)new_gen;
}

static int fifo_enqueue(InteractiveState *is, uint32_t type, uint32_t code, uint32_t val,
                        uint32_t time_ms, uint32_t *seq_out) {
    if (is->fifo_len >= DHW_INP_FIFO_CAP) return -1;
    if (is->next_ev_seq >= 0x7FFFFFFEu) return -1; /* Fail closed on 2^31-1 wrap */
    uint32_t seq = ++is->next_ev_seq;
    uint32_t idx = (is->fifo_head + is->fifo_len) % DHW_INP_FIFO_CAP;
    is->fifo[idx] = (InpEvent){
        .type = type,
        .code = code,
        .val = val,
        .time_ms = time_ms,
        .ev_seq = seq,
        .ev_sak_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire)
    };
    ++is->fifo_len;
    if (seq_out) *seq_out = seq;
    return 0;
}

static void handle_command_line(InteractiveState *is, GpuState *gpu, const char *line) {
    char reply[320];
    if (strncmp(line, "PTR ", 4) == 0) {
        const char *p = line + 4;
        int32_t x = 0, y = 0;
        uint32_t btn = 0, down = 0, ms = 0;
        if (parse_tok_i32(&p, &x) != 0 || parse_tok_i32(&p, &y) != 0 ||
            parse_tok_u32(&p, &btn) != 0 || parse_tok_u32(&p, &down) != 0 ||
            parse_tok_u32(&p, &ms) != 0 || parse_tok_end(p) != 0 ||
            down > 1u || btn > 255u) {
            send_reply(is, "(err bad_ptr)\n");
            return;
        }
        uint32_t seq = 0;
        if (btn > 0u) {
            if (is->fifo_len + 2u > DHW_INP_FIFO_CAP || is->next_ev_seq >= 0x7FFFFFFDu) {
                send_reply(is, "(err fifo_full)\n");
                return;
            }
            if (fifo_enqueue(is, DHW_INP_PTR_MOVE, (uint32_t)x, (uint32_t)y, ms, &seq) != 0) {
                send_reply(is, "(err fifo_full)\n");
                return;
            }
            uint32_t bcode = btn | (is->ptr_auth ? DHW_PTR_AUTH_BIT : 0u);
            if (fifo_enqueue(is, DHW_INP_PTR_BTN, bcode, down, ms, &seq) != 0) {
                send_reply(is, "(err fifo_full)\n");
                return;
            }
        } else {
            if (fifo_enqueue(is, DHW_INP_PTR_MOVE, (uint32_t)x, (uint32_t)y, ms, &seq) != 0) {
                send_reply(is, "(err fifo_full)\n");
                return;
            }
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strncmp(line, "MOVE ", 5) == 0) {
        const char *p = line + 5;
        int32_t x = 0, y = 0;
        uint32_t ms = 0, seq = 0;
        if (parse_tok_i32(&p, &x) != 0 || parse_tok_i32(&p, &y) != 0 ||
            parse_tok_u32(&p, &ms) != 0 || parse_tok_end(p) != 0) {
            send_reply(is, "(err bad_move)\n");
            return;
        }
        if (fifo_enqueue(is, DHW_INP_PTR_MOVE, (uint32_t)x, (uint32_t)y, ms, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strncmp(line, "NOOP ", 5) == 0) {
        const char *p = line + 5;
        uint32_t ms = 0, seq = 0;
        if (parse_tok_u32(&p, &ms) != 0 || parse_tok_end(p) != 0) {
            send_reply(is, "(err bad_noop)\n");
            return;
        }
        if (fifo_enqueue(is, DHW_EV_KEY, 0u, 0u, ms, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strncmp(line, "ROUTE_ONLY ", 11) == 0) {
        const char *p = line + 11;
        uint32_t ms = 0, seq = 0;
        if (parse_tok_u32(&p, &ms) != 0 || parse_tok_end(p) != 0) {
            send_reply(is, "(err bad_route)\n");
            return;
        }
        if (fifo_enqueue(is, DHW_EV_KEY, DHW_KEY_E, 0u, ms, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strcmp(line, "TIMER_REDRAW") == 0) {
        /* True timer-driven redraw: sets GPU timer tick with NO claimed input event (ev_seq == 0). */
        is->timer_redraw_pending = 1;
        send_reply(is, "(ok timer_redraw)\n");
    } else if (strncmp(line, "PASS ", 5) == 0) {
        const char *sp = strrchr(line + 5, ' ');
        if (!sp || sp == line + 5) { send_reply(is, "(err bad_pass)\n"); return; }
        const char *p = sp + 1;
        uint32_t ms = 0;
        if (parse_tok_u32(&p, &ms) != 0 || parse_tok_end(p) != 0 || ms > UINT32_MAX - 10u) {
            send_reply(is, "(err bad_pass)\n");
            return;
        }
        size_t plen = (size_t)(sp - (line + 5));
        if (plen == 0 || plen + 1u > DHW_INP_FIFO_CAP - is->fifo_len ||
            is->next_ev_seq > 0x7FFFFFFEu - (uint32_t)(plen + 1u)) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        uint32_t seq = 0;
        for (size_t i = 0; i < plen; ++i) {
            if (fifo_enqueue(is, DHW_EV_CHAR, (uint32_t)(unsigned char)line[5 + i], 1u, ms, &seq) != 0) {
                send_reply(is, "(err fifo_full)\n");
                return;
            }
        }
        if (fifo_enqueue(is, DHW_EV_KEY, DHW_KEY_ENTER, 1u, ms + 10u, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strcmp(line, "SAK") == 0) {
        interactive_trigger_sak(is);
        /* Cancel pending ordinary/snap waits so priority SAK + follow-up WAIT_LOCK never stall. */
        if (is->wait_kind == 1 || is->wait_kind == 3 || is->wait_kind == 4 || is->wait_kind == 5) {
            is->wait_kind = 0;
        }
        uint32_t gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
        snprintf(reply, sizeof reply, "(accepted sak %u)\n", gen);
        send_reply(is, reply);
    } else if (strncmp(line, "WAIT_FLUSH ", 11) == 0) {
        const char *p = line + 11;
        uint32_t target = 0;
        if (parse_tok_u32(&p, &target) != 0 || parse_tok_end(p) != 0) {
            send_reply(is, "(err bad_wait)\n");
            return;
        }
        is->wait_kind = 1;
        is->wait_target = target;
        is->wait_flushes_base = gpu->flushes;
    } else if (strncmp(line, "WAIT_LOCK ", 10) == 0) {
        const char *p = line + 10;
        uint32_t gen = 0;
        if (parse_tok_u32(&p, &gen) != 0 || parse_tok_end(p) != 0) {
            send_reply(is, "(err bad_wait)\n");
            return;
        }
        is->wait_kind = 2;
        is->wait_target = gen;
    } else if (strncmp(line, "WAIT_ROUTE ", 11) == 0) {
        const char *p = line + 11;
        uint32_t cnt = 0;
        if (parse_tok_u32(&p, &cnt) != 0 || parse_tok_end(p) != 0) {
            send_reply(is, "(err bad_wait)\n");
            return;
        }
        is->wait_kind = 3;
        is->wait_target = cnt;
    } else if (strcmp(line, "WAIT_SNAP") == 0) {
        if (is->snap_thread_started) {
            pthread_mutex_lock(&is->snap_mu);
            int active = (is->snap_busy || is->snap_done);
            pthread_mutex_unlock(&is->snap_mu);
            if (active) is->wait_kind = 4;
        }
    } else if (strcmp(line, "WAIT_SNAP_POST_LOAD") == 0) {
        is->wait_kind = 5;
        if (is->snap_job_post_load_target > 0u) {
            is->wait_target = is->snap_job_post_load_target;
        } else {
            is->wait_target = atomic_load_explicit(&is->snap_post_load_hits, memory_order_acquire) + 1u;
        }
    } else if (strcmp(line, "STATUS") == 0) {
        uint32_t gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
        uint32_t plh = atomic_load_explicit(&is->snap_post_load_hits, memory_order_acquire);
        snprintf(reply, sizeof reply,
                 "(ok status sak_gen=%u locked_gen=%u flushes=%u dropped_flushes=%u last_ev_seq=%u route_ok=%u route_drop=%u fifo=%u eintr=%u snap_post_load_hits=%u)\n",
                 gen, is->lock_completed_gen, gpu->flushes, gpu->dropped_flushes,
                 gpu->last_ev_seq, is->route_commit_ok, is->route_commit_drop,
                 is->fifo_len, is->eintr_count, plh);
        send_reply(is, reply);
    } else if (strncmp(line, "SNAP ", 5) == 0) {
        const char *name = line + 5;
        if (!valid_snap_name(name)) {
            send_reply(is, "(err bad_snap_name)\n");
            return;
        }
        if (is->snap_dir_fd < 0 || !is->snap_thread_started) {
            send_reply(is, "(err no_snap_dir)\n");
            return;
        }
        uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
        /* Unconditionally reject SNAP while lock_pending != 0 (Sol H1). */
        if (is->lock_pending || !gpu->have_scanout || gpu->scanout_sak_gen != cur_gen) {
            send_reply(is, "(err snap_pending_lock)\n");
            return;
        }
        pthread_mutex_lock(&is->snap_mu);
        if (is->snap_busy || is->snap_done) {
            pthread_mutex_unlock(&is->snap_mu);
            send_reply(is, "(err snap_busy)\n");
            return;
        }
        size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
        memcpy(is->snap_rgb, gpu->scanout_rgb, rgb_bytes);
        snprintf(is->snap_name, sizeof is->snap_name, "%s", name);
        is->snap_job_sak_gen = gpu->scanout_sak_gen;
        is->snap_job_post_load_target = (is->snap_stall_post_load_ms > 0)
                                            ? (atomic_load_explicit(&is->snap_post_load_hits, memory_order_acquire) + 1u)
                                            : 0u;
        is->snap_done = 0;
        is->snap_result = DHW_SNAP_ST_NONE;
        is->snap_busy = 1;
        pthread_cond_signal(&is->snap_cv);
        pthread_mutex_unlock(&is->snap_mu);
    } else if (strncmp(line, "ARM_SAK ", 8) == 0) {
        const char *hk = line + 8;
        if (strcmp(hk, "after_claim") == 0) is->sak_hook = DHW_SAK_HOOK_AFTER_CLAIM;
        else if (strcmp(hk, "after_fields") == 0) is->sak_hook = DHW_SAK_HOOK_AFTER_FIELDS;
        else if (strcmp(hk, "before_flush") == 0) is->sak_hook = DHW_SAK_HOOK_BEFORE_FLUSH;
        else if (strcmp(hk, "before_route_commit") == 0) is->sak_hook = DHW_SAK_HOOK_BEFORE_ROUTE_COMMIT;
        else { send_reply(is, "(err bad_hook)\n"); return; }
        send_reply(is, "(ok armed)\n");
    } else if (strncmp(line, "STALL_SNAP ", 11) == 0) {
        const char *p = line + 11;
        char kind[32];
        uint32_t ms = 0;
        if (parse_tok_word(&p, kind, sizeof kind) != 0 ||
            parse_tok_u32(&p, &ms) != 0 || parse_tok_end(p) != 0 || ms > 2000u) {
            send_reply(is, "(err bad_stall)\n");
            return;
        }
        if (!is->snap_thread_started) {
            send_reply(is, "(err no_snap_dir)\n");
            return;
        }
        pthread_mutex_lock(&is->snap_mu);
        if (strcmp(kind, "pre_linkat") == 0) is->snap_stall_pre_linkat_ms = (int)ms;
        else if (strcmp(kind, "post_load") == 0) is->snap_stall_post_load_ms = (int)ms;
        else { pthread_mutex_unlock(&is->snap_mu); send_reply(is, "(err bad_stall)\n"); return; }
        pthread_mutex_unlock(&is->snap_mu);
        send_reply(is, "(ok stalled)\n");
    } else if (strcmp(line, "QUIT") == 0) {
        is->wait_kind = 0;
        is->quit_requested = 1;
        send_reply(is, "(ok quit)\n");
    } else {
        send_reply(is, "(err unknown_cmd)\n");
    }
}

static void check_snap_completion(InteractiveState *is) {
    if (!is->snap_thread_started) return;
    int done = 0, res = DHW_SNAP_ST_NONE;
    uint32_t job_gen = 0;
    char name[72];
    if (pthread_mutex_trylock(&is->snap_mu) != 0) return;
    if (is->snap_done) {
        done = 1;
        res = is->snap_result;
        job_gen = is->snap_job_sak_gen;
        memcpy(name, is->snap_name, sizeof name);
        /* Release slot custody only now that VMM has consumed snap_done (Sol M7). */
        is->snap_done = 0;
        is->snap_busy = 0;
        is->snap_job_post_load_target = 0u;
        pthread_cond_signal(&is->snap_cv);
    }
    pthread_mutex_unlock(&is->snap_mu);
    if (!done) return;

    char reply[256];
    uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
    if (res == DHW_SNAP_ST_OK && job_gen == cur_gen) {
        snprintf(reply, sizeof reply, "(ok snap %s %u)\n", name, job_gen);
    } else if (res == DHW_SNAP_ST_EXISTS) {
        snprintf(reply, sizeof reply, "(err snap_exists)\n");
    } else if (res == DHW_SNAP_ST_ABORTED || (res == DHW_SNAP_ST_OK && job_gen != cur_gen)) {
        /* If SAK advanced after writer linked the file, unlink it before reporting aborted. */
        if (res == DHW_SNAP_ST_OK && is->snap_dir_fd >= 0) {
            (void)unlinkat(is->snap_dir_fd, name, 0);
        }
        snprintf(reply, sizeof reply, "(err snap_aborted_by_sak)\n");
    } else {
        snprintf(reply, sizeof reply, "(err snap_io)\n");
    }
    if (is->wait_kind == 4) is->wait_kind = 0;
    send_reply(is, reply);
}

static void check_pending_wait(InteractiveState *is, GpuState *gpu) {
    char reply[256];
    if (is->wait_kind == 1) {
        int met = (is->wait_target == 0u) ? (gpu->flushes > is->wait_flushes_base)
                                          : (gpu->last_ev_seq >= is->wait_target);
        if (met) {
            is->wait_kind = 0;
            snprintf(reply, sizeof reply, "(ok flush %u %u %" PRIu64 ")\n",
                     gpu->flushes, gpu->last_ev_seq, gpu->last_strip_fnv);
            send_reply(is, reply);
        }
    } else if (is->wait_kind == 2) {
        if (is->lock_completed_gen >= is->wait_target) {
            is->wait_kind = 0;
            snprintf(reply, sizeof reply, "(ok locked %u %" PRIu64 ")\n",
                     is->lock_completed_gen, gpu->last_strip_fnv);
            send_reply(is, reply);
        }
    } else if (is->wait_kind == 3) {
        if (is->route_commit_ok >= is->wait_target) {
            is->wait_kind = 0;
            snprintf(reply, sizeof reply, "(ok route %u %u)\n",
                     is->route_commit_ok, is->route_commit_drop);
            send_reply(is, reply);
        }
    } else if (is->wait_kind == 5) {
        if (atomic_load_explicit(&is->snap_post_load_hits, memory_order_acquire) >= is->wait_target) {
            is->wait_kind = 0;
            send_reply(is, "(ok snap_post_load)\n");
        }
    }
}

int interactive_check_watchdog(InteractiveState *is) {
    if (!is->enabled || !is->lock_pending) return 0;
    if (now_ns() >= is->lock_deadline_ns) {
        is->lock_pending = 0;
        is->watchdog_tripped = 1;
        is->quit_requested = 1;
        send_reply(is, "(err watchdog_lock_timeout)\n");
        return -1;
    }
    return 0;
}

static void enqueue_or_dispatch_sock_line(InteractiveState *is, GpuState *gpu, const char *line) {
    /* Priority commands SAK and QUIT are ALWAYS dispatched immediately even when wait_kind != 0 (Sol H3). */
    if (strcmp(line, "SAK") == 0 || strcmp(line, "QUIT") == 0) {
        handle_command_line(is, gpu, line);
        check_pending_wait(is, gpu);
        return;
    }
    if (is->pending_len >= 64) {
        send_reply(is, "(err queue_full)\n");
        return;
    }
    int idx = (is->pending_head + is->pending_len) % 64;
    snprintf(is->pending_lines[idx], sizeof is->pending_lines[idx], "%s", line);
    ++is->pending_len;
}

void interactive_poll(InteractiveState *is, GpuState *gpu) {
    if (!is->enabled) return;
    check_snap_completion(is);
    check_pending_wait(is, gpu);

    /* 1. Accept same-UID client via SO_PEERCRED if listening. */
    if (is->listen_fd >= 0 && is->client_fd < 0) {
        struct pollfd pfd = {.fd = is->listen_fd, .events = POLLIN, .revents = 0};
        if (poll(&pfd, 1, 0) > 0 && (pfd.revents & POLLIN)) {
            int cfd = accept4(is->listen_fd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC);
            if (cfd >= 0) {
                struct ucred cred;
                socklen_t clen = sizeof cred;
                if (getsockopt(cfd, SOL_SOCKET, SO_PEERCRED, &cred, &clen) == 0 &&
                    cred.uid == geteuid()) {
                    is->client_fd = cfd;
                    is->client_rx_len = 0;
                    is->client_rx_discard = 0;
                    is->pending_head = 0;
                    is->pending_len = 0;
                } else {
                    close(cfd);
                }
            }
        }
    }

    /* 2. ALWAYS read socket input even while wait_kind != 0 so priority SAK/QUIT never block (Sol H3). */
    if (is->client_fd >= 0) {
        struct pollfd pfd = {.fd = is->client_fd, .events = POLLIN, .revents = 0};
        if (poll(&pfd, 1, 0) > 0 && (pfd.revents & (POLLIN | POLLHUP | POLLERR | POLLNVAL))) {
            size_t avail = sizeof(is->client_rx) - 1u - is->client_rx_len;
            if (avail > 0) {
                ssize_t r = read(is->client_fd, is->client_rx + is->client_rx_len, avail);
                if (r > 0) {
                    is->client_rx_len += (size_t)r;
                } else if (r == 0 || (r < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
                    close_client(is);
                }
            } else if (pfd.revents & (POLLHUP | POLLERR | POLLNVAL)) {
                close_client(is);
            }
        }
        /* Extract complete lines, rejecting embedded NULs and overlong lines, fast-tracking SAK/QUIT. */
        while (is->client_fd >= 0 && is->client_rx_len > 0) {
            char *nl = memchr(is->client_rx, '\n', is->client_rx_len);
            if (!nl) {
                if (is->client_rx_len >= sizeof(is->client_rx) - 1u) {
                    int was_discard = is->client_rx_discard;
                    is->client_rx_len = 0;
                    is->client_rx_discard = 1;
                    if (!was_discard) {
                        send_reply(is, "(err line_too_long)\n");
                    }
                }
                break;
            }
            size_t llen = (size_t)(nl - is->client_rx);
            size_t rem = is->client_rx_len - (llen + 1u);
            if (is->client_rx_discard) {
                is->client_rx_discard = 0;
                if (rem > 0) memmove(is->client_rx, nl + 1, rem);
                is->client_rx_len = rem;
                continue;
            }
            int has_nul = (memchr(is->client_rx, '\0', llen) != NULL);
            if (has_nul) {
                if (rem > 0) memmove(is->client_rx, nl + 1, rem);
                is->client_rx_len = rem;
                send_reply(is, "(err bad_cmd)\n");
                continue;
            }
            if (llen >= 512u) {
                if (rem > 0) memmove(is->client_rx, nl + 1, rem);
                is->client_rx_len = rem;
                send_reply(is, "(err line_too_long)\n");
                continue;
            }
            char line[512];
            memcpy(line, is->client_rx, llen);
            size_t clen = llen;
            while (clen > 0 && (line[clen - 1] == '\r' || line[clen - 1] == ' ')) --clen;
            line[clen] = '\0';
            if (rem > 0) memmove(is->client_rx, nl + 1, rem);
            is->client_rx_len = rem;
            if (clen > 0) enqueue_or_dispatch_sock_line(is, gpu, line);
            if (is->quit_requested) break;
        }
        /* Dispatch queued non-priority lines whenever not waiting. */
        while (is->client_fd >= 0 && is->wait_kind == 0 && !is->quit_requested && is->pending_len > 0) {
            char line[512];
            memcpy(line, is->pending_lines[is->pending_head], sizeof line);
            is->pending_head = (is->pending_head + 1) % 64;
            --is->pending_len;
            handle_command_line(is, gpu, line);
            check_pending_wait(is, gpu);
        }
    }

    /* 3. Script mode: dispatch next line when not waiting. */
    while (is->script_lines && is->wait_kind == 0 && !is->quit_requested &&
           is->script_idx < is->script_count) {
        const char *ln = is->script_lines[is->script_idx++];
        handle_command_line(is, gpu, ln);
        check_pending_wait(is, gpu);
    }
}
