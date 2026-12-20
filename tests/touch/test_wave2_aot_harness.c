/*
 * tests/touch/test_wave2_aot_harness.c -- C11 harness driving 3-way AMBP
 * parity (AMBC VM vs Release AOT), mutual-HMAC hot-reload, metered
 * release-AOT safety traps, and release-exclusion checks.
 */
#include "test_touch_bc_helper.h"

extern const AmAotVTable counter_vtable, pulse_vtable, spacer_vtable, edge_vtable;
extern const AmAotVTable inftail_vtable, fib_vtable, stack_vtable, trap_abs_vtable;
extern const AmAotVTable trap_clamp_vtable, shadow_vtable, r15scope_vtable;
#ifndef ALIEN_TOUCH_RELEASE
extern const AmAotVTable reload_v2_vtable;
#endif

static int g_fails = 0;
static void fail_msg(const char *label, const char *msg) {
    fprintf(stderr, "[FAIL] %s: %s\n", label, msg);
    g_fails++;
}

static size_t enc_vp(Ev *e, uint16_t flags, uint32_t ep, uint32_t fs, int32_t sc, int32_t w, int32_t h, uint32_t gen) {
    ev_begin(e, flags, ep, fs); ev_viewport(e, sc, w, h, gen); return e->len;
}
static size_t enc_tap(Ev *e, uint32_t ep, uint32_t fs, uint32_t node, uint32_t hid) {
    ev_begin(e, 0, ep, fs); ev_ui(e, AM_EV_TAP, node, hid, 0, 0, ep); return e->len;
}
static size_t enc_scroll(Ev *e, uint32_t ep, uint32_t fs, uint32_t node, int64_t y,
                         int32_t vh, int32_t vel, uint32_t gen, uint32_t sseq) {
    AmEvRec r; memset(&r, 0, sizeof(r));
    r.kind = AM_EV_SCROLL; r.target_node_id = node; r.handler_id = 10U;
    r.arg0 = y; r.arg1 = vh; r.arg2 = vel;
    r.arg3 = am_u32_to_i32(ep); r.arg3_u = ep;
    r.arg4 = am_u32_to_i32(gen); r.arg4_u = gen; r.aux_seq = sseq;
    ev_begin(e, 0, ep, fs); ev_add(e, &r); return e->len;
}

static AmApp *make_app_vm(const char *dir, const char *rel) {
    char path[512]; size_t n = 0;
    snprintf(path, sizeof(path), "%s/%s", dir, rel);
    uint8_t *b = am_test_slurp(path, AM_BC_MAX_BYTES, &n);
    if (!b) { fprintf(stderr, "cannot read %s\n", path); return NULL; }
    AmApp *app = am_app_create(0U);
    int rc = app ? am_app_load_bytecode(app, b, n) : AM_ERR_OOM;
    free(b);
    if (rc != AM_OK) { fprintf(stderr, "load_bytecode %s rc=%d\n", rel, rc); if (app) am_app_destroy(app); return NULL; }
    return app;
}

static AmApp *make_app_aot(const AmAotVTable *vt) {
    AmApp *app = am_app_create(0U);
    int rc = app ? am_app_register_aot(app, vt) : AM_ERR_OOM;
    if (rc != AM_OK) { fprintf(stderr, "register_aot rc=%d\n", rc); if (app) am_app_destroy(app); return NULL; }
    return app;
}

static int fill_measures_canonical(uint8_t *ammr, size_t cap, const uint8_t *ammq, uint32_t ammq_len,
                                   uint64_t tok, uint32_t gen) {
    if (!ammq || ammq_len < AM_AMMQ_HDR_SIZE) return AM_ERR_INVALID;
    uint32_t cnt = am_rd_u32(ammq + 20);
    uint16_t rnd = am_rd_u16(ammq + 6);
    int h = am_ammr_write_header(ammr, cap, rnd, tok, gen, cnt);
    if (h < 0) return h;
    size_t off = (size_t)h, pos = AM_AMMQ_HDR_SIZE;
    for (uint32_t i = 0; i < cnt; ++i) {
        if (off + 12U > cap || pos + 20U > ammq_len) return AM_ERR_INVALID;
        uint32_t req_id = am_rd_u32(ammq + pos);
        int32_t sz = am_rd_i32(ammq + pos + 8);
        uint16_t tl = am_rd_u16(ammq + pos + 18);
        if ((size_t)tl > ammq_len - pos - 20U) return AM_ERR_INVALID;
        am_wr_u32(ammr + off, req_id);
        am_wr_i32(ammr + off + 4, (int32_t)(tl ? (uint32_t)tl * 128U : 0U));
        am_wr_i32(ammr + off + 8, sz > 0 ? sz : 224);
        off += 12U; pos += 20U + (size_t)tl;
    }
    if (pos != ammq_len) return AM_ERR_INVALID;
    return (int)off;
}

static int drain_measures(AmApp *app, int rc, AmPatchEnvelope *pe, AmMeasureEnvelope *me) {
    for (int r = 0; rc == AM_STATUS_MEASURE_PENDING && r < 4; ++r) {
        uint8_t ammr[64 * 1024];
        int alen = fill_measures_canonical(ammr, sizeof(ammr), me->ammq_bytes, me->ammq_len,
                                           me->pending_token, me->measure_env_gen);
        if (alen < 0) return alen;
        rc = am_app_provide_measures(app, me->pending_token, ammr, (size_t)alen, pe, me);
    }
    return rc;
}

static void ack_effects(AmApp *app) {
    const uint8_t *eb = NULL; uint32_t el = 0;
    (void)am_app_read_effects(app, &eb, &el);
    if (el > 0U) (void)am_app_ack_effects(app);
}

static int step_commit_and_dump(AmApp *app, const uint8_t *amev, size_t n, uint8_t *out, uint32_t *out_len) {
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    int rc = drain_measures(app, am_app_step(app, amev, n, &pe, &me), &pe, &me);
    if (rc != AM_STATUS_PATCH_PENDING || pe.patch_len > 1024U * 1024U) return rc != AM_STATUS_PATCH_PENDING ? rc : AM_ERR_INVALID;
    memcpy(out, pe.patch_bytes, pe.patch_len);
    *out_len = pe.patch_len;
    rc = am_app_commit(app, pe.pending_token);
    if (rc == AM_OK) ack_effects(app);
    return rc;
}

static int parity_frame_bufs(AmApp *vm, AmApp *aot, const uint8_t *amev, size_t n,
                             uint8_t *vp, uint8_t *ap, const char *label) {
    uint32_t vl = 0, al = 0;
    int rc1 = step_commit_and_dump(vm, amev, n, vp, &vl);
    int rc2 = step_commit_and_dump(aot, amev, n, ap, &al);
    char msg[128];
    if (rc1 != AM_OK || rc2 != AM_OK) { snprintf(msg, sizeof(msg), "step/commit rc1=%d rc2=%d", rc1, rc2); fail_msg(label, msg); return 1; }
    if (vl != al) { snprintf(msg, sizeof(msg), "patch_len differs vm=%u aot=%u", vl, al); fail_msg(label, msg); return 1; }
    if (memcmp(vp, ap, vl) != 0) {
        uint32_t i = 0; while (i < vl && vp[i] == ap[i]) ++i;
        snprintf(msg, sizeof(msg), "byte diff at %u (len=%u vm=0x%02x aot=0x%02x)", i, vl, vp[i], ap[i]);
        fail_msg(label, msg); return 1;
    }
    return 0;
}

static void fuzz_tap_app(const char *dir, const char *ambc, const AmAotVTable *vt, int32_t w0, int32_t h0,
                         int turns, uint32_t rst_mod, uint32_t h_span, const char *label,
                         uint8_t *vp, uint8_t *ap, uint64_t *rng) {
    AmApp *vm = make_app_vm(dir, ambc), *aot = make_app_aot(vt);
    if (!vm || !aot) { fail_msg(label, "create failed"); if (vm) am_app_destroy(vm); if (aot) am_app_destroy(aot); return; }
    Ev e; uint32_t gen = 1U;
    size_t n = enc_vp(&e, 0, 0, 0, 16, w0 * 16, h0 * 16, gen);
    parity_frame_bufs(vm, aot, e.buf, n, vp, ap, label);
    for (int i = 0; i < turns; ++i) {
        uint32_t ep = am_app_committed_view_epoch(vm), fs = am_app_committed_frame_seq(vm);
        if (rand_u32(rng, rst_mod) == 0U) {
            int32_t sc = 16 + (int32_t)rand_u32(rng, 113U);
            int32_t w = (240 + (int32_t)rand_u32(rng, 600U)) * 16;
            int32_t h = (320 + (int32_t)rand_u32(rng, h_span)) * 16;
            n = enc_vp(&e, AM_EV_FLAG_REQUEST_RESET, ep, fs, sc, w, h, ++gen);
        } else n = enc_tap(&e, ep, fs, 3U, 1U);
        if (parity_frame_bufs(vm, aot, e.buf, n, vp, ap, label) != 0) break;
    }
    am_app_destroy(vm); am_app_destroy(aot);
}

static void check_randomized_vm_aot_fuzz(const char *dir) {
    uint8_t *vp = (uint8_t *)malloc(1024U * 1024U), *ap = (uint8_t *)malloc(1024U * 1024U);
    REQUIRE(vp && ap);
    uint64_t rng = UINT64_C(0x517cc1b727220a95);
    fuzz_tap_app(dir, "app_counter.ambc", &counter_vtable, 320, 640, 160, 5U, 900U, "fuzz_counter", vp, ap, &rng);
    {
        AmApp *vm = make_app_vm(dir, "app_pulse.ambc"), *aot = make_app_aot(&pulse_vtable);
        if (!vm || !aot) { fail_msg("fuzz_pulse", "create failed"); if (vm) am_app_destroy(vm); if (aot) am_app_destroy(aot); }
        else {
            Ev e; uint32_t gen = 1U, sseq = 0U; int32_t vp_h = 640 * 16;
            size_t n = enc_vp(&e, 0, 0, 0, 16, 360 * 16, vp_h, gen);
            parity_frame_bufs(vm, aot, e.buf, n, vp, ap, "fuzz_pulse_boot");
            for (int i = 0; i < 260; ++i) {
                uint32_t ep = am_app_committed_view_epoch(vm), fs = am_app_committed_frame_seq(vm);
                if (rand_u32(&rng, 12U) == 0U) {
                    int32_t sc = 16 + (int32_t)rand_u32(&rng, 113U);
                    int32_t w = (280 + (int32_t)rand_u32(&rng, 520U)) * 16;
                    vp_h = (320 + (int32_t)rand_u32(&rng, 640U)) * 16;
                    n = enc_vp(&e, AM_EV_FLAG_REQUEST_RESET, ep, fs, sc, w, vp_h, ++gen);
                } else {
                    int64_t max_y = 10000LL * 640LL - (int64_t)vp_h;
                    int64_t y = (int64_t)rand_u32(&rng, (uint32_t)(max_y > 0 ? max_y : 1));
                    int32_t vel = (int32_t)rand_u32(&rng, 8192U) - 4096;
                    n = enc_scroll(&e, ep, fs, 1U, y, vp_h, vel, 0U, ++sseq);
                }
                if (parity_frame_bufs(vm, aot, e.buf, n, vp, ap, "fuzz_pulse") != 0) break;
            }
            am_app_destroy(vm); am_app_destroy(aot);
        }
    }
    fuzz_tap_app(dir, "app_edge.ambc", &edge_vtable, 400, 600, 100, 4U, 600U, "fuzz_edge", vp, ap, &rng);
    free(vp); free(ap);
}

static void check_parity_app(const char *label, const char *ambc, const AmAotVTable *vt,
                             const char *dir, int taps, int scrolls, uint32_t snode) {
    uint8_t *vp = (uint8_t *)malloc(1024U * 1024U), *ap = (uint8_t *)malloc(1024U * 1024U);
    AmApp *vm = make_app_vm(dir, ambc), *aot = make_app_aot(vt);
    REQUIRE(vp && ap);
    if (!vm || !aot) { fail_msg(label, "could not create apps"); }
    else {
        Ev e;
        size_t n = enc_vp(&e, 0, 0, 0, AM_SCALE_Q4_MIN, 1024 * AM_Q4_UNIT, 768 * AM_Q4_UNIT, 1);
        parity_frame_bufs(vm, aot, e.buf, n, vp, ap, label);
        for (int i = 0; i < taps; ++i) {
            n = enc_tap(&e, am_app_committed_view_epoch(vm), am_app_committed_frame_seq(vm), 3U, 1U);
            parity_frame_bufs(vm, aot, e.buf, n, vp, ap, label);
        }
        for (int i = 0; i < scrolls; ++i) {
            n = enc_scroll(&e, am_app_committed_view_epoch(vm), am_app_committed_frame_seq(vm),
                           snode, (int64_t)(i + 1) * 40 * AM_Q4_UNIT, 400 * AM_Q4_UNIT, 0, 0U, (uint32_t)(i + 1));
            parity_frame_bufs(vm, aot, e.buf, n, vp, ap, label);
        }
    }
    if (vm) { am_app_destroy(vm); }
    if (aot) { am_app_destroy(aot); }
    free(vp); free(ap);
}

static void check_trap_vm(const char *label, const char *ambc, const char *dir, int want_rc, bool chk_val, int64_t want_v) {
    char path[512], msg[128]; size_t n = 0;
    snprintf(path, sizeof(path), "%s/%s", dir, ambc);
    uint8_t *b = am_test_slurp(path, AM_BC_MAX_BYTES, &n);
    if (!b) { fail_msg(label, "cannot read fixture"); return; }
    AmApp *app = am_app_create(0U);
    if (!app) { free(b); fail_msg(label, "am_app_create failed"); return; }
    int rc = am_app_load_bytecode(app, b, n);
    free(b);
    int64_t got = 0;
    bool ok = (rc == want_rc) && (!chk_val || (am_val_get_i64(app->committed_state, &got) && got == want_v));
    am_app_destroy(app);
    if (!ok) { snprintf(msg, sizeof(msg), "rc=%d want=%d val=%lld want_v=%lld", rc, want_rc, (long long)got, (long long)want_v); fail_msg(label, msg); }
}

static void check_trap_aot(const char *label, const AmAotVTable *vt, int want_rc, bool chk_val, int64_t want_v) {
    AmApp *app = am_app_create(0U);
    if (!app) { fail_msg(label, "am_app_create failed"); return; }
    int rc = am_app_register_aot(app, vt);
    char msg[128];
    if (chk_val) {
        int64_t got = 0;
        bool ok = (rc == AM_OK) && am_val_get_i64(app->committed_state, &got) && got == want_v;
        am_app_destroy(app);
        if (!ok) { snprintf(msg, sizeof(msg), "rc=%d got=%lld want=%lld", rc, (long long)got, (long long)want_v); fail_msg(label, msg); }
        return;
    }
    if (rc == AM_OK) {
        Ev e; size_t n = enc_vp(&e, 0, 0, 0, AM_SCALE_Q4_MIN, 1024 * AM_Q4_UNIT, 768 * AM_Q4_UNIT, 1);
        AmPatchEnvelope pe; AmMeasureEnvelope me;
        rc = am_app_step(app, e.buf, n, &pe, &me);
    }
    am_app_destroy(app);
    if (rc != want_rc) { snprintf(msg, sizeof(msg), "rc=%d want=%d", rc, want_rc); fail_msg(label, msg); }
}

#ifndef ALIEN_TOUCH_RELEASE
static void check_hot_reload(const char *dir) {
    char path[512]; size_t key_len = 0, nonce_len = 0, req_len = 0;
    snprintf(path, sizeof(path), "%s/reload_key.bin", dir); uint8_t *key = am_test_slurp(path, AM_RELOAD_KEY_BYTES, &key_len);
    snprintf(path, sizeof(path), "%s/reload_nonce.bin", dir); uint8_t *nonce_h = am_test_slurp(path, AM_RELOAD_NONCE_BYTES, &nonce_len);
    snprintf(path, sizeof(path), "%s/reload_req.bin", dir); uint8_t *req = am_test_slurp(path, AM_RELOAD_REQ_HDR + AM_BC_MAX_BYTES, &req_len);
    if (!key || key_len != AM_RELOAD_KEY_BYTES || !nonce_h || nonce_len != AM_RELOAD_NONCE_BYTES || !req || req_len < AM_RELOAD_REQ_HDR) {
        fail_msg("hot_reload", "missing reload inputs"); free(key); free(nonce_h); free(req); return;
    }
    AmApp *app = make_app_vm(dir, "app_counter.ambc");
    if (!app) { fail_msg("hot_reload_boot", "make_app_vm failed"); free(key); free(nonce_h); free(req); return; }

    Ev e; size_t vn = enc_vp(&e, 0, 0, 0, AM_SCALE_Q4_MIN, 1024 * AM_Q4_UNIT, 768 * AM_Q4_UNIT, 1);
    uint8_t *bp = (uint8_t *)malloc(1024U * 1024U); uint32_t blen = 0;
    int brc = bp ? step_commit_and_dump(app, e.buf, vn, bp, &blen) : AM_ERR_OOM;
    free(bp);
    if (brc != AM_OK) {
        char msg[64]; snprintf(msg, sizeof(msg), "boot rc=%d", brc);
        fail_msg("hot_reload_boot", msg); am_app_destroy(app); free(key); free(nonce_h); free(req); return;
    }

    AmReloadAuth auth; am_reload_auth_init(&auth, key); am_reload_challenge(&auth, nonce_h);
    AmPatchEnvelope pe = {0}; AmMeasureEnvelope me = {0};
    uint8_t host_mac[32], want[32], dummy_mac[32];
    int init_rc = am_app_hot_reload_authenticated(app, &auth, req, req_len, NULL, 0, &pe, &me, host_mac);
    int rc = drain_measures(app, init_rc, &pe, &me);
    if (rc != AM_STATUS_PATCH_PENDING) {
        char msg[96]; snprintf(msg, sizeof(msg), "hot_reload rc=%d init=%d", rc, init_rc);
        fail_msg("hot_reload", msg); am_app_destroy(app); free(key); free(nonce_h); free(req); return;
    }
    int crc = am_app_commit(app, pe.pending_token);
    if (crc != AM_OK) {
        char msg[64]; snprintf(msg, sizeof(msg), "commit rc=%d", crc);
        fail_msg("hot_reload_commit", msg); am_app_destroy(app); free(key); free(nonce_h); free(req); return;
    }
    ack_effects(app);

    uint64_t rseq = am_rd_u64(req + 16);
    am_reload_host_mac(key, nonce_h, req, rseq, (int32_t)init_rc, want);
    if (memcmp(want, host_mac, 32) != 0) fail_msg("hot_reload_mac", "host_mac mismatch");

    /* Negative auth checks: replay, tampered body, wrong key. */
    am_reload_auth_init(&auth, key); am_reload_challenge(&auth, nonce_h); auth.last_reload_seq = rseq;
    if (am_app_hot_reload_authenticated(app, &auth, req, req_len, NULL, 0, &pe, &me, dummy_mac) != AM_ERR_RELOAD_SEQ)
        fail_msg("hot_reload_replay", "expected AM_ERR_RELOAD_SEQ");
    am_reload_auth_init(&auth, key); am_reload_challenge(&auth, nonce_h);
    req[AM_RELOAD_REQ_HDR + 10] ^= 0x01;
    if (am_app_hot_reload_authenticated(app, &auth, req, req_len, NULL, 0, &pe, &me, dummy_mac) != AM_ERR_AUTH)
        fail_msg("hot_reload_tamper", "expected AM_ERR_AUTH");
    req[AM_RELOAD_REQ_HDR + 10] ^= 0x01;
    uint8_t badkey[AM_RELOAD_KEY_BYTES]; memcpy(badkey, key, sizeof(badkey)); badkey[0] ^= 0x7F;
    AmReloadAuth bauth; am_reload_auth_init(&bauth, badkey); am_reload_challenge(&bauth, nonce_h);
    if (am_app_hot_reload_authenticated(app, &bauth, req, req_len, NULL, 0, &pe, &me, dummy_mac) != AM_ERR_AUTH)
        fail_msg("hot_reload_badkey", "expected AM_ERR_AUTH");

    /* Prebody length boundaries: AM_BC_MAX_BYTES+1, 79 (under min), 80 (exact min). */
    const struct { const char *lbl; uint32_t sz; int want_rc; } k_pb[] = {
        { "hot_reload_prebody_over_max", AM_BC_MAX_BYTES + 1U, AM_ERR_INVALID },
        { "hot_reload_prebody_under_min", AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES - 1U, AM_ERR_INVALID },
        { "hot_reload_prebody_at_min", AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES, AM_OK },
    };
    for (size_t i = 0; i < sizeof(k_pb) / sizeof(k_pb[0]); ++i) {
        uint8_t hdr[AM_RELOAD_REQ_HDR]; uint32_t pb_len = 0;
        memcpy(hdr, req, sizeof(hdr)); am_wr_u32(hdr + 24, k_pb[i].sz);
        int prc = am_reload_check_prebody(hdr, sizeof(hdr), &pb_len);
        if (prc != k_pb[i].want_rc || (k_pb[i].want_rc == AM_OK && pb_len != k_pb[i].sz))
            fail_msg(k_pb[i].lbl, "prebody boundary mismatch");
    }

    /* Fresh AmReloadAuth re-init rejects replayed seq. */
    AmReloadAuth fresh; am_reload_auth_init(&fresh, key); am_reload_challenge(&fresh, nonce_h);
    fresh.last_reload_seq = rseq;
    const uint8_t *ao = NULL; uint32_t al = 0; uint64_t so = 0; uint8_t no[16];
    if (am_reload_verify_request(&fresh, req, req_len, &ao, &al, &so, no) != AM_ERR_RELOAD_SEQ)
        fail_msg("hot_reload_auth_reinit", "expected AM_ERR_RELOAD_SEQ");

    am_app_destroy(app); free(key); free(nonce_h); free(req);
}
#endif

int main(int argc, char **argv) {
    if (argc != 2) { fprintf(stderr, "usage: %s SCRATCH_DIR\n", argv[0]); return 2; }
    const char *dir = argv[1];

    const struct { const char *lbl, *ambc; const AmAotVTable *vt; int taps, scrolls; uint32_t sn; } k_par[] = {
        { "parity_counter", "app_counter.ambc", &counter_vtable, 12, 0, 0 },
        { "parity_spacer",  "app_spacer.ambc",  &spacer_vtable,   0, 0, 0 },
        { "parity_pulse",   "app_pulse.ambc",   &pulse_vtable,    0, 60, 1 },
        { "parity_edge",    "app_edge.ambc",    &edge_vtable,     3, 0, 0 },
    };
    for (size_t i = 0; i < sizeof(k_par) / sizeof(k_par[0]); ++i)
        check_parity_app(k_par[i].lbl, k_par[i].ambc, k_par[i].vt, dir, k_par[i].taps, k_par[i].scrolls, k_par[i].sn);
    check_randomized_vm_aot_fuzz(dir);

    const struct { const char *vlbl, *albl, *ambc; const AmAotVTable *vt; int rc; bool cv; int64_t val; } k_traps[] = {
        { "trap_inftail_vm", "trap_inftail_aot", "app_inftail.ambc", &inftail_vtable, AM_ERR_FUEL, false, 0 },
        { "trap_fib_vm",     "trap_fib_aot",     "app_fib.ambc",     &fib_vtable,     AM_ERR_FUEL, false, 0 },
        { "trap_stack_vm",   "trap_stack_aot",   "app_stack.ambc",   &stack_vtable,   AM_ERR_STACK, false, 0 },
        { "trap_abs_vm",     "trap_abs_aot",     "app_trap_abs.ambc",&trap_abs_vtable,AM_ERR_OVERFLOW, false, 0 },
        { "trap_clamp_vm",   "trap_clamp_aot",   "app_trap_clamp.ambc",&trap_clamp_vtable,AM_ERR_INVALID, false, 0 },
        { "shadow_vm_boot",  "shadow_aot_parity","app_shadow.ambc",  &shadow_vtable,  AM_OK, true, 15 },
        { "r15scope_vm_value","r15scope_aot_value","app_r15scope.ambc",&r15scope_vtable,AM_OK, true, 1083 },
    };
    for (size_t i = 0; i < sizeof(k_traps) / sizeof(k_traps[0]); ++i) {
        check_trap_vm(k_traps[i].vlbl, k_traps[i].ambc, dir, k_traps[i].rc, k_traps[i].cv, k_traps[i].val);
        check_trap_aot(k_traps[i].albl, k_traps[i].vt, k_traps[i].rc, k_traps[i].cv, k_traps[i].val);
    }

#ifndef ALIEN_TOUCH_RELEASE
    check_hot_reload(dir);
#endif
    if (g_fails == 0) { printf("HARNESS_ALL_PASS\n"); return 0; }
    printf("HARNESS_FAILS=%d\n", g_fails);
    return 1;
}
