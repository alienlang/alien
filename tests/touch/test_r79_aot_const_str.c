/* tests/touch/test_r79_aot_const_str.c -- BugSwarm R79 AOT string-literal interning parity. */
#include "test_touch_bc_helper.h"

extern const AmAotVTable r79_str_loop_vtable;

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "Usage: test_r79_aot_const_str SCRATCH_DIR\n"); return 2; }
    char path[512]; size_t n = 0;
    snprintf(path, sizeof(path), "%s/str_loop.ambc", argv[1]);
    uint8_t *ambc = am_test_slurp(path, AM_BC_MAX_BYTES, &n);
    if (!ambc) { printf("[FAIL] cannot read %s\n", path); return 1; }
    int fail = 0;
    const AmEvRec vp_rec = { .kind = AM_EV_VIEWPORT, .timestamp_ms = 1U, .arg0 = 32, .arg1 = 390 * 16,
                             .arg2 = 844 * 16, .arg3 = 44 * 16, .arg4 = 34 * 16, .aux_seq = 1U };
    for (int round = 0; round < 2; ++round) {
        AmApp *vm = am_app_create_with_config(0U, &AM_SLAB_WIDGET);
        AmApp *aot = am_app_create_with_config(0U, &AM_SLAB_WIDGET);
        int vm_rc = vm ? am_app_load_bytecode(vm, ambc, n) : AM_ERR_OOM;
        int aot_rc = aot ? am_app_register_aot(aot, &r79_str_loop_vtable) : AM_ERR_OOM;
        if (vm_rc != AM_OK || aot_rc != AM_OK) { printf("[FAIL] round=%d init %d/%d\n", round, vm_rc, aot_rc); fail++; }
        else {
            AmPatchEnvelope vp, ap;
            int v1 = am_test_step_rec_fixed(vm, &vp_rec, &vp), a1 = am_test_step_rec_fixed(aot, &vp_rec, &ap);
            if (v1 != AM_OK || a1 != AM_OK || vp.patch_len != ap.patch_len || memcmp(vp.patch_bytes, ap.patch_bytes, vp.patch_len))
                { printf("[FAIL] round=%d viewport %d/%d\n", round, v1, a1); fail++; }
            uint32_t rid = am_tree_nodes(vm->tree_buf[vm->tree_active])[am_tree_hdr(vm->tree_buf[vm->tree_active])->main_root - 1U].node_id;
            AmEvRec tap_rec = { .kind = AM_EV_TAP, .target_node_id = rid, .handler_id = 10U, .timestamp_ms = 2U };
            for (int t = 0; t < 4 && !fail; ++t) {
                int vt = am_test_step_rec_fixed(vm, &tap_rec, &vp), at = am_test_step_rec_fixed(aot, &tap_rec, &ap);
                if (vt != AM_OK || at != AM_OK || vp.patch_len != ap.patch_len || memcmp(vp.patch_bytes, ap.patch_bytes, vp.patch_len))
                    { printf("[FAIL] round=%d tap=%d %d/%d\n", round, t, vt, at); fail++; }
            }
            AmAppStats st; am_app_get_stats(aot, &st);
            int oob_err = 0; const uint8_t sample[2] = { 'o', 'k' }; aot->ctx.trap = 0;
            (void)am_rt_const_str(&aot->ctx, aot->cfg.bc_max_strs, sample, 2U, &oob_err);
            if (st.frame_arena_peak > 16384U || oob_err != AM_ERR_OOM || aot->ctx.trap != AM_ERR_OOM)
                { printf("[FAIL] round=%d peak=%u oob=%d/%d\n", round, st.frame_arena_peak, oob_err, aot->ctx.trap); fail++; }
            else if (!fail)
                printf("[PASS] round=%d VM==AOT 20k-iter const-str loop on AM_SLAB_WIDGET (AOT frame_peak=%u B, code_str_arena=%zu B, OOB fail-closed OK)\n",
                       round, st.frame_arena_peak, aot->code[aot->code_active].str_arena.used);
        }
        am_app_destroy(vm); am_app_destroy(aot);
    }
    free(ambc);
    return fail == 0 ? 0 : 1;
}
