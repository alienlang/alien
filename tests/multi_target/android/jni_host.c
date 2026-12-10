/* tests/multi_target/android/jni_host.c -- calls the JNI entry points of jni_bridge.c directly (no JVM: the bridge
 * never touches JNIEnv), from the main thread and from 4 pthread_create threads. */
#include <jni.h>
#include <pthread.h>
#include <stdio.h>

JNIEXPORT jlong JNICALL Java_com_example_AlienBridge_compute(JNIEnv *env, jclass cls, jlong n);
JNIEXPORT jlong JNICALL Java_com_example_AlienBridge_sum16(JNIEnv *env, jclass cls);

static volatile int g_bad;

static void *worker(void *arg) {
  jlong base = (jlong)(long)arg;
  for (jlong r = 0; r < 20; r++)
    if (Java_com_example_AlienBridge_compute(NULL, NULL, base + r) != 215 + 12 * (base + r))
      __atomic_add_fetch(&g_bad, 1, __ATOMIC_SEQ_CST);
  return NULL;
}

int main(void) {
  jlong a = Java_com_example_AlienBridge_compute(NULL, NULL, 1);
  jlong s = Java_com_example_AlienBridge_sum16(NULL, NULL);
  pthread_t t[4];
  for (long i = 0; i < 4; i++) pthread_create(&t[i], NULL, worker, (void *)(i * 100));
  for (int i = 0; i < 4; i++) pthread_join(t[i], NULL);
  int ok = a == 227 && s == 136 && g_bad == 0;
  printf("JNIHOST:compute=%lld sum16=%lld threaded_bad=%d\n", (long long)a, (long long)s, g_bad);
  printf(ok ? "JNIHOST:PASS\n" : "JNIHOST:FAIL\n");
  return ok ? 0 : 1;
}
