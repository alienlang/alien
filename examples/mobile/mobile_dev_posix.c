/* Linux development adapter: local TCP and nanosecond stat for mobile_cli.aln.
 * The CLI owns compilation, HMAC framing, sequencing and retry policy. */
#define _GNU_SOURCE
#include "AMUIKitMockRuntime.h"
#include "am_runtime.h"

#include <arpa/inet.h>
#include <errno.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#ifdef ALIEN_MOBILE_RELEASE
#error mobile_dev_posix.c must not be linked into release artifacts
#endif

enum { REPLY_BYTES = 4 + 32 }; /* status:i32 followed by host MAC */

static int64_t now_ns(clockid_t clock) {
    struct timespec ts;
    if (clock_gettime(clock, &ts) != 0) return -1;
    return (int64_t)ts.tv_sec * INT64_C(1000000000) + ts.tv_nsec;
}

static bool entropy(uint8_t *p, size_t n) {
    while (n) {
        ssize_t got = getrandom(p, n, 0);
        if (got < 0 && errno == EINTR) continue;
        if (got <= 0) return false;
        p += got;
        n -= (size_t)got;
    }
    return true;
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
           a->st_mtim.tv_sec != b->st_mtim.tv_sec || a->st_mtim.tv_nsec != b->st_mtim.tv_nsec ||
           a->st_ctim.tv_sec != b->st_ctim.tv_sec || a->st_ctim.tv_nsec != b->st_ctim.tv_nsec;
}

/* Use kernel metadata (including inode for editor rename saves), not a fork per tick. */
static bool watch(const char *path, struct stat *last, bool *present, int managed_peer, bool retry) {
    int64_t end = retry ? now_ns(CLOCK_MONOTONIC) + INT64_C(250000000) : 0;
    for (;;) {
        struct stat cur;
        if (!snapshot(path, &cur)) {
            *present = false;
        } else if (!*present || changed(&cur, last)) {
            *last = cur;
            *present = true;
            struct timespec wall;
            int64_t lag = -1;
            if (clock_gettime(CLOCK_REALTIME, &wall) == 0 &&
                (cur.st_mtim.tv_sec == wall.tv_sec || cur.st_mtim.tv_sec == wall.tv_sec - 1)) {
                lag = (int64_t)(wall.tv_sec - cur.st_mtim.tv_sec) * INT64_C(1000000000) +
                      wall.tv_nsec - cur.st_mtim.tv_nsec;
            }
            /* A preserved or future mtime is not a usable edit timestamp. */
            printf("%lld\n", (long long)(lag >= 0 && lag < INT64_C(1000000000) ? lag / 1000 : -1));
            return true;
        }
        if (retry && now_ns(CLOCK_MONOTONIC) >= end) { puts("retry"); return true; }
        struct pollfd fds[] = {{STDIN_FILENO, POLLIN, 0}, {managed_peer, POLLRDHUP, 0}};
        int rc = poll(fds, 2, 1);
        if (rc < 0 && errno != EINTR) return false;
        if (rc > 0 && fds[0].revents) return false;
        if (rc > 0 && fds[1].revents) { puts("disconnected"); return false; }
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
            bind(fd, (struct sockaddr *)&addr, sizeof(addr)) == 0 && listen(fd, 4) == 0) return fd;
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
            if (!watch(source, &last, &present, managed ? peer : -1, command == 'p')) break;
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

int main(int argc, char **argv) {
    if (argc < 4) return 2;
    char *end;
    unsigned long port = strtoul(argv[2], &end, 10);
    if (end == argv[2] || *end || port > 65535) return 2;
    setvbuf(stdin, NULL, _IONBF, 0);
    setvbuf(stdout, NULL, _IOLBF, 0);
    signal(SIGPIPE, SIG_IGN);
    if (argc == 4 && strcmp(argv[1], "bridge") == 0) return bridge((unsigned)port, argv[3]);
    if (argc == 5 && port && strcmp(argv[1], "host") == 0) return headless((unsigned)port, argv[3], argv[4]);
    return 2;
}
