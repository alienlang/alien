/* AlienVLM Sequence Lookup, Sampling Validation, & 3D M-RoPE Row Planner (<= 200 lines). */
#ifndef ALIEN_VLM_MROPE_PLAN_CUH
#define ALIEN_VLM_MROPE_PLAN_CUH

#include <cmath>
#include <vector>
#include "vlm_internal.cuh"

static inline VlmSeqSlot *vlm_lookup_seq(VlmEngine *eng, const VlmSeqHandle *h, int allow_faulted) {
    if (!eng || !h || h->reserved != 0u) return nullptr;
    if (h->engine_id != eng->engine_id || h->slot_idx >= VLM_MAX_SEQS) return nullptr;
    VlmSeqSlot *s = &eng->seq_registry[h->slot_idx];
    if (!s->live || s->seq_gen != h->seq_gen || s->model_gen != eng->model_gen) return nullptr;
    if (!allow_faulted && s->faulted) return nullptr;
    return s;
}

static inline int vlm_write_u32_span(VlmEngine *eng, const VlmBufSpan *sp, const uint32_t *src,
                                     uint32_t count, VlmError *err) {
    if (count == 0u) return VLM_OK;
    if (!eng || !sp || !sp->ptr || !src) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "null arg to write_u32_span");
        return VLM_ERR_INVALID_ARG;
    }
    uint64_t bytes = (uint64_t)count * 4ULL;
    if (sp->mem_domain == VLM_MEM_HOST) { memcpy(sp->ptr, src, (size_t)bytes); return VLM_OK; }
    if (bytes > VLM_HOST_STAGE_BYTES) {
        vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "write_u32_span exceeds host staging buffer");
        return VLM_ERR_BOUNDS;
    }
    memcpy(eng->h_stage, src, (size_t)bytes);
    if (cudaMemcpyAsync(sp->ptr, eng->h_stage, (size_t)bytes, cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) {
        eng->dma_quarantined = 1u; eng->poisoned = 1u;
        vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE, "write_u32_span H2D failed");
        return VLM_ERR_CUDA;
    }
    return vlm_drain_stream(eng, err, "write_u32_span");
}

static inline int vlm_validate_sampling_params(float temp, float top_p, VlmError *err) {
    if (!std::isfinite(temp) || temp < 0.0f || (temp > 0.0f && temp < 1e-6f) ||
        !std::isfinite(top_p) || top_p <= 0.0f || top_p > 1.0f) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "invalid temperature or top_p");
        return VLM_ERR_INVALID_ARG;
    }
    return VLM_OK;
}

/* Exact 1-pass per-row 3D M-RoPE matching HF Qwen2.5-VL groupby + binary32 pos_t schedule. */
static inline int vlm_plan_row_mrope(const VlmEngine *eng, const int32_t *row_ids, uint32_t S,
                                     uint32_t tok_base, const VlmPrefillRow &row,
                                     const VlmVisManifest *man, int check_expected,
                                     int32_t *pos_t, int32_t *pos_h, int32_t *pos_w,
                                     std::vector<uint32_t> &scatter_pairs,
                                     uint32_t &out_decode_pos_base, VlmError *err) {
    if (!eng || !row_ids || S == 0u || row.reserved != 0u) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "invalid row args in vlm_plan_row_mrope");
        return VLM_ERR_INVALID_ARG;
    }
    if (man && (man->num_media > eng->cfg.max_media_items || man->num_media > VLM_QWEN_MAX_MEDIA_CAP ||
                row.media_start > man->num_media || row.media_count > man->num_media - row.media_start)) {
        vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "media manifest slice out of bounds");
        return VLM_ERR_BOUNDS;
    }
    int64_t cur_axis = 0, max_pos = 0;
    uint32_t m_idx = 0, i = 0;
    while (i < S) {
        int32_t id = row_ids[i];
        int mod = (id == eng->image_token_id) ? 1 : (id == eng->video_token_id) ? 2 : 0;
        uint32_t j = i + 1u;
        while (j < S) {
            int32_t id2 = row_ids[j];
            int mod2 = (id2 == eng->image_token_id) ? 1 : (id2 == eng->video_token_id) ? 2 : 0;
            if (mod2 != mod) break;
            ++j;
        }
        uint32_t run_len = j - i;
        if (mod == 0) {
            if (cur_axis >= (int64_t)eng->cfg.max_rope_pos ||
                (uint64_t)run_len > (uint64_t)((int64_t)eng->cfg.max_rope_pos - cur_axis)) {
                vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "text M-RoPE exceeds max_rope_pos");
                return VLM_ERR_BOUNDS;
            }
            for (uint32_t k = 0; k < run_len; ++k) {
                int32_t p = (int32_t)(cur_axis + k);
                pos_t[i + k] = p; pos_h[i + k] = p; pos_w[i + k] = p;
                if (p > max_pos) max_pos = p;
            }
            cur_axis += run_len;
        } else {
            if (!man || m_idx >= row.media_count) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "extra modality run in prompt");
                return VLM_ERR_INVALID_ARG;
            }
            const VlmVisMediaEntry &me = man->entries[row.media_start + m_idx];
            if (check_expected) {
                if (!row.expected_media) {
                    vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "expected_media required for engine-encoded media rows");
                    return VLM_ERR_INVALID_ARG;
                }
                const VlmVisMediaEntry &ex = row.expected_media[m_idx];
                if (ex.reserved != 0u || ex.media_kind != me.media_kind || ex.grid_t != me.grid_t ||
                    ex.llm_h != me.llm_h || ex.llm_w != me.llm_w ||
                    (ex.media_kind == VLM_MEDIA_VIDEO &&
                     (!std::isfinite(ex.second_per_grid_t) || ex.second_per_grid_t != me.second_per_grid_t))) {
                    vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "expected_media descriptor mismatch");
                    return VLM_ERR_INVALID_ARG;
                }
            }
            uint32_t want_kind = (mod == 1) ? VLM_MEDIA_IMAGE : VLM_MEDIA_VIDEO;
            uint64_t prod_grid = 0ULL;
            if (me.reserved != 0u || me.media_kind != want_kind || !me.grid_t || !me.llm_h || !me.llm_w ||
                me.embed_count != run_len || !vlm_mul3_u64(me.grid_t, me.llm_h, me.llm_w, &prod_grid) ||
                prod_grid != run_len || me.embed_offset > man->total_vis_tokens ||
                me.embed_count > man->total_vis_tokens - me.embed_offset) {
                vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "modality run length/offset/kind mismatch");
                return VLM_ERR_INVALID_ARG;
            }
            if (cur_axis >= (int64_t)eng->cfg.max_rope_pos) return VLM_ERR_BOUNDS;
            int64_t rem = (int64_t)eng->cfg.max_rope_pos - 1 - cur_axis;
            if ((int64_t)(me.llm_h - 1u) > rem || (int64_t)(me.llm_w - 1u) > rem) return VLM_ERR_BOUNDS;
            volatile float spgt_f = (want_kind == VLM_MEDIA_VIDEO) ? me.second_per_grid_t : 1.0f;
            if (want_kind == VLM_MEDIA_VIDEO && (!std::isfinite((float)spgt_f) || spgt_f <= 0.0f))
                return VLM_ERR_INVALID_ARG;
            volatile float ti_f = (want_kind == VLM_MEDIA_VIDEO) ? (2.0f * spgt_f) : 1.0f;
            if (!std::isfinite((float)ti_f)) return VLM_ERR_BOUNDS;
            int64_t run_max = cur_axis;
            uint32_t k = 0;
            for (uint32_t t = 0; t < me.grid_t; ++t) {
                volatile float prod_f = (float)t * ti_f;
                if (!std::isfinite((float)prod_f) || prod_f < 0.0f || (double)prod_f >= (double)(rem + 1)) {
                    vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "video pos_t exceeds remaining RoPE budget");
                    return VLM_ERR_BOUNDS;
                }
                int64_t pt = cur_axis + (int64_t)prod_f;
                for (uint32_t h = 0; h < me.llm_h; ++h) {
                    int64_t ph = cur_axis + h;
                    for (uint32_t w = 0; w < me.llm_w; ++w, ++k) {
                        int64_t pw = cur_axis + w;
                        pos_t[i + k] = (int32_t)pt; pos_h[i + k] = (int32_t)ph; pos_w[i + k] = (int32_t)pw;
                        if (pt > run_max) run_max = pt;
                        if (ph > run_max) run_max = ph;
                        if (pw > run_max) run_max = pw;
                        scatter_pairs.push_back(tok_base + i + k);
                        scatter_pairs.push_back(me.embed_offset + k);
                    }
                }
            }
            if (run_max > max_pos) max_pos = run_max;
            cur_axis = run_max + 1;
            ++m_idx;
        }
        i = j;
    }
    if (m_idx != row.media_count) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "unconsumed manifest entries in prompt");
        return VLM_ERR_INVALID_ARG;
    }
    out_decode_pos_base = (uint32_t)(max_pos + 1);
    return VLM_OK;
}

#endif /* ALIEN_VLM_MROPE_PLAN_CUH */
