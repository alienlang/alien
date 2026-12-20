/* tests/touch/test_layout_v2_e2e.c -- Wave 13B Layout v2 & AMBS v2 universal host gate E2E tests. */
#include "AMUIKitMockRuntime.h"
#include "am_ambp_stream.h"
#include "test_ambs_encode_helper.h"
#include "test_touch_bc_helper.h"

static AmIosHost *boot_fixture(const char *path, int32_t w, int32_t h_q4, AmMockUIKit *m, int want_vp_rc) {
    size_t n = 0; uint8_t *bc = am_test_slurp(path, 16384U, &n);
    REQUIRE(bc && n > 0U);
    am_mock_uikit_init(m); AMUIKitOps o = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0U, &o, m, &AM_SLAB_WIDGET);
    REQUIRE(host && am_ios_host_load_bytecode(host, bc, n) == AM_OK);
    free(bc);
    REQUIRE(am_ios_host_send_viewport(host, w, h_q4, 0, 0, 16) == want_vp_rc);
    return host;
}

static void test_wrap_rtl_and_flags(const char *wrap_p, const char *rtl_p, const char *vs_p,
                                    const char *bad_p, const char *dyn_ok, const char *dyn_bad) {
    AmMockUIKit m;
    AmIosHost *h = boot_fixture(wrap_p, 100, 200, &m, AM_OK);
    const AmMockView *r = am_mock_uikit_find(&m, m.root_id);
    REQUIRE(r && r->kind == AM_VIEW_HSTACK && r->child_count == 2U);
    const AmMockView *c0 = am_mock_uikit_find(&m, r->children[0]), *c1 = am_mock_uikit_find(&m, r->children[1]);
    REQUIRE(c0 && c1 && c0->w_q4 == 100 && c0->x_q4 == 0 && c0->y_q4 == 0 && c1->w_q4 == 30 && c1->x_q4 == 0 && c1->y_q4 == 40);
    am_ios_host_destroy(h);

    h = boot_fixture(rtl_p, 100, 100, &m, AM_OK);
    r = am_mock_uikit_find(&m, m.root_id); REQUIRE(r && r->child_count == 2U);
    c0 = am_mock_uikit_find(&m, r->children[0]); c1 = am_mock_uikit_find(&m, r->children[1]);
    REQUIRE(c0 && c1 && c0->x_q4 == 60 && c0->w_q4 == 30 && c1->x_q4 == 40 && c1->w_q4 == 15);
    am_ios_host_destroy(h);

    h = boot_fixture(vs_p, 200, 100, &m, AM_OK);
    r = am_mock_uikit_find(&m, m.root_id); REQUIRE(r && r->kind == AM_VIEW_VSTACK && r->child_count == 2U);
    c0 = am_mock_uikit_find(&m, r->children[0]); c1 = am_mock_uikit_find(&m, r->children[1]);
    REQUIRE(c0 && c1 && c0->x_q4 == 0 && c0->y_q4 == 0 && c0->w_q4 == 40 && c0->h_q4 == 60 &&
            c1->x_q4 == 40 && c1->y_q4 == 0 && c1->w_q4 == 40 && c1->h_q4 == 60);
    am_ios_host_destroy(h);

    h = boot_fixture(bad_p, 100, 100, &m, AM_ERR_INVALID); am_ios_host_destroy(h);

    h = boot_fixture(dyn_ok, 100, 100, &m, AM_OK);
    r = am_mock_uikit_find(&m, m.root_id); REQUIRE(r && r->child_count == 1U);
    c0 = am_mock_uikit_find(&m, r->children[0]); REQUIRE(c0 && c0->x_q4 == 60 && c0->w_q4 == 30);
    am_ios_host_destroy(h);

    h = boot_fixture(dyn_bad, 100, 100, &m, AM_ERR_INVALID); am_ios_host_destroy(h);
}

static uint32_t build_patch(uint8_t *buf, uint32_t cap, uint16_t flags, uint32_t ep, uint32_t sq, uint32_t rid, bool mk) {
    AmPw w; am_pw_begin(&w, buf, cap, false);
    if (mk) { am_pw_create(&w, rid, AM_VIEW_BOX); am_pw_set_root(&w, rid); am_pw_present_begin(&w, 0U, 0U); am_pw_frame(&w, rid, 0, 0, 100, 100); }
    am_pw_finish(&w, flags, ep, sq); REQUIRE(!w.overflow); return w.len;
}

static void split2(uint32_t ep, uint32_t sq, const uint8_t *bp, uint32_t len, uint8_t *c0, uint32_t *l0, uint8_t *c1, uint32_t *l1) {
    uint32_t half = len / 2U;
    REQUIRE(test_ambs_encode_chunk(ep, sq, 0U, 2U, true, 0U, bp, half, c0, 256U, l0) == AM_OK);
    REQUIRE(test_ambs_encode_chunk(ep, sq, 1U, 2U, false, 0U, bp + half, len - half, c1, 256U, l1) == AM_OK);
}

static void test_gate_monotonicity(const uint8_t *c0, uint32_t c0l, const uint8_t *c1, uint32_t c1l, const uint8_t *bp17) {
    uint8_t gdst[512], b0[256], b1[256]; uint32_t l0 = 0, l1 = 0, ol = 0, oe = 0, os = 0; const uint8_t *ob = NULL;
    AmAmbsHostGate g;
    REQUIRE(am_ambs_gate_init(&g, gdst, sizeof(gdst)) == AM_OK);
    REQUIRE(am_ambs_gate_commit_direct(&g, 7U, 10U) == AM_OK);
    REQUIRE(am_ambs_gate_commit_direct(&g, 7U, 10U) == AM_ERR_RELOAD_SEQ && am_ambs_gate_commit_direct(&g, 1U, 0U) == AM_ERR_RELOAD_SEQ);
    REQUIRE(g.applied_epoch == 7U && g.applied_seq == 10U);
    REQUIRE(am_ambs_gate_commit_ambs(&g, 1U, 0U) == AM_ERR_RELOAD_SEQ && am_ambs_gate_commit_ambs(&g, 9U, 1U) == AM_ERR_RELOAD_SEQ);
    REQUIRE(am_ambs_gate_feed_chunk(&g, c0, c0l, &ob, &ol, &oe, &os) == AM_STATUS_PATCH_PENDING);
    REQUIRE(am_ambs_gate_commit_ambs(&g, 17U, 1U) == AM_ERR_RELOAD_SEQ);
    REQUIRE(am_ambs_gate_feed_chunk(&g, c1, c1l, &ob, &ol, &oe, &os) == AM_OK);
    REQUIRE(am_ambs_gate_commit_ambs(&g, 17U, 0U) == AM_ERR_RELOAD_SEQ && am_ambs_gate_commit_ambs(&g, 17U, 1U) == AM_OK);
    REQUIRE(!am_ambs_reader_is_complete(&g.reader) && g.reader.dst_used == 0U && g.reader.aborted == 0U);
    REQUIRE(am_ambs_gate_commit_ambs(&g, 17U, 1U) == AM_ERR_RELOAD_SEQ);

    REQUIRE(am_ambs_gate_init(&g, gdst, sizeof(gdst)) == AM_OK);
    REQUIRE(test_ambs_encode_chunk(20U, 1U, 0U, 3U, true, 0U, bp17, 8U, b0, sizeof(b0), &l0) == AM_OK);
    REQUIRE(test_ambs_encode_chunk(20U, 1U, 1U, 3U, false, 0U, bp17 + 8U, 8U, b1, sizeof(b1), &l1) == AM_OK);
    REQUIRE(am_ambs_gate_feed_chunk(&g, b0, l0, &ob, &ol, &oe, &os) == AM_STATUS_PATCH_PENDING);
    REQUIRE(am_ambs_gate_commit_direct(&g, 21U, 0U) == AM_OK && g.has_inflight == 0U && g.reader.aborted != 0U);
    REQUIRE(am_ambs_gate_feed_chunk(&g, b1, l1, &ob, &ol, &oe, &os) == AM_ERR_RELOAD_SEQ);

    static const struct { uint32_t e, s; int rc; } k_ord[] = {
        {0x7FFFFFFFU, 0xFFFFFFFFU, AM_OK}, {0x7FFFFFFFU, 0x80000000U, AM_ERR_RELOAD_SEQ},
        {0x80000000U, 0U, AM_OK}, {0x7FFFFFFFU, 0xFFFFFFFFU, AM_ERR_RELOAD_SEQ},
        {0x80000001U, 0U, AM_OK}, {0x80000000U, 0xFFFFFFFFU, AM_ERR_RELOAD_SEQ},
        {0x80000001U, 0x80000000U, AM_OK}, {0x80000001U, 0x7FFFFFFFU, AM_ERR_RELOAD_SEQ},
        {0xFFFFFFFFU, 0xFFFFFFFEU, AM_OK}, {0xFFFFFFFFU, 0xFFFFFFFFU, AM_OK},
        {0xFFFFFFFFU, 0xFFFFFFFFU, AM_ERR_RELOAD_SEQ}, {0U, 0U, AM_ERR_RELOAD_SEQ},
    };
    for (size_t i = 0U; i < sizeof(k_ord) / sizeof(k_ord[0]); ++i)
        REQUIRE(am_ambs_gate_commit_direct(&g, k_ord[i].e, k_ord[i].s) == k_ord[i].rc);
    REQUIRE(g.applied_epoch == 0xFFFFFFFFU && g.applied_seq == 0xFFFFFFFFU);
}

static void test_ios_ambs_gate(void) {
    AmMockUIKit m; am_mock_uikit_init(&m); AMUIKitOps o = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0U, &o, &m, &AM_SLAB_WIDGET);
    REQUIRE(h != NULL);
    bool reset = false; uint8_t bp[512], bp2[512], c0[256], c1[256], sc1[256];
    uint32_t l0 = 0, l1 = 0, sl1 = 0, mb;
    AmPatchEnvelope env = {0};

    env.patch_bytes = bp; env.patch_len = build_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 7U, 1U, 1U, true);
    REQUIRE(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_OK && am_ios_host_live_count(h) == 1U && am_ios_host_root_id(h) == 1U);

    env.patch_len = build_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 7U, 0U, 9U, true); mb = m.mutation_calls;
    REQUIRE(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_ERR_RELOAD_SEQ && m.mutation_calls == mb && am_ios_host_root_id(h) == 1U);

    split2(9U, 1U, bp2, build_patch(bp2, sizeof(bp2), AMBP_FLAG_FULL_RESET, 9U, 1U, 2U, true), c0, &l0, c1, &l1);
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c0, l0, &reset) == AM_STATUS_PATCH_PENDING);
    env.patch_len = build_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 8U, 1U, 8U, true); mb = m.mutation_calls;
    REQUIRE(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_ERR_RELOAD_SEQ && m.mutation_calls == mb && am_ios_host_root_id(h) == 1U);
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c1, l1, &reset) == AM_OK && am_ios_host_root_id(h) == 2U);

    split2(11U, 1U, bp2, build_patch(bp2, sizeof(bp2), AMBP_FLAG_FULL_RESET, 11U, 1U, 4U, true), c0, &l0, c1, &l1);
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c0, l0, &reset) == AM_STATUS_PATCH_PENDING);
    env.patch_len = build_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 12U, 1U, 5U, true);
    REQUIRE(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_OK && am_ios_host_root_id(h) == 5U);
    mb = m.mutation_calls;
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c1, l1, &reset) == AM_ERR_RELOAD_SEQ && m.mutation_calls == mb && am_ios_host_root_id(h) == 5U);

    uint32_t bl = build_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 13U, 1U, 6U, true);
    REQUIRE(test_ambs_encode_chunk(14U, 1U, 0U, 1U, true, 0U, bp, bl, c0, sizeof(c0), &l0) == AM_OK);
    mb = m.mutation_calls;
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c0, l0, &reset) == AM_ERR_INVALID && m.mutation_calls == mb && am_ios_host_root_id(h) == 5U);

    /* Atomicity: valid leading OP_CREATE + malformed trailing op 0xFF -> 0 native mutations. */
    AmPw w; am_pw_begin(&w, bp2, sizeof(bp2), false); am_pw_create(&w, 99U, AM_VIEW_BOX);
    bp2[w.len++] = 0xFFU; w.ops++; am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 15U, 1U);
    split2(15U, 1U, bp2, w.len, c0, &l0, c1, &l1); mb = m.mutation_calls;
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c0, l0, &reset) == AM_STATUS_PATCH_PENDING &&
            am_ios_host_apply_ambs_chunk(h, c1, l1, &reset) == AM_ERR_INVALID &&
            m.mutation_calls == mb && am_ios_host_root_id(h) == 5U);

    bl = build_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 16U, 1U, 7U, true);
    REQUIRE(test_ambs_encode_chunk(16U, 1U, 0U, 1U, true, 0U, bp, bl, c0, sizeof(c0), &l0) == AM_OK);
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c0, l0, &reset) == AM_OK && am_ios_host_root_id(h) == 7U);
    env.patch_len = build_patch(bp, sizeof(bp), 0U, 12U, 2U, 7U, false);
    REQUIRE(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_ERR_RELOAD_SEQ);

    uint32_t bl17 = build_patch(bp2, sizeof(bp2), AMBP_FLAG_FULL_RESET, 17U, 1U, 8U, true);
    split2(17U, 1U, bp2, bl17, c0, &l0, c1, &l1);
    REQUIRE(test_ambs_encode_chunk(15U, 1U, 1U, 2U, false, 0U, bp2 + bl17 / 2U, bl17 - bl17 / 2U, sc1, sizeof(sc1), &sl1) == AM_OK);
    REQUIRE(am_ios_host_apply_ambs_chunk(h, c0, l0, &reset) == AM_STATUS_PATCH_PENDING &&
            am_ios_host_apply_ambs_chunk(h, sc1, sl1, &reset) == AM_ERR_RELOAD_SEQ &&
            am_ios_host_apply_ambs_chunk(h, c1, l1, &reset) == AM_OK && am_ios_host_root_id(h) == 8U);

    test_gate_monotonicity(c0, l0, c1, l1, bp2);
    am_ios_host_destroy(h);
}

int main(int argc, char **argv) {
    REQUIRE(argc == 7);
    test_wrap_rtl_and_flags(argv[1], argv[2], argv[3], argv[4], argv[5], argv[6]);
    test_ios_ambs_gate();
    puts("[PASS] Wave 13B E2E: Layout v2 (Pass-1 wrap lines, VSTACK wrap, RTL zero double-swap, dynamic & fail-closed flags) + AMBS v2 universal gate & atomicity");
    return 0;
}
