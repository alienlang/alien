/* tests/ml/fixtures/m10_shm_ring_stress.c -- TSan/ASan+UBSan stress harness for the v2 POSIX SHM SPSC ring.
 *
 * Build and run from the repo root (tests/ml/m10_shm_ipc_test.aln does this when a compiler is present):
 *   clang -std=c11 -O1 -g -fsanitize=thread -Wall -Wextra -Werror -Iext/ml \
 *     tests/ml/fixtures/m10_shm_ring_stress.c -o /tmp/shm_ring_tsan -pthread -ldl -lm && /tmp/shm_ring_tsan 120
 *
 * One thread runs the real daemon serve loop (rt_shm_serve_loop + handle_line from ext/ml/alien_ml_rt.c); another
 * runs a C model of the Alien client (rt_b_shm_ring_call in src/xa_air_rt_w1_sys.aln: quiescence check, release
 * req_len then req_seq, exact resp_seq match, <= 100 ms FUTEX_WAIT slices, flock liveness probe, poison on any
 * failure after publishing). Both use the SAME mapping so TSan observes every ring access. Each round re-creates
 * the ring and mixes plain calls, spin-only (timeout 0) calls, deliberately late responses (client times out and
 * must never touch the ring again), embedded LF/NUL/CR requests, SHUTDOWN, and a close while the client is parked
 * in FUTEX_WAIT. Exit status 0 means every round behaved; TSan/ASan reports make the run fail. */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main

enum { ST_PENDING = 0, ST_RESP = 1, ST_CLOSED = 2, ST_DEAD = 3 };

typedef struct {
    uint8_t *base;
    uint32_t req_off, req_cap, resp_off, resp_cap;
    int lock_fd;
    uint32_t want;
    bool poisoned;
} StressClient;

static volatile sig_atomic_t g_stress_stop = 0;
static _Atomic int g_sig_seen = 0;
static int g_failures = 0;

#define CHECK(cond, msg)                                                         \
    do {                                                                         \
        if (!(cond)) {                                                           \
            fprintf(stderr, "[stress] FAIL %s:%d: %s\n", __FILE__, __LINE__, msg); \
            g_failures++;                                                        \
        }                                                                        \
    } while (0)

/* Runs on the daemon thread (pthread_kill): every later serve-loop check on that thread sees the stop flag. */
static void stress_on_usr1(int sig) {
    (void)sig;
    g_stress_stop = 1;
    atomic_store_explicit(&g_sig_seen, 1, memory_order_release);
}

static int64_t stress_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

/* Mirrors rt_w1s_shm_peer_dead: a shared non-blocking flock succeeds only once the server's LOCK_EX is gone. */
static bool stress_peer_dead(const StressClient *c) {
    if (c->lock_fd < 0) return false;
    if (flock(c->lock_fd, LOCK_SH | LOCK_NB) == 0) {
        flock(c->lock_fd, LOCK_UN);
        return true;
    }
    return false;
}

/* Mirrors rt_b_shm_ring_attach: validate the v2 header once, cache the layout, require an open quiescent ring. */
static bool stress_attach(StressClient *c, RtState *st) {
    memset(c, 0, sizeof(*c));
    c->lock_fd = -1;
    RtShmHeader *hdr = (RtShmHeader *)st->shm_base;
    uint32_t flags = atomic_load_explicit(&hdr->flags, memory_order_acquire);
    if (hdr->magic != RT_SHM_MAGIC || hdr->version != RT_SHM_VERSION || (flags & RT_SHM_FLAG_CLOSED) != 0) return false;
    if (atomic_load_explicit(&hdr->req_seq, memory_order_acquire) !=
        atomic_load_explicit(&hdr->resp_seq, memory_order_acquire)) return false;
    c->base = (uint8_t *)st->shm_base;
    c->req_off = hdr->req_off;
    c->req_cap = hdr->req_cap;
    c->resp_off = hdr->resp_off;
    c->resp_cap = hdr->resp_cap;
    if ((flags & RT_SHM_FLAG_LIVENESS) != 0) {
        c->lock_fd = open(st->shm_path, O_RDWR | O_NOFOLLOW | O_CLOEXEC);
        if (c->lock_fd < 0 || stress_peer_dead(c)) return false;
    }
    return true;
}

static void stress_detach(StressClient *c) {
    if (c->lock_fd >= 0) close(c->lock_fd);
    c->lock_fd = -1;
    c->base = NULL;
}

/* Mirrors rt_w1s_shm_classify. */
static int stress_classify(RtShmHeader *hdr, uint32_t want, uint32_t rs) {
    if ((rs & RT_SHM_SEQ_MASK) == want) return ST_RESP;
    if ((rs & RT_SHM_SEQ_CLOSED) != 0) return ST_CLOSED;
    if ((atomic_load_explicit(&hdr->flags, memory_order_acquire) & RT_SHM_FLAG_CLOSED) != 0) {
        uint32_t rs2 = atomic_load_explicit(&hdr->resp_seq, memory_order_acquire);
        return (rs2 & RT_SHM_SEQ_MASK) == want ? ST_RESP : ST_CLOSED;
    }
    return ST_PENDING;
}

/* Mirrors rt_b_shm_ring_call (begin, wait, finish). Returns the response length, or -1 (poisoning on any failure
 * after the request was published; an oversized request is refused without touching the ring). */
static int64_t stress_call(StressClient *c, const void *req, uint32_t rlen, int64_t tmo_ms, uint8_t *out,
                           uint32_t out_cap) {
    if (c->poisoned || c->base == NULL || rlen > c->req_cap) return -1;
    RtShmHeader *hdr = (RtShmHeader *)c->base;
    uint32_t cur = atomic_load_explicit(&hdr->req_seq, memory_order_acquire);
    uint32_t rs0 = atomic_load_explicit(&hdr->resp_seq, memory_order_acquire);
    if ((atomic_load_explicit(&hdr->flags, memory_order_acquire) & RT_SHM_FLAG_CLOSED) != 0 ||
        cur > RT_SHM_SEQ_MASK || rs0 != cur) {
        c->poisoned = true;
        return -1;
    }
    if (rlen > 0) memcpy(c->base + c->req_off, req, rlen);
    atomic_store_explicit(&hdr->req_len, rlen, memory_order_release);
    c->want = (cur + 1u) & RT_SHM_SEQ_MASK;
    atomic_store_explicit(&hdr->req_seq, c->want, memory_order_release);
    atomic_thread_fence(memory_order_seq_cst);
    if (atomic_load_explicit(&hdr->daemon_sleeping, memory_order_acquire) != 0u) {
        rt_shm_futex_wake(&hdr->req_seq, 1);
    }
    int st = ST_PENDING;
    for (int i = 0; i < 4000 && st == ST_PENDING; ++i) {
        st = stress_classify(hdr, c->want, atomic_load_explicit(&hdr->resp_seq, memory_order_acquire));
        if (st == ST_PENDING) rt_cpu_relax();
    }
    if (st == ST_PENDING && tmo_ms > 0) {
        int64_t deadline = stress_now_ns() + tmo_ms * 1000000LL;
        for (;;) {
            atomic_store_explicit(&hdr->client_sleeping, 1u, memory_order_release);
            atomic_thread_fence(memory_order_seq_cst);
            uint32_t rs = atomic_load_explicit(&hdr->resp_seq, memory_order_acquire);
            st = stress_classify(hdr, c->want, rs);
            if (st != ST_PENDING) break;
            int64_t left = deadline - stress_now_ns();
            if (left <= 0) break;
            if (left > 100000000LL) left = 100000000LL;
            struct timespec ts = {(time_t)(left / 1000000000LL), (long)(left % 1000000000LL)};
            (void)rt_shm_futex_wait(&hdr->resp_seq, rs, &ts);
            atomic_store_explicit(&hdr->client_sleeping, 0u, memory_order_release);
            st = stress_classify(hdr, c->want, atomic_load_explicit(&hdr->resp_seq, memory_order_acquire));
            if (st != ST_PENDING) break;
            if (stress_peer_dead(c)) {
                st = ST_DEAD;
                break;
            }
        }
        atomic_store_explicit(&hdr->client_sleeping, 0u, memory_order_release);
    }
    if (st != ST_RESP) {
        c->poisoned = true;
        return -1;
    }
    uint32_t n = atomic_load_explicit(&hdr->resp_len, memory_order_acquire);
    if (n > c->resp_cap || n > out_cap) {
        c->poisoned = true;
        return -1;
    }
    if (n > 0) memcpy(out, c->base + c->resp_off, n);
    return (int64_t)n;
}

/* Text call helper: returns the response as a NUL-terminated string in out, or -1. */
static int64_t stress_text(StressClient *c, const char *line, int64_t tmo_ms, char *out, uint32_t out_cap) {
    int64_t n = stress_call(c, line, (uint32_t)strlen(line), tmo_ms, (uint8_t *)out, out_cap - 1u);
    if (n >= 0) out[n] = '\0';
    return n;
}

/* Wraps handle_line: "SLOW <ms>" sleeps ms then answers like PING, so late responses race the client's timeout. */
static bool stress_line_fn(RtState *st, int fd, char *line) {
    char *slow = strstr(line, " SLOW ");
    if (slow != NULL) {
        long ms = strtol(slow + 6, NULL, 10);
        struct timespec ts = {0, ms * 1000000L};
        nanosleep(&ts, NULL);
        memcpy(slow + 1, "PING", 4);
        slow[5] = '\0';
    }
    return handle_line(st, fd, line);
}

typedef struct {
    RtState *st;
    int fd;
} DaemonArg;

static void *stress_daemon(void *arg) {
    DaemonArg *da = (DaemonArg *)arg;
    g_wire_st = da->st;
    (void)rt_shm_serve_loop(da->st, da->fd, &g_stress_stop, stress_line_fn);
    g_wire_st = NULL;
    /* Process exit (rt_cleanup_all) marks the ring closed; after a stop, linger first so the client is parked in
     * FUTEX_WAIT on a request the server will never serve when the close lands. */
    if (g_stress_stop) {
        struct timespec ts = {0, 50L * 1000L * 1000L};
        nanosleep(&ts, NULL);
    }
    rt_shm_mark_closed((RtShmHeader *)da->st->shm_base);
    return NULL;
}

/* Runs one round on a fresh ring with the given scenario; returns false on a harness setup failure. */
static bool stress_round(RtState *st, int round) {
    char errbuf[256] = {0};
    if (!rt_shm_init(st, 65536, errbuf, sizeof(errbuf))) {
        fprintf(stderr, "[stress] rt_shm_init: %s\n", errbuf);
        return false;
    }
    int sv[2];
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, sv) != 0) return false;
    g_stress_stop = 0;
    atomic_store_explicit(&g_sig_seen, 0, memory_order_relaxed);
    DaemonArg da = {st, sv[0]};
    pthread_t th;
    if (pthread_create(&th, NULL, stress_daemon, &da) != 0) return false;
    StressClient c;
    CHECK(stress_attach(&c, st), "attach fresh ring");
    char out[512];
    char line[128];
    int scenario = round % 5;
    for (int i = 0; i < 20; ++i) {
        snprintf(line, sizeof(line), "V1 %d PING", 100 + i);
        int64_t n = stress_text(&c, line, scenario == 1 ? 0 : 2000, out, sizeof(out));
        if (scenario == 1) {
            if (n < 0) break; /* spin-only call lost the race: poisoned, never touches the ring again */
        } else {
            char want[64];
            snprintf(want, sizeof(want), "OK %d PONG\n", 100 + i);
            CHECK(n >= 0 && strcmp(out, want) == 0, "PING round trip");
        }
    }
    if (scenario == 0) {
        CHECK(stress_text(&c, "V1 7 PING\nV1 8 PING", 2000, out, sizeof(out)) > 0 &&
                  strstr(out, "embedded LF") != NULL, "embedded LF rejected");
        char nul_req[] = {'V', '1', ' ', '9', ' ', 'P', '\0', 'G'};
        int64_t nn = stress_call(&c, nul_req, sizeof(nul_req), 2000, (uint8_t *)out, sizeof(out) - 1);
        CHECK(nn > 0 && strstr((out[nn] = '\0', out), "NUL byte") != NULL, "NUL rejected");
        CHECK(stress_text(&c, "V1 10 PING\r", 2000, out, sizeof(out)) > 0 && strstr(out, "CR not") != NULL,
              "CR rejected");
        uint8_t up[12 + 16];
        memset(up, 0, sizeof(up));
        up[0] = RT_SHM_BIN_UPLOAD;
        up[1] = (uint8_t)DT_U8;
        rt_shm_write_u64_le(up + 4, 16);
        for (int k = 0; k < 16; ++k) up[12 + k] = (uint8_t)(k * 7 + round);
        int64_t un = stress_call(&c, up, sizeof(up), 2000, (uint8_t *)out, sizeof(out) - 1);
        CHECK(un > 3 && memcmp(out, "OK ", 3) == 0, "binary upload");
        if (un > 3) {
            out[un] = '\0';
            uint64_t h = strtoull(out + 3, NULL, 10);
            uint8_t dn[12];
            memset(dn, 0, sizeof(dn));
            dn[0] = RT_SHM_BIN_DOWNLOAD;
            rt_shm_write_u64_le(dn + 4, h);
            int64_t dl = stress_call(&c, dn, sizeof(dn), 2000, (uint8_t *)out, sizeof(out) - 1);
            CHECK(dl == 28 && (uint8_t)out[0] == RT_SHM_BIN_OK && memcmp(out + 12, up + 12, 16) == 0,
                  "binary download parity");
        }
        CHECK(stress_text(&c, "V1 11 SHUTDOWN", 2000, out, sizeof(out)) > 0 && strstr(out, "BYE") != NULL,
              "SHUTDOWN BYE");
        CHECK(stress_text(&c, "V1 12 PING", 2000, out, sizeof(out)) < 0 && c.poisoned, "call after close fails");
    } else if (scenario == 2 || scenario == 3) {
        /* Late response: the server answers after the client gave up; the client must never touch the ring again. */
        CHECK(stress_text(&c, "V1 50 SLOW 40", scenario == 2 ? 1 : 0, out, sizeof(out)) < 0 && c.poisoned,
              "late response times out and poisons");
        CHECK(stress_text(&c, "V1 51 PING", 2000, out, sizeof(out)) < 0, "poisoned client fails closed");
    } else if (scenario == 4) {
        /* Close while parked: once the stop flag is set the server can no longer serve anything; it leaves its
         * loop, lingers, then marks the ring closed while this request is still unanswered. */
        pthread_kill(th, SIGUSR1);
        while (atomic_load_explicit(&g_sig_seen, memory_order_acquire) == 0) sched_yield();
        int64_t t0 = stress_now_ns();
        CHECK(stress_text(&c, "V1 60 PING", 10000, out, sizeof(out)) < 0, "call on a closing ring fails");
        CHECK(stress_now_ns() - t0 < 2000000000LL, "parked client woken by the close (no full timeout)");
    }
    close(sv[1]); /* client disconnect ends any still-running serve loop */
    pthread_join(th, NULL);
    close(sv[0]);
    stress_detach(&c);
    rt_shm_cleanup(st);
    return true;
}

int main(int argc, char **argv) {
    int rounds = argc > 1 ? atoi(argv[1]) : 60;
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = stress_on_usr1;
    sigaction(SIGUSR1, &sa, NULL);
    signal(SIGPIPE, SIG_IGN);
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    if (!st) return 2;
    st->dir_fd = -1;
    st->lock_fd = -1;
    char errbuf[256] = {0};
    if (!rt_create_session_dir(st, errbuf, sizeof(errbuf))) {
        fprintf(stderr, "[stress] session dir: %s\n", errbuf);
        free(st);
        return 2;
    }
    g_wire_st = st;
    /* Regression: rt_shm_handle_bin_download must not underflow resp_cap - RT_SHM_BIN_HDR when resp_cap < 12. */
    {
        uint64_t dh = 0;
        char derr[128] = {0};
        int dslot = rt_alloc_slot_ex(st, DT_F32, 4, true, &dh, derr, sizeof(derr));
        CHECK(dslot >= 0, "short-cap bin download slot alloc");
        if (dslot >= 0) {
            uint8_t head[12] = {0};
            head[0] = RT_SHM_BIN_DOWNLOAD;
            rt_shm_write_u64_le(head + 4, dh);
            uint32_t n0 = rt_shm_handle_bin_download(st, head, 12u, NULL, 0u);
            CHECK(n0 == 0u, "bin download with resp_cap=0 returns 0");
            uint8_t *small4 = (uint8_t *)malloc(4u);
            uint8_t *small11 = (uint8_t *)malloc(11u);
            CHECK(small4 != NULL && small11 != NULL, "short-cap resp buffers");
            if (small4 && small11) {
                uint32_t n4 = rt_shm_handle_bin_download(st, head, 12u, small4, 4u);
                CHECK(n4 == 4u && small4[0] == RT_SHM_BIN_ERR, "bin download with resp_cap=4 fails closed");
                uint32_t n11 = rt_shm_handle_bin_download(st, head, 12u, small11, 11u);
                CHECK(n11 == 11u && small11[0] == RT_SHM_BIN_ERR, "bin download with resp_cap=11 fails closed");
            }
            free(small4);
            free(small11);
            rt_free_slot_idx(st, dslot);
        }
    }
    bool ok = true;
    for (int r = 0; r < rounds && ok; ++r) ok = stress_round(st, r);
    g_wire_st = NULL;
    rt_cleanup_all(st, -1, -1);
    free(st);
    if (!ok || g_failures != 0) {
        fprintf(stderr, "[stress] FAILED (setup_ok=%d failures=%d)\n", ok ? 1 : 0, g_failures);
        return 1;
    }
    printf("[stress] PASS m10_shm_ring_stress: %d rounds\n", rounds);
    return 0;
}
