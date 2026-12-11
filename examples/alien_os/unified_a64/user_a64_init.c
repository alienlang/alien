/* examples/alien_os/unified_a64/user_a64_init.c -- Freestanding EM_AARCH64 EL0 init service (DOM_INIT=2).
 * Spawns certified CAPSTONE-A64-V1 services (blk_drv=40, files=3, nic_drv=46) via SYS_DOMAIN_SPAWN_CERT,
 * reads/advances the AOSFLR1 rollback floor via SYS_FLOOR_OP, and supervises child fault/respawn/exit. */
#include "user_a64_rt.h"

#define INIT_MAX_NIC_RESPAWNS 4U

typedef struct {
  uint32_t dom_id;
  uint32_t critical;
  uint32_t alive;
  uint32_t respawns;
  int64_t  handle;
} a64_child_slot_t;

typedef enum {
  INIT_ACT_IGNORE = 0,
  INIT_ACT_RESPAWN = 1,
  INIT_ACT_HALT_DEGRADED = 2
} init_fault_action_t;

/* Pure supervision policy: critical services (blk_drv, files) cannot be silently restarted without
 * re-verifying store/floor invariants; non-critical nic_drv may be respawned up to max_respawns. */
uint32_t a64_init_fault_policy(uint32_t fault_dom, uint32_t nic_respawns, uint32_t max_respawns) {
  if (fault_dom == A64_DOM_BLK || fault_dom == A64_DOM_FILES) {
    return (uint32_t)INIT_ACT_HALT_DEGRADED;
  }
  if (fault_dom == A64_DOM_NIC) {
    return (nic_respawns < max_respawns) ? (uint32_t)INIT_ACT_RESPAWN
                                         : (uint32_t)INIT_ACT_HALT_DEGRADED;
  }
  return (uint32_t)INIT_ACT_IGNORE;
}

#ifndef A64_USER_UNIT_TEST
static a64_child_slot_t g_children[3] = {
  { A64_DOM_BLK,   1U, 0U, 0U, -1LL },
  { A64_DOM_FILES, 1U, 0U, 0U, -1LL },
  { A64_DOM_NIC,   0U, 0U, 0U, -1LL },
};

static int spawn_child(a64_child_slot_t *ch) {
  int64_t h = u_sys_domain_spawn_cert(A64_CAP_SPAWN_SLOT, ch->dom_id);
  if (h < 0LL) {
    return -1;
  }
  ch->handle = h;
  ch->alive = 1U;
  return 0;
}

int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_INIT) {
    return 10;
  }

  /* 1. Spawn certified CAPSTONE-A64-V1 services in dependency order: blk_drv -> files -> nic_drv. */
  for (uint32_t i = 0U; i < 3U; i++) {
    if (spawn_child(&g_children[i]) != 0) {
      return (int)(20U + i);
    }
  }

  /* 2. Publish init readiness. */
  if (u_sys_svc_ready() <= 0LL) {
    return 30;
  }

  /* 3. Read current AOSFLR1 rollback floor and attempt monotonic advance once services are up. */
  uint64_t floor_outcome = A64_OUTCOME_CLEAN_NONE;
  int64_t cur_floor = u_sys_floor_op(A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_READ, &floor_outcome);
  if (cur_floor < 1LL) {
    return 31;
  }
  uint64_t adv_outcome = A64_OUTCOME_CLEAN_NONE;
  int64_t adv_rc = u_sys_floor_op(A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, &adv_outcome);
  (void)adv_rc;
  (void)adv_outcome;

  /* 4. Supervision & orderly respawn/exit loop. */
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
    uint64_t umsg = (uint64_t)msg;
    uint32_t src_dom = A64_IPC_SRC_DOM(src_word);
    uint64_t src_gen = A64_IPC_SRC_GEN(src_word);
    if ((umsg & A64_IPC_MSG_IS_REPLY) != 0ULL || src_dom == 0U || src_gen == 0ULL) {
      continue;
    }
    uint16_t op = a64_ipc_msg_op(umsg);
    if (op == OP_INIT_SHUTDOWN && src_dom == A64_DOM_KERNEL) {
      return 0;
    }
    if (op == OP_INIT_CHILD_FAULT && src_dom == A64_DOM_KERNEL) {
      uint32_t fault_dom = a64_ipc_msg_arg30((uint64_t)msg);
      uint32_t act = a64_init_fault_policy(fault_dom, g_children[2].respawns, INIT_MAX_NIC_RESPAWNS);
      if (act == (uint32_t)INIT_ACT_HALT_DEGRADED) {
        return 40;
      }
      if (act == (uint32_t)INIT_ACT_RESPAWN) {
        g_children[2].alive = 0U;
        if (spawn_child(&g_children[2]) != 0) {
          return 41;
        }
        g_children[2].respawns++;
      }
    }
  }
}
#endif
