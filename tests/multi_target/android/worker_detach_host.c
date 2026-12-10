/* Neon-4 R41 Mission 3: verify x86-64-linux-android pthread pool workers mark TC+70072 = 1 (runtime-owned)
 * inside rt_pal_pthread_trampoline_prep so alien_lib_thread_detach() refuses (-1) instead of unmapping a live
 * worker TC. Linked into a glibc host .so and intercepts pthread_setspecific on pool worker threads right after
 * rt_lib_tc_key is bound to call alien_lib_thread_detach(); before #268 every worker unmapped its TC (SIGSEGV). */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef int32_t (*lc_fn)(void);
typedef int64_t (*par_fn)(int64_t);

static lc_fn g_detach = NULL;
static pthread_t g_main_tid;
static _Atomic int g_worker_calls = 0;
static _Atomic int g_worker_refused = 0;
static _Atomic int g_worker_bad = 0;
static __thread int g_in_hook = 0;

int pthread_setspecific(pthread_key_t key, const void *val) {
  int (*real_fn)(pthread_key_t, const void *) = dlsym(RTLD_NEXT, "pthread_setspecific");
  int rc = real_fn(key, val);
  if (!g_in_hook && val != NULL && g_detach != NULL && !pthread_equal(pthread_self(), g_main_tid)) {
    g_in_hook = 1;
    atomic_fetch_add(&g_worker_calls, 1);
    int32_t drc = g_detach();
    if (drc == -1) atomic_fetch_add(&g_worker_refused, 1);
    else atomic_fetch_add(&g_worker_bad, 1);
    g_in_hook = 0;
  }
  return rc;
}

int main(int argc, char **argv) {
  if (argc < 2) return 2;
  g_main_tid = pthread_self();
  void *h = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
  if (!h) {
    printf("WDHOST:FAIL dlopen %s: %s\n", argv[1], dlerror());
    return 1;
  }
  lc_fn init_fn = (lc_fn)dlsym(h, "alien_lib_init");
  par_fn par_fn_p = (par_fn)dlsym(h, "and_par");
  lc_fn shut_fn = (lc_fn)dlsym(h, "alien_lib_shutdown");
  g_detach = (lc_fn)dlsym(h, "alien_lib_thread_detach");
  if (!init_fn || !par_fn_p || !shut_fn || !g_detach) {
    printf("WDHOST:FAIL dlsym\n");
    return 1;
  }
  int32_t irc = init_fn();
  int64_t pres = irc == 0 ? par_fn_p(10) : -1;
  int32_t dmain = g_detach();
  int32_t src = shut_fn();
  int calls = atomic_load(&g_worker_calls);
  int ref = atomic_load(&g_worker_refused);
  int bad = atomic_load(&g_worker_bad);
  int ok = (irc == 0 && pres == 95 && dmain == 0 && src == 0 && calls >= 1 && ref == calls && bad == 0);
  printf("WDHOST:init=%d par=%lld detach=%d shut=%d workers=%d refused=%d bad=%d %s\n",
         irc, (long long)pres, dmain, src, calls, ref, bad, ok ? "PASS" : "FAIL");
  dlclose(h);
  return ok ? 0 : 1;
}
