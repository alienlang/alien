/* examples/alien_os/unified_a64/user_a64_unit_shim.c -- Razor-thin AArch64 C-ABI shim
 * for user_a64_unit_test.aln: SVC hook, fixture/scratch pointers, pthread stubs, _start. */
#ifndef A64_USER_UNIT_TEST
#define A64_USER_UNIT_TEST 1
#endif
#include "user_a64_rt.h"
#include "capstone_a64_sigblk.h"
#include "cap_mldsa65_verify.h"
#include "pq_a64_fixture.h"

extern int main(int argc, char **argv);

typedef struct {
  uint32_t svc_calls;
  uint32_t blk_err;
  uint32_t ebusy_left;
  uint32_t bad_rep;
  uint64_t blk_sec;
} u_shim_ctl_t;

_Static_assert(sizeof(u_shim_ctl_t) == 24U && offsetof(u_shim_ctl_t, svc_calls) == 0U &&
                 offsetof(u_shim_ctl_t, blk_err) == 4U && offsetof(u_shim_ctl_t, ebusy_left) == 8U &&
                 offsetof(u_shim_ctl_t, bad_rep) == 12U && offsetof(u_shim_ctl_t, blk_sec) == 16U,
               "u_shim_ctl_t layout must match user_a64_unit_abi.aln");

static u_shim_ctl_t g_ctl = {0};
static uint16_t g_blk_last_op = OP_BLK_READ_4K;
static uint64_t g_blk_last_va = 0ULL;
static uint8_t g_pq_scratch[CAP_MLDSA65_SCRATCH_MAX_ZERO] __attribute__((aligned(4096)));

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4;
  (void)a5;
  g_ctl.svc_calls++;
  if (out_x1 != NULL) {
    *out_x1 = 0ULL;
  }
  if (out_x2 != NULL) {
    *out_x2 = 0ULL;
  }
  if (nr == A64_SYS_IPC_SEND_MOVE && a0 == (uint64_t)A64_DOM_BLK) {
    uint16_t op = a64_ipc_msg_op(a1);
    g_blk_last_op = op;
    g_blk_last_va = 0ULL;
    if (op == OP_BLK_READ_4K && a2 != 0ULL) {
      if ((a3 & A64_IPC_F_MOVE_PAGE) == 0ULL) {
        return A64_EINVAL;
      }
      g_blk_last_va = a2;
      if (g_ctl.blk_sec != 0ULL && g_ctl.blk_err == CAP_ERR_OK) {
        u_memcpy((uint8_t *)(uintptr_t)a2, (const uint8_t *)(uintptr_t)g_ctl.blk_sec,
                 A64_AOSKBLK1_SECTOR_BYTES);
      }
    }
    return 0LL;
  }
  if (nr == A64_SYS_IPC_WAIT) {
    if (g_ctl.ebusy_left > 0U) {
      g_ctl.ebusy_left--;
      return A64_EBUSY;
    }
    if (out_x1 != NULL) {
      *out_x1 = (g_ctl.bad_rep == 3U) ? 0ULL : A64_IPC_SRC_PACK(A64_DOM_BLK, 1ULL);
    }
    if (out_x2 != NULL) {
      *out_x2 = (g_ctl.bad_rep == 4U) ? 0ULL : g_blk_last_va;
    }
    uint32_t oc = (g_ctl.blk_err == CAP_ERR_OK)
                    ? (uint32_t)A64_OUTCOME_COMMITTED : (uint32_t)A64_OUTCOME_CLEAN_NONE;
    uint16_t rop = (g_ctl.bad_rep == 1U) ? OP_BLK_PING : g_blk_last_op;
    uint64_t rep = a64_ipc_pack_rep(rop, (uint16_t)g_ctl.blk_err, oc, 0U);
    if (g_ctl.bad_rep == 2U) {
      rep &= ~A64_IPC_MSG_IS_REPLY;
    }
    return (int64_t)rep;
  }
  return 0LL;
}

uint64_t u_shim_ctl_ptr(void) { return (uint64_t)(uintptr_t)&g_ctl; }
uint64_t u_shim_scratch_ptr(void) { return (uint64_t)(uintptr_t)g_pq_scratch; }

uint64_t u_shim_fix_ptr(int id) {
  static const uint8_t *const p[7] = {
    PQ_FIX_ML_PK, PQ_FIX_KEY_ID, PQ_FIX_AOSU1_HASH, PQ_FIX_AOSU1_WIRE,
    PQ_FIX_SIGBLOCK, PQ_FIX_SIG_WRONG_CTX, CAP_A64_AOST1_PLAT_KEY_ID
  };
  return (id >= 0 && id < 7) ? (uint64_t)(uintptr_t)p[id] : 0ULL;
}
uint64_t u_shim_fix_len(int id) {
  static const uint64_t l[7] = {
    sizeof(PQ_FIX_ML_PK), sizeof(PQ_FIX_KEY_ID), sizeof(PQ_FIX_AOSU1_HASH),
    PQ_FIX_AOSU1_LEN, PQ_FIX_SIGBLOCK_LEN, sizeof(PQ_FIX_SIG_WRONG_CTX),
    sizeof(CAP_A64_AOST1_PLAT_KEY_ID)
  };
  return (id >= 0 && id < 7) ? l[id] : 0ULL;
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
