/*
 * ext/touch/core/am_ambp_stream.c -- Wave 12C (C11 host bridge):
 *   Fail-Closed Multi-Chunk AMBP Streaming Envelope (AMBS v2, CONTINUES)
 *   and Host Monotonic Admission Gate.
 *   (Chunk count/encode and AOT source-location line map live in Pure Alien
 *    lib/touch/ambp_stream.aln.)
 *
 * Strictly freestanding C11: 0 malloc, 0 libc, 0 static mutable globals.
 */
#include "am_ambp_stream.h"

int am_ambs_parse_header(const uint8_t *buf, uint32_t len, AmAmbsHeader *out_hdr) {
    if (buf == NULL || out_hdr == NULL || len < AM_AMBS_HDR_SIZE ||
        am_rd_u32(buf) != AM_MAGIC_AMBS || am_rd_u16(buf + 4) != (uint16_t)AM_AMBS_VERSION) {
        return AM_ERR_INVALID;
    }
    uint16_t flags = am_rd_u16(buf + 6);
    uint16_t chunk_idx = am_rd_u16(buf + 16), total_chunks = am_rd_u16(buf + 18);
    uint32_t op_count = am_rd_u32(buf + 20), payload_bytes = am_rd_u32(buf + 24);
    if ((flags & (uint16_t)~AMBS_FLAG_MASK) != 0U ||
        total_chunks == 0U || total_chunks > AM_AMBS_MAX_CHUNKS || chunk_idx >= total_chunks ||
        (((flags & AMBS_FLAG_CONTINUES) != 0U) != ((uint32_t)chunk_idx + 1U < (uint32_t)total_chunks)) ||
        ((flags & AMBS_FLAG_FULL_RESET) != 0U && chunk_idx != 0U) ||
        op_count > AM_MAX_PATCH_OPS || payload_bytes != len - AM_AMBS_HDR_SIZE) {
        return AM_ERR_INVALID;
    }
    out_hdr->flags = flags;
    out_hdr->view_epoch = am_rd_u32(buf + 8);
    out_hdr->frame_seq = am_rd_u32(buf + 12);
    out_hdr->chunk_idx = chunk_idx;
    out_hdr->total_chunks = total_chunks;
    out_hdr->op_count = op_count;
    out_hdr->payload_bytes = payload_bytes;
    return AM_OK;
}

int am_ambs_reader_init(AmAmbpStreamReader *r, uint8_t *dst, uint32_t dst_cap) {
    if (r == NULL || (dst_cap > 0U && dst == NULL)) return AM_ERR_INVALID;
    am_memset(r, 0, sizeof(*r));
    r->dst = dst;
    r->dst_cap = dst_cap;
    return AM_OK;
}

static int ambs_abort(AmAmbpStreamReader *r, int err) {
    r->aborted = 1U; r->complete = 0U; r->dst_used = 0U; r->total_ops = 0U;
    return err;
}

int am_ambs_reader_feed(AmAmbpStreamReader *r, const uint8_t *chunk, uint32_t chunk_len) {
    if (r == NULL) return AM_ERR_INVALID;
    if (r->aborted || r->complete) return ambs_abort(r, AM_ERR_INVALID);
    AmAmbsHeader h;
    int rc = am_ambs_parse_header(chunk, chunk_len, &h);
    if (rc != AM_OK) return ambs_abort(r, rc);
    if (!r->started ? (h.chunk_idx != 0U)
                    : (h.chunk_idx != r->expected_idx || h.total_chunks != r->total_chunks ||
                       h.view_epoch != r->view_epoch || h.frame_seq != r->frame_seq)) {
        return ambs_abort(r, AM_ERR_INVALID);
    }
    if (h.op_count > AM_MAX_PATCH_OPS - r->total_ops) return ambs_abort(r, AM_ERR_INVALID);
    if (h.payload_bytes > r->dst_cap - r->dst_used) return ambs_abort(r, AM_ERR_OOM);
    if (!r->started) {
        r->started = 1U;
        r->view_epoch = h.view_epoch; r->frame_seq = h.frame_seq; r->total_chunks = h.total_chunks;
        r->full_reset = (h.flags & AMBS_FLAG_FULL_RESET) != 0U ? 1U : 0U;
    }
    if (h.payload_bytes != 0U) am_memmove(r->dst + r->dst_used, chunk + AM_AMBS_HDR_SIZE, h.payload_bytes);
    r->dst_used += h.payload_bytes;
    r->total_ops += h.op_count;
    if (++r->expected_idx == r->total_chunks) r->complete = 1U;
    return AM_OK;
}

bool am_ambs_reader_is_complete(const AmAmbpStreamReader *r) {
    return r != NULL && r->complete != 0U && r->aborted == 0U;
}

/* ========================================================================= */
/* 1b. Host Monotonic Admission Gate (Shared by iOS, Android, Web/Wasm32)    */
/* ========================================================================= */

static bool ambs_tuple_gt(uint32_t e1, uint32_t s1, uint32_t e2, uint32_t s2) {
    return (((uint64_t)e1 << 32) | (uint64_t)s1) > (((uint64_t)e2 << 32) | (uint64_t)s2);
}

static bool ambs_gate_gt_applied(const AmAmbsHostGate *g, uint32_t epoch, uint32_t seq) {
    return !g->has_applied || ambs_tuple_gt(epoch, seq, g->applied_epoch, g->applied_seq);
}

/* AMBS gate: reject stale or replayed (epoch, seq) frames atomically. */
static bool ambs_gate_exceeds_wm(const AmAmbsHostGate *g, uint32_t epoch, uint32_t seq) {
    return ambs_gate_gt_applied(g, epoch, seq) &&
           (!g->has_inflight || ambs_tuple_gt(epoch, seq, g->inflight_epoch, g->inflight_seq));
}

int am_ambs_gate_init(AmAmbsHostGate *g, uint8_t *dst, uint32_t dst_cap) {
    if (g == NULL || (dst_cap > 0U && dst == NULL)) return AM_ERR_INVALID;
    am_memset(g, 0, sizeof(*g));
    g->dst = dst; g->dst_cap = dst_cap;
    return am_ambs_reader_init(&g->reader, dst, dst_cap);
}

int am_ambs_gate_admit_direct(const AmAmbsHostGate *g, const uint8_t *bp, size_t bp_len,
                              uint32_t *out_epoch, uint32_t *out_seq) {
    if (g == NULL || bp == NULL) return AM_ERR_INVALID;
    uint16_t flags = 0U; uint32_t epoch = 0U, seq = 0U, ops = 0U;
    int rc = am_ambp_parse_header(bp, bp_len, &flags, &epoch, &seq, &ops);
    if (rc != AM_OK) return rc;
    if (!ambs_gate_exceeds_wm(g, epoch, seq)) return AM_ERR_RELOAD_SEQ;
    if (out_epoch != NULL) *out_epoch = epoch;
    if (out_seq != NULL) *out_seq = seq;
    return AM_OK;
}

int am_ambs_gate_commit_direct(AmAmbsHostGate *g, uint32_t epoch, uint32_t seq) {
    if (g == NULL) return AM_ERR_INVALID;
    if (!ambs_gate_gt_applied(g, epoch, seq)) return AM_ERR_RELOAD_SEQ;
    g->has_applied = 1U; g->applied_epoch = epoch; g->applied_seq = seq;
    if (g->has_inflight && !ambs_tuple_gt(g->inflight_epoch, g->inflight_seq, epoch, seq))
        am_ambs_gate_abort_inflight(g);
    return AM_OK;
}

void am_ambs_gate_abort_inflight(AmAmbsHostGate *g) {
    if (g == NULL) return;
    g->has_inflight = 0U; g->chunk0_full_reset = 0U;
    g->reader.aborted = 1U; g->reader.complete = 0U; g->reader.dst_used = 0U;
}

int am_ambs_gate_feed_chunk(AmAmbsHostGate *g, const uint8_t *chunk, uint32_t chunk_len,
                            const uint8_t **out_bp, uint32_t *out_bp_len,
                            uint32_t *out_epoch, uint32_t *out_seq) {
    if (g == NULL || chunk == NULL) return AM_ERR_INVALID;
    if (out_bp != NULL) *out_bp = NULL;
    if (out_bp_len != NULL) *out_bp_len = 0U;
    AmAmbsHeader h;
    int rc = am_ambs_parse_header(chunk, chunk_len, &h);
    if (rc != AM_OK) { if (g->has_inflight) am_ambs_gate_abort_inflight(g); return rc; }
    if (h.chunk_idx == 0U) {
        if (!ambs_gate_exceeds_wm(g, h.view_epoch, h.frame_seq)) return AM_ERR_RELOAD_SEQ;
        if ((rc = am_ambs_reader_init(&g->reader, g->dst, g->dst_cap)) != AM_OK) return rc;
        if ((rc = am_ambs_reader_feed(&g->reader, chunk, chunk_len)) != AM_OK) {
            am_ambs_gate_abort_inflight(g); return rc;
        }
        g->has_inflight = 1U; g->inflight_epoch = h.view_epoch; g->inflight_seq = h.frame_seq;
        g->chunk0_full_reset = (h.flags & AMBS_FLAG_FULL_RESET) != 0U ? 1U : 0U;
    } else {
        if (!g->has_inflight || ambs_tuple_gt(g->inflight_epoch, g->inflight_seq, h.view_epoch, h.frame_seq))
            return AM_ERR_RELOAD_SEQ;
        if ((rc = am_ambs_reader_feed(&g->reader, chunk, chunk_len)) != AM_OK) {
            am_ambs_gate_abort_inflight(g); return rc;
        }
    }
    if (!am_ambs_reader_is_complete(&g->reader)) return AM_STATUS_PATCH_PENDING;
    uint16_t bp_flags = 0U; uint32_t bp_epoch = 0U, bp_seq = 0U, bp_ops = 0U;
    if (am_ambp_parse_header(g->dst, g->reader.dst_used, &bp_flags, &bp_epoch, &bp_seq, &bp_ops) != AM_OK ||
        bp_epoch != g->reader.view_epoch || bp_seq != g->reader.frame_seq ||
        (((bp_flags & AMBP_FLAG_FULL_RESET) != 0U ? 1U : 0U) != g->chunk0_full_reset)) {
        am_ambs_gate_abort_inflight(g);
        return AM_ERR_INVALID;
    }
    if (!ambs_gate_gt_applied(g, bp_epoch, bp_seq)) {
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
    if (!g->has_inflight || !am_ambs_reader_is_complete(&g->reader) ||
        epoch != g->inflight_epoch || seq != g->inflight_seq ||
        !ambs_gate_gt_applied(g, epoch, seq)) return AM_ERR_RELOAD_SEQ;
    g->has_applied = 1U; g->applied_epoch = epoch; g->applied_seq = seq;
    am_ambs_gate_abort_inflight(g);
    g->reader.aborted = 0U;
    return AM_OK;
}
