/* C harness for tests/ml/m13_bug_swarm_opus_rev2_r67_test.aln: lifecycle regressions of the in-process
 * Alien-ML runtime (libalien_ml_rt.so, ext/ml/rt_ffi_api.h).
 *
 *   harness <case> <libalien_ml_rt.so> <scratch-dir>
 *
 * Built twice by the test: against the shared library through dlopen(), and with -DR67_INPROC (the library
 * source compiled into the harness, so ASan+UBSan instrument the runtime itself). Every check prints
 * "[PASS] <case>: <what>" or "[FAIL] <case>: <what> (...)"; the exit status is 0 iff no check failed.
 *
 * Cases:
 *   shm        SHM_INIT / SHM_ENTER / SHM_DETACH with a zero-padded req_id longer than 31 digits are refused
 *              like the plain spelling: no ring is served out of the caller's response buffer, no rpc.shm is
 *              created, and the session stays open.
 *   fork       A fork() child gets RT_FFI_E_CLOSED from the inherited runtime (instead of hanging in the
 *              worker-pool barrier) and can create, use and destroy a fresh one; the parent is unaffected.
 *   fork-busy  fork() while another thread is inside a call: the child never blocks on the inherited
 *              entry-point mutex, and refuses alien_ml_ffi_create when the state may be half-updated.
 *   dlclose    After destroy + dlclose() the process SIGBUS disposition is the host's again (the mmap guard
 *              no longer points into unmapped code); reload and fork after dlclose still work.
 *   dlpack     DLPack export refuses a zero-size shape whose compact strides overflow int64 (no consumer can
 *              represent it), and exported descriptors stay safe to delete after destroy.
 *   fork-storm 4 threads fork() 40 children each at the same time (R68 HIGH-1): no child hangs or fails, and
 *              the parent's entry-point mutex is released after every fork: a PING answers at once, a later
 *              fork's child creates a fresh runtime, 4 threads x 200 PINGs each get their own reply, and in
 *              -DR67_INPROC builds g_ffi_mu is unlocked with no owner and a zero user count. Only the dlopen
 *              build interleaves the fork handlers of different threads: ASan's own atfork locks serialize
 *              them, so the ASan+UBSan build checks the same invariants without the race.
 *   mmap-trunc Typed downloads from, and alien_ml_ffi_write into, mmap-backed tables whose backing files were
 *              truncated (R68 LOW-1) fail with RT_FFI_E_RPC "ERR_IO ... SIGBUS ..." like the wire DOWNLOAD,
 *              instead of killing the host with SIGBUS; the host's own SIGBUS handler is never reached and the
 *              session keeps working.
 */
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

static int g_fail = 0;
static const char *g_case = "";

/* Records one expectation. */
static void check(bool ok, const char *what, const char *detail) {
    printf("%s %s: %s%s%s%s\n", ok ? "[PASS]" : "[FAIL]", g_case, what, ok || !detail ? "" : " (", ok || !detail ? "" : detail,
           ok || !detail ? "" : ")");
    fflush(stdout);
    if (!ok) g_fail++;
}

/* Binds the API, through dlopen() unless the runtime is compiled in. */
static bool load_api(R67Api *a, const char *so) {
    memset(a, 0, sizeof(*a));
#ifdef R67_INPROC
    (void)so;
    a->create = alien_ml_ffi_create;
    a->destroy = alien_ml_ffi_destroy;
    a->rpc = alien_ml_ffi_rpc;
    a->upload = alien_ml_ffi_upload;
    a->free_h = alien_ml_ffi_free;
    a->stats = alien_ml_ffi_stats;
    a->session_id = alien_ml_ffi_session_id;
    a->last_error = alien_ml_ffi_last_error;
    a->dlpack = alien_ml_ffi_dlpack_export;
    a->write = alien_ml_ffi_write;
    a->download = alien_ml_ffi_download;
    a->download_f32 = alien_ml_ffi_download_f32;
    a->download_f32_as_f64 = alien_ml_ffi_download_f32_as_f64;
    return true;
#else
    a->dl = dlopen(so, RTLD_NOW | RTLD_LOCAL);
    if (!a->dl) {
        check(false, "dlopen libalien_ml_rt.so", dlerror());
        return false;
    }
    *(void **)&a->create = dlsym(a->dl, "alien_ml_ffi_create");
    *(void **)&a->destroy = dlsym(a->dl, "alien_ml_ffi_destroy");
    *(void **)&a->rpc = dlsym(a->dl, "alien_ml_ffi_rpc");
    *(void **)&a->upload = dlsym(a->dl, "alien_ml_ffi_upload");
    *(void **)&a->free_h = dlsym(a->dl, "alien_ml_ffi_free");
    *(void **)&a->stats = dlsym(a->dl, "alien_ml_ffi_stats");
    *(void **)&a->session_id = dlsym(a->dl, "alien_ml_ffi_session_id");
    *(void **)&a->last_error = dlsym(a->dl, "alien_ml_ffi_last_error");
    *(void **)&a->dlpack = dlsym(a->dl, "alien_ml_ffi_dlpack_export");
    *(void **)&a->write = dlsym(a->dl, "alien_ml_ffi_write");
    *(void **)&a->download = dlsym(a->dl, "alien_ml_ffi_download");
    *(void **)&a->download_f32 = dlsym(a->dl, "alien_ml_ffi_download_f32");
    *(void **)&a->download_f32_as_f64 = dlsym(a->dl, "alien_ml_ffi_download_f32_as_f64");
    bool ok = a->create && a->destroy && a->rpc && a->upload && a->free_h && a->stats && a->session_id && a->last_error &&
              a->dlpack && a->write && a->download && a->download_f32 && a->download_f32_as_f64;
    if (!ok) check(false, "resolve alien_ml_ffi_* symbols", dlerror());
    return ok;
#endif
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

/* Uploads an n x n f32 matrix of small deterministic values. */
static uint64_t upload_matrix(const R67Api *a, RtFfiState *st, int n) {
    float *m = (float *)malloc((size_t)n * (size_t)n * sizeof(float));
    for (int i = 0; i < n * n; ++i) m[i] = (float)((i * 7) % 13) * 0.125f - 0.75f;
    uint64_t h = 0;
    int32_t rc = a->upload(st, RT_FFI_F32, m, (int64_t)n * n, &h);
    free(m);
    return rc == RT_FFI_OK ? h : 0;
}

/* Runs one pooled GEMM h x h of size n and frees the result; returns the rpc status (or -100 on a bad reply). */
static int32_t gemm_once(const R67Api *a, RtFfiState *st, uint64_t h, int n) {
    char line[160], out[256];
    snprintf(line, sizeof(line), "V1 5 GEMM %llu %llu %d %d %d 0 0", (unsigned long long)h, (unsigned long long)h, n, n, n);
    int32_t rc = send_line(a, st, line, out, sizeof(out));
    if (rc != RT_FFI_OK) return rc;
    uint64_t r = reply_handle(out);
    if (r == 0) return -100;
    return a->free_h(st, r);
}

/* Returns the session_dir= field of INFO in dir (empty when absent). */
static void session_dir(const R67Api *a, RtFfiState *st, char *dir, size_t cap) {
    static char out[1 << 16];
    dir[0] = '\0';
    if (send_line(a, st, "V1 4 INFO", out, sizeof(out)) != RT_FFI_OK) return;
    const char *p = strstr(out, " session_dir=");
    if (!p) return;
    p += 13;
    size_t n = 0;
    while (p[n] && p[n] != ' ' && p[n] != '\n' && n + 1 < cap) {
        dir[n] = p[n];
        n++;
    }
    dir[n] = '\0';
}

/* The SHM transport verbs with a req_id zero-padded past 31 digits must be refused in-process. */
static void case_shm(const R67Api *a) {
    RtFfiState *st = a->create("cpu", 2);
    check(st != NULL, "create cpu runtime", st ? NULL : a->last_error());
    if (!st) return;
    char dir[4096], shm_path[4200], out[1024], line[256];
    session_dir(a, st, dir, sizeof(dir));
    check(dir[0] == '/', "INFO reports the session directory", dir);
    snprintf(shm_path, sizeof(shm_path), "%s/rpc.shm", dir);
    static const char *verbs[] = {"SHM_INIT", "SHM_ENTER", "SHM_DETACH"};
    const char *want = "ERR 7 0 ERR_UNSUPPORTED SHM transport verbs are not available in-process\n";
    for (int pass = 0; pass < 2; ++pass) {
        for (int i = 0; i < 3; ++i) {
            char what[160];
            snprintf(line, sizeof(line), "V1 00000000000000000000000000000000000000007 %s", verbs[i]);
            int32_t rc;
            if (pass == 0) {
                /* First a heap response buffer smaller than the SHM ring header: under ASan a ring served out
                 * of it is a heap-buffer-overflow; otherwise only an overflow status may come back. */
                char *tiny = (char *)malloc(24);
                uint64_t n = 0;
                rc = a->rpc(st, line, strlen(line), tiny, 24, &n);
                free(tiny);
                snprintf(what, sizeof(what), "%s zero-padded with a 24-byte buffer only reports overflow", verbs[i]);
                check(rc == RT_FFI_E_OVERFLOW && n <= 24, what, NULL);
            } else {
                rc = send_line(a, st, line, out, sizeof(out));
                snprintf(what, sizeof(what), "%s with a 41-digit zero-padded req_id is refused as ERR_UNSUPPORTED", verbs[i]);
                check(rc == RT_FFI_OK && strcmp(out, want) == 0, what, out);
            }
            rc = send_line(a, st, "V1 8 PING", out, sizeof(out));
            snprintf(what, sizeof(what), "session stays open after %s (PING)", verbs[i]);
            check(rc == RT_FFI_OK && strcmp(out, "OK 8 PONG\n") == 0, what, out);
        }
    }
    struct stat sb;
    check(stat(shm_path, &sb) != 0 && errno == ENOENT, "no rpc.shm ring was created in the session directory", shm_path);
    char ref[1024];
    send_line(a, st, "V1 99999999999999999999999 PING", ref, sizeof(ref));
    int32_t rc = send_line(a, st, "V1 99999999999999999999999 SHM_ENTER", out, sizeof(out));
    check(rc == RT_FFI_OK && strcmp(out, ref) == 0 && strncmp(out, "ERR 0 0 ERR_PARSE", 17) == 0,
          "SHM_ENTER with an overflowing req_id gets the dispatcher's invalid req_id reply", out);
    rc = send_line(a, st, "V1 9 SHM_ENTER", out, sizeof(out));
    check(rc == RT_FFI_OK && strncmp(out, "ERR 9 0 ERR_UNSUPPORTED", 23) == 0, "plain SHM_ENTER is still refused", out);
    int64_t ah = -1;
    check(a->stats(st, &ah, NULL, NULL) == RT_FFI_OK && ah == 0, "no tensor handle leaked", NULL);
    check(a->destroy(st) == RT_FFI_OK, "destroy", a->last_error());
}

/* In a fork() child: the inherited runtime is closed, a fresh one works. Returns the child's exit code. */
static int fork_child_body(const R67Api *a, RtFfiState *old, uint64_t old_h, bool allow_unusable) {
    char out[256];
    int bad = 0;
    int32_t rc = send_line(a, old, "V1 2 PING", out, sizeof(out));
    if (rc != RT_FFI_E_CLOSED) {
        printf("  child: PING on the inherited runtime returned %d (want %d)\n", rc, RT_FFI_E_CLOSED);
        bad++;
    }
    rc = gemm_once(a, old, old_h, 64);
    if (rc != RT_FFI_E_CLOSED) {
        printf("  child: GEMM on the inherited runtime returned %d\n", rc);
        bad++;
    }
    if (a->session_id(old) != 0) {
        printf("  child: inherited session id is still live\n");
        bad++;
    }
    if (a->destroy(old) != RT_FFI_E_CLOSED) {
        printf("  child: destroy of the inherited runtime did not return RT_FFI_E_CLOSED\n");
        bad++;
    }
    RtFfiState *st2 = a->create("cpu", 2);
    if (!st2) {
        if (allow_unusable && strstr(a->last_error(), "forked while another thread") != NULL) return bad ? 1 : 2;
        printf("  child: fresh create failed: %s\n", a->last_error());
        return 1;
    }
    uint64_t h = upload_matrix(a, st2, 64);
    if (h == 0 || gemm_once(a, st2, h, 64) != RT_FFI_OK || a->free_h(st2, h) != RT_FFI_OK) {
        printf("  child: fresh runtime GEMM failed: %s\n", a->last_error());
        bad++;
    }
    int64_t ah = -1;
    if (a->stats(st2, &ah, NULL, NULL) != RT_FFI_OK || ah != 0) {
        printf("  child: fresh runtime has %lld live handles (inherited entries leaked into it?)\n", (long long)ah);
        bad++;
    }
    if (a->destroy(st2) != RT_FFI_OK) bad++;
    return bad ? 1 : 0;
}

/* Waits for a child; returns its exit code, or 128 + signal (SIGALRM means it hung). */
static int wait_child(pid_t pid) {
    int status = 0;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) return 255;
    }
    if (WIFSIGNALED(status)) return 128 + WTERMSIG(status);
    return WEXITSTATUS(status);
}

/* fork() with no call in flight. */
static void case_fork(const R67Api *a) {
    RtFfiState *st = a->create("cpu", 4);
    check(st != NULL, "create cpu runtime", st ? NULL : a->last_error());
    if (!st) return;
    uint64_t h = upload_matrix(a, st, 256);
    check(h != 0 && gemm_once(a, st, h, 256) == RT_FFI_OK, "parent GEMM starts the worker pool", a->last_error());
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        alarm(15);
        _exit(fork_child_body(a, st, h, false));
    }
    int code = wait_child(pid);
    char detail[64];
    snprintf(detail, sizeof(detail), "child status %d%s", code, code == 128 + SIGALRM ? " = hung" : "");
    check(code == 0, "fork child sees RT_FFI_E_CLOSED and creates a fresh runtime", detail);
    check(gemm_once(a, st, h, 256) == RT_FFI_OK, "parent runtime still works after fork", a->last_error());
    check(a->free_h(st, h) == RT_FFI_OK && a->destroy(st) == RT_FFI_OK, "parent destroy", a->last_error());
}

typedef struct {
    const R67Api *a;
    RtFfiState *st;
    uint64_t h;
    atomic_int stop;
    atomic_long calls;
} BusyArg;

/* Keeps a call in flight almost all the time (each GEMM holds the entry-point mutex). */
static void *busy_main(void *p) {
    BusyArg *b = (BusyArg *)p;
    while (!atomic_load(&b->stop)) {
        if (gemm_once(b->a, b->st, b->h, 384) != RT_FFI_OK) break;
        atomic_fetch_add(&b->calls, 1);
    }
    return NULL;
}

/* fork() while another thread is inside a call. */
static void case_fork_busy(const R67Api *a) {
    RtFfiState *st = a->create("cpu", 2);
    check(st != NULL, "create cpu runtime", st ? NULL : a->last_error());
    if (!st) return;
    BusyArg b = {a, st, upload_matrix(a, st, 384), 0, 0};
    check(b.h != 0, "upload the busy thread's matrix", a->last_error());
    if (b.h == 0) return;
    pthread_t th;
    pthread_create(&th, NULL, busy_main, &b);
    for (int w = 0; w < 30000 && atomic_load(&b.calls) < 2; ++w) usleep(1000);
    check(atomic_load(&b.calls) >= 2, "the busy thread keeps a call in flight", a->last_error());
    int hung = 0, other = 0, unusable = 0, fresh = 0;
    for (int k = 0; k < 8; ++k) {
        fflush(stdout);
        pid_t pid = fork();
        if (pid == 0) {
            alarm(10);
            _exit(fork_child_body(a, st, b.h, true));
        }
        int code = wait_child(pid);
        if (code == 128 + SIGALRM) hung++;
        else if (code == 2) unusable++;
        else if (code == 0) fresh++;
        else other++;
    }
    atomic_store(&b.stop, 1);
    pthread_join(th, NULL);
    char detail[160];
    snprintf(detail, sizeof(detail), "%d hung, %d failed, %d refused create (call in flight), %d created afresh", hung, other,
             unusable, fresh);
    check(hung == 0 && other == 0, "no fork child blocks on the inherited mutex", detail);
    check(unusable > 0, "a child forked during a call refuses alien_ml_ffi_create", detail);
    check(gemm_once(a, st, b.h, 64) == RT_FFI_OK, "parent runtime still works", a->last_error());
    check(a->free_h(st, b.h) == RT_FFI_OK && a->destroy(st) == RT_FFI_OK, "parent destroy", a->last_error());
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

/* What the parent waits for while the SIGALRM watchdog is armed. */
static const char *volatile g_watch_what = "";

/* Parent watchdog: a call that never returns means the entry-point mutex was left locked. */
static void watchdog_fire(int sig) {
    (void)sig;
    say("[FAIL] ");
    say(g_case);
    say(": ");
    say(g_watch_what);
    say(" (hung: the entry-point mutex was left locked)\n");
    _exit(4);
}

/* Arms the parent watchdog for what (secs > 0) or disarms it (secs == 0). */
static void watchdog(const char *what, unsigned secs) {
    g_watch_what = what;
    if (secs > 0) {
        struct sigaction sa;
        memset(&sa, 0, sizeof(sa));
        sa.sa_handler = watchdog_fire;
        sigemptyset(&sa.sa_mask);
        sigaction(SIGALRM, &sa, NULL);
    }
    alarm(secs);
}

/* In a fork() child: default SIGALRM action (never the parent's watchdog) and a hang timeout. */
static void child_alarm(unsigned secs) {
    signal(SIGALRM, SIG_DFL);
    alarm(secs);
}

enum { STORM_THREADS = 4, STORM_FORKS = 40 };

typedef struct {
    const R67Api *a;
    RtFfiState *st;
    uint64_t h;
    atomic_int *ready;
    int fresh, unusable, hung, failed;
} StormArg;

/* One storm thread: once all are ready, forks STORM_FORKS children back to back and classifies each exit. */
static void *storm_main(void *p) {
    StormArg *s = (StormArg *)p;
    atomic_fetch_add(s->ready, 1);
    while (atomic_load(s->ready) < STORM_THREADS) sched_yield();
    for (int k = 0; k < STORM_FORKS; ++k) {
        pid_t pid = fork();
        if (pid == 0) {
            child_alarm(20);
            _exit(fork_child_body(s->a, s->st, s->h, true));
        }
        int code = pid < 0 ? 255 : wait_child(pid);
        if (code == 0) s->fresh++;
        else if (code == 2) s->unusable++;
        else if (code == 128 + SIGALRM) s->hung++;
        else s->failed++;
    }
    return NULL;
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

/* After the storm the parent's entry-point mutex must be free and intact; then the parent is destroyed. */
static void storm_parent_checks(const R67Api *a, RtFfiState *st, uint64_t h) {
    char out[128], detail[96];
    watchdog("parent PING after the concurrent forks", 30);
    int32_t rc = send_line(a, st, "V1 1 PING", out, sizeof(out));
    watchdog("", 0);
    check(rc == RT_FFI_OK && strcmp(out, "OK 1 PONG\n") == 0, "the parent answers PING after the concurrent forks", out);
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        child_alarm(20);
        _exit(fork_child_body(a, st, h, false));
    }
    int code = wait_child(pid);
    snprintf(detail, sizeof(detail), "child status %d", code);
    check(code == 0, "a later lone fork() finds the mutex free: its child creates a fresh runtime", detail);
    BurstArg ba[STORM_THREADS];
    pthread_t th[STORM_THREADS];
    watchdog("4 threads x 200 PINGs after the concurrent forks", 60);
    for (int t = 0; t < STORM_THREADS; ++t) {
        ba[t] = (BurstArg){a, st, t + 1, 0};
        pthread_create(&th[t], NULL, burst_main, &ba[t]);
    }
    int bad = 0;
    for (int t = 0; t < STORM_THREADS; ++t) {
        pthread_join(th[t], NULL);
        bad += ba[t].bad;
    }
    watchdog("", 0);
    snprintf(detail, sizeof(detail), "%d wrong replies", bad);
    check(bad == 0, "4 threads x 200 PINGs each get their own reply (calls are still excluded)", detail);
#ifdef R67_INPROC
    bool mu_free = pthread_mutex_trylock(&g_ffi_mu) == 0;
    if (mu_free) pthread_mutex_unlock(&g_ffi_mu);
    check(mu_free, "g_ffi_mu is unlocked once every call returned", NULL);
#ifdef __GLIBC__
    check(g_ffi_mu.__data.__owner == 0 && g_ffi_mu.__data.__nusers == 0,
          "g_ffi_mu has no owner and a zero user count (no lost or unbalanced unlock)", NULL);
#endif
    check(g_ffi_fork_state == FFI_FORK_NONE, "the parent never marked itself as a fork() child", NULL);
#endif
    check(a->free_h(st, h) == RT_FFI_OK && a->destroy(st) == RT_FFI_OK, "parent destroy", a->last_error());
}

/* fork() from several threads at once with a live runtime: prepare/parent handlers of different threads
 * interleave (glibc runs them concurrently), so each thread must release exactly what its own prepare took. */
static void case_fork_storm(const R67Api *a) {
    RtFfiState *st = a->create("cpu", 2);
    check(st != NULL, "create cpu runtime", st ? NULL : a->last_error());
    if (!st) return;
    uint64_t h = upload_matrix(a, st, 64);
    check(h != 0 && gemm_once(a, st, h, 64) == RT_FFI_OK, "parent GEMM starts the worker pool", a->last_error());
    atomic_int ready = 0;
    StormArg sa[STORM_THREADS];
    pthread_t th[STORM_THREADS];
    fflush(stdout);
    for (int t = 0; t < STORM_THREADS; ++t) {
        sa[t] = (StormArg){a, st, h, &ready, 0, 0, 0, 0};
        pthread_create(&th[t], NULL, storm_main, &sa[t]);
    }
    int fresh = 0, unusable = 0, hung = 0, failed = 0;
    for (int t = 0; t < STORM_THREADS; ++t) {
        pthread_join(th[t], NULL);
        fresh += sa[t].fresh;
        unusable += sa[t].unusable;
        hung += sa[t].hung;
        failed += sa[t].failed;
    }
    char detail[200];
    snprintf(detail, sizeof(detail),
             "%d x %d forks: %d created afresh, %d refused create (prepare found the mutex taken), %d hung, %d failed",
             STORM_THREADS, STORM_FORKS, fresh, unusable, hung, failed);
    printf("[INFO] %s: %s\n", g_case, detail);
    check(hung == 0 && failed == 0, "no child of a concurrent fork() hangs or fails", detail);
    check(fresh > 0, "children of concurrent forks can create a fresh runtime", detail);
    storm_parent_checks(a, st, h);
}

/* Step reported if a SIGBUS ever reaches the host's handler in mmap-trunc. */
static const char *volatile g_bus_step = "";

/* The host's own SIGBUS handler in mmap-trunc: reaching it means a runtime copy faulted outside the guard. */
static void trunc_sigbus(int sig) {
    (void)sig;
    say("[FAIL] ");
    say(g_case);
    say(": SIGBUS escaped the runtime (a host without a handler dies) during ");
    say(g_bus_step);
    say("\n");
    _exit(3);
}

/* Writes n floats with values i * 0.25 to path. */
static bool write_f32_file(const char *path, int n) {
    FILE *f = fopen(path, "wb");
    if (!f) return false;
    bool ok = true;
    for (int i = 0; i < n && ok; ++i) {
        float v = (float)i * 0.25f;
        ok = fwrite(&v, sizeof(v), 1, f) == 1;
    }
    return fclose(f) == 0 && ok;
}

/* Opens path as an n-element f32 TBE_MMAP_OPEN table; returns its handle, or 0. */
static uint64_t mmap_open(const R67Api *a, RtFfiState *st, const char *path, int n, bool writable) {
    char line[4300], out[512];
    snprintf(line, sizeof(line), "V1 3 TBE_MMAP_OPEN %s f32 %d %d", path, n, writable ? 1 : 0);
    if (send_line(a, st, line, out, sizeof(out)) != RT_FFI_OK) return 0;
    return reply_handle(out);
}

/* The copy named by g_bus_step must have failed cleanly: RT_FFI_E_RPC with "ERR_IO ... SIGBUS ...". */
static void expect_io(const R67Api *a, int32_t rc) {
    const char *e = a->last_error();
    char what[200];
    snprintf(what, sizeof(what), "%s fails with ERR_IO (SIGBUS caught)", g_bus_step);
    check(rc == RT_FFI_E_RPC && strncmp(e, "ERR_IO ", 7) == 0 && strstr(e, "SIGBUS") != NULL, what, e);
}

/* The typed copies after the backing files shrank (read-only table to one page, writable table to empty). */
static void trunc_copies(const R67Api *a, RtFfiState *st, uint64_t hro, uint64_t hrw, float *f, double *d, int n) {
    uint64_t nb = 0, bytes = (uint64_t)n * sizeof(float);
    int64_t got = 0;
    g_bus_step = "alien_ml_ffi_download of the read-only table (faults on its second page)";
    expect_io(a, a->download(st, hro, f, bytes, &nb));
    g_bus_step = "alien_ml_ffi_download_f32 of the read-only table";
    expect_io(a, a->download_f32(st, hro, f, n, &got));
    g_bus_step = "alien_ml_ffi_download_f32_as_f64 of the read-only table";
    expect_io(a, a->download_f32_as_f64(st, hro, d, n, &got));
    g_bus_step = "alien_ml_ffi_download of the emptied writable table (faults on its first byte)";
    expect_io(a, a->download(st, hrw, f, bytes, &nb));
    g_bus_step = "alien_ml_ffi_download_f32_as_f64 of the emptied writable table";
    expect_io(a, a->download_f32_as_f64(st, hrw, d, n, &got));
    g_bus_step = "alien_ml_ffi_write into the emptied writable table";
    expect_io(a, a->write(st, hrw, f, bytes));
    char line[64], out[512];
    g_bus_step = "the wire DOWNLOAD of the read-only table";
    snprintf(line, sizeof(line), "V1 9 DOWNLOAD %llu", (unsigned long long)hro);
    int32_t rc = send_line(a, st, line, out, sizeof(out));
    check(rc == RT_FFI_OK && strncmp(out, "ERR 9 ", 6) == 0 && strstr(out, " ERR_IO ") && strstr(out, "SIGBUS"),
          "the wire DOWNLOAD reports the same ERR_IO", out);
}

/* Typed copies from and into mmap tables whose backing files were truncated must fail with ERR_IO. */
static void case_mmap_trunc(const R67Api *a, const char *scratch) {
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = trunc_sigbus;
    sigemptyset(&sa.sa_mask);
    sigaction(SIGBUS, &sa, NULL);
    RtFfiState *st = a->create("cpu", 2);
    check(st != NULL, "create cpu runtime", st ? NULL : a->last_error());
    if (!st) return;
    enum { N = 4096 }; /* 16 KiB: four pages */
    char ro[4096], rw[4096];
    snprintf(ro, sizeof(ro), "%s/r69_ro_%d.f32", scratch, (int)getpid());
    snprintf(rw, sizeof(rw), "%s/r69_rw_%d.f32", scratch, (int)getpid());
    check(write_f32_file(ro, N) && write_f32_file(rw, N), "write the table fixtures", ro);
    uint64_t hro = mmap_open(a, st, ro, N, false), hrw = mmap_open(a, st, rw, N, true);
    check(hro != 0 && hrw != 0, "TBE_MMAP_OPEN a read-only and a writable f32 table", a->last_error());
    float *f = (float *)calloc(N, sizeof(float));
    double *d = (double *)calloc(N, sizeof(double));
    int64_t got = 0;
    g_bus_step = "the copies before truncation";
    bool pre = f && d && a->download_f32(st, hro, f, N, &got) == RT_FFI_OK && got == N &&
               f[N - 1] == (float)(N - 1) * 0.25f && a->download_f32_as_f64(st, hro, d, N, &got) == RT_FFI_OK &&
               d[N - 1] == (double)(N - 1) * 0.25 && a->write(st, hrw, f, (uint64_t)N * sizeof(float)) == RT_FFI_OK;
    check(pre, "download, widen and write work before truncation", a->last_error());
    check(truncate(ro, 4096) == 0 && truncate(rw, 0) == 0, "truncate the read-only file to one page, the writable to 0",
          NULL);
    if (f && d && hro && hrw) trunc_copies(a, st, hro, hrw, f, d, N);
    char out[128];
    g_bus_step = "the calls after the faults";
    int32_t rc = send_line(a, st, "V1 10 PING", out, sizeof(out));
    check(rc == RT_FFI_OK && strcmp(out, "OK 10 PONG\n") == 0, "the session keeps working (PING)", out);
    int64_t ah = -1;
    check(a->stats(st, &ah, NULL, NULL) == RT_FFI_OK && ah == 2, "both tables are still live", NULL);
    check(a->free_h(st, hro) == RT_FFI_OK && a->free_h(st, hrw) == RT_FFI_OK &&
              a->stats(st, &ah, NULL, NULL) == RT_FFI_OK && ah == 0,
          "free both tables", a->last_error());
    check(a->destroy(st) == RT_FFI_OK, "destroy", a->last_error());
    unlink(ro);
    unlink(rw);
    free(f);
    free(d);
}

#ifndef R67_INPROC
static volatile sig_atomic_t g_host_sigbus = 0;

/* The host application's own SIGBUS handler. */
static void host_sigbus(int sig) {
    (void)sig;
    g_host_sigbus = 1;
}
#endif

/* The SIGBUS guard must not outlive the library. */
static void case_dlclose(const char *so, const char *scratch) {
#ifdef R67_INPROC
    (void)so;
    (void)scratch;
    check(true, "dlclose checks need the shared library build (skipped in-process)", NULL);
#else
    struct sigaction sa, cur;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = host_sigbus;
    sigemptyset(&sa.sa_mask);
    sigaction(SIGBUS, &sa, NULL);
    R67Api a;
    if (!load_api(&a, so)) return;
    RtFfiState *st = a.create("cpu", 2);
    check(st != NULL, "create cpu runtime", st ? NULL : a.last_error());
    if (!st) return;
    char path[4096], line[4300], out[512];
    snprintf(path, sizeof(path), "%s/r67_table_%d.f32", scratch, (int)getpid());
    FILE *f = fopen(path, "wb");
    float w[64];
    for (int i = 0; i < 64; ++i) w[i] = (float)i * 0.5f;
    bool wrote = f && fwrite(w, sizeof(float), 64, f) == 64;
    if (f) fclose(f);
    check(wrote, "write the mmap table fixture", path);
    snprintf(line, sizeof(line), "V1 1 TBE_MMAP_OPEN %s f32 64", path);
    send_line(&a, st, line, out, sizeof(out));
    uint64_t hm = reply_handle(out);
    snprintf(line, sizeof(line), "V1 2 TBE_QUANT_PACK %llu 8 8 8", (unsigned long long)hm);
    int32_t rc = send_line(&a, st, line, out, sizeof(out));
    check(hm != 0 && rc == RT_FFI_OK && strncmp(out, "OK 2 ", 5) == 0, "TBE_QUANT_PACK on an mmap table", out);
    sigaction(SIGBUS, NULL, &cur);
    check(cur.sa_handler != host_sigbus, "the mmap guard installed the library SIGBUS handler", NULL);
    check(a.destroy(st) == RT_FFI_OK, "destroy", a.last_error());
    unlink(path);
    check(dlclose(a.dl) == 0, "dlclose", dlerror());
    sigaction(SIGBUS, NULL, &cur);
    check(cur.sa_handler == host_sigbus, "after dlclose the SIGBUS disposition is the host's again", NULL);
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        raise(SIGBUS);
        _exit(g_host_sigbus ? 0 : 7);
    }
    int code = wait_child(pid);
    char detail[64];
    snprintf(detail, sizeof(detail), "child status %d%s", code, code == 128 + SIGSEGV ? " = SIGSEGV in unmapped code" : "");
    check(code == 0, "a SIGBUS after dlclose reaches the host handler", detail);
    /* Reload: a second dlopen gets a working runtime, and fork after its dlclose runs no unloaded handler. */
    R67Api b;
    if (!load_api(&b, so)) return;
    RtFfiState *st2 = b.create("cpu", 2);
    check(st2 != NULL && send_line(&b, st2, "V1 3 PING", out, sizeof(out)) == RT_FFI_OK && b.destroy(st2) == RT_FFI_OK,
          "dlopen again, create, PING, destroy", b.last_error());
    check(dlclose(b.dl) == 0, "second dlclose", dlerror());
    fflush(stdout);
    pid = fork();
    if (pid == 0) _exit(0);
    code = wait_child(pid);
    check(code == 0, "fork after dlclose (the library's fork handlers were dropped with it)", NULL);
#endif
}

/* DLPack export of zero-size shapes, and descriptors deleted after destroy. */
static void case_dlpack(const R67Api *a) {
    RtFfiState *st = a->create("cpu", 2);
    check(st != NULL, "create cpu runtime", st ? NULL : a->last_error());
    if (!st) return;
    uint64_t hz = 0, h6 = 0;
    float six[6] = {1, 2, 3, 4, 5, 6};
    check(a->upload(st, RT_FFI_F32, NULL, 0, &hz) == RT_FFI_OK && a->upload(st, RT_FFI_F32, six, 6, &h6) == RT_FFI_OK,
          "upload a zero-element and a 6-element f32 tensor", a->last_error());
    RtDLManagedTensor *mt = NULL;
    int64_t bad1[3] = {0, INT64_C(1) << 62, INT64_C(1) << 62};
    int32_t rc = a->dlpack(st, hz, 3, bad1, &mt);
    check(rc == RT_FFI_E_INVAL && mt == NULL, "shape [0, 2^62, 2^62] (compact strides overflow int64) is refused", a->last_error());
    int64_t bad2[2] = {0, INT64_MAX};
    mt = NULL;
    rc = a->dlpack(st, hz, 2, bad2, &mt);
    check(rc == RT_FFI_E_INVAL && mt == NULL, "shape [0, INT64_MAX] (byte stride overflows) is refused", a->last_error());
    int64_t ok1[3] = {7, 0, 3};
    rc = a->dlpack(st, hz, 3, ok1, &mt);
    check(rc == RT_FFI_OK && mt && mt->dl_tensor.ndim == 3 && mt->dl_tensor.shape[0] == 7 && mt->dl_tensor.shape[1] == 0,
          "shape [7, 0, 3] (zero dimension, small strides) is still exported", a->last_error());
    if (rc == RT_FFI_OK && mt) mt->deleter(mt);
    RtDLManagedTensor *keep0 = NULL, *keep6 = NULL;
    int64_t z5[2] = {0, 5}, s23[2] = {2, 3};
    check(a->dlpack(st, hz, 2, z5, &keep0) == RT_FFI_OK && a->dlpack(st, h6, 2, s23, &keep6) == RT_FFI_OK,
          "export [0, 5] and [2, 3]", a->last_error());
    check(a->destroy(st) == RT_FFI_OK, "destroy with two live descriptors", a->last_error());
    if (keep0) keep0->deleter(keep0);
    if (keep6) keep6->deleter(keep6);
    check(true, "descriptors deleted after destroy (ASan checks the frees)", NULL);
}

int main(int argc, char **argv) {
    if (argc < 4) {
        fprintf(stderr, "usage: %s shm|fork|fork-busy|fork-storm|dlclose|dlpack|mmap-trunc <libalien_ml_rt.so> <scratch-dir>\n",
                argv[0]);
        return 2;
    }
    g_case = argv[1];
    if (strcmp(argv[1], "dlclose") == 0) {
        case_dlclose(argv[2], argv[3]);
    } else {
        R67Api a;
        if (!load_api(&a, argv[2])) return 1;
        if (strcmp(argv[1], "shm") == 0) case_shm(&a);
        else if (strcmp(argv[1], "fork") == 0) case_fork(&a);
        else if (strcmp(argv[1], "fork-busy") == 0) case_fork_busy(&a);
        else if (strcmp(argv[1], "fork-storm") == 0) case_fork_storm(&a);
        else if (strcmp(argv[1], "dlpack") == 0) case_dlpack(&a);
        else if (strcmp(argv[1], "mmap-trunc") == 0) case_mmap_trunc(&a, argv[3]);
        else {
            fprintf(stderr, "unknown case %s\n", argv[1]);
            return 2;
        }
    }
    printf("[%s] %s: %d failed check(s)\n", g_fail ? "FAILED" : "DONE", g_case, g_fail);
    return g_fail ? 1 : 0;
}
