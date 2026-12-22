/* tests/multi_target/fixtures/leaf_cabi/cabi_x64_stub.c
 * Minimal x86-64 glibc helper for Pure-Alien dual-arch leaf_cabi hosts:
 * TLS-read no-op, atomic MT tick counter, and 8-thread OS pthread spawner. */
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

#ifdef CABI_MT_LIB_HOST
int main(void) {
  if (mt_alien_lib_init() != 0) return 99;
  int rc = (int)cabi_host_main();
  if (mt_alien_last_error() != NULL && rc == 0) rc = 1;
  mt_alien_lib_shutdown();
  return rc;
}
#endif
