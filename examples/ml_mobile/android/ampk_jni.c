/* Zero-copy Android JNI shim for libampk.so (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.2, 7.11).
 * Uses caller-owned direct ByteBuffers exclusively, checks 4-byte alignment on all int32/float32
 * buffers, exposes only ABA-safe generation-checked integer handles (never raw executor pointers),
 * takes jdouble sampling parameters (no float->double widening before ampk_fenv_call), and copies
 * logits/embeddings into caller-owned direct buffers while holding the slot lock. */
#include <jni.h>
#include <pthread.h>
#include <stdint.h>
#include <string.h>

#include "ampk.h"

#define AMPK_JNI_SLOTS 64u
#define AMPK_JNI_GEN_MAX ((uint32_t)0x00FFFFFFu)

typedef struct {
    ampk_model *m;
    uint32_t gen;
    uint8_t busy;
    uint8_t retired;
} jni_slot;

static pthread_mutex_t g_jni_mu = PTHREAD_MUTEX_INITIALIZER;
static jni_slot g_jni_slots[AMPK_JNI_SLOTS];
static _Thread_local char g_jni_err[160];

static void jni_set_err(const char *msg) {
    if (!msg) { g_jni_err[0] = '\0'; return; }
    size_t n = strlen(msg);
    if (n >= sizeof(g_jni_err)) n = sizeof(g_jni_err) - 1u;
    memcpy(g_jni_err, msg, n);
    g_jni_err[n] = '\0';
}

static jlong jni_encode_handle(uint32_t slot, uint32_t gen) {
    return (jlong)(((uint64_t)gen << 7) | (uint64_t)(slot + 1u));
}

static int ptr_aligned4(const void *p) {
    return (((uintptr_t)p) & 3u) == 0u;
}

static ampk_model *jni_acquire(jlong h, uint32_t *out_slot) {
    if (h <= 0) { jni_set_err("invalid handle"); return NULL; }
    uint64_t uh = (uint64_t)h;
    uint32_t enc_slot = (uint32_t)(uh & 127u);
    uint32_t gen = (uint32_t)(uh >> 7);
    if (enc_slot == 0u || enc_slot > AMPK_JNI_SLOTS || gen == 0u || (uh >> 31) != 0u) {
        jni_set_err("invalid handle");
        return NULL;
    }
    uint32_t idx = enc_slot - 1u;
    pthread_mutex_lock(&g_jni_mu);
    ampk_model *m = NULL;
    if (g_jni_slots[idx].m && g_jni_slots[idx].gen == gen && !g_jni_slots[idx].busy) {
        g_jni_slots[idx].busy = 1u;
        m = g_jni_slots[idx].m;
    }
    pthread_mutex_unlock(&g_jni_mu);
    if (!m) { jni_set_err("stale or busy handle"); return NULL; }
    *out_slot = idx;
    return m;
}

static void jni_release(uint32_t slot) {
    pthread_mutex_lock(&g_jni_mu);
    g_jni_slots[slot].busy = 0u;
    pthread_mutex_unlock(&g_jni_mu);
}

/* Accepts standard UTF-8 path bytes via direct ByteBuffer (avoids JNI Modified UTF-8 corruption on
 * supplementary Unicode / emoji filenames and rejects embedded NUL bytes cleanly). */
JNIEXPORT jlong JNICALL Java_com_alienlang_ampk_Ampk_nativeOpenPath(
    JNIEnv *env, jclass cls, jobject jpath_buf, jint path_len, jint threads, jint weights_mode,
    jlong memory_ceiling, jint disable_pinning, jint disable_avail_check) {
    (void)cls;
    jni_set_err("");
    if (!jpath_buf || path_len <= 0 || path_len >= 4096 || threads < 0 || weights_mode < 0 || memory_ceiling < 0) {
        jni_set_err("invalid openPath arguments");
        return -AMPK_ERR_ARG;
    }
    void *pptr = (*env)->GetDirectBufferAddress(env, jpath_buf);
    jlong pcap = (*env)->GetDirectBufferCapacity(env, jpath_buf);
    if (!pptr || pcap < (jlong)path_len || memchr(pptr, 0, (size_t)path_len) != NULL) {
        jni_set_err("openPath requires direct UTF-8 ByteBuffer without embedded NUL");
        return -AMPK_ERR_ARG;
    }
    char path[4096];
    memcpy(path, pptr, (size_t)path_len);
    path[(size_t)path_len] = '\0';
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = (uint32_t)threads;
    opts.weights = (uint32_t)weights_mode;
    opts.memory_ceiling = (uint64_t)memory_ceiling;
    opts.disable_thread_pinning = disable_pinning ? 1u : 0u;
    opts.disable_avail_check = disable_avail_check ? 1u : 0u;
    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    int rc = ampk_open_path(path, &opts, &m, &err);
    if (rc != AMPK_OK) {
        jni_set_err(err.message ? err.message : "ampk_open_path failed");
        return -(jlong)rc;
    }
    jlong handle = -AMPK_ERR_MEMORY;
    pthread_mutex_lock(&g_jni_mu);
    for (uint32_t i = 0u; i < AMPK_JNI_SLOTS; i++) {
        if (!g_jni_slots[i].m && !g_jni_slots[i].busy && !g_jni_slots[i].retired) {
            uint32_t g = g_jni_slots[i].gen + 1u;
            g_jni_slots[i].gen = g;
            g_jni_slots[i].m = m;
            handle = jni_encode_handle(i, g);
            break;
        }
    }
    pthread_mutex_unlock(&g_jni_mu);
    if (handle <= 0) {
        ampk_close(m);
        jni_set_err("JNI handle table full");
    }
    return handle;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeClose(JNIEnv *env, jclass cls, jlong h) {
    (void)env; (void)cls;
    jni_set_err("");
    if (h <= 0) return AMPK_ERR_ARG;
    uint64_t uh = (uint64_t)h;
    uint32_t enc_slot = (uint32_t)(uh & 127u);
    uint32_t gen = (uint32_t)(uh >> 7);
    if (enc_slot == 0u || enc_slot > AMPK_JNI_SLOTS || gen == 0u || (uh >> 31) != 0u) return AMPK_ERR_ARG;
    uint32_t idx = enc_slot - 1u;
    ampk_model *m = NULL;
    pthread_mutex_lock(&g_jni_mu);
    if (g_jni_slots[idx].m && g_jni_slots[idx].gen == gen && !g_jni_slots[idx].busy) {
        m = g_jni_slots[idx].m;
        g_jni_slots[idx].m = NULL;
        if (g_jni_slots[idx].gen >= AMPK_JNI_GEN_MAX) g_jni_slots[idx].retired = 1u;
    }
    pthread_mutex_unlock(&g_jni_mu);
    if (!m) { jni_set_err("stale or busy handle"); return AMPK_ERR_ARG; }
    ampk_close(m);
    return AMPK_OK;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeTokenize(
    JNIEnv *env, jclass cls, jlong h, jobject utf8_buf, jint len, jint flags, jobject out_buf) {
    (void)cls;
    jni_set_err("");
    if (len < 0 || flags < 0 || !out_buf) { jni_set_err("invalid tokenize args"); return -AMPK_ERR_ARG; }
    void *in_ptr = utf8_buf ? (*env)->GetDirectBufferAddress(env, utf8_buf) : NULL;
    jlong in_cap = utf8_buf ? (*env)->GetDirectBufferCapacity(env, utf8_buf) : 0;
    void *out_ptr = (*env)->GetDirectBufferAddress(env, out_buf);
    jlong out_cap = (*env)->GetDirectBufferCapacity(env, out_buf);
    if ((len > 0 && (!in_ptr || in_cap < (jlong)len)) || !out_ptr || out_cap < 0 || !ptr_aligned4(out_ptr)) {
        jni_set_err("tokenize requires aligned direct ByteBuffers with sufficient capacity");
        return -AMPK_ERR_ARG;
    }
    jlong max_toks = out_cap / 4;
    int32_t cap = (max_toks > INT32_MAX) ? INT32_MAX : (int32_t)max_toks;
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return -AMPK_ERR_ARG;
    int32_t out_n = 0;
    ampk_err err = {0, NULL};
    int rc = ampk_tokenize(m, (const uint8_t *)in_ptr, (size_t)len, (uint32_t)flags,
                           (int32_t *)out_ptr, cap, &out_n, &err);
    jni_release(slot);
    if (rc != AMPK_OK) { jni_set_err(err.message); return -(jint)rc; }
    return (jint)out_n;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativePrefill(
    JNIEnv *env, jclass cls, jlong h, jobject toks_buf, jint count) {
    (void)cls;
    jni_set_err("");
    if (!toks_buf || count <= 0) { jni_set_err("invalid prefill args"); return AMPK_ERR_ARG; }
    void *ptr = (*env)->GetDirectBufferAddress(env, toks_buf);
    jlong cap = (*env)->GetDirectBufferCapacity(env, toks_buf);
    if (!ptr || !ptr_aligned4(ptr) || cap < (jlong)count * 4) {
        jni_set_err("prefill requires 4-byte aligned direct ByteBuffer of >= 4*count bytes");
        return AMPK_ERR_ARG;
    }
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0, NULL};
    int rc = ampk_prefill(m, (const int32_t *)ptr, (int32_t)count, &err);
    jni_release(slot);
    if (rc != AMPK_OK) jni_set_err(err.message);
    return (jint)rc;
}

static ampk_sampling make_sampling(jdouble temp, jint top_k, jdouble top_p,
                                   jdouble min_p, jdouble rep_pen, jlong seed) {
    ampk_sampling s;
    s.temperature = (double)temp;
    s.top_k = (int32_t)top_k;
    s.top_p = (double)top_p;
    s.min_p = (double)min_p;
    s.repetition_penalty = (double)rep_pen;
    s.seed = (uint64_t)seed;
    return s;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeSample(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint top_k, jdouble top_p,
    jdouble min_p, jdouble rep_pen, jlong seed) {
    (void)env; (void)cls;
    jni_set_err("");
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return -AMPK_ERR_ARG;
    ampk_sampling s = make_sampling(temp, top_k, top_p, min_p, rep_pen, seed);
    int32_t tok = -1;
    ampk_err err = {0, NULL};
    int rc = ampk_sample(m, &s, &tok, &err);
    jni_release(slot);
    if (rc != AMPK_OK) { jni_set_err(err.message); return -(jint)rc; }
    return (jint)tok;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeAppend(JNIEnv *env, jclass cls, jlong h, jint token) {
    (void)env; (void)cls;
    jni_set_err("");
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0, NULL};
    int rc = ampk_append(m, (int32_t)token, &err);
    jni_release(slot);
    if (rc != AMPK_OK) jni_set_err(err.message);
    return (jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeDecode(
    JNIEnv *env, jclass cls, jlong h, jdouble temp, jint top_k, jdouble top_p,
    jdouble min_p, jdouble rep_pen, jlong seed) {
    (void)env; (void)cls;
    jni_set_err("");
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return -AMPK_ERR_ARG;
    ampk_sampling s = make_sampling(temp, top_k, top_p, min_p, rep_pen, seed);
    int32_t tok = -1;
    ampk_err err = {0, NULL};
    int rc = ampk_decode(m, &s, &tok, &err);
    jni_release(slot);
    if (rc != AMPK_OK) { jni_set_err(err.message); return -(jint)rc; }
    return (jint)tok;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeReset(JNIEnv *env, jclass cls, jlong h, jint keep_pos) {
    (void)env; (void)cls;
    jni_set_err("");
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0, NULL};
    int rc = ampk_reset(m, (int32_t)keep_pos, &err);
    jni_release(slot);
    if (rc != AMPK_OK) jni_set_err(err.message);
    return (jint)rc;
}

/* Copy current logits into caller-owned 4-byte aligned direct ByteBuffer while holding the slot lock. */
JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeCopyLogits(
    JNIEnv *env, jclass cls, jlong h, jobject dst_buf) {
    (void)cls;
    jni_set_err("");
    if (!dst_buf) { jni_set_err("null dst ByteBuffer"); return -AMPK_ERR_ARG; }
    void *dst = (*env)->GetDirectBufferAddress(env, dst_buf);
    jlong cap = (*env)->GetDirectBufferCapacity(env, dst_buf);
    if (!dst || !ptr_aligned4(dst) || cap < 0) {
        jni_set_err("copyLogits requires 4-byte aligned direct ByteBuffer");
        return -AMPK_ERR_ARG;
    }
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return -AMPK_ERR_ARG;
    int32_t vocab = 0;
    const float *lg = ampk_logits(m, &vocab);
    int rc = AMPK_OK;
    if (!lg || vocab <= 0) {
        rc = AMPK_ERR_ARG;
        jni_set_err("logits unavailable");
    } else if ((uint64_t)vocab > (uint64_t)SIZE_MAX / 4u || cap < (jlong)vocab * 4) {
        rc = AMPK_ERR_ARG;
        jni_set_err("copyLogits dst ByteBuffer too small");
    } else {
        memcpy(dst, lg, (size_t)vocab * 4u);
    }
    jni_release(slot);
    return (rc == AMPK_OK) ? (jint)vocab : -(jint)rc;
}

JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeTokenBytes(
    JNIEnv *env, jclass cls, jlong h, jint token, jobject dst_buf) {
    (void)cls;
    jni_set_err("");
    if (!dst_buf) { jni_set_err("null dst ByteBuffer"); return -AMPK_ERR_ARG; }
    void *dst = (*env)->GetDirectBufferAddress(env, dst_buf);
    jlong cap = (*env)->GetDirectBufferCapacity(env, dst_buf);
    if (!dst || cap < 0) { jni_set_err("dst must be a direct ByteBuffer"); return -AMPK_ERR_ARG; }
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return -AMPK_ERR_ARG;
    const uint8_t *bytes = NULL;
    size_t len = 0u;
    int rc = ampk_token_bytes(m, (int32_t)token, &bytes, &len);
    if (rc == AMPK_OK) {
        if (len > (size_t)cap || len > (size_t)INT32_MAX || (len > 0u && !bytes)) rc = AMPK_ERR_ARG;
        else if (len > 0u) memcpy(dst, bytes, len);
    }
    jni_release(slot);
    if (rc != AMPK_OK) { jni_set_err("tokenBytes failed or dst too small"); return -(jint)rc; }
    return (jint)len;
}

/* Passes the real backing direct-ByteBuffer extent as `len` to ampk_image_embed (Section 7.2) and
 * copies the returned embedding into caller-owned direct ByteBuffer while holding the slot lock. */
JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeImageEmbed(
    JNIEnv *env, jclass cls, jlong h, jobject rgb_buf, jint w, jint h_px, jint stride, jobject dst_buf) {
    (void)cls;
    jni_set_err("");
    if (!rgb_buf || !dst_buf) { jni_set_err("null rgb or dst ByteBuffer"); return -AMPK_ERR_ARG; }
    void *ptr = (*env)->GetDirectBufferAddress(env, rgb_buf);
    jlong cap = (*env)->GetDirectBufferCapacity(env, rgb_buf);
    void *dst = (*env)->GetDirectBufferAddress(env, dst_buf);
    jlong dcap = (*env)->GetDirectBufferCapacity(env, dst_buf);
    if (!ptr || cap < 0 || (uint64_t)cap > (uint64_t)SIZE_MAX || !dst || !ptr_aligned4(dst) || dcap < 0) {
        jni_set_err("imageEmbed requires direct ByteBuffers (4-byte aligned dst)");
        return -AMPK_ERR_ARG;
    }
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return -AMPK_ERR_ARG;
    const float *emb = NULL;
    int32_t dim = 0;
    ampk_err err = {0, NULL};
    int rc = ampk_image_embed(m, (const uint8_t *)ptr, (size_t)cap, (int32_t)w, (int32_t)h_px,
                              (int32_t)stride, &emb, &dim, &err);
    if (rc == AMPK_OK) {
        if (!emb || dim <= 0 || (uint64_t)dim > (uint64_t)SIZE_MAX / 4u || dcap < (jlong)dim * 4) {
            rc = AMPK_ERR_ARG;
            jni_set_err("imageEmbed dst ByteBuffer too small");
        } else {
            memcpy(dst, emb, (size_t)dim * 4u);
        }
    } else {
        jni_set_err(err.message ? err.message : "imageEmbed failed");
    }
    jni_release(slot);
    return (rc == AMPK_OK) ? (jint)dim : -(jint)rc;
}

#if !defined(AMPK_JNI_IMG_PROBE)
/* Encode Whisper 16 kHz PCM samples from a 4-byte aligned direct ByteBuffer (zero copy). */
JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeAudioEncode(
    JNIEnv *env, jclass cls, jlong h, jobject pcm_buf, jint n_samples) {
    (void)cls;
    jni_set_err("");
    if (!pcm_buf || n_samples <= 0) { jni_set_err("invalid audioEncode args"); return AMPK_ERR_ARG; }
    void *ptr = (*env)->GetDirectBufferAddress(env, pcm_buf);
    jlong cap = (*env)->GetDirectBufferCapacity(env, pcm_buf);
    if (!ptr || !ptr_aligned4(ptr) || cap < (jlong)n_samples * 4) {
        jni_set_err("audioEncode requires 4-byte aligned direct ByteBuffer of >= 4*n_samples bytes");
        return AMPK_ERR_ARG;
    }
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0, NULL};
    int rc = ampk_audio_encode(m, (const float *)ptr, (int32_t)n_samples, &err);
    jni_release(slot);
    if (rc != AMPK_OK) jni_set_err(err.message ? err.message : "audioEncode failed");
    return (jint)rc;
}

/* Run one 512-sample Silero VAD v5 step; writes f32 speech probability into out_prob_buf only on AMPK_OK. */
JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeVadStep(
    JNIEnv *env, jclass cls, jlong h, jobject pcm_buf, jobject out_prob_buf) {
    (void)cls;
    jni_set_err("");
    if (!pcm_buf || !out_prob_buf) { jni_set_err("null pcm or out_prob ByteBuffer"); return AMPK_ERR_ARG; }
    void *pcm = (*env)->GetDirectBufferAddress(env, pcm_buf);
    jlong pcap = (*env)->GetDirectBufferCapacity(env, pcm_buf);
    void *outp = (*env)->GetDirectBufferAddress(env, out_prob_buf);
    jlong ocap = (*env)->GetDirectBufferCapacity(env, out_prob_buf);
    if (!pcm || !ptr_aligned4(pcm) || pcap < 512 * 4 || !outp || !ptr_aligned4(outp) || ocap < 4) {
        jni_set_err("vadStep requires 4-byte aligned direct ByteBuffers (pcm >= 2048 B, out >= 4 B)");
        return AMPK_ERR_ARG;
    }
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return AMPK_ERR_ARG;
    float prob = 0.0f;
    ampk_err err = {0, NULL};
    int rc = ampk_vad_step(m, (const float *)pcm, &prob, &err);
    if (rc == AMPK_OK) memcpy(outp, &prob, sizeof(float));
    else jni_set_err(err.message ? err.message : "vadStep failed");
    jni_release(slot);
    return (jint)rc;
}

/* Reset Silero VAD v5 recurrent state. */
JNIEXPORT jint JNICALL Java_com_alienlang_ampk_Ampk_nativeVadReset(JNIEnv *env, jclass cls, jlong h) {
    (void)env; (void)cls;
    jni_set_err("");
    uint32_t slot = 0u;
    ampk_model *m = jni_acquire(h, &slot);
    if (!m) return AMPK_ERR_ARG;
    ampk_err err = {0, NULL};
    int rc = ampk_vad_reset(m, &err);
    jni_release(slot);
    if (rc != AMPK_OK) jni_set_err(err.message ? err.message : "vadReset failed");
    return (jint)rc;
}
#endif

JNIEXPORT jstring JNICALL Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls) {
    (void)cls;
    return (*env)->NewStringUTF(env, g_jni_err);
}
