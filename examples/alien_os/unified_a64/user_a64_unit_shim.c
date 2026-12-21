/* examples/alien_os/unified_a64/user_a64_unit_shim.c -- Razor-thin AArch64 C-ABI shim
 * for user_a64_unit_test.aln: fixture pointers, pthread stubs, _start (SVC mock lives in
 * user_a64_files.c + a64_mock_leaves.aln). */
#ifndef A64_USER_UNIT_TEST
#define A64_USER_UNIT_TEST 1
#endif
#include "cap_mldsa65_verify.h"
#include "pq_a64_fixture.h"
#include "user_a64_rt.h"

extern int main(int argc, char **argv);
extern uint8_t *a64_files_buf(int which);

static uint8_t g_pq_scratch[CAP_MLDSA65_SCRATCH_MAX_ZERO] __attribute__((aligned(4096)));

uint64_t u_shim_info(int id) {
  const uint64_t tbl[11] = {(uint64_t)(uintptr_t)a64_files_buf(2),
                            (uint64_t)(uintptr_t)g_pq_scratch,
                            (uint64_t)(uintptr_t)PQ_FIX_ML_PK,
                            (uint64_t)(uintptr_t)PQ_FIX_KEY_ID,
                            (uint64_t)(uintptr_t)PQ_FIX_AOSU1_HASH,
                            (uint64_t)(uintptr_t)PQ_FIX_AOSU1_WIRE,
                            (uint64_t)(uintptr_t)PQ_FIX_SIGBLOCK,
                            (uint64_t)(uintptr_t)PQ_FIX_SIG_WRONG_CTX,
                            (uint64_t)(uintptr_t)PQ_FIX_PLAT_KEY_ID,
                            PQ_FIX_AOSU1_LEN,
                            PQ_FIX_SIGBLOCK_LEN};
  return (id >= 0 && id < 11) ? tbl[id] : 0ULL;
}

uint64_t pthread_self(void) { return 0ULL; }
int pthread_getattr_np(uint64_t t, void *a) {
  (void)t;
  (void)a;
  return -1;
}
int pthread_attr_getstack(const void *a, void **p, size_t *s) {
  (void)a;
  (void)p;
  (void)s;
  return -1;
}
int pthread_attr_destroy(void *a) {
  (void)a;
  return 0;
}

void u_shim_exit(int code) {
  register uint64_t x0 __asm__("x0") = (uint64_t)(unsigned int)code;
  register uint64_t x8 __asm__("x8") = 94ULL;
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8) : "memory");
  for (;;) {
  }
}

__attribute__((section(".text.start"))) void _start(void) {
  static char a0[] = "user_a64_unit_test";
  static char *av[2] = {a0, NULL};
  u_shim_exit(main(1, av));
}
