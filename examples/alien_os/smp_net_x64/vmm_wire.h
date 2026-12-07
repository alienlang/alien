/* kvm_smp_net private header: the host end of the test wire. It builds Ethernet/ARP/IPv4/UDP frames with an
 * independent big-endian RFC 1071 checksum, sends them over the socketpair, and validates every reply
 * (addresses, lengths, TTL/DF, IPv4 header and UDP pseudo-header checksums, payload). Each phase runs when
 * the guest prints "net: ready" and ends with the RPC stop request. */
#ifndef VMM_WIRE_H
#define VMM_WIRE_H

#include <poll.h>
#include <stdio.h>
#include <time.h>

#include "smp_net.h"
#include "wire_frames.h"

typedef struct {
    int fd;
    int phases_total, phases_done, failures, checks;
    int bench_iters;
    const char *phase_names[4];
    uint64_t digest;
    pthread_mutex_t lock;
    pthread_cond_t cond;
    int ready_signals;
    volatile int quit;
    char last_err[200];
} Wire;

static uint64_t w_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
static void w_fail(Wire *w, const char *what) {
    ++w->failures;
    snprintf(w->last_err, sizeof w->last_err, "%s", what);
    fprintf(stderr, "WIRE FAIL: %s\n", what);
}
static int w_send(Wire *w, const uint8_t *f, size_t n) {
    ssize_t r;
    do r = send(w->fd, f, n, 0);
    while (r < 0 && errno == EINTR);
    if (r != (ssize_t)n) return w_fail(w, "send on the wire socket"), -1;
    return 0;
}
/* Receives one frame within `ms` milliseconds; folds it into the digest. Returns its length or -1. */
static ssize_t w_recv(Wire *w, uint8_t *f, size_t cap, int ms) {
    struct pollfd p = {w->fd, POLLIN, 0};
    int rc;
    do rc = poll(&p, 1, ms);
    while (rc < 0 && errno == EINTR);
    if (rc <= 0) return -1;
    ssize_t n = recv(w->fd, f, cap, 0);
    if (n <= 0) return -1;
    for (ssize_t i = 0; i < n; ++i) w->digest = (w->digest ^ f[i]) * 1099511628211ull;
    return n;
}
/* Validates a guest UDP reply and returns a pointer to its payload (length in *pl), or NULL. */
static const uint8_t *w_check_udp(Wire *w, const uint8_t *f, ssize_t n, uint16_t sport, uint16_t dport, size_t *pl) {
    ++w->checks;
    if (n < 42 || memcmp(f, w_host_mac, 6) || memcmp(f + 6, w_guest_mac, 6) || w_rd16(f + 12) != 0x0800) return NULL;
    const uint8_t *ip = f + 14, *udp = ip + 20;
    uint16_t tot = w_rd16(ip + 2), ulen = w_rd16(udp + 4);
    if (ip[0] != 0x45 || tot + 14 != n || w_rd16(ip + 6) != 0x4000 || ip[8] != 64 || ip[9] != 17) return NULL;
    if (w_fold(w_sum(ip, 20, 0)) != 0xffff || memcmp(ip + 12, w_guest_ip, 4) || memcmp(ip + 16, w_host_ip, 4)) return NULL;
    if (w_rd16(udp) != sport || w_rd16(udp + 2) != dport || ulen != tot - 20 || ulen < 8) return NULL;
    uint16_t c = w_rd16(udp + 6);
    uint32_t s = w_sum(ip + 12, 8, 0) + 17 + ulen;
    if (c == 0 || w_fold(w_sum(udp, ulen, s)) != 0xffff) return NULL;
    *pl = ulen - 8u;
    return udp + 8;
}
/* Round trip: send a UDP request and validate the reply's headers; returns the payload or NULL. */
static const uint8_t *w_udp_rt(Wire *w, uint8_t *rx, uint16_t dport, const void *pl, size_t n, int flags, size_t *rl) {
    uint8_t f[1600];
    size_t len = w_udp_frame(f, 40000, dport, pl, n, flags);
    if (w_send(w, f, len)) return NULL;
    ssize_t r = w_recv(w, rx, 2048, 2000);
    if (r < 0) return NULL;
    return w_check_udp(w, rx, r, dport, 40000, rl);
}
static int w_echo_ok(Wire *w, const void *pl, size_t n, int flags) {
    uint8_t rx[2048];
    size_t rl;
    const uint8_t *p = w_udp_rt(w, rx, 7, pl, n, flags, &rl);
    return p && rl == n && (n == 0 || memcmp(p, pl, n) == 0);
}
/* A request the guest must drop: the next echo must be the first frame that comes back. */
static void w_expect_drop(Wire *w, const uint8_t *f, size_t n, const char *what) {
    static const char tag[] = "drop-witness";
    if (w_send(w, f, n) || !w_echo_ok(w, tag, sizeof tag, 0)) w_fail(w, what);
}
static uint64_t w_be64(const uint8_t *p) {
    uint64_t v = 0;
    for (int i = 0; i < 8; ++i) v = v << 8 | p[i];
    return v;
}
/* RPC round trip: checks magic, op|0x8000, status and id; returns the u64 result via *res. */
static int w_rpc_rt(Wire *w, uint16_t op, uint64_t a, uint64_t b, const void *extra, size_t en, uint16_t want_st,
                    uint64_t *res, const uint8_t **tail, size_t *tl) {
    static uint32_t id = 100;
    uint8_t req[1600], rx[2048];
    size_t n = w_rpc(req, op, ++id, a, b, extra, en), rl;
    const uint8_t *p = w_udp_rt(w, rx, 9000, req, n, 0, &rl);
    if (!p || rl < 28 || memcmp(p, "ARPC", 4) || w_rd16(p + 4) != (op | 0x8000) || w_rd16(p + 6) != want_st ||
        (uint32_t)w_be64(p + 4) != id)
        return 0;
    *res = w_be64(p + 12);
    if (tail) {
        static uint8_t keep[1600];
        if (rl - 28 > sizeof keep) return 0;
        memcpy(keep, p + 28, rl - 28);
        *tail = keep;
        *tl = rl - 28;
    }
    return 1;
}
static int w_http_rt(Wire *w, const char *req, const char *want) {
    uint8_t rx[2048];
    size_t rl;
    const uint8_t *p = w_udp_rt(w, rx, 80, req, strlen(req), 0, &rl);
    return p && rl == strlen(want) && memcmp(p, want, rl) == 0;
}
static void w_stop(Wire *w) {
    uint64_t r;
    if (!w_rpc_rt(w, RPC_STOP, 0, 0, NULL, 0, 0, &r, NULL, NULL)) w_fail(w, "rpc stop");
}

#define W_CHECK(cond, what) \
    do {                    \
        if (!(cond)) w_fail(w, what); \
    } while (0)

static void w_phase_l2(Wire *w) {
    uint8_t f[1600], rx[2048];
    size_t n = w_arp_frame(f, w_guest_ip);
    ssize_t r = (w_send(w, f, n) == 0) ? w_recv(w, rx, sizeof rx, 2000) : -1;
    ++w->checks;
    W_CHECK(r == 42 && !memcmp(rx, w_host_mac, 6) && !memcmp(rx + 6, w_guest_mac, 6) && w_rd16(rx + 12) == 0x0806 &&
                w_rd16(rx + 20) == 2 && !memcmp(rx + 22, w_guest_mac, 6) && !memcmp(rx + 28, w_guest_ip, 4) &&
                !memcmp(rx + 32, w_host_mac, 6) && !memcmp(rx + 38, w_host_ip, 4),
            "arp reply");
    static const uint8_t other[4] = {10, 0, 2, 99};
    w_expect_drop(w, f, w_arp_frame(f, other), "arp for another address");
    /* Truncated Ethernet and ARP frames, ARP reply (opcode 2), multicast MAC, IPv6. */
    w_expect_drop(w, f, 1, "1-byte runt frame");
    w_expect_drop(w, f, 10, "runt frame");
    w_expect_drop(w, f, 13, "13-byte truncated eth frame");
    n = w_arp_frame(f, w_guest_ip);
    w_expect_drop(w, f, 28, "truncated arp frame");
    w_be16(f + 20, 2); /* ARP reply instead of request */
    w_expect_drop(w, f, n, "arp reply opcode ignored");
    memcpy(f + 12, "\x86\xdd", 2);
    w_expect_drop(w, f, 60, "IPv6 ethertype");
}
static void w_phase_udp(Wire *w) {
    static const size_t sizes[] = {0, 1, 2, 3, 17, 64, 255, 1000, 1472};
    uint8_t pl[1500], f[1600];
    for (size_t i = 0; i < sizeof pl; ++i) pl[i] = (uint8_t)(i * 7 + 3);
    for (size_t i = 0; i < sizeof sizes / sizeof sizes[0]; ++i) W_CHECK(w_echo_ok(w, pl, sizes[i], 0), "udp echo");
    W_CHECK(w_echo_ok(w, pl, 33, WF_NO_UDP_CSUM), "udp echo without checksum");
    W_CHECK(w_echo_ok(w, pl, 40, WF_IP_OPT), "udp echo with IPv4 options");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 7, pl, 16, WF_BAD_IP), "bad IPv4 header checksum");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 7, pl, 16, WF_BAD_UDP), "bad UDP checksum");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 7, pl, 16, WF_FRAG), "IPv4 fragment");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 7, pl, 16, WF_BAD_MAC), "other destination MAC");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 7, pl, 16, WF_BCAST), "broadcast UDP");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 7, pl, 16, WF_LONG_TOT), "IPv4 total length past the frame");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 9, pl, 16, 0), "unbound port");
    /* Defensive IPv4/UDP header boundary drops: truncated, bad version, IHL < 5, IHL > tot,
     * tot < IHL + 8, non-zero frag offset, non-UDP protocol, multicast MAC, UDP len < 8 / > payload. */
    size_t fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    w_expect_drop(w, f, 34, "truncated IPv4 frame before UDP");
    f[0] = 0x01; f[1] = 0x00; f[2] = 0x5e; /* IPv4 multicast MAC */
    w_expect_drop(w, f, fn, "multicast destination MAC");
    fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    f[14] = 0x65; /* IP version 6 inside 0x0800 (valid header checksum so version check fires) */
    w_be16(f + 24, 0);
    w_be16(f + 24, (uint16_t)~w_fold(w_sum(f + 14, 20, 0)));
    w_expect_drop(w, f, fn, "IPv4 bad version");
    fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    f[14] = 0x44; /* IHL = 4 (< 5) */
    w_expect_drop(w, f, fn, "IPv4 IHL < 5");
    fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    f[14] = 0x40; /* IHL = 0 */
    w_expect_drop(w, f, fn, "IPv4 IHL = 0");
    fn = w_udp_frame(f, 40000, 7, pl, 48, 0);
    f[14] = 0x4f; /* IHL = 60 > total_len (50) with valid 60-byte header checksum */
    w_be16(f + 16, 50);
    w_be16(f + 24, 0);
    w_be16(f + 24, (uint16_t)~w_fold(w_sum(f + 14, 60, 0)));
    w_expect_drop(w, f, fn, "IPv4 IHL > total_len");
    fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    w_be16(f + 16, 27); /* total_len < IHL + 8 */
    w_be16(f + 24, 0);
    w_be16(f + 24, (uint16_t)~w_fold(w_sum(f + 14, 20, 0)));
    w_expect_drop(w, f, fn, "IPv4 total_len < IHL + 8");
    fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    w_be16(f + 20, 0x0001); /* non-zero fragment offset without MF */
    w_be16(f + 24, 0);
    w_be16(f + 24, (uint16_t)~w_fold(w_sum(f + 14, 20, 0)));
    w_expect_drop(w, f, fn, "IPv4 non-zero fragment offset");
    fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    w_be16(f + 20, 0x8000); /* RFC 791 reserved flag must be zero. */
    w_be16(f + 24, 0);
    w_be16(f + 24, (uint16_t)~w_fold(w_sum(f + 14, 20, 0)));
    w_expect_drop(w, f, fn, "IPv4 reserved flag");
    fn = w_udp_frame(f, 40000, 7, pl, 16, 0);
    f[23] = 6; /* TCP protocol */
    w_be16(f + 24, 0);
    w_be16(f + 24, (uint16_t)~w_fold(w_sum(f + 14, 20, 0)));
    w_expect_drop(w, f, fn, "IPv4 non-UDP protocol");
    fn = w_udp_frame(f, 40000, 7, pl, 16, WF_NO_UDP_CSUM);
    w_be16(f + 38, 7); /* UDP len < 8 */
    w_expect_drop(w, f, fn, "UDP len < 8");
    w_be16(f + 38, 0); /* UDP len = 0 */
    w_expect_drop(w, f, fn, "UDP len = 0");
    w_be16(f + 38, 32); /* UDP len > IPv4 payload (24) */
    w_expect_drop(w, f, fn, "UDP len > IPv4 payload");
    /* Burst: 48 requests in flight, then every reply in order. */
    for (int i = 0; i < 48; ++i) {
        pl[0] = (uint8_t)i;
        size_t n = w_udp_frame(f, 40000, 7, pl, 20, 0);
        if (w_send(w, f, n)) return;
    }
    for (int i = 0; i < 48; ++i) {
        uint8_t rx[2048];
        size_t rl;
        ssize_t r = w_recv(w, rx, sizeof rx, 2000);
        const uint8_t *p = r > 0 ? w_check_udp(w, rx, r, 7, 40000, &rl) : NULL;
        W_CHECK(p && rl == 20 && p[0] == (uint8_t)i, "burst echo order");
    }
    for (int i = 0; i < 300; ++i) {
        pl[0] = (uint8_t)i;
        if (!w_echo_ok(w, pl, 24, 0)) {
            w_fail(w, "ring wraparound echo");
            break;
        }
    }
}
static void w_phase_apps(Wire *w) {
    W_CHECK(w_http_rt(w, "GET /hello HTTP/1.0\r\n\r\n",
                      "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 7\r\n\r\n/hello\n"),
            "http get");
    W_CHECK(w_http_rt(w, "GET /a/b/c?x=1 HTTP/1.1\r\nHost: guest\r\n\r\n",
                      "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 11\r\n\r\n/a/b/c?x=1\n"),
            "http get with query");
    static const char bad[] = "HTTP/1.0 400 Bad Request\r\nContent-Length: 0\r\n\r\n";
    W_CHECK(w_http_rt(w, "POST / HTTP/1.0\r\n\r\n", bad), "http post rejected");
    W_CHECK(w_http_rt(w, "GET /x HTTP/2.0\r\n\r\n", bad), "http version rejected");
    W_CHECK(w_http_rt(w, "GET /x HTTP/1.", bad), "http truncated version rejected");
    W_CHECK(w_http_rt(w, "GET /x HTTP/1.9\r\n\r\n", bad), "http bad minor version rejected");
    W_CHECK(w_http_rt(w, "GET /x HTTP/1.0junk", bad), "http missing crlf rejected");
    W_CHECK(w_http_rt(w, "GET  HTTP/1.0\r\n\r\n", bad), "http missing slash rejected");
    char long_req[1100];
    memcpy(long_req, "GET /", 5);
    memset(long_req + 5, 'a', 1025);
    memcpy(long_req + 1030, " HTTP/1.0\r\n\r\n", 14);
    W_CHECK(w_http_rt(w, long_req, bad), "http overlong path rejected");
    uint64_t r = 0, h = 0xcbf29ce484222325ull;
    const uint8_t *tail;
    size_t tl;
    W_CHECK(w_rpc_rt(w, 1, 40, 2, NULL, 0, 0, &r, NULL, NULL) && r == 42, "rpc add");
    W_CHECK(w_rpc_rt(w, 1, ~0ull, 2, NULL, 0, 0, &r, NULL, NULL) && r == 1, "rpc add wraps");
    for (const char *s = "alien-os"; *s; ++s) h = (h ^ (uint8_t)*s) * 1099511628211ull;
    W_CHECK(w_rpc_rt(w, 2, 0, 0, "alien-os", 8, 0, &r, NULL, NULL) && r == h, "rpc fnv");
    W_CHECK(w_rpc_rt(w, 3, 0, 0, NULL, 0, 0, &r, NULL, NULL) && r > 0, "rpc stats");
    W_CHECK(w_rpc_rt(w, 4, 0, 0, "payload!", 8, 0, &r, &tail, &tl) && tl == 8 && !memcmp(tail, "payload!", 8),
            "rpc echo");
    W_CHECK(w_rpc_rt(w, 9, 0, 0, NULL, 0, 1, &r, NULL, NULL), "rpc unknown op");
    uint8_t req[64], f[1600];
    size_t n = w_rpc(req, 1, 1, 1, 1, NULL, 0);
    req[0] = 'X';
    w_expect_drop(w, f, w_udp_frame(f, 40000, 9000, req, n, 0), "rpc bad magic");
    w_expect_drop(w, f, w_udp_frame(f, 40000, 9000, "ARPC", 4, 0), "rpc short frame");
}
static void w_phase(Wire *w, const char *name) {
    int before = w->failures;
    if (!strcmp(name, "basic")) {
        w_phase_l2(w);
        w_phase_udp(w);
        w_phase_apps(w);
    } else if (!strcmp(name, "revoked")) {
        uint8_t f[1600];
        uint64_t r;
        W_CHECK(w_echo_ok(w, "still-serving", 13, 0), "echo with http revoked");
        static const char get[] = "GET /hello HTTP/1.0\r\n\r\n";
        w_expect_drop(w, f, w_udp_frame(f, 40000, 80, get, sizeof get - 1, 0), "http while its capability is revoked");
        W_CHECK(w_rpc_rt(w, 1, 1, 2, NULL, 0, 0, &r, NULL, NULL) && r == 3, "rpc with http revoked");
    } else if (!strcmp(name, "granted")) {
        W_CHECK(w_http_rt(w, "GET /again HTTP/1.0\r\n\r\n",
                          "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 7\r\n\r\n/again\n"),
                "http after the capability is granted again");
    }
    w_stop(w);
    flockfile(stdout);
    printf("WIRE phase=%s result=%s checks=%d failures=%d digest=%#018llx\n", name,
           w->failures == before ? "ok" : "fail", w->checks, w->failures - before, (unsigned long long)w->digest);
    fflush(stdout);
    funlockfile(stdout);
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return x < y ? -1 : x > y;
}
static void w_report(const char *name, uint64_t *s, int n) {
    qsort(s, (size_t)n, sizeof *s, cmp_u64);
    uint64_t sum = 0;
    for (int i = 0; i < n; ++i) sum += s[i];
    flockfile(stdout);
    printf("BENCH name=%s iters=%d med_ns=%llu mean_ns=%llu p99_ns=%llu min_ns=%llu\n", name, n,
           (unsigned long long)s[n / 2], (unsigned long long)(sum / (uint64_t)n),
           (unsigned long long)s[(size_t)n * 99 / 100], (unsigned long long)s[0]);
    fflush(stdout);
    funlockfile(stdout);
}
/* Latency: `iters` dependent request/reply round trips, each timed and validated. */
static void w_bench_lat(Wire *w, const char *name, uint16_t port, const uint8_t *pl, size_t n, size_t want, int iters) {
    uint64_t *s = calloc((size_t)iters, sizeof *s);
    uint8_t f[1600], rx[2048];
    size_t len = w_udp_frame(f, 40000, port, pl, n, 0), rl;
    if (!s) return w_fail(w, "bench sample allocation"); /* a missing BENCH line must never look like a pass */
    for (int i = 0; i < iters; ++i) {
        uint64_t t0 = w_now_ns();
        if (w_send(w, f, len)) break;
        ssize_t r = w_recv(w, rx, sizeof rx, 2000);
        s[i] = w_now_ns() - t0;
        const uint8_t *p = r > 0 ? w_check_udp(w, rx, r, port, 40000, &rl) : NULL;
        if (!p || rl != want) {
            w_fail(w, "bench reply");
            break;
        }
    }
    if (!w->failures) w_report(name, s, iters);
    free(s);
}
/* Throughput: keeps `win` echo requests in flight until `total` replies arrived. */
static void w_bench_tput(Wire *w, int total, int win) {
    uint8_t pl[64] = {0}, f[1600], rx[2048];
    size_t len = w_udp_frame(f, 40000, 7, pl, sizeof pl, 0), rl;
    int sent = 0, got = 0;
    uint64_t t0 = w_now_ns();
    while (got < total) {
        while (sent < total && sent - got < win) {
            if (w_send(w, f, len)) return;
            ++sent;
        }
        ssize_t r = w_recv(w, rx, sizeof rx, 2000);
        if (r < 0 || !w_check_udp(w, rx, r, 7, 40000, &rl) || rl != sizeof pl) return w_fail(w, "throughput reply");
        ++got;
    }
    uint64_t dt = w_now_ns() - t0;
    flockfile(stdout);
    printf("BENCH name=udp_tput_64 frames=%d window=%d ns=%llu pps=%llu\n", total, win, (unsigned long long)dt,
           (unsigned long long)((uint64_t)total * 1000000000ull / (dt ? dt : 1)));
    fflush(stdout);
    funlockfile(stdout);
}
static void w_bench(Wire *w) {
    uint8_t pl[1472], rpc[64];
    for (size_t i = 0; i < sizeof pl; ++i) pl[i] = (uint8_t)i;
    for (int i = 0; i < 2000 && !w->failures; ++i)
        if (!w_echo_ok(w, pl, 64, 0)) w_fail(w, "bench warm-up");
    if (w->failures) return;
    int it = w->bench_iters;
    w_bench_lat(w, "udp_echo_64", 7, pl, 64, 64, it);
    size_t rn = w_rpc(rpc, 1, 7, 40, 2, NULL, 0);
    w_bench_lat(w, "rpc_add", 9000, rpc, rn, 28, it);
    static const char get[] = "GET /bench HTTP/1.0\r\n\r\n";
    w_bench_lat(w, "http_get", 80, (const uint8_t *)get, sizeof get - 1,
                strlen("HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 7\r\n\r\n/bench\n"), it);
    w_bench_lat(w, "udp_echo_1472", 7, pl, 1472, 1472, it);
    w_bench_tput(w, it * 8, 32);
    w_stop(w);
    fflush(stdout);
}

/* Called by the COM1 model at the end of every guest output line that contained "net: ready" (the line may begin
 * with the "os> " prompt or have been flushed in chunks). */
static void wire_on_ready(Wire *w) {
    pthread_mutex_lock(&w->lock);
    ++w->ready_signals;
    pthread_cond_signal(&w->cond);
    pthread_mutex_unlock(&w->lock);
}
static void *wire_thread(void *arg) {
    Wire *w = arg;
    for (int ph = 0; ph < w->phases_total; ++ph) {
        pthread_mutex_lock(&w->lock);
        while (w->ready_signals <= ph && !w->quit) pthread_cond_wait(&w->cond, &w->lock);
        int quit = w->quit;
        pthread_mutex_unlock(&w->lock);
        if (quit) break;
        if (w->bench_iters) w_bench(w);
        else w_phase(w, w->phase_names[ph]);
        w->phases_done = ph + 1;
    }
    return NULL;
}

#endif
