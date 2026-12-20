/* tests/touch/test_r79_aot_str_pool.c -- BugSwarm R79 VM == AOT string-literal pool tier admission. */
#include "test_touch_bc_helper.h"

extern const AmAotVTable pool601_vtable, bytes10_vtable, big10_vtable;

static int step_vp(AmApp *app, AmPatchEnvelope *p) {
    AmEvRec rec = { .kind = AM_EV_VIEWPORT, .timestamp_ms = 1U, .arg0 = 32, .arg1 = 390 * 16, .arg2 = 844 * 16, .aux_seq = 1U };
    return am_test_step_rec_fixed(app, &rec, p);
}

static int step_tap(AmApp *app, AmPatchEnvelope *p) {
    const AmTreeHdr *th = am_tree_hdr(app->tree_buf[app->tree_active]);
    if (th->main_root == 0U) return AM_ERR_INVALID;
    AmEvRec rec = { .kind = AM_EV_TAP, .timestamp_ms = 2U, .handler_id = 10U,
                    .target_node_id = am_tree_nodes(app->tree_buf[app->tree_active])[th->main_root - 1U].node_id,
                    .arg3 = (int32_t)app->committed_view_epoch, .arg3_u = app->committed_view_epoch };
    return am_test_step_rec_fixed(app, &rec, p);
}

static int check_case(const char *name, const AmSlabConfig *cfg, const uint8_t *ambc, size_t n,
                      const AmAotVTable *vt, int want_vm, int want_aot, int taps) {
    AmApp *vm = am_app_create_with_config(0U, cfg), *aot = am_app_create_with_config(0U, cfg);
    if (!vm || !aot) { am_app_destroy(vm); am_app_destroy(aot); return 1; }
    int vl = am_app_load_bytecode(vm, ambc, n), al = am_app_register_aot(aot, vt), fail = 0;
    if (vl != want_vm || al != want_aot) {
        int turns = 0, as = al; AmPatchEnvelope p;
        if (al == AM_OK) {
            for (as = step_vp(aot, &p); as == AM_OK && turns <= taps; ++turns)
                if (turns < taps) as = step_tap(aot, &p);
        }
        printf("[FAIL] %s: VM=%d AOT=%d (turns=%d next=%d), want %d/%d\n", name, vl, al, turns, as, want_vm, want_aot);
        fail = 1;
    } else if (want_vm == AM_OK) {
        AmPatchEnvelope vp, ap;
        for (int i = 0; i <= taps; ++i) {
            int vs = i == 0 ? step_vp(vm, &vp) : step_tap(vm, &vp);
            int as = i == 0 ? step_vp(aot, &ap) : step_tap(aot, &ap);
            if (vs != AM_OK || as != AM_OK || vp.patch_len != ap.patch_len || memcmp(vp.patch_bytes, ap.patch_bytes, vp.patch_len)) {
                printf("[FAIL] %s: turn %d VM=%d AOT=%d\n", name, i, vs, as); fail = 1; break;
            }
        }
        if (!fail && taps > 0 && vm->code[vm->code_active].str_arena.used != aot->code[aot->code_active].str_arena.used) {
            printf("[FAIL] %s: literal arena mismatch\n", name); fail = 1;
        }
    }
    if (!fail) printf("[PASS] %s (bc_max_strs=%u, arena=%u): VM=%d AOT=%d\n", name, cfg->bc_max_strs, cfg->code_str_arena_bytes, vl, al);
    am_app_destroy(vm); am_app_destroy(aot);
    return fail;
}

static size_t read_fx(const char *dir, const char *name, uint8_t **buf) {
    char path[512]; size_t n = 0;
    snprintf(path, sizeof(path), "%s/%s.ambc", dir, name);
    *buf = am_test_slurp(path, AM_BC_MAX_BYTES, &n);
    if (!*buf) { printf("[FAIL] cannot read %s\n", path); return 0; }
    return n;
}

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "usage: test_r79_aot_str_pool SCRATCH_DIR\n"); return 2; }
    uint8_t *pool = NULL, *bytes = NULL, *big = NULL;
    size_t pn = read_fx(argv[1], "pool601", &pool), bn = read_fx(argv[1], "bytes10", &bytes), gn = read_fx(argv[1], "big10", &big);
    int fail = (!pn || !bn || !gn) ? 1 : 0;
    if (!fail) {
        fail += check_case("pool601 on AM_SLAB_WIDGET", &AM_SLAB_WIDGET, pool, pn, &pool601_vtable, AM_ERR_VERIFY, AM_ERR_VERIFY, 0);
        fail += check_case("pool601 on AM_SLAB_COMPACT", &AM_SLAB_COMPACT, pool, pn, &pool601_vtable, AM_OK, AM_OK, 0);
        AmApp *vm = am_app_create_with_config(0U, &AM_SLAB_COMPACT);
        uint32_t f = (vm && am_app_load_bytecode(vm, bytes, bn) == AM_OK) ? (uint32_t)vm->code[vm->code_active].str_arena.used : 0U;
        am_app_destroy(vm);
        if (f <= 4096U) { printf("[FAIL] bytes10 footprint %u B\n", f); fail++; }
        else {
            AmSlabConfig exact = AM_SLAB_WIDGET, short8 = AM_SLAB_WIDGET, kib4 = AM_SLAB_WIDGET;
            exact.code_str_arena_bytes = f; short8.code_str_arena_bytes = f - 8U; kib4.code_str_arena_bytes = 4096U;
            fail += check_case("bytes10 on WIDGET, arena = footprint", &exact, bytes, bn, &bytes10_vtable, AM_OK, AM_OK, 10);
            fail += check_case("bytes10 on WIDGET, arena = footprint - 8", &short8, bytes, bn, &bytes10_vtable, AM_ERR_OOM, AM_ERR_OOM, 10);
            fail += check_case("bytes10 on WIDGET, 4 KiB arena", &kib4, bytes, bn, &bytes10_vtable, AM_ERR_OOM, AM_ERR_OOM, 10);
        }
        fail += check_case("big10 on AM_SLAB_WIDGET", &AM_SLAB_WIDGET, big, gn, &big10_vtable, AM_ERR_VERIFY, AM_ERR_OOM, 10);
    }
    free(pool); free(bytes); free(big);
    return fail == 0 ? 0 : 1;
}
