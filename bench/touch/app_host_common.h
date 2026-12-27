/* bench/touch/app_host_common.h -- What every app-only C benchmark host shares:
 * the mount packet and the text-measure policy, both exactly as the parity
 * oracle and the benchmark scripts have them. A host that mounts a different
 * frame or measures text differently would time different work than the
 * parity rows verified, so there is one copy here and a test pins its bytes. */
#ifndef APP_HOST_COMMON_H
#define APP_HOST_COMMON_H
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include "am_runtime.h"
#include "am_aot_rt.h"

/* VIEWPORT at scale 32 in a 6240x13504 quarter-point frame with 944/544 safe
 * areas, then INSETS: the mount every benchmark script starts with. */
static inline size_t app_mount_packet(uint8_t *evbuf, size_t cap) {
    /* The whole packet or nothing: checking only the header here would let the
     * record writes run past a buffer that had room for the header alone. */
    if (evbuf == NULL || cap < AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE) return 0;
    AmEvRec vp, ins;
    memset(&vp, 0, sizeof(vp));
    vp.kind = AM_EV_VIEWPORT;
    vp.timestamp_ms = 1;
    vp.arg0 = 32;
    vp.arg1 = 6240;
    vp.arg2 = 13504;
    vp.arg3 = 944;
    vp.arg4 = 544;
    vp.aux_seq = 1;
    memset(&ins, 0, sizeof(ins));
    ins.kind = 13;
    ins.timestamp_ms = 1;
    ins.aux_seq = 1;
    if (am_amev_write_header(evbuf, cap, 0, 0, 0, 2) != AM_AMEV_HDR_SIZE ||
        am_amev_write_record(evbuf + AM_AMEV_HDR_SIZE, AM_AMEV_REC_HDR_SIZE, &vp) !=
            AM_AMEV_REC_HDR_SIZE ||
        am_amev_write_record(evbuf + AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE,
                             AM_AMEV_REC_HDR_SIZE, &ins) != AM_AMEV_REC_HDR_SIZE)
        return 0;
    return AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE;
}

/* The oracle's measure reply: width is text bytes times font times 6/10 with
 * a floor of 16 and the request's own clamp, height is font times 12/10. */
static inline int app_respond_measures(AmApp *app, AmPatchEnvelope *patch, AmMeasureEnvelope *m) {
    const uint8_t *q = m->ammq_bytes;
    static uint8_t reply[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    size_t pos = AM_AMMQ_HDR_SIZE;
    if (q == NULL || m->ammq_len < pos || memcmp(q, "AMMQ", 4) != 0) return AM_ERR_INVALID;
    uint32_t count = am_rd_u32(q + 20);
    if (count == 0 || count > AM_MAX_MEASURE_BATCH) return AM_ERR_INVALID;
    if (am_ammr_write_header(reply, sizeof(reply), m->round, m->pending_token,
                             m->measure_env_gen, count) != AM_AMMR_HDR_SIZE)
        return AM_ERR_INVALID;
    for (uint32_t i = 0; i < count; ++i) {
        if (m->ammq_len - pos < 20) return AM_ERR_INVALID;
        uint16_t n = am_rd_u16(q + pos + 18);
        if (m->ammq_len - pos - 20 < n) return AM_ERR_INVALID;
        int32_t font = am_rd_i32(q + pos + 8);
        int32_t max_w = am_rd_i32(q + pos + 12);
        int32_t w = (int32_t)((int64_t)n * font * 6 / 10);
        if (w < 16) w = 16;
        if (max_w > 0 && w > max_w) w = max_w;
        uint8_t *out = reply + AM_AMMR_HDR_SIZE + 12U * i;
        am_wr_u32(out, am_rd_u32(q + pos));
        am_wr_i32(out + 4, w);
        am_wr_i32(out + 8, font > 0 ? font * 12 / 10 : 224);
        pos += 20 + n;
    }
    if (pos != m->ammq_len) return AM_ERR_INVALID;
    return am_app_provide_measures(app, m->pending_token, reply,
                                   AM_AMMR_HDR_SIZE + 12U * count, patch, m);
}

/* Step one turn to a committed nonempty patch, answering every measure round. */
static inline bool app_run_turn(AmApp *app, const uint8_t *body, size_t n,
                                const uint8_t **patch_bytes, uint32_t *patch_len) {
    AmPatchEnvelope patch;
    AmMeasureEnvelope meas;
    int rc = am_app_step(app, body, n, &patch, &meas);
    for (unsigned round = 0; rc == AM_STATUS_MEASURE_PENDING && round < 16; ++round)
        rc = app_respond_measures(app, &patch, &meas);
    if (patch_bytes != NULL) {
        *patch_bytes = rc == AM_STATUS_PATCH_PENDING ? patch.patch_bytes : NULL;
        *patch_len = rc == AM_STATUS_PATCH_PENDING ? patch.patch_len : 0;
    }
    return rc == AM_STATUS_PATCH_PENDING && patch.patch_bytes != NULL &&
           patch.patch_len > AM_AMBP_HDR_SIZE &&
           am_app_commit(app, patch.pending_token) == AM_OK;
}
#endif
