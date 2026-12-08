/*
 * ext/touch/core/am_ambp_stream.c -- Wave 12C:
 *   1. Fail-Closed Multi-Chunk AMBP Streaming Envelope (AMBS v2, CONTINUES)
 *   2. Compact Read-Only AOT Source-Location Line Map (O(log N) lookup)
 *
 * Strictly freestanding C11: 0 malloc, 0 libc, 0 static mutable globals.
 */
#include "am_ambp_stream.h"

static void wr_u16_le(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8U) & 0xFFU);
}

static void wr_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8U) & 0xFFU);
    p[2] = (uint8_t)((v >> 16U) & 0xFFU);
    p[3] = (uint8_t)((v >> 24U) & 0xFFU);
}

static uint16_t rd_u16_le(const uint8_t *p) {
    return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8U));
}

static uint32_t rd_u32_le(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8U) |
           ((uint32_t)p[2] << 16U) | ((uint32_t)p[3] << 24U);
}

uint16_t am_ambs_chunk_count(uint32_t total_payload_bytes, uint32_t max_chunk_payload) {
    if (max_chunk_payload == 0U) return 0U;
    if (total_payload_bytes == 0U) return 1U;
    uint64_t q = ((uint64_t)total_payload_bytes + (uint64_t)max_chunk_payload - 1ULL) /
                 (uint64_t)max_chunk_payload;
    if (q == 0ULL || q > (uint64_t)AM_AMBS_MAX_CHUNKS) return 0U;
    return (uint16_t)q;
}

int am_ambs_encode_chunk(uint32_t view_epoch, uint32_t frame_seq,
                         uint16_t chunk_idx, uint16_t total_chunks,
                         bool full_reset, uint32_t op_count,
                         const uint8_t *payload, uint32_t payload_len,
                         uint8_t *out, uint32_t out_cap, uint32_t *out_len) {
    if (out == NULL || out_len == NULL) return AM_ERR_INVALID;
    if (total_chunks == 0U || total_chunks > AM_AMBS_MAX_CHUNKS) return AM_ERR_INVALID;
    if (chunk_idx >= total_chunks) return AM_ERR_INVALID;
    if (full_reset && chunk_idx != 0U) return AM_ERR_INVALID;
    if (payload_len > 0U && payload == NULL) return AM_ERR_INVALID;
    if (op_count > AM_MAX_PATCH_OPS) return AM_ERR_INVALID;
    if (payload_len > out_cap || AM_AMBS_HDR_SIZE > out_cap - payload_len) return AM_ERR_OOM;

    uint16_t flags = 0U;
    if (full_reset) flags |= AMBS_FLAG_FULL_RESET;
    if ((uint32_t)chunk_idx + 1U < (uint32_t)total_chunks) flags |= AMBS_FLAG_CONTINUES;

    wr_u32_le(out + 0, AM_MAGIC_AMBS);
    wr_u16_le(out + 4, (uint16_t)AM_AMBS_VERSION);
    wr_u16_le(out + 6, flags);
    wr_u32_le(out + 8, view_epoch);
    wr_u32_le(out + 12, frame_seq);
    wr_u16_le(out + 16, chunk_idx);
    wr_u16_le(out + 18, total_chunks);
    wr_u32_le(out + 20, op_count);
    wr_u32_le(out + 24, payload_len);
    for (uint32_t i = 0U; i < payload_len; ++i) {
        out[AM_AMBS_HDR_SIZE + i] = payload[i];
    }
    *out_len = AM_AMBS_HDR_SIZE + payload_len;
    return AM_OK;
}

int am_ambs_parse_header(const uint8_t *buf, uint32_t len, AmAmbsHeader *out_hdr) {
    if (buf == NULL || out_hdr == NULL || len < AM_AMBS_HDR_SIZE) return AM_ERR_INVALID;
    if (rd_u32_le(buf + 0) != AM_MAGIC_AMBS) return AM_ERR_INVALID;
    if (rd_u16_le(buf + 4) != (uint16_t)AM_AMBS_VERSION) return AM_ERR_INVALID;
    uint16_t flags = rd_u16_le(buf + 6);
    if ((flags & (uint16_t)~AMBS_FLAG_MASK) != 0U) return AM_ERR_INVALID;
    uint16_t chunk_idx = rd_u16_le(buf + 16);
    uint16_t total_chunks = rd_u16_le(buf + 18);
    if (total_chunks == 0U || total_chunks > AM_AMBS_MAX_CHUNKS) return AM_ERR_INVALID;
    if (chunk_idx >= total_chunks) return AM_ERR_INVALID;
    bool has_cont = (flags & AMBS_FLAG_CONTINUES) != 0U;
    bool expect_cont = ((uint32_t)chunk_idx + 1U < (uint32_t)total_chunks);
    if (has_cont != expect_cont) return AM_ERR_INVALID;
    if ((flags & AMBS_FLAG_FULL_RESET) != 0U && chunk_idx != 0U) return AM_ERR_INVALID;
    uint32_t op_count = rd_u32_le(buf + 20);
    uint32_t payload_bytes = rd_u32_le(buf + 24);
    if (op_count > AM_MAX_PATCH_OPS) return AM_ERR_INVALID;
    if (payload_bytes != len - AM_AMBS_HDR_SIZE) return AM_ERR_INVALID;

    out_hdr->flags = flags;
    out_hdr->view_epoch = rd_u32_le(buf + 8);
    out_hdr->frame_seq = rd_u32_le(buf + 12);
    out_hdr->chunk_idx = chunk_idx;
    out_hdr->total_chunks = total_chunks;
    out_hdr->op_count = op_count;
    out_hdr->payload_bytes = payload_bytes;
    return AM_OK;
}

int am_ambs_reader_init(AmAmbpStreamReader *r, uint8_t *dst, uint32_t dst_cap) {
    if (r == NULL || (dst_cap > 0U && dst == NULL)) return AM_ERR_INVALID;
    r->dst = dst;
    r->dst_cap = dst_cap;
    r->dst_used = 0U;
    r->view_epoch = 0U;
    r->frame_seq = 0U;
    r->total_ops = 0U;
    r->expected_idx = 0U;
    r->total_chunks = 0U;
    r->started = 0U;
    r->complete = 0U;
    r->aborted = 0U;
    r->full_reset = 0U;
    return AM_OK;
}

static int ambs_abort(AmAmbpStreamReader *r, int err) {
    r->aborted = 1U;
    r->complete = 0U;
    r->dst_used = 0U;
    r->total_ops = 0U;
    return err;
}

int am_ambs_reader_feed(AmAmbpStreamReader *r, const uint8_t *chunk, uint32_t chunk_len) {
    if (r == NULL) return AM_ERR_INVALID;
    if (r->aborted || r->complete) return ambs_abort(r, AM_ERR_INVALID);
    AmAmbsHeader h;
    int rc = am_ambs_parse_header(chunk, chunk_len, &h);
    if (rc != AM_OK) return ambs_abort(r, rc);

    if (!r->started) {
        if (h.chunk_idx != 0U) return ambs_abort(r, AM_ERR_INVALID);
    } else {
        if (h.chunk_idx != r->expected_idx ||
            h.total_chunks != r->total_chunks ||
            h.view_epoch != r->view_epoch ||
            h.frame_seq != r->frame_seq) {
            return ambs_abort(r, AM_ERR_INVALID);
        }
    }
    if (h.op_count > AM_MAX_PATCH_OPS - r->total_ops) {
        return ambs_abort(r, AM_ERR_INVALID);
    }
    if (h.payload_bytes > r->dst_cap - r->dst_used) {
        return ambs_abort(r, AM_ERR_OOM);
    }
    /* Chunk 0 binds the frame only once every check has passed, so a rejected first
     * chunk aborts atomically with the reader's frame fields untouched (as in
     * lib/touch/ambp_stream.aln). */
    if (!r->started) {
        r->started = 1U;
        r->view_epoch = h.view_epoch;
        r->frame_seq = h.frame_seq;
        r->total_chunks = h.total_chunks;
        r->full_reset = (h.flags & AMBS_FLAG_FULL_RESET) != 0U ? 1U : 0U;
    }
    const uint8_t *src = chunk + AM_AMBS_HDR_SIZE;
    for (uint32_t i = 0U; i < h.payload_bytes; ++i) {
        r->dst[r->dst_used + i] = src[i];
    }
    r->dst_used += h.payload_bytes;
    r->total_ops += h.op_count;
    r->expected_idx = (uint16_t)(r->expected_idx + 1U);
    if (r->expected_idx == r->total_chunks) {
        r->complete = 1U;
    }
    return AM_OK;
}

bool am_ambs_reader_is_complete(const AmAmbpStreamReader *r) {
    return r != NULL && r->complete != 0U && r->aborted == 0U;
}

bool am_ambs_reader_is_aborted(const AmAmbpStreamReader *r) {
    return r == NULL || r->aborted != 0U;
}

/* ========================================================================= */
/* 1b. Host Monotonic Admission Gate (Shared by iOS, Android, Web/Wasm32)    */
/* ========================================================================= */

static bool ambs_tuple_gt(uint32_t e1, uint32_t s1, uint32_t e2, uint32_t s2) {
    return e1 > e2 || (e1 == e2 && s1 > s2);
}

static bool ambs_tuple_le(uint32_t e1, uint32_t s1, uint32_t e2, uint32_t s2) {
    return !ambs_tuple_gt(e1, s1, e2, s2);
}

static void ambs_gate_watermark(const AmAmbsHostGate *g,
                                bool *has_wm, uint32_t *wm_epoch, uint32_t *wm_seq) {
    *has_wm = false;
    *wm_epoch = 0U;
    *wm_seq = 0U;
    if (g->has_applied) {
        *has_wm = true;
        *wm_epoch = g->applied_epoch;
        *wm_seq = g->applied_seq;
    }
    if (g->has_inflight) {
        if (!*has_wm || ambs_tuple_gt(g->inflight_epoch, g->inflight_seq, *wm_epoch, *wm_seq)) {
            *has_wm = true;
            *wm_epoch = g->inflight_epoch;
            *wm_seq = g->inflight_seq;
        }
    }
}

int am_ambs_gate_init(AmAmbsHostGate *g, uint8_t *dst, uint32_t dst_cap) {
    if (g == NULL || (dst_cap > 0U && dst == NULL)) return AM_ERR_INVALID;
    am_memset(g, 0, sizeof(*g));
    g->dst = dst;
    g->dst_cap = dst_cap;
    return am_ambs_reader_init(&g->reader, dst, dst_cap);
}

int am_ambs_gate_admit_direct(const AmAmbsHostGate *g, const uint8_t *bp, size_t bp_len,
                              uint32_t *out_epoch, uint32_t *out_seq) {
    if (g == NULL || bp == NULL) return AM_ERR_INVALID;
    uint16_t flags = 0U;
    uint32_t epoch = 0U, seq = 0U, ops = 0U;
    int rc = am_ambp_parse_header(bp, bp_len, &flags, &epoch, &seq, &ops);
    if (rc != AM_OK) return rc;
    bool has_wm = false;
    uint32_t wm_e = 0U, wm_s = 0U;
    ambs_gate_watermark(g, &has_wm, &wm_e, &wm_s);
    if (has_wm && !ambs_tuple_gt(epoch, seq, wm_e, wm_s)) {
        return AM_ERR_RELOAD_SEQ;
    }
    if (out_epoch != NULL) *out_epoch = epoch;
    if (out_seq != NULL) *out_seq = seq;
    return AM_OK;
}

int am_ambs_gate_commit_direct(AmAmbsHostGate *g, uint32_t epoch, uint32_t seq) {
    if (g == NULL) return AM_ERR_INVALID;
    g->has_applied = 1U;
    g->applied_epoch = epoch;
    g->applied_seq = seq;
    if (g->has_inflight && ambs_tuple_le(g->inflight_epoch, g->inflight_seq, epoch, seq)) {
        g->has_inflight = 0U;
        g->chunk0_full_reset = 0U;
        g->reader.aborted = 1U;
        g->reader.complete = 0U;
        g->reader.dst_used = 0U;
    }
    return AM_OK;
}

void am_ambs_gate_abort_inflight(AmAmbsHostGate *g) {
    if (g == NULL) return;
    g->has_inflight = 0U;
    g->chunk0_full_reset = 0U;
    g->reader.aborted = 1U;
    g->reader.complete = 0U;
    g->reader.dst_used = 0U;
}

int am_ambs_gate_feed_chunk(AmAmbsHostGate *g, const uint8_t *chunk, uint32_t chunk_len,
                            const uint8_t **out_bp, uint32_t *out_bp_len,
                            uint32_t *out_epoch, uint32_t *out_seq) {
    if (g == NULL || chunk == NULL) return AM_ERR_INVALID;
    if (out_bp != NULL) *out_bp = NULL;
    if (out_bp_len != NULL) *out_bp_len = 0U;
    AmAmbsHeader h;
    int rc = am_ambs_parse_header(chunk, chunk_len, &h);
    if (rc != AM_OK) {
        if (g->has_inflight) am_ambs_gate_abort_inflight(g);
        return rc;
    }
    if (h.chunk_idx == 0U) {
        /* Universal admission against wm = max(applied, inflight) WITHOUT disturbing
         * any active in-flight stream on rejection! */
        bool has_wm = false;
        uint32_t wm_e = 0U, wm_s = 0U;
        ambs_gate_watermark(g, &has_wm, &wm_e, &wm_s);
        if (has_wm && !ambs_tuple_gt(h.view_epoch, h.frame_seq, wm_e, wm_s)) {
            return AM_ERR_RELOAD_SEQ;
        }
        rc = am_ambs_reader_init(&g->reader, g->dst, g->dst_cap);
        if (rc != AM_OK) return rc;
        rc = am_ambs_reader_feed(&g->reader, chunk, chunk_len);
        if (rc != AM_OK) {
            am_ambs_gate_abort_inflight(g);
            return rc;
        }
        g->has_inflight = 1U;
        g->inflight_epoch = h.view_epoch;
        g->inflight_seq = h.frame_seq;
        g->chunk0_full_reset = (h.flags & AMBS_FLAG_FULL_RESET) != 0U ? 1U : 0U;
    } else {
        if (!g->has_inflight) return AM_ERR_RELOAD_SEQ;
        rc = am_ambs_reader_feed(&g->reader, chunk, chunk_len);
        if (rc != AM_OK) {
            am_ambs_gate_abort_inflight(g);
            return rc;
        }
    }
    if (!am_ambs_reader_is_complete(&g->reader)) {
        return AM_STATUS_PATCH_PENDING;
    }
    /* Final chunk complete: verify embedded AMBP header matches envelope AND freshness > applied! */
    uint16_t bp_flags = 0U;
    uint32_t bp_epoch = 0U, bp_seq = 0U, bp_ops = 0U;
    rc = am_ambp_parse_header(g->dst, g->reader.dst_used, &bp_flags, &bp_epoch, &bp_seq, &bp_ops);
    if (rc != AM_OK) {
        am_ambs_gate_abort_inflight(g);
        return AM_ERR_INVALID;
    }
    uint8_t bp_reset = (bp_flags & AMBP_FLAG_FULL_RESET) != 0U ? 1U : 0U;
    if (bp_epoch != g->reader.view_epoch ||
        bp_seq != g->reader.frame_seq ||
        bp_reset != g->chunk0_full_reset) {
        am_ambs_gate_abort_inflight(g);
        return AM_ERR_INVALID;
    }
    if (g->has_applied && !ambs_tuple_gt(bp_epoch, bp_seq, g->applied_epoch, g->applied_seq)) {
        am_ambs_gate_abort_inflight(g);
        return AM_ERR_RELOAD_SEQ;
    }
    if (out_bp != NULL) *out_bp = g->dst;
    if (out_bp_len != NULL) *out_bp_len = g->reader.dst_used;
    if (out_epoch != NULL) *out_epoch = bp_epoch;
    if (out_seq != NULL) *out_seq = bp_seq;
    return AM_OK;
}

int am_ambs_gate_commit_ambs(AmAmbsHostGate *g, uint32_t epoch, uint32_t seq) {
    if (g == NULL) return AM_ERR_INVALID;
    g->has_applied = 1U;
    g->applied_epoch = epoch;
    g->applied_seq = seq;
    g->has_inflight = 0U;
    g->chunk0_full_reset = 0U;
    return AM_OK;
}

/* ========================================================================= */
/* 2. Compact Read-Only AOT Source-Location Line Map                         */
/* ========================================================================= */

const AmAotLineEntry *am_aot_lookup_line(const AmAotLineMap *map,
                                         uint32_t fn_id, uint32_t pc_offset) {
    if (map == NULL || map->entries == NULL || map->entry_count == 0U) return NULL;
    uint32_t lo = 0U;
    uint32_t hi = map->entry_count;
    /* Upper bound for (fn_id, pc_offset) */
    while (lo < hi) {
        uint32_t mid = lo + ((hi - lo) >> 1U);
        const AmAotLineEntry *e = &map->entries[mid];
        if (e->fn_id < fn_id || (e->fn_id == fn_id && e->pc_offset <= pc_offset)) {
            lo = mid + 1U;
        } else {
            hi = mid;
        }
    }
    if (lo == 0U) return NULL;
    const AmAotLineEntry *cand = &map->entries[lo - 1U];
    if (cand->fn_id != fn_id) return NULL;
    return cand;
}
