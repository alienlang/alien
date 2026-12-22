/*
 * rt_cuda_deltanet.h -- Hybrid Gated DeltaNet Linear-Attention, Full Gated Attention (D<=256),
 * Zero-Centered RMSNorm, Gated Shared Expert, and 512-Expert W4A16 MoE Kernels (sm_80+).
 *
 * Designed for Qwen3-Next hybrid architectures (Gated DeltaNet linear attention + partial-RoPE
 * gated full attention + 512-expert top-K MoE + gated shared expert).
 *
 * Verbs (prefix DN_):
 *   DN_PREPARE
 *   DN_ADD_ZCRMSNORM_BF16 a b|0 norm_w a_out|0 xn_out T D eps
 *   DN_ADD_GATED_SHARED_ZCRMSNORM_BF16 h moe_out shared_out|0 xn_ffn|0 sgate_w|0 next_w h_out|0 xn_out T D eps
 *   DN_CONV1D_SILU_DECODE qkvz conv_w conv_state conv_qkv slots|0 B Hk Hv Dk Dv K_conv
 *   DN_CONV1D_SILU_PREFILL qkvz conv_w conv_state conv_qkv B S Hk Hv Dk Dv K_conv reset_state
 *   DN_RECURRENCE_STEP conv_qkv mixed_ba A_log dt_bias state out slots|0 B S Hk Hv Dk Dv reset_state
 *   DN_GATED_RMSNORM_BF16 o qkvz norm_w out T Hk Hv Dk Dv eps
 *   DN_GATED_QKNORM_PROPE_KV_DECODE qkv qnw knw cos_rows sin_rows slots q_out kc vc B Hq Hkv D rot_dim bs eps
 *   DN_GATED_QKNORM_PROPE_KV_PREFILL qkv qnw knw cos_tab sin_tab slots q_out kc vc B S Hq Hkv D rot_dim bs eps
 *   DN_PAGED_ATTN_GATED_DECODE q qkv|0 kc vc bt attn_len part_o part_m part_l out B Hq Hkv D bs mbps max_splits scale
 *   DN_CAUSAL_ATTN_GATED_PREFILL q qkv|0 kc vc bt out B S Hq Hkv D bs mbps scale
 *   DN_MOE_ROUTER_GEMV_BF16 x w out T E D
 *   DN_MOE_ROUTE_TOPK logits topk_ids topk_weights T E K_top norm_topk
 *   DN_MOE_GROUP topk_ids exp_offsets sorted_pairs T E K_top
 *   DN_MOE_W4_GATE_UP_SILU x packed_gu scales_gu topk_ids offs|0 pairs|0 inter T I D E K_top
 *   DN_MOE_W4_DOWN_ACC inter packed_dn scales_dn topk_ids topk_weights offs|0 pairs|0 down_tmp|0 out T D I E K_top
 *   DN_LOAD_MOE_LAYER_W4 fid layer_idx E I D gu_packed gu_scales dn_packed dn_scales
 *
 * All launch verbs are stream-ordered and CUDA-Graph capturable once DN_PREPARE has run.
 * Pure-Alien PTX overlay (rt_cuda_deltanet_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_deltanet.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_89/sm_90a/sm_100a/sm_103a).
 */
#ifndef ALIEN_ML_RT_CUDA_DELTANET_H
#define ALIEN_ML_RT_CUDA_DELTANET_H

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_deltanet_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_deltanet.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_deltanet_ptx.h"
#endif

#define RT_DN_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_DN_FN_ADD_ZCRMSNORM = 0,
    RT_DN_FN_ADD_GATED_SHARED_ZCRMSNORM = 1,
    RT_DN_FN_CONV1D_DECODE = 2,
    RT_DN_FN_CONV1D_PREFILL = 3,
    RT_DN_FN_REC_K128_BF16 = 4,
    RT_DN_FN_REC_K128_F32 = 5,
    RT_DN_FN_REC_K64_BF16 = 6,
    RT_DN_FN_REC_K64_F32 = 7,
    RT_DN_FN_REC_K32_BF16 = 8,
    RT_DN_FN_REC_K32_F32 = 9,
    RT_DN_FN_GATED_RMSNORM = 10,
    RT_DN_FN_QKNORM_PROPE_KV_DEC = 11,
    RT_DN_FN_QKNORM_PROPE_KV_PRE = 12,
    RT_DN_FN_PA_SPLIT_D256 = 13,
    RT_DN_FN_PA_SPLIT_D128 = 14,
    RT_DN_FN_PA_SPLIT_D64 = 15,
    RT_DN_FN_PA_REDUCE_GATE = 16,
    RT_DN_FN_CAUSAL_PRE_D256 = 17,
    RT_DN_FN_CAUSAL_PRE_D128 = 18,
    RT_DN_FN_CAUSAL_PRE_D64 = 19,
    RT_DN_FN_ROUTE_TOPK = 20,
    RT_DN_FN_GROUP_TOKENS = 21,
    RT_DN_FN_GU_DIRECT = 22,
    RT_DN_FN_DN_DIRECT = 23,
    RT_DN_FN_GU_GROUPED = 24,
    RT_DN_FN_DN_GROUPED = 25,
    RT_DN_FN_REDUCE_TOPK = 26,
    RT_DN_FN_ROUTER_GEMV = 27,
    RT_DN_FN_COUNT = 28
};

static bool rt_dn_mul_u64(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_dn_mul3_u64(uint64_t a, uint64_t b, uint64_t c, uint64_t *out) {
    uint64_t t = 0;
    return !__builtin_mul_overflow(a, b, &t) && !__builtin_mul_overflow(t, c, out);
}

static bool rt_dn_mul4_u64(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t *out) {
    uint64_t t1 = 0, t2 = 0;
    return !__builtin_mul_overflow(a, b, &t1) && !__builtin_mul_overflow(c, d, &t2) &&
           !__builtin_mul_overflow(t1, t2, out);
}

static bool rt_dn_aligned16(const RtSlot *s) {
    return s && ((s->dev_ptr & 15ULL) == 0ULL);
}

static bool rt_dn_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.dn_mod) return true;
    if (!rt_l3_supported(st)) {
        RT_DN_ERR("ERR_UNSUPPORTED", "DN kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_PREPARE must be called before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_DN_ERR("ERR_NO_CUDA", "deltanet built without generated PTX overlay");
    return false;
#else
    static const char *const names[RT_DN_FN_COUNT] = {
        "dn_add_zcrmsnorm_bf16",
        "dn_add_gated_shared_zcrmsnorm_bf16",
        "dn_conv1d_silu_decode",
        "dn_conv1d_silu_prefill",
        "dn_recurrence_k128_bf16",
        "dn_recurrence_k128_f32",
        "dn_recurrence_k64_bf16",
        "dn_recurrence_k64_f32",
        "dn_recurrence_k32_bf16",
        "dn_recurrence_k32_f32",
        "dn_gated_rmsnorm_bf16",
        "dn_gated_qknorm_prope_kv_decode",
        "dn_gated_qknorm_prope_kv_prefill",
        "dn_pa_split_d256",
        "dn_pa_split_d128",
        "dn_pa_split_d64",
        "dn_pa_reduce_gate_bf16",
        "dn_causal_prefill_d256",
        "dn_causal_prefill_d128",
        "dn_causal_prefill_d64",
        "dn_moe_route_topk_f32",
        "dn_moe_group_tokens",
        "dn_moe_w4_gate_up_silu_direct",
        "dn_moe_w4_down_acc_direct",
        "dn_moe_w4_gate_up_silu_grouped",
        "dn_moe_w4_down_grouped",
        "dn_moe_reduce_topk_bf16",
        "dn_moe_router_gemv"
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_DN_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        RT_DN_ERR("ERR_CUDA", "loading DN PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_DN_FN_COUNT];
    for (int i = 0; i < RT_DN_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS || !fn[i]) {
            st->cu.cuModuleUnload(mod);
            RT_DN_ERR("ERR_CUDA", "missing DN kernel %s: %d", names[i], r);
            return false;
        }
    }
    st->cu.dn_mod = mod;
    memcpy(st->cu.dn_fn, fn, sizeof(fn));
    return true;
#endif
}

static int rt_dn_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.dn_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_DN_ERR("ERR_CUDA", "DN kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* DN_ADD_ZCRMSNORM_BF16 a b|0 norm_w a_out|0 xn_out T D eps */
static int rt_dn_add_zcrmsnorm_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sa, *sb, *sw, *sao, *sxo;
    int T = 0, D = 0;
    char *ep = NULL;
    double eps_d = strtod(a[7], &ep);
    if (!rt_parse_int(a[5], &T) || !rt_parse_int(a[6], &D) || T < 1 || T > (1 << 20) || D < 1 || D > 65536 ||
        !ep || *ep || !isfinite(eps_d) || eps_d < 0.0 ||
        !rt_l3_slot(st, a[0], false, &sa) || !rt_l3_slot(st, a[1], true, &sb) ||
        !rt_l3_slot(st, a[2], false, &sw) || !rt_l3_slot(st, a[3], true, &sao) ||
        !rt_l3_slot(st, a[4], false, &sxo)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_ADD_ZCRMSNORM_BF16 expects a b|0 w a_out|0 xn_out T D eps");
        return -1;
    }
    uint64_t td = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)D, &td) ||
        !rt_l3_fits(sa, DT_BF16, td) || (sb && !rt_l3_fits(sb, DT_BF16, td)) ||
        !rt_l3_fits(sw, DT_BF16, (uint64_t)(uint32_t)D) ||
        (sao && !rt_l3_fits(sao, DT_BF16, td)) || !rt_l3_fits(sxo, DT_BF16, td)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_ADD_ZCRMSNORM_BF16: dtype/shape mismatch");
        return -1;
    }
    if ((sao && ((sao != sa && rt_l3_overlap(sao, sa)) || (sb && rt_l3_overlap(sao, sb)) ||
                 rt_l3_overlap(sao, sw) || rt_l3_overlap(sao, sxo))) ||
        rt_l3_overlap(sxo, sa) || (sb && rt_l3_overlap(sxo, sb)) || rt_l3_overlap(sxo, sw)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_ADD_ZCRMSNORM_BF16: output aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pa = sa->dev_ptr, pb = sb ? sb->dev_ptr : 0, pw = sw->dev_ptr;
    CUdeviceptr pao = sao ? sao->dev_ptr : 0, pxo = sxo->dev_ptr;
    uint32_t ut = (uint32_t)T, ud = (uint32_t)D;
    float eps = (float)eps_d;
    void *params[] = {&pa, &pb, &pw, &pao, &pxo, &ut, &ud, &eps};
    unsigned gx = (unsigned)((ut + 3u) / 4u);
    return rt_dn_launch(st, RT_DN_FN_ADD_ZCRMSNORM, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* DN_ADD_GATED_SHARED_ZCRMSNORM_BF16 h moe_out shared_out|0 xn_ffn|0 sgate_w|0 next_w h_out|0 xn_out T D eps */
static int rt_dn_add_gated_shared_zcrmsnorm_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sh, *sm, *ss, *sx, *sgw, *snw, *sho, *sxo;
    int T = 0, D = 0;
    char *ep = NULL;
    double eps_d = strtod(a[10], &ep);
    if (!rt_parse_int(a[8], &T) || !rt_parse_int(a[9], &D) || T < 1 || T > (1 << 20) || D < 1 || D > 65536 ||
        !ep || *ep || !isfinite(eps_d) || eps_d < 0.0 ||
        !rt_l3_slot(st, a[0], false, &sh) || !rt_l3_slot(st, a[1], false, &sm) ||
        !rt_l3_slot(st, a[2], true, &ss) || !rt_l3_slot(st, a[3], true, &sx) ||
        !rt_l3_slot(st, a[4], true, &sgw) || !rt_l3_slot(st, a[5], false, &snw) ||
        !rt_l3_slot(st, a[6], true, &sho) || !rt_l3_slot(st, a[7], false, &sxo)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_ADD_GATED_SHARED_ZCRMSNORM_BF16: invalid args");
        return -1;
    }
    uint64_t td = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)D, &td) ||
        !rt_l3_fits(sh, DT_BF16, td) || !rt_l3_fits(sm, DT_BF16, td) ||
        (ss && (!sx || !sgw || !rt_l3_fits(ss, DT_BF16, td) || !rt_l3_fits(sx, DT_BF16, td) ||
                !rt_l3_fits(sgw, DT_BF16, (uint64_t)(uint32_t)D))) ||
        !rt_l3_fits(snw, DT_BF16, (uint64_t)(uint32_t)D) ||
        (sho && !rt_l3_fits(sho, DT_BF16, td)) || !rt_l3_fits(sxo, DT_BF16, td)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_ADD_GATED_SHARED_ZCRMSNORM_BF16: dtype/shape mismatch");
        return -1;
    }
    if ((sho && ((sho != sh && rt_l3_overlap(sho, sh)) || rt_l3_overlap(sho, sm) ||
                 (ss && rt_l3_overlap(sho, ss)) || (sx && rt_l3_overlap(sho, sx)) ||
                 (sgw && rt_l3_overlap(sho, sgw)) || rt_l3_overlap(sho, snw) || rt_l3_overlap(sho, sxo))) ||
        rt_l3_overlap(sxo, sh) || rt_l3_overlap(sxo, sm) || (ss && rt_l3_overlap(sxo, ss)) ||
        (sx && sxo != sx && rt_l3_overlap(sxo, sx)) || (sgw && rt_l3_overlap(sxo, sgw)) || rt_l3_overlap(sxo, snw)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_ADD_GATED_SHARED_ZCRMSNORM_BF16: output aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ph = sh->dev_ptr, pm = sm->dev_ptr, ps = ss ? ss->dev_ptr : 0;
    CUdeviceptr px = sx ? sx->dev_ptr : 0, pgw = sgw ? sgw->dev_ptr : 0, pnw = snw->dev_ptr;
    CUdeviceptr pho = sho ? sho->dev_ptr : 0, pxo = sxo->dev_ptr;
    uint32_t ut = (uint32_t)T, ud = (uint32_t)D;
    float eps = (float)eps_d;
    void *params[] = {&ph, &pm, &ps, &px, &pgw, &pnw, &pho, &pxo, &ut, &ud, &eps};
    unsigned gx = (unsigned)((ut + 3u) / 4u);
    return rt_dn_launch(st, RT_DN_FN_ADD_GATED_SHARED_ZCRMSNORM, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* DN_CONV1D_SILU_DECODE qkvz conv_w conv_state conv_qkv slots|0 B Hk Hv Dk Dv K_conv */
static int rt_dn_conv1d_silu_decode(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sqkvz, *scw, *scst, *scqkv, *ssl;
    int B = 0, Hk = 0, Hv = 0, Dk = 0, Dv = 0, Kc = 0;
    if (!rt_parse_int(a[5], &B) || !rt_parse_int(a[6], &Hk) || !rt_parse_int(a[7], &Hv) ||
        !rt_parse_int(a[8], &Dk) || !rt_parse_int(a[9], &Dv) || !rt_parse_int(a[10], &Kc) ||
        B < 1 || B > 4096 || Hk < 1 || Hk > 128 || Hv < Hk || Hv > 256 || (Hv % Hk) != 0 ||
        Dk < 1 || Dk > 512 || Dv < 1 || Dv > 512 || Kc < 1 || Kc > 8 ||
        !rt_l3_slot(st, a[0], false, &sqkvz) || !rt_l3_slot(st, a[1], false, &scw) ||
        !rt_l3_slot(st, a[2], false, &scst) || !rt_l3_slot(st, a[3], false, &scqkv) ||
        !rt_l3_slot(st, a[4], true, &ssl)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_DECODE expects qkvz conv_w conv_state conv_qkv slots|0 B Hk Hv Dk Dv K_conv");
        return -1;
    }
    uint64_t key_dim = (uint64_t)(uint32_t)Hk * (uint64_t)(uint32_t)Dk;
    uint64_t val_dim = (uint64_t)(uint32_t)Hv * (uint64_t)(uint32_t)Dv;
    uint64_t conv_dim = 2ULL * key_dim + val_dim;
    uint64_t qkvz_dim = 2ULL * key_dim + 2ULL * val_dim;
    uint64_t n_qkvz = 0, n_cw = 0, n_st = 0, n_cq = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)B, qkvz_dim, &n_qkvz) ||
        !rt_dn_mul_u64(conv_dim, (uint64_t)(uint32_t)Kc, &n_cw) ||
        !rt_dn_mul3_u64((uint64_t)(uint32_t)B, conv_dim, (uint64_t)(uint32_t)Kc, &n_st) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)B, conv_dim, &n_cq) ||
        !rt_l3_fits(sqkvz, DT_BF16, n_qkvz) || !rt_l3_fits(scw, DT_BF16, n_cw) ||
        !rt_l3_fits(scst, DT_BF16, n_st) || !rt_l3_fits(scqkv, DT_BF16, n_cq) ||
        (ssl && !rt_l3_fits(ssl, DT_I32, (uint64_t)(uint32_t)B))) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_DECODE: dtype/shape mismatch");
        return -1;
    }
    if (rt_l3_overlap(scst, scqkv) || rt_l3_overlap(scst, sqkvz) || rt_l3_overlap(scst, scw) ||
        rt_l3_overlap(scqkv, sqkvz) || rt_l3_overlap(scqkv, scw) ||
        (ssl && (rt_l3_overlap(scst, ssl) || rt_l3_overlap(scqkv, ssl)))) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_DECODE: aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = sqkvz->dev_ptr, p1 = scw->dev_ptr, p2 = scst->dev_ptr, p3 = scqkv->dev_ptr;
    CUdeviceptr p4 = ssl ? ssl->dev_ptr : 0;
    uint32_t ub = (uint32_t)B, uhk = (uint32_t)Hk, uhv = (uint32_t)Hv;
    uint32_t udk = (uint32_t)Dk, udv = (uint32_t)Dv, ukc = (uint32_t)Kc;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &ub, &uhk, &uhv, &udk, &udv, &ukc};
    uint64_t gx = (n_cq + 255ULL) / 256ULL;
    if (gx > 0x7fffffffULL) { RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_DECODE: grid overflow"); return -1; }
    return rt_dn_launch(st, RT_DN_FN_CONV1D_DECODE, (unsigned)gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* DN_CONV1D_SILU_PREFILL qkvz conv_w conv_state conv_qkv B S Hk Hv Dk Dv K_conv reset_state */
static int rt_dn_conv1d_silu_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sqkvz, *scw, *scst, *scqkv;
    int B = 0, S = 0, Hk = 0, Hv = 0, Dk = 0, Dv = 0, Kc = 0, rst = 0;
    if (!rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &S) || !rt_parse_int(a[6], &Hk) ||
        !rt_parse_int(a[7], &Hv) || !rt_parse_int(a[8], &Dk) || !rt_parse_int(a[9], &Dv) ||
        !rt_parse_int(a[10], &Kc) || !rt_parse_int(a[11], &rst) ||
        B < 1 || B > 1024 || S < 1 || S > 262144 || Hk < 1 || Hk > 128 || Hv < Hk || Hv > 256 || (Hv % Hk) != 0 ||
        Dk < 1 || Dk > 512 || Dv < 1 || Dv > 512 || Kc < 1 || Kc > 8 || (rst != 0 && rst != 1) ||
        !rt_l3_slot(st, a[0], false, &sqkvz) || !rt_l3_slot(st, a[1], false, &scw) ||
        !rt_l3_slot(st, a[2], false, &scst) || !rt_l3_slot(st, a[3], false, &scqkv)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_PREFILL expects qkvz conv_w conv_state conv_qkv B S Hk Hv Dk Dv K_conv reset");
        return -1;
    }
    uint64_t key_dim = (uint64_t)(uint32_t)Hk * (uint64_t)(uint32_t)Dk;
    uint64_t val_dim = (uint64_t)(uint32_t)Hv * (uint64_t)(uint32_t)Dv;
    uint64_t conv_dim = 2ULL * key_dim + val_dim;
    uint64_t qkvz_dim = 2ULL * key_dim + 2ULL * val_dim;
    uint64_t bs = 0, n_qkvz = 0, n_cw = 0, n_st = 0, n_cq = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, &bs) ||
        !rt_dn_mul_u64(bs, qkvz_dim, &n_qkvz) ||
        !rt_dn_mul_u64(conv_dim, (uint64_t)(uint32_t)Kc, &n_cw) ||
        !rt_dn_mul3_u64((uint64_t)(uint32_t)B, conv_dim, (uint64_t)(uint32_t)Kc, &n_st) ||
        !rt_dn_mul_u64(bs, conv_dim, &n_cq) ||
        !rt_l3_fits(sqkvz, DT_BF16, n_qkvz) || !rt_l3_fits(scw, DT_BF16, n_cw) ||
        !rt_l3_fits(scst, DT_BF16, n_st) || !rt_l3_fits(scqkv, DT_BF16, n_cq)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_PREFILL: dtype/shape mismatch");
        return -1;
    }
    if (rt_l3_overlap(scst, scqkv) || rt_l3_overlap(scst, sqkvz) || rt_l3_overlap(scst, scw) ||
        rt_l3_overlap(scqkv, sqkvz) || rt_l3_overlap(scqkv, scw)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_PREFILL: aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = sqkvz->dev_ptr, p1 = scw->dev_ptr, p2 = scst->dev_ptr, p3 = scqkv->dev_ptr;
    uint32_t ub = (uint32_t)B, us = (uint32_t)S, uhk = (uint32_t)Hk, uhv = (uint32_t)Hv;
    uint32_t udk = (uint32_t)Dk, udv = (uint32_t)Dv, ukc = (uint32_t)Kc, urst = (uint32_t)rst;
    void *params[] = {&p0, &p1, &p2, &p3, &ub, &us, &uhk, &uhv, &udk, &udv, &ukc, &urst};
    uint64_t gx = ((uint64_t)ub * conv_dim + 255ULL) / 256ULL;
    if (gx > 0x7fffffffULL) { RT_DN_ERR("ERR_INVALID_ARG", "DN_CONV1D_SILU_PREFILL: grid overflow"); return -1; }
    return rt_dn_launch(st, RT_DN_FN_CONV1D_PREFILL, (unsigned)gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* DN_RECURRENCE_STEP conv_qkv mixed_ba A_log dt_bias state out slots|0 B S Hk Hv Dk Dv reset_state */
static int rt_dn_recurrence_step(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *scq, *sba, *sal, *sdb, *sst, *sout, *ssl;
    int B = 0, S = 0, Hk = 0, Hv = 0, Dk = 0, Dv = 0, rst = 0;
    if (!rt_parse_int(a[7], &B) || !rt_parse_int(a[8], &S) || !rt_parse_int(a[9], &Hk) ||
        !rt_parse_int(a[10], &Hv) || !rt_parse_int(a[11], &Dk) || !rt_parse_int(a[12], &Dv) ||
        !rt_parse_int(a[13], &rst) ||
        B < 1 || B > 1024 || S < 1 || S > 262144 || Hk < 1 || Hk > 128 || Hv < Hk || Hv > 256 || (Hv % Hk) != 0 ||
        !(Dk == 32 || Dk == 64 || Dk == 128) || Dv < 8 || Dv > 512 || (Dv & 7) != 0 || (rst != 0 && rst != 1) ||
        !rt_l3_slot(st, a[0], false, &scq) || !rt_l3_slot(st, a[1], false, &sba) ||
        !rt_l3_slot(st, a[2], false, &sal) || !rt_l3_slot(st, a[3], false, &sdb) ||
        !rt_l3_slot(st, a[4], false, &sst) || !rt_l3_slot(st, a[5], false, &sout) ||
        !rt_l3_slot(st, a[6], true, &ssl)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_RECURRENCE_STEP expects conv_qkv ba A_log dt_bias state out slots|0 B S Hk Hv Dk(32|64|128) Dv(%%8) reset");
        return -1;
    }
    bool a_f32 = (sal->dtype == DT_F32);
    if (!((sal->dtype == DT_BF16 || sal->dtype == DT_F32) && sdb->dtype == sal->dtype) ||
        !(sout->dtype == DT_BF16 || sout->dtype == DT_F32)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_RECURRENCE_STEP: A_log/dt_bias must match (bf16|f32) and out must be bf16|f32");
        return -1;
    }
    uint64_t conv_dim = 2ULL * (uint64_t)(uint32_t)Hk * (uint64_t)(uint32_t)Dk +
                        (uint64_t)(uint32_t)Hv * (uint64_t)(uint32_t)Dv;
    uint64_t bs = 0, n_cq = 0, n_ba = 0, n_st = 0, n_out = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, &bs) ||
        !rt_dn_mul_u64(bs, conv_dim, &n_cq) ||
        !rt_dn_mul_u64(bs, 2ULL * (uint64_t)(uint32_t)Hv, &n_ba) ||
        !rt_dn_mul4_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)Hv, (uint64_t)(uint32_t)Dv, (uint64_t)(uint32_t)Dk, &n_st) ||
        !rt_dn_mul3_u64(bs, (uint64_t)(uint32_t)Hv, (uint64_t)(uint32_t)Dv, &n_out) ||
        !rt_l3_fits(scq, DT_BF16, n_cq) || !rt_l3_fits(sba, DT_BF16, n_ba) ||
        !rt_l3_fits(sal, sal->dtype, (uint64_t)(uint32_t)Hv) || !rt_l3_fits(sdb, sdb->dtype, (uint64_t)(uint32_t)Hv) ||
        !rt_l3_fits(sst, DT_F32, n_st) || !rt_l3_fits(sout, sout->dtype, n_out) ||
        (ssl && !rt_l3_fits(ssl, DT_I32, (uint64_t)(uint32_t)B)) || !rt_dn_aligned16(sst)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_RECURRENCE_STEP: dtype/shape/alignment mismatch");
        return -1;
    }
    if (rt_l3_overlap(sst, sout) || rt_l3_overlap(sst, scq) || rt_l3_overlap(sst, sba) ||
        rt_l3_overlap(sst, sal) || rt_l3_overlap(sst, sdb) ||
        rt_l3_overlap(sout, scq) || rt_l3_overlap(sout, sba) || rt_l3_overlap(sout, sal) || rt_l3_overlap(sout, sdb) ||
        (ssl && (rt_l3_overlap(sst, ssl) || rt_l3_overlap(sout, ssl)))) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_RECURRENCE_STEP: aliasing error");
        return -1;
    }
    if ((uint64_t)(uint32_t)B * (uint64_t)(uint32_t)Hv > 65535ULL) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_RECURRENCE_STEP: B*Hv exceeds grid.y limit");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    bool out_bf16 = (sout->dtype == DT_BF16);
    int fn = (Dk == 128) ? (out_bf16 ? RT_DN_FN_REC_K128_BF16 : RT_DN_FN_REC_K128_F32)
           : (Dk == 64)  ? (out_bf16 ? RT_DN_FN_REC_K64_BF16  : RT_DN_FN_REC_K64_F32)
                         : (out_bf16 ? RT_DN_FN_REC_K32_BF16  : RT_DN_FN_REC_K32_F32);
    CUdeviceptr p0 = scq->dev_ptr, p1 = sba->dev_ptr, p2 = sal->dev_ptr, p3 = sdb->dev_ptr;
    CUdeviceptr p4 = sst->dev_ptr, p5 = sout->dev_ptr, p6 = ssl ? ssl->dev_ptr : 0;
    uint32_t ub = (uint32_t)B, us = (uint32_t)S, uhk = (uint32_t)Hk, uhv = (uint32_t)Hv;
    uint32_t udk = (uint32_t)Dk, udv = (uint32_t)Dv, urst = (uint32_t)rst, uaf = a_f32 ? 1u : 0u;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &ub, &us, &uhk, &uhv, &udk, &udv, &urst, &uaf};
    return rt_dn_launch(st, fn, (unsigned)(udv >> 3), (unsigned)(ub * uhv), 128u, params, errcode, errbuf, errsz);
}

/* DN_GATED_RMSNORM_BF16 o qkvz norm_w out T Hk Hv Dk Dv eps */
static int rt_dn_gated_rmsnorm_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *so, *sqkvz, *snw, *sout;
    int T = 0, Hk = 0, Hv = 0, Dk = 0, Dv = 0;
    char *ep = NULL;
    double eps_d = strtod(a[9], &ep);
    if (!rt_parse_int(a[4], &T) || !rt_parse_int(a[5], &Hk) || !rt_parse_int(a[6], &Hv) ||
        !rt_parse_int(a[7], &Dk) || !rt_parse_int(a[8], &Dv) ||
        T < 1 || T > (1 << 20) || Hk < 1 || Hk > 128 || Hv < Hk || Hv > 256 || (Hv % Hk) != 0 ||
        Dk < 1 || Dk > 512 || Dv < 1 || Dv > 512 || !ep || *ep || !isfinite(eps_d) || eps_d < 0.0 ||
        !rt_l3_slot(st, a[0], false, &so) || !rt_l3_slot(st, a[1], false, &sqkvz) ||
        !rt_l3_slot(st, a[2], false, &snw) || !rt_l3_slot(st, a[3], false, &sout)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_RMSNORM_BF16 expects o qkvz norm_w out T Hk Hv Dk Dv eps");
        return -1;
    }
    if (!(so->dtype == DT_BF16 || so->dtype == DT_F32)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_RMSNORM_BF16: o must be bf16 or f32");
        return -1;
    }
    uint64_t val_dim = (uint64_t)(uint32_t)Hv * (uint64_t)(uint32_t)Dv;
    uint64_t qkvz_dim = 2ULL * (uint64_t)(uint32_t)Hk * (uint64_t)(uint32_t)Dk + 2ULL * val_dim;
    uint64_t n_o = 0, n_qkvz = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)T, val_dim, &n_o) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)T, qkvz_dim, &n_qkvz) ||
        !rt_l3_fits(so, so->dtype, n_o) || !rt_l3_fits(sqkvz, DT_BF16, n_qkvz) ||
        !rt_l3_fits(snw, DT_BF16, (uint64_t)(uint32_t)Dv) || !rt_l3_fits(sout, DT_BF16, n_o)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_RMSNORM_BF16: dtype/shape mismatch");
        return -1;
    }
    if ((sout != so && rt_l3_overlap(sout, so)) || (sout == so && so->dtype != DT_BF16) ||
        rt_l3_overlap(sout, sqkvz) || rt_l3_overlap(sout, snw)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_RMSNORM_BF16: aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = so->dev_ptr, p1 = sqkvz->dev_ptr, p2 = snw->dev_ptr, p3 = sout->dev_ptr;
    uint32_t ut = (uint32_t)T, uhk = (uint32_t)Hk, uhv = (uint32_t)Hv;
    uint32_t udk = (uint32_t)Dk, udv = (uint32_t)Dv, inf = (so->dtype == DT_F32) ? 1u : 0u;
    float eps = (float)eps_d;
    void *params[] = {&p0, &p1, &p2, &p3, &ut, &uhk, &uhv, &udk, &udv, &eps, &inf};
    uint64_t gx = ((uint64_t)ut * (uint64_t)uhv + 3ULL) / 4ULL;
    if (gx > 0x7fffffffULL) { RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_RMSNORM_BF16: grid overflow"); return -1; }
    return rt_dn_launch(st, RT_DN_FN_GATED_RMSNORM, (unsigned)gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* DN_GATED_QKNORM_PROPE_KV_DECODE qkv qnw knw cos_rows sin_rows slots q_out kc vc B Hq Hkv D rot_dim bs eps */
static int rt_dn_gated_qknorm_prope_kv_decode(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sqkv, *sqnw, *sknw, *scos, *ssin, *ssl, *sqo, *skc, *svc;
    int B = 0, Hq = 0, Hkv = 0, D = 0, rot = 0, bs = 0;
    char *ep = NULL;
    double eps_d = strtod(a[15], &ep);
    if (!rt_parse_int(a[9], &B) || !rt_parse_int(a[10], &Hq) || !rt_parse_int(a[11], &Hkv) ||
        !rt_parse_int(a[12], &D) || !rt_parse_int(a[13], &rot) || !rt_parse_int(a[14], &bs) ||
        B < 1 || B > 4096 || Hq < 1 || Hq > 128 || Hkv < 1 || Hkv > Hq || (Hq % Hkv) != 0 ||
        D < 32 || D > 512 || (D & 31) != 0 || rot < 2 || rot > D || (rot & 1) != 0 || bs < 1 || bs > 256 ||
        !ep || *ep || !isfinite(eps_d) || eps_d < 0.0 ||
        !rt_l3_slot(st, a[0], false, &sqkv) || !rt_l3_slot(st, a[1], false, &sqnw) ||
        !rt_l3_slot(st, a[2], false, &sknw) || !rt_l3_slot(st, a[3], false, &scos) ||
        !rt_l3_slot(st, a[4], false, &ssin) || !rt_l3_slot(st, a[5], false, &ssl) ||
        !rt_l3_slot(st, a[6], false, &sqo) || !rt_l3_slot(st, a[7], false, &skc) ||
        !rt_l3_slot(st, a[8], false, &svc)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_DECODE: invalid args");
        return -1;
    }
    uint64_t qkv_h = 2ULL * (uint64_t)(uint32_t)Hq + 2ULL * (uint64_t)(uint32_t)Hkv;
    uint64_t n_qkv = 0, n_qo = 0, n_cs = 0;
    uint64_t kv_per_slot = (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)D;
    if (!rt_dn_mul3_u64((uint64_t)(uint32_t)B, qkv_h, (uint64_t)(uint32_t)D, &n_qkv) ||
        !rt_dn_mul3_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)Hq, (uint64_t)(uint32_t)D, &n_qo) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)(rot >> 1), &n_cs) ||
        !rt_l3_fits(sqkv, DT_BF16, n_qkv) || !rt_l3_fits(sqnw, DT_BF16, (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(sknw, DT_BF16, (uint64_t)(uint32_t)D) || !rt_l3_fits(scos, DT_F32, n_cs) ||
        !rt_l3_fits(ssin, DT_F32, n_cs) || !rt_l3_fits(ssl, DT_I32, (uint64_t)(uint32_t)B) ||
        !rt_l3_fits(sqo, DT_BF16, n_qo) || skc->dtype != DT_BF16 || svc->dtype != DT_BF16 ||
        skc->numel <= 0 || skc->numel != svc->numel || ((uint64_t)skc->numel % (kv_per_slot * (uint64_t)(uint32_t)bs)) != 0 ||
        (uint64_t)skc->numel < kv_per_slot * (uint64_t)(uint32_t)bs) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_DECODE: dtype/shape mismatch");
        return -1;
    }
    uint64_t nslots64 = skc->numel / kv_per_slot;
    if (nslots64 > 0x7fffffffULL) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_DECODE: cache slot count overflow");
        return -1;
    }
    const RtSlot *outs[] = {sqo, skc, svc};
    const RtSlot *ins[] = {sqkv, sqnw, sknw, scos, ssin, ssl};
    for (int i = 0; i < 3; ++i) {
        for (int j = i + 1; j < 3; ++j) {
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_DECODE: outputs must be distinct");
                return -1;
            }
        }
        for (int j = 0; j < 6; ++j) {
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_DECODE: output overlaps input");
                return -1;
            }
        }
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = sqkv->dev_ptr, p1 = sqnw->dev_ptr, p2 = sknw->dev_ptr, p3 = scos->dev_ptr;
    CUdeviceptr p4 = ssin->dev_ptr, p5 = ssl->dev_ptr, p6 = sqo->dev_ptr, p7 = skc->dev_ptr, p8 = svc->dev_ptr;
    uint32_t ub = (uint32_t)B, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t urot = (uint32_t)rot, ubs = (uint32_t)bs, unsl = (uint32_t)nslots64;
    float eps = (float)eps_d;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &p7, &p8, &ub, &uhq, &uhkv, &ud, &urot, &ubs, &unsl, &eps};
    unsigned gx = (unsigned)(((uint64_t)ub * (uint64_t)(uhq + 2u * uhkv) + 3ULL) / 4ULL);
    return rt_dn_launch(st, RT_DN_FN_QKNORM_PROPE_KV_DEC, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* DN_GATED_QKNORM_PROPE_KV_PREFILL qkv qnw knw cos_tab sin_tab slots q_out kc vc B S Hq Hkv D rot_dim bs eps */
static int rt_dn_gated_qknorm_prope_kv_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sqkv, *sqnw, *sknw, *scos, *ssin, *ssl, *sqo, *skc, *svc;
    int B = 0, S = 0, Hq = 0, Hkv = 0, D = 0, rot = 0, bs = 0;
    char *ep = NULL;
    double eps_d = strtod(a[16], &ep);
    if (!rt_parse_int(a[9], &B) || !rt_parse_int(a[10], &S) || !rt_parse_int(a[11], &Hq) ||
        !rt_parse_int(a[12], &Hkv) || !rt_parse_int(a[13], &D) || !rt_parse_int(a[14], &rot) ||
        !rt_parse_int(a[15], &bs) ||
        B < 1 || B > 1024 || S < 1 || S > 262144 || Hq < 1 || Hq > 128 || Hkv < 1 || Hkv > Hq || (Hq % Hkv) != 0 ||
        D < 32 || D > 512 || (D & 31) != 0 || rot < 2 || rot > D || (rot & 1) != 0 || bs < 1 || bs > 256 ||
        !ep || *ep || !isfinite(eps_d) || eps_d < 0.0 ||
        !rt_l3_slot(st, a[0], false, &sqkv) || !rt_l3_slot(st, a[1], false, &sqnw) ||
        !rt_l3_slot(st, a[2], false, &sknw) || !rt_l3_slot(st, a[3], false, &scos) ||
        !rt_l3_slot(st, a[4], false, &ssin) || !rt_l3_slot(st, a[5], false, &ssl) ||
        !rt_l3_slot(st, a[6], false, &sqo) || !rt_l3_slot(st, a[7], false, &skc) ||
        !rt_l3_slot(st, a[8], false, &svc)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_PREFILL: invalid args");
        return -1;
    }
    uint64_t T = 0, n_qkv = 0, n_qo = 0, n_cs = 0;
    uint64_t qkv_h = 2ULL * (uint64_t)(uint32_t)Hq + 2ULL * (uint64_t)(uint32_t)Hkv;
    uint64_t kv_per_slot = (uint64_t)(uint32_t)Hkv * (uint64_t)(uint32_t)D;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, &T) ||
        !rt_dn_mul3_u64(T, qkv_h, (uint64_t)(uint32_t)D, &n_qkv) ||
        !rt_dn_mul3_u64(T, (uint64_t)(uint32_t)Hq, (uint64_t)(uint32_t)D, &n_qo) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)S, (uint64_t)(uint32_t)(rot >> 1), &n_cs) ||
        !rt_l3_fits(sqkv, DT_BF16, n_qkv) || !rt_l3_fits(sqnw, DT_BF16, (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(sknw, DT_BF16, (uint64_t)(uint32_t)D) || !rt_l3_fits(scos, DT_F32, n_cs) ||
        !rt_l3_fits(ssin, DT_F32, n_cs) || !rt_l3_fits(ssl, DT_I32, T) ||
        !rt_l3_fits(sqo, DT_BF16, n_qo) || skc->dtype != DT_BF16 || svc->dtype != DT_BF16 ||
        skc->numel <= 0 || skc->numel != svc->numel || ((uint64_t)skc->numel % (kv_per_slot * (uint64_t)(uint32_t)bs)) != 0 ||
        (uint64_t)skc->numel < kv_per_slot * (uint64_t)(uint32_t)bs) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_PREFILL: dtype/shape mismatch");
        return -1;
    }
    uint64_t nslots64 = skc->numel / kv_per_slot;
    if (nslots64 > 0x7fffffffULL) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_PREFILL: cache slot count overflow");
        return -1;
    }
    const RtSlot *outs[] = {sqo, skc, svc};
    const RtSlot *ins[] = {sqkv, sqnw, sknw, scos, ssin, ssl};
    for (int i = 0; i < 3; ++i) {
        for (int j = i + 1; j < 3; ++j) {
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_PREFILL: outputs must be distinct");
                return -1;
            }
        }
        for (int j = 0; j < 6; ++j) {
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_PREFILL: output overlaps input");
                return -1;
            }
        }
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr p0 = sqkv->dev_ptr, p1 = sqnw->dev_ptr, p2 = sknw->dev_ptr, p3 = scos->dev_ptr;
    CUdeviceptr p4 = ssin->dev_ptr, p5 = ssl->dev_ptr, p6 = sqo->dev_ptr, p7 = skc->dev_ptr, p8 = svc->dev_ptr;
    uint32_t ub = (uint32_t)B, us = (uint32_t)S, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t urot = (uint32_t)rot, ubs = (uint32_t)bs, unsl = (uint32_t)nslots64;
    float eps = (float)eps_d;
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &p5, &p6, &p7, &p8, &ub, &us, &uhq, &uhkv, &ud, &urot, &ubs, &unsl, &eps};
    uint64_t gx = (T * (uint64_t)(uhq + 2u * uhkv) + 3ULL) / 4ULL;
    if (gx > 0x7fffffffULL) { RT_DN_ERR("ERR_INVALID_ARG", "DN_GATED_QKNORM_PROPE_KV_PREFILL: grid overflow"); return -1; }
    return rt_dn_launch(st, RT_DN_FN_QKNORM_PROPE_KV_PRE, (unsigned)gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* DN_PAGED_ATTN_GATED_DECODE q qkv|0 kc vc bt attn_len part_o part_m part_l out B Hq Hkv D bs mbps max_splits scale */
static int rt_dn_paged_attn_gated_decode(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sq, *sqkv, *skc, *svc, *sbt, *sal, *spo, *spm, *spl, *sout;
    int B = 0, Hq = 0, Hkv = 0, D = 0, bs = 0, mbps = 0, msp = 0;
    char *ep = NULL;
    double sc_d = strtod(a[17], &ep);
    if (!rt_parse_int(a[10], &B) || !rt_parse_int(a[11], &Hq) || !rt_parse_int(a[12], &Hkv) ||
        !rt_parse_int(a[13], &D) || !rt_parse_int(a[14], &bs) || !rt_parse_int(a[15], &mbps) ||
        !rt_parse_int(a[16], &msp) ||
        B < 1 || B > 1024 || Hq < 1 || Hq > 128 || Hkv < 1 || Hkv > Hq || (Hq % Hkv) != 0 ||
        !(D == 64 || D == 128 || D == 256) || bs < 1 || bs > 256 || mbps < 1 || mbps > 65536 ||
        msp < 1 || msp > 32 || !ep || *ep || !isfinite(sc_d) || sc_d <= 0.0 ||
        !rt_l3_slot(st, a[0], false, &sq) || !rt_l3_slot(st, a[1], true, &sqkv) ||
        !rt_l3_slot(st, a[2], false, &skc) || !rt_l3_slot(st, a[3], false, &svc) ||
        !rt_l3_slot(st, a[4], false, &sbt) || !rt_l3_slot(st, a[5], false, &sal) ||
        !rt_l3_slot(st, a[6], false, &spo) || !rt_l3_slot(st, a[7], false, &spm) ||
        !rt_l3_slot(st, a[8], false, &spl) || !rt_l3_slot(st, a[9], false, &sout)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_PAGED_ATTN_GATED_DECODE: invalid args");
        return -1;
    }
    uint64_t bhq = 0, n_q = 0, n_bt = 0, n_pm = 0, n_po = 0, n_qkv = 0, kv_per_blk = 0;
    uint64_t qkv_h = 2ULL * (uint64_t)(uint32_t)Hq + 2ULL * (uint64_t)(uint32_t)Hkv;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)Hq, &bhq) || bhq > 65535ULL ||
        !rt_dn_mul_u64(bhq, (uint64_t)(uint32_t)D, &n_q) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)mbps, &n_bt) ||
        !rt_dn_mul_u64(bhq, (uint64_t)(uint32_t)msp, &n_pm) ||
        !rt_dn_mul_u64(n_pm, (uint64_t)(uint32_t)D, &n_po) ||
        !rt_dn_mul3_u64((uint64_t)(uint32_t)Hkv, (uint64_t)(uint32_t)bs, (uint64_t)(uint32_t)D, &kv_per_blk) ||
        kv_per_blk == 0u ||
        (sqkv && !rt_dn_mul3_u64((uint64_t)(uint32_t)B, qkv_h, (uint64_t)(uint32_t)D, &n_qkv)) ||
        !rt_l3_fits(sq, DT_BF16, n_q) || (sqkv && !rt_l3_fits(sqkv, DT_BF16, n_qkv)) ||
        skc->dtype != DT_BF16 || svc->dtype != DT_BF16 || skc->numel <= 0 || skc->numel != svc->numel ||
        (uint64_t)skc->numel < kv_per_blk || ((uint64_t)skc->numel % kv_per_blk) != 0u ||
        !rt_dn_aligned16(sq) || !rt_dn_aligned16(skc) || !rt_dn_aligned16(svc) ||
        !rt_l3_fits(sbt, DT_I32, n_bt) || !rt_l3_fits(sal, DT_I32, (uint64_t)(uint32_t)B) ||
        !rt_l3_fits(spo, DT_F32, n_po) || !rt_l3_fits(spm, DT_F32, n_pm) ||
        !rt_l3_fits(spl, DT_F32, n_pm) || !rt_l3_fits(sout, DT_BF16, n_q)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_PAGED_ATTN_GATED_DECODE: dtype/shape mismatch");
        return -1;
    }
    uint64_t max_blocks64 = (uint64_t)skc->numel / kv_per_blk;
    if (max_blocks64 < 1u || max_blocks64 > UINT32_MAX) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_PAGED_ATTN_GATED_DECODE: cache block count overflow");
        return -1;
    }
    const RtSlot *pa_outs[] = {sout, spo, spm, spl};
    const RtSlot *pa_ins[] = {sq, sqkv, skc, svc, sbt, sal};
    for (int i = 0; i < 4; ++i) {
        for (int j = i + 1; j < 4; ++j) {
            if (rt_l3_overlap(pa_outs[i], pa_outs[j])) {
                RT_DN_ERR("ERR_INVALID_ARG", "DN_PAGED_ATTN_GATED_DECODE: aliasing error");
                return -1;
            }
        }
        for (int j = 0; j < 6; ++j) {
            if (pa_ins[j] && rt_l3_overlap(pa_outs[i], pa_ins[j])) {
                RT_DN_ERR("ERR_INVALID_ARG", "DN_PAGED_ATTN_GATED_DECODE: aliasing error");
                return -1;
            }
        }
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    int fn = (D == 256) ? RT_DN_FN_PA_SPLIT_D256 : (D == 128) ? RT_DN_FN_PA_SPLIT_D128 : RT_DN_FN_PA_SPLIT_D64;
    CUdeviceptr pq = sq->dev_ptr, pqkv = sqkv ? sqkv->dev_ptr : 0, pkc = skc->dev_ptr, pvc = svc->dev_ptr;
    CUdeviceptr pbt = sbt->dev_ptr, pal = sal->dev_ptr, ppo = spo->dev_ptr, ppm = spm->dev_ptr;
    CUdeviceptr ppl = spl->dev_ptr, pout = sout->dev_ptr;
    uint32_t ub = (uint32_t)B, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv, ud = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, umbps = (uint32_t)mbps, umsp = (uint32_t)msp, umb = (uint32_t)max_blocks64;
    float sc = (float)sc_d;
    void *p1[] = {&pq, &pkc, &pvc, &pbt, &pal, &ppo, &ppm, &ppl, &ub, &uhq, &uhkv, &ud, &ubs, &umbps, &umsp, &umb, &sc};
    if (rt_dn_launch(st, fn, (unsigned)umsp, (unsigned)bhq, 128u, p1, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&ppo, &ppm, &ppl, &pqkv, &pout, &ub, &uhq, &uhkv, &ud, &umsp};
    return rt_dn_launch(st, RT_DN_FN_PA_REDUCE_GATE, (unsigned)bhq, 1u, 128u, p2, errcode, errbuf, errsz);
}

/* DN_CAUSAL_ATTN_GATED_PREFILL q qkv|0 kc vc bt out B S Hq Hkv D bs mbps scale */
static int rt_dn_causal_attn_gated_prefill(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sq, *sqkv, *skc, *svc, *sbt, *sout;
    int B = 0, S = 0, Hq = 0, Hkv = 0, D = 0, bs = 0, mbps = 0;
    char *ep = NULL;
    double sc_d = strtod(a[13], &ep);
    if (!rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &S) || !rt_parse_int(a[8], &Hq) ||
        !rt_parse_int(a[9], &Hkv) || !rt_parse_int(a[10], &D) || !rt_parse_int(a[11], &bs) ||
        !rt_parse_int(a[12], &mbps) ||
        B < 1 || B > 1024 || S < 1 || S > 262144 || Hq < 1 || Hq > 128 || Hkv < 1 || Hkv > Hq || (Hq % Hkv) != 0 ||
        !(D == 64 || D == 128 || D == 256) || bs < 1 || bs > 256 || mbps < 1 || mbps > 65536 ||
        (uint64_t)(uint32_t)S > (uint64_t)(uint32_t)mbps * (uint64_t)(uint32_t)bs ||
        !ep || *ep || !isfinite(sc_d) || sc_d <= 0.0 ||
        !rt_l3_slot(st, a[0], false, &sq) || !rt_l3_slot(st, a[1], true, &sqkv) ||
        !rt_l3_slot(st, a[2], false, &skc) || !rt_l3_slot(st, a[3], false, &svc) ||
        !rt_l3_slot(st, a[4], false, &sbt) || !rt_l3_slot(st, a[5], false, &sout)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CAUSAL_ATTN_GATED_PREFILL: invalid args");
        return -1;
    }
    uint64_t T = 0, bhq = 0, n_q = 0, n_bt = 0, n_qkv = 0, kv_per_blk = 0;
    uint64_t qkv_h = 2ULL * (uint64_t)(uint32_t)Hq + 2ULL * (uint64_t)(uint32_t)Hkv;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)S, &T) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)Hq, &bhq) || bhq > 65535ULL ||
        !rt_dn_mul3_u64(T, (uint64_t)(uint32_t)Hq, (uint64_t)(uint32_t)D, &n_q) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)mbps, &n_bt) ||
        !rt_dn_mul3_u64((uint64_t)(uint32_t)Hkv, (uint64_t)(uint32_t)bs, (uint64_t)(uint32_t)D, &kv_per_blk) ||
        kv_per_blk == 0u ||
        (sqkv && !rt_dn_mul3_u64(T, qkv_h, (uint64_t)(uint32_t)D, &n_qkv)) ||
        !rt_l3_fits(sq, DT_BF16, n_q) || (sqkv && !rt_l3_fits(sqkv, DT_BF16, n_qkv)) ||
        skc->dtype != DT_BF16 || svc->dtype != DT_BF16 || skc->numel <= 0 || skc->numel != svc->numel ||
        (uint64_t)skc->numel < kv_per_blk || ((uint64_t)skc->numel % kv_per_blk) != 0u ||
        !rt_l3_fits(sbt, DT_I32, n_bt) || !rt_l3_fits(sout, DT_BF16, n_q)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CAUSAL_ATTN_GATED_PREFILL: dtype/shape mismatch");
        return -1;
    }
    uint64_t max_blocks64 = (uint64_t)skc->numel / kv_per_blk;
    if (max_blocks64 < 1u || max_blocks64 > UINT32_MAX) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CAUSAL_ATTN_GATED_PREFILL: cache block count overflow");
        return -1;
    }
    if (rt_l3_overlap(sout, sq) || (sqkv && rt_l3_overlap(sout, sqkv)) ||
        rt_l3_overlap(sout, skc) || rt_l3_overlap(sout, svc) || rt_l3_overlap(sout, sbt)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_CAUSAL_ATTN_GATED_PREFILL: aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    int fn = (D == 256) ? RT_DN_FN_CAUSAL_PRE_D256 : (D == 128) ? RT_DN_FN_CAUSAL_PRE_D128 : RT_DN_FN_CAUSAL_PRE_D64;
    CUdeviceptr pq = sq->dev_ptr, pqkv = sqkv ? sqkv->dev_ptr : 0, pkc = skc->dev_ptr, pvc = svc->dev_ptr;
    CUdeviceptr pbt = sbt->dev_ptr, pout = sout->dev_ptr;
    uint32_t ub = (uint32_t)B, us = (uint32_t)S, uhq = (uint32_t)Hq, uhkv = (uint32_t)Hkv;
    uint32_t ud = (uint32_t)D, ubs = (uint32_t)bs, umbps = (uint32_t)mbps, umb = (uint32_t)max_blocks64;
    float sc = (float)sc_d;
    void *params[] = {&pq, &pqkv, &pkc, &pvc, &pbt, &pout, &ub, &us, &uhq, &uhkv, &ud, &ubs, &umbps, &umb, &sc};
    unsigned gx = (unsigned)((us + 3u) / 4u);
    return rt_dn_launch(st, fn, gx, (unsigned)bhq, 128u, params, errcode, errbuf, errsz);
}

/* DN_MOE_ROUTER_GEMV_BF16 x w out T E D (out may be f32 or bf16; E <= 512) */
static int rt_dn_moe_router_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *w, *out;
    int T = 0, E = 0, D = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &E) || !rt_parse_int(a[5], &D) ||
        T < 1 || T > 65535 || E < 1 || E > 512 || D < 8 || D > 65536 || (D & 7) != 0 ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &w) || !rt_l3_slot(st, a[2], false, &out)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_ROUTER_GEMV_BF16 expects x w out T E(<=512) D(%%8)");
        return -1;
    }
    if (!(out->dtype == DT_F32 || out->dtype == DT_BF16)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_ROUTER_GEMV_BF16: out must be f32 or bf16");
        return -1;
    }
    uint64_t td = 0, ed = 0, te = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)D, &td) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)E, (uint64_t)(uint32_t)D, &ed) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)E, &te) ||
        !rt_l3_fits(x, DT_BF16, td) || !rt_l3_fits(w, DT_BF16, ed) || !rt_l3_fits(out, out->dtype, te) ||
        !rt_dn_aligned16(x) || !rt_dn_aligned16(w) || rt_l3_overlap(out, x) || rt_l3_overlap(out, w)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_ROUTER_GEMV_BF16: dtype/shape/alignment/aliasing mismatch");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pw = w->dev_ptr, po = out->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, ud = (uint32_t)D;
    uint32_t ob = (out->dtype == DT_BF16) ? 1u : 0u;
    void *params[] = {&px, &pw, &po, &ut, &ue, &ud, &ob};
    return rt_dn_launch(st, RT_DN_FN_ROUTER_GEMV, (unsigned)ue, (unsigned)ut, 64u, params, errcode, errbuf, errsz);
}

/* DN_MOE_ROUTE_TOPK logits topk_ids topk_weights T E K_top norm_topk (E <= 512, K_top <= 16) */
static int rt_dn_moe_route_topk(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *lg, *ids, *wts;
    int T = 0, E = 0, K_top = 0, norm = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &E) || !rt_parse_int(a[5], &K_top) || !rt_parse_int(a[6], &norm) ||
        T < 1 || T > (1 << 20) || E < 1 || E > 512 || K_top < 1 || K_top > 16 || K_top > E || (norm != 0 && norm != 1) ||
        !rt_l3_slot(st, a[0], false, &lg) || !rt_l3_slot(st, a[1], false, &ids) || !rt_l3_slot(st, a[2], false, &wts)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_ROUTE_TOPK expects logits topk_ids topk_weights T E(<=512) K_top(<=16) norm(0|1)");
        return -1;
    }
    uint64_t te = 0, tk = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)E, &te) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)K_top, &tk) ||
        !rt_l3_fits(lg, DT_F32, te) || !rt_l3_fits(ids, DT_I32, tk) || !rt_l3_fits(wts, DT_F32, tk) ||
        rt_l3_overlap(ids, wts) || rt_l3_overlap(ids, lg) || rt_l3_overlap(wts, lg)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_ROUTE_TOPK: dtype/shape/aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pl = lg->dev_ptr, pi = ids->dev_ptr, pw = wts->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, uk = (uint32_t)K_top, un = (uint32_t)norm;
    void *params[] = {&pl, &pi, &pw, &ut, &ue, &uk, &un};
    unsigned gx = (unsigned)((ut + 3u) / 4u);
    return rt_dn_launch(st, RT_DN_FN_ROUTE_TOPK, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* DN_MOE_GROUP topk_ids exp_offsets sorted_pairs T E K_top (E <= 512) */
static int rt_dn_moe_group(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ids, *offs, *pairs;
    int T = 0, E = 0, K_top = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &E) || !rt_parse_int(a[5], &K_top) ||
        T < 1 || T > (1 << 18) || E < 1 || E > 512 || K_top < 1 || K_top > 16 ||
        !rt_l3_slot(st, a[0], false, &ids) || !rt_l3_slot(st, a[1], false, &offs) || !rt_l3_slot(st, a[2], false, &pairs)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_GROUP expects topk_ids exp_offsets sorted_pairs T E(<=512) K_top(<=16)");
        return -1;
    }
    uint64_t tk = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)K_top, &tk) ||
        !rt_l3_fits(ids, DT_I32, tk) ||
        !(rt_l3_fits(offs, DT_U32, (uint64_t)(uint32_t)E + 1ULL) || rt_l3_fits(offs, DT_I32, (uint64_t)(uint32_t)E + 1ULL)) ||
        !(rt_l3_fits(pairs, DT_U32, tk) || rt_l3_fits(pairs, DT_I32, tk)) ||
        rt_l3_overlap(offs, pairs) || rt_l3_overlap(offs, ids) || rt_l3_overlap(pairs, ids)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_GROUP: dtype/shape/aliasing error");
        return -1;
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = ids->dev_ptr, po = offs->dev_ptr, pp = pairs->dev_ptr;
    uint32_t ut = (uint32_t)T, ue = (uint32_t)E, uk = (uint32_t)K_top;
    void *params[] = {&pi, &po, &pp, &ut, &ue, &uk};
    return rt_dn_launch(st, RT_DN_FN_GROUP_TOKENS, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* DN_MOE_W4_GATE_UP_SILU x packed_gu scales_gu topk_ids offs|0 pairs|0 inter T I D E K_top (E <= 512) */
static int rt_dn_moe_w4_gate_up_silu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *pgu, *sgu, *ids, *offs, *pairs, *inter;
    int T = 0, I = 0, D = 0, E = 0, K_top = 0;
    if (!rt_parse_int(a[7], &T) || !rt_parse_int(a[8], &I) || !rt_parse_int(a[9], &D) ||
        !rt_parse_int(a[10], &E) || !rt_parse_int(a[11], &K_top) ||
        T < 1 || T > (1 << 16) || I < 8 || I > 65536 || (I & 7) != 0 ||
        D < 128 || D > 65536 || (D & 127) != 0 || E < 1 || E > 512 || K_top < 1 || K_top > 16 ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &pgu) ||
        !rt_l3_slot(st, a[2], false, &sgu) || !rt_l3_slot(st, a[3], false, &ids) ||
        !rt_l3_slot(st, a[4], true, &offs) || !rt_l3_slot(st, a[5], true, &pairs) ||
        !rt_l3_slot(st, a[6], false, &inter)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_GATE_UP_SILU expects x packed_gu scales_gu ids offs|0 pairs|0 inter T I(%%8) D(%%128) E(<=512) K_top");
        return -1;
    }
    uint64_t p_per_e = rt_w4t_packed_words((uint32_t)(2 * I), (uint32_t)D);
    uint64_t p_words = 0, s_elems = 0, td = 0, tk = 0, tki = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)E, p_per_e, &p_words) ||
        !rt_dn_mul3_u64((uint64_t)(uint32_t)E, (uint64_t)(uint32_t)(2 * I), (uint64_t)(uint32_t)(D / 128), &s_elems) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)D, &td) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)K_top, &tk) ||
        !rt_dn_mul_u64(tk, (uint64_t)(uint32_t)I, &tki) ||
        !rt_l3_fits(x, DT_BF16, td) || !rt_l3_fits(pgu, DT_U32, p_words) || !rt_l3_fits(sgu, DT_F32, s_elems) ||
        !rt_l3_fits(ids, DT_I32, tk) || !rt_l3_fits(inter, DT_BF16, tki) ||
        !rt_dn_aligned16(pgu) || !rt_dn_aligned16(x) ||
        rt_l3_overlap(inter, x) || rt_l3_overlap(inter, pgu) || rt_l3_overlap(inter, sgu) || rt_l3_overlap(inter, ids)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_GATE_UP_SILU: dtype/shape/alignment/aliasing mismatch");
        return -1;
    }
    bool grouped = (offs != NULL || pairs != NULL) && T > 4;
    if (grouped) {
        if (!offs || !pairs ||
            !(rt_l3_fits(offs, DT_U32, (uint64_t)(uint32_t)E + 1ULL) || rt_l3_fits(offs, DT_I32, (uint64_t)(uint32_t)E + 1ULL)) ||
            !(rt_l3_fits(pairs, DT_U32, tk) || rt_l3_fits(pairs, DT_I32, tk)) ||
            rt_l3_overlap(offs, pairs) || rt_l3_overlap(inter, offs) || rt_l3_overlap(inter, pairs) ||
            rt_l3_overlap(offs, x) || rt_l3_overlap(offs, pgu) || rt_l3_overlap(offs, sgu) || rt_l3_overlap(offs, ids) ||
            rt_l3_overlap(pairs, x) || rt_l3_overlap(pairs, pgu) || rt_l3_overlap(pairs, sgu) || rt_l3_overlap(pairs, ids)) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_GATE_UP_SILU: invalid group buffers");
            return -1;
        }
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pp = pgu->dev_ptr, ps = sgu->dev_ptr, pi = ids->dev_ptr, po = inter->dev_ptr;
    uint32_t ut = (uint32_t)T, ui = (uint32_t)I, ud = (uint32_t)D, ue = (uint32_t)E, uk = (uint32_t)K_top;
    if (!grouped) {
        if (tk > 65535ULL) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_GATE_UP_SILU: direct path requires T*K_top <= 65535");
            return -1;
        }
        void *params[] = {&px, &pp, &ps, &pi, &po, &ut, &ui, &ud, &ue, &uk};
        unsigned gx = (unsigned)(((ui >> 3) + 1u) / 2u);
        return rt_dn_launch(st, RT_DN_FN_GU_DIRECT, gx, (unsigned)tk, 64u, params, errcode, errbuf, errsz);
    }
    CUdeviceptr pof = offs->dev_ptr, ppr = pairs->dev_ptr;
    void *gp[] = {&pi, &pof, &ppr, &ut, &ue, &uk};
    if (rt_dn_launch(st, RT_DN_FN_GROUP_TOKENS, 1u, 1u, 256u, gp, errcode, errbuf, errsz) < 0) return -1;
    void *params[] = {&px, &pp, &ps, &pof, &ppr, &po, &ut, &ui, &ud, &ue, &uk};
    unsigned gx = (unsigned)(((ui >> 3) + 3u) / 4u);
    return rt_dn_launch(st, RT_DN_FN_GU_GROUPED, gx, (unsigned)ue, 128u, params, errcode, errbuf, errsz);
}

/* DN_MOE_W4_DOWN_ACC inter packed_dn scales_dn ids wts offs|0 pairs|0 down_tmp|0 out T D I E K_top (E <= 512) */
static int rt_dn_moe_w4_down_acc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *inter, *pdn, *sdn, *ids, *wts, *offs, *pairs, *dtmp, *out;
    int T = 0, D = 0, I = 0, E = 0, K_top = 0;
    if (!rt_parse_int(a[9], &T) || !rt_parse_int(a[10], &D) || !rt_parse_int(a[11], &I) ||
        !rt_parse_int(a[12], &E) || !rt_parse_int(a[13], &K_top) ||
        T < 1 || T > 65535 || D < 16 || D > 65536 || (D & 15) != 0 ||
        I < 128 || I > 65536 || (I & 127) != 0 || E < 1 || E > 512 || K_top < 1 || K_top > 16 ||
        !rt_l3_slot(st, a[0], false, &inter) || !rt_l3_slot(st, a[1], false, &pdn) ||
        !rt_l3_slot(st, a[2], false, &sdn) || !rt_l3_slot(st, a[3], false, &ids) ||
        !rt_l3_slot(st, a[4], false, &wts) || !rt_l3_slot(st, a[5], true, &offs) ||
        !rt_l3_slot(st, a[6], true, &pairs) || !rt_l3_slot(st, a[7], true, &dtmp) ||
        !rt_l3_slot(st, a[8], false, &out)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_DOWN_ACC expects inter packed_dn scales_dn ids wts offs|0 pairs|0 down_tmp|0 out T D(%%16) I(%%128) E(<=512) K_top");
        return -1;
    }
    uint64_t p_per_e = rt_w4t_packed_words((uint32_t)D, (uint32_t)I);
    uint64_t p_words = 0, s_elems = 0, tk = 0, tki = 0, td = 0, tkd = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)E, p_per_e, &p_words) ||
        !rt_dn_mul3_u64((uint64_t)(uint32_t)E, (uint64_t)(uint32_t)D, (uint64_t)(uint32_t)(I / 128), &s_elems) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)K_top, &tk) ||
        !rt_dn_mul_u64(tk, (uint64_t)(uint32_t)I, &tki) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)T, (uint64_t)(uint32_t)D, &td) ||
        !rt_dn_mul_u64(tk, (uint64_t)(uint32_t)D, &tkd) ||
        !rt_l3_fits(inter, DT_BF16, tki) || !rt_l3_fits(pdn, DT_U32, p_words) || !rt_l3_fits(sdn, DT_F32, s_elems) ||
        !rt_l3_fits(ids, DT_I32, tk) || !rt_l3_fits(wts, DT_F32, tk) || !rt_l3_fits(out, DT_BF16, td) ||
        !rt_dn_aligned16(pdn) || !rt_dn_aligned16(inter) ||
        rt_l3_overlap(out, inter) || rt_l3_overlap(out, pdn) || rt_l3_overlap(out, sdn) ||
        rt_l3_overlap(out, ids) || rt_l3_overlap(out, wts)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_DOWN_ACC: dtype/shape/alignment/aliasing mismatch");
        return -1;
    }
    bool grouped = (offs != NULL || pairs != NULL || dtmp != NULL) && T > 4;
    if (grouped) {
        if (!offs || !pairs || !dtmp ||
            !(rt_l3_fits(offs, DT_U32, (uint64_t)(uint32_t)E + 1ULL) || rt_l3_fits(offs, DT_I32, (uint64_t)(uint32_t)E + 1ULL)) ||
            !(rt_l3_fits(pairs, DT_U32, tk) || rt_l3_fits(pairs, DT_I32, tk)) ||
            !rt_l3_fits(dtmp, DT_F32, tkd) ||
            rt_l3_overlap(dtmp, out) || rt_l3_overlap(dtmp, inter) || rt_l3_overlap(dtmp, pdn) ||
            rt_l3_overlap(dtmp, sdn) || rt_l3_overlap(dtmp, ids) || rt_l3_overlap(dtmp, wts) ||
            rt_l3_overlap(dtmp, offs) || rt_l3_overlap(dtmp, pairs) ||
            rt_l3_overlap(out, offs) || rt_l3_overlap(out, pairs)) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_DOWN_ACC: invalid grouped workspace");
            return -1;
        }
    }
    if (!rt_dn_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = inter->dev_ptr, pp = pdn->dev_ptr, ps = sdn->dev_ptr;
    CUdeviceptr pi = ids->dev_ptr, pw = wts->dev_ptr, po = out->dev_ptr;
    uint32_t ut = (uint32_t)T, ud = (uint32_t)D, ui = (uint32_t)I, ue = (uint32_t)E, uk = (uint32_t)K_top;
    if (!grouped) {
        if (ut > 65535u) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_MOE_W4_DOWN_ACC: direct path requires T <= 65535");
            return -1;
        }
        void *params[] = {&px, &pp, &ps, &pi, &pw, &po, &ut, &ud, &ui, &ue, &uk};
        return rt_dn_launch(st, RT_DN_FN_DN_DIRECT, (unsigned)(ud >> 3), (unsigned)ut, 128u, params, errcode, errbuf, errsz);
    }
    CUdeviceptr pof = offs->dev_ptr, ppr = pairs->dev_ptr, pdt = dtmp->dev_ptr;
    void *params[] = {&px, &pp, &ps, &pw, &pof, &ppr, &pdt, &ut, &ud, &ui, &ue, &uk};
    unsigned gx = (unsigned)(((ud >> 3) + 3u) / 4u);
    if (rt_dn_launch(st, RT_DN_FN_DN_GROUPED, gx, (unsigned)ue, 128u, params, errcode, errbuf, errsz) < 0) return -1;
    void *rp[] = {&pdt, &po, &ut, &ud, &uk};
    unsigned rgx = (unsigned)((ud + 255u) / 256u);
    return rt_dn_launch(st, RT_DN_FN_REDUCE_TOPK, rgx, (unsigned)ut, 256u, rp, errcode, errbuf, errsz);
}

/* DN_LOAD_MOE_LAYER_W4 fid layer_idx E I D gu_packed gu_scales dn_packed dn_scales (E <= 512) */
static int rt_dn_load_moe_layer_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_DN_ERR("ERR_CAPTURE", "DN_LOAD_MOE_LAYER_W4 cannot run during CUDA Graph capture");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    int layer_idx = 0, E = 0, I = 0, D = 0;
    RtSlot *pgu, *sgu, *pdn, *sdn;
    if (!f || !rt_parse_int(a[1], &layer_idx) || !rt_parse_int(a[2], &E) ||
        !rt_parse_int(a[3], &I) || !rt_parse_int(a[4], &D) ||
        layer_idx < 0 || E < 1 || E > 512 || I < 128 || I > 65536 || (I & 127) != 0 ||
        D < 128 || D > 65536 || (D & 127) != 0 ||
        !rt_l3_slot(st, a[5], false, &pgu) || !rt_l3_slot(st, a[6], false, &sgu) ||
        !rt_l3_slot(st, a[7], false, &pdn) || !rt_l3_slot(st, a[8], false, &sdn)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4 expects fid layer E(<=512) I(%%128) D(%%128) pgu sgu pdn sdn");
        return -1;
    }
    uint32_t uI = (uint32_t)I, uD = (uint32_t)D, u2I = 2u * uI, g32 = 128u;
    uint64_t gu_words_e = rt_w4t_packed_words(u2I, uD);
    uint64_t dn_words_e = rt_w4t_packed_words(uD, uI);
    uint64_t gu_sc_e = (uint64_t)u2I * (uint64_t)(uD / 128u);
    uint64_t dn_sc_e = (uint64_t)uD * (uint64_t)(uI / 128u);
    uint64_t n_pgu = 0, n_sgu = 0, n_pdn = 0, n_sdn = 0;
    if (!rt_dn_mul_u64((uint64_t)(uint32_t)E, gu_words_e, &n_pgu) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)E, gu_sc_e, &n_sgu) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)E, dn_words_e, &n_pdn) ||
        !rt_dn_mul_u64((uint64_t)(uint32_t)E, dn_sc_e, &n_sdn) ||
        !rt_l3_fits(pgu, DT_U32, n_pgu) || !rt_l3_fits(sgu, DT_F32, n_sgu) ||
        !rt_l3_fits(pdn, DT_U32, n_pdn) || !rt_l3_fits(sdn, DT_F32, n_sdn) ||
        !rt_dn_aligned16(pgu) || !rt_dn_aligned16(pdn) ||
        rt_l3_overlap(pgu, sgu) || rt_l3_overlap(pgu, pdn) || rt_l3_overlap(pgu, sdn) ||
        rt_l3_overlap(sgu, pdn) || rt_l3_overlap(sgu, sdn) || rt_l3_overlap(pdn, sdn)) {
        RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: destination buffer shape/alignment/aliasing mismatch");
        return -1;
    }
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz))
        return -1;

    uint64_t max_raw_bytes = (uint64_t)uI * (uint64_t)uD * 4u;
    uint64_t max_code_words = (uint64_t)u2I * (uint64_t)(uD / 8u);
    uint64_t dn_code_words = (uint64_t)uD * (uint64_t)(uI / 8u);
    if (dn_code_words > max_code_words) max_code_words = dn_code_words;

    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t raw_alloc = 0, cbuf_alloc = 0, err_alloc = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)max_raw_bytes, &raw, &raw_alloc) &&
              rt_cuda_alloc_dev(st, (size_t)(max_code_words * 4u), &cbuf, &cbuf_alloc) &&
              rt_cuda_alloc_dev(st, 4, &err, &err_alloc);
    if (!ok) {
        RT_DN_ERR("ERR_OOM", "DN_LOAD_MOE_LAYER_W4: temporary device buffer allocation failed");
    }
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_DN_ERR("ERR_CUDA", "DN_LOAD_MOE_LAYER_W4: cuMemsetD32Async failed");
        ok = false;
    }

    /* Single O(ntensors) prefix scan to index all E experts' gate/up/down tensors (avoids 3*E*N linear scans). */
    int idx_g[512], idx_u[512], idx_d[512];
    for (int e = 0; e < E; ++e) { idx_g[e] = -1; idx_u[e] = -1; idx_d[e] = -1; }
    char pfx[96];
    int pfx_len = snprintf(pfx, sizeof(pfx), "model.layers.%d.mlp.experts.", layer_idx);
    if (pfx_len > 0 && (size_t)pfx_len < sizeof(pfx)) {
        for (uint32_t ti = 0; ti < f->n; ++ti) {
            const char *nm = f->tensors[ti].name;
            if (!nm || strncmp(nm, pfx, (size_t)pfx_len) != 0) continue;
            const char *p = nm + pfx_len;
            if (*p < '0' || *p > '9') continue;
            int eid = 0;
            while (*p >= '0' && *p <= '9') {
                eid = eid * 10 + (*p - '0');
                if (eid >= E) { eid = -1; break; }
                ++p;
            }
            if (eid < 0 || eid >= E || *p != '.') continue;
            ++p;
            if (strcmp(p, "gate_proj.weight") == 0) idx_g[eid] = (int)ti;
            else if (strcmp(p, "up_proj.weight") == 0) idx_u[eid] = (int)ti;
            else if (strcmp(p, "down_proj.weight") == 0) idx_d[eid] = (int)ti;
        }
    }

    for (int e = 0; ok && e < E; ++e) {
        int ig = idx_g[e], iu = idx_u[e], id = idx_d[e];
        if (ig < 0 || iu < 0 || id < 0) {
            RT_DN_ERR("ERR_NOT_FOUND", "DN_LOAD_MOE_LAYER_W4: missing expert %d weight in layer %d", e, layer_idx);
            ok = false;
            break;
        }
        const RtStTensor *tg = &f->tensors[ig], *tu = &f->tensors[iu], *td = &f->tensors[id];
        int rtg = rt_st_dtypes[tg->dtype].rt, rtu = rt_st_dtypes[tu->dtype].rt, rtd = rt_st_dtypes[td->dtype].rt;
        int sg_dt = rtg >= 0 ? rt_st_float_code((RtDtype)rtg) : -1;
        int su_dt = rtu >= 0 ? rt_st_float_code((RtDtype)rtu) : -1;
        int sd_dt = rtd >= 0 ? rt_st_float_code((RtDtype)rtd) : -1;
        if (tg->rank != 2 || tu->rank != 2 || td->rank != 2 || sg_dt < 0 || su_dt < 0 || sd_dt < 0 ||
            tg->shape[0] != uI || tg->shape[1] != uD || tu->shape[0] != uI || tu->shape[1] != uD ||
            td->shape[0] != uD || td->shape[1] != uI) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: bad shape/dtype for expert %d layer %d", e, layer_idx);
            ok = false;
            break;
        }
        CUdeviceptr dst_pgu = pgu->dev_ptr + (uint64_t)(uint32_t)e * gu_words_e * 4u;
        CUdeviceptr dst_sgu = sgu->dev_ptr + (uint64_t)(uint32_t)e * gu_sc_e * 4u;
        CUdeviceptr dst_pdn = pdn->dev_ptr + (uint64_t)(uint32_t)e * dn_words_e * 4u;
        CUdeviceptr dst_sdn = sdn->dev_ptr + (uint64_t)(uint32_t)e * dn_sc_e * 4u;

        const RtStShard *shg = &f->shards[tg->shard];
        ok = rt_st_upload(st, s, shg, shg->data_off + tg->begin, tg->end - tg->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sg_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        const RtStShard *shu = &f->shards[tu->shard];
        if (ok) ok = rt_st_upload(st, s, shu, shu->data_off + tu->begin, tu->end - tu->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = uI;
            void *qp[] = {&raw, &su_dt, &cbuf, &dst_sgu, &uI, &uD, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uI * (uD / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pgu, &u2I, &uD, &uD};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, gu_words_e, pp, errcode, errbuf, errsz) > 0;
        }

        const RtStShard *shd = &f->shards[td->shard];
        if (ok) ok = rt_st_upload(st, s, shd, shd->data_off + td->begin, td->end - td->begin, raw, NULL, errcode, errbuf, errsz);
        if (ok) {
            uint32_t roff = 0u;
            void *qp[] = {&raw, &sd_dt, &cbuf, &dst_sdn, &uD, &uI, &g32, &roff, &err};
            ok = rt_st_launch(st, s->fn_quant, (uint64_t)uD * (uI / g32) * 32u, qp, errcode, errbuf, errsz) > 0;
        }
        if (ok) {
            void *pp[] = {&cbuf, &dst_pdn, &uD, &uI, &uI};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, dn_words_e, pp, errcode, errbuf, errsz) > 0;
        }
    }

    uint32_t flag = 0;
    if (ok) {
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_DN_ERR("ERR_SESSION_POISONED", "DN_LOAD_MOE_LAYER_W4: error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_DN_ERR("ERR_INVALID_ARG", "DN_LOAD_MOE_LAYER_W4: non-finite expert weights in layer %d", layer_idx);
            ok = false;
        }
    } else if (!st->poisoned && (raw || cbuf || err)) {
        (void)rt_cuda_sync(st);
    }
    if (raw) rt_cuda_free_dev(st, raw, raw_alloc);
    if (cbuf) rt_cuda_free_dev(st, cbuf, cbuf_alloc);
    if (err) rt_cuda_free_dev(st, err, err_alloc);
    if (ok) s->tensors_loaded += (uint64_t)(uint32_t)E * 3u;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a DN_ verb. */
static int rt_cuda_deltanet_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "DN_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"DN_PREPARE", 0},
        {"DN_ADD_ZCRMSNORM_BF16", 8},
        {"DN_ADD_GATED_SHARED_ZCRMSNORM_BF16", 11},
        {"DN_CONV1D_SILU_DECODE", 11},
        {"DN_CONV1D_SILU_PREFILL", 12},
        {"DN_RECURRENCE_STEP", 14},
        {"DN_GATED_RMSNORM_BF16", 10},
        {"DN_GATED_QKNORM_PROPE_KV_DECODE", 16},
        {"DN_GATED_QKNORM_PROPE_KV_PREFILL", 17},
        {"DN_PAGED_ATTN_GATED_DECODE", 18},
        {"DN_CAUSAL_ATTN_GATED_PREFILL", 14},
        {"DN_MOE_ROUTER_GEMV_BF16", 6},
        {"DN_MOE_ROUTE_TOPK", 7},
        {"DN_MOE_GROUP", 6},
        {"DN_MOE_W4_GATE_UP_SILU", 12},
        {"DN_MOE_W4_DOWN_ACC", 14},
        {"DN_LOAD_MOE_LAYER_W4", 9},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_DN_ERR("ERR_PARSE", "unknown DN verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_DN_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_DN_ERR("ERR_UNSUPPORTED", "DN kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:
            return rt_dn_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1:  return rt_dn_add_zcrmsnorm_bf16(st, a, errcode, errbuf, errsz);
        case 2:  return rt_dn_add_gated_shared_zcrmsnorm_bf16(st, a, errcode, errbuf, errsz);
        case 3:  return rt_dn_conv1d_silu_decode(st, a, errcode, errbuf, errsz);
        case 4:  return rt_dn_conv1d_silu_prefill(st, a, errcode, errbuf, errsz);
        case 5:  return rt_dn_recurrence_step(st, a, errcode, errbuf, errsz);
        case 6:  return rt_dn_gated_rmsnorm_bf16(st, a, errcode, errbuf, errsz);
        case 7:  return rt_dn_gated_qknorm_prope_kv_decode(st, a, errcode, errbuf, errsz);
        case 8:  return rt_dn_gated_qknorm_prope_kv_prefill(st, a, errcode, errbuf, errsz);
        case 9:  return rt_dn_paged_attn_gated_decode(st, a, errcode, errbuf, errsz);
        case 10: return rt_dn_causal_attn_gated_prefill(st, a, errcode, errbuf, errsz);
        case 11: return rt_dn_moe_router_gemv(st, a, errcode, errbuf, errsz);
        case 12: return rt_dn_moe_route_topk(st, a, errcode, errbuf, errsz);
        case 13: return rt_dn_moe_group(st, a, errcode, errbuf, errsz);
        case 14: return rt_dn_moe_w4_gate_up_silu(st, a, errcode, errbuf, errsz);
        case 15: return rt_dn_moe_w4_down_acc(st, a, errcode, errbuf, errsz);
        default: return rt_dn_load_moe_layer_w4(st, a, errcode, errbuf, errsz);
    }
}

#endif /* ALIEN_ML_RT_CUDA_DELTANET_H */
