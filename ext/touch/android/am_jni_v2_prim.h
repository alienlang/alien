/* am_jni_v2_prim.h -- 120 Hz physics, AMBS streaming, AmVarList, sticky headers & gesture primitives JNI exports.
 * Internal implementation fragment included only by am_jni_bridge.c. */

static bool jni_write_long_pair(JNIEnv *env, jlongArray out, jlong a, jlong b) {
    if (jni_arr_len(env, out) < 2) return false;
    jlong pair[2] = {a, b};
    (*env)->SetLongArrayRegion(env, out, 0, 2, pair);
    return !(*env)->ExceptionCheck(env);
}

static AmAnimEngine *jni_ensure_anim(uint32_t idx) {
    if (g_slots[idx].anim == NULL) {
        AmAnimEngine *eng = (AmAnimEngine *)calloc(1U, sizeof(AmAnimEngine));
        if (eng == NULL) return NULL;
        am_anim_init(eng);
        g_slots[idx].anim = eng;
    }
    return g_slots[idx].anim;
}

static inline AmAnimHandle jni_unpack_anim(jlong packed) {
    uint64_t u = (uint64_t)am_jni_s_anim_op(1, (int64_t)packed, 0, 0);
    return (AmAnimHandle){(uint16_t)(u & 0xFFFFU), (uint16_t)((u >> 16U) & 0xFFFFU)};
}

JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeAnimStartSpring(
    JNIEnv *env, jclass cls, jlong handle, jint nodeId, jint propKind, jint valueFormat,
    jdouble pos, jdouble vel, jdouble target, jdouble stiffness, jdouble damping) {
    (void)env; (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return (jlong)-1;
    AmAnimEngine *eng = jni_ensure_anim(idx);
    jlong out = (jlong)-1;
    if (eng != NULL && am_jni_s_anim_op(2, (int64_t)nodeId, (int64_t)propKind, (int64_t)valueFormat) != 0) {
        AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
        AmAnimHandle h = am_anim_spring_start(eng, (uint32_t)nodeId, (uint8_t)propKind,
                                              (uint8_t)valueFormat, pos, vel, target, cfg);
        out = (jlong)am_jni_s_anim_op(0, (int64_t)h.slot, (int64_t)h.generation, 0);
    }
    slot_release(idx);
    return out;
}

JNIEXPORT jboolean JNICALL Java_com_alien_touch_AlienJniBridge_nativeAnimRetargetSpring(JNIEnv *e, jclass c, jlong handle, jlong animHandle, jdouble newTarget) {
    (void)e; (void)c;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return JNI_FALSE;
    jboolean ok = (g_slots[idx].anim != NULL &&
                   am_anim_spring_retarget(g_slots[idx].anim, jni_unpack_anim(animHandle), newTarget)) ? JNI_TRUE : JNI_FALSE;
    slot_release(idx);
    return ok;
}

JNIEXPORT jboolean JNICALL Java_com_alien_touch_AlienJniBridge_nativeAnimCancel(JNIEnv *e, jclass c, jlong handle, jlong animHandle) {
    (void)e; (void)c;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return JNI_FALSE;
    jboolean ok = (g_slots[idx].anim != NULL && am_anim_cancel(g_slots[idx].anim, jni_unpack_anim(animHandle))) ? JNI_TRUE : JNI_FALSE;
    slot_release(idx);
    return ok;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAnimActiveCount(JNIEnv *e, jclass c, jlong handle) {
    (void)e; (void)c;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return 0;
    jint cnt = (g_slots[idx].anim != NULL) ? (jint)am_anim_active_count(g_slots[idx].anim) : 0;
    slot_release(idx);
    return cnt;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAnimTick(JNIEnv *env, jclass cls, jlong handle, jint dtUs, jintArray outRecords) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return 0;
    jint written = 0;
    jsize arr_len = (g_slots[idx].anim != NULL && dtUs > 0) ? jni_arr_len(env, outRecords) : -1;
    int64_t cap = am_jni_s_anim_op(3, (int64_t)dtUs, (int64_t)arr_len, 0);
    if (cap > 0) {
        AmAnimOut outs[AM_ANIM_MAX_SLOTS];
        jint packed[AM_ANIM_MAX_SLOTS * 4];
        uint32_t n = am_anim_tick(g_slots[idx].anim, (uint32_t)dtUs, outs, (uint32_t)cap);
        int64_t nints = (n > 0U) ? am_jni_s_pack_v2((uint8_t *)packed, (int64_t)sizeof(packed),
                                                    (const uint8_t *)outs, (int64_t)sizeof(outs), (int64_t)n) : 0;
        if (nints > 0) {
            (*env)->SetIntArrayRegion(env, outRecords, 0, (jsize)nints, packed);
            if (!(*env)->ExceptionCheck(env)) written = (jint)n;
        }
    }
    slot_release(idx);
    return written;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeSheetAnchor(JNIEnv *e, jclass c, jint detent, jint vp, jint kb, jint peek, jint top) {
    (void)e; (void)c;
    return (jint)am_prim_sheet_anchor((int64_t)detent, (int64_t)vp, (int64_t)kb, (int64_t)peek, (int64_t)top);
}

/* Wave 13B: Universal monotonic AMBS v2 chunk + gated direct AMBP transport. */
static AmAmbsHostGate *jni_ensure_ambs_gate(uint32_t idx, bool need_buf) {
    if (g_slots[idx].ambs_gate == NULL) {
        AmAmbsHostGate *g = (AmAmbsHostGate *)calloc(1U, sizeof(AmAmbsHostGate));
        if (g == NULL) return NULL;
        am_ambs_gate_init(g, NULL, 0U);
        g_slots[idx].ambs_gate = g;
    }
    if (need_buf && g_slots[idx].ambs_buf == NULL) {
        uint8_t *b = (uint8_t *)calloc(1U, 65536U);
        if (b == NULL) return NULL;
        g_slots[idx].ambs_buf = b;
        g_slots[idx].ambs_gate->dst = b; g_slots[idx].ambs_gate->dst_cap = 65536U;
        g_slots[idx].ambs_gate->reader.dst = b; g_slots[idx].ambs_gate->reader.dst_cap = 65536U;
    }
    return g_slots[idx].ambs_gate;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAmbsAdmitDirect(JNIEnv *env, jclass cls, jlong handle, jbyteArray ambp, jlongArray outEpochSeq) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    jsize len = jni_arr_len(env, ambp);
    jbyte hdr_bytes[AM_AMBP_HDR_SIZE];
    if (len < (jsize)AM_AMBP_HDR_SIZE) { slot_release(idx); return (jint)AM_ERR_INVALID; }
    (*env)->GetByteArrayRegion(env, ambp, 0, (jsize)AM_AMBP_HDR_SIZE, hdr_bytes);
    if ((*env)->ExceptionCheck(env)) { slot_release(idx); return (jint)AM_ERR_INVALID; }
    AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, false);
    uint32_t epoch = 0U, seq = 0U;
    rc = (g == NULL) ? AM_ERR_OOM : am_ambs_gate_admit_direct(g, (const uint8_t *)hdr_bytes, (size_t)len, &epoch, &seq);
    if (rc == AM_OK && outEpochSeq != NULL && !jni_write_long_pair(env, outEpochSeq, (jlong)epoch, (jlong)seq)) rc = AM_ERR_INVALID;
    slot_release(idx);
    return (jint)rc;
}

static jint jni_ambs_commit_common(jlong handle, jlong epoch, jlong seq, bool is_ambs) {
    if (am_jni_s_check_args(2, (int64_t)epoch, (int64_t)seq, 0, 0) == 0) return (jint)AM_ERR_INVALID;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (is_ambs) {
        rc = (g_slots[idx].ambs_gate != NULL) ? am_ambs_gate_commit_ambs(g_slots[idx].ambs_gate, (uint32_t)epoch, (uint32_t)seq) : AM_ERR_INVALID;
    } else {
        AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, false);
        rc = (g != NULL) ? am_ambs_gate_commit_direct(g, (uint32_t)epoch, (uint32_t)seq) : AM_ERR_OOM;
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitDirect(JNIEnv *e, jclass c, jlong h, jlong ep, jlong sq) {
    (void)e; (void)c; return jni_ambs_commit_common(h, ep, sq, false);
}
JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitCompleted(JNIEnv *e, jclass c, jlong h, jlong ep, jlong sq) {
    (void)e; (void)c; return jni_ambs_commit_common(h, ep, sq, true);
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeAmbsFeedChunk(JNIEnv *env, jclass cls, jlong handle, jbyteArray chunk, jlongArray outEpochSeq) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    uint8_t *tmp = NULL; size_t len = 0U;
    rc = copy_in_bytes_slice(env, chunk, 0, true, 65536U + AM_AMBS_HDR_SIZE, NULL, 0U, &tmp, &len);
    if ((rc == AM_OK && len == 0U) || rc == AM_ERR_PAYLOAD_TOO_LARGE) rc = AM_ERR_INVALID;
    if (rc == AM_OK) {
        AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, true);
        const uint8_t *bp = NULL; uint32_t bp_len = 0U, epoch = 0U, seq = 0U;
        rc = (g == NULL) ? AM_ERR_OOM : am_ambs_gate_feed_chunk(g, tmp, (uint32_t)len, &bp, &bp_len, &epoch, &seq);
        if (rc == AM_OK && outEpochSeq != NULL && !jni_write_long_pair(env, outEpochSeq, (jlong)epoch, (jlong)seq)) rc = AM_ERR_INVALID;
    }
    free(tmp); slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL Java_com_alien_touch_AlienJniBridge_nativeAmbsTakeCompleted(JNIEnv *env, jclass cls, jlong handle) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return NULL;
    AmAmbsHostGate *g = g_slots[idx].ambs_gate;
    jbyteArray out = (g != NULL && am_ambs_reader_is_complete(&g->reader)) ? copy_out_bytes(env, g->dst, g->reader.dst_used, 65536U) : NULL;
    slot_release(idx);
    return out;
}

JNIEXPORT void JNICALL Java_com_alien_touch_AlienJniBridge_nativeAmbsAbortInflight(JNIEnv *e, jclass c, jlong handle) {
    (void)e; (void)c;
    AmApp *app = NULL; uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return;
    if (g_slots[idx].ambs_gate != NULL) am_ambs_gate_abort_inflight(g_slots[idx].ambs_gate);
    slot_release(idx);
}

/* Wave 14C: Variable-Height LazyList (AmVarList) & Native Primitives JNI. */
JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeVarListInit(JNIEnv *e, jclass c, jlong handle, jint count, jint defaultHQ4) {
    (void)e; (void)c;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (am_jni_s_check_args(3, 1, (int64_t)count - 1, (int64_t)AM_VARLIST_MAX_ITEMS - (int64_t)count, 0) == 0) {
        slot_release(idx); return (jint)AM_ERR_INVALID;
    }
    uint32_t n = (uint32_t)count;
    int32_t *nh = (int32_t *)calloc((size_t)n, sizeof(int32_t));
    int64_t *nb = (nh != NULL) ? (int64_t *)calloc((size_t)n + 1U, sizeof(int64_t)) : NULL;
    AmVarList next = {0};
    rc = (nh == NULL || nb == NULL) ? AM_ERR_OOM : am_varlist_init(&next, nh, nb, n, n, NULL, (int32_t)defaultHQ4);
    if (rc != AM_OK) { free(nh); free(nb); }
    else {
        free(g_slots[idx].varlist_heights); free(g_slots[idx].varlist_bit);
        g_slots[idx].varlist_heights = nh; g_slots[idx].varlist_bit = nb;
        g_slots[idx].varlist = next; g_slots[idx].varlist_inited = true;
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeVarListSetHeightAnchored(
    JNIEnv *env, jclass cls, jlong handle, jint itemIdx, jint newHQ4, jint anchorIdx,
    jlong oldScrollQ4, jlong viewportHQ4, jlongArray outDeltaScroll) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    jsize olen = jni_arr_len(env, outDeltaScroll);
    if (am_jni_s_check_args(3, g_slots[idx].varlist_inited ? 1 : 0, (int64_t)itemIdx, (int64_t)anchorIdx, (int64_t)olen - 2) == 0) {
        slot_release(idx); return (jint)AM_ERR_INVALID;
    }
    int64_t delta = 0, new_scroll = 0;
    rc = am_varlist_set_height_anchored(&g_slots[idx].varlist, (uint32_t)itemIdx, (int32_t)newHQ4,
                                        (uint32_t)anchorIdx, (int64_t)oldScrollQ4, (int64_t)viewportHQ4, &delta, &new_scroll);
    if (rc == AM_OK && !jni_write_long_pair(env, outDeltaScroll, (jlong)delta, (jlong)new_scroll)) rc = AM_ERR_INVALID;
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeVarListWindow(
    JNIEnv *env, jclass cls, jlong handle, jlong scrollYQ4, jlong viewportHQ4, jint overscan, jlongArray outWindow) {
    (void)cls;
    AmApp *app = NULL; uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    jsize olen = jni_arr_len(env, outWindow);
    if (am_jni_s_check_args(3, g_slots[idx].varlist_inited ? 1 : 0, (int64_t)overscan, 0, (int64_t)olen - 6) == 0) {
        slot_release(idx); return (jint)AM_ERR_INVALID;
    }
    AmVarListWindow win = {0}; jlong vals[6];
    rc = am_varlist_window_checked(&g_slots[idx].varlist, (int64_t)scrollYQ4, (int64_t)viewportHQ4, (uint32_t)overscan, &win);
    (void)am_jni_s_pack_v2((uint8_t *)vals, (int64_t)sizeof(vals), (const uint8_t *)&win, (int64_t)sizeof(win), 0);
    (*env)->SetLongArrayRegion(env, outWindow, 0, 6, vals);
    if ((*env)->ExceptionCheck(env)) rc = AM_ERR_INVALID;
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alien_touch_AlienJniBridge_nativeStickyHeader(
    JNIEnv *env, jclass cls, jlongArray ids, jlongArray tops, jlongArray heights, jlong scrollYQ4, jlongArray outPinned) {
    (void)cls;
    jsize out_len = jni_arr_len(env, outPinned);
    jsize n  = (out_len >= 2) ? jni_arr_len(env, ids) : -1;
    jsize tn = (n >= 0) ? jni_arr_len(env, tops) : -1;
    jsize hn = (tn == n && n >= 0) ? jni_arr_len(env, heights) : -1;
    int64_t hdr_meta[5] = {(int64_t)n, (int64_t)tn, (int64_t)hn, (int64_t)out_len, (int64_t)scrollYQ4};
    if (am_jni_s_sticky_op(NULL, 0, NULL, NULL, NULL, hdr_meta) == 0) return (jint)AM_ERR_INVALID;
    if (n == 0) return 0;
    AmPrimSection stack_buf[128];
    AmPrimSection *secs = (n <= 128) ? stack_buf : (AmPrimSection *)malloc((size_t)n * sizeof(AmPrimSection));
    if (secs == NULL) return (jint)AM_ERR_OOM;
    jlong id_chunk[128], top_chunk[128], h_chunk[128];
    int64_t chunk_meta[3] = {0, 0, -AM_VARLIST_COORD_MAX};
    bool ok = true;
    for (jsize base = 0; base < n && ok; base += 128) {
        jsize cnt = (n - base < 128) ? (n - base) : 128;
        (*env)->GetLongArrayRegion(env, ids, base, cnt, id_chunk);
        if ((*env)->ExceptionCheck(env)) { ok = false; break; }
        (*env)->GetLongArrayRegion(env, tops, base, cnt, top_chunk);
        if ((*env)->ExceptionCheck(env)) { ok = false; break; }
        (*env)->GetLongArrayRegion(env, heights, base, cnt, h_chunk);
        if ((*env)->ExceptionCheck(env)) { ok = false; break; }
        chunk_meta[0] = (int64_t)base; chunk_meta[1] = (int64_t)cnt;
        ok = (am_jni_s_sticky_op((uint8_t *)secs, (int64_t)n * (int64_t)sizeof(AmPrimSection),
                                 (const int64_t *)id_chunk, (const int64_t *)top_chunk,
                                 (const int64_t *)h_chunk, chunk_meta) != 0);
    }
    int rc = AM_ERR_INVALID;
    if (ok) {
        AmPrimPinned pin = {0, 0};
        rc = am_prim_sticky_header(secs, (size_t)n, (int64_t)scrollYQ4, &pin)
             ? (jni_write_long_pair(env, outPinned, (jlong)pin.id, (jlong)pin.y) ? 1 : AM_ERR_INVALID) : 0;
    }
    if (secs != stack_buf) free(secs);
    return (jint)rc;
}

JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativePullStep(JNIEnv *e, jclass c, jlong s, jint ev, jlong d) {
    (void)e; (void)c; return (jlong)am_prim_pull_step((AmPrimGesture)s, (AmPrimEvent)ev, (int64_t)d);
}
JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeSheetStep(JNIEnv *e, jclass c, jlong s, jint ev, jlong y, jlong v, jlong vp, jlong kb, jlong pk, jlong tp, jboolean dm) {
    (void)e; (void)c; return (jlong)am_prim_sheet_step((AmPrimGesture)s, (AmPrimEvent)ev, (int64_t)y, (int64_t)v, (int64_t)vp, (int64_t)kb, (int64_t)pk, (int64_t)tp, dm != 0);
}
JNIEXPORT jlong JNICALL Java_com_alien_touch_AlienJniBridge_nativeSwipeStep(JNIEnv *e, jclass c, jlong s, jint ev, jlong tr, jlong rw, jlong aw) {
    (void)e; (void)c; return (jlong)am_prim_swipe_step((AmPrimGesture)s, (AmPrimEvent)ev, (int64_t)tr, (int64_t)rw, (int64_t)aw);
}
