#ifndef ALIEN_ML_RT_DIST_H
#define ALIEN_ML_RT_DIST_H

#include "rt_common.h"
#include <arpa/inet.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>

#if defined(__AVX512F__)
#include <immintrin.h>
#endif

#define RT_MAX_DIST_GROUPS 16
#define RT_DIST_MAGIC "AMLDIST1"
#define RT_DIST_NCCL_MAGIC "AMLDIST2"
#ifndef RT_DIST_MAX_WORLD
#define RT_DIST_MAX_WORLD 256
#endif
#define RT_DIST_CAP_BF16_CAST  (1u << 0)
#define RT_DIST_CAP_FB_RMSNORM (1u << 1)
#define RT_DIST_CAP_VALID      (1u << 7)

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
    ncclResult_t (*ncclCommAbort)(ncclComm_t comm);
    ncclResult_t (*ncclCommGetAsyncError)(ncclComm_t comm, ncclResult_t *asyncError);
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
    /* Optional (present since NCCL 2.4): needed to bound collectives by timeout_ms. */
    (void)rt_nccl_load_sym(h, "ncclCommAbort", &g_nccl.ncclCommAbort);
    (void)rt_nccl_load_sym(h, "ncclCommGetAsyncError", &g_nccl.ncclCommGetAsyncError);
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

#define RT_P2P_AR_MAX_WORLD 8
#define RT_NCCL_COMM_EV_SLOTS 8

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
    /* Direct NVLink/PCIe P2P / Zero-Copy SHM one-shot small-message AllReduce arena */
    bool p2p_ar_ready;
    bool p2p_is_shm;
    bool p2p_all_nvlink;
    uint32_t p2p_gen;
    size_t p2p_max_bytes;
    size_t p2p_slot_stride;
    size_t p2p_cta_stride;
    CUdeviceptr p2p_self_ptr;
    CUdeviceptr p2p_peer_ptrs[RT_P2P_AR_MAX_WORLD];
    void *p2p_shm_host;
    size_t p2p_shm_bytes;
    CUstream p2p_last_stream;
    bool p2p_has_last_stream;
    CUevent p2p_order_ev;
    /* Fast schedule exchange, verified graph collectives, and one-shot/two-shot all-reduce */
    uint32_t fx_mode_cap;
    uint32_t fx_inline_max;
    uint32_t fx_trust_cap;
    uint32_t fx_trust_n;
    uint64_t fx_trust_hash;
    uint32_t fx_audit_n;
    uint64_t fx_audit_hash;
    bool fx_negotiated;
    bool fx_lane_reported;
    uint32_t fx_lane_every;
    uint32_t fx_lane_cnt;
    uint32_t fx_lane_k;
    uint32_t fx_lane_gen;
    const void *owner; /* creating in-process context (g_rt_reg_owner), NULL in the daemon */
    bool abort_graceful;
    int8_t graph_req;
    uint32_t fx_graph_ok;
    int64_t graph_seq;
    uint32_t fx_os_bytes;
    uint32_t fx_os_tmask;
    uint32_t fx_os_two;
    /* Dedicated high-priority NCCL communication stream & lightweight event handoff */
    CUstream nccl_comm_stream;
    CUevent nccl_ev_compute_ready;
    CUevent nccl_ev_done[RT_NCCL_COMM_EV_SLOTS];
    bool nccl_ev_done_recorded[RT_NCCL_COMM_EV_SLOTS];
    int nccl_last_done_slot_plus1; /* 0 = none, 1..RT_NCCL_COMM_EV_SLOTS = last recorded slot + 1 */
    bool nccl_compute_waited;      /* true after a compute stream waited on an event from nccl_comm_stream */
    uint8_t nccl_waited_mask;      /* bitmask of comm_done slots waited on by any compute stream */
    CUstream nccl_waited_streams[RT_NCCL_COMM_EV_SLOTS][16]; /* exact compute streams waiting on each slot */
    uint8_t nccl_waited_nstreams[RT_NCCL_COMM_EV_SLOTS];     /* count of distinct streams waiting on each slot */
    CUdeviceptr bf16_send_buf;
    size_t bf16_send_cap;
    CUdeviceptr bf16_recv_buf;
    size_t bf16_recv_cap;
    CUfunction fn_f32_to_bf16;
    CUfunction fn_bf16_to_f32;
    uint8_t ptx_group_caps; /* group-wide intersection of RT_DIST_CAP_* negotiated during DIST_INIT */
} RtDistGroup;

static bool rt_streams_comm_idle(RtState *st);
static bool rt_streams_comm_wedged(void);
static void rt_os_group_closing(int pg_id);
static void rt_hr_group_closing(int pg_id); /* Wave 7 host-reduce channel teardown (rt_dist_hostred.h) */
static void rt_dma_group_closing(int pg_id); /* Full-duplex Host-SHM DMA teardown (rt_dist_shm_dma.h) */
static bool rt_dist_graph_capture_allreduce(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                                            uint64_t in_h, uint64_t into_h, uint64_t *out_h,
                                            char *errcode, char *errbuf, size_t errsz);
static bool rt_dist_graph_capture_allgather(RtState *st, int pg_id, int64_t seq_num, uint64_t in_h, uint64_t into_h,
                                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz);
static bool rt_dist_graph_capture_broadcast(RtState *st, int pg_id, int64_t seq_num, int src_rank, uint64_t in_h,
                                            uint64_t into_h, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz);
static bool rt_dist_graph_capture_reducescatter(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                                                uint64_t in_h, uint64_t into_h, uint64_t *out_h,
                                                char *errcode, char *errbuf, size_t errsz);
static bool rt_dist_group_within(int g, int v) {
    if (g < 0 || g >= RT_MAX_DIST_GROUPS || v < 0 || v >= RT_MAX_DIST_GROUPS) return false;
    if (g == v) return true;
    return false;
}
static bool g_dist_preflight_entered;
static uint64_t g_dist_close_gen[RT_MAX_DIST_GROUPS];

#define RT_DIST_FAULT_NONE 0
#define RT_DIST_FAULT_UID_DROP 1
#define RT_DIST_FAULT_GO_SKIP 2
#define RT_DIST_FAULT_GO_LATE 3
#define RT_DIST_FAULT_GRAPH_REJECT 4
#define RT_DIST_FAULT_GRAPH_SKIP 5
#define RT_DIST_FAULT_ONESHOT_NOWATCH 6
#define RT_DIST_FAULT_ONESHOT_DIE 7
#define RT_DIST_FAULT_ONESHOT_SETUP 8
#define RT_DIST_FAULT_ONESHOT_SETUP_SKIP 9
#define RT_DIST_FAULT_BOOT_TRANSIENT 10

typedef struct {
    bool env_parsed;
    int env_kind;
    int env_rank;
    int armed_kind;
    int armed_rank;
} RtDistFault;

static RtDistFault g_dist_fault;

static bool rt_dist_fault_parse(const char *spec, int *kind, int *rank) {
    *kind = RT_DIST_FAULT_NONE;
    *rank = -1;
    if (!spec || spec[0] == '\0' || strcmp(spec, "none") == 0) return true;
    static const struct { const char *name; int kind; } kinds[] = {
        { "uid_drop", RT_DIST_FAULT_UID_DROP },
        { "go_skip", RT_DIST_FAULT_GO_SKIP },
        { "go_late", RT_DIST_FAULT_GO_LATE },
        { "graph_reject", RT_DIST_FAULT_GRAPH_REJECT },
        { "graph_skip", RT_DIST_FAULT_GRAPH_SKIP },
        { "oneshot_nowatch", RT_DIST_FAULT_ONESHOT_NOWATCH },
        { "oneshot_die", RT_DIST_FAULT_ONESHOT_DIE },
        { "oneshot_setup_skip", RT_DIST_FAULT_ONESHOT_SETUP_SKIP },
        { "oneshot_setup", RT_DIST_FAULT_ONESHOT_SETUP },
        { "boot_transient", RT_DIST_FAULT_BOOT_TRANSIENT },
    };
    for (size_t k = 0; k < sizeof(kinds) / sizeof(kinds[0]); ++k) {
        size_t n = strlen(kinds[k].name);
        if (strncmp(spec, kinds[k].name, n) != 0) continue;
        if (spec[n] == '\0') { *kind = kinds[k].kind; return true; }
        if (spec[n] != ':') return false;
        char *end = NULL;
        long r = strtol(spec + n + 1, &end, 10);
        if (!end || *end != '\0' || end == spec + n + 1 || r < 0 || r >= RT_DIST_MAX_WORLD) return false;
        *kind = kinds[k].kind;
        *rank = (int)r;
        return true;
    }
    return false;
}

static inline void dist_begin_collective(void) {}
static inline bool dist_end_collective(RtState *st, bool ok, int pg_id, int64_t next) {
    (void)st; (void)pg_id; (void)next;
    return ok;
}

static bool rt_dist_fault_take(int kind, int rank) {
    if (!g_dist_fault.env_parsed) {
        g_dist_fault.env_parsed = true;
        if (!rt_dist_fault_parse(getenv("ALIEN_ML_DIST_FAULT"), &g_dist_fault.env_kind, &g_dist_fault.env_rank))
            g_dist_fault.env_kind = RT_DIST_FAULT_NONE;
    }
    if (g_dist_fault.armed_kind == kind && (g_dist_fault.armed_rank < 0 || g_dist_fault.armed_rank == rank)) {
        g_dist_fault.armed_kind = RT_DIST_FAULT_NONE;
        return true;
    }
    return g_dist_fault.env_kind == kind && (g_dist_fault.env_rank < 0 || g_dist_fault.env_rank == rank);
}
static int64_t rt_nccl_launch_wait_ms(void) {
    const char *v = getenv("ALIEN_ML_NCCL_LAUNCH_WAIT_MS");
    if (v && v[0] != '\0') {
        char *end = NULL;
        long long x = strtoll(v, &end, 10);
        if (end && *end == '\0' && x >= 0) return (int64_t)x;
    }
    return 60000;
}
static void rt_nccl_mark_launch(RtState *st) { (void)st; }

/* Owned by the daemon's serial request loop. Worker threads never access group state. */
static RtDistGroup g_dist_groups[RT_MAX_DIST_GROUPS];

/* NCCL P2P/uneven-count/bounded-wait extensions, defined in rt_nccl_p2p.h (included at the end). */
static bool rt_nccl_wait(RtState *st, RtDistGroup *pg, const char *what, char *errcode, char *errbuf, size_t errsz);
static bool rt_nccl_allgather_counts(RtState *st, RtDistGroup *pg, RtSlot *in, ncclDataType_t ndt,
                                     const int64_t *counts, uint64_t *out_h,
                                     char *errcode, char *errbuf, size_t errsz);
static bool rt_nccl_reducescatter_uneven(RtState *st, RtDistGroup *pg, RtSlot *in, RtSlot *out, ncclDataType_t ndt,
                                         ncclRedOp_t nop, char *errcode, char *errbuf, size_t errsz);
static void rt_nccl_abort_comm(RtDistGroup *pg);
static bool rt_nccl_preconnect(RtState *st, RtDistGroup *pg, char *errcode, char *errbuf, size_t errsz);
static bool rt_nccl_comm_ensure_bf16_mod(RtState *st, RtDistGroup *pg,
                                         char *errcode, char *errbuf, size_t errsz);
static bool rt_dma_rmsnorm_ensure_fn(RtState *st);

/* Probes actual per-rank device readiness for optional PTX modules (BF16 cast & fallback RMSNorm)
 * before the bounded DIST_INIT handshake so heterogeneous/failed-load ranks never diverge at collective entry. */
static uint8_t rt_dist_probe_local_ptx_caps(RtState *st, RtDistGroup *pg) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing) return 0u;
    if (st->cu.cuCtxSetCurrent && st->cu.ctx) {
        if (st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS) return 0u;
    }
    uint8_t caps = 0u;
    char ec[32], eb[128];
    if (pg && rt_nccl_comm_ensure_bf16_mod(st, pg, ec, eb, sizeof(eb))) {
        caps |= RT_DIST_CAP_BF16_CAST;
    }
    if (rt_dma_rmsnorm_ensure_fn(st)) {
        caps |= RT_DIST_CAP_FB_RMSNORM;
    }
    return caps;
}

static void rt_dist_init_cleanup_bf16(RtState *st, RtDistGroup *pg) {
    (void)st;
    if (!pg) return;
    /* Context-owned st->cu.dist_bf16_cast_mod is unloaded once on rt_cuda_destroy. */
    pg->fn_f32_to_bf16 = NULL;
    pg->fn_bf16_to_f32 = NULL;
    pg->ptx_group_caps = 0u;
}
static void rt_p2p_ar_teardown(RtState *st, RtDistGroup *pg);
static bool rt_p2p_ar_free_group(RtState *st, RtDistGroup *pg, bool do_barrier, int64_t barrier_cap_ms,
                                 char *errcode, char *errbuf, size_t errsz);
static bool rt_p2p_ar_check_poison(RtState *st, char *errcode, char *errbuf, size_t errsz);
static void rt_p2p_ar_clear_ctrl(int pg_id);
static bool rt_dist_group_foreign(int i);
static void rt_p2p_ar_on_stream_free(CUstream stream);
static void rt_p2p_ar_on_stream_sync(CUstream stream);
static bool rt_p2p_ar_order_before_graph(RtState *st, CUstream stream, char *errcode, char *errbuf, size_t errsz);
static void rt_p2p_ar_unload_mod(RtState *st);
static void rt_nccl_comm_free_group(RtState *st, RtDistGroup *pg);
static ncclResult_t (*rt_nccl_p2p_abort_fn(bool resolve))(ncclComm_t);
static bool rt_nccl_comm_order_sync_op(RtState *st, RtDistGroup *pg,
                                       char *errcode, char *errbuf, size_t errsz);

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

static bool dist_normalize_host(const char *host, char *buf, size_t bufsz, bool *out_bracketed) {
    if (out_bracketed) *out_bracketed = false;
    if (!buf || bufsz < 2) return false;
    if (!host || !host[0]) {
        buf[0] = '\0';
        return true;
    }
    size_t len = strlen(host);
    if (host[0] == '[') {
        if (len < 3 || host[len - 1] != ']') return false;
        size_t inner = len - 2;
        if (inner >= bufsz) return false;
        bool has_colon = false;
        for (size_t i = 1; i < len - 1; ++i) {
            if (host[i] == '[' || host[i] == ']') return false;
            if (host[i] == ':') has_colon = true;
        }
        if (!has_colon) return false; /* RFC 3986 brackets apply only to IPv6 literals */
        memcpy(buf, host + 1, inner);
        buf[inner] = '\0';
        if (out_bracketed) *out_bracketed = true;
        return true;
    }
    if (len >= bufsz || strchr(host, '[') != NULL || strchr(host, ']') != NULL) return false;
    memcpy(buf, host, len + 1);
    return true;
}

/* True for 0.0.0.0, :: and ::ffff:0.0.0.0, the addresses connect() silently turns into loopback. */
static bool dist_sockaddr_is_unspec(const struct sockaddr *sa) {
    if (!sa) return false;
    if (sa->sa_family == AF_INET) return ((const struct sockaddr_in *)sa)->sin_addr.s_addr == htonl(INADDR_ANY);
    if (sa->sa_family != AF_INET6) return false;
    const struct in6_addr *a = &((const struct sockaddr_in6 *)sa)->sin6_addr;
    if (IN6_IS_ADDR_UNSPECIFIED(a)) return true;
    return IN6_IS_ADDR_V4MAPPED(a) && a->s6_addr[12] == 0 && a->s6_addr[13] == 0 && a->s6_addr[14] == 0 &&
           a->s6_addr[15] == 0;
}

/* Classifies every numeric spelling getaddrinfo accepts (inet_aton forms such as "0" or "0x0", IPv4-mapped
 * "::ffff:0.0.0.0", scope ids such as "::%1"): v6 for "::", v4 for 0.0.0.0 however written. */
static void dist_host_is_unspec(const char *hbuf, bool *out_v4, bool *out_v6) {
    if (out_v4) *out_v4 = false;
    if (out_v6) *out_v6 = false;
    if (!hbuf || !hbuf[0]) return;
    struct addrinfo hints, *res = NULL;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_flags = AI_NUMERICHOST;
    if (getaddrinfo(hbuf, NULL, &hints, &res) != 0 || !res) return;
    for (const struct addrinfo *ai = res; ai; ai = ai->ai_next) {
        if (!dist_sockaddr_is_unspec(ai->ai_addr)) continue;
        if (ai->ai_family == AF_INET6 && IN6_IS_ADDR_UNSPECIFIED(&((const struct sockaddr_in6 *)ai->ai_addr)->sin6_addr)) {
            if (out_v6) *out_v6 = true;
        } else if (out_v4) {
            *out_v4 = true;
        }
    }
    freeaddrinfo(res);
}

static int dist_bind_addrlist(const struct addrinfo *res, bool dualstack_v6, int *out_err) {
    int last_err = EADDRNOTAVAIL;
    for (const struct addrinfo *ai = res; ai; ai = ai->ai_next) {
        if (ai->ai_family != AF_INET && ai->ai_family != AF_INET6) continue;
        int s = rt_socket_cloexec(ai->ai_family, ai->ai_socktype, false);
        if (s < 0) {
            last_err = errno;
            continue;
        }
        int one = 1;
        (void)setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
        if (ai->ai_family == AF_INET6 && dualstack_v6) {
            int zero = 0;
            (void)setsockopt(s, IPPROTO_IPV6, IPV6_V6ONLY, &zero, sizeof(zero));
        }
        if (bind(s, ai->ai_addr, ai->ai_addrlen) == 0 && listen(s, RT_DIST_MAX_WORLD) == 0) {
            return s;
        }
        last_err = errno;
        close(s);
    }
    if (out_err) *out_err = last_err;
    return -1;
}

static int dist_listen_tcp(const char *host, int port, int *out_port, char *errbuf, size_t errsz) {
    if (port < 0 || port > 65535) {
        snprintf(errbuf, errsz, "invalid listen port: %d", port);
        return -1;
    }
    char hbuf[256];
    bool bracketed = false;
    if (!dist_normalize_host(host, hbuf, sizeof(hbuf), &bracketed)) {
        snprintf(errbuf, errsz, "invalid listen host: %s", host ? host : "");
        return -1;
    }
    char port_s[16];
    snprintf(port_s, sizeof(port_s), "%d", port);

    bool unspec_v4 = false, unspec_v6 = false;
    dist_host_is_unspec(hbuf, &unspec_v4, &unspec_v6);
    bool wild_dual = (!hbuf[0] || unspec_v6 || strcmp(hbuf, "*") == 0);
    bool wild_v4 = unspec_v4;
    int fd = -1;
    int last_err = 0;
    int last_gai = 0;

    if (wild_dual) {
        struct addrinfo hints, *res = NULL;
        memset(&hints, 0, sizeof(hints));
        hints.ai_family = AF_INET6;
        hints.ai_socktype = SOCK_STREAM;
        hints.ai_flags = AI_PASSIVE;
        last_gai = getaddrinfo(NULL, port_s, &hints, &res);
        if (last_gai == 0 && res) {
            fd = dist_bind_addrlist(res, true, &last_err);
            freeaddrinfo(res);
            res = NULL;
        }
        /* Fall back to IPv4 wildcard ONLY when IPv6 is unavailable on an IPv4-only kernel;
         * NEVER mask EADDRINUSE on any wildcard spelling (NULL, "", "*", "::"). */
        if (fd < 0 && (last_gai != 0 ||
                       last_err == EAFNOSUPPORT || last_err == EPROTONOSUPPORT ||
                       last_err == EADDRNOTAVAIL)) {
            memset(&hints, 0, sizeof(hints));
            hints.ai_family = AF_INET;
            hints.ai_socktype = SOCK_STREAM;
            hints.ai_flags = AI_PASSIVE;
            last_gai = getaddrinfo(NULL, port_s, &hints, &res);
            if (last_gai == 0 && res) {
                fd = dist_bind_addrlist(res, false, &last_err);
                freeaddrinfo(res);
                res = NULL;
            }
        }
    } else if (wild_v4) {
        struct addrinfo hints, *res = NULL;
        memset(&hints, 0, sizeof(hints));
        hints.ai_family = AF_INET;
        hints.ai_socktype = SOCK_STREAM;
        hints.ai_flags = AI_PASSIVE;
        last_gai = getaddrinfo(NULL, port_s, &hints, &res);
        if (last_gai == 0 && res) {
            fd = dist_bind_addrlist(res, false, &last_err);
            freeaddrinfo(res);
            res = NULL;
        }
    } else {
        struct addrinfo hints, *res = NULL;
        memset(&hints, 0, sizeof(hints));
        hints.ai_family = bracketed ? AF_INET6 : AF_UNSPEC;
        hints.ai_socktype = SOCK_STREAM;
        if (bracketed) hints.ai_flags = AI_NUMERICHOST;
        last_gai = getaddrinfo(hbuf, port_s, &hints, &res);
        if (last_gai == 0 && res) {
            fd = dist_bind_addrlist(res, false, &last_err);
            freeaddrinfo(res);
            res = NULL;
        }
    }

    if (fd < 0) {
        if (last_gai != 0) {
            snprintf(errbuf, errsz, "getaddrinfo(%.96s:%d) failed: %.96s",
                     hbuf[0] ? hbuf : "::", port, gai_strerror(last_gai));
        } else {
            snprintf(errbuf, errsz, "bind/listen(%.96s:%d) failed: %.96s",
                     hbuf[0] ? hbuf : "::", port, strerror(last_err));
        }
        return -1;
    }
    if (out_port) {
        struct sockaddr_storage bound;
        socklen_t blen = sizeof(bound);
        if (getsockname(fd, (struct sockaddr *)&bound, &blen) != 0) {
            snprintf(errbuf, errsz, "getsockname failed: %s", strerror(errno));
            close(fd);
            return -1;
        }
        if (bound.ss_family == AF_INET) {
            *out_port = (int)ntohs(((const struct sockaddr_in *)&bound)->sin_port);
        } else if (bound.ss_family == AF_INET6) {
            *out_port = (int)ntohs(((const struct sockaddr_in6 *)&bound)->sin6_port);
        } else {
            snprintf(errbuf, errsz, "getsockname returned unsupported family: %d", (int)bound.ss_family);
            close(fd);
            return -1;
        }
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
        int cfd = rt_accept_cloexec(listen_fd);
        if (cfd < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            return -1;
        }
        return cfd;
    }
}

static int dist_connect_retry(const char *host, int port, int64_t deadline, bool *timed_out) {
    if (timed_out) *timed_out = false;
    if (port < 1 || port > 65535) return -1;

    char hbuf[256];
    bool bracketed = false;
    if (!dist_normalize_host(host, hbuf, sizeof(hbuf), &bracketed)) return -1;
    bool unspec_v4 = false, unspec_v6 = false;
    dist_host_is_unspec(hbuf, &unspec_v4, &unspec_v6);
    if (strcmp(hbuf, "*") == 0 || unspec_v4 || unspec_v6) {
        return -1; /* wildcard addresses are listen-only, not valid connect targets */
    }
    const char *target = hbuf[0] ? hbuf : "127.0.0.1";
    char port_s[16];
    snprintf(port_s, sizeof(port_s), "%d", port);

    struct addrinfo hints;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = bracketed ? AF_INET6 : AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    if (bracketed) hints.ai_flags = AI_NUMERICHOST;
    struct addrinfo *res = NULL;
    for (;;) {
        int gai = getaddrinfo(target, port_s, &hints, &res);
        if (gai == 0 && res) break;
        if (res) { freeaddrinfo(res); res = NULL; }
        if (gai != EAI_AGAIN) return -1;
        int64_t rem = deadline - dist_now_ms();
        if (rem <= 0) {
            if (timed_out) *timed_out = true;
            return -1;
        }
        struct timespec sl;
        int sleep_ms = (rem < 25) ? (int)rem : 25;
        sl.tv_sec = 0;
        sl.tv_nsec = (long)sleep_ms * 1000000L;
        nanosleep(&sl, NULL);
    }
    for (const struct addrinfo *ai = res; ai; ai = ai->ai_next) {
        if (dist_sockaddr_is_unspec(ai->ai_addr)) {
            freeaddrinfo(res);
            return -1; /* a host that resolves to a wildcard address (any spelling or name) is listen-only */
        }
    }

    for (;;) {
        int64_t rem = deadline - dist_now_ms();
        if (rem <= 0) {
            freeaddrinfo(res);
            if (timed_out) *timed_out = true;
            return -1;
        }
        for (const struct addrinfo *ai = res; ai; ai = ai->ai_next) {
            if (ai->ai_family != AF_INET && ai->ai_family != AF_INET6) continue;
            rem = deadline - dist_now_ms();
            if (rem <= 0) {
                freeaddrinfo(res);
                if (timed_out) *timed_out = true;
                return -1;
            }
            int fd = rt_socket_cloexec(ai->ai_family, ai->ai_socktype, true);
            if (fd < 0) continue;
            int r = connect(fd, ai->ai_addr, ai->ai_addrlen);
            if (r == 0) {
                freeaddrinfo(res);
                dist_set_nonblock(fd, false);
                return fd;
            }
            if (errno == EINPROGRESS) {
                int64_t cap_ms = ai->ai_next ? 500 : 2000;
                int64_t attempt_dl = dist_now_ms() + ((rem < cap_ms) ? rem : cap_ms);
                for (;;) {
                    int64_t p_rem = attempt_dl - dist_now_ms();
                    if (p_rem <= 0) break;
                    struct pollfd pfd;
                    pfd.fd = fd;
                    pfd.events = POLLOUT;
                    pfd.revents = 0;
                    int pr = poll(&pfd, 1, (int)(p_rem > INT_MAX ? INT_MAX : p_rem));
                    if (pr < 0) {
                        if (errno == EINTR) continue;
                        break;
                    }
                    if (pr > 0) {
                        int so_err = 0;
                        socklen_t slen = sizeof(so_err);
                        if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &so_err, &slen) == 0 && so_err == 0) {
                            freeaddrinfo(res);
                            dist_set_nonblock(fd, false);
                            return fd;
                        }
                    }
                    break;
                }
            }
            close(fd);
        }
        rem = deadline - dist_now_ms();
        if (rem <= 0) {
            freeaddrinfo(res);
            if (timed_out) *timed_out = true;
            return -1;
        }
        struct timespec sl;
        int sleep_ms = (rem < 25) ? (int)rem : 25;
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

/* ncclMax uses fmax semantics (a NaN operand loses to a number); match it so TCP and NCCL agree. */
static inline float dist_max_f32(float a, float b) {
    return isnan(a) ? b : (isnan(b) ? a : rt_max_f32(a, b));
}

static inline double dist_max_f64(double a, double b) {
    return isnan(a) ? b : (isnan(b) ? a : rt_max_f64(a, b));
}

static void dist_reduce_inplace(void *dst, const void *src, int64_t n, RtDtype dt, int red_op) {
    /* red_op: 0=sum, 1=mean (accumulates as sum), 2=max */
    if (n <= 0) return;
    if (dt == DT_F32) {
        float *d = (float *)dst;
        const float *s = (const float *)src;
        if (red_op == 2) {
            int64_t i = 0;
#if defined(__AVX512F__)
            for (; i <= n - 16; i += 16) {
                __m512 a = _mm512_loadu_ps(d + i), b = _mm512_loadu_ps(s + i);
                /* Right NaN loses unless left is also NaN. For ties keep left,
                 * except when right has a positive sign and left a negative one. */
                __mmask16 a_nan = _mm512_cmp_ps_mask(a, a, _CMP_UNORD_Q);
                __mmask16 b_nan = _mm512_mask_cmp_ps_mask((__mmask16)~a_nan, b, b, _CMP_UNORD_Q);
                __mmask16 numeric = (__mmask16)~(a_nan | b_nan);
                __mmask16 gt = _mm512_mask_cmp_ps_mask(numeric, a, b, _CMP_GT_OQ);
                __mmask16 tie = _mm512_mask_cmp_ps_mask(numeric, a, b, _CMP_EQ_OQ);
                __m512i sign = _mm512_set1_epi32(INT32_MIN);
                __mmask16 neg_a = _mm512_test_epi32_mask(_mm512_castps_si512(a), sign);
                __mmask16 neg_b = _mm512_test_epi32_mask(_mm512_castps_si512(b), sign);
                __mmask16 keep_a = b_nan | gt | (tie & (~neg_a | neg_b));
                _mm512_storeu_ps(d + i, _mm512_mask_blend_ps(keep_a, b, a));
            }
#endif
            for (; i < n; ++i) d[i] = dist_max_f32(d[i], s[i]);
        } else {
            for (int64_t i = 0; i < n; ++i) d[i] += s[i];
        }
    } else if (dt == DT_F64) {
        double *d = (double *)dst;
        const double *s = (const double *)src;
        if (red_op == 2) {
            int64_t i = 0;
#if defined(__AVX512F__)
            for (; i <= n - 8; i += 8) {
                __m512d a = _mm512_loadu_pd(d + i), b = _mm512_loadu_pd(s + i);
                __mmask8 a_nan = _mm512_cmp_pd_mask(a, a, _CMP_UNORD_Q);
                __mmask8 b_nan = _mm512_mask_cmp_pd_mask((__mmask8)~a_nan, b, b, _CMP_UNORD_Q);
                __mmask8 numeric = (__mmask8)~(a_nan | b_nan);
                __mmask8 gt = _mm512_mask_cmp_pd_mask(numeric, a, b, _CMP_GT_OQ);
                __mmask8 tie = _mm512_mask_cmp_pd_mask(numeric, a, b, _CMP_EQ_OQ);
                __m512i sign = _mm512_set1_epi64(INT64_MIN);
                __mmask8 neg_a = _mm512_test_epi64_mask(_mm512_castpd_si512(a), sign);
                __mmask8 neg_b = _mm512_test_epi64_mask(_mm512_castpd_si512(b), sign);
                __mmask8 keep_a = b_nan | gt | (tie & (~neg_a | neg_b));
                _mm512_storeu_pd(d + i, _mm512_mask_blend_pd(keep_a, b, a));
            }
#endif
            for (; i < n; ++i) d[i] = dist_max_f64(d[i], s[i]);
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
                d[i] = rt_f32_to_f16(dist_max_f32(rt_f16_to_f32(d[i]), rt_f16_to_f32(s[i])));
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
                d[i] = rt_f32_to_bf16(dist_max_f32(rt_bf16_to_f32(d[i]), rt_bf16_to_f32(s[i])));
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

/* ncclAvg on floating types is a pre-multiplied sum; sum-then-divide overflows to Inf for
 * finite inputs near the type maximum. Integer mean stays sum-then-divide (as in NCCL). */
static void dist_premul_mean_inplace(void *dst, int64_t n, RtDtype dt, int W) {
    if (n <= 0 || W <= 1) return;
    if (dt == DT_F32) {
        float *d = (float *)dst;
        float sc = 1.0f / (float)W;
        for (int64_t i = 0; i < n; ++i) d[i] *= sc;
    } else if (dt == DT_F64) {
        double *d = (double *)dst;
        double sc = 1.0 / (double)W;
        for (int64_t i = 0; i < n; ++i) d[i] *= sc;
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

static void rt_dist_abort_group_consistent(RtDistGroup *pg) {
    if (!pg) return;
    bool was_aborted = pg->aborted;
    rt_dist_abort_group(pg);
    if (!was_aborted) pg->abort_graceful = true;
    pg->fx_lane_reported = true;
}

#include "rt_dist_fast.h"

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

/* Ring preflight for QComms collectives: validates schedule agreement (pg_id,
 * seq_num, op_code, dtype, qmode, |row_dim|) while allowing ranks to propagate
 * a negative meta1 (-row_dim) on local data validation errors (e.g. NaN/Inf in
 * int8 input). All W-1 ring steps complete before returning so TCP streams stay
 * synchronized and the process group remains healthy for subsequent collectives. */
static bool dist_preflight_ring_qcomms(RtDistGroup *pg, const DistPreflight *local,
                                       int64_t expected_row_dim, int64_t deadline,
                                       bool *out_data_err,
                                       char *errcode, char *errbuf, size_t errsz) {
    bool any_data_err = (local->meta1 < 0);
    if (pg->world_size <= 1) {
        if (out_data_err) *out_data_err = any_data_err;
        return true;
    }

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
        int64_t rdim = (recv_pf.meta1 == INT64_MIN) ? -1
                       : (recv_pf.meta1 < 0 ? -recv_pf.meta1 : recv_pf.meta1);
        if (recv_pf.pg_id != local->pg_id ||
            recv_pf.seq_num != local->seq_num ||
            recv_pf.op_code != local->op_code ||
            recv_pf.meta2 != local->meta2 ||
            recv_pf.meta3 != local->meta3 ||
            rdim != expected_row_dim) {
            rt_dist_abort_group(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "collective schedule mismatch (seq=%" PRId64 " vs %" PRId64 ", op=%d vs %d)",
                     local->seq_num, recv_pf.seq_num, local->op_code, recv_pf.op_code);
            return false;
        }
        if (recv_pf.meta1 < 0) any_data_err = true;
        send_pf = recv_pf;
    }
    if (out_data_err) *out_data_err = any_data_err;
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

static void rt_dist_close_group_ex(RtDistGroup *pg, bool cap_blocked) {
    if (!pg->active) return;
    pg->owner = NULL;
    if (pg->is_nccl) rt_os_group_closing((int)(pg - g_dist_groups));
    if (pg->is_nccl) rt_hr_group_closing((int)(pg - g_dist_groups));
    if (pg->is_nccl) rt_dma_group_closing((int)(pg - g_dist_groups));
    if (pg->send_fd >= 0) { close(pg->send_fd); pg->send_fd = -1; }
    if (pg->recv_fd >= 0) { close(pg->recv_fd); pg->recv_fd = -1; }
    if (pg->is_nccl && pg->nccl_comm && g_nccl.loaded) {
        /* ncclCommDestroy waits for in-flight device work and calls cudaDeviceSynchronize;
         * under stuck capture or an already-aborted group, use ncclCommAbort or quarantine the
         * communicator in the process-lifetime deferred owner rather than blocking/syncing. */
        bool must_abort = cap_blocked || pg->aborted;
        ncclResult_t (*fn_abort)(ncclComm_t) =
            g_nccl.ncclCommAbort ? g_nccl.ncclCommAbort : rt_nccl_p2p_abort_fn(must_abort);
        if (must_abort) {
            if (fn_abort) {
                (void)fn_abort(pg->nccl_comm);
            } else {
                (void)rt_cublas_defer_stuck_handle((void *)pg->nccl_comm);
            }
        } else if (g_nccl.ncclCommDestroy) {
            (void)g_nccl.ncclCommDestroy(pg->nccl_comm);
        }
        pg->nccl_comm = NULL;
    }
    pg->active = false;
    pg->aborted = false;
    int idx = (int)(pg - g_dist_groups);
    if (idx >= 0 && idx < RT_MAX_DIST_GROUPS) g_dist_close_gen[idx]++;
}

static void rt_dist_close_group(RtDistGroup *pg) {
    rt_dist_close_group_ex(pg, false);
}

static void rt_dist_cleanup_all(RtState *st) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    rt_fx_shutdown(st);
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dist_groups[i].active) {
            char ec[64] = {0}, eb[256] = {0};
            (void)rt_p2p_ar_free_group(st, &g_dist_groups[i], true, 2000, ec, eb, sizeof(eb));
            rt_nccl_comm_free_group(st, &g_dist_groups[i]);
            rt_dist_close_group_ex(&g_dist_groups[i], cap_blocked);
        }
    }
    rt_p2p_ar_unload_mod(st);
}

/* Releases the process groups one in-process context created (its destroy while other contexts stay live). */
static void rt_dist_cleanup_owner(RtState *st) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (g_dist_groups[i].active && g_dist_groups[i].owner == (const void *)st) {
            char ec[64] = {0}, eb[256] = {0};
            (void)rt_p2p_ar_free_group(st, &g_dist_groups[i], true, 2000, ec, eb, sizeof(eb));
            /* Same teardown as rt_dist_cleanup_all: drain the comm stream and release its wire buffers and events. */
            rt_nccl_comm_free_group(st, &g_dist_groups[i]);
            rt_dist_close_group_ex(&g_dist_groups[i], cap_blocked);
            /* Like rt_dist_destroy: a latched P2P watchdog / stale-replay flag must not fail a surviving context
             * once the slot reads inactive (the control block itself outlives the group until cleanup_all). */
            rt_p2p_ar_clear_ctrl(i);
        }
    }
}

/* True when pg_id names an active group the calling context owns (another context's group reads as inactive). */
static bool rt_dist_group_live(int pg_id) {
    return pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS && g_dist_groups[pg_id].active &&
           g_dist_groups[pg_id].owner == g_rt_reg_owner;
}

/* True when slot i holds an active group another in-process context owns: process-wide scans (abort epochs,
 * P2P ordering and poison checks) must skip it, so no context can tear down, order on or fail on it. */
static bool rt_dist_group_foreign(int i) {
    return i >= 0 && i < RT_MAX_DIST_GROUPS && g_dist_groups[i].active && g_dist_groups[i].owner != g_rt_reg_owner;
}

static RtDistGroup *rt_dist_get_group(int pg_id, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_dist_group_live(pg_id)) {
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

/* Waits for queued NCCL work, bounded by the group timeout (S7). Unified with S17's
 * rt_nccl_wait (rt_nccl_p2p.h): cuStreamQuery polling + ncclCommGetAsyncError (with S7's
 * peer-teardown grace window); on timeout or an asynchronous NCCL error the communicator is
 * aborted, so an absent/dead/mismatched peer cannot wedge the daemon in cuStreamSynchronize. */
static bool dist_nccl_wait(RtState *st, RtDistGroup *pg, const char *what,
                           char *errcode, char *errbuf, size_t errsz) {
    return rt_nccl_wait(st, pg, what, errcode, errbuf, errsz);
}

/* NCCL counterpart of dist_preflight_ring: all-gathers every rank's DistPreflight record so
 * that seq/op/dtype/numel mismatches are detected identically on all ranks before the real
 * collective is enqueued (NCCL itself hangs or corrupts memory on mismatched calls). */
static bool dist_nccl_preflight(RtState *st, RtDistGroup *pg, const DistPreflight *local,
                                bool check_meta1, int64_t *out_numels,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!rt_nccl_comm_order_sync_op(st, pg, errcode, errbuf, errsz)) return false;
    if (rt_fx_enabled(st)) return rt_fx_exchange(st, pg, local, check_meta1, out_numels, NULL, NULL, errcode, errbuf, errsz);
    int W = pg->world_size;
    if (out_numels) out_numels[pg->rank] = local->meta1;
    if (W <= 1) return true;
    const size_t rec = sizeof(DistPreflight);
    uint64_t h = 0;
    int slot = rt_alloc_slot(st, DT_U8, (int64_t)(rec * (size_t)W), &h, errbuf, errsz);
    if (slot < 0) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *s = &st->slots[slot];
    uint8_t *base = s->is_cuda ? (uint8_t *)(uintptr_t)s->dev_ptr : (uint8_t *)s->host_ptr;
    uint8_t *mine = base + (size_t)pg->rank * rec;
    DistPreflight all[RT_DIST_MAX_WORLD];
    if (s->is_cuda) {
        if (st->cu.cuMemcpyHtoD_v2((CUdeviceptr)(uintptr_t)mine, local, rec) != CUDA_SUCCESS) {
            rt_free_slot_idx(st, slot);
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuMemcpyHtoD_v2 failed for NCCL preflight");
            return false;
        }
    } else {
        memcpy(mine, local, rec);
    }
    CUstream stream = st->is_cuda ? st->cu.stream : NULL;
    if (g_nccl.ncclAllGather(mine, base, rec, ncclUint8, pg->nccl_comm, stream) != ncclSuccess) {
        rt_free_slot_idx(st, slot);
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "NCCL preflight all-gather failed");
        return false;
    }
    if (!dist_nccl_wait(st, pg, "NCCL preflight", errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, slot);
        return false;
    }
    if (s->is_cuda) {
        if (st->cu.cuMemcpyDtoH_v2(all, s->dev_ptr, rec * (size_t)W) != CUDA_SUCCESS) {
            rt_free_slot_idx(st, slot);
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuMemcpyDtoH_v2 failed for NCCL preflight");
            return false;
        }
    } else {
        memcpy(all, base, rec * (size_t)W);
    }
    rt_free_slot_idx(st, slot);
    for (int i = 0; i < W; ++i) {
        const DistPreflight *p = &all[i];
        if (p->pg_id != local->pg_id || p->seq_num != local->seq_num ||
            p->op_code != local->op_code || p->meta2 != local->meta2 ||
            p->meta3 != local->meta3 || p->meta1 < 0 ||
            (check_meta1 && p->meta1 != local->meta1)) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_SCHEDULE_MISMATCH");
            snprintf(errbuf, errsz, "collective schedule mismatch with rank %d (seq=%" PRId64 " vs %" PRId64
                     ", op=%d vs %d, numel=%" PRId64 " vs %" PRId64 ")", i, local->seq_num, p->seq_num,
                     local->op_code, p->op_code, local->meta1, p->meta1);
            return false;
        }
        if (out_numels) out_numels[i] = p->meta1;
    }
    return true;
}

/* Collectives synchronize the stream and stage through host memory; inside a CUDA Graph
 * capture that sync fails and permanently poisons the session (and an NCCL peer that is
 * not capturing would block forever). Reject before touching the stream. */
static bool dist_reject_capture(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    int cap_st = rt_cuda_capture_state(st);
    if (cap_st > 0) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "dist operations cannot run during CUDA Graph capture");
        return true;
    }
    if (cap_st < 0) {
        st->poisoned = true;
        strcpy(errcode, "ERR_SESSION_POISONED");
        snprintf(errbuf, errsz, "CUDA stream fault detected during capture query");
        return true;
    }
    return false;
}

static bool rt_dist_init(RtState *st, int pg_id, int rank, int world_size,
                         const char *backend, const char *master_host, int master_port,
                         const char *auth_token, int timeout_ms,
                         char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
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
    pg->owner = g_rt_reg_owner;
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
        uint8_t local_caps = rt_dist_probe_local_ptx_caps(st, pg);
        uint8_t group_caps = local_caps;
        ncclUniqueId uid;
        memset(&uid, 0, sizeof(uid));
        /* ncclGetUniqueId spawns a bootstrap-root thread and listening socket that only exit
         * once all ranks join; for W > 1 create it only after every peer passed the handshake. */
        if (rank == 0 && world_size == 1) {
            if (g_nccl.ncclGetUniqueId(&uid) != ncclSuccess) {
                rt_dist_init_cleanup_bf16(st, pg);
                strcpy(errcode, "ERR_DIST_NCCL");
                snprintf(errbuf, errsz, "ncclGetUniqueId failed");
                return false;
            }
        }
        if (world_size > 1) {
            if (rank == 0) {
                int boot_fd = dist_listen_tcp(master_host, master_port, NULL, errbuf, errsz);
                if (boot_fd < 0) {
                    rt_dist_init_cleanup_bf16(st, pg);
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
                    uint32_t peer_raw = (uint32_t)h.ring_port;
                    if (memcmp(h.magic, RT_DIST_NCCL_MAGIC, 8) != 0 ||
                        h.pg_id != pg_id ||
                        h.rank <= 0 || h.rank >= world_size ||
                        seen[h.rank] ||
                        (peer_raw & RT_DIST_CAP_VALID) == 0u ||
                        !dist_ct_eq(h.auth_token, pg->auth_token, sizeof(h.auth_token))) {
                        uint8_t reject = 0;
                        int64_t rdl = dist_now_ms() + 500;
                        (void)dist_send_exact(cfd, &reject, 1, rdl, NULL);
                        close(cfd);
                        strcpy(errcode, "ERR_DIST_AUTH");
                        snprintf(errbuf, errsz, "nccl bootstrap auth/rank/pg_id/protocol verification failed");
                        boot_ok = false;
                        break;
                    }
                    group_caps &= (uint8_t)(peer_raw & 0x3fu);
                    seen[h.rank] = true;
                    peer_fds[h.rank] = cfd;
                }
                close(boot_fd);
                if (boot_ok && g_nccl.ncclGetUniqueId(&uid) != ncclSuccess) {
                    strcpy(errcode, "ERR_DIST_NCCL");
                    snprintf(errbuf, errsz, "ncclGetUniqueId failed");
                    boot_ok = false;
                }
                if (boot_ok) {
                    /* Bit 7 = RT_DIST_CAP_VALID (mutual protocol sentinel), bit 0 = 1 (accepted),
                     * bits 1..6 = group-wide intersected PTX capabilities. Legacy status==1 lacks bit 7. */
                    uint8_t ok_byte = (uint8_t)(RT_DIST_CAP_VALID | 1u | (uint8_t)((group_caps & 0x3fu) << 1));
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
                if (!boot_ok) {
                    rt_dist_init_cleanup_bf16(st, pg);
                    return false;
                }
            } else {
                bool timed_out = false;
                int cfd = dist_connect_retry(master_host, master_port, deadline, &timed_out);
                if (cfd < 0) {
                    rt_dist_init_cleanup_bf16(st, pg);
                    strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                    snprintf(errbuf, errsz, "nccl bootstrap connect failed");
                    return false;
                }
                DistHello h;
                memset(&h, 0, sizeof(h));
                memcpy(h.magic, RT_DIST_NCCL_MAGIC, 8);
                h.pg_id = (int32_t)pg_id;
                h.rank = (int32_t)rank;
                h.ring_port = (int32_t)(RT_DIST_CAP_VALID | local_caps);
                memcpy(h.auth_token, pg->auth_token, sizeof(h.auth_token));
                uint8_t status = 0;
                if (!dist_send_exact(cfd, &h, sizeof(h), deadline, &timed_out) ||
                    !dist_recv_exact(cfd, &status, 1, deadline, &timed_out)) {
                    close(cfd);
                    rt_dist_init_cleanup_bf16(st, pg);
                    strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                    snprintf(errbuf, errsz, "nccl bootstrap handshake failed");
                    return false;
                }
                if ((status & (uint8_t)(RT_DIST_CAP_VALID | 1u)) != (uint8_t)(RT_DIST_CAP_VALID | 1u)) {
                    close(cfd);
                    rt_dist_init_cleanup_bf16(st, pg);
                    strcpy(errcode, "ERR_DIST_AUTH");
                    snprintf(errbuf, errsz, "nccl bootstrap rejected or incompatible master protocol");
                    return false;
                }
                group_caps = (uint8_t)((status >> 1) & 0x3fu);
                if (!dist_recv_exact(cfd, &uid, sizeof(uid), deadline, &timed_out)) {
                    close(cfd);
                    rt_dist_init_cleanup_bf16(st, pg);
                    strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_IO");
                    snprintf(errbuf, errsz, "nccl bootstrap recv uid failed");
                    return false;
                }
                close(cfd);
            }
        }
        pg->ptx_group_caps = group_caps;
        if (st && st->is_cuda && st->cu.loaded && st->cu.cuCtxSetCurrent && st->cu.ctx) {
            if (st->cu.cuCtxSetCurrent(st->cu.ctx) != CUDA_SUCCESS) {
                rt_dist_init_cleanup_bf16(st, pg);
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "cuCtxSetCurrent failed before ncclCommInitRank");
                return false;
            }
        }
        if (g_nccl.ncclCommInitRank(&pg->nccl_comm, world_size, uid, rank) != ncclSuccess) {
            rt_dist_init_cleanup_bf16(st, pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclCommInitRank failed");
            return false;
        }
        if (!rt_nccl_preconnect(st, pg, errcode, errbuf, errsz)) {
            rt_dist_init_cleanup_bf16(st, pg);
            rt_nccl_abort_comm(pg);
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

/* Tears down process group pg_id. Refused during a CUDA Graph capture like every dist op: the
 * caller drains the comm stream first, and ncclCommDestroy waits for device work. */
static bool rt_dist_destroy(RtState *st, int pg_id, char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (!rt_dist_group_live(pg_id)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid or inactive pg_id %d", pg_id);
        return false;
    }
    char ec[64] = {0}, eb[256] = {0};
    (void)rt_p2p_ar_free_group(st, &g_dist_groups[pg_id], true, 0, ec, eb, sizeof(eb));
    rt_nccl_comm_free_group(st, &g_dist_groups[pg_id]);
    rt_dist_close_group(&g_dist_groups[pg_id]);
    rt_p2p_ar_clear_ctrl(pg_id);
    return true;
}

/* -------------------------------------------------------------------------
 * Collectives: ALLREDUCE, ALLGATHER, REDUCESCATTER, BROADCAST, BARRIER
 * ------------------------------------------------------------------------- */

/* Wave 7 host-reduced eager all-reduce (rt_dist_hostred.h): 0 = not taken, 1 = done, -1 = failed. */
static int rt_hr_allreduce(RtState *st, RtDistGroup *pg, DistPreflight *npf, RtSlot *in, RtSlot *out, int red_op,
                           char *errcode, char *errbuf, size_t errsz);

static bool rt_dist_allreduce_into(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                                   uint64_t in_h, uint64_t into_h, uint64_t *out_h,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st && st->is_cuda && st->cu.is_capturing) {
        return rt_dist_graph_capture_allreduce(st, pg_id, seq_num, op_str, in_h, into_h, out_h, errcode, errbuf, errsz);
    }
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

    int out_slot = -1;
    RtSlot *out = NULL;
    if (into_h) {
        out = rt_lookup_handle(st, into_h);
        if (!out || out->is_mmap || rt_slot_is_readonly(out) ||
            out->dtype != in->dtype || out->numel != in->numel || out->is_cuda != in->is_cuda) {
            strcpy(errcode, out ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "bad DIST_ALLREDUCE into handle");
            return false;
        }
        *out_h = into_h;
    } else {
        out_slot = rt_alloc_slot(st, in->dtype, in->numel, out_h, errbuf, errsz);
        if (out_slot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        out = &st->slots[out_slot];
    }

    if (pg->is_nccl) {
        ncclRedOp_t nop = (red_op == 0) ? ncclSum : (red_op == 1 ? ncclAvg : ncclMax);
        const void *sb = in->is_cuda ? (const void *)(uintptr_t)in->dev_ptr : in->host_ptr;
        void *rb = out->is_cuda ? (void *)(uintptr_t)out->dev_ptr : out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        DistPreflight npf = { pg_id, 1, seq_num, in->numel, (int32_t)in->dtype, red_op };
        /* Wave 7: large f32 / bf16 sums on the opt-in host-reduced path (ALIEN_ML_DIST_HOSTRED_BYTES). */
        int hr = rt_hr_allreduce(st, pg, &npf, in, out, red_op, errcode, errbuf, errsz);
        if (hr != 0) {
            if (hr < 0) {
                if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
                if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            }
            return hr > 0;
        }
        int fx = rt_fx_allreduce(st, pg, &npf, in, out, ndt, nop, errcode, errbuf, errsz);
        if (fx != 0) {
            if (fx < 0 && out_slot >= 0) rt_free_slot_idx(st, out_slot);
            return fx > 0;
        }
        if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
            if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            return false;
        }
        if (g_nccl.ncclAllReduce(sb, rb, (size_t)in->numel, ndt, nop, pg->nccl_comm, stream) != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclAllReduce failed");
            return false;
        }
        if (!dist_nccl_wait(st, pg, "ncclAllReduce", errcode, errbuf, errsz)) {
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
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
            if (red_op == 1) dist_premul_mean_inplace(f32_acc, in->numel, DT_F32, W);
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
                             my_end - my_start, in->dtype, 1);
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
            if (red_op == 1) dist_premul_mean_inplace(buf, in->numel, in->dtype, W);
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
        if (red_op == 1 && (in->dtype == DT_I32 || in->dtype == DT_I64)) {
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

static inline bool rt_dist_allreduce(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                              uint64_t in_h, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    return rt_dist_allreduce_into(st, pg_id, seq_num, op_str, in_h, 0, out_h, errcode, errbuf, errsz);
}

static bool rt_dist_allgather_into(RtState *st, int pg_id, int64_t seq_num,
                                   uint64_t in_h, uint64_t into_h, uint64_t *out_h,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st && st->is_cuda && st->cu.is_capturing) {
        return rt_dist_graph_capture_allgather(st, pg_id, seq_num, in_h, into_h, out_h, errcode, errbuf, errsz);
    }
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
        int64_t ag_numels[RT_DIST_MAX_WORLD];
        DistPreflight npf = { pg_id, 2, seq_num, in->numel, (int32_t)in->dtype, 0 };
        if (!dist_nccl_preflight(st, pg, &npf, false, ag_numels, errcode, errbuf, errsz)) {
            if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            return false;
        }
        if (into_h) {
            int64_t total = 0;
            for (int i = 0; i < W; ++i) total += ag_numels[i];
            RtSlot *out = rt_lookup_handle(st, into_h);
            if (!out || out->dtype != in->dtype || out->numel != total || !out->is_cuda || !in->is_cuda) {
                strcpy(errcode, out ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
                snprintf(errbuf, errsz, "bad DIST_ALLGATHER into handle");
                return false;
            }
            bool even = true;
            for (int i = 0; i < W; ++i) if (ag_numels[i] != in->numel) even = false;
            if (!even) {
                strcpy(errcode, "ERR_INVALID_ARG");
                snprintf(errbuf, errsz, "DIST_ALLGATHER into requires equal counts");
                return false;
            }
            if (g_nccl.ncclAllGather((const void *)(uintptr_t)in->dev_ptr, (void *)(uintptr_t)out->dev_ptr,
                                     (size_t)in->numel, ndt, pg->nccl_comm, st->cu.stream) != ncclSuccess) {
                rt_nccl_abort_comm(pg);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
                snprintf(errbuf, errsz, "ncclAllGather failed");
                return false;
            }
            if (!dist_nccl_wait(st, pg, "ncclAllGather", errcode, errbuf, errsz)) return false;
            *out_h = into_h;
            return true;
        }
        return rt_nccl_allgather_counts(st, pg, in, ndt, ag_numels, out_h, errcode, errbuf, errsz);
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

static inline bool rt_dist_allgather(RtState *st, int pg_id, int64_t seq_num,
                              uint64_t in_h, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    return rt_dist_allgather_into(st, pg_id, seq_num, in_h, 0, out_h, errcode, errbuf, errsz);
}

static bool rt_dist_reducescatter_into(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                                       uint64_t in_h, uint64_t into_h, uint64_t *out_h,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (st && st->is_cuda && st->cu.is_capturing) {
        return rt_dist_graph_capture_reducescatter(st, pg_id, seq_num, op_str, in_h, into_h, out_h, errcode, errbuf, errsz);
    }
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
    int64_t my_start = dist_chunk_start(in->numel, r, W);
    int64_t my_end = dist_chunk_end(in->numel, r, W);
    int64_t my_numel = my_end - my_start;
    size_t es = rt_dtype_size(in->dtype);

    int out_slot = -1;
    RtSlot *out = NULL;
    if (into_h) {
        out = rt_lookup_handle(st, into_h);
        if (!out || out->dtype != in->dtype || out->numel != my_numel || out->is_cuda != in->is_cuda) {
            strcpy(errcode, out ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "bad DIST_REDUCESCATTER into handle");
            return false;
        }
        *out_h = into_h;
    } else {
        out_slot = rt_alloc_slot(st, in->dtype, my_numel, out_h, errbuf, errsz);
        if (out_slot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        out = &st->slots[out_slot];
    }

    if (pg->is_nccl) {
        ncclRedOp_t nop = (red_op == 0) ? ncclSum : ncclAvg;
        const void *sb = in->is_cuda ? (const void *)(uintptr_t)in->dev_ptr : in->host_ptr;
        void *rb = out->is_cuda ? (void *)(uintptr_t)out->dev_ptr : out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        DistPreflight npf = { pg_id, 3, seq_num, in->numel, (int32_t)in->dtype, red_op };
        if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
            if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            return false;
        }
        /* Floor shards (S17): numel % W != 0 reduces onto [r*N/W, (r+1)*N/W) via grouped ncclReduce. */
        if ((in->numel % (int64_t)W) != 0) {
            if (!rt_nccl_reducescatter_uneven(st, pg, in, out, ndt, nop, errcode, errbuf, errsz)) {
                if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
                return false;
            }
            return true;
        }
        if (g_nccl.ncclReduceScatter(sb, rb, (size_t)my_numel, ndt, nop, pg->nccl_comm, stream) != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclReduceScatter failed");
            return false;
        }
        if (!dist_nccl_wait(st, pg, "ncclReduceScatter", errcode, errbuf, errsz)) {
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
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
            if (red_op == 1) dist_premul_mean_inplace(f32_acc, in->numel, DT_F32, W);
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
                             my_numel, in->dtype, 1);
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
            if (red_op == 1) dist_premul_mean_inplace(buf, in->numel, in->dtype, W);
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
            if (red_op == 1 && (in->dtype == DT_I32 || in->dtype == DT_I64)) {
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

static inline bool rt_dist_reducescatter(RtState *st, int pg_id, int64_t seq_num, const char *op_str,
                                  uint64_t in_h, uint64_t *out_h,
                                  char *errcode, char *errbuf, size_t errsz) {
    return rt_dist_reducescatter_into(st, pg_id, seq_num, op_str, in_h, 0, out_h, errcode, errbuf, errsz);
}

static bool rt_dist_broadcast_into(RtState *st, int pg_id, int64_t seq_num, int src_rank,
                                   uint64_t in_h, uint64_t into_h, uint64_t *out_h,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st && st->is_cuda && st->cu.is_capturing) {
        return rt_dist_graph_capture_broadcast(st, pg_id, seq_num, src_rank, in_h, into_h, out_h, errcode, errbuf, errsz);
    }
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

    int out_slot = -1;
    RtSlot *out = NULL;
    if (into_h) {
        out = rt_lookup_handle(st, into_h);
        if (!out || out->dtype != in->dtype || out->numel != in->numel || out->is_cuda != in->is_cuda) {
            strcpy(errcode, out ? "ERR_INVALID_ARG" : "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "bad DIST_BROADCAST into handle");
            return false;
        }
        *out_h = into_h;
    } else {
        out_slot = rt_alloc_slot(st, in->dtype, in->numel, out_h, errbuf, errsz);
        if (out_slot < 0) {
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        out = &st->slots[out_slot];
    }

    if (pg->is_nccl) {
        const void *sb = in->is_cuda ? (const void *)(uintptr_t)in->dev_ptr : in->host_ptr;
        void *rb = out->is_cuda ? (void *)(uintptr_t)out->dev_ptr : out->host_ptr;
        CUstream stream = (st && st->is_cuda) ? st->cu.stream : NULL;
        DistPreflight npf = { pg_id, 4, seq_num, in->numel, (int32_t)in->dtype, src_rank };
        if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
            if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            return false;
        }
        if (g_nccl.ncclBroadcast(sb, rb, (size_t)in->numel, ndt, src_rank, pg->nccl_comm, stream) != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclBroadcast failed");
            return false;
        }
        if (!dist_nccl_wait(st, pg, "ncclBroadcast", errcode, errbuf, errsz)) {
            if (out_slot >= 0) rt_free_slot_idx(st, out_slot);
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

static inline bool rt_dist_broadcast(RtState *st, int pg_id, int64_t seq_num, int src_rank,
                              uint64_t in_h, uint64_t *out_h,
                              char *errcode, char *errbuf, size_t errsz) {
    return rt_dist_broadcast_into(st, pg_id, seq_num, src_rank, in_h, 0, out_h, errcode, errbuf, errsz);
}

static bool rt_dist_barrier(RtState *st, int pg_id, int64_t seq_num,
                            char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (pg->is_nccl) {
        /* The preflight all-gather completes only after every rank joined (schedule check). */
        DistPreflight npf = { pg_id, 5, seq_num, 0, 0, 0 };
        if (!dist_nccl_preflight(st, pg, &npf, true, NULL, errcode, errbuf, errsz)) {
            if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            return false;
        }
        /* Then drain this rank's stream through one pooled NCCL op so a faulted stream is
         * reported by the barrier itself (a one-rank group has no preflight exchange). */
        uint64_t bh = 0;
        int bslot = rt_alloc_slot(st, DT_I32, 1, &bh, errbuf, errsz);
        if (bslot < 0) {
            rt_nccl_abort_comm(pg);
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
            return false;
        }
        RtSlot *bs = &st->slots[bslot];
        void *bbuf = bs->is_cuda ? (void *)(uintptr_t)bs->dev_ptr : bs->host_ptr;
        CUstream bstream = (st && st->is_cuda) ? st->cu.stream : NULL;
        if (bs->is_cuda && st->cu.cuMemsetD32Async(bs->dev_ptr, 0u, 1, bstream) != CUDA_SUCCESS) {
            rt_free_slot_idx(st, bslot);
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "failed to zero CUDA barrier buffer");
            return false;
        }
        if (g_nccl.ncclAllReduce(bbuf, bbuf, 1, ncclInt32, ncclSum, pg->nccl_comm, bstream) != ncclSuccess) {
            rt_free_slot_idx(st, bslot);
            rt_nccl_abort_comm(pg);
            strcpy(errcode, "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "ncclAllReduce barrier failed");
            return false;
        }
        bool bok = dist_nccl_wait(st, pg, "NCCL barrier", errcode, errbuf, errsz);
        rt_free_slot_idx(st, bslot);
        return bok;
    }
    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    DistPreflight pf = { pg_id, 5, seq_num, 0, 0, 0 };
    return dist_preflight_ring(pg, &pf, true, NULL, deadline, errcode, errbuf, errsz);
}

/* Explicit-stream non-blocking NCCL launcher (used by rt_cuda_streams.h for async comm overlap). */
static bool rt_dist_nccl_launch_on_stream(RtDistGroup *pg, int kind, const void *sb, void *rb,
                                          size_t count, ncclDataType_t ndt, ncclRedOp_t nop,
                                          int root, CUstream stream,
                                          char *errcode, char *errbuf, size_t errsz) {
    ncclResult_t nr = ncclSuccess;
    if (kind == 1) nr = g_nccl.ncclAllReduce(sb, rb, count, ndt, nop, pg->nccl_comm, stream);
    else if (kind == 2) nr = g_nccl.ncclAllGather(sb, rb, count, ndt, pg->nccl_comm, stream);
    else if (kind == 3) nr = g_nccl.ncclReduceScatter(sb, rb, count, ndt, nop, pg->nccl_comm, stream);
    else if (kind == 4) nr = g_nccl.ncclBroadcast(sb, rb, count, ndt, root, pg->nccl_comm, stream);
    if (nr != ncclSuccess) {
        rt_dist_abort_group(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "async NCCL op %d failed: %d", kind, nr);
        return false;
    }
    return true;
}

/* Variable-split AllToAllv (matches torch.distributed.all_to_all_single).
 * send_splits[W] and recv_splits[W] are element counts for each peer rank [0..W-1]. */
static bool rt_dist_all_to_all_v(RtState *st, int pg_id, int64_t seq_num,
                                 uint64_t in_h, int n_splits,
                                 const int64_t *send_splits,
                                 const int64_t *recv_splits,
                                 uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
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
        DistPreflight npf = { pg_id, 6, seq_num, 0, (int32_t)in->dtype, 0 };
        if (!dist_nccl_preflight(st, pg, &npf, false, NULL, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, out_slot); *out_h = 0;
            if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
            return false;
        }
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
            rt_nccl_abort_comm(pg);
            rt_free_slot_idx(st, out_slot); *out_h = 0;
            strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL");
            snprintf(errbuf, errsz, "NCCL all_to_all_v failed");
            return false;
        }
        if (!dist_nccl_wait(st, pg, "NCCL all_to_all_v", errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, out_slot); *out_h = 0;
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
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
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

/* -------------------------------------------------------------------------
 * Quantized AllToAllv (QComms: bf16 / f16 / row-wise affine int8)
 * Compresses peer embedding splits before TCP transfer and dequantizes on
 * receive, cutting wire volume by 2x (bf16/f16) and ~3.5-4x (int8).
 * ------------------------------------------------------------------------- */

enum {
    RT_DIST_Q_F32 = 0,
    RT_DIST_Q_BF16 = 1,
    RT_DIST_Q_F16 = 2,
    RT_DIST_Q_INT8 = 3
};

static inline bool rt_dist_parse_qmode(const char *s, int *out_qmode) {
    if (!s) return false;
    if (strcmp(s, "f32") == 0) { *out_qmode = RT_DIST_Q_F32; return true; }
    if (strcmp(s, "bf16") == 0) { *out_qmode = RT_DIST_Q_BF16; return true; }
    if (strcmp(s, "f16") == 0) { *out_qmode = RT_DIST_Q_F16; return true; }
    if (strcmp(s, "int8") == 0) { *out_qmode = RT_DIST_Q_INT8; return true; }
    return false;
}

static inline bool rt_dist_quant_split_bytes(int64_t nelem, int qmode, int64_t row_dim, size_t *out_bytes) {
    if (nelem < 0) return false;
    if (nelem == 0) {
        *out_bytes = 0;
        return true;
    }
    if (qmode == RT_DIST_Q_BF16 || qmode == RT_DIST_Q_F16) {
        return !__builtin_mul_overflow((size_t)nelem, (size_t)2u, out_bytes);
    }
    if (qmode == RT_DIST_Q_INT8) {
        if (row_dim <= 0 || (nelem % row_dim) != 0) return false;
        size_t nrows = (size_t)(nelem / row_dim);
        size_t row_bytes = 0;
        if (__builtin_add_overflow((size_t)row_dim, (size_t)8u, &row_bytes)) return false;
        return !__builtin_mul_overflow(nrows, row_bytes, out_bytes);
    }
    return false;
}

static inline uint8_t rt_dist_quant_int8_f32_scalar(float v, float mn, float inv_scale) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    float qf = (v - mn) * inv_scale + 0.5f;
    if (qf < 0.0f) qf = 0.0f;
    if (qf > 255.0f) qf = 255.0f;
    return (uint8_t)(int)qf;
}

/* Rejects NaN / +-Inf. The AVX-512 body tests exponent bits (rt_avx512_out_of_range): the previous
 * MINPS / MAXPS scan raised FE_INVALID on a quiet-NaN lane, so an FP-trapping daemon died with SIGFPE
 * where the scalar build returns false. */
static bool rt_dist_check_finite_f32(const float *src, int64_t nelem) {
    if (nelem <= 0) return true;
    int64_t i = 0;
#if defined(__AVX512F__)
    for (; i + 16 <= nelem; i += 16) {
        if (rt_avx512_out_of_range(_mm512_loadu_ps(src + i), FLT_MAX) != 0) return false;
    }
#endif
    for (; i < nelem; ++i) {
        if (!isfinite(src[i])) return false;
    }
    return true;
}

static bool rt_dist_quant_pack_buf(const float *src, int64_t nelem, int qmode, int64_t row_dim, uint8_t *dst) {
    if (nelem <= 0) return true;
    if (qmode == RT_DIST_Q_BF16) {
        uint16_t *out16 = (uint16_t *)(void *)dst;
        int64_t i = 0;
#if defined(__AVX512F__)
        for (; i + 16 <= nelem; i += 16) {
            __m256i v16 = rt_avx512_f32_to_bf16_rne(_mm512_loadu_ps(src + i));
            _mm256_storeu_si256((__m256i *)(void *)(out16 + i), v16);
        }
#endif
        for (; i < nelem; ++i) {
            out16[i] = rt_f32_to_bf16(src[i]);
        }
        return true;
    }
    if (qmode == RT_DIST_Q_F16) {
        uint16_t *out16 = (uint16_t *)(void *)dst;
        int64_t i = 0;
#if defined(__AVX512F__)
        for (; i + 16 <= nelem; i += 16) {
            __m256i v16 = _mm512_cvtps_ph(_mm512_loadu_ps(src + i),
                                          _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
            _mm256_storeu_si256((__m256i *)(void *)(out16 + i), v16);
        }
#endif
        for (; i < nelem; ++i) {
            out16[i] = rt_f32_to_f16(src[i]);
        }
        return true;
    }
    if (qmode == RT_DIST_Q_INT8) {
        int64_t nrows = nelem / row_dim;
        size_t row_bytes = (size_t)row_dim + 8u;
        for (int64_t r = 0; r < nrows; ++r) {
            const float *row = src + r * row_dim;
            float mn = row[0], mx = row[0];
            int64_t d = 0;
#if defined(__AVX512F__)
            if (row_dim >= 16) {
                /* Non-finite lanes are rejected on their bits before MINPS / MAXPS (which raise
                 * FE_INVALID on a quiet NaN), matching the scalar loop's isfinite-first order. */
                __m512 vmin = _mm512_loadu_ps(row);
                if (rt_avx512_out_of_range(vmin, FLT_MAX) != 0) return false;
                __m512 vmax = vmin;
                for (d = 16; d + 16 <= row_dim; d += 16) {
                    __m512 v = _mm512_loadu_ps(row + d);
                    if (rt_avx512_out_of_range(v, FLT_MAX) != 0) return false;
                    vmin = _mm512_min_ps(vmin, v);
                    vmax = _mm512_max_ps(vmax, v);
                }
                mn = _mm512_reduce_min_ps(vmin);
                mx = _mm512_reduce_max_ps(vmax);
            }
#endif
            for (; d < row_dim; ++d) {
                float v = row[d];
                if (!isfinite(v)) return false;
                if (v < mn) mn = v;
                if (v > mx) mx = v;
            }
            if (!isfinite(mn) || !isfinite(mx)) return false;
            if (mn == 0.0f) mn = 0.0f;
            double range = (double)mx - (double)mn;
            double scale_d = (range > 0.0) ? (range / 255.0) : 0.0;
            float scale_f = rt_tbe_quant_stored_scale(scale_d, 255.0, mn, mx);
            uint8_t *dst_row = dst + (size_t)r * row_bytes;
            memcpy(dst_row, &scale_f, 4);
            memcpy(dst_row + 4, &mn, 4);
            uint8_t *qrow = dst_row + 8;
            if (scale_f == 0.0f) {
                memset(qrow, 0, (size_t)row_dim);
            } else if (scale_f > 1e-30f && range < 1e30) {
                /* Identical non-FMA f32 formula in AVX-512 body and scalar tail
                 * (and non-AVX-512 hosts) for cross-ISA bit-exact wire bytes. */
                float inv_scale = (float)(1.0 / scale_d);
                int64_t qd = 0;
#if defined(__AVX512F__)
                if (row_dim >= 16) {
                    __m512 vmn = _mm512_set1_ps(mn);
                    __m512 vinv = _mm512_set1_ps(inv_scale);
                    __m512 vzero = _mm512_setzero_ps();
                    __m512 v255 = _mm512_set1_ps(255.0f);
                    __m512 vhalf = _mm512_set1_ps(0.5f);
                    for (; qd + 16 <= row_dim; qd += 16) {
                        __m512 v = _mm512_loadu_ps(row + qd);
                        __m512 qf = _mm512_add_ps(_mm512_mul_ps(_mm512_sub_ps(v, vmn), vinv), vhalf);
                        qf = _mm512_min_ps(_mm512_max_ps(qf, vzero), v255);
                        __m512i qi = _mm512_cvttps_epi32(qf);
                        _mm_storeu_si128((__m128i *)(void *)(qrow + qd), _mm512_cvtusepi32_epi8(qi));
                    }
                }
#endif
                for (; qd < row_dim; ++qd) {
                    qrow[qd] = rt_dist_quant_int8_f32_scalar(row[qd], mn, inv_scale);
                }
            } else {
                for (int64_t qd = 0; qd < row_dim; ++qd) {
                    qrow[qd] = rt_tbe_quant_scalar(row[qd], mn, scale_d, 255.0);
                }
            }
        }
        return true;
    }
    return false;
}

static void rt_dist_quant_unpack_buf(const uint8_t *src, int64_t nelem, int qmode, int64_t row_dim, float *dst) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    if (nelem <= 0) return;
    if (qmode == RT_DIST_Q_BF16) {
        const uint16_t *in16 = (const uint16_t *)(const void *)src;
        int64_t i = 0;
#if defined(__AVX512F__)
        for (; i + 16 <= nelem; i += 16) {
            _mm512_storeu_ps(dst + i, rt_avx512_load_bf16_as_f32(in16 + i));
        }
#endif
        for (; i < nelem; ++i) {
            dst[i] = rt_bf16_to_f32(in16[i]);
        }
        return;
    }
    if (qmode == RT_DIST_Q_F16) {
        const uint16_t *in16 = (const uint16_t *)(const void *)src;
        int64_t i = 0;
#if defined(__AVX512F__)
        for (; i + 16 <= nelem; i += 16) {
            _mm512_storeu_ps(dst + i, rt_avx512_load_f16_as_f32(in16 + i));
        }
#endif
        for (; i < nelem; ++i) {
            dst[i] = rt_f16_to_f32(in16[i]);
        }
        return;
    }
    if (qmode == RT_DIST_Q_INT8) {
        int64_t nrows = nelem / row_dim;
        size_t row_bytes = (size_t)row_dim + 8u;
        for (int64_t r = 0; r < nrows; ++r) {
            const uint8_t *src_row = src + (size_t)r * row_bytes;
            float scale = 0.0f, bias = 0.0f;
            memcpy(&scale, src_row, 4);
            memcpy(&bias, src_row + 4, 4);
            const uint8_t *qrow = src_row + 8;
            float *out_row = dst + r * row_dim;
            int64_t d = 0;
            /* Shared TBE guard: |255 * scale| in double, quiet islessequal (an ordered `<=` raised
             * FE_INVALID on a quiet-NaN wire scale and killed an FP-trapping daemon with SIGFPE). */
            if (rt_tbe_quant_row_wide(8, scale)) {
                double sd = (double)scale, bd = (double)bias;
                for (; d < row_dim; ++d) {
                    out_row[d] = (float)((double)qrow[d] * sd + bd);
                }
            } else {
#if defined(__AVX512F__)
                __m512 vs = _mm512_set1_ps(scale);
                __m512 vb = _mm512_set1_ps(bias);
                for (; d + 16 <= row_dim; d += 16) {
                    __m128i raw = _mm_loadu_si128((const __m128i *)(const void *)(qrow + d));
                    __m512 qf = _mm512_cvtepi32_ps(_mm512_cvtepu8_epi32(raw));
                    _mm512_storeu_ps(out_row + d, _mm512_add_ps(_mm512_mul_ps(qf, vs), vb));
                }
#endif
                for (; d < row_dim; ++d) {
                    out_row[d] = (float)qrow[d] * scale + bias;
                }
            }
        }
    }
}

static bool rt_dist_all_to_all_v_quant(RtState *st, int pg_id, int64_t seq_num,
                                       uint64_t in_h, int qmode, int64_t row_dim,
                                       int n_splits,
                                       const int64_t *send_splits,
                                       const int64_t *recv_splits,
                                       uint64_t *out_h, uint64_t *out_wire_bytes,
                                       char *errcode, char *errbuf, size_t errsz) {
    if (out_wire_bytes) *out_wire_bytes = 0;
    if (dist_reject_capture(st, errcode, errbuf, errsz)) return false;
    if (qmode == RT_DIST_Q_F32) {
        RtDistGroup *pg0 = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
        if (!pg0) return false;
        RtSlot *in0 = rt_lookup_handle(st, in_h);
        if (!in0) {
            strcpy(errcode, "ERR_STALE_HANDLE");
            snprintf(errbuf, errsz, "invalid input handle");
            return false;
        }
        int W0 = pg0->world_size;
        int r0 = pg0->rank;
        size_t es0 = rt_dtype_size(in0->dtype);
        if (!rt_dist_all_to_all_v(st, pg_id, seq_num, in_h, n_splits, send_splits, recv_splits,
                                  out_h, errcode, errbuf, errsz)) {
            return false;
        }
        if (out_wire_bytes) {
            uint64_t peer_elems = 0;
            if (W0 >= 2 && n_splits == W0 && send_splits && r0 >= 0 && r0 < W0) {
                for (int p = 0; p < W0; ++p) {
                    if (p != r0 && send_splits[p] > 0) peer_elems += (uint64_t)send_splits[p];
                }
            }
            *out_wire_bytes = peer_elems * (uint64_t)es0;
        }
        return true;
    }

    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtSlot *in = rt_lookup_handle(st, in_h);
    if (!in) {
        strcpy(errcode, "ERR_STALE_HANDLE");
        snprintf(errbuf, errsz, "invalid input handle");
        return false;
    }
    if (in->dtype != DT_F32) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "DIST_ALLTOALLV_QUANT requires f32 input tensor");
        return false;
    }
    if (pg->is_nccl) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "DIST_ALLTOALLV_QUANT is supported on TCP process groups");
        return false;
    }
    int W = pg->world_size;
    int r = pg->rank;
    if (W <= 0 || W > RT_DIST_MAX_WORLD || r < 0 || r >= W ||
        n_splits != W || !send_splits || !recv_splits || row_dim <= 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid all_to_all_v_quant world, splits, or row_dim");
        return false;
    }
    if (qmode == RT_DIST_Q_INT8 && row_dim < 3) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "int8 all_to_all_v_quant requires row_dim >= 3 (use bf16 or f16 for smaller rows)");
        return false;
    }

    int64_t send_off[RT_DIST_MAX_WORLD];
    int64_t recv_off[RT_DIST_MAX_WORLD];
    int64_t send_tot = 0, recv_tot = 0;
    for (int i = 0; i < W; ++i) {
        if (send_splits[i] < 0 || recv_splits[i] < 0) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "negative split in all_to_all_v_quant");
            return false;
        }
        if (qmode == RT_DIST_Q_INT8 &&
            ((send_splits[i] % row_dim) != 0 || (recv_splits[i] % row_dim) != 0)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "int8 all_to_all_v_quant splits must be divisible by row_dim");
            return false;
        }
        send_off[i] = send_tot;
        recv_off[i] = recv_tot;
        if (__builtin_add_overflow(send_tot, send_splits[i], &send_tot) ||
            __builtin_add_overflow(recv_tot, recv_splits[i], &recv_tot)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "split sum overflow in all_to_all_v_quant");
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

    size_t send_bytes = in->nbytes;
    uint8_t *send_stage = in->is_cuda ? (uint8_t *)malloc(send_bytes ? send_bytes : 1u) : NULL;
    const float *sbuf = in->is_cuda ? (const float *)(const void *)send_stage : (const float *)in->host_ptr;
    if (in->is_cuda && !send_stage) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "all_to_all_v_quant send stage OOM");
        return false;
    }
    if (in->is_cuda && !dist_slot_to_host(st, in, send_stage, send_bytes, errcode, errbuf, errsz)) {
        free(send_stage);
        return false;
    }

    /* Validate self slice finiteness for int8 and pre-compress peer slices.
     * Any non-finite value is propagated through preflight (meta1 = -row_dim)
     * so all ranks fail fast with ERR_INVALID_ARG without stalling or aborting pg. */
    int64_t wire_splits[RT_DIST_MAX_WORLD];
    size_t hdr_bytes = (size_t)W * sizeof(int64_t);
    size_t wire_payload_bytes = 0;
    for (int p = 0; p < W; ++p) {
        wire_splits[p] = (p == r) ? 0 : send_splits[p];
        size_t sb = 0;
        if (!rt_dist_quant_split_bytes(wire_splits[p], qmode, row_dim, &sb) ||
            __builtin_add_overflow(wire_payload_bytes, sb, &wire_payload_bytes)) {
            free(send_stage);
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "all_to_all_v_quant wire payload overflow");
            return false;
        }
    }

    bool local_finite_ok = true;
    if (qmode == RT_DIST_Q_INT8 && send_splits[r] > 0) {
        if (!rt_dist_check_finite_f32(sbuf + send_off[r], send_splits[r])) {
            local_finite_ok = false;
        }
    }

    uint8_t *cur_pkt = NULL;
    size_t cur_len = 0;
    if (W >= 2) {
        if (__builtin_add_overflow(hdr_bytes, wire_payload_bytes, &cur_len)) {
            free(send_stage);
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "all_to_all_v_quant packet size overflow");
            return false;
        }
        if (local_finite_ok) {
            cur_pkt = (uint8_t *)malloc(cur_len > 0 ? cur_len : 1u);
            if (!cur_pkt) {
                free(send_stage);
                strcpy(errcode, "ERR_OOM");
                snprintf(errbuf, errsz, "all_to_all_v_quant packet OOM");
                return false;
            }
            memcpy(cur_pkt, wire_splits, hdr_bytes);
            size_t woff = hdr_bytes;
            for (int p = 0; p < W; ++p) {
                if (wire_splits[p] <= 0) continue;
                size_t sb = 0;
                (void)rt_dist_quant_split_bytes(wire_splits[p], qmode, row_dim, &sb);
                if (!rt_dist_quant_pack_buf(sbuf + send_off[p], wire_splits[p], qmode, row_dim, cur_pkt + woff)) {
                    local_finite_ok = false;
                    free(cur_pkt);
                    cur_pkt = NULL;
                    break;
                }
                woff += sb;
            }
        }
    }

    int out_slot = rt_alloc_slot_ex(st, DT_F32, recv_tot, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        free(cur_pkt);
        free(send_stage);
        strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    RtSlot *out = &st->slots[out_slot];

    int64_t deadline = dist_now_ms() + (int64_t)pg->timeout_ms;
    DistPreflight pf = { pg_id, 8, seq_num, local_finite_ok ? row_dim : -row_dim,
                         (int32_t)in->dtype, (int32_t)qmode };
    bool any_data_err = false;
    if (!dist_preflight_ring_qcomms(pg, &pf, row_dim, deadline, &any_data_err, errcode, errbuf, errsz)) {
        free(cur_pkt);
        free(send_stage);
        rt_free_slot_idx(st, out_slot); *out_h = 0;
        if (st->poisoned) strcpy(errcode, "ERR_SESSION_POISONED");
        return false;
    }
    if (any_data_err) {
        free(cur_pkt);
        free(send_stage);
        rt_free_slot_idx(st, out_slot); *out_h = 0;
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, local_finite_ok
                                    ? "all_to_all_v_quant peer non-finite value in int8 input"
                                    : "all_to_all_v_quant non-finite value in int8 input");
        return false;
    }

    size_t recv_bytes = out->nbytes;
    uint8_t *recv_stage = out->is_cuda ? (uint8_t *)malloc(recv_bytes ? recv_bytes : 1u) : NULL;
    float *rbuf = out->is_cuda ? (float *)(void *)recv_stage : (float *)out->host_ptr;
    if (out->is_cuda && !recv_stage) {
        free(cur_pkt);
        free(send_stage);
        rt_dist_abort_group(pg);
        rt_free_slot_idx(st, out_slot); *out_h = 0;
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "all_to_all_v_quant recv stage OOM");
        return false;
    }

    /* Copy self slice directly with zero quantization loss and zero wire traffic. */
    if (send_splits[r] > 0) {
        memcpy(rbuf + recv_off[r], sbuf + send_off[r], (size_t)send_splits[r] * sizeof(float));
    }

    if (W >= 2) {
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
                snprintf(errbuf, errsz, "all_to_all_v_quant length relay failed");
                return false;
            }
            /* Since row_dim >= 3 for int8, (row_dim + 8) < 4 * row_dim and bf16/f16
             * is 0.5x f32, so every valid payload is strictly bounded by RT_MAX_SLOT_BYTES. */
            if (rlen64 < (uint64_t)hdr_bytes || rlen64 > (uint64_t)(RT_MAX_SLOT_BYTES + hdr_bytes)) {
                free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, "ERR_DIST_GROUP_ABORTED");
                snprintf(errbuf, errsz, "all_to_all_v_quant corrupt packet length");
                return false;
            }
            uint8_t *next_pkt = (uint8_t *)malloc((size_t)(rlen64 > 0 ? rlen64 : 1u));
            if (!next_pkt) {
                free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, "ERR_OOM");
                snprintf(errbuf, errsz, "all_to_all_v_quant recv packet OOM");
                return false;
            }
            if (!dist_ring_sendrecv(pg->send_fd, cur_pkt, cur_len,
                                    pg->recv_fd, next_pkt, (size_t)rlen64,
                                    deadline, &timed_out)) {
                free(next_pkt); free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, timed_out ? "ERR_DIST_TIMEOUT" : "ERR_DIST_GROUP_ABORTED");
                snprintf(errbuf, errsz, "all_to_all_v_quant payload relay failed");
                return false;
            }
            free(cur_pkt);
            cur_pkt = next_pkt;
            cur_len = (size_t)rlen64;

            int src = (r - step - 1 + W * 2) % W;
            const int64_t *peer_splits = (const int64_t *)(const void *)cur_pkt;
            size_t peer_bytes = 0, peer_off_bytes = 0;
            bool ok_splits = true;
            for (int j = 0; j < W; ++j) {
                size_t jb = 0;
                if (peer_splits[j] < 0 ||
                    !rt_dist_quant_split_bytes(peer_splits[j], qmode, row_dim, &jb)) {
                    ok_splits = false;
                    break;
                }
                if (j < r && __builtin_add_overflow(peer_off_bytes, jb, &peer_off_bytes)) {
                    ok_splits = false;
                    break;
                }
                if (__builtin_add_overflow(peer_bytes, jb, &peer_bytes)) {
                    ok_splits = false;
                    break;
                }
            }
            if (!ok_splits || peer_splits[r] != recv_splits[src] ||
                hdr_bytes > cur_len || peer_bytes != cur_len - hdr_bytes) {
                free(cur_pkt); free(send_stage); free(recv_stage);
                rt_dist_abort_group(pg);
                rt_free_slot_idx(st, out_slot); *out_h = 0;
                strcpy(errcode, "ERR_DIST_MISMATCH");
                snprintf(errbuf, errsz, "all_to_all_v_quant split mismatch from rank %d", src);
                return false;
            }
            if (recv_splits[src] > 0) {
                rt_dist_quant_unpack_buf(cur_pkt + hdr_bytes + peer_off_bytes,
                                         recv_splits[src], qmode, row_dim,
                                         rbuf + recv_off[src]);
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
    if (out_wire_bytes) *out_wire_bytes = (uint64_t)wire_payload_bytes;
    return true;
}

#include "rt_nccl_p2p.h"

#endif /* ALIEN_ML_RT_DIST_H */
