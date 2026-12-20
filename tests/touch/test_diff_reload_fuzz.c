/*
 * tests/touch/test_diff_reload_fuzz.c -- Unit and fuzz suite for differential
 * hot reload (am_app_hot_reload_diff, am_app_hot_reload_live, am_bc_apply_delta,
 * AmDevTape replay, and am_ios_host_hot_reload_diff/live), plus RELEASE smoke.
 */
#include "test_touch_bc_helper.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"

static const uint8_t DESC_V1_I59[] = { 0, 0, 2 };
#ifndef ALIEN_TOUCH_RELEASE
static const uint8_t DESC_V2_S[] = {
    1, 0, 6, 2, 0, 'S', '2', 2, 0, 1, 0, 'n', 2, 3, 0, 't', 'a', 'g', 3, 8, 0, 0
};
static const uint8_t DESC_V3_S[] = {
    1, 0, 6, 2, 0, 'S', '3', 2, 0, 1, 0, 'n', 2, 3, 0, 'h', 'e', 'x', 3, 8, 0, 0
};
static const uint8_t DESC_THEME2[] = {
    1, 0, 6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0, 2, 0, 'b', 'g', 2, 2, 0, 'f', 'g', 2, 8, 0, 0
};
static const uint8_t DESC_THEME3[] = {
    1, 0, 6, 5, 0, 'T', 'h', 'e', 'm', 'e', 3, 0, 2, 0, 'b', 'g', 2, 2, 0, 'f', 'g', 2,
    6, 0, 'a', 'c', 'c', 'e', 'n', 't', 2, 8, 0, 0
};
static const uint8_t DESC_THEME1[] = {
    1, 0, 6, 5, 0, 'T', 'h', 'e', 'm', 'e', 1, 0, 2, 0, 'b', 'g', 2, 8, 0, 0
};
static const uint8_t DESC_THEME2R[] = {
    1, 0, 6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0, 2, 0, 'f', 'g', 2, 2, 0, 'b', 'g', 2, 8, 0, 0
};
static const uint8_t DESC_THEME_TY[] = {
    1, 0, 6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0, 2, 0, 'b', 'g', 2, 2, 0, 'f', 'g', 3, 8, 0, 0
};
static const uint8_t DESC_WRAP_VEC_THEME2[] = {
    2, 0, 6, 5, 0, 'T', 'h', 'e', 'm', 'e', 2, 0, 2, 0, 'b', 'g', 2, 2, 0, 'f', 'g', 2,
    6, 4, 0, 'W', 'r', 'a', 'p', 1, 0, 5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0, 8, 1, 0
};
static const uint8_t DESC_WRAP_VEC_THEME3[] = {
    2, 0, 6, 5, 0, 'T', 'h', 'e', 'm', 'e', 3, 0, 2, 0, 'b', 'g', 2, 2, 0, 'f', 'g', 2,
    6, 0, 'a', 'c', 'c', 'e', 'n', 't', 2,
    6, 4, 0, 'W', 'r', 'a', 'p', 1, 0, 5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0, 8, 1, 0
};
static const uint8_t DESC_ADT_ST_A[] = {
    1, 0, 7, 2, 0, 'S', 't', 3, 0, 6, 0, 'O', 'n', 'l', 'i', 'n', 'e', 0, 0,
    7, 0, 'O', 'f', 'f', 'l', 'i', 'n', 'e', 0, 0, 4, 0, 'A', 'w', 'a', 'y', 0, 0, 8, 0, 0
};
static const uint8_t DESC_ADT_ST_B[] = {
    1, 0, 7, 2, 0, 'S', 't', 2, 0, 6, 0, 'O', 'n', 'l', 'i', 'n', 'e', 0, 0,
    7, 0, 'O', 'f', 'f', 'l', 'i', 'n', 'e', 0, 0, 8, 0, 0
};
static const uint8_t DESC_REC_V1[] = {
    1, 0, 6, 1, 0, 'S', 2, 0, 5, 0, 'c', 'o', 'u', 'n', 't', 2, 5, 0, 'i', 't', 'e', 'm', 's', 5, 2, 8, 0, 0
};
static const uint8_t DESC_REC_V2[] = {
    2, 0, 7, 4, 0, 'E', 'x', 'p', 'r', 2, 0, 3, 0, 'A', 'd', 'd', 2, 0, 8, 0, 0, 8, 0, 0,
    3, 0, 'L', 'i', 't', 1, 0, 2, 6, 1, 0, 'S', 2, 0, 5, 0, 'c', 'o', 'u', 'n', 't', 2,
    5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0, 8, 1, 0
};
static const uint8_t DESC_MUT_ADT_V2[] = {
    3, 0, 7, 1, 0, 'A', 2, 0, 2, 0, 'A', '1', 1, 0, 8, 1, 0, 2, 0, 'A', '2', 1, 0, 2,
    7, 1, 0, 'B', 1, 0, 2, 0, 'B', '1', 1, 0, 8, 0, 0,
    6, 1, 0, 'S', 2, 0, 5, 0, 'c', 'o', 'u', 'n', 't', 2, 5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0, 8, 2, 0
};
static const uint8_t DESC_MUT_ADT_WIDE_V2[] = {
    3, 0, 7, 1, 0, 'A', 2, 0, 2, 0, 'A', '1', 1, 0, 8, 1, 0, 2, 0, 'A', '2', 2, 0, 2, 2,
    7, 1, 0, 'B', 1, 0, 2, 0, 'B', '1', 1, 0, 8, 0, 0,
    6, 1, 0, 'S', 2, 0, 5, 0, 'c', 'o', 'u', 'n', 't', 2, 5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0, 8, 2, 0
};
static const uint8_t DESC_ADT_STRUCT_V2[] = {
    3, 0, 7, 4, 0, 'N', 'o', 'd', 'e', 2, 0, 6, 0, 'B', 'r', 'a', 'n', 'c', 'h', 1, 0, 8, 1, 0,
    4, 0, 'L', 'e', 'a', 'f', 2, 0, 2, 2,
    6, 5, 0, 'C', 'h', 'i', 'l', 'd', 2, 0, 4, 0, 'n', 'o', 'd', 'e', 8, 0, 0, 1, 0, 'w', 2,
    6, 1, 0, 'S', 2, 0, 5, 0, 'c', 'o', 'u', 'n', 't', 2, 5, 0, 'i', 't', 'e', 'm', 's', 5, 8, 0, 0, 8, 2, 0
};
#endif

typedef struct {
    uint16_t flags;
    uint32_t view_epoch, frame_seq, op_count, creates, destroys, set_props;
} PatchSummary;

static size_t build_ammr(const AmMeasureEnvelope *me, uint8_t *out, size_t cap) {
    REQUIRE(me->ammq_len >= AM_AMMQ_HDR_SIZE);
    uint32_t count = am_rd_u32(me->ammq_bytes + 20);
    size_t need = AM_AMMR_HDR_SIZE + 12U * (size_t)count;
    REQUIRE(need <= cap);
    memset(out, 0, AM_AMMR_HDR_SIZE);
    am_wr_u32(out, AM_MAGIC_AMMR); am_wr_u16(out + 4, 1); am_wr_u16(out + 6, me->round);
    am_wr_u64(out + 8, me->pending_token); am_wr_u32(out + 16, me->measure_env_gen);
    am_wr_u32(out + 20, count);
    size_t p = AM_AMMQ_HDR_SIZE;
    for (uint32_t i = 0; i < count; ++i) {
        uint32_t rid = am_rd_u32(me->ammq_bytes + p);
        uint16_t tl = am_rd_u16(me->ammq_bytes + p + 18);
        p += 20U + (size_t)tl;
        uint8_t *dst = out + AM_AMMR_HDR_SIZE + 12U * (size_t)i;
        am_wr_u32(dst, rid);
        am_wr_i32(dst + 4, (int32_t)((uint32_t)tl * 16U + 64U));
        am_wr_i32(dst + 8, 256);
    }
    return need;
}

static void inspect_patch(const AmPatchEnvelope *pe, PatchSummary *out) {
    memset(out, 0, sizeof(*out));
    REQUIRE(pe->patch_bytes != NULL && pe->patch_len >= AM_AMBP_HDR_SIZE);
    REQUIRE(am_ambp_parse_header(pe->patch_bytes, pe->patch_len, &out->flags,
                                 &out->view_epoch, &out->frame_seq, &out->op_count) == AM_OK);
    size_t pos = AM_AMBP_HDR_SIZE;
    for (uint32_t i = 0; i < out->op_count; ++i) {
        AmBpOp op;
        REQUIRE(am_ambp_next_op(pe->patch_bytes, pe->patch_len, &pos, &op) == AM_OK);
        if (op.op == AM_BP_CREATE) out->creates++;
        else if (op.op == AM_BP_DESTROY) out->destroys++;
        else if (op.op == AM_BP_SET_PROP_I32 || op.op == AM_BP_SET_PROP_STR) out->set_props++;
    }
    REQUIRE(pos == pe->patch_len);
}

static int drive_measures(AmApp *app, int rc, AmPatchEnvelope *pe, AmMeasureEnvelope *me) {
    uint8_t ammr[4096];
    for (int rounds = 0; rc == AM_STATUS_MEASURE_PENDING && rounds < 8; ++rounds) {
        size_t ml = build_ammr(me, ammr, sizeof(ammr));
        rc = am_app_provide_measures(app, me->pending_token, ammr, ml, pe, me);
    }
    return rc;
}

static int step_and_commit(AmApp *app, const Ev *ev, PatchSummary *opt_sum) {
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    int rc = drive_measures(app, am_app_step(app, ev->buf, ev->len, &pe, &me), &pe, &me);
    if (rc != AM_STATUS_PATCH_PENDING) return rc;
    if (opt_sum != NULL) inspect_patch(&pe, opt_sum);
    return am_app_commit(app, pe.pending_token);
}

static void mount_viewport(AmApp *app) {
    Ev ev; ev_begin(&ev, 0, 0, 0); ev_viewport(&ev, 16, 6240, 13440, 1);
    REQUIRE(step_and_commit(app, &ev, NULL) == AM_OK);
}

static int tap_button(AmApp *app, int64_t key, uint32_t handler_id) {
    const AmTNode *btn = find_node(app, AM_VIEW_BUTTON, key);
    REQUIRE(btn != NULL);
    Ev ev; ev_sync(&ev, app, 0);
    ev_ui(&ev, AM_EV_TAP, btn->node_id, handler_id, 0, 0, am_app_committed_view_epoch(app));
    return step_and_commit(app, &ev, NULL);
}

static uint8_t *build_v1_theme(size_t *out_len, int32_t bg_rgba, int32_t card_rgba,
                               int32_t fg_rgba, int32_t accent_rgba, const char *label,
                               bool emit_log_effect, uint32_t cap_mask) {
    Bc *b = bc_new(); b->cap_mask = cap_mask; bc_desc(b, DESC_V1_I59, sizeof(DESC_V1_I59));
    BFn *f = bc_fn(b, 0, 2, &b->e_init); ld(b, f, 0, 0); ret(f, 0);

    BFn *u = bc_fn(b, 2, 16, &b->e_update);
    sget(u, 2, 1, 1); ld(b, u, 3, 1); op3(u, AM_OP_CMP_EQ, 4, 2, 3);
    uint32_t j_other = jif(u, 4);
    ld(b, u, 5, 1); op3(u, AM_OP_ADD, 6, 0, 5);
    if (emit_log_effect) {
        ld(b, u, 8, AM_EFF_LOG); lds(b, u, 9, "tap");
        prim(u, 10, 8, AM_PRIM_MAKE_EFFECT); mkvec(u, 7, 10, 1);
    } else nil(u, 7);
    cons(u, 11, 6); ret(u, 11);
    here(u, j_other); mov(u, 6, 0); nil(u, 7); cons(u, 11, 6); ret(u, 11);

    BFn *v = bc_fn(b, 1, 48, &b->e_view);
    pair_ii(b, v, 20, 22, AM_PROP_BG_RGBA, card_rgba); mkvec(v, 12, 20, 1);
    ld(b, v, 10, AM_VIEW_BOX); ld(b, v, 11, 101); vnode(v, 30, 10, 3);
    pair_is(b, v, 20, 24, AM_PROP_TEXT, label); pair_ii(b, v, 21, 24, AM_PROP_FG_RGBA, fg_rgba);
    mkvec(v, 12, 20, 2); ld(b, v, 10, AM_VIEW_TEXT); ld(b, v, 11, 102); vnode(v, 31, 10, 3);
    pair_ii(b, v, 20, 24, AM_PROP_BG_RGBA, accent_rgba); mkvec(v, 12, 20, 1);
    pair_ii(b, v, 21, 24, AM_EV_TAP, 1); mkvec(v, 13, 21, 1);
    ld(b, v, 10, AM_VIEW_BUTTON); ld(b, v, 11, 103); vnode(v, 32, 10, 4);
    mkvec(v, 14, 30, 3); pair_ii(b, v, 20, 24, AM_PROP_BG_RGBA, bg_rgba); mkvec(v, 12, 20, 1);
    nil(v, 13); ld(b, v, 10, AM_VIEW_VSTACK); ld(b, v, 11, 100); vnode(v, 35, 10, 5); ret(v, 35);

    uint8_t *out = bc_build(b, out_len); bc_free(b); return out;
}

#ifndef ALIEN_TOUCH_RELEASE

static void emit_trap_body(Bc *b, BFn *f, int mode, int64_t bad_ret) {
    if (mode == 1) { ld(b, f, 2, 1); ld(b, f, 3, 0); op3(f, AM_OP_DIV, 4, 2, 3); ret(f, 4); }
    else if (mode == 2) { ld(b, f, 0, 0); E(f, am_bc_enc_ad_s16(AM_OP_JMP, 0, -1)); ret(f, 0); }
    else { ld(b, f, 2, bad_ret); ret(f, 2); }
}

static uint8_t *build_v2_schema(size_t *out_len, int64_t init_n, const char *init_tag,
                                int32_t bg_rgba, const char *label, int init_trap_mode) {
    Bc *b = bc_new(); bc_desc(b, DESC_V2_S, sizeof(DESC_V2_S));
    int64_t tag_s2 = (int64_t)am_struct_tag(1, 0);
    BFn *f = bc_fn(b, 0, 8, &b->e_init);
    if (init_trap_mode != 0) emit_trap_body(b, f, init_trap_mode, 999);
    else { ld(b, f, 1, tag_s2); ld(b, f, 2, init_n); lds(b, f, 3, init_tag); E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2)); ret(f, 0); }

    BFn *u = bc_fn(b, 2, 16, &b->e_update);
    sget(u, 2, 1, 1); ld(b, u, 3, 1); op3(u, AM_OP_CMP_EQ, 4, 2, 3);
    uint32_t j_other = jif(u, 4);
    sget(u, 6, 0, 0); ld(b, u, 7, 1); op3(u, AM_OP_ADD, 9, 6, 7);
    sget(u, 10, 0, 1); ld(b, u, 8, tag_s2); E(u, ABC(AM_OP_MAKE_STRUCT, 5, 8, 2));
    nil(u, 6); cons(u, 11, 5); ret(u, 11);
    here(u, j_other); mov(u, 5, 0); nil(u, 6); cons(u, 11, 5); ret(u, 11);

    BFn *v = bc_fn(b, 1, 40, &b->e_view);
    pair_is(b, v, 20, 24, AM_PROP_TEXT, label); mkvec(v, 12, 20, 1);
    ld(b, v, 10, AM_VIEW_TEXT); ld(b, v, 11, 201); vnode(v, 30, 10, 3);
    pair_ii(b, v, 20, 24, AM_EV_TAP, 1); mkvec(v, 13, 20, 1);
    ld(b, v, 10, AM_VIEW_BUTTON); ld(b, v, 11, 202); nil(v, 12); vnode(v, 31, 10, 4);
    mkvec(v, 14, 30, 2); pair_ii(b, v, 20, 24, AM_PROP_BG_RGBA, bg_rgba); mkvec(v, 12, 20, 1);
    nil(v, 13); ld(b, v, 10, AM_VIEW_VSTACK); ld(b, v, 11, 200); vnode(v, 35, 10, 5); ret(v, 35);

    uint8_t *out = bc_build(b, out_len); bc_free(b); return out;
}

static uint8_t *build_v3_migrating(size_t *out_len, int migrate_mode) {
    Bc *b = bc_new(); bc_desc(b, DESC_V3_S, sizeof(DESC_V3_S));
    int64_t tag_s3 = (int64_t)am_struct_tag(1, 0);
    BFn *f = bc_fn(b, 0, 8, &b->e_init);
    ld(b, f, 1, tag_s3); ld(b, f, 2, 0); lds(b, f, 3, "init"); E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2)); ret(f, 0);
    emit_update_identity(bc_fn(b, 2, 16, &b->e_update));
    BFn *v = bc_fn(b, 1, 32, &b->e_view);
    ld(b, v, 10, AM_VIEW_BOX); ld(b, v, 11, 300); nil(v, 12);
    pair_ii(b, v, 14, 16, AM_EV_TAP, 1); mkvec(v, 13, 14, 1); vnode(v, 15, 10, 4); ret(v, 15);
    BFn *m = bc_fn(b, 2, 16, &b->e_migrate);
    if (migrate_mode != 0) emit_trap_body(b, m, migrate_mode, 777);
    else {
        sget(m, 2, 0, 1); ld(b, m, 3, 0); op3(m, AM_OP_VEC_GET, 4, 2, 3);
        prim(m, 5, 4, AM_PRIM_CDR); sget(m, 6, 5, 0); ld(b, m, 7, 10);
        op3(m, AM_OP_MUL, 9, 6, 7); ld(b, m, 8, tag_s3); mov(m, 10, 1);
        E(m, ABC(AM_OP_MAKE_STRUCT, 11, 8, 2)); ret(m, 11);
    }
    uint8_t *out = bc_build(b, out_len); bc_free(b); return out;
}

static uint8_t *build_v1_trap_view(size_t *out_len, int trap_kind) {
    Bc *b = bc_new(); bc_desc(b, DESC_V1_I59, sizeof(DESC_V1_I59));
    BFn *f = bc_fn(b, 0, 2, &b->e_init); ld(b, f, 0, 0); ret(f, 0);
    emit_update_identity(bc_fn(b, 2, 8, &b->e_update));
    BFn *v = bc_fn(b, 1, 64, &b->e_view);
    if (trap_kind == 1) { ld(b, v, 1, 7); ld(b, v, 2, 0); op3(v, AM_OP_DIV, 3, 1, 2); ret(v, 3); }
    else if (trap_kind == 2) { E(v, am_bc_enc_ad_s16(AM_OP_JMP, 0, -1)); ret(v, 0); }
    else if (trap_kind == 3) { E(v, am_bc_enc_call(AM_OP_CALL, 1, 0, b->e_view)); op3(v, AM_OP_ADD, 2, 1, 0); ret(v, 2); }
    else if (trap_kind == 4) { ld(b, v, 1, AM_I_MOB_MAX); ld(b, v, 2, 1); op3(v, AM_OP_ADD, 3, 1, 2); ret(v, 3); }
    else if (trap_kind == 5) { ld(b, v, 1, 12345); ret(v, 1); }
    else if (trap_kind == 6) {
        ld(b, v, 10, AM_VIEW_BOX); ld(b, v, 11, 42); vnode(v, 20, 10, 2); vnode(v, 21, 10, 2);
        mkvec(v, 14, 20, 2); ld(b, v, 10, AM_VIEW_VSTACK); ld(b, v, 11, 100);
        nil(v, 12); nil(v, 13); vnode(v, 25, 10, 5); ret(v, 25);
    } else {
        static const int64_t ls[17] = { -1, 3200, 0, AM_Q4_COORD_MAX, 0, AM_Q4_COORD_MAX, 0, 0, 0, 0, 0, 0, 1, -1, AM_ALIGN_STRETCH, 0, 255 };
        pair_is(b, v, 20, 24, AM_PROP_TEXT, "needs-measure-unique-99"); mkvec(v, 12, 20, 1);
        ld(b, v, 10, AM_VIEW_TEXT); ld(b, v, 11, 701); vnode(v, 30, 10, 3);
        style(b, v, 15, 40, ls, -1);
        static const int64_t lc[7] = { 1, 5, 640, 1, 2, 0, 0 };
        for (uint32_t k = 0; k < 7U; ++k) ld(b, v, (uint8_t)(40U + k), lc[k]);
        mkvec(v, 16, 40, 7); ld(b, v, 10, AM_VIEW_LAZY_LIST); ld(b, v, 11, 702);
        nil(v, 12); nil(v, 13); nil(v, 14); vnode(v, 31, 10, 7);
        mkvec(v, 14, 30, 2); ld(b, v, 10, AM_VIEW_VSTACK); ld(b, v, 11, 100);
        nil(v, 12); nil(v, 13); vnode(v, 35, 10, 5); ret(v, 35);
        BFn *rr = bc_fn(b, 3, 8, &b->e_row);
        ld(b, rr, 3, 1); ld(b, rr, 4, 0); op3(rr, AM_OP_DIV, 5, 3, 4); ret(rr, 5);
    }
    uint8_t *out = bc_build(b, out_len); bc_free(b); return out;
}

typedef struct {
    uint32_t code_active, state_active, tree_active, code_epoch, view_epoch, frame_seq;
    size_t old_used;
    AmVal committed_state;
    uint32_t tree_front_len, tree_pool_used;
    uint8_t *tree_front, *tree_pool;
} AppSnapshot;

static void snap_take(AmApp *app, AppSnapshot *s) {
    memset(s, 0, sizeof(*s));
    s->code_active = app->code_active; s->state_active = app->state_active;
    s->tree_active = app->tree_active; s->code_epoch = app->committed_code_epoch;
    s->view_epoch = app->committed_view_epoch; s->frame_seq = app->committed_frame_seq;
    s->old_used = app->old_gen[app->old_active].used; s->committed_state = app->committed_state;
    uint8_t *tb = app->tree_buf[app->tree_active];
    const AmTreeHdr *h = am_tree_hdr(tb);
    s->tree_front_len = (uint32_t)sizeof(AmTreeHdr) + h->node_count * (uint32_t)sizeof(AmTNode);
    s->tree_pool_used = h->back_bytes;
    s->tree_front = (uint8_t *)malloc(s->tree_front_len); REQUIRE(s->tree_front != NULL);
    memcpy(s->tree_front, tb, s->tree_front_len);
    if (s->tree_pool_used != 0U) {
        s->tree_pool = (uint8_t *)malloc(s->tree_pool_used); REQUIRE(s->tree_pool != NULL);
        memcpy(s->tree_pool, tb + (h->cap - h->back_bytes), s->tree_pool_used);
    }
}

static void snap_assert_unchanged(AmApp *app, const AppSnapshot *s) {
    CHECK_EQ(app->turn_state, AM_TURN_IDLE);
    CHECK_EQ(app->code_active, s->code_active); CHECK_EQ(app->state_active, s->state_active);
    CHECK_EQ(app->tree_active, s->tree_active); CHECK_EQ(app->committed_code_epoch, s->code_epoch);
    CHECK_EQ(app->committed_view_epoch, s->view_epoch); CHECK_EQ(app->committed_frame_seq, s->frame_seq);
    CHECK_EQ(app->old_gen[app->old_active].used, s->old_used);
    CHECK_EQ(app->committed_state, s->committed_state);
    CHECK(!app->code[1U - app->code_active].loaded); CHECK_EQ(app->ctx.trap, 0);
    uint8_t *tb = app->tree_buf[app->tree_active];
    const AmTreeHdr *h = am_tree_hdr(tb);
    uint32_t fl = (uint32_t)sizeof(AmTreeHdr) + h->node_count * (uint32_t)sizeof(AmTNode);
    CHECK_EQ(fl, s->tree_front_len); CHECK_EQ(h->back_bytes, s->tree_pool_used);
    if (fl == s->tree_front_len) CHECK(memcmp(tb, s->tree_front, fl) == 0);
    if (h->back_bytes == s->tree_pool_used && h->back_bytes != 0U)
        CHECK(memcmp(tb + (h->cap - h->back_bytes), s->tree_pool, h->back_bytes) == 0);
}

static void snap_free(AppSnapshot *s) { free(s->tree_front); free(s->tree_pool); memset(s, 0, sizeof(*s)); }

static int diff_reload_run(AmApp *app, const uint8_t *bc, size_t bl, const uint8_t *vp, size_t vl,
                           AmPatchEnvelope *pe, PatchSummary *sum) {
    AmMeasureEnvelope me;
    int rc = drive_measures(app, am_app_hot_reload_diff(app, bc, bl, vp, vl, pe, &me), pe, &me);
    if (rc == AM_STATUS_PATCH_PENDING && sum != NULL) inspect_patch(pe, sum);
    return rc;
}

static void test_diff_state_and_minimal_patch(void) {
    size_t l_light, l_dark;
    uint8_t *light = build_v1_theme(&l_light, (int32_t)0xFFFFFFF0U, (int32_t)0xF0F0F0FFU,
                                    (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "Light Mode", false, 0);
    uint8_t *dark  = build_v1_theme(&l_dark,  (int32_t)0x0D1117FFU, (int32_t)0x161B22FFU,
                                    (int32_t)0xF0F6FCFFU, (int32_t)0x58A6FFFFU, "Dark Mode", false, 0);
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, light, l_light) == AM_OK);
    mount_viewport(app);
    for (int i = 0; i < 7; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 7);

    uint32_t ve = am_app_committed_view_epoch(app), seq = am_app_committed_frame_seq(app), ce = am_app_committed_code_epoch(app);
    AmPatchEnvelope pe; PatchSummary sum;
    CHECK_EQ(diff_reload_run(app, dark, l_dark, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK_EQ(sum.flags, 0); CHECK_EQ(sum.view_epoch, ve); CHECK_EQ(sum.frame_seq, seq + 1U);
    CHECK_EQ(pe.code_epoch, ce + 1U); CHECK_EQ(sum.creates, 0); CHECK_EQ(sum.destroys, 0); CHECK(sum.set_props >= 4U);

    AppSnapshot snap; snap_take(app, &snap);
    REQUIRE(am_app_abort(app, pe.pending_token, AM_ABORT_VALIDATION) == AM_OK);
    snap_assert_unchanged(app, &snap); snap_free(&snap);

    CHECK_EQ(diff_reload_run(app, dark, l_dark, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK_EQ(sum.flags, 0); CHECK_EQ(sum.creates, 0); CHECK_EQ(sum.destroys, 0);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK_EQ(am_app_committed_view_epoch(app), ve); CHECK_EQ(am_app_committed_frame_seq(app), seq + 1U);
    CHECK_EQ(am_app_committed_code_epoch(app), ce + 1U); CHECK_EQ(am_val_to_i59(app->committed_state), 7);

    REQUIRE(tap_button(app, 103, 1) == AM_OK); CHECK_EQ(am_val_to_i59(app->committed_state), 8);

    CHECK_EQ(diff_reload_run(app, light, l_light, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    REQUIRE(am_app_abort(app, pe.pending_token, AM_ABORT_HOST_RESET) == AM_OK); CHECK(app->force_full_reset);
    CHECK_EQ(diff_reload_run(app, light, l_light, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U); CHECK_EQ(sum.frame_seq, 1U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK(!app->force_full_reset); CHECK_EQ(am_val_to_i59(app->committed_state), 8);

    CHECK_EQ(diff_reload_run(app, dark, l_dark, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK_EQ(sum.flags, 0); CHECK_EQ(sum.creates, 0); CHECK_EQ(sum.destroys, 0);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 8);

    am_app_destroy(app); free(light); free(dark);
    puts("[PASS] Suite 1: differential hot reload state preservation + minimal AMBP diff");
}

static void fuzz_corrupted_ambc(AmApp *app, const uint8_t *good, size_t l_good, const AppSnapshot *snap) {
    uint64_t rng = UINT64_C(0xD1FF00C0DE5AFE01);
    uint8_t *mut = (uint8_t *)malloc(l_good + 64U); REQUIRE(mut != NULL);
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    for (uint32_t iter = 0; iter < 256U; ++iter) {
        size_t mlen = l_good; memcpy(mut, good, l_good);
        uint32_t mode = iter % 6U;
        if (mode == 0U) {
            size_t pos = (size_t)rand_u32(&rng, (uint32_t)l_good);
            uint8_t mask = (uint8_t)(1U << rand_u32(&rng, 8U));
            mut[pos] ^= mask;
        }
        else if (mode == 1U) mlen = rand_u32(&rng, (uint32_t)l_good);
        else if (mode == 2U) {
            mut[48U + rand_u32(&rng, (uint32_t)(l_good - 80U))] ^= (uint8_t)(0xFFU - (iter & 0x7FU));
            bc_rehash(mut, l_good);
        } else if (mode == 3U) { mut[rand_u32(&rng, 8U)] ^= 0x5AU; bc_rehash(mut, l_good); }
        else if (mode == 4U) { mlen = l_good + 1U + rand_u32(&rng, 32U); memset(mut + l_good, 0xAA, mlen - l_good); }
        else { mlen = 1U + rand_u32(&rng, (uint32_t)l_good); for (size_t k = 0; k < mlen; ++k) mut[k] = (uint8_t)xorshift64(&rng); }
        int rc = am_app_hot_reload_diff(app, mut, mlen, NULL, 0, &pe, &me);
        if (rc > 0) REQUIRE(am_app_abort(app, rc == AM_STATUS_PATCH_PENDING ? pe.pending_token : me.pending_token, AM_ABORT_VALIDATION) == AM_OK);
        else CHECK(rc < 0);
        snap_assert_unchanged(app, snap);
    }
    free(mut);
}

static void test_failed_verify_and_trap_rollback(void) {
    size_t l_good, l_cap;
    uint8_t *good = build_v1_theme(&l_good, (int32_t)0xFFFFFFF0U, (int32_t)0xEEEEEEFFU,
                                   (int32_t)0x111111FFU, (int32_t)0x2266FFFFU, "Good", false, 0);
    uint8_t *cap_mod = build_v1_theme(&l_cap, (int32_t)0x111111FFU, (int32_t)0x222222FFU,
                                      (int32_t)0xFFFFFFFFU, (int32_t)0x4488FFFFU, "CapDenied", true, AM_CAP_LOG);
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, good, l_good) == AM_OK);
    mount_viewport(app);
    for (int i = 0; i < 5; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 5);

    AppSnapshot snap; snap_take(app, &snap);
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    CHECK_EQ(am_app_hot_reload_diff(NULL, good, l_good, NULL, 0, &pe, &me), AM_ERR_INVALID);
    CHECK_EQ(am_app_hot_reload_diff(app, NULL, l_good, NULL, 0, &pe, &me), AM_ERR_INVALID);
    CHECK_EQ(am_app_hot_reload_diff(app, good, l_good, NULL, 8, &pe, &me), AM_ERR_INVALID);
    CHECK_EQ(am_app_hot_reload_diff(app, good, 0, NULL, 0, &pe, &me), AM_ERR_VERIFY);
    CHECK_EQ(am_app_hot_reload_diff(app, good, AM_AMBC_HDR_SIZE, NULL, 0, &pe, &me), AM_ERR_VERIFY);
    CHECK_EQ(am_app_hot_reload_diff(app, cap_mod, l_cap, NULL, 0, &pe, &me), AM_ERR_CAP_DENIED);
    snap_assert_unchanged(app, &snap);

    fuzz_corrupted_ambc(app, good, l_good, &snap);

    static const int vt_exp[6] = { AM_ERR_DIV_ZERO, AM_ERR_FUEL, AM_ERR_STACK, AM_ERR_OVERFLOW, AM_ERR_INVALID, AM_ERR_DUP_KEY };
    for (int i = 0; i < 6; ++i) {
        size_t tl = 0; uint8_t *tb = build_v1_trap_view(&tl, i + 1);
        CHECK_EQ(am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me), vt_exp[i]);
        snap_assert_unchanged(app, &snap); free(tb);
    }

    size_t tl7 = 0; uint8_t *tb7 = build_v1_trap_view(&tl7, 7);
    CHECK_EQ(am_app_hot_reload_diff(app, tb7, tl7, NULL, 0, &pe, &me), AM_STATUS_MEASURE_PENDING);
    AmPatchEnvelope pe2; AmMeasureEnvelope me2;
    CHECK_EQ(am_app_hot_reload_diff(app, good, l_good, NULL, 0, &pe2, &me2), AM_ERR_PENDING);
    REQUIRE(am_app_abort(app, me.pending_token, AM_ABORT_VALIDATION) == AM_OK);
    snap_assert_unchanged(app, &snap);
    int rc = am_app_hot_reload_diff(app, tb7, tl7, NULL, 0, &pe, &me);
    CHECK_EQ(rc, AM_STATUS_MEASURE_PENDING);
    CHECK_EQ(drive_measures(app, rc, &pe, &me), AM_ERR_DIV_ZERO);
    CHECK_EQ(app->turn_state, AM_TURN_IDLE); CHECK_EQ(app->code_active, snap.code_active);
    CHECK_EQ(app->committed_code_epoch, snap.code_epoch); CHECK_EQ(app->committed_view_epoch, snap.view_epoch);
    CHECK_EQ(app->committed_frame_seq, snap.frame_seq); CHECK_EQ(app->committed_state, snap.committed_state);
    CHECK(!app->code[1U - app->code_active].loaded); free(tb7);

    static const int im_exp[3] = { AM_ERR_DIV_ZERO, AM_ERR_FUEL, AM_ERR_SCHEMA_MISMATCH };
    for (int i = 0; i < 3; ++i) {
        size_t tl = 0;
        uint8_t *tb = build_v2_schema(&tl, 0, "bad", (int32_t)0x112233FFU, "BadInit", i + 1);
        CHECK_EQ(am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me), im_exp[i]);
        snap_assert_unchanged(app, &snap); free(tb);
        tb = build_v3_migrating(&tl, i + 1);
        CHECK_EQ(am_app_hot_reload_diff(app, tb, tl, NULL, 0, &pe, &me), im_exp[i]);
        snap_assert_unchanged(app, &snap); free(tb);
    }

    REQUIRE(tap_button(app, 103, 1) == AM_OK); CHECK_EQ(am_val_to_i59(app->committed_state), 6);
    snap_free(&snap); am_app_destroy(app);

    AmApp *app_eff = am_app_create(AM_CAP_LOG); REQUIRE(app_eff != NULL);
    REQUIRE(am_app_load_bytecode(app_eff, cap_mod, l_cap) == AM_OK);
    mount_viewport(app_eff); REQUIRE(tap_button(app_eff, 103, 1) == AM_OK); CHECK(app_eff->unacked_effects);
    CHECK_EQ(am_app_hot_reload_diff(app_eff, good, l_good, NULL, 0, &pe, &me), AM_ERR_EFFECTS_PENDING);
    REQUIRE(am_app_ack_effects(app_eff) == AM_OK);
    CHECK_EQ(diff_reload_run(app_eff, good, l_good, NULL, 0, &pe, NULL), AM_STATUS_PATCH_PENDING);
    REQUIRE(am_app_commit(app_eff, pe.pending_token) == AM_OK);
    CHECK_EQ(am_val_to_i59(app_eff->committed_state), 1);
    am_app_destroy(app_eff); free(good); free(cap_mod);
    puts("[PASS] Suite 2: failed verification + runtime trap atomic rollback (270+ cases)");
}

static void check_struct_i59_str(AmApp *app, int64_t want_n, const char *want_s, bool check_evac) {
    AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
    REQUIRE(so != NULL);
    CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), want_n);
    if (want_s != NULL) {
        const uint8_t *ts = NULL; uint32_t tl = 0; size_t wl = strlen(want_s);
        CHECK(am_val_get_str(&app->ctx, am_struct_fields(so)[1], &ts, &tl));
        CHECK(tl == wl && memcmp(ts, want_s, wl) == 0);
        if (check_evac) CHECK(am_arena_contains(&app->nursery[app->state_active], ts, 1) ||
                              am_arena_contains(&app->old_gen[app->old_active], ts, 1));
    }
}

static void test_schema_change_reset_fallback(void) {
    size_t l_v1, l_v2l, l_v2d, l_v3;
    uint8_t *v1  = build_v1_theme(&l_v1, (int32_t)0xFFFFFFF0U, (int32_t)0xEEEEEEFFU, (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "V1", false, 0);
    uint8_t *v2l = build_v2_schema(&l_v2l, 42, "reset-v2", (int32_t)0xFFFFFFF0U, "V2 Light", 0);
    uint8_t *v2d = build_v2_schema(&l_v2d, 99, "unused",   (int32_t)0x101418FFU, "V2 Dark",  0);
    uint8_t *v3  = build_v3_migrating(&l_v3, 0);
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, v1, l_v1) == AM_OK);
    mount_viewport(app);
    for (int i = 0; i < 13; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 13);

    AmPatchEnvelope pe; AmMeasureEnvelope me; PatchSummary sum;
    AppSnapshot snap; snap_take(app, &snap);
    CHECK_EQ(am_app_hot_reload(app, v2l, l_v2l, NULL, 0, &pe, &me), AM_ERR_SCHEMA_MISMATCH);
    snap_assert_unchanged(app, &snap); snap_free(&snap);

    uint32_t ve = am_app_committed_view_epoch(app), ce = am_app_committed_code_epoch(app);
    CHECK_EQ(diff_reload_run(app, v2l, l_v2l, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U); CHECK(sum.view_epoch > ve);
    CHECK_EQ(sum.frame_seq, 1U); CHECK_EQ(pe.code_epoch, ce + 1U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    check_struct_i59_str(app, 42, "reset-v2", true);

    REQUIRE(tap_button(app, 202, 1) == AM_OK);
    check_struct_i59_str(app, 43, NULL, false);

    uint32_t ve2 = am_app_committed_view_epoch(app), seq2 = am_app_committed_frame_seq(app);
    CHECK_EQ(diff_reload_run(app, v2d, l_v2d, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK_EQ(sum.flags, 0); CHECK_EQ(sum.view_epoch, ve2); CHECK_EQ(sum.frame_seq, seq2 + 1U);
    CHECK_EQ(sum.creates, 0); CHECK_EQ(sum.destroys, 0);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    check_struct_i59_str(app, 43, "reset-v2", false);

    uint64_t v2_hash = app->code[app->code_active].schema_hash;
    char want_hex[17]; snprintf(want_hex, sizeof(want_hex), "%016llx", (unsigned long long)v2_hash);
    CHECK_EQ(diff_reload_run(app, v3, l_v3, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    check_struct_i59_str(app, 430, want_hex, false);

    CHECK_EQ(diff_reload_run(app, v1, l_v1, NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
    CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 0);

    am_app_destroy(app); free(v1); free(v2l); free(v2d); free(v3);
    puts("[PASS] Suite 3: schema-change reset-state fallback + migrate() + strict reload parity");
}

static void fuzz_core_profile(uint32_t profile, uint64_t *rng, const uint8_t *mods[7], const size_t lens[7]) {
    AmApp *app = am_app_create_with_config_profile(profile, 0, &AM_SLAB_COMPACT); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, mods[0], lens[0]) == AM_OK);
    mount_viewport(app);
    int schema = 1; int64_t expected_n = 0;
    AmPatchEnvelope pe; AmMeasureEnvelope me; PatchSummary sum;

    for (uint32_t step = 0; step < 80U; ++step) {
        uint32_t action = rand_u32(rng, 10U);
        if (action <= 2U && schema != 3) {
            REQUIRE(tap_button(app, schema == 1 ? 103 : 202, 1) == AM_OK); expected_n += 1;
        } else if (action <= 5U && schema != 3) {
            int mi = (schema == 1 ? 0 : 2) + ((step & 1U) != 0U ? 1 : 0);
            uint32_t ve = am_app_committed_view_epoch(app);
            CHECK_EQ(diff_reload_run(app, mods[mi], lens[mi], NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
            CHECK_EQ(sum.flags, 0); CHECK_EQ(sum.view_epoch, ve); CHECK_EQ(sum.creates, 0); CHECK_EQ(sum.destroys, 0);
            REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        } else if (action == 6U) {
            int mi = schema == 1 ? 2 : (schema == 2 ? 4 : 0);
            CHECK_EQ(diff_reload_run(app, mods[mi], lens[mi], NULL, 0, &pe, &sum), AM_STATUS_PATCH_PENDING);
            CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
            REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
            if (schema == 1) { schema = 2; expected_n = 10; }
            else if (schema == 2) { schema = 3; expected_n *= 10; }
            else { schema = 1; expected_n = 0; }
        } else if (action == 7U || action == 8U) {
            AppSnapshot snap; snap_take(app, &snap);
            if (action == 7U) {
                int mi = schema == 2 ? 5 : 6;
                CHECK_EQ(am_app_hot_reload_diff(app, mods[mi], lens[mi], NULL, 0, &pe, &me), AM_ERR_DIV_ZERO);
            } else {
                uint8_t bad[128]; size_t bl = 16U + rand_u32(rng, 96U);
                for (size_t k = 0; k < bl; ++k) bad[k] = (uint8_t)xorshift64(rng);
                CHECK(am_app_hot_reload_diff(app, bad, bl, NULL, 0, &pe, &me) < 0);
            }
            snap_assert_unchanged(app, &snap); snap_free(&snap);
        } else if (schema != 3) {
            int mi = schema == 1 ? 0 : 2;
            Ev vp; ev_begin(&vp, 0, 0, 0); ev_viewport(&vp, 16, 6240, 13440, app->committed_measure_env_gen + 1U);
            CHECK_EQ(diff_reload_run(app, mods[mi], lens[mi], vp.buf, vp.len, &pe, &sum), AM_STATUS_PATCH_PENDING);
            CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U);
            REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        }
        if (schema == 1) CHECK_EQ(am_val_to_i59(app->committed_state), expected_n);
        else check_struct_i59_str(app, expected_n, NULL, false);
    }
    am_app_destroy(app);
}

static void test_repeated_reloads_and_ios_host_fuzz(void) {
    size_t lens[7];
    uint8_t *m[7] = {
        build_v1_theme(&lens[0], (int32_t)0xFFFFFFF0U, (int32_t)0xF4F4F4FFU, (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "Light", false, 0),
        build_v1_theme(&lens[1], (int32_t)0x0D1117FFU, (int32_t)0x161B22FFU, (int32_t)0xF0F6FCFFU, (int32_t)0x58A6FFFFU, "Dark",  false, 0),
        build_v2_schema(&lens[2], 10, "s2-init", (int32_t)0xFAFAFAFFU, "S2 Light", 0),
        build_v2_schema(&lens[3], 10, "s2-init", (int32_t)0x14181EFFU, "S2 Dark",  0),
        build_v3_migrating(&lens[4], 0),
        build_v1_trap_view(&lens[5], 1),
        build_v2_schema(&lens[6], 0, "bad", (int32_t)0x000000FFU, "Bad", 1)
    };
    const uint8_t *cm[7] = { m[0], m[1], m[2], m[3], m[4], m[5], m[6] };
    uint64_t rng = UINT64_C(0xA11E700C55F02202);
    fuzz_core_profile(AM_PROFILE_LEGACY_V1, &rng, cm, lens);
    fuzz_core_profile(AM_PROFILE_UI_V1, &rng, cm, lens);

    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit)); REQUIRE(mock != NULL);
    am_mock_uikit_init(mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create(0, &ops, mock); REQUIRE(host != NULL);
    REQUIRE(am_ios_host_load_bytecode(host, m[0], lens[0]) == AM_OK);
    REQUIRE(am_ios_host_send_viewport(host, 6240, 13440, 0, 0, 16) == AM_OK);
    CHECK_EQ(am_ios_host_live_count(host), 4U);
    uint32_t orig_root = mock->root_id;

    for (uint32_t i = 0; i < 40U; ++i) {
        uint32_t rb = mock->reset_calls, sb = mock->next_slot;
        int mi = (i & 1U) ? 0 : 1;
        CHECK_EQ(am_ios_host_hot_reload_diff(host, m[mi], lens[mi], NULL, 0), AM_OK);
        CHECK_EQ(mock->reset_calls, rb); CHECK_EQ(mock->next_slot, sb);
        CHECK_EQ(mock->root_id, orig_root); CHECK_EQ(am_ios_host_live_count(host), 4U);
        if ((i % 8U) == 7U) {
            uint32_t r2 = mock->reset_calls, s2 = mock->next_slot;
            CHECK_EQ(am_ios_host_hot_reload_diff(host, m[5], lens[5], NULL, 0), AM_ERR_DIV_ZERO);
            CHECK_EQ(mock->reset_calls, r2); CHECK_EQ(mock->next_slot, s2);
            CHECK_EQ(mock->root_id, orig_root); CHECK_EQ(am_ios_host_live_count(host), 4U);
        }
    }
    uint32_t rv2 = mock->reset_calls;
    CHECK_EQ(am_ios_host_hot_reload_diff(host, m[2], lens[2], NULL, 0), AM_OK);
    CHECK_EQ(mock->reset_calls, rv2 + 1U); CHECK_EQ(am_ios_host_live_count(host), 3U);
    uint32_t r0 = mock->reset_calls, s0 = mock->next_slot;
    CHECK_EQ(am_ios_host_hot_reload_diff(host, m[3], lens[3], NULL, 0), AM_OK);
    CHECK_EQ(mock->reset_calls, r0); CHECK_EQ(mock->next_slot, s0);
    CHECK_EQ(am_ios_host_hot_reload_diff(host, m[4], lens[4], NULL, 0), AM_OK);
    CHECK_EQ(am_ios_host_live_count(host), 1U);
    CHECK_EQ(am_ios_host_hot_reload_diff(host, m[0], lens[0], NULL, 0), AM_OK);
    CHECK_EQ(am_ios_host_live_count(host), 4U);

    am_ios_host_destroy(host); free(mock);
    for (int i = 0; i < 7; ++i) free(m[i]);
    puts("[PASS] Suite 4: Valgrind 0-leak stress fuzz across Light/Dark/Schema/Trap reloads");
}

static uint8_t *build_theme_mod(size_t *out_len, const uint8_t *desc, uint32_t dl,
                                uint32_t fc, const int64_t *vals, const char *fg_str) {
    Bc *b = bc_new(); bc_desc(b, desc, dl);
    BFn *f = bc_fn(b, 0, 12, &b->e_init);
    ld(b, f, 1, (int64_t)am_struct_tag(1, 0));
    for (uint32_t i = 0; i < fc; ++i) {
        if (fg_str != NULL && i == 1U) lds(b, f, (uint8_t)(2U + i), fg_str);
        else ld(b, f, (uint8_t)(2U + i), vals[i]);
    }
    E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, (uint8_t)fc)); ret(f, 0);
    emit_update_identity(bc_fn(b, 2, 8, &b->e_update));
    emit_box_view(b, bc_fn(b, 1, 16, &b->e_view), 100);
    uint8_t *o = bc_build(b, out_len); bc_free(b); return o;
}

static uint8_t *build_wrap_mod(size_t *out_len, bool use_theme3) {
    Bc *b = bc_new();
    bc_desc(b, use_theme3 ? DESC_WRAP_VEC_THEME3 : DESC_WRAP_VEC_THEME2,
            use_theme3 ? sizeof(DESC_WRAP_VEC_THEME3) : sizeof(DESC_WRAP_VEC_THEME2));
    BFn *f = bc_fn(b, 0, 32, &b->e_init);
    static const int64_t items[3][3] = { {10,20,0}, {30,40,0}, {50,60,0} };
    for (uint32_t i = 0; i < 3U; ++i) {
        ld(b, f, 1, (int64_t)am_struct_tag(1, 0));
        ld(b, f, 2, items[i][0]); ld(b, f, 3, items[i][1]);
        if (use_theme3) ld(b, f, 4, items[i][2]);
        E(f, ABC(AM_OP_MAKE_STRUCT, (uint8_t)(10U + i), 1, (uint8_t)(use_theme3 ? 3 : 2)));
    }
    mkvec(f, 15, 10, 3); ld(b, f, 1, (int64_t)am_struct_tag(2, 0)); mov(f, 2, 15);
    E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 1)); ret(f, 0);
    emit_update_identity(bc_fn(b, 2, 8, &b->e_update));
    emit_box_view(b, bc_fn(b, 1, 16, &b->e_view), 100);
    uint8_t *o = bc_build(b, out_len); bc_free(b); return o;
}

static uint8_t *build_adt_mod(size_t *out_len, const uint8_t *desc, uint32_t dl, uint16_t ctor) {
    Bc *b = bc_new(); bc_desc(b, desc, dl);
    BFn *f = bc_fn(b, 0, 4, &b->e_init);
    ld(b, f, 1, (int64_t)am_struct_tag(1, ctor)); E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 0)); ret(f, 0);
    emit_update_identity(bc_fn(b, 2, 8, &b->e_update));
    emit_box_view(b, bc_fn(b, 1, 16, &b->e_view), 100);
    uint8_t *o = bc_build(b, out_len); bc_free(b); return o;
}

/* Counter with TAP handler: mode 1 (+1), 2 (*2+10), 3 (div-by-zero), 4 (burn `iters` loop then +1). */
static uint8_t *build_counter_mod(size_t *out_len, int mode, int64_t iters) {
    Bc *b = bc_new(); bc_desc(b, DESC_V1_I59, sizeof(DESC_V1_I59));
    BFn *f = bc_fn(b, 0, 2, &b->e_init); ld(b, f, 0, 0); ret(f, 0);
    BFn *u = bc_fn(b, 2, 16, &b->e_update);
    sget(u, 2, 1, 1); ld(b, u, 3, 1); op3(u, AM_OP_CMP_EQ, 4, 2, 3);
    uint32_t j_other = jif(u, 4);
    if (mode == 1) { ld(b, u, 5, 1); op3(u, AM_OP_ADD, 6, 0, 5); }
    else if (mode == 2) { ld(b, u, 5, 2); op3(u, AM_OP_MUL, 6, 0, 5); ld(b, u, 5, 10); op3(u, AM_OP_ADD, 6, 6, 5); }
    else if (mode == 3) { ld(b, u, 5, 1); ld(b, u, 7, 0); op3(u, AM_OP_DIV, 6, 5, 7); }
    else {
        ld(b, u, 9, 0); ld(b, u, 10, iters); ld(b, u, 11, 1);
        uint32_t top = u->n; op3(u, AM_OP_CMP_LT, 12, 9, 10); uint32_t jd = jif(u, 12);
        op3(u, AM_OP_ADD, 9, 9, 11);
        E(u, am_bc_enc_ad_s16(AM_OP_JMP, 0, (int16_t)((int32_t)top - (int32_t)(u->n + 1U))));
        here(u, jd); op3(u, AM_OP_ADD, 6, 0, 11);
    }
    nil(u, 7); cons(u, 8, 6); ret(u, 8);
    here(u, j_other); mov(u, 6, 0); nil(u, 7); cons(u, 8, 6); ret(u, 8);
    BFn *v = bc_fn(b, 1, 32, &b->e_view);
    pair_ii(b, v, 20, 22, AM_EV_TAP, 1); mkvec(v, 13, 20, 1);
    ld(b, v, 10, AM_VIEW_BUTTON); ld(b, v, 11, 103); nil(v, 12); vnode(v, 14, 10, 4); ret(v, 14);
    uint8_t *o = bc_build(b, out_len); bc_free(b); return o;
}

static void amdp_hdr_init(uint8_t *amdp, const uint8_t *base, size_t l_base,
                          const uint8_t *tgt, size_t l_tgt, uint16_t patched_fns) {
    memset(amdp, 0, AM_AMDP_HDR_SIZE);
    am_wr_u32(amdp, AM_AMDP_MAGIC); am_wr_u16(amdp + 4, AM_AMDP_VERSION);
    am_sha256(base, l_base - AM_BC_SHA256_BYTES, amdp + 8);
    if (tgt != NULL) am_sha256(tgt, l_tgt - AM_BC_SHA256_BYTES, amdp + 40);
    am_wr_u16(amdp + 80, patched_fns);
}

static size_t amdp_append_fn(uint8_t *dst, const uint8_t *tgt, uint16_t fi) {
    uint32_t tbl = AM_AMBC_HDR_SIZE + 12U * am_rd_u32(tgt + 24);
    uint32_t spb = am_rd_u32(tgt + tbl);
    tbl += 4U + 8U * am_rd_u32(tgt + 28) + ((spb + 3U) & ~3U);
    uint32_t code_off = tbl + 12U * am_rd_u16(tgt + 32);
    uint32_t pcs = am_rd_u32(tgt + tbl + 12U * fi), pce = am_rd_u32(tgt + tbl + 12U * fi + 4U);
    uint32_t wc = pce - pcs;
    am_wr_u16(dst, fi);
    am_wr_u16(dst + 2, am_rd_u16(tgt + tbl + 12U * fi + 8U));
    am_wr_u16(dst + 4, am_rd_u16(tgt + tbl + 12U * fi + 10U));
    am_wr_u16(dst + 6, 0); am_wr_u32(dst + 8, wc);
    memcpy(dst + 12, tgt + code_off + pcs * 4U, wc * 4U);
    return 12U + wc * 4U;
}

static uint8_t *build_ret_ambc(uint16_t nf, size_t *out_len) {
    size_t bl = 48U + 4U + (size_t)nf * 16U + 4U + 3U + 32U;
    uint8_t *b = (uint8_t *)calloc(1, bl); REQUIRE(b != NULL);
    am_wr_u32(b, AM_MAGIC_AMBC); am_wr_u16(b + 4, AM_PROTO_VERSION);
    am_wr_u32(b + 8, (uint32_t)bl); am_wr_u64(b + 16, am_schema_hash(DESC_V1_I59, 3));
    am_wr_u16(b + 32, nf); am_wr_u16(b + 36, nf > 1U ? 1U : 0U); am_wr_u16(b + 38, nf > 2U ? 2U : 0U);
    am_wr_u16(b + 40, AM_BC_ENTRY_ABSENT); am_wr_u16(b + 42, AM_BC_ENTRY_ABSENT); am_wr_u32(b + 44, nf);
    size_t p = 52U;
    for (uint16_t i = 0; i < nf; ++i) {
        uint16_t ar = (nf > 2U && i == 1U) ? 2U : ((nf > 2U && i == 2U) ? 1U : 0U);
        am_wr_u32(b + p, i); am_wr_u32(b + p + 4, (uint32_t)i + 1U);
        am_wr_u16(b + p + 8, ar); am_wr_u16(b + p + 10, ar ? ar : 1U); p += 12U;
    }
    for (uint16_t i = 0; i < nf; ++i) { am_wr_u32(b + p, ABC(AM_OP_RET, 0, 0, 0)); p += 4U; }
    am_wr_u32(b + p, 3U); memcpy(b + p + 4, DESC_V1_I59, 3U); p += 7U;
    am_sha256(b, p, b + p); *out_len = bl; return b;
}

static void test_amdp_malformed_and_scale(const uint8_t *base, size_t l_base,
                                          const uint8_t *tgt1, size_t l_tgt1, uint8_t *out) {
    uint8_t amdp[AM_AMDP_HDR_SIZE + 64U]; size_t ol = 0;
    for (uint32_t it = 0; it < 130U; ++it) {
        amdp_hdr_init(amdp, base, l_base, base, l_base, 0);
        size_t mlen = AM_AMDP_HDR_SIZE; uint32_t mode = it % 13U;
        if (mode == 0U) am_wr_u32(amdp, AM_AMDP_MAGIC ^ 0xFFU);
        else if (mode == 1U) am_wr_u16(amdp + 4, 2);
        else if (mode == 2U) am_wr_u16(amdp + 6, 1);
        else if (mode == 3U) am_wr_u16(amdp + 82, 1);
        else if (mode == 4U) amdp[8 + (it % 32U)] ^= 0x5AU;
        else if (mode == 5U) amdp[40 + (it % 32U)] ^= 0x5AU;
        else if (mode == 6U) mlen = AM_AMDP_HDR_SIZE - 1U;
        else if (mode == 7U) { am_wr_u32(amdp + 76, 1); amdp[AM_AMDP_HDR_SIZE] = 5; amdp[AM_AMDP_HDR_SIZE + 1] = 0; mlen += 2U; }
        else if (mode == 8U) am_wr_u32(amdp + 76, AM_BC_MAX_STRS + 1U);
        else if (mode == 9U) { am_wr_u32(amdp + 76, 1); am_wr_u32(amdp + mlen, 2); amdp[mlen + 4] = 0xC0; amdp[mlen + 5] = 0x7F; mlen += 6U; }
        else if (mode == 10U || mode == 11U) {
            uint16_t cnt = mode == 10U ? 2U : 1U, idx = mode == 10U ? 0U : 0xFFFFU;
            am_wr_u16(amdp + 80, cnt);
            for (uint16_t k = 0; k < cnt; ++k, mlen += 16U) {
                memset(amdp + mlen, 0, 16); am_wr_u16(amdp + mlen, idx); am_wr_u32(amdp + mlen + 8, 1);
            }
        } else mlen += 1U;
        CHECK(am_bc_apply_delta(base, l_base, amdp, mlen, out, AM_BC_MAX_BYTES, &ol) < 0);
    }
    for (uint32_t it = 0; it < 10U; ++it) {
        amdp_hdr_init(amdp, tgt1, l_tgt1, base, l_base, 0);
        CHECK_EQ(am_bc_apply_delta(base, l_base, amdp, AM_AMDP_HDR_SIZE, out, AM_BC_MAX_BYTES, &ol), AM_ERR_VERIFY);
    }
    amdp_hdr_init(amdp, base, l_base, NULL, 0, 0);
    CHECK_EQ(am_bc_apply_delta(base, l_base, amdp, AM_AMDP_HDR_SIZE, out, AM_BC_MAX_BYTES, &ol), AM_ERR_VERIFY);
    uint8_t small_out[128];
    amdp_hdr_init(amdp, base, l_base, base, l_base, 0);
    CHECK_EQ(am_bc_apply_delta(base, l_base, amdp, AM_AMDP_HDR_SIZE, small_out, sizeof(small_out), &ol), AM_ERR_OOM);

    /* Large new_str_count (1100 empty strings) */
    size_t alen = AM_AMDP_HDR_SIZE + 1100U * 4U;
    uint8_t *bigd = (uint8_t *)calloc(1, alen); REQUIRE(bigd != NULL);
    amdp_hdr_init(bigd, base, l_base, NULL, 0, 0); am_wr_u32(bigd + 76, 1100U);
    CHECK_EQ(am_bc_apply_delta(base, l_base, bigd, alen, out, AM_BC_MAX_BYTES, &ol), AM_ERR_VERIFY);
    uint32_t tot = am_rd_u32(out + 8);
    REQUIRE(tot > AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES && tot <= AM_BC_MAX_BYTES);
    am_sha256(out, (size_t)tot - AM_BC_SHA256_BYTES, bigd + 40);
    size_t old_cap = l_base + alen + 4096U, safe_cap = l_base + alen * 2U + 4096U;
    if (safe_cap > AM_BC_MAX_BYTES) safe_cap = AM_BC_MAX_BYTES;
    CHECK(tot > old_cap);
    CHECK_EQ(am_bc_apply_delta(base, l_base, bigd, alen, out, old_cap, &ol), AM_ERR_OOM);
    CHECK_EQ(am_bc_apply_delta(base, l_base, bigd, alen, out, safe_cap, &ol), AM_OK);
    CHECK_EQ(ol, (size_t)tot); free(bigd);

    /* Max-scale AM_BC_MAX_FNS reverse-order patch + boundary pin at {1, 37, AM_BC_MAX_FNS} */
    uint16_t nf = (uint16_t)AM_BC_MAX_FNS; size_t bl = 0, dl = AM_AMDP_HDR_SIZE + (size_t)nf * 16U;
    uint8_t *b4 = build_ret_ambc(nf, &bl), *d4 = (uint8_t *)calloc(1, dl); REQUIRE(d4 != NULL);
    amdp_hdr_init(d4, b4, bl, b4, bl, nf);
    for (uint16_t j = 0; j < nf; ++j) {
        uint16_t idx = (uint16_t)(nf - 1U - j), ar = (idx == 1) ? 2 : ((idx == 2) ? 1 : 0);
        uint8_t *q = d4 + AM_AMDP_HDR_SIZE + (size_t)j * 16U;
        am_wr_u16(q, idx); am_wr_u16(q + 2, ar); am_wr_u16(q + 4, ar ? ar : 1);
        am_wr_u32(q + 8, 1); am_wr_u32(q + 12, ABC(AM_OP_RET, 0, 0, 0));
    }
    CHECK_EQ(am_bc_apply_delta(b4, bl, d4, dl, out, AM_BC_MAX_BYTES, &ol), AM_OK);
    CHECK_EQ(ol, bl); CHECK(memcmp(out, b4, bl) == 0);
    am_wr_u16(d4 + AM_AMDP_HDR_SIZE + 16U, (uint16_t)(nf - 1U));
    CHECK_EQ(am_bc_apply_delta(b4, bl, d4, dl, out, AM_BC_MAX_BYTES, &ol), AM_ERR_INVALID);
    free(b4); free(d4);

    static const uint16_t bcounts[3] = { 1U, 37U, (uint16_t)AM_BC_MAX_FNS };
    for (size_t ci = 0; ci < 3U; ++ci) {
        uint16_t cnf = bcounts[ci], last = (uint16_t)(cnf - 1U);
        uint16_t lar = (cnf > 2U && last == 1U) ? 2U : ((cnf > 2U && last == 2U) ? 1U : 0U);
        size_t cbl = 0, cdl = AM_AMDP_HDR_SIZE + 16U;
        uint8_t *cb = build_ret_ambc(cnf, &cbl), cd[AM_AMDP_HDR_SIZE + 16U];
        memset(cd, 0, cdl); amdp_hdr_init(cd, cb, cbl, cb, cbl, 1U);
        am_wr_u16(cd + AM_AMDP_HDR_SIZE, last); am_wr_u16(cd + AM_AMDP_HDR_SIZE + 2, lar);
        am_wr_u16(cd + AM_AMDP_HDR_SIZE + 4, lar ? lar : 1U);
        am_wr_u32(cd + AM_AMDP_HDR_SIZE + 8, 1U); am_wr_u32(cd + AM_AMDP_HDR_SIZE + 12, ABC(AM_OP_RET, 0, 0, 0));
        CHECK_EQ(am_bc_apply_delta(cb, cbl, cd, cdl, out, AM_BC_MAX_BYTES, &ol), AM_OK);
        CHECK_EQ(ol, cbl); CHECK(memcmp(out, cb, cbl) == 0);
        am_wr_u16(cd + AM_AMDP_HDR_SIZE, cnf);
        CHECK_EQ(am_bc_apply_delta(cb, cbl, cd, cdl, out, AM_BC_MAX_BYTES, &ol), AM_ERR_INVALID);
        free(cb);
    }

    /* Mixed-error AMDP precedence: bad UTF-8 > bad const, OOM > bad const, and bad const leaves out untouched */
    uint8_t mix[AM_AMDP_HDR_SIZE + 17U];
    memset(mix, 0, sizeof(mix)); amdp_hdr_init(mix, base, l_base, base, l_base, 0);
    am_wr_u32(mix + 72, 1U); am_wr_u32(mix + 76, 1U); mix[AM_AMDP_HDR_SIZE] = 99U;
    am_wr_u32(mix + AM_AMDP_HDR_SIZE + 12U, 1U); mix[AM_AMDP_HDR_SIZE + 16U] = 0xFFU;
    memset(out, 0x5A, 64);
    CHECK_EQ(am_bc_apply_delta(base, l_base, mix, sizeof(mix), out, AM_BC_MAX_BYTES, &ol), AM_ERR_UTF8);
    CHECK_EQ(out[0], 0x5A);
    mix[AM_AMDP_HDR_SIZE + 16U] = 'a';
    CHECK_EQ(am_bc_apply_delta(base, l_base, mix, sizeof(mix), out, 0U, &ol), AM_ERR_OOM);
    CHECK_EQ(out[0], 0x5A);
    CHECK_EQ(am_bc_apply_delta(base, l_base, mix, sizeof(mix), out, AM_BC_MAX_BYTES, &ol), AM_ERR_INVALID);
    CHECK_EQ(out[0], 0x5A);
}

static void test_amdp_apply_delta(void) {
    size_t l_base = 0, l_tgt1 = 0, l_tgt2 = 0, out_len = 0;
    uint8_t *base = build_counter_mod(&l_base, 1, 0), *tgt1 = build_counter_mod(&l_tgt1, 2, 0), *tgt2 = build_counter_mod(&l_tgt2, 3, 0);
    REQUIRE(l_base >= AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES);
    uint8_t *out = (uint8_t *)calloc(1, AM_BC_MAX_BYTES); REQUIRE(out != NULL);

    /* (a) Identity patch */
    uint8_t id_amdp[AM_AMDP_HDR_SIZE]; amdp_hdr_init(id_amdp, base, l_base, base, l_base, 0);
    CHECK_EQ(am_bc_apply_delta(base, l_base, id_amdp, sizeof(id_amdp), out, AM_BC_MAX_BYTES, &out_len), AM_OK);
    CHECK_EQ(out_len, l_base); CHECK(memcmp(out, base, l_base) == 0);

    /* (b) Single fn replacement (update) */
    uint8_t p1[AM_AMDP_HDR_SIZE + 12U + 512U * 4U];
    amdp_hdr_init(p1, base, l_base, tgt1, l_tgt1, 1);
    size_t p1_len = AM_AMDP_HDR_SIZE + amdp_append_fn(p1 + AM_AMDP_HDR_SIZE, tgt1, am_rd_u16(base + 36));
    CHECK_EQ(am_bc_apply_delta(base, l_base, p1, p1_len, out, AM_BC_MAX_BYTES, &out_len), AM_OK);
    CHECK_EQ(out_len, l_tgt1); CHECK(memcmp(out, tgt1, l_tgt1) == 0);
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, out, out_len) == AM_OK); mount_viewport(app);
    CHECK_EQ(am_val_to_i59(app->committed_state), 0);
    REQUIRE(tap_button(app, 103, 1) == AM_OK); CHECK_EQ(am_val_to_i59(app->committed_state), 10);
    REQUIRE(tap_button(app, 103, 1) == AM_OK); CHECK_EQ(am_val_to_i59(app->committed_state), 30);
    am_app_destroy(app);

    /* (c)/(f)/(g) Malformed + large strings + max-scale fns */
    test_amdp_malformed_and_scale(base, l_base, tgt1, l_tgt1, out);

    /* (d) Multi-fn replacement (update + view) */
    uint16_t fn_u = am_rd_u16(base + 36), fn_v = am_rd_u16(base + 38);
    if (fn_u > fn_v) { uint16_t t = fn_u; fn_u = fn_v; fn_v = t; }
    uint8_t *p2 = (uint8_t *)calloc(1, AM_AMDP_HDR_SIZE + 2U * (12U + 1024U)); REQUIRE(p2 != NULL);
    amdp_hdr_init(p2, base, l_base, tgt2, l_tgt2, 2);
    size_t mp = AM_AMDP_HDR_SIZE;
    mp += amdp_append_fn(p2 + mp, tgt2, fn_u); mp += amdp_append_fn(p2 + mp, tgt2, fn_v);
    CHECK_EQ(am_bc_apply_delta(base, l_base, p2, mp, out, AM_BC_MAX_BYTES, &out_len), AM_OK);
    CHECK_EQ(out_len, l_tgt2); CHECK(memcmp(out, tgt2, l_tgt2) == 0);
    free(p2); free(out); free(base); free(tgt1); free(tgt2);
    puts("[PASS] Suite 5: AMDP v1 delta-patch applicator (identity + 1-fn + multi-fn + 140+ fuzz)");
}

static void live_reload_and_commit(AmApp *app, const uint8_t *tgt, size_t lt, uint32_t flags,
                                   AmLiveReloadReport *rep, PatchSummary *sum) {
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    int rc = drive_measures(app, am_app_hot_reload_live(app, tgt, lt, NULL, 0, flags, &pe, &me, rep), &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING);
    if (sum != NULL) inspect_patch(&pe, sum);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
}

static void test_live_auto_migrate_struct_steps(void) {
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    int64_t v0[3] = { 100, 200, 0 }; size_t l_base = 0;
    uint8_t *base = build_theme_mod(&l_base, DESC_THEME2, sizeof(DESC_THEME2), 2, v0, NULL);
    REQUIRE(am_app_load_bytecode(app, base, l_base) == AM_OK); mount_viewport(app);
    AmStructObj *so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT);
    REQUIRE(so != NULL); CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 100); CHECK_EQ(am_val_to_i59(am_struct_fields(so)[1]), 200);

    static const struct {
        const uint8_t *desc; uint32_t dl, fc; int64_t vals[3]; const char *fg_s;
        uint32_t flags, mode, pres, defl, was_reset; int64_t want[3];
    } steps[5] = {
        { DESC_THEME3,   sizeof(DESC_THEME3),   3, {1,2,3},     NULL,      AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE, AM_RELOAD_MODE_AUTO_MIGRATED, 2, 1, 0, {100,200,3} },
        { DESC_THEME1,   sizeof(DESC_THEME1),   1, {777,0,0},   NULL,      AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE, AM_RELOAD_MODE_AUTO_MIGRATED, 1, 0, 0, {100,0,0} },
        { DESC_THEME2R,  sizeof(DESC_THEME2R),  2, {11,22,0},   NULL,      AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE, AM_RELOAD_MODE_AUTO_MIGRATED, 1, 1, 0, {11,100,0} },
        { DESC_THEME_TY, sizeof(DESC_THEME_TY), 2, {42,0,0},    "init-fg", AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE, AM_RELOAD_MODE_AUTO_MIGRATED, 99, 1, 0, {0,0,0} },
        { DESC_THEME_TY, sizeof(DESC_THEME_TY), 2, {999,888,0}, "initfg",  AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_FORCE_RESET,  AM_RELOAD_MODE_RESET,         99, 0, 1, {999,0,0} }
    };
    for (size_t i = 0; i < 5U; ++i) {
        size_t lt = 0; uint8_t *tgt = build_theme_mod(&lt, steps[i].desc, steps[i].dl, steps[i].fc, steps[i].vals, steps[i].fg_s);
        AmLiveReloadReport rep; PatchSummary sum;
        live_reload_and_commit(app, tgt, lt, steps[i].flags, &rep, &sum);
        CHECK_EQ(rep.mode, steps[i].mode);
        if (steps[i].pres != 99U) CHECK_EQ(rep.fields_preserved, steps[i].pres);
        if (i == 3U) CHECK(rep.fields_defaulted >= 1U); else if (steps[i].pres != 99U) CHECK_EQ(rep.fields_defaulted, steps[i].defl);
        if (i == 0U) { CHECK_EQ(rep.was_full_reset, 0); CHECK_EQ(sum.flags, 0); }
        if (steps[i].was_reset) { CHECK_EQ(rep.was_full_reset, 1); CHECK((sum.flags & AMBP_FLAG_FULL_RESET) != 0U); }
        so = (AmStructObj *)am_val_obj(&app->ctx, app->committed_state, AM_TAG_STRUCT); REQUIRE(so != NULL);
        if (i < 3U) {
            CHECK_EQ(so->field_count, steps[i].fc);
            for (uint32_t k = 0; k < steps[i].fc; ++k) CHECK_EQ(am_val_to_i59(am_struct_fields(so)[k]), steps[i].want[k]);
        } else if (i == 4U) CHECK_EQ(am_val_to_i59(am_struct_fields(so)[0]), 999);
        free(tgt);
    }
    am_app_destroy(app); free(base);
}

static void test_live_auto_migrate_vec_adt_ios_insets(void) {
    AmPatchEnvelope pe; AmMeasureEnvelope me; AmLiveReloadReport rep;
    uint32_t am_flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;

    /* (f) & (i) Add field inside (vec Theme) + OOM fallback */
    size_t lw2 = 0, lw3 = 0; uint8_t *w2 = build_wrap_mod(&lw2, false), *w3 = build_wrap_mod(&lw3, true);
    AmApp *a2 = am_app_create(0); REQUIRE(a2 != NULL);
    REQUIRE(am_app_load_bytecode(a2, w2, lw2) == AM_OK); mount_viewport(a2);
    live_reload_and_commit(a2, w3, lw3, am_flags, &rep, NULL);
    CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
    AmStructObj *wo = (AmStructObj *)am_val_obj(&a2->ctx, a2->committed_state, AM_TAG_STRUCT); REQUIRE(wo != NULL);
    AmVal *iv = NULL; uint32_t in = 0; REQUIRE(am_val_get_vec(&a2->ctx, am_struct_fields(wo)[0], &iv, &in));
    CHECK_EQ(in, 3);
    for (uint32_t i = 0; i < in; ++i) {
        AmStructObj *th = (AmStructObj *)am_val_obj(&a2->ctx, iv[i], AM_TAG_STRUCT); REQUIRE(th != NULL);
        CHECK_EQ(th->field_count, 3); CHECK_EQ(am_val_to_i59(am_struct_fields(th)[2]), 0);
    }
    am_app_destroy(a2);

    AmApp *a4 = am_app_create(0); REQUIRE(a4 != NULL);
    REQUIRE(am_app_load_bytecode(a4, w2, lw2) == AM_OK); mount_viewport(a4);
    size_t orig_cap = a4->frame.cap; a4->frame.cap = 1024U;
    int rc = drive_measures(a4, am_app_hot_reload_live(a4, w3, lw3, NULL, 0, am_flags, &pe, &me, &rep), &pe, &me);
    a4->frame.cap = orig_cap;
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING); CHECK_EQ(rep.mode, AM_RELOAD_MODE_RESET); CHECK_EQ(rep.was_full_reset, 1);
    REQUIRE(am_app_commit(a4, pe.pending_token) == AM_OK);
    am_app_destroy(a4); free(w2); free(w3);

    /* (g) ADT ctor match + changed ctor fallback */
    size_t la = 0, lb = 0, la2 = 0;
    uint8_t *aa = build_adt_mod(&la, DESC_ADT_ST_A, sizeof(DESC_ADT_ST_A), 2);
    uint8_t *ab = build_adt_mod(&lb, DESC_ADT_ST_B, sizeof(DESC_ADT_ST_B), 0);
    uint8_t *aa0 = build_adt_mod(&la2, DESC_ADT_ST_A, sizeof(DESC_ADT_ST_A), 0);
    AmApp *a3 = am_app_create(0); REQUIRE(a3 != NULL);
    REQUIRE(am_app_load_bytecode(a3, aa, la) == AM_OK); mount_viewport(a3);
    live_reload_and_commit(a3, ab, lb, am_flags, &rep, NULL);
    CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED); CHECK(rep.fields_defaulted >= 1);
    AmStructObj *so = (AmStructObj *)am_val_obj(&a3->ctx, a3->committed_state, AM_TAG_STRUCT); REQUIRE(so != NULL);
    CHECK_EQ(so->type_tag & 0xFFFFU, 0);
    live_reload_and_commit(a3, aa0, la2, am_flags, &rep, NULL); CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED);
    am_app_destroy(a3); free(aa); free(ab); free(aa0);

    /* (h) iOS host AUTO_MIGRATE + (j)/(k) Wave 3 / UI_V1 insets */
    int64_t v2[3] = { 100, 200, 0 }, v3[3] = { 1, 2, 3 }; size_t lbm = 0, ltm = 0;
    uint8_t *bmod = build_theme_mod(&lbm, DESC_THEME2, sizeof(DESC_THEME2), 2, v2, NULL);
    uint8_t *tmod = build_theme_mod(&ltm, DESC_THEME3, sizeof(DESC_THEME3), 3, v3, NULL);
    AmMockUIKit *mock = (AmMockUIKit *)calloc(1, sizeof(AmMockUIKit)); REQUIRE(mock != NULL);
    am_mock_uikit_init(mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create(0, &ops, mock); REQUIRE(host != NULL);
    REQUIRE(am_ios_host_load_bytecode(host, bmod, lbm) == AM_OK);
    REQUIRE(am_ios_host_send_viewport(host, 6240, 13440, 0, 0, 16) == AM_OK);
    uint32_t lb_cnt = am_ios_host_live_count(host), rb_cnt = mock->reset_calls;
    AmLiveReloadReport hrep;
    CHECK_EQ(am_ios_host_hot_reload_live(host, tmod, ltm, am_flags, &hrep), AM_OK);
    CHECK_EQ(mock->reset_calls, rb_cnt); CHECK_EQ(am_ios_host_live_count(host), lb_cnt);
    CHECK_EQ(hrep.mode, AM_RELOAD_MODE_AUTO_MIGRATED); CHECK_EQ(hrep.fields_preserved, 2);
    CHECK_EQ(hrep.fields_defaulted, 1); CHECK_EQ(hrep.was_full_reset, 0);
    am_ios_host_destroy(host); free(mock);

    AmApp *a5 = am_app_create_with_config_profile(AM_PROFILE_WAVE3_V1, 0, &AM_SLAB_COMPACT); REQUIRE(a5 != NULL);
    REQUIRE(am_app_load_bytecode(a5, bmod, lbm) == AM_OK);
    CHECK_EQ(am_app_hot_reload_live(a5, bmod, lbm, NULL, 0, am_flags, &pe, &me, &rep), AM_ERR_INVALID);
    am_app_destroy(a5);

    const uint32_t profs[2] = { AM_PROFILE_UI_V1, AM_PROFILE_WAVE3_V1 };
    for (size_t pi = 0; pi < 2U; ++pi) {
        AmApp *a6 = am_app_create_with_config_profile(profs[pi], 0, &AM_SLAB_COMPACT); REQUIRE(a6 != NULL);
        REQUIRE(am_app_load_bytecode(a6, bmod, lbm) == AM_OK);
        Ev mv, pair, bad_gen;
        ev_begin(&mv, 0, 0, 0); ev_viewport(&mv, 16, 6240, 13440, 1);
        if (profs[pi] == AM_PROFILE_WAVE3_V1) ev_insets(&mv, 0, 0, 0, 1);
        REQUIRE(step_and_commit(a6, &mv, NULL) == AM_OK);
        ev_begin(&pair, 0, 0, 0); ev_viewport(&pair, 16, 6400, 12800, 2); ev_insets(&pair, 160, 320, 480, 2);
        rc = drive_measures(a6, am_app_hot_reload_live(a6, bmod, lbm, pair.buf, pair.len, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), &pe, &me);
        CHECK_EQ(rc, AM_STATUS_PATCH_PENDING); REQUIRE(am_app_commit(a6, pe.pending_token) == AM_OK);
        CHECK_EQ(a6->committed_vp.safe_left, 160); CHECK_EQ(a6->committed_vp.safe_right, 320); CHECK_EQ(a6->committed_vp.keyboard_bot, 480);
        ev_begin(&bad_gen, 0, 0, 0); ev_viewport(&bad_gen, 16, 6400, 12800, 3); ev_insets(&bad_gen, 160, 320, 480, 4);
        CHECK_EQ(am_app_hot_reload_live(a6, bmod, lbm, bad_gen.buf, bad_gen.len, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_INVALID);
        if (profs[pi] == AM_PROFILE_WAVE3_V1) {
            Ev vpo; ev_begin(&vpo, 0, 0, 0); ev_viewport(&vpo, 16, 6400, 12800, 3);
            CHECK_EQ(am_app_hot_reload_live(a6, bmod, lbm, vpo.buf, vpo.len, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_INVALID);
        }
        am_app_destroy(a6);
    }
    free(bmod); free(tmod);
}

static void test_hot_reload_live_auto_migrate(void) {
    test_live_auto_migrate_struct_steps();
    test_live_auto_migrate_vec_adt_ios_insets();
    puts("[PASS] Suite 6: hot_reload_live + AUTO_MIGRATE (add/remove/reorder/type/vec/ADT/iOS/OOM-fallback/UI_V1-insets)");
}

static uint8_t *build_rec_mod(const uint8_t *desc, uint32_t dl, uint16_t root_tid, bool fill_items, size_t *out_len) {
    Bc *b = bc_new(); bc_desc(b, desc, dl);
    BFn *f = bc_fn(b, 0, 12, &b->e_init);
    if (fill_items) { ld(b, f, 4, 7); ld(b, f, 5, 9); mkvec(f, 6, 4, 2); }
    else mkvec(f, 6, 4, 0);
    ld(b, f, 1, (int64_t)am_struct_tag(root_tid, 0));
    ld(b, f, 2, fill_items ? 42 : 0); mov(f, 3, 6);
    E(f, ABC(AM_OP_MAKE_STRUCT, 0, 1, 2)); ret(f, 0);
    emit_update_identity(bc_fn(b, 2, 8, &b->e_update));
    emit_box_view(b, bc_fn(b, 1, 16, &b->e_view), 100);
    uint8_t *o = bc_build(b, out_len); bc_free(b); return o;
}

static void test_dev_tape_rec_adt_and_budget(void) {
    /* (i) & (j) Direct + mutually recursive + ADT-through-struct AUTO_MIGRATE */
    static const struct { const uint8_t *desc; uint32_t dl; uint16_t rtid; uint32_t wfc; } cases[4] = {
        { DESC_REC_V2,          sizeof(DESC_REC_V2),          2U, 1U },
        { DESC_MUT_ADT_V2,      sizeof(DESC_MUT_ADT_V2),      3U, 1U },
        { DESC_MUT_ADT_WIDE_V2, sizeof(DESC_MUT_ADT_WIDE_V2), 3U, 2U },
        { DESC_ADT_STRUCT_V2,   sizeof(DESC_ADT_STRUCT_V2),   3U, 2U }
    };
    size_t l_r1 = 0; uint8_t *r1 = build_rec_mod(DESC_REC_V1, sizeof(DESC_REC_V1), 1U, true, &l_r1);
    for (size_t ci = 0; ci < 4U; ++ci) {
        size_t l_r2 = 0; uint8_t *r2 = build_rec_mod(cases[ci].desc, cases[ci].dl, cases[ci].rtid, false, &l_r2);
        AmApp *ar = am_app_create(0); REQUIRE(ar != NULL);
        REQUIRE(am_app_load_bytecode(ar, r1, l_r1) == AM_OK); mount_viewport(ar);
        AmLiveReloadReport rep;
        live_reload_and_commit(ar, r2, l_r2, AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE, &rep, NULL);
        CHECK_EQ(rep.mode, AM_RELOAD_MODE_AUTO_MIGRATED); CHECK_EQ(rep.was_full_reset, 0);
        AmStructObj *so = (AmStructObj *)am_val_obj(&ar->ctx, ar->committed_state, AM_TAG_STRUCT);
        REQUIRE(so != NULL && so->field_count == 2U);
        AmVal *sf = am_struct_fields(so); CHECK_EQ(am_val_to_i59(sf[0]), 42);
        AmVal *el = NULL; uint32_t en = 0; REQUIRE(am_val_get_vec(&ar->ctx, sf[1], &el, &en) && en == 2U);
        AmStructObj *e0 = (AmStructObj *)am_val_obj(&ar->ctx, el[0], AM_TAG_STRUCT);
        REQUIRE(e0 != NULL && e0->type_tag == am_struct_tag(1, 1) && e0->field_count == cases[ci].wfc);
        for (uint32_t fi = 0; fi < cases[ci].wfc; ++fi) CHECK_EQ(am_val_to_i59(am_struct_fields(e0)[fi]), 0);
        am_app_destroy(ar); free(r2);
    }
    free(r1);

    /* (k) Per-turn replay budget (64 recorded 10k-instr taps pass; 800k-instr tap traps at turn 0) */
    size_t l_burn = 0, l_huge = 0;
    uint8_t *burn = build_counter_mod(&l_burn, 4, 2500), *huge = build_counter_mod(&l_huge, 4, 200000);
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, burn, l_burn) == AM_OK); mount_viewport(app);
    AmDevTape *tp3 = (AmDevTape *)calloc(1, sizeof(AmDevTape)); REQUIRE(tp3 != NULL);
    am_dev_tape_init(tp3); REQUIRE(am_dev_tape_checkpoint(tp3, app) == AM_OK);
    for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS; ++i) {
        Ev ev; ev_begin(&ev, 0, am_app_committed_view_epoch(app), am_app_committed_frame_seq(app) + i);
        ev_ui(&ev, AM_EV_TAP, 1U, 1U, 0, 0, am_app_committed_view_epoch(app));
        REQUIRE(am_dev_tape_record(tp3, ev.buf, ev.len) == AM_OK);
    }
    for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), AM_DEV_TAPE_MAX_TURNS);
    AmPatchEnvelope pe; AmMeasureEnvelope me; AmTapeReplayReport rep;
    int rc = drive_measures(app, am_dev_tape_replay_reload(app, tp3, burn, l_burn, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING); CHECK_EQ(rep.turns_replayed, AM_DEV_TAPE_MAX_TURNS); CHECK_EQ(rep.failed_turn_idx, -1);
    if (rc == AM_STATUS_PATCH_PENDING) {
        REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK);
        CHECK_EQ(am_val_to_i59(app->committed_state), AM_DEV_TAPE_MAX_TURNS);
    }
    AppSnapshot s3; snap_take(app, &s3);
    CHECK_EQ(am_dev_tape_replay_reload(app, tp3, huge, l_huge, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_FUEL);
    CHECK_EQ(rep.failed_turn_idx, 0); snap_assert_unchanged(app, &s3); snap_free(&s3);
    free(tp3); am_app_destroy(app); free(burn); free(huge);
}

static void test_dev_tape_replay(void) {
    size_t l_base = 0, l_tgt = 0, l_trap = 0;
    uint8_t *base = build_counter_mod(&l_base, 1, 0), *tgt = build_counter_mod(&l_tgt, 2, 0), *trap_mod = build_counter_mod(&l_trap, 3, 0);
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, base, l_base) == AM_OK); mount_viewport(app);

    AmDevTape *tape = (AmDevTape *)calloc(1, sizeof(AmDevTape)); REQUIRE(tape != NULL);
    am_dev_tape_init(tape); REQUIRE(am_dev_tape_checkpoint(tape, app) == AM_OK);
    CHECK(tape->has_ckpt); CHECK(tape->ckpt_len > 0);
    CHECK_EQ(tape->ckpt_schema_hash, app->code[app->code_active].schema_hash);
    for (int i = 0; i < 10; ++i) {
        Ev ev; ev_begin(&ev, 0, am_app_committed_view_epoch(app), am_app_committed_frame_seq(app) + (uint32_t)i);
        ev_ui(&ev, AM_EV_TAP, 1U, 1U, 0, 0, am_app_committed_view_epoch(app));
        REQUIRE(am_dev_tape_record(tape, ev.buf, ev.len) == AM_OK);
    }
    CHECK_EQ(tape->turn_count, 10);
    for (int i = 0; i < 10; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 10);

    AmPatchEnvelope pe; AmMeasureEnvelope me; AmTapeReplayReport rep;
    int rc = drive_measures(app, am_dev_tape_replay_reload(app, tape, tgt, l_tgt, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), &pe, &me);
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING); CHECK_EQ(rep.turns_replayed, 10); CHECK_EQ(rep.failed_turn_idx, -1);
    REQUIRE(am_app_commit(app, pe.pending_token) == AM_OK); CHECK_EQ(am_val_to_i59(app->committed_state), 10230);

    /* (b) Trap rollback + (c) truncated AMBC + (d) max turns + (e) corrupted tape bounds */
    am_app_destroy(app); app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, base, l_base) == AM_OK); mount_viewport(app);
    for (int i = 0; i < 4; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 4);
    AppSnapshot s2; snap_take(app, &s2);
    CHECK_EQ(am_dev_tape_replay_reload(app, tape, trap_mod, l_trap, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_DIV_ZERO);
    CHECK_EQ(rep.failed_turn_idx, 0); snap_assert_unchanged(app, &s2); snap_free(&s2);
    CHECK(am_dev_tape_replay_reload(app, tape, base, 16, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep) < 0);

    AmDevTape *tp2 = (AmDevTape *)calloc(1, sizeof(AmDevTape)); REQUIRE(tp2 != NULL);
    Ev ev0; ev_begin(&ev0, 0, 0, 0); ev_ui(&ev0, AM_EV_TAP, 1U, 1U, 0, 0, 0);
    for (uint32_t i = 0; i < AM_DEV_TAPE_MAX_TURNS; ++i) REQUIRE(am_dev_tape_record(tp2, ev0.buf, ev0.len) == AM_OK);
    CHECK(am_dev_tape_record(tp2, ev0.buf, ev0.len) < 0);
    memcpy(tp2, tape, sizeof(AmDevTape)); tp2->ckpt_len = (uint32_t)(sizeof(tp2->ckpt_amst) + 1U);
    CHECK_EQ(am_dev_tape_replay_reload(app, tp2, tgt, l_tgt, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_INVALID);
    memcpy(tp2, tape, sizeof(AmDevTape)); tp2->turn_count = AM_DEV_TAPE_MAX_TURNS + 1U;
    CHECK_EQ(am_dev_tape_replay_reload(app, tp2, tgt, l_tgt, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_INVALID);
    memcpy(tp2, tape, sizeof(AmDevTape)); tp2->ev_off[0] = (uint32_t)(sizeof(tp2->ev_buf) - 4U); tp2->ev_len[0] = 8U;
    CHECK_EQ(am_dev_tape_replay_reload(app, tp2, tgt, l_tgt, AM_RELOAD_FLAG_DIFF, &pe, &me, &rep), AM_ERR_INVALID);
    free(tp2);

    /* (f) Inverted fn_table in base_ambc */
    uint8_t *bad_base = (uint8_t *)malloc(l_base), *out = (uint8_t *)malloc(l_base + 256U);
    REQUIRE(bad_base != NULL && out != NULL); memcpy(bad_base, base, l_base);
    size_t p = AM_AMBC_HDR_SIZE + (size_t)am_rd_u32(bad_base + 24) * 12U;
    p += 4U + (size_t)am_rd_u32(bad_base + 28) * 8U + (((size_t)am_rd_u32(bad_base + p) + 3U) & ~(size_t)3U);
    am_wr_u32(bad_base + p, 0xFFFFFFFFU); am_wr_u32(bad_base + p + 4U, 0U); bc_rehash(bad_base, l_base);
    uint8_t amdp[AM_AMDP_HDR_SIZE]; amdp_hdr_init(amdp, bad_base, l_base, bad_base, l_base, 0);
    size_t ol = 0;
    CHECK_EQ(am_bc_apply_delta(bad_base, l_base, amdp, sizeof(amdp), out, l_base + 256U, &ol), AM_ERR_VERIFY);
    free(out); free(bad_base);

    /* (g) & (h) Tape AUTO_MIGRATE OOM fallback + corrupt/truncated checkpoint fail-closed */
    size_t lw2 = 0, lw3 = 0; uint8_t *w2 = build_wrap_mod(&lw2, false), *w3 = build_wrap_mod(&lw3, true);
    AmApp *at = am_app_create(0); REQUIRE(at != NULL);
    REQUIRE(am_app_load_bytecode(at, w2, lw2) == AM_OK); mount_viewport(at);
    AmDevTape *tp_w = (AmDevTape *)calloc(1, sizeof(AmDevTape)); REQUIRE(tp_w != NULL);
    am_dev_tape_init(tp_w); REQUIRE(am_dev_tape_checkpoint(tp_w, at) == AM_OK);
    uint32_t am_flags = AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE;
    size_t ocap = at->frame.cap; at->frame.cap = 1024U;
    rc = drive_measures(at, am_dev_tape_replay_reload(at, tp_w, w3, lw3, am_flags, &pe, &me, &rep), &pe, &me);
    at->frame.cap = ocap;
    CHECK_EQ(rc, AM_STATUS_PATCH_PENDING); CHECK_EQ(rep.reload.mode, AM_RELOAD_MODE_RESET); CHECK_EQ(rep.reload.was_full_reset, 1);
    REQUIRE(am_app_commit(at, pe.pending_token) == AM_OK);
    am_app_destroy(at);
    at = am_app_create(0); REQUIRE(at != NULL);
    REQUIRE(am_app_load_bytecode(at, w2, lw2) == AM_OK); mount_viewport(at);
    REQUIRE(am_dev_tape_checkpoint(tp_w, at) == AM_OK); tp_w->ckpt_amst[0] ^= 0xFFU;
    CHECK_EQ(am_dev_tape_replay_reload(at, tp_w, w3, lw3, am_flags, &pe, &me, &rep), AM_ERR_INVALID);
    REQUIRE(am_dev_tape_checkpoint(tp_w, at) == AM_OK); tp_w->ckpt_len = 8U;
    CHECK_EQ(am_dev_tape_replay_reload(at, tp_w, w3, lw3, am_flags, &pe, &me, &rep), AM_ERR_INVALID);
    free(tp_w); am_app_destroy(at); free(w2); free(w3);

    test_dev_tape_rec_adt_and_budget();
    free(tape); am_app_destroy(app); free(base); free(tgt); free(trap_mod);
    puts("[PASS] Suite 7: AmDevTape checkpoint + record 10/64 events + replay + trap rollback + OOM fallback + per-turn budget");
}
#else
static void test_release_mode_smoke(void) {
    size_t l_v1;
    uint8_t *v1 = build_v1_theme(&l_v1, (int32_t)0xFFFFFFF0U, (int32_t)0xF4F4F4FFU,
                                 (int32_t)0x111111FFU, (int32_t)0x0066FFFFU, "Release", false, 0);
    AmApp *app = am_app_create(0); REQUIRE(app != NULL);
    REQUIRE(am_app_load_bytecode(app, v1, l_v1) == AM_OK); mount_viewport(app);
    for (int i = 0; i < 3; ++i) REQUIRE(tap_button(app, 103, 1) == AM_OK);
    CHECK_EQ(am_val_to_i59(app->committed_state), 3);
    am_app_destroy(app); free(v1);
    puts("[PASS] Release mode smoke verified (ALIEN_TOUCH_RELEASE excludes hot reload)");
}
#endif

int main(void) {
#ifndef ALIEN_TOUCH_RELEASE
    test_diff_state_and_minimal_patch();
    test_failed_verify_and_trap_rollback();
    test_schema_change_reset_fallback();
    test_repeated_reloads_and_ios_host_fuzz();
    test_amdp_apply_delta();
    test_hot_reload_live_auto_migrate();
    test_dev_tape_replay();
#else
    test_release_mode_smoke();
#endif
    if (g_fail != 0) {
        fprintf(stderr, "[FAIL] test_diff_reload_fuzz: %d failure(s) out of %llu checks\n",
                g_fail, (unsigned long long)g_checks);
        return EXIT_FAILURE;
    }
    printf("[PASS] test_diff_reload_fuzz: all %llu checks passed\n", (unsigned long long)g_checks);
    return EXIT_SUCCESS;
}
