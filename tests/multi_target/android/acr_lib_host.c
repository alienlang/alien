/* tests/multi_target/android/acr_lib_host.c -- host for the Android --acr --lib fixture acr_lib.aln. "pure": init,
 * a pure call, detach and shutdown == 0 (no ACR thread started). "fan": 64 green actors spawned from the host thread,
 * then alien_lib_shutdown must fail closed with -1 because the detached ACR pthreads are still alive. */
#include <stdint.h>
#include <stdio.h>
#include <string.h>

int alien_lib_init(void);
int alien_lib_shutdown(void);
int alien_lib_thread_detach(void);
int64_t gl_twice(int64_t);
int64_t gl_fan(int64_t);

int main(int argc, char **argv) {
  int fan = argc > 1 && strcmp(argv[1], "fan") == 0;
  if (alien_lib_init() != 0) return 2;
  int64_t a = gl_twice(21);
  int64_t f = fan ? gl_fan(64) : 0;
  int d = alien_lib_thread_detach();
  int s = alien_lib_shutdown();
  int ok = a == 42 && d == 0 && (fan ? (f == 85344 && s == -1) : s == 0);
  printf("ACRLIB:mode=%s twice=%lld fan=%lld detach=%d shutdown=%d\n", fan ? "fan" : "pure", (long long)a,
         (long long)f, d, s);
  printf(ok ? "ACRLIB:PASS\n" : "ACRLIB:FAIL\n");
  return ok ? 0 : 1;
}
