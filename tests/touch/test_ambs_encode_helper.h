/*
 * tests/touch/test_ambs_encode_helper.h -- Shared test-only AMBS v2 wire encoder
 * for C11 host gate and stream reader tests.
 * (Canonical AMBS chunk metadata and encoding live in lib/touch/ambp_stream.aln.)
 */
#ifndef ALIEN_TOUCH_TEST_AMBS_ENCODE_HELPER_H
#define ALIEN_TOUCH_TEST_AMBS_ENCODE_HELPER_H

#include "am_ambp_stream.h"
#include <string.h>

static inline void test_ambs_wr_u16_le(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8U) & 0xFFU);
}

static inline void test_ambs_wr_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8U) & 0xFFU);
    p[2] = (uint8_t)((v >> 16U) & 0xFFU);
    p[3] = (uint8_t)((v >> 24U) & 0xFFU);
}

static inline int test_ambs_encode_chunk(uint32_t view_epoch, uint32_t frame_seq,
                                         uint16_t chunk_idx, uint16_t total_chunks,
                                         bool full_reset, uint32_t op_count,
                                         const uint8_t *payload, uint32_t payload_len,
                                         uint8_t *out, uint32_t out_cap, uint32_t *out_len) {
    if (!out || !out_len || (payload_len > 0U && !payload)) return AM_ERR_INVALID;
    if (payload_len > out_cap || AM_AMBS_HDR_SIZE > out_cap - payload_len) return AM_ERR_OOM;
    uint16_t flags = (full_reset ? AMBS_FLAG_FULL_RESET : 0U) |
                     (((uint32_t)chunk_idx + 1U < (uint32_t)total_chunks) ? AMBS_FLAG_CONTINUES : 0U);
    test_ambs_wr_u32_le(out + 0, AM_MAGIC_AMBS);
    test_ambs_wr_u16_le(out + 4, (uint16_t)AM_AMBS_VERSION);
    test_ambs_wr_u16_le(out + 6, flags);
    test_ambs_wr_u32_le(out + 8, view_epoch);
    test_ambs_wr_u32_le(out + 12, frame_seq);
    test_ambs_wr_u16_le(out + 16, chunk_idx);
    test_ambs_wr_u16_le(out + 18, total_chunks);
    test_ambs_wr_u32_le(out + 20, op_count);
    test_ambs_wr_u32_le(out + 24, payload_len);
    if (payload_len > 0U) memcpy(out + AM_AMBS_HDR_SIZE, payload, payload_len);
    *out_len = AM_AMBS_HDR_SIZE + payload_len;
    return AM_OK;
}

#endif /* ALIEN_TOUCH_TEST_AMBS_ENCODE_HELPER_H */
