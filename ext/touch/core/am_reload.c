/*
 * ext/touch/core/am_reload.c -- Dev-only mutual HMAC-SHA256 hot-reload
 * handshake and transactional code + State migration (TOUCH 5.3).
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

static int reload_parse_opt_vp(AmApp *app, const uint8_t *opt_vp, size_t opt_vp_len,
                               bool allow_wave3_insets, AmEvHdr *vh, bool *out_insets_pair) {
    am_memset(vh, 0, sizeof(*vh));
    *out_insets_pair = false;
    if (opt_vp != NULL && opt_vp_len != 0U) {
        int rc = am_amev_decode_profile((uint32_t)app->profile, opt_vp, opt_vp_len, vh,
                                        app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
        if (rc != AM_OK) return rc;
        if (vh->flags != 0U && vh->flags != AM_EV_FLAG_REQUEST_RESET) return AM_ERR_INVALID;
        if (allow_wave3_insets && app->profile == AM_PROFILE_WAVE3_V1) {
            /* §A.5.3: Wave 3 opt_viewport_amev must be an exact [VIEWPORT, INSETS] pair. */
            if (vh->event_count != 2U ||
                app->ev_recs[0].kind != AM_EV_VIEWPORT ||
                app->ev_recs[1].kind != AM_EV_INSETS ||
                app->ev_recs[0].aux_seq != app->ev_recs[1].aux_seq ||
                app->ev_recs[0].timestamp_ms != app->ev_recs[1].timestamp_ms) {
                return AM_ERR_INVALID;
            }
            *out_insets_pair = true;
        } else {
            bool has_insets = false;
            for (uint32_t i = 0; i < vh->event_count; ++i) {
                if (app->ev_recs[i].kind == AM_EV_INSETS) has_insets = true;
                else if (app->ev_recs[i].kind != AM_EV_VIEWPORT) return AM_ERR_INVALID;
            }
            if (has_insets) {
                if (!allow_wave3_insets || app->profile != AM_PROFILE_UI_V1 ||
                    vh->event_count != 2U ||
                    app->ev_recs[0].kind != AM_EV_VIEWPORT ||
                    app->ev_recs[1].kind != AM_EV_INSETS ||
                    app->ev_recs[0].aux_seq != app->ev_recs[1].aux_seq ||
                    app->ev_recs[0].timestamp_ms != app->ev_recs[1].timestamp_ms) {
                    return AM_ERR_INVALID;
                }
                *out_insets_pair = true;
            }
        }
    } else if (allow_wave3_insets && app->profile == AM_PROFILE_WAVE3_V1 && !app->has_tree) {
        /* §A.5.3: pre-first-mount Wave 3 reload requires a nonempty VIEWPORT+INSETS pair. */
        return AM_ERR_INVALID;
    }
    return AM_OK;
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
    bool reload_insets_pair = false;
    rc = reload_parse_opt_vp(app, opt_vp, opt_vp_len, allow_wave3_insets, &vh, &reload_insets_pair);
    if (rc != AM_OK) return rc;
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


/* ========================================================================= */
/* Wave 10 Track B: AMDP v1 delta-patch applicator                           */
/* ========================================================================= */

/* Minimal non-allocating parse of a base AMBC: validates the top-level
 * section offsets against AM_BC_MAX_* ceilings. The trailing SHA-256 is
 * checked separately (and cross-checked against the AMDP header). */
typedef struct {
    uint32_t       const_count;
    uint32_t       str_count;
    uint16_t       fn_count;
    uint16_t       entry_init, entry_update, entry_view;
    uint16_t       entry_migrate, entry_render_row;
    uint32_t       code_words;
    uint32_t       str_pool_bytes;
    uint32_t       cap_mask;
    uint64_t       schema_hash;
    uint32_t       consts_off;
    uint32_t       str_entries_off;
    uint32_t       str_bytes_off;
    uint32_t       fn_table_off;
    uint32_t       code_off;
    uint32_t       desc_len;
    uint32_t       desc_off;
} BaseBc;

static int parse_base_ambc(const uint8_t *buf, size_t len, BaseBc *b) {
    if (buf == NULL || b == NULL) return AM_ERR_INVALID;
    if (len < (size_t)AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES ||
        len > AM_BC_MAX_BYTES) return AM_ERR_VERIFY;
    am_memset(b, 0, sizeof(*b));
    if (am_rd_u32(buf) != AM_MAGIC_AMBC) return AM_ERR_VERIFY;
    if (am_rd_u16(buf + 4) != AM_PROTO_VERSION) return AM_ERR_VERIFY;
    if (am_rd_u16(buf + 6) != 0U) return AM_ERR_VERIFY;
    if ((size_t)am_rd_u32(buf + 8) != len) return AM_ERR_VERIFY;
    b->cap_mask = am_rd_u32(buf + 12);
    b->schema_hash = am_rd_u64(buf + 16);
    b->const_count = am_rd_u32(buf + 24);
    b->str_count = am_rd_u32(buf + 28);
    b->fn_count = am_rd_u16(buf + 32);
    b->entry_init = am_rd_u16(buf + 34);
    b->entry_update = am_rd_u16(buf + 36);
    b->entry_view = am_rd_u16(buf + 38);
    b->entry_migrate = am_rd_u16(buf + 40);
    b->entry_render_row = am_rd_u16(buf + 42);
    b->code_words = am_rd_u32(buf + 44);
    if (b->const_count > AM_BC_MAX_CONSTS || b->str_count > AM_BC_MAX_STRS) return AM_ERR_VERIFY;
    if (b->fn_count < 1U || b->fn_count > AM_BC_MAX_FNS) return AM_ERR_VERIFY;
    if (b->code_words < 1U || b->code_words > AM_BC_MAX_CODE_WORDS) return AM_ERR_VERIFY;
    uint64_t end = (uint64_t)len - AM_BC_SHA256_BYTES;
    uint64_t p = AM_AMBC_HDR_SIZE;
    b->consts_off = (uint32_t)p;
    p += (uint64_t)b->const_count * AM_BC_CONST_WIRE_SIZE;
    if (p > end) return AM_ERR_VERIFY;
    if (end - p < 4U) return AM_ERR_VERIFY;
    b->str_pool_bytes = am_rd_u32(buf + p);
    p += 4U;
    if (b->str_pool_bytes > AM_BC_MAX_STR_POOL) return AM_ERR_VERIFY;
    b->str_entries_off = (uint32_t)p;
    p += (uint64_t)b->str_count * AM_BC_STR_ENT_WIRE_SIZE;
    if (p > end) return AM_ERR_VERIFY;
    b->str_bytes_off = (uint32_t)p;
    uint64_t padded = ((uint64_t)b->str_pool_bytes + 3U) & ~(uint64_t)3U;
    p += padded;
    if (p > end) return AM_ERR_VERIFY;
    b->fn_table_off = (uint32_t)p;
    p += (uint64_t)b->fn_count * AM_BC_FN_ENT_WIRE_SIZE;
    if (p > end) return AM_ERR_VERIFY;
    b->code_off = (uint32_t)p;
    p += (uint64_t)b->code_words * 4U;
    if (p > end) return AM_ERR_VERIFY;
    for (uint32_t i = 0; i < b->fn_count; ++i) {
        uint32_t pc_s = am_rd_u32(buf + b->fn_table_off + (size_t)i * AM_BC_FN_ENT_WIRE_SIZE);
        uint32_t pc_e = am_rd_u32(buf + b->fn_table_off + (size_t)i * AM_BC_FN_ENT_WIRE_SIZE + 4U);
        if (pc_s >= pc_e || pc_e > b->code_words) return AM_ERR_VERIFY;
    }
    if (end - p < 4U) return AM_ERR_VERIFY;
    b->desc_len = am_rd_u32(buf + p);
    p += 4U;
    b->desc_off = (uint32_t)p;
    if (end - p != b->desc_len) return AM_ERR_VERIFY;
    return AM_OK;
}

static bool amdp_u32_add_le(uint32_t a, uint32_t b, uint32_t limit) {
    return b <= limit && a <= limit - b;
}

static size_t amdp_find_patch(const uint8_t *amdp, size_t patches_off,
                              uint16_t patched_fn_count, uint32_t fn_idx) {
    size_t p = patches_off;
    for (uint32_t j = 0; j < patched_fn_count; ++j) {
        uint16_t idx = am_rd_u16(amdp + p);
        uint32_t wc = am_rd_u32(amdp + p + 8U);
        if ((uint32_t)idx == fn_idx) return p;
        p += 12U + (size_t)wc * 4U;
    }
    return 0U;
}

int am_bc_apply_delta(const uint8_t *base_ambc, size_t base_len,
                      const uint8_t *amdp, size_t amdp_len,
                      uint8_t *out_ambc, size_t out_cap, size_t *out_len) {
    if (out_len != NULL) *out_len = 0U;
    if (base_ambc == NULL || amdp == NULL || out_ambc == NULL) return AM_ERR_INVALID;
    if (amdp_len < AM_AMDP_HDR_SIZE || amdp_len > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
    if (am_rd_u32(amdp) != AM_AMDP_MAGIC) return AM_ERR_INVALID;
    if (am_rd_u16(amdp + 4) != AM_AMDP_VERSION) return AM_ERR_INVALID;
    if (am_rd_u16(amdp + 6) != 0U) return AM_ERR_INVALID;
    if (am_rd_u16(amdp + 82) != 0U) return AM_ERR_INVALID;

    BaseBc base;
    int rc = parse_base_ambc(base_ambc, base_len, &base);
    if (rc != AM_OK) return rc;
    uint8_t base_digest[AM_BC_SHA256_BYTES];
    am_sha256(base_ambc, base_len - AM_BC_SHA256_BYTES, base_digest);
    if (!am_ct_memeq(base_digest, base_ambc + base_len - AM_BC_SHA256_BYTES,
                     AM_BC_SHA256_BYTES)) return AM_ERR_VERIFY;
    if (!am_ct_memeq(base_digest, amdp + 8, AM_BC_SHA256_BYTES)) return AM_ERR_VERIFY;

    uint32_t new_const_count = am_rd_u32(amdp + 72);
    uint32_t new_str_count = am_rd_u32(amdp + 76);
    uint16_t patched_fn_count = am_rd_u16(amdp + 80);
    if (new_const_count > AM_BC_MAX_CONSTS) return AM_ERR_INVALID;
    if (new_str_count > AM_BC_MAX_STRS) return AM_ERR_INVALID;
    if (patched_fn_count > base.fn_count) return AM_ERR_INVALID;
    if (!amdp_u32_add_le(base.const_count, new_const_count, AM_BC_MAX_CONSTS)) return AM_ERR_INVALID;
    if (!amdp_u32_add_le(base.str_count, new_str_count, AM_BC_MAX_STRS)) return AM_ERR_INVALID;

    size_t pos = AM_AMDP_HDR_SIZE;
    if (amdp_len - pos < (uint64_t)new_const_count * AM_BC_CONST_WIRE_SIZE) return AM_ERR_INVALID;
    uint32_t new_consts_off = (uint32_t)pos;
    pos += (size_t)new_const_count * AM_BC_CONST_WIRE_SIZE;

    size_t new_strs_off = pos;
    uint32_t total_new_str_bytes = 0;
    for (uint32_t i = 0; i < new_str_count; ++i) {
        if (amdp_len - pos < 4U) return AM_ERR_INVALID;
        uint32_t sl = am_rd_u32(amdp + pos);
        if (sl > AM_STR_MAX_BYTES) return AM_ERR_INVALID;
        if (amdp_len - pos - 4U < sl) return AM_ERR_INVALID;
        if (!am_utf8_valid(amdp + pos + 4U, sl)) return AM_ERR_UTF8;
        if (!amdp_u32_add_le(total_new_str_bytes, sl, AM_BC_MAX_STR_POOL)) return AM_ERR_INVALID;
        total_new_str_bytes += sl;
        pos += 4U + (size_t)sl;
    }
    if (!amdp_u32_add_le(base.str_pool_bytes, total_new_str_bytes, AM_BC_MAX_STR_POOL)) {
        return AM_ERR_INVALID;
    }

    size_t patches_off = pos;
    uint8_t patched_mask[AM_BC_MAX_FNS / 8U + 1U];
    am_memset(patched_mask, 0, sizeof(patched_mask));
    uint32_t new_code_words_sum = 0;
    for (uint32_t i = 0; i < patched_fn_count; ++i) {
        if (amdp_len - pos < 12U) return AM_ERR_INVALID;
        uint16_t fn_idx = am_rd_u16(amdp + pos);
        uint16_t arity = am_rd_u16(amdp + pos + 2U);
        uint16_t locals = am_rd_u16(amdp + pos + 4U);
        uint16_t reserved = am_rd_u16(amdp + pos + 6U);
        uint32_t wc = am_rd_u32(amdp + pos + 8U);
        if (reserved != 0U) return AM_ERR_INVALID;
        if (fn_idx >= base.fn_count) return AM_ERR_INVALID;
        if (arity > AM_BC_MAX_ARITY || locals > AM_BC_MAX_LOCALS || arity > locals) return AM_ERR_INVALID;
        if (wc < 1U || wc > AM_BC_MAX_CODE_WORDS) return AM_ERR_INVALID;
        uint8_t bit = (uint8_t)(1U << (fn_idx & 7U));
        if ((patched_mask[fn_idx >> 3] & bit) != 0U) return AM_ERR_INVALID;
        patched_mask[fn_idx >> 3] = (uint8_t)(patched_mask[fn_idx >> 3] | bit);
        if (amdp_len - pos - 12U < (uint64_t)wc * 4U) return AM_ERR_INVALID;
        if (!amdp_u32_add_le(new_code_words_sum, wc, AM_BC_MAX_CODE_WORDS)) return AM_ERR_INVALID;
        new_code_words_sum += wc;
        pos += 12U + (size_t)wc * 4U;
    }
    if (pos != amdp_len) return AM_ERR_INVALID;

    uint32_t out_code_words = 0;
    for (uint32_t i = 0; i < base.fn_count; ++i) {
        uint8_t bit = (uint8_t)(1U << (i & 7U));
        bool is_patched = (patched_mask[i >> 3] & bit) != 0U;
        uint32_t wc = 0;
        if (is_patched) {
            size_t pm = amdp_find_patch(amdp, patches_off, patched_fn_count, i);
            wc = am_rd_u32(amdp + pm + 8U);
        } else {
            uint32_t pc_s = am_rd_u32(base_ambc + base.fn_table_off + 12U * i);
            uint32_t pc_e = am_rd_u32(base_ambc + base.fn_table_off + 12U * i + 4U);
            wc = pc_e - pc_s;
        }
        if (!amdp_u32_add_le(out_code_words, wc, AM_BC_MAX_CODE_WORDS)) return AM_ERR_INVALID;
        out_code_words += wc;
    }
    if (out_code_words < 1U) return AM_ERR_INVALID;

    uint32_t out_const_count = base.const_count + new_const_count;
    uint32_t out_str_count = base.str_count + new_str_count;
    uint32_t out_str_pool_bytes = base.str_pool_bytes + total_new_str_bytes;
    uint32_t out_str_pool_padded = (out_str_pool_bytes + 3U) & ~3U;

    uint64_t need = (uint64_t)AM_AMBC_HDR_SIZE
                  + (uint64_t)out_const_count * AM_BC_CONST_WIRE_SIZE
                  + 4U
                  + (uint64_t)out_str_count * AM_BC_STR_ENT_WIRE_SIZE
                  + out_str_pool_padded
                  + (uint64_t)base.fn_count * AM_BC_FN_ENT_WIRE_SIZE
                  + (uint64_t)out_code_words * 4U
                  + 4U
                  + base.desc_len
                  + AM_BC_SHA256_BYTES;
    if (need > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
    if (need > out_cap) return AM_ERR_OOM;

    am_memset(out_ambc, 0, (size_t)need);
    am_wr_u32(out_ambc, AM_MAGIC_AMBC);
    am_wr_u16(out_ambc + 4, AM_PROTO_VERSION);
    am_wr_u16(out_ambc + 6, 0);
    am_wr_u32(out_ambc + 8, (uint32_t)need);
    am_wr_u32(out_ambc + 12, base.cap_mask);
    am_wr_u64(out_ambc + 16, base.schema_hash);
    am_wr_u32(out_ambc + 24, out_const_count);
    am_wr_u32(out_ambc + 28, out_str_count);
    am_wr_u16(out_ambc + 32, base.fn_count);
    am_wr_u16(out_ambc + 34, base.entry_init);
    am_wr_u16(out_ambc + 36, base.entry_update);
    am_wr_u16(out_ambc + 38, base.entry_view);
    am_wr_u16(out_ambc + 40, base.entry_migrate);
    am_wr_u16(out_ambc + 42, base.entry_render_row);
    am_wr_u32(out_ambc + 44, out_code_words);

    uint32_t op = AM_AMBC_HDR_SIZE;
    if (base.const_count != 0U) {
        am_memcpy(out_ambc + op, base_ambc + base.consts_off,
                  (size_t)base.const_count * AM_BC_CONST_WIRE_SIZE);
    }
    op += base.const_count * AM_BC_CONST_WIRE_SIZE;
    for (uint32_t i = 0; i < new_const_count; ++i) {
        const uint8_t *c = amdp + new_consts_off + 12U * i;
        if (c[1] != 0U || c[2] != 0U || c[3] != 0U) return AM_ERR_INVALID;
        int64_t pl = am_rd_i64(c + 4);
        switch (c[0]) {
            case AM_CONST_I59:
                if (!am_i_mob_in_range(pl)) return AM_ERR_INVALID;
                break;
            case AM_CONST_STR:
                if (pl < 0 || pl >= (int64_t)out_str_count) return AM_ERR_INVALID;
                break;
            case AM_CONST_IMM:
                if (pl < AM_BC_IMM_NIL || pl > AM_BC_IMM_TRUE) return AM_ERR_INVALID;
                break;
            default:
                return AM_ERR_INVALID;
        }
    }
    if (new_const_count != 0U) {
        am_memcpy(out_ambc + op, amdp + new_consts_off,
                  (size_t)new_const_count * AM_BC_CONST_WIRE_SIZE);
    }
    op += new_const_count * AM_BC_CONST_WIRE_SIZE;

    am_wr_u32(out_ambc + op, out_str_pool_bytes);
    op += 4U;
    uint32_t entries_start = op;
    if (base.str_count != 0U) {
        am_memcpy(out_ambc + op, base_ambc + base.str_entries_off,
                  (size_t)base.str_count * AM_BC_STR_ENT_WIRE_SIZE);
    }
    op += base.str_count * AM_BC_STR_ENT_WIRE_SIZE;
    uint32_t cur_off = base.str_pool_bytes;
    size_t sp = new_strs_off;
    for (uint32_t i = 0; i < new_str_count; ++i) {
        uint32_t sl = am_rd_u32(amdp + sp);
        am_wr_u32(out_ambc + op, cur_off);
        am_wr_u32(out_ambc + op + 4U, sl);
        op += 8U;
        cur_off += sl;
        sp += 4U + (size_t)sl;
    }
    uint32_t pool_start = entries_start + out_str_count * AM_BC_STR_ENT_WIRE_SIZE;
    if (op != pool_start) return AM_ERR_INVALID;
    if (base.str_pool_bytes != 0U) {
        am_memcpy(out_ambc + op, base_ambc + base.str_bytes_off, base.str_pool_bytes);
    }
    op += base.str_pool_bytes;
    sp = new_strs_off;
    for (uint32_t i = 0; i < new_str_count; ++i) {
        uint32_t sl = am_rd_u32(amdp + sp);
        if (sl != 0U) {
            am_memcpy(out_ambc + op, amdp + sp + 4U, sl);
            op += sl;
        }
        sp += 4U + (size_t)sl;
    }
    op = pool_start + out_str_pool_padded;

    uint32_t pc = 0;
    for (uint32_t i = 0; i < base.fn_count; ++i) {
        uint8_t bit = (uint8_t)(1U << (i & 7U));
        bool is_patched = (patched_mask[i >> 3] & bit) != 0U;
        uint16_t arity, locals;
        uint32_t wc;
        if (is_patched) {
            size_t pm = amdp_find_patch(amdp, patches_off, patched_fn_count, i);
            arity = am_rd_u16(amdp + pm + 2U);
            locals = am_rd_u16(amdp + pm + 4U);
            wc = am_rd_u32(amdp + pm + 8U);
        } else {
            uint32_t pc_s = am_rd_u32(base_ambc + base.fn_table_off + (size_t)i * 12U);
            uint32_t pc_e = am_rd_u32(base_ambc + base.fn_table_off + (size_t)i * 12U + 4U);
            arity = am_rd_u16(base_ambc + base.fn_table_off + (size_t)i * 12U + 8U);
            locals = am_rd_u16(base_ambc + base.fn_table_off + (size_t)i * 12U + 10U);
            wc = pc_e - pc_s;
        }
        am_wr_u32(out_ambc + op, pc);
        am_wr_u32(out_ambc + op + 4U, pc + wc);
        am_wr_u16(out_ambc + op + 8U, arity);
        am_wr_u16(out_ambc + op + 10U, locals);
        op += 12U;
        pc += wc;
    }
    if (pc != out_code_words) return AM_ERR_INVALID;

    for (uint32_t i = 0; i < base.fn_count; ++i) {
        uint8_t bit = (uint8_t)(1U << (i & 7U));
        bool is_patched = (patched_mask[i >> 3] & bit) != 0U;
        if (is_patched) {
            size_t pm = amdp_find_patch(amdp, patches_off, patched_fn_count, i);
            uint32_t wc = am_rd_u32(amdp + pm + 8U);
            if (wc != 0U) am_memcpy(out_ambc + op, amdp + pm + 12U, (size_t)wc * 4U);
            op += wc * 4U;
        } else {
            uint32_t pc_s = am_rd_u32(base_ambc + base.fn_table_off + (size_t)i * 12U);
            uint32_t pc_e = am_rd_u32(base_ambc + base.fn_table_off + (size_t)i * 12U + 4U);
            uint32_t wc = pc_e - pc_s;
            if (wc != 0U) am_memcpy(out_ambc + op, base_ambc + base.code_off + (size_t)pc_s * 4U, (size_t)wc * 4U);
            op += wc * 4U;
        }
    }

    am_wr_u32(out_ambc + op, base.desc_len);
    op += 4U;
    if (base.desc_len != 0U) am_memcpy(out_ambc + op, base_ambc + base.desc_off, base.desc_len);
    op += base.desc_len;

    uint8_t target_digest[AM_BC_SHA256_BYTES];
    am_sha256(out_ambc, (size_t)op, target_digest);
    am_memcpy(out_ambc + op, target_digest, AM_BC_SHA256_BYTES);
    op += AM_BC_SHA256_BYTES;
    if ((uint64_t)op != need) return AM_ERR_INVALID;
    if (!am_ct_memeq(target_digest, amdp + 40, AM_BC_SHA256_BYTES)) return AM_ERR_VERIFY;

    if (out_len != NULL) *out_len = (size_t)op;
    return AM_OK;
}

/* ========================================================================= */
/* Structural field-name State migration                                     */
/* ========================================================================= */

/* AMSD descriptor kinds (duplicated from am_codec.c for zero coupling). */
#define AMR_SD_NIL    0U
#define AMR_SD_BOOL   1U
#define AMR_SD_I59    2U
#define AMR_SD_UTF8   3U
#define AMR_SD_LIST   4U
#define AMR_SD_VEC    5U
#define AMR_SD_STRUCT 6U
#define AMR_SD_ADT    7U
#define AMR_SD_REF    8U

typedef struct {
    AmExecCtx     *ctx;
    const uint8_t *d;
    uint32_t       d_len;
    uint32_t      *types;
    uint32_t       type_count;
    uint32_t       preserved;
    uint32_t       defaulted;
    uint16_t      *min_h;
} Mig;

#define MIG_H_INF 0xFFFFU

static bool mig_skip_name(const Mig *m, uint32_t pos, uint32_t *out) {
    if (pos > m->d_len || m->d_len - pos < 2U) return false;
    uint16_t nl = am_rd_u16(m->d + pos);
    pos += 2U;
    if (nl > m->d_len - pos) return false;
    *out = pos + nl;
    return true;
}

static bool mig_skip_texpr(const Mig *m, uint32_t pos, uint32_t *out) {
    uint32_t hops = 0;
    for (;;) {
        if (pos >= m->d_len || ++hops > AM_AMST_MAX_DEPTH + 16U) return false;
        uint8_t t = m->d[pos++];
        if (t == AMR_SD_LIST || t == AMR_SD_VEC) continue;
        if (t == AMR_SD_REF) {
            if (m->d_len - pos < 2U) return false;
            pos += 2U;
            *out = pos;
            return true;
        }
        if (t <= AMR_SD_UTF8) {
            *out = pos;
            return true;
        }
        return false;
    }
}

static int mig_index(Mig *m) {
    if (m->d == NULL || m->d_len < 2U) return AM_ERR_INVALID;
    uint32_t pos = 2U;
    m->type_count = am_rd_u16(m->d);
    m->types = NULL;
    if (m->type_count != 0U) {
        m->types = (uint32_t *)am_arena_alloc_raw(m->ctx->arena, 4U * (size_t)m->type_count);
        if (m->types == NULL) return AM_ERR_OOM;
    }
    for (uint32_t i = 0; i < m->type_count; ++i) {
        m->types[i] = pos;
        if (pos >= m->d_len) return AM_ERR_INVALID;
        uint8_t k = m->d[pos++];
        if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
        if (m->d_len - pos < 2U) return AM_ERR_INVALID;
        uint16_t cnt = am_rd_u16(m->d + pos);
        pos += 2U;
        if (k == AMR_SD_STRUCT) {
            for (uint32_t j = 0; j < cnt; ++j) {
                if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
                if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
            }
        } else if (k == AMR_SD_ADT) {
            for (uint32_t j = 0; j < cnt; ++j) {
                if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
                if (m->d_len - pos < 2U) return AM_ERR_INVALID;
                uint16_t fc = am_rd_u16(m->d + pos);
                pos += 2U;
                for (uint32_t x = 0; x < fc; ++x) {
                    if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
                }
            }
        } else {
            return AM_ERR_INVALID;
        }
    }
    if (pos >= m->d_len) return AM_ERR_INVALID;
    return (int)pos;
}

static bool mig_name_eq(const Mig *m, uint32_t name_off,
                        const uint8_t *s, uint32_t slen) {
    if (name_off > m->d_len || m->d_len - name_off < 2U) return false;
    uint16_t nl = am_rd_u16(m->d + name_off);
    if (nl != slen || nl > m->d_len - (name_off + 2U)) return false;
    return am_memcmp(m->d + name_off + 2U, s, slen) == 0;
}

static AmVal *mig_amst_fields(const AmExecCtx *ctx, AmVal v, uint16_t ctor,
                              uint32_t *out_fc) {
    AmStructObj *so = (AmStructObj *)am_val_obj(ctx, v, AM_TAG_STRUCT);
    if (so == NULL) return NULL;
    if (so->type_tag != am_struct_tag(AM_AMST_TYPE_ID, ctor)) return NULL;
    if (out_fc != NULL) *out_fc = so->field_count;
    return am_struct_fields(so);
}

static bool mig_struct_find(const AmExecCtx *ctx, AmVal struct_val,
                            const uint8_t *fname, uint32_t fnl, AmVal *out) {
    uint32_t fc;
    AmVal *f = mig_amst_fields(ctx, struct_val, AM_AMST_CTOR_STRUCT, &fc);
    if (f == NULL || fc != 2U) return false;
    AmVal *pairs; uint32_t pn;
    if (!am_val_get_vec(ctx, f[1], &pairs, &pn)) return false;
    for (uint32_t i = 0; i < pn; ++i) {
        AmPairObj *pr = (AmPairObj *)am_val_obj(ctx, pairs[i], AM_TAG_PAIR);
        if (pr == NULL) continue;
        const uint8_t *nb; uint32_t nl;
        if (!am_val_get_str(ctx, pr->car, &nb, &nl)) continue;
        if (nl == fnl && am_memcmp(nb, fname, fnl) == 0) {
            *out = pr->cdr;
            return true;
        }
    }
    return false;
}

static bool mig_adt_ctor(const Mig *m, uint32_t toff, uint32_t ctor_idx,
                         uint32_t *out_name_off, uint32_t *out_fc, uint32_t *out_foff) {
    uint32_t pos = 0;
    if (!mig_skip_name(m, toff + 1U, &pos)) return false;
    if (m->d_len - pos < 2U) return false;
    uint16_t cc = am_rd_u16(m->d + pos);
    pos += 2U;
    if (ctor_idx >= cc) return false;
    for (uint32_t c = 0; c < cc; ++c) {
        uint32_t noff = pos;
        if (!mig_skip_name(m, pos, &pos)) return false;
        if (m->d_len - pos < 2U) return false;
        uint16_t fc = am_rd_u16(m->d + pos);
        pos += 2U;
        if (c == ctor_idx) {
            if (out_name_off != NULL) *out_name_off = noff;
            if (out_fc != NULL) *out_fc = fc;
            if (out_foff != NULL) *out_foff = pos;
            return true;
        }
        for (uint32_t x = 0; x < fc; ++x) {
            if (!mig_skip_texpr(m, pos, &pos)) return false;
        }
    }
    return false;
}

/* Minimum finite default tree height for the type expression at `pos`, or
 * MIG_H_INF when no finite default exists (scalars, lists, and vecs synthesize
 * directly with height 0 without recursing into element types). */
static uint16_t mig_texpr_min_h(const Mig *m, uint32_t pos) {
    if (pos >= m->d_len) return MIG_H_INF;
    uint8_t t = m->d[pos];
    if (t == AMR_SD_REF) {
        if (m->d_len - pos < 3U) return MIG_H_INF;
        uint16_t idx = am_rd_u16(m->d + pos + 1U);
        if (idx >= m->type_count || m->min_h == NULL) return MIG_H_INF;
        return m->min_h[idx];
    }
    if (t <= AMR_SD_VEC) return 0U;
    return MIG_H_INF;
}

/* Least-fixed-point pass computing minimum finite default tree height min_h[tid]
 * across structs and mutually recursive ADTs (bounded by AM_AMST_MAX_DEPTH so
 * every finite pick strictly descends in min_h and never cycles). */
static int mig_compute_min_heights(Mig *m) {
    if (m->type_count == 0U) return AM_OK;
    m->min_h = (uint16_t *)am_arena_alloc_raw(m->ctx->arena, 2U * (size_t)m->type_count);
    if (m->min_h == NULL) return AM_ERR_OOM;
    for (uint32_t i = 0; i < m->type_count; ++i) m->min_h[i] = MIG_H_INF;
    uint32_t max_rounds = m->type_count;
    if (max_rounds > AM_AMST_MAX_DEPTH) max_rounds = AM_AMST_MAX_DEPTH;
    for (uint32_t round = 0; round < max_rounds; ++round) {
        bool changed = false;
        for (uint32_t tid = 0; tid < m->type_count; ++tid) {
            uint32_t pos = m->types[tid];
            if (pos >= m->d_len) return AM_ERR_INVALID;
            uint8_t k = m->d[pos++];
            if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
            if (m->d_len - pos < 2U) return AM_ERR_INVALID;
            uint16_t cnt = am_rd_u16(m->d + pos);
            pos += 2U;
            uint16_t best = MIG_H_INF;
            if (k == AMR_SD_STRUCT) {
                uint16_t max_f = 0U;
                bool ok = true;
                for (uint32_t j = 0; j < cnt; ++j) {
                    if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
                    uint16_t fh = mig_texpr_min_h(m, pos);
                    if (fh == MIG_H_INF) ok = false;
                    else if (fh > max_f) max_f = fh;
                    if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
                }
                if (ok && (uint32_t)max_f < AM_AMST_MAX_DEPTH) {
                    best = (uint16_t)(max_f + 1U);
                }
            } else if (k == AMR_SD_ADT) {
                for (uint32_t c = 0; c < cnt; ++c) {
                    if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
                    if (m->d_len - pos < 2U) return AM_ERR_INVALID;
                    uint16_t fc = am_rd_u16(m->d + pos);
                    pos += 2U;
                    uint16_t max_f = 0U;
                    bool ok = true;
                    for (uint32_t x = 0; x < fc; ++x) {
                        uint16_t fh = mig_texpr_min_h(m, pos);
                        if (fh == MIG_H_INF) ok = false;
                        else if (fh > max_f) max_f = fh;
                        if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
                    }
                    if (ok && (uint32_t)max_f < AM_AMST_MAX_DEPTH) {
                        uint16_t ch = (uint16_t)(max_f + 1U);
                        if (ch < best) best = ch;
                    }
                }
            } else {
                return AM_ERR_INVALID;
            }
            if (best < m->min_h[tid]) {
                m->min_h[tid] = best;
                changed = true;
            }
        }
        if (!changed) break;
    }
    return AM_OK;
}

/* Pick a terminating default constructor for the ADT at `toff`: among
 * constructors whose fields all have a finite default tree (per precomputed
 * `m->min_h`), choose the one with the minimum default tree height, breaking
 * ties by fewest fields (so nullary beats scalar-bearing), then lowest
 * constructor index. Fall back to constructor 0 only when no constructor has
 * a finite default. */
static bool mig_pick_adt_default_ctor(const Mig *m, uint32_t toff,
                                      uint32_t *out_ctor, uint32_t *out_fc, uint32_t *out_foff) {
    uint32_t pos = 0;
    if (!mig_skip_name(m, toff + 1U, &pos)) return false;
    if (m->d_len - pos < 2U) return false;
    uint16_t cc = am_rd_u16(m->d + pos);
    pos += 2U;
    if (cc == 0U) return false;
    uint32_t best_c = 0U, best_fc = 0U, best_foff = 0U;
    uint16_t best_h = MIG_H_INF;
    uint32_t best_tie_fc = 0xFFFFFFFFU;
    bool have_best = false;
    for (uint32_t c = 0; c < cc; ++c) {
        if (!mig_skip_name(m, pos, &pos)) return false;
        if (m->d_len - pos < 2U) return false;
        uint16_t fc = am_rd_u16(m->d + pos);
        pos += 2U;
        uint32_t foff = pos;
        uint16_t max_f = 0U;
        bool ok = true;
        for (uint32_t x = 0; x < fc; ++x) {
            uint16_t fh = mig_texpr_min_h(m, pos);
            if (fh == MIG_H_INF) ok = false;
            else if (fh > max_f) max_f = fh;
            if (!mig_skip_texpr(m, pos, &pos)) return false;
        }
        uint16_t ch = (ok && (uint32_t)max_f < AM_AMST_MAX_DEPTH)
                          ? (uint16_t)(max_f + 1U)
                          : MIG_H_INF;
        if (!have_best) {
            best_c = c;
            best_fc = fc;
            best_foff = foff;
            best_h = ch;
            best_tie_fc = (ch == MIG_H_INF) ? 0xFFFFFFFFU : (uint32_t)fc;
            have_best = true;
        } else if (ch != MIG_H_INF &&
                   (ch < best_h || (ch == best_h && (uint32_t)fc < best_tie_fc))) {
            best_c = c;
            best_fc = fc;
            best_foff = foff;
            best_h = ch;
            best_tie_fc = (uint32_t)fc;
        }
    }
    *out_ctor = best_c;
    *out_fc = best_fc;
    *out_foff = best_foff;
    return true;
}

static int mig_val(Mig *m, uint32_t tpos, AmVal old_amst, AmVal def_val,
                   uint32_t depth, AmVal *out);

static int mig_synth_default(Mig *m, uint32_t tpos, uint32_t depth, AmVal *out) {
    if (depth > AM_AMST_MAX_DEPTH) return AM_ERR_STATE_TOO_LARGE;
    if (tpos >= m->d_len) return AM_ERR_INVALID;
    uint8_t t = m->d[tpos];
    int err = 0;
    switch (t) {
        case AMR_SD_NIL:  *out = AM_NIL; return AM_OK;
        case AMR_SD_BOOL: *out = AM_FALSE; return AM_OK;
        case AMR_SD_I59:  *out = am_val_from_i59(0); return AM_OK;
        case AMR_SD_UTF8: {
            static const uint8_t empty[1] = { 0 };
            *out = am_rt_mk_str(m->ctx, empty, 0, &err);
            return err;
        }
        case AMR_SD_LIST: *out = AM_NIL; return AM_OK;
        case AMR_SD_VEC:  *out = am_rt_mk_vec(m->ctx, NULL, 0, &err); return err;
        case AMR_SD_REF: {
            if (m->d_len - tpos < 3U) return AM_ERR_INVALID;
            uint16_t idx = am_rd_u16(m->d + tpos + 1U);
            if (idx >= m->type_count) return AM_ERR_INVALID;
            uint32_t toff = m->types[idx];
            if (toff >= m->d_len) return AM_ERR_INVALID;
            uint8_t k = m->d[toff];
            if (k == AMR_SD_STRUCT) {
                uint32_t pos = 0;
                if (!mig_skip_name(m, toff + 1U, &pos)) return AM_ERR_INVALID;
                if (m->d_len - pos < 2U) return AM_ERR_INVALID;
                uint16_t fc = am_rd_u16(m->d + pos);
                pos += 2U;
                AmVal *flds = NULL;
                if (fc != 0U) {
                    flds = (AmVal *)am_arena_alloc_raw(m->ctx->arena, 8U * (size_t)fc);
                    if (flds == NULL) return AM_ERR_OOM;
                }
                for (uint32_t i = 0; i < fc; ++i) {
                    if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
                    int rc = mig_synth_default(m, pos, depth + 1U, &flds[i]);
                    if (rc != AM_OK) return rc;
                    if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
                }
                *out = am_rt_mk_struct(m->ctx, am_struct_tag((uint16_t)(idx + 1U), 0), flds, fc, &err);
                return err;
            }
            uint32_t ctor_idx = 0, fc = 0, foff = 0;
            if (!mig_pick_adt_default_ctor(m, toff, &ctor_idx, &fc, &foff)) return AM_ERR_INVALID;
            AmVal *flds = NULL;
            if (fc != 0U) {
                flds = (AmVal *)am_arena_alloc_raw(m->ctx->arena, 8U * (size_t)fc);
                if (flds == NULL) return AM_ERR_OOM;
            }
            uint32_t fpos = foff;
            for (uint32_t i = 0; i < fc; ++i) {
                int rc = mig_synth_default(m, fpos, depth + 1U, &flds[i]);
                if (rc != AM_OK) return rc;
                if (!mig_skip_texpr(m, fpos, &fpos)) return AM_ERR_INVALID;
            }
            *out = am_rt_mk_struct(m->ctx, am_struct_tag((uint16_t)(idx + 1U), (uint16_t)ctor_idx), flds, fc, &err);
            return err;
        }
        default: return AM_ERR_INVALID;
    }
}

static int mig_val(Mig *m, uint32_t tpos, AmVal old_amst, AmVal def_val,
                   uint32_t depth, AmVal *out) {
    if (depth > AM_AMST_MAX_DEPTH) return AM_ERR_STATE_TOO_LARGE;
    if (tpos >= m->d_len) return AM_ERR_INVALID;
    uint8_t t = m->d[tpos];
    int err = 0;
    uint32_t fc;
    AmVal *f;
    switch (t) {
        case AMR_SD_NIL:
            if (mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_NIL, &fc) != NULL) {
                m->preserved++;
            } else {
                m->defaulted++;
            }
            *out = AM_NIL;
            return AM_OK;
        case AMR_SD_BOOL:
            f = mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_BOOL, &fc);
            if (f != NULL && fc >= 1U && am_val_is_bool(f[0])) {
                m->preserved++;
                *out = f[0];
            } else {
                m->defaulted++;
                *out = def_val;
            }
            return AM_OK;
        case AMR_SD_I59: {
            f = mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_I59, &fc);
            int64_t x;
            if (f != NULL && fc >= 1U && am_val_get_i64(f[0], &x)) {
                m->preserved++;
                *out = f[0];
            } else {
                m->defaulted++;
                *out = def_val;
            }
            return AM_OK;
        }
        case AMR_SD_UTF8: {
            f = mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_UTF8, &fc);
            const uint8_t *sb; uint32_t sl;
            if (f != NULL && fc >= 1U && am_val_get_str(m->ctx, f[0], &sb, &sl)) {
                m->preserved++;
                *out = f[0];
            } else {
                m->defaulted++;
                *out = def_val;
            }
            return AM_OK;
        }
        case AMR_SD_LIST:
        case AMR_SD_VEC: {
            uint16_t want = (t == AMR_SD_LIST) ? AM_AMST_CTOR_LIST : AM_AMST_CTOR_VEC;
            f = mig_amst_fields(m->ctx, old_amst, want, &fc);
            AmVal *elems; uint32_t cn;
            if (f == NULL || fc < 1U || !am_val_get_vec(m->ctx, f[0], &elems, &cn)) {
                m->defaulted++;
                *out = def_val;
                return AM_OK;
            }
            AmVal def_template = AM_NIL;
            bool have_template = false;
            AmVal *def_elems; uint32_t def_cn;
            if (t == AMR_SD_VEC) {
                if (am_val_get_vec(m->ctx, def_val, &def_elems, &def_cn) && def_cn > 0U) {
                    def_template = def_elems[0];
                    have_template = true;
                }
            } else {
                AmPairObj *dp = (AmPairObj *)am_val_obj(m->ctx, def_val, AM_TAG_PAIR);
                if (dp != NULL) {
                    def_template = dp->car;
                    have_template = true;
                }
            }
            AmVal *tmp = NULL;
            if (cn != 0U) {
                tmp = (AmVal *)am_arena_alloc_raw(m->ctx->arena, 8U * (size_t)cn);
                if (tmp == NULL) return AM_ERR_OOM;
            }
            for (uint32_t i = 0; i < cn; ++i) {
                AmVal sub_def;
                if (have_template) {
                    sub_def = def_template;
                } else {
                    int rc = mig_synth_default(m, tpos + 1U, depth + 1U, &sub_def);
                    if (rc != AM_OK) return rc;
                }
                int rc = mig_val(m, tpos + 1U, elems[i], sub_def, depth + 1U, &tmp[i]);
                if (rc != AM_OK) return rc;
            }
            if (t == AMR_SD_VEC) {
                *out = am_rt_mk_vec(m->ctx, tmp, cn, &err);
                return err;
            }
            AmVal acc = AM_NIL;
            for (uint32_t i = cn; i > 0; --i) {
                acc = am_rt_mk_pair(m->ctx, tmp[i - 1U], acc, &err);
                if (err != 0) return err;
            }
            *out = acc;
            return AM_OK;
        }
        case AMR_SD_REF: {
            if (m->d_len - tpos < 3U) return AM_ERR_INVALID;
            uint16_t idx = am_rd_u16(m->d + tpos + 1U);
            if (idx >= m->type_count) return AM_ERR_INVALID;
            uint32_t toff = m->types[idx];
            if (toff >= m->d_len) return AM_ERR_INVALID;
            uint8_t k = m->d[toff];
            if (k == AMR_SD_STRUCT) {
                f = mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_STRUCT, &fc);
                const uint8_t *nm; uint32_t nml;
                if (f == NULL || fc < 2U || !am_val_get_str(m->ctx, f[0], &nm, &nml) ||
                    !mig_name_eq(m, toff + 1U, nm, nml)) {
                    m->defaulted++;
                    *out = def_val;
                    return AM_OK;
                }
                uint32_t pos = 0;
                if (!mig_skip_name(m, toff + 1U, &pos)) return AM_ERR_INVALID;
                if (m->d_len - pos < 2U) return AM_ERR_INVALID;
                uint16_t new_fc = am_rd_u16(m->d + pos);
                pos += 2U;
                uint32_t want_tag = am_struct_tag((uint16_t)(idx + 1U), 0U);
                AmStructObj *dso = (AmStructObj *)am_val_obj(m->ctx, def_val, AM_TAG_STRUCT);
                AmVal *def_f = (dso != NULL && dso->type_tag == want_tag && dso->field_count == new_fc)
                                   ? am_struct_fields(dso) : NULL;
                AmVal *flds = NULL;
                if (new_fc != 0U) {
                    flds = (AmVal *)am_arena_alloc_raw(m->ctx->arena, 8U * (size_t)new_fc);
                    if (flds == NULL) return AM_ERR_OOM;
                }
                for (uint32_t i = 0; i < new_fc; ++i) {
                    if (m->d_len - pos < 2U) return AM_ERR_INVALID;
                    uint16_t fnl = am_rd_u16(m->d + pos);
                    const uint8_t *fnb = m->d + pos + 2U;
                    if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
                    uint32_t ftpos = pos;
                    AmVal def_fv = AM_NIL;
                    if (def_f != NULL) {
                        def_fv = def_f[i];
                    } else {
                        int drc = mig_synth_default(m, ftpos, depth + 1U, &def_fv);
                        if (drc != AM_OK) return drc;
                    }
                    AmVal old_fv;
                    if (mig_struct_find(m->ctx, old_amst, fnb, fnl, &old_fv)) {
                        int rc = mig_val(m, ftpos, old_fv, def_fv, depth + 1U, &flds[i]);
                        if (rc != AM_OK) return rc;
                    } else {
                        m->defaulted++;
                        flds[i] = def_fv;
                    }
                    if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
                }
                *out = am_rt_mk_struct(m->ctx, want_tag, flds, new_fc, &err);
                return err;
            }
            f = mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_ADT, &fc);
            const uint8_t *nm; uint32_t nml;
            const uint8_t *cnm; uint32_t cnml;
            AmVal *vals_elems; uint32_t vals_cn;
            if (f == NULL || fc < 3U ||
                !am_val_get_str(m->ctx, f[0], &nm, &nml) ||
                !mig_name_eq(m, toff + 1U, nm, nml) ||
                !am_val_get_str(m->ctx, f[1], &cnm, &cnml) ||
                !am_val_get_vec(m->ctx, f[2], &vals_elems, &vals_cn)) {
                m->defaulted++;
                *out = def_val;
                return AM_OK;
            }
            uint32_t pos = 0;
            if (!mig_skip_name(m, toff + 1U, &pos)) return AM_ERR_INVALID;
            if (m->d_len - pos < 2U) return AM_ERR_INVALID;
            uint16_t cc = am_rd_u16(m->d + pos);
            uint32_t found = 0xFFFFFFFFU, name_off = 0, new_fc = 0, foff = 0;
            for (uint32_t c = 0; c < cc; ++c) {
                if (!mig_adt_ctor(m, toff, c, &name_off, &new_fc, &foff)) return AM_ERR_INVALID;
                if (mig_name_eq(m, name_off, cnm, cnml)) { found = c; break; }
            }
            if (found == 0xFFFFFFFFU || new_fc != vals_cn) {
                m->defaulted++;
                *out = def_val;
                return AM_OK;
            }
            uint32_t want_tag = am_struct_tag((uint16_t)(idx + 1U), (uint16_t)found);
            AmVal *def_f = NULL;
            AmStructObj *dso = (AmStructObj *)am_val_obj(m->ctx, def_val, AM_TAG_STRUCT);
            if (dso != NULL && dso->type_tag == want_tag && dso->field_count == new_fc) {
                def_f = am_struct_fields(dso);
            }
            AmVal *flds = NULL;
            if (new_fc != 0U) {
                flds = (AmVal *)am_arena_alloc_raw(m->ctx->arena, 8U * (size_t)new_fc);
                if (flds == NULL) return AM_ERR_OOM;
            }
            uint32_t fpos = foff;
            for (uint32_t i = 0; i < new_fc; ++i) {
                AmVal sub_def;
                if (def_f != NULL) {
                    sub_def = def_f[i];
                } else {
                    int rc = mig_synth_default(m, fpos, depth + 1U, &sub_def);
                    if (rc != AM_OK) return rc;
                }
                int rc = mig_val(m, fpos, vals_elems[i], sub_def, depth + 1U, &flds[i]);
                if (rc != AM_OK) return rc;
                if (!mig_skip_texpr(m, fpos, &fpos)) return AM_ERR_INVALID;
            }
            *out = am_rt_mk_struct(m->ctx, want_tag, flds, new_fc, &err);
            return err;
        }
        default: return AM_ERR_INVALID;
    }
}

static int structural_migrate(AmApp *app, AmCodeSlot *ns, AmVal old_amst, AmVal def_val,
                              uint32_t *out_preserved, uint32_t *out_defaulted, AmVal *out_state) {
    Mig m;
    am_memset(&m, 0, sizeof(m));
    m.ctx = &app->ctx;
    m.d = ns->desc;
    m.d_len = ns->desc_len;
    int root = mig_index(&m);
    if (root < 0) return root;
    int hrc = mig_compute_min_heights(&m);
    if (hrc != AM_OK) return hrc;
    int rc = mig_val(&m, (uint32_t)root, old_amst, def_val, 1U, out_state);
    if (rc != AM_OK) return rc;
    if (out_preserved != NULL) *out_preserved = m.preserved;
    if (out_defaulted != NULL) *out_defaulted = m.defaulted;
    return AM_OK;
}

/* ========================================================================= */
/* am_app_hot_reload_live: flagged reload + structural auto-migration        */
/* ========================================================================= */

static int reload_live_inner(AmApp *app, const uint8_t *ambc, size_t len,
                             const uint8_t *opt_vp, size_t opt_vp_len,
                             uint32_t flags,
                             AmPatchEnvelope *out_patch,
                             AmMeasureEnvelope *out_measure,
                             AmLiveReloadReport *out_report) {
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
    bool reload_insets_pair = false;
    rc = reload_parse_opt_vp(app, opt_vp, opt_vp_len, true, &vh, &reload_insets_pair);
    if (rc != AM_OK) return rc;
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
    t->is_reload = true;
    t->pending_async_count = 0;
    t->staged_next_effect_id = 1;
    if (reload_insets_pair) {
        rc = am_insets_admit(app, &app->ev_recs[0], &app->ev_recs[1]);
    } else {
        for (uint32_t i = 0; i < vh.event_count && rc == AM_OK; ++i) {
            rc = am_viewport_admit(app, &app->ev_recs[i]);
        }
    }

    bool same_schema = (old->schema_hash == ns->schema_hash && old->desc_len == ns->desc_len &&
                        am_memcmp(old->desc, ns->desc, old->desc_len) == 0);
    bool has_migrate = (ns->is_aot && ns->aot->fn_migrate != NULL) ||
                       (!ns->is_aot && ns->hdr.entry_migrate != AM_BC_ENTRY_ABSENT);
    bool force_reset = (flags & AM_RELOAD_FLAG_FORCE_RESET) != 0U;
    bool auto_mig = (flags & AM_RELOAD_FLAG_AUTO_MIGRATE) != 0U;
    bool allow_diff = (flags & AM_RELOAD_FLAG_DIFF) != 0U;

    uint32_t mode = AM_RELOAD_MODE_RESET;
    uint32_t preserved = 0, defaulted = 0;

    uint32_t amst_len = 0;
    if (rc == AM_OK && !force_reset) {
        am_ctx_setup(app, &app->ctx, old);
        rc = am_amst_encode(&app->ctx, app->committed_state, old->desc, old->desc_len,
                            app->reload_buf, app->cfg.reload_amst_bytes, &amst_len);
    }

    AmVal st = AM_NIL;
    if (rc == AM_OK) {
        am_ctx_setup(app, &app->ctx, ns);
        if (force_reset) {
            rc = am_engine_init(app, ns, &st);
            mode = AM_RELOAD_MODE_RESET;
        } else if (same_schema) {
            rc = am_amst_decode_direct(&app->ctx, app->reload_buf, amst_len,
                                       ns->desc, ns->desc_len, &st);
            mode = AM_RELOAD_MODE_SAME_SCHEMA;
        } else if (has_migrate) {
            AmVal amst = AM_NIL, hex = AM_NIL;
            int err = 0;
            rc = am_amst_decode_amstval(&app->ctx, app->reload_buf, amst_len, &amst);
            if (rc == AM_OK) {
                hex = schema_hex(&app->ctx, old->schema_hash, &err);
                rc = err;
            }
            if (rc == AM_OK) rc = am_engine_migrate(app, ns, amst, hex, &st);
            mode = AM_RELOAD_MODE_EXPLICIT_MIGRATE;
        } else if (auto_mig) {
            AmVal amst = AM_NIL, def_st = AM_NIL;
            rc = am_amst_decode_amstval(&app->ctx, app->reload_buf, amst_len, &amst);
            if (rc == AM_OK) rc = am_engine_init(app, ns, &def_st);
            if (rc == AM_OK) {
                rc = structural_migrate(app, ns, amst, def_st, &preserved, &defaulted, &st);
            }
            mode = AM_RELOAD_MODE_AUTO_MIGRATED;
        } else {
            rc = AM_ERR_SCHEMA_MISMATCH;
        }
    }
    if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, ns->desc, ns->desc_len);

    if (rc != AM_OK && mode == AM_RELOAD_MODE_AUTO_MIGRATED) {
        /* Structural migration failed (incompatible value, depth, OOM, or budget):
         * reclaim transient migration allocations/budgets and fall back to a
         * clean init() reset + FULL_RESET patch. */
        am_arena_reset(&app->frame);
        app->ctx.fuel = AM_MAX_FUEL_INSTR;
        app->ctx.work = AM_MAX_WORK_UNITS;
        app->ctx.depth = 0;
        app->ctx.trap = 0;
        rc = am_engine_init(app, ns, &st);
        if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, ns->desc, ns->desc_len);
        mode = AM_RELOAD_MODE_RESET;
        preserved = 0;
        defaulted = 0;
    }

    if (rc != AM_OK) {
        am_turn_rollback(app);
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, old);
        return rc;
    }

    bool can_diff = allow_diff && app->has_tree && !app->force_full_reset && opt_vp_len == 0U &&
                    (mode == AM_RELOAD_MODE_SAME_SCHEMA || mode == AM_RELOAD_MODE_AUTO_MIGRATED);
    t->want_full_reset = !can_diff;

    if (out_report != NULL) {
        out_report->mode = mode;
        out_report->fields_preserved = preserved;
        out_report->fields_defaulted = defaulted;
        out_report->was_full_reset = t->want_full_reset ? 1U : 0U;
    }

    rc = am_turn_view_and_pipeline(app, st, true, out_patch, out_measure);
    if (rc < 0) {
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    }
    return rc;
}

int am_app_hot_reload_live(AmApp *app, const uint8_t *ambc, size_t len,
                           const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                           uint32_t flags,
                           AmPatchEnvelope *out_patch,
                           AmMeasureEnvelope *out_measure,
                           AmLiveReloadReport *out_report) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_patch != NULL) am_memset(out_patch, 0, sizeof(*out_patch));
    if (out_measure != NULL) am_memset(out_measure, 0, sizeof(*out_measure));
    if (out_report != NULL) am_memset(out_report, 0, sizeof(*out_report));
    rc = reload_live_inner(app, ambc, len, opt_viewport_amev, opt_vp_len, flags,
                           out_patch, out_measure, out_report);
    am_app_leave(app);
    return rc;
}

/* ========================================================================= */
/* AmDevTape: deterministic AMEV gesture-tape replay                         */
/* ========================================================================= */

void am_dev_tape_init(AmDevTape *tape) {
    if (tape == NULL) return;
    am_memset(tape, 0, sizeof(*tape));
}

int am_dev_tape_checkpoint(AmDevTape *tape, AmApp *app) {
    if (tape == NULL || app == NULL) return AM_ERR_INVALID;
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    AmCodeSlot *slot = NULL;
    if (rc == AM_OK) {
        slot = &app->code[app->code_active];
        if (!slot->loaded) rc = AM_ERR_INVALID;
    }
    if (rc == AM_OK && slot->desc_len > sizeof(tape->ckpt_desc)) rc = AM_ERR_STATE_TOO_LARGE;
    if (rc == AM_OK) {
        am_ctx_setup(app, &app->ctx, slot);
        uint32_t alen = 0;
        rc = am_amst_encode(&app->ctx, app->committed_state, slot->desc, slot->desc_len,
                            tape->ckpt_amst, (uint32_t)sizeof(tape->ckpt_amst), &alen);
        am_arena_reset(&app->frame);
        app->ctx.trap = 0;
        if (rc == AM_OK) {
            tape->ckpt_len = alen;
            tape->ckpt_schema_hash = slot->schema_hash;
            tape->ckpt_desc_len = slot->desc_len;
            if (slot->desc_len != 0U) am_memcpy(tape->ckpt_desc, slot->desc, slot->desc_len);
            tape->has_ckpt = true;
        }
    }
    am_app_leave(app);
    return rc;
}

int am_dev_tape_record(AmDevTape *tape, const uint8_t *amev, size_t len) {
    if (tape == NULL || amev == NULL) return AM_ERR_INVALID;
    if (len == 0U || len > sizeof(tape->ev_buf)) return AM_ERR_INVALID;
    if (tape->turn_count >= AM_DEV_TAPE_MAX_TURNS) return AM_ERR_STATE_TOO_LARGE;
    if ((uint64_t)tape->ev_used + len > sizeof(tape->ev_buf)) return AM_ERR_STATE_TOO_LARGE;
    am_memcpy(tape->ev_buf + tape->ev_used, amev, len);
    tape->ev_off[tape->turn_count] = tape->ev_used;
    tape->ev_len[tape->turn_count] = (uint32_t)len;
    tape->ev_used += (uint32_t)len;
    tape->turn_count += 1U;
    return AM_OK;
}

static int tape_run_one(AmApp *app, AmCodeSlot *slot, const AmEvRec *r, AmVal *state) {
    AmExecCtx *ctx = &app->ctx;
    if (!am_profile_event_admitted((uint32_t)app->profile, (uint32_t)r->kind)) return AM_ERR_INVALID;
    int err = 0;
    AmVal f[AM_EVENT_FIELD_COUNT];
    f[0] = am_val_from_i59((int64_t)r->target_node_id);
    f[1] = am_val_from_i59((int64_t)r->handler_id);
    f[2] = am_val_from_i59(r->arg0);
    f[3] = am_val_from_i59((int64_t)r->arg1_u);
    f[4] = am_val_from_i59((int64_t)r->arg2);
    f[5] = am_val_from_i59((int64_t)r->arg3_u);
    f[6] = am_val_from_i59((int64_t)r->arg4_u);
    f[7] = AM_NIL;
    if (r->kind == AM_EV_TEXT_CHANGE || r->kind == AM_EV_EFFECT_RESULT ||
        r->kind == AM_EV_DEEP_LINK || r->kind == AM_EV_NATIVE_EVENT) {
        f[7] = am_rt_mk_str(ctx, r->str, r->str_len, &err);
        if (err != 0) return err;
    }
    AmVal ev = am_rt_mk_struct(ctx, am_struct_tag(AM_EVENT_TYPE_ID, r->kind), f, AM_EVENT_FIELD_COUNT, &err);
    if (err != 0) return err;
    AmVal res;
    int rc = am_engine_update(app, slot, *state, ev, &res);
    if (rc != AM_OK) return rc;
    AmPairObj *pr = (AmPairObj *)am_val_obj(ctx, res, AM_TAG_PAIR);
    if (pr == NULL) return AM_ERR_INVALID;
    AmVal ns = pr->car;
    /* Effects are intentionally dropped during replay. */
    rc = am_state_conforms(ctx, ns, slot->desc, slot->desc_len);
    if (rc != AM_OK) return rc;
    *state = ns;
    return AM_OK;
}

static int tape_replay_inner(AmApp *app, const AmDevTape *tape,
                             const uint8_t *ambc, size_t len, uint32_t flags,
                             AmPatchEnvelope *out_patch,
                             AmMeasureEnvelope *out_measure,
                             AmTapeReplayReport *out_report) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    AmCodeSlot *old = &app->code[app->code_active];
    uint32_t ns_idx = 1U - app->code_active;
    AmCodeSlot *ns = &app->code[ns_idx];
    if (!old->loaded || ambc == NULL || out_patch == NULL || out_measure == NULL) {
        return AM_ERR_INVALID;
    }
    if (tape->ckpt_len == 0U || tape->ckpt_len > sizeof(tape->ckpt_amst) ||
        tape->ckpt_desc_len == 0U || tape->ckpt_desc_len > sizeof(tape->ckpt_desc) ||
        tape->turn_count > AM_DEV_TAPE_MAX_TURNS ||
        tape->ev_used > sizeof(tape->ev_buf)) {
        return AM_ERR_INVALID;
    }
    for (uint32_t i = 0; i < tape->turn_count; ++i) {
        if (tape->ev_off[i] > sizeof(tape->ev_buf) ||
            tape->ev_len[i] > sizeof(tape->ev_buf) - tape->ev_off[i]) {
            return AM_ERR_INVALID;
        }
    }
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    if (app->committed_code_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;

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
    t->is_reload = true;
    t->pending_async_count = 0;
    t->staged_next_effect_id = 1;

    bool same_schema = (tape->ckpt_schema_hash == ns->schema_hash &&
                        tape->ckpt_desc_len == ns->desc_len &&
                        am_memcmp(tape->ckpt_desc, ns->desc, tape->ckpt_desc_len) == 0);
    bool has_migrate = (ns->is_aot && ns->aot->fn_migrate != NULL) ||
                       (!ns->is_aot && ns->hdr.entry_migrate != AM_BC_ENTRY_ABSENT);
    bool force_reset = (flags & AM_RELOAD_FLAG_FORCE_RESET) != 0U;
    bool auto_mig = (flags & AM_RELOAD_FLAG_AUTO_MIGRATE) != 0U;
    bool allow_diff = (flags & AM_RELOAD_FLAG_DIFF) != 0U;

    uint32_t mode = AM_RELOAD_MODE_RESET;
    uint32_t preserved = 0, defaulted = 0;
    AmVal st = AM_NIL;

    am_ctx_setup(app, &app->ctx, ns);
    if (force_reset) {
        rc = am_engine_init(app, ns, &st);
        mode = AM_RELOAD_MODE_RESET;
    } else if (same_schema) {
        rc = am_amst_decode_direct(&app->ctx, tape->ckpt_amst, tape->ckpt_len,
                                   ns->desc, ns->desc_len, &st);
        mode = AM_RELOAD_MODE_SAME_SCHEMA;
    } else if (has_migrate) {
        AmVal amst = AM_NIL, hex = AM_NIL;
        int err = 0;
        rc = am_amst_decode_amstval(&app->ctx, tape->ckpt_amst, tape->ckpt_len, &amst);
        if (rc == AM_OK) {
            hex = schema_hex(&app->ctx, tape->ckpt_schema_hash, &err);
            rc = err;
        }
        if (rc == AM_OK) rc = am_engine_migrate(app, ns, amst, hex, &st);
        mode = AM_RELOAD_MODE_EXPLICIT_MIGRATE;
    } else if (auto_mig) {
        AmVal amst = AM_NIL, def_st = AM_NIL;
        rc = am_amst_decode_amstval(&app->ctx, tape->ckpt_amst, tape->ckpt_len, &amst);
        if (rc == AM_OK) {
            mode = AM_RELOAD_MODE_AUTO_MIGRATED;
            rc = am_engine_init(app, ns, &def_st);
            if (rc == AM_OK) rc = structural_migrate(app, ns, amst, def_st, &preserved, &defaulted, &st);
        }
    } else {
        rc = AM_ERR_SCHEMA_MISMATCH;
    }
    if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, ns->desc, ns->desc_len);
    if (rc != AM_OK && mode == AM_RELOAD_MODE_AUTO_MIGRATED) {
        am_arena_reset(&app->frame);
        app->ctx.fuel = AM_MAX_FUEL_INSTR;
        app->ctx.work = AM_MAX_WORK_UNITS;
        app->ctx.depth = 0;
        app->ctx.trap = 0;
        rc = am_engine_init(app, ns, &st);
        if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, ns->desc, ns->desc_len);
        mode = AM_RELOAD_MODE_RESET;
        preserved = 0;
        defaulted = 0;
    }
    if (rc != AM_OK) {
        am_turn_rollback(app);
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, old);
        if (out_report != NULL) {
            out_report->turns_replayed = 0;
            out_report->failed_turn_idx = -1;
            out_report->reload.mode = mode;
            out_report->reload.fields_preserved = preserved;
            out_report->reload.fields_defaulted = defaulted;
            out_report->reload.was_full_reset = 1U;
        }
        return rc;
    }

    int32_t failed = -1;
    uint32_t replayed = 0;
    for (uint32_t i = 0; i < tape->turn_count; ++i) {
        const uint8_t *buf = tape->ev_buf + tape->ev_off[i];
        uint32_t blen = tape->ev_len[i];
        AmEvHdr h;
        /* Each recorded turn ran live under its own am_turn_begin budget, so replay
         * grants every turn a fresh one: many cheap turns must not exhaust a single
         * turn's fuel and blame a turn whose update is fine. */
        app->ctx.fuel = AM_MAX_FUEL_INSTR;
        app->ctx.work = AM_MAX_WORK_UNITS;
        rc = am_amev_decode_profile((uint32_t)app->profile, buf, blen, &h,
                                    app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
        if (rc != AM_OK) { failed = (int32_t)i; break; }
        for (uint32_t j = 0; j < h.event_count; ++j) {
            const AmEvRec *r = &app->ev_recs[j];
            if (r->kind == AM_EV_VIEWPORT || r->kind == AM_EV_INSETS) continue;
            rc = tape_run_one(app, ns, r, &st);
            if (rc != AM_OK) { failed = (int32_t)i; break; }
        }
        if (rc != AM_OK) break;
        replayed += 1U;
    }
    if (rc != AM_OK) {
        am_turn_rollback(app);
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, old);
        if (out_report != NULL) {
            out_report->turns_replayed = replayed;
            out_report->failed_turn_idx = failed;
            out_report->reload.mode = mode;
            out_report->reload.fields_preserved = preserved;
            out_report->reload.fields_defaulted = defaulted;
            out_report->reload.was_full_reset = 1U;
        }
        return rc;
    }

    bool can_diff = allow_diff && app->has_tree && !app->force_full_reset &&
                    (mode == AM_RELOAD_MODE_SAME_SCHEMA || mode == AM_RELOAD_MODE_AUTO_MIGRATED);
    t->want_full_reset = !can_diff;

    if (out_report != NULL) {
        out_report->turns_replayed = replayed;
        out_report->failed_turn_idx = -1;
        out_report->reload.mode = mode;
        out_report->reload.fields_preserved = preserved;
        out_report->reload.fields_defaulted = defaulted;
        out_report->reload.was_full_reset = t->want_full_reset ? 1U : 0U;
    }

    rc = am_turn_view_and_pipeline(app, st, true, out_patch, out_measure);
    if (rc < 0) {
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    }
    return rc;
}

int am_dev_tape_replay_reload(AmApp *app, const AmDevTape *tape,
                              const uint8_t *ambc, size_t len,
                              uint32_t flags,
                              AmPatchEnvelope *out_patch,
                              AmMeasureEnvelope *out_measure,
                              AmTapeReplayReport *out_report) {
    if (app == NULL || tape == NULL || !tape->has_ckpt) return AM_ERR_INVALID;
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_patch != NULL) am_memset(out_patch, 0, sizeof(*out_patch));
    if (out_measure != NULL) am_memset(out_measure, 0, sizeof(*out_measure));
    if (out_report != NULL) {
        am_memset(out_report, 0, sizeof(*out_report));
        out_report->failed_turn_idx = -1;
    }
    rc = tape_replay_inner(app, tape, ambc, len, flags, out_patch, out_measure, out_report);
    am_app_leave(app);
    return rc;
}
#else  /* ALIEN_TOUCH_RELEASE */

/* Release builds carry zero reload symbols; keep the translation unit non-empty. */
typedef int am_reload_release_excluded_t;

#endif /* ALIEN_TOUCH_RELEASE */
