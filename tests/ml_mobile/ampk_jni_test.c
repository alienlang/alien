/* LP64 ABI pins and two typed C callbacks for Pure-Alien rt_jni_test.aln, built with ampk_jni.c by every compiler. */
#include <fenv.h>
#include <jni.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "ampk.h"

/* Compile-time LP64 ABI pins verified against rt_jni_test.aln & rt_ffi_common.aln. */
_Static_assert(FE_INVALID == 1, "FE_INVALID ABI pin");
_Static_assert(sizeof(struct JNINativeInterface_) == 1856 &&
               offsetof(struct JNINativeInterface_, NewStringUTF) == 1336 &&
               offsetof(struct JNINativeInterface_, GetDirectBufferAddress) == 1840 &&
               offsetof(struct JNINativeInterface_, GetDirectBufferCapacity) == 1848, "JNINativeInterface_ ABI");
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8,
               "ampk_err ABI");
_Static_assert(sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_open_opts ABI");

/* For a thread that runs no Alien code: a start routine that calls nativeLastError on the environment it is given, and a
 * NewStringUTF that copies the text over that environment. */
jstring Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls);
void *ampk_test_last_error(void *env);
jstring ampk_test_new_string(JNIEnv *env, const char *utf);
void *ampk_test_last_error(void *env) { return Java_com_alienlang_ampk_Ampk_nativeLastError((JNIEnv *)env, NULL); }
jstring ampk_test_new_string(JNIEnv *env, const char *utf) { return strcpy((char *)env, utf); }
