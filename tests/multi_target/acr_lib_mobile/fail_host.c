/* tests/multi_target/acr_lib_mobile/fail_host.c -- host for the failed-init --acr --lib fixtures (fail_*_lib.aln),
 * whose top-level init code spawns a green actor and then raises an error.
 *
 * fail_host <lib.so> short:   init == -1, the thread count is back at its baseline, shutdown == 0, dlclose.
 * fail_host <lib.so> busy:    init == -1 with the actor still parked (threads above baseline), shutdown == -1 while it
 *                             is parked, then (after it exits) shutdown == 0, threads back at baseline, dlclose.
 * fail_host <lib.so> forever: init == -1, two shutdowns == -1 with the ACR threads still running; no dlclose.
 *
 * Prints FAIL:<mode> ... and FAIL:PASS or FAIL:FAIL; exits 0 only on FAIL:PASS. */
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef int (*fl_life_fn)(void);

/* Threads: line of /proc/self/status, or -1. */
static int fl_threads(void) {
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  int n = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, "Threads:", 8) == 0) n = atoi(line + 8);
  fclose(f);
  return n;
}

/* Wait up to 1 s for the thread count to return to base. */
static int fl_settle(int base) {
  int t = fl_threads();
  for (int k = 0; k < 200 && t != base; k++) {
    usleep(5000);
    t = fl_threads();
  }
  return t;
}

int main(int argc, char **argv) {
  if (argc < 3) return 2;
  const char *mode = argv[2];
  int t0 = fl_threads();
  void *h = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
  if (!h) {
    printf("FAIL:dlopen %s\nFAIL:FAIL\n", dlerror());
    return 3;
  }
  fl_life_fn init = (fl_life_fn)dlsym(h, "alien_lib_init");
  fl_life_fn shutdown = (fl_life_fn)dlsym(h, "alien_lib_shutdown");
  if (!init || !shutdown) {
    printf("FAIL:missing lifecycle symbol\nFAIL:FAIL\n");
    return 3;
  }
  int i = init();
  int ok = 0;
  if (strcmp(mode, "short") == 0) {
    int t1 = fl_settle(t0);
    int s = shutdown();
    int t2 = fl_settle(t0);
    ok = i == -1 && t1 == t0 && s == 0 && t2 == t0;
    printf("FAIL:short init=%d threads=%d/%d/%d shutdown=%d\n", i, t0, t1, t2, s);
    if (ok) dlclose(h);
  } else if (strcmp(mode, "busy") == 0) {
    int t1 = fl_threads();
    int s1 = shutdown();
    int t2 = fl_threads();
    sleep(7);
    int s2 = shutdown();
    int t3 = fl_settle(t0);
    ok = i == -1 && t1 > t0 && s1 == -1 && t2 > t0 && s2 == 0 && t3 == t0;
    printf("FAIL:busy init=%d threads=%d/%d/%d/%d shutdown_busy=%d shutdown=%d\n", i, t0, t1, t2, t3, s1, s2);
    if (ok) dlclose(h);
  } else {
    int s1 = shutdown();
    int s2 = shutdown();
    int t1 = fl_threads();
    ok = i == -1 && s1 == -1 && s2 == -1 && t1 > t0;
    printf("FAIL:forever init=%d threads=%d/%d shutdown=%d/%d\n", i, t0, t1, s1, s2);
  }
  printf(ok ? "FAIL:PASS\n" : "FAIL:FAIL\n");
  fflush(stdout);
  /* forever: the ACR threads still run library code, so exit without unloading it. */
  _exit(ok ? 0 : 1);
}
