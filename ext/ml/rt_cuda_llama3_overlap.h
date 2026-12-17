#ifndef ALIEN_ML_RT_CUDA_LLAMA3_OVERLAP_H
#define ALIEN_ML_RT_CUDA_LLAMA3_OVERLAP_H

/* rt_cuda_llama3_overlap.h -- W7 R2 micro-batched compute / communication overlap for the TP Llama-3 engine
 * (rt_cuda_llama3_tp4.h includes this header after the W5 / W7 helpers). INIT option mb=2 (agreed: folded into the
 * INIT signature, so ranks configured differently fail INIT together).
 *
 * On a PCIe box every TP all-reduce crosses host memory: a 70B B = 64 TP = 4 decode step computes for ~30 ms and then
 * waits ~63 ms on 160 serialized 1 MiB all-reduces. With mb=2 the whole-step graph splits the batch rows into two
 * halves A = [0, B / 2) and B = [B / 2, B) and captures the 80 layers as a ping-pong over two graph branches:
 *
 *   compute branch (the engine stream):  cA(0) cB(0) cA(1) cB(1) ...    (cX(j) waits arX(j - 1))
 *   comm branch (ov_stream):             arA(0) arB(0) arA(1) ...       (arX(j) waits cX(j))
 *
 * where j runs over the 2 x layers phases (attention, FFN) and arX(j) is the all-reduce of half X's rows of that
 * phase's partial sums. So half B's GEMMs and attention run while half A's all-reduce crosses PCIe, and vice versa.
 * Deadlock freedom: every compute kernel is self-contained (no spin), and all all-reduces sit on ONE totally ordered
 * comm chain whose order (and capture sequence numbers) is identical on every rank; the graph executor only queues a
 * node after its predecessors, so no all-reduce can wait behind work that depends on a later all-reduce.
 *
 * Bit-exact rows. The halves are views of the full-batch buffers (row offsets, no extra activations or KV), the
 * compute branch is serial (the shared split-K workspace / semaphores and the paged-attention workspace are never used
 * concurrently), and every per-row operation is row-independent at a fixed plan: the L3 linears keep the full-batch
 * split-K factors (l3_w4_gemm_m16 / m32 / m64 reduce K identically for any M; batch >= 4 keeps each half off the M = 1
 * GEMV), the RMSNorm / RoPE / SwiGLU / QKV-split kernels work per row, the paged decode takes the full-batch plan's
 * split-KV partition size (pa_pb), and the host-channel one- and two-shot all-reduces sum in rank order element-wise.
 * So the overlapped step emits the same tokens and logits as the plain step (m11_llama3_overlap_test checks it).
 *
 * Spec mode (spec=R, chunked prefill twin) works the same way: half B's rows are positions p + R / 2 .. p + R - 1, so
 * its RoPE offset is R / 2 (row0) and its attention reads the keys half A wrote earlier on the serial compute branch.
 * The embedding all-reduce, the head and the argmax stay full-batch on the engine stream. */

enum { L3OV_FORK = 0, L3OV_COMPUTE = 1, L3OV_COMM = 3, L3OV_EVENTS = 5 };

static bool rt_llama3_compute(RtLlama3Call c, RtLlama3Model *m, int i, int phase);
static bool rt_llama3_capture_ar(RtLlama3Call c, RtLlama3Model *m, int64_t *seq, CUdeviceptr buf, size_t count);

/* Validates mb=2 against the batch (called after the option parse): two halves of >= 2 rows. Also reads the comm
 * branch's two-shot block cap, ALIEN_ML_LLAMA3_OV_BLOCKS (1..32, default 4; part of the agreed INIT signature with the
 * other compute knobs): the half-batch all-reduces run concurrently with the other half's GEMMs, and a full 32-block
 * grid of host-memory traffic stalls them (rt_ts_blocks). */
static bool rt_l3ov_check(RtLlama3Call c, RtLlama3Model *m) {
    if (!m->micro) return true;
    if (m->batch < 4 || m->batch % 2)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 mb=2 requires an even batch (verify width) >= 4");
    const char *e = getenv("ALIEN_ML_LLAMA3_OV_BLOCKS");
    m->ov_blocks = 4;
    if (e && *e && !rt_xf_int(e, 1, 32, &m->ov_blocks))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "ALIEN_ML_LLAMA3_OV_BLOCKS expects 1..32");
    return true;
}

/* Creates the comm-branch stream and the fork / join events of an mb=2 engine (INIT, before any capture). */
static bool rt_l3ov_setup(RtLlama3Call c, RtLlama3Model *m) {
    if (!m->micro) return true;
    CudaApi *cu = &c.st->cu;
    if (!cu->cuStreamCreate || !cu->cuStreamWaitEvent || !cu->cuStreamDestroy_v2 || !cu->cuStreamSynchronize ||
        !cu->cuEventCreate || !cu->cuEventRecord || !cu->cuEventDestroy_v2)
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 mb=2 needs stream and event entry points");
    /* The comm branch runs at the context's greatest stream priority (ALIEN_ML_LLAMA3_OV_PRIO=0: default priority), so
     * the block scheduler dispatches a ready all-reduce's CTAs ahead of the pending CTAs of the concurrent GEMM instead of
     * after it drains. Local: priorities change no kernel, no record and no result. */
    CUresult (*create_prio)(CUstream *, unsigned int, int) = NULL;
    CUresult (*range)(int *, int *) = NULL;
    const char *pe = getenv("ALIEN_ML_LLAMA3_OV_PRIO");
    if (!(pe && strcmp(pe, "0") == 0) && cu->dl_handle) {
        rt_streams_load_opt_sym(cu->dl_handle, "cuStreamCreateWithPriority", &create_prio);
        rt_streams_load_opt_sym(cu->dl_handle, "cuCtxGetStreamPriorityRange", &range);
    }
    int least = 0, greatest = 0;
    CUresult r = create_prio && range && range(&least, &greatest) == CUDA_SUCCESS
                     ? create_prio(&m->ov_stream, 1u /* CU_STREAM_NON_BLOCKING */, greatest)
                     : cu->cuStreamCreate(&m->ov_stream, 1u);
    if (!rt_llama3_cuda(c, r, "overlap stream")) return false;
    for (int e = 0; e < L3OV_EVENTS; e++)
        if (!rt_llama3_cuda(c, cu->cuEventCreate(&m->ov_ev[e], 2u /* CU_EVENT_DISABLE_TIMING */), "overlap event"))
            return false;
    return true;
}

/* Releases what rt_l3ov_setup created: drain the comm stream before destroying events it may still reference. */
static void rt_l3ov_close(RtState *st, RtLlama3Model *m) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (m->ov_stream) {
        if (cu_ok && st->cu.cuStreamSynchronize) {
            (void)st->cu.cuStreamSynchronize(m->ov_stream);
        }
        if (cu_ok && st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(m->ov_stream);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)m->ov_stream);
        m->ov_stream = NULL;
    }
    for (int e = 0; e < L3OV_EVENTS; e++) {
        if (m->ov_ev[e]) {
            if (cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(m->ov_ev[e]);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)m->ov_ev[e]);
            m->ov_ev[e] = NULL;
        }
    }
}

/* Moves one engine-owned slot to rows [r0, r0 + rows) of `per` elements each. */
static void rt_l3ov_rows(RtSlot *s, size_t r0, int rows, int64_t per) {
    size_t es = rt_dtype_size(s->dtype);
    s->dev_ptr += (CUdeviceptr)(r0 * (size_t)per * es);
    s->numel = (int64_t)rows * per;
    s->nbytes = (size_t)s->numel * es;
}

/* Split-KV partition size of the full-batch paged decode plan (0 = no plan: the call then fails as it would). */
static int rt_l3ov_full_pb(RtState *st, const RtLlama3Model *m) {
    if (m->pa_pb) return m->pa_pb; /* spec mode: the B = 1 plan's, already fixed */
    int hq = m->shape.heads / m->world, hkv = m->shape.kv / m->world, sms = rt_pa_query_sms(st);
    if (m->kv_dtype == L3T_KV_BF16) {
        RtPagedAttnPlan pl;
        return rt_pa_make_plan(1, m->batch, hq, hkv, m->shape.dh, m->blocks, sms, 0, &pl) ? pl.PB : 0;
    }
    RtKvqPlan kp;
    return rt_kvq_make_plan(1, m->batch, hq, hkv, m->shape.dh, m->blocks, sms, 0, &kp) ? kp.PB : 0;
}

/* Fills *v with the half-h view of m: the same weights, KV pools, plans and workspaces, every per-row buffer moved
 * to rows [h B / 2, (h + 1) B / 2). Only compute runs on a view (rt_llama3_compute). */
static void rt_l3ov_view(RtState *st, const RtLlama3Model *m, int h, RtLlama3Model *v) {
    memcpy(v, m, sizeof(*v));
    int half = m->batch / 2, d = m->shape.dim, f = m->shape.ffn / m->world;
    int64_t qw = (int64_t)m->shape.heads / m->world * m->shape.dh, kw = (int64_t)m->shape.kv / m->world * m->shape.dh;
    size_t r0 = (size_t)h * (size_t)half;
    v->batch = half;
    v->spec = m->spec ? half : 0;
    v->row0 = m->spec ? (int)r0 : 0;
    v->pa_pb = rt_l3ov_full_pb(st, m);
    CUdeviceptr *wide[] = {&v->x, &v->attn, &v->resid, &v->down, &v->normed};
    for (size_t i = 0; i < sizeof(wide) / sizeof(wide[0]); i++) *wide[i] += (CUdeviceptr)(r0 * (size_t)d * 2u);
    v->gate += (CUdeviceptr)(r0 * (size_t)f * 2u);
    v->up += (CUdeviceptr)(r0 * (size_t)f * 2u);
    if (v->gu_out) v->gu_out += (CUdeviceptr)(r0 * (size_t)f * 4u);
    if (v->qkv_out) v->qkv_out += (CUdeviceptr)(r0 * (size_t)(qw + 2 * kw) * 2u);
    rt_l3ov_rows(&v->q, r0, half, qw);
    rt_l3ov_rows(&v->k, r0, half, kw);
    rt_l3ov_rows(&v->v, r0, half, kw);
    rt_l3ov_rows(&v->attention, r0, half, qw);
    rt_l3ov_rows(&v->tokens, r0, half, 1);
    rt_l3ov_rows(&v->slots, r0, half, 1);
    rt_l3ov_rows(&v->lengths, r0, half, 1);
    rt_l3ov_rows(&v->block_table, r0, half, m->blocks);
}

/* One phase of one half on the compute branch: wait for the half's previous all-reduce, compute, publish. The view
 * shares the engine's lazily (re)allocated paged / kv-quant states, so they are handed over around the call. */
static bool rt_l3ov_compute(RtLlama3Call c, RtLlama3Model *m, RtLlama3Model *v, int h, int j) {
    CudaApi *cu = &c.st->cu;
    if (j > 0 && !rt_llama3_cuda(c, cu->cuStreamWaitEvent(cu->stream, m->ov_ev[L3OV_COMM + h], 0), "overlap wait"))
        return false;
    v->paged_state = m->paged_state;
    v->kvq_state = m->kvq_state;
    bool ok = rt_llama3_compute(c, v, j / 2, j % 2);
    m->paged_state = v->paged_state;
    m->kvq_state = v->kvq_state;
    return ok && rt_llama3_cuda(c, cu->cuEventRecord(m->ov_ev[L3OV_COMPUTE + h], cu->stream), "overlap record");
}

/* The all-reduce of half h's rows of phase j on the comm branch (captured with the engine stream swapped). */
static bool rt_l3ov_reduce(RtLlama3Call c, RtLlama3Model *m, int h, int j, int64_t *seq) {
    CudaApi *cu = &c.st->cu;
    CUstream main = cu->stream;
    size_t rows = (size_t)m->batch / 2u, width = rows * (size_t)m->shape.dim;
    CUdeviceptr buf = (j % 2 == L3_ATTN ? m->attn : m->down) + (CUdeviceptr)((size_t)h * width * 2u);
    if (!rt_llama3_cuda(c, cu->cuStreamWaitEvent(m->ov_stream, m->ov_ev[L3OV_COMPUTE + h], 0), "overlap wait"))
        return false;
    cu->stream = m->ov_stream;
    cu->ts_cap = (unsigned)m->ov_blocks;
    bool ok = rt_llama3_capture_ar(c, m, seq, buf, width);
    cu->ts_cap = 0u;
    cu->stream = main;
    return ok && rt_llama3_cuda(c, cu->cuEventRecord(m->ov_ev[L3OV_COMM + h], m->ov_stream), "overlap record");
}

/* Joins the comm branch back into the engine stream (also on failure, so the capture never ends unjoined). */
static bool rt_l3ov_join(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    CUresult r = cu->cuEventRecord(m->ov_ev[L3OV_FORK], m->ov_stream);
    if (r == CUDA_SUCCESS) r = cu->cuStreamWaitEvent(cu->stream, m->ov_ev[L3OV_FORK], 0);
    return rt_llama3_cuda(c, r, "overlap join");
}

/* Captures the 2 x layers phases of both halves as the ping-pong described above (comm = true step graph only).
 * Same all-reduce count per half and a fixed capture order, so the sequence numbers agree on every rank. */
static bool rt_l3ov_layers(RtLlama3Call c, RtLlama3Model *m, int64_t *seq) {
    CudaApi *cu = &c.st->cu;
    RtLlama3Model *v = malloc(2 * sizeof(*v));
    if (!v) return rt_llama3_error(c, "ERR_OOM", "cannot allocate the overlap views");
    rt_l3ov_view(c.st, m, 0, &v[0]);
    rt_l3ov_view(c.st, m, 1, &v[1]);
    bool ok = v[0].pa_pb > 0 &&
              rt_llama3_cuda(c, cu->cuEventRecord(m->ov_ev[L3OV_FORK], cu->stream), "overlap fork") &&
              rt_llama3_cuda(c, cu->cuStreamWaitEvent(m->ov_stream, m->ov_ev[L3OV_FORK], 0), "overlap fork");
    if (!ok && !c.code[0]) rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 mb=2: no paged-attention plan");
    bool forked = ok;
    for (int j = 0; ok && j < m->shape.layers * L3_PHASES; j++)
        for (int h = 0; ok && h < 2; h++)
            ok = rt_l3ov_compute(c, m, &v[h], h, j) && rt_l3ov_reduce(c, m, h, j, seq);
    free(v);
    if (!forked) return false;
    char jc[64] = {0}, jb[160] = {0};
    bool joined = rt_l3ov_join(ok ? c : (RtLlama3Call){c.st, jc, jb, sizeof(jb)}, m);
    return ok && joined;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_OVERLAP_H */
