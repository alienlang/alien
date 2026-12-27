/* Minimal pure-C11 JNI mock header for host-side ASan/UBSan testing of alien_game_jni.c.
 * Arrays stay opaque here, because the Pure-Alien driver owns their layout. */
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

/* The Pure-Alien driver fills this table by byte offset. */
_Static_assert(sizeof(struct JNINativeInterface_) == 56, "mock JNI table must hold seven pointers");
_Static_assert(offsetof(struct JNINativeInterface_, GetArrayLength) == 0 &&
               offsetof(struct JNINativeInterface_, GetByteArrayRegion) == 8 &&
               offsetof(struct JNINativeInterface_, SetByteArrayRegion) == 16 &&
               offsetof(struct JNINativeInterface_, SetShortArrayRegion) == 24,
               "mock JNI array slots moved");
_Static_assert(offsetof(struct JNINativeInterface_, NewByteArray) == 32 &&
               offsetof(struct JNINativeInterface_, ExceptionCheck) == 40 &&
               offsetof(struct JNINativeInterface_, ExceptionClear) == 48,
               "mock JNI allocation and exception slots moved");

#endif
