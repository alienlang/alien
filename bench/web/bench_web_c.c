/* bench/web/bench_web_c.c -- Matched C -O3 4-thread SO_REUSEPORT epoll baseline for W1, W3, W4, W8a */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/socket.h>
#include <unistd.h>

static char *g_kv[10000];
static int g_mode_alnr = 0;
static int g_port = 0;

static void set_nonblock(int fd) {
    int fl = fcntl(fd, F_GETFL, 0);
    if (fl >= 0) fcntl(fd, F_SETFL, fl | O_NONBLOCK);
}

static size_t esc_html(char *dst, const char *src, size_t n) {
    size_t w = 0;
    for (size_t i = 0; i < n; i++) {
        char c = src[i];
        if (c == '&') { memcpy(dst + w, "&amp;", 5); w += 5; }
        else if (c == '<') { memcpy(dst + w, "&lt;", 4); w += 4; }
        else if (c == '>') { memcpy(dst + w, "&gt;", 4); w += 4; }
        else if (c == '"') { memcpy(dst + w, "&quot;", 6); w += 6; }
        else if (c == '\'') { memcpy(dst + w, "&#x27;", 6); w += 6; }
        else dst[w++] = c;
    }
    return w;
}

static const char *safe_url(const char *u, size_t n) {
    if (n == 0) return "#blocked-url";
    for (size_t i = 0; i < n; i++) {
        unsigned char b = (unsigned char)u[i];
        if (b <= 31 || b == 127 || b == '\\') return "#blocked-url";
    }
    if (n >= 2 && u[0] == '/' && u[1] == '/') return "#blocked-url";
    if ((n >= 7 && strncasecmp(u, "http://", 7) == 0) ||
        (n >= 8 && strncasecmp(u, "https://", 8) == 0) ||
        (n >= 7 && strncasecmp(u, "mailto:", 7) == 0) ||
        u[0] == '/' || u[0] == '#' || u[0] == '?') return u;
    return "#blocked-url";
}

typedef struct {
    int fd;
    char rbuf[8192];
    size_t rlen;
} Conn;

static void write_all_nb(int fd, const char *buf, size_t len) {
    size_t off = 0;
    int retries = 0;
    while (off < len) {
        ssize_t n = send(fd, buf + off, len - off, MSG_NOSIGNAL);
        if (n > 0) { off += (size_t)n; retries = 0; }
        else if (n < 0 && errno == EINTR) continue;
        else if (n < 0 && errno == EAGAIN && ++retries < 10000) { sched_yield(); continue; }
        else break;
    }
}

static void handle_alnr_data(Conn *c) {
    unsigned char resp[38];
    memcpy(resp, "ALNR", 4);
    resp[4] = 1; resp[5] = 2;
    resp[6] = 1; resp[7] = 0;
    uint32_t plen_out = 22, ic = 1, bc = 65536, bl = 8;
    uint16_t mc = 0;
    memcpy(resp + 12, &plen_out, 4);
    memcpy(resp + 16, &ic, 4);
    memcpy(resp + 20, &bc, 4);
    memcpy(resp + 24, &mc, 2);
    memcpy(resp + 26, &bl, 4);
    size_t off = 0;
    while (c->rlen - off >= 16) {
        uint32_t plen32 = 0;
        memcpy(&plen32, c->rbuf + off + 12, 4);
        size_t plen = (size_t)plen32;
        if (plen < 42 || plen > sizeof(c->rbuf) - 16) { c->rlen = 0; return; }
        if (c->rlen - off < 16 + plen) break;
        int64_t x = 0;
        memcpy(&x, c->rbuf + off + 50, 8);
        int64_t y = x * 3 + 7;
        memcpy(resp + 8, c->rbuf + off + 8, 4);
        memcpy(resp + 30, &y, 8);
        write_all_nb(c->fd, (const char *)resp, 38);
        off += 16 + plen;
    }
    if (off > 0) {
        memmove(c->rbuf, c->rbuf + off, c->rlen - off);
        c->rlen -= off;
    }
}

static void handle_http_data(Conn *c, char *out_buf, char *body_buf) {
    for (;;) {
        char *hend = memmem(c->rbuf, c->rlen, "\r\n\r\n", 4);
        if (!hend) break;
        size_t req_len = (size_t)(hend - c->rbuf) + 4;
        char *sp1 = memchr(c->rbuf, ' ', req_len);
        char *sp2 = sp1 ? memchr(sp1 + 1, ' ', req_len - (size_t)(sp1 + 1 - c->rbuf)) : NULL;
        if (!sp1 || !sp2) break;
        char *target = sp1 + 1;
        size_t tlen = (size_t)(sp2 - target);
        char *qmark = memchr(target, '?', tlen);
        size_t plen = qmark ? (size_t)(qmark - target) : tlen;
        int blen = 0;
        int hlen = 0;
        if (plen > 7 && memcmp(target, "/users/", 7) == 0) {
            char *p = memmem(target + 7, plen - 7, "/posts/", 7);
            if (p) {
                size_t idlen = (size_t)(p - (target + 7));
                char *slug = p + 7;
                size_t slen = plen - (size_t)(slug - target);
                const char *fmt = "full";
                size_t flen = 4;
                if (qmark && (tlen - plen - 1) >= 4 && memcmp(qmark + 1, "fmt=", 4) == 0) {
                    fmt = qmark + 5;
                    flen = tlen - plen - 5;
                }
                blen = snprintf(body_buf, 1024, "{\"id\":%.*s,\"slug\":\"%.*s\",\"fmt\":\"%.*s\",\"ok\":true}",
                                (int)idlen, target + 7, (int)slen, slug, (int)flen, fmt);
                if (blen < 0 || blen >= 1024) break;
                hlen = snprintf(out_buf, 512,
                    "HTTP/1.1 200 OK\r\ncontent-type: application/json; charset=utf-8\r\n"
                    "x-content-type-options: nosniff\r\nx-frame-options: DENY\r\n"
                    "content-length: %d\r\nconnection: keep-alive\r\n\r\n", blen);
                if (hlen < 0 || hlen >= 512) break;
                memcpy(out_buf + hlen, body_buf, (size_t)blen);
                write_all_nb(c->fd, out_buf, (size_t)(hlen + blen));
            }
        } else if (plen > 7 && memcmp(target, "/table/", 7) == 0) {
            int pg = atoi(target + 7);
            size_t w = (size_t)snprintf(body_buf, 256,
                "<!doctype html><html><head><title>Page %d</title></head><body><table><tbody>", pg);
            char ntmp[128], utmp[128];
            for (int i = 0; i < 100; i++) {
                int uid = pg * 100 + i;
                int nn = snprintf(ntmp, sizeof(ntmp), "User <%d> & \"quote\" 'x'", uid);
                int un;
                if ((i & 7) == 0) { memcpy(utmp, "java\tscript:alert(1)", 20); un = 20; }
                else un = snprintf(utmp, sizeof(utmp), "https://example.com/u/%d", uid);
                const char *su = safe_url(utmp, (size_t)un);
                w += (size_t)snprintf(body_buf + w, 64, "<tr><td>%d</td><td>", uid);
                w += esc_html(body_buf + w, ntmp, (size_t)nn);
                memcpy(body_buf + w, "</td><td><a href=\"", 18); w += 18;
                w += esc_html(body_buf + w, su, strlen(su));
                memcpy(body_buf + w, "\">profile</a></td></tr>", 23); w += 23;
            }
            memcpy(body_buf + w, "</tbody></table></body></html>", 30); w += 30;
            hlen = snprintf(out_buf, 512,
                "HTTP/1.1 200 OK\r\ncontent-type: text/html; charset=utf-8\r\n"
                "x-content-type-options: nosniff\r\ncontent-length: %zu\r\nconnection: keep-alive\r\n\r\n", w);
            memcpy(out_buf + hlen, body_buf, w);
            write_all_nb(c->fd, out_buf, (size_t)hlen + w);
        } else if (plen > 4 && memcmp(target, "/kv/", 4) == 0) {
            int id = atoi(target + 4);
            const char *v = (id >= 0 && id < 10000) ? g_kv[id] : "missing";
            blen = snprintf(body_buf, 256, "{\"k\":%d,\"v\":\"%s\"}", id, v);
            hlen = snprintf(out_buf, 512,
                "HTTP/1.1 200 OK\r\ncontent-type: application/json; charset=utf-8\r\n"
                "content-length: %d\r\nconnection: keep-alive\r\n\r\n", blen);
            memcpy(out_buf + hlen, body_buf, (size_t)blen);
            write_all_nb(c->fd, out_buf, (size_t)(hlen + blen));
        }
        memmove(c->rbuf, c->rbuf + req_len, c->rlen - req_len);
        c->rlen -= req_len;
    }
}

static int make_listener(int port, int *out_port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    int one = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
    setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one, sizeof(one));
    struct sockaddr_in sa;
    memset(&sa, 0, sizeof(sa));
    sa.sin_family = AF_INET;
    const char *bind_addr = getenv("BENCH_BIND_ADDR");
    if (bind_addr && bind_addr[0]) {
        if (inet_pton(AF_INET, bind_addr, &sa.sin_addr) != 1) { fprintf(stderr, "invalid BENCH_BIND_ADDR: %s\n", bind_addr); exit(2); }
    } else sa.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    sa.sin_port = htons((uint16_t)port);
    if (bind(fd, (struct sockaddr *)&sa, sizeof(sa)) != 0 || listen(fd, 1024) != 0) {
        perror("bind/listen");
        exit(1);
    }
    socklen_t sl = sizeof(sa);
    getsockname(fd, (struct sockaddr *)&sa, &sl);
    *out_port = ntohs(sa.sin_port);
    set_nonblock(fd);
    return fd;
}

static void *worker_fn(void *arg) {
    int lfd = *(int *)arg;
    int ep = epoll_create1(0);
    struct epoll_event ev = { .events = EPOLLIN, .data.ptr = NULL };
    epoll_ctl(ep, EPOLL_CTL_ADD, lfd, &ev);
    struct epoll_event evs[128];
    char *out_buf = malloc(65536);
    char *body_buf = malloc(65536);
    for (;;) {
        int n = epoll_wait(ep, evs, 128, -1);
        for (int i = 0; i < n; i++) {
            if (evs[i].data.ptr == NULL) {
                for (;;) {
                    int cfd = accept(lfd, NULL, NULL);
                    if (cfd < 0) break;
                    int one = 1;
                    setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
                    set_nonblock(cfd);
                    Conn *c = calloc(1, sizeof(Conn));
                    c->fd = cfd;
                    struct epoll_event cev = { .events = EPOLLIN, .data.ptr = c };
                    epoll_ctl(ep, EPOLL_CTL_ADD, cfd, &cev);
                }
            } else {
                Conn *c = (Conn *)evs[i].data.ptr;
                ssize_t r = recv(c->fd, c->rbuf + c->rlen, sizeof(c->rbuf) - c->rlen, 0);
                if (r <= 0) {
                    if (r < 0 && (errno == EAGAIN || errno == EINTR)) continue;
                    epoll_ctl(ep, EPOLL_CTL_DEL, c->fd, NULL);
                    close(c->fd);
                    free(c);
                    continue;
                }
                c->rlen += (size_t)r;
                if (g_mode_alnr) handle_alnr_data(c);
                else handle_http_data(c, out_buf, body_buf);
            }
        }
    }
    return NULL;
}

/* Usage: bench_web_c <http|alnr> [port] [workers]; workers (1..64) defaults to 4. */
int main(int argc, char **argv) {
    if (argc > 1 && strcmp(argv[1], "alnr") == 0) g_mode_alnr = 1;
    if (argc > 2) g_port = atoi(argv[2]);
    int nw = argc > 3 ? atoi(argv[3]) : 4;
    if (nw < 1 || nw > 64) { fprintf(stderr, "workers must be 1..64\n"); return 2; }
    for (int i = 0; i < 10000; i++) {
        g_kv[i] = malloc(32);
        snprintf(g_kv[i], 32, "val-%d-tier%d", i, i & 7);
    }
    int lfds[64];
    int bound = g_port;
    for (int i = 0; i < nw; i++) lfds[i] = make_listener(i == 0 ? g_port : bound, &bound);
    if (g_mode_alnr) printf("READY %d 1 1\n", bound);
    else printf("READY %d\n", bound);
    fflush(stdout);
    pthread_t th[64];
    for (int i = 1; i < nw; i++) pthread_create(&th[i], NULL, worker_fn, &lfds[i]);
    worker_fn(&lfds[0]);
    return 0;
}
