/* tests/multi_target/android/acr_lib_host.c -- host for the Android --acr --lib fixture acr_lib.aln. "pure": init,
 * a pure call, detach and shutdown == 0 (no ACR thread started). "fan": 64 green actors spawned from the host thread,
 * then alien_lib_shutdown stops and joins every ACR scheduler / reactor pthread (0) and the thread count returns to
 * its value before init (qemu-user gets up to 1 s to retire joined host threads); a later alien_lib_init fails
 * closed (-1: the library stays shut down). */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int alien_lib_init(void);
int alien_lib_shutdown(void);
int alien_lib_thread_detach(void);
int64_t gl_twice(int64_t);
int64_t gl_fan(int64_t);

/* Threads: line of /proc/self/status, or -1. */
static int thread_count(void) {
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  int n = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, "Threads:", 8) == 0) n = atoi(line + 8);
  fclose(f);
  return n;
}

int main(int argc, char **argv) {
  int fan = argc > 1 && strcmp(argv[1], "fan") == 0;
  int t0 = thread_count();
  if (alien_lib_init() != 0) return 2;
  int64_t a = gl_twice(21);
  int64_t f = fan ? gl_fan(64) : 0;
  int tm = thread_count();
  int d = alien_lib_thread_detach();
  int s = alien_lib_shutdown();
  int t1 = thread_count();
  /* qemu-user retires a joined guest thread's host thread asynchronously: allow it up to 1 s to disappear. */
  for (int k = 0; k < 200 && t1 != t0; k++) {
    usleep(5000);
    t1 = thread_count();
  }
  int again = alien_lib_init();
  int ok = a == 42 && d == 0 && s == 0 && t1 == t0 && again == -1 && (fan ? (f == 85344 && tm > t0) : 1);
  printf("ACRLIB:mode=%s twice=%lld fan=%lld detach=%d shutdown=%d threads=%d/%d/%d reinit=%d\n", fan ? "fan" : "pure",
         (long long)a, (long long)f, d, s, t0, tm, t1, again);
  printf(ok ? "ACRLIB:PASS\n" : "ACRLIB:FAIL\n");
  return ok ? 0 : 1;
}
