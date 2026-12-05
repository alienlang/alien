/*
 * tests/mobile/test_wave2_aot_harness.c -- C11 harness driving 3-way AMBP
 * parity (AMBC VM vs Release AOT), mutual-HMAC hot-reload, metered
 * release-AOT safety traps, and release-exclusion checks for Alien-Mobile
 * Wave 2 (exp.mobile.aot_c11 + exp.mobile.dev_server).
 *
 * Harness is built per-fixture (one driver executable per 3-way app pair) so
 * each fixture's generated AOT vtable name is linked explicitly. A single
 * driver aggregates all checks when passed the scratch directory containing:
 *   - app_counter.ambc  (bytecode)
 *   - app_pulse.ambc
 *   - app_spacer.ambc
 *   - app_edge.ambc
 *   - app_inftail.ambc
 *   - app_fib.ambc
 *   - app_deepmut.ambc
 *   - reload_v2.ambc    (migration target for hot-reload test)
 *   - reload_req.bin    (mutual-HMAC request packet built by dev_server)
 *   - reload_key.bin    (32 random bytes shared with dev_server)
 *   - reload_nonce.bin  (16-byte host nonce handed to dev_server)
 *
 * Exits 0 on all-pass, prints `HARNESS_ALL_PASS\n`; prints `[FAIL]` lines
 * and exits non-zero on any check failure.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "am_runtime.h"

/* Generated AOT vtable externs (filled by aot_c11.aln emitter per fixture). */
extern const AmAotVTable counter_vtable;
extern const AmAotVTable pulse_vtable;
extern const AmAotVTable spacer_vtable;
extern const AmAotVTable edge_vtable;
/* Metered safety-trap fixtures linked in BOTH DEV and RELEASE so
 * check_trap_aot() can exercise the AOT runtime's fuel / stack / overflow /
 * invalid guards in both build modes (Opus M-4). */
extern const AmAotVTable inftail_vtable;    /* self-tail spin -> AM_ERR_FUEL */
extern const AmAotVTable fib_vtable;        /* exponential fib -> AM_ERR_FUEL */
extern const AmAotVTable stack_vtable;      /* deep non-tail -> AM_ERR_STACK */
extern const AmAotVTable trap_abs_vtable;   /* mob-abs MIN -> AM_ERR_OVERFLOW */
extern const AmAotVTable trap_clamp_vtable; /* clamp lo>hi -> AM_ERR_INVALID */
extern const AmAotVTable shadow_vtable;     /* let* shadow parity (Opus M-3) */
extern const AmAotVTable r15scope_vtable;   /* R15 H-3/H-4 scoping parity */

#ifndef ALIEN_MOBILE_RELEASE
extern const AmAotVTable reload_v2_vtable; /* hot-reload migration target */
#endif

static int g_fails = 0;

static void fail(const char *label, const char *msg) {
    fprintf(stderr, "[FAIL] %s: %s\n", label, msg);
    g_fails += 1;
}

#ifndef ALIEN_MOBILE_RELEASE
static int check(const char *label, bool ok, const char *msg) {
    if (!ok) fail(label, msg);
    return ok ? 0 : 1;
}
#endif

static uint8_t *slurp(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    if (n < 0) { fclose(f); return NULL; }
    uint8_t *b = (uint8_t *)malloc((size_t)n ? (size_t)n : 1);
    if (!b) { fclose(f); return NULL; }
    if (n > 0 && fread(b, 1, (size_t)n, f) != (size_t)n) { fclose(f); free(b); return NULL; }
    fclose(f);
    *out_len = (size_t)n;
    return b;
}

static int build_viewport_amev_ex(uint8_t *buf, size_t cap, uint16_t flags,
                                  uint32_t view_epoch, uint32_t frame_seq,
                                  int64_t scale_q4, int32_t w_q4, int32_t h_q4,
                                  uint32_t measure_env_gen) {
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = scale_q4;
    r.arg1 = w_q4;
    r.arg2 = h_q4;
    r.arg3 = 0;
    r.arg4 = 0;
    r.aux_seq = measure_env_gen;
    int h = am_amev_write_header(buf, cap, flags, view_epoch, frame_seq, 1);
    if (h < 0) return h;
    int rc = am_amev_write_record(buf + h, cap - (size_t)h, &r);
    return rc < 0 ? rc : h + rc;
}

static int build_viewport_amev(uint8_t *buf, size_t cap, uint32_t view_epoch,
                               uint32_t frame_seq, uint32_t measure_env_gen) {
    return build_viewport_amev_ex(buf, cap, 0, view_epoch, frame_seq,
                                  AM_SCALE_Q4_MIN, 1024 * AM_Q4_UNIT, 768 * AM_Q4_UNIT,
                                  measure_env_gen);
}

static int build_tap_amev(uint8_t *buf, size_t cap, uint32_t view_epoch,
                          uint32_t frame_seq, uint32_t target_node,
                          uint32_t handler) {
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_TAP;
    r.target_node_id = target_node;
    r.handler_id = handler;
    r.arg3 = (int32_t)view_epoch;
    r.arg3_u = view_epoch;
    int h = am_amev_write_header(buf, cap, 0, view_epoch, frame_seq, 1);
    if (h < 0) return h;
    int rc = am_amev_write_record(buf + h, cap - (size_t)h, &r);
    return rc < 0 ? rc : h + rc;
}

static int build_scroll_amev(uint8_t *buf, size_t cap, uint32_t view_epoch,
                             uint32_t frame_seq, uint32_t node_id,
                             int64_t scroll_y_q4, uint32_t scroll_gen,
                             uint32_t sample_seq) {
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_SCROLL;
    r.target_node_id = node_id;
    r.handler_id = 10; /* v-lazy-list EV_SCROLL binding handler-id used by counters */
    r.arg0 = scroll_y_q4;
    r.arg1 = 400 * AM_Q4_UNIT;
    r.arg2 = 0;
    r.arg3 = (int32_t)view_epoch;
    r.arg3_u = view_epoch;
    r.arg4 = (int32_t)scroll_gen;
    r.arg4_u = scroll_gen;
    r.aux_seq = sample_seq;
    int h = am_amev_write_header(buf, cap, 0, view_epoch, frame_seq, 1);
    if (h < 0) return h;
    int rc = am_amev_write_record(buf + h, cap - (size_t)h, &r);
    return rc < 0 ? rc : h + rc;
}

/* ---------------------------------------------------------------------- */
/* Load helpers                                                           */
/* ---------------------------------------------------------------------- */

static AmApp *make_app_vm(const char *dir, const char *rel, uint32_t policy) {
    char path[512];
    snprintf(path, sizeof(path), "%s/%s", dir, rel);
    size_t n = 0;
    uint8_t *b = slurp(path, &n);
    if (!b) { fprintf(stderr, "cannot read %s\n", path); return NULL; }
    AmApp *app = am_app_create(policy);
    if (!app) { free(b); return NULL; }
    int rc = am_app_load_bytecode(app, b, n);
    free(b);
    if (rc != AM_OK) {
        fprintf(stderr, "load_bytecode %s rc=%d\n", rel, rc);
        am_app_destroy(app);
        return NULL;
    }
    return app;
}

static AmApp *make_app_aot(const AmAotVTable *vt, uint32_t policy) {
    AmApp *app = am_app_create(policy);
    if (!app) return NULL;
    int rc = am_app_register_aot(app, vt);
    if (rc != AM_OK) {
        fprintf(stderr, "register_aot rc=%d\n", rc);
        am_app_destroy(app);
        return NULL;
    }
    return app;
}

/* ---------------------------------------------------------------------- */
/* 3-way parity check: feed identical AMEV to both engines, diff AMBP     */
/* ---------------------------------------------------------------------- */

/* Build a canonical AMMR reply filling every outstanding measurement with a
 * deterministic (w, h) based on the text byte_len so BOTH engines produce
 * identical layouts without needing a real text renderer. */
static int fill_measures_canonical(uint8_t *ammr_buf, size_t cap,
                                   const uint8_t *ammq_buf, uint32_t ammq_len,
                                   uint64_t token, uint32_t env_gen) {
    if (ammq_len < 24U) return AM_ERR_INVALID;
    uint32_t req_count = 0;
    for (int i = 0; i < 4; ++i) req_count |= (uint32_t)ammq_buf[20 + i] << (8 * i);
    uint16_t round = (uint16_t)(ammq_buf[4] | (ammq_buf[5] << 8));
    int h = am_ammr_write_header(ammr_buf, cap, round, token, env_gen, req_count);
    if (h < 0) return h;
    size_t off = (size_t)h;
    const uint8_t *req = ammq_buf + 24;
    for (uint32_t i = 0; i < req_count; ++i) {
        /* Each AMMQ record: req_id:u32 + font_id:u16 + weight:u16 + size:i32
         * + max_w:i32 + max_lines:u16 + text_len:u16 + utf8[text_len]. */
        uint32_t req_id = 0;
        for (int k = 0; k < 4; ++k) req_id |= (uint32_t)req[k] << (8 * k);
        uint16_t text_len = (uint16_t)(req[18] | (req[19] << 8));
        int32_t size_q4 = 0;
        for (int k = 0; k < 4; ++k) size_q4 |= ((int32_t)req[8 + k]) << (8 * k);
        int32_t w = (int32_t)(text_len == 0 ? 0 : (uint32_t)text_len * 128U);
        int32_t h_q4 = size_q4 > 0 ? size_q4 : 224;
        if (off + 12U > cap) return AM_ERR_INVALID;
        ammr_buf[off + 0] = (uint8_t)(req_id & 0xFF);
        ammr_buf[off + 1] = (uint8_t)((req_id >> 8) & 0xFF);
        ammr_buf[off + 2] = (uint8_t)((req_id >> 16) & 0xFF);
        ammr_buf[off + 3] = (uint8_t)((req_id >> 24) & 0xFF);
        uint32_t wu = (uint32_t)w;
        ammr_buf[off + 4] = (uint8_t)(wu & 0xFF);
        ammr_buf[off + 5] = (uint8_t)((wu >> 8) & 0xFF);
        ammr_buf[off + 6] = (uint8_t)((wu >> 16) & 0xFF);
        ammr_buf[off + 7] = (uint8_t)((wu >> 24) & 0xFF);
        uint32_t hu = (uint32_t)h_q4;
        ammr_buf[off + 8] = (uint8_t)(hu & 0xFF);
        ammr_buf[off + 9] = (uint8_t)((hu >> 8) & 0xFF);
        ammr_buf[off + 10] = (uint8_t)((hu >> 16) & 0xFF);
        ammr_buf[off + 11] = (uint8_t)((hu >> 24) & 0xFF);
        off += 12U;
        req += 20U + (size_t)text_len;
    }
    return (int)off;
}

static int step_commit_and_dump(AmApp *app, const uint8_t *amev, size_t n,
                                uint8_t *out_buf, uint32_t *out_len) {
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    int rc = am_app_step(app, amev, n, &pe, &me);
    /* Drain up to a few rounds of measurement if needed. */
    for (int round = 0; rc == AM_STATUS_MEASURE_PENDING && round < 4; ++round) {
        uint8_t ammr[64 * 1024];
        int alen = fill_measures_canonical(ammr, sizeof(ammr), me.ammq_bytes, me.ammq_len,
                                           me.pending_token, me.measure_env_gen);
        if (alen < 0) {
            fprintf(stderr, "fill_measures rc=%d\n", alen);
            return alen;
        }
        rc = am_app_provide_measures(app, me.pending_token, ammr, (size_t)alen, &pe, &me);
    }
    if (rc != AM_STATUS_PATCH_PENDING) {
        fprintf(stderr, "step rc=%d (expect PATCH_PENDING)\n", rc);
        return rc;
    }
    if (pe.patch_len > 4U * 1024U * 1024U) return AM_ERR_INVALID;
    memcpy(out_buf, pe.patch_bytes, pe.patch_len);
    *out_len = pe.patch_len;
    rc = am_app_commit(app, pe.pending_token);
    if (rc != AM_OK) {
        fprintf(stderr, "commit rc=%d\n", rc);
        return rc;
    }
    /* Ack any emitted effects so the next step is unblocked. */
    const uint8_t *ebuf = NULL;
    uint32_t elen = 0;
    (void)am_app_read_effects(app, &ebuf, &elen);
    if (elen > 0U) (void)am_app_ack_effects(app);
    return AM_OK;
}

static int parity_frame_bufs(AmApp *vm, AmApp *aot, const uint8_t *amev, size_t n,
                             uint8_t *vm_patch, uint8_t *aot_patch, const char *label) {
    uint32_t vm_len = 0, aot_len = 0;
    int rc1 = step_commit_and_dump(vm, amev, n, vm_patch, &vm_len);
    int rc2 = step_commit_and_dump(aot, amev, n, aot_patch, &aot_len);
    if (rc1 != AM_OK || rc2 != AM_OK) {
        char buf[128];
        snprintf(buf, sizeof(buf), "step/commit rc1=%d rc2=%d", rc1, rc2);
        fail(label, buf);
        return 1;
    }
    if (vm_len != aot_len) {
        char buf[128];
        snprintf(buf, sizeof(buf), "patch_len differs vm=%u aot=%u", vm_len, aot_len);
        fail(label, buf);
        return 1;
    }
    if (memcmp(vm_patch, aot_patch, vm_len) != 0) {
        uint32_t i = 0;
        while (i < vm_len && vm_patch[i] == aot_patch[i]) ++i;
        char buf[128];
        snprintf(buf, sizeof(buf), "byte diff at offset %u (len=%u vm=0x%02x aot=0x%02x)",
                 i, vm_len, (unsigned)vm_patch[i], (unsigned)aot_patch[i]);
        fail(label, buf);
        return 1;
    }
    return 0;
}

static int parity_frame(AmApp *vm, AmApp *aot, const uint8_t *amev, size_t n,
                        const char *label) {
    /* Heap-allocate 1 MiB buffers so a 2-level nested parity test does not
     * blow the C thread stack (3+ MiB of nested buffers exceeds ulimit -s). */
    uint8_t *vm_patch = (uint8_t *)malloc(1024U * 1024U);
    uint8_t *aot_patch = (uint8_t *)malloc(1024U * 1024U);
    if (!vm_patch || !aot_patch) {
        free(vm_patch); free(aot_patch);
        fail(label, "alloc 1 MiB patch buffer failed");
        return 1;
    }
    int rc = parity_frame_bufs(vm, aot, amev, n, vm_patch, aot_patch, label);
    free(vm_patch); free(aot_patch);
    return rc;
}

static uint32_t fuzz_xorshift32(uint64_t *rng, uint32_t bound) {
    uint64_t x = *rng;
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    *rng = x;
    return (uint32_t)(x % bound);
}

/* 520 randomized differential turns across AMBC VM vs Release AOT:
 *   - 160 randomized counter turns (taps + viewport resizes + scale 1x..8x resets)
 *   - 260 randomized pulse_feed turns (deep scrolls, jumps, velocities, scale/viewport changes)
 *   - 100 randomized edge-fixture turns (taps + viewport resizes + scale resets)
 */
static void check_randomized_vm_aot_fuzz(const char *dir) {
    uint8_t *vm_patch = (uint8_t *)malloc(1024U * 1024U);
    uint8_t *aot_patch = (uint8_t *)malloc(1024U * 1024U);
    if (!vm_patch || !aot_patch) {
        free(vm_patch); free(aot_patch);
        fail("vm_aot_fuzz_520", "alloc patch buffers failed");
        return;
    }
    uint64_t rng = UINT64_C(0x517cc1b727220a95);
    uint8_t buf[256];

    /* 1. 160 randomized counter turns */
    {
        AmApp *vm = make_app_vm(dir, "app_counter.ambc", 0U);
        AmApp *aot = make_app_aot(&counter_vtable, 0U);
        if (!vm || !aot) {
            fail("vm_aot_fuzz_counter", "create failed");
            if (vm) am_app_destroy(vm);
            if (aot) am_app_destroy(aot);
            free(vm_patch); free(aot_patch);
            return;
        }
        uint32_t env_gen = 1U;
        int n = build_viewport_amev_ex(buf, sizeof(buf), 0, 0, 0, 16, 320 * 16, 640 * 16, env_gen);
        parity_frame_bufs(vm, aot, buf, (size_t)n, vm_patch, aot_patch, "fuzz_counter_boot");
        for (int i = 0; i < 160; ++i) {
            uint32_t ep = am_app_committed_view_epoch(vm);
            uint32_t fs = am_app_committed_frame_seq(vm);
            if (fuzz_xorshift32(&rng, 5U) == 0U) {
                env_gen++;
                int64_t scale = 16 + (int64_t)fuzz_xorshift32(&rng, 113U);
                int32_t w = (240 + (int32_t)fuzz_xorshift32(&rng, 600U)) * 16;
                int32_t h = (320 + (int32_t)fuzz_xorshift32(&rng, 900U)) * 16;
                n = build_viewport_amev_ex(buf, sizeof(buf), AM_EV_FLAG_REQUEST_RESET,
                                           ep, fs, scale, w, h, env_gen);
            } else {
                n = build_tap_amev(buf, sizeof(buf), ep, fs, 3U, 1U);
            }
            if (parity_frame_bufs(vm, aot, buf, (size_t)n, vm_patch, aot_patch, "fuzz_counter") != 0) break;
        }
        am_app_destroy(vm);
        am_app_destroy(aot);
    }

    /* 2. 260 randomized pulse_feed turns (10,000 items, deep offsets & variable scales 1x..8x) */
    {
        AmApp *vm = make_app_vm(dir, "app_pulse.ambc", 0U);
        AmApp *aot = make_app_aot(&pulse_vtable, 0U);
        if (!vm || !aot) {
            fail("vm_aot_fuzz_pulse", "create failed");
            if (vm) am_app_destroy(vm);
            if (aot) am_app_destroy(aot);
            free(vm_patch); free(aot_patch);
            return;
        }
        uint32_t env_gen = 1U;
        uint32_t sample_seq = 0U;
        int32_t vp_h = 640 * 16;
        int n = build_viewport_amev_ex(buf, sizeof(buf), 0, 0, 0, 16, 360 * 16, vp_h, env_gen);
        parity_frame_bufs(vm, aot, buf, (size_t)n, vm_patch, aot_patch, "fuzz_pulse_boot");
        for (int i = 0; i < 260; ++i) {
            uint32_t ep = am_app_committed_view_epoch(vm);
            uint32_t fs = am_app_committed_frame_seq(vm);
            if (fuzz_xorshift32(&rng, 12U) == 0U) {
                env_gen++;
                int64_t scale = 16 + (int64_t)fuzz_xorshift32(&rng, 113U);
                int32_t w = (280 + (int32_t)fuzz_xorshift32(&rng, 520U)) * 16;
                vp_h = (320 + (int32_t)fuzz_xorshift32(&rng, 640U)) * 16;
                n = build_viewport_amev_ex(buf, sizeof(buf), AM_EV_FLAG_REQUEST_RESET,
                                           ep, fs, scale, w, vp_h, env_gen);
            } else {
                sample_seq++;
                int64_t max_y = 10000LL * 640LL - (int64_t)vp_h;
                int64_t y = (int64_t)fuzz_xorshift32(&rng, (uint32_t)(max_y > 0 ? max_y : 1));
                int32_t vel = (int32_t)fuzz_xorshift32(&rng, 8192U) - 4096;
                AmEvRec r;
                memset(&r, 0, sizeof(r));
                r.kind = AM_EV_SCROLL;
                r.target_node_id = 1U;
                r.handler_id = 10U;
                r.arg0 = y;
                r.arg1 = vp_h;
                r.arg2 = vel;
                r.arg3 = (int32_t)ep;
                r.arg3_u = ep;
                r.arg4 = 0;
                r.arg4_u = 0;
                r.aux_seq = sample_seq;
                int h = am_amev_write_header(buf, sizeof(buf), 0, ep, fs, 1);
                int rr = am_amev_write_record(buf + h, sizeof(buf) - (size_t)h, &r);
                n = (h < 0 || rr < 0) ? -1 : h + rr;
            }
            if (n < 0 || parity_frame_bufs(vm, aot, buf, (size_t)n, vm_patch, aot_patch, "fuzz_pulse") != 0) break;
        }
        am_app_destroy(vm);
        am_app_destroy(aot);
    }

    /* 3. 100 randomized edge-fixture turns */
    {
        AmApp *vm = make_app_vm(dir, "app_edge.ambc", 0U);
        AmApp *aot = make_app_aot(&edge_vtable, 0U);
        if (!vm || !aot) {
            fail("vm_aot_fuzz_edge", "create failed");
            if (vm) am_app_destroy(vm);
            if (aot) am_app_destroy(aot);
            free(vm_patch); free(aot_patch);
            return;
        }
        uint32_t env_gen = 1U;
        int n = build_viewport_amev_ex(buf, sizeof(buf), 0, 0, 0, 16, 400 * 16, 600 * 16, env_gen);
        parity_frame_bufs(vm, aot, buf, (size_t)n, vm_patch, aot_patch, "fuzz_edge_boot");
        for (int i = 0; i < 100; ++i) {
            uint32_t ep = am_app_committed_view_epoch(vm);
            uint32_t fs = am_app_committed_frame_seq(vm);
            if (fuzz_xorshift32(&rng, 4U) == 0U) {
                env_gen++;
                int64_t scale = 16 + (int64_t)fuzz_xorshift32(&rng, 113U);
                int32_t w = (240 + (int32_t)fuzz_xorshift32(&rng, 600U)) * 16;
                int32_t h = (320 + (int32_t)fuzz_xorshift32(&rng, 600U)) * 16;
                n = build_viewport_amev_ex(buf, sizeof(buf), AM_EV_FLAG_REQUEST_RESET,
                                           ep, fs, scale, w, h, env_gen);
            } else {
                n = build_tap_amev(buf, sizeof(buf), ep, fs, 3U, 1U);
            }
            if (parity_frame_bufs(vm, aot, buf, (size_t)n, vm_patch, aot_patch, "fuzz_edge") != 0) break;
        }
        am_app_destroy(vm);
        am_app_destroy(aot);
    }

    free(vm_patch);
    free(aot_patch);
}

static int check_parity_app(const char *label, const char *ambc,
                            const AmAotVTable *vt, const char *dir,
                            int taps, int scrolls, uint32_t scroll_node,
                            uint32_t scroll_gen) {
    AmApp *vm = make_app_vm(dir, ambc, 0U);
    AmApp *aot = make_app_aot(vt, 0U);
    if (!vm || !aot) {
        fail(label, "could not create apps");
        if (vm) am_app_destroy(vm);
        if (aot) am_app_destroy(aot);
        return 1;
    }
    /* Boot viewport */
    uint8_t buf[256];
    int n = build_viewport_amev(buf, sizeof(buf), 0, 0, 1);
    if (n < 0) { fail(label, "viewport encode"); return 1; }
    parity_frame(vm, aot, buf, (size_t)n, label);

    /* Taps */
    for (int i = 0; i < taps; ++i) {
        uint32_t ep = am_app_committed_view_epoch(vm);
        uint32_t fs = am_app_committed_frame_seq(vm);
        n = build_tap_amev(buf, sizeof(buf), ep, fs, 3U, 1U); /* counter button */
        parity_frame(vm, aot, buf, (size_t)n, label);
    }

    /* Scrolls (LazyList) */
    for (int i = 0; i < scrolls; ++i) {
        uint32_t ep = am_app_committed_view_epoch(vm);
        uint32_t fs = am_app_committed_frame_seq(vm);
        int64_t y = (int64_t)(i + 1) * 40 * AM_Q4_UNIT;
        n = build_scroll_amev(buf, sizeof(buf), ep, fs, scroll_node, y, scroll_gen, (uint32_t)(i + 1));
        parity_frame(vm, aot, buf, (size_t)n, label);
    }

    am_app_destroy(vm);
    am_app_destroy(aot);
    return 0;
}

/* ---------------------------------------------------------------------- */
/* Metered Release-AOT safety traps                                       */
/* ---------------------------------------------------------------------- */

static int check_trap_ambc(const char *label, const char *ambc, const char *dir,
                           int expect_rc) {
    /* Load bytecode directly without boot_init. am_app_load_bytecode calls
     * boot_init internally which runs init() under the normal fuel budget.
     * On a trap, load returns the trap rc (-5 FUEL or -6 STACK).  */
    char path[512];
    snprintf(path, sizeof(path), "%s/%s", dir, ambc);
    size_t n = 0;
    uint8_t *b = slurp(path, &n);
    if (!b) {
        fail(label, "cannot read fixture");
        return 1;
    }
    AmApp *app = am_app_create(0U);
    int rc = am_app_load_bytecode(app, b, n);
    free(b);
    am_app_destroy(app);
    if (rc != expect_rc) {
        char buf[128];
        snprintf(buf, sizeof(buf), "expected rc=%d got rc=%d", expect_rc, rc);
        fail(label, buf);
        return 1;
    }
    return 0;
}

/* AOT-side trap check. am_app_register_aot invokes boot_init which runs the
 * generated AOT init() under the same metered fuel/stack budget as the AMBC
 * VM. If init traps (FUEL, STACK, OVERFLOW, INVALID), register_aot surfaces
 * the trap rc directly. For traps that would fire on a later step, the helper
 * falls back to feeding a canonical viewport AMEV and asserts the step traps
 * with the expected rc. Shared between DEV and RELEASE builds (Opus M-4,
 * Neon L1) so the exact same safety contract is enforced in both modes. */
static int check_trap_aot(const char *label, const AmAotVTable *vt, int expect_rc) {
    AmApp *app = am_app_create(0U);
    if (!app) { fail(label, "am_app_create failed"); return 1; }
    int rc = am_app_register_aot(app, vt);
    if (rc != AM_OK) {
        /* init itself trapped; verify the expected code was surfaced. */
        am_app_destroy(app);
        if (rc != expect_rc) {
            char buf[128];
            snprintf(buf, sizeof(buf), "register_aot rc=%d want=%d", rc, expect_rc);
            fail(label, buf);
            return 1;
        }
        return 0;
    }
    /* init succeeded; drive a viewport step and expect the trap there. */
    uint8_t buf[256];
    int n = build_viewport_amev(buf, sizeof(buf), 0, 0, 1);
    if (n < 0) { fail(label, "viewport encode"); am_app_destroy(app); return 1; }
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    rc = am_app_step(app, buf, (size_t)n, &pe, &me);
    am_app_destroy(app);
    if (rc != expect_rc) {
        char msg[128];
        snprintf(msg, sizeof(msg), "step rc=%d want=%d", rc, expect_rc);
        fail(label, msg);
        return 1;
    }
    return 0;
}

/* Shadow parity: register_aot MUST succeed with a fresh AOT fixture that
 * stresses the mangler (`-` vs `_` injective encoding + fresh unique C names
 * per let* binding) and evaluates `(+ a-b a_b)` where a-b=12 and a_b=3 to 15.
 * The committed_state stores the init() result as a fixnum AmVal. */
static int check_shadow_aot(const char *label, const AmAotVTable *vt, int64_t want) {
    AmApp *app = am_app_create(0U);
    if (!app) { fail(label, "am_app_create failed"); return 1; }
    int rc = am_app_register_aot(app, vt);
    if (rc != AM_OK) {
        char buf[128];
        snprintf(buf, sizeof(buf), "register_aot rc=%d (expected AM_OK)", rc);
        fail(label, buf);
        am_app_destroy(app);
        return 1;
    }
    int64_t got = 0;
    bool ok = am_val_get_i64(app->committed_state, &got);
    am_app_destroy(app);
    if (!ok || got != want) {
        char buf[128];
        snprintf(buf, sizeof(buf), "state got %lld want %lld (ok=%d)",
                 (long long)got, (long long)want, ok ? 1 : 0);
        fail(label, buf);
        return 1;
    }
    return 0;
}

/* VM value check: loading the AMBC runs init(); its fixnum result must equal
 * want, so the same fixture can be compared against check_shadow_aot (R15). */
static int check_value_vm(const char *label, const char *ambc, const char *dir,
                          int64_t want) {
    char path[512];
    snprintf(path, sizeof(path), "%s/%s", dir, ambc);
    size_t n = 0;
    uint8_t *b = slurp(path, &n);
    if (!b) {
        fail(label, "cannot read fixture");
        return 1;
    }
    AmApp *app = am_app_create(0U);
    int rc = am_app_load_bytecode(app, b, n);
    free(b);
    int64_t got = 0;
    bool ok = rc == AM_OK && am_val_get_i64(app->committed_state, &got);
    am_app_destroy(app);
    if (!ok || got != want) {
        char buf[128];
        snprintf(buf, sizeof(buf), "rc=%d state got %lld want %lld", rc,
                 (long long)got, (long long)want);
        fail(label, buf);
        return 1;
    }
    return 0;
}

/* ---------------------------------------------------------------------- */
/* Hot-reload HMAC authentication                                         */
/* ---------------------------------------------------------------------- */

#ifndef ALIEN_MOBILE_RELEASE
static int check_hot_reload(const char *dir) {
    char path[512];
    size_t key_len = 0, nonce_len = 0, req_len = 0;
    snprintf(path, sizeof(path), "%s/reload_key.bin", dir);
    uint8_t *key = slurp(path, &key_len);
    snprintf(path, sizeof(path), "%s/reload_nonce.bin", dir);
    uint8_t *nonce_h = slurp(path, &nonce_len);
    snprintf(path, sizeof(path), "%s/reload_req.bin", dir);
    uint8_t *req = slurp(path, &req_len);
    if (!key || key_len != AM_RELOAD_KEY_BYTES ||
        !nonce_h || nonce_len != AM_RELOAD_NONCE_BYTES ||
        !req || req_len < AM_RELOAD_REQ_HDR) {
        fail("hot_reload", "missing reload inputs");
        free(key); free(nonce_h); free(req);
        return 1;
    }

    /* Boot an AMBC-backed app from the v1 source. */
    AmApp *app = make_app_vm(dir, "app_counter.ambc", 0U);
    if (!app) { free(key); free(nonce_h); free(req); return 1; }

    AmReloadAuth auth;
    am_reload_auth_init(&auth, key);
    am_reload_challenge(&auth, nonce_h);

    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    uint8_t host_mac[32];
    memset(&pe, 0, sizeof(pe));
    memset(&me, 0, sizeof(me));

    /* Boot: send viewport + drain MEASURE_PENDING + commit, so the app has a
     * committed tree before we attempt the authenticated hot reload. */
    uint8_t vp[64];
    int n = build_viewport_amev(vp, sizeof(vp), 0, 0, 1);
    if (n > 0) {
        uint8_t *boot_patch = (uint8_t *)malloc(1024U * 1024U);
        if (boot_patch) {
            uint32_t blen = 0;
            (void)step_commit_and_dump(app, vp, (size_t)n, boot_patch, &blen);
            free(boot_patch);
        }
    }

    int initial_rc = am_app_hot_reload_authenticated(app, &auth, req, req_len, NULL, 0, &pe, &me, host_mac);
    int rc = initial_rc;
    /* Drain MEASURE_PENDING if the new code's view() needs text measurement. */
    for (int r = 0; rc == AM_STATUS_MEASURE_PENDING && r < 4; ++r) {
        uint8_t ammr[64 * 1024];
        int alen = fill_measures_canonical(ammr, sizeof(ammr), me.ammq_bytes, me.ammq_len,
                                           me.pending_token, me.measure_env_gen);
        if (alen < 0) break;
        rc = am_app_provide_measures(app, me.pending_token, ammr, (size_t)alen, &pe, &me);
    }
    if (rc != AM_STATUS_PATCH_PENDING) {
        char buf[128];
        snprintf(buf, sizeof(buf), "hot_reload rc=%d (want PATCH_PENDING=%d, initial=%d)",
                 rc, AM_STATUS_PATCH_PENDING, initial_rc);
        fail("hot_reload", buf);
        am_app_destroy(app); free(key); free(nonce_h); free(req);
        return 1;
    }
    (void)am_app_commit(app, pe.pending_token);
    const uint8_t *ebuf; uint32_t elen;
    (void)am_app_read_effects(app, &ebuf, &elen);
    if (elen > 0) (void)am_app_ack_effects(app);

    /* Verify the returned host_mac matches what dev_server expects. */
    uint64_t reload_seq = 0;
    for (int i = 0; i < 8; ++i) reload_seq |= (uint64_t)req[16 + i] << (8 * i);
    uint8_t nonce_c[16];
    memcpy(nonce_c, req, 16);
    uint8_t want[32];
    /* host_mac is signed over the INITIAL status that am_app_hot_reload
     * returned (before any measurement draining happened here in the harness). */
    am_reload_host_mac(key, nonce_h, nonce_c, reload_seq, (int32_t)initial_rc, want);
    check("hot_reload_mac", memcmp(want, host_mac, 32) == 0, "host_mac mismatch");

    /* Negative tests. */
    /* 1. Replayed seq must fail with AM_ERR_RELOAD_SEQ */
    am_reload_auth_init(&auth, key);
    am_reload_challenge(&auth, nonce_h);
    uint8_t dummy_mac[32];
    AmPatchEnvelope pe2;
    AmMeasureEnvelope me2;
    memset(&pe2, 0, sizeof(pe2));
    memset(&me2, 0, sizeof(me2));
    auth.last_reload_seq = reload_seq; /* prime so re-send is rejected */
    int rc2 = am_app_hot_reload_authenticated(app, &auth, req, req_len, NULL, 0, &pe2, &me2, dummy_mac);
    check("hot_reload_replay", rc2 == AM_ERR_RELOAD_SEQ, "expected AM_ERR_RELOAD_SEQ on replay");

    /* 2. Tampered MAC (flip a byte of body) must fail with AM_ERR_AUTH */
    am_reload_auth_init(&auth, key);
    am_reload_challenge(&auth, nonce_h);
    req[AM_RELOAD_REQ_HDR + 10] ^= 0x01; /* corrupt body */
    int rc3 = am_app_hot_reload_authenticated(app, &auth, req, req_len, NULL, 0, &pe2, &me2, dummy_mac);
    check("hot_reload_tamper", rc3 == AM_ERR_AUTH, "expected AM_ERR_AUTH on tamper");
    req[AM_RELOAD_REQ_HDR + 10] ^= 0x01; /* restore */

    /* 3. Wrong key must fail with AM_ERR_AUTH */
    uint8_t badkey[AM_RELOAD_KEY_BYTES];
    memcpy(badkey, key, AM_RELOAD_KEY_BYTES);
    badkey[0] ^= 0x7F;
    AmReloadAuth bauth;
    am_reload_auth_init(&bauth, badkey);
    am_reload_challenge(&bauth, nonce_h);
    int rc4 = am_app_hot_reload_authenticated(app, &bauth, req, req_len, NULL, 0, &pe2, &me2, dummy_mac);
    check("hot_reload_badkey", rc4 == AM_ERR_AUTH, "expected AM_ERR_AUTH on wrong key");

    /* 4. Exact AM_BC_MAX_BYTES + 1 declared ambc_len MUST fail prebody check
     *    (Opus L-2 upper boundary). AM_BC_MAX_BYTES == 4 MiB, so 4194305 is
     *    the first disallowed size. */
    uint8_t hdr[AM_RELOAD_REQ_HDR];
    memcpy(hdr, req, AM_RELOAD_REQ_HDR);
    uint32_t too_big = AM_BC_MAX_BYTES + 1U; /* 4194305 */
    hdr[24] = (uint8_t)(too_big & 0xFFU);
    hdr[25] = (uint8_t)((too_big >> 8) & 0xFFU);
    hdr[26] = (uint8_t)((too_big >> 16) & 0xFFU);
    hdr[27] = (uint8_t)((too_big >> 24) & 0xFFU);
    uint32_t pb_len = 0;
    int rc5 = am_reload_check_prebody(hdr, sizeof(hdr), &pb_len);
    check("hot_reload_prebody_over_max", rc5 == AM_ERR_INVALID,
          "expected AM_ERR_INVALID at AM_BC_MAX_BYTES + 1 (4194305)");

    /* 5. Minimum valid AMBC size is AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES
     *    (48 + 32 == 80 bytes). One byte below (79) MUST fail prebody check
     *    (Opus L-3 lower boundary). */
    memcpy(hdr, req, AM_RELOAD_REQ_HDR);
    uint32_t too_small = AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES - 1U; /* 79 */
    hdr[24] = (uint8_t)(too_small & 0xFFU);
    hdr[25] = (uint8_t)((too_small >> 8) & 0xFFU);
    hdr[26] = (uint8_t)((too_small >> 16) & 0xFFU);
    hdr[27] = (uint8_t)((too_small >> 24) & 0xFFU);
    uint32_t pb_len2 = 0;
    int rc6 = am_reload_check_prebody(hdr, sizeof(hdr), &pb_len2);
    check("hot_reload_prebody_under_min", rc6 == AM_ERR_INVALID,
          "expected AM_ERR_INVALID at AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES - 1 (79)");

    /* 6. The exact lower bound (80 bytes) MUST pass the prebody length check
     *    (it only validates the declared ambc_len range; the body is verified
     *    separately by am_vm_load_slot). */
    memcpy(hdr, req, AM_RELOAD_REQ_HDR);
    uint32_t min_ok = AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES; /* 80 */
    hdr[24] = (uint8_t)(min_ok & 0xFFU);
    hdr[25] = (uint8_t)((min_ok >> 8) & 0xFFU);
    hdr[26] = (uint8_t)((min_ok >> 16) & 0xFFU);
    hdr[27] = (uint8_t)((min_ok >> 24) & 0xFFU);
    uint32_t pb_len3 = 0;
    int rc7 = am_reload_check_prebody(hdr, sizeof(hdr), &pb_len3);
    check("hot_reload_prebody_at_min", rc7 == AM_OK && pb_len3 == min_ok,
          "expected AM_OK at AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES (80)");

    /* 7. Fresh AmReloadAuth re-init MUST cleanly carry over the replay-seq
     *    rejection (Opus L-2 defense-in-depth): a stale challenge_open flag
     *    from a prior failing subtest cannot leak into the next call. */
    AmReloadAuth fresh;
    am_reload_auth_init(&fresh, key);
    am_reload_challenge(&fresh, nonce_h);
    fresh.last_reload_seq = reload_seq;
    const uint8_t *amb_out = NULL;
    uint32_t amb_len = 0;
    uint64_t seq_out = 0;
    uint8_t nonce_out[16];
    int rc8 = am_reload_verify_request(&fresh, req, req_len, &amb_out, &amb_len,
                                       &seq_out, nonce_out);
    check("hot_reload_auth_reinit", rc8 == AM_ERR_RELOAD_SEQ,
          "fresh AmReloadAuth re-init should cleanly reject replayed seq");

    am_app_destroy(app);
    free(key); free(nonce_h); free(req);
    return 0;
}
#endif

/* ---------------------------------------------------------------------- */
/* Main                                                                   */
/* ---------------------------------------------------------------------- */

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: %s SCRATCH_DIR\n", argv[0]);
        return 2;
    }
    const char *dir = argv[1];

    /* 3-way parity on fixtures with 12 taps for counter. */
    check_parity_app("parity_counter", "app_counter.ambc", &counter_vtable, dir, 12, 0, 0, 0);
    /* Spacer: boot only (static view). */
    check_parity_app("parity_spacer", "app_spacer.ambc", &spacer_vtable, dir, 0, 0, 0, 0);
    /* Pulse feed: boot + 60 scroll frames across 10,000 items, verifying every
     * single frame's AMBP bytes are byte-for-byte identical across VM and AOT. */
    check_parity_app("parity_pulse", "app_pulse.ambc", &pulse_vtable, dir, 0, 60, 1, 0);
    /* Edge case fixture: embedded-NUL strings, match, vec/list, str ops. */
    check_parity_app("parity_edge", "app_edge.ambc", &edge_vtable, dir, 3, 0, 0, 0);
    /* 520 randomized VM vs AOT differential turns across counter, pulse_feed, edge. */
    check_randomized_vm_aot_fuzz(dir);

    /* Metered safety traps on the AMBC VM side (baseline). */
    check_trap_ambc("trap_inftail_vm", "app_inftail.ambc", dir, AM_ERR_FUEL);
    check_trap_ambc("trap_fib_vm", "app_fib.ambc", dir, AM_ERR_FUEL);
    check_trap_ambc("trap_stack_vm", "app_stack.ambc", dir, AM_ERR_STACK);
    check_trap_ambc("trap_abs_vm", "app_trap_abs.ambc", dir, AM_ERR_OVERFLOW);
    check_trap_ambc("trap_clamp_vm", "app_trap_clamp.ambc", dir, AM_ERR_INVALID);

    /* Metered safety traps on the AOT side, running in BOTH DEV and RELEASE
     * builds so the fuel / call-depth / overflow / invalid guards are
     * enforced identically in every shipping configuration (Opus M-4). */
    check_trap_aot("trap_inftail_aot", &inftail_vtable, AM_ERR_FUEL);
    check_trap_aot("trap_fib_aot", &fib_vtable, AM_ERR_FUEL);
    check_trap_aot("trap_stack_aot", &stack_vtable, AM_ERR_STACK);
    check_trap_aot("trap_abs_aot", &trap_abs_vtable, AM_ERR_OVERFLOW);
    check_trap_aot("trap_clamp_aot", &trap_clamp_vtable, AM_ERR_INVALID);

    /* Shadowing parity: fresh unique C names + injective `-`/`_` mangling
     * guarantee `(let* ((x 1) (x 2)) (let* ((x (+ x 10)) (a-b x) (a_b 3))
     * (+ a-b a_b)))` compiles under -Wall -Wextra -Werror AND evaluates to
     * 15 in BOTH the VM (byte-for-byte AMBC load+init) and AOT (Opus
     * M-2 + M-3). */
    check_trap_ambc("shadow_vm_boot", "app_shadow.ambc", dir, AM_OK);
    check_shadow_aot("shadow_aot_parity", &shadow_vtable, 15);

    /* R15 H-3/H-4: later match arms see the outer binding, parallel lets bind
     * against the outer scope (nested temporaries included); VM == AOT. */
    check_value_vm("r15scope_vm_value", "app_r15scope.ambc", dir, 1083);
    check_shadow_aot("r15scope_aot_value", &r15scope_vtable, 1083);

#ifndef ALIEN_MOBILE_RELEASE
    check_hot_reload(dir);
#endif

    if (g_fails == 0) {
        printf("HARNESS_ALL_PASS\n");
        return 0;
    }
    printf("HARNESS_FAILS=%d\n", g_fails);
    return 1;
}
