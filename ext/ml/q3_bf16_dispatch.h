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
 *
 * Validation and grid planning: ext/ml/kernels/w5a_cuda_plan_leaves.aln.
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_HAVE_W5A_LEAVES
#error "ext/ml/q3_bf16_dispatch.h requires -DALIEN_ML_HAVE_W5A_LEAVES + w5a_cuda_plan_leaves.o"
#endif

#include <stddef.h>
#include <stdint.h>
#include "q3_bf16_moe_ptx.h"

enum {
    RT_Q3_BF16_FN_GU_SILU = 0,
    RT_Q3_BF16_FN_DN_ACC = 1,
    RT_Q3_BF16_FN_COUNT = 2
};

typedef struct {
    int64_t kind, t_dim, k, e, ff, d;
} W5aQ3Req;
typedef struct {
    int64_t gx, gy;
} W5aQ3Out;
_Static_assert(sizeof(W5aQ3Req) == 48 && offsetof(W5aQ3Req, d) == 40 && sizeof(W5aQ3Out) == 16, "W5aQ3 ABI");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_BF16 == 8, "W5aQ3 enum pin");

extern int64_t w5a_cp_q3_bf16_plan(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen,
                                   uint8_t *out, int64_t olen);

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

/* Shared validator/launcher for Q3_MOE_BF16_GATE_UP_SILU (kind=0) and Q3_MOE_BF16_DOWN_ACC (kind=1).
 * Leaf uses 64-bit arithmetic to avoid signed overflow on 2*FF. */
static int rt_q3_bf16_run(RtState *st, int kind, char **a, char *errcode, char *errbuf, size_t errsz) {
    const int ns = kind == 0 ? 4 : 5;
    const char *verb = kind == 0 ? "Q3_MOE_BF16_GATE_UP_SILU" : "Q3_MOE_BF16_DOWN_ACC";
    const char *expect = kind == 0
        ? "Q3_MOE_BF16_GATE_UP_SILU expects x eids w_gu act T K(<=16) E(<=256) FF(<=65536,%8) D(<=65536,%8)"
        : "Q3_MOE_BF16_DOWN_ACC expects act eids weights w_dn y T K(<=16) E(<=256) FF(<=65536,%8) D(<=65536,%8)";
    RtSlot *s[5];
    W5aSlot ws[5];
    int d[5] = {0};
    bool ok = true;
    for (int i = 0; ok && i < 5; ++i) ok = rt_parse_int(a[ns + i], &d[i]);
    for (int i = 0; ok && i < ns; ++i) {
        ok = rt_l3_slot(st, a[i], false, &s[i]);
        if (ok) ws[i] = (W5aSlot){1, (int64_t)s[i]->dtype, s[i]->numel, (uint64_t)s[i]->dev_ptr, (uint64_t)s[i]->nbytes};
    }
    W5aQ3Req req = {kind, d[0], d[1], d[2], d[3], d[4]};
    W5aQ3Out pl = {0};
    int64_t rc = ok ? w5a_cp_q3_bf16_plan((const uint8_t *)&req, (int64_t)sizeof(req),
                                          (const uint8_t *)ws, (int64_t)(ns * (int)sizeof(W5aSlot)),
                                          (uint8_t *)&pl, (int64_t)sizeof(pl))
                    : -1;
    if (rc < 0) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        if (rc == -1) {
            RT_Q3_ERR("ERR_INVALID_ARG", "%s", expect);
        } else if (rc == -2) {
            RT_Q3_ERR("ERR_INVALID_ARG", "Q3_MOE_BF16_GATE_UP_SILU: T*K exceeds gridDim.y limit 65535");
        } else {
            RT_Q3_ERR("ERR_INVALID_ARG", "%s: dtype/shape/aliasing mismatch", verb);
        }
        return -1;
    }
    if (!rt_q3_bf16_ensure_module(st, errcode, errbuf, errsz)) return -1;
    /* Pin handle slots during CUDA Graph capture. */
    if (st->cu.is_capturing) {
        uint64_t hs[5];
        bool pok = true;
        for (int i = 0; pok && i < ns; ++i) pok = rt_parse_u64(a[i], &hs[i]);
        if (!pok || !rt_cuda_flash_capture_slots(st, hs, ns, errcode, errbuf, errsz)) {
            rt_cgraph_mark_failed(st);
            RT_Q3_ERR("ERR_INVALID_ARG", "%s: capture slot pin failed", verb);
            return -1;
        }
    }
    CUdeviceptr p0 = s[0]->dev_ptr, p1 = s[1]->dev_ptr, p2 = s[2]->dev_ptr, p3 = s[3]->dev_ptr;
    CUdeviceptr p4 = ns == 5 ? s[4]->dev_ptr : 0;
    uint32_t ut = (uint32_t)d[0], uk = (uint32_t)d[1], ue = (uint32_t)d[2], uf = (uint32_t)d[3], ud = (uint32_t)d[4];
    /* Grid.x for FF/D tiles (up to 2^31-1), grid.y for T*K or T slots (verified <= 65535). */
    if (kind == 0) {
        void *params[] = {&p0, &p1, &p2, &p3, &ut, &uk, &ue, &uf, &ud};
        return rt_q3_bf16_launch(st, RT_Q3_BF16_FN_GU_SILU, (unsigned)pl.gx, (unsigned)pl.gy, 128u,
                                 params, errcode, errbuf, errsz);
    }
    void *params[] = {&p0, &p1, &p2, &p3, &p4, &ut, &uk, &ue, &uf, &ud};
    return rt_q3_bf16_launch(st, RT_Q3_BF16_FN_DN_ACC, (unsigned)pl.gx, (unsigned)pl.gy, 128u,
                             params, errcode, errbuf, errsz);
}

/* Q3_MOE_BF16_GATE_UP_SILU x eids w_gu act T K E FF D */
static int rt_q3_moe_bf16_gate_up_silu(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    return rt_q3_bf16_run(st, 0, a, errcode, errbuf, errsz);
}

/* Q3_MOE_BF16_DOWN_ACC act eids weights w_dn y T K E FF D */
static int rt_q3_moe_bf16_down_acc(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    return rt_q3_bf16_run(st, 1, a, errcode, errbuf, errsz);
}
