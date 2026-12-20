/*
 * tests/touch/test_r15_regress.c -- R15/R16 audit regressions for the iOS C11
 * host adapter (C-2 destroyed targets, H-2 list-window geometry, M-4/M-6 text
 * edits & callback busy, MEDIUM-2 window order, R16 refill emptied parent,
 * HIGH-2 measure_text re-entry & deferred destroy).
 */
#include "AMUIKitMockRuntime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int g_checks = 0;
static uint8_t g_patch[65536];

static void need(bool ok, const char *what) {
    g_checks++;
    if (!ok) { fprintf(stderr, "[FAIL] R15 regress: %s\n", what); exit(1); }
}

static int apply(AmIosHost *h, const uint8_t *b, uint32_t n) {
    bool reset = false; AmPatchEnvelope e; am_memset(&e, 0, sizeof(e));
    e.patch_bytes = b; e.patch_len = n; e.measure_env_gen = 1;
    return am_ios_host_apply_patch(h, &e, &reset);
}

static AmIosHost *fresh_host(AmMockUIKit *m, AMUIKitOps *o) {
    am_mock_uikit_init(m); *o = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create(0, o, m); need(h != NULL, "host create"); return h;
}

static const AmMockView *find_kind(const AmMockUIKit *m, AmViewKind k) {
    for (uint32_t i = 0; i < AM_MOCK_MAX_VIEWS; ++i)
        if (m->views[i].alive && m->views[i].kind == k) return &m->views[i];
    return NULL;
}

static size_t read_file(const char *p, uint8_t *b, size_t cap) {
    FILE *f = fopen(p, "rb"); need(f != NULL, "open");
    size_t n = fread(b, 1, cap, f); need(n > 0 && feof(f) && !ferror(f) && fclose(f) == 0, "read");
    return n;
}

static void test_c2_and_h2(AmMockUIKit *m) {
    static const struct { uint8_t op, kind, after; } c2[6] = {
        {AM_BP_LIST_WINDOW, AM_VIEW_LAZY_LIST, 0}, {AM_BP_SCROLL_TO, AM_VIEW_LAZY_LIST, 0},
        {AM_BP_SCROLL_TO, AM_VIEW_SCROLL_VIEW, 0}, {AM_BP_SCROLL_RESTORE, AM_VIEW_SCROLL_VIEW, 0},
        {AM_BP_LIST_WINDOW, AM_VIEW_LAZY_LIST, AM_VIEW_TEXT}, {AM_BP_SCROLL_TO, AM_VIEW_LAZY_LIST, AM_VIEW_BOX}
    };
    for (int i = 0; i < 6; ++i) {
        AMUIKitOps o; AmIosHost *h = fresh_host(m, &o); AmPw w;
        am_pw_begin(&w, g_patch, sizeof(g_patch), false); am_pw_create(&w, 1, c2[i].kind);
        if (c2[i].op == AM_BP_LIST_WINDOW) am_pw_list_window(&w, 1, 42, 10, 0, 0, 640, 6400, 0, 0, 0, 0);
        else if (c2[i].op == AM_BP_SCROLL_TO) am_pw_scroll_to(&w, 1, 320, 1);
        else am_pw_scroll_restore(&w, 1, 160, 1);
        am_pw_destroy(&w, 1);
        if (c2[i].after) { am_pw_create(&w, 1, c2[i].after); am_pw_set_root(&w, 1); am_pw_frame(&w, 1, 0, 0, 1600, 1600); }
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
        need(apply(h, g_patch, w.len) == AM_OK, "C-2 apply");
        const AmMockView *v = am_mock_uikit_find(m, 1);
        if (!c2[i].after) need(am_ios_host_live_count(h) == 0U && (!v || !v->alive), "C-2 dead");
        else need(am_ios_host_live_count(h) == 1U && v && v->kind == (AmViewKind)c2[i].after, "C-2 kind");
        am_ios_host_destroy(h);
    }
    puts("[PASS] C-2: Pass 2 skips window/scroll ops on nodes destroyed later in the patch");

    static const struct { uint32_t tot, f, e; int32_t ih; int64_t ch, org; } h2[10] = {
        {10,0,2,800,INT64_MAX,INT64_MIN}, {10,0,2,800,8000,INT64_MIN}, {10,0,2,800,INT64_MIN,INT64_MAX},
        {10,0,2,800,8000,INT64_MAX}, {10,0,2,INT32_MIN,8000,0}, {10,0,2,INT32_MAX,8000,0},
        {UINT32_MAX,0,2,800,INT64_MAX,0}, {10,0,11,800,8000,0}, {10,5,7,800,8000,0}, {10,0,2,800,8000,0}
    };
    for (int i = 0; i < 10; ++i) {
        AMUIKitOps o; AmIosHost *h = fresh_host(m, &o); AmPw w;
        am_pw_begin(&w, g_patch, sizeof(g_patch), false); am_pw_create(&w, 1, AM_VIEW_LAZY_LIST);
        am_pw_set_root(&w, 1); am_pw_frame(&w, 1, 0, 0, 1600, 1600);
        uint32_t rows = (h2[i].e >= h2[i].f && h2[i].e - h2[i].f <= 16U) ? h2[i].e - h2[i].f : 0U;
        for (uint32_t k = 0; k < rows; ++k) {
            am_pw_create(&w, 2U + k, AM_VIEW_TEXT); am_pw_insert_child(&w, 1, 2U + k, k);
            am_pw_frame(&w, 2U + k, 0, (int32_t)am_clamp_i64((int64_t)k * h2[i].ih, 0, AM_Q4_COORD_MAX),
                        1600, (int32_t)am_clamp_i64(h2[i].ih, 0, AM_Q4_COORD_MAX));
        }
        am_pw_list_window(&w, 1, 42, h2[i].tot, h2[i].f, h2[i].e, h2[i].ih, h2[i].ch, h2[i].org, 0, 0, 0);
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
        if (i < 9) need(apply(h, g_patch, w.len) == AM_ERR_INVALID && m->mutation_calls == 0U, "H-2 bad");
        else need(apply(h, g_patch, w.len) == AM_OK, "H-2 legal");
        am_ios_host_destroy(h);
    }
    const int64_t ext[7] = {INT64_MIN, INT64_MIN + 1, -1, 0, 1, INT64_MAX - 1, INT64_MAX};
    int64_t sink = 0;
    for (int a = 0; a < 7; ++a) for (int b = 0; b < 7; ++b) for (int c = 0; c < 7; ++c) {
        int64_t base = am_lazy_logical_base_q4(ext[a], ext[b], ext[c], 16); need(base >= 0, "base>=0"); sink ^= base;
        for (int d = 0; d < 7; ++d)
            sink += am_lazy_is_viewport_covered(ext[a], ext[b], ext[c], ext[d], am_lazy_phys_surface_q4(48),
                                                ext[(a + d) % 7], ext[(b + c) % 7]) ? 1 : 0;
    }
    (void)sink; need(am_lazy_logical_base_q4(0, 0, 6400, 16) == 0, "small base 0");
    puts("[PASS] H-2: OP_LIST_WINDOW range checks precede the overflow-free lazy-list math");
}

#ifndef ALIEN_TOUCH_RELEASE
static AmIosHost *g_reentry_host;
static int g_rr_rc = 12345, g_ra_rc = 12345;
static int (*g_mock_sf)(void *, uint32_t, int32_t, int32_t, int32_t, int32_t);
static int reentrant_sf(void *ctx, uint32_t id, int32_t x, int32_t y, int32_t w, int32_t h) {
    static const uint8_t junk[64];
    if (g_reentry_host != NULL) {
        AmReloadAuth auth; uint8_t mac[32]; am_memset(&auth, 0, sizeof(auth)); am_memset(mac, 0xA5, sizeof(mac));
        g_rr_rc = am_ios_host_hot_reload(g_reentry_host, junk, sizeof(junk), NULL, 0);
        g_ra_rc = am_ios_host_hot_reload_authenticated(g_reentry_host, &auth, junk, sizeof(junk), NULL, 0, mac);
        for (size_t i = 0; i < sizeof(mac); ++i) need(mac[i] == 0U, "zero mac");
        g_reentry_host = NULL;
    }
    return g_mock_sf(ctx, id, x, y, w, h);
}
#endif

static void test_m4_reload_and_text(AmMockUIKit *m, const char *fixture) {
#ifndef ALIEN_TOUCH_RELEASE
    am_mock_uikit_init(m); AMUIKitOps o0 = am_mock_uikit_ops(); g_mock_sf = o0.set_frame; o0.set_frame = reentrant_sf;
    AmIosHost *hr = am_ios_host_create(0, &o0, m); need(hr != NULL, "reent host");
    AmPw wr; am_pw_begin(&wr, g_patch, sizeof(g_patch), false);
    am_pw_create(&wr, 1, AM_VIEW_BOX); am_pw_set_root(&wr, 1); am_pw_frame(&wr, 1, 0, 0, 1600, 1600);
    am_pw_finish(&wr, AMBP_FLAG_FULL_RESET, 1, 1); g_reentry_host = hr;
    need(apply(hr, g_patch, wr.len) == AM_OK && g_rr_rc == AM_ERR_BUSY && g_ra_rc == AM_ERR_BUSY, "M-4 busy");
    am_ios_host_destroy(hr);
    puts("[PASS] M-4: hot reload from a host callback is refused with AM_ERR_BUSY");
#else
    puts("[SKIP] M-4 reload busy: hot reload is absent from ALIEN_TOUCH_RELEASE");
#endif
    AMUIKitOps o; AmIosHost *h = fresh_host(m, &o); AmPw w;
    am_pw_begin(&w, g_patch, sizeof(g_patch), false); am_pw_create(&w, 1, AM_VIEW_TEXT_FIELD);
    am_pw_set_root(&w, 1); am_pw_set_i32(&w, 1, AM_PROP_FIELD_ID, 7);
    am_pw_set_str(&w, 1, AM_PROP_TEXT, (const uint8_t *)"", 0); am_pw_set_i32(&w, 1, AM_PROP_TEXT_REV, 1);
    am_pw_bind(&w, 1, AM_EV_TEXT_CHANGE, 9); am_pw_frame(&w, 1, 0, 0, 1600, 320);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
    need(apply(h, g_patch, w.len) == AM_OK
         && am_ios_host_send_text_change(h, 1, 9, 1, 2, NULL, 0, 0) == AM_ERR_INVALID
         && am_ios_host_send_text_change(h, 1, 9, 1, 2, (const uint8_t *)"a", 1, 0) == AM_ERR_INVALID
         && am_ios_host_send_text_change(h, 1, 9, 1, 4, NULL, 1, 0) == AM_IOS_ERR_STALE_EVENT, "M-4 refused");
    am_ios_host_destroy(h);

    static uint8_t bc[1 << 16]; size_t n = read_file(fixture, bc, sizeof(bc));
    h = fresh_host(m, &o);
    need(am_ios_host_load_bytecode(h, bc, n) == AM_OK && am_ios_host_send_viewport(h, 6240, 13504, 0, 0, 48) == AM_OK, "tf boot");
    const AmMockView *f = find_kind(m, AM_VIEW_TEXT_FIELD); need(f != NULL, "tf mounted");
    uint32_t id = f->node_id, hd = f->handlers[AM_EV_TEXT_CHANGE], ep = f->handler_epoch[AM_EV_TEXT_CHANGE];
    const uint8_t *t = NULL; uint32_t tl = 0; int64_t rev = -1; int err = 0;
    AmApp *app = am_ios_host_app(h); need(app != NULL, "host app");
    need(am_ios_host_send_text_change(h, id, hd, ep, 2, (const uint8_t *)"hi", 2, 1) == AM_OK, "edit 2");
    need(am_val_get_str(&app->ctx, am_rt_struct_get(&app->ctx, app->committed_state, 0, &err), &t, &tl) && err == 0
         && am_val_get_i64(am_rt_struct_get(&app->ctx, app->committed_state, 1, &err), &rev)
         && err == 0 && tl == 2 && memcmp(t, "hi", 2) == 0 && rev == 2, "state hi");
    need(am_ios_host_send_text_change(h, id, hd, ep, 2, (const uint8_t *)"hj", 2, 2) == AM_IOS_ERR_STALE_EVENT
         && am_ios_host_send_text_change(h, id, hd, ep, 4, NULL, 0, 3) == AM_OK, "burn+clear");
    need(am_val_get_str(&app->ctx, am_rt_struct_get(&app->ctx, app->committed_state, 0, &err), &t, &tl) && err == 0
         && am_val_get_i64(am_rt_struct_get(&app->ctx, app->committed_state, 1, &err), &rev) && err == 0 && tl == 0 && rev == 4, "cleared");
    uint32_t big = UINT32_C(0x80000002);
    need(am_ios_host_send_text_change(h, id, hd, ep, big, (const uint8_t *)"big", 3, 4) == AM_OK, "big rev");
    need(am_val_get_str(&app->ctx, am_rt_struct_get(&app->ctx, app->committed_state, 0, &err), &t, &tl) && err == 0
         && tl == 3 && memcmp(t, "big", 3) == 0
         && am_val_get_i64(am_rt_struct_get(&app->ctx, app->committed_state, 1, &err), &rev) && err == 0 && rev == (int64_t)big, "M-6 u32");
    need(am_ios_host_send_viewport(h, 6240, 13504, AM_Q4_COORD_MAX + 1, 0, 48) == AM_ERR_INVALID
         && am_ios_host_send_viewport(h, 6240, 13504, 0, INT32_MAX, 48) == AM_ERR_INVALID
         && am_ios_host_send_viewport(h, 6240, 13504, 64, 64, 48) == AM_OK, "H-1 insets");
    am_ios_host_destroy(h);
    puts("[PASS] M-4/M-6/H-1: text edit revisions, empty edits, u32 revs, viewport insets");
}

static void test_m2_and_r16(AmMockUIKit *m) {
    AMUIKitOps o; AmPw w;
    for (int rec = 0; rec < 2; ++rec) for (uint32_t first = 0; first <= 5U; first += 5U) {
        AmIosHost *h = fresh_host(m, &o); int64_t org = (int64_t)first * 800;
        am_pw_begin(&w, g_patch, sizeof(g_patch), false);
        if (rec) { am_pw_create(&w, 1, AM_VIEW_LAZY_LIST); am_pw_list_window(&w, 1, 41, 10, 0, 0, 800, 8000, 0, 0, 0, 0); am_pw_destroy(&w, 1); }
        am_pw_create(&w, 1, AM_VIEW_LAZY_LIST); am_pw_set_root(&w, 1); am_pw_frame(&w, 1, 0, 0, 1600, 1600);
        if (!rec) am_pw_list_window(&w, 1, 43, 10, first, first + 2U, 800, 8000, org, org, 0, 0);
        am_pw_create(&w, 2, AM_VIEW_TEXT); am_pw_create(&w, 3, AM_VIEW_TEXT);
        am_pw_insert_child(&w, 1, 2, 0); am_pw_insert_child(&w, 1, 3, 1);
        am_pw_frame(&w, 2, 0, 0, 1600, 800); am_pw_frame(&w, 3, 0, 800, 1600, 800);
        if (rec) am_pw_list_window(&w, 1, 43, 10, first, first + 2U, 800, 8000, org, org, 0, 0);
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
        need(apply(h, g_patch, w.len) == AM_OK, "M-2 apply");
        const AmMockView *l = am_mock_uikit_find(m, 1), *r0 = am_mock_uikit_find(m, 2), *r1 = am_mock_uikit_find(m, 3);
        need(l && l->kind == AM_VIEW_LAZY_LIST && l->list_id == 43U && l->first == first && l->end == first + 2U
             && r0 && r1 && r0->y_q4 == (int32_t)(org - l->logical_base_y_q4)
             && r1->y_q4 == (int32_t)(org - l->logical_base_y_q4 + 800), "M-2 rows");
        am_ios_host_destroy(h);
    }
    AmIosHost *h = fresh_host(m, &o);
    am_pw_begin(&w, g_patch, sizeof(g_patch), false);
    am_pw_create(&w, 1, AM_VIEW_SCROLL_VIEW); am_pw_scroll_to(&w, 1, 160, 1); am_pw_destroy(&w, 1);
    am_pw_create(&w, 1, AM_VIEW_SCROLL_VIEW); am_pw_set_root(&w, 1); am_pw_frame(&w, 1, 0, 0, 1600, 1600);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
    need(apply(h, g_patch, w.len) == AM_OK, "M-2 scroll rec");
    const AmMockView *sv = am_mock_uikit_find(m, 1); need(sv && sv->scroll_y_q4 == 0 && sv->jump_seq == 0U, "no stale scroll");
    am_ios_host_destroy(h);
    puts("[PASS] MEDIUM-2: list windows and scrolls replay at the commit boundary for surviving incarnations");

    h = fresh_host(m, &o);
    static const struct { uint32_t seq, n, ids[3]; bool empty; } steps[5] = {
        {1, 3, {2,3,4}, false}, {2, 3, {2,3,4}, true}, {3, 1, {5,0,0}, false},
        {4, 1, {5,0,0}, true},  {5, 2, {6,7,0}, false}
    };
    for (int s = 0; s < 5; ++s) {
        am_pw_begin(&w, g_patch, sizeof(g_patch), false);
        if (steps[s].seq == 1U) { am_pw_create(&w, 1, AM_VIEW_VSTACK); am_pw_set_root(&w, 1); am_pw_frame(&w, 1, 0, 0, 1600, 1600); }
        for (uint32_t i = 0; i < steps[s].n; ++i) {
            if (steps[s].empty) { am_pw_remove_child(&w, 1, steps[s].ids[i]); am_pw_destroy(&w, steps[s].ids[i]); }
            else { am_pw_create(&w, steps[s].ids[i], AM_VIEW_TEXT); am_pw_insert_child(&w, 1, steps[s].ids[i], i); am_pw_frame(&w, steps[s].ids[i], 0, (int32_t)(160U * i), 1600, 160); }
        }
        am_pw_finish(&w, steps[s].seq == 1U ? AMBP_FLAG_FULL_RESET : 0U, 1, steps[s].seq);
        need(apply(h, g_patch, w.len) == AM_OK, "R16 step");
        const AmMockView *r = am_mock_uikit_find(m, 1);
        if (steps[s].empty) need(r && r->child_count == 0U && m->live_count == 1U, "R16 empty");
        else need(r && r->child_count == steps[s].n && r->children[0] == steps[s].ids[0] && m->live_count == 1U + steps[s].n, "R16 refilled");
    }
    need(am_ios_host_live_count(h) == 3U && am_mock_uikit_find(m, 1)->children[1] == 7U, "R16 final");
    am_ios_host_destroy(h);
    puts("[PASS] R16: a parent emptied by a committed patch can be refilled");
}

static AmIosHost *g_mt_host;
static bool g_mt_destroy;
static int g_mt_rc[4];
static int (*g_mock_mt)(void *, uint16_t, uint16_t, int32_t, int32_t, uint16_t, const uint8_t *, uint16_t, int32_t *, int32_t *);

static int reentrant_mt(void *ctx, uint16_t fid, uint16_t fw, int32_t fs, int32_t mw, uint16_t ml,
                        const uint8_t *s, uint16_t sl, int32_t *w, int32_t *hh) {
    AmIosHost *host = g_mt_host;
    if (host != NULL) {
        g_mt_host = NULL; static uint8_t inner[256]; AmPw pw;
        am_pw_begin(&pw, inner, sizeof(inner), false); am_pw_create(&pw, 99, AM_VIEW_BOX);
        am_pw_set_root(&pw, 99); am_pw_frame(&pw, 99, 0, 0, 16, 16); am_pw_finish(&pw, AMBP_FLAG_FULL_RESET, 9, 1);
        g_mt_rc[0] = apply(host, inner, pw.len);
#ifndef ALIEN_TOUCH_RELEASE
        static const uint8_t junk[64]; g_mt_rc[1] = am_ios_host_hot_reload(host, junk, sizeof(junk), NULL, 0);
#else
        g_mt_rc[1] = AM_ERR_BUSY;
#endif
        g_mt_rc[2] = am_ios_host_send_viewport(host, 6240, 13504, 0, 0, 48);
        uint8_t ev[AM_AMEV_HDR_SIZE]; int n = am_amev_write_header(ev, sizeof(ev), 0, 0, 0, 0);
        g_mt_rc[3] = n > 0 ? am_ios_host_step_raw(host, ev, (size_t)n) : n;
        if (g_mt_destroy) am_ios_host_destroy(host);
    }
    return g_mock_mt(ctx, fid, fw, fs, mw, ml, s, sl, w, hh);
}

static void test_h2_measure_reentry(AmMockUIKit *m, const char *fixture) {
    static uint8_t bc[1 << 16]; size_t n = read_file(fixture, bc, sizeof(bc));
    for (int d = 0; d < 2; ++d) {
        am_mock_uikit_init(m); AMUIKitOps o = am_mock_uikit_ops(); g_mock_mt = o.measure_text; o.measure_text = reentrant_mt;
        AmIosHost *h = am_ios_host_create(0, &o, m);
        need(h != NULL && am_ios_host_load_bytecode(h, bc, n) == AM_OK, "mt load");
        g_mt_rc[0] = g_mt_rc[1] = g_mt_rc[2] = g_mt_rc[3] = 12345; g_mt_destroy = d != 0; g_mt_host = h;
        int rc = am_ios_host_send_viewport(h, 6240, 13504, 0, 0, 48);
        need(g_mt_host == NULL && m->measure_calls > 0U && g_mt_rc[0] == AM_ERR_BUSY && g_mt_rc[1] == AM_ERR_BUSY
             && g_mt_rc[2] == AM_ERR_BUSY && g_mt_rc[3] == AM_ERR_BUSY, "HIGH-2 busy");
        if (d) need(rc != AM_OK, "deferred destroy fails");
        else { need(rc == AM_OK && find_kind(m, AM_VIEW_TEXT_FIELD) != NULL, "turn completes"); am_ios_host_destroy(h); }
    }
    puts("[PASS] HIGH-2: measure_text re-entry is refused and a destroy is deferred past the turn");
}

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "usage: %s TEXTFIELD.ambc\n", argv[0]); return 2; }
    AmMockUIKit *m = (AmMockUIKit *)malloc(sizeof(*m)); if (!m) return 1;
    test_c2_and_h2(m);
    test_m4_reload_and_text(m, argv[1]);
    test_m2_and_r16(m);
    test_h2_measure_reentry(m, argv[1]);
    free(m);
    printf("[PASS] R15 iOS host regressions: %d checks\n", g_checks);
    return 0;
}
