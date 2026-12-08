/*
 * ext/touch/core/am_ambp_stream.h -- Wave 12C:
 *   1. Fail-Closed Multi-Chunk AMBP Streaming Envelope (AMBS v2, CONTINUES)
 *   2. Compact Read-Only AOT Source-Location Line Map (O(log N) binary search)
 *
 * Strictly freestanding C11: 0 malloc, 0 libc, 0 static mutable globals.
 * Preserves frozen AMBP v1 single-chunk compatibility and 0 impact on AM_SLAB_WIDGET.
 */
#ifndef ALIEN_TOUCH_AM_AMBP_STREAM_H
#define ALIEN_TOUCH_AM_AMBP_STREAM_H

#include "am_runtime.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* 1. Multi-Chunk AMBP Streaming Envelope (AMBS v2, CONTINUES)               */
/* ========================================================================= */

#define AM_MAGIC_AMBS        0x53424D41U /* "AMBS" little-endian */
#define AM_AMBS_VERSION      2U
#define AM_AMBS_HDR_SIZE     28U
#define AM_AMBS_MAX_CHUNKS   64U

#define AMBS_FLAG_FULL_RESET 0x0001U
#define AMBS_FLAG_CONTINUES  0x0002U
#define AMBS_FLAG_MASK       (AMBS_FLAG_FULL_RESET | AMBS_FLAG_CONTINUES)

typedef struct {
    uint16_t flags;
    uint32_t view_epoch;
    uint32_t frame_seq;
    uint16_t chunk_idx;
    uint16_t total_chunks;
    uint32_t op_count;
    uint32_t payload_bytes;
} AmAmbsHeader;

typedef struct {
    uint8_t *dst;
    uint32_t dst_cap;
    uint32_t dst_used;
    uint32_t view_epoch;
    uint32_t frame_seq;
    uint32_t total_ops;
    uint16_t expected_idx;
    uint16_t total_chunks;
    uint8_t  started;
    uint8_t  complete;
    uint8_t  aborted;
    uint8_t  full_reset;
} AmAmbpStreamReader;

/* Computes exact chunk count for total_payload_bytes split into chunks <= max_chunk_payload.
 * Returns 0 on invalid arguments (max_chunk_payload == 0 or exceeds AM_AMBS_MAX_CHUNKS). */
uint16_t am_ambs_chunk_count(uint32_t total_payload_bytes, uint32_t max_chunk_payload);

/* Encodes one AMBS v2 chunk into out[0..out_cap). Enforces FULL_RESET only on chunk 0
 * and CONTINUES iff chunk_idx + 1 < total_chunks. */
int am_ambs_encode_chunk(uint32_t view_epoch, uint32_t frame_seq,
                         uint16_t chunk_idx, uint16_t total_chunks,
                         bool full_reset, uint32_t op_count,
                         const uint8_t *payload, uint32_t payload_len,
                         uint8_t *out, uint32_t out_cap, uint32_t *out_len);

/* Parses and validates a single AMBS v2 chunk header against buf[0..len). */
int am_ambs_parse_header(const uint8_t *buf, uint32_t len, AmAmbsHeader *out_hdr);

/* Initializes a caller-owned fail-closed multi-chunk reassembler over dst[0..dst_cap). */
int am_ambs_reader_init(AmAmbpStreamReader *r, uint8_t *dst, uint32_t dst_cap);

/* Feeds one AMBS v2 chunk. Any malformed, duplicate, out-of-order, inconsistent-epoch/seq,
 * overflow, or post-completion chunk atomically aborts the frame (sticky abort). */
int am_ambs_reader_feed(AmAmbpStreamReader *r, const uint8_t *chunk, uint32_t chunk_len);

bool am_ambs_reader_is_complete(const AmAmbpStreamReader *r);
bool am_ambs_reader_is_aborted(const AmAmbpStreamReader *r);

typedef struct {
    AmAmbpStreamReader reader;
    uint8_t           *dst;
    uint32_t           dst_cap;
    uint32_t           applied_epoch;
    uint32_t           applied_seq;
    uint32_t           inflight_epoch;
    uint32_t           inflight_seq;
    uint8_t            has_applied;
    uint8_t            has_inflight;
    uint8_t            chunk0_full_reset;
    uint8_t            _pad;
} AmAmbsHostGate;

/* Initializes a host-owned AMBS v2 + direct AMBP monotonic admission gate. */
int am_ambs_gate_init(AmAmbsHostGate *g, uint8_t *dst, uint32_t dst_cap);

/* Enforces universal (bp_epoch, bp_seq) > max(applied, inflight) admission for a
 * direct single-buffer AMBP v1 patch without mutating state. */
int am_ambs_gate_admit_direct(const AmAmbsHostGate *g, const uint8_t *bp, size_t bp_len,
                              uint32_t *out_epoch, uint32_t *out_seq);

/* Commits a succeeded direct AMBP v1 apply and aborts/clears any superseded
 * in-flight AMBS stream. Must be called ONLY after native reconciliation returns AM_OK. */
int am_ambs_gate_commit_direct(AmAmbsHostGate *g, uint32_t epoch, uint32_t seq);

/* Feeds one AMBS v2 chunk through universal admission, reassembly, envelope-vs-AMBP
 * header binding, and completion freshness checks.
 * Returns:
 *   AM_STATUS_PATCH_PENDING (2): valid non-final chunk buffered.
 *   AM_OK (0): final chunk reassembled & header-verified; out_bp and out_bp_len ready to apply.
 *   negative AmStatus: fail-closed rejection (zero native mutations). */
int am_ambs_gate_feed_chunk(AmAmbsHostGate *g, const uint8_t *chunk, uint32_t chunk_len,
                            const uint8_t **out_bp, uint32_t *out_bp_len,
                            uint32_t *out_epoch, uint32_t *out_seq);

/* Commits a succeeded completed AMBS apply (call ONLY after native reconciler returns AM_OK). */
int am_ambs_gate_commit_ambs(AmAmbsHostGate *g, uint32_t epoch, uint32_t seq);

/* Aborts an unapplied completed AMBS stream if native pre-validation/reconciliation failed. */
void am_ambs_gate_abort_inflight(AmAmbsHostGate *g);

/* ========================================================================= */
/* 2. Compact Read-Only AOT Source-Location Frame Line Map                   */
/* ========================================================================= */

typedef struct {
    uint32_t fn_id;
    uint32_t pc_offset;
    uint16_t file_idx;
    uint16_t col;
    uint32_t line;
} AmAotLineEntry;

_Static_assert(sizeof(AmAotLineEntry) == 16, "AmAotLineEntry must be 16 bytes");

typedef struct {
    const AmAotLineEntry *entries; /* sorted ascending by (fn_id, pc_offset) */
    uint32_t              entry_count;
    const char *const    *file_names;
    uint32_t              file_count;
} AmAotLineMap;

/* O(log N) binary-search lookup returning the greatest entry for fn_id with
 * entry.pc_offset <= pc_offset, or NULL if none matches. */
const AmAotLineEntry *am_aot_lookup_line(const AmAotLineMap *map,
                                         uint32_t fn_id, uint32_t pc_offset);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_AM_AMBP_STREAM_H */
