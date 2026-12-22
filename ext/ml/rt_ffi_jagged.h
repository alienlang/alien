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

static bool rt_jba_format(const char *str, RtJagDtype *out) {
    if (strcmp(str, "bf16") == 0) *out = RT_JAG_DT_BF16;
    else if (strcmp(str, "e4m3") == 0) *out = RT_JAG_DT_E4M3;
    else if (strcmp(str, "e5m2") == 0) *out = RT_JAG_DT_E5M2;
    else return false;
    return true;
}

static RtDtype rt_jba_storage(RtJagDtype fmt) {
    return fmt == RT_JAG_DT_BF16 ? DT_BF16 : DT_U8;
}

static bool rt_jba_scale(const char *str, float *out) {
    char *end;
    float val = strtof(str, &end);
    if (end == str || *end || !isfinite(val)) return false;
    *out = val;
    return true;
}

static bool rt_jba_slot(RtState *st, const char *arg, RtDtype dtype, bool optional,
                        RtSlot **out, RtJbaError e) {
    uint64_t h;
    if (!rt_parse_u64(arg, &h)) return rt_jba_fail(e, "ERR_PARSE", "invalid jagged tensor handle");
    *out = NULL;
    if (optional && h == 0) return true;
    RtSlot *s = rt_lookup_handle_peek(st, h);
    if (!s) {
        strcpy(e.code, "ERR_STALE_HANDLE");
        snprintf(e.msg, e.msg_size, "stale jagged tensor handle: %s", arg);
        return false;
    }
    if (s->dtype != dtype) {
        strcpy(e.code, "ERR_DTYPE");
        snprintf(e.msg, e.msg_size, "wrong dtype for jagged tensor handle: %s", arg);
        return false;
    }
    size_t width = rt_dtype_size(dtype);
    if (!s->is_cuda || s->is_external || s->is_mmap || s->is_kv_pool || s->is_optim_state || !s->dev_ptr ||
        s->dev_ptr % width != 0 || s->numel < 0 || (uint64_t)s->numel > SIZE_MAX / width ||
        s->nbytes != (size_t)s->numel * width || s->nbytes > s->alloc_bytes ||
        s->nbytes > UINT64_MAX - s->dev_ptr)
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged operands must be compact runtime-owned CUDA tensors");
    *out = s;
    return true;
}

static bool rt_jba_size(const RtSlot *s, int64_t expected) {
    return !s || s->numel == expected;
}

/* Read-only views may alias (Q=K=V or the same Q/K offsets). Any overlap
 * with a writable range would race across CTAs or across backward phases. */
static bool rt_jba_disjoint(RtSlot *const *slots, unsigned count, unsigned write_mask, RtJbaError e) {
    for (unsigned i = 0; i < count; ++i) {
        const RtSlot *a = slots[i];
        if (!a || !a->nbytes) continue;
        for (unsigned j = i + 1; j < count; ++j) {
            const RtSlot *b = slots[j];
            if (!(write_mask & ((1u << i) | (1u << j))) || !b || !b->nbytes) continue;
            if (a->dev_ptr < b->dev_ptr + b->nbytes && b->dev_ptr < a->dev_ptr + a->nbytes)
                return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged writable tensors overlap an operand");
        }
    }
    return true;
}

static bool rt_jba_sync(RtState *st, RtJbaError e) {
    CUresult rc = rt_cuda_sync(st);
    return rc == CUDA_SUCCESS || rt_jba_fail(e, rt_cuda_sync_errcode(st, rc), "jagged CUDA stream sync failed");
}

/* Never pass the original offsets to PTX: it clamps bad values, but clamping
 * does not prevent overlapping output rows when offsets decrease. */
static bool rt_jba_scan(RtState *st, CUdeviceptr offsets, int64_t count, int64_t total,
                        int64_t *max_len, RtJbaError e) {
    int32_t buf[256], prev = 0;
    *max_len = 0;
    for (int64_t base = 0; base < count;) {
        size_t n = count - base > 256 ? 256 : (size_t)(count - base);
        if (st->cu.cuMemcpyDtoH_v2(buf, offsets + (uint64_t)base * sizeof(*buf), n * sizeof(*buf)) != CUDA_SUCCESS)
            return rt_jba_fail(e, "ERR_CUDA", "failed to read jagged offset snapshot");
        if (base == 0 && buf[0] != 0)
            return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged offsets must start at zero");
        for (size_t i = 0; i < n; ++i) {
            int32_t v = buf[i];
            if (v < prev || v > total)
                return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged offsets must be nondecreasing and within the tensor");
            int64_t len = (int64_t)v - prev;
            if (len > *max_len) *max_len = len;
            prev = v;
        }
        base += (int64_t)n;
    }
    return prev == total || rt_jba_fail(e, "ERR_INVALID_ARG", "last jagged offset must equal the packed token count");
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

static bool rt_jba_grid(int64_t batch, int64_t cols, int64_t len, int64_t tile) {
    return (batch == 0 || cols <= INT32_MAX / batch) && len <= 65535 * tile;
}

static CUdeviceptr rt_jba_ptr(const RtSlot *slot) {
    return slot ? slot->dev_ptr : 0;
}

enum { JBA_Q, JBA_K, JBA_V, JBA_CQ, JBA_CK, JBA_O, JBA_LSE,
       JBA_DO, JBA_DELTA, JBA_DQ, JBA_DK, JBA_DV, JBA_ATTN_MAX };

typedef struct {
    RtSlot *slot[JBA_ATTN_MAX];
    RtJagDtype in, out;
    int d, mode;
    int64_t h, hkv, batch, tq, tk;
    float scale[6];
} RtJbaAttn;

static bool rt_jba_attn_parse(char **a, bool bwd, RtJbaAttn *p, RtJbaError e) {
    int fmt = bwd ? JBA_ATTN_MAX : JBA_DO;
    if (!rt_jba_format(a[fmt], &p->in) || p->in == RT_JAG_DT_E5M2 ||
        (!bwd && (!rt_jba_format(a[fmt + 1], &p->out) ||
                  (p->out != RT_JAG_DT_BF16 && !(p->in == RT_JAG_DT_E4M3 && p->out == RT_JAG_DT_E4M3)))))
        return rt_jba_fail(e, "ERR_DTYPE", "unsupported jagged attention format combination");
    int i = fmt + (bwd ? 1 : 2);
    if (!rt_parse_i64(a[i], &p->h) || !rt_parse_i64(a[i + 1], &p->hkv) ||
        !rt_parse_int(a[i + 2], &p->d) || !rt_parse_int(a[i + 3], &p->mode))
        return rt_jba_fail(e, "ERR_PARSE", "invalid jagged attention dimensions or mode");
    if (rt_cuda_jag_dim_idx(p->d) < 0 || (unsigned)p->mode > 3u || p->h <= 0 || p->h > INT32_MAX ||
        p->hkv <= 0 || p->h % p->hkv != 0)
        return rt_jba_fail(e, "ERR_INVALID_ARG", "require D=32/64/128, mode=0..3 and H a positive multiple of Hkv");
    for (int j = 0; j < (bwd ? 6 : 2); ++j) {
        if (!rt_jba_scale(a[i + 4 + j], &p->scale[j]))
            return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged attention scales must be finite f32 values");
    }
    return true;
}

static bool rt_jba_attn_slots(RtState *st, char **a, bool bwd, RtJbaAttn *p, RtJbaError e) {
    RtSlot **s = p->slot;
    const RtDtype in = rt_jba_storage(p->in);
    const RtDtype dt[] = {in, in, in, DT_I32, DT_I32, rt_jba_storage(p->out), DT_F32,
                          in, DT_F32, DT_BF16, DT_BF16, DT_BF16};
    const bool hstu = (p->mode & 2) != 0;
    unsigned count = bwd ? JBA_ATTN_MAX : JBA_DO;
    for (unsigned i = 0; i < count; ++i) {
        bool optional = bwd ? (hstu && (i == JBA_O || i == JBA_LSE || i == JBA_DELTA)) : i == JBA_LSE;
        if (!rt_jba_slot(st, a[i], dt[i], optional, &s[i], e)) return false;
    }
    int64_t qw = p->h * p->d, kw = p->hkv * p->d;
    int64_t qe = s[JBA_Q]->numel, ke = s[JBA_K]->numel;
    int64_t offsets = s[JBA_CQ]->numel;
    if (qe % qw || ke % kw || qe / qw > INT32_MAX || ke / kw > INT32_MAX ||
        offsets < 1 || offsets - 1 > INT32_MAX || s[JBA_CK]->numel != offsets)
        return rt_jba_fail(e, "ERR_INVALID_ARG", "invalid jagged attention packed dimensions or offset counts");
    p->batch = offsets - 1;
    p->tq = qe / qw;
    p->tk = ke / kw;
    int64_t rows = qe / p->d;
    if (!rt_jba_size(s[JBA_V], ke) || !rt_jba_size(s[JBA_O], qe) || !rt_jba_size(s[JBA_LSE], rows) ||
        !rt_jba_size(s[JBA_DO], qe) || !rt_jba_size(s[JBA_DELTA], rows) || !rt_jba_size(s[JBA_DQ], qe) ||
        !rt_jba_size(s[JBA_DK], ke) || !rt_jba_size(s[JBA_DV], ke))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged attention tensor sizes do not match Q/K shapes");
    unsigned writes = bwd ? ((1u << JBA_DQ) | (1u << JBA_DK) | (1u << JBA_DV) | (hstu ? 0u : 1u << JBA_DELTA))
                          : ((1u << JBA_O) | (1u << JBA_LSE));
    if (!rt_jba_grid(p->batch, p->h, 0, 64))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged attention exceeds CUDA grid width");
    return rt_jba_disjoint(s, count, writes, e);
}

static bool rt_jba_attn(RtState *st, char **a, bool bwd, RtJbaError e) {
    RtJbaAttn p = {.out = RT_JAG_DT_BF16};
    if (!rt_jba_attn_parse(a, bwd, &p, e) || !rt_jba_attn_slots(st, a, bwd, &p, e)) return false;
    RtSlot **s = p.slot;
    CUdeviceptr cq, ck;
    int64_t mq, mk;
    if (!rt_jba_snapshot(st, s[JBA_CQ], s[JBA_CK], &cq, &ck, e) ||
        !rt_jba_scan(st, cq, s[JBA_CQ]->numel, p.tq, &mq, e) ||
        !rt_jba_scan(st, ck, s[JBA_CK]->numel, p.tk, &mk, e)) return false;
    if (!rt_jba_grid(p.batch, p.h, mq, 64) || (bwd && !rt_jba_grid(p.batch, p.hkv, mk, p.d == 128 ? 32 : 64)))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged attention exceeds CUDA grid limits");
    RtJbaState *state = st->jba_state;
    if (!rt_jba_load(st, state, p.out, e)) return false;
    CUresult rc;
    if (bwd) {
        rc = rt_cuda_jag_attn_bwd(st, &state->engine, p.in == RT_JAG_DT_E4M3, p.d,
            s[JBA_Q]->dev_ptr, s[JBA_K]->dev_ptr, s[JBA_V]->dev_ptr, rt_jba_ptr(s[JBA_O]),
            s[JBA_DO]->dev_ptr, rt_jba_ptr(s[JBA_LSE]), rt_jba_ptr(s[JBA_DELTA]), cq, ck,
            s[JBA_DQ]->dev_ptr, s[JBA_DK]->dev_ptr, s[JBA_DV]->dev_ptr, p.batch, p.tq, p.tk, mq, mk, p.h, p.hkv,
            p.scale[0], p.scale[1], p.scale[2], p.scale[3], p.scale[4], p.scale[5], (RtJagAttnMode)p.mode);
    } else {
        rc = rt_cuda_jag_attn_fwd(st, &state->engine, p.in, p.out, p.d,
            s[JBA_Q]->dev_ptr, s[JBA_K]->dev_ptr, s[JBA_V]->dev_ptr, cq, ck, s[JBA_O]->dev_ptr,
            rt_jba_ptr(s[JBA_LSE]), p.batch, p.tq, p.tk, mq, p.h, p.hkv,
            p.scale[0], p.scale[1], (RtJagAttnMode)p.mode);
    }
    return rt_jba_finish(st, rc, e);
}

static bool rt_jba_bmm_formats(RtJagDtype in, RtJagDtype out, bool trans, bool silu) {
    if (in == RT_JAG_DT_BF16) return out == RT_JAG_DT_BF16 && !(trans && silu);
    if (in == RT_JAG_DT_E4M3) return !silu && (out == RT_JAG_DT_BF16 || (!trans && out == RT_JAG_DT_E4M3));
    return in == RT_JAG_DT_E5M2 && out == RT_JAG_DT_BF16 && !trans && !silu;
}

static bool rt_jba_bmm(RtState *st, char **a, RtJbaError e) {
    RtJagDtype in, out;
    int64_t k, n, dense_elems;
    int trans, silu;
    float ab, out_inv;
    if (!rt_jba_format(a[4], &in) || !rt_jba_format(a[5], &out))
        return rt_jba_fail(e, "ERR_DTYPE", "invalid jagged dense BMM format");
    if (!rt_parse_i64(a[6], &k) || !rt_parse_i64(a[7], &n) ||
        !rt_parse_int(a[8], &trans) || !rt_parse_int(a[9], &silu))
        return rt_jba_fail(e, "ERR_PARSE", "invalid jagged dense BMM dimensions or flags");
    if (k < 0 || k > INT32_MAX || n <= 0 || n > INT32_MAX || (unsigned)trans > 1u || (unsigned)silu > 1u ||
        !rt_jba_scale(a[10], &ab) || !rt_jba_scale(a[11], &out_inv))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "invalid jagged dense BMM dimensions, flags or scales");
    if (!rt_jba_bmm_formats(in, out, trans, silu))
        return rt_jba_fail(e, "ERR_DTYPE", "unsupported jagged dense BMM format/flag combination");
    RtSlot *s[4];
    const RtDtype dt[] = {rt_jba_storage(in), rt_jba_storage(in), DT_I32, rt_jba_storage(out)};
    for (unsigned i = 0; i < 4; ++i) {
        if (!rt_jba_slot(st, a[i], dt[i], false, &s[i], e)) return false;
    }
    int64_t batch = s[2]->numel - 1, total = s[3]->numel / n;
    if (batch < 0 || batch > INT32_MAX || total > INT32_MAX || s[3]->numel % n != 0 ||
        __builtin_mul_overflow(batch, k * n, &dense_elems) ||
        s[0]->numel != total * k || s[1]->numel != dense_elems)
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged dense BMM tensor sizes do not match [total,K], [B,K,N], [total,N]");
    int64_t tiles = (n + 63) / 64;
    if (!rt_jba_grid(batch, tiles, 0, 64))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged dense BMM exceeds CUDA grid width");
    if (!rt_jba_disjoint(s, 4, 1u << 3, e)) return false;
    CUdeviceptr off, unused;
    int64_t max_len;
    if (!rt_jba_snapshot(st, s[2], NULL, &off, &unused, e) ||
        !rt_jba_scan(st, off, s[2]->numel, total, &max_len, e)) return false;
    if (!rt_jba_grid(batch, tiles, max_len, 64))
        return rt_jba_fail(e, "ERR_INVALID_ARG", "jagged dense BMM exceeds CUDA grid limits");
    RtJbaState *state = st->jba_state;
    if (!rt_jba_load(st, state, out, e)) return false;
    CUresult rc = rt_cuda_jag_dense_bmm(st, &state->engine, in, out, trans, silu,
        s[0]->dev_ptr, s[1]->dev_ptr, off, s[3]->dev_ptr, batch, total, max_len, k, n, ab, out_inv);
    return rt_jba_finish(st, rc, e);
}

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
    if (!rt_jba_ready(st, e)) return -1;
    return (bmm ? rt_jba_bmm(st, toks + 3, e) : rt_jba_attn(st, toks + 3, bwd, e)) ? 1 : -1;
}

#endif /* ALIEN_ML_RT_FFI_JAGGED_H */
