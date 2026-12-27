/* The timed engine calls behind engine_ffi.aln. They stay in C because timing them from Alien added about 1000 FFI
 * instructions to every turn, 2% of a w4 turn. Everything else is Alien. This file also holds what only C can
 * express: AMUIKitOps by value, sizeof(AmMockUIKit), a weak default for the emit_aot.aln getter, and compile-time
 * checks of every struct field and wire constant that the Alien side hard-codes. */
#define _POSIX_C_SOURCE 200809L
#include "AMUIKitMockRuntime.h"
#include <stddef.h>
#include <time.h>

#define AT(T, field, off, width) \
    _Static_assert(offsetof(T, field) == (off) && sizeof(((T *)0)->field) == (width), #T "." #field)
AT(AmPatchEnvelope, patch_bytes, 16, 8); AT(AmPatchEnvelope, patch_len, 24, 4);
AT(AmEvRec, kind, 0, 1); AT(AmEvRec, target_node_id, 4, 4); AT(AmEvRec, handler_id, 8, 4);
AT(AmEvRec, timestamp_ms, 12, 4); AT(AmEvRec, arg0, 16, 8); AT(AmEvRec, arg1, 24, 4); AT(AmEvRec, arg2, 28, 4);
AT(AmEvRec, arg3, 32, 4); AT(AmEvRec, arg4, 36, 4); AT(AmEvRec, aux_seq, 52, 4);
AT(AmBpOp, op, 0, 1); AT(AmBpOp, node_id, 4, 4); AT(AmBpOp, a, 8, 4); AT(AmBpOp, b, 12, 4);
AT(AmBpOp, list_id, 60, 4); AT(AmBpOp, total, 64, 4); AT(AmBpOp, first, 68, 4); AT(AmBpOp, end, 72, 4);
AT(AmBpOp, scroll_gen, 76, 4); AT(AmBpOp, item_h, 84, 4);
AT(AmAppStats, state_bytes_copied, 0, 4); AT(AmAppStats, tree_bytes_copied, 4, 4);
AT(AmAppStats, frame_arena_peak, 8, 4);
_Static_assert(sizeof(AmPatchEnvelope) <= 128 && sizeof(AmEvRec) <= 64 && sizeof(AmBpOp) <= 192 &&
               sizeof(AmAppStats) == 32, "engine_ffi.aln workspace slots");
_Static_assert(AM_OK == 0 && AM_STATUS_PATCH_PENDING == 2 && AM_EV_VIEWPORT == 1 && AM_EV_TAP == 2 &&
               AM_EV_SCROLL == 6 && AM_BP_BIND_EVENT == 11 && AM_BP_LIST_WINDOW == 13 && AM_AMEV_HDR_SIZE == 20 &&
               AM_AMEV_REC_HDR_SIZE == 44 && AM_AMBP_HDR_SIZE == 20 && AM_BC_MAX_BYTES == 4194304, "driver constants");
_Static_assert(AM_MAGIC_AMMQ == 1364020545 && AM_AMMQ_HDR_SIZE == 24 && AM_AMMR_HDR_SIZE == 24 &&
               AM_MAX_MEASURE_BATCH == 512, "engine_leaf_s.als constants");

int64_t bench_ammq_count(const uint8_t *q, int64_t n);
int64_t bench_measure_reply(const uint8_t *q, int64_t n, uint8_t *out, int64_t cap, int64_t count, int64_t fixed);

const AmAotVTable *am_bench_aot_get_vtable(void) __attribute__((weak));
const AmAotVTable *am_bench_aot_get_vtable(void) { return NULL; }

AmIosHost *bench_ios_host(void) {
    static AmMockUIKit mock;
    am_mock_uikit_init(&mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    return am_ios_host_create(0, &ops, &mock);
}

/* The driver's stats read goes through here so that the self-check can rename it like the timed calls. */
void bench_stats(const AmApp *app, AmAppStats *out) { am_app_get_stats(app, out); }

/* Shim statuses, outside the engine (-31..2) and iOS host (-102..-100) ranges. */
enum { BENCH_BAD_MEASURES = -200, BENCH_CLOCK_FAILED = -201 };

/* Monotonic nanoseconds, or -1 when the clock can't be read or represented. */
static int64_t ns_now(void) {
    struct timespec ts;
    int64_t scaled, ns;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0 || (uint64_t)ts.tv_nsec > 999999999U ||
        __builtin_mul_overflow((int64_t)ts.tv_sec, (int64_t)1000000000, &scaled) ||
        __builtin_add_overflow(scaled, (int64_t)ts.tv_nsec, &ns))
        return -1;
    return ns;
}

/* Close the interval opened at t0; returns rc, or BENCH_CLOCK_FAILED when either read failed. */
static int stop(int rc, int64_t t0, int64_t *ns) {
    int64_t t1 = ns_now();
    if (t0 < 0 || t1 < 0 || __builtin_sub_overflow(t1, t0, ns)) {
        *ns = 0;
        return BENCH_CLOCK_FAILED;
    }
    return rc;
}

/* Answer up to `rounds` measure batches; a malformed batch returns BENCH_BAD_MEASURES. */
static int settle(AmApp *app, AmPatchEnvelope *pe, AmMeasureEnvelope *me, int rc, int rounds, int fixed) {
    static uint8_t reply[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    for (; rc == AM_STATUS_MEASURE_PENDING && rounds > 0; --rounds) {
        int64_t count = bench_ammq_count(me->ammq_bytes, me->ammq_len);
        if (count < 0 || am_ammr_write_header(reply, sizeof(reply), me->round, me->pending_token,
                                              me->measure_env_gen, (uint32_t)count) != (int)AM_AMMR_HDR_SIZE)
            return BENCH_BAD_MEASURES;
        int64_t n = bench_measure_reply(me->ammq_bytes, me->ammq_len, reply, sizeof(reply), count, fixed);
        if (n < 0) return BENCH_BAD_MEASURES;
        rc = am_app_provide_measures(app, me->pending_token, reply, (size_t)n, pe, me);
    }
    return rc;
}

int bench_step(AmApp *app, const uint8_t *ev, size_t n, AmPatchEnvelope *pe, int rounds, int fixed, int64_t *ns) {
    AmMeasureEnvelope me;
    int64_t t0 = ns_now();
    int rc = settle(app, pe, &me, am_app_step(app, ev, n, pe, &me), rounds, fixed);
    return stop(rc, t0, ns);
}

/* A requested host reset reports as status 1. */
int bench_apply(AmIosHost *host, const AmPatchEnvelope *pe, int64_t *ns) {
    bool reset = false;
    int64_t t0 = ns_now();
    int rc = am_ios_host_apply_patch(host, pe, &reset);
    return stop(rc == AM_OK && reset ? 1 : rc, t0, ns);
}

int bench_commit(AmApp *app, const AmPatchEnvelope *pe, int64_t *ns) {
    int64_t t0 = ns_now();
    return stop(am_app_commit(app, pe->pending_token), t0, ns);
}

#ifndef ALIEN_TOUCH_RELEASE
_Static_assert(sizeof(AmReloadAuth) <= 64 && AM_RELOAD_KEY_BYTES == 32 && AM_RELOAD_NONCE_BYTES == 16 &&
               AM_RELOAD_REQ_HDR == 60, "bench_reload_iter.aln blocks");

/* One authenticated reload through host apply and commit. `stage` counts the calls that succeeded. */
int bench_reload(AmApp *app, AmIosHost *host, AmReloadAuth *auth, const uint8_t *req, size_t n, AmPatchEnvelope *pe,
                 int64_t *ns, int32_t *stage) {
    AmMeasureEnvelope me;
    uint8_t mac[32];
    bool reset = false;
    *stage = 0;
    int64_t t0 = ns_now();
    int rc = am_app_hot_reload_authenticated(app, auth, req, n, NULL, 0, pe, &me, mac);
    rc = settle(app, pe, &me, rc, 4, 1);
    if (rc != AM_STATUS_PATCH_PENDING) return rc;
    *stage = 1;
    rc = am_ios_host_apply_patch(host, pe, &reset);
    if (rc != AM_OK || reset) return rc == AM_OK ? 1 : rc;
    *stage = 2;
    rc = stop(am_app_commit(app, pe->pending_token), t0, ns);
    if (rc == AM_OK) *stage = 3;
    return rc;
}
#endif
