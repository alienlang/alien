/* tests/ml/m13_cr15_tbe_i32_harness.c: CR15-W3 in-process (alien_ml_ffi_*) harness for native i32 TBE
 * indices / offsets and default-on cold-bucket cuBLASLt GEMMs. Driven by
 * tests/ml/m13_cr15_tbe_i32_lt_nostall_test.aln, linked against the test's private temporary libalien_ml_rt.so.
 *
 *   --cpu            CPU backend: TBE_FWD / TBE_QUANT_FWD / TBE_BWD_ADAGRAD i32 == i64 bit-identical (eager,
 *                    PLAN_RUN, plan_sync_io) plus the fail-closed cases (valgrind-clean).
 *   --gpu [--quick]  CUDA backend: the same parity over eager verbs, CUDA Graph PLAN_RUN, CG_PATCH replays
 *                    (pointer patching and dtype switches) and plan_sync_io, fail-closed cases, plus cold-bucket
 *                    cuBLASLt numerical parity (odd M, M > 65536 clamp, large-first-M warm).
 *   --bench          CUDA: TBE26 B=2048, T=26, D=64, 100k rows per table, nnz ~1.04M through
 *                    alien_ml_ffi_plan_sync_io, i64 vs i32 indices / offsets (sync and pipelined).
 * Exit status: 0 pass, 1 failure, 2 CUDA unavailable. */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "ext/ml/rt_ffi_api.h"

static int g_fail;

static void chk(int ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "[FAIL] %s (err=%s)\n", msg, alien_ml_ffi_last_error());
        g_fail++;
    }
}

/* Prints an [OK] line only when no check failed since f0 (the failure count at the start of the test). */
static void ok_line(int f0, const char *fmt, ...) {
    if (g_fail != f0) return;
    va_list ap;
    va_start(ap, fmt);
    vprintf(fmt, ap);
    va_end(ap);
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x < y) ? -1 : (x > y) ? 1 : 0;
}

/* Runs one command; returns 1 on an OK reply (resp holds it). */
static int exec_ok(RtFfiState *st, const char *cmd, char *resp, size_t cap) {
    int64_t n = alien_ml_ffi_exec_cmd(st, cmd, strlen(cmd), resp, cap - 1);
    if (n <= 0) {
        resp[0] = '\0';
        return 0;
    }
    resp[n < (int64_t)cap ? n : (int64_t)cap - 1] = '\0';
    return strncmp(resp, "OK ", 3) == 0;
}

/* Runs one command and parses up to two handles from "OK <req> <h0> [<h1>]"; 0 handles on failure. */
static int exec_h2(RtFfiState *st, const char *cmd, uint64_t *h0, uint64_t *h1) {
    char resp[4096];
    *h0 = 0;
    if (h1) *h1 = 0;
    if (!exec_ok(st, cmd, resp, sizeof(resp))) return 0;
    char *p = strchr(resp + 3, ' ');
    if (!p) return 0;
    char *end = NULL;
    *h0 = strtoull(p + 1, &end, 10);
    if (h1 && end && *end == ' ') *h1 = strtoull(end + 1, NULL, 10);
    return *h0 != 0;
}

static uint64_t exec_h(RtFfiState *st, const char *cmd) {
    uint64_t h = 0;
    chk(exec_h2(st, cmd, &h, NULL), cmd);
    return h;
}

static void free_h(RtFfiState *st, uint64_t h) {
    if (h) chk(alien_ml_ffi_free(st, h) == RT_FFI_OK, "free handle");
}

/* Downloads a whole tensor into a fresh malloc buffer (*n bytes). */
static void *dl_all(RtFfiState *st, uint64_t h, uint64_t *n) {
    RtFfiTensorView v;
    *n = 0;
    if (alien_ml_ffi_tensor_view(st, h, &v) != RT_FFI_OK) {
        chk(0, "tensor view");
        return NULL;
    }
    void *buf = malloc(v.nbytes ? v.nbytes : 1);
    if (!buf || alien_ml_ffi_download(st, h, buf, v.nbytes, n) != RT_FFI_OK) {
        chk(0, "download");
        free(buf);
        return NULL;
    }
    return buf;
}

/* Bitwise equality of two tensors. */
static int same_tensor(RtFfiState *st, uint64_t a, uint64_t b) {
    uint64_t na = 0, nb = 0;
    void *pa = dl_all(st, a, &na), *pb = dl_all(st, b, &nb);
    int same = pa && pb && na == nb && memcmp(pa, pb, (size_t)na) == 0;
    free(pa);
    free(pb);
    return same;
}

/* ---- Problem: T tables of R rows, B bags per table, CSR i64 arrays with i32 copies ---- */
typedef struct {
    int64_t B, T, R, D, L;
    int64_t *ro, *off, *idx;
    int32_t *ro32, *off32, *idx32;
    float *w, *psw, *dout;
} Prob;

static uint64_t xs(uint64_t *s) {
    *s ^= *s << 13;
    *s ^= *s >> 7;
    *s ^= *s << 17;
    return *s;
}

/* Bag sizes uniform in [lo, hi]; dirty adds negative / out-of-range indices that every backend skips. */
static void prob_make(Prob *p, int64_t B, int64_t T, int64_t R, int64_t D, int lo, int hi, int dirty,
                      uint64_t seed) {
    memset(p, 0, sizeof(*p));
    p->B = B; p->T = T; p->R = R; p->D = D;
    uint64_t s = seed | 1u;
    int64_t nb = B * T;
    p->off = (int64_t *)malloc((size_t)(nb + 1) * 8);
    p->off[0] = 0;
    for (int64_t i = 0; i < nb; ++i) p->off[i + 1] = p->off[i] + lo + (int64_t)(xs(&s) % (uint64_t)(hi - lo + 1));
    p->L = p->off[nb];
    p->idx = (int64_t *)malloc((size_t)(p->L + 1) * 8);
    for (int64_t i = 0; i < p->L; ++i) {
        uint64_t r = xs(&s);
        p->idx[i] = (int64_t)(r % (uint64_t)R);
        if (dirty && (r >> 40) % 17u == 0) p->idx[i] = ((r >> 50) & 1u) ? -1 - (int64_t)((r >> 20) % 5u) : R + (int64_t)((r >> 20) % 9u);
    }
    p->ro = (int64_t *)malloc((size_t)(T + 1) * 8);
    for (int64_t t = 0; t <= T; ++t) p->ro[t] = t * R;
    p->ro32 = (int32_t *)malloc((size_t)(T + 1) * 4);
    p->off32 = (int32_t *)malloc((size_t)(nb + 1) * 4);
    p->idx32 = (int32_t *)malloc((size_t)(p->L + 1) * 4);
    for (int64_t t = 0; t <= T; ++t) p->ro32[t] = (int32_t)p->ro[t];
    for (int64_t i = 0; i <= nb; ++i) p->off32[i] = (int32_t)p->off[i];
    for (int64_t i = 0; i < p->L; ++i) p->idx32[i] = (int32_t)p->idx[i];
    size_t nw = (size_t)(T * R * D);
    p->w = (float *)malloc(nw * 4);
    for (size_t i = 0; i < nw; ++i) p->w[i] = (float)((int)(xs(&s) % 2001u) - 1000) * 0.001f;
    p->psw = (float *)malloc((size_t)(p->L + 1) * 4);
    for (int64_t i = 0; i < p->L; ++i) p->psw[i] = (float)(xs(&s) % 1000u) * 0.002f;
    p->dout = (float *)malloc((size_t)(nb * D) * 4);
    for (int64_t i = 0; i < nb * D; ++i) p->dout[i] = (float)((int)(xs(&s) % 2001u) - 1000) * 0.0005f;
}

static void prob_free(Prob *p) {
    free(p->ro); free(p->off); free(p->idx); free(p->ro32); free(p->off32); free(p->idx32);
    free(p->w); free(p->psw); free(p->dout);
    memset(p, 0, sizeof(*p));
}

/* Device CSR: [0] ro, [1] idx, [2] off in one index width (or mixed: ro i64, idx / off i32). */
typedef struct { uint64_t ro, idx, off; } Csr;

enum { CSR_I64 = 0, CSR_I32 = 1, CSR_MIXED = 2 };

static uint64_t up(RtFfiState *st, int32_t dt, const void *src, int64_t n) {
    uint64_t h = 0;
    chk(alien_ml_ffi_upload(st, dt, src, n, &h) == RT_FFI_OK, "upload");
    return h;
}

static Csr csr_up(RtFfiState *st, const Prob *p, int kind) {
    Csr c;
    int64_t nb = p->B * p->T;
    c.ro = kind == CSR_I32 ? up(st, RT_FFI_I32, p->ro32, p->T + 1) : up(st, RT_FFI_I64, p->ro, p->T + 1);
    c.idx = kind == CSR_I64 ? up(st, RT_FFI_I64, p->idx, p->L) : up(st, RT_FFI_I32, p->idx32, p->L);
    c.off = kind == CSR_I64 ? up(st, RT_FFI_I64, p->off, nb + 1) : up(st, RT_FFI_I32, p->off32, nb + 1);
    return c;
}

static void csr_free(RtFfiState *st, Csr c) {
    free_h(st, c.ro);
    free_h(st, c.idx);
    free_h(st, c.off);
}

/* ---- Eager verbs ---- */

static void tbe_fwd_cmd(char *cmd, size_t cap, uint64_t w, Csr c, uint64_t psw, const Prob *p, int mode) {
    char ps[32];
    if (psw) snprintf(ps, sizeof(ps), "%llu", (unsigned long long)psw); else strcpy(ps, "none");
    snprintf(cmd, cap, "TBE_FWD %llu %llu %llu %llu %s %lld %lld %lld %d", (unsigned long long)w,
             (unsigned long long)c.ro, (unsigned long long)c.idx, (unsigned long long)c.off, ps, (long long)p->B,
             (long long)p->T, (long long)p->D, mode);
}

static uint64_t tbe_fwd(RtFfiState *st, uint64_t w, Csr c, uint64_t psw, const Prob *p, int mode) {
    char cmd[512];
    tbe_fwd_cmd(cmd, sizeof(cmd), w, c, psw, p, mode);
    return exec_h(st, cmd);
}

/* Like tbe_fwd (sum, no psw) but a rejected request returns 0 without failing the run. */
static uint64_t tbe_fwd_try(RtFfiState *st, uint64_t w, Csr c, const Prob *p) {
    char cmd[512];
    uint64_t h = 0;
    tbe_fwd_cmd(cmd, sizeof(cmd), w, c, 0, p, 0);
    return exec_h2(st, cmd, &h, NULL) ? h : 0;
}

/* TBE_FWD over f32 / bf16 weights, sum / mean, with and without psw: i32 and mixed == i64 bitwise. */
static void test_eager_fwd(RtFfiState *st, const Prob *p, const char *tag) {
    int f0 = g_fail;
    Csr c64 = csr_up(st, p, CSR_I64), c32 = csr_up(st, p, CSR_I32), cmx = csr_up(st, p, CSR_MIXED);
    uint64_t w = up(st, RT_FFI_F32, p->w, p->T * p->R * p->D), psw = up(st, RT_FFI_F32, p->psw, p->L);
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "CAST bf16 %llu", (unsigned long long)w);
    uint64_t wb = exec_h(st, cmd);
    int n = 0;
    for (int wi = 0; wi < 2; ++wi) {
        for (int mode = 0; mode < 2; ++mode) {
            for (int wp = 0; wp < 2; ++wp) {
                uint64_t ww = wi ? wb : w, pp = wp ? psw : 0;
                uint64_t o64 = tbe_fwd(st, ww, c64, pp, p, mode), o32 = tbe_fwd(st, ww, c32, pp, p, mode);
                uint64_t omx = tbe_fwd(st, ww, cmx, pp, p, mode);
                chk(o64 && o32 && same_tensor(st, o64, o32), "TBE_FWD i32 == i64 bitwise");
                chk(o64 && omx && same_tensor(st, o64, omx), "TBE_FWD mixed widths == i64 bitwise");
                free_h(st, o64); free_h(st, o32); free_h(st, omx);
                ++n;
            }
        }
    }
    ok_line(f0, "[OK] %s eager TBE_FWD: %d configs (f32/bf16 x sum/mean x psw) i32 == mixed == i64 bit-identical\n", tag, n);
    free_h(st, wb); free_h(st, w); free_h(st, psw);
    csr_free(st, c64); csr_free(st, c32); csr_free(st, cmx);
}

/* TBE_QUANT_PACK + TBE_QUANT_FWD for INT8 / INT4 / FP8 rows: i32 == i64 bitwise. */
static void test_eager_quant(RtFfiState *st, const Prob *p, const char *tag) {
    int f0 = g_fail;
    Csr c64 = csr_up(st, p, CSR_I64), c32 = csr_up(st, p, CSR_I32);
    uint64_t w = up(st, RT_FFI_F32, p->w, p->T * p->R * p->D);
    const char *fmts[3] = {"8", "4", "fp8"};
    for (int f = 0; f < 3; ++f) {
        char cmd[512];
        uint64_t q = 0, qp = 0;
        snprintf(cmd, sizeof(cmd), "TBE_QUANT_PACK %llu %lld %lld %s", (unsigned long long)w, (long long)(p->T * p->R),
                 (long long)p->D, fmts[f]);
        chk(exec_h2(st, cmd, &q, &qp), cmd);
        for (int mode = 0; mode < 2; ++mode) {
            uint64_t o[2];
            for (int k = 0; k < 2; ++k) {
                Csr c = k ? c32 : c64;
                snprintf(cmd, sizeof(cmd), "TBE_QUANT_FWD %llu %llu %llu %llu %llu none %lld %lld %lld %s %d",
                         (unsigned long long)q, (unsigned long long)qp, (unsigned long long)c.ro,
                         (unsigned long long)c.idx, (unsigned long long)c.off, (long long)p->B, (long long)p->T,
                         (long long)p->D, fmts[f], mode);
                o[k] = exec_h(st, cmd);
            }
            chk(o[0] && o[1] && same_tensor(st, o[0], o[1]), "TBE_QUANT_FWD i32 == i64 bitwise");
            free_h(st, o[0]); free_h(st, o[1]);
        }
        free_h(st, q); free_h(st, qp);
    }
    ok_line(f0, "[OK] %s eager TBE_QUANT_FWD: INT8 / INT4 / FP8 x sum/mean i32 == i64 bit-identical\n", tag);
    free_h(st, w);
    csr_free(st, c64); csr_free(st, c32);
}

/* Out-of-place TBE_BWD_ADAGRAD (sum / mean, with psw): updated weights and row accumulators bitwise equal. */
static void test_eager_bwd(RtFfiState *st, const Prob *p, const char *tag) {
    int f0 = g_fail;
    Csr c64 = csr_up(st, p, CSR_I64), c32 = csr_up(st, p, CSR_I32);
    uint64_t w = up(st, RT_FFI_F32, p->w, p->T * p->R * p->D), psw = up(st, RT_FFI_F32, p->psw, p->L);
    uint64_t dout = up(st, RT_FFI_F32, p->dout, p->B * p->T * p->D);
    float *acc0 = (float *)calloc((size_t)(p->T * p->R), 4);
    uint64_t acc = up(st, RT_FFI_F32, acc0, p->T * p->R);
    free(acc0);
    for (int mode = 0; mode < 2; ++mode) {
        uint64_t ow[2] = {0, 0}, oa[2] = {0, 0};
        for (int k = 0; k < 2; ++k) {
            Csr c = k ? c32 : c64;
            char cmd[512], ps[32];
            if (mode) strcpy(ps, "none"); else snprintf(ps, sizeof(ps), "%llu", (unsigned long long)psw);
            snprintf(cmd, sizeof(cmd), "TBE_BWD_ADAGRAD %llu %llu %llu %llu %llu %llu %s %lld %lld %lld 0.05 1e-8 0.001 %d 0",
                     (unsigned long long)w, (unsigned long long)acc, (unsigned long long)dout, (unsigned long long)c.ro,
                     (unsigned long long)c.idx, (unsigned long long)c.off, ps, (long long)p->B, (long long)p->T,
                     (long long)p->D, mode);
            chk(exec_h2(st, cmd, &ow[k], &oa[k]), cmd);
        }
        chk(ow[0] && ow[1] && same_tensor(st, ow[0], ow[1]), "TBE_BWD_ADAGRAD weights i32 == i64 bitwise");
        chk(oa[0] && oa[1] && same_tensor(st, oa[0], oa[1]), "TBE_BWD_ADAGRAD row_acc i32 == i64 bitwise");
        chk(ow[0] && !same_tensor(st, ow[0], w), "TBE_BWD_ADAGRAD updated the weights");
        free_h(st, ow[0]); free_h(st, ow[1]); free_h(st, oa[0]); free_h(st, oa[1]);
    }
    ok_line(f0, "[OK] %s eager TBE_BWD_ADAGRAD: sum+psw / mean, updated weights and row_acc i32 == i64 bit-identical\n", tag);
    free_h(st, w); free_h(st, psw); free_h(st, dout); free_h(st, acc);
    csr_free(st, c64); csr_free(st, c32);
}

/* ---- Plans ---- */

static int32_t plan_create(RtFfiState *st, const char *cmd) {
    char resp[4096];
    int ok = exec_ok(st, cmd, resp, sizeof(resp));
    chk(ok, cmd);
    return ok ? (int32_t)strtol(resp + 5, NULL, 10) : -1;
}

static void plan_free(RtFfiState *st, int32_t pid) {
    char cmd[64], resp[256];
    snprintf(cmd, sizeof(cmd), "PLAN_FREE %d", (int)pid);
    chk(exec_ok(st, cmd, resp, sizeof(resp)), "PLAN_FREE");
}

/* Runs plan pid on (idx, off) with flags; returns the output handle (0 on failure). */
static uint64_t plan_run2(RtFfiState *st, int32_t pid, uint64_t idx, uint64_t off, uint32_t flags) {
    int64_t in[2] = {(int64_t)idx, (int64_t)off}, out = 0;
    int32_t n = 0;
    if (alien_ml_ffi_plan_run_handles(st, pid, in, 2, &out, 1, &n, flags) != RT_FFI_OK || n != 1) return 0;
    return (uint64_t)out;
}

/* TBE_FWD and TBE_QUANT_FWD plans: PLAN_RUN (CUDA Graph capture with ALIEN_ML_PLAN_CGRAPH=1) and CG_PATCH replays
 * over two i32 input sets and dtype switches (i64 -> i32 -> i64 recaptures), every output == the i64 reference. */
static void test_plan_fwd(RtFfiState *st, const Prob *p, const char *tag) {
    int f0 = g_fail;
    Csr c64 = csr_up(st, p, CSR_I64), c32 = csr_up(st, p, CSR_I32), d32 = csr_up(st, p, CSR_I32);
    uint64_t w = up(st, RT_FFI_F32, p->w, p->T * p->R * p->D), q = 0, qp = 0;
    char cmd[640];
    snprintf(cmd, sizeof(cmd), "TBE_QUANT_PACK %llu %lld %lld 8", (unsigned long long)w, (long long)(p->T * p->R),
             (long long)p->D);
    chk(exec_h2(st, cmd, &q, &qp), cmd);
    for (int which = 0; which < 2; ++which) {
        if (which == 0) {
            snprintf(cmd, sizeof(cmd), "PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;TBE_FWD h:%llu h:%llu p:0 p:1 none %lld %lld %lld 1",
                     (unsigned long long)w, (unsigned long long)c64.ro, (long long)p->B, (long long)p->T, (long long)p->D);
        } else {
            snprintf(cmd, sizeof(cmd), "PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;TBE_QUANT_FWD h:%llu h:%llu h:%llu p:0 p:1 none %lld %lld %lld 8 0",
                     (unsigned long long)q, (unsigned long long)qp, (unsigned long long)c32.ro, (long long)p->B,
                     (long long)p->T, (long long)p->D);
        }
        int32_t pid = plan_create(st, cmd);
        uint64_t ref = plan_run2(st, pid, c64.idx, c64.off, 0);
        chk(ref != 0, "plan reference run");
        /* flags 0: PLAN_RUN (graph capture + replay when enabled); CG_PATCH: patched replays. */
        const uint32_t fl[2] = {0u, RT_FFI_PLAN_CG_PATCH};
        int runs = 0;
        for (int f = 0; f < 2; ++f) {
            for (int it = 0; it < 6; ++it) {
                Csr c = (it % 3 == 2) ? c64 : (it & 1) ? d32 : c32;
                uint64_t o = plan_run2(st, pid, c.idx, c.off, fl[f]);
                chk(o && same_tensor(st, o, ref), which ? "TBE_QUANT_FWD plan i32 == i64" : "TBE_FWD plan i32 == i64");
                free_h(st, o);
                ++runs;
            }
        }
        snprintf(cmd, sizeof(cmd), "PLAN_INFO %d", (int)pid);
        char resp[4096];
        chk(exec_ok(st, cmd, resp, sizeof(resp)), "PLAN_INFO");
        ok_line(f0, "[OK] %s plan %s: %d PLAN_RUN / CG_PATCH runs (two i32 input sets, i64 <-> i32 switches) bit-identical (%s)\n",
               tag, which ? "TBE_QUANT_FWD" : "TBE_FWD", runs, strstr(resp, "cgraph=1") ? "cuda-graph" : "eager");
        free_h(st, ref);
        plan_free(st, pid);
    }
    free_h(st, w); free_h(st, q); free_h(st, qp);
    csr_free(st, c64); csr_free(st, c32); csr_free(st, d32);
}

/* In-place TBE_BWD_ADAGRAD plans on two weight copies, one fed i64 and one i32 CSR for 4 steps: equal state. */
static void test_plan_bwd(RtFfiState *st, const Prob *p, const char *tag) {
    int f0 = g_fail;
    Csr c64 = csr_up(st, p, CSR_I64), c32 = csr_up(st, p, CSR_I32);
    uint64_t w[2], acc[2], dout = up(st, RT_FFI_F32, p->dout, p->B * p->T * p->D);
    float *acc0 = (float *)calloc((size_t)(p->T * p->R), 4);
    int32_t pid[2];
    for (int k = 0; k < 2; ++k) {
        w[k] = up(st, RT_FFI_F32, p->w, p->T * p->R * p->D);
        acc[k] = up(st, RT_FFI_F32, acc0, p->T * p->R);
        char cmd[640];
        snprintf(cmd, sizeof(cmd), "PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;TBE_BWD_ADAGRAD h:%llu h:%llu h:%llu h:%llu p:0 p:1 none %lld %lld %lld 0.05 1e-8 0 0 1",
                 (unsigned long long)w[k], (unsigned long long)acc[k], (unsigned long long)dout,
                 (unsigned long long)(k ? c32.ro : c64.ro), (long long)p->B, (long long)p->T, (long long)p->D);
        pid[k] = plan_create(st, cmd);
    }
    free(acc0);
    for (int step = 0; step < 4; ++step) {
        for (int k = 0; k < 2; ++k) {
            Csr c = k ? c32 : c64;
            uint64_t o = plan_run2(st, pid[k], c.idx, c.off, step & 1 ? RT_FFI_PLAN_CG_PATCH : 0u);
            chk(o != 0, "TBE_BWD_ADAGRAD plan step");
            free_h(st, o);
        }
    }
    chk(same_tensor(st, w[0], w[1]), "TBE_BWD_ADAGRAD plan weights i32 == i64 after 4 steps");
    chk(same_tensor(st, acc[0], acc[1]), "TBE_BWD_ADAGRAD plan row_acc i32 == i64 after 4 steps");
    ok_line(f0, "[OK] %s plan TBE_BWD_ADAGRAD (in place, 4 steps, PLAN_RUN + CG_PATCH): i32 == i64 bit-identical\n", tag);
    for (int k = 0; k < 2; ++k) {
        plan_free(st, pid[k]);
        free_h(st, w[k]);
        free_h(st, acc[k]);
    }
    free_h(st, dout);
    csr_free(st, c64); csr_free(st, c32);
}

/* ---- alien_ml_ffi_plan_sync_io ---- */

/* One TBE_FWD sync_io workload: pinned (or plain) host CSR in one index width, resident input / output handles. */
typedef struct {
    int32_t pid;
    int64_t in_h[2], out_h;
    void *host[2], *out;
    uint64_t nbytes[2], out_bytes;
} SyncIo;

static void *host_alloc(RtFfiState *st, uint64_t n, int pinned) {
    void *p = NULL;
    if (pinned) {
        chk(alien_ml_ffi_pinned_alloc(st, n ? n : 1, &p) == RT_FFI_OK, "pinned alloc");
    } else {
        p = malloc(n ? n : 1);
    }
    return p;
}

static void host_free(RtFfiState *st, void *p, int pinned) {
    if (pinned) chk(alien_ml_ffi_pinned_free(st, p) == RT_FFI_OK, "pinned free");
    else free(p);
}

static void syncio_open(RtFfiState *st, SyncIo *s, const Prob *p, uint64_t w, uint64_t ro, int i32, int pinned) {
    char cmd[512];
    int64_t nb = p->B * p->T;
    snprintf(cmd, sizeof(cmd), "PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;TBE_FWD h:%llu h:%llu p:0 p:1 none %lld %lld %lld 0",
             (unsigned long long)w, (unsigned long long)ro, (long long)p->B, (long long)p->T, (long long)p->D);
    s->pid = plan_create(st, cmd);
    size_t es = i32 ? 4u : 8u;
    s->nbytes[0] = (uint64_t)p->L * es;
    s->nbytes[1] = (uint64_t)(nb + 1) * es;
    s->host[0] = host_alloc(st, s->nbytes[0], pinned);
    s->host[1] = host_alloc(st, s->nbytes[1], pinned);
    memcpy(s->host[0], i32 ? (const void *)p->idx32 : (const void *)p->idx, (size_t)s->nbytes[0]);
    memcpy(s->host[1], i32 ? (const void *)p->off32 : (const void *)p->off, (size_t)s->nbytes[1]);
    int32_t dt = i32 ? RT_FFI_I32 : RT_FFI_I64;
    s->in_h[0] = (int64_t)up(st, dt, s->host[0], p->L);
    s->in_h[1] = (int64_t)up(st, dt, s->host[1], nb + 1);
    s->out_bytes = (uint64_t)nb * (uint64_t)p->D * 4u;
    s->out = host_alloc(st, s->out_bytes, pinned);
    int32_t n = 0;
    chk(alien_ml_ffi_plan_run_handles(st, s->pid, s->in_h, 2, &s->out_h, 1, &n, RT_FFI_PLAN_CG_PATCH) == RT_FFI_OK && n == 1,
        "sync_io warm run");
}

static int32_t syncio_step(RtFfiState *st, SyncIo *s, uint32_t extra) {
    const void *in_ptrs[2] = {s->host[0], s->host[1]};
    void *out_ptrs[1] = {s->out};
    uint64_t caps[1] = {s->out_bytes}, onb[1] = {0};
    int32_t n = 0;
    return alien_ml_ffi_plan_sync_io(st, s->pid, s->in_h, in_ptrs, s->nbytes, 2, &s->out_h, out_ptrs, caps, onb, 1, &n,
                                     RT_FFI_PLAN_CG_PATCH | RT_FFI_PLAN_REUSE_OUTS | extra);
}

static void syncio_close(RtFfiState *st, SyncIo *s, int pinned) {
    plan_free(st, s->pid);
    free_h(st, (uint64_t)s->in_h[0]);
    free_h(st, (uint64_t)s->in_h[1]);
    free_h(st, (uint64_t)s->out_h);
    host_free(st, s->host[0], pinned);
    host_free(st, s->host[1], pinned);
    host_free(st, s->out, pinned);
}

/* plan_sync_io with i32 and i64 host CSR: both outputs equal the eager i64 TBE_FWD bitwise; a wrongly sized
 * (i64-byte) write into an i32 input fails closed before anything runs and the session stays usable. */
static void test_syncio(RtFfiState *st, const Prob *p, int pinned, const char *tag) {
    int f0 = g_fail;
    Csr c64 = csr_up(st, p, CSR_I64);
    uint64_t w = up(st, RT_FFI_F32, p->w, p->T * p->R * p->D);
    uint64_t ref = tbe_fwd(st, w, c64, 0, p, 0), rn = 0;
    void *rb = dl_all(st, ref, &rn);
    SyncIo s[2];
    for (int k = 0; k < 2; ++k) {
        syncio_open(st, &s[k], p, w, c64.ro, k, pinned);
        for (int it = 0; it < 3; ++it) chk(syncio_step(st, &s[k], 0) == RT_FFI_OK, "plan_sync_io step");
        chk(rb && rn == s[k].out_bytes && memcmp(rb, s[k].out, (size_t)rn) == 0,
            k ? "plan_sync_io i32 == eager i64 bitwise" : "plan_sync_io i64 == eager i64 bitwise");
    }
    uint64_t bad[2] = {s[0].nbytes[0], s[0].nbytes[1]};
    const void *in_ptrs[2] = {s[0].host[0], s[0].host[1]};
    void *out_ptrs[1] = {s[1].out};
    uint64_t caps[1] = {s[1].out_bytes}, onb[1] = {0};
    int32_t n = 0;
    chk(alien_ml_ffi_plan_sync_io(st, s[1].pid, s[1].in_h, in_ptrs, bad, 2, &s[1].out_h, out_ptrs, caps, onb, 1, &n,
                                  RT_FFI_PLAN_CG_PATCH | RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_E_INVAL,
        "i64-sized host write into i32 sync_io input fails closed");
    chk(syncio_step(st, &s[1], 0) == RT_FFI_OK && memcmp(rb, s[1].out, (size_t)rn) == 0, "session usable after rejection");
    ok_line(f0, "[OK] %s plan_sync_io (%s host): i32 == i64 == eager bit-identical; mis-sized i32 write rejected\n", tag,
           pinned ? "pinned" : "pageable");
    free(rb);
    syncio_close(st, &s[0], pinned);
    syncio_close(st, &s[1], pinned);
    free_h(st, ref); free_h(st, w);
    csr_free(st, c64);
}

/* ---- Fail-closed cases ---- */

static int rejects(RtFfiState *st, const char *cmd, const char *want) {
    char resp[4096];
    int ok = exec_ok(st, cmd, resp, sizeof(resp));
    return !ok && strstr(resp, want) != NULL;
}

/* Unsupported index dtypes (f32, u8, u32) and malformed offsets fail with explicit errors; out-of-range and
 * negative indices are skipped identically for i32 and i64; the session keeps working. */
static void test_fail_closed(RtFfiState *st, const Prob *p, int cuda, const char *tag) {
    int f0 = g_fail;
    Csr c32 = csr_up(st, p, CSR_I32), c64 = csr_up(st, p, CSR_I64);
    uint64_t w = up(st, RT_FFI_F32, p->w, p->T * p->R * p->D);
    float *fi = (float *)malloc((size_t)p->L * 4);
    uint32_t *ui = (uint32_t *)malloc((size_t)p->L * 4);
    for (int64_t i = 0; i < p->L; ++i) { fi[i] = (float)p->idx32[i]; ui[i] = (uint32_t)p->idx32[i]; }
    uint64_t hf = up(st, RT_FFI_F32, fi, p->L), hu = up(st, RT_FFI_U32, ui, p->L);
    free(fi); free(ui);
    char cmd[512];
    uint64_t bad[2] = {hf, hu};
    for (int k = 0; k < 2; ++k) {
        snprintf(cmd, sizeof(cmd), "TBE_FWD %llu %llu %llu %llu none %lld %lld %lld 0", (unsigned long long)w,
                 (unsigned long long)c32.ro, (unsigned long long)bad[k], (unsigned long long)c32.off, (long long)p->B,
                 (long long)p->T, (long long)p->D);
        chk(rejects(st, cmd, "ERR_INVALID_ARG"), k ? "u32 indices rejected" : "f32 indices rejected");
        snprintf(cmd, sizeof(cmd), "TBE_FWD %llu %llu %llu %llu none %lld %lld %lld 0", (unsigned long long)w,
                 (unsigned long long)c32.ro, (unsigned long long)c32.idx, (unsigned long long)bad[k], (long long)p->B,
                 (long long)p->T, (long long)p->D);
        chk(rejects(st, cmd, "ERR_"), k ? "u32 offsets rejected" : "f32 offsets rejected");
    }
    /* Malformed (decreasing, past-the-end) i32 offsets: the CPU op validates them (ERR_RANGE); the CUDA kernels never
     * read the host copy, so a malformed bag contributes nothing, identically for i32 and i64. */
    int64_t nb = p->B * p->T;
    int64_t *o64 = (int64_t *)malloc((size_t)(nb + 1) * 8);
    int32_t *o32 = (int32_t *)malloc((size_t)(nb + 1) * 4);
    memcpy(o64, p->off, (size_t)(nb + 1) * 8);
    o64[nb / 2] = o64[nb / 2 + 1] + 3;
    o64[nb] = p->L + 7;
    for (int64_t i = 0; i <= nb; ++i) o32[i] = (int32_t)o64[i];
    Csr m32 = c32, m64 = c64;
    m32.off = up(st, RT_FFI_I32, o32, nb + 1);
    m64.off = up(st, RT_FFI_I64, o64, nb + 1);
    free(o64); free(o32);
    uint64_t r32 = tbe_fwd_try(st, w, m32, p), r64 = tbe_fwd_try(st, w, m64, p);
    if (cuda) {
        chk(r32 && r64 && same_tensor(st, r32, r64), "CUDA malformed offsets: i32 == i64 (bad bags contribute nothing)");
    } else {
        chk(!r32 && !r64, "CPU malformed i32 / i64 offsets rejected (ERR_RANGE)");
    }
    free_h(st, r32); free_h(st, r64);
    /* Negative and past-the-table i32 / i64 indices: CPU rejects them (ERR_RANGE); CUDA skips them identically. */
    int64_t *x64 = (int64_t *)malloc((size_t)p->L * 8);
    int32_t *x32 = (int32_t *)malloc((size_t)p->L * 4);
    for (int64_t i = 0; i < p->L; ++i) {
        x64[i] = (i % 5 == 1) ? -1 - (i % 3) : (i % 7 == 2) ? p->R + (i % 4) : p->idx[i];
        x32[i] = (int32_t)x64[i];
    }
    Csr n32 = c32, n64 = c64;
    n32.idx = up(st, RT_FFI_I32, x32, p->L);
    n64.idx = up(st, RT_FFI_I64, x64, p->L);
    free(x64); free(x32);
    r32 = tbe_fwd_try(st, w, n32, p);
    r64 = tbe_fwd_try(st, w, n64, p);
    if (cuda) {
        chk(r32 && r64 && same_tensor(st, r32, r64), "CUDA negative / OOB indices skipped: i32 == i64");
    } else {
        chk(!r32 && !r64, "CPU negative / OOB i32 / i64 indices rejected (ERR_RANGE)");
    }
    free_h(st, r32); free_h(st, r64); free_h(st, n32.idx); free_h(st, n64.idx);
    uint64_t ok = tbe_fwd(st, w, c32, 0, p, 0);
    chk(ok != 0, "session usable after the rejected requests");
    ok_line(f0, "[OK] %s fail-closed: f32 / u32 indices and offsets rejected; malformed offsets and negative / OOB indices %s;"
            " session usable\n", tag, cuda ? "contribute nothing (i32 == i64)" : "rejected with ERR_RANGE");
    free_h(st, ok); free_h(st, m32.off); free_h(st, m64.off); free_h(st, hf); free_h(st, hu); free_h(st, w);
    csr_free(st, c32); csr_free(st, c64);
}

/* ---- Benchmark ---- */

/* Median sync latency and mean pipelined step (RT_FFI_PLAN_ASYNC, one sync per batch) of one sync_io workload. */
static void bench_one(RtFfiState *st, SyncIo *s, int iters, double *sync_us, double *pipe_us) {
    uint64_t *ns = (uint64_t *)malloc((size_t)iters * 8);
    for (int i = 0; i < 10; ++i) chk(syncio_step(st, s, 0) == RT_FFI_OK, "bench warm");
    for (int i = 0; i < iters; ++i) {
        uint64_t t0 = now_ns();
        chk(syncio_step(st, s, 0) == RT_FFI_OK, "bench sync step");
        ns[i] = now_ns() - t0;
    }
    qsort(ns, (size_t)iters, 8, cmp_u64);
    *sync_us = (double)ns[iters / 2] / 1000.0;
    chk(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK, "bench drain");
    uint64_t t0 = now_ns();
    for (int i = 0; i < iters; ++i) chk(syncio_step(st, s, RT_FFI_PLAN_ASYNC) == RT_FFI_OK, "bench pipelined step");
    chk(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK, "bench pipelined sync");
    *pipe_us = (double)(now_ns() - t0) / 1000.0 / (double)iters;
    free(ns);
}

/* TBE26 B=2048: i64 vs i32 plan_sync_io (pinned host, CG_PATCH + REUSE_OUTS), bit-identical outputs. */
static void bench_tbe26(RtFfiState *st, int iters) {
    Prob p;
    prob_make(&p, 2048, 26, 100000, 64, 10, 29, 0, 0x5eed1234u);
    uint64_t w = up(st, RT_FFI_F32, p.w, p.T * p.R * p.D), ro = up(st, RT_FFI_I64, p.ro, p.T + 1);
    SyncIo s[2];
    double sync_us[2] = {0, 0}, pipe_us[2] = {0, 0};
    for (int k = 0; k < 2; ++k) syncio_open(st, &s[k], &p, w, ro, k, 1);
    for (int round = 0; round < 2; ++round)
        for (int k = 0; k < 2; ++k) bench_one(st, &s[k], iters, &sync_us[k], &pipe_us[k]);
    chk(syncio_step(st, &s[0], 0) == RT_FFI_OK && syncio_step(st, &s[1], 0) == RT_FFI_OK, "bench final step");
    chk(memcmp(s[0].out, s[1].out, (size_t)s[0].out_bytes) == 0, "bench TBE26 i32 output == i64 bitwise");
    printf("[BENCH] inproc_syncio TBE26 B=2048 T=26 D=64 rows=100000 nnz=%lld h2d_i64=%.2fMB h2d_i32=%.2fMB out=%.2fMB\n",
           (long long)p.L, (double)(s[0].nbytes[0] + s[0].nbytes[1]) / 1e6, (double)(s[1].nbytes[0] + s[1].nbytes[1]) / 1e6,
           (double)s[0].out_bytes / 1e6);
    printf("[BENCH] inproc_syncio sync_us i64=%.1f i32=%.1f pipelined_us i64=%.1f i32=%.1f bit_identical=1\n",
           sync_us[0], sync_us[1], pipe_us[0], pipe_us[1]);
    for (int k = 0; k < 2; ++k) syncio_close(st, &s[k], 1);
    free_h(st, w); free_h(st, ro);
    prob_free(&p);
}

/* ---- Cold-bucket cuBLASLt correctness & sanitizer gate (CR15-W3) ---- */

static void lt_sym_stats(RtFfiState *st, int64_t out[9], int reset) {
    int64_t z[9] = {0};
    uint64_t h = up(st, RT_FFI_I64, z, 9);
    char cmd[64], resp[256];
    snprintf(cmd, sizeof(cmd), reset ? "LT_SYM_STATS %llu 1" : "LT_SYM_STATS %llu", (unsigned long long)h);
    chk(exec_ok(st, cmd, resp, sizeof(resp)), "LT_SYM_STATS");
    uint64_t nb = 0;
    void *p = dl_all(st, h, &nb);
    chk(p && nb == 9u * 8u, "LT_SYM_STATS download");
    if (p && nb == 9u * 8u) memcpy(out, p, 9u * 8u);
    free(p);
    free_h(st, h);
}

/* Uploads exact dyadic f32 values and casts to dt ("f32", "bf16", "f16"). */
static uint64_t lt_up_dt(RtFfiState *st, const char *dt, const float *src, int64_t n) {
    uint64_t hf = up(st, RT_FFI_F32, src, n);
    if (strcmp(dt, "f32") == 0) return hf;
    char cmd[128];
    snprintf(cmd, sizeof(cmd), "CAST %s %llu", dt, (unsigned long long)hf);
    uint64_t hc = exec_h(st, cmd);
    free_h(st, hf);
    return hc;
}

static float *lt_dl_f32(RtFfiState *st, const char *dt, uint64_t h) {
    uint64_t src = h;
    if (strcmp(dt, "f32") != 0) {
        char cmd[128];
        snprintf(cmd, sizeof(cmd), "CAST f32 %llu", (unsigned long long)h);
        src = exec_h(st, cmd);
    }
    uint64_t nb = 0;
    float *p = (float *)dl_all(st, src, &nb);
    if (src != h) free_h(st, src);
    return p;
}

static double lt_ref_at(const float *a, const float *b, const float *bias, int64_t i, int64_t j, int64_t N,
                        int64_t K, int ep_id) {
    double acc = 0.0;
    for (int64_t k = 0; k < K; ++k) acc += (double)a[i * K + k] * (double)b[k * N + j];
    acc += (double)bias[j];
    if (ep_id == 1) return acc > 0.0 ? acc : 0.0;
    if (ep_id == 2) return acc / (1.0 + exp(-acc));
    return acc;
}

static void lt_run_and_check(RtFfiState *st, const char *dt, const char *ep, int ep_id, uint64_t ha, uint64_t hb,
                             uint64_t hd, uint64_t hbias, const float *a, const float *b, const float *bias,
                             int64_t M, int64_t N, int64_t K, double tol, const char *label) {
    char cmd[256], resp[256];
    snprintf(cmd, sizeof(cmd), "LT_GEMM %s %llu %llu %llu %lld %lld %lld 0 0 %llu 0", ep, (unsigned long long)ha,
             (unsigned long long)hb, (unsigned long long)hd, (long long)M, (long long)N, (long long)K,
             (unsigned long long)hbias);
    chk(exec_ok(st, cmd, resp, sizeof(resp)), label);
    chk(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK, "LT_GEMM sync");
    float *got = lt_dl_f32(st, dt, hd);
    if (!got) return;
    double max_err = 0.0;
    int64_t rstep = M <= 32 ? 1 : (M / 16);
    int64_t cstep = N <= 32 ? 1 : (N / 16);
    int64_t special_rows[7] = {0, 1, M / 2, M > 1 ? M - 2 : 0, M - 1, M > 65536 ? 65535 : 0, M > 65536 ? 65536 : 0};
    for (int sr = 0; sr < 7; ++sr) {
        int64_t i = special_rows[sr];
        if (i < 0 || i >= M) continue;
        for (int64_t j = 0; j < N; j += cstep) {
            double ref = lt_ref_at(a, b, bias, i, j, N, K, ep_id);
            double err = fabs((double)got[i * N + j] - ref) / (1.0 + fabs(ref));
            if (err > max_err) max_err = err;
        }
        int64_t jl = N - 1;
        double ref = lt_ref_at(a, b, bias, i, jl, N, K, ep_id);
        double err = fabs((double)got[i * N + jl] - ref) / (1.0 + fabs(ref));
        if (err > max_err) max_err = err;
    }
    for (int64_t i = 0; i < M; i += rstep) {
        for (int64_t j = 0; j < N; j += cstep) {
            double ref = lt_ref_at(a, b, bias, i, j, N, K, ep_id);
            double err = fabs((double)got[i * N + j] - ref) / (1.0 + fabs(ref));
            if (err > max_err) max_err = err;
        }
    }
    if (max_err > tol) {
        fprintf(stderr, "[FAIL] %s: max_err=%.6g > tol=%.6g (M=%lld N=%lld K=%lld)\n", label, max_err, tol,
                (long long)M, (long long)N, (long long)K);
        g_fail++;
    }
    free(got);
}

/* Fill n exact dyadic floats in [-0.25, 0.25] (exact in f32, bf16, and f16). */
static float *lt_make_dyadic(int64_t n, uint64_t seed, float scale) {
    float *p = (float *)malloc((size_t)n * sizeof(float));
    uint64_t s = seed | 1u;
    for (int64_t i = 0; i < n; ++i) p[i] = (float)((int)(xs(&s) % 33u) - 16) * scale;
    return p;
}

/* Cold-bucket cuBLASLt parity: odd M across f32/bf16/f16, M > 65536 bucket-16 clamp, and large-first-M warming. */
static void test_lt_cold_buckets(RtFfiState *st, int quick) {
    int f0 = g_fail;
    const char *dts[3] = {"f32", "bf16", "f16"};
    const char *eps[3] = {"bias", "relu_bias", "silu_bias"};
    const double tols[3] = {1e-4, 2e-2, 1e-2};
    const int64_t odd_ms[7] = {1, 2, 3, 7, 17, 219, 4097};
    /* 1) Odd M across f32 bias, bf16 relu_bias, f16 silu_bias (K=576 > 512 so f16 silu_bias takes cuBLASLt). */
    {
        int64_t Mmax = 4097, N = 64, K = 576;
        float *a = lt_make_dyadic(Mmax * K, 0x101u, 1.0f / 128.0f);
        float *b = lt_make_dyadic(K * N, 0x202u, 1.0f / 128.0f);
        float *bias = lt_make_dyadic(N, 0x303u, 1.0f / 32.0f);
        float *z = (float *)calloc((size_t)(Mmax * N), sizeof(float));
        for (int f = 0; f < 3; ++f) {
            uint64_t ha = lt_up_dt(st, dts[f], a, Mmax * K), hb = lt_up_dt(st, dts[f], b, K * N);
            uint64_t hbias = lt_up_dt(st, dts[f], bias, N), hd = lt_up_dt(st, dts[f], z, Mmax * N);
            lt_run_and_check(st, dts[f], eps[f], f, ha, hb, hd, hbias, a, b, bias, odd_ms[0], N, K, tols[f],
                             "cold-bucket odd-M first");
            int64_t st0[9] = {0}, st1[9] = {0};
            lt_sym_stats(st, st0, 1);
            for (int mi = 1; mi < 7; ++mi) {
                lt_run_and_check(st, dts[f], eps[f], f, ha, hb, hd, hbias, a, b, bias, odd_ms[mi], N, K, tols[f],
                                 "cold-bucket odd-M");
            }
            lt_sym_stats(st, st1, 0);
            chk(st1[5] == 0 && st1[6] == 6, "odd-M sweep: 0 first-use stalls and 6 bucket hits");
            free_h(st, ha); free_h(st, hb); free_h(st, hbias); free_h(st, hd);
        }
        free(a); free(b); free(bias); free(z);
    }
    /* 2) M > 65536 (65537 and 70001) exercising bucket-16 clamp. */
    {
        int64_t Mmax = 70001, N = 32, K = 32;
        float *a = lt_make_dyadic(Mmax * K, 0x404u, 1.0f / 64.0f);
        float *b = lt_make_dyadic(K * N, 0x505u, 1.0f / 64.0f);
        float *bias = lt_make_dyadic(N, 0x606u, 1.0f / 32.0f);
        float *z = (float *)calloc((size_t)(Mmax * N), sizeof(float));
        uint64_t ha = lt_up_dt(st, "f32", a, Mmax * K), hb = lt_up_dt(st, "f32", b, K * N);
        uint64_t hbias = lt_up_dt(st, "f32", bias, N), hd = lt_up_dt(st, "f32", z, Mmax * N);
        lt_run_and_check(st, "f32", "bias", 0, ha, hb, hd, hbias, a, b, bias, 64, N, K, 1e-4, "bucket16 warm");
        int64_t st0[9] = {0}, st1[9] = {0};
        lt_sym_stats(st, st0, 1);
        lt_run_and_check(st, "f32", "bias", 0, ha, hb, hd, hbias, a, b, bias, 65537, N, K, 1e-4, "bucket16 M=65537");
        lt_run_and_check(st, "f32", "bias", 0, ha, hb, hd, hbias, a, b, bias, 70001, N, K, 1e-4, "bucket16 M=70001");
        lt_sym_stats(st, st1, 0);
        chk(st1[5] == 0 && st1[6] == 2, "M>65536 bucket-16 clamp: 0 stalls and 2 bucket hits");
        free_h(st, ha); free_h(st, hb); free_h(st, hbias); free_h(st, hd);
        free(a); free(b); free(bias); free(z);
    }
    /* 3) Large-first-M warming (M=4096, N=4096, K=4096 > 8G FMA -> M_warm=512), followed by unseen M=100. */
    if (!quick) {
        int64_t Mmax = 4096, N = 4096, K = 4096;
        float *a = lt_make_dyadic(Mmax * K, 0x707u, 1.0f / 512.0f);
        float *b = lt_make_dyadic(K * N, 0x808u, 1.0f / 512.0f);
        float *bias = lt_make_dyadic(N, 0x909u, 1.0f / 32.0f);
        float *z = (float *)calloc((size_t)(Mmax * N), sizeof(float));
        uint64_t ha = lt_up_dt(st, "f16", a, Mmax * K), hb = lt_up_dt(st, "f16", b, K * N);
        uint64_t hbias = lt_up_dt(st, "f16", bias, N), hd = lt_up_dt(st, "f16", z, Mmax * N);
        lt_run_and_check(st, "f16", "silu_bias", 2, ha, hb, hd, hbias, a, b, bias, 4096, N, K, 2e-2,
                         "large-first-M 4096x4096x4096");
        int64_t st0[9] = {0}, st1[9] = {0};
        lt_sym_stats(st, st0, 1);
        lt_run_and_check(st, "f16", "silu_bias", 2, ha, hb, hd, hbias, a, b, bias, 100, N, K, 2e-2,
                         "large-first-M unseen M=100");
        lt_sym_stats(st, st1, 0);
        chk(st1[5] == 0 && st1[6] == 1, "large-first-M unseen M=100: 0 stalls and 1 bucket hit");
        free_h(st, ha); free_h(st, hb); free_h(st, hbias); free_h(st, hd);
        free(a); free(b); free(bias); free(z);
    }
    ok_line(f0, "[OK] cuda cold-bucket cuBLASLt: odd-M (f32/bf16/f16), M>65536 clamp%s FP64-verified\n",
            quick ? "" : ", large-first-M (4096^3 -> M=100)");
}

/* ---- Drivers ---- */

static void check_no_leaks(RtFfiState *st, const char *tag) {
    int f0 = g_fail;
    int64_t act = -1, bytes = -1, peak = -1;
    chk(alien_ml_ffi_stats(st, &act, &bytes, &peak) == RT_FFI_OK && act == 0, "zero live handles");
    ok_line(f0, "[OK] %s zero live handles after the suite\n", tag);
}

static void run_suite(RtFfiState *st, int cuda, int quick) {
    const char *tag = cuda ? "cuda" : "cpu";
    Prob small;
    prob_make(&small, 37, 3, 211, 64, 0, 9, cuda, 0x1234567u);
    test_eager_fwd(st, &small, tag);
    test_eager_quant(st, &small, tag);
    test_eager_bwd(st, &small, tag);
    test_plan_fwd(st, &small, tag);
    test_plan_bwd(st, &small, tag);
    test_syncio(st, &small, cuda, tag);
    test_fail_closed(st, &small, cuda, tag);
    prob_free(&small);
    if (cuda) test_lt_cold_buckets(st, quick);
    if (cuda && !quick) {
        Prob mid;
        prob_make(&mid, 512, 8, 20000, 64, 1, 40, 1, 0xabcdef1u);
        test_eager_fwd(st, &mid, "cuda-mid");
        test_eager_quant(st, &mid, "cuda-mid");
        test_eager_bwd(st, &mid, "cuda-mid");
        test_plan_fwd(st, &mid, "cuda-mid");
        test_plan_bwd(st, &mid, "cuda-mid");
        test_syncio(st, &mid, 1, "cuda-mid");
        prob_free(&mid);
    }
    check_no_leaks(st, tag);
}

int main(int argc, char **argv) {
    int cpu = argc > 1 && strcmp(argv[1], "--cpu") == 0, bench = argc > 1 && strcmp(argv[1], "--bench") == 0;
    int quick = argc > 2 && strcmp(argv[2], "--quick") == 0;
    setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
    RtFfiState *st = cpu ? alien_ml_ffi_create("cpu", 0) : alien_ml_ffi_gpu_create("cuda", 0, 0);
    if (!st) {
        if (cpu) { fprintf(stderr, "[FAIL] cpu runtime create: %s\n", alien_ml_ffi_last_error()); return 1; }
        printf("[SKIP] m13_cr15_tbe_i32 harness: CUDA unavailable\n");
        return 2;
    }
    if (!cpu && alien_ml_ffi_gpu_is_cuda(st) != 1) {
        alien_ml_ffi_destroy(st);
        printf("[SKIP] m13_cr15_tbe_i32 harness: CUDA unavailable\n");
        return 2;
    }
    if (bench) {
        const char *it = getenv("ALIEN_BENCH_ITERS");
        int iters = it && atoi(it) > 0 ? atoi(it) : 40;
        bench_tbe26(st, iters);
    } else {
        run_suite(st, !cpu, quick);
    }
    chk(alien_ml_ffi_destroy(st) == RT_FFI_OK, "destroy");
    if (g_fail) fprintf(stderr, "[FAIL] %d check(s) failed\n", g_fail);
    return g_fail ? 1 : 0;
}
