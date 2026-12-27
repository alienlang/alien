/* bench/touch/app_host_frame_test.c -- The first frame an app-only
 * benchmark host commits, against an independent reference built from the
 * parity oracle's mount packet and text-measure policy. If either drifts,
 * the patch bytes differ and this fails, which is the point: a benchmark
 * that mounts a different frame than parity verified times different work. */
#include <stdio.h>
#include <stdlib.h>
#include "app_host_common.h"

extern const AmAotVTable app_vtable;

/* The oracle's policy, written out again here on purpose: sharing the host's
 * copy would make the comparison agree with itself. */
static int ref_measures(AmApp *app, AmPatchEnvelope *patch, AmMeasureEnvelope *m) {
    static uint8_t reply[65536];
    const uint8_t *q = m->ammq_bytes;
    uint32_t count = am_rd_u32(q + 20);
    size_t pos = AM_AMMQ_HDR_SIZE, wp = AM_AMMR_HDR_SIZE;
    if (am_ammr_write_header(reply, sizeof(reply), am_rd_u16(q + 6), am_rd_u64(q + 8),
                             am_rd_u32(q + 16), count) < 0)
        return AM_ERR_INVALID;
    for (uint32_t i = 0; i < count; ++i) {
        uint16_t tl = am_rd_u16(q + pos + 18);
        int32_t fs = am_rd_i32(q + pos + 8), mw = am_rd_i32(q + pos + 12);
        int32_t w = (int32_t)((int64_t)tl * fs * 6 / 10);
        if (w < 16) w = 16;
        if (mw > 0 && w > mw) w = mw;
        am_wr_u32(reply + wp, am_rd_u32(q + pos));
        am_wr_i32(reply + wp + 4, w);
        am_wr_i32(reply + wp + 8, fs > 0 ? fs * 12 / 10 : 224);
        pos += 20 + tl;
        wp += 12;
    }
    return am_app_provide_measures(app, am_rd_u64(q + 8), reply, (uint32_t)wp, patch, m);
}

static AmApp *boot(void) {
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, 63U, &AM_SLAB_MAX);
    if (app == NULL || am_app_register_aot(app, &app_vtable) != AM_OK) exit(1);
    return app;
}

int main(void) {
    /* The benchmark scripts' mount, byte for byte: AMEV, VIEWPORT, INSETS. */
    static const uint8_t ref_packet[] = {
        65, 77, 69, 86, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0,
        1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 32, 0, 0, 0, 0, 0, 0, 0,
        96, 24, 0, 0, 192, 52, 0, 0, 176, 3, 0, 0, 32, 2, 0, 0, 1, 0, 0, 0,
        13, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0};
    uint8_t evbuf[AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE];
    /* Room for the header and one record isn't room for the packet, and the
     * refusal must come before anything is written. */
    memset(evbuf, 0xA5, sizeof(evbuf));
    if (app_mount_packet(evbuf, sizeof(evbuf) - 1) != 0 || evbuf[0] != 0xA5) {
        printf("a short buffer wasn't refused before the first write\n");
        return 1;
    }
    size_t n = app_mount_packet(evbuf, sizeof(evbuf));
    if (n != sizeof(ref_packet) || memcmp(evbuf, ref_packet, n) != 0) {
        printf("mount packet differs from the benchmark scripts'\n");
        return 1;
    }
    AmApp *host = boot();
    const uint8_t *host_patch = NULL;
    uint32_t host_len = 0;
    if (!app_run_turn(host, evbuf, n, &host_patch, &host_len)) return 1;
    uint8_t *copy = (uint8_t *)malloc(host_len);
    memcpy(copy, host_patch, host_len);
    AmApp *ref = boot();
    AmPatchEnvelope patch;
    AmMeasureEnvelope meas;
    int rc = am_app_step(ref, ref_packet, sizeof(ref_packet), &patch, &meas);
    for (unsigned r = 0; rc == AM_STATUS_MEASURE_PENDING && r < 16; ++r)
        rc = ref_measures(ref, &patch, &meas);
    bool ok = rc == AM_STATUS_PATCH_PENDING && patch.patch_len == host_len &&
              memcmp(patch.patch_bytes, copy, host_len) == 0 &&
              am_app_commit(ref, patch.pending_token) == AM_OK;
    /* The Alien runner parses this line and holds the Swift generator to it,
     * so one fixture covers both languages. */
    printf("packet=");
    for (size_t i = 0; i < n; ++i) printf("%s%u", i ? "," : "", evbuf[i]);
    printf("\nfirst frame %u patch bytes, %s\n", host_len, ok ? "identical" : "DIFFERENT");
    free(copy);
    am_app_destroy(host);
    am_app_destroy(ref);
    return ok ? 0 : 1;
}
