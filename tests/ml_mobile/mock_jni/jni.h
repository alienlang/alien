/* Test-only JNI ABI, so that ampk_jni.c compiles and runs on Linux CI without a JVM. The functions the bridge
 * calls keep their slots of the real table, so a real JVM can load the result. */
#ifndef AMPK_MOCK_JNI_H
#define AMPK_MOCK_JNI_H

#include <stdint.h>

#define JNIEXPORT
#define JNICALL

typedef int32_t jint;
typedef int64_t jlong;
typedef uint8_t jboolean;
typedef double jdouble;
typedef void *jobject, *jclass, *jstring;

typedef const struct JNINativeInterface_ *JNIEnv;

struct JNINativeInterface_ {
    void *reserved0[167];
    jstring (*NewStringUTF)(JNIEnv *env, const char *utf);
    void *reserved168[60];
    jboolean (*ExceptionCheck)(JNIEnv *env);
    void *reserved229;
    void *(*GetDirectBufferAddress)(JNIEnv *env, jobject buf);
    jlong (*GetDirectBufferCapacity)(JNIEnv *env, jobject buf);
};

#endif /* AMPK_MOCK_JNI_H */
