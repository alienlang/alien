/* Audit-1 hostile-input regression harness for the Wave 7 CUDA verb families, driven through the in-process
 * runtime (libalien_ml_rt.so, alien_ml_ffi_rpc). Sections skip cleanly when their verbs are absent.
 *
 *   cc -std=c11 -O1 -g tests/ml/m11_w7_hostile_audit1_harness.c -L<libdir> -Wl,-rpath,<libdir> -lalien_ml_rt \
 *      -pthread -ldl -lm -o w7_hostile
 *   ./w7_hostile [moe] [hstup] [rq] [ext]  (default: all sections; needs a CUDA device)
 *   W7_BACKEND=cpu ./w7_hostile ext        (mmap-backed handles exist only on the CPU backend)
 *
 * moe   : Qwen3 W4A16 grouped MoE, chunk-scheduled ("wide") kernels vs the 64-row kernels, bit-identical across
 *         T = 3, 33, 63, 64, 65, 4096 under uniform, 100%-to-one-expert and mostly-empty-expert routing
 * hstup : shared-prefix HSTU glue: overlapping in-slot COPY_RANGE refused, NaN/Inf/-0/subnormal top-K ordering,
 *         hostile candidate ids / positions clamped, S = 16K prefix attention with NaN injection stays row-local
 * rq    : RecSys quant overarch: int32-overflowing TBE feature offsets and 2^63-wrapping shape products refused,
 *         NaN/Inf rows fail closed per row (x_scale NaN) without leaking into finite rows
 * ext   : EXT_MULTI applies the single-line mmap-backed-handle refusal to every batched op
 * Prints W7_HOSTILE_AUDIT1_PASSED on success. */
#define _GNU_SOURCE
#include <inttypes.h>
#include <stdarg.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "../../ext/ml/rt_ffi_api.h"

static int g_fails = 0, g_skips = 0;
static RtFfiState *g_rt = NULL;
static uint64_t g_req = 1;
static char g_resp[1 << 16];

static void chk(bool ok, const char *what) {
    printf("%s %s\n", ok ? "[PASS]" : "[FAIL]", what);
    if (!ok) g_fails++;
}

/* Sends "V1 <id> <body>"; returns 1 for OK, 0 for ERR, -1 for an unknown verb. Reply text in g_resp. */
static int rpc(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static int rpc(const char *fmt, ...) {
    char line[4096];
    int n = snprintf(line, sizeof(line), "V1 %" PRIu64 " ", g_req++);
    va_list ap;
    va_start(ap, fmt);
    n += vsnprintf(line + n, sizeof(line) - (size_t)n, fmt, ap);
    va_end(ap);
    uint64_t out_len = 0;
    g_resp[0] = '\0';
    int32_t rc = alien_ml_ffi_rpc(g_rt, line, (uint64_t)n, g_resp, sizeof(g_resp) - 1, &out_len);
    if (rc < 0) return 0;
    g_resp[out_len < sizeof(g_resp) ? out_len : sizeof(g_resp) - 1] = '\0';
    if (strncmp(g_resp, "OK ", 3) == 0) return 1;
    if (strstr(g_resp, "unknown") || strstr(g_resp, "ERR_PARSE unknown") || strstr(g_resp, "not an extension")) return -1;
    return 0;
}

static uint64_t up(int32_t dt, const void *src, int64_t n) {
    uint64_t h = 0;
    if (alien_ml_ffi_upload(g_rt, dt, src, n, &h) != RT_FFI_OK) {
        printf("[FAIL] upload: %s\n", alien_ml_ffi_last_error());
        g_fails++;
        return 0;
    }
    return h;
}

static bool down(uint64_t h, void *dst, uint64_t cap) {
    uint64_t nb = 0;
    return alien_ml_ffi_download(g_rt, h, dst, cap, &nb) == RT_FFI_OK;
}

static uint32_t g_seed = 12345u;
static uint32_t rnd(void) {
    g_seed ^= g_seed << 13;
    g_seed ^= g_seed >> 17;
    g_seed ^= g_seed << 5;
    return g_seed;
}
static uint16_t f2bf(float f) {
    uint32_t u;
    memcpy(&u, &f, 4);
    return (uint16_t)((u + 0x7fffu + ((u >> 16) & 1u)) >> 16);
}
static float bf2f(uint16_t b) {
    uint32_t u = (uint32_t)b << 16;
    float f;
    memcpy(&f, &u, 4);
    return f;
}

/* ---------------------------------------------------------------- MoE wide vs 64-row bit identity */
static uint64_t w4_words(uint32_t n, uint32_t k) { return (uint64_t)((n + 15u) / 16u) * 16u * (k / 8u); }

static int moe_case(int T, int route, uint64_t *wh) {
    const int E = 8, K = 2, I = 128, D = 256;
    int64_t tk = (int64_t)T * K;
    uint16_t *x = malloc((size_t)T * D * 2);
    int32_t *ids = malloc((size_t)tk * 4);
    float *wts = malloc((size_t)tk * 4);
    for (int i = 0; i < T * D; ++i) x[i] = f2bf(((float)(rnd() % 2001) - 1000.0f) / 1000.0f);
    for (int64_t p = 0; p < tk; ++p) {
        int k = (int)(p % K);
        if (route == 0) ids[p] = (int32_t)((rnd() % (uint32_t)(E / K)) * K + (uint32_t)k); /* uniform, distinct */
        else if (route == 1) ids[p] = k == 0 ? 3 : 3;                                  /* 100% to expert 3 */
        else ids[p] = (p % 97 == 0) ? (int32_t)(E - 1) : (int32_t)k;                   /* 6 empty experts */
        wts[p] = 0.5f;
    }
    uint64_t hx = up(RT_FFI_BF16, x, (int64_t)T * D), hid = up(RT_FFI_I32, ids, tk), hw = up(RT_FFI_F32, wts, tk);
    uint32_t *zu = calloc((size_t)tk + E + 1, 4);
    uint64_t hoff = up(RT_FFI_U32, zu, E + 1), hpair = up(RT_FFI_U32, zu, tk);
    uint16_t *zb = calloc((size_t)tk * I, 2);
    uint64_t hin = up(RT_FFI_BF16, zb, tk * I);
    float *zf = calloc((size_t)tk * D, 4);
    uint64_t hdt = up(RT_FFI_F32, zf, tk * D);
    uint16_t *res[2];
    int ok = 1;
    for (int mode = 0; mode < 2; ++mode) {
        uint16_t *zo = calloc((size_t)T * D, 2);
        uint64_t hout = up(RT_FFI_BF16, zo, (int64_t)T * D);
        free(zo);
        if (rpc("Q3_MOE_WIDE %s", mode ? "on" : "off") != 1) { ok = 0; break; }
        int a = rpc("Q3_MOE_W4_GATE_UP_SILU %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
                    " %" PRIu64 " %d %d %d %d %d",
                    hx, wh[0], wh[1], hid, hoff, hpair, hin, T, I, D, E, K);
        int b = a == 1 ? rpc("Q3_MOE_W4_DOWN_ACC %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
                             " %" PRIu64 " %" PRIu64 " %" PRIu64 " %d %d %d %d %d",
                             hin, wh[2], wh[3], hid, hw, hoff, hpair, hdt, hout, T, D, I, E, K)
                       : 0;
        if (a != 1 || b != 1) { printf("  moe T=%d route=%d mode=%d: %s\n", T, route, mode, g_resp); ok = 0; }
        res[mode] = malloc((size_t)T * D * 2);
        if (!down(hout, res[mode], (uint64_t)T * D * 2)) ok = 0;
        (void)alien_ml_ffi_free(g_rt, hout);
    }
    if (ok) {
        size_t bad = 0, nonfinite = 0;
        for (int i = 0; i < T * D; ++i) {
            if (res[0][i] != res[1][i]) bad++;
            if (!isfinite(bf2f(res[1][i]))) nonfinite++;
        }
        if (bad || nonfinite) printf("  moe T=%d route=%d: %zu mismatches, %zu non-finite\n", T, route, bad, nonfinite);
        ok = bad == 0 && nonfinite == 0;
        free(res[0]);
        free(res[1]);
    }
    uint64_t hs[] = {hx, hid, hw, hoff, hpair, hin, hdt};
    for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i) (void)alien_ml_ffi_free(g_rt, hs[i]);
    free(x); free(ids); free(wts); free(zu); free(zb); free(zf);
    return ok;
}

static void section_moe(void) {
    if (rpc("Q3_PREPARE") != 1 || rpc("Q3_MOE_WIDE auto") != 1) {
        printf("[SKIP] moe: Q3_MOE_WIDE not available (%s)\n", g_resp);
        g_skips++;
        return;
    }
    const uint32_t E = 8, I = 128, D = 256;
    uint64_t ngu = E * w4_words(2u * I, D), ndn = E * w4_words(D, I);
    uint64_t sgu = (uint64_t)E * 2u * I * (D / 128u), sdn = (uint64_t)E * D * (I / 128u);
    uint32_t *pg = malloc(ngu * 4), *pd = malloc(ndn * 4);
    float *s1 = malloc(sgu * 4), *s2 = malloc(sdn * 4);
    for (uint64_t i = 0; i < ngu; ++i) pg[i] = rnd();
    for (uint64_t i = 0; i < ndn; ++i) pd[i] = rnd();
    for (uint64_t i = 0; i < sgu; ++i) s1[i] = 0.01f + (float)(rnd() % 100) * 1e-4f;
    for (uint64_t i = 0; i < sdn; ++i) s2[i] = 0.01f + (float)(rnd() % 100) * 1e-4f;
    uint64_t wh[4] = {up(RT_FFI_U32, pg, (int64_t)ngu), up(RT_FFI_F32, s1, (int64_t)sgu), up(RT_FFI_U32, pd, (int64_t)ndn),
                      up(RT_FFI_F32, s2, (int64_t)sdn)};
    /* W7_QUICK=1 (compute-sanitizer racecheck runs) keeps one T on each side of the 64-row chunk boundary. */
    const char *quick = getenv("W7_QUICK");
    const bool q1 = quick && strcmp(quick, "1") == 0;
    const int Ts_all[] = {3, 33, 63, 64, 65, 4096}, Ts_quick[] = {33, 65};
    const int *Ts = q1 ? Ts_quick : Ts_all;
    const size_t nT = q1 ? 2u : 6u;
    const char *rn[] = {"uniform", "100%-one-expert", "mostly-empty-experts"};
    for (size_t t = 0; t < nT; ++t) {
        for (int r = 0; r < 3; ++r) {
            char what[160];
            snprintf(what, sizeof(what), "moe: wide == 64-row bit-identical, finite (T=%d, %s)", Ts[t], rn[r]);
            chk(moe_case(Ts[t], r, wh), what);
        }
    }
    chk(rpc("Q3_MOE_WIDE sideways") == 0, "moe: Q3_MOE_WIDE rejects an unknown mode");
    (void)rpc("Q3_MOE_WIDE auto");
    for (int i = 0; i < 4; ++i) (void)alien_ml_ffi_free(g_rt, wh[i]);
    free(pg); free(pd); free(s1); free(s2);
}

/* ---------------------------------------------------------------- shared-prefix HSTU glue */
static void section_hstup(void) {
    if (rpc("HSTUP_PREPARE") != 1) {
        printf("[SKIP] hstup: HSTUP verbs not available (%s)\n", g_resp);
        g_skips++;
        return;
    }
    float v[64];
    for (int i = 0; i < 64; ++i) v[i] = (float)i;
    uint64_t h = up(RT_FFI_F32, v, 64);
    chk(rpc("HSTUP_COPY_RANGE %" PRIu64 " 0 %" PRIu64 " 8 32", h, h) == 0, "hstup: overlapping in-slot COPY_RANGE refused");
    chk(rpc("HSTUP_COPY_RANGE %" PRIu64 " 0 %" PRIu64 " 32 32", h, h) == 1, "hstup: disjoint in-slot COPY_RANGE allowed");
    chk(rpc("HSTUP_COPY_RANGE %" PRIu64 " 18446744073709551615 %" PRIu64 " 0 1", h, h) == 0, "hstup: COPY_RANGE offset wrap refused");
    float back[64];
    bool okc = down(h, back, sizeof(back));
    for (int i = 0; i < 32 && okc; ++i) okc = back[32 + i] == (float)i && back[i] == (float)i;
    chk(okc, "hstup: disjoint COPY_RANGE result exact");
    /* Top-K over hostile scores: NaN ranks last, +Inf first, -0 == +0 tie broken by index, subnormals ordered. */
    enum { N = 3000 };
    float *sc = malloc(N * 4);
    for (int i = 0; i < N; ++i) sc[i] = (float)(i % 1000) * 0.001f;
    sc[5] = NAN; sc[6] = INFINITY; sc[7] = -INFINITY; sc[8] = -0.0f; sc[9] = 1e-40f; sc[2999] = INFINITY;
    for (int i = 100; i < 200; ++i) sc[i] = NAN;
    uint64_t hsc = up(RT_FFI_F32, sc, N);
    float zv[512] = {0};
    int32_t zi[512] = {0};
    uint64_t hov = up(RT_FFI_F32, zv, 512), hoi = up(RT_FFI_I32, zi, 512);
    int r = rpc("HSTUP_TOPK_1D_F32 %" PRIu64 " %" PRIu64 " %" PRIu64 " %d 512", hsc, hov, hoi, N);
    float ov[512];
    int32_t oi[512];
    bool okt = r == 1 && down(hov, ov, sizeof(ov)) && down(hoi, oi, sizeof(oi));
    if (okt) {
        okt = ov[0] == INFINITY && oi[0] == 6 && ov[1] == INFINITY && oi[1] == 2999;
        for (int i = 0; i < 512 && okt; ++i) okt = !isnan(ov[i]) && oi[i] >= 0 && oi[i] < N && (i == 0 || ov[i] <= ov[i - 1]);
    }
    chk(okt, "hstup: TOPK_1D NaN/Inf/-0/subnormal ordering, NaN never selected");
    chk(rpc("HSTUP_TOPK_1D_F32 %" PRIu64 " %" PRIu64 " %" PRIu64 " %d 513", hsc, hov, hoi, N) == 0, "hstup: TOPK K=513 refused");
    chk(rpc("HSTUP_TOPK_1D_F32 %" PRIu64 " %" PRIu64 " %" PRIu64 " %d 512", hsc, hov, hoi, N + 1) == 0, "hstup: TOPK N beyond slot refused");
    /* Hostile candidate ids and positions are clamped in-bounds. */
    int32_t cid[8] = {-5, 0, 7, 2147483647, 3, -2147483647 - 1, 1, 9};
    int32_t pos[4] = {0, 3, -1, 1000000};
    float emb[10 * 16];
    for (int i = 0; i < 160; ++i) emb[i] = (float)i;
    uint64_t hcid = up(RT_FFI_I32, cid, 8), hpos = up(RT_FFI_I32, pos, 4), hemb = up(RT_FFI_F32, emb, 160);
    uint64_t hoid = up(RT_FFI_I32, zi, 4), hoe = up(RT_FFI_F32, zv, 64);
    r = rpc("HSTUP_GATHER_CAND_EMB %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 4 16 10 f32 f32", hcid, hpos,
            hemb, hoid, hoe);
    int32_t gid[4];
    float ge[64];
    bool okg = r == 1 && down(hoid, gid, sizeof(gid)) && down(hoe, ge, sizeof(ge));
    for (int c = 0; c < 4 && okg; ++c) okg = gid[c] >= 0 && gid[c] < 10 && ge[c * 16] == (float)(gid[c] * 16);
    chk(okg, "hstup: GATHER_CAND_EMB hostile ids/positions clamped to the catalog");
    /* S = 16K bf16 prefix attention, H=2, dh=64: NaN injected into one query row stays in that row. */
    const char *quick = getenv("W7_QUICK");
    const int S = (quick && strcmp(quick, "1") == 0) ? 1024 : 16384, H = 2, DH = 64;
    size_t qn = (size_t)H * S * DH;
    uint16_t *q = malloc(qn * 2);
    for (size_t i = 0; i < qn; ++i) q[i] = f2bf(((float)(rnd() % 200) - 100.0f) * 0.001f);
    uint16_t *qq = malloc(qn * 2);
    memcpy(qq, q, qn * 2);
    qq[(size_t)(S - 1) * DH] = f2bf(NAN); /* head 0, last row */
    int32_t *th = malloc((size_t)S * 4);
    for (int i = 0; i < S; ++i) th[i] = (i % 3 == 0) ? (int32_t)(-2147483647 - 1) : (i % 3 == 1 ? 2147483647 : i);
    float bp[2 * 64], bt[2 * 16];
    for (int i = 0; i < 128; ++i) bp[i] = 0.01f;
    for (int i = 0; i < 32; ++i) bt[i] = 0.02f;
    uint64_t hq = up(RT_FFI_BF16, qq, (int64_t)qn), hk = up(RT_FFI_BF16, q, (int64_t)qn), hv = up(RT_FFI_BF16, q, (int64_t)qn);
    uint64_t hth = up(RT_FFI_I32, th, S), hbp = up(RT_FFI_F32, bp, 128), hbt = up(RT_FFI_F32, bt, 32);
    memset(qq, 0, qn * 2);
    uint64_t ho = up(RT_FFI_BF16, qq, (int64_t)qn);
    r = rpc("HSTUP_PREFIX_ATTN %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
            " %d %d %d 64 16 0.0001 bf16",
            hq, hk, hv, hth, hbp, hbt, ho, S, H, DH);
    bool oka = r == 1 && down(ho, qq, qn * 2);
    size_t nan_rows = 0, nan_other = 0;
    for (int hh = 0; hh < H && oka; ++hh) {
        for (int s = 0; s < S; ++s) {
            bool rn = false;
            for (int d = 0; d < DH; ++d) rn |= !isfinite(bf2f(qq[((size_t)hh * S + s) * DH + d]));
            if (rn && hh == 0 && s == S - 1) nan_rows++;
            else if (rn) nan_other++;
        }
    }
    if (oka) printf("  prefix attn: injected row non-finite=%zu, other non-finite rows=%zu\n", nan_rows, nan_other);
    chk(oka && nan_other == 0, "hstup: S=16K prefix attention, NaN query row stays row-local, INT32 t_hist extremes safe");
    chk(rpc("HSTUP_PREFIX_ATTN %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
            " %d %d %d 64 16 0.0001 bf16",
            hq, hk, hv, hth, hbp, hbt, ho, S + 1, H, DH) == 0,
        "hstup: PREFIX_ATTN S beyond slot refused");
    uint64_t all[] = {h, hsc, hov, hoi, hcid, hpos, hemb, hoid, hoe, hq, hk, hv, hth, hbp, hbt, ho};
    for (size_t i = 0; i < sizeof(all) / sizeof(all[0]); ++i) (void)alien_ml_ffi_free(g_rt, all[i]);
    free(sc); free(q); free(qq); free(th);
}

/* ---------------------------------------------------------------- RecSys quant overarch */
static void section_rq(void) {
    if (rpc("RQ_PREPARE") != 1) {
        printf("[SKIP] rq: RQ verbs not available (%s)\n", g_resp);
        g_skips++;
        return;
    }
    uint16_t b16[64] = {0};
    uint8_t u8[64] = {0};
    float f32[64] = {0};
    int64_t i64[64] = {0};
    uint64_t hq = up(RT_FFI_U8, u8, 64), hs = up(RT_FFI_F32, f32, 64), hro = up(RT_FFI_I64, i64, 64);
    uint64_t hidx = up(RT_FFI_I64, i64, 64), hoff = up(RT_FFI_I64, i64, 64), hout = up(RT_FFI_BF16, b16, 64);
    chk(rpc("RQ_TBE_FP8_FWD_BF16 %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 1 4 4 8 2147483646 0",
            hq, hs, hro, hidx, hoff, hout) == 0,
        "rq: TBE out_f_off + T int32 overflow refused");
    chk(rpc("RQ_TBE_FP8_FWD_BF16 %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 1 2147483647 4 2147483647 0 0",
            hq, hs, hro, hidx, hoff, hout) == 0,
        "rq: TBE T = INT32_MAX (T + 1 overflow) refused");
    uint64_t b1 = up(RT_FFI_BF16, b16, 64), b2 = up(RT_FFI_BF16, b16, 64), b3 = up(RT_FFI_BF16, b16, 64),
             b4 = up(RT_FFI_BF16, b16, 64);
    /* B*S*H*Dh = 65535 * 131071 * 131071 * 9000 lies in [2^63, 2^64): a signed fits() check passes tiny slots.
     * W7_SKIP_WRAP=1 skips these two probes (an unfixed runtime would launch a near-endless out-of-bounds grid). */
    const char *skip_wrap = getenv("W7_SKIP_WRAP");
    if (skip_wrap && strcmp(skip_wrap, "1") == 0) {
        printf("[SKIP] rq: 2^63-wrapping shape probes (W7_SKIP_WRAP=1)\n");
    } else {
    chk(rpc("RQ_HSTU_ATTN_BF16 %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 65535 131071 131071 9000", b1, b2, b3, b4) == 0,
        "rq: HSTU_ATTN 2^63-wrapping shape product refused (no OOB launch)");
    chk(rpc("RQ_WUKONG_FM_BF16 %" PRIu64 " %" PRIu64 " %" PRIu64 " 40000 16777216 16777216 16777217", b1, b2, b3) == 0,
        "rq: WUKONG_FM 2^63-wrapping shape product refused");
    }
    /* Per-row fail-closed quantization: rows with NaN / +Inf / -Inf get x_scale NaN, finite rows stay exact. */
    enum { M = 8, K = 64 };
    uint16_t x[M * K];
    for (int i = 0; i < M * K; ++i) x[i] = f2bf((float)((i % 17) - 8) * 0.125f);
    x[1 * K + 3] = f2bf(NAN);
    x[2 * K + 0] = f2bf(INFINITY);
    x[3 * K + 63] = f2bf(-INFINITY);
    x[4 * K + 5] = 0x0001; /* bf16 subnormal */
    uint64_t hx = up(RT_FFI_BF16, x, M * K);
    uint8_t zq[M * K] = {0};
    float zs[M] = {0};
    uint64_t hxq = up(RT_FFI_U8, zq, M * K), hxs = up(RT_FFI_F32, zs, M);
    int r = rpc("RQ_BIAS_ACT_QUANT_S8 %" PRIu64 " 0 0 0 0 %" PRIu64 " %" PRIu64 " %d %d 0", hx, hxq, hxs, M, K);
    float sc[M];
    bool okq = r == 1 && down(hxs, sc, sizeof(sc));
    if (okq) {
        okq = isnan(sc[1]) && isnan(sc[2]) && isnan(sc[3]);
        for (int m = 0; m < M && okq; ++m) if (m < 1 || m > 3) okq = isfinite(sc[m]) && sc[m] > 0.0f;
    }
    if (r != 1) printf("  rq quant: %s\n", g_resp);
    chk(okq, "rq: BIAS_ACT_QUANT_S8 NaN/Inf rows fail closed per row, finite/subnormal rows unaffected");
    uint64_t all[] = {hq, hs, hro, hidx, hoff, hout, b1, b2, b3, b4, hx, hxq, hxs};
    for (size_t i = 0; i < sizeof(all) / sizeof(all[0]); ++i) (void)alien_ml_ffi_free(g_rt, all[i]);
}

/* ---------------------------------------------------------------- EXT_MULTI mmap-handle refusal */
static void section_ext(void) {
    char path[] = "/tmp/w7_audit1_mmap_XXXXXX";
    int fd = mkstemp(path);
    if (fd < 0) { printf("[SKIP] ext: mkstemp failed\n"); g_skips++; return; }
    float z[64] = {0};
    bool wrote = write(fd, z, sizeof(z)) == (ssize_t)sizeof(z);
    close(fd);
    int r = wrote ? rpc("TBE_MMAP_OPEN %s f32 64", path) : 0;
    if (r != 1) {
        printf("[SKIP] ext: TBE_MMAP_OPEN not available (%s)\n", g_resp);
        g_skips++;
        unlink(path);
        return;
    }
    const char *sp = strchr(g_resp + 3, ' ');
    uint64_t hm = sp ? strtoull(sp + 1, NULL, 10) : 0;
    /* A batched op naming the read-only mapping must get the same refusal as the single-line path. */
    r = rpc("EXT_MULTI ANN_TRAIN 1 %" PRIu64 " 4", hm);
    if (r == -1 && strstr(g_resp, "EXT_MULTI") == NULL) {
        printf("[SKIP] ext: EXT_MULTI not available (%s)\n", g_resp);
        g_skips++;
    } else {
        chk(r == 0 && strstr(g_resp, "mmap-backed") != NULL, "ext: EXT_MULTI refuses an mmap-backed handle like the single-line path");
        if (!strstr(g_resp, "mmap-backed")) printf("  ext: %s\n", g_resp);
    }
    (void)alien_ml_ffi_free(g_rt, hm);
    unlink(path);
}

int main(int argc, char **argv) {
    /* W7_BACKEND=cpu runs the host-only sections (ext: mmap-backed handles exist only on the CPU backend). */
    const char *be = getenv("W7_BACKEND");
    g_rt = alien_ml_ffi_create(be && be[0] ? be : "cuda", 2);
    if (!g_rt) {
        printf("[SKIP] no CUDA runtime: %s\n", alien_ml_ffi_last_error());
        return 0;
    }
    bool all = argc < 2;
    for (int i = 1; i < argc || all; ++i) {
        const char *s = all ? "" : argv[i];
        if (all || strcmp(s, "moe") == 0) section_moe();
        if (all || strcmp(s, "hstup") == 0) section_hstup();
        if (all || strcmp(s, "rq") == 0) section_rq();
        if (all || strcmp(s, "ext") == 0) section_ext();
        if (all) break;
    }
    int64_t live = -1;
    chk(alien_ml_ffi_stats(g_rt, &live, NULL, NULL) == RT_FFI_OK && live == 0, "no leaked tensor handles");
    chk(alien_ml_ffi_destroy(g_rt) == RT_FFI_OK, "destroy");
    printf("summary: fails=%d skipped_sections=%d\n", g_fails, g_skips);
    if (g_fails == 0) printf("W7_HOSTILE_AUDIT1_PASSED\n");
    return g_fails ? 1 : 0;
}
