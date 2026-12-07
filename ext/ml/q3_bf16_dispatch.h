/* -------------------------------------------------------------------------
 * BF16 Active-Expert MoE kernels: pure BF16 weights, 128-bit coalesced loads,
 * 0 B stack/spill, 100% CUDA Graph capturable (zero host D2H copies).
 *
 * RPC verbs:
 *   Q3_MOE_BF16_GATE_UP_SILU x eids w_gu act T K E FF D
 *   Q3_MOE_BF16_DOWN_ACC act eids weights w_dn y T K E FF D
 *
 * CUDA C reference source: ext/ml/q3_bf16_moe_ptx.h header comment.
 * Compiled via nvcc 12.8 -arch=compute_80 -ptx -O3, .version pinned to 7.0.
 * ptxas 12.8 & 13.0, sm_80 & sm_90: 0 bytes stack, 0 spill stores, 0 spill loads.
 *
 * Q3_MOE_BF16_GATE_UP_SILU:
 *   Grid (ceil(FF/32), T*K), Block 128 (4 warps, 8 outputs/warp, 4 lanes/output).
 *   Each warp computes 8 FF outputs sharing x via L1; gate_j + up_j dot over D,
 *   SiLU(gate) * up written as bf16.
 *
 * Q3_MOE_BF16_DOWN_ACC:
 *   Grid (ceil(D/8), T), Block 128 (4 warps, each handles K/4 experts).
 *   Per-expert weighted dot over FF, 4-warp shared-memory reduction to bf16.
 * ------------------------------------------------------------------------- */

#include "q3_bf16_moe_ptx.h"

enum {
    RT_Q3_BF16_FN_GU_SILU = 0,
    RT_Q3_BF16_FN_DN_ACC = 1,
    RT_Q3_BF16_FN_COUNT = 2
};

/* Loads the BF16 MoE PTX module into the per-session CUmodule. */
static bool rt_q3_bf16_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.q3_bf16_mod) return true;
    if (!rt_l3_supported(st)) {
        RT_Q3_ERR("ERR_UNSUPPORTED", "Q3 BF16 MoE kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_PREPARE must be called before CUDA Graph capture");
        return false;
    }
    static const char *const names[RT_Q3_BF16_FN_COUNT] = {
        "q3_moe_bf16_gate_up_silu",
        "q3_moe_bf16_down_acc"
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_Q3_BF16_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_Q3_ERR("ERR_CUDA", "loading Q3 BF16 MoE PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_Q3_BF16_FN_COUNT];
    for (int i = 0; i < RT_Q3_BF16_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_Q3_ERR("ERR_CUDA", "missing Q3 BF16 MoE kernel %s: %d", names[i], r);
            return false;
        }
    }
    memcpy(st->cu.q3_bf16_fn, fn, sizeof(fn));
    st->cu.q3_bf16_mod = mod;
    return true;
}

/* Launches a Q3 BF16 MoE kernel; marks graph failed on error. */
static int rt_q3_bf16_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                             char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.q3_bf16_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_Q3_ERR("ERR_CUDA", "Q3 BF16 MoE kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Q3_MOE_BF16_GATE_UP_SILU x eids w_gu act T K E FF D */
static int rt_q3_moe_bf16_gate_up_silu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *eids, *wgu, *act;
    int T = 0, K = 0, E = 0, FF = 0, D = 0;
    if (!rt_parse_int(a[4], &T) || !rt_parse_int(a[5], &K) || !rt_parse_int(a[6], &E) ||
        !rt_parse_int(a[7], &FF) || !rt_parse_int(a[8], &D) ||
        T < 1 || T > 65535 || K < 1 || K > 16 || E < 1 || E > 256 ||
        FF < 8 || FF > 65536 || (FF & 7) || D < 8 || D > 65536 || (D & 7) ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &eids) ||
        !rt_l3_slot(st, a[2], false, &wgu) || !rt_l3_slot(st, a[3], false, &act)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_GATE_UP_SILU expects x eids w_gu act T K(<=16) E(<=256) FF(<=65536,%%8) D(<=65536,%%8)");
        return -1;
    }
    uint64_t total = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    if (total > 65535u) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_GATE_UP_SILU: T*K exceeds gridDim.y limit 65535");
        return -1;
    }
    /* Use uint64_t to avoid signed overflow on 2*FF. */
    uint64_t uff64 = (uint64_t)(uint32_t)FF;
    if (!rt_l3_fits(x, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(eids, DT_I32, total) ||
        !rt_l3_fits(wgu, DT_BF16, (uint64_t)(uint32_t)E * (2u * uff64) * (uint64_t)(uint32_t)D) ||
        !rt_l3_fits(act, DT_BF16, total * uff64) ||
        rt_l3_overlap(act, x) || rt_l3_overlap(act, eids) || rt_l3_overlap(act, wgu)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_GATE_UP_SILU: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_q3_bf16_ensure_module(st, errcode, errbuf, errsz)) return -1;
    /* Pin handle slots during CUDA Graph capture. */
    if (st->cu.is_capturing) {
        uint64_t hs[4];
        if (!rt_parse_u64(a[0], &hs[0]) || !rt_parse_u64(a[1], &hs[1]) ||
            !rt_parse_u64(a[2], &hs[2]) || !rt_parse_u64(a[3], &hs[3]) ||
            !rt_cuda_flash_capture_slots(st, hs, 4, errcode, errbuf, errsz)) {
            rt_cgraph_mark_failed(st);
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_GATE_UP_SILU: capture slot pin failed");
            return -1;
        }
    }
    CUdeviceptr px = x->dev_ptr, pe = eids->dev_ptr, pw = wgu->dev_ptr, pa = act->dev_ptr;
    uint32_t ut = (uint32_t)T, uk = (uint32_t)K, ue = (uint32_t)E, uf = (uint32_t)FF, ud = (uint32_t)D;
    void *params[] = {&px, &pe, &pw, &pa, &ut, &uk, &ue, &uf, &ud};
    /* Grid.x for FF tiles (up to 2^31-1), grid.y for T*K slots (verified <= 65535). */
    unsigned gx = ((unsigned)uf + 31u) / 32u;
    unsigned gy = (unsigned)(uint32_t)total;
    return rt_q3_bf16_launch(st, RT_Q3_BF16_FN_GU_SILU, gx, gy, 128u, params, errcode, errbuf, errsz);
}

/* Q3_MOE_BF16_DOWN_ACC act eids weights w_dn y T K E FF D */
static int rt_q3_moe_bf16_down_acc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *act, *eids, *wts, *wdn, *y;
    int T = 0, K = 0, E = 0, FF = 0, D = 0;
    if (!rt_parse_int(a[5], &T) || !rt_parse_int(a[6], &K) || !rt_parse_int(a[7], &E) ||
        !rt_parse_int(a[8], &FF) || !rt_parse_int(a[9], &D) ||
        T < 1 || T > 65535 || K < 1 || K > 16 || E < 1 || E > 256 ||
        FF < 8 || FF > 65536 || (FF & 7) || D < 8 || D > 65536 || (D & 7) ||
        !rt_l3_slot(st, a[0], false, &act) || !rt_l3_slot(st, a[1], false, &eids) ||
        !rt_l3_slot(st, a[2], false, &wts) || !rt_l3_slot(st, a[3], false, &wdn) ||
        !rt_l3_slot(st, a[4], false, &y)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_DOWN_ACC expects act eids weights w_dn y T K(<=16) E(<=256) FF(<=65536,%%8) D(<=65536,%%8)");
        return -1;
    }
    uint64_t total = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    uint64_t uff64 = (uint64_t)(uint32_t)FF;
    if (!rt_l3_fits(act, DT_BF16, total * uff64) ||
        !rt_l3_fits(eids, DT_I32, total) ||
        !rt_l3_fits(wts, DT_F32, total) ||
        !rt_l3_fits(wdn, DT_BF16, (uint64_t)(uint32_t)E * (uint64_t)(uint32_t)D * uff64) ||
        !rt_l3_fits(y, DT_BF16, (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)D) ||
        rt_l3_overlap(y, act) || rt_l3_overlap(y, eids) || rt_l3_overlap(y, wts) || rt_l3_overlap(y, wdn)) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_DOWN_ACC: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_q3_bf16_ensure_module(st, errcode, errbuf, errsz)) return -1;
    if (st->cu.is_capturing) {
        uint64_t hs[5];
        if (!rt_parse_u64(a[0], &hs[0]) || !rt_parse_u64(a[1], &hs[1]) ||
            !rt_parse_u64(a[2], &hs[2]) || !rt_parse_u64(a[3], &hs[3]) ||
            !rt_parse_u64(a[4], &hs[4]) ||
            !rt_cuda_flash_capture_slots(st, hs, 5, errcode, errbuf, errsz)) {
            rt_cgraph_mark_failed(st);
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_DOWN_ACC: capture slot pin failed");
            return -1;
        }
    }
    CUdeviceptr pa = act->dev_ptr, pe = eids->dev_ptr, pw = wts->dev_ptr, pd = wdn->dev_ptr, py = y->dev_ptr;
    uint32_t ut = (uint32_t)T, uk = (uint32_t)K, ue = (uint32_t)E, uf = (uint32_t)FF, ud = (uint32_t)D;
    void *params[] = {&pa, &pe, &pw, &pd, &py, &ut, &uk, &ue, &uf, &ud};
    unsigned gx = ((unsigned)ud + 7u) / 8u;
    return rt_q3_bf16_launch(st, RT_Q3_BF16_FN_DN_ACC, gx, (unsigned)ut, 128u, params, errcode, errbuf, errsz);
}
