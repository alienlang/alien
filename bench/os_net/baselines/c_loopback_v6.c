/* bench/os_net/baselines/c_loopback_v6.c -- Suite 1c OS-kernel IPv6 ::1 loopback reference.
 *
 * Compiled with: gcc -O3 -march=native -pthread
 * Pairing matrix: io_boundary = "os-kernel-socket", role = "process-only".
 * Measures 64 B and 1,220 B TCP loopback round-trip throughput & p50/p95/p99 latency
 * plus real /proc/self/smaps Rss & Pss.
 */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#define WARMUP_ITERS 200
#define MEAS_ITERS   2000

typedef struct {
    int listen_fd;
    size_t msg_len;
    int total_iters;
} srv_arg_t;

static inline uint64_t now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        perror("clock_gettime");
        exit(2);
    }
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int read_exact(int fd, uint8_t *buf, size_t n) {
    size_t off = 0;
    while (off < n) {
        ssize_t r = recv(fd, buf + off, n - off, 0);
        if (r <= 0) {
            if (r < 0 && errno == EINTR) continue;
            return -1;
        }
        off += (size_t)r;
    }
    return 0;
}

static int write_exact(int fd, const uint8_t *buf, size_t n) {
    size_t off = 0;
    while (off < n) {
        ssize_t w = send(fd, buf + off, n - off, MSG_NOSIGNAL);
        if (w <= 0) {
            if (w < 0 && errno == EINTR) continue;
            return -1;
        }
        off += (size_t)w;
    }
    return 0;
}

static void *echo_server(void *arg) {
    srv_arg_t *sa = (srv_arg_t *)arg;
    int cfd = accept(sa->listen_fd, NULL, NULL);
    if (cfd < 0) return NULL;
    int one = 1;
    setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
    uint8_t *buf = (uint8_t *)malloc(sa->msg_len);
    if (buf) {
        for (int i = 0; i < sa->total_iters; i++) {
            if (read_exact(cfd, buf, sa->msg_len) != 0) break;
            if (write_exact(cfd, buf, sa->msg_len) != 0) break;
        }
        free(buf);
    }
    close(cfd);
    return NULL;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t va = *(const uint64_t *)a;
    uint64_t vb = *(const uint64_t *)b;
    return (va < vb) ? -1 : (va > vb ? 1 : 0);
}

typedef struct {
    double p50_us;
    double p95_us;
    double p99_us;
    double ops_per_sec;
    double mib_per_sec;
} bench_res_t;

static int run_size(size_t msg_len, bench_res_t *out) {
    int lfd = socket(AF_INET6, SOCK_STREAM, 0);
    if (lfd < 0) return -1;
    int one = 1;
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));

    struct sockaddr_in6 addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin6_family = AF_INET6;
    addr.sin6_addr = in6addr_loopback;
    addr.sin6_port = 0;

    if (bind(lfd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
        close(lfd);
        return -1;
    }
    socklen_t alen = sizeof(addr);
    if (getsockname(lfd, (struct sockaddr *)&addr, &alen) != 0) {
        close(lfd);
        return -1;
    }
    if (listen(lfd, 4) != 0) {
        close(lfd);
        return -1;
    }

    int cfd = socket(AF_INET6, SOCK_STREAM, 0);
    if (cfd < 0) {
        close(lfd);
        return -1;
    }
    setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
    if (connect(cfd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
        close(cfd);
        close(lfd);
        return -1;
    }

    srv_arg_t sa = { lfd, msg_len, WARMUP_ITERS + MEAS_ITERS };
    pthread_t th;
    if (pthread_create(&th, NULL, echo_server, &sa) != 0) {
        close(cfd);
        close(lfd);
        return -1;
    }

    uint8_t *tx = (uint8_t *)malloc(msg_len);
    uint8_t *rx = (uint8_t *)malloc(msg_len);
    uint64_t *samples = (uint64_t *)malloc(sizeof(uint64_t) * MEAS_ITERS);
    if (!tx || !rx || !samples) {
        free(tx); free(rx); free(samples);
        shutdown(lfd, SHUT_RDWR);
        close(cfd); close(lfd);
        pthread_join(th, NULL);
        return -1;
    }
    for (size_t i = 0; i < msg_len; i++) tx[i] = (uint8_t)((i * 31 + 7) & 0xff);

    for (int i = 0; i < WARMUP_ITERS; i++) {
        if (write_exact(cfd, tx, msg_len) != 0 || read_exact(cfd, rx, msg_len) != 0) {
            free(tx); free(rx); free(samples);
            shutdown(lfd, SHUT_RDWR);
            close(cfd); close(lfd);
            pthread_join(th, NULL);
            return -1;
        }
    }

    uint64_t t_all0 = now_ns();
    for (int i = 0; i < MEAS_ITERS; i++) {
        uint64_t t0 = now_ns();
        if (write_exact(cfd, tx, msg_len) != 0 || read_exact(cfd, rx, msg_len) != 0) {
            free(tx); free(rx); free(samples);
            shutdown(lfd, SHUT_RDWR);
            close(cfd); close(lfd);
            pthread_join(th, NULL);
            return -1;
        }
        uint64_t t1 = now_ns();
        samples[i] = t1 - t0;
    }
    uint64_t t_all1 = now_ns();

    close(cfd);
    close(lfd);
    pthread_join(th, NULL);

    qsort(samples, MEAS_ITERS, sizeof(uint64_t), cmp_u64);
    double total_s = (double)(t_all1 - t_all0) / 1e9;
    out->p50_us = (double)samples[(size_t)(MEAS_ITERS * 0.50)] / 1000.0;
    out->p95_us = (double)samples[(size_t)(MEAS_ITERS * 0.95)] / 1000.0;
    out->p99_us = (double)samples[(size_t)(MEAS_ITERS * 0.99)] / 1000.0;
    out->ops_per_sec = (double)MEAS_ITERS / total_s;
    out->mib_per_sec = ((double)MEAS_ITERS * (double)msg_len * 2.0) / (1024.0 * 1024.0 * total_s);

    free(tx);
    free(rx);
    free(samples);
    return 0;
}

static void read_self_smaps(long *rss_kb, long *pss_kb) {
    *rss_kb = 0;
    *pss_kb = 0;
    FILE *f = fopen("/proc/self/smaps", "r");
    if (!f) return;
    char line[512];
    while (fgets(line, sizeof(line), f)) {
        long kb = 0;
        if (sscanf(line, "Rss: %ld kB", &kb) == 1) {
            *rss_kb += kb;
        } else if (sscanf(line, "Pss: %ld kB", &kb) == 1) {
            *pss_kb += kb;
        }
    }
    fclose(f);
}

int main(void) {
    bench_res_t r64, r1220;
    if (run_size(64, &r64) != 0) {
        fprintf(stderr, "c_loopback_v6: 64B benchmark failed\n");
        return 1;
    }
    if (run_size(1220, &r1220) != 0) {
        fprintf(stderr, "c_loopback_v6: 1220B benchmark failed\n");
        return 1;
    }
    long rss_kb = 0, pss_kb = 0;
    read_self_smaps(&rss_kb, &pss_kb);
    printf("{\"name\":\"c_loopback_v6\",\"io_boundary\":\"os-kernel-socket\",\"role\":\"process-only\","
           "\"warmup\":%d,\"iters\":%d,"
           "\"seg64\":{\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"ops_per_sec\":%.1f,\"mib_per_sec\":%.3f},"
           "\"seg1220\":{\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"ops_per_sec\":%.1f,\"mib_per_sec\":%.3f},"
           "\"rss_kb\":%ld,\"pss_kb\":%ld}\n",
           WARMUP_ITERS, MEAS_ITERS,
           r64.p50_us, r64.p95_us, r64.p99_us, r64.ops_per_sec, r64.mib_per_sec,
           r1220.p50_us, r1220.p95_us, r1220.p99_us, r1220.ops_per_sec, r1220.mib_per_sec,
           rss_kb, pss_kb);
    return 0;
}
