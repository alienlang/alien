/* C harness for tests/ml/m14_r62_wpack_release_test.aln: CPU_WPACK registry entries must die with their
 * in-process session (ext/ml/rt_gemm.h, ext/ml/alien_ml_rt_lib.c).
 *
 *   harness churn | fork
 *
 * The runtime is compiled into the harness (alien_ml_rt_lib.c), so it can read the registry's live-entry
 * count. Every check prints "[PASS] <case>: <what>" or "[FAIL] <case>: <what> (...)"; the exit status is 0
 * iff no check failed.
 *
 *   churn  90 in-process sessions, each at a fresh RtState address (every destroyed session's address is kept
 *          busy, as allocations between sessions do in a real host; see AddrHold), register 100 weight packs
 *          each and are destroyed. Every CPU_WPACK must succeed, all 90 addresses must be distinct (the
 *          registry only fills while sessions land at fresh addresses, so the check guards the repro itself)
 *          and no entry may outlive its session. Before the fix the destroyed sessions' entries stayed live,
 *          the 8192-entry table filled in session 82 and every later CPU_WPACK failed with "ERR_OOM ...
 *          weight pack registry is full".
 *   fork   A fork() child abandons the parent's runtime: its first alien_ml_ffi_create must start with an empty
 *          registry (before the fix the parent's 64 live entries were inherited for good).
 */
#include "alien_ml_rt_lib.c"

#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

#define CHURN_SESSIONS 90
#define CHURN_PACKS 100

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
        /* g_ffi_err is 512 B and err is smaller, so the precision keeps gcc -O2 free of -Wformat-truncation. */
        snprintf(err, errsz, "upload: %.200s", alien_ml_ffi_last_error());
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

/* Observed store for the fallback allocation below, so no compiler can elide the malloc it keeps alive. */
static void *volatile g_hold_sink;

/* The destroyed sessions' RtState addresses, and what keeps each of them busy so no later session lands
 * there: a PROT_NONE reservation over its pages once the allocator has unmapped them (MAP_FIXED_NOREPLACE
 * never replaces a live mapping, so this cannot disturb memory still in use), else an allocation of the same
 * size that soaks the address up (a glibc bin or ASan's quarantine hands it to the next request of that size,
 * and the harness never gives it back). Both are released at the end of the case, so LSan sees no leak.
 * Addresses are kept as integers captured while the session was live: comparing a freed pointer against a
 * fresh malloc() result let clang -O1/-O2 fold the comparison to false. */
typedef struct {
    uintptr_t addrs[CHURN_SESSIONS]; /* RtState address of session s, captured while it was still live */
    bool pinned[CHURN_SESSIONS];     /* its pages are reserved, so the address cannot come back */
    void *mm[CHURN_SESSIONS];        /* the reservations, for munmap */
    void *held[CHURN_SESSIONS];      /* the fallback allocations, for free */
    int n_mm, n_held;
    size_t pgsz, mm_len;
} AddrHold;

/* Page size and the length that covers an RtState from its page-aligned start (one page of slack for the
 * offset of the allocation inside its first page; an unaligned mmap address fails with EINVAL). */
static void hold_init(AddrHold *h) {
    long pg = sysconf(_SC_PAGESIZE);
    memset(h, 0, sizeof *h);
    h->pgsz = pg > 0 ? (size_t)pg : 4096u;
    h->mm_len = ((sizeof(RtState) + h->pgsz - 1u) & ~(h->pgsz - 1u)) + h->pgsz;
}

/* Reserves the pages of addrs[j] when nothing is mapped there any more; true once that address is pinned. */
static bool hold_pin(AddrHold *h, int j) {
#ifdef MAP_FIXED_NOREPLACE
    void *pg = (void *)(h->addrs[j] & ~(uintptr_t)(h->pgsz - 1u));
    void *r = mmap(pg, h->mm_len, PROT_NONE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE | MAP_FIXED_NOREPLACE, -1, 0);
    if (r == MAP_FAILED) return false; /* EEXIST: the allocator still owns the region */
    if (r != pg) {                     /* a kernel that ignores the flag placed it elsewhere: keep nothing */
        munmap(r, h->mm_len);
        return false;
    }
    h->mm[h->n_mm++] = r;
    h->pinned[j] = true;
    return true;
#else
    (void)h;
    (void)j;
    return false; /* without MAP_FIXED_NOREPLACE only the allocation fallback is safe */
#endif
}

/* After a destroy: reserves every address the allocator has released by now (ASan's quarantine releases an
 * address about 21 sessions late) and, while session s's own address is still allocator-owned, takes the
 * allocation of that size the next session would otherwise be given. */
static void hold_after_destroy(AddrHold *h, int s) {
    for (int j = 0; j <= s; ++j) {
        if (!h->pinned[j]) (void)hold_pin(h, j);
    }
    if (h->pinned[s]) return;
    void *m = malloc(sizeof(RtState));
    g_hold_sink = m;
    if (m) h->held[h->n_held++] = m;
}

/* Distinct addresses among the first n sessions: adjacent inequality cannot see a cycle, and under ASan the
 * quarantine cycled through 21 addresses while every adjacent pair differed. */
static int hold_distinct(const AddrHold *h, int n) {
    int d = 0;
    for (int i = 0; i < n; ++i) {
        bool seen = false;
        for (int j = 0; j < i; ++j) seen = seen || h->addrs[j] == h->addrs[i];
        d += !seen;
    }
    return d;
}

/* Releases every allocation and reservation the case took. */
static void hold_release(AddrHold *h) {
    for (int i = 0; i < h->n_held; ++i) free(h->held[i]);
    for (int i = 0; i < h->n_mm; ++i) munmap(h->mm[i], h->mm_len);
    h->n_held = 0;
    h->n_mm = 0;
}

static void case_churn(void) {
    AddrHold hold;
    int failed = 0, leaked = 0;
    char first_err[320] = "";
    hold_init(&hold);
    for (int s = 0; s < CHURN_SESSIONS; ++s) {
        RtFfiState *h = alien_ml_ffi_create("cpu", 1);
        if (!h) {
            report(false, "churn", "alien_ml_ffi_create", alien_ml_ffi_last_error());
            hold_release(&hold);
            return;
        }
        hold.addrs[s] = (uintptr_t)g_ffi_live;
        for (int p = 0; p < CHURN_PACKS; ++p) {
            char err[240];
            if (!pack_one(h, p + 1, err, sizeof err)) {
                if (s == 0 && p == 0 && skip_unsupported("churn", err)) {
                    alien_ml_ffi_destroy(h);
                    hold_release(&hold);
                    return;
                }
                if (failed++ == 0) snprintf(first_err, sizeof first_err, "session %d pack %d: %s", s, p, err);
            }
        }
        alien_ml_ffi_destroy(h);
        if (live_entries() != 0) leaked++;
        hold_after_destroy(&hold, s);
    }
    int distinct = hold_distinct(&hold, CHURN_SESSIONS);
    hold_release(&hold);
    char d[400];
    snprintf(d, sizeof d, "%d sessions at %d distinct addresses", CHURN_SESSIONS, distinct);
    report(distinct == CHURN_SESSIONS, "churn", "every session lands at a fresh RtState address", d);
    snprintf(d, sizeof d, "%d of %d failed; first: %s", failed, CHURN_SESSIONS * CHURN_PACKS, first_err);
    report(failed == 0, "churn", "every CPU_WPACK succeeds across session churn", failed ? d : "");
    snprintf(d, sizeof d, "%d sessions left entries; %d live now", leaked, live_entries());
    report(leaked == 0 && live_entries() == 0, "churn", "no registry entry outlives its session", leaked ? d : "");
}

/* Waits for pid, retrying on EINTR, and describes a child that did not exit 0 in d. */
static bool child_ok(pid_t pid, char *d, size_t dsz) {
    int status = 0;
    pid_t w;
    do {
        w = waitpid(pid, &status, 0);
    } while (w < 0 && errno == EINTR);
    if (w != pid) {
        snprintf(d, dsz, "waitpid: %s", strerror(errno));
        return false;
    }
    if (WIFEXITED(status) && WEXITSTATUS(status) == 0) return true;
    if (WIFEXITED(status)) snprintf(d, dsz, "child exit status %d", WEXITSTATUS(status));
    else if (WIFSIGNALED(status)) snprintf(d, dsz, "child killed by signal %d", WTERMSIG(status));
    else snprintf(d, dsz, "child wait status 0x%x", (unsigned)status);
    return false;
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
    if (pid < 0) {
        snprintf(err, sizeof err, "fork: %s", strerror(errno));
        report(false, "fork", "a fork child's runtime starts with an empty pack registry", err);
        alien_ml_ffi_destroy(h);
        return;
    }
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
    char d[128] = "";
    bool kid = child_ok(pid, d, sizeof d);
    report(kid, "fork", "a fork child's runtime starts with an empty pack registry", kid ? "" : d);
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
