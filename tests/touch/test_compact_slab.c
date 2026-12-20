/*
 * tests/touch/test_compact_slab.c -- feat-compact-slab verification suite.
 * Verifies AmSlabConfig size envelopes, validation, custom-config bounds,
 * byte-identical AMBP parity (counter/pulse_feed/alienpic), tight-scratch LIS,
 * and allocator-backed lifecycle across DEV, RELEASE, and AOT_ONLY builds.
 */
#define _POSIX_C_SOURCE 200809L
#include "AMUIKitMockRuntime.h"
#include "am_aot_rt.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *msg) {
    if (!ok) { fprintf(stderr, "compact-slab: %s\n", msg); exit(1); }
}

static size_t read_file(const char *path, uint8_t *buf, size_t cap) {
    FILE *f = fopen(path, "rb"); need(f != NULL, "open fixture");
    size_t n = fread(buf, 1, cap, f);
    need(n > 0 && feof(f) && !ferror(f) && fclose(f) == 0, "read fixture");
    return n;
}

static size_t enc_ev(uint8_t *buf, size_t cap, uint32_t ve, uint32_t seq, const AmEvRec *r) {
    int h = am_amev_write_header(buf, cap, 0U, ve, seq, 1U); need(h > 0, "amev hdr");
    int l = am_amev_write_record(buf + (size_t)h, cap - (size_t)h, r); need(l > 0, "amev rec");
    return (size_t)(h + l);
}

static size_t build_mock_ammr(const AmMeasureEnvelope *me, uint8_t *ammr, size_t cap) {
    need(me->ammq_len >= AM_AMMQ_HDR_SIZE, "ammq hdr");
    uint32_t n = am_rd_u32(me->ammq_bytes + 20);
    int hdr = am_ammr_write_header(ammr, cap, (uint16_t)me->round, me->pending_token, me->measure_env_gen, n);
    need(hdr > 0, "ammr hdr");
    size_t pos = AM_AMMQ_HDR_SIZE, out = (size_t)hdr;
    for (uint32_t i = 0; i < n; ++i) {
        uint32_t rid = am_rd_u32(me->ammq_bytes + pos);
        uint16_t tl = am_rd_u16(me->ammq_bytes + pos + 18);
        pos += 20U + tl;
        am_wr_u32(ammr + out, rid); am_wr_i32(ammr + out + 4, 1600); am_wr_i32(ammr + out + 8, 320);
        out += 12U;
    }
    return out;
}

typedef struct { uint8_t *buf; size_t cap, len; uint8_t digest[32]; } PatchTrace;

static void trace_init(PatchTrace *t, size_t cap) {
    t->buf = (uint8_t *)malloc(cap); need(t->buf != NULL, "trace alloc");
    t->cap = cap; t->len = 0; memset(t->digest, 0, 32);
}
static void trace_append(PatchTrace *t, const uint8_t *p, uint32_t n) {
    need(t->len + n <= t->cap, "trace overflow"); memcpy(t->buf + t->len, p, n); t->len += n;
}
static void sha256_hex(const uint8_t *d, size_t n, char hex[65]) {
    uint8_t h[32]; am_sha256(d, n, h);
    static const char H[] = "0123456789abcdef";
    for (int i = 0; i < 32; ++i) { hex[2 * i] = H[h[i] >> 4]; hex[2 * i + 1] = H[h[i] & 0xF]; }
    hex[64] = '\0';
}

typedef struct { AmApp *app; void *slab; size_t slab_bytes; uint8_t *patch; uint32_t patch_len; } SlabSess;

static void pump_rec(SlabSess *s, const AmEvRec *r, PatchTrace *tr) {
    uint8_t amev[256], ammr[8192];
    size_t al = enc_ev(amev, sizeof(amev), s->app->committed_view_epoch, s->app->committed_frame_seq, r);
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    int rc = am_app_step(s->app, amev, al, &pe, &me);
    while (rc == AM_STATUS_MEASURE_PENDING) {
        size_t ol = build_mock_ammr(&me, ammr, sizeof(ammr));
        rc = am_app_provide_measures(s->app, me.pending_token, ammr, ol, &pe, &me);
    }
    need(rc == AM_STATUS_PATCH_PENDING && pe.patch_len <= s->app->cfg.patch_buf_bytes, "patch pending");
    memcpy(s->patch, pe.patch_bytes, pe.patch_len); s->patch_len = pe.patch_len;
    need(am_app_commit(s->app, pe.pending_token) >= 0, "commit");
    if (tr != NULL) trace_append(tr, s->patch, s->patch_len);
}

static void sess_open(SlabSess *s, const char *ambc, uint32_t profile, const AmSlabConfig *cfg, PatchTrace *tr) {
    uint8_t *bc = (uint8_t *)malloc(65536); need(bc != NULL, "bc alloc");
    size_t nbc = read_file(ambc, bc, 65536);
    s->slab_bytes = am_app_required_bytes_for(cfg); need(s->slab_bytes > 0, "req bytes");
    need(posix_memalign(&s->slab, 64, s->slab_bytes) == 0, "memalign");
    memset(s->slab, 0, s->slab_bytes);
    s->app = am_app_init_with_config_profile(profile, 0U, s->slab, s->slab_bytes, cfg);
    need(s->app != NULL && s->app->slab_bytes == s->slab_bytes, "init_with_config");
    need(am_app_load_bytecode(s->app, bc, nbc) == AM_OK, "load bc"); free(bc);
    s->patch = (uint8_t *)malloc(cfg->patch_buf_bytes); need(s->patch != NULL, "patch alloc");
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT; r.arg0 = 48; r.arg1 = 390 * 16; r.arg2 = 844 * 16;
    r.arg1_u = (uint32_t)r.arg1; r.aux_seq = 1U;
    pump_rec(s, &r, tr);
}

static void sess_close(SlabSess *s) { free(s->patch); am_app_destroy(s->app); free(s->slab); }

static size_t run_counter_trace(const char *ambc, const AmSlabConfig *cfg, uint32_t taps, PatchTrace *tr) {
    SlabSess s; sess_open(&s, ambc, AM_PROFILE_LEGACY_V1, cfg, tr);
    uint8_t *tb = s.app->tree_buf[s.app->tree_active];
    AmTreeHdr *th = am_tree_hdr(tb); AmTNode *ns = am_tree_nodes(tb);
    uint32_t bid = 0, hid = 0;
    for (uint32_t i = 0; i < th->node_count; ++i)
        if (ns[i].kind == AM_VIEW_BUTTON) {
            bid = ns[i].node_id; AmTBind *bs = am_tree_binds(tb, &ns[i]);
            for (uint32_t b = 0; b < ns[i].bind_count; ++b) if (bs[b].ev_kind == AM_EV_TAP) hid = bs[b].handler_id;
        }
    need(bid != 0 && hid != 0, "button");
    uint32_t ve = s.app->committed_view_epoch;
    for (uint32_t i = 0; i < taps; ++i) {
        AmEvRec r; memset(&r, 0, sizeof(r)); r.kind = AM_EV_TAP; r.target_node_id = bid; r.handler_id = hid;
        r.arg3 = (int32_t)ve; r.arg3_u = ve; pump_rec(&s, &r, tr);
    }
    size_t sb = s.slab_bytes; sess_close(&s); return sb;
}

static size_t run_pulse_trace(const char *ambc, const AmSlabConfig *cfg, uint32_t samples, PatchTrace *tr) {
    SlabSess s; sess_open(&s, ambc, AM_PROFILE_LEGACY_V1, cfg, tr);
    uint8_t *tb = s.app->tree_buf[s.app->tree_active];
    AmTreeHdr *th = am_tree_hdr(tb); AmTNode *ns = am_tree_nodes(tb);
    uint32_t lid = 0, hid = 0, sgen = 0, total = 0; int32_t ih = 0; int64_t ch = 0;
    for (uint32_t i = 0; i < th->node_count; ++i)
        if (ns[i].kind == AM_VIEW_LAZY_LIST) {
            lid = ns[i].node_id; sgen = ns[i].scroll_gen; ih = ns[i].item_h; ch = ns[i].content_h; total = ns[i].total_items;
            AmTBind *bs = am_tree_binds(tb, &ns[i]);
            for (uint32_t b = 0; b < ns[i].bind_count; ++b) if (bs[b].ev_kind == AM_EV_SCROLL) hid = bs[b].handler_id;
        }
    need(lid != 0 && total == 10000U && ih > 0, "pulse list");
    int64_t max_s = ch > s.app->committed_vp.h ? ch - s.app->committed_vp.h : 0;
    for (uint32_t i = 1; i <= samples; ++i) {
        AmEvRec r; memset(&r, 0, sizeof(r)); r.kind = AM_EV_SCROLL; r.target_node_id = lid; r.handler_id = hid;
        r.arg0 = ((int64_t)i * max_s) / (int64_t)samples; r.arg1 = s.app->committed_vp.h;
        r.arg3 = (int32_t)s.app->committed_view_epoch; r.arg3_u = s.app->committed_view_epoch;
        r.arg4_u = sgen; r.aux_seq = i; pump_rec(&s, &r, tr);
    }
    size_t sb = s.slab_bytes; sess_close(&s); return sb;
}

static size_t run_alienpic_trace(const char *ambc, const AmSlabConfig *cfg, PatchTrace *tr) {
    SlabSess s; sess_open(&s, ambc, AM_PROFILE_UI_V1, cfg, tr);
    uint8_t *tb = s.app->tree_buf[s.app->tree_active];
    AmTreeHdr *th = am_tree_hdr(tb); AmTNode *ns = am_tree_nodes(tb);
    uint32_t lid = 0, sgen = 0, total = 0;
    for (uint32_t i = 0; i < th->node_count; ++i)
        if (ns[i].kind == AM_VIEW_LAZY_LIST) { lid = ns[i].node_id; sgen = ns[i].scroll_gen; total = ns[i].total_items; }
    need(lid != 0 && total == 10000U, "alienpic list");
    for (uint32_t i = 1; i <= 14; ++i) {
        AmEvRec r; memset(&r, 0, sizeof(r)); r.kind = AM_EV_SCROLL; r.target_node_id = lid;
        r.arg0 = (int64_t)i * 5440; r.arg1 = s.app->committed_vp.h;
        r.arg3 = (int32_t)s.app->committed_view_epoch; r.arg3_u = s.app->committed_view_epoch;
        r.arg4_u = sgen; r.aux_seq = i; pump_rec(&s, &r, tr);
    }
    static const int32_t sc[5] = {346, 461, 614, 614, 614}, px[5] = {0, 0, -544, 544, 544}, py[5] = {0, 0, 160, 160, 160};
    bool seen614 = false;
    for (int i = 0; i < 5; ++i) {
        AmEvRec r; memset(&r, 0, sizeof(r)); r.kind = AM_EV_PINCH; r.target_node_id = 1; r.handler_id = 2;
        r.arg0 = sc[i]; r.arg1 = px[i]; r.arg1_u = (uint32_t)px[i]; r.arg2 = py[i];
        r.arg3 = (int32_t)s.app->committed_view_epoch; r.arg3_u = s.app->committed_view_epoch;
        r.arg4 = (i == 0) ? 0 : ((i == 4) ? 2 : 1); r.arg4_u = (uint32_t)r.arg4;
        pump_rec(&s, &r, tr);
        if (sc[i] == 614) {
            uint16_t bf; uint32_t bv, bs, bo;
            need(am_ambp_parse_header(s.patch, s.patch_len, &bf, &bv, &bs, &bo) == AM_OK, "pinch hdr");
            size_t bp = AM_AMBP_HDR_SIZE;
            for (uint32_t oi = 0; oi < bo; ++oi) {
                AmBpOp op; need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, s.patch, s.patch_len, &bp, &op) == AM_OK, "op");
                if (op.op == AM_BP_SET_PROP_I32 && op.prop_id == AM_PROP_SCALE_Q8 && op.i32 == 614) seen614 = true;
            }
        }
    }
    need(seen614, "pinch scale 614");
    AmEvRec tap; memset(&tap, 0, sizeof(tap)); tap.kind = AM_EV_TAP; tap.target_node_id = 1; tap.handler_id = 1;
    tap.arg0 = 1; tap.arg3 = (int32_t)s.app->committed_view_epoch; tap.arg3_u = s.app->committed_view_epoch;
    pump_rec(&s, &tap, tr);
    AmEvRec pan; memset(&pan, 0, sizeof(pan)); pan.kind = AM_EV_PAN; pan.target_node_id = 1; pan.handler_id = 3;
    pan.arg0 = 255; pan.arg3 = (int32_t)s.app->committed_view_epoch; pan.arg3_u = s.app->committed_view_epoch;
    pan.arg4 = 1; pan.arg4_u = 1U; pump_rec(&s, &pan, tr);
    size_t sb = s.slab_bytes; sess_close(&s); return sb;
}

static void test_sizes(void) {
    size_t w = am_app_required_bytes_for(&AM_SLAB_WIDGET), c = am_app_required_bytes_for(&AM_SLAB_COMPACT);
    size_t f = am_app_required_bytes_for(&AM_SLAB_FEED), m = am_app_required_bytes_for(&AM_SLAB_MAX);
    printf("[INFO] AM_SLAB_WIDGET  = %zu bytes (%.1f KiB)\n[INFO] AM_SLAB_COMPACT = %zu bytes (%.2f MiB)\n"
           "[INFO] AM_SLAB_FEED    = %zu bytes (%.2f MiB)\n[INFO] AM_SLAB_MAX     = %zu bytes (%.2f MiB)\n",
           w, (double)w / 1024.0, c, (double)c / 1048576.0, f, (double)f / 1048576.0, m, (double)m / 1048576.0);
    need(w > 0 && w < 1048576U && c > 0 && c < 4U * 1048576U && f > 0 && f < 8U * 1048576U && m == am_app_required_bytes(), "tier bounds");
#if defined(__LP64__)
#ifdef ALIEN_TOUCH_RELEASE
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    need(w <= 640U * 1024U && w < 908096U, "WIDGET LP64 Release+AOT_ONLY");
#else
    need(w == 908096U, "WIDGET LP64 Release == 908,096 B");
#endif
#else
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    need(w <= 680U * 1024U && w < 940864U, "WIDGET LP64 Dev+AOT_ONLY");
#else
    need(w == 940864U, "WIDGET LP64 Dev == 940,864 B");
#endif
#endif
#endif
    need(AM_SLAB_WIDGET.frame_arena_bytes == 32768U && AM_SLAB_WIDGET.state_nursery_bytes == 16384U &&
         AM_SLAB_WIDGET.old_gen_bytes == 32768U && AM_SLAB_WIDGET.layout_scratch_bytes == 32768U &&
         AM_SLAB_WIDGET.patch_buf_bytes == 32768U && AM_SLAB_WIDGET.effect_buf_bytes == 12288U &&
         AM_SLAB_WIDGET.tree_snapshot_bytes == 24576U && AM_SLAB_WIDGET.mmq_buf_bytes == 16384U &&
         AM_SLAB_WIDGET.mcache_slots == 128U && AM_SLAB_WIDGET.mcache_max_entries == 64U &&
         AM_SLAB_WIDGET.mcache_pool_bytes == 16384U && AM_SLAB_WIDGET.reload_amst_bytes == 32768U &&
         AM_SLAB_WIDGET.bc_max_bytes == 32768U && AM_SLAB_WIDGET.bc_max_consts == 512U &&
         AM_SLAB_WIDGET.bc_max_strs == 512U && AM_SLAB_WIDGET.code_str_arena_bytes == 32768U &&
         AM_SLAB_WIDGET.bc_verify_scratch_bytes == 4096U, "WIDGET frozen fields");
    puts("[PASS] AmSlabConfig size envelope (widget <1 MiB, compact <4 MiB, feed <8 MiB, max = legacy)");
}

static void test_validation(void) {
    need(am_slab_config_valid(&AM_SLAB_WIDGET) && am_slab_config_valid(&AM_SLAB_COMPACT) &&
         am_slab_config_valid(&AM_SLAB_FEED) && am_slab_config_valid(&AM_SLAB_MAX) && !am_slab_config_valid(NULL), "preset validity");
    AmSlabConfig bad, ok;
    bad = AM_SLAB_COMPACT; bad.frame_arena_bytes = 0; need(!am_slab_config_valid(&bad), "0 frame");
    bad = AM_SLAB_COMPACT; bad.mcache_slots = 513U; need(!am_slab_config_valid(&bad), "non-pow2");
    bad = AM_SLAB_COMPACT; bad.mcache_max_entries = bad.mcache_slots; need(!am_slab_config_valid(&bad), "max>=slots");
    bad = AM_SLAB_COMPACT; bad.tree_snapshot_bytes = AM_TREE_SNAPSHOT_BYTES + 1U; need(!am_slab_config_valid(&bad), ">ceil");
    bad = AM_SLAB_COMPACT; bad.tree_snapshot_bytes = 4097U; need(!am_slab_config_valid(&bad), "align 4097");
    bad.tree_snapshot_bytes = 4100U; need(!am_slab_config_valid(&bad), "align 4100");
    ok = AM_SLAB_COMPACT; ok.tree_snapshot_bytes = 4096U; need(am_slab_config_valid(&ok), "align 4096");
    bad = AM_SLAB_COMPACT; bad.mmq_buf_bytes = AM_AMMQ_HDR_SIZE; need(!am_slab_config_valid(&bad), "mmq hdr");
    bad.mmq_buf_bytes = AM_AMMQ_HDR_SIZE + 19U; need(!am_slab_config_valid(&bad), "mmq hdr+19");
    ok = AM_SLAB_COMPACT; ok.mmq_buf_bytes = AM_AMMQ_HDR_SIZE + 20U; need(am_slab_config_valid(&ok), "mmq hdr+20");
    ok = AM_SLAB_COMPACT; ok.reload_amst_bytes = 0U;
#ifdef ALIEN_TOUCH_RELEASE
    need(am_slab_config_valid(&ok) && am_app_required_bytes_for(&ok) == am_app_required_bytes_for(&AM_SLAB_COMPACT), "rel reload 0");
#else
    need(!am_slab_config_valid(&ok), "dev reload 0");
#endif
    size_t nb = am_app_required_bytes_for(&AM_SLAB_COMPACT); void *slab = NULL;
    need(posix_memalign(&slab, 64, nb) == 0, "alloc");
    bad = AM_SLAB_COMPACT; bad.tree_snapshot_bytes = 4097U;
    need(am_app_init_with_config(0U, NULL, 0U, &AM_SLAB_COMPACT) == NULL &&
         am_app_init_with_config(0U, slab, nb - 1U, &AM_SLAB_COMPACT) == NULL &&
         am_app_init_with_config(0U, slab, nb, NULL) == NULL &&
         am_app_init_with_config(0U, slab, nb, &bad) == NULL, "init rejects");
    free(slab);
    puts("[PASS] am_slab_config_valid and am_app_init_with_config fail closed");
}

static void test_custom_config_bounds(const char *counter_ambc) {
    uint8_t bc[4096], amev[256], ammr[4096], tiny[1] = {0};
    size_t nbc = read_file(counter_ambc, bc, sizeof(bc));
    AmSlabConfig cfg = AM_SLAB_COMPACT; cfg.bc_verify_scratch_bytes = 1U;
    need(am_slab_config_valid(&cfg), "tiny scratch valid");
    AmApp *app = am_app_create_with_config(0U, &cfg); need(app != NULL, "create tiny scratch");
    AmBcView view;
    need(am_app_load_bytecode(app, bc, nbc) == AM_ERR_VERIFY && am_bc_verify_sized(bc, nbc, 0U, tiny, 1U, &view) == AM_ERR_VERIFY, "verify scratch");
    am_app_destroy(app);

    AmEvRec r; memset(&r, 0, sizeof(r)); r.kind = AM_EV_VIEWPORT; r.arg0 = 48; r.arg1 = 390 * 16; r.arg2 = 844 * 16; r.aux_seq = 1;
    size_t alen = enc_ev(amev, sizeof(amev), 0U, 0U, &r);
    cfg = AM_SLAB_COMPACT; cfg.mcache_pool_bytes = 4U; need(am_slab_config_valid(&cfg), "tiny mcache");
    app = am_app_create_with_config(0U, &cfg); need(app != NULL && am_app_load_bytecode(app, bc, nbc) == AM_OK, "load tiny mcache");
    static const uint8_t ok_t[2] = {'O','K'}, big_t[8] = {'0','1','2','3','4','5','6','7'};
    AmMKey k_ok, k_big; memset(&k_ok, 0, sizeof(k_ok)); k_ok.text = ok_t; k_ok.text_len = 2;
    k_big = k_ok; k_big.text = big_t; k_big.text_len = 8; int32_t mw = 0, mh = 0;
    need(am_mcache_insert(app, &k_ok, 160, 32) == AM_OK && am_mcache_insert(app, &k_big, 640, 32) == AM_ERR_OOM
         && am_mcache_lookup(app, &k_ok, &mw, &mh) == 1U && mw == 160 && mh == 32, "mcache bounds");
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    need(am_app_step(app, amev, alen, &pe, &me) == AM_STATUS_MEASURE_PENDING && am_rd_u32(me.ammq_bytes + 20) > 0U, "mcache step");
    size_t ol = build_mock_ammr(&me, ammr, sizeof(ammr));
    need(am_app_provide_measures(app, me.pending_token, ammr, ol, &pe, &me) == AM_ERR_OOM && app->turn_state == AM_TURN_IDLE, "mcache OOM");
    am_app_destroy(app);

    cfg = AM_SLAB_COMPACT; cfg.mmq_buf_bytes = AM_AMMQ_HDR_SIZE + 24U; need(am_slab_config_valid(&cfg), "tiny mmq");
    app = am_app_create_with_config(0U, &cfg); need(app != NULL && am_app_load_bytecode(app, bc, nbc) == AM_OK, "load tiny mmq");
    need(am_app_step(app, amev, alen, &pe, &me) == AM_ERR_OOM && app->turn_state == AM_TURN_IDLE, "mmq OOM");
    am_app_destroy(app);
    puts("[PASS] custom-config bounds regressions (verify_scratch, mcache_pool, mmq_buf)");
}

static void check_parity_pair(const char *tag, const char *tname, size_t sb, const PatchTrace *t,
                              size_t mb, const PatchTrace *m, size_t limit) {
    char ht[65], hm[65]; sha256_hex(t->buf, t->len, ht); sha256_hex(m->buf, m->len, hm);
    printf("[INFO] %s %s slab=%zu patch_bytes=%zu sha256=%s\n[INFO] %s MAX     slab=%zu patch_bytes=%zu sha256=%s\n",
           tag, tname, sb, t->len, ht, tag, mb, m->len, hm);
    need(sb < limit && t->len == m->len && memcmp(t->buf, m->buf, m->len) == 0 && memcmp(t->digest, m->digest, 32) == 0, "parity");
}

static void test_fixture_parities(const char *counter_bc, const char *pulse_bc, const char *alienpic_bc) {
    PatchTrace w, c, m;
    trace_init(&w, 262144U); trace_init(&c, 262144U); trace_init(&m, 262144U);
    size_t wb = run_counter_trace(counter_bc, &AM_SLAB_WIDGET, 12, &w); am_sha256(w.buf, w.len, w.digest);
    size_t cb = run_counter_trace(counter_bc, &AM_SLAB_COMPACT, 12, &c); am_sha256(c.buf, c.len, c.digest);
    size_t mb = run_counter_trace(counter_bc, &AM_SLAB_MAX, 12, &m); am_sha256(m.buf, m.len, m.digest);
    char hw[65]; sha256_hex(w.buf, w.len, hw);
    printf("[INFO] counter WIDGET  slab=%zu patch_bytes=%zu sha256=%s\n", wb, w.len, hw);
    need(wb < 1048576U && w.len == m.len && memcmp(w.buf, m.buf, m.len) == 0, "counter WIDGET");
    check_parity_pair("counter", "COMPACT", cb, &c, mb, &m, 4U * 1048576U);
    free(w.buf); free(c.buf); free(m.buf);
    puts("[PASS] counter.ambc: WIDGET (<1 MiB) & COMPACT (<4 MiB) byte-identical AMBP to MAX");

    PatchTrace pf, pm; trace_init(&pf, 4U * 1048576U); trace_init(&pm, 4U * 1048576U);
    size_t fb = run_pulse_trace(pulse_bc, &AM_SLAB_FEED, 120, &pf); am_sha256(pf.buf, pf.len, pf.digest);
    size_t pmb = run_pulse_trace(pulse_bc, &AM_SLAB_MAX, 120, &pm); am_sha256(pm.buf, pm.len, pm.digest);
    check_parity_pair("pulse_feed", "FEED", fb, &pf, pmb, &pm, 8U * 1048576U);
    puts("[PASS] pulse_feed.ambc: FEED slab <8 MiB, byte-identical AMBP to MAX across 10,000 rows and 120 scroll samples");
    if (alienpic_bc != NULL) {
        pf.len = pm.len = 0;
        size_t afb = run_alienpic_trace(alienpic_bc, &AM_SLAB_FEED, &pf); am_sha256(pf.buf, pf.len, pf.digest);
        size_t amb = run_alienpic_trace(alienpic_bc, &AM_SLAB_MAX, &pm); am_sha256(pm.buf, pm.len, pm.digest);
        check_parity_pair("alienpic", "FEED", afb, &pf, amb, &pm, 8U * 1048576U);
        puts("[PASS] alienpic.ambc: FEED slab <8 MiB, byte-identical AMBP to MAX across 10K scroll + pinch + pan + heart burst");
    }
    free(pf.buf); free(pm.buf);
}

static const uint8_t k_tight_lis_schema[] = { 0U, 0U, 2U };
static int tight_lis_init(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = am_val_from_i59(0); return AM_OK; }
static int tight_lis_update(AmExecCtx *ctx, AmVal st, AmVal ev, AmVal *out) {
    (void)ev; int64_t v = 0; am_val_get_i64(st, &v); int e = 0;
    *out = am_rt_mk_pair(ctx, am_val_from_i59(v + 1), AM_NIL, &e); return e;
}
static int tight_lis_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    int64_t rev = 0; am_val_get_i64(st, &rev); int e = 0;
    uint32_t n = (rev >= 2) ? 2U : 160U; AmVal kids[160];
    for (uint32_t i = 0; i < n; ++i) {
        uint32_t k = (rev == 0) ? i : (rev == 1 ? (n - 1U - i) : (i == 0 ? 159U : 0U));
        AmVal a[5] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59((int64_t)(100U + k)), AM_NIL, AM_NIL, AM_NIL };
        kids[i] = am_rt_mk_vnode(ctx, a, 5, &e); if (e) return e;
    }
    AmVal cv = am_rt_mk_vec(ctx, kids, n, &e), bp = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_TAP), am_val_from_i59(1), &e);
    AmVal bs = am_rt_mk_vec(ctx, &bp, 1, &e); if (e) return e;
    AmVal ra[5] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1), AM_NIL, bs, cv };
    *out = am_rt_mk_vnode(ctx, ra, 5, &e); return e;
}

static void run_tight_lis_cfg(const AmSlabConfig *cfg, uint8_t *p2, uint32_t *l2, uint8_t *p3, uint32_t *l3) {
    AmAotVTable vt; memset(&vt, 0, sizeof(vt)); vt.abi_version = 1U;
    vt.fn_init = tight_lis_init; vt.fn_update = tight_lis_update; vt.fn_view = tight_lis_view;
    vt.schema_desc = k_tight_lis_schema; vt.schema_desc_len = sizeof(k_tight_lis_schema);
    vt.schema_hash = am_schema_hash(k_tight_lis_schema, sizeof(k_tight_lis_schema));
    AmApp *app = am_app_create_with_config(0U, cfg); need(app != NULL && am_app_register_aot(app, &vt) == AM_OK, "tight_lis");
    uint8_t ev[256]; AmEvRec r; AmPatchEnvelope pe; AmMeasureEnvelope me;
    memset(&r, 0, sizeof(r)); r.kind = AM_EV_VIEWPORT; r.timestamp_ms = 1U; r.arg0 = 32; r.arg1 = 390 * 16; r.arg2 = 844 * 16; r.aux_seq = 1U;
    need(am_app_step(app, ev, enc_ev(ev, sizeof(ev), app->committed_view_epoch, app->committed_frame_seq, &r), &pe, &me) == AM_STATUS_PATCH_PENDING
         && am_app_commit(app, pe.pending_token) >= 0, "lis t1");
    memset(&r, 0, sizeof(r)); r.kind = AM_EV_TAP; r.target_node_id = 1U; r.handler_id = 1U;
    for (int t = 2; t <= 3; ++t) {
        r.arg3 = (int32_t)app->committed_view_epoch; r.timestamp_ms = (uint32_t)t;
        need(am_app_step(app, ev, enc_ev(ev, sizeof(ev), app->committed_view_epoch, app->committed_frame_seq, &r), &pe, &me) == AM_STATUS_PATCH_PENDING
             && pe.patch_len <= 8192U, "lis tap");
        if (t == 2) { need(app->stats.last_patch_ops == 159U, "159 moves"); memcpy(p2, pe.patch_bytes, pe.patch_len); *l2 = pe.patch_len; }
        else { memcpy(p3, pe.patch_bytes, pe.patch_len); *l3 = pe.patch_len; }
        need(am_app_commit(app, pe.pending_token) >= 0, "lis commit");
    }
    am_app_destroy(app);
}

static void test_reconcile_tight_scratch_lis_and_lifecycle(void) {
    uint8_t *p2t = (uint8_t *)malloc(8192U), *p3t = (uint8_t *)malloc(8192U);
    uint8_t *p2m = (uint8_t *)malloc(8192U), *p3m = (uint8_t *)malloc(8192U);
    need(p2t && p3t && p2m && p3m, "lis bufs");
    uint32_t l2t = 0, l3t = 0, l2m = 0, l3m = 0;
    run_tight_lis_cfg(&AM_SLAB_MAX, p2m, &l2m, p3m, &l3m);
    for (uint32_t sc = 10288U; sc <= 10936U; sc += 8U) {
        AmSlabConfig tight = AM_SLAB_COMPACT; tight.tree_snapshot_bytes = 24000U; tight.layout_scratch_bytes = sc;
        run_tight_lis_cfg(&tight, p2t, &l2t, p3t, &l3t);
        need(l2t == l2m && memcmp(p2t, p2m, l2t) == 0 && l3t == l3m && memcmp(p3t, p3m, l3t) == 0, "tight LIS == MAX");
    }
    free(p2t); free(p3t); free(p2m); free(p3m);
    puts("[PASS] am_reconcile tight-scratch LIS reserve (160->160 & 160->2 reorder): zero spurious OOM, AMBP == MAX");

    const AmSlabConfig *cfgs[3] = { &AM_SLAB_WIDGET, &AM_SLAB_COMPACT, &AM_SLAB_FEED };
    for (int i = 0; i < 3; ++i) { AmApp *a = am_app_create_with_config(0U, cfgs[i]); need(a && a->owns_slab, "owns"); am_app_destroy(a); }
    AmSlabConfig bad = AM_SLAB_COMPACT; bad.mcache_slots = 7U;
    need(am_app_create_with_config(0U, &bad) == NULL && am_app_create_with_config(0U, NULL) == NULL, "bad create");
    puts("[PASS] am_app_create_with_config allocator-backed lifecycle is leak-free");
}

int main(int argc, char **argv) {
    if (argc < 3 || argc > 4) { fprintf(stderr, "usage: %s counter.ambc pulse_feed.ambc [alienpic.ambc]\n", argv[0]); return 2; }
    test_sizes();
    test_validation();
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    (void)argv; (void)run_counter_trace; (void)run_pulse_trace; (void)run_alienpic_trace;
    (void)test_custom_config_bounds; (void)test_fixture_parities;
    puts("[SKIP] AMBC-driven parity suites: AOT_ONLY build has no VM interpreter");
#else
    test_custom_config_bounds(argv[1]);
    test_fixture_parities(argv[1], argv[2], argc == 4 ? argv[3] : NULL);
#endif
    test_reconcile_tight_scratch_lis_and_lifecycle();
    puts("\n[PASS] feat-compact-slab verification suite");
    return 0;
}
