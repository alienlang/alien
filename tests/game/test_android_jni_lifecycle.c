/* Fixture storage (fault controls in words 10..16, ABI in 11), entry point. */
#include <stdint.h>
static int64_t g_state[17] = {[11] = 1};
int64_t *jni_test_state(void) { return g_state; }
int32_t alien_lib_init(void) { if (!g_state[10]) g_state[0] = 1; return (int32_t)g_state[10]; }
extern int32_t test_android_jni_lifecycle(void), test_android_gles3_draw(void);
int main(void) { int a = test_android_jni_lifecycle(), b = test_android_gles3_draw(); return a || b; }
