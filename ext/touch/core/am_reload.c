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

#ifndef __wasm__
_Static_assert(sizeof(AmReloadAuth) == 64U && sizeof(bool) == 1U &&
               offsetof(AmReloadAuth, key) == 0U && offsetof(AmReloadAuth, nonce_h) == 32U &&
               offsetof(AmReloadAuth, last_reload_seq) == 48U &&
               offsetof(AmReloadAuth, challenge_open) == 56U &&
               _Generic(((AmReloadAuth *)0)->last_reload_seq, uint64_t: 1, default: 0) &&
               _Generic(((AmReloadAuth *)0)->challenge_open, bool: 1, default: 0) &&
               AM_RELOAD_KEY_BYTES == 32U && AM_RELOAD_NONCE_BYTES == 16U &&
               AM_RELOAD_REQ_HDR == 60U && AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES == 80U &&
               AM_BC_MAX_BYTES == 4194304U && AM_ERR_INVALID == -1 &&
               AM_ERR_AUTH == -28 && AM_ERR_RELOAD_SEQ == -29, "AmReloadAuth ABI drift");
#define AM_RELOAD_C2H_MSG (16U + 16U + 16U + 8U + 4U + 32U)
#define AM_RELOAD_H2C_MSG (16U + 16U + 16U + 8U + 4U)

void am_reload_auth_init(AmReloadAuth *auth, const uint8_t key[AM_RELOAD_KEY_BYTES]) {
    (void)am_core_s_reload_auth_op((uint8_t *)(void *)auth, NULL, 0, key, NULL, 0);
}
void am_reload_challenge(AmReloadAuth *auth, const uint8_t nonce_h[AM_RELOAD_NONCE_BYTES]) {
    (void)am_core_s_reload_auth_op((uint8_t *)(void *)auth, NULL, 0, nonce_h, NULL, 1);
}
void am_reload_client_mac(const uint8_t key[AM_RELOAD_KEY_BYTES], const uint8_t nonce_h[16],
                          const uint8_t nonce_c[16], uint64_t reload_seq,
                          const uint8_t *ambc, uint32_t ambc_len, uint8_t out_mac[32]) {
    uint8_t msg[AM_RELOAD_C2H_MSG];
    int64_t m[2] = {(int64_t)reload_seq, (int64_t)ambc_len};
    (void)am_core_s_reload_auth_op((uint8_t *)(uintptr_t)nonce_h, msg, 0, nonce_c, m, 3);
    am_sha256(ambc, ambc_len, msg + 60);
    am_hmac_sha256(key, AM_RELOAD_KEY_BYTES, msg, sizeof(msg), out_mac);
}
void am_reload_host_mac(const uint8_t key[AM_RELOAD_KEY_BYTES], const uint8_t nonce_h[16],
                        const uint8_t nonce_c[16], uint64_t reload_seq, int32_t status, uint8_t out_mac[32]) {
    uint8_t msg[AM_RELOAD_H2C_MSG];
    int64_t m[2] = {(int64_t)reload_seq, (int64_t)(uint32_t)status};
    (void)am_core_s_reload_auth_op((uint8_t *)(uintptr_t)nonce_h, msg, 1, nonce_c, m, 3);
    am_hmac_sha256(key, AM_RELOAD_KEY_BYTES, msg, sizeof(msg), out_mac);
}
int am_reload_check_prebody(const uint8_t *hdr, size_t hdr_len, uint32_t *out_ambc_len) {
    int64_t n = 0;
    int rc = (int)am_core_s_reload_auth_op(NULL, NULL, hdr_len > (size_t)INT64_MAX ? -1 : (int64_t)hdr_len, hdr, &n, 2);
    if (rc == AM_OK && out_ambc_len != NULL) *out_ambc_len = (uint32_t)n;
    return rc;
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
    int64_t s64 = 0;
    rc = (int)am_core_s_reload_auth_op((uint8_t *)(void *)auth, mac, (int64_t)req_len, req, &s64, 4);
    if (rc != AM_OK) return rc;
    if (out_ambc != NULL) *out_ambc = req + AM_RELOAD_REQ_HDR;
    if (out_len != NULL) *out_len = n;
    if (out_seq != NULL) *out_seq = (uint64_t)s64;
    if (out_nonce_c != NULL) am_memcpy(out_nonce_c, req, 16);
    return AM_OK;
}
#endif

/* ========================================================================= */
/* Transactional reload + State migration                                    */
/* ========================================================================= */

static bool slot_has_migrate(const AmCodeSlot *ns) {
    return (ns->is_aot && ns->aot->fn_migrate != NULL) ||
           (!ns->is_aot && ns->hdr.entry_migrate != AM_BC_ENTRY_ABSENT);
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

/* Decode the optional viewport batch of a reload. Returns 1 for a [VIEWPORT, INSETS] pair with one seq and timestamp,
 * which WAVE3_V1 always needs and UI_V1 needs when it carries INSETS, AM_OK for viewports only, or an error. */
static int reload_parse_opt_vp(AmApp *app, const uint8_t *vp, size_t len, bool insets, AmEvHdr *vh) {
    bool ui = app->profile == AM_PROFILE_UI_V1, wave3 = app->profile == AM_PROFILE_WAVE3_V1, pair = insets && wave3;
    am_memset(vh, 0, sizeof(*vh));
    if (vp == NULL || len == 0U) return pair && !app->has_tree ? AM_ERR_INVALID : AM_OK;
    const AmEvRec *r = app->ev_recs;
    int rc = am_amev_decode_profile((uint32_t)app->profile, vp, len, vh, app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
    if (rc != AM_OK) return rc;
    if (vh->flags != 0U && vh->flags != AM_EV_FLAG_REQUEST_RESET) return AM_ERR_INVALID;
    for (uint32_t i = 0; i < vh->event_count; ++i) {
        if (r[i].kind == AM_EV_INSETS) pair = true;
        else if (r[i].kind != AM_EV_VIEWPORT) return AM_ERR_INVALID;
    }
    if (!pair) return AM_OK;
    return insets && (ui || wave3) && vh->event_count == 2U && r[0].kind == AM_EV_VIEWPORT &&
           r[1].kind == AM_EV_INSETS && r[0].aux_seq == r[1].aux_seq &&
           r[0].timestamp_ms == r[1].timestamp_ms ? 1 : AM_ERR_INVALID;
}

/* Private flag bits: accept an INSETS record, and reset (not fail) on a schema change without a migrate function. */
#define RELOAD_INSETS         0x40000000U
#define RELOAD_RESET_MISMATCH 0x80000000U

_Static_assert(((AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE | AM_RELOAD_FLAG_FORCE_RESET) &
                (RELOAD_INSETS | RELOAD_RESET_MISMATCH)) == 0U && AM_RELOAD_MODE_SAME_SCHEMA == 0U &&
               AM_RELOAD_MODE_AUTO_MIGRATED == 1U, "reload flag or mode drift");

/* One reload: live (tape == NULL, State encoded from the running app) or a replay of `tape` from its checkpoint. */
static int reload_dispatch(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                           uint32_t flags, const AmDevTape *tape, AmPatchEnvelope *out_patch,
                           AmMeasureEnvelope *out_measure, AmLiveReloadReport *live, AmTapeReplayReport *replay);

int am_app_hot_reload(AmApp *app, const uint8_t *ambc, size_t len,
                      const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                      AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    return reload_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len, RELOAD_INSETS, NULL,
                           out_patch, out_measure, NULL, NULL);
}

int am_app_hot_reload_diff(AmApp *app, const uint8_t *ambc, size_t len,
                           const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                           AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure) {
    return reload_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len,
                           RELOAD_INSETS | RELOAD_RESET_MISMATCH | AM_RELOAD_FLAG_DIFF, NULL,
                           out_patch, out_measure, NULL, NULL);
}

#ifndef __wasm__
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
    rc = reload_dispatch(app, ambc, n, opt_viewport_amev, opt_vp_len, 0U, NULL, out_patch, out_measure, NULL, NULL);
    if (out_host_mac != NULL) am_reload_host_mac(auth->key, auth->nonce_h, nonce_c, seq, (int32_t)rc, out_host_mac);
    return rc;
}
#endif

/* ========================================================================= */
/* Wave 10 Track B: AMDP v1 delta-patch applicator                           */
/* ========================================================================= */

_Static_assert(AM_MAGIC_AMBC == 0x43424D41U && AM_PROTO_VERSION == 1U && AM_AMBC_HDR_SIZE == 48U &&
               AM_BC_SHA256_BYTES == 32U && AM_BC_MAX_BYTES == 4194304U && AM_BC_MAX_CONSTS == 65536U &&
               AM_BC_MAX_STRS == 65536U && AM_BC_MAX_STR_POOL == 2097152U && AM_BC_MAX_FNS == 4096U &&
               AM_BC_MAX_CODE_WORDS == 524288U && AM_BC_MAX_ARITY == 16U && AM_BC_MAX_LOCALS == 64U &&
               AM_BC_CONST_WIRE_SIZE == 12U && AM_BC_STR_ENT_WIRE_SIZE == 8U && AM_BC_FN_ENT_WIRE_SIZE == 12U &&
               AM_CONST_I59 == 1 && AM_CONST_STR == 2 && AM_CONST_IMM == 3 && AM_BC_IMM_NIL == 0 &&
               AM_BC_IMM_TRUE == 2 && AM_I_MOB_MIN == -(INT64_C(1) << 58) && AM_I_MOB_MAX == (INT64_C(1) << 58) - 1 &&
               AM_AMDP_MAGIC == 0x50444D41U && AM_AMDP_VERSION == 1U && AM_AMDP_HDR_SIZE == 84U &&
               AM_STR_MAX_BYTES == 65535U && AM_ERR_INVALID == -1 && AM_ERR_VERIFY == -22, "AMDP leaf protocol drift");

/* The leaves read and write these records as native u32 words at the offsets of their AmReloadBase / AmReloadPlan
 * layouts. am_reload_s_emit reads the patch table right after the plan words. */
typedef struct {
    AmReloadPlan p;
    uint32_t patch_off[AM_BC_MAX_FNS];
} AmdpPlan;
#define AMR_U32_AT(T, f, off) (offsetof(T, f) == (off) && _Generic(((T *)0)->f, uint32_t: 1, default: 0))
_Static_assert(sizeof(AmReloadLayout) == 44U && _Alignof(AmReloadLayout) == 4U &&
               AMR_U32_AT(AmReloadLayout, const_count, 0U) && AMR_U32_AT(AmReloadLayout, str_count, 4U) &&
               AMR_U32_AT(AmReloadLayout, fn_count, 8U) && AMR_U32_AT(AmReloadLayout, span_words, 12U) &&
               AMR_U32_AT(AmReloadLayout, str_pool_bytes, 16U) && AMR_U32_AT(AmReloadLayout, str_entries_off, 20U) &&
               AMR_U32_AT(AmReloadLayout, str_bytes_off, 24U) && AMR_U32_AT(AmReloadLayout, fn_table_off, 28U) &&
               AMR_U32_AT(AmReloadLayout, code_off, 32U) && AMR_U32_AT(AmReloadLayout, desc_len, 36U) &&
               AMR_U32_AT(AmReloadLayout, desc_off, 40U), "AmReloadLayout ABI drift");
_Static_assert(sizeof(AmReloadPlan) == 72U && _Alignof(AmReloadPlan) == 4U && offsetof(AmReloadPlan, base) == 0U &&
               _Generic(((AmReloadPlan *)0)->base, AmReloadLayout: 1, default: 0) &&
               AMR_U32_AT(AmReloadPlan, new_consts, 44U) && AMR_U32_AT(AmReloadPlan, new_strs, 48U) &&
               AMR_U32_AT(AmReloadPlan, growth, 52U) && AMR_U32_AT(AmReloadPlan, pos, 56U) &&
               AMR_U32_AT(AmReloadPlan, str_idx, 60U) && AMR_U32_AT(AmReloadPlan, fixed_size, 64U) &&
               AMR_U32_AT(AmReloadPlan, words, 68U) && AMR_U32_AT(AmdpPlan, patch_off[0], 72U),
               "AmReloadPlan ABI drift");
#undef AMR_U32_AT

int am_bc_apply_delta(const uint8_t *base_ambc, size_t base_len,
                      const uint8_t *amdp, size_t amdp_len,
                      uint8_t *out_ambc, size_t out_cap, size_t *out_len) {
    if (out_len != NULL) *out_len = 0U;
    if (base_ambc == NULL || amdp == NULL || out_ambc == NULL || amdp_len > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
    AmdpPlan pl;
    uint32_t *w = (uint32_t *)(void *)&pl;
    am_memset(&pl, 0, sizeof(pl));
    if (am_reload_s_next(amdp, (int64_t)amdp_len, w) != 0) return AM_ERR_INVALID;
    if (base_len > AM_BC_MAX_BYTES) return AM_ERR_VERIFY;
    int64_t n = am_reload_s_base(base_ambc, (int64_t)base_len, w);
    if (n != 0) return (int)n;
    uint8_t digest[AM_BC_SHA256_BYTES];
    am_sha256(base_ambc, base_len - AM_BC_SHA256_BYTES, digest);
    /* Content digests are public, so an early-exit compare leaks nothing. */
    if (am_memcmp(digest, base_ambc + base_len - AM_BC_SHA256_BYTES, AM_BC_SHA256_BYTES) != 0 ||
        am_memcmp(digest, amdp + 8, AM_BC_SHA256_BYTES) != 0) return AM_ERR_VERIFY;

    while ((n = am_reload_s_next(amdp, (int64_t)amdp_len, w)) > 0) {
        if (!am_utf8_valid(amdp + n, pl.p.pos - (uint32_t)n)) return AM_ERR_UTF8;
    }
    if (n == 0) n = am_reload_s_patch_words(amdp, (int64_t)amdp_len, pl.p.pos, base_ambc + pl.p.base.fn_table_off,
                                            pl.p.base.fn_count * 12U, am_rd_u16(amdp + 80), pl.p.base.span_words,
                                            pl.patch_off);
    if (n < 0) return (int)n;
    pl.p.words = (uint32_t)n;
    size_t need = pl.p.fixed_size + (size_t)n * 4U, body = need - AM_BC_SHA256_BYTES;
    if (need > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
    if (need > out_cap) return AM_ERR_OOM;
    n = am_reload_s_consts(amdp + AM_AMDP_HDR_SIZE, pl.p.new_consts * 12U, pl.p.base.str_count + pl.p.new_strs);
    if (n != 0) return (int)n;
    if (am_reload_s_emit(out_ambc, (int64_t)body, base_ambc, (int64_t)base_len, amdp, (int64_t)amdp_len, w) !=
        (int64_t)body) return AM_ERR_INVALID;
    am_sha256(out_ambc, body, out_ambc + body);
    if (am_memcmp(out_ambc + body, amdp + 40, AM_BC_SHA256_BYTES) != 0) return AM_ERR_VERIFY;
    if (out_len != NULL) *out_len = need;
    return AM_OK;
}

/* ========================================================================= */
/* Structural field-name State migration                                     */
/* ========================================================================= */

/* am_reload_s_migrate walks the AMSD descriptor, reads AMST nodes and builds the new State straight in the frame
 * arena, so it relies on every tag, header layout, status and limit pinned below. */
_Static_assert(AM_AMST_CTOR_NIL == 0U && AM_AMST_CTOR_BOOL == 1U && AM_AMST_CTOR_I59 == 2U && AM_AMST_CTOR_UTF8 == 3U &&
               AM_AMST_CTOR_LIST == 4U && AM_AMST_CTOR_VEC == 5U && AM_AMST_CTOR_STRUCT == 6U &&
               AM_AMST_CTOR_ADT == 7U && AM_AMST_TYPE_ID == 0x7F00U && AM_AMST_MAX_DEPTH == 64U &&
               AM_SCHEMA_MAX_BYTES < (1U << 17) && AM_ARENA_FRAME == 0 && AM_TAG_FIXNUM == 0 && AM_TAG_STR == 2 &&
               AM_TAG_VEC == 3 && AM_TAG_STRUCT == 4 && AM_TAG_PAIR == 6 && AM_NIL == 1U && AM_FALSE == 9U &&
               AM_TRUE == 17U && AM_ERR_FUEL == -5 && AM_ERR_OOM == -7 && AM_ERR_STATE_TOO_LARGE == -9 &&
               offsetof(AmObjHdr, arena_id) == 1U && offsetof(AmObjHdr, payload_len) == 4U &&
               offsetof(AmStructObj, type_tag) == 8U && offsetof(AmStructObj, field_count) == 12U &&
               sizeof(AmStructObj) == 16U && offsetof(AmPairObj, car) == 8U && offsetof(AmPairObj, cdr) == 16U,
               "State migration leaf drift");
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_migrate(const uint8_t *d, int64_t len, const uint32_t *types, uint8_t *arena,
                                                int64_t cap, const uint8_t *none, int64_t none_len, uint8_t *st,
                                                int64_t st_len);

static int structural_migrate(AmExecCtx *ctx, const AmCodeSlot *ns, AmVal old_amst, AmVal def_val,
                              AmLiveReloadReport *rep, AmVal *out_state) {
    AmArena *a = ctx->arena;
    uint32_t *types = NULL, type_count = 0;
    int root = am_sd_index(ctx, ns->desc, ns->desc_len, &types, &type_count);
    if (root < 0) return root;
    int64_t st[13U * (AM_AMST_MAX_DEPTH + 1U)]; /* one block, then a frame per level: see RlMig and RlFrame */
    st[0] = (int64_t)(uintptr_t)a->base;
    st[1] = (int64_t)a->used;
    st[2] = ctx->work;
    st[3] = st[4] = 0;
    st[5] = (int64_t)old_amst;
    st[6] = (int64_t)def_val;
    st[7] = root;
    st[8] = type_count;
    int rc = (int)am_reload_s_migrate(ns->desc, ns->desc_len, types, a->base, (int64_t)a->cap, NULL, -1,
                                      (uint8_t *)st, (int64_t)sizeof(st));
    a->used = (size_t)st[1];
    ctx->work = st[2];
    if (rc != AM_OK) return rc;
    rep->fields_preserved = (uint32_t)st[3];
    rep->fields_defaulted = (uint32_t)st[4];
    *out_state = (AmVal)st[5];
    return AM_OK;
}

/* ========================================================================= */
/* Unified live / legacy / diff hot reload and gesture-tape replay            */
/* ========================================================================= */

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

/* Carry the old State (AMST bytes of schema `old_hash`) over to the staged slot, or reset it. */
static int reload_migrate_state(AmApp *app, AmCodeSlot *ns, uint32_t flags, bool live, const uint8_t *amst,
                                uint32_t amst_len, uint64_t old_hash, bool same_schema, bool force_reset,
                                AmLiveReloadReport *rep, AmVal *st) {
    AmExecCtx *ctx = &app->ctx;
    AmVal tree = AM_NIL, aux = AM_NIL;
    int rc, err = 0;
    rep->mode = AM_RELOAD_MODE_RESET;
    rep->was_full_reset = 1U;
    am_ctx_setup(app, ctx, ns);
    if (force_reset) {
        rc = am_engine_init(app, ns, st);
    } else if (same_schema) {
        rc = am_amst_decode_direct(ctx, amst, amst_len, ns->desc, ns->desc_len, st);
        rep->mode = AM_RELOAD_MODE_SAME_SCHEMA;
    } else if (slot_has_migrate(ns)) {
        rc = am_amst_decode_amstval(ctx, amst, amst_len, &tree);
        if (rc == AM_OK) { aux = schema_hex(ctx, old_hash, &err); rc = err; }
        if (rc == AM_OK) rc = am_engine_migrate(app, ns, tree, aux, st);
        rep->mode = AM_RELOAD_MODE_EXPLICIT_MIGRATE;
    } else if ((flags & AM_RELOAD_FLAG_AUTO_MIGRATE) != 0U) {
        rc = am_amst_decode_amstval(ctx, amst, amst_len, &tree);
        if (rc == AM_OK || live) rep->mode = AM_RELOAD_MODE_AUTO_MIGRATED;
        if (rc == AM_OK) rc = am_engine_init(app, ns, &aux);
        if (rc == AM_OK) rc = structural_migrate(ctx, ns, tree, aux, rep, st);
    } else {
        return AM_ERR_SCHEMA_MISMATCH;
    }
    if (rc == AM_OK) rc = am_state_conforms(ctx, *st, ns->desc, ns->desc_len);
    if (rc != AM_OK && rep->mode == AM_RELOAD_MODE_AUTO_MIGRATED) {
        am_arena_reset(&app->frame);
        ctx->fuel = AM_MAX_FUEL_INSTR;
        ctx->work = AM_MAX_WORK_UNITS;
        ctx->depth = 0;
        ctx->trap = 0;
        rc = am_engine_init(app, ns, st);
        if (rc == AM_OK) rc = am_state_conforms(ctx, *st, ns->desc, ns->desc_len);
        rep->mode = AM_RELOAD_MODE_RESET;
        rep->fields_preserved = rep->fields_defaulted = 0U;
    }
    return rc;
}

/* Run every recorded turn through the new update(), each with a fresh per-turn fuel and work budget. */
static int tape_replay_turns(AmApp *app, AmCodeSlot *ns, const AmDevTape *tape, AmTapeReplayReport *rep, AmVal *st) {
    int rc = AM_OK;
    for (uint32_t i = 0; rc == AM_OK && i < tape->turn_count; ++i) {
        AmEvHdr h;
        app->ctx.fuel = AM_MAX_FUEL_INSTR;
        app->ctx.work = AM_MAX_WORK_UNITS;
        rc = am_amev_decode_profile((uint32_t)app->profile, tape->ev_buf + tape->ev_off[i],
                                    tape->ev_len[i], &h, app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
        for (uint32_t j = 0; rc == AM_OK && j < h.event_count; ++j) {
            const AmEvRec *r = &app->ev_recs[j];
            if (r->kind != AM_EV_VIEWPORT && r->kind != AM_EV_INSETS) rc = tape_run_one(app, ns, r, st);
        }
        if (rc == AM_OK) rep->turns_replayed = i + 1U;
        else rep->failed_turn_idx = (int32_t)i;
    }
    return rc;
}

static bool tape_ok(const AmDevTape *tape) {
    if (tape->ckpt_len == 0U || tape->ckpt_len > sizeof(tape->ckpt_amst) ||
        tape->ckpt_desc_len == 0U || tape->ckpt_desc_len > sizeof(tape->ckpt_desc) ||
        tape->turn_count > AM_DEV_TAPE_MAX_TURNS || tape->ev_used > sizeof(tape->ev_buf)) return false;
    for (uint32_t i = 0; i < tape->turn_count; ++i) {
        if (tape->ev_off[i] > sizeof(tape->ev_buf) ||
            tape->ev_len[i] > sizeof(tape->ev_buf) - tape->ev_off[i]) return false;
    }
    return true;
}

static int reload_inner(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                        uint32_t flags, const AmDevTape *tape, AmPatchEnvelope *out_patch,
                        AmMeasureEnvelope *out_measure, AmLiveReloadReport *live, AmTapeReplayReport *rep) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    AmCodeSlot *old = &app->code[app->code_active], *ns = &app->code[1U - app->code_active];
    if (!old->loaded || ambc == NULL || out_patch == NULL || out_measure == NULL ||
        (vp == NULL && vp_len != 0U) || (tape != NULL && !tape_ok(tape))) return AM_ERR_INVALID;
    if (app->next_view_epoch >= AM_ROLLOVER_LIMIT ||
        app->committed_code_epoch >= AM_ROLLOVER_LIMIT) return AM_ERR_EPOCH_EXHAUSTED;
    AmEvHdr vh;
    int pair = reload_parse_opt_vp(app, vp, vp_len, (flags & RELOAD_INSETS) != 0U, &vh);
    if (pair < 0) return pair;

    ns->loaded = false;
    if ((rc = am_vm_load_slot(app, ns, ambc, len)) != AM_OK) {
        ns->loaded = false;
        am_arena_reset(&ns->str_arena);
        return rc;
    }
    am_turn_begin(app, AM_TK_RELOAD);
    AmTurn *t = &app->turn;
    t->staged_code_slot = 1U - app->code_active;
    t->staged_code_epoch = app->committed_code_epoch + 1U;
    t->is_reload = true;
    t->pending_async_count = 0;
    t->staged_next_effect_id = 1;
    if (pair != 0) {
        rc = am_insets_admit(app, &app->ev_recs[0], &app->ev_recs[1]);
    } else {
        for (uint32_t i = 0; i < vh.event_count && rc == AM_OK; ++i)
            rc = am_viewport_admit(app, &app->ev_recs[i]);
    }

    const uint8_t *amst = app->reload_buf, *desc = old->desc;
    uint32_t amst_len = 0, desc_len = old->desc_len;
    uint64_t hash = old->schema_hash;
    if (tape != NULL) {
        amst = tape->ckpt_amst; amst_len = tape->ckpt_len;
        desc = tape->ckpt_desc; desc_len = tape->ckpt_desc_len;
        hash = tape->ckpt_schema_hash;
    }
    bool same_schema = hash == ns->schema_hash && desc_len == ns->desc_len && am_memcmp(desc, ns->desc, desc_len) == 0;
    bool force_reset = (flags & AM_RELOAD_FLAG_FORCE_RESET) != 0U ||
                       ((flags & RELOAD_RESET_MISMATCH) != 0U && !same_schema && !slot_has_migrate(ns));
    if (rc == AM_OK && tape == NULL && !force_reset) {
        am_ctx_setup(app, &app->ctx, old);
        rc = am_amst_encode(&app->ctx, app->committed_state, old->desc, old->desc_len,
                            app->reload_buf, app->cfg.reload_amst_bytes, &amst_len);
    }
    AmVal st = AM_NIL;
    if (rc == AM_OK) rc = reload_migrate_state(app, ns, flags, tape == NULL, amst, amst_len, hash,
                                               same_schema, force_reset, &rep->reload, &st);
    if (rc == AM_OK && tape != NULL) rc = tape_replay_turns(app, ns, tape, rep, &st);
    if (rc == AM_OK) {
        t->want_full_reset = (flags & AM_RELOAD_FLAG_DIFF) == 0U || !app->has_tree || app->force_full_reset ||
                             vp_len != 0U || rep->reload.mode > AM_RELOAD_MODE_AUTO_MIGRATED;
        rep->reload.was_full_reset = t->want_full_reset ? 1U : 0U;
        if (live != NULL) *live = rep->reload;
        rc = am_turn_view_and_pipeline(app, st, true, out_patch, out_measure);
    } else {
        am_turn_rollback(app);
    }
    if (rc < 0) { /* the active slot runs on */
        am_arena_reset(&ns->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, old);
    }
    return rc;
}

static int reload_dispatch(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                           uint32_t flags, const AmDevTape *tape, AmPatchEnvelope *out_patch,
                           AmMeasureEnvelope *out_measure, AmLiveReloadReport *live, AmTapeReplayReport *replay) {
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    AmTapeReplayReport rep = {0U, -1, {0U, 0U, 0U, 0U}};
    if (out_patch != NULL) am_memset(out_patch, 0, sizeof(*out_patch));
    if (out_measure != NULL) am_memset(out_measure, 0, sizeof(*out_measure));
    if (live != NULL) *live = rep.reload;
    rc = reload_inner(app, ambc, len, vp, vp_len, flags, tape, out_patch, out_measure, live, &rep);
    if (replay != NULL) *replay = rep;
    am_app_leave(app);
    return rc;
}

int am_app_hot_reload_live(AmApp *app, const uint8_t *ambc, size_t len,
                           const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                           uint32_t flags,
                           AmPatchEnvelope *out_patch,
                           AmMeasureEnvelope *out_measure,
                           AmLiveReloadReport *out_report) {
    return reload_dispatch(app, ambc, len, opt_viewport_amev, opt_vp_len,
                           RELOAD_INSETS | (flags & ~RELOAD_RESET_MISMATCH), NULL,
                           out_patch, out_measure, out_report, NULL);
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
        app->ctx.work = AM_MAX_WORK_UNITS; /* the last turn may have spent all */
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

int am_dev_tape_replay_reload(AmApp *app, const AmDevTape *tape,
                              const uint8_t *ambc, size_t len,
                              uint32_t flags,
                              AmPatchEnvelope *out_patch,
                              AmMeasureEnvelope *out_measure,
                              AmTapeReplayReport *out_report) {
    if (app == NULL || tape == NULL || !tape->has_ckpt) return AM_ERR_INVALID;
    return reload_dispatch(app, ambc, len, NULL, 0U, flags & ~(RELOAD_INSETS | RELOAD_RESET_MISMATCH), tape,
                           out_patch, out_measure, NULL, out_report);
}
#else  /* ALIEN_TOUCH_RELEASE */

/* Release builds carry zero reload symbols; keep the translation unit non-empty. */
typedef int am_reload_release_excluded_t;

#endif /* ALIEN_TOUCH_RELEASE */
