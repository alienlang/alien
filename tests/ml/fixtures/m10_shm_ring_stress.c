/* tests/ml/fixtures/m10_shm_ring_stress.c -- Razor-thin C11 ABI bridge for m10_shm_ring_stress.aln.
 * Runs the real daemon serve loop pthread + SIGUSR1 handler + TSan-visible atomic/futex ops on RtShmHeader. */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main

static volatile sig_atomic_t g_stress_stop = 0;
static _Atomic int g_sig_seen = 0;
static pthread_t g_daemon_th;
static bool g_daemon_started = false;
typedef struct { RtState *st; int fd; } DaemonArg;
static DaemonArg g_da;

static void stress_on_usr1(int sig) { (void)sig; g_stress_stop = 1; atomic_store_explicit(&g_sig_seen, 1, memory_order_release); }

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

static void *stress_daemon(void *arg) {
    DaemonArg *da = (DaemonArg *)arg;
    g_wire_st = da->st;
    (void)rt_shm_serve_loop(da->st, da->fd, &g_stress_stop, stress_line_fn);
    g_wire_st = NULL;
    if (g_stress_stop) { struct timespec ts = {0, 50L * 1000L * 1000L}; nanosleep(&ts, NULL); }
    rt_shm_mark_closed((RtShmHeader *)da->st->shm_base);
    return NULL;
}

void sr_install_signals(void) {
    struct sigaction sa; memset(&sa, 0, sizeof(sa)); sa.sa_handler = stress_on_usr1;
    sigaction(SIGUSR1, &sa, NULL); signal(SIGPIPE, SIG_IGN);
}
int64_t sr_now_ns(void) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec; }
void sr_cpu_relax(void) { rt_cpu_relax(); }
uint32_t sr_aload_u32(void *base, uint32_t off) { return atomic_load_explicit((_Atomic uint32_t *)((uint8_t *)base + off), memory_order_acquire); }
void sr_astore_u32(void *base, uint32_t off, uint32_t v) { atomic_store_explicit((_Atomic uint32_t *)((uint8_t *)base + off), v, memory_order_release); }
void sr_fence_sc(void) { atomic_thread_fence(memory_order_seq_cst); }
void sr_futex_wake(void *base, uint32_t off) { rt_shm_futex_wake((_Atomic uint32_t *)((uint8_t *)base + off), 1); }
void sr_futex_wait(void *base, uint32_t off, uint32_t expected, int64_t ns) {
    struct timespec ts = {(time_t)(ns / 1000000000LL), (long)(ns % 1000000000LL)};
    (void)rt_shm_futex_wait((_Atomic uint32_t *)((uint8_t *)base + off), expected, &ts);
}
int sr_open_lock_fd(void *vst) { return open(((RtState *)vst)->shm_path, O_RDWR | O_NOFOLLOW | O_CLOEXEC); }
int sr_peer_dead(int fd) {
    if (fd < 0) return 0;
    if (flock(fd, LOCK_SH | LOCK_NB) == 0) { flock(fd, LOCK_UN); return 1; }
    return 0;
}
void *sr_state_new(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    if (!st) return NULL;
    st->dir_fd = -1; st->lock_fd = -1;
    char eb[256] = {0};
    if (!rt_create_session_dir(st, eb, sizeof(eb))) { fprintf(stderr, "[stress] session dir: %s\n", eb); free(st); return NULL; }
    g_wire_st = st; return st;
}
void sr_state_free(void *vst) { g_wire_st = NULL; rt_cleanup_all((RtState *)vst, -1, -1); free(vst); }
int sr_shm_init(void *vst, uint32_t cap) {
    char eb[256] = {0};
    if (!rt_shm_init((RtState *)vst, cap, eb, sizeof(eb))) { fprintf(stderr, "[stress] rt_shm_init: %s\n", eb); return 0; }
    return 1;
}
void sr_shm_cleanup(void *vst) { rt_shm_cleanup((RtState *)vst); }
void *sr_shm_base(void *vst) { return ((RtState *)vst)->shm_base; }
void sr_hdr_meta(void *vst, uint32_t *out8) {
    RtShmHeader *h = (RtShmHeader *)((RtState *)vst)->shm_base;
    out8[0] = (h->magic == RT_SHM_MAGIC) ? 1u : 0u; out8[1] = h->version; out8[2] = h->req_off; out8[3] = h->req_cap;
    out8[4] = h->resp_off; out8[5] = h->resp_cap;
    out8[6] = (uint32_t)offsetof(RtShmHeader, req_seq); out8[7] = (uint32_t)offsetof(RtShmHeader, resp_seq);
}
void sr_hdr_offs(uint32_t *out6) {
    out6[0] = (uint32_t)offsetof(RtShmHeader, flags); out6[1] = (uint32_t)offsetof(RtShmHeader, req_len);
    out6[2] = (uint32_t)offsetof(RtShmHeader, resp_len); out6[3] = (uint32_t)offsetof(RtShmHeader, daemon_sleeping);
    out6[4] = (uint32_t)offsetof(RtShmHeader, client_sleeping); out6[5] = 1u;
}
int sr_start_daemon(void *vst, int *sv_out) {
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, sv_out) != 0) return 0;
    g_stress_stop = 0; atomic_store_explicit(&g_sig_seen, 0, memory_order_relaxed);
    g_da.st = (RtState *)vst; g_da.fd = sv_out[0];
    if (pthread_create(&g_daemon_th, NULL, stress_daemon, &g_da) != 0) { close(sv_out[0]); close(sv_out[1]); return 0; }
    g_daemon_started = true; return 1;
}
void sr_signal_daemon(void) {
    if (!g_daemon_started) return;
    pthread_kill(g_daemon_th, SIGUSR1);
    while (atomic_load_explicit(&g_sig_seen, memory_order_acquire) == 0) sched_yield();
}
void sr_stop_daemon(int sv0, int sv1) {
    close(sv1);
    if (g_daemon_started) { pthread_join(g_daemon_th, NULL); g_daemon_started = false; }
    close(sv0);
}
int sr_alloc_slot_f32(void *vst, int64_t n, uint64_t *h_out) {
    char eb[128] = {0}; return rt_alloc_slot_ex((RtState *)vst, DT_F32, n, true, h_out, eb, sizeof(eb));
}
void sr_free_slot(void *vst, int slot) { rt_free_slot_idx((RtState *)vst, slot); }
uint32_t sr_bin_download(void *vst, const uint8_t *req, uint32_t rlen, uint8_t *resp, uint32_t rcap) {
    return rt_shm_handle_bin_download((RtState *)vst, req, rlen, resp, rcap);
}
