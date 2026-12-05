/* tests/multi_target/android/log_stub.c -- liblog stand-in for the static local runs of jni_host (the NDK ships
 * liblog only as a shared library); the shared libalien_jni_test.so links the real -llog. */
#include <stdarg.h>
#include <stdio.h>

int __android_log_print(int prio, const char *tag, const char *fmt, ...) {
  va_list ap;
  int n;
  va_start(ap, fmt);
  fprintf(stderr, "[log %d %s] ", prio, tag);
  n = vfprintf(stderr, fmt, ap);
  fputc('\n', stderr);
  va_end(ap);
  return n;
}
