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
static uint32_t g_svc_calls = 0U, g_blk_err = CAP_ERR_OK, g_ebusy_left = 0U, g_bad_rep = 0U;
static const uint8_t *g_blk_sec = NULL;
static uint16_t g_blk_last_op = OP_BLK_READ_4K;
static uint64_t g_blk_last_va = 0ULL;
static uint8_t g_pq_scratch[CAP_MLDSA65_SCRATCH_MAX_ZERO] __attribute__((aligned(4096)));

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4; (void)a5;
  g_svc_calls++;
  if (out_x1 != NULL) { *out_x1 = 0ULL; }
  if (out_x2 != NULL) { *out_x2 = 0ULL; }
  if (nr == A64_SYS_IPC_SEND_MOVE && a0 == (uint64_t)A64_DOM_BLK) {
    uint16_t op = a64_ipc_msg_op(a1);
    g_blk_last_op = op;
    g_blk_last_va = 0ULL;
    if (op == OP_BLK_READ_4K && a2 != 0ULL) {
      if ((a3 & A64_IPC_F_MOVE_PAGE) == 0ULL) { return A64_EINVAL; }
      g_blk_last_va = a2;
      if (g_blk_sec != NULL && g_blk_err == CAP_ERR_OK) {
        u_memcpy((uint8_t *)(uintptr_t)a2, g_blk_sec, A64_AOSKBLK1_SECTOR_BYTES);
      }
    }
    return 0LL;
  }
  if (nr == A64_SYS_IPC_WAIT) {
    if (g_ebusy_left > 0U) { g_ebusy_left--; return A64_EBUSY; }
    if (out_x1 != NULL) { *out_x1 = (g_bad_rep == 3U) ? 0ULL : A64_IPC_SRC_PACK(A64_DOM_BLK, 1ULL); }
    if (out_x2 != NULL) { *out_x2 = (g_bad_rep == 4U) ? 0ULL : g_blk_last_va; }
    uint32_t oc = (g_blk_err == CAP_ERR_OK)
                    ? (uint32_t)A64_OUTCOME_COMMITTED : (uint32_t)A64_OUTCOME_CLEAN_NONE;
    uint16_t rop = (g_bad_rep == 1U) ? OP_BLK_PING : g_blk_last_op;
    uint64_t rep = a64_ipc_pack_rep(rop, (uint16_t)g_blk_err, oc, 0U);
    if (g_bad_rep == 2U) { rep &= ~A64_IPC_MSG_IS_REPLY; }
    return (int64_t)rep;
  }
  return 0LL;
}

void u_shim_set_blk_reply(const uint8_t *s, uint32_t e) { g_blk_sec = s; g_blk_err = e; }
void u_shim_set_ebusy(uint32_t n) { g_ebusy_left = n; }
uint32_t u_shim_get_ebusy_left(void) { return g_ebusy_left; }
void u_shim_set_bad_reply(uint32_t m) { g_bad_rep = m; }
uint32_t u_shim_get_svc_calls(void) { return g_svc_calls; }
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

int64_t u_sigblk_check(const uint8_t *sb, uint64_t n) {
  return a64_sigblk_check_framing_and_order(sb, n);
}
uint64_t u_sigblk_next_ord(const uint8_t *sb, uint32_t i, uint64_t prev) {
  return a64_sigblk_next_ordinal(sb, i, prev);
}
void u_sigblk_build_stmt(const uint8_t *h, uint8_t *out) { a64_sigblk_build_stmt(h, out); }
void u_sigblk_build_pq(const uint8_t *st, const uint8_t *sig, uint8_t *out) {
  a64_sigblk_build_pq_input(st, sig, out);
}
uint32_t u_sigblk_classify(const uint8_t *e, const uint8_t *rk, const uint8_t *pk) {
  uint64_t kn = 0ULL, rl = 0ULL;
  a64_sigblk_classify_key(e, rk, pk, &kn, &rl);
  return (uint32_t)((kn & 1ULL) | ((rl & 1ULL) << 1));
}
int64_t u_sigblk_finalize(int64_t admit, int pq_fail, int ed_fail) {
  return a64_sigblk_finalize_rc(admit, pq_fail, ed_fail);
}

uint64_t pthread_self(void) { return 0ULL; }
int pthread_getattr_np(uint64_t t, void *a) { (void)t; (void)a; return -1; }
int pthread_attr_getstack(const void *a, void **p, size_t *s) { (void)a; (void)p; (void)s; return -1; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }

void u_shim_exit(int code) {
  register uint64_t x0 __asm__("x0") = (uint64_t)(unsigned int)code, x8 __asm__("x8") = 94ULL;
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8) : "memory");
  for (;;) {}
}
__attribute__((section(".text.start")))
void _start(void) {
  static char a0[] = "user_a64_unit_test";
  static char *av[2] = { a0, NULL };
  u_shim_exit(main(1, av));
}
