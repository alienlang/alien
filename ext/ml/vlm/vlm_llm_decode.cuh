/* AlienVLM Single-Graph Zero-Alloc Steady-State Decode Engine (<= 350 lines). */
#ifndef ALIEN_VLM_LLM_DECODE_CUH
#define ALIEN_VLM_LLM_DECODE_CUH

/* Capture one decode step graph G_decode[B_bucket] (B_bucket in {1, 2, 4, 8}). */
static inline int vlm_capture_decode_graph(VlmEngine *eng, int bucket_idx, int B_bucket) {
    uint8_t *cur = eng->d_work_base;
    uint64_t Bm = eng->cfg.max_batch, Hl = eng->cfg.llm_hidden, Il = eng->cfg.llm_inter;
    uint64_t Kvl = (uint64_t)eng->cfg.llm_kv_heads * eng->cfg.llm_head_dim;
    auto *d_x       = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Bm * Hl * 2ULL);
    auto *d_x_norm  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Bm * Hl * 2ULL);
    auto *d_qkv     = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Bm * (Hl + 2ULL * Kvl) * 2ULL);
    auto *d_split_o = (float *)vlm_carve_ptr(&cur, Bm * eng->cfg.llm_heads * 32ULL * 128ULL * 4ULL);
    auto *d_split_l = (float *)vlm_carve_ptr(&cur, Bm * eng->cfg.llm_heads * 32ULL * 4ULL);
    auto *d_attn_o  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Bm * Hl * 2ULL);
    auto *d_mlp_gu  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Bm * 2ULL * Il * 2ULL);
    auto *d_mlp_act = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Bm * Il * 2ULL);
    auto *d_logits  = (float *)vlm_carve_ptr(&cur, Bm * eng->cfg.vocab_size * 4ULL);

    if (eng->decode_graphs[bucket_idx]) { cudaGraphExecDestroy(eng->decode_graphs[bucket_idx]); eng->decode_graphs[bucket_idx] = nullptr; }
    if (cudaStreamBeginCapture(eng->stream, cudaStreamCaptureModeThreadLocal) != cudaSuccess) return VLM_ERR_CUDA;
    k_vlm_decode_embed<<<B_bucket, 256, 0, eng->stream>>>(eng->d_ctrl, eng->q_embed, d_x, B_bucket, (int)Hl);
    for (uint32_t l = 0; l < eng->cfg.llm_layers; ++l) {
        const VlmQwenLlmLayerPtrs &W = eng->q_llm[l];
        k_vlm_rmsnorm<<<B_bucket, 256, 0, eng->stream>>>(d_x, W.in_norm, d_x_norm, B_bucket, (int)Hl, 1e-6f);
        dim3 g_qkv(((int)(Hl + 2 * Kvl) + 7) / 8, B_bucket);
        k_vlm_decode_gemv_bf16<<<g_qkv, 256, 0, eng->stream>>>(d_x_norm, W.qkv_w, nullptr, d_qkv, B_bucket, (int)(Hl + 2 * Kvl), (int)Hl, 0);
        k_vlm_decode_rope3d_kv<<<B_bucket, 256, 0, eng->stream>>>(
            d_qkv, W.qkv_b, eng->d_rope3d_cos_sin, eng->d_ctrl, eng->d_page_table, d_x_norm, eng->d_kv_cache,
            B_bucket, (int)l, (int)eng->cfg.llm_heads, (int)eng->cfg.llm_kv_heads,
            (int)eng->cfg.max_rope_pos, (int)eng->cfg.max_pages);
        dim3 g_sp(32, eng->cfg.llm_kv_heads, B_bucket);
        k_vlm_paged_gqa_split<<<g_sp, 256, 0, eng->stream>>>(
            d_x_norm, eng->d_kv_cache, eng->d_page_table, eng->d_ctrl, d_split_o, d_split_l,
            B_bucket, (int)l, (int)eng->cfg.llm_heads, (int)eng->cfg.llm_kv_heads, (int)eng->cfg.max_pages, rsqrtf(128.0f));
        dim3 g_mg(eng->cfg.llm_heads, B_bucket);
        k_vlm_paged_gqa_merge<<<g_mg, 128, 0, eng->stream>>>(d_split_o, d_split_l, eng->d_ctrl, d_attn_o, B_bucket, (int)eng->cfg.llm_heads);
        dim3 g_o(((int)Hl + 7) / 8, B_bucket);
        k_vlm_decode_gemv_res_bf16<<<g_o, 256, 0, eng->stream>>>(d_attn_o, W.o_w, d_x, B_bucket, (int)Hl, (int)Hl);
        k_vlm_rmsnorm<<<B_bucket, 256, 0, eng->stream>>>(d_x, W.post_norm, d_x_norm, B_bucket, (int)Hl, 1e-6f);
        dim3 g_gu(((int)Il + 7) / 8, B_bucket);
        k_vlm_decode_gu_swiglu_bf16<<<g_gu, 256, 0, eng->stream>>>(d_x_norm, W.gu_w, d_mlp_act, B_bucket, (int)Il, (int)Hl);
        k_vlm_decode_gemv_res_bf16<<<g_o, 256, 0, eng->stream>>>(d_mlp_act, W.down_w, d_x, B_bucket, (int)Hl, (int)Il);
    }
    k_vlm_rmsnorm<<<B_bucket, 256, 0, eng->stream>>>(d_x, eng->q_final_norm, d_x_norm, B_bucket, (int)Hl, 1e-6f);
    dim3 g_lm(((int)eng->cfg.vocab_size + 7) / 8, B_bucket);
    k_vlm_decode_gemv_bf16<<<g_lm, 256, 0, eng->stream>>>(d_x_norm, eng->q_lm_head, nullptr, d_logits, B_bucket, (int)eng->cfg.vocab_size, (int)Hl, 1);
    /* Use sampler_scratch (32 KiB) for fast 64-CTA greedy argmax + stochastic radix fallback! */
    float *d_pv = (float *)vlm_carve_ptr(&cur, 32768ULL);
    int32_t *d_pi = (int32_t *)(d_pv + 512);
    uint32_t *d_pb = (uint32_t *)(d_pi + 512);
    dim3 g_s1(64, B_bucket);
    k_vlm_greedy_stage1<<<g_s1, 256, 0, eng->stream>>>(d_logits, eng->d_ctrl, d_pv, d_pi, d_pb, B_bucket, (int)eng->cfg.vocab_size);
    k_vlm_greedy_stage2<<<B_bucket, 64, 0, eng->stream>>>(d_pv, d_pi, d_pb, eng->d_ctrl, eng->d_out_tokens, B_bucket);
    k_vlm_sample_step<<<B_bucket, 256, 0, eng->stream>>>(d_logits, eng->d_ctrl, eng->d_out_tokens, B_bucket, (int)eng->cfg.vocab_size, 0);
    k_vlm_commit_row_verdict<<<1, 32, 0, eng->stream>>>(eng->d_ctrl, B_bucket, 1);
    cudaGraph_t graph = nullptr;
    if (cudaStreamEndCapture(eng->stream, &graph) != cudaSuccess || !graph) return VLM_ERR_CUDA;
    cudaError_t ce = cudaGraphInstantiate(&eng->decode_graphs[bucket_idx], graph, 0);
    cudaGraphDestroy(graph);
    if (ce != cudaSuccess) return VLM_ERR_CUDA;
    if (cudaGraphUpload(eng->decode_graphs[bucket_idx], eng->stream) != cudaSuccess) {
        cudaGraphExecDestroy(eng->decode_graphs[bucket_idx]);
        eng->decode_graphs[bucket_idx] = nullptr;
        return VLM_ERR_CUDA;
    }
    return (cudaStreamSynchronize(eng->stream) == cudaSuccess) ? VLM_OK : VLM_ERR_CUDA;
}

static inline int vlm_run_decode(VlmEngine *eng, const VlmDecodeRequest *req, VlmError *err) {
    uint32_t B = req->batch_size, R = req->replay_steps;
    if (B == 0u || B > eng->cfg.max_batch || !req->seqs) return VLM_ERR_INVALID_ARG;
    if (R > eng->cfg.max_gen) return VLM_ERR_BOUNDS;
    VlmSeqSlot *slots[VLM_QWEN_MAX_BATCH_CAP];
    for (uint32_t b = 0; b < B; ++b) {
        slots[b] = vlm_lookup_seq(eng, req->seqs[b], 0);
        if (!slots[b]) return VLM_ERR_INVALID_ARG;
        for (uint32_t p = 0; p < b; ++p) if (slots[p] == slots[b]) return VLM_ERR_INVALID_ARG;
    }
    uint64_t tok_bytes = (uint64_t)B * (uint64_t)R * 4ULL;
    int rc = vlm_validate_span(eng, req->out_tokens, tok_bytes, 1, err);
    if (rc != VLM_OK) return rc;
    rc = vlm_validate_span(eng, req->out_lens, (uint64_t)B * 4ULL, 1, err);
    if (rc != VLM_OK) return rc;
    rc = vlm_validate_span(eng, req->out_row_status, (uint64_t)B * 4ULL, 1, err);
    if (rc != VLM_OK) return rc;
    if (vlm_spans_overlap(req->out_tokens, tok_bytes, req->out_lens, B * 4ULL) ||
        vlm_spans_overlap(req->out_tokens, tok_bytes, req->out_row_status, B * 4ULL) ||
        vlm_spans_overlap(req->out_lens, B * 4ULL, req->out_row_status, B * 4ULL))
        return VLM_ERR_INVALID_ARG;
    rc = vlm_validate_sampling_params(req->temperature, req->top_p, err);
    if (rc != VLM_OK) return rc;

    uint32_t z_lens[VLM_QWEN_MAX_BATCH_CAP] = {0}, r_st[VLM_QWEN_MAX_BATCH_CAP] = {0};
    if (R == 0u) {
        for (uint32_t b = 0; b < B; ++b) r_st[b] = slots[b]->finished ? VLM_ROW_INACTIVE_PRIOR_EOS : VLM_ROW_OK;
        rc = vlm_write_u32_span(eng, req->out_lens, z_lens, B, err);
        return (rc == VLM_OK) ? vlm_write_u32_span(eng, req->out_row_status, r_st, B, err) : rc;
    }
    int any_active = 0;
    for (uint32_t b = 0; b < B; ++b) {
        if (!slots[b]->has_pending_token) return VLM_ERR_INVALID_ARG;
        if (!slots[b]->finished) {
            if (slots[b]->seq_len > slots[b]->max_slots || R > slots[b]->max_slots - slots[b]->seq_len) return VLM_ERR_BOUNDS;
            if (slots[b]->rope_pos >= eng->cfg.max_rope_pos || R > eng->cfg.max_rope_pos - slots[b]->rope_pos) return VLM_ERR_BOUNDS;
            any_active = 1;
        }
    }
    if (!any_active) {
        std::vector<int32_t> pads((size_t)(B * R), eng->pad_id);
        for (uint32_t b = 0; b < B; ++b) r_st[b] = VLM_ROW_INACTIVE_PRIOR_EOS;
        rc = vlm_write_u32_span(eng, req->out_tokens, (const uint32_t *)pads.data(), B * R, err);
        if (rc == VLM_OK) rc = vlm_write_u32_span(eng, req->out_lens, z_lens, B, err);
        return (rc == VLM_OK) ? vlm_write_u32_span(eng, req->out_row_status, r_st, B, err) : rc;
    }

    int bidx = 0;
    while (bidx < 3 && (int)eng->decode_bucket_sizes[bidx] < (int)B) ++bidx;
    int B_bucket = (int)eng->decode_bucket_sizes[bidx];
    VlmDeviceCtrl h_ctrl; memset(&h_ctrl, 0, sizeof(h_ctrl));
    h_ctrl.active_B = B; h_ctrl.call_step = 0u; h_ctrl.ignore_eos = req->ignore_eos;
    h_ctrl.num_eos_ids = eng->num_eos_ids; memcpy(h_ctrl.eos_ids, eng->eos_ids, sizeof(h_ctrl.eos_ids));
    h_ctrl.pad_id = eng->pad_id; h_ctrl.max_gen = eng->cfg.max_gen;
    h_ctrl.max_pages = eng->cfg.max_pages; h_ctrl.vocab_size = eng->cfg.vocab_size;
    h_ctrl.temperature = req->temperature; h_ctrl.top_p = req->top_p;
    uint32_t prior_fin[VLM_QWEN_MAX_BATCH_CAP] = {0}, row_need[VLM_QWEN_MAX_BATCH_CAP] = {0}, active_pages = 0u;
    for (uint32_t b = 0; b < B; ++b) {
        if (!slots[b]->finished) {
            uint32_t np = (slots[b]->seq_len + R + 15u) / 16u;
            if (np > slots[b]->num_pages) np = slots[b]->num_pages;
            row_need[b] = np;
            if (np > active_pages) active_pages = np;
        }
    }
    for (int b = 0; b < B_bucket; ++b) {
        if (b < (int)B) {
            h_ctrl.cur_tok[b] = slots[b]->cur_tok; h_ctrl.seq_len[b] = slots[b]->seq_len;
            h_ctrl.max_slots[b] = slots[b]->max_slots; h_ctrl.rope_pos[b] = slots[b]->rope_pos;
            h_ctrl.finished[b] = slots[b]->finished; prior_fin[b] = slots[b]->finished;
            h_ctrl.rng_seed[b] = slots[b]->rng_seed; h_ctrl.rng_step[b] = slots[b]->rng_step;
        } else {
            h_ctrl.finished[b] = 1u; h_ctrl.cur_tok[b] = eng->pad_id;
        }
    }
    auto fail_decode = [&](const char *why) -> int {
        eng->poisoned = 1u;
        int drc = vlm_drain_stream(eng, err, why);
        if (drc != VLM_OK) return drc;
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_DRAINED, "%s failed", why);
        return VLM_ERR_CUDA;
    };
    uint8_t *st_p = (uint8_t *)eng->h_stage;
    size_t o_pt = (sizeof(h_ctrl) + 15u) & ~15u, b_pt = (size_t)B * active_pages * 4u;
    memcpy(st_p, &h_ctrl, sizeof(h_ctrl));
    if (b_pt) {
        memset(st_p + o_pt, 0, b_pt);
        for (uint32_t b = 0; b < B; ++b)
            if (row_need[b])
                memcpy(st_p + o_pt + (size_t)b * active_pages * 4u, slots[b]->page_ids, row_need[b] * 4u);
    }
    if (cudaMemcpyAsync(eng->d_ctrl, st_p, sizeof(h_ctrl), cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        (active_pages && cudaMemcpy2DAsync(eng->d_page_table, (size_t)eng->cfg.max_pages * 4u,
            st_p + o_pt, (size_t)active_pages * 4u, (size_t)active_pages * 4u, B,
            cudaMemcpyHostToDevice, eng->stream) != cudaSuccess))
        return fail_decode("decode_setup_h2d");
    for (uint32_t s = 0; s < R; ++s) {
        if (cudaGraphLaunch(eng->decode_graphs[bidx], eng->stream) != cudaSuccess)
            return fail_decode("decode_graph_launch");
    }

    int32_t *d_compact = (req->out_tokens->mem_domain == VLM_MEM_DEVICE)
        ? (int32_t *)req->out_tokens->ptr : (int32_t *)eng->d_work_base;
    dim3 g((R + 255) / 256, B);
    k_vlm_compact_out_tokens<<<g, 256, 0, eng->stream>>>(
        eng->d_out_tokens, eng->d_ctrl, d_compact, (int)B, (int)R, (int)eng->cfg.max_gen);
    if (cudaGetLastError() != cudaSuccess) return fail_decode("decode_compact_launch");

    size_t o_tok = (sizeof(VlmDeviceCtrl) + 15u) & ~15u;
    if (cudaMemcpyAsync(st_p, eng->d_ctrl, sizeof(VlmDeviceCtrl), cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess ||
        (req->out_tokens->mem_domain == VLM_MEM_HOST &&
         cudaMemcpyAsync(st_p + o_tok, d_compact, (size_t)tok_bytes, cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess))
        return fail_decode("decode_d2h");
    rc = vlm_drain_stream(eng, err, "decode_finish");
    if (rc != VLM_OK) return rc;
    VlmDeviceCtrl out_ctrl = {};
    memcpy(&out_ctrl, st_p, sizeof(out_ctrl));
    if (req->out_tokens->mem_domain == VLM_MEM_HOST)
        memcpy(req->out_tokens->ptr, st_p + o_tok, (size_t)tok_bytes);
    int any_fault = 0;
    for (uint32_t b = 0; b < B; ++b) {
        z_lens[b] = out_ctrl.out_lens[b];
        if (prior_fin[b]) r_st[b] = VLM_ROW_INACTIVE_PRIOR_EOS;
        else if (out_ctrl.row_fault[b]) { slots[b]->faulted = 1u; r_st[b] = VLM_ROW_FAULT_NONFINITE; any_fault = 1; }
        else {
            slots[b]->cur_tok = out_ctrl.cur_tok[b]; slots[b]->seq_len = out_ctrl.seq_len[b];
            slots[b]->rope_pos = out_ctrl.rope_pos[b]; slots[b]->finished = out_ctrl.finished[b];
            slots[b]->rng_step = out_ctrl.rng_step[b];
            r_st[b] = slots[b]->finished ? VLM_ROW_EOS : VLM_ROW_OK;
        }
    }
    rc = vlm_write_u32_span(eng, req->out_lens, z_lens, B, err);
    if (rc == VLM_OK) rc = vlm_write_u32_span(eng, req->out_row_status, r_st, B, err);
    if (rc != VLM_OK) return rc;
    if (any_fault) { vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "decode nonfinite fault"); return VLM_ERR_NONFINITE; }
    return VLM_OK;
}

#endif /* ALIEN_VLM_LLM_DECODE_CUH */
