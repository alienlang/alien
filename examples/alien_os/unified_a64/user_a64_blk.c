/* examples/alien_os/unified_a64/user_a64_blk.c -- Freestanding EM_AARCH64 EL0 blk_drv service (DOM_BLK=40).
 * Thin SVC shell delegating IPC decoding, Region-3 LBA/caller admission, and reply encoding to
 * MIR-verified Typed Alien-S leaves (a64_os_user_leaves.aln). */
#include "user_a64_rt.h"

extern int64_t aos_a64_blk_plan_ipc(int64_t src_word, int64_t msg, int64_t rx_va,
                                    uint8_t *out, uint64_t olen);
extern int64_t aos_a64_blk_finish_rep(int64_t op, int64_t io_rc);

#ifndef A64_USER_UNIT_TEST
static uint64_t g_blk_ops_ok __attribute__((used)) = 0ULL;
static uint64_t g_blk_ops_err __attribute__((used)) = 0ULL;

static int64_t blk_exec_io(uint64_t blk_op, uint64_t sector, uint64_t buf_va) {
  int64_t rc = u_sys_blk_io(0ULL, blk_op, sector, buf_va);
  return (rc != A64_OK) ? rc : u_sys_blk_io(0ULL, A64_BLK_OP_STATUS, 0ULL, 0ULL);
}

static void blk_send_reply(uint64_t dst_dom, uint64_t rep_msg, uint64_t rx_page_va) {
  uint64_t rep_flags = (rx_page_va != 0ULL) ? (A64_IPC_F_REPLY | A64_IPC_F_MOVE_PAGE) : A64_IPC_F_REPLY;
  int64_t rc = A64_EBUSY;
  for (uint32_t tries = 0U; tries < 1024U; tries++) {
    rc = u_sys_ipc_send_move(dst_dom, rep_msg, rx_page_va, rep_flags);
    if (rc != A64_EBUSY) {
      break;
    }
    u_cpu_yield();
  }
  if (rc != A64_OK && rx_page_va != 0ULL) {
    u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
    (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
  }
}

int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_BLK) {
    return 10;
  }
  if (u_sys_blk_io(0ULL, A64_BLK_OP_INIT, 0ULL, 0ULL) != A64_OK) {
    return 11;
  }
  if (blk_exec_io(A64_BLK_OP_READ, (uint64_t)A64_REGION3_MIN_LBA * 8ULL, 0ULL) < 0LL) {
    return 12;
  }
  if (u_sys_svc_ready() <= 0LL) {
    return 13;
  }
  for (;;) {
    uint64_t src_word = 0ULL;
    uint64_t rx_page_va = 0ULL;
    int64_t raw = u_sys_ipc_wait_ex(&src_word, &rx_page_va);
    if (raw < 0LL) {
      continue;
    }
    uint64_t plan[5] = {0ULL, 0ULL, 0ULL, 0ULL, 0ULL};
    int64_t act = aos_a64_blk_plan_ipc((int64_t)src_word, raw, (int64_t)rx_page_va,
                                       (uint8_t *)plan, sizeof(plan));
    if (act == 0LL) {
      if (rx_page_va != 0ULL) {
        (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
      }
      continue;
    }
    if (act == 1LL || act == 2LL) {
      if (act == 1LL) {
        g_blk_ops_err++;
        if (plan[2] != 0ULL && rx_page_va != 0ULL) {
          u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
        }
      } else {
        g_blk_ops_ok++;
      }
      blk_send_reply(plan[0], plan[1], rx_page_va);
      continue;
    }
    int64_t io_rc = blk_exec_io(plan[2], plan[3], plan[4]);
    if (io_rc >= 0LL) {
      g_blk_ops_ok++;
    } else {
      g_blk_ops_err++;
      if (rx_page_va != 0ULL) {
        u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
      }
    }
    blk_send_reply(plan[0], (uint64_t)aos_a64_blk_finish_rep((int64_t)plan[1], io_rc), rx_page_va);
    (void)g_blk_ops_ok;
    (void)g_blk_ops_err;
  }
}
#endif
