#ifndef ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H
#define ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H

/* rt_cuda_cluster_migrate.h -- Live Zero-Downtime Mid-Generation KV-Cache Request Migration
 * and Dynamic Active-Batch Rebalancing for 8-GPU DP=2 x TP=4 Llama-3 Serving.
 *
 * Builds directly on rt_cuda_kv_xfer.h (4-lane parallel shard-local GPU P2P NCCL lanes,
 * zero-spill PTX pack/unpack & BF16<->FP8 wire compression, dedicated high-priority kv_stream):
 *   - LLAMA3_MIG_SEND: live mid-generation KV + seq_pos + last_tok transfer with optional
 *     source KV page scrubbing/reclamation (zero leaked KV pages).
 *   - LLAMA3_MIG_RECV: receives migrated KV into any allocated dst_seq slot (set_step mode
 *     0 = KV only, 1 = KV + step + token, 2 = KV + single-slot token without disturbing step).
 *   - LLAMA3_MIG_RECV_COMMIT: commits an async background KV receive into any allocated slot
 *     (including free slots >= active m->batch) with zero impact on in-flight batched decode.
 *   - LLAMA3_MIG_SET_BATCH: collective TP=4 live active-batch resize (1 <= B <= max_batch)
 *     with zero weight reload and locked split-KV partition size for 100% bit-exact parity.
 *   - LLAMA3_MIG_SET_STEP: commits step + batch input tokens after multi-request migration.
 *   - LLAMA3_MIG_RECLAIM: explicitly scrubs and reclaims local sequence KV pages.
 *   - LLAMA3_MIG_INFO: telemetry and page-ownership accounting for zero-leak verification.
 */

#include "rt_cuda_kv_xfer.h"

#define RT_MIG_OP_SET_BATCH 75

typedef struct {
    const RtLlama3Model *model;
    int max_batch;
    uint32_t active_pages[LLAMA3_MAX_BATCH];
    uint32_t seq_pos[LLAMA3_MAX_BATCH];
    uint32_t last_tok[LLAMA3_MAX_BATCH];
    uint64_t mig_out_count;
    uint64_t mig_in_count;
    uint64_t pages_reclaimed;
    uint64_t total_mig_bytes;
    uint64_t total_mig_us;
    uint64_t batch_switches;
} RtMigState;

static RtMigState *rt_mig_state(RtState *st, bool create) {
    RtMigState *mg = st ? (RtMigState *)st->mig_state : NULL;
    if (mg || !create || !st) return mg;
    mg = (RtMigState *)calloc(1, sizeof(*mg));
    if (mg) st->mig_state = mg;
    return mg;
}

static void rt_mig_cleanup(RtState *st) {
    if (!st || !st->mig_state) return;
    free(st->mig_state);
    st->mig_state = NULL;
}

static RtMigState *rt_mig_sync_model(RtState *st, const RtLlama3Model *m) {
    RtMigState *mg = rt_mig_state(st, m != NULL);
    if (!mg) return NULL;
    if (!m) {
        memset(mg, 0, sizeof(*mg));
        return mg;
    }
    if (mg->model != m) {
        memset(mg, 0, sizeof(*mg));
        mg->model = m;
        mg->max_batch = m->batch;
    }
    return mg;
}

static int rt_mig_max_seqs(const RtState *st, const RtLlama3Model *m) {
    if (m->spec) return 1;
    const RtMigState *mg = st ? (const RtMigState *)st->mig_state : NULL;
    return (mg && mg->model == m && mg->max_batch > 0) ? mg->max_batch : m->batch;
}

static uint64_t rt_mig_active_pages_sum(const RtState *st) {
    const RtMigState *mg = st ? (const RtMigState *)st->mig_state : NULL;
    if (!mg) return 0;
    uint64_t sum = 0;
    for (int i = 0; i < LLAMA3_MAX_BATCH; ++i) sum += (uint64_t)mg->active_pages[i];
    return sum;
}

/* Overflow-checked, alignment-checked, pool-bounded KV geometry for any allocated slot seq. */
static bool rt_mig_geom(const RtState *st, const RtLlama3Model *m, int seq, int n_blocks, int wire_kv,
                        uint64_t *seq_kv_off, uint64_t *seq_sc_off,
                        uint64_t *local_kv_bytes, uint64_t *local_sc_bytes,
                        uint64_t *wire_kv_bytes, uint64_t *wire_sc_bytes,
                        uint64_t *layer_wire_bytes, uint64_t *payload_wire_bytes,
                        char *errcode, char *errbuf, size_t errsz) {
    int max_seqs = rt_mig_max_seqs(st, m);
    if (seq < 0 || seq >= max_seqs || n_blocks < 1 || n_blocks > m->blocks) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration seq=%d or n_blocks=%d out of range (seqs=%d blocks=%d)",
                 seq, n_blocks, max_seqs, m->blocks);
        return false;
    }
    if (wire_kv != L3T_KV_BF16 && wire_kv != L3T_KV_INT8 && wire_kv != L3T_KV_FP8) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration unsupported wire dtype %d", wire_kv);
        return false;
    }
    if (m->world < 1 || m->shape.kv <= 0 || (m->shape.kv % m->world) != 0 ||
        m->shape.heads <= 0 || (m->shape.heads % m->world) != 0 ||
        m->shape.dim <= 0 || (m->shape.dim % m->world) != 0 ||
        m->shape.dh <= 0 || m->shape.layers <= 0 || (uint32_t)m->shape.layers * 4u > RT_KVX_MAX_SEGS) {
        strcpy(errcode, "ERR_INTERNAL");
        snprintf(errbuf, errsz, "migration invalid model KV geometry");
        return false;
    }
    uint64_t hkv = (uint64_t)(m->shape.kv / m->world);
    uint64_t dh = (uint64_t)m->shape.dh;
    uint64_t blk_elems = 0;
    uint64_t local_blk_kv = 0, wire_blk_kv = 0, blk_sc = 0;
    uint64_t seq_blks = 0, s_kv = 0, s_sc = 0;
    uint64_t l_local_kv = 0, l_local_sc = 0, l_wire_kv = 0, l_wire_sc = 0;
    uint64_t kv2 = 0, sc2 = 0, l_tot = 0, payload = 0;
    uint64_t end_kv = 0, end_sc = 0;
    uint64_t local_elem = (m->kv_dtype == L3T_KV_BF16) ? 2u : 1u;
    uint64_t wire_elem = (wire_kv == L3T_KV_BF16) ? 2u : 1u;

    if (__builtin_mul_overflow(hkv, (uint64_t)RT_PA_BLOCK, &blk_elems) ||
        __builtin_mul_overflow(blk_elems, 2u, &blk_sc) ||
        __builtin_mul_overflow(blk_elems, dh, &blk_elems) ||
        __builtin_mul_overflow(blk_elems, local_elem, &local_blk_kv) ||
        __builtin_mul_overflow(blk_elems, wire_elem, &wire_blk_kv) ||
        __builtin_mul_overflow((uint64_t)seq, (uint64_t)m->blocks, &seq_blks) ||
        __builtin_mul_overflow(seq_blks, local_blk_kv, &s_kv) ||
        __builtin_mul_overflow(seq_blks, blk_sc, &s_sc) ||
        __builtin_mul_overflow((uint64_t)n_blocks, local_blk_kv, &l_local_kv) ||
        __builtin_mul_overflow((uint64_t)n_blocks, wire_blk_kv, &l_wire_kv) ||
        __builtin_mul_overflow((uint64_t)n_blocks, blk_sc, &l_local_sc) ||
        __builtin_mul_overflow(l_wire_kv, 2u, &kv2) ||
        __builtin_add_overflow(s_kv, l_local_kv, &end_kv) ||
        __builtin_add_overflow(s_sc, l_local_sc, &end_sc)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration byte size overflow");
        return false;
    }
    if (m->kv_dtype == L3T_KV_BF16) l_local_sc = 0u;
    l_wire_sc = (wire_kv == L3T_KV_BF16) ? 0u : ((uint64_t)n_blocks * blk_sc);
    if (__builtin_mul_overflow(l_wire_sc, 2u, &sc2) ||
        __builtin_add_overflow(kv2, sc2, &l_tot) ||
        __builtin_mul_overflow(l_tot, (uint64_t)m->shape.layers, &payload)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration total payload size overflow");
        return false;
    }
    if ((s_kv & 15u) || (l_local_kv & 15u) || (l_wire_kv & 15u) || (l_wire_sc & 15u) ||
        (m->kv_dtype != L3T_KV_BF16 && ((s_sc & 15u) || (l_local_sc & 15u)))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration KV slice is not 16-byte aligned");
        return false;
    }
    if (end_kv > (uint64_t)m->layer[0].keys.nbytes || end_kv > (uint64_t)m->layer[0].values.nbytes) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration KV slice exceeds layer KV pool bounds");
        return false;
    }
    if (m->kv_dtype != L3T_KV_BF16 &&
        (end_sc > (uint64_t)m->layer[0].kscale.nbytes || end_sc > (uint64_t)m->layer[0].vscale.nbytes)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration KV slice exceeds layer scale pool bounds");
        return false;
    }
    *seq_kv_off = s_kv;
    *seq_sc_off = s_sc;
    *local_kv_bytes = l_local_kv;
    *local_sc_bytes = l_local_sc;
    *wire_kv_bytes = l_wire_kv;
    *wire_sc_bytes = l_wire_sc;
    *layer_wire_bytes = l_tot;
    *payload_wire_bytes = payload;
    return true;
}

/* Uploads segment tables for any allocated slot seq (< max_seqs) into g_kvx metadata arrays. */
static bool rt_mig_upload_tables(RtState *st, const RtLlama3Model *m, int seq, int n_blocks,
                                 int wire_kv, uint32_t *out_spl, uint64_t *out_payload,
                                 char *errcode, char *errbuf, size_t errsz) {
    uint64_t s_kv = 0, s_sc = 0, l_lkv = 0, l_lsc = 0, l_wkv = 0, l_wsc = 0, l_tot = 0, payload = 0;
    if (!rt_mig_geom(st, m, seq, n_blocks, wire_kv, &s_kv, &s_sc, &l_lkv, &l_lsc,
                     &l_wkv, &l_wsc, &l_tot, &payload, errcode, errbuf, errsz))
        return false;
    uint64_t h_ptrs[RT_KVX_MAX_SEGS], h_offs[RT_KVX_MAX_SEGS], h_lens[RT_KVX_MAX_SEGS];
    uint32_t nsegs = 0;
    if (wire_kv == m->kv_dtype) {
        *out_spl = (wire_kv == L3T_KV_BF16) ? 2u : 4u;
        uint64_t cur = 0;
        for (int i = 0; i < m->shape.layers; ++i) {
            const RtLlama3Layer *ly = &m->layer[i];
            h_ptrs[nsegs] = ly->keys.dev_ptr + s_kv;   h_offs[nsegs] = cur; h_lens[nsegs] = l_wkv; cur += l_wkv; nsegs++;
            h_ptrs[nsegs] = ly->values.dev_ptr + s_kv; h_offs[nsegs] = cur; h_lens[nsegs] = l_wkv; cur += l_wkv; nsegs++;
            if (wire_kv != L3T_KV_BF16) {
                h_ptrs[nsegs] = ly->kscale.dev_ptr + s_sc; h_offs[nsegs] = cur; h_lens[nsegs] = l_wsc; cur += l_wsc; nsegs++;
                h_ptrs[nsegs] = ly->vscale.dev_ptr + s_sc; h_offs[nsegs] = cur; h_lens[nsegs] = l_wsc; cur += l_wsc; nsegs++;
            }
        }
    } else if (m->kv_dtype == L3T_KV_BF16 && wire_kv == L3T_KV_FP8) {
        *out_spl = 2u;
        uint64_t cur = 0;
        for (int i = 0; i < m->shape.layers; ++i) {
            const RtLlama3Layer *ly = &m->layer[i];
            uint64_t k_off = cur;  cur += l_wkv;
            uint64_t v_off = cur;  cur += l_wkv;
            uint64_t ks_off = cur; cur += l_wsc;
            uint64_t vs_off = cur; cur += l_wsc;
            h_ptrs[nsegs] = ly->keys.dev_ptr + s_kv;   h_offs[nsegs] = k_off; h_lens[nsegs] = ks_off; nsegs++;
            h_ptrs[nsegs] = ly->values.dev_ptr + s_kv; h_offs[nsegs] = v_off; h_lens[nsegs] = vs_off; nsegs++;
        }
    } else {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration dtype mismatch: local=%d wire=%d", m->kv_dtype, wire_kv);
        return false;
    }
    size_t mb = (size_t)nsegs * sizeof(uint64_t);
    if (st->cu.cuMemcpyHtoD_v2(g_kvx.dev_ptrs, h_ptrs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_offs, h_offs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_lens, h_lens, mb) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration metadata table upload failed");
        return false;
    }
    *out_payload = payload;
    return true;
}

/* Scrubs and reclaims n_blocks KV (and scale) pages of seq across all layers on stream. */
static bool rt_mig_reclaim_pages(RtState *st, const RtLlama3Model *m, int seq, int n_blocks,
                                 CUstream stream, char *errcode, char *errbuf, size_t errsz) {
    uint64_t s_kv = 0, s_sc = 0, l_lkv = 0, l_lsc = 0, l_wkv = 0, l_wsc = 0, l_tot = 0, payload = 0;
    if (!rt_mig_geom(st, m, seq, n_blocks, m->kv_dtype, &s_kv, &s_sc, &l_lkv, &l_lsc,
                     &l_wkv, &l_wsc, &l_tot, &payload, errcode, errbuf, errsz))
        return false;
    size_t kv_words = (size_t)(l_lkv / 4u);
    size_t sc_words = (size_t)(l_lsc / 4u);
    for (int i = 0; i < m->shape.layers; ++i) {
        const RtLlama3Layer *ly = &m->layer[i];
        if (st->cu.cuMemsetD32Async(ly->keys.dev_ptr + s_kv, 0u, kv_words, stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(ly->values.dev_ptr + s_kv, 0u, kv_words, stream) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "migration KV page scrub failed at layer %d", i);
            return false;
        }
        if (m->kv_dtype != L3T_KV_BF16 && sc_words > 0) {
            if (st->cu.cuMemsetD32Async(ly->kscale.dev_ptr + s_sc, 0u, sc_words, stream) != CUDA_SUCCESS ||
                st->cu.cuMemsetD32Async(ly->vscale.dev_ptr + s_sc, 0u, sc_words, stream) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "migration scale page scrub failed at layer %d", i);
                return false;
            }
        }
    }
    if (st->cu.cuStreamSynchronize(stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration page scrub sync failed");
        return false;
    }
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->active_pages[seq] = 0u;
        mg->seq_pos[seq] = 0u;
        mg->last_tok[seq] = 0u;
        mg->pages_reclaimed += (uint64_t)n_blocks;
    }
    return true;
}

/* Updates dst_seq's input token (and optionally m->step) according to set_step_mode in {0, 1, 2}. */
static bool rt_mig_apply_slot(RtState *st, RtLlama3Model *m, int dst_seq, int n_tokens, int last_tok,
                              int set_step_mode, char *errcode, char *errbuf, size_t errsz) {
    if (set_step_mode == 0) return true;
    int max_seqs = rt_mig_max_seqs(st, m);
    if (dst_seq < 0 || dst_seq >= max_seqs || last_tok < 0 || last_tok >= m->shape.vocab ||
        n_tokens < 1 || n_tokens > m->capacity) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration apply_slot invalid dst_seq=%d n_tokens=%d last_tok=%d",
                 dst_seq, n_tokens, last_tok);
        return false;
    }
    m->input_tokens[dst_seq] = (int32_t)last_tok;
    if (set_step_mode == 1) {
        size_t tbytes = (size_t)m->batch * sizeof(int32_t);
        if (dst_seq >= m->batch) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "migration set_step_mode=1 requires dst_seq (%d) < active batch (%d)",
                     dst_seq, m->batch);
            return false;
        }
        if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, tbytes) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "migration token upload failed");
            return false;
        }
        m->step = n_tokens;
        m->ready = true;
        m->have_logits = false;
        m->control_due = false;
        return true;
    }
    /* set_step_mode == 2: update only dst_seq's token slot without disturbing other slots or m->step. */
    int32_t v = (int32_t)last_tok;
    CUdeviceptr dst_ptr = m->tokens.dev_ptr + (uint64_t)dst_seq * sizeof(int32_t);
    if (st->cu.cuMemcpyHtoD_v2(dst_ptr, &v, sizeof(v)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration single-slot token upload failed");
        return false;
    }
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 1: LLAMA3_MIG_SEND <xfer_pg> <peer> <src_seq> <n_tokens> <last_tok> <mode> <reclaim>
 * ------------------------------------------------------------------------- */
static bool rt_mig_send(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                        char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration cannot send while an async receive is pending");
        return false;
    }
    int pg_id = -1, peer = -1, src_seq = -1, n_tokens = 0, last_tok = 0, reclaim = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, rt_mig_max_seqs(st, m) - 1, &src_seq) ||
        !rt_xf_int(args[3], 1, m->capacity, &n_tokens) ||
        !rt_xf_int(args[4], 0, m->shape.vocab - 1, &last_tok) ||
        !rt_xf_int(args[6], 0, 1, &reclaim)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_SEND arguments");
        return false;
    }
    bool wire_fp8 = strcmp(args[5], "bulk_fp8") == 0;
    if (!wire_fp8 && strcmp(args[5], "bulk") != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SEND mode must be bulk or bulk_fp8");
        return false;
    }
    int wire_kv = wire_fp8 ? L3T_KV_FP8 : m->kv_dtype;
    if (wire_fp8 && m->kv_dtype == L3T_KV_INT8) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SEND bulk_fp8 requires bf16 or fp8 local KV");
        return false;
    }
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    int n_blocks = (n_tokens + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
    uint32_t spl = 0;
    uint64_t payload_bytes = 0;
    if (!rt_mig_upload_tables(st, m, src_seq, n_blocks, wire_kv, &spl, &payload_bytes, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)payload_bytes, errcode, errbuf, errsz))
        return false;

    if (st->cu.cuEventRecord(g_kvx.layer_ev[0], st->cu.stream) != CUDA_SUCCESS ||
        g_kvx.cuStreamWaitEvent(g_kvx.kv_stream, g_kvx.layer_ev[0], 0) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration send stream fence failed");
        return false;
    }

    uint64_t t0 = rt_llama3_time_us();
    g_kvx.host_hdr = (RtKvXferHdr){
        RT_KVX_HDR_MAGIC, (uint32_t)m->shape.layers, (uint32_t)n_blocks, (uint32_t)n_tokens,
        (uint32_t)last_tok, (uint32_t)wire_kv, (uint32_t)(m->shape.kv / m->world), (uint32_t)m->shape.dh
    };
    if (st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr, &g_kvx.host_hdr, sizeof(g_kvx.host_hdr), g_kvx.kv_stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration send header HtoD failed");
        return false;
    }
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclSend((const void *)(uintptr_t)g_kvx.dev_hdr, sizeof(g_kvx.host_hdr), ncclUint8,
                                  peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration header ncclSend failed");
        return false;
    }
    if (!rt_kvx_launch_layers(st, m, n_blocks, 0, m->shape.layers, spl, wire_kv, false,
                              g_kvx.stage_buf, g_kvx.kv_stream, errcode, errbuf, errsz))
        return false;
    ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
         g_nccl_p2p.ncclSend((const void *)(uintptr_t)g_kvx.stage_buf, (size_t)payload_bytes, ncclUint8,
                             peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
         g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration payload ncclSend failed");
        return false;
    }
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_SEND", errcode, errbuf, errsz))
        return false;
    uint64_t xfer_us = rt_llama3_time_us() - t0;

    uint64_t reclaim_us = 0;
    if (reclaim) {
        uint64_t tr0 = rt_llama3_time_us();
        if (!rt_mig_reclaim_pages(st, m, src_seq, n_blocks, g_kvx.kv_stream, errcode, errbuf, errsz))
            return false;
        reclaim_us = rt_llama3_time_us() - tr0;
    }
    uint64_t total_sent = payload_bytes + sizeof(g_kvx.host_hdr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_sent;
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->mig_out_count++;
        mg->total_mig_bytes += total_sent;
        mg->total_mig_us += xfer_us;
    }
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %d %d %" PRIu64,
             xfer_us, reclaim_us, total_sent, n_blocks, wire_kv, mg ? mg->pages_reclaimed : UINT64_C(0));
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 2: LLAMA3_MIG_RECV <xfer_pg> <peer> <dst_seq> <set_step_mode> <mode>
 * ------------------------------------------------------------------------- */
static bool rt_mig_recv(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                        char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration cannot recv while an async receive is pending");
        return false;
    }
    int pg_id = -1, peer = -1, dst_seq = -1, set_step_mode = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, rt_mig_max_seqs(st, m) - 1, &dst_seq) ||
        !rt_xf_int(args[3], 0, 2, &set_step_mode)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_RECV arguments");
        return false;
    }
    if (strcmp(args[4], "bulk") != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_RECV mode must be bulk");
        return false;
    }
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;

    uint64_t t0 = rt_llama3_time_us();
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.dev_hdr, sizeof(RtKvXferHdr), ncclUint8,
                                  peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration recv header ncclRecv failed");
        return false;
    }
    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV(hdr)", errcode, errbuf, errsz))
        return false;
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration recv header DtoH failed");
        return false;
    }
    if (!rt_kvx_check_hdr(m, &hdr, false, errcode, errbuf, errsz)) return false;

    uint32_t spl = 0;
    uint64_t payload_bytes = 0;
    if (!rt_mig_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, &spl, &payload_bytes,
                              errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)payload_bytes, errcode, errbuf, errsz))
        return false;

    ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
         g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.stage_buf, (size_t)payload_bytes, ncclUint8,
                             peer, pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
         g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration payload ncclRecv failed");
        return false;
    }
    if (!rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, 0, m->shape.layers, spl, (int)hdr.wire_kv,
                              true, g_kvx.stage_buf, g_kvx.kv_stream, errcode, errbuf, errsz) ||
        !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV", errcode, errbuf, errsz))
        return false;

    if (!rt_mig_apply_slot(st, m, dst_seq, (int)hdr.n_tokens, (int)hdr.first_tok, set_step_mode,
                           errcode, errbuf, errsz))
        return false;

    uint64_t elapsed = rt_llama3_time_us() - t0;
    uint64_t total_recv = payload_bytes + sizeof(hdr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_recv;
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->active_pages[dst_seq] = hdr.n_blocks;
        mg->seq_pos[dst_seq] = hdr.n_tokens;
        mg->last_tok[dst_seq] = hdr.first_tok;
        mg->mig_in_count++;
        mg->total_mig_bytes += total_recv;
        mg->total_mig_us += elapsed;
    }
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %u %u %u %u",
             elapsed, total_recv, hdr.n_tokens, hdr.first_tok, hdr.wire_kv, hdr.n_blocks);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 3: LLAMA3_MIG_RECV_COMMIT <dst_seq> <set_step_mode>
 * Commits a pending LLAMA3_KV_RECV_ASYNC into any allocated slot (< max_seqs),
 * enabling zero-impact background migration into a free slot of a busy replica.
 * ------------------------------------------------------------------------- */
static bool rt_mig_recv_commit(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                               char *errcode, char *errbuf, size_t errsz) {
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    if (!g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "no pending async KV receive to commit");
        return false;
    }
    int dst_seq = -1, set_step_mode = 0;
    if (!rt_xf_int(args[0], 0, rt_mig_max_seqs(st, m) - 1, &dst_seq) ||
        !rt_xf_int(args[1], 0, 2, &set_step_mode)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_RECV_COMMIT arguments");
        return false;
    }
    RtDistGroup *pg = rt_dist_get_group(g_kvx.async_pg, errcode, errbuf, errsz);
    g_kvx.async_pending = false;
    if (!pg) return false;
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV_COMMIT", errcode, errbuf, errsz))
        return false;

    RtKvXferHdr hdr;
    memset(&hdr, 0, sizeof(hdr));
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration async commit header DtoH failed");
        return false;
    }
    if (!rt_kvx_check_hdr(m, &hdr, false, errcode, errbuf, errsz)) return false;
    if ((int)hdr.n_blocks != g_kvx.async_nblocks || (int)hdr.wire_kv != g_kvx.async_wire_kv) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration async commit header (%u blocks, kv=%u) differs from posted (%d, %d)",
                 hdr.n_blocks, hdr.wire_kv, g_kvx.async_nblocks, g_kvx.async_wire_kv);
        return false;
    }
    uint64_t u0 = rt_llama3_time_us();
    uint32_t spl = 0;
    uint64_t payload_bytes = 0;
    if (!rt_mig_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, &spl, &payload_bytes,
                              errcode, errbuf, errsz) ||
        !rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, 0, m->shape.layers, spl, (int)hdr.wire_kv,
                              true, g_kvx.stage_buf, st->cu.stream, errcode, errbuf, errsz))
        return false;
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration async commit unpack sync failed");
        return false;
    }
    uint64_t unpack_us = rt_llama3_time_us() - u0;
    if (!rt_mig_apply_slot(st, m, dst_seq, (int)hdr.n_tokens, (int)hdr.first_tok, set_step_mode,
                           errcode, errbuf, errsz))
        return false;

    uint64_t total_us = rt_llama3_time_us() - g_kvx.async_start_us;
    g_kvx.xfer_count++;
    g_kvx.total_bytes += g_kvx.async_bytes;
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->active_pages[dst_seq] = hdr.n_blocks;
        mg->seq_pos[dst_seq] = hdr.n_tokens;
        mg->last_tok[dst_seq] = hdr.first_tok;
        mg->mig_in_count++;
        mg->total_mig_bytes += g_kvx.async_bytes;
        mg->total_mig_us += unpack_us;
    }
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %u %u %u",
             total_us, unpack_us, g_kvx.async_bytes, hdr.n_tokens, hdr.first_tok, hdr.wire_kv);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 4: LLAMA3_MIG_SET_BATCH <new_batch> (Collective on TP=4 group)
 * Re-captures the whole-step CUDA Graph for 1 <= new_batch <= max_batch
 * without reloading weights or touching existing KV pages.
 * ------------------------------------------------------------------------- */
static bool rt_mig_set_batch(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                             char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || pg->rank != m->rank || m->world < 1 || pg->world_size != m->world) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "Llama-3 process group mismatch in LLAMA3_MIG_SET_BATCH");
        return false;
    }
    RtMigState *mg = rt_mig_state(st, false);
    int max_b = (mg && mg->max_batch > 0) ? mg->max_batch : m->batch;
    int new_batch = 0;
    char lc[64] = {0}, lb[256] = {0};
    if (m->spec || m->mode != L3_MODE_STEP || g_kvx.async_pending) {
        strcpy(lc, "ERR_INVALID_ARG");
        snprintf(lb, sizeof(lb), "LLAMA3_MIG_SET_BATCH requires non-spec whole-step graph mode and idle kv_stream");
    } else if (!rt_xf_int(args[0], 1, max_b, &new_batch)) {
        strcpy(lc, "ERR_INVALID_ARG");
        snprintf(lb, sizeof(lb), "LLAMA3_MIG_SET_BATCH new_batch must be in 1..%d", max_b);
    }
    DistPreflight pf = { m->pg_id, lc[0] ? -1 : RT_MIG_OP_SET_BATCH, (int64_t)m->next_run,
                         (int64_t)(m->input_signature & INT64_MAX), new_batch, max_b };
    bool pre = (lc[0] && !rt_llama3_reject_together()) ||
               dist_nccl_preflight(st, pg, &pf, true, NULL, errcode, errbuf, errsz);
    if (lc[0]) {
        strcpy(errcode, lc);
        snprintf(errbuf, errsz, "%s", lb);
        return false;
    }
    if (!pre) return false;
    m->next_run++;

    uint64_t t0 = rt_llama3_time_us();
    /* Lock split-KV partition blocks from max_batch when batch-invariant so B_orig and B_new are bit-identical. */
    if (m->batch_inv && m->pa_pb == 0) {
        int hq = m->shape.heads / m->world, hkv = m->shape.kv / m->world;
        int sms = rt_pa_query_sms(st);
        if (m->kv_dtype == L3T_KV_BF16) {
            RtPagedAttnPlan pl;
            if (rt_pa_make_plan(1, max_b, hq, hkv, m->shape.dh, m->blocks, sms, 0, &pl))
                m->pa_pb = pl.PB;
        } else {
            RtKvqPlan kp;
            if (rt_kvq_make_plan(1, max_b, hq, hkv, m->shape.dh, m->blocks, sms, 0, &kp))
                m->pa_pb = kp.PB;
        }
    }
    if (new_batch == m->batch) {
        snprintf(reply, rsz, "0 %d %d", m->batch, m->pa_pb);
        return true;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SET_BATCH stream sync failed");
        return false;
    }
    if (m->step_graph) {
        int gid = rt_cgraph_lookup(st, m->step_graph);
        if (gid) (void)rt_cgraph_discard(st, gid);
        m->step_graph = 0;
        m->graph_count = 0;
    }
    if (m->control) {
        (void)st->cu.cuGraphExecDestroy(m->control);
        m->control = NULL;
    }
    m->control_due = false;
    m->control_ms = 0.0;

    int64_t q_len = (int64_t)new_batch * (int64_t)(m->shape.dim / m->world);
    int64_t kv_len = (int64_t)new_batch * (int64_t)(m->shape.kv * m->shape.dh / m->world);
    m->batch = new_batch;
    m->q.numel = q_len;
    m->attention.numel = q_len;
    m->k.numel = kv_len;
    m->v.numel = kv_len;

    RtLlama3Call c = { st, errcode, errbuf, errsz };
    if (!rt_llama3_capture_step(c, m)) {
        m->ready = false;
        return false;
    }
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)new_batch * sizeof(int32_t)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SET_BATCH token upload failed");
        return false;
    }
    m->have_logits = false;
    if (mg) mg->batch_switches++;
    uint64_t sw_us = rt_llama3_time_us() - t0;
    snprintf(reply, rsz, "%" PRIu64 " %d %d", sw_us, m->batch, m->pa_pb);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 5: LLAMA3_MIG_SET_STEP <step>
 * ------------------------------------------------------------------------- */
static bool rt_mig_set_step(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                            char *errcode, char *errbuf, size_t errsz) {
    int step = 0;
    if (m->spec || !rt_xf_int(args[0], 0, m->capacity - 1, &step)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_SET_STEP argument");
        return false;
    }
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)m->batch * sizeof(int32_t)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SET_STEP token upload failed");
        return false;
    }
    m->step = step;
    m->ready = true;
    m->have_logits = false;
    m->control_due = false;
    snprintf(reply, rsz, "%d %d", m->step, m->batch);
    return true;
}

/* -------------------------------------------------------------------------
 * RPC 6: LLAMA3_MIG_RECLAIM <seq> <n_tokens>
 * ------------------------------------------------------------------------- */
static bool rt_mig_reclaim(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                           char *errcode, char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration cannot reclaim while an async receive is pending");
        return false;
    }
    int seq = -1, n_tokens = 0;
    if (!rt_xf_int(args[0], 0, rt_mig_max_seqs(st, m) - 1, &seq) ||
        !rt_xf_int(args[1], 1, m->capacity, &n_tokens)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_RECLAIM arguments");
        return false;
    }
    if (!rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;
    if (st->cu.cuEventRecord(g_kvx.layer_ev[0], st->cu.stream) != CUDA_SUCCESS ||
        g_kvx.cuStreamWaitEvent(g_kvx.kv_stream, g_kvx.layer_ev[0], 0) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration reclaim stream fence failed");
        return false;
    }
    int n_blocks = (n_tokens + RT_PA_BLOCK - 1) / RT_PA_BLOCK;
    uint64_t t0 = rt_llama3_time_us();
    if (!rt_mig_reclaim_pages(st, m, seq, n_blocks, g_kvx.kv_stream, errcode, errbuf, errsz))
        return false;
    uint64_t elapsed = rt_llama3_time_us() - t0;
    RtMigState *mg = rt_mig_state(st, false);
    snprintf(reply, rsz, "%" PRIu64 " %d %" PRIu64 " %" PRIu64,
             elapsed, n_blocks, mg ? mg->pages_reclaimed : UINT64_C(0), rt_mig_active_pages_sum(st));
    return true;
}

/* -------------------------------------------------------------------------
 * Dispatcher (hooked right before rt_kvx_try_dispatch in alien_ml_rt.c)
 * ------------------------------------------------------------------------- */
static int rt_mig_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                               char *reply, size_t rsz, char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "LLAMA3_CLOSE") == 0 && ntoks == 3 && !st->cu.is_capturing) {
        rt_mig_cleanup(st);
        return 0; /* fall through */
    }
    if (strncmp(verb, "LLAMA3_MIG_", 11) != 0) return 0;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_* verbs are not allowed during CUDA Graph capture");
        return -1;
    }
    char **args = toks + 3;
    int argc = ntoks - 3;
    RtLlama3Model *m = st->llama3_model;
    if (strcmp(verb, "LLAMA3_MIG_INFO") == 0 && argc == 0) {
        RtMigState *mg = rt_mig_sync_model(st, m);
        snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %d %d",
                 mg ? mg->mig_out_count : UINT64_C(0), mg ? mg->mig_in_count : UINT64_C(0),
                 mg ? mg->pages_reclaimed : UINT64_C(0), rt_mig_active_pages_sum(st),
                 mg ? mg->total_mig_bytes : UINT64_C(0), mg ? mg->total_mig_us : UINT64_C(0),
                 mg ? mg->batch_switches : UINT64_C(0),
                 m ? m->batch : 0, (m && mg) ? mg->max_batch : (m ? m->batch : 0));
        return 1;
    }
    if (!m) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_* requires an active Llama-3 model");
        return -1;
    }
    if (!rt_mig_sync_model(st, m)) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "LLAMA3_MIG state allocation failed");
        return -1;
    }
    if (strcmp(verb, "LLAMA3_MIG_SEND") == 0 && argc == 7)
        return rt_mig_send(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_RECV") == 0 && argc == 5)
        return rt_mig_recv(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_RECV_COMMIT") == 0 && argc == 2)
        return rt_mig_recv_commit(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_SET_BATCH") == 0 && argc == 1)
        return rt_mig_set_batch(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_SET_STEP") == 0 && argc == 1)
        return rt_mig_set_step(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_RECLAIM") == 0 && argc == 2)
        return rt_mig_reclaim(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;

    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "invalid LLAMA3_MIG_* verb or argument count");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H */
