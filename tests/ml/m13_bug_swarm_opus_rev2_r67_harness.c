/* Thin C boundary of the Pure-Alien R67 lifecycle harness (tests/ml/m13_bug_swarm_opus_rev2_r67_harness.aln) for
 * tests/ml/m13_bug_swarm_opus_rev2_r67_test.aln. Built twice: against libalien_ml_rt.so through dlopen(), and with
 * -DR67_INPROC (the runtime source compiled in, so ASan+UBSan instrument it). It keeps only what Alien cannot
 * express: calls through the dlsym()-resolved C-ABI function table, async-signal-safe SIGBUS / SIGALRM handlers,
 * the pthread bodies of the fork-busy / fork-storm / PING-burst cases (Alien code cannot run on foreign threads),
 * the fork() child body those threads share, and the in-process entry-mutex probe. Every case, check and verdict
 * lives in the Alien harness. */
#ifdef R67_INPROC
#include "alien_ml_rt_lib.c"
#else
#define _GNU_SOURCE
#include <dlfcn.h>

#include "rt_ffi_api.h"
#endif
#include <errno.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

_Static_assert(sizeof(pid_t) == 4 && sizeof(off_t) == 8, "fork/waitpid/truncate widths bound by the Alien harness");

/* The subset of the C ABI the cases use, resolved by dlsym() or bound directly in R67_INPROC builds. */
typedef struct {
    void *dl;
    RtFfiState *(*create)(const char *, int32_t);
    int32_t (*destroy)(RtFfiState *);
    int32_t (*rpc)(RtFfiState *, const char *, uint64_t, char *, uint64_t, uint64_t *);
    int32_t (*upload)(RtFfiState *, int32_t, const void *, int64_t, uint64_t *);
    int32_t (*free_h)(RtFfiState *, uint64_t);
    int32_t (*stats)(RtFfiState *, int64_t *, int64_t *, int64_t *);
    uint64_t (*session_id)(RtFfiState *);
    const char *(*last_error)(void);
    int32_t (*dlpack)(RtFfiState *, uint64_t, int32_t, const int64_t *, RtDLManagedTensor **);
    int32_t (*write)(RtFfiState *, uint64_t, const void *, uint64_t);
    int32_t (*download)(RtFfiState *, uint64_t, void *, uint64_t, uint64_t *);
    int32_t (*download_f32)(RtFfiState *, uint64_t, float *, int64_t, int64_t *);
    int32_t (*download_f32_as_f64)(RtFfiState *, uint64_t, double *, int64_t, int64_t *);
} R67Api;

static char g_load_err[512];

/* Binds the API (through dlopen() unless the runtime is compiled in); NULL with r67_load_error() on failure. */
R67Api *r67_api_load(const char *so) {
    R67Api *a = (R67Api *)calloc(1, sizeof(R67Api));
    if (!a) return NULL;
#ifdef R67_INPROC
    (void)so;
    *a = (R67Api){NULL, alien_ml_ffi_create, alien_ml_ffi_destroy, alien_ml_ffi_rpc, alien_ml_ffi_upload, alien_ml_ffi_free,
                  alien_ml_ffi_stats, alien_ml_ffi_session_id, alien_ml_ffi_last_error, alien_ml_ffi_dlpack_export,
                  alien_ml_ffi_write, alien_ml_ffi_download, alien_ml_ffi_download_f32, alien_ml_ffi_download_f32_as_f64};
    return a;
#else
    static const char *const names[13] = {"alien_ml_ffi_create", "alien_ml_ffi_destroy", "alien_ml_ffi_rpc",
                                          "alien_ml_ffi_upload", "alien_ml_ffi_free", "alien_ml_ffi_stats",
                                          "alien_ml_ffi_session_id", "alien_ml_ffi_last_error", "alien_ml_ffi_dlpack_export",
                                          "alien_ml_ffi_write", "alien_ml_ffi_download", "alien_ml_ffi_download_f32",
                                          "alien_ml_ffi_download_f32_as_f64"};
    void **slots[13] = {(void **)&a->create, (void **)&a->destroy, (void **)&a->rpc, (void **)&a->upload,
                        (void **)&a->free_h, (void **)&a->stats, (void **)&a->session_id, (void **)&a->last_error,
                        (void **)&a->dlpack, (void **)&a->write, (void **)&a->download, (void **)&a->download_f32,
                        (void **)&a->download_f32_as_f64};
    a->dl = dlopen(so, RTLD_NOW | RTLD_LOCAL);
    if (!a->dl) {
        snprintf(g_load_err, sizeof(g_load_err), "dlopen libalien_ml_rt.so: %s", dlerror());
        free(a);
        return NULL;
    }
    for (int i = 0; i < 13; ++i) {
        *slots[i] = dlsym(a->dl, names[i]);
        if (!*slots[i]) {
            snprintf(g_load_err, sizeof(g_load_err), "resolve alien_ml_ffi_* symbols: %s", dlerror());
            dlclose(a->dl);
            free(a);
            return NULL;
        }
    }
    return a;
#endif
}
const char *r67_load_error(void) { return g_load_err; }
int32_t r67_inproc(void) {
#ifdef R67_INPROC
    return 1;
#else
    return 0;
#endif
}

/* Releases the table without unloading the library. */
void r67_api_release(R67Api *a) { free(a); }

/* dlclose() of the API's library (rc of dlclose, 0 in-process) and the table's release; err into g_load_err. */
int32_t r67_api_close(R67Api *a) {
    int rc = 0;
#ifndef R67_INPROC
    rc = dlclose(a->dl);
    if (rc != 0) snprintf(g_load_err, sizeof(g_load_err), "%s", dlerror());
#endif
    free(a);
    return rc;
}

/* Calls through the bound table. */
RtFfiState *r67_create(const R67Api *a, const char *b, int32_t t) { return a->create(b, t); }
int32_t r67_destroy(const R67Api *a, RtFfiState *s) { return a->destroy(s); }
int32_t r67_rpc(const R67Api *a, RtFfiState *s, const char *l, uint64_t n, char *o, uint64_t cap, uint64_t *got) {
    return a->rpc(s, l, n, o, cap, got);
}
int32_t r67_upload(const R67Api *a, RtFfiState *s, int32_t dt, const void *p, int64_t n, uint64_t *h) {
    return a->upload(s, dt, p, n, h);
}
int32_t r67_free(const R67Api *a, RtFfiState *s, uint64_t h) { return a->free_h(s, h); }
int32_t r67_stats(const R67Api *a, RtFfiState *s, int64_t *ah) { return a->stats(s, ah, NULL, NULL); }
uint64_t r67_session_id(const R67Api *a, RtFfiState *s) { return a->session_id(s); }
const char *r67_last_error(const R67Api *a) { return a->last_error(); }
int32_t r67_dlpack(const R67Api *a, RtFfiState *s, uint64_t h, int32_t nd, const int64_t *sh, RtDLManagedTensor **o) {
    return a->dlpack(s, h, nd, sh, o);
}
int32_t r67_write(const R67Api *a, RtFfiState *s, uint64_t h, const void *p, uint64_t n) { return a->write(s, h, p, n); }
int32_t r67_download(const R67Api *a, RtFfiState *s, uint64_t h, void *p, uint64_t n, uint64_t *got) {
    return a->download(s, h, p, n, got);
}
int32_t r67_download_f32(const R67Api *a, RtFfiState *s, uint64_t h, float *p, int64_t n, int64_t *got) {
    return a->download_f32(s, h, p, n, got);
}
int32_t r67_download_f32_as_f64(const R67Api *a, RtFfiState *s, uint64_t h, double *p, int64_t n, int64_t *got) {
    return a->download_f32_as_f64(s, h, p, n, got);
}

/* DLPack descriptor fields and its deleter. */
int32_t r67_dl_ndim(const RtDLManagedTensor *m) { return m->dl_tensor.ndim; }
int64_t r67_dl_shape(const RtDLManagedTensor *m, int32_t i) { return m->dl_tensor.shape[i]; }
void r67_dl_delete(RtDLManagedTensor *m) { m->deleter(m); }

/* errno-exact probe: 1 iff stat(path) fails with ENOENT. */
int32_t r67_stat_enoent(const char *path) {
    struct stat sb;
    return stat(path, &sb) != 0 && errno == ENOENT;
}

/* Sends one line; the reply is NUL-terminated in out (cap includes the NUL). */
static int32_t send_line(const R67Api *a, RtFfiState *st, const char *line, char *out, size_t cap) {
    uint64_t n = 0;
    int32_t rc = a->rpc(st, line, strlen(line), out, cap - 1, &n);
    out[n < cap ? n : cap - 1] = '\0';
    return rc;
}

/* Parses the handle of an "OK <id> <h>" reply, or 0. */
static uint64_t reply_handle(const char *out) {
    if (strncmp(out, "OK ", 3) != 0) return 0;
    const char *p = strchr(out + 3, ' ');
    return p ? strtoull(p + 1, NULL, 10) : 0;
}

/* Uploads an n x n f32 matrix of small deterministic values; returns the handle or 0. */
uint64_t r67_upload_matrix(const R67Api *a, RtFfiState *st, int32_t n) {
    float *m = (float *)malloc((size_t)n * (size_t)n * sizeof(float));
    if (!m) return 0;
    for (int i = 0; i < n * n; ++i) m[i] = (float)((i * 7) % 13) * 0.125f - 0.75f;
    uint64_t h = 0;
    int32_t rc = a->upload(st, RT_FFI_F32, m, (int64_t)n * n, &h);
    free(m);
    return rc == RT_FFI_OK ? h : 0;
}

/* Runs one pooled GEMM h x h of size n and frees the result; returns the rpc status (or -100 on a bad reply). */
int32_t r67_gemm_once(const R67Api *a, RtFfiState *st, uint64_t h, int32_t n) {
    char line[160], out[256];
    snprintf(line, sizeof(line), "V1 5 GEMM %llu %llu %d %d %d 0 0", (unsigned long long)h, (unsigned long long)h, n, n, n);
    int32_t rc = send_line(a, st, line, out, sizeof(out));
    if (rc != RT_FFI_OK) return rc;
    uint64_t r = reply_handle(out);
    return r == 0 ? -100 : a->free_h(st, r);
}

/* In a fork() child: the inherited runtime is closed, a fresh one works. Returns the child's exit code
 * (2: create refused because the parent forked during a call, allowed when allow_unusable). */
int32_t r67_fork_child_body(const R67Api *a, RtFfiState *old, uint64_t old_h, int32_t allow_unusable) {
    char out[256];
    int bad = 0;
    int32_t rc = send_line(a, old, "V1 2 PING", out, sizeof(out));
    if (rc != RT_FFI_E_CLOSED) bad++;
    if (r67_gemm_once(a, old, old_h, 64) != RT_FFI_E_CLOSED) bad++;
    if (a->session_id(old) != 0) bad++;
    if (a->destroy(old) != RT_FFI_E_CLOSED) bad++;
    RtFfiState *st2 = a->create("cpu", 2);
    if (!st2) return (allow_unusable && strstr(a->last_error(), "forked while another thread") != NULL) ? (bad ? 1 : 2) : 1;
    uint64_t h = r67_upload_matrix(a, st2, 64);
    if (h == 0 || r67_gemm_once(a, st2, h, 64) != RT_FFI_OK || a->free_h(st2, h) != RT_FFI_OK) bad++;
    int64_t ah = -1;
    if (a->stats(st2, &ah, NULL, NULL) != RT_FFI_OK || ah != 0) bad++;
    if (a->destroy(st2) != RT_FFI_OK) bad++;
    return bad ? 1 : 0;
}

/* Waits for a child; returns its exit code, or 128 + signal (SIGALRM means it hung). */
int32_t r67_wait_child(pid_t pid) {
    int status = 0;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) return 255;
    }
    return WIFSIGNALED(status) ? 128 + WTERMSIG(status) : WEXITSTATUS(status);
}

/* Forks a child that runs r67_fork_child_body under a hang alarm (default SIGALRM action); returns its status. */
int32_t r67_fork_child(const R67Api *a, RtFfiState *st, uint64_t h, int32_t allow_unusable, uint32_t secs) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        signal(SIGALRM, SIG_DFL);
        alarm(secs);
        _exit(r67_fork_child_body(a, st, h, allow_unusable));
    }
    return pid < 0 ? 255 : r67_wait_child(pid);
}

typedef struct {
    const R67Api *a;
    RtFfiState *st;
    uint64_t h;
    atomic_int stop;
    atomic_long calls;
    pthread_t th;
    int started;
} BusyArg;
static BusyArg g_busy;

/* Keeps a call in flight almost all the time (each GEMM holds the entry-point mutex). */
static void *busy_main(void *p) {
    BusyArg *b = (BusyArg *)p;
    while (!atomic_load(&b->stop)) {
        if (r67_gemm_once(b->a, b->st, b->h, 384) != RT_FFI_OK) break;
        atomic_fetch_add(&b->calls, 1);
    }
    return NULL;
}

/* Starts the busy GEMM thread and waits (<= 30 s) until it completed 2 calls; returns the call count. */
int64_t r67_busy_start(const R67Api *a, RtFfiState *st, uint64_t h) {
    g_busy.a = a;
    g_busy.st = st;
    g_busy.h = h;
    atomic_store(&g_busy.stop, 0);
    atomic_store(&g_busy.calls, 0);
    g_busy.started = pthread_create(&g_busy.th, NULL, busy_main, &g_busy) == 0;
    if (!g_busy.started) return -1;
    for (int w = 0; w < 30000 && atomic_load(&g_busy.calls) < 2; ++w) usleep(1000);
    return atomic_load(&g_busy.calls);
}

/* A failed pthread_join may leave a worker alive on stack-backed arguments and shared runtime state: report and
 * terminate the process at once instead of returning. */
static void join_or_die(pthread_t th, const char *what) {
    int rc = pthread_join(th, NULL);
    if (rc == 0) return;
    fprintf(stderr, "[FATAL] %s: pthread_join failed (%s); terminating with a worker possibly alive\n", what, strerror(rc));
    _exit(1);
}

/* Stops and joins the busy thread; returns 0 (a failed join terminates the process). */
int32_t r67_busy_stop(void) {
    atomic_store(&g_busy.stop, 1);
    if (g_busy.started) join_or_die(g_busy.th, "busy thread");
    g_busy.started = 0;
    return 0;
}

enum { STORM_THREADS = 4, STORM_FORKS = 40 };

typedef struct {
    const R67Api *a;
    RtFfiState *st;
    uint64_t h;
    atomic_int *ready;
    atomic_int *abort_start;
    int64_t n[4]; /* fresh, unusable, hung, failed */
} StormArg;

/* One storm thread: once all are ready, forks STORM_FORKS children back to back and classifies each exit; exits at
 * once when a sibling could not be created. */
static void *storm_main(void *p) {
    StormArg *s = (StormArg *)p;
    atomic_fetch_add(s->ready, 1);
    while (atomic_load(s->ready) < STORM_THREADS && !atomic_load(s->abort_start)) sched_yield();
    if (atomic_load(s->abort_start)) return NULL;
    for (int k = 0; k < STORM_FORKS; ++k) {
        pid_t pid = fork();
        if (pid == 0) {
            signal(SIGALRM, SIG_DFL);
            alarm(20);
            _exit(r67_fork_child_body(s->a, s->st, s->h, 1));
        }
        int code = pid < 0 ? 255 : r67_wait_child(pid);
        s->n[code == 0 ? 0 : code == 2 ? 1 : code == 128 + SIGALRM ? 2 : 3]++;
    }
    return NULL;
}

/* Joins threads 0 .. started-1 (a failed join terminates the process). */
static void join_started(pthread_t *th, int started, const char *what) {
    for (int t = 0; t < started; ++t) join_or_die(th[t], what);
}

/* 4 threads x 40 concurrent forks; out[0..3] = created afresh, refused create, hung, failed. Returns 0, or -1 when
 * a pthread_create failed (started workers are released and joined first; a failed join terminates the process). */
int32_t r67_fork_storm(const R67Api *a, RtFfiState *st, uint64_t h, int64_t *out) {
    atomic_int ready = 0, abort_start = 0;
    StormArg sa[STORM_THREADS];
    pthread_t th[STORM_THREADS];
    int started = 0;
    fflush(stdout);
    for (; started < STORM_THREADS; ++started) {
        sa[started] = (StormArg){a, st, h, &ready, &abort_start, {0, 0, 0, 0}};
        if (pthread_create(&th[started], NULL, storm_main, &sa[started]) != 0) {
            atomic_store(&abort_start, 1);
            break;
        }
    }
    join_started(th, started, "fork-storm worker");
    memset(out, 0, 4 * sizeof(int64_t));
    for (int t = 0; t < started; ++t) {
        for (int i = 0; i < 4; ++i) out[i] += sa[t].n[i];
    }
    return started == STORM_THREADS ? 0 : -1;
}

typedef struct {
    const R67Api *a;
    RtFfiState *st;
    int tid;
    int bad;
} BurstArg;

/* Sends 200 PINGs with distinct req_ids; a reply meant for another thread means calls were not excluded. */
static void *burst_main(void *p) {
    BurstArg *b = (BurstArg *)p;
    char line[64], want[64], out[128];
    for (int i = 0; i < 200; ++i) {
        int id = b->tid * 1000 + i + 1;
        snprintf(line, sizeof(line), "V1 %d PING", id);
        snprintf(want, sizeof(want), "OK %d PONG\n", id);
        if (send_line(b->a, b->st, line, out, sizeof(out)) != RT_FFI_OK || strcmp(out, want) != 0) b->bad++;
    }
    return NULL;
}

/* 4 threads x 200 PINGs; returns the number of wrong replies, or -1 when a pthread_create failed (only the started
 * workers are joined; a failed join terminates the process). */
int32_t r67_ping_burst(const R67Api *a, RtFfiState *st) {
    BurstArg ba[STORM_THREADS];
    pthread_t th[STORM_THREADS];
    int started = 0, bad = 0;
    for (; started < STORM_THREADS; ++started) {
        ba[started] = (BurstArg){a, st, started + 1, 0};
        if (pthread_create(&th[started], NULL, burst_main, &ba[started]) != 0) break;
    }
    join_started(th, started, "PING burst worker");
    for (int t = 0; t < started; ++t) bad += ba[t].bad;
    return started == STORM_THREADS ? bad : -1;
}

/* In R67_INPROC builds: bit 0 = g_ffi_mu unlocked, bit 1 = no owner and zero users, bit 2 = the parent never
 * marked itself a fork child, bit 3 = glibc (bit 1 meaningful); -1 in dlopen builds. */
int32_t r67_inproc_mutex_state(void) {
#ifdef R67_INPROC
    bool mu_free = pthread_mutex_trylock(&g_ffi_mu) == 0;
    if (mu_free) pthread_mutex_unlock(&g_ffi_mu);
    int32_t r = mu_free ? 1 : 0;
#ifdef __GLIBC__
    r |= 8 | ((g_ffi_mu.__data.__owner == 0 && g_ffi_mu.__data.__nusers == 0) ? 2 : 0);
#endif
    return r | (g_ffi_fork_state == FFI_FORK_NONE ? 4 : 0);
#else
    return -1;
#endif
}

/* Writes s to stdout with write(2) only, so signal handlers can report. */
static void say(const char *s) {
    size_t n = strlen(s);
    while (n > 0) {
        ssize_t w = write(1, s, n);
        if (w <= 0) return;
        s += w;
        n -= (size_t)w;
    }
}

static char g_case[64];
static char g_watch_what[160];
static char g_bus_step[200];
static volatile sig_atomic_t g_host_sigbus = 0;

/* Parent watchdog: a call that never returns means the entry-point mutex was left locked. */
static void watchdog_fire(int sig) {
    (void)sig;
    say("[FAIL] "); say(g_case); say(": "); say(g_watch_what); say(" (hung: the entry-point mutex was left locked)\n");
    _exit(4);
}

/* The host's own SIGBUS handler in mmap-trunc: reaching it means a runtime copy faulted outside the guard. */
static void trunc_sigbus(int sig) {
    (void)sig;
    say("[FAIL] "); say(g_case); say(": SIGBUS escaped the runtime (a host without a handler dies) during ");
    say(g_bus_step); say("\n");
    _exit(3);
}

/* The host application's own SIGBUS handler in dlclose. */
static void host_sigbus(int sig) {
    (void)sig;
    g_host_sigbus = 1;
}

/* Installs handler h for sig. */
static void on_signal(int sig, void (*h)(int)) {
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = h;
    sigemptyset(&sa.sa_mask);
    sigaction(sig, &sa, NULL);
}

/* Copies s into a fixed signal-safe buffer. */
static void set_text(char *dst, size_t cap, const char *s) {
    snprintf(dst, cap, "%s", s);
}

void r67_set_case(const char *c) { set_text(g_case, sizeof(g_case), c); }
void r67_set_bus_step(const char *s) { set_text(g_bus_step, sizeof(g_bus_step), s); }

/* Arms the parent watchdog for what (secs > 0) or disarms it (secs == 0). */
void r67_watchdog(const char *what, uint32_t secs) {
    set_text(g_watch_what, sizeof(g_watch_what), what);
    if (secs > 0) on_signal(SIGALRM, watchdog_fire);
    alarm(secs);
}

/* mode 0: the mmap-trunc host SIGBUS handler; 1: the dlclose host handler. */
void r67_install_sigbus(int32_t mode) { on_signal(SIGBUS, mode == 0 ? trunc_sigbus : host_sigbus); }

/* 1 iff the current SIGBUS disposition is the dlclose host handler. */
int32_t r67_sigbus_is_host(void) {
    struct sigaction cur;
    sigaction(SIGBUS, NULL, &cur);
    return cur.sa_handler == host_sigbus;
}

/* Forks a child that raises SIGBUS (exit 0 iff the host handler ran) or, with raise_bus == 0, exits at once. */
int32_t r67_fork_sigbus_child(int32_t raise_bus) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        if (raise_bus) raise(SIGBUS);
        _exit(!raise_bus || g_host_sigbus ? 0 : 7);
    }
    return pid < 0 ? 255 : r67_wait_child(pid);
}
