/* Two typed C callbacks for Pure-Alien rt_jni_test.aln, built with ampk_jni.c by every compiler. */
#include <jni.h>
#include <stddef.h>
#include <string.h>

#include "ampk.h"

/* For a thread that runs no Alien code: a start routine that calls nativeLastError on the environment it is given, and a
 * NewStringUTF that copies the text over that environment. */
jstring Java_com_alienlang_ampk_Ampk_nativeLastError(JNIEnv *env, jclass cls);
void *ampk_test_last_error(void *env);
jstring ampk_test_new_string(JNIEnv *env, const char *utf);
void *ampk_test_last_error(void *env) { return Java_com_alienlang_ampk_Ampk_nativeLastError((JNIEnv *)env, NULL); }
jstring ampk_test_new_string(JNIEnv *env, const char *utf) { return strcpy((char *)env, utf); }
