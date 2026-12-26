/*
 * bench/touch/am_napi_addon.c -- JS + Native C11 Boundary Proxy addon for
 * AlienTouch benchmarks (Arms 4 and 5 of docs/TOUCH.md section 7.1).
 *
 * Exposes the shared C11 engine (am_vm.c + am_layout.c + am_reconcile.c +
 * am_codec.c + am_runtime.c + am_reload.c + am_ios_reconciler.c +
 * AMUIKitMockRuntime.c) to JavaScript so a V8 (JIT and --jitless) driver
 * can execute the identical 5 benchmark workloads and verify per-frame
 * AMBP patch hashes byte-for-byte against the native bench_engine runs.
 *
 * Every N-API entrypoint validates argc exactly, null-checks every
 * unwrap_handle return, calls napi_is_buffer before napi_get_buffer_info
 * on every Buffer parameter, uses BigInt for every uint64_t token exchange
 * so tokens > 2^53 - 1 never silently lose precision, and unconditionally
 * calls am_app_abort(... AM_ABORT_VALIDATION) when make_envelope fails
 * after AM_STATUS_PATCH_PENDING or AM_STATUS_MEASURE_PENDING so no pending
 * token is ever stranded. createApp cleans up h->app/h->host/h->bc_copy/h
 * on any error path (including when napi_create_external itself fails) so
 * nothing leaks when the addon reports an error to JS.
 *
 * Labeled honestly in the report as:
 *   "JS + Native C11 Boundary Proxy (V8 JIT, modeled on RN Fabric;
 *    not upstream React Native / Yoga)"
 * and under `node --jitless` as a sensitivity probe (not Hermes).
 * Build:
 *   Compile the am_ios, am_mock, am_core, am_core_aot, am_core_reload, am_anim, am_codec, am_layout, am_reload,
 *   am_reconcile and am_vm leaves with `build/alien --alien-s --hidden --target x86-64-linux -O2 --verify-ir`.
 *   clang -shared -fPIC -std=c11 -O2 -Wall -Wextra -Werror \
 *     -Ibench/touch -Iext/touch/core -Iext/touch/ios \
 *     bench/touch/am_napi_addon.c ext/touch/core/am_*.c \
 *     ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c \
 *     am_ios_leaf_s.o am_core_leaf_s.o am_core_aot_leaf_s.o am_core_reload_leaf_s.o \
 *     am_anim_leaf_s.o am_codec_leaf_s.o am_layout_leaf_s.o am_reload_leaf_s.o am_reconcile_leaf_s.o \
 *     am_vm_leaf_s.o am_mock_leaf_s.o -o am_napi_addon.node
 */
#define _POSIX_C_SOURCE 200809L
#include "am_napi_minimal.h"
#include "am_runtime.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"

#include <stddef.h>
#include <string.h>
#include <stdlib.h>

/* Wrap a napi call: on any non-ok status throw and return NULL. */
#define NAPI_CALL(env, expr) do { \
    napi_status _s = (expr); \
    if (_s != napi_ok) { napi_throw_error((env), NULL, #expr); return NULL; } \
} while (0)

/* Per-app handle: owns the AmApp, the AMBC byte copy, the iOS mock host +
 * UIKit mock, and the host-op function table. One persistent AmIosHost +
 * AmMockUIKit are allocated per createApp() call (matching bench_engine.aln's
 * end-to-end path) so the shadow tree accumulates committed state across
 * every frame of the run. */
typedef struct {
    AmApp *app;
    uint8_t *bc_copy;
    size_t   bc_len;
    AmMockUIKit mock;
    AmIosHost  *host; /* created lazily on the first applyPatch() call. */
    AMUIKitOps ops;
    /* Active JS-VNode tree marshaling state (used only during stepJsTree). */
    const uint8_t *js_tree_buf;
    size_t         js_tree_len;
    napi_env       js_env;
    napi_value     js_row_fn;
    bool           has_js_row_fn;
} HandleData;

/* Active HandleData during synchronous stepJsTree -> AmAotVTable callbacks. */
static HandleData *g_active_js_handle = NULL;

/* Free every resource owned by a HandleData. Safe to call on a partially-
 * initialized handle (NULL fields are skipped). Used both by N-API's
 * finalizer and by the createApp error paths. */
static void handle_destroy(HandleData *h) {
    if (h == NULL) return;
    if (h->host != NULL) am_ios_host_destroy(h->host);
    if (h->app  != NULL) am_app_destroy(h->app);
    free(h->bc_copy);
    free(h);
}

static void handle_finalize(napi_env env, void *data, void *hint) {
    (void)env; (void)hint;
    handle_destroy((HandleData *)data);
}

/* Unwrap an external into its HandleData* or NULL on failure. Callers must
 * check for NULL BEFORE dereferencing and throw accordingly (per
 * CRITICAL finding C1/M1 in the Neon review). */
static HandleData *unwrap_handle(napi_env env, napi_value v) {
    void *data = NULL;
    napi_status s = napi_get_value_external(env, v, &data);
    if (s != napi_ok) return NULL;
    return (HandleData *)data;
}

/* Local snprintf shim so this addon stays off <stdio.h> for v8-abi
 * portability: writes "<fn>: wrong argc want=<want> got=<got>" into buf. */
static void argc_msg(char *buf, size_t cap, const char *fn,
                     size_t want, size_t got) {
    const char *suffix = ": wrong argc";
    size_t p = 0;
    for (size_t i = 0; fn[i] && p + 1 < cap; ++i) buf[p++] = fn[i];
    for (size_t i = 0; suffix[i] && p + 1 < cap; ++i) buf[p++] = suffix[i];
    /* Append " want=<want> got=<got>" using tiny integer formatter. */
    const char *w = " want=";
    for (size_t i = 0; w[i] && p + 1 < cap; ++i) buf[p++] = w[i];
    char tmp[32]; int t = 0;
    uint64_t v = (uint64_t)want;
    if (v == 0) { tmp[t++] = '0'; } else {
        while (v > 0 && t < (int)sizeof(tmp)) { tmp[t++] = (char)('0' + (v % 10)); v /= 10; }
    }
    while (t > 0 && p + 1 < cap) buf[p++] = tmp[--t];
    const char *g = " got=";
    for (size_t i = 0; g[i] && p + 1 < cap; ++i) buf[p++] = g[i];
    t = 0; v = (uint64_t)got;
    if (v == 0) { tmp[t++] = '0'; } else {
        while (v > 0 && t < (int)sizeof(tmp)) { tmp[t++] = (char)('0' + (v % 10)); v /= 10; }
    }
    while (t > 0 && p + 1 < cap) buf[p++] = tmp[--t];
    buf[p] = '\0';
}

/* Validate exact argc for every entrypoint. Returns true iff `got` equals
 * `want`; otherwise throws a descriptive error and the caller returns NULL. */
static bool check_argc(napi_env env, size_t got, size_t want, const char *fn) {
    if (got == want) return true;
    char msg[96];
    argc_msg(msg, sizeof(msg), fn, want, got);
    napi_throw_error(env, NULL, msg);
    return false;
}

/* Verify a napi_value is a Buffer before napi_get_buffer_info is called.
 * Throws a descriptive error if not and returns false. */
static bool require_buffer(napi_env env, napi_value v, const char *arg_name) {
    bool is_buf = false;
    if (napi_is_buffer(env, v, &is_buf) != napi_ok || !is_buf) {
        char msg[96];
        size_t p = 0;
        for (size_t i = 0; arg_name[i] && p + 1 < sizeof(msg); ++i) msg[p++] = arg_name[i];
        const char *s = " must be a Buffer";
        for (size_t i = 0; s[i] && p + 1 < sizeof(msg); ++i) msg[p++] = s[i];
        msg[p] = '\0';
        napi_throw_error(env, NULL, msg);
        return false;
    }
    return true;
}

/* ------------------------------------------------------------------------- */
/* createApp({ambc, hostPolicy}) -> external handle                          */
/* ------------------------------------------------------------------------- */

static napi_value fn_create(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 1, "createApp")) return NULL;

    napi_value bc_val, host_val;
    NAPI_CALL(env, napi_get_named_property(env, argv[0], "ambc", &bc_val));
    NAPI_CALL(env, napi_get_named_property(env, argv[0], "hostPolicy", &host_val));
    if (!require_buffer(env, bc_val, "options.ambc")) return NULL;
    uint32_t host_policy = 0;
    NAPI_CALL(env, napi_get_value_uint32(env, host_val, &host_policy));
    void *bc_data = NULL;
    size_t bc_len = 0;
    NAPI_CALL(env, napi_get_buffer_info(env, bc_val, &bc_data, &bc_len));

    HandleData *h = calloc(1, sizeof(HandleData));
    if (h == NULL) { napi_throw_error(env, NULL, "oom HandleData"); return NULL; }
    h->bc_copy = malloc(bc_len);
    if (h->bc_copy == NULL) { handle_destroy(h); napi_throw_error(env, NULL, "oom bc_copy"); return NULL; }
    memcpy(h->bc_copy, bc_data, bc_len);
    h->bc_len = bc_len;
    h->app = am_app_create(host_policy);
    if (h->app == NULL) { handle_destroy(h); napi_throw_error(env, NULL, "am_app_create"); return NULL; }
    int rc = am_app_load_bytecode(h->app, h->bc_copy, h->bc_len);
    if (rc != AM_OK) { handle_destroy(h); napi_throw_error(env, NULL, "am_app_load_bytecode"); return NULL; }
    am_mock_uikit_init(&h->mock);
    h->ops = am_mock_uikit_ops();
    h->host = NULL; /* created lazily on first apply() call */

    napi_value ext;
    napi_status s = napi_create_external(env, h, handle_finalize, NULL, &ext);
    if (s != napi_ok) {
        /* Finalizer never ran: free manually so h->app / h->bc_copy / h
         * are not leaked (Neon review C1/M1). */
        handle_destroy(h);
        napi_throw_error(env, NULL, "napi_create_external");
        return NULL;
    }
    return ext;
}

/* ------------------------------------------------------------------------- */
/* step(handle, amevBuffer) -> {status, patch, measure}                      */
/* ------------------------------------------------------------------------- */

/* Build the JS envelope object. On ANY N-API failure inside this builder
 * after the engine has already staged a pending token (AM_STATUS_PATCH_
 * PENDING / AM_STATUS_MEASURE_PENDING), unconditionally call
 * am_app_abort(... AM_ABORT_VALIDATION) so the engine never has a stranded
 * pending token (Neon review C1/M1). */
#define ABORT_PENDING_AND_RETURN_NULL(h_, tok_, msg_) do { \
    (void)am_app_abort((h_)->app, (uint64_t)(tok_), AM_ABORT_VALIDATION); \
    napi_throw_error(env, NULL, (msg_)); \
    return NULL; \
} while (0)

#define NAPI_OR_ABORT(expr_, h_, tok_, msg_) do { \
    napi_status _s = (expr_); \
    if (_s != napi_ok) { ABORT_PENDING_AND_RETURN_NULL(h_, tok_, msg_); } \
} while (0)

/* Conditional-abort variant: on any N-API failure, aborts the staged
 * pending token (patch or measure) ONLY when rc is a pending status; for
 * any other rc the engine has no pending token to strand so we just throw.
 * Guarantees the three early property assignments in make_envelope
 * (`napi_create_object`, `napi_create_int64(status)`,
 * `napi_set_named_property("status")`) unconditionally release any staged
 * pending token on failure (Neon R2 L-1). */
#define NAPI_OR_ABORT_IF_PENDING(expr_, h_, rc_, p_, m_, msg_) do { \
    napi_status _s = (expr_); \
    if (_s != napi_ok) { \
        if ((rc_) == AM_STATUS_PATCH_PENDING) { \
            (void)am_app_abort((h_)->app, (uint64_t)((p_)->pending_token), \
                               AM_ABORT_VALIDATION); \
        } else if ((rc_) == AM_STATUS_MEASURE_PENDING) { \
            (void)am_app_abort((h_)->app, (uint64_t)((m_)->pending_token), \
                               AM_ABORT_VALIDATION); \
        } \
        napi_throw_error(env, NULL, (msg_)); \
        return NULL; \
    } \
} while (0)

static napi_value make_envelope(napi_env env, HandleData *h, int rc,
                                AmPatchEnvelope *p, AmMeasureEnvelope *m) {
    napi_value out;
    NAPI_OR_ABORT_IF_PENDING(napi_create_object(env, &out),
                             h, rc, p, m, "napi_create_object(envelope)");
    napi_value status;
    NAPI_OR_ABORT_IF_PENDING(napi_create_int64(env, (int64_t)rc, &status),
                             h, rc, p, m, "napi_create_int64(status)");
    NAPI_OR_ABORT_IF_PENDING(napi_set_named_property(env, out, "status", status),
                             h, rc, p, m, "set envelope.status");
    if (rc == AM_STATUS_PATCH_PENDING) {
        uint64_t tok = p->pending_token;
        napi_value tok_val;
        NAPI_OR_ABORT(napi_create_bigint_uint64(env, tok, &tok_val),
                      h, tok, "napi_create_bigint_uint64(pendingToken)");
        NAPI_OR_ABORT(napi_set_named_property(env, out, "pendingToken", tok_val),
                      h, tok, "set pendingToken");
        void *copy = NULL;
        napi_value buf;
        NAPI_OR_ABORT(napi_create_buffer_copy(env, p->patch_len, p->patch_bytes,
                                              &copy, &buf),
                      h, tok, "napi_create_buffer_copy(patch)");
        NAPI_OR_ABORT(napi_set_named_property(env, out, "patch", buf),
                      h, tok, "set patch");
        napi_value gen;
        NAPI_OR_ABORT(napi_create_uint32(env, p->measure_env_gen, &gen),
                      h, tok, "create measureEnvGen");
        NAPI_OR_ABORT(napi_set_named_property(env, out, "measureEnvGen", gen),
                      h, tok, "set measureEnvGen");
    } else if (rc == AM_STATUS_MEASURE_PENDING) {
        uint64_t tok = m->pending_token;
        napi_value tok_val;
        NAPI_OR_ABORT(napi_create_bigint_uint64(env, tok, &tok_val),
                      h, tok, "napi_create_bigint_uint64(measure pendingToken)");
        NAPI_OR_ABORT(napi_set_named_property(env, out, "pendingToken", tok_val),
                      h, tok, "set pendingToken");
        napi_value round;
        NAPI_OR_ABORT(napi_create_uint32(env, (uint32_t)m->round, &round),
                      h, tok, "create round");
        NAPI_OR_ABORT(napi_set_named_property(env, out, "round", round),
                      h, tok, "set round");
        napi_value gen;
        NAPI_OR_ABORT(napi_create_uint32(env, m->measure_env_gen, &gen),
                      h, tok, "create measureEnvGen");
        NAPI_OR_ABORT(napi_set_named_property(env, out, "measureEnvGen", gen),
                      h, tok, "set measureEnvGen");
        void *copy = NULL;
        napi_value buf;
        NAPI_OR_ABORT(napi_create_buffer_copy(env, m->ammq_len, m->ammq_bytes,
                                              &copy, &buf),
                      h, tok, "napi_create_buffer_copy(ammq)");
        NAPI_OR_ABORT(napi_set_named_property(env, out, "ammq", buf),
                      h, tok, "set ammq");
    }
    return out;
}

static napi_value fn_step(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value argv[2];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 2, "step")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "step: null handle"); return NULL; }
    if (!require_buffer(env, argv[1], "amev")) return NULL;
    void *data; size_t len;
    NAPI_CALL(env, napi_get_buffer_info(env, argv[1], &data, &len));
    AmPatchEnvelope patch;
    AmMeasureEnvelope meas;
    int rc = am_app_step(h->app, (const uint8_t *)data, len, &patch, &meas);
    return make_envelope(env, h, rc, &patch, &meas);
}

static napi_value fn_provide_measures(napi_env env, napi_callback_info info) {
    size_t argc = 3;
    napi_value argv[3];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 3, "provideMeasures")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "provideMeasures: null handle"); return NULL; }
    uint64_t tok;
    bool lossless = false;
    NAPI_CALL(env, napi_get_value_bigint_uint64(env, argv[1], &tok, &lossless));
    if (!lossless) {
        napi_throw_error(env, NULL, "provideMeasures: pendingToken BigInt not lossless");
        return NULL;
    }
    if (!require_buffer(env, argv[2], "ammr")) return NULL;
    void *data; size_t len;
    NAPI_CALL(env, napi_get_buffer_info(env, argv[2], &data, &len));
    AmPatchEnvelope patch;
    AmMeasureEnvelope meas;
    int rc = am_app_provide_measures(h->app, tok, (const uint8_t *)data,
                                     len, &patch, &meas);
    return make_envelope(env, h, rc, &patch, &meas);
}

static napi_value fn_provide_measures_js(napi_env env, napi_callback_info info) {
    size_t argc = 4;
    napi_value argv[4];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 4, "provideMeasuresJs")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "provideMeasuresJs: null handle"); return NULL; }
    uint64_t tok;
    bool lossless = false;
    NAPI_CALL(env, napi_get_value_bigint_uint64(env, argv[1], &tok, &lossless));
    if (!lossless) {
        napi_throw_error(env, NULL, "provideMeasuresJs: pendingToken BigInt not lossless");
        return NULL;
    }
    if (!require_buffer(env, argv[2], "ammr")) return NULL;
    void *data; size_t len;
    NAPI_CALL(env, napi_get_buffer_info(env, argv[2], &data, &len));
    napi_valuetype rft = napi_undefined;
    (void)napi_typeof(env, argv[3], &rft);
    h->js_env = env;
    h->js_row_fn = argv[3];
    h->has_js_row_fn = (rft == napi_function);
    g_active_js_handle = h;
    AmPatchEnvelope patch;
    AmMeasureEnvelope meas;
    am_memset(&patch, 0, sizeof(patch));
    am_memset(&meas, 0, sizeof(meas));
    int rc = am_app_provide_measures(h->app, tok, (const uint8_t *)data,
                                     len, &patch, &meas);
    g_active_js_handle = NULL;
    h->has_js_row_fn = false;
    return make_envelope(env, h, rc, &patch, &meas);
}

static napi_value fn_commit(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value argv[2];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 2, "commit")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "commit: null handle"); return NULL; }
    uint64_t tok;
    bool lossless = false;
    NAPI_CALL(env, napi_get_value_bigint_uint64(env, argv[1], &tok, &lossless));
    if (!lossless) {
        napi_throw_error(env, NULL, "commit: pendingToken BigInt not lossless");
        return NULL;
    }
    int rc = am_app_commit(h->app, tok);
    napi_value out;
    NAPI_CALL(env, napi_create_int64(env, (int64_t)rc, &out));
    return out;
}

static napi_value fn_abort(napi_env env, napi_callback_info info) {
    size_t argc = 3;
    napi_value argv[3];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 3, "abort")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "abort: null handle"); return NULL; }
    uint64_t tok;
    bool lossless = false;
    NAPI_CALL(env, napi_get_value_bigint_uint64(env, argv[1], &tok, &lossless));
    if (!lossless) {
        napi_throw_error(env, NULL, "abort: pendingToken BigInt not lossless");
        return NULL;
    }
    int64_t reason;
    NAPI_CALL(env, napi_get_value_int64(env, argv[2], &reason));
    int rc = am_app_abort(h->app, tok, (AmAbortReason)reason);
    napi_value out;
    NAPI_CALL(env, napi_create_int64(env, (int64_t)rc, &out));
    return out;
}

/* applyPatch(handle, patchBuffer, measureEnvGen) -> int rc. Routes the
 * staged AMBP bytes through the persistent AmIosHost + AmMockUIKit created
 * lazily on the first call. Fails loudly (throws) if am_ios_host_apply_patch
 * returns != AM_OK or requests a host reset (Neon review H3). */
static napi_value fn_apply_patch(napi_env env, napi_callback_info info) {
    size_t argc = 3;
    napi_value argv[3];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 3, "applyPatch")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "applyPatch: null handle"); return NULL; }
    if (!require_buffer(env, argv[1], "patch")) return NULL;
    void *data; size_t len;
    NAPI_CALL(env, napi_get_buffer_info(env, argv[1], &data, &len));
    /* patch_len is a uint32_t and AMBP frames are capped at
     * AM_PATCH_BUF_BYTES: reject oversized Buffers instead of silently
     * truncating their length (R15 M-5). */
    if (len > (size_t)AM_PATCH_BUF_BYTES) {
        napi_throw_error(env, NULL, "applyPatch: patch exceeds AM_PATCH_BUF_BYTES");
        return NULL;
    }
    uint32_t measure_env_gen = 0;
    NAPI_CALL(env, napi_get_value_uint32(env, argv[2], &measure_env_gen));
    if (h->host == NULL) {
        h->host = am_ios_host_create(0, &h->ops, &h->mock);
        if (h->host == NULL) {
            napi_throw_error(env, NULL, "am_ios_host_create");
            return NULL;
        }
        if (h->bc_copy != NULL && h->bc_len > 0U) {
            (void)am_ios_host_load_bytecode(h->host, h->bc_copy, h->bc_len);
        }
    }
    bool need_reset = false;
    AmPatchEnvelope env_struct;
    memset(&env_struct, 0, sizeof(env_struct));
    env_struct.patch_bytes = (const uint8_t *)data;
    env_struct.patch_len = (uint32_t)len;
    env_struct.measure_env_gen = measure_env_gen;
    int rc = am_ios_host_apply_patch(h->host, &env_struct, &need_reset);
    if (rc != AM_OK || need_reset) {
        char msg[96];
        size_t p = 0;
        const char *base = "am_ios_host_apply_patch failed rc=";
        for (size_t i = 0; base[i] && p + 1 < sizeof(msg); ++i) msg[p++] = base[i];
        char tmp[16]; int t = 0; int v = rc;
        bool neg = v < 0;
        if (neg) v = -v;
        if (v == 0) tmp[t++] = '0';
        while (v > 0 && t < (int)sizeof(tmp)) { tmp[t++] = (char)('0' + (v % 10)); v /= 10; }
        if (neg && p + 1 < sizeof(msg)) msg[p++] = '-';
        while (t > 0 && p + 1 < sizeof(msg)) msg[p++] = tmp[--t];
        if (need_reset) {
            const char *n = " need_reset";
            for (size_t i = 0; n[i] && p + 1 < sizeof(msg); ++i) msg[p++] = n[i];
        }
        msg[p] = '\0';
        napi_throw_error(env, NULL, msg);
        return NULL;
    }
    napi_value out;
    NAPI_CALL(env, napi_create_int64(env, (int64_t)rc, &out));
    return out;
}

static napi_value fn_stats(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 1, "stats")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "stats: null handle"); return NULL; }
    AmAppStats stats;
    am_app_get_stats(h->app, &stats);
    napi_value out;
    NAPI_CALL(env, napi_create_object(env, &out));
    napi_value v;
#define SET_U32(name, val) do { \
    NAPI_CALL(env, napi_create_uint32(env, (uint32_t)(val), &v)); \
    NAPI_CALL(env, napi_set_named_property(env, out, name, v)); \
} while (0)
    SET_U32("stateBytesCopied", stats.state_bytes_copied);
    SET_U32("treeBytesCopied", stats.tree_bytes_copied);
    SET_U32("frameArenaPeak", stats.frame_arena_peak);
    SET_U32("lastPatchBytes", stats.last_patch_bytes);
    SET_U32("lastPatchOps", stats.last_patch_ops);
#undef SET_U32
    return out;
}

static napi_value fn_committed_view_epoch(napi_env env, napi_callback_info info) {
    size_t argc = 1; napi_value argv[1];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 1, "committedViewEpoch")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "committedViewEpoch: null handle"); return NULL; }
    napi_value v;
    NAPI_CALL(env, napi_create_uint32(env, am_app_committed_view_epoch(h->app), &v));
    return v;
}

static napi_value fn_committed_frame_seq(napi_env env, napi_callback_info info) {
    size_t argc = 1; napi_value argv[1];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 1, "committedFrameSeq")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "committedFrameSeq: null handle"); return NULL; }
    napi_value v;
    NAPI_CALL(env, napi_create_uint32(env, am_app_committed_frame_seq(h->app), &v));
    return v;
}

/* ------------------------------------------------------------------------- */
/* Real JS-VNode -> C11 AmAotVTable bridge (ZERO am_vm execution, Neon H2)   */
/* ------------------------------------------------------------------------- */
/*
 * Compact flat LE wire format produced by JS from its real JS VNode objects:
 *   Node :=
 *     kind:u8, has_style:u8, prop_count:u8, bind_count:u8,
 *     has_extra:u8, _pad:u8, child_count:u16,
 *     key:i64,
 *     [style: 17 x i32 LE, iff has_style != 0],
 *     prop_count x (prop_id:u16, is_str:u8, _pad:u8,
 *                   [i32_val:i32 if is_str==0 | len:u16 + bytes[len] if is_str==1]),
 *     bind_count x (ev_kind:u8, handler_id:u32),
 *     [extra_count:u8 + extra_count x i64 LE, iff has_extra != 0],
 *     child_count x Node (recursively).
 */

static bool js_rd_u8(const uint8_t *b, size_t n, size_t *p, uint8_t *out) {
    if (*p + 1U > n) return false;
    *out = b[(*p)++];
    return true;
}

static bool js_rd_u16(const uint8_t *b, size_t n, size_t *p, uint16_t *out) {
    if (*p + 2U > n) return false;
    *out = am_rd_u16(b + *p);
    *p += 2U;
    return true;
}

static bool js_rd_u32(const uint8_t *b, size_t n, size_t *p, uint32_t *out) {
    if (*p + 4U > n) return false;
    *out = am_rd_u32(b + *p);
    *p += 4U;
    return true;
}

static bool js_rd_i32(const uint8_t *b, size_t n, size_t *p, int32_t *out) {
    if (*p + 4U > n) return false;
    *out = am_rd_i32(b + *p);
    *p += 4U;
    return true;
}

static bool js_rd_i64(const uint8_t *b, size_t n, size_t *p, int64_t *out) {
    if (*p + 8U > n) return false;
    *out = am_rd_i64(b + *p);
    *p += 8U;
    return true;
}

static int decode_js_vnode(AmExecCtx *ctx, const uint8_t *b, size_t n,
                           size_t *pos, uint32_t depth, AmVal *out) {
    if (depth > AM_MAX_TREE_DEPTH) return AM_ERR_STACK;
    uint8_t kind = 0, has_style = 0, prop_count = 0, bind_count = 0;
    uint8_t has_extra = 0, pad = 0;
    uint16_t child_count = 0;
    int64_t key = 0;
    if (!js_rd_u8(b, n, pos, &kind) || !js_rd_u8(b, n, pos, &has_style) ||
        !js_rd_u8(b, n, pos, &prop_count) || !js_rd_u8(b, n, pos, &bind_count) ||
        !js_rd_u8(b, n, pos, &has_extra) || !js_rd_u8(b, n, pos, &pad) ||
        !js_rd_u16(b, n, pos, &child_count) || !js_rd_i64(b, n, pos, &key)) {
        return AM_ERR_INVALID;
    }
    int err = 0;
    AmVal style_val = AM_NIL;
    if (has_style != 0U) {
        AmVal sf[AM_VN_STYLE_FIELDS];
        for (uint32_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) {
            int32_t sv = 0;
            if (!js_rd_i32(b, n, pos, &sv)) return AM_ERR_INVALID;
            sf[i] = am_val_from_i59((int64_t)sv);
        }
        style_val = am_rt_mk_vec(ctx, sf, AM_VN_STYLE_FIELDS, &err);
        if (err != 0) return err;
    }

    AmVal props_val = AM_NIL;
    if (prop_count > 0U) {
        if (prop_count > 64U) return AM_ERR_INVALID;
        AmVal pv[64];
        for (uint32_t i = 0; i < prop_count; ++i) {
            uint16_t pid = 0;
            uint8_t is_str = 0, ppad = 0;
            if (!js_rd_u16(b, n, pos, &pid) || !js_rd_u8(b, n, pos, &is_str) ||
                !js_rd_u8(b, n, pos, &ppad)) {
                return AM_ERR_INVALID;
            }
            AmVal val = AM_NIL;
            if (is_str == 0U) {
                int32_t iv = 0;
                if (!js_rd_i32(b, n, pos, &iv)) return AM_ERR_INVALID;
                val = am_val_from_i59((int64_t)iv);
            } else {
                uint16_t slen = 0;
                if (!js_rd_u16(b, n, pos, &slen) || *pos + slen > n) return AM_ERR_INVALID;
                val = am_rt_mk_str(ctx, b + *pos, slen, &err);
                *pos += slen;
                if (err != 0) return err;
            }
            pv[i] = am_rt_mk_pair(ctx, am_val_from_i59((int64_t)pid), val, &err);
            if (err != 0) return err;
        }
        props_val = am_rt_mk_vec(ctx, pv, prop_count, &err);
        if (err != 0) return err;
    }

    AmVal binds_val = AM_NIL;
    if (bind_count > 0U) {
        if (bind_count > 16U) return AM_ERR_INVALID;
        AmVal bv[16];
        for (uint32_t i = 0; i < bind_count; ++i) {
            uint8_t evk = 0;
            uint32_t hid = 0;
            if (!js_rd_u8(b, n, pos, &evk) || !js_rd_u32(b, n, pos, &hid)) return AM_ERR_INVALID;
            bv[i] = am_rt_mk_pair(ctx, am_val_from_i59((int64_t)evk),
                                  am_val_from_i59((int64_t)hid), &err);
            if (err != 0) return err;
        }
        binds_val = am_rt_mk_vec(ctx, bv, bind_count, &err);
        if (err != 0) return err;
    }

    AmVal extra_val = AM_NIL;
    if (has_extra != 0U) {
        uint8_t en = 0;
        if (!js_rd_u8(b, n, pos, &en) || en > 8U) return AM_ERR_INVALID;
        AmVal ev[8];
        for (uint32_t i = 0; i < en; ++i) {
            int64_t xv = 0;
            if (!js_rd_i64(b, n, pos, &xv)) return AM_ERR_INVALID;
            ev[i] = am_val_from_i59(xv);
        }
        extra_val = am_rt_mk_vec(ctx, ev, en, &err);
        if (err != 0) return err;
    }

    AmVal children_val = AM_NIL;
    if (child_count > 0U) {
        /* child_count is a wire u16, so it can never exceed AM_MAX_CHILDREN;
         * pin that at compile time instead of a tautological runtime compare
         * that gcc rejects under -Werror=type-limits (R15 M-5). */
        _Static_assert((uint32_t)AM_MAX_CHILDREN >= (uint32_t)UINT16_MAX,
                       "u16 child_count must always fit AM_MAX_CHILDREN");
        AmVal stack_c[64];
        AmVal *cv = (child_count <= 64U) ? stack_c : (AmVal *)malloc(sizeof(AmVal) * child_count);
        if (cv == NULL) return AM_ERR_OOM;
        for (uint32_t i = 0; i < child_count; ++i) {
            int rc = decode_js_vnode(ctx, b, n, pos, depth + 1U, &cv[i]);
            if (rc != AM_OK) {
                if (cv != stack_c) free(cv);
                return rc;
            }
        }
        children_val = am_rt_mk_vec(ctx, cv, child_count, &err);
        if (cv != stack_c) free(cv);
        if (err != 0) return err;
    }

    AmVal args[AM_VN_ARGC_MAX];
    args[AM_VN_ARG_KIND]     = am_val_from_i59((int64_t)kind);
    args[AM_VN_ARG_KEY]      = am_val_from_i59(key);
    args[AM_VN_ARG_PROPS]    = props_val;
    args[AM_VN_ARG_BINDS]    = binds_val;
    args[AM_VN_ARG_CHILDREN] = children_val;
    args[AM_VN_ARG_STYLE]    = style_val;
    args[AM_VN_ARG_EXTRA]    = extra_val;
    *out = am_rt_mk_vnode(ctx, args, AM_VN_ARGC_MAX, &err);
    return err == 0 ? AM_OK : err;
}

static const uint8_t JS_BRIDGE_SCHEMA_DESC[3] = { 0U, 0U, 2U }; /* type_count=0, root=SD_I59 */

static int js_aot_init(AmExecCtx *ctx, AmVal *out_state) {
    (void)ctx;
    *out_state = am_val_from_i59(0);
    return AM_OK;
}

static int js_aot_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out_pair) {
    (void)ev;
    int err = 0;
    *out_pair = am_rt_mk_pair(ctx, state, AM_NIL, &err);
    return err == 0 ? AM_OK : err;
}

static int js_aot_view(AmExecCtx *ctx, AmVal state, AmVal *out_vnode) {
    (void)state;
    HandleData *h = g_active_js_handle;
    if (h == NULL || h->js_tree_buf == NULL || h->js_tree_len == 0U) return AM_ERR_INVALID;
    size_t pos = 0;
    int rc = decode_js_vnode(ctx, h->js_tree_buf, h->js_tree_len, &pos, 0, out_vnode);
    if (rc != AM_OK || pos != h->js_tree_len) return AM_ERR_INVALID;
    return AM_OK;
}

static int js_aot_render_row(AmExecCtx *ctx, AmVal state, int64_t list_id,
                             int64_t row_idx, AmVal *out_vnode) {
    (void)state;
    HandleData *h = g_active_js_handle;
    if (h == NULL || !h->has_js_row_fn) return AM_ERR_INVALID;
    napi_value undef = NULL, j_lid = NULL, j_idx = NULL, res = NULL;
    if (napi_get_undefined(h->js_env, &undef) != napi_ok ||
        napi_create_int32(h->js_env, (int32_t)list_id, &j_lid) != napi_ok ||
        napi_create_int32(h->js_env, (int32_t)row_idx, &j_idx) != napi_ok) {
        return AM_ERR_INVALID;
    }
    napi_value argv[2] = { j_lid, j_idx };
    if (napi_call_function(h->js_env, undef, h->js_row_fn, 2, argv, &res) != napi_ok) {
        return AM_ERR_INVALID;
    }
    bool is_buf = false;
    if (napi_is_buffer(h->js_env, res, &is_buf) != napi_ok || !is_buf) return AM_ERR_INVALID;
    void *data = NULL;
    size_t len = 0;
    if (napi_get_buffer_info(h->js_env, res, &data, &len) != napi_ok || data == NULL || len == 0U) {
        return AM_ERR_INVALID;
    }
    size_t pos = 0;
    int rc = decode_js_vnode(ctx, (const uint8_t *)data, len, &pos, 0, out_vnode);
    if (rc != AM_OK || pos != len) return AM_ERR_INVALID;
    return AM_OK;
}

static AmAotVTable JS_BRIDGE_VTABLE = {
    1U, 0U, UINT64_C(0), JS_BRIDGE_SCHEMA_DESC, 3U, 0U,
    js_aot_init, js_aot_update, js_aot_view, NULL, NULL
};

static AmAotVTable JS_BRIDGE_VTABLE_LAZY = {
    1U, 0U, UINT64_C(0), JS_BRIDGE_SCHEMA_DESC, 3U, 0U,
    js_aot_init, js_aot_update, js_aot_view, js_aot_render_row, NULL
};

static void ensure_js_vtable_hashes(void) {
    if (JS_BRIDGE_VTABLE.schema_hash == 0U) {
        uint64_t h = am_schema_hash(JS_BRIDGE_SCHEMA_DESC, 3U);
        JS_BRIDGE_VTABLE.schema_hash = h;
        JS_BRIDGE_VTABLE_LAZY.schema_hash = h;
    }
}

/* createJsTreeApp({hostPolicy, hasLazyList}) -> handle (ZERO am_vm bytecode!) */
static napi_value fn_create_js_tree_app(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 1, "createJsTreeApp")) return NULL;

    uint32_t policy = 0;
    bool has_lazy = false;
    napi_value pv = NULL, lv = NULL;
    if (napi_get_named_property(env, argv[0], "hostPolicy", &pv) == napi_ok) {
        napi_valuetype pt;
        if (napi_typeof(env, pv, &pt) == napi_ok && pt == napi_number) {
            (void)napi_get_value_uint32(env, pv, &policy);
        }
    }
    if (napi_get_named_property(env, argv[0], "hasLazyList", &lv) == napi_ok) {
        napi_valuetype lt;
        if (napi_typeof(env, lv, &lt) == napi_ok && lt == napi_boolean) {
            (void)napi_get_value_bool(env, lv, &has_lazy);
        }
    }

    HandleData *h = (HandleData *)calloc(1, sizeof(*h));
    if (h == NULL) { napi_throw_error(env, NULL, "OOM"); return NULL; }
    am_mock_uikit_init(&h->mock);
    h->ops = am_mock_uikit_ops();
    h->app = am_app_create(policy);
    if (h->app == NULL) { handle_destroy(h); napi_throw_error(env, NULL, "am_app_create failed"); return NULL; }
    ensure_js_vtable_hashes();
    int rc = am_app_register_aot(h->app, has_lazy ? &JS_BRIDGE_VTABLE_LAZY : &JS_BRIDGE_VTABLE);
    if (rc != AM_OK) { handle_destroy(h); napi_throw_error(env, NULL, "am_app_register_aot failed"); return NULL; }
    napi_value ext = NULL;
    if (napi_create_external(env, h, handle_finalize, NULL, &ext) != napi_ok) {
        handle_destroy(h);
        napi_throw_error(env, NULL, "napi_create_external failed");
        return NULL;
    }
    return ext;
}

/* stepJsTree(handle, amevBuf, vnodeTreeBuf, rowRendererFnOrNull) -> envelope */
static napi_value fn_step_js_tree(napi_env env, napi_callback_info info) {
    size_t argc = 4;
    napi_value argv[4];
    NAPI_CALL(env, napi_get_cb_info(env, info, &argc, argv, NULL, NULL));
    if (!check_argc(env, argc, 4, "stepJsTree")) return NULL;
    HandleData *h = unwrap_handle(env, argv[0]);
    if (h == NULL) { napi_throw_error(env, NULL, "stepJsTree: null handle"); return NULL; }
    if (!require_buffer(env, argv[1], "stepJsTree amev")) return NULL;
    if (!require_buffer(env, argv[2], "stepJsTree treeBuf")) return NULL;
    void *ev_data = NULL, *tr_data = NULL;
    size_t ev_len = 0, tr_len = 0;
    NAPI_CALL(env, napi_get_buffer_info(env, argv[1], &ev_data, &ev_len));
    NAPI_CALL(env, napi_get_buffer_info(env, argv[2], &tr_data, &tr_len));

    napi_valuetype rft = napi_undefined;
    (void)napi_typeof(env, argv[3], &rft);

    h->js_tree_buf = (const uint8_t *)tr_data;
    h->js_tree_len = tr_len;
    h->js_env = env;
    h->js_row_fn = argv[3];
    h->has_js_row_fn = (rft == napi_function);
    g_active_js_handle = h;

    AmPatchEnvelope patch;
    AmMeasureEnvelope meas;
    am_memset(&patch, 0, sizeof(patch));
    am_memset(&meas, 0, sizeof(meas));
    int rc = am_app_step(h->app, (const uint8_t *)ev_data, ev_len, &patch, &meas);

    g_active_js_handle = NULL;
    h->js_tree_buf = NULL;
    h->js_tree_len = 0;
    h->has_js_row_fn = false;

    return make_envelope(env, h, rc, &patch, &meas);
}

static napi_value do_register(napi_env env, napi_value exports) {
    napi_property_descriptor props[] = {
        {"createApp",             NULL, fn_create,               NULL, NULL, NULL, 0, NULL},
        {"createJsTreeApp",       NULL, fn_create_js_tree_app,   NULL, NULL, NULL, 0, NULL},
        {"step",                  NULL, fn_step,                 NULL, NULL, NULL, 0, NULL},
        {"stepJsTree",            NULL, fn_step_js_tree,         NULL, NULL, NULL, 0, NULL},
        {"provideMeasures",       NULL, fn_provide_measures,     NULL, NULL, NULL, 0, NULL},
        {"provideMeasuresJs",     NULL, fn_provide_measures_js,  NULL, NULL, NULL, 0, NULL},
        {"commit",                NULL, fn_commit,               NULL, NULL, NULL, 0, NULL},
        {"abort",                 NULL, fn_abort,                NULL, NULL, NULL, 0, NULL},
        {"applyPatch",            NULL, fn_apply_patch,          NULL, NULL, NULL, 0, NULL},
        {"stats",                 NULL, fn_stats,                NULL, NULL, NULL, 0, NULL},
        {"committedViewEpoch",    NULL, fn_committed_view_epoch, NULL, NULL, NULL, 0, NULL},
        {"committedFrameSeq",     NULL, fn_committed_frame_seq,  NULL, NULL, NULL, 0, NULL},
    };
    NAPI_CALL(env, napi_define_properties(env, exports,
                                          sizeof(props) / sizeof(props[0]), props));
    return exports;
}

napi_value napi_register_module_v1(napi_env env, napi_value exports);
napi_value napi_register_module_v1(napi_env env, napi_value exports) {
    return do_register(env, exports);
}
