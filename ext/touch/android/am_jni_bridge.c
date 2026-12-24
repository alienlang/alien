/* ext/touch/android/am_jni_bridge.c -- Bounded TOUCH 5.2 JNI bridge for AlienTouch Android Host.
 * Thin JNI (*env)->... + mutex + malloc/free boundary; pure freestanding slot-table, handle,
 * owner-thread, AOT-registry, tape-staging, metadata/receipt packing & validation live in
 * `lib/touch/am_jni_leaf_s.aln` (Typed Alien-S, `--alien-s --hidden`). */

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#if defined(ALIEN_TOUCH_ANDROID_SHIM)
void *malloc(size_t); void *calloc(size_t, size_t); void free(void *);
#define g_thread_owner 1U
#define slots_lock() ((void)0)
#define slots_unlock() ((void)0)
#else
#include <jni.h>
#include <pthread.h>
#include <stdlib.h>
static pthread_mutex_t g_slots_mu = PTHREAD_MUTEX_INITIALIZER;
static _Thread_local uint64_t g_thread_owner;
static uint64_t g_last_owner;
#define slots_lock() ((void)pthread_mutex_lock(&g_slots_mu))
#define slots_unlock() ((void)pthread_mutex_unlock(&g_slots_mu))
#endif

#include "am_aot_rt.h"
#include "am_runtime.h"
#include "am_anim.h"
#include "am_primitives.h"
#include "am_ambp_stream.h"
#include "am_layout_v2.h"

#define JNI_FN(name) JNI_FN_T(jint, name)
#define JNI_FN_T(ret, name) JNIEXPORT ret JNICALL Java_com_alien_touch_AlienJniBridge_##name

#if defined(ALIEN_TOUCH_EMBED_AOT) || defined(ALIEN_TOUCH_ANDROID_EMBED_AOT)
#define AM_JNI_EMB_FLAG JNI_TRUE
#ifndef AM_ANDROID_EMBEDDED_AOT_SYMBOL
#define AM_ANDROID_EMBEDDED_AOT_SYMBOL am_aot_vtable
#endif
extern const AmAotVTable AM_ANDROID_EMBEDDED_AOT_SYMBOL;
#define AM_JNI_EMBED (&AM_ANDROID_EMBEDDED_AOT_SYMBOL)
#else
#define AM_JNI_EMBED NULL
#define AM_JNI_EMB_FLAG JNI_FALSE
#endif
#if !defined(ALIEN_TOUCH_WAVE3_SHELL) && !defined(ALIEN_TOUCH_AOT_ONLY)
#define AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY 1
#endif
#if defined(ALIEN_TOUCH_RELEASE)
#define AM_JNI_REL_FLAG JNI_TRUE
#else
#define AM_JNI_REL_FLAG JNI_FALSE
#ifndef ALIEN_TOUCH_AOT_ONLY
#define AM_JNI_HAS_DEV_TAPE 1
typedef struct { uint64_t pending_token; uint32_t pending_len; uint8_t pending[AM_DEV_TAPE_BUF_BYTES]; } AmJniPendingTurn;
typedef struct { AmDevTape tape; AmJniPendingTurn staged; } AmJniDevTape;
#endif
#endif

typedef struct {
  bool in_use, busy, apply_in_progress, deferred_destroy;
  uint32_t gen; uint64_t owner_tid; AmApp *app; AmAnimEngine *anim;
  AmAmbsHostGate *ambs_gate; uint8_t *ambs_buf; AmVarList varlist;
  int32_t *varlist_heights; int64_t *varlist_bit; bool varlist_inited;
#ifdef AM_JNI_HAS_DEV_TAPE
  AmJniDevTape *dev_tape; bool tape_recording;
#endif
} AmJniSlot;

#define AM_JNI_BRIDGE_ABI
#include "am_jni_leaf_s.h"
static AmJniSlot g_slots[AM_JNI_MAX_SLOTS];

static inline int64_t slot_op_code(int op) { return (int64_t)sizeof(AmJniSlot) | ((int64_t)op << 16); }
static AmApp *slot_detach(uint32_t idx) {
  AmJniSlot *s = &g_slots[idx]; AmApp *app = s->app;
  free(s->anim); free(s->ambs_gate); free(s->ambs_buf); free(s->varlist_heights); free(s->varlist_bit);
#ifdef AM_JNI_HAS_DEV_TAPE
  free(s->dev_tape);
#endif
  (void)am_jni_s_slot_op((uint8_t *)g_slots, (int64_t)sizeof(g_slots), slot_op_code(AM_SLOT_OP_RESET), (int64_t)idx, 0, NULL);
  return app;
}

#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
#ifndef AM_ANDROID_EMBEDDED_AOT_NAME
#define AM_ANDROID_EMBEDDED_AOT_NAME NULL
#endif
static intptr_t lookup_aot_vtable(const char *name, const AmAotVTable *vt, bool reg) {
  static _Alignas(8) uint8_t g_aot_entries[AM_JNI_MAX_AOT_ENTRIES * 144];
  slots_lock();
  intptr_t rc = am_jni_s_registry(g_aot_entries, sizeof(g_aot_entries), (const uint8_t *)name, (intptr_t)vt, reg,
                                  (const uint8_t *)AM_ANDROID_EMBEDDED_AOT_NAME);
  slots_unlock();
  return rc;
}
JNIEXPORT int JNICALL am_jni_register_aot_vtable(const char *name, const AmAotVTable *vtable) {
  return (int)lookup_aot_vtable(name, vtable, true);
}
#endif

/* Release already has the index; handle operations return it under the same lock as the detach decision. */
static int slot_transition(jlong handle, int op, AmApp **app, uint32_t *idx) {
  int64_t i = handle;
  slots_lock();
  int rc = (int)am_jni_s_slot_op((uint8_t *)g_slots, sizeof(g_slots), slot_op_code(op), handle, g_thread_owner, &i);
  AmApp *td = rc == 1 ? slot_detach((uint32_t)i) : NULL;
  if (rc == AM_OK && app) {
    *app = g_slots[i].app;
    *idx = (uint32_t)i;
  }
  slots_unlock();
  if (td) am_app_destroy(td);
  return rc == 1 ? AM_OK : rc;
}
#define slot_acquire(h, app, idx) slot_transition(h, AM_SLOT_OP_ACQUIRE, app, idx)
#define slot_lifecycle_op(h, op) slot_transition(h, op, NULL, NULL)
__attribute__((noinline)) static void slot_release(uint32_t idx) {
  (void)slot_lifecycle_op(idx, AM_SLOT_OP_RELEASE);
}

__attribute__((noinline)) static jsize jni_arr_len(JNIEnv *env, void *arr) {
  if (!arr) return -1;
  jsize n = (*env)->GetArrayLength(env, arr);
  return (*env)->ExceptionCheck(env) ? -1 : n;
}
static void throw_java_exception(JNIEnv *env, const char *cls_name, const char *msg) {
  if ((*env)->ExceptionCheck(env)) return;
  jclass cls = (*env)->FindClass(env, cls_name);
  if (cls) { if (!(*env)->ExceptionCheck(env)) (*env)->ThrowNew(env, cls, msg); (*env)->DeleteLocalRef(env, cls); }
}
/* Keep the JNI allocation and exception paths shared across all copy sites, including constant-sized ones. */
__attribute__((noinline))
static int copy_in_bytes_slice(JNIEnv *env, jbyteArray arr, int64_t req_len, int mode, size_t max_b,
                               uint8_t *sbuf, size_t scap, uint8_t **out_buf, size_t *out_len) {
  *out_buf = NULL; *out_len = 0U;
  int64_t len = am_jni_s_check_len(mode, jni_arr_len(env, arr), req_len, (int64_t)max_b);
  if (len <= 0) return (len < 0) ? (int)len : AM_OK;
  uint8_t *buf = (sbuf && (size_t)len <= scap) ? sbuf : (uint8_t *)malloc((size_t)len);
  if (!buf) return AM_ERR_OOM;
  (*env)->GetByteArrayRegion(env, arr, 0, (jsize)len, (jbyte *)buf);
  if ((*env)->ExceptionCheck(env)) { if (buf != sbuf) free(buf); return AM_ERR_INVALID; }
  *out_buf = buf; *out_len = (size_t)len; return AM_OK;
}
static inline void free_copied_bytes(uint8_t *buf, uint8_t *sbuf) { if (buf && buf != sbuf) free(buf); }
static jsize pack_receipts(const AmPatchEnvelope *p, jint *dst, jsize cap) {
  return (jsize)am_jni_s_pack_receipts((uint32_t *)dst, cap, (const uint8_t *)p, sizeof(*p),
      (const uint32_t *)p->consumed_async, (const uint32_t *)p->committed_text_revs,
      (const uint32_t *)p->committed_scroll_acks);
}
static bool write_receipts(JNIEnv *env, jintArray out_r, const AmPatchEnvelope *p) {
  if (!out_r) return true;
  jsize tw = pack_receipts(p, NULL, 0);
  if (tw <= 0) return tw == 0;
  if (jni_arr_len(env, out_r) < (jsize)tw) return false;
  jint sb[128], *buf = (tw > 128) ? (jint *)malloc((size_t)tw * sizeof(jint)) : sb;
  if (!buf) return false;
  bool ok = pack_receipts(p, buf, tw) == tw;
  if (ok) (*env)->SetIntArrayRegion(env, out_r, 0, tw, buf);
  if (buf != sb) free(buf);
  return ok && !(*env)->ExceptionCheck(env);
}
/* Return the actual destination on success. Only a fresh local reference belongs to this frame. */
__attribute__((noinline))
static jbyteArray copy_out_bytes(JNIEnv *env, const uint8_t *src, uint32_t len, size_t max_b,
                                 jbyteArray buf, jintArray out_len) {
  int64_t plan = am_jni_s_check_args(AM_PLAN_PAYLOAD, len, max_b, (intptr_t)src, buf ? jni_arr_len(env, buf) : -2);
  if (!plan) return NULL;
  jbyteArray out = plan == 2 ? buf : (*env)->NewByteArray(env, (jsize)len);
  if (!out) return NULL;
  if (len && (plan == 2 || !(*env)->ExceptionCheck(env)))
    (*env)->SetByteArrayRegion(env, out, 0, (jsize)len, (const jbyte *)src);
  if (out_len && !(*env)->ExceptionCheck(env)) (*env)->SetIntArrayRegion(env, out_len, 0, 1, &(jint){len});
  if (!(*env)->ExceptionCheck(env)) return out;
  if (plan == 1) (*env)->DeleteLocalRef(env, out);
  return NULL;
}

static jbyteArray finish_staged_core(JNIEnv *env, AmApp *app, int rc, const AmPatchEnvelope *p, const AmMeasureEnvelope *m,
                                     jlongArray om, jintArray or_, jbyteArray op, bool into) {
  jlong meta[AM_META_EXT_LEN];
  bool patch = rc == AM_STATUS_PATCH_PENDING;
  const uint8_t *ep = patch ? (const uint8_t *)p : (const uint8_t *)m;
  uint64_t eps = app && (patch || rc == AM_STATUS_MEASURE_PENDING)
      ? am_app_committed_view_epoch(app) | ((uint64_t)am_app_committed_code_epoch(app) << 32) : 0;
  int64_t st = am_jni_s_pack_staged_meta((uint8_t *)meta, sizeof(meta), ep, patch ? sizeof(*p) : sizeof(*m), rc, eps);
  if (!st && (*env)->ExceptionCheck(env)) return NULL;
  jsize n = (jsize)am_jni_s_check_len(5, jni_arr_len(env, om), into, st);
  if (n) (*env)->SetLongArrayRegion(env, om, 0, n, meta);
  if (!st) return NULL;
  bool mok = n && !(*env)->ExceptionCheck(env);
  bool rok = mok && (rc != AM_STATUS_PATCH_PENDING || write_receipts(env, or_, p));
  int64_t ek = am_jni_s_check_args(5, rc, st, mok ? 1 : 0, rok ? 1 : 0);
  if (ek != 0) {
    static const char *const k_cls[3] = { "java/lang/IllegalArgumentException", "java/lang/IllegalArgumentException", "java/lang/OutOfMemoryError" };
    static const char *const k_msg[3] = { "Invalid outMeta buffer for staged response", "Invalid outReceipts buffer for staged PATCH_PENDING response", "Staged response payload exceeds cap" };
    (void)am_app_abort(app, (uint64_t)meta[AM_META_TOKEN], AM_ABORT_VALIDATION);
    throw_java_exception(env, k_cls[ek - 1], k_msg[ek - 1]); return NULL;
  }
  const uint8_t *src = patch ? p->patch_bytes : m->ammq_bytes;
  jbyteArray out = copy_out_bytes(env, src, (uint32_t)meta[AM_META_PAYLOAD_LEN], AM_PATCH_BUF_BYTES, op, NULL);
  if (!out) {
    (void)am_app_abort(app, (uint64_t)meta[AM_META_TOKEN], AM_ABORT_VALIDATION);
    throw_java_exception(env, "java/lang/OutOfMemoryError", "Failed to allocate byte[] for staged response");
  }
  return out == op ? NULL : out;
}

__attribute__((noinline)) static jlong jni_install_app(AmApp *app) {
  if (!app) return 0;
  slots_lock();
#ifndef ALIEN_TOUCH_ANDROID_SHIM
  if (!g_thread_owner && g_last_owner != UINT64_MAX) g_thread_owner = ++g_last_owner;
#endif
  jlong h = am_jni_s_slot_op((uint8_t *)g_slots, sizeof(g_slots), slot_op_code(AM_SLOT_OP_INSTALL),
                             (intptr_t)app, g_thread_owner, NULL);
  slots_unlock();
  if (!h) am_app_destroy(app);
  return h;
}
static const AmSlabConfig *jni_tier_to_cfg(jint tier) {
  static const AmSlabConfig *const k_tiers[4] = { &AM_SLAB_MAX, &AM_SLAB_COMPACT, &AM_SLAB_FEED, &AM_SLAB_WIDGET };
  return k_tiers[am_jni_s_check_args(1, (int64_t)tier, 0, 0, 0)];
}
JNI_FN_T(jlong, nativeCreate)(JNIEnv *e, jclass c, jint m) { (void)e; (void)c; return jni_install_app(am_app_create((uint32_t)m)); }
JNI_FN_T(jlong, nativeCreateWithTier)(JNIEnv *e, jclass c, jint m, jint t) { (void)e; (void)c; return jni_install_app(am_app_create_with_config((uint32_t)m, jni_tier_to_cfg(t))); }
JNI_FN_T(jlong, nativeCreateWithTierProfile)(JNIEnv *e, jclass c, jint m, jint t, jint p) {
  (void)e; (void)c; uint32_t up = (uint32_t)p, um = (uint32_t)m;
  return am_jni_s_check_args(0, t, p, um, am_profile_cap_mask(up)) ? jni_install_app(am_app_create_with_config_profile(up, um, jni_tier_to_cfg(t))) : 0;
}

#ifndef ALIEN_TOUCH_AOT_ONLY
JNI_FN(nativeLoadBytecode)(JNIEnv *env, jclass c, jlong h, jbyteArray bc) {
  (void)c; AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx); if (rc != AM_OK) return (jint)rc;
  uint8_t *buf = NULL; size_t len = 0U;
  rc = copy_in_bytes_slice(env, bc, app->cfg.bc_max_bytes, AM_COPY_BYTECODE, 0, NULL, 0, &buf, &len);
  if (rc == AM_OK) rc = am_app_load_bytecode(app, buf, len);
  free(buf); slot_release(idx); return (jint)rc;
}
#endif
#ifdef AM_JNI_ALLOW_MUTABLE_AOT_REGISTRY
JNI_FN(nativeRegisterAot)(JNIEnv *env, jclass c, jlong h, jstring mod) {
  (void)c; AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx); if (rc != AM_OK) return (jint)rc;
  char nb[AM_JNI_AOT_NAME_MAX] = {0};
  if (mod) {
    jsize cl = (*env)->GetStringLength(env, mod);
    jsize ul = (!(*env)->ExceptionCheck(env) && cl >= 0 && (size_t)cl < sizeof(nb)) ? (*env)->GetStringUTFLength(env, mod) : -1;
    if ((*env)->ExceptionCheck(env) || !am_jni_s_check_args(4, cl, ul, 0, 0)) { slot_release(idx); return (jint)AM_ERR_INVALID; }
    if (cl > 0) { (*env)->GetStringUTFRegion(env, mod, 0, cl, nb); if ((*env)->ExceptionCheck(env)) { slot_release(idx); return (jint)AM_ERR_INVALID; } }
    nb[ul] = '\0';
  }
  const AmAotVTable *vt = (const AmAotVTable *)lookup_aot_vtable(nb, AM_JNI_EMBED, false);
  rc = vt ? am_app_register_aot(app, vt) : AM_ERR_INVALID;
  slot_release(idx); return (jint)rc;
}
#endif
/* Shared slot-guarded simple app operations: 0=bind_embed, 1=commit, 2=ack_eff, 3=abort, 4=tape_stop, 5=tape_count. */
__attribute__((noinline)) static jint jni_slot_int_op(jlong h, int op, jlong a0, jint a1) {
  AmApp *app = NULL;
  uint32_t idx = 0;
  bool finish = op == 1 && a1;
  int rc = slot_transition(h, finish ? AM_SLOT_OP_FINISH_APPLY : AM_SLOT_OP_ACQUIRE, &app, &idx);
  if (!app) return rc;
  if (op == 0) {
    rc = AM_JNI_EMB_FLAG ? am_app_register_aot(app, AM_JNI_EMBED) : AM_ERR_UNAVAILABLE;
  } else if (op == 1) {
    rc = am_app_commit(app, (uint64_t)a0);
#ifdef AM_JNI_HAS_DEV_TAPE
    AmJniDevTape *t = g_slots[idx].dev_tape;
    if (rc == AM_OK && t) {
      int action = g_slots[idx].tape_recording ? AM_TAPE_COMMIT : AM_TAPE_DISCARD;
      int64_t n = am_jni_s_tape_turn((uint8_t *)&t->staged, sizeof(t->staged), NULL, 0, action, a0, 0);
      if (n && am_dev_tape_record(&t->tape, t->staged.pending, (size_t)n) != AM_OK) g_slots[idx].tape_recording = false;
    }
#endif
    if (finish && rc == AM_OK) {
      const uint8_t *bytes = NULL;
      uint32_t len = 0;
      rc = am_app_read_effects(app, &bytes, &len) == AM_OK && len;
    }
  } else if (op == 2) rc = am_app_ack_effects(app);
  else if (op == 3) rc = am_app_abort(app, (uint64_t)a0, (a1 == (jint)AM_ABORT_HOST_RESET) ? AM_ABORT_HOST_RESET : AM_ABORT_VALIDATION);
#ifdef AM_JNI_HAS_DEV_TAPE
  else if (op == 4) { g_slots[idx].tape_recording = false; if (g_slots[idx].dev_tape) g_slots[idx].dev_tape->staged.pending_len = 0U; rc = AM_OK; }
  else if (op == 5) rc = g_slots[idx].dev_tape ? (int)g_slots[idx].dev_tape->tape.turn_count : 0;
#endif
  slot_release(idx); return (jint)rc;
}
JNI_FN(nativeBindEmbeddedAot)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 0, 0, 0); }

/* Unified staged-turn dispatcher: kind 0=step, 1=measures, 2=recovery, 3=reload, 4=reload_diff, 5=reload_live, 6=tape_replay. */
static jbyteArray jni_staged_call(JNIEnv *env, int kind, jlong h, jlong tok, jbyteArray a0, jbyteArray a1,
                                  jsize req_len, bool full, jint flags, jlongArray om, jintArray or_, jbyteArray op, bool into) {
  (void)a1; (void)flags;
  AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx);
  if (rc != AM_OK) return finish_staged_core(env, NULL, rc, NULL, NULL, om, or_, op, into);
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  uint8_t sb[AM_JNI_AMMR_MAX_BYTES], *b = NULL;
  size_t n = 0;
  bool checkpoint = false;
#ifdef AM_JNI_HAS_DEV_TAPE
  AmJniDevTape *t = g_slots[idx].dev_tape;
  checkpoint = kind == 6 && t && t->tape.has_ckpt;
#endif
  int64_t cap = am_jni_s_check_args(AM_PLAN_INPUT, kind, kind == 3 ? am_app_profile(app) : 0, checkpoint, 0);
  if (cap == AM_INPUT_RESET) rc = am_app_emit_recovery_reset(app, &p);
  else if (cap < 0) rc = AM_ERR_INVALID;
  else if (cap) {
    int mode = full ? AM_COPY_FULL : AM_COPY_SLICE;
    rc = copy_in_bytes_slice(env, a0, req_len, mode, cap, sb, kind ? sizeof(sb) : AM_JNI_STACK_COPY_BYTES, &b, &n);
    if (rc == AM_OK && kind == 1) rc = am_app_provide_measures(app, tok, b, n, &p, &m);
    else if (rc == AM_OK) {
      rc = am_app_step(app, b, n, &p, &m);
#ifdef AM_JNI_HAS_DEV_TAPE
      if (t && g_slots[idx].tape_recording)
        g_slots[idx].tape_recording = am_jni_s_tape_turn((uint8_t *)&t->staged, sizeof(t->staged), b, n, rc,
                                                        m.pending_token, p.pending_token) != 0;
#endif
    }
#ifdef AM_JNI_HAS_DEV_TAPE
  } else {
    uint8_t *vp = NULL;
    size_t vn = 0;
    rc = copy_in_bytes_slice(env, a0, app->cfg.bc_max_bytes, AM_COPY_BYTECODE, 0, NULL, 0, &b, &n);
    if (rc == AM_OK && a1)
      rc = copy_in_bytes_slice(env, a1, 0, AM_COPY_FULL, AM_EVENT_BUF_MAX_BYTES, sb, AM_JNI_STACK_COPY_BYTES, &vp, &vn);
    if (rc == AM_OK && kind == 3) rc = am_app_hot_reload(app, b, n, vp, vn, &p, &m);
    else if (rc == AM_OK && kind == 4) rc = am_app_hot_reload_diff(app, b, n, vp, vn, &p, &m);
    else if (rc == AM_OK && kind == 5) rc = am_app_hot_reload_live(app, b, n, vp, vn, flags, &p, &m, NULL);
    else if (rc == AM_OK) {
      t->staged.pending_len = 0;
      rc = am_dev_tape_replay_reload(app, &t->tape, b, n, flags, &p, &m, NULL);
    }
    free_copied_bytes(vp, sb);
#endif
  }
  free_copied_bytes(b, sb);
  jbyteArray res = finish_staged_core(env, app, rc, &p, &m, om, or_, op, into);
  slot_release(idx); return res;
}

#ifdef AM_JNI_HAS_DEV_TAPE
JNI_FN_T(jbyteArray, nativeHotReload)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jbyteArray vp, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 3, h, 0, bc, vp, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeHotReloadDiff)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jbyteArray vp, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 4, h, 0, bc, vp, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeHotReloadLive)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jbyteArray vp, jint fl, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 5, h, 0, bc, vp, 0, true, fl, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeTapeReplayReload)(JNIEnv *e, jclass c, jlong h, jbyteArray bc, jint fl, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 6, h, 0, bc, NULL, 0, true, fl, om, or_, NULL, false); }

JNI_FN_T(jbyteArray, nativeApplyDeltaAmdp)(JNIEnv *env, jclass c, jbyteArray base, jbyteArray amdp) {
  (void)c; if (!base || !amdp) return NULL;
  jsize base_len = jni_arr_len(env, base);
  if (base_len < 0) return NULL;
  int64_t cap = am_jni_s_check_len(3, base_len, jni_arr_len(env, amdp), (int64_t)AM_BC_MAX_BYTES);
  if (cap <= 0) return NULL;
  uint8_t *b = NULL, *d = NULL; size_t bl = 0U, dl = 0U; jbyteArray ret = NULL;
  if (copy_in_bytes_slice(env, base, 0, AM_COPY_FULL, AM_BC_MAX_BYTES, NULL, 0U, &b, &bl) == AM_OK &&
      copy_in_bytes_slice(env, amdp, 0, AM_COPY_FULL, AM_BC_MAX_BYTES, NULL, 0U, &d, &dl) == AM_OK) {
    uint8_t *out = (uint8_t *)malloc((size_t)cap); size_t ol = 0U;
    if (out && am_bc_apply_delta(b, bl, d, dl, out, (size_t)cap, &ol) == AM_OK && ol <= (size_t)cap)
      ret = copy_out_bytes(env, out, (uint32_t)ol, AM_BC_MAX_BYTES, NULL, NULL);
    free(out);
  }
  free(b); free(d); return ret;
}
JNI_FN(nativeTapeStart)(JNIEnv *e, jclass c, jlong h) {
  (void)e; (void)c; AmApp *app = NULL; uint32_t idx = 0U; int rc = slot_acquire(h, &app, &idx); if (rc != AM_OK) return (jint)rc;
  AmJniSlot *s = &g_slots[idx]; s->tape_recording = false;
  if (!s->dev_tape && !(s->dev_tape = (AmJniDevTape *)malloc(sizeof(AmJniDevTape)))) rc = AM_ERR_OOM;
  if (rc == AM_OK) {
    am_memset(s->dev_tape, 0, sizeof(*s->dev_tape)); am_dev_tape_init(&s->dev_tape->tape);
    if ((rc = am_dev_tape_checkpoint(&s->dev_tape->tape, app)) != AM_OK) am_dev_tape_init(&s->dev_tape->tape);
    s->tape_recording = (rc == AM_OK);
  }
  slot_release(idx); return (jint)rc;
}
JNI_FN(nativeTapeStop)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 4, 0, 0); }
JNI_FN(nativeTapeCount)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 5, 0, 0); }
#endif

JNI_FN_T(jbyteArray, nativeStep)(JNIEnv *e, jclass c, jlong h, jbyteArray ev, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 0, h, 0, ev, NULL, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeStepInto)(JNIEnv *e, jclass c, jlong h, jbyteArray ev, jint n, jlongArray om, jintArray or_, jbyteArray op) { (void)c; return jni_staged_call(e, 0, h, 0, ev, NULL, (jsize)n, false, 0, om, or_, op, true); }
JNI_FN_T(jbyteArray, nativeProvideMeasures)(JNIEnv *e, jclass c, jlong h, jlong tok, jbyteArray mr, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 1, h, tok, mr, NULL, 0, true, 0, om, or_, NULL, false); }
JNI_FN_T(jbyteArray, nativeProvideMeasuresInto)(JNIEnv *e, jclass c, jlong h, jlong tok, jbyteArray mr, jint n, jlongArray om, jintArray or_, jbyteArray op) { (void)c; return jni_staged_call(e, 1, h, tok, mr, NULL, (jsize)n, false, 0, om, or_, op, true); }
JNI_FN_T(jbyteArray, nativeEmitRecoveryReset)(JNIEnv *e, jclass c, jlong h, jlongArray om, jintArray or_) { (void)c; return jni_staged_call(e, 2, h, 0, NULL, NULL, 0, true, 0, om, or_, NULL, false); }
JNI_FN(nativeCommit)(JNIEnv *e, jclass c, jlong h, jlong tok) { (void)e; (void)c; return jni_slot_int_op(h, 1, tok, 0); }
JNI_FN(nativeAckEffects)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_slot_int_op(h, 2, 0, 0); }
JNI_FN(nativeAbort)(JNIEnv *e, jclass c, jlong h, jlong tok, jint reason) { (void)e; (void)c; return jni_slot_int_op(h, 3, tok, reason); }
static jbyteArray jni_read_effects_common(JNIEnv *env, jlong h, jbyteArray ob, jintArray ol, bool into) {
  if (into) {
    if (jni_arr_len(env, ol) < 1) { throw_java_exception(env, "java/lang/IllegalArgumentException", "outLen must be a non-null int[1+]"); return NULL; }
    jint z = 0; (*env)->SetIntArrayRegion(env, ol, 0, 1, &z); if ((*env)->ExceptionCheck(env)) return NULL;
  }
  AmApp *app = NULL; uint32_t idx = 0U; if (slot_acquire(h, &app, &idx) != AM_OK) return NULL;
  const uint8_t *buf = NULL; uint32_t len = 0U; jbyteArray out = NULL;
  int rc = am_app_read_effects(app, &buf, &len);
  if (am_jni_s_check_args(AM_PLAN_EFFECTS, rc, len, (intptr_t)buf, into))
    out = copy_out_bytes(env, buf, len, AM_EFFECT_BUF_BYTES, ob, ol);
  slot_release(idx);
  return out == ob ? NULL : out;
}
JNI_FN_T(jbyteArray, nativeReadEffects)(JNIEnv *env, jclass c, jlong h) { (void)c; return jni_read_effects_common(env, h, NULL, NULL, false); }
JNI_FN_T(jbyteArray, nativeReadEffectsInto)(JNIEnv *env, jclass c, jlong h, jbyteArray ob, jintArray ol) { (void)c; return jni_read_effects_common(env, h, ob, ol, true); }
JNI_FN(nativeDestroy)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return slot_lifecycle_op(h, AM_SLOT_OP_DESTROY); }
JNI_FN(nativeSetApplyInProgress)(JNIEnv *e, jclass c, jlong h, jboolean ip) {
  (void)e; (void)c; return slot_lifecycle_op(h, (ip == JNI_TRUE) ? AM_SLOT_OP_SET_APPLY_ON : AM_SLOT_OP_SET_APPLY_OFF);
}
JNI_FN(nativeFinishApplyAndCommit)(JNIEnv *e, jclass c, jlong h, jlong tok) {
  (void)e;
  (void)c;
  return jni_slot_int_op(h, 1, tok, 1);
}

__attribute__((noinline)) static jlong jni_query_u32(jlong h, uint32_t (*fn)(const AmApp *)) {
  AmApp *app = NULL; uint32_t idx = 0U; if (slot_acquire(h, &app, &idx) != AM_OK) return -1;
  jlong v = (jlong)fn(app); slot_release(idx); return v;
}
JNI_FN_T(jlong, nativeCommittedViewEpoch)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_view_epoch); }
JNI_FN_T(jlong, nativeCommittedFrameSeq)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_frame_seq); }
JNI_FN_T(jlong, nativeCommittedCodeEpoch)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_query_u32(h, am_app_committed_code_epoch); }
JNI_FN(nativeCommittedProfile)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return (jint)jni_query_u32(h, am_app_profile); }
JNI_FN_T(jboolean, nativeIsReleaseBuild)(JNIEnv *e, jclass c) { (void)e; (void)c; return AM_JNI_REL_FLAG; }
JNI_FN_T(jboolean, nativeHasEmbeddedAot)(JNIEnv *e, jclass c) { (void)e; (void)c; return AM_JNI_EMB_FLAG; }

#include "am_jni_v2_prim.h"
#if defined(__ELF__) && (defined(__GNUC__) || defined(__clang__))
/* Prebuilt objects may lack --hidden; cover the leaves unused in release or AOT-only links too. */
__asm__(".hidden am_jni_s_tape_turn\n.hidden am_jni_s_registry\n.hidden am_jni_s_key_eq\n");
#endif
