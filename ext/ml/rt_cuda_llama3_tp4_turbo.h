#ifndef ALIEN_ML_RT_CUDA_LLAMA3_TP4_TURBO_H
#define ALIEN_ML_RT_CUDA_LLAMA3_TP4_TURBO_H

/* rt_cuda_llama3_tp4_turbo.h -- W5 additions to the TP=4 Llama-3 engine (rt_cuda_llama3_tp4.h, which includes this
 * header after its allocation helpers). Both are INIT options (LLAMA3_INIT's optional 7th argument, a comma list such
 * as "kv=fp8,spec=6"), folded into the agreed INIT signature, so ranks configured differently fail INIT together.
 *
 * KV-cache dtype (kv=bf16|int8|fp8, default bf16): the quantized modes store each layer's paged K / V as u8 (signed
 * INT8 or OCP FP8-E4M3FN) with one f16 scale per token and KV head (rt_cuda_kv_quant.h), half the bf16 bytes per
 * token, written by the fused quantizing PAGED_KV_WRITE_{INT8,FP8} kernel and read by the tensor-core
 * PAGED_ATTN_DECODE_{INT8,FP8} kernel with on-the-fly dequantization. The engine keeps a private kv-quant state (like
 * its private paged-attention state), so its captured graphs never share a split-KV workspace with other clients.
 *
 * Speculative verify mode (spec=R, 2 <= R <= L3T_MAX_SPEC): the R rows of a step are R consecutive positions
 * p .. p + R - 1 of ONE sequence (every block-table row names the same pages; row j attends to p + j + 1 tokens, RoPE
 * position p + j). The step graph starts with a broadcast of rank 0's f32 record {p, t_0 .. t_{R-1}} (an f32 sum
 * all-reduce in which the other ranks contribute zeros: exact for integers below 2^24, one-shot on the host channel),
 * then alien_llama3_spec_unpack builds the per-row metadata on the device, and the argmax goes to spec_out. So one
 * verify (LLAMA3_SPEC p t_0 .. t_{R-1}) checks R - 1 draft tokens of a draft model running on rank 0 alone (the other
 * ranks pass placeholders) in a single 80-layer forward, and doubles as an R-wide chunked prefill. Spec mode is
 * batch-invariant (option bi: the L3 linears never take the M = 1 GEMV, whose K reduction order differs from the batched
 * kernel's), the GEMM plan uses the M = 1 split-K factors and the paged decode the B = 1 split-KV partition size, so every
 * row is bit-identical to a batch-invariant B = 1 decode engine at the same capacity and KV dtype. Rolling back rejected
 * drafts is free: the next record's p simply rewrites those KV positions. Requires the whole-step graph mode; the
 * compute-only control is not captured in this mode. */

enum { L3T_KV_BF16 = 0, L3T_KV_INT8 = 1, L3T_KV_FP8 = 2, L3T_MAX_SPEC = 64 };

static bool rt_llama3_reject_together(void);
static bool rt_llama3_run_step(RtLlama3Call c, RtLlama3Model *m, int steps, uint64_t *elapsed);
static bool rt_llama3_peak(RtLlama3Call c, RtLlama3Model *m);
static bool rt_llama3_input(RtLlama3Call c, RtLlama3Model *m, char **args);

static inline const char *rt_l3t_kv_name(int kv) {
    return kv == L3T_KV_INT8 ? "int8" : (kv == L3T_KV_FP8 ? "fp8" : "bf16");
}

/* Batch-invariant L3 W4A16 linear: l3_w4_gemm_m16 / m32 / m64 for every M, never the M = 1 GEMV (l3_w4_gemv_m1 reduces K
 * in another order: at the 70B shapes a handful of bf16 outputs per GEMM differ by one ulp from the batched kernel), so a
 * row's arithmetic does not depend on how many rows share the launch. The plan (rt_llama3_l3_plan) checked the shape. */
static bool rt_l3t_linear_bi(RtLlama3Call c, const RtLlama3Model *m, const RtLlama3Matrix *w, CUdeviceptr x,
                             CUdeviceptr out) {
    RtState *st = c.st;
    if (!st->cu.l3_mod && !rt_l3_ensure_module(st, c.code, c.message, c.capacity)) return false;
    CUdeviceptr residual = 0, pw = w->l3_splits > 1u ? m->l3_ws : 0, pm = w->l3_splits > 1u ? m->l3_sem : 0;
    CUdeviceptr words = w->words, scales = w->scales;
    uint32_t rows = (uint32_t)m->batch, n = w->n, k = w->k, of = 0u, splits = w->l3_splits;
    int fn = rows <= 16u ? RT_L3_FN_GEMM_M16 : (rows <= 32u ? RT_L3_FN_GEMM_M32 : RT_L3_FN_GEMM_M64);
    void *params[] = {&x, &words, &scales, &residual, &out, &pw, &pm, &rows, &n, &k, &of, &splits};
    return rt_l3_launch(st, fn, (n + RT_L3_CTA_ROWS - 1u) / RT_L3_CTA_ROWS, splits, 256u, params,
                        c.code, c.message, c.capacity) >= 0;
}

/* Parses LLAMA3_INIT's option list ("-" or "" = defaults) into m->kv_dtype / m->spec. */
static bool rt_l3t_parse_opts(RtLlama3Call c, RtLlama3Model *m, const char *opts) {
    m->kv_dtype = L3T_KV_BF16;
    m->spec = 0;
    m->batch_inv = false;
    m->local_am = false;
    m->micro = 0;
    if (!opts || !*opts || strcmp(opts, "-") == 0) return true;
    char buf[128];
    if (strlen(opts) >= sizeof(buf)) return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 options too long");
    snprintf(buf, sizeof(buf), "%s", opts);
    for (char *save = NULL, *tok = strtok_r(buf, ",", &save); tok; tok = strtok_r(NULL, ",", &save)) {
        int v = 0;
        if (strcmp(tok, "kv=bf16") == 0) m->kv_dtype = L3T_KV_BF16;
        else if (strcmp(tok, "kv=int8") == 0) m->kv_dtype = L3T_KV_INT8;
        else if (strcmp(tok, "kv=fp8") == 0) m->kv_dtype = L3T_KV_FP8;
        else if (strcmp(tok, "bi") == 0) m->batch_inv = true;
        else if (strcmp(tok, "share") == 0) m->shared = true; /* W7: borrow the parked engine's weights + KV */
        else if (strcmp(tok, "am=local") == 0) m->local_am = true; /* W7: sharded greedy argmax (no logits gather) */
        else if (strcmp(tok, "mb=2") == 0) m->micro = 2; /* W7 R2: micro-batched compute / comm overlap */
        else if (strcmp(tok, "pp") == 0) m->pp_req = true; /* W7 R2: pipeline-parallel prefill stage */
        else if (strncmp(tok, "spec=", 5) == 0 && rt_xf_int(tok + 5, 2, L3T_MAX_SPEC, &v)) m->spec = v;
        else return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 options: kv=bf16|int8|fp8, spec=2..64, bi, share, am=local, mb=2, pp");
    }
    if (m->spec && m->spec != m->batch)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 spec=R requires batch R (the verify width)");
    if (m->spec && m->capacity < m->spec)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 spec=R requires capacity >= R");
    return true;
}

/* Per-layer paged KV pools: bf16 K / V, or u8 K / V plus f16 per-token per-head scales. Spec mode holds one sequence. */
static bool rt_l3t_cache(RtLlama3Call c, RtLlama3Model *m) {
    if (m->shared) return true; /* W7 share twin: the lender's pools (rt_l3t_borrow) */
    int64_t seqs = m->spec ? 1 : m->batch;
    int64_t row = (int64_t)m->shape.kv / m->world * m->shape.dh;
    int64_t tokens = seqs * m->blocks * RT_PA_BLOCK;
    int64_t len = row * tokens, scales = (int64_t)m->shape.kv / m->world * tokens;
    for (int i = 0; i < m->shape.layers; i++) {
        RtLlama3Layer *l = &m->layer[i];
        if (m->kv_dtype == L3T_KV_BF16) {
            if (!rt_llama3_buffer(c, &l->keys, DT_BF16, len) || !rt_llama3_buffer(c, &l->values, DT_BF16, len) ||
                !rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(l->keys.dev_ptr, 0, (size_t)len, c.st->cu.stream),
                                "KV cache zero") ||
                !rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(l->values.dev_ptr, 0, (size_t)len, c.st->cu.stream),
                                "KV cache zero"))
                return false;
            m->cache_bytes += (size_t)len * 4;
            continue;
        }
        if (!rt_llama3_buffer(c, &l->keys, DT_U8, len) || !rt_llama3_buffer(c, &l->values, DT_U8, len) ||
            !rt_llama3_buffer(c, &l->kscale, DT_F16, scales) || !rt_llama3_buffer(c, &l->vscale, DT_F16, scales) ||
            !rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(l->keys.dev_ptr, 0, (size_t)len / 2, c.st->cu.stream),
                            "KV cache zero") ||
            !rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(l->values.dev_ptr, 0, (size_t)len / 2, c.st->cu.stream),
                            "KV cache zero") ||
            !rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(l->kscale.dev_ptr, 0, (size_t)scales, c.st->cu.stream),
                            "KV scale zero") ||
            !rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(l->vscale.dev_ptr, 0, (size_t)scales, c.st->cu.stream),
                            "KV scale zero"))
            return false;
        m->cache_bytes += (size_t)len * 2 + (size_t)scales * 4;
    }
    return true;
}

/* Spec-mode device buffers: the broadcast staging record (zero on every rank but rank 0), its result, the argmax. */
static bool rt_l3t_spec_buffers(RtLlama3Call c, RtLlama3Model *m) {
    if (!m->spec) return true;
    size_t rec = (size_t)(m->spec + 1) * 4;
    return rt_llama3_alloc(c, &m->spec_in, rec) && rt_llama3_alloc(c, &m->spec_bc, rec) &&
           rt_llama3_buffer(c, &m->spec_out, DT_I32, m->spec) &&
           rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(m->spec_in, 0, (size_t)m->spec + 1, c.st->cu.stream),
                          "speculative record reset") &&
           rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(m->spec_bc, 0, (size_t)m->spec + 1, c.st->cu.stream),
                          "speculative record reset");
}

/* Spec mode: the split-KV partition size of the B = 1 decode engine at this capacity (bit-identical rows). */
static int rt_l3t_pa_pb(RtState *st, const RtLlama3Model *m) {
    if (!m->spec) return 0;
    int hq = m->shape.heads / m->world, hkv = m->shape.kv / m->world, sms = rt_pa_query_sms(st);
    if (m->kv_dtype == L3T_KV_BF16) {
        RtPagedAttnPlan pl;
        return rt_pa_make_plan(1, 1, hq, hkv, m->shape.dh, m->blocks, sms, 0, &pl) ? pl.PB : 0;
    }
    RtKvqPlan kp;
    return rt_kvq_make_plan(1, 1, hq, hkv, m->shape.dh, m->blocks, sms, 0, &kp) ? kp.PB : 0;
}

/* Paged KV write + decode of one layer through the engine's private paged / kv-quant state. */
static bool rt_l3t_paged(RtLlama3Call c, RtLlama3Model *m, RtLlama3Layer *layer, int q, int kv, int d) {
    RtState *st = c.st;
    float scale = 1.0f / sqrtf((float)d);
    if (m->kv_dtype == L3T_KV_BF16) {
        void *outer = st->cu.paged_attn;
        st->cu.paged_attn = m->paged_state;
        bool ok = rt_paged_kv_write(st, &m->k, &m->v, &layer->keys, &layer->values, &m->slots,
                                    kv, d, RT_PA_BLOCK, c.code, c.message, c.capacity) &&
                  rt_paged_attn_decode(st, &m->attention, &m->q, &layer->keys, &layer->values, &m->block_table,
                                       &m->lengths, m->batch, q, kv, d, RT_PA_BLOCK, m->blocks, scale, m->pa_pb,
                                       c.code, c.message, c.capacity);
        m->paged_state = st->cu.paged_attn;
        st->cu.paged_attn = outer;
        return ok;
    }
    int fp8 = m->kv_dtype == L3T_KV_FP8;
    void *outer = st->cu.kv_quant;
    st->cu.kv_quant = m->kvq_state;
    bool ok = rt_paged_kv_write_quant(st, fp8, &m->k, &m->v, &layer->keys, &layer->values, &layer->kscale,
                                      &layer->vscale, &m->slots, kv, d, RT_PA_BLOCK, c.code, c.message, c.capacity) &&
              rt_paged_attn_decode_quant(st, fp8, &m->attention, &m->q, &layer->keys, &layer->values, &layer->kscale,
                                         &layer->vscale, &m->block_table, &m->lengths, m->batch, q, kv, d, RT_PA_BLOCK,
                                         m->blocks, scale, m->pa_pb, 0, c.code, c.message, c.capacity);
    m->kvq_state = st->cu.kv_quant;
    st->cu.kv_quant = outer;
    return ok;
}

/* Timed-fixture KV fill (RESET with a preseeded context): any finite values, every pool and scale. */
static bool rt_l3t_fixture_fill(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    for (int i = 0; i < m->shape.layers; i++) {
        RtLlama3Layer *l = &m->layer[i];
        bool ok = m->kv_dtype == L3T_KV_BF16
            ? rt_llama3_cuda(c, cu->cuMemsetD16Async(l->keys.dev_ptr, 0x3c80, (size_t)l->keys.numel, cu->stream),
                             "fixture key fill") &&
              rt_llama3_cuda(c, cu->cuMemsetD16Async(l->values.dev_ptr, 0xbc80, (size_t)l->values.numel, cu->stream),
                             "fixture value fill")
            : rt_llama3_cuda(c, cu->cuMemsetD8Async(l->keys.dev_ptr, 0x38, (size_t)l->keys.numel, cu->stream),
                             "fixture key fill") &&
              rt_llama3_cuda(c, cu->cuMemsetD8Async(l->values.dev_ptr, 0xb8, (size_t)l->values.numel, cu->stream),
                             "fixture value fill") &&
              rt_llama3_cuda(c, cu->cuMemsetD16Async(l->kscale.dev_ptr, 0x2400, (size_t)l->kscale.numel, cu->stream),
                             "fixture key scale fill") &&
              rt_llama3_cuda(c, cu->cuMemsetD16Async(l->vscale.dev_ptr, 0x2400, (size_t)l->vscale.numel, cu->stream),
                             "fixture value scale fill");
        if (!ok) return false;
    }
    return true;
}

/* Spec mode metadata: the record broadcast by the step graph (or the zero record during the warmup). */
static bool rt_l3t_spec_metadata(RtLlama3Call c, RtLlama3Model *m) {
    return rt_llama3_spec_unpack(c.st, &m->kernels, m->spec_bc, m->tokens.dev_ptr, m->pos, m->lengths.dev_ptr,
                                 m->slots.dev_ptr, (unsigned)m->spec, (unsigned)m->blocks * RT_PA_BLOCK,
                                 (unsigned)m->shape.vocab, c.code, c.message, c.capacity);
}

/* Spec mode capture prologue: broadcast rank 0's record (verified capture path, its own sequence number) + metadata. */
static bool rt_l3t_spec_prologue(RtLlama3Call c, RtLlama3Model *m) {
    return rt_dist_graph_capture_allreduce_ptr(c.st, m->pg_id, (int64_t)1 << 40, 0, m->spec_in, m->spec_bc,
                                               (int64_t)m->spec + 1, DT_F32, c.code, c.message, c.capacity) &&
           rt_l3t_spec_metadata(c, m);
}

/* Post-download check of the broadcast speculative record: rec[0] = p in [0, capacity - R] and rec[1..R] = token ids
 * in [0, vocab - 1], each an exact integer (exact double compares: 2147483647.0f rounds to 2^31, so a float bound would
 * admit float-cast-overflow UB at (int)rec[j]). */
static bool rt_l3t_spec_record_ok(const float *rec, int R, int capacity, int vocab) {
    for (int j = 0; j <= R; j++) {
        int lim = j == 0 ? capacity - R : vocab - 1;
        double dval = (double)rec[j];
        if (!isfinite(rec[j]) || dval < 0.0 || dval > (double)lim || floor(dval) != dval) return false;
    }
    return true;
}

/* LLAMA3_SPEC p t_0 .. t_{R-1}: one verify replay. Rank 0 validates and stages its record (a local rejection joins the
 * preflight poisoned); the other ranks' arguments are placeholders. Reply on every rank: wall us, the broadcast
 * record (p, t_0 .. t_{R-1}) and the R argmax ids (row j = the target's greedy token after position p + j). W7: last > 0
 * (LLAMA3_SPEC_FILL n p t_0 .. t_{R-1}, chunked prefill) replies only wall us, p and argmax row last - 1, which keeps the
 * reply inside the 512-byte RPC payload at R = 64. */
static bool rt_l3t_spec_run(RtLlama3Call c, RtLlama3Model *m, char **args, int last, char *reply, size_t size) {
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, c.code, c.message, c.capacity);
    if (!pg) return false;
    if (!pg->is_nccl || pg->rank != m->rank || pg->world_size != m->world)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 process group changed");
    int R = m->spec, gid = rt_cgraph_lookup(c.st, m->step_graph);
    char lc[64] = {0}, lb[256] = {0};
    float rec[L3T_MAX_SPEC + 1];
    int p = 0;
    if (!m->ready || m->mode != L3_MODE_STEP || !gid || !rt_dist_graph_has(gid)) {
        strcpy(lc, "ERR_INVALID_ARG");
        snprintf(lb, sizeof(lb), "Llama-3 speculative session not ready");
    } else if (m->rank == 0) {
        bool ok = rt_xf_int(args[0], 0, m->capacity - R, &p);
        rec[0] = (float)p;
        for (int j = 0; ok && j < R; j++) {
            int t = 0;
            ok = rt_xf_int(args[1 + j], 0, m->shape.vocab - 1, &t);
            rec[1 + j] = (float)t;
        }
        if (!ok) {
            strcpy(lc, "ERR_INVALID_ARG");
            snprintf(lb, sizeof(lb), "Llama-3 speculative record outside the context capacity or the vocabulary");
        } else if (!rt_llama3_cuda((RtLlama3Call){c.st, lc, lb, sizeof(lb)},
                                   c.st->cu.cuMemcpyHtoD_v2(m->spec_in, rec, (size_t)(R + 1) * 4), "record upload")) {
            /* lc / lb set */
        }
    }
    DistPreflight pf = {m->pg_id, lc[0] ? -1 : 73, (int64_t)m->next_run, (int64_t)(m->input_signature & INT64_MAX),
                        1, R};
    bool pre = (lc[0] && !rt_llama3_reject_together()) ||
               dist_nccl_preflight(c.st, pg, &pf, true, NULL, c.code, c.message, c.capacity);
    if (lc[0]) {
        strcpy(c.code, lc);
        snprintf(c.message, c.capacity, "%s", lb);
        return false;
    }
    if (!pre) return false;
    m->next_run++;
    m->have_logits = false;
    uint64_t elapsed = 0;
    int32_t out[L3T_MAX_SPEC];
    if (!rt_llama3_run_step(c, m, 1, &elapsed) ||
        !rt_llama3_cuda(c, c.st->cu.cuMemcpyDtoH_v2(rec, m->spec_bc, (size_t)(R + 1) * 4), "record download") ||
        !rt_llama3_cuda(c, c.st->cu.cuMemcpyDtoH_v2(out, m->spec_out.dev_ptr, (size_t)R * 4), "verify download") ||
        !rt_llama3_peak(c, m)) {
        m->ready = false;
        return false;
    }
    if (!rt_l3t_spec_record_ok(rec, R, m->capacity, m->shape.vocab)) {
        m->ready = false;
        return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 broadcast speculative record out of range");
    }
    m->step = (int)rec[0] + R;
    if (last > 0) { /* W7 LLAMA3_SPEC_FILL: wall us, p and the greedy token after position p + last - 1 only */
        snprintf(reply, size, "%" PRIu64 " %d %d", elapsed, (int)rec[0], out[last - 1]);
        m->have_logits = true;
        return true;
    }
    int n = snprintf(reply, size, "%" PRIu64, elapsed);
    for (int j = 0; j <= R && n >= 0 && (size_t)n < size; j++) {
        int k = snprintf(reply + n, size - (size_t)n, " %d", (int)rec[j]);
        n = k < 0 ? -1 : n + k;
    }
    for (int j = 0; j < R && n >= 0 && (size_t)n < size; j++) {
        int k = snprintf(reply + n, size - (size_t)n, " %d", out[j]);
        n = k < 0 ? -1 : n + k;
    }
    if (n < 0 || (size_t)n >= size) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 reply overflow");
    m->have_logits = true;
    return true;
}

/* W7 share twin (INIT option share): a second engine over the parked engine's (st->llama3_aux) weights, norms and paged
 * KV pools, e.g. a spec=R engine that prefills R prompt positions per step into the cache a B = 1 decode engine then
 * continues (LLAMA3_AUX_SWAP + LLAMA3_RESUME). Only device pointers are copied: the lender keeps ownership, and the
 * twin's own activations, plans, tables, graphs and workspaces are allocated as usual. The lender's row 0 is the twin's
 * sequence: both map positions [0, capacity) to pages 0 .. blocks - 1 (rt_llama3_tables). INIT the twin before the
 * lender holds a live sequence: its warmup steps write the pools at the first positions. */
static bool rt_l3t_borrow(RtLlama3Call c, RtLlama3Model *m) {
    const RtLlama3Model *L = c.st->llama3_aux;
    if (!L || L->shared || L->spec || L->pg_id != m->pg_id || L->rank != m->rank || L->world != m->world ||
        L->capacity != m->capacity || L->kv_dtype != m->kv_dtype || L->fixture != m->fixture ||
        L->hf_ckpt != m->hf_ckpt)
        return rt_llama3_error(c, "ERR_INVALID_ARG",
                               "Llama-3 share needs a parked non-spec engine on the same group, capacity and KV dtype");
    if (memcmp(&L->shape, &m->shape, sizeof(m->shape)) != 0)
        return rt_llama3_error(c, "ERR_INVALID_ARG",
                               "Llama-3 share twin shape mismatch (vocab, layers, heads or dims differ)");
    m->shape = L->shape;
    m->embed = L->embed;
    m->head = L->head;
    m->final_norm = L->final_norm;
    for (int i = 0; i < L->shape.layers; i++) {
        RtLlama3Layer *d = &m->layer[i];
        const RtLlama3Layer *s = &L->layer[i];
        memcpy(d->weight, s->weight, sizeof(d->weight));
        memcpy(d->norm, s->norm, sizeof(d->norm));
        d->qkv = s->qkv;
        d->gu = s->gu;
        d->keys = s->keys;
        d->values = s->values;
        d->kscale = s->kscale;
        d->vscale = s->vscale;
    }
    m->fast_norm = L->fast_norm;
    m->fuse_qkv = L->fuse_qkv;
    m->fuse_gu = L->fuse_gu;
    m->rope_theta = L->rope_theta;
    m->rms_eps = L->rms_eps;
    m->rope_llama3 = L->rope_llama3;
    m->rope_factor = L->rope_factor;
    m->rope_low_freq = L->rope_low_freq;
    m->rope_high_freq = L->rope_high_freq;
    m->rope_orig_max_pos = L->rope_orig_max_pos;
    memcpy(m->rope_desc, L->rope_desc, sizeof(m->rope_desc));
    m->weight_bytes = 0;
    m->lender = L;
    return true;
}

/* LLAMA3_RESUME start t_0 .. t_{B-1}: continue from `start` cached positions that another engine wrote into this
 * engine's pools (a share twin's prefill): the input IDs and the step move, the KV history stays. */
static bool rt_l3t_resume(RtLlama3Call c, RtLlama3Model *m, int start, char **tokens) {
    if (!rt_llama3_input(c, m, tokens)) return false;
    m->have_logits = false;
    m->step = start;
    m->ready = true;
    m->control_due = true;
    return true;
}

/* Frees the W5 buffers and the private kv-quant state (the stream is idle: rt_llama3_close synchronized it). */
static void rt_l3t_close(RtState *st, RtLlama3Model *m) {
    for (int i = 0; i < m->shape.layers; i++) {
        if (m->shared) break; /* W7: the lender owns the scales */
        rt_llama3_free(st, m->layer[i].kscale.dev_ptr);
        rt_llama3_free(st, m->layer[i].vscale.dev_ptr);
    }
    rt_llama3_free(st, m->spec_in);
    rt_llama3_free(st, m->spec_bc);
    rt_llama3_free(st, m->spec_out.dev_ptr);
    void *outer = st->cu.kv_quant;
    st->cu.kv_quant = m->kvq_state;
    rt_cuda_kv_quant_teardown(st);
    st->cu.kv_quant = outer;
    m->kvq_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_TP4_TURBO_H */
