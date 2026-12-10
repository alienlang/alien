#include <unistd.h>
/* tests/multi_target/android/lib_host.c -- multi-threaded C host for the Android --lib fixture (lib.aln):
 * initializes the library, calls every export from the main thread, then from 4 pthread_create threads at once
 * (each attaches its own Alien thread context), checks /proc for the runtime's worker threads, detaches the main
 * thread and shuts down: alien_lib_shutdown must return 0 after joining every Bionic pool worker, so the process is
 * back to its thread count before alien_lib_init (1 natively; qemu-user adds its own helper thread) with zero leaked
 * workers still executing library code. */
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "and_lib.h"

int64_t and_c_apply2(int64_t (*fn)(int64_t, int64_t), int64_t x, int64_t y) { return fn(x, y); }

static volatile int g_bad;

static int check_all(void) {
  int bad = 0;
  bad += alien_android_compute(80) != 23416728348467685LL;
  bad += alien_android_bridge(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12) != 227;
  bad += and_par(10) != 95;
  bad += and_fold(5) != 45;
  bad += and_fut(7) != 70;
  bad += alien_android_sum16(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16) != 136;
  bad += alien_android_stat_ok("/proc/self") <= 1;
  return bad;
}

static void *worker(void *arg) {
  (void)arg;
  for (int r = 0; r < 25; r++) {
    int b = check_all();
    if (b) __atomic_add_fetch(&g_bad, b, __ATOMIC_SEQ_CST);
  }
  return NULL;
}

static int status_threads(void) {
  char buf[4096];
  FILE *f = fopen("/proc/self/status", "r");
  int n = 0;
  if (!f) return 0;
  while (fgets(buf, sizeof buf, f))
    if (strncmp(buf, "Threads:", 8) == 0) n = (int)strtol(buf + 8, NULL, 10);
  fclose(f);
  return n;
}

int main(void) {
  int base = status_threads();
  if (alien_lib_init() != 0) { printf("LIBHOST:FAIL init\n"); return 2; }
  int bad = check_all();
  pthread_t t[4];
  for (int i = 0; i < 4; i++)
    if (pthread_create(&t[i], NULL, worker, NULL) != 0) { printf("LIBHOST:FAIL pthread_create\n"); return 3; }
  for (int i = 0; i < 4; i++) pthread_join(t[i], NULL);
  int nthr = status_threads();
  printf("LIBHOST:bad=%d threaded_bad=%d threads=%d\n", bad, g_bad, nthr);
  int drc = alien_lib_thread_detach();
  int before = status_threads();
  int src = alien_lib_shutdown();
  int after = status_threads();
  for (int _w = 0; _w < 100 && after > base; _w++) { usleep(1000); after = status_threads(); }
  printf("LIBHOST:threads_base=%d detach_rc=%d threads_before=%d shutdown_rc=%d threads_after=%d\n", base, drc, before,
         src, after);
  int ok = bad == 0 && g_bad == 0 && nthr >= 3 && drc == 0 && src == 0 && after == base;
  printf(ok ? "LIBHOST:PASS\n" : "LIBHOST:FAIL\n");
  return ok ? 0 : 1;
}
