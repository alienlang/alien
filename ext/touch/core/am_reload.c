/*
 * ext/touch/core/am_reload.c -- Dev-only mutual HMAC-SHA256 hot-reload
 * handshake and transactional code + State migration (EXP-TOUCH 5.3).
 *
 * Compiled out completely with -DALIEN_TOUCH_RELEASE (zero reload symbols).
 *
 * Wire format (client -> host, after the host sent nonce_h[16]):
 *   nonce_c[16] reload_seq:u64 ambc_len:u32 client_mac[32] ambc[ambc_len]
 *   client_mac = HMAC(key, "AM-RELOAD-C2H-V1" || nonce_h || nonce_c
 *                          || reload_seq || ambc_len || SHA-256(ambc))
 * Host -> client reply:
 *   host_mac   = HMAC(key, "AM-RELOAD-H2C-V1" || nonce_h || nonce_c
 *                          || reload_seq || status:i32)
 * All integers little-endian. Every verification attempt consumes the open
 * challenge (single-use nonce); reload_seq must strictly increase.
 *
 * am_app_hot_reload stages new code + migrated State + FULL_RESET through
 * the same MEASURE_PENDING / PATCH_PENDING -> am_app_commit / am_app_abort
 * FSM as am_app_step (code_epoch + 1, next_view_epoch++ on reconcile).
 */
#include "am_runtime.h"

#ifndef ALIEN_TOUCH_RELEASE

static const uint8_t AM_RELOAD_C2H_LABEL[16] = {
    'A', 'M', '-', 'R', 'E', 'L', 'O', 'A', 'D', '-', 'C', '2', 'H', '-', 'V', '1'
};
static const uint8_t AM_RELOAD_H2C_LABEL[16] = {
    'A', 'M', '-', 'R', 'E', 'L', 'O', 'A', 'D', '-', 'H', '2', 'C', '-', 'V', '1'
};

#define AM_RELOAD_C2H_MSG (16U + 16U + 16U + 8U + 4U + 32U)
#define AM_RELOAD_H2C_MSG (16U + 16U + 16U + 8U + 4U)

/* ========================================================================= */
/* Handshake                                                                 */
/* ========================================================================= */

void am_reload_auth_init(AmReloadAuth *auth, const uint8_t key[AM_RELOAD_KEY_BYTES]) {
    am_memset(auth, 0, sizeof(*auth));
    am_memcpy(auth->key, key, AM_RELOAD_KEY_BYTES);
    auth->last_reload_seq = 0;
    auth->challenge_open = false;
}

void am_reload_challenge(AmReloadAuth *auth, const uint8_t nonce_h[AM_RELOAD_NONCE_BYTES]) {
    am_memcpy(auth->nonce_h, nonce_h, AM_RELOAD_NONCE_BYTES);
    auth->challenge_open = true;
}

void am_reload_client_mac(const uint8_t key[AM_RELOAD_KEY_BYTES],
                          const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                          uint64_t reload_seq, const uint8_t *ambc, uint32_t ambc_len,
                          uint8_t out_mac[32]) {
    uint8_t msg[AM_RELOAD_C2H_MSG];
    am_memcpy(msg, AM_RELOAD_C2H_LABEL, 16);
    am_memcpy(msg + 16, nonce_h, 16);
    am_memcpy(msg + 32, nonce_c, 16);
    am_wr_u64(msg + 48, reload_seq);
    am_wr_u32(msg + 56, ambc_len);
    am_sha256(ambc, ambc_len, msg + 60);
    am_hmac_sha256(key, AM_RELOAD_KEY_BYTES, msg, sizeof(msg), out_mac);
}

void am_reload_host_mac(const uint8_t key[AM_RELOAD_KEY_BYTES],
                        const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                        uint64_t reload_seq, int32_t status, uint8_t out_mac[32]) {
    uint8_t msg[AM_RELOAD_H2C_MSG];
    am_memcpy(msg, AM_RELOAD_H2C_LABEL, 16);
    am_memcpy(msg + 16, nonce_h, 16);
    am_memcpy(msg + 32, nonce_c, 16);
    am_wr_u64(msg + 48, reload_seq);
    am_wr_i32(msg + 56, status);
    am_hmac_sha256(key, AM_RELOAD_KEY_BYTES, msg, sizeof(msg), out_mac);
}

int am_reload_check_prebody(const uint8_t *hdr, size_t hdr_len, uint32_t *out_ambc_len) {
    if (hdr == NULL || hdr_len < AM_RELOAD_REQ_HDR) return AM_ERR_INVALID;
    uint32_t n = am_rd_u32(hdr + 24);
    if (n < AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES || n > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
    if (out_ambc_len != NULL) *out_ambc_len = n;
    return AM_OK;
}

int am_reload_verify_request(AmReloadAuth *auth, const uint8_t *req, size_t req_len,
                             const uint8_t **out_ambc, uint32_t *out_len,
                             uint64_t *out_seq, uint8_t out_nonce_c[16]) {
    if (auth == NULL || req == NULL) return AM_ERR_INVALID;
    if (!auth->challenge_open) return AM_ERR_AUTH;
    auth->challenge_open = false; /* single-use nonce, success or failure */
    uint32_t n = 0;
    int rc = am_reload_check_prebody(req, req_len, &n);
    if (rc != AM_OK) return rc;
    if (req_len != (size_t)AM_RELOAD_REQ_HDR + n) return AM_ERR_INVALID;
    uint64_t seq = am_rd_u64(req + 16);
    uint8_t mac[32];
    am_reload_client_mac(auth->key, auth->nonce_h, req, seq, req + AM_RELOAD_REQ_HDR, n, mac);
    if (!am_ct_memeq(mac, req + 28, 32)) return AM_ERR_AUTH;
    if (seq <= auth->last_reload_seq) return AM_ERR_RELOAD_SEQ;
    auth->last_reload_seq = seq;
    if (out_ambc != NULL) *out_ambc = req + AM_RELOAD_REQ_HDR;
    if (out_len != NULL) *out_len = n;
    if (out_seq != NULL) *out_seq = seq;
    if (out_nonce_c != NULL) am_memcpy(out_nonce_c, req, 16);
    return AM_OK;
}

bool am_reload_verify_host_mac(const uint8_t key[AM_RELOAD_KEY_BYTES],
                               const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                               uint64_t reload_seq, int32_t status, const uint8_t mac[32]) {
    uint8_t want[32];
    am_reload_host_mac(key, nonce_h, nonce_c, reload_seq, status, want);
    return am_ct_memeq(want, mac, 32);
}

/* ========================================================================= */
/* Transactional reload + State migration                                    */
/* ========================================================================= */

static bool desc_equal(const AmCodeSlot *a, const AmCodeSlot *b) {
    if (a->schema_hash != b->schema_hash || a->desc_len != b->desc_len) return false;
    return am_memcmp(a->desc, b->desc, a->desc_len) == 0;
}

/* Lossless 16-char lowercase hex of the old schema_hash (most significant first). */
static AmVal schema_hex(AmExecCtx *ctx, uint64_t h, int *err) {
    static const uint8_t digits[16] = {
        '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f'
    };
    uint8_t s[16];
    for (uint32_t i = 0; i < 16U; ++i) {
        s[i] = digits[(h >> (60U - 4U * i)) & 0xFU];
    }
    return am_rt_mk_str(ctx, s, 16, err);
}

static int reload_inner(AmApp *app, const uint8_t *ambc, size_t len,
                        const uint8_t *opt_vp, size_t opt_vp_len,
                        bool allow_wave3_insets, bool allow_diff,
                        AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    AmCodeSlot *old = &app->code[app->code_active];
    uint32_t ns_idx = 1U - app->code_active;
    AmCodeSlot *ns = &app->code[ns_idx];
    if (!old->loaded || ambc == NULL || out_patch == NULL || out_measure == NULL ||
        (opt_vp == NULL && opt_vp_len != 0U)) return AM_ERR_INVALID;
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    if (app->committed_code_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    AmEvHdr vh;
    am_memset(&vh, 0, sizeof(vh));
    bool reload_insets_pair = false;
    if (opt_vp != NULL && opt_vp_len != 0U) {
        rc = am_amev_decode_profile((uint32_t)app->profile, opt_vp, opt_vp_len, &vh,
                                    app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
        if (rc != AM_OK) return rc;
        if (vh.flags != 0U && vh.flags != AM_EV_FLAG_REQUEST_RESET) return AM_ERR_INVALID;
        if (allow_wave3_insets && app->profile == AM_PROFILE_WAVE3_V1) {
            /* §A.5.3: Wave 3 opt_viewport_amev must be an exact [VIEWPORT, INSETS] pair. */
            if (vh.event_count != 2U ||
                app->ev_recs[0].kind != AM_EV_VIEWPORT ||
                app->ev_recs[1].kind != AM_EV_INSETS ||
                app->ev_recs[0].aux_seq != app->ev_recs[1].aux_seq ||
                app->ev_recs[0].timestamp_ms != app->ev_recs[1].timestamp_ms) {
                return AM_ERR_INVALID;
            }
            reload_insets_pair = true;
        } else {
            bool has_insets = false;
            for (uint32_t i = 0; i < vh.event_count; ++i) {
                if (app->ev_recs[i].kind == AM_EV_INSETS) has_insets = true;
                else if (app->ev_recs[i].kind != AM_EV_VIEWPORT) return AM_ERR_INVALID;
            }
            if (has_insets) {
                if (!allow_wave3_insets || app->profile != AM_PROFILE_UI_V1 ||
                    vh.event_count != 2U ||
                    app->ev_recs[0].kind != AM_EV_VIEWPORT ||
                    app->ev_recs[1].kind != AM_EV_INSETS ||
                    app->ev_recs[0].aux_seq != app->ev_recs[1].aux_seq ||
                    app->ev_recs[0].timestamp_ms != app->ev_recs[1].timestamp_ms) {
                    return AM_ERR_INVALID;
                }
                reload_insets_pair = true;
            }
        }
    } else if (allow_wave3_insets && app->profile == AM_PROFILE_WAVE3_V1 && !app->has_tree) {
        /* §A.5.3: pre-first-mount Wave 3 reload requires a nonempty VIEWPORT+INSETS pair. */
        return AM_ERR_INVALID;
    }
    ns->loaded = false;
    rc = am_vm_load_slot(app, ns, ambc, len);
    if (rc != AM_OK) {
        ns->loaded = false;
        am_arena_reset(&ns->str_arena);
        return rc;
    }
    am_turn_begin(app, AM_TK_RELOAD);
    AmTurn *t = &app->turn;
    t->staged_code_slot = ns_idx;
    t->staged_code_epoch = app->committed_code_epoch + 1U;
    bool same_schema = desc_equal(old, ns);
    bool has_migrate = (ns->is_aot && ns->aot->fn_migrate != NULL) ||
                       (!ns->is_aot && ns->hdr.entry_migrate != AM_BC_ENTRY_ABSENT);
    /* Differential hot reload: preserve mounted native views and emit minimal
     * AMBP diff ops when schema is unchanged and a live shadow tree exists. */
    bool can_diff = allow_diff && app->has_tree && !app->force_full_reset &&
                    opt_vp_len == 0U && same_schema;
    t->want_full_reset = !can_diff;
    t->is_reload = true;
    t->pending_async_count = 0;
    t->staged_next_effect_id = 1;
    if (reload_insets_pair) {
        /* Environment-only staging during reload: does NOT call update() (§A.5.3). */
        rc = am_insets_admit(app, &app->ev_recs[0], &app->ev_recs[1]);
    } else {
        for (uint32_t i = 0; i < vh.event_count && rc == AM_OK; ++i) {
            rc = am_viewport_admit(app, &app->ev_recs[i]);
        }
    }
    /* When differential hot reload encounters a schema change without an
     * explicit migrate() entrypoint, fall back to a clean init() state reset
     * plus FULL_RESET patch (matching diff_hot_reload_state_and_rollback_safety). */
    bool reset_state = allow_diff && !same_schema && !has_migrate;
    /* 1. serialize committed State under the old schema (old spaces) */
    uint32_t amst_len = 0;
    if (rc == AM_OK && !reset_state) {
        am_ctx_setup(app, &app->ctx, old);
        rc = am_amst_encode(&app->ctx, app->committed_state, old->desc, old->desc_len,
                            app->reload_buf, app->cfg.reload_amst_bytes, &amst_len);
    }
    /* 2. decode directly (identical descriptor), migrate(amst, old_hex), or
     *    reset via init() on unmigrated differential schema change. */
    AmVal st = AM_NIL;
    if (rc == AM_OK) {
        am_ctx_setup(app, &app->ctx, ns);
        if (same_schema) {
            rc = am_amst_decode_direct(&app->ctx, app->reload_buf, amst_len, ns->desc, ns->desc_len, &st);
        } else if (has_migrate) {
            AmVal amst = AM_NIL, hex = AM_NIL;
            int err = 0;
            rc = am_amst_decode_amstval(&app->ctx, app->reload_buf, amst_len, &amst);
            if (rc == AM_OK) {
                hex = schema_hex(&app->ctx, old->schema_hash, &err);
                rc = err;
            }
            if (rc == AM_OK) rc = am_engine_migrate(app, ns, amst, hex, &st);
        } else if (reset_state) {
            rc = am_engine_init(app, ns, &st);
        } else {
            rc = AM_ERR_SCHEMA_MISMATCH;
        }
    }
    if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, ns->desc, ns->desc_len);
    if (rc != AM_OK) {
        am_turn_rollback(app);
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, old);
        return rc;
    }
    rc = am_turn_view_and_pipeline(app, st, true, out_patch, out_measure);
    if (rc < 0) {
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    }
    return rc;
}

static int hot_reload_dispatch(AmApp *app, const uint8_t *ambc, size_t len,
                               const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                               bool allow_wave3_insets, bool allow_diff,
                               AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_patch != NULL) am_memset(out_patch, 0, sizeof(*out_patch));
    if (out_measure != NULL) am_memset(out_measure, 0, sizeof(*out_measure));
    rc = reload_inner(app, ambc, len, opt_viewport_amev, opt_vp_len,
                      allow_wave3_insets, allow_diff, out_patch, out_measure);
    am_app_leave(app);
    return rc;
}

int am_app_hot_reload(AmApp *app, const uint8_t *ambc, size_t len,
                      const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                      AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    return hot_reload_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len, true, false,
                               out_patch, out_measure);
}

int am_app_hot_reload_diff(AmApp *app, const uint8_t *ambc, size_t len,
                           const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                           AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    return hot_reload_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len, true, true,
                               out_patch, out_measure);
}

int am_app_hot_reload_authenticated(AmApp *app, AmReloadAuth *auth,
                                    const uint8_t *req, size_t req_len,
                                    const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                                    AmPatchEnvelope *out_patch,
                                    AmMeasureEnvelope *out_measure,
                                    uint8_t out_host_mac[32]) {
    if (out_host_mac != NULL) am_memset(out_host_mac, 0, 32);
    const uint8_t *ambc = NULL;
    uint32_t n = 0;
    uint64_t seq = 0;
    uint8_t nonce_c[16];
    int rc = am_reload_verify_request(auth, req, req_len, &ambc, &n, &seq, nonce_c);
    if (rc != AM_OK) return rc;
    rc = hot_reload_dispatch(app, ambc, n, opt_viewport_amev, opt_vp_len, false, false,
                             out_patch, out_measure);
    if (out_host_mac != NULL) am_reload_host_mac(auth->key, auth->nonce_h, nonce_c, seq, (int32_t)rc, out_host_mac);
    return rc;
}

#else  /* ALIEN_TOUCH_RELEASE */

/* Release builds carry zero reload symbols; keep the translation unit non-empty. */
typedef int am_reload_release_excluded_t;

#endif /* ALIEN_TOUCH_RELEASE */
