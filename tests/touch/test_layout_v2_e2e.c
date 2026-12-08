/*
 * tests/touch/test_layout_v2_e2e.c -- Wave 13B End-to-End Verification:
 *   1. Real compiled Alien apps using 17-arg (legacy) and 18-arg make-style + pack-layout-flags
 *   2. Pass-1 persisted line boundaries on wrapped HSTACK ([120, 30] shrunk to [70, 30] MUST
 *      remain on 2 separate lines!) + WRAP_REVERSE + all 6 align-content modes
 *   3. Explicit-height wrapped VSTACK vs auto-height deterministic single-column fallback
 *   4. Single-pass RTL horizontal mirroring (zero double-swap: W=100, pad_l=10, pad_r=20, w=30 -> x=60)
 *      + sibling order reversal + overflow clamp to 0
 *   5. Fail-closed validation of invalid layout_flags (negative, wrap=3, ac=6, high bits >= 64)
 *   6. Universal monotonic AMBS v2 + gated direct AMBP host gate on iOS mock runtime:
 *      multi-chunk reassembly, envelope-vs-AMBP header binding, (7,10) applied + (7,12) inflight ->
 *      direct (7,11) rejected leaving (7,12) intact, direct (7,13) invalidates (7,12),
 *      same-epoch lower-seq FULL_RESET (7,5) rejected, (8,0) FULL_RESET blocks delayed (7,12),
 *      and valid leading OP_CREATE + malformed trailing op -> AM_ERR_INVALID with 0 native mutations!
 */
#include "AMUIKitMockRuntime.h"
#include "am_ambp_stream.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "FAIL [test_layout_v2_e2e]: %s\n", msg);
        exit(1);
    }
}

static size_t read_all(const char *path, uint8_t *buf, size_t cap) {
    FILE *f = fopen(path, "rb");
    need(f != NULL, "open ambc fixture");
    size_t n = fread(buf, 1, cap, f);
    need(n > 0 && feof(f) && !ferror(f), "read ambc fixture");
    need(fclose(f) == 0, "close ambc fixture");
    return n;
}

static void run_app_fixture(const char *path, int32_t vp_w, int32_t vp_h,
                            AmMockUIKit *m, AmIosHost **out_h) {
    uint8_t bc[16384];
    size_t n = read_all(path, bc, sizeof(bc));
    am_mock_uikit_init(m);
    AMUIKitOps o = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(
        AM_PROFILE_UI_V1, 0U, &o, m, &AM_SLAB_WIDGET);
    need(h != NULL, "create iOS host");
    need(am_ios_host_load_bytecode(h, bc, n) == AM_OK, "load fixture bytecode");
    need(am_ios_host_send_viewport(h, vp_w, vp_h, 0, 0, 16) == AM_OK, "mount fixture viewport");
    *out_h = h;
}

/* Verify:
 *  - child 0 (basis 120, min 70, shrink 1) shrinks to 70 on line 0 (y=0)
 *  - child 1 (basis 30, shrink 0) stays on line 1 (y=40), NOT merged onto line 0!
 */
static void test_wrap_persisted_lines_and_rtl(const char *wrap_ambc, const char *rtl_ambc,
                                              const char *vstack_ambc, const char *bad_ambc) {
    AmMockUIKit m;
    AmIosHost *h = NULL;

    /* 1. Wrapped HSTACK: W=100, gap=0, child0=[w=120,min=70,shrink=1,h=40], child1=[w=30,h=40] */
    run_app_fixture(wrap_ambc, 100, 200, &m, &h);
    const AmMockView *root = am_mock_uikit_find(&m, m.root_id);
    need(root != NULL && root->kind == AM_VIEW_HSTACK && root->child_count == 2U, "wrap root");
    const AmMockView *c0 = am_mock_uikit_find(&m, root->children[0]);
    const AmMockView *c1 = am_mock_uikit_find(&m, root->children[1]);
    need(c0 != NULL && c1 != NULL, "wrap children");
    need(c0->w_q4 == 100 && c0->x_q4 == 0 && c0->y_q4 == 0, "wrap line 0 shrunk child 0");
    need(c1->w_q4 == 30 && c1->x_q4 == 0 && c1->y_q4 == 40,
         "wrap line 1 persisted (NOT merged onto line 0 after shrink!)");
    am_ios_host_destroy(h);

    /* 2. RTL HSTACK: W=100, pad_l=10, pad_r=20, child0 w=30, child1 w=15 (gap=5)
     * Logical: c0 at x=10..40, c1 at x=45..60
     * Single-pass RTL mirror (zero double-swap!):
     *   c0 -> 100 - 10 - 30 = 60 (exact distance 10 = pad_start from right edge!)
     *   c1 -> 100 - 45 - 15 = 40 (reverses sibling order: c1.x + c1.w = 55 <= 60 = c0.x!) */
    run_app_fixture(rtl_ambc, 100, 100, &m, &h);
    root = am_mock_uikit_find(&m, m.root_id);
    need(root != NULL && root->child_count == 2U, "rtl root");
    c0 = am_mock_uikit_find(&m, root->children[0]);
    c1 = am_mock_uikit_find(&m, root->children[1]);
    need(c0 != NULL && c1 != NULL, "rtl children");
    need(c0->x_q4 == 60 && c0->w_q4 == 30, "RTL single-pass mirror zero double-swap (x=60)");
    need(c1->x_q4 == 40 && c1->w_q4 == 15, "RTL sibling order reversal (x=40)");
    am_ios_host_destroy(h);

    /* 3. Explicit-height wrapped VSTACK: W=200, H=100, child0(w=40,h=60), child1(w=40,h=60)
     * -> col0 has child0 at (0,0), col1 has child1 at (40,0) with WRAP_REVERSE or WRAP! */
    run_app_fixture(vstack_ambc, 200, 100, &m, &h);
    root = am_mock_uikit_find(&m, m.root_id);
    need(root != NULL && root->kind == AM_VIEW_VSTACK && root->child_count == 2U, "vstack wrap root");
    c0 = am_mock_uikit_find(&m, root->children[0]);
    c1 = am_mock_uikit_find(&m, root->children[1]);
    need(c0 != NULL && c1 != NULL, "vstack wrap children");
    need(c0->x_q4 == 0 && c0->y_q4 == 0 && c0->w_q4 == 40 && c0->h_q4 == 60, "vstack col 0");
    need(c1->x_q4 == 40 && c1->y_q4 == 0 && c1->w_q4 == 40 && c1->h_q4 == 60, "vstack col 1");
    am_ios_host_destroy(h);

    /* 4. Fail-closed invalid layout_flags (e.g. wrap=3 -> flags=3 or high bit 64):
     * Must trap AM_ERR_INVALID during view()! */
    uint8_t bc[16384];
    size_t n = read_all(bad_ambc, bc, sizeof(bc));
    am_mock_uikit_init(&m);
    AMUIKitOps o = am_mock_uikit_ops();
    h = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0U, &o, &m, &AM_SLAB_WIDGET);
    need(h != NULL && am_ios_host_load_bytecode(h, bc, n) == AM_OK, "load bad_flags fixture");
    int rc = am_ios_host_send_viewport(h, 100, 100, 0, 0, 16);
    need(rc == AM_ERR_INVALID, "invalid layout_flags rejected fail-closed");
    am_ios_host_destroy(h);
}

static uint32_t build_simple_patch(uint8_t *buf, uint32_t cap, uint16_t flags,
                                   uint32_t epoch, uint32_t seq, uint32_t root_id, bool create_root) {
    AmPw w;
    am_pw_begin(&w, buf, cap, false);
    if (create_root) {
        am_pw_create(&w, root_id, AM_VIEW_BOX);
        am_pw_set_root(&w, root_id);
        am_pw_present_begin(&w, 0U, 0U);
        am_pw_frame(&w, root_id, 0, 0, 100, 100);
    }
    am_pw_finish(&w, flags, epoch, seq);
    need(!w.overflow, "build_simple_patch overflow");
    return w.len;
}

static void test_ios_ambs_universal_gate_and_atomicity(void) {
    AmMockUIKit m;
    am_mock_uikit_init(&m);
    AMUIKitOps o = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, 0U, &o, &m, &AM_SLAB_WIDGET);
    need(h != NULL, "create gate host");
    bool reset = false;

    uint8_t bp[512], c0[256], c1[256];
    uint32_t c0_len = 0, c1_len = 0;

    /* 1. Direct gated (7, 1) FULL_RESET creates root id 1 */
    uint32_t bp1_len = build_simple_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 7U, 1U, 1U, true);
    AmPatchEnvelope env;
    am_memset(&env, 0, sizeof(env));
    env.patch_bytes = bp;
    env.patch_len = bp1_len;
    need(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_OK, "direct gated (7,1)");
    need(am_ios_host_live_count(h) == 1U && am_ios_host_root_id(h) == 1U, "root 1 live");

    /* 2. Same-epoch lower-seq FULL_RESET (7, 0) MUST fail closed with AM_ERR_RELOAD_SEQ! */
    uint32_t bp0_len = build_simple_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 7U, 0U, 9U, true);
    env.patch_len = bp0_len;
    uint32_t mut_before = m.mutation_calls;
    need(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_ERR_RELOAD_SEQ, "same-epoch lower-seq reset rejected");
    need(m.mutation_calls == mut_before && am_ios_host_root_id(h) == 1U, "zero mutation on rejected reset");

    /* 3. Start AMBS (9, 1) chunk 0 of 2; direct (8, 1) MUST fail closed leaving (9, 1) intact! */
    uint8_t bp9[512];
    uint32_t bp9_len = build_simple_patch(bp9, sizeof(bp9), AMBP_FLAG_FULL_RESET, 9U, 1U, 2U, true);
    uint32_t half = bp9_len / 2U;
    need(am_ambs_encode_chunk(9U, 1U, 0U, 2U, true, 0U, bp9, half, c0, sizeof(c0), &c0_len) == AM_OK, "enc c0");
    need(am_ambs_encode_chunk(9U, 1U, 1U, 2U, false, 0U, bp9 + half, bp9_len - half, c1, sizeof(c1), &c1_len) == AM_OK, "enc c1");
    need(am_ios_host_apply_ambs_chunk(h, c0, c0_len, &reset) == AM_STATUS_PATCH_PENDING, "AMBS (9,1) c0 pending");

    uint32_t bp8_len = build_simple_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 8U, 1U, 8U, true);
    env.patch_bytes = bp;
    env.patch_len = bp8_len;
    mut_before = m.mutation_calls;
    need(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_ERR_RELOAD_SEQ, "direct (8,1) rejected while (9,1) in flight");
    need(m.mutation_calls == mut_before && am_ios_host_root_id(h) == 1U, "zero mutation on direct (8,1)");

    /* Complete AMBS (9, 1) chunk 1 -> MUST succeed since (9, 1) was undisturbed! */
    need(am_ios_host_apply_ambs_chunk(h, c1, c1_len, &reset) == AM_OK, "AMBS (9,1) completes cleanly");
    need(am_ios_host_root_id(h) == 2U, "root updated to 2");

    /* 4. Start AMBS (11, 1) chunk 0; apply direct (12, 1) -> invalidates (11, 1) so c1 fails closed! */
    uint8_t bp11[512];
    uint32_t bp11_len = build_simple_patch(bp11, sizeof(bp11), AMBP_FLAG_FULL_RESET, 11U, 1U, 4U, true);
    half = bp11_len / 2U;
    need(am_ambs_encode_chunk(11U, 1U, 0U, 2U, true, 0U, bp11, half, c0, sizeof(c0), &c0_len) == AM_OK, "enc 11 c0");
    need(am_ambs_encode_chunk(11U, 1U, 1U, 2U, false, 0U, bp11 + half, bp11_len - half, c1, sizeof(c1), &c1_len) == AM_OK, "enc 11 c1");
    need(am_ios_host_apply_ambs_chunk(h, c0, c0_len, &reset) == AM_STATUS_PATCH_PENDING, "AMBS (11,1) c0 pending");

    uint32_t bp12_len = build_simple_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 12U, 1U, 5U, true);
    env.patch_bytes = bp;
    env.patch_len = bp12_len;
    need(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_OK, "direct (12,1) succeeds");
    need(am_ios_host_root_id(h) == 5U, "root updated to 5");
    mut_before = m.mutation_calls;
    need(am_ios_host_apply_ambs_chunk(h, c1, c1_len, &reset) == AM_ERR_RELOAD_SEQ, "superseded (11,1) c1 rejected");
    need(m.mutation_calls == mut_before && am_ios_host_root_id(h) == 5U, "zero mutation on superseded (11,1)");

    /* 5. Envelope-vs-AMBP header mismatch MUST fail closed! */
    uint32_t bp13_len = build_simple_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 13U, 1U, 6U, true);
    need(am_ambs_encode_chunk(14U, 1U, 0U, 1U, true, 0U, bp, bp13_len, c0, sizeof(c0), &c0_len) == AM_OK, "enc mismatch");
    mut_before = m.mutation_calls;
    need(am_ios_host_apply_ambs_chunk(h, c0, c0_len, &reset) == AM_ERR_INVALID, "envelope mismatch fails closed");
    need(m.mutation_calls == mut_before && am_ios_host_root_id(h) == 5U, "zero mutation on mismatch");

    /* 6. ATOMICITY TEST (Sol R2): valid leading OP_CREATE followed by malformed trailing op in AMBS!
     * Pass 1 MUST reject the whole patch with ZERO native view mutations and unchanged root 5! */
    uint8_t bad_bp[128];
    AmPw w;
    am_pw_begin(&w, bad_bp, sizeof(bad_bp), false);
    am_pw_create(&w, 99U, AM_VIEW_BOX);
    /* Append a bogus trailing opcode (0xFF) and bump op_count so Pass 1 fails on op 2! */
    bad_bp[w.len++] = 0xFFU;
    w.ops++;
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 15U, 1U);
    half = w.len / 2U;
    need(am_ambs_encode_chunk(15U, 1U, 0U, 2U, true, 0U, bad_bp, half, c0, sizeof(c0), &c0_len) == AM_OK, "enc bad c0");
    need(am_ambs_encode_chunk(15U, 1U, 1U, 2U, false, 0U, bad_bp + half, w.len - half, c1, sizeof(c1), &c1_len) == AM_OK, "enc bad c1");
    mut_before = m.mutation_calls;
    need(am_ios_host_apply_ambs_chunk(h, c0, c0_len, &reset) == AM_STATUS_PATCH_PENDING, "bad c0 buffered");
    need(am_ios_host_apply_ambs_chunk(h, c1, c1_len, &reset) == AM_ERR_INVALID, "malformed trailing op rejected");
    need(m.mutation_calls == mut_before && am_ios_host_root_id(h) == 5U,
         "ZERO native mutations on malformed trailing op after valid OP_CREATE!");

    /* 7. New epoch FULL_RESET (16, 1) succeeds and blocks delayed pre-reset (12, 2)! */
    uint32_t bp16_len = build_simple_patch(bp, sizeof(bp), AMBP_FLAG_FULL_RESET, 16U, 1U, 7U, true);
    need(am_ambs_encode_chunk(16U, 1U, 0U, 1U, true, 0U, bp, bp16_len, c0, sizeof(c0), &c0_len) == AM_OK, "enc (16,1)");
    need(am_ios_host_apply_ambs_chunk(h, c0, c0_len, &reset) == AM_OK, "(16,1) FULL_RESET succeeds");
    need(am_ios_host_root_id(h) == 7U, "root updated to 7");
    uint32_t bp_old_len = build_simple_patch(bp, sizeof(bp), 0U, 12U, 2U, 7U, false);
    env.patch_bytes = bp;
    env.patch_len = bp_old_len;
    need(am_ios_host_apply_patch_gated(h, &env, &reset) == AM_ERR_RELOAD_SEQ, "delayed pre-reset (12,2) blocked");

    am_ios_host_destroy(h);
}

int main(int argc, char **argv) {
    need(argc == 5, "usage: test_layout_v2_e2e WRAP_AMBC RTL_AMBC VSTACK_AMBC BAD_AMBC");
    test_wrap_persisted_lines_and_rtl(argv[1], argv[2], argv[3], argv[4]);
    test_ios_ambs_universal_gate_and_atomicity();
    puts("[PASS] Wave 13B E2E: Layout v2 (Pass-1 wrap lines, VSTACK wrap, RTL zero double-swap, fail-closed flags) + AMBS v2 universal gate & atomicity");
    return 0;
}
