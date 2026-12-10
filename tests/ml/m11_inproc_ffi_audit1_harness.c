/* Audit-1 adversarial regression harness for the in-process multi-context FFI (libalien_ml_rt.so).
 *
 * Build (any C11 compiler; ideally once with -fsanitize=address,undefined and once with -fsanitize=thread):
 *   cc -std=c11 -O1 -g tests/ml/m11_inproc_ffi_audit1_harness.c -L<libdir> -Wl,-rpath,<libdir> -lalien_ml_rt \
 *      -pthread -ldl -lm -o audit1
 * Modes:
 *   --isolation      process-wide registries (dynamic embedding tables) stay private to their context and are
 *                    released by that context's destroy while another context stays live
 *   --hostile [cuda] forged/stale/double-closed context handles, cross-context tensor handles, slot exhaustion,
 *                    EXT_MULTI / UPLOAD_MULTI / DOWNLOAD_MULTI bounds
 *   --hammer [cuda]  8 threads x 4 contexts of upload / EW / download traffic, plus a create/destroy churn thread
 *                    and a thread racing calls against the destroy of its own context
 * Prints AUDIT1_<MODE>_PASSED on success. */
#define _GNU_SOURCE
#include <inttypes.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../../ext/ml/rt_ffi_api.h"

static atomic_int g_fails = 0;

static void chk(bool ok, const char *what) {
    if (ok) {
        printf("[PASS] %s\n", what);
    } else {
        printf("[FAIL] %s (last_error: %s)\n", what, alien_ml_ffi_last_error());
        atomic_fetch_add(&g_fails, 1);
    }
}

/* Runs one text command; returns the response length (negative on an FFI error). */
static int64_t cmd(RtFfiState *c, const char *line, char *resp, size_t cap) {
    resp[0] = '\0';
    return alien_ml_ffi_exec_cmd(c, line, (uint64_t)strlen(line), resp, cap);
}

/* Parses the u64 payload of an "OK <req> <u64>" reply, 0 when the reply is not OK. */
static uint64_t ok_u64(const char *resp) {
    if (strncmp(resp, "OK ", 3) != 0) return 0;
    const char *p = strchr(resp + 3, ' ');
    return p ? strtoull(p + 1, NULL, 10) : 0;
}

static int run_isolation(void) {
    char resp[512], line[256];
    RtFfiState *a = alien_ml_ffi_gpu_create("cpu", -1, 1);
    RtFfiState *b = alien_ml_ffi_gpu_create("cpu", -1, 1);
    chk(a != NULL && b != NULL, "isolation: two cpu contexts");
    if (!a || !b) return 1;
    cmd(a, "DYN_EMB_CREATE 64 8 f32 lru 0.01 7", resp, sizeof(resp));
    uint64_t ha = ok_u64(resp);
    chk(ha != 0, "isolation: context A creates a dynamic embedding table");
    snprintf(line, sizeof(line), "DYN_EMB_STATS %" PRIu64, ha);
    cmd(a, line, resp, sizeof(resp));
    chk(strncmp(resp, "OK ", 3) == 0, "isolation: owner context reads its table");
    cmd(b, line, resp, sizeof(resp));
    chk(strncmp(resp, "ERR ", 4) == 0, "isolation: another context cannot read the table");
    snprintf(line, sizeof(line), "DYN_EMB_FREE %" PRIu64, ha);
    cmd(b, line, resp, sizeof(resp));
    chk(strncmp(resp, "ERR ", 4) == 0, "isolation: another context cannot free the table");
    snprintf(line, sizeof(line), "DYN_EMB_STATS %" PRIu64, ha);
    cmd(a, line, resp, sizeof(resp));
    chk(strncmp(resp, "OK ", 3) == 0, "isolation: table survives the foreign free attempt");
    chk(alien_ml_ffi_destroy(a) == RT_FFI_OK, "isolation: destroy context A while B is live");
    /* A's table must be released now: a new context reusing the registry cannot see it and B still cannot. */
    RtFfiState *a2 = alien_ml_ffi_gpu_create("cpu", -1, 1);
    chk(a2 != NULL, "isolation: recreate a context");
    cmd(a2, line, resp, sizeof(resp));
    chk(strncmp(resp, "ERR ", 4) == 0, "isolation: destroyed context's table is not reachable from a new context");
    cmd(b, line, resp, sizeof(resp));
    chk(strncmp(resp, "ERR ", 4) == 0, "isolation: destroyed context's table is not reachable from B");
    /* B's own tables still work after A's destroy. */
    cmd(b, "DYN_EMB_CREATE 32 4 f32 lfu 0.01 9", resp, sizeof(resp));
    uint64_t hb = ok_u64(resp);
    snprintf(line, sizeof(line), "DYN_EMB_STATS %" PRIu64, hb);
    cmd(b, line, resp, sizeof(resp));
    chk(hb != 0 && strncmp(resp, "OK ", 3) == 0, "isolation: surviving context keeps its own table");
    chk(alien_ml_ffi_destroy(a2) == RT_FFI_OK && alien_ml_ffi_destroy(b) == RT_FFI_OK, "isolation: destroy all");
    if (atomic_load(&g_fails) == 0) printf("AUDIT1_ISOLATION_PASSED\n");
    return atomic_load(&g_fails) ? 1 : 0;
}

static int run_hostile(const char *be) {
    RtFfiState *a = alien_ml_ffi_gpu_create(be, strcmp(be, "cuda") == 0 ? 0 : -1, 2);
    RtFfiState *b = alien_ml_ffi_gpu_create(be, strcmp(be, "cuda") == 0 ? 0 : -1, 2);
    chk(a != NULL && b != NULL, "hostile: two contexts");
    if (!a || !b) return 1;
    /* Forged context handles: NULL, small integers, a flipped live token. */
    RtFfiState *forged[4] = {NULL, (RtFfiState *)(uintptr_t)1, (RtFfiState *)(uintptr_t)UINTPTR_MAX,
                             (RtFfiState *)((uintptr_t)a ^ (uintptr_t)2)};
    for (int i = 0; i < 4; ++i) {
        chk(alien_ml_ffi_cuda_sync(forged[i]) == RT_FFI_E_CLOSED, "hostile: forged context handle refused");
        chk(alien_ml_ffi_destroy(forged[i]) == RT_FFI_E_CLOSED, "hostile: forged destroy refused");
    }
    /* Cross-context tensor handle. */
    float v[16];
    for (int i = 0; i < 16; ++i) v[i] = (float)i;
    uint64_t ha = 0;
    chk(alien_ml_ffi_upload(a, RT_FFI_F32, v, 16, &ha) == RT_FFI_OK, "hostile: upload in A");
    float out[16];
    uint64_t nb = 0;
    chk(alien_ml_ffi_download(b, ha, out, sizeof(out), &nb) == RT_FFI_E_STALE, "hostile: A's tensor stale in B");
    chk(alien_ml_ffi_free(b, ha) == RT_FFI_E_STALE, "hostile: B cannot free A's tensor");
    /* Size / count bounds. */
    uint64_t h = 0;
    chk(alien_ml_ffi_upload(a, RT_FFI_F32, v, -1, &h) == RT_FFI_E_INVAL, "hostile: negative numel");
    chk(alien_ml_ffi_upload(a, RT_FFI_F32, v, INT64_MAX, &h) != RT_FFI_OK, "hostile: INT64_MAX numel refused");
    chk(alien_ml_ffi_upload(a, 99, v, 4, &h) == RT_FFI_E_DTYPE, "hostile: unknown dtype");
    int32_t dts[2] = {RT_FFI_F32, RT_FFI_F32};
    const void *ptrs[2] = {v, v};
    int64_t nums[2] = {16, (int64_t)(SIZE_MAX / 2)};
    uint64_t hs[2] = {0, 0};
    chk(alien_ml_ffi_upload_multi(a, RT_FFI_MULTI_MAX + 1, dts, ptrs, nums, hs) == RT_FFI_E_INVAL,
        "hostile: upload_multi count above max");
    chk(alien_ml_ffi_upload_multi(a, 2, dts, ptrs, nums, hs) != RT_FFI_OK && hs[0] == 0 && hs[1] == 0,
        "hostile: upload_multi rolls back on an overflowing element");
    int64_t live = -1;
    chk(alien_ml_ffi_stats(a, &live, NULL, NULL) == RT_FFI_OK && live == 1, "hostile: rollback leaked no slot");
    uint64_t cap1 = 4;
    void *dsts[1] = {out};
    chk(alien_ml_ffi_download_multi(a, 1, &ha, dsts, &cap1, NULL) == RT_FFI_E_OVERFLOW, "hostile: download cap");
    /* EXT_MULTI bounds: too many ops, nested batch, lifecycle verbs, control bytes. */
    size_t big_n = 4097u * 2u + 8u;
    char *big = (char *)malloc(big_n);
    size_t pos = 0;
    for (int i = 0; i < 4097; ++i) { big[pos++] = 'X'; big[pos++] = ';'; }
    int32_t cnt = -1;
    chk(alien_ml_ffi_ext_multi(a, big, pos, &cnt) != RT_FFI_OK, "hostile: EXT_MULTI above 4096 ops refused");
    free(big);
    const char *bad[] = {"EXT_MULTI CGRAPH_BEGIN", "SHUTDOWN", "PLAN_RUN 1", "SHM_ATTACH x", "X\r"};
    for (int i = 0; i < 5; ++i) {
        chk(alien_ml_ffi_ext_multi(a, bad[i], strlen(bad[i]), &cnt) != RT_FFI_OK, "hostile: EXT_MULTI verb refused");
    }
    chk(alien_ml_ffi_ext_multi(a, "", 0, &cnt) == RT_FFI_OK && cnt == 0, "hostile: empty EXT_MULTI is a no-op");
    chk(alien_ml_ffi_cuda_sync(a) == RT_FFI_OK, "hostile: context A still healthy");
    /* Double close and use after close. */
    chk(alien_ml_ffi_destroy(a) == RT_FFI_OK, "hostile: destroy A");
    chk(alien_ml_ffi_destroy(a) == RT_FFI_E_CLOSED, "hostile: double destroy refused");
    chk(alien_ml_ffi_download(a, ha, out, sizeof(out), &nb) == RT_FFI_E_CLOSED, "hostile: use after destroy refused");
    chk(alien_ml_ffi_cuda_sync(b) == RT_FFI_OK, "hostile: context B unaffected by A's destroy");
    chk(alien_ml_ffi_destroy(b) == RT_FFI_OK, "hostile: destroy B");
    /* Slot exhaustion: RT_FFI_MAX_CONTEXTS live contexts, the next one is refused, then all close. */
    RtFfiState *many[RT_FFI_MAX_CONTEXTS + 1];
    int made = 0;
    for (int i = 0; i < RT_FFI_MAX_CONTEXTS + 1; ++i) {
        many[i] = alien_ml_ffi_gpu_create("cpu", -1, 1);
        if (many[i]) made++;
    }
    chk(made == RT_FFI_MAX_CONTEXTS && many[RT_FFI_MAX_CONTEXTS] == NULL, "hostile: context slots cap at the maximum");
    int closed = 0;
    for (int i = 0; i < RT_FFI_MAX_CONTEXTS + 1; ++i) {
        if (many[i] && alien_ml_ffi_destroy(many[i]) == RT_FFI_OK) closed++;
    }
    chk(closed == made, "hostile: every context closes");
    if (atomic_load(&g_fails) == 0) printf("AUDIT1_HOSTILE_PASSED\n");
    return atomic_load(&g_fails) ? 1 : 0;
}

typedef struct {
    RtFfiState *ctx;
    int tid, iters, errs;
    bool cuda; /* GEMM on the device (exact small-integer products) instead of the CPU-only EW_BINARY */
} Worker;

static void *traffic(void *arg) {
    Worker *w = (Worker *)arg;
    float a[64], b[64], o[64];
    char line[160], resp[160];
    for (int it = 0; it < w->iters; ++it) {
        float ref[64];
        for (int i = 0; i < 64; ++i) {
            a[i] = w->cuda ? (float)((w->tid + it + i) % 7) : (float)(w->tid + it + i);
            b[i] = w->cuda ? (float)(i % 5) : 0.5f * (float)i;
        }
        for (int r = 0; r < 8; ++r) {
            for (int c = 0; c < 8; ++c) {
                float acc = 0.0f;
                for (int k = 0; k < 8; ++k) acc += a[r * 8 + k] * b[k * 8 + c];
                ref[r * 8 + c] = w->cuda ? acc : a[r * 8 + c] + b[r * 8 + c];
            }
        }
        uint64_t ha = 0, hb = 0;
        if (alien_ml_ffi_upload(w->ctx, RT_FFI_F32, a, 64, &ha) != RT_FFI_OK ||
            alien_ml_ffi_upload(w->ctx, RT_FFI_F32, b, 64, &hb) != RT_FFI_OK) {
            if (w->errs++ == 0) printf("  worker %d upload: %s\n", w->tid, alien_ml_ffi_last_error());
            continue;
        }
        if (w->cuda) snprintf(line, sizeof(line), "GEMM %" PRIu64 " %" PRIu64 " 8 8 8 0 0", ha, hb);
        else snprintf(line, sizeof(line), "EW_BINARY add %" PRIu64 " %" PRIu64, ha, hb);
        uint64_t hc = (cmd(w->ctx, line, resp, sizeof(resp)) > 0) ? ok_u64(resp) : 0;
        uint64_t nb = 0;
        if (hc == 0) {
            if (w->errs++ == 0) printf("  worker %d EW_BINARY: %.150s | %s\n", w->tid, resp, alien_ml_ffi_last_error());
        } else if (alien_ml_ffi_download(w->ctx, hc, o, sizeof(o), &nb) != RT_FFI_OK) {
            if (w->errs++ == 0) printf("  worker %d download: %s\n", w->tid, alien_ml_ffi_last_error());
        } else {
            for (int i = 0; i < 64; ++i) {
                if (o[i] != ref[i]) {
                    if (w->errs++ == 0) printf("  worker %d mismatch at %d: %g != %g\n", w->tid, i, o[i], ref[i]);
                    break;
                }
            }
        }
        if (hc) (void)alien_ml_ffi_free(w->ctx, hc);
        (void)alien_ml_ffi_free(w->ctx, ha);
        (void)alien_ml_ffi_free(w->ctx, hb);
    }
    return NULL;
}

typedef struct {
    const char *be;
    int rounds, errs;
} Churn;

static void *churn(void *arg) {
    Churn *c = (Churn *)arg;
    for (int r = 0; r < c->rounds; ++r) {
        RtFfiState *x = alien_ml_ffi_gpu_create(c->be, strcmp(c->be, "cuda") == 0 ? 0 : -1, 1);
        if (!x) { c->errs++; continue; }
        float v[8] = {1, 2, 3, 4, 5, 6, 7, 8};
        uint64_t h = 0;
        if (alien_ml_ffi_upload(x, RT_FFI_F32, v, 8, &h) != RT_FFI_OK) c->errs++;
        char resp[128];
        (void)cmd(x, "DYN_EMB_CREATE 16 4 f32 lru 0.01 3", resp, sizeof(resp)); /* left for destroy to release */
        if (alien_ml_ffi_destroy(x) != RT_FFI_OK) c->errs++;
    }
    return NULL;
}

typedef struct {
    RtFfiState *ctx;
    atomic_bool stop;
    int bad;
} Racer;

static void *race_calls(void *arg) {
    Racer *r = (Racer *)arg;
    while (!atomic_load(&r->stop)) {
        int32_t rc = alien_ml_ffi_cuda_sync(r->ctx);
        if (rc != RT_FFI_OK && rc != RT_FFI_E_CLOSED) r->bad++;
        int64_t live = 0;
        rc = alien_ml_ffi_stats(r->ctx, &live, NULL, NULL);
        if (rc != RT_FFI_OK && rc != RT_FFI_E_CLOSED) r->bad++;
    }
    return NULL;
}

static int run_hammer(const char *be) {
    int dev = strcmp(be, "cuda") == 0 ? 0 : -1;
    RtFfiState *ctx[4];
    for (int i = 0; i < 4; ++i) {
        ctx[i] = alien_ml_ffi_gpu_create(be, dev, 2);
        chk(ctx[i] != NULL, "hammer: create context");
        if (!ctx[i]) return 1;
    }
    pthread_t th[8], tc, tr;
    Worker wk[8];
    for (int t = 0; t < 8; ++t) {
        wk[t] = (Worker){ctx[t % 4], t, 60, 0, dev == 0};
        pthread_create(&th[t], NULL, traffic, &wk[t]);
    }
    Churn ch = {be, 24, 0};
    pthread_create(&tc, NULL, churn, &ch);
    Racer rc;
    rc.ctx = alien_ml_ffi_gpu_create(be, dev, 1);
    atomic_init(&rc.stop, false);
    rc.bad = 0;
    chk(rc.ctx != NULL, "hammer: create raced context");
    pthread_create(&tr, NULL, race_calls, &rc);
    int errs = 0;
    for (int t = 0; t < 8; ++t) { pthread_join(th[t], NULL); errs += wk[t].errs; }
    pthread_join(tc, NULL);
    chk(alien_ml_ffi_destroy(rc.ctx) == RT_FFI_OK, "hammer: destroy a context while another thread calls it");
    atomic_store(&rc.stop, true);
    pthread_join(tr, NULL);
    chk(errs == 0, "hammer: 8 threads x 4 contexts bit-exact traffic");
    chk(ch.errs == 0, "hammer: create/destroy churn alongside traffic");
    chk(rc.bad == 0, "hammer: calls racing destroy see OK or CLOSED only");
    for (int i = 0; i < 4; ++i) {
        int64_t live = -1;
        chk(alien_ml_ffi_stats(ctx[i], &live, NULL, NULL) == RT_FFI_OK && live == 0, "hammer: no leaked handles");
        chk(alien_ml_ffi_destroy(ctx[i]) == RT_FFI_OK, "hammer: destroy");
    }
    if (atomic_load(&g_fails) == 0) printf("AUDIT1_HAMMER_PASSED\n");
    return atomic_load(&g_fails) ? 1 : 0;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: %s --isolation | --hostile [cuda] | --hammer [cuda]\n", argv[0]);
        return 2;
    }
    const char *be = (argc >= 3 && strcmp(argv[2], "cuda") == 0) ? "cuda" : "cpu";
    if (strcmp(argv[1], "--isolation") == 0) return run_isolation();
    if (strcmp(argv[1], "--hostile") == 0) return run_hostile(be);
    if (strcmp(argv[1], "--hammer") == 0) return run_hammer(be);
    return 2;
}
