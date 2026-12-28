/* Development reload: C owns the runtime handles, crypto calls and turn effects. */
#include "am_runtime.h"

#ifndef ALIEN_TOUCH_RELEASE

#define RELOAD_INSETS         0x40000000U
#define RELOAD_RESET_MISMATCH 0x80000000U

_Static_assert(AM_RELOAD_FLAG_DIFF == 1 && AM_RELOAD_FLAG_AUTO_MIGRATE == 2 && AM_RELOAD_FLAG_FORCE_RESET == 4 &&
               AM_RELOAD_MODE_SAME_SCHEMA == 0 && AM_RELOAD_MODE_AUTO_MIGRATED == 1 &&
               AM_RELOAD_MODE_EXPLICIT_MIGRATE == 2 && AM_RELOAD_MODE_RESET == 3 &&
               AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 && AM_EV_VIEWPORT == 1 && AM_EV_INSETS == 13 &&
               AM_EV_FLAG_REQUEST_RESET == 1 && AM_ROLLOVER_LIMIT == 0xffffff00U && AM_ERR_INVALID == -1 &&
               AM_ERR_EPOCH_EXHAUSTED == -18 && AM_ERR_SCHEMA_MISMATCH == -10 && AM_ERR_STATE_TOO_LARGE == -9,
               "reload policy drift");

AM_CORE_LEAF_HIDDEN int64_t am_reload_s_viewport(int64_t, int64_t, int64_t, int64_t, int64_t,
                                                int64_t, int64_t, int64_t, int64_t, int64_t);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_admit(int64_t, int64_t, int64_t);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_mode(const uint8_t *, int64_t, const uint8_t *, int64_t,
                                             int64_t, int64_t, int64_t);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_full_reset(int64_t, int64_t, int64_t, int64_t, int64_t);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_tape_valid(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                                  int64_t, int64_t, const uint32_t *, const uint32_t *);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_tape_record(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t,
                                                   uint32_t *, uint32_t *, uint32_t *, uint32_t *);

/* AMDP leaves validate and fill a flat plan. Reuse the Touch SHA and UTF-8 primitives. */
_Static_assert(AM_MAGIC_AMBC == 0x43424D41U && AM_PROTO_VERSION == 1U && AM_AMBC_HDR_SIZE == 48U &&
               AM_BC_SHA256_BYTES == 32U && AM_BC_MAX_BYTES == 4194304U && AM_BC_MAX_CONSTS == 65536U &&
               AM_BC_MAX_STRS == 65536U && AM_BC_MAX_STR_POOL == 2097152U && AM_BC_MAX_FNS == 4096U &&
               AM_BC_MAX_CODE_WORDS == 524288U && AM_BC_MAX_ARITY == 16U && AM_BC_MAX_LOCALS == 64U &&
               AM_BC_CONST_WIRE_SIZE == 12U && AM_BC_STR_ENT_WIRE_SIZE == 8U && AM_BC_FN_ENT_WIRE_SIZE == 12U &&
               AM_CONST_I59 == 1 && AM_CONST_STR == 2 && AM_CONST_IMM == 3 && AM_BC_IMM_NIL == 0 &&
               AM_BC_IMM_TRUE == 2 && AM_I_MOB_MIN == -(INT64_C(1) << 58) && AM_I_MOB_MAX == (INT64_C(1) << 58) - 1 &&
               AM_AMDP_MAGIC == 0x50444D41U && AM_AMDP_VERSION == 1U && AM_AMDP_HDR_SIZE == 84U &&
               AM_STR_MAX_BYTES == 65535U && AM_ERR_VERIFY == -22, "AMDP leaf protocol drift");

int am_bc_rebuild_delta(const uint8_t *base, size_t base_len, const uint8_t *patch, size_t patch_len,
                        uint8_t *out, size_t out_cap, size_t *out_len, bool check_target) {
    if (out_len != NULL) *out_len = 0;
    if (base == NULL || patch == NULL || out == NULL || patch_len > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
    uint32_t plan[AM_RELOAD_PLAN_WORDS + AM_BC_MAX_FNS];
    am_memset(plan, 0, sizeof(plan));
    if (am_reload_s_next(patch, patch_len, plan) != 0) return AM_ERR_INVALID;
    if (base_len > AM_BC_MAX_BYTES) return AM_ERR_VERIFY;
    int64_t n = am_reload_s_base(base, base_len, plan);
    if (n != 0) return (int)n;
    uint8_t digest[AM_BC_SHA256_BYTES];
    am_sha256(base, base_len - sizeof(digest), digest);
    if (am_memcmp(digest, base + base_len - sizeof(digest), sizeof(digest)) != 0 ||
        am_memcmp(digest, patch + 8, sizeof(digest)) != 0) return AM_ERR_VERIFY;
    while ((n = am_reload_s_next(patch, patch_len, plan)) > 0)
        if (!am_utf8_valid(patch + n, plan[AM_RELOAD_PLAN_POS] - (uint32_t)n)) return AM_ERR_UTF8;
    if (n < 0) return (int)n;
    n = am_reload_s_finish(patch, patch_len, base, base_len, plan, (out_cap < AM_BC_MAX_BYTES ? out_cap : AM_BC_MAX_BYTES));
    if (n < 0) return (int)n;
    size_t body = (size_t)n - sizeof(digest);
    if (am_reload_s_emit(out, body, base, base_len, patch, patch_len, plan) != (int64_t)body) return AM_ERR_INVALID;
    if (check_target) am_sha256(out, body, out + body);
    else am_memcpy(out + body, patch + 40, sizeof(digest));
    if (check_target && am_memcmp(out + body, patch + 40, sizeof(digest)) != 0) return AM_ERR_VERIFY;
    if (out_len != NULL) *out_len = (size_t)n;
    return AM_OK;
}

int am_bc_apply_delta(const uint8_t *base, size_t len, const uint8_t *patch, size_t patch_len,
                      uint8_t *out, size_t cap, size_t *out_len) {
    return am_bc_rebuild_delta(base, len, patch, patch_len, out, cap, out_len, true);
}

int am_bc_apply_delta_unverified(const uint8_t *base, size_t len, const uint8_t *patch, size_t patch_len,
                                 uint8_t *out, size_t cap, size_t *out_len) {
    return am_bc_rebuild_delta(base, len, patch, patch_len, out, cap, out_len, false);
}

/* The existing structural migration leaf builds tagged values directly in the frame arena. */
_Static_assert(AM_AMST_CTOR_NIL == 0U && AM_AMST_CTOR_BOOL == 1U && AM_AMST_CTOR_I59 == 2U && AM_AMST_CTOR_UTF8 == 3U &&
               AM_AMST_CTOR_LIST == 4U && AM_AMST_CTOR_VEC == 5U && AM_AMST_CTOR_STRUCT == 6U &&
               AM_AMST_CTOR_ADT == 7U && AM_AMST_TYPE_ID == 0x7F00U && AM_AMST_MAX_DEPTH == 64U &&
               AM_SCHEMA_MAX_BYTES < (1U << 17) && AM_ARENA_FRAME == 0 && AM_TAG_FIXNUM == 0 && AM_TAG_STR == 2 &&
               AM_TAG_VEC == 3 && AM_TAG_STRUCT == 4 && AM_TAG_PAIR == 6 && AM_NIL == 1U && AM_FALSE == 9U &&
               AM_TRUE == 17U && AM_ERR_FUEL == -5 && AM_ERR_OOM == -7 &&
               offsetof(AmObjHdr, arena_id) == 1U && offsetof(AmObjHdr, payload_len) == 4U &&
               offsetof(AmStructObj, type_tag) == 8U && offsetof(AmStructObj, field_count) == 12U &&
               sizeof(AmStructObj) == 16U && offsetof(AmPairObj, car) == 8U && offsetof(AmPairObj, cdr) == 16U,
               "State migration leaf drift");
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_migrate(const uint8_t *d, int64_t len, const uint32_t *types, uint8_t *arena,
                                                int64_t cap, const uint8_t *none, int64_t none_len, uint8_t *st,
                                                int64_t st_len);

static int structural_migrate(AmExecCtx *ctx, const AmCodeSlot *slot, AmVal tree, AmVal defaults,
                              AmLiveReloadReport *rep, AmVal *out) {
    AmArena *a = ctx->arena;
    uint32_t *types = NULL, count = 0;
    int root = am_sd_index(ctx, slot->desc, slot->desc_len, &types, &count);
    if (root < 0) return root;
    int64_t st[13U * (AM_AMST_MAX_DEPTH + 1U)];
    st[0] = (int64_t)(uintptr_t)a->base;
    st[1] = (int64_t)a->used;
    st[2] = ctx->work;
    st[3] = st[4] = 0;
    st[5] = (int64_t)tree;
    st[6] = (int64_t)defaults;
    st[7] = root;
    st[8] = count;
    int rc = (int)am_reload_s_migrate(slot->desc, slot->desc_len, types, a->base, (int64_t)a->cap,
                                      NULL, -1, (uint8_t *)st, sizeof(st));
    a->used = (size_t)st[1];
    ctx->work = st[2];
    if (rc == AM_OK) {
        rep->fields_preserved = (uint32_t)st[3];
        rep->fields_defaulted = (uint32_t)st[4];
        *out = (AmVal)st[5];
    }
    return rc;
}

/* Execute the selected decode and migration recipe using the slot's arena and engine. */
static int migrate_state(AmApp *app, AmCodeSlot *slot, const uint8_t *amst, uint32_t n, uint64_t hash,
                         int mode, AmLiveReloadReport *rep, AmVal *out) {
    AmExecCtx *ctx = &app->ctx;
    am_ctx_setup(app, ctx, slot);
    if (mode < 0) return mode;
    rep->mode = (uint32_t)mode;
    int rc;
    if (mode == AM_RELOAD_MODE_RESET) rc = am_engine_init(app, slot, out);
    else if (mode == AM_RELOAD_MODE_SAME_SCHEMA) rc = am_amst_decode_direct(ctx, amst, n, slot->desc, slot->desc_len, out);
    else {
        AmVal tree = AM_NIL, aux = AM_NIL;
        rc = am_amst_decode_amstval(ctx, amst, n, &tree);
        if (rc != AM_OK) return rc;
        if (mode == AM_RELOAD_MODE_EXPLICIT_MIGRATE) {
            uint8_t schema[16];
            am_reload_s_schema_hex(schema, (int64_t)hash);
            aux = am_rt_mk_str(ctx, schema, sizeof(schema), &rc);
            if (rc == AM_OK) rc = am_engine_migrate(app, slot, tree, aux, out);
        } else {
            rc = am_engine_init(app, slot, &aux);
            if (rc == AM_OK) rc = structural_migrate(ctx, slot, tree, aux, rep, out);
        }
    }
    return rc == AM_OK ? am_state_conforms(ctx, *out, slot->desc, slot->desc_len) : rc;
}

static int viewport_plan(AmApp *app, const uint8_t *vp, size_t len, uint32_t flags, AmEvHdr *h) {
    *h = (AmEvHdr){0};
    AmEvRec *r = app->ev_recs;
    if (len == 0) return (int)am_reload_s_viewport(app->profile, flags, app->has_tree, 0, 0, 0, 0, 0, 0, 0);
    int rc = am_amev_decode_profile(app->profile, vp, len, h, r, AM_MAX_EVENTS_PER_BATCH);
    if (rc != AM_OK) return rc;
    uint64_t kinds = 0;
    for (uint32_t i = 0; i < h->event_count; ++i) kinds |= UINT64_C(1) << r[i].kind;
    bool pair = h->event_count == 2;
    return (int)am_reload_s_viewport(app->profile, flags, app->has_tree, 1, h->flags, h->event_count, (int64_t)kinds,
      pair ? r[0].kind : 0, pair ? r[1].kind : 0, pair && r[0].aux_seq == r[1].aux_seq && r[0].timestamp_ms == r[1].timestamp_ms);
}

/* Replay spends a new allowance per turn. Effects are intentionally discarded. */
static int replay_turns(AmApp *app, AmCodeSlot *slot, const AmDevTape *tape, AmTapeReplayReport *rep, AmVal *state) {
    AmExecCtx *ctx = &app->ctx;
    for (uint32_t i = 0; i < tape->turn_count; ++i) {
        AmEvHdr h;
        ctx->fuel = AM_MAX_FUEL_INSTR;
        ctx->work = AM_MAX_WORK_UNITS;
        int rc = am_amev_decode_profile(app->profile, tape->ev_buf + tape->ev_off[i], tape->ev_len[i],
                                        &h, app->ev_recs, AM_MAX_EVENTS_PER_BATCH);
        for (uint32_t j = 0; rc == AM_OK && j < h.event_count; ++j) {
            const AmEvRec *r = &app->ev_recs[j];
            if (r->kind == AM_EV_VIEWPORT || r->kind == AM_EV_INSETS) continue;
            if (!am_profile_event_admitted(app->profile, r->kind)) { rc = AM_ERR_INVALID; break; }
            AmVal ev = AM_NIL, res = AM_NIL;
            rc = am_ev_to_val(ctx, r, &ev);
            if (rc == AM_OK) rc = am_engine_update(app, slot, *state, ev, &res);
            if (rc == AM_OK) {
                AmPairObj *p = (AmPairObj *)am_val_obj(ctx, res, AM_TAG_PAIR);
                rc = p == NULL ? AM_ERR_INVALID : am_state_conforms(ctx, p->car, slot->desc, slot->desc_len);
                if (rc == AM_OK) *state = p->car;
            }
        }
        if (rc != AM_OK) {
            rep->failed_turn_idx = (int32_t)i;
            return rc;
        }
        rep->turns_replayed = i + 1;
    }
    return AM_OK;
}

static int reload_turn(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                        uint32_t flags, const AmDevTape *tape, AmPatchEnvelope *patch, AmMeasureEnvelope *measure,
                        AmTapeReplayReport *rep) {
    int rc = am_app_guard_turn(app);
    if (rc != AM_OK) return rc;
    AmCodeSlot *old = &app->code[app->code_active], *slot = &app->code[1U - app->code_active];
    bool valid = old->loaded && ambc != NULL && patch != NULL && measure != NULL && (vp != NULL || vp_len == 0) &&
                 (tape == NULL || am_reload_s_tape_valid(tape->ckpt_len, sizeof(tape->ckpt_amst),
                    tape->ckpt_desc_len, sizeof(tape->ckpt_desc), tape->ev_used, sizeof(tape->ev_buf),
                    tape->turn_count, AM_DEV_TAPE_MAX_TURNS, tape->ev_off, tape->ev_len));
    rc = (int)am_reload_s_admit(valid, app->next_view_epoch, app->committed_code_epoch);
    if (rc != AM_OK) return rc;
    AmEvHdr vh;
    int pair = viewport_plan(app, vp, vp_len, flags, &vh);
    if (pair < 0) return pair;
    slot->loaded = false;
    rc = am_vm_load_slot(app, slot, ambc, len);
    if (rc != AM_OK) {
        slot->loaded = false;
        am_arena_reset(&slot->str_arena);
        return rc;
    }

    am_turn_begin(app, AM_TK_RELOAD);
    AmTurn *t = &app->turn;
    t->staged_code_slot = 1U - app->code_active;
    t->staged_code_epoch = app->committed_code_epoch + 1;
    t->is_reload = true;
    t->pending_async_count = 0; /* effect ids run on */
    if (pair != 0) rc = am_insets_admit(app, &app->ev_recs[0], &app->ev_recs[1]);
    else for (uint32_t i = 0; i < vh.event_count && rc == AM_OK; ++i) rc = am_viewport_admit(app, &app->ev_recs[i]);

    const uint8_t *desc = tape != NULL ? tape->ckpt_desc : old->desc;
    uint32_t desc_len = tape != NULL ? tape->ckpt_desc_len : old->desc_len;
    uint64_t hash = tape != NULL ? tape->ckpt_schema_hash : old->schema_hash;
    const uint8_t *amst = tape != NULL ? tape->ckpt_amst : app->reload_buf;
    uint32_t amst_len = tape != NULL ? tape->ckpt_len : 0;
    bool migrate = slot->is_aot ? slot->aot->fn_migrate != NULL : slot->hdr.entry_migrate != AM_BC_ENTRY_ABSENT;
    int mode = (int)am_reload_s_mode(desc, desc_len, slot->desc, slot->desc_len, hash == slot->schema_hash, flags, migrate);
    if (rc == AM_OK && tape == NULL && mode != AM_RELOAD_MODE_RESET) {
        am_ctx_setup(app, &app->ctx, old);
        rc = am_amst_encode(&app->ctx, app->committed_state, old->desc, old->desc_len,
                            app->reload_buf, app->cfg.reload_amst_bytes, &amst_len);
    }
    AmVal state = AM_NIL;
    if (rc == AM_OK) rc = migrate_state(app, slot, amst, amst_len, hash, mode, &rep->reload, &state);
    if (rc == AM_OK && tape != NULL) rc = replay_turns(app, slot, tape, rep, &state);
    if (rc == AM_OK) {
        t->want_full_reset = am_reload_s_full_reset(flags, app->has_tree, app->force_full_reset, vp_len != 0, mode) != 0;
        rep->reload.was_full_reset = t->want_full_reset;
        rc = am_turn_view_and_pipeline(app, state, true, patch, measure);
    } else am_turn_rollback(app);
    if (rc < 0) {
        am_arena_reset(&slot->str_arena);
        app->ctx.trap = 0;
        am_ctx_setup(app, &app->ctx, old);
    }
    return rc;
}

static int reload_dispatch(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                           uint32_t flags, const AmDevTape *tape, AmPatchEnvelope *patch, AmMeasureEnvelope *measure,
                           AmLiveReloadReport *live, AmTapeReplayReport *replay) {
    AmTapeReplayReport rep = {.failed_turn_idx = -1};
    int rc = am_app_enter(app);
    if (rc == AM_OK) {
        if (patch != NULL) am_memset(patch, 0, sizeof(*patch));
        if (measure != NULL) am_memset(measure, 0, sizeof(*measure));
        rc = reload_turn(app, ambc, len, vp, vp_len, flags, tape, patch, measure, &rep);
        if (rc < 0) rep.reload = (AmLiveReloadReport){0};
        am_app_leave(app);
    }
    if (live != NULL) *live = rep.reload;
    if (replay != NULL) *replay = rep;
    return rc;
}

int am_app_hot_reload(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                      AmPatchEnvelope *patch, AmMeasureEnvelope *measure) {
    return reload_dispatch(app, ambc, len, vp, vp_len, RELOAD_INSETS, NULL, patch, measure, NULL, NULL);
}

int am_app_hot_reload_diff(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                           AmPatchEnvelope *patch, AmMeasureEnvelope *measure) {
    return reload_dispatch(app, ambc, len, vp, vp_len, RELOAD_INSETS | RELOAD_RESET_MISMATCH | AM_RELOAD_FLAG_DIFF,
                           NULL, patch, measure, NULL, NULL);
}

int am_app_hot_reload_live(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *vp, size_t vp_len,
                           uint32_t flags, AmPatchEnvelope *patch, AmMeasureEnvelope *measure, AmLiveReloadReport *report) {
    return reload_dispatch(app, ambc, len, vp, vp_len, RELOAD_INSETS | (flags & ~RELOAD_RESET_MISMATCH),
                           NULL, patch, measure, report, NULL);
}

void am_dev_tape_init(AmDevTape *tape) {
    if (tape != NULL) am_memset(tape, 0, sizeof(*tape));
}

int am_dev_tape_checkpoint(AmDevTape *tape, AmApp *app) {
    if (tape == NULL || app == NULL) return AM_ERR_INVALID;
    int rc = am_app_enter(app);
    if (rc != AM_OK) return rc;
    rc = am_app_guard_turn(app);
    AmCodeSlot *slot = &app->code[app->code_active];
    if (rc == AM_OK && !slot->loaded) rc = AM_ERR_INVALID;
    if (rc == AM_OK && slot->desc_len > sizeof(tape->ckpt_desc)) rc = AM_ERR_STATE_TOO_LARGE;
    if (rc == AM_OK) {
        am_ctx_setup(app, &app->ctx, slot);
        app->ctx.work = AM_MAX_WORK_UNITS;
        rc = am_amst_encode(&app->ctx, app->committed_state, slot->desc, slot->desc_len,
                            tape->ckpt_amst, sizeof(tape->ckpt_amst), &tape->ckpt_len);
        am_arena_reset(&app->frame);
        app->ctx.trap = 0;
        if (rc == AM_OK) {
            tape->ckpt_schema_hash = slot->schema_hash;
            tape->ckpt_desc_len = slot->desc_len;
            am_memcpy(tape->ckpt_desc, slot->desc, slot->desc_len);
            tape->has_ckpt = true;
        }
    }
    am_app_leave(app);
    return rc;
}

int am_dev_tape_record(AmDevTape *tape, const uint8_t *amev, size_t len) {
    if (tape == NULL) return AM_ERR_INVALID;
    return (int)am_reload_s_tape_record(tape->ev_buf, sizeof(tape->ev_buf), amev,
               len > sizeof(tape->ev_buf) ? -1 : (int64_t)len,
               AM_DEV_TAPE_MAX_TURNS, tape->ev_off, tape->ev_len, &tape->turn_count, &tape->ev_used);
}

int am_dev_tape_replay_reload(AmApp *app, const AmDevTape *tape, const uint8_t *ambc, size_t len,
                              uint32_t flags, AmPatchEnvelope *patch, AmMeasureEnvelope *measure, AmTapeReplayReport *report) {
    if (tape == NULL || !tape->has_ckpt) app = NULL;
    return reload_dispatch(app, ambc, len, NULL, 0, flags & ~(RELOAD_INSETS | RELOAD_RESET_MISMATCH),
                           tape, patch, measure, NULL, report);
}

#ifndef __wasm__
_Static_assert(AM_RELOAD_REQ_HDR == 60 && AM_RELOAD_KEY_BYTES == 32 && AM_RELOAD_NONCE_BYTES == 16 &&
               AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES == 80 && AM_ERR_AUTH == -28 && AM_ERR_RELOAD_SEQ == -29,
               "reload handshake wire drift");
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_request(const uint8_t *, int64_t, int64_t, uint64_t *);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_mac_prefix(uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                                                  int64_t, int64_t, int64_t);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_auth(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint64_t *);

void am_reload_auth_init(AmReloadAuth *auth, const uint8_t key[32]) {
    if (auth == NULL || key == NULL) return;
    am_memset(auth, 0, sizeof(*auth));
    am_memcpy(auth->key, key, sizeof(auth->key));
}

void am_reload_challenge(AmReloadAuth *auth, const uint8_t nonce_h[16]) {
    if (auth == NULL || nonce_h == NULL) return;
    am_memcpy(auth->nonce_h, nonce_h, sizeof(auth->nonce_h));
    auth->challenge_open = true;
}

void am_reload_client_mac(const uint8_t key[32], const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                          uint64_t seq, const uint8_t *ambc, uint32_t len, uint8_t mac[32]) {
    uint8_t msg[AM_RELOAD_REQ_HDR + AM_BC_SHA256_BYTES];
    am_reload_s_mac_prefix(msg, sizeof(msg), nonce_h, 16, nonce_c, 16, (int64_t)seq, len, 0);
    am_sha256(ambc, len, msg + AM_RELOAD_REQ_HDR);
    am_hmac_sha256(key, 32, msg, sizeof(msg), mac);
}

void am_reload_host_mac(const uint8_t key[32], const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                        uint64_t seq, int32_t status, uint8_t mac[32]) {
    uint8_t msg[AM_RELOAD_REQ_HDR];
    am_reload_s_mac_prefix(msg, sizeof(msg), nonce_h, 16, nonce_c, 16, (int64_t)seq, status, 1);
    am_hmac_sha256(key, 32, msg, sizeof(msg), mac);
}

int am_reload_check_prebody(const uint8_t *hdr, size_t len, uint32_t *out_len) {
    int64_t n = am_reload_s_request(hdr, len > INT64_MAX ? -1 : (int64_t)len, 0, NULL);
    if (n < 0) return (int)n;
    if (out_len != NULL) *out_len = (uint32_t)n;
    return AM_OK;
}

int am_reload_verify_request(AmReloadAuth *auth, const uint8_t *req, size_t len, const uint8_t **out_ambc,
                             uint32_t *out_len, uint64_t *out_seq, uint8_t out_nonce_c[16]) {
    if (auth == NULL || req == NULL) return AM_ERR_INVALID;
    if (!auth->challenge_open) return AM_ERR_AUTH;
    auth->challenge_open = false;
    uint64_t seq;
    int64_t n = am_reload_s_request(req, len > INT64_MAX ? -1 : (int64_t)len, 1, &seq);
    if (n < 0) return (int)n;
    uint8_t mac[32];
    const uint8_t *ambc = req + AM_RELOAD_REQ_HDR;
    am_reload_client_mac(auth->key, auth->nonce_h, req, seq, ambc, (uint32_t)n, mac);
    int rc = (int)am_reload_s_auth(req, (int64_t)len, mac, sizeof(mac), (int64_t)seq, &auth->last_reload_seq);
    if (rc != AM_OK) return rc;
    if (out_ambc != NULL) *out_ambc = ambc;
    if (out_len != NULL) *out_len = (uint32_t)n;
    if (out_seq != NULL) *out_seq = seq;
    if (out_nonce_c != NULL) am_memcpy(out_nonce_c, req, 16);
    return AM_OK;
}

int am_app_hot_reload_authenticated(AmApp *app, AmReloadAuth *auth, const uint8_t *req, size_t len,
                                    const uint8_t *vp, size_t vp_len, AmPatchEnvelope *patch,
                                    AmMeasureEnvelope *measure, uint8_t host_mac[32]) {
    if (host_mac != NULL) am_memset(host_mac, 0, 32);
    const uint8_t *ambc = NULL;
    uint32_t n = 0;
    uint64_t seq = 0;
    uint8_t nonce[16];
    int rc = am_reload_verify_request(auth, req, len, &ambc, &n, &seq, nonce);
    if (rc != AM_OK) return rc;
    rc = reload_dispatch(app, ambc, n, vp, vp_len, 0, NULL, patch, measure, NULL, NULL);
    if (host_mac != NULL) am_reload_host_mac(auth->key, auth->nonce_h, nonce, seq, rc, host_mac);
    return rc;
}
#endif

#else
/* Release builds carry zero reload symbols. */
typedef int am_reload_release_excluded_t;
#endif
