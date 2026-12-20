/* examples/alien_os/unified_a64/user_a64_nic.c -- Freestanding EM_AARCH64 EL0 nic_drv service (DOM_NIC=46).
 * Thin SVC shell delegating AOSN1-A64 IPC decoding/admission, RFC 791 checksum, Ethernet/IPv4/UDP
 * framing, and reply encoding to MIR-verified Typed Alien-S leaves (a64_os_user_leaves.aln). */
#include "user_a64_rt.h"

extern int64_t aos_a64_nic_build_udp_frame(uint8_t *out, uint64_t out_cap,
                                           const uint8_t *payload, uint64_t payload_len,
                                           int64_t ips, int64_t ports);
extern int64_t aos_a64_nic_plan_ipc(int64_t src_word, int64_t msg, uint8_t *out, uint64_t olen);
extern int64_t aos_a64_nic_finish_rep(int64_t op, int64_t rc, int64_t flen, int64_t is_udp);

#ifndef A64_USER_UNIT_TEST
static uint8_t g_tx_frame[1536];
static uint32_t g_tx_slot = 0U;
static uint64_t g_nic_posted __attribute__((used)) = 0ULL;
static uint64_t g_nic_refused __attribute__((used)) = 0ULL;

int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_NIC) {
    return 10;
  }
  if (u_sys_svc_ready() <= 0LL) {
    return 11;
  }
  static const uint8_t tag[8] = {'A', 'O', 'S', 'N', '1', 'A', '6', '4'};
  for (;;) {
    uint64_t src_word = 0ULL;
    uint64_t rx_page_va = 0ULL;
    int64_t raw = u_sys_ipc_wait_ex(&src_word, &rx_page_va);
    if (rx_page_va != 0ULL) {
      u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
      (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
    }
    if (raw < 0LL) {
      continue;
    }
    uint64_t plan[6] = { (uint64_t)g_tx_slot, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL };
    int64_t act = aos_a64_nic_plan_ipc((int64_t)src_word, raw, (uint8_t *)plan, sizeof(plan));
    if (act == 0LL) {
      continue;
    }
    if (act == 1LL) {
      g_nic_refused++;
      (void)u_sys_ipc_send_move(plan[0], plan[1], 0ULL, A64_IPC_F_REPLY);
      continue;
    }
    if (act == 2LL) {
      if (u_sys_blk_io(0ULL, plan[0], plan[1], 0ULL) == A64_OK) {
        g_nic_posted++;
      } else {
        g_nic_refused++;
      }
      continue;
    }
    if (act == 3LL) {
      int64_t ips = (int64_t)((0x0a00020fULL << 32) | 0x0a000202ULL);
      int64_t ports = (int64_t)((49152ULL << 16) | (plan[5] & 0xffffULL));
      int64_t flen = aos_a64_nic_build_udp_frame(g_tx_frame, sizeof(g_tx_frame),
                                                 tag, plan[4], ips, ports);
      if (flen <= 0LL) {
        g_nic_refused++;
        (void)u_sys_ipc_send_move(plan[0], a64_ipc_pack_rep((uint16_t)plan[1], CAP_ERR_NET_PROTO, 0U, 0U),
                                  0ULL, A64_IPC_F_REPLY);
        continue;
      }
      g_tx_slot++;
      int64_t rc = u_sys_blk_io(0ULL, plan[2], plan[3], (uint64_t)flen);
      if (rc == A64_OK) {
        g_nic_posted++;
      } else {
        g_nic_refused++;
      }
      uint64_t rep = (uint64_t)aos_a64_nic_finish_rep((int64_t)plan[1], rc, flen, 1LL);
      (void)u_sys_ipc_send_move(plan[0], rep, 0ULL, A64_IPC_F_REPLY);
      continue;
    }
    int64_t rx_rc = u_sys_blk_io(0ULL, plan[2], plan[3], 0ULL);
    uint64_t rx_rep = (uint64_t)aos_a64_nic_finish_rep((int64_t)plan[1], rx_rc, 0LL, 0LL);
    (void)u_sys_ipc_send_move(plan[0], rx_rep, 0ULL, A64_IPC_F_REPLY);
    (void)g_nic_posted;
    (void)g_nic_refused;
  }
}
#endif
