/*
 * ext/touch/core/am_ambp_stream.c -- C ABI of the fail-closed multi-chunk AMBP streaming envelope
 * (AMBS v2, CONTINUES) and the host monotonic admission gate. Header validation, reassembly state
 * and frame ordering live in am_reconcile_leaf_s.aln; payload copies and the AMBP parse stay here.
 *
 * Strictly freestanding C11: 0 malloc, 0 libc, 0 static mutable globals.
 */
#include "am_ambp_stream.h"

#if !defined(__BYTE_ORDER__) || __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_reconcile_leaf_s requires a little-endian target"
#endif
#pragma GCC visibility push(hidden)
int64_t am_rec_s_ambs_feed(uint8_t *s_base, int64_t s_len, const uint8_t *c_base, int64_t c_len);
int64_t am_rec_s_ambs_gate(uint8_t *g_base, int64_t g_len, int64_t op, int64_t epoch, int64_t seq, int64_t reset);
#pragma GCC visibility pop

/* The leaf's AmbsReader and AmbsGate layouts; pointer width P places the fields on LP64 and Wasm32. */
#define P sizeof(uint8_t *)
#define F(S, f, T, o) (offsetof(S, f) == (o) && _Generic(&((S *)0)->f, T *: 1, default: 0))
#define RD(f, T, o) F(AmAmbpStreamReader, f, T, P + (o))
#define GT(f, T, o) F(AmAmbsHostGate, f, T, 3U * P + (o))
_Static_assert(sizeof(AmAmbpStreamReader) == 2U * P + 24U && F(AmAmbpStreamReader, dst, uint8_t *, 0U) &&
               RD(dst_cap, uint32_t, 0U) && RD(dst_used, uint32_t, 4U) && RD(view_epoch, uint32_t, 8U) &&
               RD(frame_seq, uint32_t, 12U) && RD(total_ops, uint32_t, 16U) && RD(expected_idx, uint16_t, 20U) &&
               RD(total_chunks, uint16_t, 22U) && RD(started, uint8_t, 24U) && RD(complete, uint8_t, 25U) &&
               RD(aborted, uint8_t, 26U) && RD(full_reset, uint8_t, 27U), "AmAmbpStreamReader ABI");
_Static_assert(sizeof(AmAmbsHostGate) == 3U * P + 48U && F(AmAmbsHostGate, reader, AmAmbpStreamReader, 0U) &&
               F(AmAmbsHostGate, dst, uint8_t *, 2U * P + 24U) && GT(dst_cap, uint32_t, 24U) &&
               GT(applied_epoch, uint32_t, 28U) && GT(applied_seq, uint32_t, 32U) &&
               GT(inflight_epoch, uint32_t, 36U) && GT(inflight_seq, uint32_t, 40U) && GT(has_applied, uint8_t, 44U) &&
               GT(has_inflight, uint8_t, 45U) && GT(chunk0_full_reset, uint8_t, 46U) &&
               GT(_pad, uint8_t, 47U), "AmAmbsHostGate ABI");
_Static_assert(AM_MAGIC_AMBS == 0x53424D41U && AM_AMBS_VERSION == 2U && AM_AMBS_HDR_SIZE == 28U &&
               AM_AMBS_MAX_CHUNKS == 64U && AMBS_FLAG_FULL_RESET == 1U && AMBS_FLAG_CONTINUES == 2U &&
               AMBS_FLAG_MASK == 3U && AMBP_FLAG_FULL_RESET == 1U && AM_MAX_PATCH_OPS == 65536U && AM_OK == 0 &&
               AM_ERR_INVALID == -1 && AM_ERR_OOM == -7 && AM_ERR_RELOAD_SEQ == -29, "AMBS wire ABI");

int am_ambs_reader_init(AmAmbpStreamReader *r, uint8_t *dst, uint32_t dst_cap) {
    if (r == NULL || (dst_cap > 0U && dst == NULL)) return AM_ERR_INVALID;
    *r = (AmAmbpStreamReader){.dst = dst, .dst_cap = dst_cap};
    return AM_OK;
}

/* Admit a chunk to a reader, or to the gate that starts with it when `size` spans one, and copy its
 * payload. One shared copy loop keeps freestanding builds small. */
__attribute__((noinline))
static int ambs_feed(AmAmbpStreamReader *r, size_t size, const uint8_t *chunk, uint32_t chunk_len) {
    int64_t at = am_rec_s_ambs_feed((uint8_t *)r, (int64_t)size, chunk, chunk_len);
    if (at < 0) return (int)at;
    if (chunk_len != AM_AMBS_HDR_SIZE)
        am_memmove(r->dst + at, chunk + AM_AMBS_HDR_SIZE, chunk_len - AM_AMBS_HDR_SIZE);
    return AM_OK;
}

int am_ambs_reader_feed(AmAmbpStreamReader *r, const uint8_t *chunk, uint32_t chunk_len) {
    return ambs_feed(r, sizeof(*r), chunk, chunk_len);
}

bool am_ambs_reader_is_complete(const AmAmbpStreamReader *r) {
    return r != NULL && r->complete != 0U && r->aborted == 0U;
}

int am_ambs_gate_init(AmAmbsHostGate *g, uint8_t *dst, uint32_t dst_cap) {
    if (g == NULL || (dst_cap > 0U && dst == NULL)) return AM_ERR_INVALID;
    *g = (AmAmbsHostGate){.reader = {.dst = dst, .dst_cap = dst_cap}, .dst = dst, .dst_cap = dst_cap};
    return AM_OK;
}

/* Parse an AMBP header, decide its frame id with gate op 0 or 3, and report the patch, then its id. */
static int ambs_bind(AmAmbsHostGate *g, int64_t op, const uint8_t *bp, size_t bp_len,
                     const uint8_t **out_bp, uint32_t *out_bp_len, uint32_t *out_epoch, uint32_t *out_seq) {
    uint16_t flags; uint32_t epoch = 0U, seq = 0U, ops; /* read only after a parse */
    int parsed = am_ambp_parse_header(bp, bp_len, &flags, &epoch, &seq, &ops);
    int64_t reset = parsed == AM_OK ? (int64_t)(flags & AMBP_FLAG_FULL_RESET) : -1;
    int rc = (int)am_rec_s_ambs_gate((uint8_t *)g, sizeof(*g), op, epoch, seq, reset);
    if (rc != AM_OK) return rc;
    if (out_bp != NULL) *out_bp = bp;
    if (out_bp_len != NULL) *out_bp_len = (uint32_t)bp_len;
    if (out_epoch != NULL) *out_epoch = epoch;
    if (out_seq != NULL) *out_seq = seq;
    return AM_OK;
}

int am_ambs_gate_admit_direct(const AmAmbsHostGate *g, const uint8_t *bp, size_t bp_len,
                              uint32_t *out_epoch, uint32_t *out_seq) {
    return ambs_bind((AmAmbsHostGate *)(uintptr_t)g, 0, bp, bp_len, NULL, NULL, out_epoch, out_seq); /* read-only */
}

int am_ambs_gate_commit_direct(AmAmbsHostGate *g, uint32_t epoch, uint32_t seq) {
    return (int)am_rec_s_ambs_gate((uint8_t *)g, sizeof(*g), 1, epoch, seq, 0);
}

void am_ambs_gate_abort_inflight(AmAmbsHostGate *g) {
    (void)am_rec_s_ambs_gate((uint8_t *)g, sizeof(*g), 4, 0, 0, 0);
}

int am_ambs_gate_feed_chunk(AmAmbsHostGate *g, const uint8_t *chunk, uint32_t chunk_len,
                            const uint8_t **out_bp, uint32_t *out_bp_len,
                            uint32_t *out_epoch, uint32_t *out_seq) {
    if (g == NULL || chunk == NULL) return AM_ERR_INVALID;
    if (out_bp != NULL) *out_bp = NULL;
    if (out_bp_len != NULL) *out_bp_len = 0U;
    int rc = ambs_feed(&g->reader, sizeof(*g), chunk, chunk_len);
    if (rc != AM_OK) return rc;
    if (g->reader.complete == 0U) return AM_STATUS_PATCH_PENDING;
    return ambs_bind(g, 3, g->dst, g->reader.dst_used, out_bp, out_bp_len, out_epoch, out_seq);
}

int am_ambs_gate_commit_ambs(AmAmbsHostGate *g, uint32_t epoch, uint32_t seq) {
    return (int)am_rec_s_ambs_gate((uint8_t *)g, sizeof(*g), 2, epoch, seq, 0);
}
