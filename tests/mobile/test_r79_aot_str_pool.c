/*
 * tests/mobile/test_r79_aot_str_pool.c -- BugSwarm R79 (Opus-Rev2) VM == AOT admission of a module whose
 * string-literal pool exceeds the code slot's tier budgets: the literal count (cfg.bc_max_strs) and the
 * literal arena bytes (cfg.code_str_arena_bytes).
 *
 * 93535d9bf interns AOT string literals in per-slot slots strs[0..bc_max_strs) of slot->str_arena. The VM rejects
 * such a module when it is loaded (am_vm_load_slot: str_count > bc_max_strs is AM_ERR_VERIFY, then allocating
 * every literal into str_arena fails with AM_ERR_OOM once their 8 + align8(len) footprints pass
 * code_str_arena_bytes), before any user code. am_app_register_aot accepted the AOT build, and whichever later
 * turn first evaluated literal #512, or the literal whose footprint overflowed the arena, trapped AM_ERR_OOM
 * mid-session (a literal used only in a rare branch failed hours into a session). The generated init wrapper
 * now reserves the module's pool, count and arena bytes, through am_rt_const_str_reserve, so registration
 * fails with the VM's verdict. Within both budgets the engines boot and emit byte-identical patches.
 *
 * Fixtures (written to SCRATCH by tests/mobile/test_r79_aot_str_pool.aln, AMBC plus the AOT C11 linked here):
 *   pool601  601 distinct literals: over WIDGET's 512 slots (AM_ERR_VERIFY), within COMPACT's 2,048;
 *   bytes10  ten 991 B literals plus "none" behind a TAP counter, so each turn interns one more literal: the
 *            VM's footprint F (measured on COMPACT) fits a WIDGET copy whose arena is exactly F bytes, and both
 *            engines fail with AM_ERR_OOM on F - 8 (one alignment unit short) and on a 4 KiB arena;
 *   big10    ten 4,000 B literals on stock WIDGET: a 40 KiB footprint against its 32 KiB arena. The VM's own
 *            32 KiB bc_max_bytes limit refuses that AMBC first (AM_ERR_VERIFY; AOT code has no bytecode), the
 *            AOT build now fails registration with the arena verdict (AM_ERR_OOM) instead of trapping after
 *            eight literals.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "am_runtime.h"

extern const AmAotVTable pool601_vtable;
extern const AmAotVTable bytes10_vtable;
extern const AmAotVTable big10_vtable;

/* Reads a whole file; NULL on any error. */
static uint8_t *slurp(const char *path, size_t *out_len) {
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

/* Runs one turn carrying rec to commit, answering any text measurement; returns its status. */
static int step(AmApp *app, const AmEvRec *rec, AmPatchEnvelope *p) {
    uint8_t ev[256];
    int h = am_amev_write_header(ev, sizeof(ev), 0U, app->committed_view_epoch, app->committed_frame_seq, 1U);
    if (h < 0) return h;
    int r = am_amev_write_record(ev + (size_t)h, sizeof(ev) - (size_t)h, rec);
    if (r < 0) return r;
    AmMeasureEnvelope m;
    memset(p, 0, sizeof(*p));
    memset(&m, 0, sizeof(m));
    int rc = am_app_step(app, ev, (size_t)(h + r), p, &m);
    for (int round = 0; rc == AM_STATUS_MEASURE_PENDING && round < 16; ++round) {
        uint32_t n = am_rd_u32(m.ammq_bytes + 20U);
        uint8_t mr[AM_AMMR_HDR_SIZE + 12U * 32U];
        if (n > 32U) return AM_ERR_INVALID;
        int mh = am_ammr_write_header(mr, sizeof(mr), m.round, m.pending_token, m.measure_env_gen, n);
        if (mh < 0) return mh;
        size_t q = AM_AMMQ_HDR_SIZE;
        for (uint32_t i = 0; i < n; ++i) {
            uint16_t tlen = am_rd_u16(m.ammq_bytes + q + 18U);
            am_wr_u32(mr + AM_AMMR_HDR_SIZE + i * 12U, am_rd_u32(m.ammq_bytes + q));
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 4U, (int32_t)(tlen * 128U));
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 8U, 280);
            q += 20U + tlen;
        }
        rc = am_app_provide_measures(app, m.pending_token, mr, AM_AMMR_HDR_SIZE + 12U * n, p, &m);
    }
    if (rc == AM_STATUS_PATCH_PENDING) return am_app_commit(app, p->pending_token);
    return rc;
}

/* Runs one 390 x 844 pt viewport turn to commit; returns its status. */
static int step_viewport(AmApp *app, AmPatchEnvelope *p) {
    AmEvRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_VIEWPORT;
    rec.timestamp_ms = 1U;
    rec.arg0 = 32;
    rec.arg1 = 390 * 16;
    rec.arg2 = 844 * 16;
    rec.aux_seq = 1U;
    return step(app, &rec, p);
}

/* Taps the committed main root through its handler 10 (the byte fixtures' counter) in the committed view epoch, so
 * update runs; returns the turn status. */
static int step_tap(AmApp *app, AmPatchEnvelope *p) {
    const AmTreeHdr *th = am_tree_hdr(app->tree_buf[app->tree_active]);
    if (th->main_root == 0U) return AM_ERR_INVALID;
    AmEvRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_TAP;
    rec.target_node_id = am_tree_nodes(app->tree_buf[app->tree_active])[th->main_root - 1U].node_id;
    rec.handler_id = 10U;
    rec.timestamp_ms = 2U;
    rec.arg3 = (int32_t)app->committed_view_epoch;
    rec.arg3_u = app->committed_view_epoch;
    return step(app, &rec, p);
}

/* Drives the viewport turn and then up to taps taps (one more literal each); returns the first failing status
 * (AM_OK if none) and stores how many turns committed. */
static int drive(AmApp *app, int taps, int *turns) {
    AmPatchEnvelope p;
    int rc = step_viewport(app, &p);
    *turns = 0;
    for (int i = 0; rc == AM_OK; ++i) {
        *turns += 1;
        if (i == taps) break;
        rc = step_tap(app, &p);
    }
    return rc;
}

/* Viewport plus taps taps on both engines, comparing every patch; returns the failure count. */
static int lockstep(const char *name, AmApp *vm, AmApp *aot, int taps) {
    AmPatchEnvelope vp, ap;
    for (int i = 0; i <= taps; ++i) {
        int vs = i == 0 ? step_viewport(vm, &vp) : step_tap(vm, &vp);
        int as = i == 0 ? step_viewport(aot, &ap) : step_tap(aot, &ap);
        if (vs != AM_OK || as != AM_OK || vp.patch_len != ap.patch_len ||
            memcmp(vp.patch_bytes, ap.patch_bytes, vp.patch_len) != 0) {
            printf("[FAIL] %s: turn %d VM=%d AOT=%d (patch %u vs %u bytes)\n", name, i, vs, as, vp.patch_len,
                   ap.patch_len);
            return 1;
        }
    }
    return 0;
}

/* Loads the VM and AOT builds of one fixture on one tier and checks both load verdicts (and, when both boot,
 * taps + 1 byte-identical turns); returns the failure count. */
static int check(const char *name, const AmSlabConfig *cfg, const uint8_t *ambc, size_t n, const AmAotVTable *vt,
                 int want_vm, int want_aot, int taps) {
    AmApp *vm = am_app_create_with_config(0U, cfg);
    AmApp *aot = am_app_create_with_config(0U, cfg);
    if (vm == NULL || aot == NULL) {
        printf("[FAIL] %s: app allocation failed\n", name);
        am_app_destroy(vm);
        am_app_destroy(aot);
        return 1;
    }
    int vl = am_app_load_bytecode(vm, ambc, n);
    int al = am_app_register_aot(aot, vt);
    int fail = 0;
    if (vl != want_vm || al != want_aot) {
        int turns = 0;
        int as = al == AM_OK ? drive(aot, taps, &turns) : al;
        printf("[FAIL] %s (bc_max_strs=%u, code_str_arena_bytes=%u): VM load=%d, AOT register=%d (AOT then "
               "committed %d turn(s), next status %d), want VM %d and AOT %d\n", name, cfg->bc_max_strs,
               cfg->code_str_arena_bytes, vl, al, turns, as, want_vm, want_aot);
        fail = 1;
    } else if (want_vm == AM_OK) {
        fail = lockstep(name, vm, aot, taps);
        uint64_t vu = vm->code[vm->code_active].str_arena.used, au = aot->code[aot->code_active].str_arena.used;
        if (fail == 0 && taps > 0 && vu != au) {
            printf("[FAIL] %s: literal arena VM %llu B != AOT %llu B after every literal\n", name,
                   (unsigned long long)vu, (unsigned long long)au);
            fail = 1;
        }
    }
    if (fail == 0) {
        printf("[PASS] %s (bc_max_strs=%u, code_str_arena_bytes=%u): VM load %d, AOT register %d%s\n", name,
               cfg->bc_max_strs, cfg->code_str_arena_bytes, vl, al,
               want_vm == AM_OK ? ", byte-identical turns" : "");
    }
    am_app_destroy(vm);
    am_app_destroy(aot);
    return fail;
}

/* The VM's literal arena footprint of a fixture (all its literals, loaded on COMPACT); 0 on failure. */
static uint32_t vm_footprint(const uint8_t *ambc, size_t n) {
    AmApp *vm = am_app_create_with_config(0U, &AM_SLAB_COMPACT);
    uint32_t used = 0;
    if (vm != NULL && am_app_load_bytecode(vm, ambc, n) == AM_OK) {
        used = (uint32_t)vm->code[vm->code_active].str_arena.used;
    }
    am_app_destroy(vm);
    return used;
}

/* A copy of AM_SLAB_WIDGET whose per-slot literal arena holds bytes. */
static AmSlabConfig widget_arena(uint32_t bytes) {
    AmSlabConfig c = AM_SLAB_WIDGET;
    c.code_str_arena_bytes = bytes;
    return c;
}

/* Reads SCRATCH/<name>.ambc into *buf; returns its length (0 and a FAIL line if unreadable). */
static size_t read_fixture(const char *dir, const char *name, uint8_t **buf) {
    char path[512];
    snprintf(path, sizeof(path), "%s/%s.ambc", dir, name);
    size_t n = 0;
    *buf = slurp(path, &n);
    if (*buf == NULL) {
        printf("[FAIL] cannot read %s\n", path);
        return 0;
    }
    return n;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: test_r79_aot_str_pool SCRATCH_DIR\n");
        return 2;
    }
    uint8_t *pool = NULL, *bytes = NULL, *big = NULL;
    size_t pn = read_fixture(argv[1], "pool601", &pool);
    size_t bn = read_fixture(argv[1], "bytes10", &bytes);
    size_t gn = read_fixture(argv[1], "big10", &big);
    int fail = (pn == 0 || bn == 0 || gn == 0) ? 1 : 0;
    if (fail == 0) {
        fail += check("pool601 on AM_SLAB_WIDGET", &AM_SLAB_WIDGET, pool, pn, &pool601_vtable, AM_ERR_VERIFY,
                      AM_ERR_VERIFY, 0);
        fail += check("pool601 on AM_SLAB_COMPACT", &AM_SLAB_COMPACT, pool, pn, &pool601_vtable, AM_OK, AM_OK, 0);
        uint32_t f = vm_footprint(bytes, bn);
        if (f <= 4096U) {
            printf("[FAIL] bytes10: VM literal footprint %u B (want > 4096)\n", f);
            fail += 1;
        } else {
            AmSlabConfig exact = widget_arena(f), short8 = widget_arena(f - 8U), kib4 = widget_arena(4096U);
            fail += check("bytes10 on WIDGET, arena = footprint", &exact, bytes, bn, &bytes10_vtable, AM_OK, AM_OK,
                          10);
            fail += check("bytes10 on WIDGET, arena = footprint - 8", &short8, bytes, bn, &bytes10_vtable,
                          AM_ERR_OOM, AM_ERR_OOM, 10);
            fail += check("bytes10 on WIDGET, 4 KiB arena", &kib4, bytes, bn, &bytes10_vtable, AM_ERR_OOM,
                          AM_ERR_OOM, 10);
        }
        fail += check("big10 on AM_SLAB_WIDGET", &AM_SLAB_WIDGET, big, gn, &big10_vtable, AM_ERR_VERIFY, AM_ERR_OOM,
                      10);
    }
    free(pool);
    free(bytes);
    free(big);
    return fail == 0 ? 0 : 1;
}
