/* tests/ml/fixtures/m13_bp_bug10_driver.c -- BP-Bug10 jagged Flash-HSTU FP-trap probes, built and run by
 * tests/ml/m13_bp_bug10_recsys_test.aln once per compiler and ISA tier (AVX-512 native, scalar, ASan+UBSan).
 *
 *   driver [case ...]      (no case runs all of them)
 *
 * Every case runs in a forked child with FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO trapping armed, so a SIGFPE
 * fails only that case. Each prints "[PASS] <case>" or "[FAIL] <case>: ..."; the exit status is 0 iff every case
 * passed, and the last line is M13_BP_BUG10_DRIVER_OK on success.
 *
 *   fwd-nan   HSTU_ATTN_FWD (f32, bf16 and the dense-bias route; causal and full; with and without rel_bias;
 *             serial and pooled schedules) with a quiet NaN in one Q element: no FP exception, the poisoned query
 *             row of that head is all NaN and every other output element is bit for bit the output of the same
 *             call with that element set to 0. Before the fix the AVX-512 SiLU clamped |s| to 87 with MINPS,
 *             which raises FE_INVALID on the NaN score, so an FP-trapping daemon died with SIGFPE while the
 *             scalar build propagated NaN cleanly.
 *   bwd-nan   HSTU_ATTN_BWD on the same inputs: no FP exception, and every dQ row except the poisoned one is
 *             bit for bit the gradient of the clean call (the SiLU-and-gradient kernel had the same MINPS clamp).
 */
#define _GNU_SOURCE
#define main rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <fenv.h>
#include <sys/wait.h>

int feenableexcept(int);

#define BP10_TRAPS (FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO)
#define BP10_H 2

static int bp10_failures;

/* Records one failed expectation of the current case. */
static void bp10_fail(const char *cs, const char *what, int64_t a, int64_t b) {
    if (bp10_failures < 20) printf("[FAIL] %s: %s (%lld, %lld)\n", cs, what, (long long)a, (long long)b);
    bp10_failures++;
}

/* One HSTU configuration: dtype, sequence length, head dim, causal flag and bias kind (0 none, 1 rel, 2 dense). */
typedef struct {
    bool bf16;
    int64_t L, D;
    int causal, bias;
} Bp10Cfg;

/* Allocates a zeroed slot of n elements; aborts the case on failure. */
static RtSlot *bp10_slot(RtState *st, RtDtype dt, int64_t n) {
    uint64_t h = 0;
    char eb[128];
    int s = rt_alloc_slot_ex(st, dt, n, true, &h, eb, sizeof(eb));
    if (s < 0) {
        printf("[FAIL] slot allocation: %s\n", eb);
        _exit(2);
    }
    return &st->slots[s];
}

/* Stores f at element i of a f32 or bf16 slot. */
static void bp10_put(RtSlot *s, int64_t i, float f) {
    if (s->dtype == DT_BF16) ((uint16_t *)s->host_ptr)[i] = rt_f32_to_bf16(f);
    else ((float *)s->host_ptr)[i] = f;
}

/* Reads element i of a f32 or bf16 slot as raw bits widened to f32 (bf16 is exact in f32). */
static uint32_t bp10_bits(const RtSlot *s, int64_t i) {
    float f = s->dtype == DT_BF16 ? rt_bf16_to_f32(((const uint16_t *)s->host_ptr)[i]) : ((const float *)s->host_ptr)[i];
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    return u;
}

static bool bp10_is_nan_bits(uint32_t u) { return (u & 0x7fffffffu) > 0x7f800000u; }

/* Runs HSTU_ATTN_FWD (bwd = false) or HSTU_ATTN_BWD on cfg with Q[pos] = qpos and returns the output slot. */
static RtSlot *bp10_run(RtState *st, const Bp10Cfg *c, bool bwd, int64_t pos, float qpos) {
    int64_t n = c->L * BP10_H * c->D;
    RtDtype dt = c->bf16 ? DT_BF16 : DT_F32;
    RtSlot *q = bp10_slot(st, dt, n), *k = bp10_slot(st, dt, n), *v = bp10_slot(st, dt, n);
    RtSlot *dout = bp10_slot(st, dt, n), *off = bp10_slot(st, DT_I64, 2), *bias = NULL;
    ((int64_t *)off->host_ptr)[1] = c->L;
    for (int64_t i = 0; i < n; ++i) {
        bp10_put(q, i, i == pos ? qpos : 0.0625f * (float)(i % 7) - 0.125f);
        bp10_put(k, i, 0.03125f * (float)(i % 5) + 0.015625f);
        bp10_put(v, i, 0.5f + 0.0625f * (float)(i % 3));
        bp10_put(dout, i, 0.25f - 0.03125f * (float)(i % 4));
    }
    int64_t bias_h = 0;
    if (c->bias) {
        int64_t bn = c->bias == 1 ? 2 * c->L - 1 : c->L * c->L;
        bias = bp10_slot(st, DT_F32, bn);
        for (int64_t i = 0; i < bn; ++i) ((float *)bias->host_ptr)[i] = 0.015625f * (float)(i % 5);
        bias_h = c->bias == 1 ? 1 : -1;
    }
    uint64_t oh = 0;
    char ec[64] = {0}, eb[256] = {0};
    bool ok = bwd ? rt_op_hstu_attn_bwd(st, dout, q, k, v, off, bias, 1, c->L, BP10_H, c->D, c->L, bias_h, 1.0, 1,
                                        c->causal, &oh, ec, eb, sizeof(eb))
                  : rt_op_hstu_attn_fwd(st, q, k, v, off, bias, 1, c->L, BP10_H, c->D, c->L, bias_h, 1.0, 1,
                                        c->causal, &oh, ec, eb, sizeof(eb));
    if (!ok) {
        printf("[FAIL] HSTU op rejected the inputs: %s %s\n", ec, eb);
        _exit(3);
    }
    return rt_lookup_handle(st, oh);
}

/* Compares one configuration's NaN-poisoned call against its clean twin (forward O or backward dQ). */
static void bp10_check_cfg(const char *cs, RtState *st, const Bp10Cfg *c, bool bwd) {
    int64_t row = c->L / 2, head = 1, hd = BP10_H * c->D;
    int64_t pos = row * hd + head * c->D + c->D / 3;
    RtSlot *clean = bp10_run(st, c, bwd, pos, 0.0f);
    RtSlot *bad = bp10_run(st, c, bwd, pos, __builtin_nanf(""));
    int64_t n = c->L * hd; /* the first n elements: O for the forward, dQ for the backward */
    for (int64_t i = 0; i < n; ++i) {
        bool poisoned_row = i / hd == row && (i % hd) / c->D == head;
        uint32_t want = bp10_bits(clean, i), got = bp10_bits(bad, i);
        if (poisoned_row && !bwd && !bp10_is_nan_bits(got)) bp10_fail(cs, "poisoned query row is not NaN (L, i)", c->L, i);
        if (!poisoned_row && want != got) bp10_fail(cs, "unpoisoned element differs (L, i)", c->L, i);
    }
}

/* Sweeps dtype, lengths (SIMD tails and multi-tile), head dims, causal and bias kinds for fwd or bwd. */
static void bp10_sweep(const char *cs, bool bwd) {
    feenableexcept(BP10_TRAPS);
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    if (!st) _exit(2);
    const int64_t Ls[] = {5, 33, 40};
    const int64_t Ds[] = {16, 20, 64};
    for (int bf = 0; bf < 2; ++bf) {
        for (size_t li = 0; li < 3; ++li) {
            for (size_t di = 0; di < 3; ++di) {
                for (int causal = 0; causal < 2; ++causal) {
                    for (int bias = 0; bias < 3; ++bias) {
                        if (bf && bias == 2) continue; /* the dense bias route is f32 only */
                        Bp10Cfg c = {bf != 0, Ls[li], Ds[di], causal, bias};
                        bp10_check_cfg(cs, st, &c, bwd);
                        for (int s = 1; s < RT_MAX_SLOTS; ++s) {
                            if (st->slots[s].in_use) rt_free_slot_idx(st, s);
                        }
                    }
                }
            }
        }
    }
}

static void case_fwd_nan(void) { bp10_sweep("fwd-nan", false); }

static void case_bwd_nan(void) { bp10_sweep("bwd-nan", true); }

/* ---------------------------------------------------------------- driver -------------------------------------- */

typedef struct {
    const char *name;
    void (*run)(void);
} Bp10Case;

static const Bp10Case bp10_cases[] = {
    {"fwd-nan", case_fwd_nan},
    {"bwd-nan", case_bwd_nan},
};

/* Runs one case in a child so an FP trap or a sanitizer abort fails only that case. */
static bool bp10_run_case(const Bp10Case *c) {
    fflush(stdout);
    pid_t pid = fork();
    if (pid < 0) {
        printf("[FAIL] %s: fork failed\n", c->name);
        return false;
    }
    if (pid == 0) {
        c->run();
        fflush(stdout);
        _exit(bp10_failures ? 1 : 0);
    }
    int status = 0;
    if (waitpid(pid, &status, 0) != pid) {
        printf("[FAIL] %s: waitpid failed\n", c->name);
        return false;
    }
    if (WIFSIGNALED(status)) {
        printf("[FAIL] %s: killed by signal %d%s\n", c->name, WTERMSIG(status),
               WTERMSIG(status) == SIGFPE ? " (SIGFPE: an armed FP trap fired)" : "");
        return false;
    }
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        printf("[FAIL] %s: exit status %d\n", c->name, WIFEXITED(status) ? WEXITSTATUS(status) : -1);
        return false;
    }
    printf("[PASS] %s\n", c->name);
    return true;
}

int main(int argc, char **argv) {
    size_t n = sizeof(bp10_cases) / sizeof(bp10_cases[0]);
    int bad = 0;
#if defined(__AVX512F__)
    printf("[INFO] AVX-512F kernels compiled in\n");
#else
    printf("[INFO] no AVX-512F kernels in this build (scalar paths only)\n");
#endif
    for (size_t i = 0; i < n; ++i) {
        bool selected = argc < 2;
        for (int a = 1; a < argc; ++a) selected = selected || strcmp(argv[a], bp10_cases[i].name) == 0;
        if (selected && !bp10_run_case(&bp10_cases[i])) bad++;
    }
    if (bad) {
        printf("%d case(s) failed\n", bad);
        return 1;
    }
    printf("M13_BP_BUG10_DRIVER_OK\n");
    return 0;
}
