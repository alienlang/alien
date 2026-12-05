#include <unistd.h>
/* tests/multi_target/android/dl_host.c -- dlopen/dlclose lifecycle host for an Android --lib shared library (the JNI
 * .so on a device, or the x86-64 Android par object linked into a host .so). Each of 3 cycles: dlopen -> alien_lib_init
 * -> and_par (starts the Bionic pthread pool) -> alien_lib_thread_detach -> alien_lib_shutdown == 0 (joins every pool
 * worker) -> /proc/self/status Threads back to its count before dlopen (1 natively) -> dlclose. A worker left running in
 * the unmapped .so would SIGSEGV. */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef int32_t (*lc_fn)(void);
typedef int64_t (*par_fn)(int64_t);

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

static int cycle(const char *path, int k) {
  int base = status_threads();
  void *h = dlopen(path, RTLD_NOW | RTLD_LOCAL);
  if (!h) { printf("DLHOST:FAIL dlopen %s: %s\n", path, dlerror()); return 1; }
  lc_fn init = (lc_fn)dlsym(h, "alien_lib_init");
  lc_fn detach = (lc_fn)dlsym(h, "alien_lib_thread_detach");
  lc_fn shutdown = (lc_fn)dlsym(h, "alien_lib_shutdown");
  par_fn par = (par_fn)dlsym(h, "and_par");
  if (!init || !detach || !shutdown || !par) { printf("DLHOST:FAIL dlsym\n"); return 1; }
  int irc = init();
  int64_t p = irc == 0 ? par(10) : -1;
  int before = status_threads();
  int drc = detach();
  int src = shutdown();
  int after = status_threads();
  for (int _w = 0; _w < 100 && after > base; _w++) { usleep(1000); after = status_threads(); }
  int crc = dlclose(h);
  int closed = status_threads();
  printf("DLHOST:cycle=%d threads_base=%d init=%d par=%lld threads_before=%d detach=%d shutdown_rc=%d threads_after=%d"
         " dlclose=%d threads_closed=%d\n", k, base, irc, (long long)p, before, drc, src, after, crc, closed);
  return !(irc == 0 && p == 95 && drc == 0 && src == 0 && after == base && crc == 0 && closed == base);
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "./libalien_jni_test.so";
  int bad = 0;
  for (int k = 0; k < 3; k++) bad += cycle(path, k);
  printf(bad == 0 ? "DLHOST:PASS\n" : "DLHOST:FAIL\n");
  return bad == 0 ? 0 : 1;
}
