/* AlienVLM Multimodal LLM Prefill, Registry Validation, & Single-Graph Decode (<= 350 lines). */
#ifndef ALIEN_VLM_LLM_ENGINE_CUH
#define ALIEN_VLM_LLM_ENGINE_CUH

#include <cmath>
#include <vector>
#include "vlm_internal.cuh"
#include "vlm_mrope_plan.cuh"
#include "vlm_rope_norm.cuh"
#include "vlm_sm90_fa3_bf16.cuh"
#include "vlm_sm90_gemm.cuh"
#include "vlm_flash_decode.cuh"

static inline int vlm_run_prefill(VlmEngine *eng, const VlmPrefillRequest *req, VlmError *err) {
    uint32_t B = req->batch_size;
    if (B == 0u || B > eng->cfg.max_batch || !req->rows) return VLM_ERR_INVALID_ARG;
    int rc = vlm_validate_sampling_params(req->temperature, req->top_p, err);
    if (rc != VLM_OK) return rc;
    VlmSeqSlot *slots[VLM_QWEN_MAX_BATCH_CAP];
    uint64_t S_total = 0ULL;
    for (uint32_t b = 0; b < B; ++b) {
        slots[b] = vlm_lookup_seq(eng, req->rows[b].seq, 0);
        if (!slots[b] || slots[b]->seq_len != 0u || slots[b]->has_pending_token != 0u) {
            vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "invalid/non-fresh seq handle at %u", b);
            return VLM_ERR_INVALID_ARG;
        }
        for (uint32_t p = 0; p < b; ++p) if (slots[p] == slots[b]) return VLM_ERR_INVALID_ARG;
        if (req->rows[b].seq_len == 0u || req->rows[b].seq_len > slots[b]->max_slots) return VLM_ERR_BOUNDS;
        S_total += req->rows[b].seq_len;
        if (S_total > eng->cfg.max_prefill) return VLM_ERR_BOUNDS;
    }
    rc = vlm_validate_span(eng, req->input_ids, S_total * 4ULL, 0, err);
    if (rc != VLM_OK) return rc;
    rc = vlm_validate_span(eng, req->out_row_status, (uint64_t)B * 4ULL, 1, err);
    if (rc != VLM_OK) return rc;
    if (vlm_spans_overlap(req->input_ids, S_total * 4ULL, req->out_row_status, B * 4ULL)) return VLM_ERR_INVALID_ARG;
    if (req->out_first_tokens) {
        rc = vlm_validate_span(eng, req->out_first_tokens, (uint64_t)B * 4ULL, 1, err);
        if (rc != VLM_OK) return rc;
        if (vlm_spans_overlap(req->out_first_tokens, B * 4ULL, req->out_row_status, B * 4ULL) ||
            vlm_spans_overlap(req->out_first_tokens, B * 4ULL, req->input_ids, S_total * 4ULL)) return VLM_ERR_INVALID_ARG;
    }
    if (req->out_logits) {
        uint64_t lb = (uint64_t)B * eng->cfg.vocab_size * 4ULL;
        rc = vlm_validate_span(eng, req->out_logits, lb, 1, err);
        if (rc != VLM_OK) return rc;
        if (vlm_spans_overlap(req->out_logits, lb, req->out_row_status, B * 4ULL) ||
            vlm_spans_overlap(req->out_logits, lb, req->input_ids, S_total * 4ULL) ||
            (req->out_first_tokens && vlm_spans_overlap(req->out_logits, lb, req->out_first_tokens, B * 4ULL)))
            return VLM_ERR_INVALID_ARG;
    }
    VlmVisManifest snap_man{};
    const VlmVisManifest *man = nullptr;
    const __nv_bfloat16 *vis_dev = eng->d_vis_embed_buf;
    int check_exp = 0;
    uint64_t override_vb = 0ULL;
    if (req->vis_override) {
        if (!req->vis_override_manifest) return VLM_ERR_INVALID_ARG;
        snap_man = *req->vis_override_manifest;
        man = &snap_man;
        if (man->num_media > eng->cfg.max_media_items || man->num_media > VLM_QWEN_MAX_MEDIA_CAP) return VLM_ERR_BOUNDS;
        uint64_t row_bytes = (uint64_t)eng->cfg.llm_hidden * 2ULL;
        if (man->total_vis_tokens > req->vis_override->capacity_bytes / row_bytes) return VLM_ERR_BOUNDS;
        uint64_t vb = (uint64_t)man->total_vis_tokens * row_bytes;
        override_vb = vb;
        rc = vlm_validate_span(eng, req->vis_override, vb, 0, err);
        if (rc != VLM_OK) return rc;
        if (vlm_spans_overlap(req->vis_override, vb, req->out_row_status, B * 4ULL) ||
            (req->out_first_tokens && vlm_spans_overlap(req->vis_override, vb, req->out_first_tokens, B * 4ULL)) ||
            (req->out_logits && vlm_spans_overlap(req->vis_override, vb, req->out_logits, (uint64_t)B * eng->cfg.vocab_size * 4ULL)))
            return VLM_ERR_INVALID_ARG;
        if (req->vis_override->mem_domain == VLM_MEM_DEVICE) vis_dev = (const __nv_bfloat16 *)req->vis_override->ptr;
        else if (vb > (uint64_t)eng->cfg.max_vis * row_bytes) return VLM_ERR_BOUNDS;
    } else {
        if (req->vis_override_manifest) return VLM_ERR_INVALID_ARG;
        int any_media = 0;
        for (uint32_t b = 0; b < B; ++b) if (req->rows[b].media_count) any_media = 1;
        if (any_media) {
            if (!eng->vis_manifest.vis_epoch || eng->vis_manifest.model_gen != eng->model_gen ||
                req->vis_epoch != eng->vis_manifest.vis_epoch) return VLM_ERR_INVALID_ARG;
            man = &eng->vis_manifest; check_exp = 1;
        }
    }

    auto fail_drain = [&](int frc) -> int {
        if (frc == VLM_ERR_CUDA) eng->poisoned = 1u;
        int drc = vlm_drain_stream(eng, err, "prefill_abort");
        if (drc != VLM_OK) return drc;
        vlm_set_err(err, frc, VLM_DMA_DRAINED, "prefill aborted");
        return frc;
    };

    /* Single-snapshot input_ids copy + [0, V) validation (defer host H2D until ALL host checks pass!). */
    std::vector<int32_t> h_ids((size_t)S_total);
    if (req->input_ids->mem_domain == VLM_MEM_HOST) {
        memcpy(h_ids.data(), req->input_ids->ptr, (size_t)(S_total * 4ULL));
        for (uint64_t i = 0; i < S_total; ++i)
            if (h_ids[i] < 0 || h_ids[i] >= (int32_t)eng->cfg.vocab_size) return VLM_ERR_INVALID_ARG;
    } else {
        if (cudaMemcpyAsync(eng->d_prefill_tok_ids, req->input_ids->ptr, (size_t)(S_total * 4ULL), cudaMemcpyDeviceToDevice, eng->stream) != cudaSuccess ||
            cudaMemsetAsync(&eng->d_ctrl->bad_tok_flag, 0, sizeof(uint32_t), eng->stream) != cudaSuccess)
            return fail_drain(VLM_ERR_CUDA);
        k_vlm_validate_token_ids<<<(int)((S_total + 255) / 256), 256, 0, eng->stream>>>(
            eng->d_prefill_tok_ids, (int)S_total, (int)eng->cfg.vocab_size, &eng->d_ctrl->bad_tok_flag);
        if (cudaGetLastError() != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
        size_t ids_b = (size_t)(S_total * 4ULL);
        uint8_t *st_b = (uint8_t *)eng->h_stage;
        if (cudaMemcpyAsync(st_b, eng->d_prefill_tok_ids, ids_b, cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess ||
            cudaMemcpyAsync(st_b + ids_b, &eng->d_ctrl->bad_tok_flag, sizeof(uint32_t), cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess)
            return fail_drain(VLM_ERR_CUDA);
        rc = vlm_drain_stream(eng, err, "prefill_tok_validate");
        if (rc != VLM_OK) return rc;
        uint32_t bad_tok = 0u;
        memcpy(&bad_tok, st_b + ids_b, sizeof(uint32_t));
        if (bad_tok) return VLM_ERR_INVALID_ARG;
        memcpy(h_ids.data(), st_b, ids_b);
    }

    /* Plan M-RoPE + scatter pairs + page table BEFORE launching any host H2D DMA. */
    std::vector<int32_t> pos_3d((size_t)(3ULL * S_total), 0);
    std::vector<uint32_t> scatter_pairs;
    uint32_t dec_base[VLM_QWEN_MAX_BATCH_CAP] = {0};
    VlmDeviceCtrl h_ctrl; memset(&h_ctrl, 0, sizeof(h_ctrl));
    h_ctrl.active_B = B; h_ctrl.ignore_eos = req->ignore_eos;
    h_ctrl.num_eos_ids = eng->num_eos_ids; memcpy(h_ctrl.eos_ids, eng->eos_ids, sizeof(h_ctrl.eos_ids));
    h_ctrl.pad_id = eng->pad_id; h_ctrl.max_gen = eng->cfg.max_gen;
    h_ctrl.max_pages = eng->cfg.max_pages; h_ctrl.vocab_size = eng->cfg.vocab_size;
    h_ctrl.temperature = req->temperature; h_ctrl.top_p = req->top_p;
    int max_row_len = 0;
    uint32_t tok_off = 0;
    for (uint32_t b = 0; b < B; ++b) {
        h_ctrl.prefill_cu_seqlens[b] = (int32_t)tok_off;
        h_ctrl.rng_seed[b] = slots[b]->rng_seed; h_ctrl.rng_step[b] = slots[b]->rng_step;
        uint32_t S_b = req->rows[b].seq_len;
        if ((int)S_b > max_row_len) max_row_len = (int)S_b;
        rc = vlm_plan_row_mrope(eng, h_ids.data() + tok_off, S_b, tok_off, req->rows[b], man, check_exp,
                                pos_3d.data() + tok_off, pos_3d.data() + S_total + tok_off,
                                pos_3d.data() + 2 * S_total + tok_off, scatter_pairs, dec_base[b], err);
        if (rc != VLM_OK) return rc;
        tok_off += S_b;
    }
    h_ctrl.prefill_cu_seqlens[B] = (int32_t)tok_off;
    uint32_t num_pairs = (uint32_t)(scatter_pairs.size() / 2u);
    if (num_pairs > eng->cfg.max_prefill) return VLM_ERR_BOUNDS;

    if (req->vis_override && req->vis_override->mem_domain == VLM_MEM_HOST) {
        eng->vis_manifest.vis_epoch = 0ULL; /* Retire published epoch ONLY after all host validation succeeds. */
        if (override_vb > 0ULL) {
            memcpy(eng->h_stage, req->vis_override->ptr, (size_t)override_vb);
            if (cudaMemcpyAsync(eng->d_vis_embed_buf, eng->h_stage, (size_t)override_vb, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) {
                eng->dma_quarantined = 1u; eng->poisoned = 1u;
                vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE, "prefill vis_override H2D failed");
                return VLM_ERR_CUDA;
            }
            rc = vlm_drain_stream(eng, err, "prefill_vis_override_h2d");
            if (rc != VLM_OK) return rc;
        }
    }
    if (req->input_ids->mem_domain == VLM_MEM_HOST) {
        memcpy(eng->h_stage, h_ids.data(), (size_t)(S_total * 4ULL));
        if (cudaMemcpyAsync(eng->d_prefill_tok_ids, eng->h_stage, (size_t)(S_total * 4ULL), cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) {
            eng->dma_quarantined = 1u; eng->poisoned = 1u;
            vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE, "prefill ids H2D failed");
            return VLM_ERR_CUDA;
        }
        rc = vlm_drain_stream(eng, err, "prefill_ids_h2d");
        if (rc != VLM_OK) return rc;
    }

    uint32_t active_pages = 0u, row_need[VLM_QWEN_MAX_BATCH_CAP] = {0};
    for (uint32_t b = 0; b < B; ++b) {
        uint32_t np = (slots[b]->seq_len + req->rows[b].seq_len + 15u) / 16u;
        if (np > slots[b]->num_pages) np = slots[b]->num_pages;
        row_need[b] = np;
        if (np > active_pages) active_pages = np;
    }
    uint8_t *st_p = (uint8_t *)eng->h_stage;
    size_t o_ct = 0, b_ct = sizeof(h_ctrl);
    size_t o_p3 = o_ct + ((b_ct + 15u) & ~15u), b_p3 = pos_3d.size() * 4u;
    size_t o_pt = o_p3 + ((b_p3 + 15u) & ~15u), b_pt = (size_t)B * active_pages * 4u;
    size_t o_sc = o_pt + ((b_pt + 15u) & ~15u), b_sc = scatter_pairs.size() * 4u;
    memcpy(st_p + o_ct, &h_ctrl, b_ct);
    memcpy(st_p + o_p3, pos_3d.data(), b_p3);
    if (b_pt) {
        memset(st_p + o_pt, 0, b_pt);
        for (uint32_t b = 0; b < B; ++b)
            if (row_need[b])
                memcpy(st_p + o_pt + (size_t)b * active_pages * 4u, slots[b]->page_ids, row_need[b] * 4u);
    }
    if (num_pairs) memcpy(st_p + o_sc, scatter_pairs.data(), b_sc);
    if (cudaMemcpyAsync(eng->d_ctrl, st_p + o_ct, b_ct, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        cudaMemcpyAsync(eng->d_prefill_pos_3d, st_p + o_p3, b_p3, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess ||
        (active_pages && cudaMemcpy2DAsync(eng->d_page_table, (size_t)eng->cfg.max_pages * 4u,
            st_p + o_pt, (size_t)active_pages * 4u, (size_t)active_pages * 4u, B,
            cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) ||
        (num_pairs && cudaMemcpyAsync(eng->d_vis_scatter_idx, st_p + o_sc, b_sc, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess))
        return fail_drain(VLM_ERR_CUDA);

    /* Carve prefill_work pointers monotonically. */
    uint8_t *cur = eng->d_work_base;
    uint64_t Sp = eng->cfg.max_prefill, Hl = eng->cfg.llm_hidden, Il = eng->cfg.llm_inter;
    uint64_t Kvl = (uint64_t)eng->cfg.llm_kv_heads * eng->cfg.llm_head_dim;
    auto *d_x       = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Sp * Hl * 2ULL);
    auto *d_x_norm  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Sp * Hl * 2ULL);
    auto *d_qkv     = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Sp * (Hl + 2ULL * Kvl) * 2ULL);
    auto *d_q_rot   = (__nv_bfloat16 *)vlm_carve_ptr(&cur, (Sp + VLM_TMA_GUARD_ROWS) * Hl * 2ULL);
    auto *d_k_cont  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, (Sp + VLM_TMA_GUARD_ROWS) * Kvl * 2ULL);
    auto *d_v_cont  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, (Sp + VLM_TMA_GUARD_ROWS) * Kvl * 2ULL);
    auto *d_attn_o  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, Sp * Hl * 2ULL);
    auto *d_mlp_gu  = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 2048ULL * 2ULL * Il * 2ULL);
    auto *d_mlp_act = (__nv_bfloat16 *)vlm_carve_ptr(&cur, 2048ULL * Il * 2ULL);
    auto *d_logits  = (float *)vlm_carve_ptr(&cur, (uint64_t)eng->cfg.max_batch * eng->cfg.vocab_size * 4ULL);

    int S = (int)S_total;
    k_vlm_embed_gather<<<S, 256, 0, eng->stream>>>(eng->d_prefill_tok_ids, eng->q_embed, d_x, S, (int)Hl, (int)eng->cfg.vocab_size);
    if (num_pairs) k_vlm_vis_scatter<<<(int)num_pairs, 256, 0, eng->stream>>>(vis_dev, eng->d_vis_scatter_idx, d_x, (int)num_pairs, (int)Hl);

    for (uint32_t l = 0; l < eng->cfg.llm_layers; ++l) {
        const VlmQwenLlmLayerPtrs &W = eng->q_llm[l];
        k_vlm_rmsnorm<<<S, 256, 0, eng->stream>>>(d_x, W.in_norm, d_x_norm, S, (int)Hl, 1e-6f);
        rc = vlm_chunked_gemm_bf16(eng, d_x_norm, Sp, W.qkv_w, d_qkv, Sp, S, (int)(Hl + 2 * Kvl), (int)Hl, 4096, 1, 0);
        if (rc != VLM_OK) return fail_drain(rc);
        k_vlm_prefill_rope3d_kv<<<S, 256, 0, eng->stream>>>(
            d_qkv, W.qkv_b, eng->d_prefill_pos_3d, eng->d_rope3d_cos_sin, eng->d_ctrl, eng->d_page_table,
            d_q_rot, d_k_cont, d_v_cont, eng->d_kv_cache, eng->d_ctrl->prefill_row_fault,
            S, (int)l, (int)eng->cfg.llm_heads, (int)eng->cfg.llm_kv_heads,
            (int)eng->cfg.max_rope_pos, (int)eng->cfg.max_pages, (int)B);
        if (cudaGetLastError() != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
        rc = vlm_dispatch_varlen_attn(eng->caps, req->opt_flags, d_q_rot, d_k_cont, d_v_cont, d_attn_o,
                                      eng->d_ctrl->prefill_cu_seqlens, (int)B, max_row_len,
                                      (int)eng->cfg.llm_heads, (int)eng->cfg.llm_kv_heads, 128, rsqrtf(128.0f), 1, eng->stream, S);
        if (rc != VLM_OK) return fail_drain(rc);
        rc = vlm_chunked_gemm_bf16(eng, d_attn_o, Sp, W.o_w, d_x_norm, Sp, S, (int)Hl, (int)Hl, 4096, 1, 0);
        if (rc != VLM_OK) return fail_drain(rc);
        k_vlm_add_bias_res<<<S, 256, 0, eng->stream>>>(d_x, d_x_norm, nullptr, S, (int)Hl);
        k_vlm_rmsnorm<<<S, 256, 0, eng->stream>>>(d_x, W.post_norm, d_x_norm, S, (int)Hl, 1e-6f);
        for (int start = 0; start < S; start += 2048) {
            int mc = (S - start < 2048) ? (S - start) : 2048;
            int mpad = (start + mc == S) ? vlm_pick_qwen_mpad(mc) : mc;
            rc = vlm_gemm_bf16_checked(eng, d_x_norm, (uint64_t)start, Sp, W.gu_w, d_mlp_gu, 0ULL, 2048ULL, mc, mpad, (int)(2 * Il), (int)Hl, 0);
            if (rc != VLM_OK) return fail_drain(rc);
            k_vlm_swiglu<<<mc, 256, 0, eng->stream>>>(d_mlp_gu, nullptr, d_mlp_act, mc, (int)Il);
            rc = vlm_gemm_bf16_checked(eng, d_mlp_act, 0ULL, 2048ULL, W.down_w, d_attn_o, (uint64_t)start, Sp, mc, mpad, (int)Hl, (int)Il, 0);
            if (rc != VLM_OK) return fail_drain(rc);
        }
        k_vlm_add_bias_res<<<S, 256, 0, eng->stream>>>(d_x, d_attn_o, nullptr, S, (int)Hl);
    }

    /* Gather last token of each prompt row -> final RMSNorm -> lm_head [B, V] FP32 logits. */
    for (uint32_t b = 0; b < B; ++b) {
        int last_t = h_ctrl.prefill_cu_seqlens[b + 1] - 1;
        k_vlm_rmsnorm<<<1, 256, 0, eng->stream>>>(d_x + (size_t)last_t * Hl, eng->q_final_norm, d_x_norm + (size_t)b * Hl, 1, (int)Hl, 1e-6f);
    }
    int bpad = vlm_pick_small_mpad((int)B, (int)eng->cfg.max_batch);
    rc = vlm_gemm_bf16_checked(eng, d_x_norm, 0ULL, Sp, eng->q_lm_head, d_logits, 0ULL, eng->cfg.max_batch, (int)B, bpad, (int)eng->cfg.vocab_size, (int)Hl, 1);
    if (rc != VLM_OK) return fail_drain(rc);
    if (req->emit_first_token) {
        k_vlm_sample_step<<<(int)B, 256, 0, eng->stream>>>(d_logits, eng->d_ctrl, eng->d_out_tokens, (int)B, (int)eng->cfg.vocab_size, 1);
    } else {
        k_vlm_check_logits_finite_fp32<<<(int)B, 256, 0, eng->stream>>>(d_logits, eng->d_ctrl, (int)B, (int)eng->cfg.vocab_size);
    }
    if (cudaGetLastError() != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
    if (req->out_logits) {
        uint64_t lb = (uint64_t)B * eng->cfg.vocab_size * 4ULL;
        cudaError_t ce = (req->out_logits->mem_domain == VLM_MEM_DEVICE)
            ? cudaMemcpyAsync(req->out_logits->ptr, d_logits, (size_t)lb, cudaMemcpyDeviceToDevice, eng->stream)
            : cudaMemcpyAsync(eng->h_stage, d_logits, (size_t)lb, cudaMemcpyDeviceToHost, eng->stream);
        if (ce != cudaSuccess) return fail_drain(VLM_ERR_CUDA);
    }
    uint8_t *ctrl_dst = (uint8_t *)eng->h_stage + (32ULL << 20);
    if (cudaMemcpyAsync(ctrl_dst, eng->d_ctrl, sizeof(VlmDeviceCtrl), cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess)
        return fail_drain(VLM_ERR_CUDA);
    rc = vlm_drain_stream(eng, err, "prefill_finish");
    if (rc != VLM_OK) return rc;
    VlmDeviceCtrl out_ctrl = {};
    memcpy(&out_ctrl, ctrl_dst, sizeof(out_ctrl));
    if (req->out_logits && req->out_logits->mem_domain == VLM_MEM_HOST)
        memcpy(req->out_logits->ptr, eng->h_stage, (size_t)((uint64_t)B * eng->cfg.vocab_size * 4ULL));

    uint32_t row_st[VLM_QWEN_MAX_BATCH_CAP] = {0};
    int32_t first_toks[VLM_QWEN_MAX_BATCH_CAP] = {0};
    int any_fault = 0;
    for (uint32_t b = 0; b < B; ++b) {
        if (out_ctrl.prefill_row_fault[b]) {
            slots[b]->faulted = 1u; row_st[b] = VLM_ROW_FAULT_NONFINITE; any_fault = 1;
        } else {
            slots[b]->seq_len = req->rows[b].seq_len;
            slots[b]->rope_pos = dec_base[b];
            slots[b]->rope_delta = (int32_t)dec_base[b] - (int32_t)req->rows[b].seq_len;
            slots[b]->has_pending_token = req->emit_first_token ? 1u : 0u;
            slots[b]->cur_tok = req->emit_first_token ? out_ctrl.cur_tok[b] : 0;
            slots[b]->rng_step = out_ctrl.rng_step[b];
            slots[b]->finished = req->emit_first_token ? out_ctrl.finished[b] : 0u;
            row_st[b] = slots[b]->finished ? VLM_ROW_EOS : VLM_ROW_OK;
            first_toks[b] = slots[b]->cur_tok;
        }
    }
    rc = vlm_write_u32_span(eng, req->out_row_status, row_st, B, err);
    if (rc != VLM_OK) return rc;
    if (req->emit_first_token && req->out_first_tokens) {
        rc = vlm_write_u32_span(eng, req->out_first_tokens, (const uint32_t *)first_toks, B, err);
        if (rc != VLM_OK) return rc;
    }
    if (any_fault) { vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "prefill nonfinite fault"); return VLM_ERR_NONFINITE; }
    return VLM_OK;
}

#include "vlm_llm_decode.cuh"

#endif /* ALIEN_VLM_LLM_ENGINE_CUH */
