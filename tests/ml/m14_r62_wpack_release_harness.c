/* C harness for tests/ml/m14_r62_wpack_release_test.aln: CPU_WPACK registry entries must die with their
 * in-process session (ext/ml/rt_gemm.h, ext/ml/alien_ml_rt_lib.c).
 *
 *   harness churn | fork
 *
 * The runtime is compiled into the harness (alien_ml_rt_lib.c), so it can read the registry's live-entry
 * count. Every check prints "[PASS] <case>: <what>" or "[FAIL] <case>: <what> (...)"; the exit status is 0
 * iff no check failed.
 *
 *   churn  90 in-process sessions, each at a fresh RtState address (the freed one is kept busy, as allocations
 *          between sessions do in a real host), register 100 weight packs each and are destroyed. Every
 *          CPU_WPACK must succeed and no entry may outlive its session. Before the fix the destroyed sessions'
 *          entries stayed live, the 8192-entry table filled in session 82 and every later CPU_WPACK failed
 *          with "ERR_OOM ... weight pack registry is full".
 *   fork   A fork() child abandons the parent's runtime: its first alien_ml_ffi_create must start with an empty
 *          registry (before the fix the parent's 64 live entries were inherited for good).
 */
#include "alien_ml_rt_lib.c"

#include <sys/mman.h>
#include <sys/wait.h>

static int g_fails = 0;

static void report(bool ok, const char *cs, const char *what, const char *detail) {
    printf("[%s] %s: %s%s%s%s\n", ok ? "PASS" : "FAIL", cs, what, detail[0] ? " (" : "", detail, detail[0] ? ")" : "");
    if (!ok) g_fails++;
}

static int live_entries(void) { return atomic_load_explicit(&rt_wpack_live, memory_order_relaxed); }

/* Uploads one 1x1 f32 weight and packs it; returns 1 on OK, 0 on an ERR reply (copied to err). */
static int pack_one(RtFfiState *h, int id, char *err, size_t errsz) {
    float w = 0.25f;
    uint64_t wh = 0, n = 0;
    char cmd[128], out[200];
    if (alien_ml_ffi_upload_f32(h, &w, 1, &wh) != RT_FFI_OK) {
        snprintf(err, errsz, "upload: %s", alien_ml_ffi_last_error());
        return 0;
    }
    snprintf(cmd, sizeof cmd, "V1 %d CPU_WPACK f32 %llu 0 1 1", id, (unsigned long long)wh);
    (void)alien_ml_ffi_rpc(h, cmd, strlen(cmd), out, sizeof out, &n);
    n = n < sizeof out ? n : sizeof out - 1;
    while (n > 0 && out[n - 1] == '\n') n--;
    out[n] = '\0';
    if (strncmp(out, "OK ", 3) == 0) return 1;
    snprintf(err, errsz, "%s", out);
    return 0;
}

/* True (after printing a [SKIP] line) when this build or CPU lacks the f32 pack kernels (no AVX-512F). */
static bool skip_unsupported(const char *cs, const char *err) {
    if (!strstr(err, "ERR_UNSUPPORTED")) return false;
    printf("[SKIP] %s: CPU_WPACK f32 needs an AVX-512F build and CPU (%s)\n", cs, err);
    return true;
}

/* Keeps the freed session's memory busy so the next session cannot reuse its address. */
static void hold_address(void *addr) {
    void *m = malloc(sizeof(RtState));
    if (m == addr) return;
    free(m);
    (void)mmap(addr, sizeof(RtState), PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0);
}

static void case_churn(void) {
    enum { SESSIONS = 90, PACKS = 100 };
    void *prev = NULL;
    int distinct = 0, failed = 0, leaked = 0;
    char first_err[320] = "";
    for (int s = 0; s < SESSIONS; ++s) {
        RtFfiState *h = alien_ml_ffi_create("cpu", 1);
        if (!h) {
            report(false, "churn", "alien_ml_ffi_create", alien_ml_ffi_last_error());
            return;
        }
        void *addr = (void *)g_ffi_live;
        if (addr != prev) distinct++;
        prev = addr;
        for (int p = 0; p < PACKS; ++p) {
            char err[240];
            if (!pack_one(h, p + 1, err, sizeof err)) {
                if (s == 0 && p == 0 && skip_unsupported("churn", err)) {
                    alien_ml_ffi_destroy(h);
                    return;
                }
                if (failed++ == 0) snprintf(first_err, sizeof first_err, "session %d pack %d: %s", s, p, err);
            }
        }
        alien_ml_ffi_destroy(h);
        if (live_entries() != 0) leaked++;
        hold_address(addr);
    }
    char d[400];
    snprintf(d, sizeof d, "%d sessions at %d distinct addresses", SESSIONS, distinct);
    report(distinct >= SESSIONS - 1, "churn", "every session lands at a fresh RtState address", d);
    snprintf(d, sizeof d, "%d of %d failed; first: %s", failed, SESSIONS * PACKS, first_err);
    report(failed == 0, "churn", "every CPU_WPACK succeeds across session churn", failed ? d : "");
    snprintf(d, sizeof d, "%d sessions left entries; %d live now", leaked, live_entries());
    report(leaked == 0 && live_entries() == 0, "churn", "no registry entry outlives its session", leaked ? d : "");
}

static void case_fork(void) {
    RtFfiState *h = alien_ml_ffi_create("cpu", 1);
    if (!h) {
        report(false, "fork", "alien_ml_ffi_create", alien_ml_ffi_last_error());
        return;
    }
    char err[240];
    int ok = pack_one(h, 1, err, sizeof err);
    if (!ok && skip_unsupported("fork", err)) {
        alien_ml_ffi_destroy(h);
        return;
    }
    for (int p = 1; p < 64; ++p) ok += pack_one(h, p + 1, err, sizeof err);
    report(ok == 64 && live_entries() == 64, "fork", "parent registers 64 packs", "");
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        RtFfiState *c = alien_ml_ffi_create("cpu", 1);
        int rc = 0;
        if (!c) rc = 2;
        else if (live_entries() != 0) rc = 3;
        else if (!pack_one(c, 1, err, sizeof err) || live_entries() != 1) rc = 4;
        if (c) alien_ml_ffi_destroy(c);
        if (rc == 0 && live_entries() != 0) rc = 5;
        _exit(rc);
    }
    int status = 0;
    (void)waitpid(pid, &status, 0);
    char d[128];
    snprintf(d, sizeof d, "child exit status %d", WIFEXITED(status) ? WEXITSTATUS(status) : -1);
    report(WIFEXITED(status) && WEXITSTATUS(status) == 0, "fork",
           "a fork child's runtime starts with an empty pack registry", WEXITSTATUS(status) ? d : "");
    report(live_entries() == 64, "fork", "the parent keeps its own packs", "");
    alien_ml_ffi_destroy(h);
    report(live_entries() == 0, "fork", "destroy releases the parent's packs", "");
}

int main(int argc, char **argv) {
    setenv("ALIEN_ML_THREADS", "1", 1);
    const char *cs = argc > 1 ? argv[1] : "";
    if (strcmp(cs, "churn") == 0) case_churn();
    else if (strcmp(cs, "fork") == 0) case_fork();
    else {
        fprintf(stderr, "usage: %s churn|fork\n", argv[0]);
        return 2;
    }
    return g_fails ? 1 : 0;
}
