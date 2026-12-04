#ifndef ALIEN_ML_RT_DIST_H
#define ALIEN_ML_RT_DIST_H

#include "rt_common.h"
#include <arpa/inet.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>

#define RT_MAX_DIST_GROUPS 16
#define RT_DIST_MAGIC "AMLDIST1"
#define RT_DIST_MAX_WORLD 256

/* -------------------------------------------------------------------------
 * Minimal Dynamic NCCL ABI (zero NCCL SDK header dependency)
 * ------------------------------------------------------------------------- */

typedef struct {
    void *dl_handle;
    bool loaded;
    ncclResult_t (*ncclGetUniqueId)(ncclUniqueId *uniqueId);
    ncclResult_t (*ncclCommInitRank)(ncclComm_t *comm, int nranks, ncclUniqueId commId, int rank);
    ncclResult_t (*ncclAllReduce)(const void *sendbuff, void *recvbuff, size_t count,
                                  ncclDataType_t datatype, ncclRedOp_t op, ncclComm_t comm, CUstream stream);
    ncclResult_t (*ncclAllGather)(const void *sendbuff, void *recvbuff, size_t sendcount,
                                  ncclDataType_t datatype, ncclComm_t comm, CUstream stream);
    ncclResult_t (*ncclReduceScatter)(const void *sendbuff, void *recvbuff, size_t recvcount,
                                      ncclDataType_t datatype, ncclRedOp_t op, ncclComm_t comm, CUstream stream);
    ncclResult_t (*ncclBroadcast)(const void *sendbuff, void *recvbuff, size_t count,
                                  ncclDataType_t datatype, int root, ncclComm_t comm, CUstream stream);
    ncclResult_t (*ncclCommDestroy)(ncclComm_t comm);
    /* Optional NCCL 2.7+ P2P symbols for AllToAll / AllToAllv */
    ncclResult_t (*ncclGroupStart)(void);
    ncclResult_t (*ncclGroupEnd)(void);
    ncclResult_t (*ncclSend)(const void *sendbuff, size_t count, ncclDataType_t datatype,
                             int peer, ncclComm_t comm, CUstream stream);
    ncclResult_t (*ncclRecv)(void *recvbuff, size_t count, ncclDataType_t datatype,
                             int peer, ncclComm_t comm, CUstream stream);
} RtNcclApi;

static RtNcclApi g_nccl;

static bool rt_nccl_load_sym(void *h, const char *name, void *dst) {
    void *sym = dlsym(h, name);
    if (!sym) return false;
    memcpy(dst, &sym, sizeof(sym));
    return true;
}

static bool rt_nccl_load(char *errbuf, size_t errsz) {
    if (g_nccl.loaded) return true;
    const char *lib_path = "libnccl.so.2";
    const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK");
    const char *mock_lib = getenv("ALIEN_ML_NCCL_LIB");
    if (allow_mock && strcmp(allow_mock, "1") == 0 && mock_lib && mock_lib[0] != '\0') {
        lib_path = mock_lib;
        fprintf(stderr, "[alien-ml-rt] WARNING: loading mock/override NCCL library: %s\n", lib_path);
    }
    void *h = dlopen(lib_path, RTLD_NOW | RTLD_LOCAL);
    if (!h) {
        snprintf(errbuf, errsz, "dlopen(%s) failed: %s", lib_path, dlerror());
        return false;
    }
    g_nccl.dl_handle = h;
    bool ok = true;
    ok = ok && rt_nccl_load_sym(h, "ncclGetUniqueId", &g_nccl.ncclGetUniqueId);
    ok = ok && rt_nccl_load_sym(h, "ncclCommInitRank", &g_nccl.ncclCommInitRank);
    ok = ok && rt_nccl_load_sym(h, "ncclAllReduce", &g_nccl.ncclAllReduce);
    ok = ok && rt_nccl_load_sym(h, "ncclAllGather", &g_nccl.ncclAllGather);
    ok = ok && rt_nccl_load_sym(h, "ncclReduceScatter", &g_nccl.ncclReduceScatter);
    ok = ok && rt_nccl_load_sym(h, "ncclBroadcast", &g_nccl.ncclBroadcast);
    ok = ok && rt_nccl_load_sym(h, "ncclCommDestroy", &g_nccl.ncclCommDestroy);
    /* Optional P2P symbols (non-fatal if absent in minimal mock NCCL). */
    (void)rt_nccl_load_sym(h, "ncclGroupStart", &g_nccl.ncclGroupStart);
    (void)rt_nccl_load_sym(h, "ncclGroupEnd", &g_nccl.ncclGroupEnd);
    (void)rt_nccl_load_sym(h, "ncclSend", &g_nccl.ncclSend);
    (void)rt_nccl_load_sym(h, "ncclRecv", &g_nccl.ncclRecv);
    if (!ok) {
        dlclose(h);
        memset(&g_nccl, 0, sizeof(g_nccl));
        snprintf(errbuf, errsz, "missing required NCCL symbols in %s", lib_path);
        return false;
    }
    g_nccl.loaded = true;
    return true;
}

static bool rt_dtype_to_nccl(RtDtype dt, ncclDataType_t *out) {
    switch (dt) {
        case DT_F32:  *out = ncclFloat32; return true;
        case DT_F64:  *out = ncclFloat64; return true;
        case DT_I32:  *out = ncclInt32; return true;
        case DT_U32:  *out = ncclUint32; return true;
        case DT_I64:  *out = ncclInt64; return true;
        case DT_U64:  *out = ncclUint64; return true;
        case DT_F16:  *out = ncclFloat16; return true;
        case DT_BF16: *out = ncclBfloat16; return true;
        case DT_U8:   *out = ncclUint8; return true;
        default: return false;
    }
}

/* -------------------------------------------------------------------------
 * Process Group State
 * ------------------------------------------------------------------------- */

typedef struct {
    bool active;
    bool aborted;
    bool is_nccl;
    int pg_id;
    int rank;
    int world_size;
    int timeout_ms;
    char auth_token[128];
    int send_fd;
    int recv_fd;
    ncclComm_t nccl_comm;
} RtDistGroup;

/* Owned by the daemon's serial request loop. Worker threads never access group state. */
static RtDistGroup g_dist_groups[RT_MAX_DIST_GROUPS];

typedef struct {
    char magic[8];
    int32_t pg_id;
    int32_t rank;
    int32_t ring_port;
    char auth_token[128];
} DistHello;

typedef struct {
    int32_t pg_id;
    int32_t op_code; /* 1=allreduce, 2=allgather, 3=reducescatter, 4=broadcast, 5=barrier */
    int64_t seq_num;
    int64_t meta1;   /* numel */
    int32_t meta2;   /* dtype */
    int32_t meta3;   /* red_op or src_rank */
} DistPreflight;

/* -------------------------------------------------------------------------
 * Bounded-Timeout TCP & Ring Helpers
 * ------------------------------------------------------------------------- */

static int64_t dist_now_ms(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000LL + (int64_t)(ts.tv_nsec / 1000000LL);
}

static void dist_set_nonblock(int fd, bool nb) {
    int flags = fcntl(fd, F_GETFL, 0);
    if (flags < 0) return;
    if (nb) flags |= O_NONBLOCK;
    else flags &= ~O_NONBLOCK;
    (void)fcntl(fd, F_SETFL, flags);
}

static void dist_set_nodelay(int fd) {
    int one = 1;
    (void)setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
}

static bool dist_ct_eq(const char *a, const char *b, size_t n) {
    uint8_t diff = 0;
    for (size_t i = 0; i < n; ++i) {
        diff |= (uint8_t)a[i] ^ (uint8_t)b[i];
    }
    return diff == 0;
}

static bool dist_send_exact(int fd, const void *buf, size_t len, int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    const uint8_t *p = (const uint8_t *)buf;
    size_t off = 0;
    while (off < len) {
        int64_t rem = deadline - dist_now_ms();
        if (rem <= 0) {
            if (timed_out) *timed_out = true;
            return false;
        }
        struct pollfd pfd;
        pfd.fd = fd;
        pfd.events = POLLOUT;
        pfd.revents = 0;
        int pr = poll(&pfd, 1, (int)(rem > INT_MAX ? INT_MAX : rem));
        if (pr < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (pr == 0) {
            if (timed_out) *timed_out = true;
            return false;
        }
        if (pfd.revents & (POLLERR | POLLHUP | POLLNVAL)) return false;
        ssize_t n = send(fd, p + off, len - off, MSG_NOSIGNAL);
        if (n < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            return false;
        }
        if (n == 0) return false;
        off += (size_t)n;
    }
    return true;
}

static bool dist_recv_exact(int fd, void *buf, size_t len, int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    uint8_t *p = (uint8_t *)buf;
    size_t off = 0;
    while (off < len) {
        int64_t rem = deadline - dist_now_ms();
        if (rem <= 0) {
            if (timed_out) *timed_out = true;
            return false;
        }
        struct pollfd pfd;
        pfd.fd = fd;
        pfd.events = POLLIN;
        pfd.revents = 0;
        int pr = poll(&pfd, 1, (int)(rem > INT_MAX ? INT_MAX : rem));
        if (pr < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (pr == 0) {
            if (timed_out) *timed_out = true;
            return false;
        }
        ssize_t n = recv(fd, p + off, len - off, 0);
        if (n < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            return false;
        }
        if (n == 0) return false; /* EOF */
        off += (size_t)n;
    }
    return true;
}

/* Simultaneous non-blocking send + recv over ring sockets (deadlock-free for any W >= 2 and any size) */
static bool dist_ring_sendrecv(int send_fd, const void *sbuf, size_t slen,
                               int recv_fd, void *rbuf, size_t rlen,
                               int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    const uint8_t *sp = (const uint8_t *)sbuf;
    uint8_t *rp = (uint8_t *)rbuf;
    size_t soff = 0, roff = 0;

    while (soff < slen || roff < rlen) {
        int64_t rem = deadline - dist_now_ms();
        if (rem <= 0) {
            if (timed_out) *timed_out = true;
            return false;
        }
        struct pollfd pfds[2];
        int nfds = 0;
        int sidx = -1, ridx = -1;
        if (soff < slen) {
            sidx = nfds++;
            pfds[sidx].fd = send_fd;
            pfds[sidx].events = POLLOUT;
            pfds[sidx].revents = 0;
        }
        if (roff < rlen) {
            ridx = nfds++;
            pfds[ridx].fd = recv_fd;
            pfds[ridx].events = POLLIN;
            pfds[ridx].revents = 0;
        }
        int pr = poll(pfds, (nfds_t)nfds, (int)(rem > INT_MAX ? INT_MAX : rem));
        if (pr < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (pr == 0) {
            if (timed_out) *timed_out = true;
            return false;
        }
        if (sidx >= 0 && (pfds[sidx].revents & (POLLOUT | POLLERR | POLLHUP | POLLNVAL))) {
            if (pfds[sidx].revents & (POLLERR | POLLHUP | POLLNVAL)) return false;
            ssize_t n = send(send_fd, sp + soff, slen - soff, MSG_NOSIGNAL | MSG_DONTWAIT);
            if (n < 0) {
                if (errno != EINTR && errno != EAGAIN && errno != EWOULDBLOCK) return false;
            } else if (n == 0) {
                return false;
            } else {
                soff += (size_t)n;
            }
        }
        if (ridx >= 0 && (pfds[ridx].revents & (POLLIN | POLLERR | POLLHUP | POLLNVAL))) {
            ssize_t n = recv(recv_fd, rp + roff, rlen - roff, MSG_DONTWAIT);
            if (n < 0) {
                if (errno != EINTR && errno != EAGAIN && errno != EWOULDBLOCK) return false;
            } else if (n == 0) {
                return false;
            } else {
                roff += (size_t)n;
            }
        }
    }
    return true;
}

static int dist_listen_tcp(const char *host, int port, int *out_port, char *errbuf, size_t errsz) {
    int fd = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) {
        snprintf(errbuf, errsz, "socket failed: %s", strerror(errno));
        return -1;
    }
    int one = 1;
    (void)setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons((uint16_t)port);
    if (!host || strcmp(host, "0.0.0.0") == 0) {
        addr.sin_addr.s_addr = htonl(INADDR_ANY);
    } else if (strcmp(host, "localhost") == 0) {
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    } else if (inet_pton(AF_INET, host, &addr.sin_addr) != 1) {
        close(fd);
        snprintf(errbuf, errsz, "invalid IPv4 host: %s", host);
        return -1;
    }

    if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
        snprintf(errbuf, errsz, "bind(%s:%d) failed: %s", host ? host : "0.0.0.0", port, strerror(errno));
        close(fd);
        return -1;
    }
    if (listen(fd, RT_DIST_MAX_WORLD) != 0) {
        snprintf(errbuf, errsz, "listen failed: %s", strerror(errno));
        close(fd);
        return -1;
    }
    if (out_port) {
        socklen_t alen = sizeof(addr);
        if (getsockname(fd, (struct sockaddr *)&addr, &alen) != 0) {
            snprintf(errbuf, errsz, "getsockname failed: %s", strerror(errno));
            close(fd);
            return -1;
        }
        *out_port = (int)ntohs(addr.sin_port);
    }
    return fd;
}

static int dist_accept_timeout(int listen_fd, int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    for (;;) {
        int64_t rem = deadline - dist_now_ms();
        if (rem <= 0) {
            if (timed_out) *timed_out = true;
            return -1;
        }
        struct pollfd pfd;
        pfd.fd = listen_fd;
        pfd.events = POLLIN;
        pfd.revents = 0;
        int pr = poll(&pfd, 1, (int)(rem > INT_MAX ? INT_MAX : rem));
        if (pr < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (pr == 0) {
            if (timed_out) *timed_out = true;
            return -1;
        }
        int cfd = accept4(listen_fd, NULL, NULL, SOCK_CLOEXEC);
        if (cfd < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            return -1;
        }
        return cfd;
    }
}

static int dist_connect_retry(const char *host, int port, int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons((uint16_t)port);
    if (!host || strcmp(host, "localhost") == 0) {
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    } else if (inet_pton(AF_INET, host, &addr.sin_addr) != 1) {
        return -1;
    }

    for (;;) {
        int64_t rem = deadline - dist_now_ms();
        if (rem <= 0) {
            if (timed_out) *timed_out = true;
            return -1;
        }
        int fd = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
        if (fd < 0) return -1;
        int r = connect(fd, (struct sockaddr *)&addr, sizeof(addr));
        if (r == 0) {
            dist_set_nonblock(fd, false);
            return fd;
        }
        if (errno == EINPROGRESS) {
            struct pollfd pfd;
            pfd.fd = fd;
            pfd.events = POLLOUT;
            pfd.revents = 0;
            int pr = poll(&pfd, 1, (int)(rem > INT_MAX ? INT_MAX : rem));
            if (pr > 0) {
                int so_err = 0;
                socklen_t slen = sizeof(so_err);
                if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &so_err, &slen) == 0 && so_err == 0) {
                    dist_set_nonblock(fd, false);
                    return fd;
                }
            } else if (pr == 0) {
                close(fd);
                if (timed_out) *timed_out = true;
                return -1;
            }
        }
        close(fd);
        rem = deadline - dist_now_ms();
        if (rem <= 0) {
            if (timed_out) *timed_out = true;
            return -1;
        }
        struct timespec sl;
        int sleep_ms = (rem < 20) ? (int)rem : 20;
        sl.tv_sec = 0;
        sl.tv_nsec = (long)sleep_ms * 1000000L;
        nanosleep(&sl, NULL);
    }
}

static inline int64_t dist_chunk_start(int64_t N, int r, int W) {
    int64_t q = N / (int64_t)W;
    int64_t rem = N % (int64_t)W;
    return (int64_t)r * q + ((int64_t)r * rem) / (int64_t)W;
}

static inline int64_t dist_chunk_end(int64_t N, int r, int W) {
    int64_t q = N / (int64_t)W;
    int64_t rem = N % (int64_t)W;
    return (int64_t)(r + 1) * q + ((int64_t)(r + 1) * rem) / (int64_t)W;
}

/* -------------------------------------------------------------------------
 * Reduction Helpers (Host Buffer)
 * ------------------------------------------------------------------------- */

static void dist_reduce_inplace(void *dst, const void *src, int64_t n, RtDtype dt, int red_op) {
    /* red_op: 0=sum, 1=mean (accumulates as sum), 2=max */
    if (n <= 0) return;
    if (dt == DT_F32) {
        float *d = (float *)dst;
        const float *s = (const float *)src;
        if (red_op == 2) {
            for (int64_t i = 0; i < n; ++i) d[i] = rt_max_f32(d[i], s[i]);
        } else {
            for (int64_t i = 0; i < n; ++i) d[i] += s[i];
        }
    } else if (dt == DT_F64) {
        double *d = (double *)dst;
        const double *s = (const double *)src;
        if (red_op == 2) {
            for (int64_t i = 0; i < n; ++i) d[i] = rt_max_f64(d[i], s[i]);
        } else {
            for (int64_t i = 0; i < n; ++i) d[i] += s[i];
        }
    } else if (dt == DT_I32) {
        int32_t *d = (int32_t *)dst;
        const int32_t *s = (const int32_t *)src;
        if (red_op == 2) {
            for (int64_t i = 0; i < n; ++i) if (s[i] > d[i]) d[i] = s[i];
        } else {
            for (int64_t i = 0; i < n; ++i) d[i] = (int32_t)((uint32_t)d[i] + (uint32_t)s[i]);
        }
    } else if (dt == DT_I64) {
        int64_t *d = (int64_t *)dst;
        const int64_t *s = (const int64_t *)src;
        if (red_op == 2) {
            for (int64_t i = 0; i < n; ++i) if (s[i] > d[i]) d[i] = s[i];
        } else {
            for (int64_t i = 0; i < n; ++i) d[i] = (int64_t)((uint64_t)d[i] + (uint64_t)s[i]);
        }
    } else if (dt == DT_F16) {
        uint16_t *d = (uint16_t *)dst;
        const uint16_t *s = (const uint16_t *)src;
        if (red_op == 2) {
            for (int64_t i = 0; i < n; ++i) {
                d[i] = rt_f32_to_f16(rt_max_f32(rt_f16_to_f32(d[i]), rt_f16_to_f32(s[i])));
            }
        } else {
            for (int64_t i = 0; i < n; ++i) {
                float dv = rt_f16_to_f32(d[i]);
                float sv = rt_f16_to_f32(s[i]);
                d[i] = rt_f32_to_f16(dv + sv);
            }
        }
    } else if (dt == DT_BF16) {
        uint16_t *d = (uint16_t *)dst;
        const uint16_t *s = (const uint16_t *)src;
        if (red_op == 2) {
            for (int64_t i = 0; i < n; ++i) {
                d[i] = rt_f32_to_bf16(rt_max_f32(rt_bf16_to_f32(d[i]), rt_bf16_to_f32(s[i])));
            }
        } else {
            for (int64_t i = 0; i < n; ++i) {
                float dv = rt_bf16_to_f32(d[i]);
                float sv = rt_bf16_to_f32(s[i]);
                d[i] = rt_f32_to_bf16(dv + sv);
            }
        }
    }
}

static void dist_lowp_to_f32(const void *src, float *dst, int64_t n, RtDtype dt) {
    const uint16_t *s = (const uint16_t *)src;
    if (dt == DT_F16) {
        for (int64_t i = 0; i < n; ++i) dst[i] = rt_f16_to_f32(s[i]);
    } else {
        for (int64_t i = 0; i < n; ++i) dst[i] = rt_bf16_to_f32(s[i]);
    }
}

static void dist_f32_to_lowp(const float *src, void *dst, int64_t n, RtDtype dt, int div_w) {
    uint16_t *d = (uint16_t *)dst;
    float denom = (div_w > 1) ? (float)div_w : 1.0f;
    if (dt == DT_F16) {
        for (int64_t i = 0; i < n; ++i) {
            float v = (div_w > 1) ? (src[i] / denom) : src[i];
            d[i] = rt_f32_to_f16(v);
        }
    } else {
        for (int64_t i = 0; i < n; ++i) {
            float v = (div_w > 1) ? (src[i] / denom) : src[i];
            d[i] = rt_f32_to_bf16(v);
        }
    }
}

static void dist_scale_mean_inplace(void *dst, int64_t n, RtDtype dt, int W) {
    if (n <= 0 || W <= 1) return;
    if (dt == DT_F32) {
        float *d = (float *)dst;
        float denom = (float)W;
        for (int64_t i = 0; i < n; ++i) d[i] /= denom;
    } else if (dt == DT_F64) {
        double *d = (double *)dst;
        double denom = (double)W;
        for (int64_t i = 0; i < n; ++i) d[i] /= denom;
    } else if (dt == DT_I32) {
        int32_t *d = (int32_t *)dst;
        for (int64_t i = 0; i < n; ++i) d[i] /= (int32_t)W;
    } else if (dt == DT_I64) {
        int64_t *d = (int64_t *)dst;
        for (int64_t i = 0; i < n; ++i) d[i] /= (int64_t)W;
    } else if (dt == DT_F16) {
        uint16_t *d = (uint16_t *)dst;
        float denom = (float)W;
        for (int64_t i = 0; i < n; ++i) {
            d[i] = rt_f32_to_f16(rt_f16_to_f32(d[i]) / denom);
        }
    } else if (dt == DT_BF16) {
        uint16_t *d = (uint16_t *)dst;
        float denom = (float)W;
        for (int64_t i = 0; i < n; ++i) {
            d[i] = rt_f32_to_bf16(rt_bf16_to_f32(d[i]) / denom);
        }
    }
}

/* -------------------------------------------------------------------------
 * Preflight Schedule Verification over Ring
 * ------------------------------------------------------------------------- */

/* Marks a process group aborted and closes ring sockets immediately so peer
 * ranks observe EOF instead of stalling or reading later protocol frames as data. */
static void rt_dist_abort_group(RtDistGroup *pg) {
    if (!pg) return;
    pg->aborted = true;
    if (pg->send_fd >= 0) { close(pg->send_fd); pg->send_fd = -1; }
    if (pg->recv_fd >= 0) { close(pg->recv_fd); pg->recv_fd = -1; }
}

static bool dist_preflight_ring(RtDistGroup *pg, const DistPreflight *local,
                                bool check_meta1, int64_t *out_numels, int64_t deadline,
                                char *errcode, char *errbuf, size_t errsz) {
    if (out_numels) out_numels[pg->rank] = local->meta1;
    if (pg->world_size <= 1) return true;

    DistPreflight send_pf = *local;
    DistPreflight recv_pf;
    for (int s = 0; s < pg->world_size - 1; ++s) {
        bool timed_out = false;
        if (!dist_ring_sendrecv(pg->send_fd, &send_pf, sizeof(send_pf),
                                pg->recv_fd, &recv_pf, sizeof(recv_pf),
                                deadline, &timed_out)) {
            rt_dist_abort_group(pg);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED");
            snprintf(errbuf, errsz, timed_out ? "preflight timed out" : "peer closed during preflight");
            return false;
        }
        if (recv_pf.pg_id != local->pg_id ||
            recv_pf.seq_num != local->seq_num ||
            recv_pf.op_code != local->op_code ||
            recv_pf.meta2 != local->meta2 ||
            recv_pf.meta3 != local->meta3 ||
            recv_pf.meta1 < 0 ||
            (check_meta1 && recv_pf.meta1 != local->meta1)) {
            rt_dist_abort_group(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "collective schedule mismatch (seq=%" PRId64 " vs %" PRId64 ", op=%d vs %d)",
                     local->seq_num, recv_pf.seq_num, local->op_code, recv_pf.op_code);
            return false;
        }
        if (out_numels) {
            int src_r = (pg->rank - 1 - s + pg->world_size * 2) % pg->world_size;
            out_numels[src_r] = recv_pf.meta1;
        }
        send_pf = recv_pf;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * Slot <-> Host Buffer Copy Helpers
 * ------------------------------------------------------------------------- */

static bool dist_slot_to_host(RtState *st, const RtSlot *s, void *dst, size_t nbytes,
                              char *errcode, char *errbuf, size_t errsz) {
    if (s->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_SESSION_POISONED");
        snprintf(errbuf, errsz, "cuStreamSynchronize failed before dist read");
        return false;
    }
    if (nbytes == 0) return true;
    if (s->is_cuda) {
        if (st->cu.cuMemcpyDtoH_v2(dst, s->dev_ptr, nbytes) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuMemcpyDtoH_v2 failed");
            return false;
        }
    } else {
        memcpy(dst, s->host_ptr, nbytes);
    }
    return true;
}

static bool dist_host_to_slot(RtState *st, RtSlot *s, const void *src, size_t nbytes,
                              char *errcode, char *errbuf, size_t errsz) {
    if (nbytes == 0) return true;
    if (s->is_cuda) {
        if (st->cu.cuMemcpyHtoD_v2(s->dev_ptr, src, nbytes) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuMemcpyHtoD_v2 failed");
            return false;
        }
    } else {
        memcpy(s->host_ptr, src, nbytes);
    }
    return true;
}

/* -------------------------------------------------------------------------
 * Process Group Lifecycle: INIT / DESTROY / CLEANUP
 * ------------------------------------------------------------------------- */

static void rt_dist_close_group(RtDistGroup *pg) {
    if (!pg->active) return;
    if (pg->send_fd >= 0) { close(pg->send_fd); pg->send_fd = -1; }
    if (pg->recv_fd >= 0) { close(pg->recv_fd); pg->recv_fd = -1; }
    if (pg->is_nccl && pg->nccl_comm && g_nccl.loaded && g_nccl.ncclCommDestroy) {
        (void)g_nccl.ncclCommDestroy(pg->nccl_comm);
        pg->nccl_comm = NULL;
    }
    pg->active = false;
    pg->aborted = false;
}

static void rt_dist_cleanup_all(RtState *st) {
    (void)st;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dist_groups[i].active) rt_dist_close_group(&g_dist_groups[i]);
    }
}

static RtDistGroup *rt_dist_get_group(int pg_id, char *errcode, char *errbuf, size_t errsz) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS || !g_dist_groups[pg_id].active) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid or inactive pg_id %d", pg_id);
        return NULL;
    }
    RtDistGroup *pg = &g_dist_groups[pg_id];
    if (pg->aborted) {
        strcpy(errcode, "ERR_DIST_GROUP_ABORTED");
        snprintf(errbuf, errsz, "process group %d is aborted", pg_id);
        return NULL;
    }
    return pg;
}

static bool rt_dist_init(RtState *st, int pg_id, int rank, int world_size,
                         const char *backend, const char *master_host, int master_port,
                         const char *auth_token, int timeout_ms,
                         char *errcode, char *errbuf, size_t errsz) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "pg_id out of range 0..%d", RT_MAX_DIST_GROUPS - 1);
        return false;
    }
    if (g_dist_groups[pg_id].active) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "pg_id %d already active", pg_id);
        return false;
    }
    if (world_size < 1 || world_size > RT_DIST_MAX_WORLD || rank < 0 || rank >= world_size) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid rank/world_size (%d/%d)", rank, world_size);
        return false;
    }
    if (!auth_token || auth_token[0] == '\0' || strlen(auth_token) >= sizeof(g_dist_groups[pg_id].auth_token)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "auth_token must be 1..%zu bytes", sizeof(g_dist_groups[pg_id].auth_token) - 1);
        return false;
    }
    if (world_size > 1 && (master_port < 1 || master_port > 65535)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid master_port %d (must be 1..65535)", master_port);
        return false;
    }
    if (timeout_ms <= 0) timeout_ms = 5000;
    int64_t deadline = dist_now_ms() + (int64_t)timeout_ms;

    bool is_nccl = false;
    if (strcmp(backend, "nccl") == 0) is_nccl = true;
    else if (strcmp(backend, "tcp") != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unknown dist backend: %s", backend);
        return false;
    }
    if (is_nccl && (!st || !st->is_cuda)) {
        const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK");
        if (!allow_mock || strcmp(allow_mock, "1") != 0) {
            strcpy(errcode, "ERR_NO_CUDA");
            snprintf(errbuf, errsz, "nccl transport requires --backend cuda");
            return false;
        }
    }

    RtDistGroup *pg = &g_dist_groups[pg_id];
    memset(pg, 0, sizeof(*pg));
    pg->pg_id = pg_id;
    pg->rank = rank;
    pg->world_size = world_size;
    pg->timeout_ms = timeout_ms;
    pg->is_nccl = is_nccl;
    pg->send_fd = -1;
    pg->recv_fd = -1;
    memcpy(pg->auth_token, auth_token, strlen(auth_token));

    if (is_nccl) {
        if (!rt_nccl_load(errbuf, errsz)) {
            strcpy(errcode, "ERR_DIST_NCCL");
            return false;
        }
        ncclUniqueId uid;
        memset(&uid, 0, sizeof(uid));
        if (rank == 0) {
            if (g_nccl.ncclGetUniqueId(&uid) != ncclSuccess) {
                strcpy(errcode, "ERR_DIST_NCCL");
                snprintf(errbuf, errsz, "ncclGetUniqueId failed");
                return false;
            }
        }
        if (world_size > 1) {
            if (rank == 0) {
                int boot_fd = dist_listen_tcp(master_host, master_port, NULL, errbuf, errsz);
                if (boot_fd < 0) {
                    strcpy(errcode, "ERR_IO");
                    return false;
                }
                int peer_fds[RT_DIST_MAX_WORLD];
                bool seen[RT_DIST_MAX_WORLD];
                for (int i = 0; i < world_size; ++i) { peer_fds[i] = -1; seen[i] = false; }
                seen[0] = true;
                bool boot_ok = true;
                for (int c = 0; c < world_size - 1; ++c) {
                    bool timed_out = false;
                    int cfd = dist_accept_timeout(boot_fd, deadline, &timed_out);
                    if (cfd < 0) {
                        strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                        snprintf(errbuf, errsz, "nccl bootstrap accept failed");
                        boot_ok = false;
                        break;
                    }
                    DistHello h;
                    if (!dist_recv_exact(cfd, &h, sizeof(h), deadline, &timed_out)) {
                        close(cfd);
                        strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                        snprintf(errbuf, errsz, "nccl bootstrap recv hello failed");
                        boot_ok = false;
                        break;
                    }
                    if (memcmp(h.magic, RT_DIST_MAGIC, 8) != 0 ||
                        h.pg_id != pg_id ||
                        h.rank <= 0 || h.rank >= world_size ||
                        seen[h.rank] ||
                        !dist_ct_eq(h.auth_token, pg->auth_token, sizeof(h.auth_token))) {
                        uint8_t reject = 0;
                        int64_t rdl = dist_now_ms() + 500;
                        (void)dist_send_exact(cfd, &reject, 1, rdl, NULL);
                        close(cfd);
                        strcpy(errcode, "ERR_DIST_AUTH");
                        snprintf(errbuf, errsz, "nccl bootstrap auth/rank/pg_id verification failed");
                        boot_ok = false;
                        break;
                    }
                    seen[h.rank] = true;
                    peer_fds[h.rank] = cfd;
                }
                close(boot_fd);
                if (boot_ok) {
                    uint8_t ok_byte = 1;
                    for (int r = 1; r < world_size; ++r) {
                        bool timed_out = false;
                        if (!dist_send_exact(peer_fds[r], &ok_byte, 1, deadline, &timed_out) ||
                            !dist_send_exact(peer_fds[r], &uid, sizeof(uid), deadline, &timed_out)) {
                            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                            snprintf(errbuf, errsz, "nccl bootstrap send uid failed");
                            boot_ok = false;
                            break;
                        }
                    }
                }
                for (int r = 1; r < world_size; ++r) {
                    if (peer_fds[r] >= 0) close(peer_fds[r]);
                }
                if (!boot_ok) return false;
            } else {
                bool timed_out = false;
                int cfd = dist_connect_retry(master_host, master_port, deadline, &timed_out);
                if (cfd < 0) {
                    strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                    snprintf(errbuf, errsz, "nccl bootstrap connect failed");
                    return false;
                }
                DistHello h;
                memset(&h, 0, sizeof(h));
                memcpy(h.magic, RT_DIST_MAGIC, 8);
                h.pg_id = (int32_t)pg_id;
                h.rank = (int32_t)rank;
                memcpy(h.auth_token, pg->auth_token, sizeof(h.auth_token));
                uint8_t status = 0;
                if (!dist_send_exact(cfd, &h, sizeof(h), deadline, &timed_out) ||
                    !dist_recv_exact(cfd, &status, 1, deadline, &timed_out)) {
                    close(cfd);
                    strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                    snprintf(errbuf, errsz, "nccl bootstrap handshake failed");
                    return false;
                }
                if (status != 1) {
                    close(cfd);
                    strcpy(errcode, "ERR_DIST_AUTH");
                    snprintf(errbuf, errsz, "nccl bootstrap rejected by master");
                    return false;
                }
                if (!dist_recv_exact(cfd, &uid, sizeof(uid), deadline, &timed_out)) {
                    close(cfd);
                    strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                    snprintf(errbuf, errsz, "nccl bootstrap recv uid failed");
                    return false;
                }
                close(cfd);
            }
        }
        if (st && st->is_cuda && st->cu.loaded && st->cu.cuCtxSetCurrent && st->cu.ctx) {
            if (st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "cuCtxSetCurrent failed before ncclCommInitRank");
                return false;
            }
        }
        if (g_nccl.ncclCommInitRank(&pg->nccl_comm, world_size, uid, rank) != ncclSuccess) {
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclCommInitRank failed");
            return false;
        }
        pg->active = true;
        return true;
    }

    /* TCP backend */
    if (world_size == 1) {
        pg->active = true;
        return true;
    }

    /* Bind local ephemeral ring listener on 127.0.0.1:0 */
    int my_ring_port = 0;
    int ring_listen_fd = dist_listen_tcp("127.0.0.1", 0, &my_ring_port, errbuf, errsz);
    if (ring_listen_fd < 0) {
        strcpy(errcode, "ERR_IO");
        return false;
    }

    int32_t ring_ports[RT_DIST_MAX_WORLD];
    memset(ring_ports, 0, sizeof(ring_ports));
    ring_ports[rank] = (int32_t)my_ring_port;

    if (rank == 0) {
        int boot_fd = dist_listen_tcp(master_host, master_port, NULL, errbuf, errsz);
        if (boot_fd < 0) {
            close(ring_listen_fd);
            strcpy(errcode, "ERR_IO");
            return false;
        }
        int peer_fds[RT_DIST_MAX_WORLD];
        bool seen[RT_DIST_MAX_WORLD];
        for (int i = 0; i < world_size; ++i) { peer_fds[i] = -1; seen[i] = false; }
        seen[0] = true;

        bool boot_ok = true;
        for (int c = 0; c < world_size - 1; ++c) {
            bool timed_out = false;
            int cfd = dist_accept_timeout(boot_fd, deadline, &timed_out);
            if (cfd < 0) {
                strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                snprintf(errbuf, errsz, "bootstrap accept failed");
                boot_ok = false;
                break;
            }
            DistHello h;
            if (!dist_recv_exact(cfd, &h, sizeof(h), deadline, &timed_out)) {
                close(cfd);
                strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                snprintf(errbuf, errsz, "bootstrap recv hello failed");
                boot_ok = false;
                break;
            }
            if (memcmp(h.magic, RT_DIST_MAGIC, 8) != 0 ||
                h.pg_id != pg_id ||
                h.rank <= 0 || h.rank >= world_size ||
                h.ring_port < 1 || h.ring_port > 65535 ||
                seen[h.rank] ||
                !dist_ct_eq(h.auth_token, pg->auth_token, sizeof(h.auth_token))) {
                uint8_t reject = 0;
                int64_t rdl = dist_now_ms() + 500;
                (void)dist_send_exact(cfd, &reject, 1, rdl, NULL);
                close(cfd);
                strcpy(errcode, "ERR_DIST_AUTH");
                snprintf(errbuf, errsz, "bootstrap auth/rank/pg_id/port verification failed");
                boot_ok = false;
                break;
            }
            seen[h.rank] = true;
            ring_ports[h.rank] = h.ring_port;
            peer_fds[h.rank] = cfd;
        }
        close(boot_fd);

        if (boot_ok) {
            uint8_t ok_byte = 1;
            for (int r = 1; r < world_size; ++r) {
                bool timed_out = false;
                if (!dist_send_exact(peer_fds[r], &ok_byte, 1, deadline, &timed_out) ||
                    !dist_send_exact(peer_fds[r], ring_ports, (size_t)world_size * sizeof(int32_t), deadline, &timed_out)) {
                    strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                    snprintf(errbuf, errsz, "bootstrap send ring_ports failed");
                    boot_ok = false;
                    break;
                }
            }
        }
        for (int r = 1; r < world_size; ++r) {
            if (peer_fds[r] >= 0) close(peer_fds[r]);
        }
        if (!boot_ok) {
            close(ring_listen_fd);
            return false;
        }
    } else {
        bool timed_out = false;
        int cfd = dist_connect_retry(master_host, master_port, deadline, &timed_out);
        if (cfd < 0) {
            close(ring_listen_fd);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
            snprintf(errbuf, errsz, "bootstrap connect to %s:%d failed", master_host, master_port);
            return false;
        }
        DistHello h;
        memset(&h, 0, sizeof(h));
        memcpy(h.magic, RT_DIST_MAGIC, 8);
        h.pg_id = (int32_t)pg_id;
        h.rank = (int32_t)rank;
        h.ring_port = (int32_t)my_ring_port;
        memcpy(h.auth_token, pg->auth_token, sizeof(h.auth_token));

        uint8_t status = 0;
        if (!dist_send_exact(cfd, &h, sizeof(h), deadline, &timed_out) ||
            !dist_recv_exact(cfd, &status, 1, deadline, &timed_out)) {
            close(cfd);
            close(ring_listen_fd);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
            snprintf(errbuf, errsz, "bootstrap handshake failed");
            return false;
        }
        if (status != 1) {
            close(cfd);
            close(ring_listen_fd);
            strcpy(errcode, "ERR_DIST_AUTH");
            snprintf(errbuf, errsz, "bootstrap rejected by master (auth/rank/pg_id)");
            return false;
        }
        if (!dist_recv_exact(cfd, ring_ports, (size_t)world_size * sizeof(int32_t), deadline, &timed_out)) {
            close(cfd);
            close(ring_listen_fd);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
            snprintf(errbuf, errsz, "bootstrap recv ring_ports failed");
            return false;
        }
        close(cfd);
    }

    /* Deadlock-free ring wiring for ANY W >= 2:
     * Rank 0 connects to 1 then accepts from W-1.
     * Ranks 1..W-1 accept from rank-1 then connect to (rank+1)%W. */
    int next_rank = (rank + 1) % world_size;
    int prev_rank = (rank - 1 + world_size) % world_size;
    if (ring_ports[next_rank] < 1 || ring_ports[next_rank] > 65535) {
        close(ring_listen_fd);
        strcpy(errcode, "ERR_DIST_AUTH");
        snprintf(errbuf, errsz, "invalid next_rank ring_port %d", (int)ring_ports[next_rank]);
        return false;
    }
    DistHello my_hello;
    memset(&my_hello, 0, sizeof(my_hello));
    memcpy(my_hello.magic, RT_DIST_MAGIC, 8);
    my_hello.pg_id = (int32_t)pg_id;
    my_hello.rank = (int32_t)rank;
    my_hello.ring_port = (int32_t)my_ring_port;
    memcpy(my_hello.auth_token, pg->auth_token, sizeof(my_hello.auth_token));

    bool timed_out = false;
    if (rank == 0) {
        pg->send_fd = dist_connect_retry("127.0.0.1", (int)ring_ports[next_rank], deadline, &timed_out);
        if (pg->send_fd < 0 || !dist_send_exact(pg->send_fd, &my_hello, sizeof(my_hello), deadline, &timed_out)) {
            if (pg->send_fd >= 0) { close(pg->send_fd); pg->send_fd = -1; }
            close(ring_listen_fd);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
            snprintf(errbuf, errsz, "ring connect to next rank failed");
            return false;
        }
        pg->recv_fd = dist_accept_timeout(ring_listen_fd, deadline, &timed_out);
        DistHello peer_h;
        if (pg->recv_fd < 0 || !dist_recv_exact(pg->recv_fd, &peer_h, sizeof(peer_h), deadline, &timed_out)) {
            if (pg->recv_fd >= 0) { close(pg->recv_fd); pg->recv_fd = -1; }
            close(pg->send_fd); pg->send_fd = -1;
            close(ring_listen_fd);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
            snprintf(errbuf, errsz, "ring accept from prev rank failed");
            return false;
        }
        if (memcmp(peer_h.magic, RT_DIST_MAGIC, 8) != 0 ||
            peer_h.pg_id != pg_id || peer_h.rank != prev_rank ||
            !dist_ct_eq(peer_h.auth_token, pg->auth_token, sizeof(peer_h.auth_token))) {
            close(pg->recv_fd); pg->recv_fd = -1;
            close(pg->send_fd); pg->send_fd = -1;
            close(ring_listen_fd);
            strcpy(errcode, "ERR_DIST_AUTH");
            snprintf(errbuf, errsz, "ring peer auth verification failed");
            return false;
        }
    } else {
        pg->recv_fd = dist_accept_timeout(ring_listen_fd, deadline, &timed_out);
        DistHello peer_h;
        if (pg->recv_fd < 0 || !dist_recv_exact(pg->recv_fd, &peer_h, sizeof(peer_h), deadline, &timed_out)) {
            if (pg->recv_fd >= 0) { close(pg->recv_fd); pg->recv_fd = -1; }
            close(ring_listen_fd);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
            snprintf(errbuf, errsz, "ring accept from prev rank failed");
            return false;
        }
        if (memcmp(peer_h.magic, RT_DIST_MAGIC, 8) != 0 ||
            peer_h.pg_id != pg_id || peer_h.rank != prev_rank ||
            !dist_ct_eq(peer_h.auth_token, pg->auth_token, sizeof(peer_h.auth_token))) {
            close(pg->recv_fd); pg->recv_fd = -1;
            close(ring_listen_fd);
            strcpy(errcode, "ERR_DIST_AUTH");
            snprintf(errbuf, errsz, "ring peer auth verification failed");
            return false;
        }
        pg->send_fd = dist_connect_retry("127.0.0.1", (int)ring_ports[next_rank], deadline, &timed_out);
        if (pg->send_fd < 0 || !dist_send_exact(pg->send_fd, &my_hello, sizeof(my_hello), deadline, &timed_out)) {
            if (pg->send_fd >= 0) { close(pg->send_fd); pg->send_fd = -1; }
            close(pg->recv_fd); pg->recv_fd = -1;
            close(ring_listen_fd);
            strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
            snprintf(errbuf, errsz, "ring connect to next rank failed");
            return false;
        }
    }

    close(ring_listen_fd);
    dist_set_nodelay(pg->send_fd);
    dist_set_nodelay(pg->recv_fd);
    dist_set_nonblock(pg->send_fd, true);
    dist_set_nonblock(pg->recv_fd, true);
    pg->active = true;
    return true;
}

static bool rt_dist_destroy(int pg_id, char *errcode, char *errbuf, size_t errsz) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS || !g_dist_groups[pg_id].active) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid or inactive pg_id %d", pg_id);
        return false;
    }
    rt_dist_close_group(&g_dist_groups[pg_id]);
    return true;
}

/* -------------------------------------------------------------------------
 * Collectives: ALLREDUCE, ALLGATHER, REDUCESCATTER, BROADCAST, BARRIER
 * ------------------------------------------------------------------------- */

static bool rt_dist_allreduce(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                              uint64_t in_h, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "stale input handle");
        return false;
    }
    int red_op = -1;
    if (strcmp(op_str, "sum") == 0) red_op = 0;
    else if (strcmp(op_str, "mean") == 0) red_op = 1;
    else if (strcmp(op_str, "max") == 0) red_op = 2;
    else {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported allreduce op: %s", op_str);
        return false;
    }
    ncclDataType_t ndt = ncclFloat32;
    if (pg->is_nccl) {
        if (!rt_dtype_to_nccl(in->dtype, &ndt)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "unsupported NCCL dtype");
            return false;
        }
    } else if (in->dtype != DT_F32 && in->dtype != DT_F64 &&
               in->dtype != DT_I32 && in->dtype != DT_I64 &&
               in->dtype != DT_F16 && in->dtype != DT_BF16) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported dtype for allreduce");
        return false;
    }

    int out_slot = rt_alloc_slot(st, in->dtype, in->numel, out_h, errbuf, errsz);
    if (out_slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    if (pg->is_nccl) {
        ncclRedOp_t nop = (red_op == 0) ? ncclSum : (red_op == 1 ? ncclAvg : ncclMax);
        const void *sb = in->is_cuda ? (const void *)(uintptr_t)in->dev_ptr : in->host_ptr;
        void *rb = out->is_cuda ? (void *)(uintptr_t)out->dev_ptr : out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        if (g_nccl.ncclAllReduce(sb, rb, (size_t)in->numel, ndt, nop, pg->nccl_comm, stream) != ncclSuccess) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclAllReduce failed");
            return false;
        }
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuStreamSynchronize failed after ncclAllReduce");
            return false;
        }
        return true;
    }

    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    DistPreflight pf = { pg_id, 1, seq_num, in->numel, (int32_t)in->dtype, red_op };
    if (!dist_preflight_ring(pg, &pf, true, NULL, deadline, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }

    size_t es = rt_dtype_size(in->dtype);
    uint8_t *buf = (uint8_t *)malloc(in->nbytes > 0 ? in->nbytes : 1);
    if (!buf) {
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        snprintf(errbuf, errsz, "host alloc failed");
        return false;
    }
    if (!dist_slot_to_host(st, in, buf, in->nbytes, errcode, errbuf, errsz)) {
        rt_dist_abort_group(pg);
        free(buf);
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }

    int W = pg->world_size;
    int r = pg->rank;
    if (W >= 2 && in->numel > 0) {
        int64_t max_chunk = (in->numel / (int64_t)W) + ((in->numel % (int64_t)W) ? 1 : 0);
        bool is_lowp = (in->dtype == DT_F16 || in->dtype == DT_BF16);
        if (is_lowp) {
            size_t f32_bytes = 0, tmp_bytes = 0;
            if (__builtin_mul_overflow((size_t)in->numel, sizeof(float), &f32_bytes) ||
                __builtin_mul_overflow((size_t)max_chunk, sizeof(float), &tmp_bytes)) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "f32 accumulator size overflow");
                return false;
            }
            float *f32_acc = (float *)malloc(f32_bytes > 0 ? f32_bytes : 1);
            float *tmp_f32 = (float *)malloc(tmp_bytes > 0 ? tmp_bytes : 1);
            if (!f32_acc || !tmp_f32) {
                rt_dist_abort_group(pg);
                free(tmp_f32);
                free(f32_acc);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "f32 accumulator alloc failed");
                return false;
            }
            dist_lowp_to_f32(buf, f32_acc, in->numel, in->dtype);
            /* Phase 1: Reduce-Scatter (W-1 steps) in FP32 -> rank r holds reduced chunk r */
            for (int s = 0; s < W - 1; ++s) {
                int sc = (r - s - 1 + W * 2) % W;
                int rc = (r - s - 2 + W * 2) % W;
                int64_t ss = dist_chunk_start(in->numel, sc, W);
                int64_t se = dist_chunk_end(in->numel, sc, W);
                int64_t rs = dist_chunk_start(in->numel, rc, W);
                int64_t re = dist_chunk_end(in->numel, rc, W);
                bool timed_out = false;
                if (!dist_ring_sendrecv(pg->send_fd, f32_acc + ss, (size_t)(se - ss) * sizeof(float),
                                        pg->recv_fd, tmp_f32, (size_t)(re - rs) * sizeof(float),
                                        deadline, &timed_out)) {
                    rt_dist_abort_group(pg);
                    free(tmp_f32);
                    free(f32_acc);
                    free(buf);
                    rt_free_slot_idx(st, out_slot);
                    strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                                 : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                    snprintf(errbuf, errsz, "allreduce phase 1 failed");
                    return false;
                }
                dist_reduce_inplace(f32_acc + rs, tmp_f32, re - rs, DT_F32, red_op);
            }
            int64_t my_start = dist_chunk_start(in->numel, r, W);
            int64_t my_end = dist_chunk_end(in->numel, r, W);
            dist_f32_to_lowp(f32_acc + my_start, buf + (size_t)my_start * es,
                             my_end - my_start, in->dtype, (red_op == 1) ? W : 1);
            free(tmp_f32);
            free(f32_acc);
        } else {
            size_t tmp_bytes = 0;
            if (__builtin_mul_overflow((size_t)max_chunk, es, &tmp_bytes)) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "tmp size overflow");
                return false;
            }
            uint8_t *tmp = (uint8_t *)malloc(tmp_bytes > 0 ? tmp_bytes : 1);
            if (!tmp) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "tmp alloc failed");
                return false;
            }
            /* Phase 1: Reduce-Scatter (W-1 steps) -> rank r holds reduced chunk r */
            for (int s = 0; s < W - 1; ++s) {
                int sc = (r - s - 1 + W * 2) % W;
                int rc = (r - s - 2 + W * 2) % W;
                int64_t ss = dist_chunk_start(in->numel, sc, W);
                int64_t se = dist_chunk_end(in->numel, sc, W);
                int64_t rs = dist_chunk_start(in->numel, rc, W);
                int64_t re = dist_chunk_end(in->numel, rc, W);
                bool timed_out = false;
                if (!dist_ring_sendrecv(pg->send_fd, buf + (size_t)ss * es, (size_t)(se - ss) * es,
                                        pg->recv_fd, tmp, (size_t)(re - rs) * es,
                                        deadline, &timed_out)) {
                    rt_dist_abort_group(pg);
                    free(tmp);
                    free(buf);
                    rt_free_slot_idx(st, out_slot);
                    strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                                 : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                    snprintf(errbuf, errsz, "allreduce phase 1 failed");
                    return false;
                }
                dist_reduce_inplace(buf + (size_t)rs * es, tmp, re - rs, in->dtype, red_op);
            }
            free(tmp);
        }
        /* Phase 2: All-Gather (W-1 steps) */
        for (int s = 0; s < W - 1; ++s) {
            int sc = (r - s + W * 2) % W;
            int rc = (r - s - 1 + W * 2) % W;
            int64_t ss = dist_chunk_start(in->numel, sc, W);
            int64_t se = dist_chunk_end(in->numel, sc, W);
            int64_t rs = dist_chunk_start(in->numel, rc, W);
            int64_t re = dist_chunk_end(in->numel, rc, W);
            bool timed_out = false;
            if (!dist_ring_sendrecv(pg->send_fd, buf + (size_t)ss * es, (size_t)(se - ss) * es,
                                    pg->recv_fd, buf + (size_t)rs * es, (size_t)(re - rs) * es,
                                    deadline, &timed_out)) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                             : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                snprintf(errbuf, errsz, "allreduce phase 2 failed");
                return false;
            }
        }
        if (red_op == 1 && !is_lowp) {
            dist_scale_mean_inplace(buf, in->numel, in->dtype, W);
        }
    }

    if (!dist_host_to_slot(st, out, buf, in->nbytes, errcode, errbuf, errsz)) {
        free(buf);
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    free(buf);
    return true;
}

static bool rt_dist_allgather(RtState *st, int pg_id, int64_t seq_num,
                              uint64_t in_h, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "stale input handle");
        return false;
    }

    int W = pg->world_size;
    int r = pg->rank;
    size_t es = rt_dtype_size(in->dtype);

    if (pg->is_nccl) {
        ncclDataType_t ndt;
        if (!rt_dtype_to_nccl(in->dtype, &ndt)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "unsupported NCCL dtype");
            return false;
        }
        int64_t nccl_total_numel = 0;
        if (__builtin_mul_overflow(in->numel, (int64_t)W, &nccl_total_numel)) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "allgather numel overflow");
            return false;
        }
        int out_slot = rt_alloc_slot(st, in->dtype, nccl_total_numel, out_h, errbuf, errsz);
        if (out_slot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        RtSlot *out = &st->slots[out_slot];
        const void *sb = in->is_cuda ? (const void *)(uintptr_t)in->dev_ptr : in->host_ptr;
        void *rb = out->is_cuda ? (void *)(uintptr_t)out->dev_ptr : out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        if (g_nccl.ncclAllGather(sb, rb, (size_t)in->numel, ndt, pg->nccl_comm, stream) != ncclSuccess) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclAllGather failed");
            return false;
        }
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuStreamSynchronize failed after ncclAllGather");
            return false;
        }
        return true;
    }

    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    int64_t numels[RT_DIST_MAX_WORLD];
    memset(numels, 0, sizeof(numels));
    DistPreflight pf = { pg_id, 2, seq_num, in->numel, (int32_t)in->dtype, 0 };
    if (!dist_preflight_ring(pg, &pf, false, numels, deadline, errcode, errbuf, errsz)) {
        return false;
    }

    size_t byte_offsets[RT_DIST_MAX_WORLD];
    size_t byte_lens[RT_DIST_MAX_WORLD];
    int64_t total_numel = 0;
    for (int i = 0; i < W; ++i) {
        if (numels[i] < 0 ||
            __builtin_mul_overflow((size_t)total_numel, es, &byte_offsets[i]) ||
            __builtin_mul_overflow((size_t)numels[i], es, &byte_lens[i]) ||
            __builtin_add_overflow(total_numel, numels[i], &total_numel)) {
            rt_dist_abort_group(pg);
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "allgather size overflow");
            return false;
        }
    }
    size_t total_bytes = 0;
    if (__builtin_mul_overflow((size_t)total_numel, es, &total_bytes)) {
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "allgather total_bytes overflow");
        return false;
    }

    int out_slot = rt_alloc_slot(st, in->dtype, total_numel, out_h, errbuf, errsz);
    if (out_slot < 0) {
        rt_dist_abort_group(pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    uint8_t *buf = (uint8_t *)malloc(total_bytes > 0 ? total_bytes : 1);
    if (!buf) {
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        snprintf(errbuf, errsz, "host alloc failed");
        return false;
    }
    if (!dist_slot_to_host(st, in, buf + byte_offsets[r], in->nbytes, errcode, errbuf, errsz)) {
        rt_dist_abort_group(pg);
        free(buf);
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }

    for (int s = 0; s < W - 1; ++s) {
        int sr = (r - s + W * 2) % W;
        int rr = (r - s - 1 + W * 2) % W;
        bool timed_out = false;
        if (!dist_ring_sendrecv(pg->send_fd, buf + byte_offsets[sr], byte_lens[sr],
                                pg->recv_fd, buf + byte_offsets[rr], byte_lens[rr],
                                deadline, &timed_out)) {
            rt_dist_abort_group(pg);
            free(buf);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                         : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
            snprintf(errbuf, errsz, "allgather ring step failed");
            return false;
        }
    }

    if (!dist_host_to_slot(st, out, buf, total_bytes, errcode, errbuf, errsz)) {
        free(buf);
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    free(buf);
    return true;
}

static bool rt_dist_reducescatter(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                                  uint64_t in_h, uint64_t *out_h,
                                  char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "stale input handle");
        return false;
    }
    int red_op = -1;
    if (strcmp(op_str, "sum") == 0) red_op = 0;
    else if (strcmp(op_str, "mean") == 0) red_op = 1;
    else {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported reducescatter op: %s", op_str);
        return false;
    }
    ncclDataType_t ndt = ncclFloat32;
    if (pg->is_nccl) {
        if (!rt_dtype_to_nccl(in->dtype, &ndt)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "unsupported NCCL dtype");
            return false;
        }
    } else if (in->dtype != DT_F32 && in->dtype != DT_F64 &&
               in->dtype != DT_I32 && in->dtype != DT_I64 &&
               in->dtype != DT_F16 && in->dtype != DT_BF16) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported dtype for reducescatter");
        return false;
    }

    int W = pg->world_size;
    int r = pg->rank;
    if (pg->is_nccl && (in->numel % (int64_t)W) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "NCCL reducescatter requires numel divisible by world_size");
        return false;
    }
    int64_t my_start = dist_chunk_start(in->numel, r, W);
    int64_t my_end = dist_chunk_end(in->numel, r, W);
    int64_t my_numel = my_end - my_start;
    size_t es = rt_dtype_size(in->dtype);

    int out_slot = rt_alloc_slot(st, in->dtype, my_numel, out_h, errbuf, errsz);
    if (out_slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    if (pg->is_nccl) {
        ncclRedOp_t nop = (red_op == 0) ? ncclSum : ncclAvg;
        const void *sb = in->is_cuda ? (const void *)(uintptr_t)in->dev_ptr : in->host_ptr;
        void *rb = out->is_cuda ? (void *)(uintptr_t)out->dev_ptr : out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        if (g_nccl.ncclReduceScatter(sb, rb, (size_t)my_numel, ndt, nop, pg->nccl_comm, stream) != ncclSuccess) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclReduceScatter failed");
            return false;
        }
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuStreamSynchronize failed after ncclReduceScatter");
            return false;
        }
        return true;
    }

    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    DistPreflight pf = { pg_id, 3, seq_num, in->numel, (int32_t)in->dtype, red_op };
    if (!dist_preflight_ring(pg, &pf, true, NULL, deadline, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }

    uint8_t *buf = (uint8_t *)malloc(in->nbytes > 0 ? in->nbytes : 1);
    if (!buf) {
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        snprintf(errbuf, errsz, "host alloc failed");
        return false;
    }
    if (!dist_slot_to_host(st, in, buf, in->nbytes, errcode, errbuf, errsz)) {
        rt_dist_abort_group(pg);
        free(buf);
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }

    if (W >= 2 && in->numel > 0) {
        int64_t max_chunk = (in->numel / (int64_t)W) + ((in->numel % (int64_t)W) ? 1 : 0);
        bool is_lowp = (in->dtype == DT_F16 || in->dtype == DT_BF16);
        if (is_lowp) {
            size_t f32_bytes = 0, tmp_bytes = 0;
            if (__builtin_mul_overflow((size_t)in->numel, sizeof(float), &f32_bytes) ||
                __builtin_mul_overflow((size_t)max_chunk, sizeof(float), &tmp_bytes)) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "f32 accumulator size overflow");
                return false;
            }
            float *f32_acc = (float *)malloc(f32_bytes > 0 ? f32_bytes : 1);
            float *tmp_f32 = (float *)malloc(tmp_bytes > 0 ? tmp_bytes : 1);
            if (!f32_acc || !tmp_f32) {
                rt_dist_abort_group(pg);
                free(tmp_f32);
                free(f32_acc);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "f32 accumulator alloc failed");
                return false;
            }
            dist_lowp_to_f32(buf, f32_acc, in->numel, in->dtype);
            for (int s = 0; s < W - 1; ++s) {
                int sc = (r - s - 1 + W * 2) % W;
                int rc = (r - s - 2 + W * 2) % W;
                int64_t ss = dist_chunk_start(in->numel, sc, W);
                int64_t se = dist_chunk_end(in->numel, sc, W);
                int64_t rs = dist_chunk_start(in->numel, rc, W);
                int64_t re = dist_chunk_end(in->numel, rc, W);
                bool timed_out = false;
                if (!dist_ring_sendrecv(pg->send_fd, f32_acc + ss, (size_t)(se - ss) * sizeof(float),
                                        pg->recv_fd, tmp_f32, (size_t)(re - rs) * sizeof(float),
                                        deadline, &timed_out)) {
                    rt_dist_abort_group(pg);
                    free(tmp_f32);
                    free(f32_acc);
                    free(buf);
                    rt_free_slot_idx(st, out_slot);
                    strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                                 : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                    snprintf(errbuf, errsz, "reducescatter ring step failed");
                    return false;
                }
                dist_reduce_inplace(f32_acc + rs, tmp_f32, re - rs, DT_F32, red_op);
            }
            dist_f32_to_lowp(f32_acc + my_start, buf + (size_t)my_start * es,
                             my_numel, in->dtype, (red_op == 1) ? W : 1);
            free(tmp_f32);
            free(f32_acc);
        } else {
            size_t tmp_bytes = 0;
            if (__builtin_mul_overflow((size_t)max_chunk, es, &tmp_bytes)) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "tmp size overflow");
                return false;
            }
            uint8_t *tmp = (uint8_t *)malloc(tmp_bytes > 0 ? tmp_bytes : 1);
            if (!tmp) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
                snprintf(errbuf, errsz, "tmp alloc failed");
                return false;
            }
            for (int s = 0; s < W - 1; ++s) {
                int sc = (r - s - 1 + W * 2) % W;
                int rc = (r - s - 2 + W * 2) % W;
                int64_t ss = dist_chunk_start(in->numel, sc, W);
                int64_t se = dist_chunk_end(in->numel, sc, W);
                int64_t rs = dist_chunk_start(in->numel, rc, W);
                int64_t re = dist_chunk_end(in->numel, rc, W);
                bool timed_out = false;
                if (!dist_ring_sendrecv(pg->send_fd, buf + (size_t)ss * es, (size_t)(se - ss) * es,
                                        pg->recv_fd, tmp, (size_t)(re - rs) * es,
                                        deadline, &timed_out)) {
                    rt_dist_abort_group(pg);
                    free(tmp);
                    free(buf);
                    rt_free_slot_idx(st, out_slot);
                    strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                                 : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                    snprintf(errbuf, errsz, "reducescatter ring step failed");
                    return false;
                }
                dist_reduce_inplace(buf + (size_t)rs * es, tmp, re - rs, in->dtype, red_op);
            }
            free(tmp);
            if (red_op == 1) {
                dist_scale_mean_inplace(buf + (size_t)my_start * es, my_numel, in->dtype, W);
            }
        }
    }

    if (!dist_host_to_slot(st, out, buf + (size_t)my_start * es, (size_t)my_numel * es,
                           errcode, errbuf, errsz)) {
        free(buf);
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    free(buf);
    return true;
}

static bool rt_dist_broadcast(RtState *st, int pg_id, int64_t seq_num, int src_rank,
                              uint64_t in_h, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (src_rank < 0 || src_rank >= pg->world_size) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid src_rank %d", src_rank);
        return false;
    }
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "stale input handle");
        return false;
    }

    ncclDataType_t ndt = ncclFloat32;
    if (pg->is_nccl && !rt_dtype_to_nccl(in->dtype, &ndt)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported NCCL dtype");
        return false;
    }

    int out_slot = rt_alloc_slot(st, in->dtype, in->numel, out_h, errbuf, errsz);
    if (out_slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    if (pg->is_nccl) {
        const void *sb = in->is_cuda ? (const void *)(uintptr_t)in->dev_ptr : in->host_ptr;
        void *rb = out->is_cuda ? (void *)(uintptr_t)out->dev_ptr : out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        if (g_nccl.ncclBroadcast(sb, rb, (size_t)in->numel, ndt, src_rank, pg->nccl_comm, stream) != ncclSuccess) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclBroadcast failed");
            return false;
        }
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuStreamSynchronize failed after ncclBroadcast");
            return false;
        }
        return true;
    }

    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    DistPreflight pf = { pg_id, 4, seq_num, in->numel, (int32_t)in->dtype, src_rank };
    if (!dist_preflight_ring(pg, &pf, true, NULL, deadline, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }

    uint8_t *buf = (uint8_t *)malloc(in->nbytes > 0 ? in->nbytes : 1);
    if (!buf) {
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        snprintf(errbuf, errsz, "host alloc failed");
        return false;
    }
    if (pg->rank == src_rank || pg->world_size == 1) {
        if (!dist_slot_to_host(st, in, buf, in->nbytes, errcode, errbuf, errsz)) {
            rt_dist_abort_group(pg);
            free(buf);
            rt_free_slot_idx(st, out_slot);
            if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            return false;
        }
    }

    int W = pg->world_size;
    if (W >= 2 && in->nbytes > 0) {
        int last_rank = (src_rank - 1 + W) % W;
        bool timed_out = false;
        if (pg->rank == src_rank) {
            if (!dist_send_exact(pg->send_fd, buf, in->nbytes, deadline, &timed_out)) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                             : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                snprintf(errbuf, errsz, "broadcast send failed");
                return false;
            }
        } else {
            if (!dist_recv_exact(pg->recv_fd, buf, in->nbytes, deadline, &timed_out)) {
                rt_dist_abort_group(pg);
                free(buf);
                rt_free_slot_idx(st, out_slot);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                             : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                snprintf(errbuf, errsz, "broadcast recv failed");
                return false;
            }
            if (pg->rank != last_rank) {
                if (!dist_send_exact(pg->send_fd, buf, in->nbytes, deadline, &timed_out)) {
                    rt_dist_abort_group(pg);
                    free(buf);
                    rt_free_slot_idx(st, out_slot);
                    strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED"
                                                 : (timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED"));
                    snprintf(errbuf, errsz, "broadcast relay failed");
                    return false;
                }
            }
        }
    }

    if (!dist_host_to_slot(st, out, buf, in->nbytes, errcode, errbuf, errsz)) {
        free(buf);
        rt_free_slot_idx(st, out_slot);
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    free(buf);
    return true;
}

static bool rt_dist_barrier(RtState *st, int pg_id, int64_t seq_num,
                            char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (pg->is_nccl) {
        int32_t host_dummy = 0;
        CUdeviceptr dev_dummy = 0;
        void *buf = &host_dummy;
        if (st && st->is_cuda && st->cu.loaded && st->cu.cuMemAlloc_v2) {
            if (st->cu.cuMemAlloc_v2(&dev_dummy, sizeof(int32_t)) != CUDA_SUCCESS) {
                rt_dist_abort_group(pg);
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "cuMemAlloc_v2 failed for NCCL barrier");
                return false;
            }
            CUresult zr = st->cu.cuMemsetD32Async(dev_dummy, 0u, 1, st->cu.stream);
            if (zr != CUDA_SUCCESS) {
                (void)st->cu.cuMemFree_v2(dev_dummy);
                rt_dist_abort_group(pg);
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "failed to zero CUDA barrier buffer");
                return false;
            }
            buf = (void *)(uintptr_t)dev_dummy;
        }
        ncclResult_t nr = g_nccl.ncclAllReduce(buf, buf, 1, ncclInt32, ncclSum, pg->nccl_comm,
                                               (st && st->is_cuda) ? st->cu.stream : NULL);
        CUresult cr = CUDA_SUCCESS;
        /* The memset is queued even if NCCL rejects the collective. */
        if (dev_dummy) cr = rt_cuda_sync(st);
        if (dev_dummy && st && st->cu.cuMemFree_v2) {
            (void)st->cu.cuMemFree_v2(dev_dummy);
        }
        if (cr != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuStreamSynchronize failed after NCCL barrier");
            return false;
        }
        if (nr != ncclSuccess) {
            rt_dist_abort_group(pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclAllReduce barrier failed");
            return false;
        }
        return true;
    }
    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    DistPreflight pf = { pg_id, 5, seq_num, 0, 0, 0 };
    return dist_preflight_ring(pg, &pf, true, NULL, deadline, errcode, errbuf, errsz);
}

/* Variable-split AllToAllv (matches torch.distributed.all_to_all_single).
 * send_splits[W] and recv_splits[W] are element counts for each peer rank [0..W-1]. */
static bool rt_dist_all_to_all_v(RtState *st, int pg_id, int64_t seq_num,
                                 uint64_t in_h, int n_splits,
                                 const int64_t *send_splits,
                                 const int64_t *recv_splits,
                                 uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "invalid input handle");
        return false;
    }
    int W = pg->world_size;
    int r = pg->rank;
    if (W <= 0 || W > RT_DIST_MAX_WORLD || r < 0 || r >= W ||
        n_splits != W || !send_splits || !recv_splits) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid all_to_all_v world/splits");
        return false;
    }
    /* The split arrays hold exactly n_splits entries: fewer than the world size
     * would read past them, and more would silently drop splits for ranks that
     * do not exist. */
    if (n_splits != W) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "all_to_all_v got %d splits for world size %d", n_splits, W);
        return false;
    }
    int64_t send_off[RT_DIST_MAX_WORLD];
    int64_t recv_off[RT_DIST_MAX_WORLD];
    int64_t send_tot = 0, recv_tot = 0;
    for (int i = 0; i < W; ++i) {
        if (send_splits[i] < 0 || recv_splits[i] < 0) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "negative split in all_to_all_v");
            return false;
        }
        send_off[i] = send_tot;
        recv_off[i] = recv_tot;
        if (__builtin_add_overflow(send_tot, send_splits[i], &send_tot) ||
            __builtin_add_overflow(recv_tot, recv_splits[i], &recv_tot)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "split sum overflow in all_to_all_v");
            return false;
        }
    }
    if (send_tot != in->numel) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "send_splits sum (%" PRId64 ") != input numel (%" PRId64 ")", send_tot, in->numel);
        return false;
    }
    if (send_splits[r] != recv_splits[r]) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "self send_split != self recv_split");
        return false;
    }
    size_t es = rt_dtype_size(in->dtype);
    if (es == 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "unsupported dtype for all_to_all_v");
        return false;
    }
    ncclDataType_t ndt = ncclFloat32;
    if (pg->is_nccl) {
        if (!rt_dtype_to_nccl(in->dtype, &ndt) || !g_nccl.ncclGroupStart || !g_nccl.ncclGroupEnd ||
            !g_nccl.ncclSend || !g_nccl.ncclRecv) {
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL P2P symbols or dtype unavailable for all_to_all_v");
            return false;
        }
    }
    /* Each valid split is fully overwritten, including the local slice. */
    int out_slot = rt_alloc_slot_ex(st, in->dtype, recv_tot, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    if (pg->is_nccl) {
        const uint8_t *sb = in->is_cuda ? (const uint8_t *)(uintptr_t)in->dev_ptr : (const uint8_t *)in->host_ptr;
        uint8_t *rb = out->is_cuda ? (uint8_t *)(uintptr_t)out->dev_ptr : (uint8_t *)out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        ncclResult_t nr = g_nccl.ncclGroupStart();
        if (nr == ncclSuccess) {
            ncclResult_t first_err = ncclSuccess;
            for (int p = 0; p < W && first_err == ncclSuccess; ++p) {
                if (send_splits[p] > 0)
                    first_err = g_nccl.ncclSend(sb + (size_t)send_off[p] * es, (size_t)send_splits[p], ndt, p, pg->nccl_comm, stream);
                if (first_err == ncclSuccess && recv_splits[p] > 0)
                    first_err = g_nccl.ncclRecv(rb + (size_t)recv_off[p] * es, (size_t)recv_splits[p], ndt, p, pg->nccl_comm, stream);
            }
            ncclResult_t end_err = g_nccl.ncclGroupEnd();
            nr = (first_err != ncclSuccess) ? first_err : end_err;
        }
        if (nr != ncclSuccess) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot); *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL all_to_all_v failed");
            return false;
        }
        if (st->is_cuda && rt_cuda_sync(st) != CUDA_SUCCESS) {
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot); *out_h = 0;
            strcpy(errcode, "ERR_SESSION_POISONED");
            snprintf(errbuf, errsz, "cuStreamSynchronize failed after NCCL all_to_all_v");
            return false;
        }
        return true;
    }

    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    DistPreflight pf = { pg_id, 6, seq_num, 0, (int32_t)in->dtype, 0 };
    if (!dist_preflight_ring(pg, &pf, false, NULL, deadline, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot); *out_h = 0;
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }

    /* Slot allocation already checked the element-to-byte conversion. TCP can
     * use CPU slots directly; only device-backed slots require staging. */
    size_t send_bytes = in->nbytes;
    size_t recv_bytes = out->nbytes;
    uint8_t *send_stage = in->is_cuda ? malloc(send_bytes ? send_bytes : 1) : NULL;
    uint8_t *recv_stage = out->is_cuda ? malloc(recv_bytes ? recv_bytes : 1) : NULL;
    const uint8_t *sbuf = in->is_cuda ? send_stage : in->host_ptr;
    uint8_t *rbuf = out->is_cuda ? recv_stage : out->host_ptr;
    if (!sbuf || !rbuf) {
        free(send_stage); free(recv_stage);
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot); *out_h = 0;
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "all_to_all_v buffer alloc failed");
        return false;
    }
    if (in->is_cuda && !dist_slot_to_host(st, in, send_stage, send_bytes, errcode, errbuf, errsz)) {
        free(send_stage); free(recv_stage);
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot); *out_h = 0;
        return false;
    }
    /* Copy self slice immediately. */
    if (send_splits[r] > 0) {
        memcpy(rbuf + (size_t)recv_off[r] * es,
               sbuf + (size_t)send_off[r] * es,
               (size_t)send_splits[r] * es);
    }

    /* Ring relay (W - 1 steps): each packet carries [int64_t splits[W] | payload bytes]. */
    if (W >= 2) {
        size_t hdr_bytes = (size_t)W * sizeof(int64_t);
        size_t cur_len = hdr_bytes + send_bytes;
        uint8_t *cur_pkt = (uint8_t *)malloc(cur_len > 0 ? cur_len : 1);
        if (!cur_pkt) {
            free(send_stage); free(recv_stage);
            rt_dist_abort_group(pg);
            rt_free_slot_idx(st, out_slot); *out_h = 0;
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "all_to_all_v packet alloc failed");
            return false;
        }
        memcpy(cur_pkt, send_splits, hdr_bytes);
        if (send_bytes > 0) memcpy(cur_pkt + hdr_bytes, sbuf, send_bytes);

        for (int step = 0; step < W - 1; ++step) {
            uint64_t slen64 = (uint64_t)cur_len;
            uint64_t rlen64 = 0;
            bool timed_out = false;
            if (!dist_ring_sendrecv(pg->send_fd, &slen64, sizeof(slen64),
                                    pg->recv_fd, &rlen64, sizeof(rlen64),
                                    deadline, &timed_out)) {
                free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED");
                snprintf(errbuf, errsz, "all_to_all_v length relay failed");
                return false;
            }
            if (rlen64 < (uint64_t)hdr_bytes || rlen64 > (uint64_t)(RT_MAX_SLOT_BYTES + hdr_bytes)) {
                free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, "ERR_DIST_GROUP_ABORTED");
                snprintf(errbuf, errsz, "all_to_all_v corrupt packet length");
                return false;
            }
            uint8_t *next_pkt = (uint8_t *)malloc((size_t)(rlen64 > 0 ? rlen64 : 1));
            if (!next_pkt) {
                free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, "ERR_OOM");
                snprintf(errbuf, errsz, "all_to_all_v recv packet alloc failed");
                return false;
            }
            if (!dist_ring_sendrecv(pg->send_fd, cur_pkt, cur_len,
                                    pg->recv_fd, next_pkt, (size_t)rlen64,
                                    deadline, &timed_out)) {
                free(next_pkt); free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED");
                snprintf(errbuf, errsz, "all_to_all_v payload relay failed");
                return false;
            }
            free(cur_pkt);
            cur_pkt = next_pkt;
            cur_len = (size_t)rlen64;

            int src = (r - step - 1 + W * 2) % W;
            const int64_t *peer_splits = (const int64_t *)cur_pkt;
            int64_t peer_off_r = 0, peer_tot = 0;
            size_t peer_bytes = 0, peer_off_bytes = 0;
            bool ok_splits = true;
            for (int j = 0; j < W; ++j) {
                if (peer_splits[j] < 0) { ok_splits = false; break; }
                if (j < r && __builtin_add_overflow(peer_off_r, peer_splits[j], &peer_off_r)) { ok_splits = false; break; }
                if (__builtin_add_overflow(peer_tot, peer_splits[j], &peer_tot)) { ok_splits = false; break; }
            }
            if (ok_splits && (__builtin_mul_overflow((size_t)peer_tot, es, &peer_bytes) ||
                              __builtin_mul_overflow((size_t)peer_off_r, es, &peer_off_bytes))) {
                ok_splits = false;
            }
            if (!ok_splits || peer_splits[r] != recv_splits[src] ||
                hdr_bytes > cur_len || peer_bytes != cur_len - hdr_bytes) {
                free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, "ERR_DIST_MISMATCH");
                snprintf(errbuf, errsz, "all_to_all_v split mismatch from rank %d", src);
                return false;
            }
            if (recv_splits[src] > 0) {
                memcpy(rbuf + (size_t)recv_off[src] * es,
                       cur_pkt + hdr_bytes + peer_off_bytes,
                       (size_t)recv_splits[src] * es);
            }
        }
        free(cur_pkt);
    }

    if (out->is_cuda && !dist_host_to_slot(st, out, recv_stage, recv_bytes, errcode, errbuf, errsz)) {
        free(send_stage); free(recv_stage);
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot); *out_h = 0;
        return false;
    }
    free(send_stage); free(recv_stage);
    return true;
}

/* Equal-split AllToAll (divides numel evenly across W ranks). */
static bool rt_dist_all_to_all(RtState *st, int pg_id, int64_t seq_num, uint64_t in_h,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "invalid input handle");
        return false;
    }
    int W = pg->world_size;
    if (W <= 0 || W > RT_DIST_MAX_WORLD || (in->numel % (int64_t)W) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "all_to_all requires input numel divisible by world_size");
        return false;
    }
    int64_t chunk = in->numel / (int64_t)W;
    int64_t splits[RT_DIST_MAX_WORLD];
    for (int i = 0; i < W; ++i) splits[i] = chunk;
    return rt_dist_all_to_all_v(st, pg_id, seq_num, in_h, W, splits, splits, out_h, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_DIST_H */
