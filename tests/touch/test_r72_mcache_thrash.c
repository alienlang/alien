/* tests/touch/test_r72_mcache_thrash.c -- R72 regression: mcache thrash fails closed with AM_ERR_OOM. */
#define _POSIX_C_SOURCE 200809L
#include "test_touch_bc_helper.h"

typedef struct { int rc; uint32_t rounds, measured, patch_len; uint8_t digest[32]; } TurnOut;

static TurnOut run_viewport_turn(const uint8_t *bc, size_t nbc, const AmSlabConfig *cfg) {
    TurnOut t = {0};
    AmApp *app = am_app_create_with_config(0U, cfg);
    REQUIRE(app && am_app_load_bytecode(app, bc, nbc) == AM_OK);
    Ev e; ev_begin(&e, 0U, 0U, 0U); ev_viewport(&e, 48, 390 * 16, 844 * 16, 1U);
    AmPatchEnvelope pe = {0}; AmMeasureEnvelope me = {0};
    int rc = am_app_step(app, e.buf, e.len, &pe, &me);
    static uint8_t ammr[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    while (rc == AM_STATUS_MEASURE_PENDING && t.rounds < 64U) {
        REQUIRE(me.ammq_len >= AM_AMMQ_HDR_SIZE);
        uint32_t cnt = am_rd_u32(me.ammq_bytes + 20U);
        REQUIRE(cnt > 0U && cnt <= AM_MAX_MEASURE_BATCH);
        int hdr = am_ammr_write_header(ammr, sizeof(ammr), (uint16_t)me.round, me.pending_token, me.measure_env_gen, cnt);
        REQUIRE(hdr > 0);
        size_t pos = AM_AMMQ_HDR_SIZE, out = (size_t)hdr;
        for (uint32_t i = 0; i < cnt; ++i) {
            REQUIRE(pos + 20U <= me.ammq_len && out + 12U <= sizeof(ammr));
            am_wr_u32(ammr + out, am_rd_u32(me.ammq_bytes + pos));
            am_wr_i32(ammr + out + 4U, 100 * 16); am_wr_i32(ammr + out + 8U, 20 * 16);
            pos += 20U + am_rd_u16(me.ammq_bytes + pos + 18U); out += 12U;
        }
        uint64_t tok = me.pending_token;
        t.rounds++; t.measured += cnt;
        memset(&pe, 0, sizeof(pe)); memset(&me, 0, sizeof(me));
        rc = am_app_provide_measures(app, tok, ammr, out, &pe, &me);
    }
    t.rc = rc;
    if (rc == AM_STATUS_PATCH_PENDING) {
        t.patch_len = pe.patch_len; am_sha256(pe.patch_bytes, pe.patch_len, t.digest);
        REQUIRE(am_app_commit(app, pe.pending_token) >= 0);
    } else REQUIRE(app->turn_state == AM_TURN_IDLE);
    am_app_destroy(app);
    return t;
}

int main(int argc, char **argv) {
    REQUIRE(argc == 2);
    size_t nbc = 0;
    uint8_t *bc = am_test_slurp(argv[1], 65536U, &nbc);
    REQUIRE(bc && nbc > 0U);
    TurnOut max = run_viewport_turn(bc, nbc, &AM_SLAB_MAX);
    TurnOut feed = run_viewport_turn(bc, nbc, &AM_SLAB_FEED);
    TurnOut compact = run_viewport_turn(bc, nbc, &AM_SLAB_COMPACT);
    free(bc);
    REQUIRE(max.rc == AM_STATUS_PATCH_PENDING && max.rounds <= 3U);
    REQUIRE(feed.rc == AM_STATUS_PATCH_PENDING && feed.rounds == max.rounds && feed.measured == max.measured &&
            feed.patch_len == max.patch_len && memcmp(feed.digest, max.digest, 32) == 0);
    REQUIRE(compact.rc == AM_ERR_OOM && compact.rounds <= 3U && compact.measured <= 2U * max.measured);

    /* Capacity-flush detector is scoped to one turn. */
    AmApp *app = am_app_create_with_config(0U, &AM_SLAB_COMPACT);
    REQUIRE(app && am_turn_begin(app, AM_TK_STEP) == AM_OK);
    static const uint8_t txt[1] = {'a'};
    AmMKey k = { .text = txt, .text_len = 1 };
    uint32_t cap = AM_SLAB_COMPACT.mcache_max_entries;
    int32_t nw = 16;
    for (uint32_t i = 0; i < 2U * cap; ++i, nw += 16) { k.max_w_q4 = nw; REQUIRE(am_mcache_insert(app, &k, 16, 16) == AM_OK); }
    REQUIRE(app->mcache_count == cap);
    k.max_w_q4 = nw; REQUIRE(am_mcache_insert(app, &k, 16, 16) == AM_ERR_OOM);
    am_turn_rollback(app);
    REQUIRE(am_turn_begin(app, AM_TK_STEP) == AM_OK && am_mcache_insert(app, &k, 16, 16) == AM_OK && app->mcache_count == 1U);
    am_turn_rollback(app); am_app_destroy(app);
    puts("[PASS] R72 mcache thrash regression suite");
    return 0;
}
