/*
 * bench/mobile/compile/pulse_feed_bench_jni.c -- Matched Java+JNI native half
 * of pulse_feed for the docs/EXP-MOBILE.md §7.2 compile & iteration suite.
 * Compiled as a C11 .so paired with PulseFeedBench.java to measure matched
 * Java + JNI build + link time.
 *
 * Build:
 *   clang -shared -fPIC -std=c11 -O2 -Wall -Wextra -Werror \
 *       -I"$JAVA_HOME/include" -I"$JAVA_HOME/include/linux" \
 *       -o libpulsefeed_bench.so bench/mobile/compile/pulse_feed_bench_jni.c
 */
#define _POSIX_C_SOURCE 200809L
#include <jni.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

static int64_t g_bumped = 0;

JNIEXPORT void JNICALL Java_com_alien_mobile_bench_PulseFeedBench_nativeBump(
    JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
    g_bumped += 1;
}

JNIEXPORT jlong JNICALL Java_com_alien_mobile_bench_PulseFeedBench_nativeHash(
    JNIEnv *env, jclass cls) {
    (void)env; (void)cls;
    uint64_t h = 0xcbf29ce484222325ULL;
    char buf[64];
    int n = snprintf(buf, sizeof(buf), "likes=%lld", (long long)g_bumped);
    for (int i = 0; i < n; i++) h = (h ^ (uint8_t)buf[i]) * 0x100000001b3ULL;
    return (jlong)h;
}
