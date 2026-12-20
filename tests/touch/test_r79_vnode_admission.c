/* tests/touch/test_r79_vnode_admission.c -- BugSwarm R79 (Opus-Rev2) C core side of
 * tests/touch/test_r79_vnode_admission.aln (VNode admission parity). */
#include "test_touch_bc_helper.h"

enum { NCASES = 59 };
static int g_case, g_frame;

#define N(a) ((uint32_t)(sizeof(a) / sizeof((a)[0])))
#define S(id, lit) {(id), (lit), (uint32_t)(sizeof(lit) - 1U)}
#define num(x) am_val_from_i59(x)

static AmVal node(AmExecCtx *ctx, int *err, int kind, int64_t key, int32_t w, int32_t h,
                  const AmTestScalar *ps, uint32_t np, const AmTestStrProp *ss, uint32_t ns,
                  const AmTestBind *bs, uint32_t nb, const AmVal *kids, uint32_t nk, AmVal extra) {
    return am_test_mk_vnode(ctx, err, kind, key, am_test_sty(w, h), ps, np, ss, ns, bs, nb, kids, nk, extra);
}

static AmVal button(AmExecCtx *ctx, int *err, const AmTestBind *bs, uint32_t nb) {
    const AmTestStrProp lbl[] = {S(AM_PROP_TEXT, "b")};
    return node(ctx, err, AM_VIEW_BUTTON, 1, 2560, 640, NULL, 0, lbl, 1, bs, nb, NULL, 0, AM_NIL);
}
static AmVal box(AmExecCtx *ctx, int *err, int64_t key, const AmTestScalar *ps, uint32_t np) {
    return node(ctx, err, AM_VIEW_BOX, key, 5120, 2560, ps, np, NULL, 0, NULL, 0, NULL, 0, AM_NIL);
}
static AmVal field(AmExecCtx *ctx, int *err, int64_t key, int64_t fid) {
    const AmTestScalar ps[] = {{AM_PROP_FIELD_ID, fid}};
    const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "x")};
    return node(ctx, err, AM_VIEW_TEXT_FIELD, key, 2560, 640, ps, 1, ss, 1, NULL, 0, NULL, 0, AM_NIL);
}
static AmVal scroll_node(AmExecCtx *ctx, int *err, int64_t tgt, int64_t seq,
                         const AmTestScalar *ps, uint32_t np, const AmTestStrProp *ss, uint32_t ns) {
    AmVal ex[] = {num(tgt), num(seq)};
    return node(ctx, err, AM_VIEW_SCROLL_VIEW, 1, 5120, 2560, ps, np, ss, ns, NULL, 0, NULL, 0,
                am_test_mk_vec(ctx, ex, 2, err));
}
static AmVal lazy_node(AmExecCtx *ctx, int *err, int kind, int64_t key, int32_t w, int32_t h,
                       int64_t lid, int64_t rows, int64_t tgt, int64_t seq,
                       const AmTestStrProp *ss, uint32_t ns, const AmVal *kids, uint32_t nk) {
    AmVal ex[] = {num(lid), num(rows), num(640), num(0), num(0), num(tgt), num(seq)};
    return node(ctx, err, kind, key, w, h, NULL, 0, ss, ns, NULL, 0, kids, nk, am_test_mk_vec(ctx, ex, 7, err));
}
static AmVal text_kids(AmExecCtx *ctx, int *err, const char *t, uint32_t tl, const AmVal *kids, uint32_t nk) {
    const AmTestStrProp ss[] = {{AM_PROP_TEXT, t, tl}};
    return node(ctx, err, AM_VIEW_TEXT, 1, 2560, 640, NULL, 0, ss, 1, NULL, 0, kids, nk, AM_NIL);
}
static AmVal vstack_p(AmExecCtx *ctx, int *err, const AmTestScalar *ps, uint32_t np,
                      const AmTestStrProp *ss, uint32_t ns, const AmVal *kids, uint32_t nk) {
    return node(ctx, err, AM_VIEW_VSTACK, 1, 5120, 2560, ps, np, ss, ns, NULL, 0, kids, nk, AM_NIL);
}

static const AmTestScalar k_dup_bg[] = {{AM_PROP_BG_RGBA, 1}, {AM_PROP_BG_RGBA, 2}};
static const AmTestScalar k_wide_z[] = {{AM_PROP_Z_INDEX, INT64_C(2147483648)}};
static const AmTestStrProp k_bad_label[] = {S(AM_PROP_A11Y_LABEL, "\xff")};

static AmVal label_over_dup(AmExecCtx *ctx, int *err) {
    AmVal kid = box(ctx, err, 1, k_dup_bg, 2);
    return vstack_p(ctx, err, NULL, 0, k_bad_label, 1, &kid, 1);
}
static AmVal wide_z_then_bad_text(AmExecCtx *ctx, int *err) {
    AmVal kids[2] = { box(ctx, err, 1, k_wide_z, 1), text_kids(ctx, err, "\xff", 1, NULL, 0) };
    return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2);
}

static AmVal case_row(AmExecCtx *ctx, int *err, int64_t idx) {
    if ((g_case == 57 || g_case == 58) && idx == 1) return text_kids(ctx, err, "\xff", 1, NULL, 0);
    switch (g_case) {
        case 41: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 0, -1, -1, 8, 0, 0, 0, k_bad_label, 1, NULL, 0);
        case 42: { const AmTestStrProp ss[] = {S(AM_PROP_A11Y_LABEL, "\xff"), S(AM_PROP_NATIVE_KIND, "map")};
                   return node(ctx, err, AM_VIEW_NATIVE, 0, -1, -1, NULL, 0, ss, N(ss), NULL, 0, NULL, 0, AM_NIL); }
        case 52: return label_over_dup(ctx, err);
        case 53: return wide_z_then_bad_text(ctx, err);
        case 57: return am_test_overflow_box(ctx, err, NULL, 0);
        case 58: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 0, -1, -1, 8, 0, 0, 0, NULL, 0, NULL, 0);
        default: return node(ctx, err, AM_VIEW_BOX, 0, -1, -1, NULL, 0, NULL, 0, NULL, 0, NULL, 0, AM_NIL);
    }
}

static AmVal case_root_r80(AmExecCtx *ctx, int *err) {
    AmVal kids[2];
    switch (g_case) {
        case 35: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, 0, 0, 0, 0, k_bad_label, 1, NULL, 0);
        case 36: return node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, NULL, 0, k_bad_label, 1, NULL, 0, NULL, 0, AM_NIL);
        case 37: return node(ctx, err, AM_VIEW_NATIVE, 1, 5120, 2560, NULL, 0, k_bad_label, 1, NULL, 0, NULL, 0, AM_NIL);
        case 38: { AmVal kid = box(ctx, err, 2, NULL, 0); const AmTestStrProp ss[] = {S(AM_PROP_NATIVE_KIND, "\xff")};
                   return node(ctx, err, AM_VIEW_NATIVE, 1, 5120, 2560, NULL, 0, ss, 1, NULL, 0, &kid, 1, AM_NIL); }
        case 39: kids[0] = text_kids(ctx, err, "\xff", 1, NULL, 0); kids[1] = box(ctx, err, 1, k_dup_bg, 2); return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2);
        case 40: kids[0] = am_test_overflow_box(ctx, err, NULL, 0); return text_kids(ctx, err, "\xff", 1, kids, 1);
        case 41: case 42: case 52: case 53: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, 7, 1, 0, 0, NULL, 0, NULL, 0);
        case 43: { const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "\xff")};
                   return node(ctx, err, AM_VIEW_TEXT, 1, -1, -1, NULL, 0, ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 44: return label_over_dup(ctx, err);
        case 45: return wide_z_then_bad_text(ctx, err);
        case 46: kids[0] = box(ctx, err, 1, k_wide_z, 1); return vstack_p(ctx, err, NULL, 0, k_bad_label, 1, kids, 1);
        case 47: kids[0] = text_kids(ctx, err, "\xff", 1, NULL, 0); return vstack_p(ctx, err, k_wide_z, 1, NULL, 0, kids, 1);
        case 48: kids[0] = am_test_overflow_box(ctx, err, NULL, 0); kids[1] = text_kids(ctx, err, "\xff", 1, NULL, 0); return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2);
        case 49: kids[0] = am_test_overflow_box(ctx, err, NULL, 0); kids[1] = box(ctx, err, 1, k_dup_bg, 2); return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2);
        case 50: kids[0] = am_test_overflow_box(ctx, err, NULL, 0); kids[1] = box(ctx, err, 1, k_wide_z, 1); return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2);
        case 51: return am_test_overflow_box(ctx, err, k_wide_z, 1);
        case 54: { AmVal cur = text_kids(ctx, err, "\xff", 1, NULL, 0);
                   for (int i = 0; i < 300; ++i) cur = node(ctx, err, AM_VIEW_BOX, 1, -1, -1, NULL, 0, NULL, 0, NULL, 0, &cur, 1, AM_NIL);
                   return cur; }
        case 55: { const AmTestStrProp ss[] = {S(AM_PROP_NATIVE_KIND, "map")};
                   return node(ctx, err, AM_VIEW_NATIVE, 1, 5120, 2560, NULL, 0, ss, 1, NULL, 0, NULL, 0, AM_NIL); }
        case 56: return am_test_overflow_box(ctx, err, NULL, 0);
        case 57: case 58: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, 7, 2, 0, 0, NULL, 0, NULL, 0);
        default: REQUIRE(false); return AM_NIL;
    }
}

static AmVal case_root(AmExecCtx *ctx, int *err) {
    const AmTestBind tap5[] = {{AM_EV_TAP, 5}}, tap0[] = {{AM_EV_TAP, 0}}, tap56[] = {{AM_EV_TAP, 5}, {AM_EV_TAP, 6}};
    const AmTestBind tap05[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 5}}, tap00[] = {{AM_EV_TAP, 0}, {AM_EV_TAP, 0}};
    switch (g_case) {
        case 0: { const AmTestScalar ps[] = {{AM_PROP_BG_RGBA, 5}, {AM_PROP_Z_INDEX, 2}}; return box(ctx, err, 1, ps, N(ps)); }
        case 1: { const AmTestScalar ps[] = {{AM_PROP_BG_RGBA, 5}, {AM_PROP_BG_RGBA, 6}}; return box(ctx, err, 1, ps, N(ps)); }
        case 2: { const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "a"), S(AM_PROP_TEXT, "b")};
                  return node(ctx, err, AM_VIEW_TEXT, 1, 2560, 640, NULL, 0, ss, N(ss), NULL, 0, NULL, 0, AM_NIL); }
        case 3: return button(ctx, err, tap56, N(tap56));
        case 4: return button(ctx, err, tap05, N(tap05));
        case 5: return button(ctx, err, tap0, N(tap0));
        case 6: return button(ctx, err, tap00, N(tap00));
        case 7: return g_frame == 0 ? button(ctx, err, tap5, 1) : g_frame == 1 ? button(ctx, err, tap0, 1) : button(ctx, err, NULL, 0);
        case 8: case 22: { AmTestBind bs[17]; uint32_t nb = g_case == 8 ? 17U : 16U;
                           for (uint32_t i = 0; i < nb; ++i) bs[i] = (AmTestBind){AM_EV_TAP, 0};
                           return button(ctx, err, bs, nb); }
        case 9: { AmTestScalar ps[65]; for (uint32_t i = 0; i < N(ps); ++i) ps[i] = (AmTestScalar){(int32_t)(1000 + i), 0};
                  return box(ctx, err, 1, ps, N(ps)); }
        case 10: { const AmTestScalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 999}}; return scroll_node(ctx, err, 0, 0, ps, 1, NULL, 0); }
        case 11: { const AmTestScalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 0}}; return scroll_node(ctx, err, 0, 0, ps, 1, NULL, 0); }
        case 12: { const AmTestScalar ps[] = {{AM_PROP_SCROLL_CONTENT_H, 5}}; return scroll_node(ctx, err, 0, 0, ps, 1, k_bad_label, 1); }
        case 13: { const AmTestScalar ps[] = {{AM_PROP_TEXT_REV, 3}}; return box(ctx, err, 1, ps, 1); }
        case 14: return field(ctx, err, 1, -5);
        case 15: return field(ctx, err, 1, g_frame == 0 ? -5 : INT64_C(4294967291));
        case 16: { AmVal kids[2] = { field(ctx, err, 1, -5), field(ctx, err, 2, INT64_C(4294967291)) };
                   return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2); }
        case 17: return field(ctx, err, 1, INT64_C(-2147483649));
        case 18: { const AmTestScalar ps[] = {{AM_PROP_BG_RGBA, g_frame == 0 ? -1 : INT64_C(4294967295)},
                                              {AM_PROP_BORDER_RGBA, g_frame == 0 ? INT64_C(4278190335) : -16776961}};
                   return box(ctx, err, 1, ps, N(ps)); }
        case 19: { AmVal kid = box(ctx, err, 2, NULL, 0); return text_kids(ctx, err, "t", 1, &kid, 1); }
        case 20: { AmVal kid = box(ctx, err, 2, NULL, 0); return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, 7, 0, 0, 0, NULL, 0, &kid, 1); }
        case 21: { AmVal kids[2] = { box(ctx, err, 1, k_dup_bg, 2), box(ctx, err, 1, NULL, 0) };
                   return vstack_p(ctx, err, NULL, 0, NULL, 0, kids, 2); }
        case 23: return field(ctx, err, 1, INT64_C(-2147483648));
        case 24: return field(ctx, err, 1, INT64_C(4294967296));
        case 25: { AmVal kid = box(ctx, err, 2, NULL, 0); return node(ctx, err, AM_VIEW_SPACER, 1, -1, -1, NULL, 0, NULL, 0, NULL, 0, &kid, 1, AM_NIL); }
        case 26: return scroll_node(ctx, err, -16, 0, NULL, 0, NULL, 0);
        case 27: return scroll_node(ctx, err, 0, INT64_C(4294967296), NULL, 0, NULL, 0);
        case 28: return scroll_node(ctx, err, 32, INT64_C(4294967295), NULL, 0, NULL, 0);
        case 29: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, 7, 0, -1, 0, NULL, 0, NULL, 0);
        case 30: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, 7, 0, 0, INT64_C(4294967296), NULL, 0, NULL, 0);
        case 31: return lazy_node(ctx, err, AM_VIEW_LAZY_LIST, 1, 5120, 2560, 7, 0, 32, INT64_C(4294967295), NULL, 0, NULL, 0);
        case 32: return lazy_node(ctx, err, AM_VIEW_BOX, 1, 5120, 2560, 7, 0, 0, 0, NULL, 0, NULL, 0);
        case 33: { AmVal ex[] = {num(0), num(0)};
                   return node(ctx, err, AM_VIEW_BOX, 1, 5120, 2560, NULL, 0, NULL, 0, NULL, 0, NULL, 0, am_test_mk_vec(ctx, ex, 2, err)); }
        case 34: { const AmTestStrProp ss[] = {S(AM_PROP_TEXT, "a"), S(AM_PROP_TEXT, "\xff")};
                   return node(ctx, err, AM_VIEW_TEXT, 1, 2560, 640, NULL, 0, ss, N(ss), NULL, 0, NULL, 0, AM_NIL); }
        default: return case_root_r80(ctx, err);
    }
}

static const int8_t k_exp_rc[NCASES] = {
      0,  -1,  -1,  -1,   0,   0,   0,   0,  -1,  -1,  -1,  -1, -24,  -1,   0,   0, -13,  -1,   0,  -1,
     -1,  -1,   0,   0,  -1,  -1,  -1,  -1,   0,  -1,  -1,   0,  -1,  -1, -24, -24, -24, -24, -24, -24,
    -24, -24, -24, -24,  -1,  -1,  -1, -24, -24,  -1,  -1,  -1,  -1,  -1, -24,   0,  -2, -24,  -1
};

static const char *expected_str(int c, int f, char tmp[16]) {
    static const char *k_btn5 = "0 414d42500100010001000000010000000600000001010000000502010000000300090100000064000100620b0100000002050000000c01000000000000000000000000190000800c0000";
    static const char *k_btn0 = "0 414d42500100010001000000010000000500000001010000000502010000000300090100000064000100620c01000000000000000000000000190000800c0000";
    static const char *k_fld5 = "0 414d4250010001000100000001000000070000000101000000060201000000030008010000000d000100000008010000001000fbffffff090100000064000100780c01000000000000000000000000190000800c0000";
    static const char *k_noop2 = "0 414d425001000000010000000200000000000000";
    if (k_exp_rc[c] != 0) { snprintf(tmp, 16, "%d ", (int)k_exp_rc[c]); return tmp; }
    if (c == 0) return "0 414d42500100010001000000010000000600000001010000000002010000000300080100000001000500000008010000000900020000000c01000000000000000000000000190000800c0000";
    if (c == 4 || (c == 7 && f == 0)) return k_btn5;
    if (c == 5 || c == 6 || c == 22) return k_btn0;
    if (c == 7 && f == 1) return "0 414d4250010000000100000002000000010000000b010000000200000000";
    if (c == 7 && f == 2) return "0 414d425001000000010000000300000000000000";
    if (c == 14 || (c == 15 && f == 0)) return k_fld5;
    if ((c == 15 || c == 18) && f == 1) return k_noop2;
    if (c == 18 && f == 0) return "0 414d4250010001000100000001000000060000000101000000000201000000030008010000000100ffffffff08010000000700ff0000ff0c01000000000000000000000000190000800c0000";
    if (c == 23) return "0 414d4250010001000100000001000000070000000101000000060201000000030008010000000d00010000000801000000100000000080090100000064000100780c01000000000000000000000000190000800c0000";
    if (c == 28) return "0 414d4250010001000100000001000000060000000101000000080201000000030008010000001100000000000c01000000000000000000000000190000800c00000f010000000000000000000000ffffffff";
    if (c == 31) return "0 414d425001000100010000000100000005000000010100000009020100000003000c01000000000000000000000000190000800c00000d01000000070000000000000000000000000000008002000000000000000000000000000000000000000000000000000000000000ffffffff";
    if (c == 55) return "0 414d42500100010001000000010000000500000001010000000c0201000000030009010000006c0003006d61700c01000000000000000000000000190000800c0000";
    return NULL;
}

static int app_view(AmExecCtx *ctx, AmVal st, AmVal *out) {
    (void)st;
    int err = AM_OK;
    AmVal root = case_root(ctx, &err);
    if (err != AM_OK) return err;
    *out = am_test_mk_vec(ctx, &root, 1, &err);
    return err;
}
static int app_row(AmExecCtx *ctx, AmVal st, int64_t list, int64_t idx, AmVal *out) {
    (void)st; (void)list;
    int err = AM_OK;
    *out = case_row(ctx, &err, idx);
    return err;
}

int main(void) {
    static const uint8_t nil_schema[] = {0, 0, 0};
    const AmAotVTable vt = {.abi_version = 1, .schema_desc = nil_schema, .schema_desc_len = sizeof(nil_schema),
                            .schema_hash = am_schema_hash(nil_schema, sizeof(nil_schema)),
                            .fn_init = am_test_aot_init_nil, .fn_update = am_test_aot_update_invalid,
                            .fn_view = app_view, .fn_render_row = app_row};
    size_t slab_size = am_app_required_bytes();
    void *slab = malloc(slab_size);
    char *line = malloc(2U * AM_PATCH_BUF_BYTES + 32U), want_tmp[16];
    REQUIRE(slab != NULL && line != NULL);
    bool print = getenv("R79_PRINT") != NULL;
    int fails = 0;
    for (g_case = 0; g_case < NCASES; ++g_case) {
        uint32_t prof = (g_case == 37 || g_case == 38 || g_case == 42 || g_case == 55) ? (uint32_t)AM_PROFILE_UI_V1
                                                                                       : (uint32_t)AM_PROFILE_LEGACY_V1;
        AmApp *app = am_app_init_with_config_profile(prof, 0, slab, slab_size, &AM_SLAB_MAX);
        REQUIRE(app != NULL && am_app_register_aot(app, &vt) == AM_OK);
        int nf = g_case == 7 ? 3 : (g_case == 15 || g_case == 18) ? 2 : 1;
        for (g_frame = 0; g_frame < nf; ++g_frame) {
            REQUIRE(am_turn_begin(app, AM_TK_STEP) == AM_OK);
            app->turn.vp.w = 6400; app->turn.vp.h = 3200; app->turn.vp.scale = 32;
            app->turn.measure_env_gen = (uint32_t)g_frame + 1U;
            AmPatchEnvelope patch;
            int rc = am_test_run_cell_turn(app, AM_NIL, false, false, &patch);
            bool ok = rc == AM_STATUS_PATCH_PENDING;
            int n = snprintf(line, 32, "%d ", ok ? AM_OK : rc);
            if (ok) {
                am_test_to_hex(line + n, patch.patch_bytes, patch.patch_len);
                REQUIRE(am_app_commit(app, patch.pending_token) == AM_OK);
            }
            if (print) printf("    \"%s\",\n", line);
            const char *want = expected_str(g_case, g_frame, want_tmp);
            if (!print && (want == NULL || strcmp(want, line) != 0)) {
                fprintf(stderr, "[FAIL] R79 case %d frame %d\n  want %s\n  got  %s\n", g_case, g_frame,
                        want ? want : "(none)", line);
                fails += 1;
            }
        }
        am_app_destroy(app);
    }
    free(line); free(slab);
    if (print) return EXIT_SUCCESS;
    printf("[%s] R79 C core VNode admission: %d cases, %d mismatches\n", fails == 0 ? "PASS" : "FAIL", NCASES, fails);
    return fails == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
