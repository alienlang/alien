/*
 * tests/touch/test_wave3_amev_validation.c -- C-side mirror of pure Alien
 * tests/touch/test_wave3_amev_validation.aln: raw AMEV v1 wire decoding under
 * LEGACY_V1 / WAVE3_V1 / UI_V1, DEEP_LINK route grammar, and live Wave 3
 * Sec. A.5.3/A.5.4 paired [VIEWPORT, INSETS] and DEEP_LINK admission parity.
 */
#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "../../ext/touch/core/am_runtime.h"

static int g_fails = 0;

static size_t build_rec(uint8_t *buf, size_t cap, uint8_t kind, uint32_t tid, uint32_t hid,
                        uint32_t ts, int64_t a0, uint32_t a1, int32_t a2, uint32_t a3,
                        uint32_t a4, uint32_t aux, const char *txt, uint16_t slen) {
    size_t need = (size_t)AM_AMEV_REC_HDR_SIZE + (size_t)slen;
    assert(cap >= need);
    buf[0] = kind; buf[1] = 0; am_wr_u16(buf + 2, slen);
    am_wr_u32(buf + 4, tid); am_wr_u32(buf + 8, hid); am_wr_u32(buf + 12, ts);
    am_wr_i64(buf + 16, a0); am_wr_u32(buf + 24, a1);
    uint32_t a2u; memcpy(&a2u, &a2, 4); am_wr_u32(buf + 28, a2u);
    am_wr_u32(buf + 32, a3); am_wr_u32(buf + 36, a4); am_wr_u32(buf + 40, aux);
    if (slen != 0) memcpy(buf + 44, txt, slen);
    return need;
}

static size_t build_amev(uint8_t *buf, size_t cap, uint16_t flags, uint32_t vep, uint32_t seq,
                         uint32_t cnt, const uint8_t *recs, size_t rlen) {
    assert(cap >= AM_AMEV_HDR_SIZE + rlen);
    am_wr_u32(buf, AM_MAGIC_AMEV); am_wr_u16(buf + 4, AM_PROTO_VERSION); am_wr_u16(buf + 6, flags);
    am_wr_u32(buf + 8, vep); am_wr_u32(buf + 12, seq); am_wr_u32(buf + 16, cnt);
    if (rlen > 0U && recs != NULL) memcpy(buf + 20, recs, rlen);
    return AM_AMEV_HDR_SIZE + rlen;
}

static size_t make_one(uint8_t *buf, size_t cap, uint8_t kind, uint32_t tid, uint32_t hid,
                       uint32_t ts, int64_t a0, uint32_t a1, int32_t a2, uint32_t a3,
                       uint32_t a4, uint32_t aux, const char *txt, uint16_t slen) {
    uint8_t rec[2200];
    size_t rl = build_rec(rec, sizeof(rec), kind, tid, hid, ts, a0, a1, a2, a3, a4, aux, txt, slen);
    return build_amev(buf, cap, 0, 7, 0, 1U, rec, rl);
}

static void check_i64(const char *label, int64_t got, int64_t want) {
    if (got != want) {
        fprintf(stderr, "[FAIL] %s: want=%lld got=%lld\n", label, (long long)want, (long long)got);
        g_fails++;
    }
}

static void test_amev_profile_matrix(void) {
    static const struct {
        const char *label; uint32_t prof; uint8_t kind; uint32_t tid, hid;
        int64_t a0; uint32_t a1; int32_t a2; uint32_t a3, a4, aux; const char *txt; int want;
    } cases[] = {
        /* Positive Wave 3 cases */
        {"SWIPE ok", AM_PROFILE_WAVE3_V1, 11, 101, 202, 800, 2, 0, 7, 150, 0, NULL, AM_OK},
        {"REFRESH ok", AM_PROFILE_WAVE3_V1, 12, 55, 77, 1024, 0, 0, 7, 0, 0, NULL, AM_OK},
        {"INSETS ok", AM_PROFILE_WAVE3_V1, 13, 0, 0, 0, 48, 48, 128, 0, 42, NULL, AM_OK},
        {"DEEP_LINK ok", AM_PROFILE_WAVE3_V1, 14, 0, 0, 0, 0, 0, 7, 0, 0, "/foo/bar_1-baz", AM_OK},
        {"LONG_PRESS ok", AM_PROFILE_WAVE3_V1, 3, 101, 202, 0, 0, 0, 7, 0, 0, NULL, AM_OK},
        {"NAV_POP ok", AM_PROFILE_WAVE3_V1, 7, 0, 0, 0, 0, 0, 7, 0, 0, NULL, AM_OK},
        /* Legacy rejects Wave 3 kinds & hole 10 */
        {"leg SWIPE", AM_PROFILE_LEGACY_V1, 11, 101, 202, 800, 2, 0, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"leg REFRESH", AM_PROFILE_LEGACY_V1, 12, 55, 77, 1024, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"leg INSETS", AM_PROFILE_LEGACY_V1, 13, 0, 0, 0, 48, 48, 128, 0, 42, NULL, AM_ERR_INVALID},
        {"leg DEEP_LINK", AM_PROFILE_LEGACY_V1, 14, 0, 0, 0, 0, 0, 7, 0, 0, "/x", AM_ERR_INVALID},
        {"leg hole10", AM_PROFILE_LEGACY_V1, 10, 0, 0, 0, 0, 0, 0, 0, 0, NULL, AM_ERR_INVALID},
        {"w3 hole10", AM_PROFILE_WAVE3_V1, 10, 0, 0, 0, 0, 0, 0, 0, 0, NULL, AM_ERR_INVALID},
        /* SWIPE negative + boundary */
        {"SWIPE tid=0", AM_PROFILE_WAVE3_V1, 11, 0, 202, 800, 2, 0, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"SWIPE hid=0", AM_PROFILE_WAVE3_V1, 11, 101, 0, 800, 2, 0, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"SWIPE dir=0", AM_PROFILE_WAVE3_V1, 11, 101, 202, 800, 0, 0, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"SWIPE dir=5", AM_PROFILE_WAVE3_V1, 11, 101, 202, 800, 5, 0, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"SWIPE <768", AM_PROFILE_WAVE3_V1, 11, 101, 202, 767, 2, 0, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"SWIPE a<2b", AM_PROFILE_WAVE3_V1, 11, 101, 202, 800, 2, 500, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"SWIPE sign", AM_PROFILE_WAVE3_V1, 11, 101, 202, -800, 2, 0, 7, 150, 0, NULL, AM_ERR_INVALID},
        {"SWIPE ms=0", AM_PROFILE_WAVE3_V1, 11, 101, 202, 800, 2, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"SWIPE ms=501", AM_PROFILE_WAVE3_V1, 11, 101, 202, 800, 2, 0, 7, 501, 0, NULL, AM_ERR_INVALID},
        {"SWIPE aux", AM_PROFILE_WAVE3_V1, 11, 101, 202, 800, 2, 0, 7, 150, 1, NULL, AM_ERR_INVALID},
        {"SWIPE 768 ok", AM_PROFILE_WAVE3_V1, 11, 101, 202, 768, 2, 384, 7, 150, 0, NULL, AM_OK},
        {"SWIPE left", AM_PROFILE_WAVE3_V1, 11, 1, 2, -800, 1, 0, 7, 50, 0, NULL, AM_OK},
        {"SWIPE up", AM_PROFILE_WAVE3_V1, 11, 1, 2, 0, 3, -800, 7, 50, 0, NULL, AM_OK},
        {"SWIPE down", AM_PROFILE_WAVE3_V1, 11, 1, 2, 0, 4, 800, 7, 50, 0, NULL, AM_OK},
        /* REFRESH negative + ok */
        {"REF tid=0", AM_PROFILE_WAVE3_V1, 12, 0, 77, 1024, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"REF hid=0", AM_PROFILE_WAVE3_V1, 12, 55, 0, 1024, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"REF <1024", AM_PROFILE_WAVE3_V1, 12, 55, 77, 1023, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"REF a1!=0", AM_PROFILE_WAVE3_V1, 12, 55, 77, 1024, 1, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"REF a2!=0", AM_PROFILE_WAVE3_V1, 12, 55, 77, 1024, 0, 1, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"REF aux!=0", AM_PROFILE_WAVE3_V1, 12, 55, 77, 1024, 0, 0, 7, 0, 1, NULL, AM_ERR_INVALID},
        {"REF a4!=0", AM_PROFILE_WAVE3_V1, 12, 55, 77, 1024, 0, 0, 7, 1, 0, NULL, AM_ERR_INVALID},
        /* INSETS negative */
        {"INS tid!=0", AM_PROFILE_WAVE3_V1, 13, 1, 0, 0, 0, 0, 0, 0, 42, NULL, AM_ERR_INVALID},
        {"INS hid!=0", AM_PROFILE_WAVE3_V1, 13, 0, 1, 0, 0, 0, 0, 0, 42, NULL, AM_ERR_INVALID},
        {"INS a0!=0", AM_PROFILE_WAVE3_V1, 13, 0, 0, 1, 0, 0, 0, 0, 42, NULL, AM_ERR_INVALID},
        {"INS neg", AM_PROFILE_WAVE3_V1, 13, 0, 0, 0, 0, -1, 0, 0, 42, NULL, AM_ERR_INVALID},
        {"INS a4!=0", AM_PROFILE_WAVE3_V1, 13, 0, 0, 0, 0, 0, 0, 1, 42, NULL, AM_ERR_INVALID},
        {"INS aux=0", AM_PROFILE_WAVE3_V1, 13, 0, 0, 0, 0, 0, 0, 0, 0, NULL, AM_ERR_INVALID},
        /* DEEP_LINK negative + ok */
        {"DL tid!=0", AM_PROFILE_WAVE3_V1, 14, 1, 0, 0, 0, 0, 7, 0, 0, "/x", AM_ERR_INVALID},
        {"DL hid!=0", AM_PROFILE_WAVE3_V1, 14, 0, 1, 0, 0, 0, 7, 0, 0, "/x", AM_ERR_INVALID},
        {"DL a0!=0", AM_PROFILE_WAVE3_V1, 14, 0, 0, 1, 0, 0, 7, 0, 0, "/x", AM_ERR_INVALID},
        {"DL empty", AM_PROFILE_WAVE3_V1, 14, 0, 0, 0, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"DL aux!=0", AM_PROFILE_WAVE3_V1, 14, 0, 0, 0, 0, 0, 7, 0, 1, "/x", AM_ERR_INVALID},
        {"DL ok /x", AM_PROFILE_WAVE3_V1, 14, 0, 0, 0, 0, 0, 7, 0, 0, "/x", AM_OK},
        /* LONG_PRESS, NAV_POP, TIMER, EFFECT_RESULT tightening & UI_V1 */
        {"w3 LP tid=0", AM_PROFILE_WAVE3_V1, 3, 0, 202, 0, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"w3 LP hid=0", AM_PROFILE_WAVE3_V1, 3, 101, 0, 0, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"w3 LP a0!=0", AM_PROFILE_WAVE3_V1, 3, 101, 202, 1, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"leg LP ok", AM_PROFILE_LEGACY_V1, 3, 101, 202, 1, 0, 0, 7, 0, 0, NULL, AM_OK},
        {"w3 NP tid", AM_PROFILE_WAVE3_V1, 7, 1, 0, 0, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"w3 NP dep", AM_PROFILE_WAVE3_V1, 7, 0, 0, 0, 9, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"leg NP ok", AM_PROFILE_LEGACY_V1, 7, 1, 0, 0, 0, 0, 7, 0, 0, NULL, AM_OK},
        {"w3 TMR tid", AM_PROFILE_WAVE3_V1, 8, 1, 0, 0, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"w3 EFF hid", AM_PROFILE_WAVE3_V1, 9, 0, 1, 0, 0, 0, 7, 0, 0, NULL, AM_ERR_INVALID},
        {"leg TMR ok", AM_PROFILE_LEGACY_V1, 8, 1, 0, 0, 0, 0, 7, 0, 0, NULL, AM_OK},
        {"leg EFF ok", AM_PROFILE_LEGACY_V1, 9, 0, 1, 0, 0, 0, 7, 0, 0, NULL, AM_OK},
        {"UI_V1 SWIPE", AM_PROFILE_UI_V1, 11, 1, 2, 800, 2, 0, 7, 50, 0, NULL, AM_OK},
        {"UI_V1 INSETS", AM_PROFILE_UI_V1, 13, 0, 0, 0, 32, 32, 480, 0, 1, NULL, AM_OK},
        {"UI_V1 hole10", AM_PROFILE_UI_V1, 10, 0, 0, 0, 0, 0, 0, 7, 0, NULL, AM_ERR_INVALID},
        {"UI_V1 TMR", AM_PROFILE_UI_V1, 8, 1, 0, 0, 0, 0, 0, 7, 0, NULL, AM_ERR_INVALID}
    };
    uint8_t buf[256]; AmEvHdr hdr; AmEvRec recs[4];
    for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        uint16_t sl = cases[i].txt ? (uint16_t)strlen(cases[i].txt) : 0U;
        size_t n = make_one(buf, sizeof(buf), cases[i].kind, cases[i].tid, cases[i].hid, 0,
                            cases[i].a0, cases[i].a1, cases[i].a2, cases[i].a3, cases[i].a4, cases[i].aux, cases[i].txt, sl);
        check_i64(cases[i].label, am_amev_decode_profile(cases[i].prof, buf, n, &hdr, recs, 4), cases[i].want);
    }
}

static void test_deep_link_grammar_and_length(void) {
    static const struct { const char *s; bool ok; } routes[] = {
        {"/", true}, {"/a", true}, {"/A-Z0-9_-", true}, {"/a/b/c", true}, {"/foo_bar-baz/quux-1", true},
        {"/abcdefghijklmnopqrstuvwxyz01234567-89_abcdefghij", true},
        {"", false}, {"foo", false}, {"/a/", false}, {"//a", false}, {"/a.b", false},
        {"/a b", false}, {"/a%20b", false}, {"/a?q=1", false}, {"/a#x", false}, {"//", false}
    };
    for (size_t i = 0; i < sizeof(routes) / sizeof(routes[0]); ++i)
        check_i64(routes[i].s, am_deep_link_route_valid((const uint8_t *)routes[i].s, (uint32_t)strlen(routes[i].s)), routes[i].ok);
    const char non_ascii[2] = { '/', (char)0xC8 };
    check_i64("non-ascii", am_deep_link_route_valid((const uint8_t *)non_ascii, 2), 0);

    uint8_t buf[2300]; AmEvHdr hdr; AmEvRec recs[4];
    static char r2049[2049]; r2049[0] = '/'; memset(r2049 + 1, 'a', 2048);
    size_t n48 = make_one(buf, sizeof(buf), 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, routes[5].s, (uint16_t)strlen(routes[5].s));
    check_i64("DL 48B", am_amev_decode_profile(AM_PROFILE_WAVE3_V1, buf, n48, &hdr, recs, 4), AM_OK);
    size_t n2049 = make_one(buf, sizeof(buf), 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, r2049, 2049U);
    check_i64("DL 2049B", am_amev_decode_profile(AM_PROFILE_WAVE3_V1, buf, n2049, &hdr, recs, 4), AM_ERR_INVALID);
    check_i64("route 2049B", am_deep_link_route_valid((const uint8_t *)r2049, 2049U), 0);
    size_t n2048 = make_one(buf, sizeof(buf), 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, r2049, 2048U);
    check_i64("DL 2048B", am_amev_decode_profile(AM_PROFILE_WAVE3_V1, buf, n2048, &hdr, recs, 4), AM_OK);
    check_i64("route 2048B", am_deep_link_route_valid((const uint8_t *)r2049, 2048U), 1);
}

static const uint8_t W3_SCHEMA_DESC[3] = { 0, 0, 2 };
static int w3_init(AmExecCtx *c, AmVal *o) { (void)c; *o = am_val_from_i59(0); return AM_OK; }
static int w3_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    int64_t s = 0; if (!am_val_get_i64(st, &s)) return AM_ERR_INVALID;
    int err = 0; uint32_t k = am_rt_struct_tag_of(ctx, ev, &err) & 0xFFFFU; if (err) return err;
    int64_t ic = s / 1000000, ec = (s / 1000) % 1000 + 1, rl = s % 1000;
    if (k == AM_EV_INSETS) ic++;
    else if (k == AM_EV_DEEP_LINK) {
        const uint8_t *sp = NULL; uint32_t sl = 0;
        if (am_val_get_str(ctx, am_rt_struct_get(ctx, ev, 7, &err), &sp, &sl)) rl = (int64_t)sl;
    }
    *out = am_rt_mk_pair(ctx, am_val_from_i59(ic * 1000000 + ec * 1000 + rl), AM_NIL, &err); return err;
}
static int w3_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    (void)st; int err = 0; AmVal sv[17];
    for (int i = 0; i < 17; ++i) sv[i] = am_val_from_i59(0);
    sv[0] = sv[1] = sv[13] = am_val_from_i59(-1); sv[3] = sv[5] = am_val_from_i59(AM_Q4_COORD_MAX);
    sv[12] = am_val_from_i59(1); sv[14] = am_val_from_i59(3); sv[16] = am_val_from_i59(255);
    AmVal sty = am_rt_mk_vec(ctx, sv, 17, &err);
    AmVal bs = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_SWIPE), am_val_from_i59(11), &err);
    AmVal br = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_REFRESH), am_val_from_i59(12), &err);
    AmVal ba[7] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2), AM_NIL, am_rt_mk_vec(ctx, &bs, 1, &err), AM_NIL, sty, AM_NIL };
    AmVal sa[7] = { am_val_from_i59(AM_VIEW_SCROLL_VIEW), am_val_from_i59(3), AM_NIL, am_rt_mk_vec(ctx, &br, 1, &err), AM_NIL, sty, AM_NIL };
    AmVal ks[2] = { am_rt_mk_vnode(ctx, ba, 7, &err), am_rt_mk_vnode(ctx, sa, 7, &err) };
    AmVal ra[7] = { am_val_from_i59(AM_VIEW_VSTACK), am_val_from_i59(1), AM_NIL, AM_NIL, am_rt_mk_vec(ctx, ks, 2, &err), sty, AM_NIL };
    *out = am_rt_mk_vnode(ctx, ra, 7, &err); return err;
}

static size_t build_vp_insets(uint8_t *out, size_t cap, uint32_t vep, uint32_t seq, uint32_t ts, uint32_t gen, int32_t kb) {
    uint8_t recs[128];
    size_t r0 = build_rec(recs, sizeof(recs), 1, 0, 0, ts, 32, 6240, 13504, 944, 544, gen, NULL, 0);
    size_t r1 = build_rec(recs + r0, sizeof(recs) - r0, 13, 0, 0, ts, 0, 160, 240, (uint32_t)kb, 0, gen, NULL, 0);
    return build_amev(out, cap, 0, vep, seq, 2U, recs, r0 + r1);
}

static void runtime_w3_tests(void) {
    AmAotVTable vt; memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1U; vt.schema_desc = W3_SCHEMA_DESC; vt.schema_desc_len = 3U;
    vt.schema_hash = am_schema_hash(W3_SCHEMA_DESC, 3U);
    vt.fn_init = w3_init; vt.fn_update = w3_update; vt.fn_view = w3_view;
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_WAVE3_V1, 0U, &AM_SLAB_COMPACT);
    if (!app) { g_fails++; return; }
    check_i64("register_aot", am_app_register_aot(app, &vt), AM_OK);

    AmPatchEnvelope pe; AmMeasureEnvelope me; uint8_t buf[256], rec[128];
    check_i64("pre-mount empty", am_app_step(app, buf, build_amev(buf, sizeof(buf), 0, 0, 0, 0, NULL, 0), &pe, &me), AM_ERR_INVALID);
    check_i64("pre-mount VP", am_app_step(app, buf, make_one(buf, sizeof(buf), 1, 0, 0, 10, 32, 6240, 13504, 944, 544, 1, NULL, 0), &pe, &me), AM_ERR_INVALID);
    check_i64("pre-mount DL", am_app_step(app, buf, make_one(buf, sizeof(buf), 14, 0, 0, 10, 0, 0, 0, 1, 0, 0, "/photo/42", 9), &pe, &me), AM_ERR_INVALID);
    check_i64("hole 10 step", am_app_step(app, buf, make_one(buf, sizeof(buf), 10, 0, 0, 10, 0, 0, 0, 0, 0, 0, NULL, 0), &pe, &me), AM_ERR_INVALID);

    size_t np = build_vp_insets(buf, sizeof(buf), 0, 0, 10, 1, 4800);
    check_i64("mount step", am_app_step(app, buf, np, &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("abort", am_app_abort(app, pe.pending_token, AM_ABORT_VALIDATION), AM_OK);
    int64_t sv = 0; am_val_get_i64(app->committed_state, &sv);
    check_i64("has_tree=0", app->has_tree ? 1 : 0, 0); check_i64("state=0", sv, 0);
    check_i64("mount 2", am_app_step(app, buf, np, &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("commit", am_app_commit(app, pe.pending_token), AM_OK);

    am_val_get_i64(app->committed_state, &sv); check_i64("insets once", sv / 1000000, 1);
    const AmTreeHdr *th = am_tree_hdr(app->tree_buf[app->tree_active]);
    const AmTNode *tn = am_tree_nodes(app->tree_buf[app->tree_active]);
    check_i64("main_root", th->main_root != 0U, 1);
    if (th->main_root) {
        const AmTNode *r = &tn[th->main_root - 1U];
        check_i64("rx", r->x, 160); check_i64("ry", r->y, 944); check_i64("rw", r->w, 5840); check_i64("rh", r->h, 7760);
    }
    check_i64("env_off", th->env_off != 0U, 1);
    if (th->env_off) {
        const AmWave3EnvBlock *eb = (const AmWave3EnvBlock *)(const void *)(app->tree_buf[app->tree_active] + th->env_off);
        check_i64("eb sl", eb->safe_left, 160); check_i64("eb sr", eb->safe_right, 240); check_i64("eb kb", eb->keyboard_bot, 4800);
    }

    uint32_t vep = app->committed_view_epoch, seq = app->committed_frame_seq;
    check_i64("same-gen chg", am_app_step(app, buf, build_vp_insets(buf, sizeof(buf), vep, seq, 20, 1, 0), &pe, &me), AM_ERR_MEASURE_ENV);
    check_i64("gen=2 step", am_app_step(app, buf, build_vp_insets(buf, sizeof(buf), vep, seq, 21, 2, 0), &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("gen=2 commit", am_app_commit(app, pe.pending_token), AM_OK);
    check_i64("recovery", am_app_emit_recovery_reset(app, &pe), AM_STATUS_PATCH_PENDING);
    check_i64("recovery commit", am_app_commit(app, pe.pending_token), AM_OK);
    check_i64("rec sl", app->committed_vp.safe_left, 160); check_i64("rec sr", app->committed_vp.safe_right, 240);
    vep = app->committed_view_epoch; seq = app->committed_frame_seq;

    size_t rdl = build_rec(rec, sizeof(rec), 14, 0, 0, 30, 0, 0, 0, 1, 0, 0, "/photo/42", 9);
    check_i64("DL stale", am_app_step(app, buf, build_amev(buf, sizeof(buf), 0, vep + 5U, seq, 1U, rec, rdl), &pe, &me), AM_ERR_INVALID);
    size_t rdl2 = build_rec(rec, sizeof(rec), 14, 0, 0, 30, 0, 0, 0, 99, 0, 0, "/photo/42", 9);
    check_i64("DL bad ce", am_app_step(app, buf, build_amev(buf, sizeof(buf), 0, vep, seq, 1U, rec, rdl2), &pe, &me), AM_ERR_INVALID);
    rdl = build_rec(rec, sizeof(rec), 14, 0, 0, 30, 0, 0, 0, 1, 0, 0, "/photo/42", 9);
    check_i64("DL ok step", am_app_step(app, buf, build_amev(buf, sizeof(buf), 0, vep, seq, 1U, rec, rdl), &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("DL ok commit", am_app_commit(app, pe.pending_token), AM_OK);
    am_val_get_i64(app->committed_state, &sv); check_i64("DL route len", sv % 1000, 9);
    am_app_destroy(app);
}

int main(void) {
    test_amev_profile_matrix();
    test_deep_link_grammar_and_length();
    runtime_w3_tests();
    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] Wave 3 AMEV + runtime validation (C): %d failure(s)\n", g_fails);
        return 1;
    }
    puts("[PASS] Wave 3 AMEV + runtime admission parity: C");
    return 0;
}
