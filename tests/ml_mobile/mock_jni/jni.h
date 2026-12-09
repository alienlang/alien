/* Minimal test-only JNI ABI header so examples/ml_mobile/android/ampk_jni.c compiles and executes
 * natively on Linux CI (including Clang/GCC -Werror and trapping UBSan) without requiring a JVM. */
#ifndef AMPK_MOCK_JNI_H
#define AMPK_MOCK_JNI_H

#include <stdint.h>

#define JNIEXPORT
#define JNICALL

typedef uint8_t jboolean;
typedef int32_t jint;
typedef int64_t jlong;
typedef float jfloat;
typedef double jdouble;
typedef void *jobject;
typedef void *jclass;
typedef void *jstring;

typedef struct JNINativeInterface_ JNINativeInterface;
typedef const JNINativeInterface *JNIEnv;

struct JNINativeInterface_ {
    const char *(*GetStringUTFChars)(JNIEnv *env, jstring str, jboolean *isCopy);
    void (*ReleaseStringUTFChars)(JNIEnv *env, jstring str, const char *utf);
    jstring (*NewStringUTF)(JNIEnv *env, const char *utf);
    void *(*GetDirectBufferAddress)(JNIEnv *env, jobject buf);
    jlong (*GetDirectBufferCapacity)(JNIEnv *env, jobject buf);
    jobject (*NewDirectByteBuffer)(JNIEnv *env, void *address, jlong capacity);
};

#endif /* AMPK_MOCK_JNI_H */
