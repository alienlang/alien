/*
 * tests/mobile/test_r79_aot_const_str.c -- BugSwarm R79 AOT string-literal
 * per-code-slot interning & VM == AOT memory/wire parity test.
 *
 * Runs a 20,000-iteration self-tail loop touching a 64-byte string literal
 * (>1.4 MB if copied per evaluation) on AM_SLAB_WIDGET (256 KiB frame arena)
 * under both the AMBC VM and the AOT C11 engine, then steps viewport + GC
 * turns returning interned strings in committed State and verifies:
 *   1. Both VM and AOT succeed with AM_OK (no frame-arena OOM).
 *   2. AOT frame_arena_peak stays well below 16 KiB (zero per-iter copies).
 *   3. VM and AOT emit byte-identical AMBP patches across multi-turn GC.
 *   4. AOT string interning resets cleanly across destroy/recreate.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "am_runtime.h"

extern const AmAotVTable r79_str_loop_vtable;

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

static int drive_step(AmApp *app, const AmEvRec *rec, AmPatchEnvelope *p) {
    uint8_t ev[256];
    int h = am_amev_write_header(ev, sizeof(ev), 0U, app->committed_view_epoch,
                                 app->committed_frame_seq, 1U);
    if (h < 0) return h;
    int r = am_amev_write_record(ev + (size_t)h, sizeof(ev) - (size_t)h, rec);
    if (r < 0) return r;
    AmMeasureEnvelope m;
    memset(p, 0, sizeof(*p));
    memset(&m, 0, sizeof(m));
    int rc = am_app_step(app, ev, (size_t)(h + r), p, &m);
    while (rc == AM_STATUS_MEASURE_PENDING) {
        uint32_t req_cnt = am_rd_u32(m.ammq_bytes + 20U);
        uint8_t mr[AM_AMMR_HDR_SIZE + 12U * 32U];
        if (req_cnt > 32U) return AM_ERR_INVALID;
        int mh = am_ammr_write_header(mr, sizeof(mr), m.round, m.pending_token,
                                      m.measure_env_gen, req_cnt);
        if (mh < 0) return mh;
        size_t qpos = AM_AMMQ_HDR_SIZE;
        for (uint32_t i = 0; i < req_cnt; ++i) {
            uint32_t req_id = am_rd_u32(m.ammq_bytes + qpos);
            uint16_t tlen = am_rd_u16(m.ammq_bytes + qpos + 18U);
            am_wr_u32(mr + AM_AMMR_HDR_SIZE + i * 12U, req_id);
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 4U, (int32_t)(tlen * 128U));
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 8U, 280);
            qpos += 20U + tlen;
        }
        rc = am_app_provide_measures(app, m.pending_token, mr,
                                     AM_AMMR_HDR_SIZE + 12U * req_cnt, p, &m);
    }
    if (rc == AM_STATUS_PATCH_PENDING) return am_app_commit(app, p->pending_token);
    return rc;
}

static int step_viewport(AmApp *app, AmPatchEnvelope *p) {
    AmEvRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_VIEWPORT;
    rec.timestamp_ms = 1U;
    rec.arg0 = 32;
    rec.arg1 = 390 * 16;
    rec.arg2 = 844 * 16;
    rec.arg3 = 44 * 16;
    rec.arg4 = 34 * 16;
    rec.aux_seq = 1U;
    return drive_step(app, &rec, p);
}

static int step_tap(AmApp *app, uint32_t target, uint32_t handler, AmPatchEnvelope *p) {
    AmEvRec rec;
    memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_TAP;
    rec.target_node_id = target;
    rec.handler_id = handler;
    rec.timestamp_ms = 2U;
    return drive_step(app, &rec, p);
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: test_r79_aot_const_str SCRATCH_DIR\n");
        return 2;
    }
    char path[512];
    snprintf(path, sizeof(path), "%s/str_loop.ambc", argv[1]);
    size_t n = 0;
    uint8_t *ambc = slurp(path, &n);
    if (ambc == NULL) {
        printf("[FAIL] cannot read %s\n", path);
        return 1;
    }
    int fail = 0;
    for (int round = 0; round < 2; ++round) {
        AmApp *vm = am_app_create_with_config(0U, &AM_SLAB_WIDGET);
        AmApp *aot = am_app_create_with_config(0U, &AM_SLAB_WIDGET);
        int vm_rc = vm != NULL ? am_app_load_bytecode(vm, ambc, n) : AM_ERR_OOM;
        int aot_rc = aot != NULL ? am_app_register_aot(aot, &r79_str_loop_vtable) : AM_ERR_OOM;
        if (vm_rc != AM_OK || aot_rc != AM_OK) {
            printf("[FAIL] round=%d init: vm_rc=%d aot_rc=%d\n", round, vm_rc, aot_rc);
            fail += 1;
        } else {
            AmPatchEnvelope vp, ap;
            int v1 = step_viewport(vm, &vp);
            int a1 = step_viewport(aot, &ap);
            if (v1 != AM_OK || a1 != AM_OK) {
                printf("[FAIL] round=%d viewport: vm=%d aot=%d\n", round, v1, a1);
                fail += 1;
            } else if (vp.patch_len != ap.patch_len ||
                       memcmp(vp.patch_bytes, ap.patch_bytes, vp.patch_len) != 0) {
                printf("[FAIL] round=%d viewport AMBP mismatch (%u vs %u)\n",
                       round, vp.patch_len, ap.patch_len);
                fail += 1;
            }
            /* Run 4 tap turns (each looping 20,000x over 64B string literals + GC). */
            const AmTreeHdr *th = (const AmTreeHdr *)(const void *)vm->tree_buf[vm->tree_active];
            const AmTNode *tn = (const AmTNode *)(const void *)(vm->tree_buf[vm->tree_active] + sizeof(AmTreeHdr));
            uint32_t root_id = tn[th->main_root - 1U].node_id;
            for (int t = 0; t < 4 && fail == 0; ++t) {
                int vt = step_tap(vm, root_id, 10U, &vp);
                int at = step_tap(aot, root_id, 10U, &ap);
                if (vt != AM_OK || at != AM_OK) {
                    printf("[FAIL] round=%d tap=%d: vm=%d aot=%d\n", round, t, vt, at);
                    fail += 1;
                } else if (vp.patch_len != ap.patch_len ||
                           memcmp(vp.patch_bytes, ap.patch_bytes, vp.patch_len) != 0) {
                    printf("[FAIL] round=%d tap=%d AMBP mismatch\n", round, t);
                    fail += 1;
                }
            }
            AmAppStats astats;
            am_app_get_stats(aot, &astats);
            if (astats.frame_arena_peak > 16384U) {
                printf("[FAIL] round=%d AOT frame_arena_peak too high: %u B (expected <16 KiB)\n",
                       round, astats.frame_arena_peak);
                fail += 1;
            } else {
                /* Verify out-of-range str_idx fails closed with AM_ERR_OOM (no silent fallback). */
                int oob_err = 0;
                const uint8_t sample[2] = { 'o', 'k' };
                aot->ctx.trap = 0;
                (void)am_rt_const_str(&aot->ctx, aot->cfg.bc_max_strs, sample, 2U, &oob_err);
                if (oob_err != AM_ERR_OOM || aot->ctx.trap != AM_ERR_OOM) {
                    printf("[FAIL] round=%d OOB str_idx expected AM_ERR_OOM, got err=%d trap=%d\n",
                           round, oob_err, aot->ctx.trap);
                    fail += 1;
                } else if (fail == 0) {
                    printf("[PASS] round=%d VM==AOT 20k-iter const-str loop on AM_SLAB_WIDGET "
                           "(AOT frame_peak=%u B, code_str_arena=%zu B, OOB fail-closed OK)\n",
                           round, astats.frame_arena_peak, aot->code[aot->code_active].str_arena.used);
                }
            }
        }
        am_app_destroy(vm);
        am_app_destroy(aot);
    }
    free(ambc);
    return fail == 0 ? 0 : 1;
}
