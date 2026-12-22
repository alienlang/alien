#ifndef ALIEN_ML_RT_FFI_JAGGED_H
#define ALIEN_ML_RT_FFI_JAGGED_H

/* V1 handle bindings for the Tensor Core kernels in rt_cuda_jagged_bmm_attn.h.
 * This does not handle the separate RPCs in rt_cuda_jagged_attn.h.
 * Include in alien_ml_rt.c; RtState owns a zero-initialized void *jba_state.
 * Call rt_jba_shutdown before rt_cuda_shutdown, including on FFI destroy.
 *
 * These verbs are synchronous and eager-only. They drain runtime producers,
 * snapshot CSR offsets on the selected runtime stream, validate the snapshot,
 * and wait for all launches before returning. No graph can keep our scratch
 * alive or replay against unchecked offsets. External DLPack streams/slots
 * are not accepted. As with other RPCs, a consumer of an exported runtime
 * buffer must finish its own writes before handing the buffer back.
 *
 * The runtime has no FP8 dtype tags: FP8 slots must have dtype u8 and contain
 * the format explicitly named in the command. Forward Q/K/V are BF16 or E4M3;
 * FP8 backward reads E4M3 Q/K/V and E5M2 dO and writes BF16 gradients.
 *
 * JBA_ATTN_FWD q k v cu_q cu_k out lse in_fmt out_fmt H Hkv D mode eff_scale out_scale
 * JBA_ATTN_BWD q k v cu_q cu_k out lse dout delta dq dk dv in_fmt H Hkv D mode
 *              qk_scale dp_scale dq_scale dk_scale dv_scale o_do_scale
 * JBA_DENSE_BMM x y offsets out in_fmt out_fmt K N trans_y silu ab_scale out_inv_scale
 * Tensor arguments are session handles. LSE is optional in forward; out,
 * LSE and delta are optional in HSTU backward (0 = absent). No payload on OK.
 */
#include <stddef.h>
#include "rt_cuda_jagged_bmm_attn.h"

static bool rt_streams_drain_all(RtState *st, bool teardown);

typedef struct {
    RtJagBmmAttnState engine;
    CUdeviceptr offsets;
    size_t offsets_bytes;
} RtJbaState;

typedef struct {
    char *code;
    char *msg;
    size_t msg_size;
} RtJbaError;

static bool rt_jba_fail(RtJbaError e, const char *code, const char *msg) {
    strcpy(e.code, code);
    snprintf(e.msg, e.msg_size, "%s", msg);
    return false;
}

static void rt_jba_shutdown(RtState *st) {
    RtJbaState *s = st->jba_state;
    if (!s) return;
    /* Normal RPCs leave no launches in flight. If FFI could not bind this
     * context for teardown or capture exit is unconfirmed, only host metadata is freed. */
    if (st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck && s->offsets &&
        st->cu.cuMemFree_v2) {
        (void)st->cu.cuMemFree_v2(s->offsets);
    }
    rt_cuda_jag_bmm_attn_free(st, &s->engine);
    free(s);
    st->jba_state = NULL;
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t dev_ptr;
    int64_t numel;
    uint64_t nbytes;
    uint64_t alloc_bytes;
    uint32_t dtype;
    uint32_t flags;
} RtJbaW4eSlot;

typedef struct {
    int64_t count;
    int64_t total;
    int64_t prev;
    int64_t max_len;
    int64_t is_first;
} RtJbaW4eScan;

typedef struct {
    int64_t bwd;
    int64_t in_fmt;
    int64_t out_fmt;
    int64_t h;
    int64_t hkv;
    int64_t d;
    int64_t mode;
} RtJbaW4eAttnReq;

typedef struct {
    int64_t in_fmt;
    int64_t out_fmt;
    int64_t k;
    int64_t n;
    int64_t trans;
    int64_t silu;
} RtJbaW4eBmmReq;

typedef struct {
    int64_t v0;
    int64_t v1;
    int64_t v2;
    int64_t err_slot;
} RtJbaW4eOut;

_Static_assert(sizeof(RtJbaW4eSlot) == 40u && offsetof(RtJbaW4eSlot, numel) == 8u &&
               offsetof(RtJbaW4eSlot, alloc_bytes) == 24u && offsetof(RtJbaW4eSlot, dtype) == 32u &&
               offsetof(RtJbaW4eSlot, flags) == 36u, "W4eSlot ABI pin");
_Static_assert(sizeof(RtJbaW4eScan) == 40u && offsetof(RtJbaW4eScan, is_first) == 32u, "JbaScan ABI pin");
_Static_assert(sizeof(RtJbaW4eAttnReq) == 56u && offsetof(RtJbaW4eAttnReq, mode) == 48u, "JbaAttnReq ABI pin");
_Static_assert(sizeof(RtJbaW4eBmmReq) == 48u && offsetof(RtJbaW4eBmmReq, silu) == 40u, "JbaBmmReq ABI pin");
_Static_assert(sizeof(RtJbaW4eOut) == 32u && offsetof(RtJbaW4eOut, err_slot) == 24u, "JbaPlanOut ABI pin");

extern int64_t w4e_as_jba_fmt_id(const uint8_t *s, int64_t n);
extern int64_t w4e_as_jba_grid_ok(int64_t batch, int64_t cols, int64_t len, int64_t tile);
extern int64_t w4e_as_jba_scan_chunk(const uint8_t *buf, int64_t blen, uint8_t *st, int64_t slen);
extern int64_t w4e_as_jba_plan_attn(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen,
                                    uint8_t *out, int64_t olen);
extern int64_t w4e_as_jba_plan_bmm(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen,
                                   uint8_t *out, int64_t olen);

static bool rt_jba_ready(RtState *st, RtJbaError e) {
    if (st->poisoned) return rt_jba_fail(e, "ERR_SESSION_POISONED", "jagged Tensor Core session is poisoned");
    if (!st->is_cuda || !st->cu.loaded)
        return rt_jba_fail(e, "ERR_UNSUPPORTED", "jagged Tensor Core operations require CUDA");
    if (st->cu.is_capturing || st->dlpack_stream_active)
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged Tensor Core operations require an eager runtime stream");
    if (!st->cu.ctx || !st->cu.cuMemcpyDtoDAsync_v2)
        return rt_jba_fail(e, "ERR_UNSUPPORTED", "jagged Tensor Core operations require CUDA async device copies");
    if (st->cu.cuCtxGetCurrent) {
        CUcontext current = NULL;
        if (st->cu.cuCtxGetCurrent(&current) != CUDA_SUCCESS || current != st->cu.ctx)
            return rt_jba_fail(e, "ERR_CUDA", "jagged Tensor Core CUDA context is not current");
    }
    return true;
}

static bool rt_jba_scale(const char *str, float *out) {
    char *end;
    float val = strtof(str, &end);
    if (end == str || *end || !isfinite(val)) return false;
    *out = val;
    return true;
}

static bool rt_jba_pack_slots(RtState *st, char **a, unsigned count, RtSlot **slots, RtJbaW4eSlot *desc, RtJbaError e) {
    memset(desc, 0, count * sizeof(*desc));
    for (unsigned i = 0; i < count; ++i) {
        uint64_t h = 0;
        if (!rt_parse_u64(a[i], &h)) return rt_jba_fail(e, "ERR_PARSE", "invalid jagged tensor handle");
        slots[i] = NULL;
        if (h == 0) continue;
        RtSlot *s = rt_lookup_handle_peek(st, h);
        if (!s) {
            strcpy(e.code, "ERR_STALE_HANDLE");
            snprintf(e.msg, e.msg_size, "stale jagged tensor handle: %s", a[i]);
            return false;
        }
        slots[i] = s;
        desc[i] = (RtJbaW4eSlot){
            (uint64_t)s->dev_ptr,
            s->numel,
            (uint64_t)s->nbytes,
            (uint64_t)s->alloc_bytes,
            (uint32_t)s->dtype,
            1u | (s->is_cuda ? 2u : 0u) | (s->is_external ? 4u : 0u) |
                (s->is_mmap ? 8u : 0u) | ((s->is_kv_pool || s->is_optim_state) ? 16u : 0u)
        };
    }
    return true;
}

/* Read-only views may alias (Q=K=V or the same Q/K offsets). Any overlap
 * with a writable range would race across CTAs or across backward phases. */
static bool rt_jba_plan_err(int64_t rc, int64_t es, char **a, RtJbaError e) {
    if (rc == -1) return rt_jba_fail(e, "ERR_DTYPE", "unsupported jagged format/flag combination");
    if (rc == -3) {
        strcpy(e.code, "ERR_STALE_HANDLE");
        snprintf(e.msg, e.msg_size, "stale jagged tensor handle: %s", a[es]);
        return false;
    }
    if (rc == -4) {
        strcpy(e.code, "ERR_DTYPE");
        snprintf(e.msg, e.msg_size, "wrong dtype for jagged tensor handle: %s", a[es]);
        return false;
    }
    return rt_jba_fail(e, "ERR_INVALID_ARG", "invalid jagged operand dimensions, compact layout, grid, or aliasing");
}

static bool rt_jba_sync(RtState *st, RtJbaError e) {
    CUresult rc = rt_cuda_sync(st);
    return rc == CUDA_SUCCESS || rt_jba_fail(e, rt_cuda_sync_errcode(st, rc), "jagged CUDA stream sync failed");
}

/* Never pass the original offsets to PTX: it clamps bad values, but clamping
 * does not prevent overlapping output rows when offsets decrease. */
static bool rt_jba_scan(RtState *st, CUdeviceptr offsets, int64_t count, int64_t total,
                        int64_t *max_len, RtJbaError e) {
    int32_t buf[256];
    RtJbaW4eScan sc = { 0, total, 0, 0, 1 };
    for (int64_t base = 0; base < count;) {
        size_t n = count - base > 256 ? 256 : (size_t)(count - base);
        if (st->cu.cuMemcpyDtoH_v2(buf, offsets + (uint64_t)base * sizeof(*buf), n * sizeof(*buf)) != CUDA_SUCCESS)
            return rt_jba_fail(e, "ERR_CUDA", "failed to read jagged offset snapshot");
        sc.count = (int64_t)n;
        sc.is_first = (base == 0) ? 1 : 0;
        int64_t rc = w4e_as_jba_scan_chunk((const uint8_t *)buf, (int64_t)(n * sizeof(*buf)),
                                           (uint8_t *)&sc, (int64_t)sizeof(sc));
        if (rc == 1)
            return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged offsets must start at zero");
        if (rc != 0)
            return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged offsets must be nondecreasing and within the tensor");
        base += (int64_t)n;
    }
    *max_len = sc.max_len;
    return sc.prev == total || rt_jba_fail(e, "ERR_INVALID_ARG", "last jagged offset must equal the packed token count");
}

static bool rt_jba_reserve(RtState *st, RtJbaState *s, size_t bytes, RtJbaError e) {
    if (s->offsets_bytes >= bytes) return true;
    if (s->offsets) {
        if (st->cu.cuMemFree_v2(s->offsets) != CUDA_SUCCESS)
            return rt_jba_fail(e, "ERR_CUDA", "failed to free old jagged offset scratch");
        s->offsets = 0;
        s->offsets_bytes = 0;
    }
    CUdeviceptr p = 0;
    CUresult rc = st->cu.cuMemAlloc_v2(&p, bytes);
    if (rc != CUDA_SUCCESS)
        return rt_jba_fail(e, rc == RT_CUDA_ERROR_OUT_OF_MEMORY ? "ERR_OOM" : "ERR_CUDA",
                           "failed to allocate jagged offset scratch");
    s->offsets = p;
    s->offsets_bytes = bytes;
    return true;
}

static bool rt_jba_snapshot(RtState *st, const RtSlot *left, const RtSlot *right,
                            CUdeviceptr *left_copy, CUdeviceptr *right_copy, RtJbaError e) {
    if (!rt_streams_drain_all(st, false))
        return rt_jba_fail(e, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "failed to drain jagged input streams");
    RtJbaState *s = st->jba_state;
    if (!s) {
        s = calloc(1, sizeof(*s));
        if (!s) return rt_jba_fail(e, "ERR_OOM", "failed to allocate jagged Tensor Core state");
        st->jba_state = s;
    }
    size_t bytes = left->nbytes;
    size_t extra = right && right->dev_ptr != left->dev_ptr ? right->nbytes : 0;
    if (extra > SIZE_MAX - bytes)
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged offset scratch size overflow");
    if (!rt_jba_reserve(st, s, bytes + extra, e)) return false;
    *left_copy = s->offsets;
    *right_copy = right ? s->offsets + (extra ? bytes : 0) : 0;
    CUresult rc = st->cu.cuMemcpyDtoDAsync_v2(*left_copy, left->dev_ptr, bytes, st->cu.stream);
    if (rc == CUDA_SUCCESS && extra)
        rc = st->cu.cuMemcpyDtoDAsync_v2(*right_copy, right->dev_ptr, extra, st->cu.stream);
    if (!rt_jba_sync(st, e)) return false;
    return rc == CUDA_SUCCESS || rt_jba_fail(e, "ERR_CUDA", "failed to snapshot jagged offsets");
}

static bool rt_jba_load(RtState *st, RtJbaState *s, RtJagDtype out, RtJbaError e) {
    if (!rt_cuda_jag_bmm_attn_init(st, &s->engine, e.msg, e.msg_size)) {
        strcpy(e.code, "ERR_CUDA");
        return false;
    }
    if (out == RT_JAG_DT_E4M3 && !s->engine.has_sm89)
        return rt_jba_fail(e, "ERR_UNSUPPORTED", "E4M3 output requires the native FP8 (sm_89+) module");
    return true;
}

static bool rt_jba_finish(RtState *st, CUresult rc, RtJbaError e) {
    /* A failed backward launch can follow successful delta/dQ enqueues. */
    if (!rt_jba_sync(st, e)) return false;
    if (rc == CUDA_SUCCESS) return true;
    strcpy(e.code, "ERR_CUDA");
    snprintf(e.msg, e.msg_size, "jagged Tensor Core launch failed (%d); outputs may be partial", (int)rc);
    return false;
}

static CUdeviceptr rt_jba_ptr(const RtSlot *slot) {
    return slot ? slot->dev_ptr : 0;
}

enum { JBA_Q, JBA_K, JBA_V, JBA_CQ, JBA_CK, JBA_O, JBA_LSE,
       JBA_DO, JBA_DELTA, JBA_DQ, JBA_DK, JBA_DV, JBA_ATTN_MAX };

static bool rt_jba_attn(RtState *st, char **a, bool bwd, RtJbaError e) {
    int fmt = bwd ? JBA_ATTN_MAX : JBA_DO;
    int i = fmt + (bwd ? 1 : 2);
    int d = 0;
    int mode = 0;
    int64_t h = 0;
    int64_t hkv = 0;
    float scale[6] = { 0 };
    int64_t in_f = w4e_as_jba_fmt_id((const uint8_t *)a[fmt], (int64_t)strlen(a[fmt]));
    int64_t out_f = bwd ? RT_JAG_DT_BF16 : w4e_as_jba_fmt_id((const uint8_t *)a[fmt + 1], (int64_t)strlen(a[fmt + 1]));
    if (in_f < 0 || out_f < 0)
        return rt_jba_fail(e, "ERR_DTYPE", "unsupported jagged attention format combination");
    if (!rt_parse_i64(a[i], &h) || !rt_parse_i64(a[i + 1], &hkv) ||
        !rt_parse_int(a[i + 2], &d) || !rt_parse_int(a[i + 3], &mode))
        return rt_jba_fail(e, "ERR_PARSE", "invalid jagged attention dimensions or mode");
    for (int j = 0; j < (bwd ? 6 : 2); ++j) {
        if (!rt_jba_scale(a[i + 4 + j], &scale[j]))
            return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged attention scales must be finite f32 values");
    }
    RtSlot *s[JBA_ATTN_MAX];
    RtJbaW4eSlot desc[JBA_ATTN_MAX];
    memset(desc, 0, sizeof(desc));
    if (!rt_jba_pack_slots(st, a, bwd ? JBA_ATTN_MAX : JBA_DO, s, desc, e)) return false;
    RtJbaW4eAttnReq req = { bwd ? 1 : 0, in_f, out_f, h, hkv, d, mode };
    RtJbaW4eOut po = { 0, 0, 0, 0 };
    int64_t prc = w4e_as_jba_plan_attn((const uint8_t *)&req, (int64_t)sizeof(req),
                                       (const uint8_t *)desc, (int64_t)sizeof(desc),
                                       (uint8_t *)&po, (int64_t)sizeof(po));
    if (prc != 0) return rt_jba_plan_err(prc, po.err_slot, a, e);
    CUdeviceptr cq, ck;
    int64_t mq, mk;
    if (!rt_jba_snapshot(st, s[JBA_CQ], s[JBA_CK], &cq, &ck, e) ||
        !rt_jba_scan(st, cq, s[JBA_CQ]->numel, po.v1, &mq, e) ||
        !rt_jba_scan(st, ck, s[JBA_CK]->numel, po.v2, &mk, e)) return false;
    if (!w4e_as_jba_grid_ok(po.v0, h, mq, 64) ||
        (bwd && !w4e_as_jba_grid_ok(po.v0, hkv, mk, d == 128 ? 32 : 64)))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged attention exceeds CUDA grid limits");
    RtJbaState *state = st->jba_state;
    if (!rt_jba_load(st, state, (RtJagDtype)out_f, e)) return false;
    CUresult rc;
    if (bwd) {
        rc = rt_cuda_jag_attn_bwd(st, &state->engine, in_f == RT_JAG_DT_E4M3, d,
            s[JBA_Q]->dev_ptr, s[JBA_K]->dev_ptr, s[JBA_V]->dev_ptr, rt_jba_ptr(s[JBA_O]),
            s[JBA_DO]->dev_ptr, rt_jba_ptr(s[JBA_LSE]), rt_jba_ptr(s[JBA_DELTA]), cq, ck,
            s[JBA_DQ]->dev_ptr, s[JBA_DK]->dev_ptr, s[JBA_DV]->dev_ptr, po.v0, po.v1, po.v2, mq, mk, h, hkv,
            scale[0], scale[1], scale[2], scale[3], scale[4], scale[5], (RtJagAttnMode)mode);
    } else {
        rc = rt_cuda_jag_attn_fwd(st, &state->engine, (RtJagDtype)in_f, (RtJagDtype)out_f, d,
            s[JBA_Q]->dev_ptr, s[JBA_K]->dev_ptr, s[JBA_V]->dev_ptr, cq, ck, s[JBA_O]->dev_ptr,
            rt_jba_ptr(s[JBA_LSE]), po.v0, po.v1, po.v2, mq, h, hkv,
            scale[0], scale[1], (RtJagAttnMode)mode);
    }
    return rt_jba_finish(st, rc, e);
}

static bool rt_jba_bmm(RtState *st, char **a, RtJbaError e) {
    int64_t in_f = w4e_as_jba_fmt_id((const uint8_t *)a[4], (int64_t)strlen(a[4]));
    int64_t out_f = w4e_as_jba_fmt_id((const uint8_t *)a[5], (int64_t)strlen(a[5]));
    int64_t k = 0;
    int64_t n = 0;
    int trans = 0;
    int silu = 0;
    float ab = 0.0f;
    float out_inv = 0.0f;
    if (in_f < 0 || out_f < 0)
        return rt_jba_fail(e, "ERR_DTYPE", "invalid jagged dense BMM format");
    if (!rt_parse_i64(a[6], &k) || !rt_parse_i64(a[7], &n) ||
        !rt_parse_int(a[8], &trans) || !rt_parse_int(a[9], &silu))
        return rt_jba_fail(e, "ERR_PARSE", "invalid jagged dense BMM dimensions or flags");
    if (!rt_jba_scale(a[10], &ab) || !rt_jba_scale(a[11], &out_inv))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "invalid jagged dense BMM scales");
    RtSlot *s[4];
    RtJbaW4eSlot desc[4];
    if (!rt_jba_pack_slots(st, a, 4, s, desc, e)) return false;
    RtJbaW4eBmmReq req = { in_f, out_f, k, n, trans, silu };
    RtJbaW4eOut po = { 0, 0, 0, 0 };
    int64_t prc = w4e_as_jba_plan_bmm((const uint8_t *)&req, (int64_t)sizeof(req),
                                      (const uint8_t *)desc, (int64_t)sizeof(desc),
                                      (uint8_t *)&po, (int64_t)sizeof(po));
    if (prc != 0) return rt_jba_plan_err(prc, po.err_slot, a, e);
    CUdeviceptr off, unused;
    int64_t max_len;
    if (!rt_jba_snapshot(st, s[2], NULL, &off, &unused, e) ||
        !rt_jba_scan(st, off, s[2]->numel, po.v1, &max_len, e)) return false;
    if (!w4e_as_jba_grid_ok(po.v0, po.v2, max_len, 64))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged dense BMM exceeds CUDA grid limits");
    RtJbaState *state = st->jba_state;
    if (!rt_jba_load(st, state, (RtJagDtype)out_f, e)) return false;
    CUresult rc = rt_cuda_jag_dense_bmm(st, &state->engine, (RtJagDtype)in_f, (RtJagDtype)out_f, trans, silu,
        s[0]->dev_ptr, s[1]->dev_ptr, off, s[3]->dev_ptr, po.v0, po.v1, max_len, k, n, ab, out_inv);
    return rt_jba_finish(st, rc, e);
}
#endif

/* Return 0 for unknown verbs, 1 for success, -1 for a protocol error. */
static int rt_jba_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                               char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    bool fwd = strcmp(verb, "JBA_ATTN_FWD") == 0;
    bool bwd = strcmp(verb, "JBA_ATTN_BWD") == 0;
    bool bmm = strcmp(verb, "JBA_DENSE_BMM") == 0;
    if (!fwd && !bwd && !bmm) return 0;
    if (psz) payload[0] = '\0';
    RtJbaError e = {errcode, errbuf, errsz};
    if (ntoks != 3 + (fwd ? 15 : bwd ? 23 : 12)) {
        rt_jba_fail(e, "ERR_PARSE", "wrong argument count for jagged Tensor Core operation");
        return -1;
    }
#ifdef ALIEN_ML_HAVE_W4E_LEAVES
    if (!rt_jba_ready(st, e)) return -1;
    return (bmm ? rt_jba_bmm(st, toks + 3, e) : rt_jba_attn(st, toks + 3, bwd, e)) ? 1 : -1;
#else
    (void)st;
    (void)toks;
    rt_jba_fail(e, "ERR_UNSUPPORTED", "jagged Tensor Core operations require ALIEN_ML_HAVE_W4E_LEAVES");
    return -1;
#endif
}

#endif /* ALIEN_ML_RT_FFI_JAGGED_H */
