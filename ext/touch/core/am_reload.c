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

static void reload_mac_prefix(uint8_t *msg, const uint8_t label[16],
                              const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                              uint64_t reload_seq) {
    am_memcpy(msg, label, 16);
    am_memcpy(msg + 16, nonce_h, 16);
    am_memcpy(msg + 32, nonce_c, 16);
    am_wr_u64(msg + 48, reload_seq);
}

void am_reload_client_mac(const uint8_t key[AM_RELOAD_KEY_BYTES],
                          const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                          uint64_t reload_seq, const uint8_t *ambc, uint32_t ambc_len,
                          uint8_t out_mac[32]) {
    uint8_t msg[AM_RELOAD_C2H_MSG];
    reload_mac_prefix(msg, AM_RELOAD_C2H_LABEL, nonce_h, nonce_c, reload_seq);
    am_wr_u32(msg + 56, ambc_len);
    am_sha256(ambc, ambc_len, msg + 60);
    am_hmac_sha256(key, AM_RELOAD_KEY_BYTES, msg, sizeof(msg), out_mac);
}

void am_reload_host_mac(const uint8_t key[AM_RELOAD_KEY_BYTES],
                        const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                        uint64_t reload_seq, int32_t status, uint8_t out_mac[32]) {
    uint8_t msg[AM_RELOAD_H2C_MSG];
    reload_mac_prefix(msg, AM_RELOAD_H2C_LABEL, nonce_h, nonce_c, reload_seq);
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

/* ========================================================================= */
/* Transactional reload + State migration                                    */
/* ========================================================================= */

static bool schema_desc_eq(uint64_t hash_a, const uint8_t *desc_a, uint32_t len_a,
                           const AmCodeSlot *b) {
    return hash_a == b->schema_hash && len_a == b->desc_len &&
           am_memcmp(desc_a, b->desc, len_a) == 0;
}

static bool slot_has_migrate(const AmCodeSlot *ns) {
    return (ns->is_aot && ns->aot->fn_migrate != NULL) ||
           (!ns->is_aot && ns->hdr.entry_migrate != AM_BC_ENTRY_ABSENT);
}

/* Roll back staged turn state and restore active code slot on any migration/replay/pipeline error. */
static void reload_abort_cleanup(AmApp *app, AmCodeSlot *ns, AmCodeSlot *old) {
    am_turn_rollback(app);
    am_arena_reset(&ns->str_arena);
    app->ctx.trap = 0;
    am_ctx_setup(app, &app->ctx, old);
}

static int reload_finish_pipeline(AmApp *app, AmCodeSlot *ns, AmVal st,
                                  AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    int rc = am_turn_view_and_pipeline(app, st, true, out_patch, out_measure);
    if (rc < 0) {
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, &app->code[app->code_active]);
    }
    return rc;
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
        bool need_pair = (allow_wave3_insets && app->profile == AM_PROFILE_WAVE3_V1);
        if (!need_pair) {
            for (uint32_t i = 0; i < vh->event_count; ++i) {
                if (app->ev_recs[i].kind == AM_EV_INSETS) need_pair = true;
                else if (app->ev_recs[i].kind != AM_EV_VIEWPORT) return AM_ERR_INVALID;
            }
            if (need_pair && (!allow_wave3_insets || app->profile != AM_PROFILE_UI_V1)) {
                return AM_ERR_INVALID;
            }
        }
        /* WAVE3_V1 (and UI_V1 with INSETS) requires an exact [VIEWPORT, INSETS] pair with matching seq+ts. */
        if (need_pair) {
            if (vh->event_count != 2U ||
                app->ev_recs[0].kind != AM_EV_VIEWPORT ||
                app->ev_recs[1].kind != AM_EV_INSETS ||
                app->ev_recs[0].aux_seq != app->ev_recs[1].aux_seq ||
                app->ev_recs[0].timestamp_ms != app->ev_recs[1].timestamp_ms) {
                return AM_ERR_INVALID;
            }
            *out_insets_pair = true;
        }
    } else if (allow_wave3_insets && app->profile == AM_PROFILE_WAVE3_V1 && !app->has_tree) {
        return AM_ERR_INVALID;
    }
    return AM_OK;
}

static int reload_live_dispatch(AmApp *app, const uint8_t *ambc, size_t len,
                                const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                                uint32_t flags, bool allow_wave3_insets,
                                bool reset_on_mismatch,
                                AmPatchEnvelope *out_patch,
                                AmMeasureEnvelope *out_measure,
                                AmLiveReloadReport *out_report);

int am_app_hot_reload(AmApp *app, const uint8_t *ambc, size_t len,
                      const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                      AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    return reload_live_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len, 0U,
                                true, false, out_patch, out_measure, NULL);
}

int am_app_hot_reload_diff(AmApp *app, const uint8_t *ambc, size_t len,
                           const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                           AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    return reload_live_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len, AM_RELOAD_FLAG_DIFF,
                                true, true, out_patch, out_measure, NULL);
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
    rc = reload_live_dispatch(app, ambc, n, opt_viewport_amev, opt_vp_len, 0U,
                              false, false, out_patch, out_measure, NULL);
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
    if (len < (size_t)AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES || len > AM_BC_MAX_BYTES) return AM_ERR_VERIFY;
    am_memset(b, 0, sizeof(*b));
    if (am_rd_u32(buf) != AM_MAGIC_AMBC || am_rd_u16(buf + 4) != AM_PROTO_VERSION ||
        am_rd_u16(buf + 6) != 0U || (size_t)am_rd_u32(buf + 8) != len) return AM_ERR_VERIFY;
    b->cap_mask = am_rd_u32(buf + 12); b->schema_hash = am_rd_u64(buf + 16);
    b->const_count = am_rd_u32(buf + 24); b->str_count = am_rd_u32(buf + 28);
    b->fn_count = am_rd_u16(buf + 32); b->entry_init = am_rd_u16(buf + 34);
    b->entry_update = am_rd_u16(buf + 36); b->entry_view = am_rd_u16(buf + 38);
    b->entry_migrate = am_rd_u16(buf + 40); b->entry_render_row = am_rd_u16(buf + 42);
    b->code_words = am_rd_u32(buf + 44);
    if (b->const_count > AM_BC_MAX_CONSTS || b->str_count > AM_BC_MAX_STRS ||
        b->fn_count < 1U || b->fn_count > AM_BC_MAX_FNS ||
        b->code_words < 1U || b->code_words > AM_BC_MAX_CODE_WORDS) return AM_ERR_VERIFY;
    uint64_t end = (uint64_t)len - AM_BC_SHA256_BYTES, p = AM_AMBC_HDR_SIZE;
    b->consts_off = (uint32_t)p;
    p += (uint64_t)b->const_count * AM_BC_CONST_WIRE_SIZE;
    if (p > end || end - p < 4U) return AM_ERR_VERIFY;
    b->str_pool_bytes = am_rd_u32(buf + p); p += 4U;
    if (b->str_pool_bytes > AM_BC_MAX_STR_POOL) return AM_ERR_VERIFY;
    b->str_entries_off = (uint32_t)p; p += (uint64_t)b->str_count * AM_BC_STR_ENT_WIRE_SIZE;
    if (p > end) return AM_ERR_VERIFY;
    b->str_bytes_off = (uint32_t)p; p += ((uint64_t)b->str_pool_bytes + 3U) & ~(uint64_t)3U;
    if (p > end) return AM_ERR_VERIFY;
    b->fn_table_off = (uint32_t)p; p += (uint64_t)b->fn_count * AM_BC_FN_ENT_WIRE_SIZE;
    if (p > end) return AM_ERR_VERIFY;
    b->code_off = (uint32_t)p; p += (uint64_t)b->code_words * 4U;
    if (p > end || end - p < 4U) return AM_ERR_VERIFY;
    for (uint32_t i = 0; i < b->fn_count; ++i) {
        const uint8_t *fe = buf + b->fn_table_off + (size_t)i * AM_BC_FN_ENT_WIRE_SIZE;
        uint32_t pc_s = am_rd_u32(fe), pc_e = am_rd_u32(fe + 4U);
        if (pc_s >= pc_e || pc_e > b->code_words) return AM_ERR_VERIFY;
    }
    b->desc_len = am_rd_u32(buf + p); p += 4U;
    b->desc_off = (uint32_t)p;
    return (end - p == b->desc_len) ? AM_OK : AM_ERR_VERIFY;
}

static bool amdp_u32_add_le(uint32_t a, uint32_t b, uint32_t limit) {
    return b <= limit && a <= limit - b;
}

typedef struct {
    uint32_t new_const_count, new_str_count, new_consts_off, total_new_str_bytes, out_code_words;
    size_t   new_strs_off;
    uint32_t patch_off[AM_BC_MAX_FNS];
} AmdpPlan;

static int amdp_validate_body(const uint8_t *base_ambc, const BaseBc *base,
                              const uint8_t *amdp, size_t amdp_len, AmdpPlan *pl) {
    pl->new_const_count = am_rd_u32(amdp + 72);
    pl->new_str_count = am_rd_u32(amdp + 76);
    pl->total_new_str_bytes = 0;
    pl->out_code_words = 0;
    uint16_t patched_fn_count = am_rd_u16(amdp + 80);
    if (patched_fn_count > base->fn_count ||
        !amdp_u32_add_le(base->const_count, pl->new_const_count, AM_BC_MAX_CONSTS) ||
        !amdp_u32_add_le(base->str_count, pl->new_str_count, AM_BC_MAX_STRS)) {
        return AM_ERR_INVALID;
    }
    am_memset(pl->patch_off, 0, (size_t)base->fn_count * sizeof(uint32_t));
    size_t pos = AM_AMDP_HDR_SIZE;
    if (amdp_len - pos < (uint64_t)pl->new_const_count * AM_BC_CONST_WIRE_SIZE) return AM_ERR_INVALID;
    pl->new_consts_off = (uint32_t)pos;
    pos += (size_t)pl->new_const_count * AM_BC_CONST_WIRE_SIZE;
    pl->new_strs_off = pos;
    for (uint32_t i = 0; i < pl->new_str_count; ++i) {
        if (amdp_len - pos < 4U) return AM_ERR_INVALID;
        uint32_t sl = am_rd_u32(amdp + pos);
        if (sl > AM_STR_MAX_BYTES || amdp_len - pos - 4U < sl) return AM_ERR_INVALID;
        if (!am_utf8_valid(amdp + pos + 4U, sl)) return AM_ERR_UTF8;
        if (!amdp_u32_add_le(pl->total_new_str_bytes, sl, AM_BC_MAX_STR_POOL)) return AM_ERR_INVALID;
        pl->total_new_str_bytes += sl;
        pos += 4U + (size_t)sl;
    }
    if (!amdp_u32_add_le(base->str_pool_bytes, pl->total_new_str_bytes, AM_BC_MAX_STR_POOL))
        return AM_ERR_INVALID;
    uint32_t new_words_sum = 0;
    for (uint32_t i = 0; i < patched_fn_count; ++i) {
        if (amdp_len - pos < 12U) return AM_ERR_INVALID;
        uint16_t fn_idx = am_rd_u16(amdp + pos), arity = am_rd_u16(amdp + pos + 2U);
        uint16_t locals = am_rd_u16(amdp + pos + 4U), res = am_rd_u16(amdp + pos + 6U);
        uint32_t wc = am_rd_u32(amdp + pos + 8U);
        if (res != 0U || fn_idx >= base->fn_count || arity > AM_BC_MAX_ARITY ||
            locals > AM_BC_MAX_LOCALS || arity > locals || wc < 1U || wc > AM_BC_MAX_CODE_WORDS ||
            pl->patch_off[fn_idx] != 0U || amdp_len - pos - 12U < (uint64_t)wc * 4U ||
            !amdp_u32_add_le(new_words_sum, wc, AM_BC_MAX_CODE_WORDS)) return AM_ERR_INVALID;
        pl->patch_off[fn_idx] = (uint32_t)pos;
        new_words_sum += wc;
        pos += 12U + (size_t)wc * 4U;
    }
    if (pos != amdp_len) return AM_ERR_INVALID;
    for (uint32_t i = 0; i < base->fn_count; ++i) {
        uint32_t pm = pl->patch_off[i];
        const uint8_t *fe = base_ambc + base->fn_table_off + (size_t)i * 12U;
        uint32_t wc = pm != 0U ? am_rd_u32(amdp + pm + 8U) : (am_rd_u32(fe + 4U) - am_rd_u32(fe));
        if (!amdp_u32_add_le(pl->out_code_words, wc, AM_BC_MAX_CODE_WORDS)) return AM_ERR_INVALID;
        pl->out_code_words += wc;
    }
    return pl->out_code_words >= 1U ? AM_OK : AM_ERR_INVALID;
}

static int amdp_validate_consts(const uint8_t *amdp, uint32_t off, uint32_t cnt, uint32_t out_strs) {
    for (uint32_t i = 0; i < cnt; ++i) {
        const uint8_t *c = amdp + off + 12U * i;
        if (c[1] != 0U || c[2] != 0U || c[3] != 0U) return AM_ERR_INVALID;
        int64_t v = am_rd_i64(c + 4);
        bool ok = (c[0] == AM_CONST_I59) ? am_i_mob_in_range(v) :
                  (c[0] == AM_CONST_STR) ? (v >= 0 && v < (int64_t)out_strs) :
                  (c[0] == AM_CONST_IMM) ? (v >= AM_BC_IMM_NIL && v <= AM_BC_IMM_TRUE) : false;
        if (!ok) return AM_ERR_INVALID;
    }
    return AM_OK;
}

int am_bc_apply_delta(const uint8_t *base_ambc, size_t base_len,
                      const uint8_t *amdp, size_t amdp_len,
                      uint8_t *out_ambc, size_t out_cap, size_t *out_len) {
    if (out_len != NULL) *out_len = 0U;
    if (base_ambc == NULL || amdp == NULL || out_ambc == NULL ||
        amdp_len < AM_AMDP_HDR_SIZE || amdp_len > AM_BC_MAX_BYTES ||
        am_rd_u32(amdp) != AM_AMDP_MAGIC || am_rd_u16(amdp + 4) != AM_AMDP_VERSION ||
        am_rd_u16(amdp + 6) != 0U || am_rd_u16(amdp + 82) != 0U) return AM_ERR_INVALID;

    BaseBc base;
    int rc = parse_base_ambc(base_ambc, base_len, &base);
    if (rc != AM_OK) return rc;
    uint8_t digest[AM_BC_SHA256_BYTES];
    am_sha256(base_ambc, base_len - AM_BC_SHA256_BYTES, digest);
    if (!am_ct_memeq(digest, base_ambc + base_len - AM_BC_SHA256_BYTES, AM_BC_SHA256_BYTES) ||
        !am_ct_memeq(digest, amdp + 8, AM_BC_SHA256_BYTES)) return AM_ERR_VERIFY;

    AmdpPlan pl;
    if ((rc = amdp_validate_body(base_ambc, &base, amdp, amdp_len, &pl)) != AM_OK) return rc;

    uint32_t out_consts = base.const_count + pl.new_const_count;
    uint32_t out_strs = base.str_count + pl.new_str_count;
    uint32_t out_pool = base.str_pool_bytes + pl.total_new_str_bytes;
    uint32_t out_pool_pad = (out_pool + 3U) & ~3U;
    uint64_t need = (uint64_t)AM_AMBC_HDR_SIZE + (uint64_t)out_consts * AM_BC_CONST_WIRE_SIZE + 4U +
                    (uint64_t)out_strs * AM_BC_STR_ENT_WIRE_SIZE + out_pool_pad +
                    (uint64_t)base.fn_count * AM_BC_FN_ENT_WIRE_SIZE +
                    (uint64_t)pl.out_code_words * 4U + 4U + base.desc_len + AM_BC_SHA256_BYTES;
    if (need > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
    if (need > out_cap) return AM_ERR_OOM;
    if ((rc = amdp_validate_consts(amdp, pl.new_consts_off, pl.new_const_count, out_strs)) != AM_OK)
        return rc;

    am_memset(out_ambc, 0, (size_t)need);
    am_wr_u32(out_ambc, AM_MAGIC_AMBC); am_wr_u16(out_ambc + 4, AM_PROTO_VERSION);
    am_wr_u32(out_ambc + 8, (uint32_t)need); am_wr_u32(out_ambc + 12, base.cap_mask);
    am_wr_u64(out_ambc + 16, base.schema_hash); am_wr_u32(out_ambc + 24, out_consts);
    am_wr_u32(out_ambc + 28, out_strs); am_wr_u16(out_ambc + 32, base.fn_count);
    am_wr_u16(out_ambc + 34, base.entry_init); am_wr_u16(out_ambc + 36, base.entry_update);
    am_wr_u16(out_ambc + 38, base.entry_view); am_wr_u16(out_ambc + 40, base.entry_migrate);
    am_wr_u16(out_ambc + 42, base.entry_render_row); am_wr_u32(out_ambc + 44, pl.out_code_words);

    uint32_t op = AM_AMBC_HDR_SIZE;
    if (base.const_count != 0U) am_memcpy(out_ambc + op, base_ambc + base.consts_off, (size_t)base.const_count * 12U);
    op += base.const_count * 12U;
    if (pl.new_const_count != 0U) am_memcpy(out_ambc + op, amdp + pl.new_consts_off, (size_t)pl.new_const_count * 12U);
    op += pl.new_const_count * 12U;

    am_wr_u32(out_ambc + op, out_pool);
    op += 4U;
    uint32_t pool_start = op + out_strs * 8U;
    if (base.str_count != 0U) am_memcpy(out_ambc + op, base_ambc + base.str_entries_off, (size_t)base.str_count * 8U);
    op += base.str_count * 8U;
    uint32_t cur_off = base.str_pool_bytes;
    size_t sp = pl.new_strs_off;
    for (uint32_t i = 0; i < pl.new_str_count; ++i) {
        uint32_t sl = am_rd_u32(amdp + sp);
        am_wr_u32(out_ambc + op, cur_off); am_wr_u32(out_ambc + op + 4U, sl);
        if (sl != 0U) am_memcpy(out_ambc + pool_start + cur_off, amdp + sp + 4U, sl);
        op += 8U; cur_off += sl; sp += 4U + (size_t)sl;
    }
    if (base.str_pool_bytes != 0U) am_memcpy(out_ambc + pool_start, base_ambc + base.str_bytes_off, base.str_pool_bytes);
    op = pool_start + out_pool_pad;

    uint32_t code_op = op + base.fn_count * 12U, pc = 0;
    for (uint32_t i = 0; i < base.fn_count; ++i) {
        uint32_t pm = pl.patch_off[i];
        const uint8_t *fe = base_ambc + base.fn_table_off + (size_t)i * 12U;
        uint32_t wc = pm != 0U ? am_rd_u32(amdp + pm + 8U) : (am_rd_u32(fe + 4U) - am_rd_u32(fe));
        uint16_t arity = pm != 0U ? am_rd_u16(amdp + pm + 2U) : am_rd_u16(fe + 8U);
        uint16_t locals = pm != 0U ? am_rd_u16(amdp + pm + 4U) : am_rd_u16(fe + 10U);
        const uint8_t *src = pm != 0U ? (amdp + pm + 12U) : (base_ambc + base.code_off + (size_t)am_rd_u32(fe) * 4U);
        am_wr_u32(out_ambc + op, pc); am_wr_u32(out_ambc + op + 4U, pc + wc);
        am_wr_u16(out_ambc + op + 8U, arity); am_wr_u16(out_ambc + op + 10U, locals);
        am_memcpy(out_ambc + code_op, src, (size_t)wc * 4U);
        op += 12U; code_op += wc * 4U; pc += wc;
    }
    op = code_op;
    am_wr_u32(out_ambc + op, base.desc_len);
    op += 4U;
    if (base.desc_len != 0U) am_memcpy(out_ambc + op, base_ambc + base.desc_off, base.desc_len);
    op += base.desc_len;

    am_sha256(out_ambc, (size_t)op, digest);
    am_memcpy(out_ambc + op, digest, AM_BC_SHA256_BYTES);
    op += AM_BC_SHA256_BYTES;
    if ((uint64_t)op != need) return AM_ERR_INVALID;
    if (!am_ct_memeq(digest, amdp + 40, AM_BC_SHA256_BYTES)) return AM_ERR_VERIFY;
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

typedef struct {
    const AmExecCtx *ctx;
    const AmVal     *pairs;
    uint32_t         pn;
    uint32_t        *ht;   /* 0 = empty, else pair index + 1 */
    uint32_t         mask;
} MigFieldIdx;

static uint32_t mig_hash_bytes(const uint8_t *s, uint32_t len) {
    uint32_t h = 2166136261U;
    for (uint32_t i = 0; i < len; ++i) {
        h ^= s[i];
        h *= 16777619U;
    }
    return h;
}

static bool mig_pair_kv(const AmExecCtx *ctx, AmVal pair,
                        const uint8_t **kb, uint32_t *kl, AmVal *val) {
    AmPairObj *pr = (AmPairObj *)am_val_obj(ctx, pair, AM_TAG_PAIR);
    if (pr == NULL || !am_val_get_str(ctx, pr->car, kb, kl)) return false;
    if (val != NULL) *val = pr->cdr;
    return true;
}

/* Single-pass name index over old struct fields preserving first-match semantics. */
static int mig_field_idx_init(Mig *m, const AmVal *f, uint32_t fc, uint32_t new_fc,
                              MigFieldIdx *out) {
    am_memset(out, 0, sizeof(*out));
    out->ctx = m->ctx;
    AmVal *pairs = NULL;
    uint32_t pn = 0;
    if (fc != 2U || !am_val_get_vec(m->ctx, f[1], &pairs, &pn) || pn == 0U) return AM_OK;
    out->pairs = pairs;
    out->pn = pn;
    if (pn <= 4U || new_fc <= 1U) return AM_OK;
    if (pn > (1U << 20)) return AM_ERR_STATE_TOO_LARGE;
    uint32_t cap = 8U;
    while (cap < pn * 2U) cap <<= 1U;
    uint32_t *ht = (uint32_t *)am_arena_alloc_raw(m->ctx->arena, 4U * (size_t)cap);
    if (ht == NULL) return AM_ERR_OOM;
    am_memset(ht, 0, 4U * (size_t)cap);
    uint32_t mask = cap - 1U;
    for (uint32_t i = 0; i < pn; ++i) {
        const uint8_t *nb; uint32_t nl;
        if (!mig_pair_kv(m->ctx, pairs[i], &nb, &nl, NULL)) continue;
        uint32_t slot = mig_hash_bytes(nb, nl) & mask;
        for (;;) {
            uint32_t ent = ht[slot];
            if (ent == 0U) { ht[slot] = i + 1U; break; }
            const uint8_t *eb; uint32_t el;
            if (mig_pair_kv(m->ctx, pairs[ent - 1U], &eb, &el, NULL) &&
                el == nl && am_memcmp(eb, nb, nl) == 0) break; /* keep first match */
            slot = (slot + 1U) & mask;
        }
    }
    out->ht = ht;
    out->mask = mask;
    return AM_OK;
}

static bool mig_field_idx_find(const MigFieldIdx *idx, const uint8_t *fname, uint32_t fnl,
                               AmVal *out) {
    if (idx->pn == 0U) return false;
    const uint8_t *nb; uint32_t nl;
    AmVal v;
    if (idx->ht == NULL) {
        for (uint32_t i = 0; i < idx->pn; ++i) {
            if (mig_pair_kv(idx->ctx, idx->pairs[i], &nb, &nl, &v) &&
                nl == fnl && am_memcmp(nb, fname, fnl) == 0) { *out = v; return true; }
        }
        return false;
    }
    uint32_t slot = mig_hash_bytes(fname, fnl) & idx->mask;
    while (idx->ht[slot] != 0U) {
        if (mig_pair_kv(idx->ctx, idx->pairs[idx->ht[slot] - 1U], &nb, &nl, &v) &&
            nl == fnl && am_memcmp(nb, fname, fnl) == 0) { *out = v; return true; }
        slot = (slot + 1U) & idx->mask;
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

static bool mig_fields_min_h(const Mig *m, uint32_t *io_pos, uint16_t fc,
                             bool named, uint16_t *out_h) {
    uint16_t max_f = 0U;
    bool ok = true;
    for (uint32_t j = 0; j < fc; ++j) {
        if (named && !mig_skip_name(m, *io_pos, io_pos)) return false;
        uint16_t fh = mig_texpr_min_h(m, *io_pos);
        if (fh == MIG_H_INF) ok = false;
        else if (fh > max_f) max_f = fh;
        if (!mig_skip_texpr(m, *io_pos, io_pos)) return false;
    }
    *out_h = (ok && (uint32_t)max_f < AM_AMST_MAX_DEPTH) ? (uint16_t)(max_f + 1U) : MIG_H_INF;
    return true;
}

static int mig_compute_min_heights(Mig *m) {
    if (m->type_count == 0U) return AM_OK;
    m->min_h = (uint16_t *)am_arena_alloc_raw(m->ctx->arena, 2U * (size_t)m->type_count);
    if (m->min_h == NULL) return AM_ERR_OOM;
    for (uint32_t i = 0; i < m->type_count; ++i) m->min_h[i] = MIG_H_INF;
    uint32_t max_rounds = m->type_count < AM_AMST_MAX_DEPTH ? m->type_count : AM_AMST_MAX_DEPTH;
    for (uint32_t round = 0; round < max_rounds; ++round) {
        bool changed = false;
        for (uint32_t tid = 0; tid < m->type_count; ++tid) {
            uint32_t pos = m->types[tid];
            if (pos >= m->d_len) return AM_ERR_INVALID;
            uint8_t k = m->d[pos++];
            if (!mig_skip_name(m, pos, &pos) || m->d_len - pos < 2U) return AM_ERR_INVALID;
            uint16_t cnt = am_rd_u16(m->d + pos), best = MIG_H_INF;
            pos += 2U;
            if (k == AMR_SD_STRUCT) {
                if (!mig_fields_min_h(m, &pos, cnt, true, &best)) return AM_ERR_INVALID;
            } else if (k == AMR_SD_ADT) {
                for (uint32_t c = 0; c < cnt; ++c) {
                    if (!mig_skip_name(m, pos, &pos) || m->d_len - pos < 2U) return AM_ERR_INVALID;
                    uint16_t fc = am_rd_u16(m->d + pos), ch = MIG_H_INF;
                    pos += 2U;
                    if (!mig_fields_min_h(m, &pos, fc, false, &ch)) return AM_ERR_INVALID;
                    if (ch < best) best = ch;
                }
            } else {
                return AM_ERR_INVALID;
            }
            if (best < m->min_h[tid]) { m->min_h[tid] = best; changed = true; }
        }
        if (!changed) break;
    }
    return AM_OK;
}

static bool mig_pick_adt_default_ctor(const Mig *m, uint32_t toff,
                                      uint32_t *out_ctor, uint32_t *out_fc, uint32_t *out_foff) {
    uint32_t pos = 0;
    if (!mig_skip_name(m, toff + 1U, &pos) || m->d_len - pos < 2U) return false;
    uint16_t cc = am_rd_u16(m->d + pos), best_h = MIG_H_INF;
    pos += 2U;
    if (cc == 0U) return false;
    uint32_t best_c = 0U, best_fc = 0U, best_foff = 0U, best_tie_fc = 0xFFFFFFFFU;
    for (uint32_t c = 0; c < cc; ++c) {
        if (!mig_skip_name(m, pos, &pos) || m->d_len - pos < 2U) return false;
        uint16_t fc = am_rd_u16(m->d + pos), ch = MIG_H_INF;
        pos += 2U;
        uint32_t foff = pos;
        if (!mig_fields_min_h(m, &pos, fc, false, &ch)) return false;
        if (c == 0U || (ch != MIG_H_INF && (ch < best_h || (ch == best_h && (uint32_t)fc < best_tie_fc)))) {
            best_c = c; best_fc = fc; best_foff = foff; best_h = ch;
            best_tie_fc = (ch == MIG_H_INF) ? 0xFFFFFFFFU : (uint32_t)fc;
        }
    }
    *out_ctor = best_c; *out_fc = best_fc; *out_foff = best_foff;
    return true;
}

static AmVal *mig_alloc_vals(Mig *m, uint32_t n, int *rc) {
    *rc = AM_OK;
    if (n == 0U) return NULL;
    AmVal *a = (AmVal *)am_arena_alloc_raw(m->ctx->arena, 8U * (size_t)n);
    if (a == NULL) *rc = AM_ERR_OOM;
    return a;
}

static int mig_val(Mig *m, uint32_t tpos, AmVal old_amst, AmVal def_val,
                   uint32_t depth, AmVal *out);

static int mig_synth_default(Mig *m, uint32_t tpos, uint32_t depth, AmVal *out) {
    if (depth > AM_AMST_MAX_DEPTH) return AM_ERR_STATE_TOO_LARGE;
    if (tpos >= m->d_len) return AM_ERR_INVALID;
    int err = 0;
    switch (m->d[tpos]) {
        case AMR_SD_NIL: case AMR_SD_LIST: *out = AM_NIL; return AM_OK;
        case AMR_SD_BOOL: *out = AM_FALSE; return AM_OK;
        case AMR_SD_I59:  *out = am_val_from_i59(0); return AM_OK;
        case AMR_SD_UTF8: {
            static const uint8_t empty[1] = { 0 };
            *out = am_rt_mk_str(m->ctx, empty, 0, &err);
            return err;
        }
        case AMR_SD_VEC: *out = am_rt_mk_vec(m->ctx, NULL, 0, &err); return err;
        case AMR_SD_REF: {
            if (m->d_len - tpos < 3U) return AM_ERR_INVALID;
            uint16_t idx = am_rd_u16(m->d + tpos + 1U);
            if (idx >= m->type_count || m->types[idx] >= m->d_len) return AM_ERR_INVALID;
            uint32_t toff = m->types[idx], ctor_idx = 0, fc = 0, pos = 0;
            bool is_st = (m->d[toff] == AMR_SD_STRUCT);
            if (is_st) {
                if (!mig_skip_name(m, toff + 1U, &pos) || m->d_len - pos < 2U) return AM_ERR_INVALID;
                fc = am_rd_u16(m->d + pos); pos += 2U;
            } else if (!mig_pick_adt_default_ctor(m, toff, &ctor_idx, &fc, &pos)) {
                return AM_ERR_INVALID;
            }
            AmVal *flds = mig_alloc_vals(m, fc, &err);
            if (err != AM_OK) return err;
            for (uint32_t i = 0; i < fc; ++i) {
                if (is_st && !mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
                int rc = mig_synth_default(m, pos, depth + 1U, &flds[i]);
                if (rc != AM_OK) return rc;
                if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
            }
            *out = am_rt_mk_struct(m->ctx, am_struct_tag((uint16_t)(idx + 1U), (uint16_t)ctor_idx), flds, fc, &err);
            return err;
        }
        default: return AM_ERR_INVALID;
    }
}

#if defined(__wasm__) && (defined(__clang__) || defined(__GNUC__))
#define AM_MIG_WASM_INLINE __attribute__((always_inline)) static inline
#else
#define AM_MIG_WASM_INLINE static
#endif

AM_MIG_WASM_INLINE int mig_val_struct(Mig *m, uint16_t idx, uint32_t toff, AmVal old_amst,
                          AmVal def_val, uint32_t depth, AmVal *out) {
    uint32_t fc = 0, pos = 0;
    const uint8_t *nm; uint32_t nml;
    AmVal *f = mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_STRUCT, &fc);
    if (f == NULL || fc < 2U || !am_val_get_str(m->ctx, f[0], &nm, &nml) ||
        !mig_name_eq(m, toff + 1U, nm, nml)) {
        m->defaulted++; *out = def_val; return AM_OK;
    }
    if (!mig_skip_name(m, toff + 1U, &pos) || m->d_len - pos < 2U) return AM_ERR_INVALID;
    uint16_t new_fc = am_rd_u16(m->d + pos); pos += 2U;
    uint32_t want_tag = am_struct_tag((uint16_t)(idx + 1U), 0U);
    AmStructObj *dso = (AmStructObj *)am_val_obj(m->ctx, def_val, AM_TAG_STRUCT);
    AmVal *def_f = (dso != NULL && dso->type_tag == want_tag && dso->field_count == new_fc)
                       ? am_struct_fields(dso) : NULL;
    int err = 0;
    AmVal *flds = mig_alloc_vals(m, new_fc, &err);
    if (err != AM_OK) return err;
    MigFieldIdx fidx;
    if ((err = mig_field_idx_init(m, f, fc, new_fc, &fidx)) != AM_OK) return err;
    for (uint32_t i = 0; i < new_fc; ++i) {
        if (m->d_len - pos < 2U) return AM_ERR_INVALID;
        uint16_t fnl = am_rd_u16(m->d + pos);
        const uint8_t *fnb = m->d + pos + 2U;
        if (!mig_skip_name(m, pos, &pos)) return AM_ERR_INVALID;
        AmVal def_fv = AM_NIL, old_fv;
        if (def_f != NULL) def_fv = def_f[i];
        else if ((err = mig_synth_default(m, pos, depth + 1U, &def_fv)) != AM_OK) return err;
        if (mig_field_idx_find(&fidx, fnb, fnl, &old_fv)) {
            if ((err = mig_val(m, pos, old_fv, def_fv, depth + 1U, &flds[i])) != AM_OK) return err;
        } else {
            m->defaulted++; flds[i] = def_fv;
        }
        if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
    }
    *out = am_rt_mk_struct(m->ctx, want_tag, flds, new_fc, &err);
    return err;
}

AM_MIG_WASM_INLINE int mig_val_adt(Mig *m, uint16_t idx, uint32_t toff, AmVal old_amst,
                       AmVal def_val, uint32_t depth, AmVal *out) {
    uint32_t fc = 0, pos = 0, nml, cnml, vals_cn;
    const uint8_t *nm, *cnm;
    AmVal *vals_elems, *f = mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_ADT, &fc);
    if (f == NULL || fc < 3U || !am_val_get_str(m->ctx, f[0], &nm, &nml) ||
        !mig_name_eq(m, toff + 1U, nm, nml) || !am_val_get_str(m->ctx, f[1], &cnm, &cnml) ||
        !am_val_get_vec(m->ctx, f[2], &vals_elems, &vals_cn)) {
        m->defaulted++; *out = def_val; return AM_OK;
    }
    if (!mig_skip_name(m, toff + 1U, &pos) || m->d_len - pos < 2U) return AM_ERR_INVALID;
    uint16_t cc = am_rd_u16(m->d + pos); pos += 2U;
    uint32_t found = 0xFFFFFFFFU, new_fc = 0, fpos = 0;
    for (uint32_t c = 0; c < cc; ++c) {
        uint32_t noff = pos;
        if (!mig_skip_name(m, pos, &pos) || m->d_len - pos < 2U) return AM_ERR_INVALID;
        uint16_t cfc = am_rd_u16(m->d + pos); pos += 2U;
        if (mig_name_eq(m, noff, cnm, cnml)) { found = c; new_fc = cfc; fpos = pos; break; }
        for (uint32_t x = 0; x < cfc; ++x) if (!mig_skip_texpr(m, pos, &pos)) return AM_ERR_INVALID;
    }
    if (found == 0xFFFFFFFFU || new_fc != vals_cn) { m->defaulted++; *out = def_val; return AM_OK; }
    uint32_t want_tag = am_struct_tag((uint16_t)(idx + 1U), (uint16_t)found);
    AmStructObj *dso = (AmStructObj *)am_val_obj(m->ctx, def_val, AM_TAG_STRUCT);
    AmVal *def_f = (dso != NULL && dso->type_tag == want_tag && dso->field_count == new_fc)
                       ? am_struct_fields(dso) : NULL;
    int err = 0;
    AmVal *flds = mig_alloc_vals(m, new_fc, &err);
    if (err != AM_OK) return err;
    for (uint32_t i = 0; i < new_fc; ++i) {
        AmVal sub_def;
        if (def_f != NULL) sub_def = def_f[i];
        else if ((err = mig_synth_default(m, fpos, depth + 1U, &sub_def)) != AM_OK) return err;
        if ((err = mig_val(m, fpos, vals_elems[i], sub_def, depth + 1U, &flds[i])) != AM_OK) return err;
        if (!mig_skip_texpr(m, fpos, &fpos)) return AM_ERR_INVALID;
    }
    *out = am_rt_mk_struct(m->ctx, want_tag, flds, new_fc, &err);
    return err;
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
            if (mig_amst_fields(m->ctx, old_amst, AM_AMST_CTOR_NIL, &fc) != NULL) m->preserved++;
            else m->defaulted++;
            *out = AM_NIL;
            return AM_OK;
        case AMR_SD_BOOL:
        case AMR_SD_I59:
        case AMR_SD_UTF8: {
            uint16_t ctor = (t == AMR_SD_BOOL) ? AM_AMST_CTOR_BOOL :
                            (t == AMR_SD_I59 ? AM_AMST_CTOR_I59 : AM_AMST_CTOR_UTF8);
            f = mig_amst_fields(m->ctx, old_amst, ctor, &fc);
            int64_t x; const uint8_t *sb; uint32_t sl;
            bool ok = f != NULL && fc >= 1U &&
                      ((t == AMR_SD_BOOL) ? am_val_is_bool(f[0]) :
                       (t == AMR_SD_I59) ? am_val_get_i64(f[0], &x) :
                       am_val_get_str(m->ctx, f[0], &sb, &sl));
            if (ok) { m->preserved++; *out = f[0]; }
            else { m->defaulted++; *out = def_val; }
            return AM_OK;
        }
        case AMR_SD_LIST:
        case AMR_SD_VEC: {
            f = mig_amst_fields(m->ctx, old_amst, t == AMR_SD_LIST ? AM_AMST_CTOR_LIST : AM_AMST_CTOR_VEC, &fc);
            AmVal *elems, *def_elems; uint32_t cn, def_cn;
            if (f == NULL || fc < 1U || !am_val_get_vec(m->ctx, f[0], &elems, &cn)) {
                m->defaulted++; *out = def_val; return AM_OK;
            }
            AmVal def_tmpl = AM_NIL;
            bool have_tmpl = false;
            if (t == AMR_SD_VEC && am_val_get_vec(m->ctx, def_val, &def_elems, &def_cn) && def_cn > 0U) {
                def_tmpl = def_elems[0]; have_tmpl = true;
            } else if (t == AMR_SD_LIST) {
                AmPairObj *dp = (AmPairObj *)am_val_obj(m->ctx, def_val, AM_TAG_PAIR);
                if (dp != NULL) { def_tmpl = dp->car; have_tmpl = true; }
            }
            AmVal *tmp = mig_alloc_vals(m, cn, &err);
            if (err != AM_OK) return err;
            for (uint32_t i = 0; i < cn; ++i) {
                AmVal sub_def = def_tmpl;
                if (!have_tmpl && (err = mig_synth_default(m, tpos + 1U, depth + 1U, &sub_def)) != AM_OK) return err;
                if ((err = mig_val(m, tpos + 1U, elems[i], sub_def, depth + 1U, &tmp[i])) != AM_OK) return err;
            }
            if (t == AMR_SD_VEC) { *out = am_rt_mk_vec(m->ctx, tmp, cn, &err); return err; }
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
            if (idx >= m->type_count || m->types[idx] >= m->d_len) return AM_ERR_INVALID;
            uint32_t toff = m->types[idx];
            return (m->d[toff] == AMR_SD_STRUCT)
                ? mig_val_struct(m, idx, toff, old_amst, def_val, depth, out)
                : mig_val_adt(m, idx, toff, old_amst, def_val, depth, out);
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
    int root = am_sd_index(m.ctx, m.d, m.d_len, &m.types, &m.type_count);
    if (root < 0) return root;
    int hrc = mig_compute_min_heights(&m);
    if (hrc != AM_OK) return hrc;
    int rc = mig_val(&m, (uint32_t)root, old_amst, def_val, 1U, out_state);
    if (rc != AM_OK) return rc;
    if (out_preserved != NULL) *out_preserved = m.preserved;
    if (out_defaulted != NULL) *out_defaulted = m.defaulted;
    return AM_OK;
}

/* Shared state-migration kernel used by reload_live_inner and tape_replay_inner. */
static int reload_migrate_state(AmApp *app, AmCodeSlot *ns,
                                const uint8_t *amst_buf, uint32_t amst_len,
                                uint64_t old_schema_hash,
                                bool force_reset, bool same_schema, bool has_migrate,
                                bool auto_mig, bool reset_on_decode_fail,
                                AmVal *out_st, uint32_t *out_mode,
                                uint32_t *out_preserved, uint32_t *out_defaulted) {
    uint32_t mode = AM_RELOAD_MODE_RESET, preserved = 0, defaulted = 0;
    AmVal st = AM_NIL;
    int rc;
    am_ctx_setup(app, &app->ctx, ns);
    if (force_reset) {
        rc = am_engine_init(app, ns, &st);
    } else if (same_schema) {
        rc = am_amst_decode_direct(&app->ctx, amst_buf, amst_len, ns->desc, ns->desc_len, &st);
        mode = AM_RELOAD_MODE_SAME_SCHEMA;
    } else if (has_migrate) {
        AmVal amst = AM_NIL, hex = AM_NIL;
        int err = 0;
        rc = am_amst_decode_amstval(&app->ctx, amst_buf, amst_len, &amst);
        if (rc == AM_OK) { hex = schema_hex(&app->ctx, old_schema_hash, &err); rc = err; }
        if (rc == AM_OK) rc = am_engine_migrate(app, ns, amst, hex, &st);
        mode = AM_RELOAD_MODE_EXPLICIT_MIGRATE;
    } else if (auto_mig) {
        AmVal amst = AM_NIL, def_st = AM_NIL;
        rc = am_amst_decode_amstval(&app->ctx, amst_buf, amst_len, &amst);
        if (rc == AM_OK || reset_on_decode_fail) mode = AM_RELOAD_MODE_AUTO_MIGRATED;
        if (rc == AM_OK) rc = am_engine_init(app, ns, &def_st);
        if (rc == AM_OK) rc = structural_migrate(app, ns, amst, def_st, &preserved, &defaulted, &st);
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
    *out_st = st;
    *out_mode = mode;
    *out_preserved = preserved;
    *out_defaulted = defaulted;
    return rc;
}

/* ========================================================================= */
/* Unified live/legacy/diff hot-reload entrypoint                            */
/* ========================================================================= */

static int reload_stage_slot(AmApp *app, const uint8_t *ambc, size_t len,
                             AmCodeSlot **out_old, AmCodeSlot **out_ns) {
    uint32_t ns_idx = 1U - app->code_active;
    AmCodeSlot *old = &app->code[app->code_active], *ns = &app->code[ns_idx];
    ns->loaded = false;
    int rc = am_vm_load_slot(app, ns, ambc, len);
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
    *out_old = old;
    *out_ns = ns;
    return AM_OK;
}

static int reload_live_inner(AmApp *app, const uint8_t *ambc, size_t len,
                             const uint8_t *opt_vp, size_t opt_vp_len,
                             uint32_t flags, bool allow_wave3_insets,
                             bool reset_on_mismatch,
                             AmPatchEnvelope *out_patch,
                             AmMeasureEnvelope *out_measure,
                             AmLiveReloadReport *out_report) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    if (!app->code[app->code_active].loaded || ambc == NULL || out_patch == NULL ||
        out_measure == NULL || (opt_vp == NULL && opt_vp_len != 0U)) return AM_ERR_INVALID;
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT ||
        app->committed_code_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    AmEvHdr vh;
    bool reload_insets_pair = false;
    if ((rc = reload_parse_opt_vp(app, opt_vp, opt_vp_len, allow_wave3_insets, &vh, &reload_insets_pair)) != AM_OK)
        return rc;
    AmCodeSlot *old = NULL, *ns = NULL;
    if ((rc = reload_stage_slot(app, ambc, len, &old, &ns)) != AM_OK) return rc;
    if (reload_insets_pair) {
        rc = am_insets_admit(app, &app->ev_recs[0], &app->ev_recs[1]);
    } else {
        for (uint32_t i = 0; i < vh.event_count && rc == AM_OK; ++i)
            rc = am_viewport_admit(app, &app->ev_recs[i]);
    }

    bool same_schema = schema_desc_eq(old->schema_hash, old->desc, old->desc_len, ns);
    bool has_migrate = slot_has_migrate(ns);
    bool force_reset = (flags & AM_RELOAD_FLAG_FORCE_RESET) != 0U ||
                       (reset_on_mismatch && !same_schema && !has_migrate);
    uint32_t amst_len = 0;
    if (rc == AM_OK && !force_reset) {
        am_ctx_setup(app, &app->ctx, old);
        rc = am_amst_encode(&app->ctx, app->committed_state, old->desc, old->desc_len,
                            app->reload_buf, app->cfg.reload_amst_bytes, &amst_len);
    }

    AmVal st = AM_NIL;
    uint32_t mode = AM_RELOAD_MODE_RESET, preserved = 0, defaulted = 0;
    if (rc == AM_OK) {
        rc = reload_migrate_state(app, ns, app->reload_buf, amst_len, old->schema_hash,
                                  force_reset, same_schema, has_migrate,
                                  (flags & AM_RELOAD_FLAG_AUTO_MIGRATE) != 0U, true,
                                  &st, &mode, &preserved, &defaulted);
    }
    if (rc != AM_OK) { reload_abort_cleanup(app, ns, old); return rc; }

    bool can_diff = (flags & AM_RELOAD_FLAG_DIFF) != 0U && app->has_tree &&
                    !app->force_full_reset && opt_vp_len == 0U &&
                    (mode == AM_RELOAD_MODE_SAME_SCHEMA || mode == AM_RELOAD_MODE_AUTO_MIGRATED);
    app->turn.want_full_reset = !can_diff;
    if (out_report != NULL) {
        out_report->mode = mode;
        out_report->fields_preserved = preserved;
        out_report->fields_defaulted = defaulted;
        out_report->was_full_reset = app->turn.want_full_reset ? 1U : 0U;
    }
    return reload_finish_pipeline(app, ns, st, out_patch, out_measure);
}

static int reload_live_dispatch(AmApp *app, const uint8_t *ambc, size_t len,
                                const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                                uint32_t flags, bool allow_wave3_insets,
                                bool reset_on_mismatch,
                                AmPatchEnvelope *out_patch,
                                AmMeasureEnvelope *out_measure,
                                AmLiveReloadReport *out_report) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    if (out_patch != NULL) am_memset(out_patch, 0, sizeof(*out_patch));
    if (out_measure != NULL) am_memset(out_measure, 0, sizeof(*out_measure));
    if (out_report != NULL) am_memset(out_report, 0, sizeof(*out_report));
    rc = reload_live_inner(app, ambc, len, opt_viewport_amev, opt_vp_len, flags,
                           allow_wave3_insets, reset_on_mismatch,
                           out_patch, out_measure, out_report);
    am_app_leave(app);
    return rc;
}

int am_app_hot_reload_live(AmApp *app, const uint8_t *ambc, size_t len,
                           const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                           uint32_t flags,
                           AmPatchEnvelope *out_patch,
                           AmMeasureEnvelope *out_measure,
                           AmLiveReloadReport *out_report) {
    return reload_live_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len, flags,
                                true, false, out_patch, out_measure, out_report);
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
    AmVal ev = AM_NIL, res = AM_NIL;
    int rc = am_ev_to_val(ctx, r, &ev);
    if (rc != AM_OK) return rc;
    rc = am_engine_update(app, slot, *state, ev, &res);
    if (rc != AM_OK) return rc;
    AmPairObj *pr = (AmPairObj *)am_val_obj(ctx, res, AM_TAG_PAIR);
    if (pr == NULL) return AM_ERR_INVALID;
    /* Effects are intentionally dropped during replay. */
    rc = am_state_conforms(ctx, pr->car, slot->desc, slot->desc_len);
    if (rc == AM_OK) *state = pr->car;
    return rc;
}

static void tape_fill_report(AmTapeReplayReport *out, uint32_t replayed, int32_t failed,
                             uint32_t mode, uint32_t preserved, uint32_t defaulted, uint32_t full) {
    if (out == NULL) return;
    out->turns_replayed = replayed;
    out->failed_turn_idx = failed;
    out->reload.mode = mode;
    out->reload.fields_preserved = preserved;
    out->reload.fields_defaulted = defaulted;
    out->reload.was_full_reset = full;
}

static int tape_replay_inner(AmApp *app, const AmDevTape *tape,
                             const uint8_t *ambc, size_t len, uint32_t flags,
                             AmPatchEnvelope *out_patch,
                             AmMeasureEnvelope *out_measure,
                             AmTapeReplayReport *out_report) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    if (!app->code[app->code_active].loaded || ambc == NULL || out_patch == NULL || out_measure == NULL ||
        tape->ckpt_len == 0U || tape->ckpt_len > sizeof(tape->ckpt_amst) ||
        tape->ckpt_desc_len == 0U || tape->ckpt_desc_len > sizeof(tape->ckpt_desc) ||
        tape->turn_count > AM_DEV_TAPE_MAX_TURNS || tape->ev_used > sizeof(tape->ev_buf)) {
        return AM_ERR_INVALID;
    }
    for (uint32_t i = 0; i < tape->turn_count; ++i) {
        if (tape->ev_off[i] > sizeof(tape->ev_buf) ||
            tape->ev_len[i] > sizeof(tape->ev_buf) - tape->ev_off[i]) return AM_ERR_INVALID;
    }
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT ||
        app->committed_code_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;

    AmCodeSlot *old = NULL, *ns = NULL;
    if ((rc = reload_stage_slot(app, ambc, len, &old, &ns)) != AM_OK) return rc;

    AmVal st = AM_NIL;
    uint32_t mode = AM_RELOAD_MODE_RESET, preserved = 0, defaulted = 0;
    rc = reload_migrate_state(app, ns, tape->ckpt_amst, tape->ckpt_len, tape->ckpt_schema_hash,
                              (flags & AM_RELOAD_FLAG_FORCE_RESET) != 0U,
                              schema_desc_eq(tape->ckpt_schema_hash, tape->ckpt_desc, tape->ckpt_desc_len, ns),
                              slot_has_migrate(ns), (flags & AM_RELOAD_FLAG_AUTO_MIGRATE) != 0U, false,
                              &st, &mode, &preserved, &defaulted);
    if (rc != AM_OK) {
        reload_abort_cleanup(app, ns, old);
        tape_fill_report(out_report, 0, -1, mode, preserved, defaulted, 1U);
        return rc;
    }

    int32_t failed = -1;
    uint32_t replayed = 0;
    for (uint32_t i = 0; i < tape->turn_count; ++i) {
        AmEvHdr h;
        app->ctx.fuel = AM_MAX_FUEL_INSTR;
        app->ctx.work = AM_MAX_WORK_UNITS;
        rc = am_amev_decode_profile((uint32_t)app->profile, tape->ev_buf + tape->ev_off[i],
                                    tape->ev_len[i], &h, app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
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
        reload_abort_cleanup(app, ns, old);
        tape_fill_report(out_report, replayed, failed, mode, preserved, defaulted, 1U);
        return rc;
    }

    bool can_diff = (flags & AM_RELOAD_FLAG_DIFF) != 0U && app->has_tree && !app->force_full_reset &&
                    (mode == AM_RELOAD_MODE_SAME_SCHEMA || mode == AM_RELOAD_MODE_AUTO_MIGRATED);
    app->turn.want_full_reset = !can_diff;
    tape_fill_report(out_report, replayed, -1, mode, preserved, defaulted, app->turn.want_full_reset ? 1U : 0U);
    return reload_finish_pipeline(app, ns, st, out_patch, out_measure);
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
