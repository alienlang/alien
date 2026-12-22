#ifndef ALIEN_ML_RT_CUDA_QWEN3_TP8_H
#define ALIEN_ML_RT_CUDA_QWEN3_TP8_H

/* -------------------------------------------------------------------------
 * Wave 6: expert-parallel (EP) helper for the Qwen3-MoE TP x EP engine (lib/ml/qwen3_tp8.aln).
 *
 * Every rank routes every token over all E experts (the router and its input are replicated, so the top-K IDs and
 * weights are bit-identical on every rank) but holds only experts [e0, e0 + El). Q3_EP_LOCALIZE rewrites the global
 * top-K IDs into local slots: e0 <= id < e0 + El -> id - e0, anything else -> 0x7fffffff, which every Q3 MoE kernel
 * skips (e >= E). The local MoE then produces this rank's partial [T, D] sum and one all-reduce over the EP group
 * completes it. With a grouped-path workspace (dtmp, [T * K, D] f32) it also zeroes the rows of non-local pairs, since
 * the grouped down kernel writes only local rows and the top-K reduction sums all K rows.
 *
 * RPC verb (stream-ordered, CUDA-Graph capturable once the module is loaded, e.g. by Q3_EP_PREPARE):
 *   Q3_EP_PREPARE
 *   Q3_EP_LOCALIZE ids out dtmp|0 T K e0 El D
 *
 * Pure-Alien PTX overlay (rt_cuda_qwen3_tp8_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_qwen3_tp8.aln
 * (PTX 7.0, sm_80+; 0 .local).
 * ------------------------------------------------------------------------- */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_qwen3_tp8_ptx.h"
#endif

typedef struct {
    CUmodule mod;
    CUfunction localize;
} RtQ3EpState;

#define RT_Q3EP_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

/* Loads the EP module once per session (never during a capture). */
static bool rt_q3ep_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtQ3EpState *q = (RtQ3EpState *)st->q3ep_state;
    if (q && q->mod) return true;
    if (st->cu.is_capturing) {
        RT_Q3EP_ERR("ERR_INVALID_ARG", "Q3_EP module must be loaded before CUDA Graph capture (Q3_EP_PREPARE)");
        return false;
    }
    if (!q) {
        q = (RtQ3EpState *)calloc(1, sizeof(*q));
        if (!q) {
            RT_Q3EP_ERR("ERR_OOM", "Q3_EP state allocation failed");
            return false;
        }
        st->q3ep_state = q;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_Q3EP_ERR("ERR_NO_CUDA", "Q3_EP built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_Q3EP_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod ||
        st->cu.cuModuleGetFunction(&q->localize, mod, "q3ep_localize") != CUDA_SUCCESS) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        RT_Q3EP_ERR("ERR_CUDA", "Q3_EP module load failed");
        return false;
    }
    q->mod = mod;
    return true;
#endif
}

/* Q3_EP_LOCALIZE ids out dtmp|0 T K e0 El D */
static int rt_q3ep_localize(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ids, *out, *dtmp;
    int T = 0, K = 0, e0 = 0, el = 0, D = 0;
    if (!rt_parse_int(a[3], &T) || !rt_parse_int(a[4], &K) || !rt_parse_int(a[5], &e0) || !rt_parse_int(a[6], &el) ||
        !rt_parse_int(a[7], &D) || T < 1 || T > (1 << 20) || K < 1 || K > 16 || e0 < 0 || e0 > 4096 || el < 1 ||
        el > 256 || D < 1 || D > 65536 ||
        !rt_l3_slot(st, a[0], false, &ids) || !rt_l3_slot(st, a[1], false, &out) || !rt_l3_slot(st, a[2], true, &dtmp)) {
        RT_Q3EP_ERR("ERR_INVALID_ARG", "Q3_EP_LOCALIZE expects ids out dtmp|0 T K(1..16) e0 El(1..256) D");
        return -1;
    }
    uint64_t total = (uint64_t)(uint32_t)T * (uint64_t)(uint32_t)K;
    if (total > 0x7fffffffu || !rt_l3_fits(ids, DT_I32, total) || !rt_l3_fits(out, DT_I32, total) ||
        rt_l3_overlap(ids, out) ||
        (dtmp && !rt_l3_fits(dtmp, DT_F32, total * (uint64_t)(uint32_t)D)) ||
        (dtmp && (rt_l3_overlap(dtmp, ids) || rt_l3_overlap(dtmp, out)))) {
        RT_Q3EP_ERR("ERR_INVALID_ARG", "Q3_EP_LOCALIZE: distinct i32 ids/out[T*K], f32 dtmp[T*K*D] required");
        return -1;
    }
    if (!rt_q3ep_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = ids->dev_ptr, po = out->dev_ptr, pd = dtmp ? dtmp->dev_ptr : 0;
    uint32_t ut = (uint32_t)total, ue0 = (uint32_t)e0, uel = (uint32_t)el, ud = (uint32_t)D;
    void *params[] = {&pi, &po, &pd, &ut, &ue0, &uel, &ud};
    unsigned gx = dtmp ? (unsigned)((ud + 255u) / 256u) : 1u, gy = ut < 65535u ? (unsigned)ut : 65535u;
    if (gx > 16u) gx = 16u;
    RtQ3EpState *q = (RtQ3EpState *)st->q3ep_state;
    if (st->cu.cuLaunchKernel(q->localize, gx, gy, 1, 256, 1, 1, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS) {
        RT_Q3EP_ERR("ERR_CUDA", "Q3_EP_LOCALIZE launch failed");
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a Q3_EP_ verb. */
static int rt_cuda_qwen3_tp8_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                          size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "Q3_EP_", 6) != 0) return 0;
    payload[0] = '\0';
    if (!rt_l3_supported(st)) {
        RT_Q3EP_ERR("ERR_UNSUPPORTED", "Q3_EP verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (strcmp(verb, "Q3_EP_PREPARE") == 0 && ntoks == 3) return rt_q3ep_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "Q3_EP_LOCALIZE") == 0 && ntoks == 3 + 8) return rt_q3ep_localize(st, toks + 3, errcode, errbuf, errsz);
    RT_Q3EP_ERR("ERR_PARSE", "unknown Q3_EP verb or wrong argument count");
    return -1;
}

/* Session teardown: unloads the EP module. */
static void rt_q3ep_cleanup(RtState *st) {
    RtQ3EpState *q = st ? (RtQ3EpState *)st->q3ep_state : NULL;
    if (!q) return;
    if (q->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(q->mod);
    } else if (q->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)q->mod);
    }
    free(q);
    st->q3ep_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_QWEN3_TP8_H */
