/* bench/acr/conc_bench/bench_c.c -- Multi-language concurrency & HTTP benchmark (C pthreads/epoll) */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/epoll.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

static int64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + (int64_t)ts.tv_nsec;
}

static int64_t parse_pos_or(int argc, char **argv, int idx, int64_t fallback) {
    if (argc <= idx) return fallback;
    int64_t v = strtoll(argv[idx], NULL, 10);
    return v > 0 ? v : fallback;
}

static int64_t parse_nonneg_or(int argc, char **argv, int idx, int64_t fallback) {
    if (argc <= idx) return fallback;
    int64_t v = strtoll(argv[idx], NULL, 10);
    return v >= 0 ? v : fallback;
}

/* -------------------------------------------------------------------------
 * 1-slot blocking channel (mutex + condvar) for pingpong and ring
 * ------------------------------------------------------------------------- */
typedef struct {
    pthread_mutex_t mu;
    pthread_cond_t cv;
    int full;
    int64_t val;
} chan_t;

static void chan_init(chan_t *c) {
    pthread_mutex_init(&c->mu, NULL);
    pthread_cond_init(&c->cv, NULL);
    c->full = 0;
    c->val = 0;
}

static void chan_destroy(chan_t *c) {
    pthread_mutex_destroy(&c->mu);
    pthread_cond_destroy(&c->cv);
}

static void chan_send(chan_t *c, int64_t v) {
    pthread_mutex_lock(&c->mu);
    while (c->full) {
        pthread_cond_wait(&c->cv, &c->mu);
    }
    c->val = v;
    c->full = 1;
    pthread_cond_signal(&c->cv);
    pthread_mutex_unlock(&c->mu);
}

static int64_t chan_recv(chan_t *c) {
    pthread_mutex_lock(&c->mu);
    while (!c->full) {
        pthread_cond_wait(&c->cv, &c->mu);
    }
    int64_t v = c->val;
    c->full = 0;
    pthread_cond_signal(&c->cv);
    pthread_mutex_unlock(&c->mu);
    return v;
}

/* -------------------------------------------------------------------------
 * Workload 1: pingpong [rounds]
 * ------------------------------------------------------------------------- */
typedef struct {
    chan_t *to_pong;
    chan_t *to_ping;
    int64_t rounds;
} pp_args_t;

static void *pp_pong_thread(void *arg) {
    pp_args_t *a = (pp_args_t *)arg;
    chan_send(a->to_ping, -1); /* readiness handshake */
    for (int64_t i = 0; i < a->rounds; i++) {
        int64_t tok = chan_recv(a->to_pong);
        chan_send(a->to_ping, tok + 1);
    }
    return NULL;
}

static int cmd_pingpong(int argc, char **argv) {
    int64_t rounds = parse_pos_or(argc, argv, 2, 100000);
    int64_t hops = rounds * 2;

    chan_t to_pong, to_ping;
    chan_init(&to_pong);
    chan_init(&to_ping);

    pp_args_t pargs = { &to_pong, &to_ping, rounds };
    pthread_t th;
    if (pthread_create(&th, NULL, pp_pong_thread, &pargs) != 0) {
        perror("pthread_create");
        return 1;
    }

    if (chan_recv(&to_ping) != -1) {
        fprintf(stderr, "bench_c pingpong FAIL: bad ready handshake\n");
        return 1;
    }

    int64_t t0 = now_ns();
    int64_t tok = 0;
    for (int64_t i = 0; i < rounds; i++) {
        chan_send(&to_pong, tok);
        int64_t rep = chan_recv(&to_ping);
        if (rep != tok + 1) {
            fprintf(stderr, "bench_c pingpong FAIL: expected %lld got %lld\n",
                    (long long)(tok + 1), (long long)rep);
            return 1;
        }
        tok = rep;
    }
    int64_t t1 = now_ns();
    pthread_join(th, NULL);
    chan_destroy(&to_pong);
    chan_destroy(&to_ping);

    int64_t dt_ns = t1 > t0 ? (t1 - t0) : 1;
    if (tok != rounds) {
        fprintf(stderr, "bench_c pingpong FAIL: checksum %lld != %lld\n",
                (long long)tok, (long long)rounds);
        return 1;
    }
    printf("RESULT workload=pingpong rounds=%lld hops=%lld elapsed_ns=%lld elapsed_ms=%.2f ns_per_hop=%.2f checksum=%lld\n",
           (long long)rounds, (long long)hops, (long long)dt_ns,
           (double)dt_ns / 1e6, (double)dt_ns / (double)hops, (long long)tok);
    return 0;
}

/* -------------------------------------------------------------------------
 * Workload 2: ring [N] [M]
 * ------------------------------------------------------------------------- */
typedef struct {
    chan_t *in_ch;
    chan_t *out_ch;
    int64_t revs;
} ring_node_args_t;

static void *ring_node_thread(void *arg) {
    ring_node_args_t *a = (ring_node_args_t *)arg;
    /* Readiness sync pass */
    int64_t init_tok = chan_recv(a->in_ch);
    chan_send(a->out_ch, init_tok);
    for (int64_t r = 0; r < a->revs; r++) {
        int64_t v = chan_recv(a->in_ch);
        chan_send(a->out_ch, v + 1);
    }
    return NULL;
}

static int cmd_ring(int argc, char **argv) {
    int n = (int)parse_pos_or(argc, argv, 2, 1000);
    int64_t m = parse_pos_or(argc, argv, 3, 100);
    int64_t hops = (int64_t)n * m;

    int64_t t_start = now_ns();
    chan_t *chs = (chan_t *)calloc((size_t)n, sizeof(chan_t));
    pthread_t *ths = (pthread_t *)calloc((size_t)n, sizeof(pthread_t));
    ring_node_args_t *rargs = (ring_node_args_t *)calloc((size_t)n, sizeof(ring_node_args_t));
    if (!chs || !ths || !rargs) {
        fprintf(stderr, "bench_c ring FAIL: OOM\n");
        return 1;
    }
    for (int i = 0; i < n; i++) chan_init(&chs[i]);

    pthread_attr_t attr;
    pthread_attr_init(&attr);
    pthread_attr_setstacksize(&attr, 128 * 1024);

    for (int i = 1; i < n; i++) {
        rargs[i].in_ch = &chs[i];
        rargs[i].out_ch = &chs[(i + 1) % n];
        rargs[i].revs = m;
        if (pthread_create(&ths[i], &attr, ring_node_thread, &rargs[i]) != 0) {
            perror("pthread_create ring");
            return 1;
        }
    }
    pthread_attr_destroy(&attr);

    /* Readiness sync pass */
    chan_send(&chs[1], 0);
    if (chan_recv(&chs[0]) != 0) {
        fprintf(stderr, "bench_c ring FAIL: bad sync\n");
        return 1;
    }

    int64_t t0 = now_ns();
    int64_t tok = 0;
    for (int64_t r = 0; r < m; r++) {
        chan_send(&chs[1], tok + 1);
        tok = chan_recv(&chs[0]);
    }
    int64_t t1 = now_ns();

    for (int i = 1; i < n; i++) pthread_join(ths[i], NULL);
    for (int i = 0; i < n; i++) chan_destroy(&chs[i]);
    free(chs);
    free(ths);
    free(rargs);

    int64_t dt_ns = t1 > t0 ? (t1 - t0) : 1;
    int64_t tot_ns = t1 > t_start ? (t1 - t_start) : 1;
    if (tok != hops) {
        fprintf(stderr, "bench_c ring FAIL: checksum %lld != %lld\n",
                (long long)tok, (long long)hops);
        return 1;
    }
    printf("RESULT workload=ring n=%d m=%lld hops=%lld elapsed_ns=%lld elapsed_ms=%.2f total_ms=%.2f ns_per_hop=%.2f checksum=%lld\n",
           n, (long long)m, (long long)hops, (long long)dt_ns,
           (double)dt_ns / 1e6, (double)tot_ns / 1e6,
           (double)dt_ns / (double)hops, (long long)tok);
    return 0;
}

/* -------------------------------------------------------------------------
 * Workload 3: fanout [N] (OS-thread limit default N=1000)
 * ------------------------------------------------------------------------- */
typedef struct {
    pthread_mutex_t mu;
    pthread_cond_t ready_cv;
    pthread_cond_t go_cv;
    pthread_cond_t done_cv;
    int64_t n;
    int64_t ready_cnt;
    int64_t done_cnt;
    int64_t sum;
    int go;
} fanout_state_t;

typedef struct {
    fanout_state_t *st;
    int64_t id;
} fanout_worker_arg_t;

static void *fanout_worker_thread(void *arg) {
    fanout_worker_arg_t *wa = (fanout_worker_arg_t *)arg;
    fanout_state_t *st = wa->st;
    int64_t id = wa->id;

    pthread_mutex_lock(&st->mu);
    st->ready_cnt++;
    if (st->ready_cnt == st->n) {
        pthread_cond_signal(&st->ready_cv);
    }
    while (!st->go) {
        pthread_cond_wait(&st->go_cv, &st->mu);
    }
    st->sum += id;
    st->done_cnt++;
    if (st->done_cnt == st->n) {
        pthread_cond_signal(&st->done_cv);
    }
    pthread_mutex_unlock(&st->mu);
    return NULL;
}

static int cmd_fanout(int argc, char **argv) {
    int64_t n = parse_pos_or(argc, argv, 2, 1000);
    int64_t expected = n * (n + 1) / 2;

    fanout_state_t st;
    memset(&st, 0, sizeof(st));
    pthread_mutex_init(&st.mu, NULL);
    pthread_cond_init(&st.ready_cv, NULL);
    pthread_cond_init(&st.go_cv, NULL);
    pthread_cond_init(&st.done_cv, NULL);
    st.n = n;

    pthread_t *ths = (pthread_t *)calloc((size_t)n, sizeof(pthread_t));
    fanout_worker_arg_t *wargs = (fanout_worker_arg_t *)calloc((size_t)n, sizeof(fanout_worker_arg_t));
    if (!ths || !wargs) {
        fprintf(stderr, "bench_c fanout FAIL: OOM\n");
        return 1;
    }

    pthread_attr_t attr;
    pthread_attr_init(&attr);
    pthread_attr_setstacksize(&attr, 128 * 1024);

    int64_t t0 = now_ns();
    for (int64_t i = 0; i < n; i++) {
        wargs[i].st = &st;
        wargs[i].id = i + 1;
        if (pthread_create(&ths[i], &attr, fanout_worker_thread, &wargs[i]) != 0) {
            perror("pthread_create fanout");
            return 1;
        }
    }
    pthread_attr_destroy(&attr);

    pthread_mutex_lock(&st.mu);
    while (st.ready_cnt < n) {
        pthread_cond_wait(&st.ready_cv, &st.mu);
    }
    st.go = 1;
    pthread_cond_broadcast(&st.go_cv);
    while (st.done_cnt < n) {
        pthread_cond_wait(&st.done_cv, &st.mu);
    }
    int64_t sum = st.sum;
    pthread_mutex_unlock(&st.mu);
    int64_t t1 = now_ns();

    for (int64_t i = 0; i < n; i++) pthread_join(ths[i], NULL);
    pthread_mutex_destroy(&st.mu);
    pthread_cond_destroy(&st.ready_cv);
    pthread_cond_destroy(&st.go_cv);
    pthread_cond_destroy(&st.done_cv);
    free(ths);
    free(wargs);

    int64_t dt_ns = t1 > t0 ? (t1 - t0) : 1;
    if (sum != expected) {
        fprintf(stderr, "bench_c fanout FAIL: checksum %lld != %lld\n",
                (long long)sum, (long long)expected);
        return 1;
    }
    printf("RESULT workload=fanout n=%lld elapsed_ns=%lld elapsed_ms=%.2f checksum=%lld\n",
           (long long)n, (long long)dt_ns, (double)dt_ns / 1e6, (long long)sum);
    return 0;
}

/* -------------------------------------------------------------------------
 * Workload 4: churn [N] [batch]
 * ------------------------------------------------------------------------- */
typedef struct {
    int64_t id;
    int64_t result;
} churn_arg_t;

static void *churn_worker_thread(void *arg) {
    churn_arg_t *a = (churn_arg_t *)arg;
    a->result = 3 * a->id + 7;
    return NULL;
}

static int cmd_churn(int argc, char **argv) {
    int64_t n = parse_pos_or(argc, argv, 2, 10000);
    int64_t batch = parse_pos_or(argc, argv, 3, 64);
    int64_t expected = 3 * n * (n - 1) / 2 + 7 * n;

    pthread_t *ths = (pthread_t *)calloc((size_t)batch, sizeof(pthread_t));
    churn_arg_t *cargs = (churn_arg_t *)calloc((size_t)batch, sizeof(churn_arg_t));
    if (!ths || !cargs) {
        fprintf(stderr, "bench_c churn FAIL: OOM\n");
        return 1;
    }

    pthread_attr_t attr;
    pthread_attr_init(&attr);
    pthread_attr_setstacksize(&attr, 128 * 1024);

    int64_t t0 = now_ns();
    int64_t acc = 0;
    for (int64_t done = 0; done < n; ) {
        int64_t k = n - done;
        if (k > batch) k = batch;
        for (int64_t j = 0; j < k; j++) {
            cargs[j].id = done + j;
            cargs[j].result = 0;
            if (pthread_create(&ths[j], &attr, churn_worker_thread, &cargs[j]) != 0) {
                perror("pthread_create churn");
                return 1;
            }
        }
        for (int64_t j = 0; j < k; j++) {
            pthread_join(ths[j], NULL);
            acc += cargs[j].result;
        }
        done += k;
    }
    int64_t t1 = now_ns();
    pthread_attr_destroy(&attr);
    free(ths);
    free(cargs);

    int64_t dt_ns = t1 > t0 ? (t1 - t0) : 1;
    if (acc != expected) {
        fprintf(stderr, "bench_c churn FAIL: checksum %lld != %lld\n",
                (long long)acc, (long long)expected);
        return 1;
    }
    printf("RESULT workload=churn n=%lld batch=%lld elapsed_ns=%lld elapsed_ms=%.2f us_per_actor=%.2f checksum=%lld\n",
           (long long)n, (long long)batch, (long long)dt_ns,
           (double)dt_ns / 1e6, (double)dt_ns / ((double)n * 1000.0), (long long)acc);
    return 0;
}

/* -------------------------------------------------------------------------
 * Workload 5: http_server [port] (4-worker SO_REUSEPORT epoll HTTP/1.1 KA)
 * ------------------------------------------------------------------------- */
#define HTTP_WORKERS 4
#define MAX_EVENTS 128
#define RBUF_CAP 8192

static const char RESP_200_KA[] =
    "HTTP/1.1 200 OK\r\n"
    "Content-Type: application/json\r\n"
    "Content-Length: 34\r\n"
    "Connection: keep-alive\r\n\r\n"
    "{\"ok\":true,\"service\":\"conc_bench\"}";

static const char RESP_200_CLOSE[] =
    "HTTP/1.1 200 OK\r\n"
    "Content-Type: application/json\r\n"
    "Content-Length: 34\r\n"
    "Connection: close\r\n\r\n"
    "{\"ok\":true,\"service\":\"conc_bench\"}";

static const char RESP_404_KA[] =
    "HTTP/1.1 404 Not Found\r\n"
    "Content-Type: text/plain\r\n"
    "Content-Length: 9\r\n"
    "Connection: keep-alive\r\n\r\n"
    "Not Found";

typedef struct {
    int fd;
    char rbuf[RBUF_CAP];
    size_t rlen;
    const char *wptr;
    size_t wrem;
    int want_out;
    int close_after_write;
} conn_t;

static int set_nonblock(int fd) {
    int flags = fcntl(fd, F_GETFL, 0);
    if (flags < 0) return -1;
    return fcntl(fd, F_SETFL, flags | O_NONBLOCK);
}

static int make_listener(int port, int *out_port) {
    int lfd = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (lfd < 0) return -1;
    int one = 1;
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
    setsockopt(lfd, SOL_SOCKET, SO_REUSEPORT, &one, sizeof(one));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons((uint16_t)port);
    if (bind(lfd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        close(lfd);
        return -1;
    }
    if (listen(lfd, 1024) < 0) {
        close(lfd);
        return -1;
    }
    if (out_port) {
        socklen_t alen = sizeof(addr);
        if (getsockname(lfd, (struct sockaddr *)&addr, &alen) < 0) {
            close(lfd);
            return -1;
        }
        *out_port = ntohs(addr.sin_port);
    }
    return lfd;
}

static void close_conn(int epfd, conn_t *c) {
    epoll_ctl(epfd, EPOLL_CTL_DEL, c->fd, NULL);
    close(c->fd);
    free(c);
}

static int has_connection_close(const char *hdr, size_t len) {
    const char *p = hdr;
    const char *end = hdr + len;
    while (p < end) {
        const char *eol = (const char *)memmem(p, (size_t)(end - p), "\r\n", 2);
        size_t llen = eol ? (size_t)(eol - p) : (size_t)(end - p);
        if (llen >= 11 && strncasecmp(p, "connection:", 11) == 0) {
            const char *v = p + 11;
            while (v < p + llen && (*v == ' ' || *v == '\t')) v++;
            if ((size_t)(p + llen - v) >= 5 && strncasecmp(v, "close", 5) == 0) {
                return 1;
            }
        }
        if (!eol) break;
        p = eol + 2;
    }
    return 0;
}

static int flush_write(int epfd, conn_t *c) {
    while (c->wrem > 0) {
        ssize_t n = send(c->fd, c->wptr, c->wrem, MSG_NOSIGNAL);
        if (n > 0) {
            c->wptr += n;
            c->wrem -= (size_t)n;
        } else if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            if (!c->want_out) {
                struct epoll_event ev;
                ev.events = EPOLLIN | EPOLLOUT | EPOLLRDHUP;
                ev.data.ptr = c;
                epoll_ctl(epfd, EPOLL_CTL_MOD, c->fd, &ev);
                c->want_out = 1;
            }
            return 0;
        } else {
            return -1;
        }
    }
    if (c->close_after_write) return -1;
    if (c->want_out) {
        struct epoll_event ev;
        ev.events = EPOLLIN | EPOLLRDHUP;
        ev.data.ptr = c;
        epoll_ctl(epfd, EPOLL_CTL_MOD, c->fd, &ev);
        c->want_out = 0;
    }
    return 1;
}

static void *epoll_worker(void *arg) {
    int lfd = *(int *)arg;
    int epfd = epoll_create1(EPOLL_CLOEXEC);
    if (epfd < 0) {
        perror("epoll_create1");
        return NULL;
    }
    struct epoll_event ev;
    ev.events = EPOLLIN;
    ev.data.ptr = NULL; /* sentinel for listener */
    epoll_ctl(epfd, EPOLL_CTL_ADD, lfd, &ev);

    struct epoll_event events[MAX_EVENTS];
    for (;;) {
        int nfds = epoll_wait(epfd, events, MAX_EVENTS, -1);
        if (nfds < 0) {
            if (errno == EINTR) continue;
            break;
        }
        for (int i = 0; i < nfds; i++) {
            if (events[i].data.ptr == NULL) {
                for (;;) {
                    int cfd = accept4(lfd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC);
                    if (cfd < 0) {
                        if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                        break;
                    }
                    int one = 1;
                    setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
                    conn_t *c = (conn_t *)calloc(1, sizeof(conn_t));
                    if (!c) {
                        close(cfd);
                        continue;
                    }
                    c->fd = cfd;
                    struct epoll_event cev;
                    cev.events = EPOLLIN | EPOLLRDHUP;
                    cev.data.ptr = c;
                    if (epoll_ctl(epfd, EPOLL_CTL_ADD, cfd, &cev) < 0) {
                        close(cfd);
                        free(c);
                    }
                }
            } else {
                conn_t *c = (conn_t *)events[i].data.ptr;
                uint32_t mask = events[i].events;
                if (mask & (EPOLLERR | EPOLLHUP)) {
                    close_conn(epfd, c);
                    continue;
                }
                if ((mask & EPOLLOUT) && c->wrem > 0) {
                    int fr = flush_write(epfd, c);
                    if (fr < 0) {
                        close_conn(epfd, c);
                        continue;
                    }
                    if (fr == 0) continue;
                }
                if (mask & EPOLLIN) {
                    int dead = 0;
                    for (;;) {
                        if (c->rlen >= RBUF_CAP) {
                            dead = 1;
                            break;
                        }
                        ssize_t nr = recv(c->fd, c->rbuf + c->rlen, RBUF_CAP - c->rlen, 0);
                        if (nr > 0) {
                            c->rlen += (size_t)nr;
                        } else if (nr == 0) {
                            dead = 1;
                            break;
                        } else {
                            if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                            dead = 1;
                            break;
                        }
                    }
                    if (dead && c->rlen == 0) {
                        close_conn(epfd, c);
                        continue;
                    }
                    while (c->wrem == 0) {
                        char *sep = (char *)memmem(c->rbuf, c->rlen, "\r\n\r\n", 4);
                        if (!sep) break;
                        size_t req_len = (size_t)(sep - c->rbuf) + 4;
                        int want_close = has_connection_close(c->rbuf, req_len);
                        int is_bench = (req_len >= 19 && memcmp(c->rbuf, "GET /bench HTTP/1.1", 19) == 0);
                        if (is_bench) {
                            if (want_close) {
                                c->wptr = RESP_200_CLOSE;
                                c->wrem = sizeof(RESP_200_CLOSE) - 1;
                                c->close_after_write = 1;
                            } else {
                                c->wptr = RESP_200_KA;
                                c->wrem = sizeof(RESP_200_KA) - 1;
                            }
                        } else {
                            c->wptr = RESP_404_KA;
                            c->wrem = sizeof(RESP_404_KA) - 1;
                            c->close_after_write = want_close;
                        }
                        size_t rem = c->rlen - req_len;
                        if (rem > 0) memmove(c->rbuf, c->rbuf + req_len, rem);
                        c->rlen = rem;
                        int fr = flush_write(epfd, c);
                        if (fr < 0) {
                            dead = 1;
                            break;
                        }
                        if (fr == 0) break;
                    }
                    if (dead) {
                        close_conn(epfd, c);
                    }
                }
            }
        }
    }
    close(epfd);
    return NULL;
}

static int cmd_http_server(int argc, char **argv) {
    signal(SIGPIPE, SIG_IGN);
    int port = (int)parse_nonneg_or(argc, argv, 2, 0);
    int bound_port = 0;
    int lfds[HTTP_WORKERS];

    lfds[0] = make_listener(port, &bound_port);
    if (lfds[0] < 0) {
        perror("make_listener 0");
        return 1;
    }
    for (int i = 1; i < HTTP_WORKERS; i++) {
        lfds[i] = make_listener(bound_port, NULL);
        if (lfds[i] < 0) {
            perror("make_listener");
            return 1;
        }
    }
    (void)set_nonblock;

    pthread_t ths[HTTP_WORKERS];
    for (int i = 1; i < HTTP_WORKERS; i++) {
        if (pthread_create(&ths[i], NULL, epoll_worker, &lfds[i]) != 0) {
            perror("pthread_create epoll_worker");
            return 1;
        }
    }
    printf("READY %d\n", bound_port);
    fflush(stdout);
    epoll_worker(&lfds[0]);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: bench_c <pingpong|ring|fanout|churn|http_server> [args...]\n");
        return 2;
    }
    if (strcmp(argv[1], "pingpong") == 0) return cmd_pingpong(argc, argv);
    if (strcmp(argv[1], "ring") == 0) return cmd_ring(argc, argv);
    if (strcmp(argv[1], "fanout") == 0) return cmd_fanout(argc, argv);
    if (strcmp(argv[1], "churn") == 0) return cmd_churn(argc, argv);
    if (strcmp(argv[1], "http_server") == 0) return cmd_http_server(argc, argv);
    fprintf(stderr, "Usage: bench_c <pingpong|ring|fanout|churn|http_server> [args...]\n");
    return 2;
}
