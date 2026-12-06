/*
 * tests/mobile/test_r79_aot_branch_work.c -- Round 79 VM == AOT branch metering parity.
 *
 * Each fixture's init() exhausts the 1,000,000-unit work budget at (or just before) a
 * branch test: a `case` key comparison, a `match` constructor-tag test, or a struct
 * predicate. The AMBC VM traps AM_ERR_FUEL at the CMP_EQ that runs out of work, so the
 * release AOT must charge the same work unit at the same test and stop there, instead of
 * swallowing the failed comparison and running a default branch (which then reported
 * AM_ERR_INVALID or a value). Control fixtures run one budget step earlier and must agree
 * on the same non-trapping result. The last fixture checks that a wildcard-only `match`
 * and a default-only `case` build under -Wall -Wextra -Werror.
 *
 * Usage: test_r79_aot_branch_work SCRATCH_DIR (holding the fixture .ambc files).
 */
#include <stdio.h>
#include <stdlib.h>
#include "am_runtime.h"

extern const AmAotVTable r79_case_reset_vtable;
extern const AmAotVTable r79_case_reset_ctl_vtable;
extern const AmAotVTable r79_case_direct_vtable;
extern const AmAotVTable r79_match_work_vtable;
extern const AmAotVTable r79_match_work_ctl_vtable;
extern const AmAotVTable r79_pred_work_vtable;
extern const AmAotVTable r79_pred_work_ctl_vtable;
extern const AmAotVTable r79_branch_shapes_vtable;

typedef struct {
    const char *name;
    const AmAotVTable *vt;
    int want_rc;
    int64_t want_state;
} R79Fixture;

static const R79Fixture R79_FIXTURES[] = {
    { "case_reset", &r79_case_reset_vtable, AM_ERR_FUEL, 0 },
    { "case_reset_ctl", &r79_case_reset_ctl_vtable, AM_ERR_INVALID, 0 },
    { "case_direct", &r79_case_direct_vtable, AM_ERR_FUEL, 0 },
    { "match_work", &r79_match_work_vtable, AM_ERR_FUEL, 0 },
    { "match_work_ctl", &r79_match_work_ctl_vtable, AM_OK, 20047 },
    { "pred_work", &r79_pred_work_vtable, AM_ERR_FUEL, 0 },
    { "pred_work_ctl", &r79_pred_work_ctl_vtable, AM_OK, 47 },
    { "branch_shapes", &r79_branch_shapes_vtable, AM_OK, 76 },
};

/* Read a whole file into a fresh heap buffer. */
static uint8_t *r79_slurp(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (f == NULL) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long n = ftell(f);
    if (n < 0 || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return NULL; }
    uint8_t *buf = malloc((size_t)n + 1U);
    if (buf == NULL || fread(buf, 1, (size_t)n, f) != (size_t)n) {
        free(buf);
        fclose(f);
        return NULL;
    }
    fclose(f);
    *out_len = (size_t)n;
    return buf;
}

/* Run init() once per engine and require both to match the fixture's expected outcome. */
static int r79_check(const char *dir, const R79Fixture *fx) {
    char path[512];
    snprintf(path, sizeof(path), "%s/%s.ambc", dir, fx->name);
    size_t n = 0;
    uint8_t *ambc = r79_slurp(path, &n);
    if (ambc == NULL) {
        printf("[FAIL] %s: cannot read %s\n", fx->name, path);
        return 1;
    }
    AmApp *vm = am_app_create(0U);
    AmApp *aot = am_app_create(0U);
    int vm_rc = vm != NULL ? am_app_load_bytecode(vm, ambc, n) : AM_ERR_OOM;
    int aot_rc = aot != NULL ? am_app_register_aot(aot, fx->vt) : AM_ERR_OOM;
    int64_t vm_state = 0, aot_state = 0;
    bool vm_ok = vm_rc == AM_OK && am_val_get_i64(vm->committed_state, &vm_state);
    bool aot_ok = aot_rc == AM_OK && am_val_get_i64(aot->committed_state, &aot_state);
    bool want_ok = fx->want_rc == AM_OK;
    bool pass = vm_rc == fx->want_rc && aot_rc == fx->want_rc && vm_ok == want_ok && aot_ok == want_ok &&
                (!want_ok || (vm_state == fx->want_state && aot_state == fx->want_state));
    printf("[%s] %s: VM rc=%d state=%lld, AOT rc=%d state=%lld (want rc=%d state=%lld)\n",
           pass ? "PASS" : "FAIL", fx->name, vm_rc, (long long)vm_state, aot_rc, (long long)aot_state,
           fx->want_rc, (long long)fx->want_state);
    if (vm != NULL) am_app_destroy(vm);
    if (aot != NULL) am_app_destroy(aot);
    free(ambc);
    return pass ? 0 : 1;
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: %s SCRATCH_DIR\n", argv[0]);
        return 2;
    }
    int fails = 0;
    for (size_t i = 0; i < sizeof(R79_FIXTURES) / sizeof(R79_FIXTURES[0]); ++i) {
        fails += r79_check(argv[1], &R79_FIXTURES[i]);
    }
    if (fails == 0) printf("R79_ALL_PASS\n");
    return fails == 0 ? 0 : 1;
}
