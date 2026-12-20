/* am_jni_v2_prim.h -- 120 Hz physics, AMBS streaming, AmVarList, sticky headers & gesture primitives JNI exports.
 * Internal implementation fragment included only by am_jni_bridge.c. */

static bool jni_write_long_pair(JNIEnv *env, jlongArray out, jlong a, jlong b) {
    if (out == NULL || (*env)->GetArrayLength(env, out) < 2 || (*env)->ExceptionCheck(env)) return false;
    jlong pair[2] = {a, b};
    (*env)->SetLongArrayRegion(env, out, 0, 2, pair);
    return !(*env)->ExceptionCheck(env);
}

static inline bool jni_u32_range(jlong v) { return v >= 0 && v <= (jlong)UINT32_MAX; }

/* Wave 12A: 120 Hz interruptible physics (am_anim) + consumer primitives (am_primitives). */
static AmAnimEngine *jni_ensure_anim(uint32_t idx) {
    if (g_slots[idx].anim == NULL) {
        AmAnimEngine *eng = (AmAnimEngine *)calloc(1U, sizeof(AmAnimEngine));
        if (eng == NULL) return NULL;
        am_anim_init(eng);
        g_slots[idx].anim = eng;
    }
    return g_slots[idx].anim;
}

static jlong jni_pack_anim_handle(AmAnimHandle h) {
    return am_anim_handle_valid(h) ? (jlong)(((uint64_t)h.generation << 16U) | (uint64_t)h.slot) : (jlong)-1;
}

static AmAnimHandle jni_unpack_anim_handle(jlong packed) {
    if (packed < 0 || ((uint64_t)packed >> 32U) != 0ULL) return AM_ANIM_INVALID_HANDLE;
    uint64_t u = (uint64_t)packed;
    return (AmAnimHandle){(uint16_t)(u & 0xFFFFU), (uint16_t)((u >> 16U) & 0xFFFFU)};
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimStartSpring(JNIEnv *env, jclass cls, jlong handle,
                                                          jint nodeId, jint propKind, jint valueFormat,
                                                          jdouble pos, jdouble vel, jdouble target,
                                                          jdouble stiffness, jdouble damping) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return (jlong)-1;
    AmAnimEngine *eng = jni_ensure_anim(idx);
    jlong out = (jlong)-1;
    if (eng != NULL && nodeId >= 0 && propKind >= 0 && propKind <= 255 &&
        (valueFormat == AM_ANIM_FMT_Q4 || valueFormat == AM_ANIM_FMT_Q8)) {
        AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
        out = jni_pack_anim_handle(am_anim_spring_start(eng, (uint32_t)nodeId, (uint8_t)propKind,
                                                        (uint8_t)valueFormat, pos, vel, target, cfg));
    }
    slot_release(idx);
    return out;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimRetargetSpring(JNIEnv *env, jclass cls,
                                                             jlong handle, jlong animHandle,
                                                             jdouble newTarget) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return JNI_FALSE;
    jboolean ok = (g_slots[idx].anim != NULL &&
                   am_anim_spring_retarget(g_slots[idx].anim, jni_unpack_anim_handle(animHandle), newTarget))
                  ? JNI_TRUE : JNI_FALSE;
    slot_release(idx);
    return ok;
}

JNIEXPORT jboolean JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimCancel(JNIEnv *env, jclass cls,
                                                     jlong handle, jlong animHandle) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return JNI_FALSE;
    jboolean ok = (g_slots[idx].anim != NULL &&
                   am_anim_cancel(g_slots[idx].anim, jni_unpack_anim_handle(animHandle)))
                  ? JNI_TRUE : JNI_FALSE;
    slot_release(idx);
    return ok;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimActiveCount(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return 0;
    jint cnt = (g_slots[idx].anim != NULL) ? (jint)am_anim_active_count(g_slots[idx].anim) : 0;
    slot_release(idx);
    return cnt;
}

/* Writes up to cap records into outRecords (stride 4 ints: nodeId, propKind, flags, value). */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAnimTick(JNIEnv *env, jclass cls, jlong handle,
                                                   jint dtUs, jintArray outRecords) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return 0;
    jint written = 0;
    if (g_slots[idx].anim != NULL && dtUs > 0 && outRecords != NULL) {
        _Static_assert(AM_ANIM_MAX_SLOTS <= 64U, "packed stack array assumes <= 64 slots");
        jsize arr_len = (*env)->GetArrayLength(env, outRecords);
        if (!(*env)->ExceptionCheck(env) && arr_len >= 4) {
            uint32_t cap = (uint32_t)(arr_len / 4);
            if (cap > AM_ANIM_MAX_SLOTS) cap = AM_ANIM_MAX_SLOTS;
            AmAnimOut outs[AM_ANIM_MAX_SLOTS];
            uint32_t n = am_anim_tick(g_slots[idx].anim, (uint32_t)dtUs, outs, cap);
            jint packed[AM_ANIM_MAX_SLOTS * 4];
            for (uint32_t i = 0U; i < n; ++i) {
                packed[i * 4U + 0U] = (jint)outs[i].node_id;
                packed[i * 4U + 1U] = (jint)outs[i].prop_kind;
                packed[i * 4U + 2U] = (jint)(((uint32_t)outs[i].value_format) | ((uint32_t)outs[i].settled << 8U));
                packed[i * 4U + 3U] = (jint)outs[i].value;
            }
            if (n > 0U) {
                (*env)->SetIntArrayRegion(env, outRecords, 0, (jsize)(n * 4U), packed);
                if (!(*env)->ExceptionCheck(env)) written = (jint)n;
            }
        }
    }
    slot_release(idx);
    return written;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSheetAnchor(JNIEnv *env, jclass cls, jint detent,
                                                      jint viewport, jint keyboard, jint peek, jint top) {
    (void)env; (void)cls;
    return (jint)am_prim_sheet_anchor((int64_t)detent, (int64_t)viewport,
                                      (int64_t)keyboard, (int64_t)peek, (int64_t)top);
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
        g_slots[idx].ambs_gate->dst = b;
        g_slots[idx].ambs_gate->dst_cap = 65536U;
        g_slots[idx].ambs_gate->reader.dst = b;
        g_slots[idx].ambs_gate->reader.dst_cap = 65536U;
    }
    return g_slots[idx].ambs_gate;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsAdmitDirect(JNIEnv *env, jclass cls, jlong handle,
                                                          jbyteArray ambp, jlongArray outEpochSeq) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    jsize len = (ambp != NULL) ? (*env)->GetArrayLength(env, ambp) : -1;
    if (ambp == NULL || (*env)->ExceptionCheck(env) || len < (jsize)AM_AMBP_HDR_SIZE) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    jbyte hdr_bytes[AM_AMBP_HDR_SIZE];
    (*env)->GetByteArrayRegion(env, ambp, 0, (jsize)AM_AMBP_HDR_SIZE, hdr_bytes);
    if ((*env)->ExceptionCheck(env)) { slot_release(idx); return (jint)AM_ERR_INVALID; }
    AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, false);
    if (g == NULL) { slot_release(idx); return (jint)AM_ERR_OOM; }
    uint32_t epoch = 0U, seq = 0U;
    /* am_ambp_parse_header reads only hdr_bytes[0, 20); full array length bounds op_count. */
    rc = am_ambs_gate_admit_direct(g, (const uint8_t *)hdr_bytes, (size_t)len, &epoch, &seq);
    if (rc == AM_OK && outEpochSeq != NULL && !jni_write_long_pair(env, outEpochSeq, (jlong)epoch, (jlong)seq)) {
        rc = AM_ERR_INVALID;
    }
    slot_release(idx);
    return (jint)rc;
}

static jint jni_ambs_commit_common(jlong handle, jlong epoch, jlong seq, bool is_ambs) {
    if (!jni_u32_range(epoch) || !jni_u32_range(seq)) return (jint)AM_ERR_INVALID;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (is_ambs) {
        rc = (g_slots[idx].ambs_gate != NULL)
             ? am_ambs_gate_commit_ambs(g_slots[idx].ambs_gate, (uint32_t)epoch, (uint32_t)seq)
             : AM_ERR_INVALID;
    } else {
        AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, false);
        rc = (g != NULL) ? am_ambs_gate_commit_direct(g, (uint32_t)epoch, (uint32_t)seq) : AM_ERR_OOM;
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitDirect(JNIEnv *env, jclass cls,
                                                           jlong handle, jlong epoch, jlong seq) {
    (void)env; (void)cls;
    return jni_ambs_commit_common(handle, epoch, seq, false);
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsFeedChunk(JNIEnv *env, jclass cls, jlong handle,
                                                        jbyteArray chunk, jlongArray outEpochSeq) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    uint8_t *tmp = NULL;
    size_t len = 0U;
    rc = copy_in_bytes_slice(env, chunk, 0, true, 65536U + AM_AMBS_HDR_SIZE, NULL, 0U, &tmp, &len);
    if (rc == AM_OK && len == 0U) rc = AM_ERR_INVALID;
    if (rc == AM_ERR_PAYLOAD_TOO_LARGE) rc = AM_ERR_INVALID;
    if (rc == AM_OK) {
        AmAmbsHostGate *g = jni_ensure_ambs_gate(idx, true);
        if (g == NULL) {
            rc = AM_ERR_OOM;
        } else {
            const uint8_t *bp = NULL;
            uint32_t bp_len = 0U, epoch = 0U, seq = 0U;
            rc = am_ambs_gate_feed_chunk(g, tmp, (uint32_t)len, &bp, &bp_len, &epoch, &seq);
            if (rc == AM_OK && outEpochSeq != NULL &&
                !jni_write_long_pair(env, outEpochSeq, (jlong)epoch, (jlong)seq)) {
                rc = AM_ERR_INVALID;
            }
        }
    }
    free(tmp);
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsTakeCompleted(JNIEnv *env, jclass cls, jlong handle) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return NULL;
    AmAmbsHostGate *g = g_slots[idx].ambs_gate;
    jbyteArray out = (g != NULL && am_ambs_reader_is_complete(&g->reader))
        ? copy_out_bytes(env, g->dst, g->reader.dst_used, 65536U) : NULL;
    slot_release(idx);
    return out;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitCompleted(JNIEnv *env, jclass cls,
                                                              jlong handle, jlong epoch, jlong seq) {
    (void)env; (void)cls;
    return jni_ambs_commit_common(handle, epoch, seq, true);
}

JNIEXPORT void JNICALL
Java_com_alien_touch_AlienJniBridge_nativeAmbsAbortInflight(JNIEnv *env, jclass cls, jlong handle) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    if (slot_acquire(handle, &app, &idx) != AM_OK) return;
    if (g_slots[idx].ambs_gate != NULL) am_ambs_gate_abort_inflight(g_slots[idx].ambs_gate);
    slot_release(idx);
}

/* Wave 14C: Variable-Height LazyList (AmVarList) & Native Primitives JNI. */
JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeVarListInit(JNIEnv *env, jclass cls,
                                                      jlong handle, jint count, jint defaultHQ4) {
    (void)env; (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (count <= 0 || (uint32_t)count > AM_VARLIST_MAX_ITEMS) { slot_release(idx); return (jint)AM_ERR_INVALID; }
    uint32_t n = (uint32_t)count;
    int32_t *nh = (int32_t *)calloc((size_t)n, sizeof(int32_t));
    int64_t *nb = (nh != NULL) ? (int64_t *)calloc((size_t)n + 1U, sizeof(int64_t)) : NULL;
    AmVarList next = {0};
    rc = (nh == NULL || nb == NULL) ? AM_ERR_OOM : am_varlist_init(&next, nh, nb, n, n, NULL, (int32_t)defaultHQ4);
    if (rc != AM_OK) {
        free(nh); free(nb);
    } else {
        free(g_slots[idx].varlist_heights);
        free(g_slots[idx].varlist_bit);
        g_slots[idx].varlist_heights = nh;
        g_slots[idx].varlist_bit = nb;
        g_slots[idx].varlist = next;
        g_slots[idx].varlist_inited = true;
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeVarListSetHeightAnchored(
    JNIEnv *env, jclass cls, jlong handle, jint itemIdx, jint newHQ4,
    jint anchorIdx, jlong oldScrollQ4, jlong viewportHQ4, jlongArray outDeltaScroll) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (!g_slots[idx].varlist_inited || itemIdx < 0 || anchorIdx < 0 || outDeltaScroll == NULL ||
        (*env)->GetArrayLength(env, outDeltaScroll) < 2 || (*env)->ExceptionCheck(env)) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    int64_t delta = 0, new_scroll = 0;
    rc = am_varlist_set_height_anchored(&g_slots[idx].varlist, (uint32_t)itemIdx, (int32_t)newHQ4,
                                        (uint32_t)anchorIdx, (int64_t)oldScrollQ4, (int64_t)viewportHQ4,
                                        &delta, &new_scroll);
    if (rc == AM_OK && !jni_write_long_pair(env, outDeltaScroll, (jlong)delta, (jlong)new_scroll)) {
        rc = AM_ERR_INVALID;
    }
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeVarListWindow(
    JNIEnv *env, jclass cls, jlong handle, jlong scrollYQ4, jlong viewportHQ4,
    jint overscan, jlongArray outWindow) {
    (void)cls;
    AmApp *app = NULL;
    uint32_t idx = 0U;
    int rc = slot_acquire(handle, &app, &idx);
    if (rc != AM_OK) return (jint)rc;
    if (!g_slots[idx].varlist_inited || overscan < 0 || outWindow == NULL ||
        (*env)->GetArrayLength(env, outWindow) < 6 || (*env)->ExceptionCheck(env)) {
        slot_release(idx);
        return (jint)AM_ERR_INVALID;
    }
    AmVarListWindow win = {0};
    rc = am_varlist_window_checked(&g_slots[idx].varlist, (int64_t)scrollYQ4,
                                   (int64_t)viewportHQ4, (uint32_t)overscan, &win);
    jlong vals[6] = {
        (jlong)win.first_idx, (jlong)win.end_idx, (jlong)win.window_origin_y_q4,
        (jlong)win.content_h_q4, (jlong)win.max_scroll_q4, (jlong)win.clamped_scroll_q4
    };
    (*env)->SetLongArrayRegion(env, outWindow, 0, 6, vals);
    if ((*env)->ExceptionCheck(env)) rc = AM_ERR_INVALID;
    slot_release(idx);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_alien_touch_AlienJniBridge_nativeStickyHeader(
    JNIEnv *env, jclass cls, jlongArray ids, jlongArray tops, jlongArray heights,
    jlong scrollYQ4, jlongArray outPinned) {
    (void)cls;
    if (outPinned == NULL || (*env)->GetArrayLength(env, outPinned) < 2 || (*env)->ExceptionCheck(env) ||
        (int64_t)scrollYQ4 < -AM_VARLIST_COORD_MAX || (int64_t)scrollYQ4 > AM_VARLIST_COORD_MAX ||
        ids == NULL || tops == NULL || heights == NULL) {
        return (jint)AM_ERR_INVALID;
    }
    jsize n = (*env)->GetArrayLength(env, ids);
    if ((*env)->ExceptionCheck(env) || n < 0 || n > 4096) return (jint)AM_ERR_INVALID;
    jsize tn = (*env)->GetArrayLength(env, tops);
    if ((*env)->ExceptionCheck(env) || tn != n) return (jint)AM_ERR_INVALID;
    jsize hn = (*env)->GetArrayLength(env, heights);
    if ((*env)->ExceptionCheck(env) || hn != n) return (jint)AM_ERR_INVALID;
    if (n == 0) return 0;

    AmPrimSection stack_buf[128];
    AmPrimSection *secs = (n <= 128) ? stack_buf : (AmPrimSection *)malloc((size_t)n * sizeof(AmPrimSection));
    if (secs == NULL) return (jint)AM_ERR_OOM;

    jlong id_chunk[128], top_chunk[128], h_chunk[128];
    int64_t prev_top = -AM_VARLIST_COORD_MAX;
    bool ok = true;
    for (jsize base = 0; base < n && ok; base += 128) {
        jsize cnt = (n - base < 128) ? (n - base) : 128;
        (*env)->GetLongArrayRegion(env, ids, base, cnt, id_chunk);
        if ((*env)->ExceptionCheck(env)) { ok = false; break; }
        (*env)->GetLongArrayRegion(env, tops, base, cnt, top_chunk);
        if ((*env)->ExceptionCheck(env)) { ok = false; break; }
        (*env)->GetLongArrayRegion(env, heights, base, cnt, h_chunk);
        if ((*env)->ExceptionCheck(env)) { ok = false; break; }
        for (jsize j = 0; j < cnt; ++j) {
            int64_t tp = (int64_t)top_chunk[j], hh = (int64_t)h_chunk[j];
            if (tp < -AM_VARLIST_COORD_MAX || tp > AM_VARLIST_COORD_MAX ||
                hh < 0 || hh > AM_PRIM_MAX_EXTENT_Q4 || ((base + j) > 0 && tp < prev_top)) {
                ok = false; break;
            }
            prev_top = tp;
            secs[base + j] = (AmPrimSection){(int64_t)id_chunk[j], tp, hh};
        }
    }
    int rc = AM_ERR_INVALID;
    if (ok) {
        AmPrimPinned pin = {0, 0};
        if (am_prim_sticky_header(secs, (size_t)n, (int64_t)scrollYQ4, &pin)) {
            rc = jni_write_long_pair(env, outPinned, (jlong)pin.id, (jlong)pin.y) ? 1 : AM_ERR_INVALID;
        } else {
            rc = 0;
        }
    }
    if (secs != stack_buf) free(secs);
    return (jint)rc;
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativePullStep(JNIEnv *env, jclass cls,
                                                   jlong state, jint ev, jlong dragQ4) {
    (void)env; (void)cls;
    return (jlong)am_prim_pull_step((AmPrimGesture)state, (AmPrimEvent)ev, (int64_t)dragQ4);
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSheetStep(JNIEnv *env, jclass cls, jlong state, jint ev,
                                                    jlong yQ4, jlong velQ4, jlong vpHQ4, jlong kbQ4,
                                                    jlong peekQ4, jlong topQ4, jboolean dismiss) {
    (void)env; (void)cls;
    return (jlong)am_prim_sheet_step((AmPrimGesture)state, (AmPrimEvent)ev, (int64_t)yQ4,
                                     (int64_t)velQ4, (int64_t)vpHQ4, (int64_t)kbQ4,
                                     (int64_t)peekQ4, (int64_t)topQ4, dismiss != 0);
}

JNIEXPORT jlong JNICALL
Java_com_alien_touch_AlienJniBridge_nativeSwipeStep(JNIEnv *env, jclass cls, jlong state, jint ev,
                                                    jlong travelQ4, jlong rowWQ4, jlong actionWQ4) {
    (void)env; (void)cls;
    return (jlong)am_prim_swipe_step((AmPrimGesture)state, (AmPrimEvent)ev, (int64_t)travelQ4,
                                     (int64_t)rowWQ4, (int64_t)actionWQ4);
}
