/* tests/ml/cpu_fuzz_harness.c -- Irreducible C11 OS/pthread launcher shim for CPU fuzz suite.
 * All test sweeps, guard-page syscalls, MT worker logic, PRNG, FNV-1a digest, and f64 references
 * live in tests/ml/cpu_fuzz_cabi_test.aln and tests/ml/cpu_fuzz_leaf_s.aln (Typed Alien-S). */
#define _GNU_SOURCE
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#if defined(__SANITIZE_ADDRESS__) || defined(__SANITIZE_THREAD__)
#  define CF_HAS_SAN 1
#elif defined(__has_feature)
#  if __has_feature(address_sanitizer) || __has_feature(thread_sanitizer)
#    define CF_HAS_SAN 1
#  endif
#endif
#ifndef CF_HAS_SAN
#  define CF_HAS_SAN 0
#endif
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_shutdown(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t al_cpu_fuzz_main(int32_t threads);
extern int32_t al_mt_gemm_worker(void *arg);
void cf_sys_info(int64_t *o) {
  if (!o) { return; }
  o[0] = (int64_t)sysconf(_SC_PAGESIZE); o[1] = (int64_t)(PROT_READ | PROT_WRITE);
  o[2] = (int64_t)(MAP_PRIVATE | MAP_ANONYMOUS); o[3] = (int64_t)(intptr_t)MAP_FAILED;
  o[4] = (int64_t)CF_HAS_SAN; o[5] = (int64_t)PROT_NONE; o[6] = (int64_t)EINTR;
}
int32_t cf_errno(void) { return (int32_t)errno; }
int32_t cf_wait_sigsegv(int32_t st) { return (WIFSIGNALED(st) && WTERMSIG(st) == SIGSEGV) ? 1 : 0; }
static void *cf_pth_tramp(void *p) { (void)al_mt_gemm_worker(p); if (alien_lib_thread_detach() != 0) { _Exit(2); } return NULL; }
int32_t cf_mt_spawn_join(int32_t nt, void *args, uint64_t stride) {
  if (nt <= 0) { return 0; }
  if (!args || stride == 0 || (size_t)nt > SIZE_MAX / (size_t)stride) { return -1; }
  pthread_t *ts = (pthread_t *)calloc((size_t)nt, sizeof(*ts));
  if (!ts) { return -1; }
  int32_t rc = 0, sp = 0;
  for (int32_t i = 0; i < nt; ++i) {
    if (pthread_create(&ts[i], NULL, cf_pth_tramp, (char *)args + (size_t)i * (size_t)stride) != 0) { rc = -1; break; }
    ++sp;
  }
  for (int32_t i = 0; i < sp; ++i) { if (pthread_join(ts[i], NULL) != 0) { _Exit(2); } }
  free(ts); return rc;
}
int main(int argc, char **argv) {
  int32_t thr = 4;
  if (argc >= 3) {
    const char *s = argv[2]; char *ep = NULL; long v = strtol(s, &ep, 10);
    if (!ep || ep == s || *ep != '\0' || v < 1 || v > 1024) { return 2; } thr = (int32_t)v;
  }
  if (alien_lib_init() != 0) { return 2; }
  int32_t rc = al_cpu_fuzz_main(thr);
  if (alien_lib_thread_detach() != 0) { return 2; } return alien_lib_shutdown() == 0 ? (int)rc : 2;
}
