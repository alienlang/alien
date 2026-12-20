/* examples/alien_os/unified_a64/user_a64_init.c -- Freestanding EM_AARCH64 EL0 init service (DOM_INIT=2).
 * Thin SVC shell spawning certified services, advancing the AOSFLR1 rollback floor, and delegating
 * supervision IPC decoding & fault policy to MIR-verified Typed Alien-S leaves (a64_os_user_leaves.aln). */
#include "user_a64_rt.h"

extern int64_t aos_a64_init_plan_ipc(int64_t src_word, int64_t msg, int64_t nic_respawns);

#ifndef A64_USER_UNIT_TEST
static const uint32_t g_child_doms[3] = { A64_DOM_BLK, A64_DOM_FILES, A64_DOM_NIC };
static uint32_t g_nic_respawns __attribute__((used)) = 0U;

int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_INIT) {
    return 10;
  }
  for (uint32_t i = 0U; i < 3U; i++) {
    if (u_sys_domain_spawn_cert(A64_CAP_SPAWN_SLOT, g_child_doms[i]) < 0LL) {
      return (int)(20U + i);
    }
  }
  if (u_sys_svc_ready() <= 0LL) {
    return 30;
  }
  uint64_t outcome = A64_OUTCOME_CLEAN_NONE;
  if (u_sys_floor_op(A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_READ, &outcome) < 1LL) {
    return 31;
  }
  (void)u_sys_floor_op(A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, &outcome);

  for (;;) {
    uint64_t src_word = 0ULL;
    uint64_t rx_page_va = 0ULL;
    int64_t msg = u_sys_ipc_wait_ex(&src_word, &rx_page_va);
    if (rx_page_va != 0ULL) {
      u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
      (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
    }
    if (msg < 0LL) {
      continue;
    }
    int64_t act = aos_a64_init_plan_ipc((int64_t)src_word, msg, (int64_t)g_nic_respawns);
    if (act == 1LL) {
      return 0;
    }
    if (act == 2LL) {
      return 40;
    }
    if (act == 3LL) {
      if (u_sys_domain_spawn_cert(A64_CAP_SPAWN_SLOT, A64_DOM_NIC) < 0LL) {
        return 41;
      }
      g_nic_respawns++;
    }
  }
}
#endif
