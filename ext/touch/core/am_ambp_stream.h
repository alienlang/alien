/*
 * ext/touch/core/am_ambp_stream.h -- Wave 12C (C11 host bridge):
 *   Fail-Closed Multi-Chunk AMBP Streaming Envelope (AMBS v2, CONTINUES)
 *   and Host Monotonic Admission Gate.
 *   (Chunk count, chunk metadata/flags, and AOT source-location line map live
 *    in Pure Alien lib/touch/ambp_stream.aln.)
 *
 * Strictly freestanding C11: 0 malloc, 0 libc, 0 static mutable globals.
 * Preserves frozen AMBP v1 single-chunk compatibility and 0 impact on AM_SLAB_WIDGET.
 */
#ifndef ALIEN_TOUCH_AM_AMBP_STREAM_H
#define ALIEN_TOUCH_AM_AMBP_STREAM_H

#include "am_runtime.h"

#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_ambp_stream.h requires little-endian byte order"
#endif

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

#ifndef AM_LAYOUT_PINS /* A layout audit includes the compiler's raw ABI prototypes. */
/* Initializes a caller-owned fail-closed multi-chunk reassembler over dst[0..dst_cap). */
int am_ambs_reader_init(AmAmbpStreamReader *r, uint8_t *dst, uint32_t dst_cap);

/* Feeds one AMBS v2 chunk. Any malformed, duplicate, out-of-order, inconsistent-epoch/seq,
 * overflow, or post-completion chunk atomically aborts the frame (sticky abort). */
int am_ambs_reader_feed(AmAmbpStreamReader *r, const uint8_t *chunk, uint32_t chunk_len);
bool am_ambs_reader_is_complete(const AmAmbpStreamReader *r);
#endif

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

#ifndef AM_LAYOUT_PINS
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
#endif

/* Pin the exact C records consumed by am_ambp_stream.als on LP64 and Wasm32. */
#if !defined(__cplusplus)
#define AMBS_P sizeof(uint8_t *)
#define AMBS_F(S, f, T, o) (offsetof(S, f) == (o) && _Generic(&((S *)0)->f, T *: 1, default: 0))
#define AMBS_RD(f, T, o) AMBS_F(AmAmbpStreamReader, f, T, AMBS_P + (o))
#define AMBS_GT(f, T, o) AMBS_F(AmAmbsHostGate, f, T, 3U * AMBS_P + (o))
_Static_assert(sizeof(AmAmbpStreamReader) == 2U * AMBS_P + 24U &&
               AMBS_F(AmAmbpStreamReader, dst, uint8_t *, 0U) &&
               AMBS_RD(dst_cap, uint32_t, 0U) && AMBS_RD(dst_used, uint32_t, 4U) &&
               AMBS_RD(view_epoch, uint32_t, 8U) && AMBS_RD(frame_seq, uint32_t, 12U) &&
               AMBS_RD(total_ops, uint32_t, 16U) && AMBS_RD(expected_idx, uint16_t, 20U) &&
               AMBS_RD(total_chunks, uint16_t, 22U) && AMBS_RD(started, uint8_t, 24U) &&
               AMBS_RD(complete, uint8_t, 25U) && AMBS_RD(aborted, uint8_t, 26U) &&
               AMBS_RD(full_reset, uint8_t, 27U), "AmAmbpStreamReader ABI");
_Static_assert(sizeof(AmAmbsHostGate) == 3U * AMBS_P + 48U &&
               AMBS_F(AmAmbsHostGate, reader, AmAmbpStreamReader, 0U) &&
               AMBS_F(AmAmbsHostGate, dst, uint8_t *, 2U * AMBS_P + 24U) &&
               AMBS_GT(dst_cap, uint32_t, 24U) && AMBS_GT(applied_epoch, uint32_t, 28U) &&
               AMBS_GT(applied_seq, uint32_t, 32U) && AMBS_GT(inflight_epoch, uint32_t, 36U) &&
               AMBS_GT(inflight_seq, uint32_t, 40U) && AMBS_GT(has_applied, uint8_t, 44U) &&
               AMBS_GT(has_inflight, uint8_t, 45U) && AMBS_GT(chunk0_full_reset, uint8_t, 46U) &&
               AMBS_GT(_pad, uint8_t, 47U), "AmAmbsHostGate ABI");
_Static_assert(AM_MAGIC_AMBS == 0x53424D41U && AM_AMBS_VERSION == 2U && AM_AMBS_HDR_SIZE == 28U &&
               ((uint64_t)AM_AMBS_VERSION << 48 | (uint64_t)AM_MAGIC_AMBS << 16) == 0x000253424d410000ULL &&
               AM_AMBS_MAX_CHUNKS == 64U && AMBS_FLAG_FULL_RESET == 1U && AMBS_FLAG_CONTINUES == 2U &&
               AMBS_FLAG_MASK == 3U && AMBP_FLAG_FULL_RESET == 1U && AM_MAX_PATCH_OPS == 65536U &&
               AM_MAGIC_AMBP == 0x50424D41U && AM_PROTO_VERSION == 1U && (0xffffU ^ AMBP_FLAG_FULL_RESET) == 0xfffeU &&
               AM_AMBP_HDR_SIZE == 20U && AM_PATCH_BUF_BYTES == 4194304U &&
               AM_OK == 0 && AM_STATUS_PATCH_PENDING == 2 && AM_ERR_INVALID == -1 && AM_ERR_OOM == -7 && AM_ERR_RELOAD_SEQ == -29,
               "AMBS wire ABI");
#undef AMBS_GT
#undef AMBS_RD
#undef AMBS_F
#undef AMBS_P
#endif

/* Compile after the emitted --emit-struct-defs header; count pins so even a new field in tail padding is rejected. */
#ifdef AM_LAYOUT_PINS
enum { AMBS_FIRST_PIN = __COUNTER__ };
#define AMBS_SIZE(T, G) _Static_assert(sizeof(T) == G##_SIZEOF && sizeof(T) == sizeof(G) && \
                                      _Alignof(T) == _Alignof(G), #T);
#define AMBS_PIN(T, f, G, g, W) \
    _Static_assert(offsetof(T, f) == G##_OFF_##g && sizeof(((T *)0)->f) == sizeof(((G *)0)->g) && \
                   _Generic(&((G *)0)->g, W *: 1, default: 0) && __COUNTER__ > AMBS_FIRST_PIN, #T "." #f);
#define R(f, W) AMBS_PIN(AmAmbpStreamReader, f, ambsreader, f, W)
AMBS_SIZE(AmAmbpStreamReader, ambsreader)
R(dst, void *) R(dst_cap, uint32_t) R(dst_used, uint32_t) R(view_epoch, uint32_t) R(frame_seq, uint32_t)
R(total_ops, uint32_t) R(expected_idx, uint16_t) R(total_chunks, uint16_t)
R(started, uint8_t) R(complete, uint8_t) R(aborted, uint8_t) R(full_reset, uint8_t)
#undef R
#define G(f, W) AMBS_PIN(AmAmbsHostGate, f, ambsgate, f, W)
AMBS_SIZE(AmAmbsHostGate, ambsgate)
G(reader, ambsreader) G(dst, void *) G(dst_cap, uint32_t) G(applied_epoch, uint32_t) G(applied_seq, uint32_t)
G(inflight_epoch, uint32_t) G(inflight_seq, uint32_t) G(has_applied, uint8_t) G(has_inflight, uint8_t)
G(chunk0_full_reset, uint8_t) AMBS_PIN(AmAmbsHostGate, _pad, ambsgate, pad, uint8_t)
#undef G
#undef AMBS_PIN
#undef AMBS_SIZE
#ifdef AM_LAYOUT_FIELDS
_Static_assert(__COUNTER__ - AMBS_FIRST_PIN - 1 == AM_LAYOUT_FIELDS, "AMBS leaf field lacks a pin");
#endif
#endif /* AM_LAYOUT_PINS */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_AM_AMBP_STREAM_H */
