/* Minimal pure-C11 JNI mock header for host-side ASan/UBSan testing of alien_game_jni.c. */
#ifndef ALIEN_TEST_MOCK_JNI_H
#define ALIEN_TEST_MOCK_JNI_H

#include <stdint.h>
#include <stddef.h>

#define JNIEXPORT
#define JNICALL

typedef int8_t jbyte;
typedef int16_t jshort;
typedef int32_t jint;
typedef int64_t jlong;
typedef int32_t jsize;
typedef uint8_t jboolean;

typedef void *jobject;
typedef void *jclass;
typedef void *jarray;
typedef struct MockByteArray *jbyteArray;
typedef struct MockShortArray *jshortArray;

struct MockByteArray {
    jsize len;
    jbyte *data;
};

struct MockShortArray {
    jsize len;
    jshort *data;
};

struct JNINativeInterface_;
typedef const struct JNINativeInterface_ *JNIEnv;

struct JNINativeInterface_ {
    jsize (*GetArrayLength)(JNIEnv *env, jarray arr);
    void (*GetByteArrayRegion)(JNIEnv *env, jbyteArray arr, jsize start, jsize len, jbyte *buf);
    void (*SetByteArrayRegion)(JNIEnv *env, jbyteArray arr, jsize start, jsize len, const jbyte *buf);
    void (*SetShortArrayRegion)(JNIEnv *env, jshortArray arr, jsize start, jsize len, const jshort *buf);
    jbyteArray (*NewByteArray)(JNIEnv *env, jsize len);
    jboolean (*ExceptionCheck)(JNIEnv *env);
    void (*ExceptionClear)(JNIEnv *env);
};

#endif
