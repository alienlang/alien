/* am_jni_v2_prim.h -- 120 Hz physics, AMBS streaming, AmVarList, sticky headers & gesture primitives JNI exports.
 * Internal implementation fragment included only by am_jni_bridge.c. */

/* Native signatures of lib/touch/am_core_leaf_s.aln; Java event/dismiss slots are widened at the call. */
int64_t am_prim_sheet_anchor(int64_t, int64_t, int64_t, int64_t, int64_t);
int64_t am_prim_pull_step(int64_t, size_t, int64_t);
int64_t am_prim_sheet_step(int64_t, size_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, size_t);
int64_t am_prim_swipe_step(int64_t, size_t, int64_t, int64_t, int64_t);

/* V2 needs only the validated index, never the app pointer. Share one checked acquisition across all primitives. */
__attribute__((noinline)) static int claim_index(jlong handle) {
  int rc = slot_lifecycle_op(handle, AM_SLOT_OP_ACQUIRE);
  return rc == AM_OK ? (int)(uint32_t)handle : rc;
}
static bool jni_write_long_pair(JNIEnv *env, jlongArray out, jlong a, jlong b) {
  if (jni_arr_len(env, out) < 2) return false;
  jlong pair[2] = {a, b}; (*env)->SetLongArrayRegion(env, out, 0, 2, pair); return !jni_pending(env);
}
static AmAnimEngine *jni_ensure_anim(uint32_t idx) {
  if (!g_slots[idx].anim) {
    AmAnimEngine *eng = (AmAnimEngine *)calloc(1U, sizeof(AmAnimEngine));
    if (!eng) return NULL;
    am_anim_s_init(eng, sizeof(*eng)); g_slots[idx].anim = eng;
  }
  return g_slots[idx].anim;
}
static inline AmAnimHandle jni_unpack_anim(jlong packed) {
  uint64_t u = (uint64_t)am_jni_s_anim_op(1, (int64_t)packed, 0, 0);
  return (AmAnimHandle){(uint16_t)(u & 0xFFFFU), (uint16_t)((u >> 16U) & 0xFFFFU)};
}

JNI_FN_T(jlong, nativeAnimStartSpring)(JNIEnv *e, jclass c, jlong h, jint nid, jint pk, jint vf, jdouble pos, jdouble vel, jdouble tgt, jdouble k, jdouble d) {
  (void)e; (void)c; int idx = claim_index(h); if (idx < 0) return -1;
  AmAnimEngine *eng = jni_ensure_anim(idx); jlong out = -1;
  if (eng && am_jni_s_anim_op(2, nid, pk, vf)) {
    AmSpringConfig cfg = {k, d, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
    AmAnimHandle ah = am_anim_s_spring_start(eng, sizeof(*eng), nid, pk, vf, pos, vel, tgt, &cfg, sizeof(cfg));
    out = (jlong)am_jni_s_anim_op(0, ah.slot, ah.generation, 0);
  }
  slot_release(idx); return out;
}
static jint jni_anim_simple(jlong h, int op, jlong ah, jdouble nt) {
  int idx = claim_index(h); if (idx < 0) return 0;
  AmAnimEngine *eng = g_slots[idx].anim;
  jint r = !eng ? 0 : (op == 0 ? (jint)am_anim_s_spring_retarget(eng, sizeof(*eng), jni_unpack_anim(ah), nt)
                      : (op == 1 ? (jint)am_anim_s_cancel(eng, sizeof(*eng), jni_unpack_anim(ah))
                                 : (jint)am_anim_s_active_count(eng, sizeof(*eng))));
  slot_release(idx); return r;
}
JNI_FN_T(jboolean, nativeAnimRetargetSpring)(JNIEnv *e, jclass c, jlong h, jlong ah, jdouble nt) { (void)e; (void)c; return jni_anim_simple(h, 0, ah, nt) ? JNI_TRUE : JNI_FALSE; }
JNI_FN_T(jboolean, nativeAnimCancel)(JNIEnv *e, jclass c, jlong h, jlong ah) { (void)e; (void)c; return jni_anim_simple(h, 1, ah, 0.0) ? JNI_TRUE : JNI_FALSE; }
JNI_FN(nativeAnimActiveCount)(JNIEnv *e, jclass c, jlong h) { (void)e; (void)c; return jni_anim_simple(h, 2, 0, 0.0); }
JNI_FN(nativeAnimTick)(JNIEnv *env, jclass c, jlong h, jint dt, jintArray out_r) {
  (void)c; int idx = claim_index(h); if (idx < 0) return 0;
  jint w = 0; jsize al = (g_slots[idx].anim && dt > 0) ? jni_arr_len(env, out_r) : -1;
  int64_t cap = am_jni_s_anim_op(3, dt, al, 0);
  if (cap > 0) {
    AmAnimOut outs[AM_ANIM_MAX_SLOTS]; jint pk[AM_ANIM_MAX_SLOTS * 4];
    int64_t n = am_anim_s_tick(g_slots[idx].anim, sizeof(AmAnimEngine), dt, outs, cap * (int64_t)sizeof(outs[0]));
    int64_t ni = n ? am_jni_s_pack_v2((uint8_t *)pk, (int64_t)sizeof(pk), (const uint8_t *)outs, (int64_t)sizeof(outs), n) : 0;
    if (ni > 0) { (*env)->SetIntArrayRegion(env, out_r, 0, (jsize)ni, pk); if (!jni_pending(env)) w = (jint)n; }
  }
  slot_release(idx); return w;
}
JNI_FN(nativeSheetAnchor)(JNIEnv *e, jclass c, jint d, jint vp, jint kb, jint pk, jint tp) { (void)e; (void)c; return (jint)am_prim_sheet_anchor(d, vp, kb, pk, tp); }

static uint8_t *jni_ensure_ambs_gate(uint32_t idx, bool need_buf) {
  if (!g_slots[idx].ambs_gate) {
    uint8_t *g = (uint8_t *)calloc(1U, am_ambs_gate_storage(NULL, NULL, 0U, AM_AMBS_STORAGE_SIZE)); if (!g) return NULL;
    am_ambs_gate_init(g, NULL, 0U); g_slots[idx].ambs_gate = g;
  }
  if (need_buf && !g_slots[idx].ambs_buf) {
    uint8_t *b = (uint8_t *)calloc(1U, 65536U); if (!b) return NULL;
    g_slots[idx].ambs_buf = b; am_ambs_gate_storage(g_slots[idx].ambs_gate, b, 65536U, AM_AMBS_STORAGE_ATTACH);
  }
  return g_slots[idx].ambs_gate;
}
JNI_FN(nativeAmbsAdmitDirect)(JNIEnv *env, jclass c, jlong h, jbyteArray ambp, jlongArray oes) {
  (void)c; int rc, idx = claim_index(h); if (idx < 0) return idx;
  jsize len = jni_arr_len(env, ambp); jbyte hb[AM_AMBP_HDR_SIZE];
  if (len < (jsize)AM_AMBP_HDR_SIZE) { slot_release(idx); return (jint)AM_ERR_INVALID; }
  (*env)->GetByteArrayRegion(env, ambp, 0, (jsize)AM_AMBP_HDR_SIZE, hb);
  if (jni_pending(env)) { slot_release(idx); return (jint)AM_ERR_INVALID; }
  uint8_t *g = jni_ensure_ambs_gate(idx, false); uint32_t ep = 0U, sq = 0U;
  rc = g ? am_ambs_gate_admit_direct(g, (const uint8_t *)hb, (size_t)len, &ep, &sq) : AM_ERR_OOM;
  if (rc == AM_OK && oes && !jni_write_long_pair(env, oes, ep, sq)) rc = AM_ERR_INVALID;
  slot_release(idx); return (jint)rc;
}
static jint jni_ambs_commit_common(jlong h, jlong ep, jlong sq, bool is_ambs) {
  if (!am_jni_s_check_args(2, ep, sq, 0, 0)) return (jint)AM_ERR_INVALID;
  int rc, idx = claim_index(h); if (idx < 0) return idx;
  uint8_t *g = is_ambs ? g_slots[idx].ambs_gate : jni_ensure_ambs_gate(idx, false);
  rc = is_ambs ? (g ? am_ambs_gate_commit_ambs(g, (uint32_t)ep, (uint32_t)sq) : AM_ERR_INVALID)
               : (g ? am_ambs_gate_commit_direct(g, (uint32_t)ep, (uint32_t)sq) : AM_ERR_OOM);
  slot_release(idx); return (jint)rc;
}
JNI_FN(nativeAmbsCommitDirect)(JNIEnv *e, jclass c, jlong h, jlong ep, jlong sq) { (void)e; (void)c; return jni_ambs_commit_common(h, ep, sq, false); }
JNI_FN(nativeAmbsCommitCompleted)(JNIEnv *e, jclass c, jlong h, jlong ep, jlong sq) { (void)e; (void)c; return jni_ambs_commit_common(h, ep, sq, true); }
JNI_FN(nativeAmbsFeedChunk)(JNIEnv *env, jclass c, jlong h, jbyteArray ch, jlongArray oes) {
  (void)c; int rc, idx = claim_index(h); if (idx < 0) return idx;
  uint8_t *tmp = NULL; size_t len = 0U;
  uint32_t max = 65536U + (uint32_t)am_ambs_gate_storage(NULL, NULL, 0U, AM_AMBS_CHUNK_HEADER_SIZE);
  rc = copy_in_bytes_slice(env, ch, 0, AM_COPY_CHUNK, max, NULL, 0U, &tmp, &len);
  if (rc == AM_OK) {
    uint8_t *g = jni_ensure_ambs_gate(idx, true); const uint8_t *bp = NULL; uint32_t bl = 0U, ep = 0U, sq = 0U;
    rc = g ? am_ambs_gate_feed_chunk(g, tmp, (uint32_t)len, &bp, &bl, &ep, &sq) : AM_ERR_OOM;
    if (rc == AM_OK && oes && !jni_write_long_pair(env, oes, ep, sq)) rc = AM_ERR_INVALID;
  }
  free(tmp); slot_release(idx); return (jint)rc;
}
JNI_FN_T(jbyteArray, nativeAmbsTakeCompleted)(JNIEnv *env, jclass c, jlong h) {
  (void)c; int idx = claim_index(h); if (idx < 0) return NULL;
  uint8_t *g = g_slots[idx].ambs_gate;
  jbyteArray out = g && am_ambs_reader_is_complete(g)
      ? copy_out_bytes(env, g_slots[idx].ambs_buf, am_ambs_gate_storage(g, NULL, 0U, AM_AMBS_STORAGE_USED), 65536U, NULL, NULL) : NULL;
  slot_release(idx); return out;
}
JNI_FN_T(void, nativeAmbsAbortInflight)(JNIEnv *e, jclass c, jlong h) {
  (void)e; (void)c; int idx = claim_index(h); if (idx < 0) return;
  if (g_slots[idx].ambs_gate) am_ambs_gate_abort_inflight(g_slots[idx].ambs_gate);
  slot_release(idx);
}

JNI_FN(nativeVarListInit)(JNIEnv *e, jclass c, jlong h, jint count, jint dh) {
  (void)e; (void)c; int rc, idx = claim_index(h); if (idx < 0) return idx;
  if (!am_jni_s_check_args(3, 1, (int64_t)count - 1, (int64_t)AM_VARLIST_MAX_ITEMS - count, 0)) { slot_release(idx); return (jint)AM_ERR_INVALID; }
  uint32_t n = (uint32_t)count;
  int32_t *nh = (int32_t *)calloc(n, sizeof(int32_t));
  int64_t *nb = nh ? (int64_t *)calloc((size_t)n + 1U, sizeof(int64_t)) : NULL;
  AmVarList next = {0};
  rc = (!nh || !nb) ? AM_ERR_OOM : am_varlist_init(&next, nh, nb, n, n, NULL, dh);
  if (rc != AM_OK) { free(nh); free(nb); }
  else { free(g_slots[idx].varlist_heights); free(g_slots[idx].varlist_bit); g_slots[idx].varlist_heights = nh; g_slots[idx].varlist_bit = nb; g_slots[idx].varlist = next; g_slots[idx].varlist_inited = true; }
  slot_release(idx); return (jint)rc;
}
JNI_FN(nativeVarListSetHeightAnchored)(JNIEnv *env, jclass c, jlong h, jint ii, jint nh, jint ai, jlong os, jlong vh, jlongArray ods) {
  (void)c; int rc, idx = claim_index(h); if (idx < 0) return idx;
  if (!am_jni_s_check_args(3, g_slots[idx].varlist_inited, ii, ai, (int64_t)jni_arr_len(env, ods) - 2)) {
    slot_release(idx); return AM_ERR_INVALID;
  }
  int64_t d = 0, ns = 0;
  rc = am_varlist_set_height_anchored(&g_slots[idx].varlist, (uint32_t)ii, nh, (uint32_t)ai, os, vh, &d, &ns);
  if (rc == AM_OK && !jni_write_long_pair(env, ods, d, ns)) rc = AM_ERR_INVALID;
  slot_release(idx); return (jint)rc;
}
JNI_FN(nativeVarListWindow)(JNIEnv *env, jclass c, jlong h, jlong sy, jlong vh, jint ov, jlongArray ow) {
  (void)c; int rc, idx = claim_index(h); if (idx < 0) return idx;
  if (!am_jni_s_check_args(3, g_slots[idx].varlist_inited, ov, 0, (int64_t)jni_arr_len(env, ow) - 6)) {
    slot_release(idx); return AM_ERR_INVALID;
  }
  AmVarListWindow win = {0}; jlong vals[6];
  rc = am_varlist_window_checked(&g_slots[idx].varlist, sy, vh, (uint32_t)ov, &win);
  (void)am_jni_s_pack_v2((uint8_t *)vals, (int64_t)sizeof(vals), (const uint8_t *)&win, (int64_t)sizeof(win), 0);
  (*env)->SetLongArrayRegion(env, ow, 0, 6, vals); if (jni_pending(env)) rc = AM_ERR_INVALID;
  slot_release(idx); return (jint)rc;
}
__attribute__((noinline)) static bool read_chunk(JNIEnv *env, jlongArray a, jsize start, jsize n, jlong *dst) {
  (*env)->GetLongArrayRegion(env, a, start, n, dst);
  return !jni_pending(env);
}
JNI_FN(nativeStickyHeader)(JNIEnv *env, jclass c, jlongArray ids, jlongArray tops, jlongArray heights,
                            jlong sy, jlongArray op) {
  (void)c;
  jsize ol = jni_arr_len(env, op), n = (ol >= 2) ? jni_arr_len(env, ids) : -1;
  jsize tn = (n >= 0) ? jni_arr_len(env, tops) : -1, hn = (tn == n && n >= 0) ? jni_arr_len(env, heights) : -1;
  int64_t hm[5] = {n, tn, hn, ol, sy};
  if (!am_jni_s_sticky_op(NULL, 0, NULL, NULL, NULL, hm)) return (jint)AM_ERR_INVALID;
  if (n == 0) return 0;
  int64_t sb[128][3]; size_t sbytes = (size_t)n * sizeof(sb[0]);
  void *secs = n <= 128 ? sb : malloc(sbytes);
  if (!secs) return (jint)AM_ERR_OOM;
  jlong ic[128], tc[128], hc[128]; int64_t cm[3] = {0, 0, -AM_VARLIST_COORD_MAX}; bool ok = true;
  for (jsize b = 0; b < n && ok; b += 128) {
    jsize cnt = (n - b < 128) ? (n - b) : 128;
    ok = read_chunk(env, ids, b, cnt, ic) && read_chunk(env, tops, b, cnt, tc) && read_chunk(env, heights, b, cnt, hc);
    if (!ok) break;
    cm[0] = b; cm[1] = cnt;
    ok = am_jni_s_sticky_op((uint8_t *)secs, sbytes, (const int64_t *)ic, (const int64_t *)tc, (const int64_t *)hc, cm) != 0;
  }
  int rc = AM_ERR_INVALID;
  if (ok) {
    int64_t sm[2] = {n, sy};
    rc = am_jni_s_sticky_op((uint8_t *)secs, sbytes, NULL, NULL, NULL, sm)
         ? (jni_write_long_pair(env, op, sm[0], sm[1]) ? 1 : AM_ERR_INVALID) : 0;
  }
  if (secs != sb) free(secs);
  return (jint)rc;
}

JNI_FN_T(jlong, nativePullStep)(JNIEnv *e, jclass c, jlong s, jint ev, jlong d) { (void)e; (void)c; return am_prim_pull_step(s, (uint32_t)ev, d); }
JNI_FN_T(jlong, nativeSheetStep)(JNIEnv *e, jclass c, jlong s, jint ev, jlong y, jlong v, jlong vp, jlong kb, jlong pk, jlong tp, jboolean dm) { (void)e; (void)c; return am_prim_sheet_step(s, (uint32_t)ev, y, v, vp, kb, pk, tp, dm != 0); }
JNI_FN_T(jlong, nativeSwipeStep)(JNIEnv *e, jclass c, jlong s, jint ev, jlong tr, jlong rw, jlong aw) { (void)e; (void)c; return am_prim_swipe_step(s, (uint32_t)ev, tr, rw, aw); }
