/*
 * tests/touch/test_ui_v1_core.c -- Slice M1 AM_PROFILE_UI_V1 Core Acceptance Suite.
 * Verifies profile admission, golden AMEV/AM_EFF_NATIVE wire vectors, count_only
 * AMBP writer, AM_VIEW_NATIVE invariants, sheet height, Sec. 3.1 capacity guards,
 * Wave 26D props 30..32, and AM_EV_LIFECYCLE matrix.
 */
#define _POSIX_C_SOURCE 200809L
#include "am_runtime.h"
#include "am_aot_rt.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *msg) {
    if (!ok) { fprintf(stderr, "[FAIL] test_ui_v1_core: %s\n", msg); exit(1); }
}

static size_t hex_to_bytes(const char *hex, uint8_t *out, size_t cap) {
    size_t n = strlen(hex); need((n & 1U) == 0U && n / 2U <= cap, "hex len");
    for (size_t i = 0; i < n; i += 2U) {
        char a = hex[i], b = hex[i + 1U];
        uint8_t hi = (uint8_t)(a >= 'a' ? a - 'a' + 10 : (a >= 'A' ? a - 'A' + 10 : a - '0'));
        uint8_t lo = (uint8_t)(b >= 'a' ? b - 'a' + 10 : (b >= 'A' ? b - 'A' + 10 : b - '0'));
        out[i / 2U] = (uint8_t)((hi << 4) | lo);
    }
    return n / 2U;
}

static void check_amev_hex(const char *name, uint32_t profile, const char *rec_hex,
                           int expect_rc, AmEvRec *out_rec, const char *expect_str) {
    uint8_t rec[512], pkt[600]; size_t rlen = hex_to_bytes(rec_hex, rec, sizeof(rec));
    int h = am_amev_write_header(pkt, sizeof(pkt), 0U, 1U, 1U, 1U); need(h == (int)AM_AMEV_HDR_SIZE, "hdr");
    memcpy(pkt + h, rec, rlen);
    AmEvHdr hdr; AmEvRec got; memset(&got, 0, sizeof(got));
    int rc = am_amev_decode_profile(profile, pkt, (size_t)h + rlen, &hdr, &got, 1U);
    if (rc != expect_rc) { fprintf(stderr, "[FAIL] amev '%s': got=%d want=%d\n", name, rc, expect_rc); exit(1); }
    if (expect_str != NULL) { size_t el = strlen(expect_str); need(got.str_len == el && memcmp(got.str, expect_str, el) == 0, name); }
    if (out_rec != NULL) { got.str = NULL; *out_rec = got; }
}

static void test_golden_amev_and_eff_and_writer(void) {
    AmEvRec r;
    check_amev_hex("pinch_neg", AM_PROFILE_UI_V1, "0f000000070000000a000000e8030000000100000000000080ffffffc0ffffff010000000000000000000000", AM_OK, &r, NULL);
    need(r.kind == AM_EV_PINCH && r.arg0 == 256 && r.arg1_u == 4294967168U && r.arg1 == -128 && r.arg2 == -64 && r.arg3_u == 1U && r.arg4_u == 0U, "pinch neg");
    check_amev_hex("pinch_cancel", AM_PROFILE_UI_V1, "0f000000070000000a000000fc03000000010000000000000000000000000000020000000300000000000000", AM_OK, &r, NULL);
    need(r.kind == AM_EV_PINCH && r.arg0 == 256 && r.arg4_u == 3U, "pinch cancel");
    check_amev_hex("pan_end", AM_PROFILE_UI_V1, "10000000070000000b0000001a04000010ffffffffffffffc20150fbb4000000010000000200000000000000", AM_OK, &r, NULL);
    need(r.kind == AM_EV_PAN && r.arg0 == -240 && r.arg1_u == 4216324546U && r.arg2 == 180 && r.arg4_u == 2U
         && (int16_t)(uint16_t)(r.arg1_u >> 16) == -1200 && (int16_t)(uint16_t)(r.arg1_u & 0xFFFFU) == 450, "pan end");
    check_amev_hex("double_tap", AM_PROFILE_UI_V1, "11000000070000000c0000004c040000400600000000000000000000c0030000010000000000000000000000", AM_OK, &r, NULL);
    need(r.kind == AM_EV_DOUBLE_TAP && r.arg0 == 1600 && r.arg2 == 960, "double tap");
    check_amev_hex("native_empty", AM_PROFILE_UI_V1, "12000000090000000d000000b0040000d6ffffffffffffff07000000f7ffffff010000000000000000000000", AM_OK, &r, "");
    need(r.kind == AM_EV_NATIVE_EVENT && r.arg0 == -42 && r.arg1_u == 7U && r.arg2 == -9 && r.str_len == 0U, "native empty");
    check_amev_hex("native_json", AM_PROFILE_UI_V1, "12001300090000000d000000b5040000010000000000000000000000000000000100000000000000000000007b22626f6f6b6d61726b6564223a747275657d", AM_OK, &r, "{\"bookmarked\":true}");

    static const struct { const char *name; uint32_t prof; const char *hex; } neg[6] = {
        {"pinch_0", AM_PROFILE_UI_V1, "0f000000070000000a000000fc03000000000000000000000000000000000000010000000300000000000000"},
        {"hole10_ui", AM_PROFILE_UI_V1, "0a000000070000000a000000ba04000000000000000000000000000000000000010000000000000000000000"},
        {"hole10_leg", AM_PROFILE_LEGACY_V1, "0a000000070000000a000000ba04000000000000000000000000000000000000010000000000000000000000"},
        {"hole10_w3", AM_PROFILE_WAVE3_V1, "0a000000070000000a000000ba04000000000000000000000000000000000000010000000000000000000000"},
        {"pinch_w3", AM_PROFILE_WAVE3_V1, "0f000000070000000a000000bf04000000010000000000000000000000000000010000000000000000000000"},
        {"native_oor", AM_PROFILE_UI_V1, "12000000090000000d000000c404000000000080000000000000000000000000010000000000000000000000"}
    };
    for (size_t i = 0; i < 6U; ++i) check_amev_hex(neg[i].name, neg[i].prof, neg[i].hex, AM_ERR_INVALID, NULL, NULL);
    puts("[PASS] All 10 golden_ui_v1_vectors.json AMEV wire vectors + permanent hole 10");

    /* Overcount precedence */
    uint8_t pkt[128]; memset(&r, 0, sizeof(r));
    r.kind = AM_EV_NATIVE_EVENT; r.target_node_id = 9U; r.handler_id = 13U; r.timestamp_ms = 1U;
    r.arg0 = 7; r.arg3 = 1; r.str = (const uint8_t *)"\xff\xfe"; r.str_len = 2U;
    int h = am_amev_write_header(pkt, sizeof(pkt), 0U, 1U, 1U, 2U);
    int b = am_amev_write_record(pkt + h, sizeof(pkt) - (size_t)h, &r);
    AmEvHdr hdr; AmEvRec recs[2];
    need(h > 0 && b > 0 && am_amev_decode_profile(AM_PROFILE_UI_V1, pkt, (size_t)(h + b), &hdr, recs, 2U) == AM_ERR_INVALID, "overcount INVALID");
    am_wr_u32(pkt + 16, 1U);
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, pkt, (size_t)(h + b), &hdr, recs, 2U) == AM_ERR_UTF8, "exact-count UTF8");
    puts("[PASS] AMEV over-count precedence: INVALID before record UTF-8 (matches pure Alien decoder)");

    /* count_only exact totals */
    AmPw w; am_pw_begin(&w, NULL, 64U, true);
    for (uint32_t i = 0; i <= AM_MAX_PATCH_OPS; ++i) am_pw_create(&w, i + 1U, AM_VIEW_BOX);
    need(w.overflow && w.ops == AM_MAX_PATCH_OPS + 1U && w.len == AM_AMBP_HDR_SIZE + 6U * (AM_MAX_PATCH_OPS + 1U), "count_only overflow");
    am_pw_begin(&w, NULL, 1U << 22, true);
    for (uint32_t i = 0; i < AM_MAX_PATCH_OPS; ++i) am_pw_create(&w, i + 1U, AM_VIEW_BOX);
    need(!w.overflow && w.ops == AM_MAX_PATCH_OPS, "exact ops");
    am_pw_create(&w, 1U, AM_VIEW_BOX); need(w.overflow && w.ops == AM_MAX_PATCH_OPS + 1U, "op+1 overflow");
    uint8_t buf[64]; am_pw_begin(&w, buf, sizeof(buf), false);
    for (uint32_t i = 0; i < 16U; ++i) am_pw_create(&w, i + 1U, AM_VIEW_BOX);
    need(w.overflow && w.len <= sizeof(buf) && w.ops == (sizeof(buf) - AM_AMBP_HDR_SIZE) / 6U, "buf stops");
    puts("[PASS] count_only AMBP writer measures exact FULL_RESET op/byte totals past an overflow");

    /* AM_EFF_NATIVE framing vectors */
    static const struct { const char *s; int rc; } efv[5] = {
        {"native.share\n{\"text\":\"hi\"}", AM_OK}, {"native.clipboard\n{\"text\":\"a\\nb\"}\n", AM_OK},
        {"native.share", AM_ERR_INVALID}, {"\n{}", AM_ERR_INVALID}, {"Native.Share\n{}", AM_ERR_INVALID}
    };
    for (size_t i = 0; i < 5U; ++i)
        need(am_eff_native_validate_payload((const uint8_t *)efv[i].s, (uint32_t)strlen(efv[i].s)) == efv[i].rc, "eff vec");
    char svc65[70]; memset(svc65, 'a', 65); memcpy(svc65 + 65, "\n{}", 4);
    need(am_eff_native_validate_payload((const uint8_t *)svc65, 68U) == AM_ERR_INVALID, "svc65");
    uint8_t big[8200]; big[0] = 'a'; big[1] = '\n'; memset(big + 2, 'x', 8193);
    need(am_eff_native_validate_payload(big, 8194U) == AM_OK && am_eff_native_validate_payload(big, 8195U) == AM_ERR_INVALID, "body 8192/8193");
    const uint8_t nulb[] = "native.clipboard\n{\"text\":\"a\0b\"}";
    need(am_eff_native_validate_payload(nulb, (uint32_t)(sizeof(nulb) - 1U)) == AM_ERR_INVALID, "body nul");
    puts("[PASS] All 8 golden_ui_v1_vectors.json AM_EFF_NATIVE framing vectors");
}

static const uint8_t g_schema_i59[3] = { 0, 0, 2 };
typedef struct {
    int mode, scrolls, prop_id, prop_val, focused_val, last_ev_kind, last_f7_is_empty_str, last_ev_arg0, update_calls;
    uint32_t pad;
} TestDriver;
static TestDriver g_drv;

static AmVal mk_style_wh(AmExecCtx *ctx, int64_t w, int64_t h, int *err) {
    AmVal s[17]; for (int i = 0; i < 17; ++i) s[i] = am_val_from_i59(0);
    s[0] = am_val_from_i59(w); s[1] = am_val_from_i59(h);
    s[3] = am_val_from_i59(AM_Q4_COORD_MAX); s[5] = am_val_from_i59(AM_Q4_COORD_MAX);
    s[12] = am_val_from_i59(1); s[13] = am_val_from_i59(-1); s[14] = am_val_from_i59(3); s[16] = am_val_from_i59(255);
    return am_rt_mk_vec(ctx, s, 17, err);
}

static AmVal mk_pair_ii(AmExecCtx *c, int64_t a, int64_t b, int *e) {
    return am_rt_mk_pair(c, am_val_from_i59(a), am_val_from_i59(b), e);
}
static AmVal mk_pair_is(AmExecCtx *c, int64_t a, const void *s, uint32_t n, int *e) {
    return am_rt_mk_pair(c, am_val_from_i59(a), am_rt_mk_str(c, (const uint8_t *)s, n, e), e);
}
static AmVal mk_vn(AmExecCtx *c, int64_t k, int64_t key, AmVal ps, AmVal bs, AmVal cs, AmVal st, AmVal lz, int *e) {
    AmVal a[7] = { am_val_from_i59(k), am_val_from_i59(key), ps, bs, cs, st, lz };
    return am_rt_mk_vnode(c, a, 7, e);
}

static int fn_init(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = am_val_from_i59(0); return AM_OK; }

static int fn_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out) {
    int err = 0; int64_t st = 0, a0 = 0; am_val_get_i64(state, &st);
    int evk = (int)(am_rt_struct_tag_of(ctx, ev, &err) & 0xFFFFU);
    am_val_get_i64(am_rt_struct_get(ctx, ev, 2, &err), &a0);
    const uint8_t *fs = NULL; uint32_t fl = 0;
    g_drv.last_ev_kind = evk; g_drv.last_ev_arg0 = (int)a0;
    g_drv.last_f7_is_empty_str = (am_val_get_str(ctx, am_rt_struct_get(ctx, ev, 7, &err), &fs, &fl) && fl == 0U) ? 1 : 0;
    g_drv.update_calls++;
    AmVal effs = AM_NIL;
    if (evk == AM_EV_NATIVE_EVENT && a0 == 77) {
        const char *pl = "native.share\n{\"text\":\"Mars\"}";
        AmVal ef = am_rt_mk_effect(ctx, AM_EFF_NATIVE, am_rt_mk_str(ctx, (const uint8_t *)pl, (uint32_t)strlen(pl), &err), &err);
        if (err) return err;
        effs = am_rt_mk_pair(ctx, ef, AM_NIL, &err);
    } else if (evk == AM_EV_TAP && a0 == 99) st = 1;
    else if (evk == AM_EV_EFFECT_RESULT) st = 42;
    *out = am_rt_mk_pair(ctx, am_val_from_i59(st), effs, &err); return err;
}

static int fn_view_sizing_and_caps(AmExecCtx *ctx, AmVal st_root, AmVal st_card, AmVal *out) {
    int err = 0;
    if (g_drv.mode == 4 || g_drv.mode == 5) {
        uint8_t buf[4100]; memset(buf, 'x', sizeof(buf)); AmVal kids[2];
        for (int i = 0; i < 2; ++i) {
            AmVal ps[2] = { mk_pair_is(ctx, AM_PROP_NATIVE_KIND, "k.a", 3, &err),
                            mk_pair_is(ctx, AM_PROP_NATIVE_CONFIG, buf, (i == 0 || g_drv.mode == 4) ? 4096U : 4097U, &err) };
            kids[i] = mk_vn(ctx, AM_VIEW_NATIVE, 10 + i, am_rt_mk_vec(ctx, ps, 2, &err), AM_NIL, AM_NIL, st_card, AM_NIL, &err);
            if (err) return err;
        }
        *out = mk_vn(ctx, AM_VIEW_VSTACK, 1, AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, 2, &err), st_root, AM_NIL, &err);
        return err;
    }
    if (g_drv.mode == 6) {
        uint8_t buf[2500]; memset(buf, 'z', sizeof(buf)); AmVal kids[16];
        for (int i = 0; i < 16; ++i) {
            AmVal p1 = mk_pair_is(ctx, AM_PROP_TEST_ID, buf, sizeof(buf), &err);
            kids[i] = mk_vn(ctx, AM_VIEW_BOX, 100 + i, am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL, AM_NIL, st_card, AM_NIL, &err);
            if (err) return err;
        }
        *out = mk_vn(ctx, AM_VIEW_VSTACK, 1, AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, 16, &err), st_root, AM_NIL, &err);
        return err;
    }
    static uint8_t pad[4096]; memset(pad, 'p', sizeof(pad)); AmVal kids[20]; uint32_t n = 0;
    for (int i = 0; i < g_drv.scrolls; ++i) {
        kids[n++] = mk_vn(ctx, AM_VIEW_SCROLL_VIEW, 100 + i, AM_NIL, AM_NIL, AM_NIL, st_card, AM_NIL, &err);
        if (err) return err;
    }
    for (uint32_t i = 0; i < 4U; ++i) {
        uint32_t l = g_drv.pad / 4U + (i == 0U ? g_drv.pad % 4U : 0U);
        AmVal p1 = mk_pair_is(ctx, AM_PROP_TEST_ID, pad, l, &err), tb = mk_pair_ii(ctx, AM_EV_PINCH, 40 + (int64_t)i, &err);
        kids[n++] = mk_vn(ctx, AM_VIEW_BOX, 200 + (int64_t)i, am_rt_mk_vec(ctx, &p1, 1, &err), am_rt_mk_vec(ctx, &tb, 1, &err), AM_NIL, st_card, AM_NIL, &err);
        if (err) return err;
    }
    AmVal root = mk_vn(ctx, AM_VIEW_VSTACK, 1, AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, n, &err), st_root, AM_NIL, &err);
    AmVal se[4] = { am_val_from_i59(10), am_val_from_i59(AM_PRES_SHEET), am_rt_mk_str(ctx, (const uint8_t *)"Sizing", 6, &err),
                    mk_vn(ctx, AM_VIEW_BOX, 99, AM_NIL, AM_NIL, AM_NIL, st_root, AM_NIL, &err) };
    AmVal tv[2] = { root, am_rt_mk_vec(ctx, se, 4, &err) };
    if (err) return err;
    *out = am_rt_mk_vec(ctx, tv, 2, &err); return err;
}

static int fn_view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    int err = 0; int64_t st = 0; am_val_get_i64(state, &st);
    AmVal sr = mk_style_wh(ctx, -1, -1, &err), sc = mk_style_wh(ctx, 3200, 1600, &err);
    if (g_drv.mode == 0) {
        const char *ks = (st == 1) ? "alienpic.alt_card" : "alienpic.world_card";
        AmVal ps[4] = { mk_pair_is(ctx, AM_PROP_NATIVE_KIND, ks, (uint32_t)strlen(ks), &err),
                        mk_pair_is(ctx, AM_PROP_NATIVE_CONFIG, "{\"world\":\"mars\"}", 16, &err),
                        mk_pair_ii(ctx, AM_PROP_SCALE_Q8, 512, &err), mk_pair_ii(ctx, AM_PROP_ROTATE_Q4, 480, &err) };
        AmVal bs[2] = { mk_pair_ii(ctx, AM_EV_NATIVE_EVENT, 13, &err), mk_pair_ii(ctx, AM_EV_PINCH, 14, &err) };
        AmVal nat = mk_vn(ctx, AM_VIEW_NATIVE, 7, am_rt_mk_vec(ctx, ps, 4, &err), am_rt_mk_vec(ctx, bs, 2, &err), AM_NIL, sc, AM_NIL, &err);
        AmVal tb = mk_pair_ii(ctx, AM_EV_TAP, 5, &err), sd = mk_pair_ii(ctx, AM_PROP_SHEET_DETENT, AM_SHEET_DETENT_MEDIUM_AND_LARGE, &err);
        AmVal root = mk_vn(ctx, AM_VIEW_BOX, 1, AM_NIL, am_rt_mk_vec(ctx, &tb, 1, &err), am_rt_mk_vec(ctx, &nat, 1, &err), sr, AM_NIL, &err);
        AmVal sh = mk_vn(ctx, AM_VIEW_BOX, 99, am_rt_mk_vec(ctx, &sd, 1, &err), AM_NIL, AM_NIL, sr, AM_NIL, &err);
        AmVal se[4] = { am_val_from_i59(10), am_val_from_i59(AM_PRES_SHEET), am_rt_mk_str(ctx, (const uint8_t *)"Detail", 6, &err), sh };
        AmVal tv[2] = { root, am_rt_mk_vec(ctx, se, 4, &err) };
        if (err) return err;
        *out = am_rt_mk_vec(ctx, tv, 2, &err); return err;
    }
    if (g_drv.mode == 1) {
        AmVal ch = mk_vn(ctx, AM_VIEW_SPACER, 2, AM_NIL, AM_NIL, AM_NIL, sc, AM_NIL, &err);
        AmVal p1 = mk_pair_is(ctx, AM_PROP_NATIVE_KIND, "ok.kind", 7, &err);
        *out = mk_vn(ctx, AM_VIEW_NATIVE, 1, am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL, am_rt_mk_vec(ctx, &ch, 1, &err), sc, AM_NIL, &err); return err;
    }
    if (g_drv.mode == 2) { *out = mk_vn(ctx, AM_VIEW_NATIVE, 1, AM_NIL, AM_NIL, AM_NIL, sc, AM_NIL, &err); return err; }
    if (g_drv.mode == 3) {
        AmVal b = mk_pair_ii(ctx, AM_EV_NATIVE_EVENT, 1, &err);
        *out = mk_vn(ctx, AM_VIEW_BOX, 1, AM_NIL, am_rt_mk_vec(ctx, &b, 1, &err), AM_NIL, sr, AM_NIL, &err); return err;
    }
    if (g_drv.mode == 4 || g_drv.mode == 5 || g_drv.mode == 6 || g_drv.mode == 8)
        return fn_view_sizing_and_caps(ctx, sr, sc, out);
    if (g_drv.mode == 7) {
        AmVal lz[7] = { am_val_from_i59(42), am_val_from_i59(10), am_val_from_i59(640), am_val_from_i59(1), am_val_from_i59(2), am_val_from_i59(0), am_val_from_i59(0) };
        *out = mk_vn(ctx, AM_VIEW_LAZY_LIST, 5, AM_NIL, AM_NIL, AM_NIL, sr, am_rt_mk_vec(ctx, lz, 7, &err), &err); return err;
    }
    if (g_drv.mode == 9) {
        AmVal foc = g_drv.focused_val == 2 ? AM_TRUE : (g_drv.focused_val == 1 ? am_val_from_i59(1) : AM_FALSE);
        AmVal ps[3] = { mk_pair_ii(ctx, AM_PROP_INPUT_TYPE, AM_INPUT_EMAIL, &err), mk_pair_ii(ctx, AM_PROP_RETURN_KEY, AM_RETURN_SEND, &err),
                        am_rt_mk_pair(ctx, am_val_from_i59(AM_PROP_FOCUSED), foc, &err) };
        *out = mk_vn(ctx, AM_VIEW_BOX, 1, am_rt_mk_vec(ctx, ps, 3, &err), AM_NIL, AM_NIL, sr, AM_NIL, &err); return err;
    }
    if (g_drv.mode == 10) {
        AmVal p1 = mk_pair_ii(ctx, g_drv.prop_id, g_drv.prop_val, &err);
        *out = mk_vn(ctx, AM_VIEW_BOX, 1, am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL, AM_NIL, sr, AM_NIL, &err); return err;
    }
    return AM_ERR_INVALID;
}

static int fn_render_row(AmExecCtx *ctx, AmVal st, int64_t lid, int64_t idx, AmVal *out) {
    (void)st; (void)lid; int err = 0;
    AmVal p1 = mk_pair_is(ctx, AM_PROP_NATIVE_KIND, "row.native", 10, &err);
    *out = mk_vn(ctx, AM_VIEW_NATIVE, idx, am_rt_mk_vec(ctx, &p1, 1, &err), AM_NIL, AM_NIL, mk_style_wh(ctx, -1, 640, &err), AM_NIL, &err);
    return err;
}

static size_t enc_ev(uint8_t *buf, size_t cap, uint32_t vep, uint32_t fseq, const AmEvRec *r) {
    int h = am_amev_write_header(buf, cap, 0U, vep, fseq, 1U), b = am_amev_write_record(buf + h, cap - (size_t)h, r);
    need(h > 0 && b > 0, "enc_ev"); return (size_t)(h + b);
}

static int step_one(AmApp *app, const AmEvRec *r, uint32_t ve, uint32_t seq, AmPatchEnvelope *pe) {
    uint8_t evbuf[256]; AmMeasureEnvelope me;
    return am_app_step(app, evbuf, enc_ev(evbuf, sizeof(evbuf), ve, seq, r), pe, &me);
}

static int reset_sizing_step(const AmAotVTable *vt, uint32_t cap, uint32_t *out_len) {
    AmSlabConfig cfg = AM_SLAB_WIDGET;
    cfg.frame_arena_bytes = cfg.tree_snapshot_bytes = cfg.layout_scratch_bytes = 256U * 1024U;
    cfg.patch_buf_bytes = cap;
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NATIVE, &cfg);
    need(app != NULL && am_app_register_aot(app, vt) == AM_OK, "sizing app");
    AmEvRec r; memset(&r, 0, sizeof(r)); r.kind = AM_EV_VIEWPORT; r.arg0 = 32; r.arg1 = 6240; r.arg2 = 13504; r.aux_seq = 1U;
    AmPatchEnvelope pe; int rc = step_one(app, &r, 0U, 0U, &pe);
    *out_len = rc == AM_STATUS_PATCH_PENDING ? pe.patch_len : 0U;
    am_app_destroy(app); return rc;
}

static void test_reset_bound_covers_scroll_restore(const AmAotVTable *vt) {
    const uint32_t cap = 4096U; static const int counts[3] = {1, 3, 12};
    for (int c = 0; c < 3; ++c) {
        memset(&g_drv, 0, sizeof(g_drv)); g_drv.mode = 8; g_drv.scrolls = counts[c]; g_drv.pad = 4U;
        uint32_t len = 0;
        need(reset_sizing_step(vt, AM_PATCH_BUF_BYTES, &len) == AM_STATUS_PATCH_PENDING && len < cap, "base");
        g_drv.pad += cap + 1U - len;
        need(reset_sizing_step(vt, AM_PATCH_BUF_BYTES, &len) == AM_STATUS_PATCH_PENDING && len == cap + 1U, "cap+1");
        need(reset_sizing_step(vt, cap, &len) == AM_ERR_OOM, "cap+1 -> OOM");
        g_drv.pad--; need(reset_sizing_step(vt, cap, &len) == AM_STATUS_PATCH_PENDING && len == cap, "exact fit");
    }
    puts("[PASS] Sec. 3.1 FULL_RESET bound covers AM_BP_SCROLL_RESTORE: cap + 1 B -> AM_ERR_OOM, exact fit OK");
}

static void test_wave26d_vnode_and_lifecycle(const AmAotVTable *vt) {
    uint8_t evbuf[256]; AmPatchEnvelope pe; AmMeasureEnvelope me; AmEvHdr dh; AmEvRec dr[4], vp, lc;
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NATIVE, &AM_SLAB_WIDGET);
    need(app != NULL && am_app_register_aot(app, vt) == AM_OK, "w26d app");
    memset(&lc, 0, sizeof(lc)); lc.kind = AM_EV_LIFECYCLE; lc.arg0 = AM_LIFECYCLE_FOREGROUND;
    lc.arg3_u = app->committed_code_epoch; lc.arg3 = (int32_t)lc.arg3_u;
    need(step_one(app, &lc, 0U, 0U, &pe) == AM_ERR_INVALID, "pre-mount lifecycle rejected");

    memset(&g_drv, 0, sizeof(g_drv)); g_drv.mode = 9; g_drv.focused_val = 2;
    memset(&vp, 0, sizeof(vp)); vp.kind = AM_EV_VIEWPORT; vp.arg0 = 32; vp.arg1 = 6240; vp.arg2 = 13504; vp.aux_seq = 1U;
    need(step_one(app, &vp, 0U, 0U, &pe) == AM_STATUS_PATCH_PENDING, "w26d mount");
    bool si = false, sr = false, sf = false, su = false; size_t pos = AM_AMBP_HDR_SIZE;
    while (pos < pe.patch_len) {
        AmBpOp op; need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK, "dec");
        if (op.op == AM_BP_SET_PROP_I32) {
            if (op.prop_id == AM_PROP_INPUT_TYPE && op.i32 == AM_INPUT_EMAIL) si = true;
            if (op.prop_id == AM_PROP_RETURN_KEY && op.i32 == AM_RETURN_SEND) sr = true;
            if (op.prop_id == AM_PROP_FOCUSED && op.i32 == 1) sf = true;
        }
    }
    need(si && sr && sf && am_app_commit(app, pe.pending_token) == AM_OK, "props 30..32 emitted");

    g_drv.focused_val = 0; lc.arg0 = AM_LIFECYCLE_THEME_DARK;
    need(step_one(app, &lc, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING
         && g_drv.last_ev_kind == AM_EV_LIFECYCLE && g_drv.last_ev_arg0 == AM_LIFECYCLE_THEME_DARK, "unset step");
    pos = AM_AMBP_HDR_SIZE;
    while (pos < pe.patch_len) {
        AmBpOp op; need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK, "dec2");
        if (op.op == AM_BP_UNSET_PROP && op.prop_id == AM_PROP_FOCUSED) su = true;
    }
    need(su && am_app_commit(app, pe.pending_token) == AM_OK, "focused unset");

    static const int bad_cases[7][2] = { {AM_PROP_INPUT_TYPE,-1}, {AM_PROP_INPUT_TYPE,5}, {AM_PROP_RETURN_KEY,-1},
                                         {AM_PROP_RETURN_KEY,5}, {AM_PROP_FOCUSED,-1}, {AM_PROP_FOCUSED,2}, {33,0} };
    g_drv.mode = 10;
    for (int i = 0; i < 7; ++i) {
        g_drv.prop_id = bad_cases[i][0]; g_drv.prop_val = bad_cases[i][1]; lc.arg0 = i % 5;
        need(step_one(app, &lc, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_ERR_INVALID, "bad w26d prop");
    }
    g_drv.mode = 9; g_drv.focused_val = 1;
    for (int k = AM_LIFECYCLE_FOREGROUND; k <= AM_LIFECYCLE_THEME_DARK; ++k) {
        lc.arg0 = k;
        need(step_one(app, &lc, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING
             && g_drv.last_ev_kind == AM_EV_LIFECYCLE && g_drv.last_ev_arg0 == k && am_app_commit(app, pe.pending_token) == AM_OK, "lc 0..4");
    }
    for (int m = 0; m < 4; ++m) {
        AmEvRec b = lc; b.arg0 = m == 0 ? -1 : AM_LIFECYCLE_FOREGROUND;
        if (m == 1) b.arg2 = 1; else if (m == 2) { b.arg4 = 1; b.arg4_u = 1U; } else if (m == 3) { b.str = (const uint8_t *)"x"; b.str_len = 1U; }
        size_t bl = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &b);
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, bl, &dh, dr, 4) == AM_ERR_INVALID, "lc neg decode");
    }
    int fh = am_amev_write_header(evbuf, sizeof(evbuf), AM_EV_FLAG_REQUEST_RESET, app->committed_view_epoch, app->committed_frame_seq, 1U);
    int fr = am_amev_write_record(evbuf + fh, sizeof(evbuf) - (size_t)fh, &lc);
    need(fh > 0 && fr > 0 && am_app_step(app, evbuf, (size_t)(fh + fr), &pe, &me) == AM_ERR_INVALID, "lc REQUEST_RESET");
    need(step_one(app, &lc, app->committed_view_epoch + 1U, app->committed_frame_seq, &pe) == AM_ERR_INVALID, "lc bad epoch");
    am_app_destroy(app);

    AmAotVTable vt0 = *vt; vt0.cap_mask = 0U;
    static const uint32_t oldp[2] = { AM_PROFILE_LEGACY_V1, AM_PROFILE_WAVE3_V1 };
    static const int pids[3] = { AM_PROP_INPUT_TYPE, AM_PROP_RETURN_KEY, AM_PROP_FOCUSED };
    for (int pi = 0; pi < 2; ++pi) {
        AmApp *oa = am_app_create_with_config_profile(oldp[pi], 0U, &AM_SLAB_WIDGET);
        need(oa != NULL && am_app_register_aot(oa, &vt0) == AM_OK, "old prof"); g_drv.mode = 10;
        for (int k = 0; k < 3; ++k) {
            g_drv.prop_id = pids[k]; g_drv.prop_val = 1;
            if (oldp[pi] == AM_PROFILE_WAVE3_V1) {
                AmEvRec ins; memset(&ins, 0, sizeof(ins)); ins.kind = AM_EV_INSETS; ins.aux_seq = 1U;
                int ph = am_amev_write_header(evbuf, sizeof(evbuf), 0U, 0U, 0U, 2U);
                int p1 = am_amev_write_record(evbuf + ph, sizeof(evbuf) - (size_t)ph, &vp);
                int p2 = am_amev_write_record(evbuf + ph + p1, sizeof(evbuf) - (size_t)(ph + p1), &ins);
                need(am_app_step(oa, evbuf, (size_t)(ph + p1 + p2), &pe, &me) == AM_ERR_INVALID, "w3 rej");
            } else need(step_one(oa, &vp, 0U, 0U, &pe) == AM_ERR_INVALID, "leg rej");
        }
        am_app_destroy(oa);
    }
    puts("[PASS] Wave 26D props 30..32 (am_rt_mk_vnode -> AMBP -> unset + profile/range guards) & AM_EV_LIFECYCLE matrix");
}

static void test_live_ui_v1_runtime(void) {
    need(am_app_create_with_config_profile(3U, 0x3FU, &AM_SLAB_WIDGET) == NULL, "bad profile NULL");
    AmAotVTable vt; memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1U; vt.cap_mask = AM_CAP_NATIVE; vt.schema_desc = g_schema_i59;
    vt.schema_desc_len = sizeof(g_schema_i59); vt.schema_hash = am_schema_hash(g_schema_i59, sizeof(g_schema_i59));
    vt.fn_init = fn_init; vt.fn_update = fn_update; vt.fn_view = fn_view; vt.fn_render_row = fn_render_row;

    static const uint32_t rej_p[2] = { AM_PROFILE_LEGACY_V1, AM_PROFILE_WAVE3_V1 };
    for (int i = 0; i < 2; ++i) {
        AmApp *a = am_app_create_with_config_profile(rej_p[i], 0x3FU, &AM_SLAB_WIDGET);
        need(a != NULL && am_app_profile(a) == rej_p[i] && am_app_register_aot(a, &vt) == AM_ERR_VERIFY, "CAP_NATIVE rej");
        am_app_destroy(a);
    }

    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NATIVE, &AM_SLAB_WIDGET);
    need(app != NULL && am_app_profile(app) == AM_PROFILE_UI_V1 && am_app_register_aot(app, &vt) == AM_OK, "ui_v1 boot");
    AmPatchEnvelope pe; AmMeasureEnvelope me; AmEvRec r; uint8_t evbuf[256];
    memset(&g_drv, 0, sizeof(g_drv)); memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT; r.arg0 = 48; r.arg1 = 390 * 16; r.arg2 = 844 * 16; r.arg3 = 59 * 16; r.arg4 = 34 * 16; r.aux_seq = 1U;
    need(step_one(app, &r, 0U, 0U, &pe) == AM_STATUS_PATCH_PENDING, "0 AMMQ mount");

    uint16_t bf; uint32_t bv, bs, bo, nat_id = 0, root_id = 0, sh_id = 0; int32_t sh_h = -1;
    need(am_ambp_parse_header(pe.patch_bytes, pe.patch_len, &bf, &bv, &bs, &bo) == AM_OK, "hdr");
    for (size_t pos = AM_AMBP_HDR_SIZE; pos < pe.patch_len; ) {
        AmBpOp op; need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK, "op");
        if (op.op == AM_BP_CREATE && op.a == AM_VIEW_NATIVE) nat_id = op.node_id;
        if (op.op == AM_BP_SET_ROOT) root_id = op.node_id;
        if (op.op == AM_BP_PRESENT_STACK && op.a == 1U) sh_id = am_rd_u32(op.payload + 5);
        if (op.op == AM_BP_SET_FRAME && op.node_id == sh_id) sh_h = op.h;
    }
    need(nat_id && root_id && sh_id && sh_h == (844 * 16 - 59 * 16 - AM_SHEET_TOP_MARGIN_Q4)
         && am_app_commit(app, pe.pending_token) == AM_OK, "sheet h == 11696");

    /* Native event -> AM_EFF_NATIVE -> EFFECT_RESULT */
    memset(&r, 0, sizeof(r)); r.kind = AM_EV_NATIVE_EVENT; r.target_node_id = nat_id; r.handler_id = 13U;
    r.arg0 = 77; r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    need(step_one(app, &r, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING
         && g_drv.last_ev_kind == AM_EV_NATIVE_EVENT && g_drv.last_ev_arg0 == 77 && g_drv.last_f7_is_empty_str == 1
         && am_app_commit(app, pe.pending_token) == AM_OK, "native_event");
    const uint8_t *ef = NULL; uint32_t el = 0;
    need(am_app_read_effects(app, &ef, &el) == AM_OK && el > AM_AMEF_HDR_SIZE && ef[AM_AMEF_HDR_SIZE + 4] == AM_EFF_NATIVE, "read eff");
    uint32_t eid = am_rd_u32(ef + AM_AMEF_HDR_SIZE);
    need(am_app_ack_effects(app) == AM_OK && app->pending_async_count == 1U, "ack eff");
    memset(&r, 0, sizeof(r)); r.kind = AM_EV_EFFECT_RESULT; r.arg1_u = eid; r.arg1 = (int32_t)eid;
    r.arg3_u = app->committed_code_epoch; r.arg3 = (int32_t)r.arg3_u;
    need(step_one(app, &r, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING
         && am_app_commit(app, pe.pending_token) == AM_OK && app->pending_async_count == 0U, "eff result");

    /* Silent drop + NATIVE_KIND swap */
    int calls0 = g_drv.update_calls;
    memset(&r, 0, sizeof(r)); r.kind = AM_EV_NATIVE_EVENT; r.target_node_id = root_id; r.handler_id = 13U;
    r.arg0 = 1; r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    need(step_one(app, &r, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING
         && g_drv.update_calls == calls0 && am_app_commit(app, pe.pending_token) == AM_OK, "silent drop");

    memset(&r, 0, sizeof(r)); r.kind = AM_EV_TAP; r.target_node_id = root_id; r.handler_id = 5U;
    r.arg0 = 99; r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    need(step_one(app, &r, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING, "swap");
    bool sd = false, sc = false;
    for (size_t pos = AM_AMBP_HDR_SIZE; pos < pe.patch_len; ) {
        AmBpOp op; need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, pe.patch_bytes, pe.patch_len, &pos, &op) == AM_OK, "swap op");
        if (op.op == AM_BP_DESTROY && op.node_id == nat_id) sd = true;
        if (op.op == AM_BP_CREATE && op.a == AM_VIEW_NATIVE && op.node_id != nat_id) sc = true;
    }
    need(sd && sc && am_app_commit(app, pe.pending_token) == AM_OK, "DESTROY+CREATE");

    /* Negative modes & Sec. 3.1 capacity guards */
    r.arg0 = 0; r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    static const struct { int mode, rc; } mcases[5] = { {1,AM_ERR_INVALID}, {2,AM_ERR_INVALID}, {3,AM_ERR_INVALID}, {7,AM_ERR_INVALID}, {5,AM_ERR_OOM} };
    for (int i = 0; i < 5; ++i) { g_drv.mode = mcases[i].mode; need(step_one(app, &r, app->committed_view_epoch, app->committed_frame_seq, &pe) == mcases[i].rc, "neg mode"); }
    g_drv.mode = 4; need(step_one(app, &r, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING && am_app_commit(app, pe.pending_token) == AM_OK, "8192B ok");
    g_drv.mode = 6; r.arg3_u = app->committed_view_epoch; r.arg3 = (int32_t)r.arg3_u;
    need(step_one(app, &r, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_ERR_OOM, ">32KiB OOM");

    /* AM_EV_LIFECYCLE decode/live/negative checks */
    AmEvRec lc; AmEvHdr dh; AmEvRec dr[4]; memset(&lc, 0, sizeof(lc));
    lc.kind = AM_EV_LIFECYCLE; lc.arg0 = AM_LIFECYCLE_BACKGROUND; lc.arg3_u = app->committed_code_epoch; lc.arg3 = (int32_t)lc.arg3_u;
    size_t ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &lc);
    need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_OK && dr[0].kind == AM_EV_LIFECYCLE
         && dr[0].arg0 == AM_LIFECYCLE_BACKGROUND
         && am_amev_decode_profile(AM_PROFILE_WAVE3_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID, "lc decode");
    g_drv.mode = 0;
    need(step_one(app, &lc, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_STATUS_PATCH_PENDING
         && g_drv.last_ev_kind == AM_EV_LIFECYCLE && g_drv.last_ev_arg0 == AM_LIFECYCLE_BACKGROUND && am_app_commit(app, pe.pending_token) == AM_OK, "lc live");
    lc.arg3_u = app->committed_code_epoch + 99U; lc.arg3 = (int32_t)lc.arg3_u;
    need(step_one(app, &lc, app->committed_view_epoch, app->committed_frame_seq, &pe) == AM_ERR_INVALID, "lc bad ce");
    lc.arg3_u = app->committed_code_epoch; lc.arg3 = (int32_t)lc.arg3_u;
    for (int m = 0; m < 5; ++m) {
        AmEvRec b = lc; b.arg0 = m == 0 ? 5 : AM_LIFECYCLE_FOREGROUND;
        if (m == 1) b.target_node_id = 1U; else if (m == 2) b.handler_id = 1U;
        else if (m == 3) { b.arg1 = 1; b.arg1_u = 1U; } else if (m == 4) b.aux_seq = 1U;
        ll = enc_ev(evbuf, sizeof(evbuf), app->committed_view_epoch, app->committed_frame_seq, &b);
        need(am_amev_decode_profile(AM_PROFILE_UI_V1, evbuf, ll, &dh, dr, 4) == AM_ERR_INVALID, "lc bad field");
    }
    lc.arg0 = AM_LIFECYCLE_FOREGROUND;
    int mh = am_amev_write_header(evbuf, sizeof(evbuf), 0U, app->committed_view_epoch, app->committed_frame_seq, 2U);
    int m1 = am_amev_write_record(evbuf + mh, sizeof(evbuf) - (size_t)mh, &lc);
    int m2 = am_amev_write_record(evbuf + mh + m1, sizeof(evbuf) - (size_t)(mh + m1), &lc);
    need(mh > 0 && m1 > 0 && m2 > 0 && am_app_step(app, evbuf, (size_t)(mh + m1 + m2), &pe, &me) == AM_ERR_INVALID, "lc multi");

    am_app_destroy(app);
    puts("[PASS] Live AM_PROFILE_UI_V1 runtime: AM_VIEW_NATIVE, sheet 864 Q4, AM_EFF_NATIVE, silent drop, kind swap, Sec. 3.1 OOM guards, AM_EV_LIFECYCLE");
    test_reset_bound_covers_scroll_restore(&vt);
    test_wave26d_vnode_and_lifecycle(&vt);
}

int main(void) {
    test_golden_amev_and_eff_and_writer();
    test_live_ui_v1_runtime();
    puts("\n[PASS] Slice M1 AM_PROFILE_UI_V1 Core Acceptance Suite");
    return 0;
}
