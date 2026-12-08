/* AMDV v2 push-hub and touch_dev_daemon regression harness, run by tests/touch/test_touch_cli.aln.
 *
 *   test_touch_dev_push hub TOOL DIR             watch wake, authenticated broadcast, eviction,
 *                                                handshake refusals, catch-up, command parsing
 *                                                and exit guards
 *   test_touch_dev_push daemon DAEMON TOOL APP DIR   daemon + hub end to end: initial image,
 *                                                deltas, reconnect replay, snapshot parity
 *
 * Every client here speaks the protocol independently of the hub's code: it verifies each
 * frame tag itself, so a hub that skipped or broke authentication fails these checks. */
#define _GNU_SOURCE
#include "am_mem.h"
#include "am_runtime.h"

#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

enum { HDR = 17, TAG = 32, HELLO_LEN = 44, AUTH_LEN = 72, MAXP = 1 << 20 };
enum { K_FULL = 1, K_DELTA = 2, K_DIAG = 3, K_REPLAY = 4, K_PING = 5, K_HELLO = 6, K_AUTH = 7 };

typedef struct { int fd; uint64_t ctr; uint8_t kc[32]; uint8_t sid[8]; } Cli;
typedef struct { uint8_t kind; uint64_t seq; uint32_t len; uint8_t *p; } Fr;
typedef struct { pid_t pid; int in, out; } Proc;

static int fails;
static const uint8_t ZSID[8];

static void pass(const char *what) { printf("PASS %s\n", what); }
static int fail(const char *what) { fprintf(stderr, "FAIL %s\n", what); fails++; return 0; }
#define CHECK(c, what) ((c) ? (pass(what), 1) : fail(what))

static int64_t ns_now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000000000LL + t.tv_nsec;
}
static void sleep_ms(int ms) { struct timespec t = {ms / 1000, (long)(ms % 1000) * 1000000L}; nanosleep(&t, NULL); }
static void rnd(uint8_t *p, size_t n) { while (n) { ssize_t g = getrandom(p, n, 0); if (g > 0) { p += g; n -= (size_t)g; } } }
static uint32_t u32le(const uint8_t *p) { return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static uint64_t u64le(const uint8_t *p) { return (uint64_t)u32le(p) | ((uint64_t)u32le(p + 4) << 32); }
static void w32(uint8_t *p, uint32_t v) { for (int i = 0; i < 4; ++i) p[i] = (uint8_t)(v >> (8 * i)); }
static void w64(uint8_t *p, uint64_t v) { w32(p, (uint32_t)v); w32(p + 4, (uint32_t)(v >> 32)); }
static void hdr(uint8_t *h, uint8_t kind, uint64_t seq, uint32_t len) { w32(h, 0x56444D41u); h[4] = kind; w64(h + 5, seq); w32(h + 13, len); }

static int wr_all(int fd, const void *p, size_t n) {
    const uint8_t *b = p;
    while (n) { ssize_t g = write(fd, b, n); if (g < 0 && errno == EINTR) continue; if (g <= 0) return 0; b += g; n -= (size_t)g; }
    return 1;
}
/* 1 = all bytes, 0 = timeout, -1 = EOF or error before all bytes. */
static int rd_all(int fd, void *p, size_t n, int ms) {
    uint8_t *b = p;
    int64_t e = ns_now() + (int64_t)ms * 1000000LL;
    while (n) {
        int64_t l = e - ns_now();
        if (l <= 0) return 0;
        struct pollfd pf = {fd, POLLIN, 0};
        int r = poll(&pf, 1, (int)((l + 999999) / 1000000));
        if (r < 0 && errno == EINTR) continue;
        if (r == 0) return 0;
        if (r < 0) return -1;
        ssize_t g = read(fd, b, n);
        if (g < 0 && errno == EINTR) continue;
        if (g <= 0) return -1;
        b += g;
        n -= (size_t)g;
    }
    return 1;
}
static int rd_line(int fd, char *buf, size_t cap, int ms) {
    size_t i = 0;
    while (i + 1 < cap) { char c; if (rd_all(fd, &c, 1, ms) != 1) return 0; if (c == '\n') { buf[i] = 0; return 1; } buf[i++] = c; }
    return 0;
}
static int dial(unsigned port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0), on = 1;
    if (fd < 0) return -1;
    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, sizeof(on));
    struct sockaddr_in a = {0};
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    a.sin_port = htons((uint16_t)port);
    if (connect(fd, (struct sockaddr *)&a, sizeof(a)) != 0) { close(fd); return -1; }
    return fd;
}
static Proc spawn(char *const argv[]) {
    int pin[2], pout[2];
    Proc p = {-1, -1, -1};
    if (pipe(pin) != 0 || pipe(pout) != 0) return p;
    p.pid = fork();
    if (p.pid == 0) {
        dup2(pin[0], 0); dup2(pout[1], 1);
        close(pin[0]); close(pin[1]); close(pout[0]); close(pout[1]);
        execv(argv[0], argv);
        _exit(99);
    }
    close(pin[0]); close(pout[1]);
    p.in = pin[1];
    p.out = pout[0];
    return p;
}
static int wait_exit(pid_t pid, int ms) {
    int64_t e = ns_now() + (int64_t)ms * 1000000LL;
    for (;;) {
        int st = 0;
        pid_t r = waitpid(pid, &st, WNOHANG);
        if (r == pid) return WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
        if (ns_now() > e) { kill(pid, SIGKILL); waitpid(pid, &st, 0); return -1; }
        sleep_ms(2);
    }
}
static int write_file(const char *path, const char *s) {
    FILE *f = fopen(path, "wb");
    if (!f) return 0;
    size_t n = strlen(s);
    int ok = fwrite(s, 1, n, f) == n;
    return fclose(f) == 0 && ok;
}
static int read_key(const char *path, uint8_t key[32]) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) return 0;
    int ok = rd_all(fd, key, 32, 100) == 1;
    uint8_t extra;
    if (read(fd, &extra, 1) != 0) ok = 0;
    close(fd);
    return ok;
}

/* AUTH proof and connection key, written from the protocol description. */
static void auth_mac(const uint8_t *key, const uint8_t *nh, const uint8_t *nc, const uint8_t *sid, uint64_t r, uint8_t out[32]) {
    uint8_t m[90];
    memcpy(m, "AMDV2 auth", 10); memcpy(m + 10, nh, 32); memcpy(m + 42, nc, 32); memcpy(m + 74, sid, 8); w64(m + 82, r);
    am_hmac_sha256(key, 32, m, sizeof(m), out);
}
static void conn_key(const uint8_t *key, const uint8_t *nh, const uint8_t *nc, uint8_t out[32]) {
    uint8_t m[74];
    memcpy(m, "AMDV2 conn", 10); memcpy(m + 10, nh, 32); memcpy(m + 42, nc, 32);
    am_hmac_sha256(key, 32, m, sizeof(m), out);
}

/* Handshake. `mac_r` != `r` forges a proof for another resume point; a NULL key sends a
 * proof under a random key. Returns the fd (HELLO already consumed) or -1. */
static int auth_as(unsigned port, const uint8_t *key, const uint8_t *prev_sid_in, uint64_t r, uint64_t mac_r, Cli *c) {
    uint8_t prev_sid[8];
    memcpy(prev_sid, prev_sid_in, 8);
    memset(c, 0, sizeof(*c));
    c->fd = dial(port);
    uint8_t h[HDR + HELLO_LEN], a[HDR + AUTH_LEN], nc[32], k[32];
    if (c->fd < 0 || rd_all(c->fd, h, sizeof(h), 1000) != 1 || u32le(h) != 0x56444D41u || h[4] != K_HELLO ||
        u32le(h + 13) != HELLO_LEN || u32le(h + HDR) != 2) {
        if (c->fd >= 0) close(c->fd);
        return c->fd = -1;
    }
    memcpy(c->sid, h + HDR + 4, 8);
    const uint8_t *nh = h + HDR + 12;
    rnd(nc, 32);
    if (key) memcpy(k, key, 32); else rnd(k, 32);
    hdr(a, K_AUTH, r, AUTH_LEN);
    memcpy(a + HDR, nc, 32);
    memcpy(a + HDR + 32, prev_sid, 8);
    auth_mac(k, nh, nc, prev_sid, mac_r, a + HDR + 40);
    conn_key(k, nh, nc, c->kc);
    if (!wr_all(c->fd, a, sizeof(a))) { close(c->fd); return c->fd = -1; }
    return c->fd;
}
static int auth(unsigned port, const uint8_t *key, const uint8_t *prev_sid, uint64_t r, Cli *c) {
    return auth_as(port, key, prev_sid, r, r, c);
}
static void cli_close(Cli *c) { if (c->fd >= 0) close(c->fd); c->fd = -1; }

/* Read one tagged frame: 1 = verified, 0 = timeout, -1 = EOF, -2 = bad tag or header. */
static int next(Cli *c, Fr *f, int ms) {
    uint8_t h[HDR], tag[TAG], want[TAG], d[32], m[8 + HDR + 32];
    int r = rd_all(c->fd, h, HDR, ms);
    if (r != 1) return r;
    f->kind = h[4]; f->seq = u64le(h + 5); f->len = u32le(h + 13);
    if (u32le(h) != 0x56444D41u || f->len > MAXP) return -2;
    free(f->p);
    f->p = malloc(f->len ? f->len : 1);
    if (!f->p || (f->len && rd_all(c->fd, f->p, f->len, ms) != 1) || rd_all(c->fd, tag, TAG, ms) != 1) return -1;
    am_sha256(f->p, f->len, d);
    w64(m, c->ctr++); memcpy(m + 8, h, HDR); memcpy(m + 8 + HDR, d, 32);
    am_hmac_sha256(c->kc, 32, m, sizeof(m), want);
    return memcmp(tag, want, TAG) == 0 ? 1 : -2;
}
static int expect(Cli *c, uint8_t kind, uint64_t seq, const uint8_t *p, uint32_t n) {
    Fr f = {0};
    int ok = next(c, &f, 1500) == 1 && f.kind == kind && f.seq == seq && f.len == n && (!p || memcmp(f.p, p, n) == 0);
    if (!ok) fprintf(stderr, "  wanted kind=%u seq=%llu len=%u, got kind=%u seq=%llu len=%u\n",
                     kind, (unsigned long long)seq, n, f.kind, (unsigned long long)f.seq, f.len);
    free(f.p);
    return ok;
}
static int expect_sync(Cli *c, uint64_t head) { return expect(c, K_PING, head, NULL, 0); }
/* The hub closed the socket without sending another byte. */
static int closed_quiet(int fd, int ms) { uint8_t b; return rd_all(fd, &b, 1, ms) == -1; }
/* The hub closed the socket, possibly after frames this client never read. */
static int drains_to_eof(int fd, int ms) {
    uint8_t b[4096];
    int64_t e = ns_now() + (int64_t)ms * 1000000LL;
    while (ns_now() < e) {
        struct pollfd pf = {fd, POLLIN, 0};
        if (poll(&pf, 1, 10) <= 0) continue;
        ssize_t g = read(fd, b, sizeof(b));
        if (g <= 0) return g == 0 || errno != EINTR;
    }
    return 0;
}

static int hub_cmd(Proc *h, const char *line, const uint8_t *p, uint32_t n, const uint8_t *img, uint32_t ni, int *sent) {
    char buf[128];
    if (!wr_all(h->in, line, strlen(line)) || (n && !wr_all(h->in, p, n)) || (ni && !wr_all(h->in, img, ni))) return 0;
    for (;;) {
        if (!rd_line(h->out, buf, sizeof(buf), 2000)) return 0;
        if (strncmp(buf, "W ", 2) == 0) continue;
        long long us = 0;
        return sscanf(buf, "OK %d %lld", sent, &us) == 2;
    }
}
static int push(Proc *h, uint8_t kind, uint64_t seq, const uint8_t *p, uint32_t n, const uint8_t *img, uint32_t ni) {
    char line[96];
    int sent = -1;
    if (ni) snprintf(line, sizeof(line), "P %u %llu %u %u\n", kind, (unsigned long long)seq, n, ni);
    else snprintf(line, sizeof(line), "P %u %llu %u\n", kind, (unsigned long long)seq, n);
    return hub_cmd(h, line, p, n, img, ni, &sent) ? sent : -1;
}
static void fill(uint8_t *p, uint32_t n, unsigned salt) { for (uint32_t i = 0; i < n; ++i) p[i] = (uint8_t)(i * 7 + salt); }

/* Watch wake latency on direct and atomic saves, ignoring sibling files. */
static void watch_checks(Proc *h, const char *dir) {
    char tgt[512], tmp[512], oth[512], line[128];
    snprintf(tgt, sizeof(tgt), "%s/target.aln", dir);
    snprintf(tmp, sizeof(tmp), "%s/tmp.aln", dir);
    snprintf(oth, sizeof(oth), "%s/other.aln", dir);
    write_file(oth, "ignore\n");
    struct pollfd sp = {h->out, POLLIN, 0};
    CHECK(poll(&sp, 1, 15) == 0, "watch ignores a sibling file");
    int64_t t0 = ns_now();
    int ok = write_file(tgt, "v1_direct\n") && rd_line(h->out, line, sizeof(line), 1000) && !strncmp(line, "W ", 2);
    int64_t wd = (ns_now() - t0) / 1000;
    ok = ok && write_file(tmp, "v2_atomic\n");
    t0 = ns_now();
    ok = ok && rename(tmp, tgt) == 0 && rd_line(h->out, line, sizeof(line), 1000) && !strncmp(line, "W ", 2);
    int64_t wa = (ns_now() - t0) / 1000;
    if (!CHECK(ok && wd < 5000 && wa < 5000, "inotify direct/atomic watch (<5ms)"))
        fprintf(stderr, "  wake direct=%lld atomic=%lld us\n", (long long)wd, (long long)wa);
    else printf("  wake_direct_us=%lld wake_atomic_us=%lld\n", (long long)wd, (long long)wa);
}

/* Two authenticated clients receive every kind, tagged; a closed client is evicted. */
static void broadcast_checks(Proc *h, unsigned port, const uint8_t *key, Cli *c1, Cli *c2, const uint8_t *img0) {
    static uint8_t p1[512], p2[128], p4[64];
    fill(p1, 512, 3); fill(p2, 128, 5); fill(p4, 64, 1);
    int ok = auth(port, key, ZSID, 0, c1) >= 0 && auth(port, key, ZSID, 0, c2) >= 0 &&
             expect(c1, K_FULL, 0, img0, 64) && expect_sync(c1, 0) && expect(c2, K_FULL, 0, img0, 64) && expect_sync(c2, 0);
    CHECK(ok, "fresh clients get the initial image, then SYNC");
    int64_t t0 = ns_now(), maxe = 0;
    ok = push(h, K_FULL, 101, p1, 512, NULL, 0) == 2 && expect(c1, K_FULL, 101, p1, 512) && expect(c2, K_FULL, 101, p1, 512);
    maxe = (ns_now() - t0) / 1000;
    uint8_t raw[HDR + 128];
    hdr(raw, K_DELTA, 102, 128);
    memcpy(raw + HDR, p2, 128);
    raw[0] = 'A';
    int sent = -1;
    t0 = ns_now();
    ok = ok && wr_all(h->in, raw, sizeof(raw));
    char line[96];
    ok = ok && rd_line(h->out, line, sizeof(line), 1000) && sscanf(line, "OK %d", &sent) == 1 && sent == 2 &&
         expect(c1, K_DELTA, 102, p2, 128) && expect(c2, K_DELTA, 102, p2, 128);
    if ((ns_now() - t0) / 1000 > maxe) maxe = (ns_now() - t0) / 1000;
    const char *diag = "app.aln:12:4: undefined symbol";
    ok = ok && push(h, K_DIAG, 103, (const uint8_t *)diag, (uint32_t)strlen(diag), NULL, 0) == 2 &&
         expect(c1, K_DIAG, 103, (const uint8_t *)diag, (uint32_t)strlen(diag)) &&
         expect(c2, K_DIAG, 103, (const uint8_t *)diag, (uint32_t)strlen(diag));
    if (!CHECK(ok && maxe < 15000, "AMDV v2 2-client broadcast of FULL, raw DELTA and DIAG with verified tags"))
        fprintf(stderr, "  max_e2e_us=%lld\n", (long long)maxe);
    cli_close(c1);
    sleep_ms(25);
    ok = push(h, K_FULL, 104, p4, 64, NULL, 0) == 1 && expect(c2, K_FULL, 104, p4, 64) &&
         push(h, K_PING, 105, NULL, 0, NULL, 0) == 1 && expect(c2, K_PING, 105, NULL, 0);
    CHECK(ok, "closed client evicted; PING delivered");
}

/* Peers without the key never get a frame or a broadcast slot. */
static void refusal_checks(Proc *h, unsigned port, const uint8_t *key, Cli *c2) {
    Cli bad;
    int ok = auth(port, NULL, ZSID, 0, &bad) >= 0 && closed_quiet(bad.fd, 1000);
    cli_close(&bad);
    CHECK(ok, "AUTH under a wrong key is closed with no frame");
    ok = auth_as(port, key, ZSID, 6, 5, &bad) >= 0 && closed_quiet(bad.fd, 1000);
    cli_close(&bad);
    CHECK(ok, "AUTH whose proof covers another resume point is closed");
    int spam = dial(port);
    uint8_t junk[20480], hello[HDR + HELLO_LEN];
    memset(junk, 'X', sizeof(junk));
    ok = spam >= 0 && rd_all(spam, hello, sizeof(hello), 1000) == 1 && send(spam, junk, sizeof(junk), MSG_NOSIGNAL) > 0;
    const char *get = "GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n";
    int web = dial(port);
    ok = ok && web >= 0 && rd_all(web, hello, sizeof(hello), 1000) == 1 && wr_all(web, get, strlen(get));
    ok = ok && push(h, K_PING, 106, NULL, 0, NULL, 0) == 1 && expect(c2, K_PING, 106, NULL, 0) &&
         closed_quiet(spam, 1000) && closed_quiet(web, 1000);
    close(spam);
    close(web);
    CHECK(ok, "garbage and HTTP peers are dropped without frames and never counted");
    int silent[20];
    for (int i = 0; i < 20; ++i) silent[i] = dial(port);
    sleep_ms(20);
    Cli late;
    ok = auth(port, key, c2->sid, 104, &late) >= 0 && expect_sync(&late, 104) && push(h, K_PING, 107, NULL, 0, NULL, 0) == 2 &&
         expect(c2, K_PING, 107, NULL, 0) && expect(&late, K_PING, 107, NULL, 0);
    CHECK(ok, "20 unauthenticated sockets do not keep a keyed client out");
    int64_t t0 = ns_now();
    int quiet = 1;
    for (int i = 0; i < 20; ++i) {
        if (silent[i] < 0) { quiet = 0; continue; }
        uint8_t b[HDR + HELLO_LEN + 1];
        int got = rd_all(silent[i], b, HDR + HELLO_LEN, 3000);
        quiet = quiet && got != 0 && closed_quiet(silent[i], 3000);
        close(silent[i]);
    }
    int64_t waited = (ns_now() - t0) / 1000000;
    CHECK(quiet && waited < 3500, "silent sockets are closed by the AUTH deadline");
    cli_close(&late);
}

/* Reconnect catch-up from the ring, snapshot fallback, and SYNC. */
static void catchup_checks(Proc *h, unsigned port, const uint8_t *key, Cli *c2) {
    uint8_t sid[8], d1[40], d2[41], i1[96], i2[97], p4[64], big[8];
    memcpy(sid, c2->sid, 8);
    fill(d1, 40, 9); fill(d2, 41, 11); fill(i1, 96, 13); fill(i2, 97, 17); fill(p4, 64, 1); fill(big, 8, 2);
    Cli c;
    const char *diag = "app.aln:12:4: undefined symbol";
    int ok = auth(port, key, sid, 102, &c) >= 0 && expect(&c, K_DIAG, 103, (const uint8_t *)diag, (uint32_t)strlen(diag)) &&
             expect(&c, K_FULL, 104, p4, 64) && expect_sync(&c, 104);
    cli_close(&c);
    CHECK(ok, "reconnect inside the ring replays exactly the missed frames");
    ok = push(h, K_DELTA, 108, d1, 40, i1, 96) == 1 && push(h, K_DELTA, 109, d2, 41, i2, 97) == 1 &&
         auth(port, key, sid, 104, &c) >= 0 && expect(&c, K_DELTA, 108, d1, 40) && expect(&c, K_DELTA, 109, d2, 41) &&
         expect_sync(&c, 109);
    cli_close(&c);
    CHECK(ok, "missed DELTA_AMDP epochs replay in order");
    ok = auth(port, key, ZSID, 0, &c) >= 0 && expect(&c, K_FULL, 109, i2, 97) && expect_sync(&c, 109);
    cli_close(&c);
    uint8_t other[8];
    rnd(other, 8);
    ok = ok && auth(port, key, other, 109, &c) >= 0 && expect(&c, K_FULL, 109, i2, 97) && expect_sync(&c, 109);
    cli_close(&c);
    ok = ok && auth(port, key, sid, 100000, &c) >= 0 && expect(&c, K_FULL, 109, i2, 97) && expect_sync(&c, 109);
    cli_close(&c);
    CHECK(ok, "fresh, foreign-session and future resume points get the post-delta image");
    ok = auth(port, key, sid, 109, &c) >= 0 && expect_sync(&c, 109) && closed_quiet(c.fd, 50) == 0;
    cli_close(&c);
    CHECK(ok, "an up-to-date client gets only SYNC");
    uint64_t seq = 110;
    ok = 1;
    for (int i = 0; i < 72 && ok; ++i, ++seq) {
        big[0] = (uint8_t)i;
        i2[0] = (uint8_t)i;
        ok = push(h, K_DELTA, seq, big, 8, i2, 97) >= 0;
    }
    ok = ok && auth(port, key, sid, 109, &c) >= 0 && expect(&c, K_FULL, seq - 1, i2, 97) && expect_sync(&c, seq - 1);
    cli_close(&c);
    CHECK(ok, "a client behind the 64-frame ring falls back to the newest image");
    ok = push(h, K_REPLAY, seq, i1, 96, NULL, 0) >= 0 && auth(port, key, ZSID, 0, &c) >= 0 &&
         expect(&c, K_REPLAY, seq, i1, 96) && expect_sync(&c, seq);
    cli_close(&c);
    char line[64];
    int sent = -1;
    snprintf(line, sizeof(line), "S %llu 64\n", (unsigned long long)(seq + 5));
    ok = ok && hub_cmd(h, line, p4, 64, NULL, 0, &sent) && sent == 0 && auth(port, key, sid, seq, &c) >= 0 &&
         expect(&c, K_FULL, seq + 5, p4, 64) && expect_sync(&c, seq + 5);
    cli_close(&c);
    CHECK(ok, "REPLAY_AMBC images keep their kind; an S image is a catch-up barrier");
}

static int hub_mode(const char *tool, const char *dir) {
    char tgt[512], keyp[512], key2[512];
    snprintf(tgt, sizeof(tgt), "%s/target.aln", dir);
    snprintf(keyp, sizeof(keyp), "%s/push.key", dir);
    snprintf(key2, sizeof(key2), "%s/provisioned.key", dir);
    write_file(tgt, "v0\n");
    char *argv[] = {(char *)tool, "push-hub", "0", "--watch", tgt, "--key-out", keyp, NULL};
    Proc h = spawn(argv);
    char line[128];
    unsigned port = 0;
    uint8_t key[32];
    struct stat st;
    if (h.pid < 0 || !rd_line(h.out, line, sizeof(line), 3000) || sscanf(line, "LISTEN %u", &port) != 1 || !port)
        return fail("push-hub startup");
    CHECK(read_key(keyp, key) && stat(keyp, &st) == 0 && (st.st_mode & 0777) == 0600, "--key-out writes a 32-byte 0600 key");
    watch_checks(&h, dir);
    uint8_t img0[64];
    fill(img0, 64, 21);
    int sent = -1;
    CHECK(hub_cmd(&h, "S 0 64\n", img0, 64, NULL, 0, &sent) && sent == 0, "S stores the initial image without a broadcast");
    Cli c1, c2;
    broadcast_checks(&h, port, key, &c1, &c2, img0);
    refusal_checks(&h, port, key, &c2);
    catchup_checks(&h, port, key, &c2);
    uint8_t p[4] = {1, 2, 3, 4};
    int bad = wr_all(h.in, "P 1 5 4\n", 8) && wr_all(h.in, p, 4);
    CHECK(bad && wait_exit(h.pid, 2000) == 1 && drains_to_eof(c2.fd, 1000), "a seq that does not advance stops the hub (rc 1) and closes clients");
    cli_close(&c2);
    close(h.in);
    close(h.out);
    /* A provisioned key must be private; stdin EOF is a clean stop. */
    int fd = open(key2, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    int wrote = fd >= 0 && wr_all(fd, key, 32);
    if (fd >= 0) close(fd);
    chmod(key2, 0644);
    char *argv2[] = {(char *)tool, "push-hub", "0", "--key", key2, NULL};
    Proc g = spawn(argv2);
    CHECK(wrote && g.pid > 0 && wait_exit(g.pid, 2000) == 1, "a group/other-readable --key file is refused");
    close(g.in); close(g.out);
    chmod(key2, 0600);
    g = spawn(argv2);
    Cli c;
    int ok = g.pid > 0 && rd_line(g.out, line, sizeof(line), 3000) && sscanf(line, "LISTEN %u", &port) == 1 &&
             auth(port, key, ZSID, 0, &c) >= 0 && expect_sync(&c, 0);
    close(g.in);
    ok = ok && wait_exit(g.pid, 2000) == 0 && closed_quiet(c.fd, 1000);
    CHECK(ok, "a 0600 --key file serves; stdin EOF stops the hub cleanly");
    cli_close(&c);
    close(g.out);
    /* A field after the image length, or a space after it, is malformed like any other bad command:
     * the hub stops (rc 1) without reading a payload or answering OK. */
    const char *malformed[] = {"P 1 4 2 2 999\nABCD", "P 1 4 2 2 \nABCD"};
    int refused = 1;
    for (size_t i = 0; i < sizeof(malformed) / sizeof(malformed[0]); ++i) {
        g = spawn(argv2);
        int sent = g.pid > 0 && rd_line(g.out, line, sizeof(line), 3000) && strncmp(line, "LISTEN ", 7) == 0 &&
                   wr_all(g.in, malformed[i], strlen(malformed[i]));
        int rc = g.pid > 0 ? wait_exit(g.pid, 2000) : -1;
        int quiet = !rd_line(g.out, line, sizeof(line), 100);
        refused = refused && sent && rc == 1 && quiet;
        close(g.in);
        close(g.out);
    }
    CHECK(refused, "a P command with a fifth field or a trailing space stops the hub (rc 1, no OK)");
    char *argv3[] = {(char *)tool, "push-hub", "0", NULL};
    g = spawn(argv3);
    CHECK(g.pid > 0 && wait_exit(g.pid, 2000) == 2, "push-hub without a key option refuses to start");
    close(g.in); close(g.out);
    return fails ? 1 : 0;
}

/* Wait for a daemon log line starting with `prefix`. */
static int daemon_line(Proc *d, const char *prefix, char *line, size_t cap) {
    for (int i = 0; i < 50; ++i) {
        if (!rd_line(d->out, line, cap, 8000)) return 0;
        if (!strncmp(line, prefix, strlen(prefix))) return 1;
    }
    return 0;
}
static char *slurp(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    char *s = malloc((size_t)n + 1);
    if (s && fread(s, 1, (size_t)n, f) != (size_t)n) { free(s); s = NULL; }
    if (s) s[n] = 0;
    fclose(f);
    return s;
}
/* Atomically replace the app with `from` swapped for `to`, as an editor save does. */
static int edit(const char *app, const char *from, const char *to) {
    char *s = slurp(app), tmp[600];
    char *at = s ? strstr(s, from) : NULL;
    if (!at) { free(s); return 0; }
    snprintf(tmp, sizeof(tmp), "%s.save", app);
    FILE *f = fopen(tmp, "wb");
    int ok = f && fwrite(s, 1, (size_t)(at - s), f) == (size_t)(at - s) && fputs(to, f) >= 0 && fputs(at + strlen(from), f) >= 0;
    if (f && fclose(f) != 0) ok = 0;
    free(s);
    return ok && rename(tmp, app) == 0;
}
static int next_code(Cli *c, Fr *f, uint8_t kind, uint64_t seq) {
    int r = next(c, f, 8000);
    if (r == 1 && f->kind == kind && f->seq == seq) return 1;
    fprintf(stderr, "  wanted kind=%u seq=%llu, got rc=%d kind=%u seq=%llu\n", kind, (unsigned long long)seq, r,
            f->kind, (unsigned long long)f->seq);
    return 0;
}
static uint8_t *apply(const uint8_t *base, size_t blen, const Fr *d, size_t *out_len) {
    size_t cap = blen + 2 * (size_t)d->len + 4096;
    uint8_t *out = malloc(cap);
    if (out && am_bc_apply_delta(base, blen, d->p, d->len, out, cap, out_len) == AM_OK) return out;
    free(out);
    return NULL;
}

static int daemon_mode(const char *daemon, const char *tool, const char *src, const char *dir) {
    char app[512], keyp[512], line[512];
    snprintf(app, sizeof(app), "%s/daemon_app.aln", dir);
    snprintf(keyp, sizeof(keyp), "%s/daemon.key", dir);
    char *s = slurp(src);
    if (!s || !write_file(app, s)) return fail("daemon fixture");
    free(s);
    char *argv[] = {(char *)daemon, app, "--port", "0", "--tool", (char *)tool, "--key-out", keyp, "--delta", NULL};
    Proc d = spawn(argv);
    unsigned port = 0;
    uint8_t key[32];
    if (d.pid < 0 || !daemon_line(&d, "[dev] ready LISTEN ", line, sizeof(line)) ||
        sscanf(line, "[dev] ready LISTEN %u", &port) != 1 || !read_key(keyp, key))
        return fail("daemon startup with --key-out");
    Cli c;
    Fr f0 = {0}, f1 = {0}, f2 = {0}, f3 = {0}, full = {0};
    int ok = auth(port, key, ZSID, 0, &c) >= 0 && next_code(&c, &f0, K_FULL, 0) && f0.len > 16 && expect_sync(&c, 0);
    CHECK(ok, "daemon: a fresh client gets the cold-compiled AMBC as epoch 0");
    ok = ok && edit(app, "\"Increment\"", "\"Pushed label\"") && daemon_line(&d, "[dev] seq=1 ", line, sizeof(line)) &&
         strstr(line, "kind=amdp") && next_code(&c, &f1, K_DELTA, 1);
    CHECK(ok, "daemon: a FAST edit is pushed as DELTA_AMDP seq 1");
    cli_close(&c);
    ok = ok && edit(app, "Pushed label", "Second label") && daemon_line(&d, "[dev] seq=2 ", line, sizeof(line)) &&
         edit(app, "Second label", "Third label") && daemon_line(&d, "[dev] seq=3 ", line, sizeof(line)) &&
         auth(port, key, c.sid, 1, &c) >= 0 && next_code(&c, &f2, K_DELTA, 2) && next_code(&c, &f3, K_DELTA, 3) &&
         expect_sync(&c, 3);
    CHECK(ok, "daemon: reconnect replays the two deltas missed while offline");
    cli_close(&c);
    size_t n1 = 0, n2 = 0, n3 = 0;
    uint8_t *i1 = ok ? apply(f0.p, f0.len, &f1, &n1) : NULL;
    uint8_t *i2 = i1 ? apply(i1, n1, &f2, &n2) : NULL;
    uint8_t *i3 = i2 ? apply(i2, n2, &f3, &n3) : NULL;
    ok = i3 && auth(port, key, ZSID, 0, &c) >= 0 && next_code(&c, &full, K_FULL, 3) && full.len == n3 &&
         memcmp(full.p, i3, n3) == 0 && expect_sync(&c, 3);
    CHECK(ok, "daemon: epoch 0 + replayed deltas == the image a fresh client gets");
    free(i1); free(i2); free(i3);
    ok = ok && edit(app, "Third label", "Third label\" (oops") && daemon_line(&d, "[dev] seq=4 ", line, sizeof(line)) &&
         strstr(line, "mode=err") && next(&c, &f1, 8000) == 1 && f1.kind == K_DIAG && f1.seq == 4;
    CHECK(ok, "daemon: a compile error is pushed as DIAG_ERR");
    kill(d.pid, SIGTERM);
    int rc = wait_exit(d.pid, 3000);
    CHECK(rc >= 0 && closed_quiet(c.fd, 3000), "daemon exit stops its hub and closes clients");
    cli_close(&c);
    close(d.in); close(d.out);
    free(f0.p); free(f1.p); free(f2.p); free(f3.p); free(full.p);
    return fails ? 1 : 0;
}

int main(int argc, char **argv) {
    signal(SIGPIPE, SIG_IGN);
    int rc = 2;
    if (argc == 4 && !strcmp(argv[1], "hub")) rc = hub_mode(argv[2], argv[3]);
    else if (argc == 6 && !strcmp(argv[1], "daemon")) rc = daemon_mode(argv[2], argv[3], argv[4], argv[5]);
    else fprintf(stderr, "usage: test_touch_dev_push hub TOOL DIR | daemon DAEMON TOOL APP DIR\n");
    if (rc == 0 && fails) rc = 1; /* an early `return fail(...)` reports 0 */
    if (rc == 0) printf("PASS_DEV_PUSH %s\n", argv[1]);
    return rc;
}
