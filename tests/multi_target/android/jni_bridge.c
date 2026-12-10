/* tests/multi_target/android/jni_bridge.c -- real JNI bridge (NDK <jni.h>) linked with the Alien --lib object into
 * libalien_jni_test.so: com.example.AlienBridge.compute(long) initializes the library once (pthread_once) and
 * calls the 12-argument alien_android_bridge export (par-let + pmap-vec + ffi-callback); logs through liblog. */
#include <android/log.h>
#include <jni.h>
#include <pthread.h>
#include <stdint.h>
#include "and_lib.h"

int64_t and_c_apply2(int64_t (*fn)(int64_t, int64_t), int64_t x, int64_t y) { return fn(x, y); }

static pthread_once_t g_once = PTHREAD_ONCE_INIT;
static int g_init_rc = -1;

static void alien_once(void) { g_init_rc = alien_lib_init(); }

JNIEXPORT jlong JNICALL Java_com_example_AlienBridge_compute(JNIEnv *env, jclass cls, jlong n) {
  (void)env;
  (void)cls;
  pthread_once(&g_once, alien_once);
  if (g_init_rc != 0) {
    __android_log_print(ANDROID_LOG_ERROR, "AlienBridge", "alien_lib_init failed: %d", g_init_rc);
    return -1;
  }
  return (jlong)alien_android_bridge((int64_t)n, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12);
}

JNIEXPORT jlong JNICALL Java_com_example_AlienBridge_sum16(JNIEnv *env, jclass cls) {
  (void)env;
  (void)cls;
  pthread_once(&g_once, alien_once);
  if (g_init_rc != 0) return -1;
  return (jlong)alien_android_sum16(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16);
}
