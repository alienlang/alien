/* Linux development adapter: local TCP and nanosecond stat for touch_cli.aln.
 * The CLI owns compilation, HMAC framing, sequencing and retry policy. */
#define _GNU_SOURCE
#include "AMUIKitMockRuntime.h"
#include "am_runtime.h"

#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#ifdef __linux__
#include <sys/inotify.h>
#include <sys/random.h>
#elif defined(__APPLE__)
#include <sys/event.h>
#else
#include <sys/random.h>
#endif

#ifndef POLLRDHUP
#define POLLRDHUP 0
#endif

#ifdef __APPLE__
#define AM_STAT_MTIM(st) ((st)->st_mtimespec)
#define AM_STAT_CTIM(st) ((st)->st_ctimespec)
#else
#define AM_STAT_MTIM(st) ((st)->st_mtim)
#define AM_STAT_CTIM(st) ((st)->st_ctim)
#endif

#ifdef ALIEN_TOUCH_RELEASE
#error touch_dev_posix.c must not be linked into release artifacts
#endif

enum {
    REPLY_BYTES = 4 + 32, /* status:i32 followed by host MAC */
    AMDV_MAGIC = 0x56444D41u, /* "AMDV" little-endian */
    AMDV_HDR_BYTES = 17,
    AMDV_MAX_PAYLOAD = 4 * 1024 * 1024,
    AMDV_KIND_FULL_AMBC = 1,
    AMDV_KIND_DELTA_AMDP = 2,
    AMDV_KIND_DIAG_ERR = 3,
    AMDV_KIND_REPLAY_AMBC = 4,
    AMDV_KIND_PING = 5,
    PUSH_MAX_CLIENTS = 16
};

static int64_t now_ns(clockid_t clock) {
    struct timespec ts;
    if (clock_gettime(clock, &ts) != 0) return -1;
    return (int64_t)ts.tv_sec * INT64_C(1000000000) + ts.tv_nsec;
}

static bool entropy(uint8_t *p, size_t n) {
#ifdef __APPLE__
    arc4random_buf(p, n);
    return true;
#else
    while (n) {
        ssize_t got = getrandom(p, n, 0);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return false;
        p += got;
        n -= (size_t)got;
    }
    return true;
#endif
}

static void hex_line(const uint8_t *p, size_t n) {
    for (size_t i = 0; i < n; ++i) printf("%02x", (unsigned)p[i]);
    puts("");
}

/* One absolute deadline per transfer, including short socket reads/writes. */
static bool transfer_count(int fd, uint8_t *p, size_t n, bool sending, int timeout_ms, size_t *done) {
    int64_t end = now_ns(CLOCK_MONOTONIC) + (int64_t)timeout_ms * 1000000;
    while (n) {
        int64_t left = end - now_ns(CLOCK_MONOTONIC);
        if (left <= 0) return false;
        struct pollfd pollfd = {fd, sending ? POLLOUT : POLLIN, 0};
        int ready = poll(&pollfd, 1, (int)((left + 999999) / 1000000));
        if (ready < 0 && errno == EINTR) continue;
        if (ready <= 0) return false;
        ssize_t got = sending ? send(fd, p, n, MSG_DONTWAIT | MSG_NOSIGNAL)
                              : recv(fd, p, n, MSG_DONTWAIT);
        if (got < 0 && (errno == EINTR || errno == EAGAIN)) continue;
        if (got <= 0) return false;
        p += got;
        n -= (size_t)got;
        if (done) *done += (size_t)got;
    }
    return true;
}

static bool transfer(int fd, uint8_t *p, size_t n, bool sending, int timeout_ms) {
    return transfer_count(fd, p, n, sending, timeout_ms, NULL);
}

static bool snapshot(const char *path, struct stat *st) {
    return stat(path, st) == 0 && S_ISREG(st->st_mode);
}

static bool changed(const struct stat *a, const struct stat *b) {
    return a->st_dev != b->st_dev || a->st_ino != b->st_ino || a->st_size != b->st_size ||
           AM_STAT_MTIM(a).tv_sec != AM_STAT_MTIM(b).tv_sec ||
           AM_STAT_MTIM(a).tv_nsec != AM_STAT_MTIM(b).tv_nsec ||
           AM_STAT_CTIM(a).tv_sec != AM_STAT_CTIM(b).tv_sec ||
           AM_STAT_CTIM(a).tv_nsec != AM_STAT_CTIM(b).tv_nsec;
}

/* FNV-1a 64-bit tie-breaker when coarse FS timestamps collide on same-size writes. */
static bool hash_file(const char *path, uint64_t *out) {
    FILE *f = fopen(path, "rb");
    if (!f) return false;
    uint64_t h = UINT64_C(14695981039346656037);
    uint8_t buf[4096];
    for (;;) {
        size_t n = fread(buf, 1, sizeof(buf), f);
        for (size_t i = 0; i < n; ++i) {
            h ^= (uint64_t)buf[i];
            h *= UINT64_C(1099511628211);
        }
        if (n < sizeof(buf)) {
            bool ok = !ferror(f);
            fclose(f);
            if (ok) *out = h;
            return ok;
        }
    }
}

typedef struct {
    const char *path;
    const char *base;
    int fd;
    int wd;
    int dir_fd;
    int file_fd;
    uint64_t last_hash;
    bool has_hash;
} FileWatcher;

static bool split_parent_dir(const char *path, char *dir_buf, size_t dir_cap, const char **base_out) {
    const char *slash = strrchr(path, '/');
    if (!slash) {
        if (dir_cap < 2) return false;
        dir_buf[0] = '.';
        dir_buf[1] = '\0';
        *base_out = path;
        return true;
    }
    if (slash == path) {
        if (dir_cap < 2) return false;
        dir_buf[0] = '/';
        dir_buf[1] = '\0';
        *base_out = slash + 1;
        return true;
    }
    size_t dlen = (size_t)(slash - path);
    if (dlen >= dir_cap) return false;
    memcpy(dir_buf, path, dlen);
    dir_buf[dlen] = '\0';
    *base_out = slash + 1;
    return true;
}

#ifdef __APPLE__
static void fw_arm_macos_file(FileWatcher *fw) {
    if (fw->file_fd >= 0) {
        close(fw->file_fd);
        fw->file_fd = -1;
    }
    int ffd = open(fw->path, O_EVTONLY | O_CLOEXEC);
    if (ffd >= 0) {
        struct kevent ev;
        EV_SET(&ev, (uintptr_t)ffd, EVFILT_VNODE, EV_ADD | EV_CLEAR,
               NOTE_WRITE | NOTE_RENAME | NOTE_DELETE | NOTE_EXTEND | NOTE_ATTRIB | NOTE_LINK, 0, NULL);
        if (kevent(fw->fd, &ev, 1, NULL, 0, NULL) == 0) fw->file_fd = ffd;
        else close(ffd);
    }
}
#endif

static void fw_init(FileWatcher *fw, const char *path) {
    memset(fw, 0, sizeof(*fw));
    fw->path = path;
    fw->base = path;
    fw->fd = -1;
    fw->wd = -1;
    fw->dir_fd = -1;
    fw->file_fd = -1;
    char dir[PATH_MAX];
    if (!split_parent_dir(path, dir, sizeof(dir), &fw->base)) return;
#ifdef __linux__
    int ifd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    if (ifd >= 0) {
        int wd = inotify_add_watch(ifd, dir,
            IN_CLOSE_WRITE | IN_MOVED_TO | IN_CREATE | IN_MODIFY | IN_ATTRIB);
        if (wd >= 0) {
            fw->fd = ifd;
            fw->wd = wd;
        } else {
            close(ifd);
        }
    }
#elif defined(__APPLE__)
    int kq = kqueue();
    if (kq >= 0) {
        int dfd = open(dir, O_EVTONLY | O_CLOEXEC);
        if (dfd >= 0) {
            struct kevent ev;
            EV_SET(&ev, (uintptr_t)dfd, EVFILT_VNODE, EV_ADD | EV_CLEAR,
                   NOTE_WRITE | NOTE_RENAME | NOTE_DELETE | NOTE_EXTEND | NOTE_ATTRIB | NOTE_LINK, 0, NULL);
            if (kevent(kq, &ev, 1, NULL, 0, NULL) == 0) {
                fw->fd = kq;
                fw->dir_fd = dfd;
                fw_arm_macos_file(fw);
            } else {
                close(dfd);
                close(kq);
            }
        } else {
            close(kq);
        }
    }
#endif
    fw->has_hash = hash_file(path, &fw->last_hash);
}

static void fw_destroy(FileWatcher *fw) {
    if (fw->file_fd >= 0) close(fw->file_fd);
    if (fw->dir_fd >= 0) close(fw->dir_fd);
    if (fw->fd >= 0) close(fw->fd);
    fw->fd = fw->wd = fw->dir_fd = fw->file_fd = -1;
}

static bool fw_drain(FileWatcher *fw) {
    if (fw->fd < 0) return false;
#ifdef __linux__
    bool relevant = false;
    _Alignas(struct inotify_event) uint8_t buf[4096];
    for (;;) {
        ssize_t n = read(fw->fd, buf, sizeof(buf));
        if (n < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (n == 0) break;
        const uint8_t *p = buf;
        const uint8_t *end = buf + n;
        while (p + sizeof(struct inotify_event) <= end) {
            struct inotify_event ev;
            memcpy(&ev, p, sizeof(ev));
            const uint8_t *name_ptr = p + sizeof(struct inotify_event);
            if (ev.len > (size_t)(end - name_ptr)) break;
            if (ev.mask & (IN_Q_OVERFLOW | IN_DELETE_SELF | IN_MOVE_SELF)) {
                relevant = true;
            } else if (ev.len > 0) {
                const char *name = (const char *)name_ptr;
                if (strnlen(name, ev.len) < ev.len && strcmp(name, fw->base) == 0) {
                    relevant = true;
                }
            }
            p = name_ptr + ev.len;
        }
    }
    return relevant;
#elif defined(__APPLE__)
    struct kevent evs[16];
    struct timespec zero = {0, 0};
    int n = kevent(fw->fd, NULL, 0, evs, 16, &zero);
    if (n > 0) {
        fw_arm_macos_file(fw);
        return true;
    }
    return false;
#else
    return false;
#endif
}

static int64_t compute_mtime_lag_us(const struct stat *cur) {
    struct timespec wall;
    int64_t lag = -1;
    if (clock_gettime(CLOCK_REALTIME, &wall) == 0 &&
        (AM_STAT_MTIM(cur).tv_sec == wall.tv_sec || AM_STAT_MTIM(cur).tv_sec == wall.tv_sec - 1)) {
        lag = (int64_t)(wall.tv_sec - AM_STAT_MTIM(cur).tv_sec) * INT64_C(1000000000) +
              wall.tv_nsec - AM_STAT_MTIM(cur).tv_nsec;
    }
    /* A preserved or future mtime is not a usable edit timestamp. */
    return (lag >= 0 && lag < INT64_C(1000000000)) ? (lag / 1000) : -1;
}

static bool fw_check_changed(FileWatcher *fw, struct stat *last, bool *present,
                             bool kernel_event, int64_t *lag_us_out) {
    struct stat cur;
    if (!snapshot(fw->path, &cur)) {
        *present = false;
        fw->has_hash = false;
        return false;
    }
    bool diff = (!*present || changed(&cur, last));
    bool hashed = false;
    uint64_t h = 0;
    if (!diff && kernel_event) {
        hashed = hash_file(fw->path, &h);
        if (hashed && (!fw->has_hash || h != fw->last_hash)) diff = true;
    }
    if (!diff) return false;
    *last = cur;
    *present = true;
    if (hashed) {
        fw->last_hash = h;
        fw->has_hash = true;
    } else {
        fw->has_hash = hash_file(fw->path, &fw->last_hash);
    }
    if (lag_us_out) *lag_us_out = compute_mtime_lag_us(&cur);
    return true;
}

/* Kernel-event watch (inotify/kqueue) with zero-poll idle and stat-poll fallback. */
static bool watch(FileWatcher *fw, struct stat *last, bool *present, int managed_peer, bool retry) {
    int64_t end = retry ? now_ns(CLOCK_MONOTONIC) + INT64_C(250000000) : 0;
    int64_t lag_us = -1;
    if (fw_check_changed(fw, last, present, false, &lag_us)) {
        printf("%lld\n", (long long)lag_us);
        return true;
    }
    for (;;) {
        int timeout_ms = 1;
        if (retry) {
            int64_t left = end - now_ns(CLOCK_MONOTONIC);
            if (left <= 0) { puts("retry"); return true; }
            if (fw->fd >= 0) {
                int64_t ms = (left + 999999) / 1000000;
                timeout_ms = ms > INT_MAX ? INT_MAX : (int)ms;
            }
        } else if (fw->fd >= 0) {
            timeout_ms = -1;
        }
        struct pollfd fds[3];
        fds[0].fd = STDIN_FILENO; fds[0].events = POLLIN; fds[0].revents = 0;
        fds[1].fd = managed_peer; fds[1].events = POLLRDHUP | POLLHUP | POLLERR; fds[1].revents = 0;
        fds[2].fd = fw->fd;       fds[2].events = POLLIN; fds[2].revents = 0;
        nfds_t nfds = (fw->fd >= 0) ? 3 : 2;
        int rc = poll(fds, nfds, timeout_ms);
        if (rc < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (rc > 0 && fds[0].revents) return false;
        if (rc > 0 && managed_peer >= 0 && fds[1].revents) { puts("disconnected"); return false; }
        if (fw->fd >= 0) {
            if (rc > 0 && (fds[2].revents & POLLIN)) {
                bool relevant = fw_drain(fw);
                if (relevant && fw_check_changed(fw, last, present, true, &lag_us)) {
                    printf("%lld\n", (long long)lag_us);
                    return true;
                }
            }
        } else {
            if (fw_check_changed(fw, last, present, false, &lag_us)) {
                printf("%lld\n", (long long)lag_us);
                return true;
            }
        }
    }
}

/* The next challenge may immediately follow a short reply: don't wait for delayed ACK. */
static int low_latency(int fd) {
    int enabled = 1;
    if (fd < 0 || setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &enabled, sizeof(enabled)) == 0) return fd;
    close(fd);
    return -1;
}

static int loopback(unsigned port, bool listener) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    struct sockaddr_in addr = {0};
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons((uint16_t)port);
    if (listener) {
        int reuse = 1;
        if (setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse)) == 0 &&
            bind(fd, (struct sockaddr *)&addr, sizeof(addr)) == 0 && listen(fd, 16) == 0) return fd;
    } else if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) == 0) return low_latency(fd);
    close(fd);
    return -1;
}

static int accept_peer(int listener, int timeout_ms) {
    struct pollfd fds[] = {{listener, POLLIN, 0}, {STDIN_FILENO, POLLIN, 0}};
    return poll(fds, 2, timeout_ms) > 0 && (fds[0].revents & POLLIN)
        ? low_latency(accept(listener, NULL, NULL)) : -1;
}

/* A bridge command expects a complete frame or terminates on broken stdin. */
static bool send_frame(int *peer, uint8_t *req) {
    uint32_t n;
    if (fread(req, 1, AM_RELOAD_REQ_HDR, stdin) != AM_RELOAD_REQ_HDR ||
        am_reload_check_prebody(req, AM_RELOAD_REQ_HDR, &n) != AM_OK ||
        fread(req + AM_RELOAD_REQ_HDR, 1, n, stdin) != n) return false;
    uint8_t reply[REPLY_BYTES];
    size_t sent = 0;
    if (*peer >= 0 && transfer_count(*peer, req, AM_RELOAD_REQ_HDR + n, true, 500, &sent) &&
        transfer(*peer, reply, sizeof(reply), false, 500)) {
        hex_line(reply, sizeof(reply));
    } else {
        if (*peer >= 0) close(*peer);
        *peer = -1;
        puts(sent ? "unavailable" : "not-sent");
    }
    return true;
}

/* Local pipes never expose the session key on the TCP wire or in argv. */
static int bridge(unsigned port, const char *source) {
    int listener = loopback(port, true);
    if (listener < 0) { perror("mobile dev: bind loopback"); return 1; }
    struct sockaddr_in addr;
    socklen_t size = sizeof(addr);
    uint8_t secret[AM_RELOAD_KEY_BYTES];
    uint8_t *req = malloc(AM_RELOAD_REQ_HDR + AM_BC_MAX_BYTES);
    if (!req || getsockname(listener, (struct sockaddr *)&addr, &size) != 0 || !entropy(secret, sizeof(secret))) {
        free(req);
        close(listener);
        return 1;
    }
    struct stat last;
    bool present = snapshot(source, &last);
    FileWatcher fw;
    fw_init(&fw, source);
    printf("%u\n", (unsigned)ntohs(addr.sin_port));
    hex_line(secret, sizeof(secret));
    int peer = -1;
    bool managed = false, first_challenge = false;
    uint8_t nonces[2 * AM_RELOAD_NONCE_BYTES];
    int command;
    while ((command = getchar()) != EOF) {
        if (command == 'r') {
            managed = true;
            peer = accept_peer(listener, 2000);
            first_challenge = peer >= 0 && transfer(peer, nonces, AM_RELOAD_NONCE_BYTES, false, 500);
            puts(first_challenge ? "ready" : "unavailable");
            if (!first_challenge) break;
        } else if (command == 'w' || command == 'p') {
            if (!watch(&fw, &last, &present, managed ? peer : -1, command == 'p')) break;
        } else if (command == 'o') {
            if (peer < 0 && !managed) peer = accept_peer(listener, 0);
            bool challenge = first_challenge ||
                (peer >= 0 && transfer(peer, nonces, AM_RELOAD_NONCE_BYTES, false, 500));
            first_challenge = false;
            if (challenge && entropy(nonces + AM_RELOAD_NONCE_BYTES, AM_RELOAD_NONCE_BYTES)) {
                hex_line(nonces, sizeof(nonces));
            } else {
                if (peer >= 0) close(peer);
                peer = -1;
                puts("unavailable");
            }
        } else if (command == 'x') {
            if (peer >= 0) close(peer);
            peer = -1;
        } else if (command != 's' || !send_frame(&peer, req)) break;
    }
    fw_destroy(&fw);
    if (peer >= 0) close(peer);
    close(listener);
    free(req);
    return 0;
}

static size_t load_bytes(const char *path, uint8_t *buf, size_t cap) {
    FILE *f = fopen(path, "rb");
    if (!f) return 0;
    size_t n = fread(buf, 1, cap, f);
    if (fgetc(f) != EOF || ferror(f)) n = 0;
    fclose(f);
    return n;
}

/* Acknowledge the final adapter result, not the core's staged turn status. */
static void serve(int fd, AmIosHost *host, AmReloadAuth *auth, uint8_t *req) {
    for (;;) {
        uint8_t nonce_h[AM_RELOAD_NONCE_BYTES], nonce_c[AM_RELOAD_NONCE_BYTES];
        uint32_t n;
        if (!entropy(nonce_h, sizeof(nonce_h))) break;
        am_reload_challenge(auth, nonce_h);
        if (!transfer(fd, nonce_h, sizeof(nonce_h), true, 500)) break;
        /* Wait indefinitely for an edit, then bound reception of the header/body. */
        struct pollfd f = {fd, POLLIN, 0};
        if (poll(&f, 1, -1) <= 0 || !transfer(fd, req, AM_RELOAD_REQ_HDR, false, 500) ||
            am_reload_check_prebody(req, AM_RELOAD_REQ_HDR, &n) != AM_OK ||
            !transfer(fd, req + AM_RELOAD_REQ_HDR, n, false, 500)) break;
        const uint8_t *ambc;
        uint64_t seq;
        if (am_reload_verify_request(auth, req, AM_RELOAD_REQ_HDR + n, &ambc, &n, &seq, nonce_c) != AM_OK) break;
        int status = am_ios_host_hot_reload_diff(host, ambc, n, NULL, 0);
        if (status == AM_OK) status = am_ios_host_ack_effects(host);
        uint8_t reply[REPLY_BYTES];
        am_wr_i32(reply, status);
        am_reload_host_mac(auth->key, nonce_h, nonce_c, seq, status, reply + 4);
        if (!transfer(fd, reply, sizeof(reply), true, 500)) break;
    }
}

/* Offline integration host: a real runtime turn and AMBP application on mock UIKit. */
static int headless(unsigned port, const char *ambc, const char *key_path) {
    uint8_t key[AM_RELOAD_KEY_BYTES];
    uint8_t *req = malloc(AM_RELOAD_REQ_HDR + AM_BC_MAX_BYTES);
    AmMockUIKit *mock = malloc(sizeof(*mock));
    AmIosHost *host = NULL;
    int fd = -1, rc = 1;
    if (req && mock && load_bytes(key_path, key, sizeof(key)) == sizeof(key)) {
        am_mock_uikit_init(mock);
        AMUIKitOps callbacks = am_mock_uikit_ops();
        host = am_ios_host_create(0, &callbacks, mock);
        size_t n = load_bytes(ambc, req, AM_BC_MAX_BYTES);
        if (host && n && am_ios_host_load_bytecode(host, req, n) == AM_OK &&
            am_ios_host_send_viewport(host, 320 * 16, 640 * 16, 0, 0, 16) == AM_OK &&
            am_ios_host_ack_effects(host) == AM_OK && (fd = loopback(port, false)) >= 0) {
            AmReloadAuth auth;
            am_reload_auth_init(&auth, key);
            serve(fd, host, &auth, req);
            rc = 0;
        }
    }
    if (fd >= 0) close(fd);
    if (host) am_ios_host_destroy(host);
    free(mock);
    free(req);
    if (rc) fprintf(stderr, "mobile dev: headless host failed to mount or connect\n");
    return rc;
}

static uint32_t rd_u32_le(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static void wr_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xffu);
    p[1] = (uint8_t)((v >> 8) & 0xffu);
    p[2] = (uint8_t)((v >> 16) & 0xffu);
    p[3] = (uint8_t)((v >> 24) & 0xffu);
}

static void wr_u64_le(uint8_t *p, uint64_t v) {
    wr_u32_le(p, (uint32_t)(v & 0xffffffffu));
    wr_u32_le(p + 4, (uint32_t)(v >> 32));
}

static bool set_nonblock(int fd) {
    int flags = fcntl(fd, F_GETFL, 0);
    return flags >= 0 && fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0;
}

static bool read_exact_fd(int fd, uint8_t *p, size_t n) {
    while (n) {
        ssize_t got = read(fd, p, n);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return false;
        p += got;
        n -= (size_t)got;
    }
    return true;
}

static bool read_line_fd(int fd, char *buf, size_t cap, char first) {
    if (cap < 2) return false;
    size_t pos = 0;
    buf[pos++] = first;
    while (pos + 1 < cap) {
        char c;
        ssize_t got = read(fd, &c, 1);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return false;
        if (c == '\n') {
            if (pos > 0 && buf[pos - 1] == '\r') pos--;
            buf[pos] = '\0';
            return true;
        }
        buf[pos++] = c;
    }
    return false;
}

static void evict_client(int *clients, int idx) {
    if (clients[idx] >= 0) {
        close(clients[idx]);
        clients[idx] = -1;
    }
}

static void accept_push_clients(int listener, int *clients) {
    for (;;) {
        int cfd = accept(listener, NULL, NULL);
        if (cfd < 0) {
            if (errno == EINTR) continue;
            break;
        }
        cfd = low_latency(cfd);
        if (cfd < 0) continue;
        if (!set_nonblock(cfd)) {
            close(cfd);
            continue;
        }
        int slot = -1;
        for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
            if (clients[i] < 0) { slot = i; break; }
        }
        if (slot < 0) {
            for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
                uint8_t peek = 0;
                ssize_t r = recv(clients[i], &peek, 1, MSG_PEEK | MSG_DONTWAIT);
                if (r == 0 || (r < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
                    evict_client(clients, i);
                    slot = i;
                    break;
                }
            }
        }
        if (slot >= 0) clients[slot] = cfd;
        else close(cfd);
    }
}

static void prune_idle_client(int *clients, int idx, short revents) {
    if (clients[idx] < 0) return;
    if (revents & (POLLHUP | POLLERR | POLLRDHUP)) {
        evict_client(clients, idx);
        return;
    }
    if (revents & POLLIN) {
        uint8_t drain[256];
        int chunks = 0;
        for (;;) {
            ssize_t r = recv(clients[idx], drain, sizeof(drain), MSG_DONTWAIT);
            if (r > 0) {
                if (++chunks >= 64) {
                    /* Evict a peer flooding unexpected inbound bytes on a push-only socket. */
                    evict_client(clients, idx);
                    break;
                }
                continue;
            }
            if (r == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
                evict_client(clients, idx);
            }
            break;
        }
    }
}

static void prune_all_clients(int *clients) {
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
        if (clients[i] < 0) continue;
        struct pollfd p = {clients[i], POLLIN | POLLRDHUP | POLLHUP | POLLERR, 0};
        if (poll(&p, 1, 0) > 0 && p.revents) prune_idle_client(clients, i, p.revents);
    }
}

/* Non-blocking fast broadcast across all healthy clients, then bounded drain/evict for slow peers. */
static int broadcast_frame(int *clients, const uint8_t *frame, size_t total, int64_t *push_us_out) {
    int64_t t0 = now_ns(CLOCK_MONOTONIC);
    size_t off[PUSH_MAX_CLIENTS];
    int sent = 0;
    int pending = 0;
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
        off[i] = 0;
        if (clients[i] < 0) continue;
        while (off[i] < total) {
            ssize_t got = send(clients[i], frame + off[i], total - off[i], MSG_DONTWAIT | MSG_NOSIGNAL);
            if (got > 0) {
                off[i] += (size_t)got;
                continue;
            }
            if (got < 0 && errno == EINTR) continue;
            if (got < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) break;
            evict_client(clients, i);
            break;
        }
        if (clients[i] >= 0) {
            if (off[i] == total) sent++;
            else pending++;
        }
    }
    if (pending > 0) {
        int64_t deadline = now_ns(CLOCK_MONOTONIC) + INT64_C(100000000);
        while (pending > 0) {
            int64_t left = deadline - now_ns(CLOCK_MONOTONIC);
            if (left <= 0) break;
            struct pollfd pfds[PUSH_MAX_CLIENTS];
            int map[PUSH_MAX_CLIENTS];
            nfds_t n = 0;
            for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
                if (clients[i] >= 0 && off[i] < total) {
                    pfds[n].fd = clients[i];
                    pfds[n].events = POLLOUT;
                    pfds[n].revents = 0;
                    map[n] = i;
                    n++;
                }
            }
            if (n == 0) break;
            int rc = poll(pfds, n, (int)((left + 999999) / 1000000));
            if (rc < 0) {
                if (errno == EINTR) continue;
                break;
            }
            if (rc == 0) break;
            for (nfds_t k = 0; k < n; ++k) {
                int idx = map[k];
                if (!pfds[k].revents) continue;
                if (pfds[k].revents & (POLLERR | POLLHUP | POLLNVAL)) {
                    evict_client(clients, idx);
                    pending--;
                    continue;
                }
                while (off[idx] < total) {
                    ssize_t got = send(clients[idx], frame + off[idx], total - off[idx], MSG_DONTWAIT | MSG_NOSIGNAL);
                    if (got > 0) {
                        off[idx] += (size_t)got;
                        continue;
                    }
                    if (got < 0 && errno == EINTR) continue;
                    if (got < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) break;
                    evict_client(clients, idx);
                    pending--;
                    break;
                }
                if (clients[idx] >= 0 && off[idx] == total) {
                    sent++;
                    pending--;
                }
            }
        }
        for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
            if (clients[i] >= 0 && off[i] < total) evict_client(clients, i);
        }
    }
    if (push_us_out) *push_us_out = (now_ns(CLOCK_MONOTONIC) - t0) / 1000;
    return sent;
}

static bool parse_push_cmd(const char *line, uint8_t *kind_out, uint64_t *seq_out, uint32_t *len_out) {
    if (line[0] != 'P' || line[1] != ' ') return false;
    const char *p = line + 2;
    char *end = NULL;
    if (*p < '0' || *p > '9') return false;
    errno = 0;
    unsigned long kind = strtoul(p, &end, 10);
    if (errno || end == p || *end != ' ' || kind < AMDV_KIND_FULL_AMBC || kind > AMDV_KIND_PING) return false;
    p = end + 1;
    if (*p < '0' || *p > '9') return false;
    unsigned long long seq = strtoull(p, &end, 10);
    if (errno || end == p || *end != ' ') return false;
    p = end + 1;
    if (*p < '0' || *p > '9') return false;
    unsigned long plen = strtoul(p, &end, 10);
    if (errno || end == p || *end != '\0' || plen > AMDV_MAX_PAYLOAD) return false;
    *kind_out = (uint8_t)kind;
    *seq_out = (uint64_t)seq;
    *len_out = (uint32_t)plen;
    return true;
}

/* Persistent AMDV v1 multi-client TCP push hub with optional inotify/kqueue file watch. */
static int push_hub(unsigned port, const char *watch_path) {
    int listener = loopback(port, true);
    if (listener < 0) { perror("mobile dev: push-hub bind loopback"); return 1; }
    if (!set_nonblock(listener)) { close(listener); return 1; }
    struct sockaddr_in addr;
    socklen_t size = sizeof(addr);
    uint8_t *frame = malloc(AMDV_HDR_BYTES + AMDV_MAX_PAYLOAD);
    if (!frame || getsockname(listener, (struct sockaddr *)&addr, &size) != 0) {
        free(frame);
        close(listener);
        return 1;
    }
    int clients[PUSH_MAX_CLIENTS];
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) clients[i] = -1;
    FileWatcher fw;
    struct stat last;
    bool present = false;
    if (watch_path) {
        present = snapshot(watch_path, &last);
        fw_init(&fw, watch_path);
    }
    printf("LISTEN %u\n", (unsigned)ntohs(addr.sin_port));
    fflush(stdout);
    int rc_exit = 0;
    for (;;) {
        struct pollfd fds[3 + PUSH_MAX_CLIENTS];
        int slot_map[PUSH_MAX_CLIENTS];
        fds[0].fd = STDIN_FILENO; fds[0].events = POLLIN; fds[0].revents = 0;
        fds[1].fd = listener;     fds[1].events = POLLIN; fds[1].revents = 0;
        fds[2].fd = (watch_path ? fw.fd : -1); fds[2].events = POLLIN; fds[2].revents = 0;
        nfds_t nfds = 3;
        for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
            if (clients[i] >= 0) {
                fds[nfds].fd = clients[i];
                fds[nfds].events = POLLIN | POLLRDHUP | POLLHUP | POLLERR;
                fds[nfds].revents = 0;
                slot_map[nfds - 3] = i;
                nfds++;
            }
        }
        int timeout_ms = (watch_path && fw.fd < 0) ? 1 : -1;
        int ready = poll(fds, nfds, timeout_ms);
        if (ready < 0) {
            if (errno == EINTR) continue;
            rc_exit = 1;
            break;
        }
        if (ready > 0 && (fds[1].revents & POLLIN)) {
            accept_push_clients(listener, clients);
        }
        for (nfds_t k = 3; k < nfds; ++k) {
            if (fds[k].revents) prune_idle_client(clients, slot_map[k - 3], fds[k].revents);
        }
        if (watch_path) {
            int64_t lag_us = -1;
            if (fw.fd >= 0) {
                if (ready > 0 && (fds[2].revents & POLLIN) && fw_drain(&fw) &&
                    fw_check_changed(&fw, &last, &present, true, &lag_us)) {
                    printf("W %lld\n", (long long)lag_us);
                    fflush(stdout);
                }
            } else if (fw_check_changed(&fw, &last, &present, false, &lag_us)) {
                printf("W %lld\n", (long long)lag_us);
                fflush(stdout);
            }
        }
        if (ready > 0 && (fds[0].revents & (POLLIN | POLLHUP | POLLERR))) {
            uint8_t first = 0;
            ssize_t r = read(STDIN_FILENO, &first, 1);
            if (r == 0) break;
            if (r < 0) {
                if (errno == EINTR) continue;
                rc_exit = 1;
                break;
            }
            if (first == '\n' || first == '\r') continue;
            if (first == 'Q') {
                char line[16];
                (void)read_line_fd(STDIN_FILENO, line, sizeof(line), 'Q');
                break;
            }
            uint32_t plen = 0;
            if (first == 'A') {
                frame[0] = 'A';
                if (!read_exact_fd(STDIN_FILENO, frame + 1, AMDV_HDR_BYTES - 1)) { rc_exit = 1; break; }
                uint32_t magic = rd_u32_le(frame);
                uint8_t kind = frame[4];
                plen = rd_u32_le(frame + 13);
                if (magic != AMDV_MAGIC || kind < AMDV_KIND_FULL_AMBC ||
                    kind > AMDV_KIND_PING || plen > AMDV_MAX_PAYLOAD) {
                    rc_exit = 1;
                    break;
                }
                if (plen > 0 && !read_exact_fd(STDIN_FILENO, frame + AMDV_HDR_BYTES, plen)) {
                    rc_exit = 1;
                    break;
                }
            } else if (first == 'P') {
                char line[128];
                uint8_t kind = 0;
                uint64_t seq = 0;
                if (!read_line_fd(STDIN_FILENO, line, sizeof(line), 'P') ||
                    !parse_push_cmd(line, &kind, &seq, &plen)) {
                    rc_exit = 1;
                    break;
                }
                wr_u32_le(frame, AMDV_MAGIC);
                frame[4] = kind;
                wr_u64_le(frame + 5, seq);
                wr_u32_le(frame + 13, plen);
                if (plen > 0 && !read_exact_fd(STDIN_FILENO, frame + AMDV_HDR_BYTES, plen)) {
                    rc_exit = 1;
                    break;
                }
            } else {
                rc_exit = 1;
                break;
            }
            accept_push_clients(listener, clients);
            prune_all_clients(clients);
            int64_t push_us = 0;
            int sent = broadcast_frame(clients, frame, AMDV_HDR_BYTES + plen, &push_us);
            printf("OK %d %lld\n", sent, (long long)push_us);
            fflush(stdout);
        }
    }
    if (watch_path) fw_destroy(&fw);
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) evict_client(clients, i);
    close(listener);
    free(frame);
    return rc_exit;
}

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    char *end;
    unsigned long port = strtoul(argv[2], &end, 10);
    if (end == argv[2] || *end || port > 65535) return 2;
    setvbuf(stdin, NULL, _IONBF, 0);
    setvbuf(stdout, NULL, _IOLBF, 0);
    signal(SIGPIPE, SIG_IGN);
    if (argc == 4 && strcmp(argv[1], "bridge") == 0) return bridge((unsigned)port, argv[3]);
    if (argc == 5 && port && strcmp(argv[1], "host") == 0) return headless((unsigned)port, argv[3], argv[4]);
    if (argc == 3 && strcmp(argv[1], "push-hub") == 0) return push_hub((unsigned)port, NULL);
    if (argc == 5 && strcmp(argv[1], "push-hub") == 0 && strcmp(argv[3], "--watch") == 0)
        return push_hub((unsigned)port, argv[4]);
    return 2;
}
