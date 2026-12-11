/* Linux development adapter: local TCP and nanosecond stat for touch_cli.aln.
 * The CLI owns compilation, HMAC framing, sequencing and retry policy of the
 * reload bridge. The push hub authenticates its own AMDV v2 clients. */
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
#include <sys/uio.h>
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
    AMDV_KIND_HELLO = 6, /* hub -> client: version, session id, hub nonce */
    AMDV_KIND_AUTH = 7,  /* client -> hub: client nonce, session id, HMAC proof */
    AMDV_VERSION = 2,
    AMDV_KEY_BYTES = 32,
    AMDV_SID_BYTES = 8,
    AMDV_NONCE_BYTES = 32,
    AMDV_TAG_BYTES = 32,
    AMDV_HELLO_BYTES = 4 + AMDV_SID_BYTES + AMDV_NONCE_BYTES,
    AMDV_AUTH_BYTES = AMDV_NONCE_BYTES + AMDV_SID_BYTES + 32,
    PUSH_MAX_CLIENTS = 16,
    PUSH_MAX_PENDING = 16,
    PUSH_AUTH_MS = 2000,
    PUSH_CATCHUP_MS = 3000,
    PUSH_RING_FRAMES = 64,
    PUSH_RING_BYTES = 8 * 1024 * 1024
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
            if (peer >= 0) { close(peer); peer = -1; }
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

static uint64_t rd_u64_le(const uint8_t *p) {
    return (uint64_t)rd_u32_le(p) | ((uint64_t)rd_u32_le(p + 4) << 32);
}

/* ------------------------------------------------------------------------- */
/* AMDV v2 push hub. Every accepted socket first gets HELLO (version, session */
/* id, hub nonce) and must answer with AUTH, an HMAC-SHA256 proof under the   */
/* per-session key, within PUSH_AUTH_MS. Only then does it take a broadcast   */
/* slot. Each frame it receives is followed by a 32-byte tag under a key      */
/* bound to both nonces and a per-connection counter, so a process that does  */
/* not hold the key can neither read the stream nor impersonate the hub. A    */
/* ring of recent frames and the newest full AMBC image catch up a client     */
/* that reconnects: missed frames are replayed in order, or the image is sent */
/* first when the ring no longer reaches back to the client's resume point.   */
/* ------------------------------------------------------------------------- */

typedef struct {
    int fd;
    uint64_t ctr;                 /* frames tagged on this connection so far */
    uint8_t kc[32];               /* per-connection frame key */
} PushClient;

typedef struct {
    int fd;
    int64_t deadline_ns;
    size_t got;
    uint8_t nonce_h[AMDV_NONCE_BYTES];
    uint8_t buf[AMDV_HDR_BYTES + AMDV_AUTH_BYTES];
} PushPending;

typedef struct {
    uint8_t kind;
    uint64_t seq;
    uint32_t len;
    uint8_t *data;
    uint8_t digest[32];           /* SHA-256 of data, computed once per frame */
} PushRec;

typedef struct {
    uint8_t key[AMDV_KEY_BYTES];
    uint8_t sid[AMDV_SID_BYTES];
    uint8_t empty_digest[32];
    PushClient clients[PUSH_MAX_CLIENTS];
    PushPending pending[PUSH_MAX_PENDING];
    PushRec ring[PUSH_RING_FRAMES];
    int ring_start;
    int ring_count;
    size_t ring_bytes;
    uint64_t ring_floor;          /* every stored frame with seq > ring_floor is still in the ring */
    uint64_t head_seq;            /* newest stored frame or snapshot epoch */
    PushRec snap;                 /* newest full AMBC image */
    bool snap_valid;
} PushHub;

static bool ct_equal(const uint8_t *a, const uint8_t *b, size_t n) {
    uint8_t d = 0;
    for (size_t i = 0; i < n; ++i) d |= (uint8_t)(a[i] ^ b[i]);
    return d == 0;
}

/* AUTH proof: HMAC(K, "AMDV2 auth" || nonce_h || nonce_c || sid || u64le(resume_seq)). */
static void amdv_auth_mac(const uint8_t *key, const uint8_t *nonce_h, const uint8_t *nonce_c,
                          const uint8_t *sid, uint64_t resume, uint8_t out[32]) {
    uint8_t m[10 + 2 * AMDV_NONCE_BYTES + AMDV_SID_BYTES + 8];
    memcpy(m, "AMDV2 auth", 10);
    memcpy(m + 10, nonce_h, AMDV_NONCE_BYTES);
    memcpy(m + 10 + AMDV_NONCE_BYTES, nonce_c, AMDV_NONCE_BYTES);
    memcpy(m + 10 + 2 * AMDV_NONCE_BYTES, sid, AMDV_SID_BYTES);
    wr_u64_le(m + 10 + 2 * AMDV_NONCE_BYTES + AMDV_SID_BYTES, resume);
    am_hmac_sha256(key, AMDV_KEY_BYTES, m, sizeof(m), out);
}

/* Per-connection frame key: HMAC(K, "AMDV2 conn" || nonce_h || nonce_c). */
static void amdv_conn_key(const uint8_t *key, const uint8_t *nonce_h, const uint8_t *nonce_c, uint8_t out[32]) {
    uint8_t m[10 + 2 * AMDV_NONCE_BYTES];
    memcpy(m, "AMDV2 conn", 10);
    memcpy(m + 10, nonce_h, AMDV_NONCE_BYTES);
    memcpy(m + 10 + AMDV_NONCE_BYTES, nonce_c, AMDV_NONCE_BYTES);
    am_hmac_sha256(key, AMDV_KEY_BYTES, m, sizeof(m), out);
}

/* Frame tag: HMAC(Kc, u64le(ctr) || 17-byte header || SHA-256(payload)). */
static void amdv_frame_tag(const uint8_t *kc, uint64_t ctr, const uint8_t *hdr, const uint8_t *digest,
                           uint8_t out[32]) {
    uint8_t m[8 + AMDV_HDR_BYTES + 32];
    wr_u64_le(m, ctr);
    memcpy(m + 8, hdr, AMDV_HDR_BYTES);
    memcpy(m + 8 + AMDV_HDR_BYTES, digest, 32);
    am_hmac_sha256(kc, 32, m, sizeof(m), out);
}

static void amdv_header(uint8_t *hdr, uint8_t kind, uint64_t seq, uint32_t len) {
    wr_u32_le(hdr, AMDV_MAGIC);
    hdr[4] = kind;
    wr_u64_le(hdr + 5, seq);
    wr_u32_le(hdr + 13, len);
}

static bool write_all_fd(int fd, const uint8_t *p, size_t n) {
    while (n) {
        ssize_t got = write(fd, p, n);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return false;
        p += got;
        n -= (size_t)got;
    }
    return true;
}

/* A fresh per-session key goes to a new 0600 file renamed over `path`, so a stale
 * file or a planted symlink there is replaced, never written through. */
static bool write_key_file(const char *path, const uint8_t *key) {
    char tmp[PATH_MAX];
    int n = snprintf(tmp, sizeof(tmp), "%s.%ld.tmp", path, (long)getpid());
    if (n < 0 || (size_t)n >= sizeof(tmp)) return false;
    int fd = open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return false;
    bool ok = write_all_fd(fd, key, AMDV_KEY_BYTES);
    if (close(fd) != 0) ok = false;
    if (ok && rename(tmp, path) == 0) return true;
    unlink(tmp);
    return false;
}

/* A provisioned key must be a 32-byte regular file of this user that group and
 * others cannot read, as ssh requires of private keys. */
static bool load_key_file(const char *path, uint8_t *key) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return false;
    struct stat st;
    bool ok = fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == getuid() &&
              (st.st_mode & 077) == 0 && st.st_size == AMDV_KEY_BYTES && read_exact_fd(fd, key, AMDV_KEY_BYTES);
    close(fd);
    return ok;
}

static void rec_free(PushRec *r) {
    free(r->data);
    r->data = NULL;
    r->len = 0;
}

/* Fill an empty record with a copy of data; false on allocation failure. */
static bool rec_set(PushRec *r, uint8_t kind, uint64_t seq, const uint8_t *data, uint32_t len,
                    const uint8_t *digest) {
    uint8_t *copy = NULL;
    if (len) {
        copy = malloc(len);
        if (!copy) return false;
        memcpy(copy, data, len);
    }
    r->kind = kind;
    r->seq = seq;
    r->len = len;
    r->data = copy;
    memcpy(r->digest, digest, 32);
    return true;
}

static void ring_evict_oldest(PushHub *h) {
    PushRec *r = &h->ring[h->ring_start];
    h->ring_floor = r->seq;
    h->ring_bytes -= r->len;
    rec_free(r);
    h->ring_start = (h->ring_start + 1) % PUSH_RING_FRAMES;
    h->ring_count--;
}

/* Forget every stored frame: clients behind `floor` then take the snapshot. */
static void ring_clear(PushHub *h, uint64_t floor) {
    while (h->ring_count) ring_evict_oldest(h);
    h->ring_start = 0;
    h->ring_floor = floor;
}

/* Keep a broadcast frame for catch-up, evicting the oldest past the frame or byte cap. */
static void ring_push(PushHub *h, uint8_t kind, uint64_t seq, const uint8_t *data, uint32_t len,
                      const uint8_t *digest) {
    while (h->ring_count == PUSH_RING_FRAMES || (h->ring_count && h->ring_bytes + len > PUSH_RING_BYTES))
        ring_evict_oldest(h);
    PushRec *r = &h->ring[(h->ring_start + h->ring_count) % PUSH_RING_FRAMES];
    if (!rec_set(r, kind, seq, data, len, digest)) {
        ring_clear(h, seq);
        return;
    }
    h->ring_count++;
    h->ring_bytes += len;
}

/* Replace the catch-up image; it is invalid when the copy cannot be made. */
static void snap_set(PushHub *h, uint8_t kind, uint64_t seq, const uint8_t *data, uint32_t len) {
    uint8_t digest[32];
    am_sha256(data, len, digest);
    rec_free(&h->snap);
    h->snap_valid = rec_set(&h->snap, kind, seq, data, len, digest);
}

static void evict_client(PushClient *c) {
    if (c->fd >= 0) {
        close(c->fd);
        c->fd = -1;
    }
}

static void drop_pending(PushPending *p) {
    if (p->fd >= 0) {
        close(p->fd);
        p->fd = -1;
    }
}

/* Blocking-with-deadline send on a non-blocking socket. */
static bool send_until(int fd, const uint8_t *p, size_t n, int64_t deadline) {
    while (n) {
        int64_t left = deadline - now_ns(CLOCK_MONOTONIC);
        if (left <= 0) return false;
        ssize_t got = send(fd, p, n, MSG_DONTWAIT | MSG_NOSIGNAL);
        if (got > 0) {
            p += got;
            n -= (size_t)got;
            continue;
        }
        if (got < 0 && errno == EINTR) continue;
        if (got < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            struct pollfd pf = {fd, POLLOUT, 0};
            int rc = poll(&pf, 1, (int)((left + 999999) / 1000000));
            if (rc < 0 && errno == EINTR) continue;
            if (rc <= 0 || (pf.revents & (POLLERR | POLLHUP | POLLNVAL))) return false;
            continue;
        }
        return false;
    }
    return true;
}

/* Send one stored record to one client with the next tag of its connection. */
static bool send_rec(PushClient *c, const PushRec *r, int64_t deadline) {
    uint8_t hdr[AMDV_HDR_BYTES], tag[AMDV_TAG_BYTES];
    amdv_header(hdr, r->kind, r->seq, r->len);
    amdv_frame_tag(c->kc, c->ctr++, hdr, r->digest, tag);
    return send_until(c->fd, hdr, sizeof(hdr), deadline) &&
           (r->len == 0 || send_until(c->fd, r->data, r->len, deadline)) &&
           send_until(c->fd, tag, sizeof(tag), deadline);
}

/* Bring a newly authenticated client to the head: replay the ring after its resume point
 * when the ring still reaches back that far, else send the newest full image first. A
 * different session id, or a resume point past the head, is a client that has nothing of
 * this session. A PING carrying head_seq always ends catch-up. */
static bool push_catch_up(PushHub *h, PushClient *c, const uint8_t *sid, uint64_t resume) {
    int64_t deadline = now_ns(CLOCK_MONOTONIC) + (int64_t)PUSH_CATCHUP_MS * 1000000;
    bool same = memcmp(sid, h->sid, AMDV_SID_BYTES) == 0 && resume <= h->head_seq;
    uint64_t from = same ? resume : 0;
    if ((!same || resume < h->ring_floor) && h->snap_valid && (!same || h->snap.seq > resume)) {
        if (!send_rec(c, &h->snap, deadline)) return false;
        from = h->snap.seq;
    }
    for (int i = 0; i < h->ring_count; ++i) {
        const PushRec *r = &h->ring[(h->ring_start + i) % PUSH_RING_FRAMES];
        if (r->seq > from && !send_rec(c, r, deadline)) return false;
    }
    PushRec sync = {AMDV_KIND_PING, h->head_seq, 0, NULL, {0}};
    memcpy(sync.digest, h->empty_digest, 32);
    return send_rec(c, &sync, deadline);
}

/* Every accepted socket gets HELLO and joins the bounded pending set; when it is full the
 * oldest pending socket makes room, so unauthenticated peers never hold a broadcast slot. */
static void accept_push_clients(PushHub *h, int listener) {
    for (;;) {
        int cfd = accept(listener, NULL, NULL);
        if (cfd < 0) {
            if (errno == EINTR) continue;
            break;
        }
        cfd = low_latency(cfd);
        if (cfd < 0) continue;
        int slot = 0;
        for (int i = 0; i < PUSH_MAX_PENDING; ++i) {
            if (h->pending[i].fd < 0) { slot = i; break; }
            if (h->pending[i].deadline_ns < h->pending[slot].deadline_ns) slot = i;
        }
        PushPending *p = &h->pending[slot];
        drop_pending(p);
        uint8_t hello[AMDV_HDR_BYTES + AMDV_HELLO_BYTES];
        amdv_header(hello, AMDV_KIND_HELLO, h->head_seq, AMDV_HELLO_BYTES);
        wr_u32_le(hello + AMDV_HDR_BYTES, AMDV_VERSION);
        memcpy(hello + AMDV_HDR_BYTES + 4, h->sid, AMDV_SID_BYTES);
        if (!set_nonblock(cfd) || !entropy(p->nonce_h, AMDV_NONCE_BYTES)) {
            close(cfd);
            continue;
        }
        memcpy(hello + AMDV_HDR_BYTES + 4 + AMDV_SID_BYTES, p->nonce_h, AMDV_NONCE_BYTES);
        if (send(cfd, hello, sizeof(hello), MSG_DONTWAIT | MSG_NOSIGNAL) != (ssize_t)sizeof(hello)) {
            close(cfd);
            continue;
        }
        p->fd = cfd;
        p->got = 0;
        p->deadline_ns = now_ns(CLOCK_MONOTONIC) + (int64_t)PUSH_AUTH_MS * 1000000;
    }
}

/* A free broadcast slot, reclaiming one whose peer already hung up; -1 when all are live. */
static int free_client_slot(PushHub *h) {
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i)
        if (h->clients[i].fd < 0) return i;
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
        uint8_t peek = 0;
        ssize_t r = recv(h->clients[i].fd, &peek, 1, MSG_PEEK | MSG_DONTWAIT);
        if (r == 0 || (r < 0 && errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
            evict_client(&h->clients[i]);
            return i;
        }
    }
    return -1;
}

static bool auth_header_ok(const uint8_t *b) {
    return rd_u32_le(b) == AMDV_MAGIC && b[4] == AMDV_KIND_AUTH && rd_u32_le(b + 13) == AMDV_AUTH_BYTES;
}

/* Collect the fixed-size AUTH; a valid proof promotes the socket to a broadcast slot and
 * runs catch-up, while EOF, a malformed header (checked as soon as it is complete, so an
 * HTTP request or other garbage is dropped at once) or a wrong proof closes it. */
static void pending_input(PushHub *h, PushPending *p) {
    const size_t want = sizeof(p->buf);
    while (p->got < want) {
        ssize_t r = recv(p->fd, p->buf + p->got, want - p->got, MSG_DONTWAIT);
        if (r > 0) {
            p->got += (size_t)r;
            if (p->got >= AMDV_HDR_BYTES && !auth_header_ok(p->buf)) {
                drop_pending(p);
                return;
            }
            continue;
        }
        if (r < 0 && errno == EINTR) continue;
        if (r < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) return;
        drop_pending(p);
        return;
    }
    const uint8_t *b = p->buf, *nonce_c = b + AMDV_HDR_BYTES, *sid = nonce_c + AMDV_NONCE_BYTES;
    uint64_t resume = rd_u64_le(b + 5);
    uint8_t mac[32];
    amdv_auth_mac(h->key, p->nonce_h, nonce_c, sid, resume, mac);
    bool ok = auth_header_ok(b) && ct_equal(mac, sid + AMDV_SID_BYTES, 32);
    int slot = ok ? free_client_slot(h) : -1;
    if (slot < 0) {
        drop_pending(p);
        return;
    }
    PushClient *c = &h->clients[slot];
    amdv_conn_key(h->key, p->nonce_h, nonce_c, c->kc);
    c->fd = p->fd;
    c->ctr = 0;
    p->fd = -1;
    if (!push_catch_up(h, c, sid, resume)) evict_client(c);
}

/* Close pending sockets past their AUTH deadline; ms until the next deadline, or -1. */
static int expire_pending(PushHub *h) {
    int64_t now = now_ns(CLOCK_MONOTONIC), next = -1;
    for (int i = 0; i < PUSH_MAX_PENDING; ++i) {
        PushPending *p = &h->pending[i];
        if (p->fd < 0) continue;
        int64_t left = p->deadline_ns - now;
        if (left <= 0) drop_pending(p);
        else if (next < 0 || left < next) next = left;
    }
    return next < 0 ? -1 : (int)((next + 999999) / 1000000);
}

static void prune_idle_client(PushClient *c, short revents) {
    if (c->fd < 0) return;
    if (revents & (POLLHUP | POLLERR | POLLRDHUP)) {
        evict_client(c);
        return;
    }
    if (revents & POLLIN) {
        uint8_t drain[256];
        int chunks = 0;
        for (;;) {
            ssize_t r = recv(c->fd, drain, sizeof(drain), MSG_DONTWAIT);
            if (r > 0) {
                if (++chunks >= 64) {
                    /* Evict a peer flooding unexpected inbound bytes on a push-only socket. */
                    evict_client(c);
                    break;
                }
                continue;
            }
            if (r == 0 || (errno != EAGAIN && errno != EWOULDBLOCK && errno != EINTR)) {
                evict_client(c);
            }
            break;
        }
    }
}

static void prune_all_clients(PushHub *h) {
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
        PushClient *c = &h->clients[i];
        if (c->fd < 0) continue;
        struct pollfd p = {c->fd, POLLIN | POLLRDHUP | POLLHUP | POLLERR, 0};
        if (poll(&p, 1, 0) > 0 && p.revents) prune_idle_client(c, p.revents);
    }
}

/* Non-blocking send of the rest of one tagged frame (frame bytes, then this client's tag). */
static bool push_some(int fd, const uint8_t *frame, size_t total, const uint8_t *tag, size_t *off) {
    while (*off < total + AMDV_TAG_BYTES) {
        struct iovec iov[2];
        int n = 0;
        if (*off < total) {
            iov[n].iov_base = (void *)(frame + *off);
            iov[n++].iov_len = total - *off;
            iov[n].iov_base = (void *)tag;
            iov[n++].iov_len = AMDV_TAG_BYTES;
        } else {
            iov[n].iov_base = (void *)(tag + (*off - total));
            iov[n++].iov_len = AMDV_TAG_BYTES - (*off - total);
        }
        struct msghdr msg;
        memset(&msg, 0, sizeof(msg));
        msg.msg_iov = iov;
        msg.msg_iovlen = n;
        ssize_t got = sendmsg(fd, &msg, MSG_DONTWAIT | MSG_NOSIGNAL);
        if (got > 0) {
            *off += (size_t)got;
            continue;
        }
        if (got < 0 && errno == EINTR) continue;
        return got < 0 && (errno == EAGAIN || errno == EWOULDBLOCK);
    }
    return true;
}

/* Non-blocking fast broadcast across all authenticated clients, each frame tagged for its
 * connection, then bounded drain/evict for slow peers. */
static int broadcast_frame(PushHub *h, const uint8_t *frame, size_t total, const uint8_t *digest,
                           int64_t *push_us_out) {
    int64_t t0 = now_ns(CLOCK_MONOTONIC);
    const size_t want = total + AMDV_TAG_BYTES;
    uint8_t tags[PUSH_MAX_CLIENTS][AMDV_TAG_BYTES];
    size_t off[PUSH_MAX_CLIENTS];
    int sent = 0;
    int pending = 0;
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
        PushClient *c = &h->clients[i];
        off[i] = 0;
        if (c->fd < 0) continue;
        amdv_frame_tag(c->kc, c->ctr++, frame, digest, tags[i]);
        if (!push_some(c->fd, frame, total, tags[i], &off[i])) evict_client(c);
        else if (off[i] == want) sent++;
        else pending++;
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
                if (h->clients[i].fd >= 0 && off[i] < want) {
                    pfds[n].fd = h->clients[i].fd;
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
                PushClient *c = &h->clients[idx];
                if (!pfds[k].revents) continue;
                if ((pfds[k].revents & (POLLERR | POLLHUP | POLLNVAL)) ||
                    !push_some(c->fd, frame, total, tags[idx], &off[idx])) {
                    evict_client(c);
                    pending--;
                    continue;
                }
                if (off[idx] == want) {
                    sent++;
                    pending--;
                }
            }
        }
        for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
            if (h->clients[i].fd >= 0 && off[i] < want) evict_client(&h->clients[i]);
        }
    }
    if (push_us_out) *push_us_out = (now_ns(CLOCK_MONOTONIC) - t0) / 1000;
    return sent;
}

/* `P kind seq len [image_len]` (broadcast, optionally with the post-edit full image a
 * DELTA_AMDP leaves the client at) or `S seq len` (catch-up image only, no broadcast):
 * decimal fields separated by single spaces, the line ending right after the last one. */
static bool parse_push_cmd(const char *line, bool *snap_only, uint8_t *kind_out, uint64_t *seq_out,
                           uint32_t *len_out, uint32_t *img_out) {
    if ((line[0] != 'P' && line[0] != 'S') || line[1] != ' ') return false;
    *snap_only = line[0] == 'S';
    unsigned long long v[4] = {0, 0, 0, 0};
    int want = *snap_only ? 2 : 3, got = 0;
    const char *p = line + 2;
    for (;;) {
        char *end = NULL;
        if (*p < '0' || *p > '9') return false;
        errno = 0;
        v[got++] = strtoull(p, &end, 10);
        if (errno || end == p) return false;
        if (*end == '\0') break;
        /* A fifth field, or a space after the fourth, is a malformed command, not one to cut short. */
        if (*end != ' ' || got == 4) return false;
        p = end + 1;
    }
    if (got != want && !(got == 4 && !*snap_only)) return false;
    if (*snap_only) {
        v[2] = v[1];
        v[1] = v[0];
        v[0] = AMDV_KIND_FULL_AMBC;
    }
    if (v[0] < AMDV_KIND_FULL_AMBC || v[0] > AMDV_KIND_PING || v[2] > AMDV_MAX_PAYLOAD || v[3] > AMDV_MAX_PAYLOAD)
        return false;
    *kind_out = (uint8_t)v[0];
    *seq_out = (uint64_t)v[1];
    *len_out = (uint32_t)v[2];
    *img_out = (uint32_t)v[3];
    return true;
}

static bool code_kind(uint8_t kind) {
    return kind == AMDV_KIND_FULL_AMBC || kind == AMDV_KIND_DELTA_AMDP || kind == AMDV_KIND_REPLAY_AMBC;
}

/* Store a broadcast frame for catch-up: the ring keeps every non-PING frame, a FULL/REPLAY
 * payload or an attached image becomes the catch-up image, and a DELTA_AMDP without one
 * leaves no valid image. */
static void hub_record(PushHub *h, const uint8_t *frame, uint32_t plen, const uint8_t *digest,
                       const uint8_t *img, uint32_t ilen) {
    uint8_t kind = frame[4];
    uint64_t seq = rd_u64_le(frame + 5);
    if (kind == AMDV_KIND_PING) return;
    h->head_seq = seq;
    ring_push(h, kind, seq, frame + AMDV_HDR_BYTES, plen, digest);
    uint8_t snap_kind = kind == AMDV_KIND_REPLAY_AMBC ? AMDV_KIND_REPLAY_AMBC : AMDV_KIND_FULL_AMBC;
    if (img) snap_set(h, snap_kind, seq, img, ilen);
    else if (kind == AMDV_KIND_FULL_AMBC || kind == AMDV_KIND_REPLAY_AMBC)
        snap_set(h, kind, seq, frame + AMDV_HDR_BYTES, plen);
    else if (kind == AMDV_KIND_DELTA_AMDP) {
        rec_free(&h->snap);
        h->snap_valid = false;
    }
}

/* One daemon command on stdin. Returns 1 to keep serving, 0 to stop cleanly (EOF or Q) and
 * -1 on a protocol error, including a non-PING frame whose seq does not advance the head. */
static int hub_command(PushHub *h, int listener, uint8_t *frame) {
    uint8_t first = 0;
    ssize_t r = read(STDIN_FILENO, &first, 1);
    if (r == 0) return 0;
    if (r < 0) return errno == EINTR ? 1 : -1;
    if (first == '\n' || first == '\r') return 1;
    if (first == 'Q') {
        char line[16];
        (void)read_line_fd(STDIN_FILENO, line, sizeof(line), 'Q');
        return 0;
    }
    bool snap_only = false;
    uint8_t kind = 0;
    uint64_t seq = 0;
    uint32_t plen = 0, ilen = 0;
    if (first == 'A') {
        frame[0] = 'A';
        if (!read_exact_fd(STDIN_FILENO, frame + 1, AMDV_HDR_BYTES - 1)) return -1;
        kind = frame[4];
        seq = rd_u64_le(frame + 5);
        plen = rd_u32_le(frame + 13);
        if (rd_u32_le(frame) != AMDV_MAGIC || kind < AMDV_KIND_FULL_AMBC || kind > AMDV_KIND_PING ||
            plen > AMDV_MAX_PAYLOAD) return -1;
    } else if (first == 'P' || first == 'S') {
        char line[128];
        if (!read_line_fd(STDIN_FILENO, line, sizeof(line), (char)first) ||
            !parse_push_cmd(line, &snap_only, &kind, &seq, &plen, &ilen)) return -1;
    } else {
        return -1;
    }
    if (snap_only ? seq < h->head_seq : (kind != AMDV_KIND_PING && seq <= h->head_seq)) return -1;
    if (ilen && !code_kind(kind)) return -1;
    amdv_header(frame, kind, seq, plen);
    if (plen > 0 && !read_exact_fd(STDIN_FILENO, frame + AMDV_HDR_BYTES, plen)) return -1;
    uint8_t *img = NULL;
    if (ilen) {
        img = malloc(ilen);
        if (!img || !read_exact_fd(STDIN_FILENO, img, ilen)) {
            free(img);
            return -1;
        }
    }
    if (snap_only) {
        ring_clear(h, seq);
        h->head_seq = seq;
        snap_set(h, AMDV_KIND_FULL_AMBC, seq, frame + AMDV_HDR_BYTES, plen);
        puts("OK 0 0");
        fflush(stdout);
        return 1;
    }
    uint8_t digest[32];
    am_sha256(frame + AMDV_HDR_BYTES, plen, digest);
    accept_push_clients(h, listener);
    prune_all_clients(h);
    int64_t push_us = 0;
    int sent = broadcast_frame(h, frame, AMDV_HDR_BYTES + plen, digest, &push_us);
    hub_record(h, frame, plen, digest, img, ilen);
    free(img);
    printf("OK %d %lld\n", sent, (long long)push_us);
    fflush(stdout);
    return 1;
}

static void hub_free(PushHub *h) {
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) evict_client(&h->clients[i]);
    for (int i = 0; i < PUSH_MAX_PENDING; ++i) drop_pending(&h->pending[i]);
    ring_clear(h, 0);
    rec_free(&h->snap);
    volatile uint8_t *k = h->key;
    for (size_t i = 0; i < sizeof(h->key); ++i) k[i] = 0;
    free(h);
}

/* Session key from --key (provisioned) or --key-out (fresh, written 0600), plus a random
 * session id that tells a reconnecting client whether its resume point is from this hub. */
static PushHub *hub_create(const char *key_in, const char *key_out) {
    PushHub *h = calloc(1, sizeof(*h));
    if (!h) return NULL;
    for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) h->clients[i].fd = -1;
    for (int i = 0; i < PUSH_MAX_PENDING; ++i) h->pending[i].fd = -1;
    am_sha256(NULL, 0, h->empty_digest);
    if (key_in && !load_key_file(key_in, h->key)) {
        fprintf(stderr, "mobile dev: push-hub --key needs a %u-byte regular file of this user with mode 0600\n",
                (unsigned)AMDV_KEY_BYTES);
    } else if (!key_in && (!entropy(h->key, sizeof(h->key)) || !write_key_file(key_out, h->key))) {
        perror("mobile dev: push-hub --key-out");
    } else if (entropy(h->sid, sizeof(h->sid))) {
        return h;
    }
    hub_free(h);
    return NULL;
}

/* Persistent AMDV v2 multi-client TCP push hub with optional inotify/kqueue file watch. */
static int push_hub(unsigned port, const char *watch_path, const char *key_in, const char *key_out) {
    int listener = loopback(port, true);
    if (listener < 0) { perror("mobile dev: push-hub bind loopback"); return 1; }
    struct sockaddr_in addr;
    socklen_t size = sizeof(addr);
    uint8_t *frame = malloc(AMDV_HDR_BYTES + AMDV_MAX_PAYLOAD);
    PushHub *h = NULL;
    if (!set_nonblock(listener) || !frame || getsockname(listener, (struct sockaddr *)&addr, &size) != 0 ||
        !(h = hub_create(key_in, key_out))) {
        free(frame);
        close(listener);
        return 1;
    }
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
        struct pollfd fds[3 + PUSH_MAX_CLIENTS + PUSH_MAX_PENDING];
        int slot_map[PUSH_MAX_CLIENTS + PUSH_MAX_PENDING];
        fds[0].fd = STDIN_FILENO; fds[0].events = POLLIN; fds[0].revents = 0;
        fds[1].fd = listener;     fds[1].events = POLLIN; fds[1].revents = 0;
        fds[2].fd = (watch_path ? fw.fd : -1); fds[2].events = POLLIN; fds[2].revents = 0;
        nfds_t nfds = 3;
        for (int i = 0; i < PUSH_MAX_CLIENTS; ++i) {
            if (h->clients[i].fd < 0) continue;
            fds[nfds].fd = h->clients[i].fd;
            fds[nfds].events = POLLIN | POLLRDHUP | POLLHUP | POLLERR;
            fds[nfds].revents = 0;
            slot_map[nfds - 3] = i;
            nfds++;
        }
        nfds_t first_pending = nfds;
        for (int i = 0; i < PUSH_MAX_PENDING; ++i) {
            if (h->pending[i].fd < 0) continue;
            fds[nfds].fd = h->pending[i].fd;
            fds[nfds].events = POLLIN | POLLRDHUP | POLLHUP | POLLERR;
            fds[nfds].revents = 0;
            slot_map[nfds - 3] = i;
            nfds++;
        }
        int timeout_ms = expire_pending(h);
        if (watch_path && fw.fd < 0 && (timeout_ms < 0 || timeout_ms > 1)) timeout_ms = 1;
        int ready = poll(fds, nfds, timeout_ms);
        if (ready < 0) {
            if (errno == EINTR) continue;
            rc_exit = 1;
            break;
        }
        for (nfds_t k = 3; k < first_pending; ++k) {
            if (fds[k].revents) prune_idle_client(&h->clients[slot_map[k - 3]], fds[k].revents);
        }
        for (nfds_t k = first_pending; k < nfds; ++k) {
            PushPending *p = &h->pending[slot_map[k - 3]];
            if (fds[k].revents && p->fd == fds[k].fd) pending_input(h, p);
        }
        if (ready > 0 && (fds[1].revents & POLLIN)) accept_push_clients(h, listener);
        expire_pending(h);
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
            int st = hub_command(h, listener, frame);
            if (st <= 0) {
                rc_exit = st < 0;
                break;
            }
        }
    }
    if (watch_path) fw_destroy(&fw);
    hub_free(h);
    close(listener);
    free(frame);
    return rc_exit;
}

/* `push-hub PORT [--watch PATH] (--key PATH | --key-out PATH)`; each option at most once. */
static int push_hub_main(unsigned port, int argc, char **argv) {
    const char *watch = NULL, *key_in = NULL, *key_out = NULL;
    for (int i = 3; i < argc; i += 2) {
        const char **opt = strcmp(argv[i], "--watch") == 0 ? &watch
                         : strcmp(argv[i], "--key") == 0 ? &key_in
                         : strcmp(argv[i], "--key-out") == 0 ? &key_out : NULL;
        if (!opt || *opt || i + 1 >= argc) return 2;
        *opt = argv[i + 1];
    }
    if (!key_in == !key_out) {
        fprintf(stderr, "mobile dev: push-hub needs exactly one of --key PATH or --key-out PATH\n");
        return 2;
    }
    return push_hub(port, watch, key_in, key_out);
}

/* Loopback-only HTTP DevTools server: `devtools-http PORT HTML_FILE JSON_FILE`.
 * Serves GET /, GET /api/snapshot (re-read atomically), POST /api/scrub?turn=N (0..63),
 * and exits cleanly on stdin 'Q' or EOF. */
static uint8_t *read_small_file(const char *path, size_t max_bytes, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long sz = ftell(f);
    if (sz < 0 || (size_t)sz > max_bytes || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return NULL; }
    uint8_t *buf = (uint8_t *)malloc((size_t)sz + 1U);
    if (!buf) { fclose(f); return NULL; }
    size_t got = sz > 0 ? fread(buf, 1, (size_t)sz, f) : 0U;
    fclose(f);
    if (got != (size_t)sz) { free(buf); return NULL; }
    buf[got] = 0;
    *out_len = got;
    return buf;
}

static void http_send_all(int fd, const char *status, const char *ctype,
                          const uint8_t *body, size_t body_len) {
    char hdr[512];
    int n = snprintf(hdr, sizeof(hdr),
                     "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %zu\r\n"
                     "Cache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\n"
                     "Referrer-Policy: no-referrer\r\nConnection: close\r\n\r\n",
                     status, ctype, body_len);
    if (n <= 0 || (size_t)n >= sizeof(hdr)) return;
    size_t off = 0;
    while (off < (size_t)n) {
        ssize_t w = send(fd, hdr + off, (size_t)n - off, 0);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) return;
        off += (size_t)w;
    }
    off = 0;
    while (off < body_len) {
        ssize_t w = send(fd, body + off, body_len - off, 0);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) return;
        off += (size_t)w;
    }
}

static bool ascii_ieq_n(const char *a, const char *b, size_t n) {
    for (size_t i = 0; i < n; ++i) {
        unsigned char ca = (unsigned char)a[i], cb = (unsigned char)b[i];
        if (ca >= 'A' && ca <= 'Z') ca = (unsigned char)(ca + ('a' - 'A'));
        if (cb >= 'A' && cb <= 'Z') cb = (unsigned char)(cb + ('a' - 'A'));
        if (ca != cb) return false;
    }
    return true;
}

static bool is_loopback_host_val(const char *s, size_t n) {
    if (n == 0) return false;
    size_t host_len = 0;
    if (n >= 9 && memcmp(s, "127.0.0.1", 9) == 0) host_len = 9;
    else if (n >= 9 && ascii_ieq_n(s, "localhost", 9)) host_len = 9;
    else if (n >= 5 && memcmp(s, "[::1]", 5) == 0) host_len = 5;
    else return false;
    if (host_len == n) return true;
    if (s[host_len] != ':' || host_len + 1 >= n || n - (host_len + 1) > 5) return false;
    for (size_t i = host_len + 1; i < n; ++i) {
        if (s[i] < '0' || s[i] > '9') return false;
    }
    return true;
}

/* Fail-closed Host (anti-DNS-rebinding) + Origin/Sec-Fetch-Site (anti-CSRF) check. */
static bool validate_devtools_headers(const char *req, size_t hdr_len, bool is_post) {
    bool saw_host = false;
    const char *p = strstr(req, "\r\n");
    if (!p) return false;
    const char *end = req + hdr_len;
    p += 2;
    while (p < end) {
        const char *eol = strstr(p, "\r\n");
        if (!eol || eol == p || eol > end) break;
        const char *colon = (const char *)memchr(p, ':', (size_t)(eol - p));
        if (!colon) return false;
        size_t klen = (size_t)(colon - p);
        const char *v = colon + 1;
        while (v < eol && (*v == ' ' || *v == '\t')) v++;
        const char *ve = eol;
        while (ve > v && (ve[-1] == ' ' || ve[-1] == '\t')) ve--;
        size_t vlen = (size_t)(ve - v);
        if (klen == 4 && ascii_ieq_n(p, "host", 4)) {
            if (saw_host || !is_loopback_host_val(v, vlen)) return false;
            saw_host = true;
        } else if (is_post && klen == 6 && ascii_ieq_n(p, "origin", 6)) {
            if (vlen <= 7 || !ascii_ieq_n(v, "http://", 7) ||
                !is_loopback_host_val(v + 7, vlen - 7)) return false;
        } else if (is_post && klen == 14 && ascii_ieq_n(p, "sec-fetch-site", 14)) {
            if (!((vlen == 11 && ascii_ieq_n(v, "same-origin", 11)) ||
                  (vlen == 4 && ascii_ieq_n(v, "none", 4)))) return false;
        }
        p = eol + 2;
    }
    return saw_host;
}

static void handle_devtools_client(int cfd, const char *html_path, const char *json_path) {
    struct timeval tv;
    tv.tv_sec = 2;
    tv.tv_usec = 0;
    (void)setsockopt(cfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    (void)setsockopt(cfd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    char req[4096];
    size_t got = 0;
    const char *hdr_end = NULL;
    while (got < sizeof(req) - 1U) {
        ssize_t r = recv(cfd, req + got, sizeof(req) - 1U - got, 0);
        if (r < 0 && errno == EINTR) continue;
        if (r <= 0) break;
        got += (size_t)r;
        req[got] = '\0';
        hdr_end = strstr(req, "\r\n\r\n");
        if (hdr_end != NULL) break;
    }
    if (!hdr_end) {
        const char *e = "bad request\n";
        http_send_all(cfd, "400 Bad Request", "text/plain", (const uint8_t *)e, strlen(e));
        return;
    }
    bool is_post = (strncmp(req, "POST ", 5) == 0);
    if (!validate_devtools_headers(req, (size_t)(hdr_end - req) + 2U, is_post)) {
        const char *e = "forbidden\n";
        http_send_all(cfd, "403 Forbidden", "text/plain", (const uint8_t *)e, strlen(e));
        return;
    }
    if (strncmp(req, "GET / ", 6) == 0 || strncmp(req, "GET /index.html ", 16) == 0) {
        size_t len = 0;
        uint8_t *b = read_small_file(html_path, 4U * 1024U * 1024U, &len);
        if (!b) {
            const char *e = "not found\n";
            http_send_all(cfd, "404 Not Found", "text/plain", (const uint8_t *)e, strlen(e));
        } else {
            http_send_all(cfd, "200 OK", "text/html; charset=utf-8", b, len);
            free(b);
        }
    } else if (strncmp(req, "GET /api/snapshot ", 18) == 0) {
        size_t len = 0;
        uint8_t *b = read_small_file(json_path, 4U * 1024U * 1024U, &len);
        if (!b) {
            const char *e = "{}\n";
            http_send_all(cfd, "200 OK", "application/json", (const uint8_t *)e, strlen(e));
        } else {
            http_send_all(cfd, "200 OK", "application/json", b, len);
            free(b);
        }
    } else if (strncmp(req, "POST /api/scrub?turn=", 21) == 0) {
        const char *p = req + 21;
        char *ep = NULL;
        errno = 0;
        bool has_digit = (*p >= '0' && *p <= '9');
        unsigned long turn = has_digit ? strtoul(p, &ep, 10) : 64UL;
        if (!has_digit || errno == ERANGE || ep == p ||
            (*ep != ' ' && *ep != '&' && *ep != '\r' && *ep != '\n') || turn >= 64UL) {
            const char *e = "{\"error\":\"invalid turn\"}\n";
            http_send_all(cfd, "400 Bad Request", "application/json", (const uint8_t *)e, strlen(e));
        } else {
            printf("SCRUB %lu\n", turn);
            fflush(stdout);
            char ok[64];
            int k = snprintf(ok, sizeof(ok), "{\"scrubbed\":%lu}\n", turn);
            if (k > 0) http_send_all(cfd, "200 OK", "application/json", (const uint8_t *)ok, (size_t)k);
        }
    } else {
        const char *e = "not found\n";
        http_send_all(cfd, "404 Not Found", "text/plain", (const uint8_t *)e, strlen(e));
    }
}

static int devtools_http(unsigned port, const char *html_path, const char *json_path) {
    int listener = loopback(port, true);
    if (listener < 0) { perror("mobile dev: devtools-http bind loopback"); return 1; }
    struct sockaddr_in addr;
    socklen_t size = sizeof(addr);
    if (getsockname(listener, (struct sockaddr *)&addr, &size) != 0) {
        close(listener);
        return 1;
    }
    printf("LISTEN %u\n", (unsigned)ntohs(addr.sin_port));
    fflush(stdout);
    for (;;) {
        struct pollfd fds[2];
        fds[0].fd = STDIN_FILENO; fds[0].events = POLLIN; fds[0].revents = 0;
        fds[1].fd = listener;     fds[1].events = POLLIN; fds[1].revents = 0;
        int ready = poll(fds, 2, -1);
        if (ready < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (fds[0].revents & (POLLIN | POLLHUP | POLLERR)) {
            char c = 0;
            ssize_t r = read(STDIN_FILENO, &c, 1);
            if (r <= 0 || c == 'Q') break;
        }
        if (fds[1].revents & POLLIN) {
            int cfd = accept(listener, NULL, NULL);
            if (cfd >= 0) {
                handle_devtools_client(cfd, html_path, json_path);
                close(cfd);
            }
        }
    }
    close(listener);
    return 0;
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
    if (argc == 5 && strcmp(argv[1], "devtools-http") == 0) return devtools_http((unsigned)port, argv[3], argv[4]);
    if (strcmp(argv[1], "push-hub") == 0) return push_hub_main((unsigned)port, argc, argv);
    return 2;
}
