/* examples/alien_os/unified_a64/user_a64_unit_shim.c -- Razor-thin AArch64 C-ABI shim
 * for user_a64_unit_test.aln: SVC mock trampoline, fixture pointers, pthread stubs, _start. */
#ifndef A64_USER_UNIT_TEST
#define A64_USER_UNIT_TEST 1
#endif
#include "user_a64_rt.h"
#include "cap_mldsa65_verify.h"
#include "pq_a64_fixture.h"

extern int main(int argc, char **argv);
extern int64_t aos_a64_mock_svc_hook(uint8_t *ctl, uint64_t clen, uint8_t *dst, uint64_t dlen,
                                     const uint8_t *bsec, uint64_t blen);

typedef struct {
  uint32_t svc_calls;
  uint32_t blk_err;
  uint32_t ebusy_left;
  uint32_t bad_rep;
  uint64_t blk_sec;
  uint32_t last_op;
  uint32_t _pad;
  uint64_t last_va;
  uint64_t io[7];
} u_shim_ctl_t;

_Static_assert(sizeof(u_shim_ctl_t) == 96U && offsetof(u_shim_ctl_t, svc_calls) == 0U &&
                 offsetof(u_shim_ctl_t, blk_err) == 4U && offsetof(u_shim_ctl_t, ebusy_left) == 8U &&
                 offsetof(u_shim_ctl_t, bad_rep) == 12U && offsetof(u_shim_ctl_t, blk_sec) == 16U &&
                 offsetof(u_shim_ctl_t, last_op) == 24U && offsetof(u_shim_ctl_t, last_va) == 32U &&
                 offsetof(u_shim_ctl_t, io) == 40U,
               "u_shim_ctl_t layout must match user_a64_unit_abi.aln and a64_mock_leaves.aln");

static u_shim_ctl_t g_ctl = { .last_op = 0x0400U };
static uint8_t g_pq_scratch[CAP_MLDSA65_SCRATCH_MAX_ZERO] __attribute__((aligned(4096)));

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4;
  (void)a5;
  static uint8_t dummy[1] = {0U};
  g_ctl.io[0] = nr;
  g_ctl.io[1] = a0;
  g_ctl.io[2] = a1;
  g_ctl.io[3] = a2;
  g_ctl.io[4] = a3;
  uint8_t *dst = (nr == 6ULL && a0 == 40ULL && a2 != 0ULL) ? (uint8_t *)(uintptr_t)a2 : dummy;
  uint64_t dlen = (dst != dummy) ? A64_AOSKBLK1_SECTOR_BYTES : 0ULL;
  const uint8_t *bsec = (g_ctl.blk_sec != 0ULL) ? (const uint8_t *)(uintptr_t)g_ctl.blk_sec : dummy;
  uint64_t blen = (g_ctl.blk_sec != 0ULL) ? A64_AOSKBLK1_SECTOR_BYTES : 0ULL;
  int64_t rc = aos_a64_mock_svc_hook((uint8_t *)&g_ctl, sizeof(g_ctl), dst, dlen, bsec, blen);
  if (out_x1 != NULL) {
    *out_x1 = g_ctl.io[5];
  }
  if (out_x2 != NULL) {
    *out_x2 = g_ctl.io[6];
  }
  return rc;
}

uint64_t u_shim_info(int id) {
  static const uint64_t tbl[11] = {
    (uint64_t)(uintptr_t)&g_ctl,
    (uint64_t)(uintptr_t)g_pq_scratch,
    (uint64_t)(uintptr_t)PQ_FIX_ML_PK,
    (uint64_t)(uintptr_t)PQ_FIX_KEY_ID,
    (uint64_t)(uintptr_t)PQ_FIX_AOSU1_HASH,
    (uint64_t)(uintptr_t)PQ_FIX_AOSU1_WIRE,
    (uint64_t)(uintptr_t)PQ_FIX_SIGBLOCK,
    (uint64_t)(uintptr_t)PQ_FIX_SIG_WRONG_CTX,
    (uint64_t)(uintptr_t)PQ_FIX_PLAT_KEY_ID,
    PQ_FIX_AOSU1_LEN,
    PQ_FIX_SIGBLOCK_LEN
  };
  return (id >= 0 && id < 11) ? tbl[id] : 0ULL;
}

uint64_t pthread_self(void) { return 0ULL; }
int pthread_getattr_np(uint64_t t, void *a) { (void)t; (void)a; return -1; }
int pthread_attr_getstack(const void *a, void **p, size_t *s) { (void)a; (void)p; (void)s; return -1; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }

void u_shim_exit(int code) {
  register uint64_t x0 __asm__("x0") = (uint64_t)(unsigned int)code;
  register uint64_t x8 __asm__("x8") = 94ULL;
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8) : "memory");
  for (;;) {}
}
__attribute__((section(".text.start")))
void _start(void) {
  static char a0[] = "user_a64_unit_test";
  static char *av[2] = { a0, NULL };
  u_shim_exit(main(1, av));
}
