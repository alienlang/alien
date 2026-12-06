/* C harness for tests/ml/m13_gpu_plan_perf_test.aln (CR3-W1 review HIGH 1 and LOW 2).
 *
 *   harness dupout        duplicate CUDA Graph plan outputs on the first launch and on every replay (the
 *                         environment selects mock or physical CUDA, ALIEN_ML_PLAN_CGRAPH=1 and batching)
 *   harness topk-overlap  TOPK_F32 index / score overlap check on synthetic slot pairs, CPU and CUDA
 *
 * dupout: PLAN_CREATE refuses a plan that names one output register twice ("duplicate output reg"), so no wire
 * request reaches the capture path's duplicate-output handling: it is a defensive path. The harness
 * therefore compiles the runtime in (alien_ml_rt_lib.c), creates a plan with one output and rewrites the
 * compiled plan to return that register twice, which is exactly the state the capture code guards. For
 * `ALLOC f32 n` (zero) and `ALLOC f32 n; EW_BINARY add r:0 p:0` (the nonzero input) with n = 4 and
 * 1031, five runs each (one capture + first launch, then replays) must return two distinct handles with
 * the expected bytes, keep the session healthy (PING, not poisoned) and free independently: the second
 * output stays readable after the first is freed and the live handle count returns to its baseline.
 *
 * topk-overlap: the public protocol cannot make an f32 and an i64 slot share bytes, so rt_topk_check runs on
 * synthetic slot pairs (addresses only, never dereferenced) on both backends: disjoint, adjacent, partial,
 * contained, empty, and ranges ending at the top of the 64-bit address space, where an end-address
 * comparison would wrap.
 *
 * Every check prints "[PASS] ..." or "[FAIL] ..."; the exit status is 0 iff no check failed, and the
 * last line is DUPOUT_HARNESS_OK or TOPK_OVERLAP_HARNESS_OK on success.
 */
#include "alien_ml_rt_lib.c"

#include <stdio.h>

static int g_fails;

/* Records one check. */
static void check(bool ok, const char *what, const char *detail) {
    printf("[%s] %s%s%s\n", ok ? "PASS" : "FAIL", what, detail && detail[0] ? ": " : "", detail ? detail : "");
    if (!ok) g_fails++;
}

/* Sends one V1 line; returns true for an OK reply (reply text in out). */
static bool rpc(RtFfiState *s, const char *line, char *out, size_t cap) {
    uint64_t n = 0;
    out[0] = '\0';
    if (alien_ml_ffi_rpc(s, line, strlen(line), out, cap, &n) != RT_FFI_OK) return false;
    if (n < cap) out[n] = '\0';
    out[strcspn(out, "\r\n")] = '\0';
    return strncmp(out, "OK", 2) == 0;
}

/* Live handle count. */
static int64_t live(RtFfiState *s) {
    int64_t h = -1;
    (void)alien_ml_ffi_stats(s, &h, NULL, NULL);
    return h;
}

/* Creates a one-output plan and rewrites it to return its output register twice; returns the id or -1. */
static int64_t dup_plan(RtFfiState *s, const char *body) {
    char line[256], out[256];
    snprintf(line, sizeof(line), "V1 7 PLAN_CREATE_INLINE %s", body);
    if (!rpc(s, line, out, sizeof(out))) {
        check(false, "PLAN_CREATE", out);
        return -1;
    }
    int64_t id = strtoll(out + 5, NULL, 10);
    RtCompiledPlan *pl = rt_plan_lookup(g_ffi_live, (int)id);
    int *o = pl && pl->n_outputs == 1 ? (int *)realloc(pl->out_regs, 2 * sizeof(int)) : NULL;
    if (!o) {
        check(false, "rewrite the compiled plan to a duplicate output", body);
        return -1;
    }
    o[1] = o[0];
    pl->out_regs = o;
    pl->n_outputs = 2;
    return id;
}

/* One run: distinct handles, expected bytes in both, healthy session, independent frees. */
static void dup_run(RtFfiState *s, const char *tag, int64_t id, const uint64_t *in, int n_in, const float *want,
                    int64_t n) {
    char out[256], what[160];
    uint64_t o[2] = {0, 0};
    int32_t no = 0;
    float *got = (float *)calloc((size_t)n + 1, sizeof(float));
    int32_t rc = alien_ml_ffi_plan_run(s, id, in, n_in, NULL, 0, o, 2, &no);
    snprintf(what, sizeof(what), "%s: PLAN_RUN returns two distinct handles", tag);
    check(rc == RT_FFI_OK && no == 2 && o[0] != o[1], what, rc == RT_FFI_OK ? "" : alien_ml_ffi_last_error());
    snprintf(what, sizeof(what), "%s: session healthy after the run (PING, not poisoned)", tag);
    check(rpc(s, "V1 8 PING", out, sizeof(out)) && !(g_ffi_live)->poisoned, what, out);
    for (int k = 0; k < 2 && rc == RT_FFI_OK && got; ++k) {
        int64_t gn = -1;
        bool ok = alien_ml_ffi_download_f32(s, o[k], got, n, &gn) == RT_FFI_OK && gn == n &&
                  memcmp(got, want, (size_t)n * sizeof(float)) == 0;
        snprintf(what, sizeof(what), "%s: output %d bytes%s", tag, k, k ? " after freeing output 0" : "");
        check(ok, what, ok ? "" : alien_ml_ffi_last_error());
        snprintf(what, sizeof(what), "%s: output %d frees independently", tag, k);
        check(alien_ml_ffi_free(s, o[k]) == RT_FFI_OK, what, "");
    }
    free(got);
}

/* Five runs (capture + first launch, then replays) of one duplicate-output plan, then the leak check. */
static void dup_case(RtFfiState *s, const char *tag, const char *body, const uint64_t *in, int n_in,
                     const float *want, int64_t n) {
    char line[64], out[512], what[160];
    int64_t base = live(s);
    int64_t id = dup_plan(s, body);
    if (id < 0) return;
    for (int r = 0; r < 5; ++r) dup_run(s, tag, id, in, n_in, want, n);
    snprintf(line, sizeof(line), "V1 9 PLAN_INFO %lld", (long long)id);
    bool ok = rpc(s, line, out, sizeof(out));
    snprintf(what, sizeof(what), "%s: captured once, then replayed", tag);
    check(ok && strstr(out, " captures=1 ") && !strstr(out, " replays=0 ") && !strstr(out, " replays=1 ") &&
              !strstr(out, " replays=2 ") && !strstr(out, " replays=3 "), what, out);
    snprintf(line, sizeof(line), "V1 10 PLAN_FREE %lld", (long long)id);
    (void)rpc(s, line, out, sizeof(out));
    snprintf(what, sizeof(what), "%s: no handle leak", tag);
    check(live(s) == base, what, "");
}

/* A synthetic slot of numel elements at byte address addr on the given backend. */
static RtSlot synth_slot(bool cuda, RtDtype dt, int64_t numel, uint64_t addr) {
    RtSlot s;
    memset(&s, 0, sizeof(s));
    s.in_use = true;
    s.is_cuda = cuda;
    s.dtype = dt;
    s.numel = numel;
    s.nbytes = (size_t)numel * rt_dtype_size(dt);
    if (cuda) s.dev_ptr = (CUdeviceptr)addr;
    else s.host_ptr = (void *)(uintptr_t)addr;
    return s;
}

/* rt_topk_check on scores f32[N] at xa and indices i64[K] at ia (B = 1): true when accepted. */
static bool topk_accepts(bool cuda, int64_t n, uint64_t xa, int64_t k, uint64_t ia, char *ec, char *eb) {
    static RtState st; /* large: never on the stack; only is_cuda is read */
    st.is_cuda = cuda;
    RtSlot x = synth_slot(cuda, DT_F32, n, xa), i = synth_slot(cuda, DT_I64, k, ia);
    ec[0] = eb[0] = '\0';
    return rt_topk_check(&st, &x, 1, n, k, &i, ec, eb, 256);
}

/* LOW 2: the overlap check on integer addresses, both backends. */
static int topk_overlap_main(void) {
    static const struct { const char *what; int64_t n; uint64_t xa; int64_t k; uint64_t ia; bool overlap; } cs[] = {
        {"disjoint, indices right after the scores", 100, 0x10000, 10, 0x10000 + 400, false},
        {"indices overlap the last score", 100, 0x10000, 10, 0x10000 + 392, true},
        {"indices end right before the scores", 100, 0x10000, 10, 0x10000 - 80, false},
        {"indices overlap the first score", 100, 0x10000, 10, 0x10000 - 79, true},
        {"indices inside the scores", 100, 0x10000, 10, 0x10000 + 40, true},
        {"same start address", 100, 0x10000, 10, 0x10000, true},
        {"empty indices at the scores' address", 100, 0x10000, 0, 0x10000, false},
        {"scores end at 2^64, indices inside them", 100, UINT64_MAX - 399, 10, UINT64_MAX - 199, true},
        {"indices end at 2^64, scores inside them", 16, UINT64_MAX - 63, 10, UINT64_MAX - 79, true},
        {"scores end at 2^64, indices far below", 100, UINT64_MAX - 399, 10, 0x1000, false},
        {"indices end at 2^64, scores far below", 100, 0x1000, 10, UINT64_MAX - 79, false},
    };
    char ec[64], eb[256], what[200];
    for (int b = 0; b < 2; ++b) {
        for (size_t c = 0; c < sizeof(cs) / sizeof(cs[0]); ++c) {
            bool ok = topk_accepts(b == 1, cs[c].n, cs[c].xa, cs[c].k, cs[c].ia, ec, eb);
            bool want_ok = !cs[c].overlap;
            snprintf(what, sizeof(what), "%s TOPK_F32 %s: %s", b ? "CUDA" : "CPU", cs[c].what,
                     want_ok ? "accepted" : "refused as an overlap");
            check(ok == want_ok && (want_ok || strstr(eb, "overlap")), what, eb);
        }
    }
    if (g_fails) {
        printf("TOPK_OVERLAP_HARNESS_FAILED %d\n", g_fails);
        return 1;
    }
    printf("TOPK_OVERLAP_HARNESS_OK\n");
    return 0;
}

int main(int argc, char **argv) {
    if (argc > 1 && strcmp(argv[1], "topk-overlap") == 0) return topk_overlap_main();
    if (argc > 1 && strcmp(argv[1], "dupout") != 0) {
        printf("usage: %s dupout|topk-overlap\n", argv[0]);
        return 2;
    }
    RtFfiState *s = alien_ml_ffi_create("cuda", 0);
    if (!s || !g_ffi_live || !g_ffi_live->is_cuda) {
        printf("[FAIL] create a CUDA runtime: %s\n", s ? "backend is not CUDA" : alien_ml_ffi_last_error());
        return 1;
    }
    char out[256];
    check(!rpc(s, "V1 6 PLAN_CREATE_INLINE INPUTS 0;OUTPUTS 2 0 0;NOPS 1;ALLOC f32 4", out, sizeof(out)) &&
              strstr(out, "duplicate output reg"),
          "the wire refuses OUTPUTS 2 0 0 at PLAN_CREATE", out);
    static const int64_t ns[2] = {4, 1031};
    for (int c = 0; c < 2; ++c) {
        int64_t n = ns[c];
        float *x = (float *)malloc((size_t)n * sizeof(float)), *z = (float *)calloc((size_t)n, sizeof(float));
        uint64_t hx = 0;
        for (int64_t i = 0; i < n; ++i) x[i] = (float)((i * 37) % 23) - 7.5f;
        if (!x || !z || alien_ml_ffi_upload_f32(s, x, n, &hx) != RT_FFI_OK) {
            check(false, "upload the plan input", alien_ml_ffi_last_error());
            break;
        }
        char tag[64], body[160];
        snprintf(tag, sizeof(tag), "dup ALLOC f32 %lld", (long long)n);
        snprintf(body, sizeof(body), "INPUTS 0;OUTPUTS 1 0;NOPS 1;ALLOC f32 %lld", (long long)n);
        dup_case(s, tag, body, NULL, 0, z, n);
        snprintf(tag, sizeof(tag), "dup ALLOC f32 %lld + add (nonzero)", (long long)n);
        snprintf(body, sizeof(body), "INPUTS 1;OUTPUTS 1 1;NOPS 2;ALLOC f32 %lld;EW_BINARY add r:0 p:0", (long long)n);
        dup_case(s, tag, body, &hx, 1, x, n);
        (void)alien_ml_ffi_free(s, hx);
        free(x);
        free(z);
    }
    (void)alien_ml_ffi_destroy(s);
    if (g_fails) {
        printf("DUPOUT_HARNESS_FAILED %d\n", g_fails);
        return 1;
    }
    printf("DUPOUT_HARNESS_OK\n");
    return 0;
}
