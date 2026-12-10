/* tests/multi_target/acr_lib_mobile/busy_host.c -- host for busy_lib.aln: with a green actor still parked,
 * alien_lib_shutdown fails closed (-1) and the library stays usable; after the host stops the actor a second
 * shutdown returns 0. Prints BUSY:PASS or BUSY:FAIL. */
#include <stdint.h>
#include <stdio.h>
#include <unistd.h>

int alien_lib_init(void);
int alien_lib_shutdown(void);
int alien_lib_thread_detach(void);
int64_t bz_start(void);
int64_t bz_stop(void);

int main(void) {
  int i = alien_lib_init();
  int64_t a = bz_start();
  int d1 = alien_lib_thread_detach();
  int s1 = alien_lib_shutdown();
  int64_t b = bz_stop();
  usleep(100000);
  int d2 = alien_lib_thread_detach();
  int s2 = alien_lib_shutdown();
  int ok = i == 0 && a == 1 && d1 == 0 && s1 == -1 && b == 1 && d2 == 0 && s2 == 0;
  printf("BUSY:init=%d start=%lld shutdown_busy=%d stop=%lld shutdown=%d\n%s\n", i, (long long)a, s1, (long long)b, s2,
         ok ? "BUSY:PASS" : "BUSY:FAIL");
  return ok ? 0 : 1;
}
