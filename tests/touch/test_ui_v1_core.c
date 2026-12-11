/*
 * tests/touch/test_ui_v1_core.c -- Slice M1 AM_PROFILE_UI_V1 Core Acceptance Suite
 *
 * Verifies ALIEN-UI-DESIGN §2, §3.1, §9.2:
 *   1. Profile admission at all boundaries (unknown profile, AM_CAP_NATIVE verify/register).
 *   2. Exact hex AMEV wire vectors from golden_ui_v1_vectors.json (including hole 10,
 *      negative pinch focal, pan vel_packed, native_event empty str -> "" not AM_NIL,
 *      native_event arg0 > INT32_MAX rejected).
 *   3. Exact AM_EFF_NATIVE framing vectors (all 8 golden cases) + tracked pending_async
 *      round-trip with AM_EV_EFFECT_RESULT.
 *   4. AM_VIEW_NATIVE leafness, non-LazyList, mandatory valid NATIVE_KIND, (0,0) intrinsic
 *      size (0 AMMQ), immutable NATIVE_KIND DESTROY+CREATE on kind swap, bindability
 *      restriction (AM_EV_NATIVE_EVENT on AM_VIEW_NATIVE only), silent per-event drop
 *      returning AM_STATUS_PATCH_PENDING (2).
 *   5. AM_PRES_SHEET logical height = max(0, vp.h - safe_top - AM_SHEET_TOP_MARGIN_Q4).
 *   6. Two independent pre-commit capacity guards (§3.1): unconditional 8,193 B aggregate
 *      NATIVE_CONFIG rejection on AM_SLAB_WIDGET (even though reset < 32 KiB), exact 8,192 B
 *      acceptance, and FULL_RESET patch_buf_bytes overflow -> AM_ERR_OOM pre-commit.
 *   7. The writer-derived FULL_RESET bound covers AM_BP_SCROLL_RESTORE: a reset exactly one
 *      byte over patch_buf_bytes is AM_ERR_OOM (never AM_ERR_FRAME_LIMIT) with 1..12 scroll
 *      views, bound boxes and a titled sheet, and an exact fit still commits.
 *   8. The count_only AMBP writer measures exact op and byte totals past an overflow, so the
 *      §3.1 guard keeps a reset over AM_MAX_PATCH_OPS at AM_ERR_FRAME_LIMIT; a buffer writer
 *      still stops at its first overflow.
 */
#define _POSIX_C_SOURCE 200809L
#include "am_runtime.h"
#include "am_aot_rt.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "[FAIL] test_ui_v1_core: %s\n", msg);
        exit(1);
    }
}

static size_t hex_to_bytes(const char *hex, uint8_t *out, size_t cap) {
    size_t n = strlen(hex);
    need((n & 1U) == 0U && n / 2U <= cap, "hex len");
    for (size_t i = 0; i < n; i += 2U) {
        char a = hex[i], b = hex[i + 1U];
        uint8_t hi = (uint8_t)(a >= 'a' ? a - 'a' + 10 : (a >= 'A' ? a - 'A' + 10 : a - '0'));
        uint8_t lo = (uint8_t)(b >= 'a' ? b - 'a' + 10 : (b >= 'A' ? b - 'A' + 10 : b - '0'));
        out[i / 2U] = (uint8_t)((hi << 4) | lo);
    }
    return n / 2U;
}

/* ========================================================================= */
/* 1. Exact AMEV Wire Vectors (golden_ui_v1_vectors.json)                    */
/* ========================================================================= */

static void check_amev_hex(const char *name, uint32_t profile, const char *rec_hex,
                           int expect_rc, AmEvRec *out_rec, const char *expect_str) {
    uint8_t rec[512];
    size_t rlen = hex_to_bytes(rec_hex, rec, sizeof(rec));
    uint8_t pkt[600];
    int h = am_amev_write_header(pkt, sizeof(pkt), 0U, 1U, 1U, 1U);
    need(h == (int)AM_AMEV_HDR_SIZE, "hdr");
    memcpy(pkt + h, rec, rlen);
    AmEvHdr hdr;
    AmEvRec got;
    memset(&got, 0, sizeof(got));
    int rc = am_amev_decode_profile(profile, pkt, (size_t)h + rlen, &hdr, &got, 1U);
    if (rc != expect_rc) {
        fprintf(stderr, "[FAIL] amev vector '%s': got rc=%d expected %d\n", name, rc, expect_rc);
        exit(1);
    }
    if (expect_str != NULL) {
        size_t el = strlen(expect_str);
        need(got.str_len == el && memcmp(got.str, expect_str, el) == 0, name);
    }
    if (out_rec != NULL) {
        got.str = NULL;
        *out_rec = got;
    }
}

static void test_golden_amev_vectors(void) {
    AmEvRec r;
    check_amev_hex("pinch_begin_negative_focal", AM_PROFILE_UI_V1,
        "0f000000070000000a000000e8030000000100000000000080ffffffc0ffffff010000000000000000000000",
        AM_OK, &r, NULL);
    need(r.kind == AM_EV_PINCH && r.arg0 == 256 && r.arg1_u == 4294967168U &&
         r.arg1 == -128 && r.arg2 == -64 && r.arg3_u == 1U && r.arg4_u == 0U, "pinch neg");

    check_amev_hex("pinch_synthetic_cancel", AM_PROFILE_UI_V1,
        "0f000000070000000a000000fc03000000010000000000000000000000000000020000000300000000000000",
        AM_OK, &r, NULL);
    need(r.kind == AM_EV_PINCH && r.arg0 == 256 && r.arg4_u == 3U, "pinch cancel");

    check_amev_hex("pinch_zero_scale_invalid", AM_PROFILE_UI_V1,
        "0f000000070000000a000000fc03000000000000000000000000000000000000010000000300000000000000",
        AM_ERR_INVALID, NULL, NULL);

    check_amev_hex("pan_end_negative_delta_and_vel", AM_PROFILE_UI_V1,
        "10000000070000000b0000001a04000010ffffffffffffffc20150fbb4000000010000000200000000000000",
        AM_OK, &r, NULL);
    need(r.kind == AM_EV_PAN && r.arg0 == -240 && r.arg1_u == 4216324546U &&
         r.arg2 == 180 && r.arg4_u == 2U, "pan end");
    int16_t vx = (int16_t)(uint16_t)(r.arg1_u >> 16);
    int16_t vy = (int16_t)(uint16_t)(r.arg1_u & 0xFFFFU);
    need(vx == -1200 && vy == 450, "pan vx/vy");

    check_amev_hex("double_tap_valid", AM_PROFILE_UI_V1,
        "11000000070000000c0000004c040000400600000000000000000000c0030000010000000000000000000000",
        AM_OK, &r, NULL);
    need(r.kind == AM_EV_DOUBLE_TAP && r.arg0 == 1600 && r.arg2 == 960, "double tap");

    check_amev_hex("native_event_empty_str", AM_PROFILE_UI_V1,
        "12000000090000000d000000b0040000d6ffffffffffffff07000000f7ffffff010000000000000000000000",
        AM_OK, &r, "");
    need(r.kind == AM_EV_NATIVE_EVENT && r.arg0 == -42 && r.arg1_u == 7U &&
         r.arg2 == -9 && r.str_len == 0U, "native empty str");

    check_amev_hex("native_event_json_payload", AM_PROFILE_UI_V1,
        "12001300090000000d000000b5040000010000000000000000000000000000000100000000000000000000007b22626f6f6b6d61726b6564223a747275657d",
        AM_OK, &r, "{\"bookmarked\":true}");

    check_amev_hex("hole_10_permanently_rejected_ui_v1", AM_PROFILE_UI_V1,
        "0a000000070000000a000000ba04000000000000000000000000000000000000010000000000000000000000",
        AM_ERR_INVALID, NULL, NULL);
    check_amev_hex("hole_10_legacy", AM_PROFILE_LEGACY_V1,
        "0a000000070000000a000000ba04000000000000000000000000000000000000010000000000000000000000",
        AM_ERR_INVALID, NULL, NULL);
    check_amev_hex("hole_10_wave3", AM_PROFILE_WAVE3_V1,
        "0a000000070000000a000000ba04000000000000000000000000000000000000010000000000000000000000",
        AM_ERR_INVALID, NULL, NULL);
    check_amev_hex("pinch_rejected_in_wave3_profile", AM_PROFILE_WAVE3_V1,
        "0f000000070000000a000000bf04000000010000000000000000000000000000010000000000000000000000",
        AM_ERR_INVALID, NULL, NULL);
    check_amev_hex("native_event_arg0_out_of_i32_rejected", AM_PROFILE_UI_V1,
        "12000000090000000d000000c404000000000080000000000000000000000000010000000000000000000000",
        AM_ERR_INVALID, NULL, NULL);

    puts("[PASS] All 10 golden_ui_v1_vectors.json AMEV wire vectors + permanent hole 10");
}

/* A header event_count the buffer cannot hold is AM_ERR_INVALID before any record is
 * examined, even when the one present record carries invalid UTF-8; the pure Alien
 * decoder pins the same vector (test_ui_v1_dsl.aln check-amev-overcount). */
static void test_amev_overcount_precedence(void) {
    uint8_t pkt[128];
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_NATIVE_EVENT;
    r.target_node_id = 9U;
    r.handler_id = 13U;
    r.timestamp_ms = 1U;
    r.arg0 = 7;
    r.arg3 = 1;
    r.str = (const uint8_t *)"\xff\xfe";
    r.str_len = 2U;
    int h = am_amev_write_header(pkt, sizeof(pkt), 0U, 1U, 1U, 2U);
    int b = am_amev_write_record(pkt + h, sizeof(pkt) - (size_t)h, &r);
    need(h > 0 && b > 0, "overcount vector");
    AmEvHdr hdr;
    AmEvRec recs[2];
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, pkt, (size_t)(h + b), &hdr, recs, 2U) == AM_ERR_INVALID,
         "overcounted AMEV batch is INVALID before UTF-8");
    am_wr_u32(pkt + 16, 1U);
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, pkt, (size_t)(h + b), &hdr, recs, 2U) == AM_ERR_UTF8,
         "exact-count batch reports the record's UTF-8 error");
    puts("[PASS] AMEV over-count precedence: INVALID before record UTF-8 (matches pure Alien decoder)");
}

/* §3.1 guard 2 classifies the count_only FULL_RESET totals: the writer keeps counting past an overflow, so
 * w.ops <= AM_MAX_PATCH_OPS really means the reset fits the op limit and a reset over it stays
 * AM_ERR_FRAME_LIMIT even when its bytes overflow too (pure run-reconcile-pass rule). A buffer writer still
 * stops at the first overflow and never writes past its capacity. */
static void test_count_only_exact_totals(void) {
    AmPw w;
    am_pw_begin(&w, NULL, 64U, true);
    for (uint32_t i = 0; i <= AM_MAX_PATCH_OPS; ++i) am_pw_create(&w, i + 1U, AM_VIEW_BOX);
    need(w.overflow, "count_only overflow is flagged");
    need(w.ops == AM_MAX_PATCH_OPS + 1U, "count_only counts every op past the byte and op overflows");
    need(w.len == AM_AMBP_HDR_SIZE + 6U * (AM_MAX_PATCH_OPS + 1U), "count_only measures every byte past an overflow");
    am_pw_begin(&w, NULL, 1U << 22, true);
    for (uint32_t i = 0; i < AM_MAX_PATCH_OPS; ++i) am_pw_create(&w, i + 1U, AM_VIEW_BOX);
    need(!w.overflow && w.ops == AM_MAX_PATCH_OPS, "exactly AM_MAX_PATCH_OPS ops fit");
    am_pw_create(&w, 1U, AM_VIEW_BOX);
    need(w.overflow && w.ops == AM_MAX_PATCH_OPS + 1U, "op AM_MAX_PATCH_OPS + 1 overflows");
    uint8_t buf[64];
    am_pw_begin(&w, buf, sizeof(buf), false);
    for (uint32_t i = 0; i < 16U; ++i) am_pw_create(&w, i + 1U, AM_VIEW_BOX);
    need(w.overflow && w.len <= sizeof(buf) && w.ops == (sizeof(buf) - AM_AMBP_HDR_SIZE) / 6U,
         "buffer writer stops at its first overflow");
    puts("[PASS] count_only AMBP writer measures exact FULL_RESET op/byte totals past an overflow");
}

/* ========================================================================= */
/* 2. Exact AM_EFF_NATIVE Framing Vectors (golden_ui_v1_vectors.json)        */
/* ========================================================================= */

static void test_golden_eff_native_framing(void) {
    const char *v1 = "native.share\n{\"text\":\"hi\"}";
    need(am_eff_native_validate_payload((const uint8_t *)v1, (uint32_t)strlen(v1)) == AM_OK, "valid_share");
    const char *v2 = "native.clipboard\n{\"text\":\"a\\nb\"}\n";
    need(am_eff_native_validate_payload((const uint8_t *)v2, (uint32_t)strlen(v2)) == AM_OK, "valid_multiline");
    const char *v3 = "native.share";
    need(am_eff_native_validate_payload((const uint8_t *)v3, (uint32_t)strlen(v3)) == AM_ERR_INVALID, "missing_lf");
    const char *v4 = "\n{}";
    need(am_eff_native_validate_payload((const uint8_t *)v4, (uint32_t)strlen(v4)) == AM_ERR_INVALID, "empty_svc");
    const char *v5 = "Native.Share\n{}";
    need(am_eff_native_validate_payload((const uint8_t *)v5, (uint32_t)strlen(v5)) == AM_ERR_INVALID, "upper_svc");
    char svc65[70];
    memset(svc65, 'a', 65);
    svc65[65] = '\n'; svc65[66] = '{'; svc65[67] = '}'; svc65[68] = '\0';
    need(am_eff_native_validate_payload((const uint8_t *)svc65, 68U) == AM_ERR_INVALID, "svc_65");

    uint8_t big8193[8200];
    big8193[0] = 'a'; big8193[1] = '\n';
    memset(big8193 + 2, 'x', 8193);
    need(am_eff_native_validate_payload(big8193, 2U + 8192U) == AM_OK, "body_8192_ok");
    need(am_eff_native_validate_payload(big8193, 2U + 8193U) == AM_ERR_INVALID, "body_8193_reject");

    const uint8_t nul_body[] = "native.clipboard\n{\"text\":\"a\0b\"}";
    need(am_eff_native_validate_payload(nul_body, (uint32_t)(sizeof(nul_body) - 1U)) == AM_ERR_INVALID, "body_nul");

    puts("[PASS] All 8 golden_ui_v1_vectors.json AM_EFF_NATIVE framing vectors");
}

/* ========================================================================= */
/* 3. Live AOT UI_V1 Harness: AM_VIEW_NATIVE, Sheet, Guards, Events, Effects */
/* ========================================================================= */

/* Minimal AMSD v1 descriptor: 1 single i59 state! */
static const uint8_t g_i59_schema[] = {
    1, 0, 0, 0, /* magic/ver? Wait: compute via real AMSD v1 layout */
};
/* Actually build a valid AMSD v1 descriptor dynamically:
 * am_codec.c: type_count(u16)=0, root_texpr = SD_I59 (2) -> 3 bytes! */
static const uint8_t g_schema_i59[3] = { 0, 0, 2 };

typedef struct {
    int mode;
    int scrolls;      /* mode 8: AM_VIEW_SCROLL_VIEW count */
    uint32_t pad;     /* mode 8: total AM_PROP_TEST_ID padding bytes */
    int prop_id;      /* mode 9/10: Wave 26D prop under test */
    int prop_val;     /* mode 9/10: Wave 26D scalar value */
    int focused_val;  /* mode 9: 0=default/unset, 1=int(1), 2=AM_TRUE */
    int last_ev_kind;
    int last_f7_is_empty_str;
    int last_ev_arg0;
    int update_calls;
} TestDriver;

static TestDriver g_drv;

static AmVal mk_style_wh(AmExecCtx *ctx, int64_t w, int64_t h, int *err) {
    AmVal s[17];
    s[0] = am_val_from_i59(w); s[1] = am_val_from_i59(h);
    s[2] = am_val_from_i59(0); s[3] = am_val_from_i59(AM_Q4_COORD_MAX);
    s[4] = am_val_from_i59(0); s[5] = am_val_from_i59(AM_Q4_COORD_MAX);
    for (int i = 6; i <= 10; ++i) s[i] = am_val_from_i59(0);
    s[11] = am_val_from_i59(0); s[12] = am_val_from_i59(1);
    s[13] = am_val_from_i59(-1); s[14] = am_val_from_i59(3);
    s[15] = am_val_from_i59(0); s[16] = am_val_from_i59(255);
    return am_rt_mk_vec(ctx, s, 17, err);
}

static int fn_init(AmExecCtx *ctx, AmVal *out_state) {
    (void)ctx;
    *out_state = am_val_from_i59(0);
    return AM_OK;
}

static int fn_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out_pair) {
    int err = 0;
    int64_t st = 0;
    am_val_get_i64(state, &st);
    uint32_t tag = am_rt_struct_tag_of(ctx, ev, &err);
    int evk = (int)(tag & 0xFFFFU);
    int64_t a0 = 0;
    am_val_get_i64(am_rt_struct_get(ctx, ev, 2, &err), &a0);
    AmVal f7 = am_rt_struct_get(ctx, ev, 7, &err);
    const uint8_t *fs = NULL;
    uint32_t fl = 0;
    g_drv.last_ev_kind = evk;
    g_drv.last_ev_arg0 = (int)a0;
    g_drv.last_f7_is_empty_str = (am_val_get_str(ctx, f7, &fs, &fl) && fl == 0U) ? 1 : 0;
    g_drv.update_calls += 1;

    AmVal effs = AM_NIL;
    if (evk == AM_EV_NATIVE_EVENT && a0 == 77) {
        const char *pl = "native.share\n{\"text\":\"Mars\"}";
        AmVal ps = am_rt_mk_str(ctx, (const uint8_t *)pl, (uint32_t)strlen(pl), &err);
        AmVal ef = am_rt_mk_effect(ctx, AM_EFF_NATIVE, ps, &err);
        if (err != 0) return err;
        effs = am_rt_mk_pair(ctx, ef, AM_NIL, &err);
    } else if (evk == AM_EV_TAP && a0 == 99) {
        /* Switch state 0 -> 1 to trigger NATIVE_KIND swap */
        st = 1;
    } else if (evk == AM_EV_EFFECT_RESULT) {
        st = 42;
    }
    *out_pair = am_rt_mk_pair(ctx, am_val_from_i59(st), effs, &err);
    return err;
}

static int fn_view(AmExecCtx *ctx, AmVal state, AmVal *out_vnode) {
    int err = 0;
    int64_t st = 0;
    am_val_get_i64(state, &st);
    AmVal st_root = mk_style_wh(ctx, -1, -1, &err);
    AmVal st_card = mk_style_wh(ctx, 3200, 1600, &err);

    if (g_drv.mode == 0) {
        /* Valid AM_VIEW_NATIVE with immutable kind (swaps on st==1) + scale/translate/rotate + sheet */
        const char *kind_s = (st == 1) ? "alienpic.alt_card" : "alienpic.world_card";
        const char *cfg_s  = "{\"world\":\"mars\"}";
        AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_KIND),
                                 am_rt_mk_str(ctx, (const uint8_t *)kind_s, (uint32_t)strlen(kind_s), &err), &err);
        AmVal p2 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_CONFIG),
                                 am_rt_mk_str(ctx, (const uint8_t *)cfg_s, (uint32_t)strlen(cfg_s), &err), &err);
        AmVal p3 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_SCALE_Q8), am_val_from_i59(512), &err);
        AmVal p4 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_ROTATE_Q4), am_val_from_i59(480), &err);
        AmVal ps_arr[4] = {p1, p2, p3, p4};
        AmVal b1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_NATIVE_EVENT), am_val_from_i59(13), &err);
        AmVal b2 = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_PINCH), am_val_from_i59(14), &err);
        AmVal bs_arr[2] = {b1, b2};
        AmVal na[7] = {
            am_val_from_i59(AM_VIEW_NATIVE), am_val_from_i59(7),
            am_rt_mk_vec(ctx, ps_arr, 4, &err),
            am_rt_mk_vec(ctx, bs_arr, 2, &err),
            AM_NIL, st_card, AM_NIL
        };
        AmVal nat = am_rt_mk_vnode(ctx, na, 7, &err);
        if (err != 0) return err;

        AmVal tb = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_TAP), am_val_from_i59(5), &err);
        AmVal root_kids[1] = {nat};
        AmVal ra[7] = {
            am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1),
            AM_NIL, am_rt_mk_vec(ctx, &tb, 1, &err),
            am_rt_mk_vec(ctx, root_kids, 1, &err), st_root, AM_NIL
        };
        AmVal root = am_rt_mk_vnode(ctx, ra, 7, &err);
        if (err != 0) return err;

        /* Presentation sheet root with AM_PROP_SHEET_DETENT = 2 */
        AmVal sd = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_SHEET_DETENT),
                                 am_val_from_i59(AM_SHEET_DETENT_MEDIUM_AND_LARGE), &err);
        AmVal sha[7] = {
            am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(99),
            am_rt_mk_vec(ctx, &sd, 1, &err), AM_NIL, AM_NIL, st_root, AM_NIL
        };
        AmVal sheet_root = am_rt_mk_vnode(ctx, sha, 7, &err);
        if (err != 0) return err;

        AmVal se[4] = {
            am_val_from_i59(10), am_val_from_i59(AM_PRES_SHEET),
            am_rt_mk_str(ctx, (const uint8_t *)"Detail", 6, &err), sheet_root
        };
        AmVal tree_vec[2] = { root, am_rt_mk_vec(ctx, se, 4, &err) };
        *out_vnode = am_rt_mk_vec(ctx, tree_vec, 2, &err);
        return err;
    }

    if (g_drv.mode == 1) {
        /* Invalid: AM_VIEW_NATIVE with children -> AM_ERR_INVALID */
        AmVal child_a[7] = { am_val_from_i59(AM_VIEW_SPACER), am_val_from_i59(2),
                             AM_NIL, AM_NIL, AM_NIL, st_card, AM_NIL };
        AmVal ch = am_rt_mk_vnode(ctx, child_a, 7, &err);
        AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_KIND),
                                 am_rt_mk_str(ctx, (const uint8_t *)"ok.kind", 7, &err), &err);
        AmVal na[7] = { am_val_from_i59(AM_VIEW_NATIVE), am_val_from_i59(1),
                        am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL,
                        am_rt_mk_vec(ctx, &ch, 1, &err), st_card, AM_NIL };
        *out_vnode = am_rt_mk_vnode(ctx, na, 7, &err);
        return err;
    }

    if (g_drv.mode == 2) {
        /* Invalid: AM_VIEW_NATIVE missing NATIVE_KIND -> AM_ERR_INVALID */
        AmVal na[7] = { am_val_from_i59(AM_VIEW_NATIVE), am_val_from_i59(1),
                        AM_NIL, AM_NIL, AM_NIL, st_card, AM_NIL };
        *out_vnode = am_rt_mk_vnode(ctx, na, 7, &err);
        return err;
    }

    if (g_drv.mode == 3) {
        /* Invalid: AM_EV_NATIVE_EVENT bound on AM_VIEW_BOX -> AM_ERR_INVALID */
        AmVal b = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_NATIVE_EVENT), am_val_from_i59(1), &err);
        AmVal ba[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1),
                        AM_NIL, am_rt_mk_vec(ctx, &b, 1, &err), AM_NIL, st_root, AM_NIL };
        *out_vnode = am_rt_mk_vnode(ctx, ba, 7, &err);
        return err;
    }

    if (g_drv.mode == 4 || g_drv.mode == 5) {
        /* Aggregate NATIVE_CONFIG guard on AM_SLAB_WIDGET:
         * mode 4: 4096 + 4096 = 8,192 B (EXACT FIT -> AM_OK)
         * mode 5: 4096 + 4097 = 8,193 B (UNCONDITIONAL AM_ERR_OOM even though reset < 32 KiB!) */
        uint32_t l1 = 4096U, l2 = (g_drv.mode == 4) ? 4096U : 4097U;
        uint8_t buf[4100];
        memset(buf, 'x', sizeof(buf));
        AmVal kids[2];
        for (int i = 0; i < 2; ++i) {
            uint32_t bl = (i == 0) ? l1 : l2;
            AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_KIND),
                                     am_rt_mk_str(ctx, (const uint8_t *)"k.a", 3, &err), &err);
            AmVal p2 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_CONFIG),
                                     am_rt_mk_str(ctx, buf, bl, &err), &err);
            AmVal ps[2] = {p1, p2};
            AmVal na[7] = { am_val_from_i59(AM_VIEW_NATIVE), am_val_from_i59(10 + i),
                            am_rt_mk_vec(ctx, ps, 2, &err), AM_NIL, AM_NIL, st_card, AM_NIL };
            kids[i] = am_rt_mk_vnode(ctx, na, 7, &err);
            if (err != 0) return err;
        }
        AmVal ra[7] = { am_val_from_i59(AM_VIEW_VSTACK), am_val_from_i59(1),
                        AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, 2, &err), st_root, AM_NIL };
        *out_vnode = am_rt_mk_vnode(ctx, ra, 7, &err);
        return err;
    }

    if (g_drv.mode == 6) {
        /* FULL_RESET patch_buf_bytes overflow on AM_SLAB_WIDGET (32 KiB patch buf):
         * 16 nodes each with a 2500-byte AM_PROP_TEST_ID (~40 KiB serialized FULL_RESET > 32 KiB) -> AM_ERR_OOM */
        uint8_t buf[2500];
        memset(buf, 'z', sizeof(buf));
        AmVal kids[16];
        for (int i = 0; i < 16; ++i) {
            AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_TEST_ID),
                                     am_rt_mk_str(ctx, buf, sizeof(buf), &err), &err);
            AmVal na[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(100 + i),
                            am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL, AM_NIL, st_card, AM_NIL };
            kids[i] = am_rt_mk_vnode(ctx, na, 7, &err);
            if (err != 0) return err;
        }
        AmVal ra[7] = { am_val_from_i59(AM_VIEW_VSTACK), am_val_from_i59(1),
                        AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, 16, &err), st_root, AM_NIL };
        *out_vnode = am_rt_mk_vnode(ctx, ra, 7, &err);
        return err;
    }

    if (g_drv.mode == 8) {
        /* FULL_RESET sizing tree: scroll views (17 B SCROLL_RESTORE each, plus the injected
         * SCROLL_CONTENT_H), four padded and bound boxes, and a titled sheet. */
        static uint8_t pad[4096];
        memset(pad, 'p', sizeof(pad));
        AmVal kids[20];
        uint32_t n = 0;
        for (int i = 0; i < g_drv.scrolls; ++i) {
            AmVal sa[7] = { am_val_from_i59(AM_VIEW_SCROLL_VIEW), am_val_from_i59(100 + i),
                            AM_NIL, AM_NIL, AM_NIL, st_card, AM_NIL };
            kids[n++] = am_rt_mk_vnode(ctx, sa, 7, &err);
            if (err != 0) return err;
        }
        for (uint32_t i = 0; i < 4U; ++i) {
            uint32_t len = g_drv.pad / 4U + (i == 0U ? g_drv.pad % 4U : 0U);
            AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_TEST_ID),
                                     am_rt_mk_str(ctx, pad, len, &err), &err);
            AmVal tb = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_PINCH), am_val_from_i59(40 + (int64_t)i), &err);
            AmVal ba[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(200 + (int64_t)i),
                            am_rt_mk_vec(ctx, &p1, 1, &err), am_rt_mk_vec(ctx, &tb, 1, &err),
                            AM_NIL, st_card, AM_NIL };
            kids[n++] = am_rt_mk_vnode(ctx, ba, 7, &err);
            if (err != 0) return err;
        }
        AmVal ra[7] = { am_val_from_i59(AM_VIEW_VSTACK), am_val_from_i59(1),
                        AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, n, &err), st_root, AM_NIL };
        AmVal root = am_rt_mk_vnode(ctx, ra, 7, &err);
        if (err != 0) return err;
        AmVal sha[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(99),
                         AM_NIL, AM_NIL, AM_NIL, st_root, AM_NIL };
        AmVal se[4] = { am_val_from_i59(10), am_val_from_i59(AM_PRES_SHEET),
                        am_rt_mk_str(ctx, (const uint8_t *)"Sizing", 6, &err),
                        am_rt_mk_vnode(ctx, sha, 7, &err) };
        AmVal tree_vec[2] = { root, am_rt_mk_vec(ctx, se, 4, &err) };
        *out_vnode = am_rt_mk_vec(ctx, tree_vec, 2, &err);
        return err;
    }

    if (g_drv.mode == 7) {
        /* Invalid: AM_VIEW_NATIVE inside LAZY_LIST row -> AM_ERR_INVALID */
        AmVal lz[7] = {
            am_val_from_i59(42), am_val_from_i59(10), am_val_from_i59(640),
            am_val_from_i59(1), am_val_from_i59(2), am_val_from_i59(0), am_val_from_i59(0)
        };
        AmVal la[7] = { am_val_from_i59(AM_VIEW_LAZY_LIST), am_val_from_i59(5),
                        AM_NIL, AM_NIL, AM_NIL, st_root, am_rt_mk_vec(ctx, lz, 7, &err) };
        *out_vnode = am_rt_mk_vnode(ctx, la, 7, &err);
        return err;
    }

    if (g_drv.mode == 9) {
        /* Wave 26D props (30..32) end-to-end through am_rt_mk_vnode -> layout -> reconcile -> AMBP */
        AmVal foc = (g_drv.focused_val == 2) ? AM_TRUE
                  : (g_drv.focused_val == 1) ? am_val_from_i59(1)
                                             : AM_FALSE;
        AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_INPUT_TYPE),
                                 am_val_from_i59(AM_INPUT_EMAIL), &err);
        AmVal p2 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_RETURN_KEY),
                                 am_val_from_i59(AM_RETURN_SEND), &err);
        AmVal p3 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_FOCUSED), foc, &err);
        AmVal ps[3] = {p1, p2, p3};
        AmVal ba[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1),
                        am_rt_mk_vec(ctx, ps, 3, &err), AM_NIL, AM_NIL, st_root, AM_NIL };
        *out_vnode = am_rt_mk_vnode(ctx, ba, 7, &err);
        return err;
    }

    if (g_drv.mode == 10) {
        /* Single configurable i32 prop for positive/negative am_rt_mk_vnode profile admission tests */
        AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(g_drv.prop_id),
                                 am_val_from_i59(g_drv.prop_val), &err);
        AmVal ba[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1),
                        am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL, AM_NIL, st_root, AM_NIL };
        *out_vnode = am_rt_mk_vnode(ctx, ba, 7, &err);
        return err;
    }

    return AM_ERR_INVALID;
}

static int fn_render_row(AmExecCtx *ctx, AmVal state, int64_t lid, int64_t idx, AmVal *out_vnode) {
    (void)state; (void)lid;
    int err = 0;
    AmVal st = mk_style_wh(ctx, -1, 640, &err);
    AmVal p1 = am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_NATIVE_KIND),
                             am_rt_mk_str(ctx, (const uint8_t *)"row.native", 10, &err), &err);
    AmVal na[7] = { am_val_from_i59(AM_VIEW_NATIVE), am_val_from_i59(idx),
                    am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL, AM_NIL, st, AM_NIL };
    *out_vnode = am_rt_mk_vnode(ctx, na, 7, &err);
    return err;
}

static size_t enc_ev(uint8_t *buf, size_t cap, uint32_t vep, uint32_t fseq, const AmEvRec *r) {
    int h = am_amev_write_header(buf, cap, 0U, vep, fseq, 1U);
    need(h > 0, "amev hdr");
    int b = am_amev_write_record(buf + h, cap - (size_t)h, r);
    need(b > 0, "amev rec");
    return (size_t)h + (size_t)b;
}

/* Mount the mode-8 sizing tree on a UI_V1 instance whose patch buffer is cap bytes; returns the
 * am_app_step status and the committed-candidate patch length. */
static int reset_sizing_step(const AmAotVTable *vt, uint32_t cap, uint32_t *out_len) {
    AmSlabConfig cfg = AM_SLAB_WIDGET;
    cfg.frame_arena_bytes = 256U * 1024U;
    cfg.tree_snapshot_bytes = 256U * 1024U;
    cfg.layout_scratch_bytes = 256U * 1024U;
    cfg.patch_buf_bytes = cap;
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NATIVE, &cfg);
    need(app != NULL && am_app_register_aot(app, vt) == AM_OK, "sizing app");
    uint8_t evbuf[128];
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 32;
    r.arg1 = 390 * 16;
    r.arg2 = 844 * 16;
    r.aux_seq = 1U;
    size_t elen = enc_ev(evbuf, sizeof(evbuf), 0U, 0U, &r);
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    int rc = am_app_step(app, evbuf, elen, &pe, &me);
    *out_len = rc == AM_STATUS_PATCH_PENDING ? pe.patch_len : 0U;
    am_app_destroy(app);
    return rc;
}

/* §3.1 guard 2 must classify a FULL_RESET one byte over patch_buf_bytes as AM_ERR_OOM for every
 * tree shape; the bound once omitted SCROLL_RESTORE, so one scroll view yielded FRAME_LIMIT. */
static void test_reset_bound_covers_scroll_restore(const AmAotVTable *vt) {
    const uint32_t cap = 4096U;
    static const int counts[] = {1, 3, 12};
    for (size_t c = 0; c < sizeof(counts) / sizeof(counts[0]); ++c) {
        memset(&g_drv, 0, sizeof(g_drv));
        g_drv.mode = 8;
        g_drv.scrolls = counts[c];
        g_drv.pad = 4U;
        uint32_t len = 0;
        need(reset_sizing_step(vt, AM_PATCH_BUF_BYTES, &len) == AM_STATUS_PATCH_PENDING, "sizing base");
        need(len < cap, "sizing base fits");
        g_drv.pad += cap + 1U - len; /* one TEST_ID byte == one wire byte */
        need(reset_sizing_step(vt, AM_PATCH_BUF_BYTES, &len) == AM_STATUS_PATCH_PENDING &&
             len == cap + 1U, "sizing tree is exactly cap + 1 bytes");
        int rc = reset_sizing_step(vt, cap, &len);
        if (rc != AM_ERR_OOM) {
            fprintf(stderr, "[FAIL] FULL_RESET of %u B > %u B with %d scroll views: rc=%d, want AM_ERR_OOM\n",
                    cap + 1U, cap, counts[c], rc);
            exit(1);
        }
        g_drv.pad -= 1U;
        need(reset_sizing_step(vt, cap, &len) == AM_STATUS_PATCH_PENDING && len == cap,
             "exact-fit FULL_RESET still commits");
    }
    puts("[PASS] §3.1 FULL_RESET bound covers AM_BP_SCROLL_RESTORE: cap + 1 B -> AM_ERR_OOM, exact fit OK");
}

static void test_wave26d_vnode_and_lifecycle(const AmAotVTable *vt) {
    uint8_t evbuf[256];
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    AmEvHdr dh;
    AmEvRec dr[4];

    /* 1. Pre-first-mount AM_EV_LIFECYCLE rejected */
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NATIVE, &AM_SLAB_WIDGET);
    need(app != NULL && am_app_register_aot(app, vt) == AM_OK, "w26d ui_v1 app");
    {
        AmEvRec lc;
        memset(&lc, 0, sizeof(lc));
        lc.kind = AM_EV_LIFECYCLE;
        lc.arg0 = AM_LIFECYCLE_FOREGROUND;
        lc.arg3_u = app->committed_code_epoch;
        lc.arg3 = (int32_t)lc.arg3_u;
        size_t ll = enc_ev(evbuf, sizeof(evbuf), 0U, 0U, &lc);
        need(am_app_step(app, evbuf, ll, &pe, &me) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE rejected before first mount");
    }

    /* 2. Mount VNode carrying Wave 26D props 30..32 (INPUT_TYPE=1, RETURN_KEY=4, FOCUSED=AM_TRUE) */
    memset(&g_drv, 0, sizeof(g_drv));
    g_drv.mode = 9;
    g_drv.focused_val = 2; /* AM_TRUE -> 1 */
    AmEvRec vp;
    memset(&vp, 0, sizeof(vp));
    vp.kind = AM_EV_VIEWPORT;
    vp.arg0 = 32;
    vp.arg1 = 390 * 16;
    vp.arg2 = 844 * 16;
    vp.aux_seq = 1U;
    size_t elen = enc_ev(evbuf, sizeof(evbuf), 0U, 0U, &vp);
    int rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "Wave 26D props 30..32 mount via am_rt_mk_vnode");
    bool saw_in = false, saw_rk = false, saw_foc = false;
    size_t pos = AM_AMBP_HDR_SIZE;
    while (pos < pe.patch_len) {
        AmBpOp op;
        need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK,
             "w26d ambp decode");
        if (op.op == AM_BP_SET_PROP_I32) {
            if (op.prop_id == AM_PROP_INPUT_TYPE && op.i32 == AM_INPUT_EMAIL) saw_in = true;
            if (op.prop_id == AM_PROP_RETURN_KEY && op.i32 == AM_RETURN_SEND) saw_rk = true;
            if (op.prop_id == AM_PROP_FOCUSED && op.i32 == 1) saw_foc = true;
        }
    }
    need(saw_in && saw_rk && saw_foc, "Wave 26D props 30..32 emitted in AMBP");
    need(am_app_commit(app, pe.pending_token) == AM_OK, "commit w26d mount");

    /* 3. Transition AM_PROP_FOCUSED 1 -> 0 (AM_FALSE default) emits AM_BP_UNSET_PROP */
    g_drv.focused_val = 0;
    AmEvRec lc;
    memset(&lc, 0, sizeof(lc));
    lc.kind = AM_EV_LIFECYCLE;
    lc.arg0 = AM_LIFECYCLE_THEME_DARK;
    lc.arg3_u = app->committed_code_epoch;
    lc.arg3 = (int32_t)lc.arg3_u;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
    rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING && g_drv.last_ev_kind == AM_EV_LIFECYCLE &&
         g_drv.last_ev_arg0 == AM_LIFECYCLE_THEME_DARK, "w26d lifecycle + focused unset step");
    bool saw_unset_foc = false;
    pos = AM_AMBP_HDR_SIZE;
    while (pos < pe.patch_len) {
        AmBpOp op;
        need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK,
             "w26d diff ambp decode");
        if (op.op == AM_BP_UNSET_PROP && op.prop_id == AM_PROP_FOCUSED) saw_unset_foc = true;
    }
    need(saw_unset_foc, "AM_PROP_FOCUSED 1 -> 0 emits AM_BP_UNSET_PROP");
    need(am_app_commit(app, pe.pending_token) == AM_OK, "commit w26d unset");

    /* 4. Out-of-range Wave 26D prop values & prop_id=33 rejected at am_rt_mk_vnode under UI_V1 */
    static const int bad_cases[][2] = {
        { AM_PROP_INPUT_TYPE, -1 }, { AM_PROP_INPUT_TYPE, 5 },
        { AM_PROP_RETURN_KEY, -1 }, { AM_PROP_RETURN_KEY, 5 },
        { AM_PROP_FOCUSED, -1 },    { AM_PROP_FOCUSED, 2 },
        { 33, 0 }
    };
    g_drv.mode = 10;
    for (size_t i = 0; i < sizeof(bad_cases) / sizeof(bad_cases[0]); ++i) {
        g_drv.prop_id = bad_cases[i][0];
        g_drv.prop_val = bad_cases[i][1];
        lc.arg0 = (int64_t)(i % 5U);
        elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_INVALID,
             "out-of-range Wave 26D prop rejected by am_rt_mk_vnode");
    }

    /* 5. All 5 AmLifecycleKind values (0..4) accepted; negative decode/admission cases rejected */
    g_drv.mode = 9;
    g_drv.focused_val = 1;
    for (int k = AM_LIFECYCLE_FOREGROUND; k <= AM_LIFECYCLE_THEME_DARK; ++k) {
        lc.arg0 = k;
        elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        rc = am_app_step(app, evbuf, elen, &pe, &me);
        need(rc == AM_STATUS_PATCH_PENDING && g_drv.last_ev_kind == AM_EV_LIFECYCLE &&
             g_drv.last_ev_arg0 == k && am_app_commit(app, pe.pending_token) == AM_OK,
             "all 5 AmLifecycleKind values delivered live");
    }
    /* Negative decode checks: arg0=-1, arg2!=0, arg4!=0, str_len>0 */
    lc.arg0 = -1;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, elen, &dh, dr, 4) == AM_ERR_INVALID,
         "AM_EV_LIFECYCLE arg0=-1 rejected");
    lc.arg0 = AM_LIFECYCLE_FOREGROUND; lc.arg2 = 1;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, elen, &dh, dr, 4) == AM_ERR_INVALID,
         "AM_EV_LIFECYCLE arg2!=0 rejected");
    lc.arg2 = 0; lc.arg4 = 1; lc.arg4_u = 1U;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, elen, &dh, dr, 4) == AM_ERR_INVALID,
         "AM_EV_LIFECYCLE arg4!=0 rejected");
    lc.arg4 = 0; lc.arg4_u = 0U; lc.str = (const uint8_t *)"x"; lc.str_len = 1U;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, elen, &dh, dr, 4) == AM_ERR_INVALID,
         "AM_EV_LIFECYCLE non-empty str rejected");
    lc.str = NULL; lc.str_len = 0U;
    /* REQUEST_RESET flag & stale view_epoch rejected on AM_EV_LIFECYCLE */
    {
        uint8_t fb[128];
        int fh = am_amev_write_header(fb, sizeof(fb), AM_EV_FLAG_REQUEST_RESET,
                                      app->committed_view_epoch, app->committed_frame_seq, 1U);
        int fr = am_amev_write_record(fb + fh, sizeof(fb) - (size_t)fh, &lc);
        need(fh > 0 && fr > 0 && am_app_step(app, fb, (size_t)(fh + fr), &pe, &me) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE with REQUEST_RESET rejected");
    }
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch + 1U, app->committed_frame_seq, &lc);
    need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_INVALID,
         "AM_EV_LIFECYCLE out-of-sync view_epoch rejected");
    am_app_destroy(app);

    /* 6. Props 30..32 rejected at am_rt_mk_vnode under LEGACY_V1 and WAVE3_V1 */
    AmAotVTable vt_nocap = *vt;
    vt_nocap.cap_mask = 0U;
    static const uint32_t old_profs[2] = { AM_PROFILE_LEGACY_V1, AM_PROFILE_WAVE3_V1 };
    static const int w26d_pids[3] = { AM_PROP_INPUT_TYPE, AM_PROP_RETURN_KEY, AM_PROP_FOCUSED };
    for (int pi = 0; pi < 2; ++pi) {
        AmApp *oapp = am_app_create_with_config_profile(old_profs[pi], 0U, &AM_SLAB_WIDGET);
        need(oapp != NULL && am_app_register_aot(oapp, &vt_nocap) == AM_OK, "old profile app");
        g_drv.mode = 10;
        for (int k = 0; k < 3; ++k) {
            g_drv.prop_id = w26d_pids[k];
            g_drv.prop_val = 1;
            if (old_profs[pi] == AM_PROFILE_WAVE3_V1) {
                uint8_t pb[256];
                AmEvRec ins;
                memset(&ins, 0, sizeof(ins));
                ins.kind = AM_EV_INSETS;
                ins.aux_seq = 1U;
                int ph = am_amev_write_header(pb, sizeof(pb), 0U, 0U, 0U, 2U);
                int p1 = am_amev_write_record(pb + ph, sizeof(pb) - (size_t)ph, &vp);
                int p2 = am_amev_write_record(pb + ph + p1, sizeof(pb) - (size_t)(ph + p1), &ins);
                need(ph > 0 && p1 > 0 && p2 > 0 &&
                     am_app_step(oapp, pb, (size_t)(ph + p1 + p2), &pe, &me) == AM_ERR_INVALID,
                     "Wave 26D prop rejected under WAVE3_V1");
            } else {
                elen = enc_ev(evbuf, sizeof(evbuf), 0U, 0U, &vp);
                need(am_app_step(oapp, evbuf, elen, &pe, &me) == AM_ERR_INVALID,
                     "Wave 26D prop rejected under LEGACY_V1");
            }
        }
        am_app_destroy(oapp);
    }
    puts("[PASS] Wave 26D props 30..32 (am_rt_mk_vnode -> AMBP -> unset + profile/range guards) & AM_EV_LIFECYCLE matrix");
}

static void test_live_ui_v1_runtime(void) {
    (void)g_i59_schema;
    /* 1. Unknown profile rejected cleanly with NULL */
    need(am_app_create_with_config_profile(3U, 0x3FU, &AM_SLAB_WIDGET) == NULL, "bad profile NULL");

    /* 2. AM_CAP_NATIVE rejected on LEGACY_V1 and WAVE3_V1 with AM_ERR_VERIFY */
    AmAotVTable vt;
    memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1U;
    vt.cap_mask = AM_CAP_NATIVE;
    vt.schema_desc = g_schema_i59;
    vt.schema_desc_len = sizeof(g_schema_i59);
    vt.schema_hash = am_schema_hash(g_schema_i59, sizeof(g_schema_i59));
    vt.fn_init = fn_init;
    vt.fn_update = fn_update;
    vt.fn_view = fn_view;
    vt.fn_render_row = fn_render_row;

    AmApp *leg = am_app_create_with_config_profile(AM_PROFILE_LEGACY_V1, 0x3FU, &AM_SLAB_WIDGET);
    need(leg != NULL && am_app_profile(leg) == AM_PROFILE_LEGACY_V1, "create legacy");
    need(am_app_register_aot(leg, &vt) == AM_ERR_VERIFY, "CAP_NATIVE rejected in LEGACY_V1");
    am_app_destroy(leg);

    AmApp *w3 = am_app_create_with_config_profile(AM_PROFILE_WAVE3_V1, 0x3FU, &AM_SLAB_WIDGET);
    need(w3 != NULL && am_app_profile(w3) == AM_PROFILE_WAVE3_V1, "create wave3");
    need(am_app_register_aot(w3, &vt) == AM_ERR_VERIFY, "CAP_NATIVE rejected in WAVE3_V1");
    am_app_destroy(w3);

    /* 3. Create AM_PROFILE_UI_V1 on AM_SLAB_WIDGET */
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NATIVE, &AM_SLAB_WIDGET);
    need(app != NULL && am_app_profile(app) == AM_PROFILE_UI_V1, "create ui_v1 widget");
    need(am_app_register_aot(app, &vt) == AM_OK, "register aot ui_v1");

    uint8_t evbuf[256];
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    AmEvRec r;

    /* Mount viewport (390x844 pt, safe_top=59 pt -> 944 Q4):
     * Sheet logical height MUST be 13504 - 944 - 864 = 11696 Q4!
     * And AM_VIEW_NATIVE must produce ZERO AMMQ measure queries! */
    memset(&g_drv, 0, sizeof(g_drv));
    g_drv.mode = 0;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 48;
    r.arg1 = 390 * 16;
    r.arg2 = 844 * 16;
    r.arg3 = 59 * 16; /* safe_top = 944 Q4 */
    r.arg4 = 34 * 16; /* safe_bot = 544 Q4 */
    r.aux_seq = 1U;
    size_t elen = enc_ev(evbuf, sizeof(evbuf), 0U, 0U, &r);
    int rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "AM_VIEW_NATIVE 0 AMMQ -> direct PATCH_PENDING");

    /* Decode AMBP under AM_PROFILE_UI_V1 and verify sheet root frame height == 11696 Q4 */
    uint16_t bh_flags = 0;
    uint32_t bh_vep = 0, bh_fseq = 0, bh_ops = 0;
    need(am_ambp_parse_header(pe.patch_bytes, pe.patch_len, &bh_flags, &bh_vep, &bh_fseq, &bh_ops) == AM_OK, "ambp hdr");
    size_t pos = AM_AMBP_HDR_SIZE;
    uint32_t nat_node_id = 0, root_node_id = 0, sheet_root_id = 0;
    int32_t sheet_frame_h = -1;
    while (pos < pe.patch_len) {
        AmBpOp op;
        need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK,
             "ambp decode ui_v1");
        if (op.op == AM_BP_CREATE && op.a == AM_VIEW_NATIVE) nat_node_id = op.node_id;
        if (op.op == AM_BP_SET_ROOT) root_node_id = op.node_id;
        if (op.op == AM_BP_PRESENT_STACK && op.a == 1U) {
            /* root_node_id sits at payload offset 1 + 4 */
            sheet_root_id = am_rd_u32(op.payload + 5);
        }
        if (op.op == AM_BP_SET_FRAME && op.node_id == sheet_root_id) sheet_frame_h = op.h;
    }
    need(nat_node_id != 0U && root_node_id != 0U && sheet_root_id != 0U, "nodes mounted");
    need(sheet_frame_h == (844 * 16 - 59 * 16 - AM_SHEET_TOP_MARGIN_Q4), "sheet logical h == 11696 Q4");
    need(am_app_commit(app, pe.pending_token) == AM_OK, "commit mount");

    /* 4. AM_EV_NATIVE_EVENT with str_len==0 -> f[7] MUST be "" (NOT AM_NIL!) + emits tracked AM_EFF_NATIVE */
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_NATIVE_EVENT;
    r.target_node_id = nat_node_id;
    r.handler_id = 13U;
    r.arg0 = 77;
    r.arg3_u = app->committed_view_epoch;
    r.arg3 = (int32_t)r.arg3_u;
    r.str_len = 0U;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &r);
    rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "native_event step");
    need(g_drv.last_ev_kind == AM_EV_NATIVE_EVENT && g_drv.last_ev_arg0 == 77 &&
         g_drv.last_f7_is_empty_str == 1, "native_event f[7] == empty string");
    need(am_app_commit(app, pe.pending_token) == AM_OK, "commit native_event");

    /* Read & ack tracked AM_EFF_NATIVE, then complete with AM_EV_EFFECT_RESULT */
    const uint8_t *ef_bytes = NULL;
    uint32_t ef_len = 0;
    need(am_app_read_effects(app, &ef_bytes, &ef_len) == AM_OK && ef_len > AM_AMEF_HDR_SIZE, "read eff");
    need(ef_bytes[AM_AMEF_HDR_SIZE + 4] == AM_EFF_NATIVE, "ef kind AM_EFF_NATIVE");
    uint32_t eff_id = am_rd_u32(ef_bytes + AM_AMEF_HDR_SIZE);
    need(am_app_ack_effects(app) == AM_OK, "ack eff");
    need(app->pending_async_count == 1U, "AM_EFF_NATIVE tracks in pending_async");

    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_EFFECT_RESULT;
    r.arg1_u = eff_id; r.arg1 = (int32_t)eff_id;
    r.arg2 = AM_OK;
    r.arg3_u = app->committed_code_epoch; r.arg3 = (int32_t)r.arg3_u;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &r);
    rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING && am_app_commit(app, pe.pending_token) == AM_OK, "eff result");
    need(app->pending_async_count == 0U, "pending_async retired");

    /* 5. Silent per-event drop (wrong target kind for AM_EV_NATIVE_EVENT) returns 2, never 0, 0 update calls */
    int calls_before = g_drv.update_calls;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_NATIVE_EVENT;
    r.target_node_id = root_node_id; /* AM_VIEW_BOX, NOT AM_VIEW_NATIVE! */
    r.handler_id = 13U;
    r.arg0 = 1;
    r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &r);
    rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "silent drop still returns PATCH_PENDING (2), never 0");
    need(g_drv.update_calls == calls_before, "silent drop did not call update");
    need(am_app_commit(app, pe.pending_token) == AM_OK, "commit silent drop");

    /* 6. Immutable NATIVE_KIND swap on same key emits DESTROY + CREATE */
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_TAP;
    r.target_node_id = root_node_id;
    r.handler_id = 5U;
    r.arg0 = 99;
    r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &r);
    rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "kind swap step");
    bool saw_destroy_old = false, saw_create_new = false;
    pos = AM_AMBP_HDR_SIZE;
    while (pos < pe.patch_len) {
        AmBpOp op;
        need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK, "swap op");
        if (op.op == AM_BP_DESTROY && op.node_id == nat_node_id) saw_destroy_old = true;
        if (op.op == AM_BP_CREATE && op.a == AM_VIEW_NATIVE && op.node_id != nat_node_id) saw_create_new = true;
    }
    need(saw_destroy_old && saw_create_new, "NATIVE_KIND change emitted DESTROY + CREATE");
    need(am_app_commit(app, pe.pending_token) == AM_OK, "commit kind swap");

    /* 7. Negative AM_VIEW_NATIVE invariants + Pre-commit capacity guards (§3.1) */
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_TAP;
    r.target_node_id = root_node_id;
    r.handler_id = 5U;
    r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &r);

    g_drv.mode = 1; /* non-leaf AM_VIEW_NATIVE */
    need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_INVALID, "non-leaf native rejected");
    g_drv.mode = 2; /* missing NATIVE_KIND */
    need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_INVALID, "missing native_kind rejected");
    g_drv.mode = 3; /* AM_EV_NATIVE_EVENT on AM_VIEW_BOX */
    need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_INVALID, "native_event on box rejected");
    g_drv.mode = 7; /* AM_VIEW_NATIVE inside LAZY_LIST row */
    need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_INVALID, "native in lazy row rejected");

    g_drv.mode = 5; /* 8,193 B aggregate NATIVE_CONFIG on WIDGET -> UNCONDITIONAL AM_ERR_OOM */
    need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_OOM, "8,193 B NATIVE_CONFIG -> AM_ERR_OOM");
    g_drv.mode = 4; /* 8,192 B exact aggregate NATIVE_CONFIG on WIDGET -> AM_OK */
    rc = am_app_step(app, evbuf, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING && am_app_commit(app, pe.pending_token) == AM_OK,
         "8,192 B exact NATIVE_CONFIG accepted");

    g_drv.mode = 6; /* FULL_RESET patch > 32 KiB on WIDGET -> pre-commit AM_ERR_OOM */
    r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    elen = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &r);
    need(am_app_step(app, evbuf, elen, &pe, &me) == AM_ERR_OOM, "FULL_RESET > patch_buf_bytes -> AM_ERR_OOM");

    /* Wave 26D: AM_EV_LIFECYCLE (19) encode/decode validation & live singleton delivery to update() */
    {
        AmEvRec lc;
        memset(&lc, 0, sizeof(lc));
        lc.kind = AM_EV_LIFECYCLE;
        lc.arg0 = AM_LIFECYCLE_BACKGROUND;
        lc.arg3_u = app->committed_code_epoch;
        lc.arg3 = (int32_t)lc.arg3_u;
        size_t ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        AmEvHdr dh;
        AmEvRec dr[4];
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_OK &&
             dr[0].kind == AM_EV_LIFECYCLE && dr[0].arg0 == AM_LIFECYCLE_BACKGROUND,
             "AM_EV_LIFECYCLE decode ok under UI_V1");
        need(am_amev_decode_profile(AM_PROFILE_WAVE3_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE rejected under WAVE3_V1");
        g_drv.mode = 0;
        rc = am_app_step(app, evbuf, ll, &pe, &me);
        need(rc == AM_STATUS_PATCH_PENDING && g_drv.last_ev_kind == AM_EV_LIFECYCLE &&
             g_drv.last_ev_arg0 == AM_LIFECYCLE_BACKGROUND && am_app_commit(app, pe.pending_token) == AM_OK,
             "AM_EV_LIFECYCLE delivered live to update()");
        /* Wrong code_epoch -> AM_ERR_INVALID */
        lc.arg3_u = app->committed_code_epoch + 99U;
        lc.arg3 = (int32_t)lc.arg3_u;
        ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        need(am_app_step(app, evbuf, ll, &pe, &me) == AM_ERR_INVALID, "AM_EV_LIFECYCLE wrong code_epoch rejected");
        /* Out-of-range lifecycle code 5 -> AM_ERR_INVALID */
        lc.arg0 = 5;
        lc.arg3_u = app->committed_code_epoch;
        lc.arg3 = (int32_t)lc.arg3_u;
        ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE code=5 rejected");
        /* Non-zero target/handler/arg1/aux/str -> AM_ERR_INVALID */
        lc.arg0 = AM_LIFECYCLE_FOREGROUND;
        lc.target_node_id = 1U;
        ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE non-zero target rejected");
        lc.target_node_id = 0U; lc.handler_id = 1U;
        ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE non-zero handler rejected");
        lc.handler_id = 0U; lc.arg1 = 1; lc.arg1_u = 1U;
        ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE non-zero arg1 rejected");
        lc.arg1 = 0; lc.arg1_u = 0U; lc.aux_seq = 1U;
        ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID,
             "AM_EV_LIFECYCLE non-zero aux_seq rejected");
        lc.aux_seq = 0U;
        /* Multi-record batch containing AM_EV_LIFECYCLE -> AM_ERR_INVALID */
        {
            uint8_t mb[256];
            int mh = am_amev_write_header(mb, sizeof(mb), 0U, app->committed_view_epoch, app->committed_frame_seq, 2U);
            int m1 = am_amev_write_record(mb + mh, sizeof(mb) - (size_t)mh, &lc);
            int m2 = am_amev_write_record(mb + mh + m1, sizeof(mb) - (size_t)(mh + m1), &lc);
            need(mh > 0 && m1 > 0 && m2 > 0 &&
                 am_app_step(app, mb, (size_t)(mh + m1 + m2), &pe, &me) == AM_ERR_INVALID,
                 "AM_EV_LIFECYCLE multi-record batch rejected");
        }
    }

    am_app_destroy(app);
    puts("[PASS] Live AM_PROFILE_UI_V1 runtime: AM_VIEW_NATIVE, sheet 864 Q4, AM_EFF_NATIVE, silent drop, kind swap, §3.1 OOM guards, AM_EV_LIFECYCLE");
    test_reset_bound_covers_scroll_restore(&vt);
    test_wave26d_vnode_and_lifecycle(&vt);
}

int main(void) {
    test_golden_amev_vectors();
    test_amev_overcount_precedence();
    test_count_only_exact_totals();
    test_golden_eff_native_framing();
    test_live_ui_v1_runtime();
    puts("\n[PASS] Slice M1 AM_PROFILE_UI_V1 Core Acceptance Suite");
    return 0;
}
