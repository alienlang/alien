/* examples/alien_os/desktop_hw/desktop_hw_vmm_interactive.c -- Trusted-VMM interactive fixture,
 * safe directory custody, anchored Unix socket (SO_PEERCRED), lock-free SAK, & off-loop atomic SNAP. */
#include "desktop_hw_vmm_internal.h"

#include <ctype.h>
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

static void sleep_ms_exact(int ms) {
    if (ms <= 0) return;
    struct timespec req;
    req.tv_sec = ms / 1000;
    req.tv_nsec = (long)(ms % 1000) * 1000000L;
    while (nanosleep(&req, &req) == -1 && errno == EINTR) {}
}

static void send_reply(InteractiveState *is, const char *msg) {
    if (is->client_fd >= 0) {
        size_t n = strlen(msg);
        (void)write_all_fd(is->client_fd, (const uint8_t *)msg, n);
    } else if (is->script_lines) {
        fputs(msg, stdout);
        fflush(stdout);
    }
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
        while (!is->snap_busy && !is->snap_stop) {
            pthread_cond_wait(&is->snap_cv, &is->snap_mu);
        }
        if (is->snap_stop) {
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
            if (wrc == 0) (void)fsync(fd);
            close(fd);

            if (wrc != 0) {
                (void)unlinkat(is->snap_dir_fd, tmp, 0);
                res = DHW_SNAP_ST_IOERR;
            } else {
                if (stall_pre > 0) sleep_ms_exact(stall_pre);
                /* Re-check active_sak_gen atomically before no-replace linkat(). */
                uint32_t cur_gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
                if (cur_gen != job_gen) {
                    (void)unlinkat(is->snap_dir_fd, tmp, 0);
                    res = DHW_SNAP_ST_ABORTED;
                } else {
                    if (stall_post > 0) sleep_ms_exact(stall_post);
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
                        } else {
                            res = DHW_SNAP_ST_OK;
                        }
                    }
                }
            }
        } else if (fd >= 0) {
            close(fd);
            (void)unlinkat(is->snap_dir_fd, tmp, 0);
        }

        pthread_mutex_lock(&is->snap_mu);
        is->snap_result = res;
        is->snap_busy = 0;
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
    (void)unlinkat(dfd, base, 0);
    mode_t old_um = umask(0177);
    int brc = bind(lfd, (struct sockaddr *)&addr, (socklen_t)sizeof(addr));
    umask(old_um);
    int chc = fchdir(saved_cwd);
    close(saved_cwd);
    if (brc != 0 || chc != 0 || listen(lfd, 4) != 0) {
        (void)unlinkat(dfd, base, 0);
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
                if (!nlines) { free(lines); free(buf); return -1; }
                lines = nlines;
            }
            lines[cnt] = (char *)malloc(llen + 1u);
            if (!lines[cnt]) { free(lines); free(buf); return -1; }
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
        pthread_mutex_init(&is->snap_mu, NULL);
        pthread_cond_init(&is->snap_cv, NULL);
        if (pthread_create(&is->snap_thread, NULL, snap_writer_main, is) != 0) {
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
    if (is->snap_thread_started) {
        pthread_mutex_lock(&is->snap_mu);
        is->snap_stop = 1;
        pthread_cond_signal(&is->snap_cv);
        pthread_mutex_unlock(&is->snap_mu);
        pthread_join(is->snap_thread, NULL);
        pthread_mutex_destroy(&is->snap_mu);
        pthread_cond_destroy(&is->snap_cv);
        is->snap_thread_started = 0;
    }
    if (is->snap_rgb) { free(is->snap_rgb); is->snap_rgb = NULL; }
    if (is->client_fd >= 0) { close(is->client_fd); is->client_fd = -1; }
    if (is->listen_fd >= 0) { close(is->listen_fd); is->listen_fd = -1; }
    if (is->sock_dir_fd >= 0) {
        if (is->sock_base[0] != '\0') (void)unlinkat(is->sock_dir_fd, is->sock_base, 0);
        close(is->sock_dir_fd);
        is->sock_dir_fd = -1;
    }
    if (is->snap_dir_fd >= 0) { close(is->snap_dir_fd); is->snap_dir_fd = -1; }
    if (is->script_lines) {
        for (int i = 0; i < is->script_count; ++i) free(is->script_lines[i]);
        free(is->script_lines);
        is->script_lines = NULL;
    }
}

/* Lock-free priority SAK cut: NEVER acquires snap_mu or blocks on filesystem I/O. */
void interactive_trigger_sak(InteractiveState *is) {
    uint32_t new_gen = atomic_fetch_add_explicit(&is->active_sak_gen, 1u, memory_order_acq_rel) + 1u;
    is->fifo_head = 0u;
    is->fifo_len = 0u;
    is->claimed_valid = 0;
    memset(&is->claimed_ev, 0, sizeof is->claimed_ev);
    is->lock_pending = 1;
    is->lock_deadline_ns = now_ns() + 500000000ull; /* 500 ms lock watchdog */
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
    char reply[256];
    if (strncmp(line, "PTR ", 4) == 0) {
        int x = 0, y = 0;
        unsigned btn = 0, down = 0, ms = 0;
        if (sscanf(line + 4, "%d %d %u %u %u", &x, &y, &btn, &down, &ms) != 5 || down > 1u || btn > 255u) {
            send_reply(is, "(err bad_ptr)\n");
            return;
        }
        uint32_t seq = 0;
        if (btn > 0u) {
            if (is->fifo_len + 2u > DHW_INP_FIFO_CAP) { send_reply(is, "(err fifo_full)\n"); return; }
            (void)fifo_enqueue(is, DHW_INP_PTR_MOVE, (uint32_t)(int32_t)x, (uint32_t)(int32_t)y, ms, &seq);
            uint32_t bcode = btn | (is->ptr_auth ? DHW_PTR_AUTH_BIT : 0u);
            (void)fifo_enqueue(is, DHW_INP_PTR_BTN, bcode, down, ms, &seq);
        } else {
            if (fifo_enqueue(is, DHW_INP_PTR_MOVE, (uint32_t)(int32_t)x, (uint32_t)(int32_t)y, ms, &seq) != 0) {
                send_reply(is, "(err fifo_full)\n");
                return;
            }
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strncmp(line, "MOVE ", 5) == 0) {
        int x = 0, y = 0;
        unsigned ms = 0;
        uint32_t seq = 0;
        if (sscanf(line + 5, "%d %d %u", &x, &y, &ms) != 3) {
            send_reply(is, "(err bad_move)\n");
            return;
        }
        if (fifo_enqueue(is, DHW_INP_PTR_MOVE, (uint32_t)(int32_t)x, (uint32_t)(int32_t)y, ms, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strncmp(line, "NOOP ", 5) == 0) {
        unsigned ms = 0;
        uint32_t seq = 0;
        if (sscanf(line + 5, "%u", &ms) != 1 || fifo_enqueue(is, DHW_EV_KEY, 0u, 0u, ms, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strncmp(line, "ROUTE_ONLY ", 11) == 0) {
        unsigned ms = 0;
        uint32_t seq = 0;
        if (sscanf(line + 11, "%u", &ms) != 1 || fifo_enqueue(is, DHW_EV_KEY, DHW_KEY_E, 0u, ms, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strcmp(line, "TIMER_REDRAW") == 0) {
        uint32_t seq = 0;
        if (fifo_enqueue(is, DHW_EV_KEY, DHW_KEY_TAB, 0u, 0u, &seq) != 0) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strncmp(line, "PASS ", 5) == 0) {
        const char *sp = strrchr(line + 5, ' ');
        if (!sp || sp == line + 5) { send_reply(is, "(err bad_pass)\n"); return; }
        unsigned ms = 0;
        if (sscanf(sp + 1, "%u", &ms) != 1) { send_reply(is, "(err bad_pass)\n"); return; }
        size_t plen = (size_t)(sp - (line + 5));
        if (plen == 0 || plen + 1u > DHW_INP_FIFO_CAP - is->fifo_len) {
            send_reply(is, "(err fifo_full)\n");
            return;
        }
        uint32_t seq = 0;
        for (size_t i = 0; i < plen; ++i) {
            (void)fifo_enqueue(is, DHW_EV_CHAR, (uint32_t)(unsigned char)line[5 + i], 1u, ms, &seq);
        }
        (void)fifo_enqueue(is, DHW_EV_KEY, DHW_KEY_ENTER, 1u, ms + 10u, &seq);
        snprintf(reply, sizeof reply, "(ok ev %u)\n", seq);
        send_reply(is, reply);
    } else if (strcmp(line, "SAK") == 0) {
        interactive_trigger_sak(is);
        uint32_t gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
        snprintf(reply, sizeof reply, "(accepted sak %u)\n", gen);
        send_reply(is, reply);
    } else if (strncmp(line, "WAIT_FLUSH ", 11) == 0) {
        unsigned target = 0;
        if (sscanf(line + 11, "%u", &target) != 1) { send_reply(is, "(err bad_wait)\n"); return; }
        is->wait_kind = 1;
        is->wait_target = target;
        is->wait_flushes_base = gpu->flushes;
    } else if (strncmp(line, "WAIT_LOCK ", 10) == 0) {
        unsigned gen = 0;
        if (sscanf(line + 10, "%u", &gen) != 1) { send_reply(is, "(err bad_wait)\n"); return; }
        is->wait_kind = 2;
        is->wait_target = gen;
    } else if (strncmp(line, "WAIT_ROUTE ", 11) == 0) {
        unsigned cnt = 0;
        if (sscanf(line + 11, "%u", &cnt) != 1) { send_reply(is, "(err bad_wait)\n"); return; }
        is->wait_kind = 3;
        is->wait_target = cnt;
    } else if (strcmp(line, "WAIT_SNAP") == 0) {
        if (is->snap_thread_started) {
            pthread_mutex_lock(&is->snap_mu);
            int active = (is->snap_busy || is->snap_done);
            pthread_mutex_unlock(&is->snap_mu);
            if (active) is->wait_kind = 4;
        }
    } else if (strcmp(line, "STATUS") == 0) {
        uint32_t gen = atomic_load_explicit(&is->active_sak_gen, memory_order_acquire);
        snprintf(reply, sizeof reply,
                 "(ok status sak_gen=%u locked_gen=%u flushes=%u dropped_flushes=%u last_ev_seq=%u route_ok=%u route_drop=%u fifo=%u)\n",
                 gen, is->lock_completed_gen, gpu->flushes, gpu->dropped_flushes,
                 gpu->last_ev_seq, is->route_commit_ok, is->route_commit_drop, is->fifo_len);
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
        if (!gpu->have_scanout || gpu->scanout_sak_gen != cur_gen) {
            send_reply(is, "(err snap_pending_lock)\n");
            return;
        }
        pthread_mutex_lock(&is->snap_mu);
        if (is->snap_busy) {
            pthread_mutex_unlock(&is->snap_mu);
            send_reply(is, "(err snap_busy)\n");
            return;
        }
        size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
        memcpy(is->snap_rgb, gpu->scanout_rgb, rgb_bytes);
        snprintf(is->snap_name, sizeof is->snap_name, "%s", name);
        is->snap_job_sak_gen = gpu->scanout_sak_gen;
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
        char kind[32];
        int ms = 0;
        if (sscanf(line + 11, "%31s %d", kind, &ms) != 2 || ms < 0 || ms > 2000) {
            send_reply(is, "(err bad_stall)\n");
            return;
        }
        pthread_mutex_lock(&is->snap_mu);
        if (strcmp(kind, "pre_linkat") == 0) is->snap_stall_pre_linkat_ms = ms;
        else if (strcmp(kind, "post_load") == 0) is->snap_stall_post_load_ms = ms;
        else { pthread_mutex_unlock(&is->snap_mu); send_reply(is, "(err bad_stall)\n"); return; }
        pthread_mutex_unlock(&is->snap_mu);
        send_reply(is, "(ok stalled)\n");
    } else if (strcmp(line, "QUIT") == 0) {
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
        is->snap_done = 0;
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
    }
}

int interactive_check_watchdog(InteractiveState *is) {
    if (!is->enabled || !is->lock_pending) return 0;
    if (now_ns() > is->lock_deadline_ns) {
        is->lock_pending = 0;
        is->watchdog_tripped = 1;
        is->quit_requested = 1;
        send_reply(is, "(err watchdog_lock_timeout)\n");
        return -1;
    }
    return 0;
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
                } else {
                    close(cfd);
                }
            }
        }
    }

    /* 2. Read and dispatch complete command lines from client socket (nonblocking). */
    if (is->client_fd >= 0 && is->wait_kind == 0) {
        struct pollfd pfd = {.fd = is->client_fd, .events = POLLIN, .revents = 0};
        if (poll(&pfd, 1, 0) > 0 && (pfd.revents & (POLLIN | POLLHUP | POLLERR))) {
            ssize_t r = read(is->client_fd, is->client_rx + is->client_rx_len,
                             sizeof(is->client_rx) - 1u - is->client_rx_len);
            if (r > 0) {
                is->client_rx_len += (size_t)r;
                is->client_rx[is->client_rx_len] = '\0';
            } else if (r == 0) {
                close(is->client_fd);
                is->client_fd = -1;
                is->client_rx_len = 0;
            }
        }
        while (is->client_fd >= 0 && is->wait_kind == 0 && is->client_rx_len > 0) {
            char *nl = memchr(is->client_rx, '\n', is->client_rx_len);
            if (!nl) break;
            size_t llen = (size_t)(nl - is->client_rx);
            char line[512];
            size_t clen = llen < sizeof(line) - 1u ? llen : sizeof(line) - 1u;
            memcpy(line, is->client_rx, clen);
            while (clen > 0 && (line[clen - 1] == '\r' || line[clen - 1] == ' ')) --clen;
            line[clen] = '\0';
            size_t rem = is->client_rx_len - (llen + 1u);
            if (rem > 0) memmove(is->client_rx, nl + 1, rem);
            is->client_rx_len = rem;
            is->client_rx[rem] = '\0';
            if (clen > 0) handle_command_line(is, gpu, line);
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
