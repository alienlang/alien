/*
 * tests/touch/test_compact_slab.c -- feat-compact-slab verification suite.
 *
 * Verifies the new AmSlabConfig tier API (AM_SLAB_COMPACT / AM_SLAB_FEED /
 * AM_SLAB_MAX, am_app_required_bytes_for, am_app_init_with_config,
 * am_app_create_with_config) against the stock SDK fixtures:
 *
 *   1. Size envelopes                 compact <  4 MiB; feed <  8 MiB; max matches
 *                                     the legacy am_app_required_bytes() exactly.
 *   2. Byte-identical AMBP output     counter.ambc committed AMBP bytes are
 *                                     identical between AM_SLAB_COMPACT and
 *                                     AM_SLAB_MAX; pulse_feed.ambc committed
 *                                     AMBP bytes are identical between
 *                                     AM_SLAB_FEED and AM_SLAB_MAX, including
 *                                     a 10,000-row virtualized scroll sweep.
 *   3. Validation                     am_slab_config_valid refuses zero fields,
 *                                     non-power-of-two mcache_slots, and sizes
 *                                     above the historical worst-case ceiling.
 *   4. Lifecycle                      am_app_create_with_config and
 *                                     am_app_init_with_config both free cleanly
 *                                     (Valgrind run via the test runner).
 */
#define _POSIX_C_SOURCE 200809L
#include "AMUIKitMockRuntime.h"
#include "am_aot_rt.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "compact-slab: %s\n", msg);
        exit(1);
    }
}

static size_t read_file(const char *path, uint8_t *buf, size_t cap) {
    FILE *f = fopen(path, "rb");
    need(f != NULL, "open fixture");
    size_t n = fread(buf, 1, cap, f);
    need(n > 0 && feof(f) && !ferror(f), "read fixture");
    need(fclose(f) == 0, "close fixture");
    return n;
}

/* Build a full one-record AMEV packet into buf and return the written length. */
static size_t encode_single_event(uint8_t *buf, size_t cap, uint16_t flags,
                                  uint32_t view_epoch, uint32_t frame_seq,
                                  const AmEvRec *rec) {
    int h = am_amev_write_header(buf, cap, flags, view_epoch, frame_seq, 1U);
    need(h > 0, "amev header");
    int r = am_amev_write_record(buf + (size_t)h, cap - (size_t)h, rec);
    need(r > 0, "amev record");
    return (size_t)h + (size_t)r;
}

/* Pump one turn, resolving mock measurement rounds until a PATCH_PENDING
 * envelope is delivered; copies patch_bytes into out_patch and commits. */
static void pump_turn(AmApp *app, const uint8_t *amev, size_t amev_len,
                      uint8_t *out_patch, uint32_t *out_patch_len) {
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    memset(&pe, 0, sizeof(pe));
    memset(&me, 0, sizeof(me));
    int rc = am_app_step(app, amev, amev_len, &pe, &me);
    while (rc == AM_STATUS_MEASURE_PENDING) {
        /* AMMQ v1 header (am_protocol.h): 24 bytes = magic(4) version(2)
         * round(2) token(8) measureEnvGen(4) reqCount(4). Records are 20
         * fixed bytes + text_len UTF-8 bytes (text_len lives at offset 18). */
        need(me.ammq_len >= AM_AMMQ_HDR_SIZE, "ammq header present");
        uint32_t req_count;
        memcpy(&req_count, me.ammq_bytes + 20, 4);
        uint8_t ammr[8192];
        int hdr = am_ammr_write_header(ammr, sizeof(ammr), (uint16_t)me.round,
                                       me.pending_token, me.measure_env_gen, req_count);
        need(hdr > 0, "ammr header");
        /* Mock measure: reply 100x20 Q4 for every request (text sizing never
         * drives the AMBP byte identity we are proving here). */
        size_t pos = AM_AMMQ_HDR_SIZE;
        size_t out = (size_t)hdr;
        for (uint32_t i = 0; i < req_count; ++i) {
            uint32_t req_id;
            memcpy(&req_id, me.ammq_bytes + pos, 4);
            uint16_t text_len;
            memcpy(&text_len, me.ammq_bytes + pos + 18, 2);
            pos += 20U + text_len;
            int32_t w = 100 * 16, h = 20 * 16;
            memcpy(ammr + out, &req_id, 4);
            memcpy(ammr + out + 4, &w, 4);
            memcpy(ammr + out + 8, &h, 4);
            out += 12;
        }
        uint64_t tok = me.pending_token;
        memset(&pe, 0, sizeof(pe));
        memset(&me, 0, sizeof(me));
        rc = am_app_provide_measures(app, tok, ammr, out, &pe, &me);
    }
    need(rc == AM_STATUS_PATCH_PENDING, "patch pending");
    need(pe.patch_len <= app->cfg.patch_buf_bytes, "patch within tier cap");
    memcpy(out_patch, pe.patch_bytes, pe.patch_len);
    *out_patch_len = pe.patch_len;
    int cr = am_app_commit(app, pe.pending_token);
    need(cr >= 0, "commit");
}

/* AmApp accessors are not public; forward-declare the helper used by the
 * harness to read the committed-text transport buffer cap. */
int am_app_provide_measures(AmApp *app, uint64_t pending_token,
                            const uint8_t *ammr, size_t ammr_len,
                            AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_m);
int am_app_commit(AmApp *app, uint64_t pending_token);

static void sha256_hex(const uint8_t *data, size_t n, char hex[65]) {
    uint8_t d[32];
    am_sha256(data, n, d);
    static const char H[] = "0123456789abcdef";
    for (int i = 0; i < 32; i++) {
        hex[2 * i] = H[d[i] >> 4];
        hex[2 * i + 1] = H[d[i] & 0xF];
    }
    hex[64] = '\0';
}

typedef struct {
    uint8_t *buf;
    size_t   cap;
    size_t   len;
    uint8_t  digest[32];
} PatchTrace;

static void trace_init(PatchTrace *t, size_t cap) {
    t->buf = (uint8_t *)malloc(cap);
    need(t->buf != NULL, "trace alloc");
    t->cap = cap;
    t->len = 0;
    memset(t->digest, 0, 32);
}

static void trace_append(PatchTrace *t, const uint8_t *buf, uint32_t n) {
    need(t->len + n <= t->cap, "trace overflow");
    memcpy(t->buf + t->len, buf, n);
    t->len += n;
}

static void trace_finish(PatchTrace *t) {
    am_sha256(t->buf, t->len, t->digest);
}

static void trace_free(PatchTrace *t) {
    free(t->buf);
    t->buf = NULL;
    t->cap = 0;
    t->len = 0;
}

/* Run the counter fixture through N taps on the given config and record every
 * committed AMBP payload into `trace`. Returns the actual slab bytes used. */
static size_t run_counter_trace(const char *ambc_path, const AmSlabConfig *cfg,
                                uint32_t taps, PatchTrace *trace) {
    uint8_t bc[4096];
    size_t nbc = read_file(ambc_path, bc, sizeof(bc));
    size_t slab_bytes = am_app_required_bytes_for(cfg);
    need(slab_bytes > 0, "required bytes");
    void *slab = NULL;
    need(posix_memalign(&slab, 64, slab_bytes) == 0, "posix_memalign");
    memset(slab, 0, slab_bytes);
    AmApp *app = am_app_init_with_config(0U, slab, slab_bytes, cfg);
    need(app != NULL, "init_with_config");
    need(app->slab_bytes == slab_bytes, "slab_bytes field");
    need(am_app_load_bytecode(app, bc, nbc) == AM_OK, "counter load");

    uint8_t *patch = (uint8_t *)malloc(cfg->patch_buf_bytes);
    need(patch != NULL, "patch alloc");
    uint32_t patch_len = 0;
    uint8_t amev[256];

    /* 1. Viewport */
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 48;
    r.arg1 = 390 * 16;
    r.arg2 = 844 * 16;
    r.arg1_u = (uint32_t)r.arg1;
    r.arg3_u = (uint32_t)r.arg3;
    r.arg4_u = (uint32_t)r.arg4;
    r.aux_seq = 1;
    size_t alen = encode_single_event(amev, sizeof(amev), 0U, 0U, 0U, &r);
    pump_turn(app, amev, alen, patch, &patch_len);
    trace_append(trace, patch, patch_len);

    /* 2. Walk the committed tree to find the button and its tap handler. */
    uint8_t *tbuf = app->tree_buf[app->tree_active];
    AmTreeHdr *th = am_tree_hdr(tbuf);
    AmTNode *nodes = am_tree_nodes(tbuf);
    uint32_t button_id = 0;
    uint32_t handler = 0;
    uint32_t view_epoch = 0;
    for (uint32_t i = 0; i < th->node_count; ++i) {
        if (nodes[i].kind == AM_VIEW_BUTTON) {
            button_id = nodes[i].node_id;
            AmTBind *binds = am_tree_binds(tbuf, &nodes[i]);
            for (uint32_t b = 0; b < nodes[i].bind_count; ++b) {
                if (binds[b].ev_kind == AM_EV_TAP) handler = binds[b].handler_id;
            }
        }
    }
    need(button_id != 0 && handler != 0, "counter button located");
    view_epoch = app->committed_view_epoch;

    /* 3. Tap the button N times. */
    for (uint32_t i = 0; i < taps; ++i) {
        memset(&r, 0, sizeof(r));
        r.kind = AM_EV_TAP;
        r.target_node_id = button_id;
        r.handler_id = handler;
        r.arg3 = (int32_t)view_epoch;
        r.arg3_u = view_epoch;
        alen = encode_single_event(amev, sizeof(amev), 0U, app->committed_view_epoch,
                                   app->committed_frame_seq, &r);
        pump_turn(app, amev, alen, patch, &patch_len);
        trace_append(trace, patch, patch_len);
    }

    free(patch);
    am_app_destroy(app);
    free(slab);
    return slab_bytes;
}

/* Run the pulse_feed fixture through N scroll samples on the given config and
 * record every committed AMBP payload into `trace`. Returns slab bytes used. */
static size_t run_pulse_trace(const char *ambc_path, const AmSlabConfig *cfg,
                              uint32_t samples, PatchTrace *trace) {
    uint8_t bc[4096];
    size_t nbc = read_file(ambc_path, bc, sizeof(bc));
    size_t slab_bytes = am_app_required_bytes_for(cfg);
    need(slab_bytes > 0, "required bytes (pulse)");
    void *slab = NULL;
    need(posix_memalign(&slab, 64, slab_bytes) == 0, "posix_memalign (pulse)");
    memset(slab, 0, slab_bytes);
    AmApp *app = am_app_init_with_config(0U, slab, slab_bytes, cfg);
    need(app != NULL, "init_with_config (pulse)");
    need(am_app_load_bytecode(app, bc, nbc) == AM_OK, "pulse load");

    uint8_t *patch = (uint8_t *)malloc(cfg->patch_buf_bytes);
    need(patch != NULL, "patch alloc (pulse)");
    uint32_t patch_len = 0;
    uint8_t amev[256];

    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 48;
    r.arg1 = 390 * 16;
    r.arg2 = 844 * 16;
    r.aux_seq = 1;
    size_t alen = encode_single_event(amev, sizeof(amev), 0U, 0U, 0U, &r);
    pump_turn(app, amev, alen, patch, &patch_len);
    trace_append(trace, patch, patch_len);

    /* Locate the LAZY_LIST and its scroll binding. */
    uint8_t *tbuf = app->tree_buf[app->tree_active];
    AmTreeHdr *th = am_tree_hdr(tbuf);
    AmTNode *nodes = am_tree_nodes(tbuf);
    uint32_t list_id = 0;
    uint32_t handler = 0;
    uint32_t scroll_gen = 0;
    int32_t item_h = 0;
    int64_t content_h = 0;
    uint32_t total = 0;
    for (uint32_t i = 0; i < th->node_count; ++i) {
        if (nodes[i].kind == AM_VIEW_LAZY_LIST) {
            list_id = nodes[i].node_id;
            scroll_gen = nodes[i].scroll_gen;
            item_h = nodes[i].item_h;
            content_h = nodes[i].content_h;
            total = nodes[i].total_items;
            AmTBind *binds = am_tree_binds(tbuf, &nodes[i]);
            for (uint32_t b = 0; b < nodes[i].bind_count; ++b) {
                if (binds[b].ev_kind == AM_EV_SCROLL) handler = binds[b].handler_id;
            }
        }
    }
    need(list_id != 0, "pulse_feed list located");
    need(total == 10000U, "pulse_feed has 10,000 rows");
    need(item_h > 0, "pulse item height");
    (void)handler; /* pulse_feed does not bind EV_SCROLL in its default view */

    /* Drive `samples` scroll samples across the full logical scroll range. */
    int64_t max_scroll = content_h - app->committed_vp.h;
    if (max_scroll < 0) max_scroll = 0;
    for (uint32_t i = 1; i <= samples; ++i) {
        memset(&r, 0, sizeof(r));
        r.kind = AM_EV_SCROLL;
        r.target_node_id = list_id;
        r.handler_id = handler;
        r.arg0 = ((int64_t)i * max_scroll) / (int64_t)samples;
        r.arg1 = app->committed_vp.h;
        r.arg2 = 0;
        r.arg3 = (int32_t)app->committed_view_epoch;
        r.arg3_u = app->committed_view_epoch;
        r.arg4_u = scroll_gen;
        r.aux_seq = i;
        alen = encode_single_event(amev, sizeof(amev), 0U, app->committed_view_epoch,
                                   app->committed_frame_seq, &r);
        pump_turn(app, amev, alen, patch, &patch_len);
        trace_append(trace, patch, patch_len);
    }

    free(patch);
    am_app_destroy(app);
    free(slab);
    return slab_bytes;
}

static void test_sizes(void) {
    size_t widget  = am_app_required_bytes_for(&AM_SLAB_WIDGET);
    size_t compact = am_app_required_bytes_for(&AM_SLAB_COMPACT);
    size_t feed    = am_app_required_bytes_for(&AM_SLAB_FEED);
    size_t max     = am_app_required_bytes_for(&AM_SLAB_MAX);
    size_t legacy  = am_app_required_bytes();

    printf("[INFO] AM_SLAB_WIDGET  = %zu bytes (%.1f KiB)\n", widget,
           (double)widget / 1024.0);
    printf("[INFO] AM_SLAB_COMPACT = %zu bytes (%.2f MiB)\n", compact,
           (double)compact / (1024.0 * 1024.0));
    printf("[INFO] AM_SLAB_FEED    = %zu bytes (%.2f MiB)\n", feed,
           (double)feed / (1024.0 * 1024.0));
    printf("[INFO] AM_SLAB_MAX     = %zu bytes (%.2f MiB)\n", max,
           (double)max / (1024.0 * 1024.0));

    need(widget  > 0 && widget  < 1024U * 1024U,       "WIDGET tier < 1 MiB");
#if defined(__LP64__)
#ifdef ALIEN_TOUCH_RELEASE
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    /* AOT-only builds dead-strip the AMBC verifier, VM interpreter, slot-1 code
     * buffers and vm_regs 128 KiB register file. The WIDGET tier shrinks from
     * the 908,096 B -DALIEN_TOUCH_RELEASE baseline to ~629 KiB (~31% smaller),
     * well under the 640 KiB ceiling this check enforces. */
    need(widget <= 640U * 1024U,
         "WIDGET LP64 Release+AOT_ONLY <= 640 KiB (vm_regs/verifier/slot-1 stripped)");
    need(widget < 908096U,
         "WIDGET LP64 Release+AOT_ONLY strictly smaller than Release baseline");
#else
    need(widget == 908096U, "WIDGET LP64 Release == 908,096 B (ALIEN-UI-DESIGN §3.1)");
#endif
#else
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    need(widget <= 680U * 1024U,
         "WIDGET LP64 Dev+AOT_ONLY <= 680 KiB (vm_regs/verifier/slot-1 stripped)");
    need(widget < 940864U,
         "WIDGET LP64 Dev+AOT_ONLY strictly smaller than Dev baseline");
#else
    need(widget == 940864U, "WIDGET LP64 Dev == 940,864 B (ALIEN-UI-DESIGN §3.1)");
#endif
#endif
#endif
    need(AM_SLAB_WIDGET.frame_arena_bytes == 32U * 1024U &&
         AM_SLAB_WIDGET.state_nursery_bytes == 16U * 1024U &&
         AM_SLAB_WIDGET.old_gen_bytes == 32U * 1024U &&
         AM_SLAB_WIDGET.layout_scratch_bytes == 32U * 1024U &&
         AM_SLAB_WIDGET.patch_buf_bytes == 32U * 1024U &&
         AM_SLAB_WIDGET.effect_buf_bytes == 12U * 1024U &&
         AM_SLAB_WIDGET.tree_snapshot_bytes == 24U * 1024U &&
         AM_SLAB_WIDGET.mmq_buf_bytes == 16U * 1024U &&
         AM_SLAB_WIDGET.mcache_slots == 128U &&
         AM_SLAB_WIDGET.mcache_max_entries == 64U &&
         AM_SLAB_WIDGET.mcache_pool_bytes == 16U * 1024U &&
         AM_SLAB_WIDGET.reload_amst_bytes == 32U * 1024U &&
         AM_SLAB_WIDGET.bc_max_bytes == 32U * 1024U &&
         AM_SLAB_WIDGET.bc_max_consts == 512U &&
         AM_SLAB_WIDGET.bc_max_strs == 512U &&
         AM_SLAB_WIDGET.code_str_arena_bytes == 32U * 1024U &&
         AM_SLAB_WIDGET.bc_verify_scratch_bytes == 4U * 1024U,
         "AM_SLAB_WIDGET frozen fields match ALIEN-UI-DESIGN §3.1");
    need(compact > 0 && compact < 4U * 1024U * 1024U,  "COMPACT tier < 4 MiB");
    need(feed    > 0 && feed    < 8U * 1024U * 1024U,  "FEED tier < 8 MiB");
    need(max == legacy,
         "MAX tier matches legacy am_app_required_bytes()");
    puts("[PASS] AmSlabConfig size envelope (widget <1 MiB, compact <4 MiB, feed <8 MiB, max = legacy)");
}

static void test_validation(void) {
    need(am_slab_config_valid(&AM_SLAB_WIDGET), "WIDGET valid");
    need(am_slab_config_valid(&AM_SLAB_COMPACT), "COMPACT valid");
    need(am_slab_config_valid(&AM_SLAB_FEED), "FEED valid");
    need(am_slab_config_valid(&AM_SLAB_MAX), "MAX valid");
    need(!am_slab_config_valid(NULL), "NULL rejected");

    AmSlabConfig bad = AM_SLAB_COMPACT;
    bad.frame_arena_bytes = 0;
    need(!am_slab_config_valid(&bad), "zero frame rejected");

    bad = AM_SLAB_COMPACT;
    bad.mcache_slots = 513U; /* not a power of two */
    need(!am_slab_config_valid(&bad), "non-power-of-two mcache_slots rejected");

    bad = AM_SLAB_COMPACT;
    bad.mcache_max_entries = bad.mcache_slots; /* must be strictly less */
    need(!am_slab_config_valid(&bad), "mcache_max_entries >= mcache_slots rejected");

    bad = AM_SLAB_COMPACT;
    bad.tree_snapshot_bytes = AM_TREE_SNAPSHOT_BYTES + 1U; /* above ceiling */
    need(!am_slab_config_valid(&bad), "above-ceiling tree_snapshot rejected");

    /* Unaligned tree_snapshot_bytes would misalign lay_alloc_back() pointers. */
    bad = AM_SLAB_COMPACT;
    bad.tree_snapshot_bytes = 4097U;
    need(!am_slab_config_valid(&bad), "unaligned tree_snapshot (4097) rejected");
    bad.tree_snapshot_bytes = 4100U;
    need(!am_slab_config_valid(&bad), "unaligned tree_snapshot (4100) rejected");
    AmSlabConfig ok = AM_SLAB_COMPACT;
    ok.tree_snapshot_bytes = 4096U;
    need(am_slab_config_valid(&ok), "8-byte aligned tree_snapshot accepted");

    /* mmq_buf_bytes must hold at least AM_AMMQ_HDR_SIZE + one 20B record header. */
    bad = AM_SLAB_COMPACT;
    bad.mmq_buf_bytes = AM_AMMQ_HDR_SIZE;
    need(!am_slab_config_valid(&bad), "mmq_buf_bytes == hdr rejected");
    bad.mmq_buf_bytes = AM_AMMQ_HDR_SIZE + 19U;
    need(!am_slab_config_valid(&bad), "mmq_buf_bytes == hdr+19 rejected");
    ok = AM_SLAB_COMPACT;
    ok.mmq_buf_bytes = AM_AMMQ_HDR_SIZE + 20U;
    need(am_slab_config_valid(&ok), "mmq_buf_bytes == hdr+20 accepted");

    /* reload_amst_bytes is ignored in ALIEN_TOUCH_RELEASE builds, required in dev. */
    ok = AM_SLAB_COMPACT;
    ok.reload_amst_bytes = 0U;
#ifdef ALIEN_TOUCH_RELEASE
    need(am_slab_config_valid(&ok), "release accepts reload_amst_bytes == 0");
    need(am_app_required_bytes_for(&ok) == am_app_required_bytes_for(&AM_SLAB_COMPACT),
         "release ignores reload_amst_bytes in slab plan");
#else
    need(!am_slab_config_valid(&ok), "dev rejects reload_amst_bytes == 0");
#endif

    /* am_app_init_with_config must refuse an invalid config without crashing. */
    AmApp *app = am_app_init_with_config(0U, NULL, 0U, &AM_SLAB_COMPACT);
    need(app == NULL, "NULL slab refused");

    bad = AM_SLAB_COMPACT;
    bad.tree_snapshot_bytes = 4097U;
    size_t need_bytes = am_app_required_bytes_for(&AM_SLAB_COMPACT);
    void *slab = NULL;
    need(posix_memalign(&slab, 64, need_bytes) == 0, "aligned alloc");
    app = am_app_init_with_config(0U, slab, need_bytes - 1U, &AM_SLAB_COMPACT);
    need(app == NULL, "too-small slab refused");
    app = am_app_init_with_config(0U, slab, need_bytes, NULL);
    need(app == NULL, "NULL cfg refused");
    app = am_app_init_with_config(0U, slab, need_bytes, &bad);
    need(app == NULL, "invalid cfg refused");
    free(slab);

    puts("[PASS] am_slab_config_valid and am_app_init_with_config fail closed");
}

/* Adversarial custom-config bounds regressions:
 *   1. Tiny bc_verify_scratch_bytes must reject modules whose string-pool
 *      overlap bitmap exceeds verify_scratch (zero slab overflow).
 *   2. Tiny mcache_pool_bytes must reject uncacheable text measurements with
 *      AM_ERR_OOM and roll back the turn cleanly (zero slab overflow or loop).
 *   3. Tiny mmq_buf_bytes must fail closed with AM_ERR_OOM instead of emitting
 *      a 0-request AM_STATUS_MEASURE_PENDING loop. */
static void test_custom_config_bounds(const char *counter_ambc) {
    uint8_t bc[4096];
    size_t nbc = read_file(counter_ambc, bc, sizeof(bc));

    /* 1. verify_scratch bounds check */
    {
        AmSlabConfig cfg = AM_SLAB_COMPACT;
        cfg.bc_verify_scratch_bytes = 1U; /* covers at most 8 bytes of string pool */
        need(am_slab_config_valid(&cfg), "tiny verify_scratch cfg valid");
        AmApp *app = am_app_create_with_config(0U, &cfg);
        need(app != NULL, "create with tiny verify_scratch");
        int rc = am_app_load_bytecode(app, bc, nbc);
        need(rc == AM_ERR_VERIFY, "tiny verify_scratch rejects counter.ambc safely");
        AmBcView view;
        uint8_t tiny[1] = {0};
        need(am_bc_verify_sized(bc, nbc, 0U, tiny, sizeof(tiny), &view) == AM_ERR_VERIFY,
             "am_bc_verify_sized rejects short scratch");
        am_app_destroy(app);
    }

    /* Common viewport event for tests 2 & 3 */
    uint8_t amev[256];
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 48;
    r.arg1 = 390 * 16;
    r.arg2 = 844 * 16;
    r.aux_seq = 1;
    size_t alen = encode_single_event(amev, sizeof(amev), 0U, 0U, 0U, &r);

    /* 2. mcache_pool_bytes smaller than rendered text ("Count: 0" = 8 bytes) */
    {
        AmSlabConfig cfg = AM_SLAB_COMPACT;
        cfg.mcache_pool_bytes = 4U;
        need(am_slab_config_valid(&cfg), "tiny mcache_pool cfg valid");
        AmApp *app = am_app_create_with_config(0U, &cfg);
        need(app != NULL, "create with tiny mcache_pool");
        need(am_app_load_bytecode(app, bc, nbc) == AM_OK, "load counter (tiny mcache)");

        /* Direct am_mcache_insert rejects oversized text without flushing small entry */
        static const uint8_t ok_txt[2] = {'O', 'K'};
        static const uint8_t big_txt[8] = {'0', '1', '2', '3', '4', '5', '6', '7'};
        AmMKey k_ok;
        memset(&k_ok, 0, sizeof(k_ok));
        k_ok.text = ok_txt;
        k_ok.text_len = sizeof(ok_txt);
        need(am_mcache_insert(app, &k_ok, 160, 32) == AM_OK, "small mcache insert ok");
        AmMKey k_big = k_ok;
        k_big.text = big_txt;
        k_big.text_len = sizeof(big_txt);
        need(am_mcache_insert(app, &k_big, 640, 32) == AM_ERR_OOM,
             "oversized mcache insert rejected with AM_ERR_OOM");
        int32_t w = 0, h = 0;
        need(am_mcache_lookup(app, &k_ok, &w, &h) == 1U && w == 160 && h == 32,
             "oversized insert did not flush existing entry");

        /* Full turn: step requests measurement, provide_measures fails closed with AM_ERR_OOM */
        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        memset(&pe, 0, sizeof(pe));
        memset(&me, 0, sizeof(me));
        int rc = am_app_step(app, amev, alen, &pe, &me);
        need(rc == AM_STATUS_MEASURE_PENDING, "step yields MEASURE_PENDING");
        uint32_t req_count = 0;
        memcpy(&req_count, me.ammq_bytes + 20, 4);
        need(req_count > 0U, "non-zero measure requests");
        uint8_t ammr[4096];
        int hdr = am_ammr_write_header(ammr, sizeof(ammr), (uint16_t)me.round,
                                       me.pending_token, me.measure_env_gen, req_count);
        need(hdr > 0, "ammr header");
        size_t pos = AM_AMMQ_HDR_SIZE;
        size_t out = (size_t)hdr;
        for (uint32_t i = 0; i < req_count; ++i) {
            uint32_t req_id = 0;
            uint16_t text_len = 0;
            memcpy(&req_id, me.ammq_bytes + pos, 4);
            memcpy(&text_len, me.ammq_bytes + pos + 18, 2);
            pos += 20U + text_len;
            int32_t mw = 100 * 16, mh = 20 * 16;
            memcpy(ammr + out, &req_id, 4);
            memcpy(ammr + out + 4, &mw, 4);
            memcpy(ammr + out + 8, &mh, 4);
            out += 12U;
        }
        uint64_t tok = me.pending_token;
        memset(&pe, 0, sizeof(pe));
        memset(&me, 0, sizeof(me));
        rc = am_app_provide_measures(app, tok, ammr, out, &pe, &me);
        need(rc == AM_ERR_OOM, "provide_measures returns AM_ERR_OOM for oversized text");
        need(app->turn_state == AM_TURN_IDLE, "turn rolled back after mcache OOM");
        am_app_destroy(app);
    }

    /* 3. mmq_buf_bytes too small for a single text request ("Count: 0" = 24+20+8=52B) */
    {
        AmSlabConfig cfg = AM_SLAB_COMPACT;
        cfg.mmq_buf_bytes = AM_AMMQ_HDR_SIZE + 20U + 4U; /* 48 bytes < 52 bytes */
        need(am_slab_config_valid(&cfg), "tiny mmq_buf cfg valid");
        AmApp *app = am_app_create_with_config(0U, &cfg);
        need(app != NULL, "create with tiny mmq_buf");
        need(am_app_load_bytecode(app, bc, nbc) == AM_OK, "load counter (tiny mmq)");
        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        memset(&pe, 0, sizeof(pe));
        memset(&me, 0, sizeof(me));
        int rc = am_app_step(app, amev, alen, &pe, &me);
        need(rc == AM_ERR_OOM, "tiny mmq_buf fails closed with AM_ERR_OOM (no 0-req loop)");
        need(app->turn_state == AM_TURN_IDLE, "turn rolled back after mmq OOM");
        am_app_destroy(app);
    }

    puts("[PASS] custom-config bounds regressions (verify_scratch, mcache_pool, mmq_buf)");
}

static void test_counter_parity(const char *ambc) {
    PatchTrace widget, compact, max;
    trace_init(&widget,  256U * 1024U);
    trace_init(&compact, 256U * 1024U);
    trace_init(&max,     256U * 1024U);

    size_t widget_bytes  = run_counter_trace(ambc, &AM_SLAB_WIDGET,  12, &widget);
    size_t compact_bytes = run_counter_trace(ambc, &AM_SLAB_COMPACT, 12, &compact);
    size_t max_bytes     = run_counter_trace(ambc, &AM_SLAB_MAX,     12, &max);
    trace_finish(&widget);
    trace_finish(&compact);
    trace_finish(&max);

    char hw[65], hc[65], hm[65];
    sha256_hex(widget.buf, widget.len, hw);
    sha256_hex(compact.buf, compact.len, hc);
    sha256_hex(max.buf, max.len, hm);
    printf("[INFO] counter WIDGET  slab=%zu patch_bytes=%zu sha256=%s\n",
           widget_bytes, widget.len, hw);
    printf("[INFO] counter COMPACT slab=%zu patch_bytes=%zu sha256=%s\n",
           compact_bytes, compact.len, hc);
    printf("[INFO] counter MAX     slab=%zu patch_bytes=%zu sha256=%s\n",
           max_bytes, max.len, hm);
    need(widget_bytes < 1024U * 1024U,
         "counter WIDGET slab <1 MiB");
    need(compact_bytes < 4U * 1024U * 1024U,
         "counter COMPACT slab <4 MiB");
    need(widget.len == max.len && memcmp(widget.buf, max.buf, max.len) == 0,
         "counter AMBP bytes identical across WIDGET and MAX");
    need(compact.len == max.len,
         "counter AMBP byte count identical across tiers");
    need(memcmp(compact.buf, max.buf, compact.len) == 0,
         "counter AMBP bytes identical across tiers");
    need(memcmp(compact.digest, max.digest, 32) == 0,
         "counter AMBP SHA-256 identical across tiers");
    trace_free(&widget);
    trace_free(&compact);
    trace_free(&max);
    puts("[PASS] counter.ambc: WIDGET (<1 MiB) & COMPACT (<4 MiB) byte-identical AMBP to MAX");
}

/* Run the AlienPic 10,000-photo fixture through fast scroll to #13, pinch-to-zoom
 * (1.0x -> 2.4x), pan, and double-tap like heart burst, recording every committed
 * AMBP payload into `trace`. Returns slab bytes used. */
static size_t run_alienpic_trace(const char *ambc_path, const AmSlabConfig *cfg,
                                 PatchTrace *trace) {
    uint8_t bc[65536];
    size_t nbc = read_file(ambc_path, bc, sizeof(bc));
    size_t slab_bytes = am_app_required_bytes_for(cfg);
    need(slab_bytes > 0, "required bytes (alienpic)");
    void *slab = NULL;
    need(posix_memalign(&slab, 64, slab_bytes) == 0, "posix_memalign (alienpic)");
    memset(slab, 0, slab_bytes);
    AmApp *app = am_app_init_with_config_profile(AM_PROFILE_UI_V1, 0U, slab, slab_bytes, cfg);
    need(app != NULL, "init_with_config_profile UI_V1 (alienpic)");
    need(am_app_load_bytecode(app, bc, nbc) == AM_OK, "alienpic load");

    uint8_t *patch = (uint8_t *)malloc(cfg->patch_buf_bytes);
    need(patch != NULL, "patch alloc (alienpic)");
    uint32_t patch_len = 0;
    uint8_t amev[256];

    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 48;
    r.arg1 = 390 * 16;
    r.arg2 = 844 * 16;
    r.aux_seq = 1;
    size_t alen = encode_single_event(amev, sizeof(amev), 0U, 0U, 0U, &r);
    pump_turn(app, amev, alen, patch, &patch_len);
    trace_append(trace, patch, patch_len);

    uint8_t *tbuf = app->tree_buf[app->tree_active];
    AmTreeHdr *th = am_tree_hdr(tbuf);
    AmTNode *nodes = am_tree_nodes(tbuf);
    uint32_t list_id = 0, scroll_gen = 0, total = 0;
    for (uint32_t i = 0; i < th->node_count; ++i) {
        if (nodes[i].kind == AM_VIEW_LAZY_LIST) {
            list_id = nodes[i].node_id;
            scroll_gen = nodes[i].scroll_gen;
            total = nodes[i].total_items;
        }
    }
    need(list_id != 0 && total == 10000U, "alienpic 10k list located");

    /* Act 1: Scroll smoothly across 10,000 alien photos to Mars Crimson Arch #13 */
    for (uint32_t i = 1; i <= 14; ++i) {
        memset(&r, 0, sizeof(r));
        r.kind = AM_EV_SCROLL;
        r.target_node_id = list_id;
        r.arg0 = (int64_t)i * 5440;
        r.arg1 = app->committed_vp.h;
        r.arg3 = (int32_t)app->committed_view_epoch;
        r.arg3_u = app->committed_view_epoch;
        r.arg4_u = scroll_gen;
        r.aux_seq = i;
        alen = encode_single_event(amev, sizeof(amev), 0U, app->committed_view_epoch,
                                   app->committed_frame_seq, &r);
        pump_turn(app, amev, alen, patch, &patch_len);
        trace_append(trace, patch, patch_len);
    }

    /* Act 2: Pinch-to-zoom (1.0x->2.4x Q8 = 256->614), pan (Q4), double-tap like & heart burst */
    static const int32_t scales_q8[5] = {346, 461, 614, 614, 614};
    static const int32_t pan_x_q4[5]  = {0, 0, -544, 544, 544};
    static const int32_t pan_y_q4[5]  = {0, 0, 160, 160, 160};
    bool seen_scale_614 = false;
    for (int i = 0; i < 5; ++i) {
        memset(&r, 0, sizeof(r));
        r.kind = AM_EV_PINCH;
        r.target_node_id = 1;
        r.handler_id = 2;
        r.arg0 = scales_q8[i];
        r.arg1 = pan_x_q4[i];
        r.arg1_u = (uint32_t)pan_x_q4[i];
        r.arg2 = pan_y_q4[i];
        r.arg3 = (int32_t)app->committed_view_epoch;
        r.arg3_u = app->committed_view_epoch;
        r.arg4 = (i == 0) ? 0 : ((i == 4) ? 2 : 1);
        r.arg4_u = (uint32_t)r.arg4;
        r.aux_seq = 0U;
        alen = encode_single_event(amev, sizeof(amev), 0U, app->committed_view_epoch,
                                   app->committed_frame_seq, &r);
        pump_turn(app, amev, alen, patch, &patch_len);
        trace_append(trace, patch, patch_len);
        if (scales_q8[i] == 614) {
            uint16_t bflags = 0;
            uint32_t bve = 0, bseq = 0, bop_count = 0;
            need(am_ambp_parse_header(patch, patch_len, &bflags, &bve, &bseq, &bop_count) == AM_OK,
                 "alienpic pinch hdr");
            size_t bpos = AM_AMBP_HDR_SIZE;
            for (uint32_t oi = 0; oi < bop_count; ++oi) {
                AmBpOp op;
                need(am_ambp_next_op_profile(AM_PROFILE_UI_V1, patch, patch_len, &bpos, &op) == AM_OK,
                     "alienpic pinch op");
                if (op.op == AM_BP_SET_PROP_I32 && op.prop_id == AM_PROP_SCALE_Q8 && op.i32 == 614) {
                    seen_scale_614 = true;
                }
            }
        }
    }
    need(seen_scale_614, "alienpic pinch emits AM_PROP_SCALE_Q8=614");
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_TAP;
    r.target_node_id = 1;
    r.handler_id = 1;
    r.arg0 = 1;
    r.arg3 = (int32_t)app->committed_view_epoch;
    r.arg3_u = app->committed_view_epoch;
    r.aux_seq = 0U;
    alen = encode_single_event(amev, sizeof(amev), 0U, app->committed_view_epoch,
                               app->committed_frame_seq, &r);
    pump_turn(app, amev, alen, patch, &patch_len);
    trace_append(trace, patch, patch_len);
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_PAN;
    r.target_node_id = 1;
    r.handler_id = 3;
    r.arg0 = 255;
    r.arg3 = (int32_t)app->committed_view_epoch;
    r.arg3_u = app->committed_view_epoch;
    r.arg4 = 1;
    r.arg4_u = 1U;
    r.aux_seq = 0U;
    alen = encode_single_event(amev, sizeof(amev), 0U, app->committed_view_epoch,
                               app->committed_frame_seq, &r);
    pump_turn(app, amev, alen, patch, &patch_len);
    trace_append(trace, patch, patch_len);

    free(patch);
    am_app_destroy(app);
    free(slab);
    return slab_bytes;
}

static void test_alienpic_parity(const char *ambc) {
    PatchTrace feed, max;
    trace_init(&feed, 4U * 1024U * 1024U);
    trace_init(&max,  4U * 1024U * 1024U);

    size_t feed_bytes = run_alienpic_trace(ambc, &AM_SLAB_FEED, &feed);
    size_t max_bytes  = run_alienpic_trace(ambc, &AM_SLAB_MAX,  &max);
    trace_finish(&feed);
    trace_finish(&max);

    char hf[65], hm[65];
    sha256_hex(feed.buf, feed.len, hf);
    sha256_hex(max.buf, max.len, hm);
    printf("[INFO] alienpic FEED slab=%zu patch_bytes=%zu sha256=%s\n",
           feed_bytes, feed.len, hf);
    printf("[INFO] alienpic MAX  slab=%zu patch_bytes=%zu sha256=%s\n",
           max_bytes, max.len, hm);
    need(feed_bytes < 8U * 1024U * 1024U, "alienpic FEED slab <8 MiB");
    need(feed.len == max.len && memcmp(feed.buf, max.buf, max.len) == 0,
         "alienpic AMBP bytes identical across FEED and MAX");
    trace_free(&feed);
    trace_free(&max);
    puts("[PASS] alienpic.ambc: FEED slab <8 MiB, byte-identical AMBP to MAX across 10K scroll + pinch + pan + heart burst");
}

static void test_pulse_parity(const char *ambc) {
    PatchTrace feed, max;
    trace_init(&feed, 4U * 1024U * 1024U);
    trace_init(&max,  4U * 1024U * 1024U);

    size_t feed_bytes = run_pulse_trace(ambc, &AM_SLAB_FEED, 120, &feed);
    size_t max_bytes  = run_pulse_trace(ambc, &AM_SLAB_MAX,  120, &max);
    trace_finish(&feed);
    trace_finish(&max);

    char hf[65], hm[65];
    sha256_hex(feed.buf, feed.len, hf);
    sha256_hex(max.buf, max.len, hm);
    printf("[INFO] pulse_feed FEED slab=%zu patch_bytes=%zu sha256=%s\n",
           feed_bytes, feed.len, hf);
    printf("[INFO] pulse_feed MAX  slab=%zu patch_bytes=%zu sha256=%s\n",
           max_bytes, max.len, hm);
    need(feed_bytes < 8U * 1024U * 1024U,
         "pulse_feed FEED slab <8 MiB");
    need(feed.len == max.len,
         "pulse_feed AMBP byte count identical across tiers");
    need(memcmp(feed.buf, max.buf, feed.len) == 0,
         "pulse_feed AMBP bytes identical across tiers");
    need(memcmp(feed.digest, max.digest, 32) == 0,
         "pulse_feed AMBP SHA-256 identical across tiers");
    trace_free(&feed);
    trace_free(&max);
    puts("[PASS] pulse_feed.ambc: FEED slab <8 MiB, byte-identical AMBP to MAX across "
         "10,000 rows and 120 scroll samples");
}

static const uint8_t k_tight_lis_schema[] = { 0U, 0U, 2U }; /* 0 user types, root = SD_I59 */

static int tight_lis_init(AmExecCtx *ctx, AmVal *out) {
    (void)ctx;
    *out = am_val_from_i59(0);
    return AM_OK;
}

static int tight_lis_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out) {
    (void)ev;
    int64_t v = 0;
    am_val_get_i64(state, &v);
    int err = 0;
    *out = am_rt_mk_pair(ctx, am_val_from_i59(v + 1), AM_NIL, &err);
    return err;
}

static int tight_lis_view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    int64_t rev = 0;
    am_val_get_i64(state, &rev);
    int err = 0;
    /* rev 0: 160 children ascending; rev 1: 160 reversed (full LIS); rev 2: 2 reversed (old_n >> N). */
    uint32_t n = (rev >= 2) ? 2U : 160U;
    AmVal kids[160];
    for (uint32_t i = 0; i < n; ++i) {
        uint32_t kidx = (rev == 0) ? i : (rev == 1 ? (n - 1U - i) : (i == 0 ? 159U : 0U));
        AmVal args[5] = {
            am_val_from_i59(AM_VIEW_BOX),
            am_val_from_i59((int64_t)(100U + kidx)),
            AM_NIL,
            AM_NIL,
            AM_NIL
        };
        kids[i] = am_rt_mk_vnode(ctx, args, 5, &err);
        if (err != 0) return err;
    }
    AmVal cv = am_rt_mk_vec(ctx, kids, n, &err);
    if (err != 0) return err;
    AmVal bp = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_TAP), am_val_from_i59(1), &err);
    if (err != 0) return err;
    AmVal binds = am_rt_mk_vec(ctx, &bp, 1, &err);
    if (err != 0) return err;
    AmVal rargs[5] = {
        am_val_from_i59(AM_VIEW_BOX),
        am_val_from_i59(1),
        AM_NIL,
        binds,
        cv
    };
    *out = am_rt_mk_vnode(ctx, rargs, 5, &err);
    return err;
}

static void run_tight_lis_cfg(const AmSlabConfig *cfg, uint8_t *out_p2, uint32_t *out_l2,
                              uint8_t *out_p3, uint32_t *out_l3) {
    AmAotVTable vt;
    memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1U;
    vt.fn_init = tight_lis_init;
    vt.fn_update = tight_lis_update;
    vt.fn_view = tight_lis_view;
    vt.schema_desc = k_tight_lis_schema;
    vt.schema_desc_len = sizeof(k_tight_lis_schema);
    vt.schema_hash = am_schema_hash(k_tight_lis_schema, sizeof(k_tight_lis_schema));

    AmApp *app = am_app_create_with_config(0U, cfg);
    need(app != NULL, "tight_lis create");
    need(am_app_register_aot(app, &vt) == AM_OK, "tight_lis register_aot");

    uint8_t ev[256];
    AmEvRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_VIEWPORT;
    rec.timestamp_ms = 1U;
    rec.arg0 = 32;
    rec.arg1 = 390 * 16;
    rec.arg2 = 844 * 16;
    rec.aux_seq = 1U;
    size_t elen = encode_single_event(ev, sizeof(ev), 0U, app->committed_view_epoch,
                                      app->committed_frame_seq, &rec);
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    int rc = am_app_step(app, ev, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "tight_lis turn 1 mount");
    need(am_app_commit(app, pe.pending_token) >= 0, "tight_lis turn 1 commit");

    /* Turn 2: reverse all 160 children -> exercises worst-case v_children LIS scratch. */
    memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_TAP;
    rec.target_node_id = 1U;
    rec.handler_id = 1U;
    rec.arg3 = (int32_t)app->committed_view_epoch;
    rec.timestamp_ms = 2U;
    elen = encode_single_event(ev, sizeof(ev), 0U, app->committed_view_epoch,
                               app->committed_frame_seq, &rec);
    rc = am_app_step(app, ev, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "tight_lis turn 2 full-reverse must not OOM");
    need(app->stats.last_patch_ops == 159U, "tight_lis turn 2 emits 159 MOVE_CHILD ops");
    need(pe.patch_len <= 8192U, "tight_lis turn 2 patch fits");
    memcpy(out_p2, pe.patch_bytes, pe.patch_len);
    *out_l2 = pe.patch_len;
    need(am_app_commit(app, pe.pending_token) >= 0, "tight_lis turn 2 commit");

    /* Turn 3: shrink from 160 -> 2 reversed children (old_n >> N tests rank[O->child_count+1] reserve). */
    rec.arg3 = (int32_t)app->committed_view_epoch;
    rec.timestamp_ms = 3U;
    elen = encode_single_event(ev, sizeof(ev), 0U, app->committed_view_epoch,
                               app->committed_frame_seq, &rec);
    rc = am_app_step(app, ev, elen, &pe, &me);
    need(rc == AM_STATUS_PATCH_PENDING, "tight_lis turn 3 shrink-reverse must not OOM");
    need(pe.patch_len <= 8192U, "tight_lis turn 3 patch fits");
    memcpy(out_p3, pe.patch_bytes, pe.patch_len);
    *out_l3 = pe.patch_len;
    need(am_app_commit(app, pe.pending_token) >= 0, "tight_lis turn 3 commit");

    am_app_destroy(app);
}

static void test_reconcile_tight_scratch_lis(void) {
    /* 160-child reorder needs ~10,288 B of scratch without pre_order (old_to_new + v_children LIS).
     * At 10,432 B, rec_finalize must skip pre_order (avoiding spurious AM_ERR_OOM) and emit
     * byte-identical AMBP patches to AM_SLAB_MAX across both 160->160 and 160->2 reorders. */
    uint8_t *p2_t = (uint8_t *)malloc(8192U);
    uint8_t *p3_t = (uint8_t *)malloc(8192U);
    uint8_t *p2_m = (uint8_t *)malloc(8192U);
    uint8_t *p3_m = (uint8_t *)malloc(8192U);
    need(p2_t && p3_t && p2_m && p3_m, "tight_lis buffers");
    uint32_t l2_t = 0, l3_t = 0, l2_m = 0, l3_m = 0;
    run_tight_lis_cfg(&AM_SLAB_MAX, p2_m, &l2_m, p3_m, &l3_m);
    /* Sweep the whole band from the no-cache minimum (10,288 B) to where the old 36*N+136 reserve stopped
     * starving v_children (10,936 B), so both the 56*N and the 4*old_n terms of lis_reserve are pinned. */
    for (uint32_t sc = 10288U; sc <= 10936U; sc += 8U) {
        AmSlabConfig tight = AM_SLAB_COMPACT;
        tight.tree_snapshot_bytes = 24000U;
        tight.layout_scratch_bytes = sc;
        run_tight_lis_cfg(&tight, p2_t, &l2_t, p3_t, &l3_t);
        need(l2_t == l2_m && memcmp(p2_t, p2_m, l2_t) == 0, "tight_lis turn 2 AMBP identical to MAX");
        need(l3_t == l3_m && memcmp(p3_t, p3_m, l3_t) == 0, "tight_lis turn 3 AMBP identical to MAX");
    }

    free(p2_t);
    free(p3_t);
    free(p2_m);
    free(p3_m);
    puts("[PASS] am_reconcile tight-scratch LIS reserve (160->160 & 160->2 reorder): zero spurious OOM, AMBP == MAX");
}

static void test_create_with_config_free(void) {
    /* Allocator-backed path: am_app_create_with_config must free its own slab
     * on am_app_destroy (verified under Valgrind by the test runner). */
    AmApp *app = am_app_create_with_config(0U, &AM_SLAB_WIDGET);
    need(app != NULL, "create_with_config WIDGET");
    need(app->owns_slab, "owns_slab set (WIDGET)");
    am_app_destroy(app);
    app = am_app_create_with_config(0U, &AM_SLAB_COMPACT);
    need(app != NULL, "create_with_config COMPACT");
    need(app->owns_slab, "owns_slab set");
    am_app_destroy(app);
    app = am_app_create_with_config(0U, &AM_SLAB_FEED);
    need(app != NULL, "create_with_config FEED");
    am_app_destroy(app);
    /* am_app_create_with_config must refuse an invalid config without
     * leaking its allocation (Valgrind-clean). */
    AmSlabConfig bad = AM_SLAB_COMPACT;
    bad.mcache_slots = 7U; /* not a power of two */
    need(am_app_create_with_config(0U, &bad) == NULL,
         "create_with_config rejects invalid cfg");
    /* And refuse NULL cfg without reserving the allocator. */
    need(am_app_create_with_config(0U, NULL) == NULL,
         "create_with_config rejects NULL cfg");
    puts("[PASS] am_app_create_with_config allocator-backed lifecycle is leak-free");
}

int main(int argc, char **argv) {
    if (argc < 3 || argc > 4) {
        fprintf(stderr, "usage: %s counter.ambc pulse_feed.ambc [alienpic.ambc]\n", argv[0]);
        return 2;
    }
    test_sizes();
    test_validation();
#if defined(ALIEN_TOUCH_AOT_ONLY) || defined(AM_WASM_AOT_ONLY)
    /* AMBC loading, text-measurement rounds, and ambc-driven fixture parity
     * are all unreachable under AOT_ONLY: am_app_load_bytecode / am_vm_* are
     * dead-stripped and return AM_ERR_INVALID. The slab-size + validation gate
     * is the AOT-only envelope this test owns. */
    (void)argv;
    (void)run_counter_trace;
    (void)run_pulse_trace;
    (void)run_alienpic_trace;
    (void)test_custom_config_bounds;
    (void)test_counter_parity;
    (void)test_pulse_parity;
    (void)test_alienpic_parity;
    puts("[SKIP] AMBC-driven parity suites: AOT_ONLY build has no VM interpreter");
#else
    test_custom_config_bounds(argv[1]);
    test_counter_parity(argv[1]);
    test_pulse_parity(argv[2]);
    if (argc == 4) test_alienpic_parity(argv[3]);
#endif
    test_reconcile_tight_scratch_lis();
    test_create_with_config_free();
    puts("\n[PASS] feat-compact-slab verification suite");
    return 0;
}
