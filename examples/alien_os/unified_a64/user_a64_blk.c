/* examples/alien_os/unified_a64/user_a64_blk.c -- Freestanding EM_AARCH64 EL0 blk_drv service (DOM_BLK=40).
 * Brings up VirtIO-Blk via SYS_BLK_IO, verifies Region-3 LBA admission (1026..2047) and strict caller
 * authorization (files=3 only for R/W/Flush), and serves Region-3 block IPC requests. */
#include "user_a64_rt.h"

/* Pure fail-closed admission check for blk_drv IPC requests.
 * Returns CAP_ERR_OK if admitted, else CAP_ERR_PERM / CAP_ERR_RO / CAP_ERR_NOSYS. */
uint32_t a64_blk_admit_request(uint32_t src_dom, uint16_t op, uint32_t lba) {
  if (op == OP_BLK_PING) {
    return (src_dom == A64_DOM_FILES || src_dom == A64_DOM_INIT) ? CAP_ERR_OK : CAP_ERR_PERM;
  }
  if (op == OP_BLK_FLUSH) {
    return (src_dom == A64_DOM_FILES) ? CAP_ERR_OK : CAP_ERR_PERM;
  }
  if (op == OP_BLK_READ_4K || op == OP_BLK_WRITE_4K) {
    if (src_dom != A64_DOM_FILES) {
      return CAP_ERR_PERM;
    }
    if (lba < A64_REGION3_MIN_LBA || lba >= A64_REGION3_MAX_LBA) {
      return CAP_ERR_RO;
    }
    return CAP_ERR_OK;
  }
  return CAP_ERR_NOSYS;
}

#ifndef A64_USER_UNIT_TEST
static uint64_t g_blk_ops_ok __attribute__((used)) = 0ULL;
static uint64_t g_blk_ops_err __attribute__((used)) = 0ULL;

static int64_t blk_exec_io(uint64_t blk_op, uint64_t sector, uint64_t buf_va) {
  int64_t rc = u_sys_blk_io(0ULL, blk_op, sector, buf_va);
  if (rc != A64_OK) {
    return rc;
  }
  return u_sys_blk_io(0ULL, A64_BLK_OP_STATUS, 0ULL, 0ULL);
}

static void blk_send_reply(uint32_t dst_dom, uint64_t rep_msg, uint64_t rx_page_va) {
  uint64_t rep_flags = (rx_page_va != 0ULL) ? (A64_IPC_F_REPLY | A64_IPC_F_MOVE_PAGE) : A64_IPC_F_REPLY;
  int64_t rc = A64_EBUSY;
  for (uint32_t tries = 0U; tries < 1024U; tries++) {
    rc = u_sys_ipc_send_move((uint64_t)dst_dom, rep_msg, rx_page_va, rep_flags);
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

  /* 1. Initialize VirtIO-Blk and probe Region-3 superblock mirror 0 (LBA 1026 -> sector 8208). */
  if (u_sys_blk_io(0ULL, A64_BLK_OP_INIT, 0ULL, 0ULL) != A64_OK) {
    return 11;
  }
  if (blk_exec_io(A64_BLK_OP_READ, (uint64_t)A64_REGION3_MIN_LBA * 8ULL, 0ULL) < 0LL) {
    return 12;
  }

  /* 2. Publish readiness before entering IPC service loop. */
  if (u_sys_svc_ready() <= 0LL) {
    return 13;
  }

  /* 3. Authenticated Region-3 block IPC dispatch loop (ignores reply words; moves 4 KiB I/O page back). */
  for (;;) {
    uint64_t src_word = 0ULL;
    uint64_t rx_page_va = 0ULL;
    int64_t raw = u_sys_ipc_wait_ex(&src_word, &rx_page_va);
    if (raw < 0LL) {
      continue;
    }
    uint64_t msg = (uint64_t)raw;
    uint32_t src_dom = A64_IPC_SRC_DOM(src_word);
    uint64_t src_gen = A64_IPC_SRC_GEN(src_word);
    if ((msg & A64_IPC_MSG_IS_REPLY) != 0ULL || src_dom == 0U || src_gen == 0ULL) {
      if (rx_page_va != 0ULL) {
        (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
      }
      continue;
    }
    uint16_t op = a64_ipc_msg_op(msg);
    uint32_t arg = a64_ipc_msg_arg30(msg);
    uint32_t err = a64_blk_admit_request(src_dom, op, arg);
    if (err != CAP_ERR_OK) {
      g_blk_ops_err++;
      if (rx_page_va != 0ULL) {
        u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
      }
      blk_send_reply(src_dom, a64_ipc_pack_rep(op, (uint16_t)err, A64_OUTCOME_CLEAN_NONE, 0U), rx_page_va);
      continue;
    }

    if (op == OP_BLK_PING) {
      g_blk_ops_ok++;
      blk_send_reply(src_dom, a64_ipc_pack_rep(op, CAP_ERR_OK, A64_OUTCOME_CLEAN_NONE, arg), rx_page_va);
      continue;
    }

    if (op == OP_BLK_READ_4K && rx_page_va == 0ULL) {
      g_blk_ops_err++;
      blk_send_reply(src_dom, a64_ipc_pack_rep(op, CAP_ERR_ARG, A64_OUTCOME_CLEAN_NONE, 0U), 0ULL);
      continue;
    }

    int64_t io_rc = A64_EINVAL;
    if (op == OP_BLK_FLUSH) {
      io_rc = blk_exec_io(A64_BLK_OP_FLUSH, 0ULL, 0ULL);
    } else if (op == OP_BLK_READ_4K) {
      io_rc = blk_exec_io(A64_BLK_OP_READ, (uint64_t)arg * 8ULL, rx_page_va);
    } else if (op == OP_BLK_WRITE_4K) {
      io_rc = blk_exec_io(A64_BLK_OP_WRITE, (uint64_t)arg * 8ULL, rx_page_va);
    }

    if (io_rc >= 0LL) {
      g_blk_ops_ok++;
      blk_send_reply(src_dom, a64_ipc_pack_rep(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, 0U), rx_page_va);
    } else {
      g_blk_ops_err++;
      if (rx_page_va != 0ULL) {
        u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
      }
      uint32_t oc = (op == OP_BLK_READ_4K) ? (uint32_t)A64_OUTCOME_CLEAN_NONE
                                           : (uint32_t)A64_OUTCOME_INDETERMINATE;
      blk_send_reply(src_dom, a64_ipc_pack_rep(op, CAP_ERR_DEV_FAULT, oc, 0U), rx_page_va);
    }
    (void)g_blk_ops_ok;
    (void)g_blk_ops_err;
  }
}
#endif
