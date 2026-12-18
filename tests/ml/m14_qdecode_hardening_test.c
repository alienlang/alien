/* tests/ml/m14_qdecode_hardening_test.c -- white-box regressions for ext/ml/rt_qdecode.h.
 *
 * Built by tests/ml/m14_qdecode_hardening_test.aln with
 *   cc -std=c11 -O1 -g -march=native -Iext/ml -fsanitize=address,undefined,float-cast-overflow
 *      -fno-sanitize-recover=all tests/ml/m14_qdecode_hardening_test.c -o T -pthread -ldl -lm
 * so any undefined behavior aborts, and run with FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO trapping:
 *   1. scale-zero: activation quantization of blocks whose fp16 scale rounds to zero (amax down to
 *      subnormals, where 127 / amax overflows) stores q = 0, d = 0, corr = 0 on every compiled tier, and a
 *      block just above the boundary quantizes normally and identically;
 *   2. reference / fp16-inf: the QD_QUANTIZE reference quantizer never overflows 1 / d (zero quants under a
 *      zero scale), and both quantizers reject a scale that would be an fp16 infinity;
 *   3. nonfinite: quiet / signaling NaN and Inf rows are rejected without raising FE_INVALID;
 *   4. rne: rt_qd_rne saturates instead of shifting or negating out of range;
 *   5. extent: QD_PACK_W / QD_PACK_S / QD_QUANTIZE / QGEMM / QGATHER with extents near INT64_MAX fail
 *      cleanly and publish nothing.
 * Prints M14_QD_HARDEN_C_OK on success. */
#define main m14_qd_hardening_daemon_main
#include "alien_ml_rt.c"
#undef main
#include <fenv.h>

static int failures;
static char code[64], message[256];

#define CHECK(expr) do { if (!(expr)) { \
    fprintf(stderr, "FAIL line %d: %s (%s: %s)\n", __LINE__, #expr, code, message); ++failures; \
} } while (0)

/* The float with IEEE bits u (no arithmetic, so a signaling NaN stays quiet). */
static float fbits(uint32_t u) {
    float f;
    memcpy(&f, &u, 4);
    return f;
}

/* Fills the tiers this build compiled, scalar first; returns their count. */
static int compiled_tiers(RtQdTier *out) {
    int n = 0;
    out[n++] = RT_QD_TIER_SCALAR;
    if (RT_QD_HAVE_AVX2) out[n++] = RT_QD_TIER_AVX2;
    if (RT_QD_HAVE_VNNI512) out[n++] = RT_QD_TIER_VNNI512;
    return n;
}

/* Five activation blocks: tiny normals (127 / amax overflows), subnormals only, the exact fp16 tie that
 * rounds the scale to zero, the first amax with a nonzero scale, and ordinary values. */
static void fill_scale_edges(float *x) {
    for (int j = 0; j < 160; ++j) x[j] = 0.0f;
    x[0] = 1e-37f; x[1] = -2e-38f; x[5] = FLT_MIN; x[7] = fbits(0x00000001u);
    x[32] = fbits(0x00400000u); x[40] = -fbits(0x00000003u);
    x[64] = ldexpf(127.0f, -25); x[65] = -1e-6f;
    x[96] = ldexpf(128.0f, -25); x[97] = -ldexpf(64.0f, -25); x[127] = ldexpf(1.0f, -25);
    for (int j = 128; j < 160; ++j) x[j] = (float)(j - 144) * 0.37f;
}

/* Finding HIGH-1: activation quantization at the edge scales, identical on every tier. */
static void scale_zero_cases(void) {
    float x[160];
    RtQdTier ts[3];
    int nt = compiled_tiers(ts);
    int8_t q0[160];
    float d0[5];
    int32_t c0[5];
    fill_scale_edges(x);
    for (int t = 0; t < nt; ++t) {
        int8_t q[160];
        float d[5];
        int32_t c[5];
        memset(q, 0x55, sizeof(q));
        CHECK(rt_qd_quant_row(x, 5, 128, q, d, c, ts[t]));
        for (int b = 0; b < 3; ++b) {
            CHECK(d[b] == 0.0f && c[b] == 0);
            for (int j = 0; j < 32; ++j) CHECK(q[32 * b + j] == 0);
        }
        CHECK(d[3] == ldexpf(1.0f, -24) && q[96] == 127 && q[97] == -64 && q[127] == 1);
        CHECK(d[4] > 0.0f);
        if (t == 0) {
            memcpy(q0, q, sizeof(q));
            memcpy(d0, d, sizeof(d));
            memcpy(c0, c, sizeof(c));
        } else {
            CHECK(memcmp(q0, q, sizeof(q)) == 0 && memcmp(d0, d, sizeof(d)) == 0 && memcmp(c0, c, sizeof(c)) == 0);
        }
    }
}

/* Finding MEDIUM-3: quiet / signaling NaN and Inf rows are rejected by both quantizers on every tier
 * without raising FE_INVALID. */
static void nonfinite_cases(void) {
    RtQdTier ts[3];
    int nt = compiled_tiers(ts);
    const uint32_t bad[] = {0x7FC00000u, 0x7FA00000u, 0xFFC00001u, 0xFF800001u, 0x7F800000u, 0xFF800000u};
    const int pos[] = {0, 17, 31, 47};
    int8_t q[64];
    float d[2];
    int32_t c[2];
    uint8_t raw[68];
    for (int i = 0; i < 6; ++i)
        for (int p = 0; p < 4; ++p) {
            float y[64];
            for (int j = 0; j < 64; ++j) y[j] = (float)(j % 7) - 3.0f;
            y[pos[p]] = fbits(bad[i]);
            for (int t = 0; t < nt; ++t) CHECK(!rt_qd_quant_row(y, 2, 128, q, d, c, ts[t]));
            CHECK(!rt_qd_quantize_row_ref(RT_QD_Q8_0, y, 2, raw));
            CHECK(!rt_qd_quantize_row_ref(RT_QD_Q4_0, y, 2, raw));
        }
}

/* Finding HIGH-1: a scale that would be an fp16 infinity is rejected by both quantizers. */
static void fp16_inf_cases(void) {
    RtQdTier ts[3];
    int nt = compiled_tiers(ts);
    float x[32];
    int8_t q[32];
    float d[1];
    int32_t c[1];
    uint8_t raw[34];
    for (int j = 0; j < 32; ++j) x[j] = 1e7f * (float)(j % 3);
    for (int t = 0; t < nt; ++t) CHECK(!rt_qd_quant_row(x, 1, 128, q, d, c, ts[t])); /* fp16(2e7 / 127) = inf */
    for (int j = 0; j < 32; ++j) x[j] = 1e7f;
    CHECK(!rt_qd_quantize_row_ref(RT_QD_Q8_0, x, 1, raw)); /* fp16(1e7 / 127) = inf */
    for (int j = 0; j < 32; ++j) x[j] = -6e5f;
    CHECK(!rt_qd_quantize_row_ref(RT_QD_Q4_0, x, 1, raw)); /* fp16(6e5 / 8) = inf */
}

/* Finding HIGH-1: the GGUF reference quantizer at tiny inputs, where ggml's 1 / d can overflow. */
static void reference_cases(void) {
    float x[32];
    uint8_t raw[34];
    memset(x, 0, sizeof(x));
    x[0] = 1e-37f; x[3] = -5e-38f; /* d = amax / 127 < 1 / FLT_MAX: 1 / d would overflow */
    CHECK(rt_qd_quantize_row_ref(RT_QD_Q8_0, x, 1, raw));
    for (int j = 0; j < 34; ++j) CHECK(raw[j] == 0);
    memset(x, 0, sizeof(x));
    x[2] = fbits(0x00000005u); /* subnormal: d = x / -8 underflows to a negative subnormal */
    CHECK(rt_qd_quantize_row_ref(RT_QD_Q4_0, x, 1, raw));
    CHECK((raw[0] | (raw[1] << 8) | 0x8000) == 0x8000);
    for (int j = 2; j < 18; ++j) CHECK(raw[j] == 0);
    memset(x, 0, sizeof(x));
    x[9] = 1e-37f; /* Q4 d = -1.25e-38: 1 / d stays finite, ordinary nibbles under a zero scale */
    CHECK(rt_qd_quantize_row_ref(RT_QD_Q4_0, x, 1, raw));
    CHECK((raw[0] | (raw[1] << 8) | 0x8000) == 0x8000 && raw[2 + 9] == 0x80 && raw[2] == 0x88);
}

/* Finding HIGH-1: round-half-even saturates out of range, ties go to even. */
static void rne_cases(void) {
    CHECK(rt_qd_rne(1e30f) == INT32_MAX && rt_qd_rne(-1e30f) == INT32_MIN);
    CHECK(rt_qd_rne(INFINITY) == INT32_MAX && rt_qd_rne(-INFINITY) == INT32_MIN);
    CHECK(rt_qd_rne(fbits(0x7FC00000u)) == INT32_MAX && rt_qd_rne(fbits(0xFFA00000u)) == INT32_MIN);
    CHECK(rt_qd_rne(2147483520.0f) == 2147483520 && rt_qd_rne(-2147483520.0f) == -2147483520);
    CHECK(rt_qd_rne(2.5f) == 2 && rt_qd_rne(3.5f) == 4 && rt_qd_rne(-2.5f) == -2 && rt_qd_rne(0.49999997f) == 0);
}

/* Allocates an n-element slot of dt, exiting on failure. */
static uint64_t allocate(RtState *st, RtDtype dt, int64_t n) {
    uint64_t h = 0;
    if (rt_alloc_slot(st, dt, n, &h, message, sizeof(message)) < 0) {
        fprintf(stderr, "alloc: %s\n", message);
        exit(2);
    }
    return h;
}

/* Finding HIGH-2: extents near INT64_MAX are rejected without signed overflow and publish nothing. */
static void extent_cases(RtState *st) {
    CHECK(rt_qd_alloc_panels(INT64_MAX) == 576460752303423488LL);
    CHECK(rt_qd_alloc_panels(0) == 0 && rt_qd_alloc_panels(1) == 2 && rt_qd_alloc_panels(17) == 2 &&
          rt_qd_alloc_panels(33) == 4);
    uint64_t hraw = allocate(st, DT_U8, 64), hsrc = allocate(st, DT_F32, 64), hidx = allocate(st, DT_I32, 1);
    const RtSlot *raw = rt_lookup_handle(st, hraw), *src = rt_lookup_handle(st, hsrc), *idx = rt_lookup_handle(st, hidx);
    int64_t before = st->active_handles;
    uint64_t out = 0;
    const int64_t big_k = INT64_MAX & ~(int64_t)31;
    CHECK(!rt_qd_op_pack(st, true, "ggml_q8_0", raw, INT64_MAX, 32, 0, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_pack(st, false, "ggml_q4_0", raw, INT64_MAX, 32, 0, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_pack(st, true, "ggml_q8_0", raw, 1, big_k, 0, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_quantize(st, "ggml_q8_0", src, 1, big_k, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_quantize(st, "ggml_q4_0", src, INT64_MAX, 32, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_qgemm(st, "ggml_q8_0", src, raw, raw, 2, INT64_MAX, 32, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_qgemm(st, "ggml_q4_0", src, raw, raw, 2, 16, big_k, &out, code, message, sizeof(message)));
    CHECK(!rt_qd_op_gather(st, "ggml_q8_0", raw, raw, idx, INT64_MAX, 32, &out, code, message, sizeof(message)));
    CHECK(st->active_handles == before);
    rt_free_slot_idx(st, rt_handle_slot(hraw));
    rt_free_slot_idx(st, rt_handle_slot(hsrc));
    rt_free_slot_idx(st, rt_handle_slot(hidx));
}

/* Native hardening regressions for rt_cuda_flux.h, rt_cuda_video_dit.h, rt_cuda_llama3_tp4.h,
 * rt_cuda_kernels.h, rt_cuda_sampling.h, and rt_dist_oneshot.h. */
static void native_hardening_cases(void) {
    uint8_t rgb12[12] = {255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 0};
    size_t out_len = 0;

    /* 1. rt_flx_png_encode: NULL, zero dims, 32-bit 3*w+1 wrap, and IDAT > 2^31-1 rejected; valid 2x2 succeeds. */
    CHECK(rt_flx_png_encode(NULL, 2u, 2u, &out_len) == NULL);
    CHECK(rt_flx_png_encode(rgb12, 2u, 2u, NULL) == NULL);
    CHECK(rt_flx_png_encode(rgb12, 0u, 2u, &out_len) == NULL);
    CHECK(rt_flx_png_encode(rgb12, 2u, 0u, &out_len) == NULL);
    CHECK(rt_flx_png_encode(rgb12, 0x55555556u, 1u, &out_len) == NULL);
    CHECK(rt_flx_png_encode(rgb12, 0x55555555u, 1u, &out_len) == NULL);
    CHECK(rt_flx_png_encode(rgb12, 32768u, 32768u, &out_len) == NULL);
    uint8_t *png = rt_flx_png_encode(rgb12, 2u, 2u, &out_len);
    CHECK(png != NULL && out_len > 33u && png[0] == 0x89u && png[1] == 'P' && png[2] == 'N' && png[3] == 'G');
    free(png);

    /* 2. rt_vd_gif_encode: NULL, zero dims (no 1B OOB read on idx[0]), >65535 dims, and overflow rejected. */
    CHECK(rt_vd_gif_encode(NULL, 1u, 2u, 2u, 10u, &out_len) == NULL);
    CHECK(rt_vd_gif_encode(rgb12, 1u, 2u, 2u, 10u, NULL) == NULL);
    CHECK(rt_vd_gif_encode(rgb12, 0u, 2u, 2u, 10u, &out_len) == NULL);
    CHECK(rt_vd_gif_encode(rgb12, 1u, 0u, 2u, 10u, &out_len) == NULL);
    CHECK(rt_vd_gif_encode(rgb12, 1u, 2u, 0u, 10u, &out_len) == NULL);
    CHECK(rt_vd_gif_encode(rgb12, 1u, 65536u, 1u, 10u, &out_len) == NULL);
    CHECK(rt_vd_gif_encode(rgb12, 1u, 1u, 65536u, 10u, &out_len) == NULL);
    uint8_t *gif = rt_vd_gif_encode(rgb12, 1u, 2u, 2u, 10u, &out_len);
    CHECK(gif != NULL && out_len > 20u && memcmp(gif, "GIF89a", 6) == 0 && gif[out_len - 1u] == 0x3Bu);
    free(gif);

    /* 3. rt_llama3_conf_value & rt_sha256_file / rt_verify_cached_so: FIFO non-blocking reject, vsz=0, overlong key/comment. */
    const char *tmp_base = getenv("TMPDIR");
    if (!tmp_base || !*tmp_base) tmp_base = "/tmp";
    char dir_tmpl[256];
    snprintf(dir_tmpl, sizeof(dir_tmpl), "%s/m14_harden_XXXXXX", tmp_base);
    char *tdir = mkdtemp(dir_tmpl);
    CHECK(tdir != NULL);
    if (tdir) {
        char fpath[256], cpath[256];
        snprintf(fpath, sizeof(fpath), "%s/pipe.fifo", tdir);
        snprintf(cpath, sizeof(cpath), "%s/nccl.conf", tdir);
        CHECK(mkfifo(fpath, 0600) == 0);

        char val[32] = {0};
        CHECK(!rt_llama3_conf_value(fpath, "NCCL_SHM_DISABLE", val, sizeof(val)));
        CHECK(!rt_llama3_conf_value(tdir, "NCCL_SHM_DISABLE", val, sizeof(val)));
        CHECK(!rt_llama3_conf_value(NULL, "NCCL_SHM_DISABLE", val, sizeof(val)));

        char hex[65] = {0};
        CHECK(!rt_sha256_file(fpath, hex));
        CHECK(!rt_sha256_file(tdir, hex));
        CHECK(!rt_verify_cached_so(fpath, fpath));

        FILE *cf = fopen(cpath, "w");
        CHECK(cf != NULL);
        if (cf) {
            /* Long comment (> 1024 B) containing KEY=999 must not spoof a real line; real line follows. */
            fputc('#', cf);
            for (int i = 0; i < 1040; ++i) fputc('x', cf);
            fprintf(cf, "NCCL_SHM_DISABLE=999\nNCCL_SHM_DISABLE=1\r\n");
            fclose(cf);
        }
        CHECK(!rt_llama3_conf_value(cpath, "NCCL_SHM_DISABLE", val, 0u));
        CHECK(!rt_llama3_conf_value(cpath, "NCCL_SHM_DISABLE", NULL, sizeof(val)));
        char huge_key[1040];
        memset(huge_key, 'A', sizeof(huge_key) - 1u);
        huge_key[sizeof(huge_key) - 1u] = '\0';
        CHECK(!rt_llama3_conf_value(cpath, huge_key, val, sizeof(val)));
        CHECK(rt_llama3_conf_value(cpath, "NCCL_SHM_DISABLE", val, sizeof(val)) && strcmp(val, "1") == 0);

        unlink(fpath);
        unlink(cpath);
        rmdir(tdir);
    }

    /* 4. rt_smp_grave_reserve: rejects signed int overflow cleanly without UB. */
    {
        RtCudaSamplingCtx cx;
        memset(&cx, 0, sizeof(cx));
        cx.n_grave = INT_MAX;
        cx.cap_grave = INT_MAX;
        CHECK(!rt_smp_grave_reserve(&cx, 1));
        cx.n_grave = INT_MAX - 1;
        cx.cap_grave = INT_MAX - 1;
        CHECK(!rt_smp_grave_reserve(&cx, 2));
        cx.n_grave = 0;
        cx.cap_grave = 0;
        CHECK(rt_smp_grave_reserve(&cx, 2) && cx.cap_grave >= 2 && cx.grave != NULL && cx.grave_uses != NULL);
        free(cx.grave);
        free(cx.grave_uses);
    }

    /* 5. rt_os_open (host SHM): rejects embedded '/' traversal and non-0600 SHM mode. */
    {
        RtOsChan oc;
        RtOsRec recs[2];
        memset(&oc, 0, sizeof(oc));
        memset(recs, 0, sizeof(recs));
        oc.W = 2;
        oc.shm_bytes = 4096u;
        snprintf(recs[0].shm_name, sizeof(recs[0].shm_name), "/bad/traversal");
        CHECK(!rt_os_open(&oc, RT_OS_T_HOST, recs, 1));
        char sname[64];
        snprintf(sname, sizeof(sname), "/alien-r667-mode-%d", (int)getpid());
        shm_unlink(sname);
        int sfd = shm_open(sname, O_RDWR | O_CREAT | O_EXCL, 0600);
        if (sfd >= 0) {
            bool prep = ftruncate(sfd, 4096) == 0 && fchmod(sfd, 0644) == 0;
            close(sfd);
            if (prep) {
                snprintf(recs[0].shm_name, sizeof(recs[0].shm_name), "%s", sname);
                CHECK(!rt_os_open(&oc, RT_OS_T_HOST, recs, 1));
            }
            shm_unlink(sname);
        }
    }

    /* 6. rt_dcn_grave_reserve: rejects negative/overflowing counts and cap doubling UB cleanly. */
    {
        RtDcnProdCtx dcx;
        memset(&dcx, 0, sizeof(dcx));
        CHECK(!rt_dcn_grave_reserve(NULL, 1));
        CHECK(!rt_dcn_grave_reserve(&dcx, -1));
        CHECK(rt_dcn_grave_reserve(&dcx, 0));
        dcx.n_grave = INT_MAX;
        dcx.cap_grave = INT_MAX;
        CHECK(!rt_dcn_grave_reserve(&dcx, 1));
        dcx.n_grave = INT_MAX / 2 + 1;
        dcx.cap_grave = INT_MAX / 2 + 1;
        CHECK(!rt_dcn_grave_reserve(&dcx, INT_MAX / 2 + 1));
        dcx.n_grave = 0;
        dcx.cap_grave = 0;
        CHECK(rt_dcn_grave_reserve(&dcx, 2) && dcx.cap_grave >= 2 && dcx.grave != NULL);
        free(dcx.grave);
    }

    /* 7. rt_dg_reserve_marks / rt_dg_null_marks: rejects uint32_t wrap and 0x80000000*2 -> 0 realloc UAF. */
    {
        RtDistGraph dg;
        memset(&dg, 0, sizeof(dg));
        dg.n_marks = UINT32_MAX - 1u;
        dg.cap_marks = UINT32_MAX;
        CHECK(!rt_dg_null_marks(&dg));
        dg.n_marks = 0x80000000u;
        dg.cap_marks = 0x80000000u;
        CHECK(!rt_dg_null_marks(&dg));
        memset(&dg, 0, sizeof(dg));
        CHECK(rt_dg_null_marks(&dg) && dg.n_marks == 2u && dg.cap_marks >= 2u && dg.marks != NULL && dg.coll_pg != NULL);
        free(dg.marks);
        free(dg.coll_pg);
    }

    /* 8. rt_cgp_add_site, rt_cgp_new_node, rt_cgraph_pin/add_ref/reserve_owned & rt_cg_alloc_log_note: no signed cap*2 UB. */
    {
        RtCgPatch cgp;
        memset(&cgp, 0, sizeof(cgp));
        cgp.n_sites = INT_MAX / 2 + 1;
        cgp.cap_sites = INT_MAX / 2 + 1;
        CHECK(!rt_cgp_add_site(&cgp, 0, 0u, 0, 0u));
        cgp.n_nodes = INT_MAX / 2 + 1;
        cgp.cap_nodes = INT_MAX / 2 + 1;
        CHECK(rt_cgp_new_node(&cgp, NULL, 0) == NULL);

        RtState *cst = calloc(1, sizeof(*cst));
        CHECK(cst != NULL);
        if (cst) {
            cst->cgraphs[1].n_pinned_pool = INT_MAX / 2 + 1;
            cst->cgraphs[1].cap_pinned_pool = INT_MAX / 2 + 1;
            CHECK(!rt_cgraph_pin(cst, 1, 0, 64u));
            cst->cgraphs[1].n_owned = INT_MAX / 2 + 1;
            cst->cgraphs[1].cap_owned = INT_MAX / 2 + 1;
            CHECK(!rt_cgraph_add_ref(cst, 1, 0));
            cst->cu.is_capturing = true;
            cst->cu.capturing_gid = 1;
            CHECK(!rt_cgraph_reserve_owned(cst));

            cst->cg_alloc_log.active = true;
            cst->cg_alloc_log.n = INT_MAX / 2 + 1;
            cst->cg_alloc_log.cap = INT_MAX / 2 + 1;
            rt_cg_alloc_log_note(cst, 0, 64u);
            CHECK(cst->cg_alloc_log.overflow);
            free(cst);
        }
    }

    /* 9. rt_st_json_str & rt_st_appendf: reject size_t overflow without infinite doubling loop; valid escapes work. */
    {
        char *jbuf = NULL;
        size_t jlen = 0, jcap = 0;
        CHECK(!rt_st_json_str(&jbuf, &jlen, &jcap, NULL, 1u));
        CHECK(!rt_st_json_str(&jbuf, &jlen, &jcap, "a", SIZE_MAX / 6u));
        jlen = SIZE_MAX - 2u;
        CHECK(!rt_st_json_str(&jbuf, &jlen, &jcap, "a", 1u));
        CHECK(!rt_st_appendf(&jbuf, &jlen, &jcap, "abc"));
        jlen = 0u;
        CHECK(rt_st_json_str(&jbuf, &jlen, &jcap, "a\"b\x01", 4u));
        CHECK(rt_st_appendf(&jbuf, &jlen, &jcap, ":1"));
        CHECK(jbuf != NULL && jlen == 14u && memcmp(jbuf, "\"a\\\"b\\u0001\":1", 14u) == 0);
        free(jbuf);
    }

    /* 10. rt_omni_parse_wav: rejects NULL/truncated/malformed inputs and handles odd trailing chunks without overflow. */
    {
        const unsigned char *wdata = NULL;
        uint64_t wns = 0;
        int wfmt = 0;
        uint32_t wrate = 0;
        CHECK(!rt_omni_parse_wav(NULL, 64u, &wdata, &wns, &wfmt, &wrate));
        unsigned char wav[55];
        memset(wav, 0, sizeof(wav));
        memcpy(wav + 0, "RIFF", 4);
        wav[4] = 47;
        memcpy(wav + 8, "WAVE", 4);
        memcpy(wav + 12, "JUNK", 4);
        wav[16] = 3; /* odd-sized chunk -> 1-byte pad */
        memcpy(wav + 24, "fmt ", 4);
        wav[28] = 16;
        wav[32] = 1; /* PCM */
        wav[34] = 1; /* mono */
        wav[36] = 0x80; wav[37] = 0x3E; /* 16000 Hz */
        wav[46] = 16; /* 16-bit */
        /* Truncated odd trailing chunk with no room for pad byte must return false cleanly. */
        memcpy(wav + 48, "JUNK", 4);
        wav[52] = 0;
        CHECK(!rt_omni_parse_wav(wav, 55u, &wdata, &wns, &wfmt, &wrate));
        /* Valid mono PCM16 WAV with 2 samples (4 bytes data). */
        unsigned char wav_ok[48];
        memset(wav_ok, 0, sizeof(wav_ok));
        memcpy(wav_ok + 0, "RIFF", 4);
        wav_ok[4] = 40;
        memcpy(wav_ok + 8, "WAVE", 4);
        memcpy(wav_ok + 12, "fmt ", 4);
        wav_ok[16] = 16;
        wav_ok[20] = 1;
        wav_ok[22] = 1;
        wav_ok[24] = 0x80; wav_ok[25] = 0x3E;
        wav_ok[34] = 16;
        memcpy(wav_ok + 36, "data", 4);
        wav_ok[40] = 4;
        CHECK(rt_omni_parse_wav(wav_ok, sizeof(wav_ok), &wdata, &wns, &wfmt, &wrate));
        CHECK(wdata == wav_ok + 44 && wns == 2u && wfmt == 1 && wrate == 16000u);
    }

    /* 11. rt_etbe_write_slot: confined path guard refuses overwriting a symlink or FIFO, allows regular file. */
    {
        char etmp[256];
        snprintf(etmp, sizeof(etmp), "%s/m14_etbe_XXXXXX", tmp_base);
        char *edir = mkdtemp(etmp);
        CHECK(edir != NULL);
        if (edir) {
            int dfd = open(edir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
            CHECK(dfd >= 0);
            if (dfd >= 0) {
                char lpath[256], rpath[256];
                snprintf(lpath, sizeof(lpath), "%s/sym.delta", edir);
                snprintf(rpath, sizeof(rpath), "%s/reg.delta", edir);
                CHECK(symlink("/etc/hosts", lpath) == 0);
                uint8_t pbuf[64];
                memset(pbuf, 0, sizeof(pbuf));
                RtEtbeDeltaSlot ds;
                memset(&ds, 0, sizeof(ds));
                ds.pref.dirfd = dfd;
                ds.pref.unsafe = false;
                ds.pref.in_session = false;
                snprintf(ds.pref.leaf, sizeof(ds.pref.leaf), "sym.delta");
                ds.max_dirty = 0;
                ds.D = 4;
                ds.elem_bytes = 4;
                ds.pinned_buf = pbuf;
                ds.pinned_cap = sizeof(pbuf);
                char eerr[128] = {0};
                CHECK(!rt_etbe_write_slot(&ds, eerr, sizeof(eerr)));
                struct stat lsb;
                CHECK(lstat(lpath, &lsb) == 0 && S_ISLNK(lsb.st_mode));
                snprintf(ds.pref.leaf, sizeof(ds.pref.leaf), "reg.delta");
                CHECK(rt_etbe_write_slot(&ds, eerr, sizeof(eerr)));
                CHECK(lstat(rpath, &lsb) == 0 && S_ISREG(lsb.st_mode));
                close(dfd);
                unlink(lpath);
                unlink(rpath);
            }
            rmdir(edir);
        }
    }
}

/* Hardening regressions for CPU_LLAMA_SPEC_RUN, CPU_LLAMA_VERIFY_F32, CPU_QD_PACK_FILE, and
 * rt_qd_match_llama_plan: V-pool geometry, overflow, eps/scale, aliased KV pages, SIGBUS truncation,
 * atomic sc_slot preservation on NON_FINITE, and interior tie-priority mutation fallback. */
static void spec_qdecode_hardening_cases(RtState *st) {
    char msg[160] = {0};
    uint64_t out = 0;

    /* Helper: allocate one minimal valid 1-layer d=32 ff=32 nh=1 nk=1 hd=32 v=4 n_pos=8 bs=4 context. */
    const int64_t nl = 1, d = 32, ff = 32, nh = 1, nk = 1, hd = 32, v = 4, n_pos = 8, width = 2, bs = 4;
    uint64_t h_emb = 0, h_norm = 0, h_w32 = 0, h_cos = 0, h_sin = 0, h_q4w = 0, h_q4s = 0;
    CHECK(rt_alloc_slot_ex(st, DT_F32, v * d, false, &h_emb, msg, sizeof(msg)) >= 0);
    CHECK(rt_alloc_slot_ex(st, DT_F32, d, false, &h_norm, msg, sizeof(msg)) >= 0);
    CHECK(rt_alloc_slot_ex(st, DT_F32, d * d, false, &h_w32, msg, sizeof(msg)) >= 0);
    CHECK(rt_alloc_slot_ex(st, DT_F64, n_pos * hd, false, &h_cos, msg, sizeof(msg)) >= 0);
    CHECK(rt_alloc_slot_ex(st, DT_F64, n_pos * hd, false, &h_sin, msg, sizeof(msg)) >= 0);
    CHECK(rt_alloc_slot_ex(st, DT_U8, d * (d / 2), false, &h_q4w, msg, sizeof(msg)) >= 0);
    CHECK(rt_alloc_slot_ex(st, DT_F32, d * (d / 32), false, &h_q4s, msg, sizeof(msg)) >= 0);
    int64_t kv_nel = 4 * nk * bs * hd;
    uint64_t h_dk = 0, h_dv_ok = 0, h_dv_bad = 0, h_tk = 0, h_tv = 0;
    int s_dk = rt_alloc_slot_ex(st, DT_F32, kv_nel, false, &h_dk, msg, sizeof(msg));
    int s_dvo = rt_alloc_slot_ex(st, DT_F32, kv_nel, false, &h_dv_ok, msg, sizeof(msg));
    int s_dvb = rt_alloc_slot_ex(st, DT_F32, kv_nel, false, &h_dv_bad, msg, sizeof(msg));
    int s_tk = rt_alloc_slot_ex(st, DT_F32, kv_nel, false, &h_tk, msg, sizeof(msg));
    int s_tv = rt_alloc_slot_ex(st, DT_F32, kv_nel, false, &h_tv, msg, sizeof(msg));
    CHECK(s_dk >= 0 && s_dvo >= 0 && s_dvb >= 0 && s_tk >= 0 && s_tv >= 0);
    KvPoolMeta good_km = { .num_blocks = 4, .n_kv_heads = nk, .block_size = bs, .head_dim = hd };
    KvPoolMeta bad_km = { .num_blocks = 4, .n_kv_heads = nk, .block_size = bs, .head_dim = hd / 2 };
    st->slots[s_dk].is_kv_pool = true; st->slots[s_dk].kv_meta = good_km;
    st->slots[s_dvo].is_kv_pool = true; st->slots[s_dvo].kv_meta = good_km;
    st->slots[s_dvb].is_kv_pool = true; st->slots[s_dvb].kv_meta = bad_km;
    st->slots[s_tk].is_kv_pool = true; st->slots[s_tk].kv_meta = good_km;
    st->slots[s_tv].is_kv_pool = true; st->slots[s_tv].kv_meta = good_km;

    uint32_t u_eps = 0, u_sc = 0, u_neg = 0, u_nan = 0, u_zero = 0;
    float f_eps = 1e-5f, f_sc = 0.1767767f, f_neg = -1.0f, f_nan = NAN, f_zero = 0.0f;
    memcpy(&u_eps, &f_eps, 4); memcpy(&u_sc, &f_sc, 4);
    memcpy(&u_neg, &f_neg, 4); memcpy(&u_nan, &f_nan, 4); memcpy(&u_zero, &f_zero, 4);

    /* 1. CPU_LLAMA_VERIFY_F32: overflow geometry & aliased writable KV pages rejected before mutation. */
    uint64_t h_vd = 0, h_vm = 0, h_vk = 0;
    int s_vd = rt_alloc_slot_ex(st, DT_I64, 17 + 9 * nl, false, &h_vd, msg, sizeof(msg));
    int s_vm = rt_alloc_slot_ex(st, DT_I32, 4 * 2 + width, false, &h_vm, msg, sizeof(msg));
    int s_vk = rt_alloc_slot_ex(st, DT_I64, 2 * nl, false, &h_vk, msg, sizeof(msg));
    CHECK(s_vd >= 0 && s_vm >= 0 && s_vk >= 0);
    int64_t *VD = (int64_t *)st->slots[s_vd].host_ptr;
    int32_t *VM = (int32_t *)st->slots[s_vm].host_ptr;
    int64_t *VK = (int64_t *)st->slots[s_vk].host_ptr;
    VK[0] = (int64_t)h_tk; VK[1] = (int64_t)h_tv;
    int64_t vd_good[26] = { nl, d, ff, nh, nk, hd, v, n_pos, width, bs, (int64_t)u_eps, (int64_t)u_sc,
                            (int64_t)h_emb, (int64_t)h_norm, (int64_t)h_emb, (int64_t)h_cos, (int64_t)h_sin,
                            (int64_t)h_norm, (int64_t)h_w32, (int64_t)h_w32, (int64_t)h_w32, (int64_t)h_w32,
                            (int64_t)h_norm, (int64_t)h_w32, (int64_t)h_w32, (int64_t)h_w32 };
    memcpy(VD, vd_good, sizeof(vd_good));
    /* Overflowing n_pos * hd rejected. */
    VD[7] = INT64_MAX / 4;
    CHECK(!rt_op_llama_verify_f32(st, &st->slots[s_vd], &st->slots[s_vm], &st->slots[s_vk], 2, false, &out, code, msg, sizeof(msg)));
    memcpy(VD, vd_good, sizeof(vd_good));
    /* Writable page 1 aliasing prefix page 0 (pos0 = 3 -> writes pos 3 on bt[0]=0 and pos 4 on bt[1]=0). */
    VM[0] = 0; VM[1] = 1; VM[2] = 3; VM[3] = 4;
    VM[4] = 0; VM[5] = 3; VM[6] = 0; VM[7] = 0;
    VM[8] = 0; VM[9] = 0;
    CHECK(!rt_op_llama_verify_f32(st, &st->slots[s_vd], &st->slots[s_vm], &st->slots[s_vk], 2, false, &out, code, msg, sizeof(msg)));

    /* 2. CPU_LLAMA_SPEC_RUN: portable ggml_q8_0 draft (runs on BOTH portable & AVX-512 builds!):
     * V-pool geometry mismatch, negative/NaN eps & zero/neg scale, overflow, aliased bt, and matched-EOS KV commit! */
    uint64_t h_sd = 0, h_sm = 0, h_q8w = 0, h_q8s = 0;
    int64_t np_d = rt_qd_alloc_panels(d), pb_d = rt_qd_panel_block_bytes(RT_QD_Q8_0);
    int s_q8w = rt_alloc_slot_ex(st, DT_U8, np_d * (d / 32) * pb_d, false, &h_q8w, msg, sizeof(msg));
    int s_q8s = rt_alloc_slot_ex(st, DT_F16, np_d * (d / 32) * RT_QD_NR, false, &h_q8s, msg, sizeof(msg));
    int s_sd = rt_alloc_slot_ex(st, DT_I64, 36 + 29 * nl, false, &h_sd, msg, sizeof(msg));
    int s_sm = rt_alloc_slot_ex(st, DT_I32, 9 + 0 + 0 + 1 + width + width, false, &h_sm, msg, sizeof(msg));
    CHECK(s_q8w >= 0 && s_q8s >= 0 && s_sd >= 0 && s_sm >= 0);
    memset(st->slots[s_q8w].host_ptr, 0, st->slots[s_q8w].nbytes);
    memset(st->slots[s_q8s].host_ptr, 0, st->slots[s_q8s].nbytes);
    RtSlot *sl_emb = rt_lookup_handle(st, h_emb), *sl_norm = rt_lookup_handle(st, h_norm);
    RtSlot *sl_w32 = rt_lookup_handle(st, h_w32), *sl_cos = rt_lookup_handle(st, h_cos), *sl_sin = rt_lookup_handle(st, h_sin);
    CHECK(sl_emb && sl_norm && sl_w32 && sl_cos && sl_sin);
    memset(sl_emb->host_ptr, 0, sl_emb->nbytes);
    memset(sl_w32->host_ptr, 0, sl_w32->nbytes);
    memset(sl_cos->host_ptr, 0, sl_cos->nbytes);
    memset(sl_sin->host_ptr, 0, sl_sin->nbytes);
    float *nrmp = (float *)sl_norm->host_ptr;
    for (int64_t i = 0; i < d; ++i) nrmp[i] = 1.0f;
    int64_t *SD = (int64_t *)st->slots[s_sd].host_ptr;
    int32_t *SM = (int32_t *)st->slots[s_sm].host_ptr;
    int64_t sd_base[65] = {
        /* DD (35): header(19) + layer0(16), mode=1 (ggml_q8_0, supported on every CPU ISA) */
        nl, d, ff, nh, nk, hd, v, n_pos, width, bs, (int64_t)u_eps, (int64_t)u_sc, 1,
        (int64_t)h_emb, (int64_t)h_norm, (int64_t)h_emb, 0, (int64_t)h_cos, (int64_t)h_sin,
        (int64_t)h_norm, (int64_t)h_q8w, (int64_t)h_q8s, (int64_t)h_q8w, (int64_t)h_q8s,
        (int64_t)h_q8w, (int64_t)h_q8s, (int64_t)h_q8w, (int64_t)h_q8s, (int64_t)h_norm,
        (int64_t)h_q8w, (int64_t)h_q8s, (int64_t)h_q8w, (int64_t)h_q8s, (int64_t)h_q8w, (int64_t)h_q8s,
        /* TD (26): header(17) + layer0(9) */
        nl, d, ff, nh, nk, hd, v, n_pos, width, bs, (int64_t)u_eps, (int64_t)u_sc,
        (int64_t)h_emb, (int64_t)h_norm, (int64_t)h_emb, (int64_t)h_cos, (int64_t)h_sin,
        (int64_t)h_norm, (int64_t)h_w32, (int64_t)h_w32, (int64_t)h_w32, (int64_t)h_w32,
        (int64_t)h_norm, (int64_t)h_w32, (int64_t)h_w32, (int64_t)h_w32,
        /* d_kv(2), t_kv(2) */
        (int64_t)h_dk, (int64_t)h_dv_bad, (int64_t)h_tk, (int64_t)h_tv
    };
    /* pending=1, base_pos=0, d_base=0, d_plen=0, t_base=0, t_plen=0, d_w=2, t_w=2, n_eos=1, eos=[0], d_bt=[0,1], t_bt=[0,1] */
    int32_t sm_good[14] = { 1, 0, 0, 0, 0, 0, (int32_t)width, (int32_t)width, 1, 0, 0, 1, 0, 1 };
    memcpy(SD, sd_base, sizeof(sd_base));
    memcpy(SM, sm_good, sizeof(sm_good));
    /* V-pool head_dim mismatch rejected. */
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)));
    CHECK(strcmp(code, "BAD_HANDLE") == 0);
    /* Fix V-pool; test negative/NaN eps and zero/negative attn_scale rejected. */
    sd_base[62] = (int64_t)h_dv_ok;
    memcpy(SD, sd_base, sizeof(sd_base));
    SD[10] = (int64_t)u_neg;
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)) && strcmp(code, "BAD_ARGS") == 0);
    SD[10] = (int64_t)u_nan;
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)) && strcmp(code, "BAD_ARGS") == 0);
    SD[10] = (int64_t)u_eps; SD[11] = (int64_t)u_zero;
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)) && strcmp(code, "BAD_ARGS") == 0);
    SD[11] = (int64_t)u_sc; SD[35 + 10] = (int64_t)u_neg;
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)) && strcmp(code, "BAD_ARGS") == 0);
    SD[35 + 10] = (int64_t)u_eps; SD[35 + 11] = (int64_t)u_neg;
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)) && strcmp(code, "BAD_ARGS") == 0);
    /* Overflowing d_npos * hd rejected before rt_qd_scratch. */
    memcpy(SD, sd_base, sizeof(sd_base));
    SD[7] = INT64_MAX / 4;
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)));
    /* Aliased draft physical pages (bt = [0, 0] with max_pos = 0 + 6 - 2 = 4 spanning pages 0..1) rejected. */
    memcpy(SD, sd_base, sizeof(sd_base));
    SM[10] = 0; SM[11] = 0;
    CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 6, &out, code, msg, sizeof(msg)) && strcmp(code, "BAD_ARGS") == 0);
    /* Matched-EOS KV commit test: zero weights emit token 0 (EOS) matching draft props[0]=0 -> [1, 0],
     * d_kv_committed == 1 and t_kv_committed == 1 (matched EOS output is NEVER committed as a KV row!). */
    memcpy(SD, sd_base, sizeof(sd_base));
    memcpy(SM, sm_good, sizeof(sm_good));
    out = 0;
    CHECK(rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)));
    if (out) {
        const RtSlot *os = rt_lookup_handle(st, out);
        CHECK(os && os->dtype == DT_I64 && os->numel == 10);
        if (os && os->numel == 10) {
            const int64_t *ov = (const int64_t *)os->host_ptr;
            CHECK(ov[0] == 0 && ov[1] == 2 && ov[5] == 1 && ov[6] == 1 && ov[7] == 1 && ov[8] == 1 && ov[9] == 0);
        }
        rt_free_slot_idx(st, rt_handle_slot(out));
    }
    /* FP32 probe sum overflow parity: logits overflowing in float32 (1e38f * v) must produce NAN probes. */
    {
        float *ep = (float *)sl_emb->host_ptr;
        for (int64_t i = 0; i < d; ++i) ep[i] = 1.0f;
        for (int64_t r = 1; r < v; ++r) for (int64_t i = 0; i < d; ++i) ep[r * d + i] = 2.0e38f / (float)d;
        memcpy(VD, vd_good, sizeof(vd_good));
        VM[0] = 0; VM[1] = 0; VM[2] = 0; VM[3] = 1;
        VM[4] = 0; VM[5] = 0; VM[6] = 0; VM[7] = 1;
        VM[8] = 0; VM[9] = 1;
        out = 0;
        CHECK(rt_op_llama_verify_f32(st, &st->slots[s_vd], &st->slots[s_vm], &st->slots[s_vk], 2, false, &out, code, msg, sizeof(msg)));
        if (out) {
            const RtSlot *ps = rt_lookup_handle(st, out);
            CHECK(ps && ps->numel == 4 && isnan(((const float *)ps->host_ptr)[0]) && isnan(((const float *)ps->host_ptr)[1]));
            rt_free_slot_idx(st, rt_handle_slot(out));
        }
        memset(sl_emb->host_ptr, 0, sl_emb->nbytes);
    }
    /* Raw max_new == 1 && base_pos == 0 succeeds cleanly without touching KV. */
    {
        memcpy(SD, sd_base, sizeof(sd_base));
        memcpy(SM, sm_good, sizeof(sm_good));
        out = 0;
        CHECK(rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 1, &out, code, msg, sizeof(msg)));
        if (out) {
            const RtSlot *os = rt_lookup_handle(st, out);
            CHECK(os && os->dtype == DT_I64 && os->numel == 9);
            if (os && os->numel == 9) {
                const int64_t *ov = (const int64_t *)os->host_ptr;
                CHECK(ov[0] == 0 && ov[1] == 1 && ov[6] == 0 && ov[7] == 0 && ov[8] == 1);
            }
            rt_free_slot_idx(st, rt_handle_slot(out));
        }
    }
    /* Target-only k_draft == 0 (d_mode == 0, d_plen == 0): exact token parity, zero draft KV writes,
     * and fail-closed rejection on d_mode != 0 or d_plen > 0. */
    {
        /* Reference k_draft = 2 run for 4 tokens from pending=1, base_pos=0. */
        int64_t ref_toks[4] = { -1, -1, -1, -1 };
        memcpy(SD, sd_base, sizeof(sd_base));
        int32_t sm_k0_ref[14] = { 1, 0, 0, 0, 0, 0, (int32_t)width, (int32_t)width, 1, 9, 0, 1, 0, 1 };
        memcpy(SM, sm_k0_ref, sizeof(sm_k0_ref));
        out = 0;
        CHECK(rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)));
        if (out) {
            const RtSlot *os = rt_lookup_handle(st, out);
            CHECK(os && os->dtype == DT_I64 && os->numel == 12 && ((const int64_t *)os->host_ptr)[0] == 0);
            if (os && os->numel == 12) memcpy(ref_toks, (const int64_t *)os->host_ptr + 8, sizeof(ref_toks));
            rt_free_slot_idx(st, rt_handle_slot(out));
        }

        /* Valid k_draft == 0 with zeroed draft handles and d_mode == 0. */
        int64_t sd_k0[65];
        memcpy(sd_k0, sd_base, sizeof(sd_base));
        sd_k0[12] = 0; /* d_mode = 0 */
        for (int zi = 13; zi < 35; ++zi) sd_k0[zi] = 0; /* zero all draft handles */
        sd_k0[61] = 0; sd_k0[62] = 0; /* zero draft KV handles */
        memcpy(SD, sd_k0, sizeof(sd_k0));
        memcpy(SM, sm_k0_ref, sizeof(sm_k0_ref));
        out = 0;
        CHECK(rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 0, 4, &out, code, msg, sizeof(msg)));
        if (out) {
            const RtSlot *os = rt_lookup_handle(st, out);
            CHECK(os && os->dtype == DT_I64 && os->numel == 12);
            if (os && os->numel == 12) {
                const int64_t *ov = (const int64_t *)os->host_ptr;
                CHECK(ov[0] == 0 && ov[1] == 4 && ov[2] == 0 && ov[3] == 0 && ov[4] == 3 && ov[6] == 0 && ov[7] == 3);
                CHECK(memcmp(ov + 8, ref_toks, sizeof(ref_toks)) == 0);
            }
            rt_free_slot_idx(st, rt_handle_slot(out));
        }

        /* Negative: k_draft == 0 with d_mode != 0 must fail closed. */
        memcpy(SD, sd_base, sizeof(sd_base)); /* d_mode == 2 */
        CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_sm], 0, 4, &out, code, msg, sizeof(msg)));

        /* Negative: k_draft == 0 with d_plen > 0 must fail closed. */
        memcpy(SD, sd_k0, sizeof(sd_k0));
        int32_t sm_bad_dp[15] = { 1, 1, 0, 1, 1, 0, (int32_t)width, (int32_t)width, 1, 1, 9, 0, 1, 0, 1 };
        uint64_t h_smdp = 0;
        int s_smdp = rt_alloc_slot_ex(st, DT_I32, 15, false, &h_smdp, msg, sizeof(msg));
        CHECK(s_smdp >= 0);
        if (s_smdp >= 0) {
            memcpy(st->slots[s_smdp].host_ptr, sm_bad_dp, sizeof(sm_bad_dp));
            CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd], &st->slots[s_smdp], 0, 4, &out, code, msg, sizeof(msg)));
            rt_free_slot_idx(st, s_smdp);
        }
    }
    /* Exact 18-logit mixed-sign tail parity: logits[0]=2e38f, logits[16]=2e38f, logits[17]=-2e38f.
     * Exact rt_op_reduce_axis order reduces [0..15] -> 2e38f, adds [16] -> +Inf, adds [17] -> +Inf (non-finite!). */
    {
        float lg18[18];
        memset(lg18, 0, sizeof(lg18));
        lg18[0] = 2.0e38f; lg18[16] = 2.0e38f; lg18[17] = -2.0e38f;
        float bv = 0.0f, lsum = 0.0f;
        int64_t bi = -1;
        bool bad = false;
        rt_qd_exact_f32_probe(lg18, 18, &bv, &bi, &lsum, &bad);
        CHECK(!isfinite(lsum));

        const int64_t v18 = 18;
        uint64_t h_emb18 = 0, h_lm18 = 0, h_vd18 = 0, h_sd18 = 0;
        int s_emb18 = rt_alloc_slot_ex(st, DT_F32, v18 * d, false, &h_emb18, msg, sizeof(msg));
        int s_lm18 = rt_alloc_slot_ex(st, DT_F32, v18 * d, false, &h_lm18, msg, sizeof(msg));
        int s_vd18 = rt_alloc_slot_ex(st, DT_I64, 17 + 9 * nl, false, &h_vd18, msg, sizeof(msg));
        int s_sd18 = rt_alloc_slot_ex(st, DT_I64, 36 + 29 * nl, false, &h_sd18, msg, sizeof(msg));
        CHECK(s_emb18 >= 0 && s_lm18 >= 0 && s_vd18 >= 0 && s_sd18 >= 0);
        memset(st->slots[s_emb18].host_ptr, 0, st->slots[s_emb18].nbytes);
        memset(st->slots[s_lm18].host_ptr, 0, st->slots[s_lm18].nbytes);
        float *e18 = (float *)st->slots[s_emb18].host_ptr;
        float *l18 = (float *)st->slots[s_lm18].host_ptr;
        for (int64_t r = 0; r < v18; ++r) e18[r * d] = 1.0f; /* rmsnorm(x) -> sqrt(d) in col 0, 0 elsewhere */
        float inv_sq = 1.0f / sqrtf((float)d);
        l18[0 * d] = 2.0e38f * inv_sq;
        l18[16 * d] = 2.0e38f * inv_sq;
        l18[17 * d] = -2.0e38f * inv_sq;

        /* Verify CPU_LLAMA_VERIFY_F32 produces NAN probes on the 18-logit mixed-sign tail! */
        int64_t *VD18 = (int64_t *)st->slots[s_vd18].host_ptr;
        memcpy(VD18, vd_good, sizeof(vd_good));
        VD18[6] = v18; VD18[12] = (int64_t)h_emb18; VD18[14] = (int64_t)h_lm18;
        VM[0] = 0; VM[1] = 1; VM[2] = 0; VM[3] = 1;
        VM[4] = 0; VM[5] = 0; VM[6] = 0; VM[7] = 1;
        VM[8] = 0; VM[9] = 1;
        out = 0;
        CHECK(rt_op_llama_verify_f32(st, &st->slots[s_vd18], &st->slots[s_vm], &st->slots[s_vk], 2, false, &out, code, msg, sizeof(msg)));
        if (out) {
            const RtSlot *ps = rt_lookup_handle(st, out);
            CHECK(ps && ps->numel == 4 && isnan(((const float *)ps->host_ptr)[0]) && isnan(((const float *)ps->host_ptr)[1]));
            rt_free_slot_idx(st, rt_handle_slot(out));
        }

        /* Verify CPU_LLAMA_SPEC_RUN returns status==2 (non-finite target probe) on the 18-logit mixed-sign tail! */
        int64_t *SD18 = (int64_t *)st->slots[s_sd18].host_ptr;
        memcpy(SD18, sd_base, sizeof(sd_base));
        SD18[6] = v18; SD18[13] = (int64_t)h_emb18; SD18[15] = (int64_t)h_lm18;
        SD18[35 + 6] = v18; SD18[35 + 12] = (int64_t)h_emb18; SD18[35 + 14] = (int64_t)h_lm18;
        int32_t sm18[14] = { 1, 0, 0, 0, 0, 0, (int32_t)width, (int32_t)width, 1, 9, 0, 1, 0, 1 };
        memcpy(SM, sm18, sizeof(sm18));
        out = 0;
        CHECK(rt_op_llama_spec_run(st, &st->slots[s_sd18], &st->slots[s_sm], 2, 4, &out, code, msg, sizeof(msg)));
        if (out) {
            const RtSlot *os = rt_lookup_handle(st, out);
            CHECK(os && os->dtype == DT_I64 && os->numel == 8 && ((const int64_t *)os->host_ptr)[0] == 2);
            rt_free_slot_idx(st, rt_handle_slot(out));
        }

        /* Verify CPU_LLAMA_SPEC_RUN rejects multi-token target prefill (t_plen == 2) with BAD_SHAPE!
         * Note d_base == 2 == base_pos so d_base + d_plen == base_pos passes and rejection hits t_plen > 1. */
        int32_t sm_tp2[16] = { 0, 2, 2, 0, 0, 2, (int32_t)width, (int32_t)width, 1, 3, 4, 9, 0, 1, 0, 1 };
        uint64_t h_sm2 = 0;
        int s_sm2 = rt_alloc_slot(st, DT_I32, 16, &h_sm2, msg, sizeof(msg));
        CHECK(s_sm2 >= 0);
        if (s_sm2 >= 0) {
            memcpy(st->slots[s_sm2].host_ptr, sm_tp2, sizeof(sm_tp2));
            out = 0; code[0] = '\0';
            CHECK(!rt_op_llama_spec_run(st, &st->slots[s_sd18], &st->slots[s_sm2], 1, 2, &out, code, msg, sizeof(msg)));
            CHECK(strcmp(code, "BAD_SHAPE") == 0 && out == 0);
            rt_free_slot_idx(st, s_sm2);
        }

        /* Verify multi-threaded (nt=4) QDecode fast worker returns out_status==2 on the 18-logit mixed-sign tail! */
        RtQdLlamaSpec *qsp = (RtQdLlamaSpec *)calloc(1, sizeof(*qsp));
        CHECK(qsp != NULL);
        if (qsp) {
            qsp->n_layers = 1; qsp->d = d; qsp->ff = ff; qsp->nh = nh; qsp->nk = nk; qsp->hd = hd;
            qsp->kw = nk * hd; qsp->v = v18; qsp->n_pos = n_pos; qsp->width = width; qsp->bs = bs;
            qsp->invd = 1.0f / (float)d; qsp->eps = 1e-5f;
            qsp->emb_is_q = false; qsp->emb_fp = e18;
            qsp->final_norm_w = nrmp; qsp->lm_mode = 1; qsp->lm_fp = l18;
            qsp->cos_tab = (const double *)sl_cos->host_ptr; qsp->sin_tab = (const double *)sl_sin->host_ptr;
            RtQdLlamaLayer *ql = &qsp->layers[0];
            ql->norm1_w = nrmp; ql->norm2_w = nrmp;
            ql->fq = ql->fk = ql->fv = ql->fo = ql->fg = ql->fu = ql->fd = RT_QD_Q8_0;
            ql->qw_q = ql->qw_k = ql->qw_v = ql->qw_o = ql->qw_g = ql->qw_u = ql->qw_d = (const uint8_t *)st->slots[s_q8w].host_ptr;
            ql->sc_q = ql->sc_k = ql->sc_v = ql->sc_o = ql->sc_g = ql->sc_u = ql->sc_d = st->slots[s_q8s].host_ptr;
            ql->k_pool = (float *)rt_lookup_handle(st, h_tk)->host_ptr;
            ql->v_pool = (float *)rt_lookup_handle(st, h_tv)->host_ptr;
            ql->num_blocks = good_km.num_blocks; ql->attn_scale = f_sc;
            qsp->min_num_blocks = good_km.num_blocks;
            int32_t qmeta[6] = { 0, 0, 0, 0, 0, 1 };
            int64_t qout[2] = { -1, -1 };
            float qbuf_x[32], qbuf_h[32], qbuf_r[32], qbuf_q[32], qbuf_att[32], qbuf_k[32], qbuf_v[32], qbuf_mlp[32], qbuf_lg[18], qbuf_undo[64];
            int8_t qad[32], qaf[32]; float dad[4], daf[4]; int32_t cd[4], cf[4];
            RtQdFastCtx qctx;
            memset(&qctx, 0, sizeof(qctx));
            qctx.sp = qsp; qctx.tier = rt_qd_tier(); qctx.meta = qmeta; qctx.meta_width = 2; qctx.n_steps = 1;
            qctx.out_toks = qout; qctx.x = qbuf_x; qctx.h = qbuf_h; qctx.r = qbuf_r; qctx.q = qbuf_q;
            qctx.att = qbuf_att; qctx.k = qbuf_k; qctx.v = qbuf_v; qctx.mlp = qbuf_mlp; qctx.logits = qbuf_lg;
            qctx.qa_d = qad; qctx.da_d = dad; qctx.corr_d = cd; qctx.qa_ff = qaf; qctx.da_ff = daf; qctx.corr_ff = cf;
            qctx.kv_undo = qbuf_undo;
            atomic_init(&qctx.bar.arrived, 0); atomic_init(&qctx.bar.gen, 0u); atomic_init(&qctx.bar.waiters, 0u);
            atomic_init(&qctx.step_stop[0], false); atomic_init(&qctx.step_stop[1], false); atomic_init(&qctx.step_bad, false);
            rt_pool_init(&st->pool);
            rt_pool_run(&st->pool, 4, rt_qd_llama_fast_worker, &qctx);
            CHECK(qctx.out_status == 2 && qctx.out_count == 0);
            free(qsp);
        }
        rt_free_slot_idx(st, s_sd18); rt_free_slot_idx(st, s_vd18);
        rt_free_slot_idx(st, s_lm18); rt_free_slot_idx(st, s_emb18);
    }

    /* 3. CPU_QD_PACK_FILE: NON_FINITE scale leaves caller sc_slot completely untouched; SIGBUS caught cleanly. */
    const char *ptmp_base = getenv("TMPDIR");
    if (!ptmp_base || !*ptmp_base) ptmp_base = "/tmp";
    char ptmpl[256];
    snprintf(ptmpl, sizeof(ptmpl), "%s/m14_packfile_XXXXXX", ptmp_base);
    char *pdir = mkdtemp(ptmpl);
    CHECK(pdir != NULL);
    if (pdir) {
        char fpath[256];
        snprintf(fpath, sizeof(fpath), "%s/raw_q8.bin", pdir);
        /* 32 rows x 1 block (34 bytes/block) = 1088 bytes; panel 0 valid, panel 1 has NaN fp16 scale. */
        uint8_t raw_q8[32 * 34];
        memset(raw_q8, 0, sizeof(raw_q8));
        for (int r = 0; r < 32; ++r) { raw_q8[r * 34 + 0] = 0x00; raw_q8[r * 34 + 1] = 0x3C; } /* 1.0f */
        raw_q8[20 * 34 + 0] = 0x00; raw_q8[20 * 34 + 1] = 0x7E; /* NaN fp16 in panel 1 */
        FILE *fp = fopen(fpath, "wb");
        CHECK(fp != NULL);
        if (fp) { CHECK(fwrite(raw_q8, 1, sizeof(raw_q8), fp) == sizeof(raw_q8)); fclose(fp); }
        uint64_t h_sc = 0;
        int s_sc = rt_alloc_slot_ex(st, DT_F16, 32, false, &h_sc, msg, sizeof(msg));
        CHECK(s_sc >= 0);
        uint16_t *scp = (uint16_t *)st->slots[s_sc].host_ptr;
        for (int i = 0; i < 32; ++i) scp[i] = 0x5A5Au;
        CHECK(!rt_qd_op_pack_file(st, "ggml_q8_0", fpath, 0, 32, 32, 0, &st->slots[s_sc], &out, code, msg, sizeof(msg)));
        CHECK(strcmp(code, "NON_FINITE") == 0);
        for (int i = 0; i < 32; ++i) CHECK(scp[i] == 0x5A5Au);

        /* Direct SIGBUS guard test: mmap a 1-page file, truncate to 0, run rt_qd_pack_worker with use_sigbus=true. */
        char tpath[256];
        snprintf(tpath, sizeof(tpath), "%s/trunc.bin", pdir);
        int tfd = open(tpath, O_RDWR | O_CREAT | O_TRUNC, 0600);
        CHECK(tfd >= 0);
        if (tfd >= 0) {
            uint8_t page4k[4096];
            memset(page4k, 0, sizeof(page4k));
            CHECK(write(tfd, page4k, sizeof(page4k)) == (ssize_t)sizeof(page4k));
            void *mm = mmap(NULL, sizeof(page4k), PROT_READ, MAP_PRIVATE, tfd, 0);
            CHECK(mm != MAP_FAILED);
            if (mm != MAP_FAILED) {
                CHECK(ftruncate(tfd, 0) == 0);
                uint8_t wtmp[32 * 32];
                uint16_t stmp[32];
                CHECK(rt_sigbus_init());
                RtQdPackTask pt;
                pt.f = RT_QD_Q8_0; pt.raw = (const uint8_t *)mm; pt.n = 32; pt.nb = 1; pt.heads = 0; pt.np = 2;
                pt.w = wtmp; pt.s = stmp; pt.use_sigbus = true;
                atomic_init(&pt.bad, false); atomic_init(&pt.sigbus, false);
                rt_qd_pack_worker(&pt, 0, 1);
                CHECK(atomic_load_explicit(&pt.sigbus, memory_order_relaxed) == true);
                munmap(mm, sizeof(page4k));
            }
            close(tfd);
            unlink(tpath);
        }
        /* Same-page ftruncate test (1088 B -> 512 B within 1 page: SIGBUS does NOT fire, post-read fstat must catch!). */
        char spath[256];
        snprintf(spath, sizeof(spath), "%s/samepage.bin", pdir);
        int sfd = open(spath, O_RDWR | O_CREAT | O_TRUNC, 0600);
        CHECK(sfd >= 0);
        if (sfd >= 0) {
            for (int r = 0; r < 32; ++r) { raw_q8[r * 34 + 0] = 0x00; raw_q8[r * 34 + 1] = 0x3C; }
            CHECK(write(sfd, raw_q8, sizeof(raw_q8)) == (ssize_t)sizeof(raw_q8));
            void *mm = mmap(NULL, sizeof(raw_q8), PROT_READ, MAP_PRIVATE, sfd, 0);
            CHECK(mm != MAP_FAILED);
            if (mm != MAP_FAILED) {
                CHECK(ftruncate(sfd, 512) == 0);
                for (int i = 0; i < 32; ++i) scp[i] = 0x5A5Au;
                out = 0;
                CHECK(!rt_qd_pack_mapped_fd(st, sfd, mm, sizeof(raw_q8), 0, RT_QD_Q8_0, 0, (int64_t)sizeof(raw_q8),
                                            32, 1, 0, 2, 2, 2 * 1 * rt_qd_panel_block_bytes(RT_QD_Q8_0), 32,
                                            &st->slots[s_sc], &out, code, msg, sizeof(msg)));
                CHECK(strcmp(code, "IO_ERROR") == 0 && out == 0);
                for (int i = 0; i < 32; ++i) CHECK(scp[i] == 0x5A5Au);
            } else {
                close(sfd);
            }
            unlink(spath);
        }
        rt_free_slot_idx(st, s_sc);
        unlink(fpath);
        rmdir(pdir);
    }

    /* 4. rt_qd_match_llama_plan: accepts valid 1-layer plan; rejects interior-mutated neg_p, short meta, bad RoPE stride. */
    {
        uint64_t h_invd = 0, h_eps_s = 0, h_floor = 0, h_neg = 0, h_qw = 0, h_qs = 0;
        int s_invd = rt_alloc_slot_ex(st, DT_F32, 1, false, &h_invd, msg, sizeof(msg));
        int s_eps_s = rt_alloc_slot_ex(st, DT_F32, 1, false, &h_eps_s, msg, sizeof(msg));
        int s_floor = rt_alloc_slot_ex(st, DT_F32, 1, false, &h_floor, msg, sizeof(msg));
        int s_neg = rt_alloc_slot_ex(st, DT_F32, v, false, &h_neg, msg, sizeof(msg));
        int64_t np_q = rt_qd_alloc_panels(d), pb_q = rt_qd_panel_block_bytes(RT_QD_Q8_0);
        int s_qw = rt_alloc_slot_ex(st, DT_U8, np_q * (d / 32) * pb_q, false, &h_qw, msg, sizeof(msg));
        int s_qs = rt_alloc_slot_ex(st, DT_F16, np_q * (d / 32) * RT_QD_NR, false, &h_qs, msg, sizeof(msg));
        CHECK(s_invd >= 0 && s_eps_s >= 0 && s_floor >= 0 && s_neg >= 0 && s_qw >= 0 && s_qs >= 0);
        *(float *)st->slots[s_invd].host_ptr = 1.0f / (float)d;
        *(float *)st->slots[s_eps_s].host_ptr = 1e-5f;
        *(float *)st->slots[s_floor].host_ptr = -1073741824.0f;
        float *negp = (float *)st->slots[s_neg].host_ptr;
        for (int64_t i = 0; i < v; ++i) negp[i] = -(float)i;

        const int n_ops = 11 + 35 + 14;
        RtPlanOp *ops = (RtPlanOp *)calloc((size_t)n_ops, sizeof(*ops));
        int out_regs[2] = { 46 + 13, 46 + 7 };
        RtCompiledPlan plan;
        memset(&plan, 0, sizeof(plan));
        plan.n_inputs = 3; plan.n_outputs = 2; plan.n_ops = n_ops; plan.ops = ops;
        plan.out_regs = out_regs;
        /* Header ops 0..10 */
        ops[0].kind = POP_COPY_STRIDED; ops[0].refs[0] = (RtPlanRef){REF_INPUT, 0, 0}; ops[0].dims[0] = 1; ops[0].dims[1] = 0; ops[0].dims[2] = 1; ops[0].dims[3] = 0; ops[0].shape[0] = 1; ops[0].in_st[0] = 1; ops[0].out_st[0] = 1;
        ops[1].kind = POP_COPY_STRIDED; ops[1].refs[0] = (RtPlanRef){REF_INPUT, 0, 0}; ops[1].dims[0] = 1; ops[1].dims[1] = 1; ops[1].dims[2] = 1; ops[1].dims[3] = 0; ops[1].shape[0] = 1; ops[1].in_st[0] = 1; ops[1].out_st[0] = 1;
        ops[2].kind = POP_FILL; ops[2].dtype = DT_I32; ops[2].dims[0] = 1; ops[2].scalar.val.i32 = 1;
        ops[3].kind = POP_EW_BINARY; snprintf(ops[3].sub_op, sizeof(ops[3].sub_op), "add"); ops[3].refs[0] = (RtPlanRef){REF_REG, 1, 0}; ops[3].refs[1] = (RtPlanRef){REF_REG, 2, 0};
        ops[4].kind = POP_COPY_STRIDED; ops[4].refs[0] = (RtPlanRef){REF_INPUT, 0, 0}; ops[4].dims[0] = 1; ops[4].dims[1] = 2; ops[4].dims[2] = 2; ops[4].dims[3] = 0; ops[4].shape[0] = 2; ops[4].in_st[0] = 1; ops[4].out_st[0] = 1;
        ops[5].kind = POP_COPY_STRIDED; ops[5].refs[0] = (RtPlanRef){REF_INPUT, 0, 0}; ops[5].dims[0] = 1; ops[5].dims[1] = 4; ops[5].dims[2] = width; ops[5].dims[3] = 0; ops[5].shape[0] = width; ops[5].in_st[0] = 1; ops[5].out_st[0] = 1;
        ops[6].kind = POP_GATHER; ops[6].refs[0] = (RtPlanRef){REF_HANDLE, 0, h_cos}; ops[6].refs[1] = (RtPlanRef){REF_REG, 1, 0}; ops[6].dims[0] = n_pos; ops[6].dims[1] = hd;
        ops[7].kind = POP_COPY_STRIDED; ops[7].refs[0] = (RtPlanRef){REF_REG, 6, 0}; ops[7].dims[0] = 2; ops[7].dims[1] = 0; ops[7].dims[2] = 2 * hd; ops[7].dims[3] = 0; ops[7].shape[0] = 2; ops[7].shape[1] = hd; ops[7].in_st[0] = 0; ops[7].in_st[1] = 1; ops[7].out_st[0] = hd; ops[7].out_st[1] = 1;
        ops[8].kind = POP_GATHER; ops[8].refs[0] = (RtPlanRef){REF_HANDLE, 0, h_sin}; ops[8].refs[1] = (RtPlanRef){REF_REG, 1, 0}; ops[8].dims[0] = n_pos; ops[8].dims[1] = hd;
        ops[9].kind = POP_COPY_STRIDED; ops[9].refs[0] = (RtPlanRef){REF_REG, 8, 0}; ops[9].dims[0] = 2; ops[9].dims[1] = 0; ops[9].dims[2] = 2 * hd; ops[9].dims[3] = 0; ops[9].shape[0] = 2; ops[9].shape[1] = hd; ops[9].in_st[0] = 0; ops[9].in_st[1] = 1; ops[9].out_st[0] = hd; ops[9].out_st[1] = 1;
        ops[10].kind = POP_GATHER; ops[10].refs[0] = (RtPlanRef){REF_HANDLE, 0, h_emb}; ops[10].refs[1] = (RtPlanRef){REF_REG, 0, 0}; ops[10].dims[0] = v; ops[10].dims[1] = d;
        /* Helper macro for 7-op RMSNorm at bo reading x_reg */
        int rms_starts[3] = { 11, 11 + 22, 46 };
        int rms_in[3] = { 10, 11 + 21, 45 };
        for (int ri = 0; ri < 3; ++ri) {
            int b = rms_starts[ri], xr = rms_in[ri];
            ops[b + 0].kind = POP_EW_BINARY; snprintf(ops[b + 0].sub_op, 16, "mul"); ops[b + 0].refs[0] = (RtPlanRef){REF_REG, xr, 0}; ops[b + 0].refs[1] = (RtPlanRef){REF_REG, xr, 0};
            ops[b + 1].kind = POP_REDUCE_AXIS; snprintf(ops[b + 1].sub_op, 16, "sum"); ops[b + 1].refs[0] = (RtPlanRef){REF_REG, b, 0}; ops[b + 1].dims[0] = 1; ops[b + 1].dims[1] = d; ops[b + 1].dims[2] = 1;
            ops[b + 2].kind = POP_EW_BINARY; snprintf(ops[b + 2].sub_op, 16, "mul"); ops[b + 2].refs[0] = (RtPlanRef){REF_REG, b + 1, 0}; ops[b + 2].refs[1] = (RtPlanRef){REF_HANDLE, 0, h_invd};
            ops[b + 3].kind = POP_EW_BINARY; snprintf(ops[b + 3].sub_op, 16, "add"); ops[b + 3].refs[0] = (RtPlanRef){REF_REG, b + 2, 0}; ops[b + 3].refs[1] = (RtPlanRef){REF_HANDLE, 0, h_eps_s};
            ops[b + 4].kind = POP_EW_UNARY; snprintf(ops[b + 4].sub_op, 16, "rsqrt"); ops[b + 4].refs[0] = (RtPlanRef){REF_REG, b + 3, 0};
            ops[b + 5].kind = POP_EW_BINARY; snprintf(ops[b + 5].sub_op, 16, "mul"); ops[b + 5].refs[0] = (RtPlanRef){REF_REG, xr, 0}; ops[b + 5].refs[1] = (RtPlanRef){REF_REG, b + 4, 0};
            ops[b + 6].kind = POP_EW_BINARY; snprintf(ops[b + 6].sub_op, 16, "mul"); ops[b + 6].refs[0] = (RtPlanRef){REF_REG, b + 5, 0}; ops[b + 6].refs[1] = (RtPlanRef){REF_HANDLE, 0, h_norm};
        }
        int qg_idx[7] = { 18, 19, 20, 31, 40, 42, 44 };
        int qg_in[7] = { 17, 17, 17, 30, 39, 39, 43 };
        for (int qi = 0; qi < 7; ++qi) {
            int o = qg_idx[qi];
            ops[o].kind = POP_QGEMM; snprintf(ops[o].sub_op, 16, "ggml_q8_0");
            ops[o].refs[0] = (RtPlanRef){REF_REG, qg_in[qi], 0}; ops[o].refs[1] = (RtPlanRef){REF_HANDLE, 0, h_qw}; ops[o].refs[2] = (RtPlanRef){REF_HANDLE, 0, h_qs};
            ops[o].dims[0] = 1; ops[o].dims[1] = d; ops[o].dims[2] = d;
        }
        /* Layer 0 RoPE + paged attn + residuals + SwiGLU */
        ops[21].kind = POP_CONCAT2; ops[21].refs[0] = (RtPlanRef){REF_REG, 18, 0}; ops[21].refs[1] = (RtPlanRef){REF_REG, 19, 0}; ops[21].dims[0] = 1; ops[21].dims[1] = d; ops[21].dims[2] = d;
        ops[22].kind = POP_CAST; ops[22].dtype = DT_F64; ops[22].refs[0] = (RtPlanRef){REF_REG, 21, 0};
        ops[23].kind = POP_COPY_STRIDED; ops[23].refs[0] = (RtPlanRef){REF_REG, 22, 0}; ops[23].dims[0] = 3; ops[23].dims[1] = hd / 2; ops[23].dims[2] = 2 * hd; ops[23].dims[3] = 0; ops[23].shape[0] = 2; ops[23].shape[1] = 2; ops[23].shape[2] = hd / 2; ops[23].in_st[0] = hd; ops[23].in_st[1] = -(hd / 2); ops[23].in_st[2] = 1; ops[23].out_st[0] = hd; ops[23].out_st[1] = hd / 2; ops[23].out_st[2] = 1;
        ops[24].kind = POP_EW_BINARY; snprintf(ops[24].sub_op, 16, "mul"); ops[24].refs[0] = (RtPlanRef){REF_REG, 23, 0}; ops[24].refs[1] = (RtPlanRef){REF_REG, 9, 0};
        ops[25].kind = POP_EW_BINARY; snprintf(ops[25].sub_op, 16, "mul"); ops[25].refs[0] = (RtPlanRef){REF_REG, 22, 0}; ops[25].refs[1] = (RtPlanRef){REF_REG, 7, 0};
        ops[26].kind = POP_EW_BINARY; snprintf(ops[26].sub_op, 16, "add"); ops[26].refs[0] = (RtPlanRef){REF_REG, 25, 0}; ops[26].refs[1] = (RtPlanRef){REF_REG, 24, 0};
        ops[27].kind = POP_CAST; ops[27].dtype = DT_F32; ops[27].refs[0] = (RtPlanRef){REF_REG, 26, 0};
        ops[28].kind = POP_COPY_STRIDED; ops[28].refs[0] = (RtPlanRef){REF_REG, 27, 0}; ops[28].dims[0] = 1; ops[28].dims[1] = 0; ops[28].dims[2] = d; ops[28].dims[3] = 0; ops[28].shape[0] = d; ops[28].in_st[0] = 1; ops[28].out_st[0] = 1;
        ops[29].kind = POP_COPY_STRIDED; ops[29].refs[0] = (RtPlanRef){REF_REG, 27, 0}; ops[29].dims[0] = 1; ops[29].dims[1] = d; ops[29].dims[2] = d; ops[29].dims[3] = 0; ops[29].shape[0] = d; ops[29].in_st[0] = 1; ops[29].out_st[0] = 1;
        ops[30].kind = POP_PAGED_ATTN_APPEND; ops[30].refs[0] = (RtPlanRef){REF_REG, 28, 0}; ops[30].refs[1] = (RtPlanRef){REF_REG, 29, 0}; ops[30].refs[2] = (RtPlanRef){REF_REG, 20, 0}; ops[30].refs[3] = (RtPlanRef){REF_INPUT, 1, 0}; ops[30].refs[4] = (RtPlanRef){REF_INPUT, 2, 0}; ops[30].refs[5] = (RtPlanRef){REF_REG, 5, 0}; ops[30].refs[6] = (RtPlanRef){REF_REG, 3, 0}; ops[30].refs[7] = (RtPlanRef){REF_REG, 4, 0}; ops[30].dims[0] = nh; ops[30].dims[1] = nk; ops[30].dims[2] = width; ops[30].dims[3] = bs; ops[30].dims[4] = hd; ops[30].fparams[0] = 0.1767767;
        ops[32].kind = POP_EW_BINARY; snprintf(ops[32].sub_op, 16, "add"); ops[32].refs[0] = (RtPlanRef){REF_REG, 10, 0}; ops[32].refs[1] = (RtPlanRef){REF_REG, 31, 0};
        ops[41].kind = POP_EW_UNARY; snprintf(ops[41].sub_op, 16, "silu"); ops[41].refs[0] = (RtPlanRef){REF_REG, 40, 0};
        ops[43].kind = POP_EW_BINARY; snprintf(ops[43].sub_op, 16, "mul"); ops[43].refs[0] = (RtPlanRef){REF_REG, 41, 0}; ops[43].refs[1] = (RtPlanRef){REF_REG, 42, 0};
        ops[45].kind = POP_EW_BINARY; snprintf(ops[45].sub_op, 16, "add"); ops[45].refs[0] = (RtPlanRef){REF_REG, 32, 0}; ops[45].refs[1] = (RtPlanRef){REF_REG, 44, 0};
        /* Tail lm_head + probe (46+7..46+13) with canonical probe dims */
        ops[53].kind = POP_GEMM; ops[53].refs[0] = (RtPlanRef){REF_REG, 52, 0}; ops[53].refs[1] = (RtPlanRef){REF_HANDLE, 0, h_emb}; ops[53].dims[0] = 1; ops[53].dims[1] = v; ops[53].dims[2] = d; ops[53].dims[3] = 0; ops[53].dims[4] = 1;
        ops[54].kind = POP_REDUCE_AXIS; snprintf(ops[54].sub_op, 16, "max"); ops[54].refs[0] = (RtPlanRef){REF_REG, 53, 0}; ops[54].dims[0] = 1; ops[54].dims[1] = v; ops[54].dims[2] = 1;
        ops[55].kind = POP_EW_BINARY; snprintf(ops[55].sub_op, 16, "eq"); ops[55].refs[0] = (RtPlanRef){REF_REG, 53, 0}; ops[55].refs[1] = (RtPlanRef){REF_REG, 54, 0};
        ops[56].kind = POP_EW_TERNARY; ops[56].refs[0] = (RtPlanRef){REF_REG, 55, 0}; ops[56].refs[1] = (RtPlanRef){REF_HANDLE, 0, h_neg}; ops[56].refs[2] = (RtPlanRef){REF_HANDLE, 0, h_floor};
        ops[57].kind = POP_REDUCE_AXIS; snprintf(ops[57].sub_op, 16, "max"); ops[57].refs[0] = (RtPlanRef){REF_REG, 56, 0}; ops[57].dims[0] = 1; ops[57].dims[1] = v; ops[57].dims[2] = 1;
        ops[58].kind = POP_REDUCE_AXIS; snprintf(ops[58].sub_op, 16, "sum"); ops[58].refs[0] = (RtPlanRef){REF_REG, 53, 0}; ops[58].dims[0] = 1; ops[58].dims[1] = v; ops[58].dims[2] = 1;
        ops[59].kind = POP_CONCAT2; ops[59].refs[0] = (RtPlanRef){REF_REG, 57, 0}; ops[59].refs[1] = (RtPlanRef){REF_REG, 58, 0}; ops[59].dims[0] = 1; ops[59].dims[1] = 1; ops[59].dims[2] = 1;

        uint64_t kv2[2] = { h_tk, h_tv };
        RtQdLlamaSpec *lsp = (RtQdLlamaSpec *)calloc(1, sizeof(*lsp));
        CHECK(lsp != NULL);
        CHECK(rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp));
        /* Short meta_numel rejected. */
        CHECK(!rt_qd_match_llama_plan(st, &plan, bs, 4 + width - 1, kv2, 2, lsp));
        /* Mutated interior neg_p entry rejected (endpoints still valid!). */
        negp[1] = -99.0f;
        CHECK(!rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp));
        negp[1] = -1.0f;
        /* Mutated RoPE copy stride rejected. */
        ops[7].in_st[0] = 1;
        CHECK(!rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp));
        ops[7].in_st[0] = 0;
        /* Noncanonical probe reduce/concat dims rejected. */
        ops[54].dims[0] = 2; CHECK(!rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp)); ops[54].dims[0] = 1;
        ops[57].dims[2] = 2; CHECK(!rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp)); ops[57].dims[2] = 1;
        ops[58].dims[0] = 2; CHECK(!rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp)); ops[58].dims[0] = 1;
        ops[59].dims[1] = 2; CHECK(!rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp)); ops[59].dims[1] = 1;
        CHECK(rt_qd_match_llama_plan(st, &plan, bs, 4 + width, kv2, 2, lsp));

        free(lsp);
        free(ops);
        uint64_t h2[] = { h_invd, h_eps_s, h_floor, h_neg, h_qw, h_qs };
        for (size_t i = 0; i < sizeof(h2) / sizeof(h2[0]); ++i)
            rt_free_slot_idx(st, rt_handle_slot(h2[i]));
    }

    /* Cleanup all handles allocated in this test. */
    uint64_t hs[] = { h_emb, h_norm, h_w32, h_cos, h_sin, h_q4w, h_q4s, h_q8w, h_q8s, h_dk, h_dv_ok, h_dv_bad, h_tk, h_tv,
                      h_vd, h_vm, h_vk, h_sd, h_sm };
    for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i)
        if (hs[i]) rt_free_slot_idx(st, rt_handle_slot(hs[i]));
}

/* Runs every case group (or only the one named in argv[1]: scale-zero, reference, fp16-inf, nonfinite, rne,
 * extent, native, spec-qd) with FP traps armed; prints the pass marker and exits 0 on success. */
int main(int argc, char **argv) {
    const char *only = argc > 1 ? argv[1] : "";
    RtState *st = calloc(1, sizeof(*st));
    if (!st) return 2;
    st->dir_fd = -1;
    st->lock_fd = -1;
    st->handle_seed = 0x1234u & RT_HANDLE_GEN_MASK;
    feenableexcept(FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO);
    if (!*only || strcmp(only, "scale-zero") == 0) scale_zero_cases();
    if (!*only || strcmp(only, "reference") == 0) reference_cases();
    if (!*only || strcmp(only, "fp16-inf") == 0) fp16_inf_cases();
    if (!*only || strcmp(only, "nonfinite") == 0) nonfinite_cases();
    if (!*only || strcmp(only, "rne") == 0) rne_cases();
    if (!*only || strcmp(only, "extent") == 0) extent_cases(st);
    fedisableexcept(FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO);
    if (!*only || strcmp(only, "native") == 0) native_hardening_cases();
    if (!*only || strcmp(only, "spec-qd") == 0) spec_qdecode_hardening_cases(st);
    CHECK(st->active_handles == 0);
    rt_qd_scratch_free(st);
    rt_host_pool_drain(st);
    rt_pool_destroy(&st->pool);
    free(st);
    if (failures) {
        fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    printf("M14_QD_HARDEN_C_OK\n");
    return 0;
}
