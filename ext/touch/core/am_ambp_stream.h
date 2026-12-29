/* C ABI audit records. Native hosts use opaque storage from am_ambp_stream.als. */
#ifndef ALIEN_TOUCH_AM_AMBP_STREAM_H
#define ALIEN_TOUCH_AM_AMBP_STREAM_H
#include <stdint.h>

typedef struct AmAmbpStreamReader {
    uint8_t *dst;
    uint32_t dst_cap, dst_used, view_epoch, frame_seq, total_ops;
    uint16_t expected_idx, total_chunks;
    uint8_t started, complete, aborted, full_reset;
} AmAmbpStreamReader;
typedef struct AmAmbsHostGate {
    AmAmbpStreamReader reader;
    uint8_t *dst;
    uint32_t dst_cap, applied_epoch, applied_seq, inflight_epoch, inflight_seq;
    uint8_t has_applied, has_inflight, chunk0_full_reset, _pad;
} AmAmbsHostGate;
#endif
