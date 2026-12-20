/* tests/touch/test_phase0_c.c -- Phase 0 frozen contract tests & golden vectors. */
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../../ext/touch/core/am_aot_rt.h"
#include "../../ext/touch/core/am_arena.h"

static void test_i_mob_and_amval(void) {
    int64_t r = 0;
    assert(am_i_mob_in_range(AM_I_MOB_MIN) && am_i_mob_in_range(AM_I_MOB_MAX));
    assert(!am_i_mob_in_range(AM_I_MOB_MIN - 1) && !am_i_mob_in_range(AM_I_MOB_MAX + 1));
    assert(am_mob_add(AM_I_MOB_MAX, 0, &r) && r == AM_I_MOB_MAX && !am_mob_add(AM_I_MOB_MAX, 1, &r));
    assert(!am_mob_sub(AM_I_MOB_MIN, 1, &r) && am_mob_sub(AM_I_MOB_MIN, 0, &r) && r == AM_I_MOB_MIN);
    assert(am_mob_mul(AM_I_MOB_MIN, 1, &r) && r == AM_I_MOB_MIN);
    assert(am_mob_mul(-(INT64_C(1) << 57), 2, &r) && r == AM_I_MOB_MIN);
    assert(!am_mob_mul(AM_I_MOB_MIN, -1, &r) && !am_mob_mul(AM_I_MOB_MAX, 2, &r));
    assert(am_mob_mul(0, AM_I_MOB_MIN, &r) && r == 0);
    assert(am_mob_div_trunc(10, 0, &r) == AM_ERR_DIV_ZERO && am_mob_div_trunc(AM_I_MOB_MIN, -1, &r) == AM_ERR_OVERFLOW);
    assert(am_mob_div_trunc(-7, 2, &r) == 0 && r == -3 && am_mob_mod_trunc(AM_I_MOB_MIN, -1, &r) == 0 && r == 0);
    assert(am_mob_mod_trunc(10, 0, &r) == AM_ERR_DIV_ZERO && am_mob_mod_trunc(-7, 2, &r) == 0 && r == -1);
    assert(am_mob_shl(1, 58, &r) == AM_ERR_OVERFLOW && am_mob_shl(-1, 58, &r) == 0 && r == AM_I_MOB_MIN);
    assert(am_mob_shl(1, 57, &r) == 0 && r == (INT64_C(1) << 57));
    assert(am_mob_shl(1, -1, &r) == AM_ERR_SHIFT && am_mob_shl(1, 59, &r) == AM_ERR_SHIFT);
    assert(am_mob_shr_arith(-1, 1, &r) == 0 && r == -1 && am_mob_shr_arith(-3, 1, &r) == 0 && r == -2);
    assert(am_mob_shr_arith(AM_I_MOB_MIN, 58, &r) == 0 && r == -1 && am_mob_shr_arith(AM_I_MOB_MAX, 58, &r) == 0 && r == 0);
    assert(am_mob_shr_log(-1, 1, &r) == 0 && r == AM_I_MOB_MAX && am_mob_shr_log(-1, 0, &r) == 0 && r == -1);
    assert(am_mob_shr_log(-1, 58, &r) == 0 && r == 1);
    assert(am_muldiv_floor_u64(UINT64_C(1) << 40, UINT64_C(1) << 40, UINT64_C(1) << 30) == (UINT64_C(1) << 50));
    assert(am_muldiv_floor_u64(UINT64_C(1000000000000), UINT64_C(999999999999), UINT64_C(1000000000000)) == UINT64_C(999999999999));

    static const int64_t cases[] = { 0, 1, -1, 42, -42, 32767, -32768, AM_Q4_COORD_MIN, AM_Q4_COORD_MAX,
                                     AM_I_MOB_MIN, AM_I_MOB_MAX, AM_I_MOB_MIN + 1, AM_I_MOB_MAX - 1 };
    for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        AmVal v = am_val_from_i59(cases[i]);
        assert(am_val_is_fixnum(v) && am_val_to_i59(v) == cases[i]);
    }
    assert(am_val_is_nil(AM_NIL) && am_val_is_bool(AM_TRUE) && am_val_is_bool(AM_FALSE));
    assert(!am_val_truthy(AM_NIL) && !am_val_truthy(AM_FALSE) && am_val_truthy(AM_TRUE) && am_val_truthy(am_val_from_i59(0)));
}

static void test_utf8_crypto_lazy_wire(void) {
    const uint8_t s_nul[] = { 'a', 0x00, 'b', 0xF0, 0x9F, 0x9A, 0x80 };
    const uint8_t b1[] = { 0xC0, 0xAF }, b2[] = { 0xED, 0xA0, 0x80 }, b3[] = { 0xF0, 0x9F, 0x9A };
    assert(am_utf8_valid(s_nul, sizeof(s_nul)) && am_utf8_codepoints(s_nul, sizeof(s_nul)) == 4);
    assert(am_utf8_truncate_len(s_nul, sizeof(s_nul), 5) == 3 && am_utf8_truncate_len(s_nul, sizeof(s_nul), 7) == 7);
    assert(!am_utf8_valid(b1, 2) && !am_utf8_valid(b2, 3) && !am_utf8_valid(b3, 3));

    uint8_t digest[32], buf[16], abuf[64];
    const uint8_t exp_sha[32] = { 0xba,0x78,0x16,0xbf,0x8f,0x01,0xcf,0xea,0x41,0x41,0x40,0xde,0x5d,0xae,0x22,0x23,
                                  0xb0,0x03,0x61,0xa3,0x96,0x17,0x7a,0x9c,0xb4,0x10,0xff,0x61,0xf2,0x00,0x15,0xad };
    const uint8_t exp_hmac[32] = { 0x5b,0xdc,0xc1,0x46,0xbf,0x60,0x75,0x4e,0x6a,0x04,0x24,0x26,0x08,0x95,0x75,0xc7,
                                   0x5a,0x00,0x3f,0x08,0x9d,0x27,0x39,0x83,0x9d,0xec,0x58,0xb9,0x64,0xec,0x38,0x43 };
    am_sha256((const uint8_t *)"abc", 3, digest); assert(am_ct_memeq(digest, exp_sha, 32));
    am_hmac_sha256((const uint8_t *)"Jefe", 4, (const uint8_t *)"what do ya want for nothing?", 28, digest);
    assert(am_ct_memeq(digest, exp_hmac, 32));

    int64_t s_phys = am_lazy_phys_surface_q4(16);
    assert(s_phys == INT64_C(67108864) && am_lazy_max_rows(16, 16) == 256 && am_lazy_max_rows(128, 65536) == 64);
    assert(am_lazy_max_rows(0, 16) == 0 && am_lazy_max_rows(16, 0) == 0 && am_lazy_max_rows(-16, 16) == 0);
    assert(am_lazy_worst_vis_rows(1000, 0, 16) == 0 && am_lazy_worst_vis_rows(1000, 100, 0) == 0 &&
           am_lazy_worst_vis_rows(1000, 100, -16) == 0 && am_lazy_worst_vis_rows(257, 512 * 16, 2 * 16) == 257);
    assert(am_lazy_is_viewport_covered(INT64_C(1) << 27, INT64_C(16) << 24, 0, 0, s_phys, 0, 0));
    assert(!am_lazy_is_viewport_covered(1600, 1600, 160, 0, s_phys, 0, 160) &&
           am_lazy_is_viewport_covered(0, 1600, 160, 0, s_phys, 0, 160));

    am_wr_u32(buf, AM_MAGIC_AMBP);
    assert(buf[0] == 'A' && buf[1] == 'M' && buf[2] == 'B' && buf[3] == 'P' && am_rd_u32(buf) == AM_MAGIC_AMBP);
    am_wr_i64(buf, AM_I_MOB_MIN); assert(am_rd_i64(buf) == AM_I_MOB_MIN);
    uint32_t w = am_bc_enc_call(AM_OP_CALL, 63, 12, 4095);
    assert(am_bc_op(w) == AM_OP_CALL && am_bc_call_dst(w) == 63 && am_bc_call_base(w) == 12 && am_bc_call_fn(w) == 4095);

    AmArena bad_base = { NULL, sizeof(abuf), 0, AM_ARENA_FRAME };
    AmArena bad_used = { abuf, sizeof(abuf), sizeof(abuf) + 8U, AM_ARENA_FRAME };
    AmArena ok_ar = { abuf, sizeof(abuf), 0, AM_ARENA_FRAME };
    AmArena *bad_ars[3] = { NULL, &bad_base, &bad_used };
    for (int i = 0; i < 3; ++i)
        assert(!am_arena_alloc_raw(bad_ars[i], 8) && !am_arena_alloc_obj(bad_ars[i], AM_TAG_STR, 8) &&
               !am_arena_alloc_obj_uninit(bad_ars[i], AM_TAG_STR, 8));
    assert(!am_arena_alloc_obj(&ok_ar, AM_TAG_STR, UINT32_MAX) && !am_arena_alloc_obj(&ok_ar, AM_TAG_STR, 0xFFFFFFF9U) &&
           !am_arena_alloc_obj_uninit(&ok_ar, AM_TAG_STR, UINT32_MAX) && !am_arena_alloc_obj_uninit(&ok_ar, AM_TAG_STR, 0xFFFFFFF9U) &&
           ok_ar.used == 0U);
}

static void test_profiles_and_ui_v1(void) {
    assert(AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 &&
           AM_ERR_CANCELLED == -30 && AM_ERR_UNAVAILABLE == -31 && AM_VIEW_NATIVE == 12 &&
           AM_VIEW_KIND_COUNT == 12 && AM_VIEW_KIND_COUNT_UI == 13 && AM_SHEET_TOP_MARGIN_Q4 == 864 &&
           AM_PROP_SCALE_Q8 == 23 && am_prop_i32_default(AM_PROP_SCALE_Q8) == 256 && AM_PROP_SHEET_DETENT == 29 &&
           AM_PROP_NATIVE_KIND == 108 && AM_PROP_NATIVE_CONFIG == 109 && AM_EV_PINCH == 15 && AM_EV_PAN == 16 &&
           AM_EV_DOUBLE_TAP == 17 && AM_EV_NATIVE_EVENT == 18 && AM_EFF_NATIVE == 6 && AM_CAP_NATIVE == 0x20U);
    assert(am_profile_valid(0) && am_profile_valid(1) && am_profile_valid(2) && !am_profile_valid(3));
    assert(am_profile_view_count(0) == 12 && am_profile_view_count(1) == 12 && am_profile_view_count(2) == 13);
    assert(!am_profile_view_admitted(0, AM_VIEW_NATIVE) && !am_profile_view_admitted(1, AM_VIEW_NATIVE) && am_profile_view_admitted(2, AM_VIEW_NATIVE));
    assert(am_profile_prop_i32_admitted(0, 17) && !am_profile_prop_i32_admitted(0, 18) &&
           am_profile_prop_i32_admitted(1, 22) && !am_profile_prop_i32_admitted(1, 23) &&
           am_profile_prop_i32_admitted(2, 30) && am_profile_prop_i32_admitted(2, 31) &&
           am_profile_prop_i32_admitted(2, 32) && !am_profile_prop_i32_admitted(2, 33));
    assert(!am_profile_prop_i32_admitted(0, AM_PROP_INPUT_TYPE) && !am_profile_prop_i32_admitted(1, AM_PROP_INPUT_TYPE) &&
           !am_profile_prop_i32_admitted(0, AM_PROP_FOCUSED) && !am_profile_prop_i32_admitted(1, AM_PROP_FOCUSED));
    assert(am_prop_i32_default(AM_PROP_INPUT_TYPE) == 0 && am_prop_i32_default(AM_PROP_RETURN_KEY) == 0 &&
           am_prop_i32_default(AM_PROP_FOCUSED) == 0 && !am_prop_i32_valid(33, 0));
    assert(am_profile_prop_str_admitted(0, 105) && !am_profile_prop_str_admitted(0, 106) &&
           am_profile_prop_str_admitted(1, 107) && !am_profile_prop_str_admitted(1, 108) &&
           am_profile_prop_str_admitted(2, 109) && !am_profile_prop_str_admitted(2, 110));

    for (uint32_t prof = 0; prof <= 2; ++prof)
        assert(!am_profile_event_admitted(prof, 10) && !am_profile_event_bindable(prof, AM_VIEW_BOX, 10));
    assert(am_profile_event_admitted(0, 9) && !am_profile_event_admitted(0, 11) &&
           am_profile_event_admitted(1, 14) && !am_profile_event_admitted(1, 15) &&
           am_profile_event_admitted(2, 19) && !am_profile_event_admitted(2, 20));
    assert(!am_profile_event_admitted(0, AM_EV_LIFECYCLE) && !am_profile_event_admitted(1, AM_EV_LIFECYCLE) &&
           !am_profile_event_bindable(2, AM_VIEW_BOX, AM_EV_LIFECYCLE) && !am_profile_event_bindable(2, AM_VIEW_NATIVE, AM_EV_LIFECYCLE));
    assert(!am_profile_event_bindable(2, AM_VIEW_BOX, AM_EV_NATIVE_EVENT) && am_profile_event_bindable(2, AM_VIEW_NATIVE, AM_EV_NATIVE_EVENT) &&
           am_profile_event_bindable(2, AM_VIEW_IMAGE, AM_EV_PINCH) && !am_profile_event_bindable(1, AM_VIEW_IMAGE, AM_EV_PINCH));
    assert(!am_profile_effect_admitted(0, AM_EFF_NATIVE) && !am_profile_effect_admitted(1, AM_EFF_NATIVE) && am_profile_effect_admitted(2, AM_EFF_NATIVE));
    assert(am_profile_cap_mask(0) == 0x1FU && am_profile_cap_mask(1) == 0x1FU && am_profile_cap_mask(2) == 0x3FU);

    static const struct { uint16_t id; int32_t lo, hi; } k_rng[] = {
        { AM_PROP_INPUT_TYPE, 0, 4 }, { AM_PROP_RETURN_KEY, 0, 4 }, { AM_PROP_FOCUSED, 0, 1 },
        { AM_PROP_SCALE_Q8, 16, 4096 }, { AM_PROP_ROTATE_Q4, -5760, 5760 },
        { AM_PROP_ANIM_DURATION_MS, 0, 10000 }, { AM_PROP_ANIM_CURVE, 0, 3 }, { AM_PROP_SHEET_DETENT, 0, 2 },
    };
    for (size_t i = 0; i < sizeof(k_rng) / sizeof(k_rng[0]); ++i)
        assert(!am_prop_i32_valid(k_rng[i].id, k_rng[i].lo - 1) && am_prop_i32_valid(k_rng[i].id, k_rng[i].lo) &&
               am_prop_i32_valid(k_rng[i].id, k_rng[i].hi) && !am_prop_i32_valid(k_rng[i].id, k_rng[i].hi + 1));
}

int main(int argc, char **argv) {
    if (argc > 1 && strcmp(argv[1], "--dump-ids") == 0) {
        static const struct { const char *k; int64_t v; int u; } k_ids[] = {
            { "AM_OK", AM_OK, 0 }, { "AM_ERR_RELOAD_SEQ", AM_ERR_RELOAD_SEQ, 0 },
            { "AM_I_MOB_MIN", AM_I_MOB_MIN, 0 }, { "AM_I_MOB_MAX", AM_I_MOB_MAX, 0 },
            { "AM_MAGIC_AMBP", AM_MAGIC_AMBP, 1 }, { "AM_MAGIC_AMEV", AM_MAGIC_AMEV, 1 },
            { "AM_MAGIC_AMEF", AM_MAGIC_AMEF, 1 }, { "AM_MAGIC_AMMQ", AM_MAGIC_AMMQ, 1 },
            { "AM_MAGIC_AMMR", AM_MAGIC_AMMR, 1 }, { "AM_MAGIC_AMST", AM_MAGIC_AMST, 1 },
            { "AM_MAGIC_AMBC", AM_MAGIC_AMBC, 1 }, { "AM_AMBP_HDR_SIZE", AM_AMBP_HDR_SIZE, 1 },
            { "AM_AMEV_REC_HDR_SIZE", AM_AMEV_REC_HDR_SIZE, 1 }, { "AM_AMMQ_HDR_SIZE", AM_AMMQ_HDR_SIZE, 1 },
            { "AM_AMBC_HDR_SIZE", AM_AMBC_HDR_SIZE, 1 }, { "AM_BP_SCROLL_RESTORE", AM_BP_SCROLL_RESTORE, 0 },
            { "AM_PROP_SCROLL_CONTENT_H", AM_PROP_SCROLL_CONTENT_H, 0 }, { "AM_PROP_TEST_ID", AM_PROP_TEST_ID, 0 },
            { "AM_OP_COUNT", AM_OP_COUNT, 0 }, { "AM_MAX_PRESENT_DEPTH", AM_MAX_PRESENT_DEPTH, 1 },
        };
        for (size_t i = 0; i < sizeof(k_ids) / sizeof(k_ids[0]); ++i) {
            if (k_ids[i].u) printf("%s=%u\n", k_ids[i].k, (unsigned)k_ids[i].v);
            else printf("%s=%lld\n", k_ids[i].k, (long long)k_ids[i].v);
        }
        return 0;
    }
    test_i_mob_and_amval();
    test_utf8_crypto_lazy_wire();
    test_profiles_and_ui_v1();
    printf("[PASS] Phase 0 C11 contracts, I_MOB math, AmVal, UTF-8, SHA-256/HMAC, LazyList math, UI_V1 profiles\n");
    return 0;
}
