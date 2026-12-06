/*
 * tests/mobile/test_r79_aot_str_pool.c -- BugSwarm R79 (Opus-Rev2) VM == AOT admission of a module whose
 * string-literal pool exceeds the code slot's AM_BC_MAX_STRS tier budget (cfg.bc_max_strs).
 *
 * 93535d9bf interns AOT string literals in per-slot slots strs[0..bc_max_strs). The VM rejects such a module
 * when it is loaded (am_app_load_bytecode: str_count > bc_max_strs is AM_ERR_VERIFY, before any user code),
 * but am_app_register_aot accepted the AOT build, and its first view that evaluated literal #512 trapped
 * AM_ERR_OOM mid-turn (a literal used only in a rare branch failed hours into a session). The generated
 * init wrapper now reserves the module's pool through am_rt_const_str_reserve, so registration fails with
 * the VM's AM_ERR_VERIFY. Within the budget both engines boot and emit byte-identical patches.
 *
 * Run by tests/mobile/test_r79_aot_str_pool.aln, which writes SCRATCH/pool601.ambc and the AOT C11 of the
 * same 601-literal app (vtable pool601_vtable) and links it here.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "am_runtime.h"

extern const AmAotVTable pool601_vtable;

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

/* Runs one 390 x 844 pt viewport turn to commit, answering any text measurement; returns its status. */
static int step_viewport(AmApp *app, AmPatchEnvelope *p) {
    AmEvRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_VIEWPORT;
    rec.timestamp_ms = 1U;
    rec.arg0 = 32;
    rec.arg1 = 390 * 16;
    rec.arg2 = 844 * 16;
    rec.aux_seq = 1U;
    uint8_t ev[256];
    int h = am_amev_write_header(ev, sizeof(ev), 0U, app->committed_view_epoch, app->committed_frame_seq, 1U);
    if (h < 0) return h;
    int r = am_amev_write_record(ev + (size_t)h, sizeof(ev) - (size_t)h, &rec);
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

/* Loads the VM and AOT builds on one tier and checks both verdicts; returns the failure count. */
static int check_tier(const char *name, const AmSlabConfig *cfg, const uint8_t *ambc, size_t n, int want) {
    AmApp *vm = am_app_create_with_config(0U, cfg);
    AmApp *aot = am_app_create_with_config(0U, cfg);
    if (vm == NULL || aot == NULL) {
        printf("[FAIL] %s: app allocation failed\n", name);
        am_app_destroy(vm);
        am_app_destroy(aot);
        return 1;
    }
    int vl = am_app_load_bytecode(vm, ambc, n);
    int al = am_app_register_aot(aot, &pool601_vtable);
    int fail = 0;
    if (vl != want || al != want) {
        AmPatchEnvelope p;
        int as = al == AM_OK ? step_viewport(aot, &p) : al;
        printf("[FAIL] %s (bc_max_strs=%u): VM load=%d, AOT register=%d (first AOT turn %d), want both %d\n",
               name, cfg->bc_max_strs, vl, al, as, want);
        fail = 1;
    } else if (want == AM_OK) {
        AmPatchEnvelope vp, ap;
        int vs = step_viewport(vm, &vp);
        int as = step_viewport(aot, &ap);
        if (vs != AM_OK || as != AM_OK || vp.patch_len != ap.patch_len ||
            memcmp(vp.patch_bytes, ap.patch_bytes, vp.patch_len) != 0) {
            printf("[FAIL] %s: viewport turn VM=%d AOT=%d (patch %u vs %u bytes)\n", name, vs, as,
                   vp.patch_len, ap.patch_len);
            fail = 1;
        }
    }
    if (fail == 0) {
        printf("[PASS] %s (bc_max_strs=%u): VM load == AOT register == %d%s\n", name, cfg->bc_max_strs, want,
               want == AM_OK ? ", byte-identical viewport patch" : "");
    }
    am_app_destroy(vm);
    am_app_destroy(aot);
    return fail;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: test_r79_aot_str_pool SCRATCH_DIR\n");
        return 2;
    }
    char path[512];
    snprintf(path, sizeof(path), "%s/pool601.ambc", argv[1]);
    size_t n = 0;
    uint8_t *ambc = slurp(path, &n);
    if (ambc == NULL) {
        printf("[FAIL] cannot read %s\n", path);
        return 1;
    }
    int fail = check_tier("AM_SLAB_WIDGET", &AM_SLAB_WIDGET, ambc, n, AM_ERR_VERIFY);
    fail += check_tier("AM_SLAB_COMPACT", &AM_SLAB_COMPACT, ambc, n, AM_OK);
    free(ambc);
    return fail == 0 ? 0 : 1;
}
