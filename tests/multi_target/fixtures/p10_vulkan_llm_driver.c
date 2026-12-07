/* -------------------------------------------------------------------------
 * P10-MT1 Vulkan on-device LLM kernel driver (tests/multi_target/p10_mt_apple_android_ml_test.aln).
 *
 *  1. Emits all RT_SPV_KERNEL_COUNT SPIR-V kernels from ext/ml/rt_vulkan_spirv.h, runs the built-in
 *     verifier and an independent word-level audit (magic, version, generator, tight id bound,
 *     reserved word, Shader capability, Logical GLSL450 memory model, one GLCompute "main" entry point
 *     bound to the OpFunction, LocalSize execution mode, SSBO binding count), and checks that
 *     corrupted copies of the new kernels are rejected.
 *  2. Executes the emitted embed_f32 / q4_g32_gemv / sdpa_f32 words on the reference SPIR-V
 *     interpreter of tests/ml/fixtures/m13_vulkan_driver.c (bounds, race, barrier-uniformity and
 *     uninitialised-read checks), with exact-size buffers so any out-of-range table / K / V read
 *     faults, and compares against CPU references (rt_neon_ops.h Q4 kernel, FP64 SDPA / gather):
 *     max_abs_err <= 1e-4 and identical NaN / zero-row patterns.
 *  3. Checks the host API contract offline, and with a Vulkan 1.1 device (any ICD: hardware,
 *     Lavapipe, SwiftShader) runs the same cases live, through rt_vulkan_run_job, plus negative
 *     out-of-range token id / invalid handle / shape / overflow tests and the zero-leak counter.
 *
 * Usage: p10_vulkan_llm_driver [--dump-spv DIR] [--loader PATH] [--require-live]
 * Build: cc -std=c11 -I. -Iext/ml -c tests/multi_target/fixtures/p10_vulkan_llm_driver.c, plus
 *        ext/ml/rt_vulkan_ops.c and ext/ml/rt_vulkan_dispatch.c (C99 or C11), linked with -ldl -lm.
 * ------------------------------------------------------------------------- */

#define M13_VULKAN_DRIVER_NO_MAIN 1
#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#pragma GCC diagnostic ignored "-Wunused-variable"
#endif
#include "../../ml/fixtures/m13_vulkan_driver.c"
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

#include "rt_neon_ops.h"
#include "rt_vulkan_dispatch.h"

#define P10_TOL 1e-4

/* ========================================================================= */
/* SPIR-V word-level audit                                                   */
/* ========================================================================= */

/* Decodes the nul-terminated literal string starting at word `at` (at most 15 bytes kept). */
static void p10_lit(const uint32_t *w, size_t at, size_t end, char *out) {
    size_t n = 0;
    for (size_t i = at; i < end && n < 15u; ++i) {
        for (int b = 0; b < 4 && n < 15u; ++b) {
            char c = (char)((w[i] >> (8 * b)) & 0xFFu);
            if (c == '\0') { out[n] = '\0'; return; }
            out[n++] = c;
        }
    }
    out[n] = '\0';
}

typedef struct {
    uint32_t max_id, fn_id, n_entry, n_mode, n_cap, n_mem, n_bind, entry_fn, lx, ly, lz;
    bool cap_shader, mem_ok, entry_ok;
} P10Audit;

/* Walks every instruction of module `m` and records the header-level facts checked by p10_audit_kernel. */
static bool p10_scan(const RtSpvModule *m, P10Audit *a) {
    const uint32_t *w = m->words;
    memset(a, 0, sizeof(*a));
    for (size_t at = 5; at < m->nwords;) {
        uint32_t wc = w[at] >> 16, op = w[at] & 0xFFFFu;
        if (wc == 0 || at + wc > m->nwords) return false;
        bool ht, hr;
        rt_spv_op_shape(op, &ht, &hr);
        if (hr) { uint32_t id = w[at + (ht ? 2u : 1u)]; if (id > a->max_id) a->max_id = id; }
        if (op == SpvOpFunction) a->fn_id = w[at + 2];
        if (op == SpvOpCapability) { a->n_cap++; a->cap_shader |= (wc == 2 && w[at + 1] == 1u); }
        if (op == SpvOpMemoryModel) { a->n_mem++; a->mem_ok = (wc == 3 && w[at + 1] == 0u && w[at + 2] == 1u); }
        if (op == SpvOpDecorate && wc == 4 && w[at + 2] == SpvDecBinding) a->n_bind++;
        if (op == SpvOpEntryPoint && wc >= 4) {
            char name[16];
            p10_lit(w, at + 3, at + wc, name);
            a->n_entry++;
            a->entry_fn = w[at + 2];
            a->entry_ok = w[at + 1] == (uint32_t)SpvExecModelGLCompute && strcmp(name, "main") == 0;
        }
        if (op == SpvOpExecutionMode && wc == 6 && w[at + 2] == (uint32_t)SpvExecModeLocalSize) {
            a->n_mode++;
            a->lx = w[at + 3]; a->ly = w[at + 4]; a->lz = w[at + 5];
        }
        at += wc;
    }
    return true;
}

/* Independent header / entry-point / execution-mode / id-bound audit of kernel `k`. */
static void p10_audit_kernel(int k) {
    const RtSpvKernelInfo *ki = rt_spv_kernel_info(k);
    const RtSpvModule *m = &g_mod[k];
    P10Audit a;
    bool scanned = p10_scan(m, &a);
    const uint32_t *w = m->words;
    CHECK(scanned, "%s: instruction stream walk", ki->name);
    CHECK(w[0] == RT_SPV_MAGIC && w[1] == RT_SPV_VERSION && w[2] == 0u && w[4] == 0u, "%s: header words", ki->name);
    CHECK(w[3] == a.max_id + 1u, "%s: id bound %u is tight (max id %u)", ki->name, w[3], a.max_id);
    CHECK(a.n_cap == 1 && a.cap_shader && a.n_mem == 1 && a.mem_ok, "%s: Shader capability + Logical GLSL450", ki->name);
    CHECK(a.n_entry == 1 && a.entry_ok && a.entry_fn == a.fn_id, "%s: one GLCompute \"main\" entry point", ki->name);
    CHECK(a.n_mode == 1 && a.lx == ki->lx && a.ly == ki->ly && a.lz == 1u, "%s: LocalSize %ux%ux1", ki->name, ki->lx, ki->ly);
    CHECK(a.n_bind == ki->nbind, "%s: %u SSBO bindings", ki->name, ki->nbind);
}

/* Emits, verifies, audits and optionally dumps every kernel into g_mod. */
static bool p10_emit_all(const char *dump_dir) {
    bool ok = true;
    for (int k = 0; k < RT_SPV_KERNEL_COUNT; ++k) {
        const RtSpvKernelInfo *ki = rt_spv_kernel_info(k);
        char err[160];
        bool em = rt_spv_emit_kernel(k, &g_mod[k]);
        CHECK(em, "emit %s", ki->name);
        if (!em) { ok = false; continue; }
        int rc = rt_spv_verify(g_mod[k].words, g_mod[k].nwords, err, sizeof(err));
        CHECK(rc == 0, "verify %s: %s", ki->name, err);
        ok = ok && rc == 0;
        int before = g_failures;
        p10_audit_kernel(k);
        printf("[%s] SPIR-V %-22s %5zu words (%6zu B), bound %4u, verifier + header audit\n",
               (rc == 0 && g_failures == before) ? "PASS" : "FAIL", ki->name, g_mod[k].nwords,
               g_mod[k].nwords * 4u, g_mod[k].words[3]);
        if (dump_dir) {
            char path[512];
            snprintf(path, sizeof(path), "%s/%s.spv", dump_dir, ki->name);
            FILE *f = fopen(path, "wb");
            CHECK(f != NULL, "open %s", path);
            if (f) {
                CHECK(fwrite(g_mod[k].words, 4, g_mod[k].nwords, f) == g_mod[k].nwords, "write %s", path);
                fclose(f);
            }
        }
    }
    if (dump_dir) printf("SPV_DUMPED %d\n", RT_SPV_KERNEL_COUNT);
    return ok;
}

/* The verifier must reject header, id-bound, opcode and word-count corruptions of the new kernels. */
static void p10_verifier_mutations(void) {
    static const int ks[3] = { RT_SPV_K_EMBED, RT_SPV_K_Q4_G32_GEMV, RT_SPV_K_SDPA };
    int before = g_failures, n_rej = 0;
    for (int i = 0; i < 3; ++i) {
        const RtSpvModule *m = &g_mod[ks[i]];
        size_t n = m->nwords;
        uint32_t *w = (uint32_t *)malloc(n * 4u);
        if (!w) { CHECK(false, "mutation OOM"); return; }
        size_t iadd = find_ins(m->words, n, SpvOpIAdd, 0), ret = find_ins(m->words, n, SpvOpReturn, 0);
        for (int mu = 0; mu < 7; ++mu) {
            memcpy(w, m->words, n * 4u);
            size_t len = n;
            switch (mu) {
            case 0: w[0] = 0x03022307u; break;                          /* byte-swapped magic */
            case 1: w[1] = 0x00010500u; break;                          /* SPIR-V 1.5 */
            case 2: w[3] = w[3] - 1u; break;                            /* bound no longer covers max id */
            case 3: w[4] = 7u; break;                                   /* reserved schema word */
            case 4: if (iadd) w[iadd] = (w[iadd] & 0xFFFF0000u) | 4095u; break; /* unknown opcode */
            case 5: if (ret) w[ret] = (60u << 16) | SpvOpReturn; break; /* word count overrun */
            default: len = 4; break;                                    /* shorter than the header */
            }
            char err[160];
            bool rej = rt_spv_verify(w, len, err, sizeof(err)) != 0;
            CHECK(rej, "%s mutation %d must be rejected", rt_spv_kernel_info(ks[i])->name, mu);
            n_rej += rej;
        }
        free(w);
    }
    printf("[%s] SPIR-V verifier rejects %d / 21 corruptions of embed / q4_g32 / sdpa (magic, version, bound, schema, opcode, length)\n",
           g_failures == before ? "PASS" : "FAIL", n_rej);
}

/* ========================================================================= */
/* Comparison and buffer helpers                                             */
/* ========================================================================= */

/* max |got - ref| <= tol over finite refs; NaN refs need NaN, zero refs (empty rows) need exact 0. */
static double p10_cmp(const char *what, const float *got, const double *ref, size_t n, double tol) {
    double max_err = 0.0;
    int bad = 0;
    for (size_t i = 0; i < n; ++i) {
        double g = (double)got[i], r = ref[i];
        bool ok;
        if (isnan(r)) ok = isnan(g);
        else if (r == 0.0 && tol == 0.0) ok = (g == 0.0);
        else {
            ok = isfinite(g) && fabs(g - r) <= tol;
            if (isfinite(g) && fabs(g - r) > max_err) max_err = fabs(g - r);
        }
        if (!ok) {
            if (bad < 4) printf("  %s[%zu]: got %.9g ref %.9g\n", what, i, g, r);
            ++bad;
        }
    }
    CHECK(bad == 0, "%s: %d / %zu elements outside max_abs_err %.0e (max %.3g)", what, bad, n, tol, max_err);
    return max_err;
}

/* Allocates a live buffer of `bytes` (>= 1) and uploads `src` when given; 0 on failure. */
static uint64_t p10_buf(const void *src, size_t bytes) {
    uint64_t h = 0;
    if (rt_vulkan_alloc(g_ctx, bytes ? bytes : 1u, &h) != RT_VULKAN_OK) return 0;
    if (src && bytes && rt_vulkan_upload(g_ctx, h, src, bytes) != RT_VULKAN_OK) { rt_vulkan_free(g_ctx, h); return 0; }
    return h;
}

static void p10_free_all(uint64_t *h, int n) {
    for (int i = 0; i < n; ++i) if (h[i]) rt_vulkan_free(g_ctx, h[i]);
}

static double g_max_err[3];

/* ========================================================================= */
/* embed_f32                                                                 */
/* ========================================================================= */

static uint32_t p10_id_words(RtVulkanIdKind kind) { return kind == RT_VULKAN_ID_I64 ? 2u : 1u; }

/* Writes token id `v` (two's complement for i32 / i64) at slot t of an id word buffer. */
static void p10_put_id(uint32_t *ids, RtVulkanIdKind kind, uint32_t t, int64_t v) {
    if (kind == RT_VULKAN_ID_I64) {
        uint64_t u = (uint64_t)v;
        ids[2u * t] = (uint32_t)u;
        ids[2u * t + 1u] = (uint32_t)(u >> 32);
    } else {
        ids[t] = (uint32_t)(int32_t)v;
    }
}

/* Shader-semantics reference: valid ids gather a row, invalid ids give a zero row. */
static void p10_embed_ref(const float *tab, const uint32_t *ids, RtVulkanIdKind kind, uint32_t T, uint32_t D,
                          uint32_t V, double *ref) {
    for (uint32_t t = 0; t < T; ++t) {
        uint32_t lo = ids[t * p10_id_words(kind)];
        bool ok = lo < V && (kind != RT_VULKAN_ID_I64 || ids[2u * t + 1u] == 0u);
        for (uint32_t d = 0; d < D; ++d) ref[(size_t)t * D + d] = ok ? (double)tab[(size_t)lo * D + d] : 0.0;
    }
}

/* Gather T tokens of a [V, D] table; `bad` (interpreter only) plants ids outside [0, V) that must yield zero rows. */
static void t_embed(Backend bk, uint32_t T, uint32_t D, uint32_t V, RtVulkanIdKind kind, bool bad) {
    size_t td = (size_t)T * D, tvd = (size_t)V * D, nidw = (size_t)T * p10_id_words(kind);
    float *tab = falloc(tvd), *out = falloc(td);
    uint32_t *ids = (uint32_t *)calloc(nidw + 1u, sizeof(uint32_t));
    double *ref = (double *)calloc(td + 1u, sizeof(double));
    fill(tab, tvd, -4.0f, 4.0f);
    for (uint32_t t = 0; t < T; ++t) p10_put_id(ids, kind, t, (int64_t)(frand(0.0f, (float)V - 0.01f)));
    p10_put_id(ids, kind, 0, 0);
    if (T > 1) p10_put_id(ids, kind, T - 1u, (int64_t)V - 1);
    if (bad && T > 4) {
        p10_put_id(ids, kind, 1, kind == RT_VULKAN_ID_U32 ? (int64_t)UINT32_MAX : -1);
        p10_put_id(ids, kind, 2, (int64_t)V);
        if (kind == RT_VULKAN_ID_I64) p10_put_id(ids, kind, 3, (INT64_C(1) << 32) + 1); /* lo word 1, hi word 1 */
        else p10_put_id(ids, kind, 3, INT32_MIN);
    }
    for (size_t i = 0; i < td; ++i) out[i] = NAN;
    p10_embed_ref(tab, ids, kind, T, D, V, ref);
    int rc;
    if (bk == BK_INTERP) {
        IBind b[3] = { { tab, tvd * 4u }, { ids, nidw * 4u }, { out, td * 4u } }; /* exact sizes: OOB faults */
        uint32_t pc[4] = { T, D, V, (uint32_t)kind };
        rc = interp_kernel(RT_SPV_K_EMBED, b, pc, groups_for((td + 63u) / 64u), 1);
    } else {
        uint64_t h[3] = { p10_buf(tab, tvd * 4u), p10_buf(ids, nidw * 4u), p10_buf(NULL, td * 4u) };
        RtVulkanStatus st = (h[0] && h[1] && h[2]) ? rt_vulkan_embed_f32(g_ctx, h[0], h[1], h[2], T, D, V, kind)
                                                  : RT_VULKAN_ERR_OOM;
        if (st == RT_VULKAN_OK) st = rt_vulkan_download(g_ctx, h[2], out, td * 4u);
        if (st != RT_VULKAN_OK) printf("[FAIL] live embed: %d (%s)\n", (int)st, rt_vulkan_last_error(g_ctx));
        rc = st == RT_VULKAN_OK ? 0 : -1;
        p10_free_all(h, 3);
    }
    CHECK(rc == 0, "%s embed T=%u D=%u V=%u kind=%d dispatch", bk_name(bk), T, D, V, (int)kind);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s embed kind=%d T=%u D=%u%s", bk_name(bk), (int)kind, T, D, bad ? " (OOB ids -> zero rows)" : "");
        double e = p10_cmp(what, out, ref, td, 0.0);
        if (e > g_max_err[0]) g_max_err[0] = e;
    }
    free(tab); free(out); free(ids); free(ref);
}

/* ========================================================================= */
/* q4_g32_gemv                                                               */
/* ========================================================================= */

/* Q4 GEMV vs rt_neon_q4_g32_gemv_f32 (the exact CPU nibble / scale layout). */
static void t_q4(Backend bk, uint32_t N, uint32_t K, uint32_t gs) {
    uint32_t ng = K / gs;
    size_t wb = (size_t)N * (K / 2u), ns = (size_t)N * ng;
    float *a = falloc(K), *s = falloc(ns), *y = falloc(N), *yc = falloc(N);
    uint8_t *W = (uint8_t *)calloc(wb + 4u, 1);
    double *ref = (double *)calloc(N ? N : 1u, sizeof(double));
    fill(a, K, -1.0f, 1.0f);
    fill(s, ns, 0.001f, 0.05f);
    for (size_t i = 0; i < wb; ++i) W[i] = (uint8_t)floorf(frand(0.0f, 255.999f));
    if (wb > 2) { W[0] = 0x0Fu; W[1] = 0xF0u; } /* nibble extremes -8 / +7 */
    for (uint32_t i = 0; i < N; ++i) y[i] = NAN;
    rt_neon_q4_g32_gemv_f32(a, W, s, yc, N, K, gs);
    for (uint32_t i = 0; i < N; ++i) ref[i] = (double)yc[i];
    int rc;
    if (bk == BK_INTERP) {
        IBind b[4] = { { a, (size_t)K * 4u }, { W, (wb + 3u) & ~(size_t)3u }, { s, ns * 4u }, { y, (size_t)N * 4u } };
        uint32_t pc[3] = { N, K, gs };
        rc = interp_kernel(RT_SPV_K_Q4_G32_GEMV, b, pc, groups_for(N), 1);
    } else {
        uint64_t h[4] = { p10_buf(a, (size_t)K * 4u), p10_buf(W, wb), p10_buf(s, ns * 4u), p10_buf(NULL, (size_t)N * 4u) };
        RtVulkanStatus st = (h[0] && h[1] && h[2] && h[3])
                                ? rt_vulkan_q4_g32_gemv(g_ctx, h[0], h[1], h[2], h[3], N, K, gs) : RT_VULKAN_ERR_OOM;
        if (st == RT_VULKAN_OK) st = rt_vulkan_download(g_ctx, h[3], y, (size_t)N * 4u);
        if (st != RT_VULKAN_OK) printf("[FAIL] live q4_g32: %d (%s)\n", (int)st, rt_vulkan_last_error(g_ctx));
        rc = st == RT_VULKAN_OK ? 0 : -1;
        p10_free_all(h, 4);
    }
    CHECK(rc == 0, "%s q4_g32 N=%u K=%u gs=%u dispatch", bk_name(bk), N, K, gs);
    if (rc == 0) {
        char what[96];
        snprintf(what, sizeof(what), "%s q4_g32 N=%u K=%u gs=%u", bk_name(bk), N, K, gs);
        double e = p10_cmp(what, y, ref, N, P10_TOL);
        if (e > g_max_err[1]) g_max_err[1] = e;
    }
    free(a); free(s); free(y); free(yc); free(W); free(ref);
}

/* ========================================================================= */
/* sdpa_f32                                                                  */
/* ========================================================================= */

typedef struct {
    uint32_t B, H, Hkv, Sq, Sk, cap, D;
    float scale;
    bool causal;
} P10Sdpa;

/* FP64 reference for one query row (the rt_metal_dispatch.h CPU rules: empty -> 0, bad -> NaN). */
static void p10_sdpa_row(const P10Sdpa *p, const float *q, const float *K, const float *V, double *o, uint32_t lim) {
    if (lim == 0) { for (uint32_t d = 0; d < p->D; ++d) o[d] = 0.0; return; }
    double m = -INFINITY;
    bool bad = false;
    double *s = (double *)calloc(lim, sizeof(double));
    for (uint32_t j = 0; j < lim; ++j) {
        double dot = 0.0;
        for (uint32_t d = 0; d < p->D; ++d) dot += (double)q[d] * (double)K[(size_t)j * p->D + d];
        s[j] = (double)(float)(dot * (double)p->scale);
        if (isnan(s[j]) || (isinf(s[j]) && s[j] > 0.0)) bad = true;
        else if (s[j] > m) m = s[j];
    }
    if (bad || !isfinite(m)) { for (uint32_t d = 0; d < p->D; ++d) o[d] = NAN; free(s); return; }
    double l = 0.0;
    for (uint32_t d = 0; d < p->D; ++d) o[d] = 0.0;
    for (uint32_t j = 0; j < lim; ++j) {
        if (isinf(s[j])) continue;
        double w = exp(s[j] - m);
        l += w;
        for (uint32_t d = 0; d < p->D; ++d) o[d] += w * (double)V[(size_t)j * p->D + d];
    }
    for (uint32_t d = 0; d < p->D; ++d) o[d] /= l;
    free(s);
}

static void p10_sdpa_ref(const P10Sdpa *p, const float *Q, const float *K, const float *V, double *O) {
    uint32_t gqa = p->H / p->Hkv;
    for (uint32_t b = 0; b < p->B; ++b)
        for (uint32_t h = 0; h < p->H; ++h) {
            size_t bkv = (size_t)b * p->Hkv + h / gqa;
            const float *Kb = K + bkv * p->cap * p->D, *Vb = V + bkv * p->cap * p->D;
            for (uint32_t qi = 0; qi < p->Sq; ++qi) {
                uint32_t lim = p->Sk;
                if (p->causal) {
                    uint64_t vis = (uint64_t)qi + p->Sk + 1u;
                    vis = vis <= p->Sq ? 0u : vis - p->Sq;
                    lim = vis >= p->Sk ? p->Sk : (uint32_t)vis;
                }
                size_t off = (((size_t)b * p->H + h) * p->Sq + qi) * p->D;
                p10_sdpa_row(p, Q + off, Kb, Vb, O + off, lim);
            }
        }
}

/* Runs one SDPA case; K/V rows in [Sk, cap) hold NaN so any read past Sk would poison the output.
 * special 1 plants a NaN key, 2 uses scale = -Inf (every row NaN / bad), 3 plants a +Inf key element. */
static void t_sdpa(Backend bk, P10Sdpa p, int special) {
    size_t qn = (size_t)p.B * p.H * p.Sq * p.D, kvn = (size_t)p.B * p.Hkv * p.cap * p.D;
    float *Q = falloc(qn), *K = falloc(kvn), *V = falloc(kvn), *O = falloc(qn);
    double *ref = (double *)calloc(qn + 1u, sizeof(double));
    fill(Q, qn, -1.0f, 1.0f);
    fill(K, kvn, -1.0f, 1.0f);
    fill(V, kvn, -2.0f, 2.0f);
    for (size_t r = 0; r < (size_t)p.B * p.Hkv; ++r)
        for (size_t j = p.Sk; j < p.cap; ++j)
            for (size_t d = 0; d < p.D; ++d) { K[(r * p.cap + j) * p.D + d] = NAN; V[(r * p.cap + j) * p.D + d] = NAN; }
    if (special == 1 && p.Sk > 2) K[2u * p.D] = NAN;
    if (special == 2) p.scale = -INFINITY;
    if (special == 3 && p.Sk > 1) K[1u * p.D] = INFINITY;
    for (size_t i = 0; i < qn; ++i) O[i] = 12345.0f;
    p10_sdpa_ref(&p, Q, K, V, ref);
    uint32_t rows = p.B * p.H * p.Sq;
    int rc;
    if (bk == BK_INTERP) {
        IBind b[4] = { { Q, qn * 4u }, { K, kvn * 4u }, { V, kvn * 4u }, { O, qn * 4u } };
        uint32_t pc[10] = { rows, p.H, p.Hkv, p.H / p.Hkv, p.Sq, p.Sk, p.cap, p.D, 0u, p.causal ? 1u : 0u };
        memcpy(&pc[8], &p.scale, 4);
        rc = interp_kernel(RT_SPV_K_SDPA, b, pc, groups_for(rows), 1);
    } else {
        uint64_t h[4] = { p10_buf(Q, qn * 4u), p10_buf(K, kvn * 4u), p10_buf(V, kvn * 4u), p10_buf(NULL, qn * 4u) };
        RtVulkanStatus st = (h[0] && h[1] && h[2] && h[3])
            ? rt_vulkan_sdpa_f32(g_ctx, h[0], h[1], h[2], h[3], p.B, p.H, p.Hkv, p.Sq, p.Sk, p.cap, p.D, p.scale, p.causal)
            : RT_VULKAN_ERR_OOM;
        if (st == RT_VULKAN_OK) st = rt_vulkan_download(g_ctx, h[3], O, qn * 4u);
        if (st != RT_VULKAN_OK) printf("[FAIL] live sdpa: %d (%s)\n", (int)st, rt_vulkan_last_error(g_ctx));
        rc = st == RT_VULKAN_OK ? 0 : -1;
        p10_free_all(h, 4);
    }
    CHECK(rc == 0, "%s sdpa dispatch", bk_name(bk));
    if (rc == 0) {
        char what[128];
        snprintf(what, sizeof(what), "%s sdpa B=%u H=%u/%u Sq=%u Sk=%u cap=%u D=%u%s sp=%d", bk_name(bk), p.B, p.H,
                 p.Hkv, p.Sq, p.Sk, p.cap, p.D, p.causal ? " causal" : "", special);
        double e = p10_cmp(what, O, ref, qn, P10_TOL);
        if (e > g_max_err[2]) g_max_err[2] = e;
    }
    free(Q); free(K); free(V); free(O); free(ref);
}

/* Full case matrix of the three new kernels on one backend. */
static void p10_kernel_suite(Backend bk) {
    int before = g_failures;
    static const RtVulkanIdKind kinds[3] = { RT_VULKAN_ID_I32, RT_VULKAN_ID_I64, RT_VULKAN_ID_U32 };
    for (int i = 0; i < 3; ++i) {
        t_embed(bk, 37, 67, 50, kinds[i], false);
        t_embed(bk, 1, 1, 1, kinds[i], false);
        t_embed(bk, 130, 8, 1000, kinds[i], false);
        if (bk == BK_INTERP) t_embed(bk, 9, 33, 17, kinds[i], true);
    }
    t_q4(bk, 13, 96, 32);
    t_q4(bk, 70, 256, 32);
    t_q4(bk, 5, 64, 16);
    t_q4(bk, 3, 6, 2);
    t_q4(bk, 1, 32, 32);
    t_q4(bk, 4, 0, 32);
    P10Sdpa base = { 1, 4, 2, 5, 37, 40, 72, 0.117851f, true };
    t_sdpa(bk, base, 0);
    P10Sdpa full = { 2, 2, 2, 3, 70, 70, 16, 0.25f, false };
    t_sdpa(bk, full, 0);
    P10Sdpa wide = { 1, 2, 1, 6, 4, 4, 8, 0.35f, true }; /* Sq > Sk: the first two causal rows see no key */
    t_sdpa(bk, wide, 0);
    P10Sdpa decode = { 1, 8, 2, 1, 130, 160, 64, 0.125f, true };
    t_sdpa(bk, decode, 0);
    P10Sdpa empty = { 1, 2, 2, 3, 0, 4, 5, 0.5f, true };
    t_sdpa(bk, empty, 0);
    P10Sdpa sp = { 1, 2, 1, 4, 9, 12, 5, 0.5f, true };
    t_sdpa(bk, sp, 1);
    t_sdpa(bk, sp, 2);
    t_sdpa(bk, sp, 3);
    printf("[%s] %s embed_f32 (i32/i64/u32) + q4_g32_gemv + sdpa_f32 vs CPU reference (max_abs_err <= 1e-4)\n",
           g_failures == before ? "PASS" : "FAIL", bk_name(bk));
}

/* ========================================================================= */
/* Host API contract                                                          */
/* ========================================================================= */

static void p10_offline_api(void) {
    int before = g_failures;
    char err[256];
    RtVulkanCtx *c = (RtVulkanCtx *)(uintptr_t)1u;
    CHECK(rt_vulkan_init_ex(&c, "/nonexistent/p10/libvulkan.so", err, sizeof(err)) == RT_VULKAN_ERR_UNAVAILABLE && c == NULL,
          "missing loader -> UNAVAILABLE + NULL ctx");
    CHECK(rt_vulkan_embed_f32(NULL, 1, 2, 3, 4, 4, 4, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_BAD_HANDLE, "embed(NULL ctx)");
    CHECK(rt_vulkan_q4_g32_gemv(NULL, 1, 2, 3, 4, 4, 64, 32) == RT_VULKAN_ERR_BAD_HANDLE, "q4_g32(NULL ctx)");
    CHECK(rt_vulkan_sdpa_f32(NULL, 1, 2, 3, 4, 1, 1, 1, 1, 1, 1, 4, 1.0f, true) == RT_VULKAN_ERR_BAD_HANDLE, "sdpa(NULL ctx)");
    CHECK(rt_vulkan_run_job(NULL, NULL) == RT_VULKAN_ERR_INVALID_ARG, "run_job(NULL)");
    CHECK(strcmp(rt_vulkan_kernel_name(RT_SPV_K_EMBED), "alien_vk_embed_f32") == 0 &&
          strcmp(rt_vulkan_kernel_name(RT_SPV_K_Q4_G32_GEMV), "alien_vk_q4_g32_gemv") == 0 &&
          strcmp(rt_vulkan_kernel_name(RT_SPV_K_SDPA), "alien_vk_sdpa_f32") == 0 &&
          rt_vulkan_kernel_name(RT_VULKAN_KERNEL_COUNT) == NULL, "kernel names 8..10 + bound");
    CHECK(RT_VULKAN_KERNEL_COUNT == RT_SPV_KERNEL_COUNT, "kernel counts agree");
    int32_t i32[3] = { 0, 9, -1 };
    int64_t i64[2] = { 9, (INT64_C(1) << 32) };
    uint32_t u32[2] = { 9, 10 };
    CHECK(rt_vulkan_embed_ids_ok(i32, 2, 10, RT_VULKAN_ID_I32) && !rt_vulkan_embed_ids_ok(i32, 3, 10, RT_VULKAN_ID_I32),
          "i32 ids: -1 rejected");
    CHECK(rt_vulkan_embed_ids_ok(i64, 1, 10, RT_VULKAN_ID_I64) && !rt_vulkan_embed_ids_ok(i64, 2, 10, RT_VULKAN_ID_I64),
          "i64 ids: 2^32 rejected");
    CHECK(rt_vulkan_embed_ids_ok(u32, 1, 10, RT_VULKAN_ID_U32) && !rt_vulkan_embed_ids_ok(u32, 2, 10, RT_VULKAN_ID_U32),
          "u32 ids: V rejected");
    CHECK(rt_vulkan_embed_ids_ok(NULL, 0, 0, RT_VULKAN_ID_I32) && !rt_vulkan_embed_ids_ok(NULL, 1, 10, RT_VULKAN_ID_I32),
          "ids NULL guard");
    printf("[%s] host API contract without a device (embed / q4_g32 / sdpa / run_job / id validation)\n",
           g_failures == before ? "PASS" : "FAIL");
}

/* rt_vulkan_run_job routes EMBED / Q4 / SDPA exactly like the direct API. */
static void p10_live_jobs(void) {
    int before = g_failures;
    float tab[12] = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }, out[6];
    int64_t ids[2] = { 3, 1 };
    RtVulkanJob je = { .op = RT_VK_EMBED, .in = { { tab, sizeof(tab), true }, { ids, sizeof(ids), true } },
                       .out = out, .out_bytes = sizeof(out), .m = 2, .n = 3, .k = 4, .g = RT_VULKAN_ID_I64 };
    CHECK(rt_vulkan_run_job(g_ctx, &je) == RT_VULKAN_OK && out[0] == 9.0f && out[2] == 11.0f && out[3] == 3.0f &&
          out[5] == 5.0f, "run_job EMBED i64");
    ids[1] = 4;
    out[0] = -7.0f;
    CHECK(rt_vulkan_run_job(g_ctx, &je) == RT_VULKAN_ERR_INVALID_ARG && out[0] == -7.0f, "run_job EMBED OOB id leaves output");
    float a[4] = { 1, 2, 3, 4 }, sc[1] = { 0.5f }, y[1] = { 0 };
    uint8_t w[2] = { 0x9Au, 0x7Fu }; /* nibbles 10,9,15,7 -> 2,1,7,-1 */
    RtVulkanJob jq = { .op = RT_VK_Q4_GEMV, .in = { { a, sizeof(a), true }, { w, sizeof(w), true }, { sc, sizeof(sc), true } },
                       .out = y, .out_bytes = sizeof(y), .n = 1, .k = 4, .g = 4 };
    CHECK(rt_vulkan_run_job(g_ctx, &jq) == RT_VULKAN_OK && fabsf(y[0] - 0.5f * (2.0f + 2.0f + 21.0f - 4.0f)) < 1e-6f,
          "run_job Q4 (got %g)", (double)y[0]);
    float q[2] = { 1, 0 }, kk[4] = { 1, 0, 0, 1 }, vv[4] = { 2, 4, 6, 8 }, o[2] = { 0, 0 };
    RtVulkanJob js = { .op = RT_VK_SDPA, .in = { { q, sizeof(q), true }, { kk, sizeof(kk), true }, { vv, sizeof(vv), true } },
                       .out = o, .out_bytes = sizeof(o), .m = 1, .n = 2, .k = 2, .tb = true, .b = 1, .h = 1, .h_kv = 1,
                       .kv_cap = 2, .scale = 1.0f };
    double e1 = exp(1.0), wsum = e1 + 1.0;
    CHECK(rt_vulkan_run_job(g_ctx, &js) == RT_VULKAN_OK && fabs(o[0] - (2.0 * e1 + 6.0) / wsum) < 1e-5 &&
          fabs(o[1] - (4.0 * e1 + 8.0) / wsum) < 1e-5, "run_job SDPA (got %g %g)", (double)o[0], (double)o[1]);
    printf("[%s] rt_vulkan_run_job EMBED / Q4_GEMV / SDPA dispatch wiring\n", g_failures == before ? "PASS" : "FAIL");
}

/* Negative embed cases: out-of-range ids are rejected on the host and leave the output untouched. */
static void p10_live_embed_neg(uint64_t tab, uint64_t out) {
    int32_t i32[4] = { 0, 1, 2, 3 };
    int64_t i64[4] = { 0, 1, 2, 3 };
    uint32_t u32[4] = { 0, 1, 2, 3 };
    float sentinel[8] = { 7, 7, 7, 7, 7, 7, 7, 7 }, got[8];
    uint64_t h32 = p10_buf(i32, sizeof(i32)), h64 = p10_buf(i64, sizeof(i64)), hu = p10_buf(u32, sizeof(u32));
    rt_vulkan_upload(g_ctx, out, sentinel, sizeof(sentinel));
    struct { uint64_t h; RtVulkanIdKind k; int slot; int64_t v; const char *what; } bad[5] = {
        { h32, RT_VULKAN_ID_I32, 1, -1, "i32 -1" }, { h32, RT_VULKAN_ID_I32, 2, 4, "i32 == V" },
        { h64, RT_VULKAN_ID_I64, 3, (INT64_C(1) << 32), "i64 2^32" }, { h64, RT_VULKAN_ID_I64, 0, -5, "i64 -5" },
        { hu, RT_VULKAN_ID_U32, 2, 4, "u32 == V" } };
    for (int i = 0; i < 5; ++i) {
        uint32_t words[8];
        memset(words, 0, sizeof(words));
        for (int t = 0; t < 4; ++t) p10_put_id(words, bad[i].k, (uint32_t)t, t);
        p10_put_id(words, bad[i].k, (uint32_t)bad[i].slot, bad[i].v);
        rt_vulkan_upload(g_ctx, bad[i].h, words, 4u * 4u * p10_id_words(bad[i].k));
        CHECK(rt_vulkan_embed_f32(g_ctx, tab, bad[i].h, out, 4, 2, 4, bad[i].k) == RT_VULKAN_ERR_INVALID_ARG,
              "embed %s -> INVALID_ARG", bad[i].what);
        CHECK(strstr(rt_vulkan_last_error(g_ctx), "token id") != NULL, "embed %s error text", bad[i].what);
    }
    CHECK(rt_vulkan_download(g_ctx, out, got, sizeof(got)) == RT_VULKAN_OK && memcmp(got, sentinel, sizeof(got)) == 0,
          "rejected embeds leave the output untouched");
    rt_vulkan_upload(g_ctx, h32, i32, sizeof(i32));
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, out, 4, 2, 4, (RtVulkanIdKind)7) == RT_VULKAN_ERR_INVALID_ARG, "embed bad id kind");
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, tab, 4, 2, 4, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_INVALID_ARG, "embed out aliases table");
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, out, 5, 2, 4, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_INVALID_ARG, "embed ids undersized");
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, out, 4, 2, 5, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_INVALID_ARG, "embed table undersized");
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, out, 1u << 16, 1u << 16, 4, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_OVERFLOW, "embed T*D 2^32");
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, out, 4, 2, 0x7FFFFFFFu, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_OVERFLOW, "embed V*D > 2^31");
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, out, 0, 2, 4, RT_VULKAN_ID_I32) == RT_VULKAN_OK &&
          rt_vulkan_embed_f32(g_ctx, tab, h32, out, 4, 0, 4, RT_VULKAN_ID_I32) == RT_VULKAN_OK, "embed T == 0 / D == 0 no-op");
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32 ^ (UINT64_C(1) << 20), out, 4, 2, 4, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_BAD_HANDLE,
          "embed forged generation");
    uint64_t hs[3] = { h32, h64, hu };
    p10_free_all(hs, 3);
    CHECK(rt_vulkan_embed_f32(g_ctx, tab, h32, out, 4, 2, 4, RT_VULKAN_ID_I32) == RT_VULKAN_ERR_BAD_HANDLE, "embed stale ids handle");
}

/* Negative q4_g32 / sdpa cases (group size, GQA, capacity, aliasing, overflow) and the K == 0 / Sk == 0 zero fills. */
static void p10_live_shape_neg(uint64_t a, uint64_t b, uint64_t c, uint64_t d) {
    float got[16];
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 2, 64, 0) == RT_VULKAN_ERR_INVALID_ARG, "q4 group 0");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 2, 63, 3) == RT_VULKAN_ERR_INVALID_ARG, "q4 odd group");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 2, 48, 32) == RT_VULKAN_ERR_INVALID_ARG, "q4 group does not divide K");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, a, 2, 64, 32) == RT_VULKAN_ERR_INVALID_ARG, "q4 y aliases a");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 0, 64, 0) == RT_VULKAN_OK, "q4 N == 0 no-op before group check");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 0x80000000u, 64, 32) == RT_VULKAN_ERR_OVERFLOW, "q4 N >= 2^31");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 1u << 20, 1u << 13, 32) == RT_VULKAN_ERR_OVERFLOW, "q4 N*K/2 > 2^31");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 2, 1024, 32) == RT_VULKAN_ERR_INVALID_ARG, "q4 undersized a / W");
    CHECK(rt_vulkan_q4_g32_gemv(g_ctx, a, b, c, d, 4, 0, 32) == RT_VULKAN_OK &&
          rt_vulkan_download(g_ctx, d, got, 16) == RT_VULKAN_OK && got[0] == 0.0f && got[3] == 0.0f, "q4 K == 0 -> y = 0");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1, 2, 0, 1, 1, 1, 2, 1.0f, true) == RT_VULKAN_ERR_INVALID_ARG, "sdpa H_kv == 0");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1, 3, 2, 1, 1, 1, 2, 1.0f, true) == RT_VULKAN_ERR_INVALID_ARG, "sdpa H %% H_kv != 0");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1, 2, 1, 1, 5, 4, 2, 1.0f, true) == RT_VULKAN_ERR_INVALID_ARG, "sdpa Sk > Sk_cap");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, a, 1, 2, 1, 1, 1, 1, 2, 1.0f, true) == RT_VULKAN_ERR_INVALID_ARG, "sdpa O aliases Q");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 0, 2, 1, 1, 1, 1, 2, 1.0f, true) == RT_VULKAN_OK &&
          rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1, 2, 0, 1, 1, 1, 0, 1.0f, true) == RT_VULKAN_OK, "sdpa B == 0 / D == 0 no-op");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1u << 12, 1u << 12, 1, 1u << 8, 1, 1, 1, 1.0f, false) == RT_VULKAN_ERR_OVERFLOW,
          "sdpa rows >= 2^31");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1, 1, 1, 1, 1, 1u << 30, 4, 1.0f, false) == RT_VULKAN_ERR_OVERFLOW,
          "sdpa KV extent > 2^31");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1, 2, 1, 4, 64, 64, 8, 1.0f, true) == RT_VULKAN_ERR_INVALID_ARG, "sdpa undersized K");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, d, 1, 2, 1, 2, 0, 4, 4, 1.0f, true) == RT_VULKAN_OK &&
          rt_vulkan_download(g_ctx, d, got, 64) == RT_VULKAN_OK && got[0] == 0.0f && got[15] == 0.0f, "sdpa Sk == 0 -> O = 0");
    CHECK(rt_vulkan_sdpa_f32(g_ctx, a, b, c, (UINT64_C(1) << 62) | d, 1, 2, 1, 1, 1, 1, 2, 1.0f, true) == RT_VULKAN_ERR_BAD_HANDLE,
          "sdpa forged top-bit handle");
}

/* Live negative / leak checks for the three new ops. */
static void p10_live_api(void) {
    int before = g_failures;
    float tabv[8] = { 1, 2, 3, 4, 5, 6, 7, 8 };
    uint64_t base = rt_vulkan_active_handles(g_ctx);
    uint64_t tab = p10_buf(tabv, sizeof(tabv)), out = p10_buf(NULL, 32);
    CHECK(tab && out, "alloc embed buffers");
    if (tab && out) p10_live_embed_neg(tab, out);
    uint64_t h[4] = { p10_buf(NULL, 256), p10_buf(NULL, 256), p10_buf(NULL, 256), p10_buf(NULL, 256) };
    CHECK(h[0] && h[1] && h[2] && h[3], "alloc shape-check buffers");
    if (h[0] && h[1] && h[2] && h[3]) p10_live_shape_neg(h[0], h[1], h[2], h[3]);
    p10_free_all(h, 4);
    rt_vulkan_free(g_ctx, tab);
    rt_vulkan_free(g_ctx, out);
    CHECK(rt_vulkan_active_handles(g_ctx) == base, "active_handles back to baseline");
    printf("[%s] live OOB token id / invalid handle / group / GQA / overflow guards\n", g_failures == before ? "PASS" : "FAIL");
}

int main(int argc, char **argv) {
    const char *dump_dir = NULL, *loader = NULL;
    bool require_live = false;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--dump-spv") == 0 && i + 1 < argc) dump_dir = argv[++i];
        else if (strcmp(argv[i], "--loader") == 0 && i + 1 < argc) loader = argv[++i];
        else if (strcmp(argv[i], "--require-live") == 0) require_live = true;
        else { fprintf(stderr, "usage: %s [--dump-spv DIR] [--loader PATH] [--require-live]\n", argv[0]); return 2; }
    }
    if (!p10_emit_all(dump_dir)) { printf("failures=%d\n", g_failures); return 1; }
    p10_verifier_mutations();
    g_group_cap = 65535u;
    p10_kernel_suite(BK_INTERP);
    g_group_cap = 2u; /* forces every workgroup-strided loop to iterate */
    p10_kernel_suite(BK_INTERP);
    g_group_cap = 65535u;
    printf("[INFO] interp max_abs_err embed=%.3g q4_g32=%.3g sdpa=%.3g\n", g_max_err[0], g_max_err[1], g_max_err[2]);
    p10_offline_api();
    char err[256];
    RtVulkanStatus st = rt_vulkan_init_ex(&g_ctx, loader, err, sizeof(err));
    if (st == RT_VULKAN_OK) {
        RtVulkanInfo info;
        rt_vulkan_info(g_ctx, &info);
        printf("[INFO] live Vulkan device: %s (api %u.%u, type %u, loader %s)\n", info.device_name, info.api_version >> 22,
               (info.api_version >> 12) & 0x3FFu, info.device_type, info.loader_path);
        memset(g_max_err, 0, sizeof(g_max_err));
        p10_kernel_suite(BK_LIVE);
        printf("[INFO] live max_abs_err embed=%.3g q4_g32=%.3g sdpa=%.3g\n", g_max_err[0], g_max_err[1], g_max_err[2]);
        p10_live_jobs();
        p10_live_api();
        CHECK(rt_vulkan_active_handles(g_ctx) == 0, "active_handles == 0 after full release");
        CHECK(rt_vulkan_info(g_ctx, &info) == RT_VULKAN_OK && info.live_bytes == 0 && info.dispatches > 0, "live_bytes == 0");
        rt_vulkan_destroy(g_ctx);
        g_ctx = NULL;
        printf("P10_VULKAN_LIVE_PASSED_CANDIDATE\n");
    } else {
        CHECK(st == RT_VULKAN_ERR_UNAVAILABLE && g_ctx == NULL, "init failure must be UNAVAILABLE with NULL ctx (%d)", (int)st);
        printf("[SKIP] live Vulkan GPU: %s (P10_VULKAN_SKIP_NO_DEVICE)\n", err);
        if (require_live) CHECK(false, "--require-live given but no Vulkan device");
    }
    for (int k = 0; k < RT_SPV_KERNEL_COUNT; ++k) rt_spv_module_free(&g_mod[k]);
    printf("checks=%d failures=%d\n", g_checks, g_failures);
    if (g_failures == 0) printf("P10_VULKAN_LLM_DRIVER_PASSED\n");
    return g_failures == 0 ? 0 : 1;
}
