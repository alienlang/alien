/* tests/touch/test_r79_aot_branch_work.c -- Round 79 VM == AOT branch metering parity. */
#include "test_touch_bc_helper.h"

extern const AmAotVTable r79_case_reset_vtable, r79_case_reset_ctl_vtable, r79_case_direct_vtable;
extern const AmAotVTable r79_match_work_vtable, r79_match_work_ctl_vtable, r79_pred_work_vtable;
extern const AmAotVTable r79_pred_work_ctl_vtable, r79_branch_shapes_vtable;

int main(int argc, char **argv) {
    static const struct { const char *name; const AmAotVTable *vt; int want_rc; int64_t want_st; } k_fx[] = {
        { "case_reset", &r79_case_reset_vtable, AM_ERR_FUEL, 0 },
        { "case_reset_ctl", &r79_case_reset_ctl_vtable, AM_ERR_INVALID, 0 },
        { "case_direct", &r79_case_direct_vtable, AM_ERR_FUEL, 0 },
        { "match_work", &r79_match_work_vtable, AM_ERR_FUEL, 0 },
        { "match_work_ctl", &r79_match_work_ctl_vtable, AM_OK, 20047 },
        { "pred_work", &r79_pred_work_vtable, AM_ERR_FUEL, 0 },
        { "pred_work_ctl", &r79_pred_work_ctl_vtable, AM_OK, 47 },
        { "branch_shapes", &r79_branch_shapes_vtable, AM_OK, 76 },
    };
    if (argc != 2) { fprintf(stderr, "usage: %s SCRATCH_DIR\n", argv[0]); return 2; }
    int fails = 0;
    for (size_t i = 0; i < sizeof(k_fx) / sizeof(k_fx[0]); ++i) {
        char path[512]; size_t n = 0;
        snprintf(path, sizeof(path), "%s/%s.ambc", argv[1], k_fx[i].name);
        uint8_t *ambc = am_test_slurp(path, AM_BC_MAX_BYTES, &n);
        if (!ambc) { printf("[FAIL] %s: cannot read %s\n", k_fx[i].name, path); fails++; continue; }
        AmApp *vm = am_app_create(0U), *aot = am_app_create(0U);
        int vr = vm ? am_app_load_bytecode(vm, ambc, n) : AM_ERR_OOM;
        int ar = aot ? am_app_register_aot(aot, k_fx[i].vt) : AM_ERR_OOM;
        int64_t vs = 0, as = 0;
        bool vo = vr == AM_OK && am_val_get_i64(vm->committed_state, &vs);
        bool ao = ar == AM_OK && am_val_get_i64(aot->committed_state, &as);
        bool wo = k_fx[i].want_rc == AM_OK;
        bool ok = vr == k_fx[i].want_rc && ar == k_fx[i].want_rc && vo == wo && ao == wo &&
                  (!wo || (vs == k_fx[i].want_st && as == k_fx[i].want_st));
        printf("[%s] %s: VM rc=%d state=%lld, AOT rc=%d state=%lld\n",
               ok ? "PASS" : "FAIL", k_fx[i].name, vr, (long long)vs, ar, (long long)as);
        if (!ok) fails++;
        am_app_destroy(vm); am_app_destroy(aot); free(ambc);
    }
    if (fails == 0) printf("R79_ALL_PASS\n");
    return fails == 0 ? 0 : 1;
}
