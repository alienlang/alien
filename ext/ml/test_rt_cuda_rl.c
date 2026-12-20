/* Standalone CPU host-dispatch unit tests for ext/ml/rt_cuda_rl.h (no GPU needed).
 * Verifies embedded PTX symbols, CUDA driver guards, token parsing, signed loop-bound
 * guards, GRPO/DPO/W4/KV/QKV aliasing and overflow checks, and teardown lifecycle. */
#include "rt_common.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static bool rt_ext_parse_f32(const char *s, float *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0') return false;
    *out = (float)v;
    return true;
}

#define RT_STANDALONE_TEST_NO_CUBLAS_DEFER 1
#include "rt_cuda_rl.h"

#define CHECK(expr) do { \
    if (!(expr)) { \
        fprintf(stderr, "%s:%d: CHECK FAILED: %s\n", __FILE__, __LINE__, #expr); \
        exit(EXIT_FAILURE); \
    } \
} while (0)

static unsigned g_mod_loads = 0;
static unsigned g_mod_unloads = 0;
static unsigned g_launches = 0;
static unsigned g_last_gx = 0;
static unsigned g_last_bx = 0;
static int g_dummy_mod = 1;
static int g_dummy_fns[RL_FN_COUNT];

static CUresult mock_mod_load(CUmodule *m, const void *img, unsigned nopt,
                              CUjit_option *opts, void **optvals) {
    (void)img; (void)nopt; (void)opts; (void)optvals;
    ++g_mod_loads;
    *m = (CUmodule)&g_dummy_mod;
    return CUDA_SUCCESS;
}

static CUresult mock_mod_unload(CUmodule m) {
    (void)m;
    ++g_mod_unloads;
    return CUDA_SUCCESS;
}

static CUresult mock_get_fn(CUfunction *fn, CUmodule m, const char *name) {
    (void)m;
    for (int i = 0; i < RL_FN_COUNT; ++i) {
        if (strcmp(name, RT_RL_FN_NAMES[i]) == 0) {
            *fn = (CUfunction)&g_dummy_fns[i];
            return CUDA_SUCCESS;
        }
    }
    return (CUresult)500;
}

static CUresult mock_launch(CUfunction f, unsigned gx, unsigned gy, unsigned gz,
                            unsigned bx, unsigned by, unsigned bz, unsigned smem,
                            CUstream s, void **args, void **extra) {
    (void)gy; (void)gz; (void)by; (void)bz; (void)smem; (void)s; (void)args; (void)extra;
    CHECK(f != NULL);
    ++g_launches;
    g_last_gx = gx;
    g_last_bx = bx;
    return CUDA_SUCCESS;
}

static RtState *new_state(void) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    CHECK(st != NULL);
    st->is_cuda = true;
    st->cu.loaded = true;
    st->cu.is_mock = false;
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_80");
    st->cu.cuModuleLoadDataEx = mock_mod_load;
    st->cu.cuModuleUnload = mock_mod_unload;
    st->cu.cuModuleGetFunction = mock_get_fn;
    st->cu.cuLaunchKernel = mock_launch;
    return st;
}

static void free_state(RtState *st) {
    if (st->cu.rl_teardown) st->cu.rl_teardown(st);
    free(st);
}

static uint64_t make_handle(int slot, uint64_t gen) {
    return (gen << RT_HANDLE_SLOT_BITS) | (uint64_t)slot;
}

static void set_slot(RtState *st, int slot, RtDtype dt, int64_t numel, CUdeviceptr ptr, char *hstr, size_t hsz) {
    CHECK(slot > 0 && slot < RT_MAX_SLOTS);
    st->slots[slot].in_use = true;
    st->slots[slot].gen = 1;
    st->slots[slot].dtype = dt;
    st->slots[slot].numel = numel;
    st->slots[slot].is_cuda = true;
    st->slots[slot].dev_ptr = ptr;
    snprintf(hstr, hsz, "%llu", (unsigned long long)make_handle(slot, 1));
}

static int run_verb(RtState *st, char **toks, int ntoks, char *code, char *err, size_t esz) {
    code[0] = '\0';
    err[0] = '\0';
    return rt_cuda_rl_try_dispatch(st, toks[2], toks, ntoks, code, err, esz);
}

static void check_ptx_entries(void) {
    for (int i = 0; i < RL_FN_COUNT; ++i) {
        char pat[128];
        snprintf(pat, sizeof(pat), ".visible .entry %s(", RT_RL_FN_NAMES[i]);
        CHECK(strstr(RT_CUDA_RL_PTX, pat) != NULL);
    }
    CHECK(strstr(RT_CUDA_RL_PTX, "bar.sync 0;") != NULL);
}

static void check_guards_and_parse(void) {
    RtState *st = new_state();
    char code[32], err[256];
    char h1[32], h2[32], h3[32];
    set_slot(st, 1, DT_F32, 4096, (CUdeviceptr)0x10000ULL, h1, sizeof(h1));
    set_slot(st, 2, DT_I32, 1024, (CUdeviceptr)0x20000ULL, h2, sizeof(h2));
    set_slot(st, 3, DT_F32, 1024, (CUdeviceptr)0x30000ULL, h3, sizeof(h3));

    /* Non-RL verb passes through untouched. */
    char *t_other[] = {"V1", "1", "PING"};
    CHECK(run_verb(st, t_other, 3, code, err, sizeof(err)) == 0);

    /* Older SM rejected. */
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_75");
    char *t_warm[] = {"V1", "2", "RL_WARMUP"};
    CHECK(run_verb(st, t_warm, 3, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_UNSUPPORTED") == 0);
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_80");

    /* Missing CUDA driver symbol fails closed without null deref. */
    st->cu.cuLaunchKernel = NULL;
    CHECK(run_verb(st, t_warm, 3, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_UNSUPPORTED") == 0);
    st->cu.cuLaunchKernel = mock_launch;

    /* Lazy init during CUDA graph capture rejected. */
    st->cu.is_capturing = true;
    CHECK(run_verb(st, t_warm, 3, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_CAPTURE") == 0);
    st->cu.is_capturing = false;

    /* Warmup loads module once; teardown unloads cleanly. */
    g_mod_loads = 0; g_mod_unloads = 0;
    CHECK(run_verb(st, t_warm, 3, code, err, sizeof(err)) == 1);
    CHECK(g_mod_loads == 1);
    CHECK(st->cu.rl_ctx != NULL && st->cu.rl_teardown != NULL);

    /* Overlong handle token (>= 64 chars) must NOT silently truncate to a valid handle. */
    char overlong[96];
    size_t hlen = strlen(h1);
    CHECK(hlen < 63);
    size_t zeros = 63 - hlen;
    memset(overlong, '0', zeros);
    memcpy(overlong + zeros, h1, hlen);
    overlong[63] = 'X';
    overlong[64] = 'Y';
    overlong[65] = '\0';
    char *t_trunc[] = {"V1", "3", "RL_LOGPROB_FWD", overlong, h2, h3, "4", "8", "-100"};
    CHECK(run_verb(st, t_trunc, 9, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);

    /* Signed 32-bit loop overflow bounds on N and V rejected fail-closed. */
    char *t_big_n[] = {"V1", "4", "RL_LOGPROB_FWD", h1, h2, h3, "2147483640", "1", "-100"};
    CHECK(run_verb(st, t_big_n, 9, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);
    char *t_big_v[] = {"V1", "5", "RL_LOGPROB_FWD", h1, h2, h3, "1", "2147483640", "-100"};
    CHECK(run_verb(st, t_big_v, 9, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);

    /* Valid RL_LOGPROB_FWD succeeds. */
    g_launches = 0;
    char *t_lp_ok[] = {"V1", "6", "RL_LOGPROB_FWD", h1, h2, h3, "4", "8", "-100"};
    CHECK(run_verb(st, t_lp_ok, 9, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 1 && g_last_gx == 4 && g_last_bx == 256);

    /* DLPack dual-handle aliasing: distinct slots overlapping logits or targets byte range fail closed,
     * while an adjacent non-overlapping distinct handle succeeds. */
    char h4[32], h5[32], h6[32];
    set_slot(st, 4, DT_F32, 64, (CUdeviceptr)(0x10000ULL + 16ULL), h4, sizeof(h4)); /* overlaps logits [0, 4*8*4) */
    set_slot(st, 5, DT_F32, 64, (CUdeviceptr)(0x20000ULL + 8ULL), h5, sizeof(h5));  /* overlaps targets [0, 4*4) */
    set_slot(st, 6, DT_F32, 64, (CUdeviceptr)(0x10000ULL + 4ULL * 8ULL * 4ULL), h6, sizeof(h6)); /* adjacent */
    char *t_lp_ov1[] = {"V1", "7", "RL_LOGPROB_FWD", h1, h2, h4, "4", "8", "-100"};
    CHECK(run_verb(st, t_lp_ov1, 9, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    char *t_lp_ov2[] = {"V1", "8", "RL_LOGPROB_FWD", h1, h2, h5, "4", "8", "-100"};
    CHECK(run_verb(st, t_lp_ov2, 9, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    g_launches = 0;
    char *t_lp_adj[] = {"V1", "9", "RL_LOGPROB_FWD", h1, h2, h6, "4", "8", "-100"};
    CHECK(run_verb(st, t_lp_adj, 9, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 1);

    free_state(st);
    CHECK(g_mod_unloads == 1);
}

static void check_grpo_and_wxent(void) {
    RtState *st = new_state();
    char code[32], err[256];
    char h1[32], h2[32], h3[32], h4[32], h5[32], h6[32], h7[32], h8[32], h1_off[48];
    char h9[32], h10[32], h11[32], h12[32], h13[32];
    set_slot(st, 1, DT_BF16, 1024, (CUdeviceptr)0x10000ULL, h1, sizeof(h1)); /* logits */
    set_slot(st, 2, DT_I32, 64, (CUdeviceptr)0x20000ULL, h2, sizeof(h2));    /* targets */
    set_slot(st, 3, DT_F32, 64, (CUdeviceptr)0x30000ULL, h3, sizeof(h3));    /* lp_old / weights */
    set_slot(st, 4, DT_F32, 64, (CUdeviceptr)0x40000ULL, h4, sizeof(h4));    /* lp_ref */
    set_slot(st, 5, DT_F32, 64, (CUdeviceptr)0x50000ULL, h5, sizeof(h5));    /* adv */
    set_slot(st, 6, DT_F32, 64, (CUdeviceptr)0x60000ULL, h6, sizeof(h6));    /* out_lp */
    set_slot(st, 7, DT_F32, 16, (CUdeviceptr)0x70000ULL, h7, sizeof(h7));    /* metrics */
    set_slot(st, 8, DT_BF16, 1024, (CUdeviceptr)0x80000ULL, h8, sizeof(h8)); /* dlogits */
    /* Distinct handles aliasing existing device byte ranges (DLPack dual-wrap / overlapping view). */
    set_slot(st, 9, DT_F32, 64, (CUdeviceptr)0x30000ULL, h9, sizeof(h9));                   /* aliases lp_old */
    set_slot(st, 10, DT_F32, 16, (CUdeviceptr)(0x30000ULL + 16ULL), h10, sizeof(h10));      /* overlaps lp_old[4..7] */
    set_slot(st, 11, DT_BF16, 1024, (CUdeviceptr)0x10000ULL, h11, sizeof(h11));             /* exact logits alias */
    set_slot(st, 12, DT_BF16, 1024, (CUdeviceptr)(0x10000ULL + 16ULL), h12, sizeof(h12));   /* shifted logits overlap */
    set_slot(st, 13, DT_F32, 64, (CUdeviceptr)(0x30000ULL + 8ULL * 4ULL), h13, sizeof(h13)); /* adjacent after lp_old[0..7] */
    snprintf(h1_off, sizeof(h1_off), "%s+16", h1);

    /* Weighted xent: exact in-place OK (same or dual handle), shifted/dual overlap rejected, huge N/V rejected. */
    g_launches = 0;
    char *t_wx_ip[] = {"V1", "10", "RL_WEIGHTED_XENT_BWD", h1, h2, h3, h1, "8", "16", "-100"};
    CHECK(run_verb(st, t_wx_ip, 10, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 1);
    char *t_wx_ip2[] = {"V1", "10b", "RL_WEIGHTED_XENT_BWD", h1, h2, h3, h11, "8", "16", "-100"};
    CHECK(run_verb(st, t_wx_ip2, 10, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 2);
    char *t_wx_sh[] = {"V1", "11", "RL_WEIGHTED_XENT_BWD", h1, h2, h3, h1_off, "8", "16", "-100"};
    CHECK(run_verb(st, t_wx_sh, 10, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    char *t_wx_sh2[] = {"V1", "11b", "RL_WEIGHTED_XENT_BWD", h1, h2, h3, h12, "8", "16", "-100"};
    CHECK(run_verb(st, t_wx_sh2, 10, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    char *t_wx_ovf_n[] = {"V1", "12a", "RL_WEIGHTED_XENT_BWD", h1, h2, h3, h8, "2147483640", "1", "-100"};
    CHECK(run_verb(st, t_wx_ovf_n, 10, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);
    char *t_wx_ovf[] = {"V1", "12", "RL_WEIGHTED_XENT_BWD", h1, h2, h3, h8, "1", "2147483000", "-100"};
    CHECK(run_verb(st, t_wx_ovf, 10, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);

    /* GRPO valid full launch (in-place dlogits == logits via same handle and via dual handle + adjacent out_lp). */
    g_launches = 0;
    char *t_grpo_ok[] = {"V1", "13", "RL_GRPO_FWD_BWD",
                         h1, h2, h3, h4, h5, h6, h7, h1,
                         "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_grpo_ok, 17, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 1);
    char *t_grpo_ok2[] = {"V1", "13b", "RL_GRPO_FWD_BWD",
                          h1, h2, h3, h4, h5, h13, h7, h11,
                          "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_grpo_ok2, 17, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 2);

    /* GRPO aliasing regressions: same-handle AND DLPack dual-handle byte overlap must fail closed. */
    char *t_olp_lpo[] = {"V1", "14", "RL_GRPO_FWD_BWD",
                         h1, h2, h3, h4, h5, h3, h7, h8,
                         "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_olp_lpo, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    char *t_olp_lpo_dl[] = {"V1", "14b", "RL_GRPO_FWD_BWD",
                            h1, h2, h3, h4, h5, h9, h7, h8,
                            "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_olp_lpo_dl, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    char *t_olp_lpr[] = {"V1", "15", "RL_GRPO_FWD_BWD",
                         h1, h2, h3, h4, h5, h4, h7, h8,
                         "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_olp_lpr, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    char *t_olp_adv[] = {"V1", "16", "RL_GRPO_FWD_BWD",
                         h1, h2, h3, h4, h5, h5, h7, h8,
                         "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_olp_adv, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    char *t_met_lpo[] = {"V1", "17", "RL_GRPO_FWD_BWD",
                         h1, h2, h3, h4, h5, h6, h3, h8,
                         "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_met_lpo, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    char *t_met_lpo_dl[] = {"V1", "17b", "RL_GRPO_FWD_BWD",
                            h1, h2, h3, h4, h5, h6, h10, h8,
                            "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_met_lpo_dl, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    char *t_dl_sh_dl[] = {"V1", "17c", "RL_GRPO_FWD_BWD",
                          h1, h2, h3, h4, h5, h6, h7, h12,
                          "8", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_dl_sh_dl, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    /* Non-finite scalars and huge N/V rejected. */
    char *t_nan[] = {"V1", "18", "RL_GRPO_FWD_BWD",
                     h1, h2, h3, h4, h5, h6, h7, h8,
                     "8", "16", "-100", "nan", "0.04", "0.125"};
    CHECK(run_verb(st, t_nan, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);

    char *t_grpo_ovf[] = {"V1", "19", "RL_GRPO_FWD_BWD",
                          h1, h2, h3, h4, h5, h6, h7, h8,
                          "2147480000", "16", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_grpo_ovf, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);

    char *t_grpo_ovf_v[] = {"V1", "19b", "RL_GRPO_FWD_BWD",
                            h1, h2, h3, h4, h5, h6, h7, h8,
                            "4", "2147483000", "-100", "0.2", "0.04", "0.125"};
    CHECK(run_verb(st, t_grpo_ovf_v, 17, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);

    free_state(st);
}

static void check_w4_kv_qkv(void) {
    RtState *st = new_state();
    char code[32], err[256];
    char h1[32], h2[32], h3[32], h4[32], h5[32], h6[32], h7[32], h8[32], h9[32];
    char h10[32], h11[32], h12[32], h13[32];
    set_slot(st, 1, DT_BF16, 19 * 128, (CUdeviceptr)0x10000ULL, h1, sizeof(h1)); /* x aligned */
    set_slot(st, 2, DT_U32, 32 * 16, (CUdeviceptr)0x20000ULL, h2, sizeof(h2));   /* packed */
    set_slot(st, 3, DT_F32, 32 * 1, (CUdeviceptr)0x30000ULL, h3, sizeof(h3));    /* scales */
    set_slot(st, 4, DT_F32, 19 * 16, (CUdeviceptr)0x40000ULL, h4, sizeof(h4));   /* h */
    set_slot(st, 5, DT_BF16, 32 * 16, (CUdeviceptr)0x50000ULL, h5, sizeof(h5));  /* b */
    set_slot(st, 6, DT_BF16, 19 * 32, (CUdeviceptr)0x60000ULL, h6, sizeof(h6));  /* y */
    set_slot(st, 7, DT_BF16, 128, (CUdeviceptr)0x70002ULL, h7, sizeof(h7));      /* misaligned x */
    set_slot(st, 8, DT_BF16, 2 * 4 * 8 * 16, (CUdeviceptr)0x80000ULL, h8, sizeof(h8)); /* kv src */
    set_slot(st, 9, DT_BF16, 2 * 2 * 4 * 16 * 16, (CUdeviceptr)0x90000ULL, h9, sizeof(h9)); /* kv dst */
    /* Dual-handle overlapping byte ranges for W4, KV_BROADCAST, and PACK_QKV. */
    set_slot(st, 10, DT_BF16, 19 * 32, (CUdeviceptr)(0x10000ULL + 32ULL), h10, sizeof(h10)); /* overlaps x */
    set_slot(st, 11, DT_BF16, 19 * 32, (CUdeviceptr)(0x40000ULL + 16ULL), h11, sizeof(h11)); /* overlaps h */
    set_slot(st, 12, DT_BF16, 2 * 2 * 4 * 16 * 16, (CUdeviceptr)(0x80000ULL + 64ULL), h12, sizeof(h12)); /* overlaps kv src */
    set_slot(st, 13, DT_BF16, 4 * 32, (CUdeviceptr)(0x60000ULL + 16ULL), h13, sizeof(h13)); /* overlaps v (h6) */

    /* W4 decode M=19 chunks into 16 + 3 = 2 launches. */
    g_launches = 0;
    char *t_w4_ok[] = {"V1", "20", "RL_W4_DECODE_GEMM",
                       h1, h2, h3, h4, h5, h6,
                       "19", "32", "128", "128", "16", "0.5"};
    CHECK(run_verb(st, t_w4_ok, 15, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 2 && g_last_bx == 128);

    /* Dual-handle W4 overlap on x or h rejected fail-closed. */
    char *t_w4_ovx[] = {"V1", "20b", "RL_W4_DECODE_GEMM",
                        h1, h2, h3, h4, h5, h10,
                        "1", "32", "128", "128", "16", "0.5"};
    CHECK(run_verb(st, t_w4_ovx, 15, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    char *t_w4_ovh[] = {"V1", "20c", "RL_W4_DECODE_GEMM",
                        h1, h2, h3, h4, h5, h11,
                        "1", "32", "128", "128", "16", "0.5"};
    CHECK(run_verb(st, t_w4_ovh, 15, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    /* Misaligned x rejected; signed loop-overflow R rejected. */
    char *t_w4_mis[] = {"V1", "21", "RL_W4_DECODE_GEMM",
                        h7, h2, h3, "0", "0", h6,
                        "1", "32", "128", "128", "0", "0.0"};
    CHECK(run_verb(st, t_w4_mis, 15, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    char *t_w4_r[] = {"V1", "22", "RL_W4_DECODE_GEMM",
                      h1, h2, h3, h4, h5, h6,
                      "1", "32", "128", "128", "2147483640", "0.5"};
    CHECK(run_verb(st, t_w4_r, 15, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_PARSE") == 0);

    /* KV broadcast valid + same-handle & dual-handle alias checks. */
    g_launches = 0;
    char *t_kv_ok[] = {"V1", "23", "RL_KV_BROADCAST", h8, h9, "2", "2", "4", "8", "16", "16"};
    CHECK(run_verb(st, t_kv_ok, 11, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 1);
    char *t_kv_al[] = {"V1", "24", "RL_KV_BROADCAST", h8, h8, "2", "2", "4", "8", "16", "16"};
    CHECK(run_verb(st, t_kv_al, 11, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    char *t_kv_dl[] = {"V1", "24b", "RL_KV_BROADCAST", h8, h12, "2", "2", "4", "8", "16", "16"};
    CHECK(run_verb(st, t_kv_dl, 11, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    /* PACK_QKV valid + dual-handle alias + ld overflow checks. */
    g_launches = 0;
    char *t_pq_ok[] = {"V1", "25", "RL_PACK_QKV", h1, h5, h6, h9, "4", "16", "8"};
    CHECK(run_verb(st, t_pq_ok, 10, code, err, sizeof(err)) == 1);
    CHECK(g_launches == 1);
    char *t_pq_dl1[] = {"V1", "25b", "RL_PACK_QKV", h1, h5, h6, h10, "4", "16", "8"};
    CHECK(run_verb(st, t_pq_dl1, 10, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    char *t_pq_dl2[] = {"V1", "25c", "RL_PACK_QKV", h1, h5, h6, h13, "4", "16", "8"};
    CHECK(run_verb(st, t_pq_dl2, 10, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);
    char *t_pq_ovf[] = {"V1", "26", "RL_PACK_QKV", h1, h5, h6, h9, "1", "1000000000", "1000000000"};
    CHECK(run_verb(st, t_pq_ovf, 10, code, err, sizeof(err)) == -1);
    CHECK(strcmp(code, "ERR_INVALID_ARG") == 0);

    free_state(st);
}

int main(void) {
    check_ptx_entries();
    check_guards_and_parse();
    check_grpo_and_wxent();
    check_w4_kv_qkv();
    puts("PASS: rt_cuda_rl host dispatch checks");
    return EXIT_SUCCESS;
}
