/* tests/game/test_android_jni_lifecycle.c -- fixture state slot for the Pure-Alien driver, which
 * supplies the mock JNI table and the game C-ABI fixture. alien_lib_init stays here because the
 * compiler reserves that lifecycle symbol, and plain Alien has no mutable global to hold the state. */
#include <stdint.h>

static int64_t g_state[7];
int64_t *jni_test_state(void) { return g_state; }
int32_t alien_lib_init(void) { g_state[0] = 1; return 0; }
