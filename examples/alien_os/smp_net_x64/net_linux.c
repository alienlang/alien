/* Linux baselines for the AlienOS virtio-net benchmark: the same request/reply workloads (64 B and 1472 B
 * echo, framed RPC add, HTTP/1.0 GET, a 32-deep echo window) served by a host user-space thread over
 * UDP loopback (127.0.0.1), a Unix socketpair(AF_UNIX, SOCK_DGRAM), or that socketpair with a busy-polling
 * server (MSG_DONTWAIT), which mirrors kvm_smp_net's poll-mode device thread.
 *
 * Usage: net_linux udp|unix|unix_spin ITERS SERVER_CPU CLIENT_CPU
 * Output: BENCH lines with the field names of the kvm_smp_net wire client. */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <pthread.h>
#include <stdatomic.h>
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

static int srv_fd, cli_fd, spin_server, srv_cpu;
static _Atomic int stop;
static struct sockaddr_in srv_addr, cli_addr;

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
static void pin(int cpu) {
    cpu_set_t s;
    CPU_ZERO(&s);
    CPU_SET(cpu, &s);
    if (pthread_setaffinity_np(pthread_self(), sizeof s, &s) != 0) {
        fprintf(stderr, "net_linux: cannot pin to CPU %d\n", cpu);
        exit(1);
    }
}
static const char http_ok[] = "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: ";

/* The guest's services: RPC add (op 1), HTTP/1.0 GET echoing the path, UDP echo otherwise. */
static size_t serve(const uint8_t *q, size_t n, uint8_t *r) {
    if (n >= 28 && !memcmp(q, "ARPC", 4)) {
        uint64_t a = 0, b = 0;
        for (int i = 0; i < 8; ++i) a = a << 8 | q[12 + i], b = b << 8 | q[20 + i];
        uint64_t s = a + b;
        memcpy(r, q, 12);
        r[4] |= 0x80;
        r[6] = r[7] = 0;
        for (int i = 0; i < 8; ++i) r[12 + i] = (uint8_t)(s >> (56 - 8 * i)), r[20 + i] = 0;
        return 28;
    }
    if (n >= 14 && !memcmp(q, "GET /", 5)) {
        size_t e = 4;
        while (e < n && q[e] != ' ' && q[e] != '\r' && q[e] != '\n') ++e;
        size_t plen = e - 4, h = sizeof http_ok - 1;
        if (plen > 1024) { /* like the guest: an overlong path is a 400, and the reply stays inside r[2048] */
            static const char bad[] = "HTTP/1.0 400 Bad Request\r\nContent-Length: 0\r\n\r\n";
            memcpy(r, bad, sizeof bad - 1);
            return sizeof bad - 1;
        }
        memcpy(r, http_ok, h);
        h += (size_t)sprintf((char *)r + h, "%zu\r\n\r\n", plen + 1);
        memcpy(r + h, q + 4, plen);
        r[h + plen] = '\n';
        return h + plen + 1;
    }
    memcpy(r, q, n);
    return n;
}
static void *server(void *arg) {
    (void)arg;
    pin(srv_cpu);
    uint8_t q[2048], r[2048];
    while (!stop) {
        struct sockaddr_in from;
        socklen_t fl = sizeof from;
        ssize_t n = recvfrom(srv_fd, q, sizeof q, spin_server ? MSG_DONTWAIT : 0, (struct sockaddr *)&from, &fl);
        if (n < 0) {
            if (errno == EAGAIN || errno == EINTR) {
                __builtin_ia32_pause();
                continue;
            }
            break;
        }
        size_t rn = serve(q, (size_t)n, r);
        if (fl >= sizeof(struct sockaddr_in) && from.sin_family == AF_INET)
            sendto(srv_fd, r, rn, 0, (struct sockaddr *)&from, fl);
        else send(srv_fd, r, rn, 0);
    }
    return NULL;
}
static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return x < y ? -1 : x > y;
}
static void lat(const char *name, const uint8_t *req, size_t n, size_t want, int iters) {
    uint64_t *s = calloc((size_t)iters, sizeof *s), sum = 0;
    uint8_t r[2048];
    if (!s) exit(1);
    for (int i = 0; i < iters; ++i) {
        uint64_t t0 = now_ns();
        if (send(cli_fd, req, n, 0) != (ssize_t)n || recv(cli_fd, r, sizeof r, 0) != (ssize_t)want) {
            fprintf(stderr, "net_linux: bad reply in %s\n", name);
            exit(1);
        }
        s[i] = now_ns() - t0;
    }
    qsort(s, (size_t)iters, sizeof *s, cmp_u64);
    for (int i = 0; i < iters; ++i) sum += s[i];
    printf("BENCH name=%s iters=%d med_ns=%llu mean_ns=%llu p99_ns=%llu min_ns=%llu\n", name, iters,
           (unsigned long long)s[iters / 2], (unsigned long long)(sum / (uint64_t)iters),
           (unsigned long long)s[(size_t)iters * 99 / 100], (unsigned long long)s[0]);
    free(s);
}
static void tput(int total, int win) {
    uint8_t q[64] = {0}, r[2048];
    int sent = 0, got = 0;
    uint64_t t0 = now_ns();
    while (got < total) {
        while (sent < total && sent - got < win) {
            if (send(cli_fd, q, sizeof q, 0) != (ssize_t)sizeof q) exit(1);
            ++sent;
        }
        if (recv(cli_fd, r, sizeof r, 0) != (ssize_t)sizeof q) exit(1);
        ++got;
    }
    uint64_t dt = now_ns() - t0;
    printf("BENCH name=udp_tput_64 frames=%d window=%d ns=%llu pps=%llu\n", total, win, (unsigned long long)dt,
           (unsigned long long)((uint64_t)total * 1000000000ull / (dt ? dt : 1)));
}
static void open_udp(void) {
    srv_fd = socket(AF_INET, SOCK_DGRAM, 0);
    cli_fd = socket(AF_INET, SOCK_DGRAM, 0);
    memset(&srv_addr, 0, sizeof srv_addr);
    srv_addr.sin_family = AF_INET;
    srv_addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    socklen_t l = sizeof srv_addr;
    cli_addr = srv_addr;
    if (srv_fd < 0 || cli_fd < 0 || bind(srv_fd, (struct sockaddr *)&srv_addr, sizeof srv_addr) ||
        getsockname(srv_fd, (struct sockaddr *)&srv_addr, &l) || bind(cli_fd, (struct sockaddr *)&cli_addr, sizeof cli_addr) ||
        connect(cli_fd, (struct sockaddr *)&srv_addr, sizeof srv_addr)) {
        perror("net_linux: udp loopback");
        exit(1);
    }
}
int main(int argc, char **argv) {
    if (argc != 5) {
        fprintf(stderr, "usage: net_linux udp|unix|unix_spin ITERS SERVER_CPU CLIENT_CPU\n");
        return 2;
    }
    int iters = atoi(argv[2]);
    srv_cpu = atoi(argv[3]);
    if (!strcmp(argv[1], "udp")) open_udp();
    else if (!strcmp(argv[1], "unix") || !strcmp(argv[1], "unix_spin")) {
        int sv[2];
        if (socketpair(AF_UNIX, SOCK_DGRAM, 0, sv)) return perror("socketpair"), 1;
        srv_fd = sv[0];
        cli_fd = sv[1];
        spin_server = !strcmp(argv[1], "unix_spin");
    } else return fprintf(stderr, "net_linux: unknown arm %s\n", argv[1]), 2;
    if (iters < 10) return 2;
    pin(atoi(argv[4]));
    pthread_t th;
    if (pthread_create(&th, NULL, server, NULL)) return 1;
    uint8_t pl[1472], rpc[28] = {'A', 'R', 'P', 'C', 0, 1, 0, 0, 0, 0, 0, 7};
    for (size_t i = 0; i < sizeof pl; ++i) pl[i] = (uint8_t)i;
    rpc[19] = 40;
    rpc[27] = 2;
    static const char get[] = "GET /bench HTTP/1.0\r\n\r\n";
    for (int i = 0; i < 2000; ++i) {
        uint8_t r[2048];
        if (send(cli_fd, pl, 64, 0) != 64 || recv(cli_fd, r, sizeof r, 0) != 64) return 1;
    }
    lat("udp_echo_64", pl, 64, 64, iters);
    lat("rpc_add", rpc, sizeof rpc, 28, iters);
    lat("http_get", (const uint8_t *)get, sizeof get - 1, sizeof http_ok - 1 + 1 + 4 + 7, iters);
    lat("udp_echo_1472", pl, 1472, 1472, iters);
    tput(iters * 8, 32);
    stop = 1;
    shutdown(cli_fd, SHUT_RDWR);
    close(cli_fd);
    if (!spin_server) pthread_cancel(th);
    pthread_join(th, NULL);
    return 0;
}
