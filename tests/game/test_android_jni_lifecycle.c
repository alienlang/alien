/* tests/game/test_android_jni_lifecycle.c -- minimal mock JNI vtable & AlienGames C11 ABI stub
 * for Pure-Alien tests/game/test_android_jni_lifecycle_driver.aln (tests alien_game_jni.c,
 * alien_game_gles3.c, and freestanding Typed Alien-S ext/game/native/ag_agdl_s.aln). */
#include <assert.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "jni.h"
#include "alien_game_abi.h"

static struct MockByteArray *g_allocs[32];
static int g_nallocs = 0;
static jboolean g_exc = 0;

void jni_mock_free_all(void) {
    for (int i = 0; i < g_nallocs; i++) { free(g_allocs[i]->data); free(g_allocs[i]); }
    g_nallocs = 0;
}
static jsize mock_GetArrayLength(JNIEnv *e, jarray a) { (void)e; return a ? ((struct MockByteArray *)a)->len : 0; }
static void mock_GetByteArrayRegion(JNIEnv *e, jbyteArray a, jsize s, jsize l, jbyte *b) {
    (void)e; assert(a && s >= 0 && l >= 0 && s + l <= a->len); memcpy(b, a->data + s, (size_t)l);
}
static void mock_SetByteArrayRegion(JNIEnv *e, jbyteArray a, jsize s, jsize l, const jbyte *b) {
    (void)e; assert(a && s >= 0 && l >= 0 && s + l <= a->len); memcpy(a->data + s, b, (size_t)l);
}
static void mock_SetShortArrayRegion(JNIEnv *e, jshortArray a, jsize s, jsize l, const jshort *b) {
    (void)e; assert(a && s >= 0 && l >= 0 && s + l <= a->len); memcpy(a->data + s, b, (size_t)l * sizeof(jshort));
}
static jbyteArray mock_NewByteArray(JNIEnv *e, jsize l) {
    (void)e; assert(g_nallocs < 32);
    struct MockByteArray *a = (struct MockByteArray *)calloc(1, sizeof(*a));
    assert(a != NULL); a->len = l;
    a->data = (jbyte *)calloc((size_t)(l > 0 ? l : 1), 1);
    assert(a->data != NULL); g_allocs[g_nallocs++] = a; return a;
}
static jboolean mock_ExceptionCheck(JNIEnv *e) { (void)e; return g_exc; }
static void mock_ExceptionClear(JNIEnv *e) { (void)e; g_exc = 0; }
static struct JNINativeInterface_ g_vt = {
    mock_GetArrayLength, mock_GetByteArrayRegion, mock_SetByteArrayRegion,
    mock_SetShortArrayRegion, mock_NewByteArray, mock_ExceptionCheck, mock_ExceptionClear,
};
static JNIEnv g_env_val = &g_vt;
JNIEnv *jni_mock_env(void) { return &g_env_val; }
int32_t jni_arr_len(jbyteArray a) { return a ? (int32_t)a->len : 0; }
const uint8_t *jni_arr_data(jbyteArray a) { return a ? (const uint8_t *)a->data : NULL; }

static int g_booted = 0, g_step_count = 0, g_ovr_seen = 0, g_force_large = 0, g_last_needed = 0;
int32_t jni_stub_get(int32_t f) { return (f == 0) ? g_booted : ((f == 1) ? g_ovr_seen : g_step_count); }
void jni_stub_set_large(int32_t on) { g_force_large = on; }
extern int64_t ag_render_fixture_s(uint8_t *out, int64_t cap, int64_t step, int64_t ovr, int64_t extra);

int32_t alien_lib_init(void) { g_booted = 1; return 0; }
int32_t ag_abi_version(void) { return AG_ABI_VERSION; }
int32_t ag_init(int32_t seed, int32_t vw, int32_t vh) { return (seed > 0 && vw >= 120 && vh >= 120) ? 0 : AG_ERR_BAD_INPUT; }
int32_t ag_step(const uint8_t *ib, int32_t il, const uint8_t *ob, int32_t ol, int32_t dt) {
    if (!ib || il < 64 || dt <= 0) return AG_ERR_BAD_INPUT;
    if (ob && ol >= 16) g_ovr_seen++;
    g_step_count++; return 0;
}
int32_t ag_last_needed(void) { return g_last_needed; }
int32_t ag_render(uint8_t *out, int32_t cap) {
    if (g_force_large == 2) {
        g_last_needed = 44; if (!out || cap < 44) return AG_ERR_BUF_TOO_SMALL;
        uint32_t h[6] = { 0x4c444741u, 1u, 0u, 40u, 360u, 640u };
        memset(out, 0, 44); memcpy(out, h, sizeof(h)); return 44;
    }
    int64_t extra = (g_force_large == 1) ? 260 : 0, need = 192 + extra * 32;
    g_last_needed = (int32_t)need; if (!out || cap < need) return AG_ERR_BUF_TOO_SMALL;
    int64_t wrote = ag_render_fixture_s(out, (int64_t)cap, (int64_t)g_step_count, (int64_t)g_ovr_seen, extra);
    assert(wrote == need); return (int32_t)wrote;
}
