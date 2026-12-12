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
    char dir_tmpl[] = "/tmp/m14_harden_XXXXXX";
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
        char etmp[] = "/tmp/m14_etbe_XXXXXX";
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

/* Runs every case group (or only the one named in argv[1]: scale-zero, reference, fp16-inf, nonfinite, rne,
 * extent, native) with FP traps armed; prints the pass marker and exits 0 on success. */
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
