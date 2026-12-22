/* tests/multi_target/fixtures/leaf_cabi/cabi_x64_stub.c
 * Minimal x86-64 glibc helper for Pure-Alien dual-arch leaf_cabi hosts:
 * TLS-read no-op, atomic MT tick counter, 8-thread OS pthread spawner, and the Test #14 busy-shutdown OS thread. */
#include <pthread.h>
#include <stdint.h>

#define CABI_MT_OK_SENTINEL 0x5A5A1234LL

#ifdef CABI_MT_LIB_HOST
extern int mt_alien_lib_init(void);
extern int mt_alien_lib_thread_detach(void);
extern int mt_alien_lib_shutdown(void);
extern const char *mt_alien_last_error(void);
extern int64_t cabi_host_main(void);
extern int64_t cabi_mt_worker(int64_t tid);
#else
__attribute__((weak)) extern int64_t cabi_mt_worker(int64_t tid);
#endif

static int64_t g_mt_ticks = 0;

struct mt_arg { int64_t tid; int64_t ret; };

static void *mt_tramp(void *p) {
  struct mt_arg *a = (struct mt_arg *)p;
#ifdef CABI_MT_LIB_HOST
  a->ret = cabi_mt_worker(a->tid);
  mt_alien_lib_thread_detach();
#else
  a->ret = cabi_mt_worker ? cabi_mt_worker(a->tid) : -99;
#endif
  return NULL;
}

uint32_t cabi_tls_reads(void) { return 0u; }
int32_t cabi_is_fs(void) { return 0; }
int64_t cabi_mt_tick(void) { return __atomic_add_fetch(&g_mt_ticks, 1, __ATOMIC_RELAXED); }

int32_t cabi_run_mt_wk(int32_t n, int64_t exp_ticks) {
  if (n <= 0 || n > 16 || exp_ticks <= 0) return -1;
  pthread_t th[16];
  struct mt_arg args[16];
  int32_t started = 0;
  __atomic_store_n(&g_mt_ticks, 0, __ATOMIC_RELEASE);
  for (int32_t i = 0; i < n; i++) {
    args[i].tid = i;
    args[i].ret = 0;
    if (pthread_create(&th[i], NULL, mt_tramp, &args[i]) != 0) break;
    started++;
  }
  int32_t bad = (started != n) ? 1 : 0;
  for (int32_t i = 0; i < started; i++) {
    if (pthread_join(th[i], NULL) != 0 || args[i].ret != CABI_MT_OK_SENTINEL) bad = 1;
  }
  if (__atomic_load_n(&g_mt_ticks, __ATOMIC_ACQUIRE) != exp_ticks) bad = 1;
  return bad;
}

/* Test #14 busy arm: an OS thread attaches to the library through fn(3) (a declined export returning its argument),
 * parks until cabi_busy_stop, then returns detach(). Function pointers arrive as raw addresses from the host. */
static int64_t (*g_busy_fn)(uint64_t);
static int (*g_busy_detach)(void);
static volatile int g_busy_go, g_busy_stop;
static pthread_t g_busy_th;

static void *busy_thr(void *p) {
  (void)p;
  if (g_busy_fn(3) != 3) { __atomic_store_n(&g_busy_go, 2, __ATOMIC_RELEASE); return (void *)1; }
  __atomic_store_n(&g_busy_go, 1, __ATOMIC_RELEASE);
  while (!__atomic_load_n(&g_busy_stop, __ATOMIC_ACQUIRE)) { }
  return (void *)(intptr_t)g_busy_detach();
}

int32_t cabi_busy_start(uint64_t fn, uint64_t detach) {
  int go;
  if (!fn || !detach) return -1;
  g_busy_fn = (int64_t (*)(uint64_t))(uintptr_t)fn;
  g_busy_detach = (int (*)(void))(uintptr_t)detach;
  if (pthread_create(&g_busy_th, NULL, busy_thr, NULL) != 0) return -1;
  while ((go = __atomic_load_n(&g_busy_go, __ATOMIC_ACQUIRE)) == 0) { }
  if (go != 1) { pthread_join(g_busy_th, NULL); return -2; }
  return 0;
}

int32_t cabi_busy_stop(void) {
  void *r = (void *)1;
  __atomic_store_n(&g_busy_stop, 1, __ATOMIC_RELEASE);
  if (pthread_join(g_busy_th, &r) != 0) return -1;
  return r == NULL ? 0 : 1;
}

#ifdef CABI_MT_LIB_HOST
int main(void) {
  if (mt_alien_lib_init() != 0) return 99;
  int rc = (int)cabi_host_main();
  if (mt_alien_last_error() != NULL && rc == 0) rc = 1;
  mt_alien_lib_shutdown();
  return rc;
}
#endif
