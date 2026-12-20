/* examples/alien_os/unified_a64/user_a64_nic.c -- Freestanding EM_AARCH64 EL0 nic_drv service (DOM_NIC=46).
 * Serves VirtIO-Net MMIO TX/RX queue kicks (SYS_BLK_IO NET_OP_TX_IDX/NET_OP_RX_IDX), delegating
 * AOSN1-A64 caller admission, RFC 791 IPv4 checksum, and Ethernet/IPv4/UDP frame encoding to
 * MIR-verified Typed Alien-S leaves (a64_os_user_leaves.aln). */
#include "user_a64_rt.h"

#define NIC_MAX_UDP_DATA   1400U
#define NIC_TX_RING_SLOTS  64U

extern int64_t aos_a64_nic_admit_ipc(int64_t src_dom, int64_t op);
extern int64_t aos_a64_nic_ipv4_checksum(const uint8_t *hdr, uint64_t len);
extern int64_t aos_a64_nic_build_udp_frame(uint8_t *out, uint64_t out_cap,
                                           const uint8_t *payload, uint64_t payload_len,
                                           int64_t ips, int64_t ports);

uint32_t a64_nic_admit_ipc(uint32_t src_dom, uint16_t op) {
  return (uint32_t)aos_a64_nic_admit_ipc((int64_t)src_dom, (int64_t)op);
}

uint16_t a64_nic_ipv4_checksum(const uint8_t *hdr, uint32_t len) {
  if (hdr == NULL) {
    return 0xffffU;
  }
  return (uint16_t)aos_a64_nic_ipv4_checksum(hdr, (uint64_t)len);
}

uint32_t a64_nic_build_udp_frame(uint8_t *out, uint32_t out_cap,
                                 uint32_t src_ip_be, uint32_t dst_ip_be,
                                 uint16_t src_port, uint16_t dst_port,
                                 const uint8_t *payload, uint32_t payload_len) {
  if (out == NULL || payload == NULL) {
    return 0U;
  }
  int64_t ips = (int64_t)(((uint64_t)src_ip_be << 32) | (uint64_t)dst_ip_be);
  int64_t ports = (int64_t)(((uint64_t)src_port << 16) | (uint64_t)dst_port);
  return (uint32_t)aos_a64_nic_build_udp_frame(out, (uint64_t)out_cap, payload, (uint64_t)payload_len,
                                               ips, ports);
}

#ifndef A64_USER_UNIT_TEST
static uint8_t g_tx_frame[1536];
static uint32_t g_tx_slot = 0U;
static uint64_t g_nic_posted __attribute__((used)) = 0ULL;
static uint64_t g_nic_refused __attribute__((used)) = 0ULL;

int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_NIC) {
    return 10;
  }

  /* 1. Publish readiness (zero CAP_DMA; kernel mediates VirtIO-Net indices via SYS_BLK_IO). */
  if (u_sys_svc_ready() <= 0LL) {
    return 11;
  }

  /* 2. Authenticated VirtIO-Net MMIO / AOSN1-A64 connected-UDP export IPC loop. */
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
    uint64_t msg = (uint64_t)raw;
    uint32_t src_dom = A64_IPC_SRC_DOM(src_word);
    uint64_t src_gen = A64_IPC_SRC_GEN(src_word);
    if ((msg & A64_IPC_MSG_IS_REPLY) != 0ULL || src_dom == 0U || src_gen == 0ULL) {
      continue;
    }
    uint16_t op = a64_ipc_msg_op(msg);
    uint16_t aux = a64_ipc_msg_aux16(msg);
    uint32_t arg = a64_ipc_msg_arg30(msg);
    uint32_t err = a64_nic_admit_ipc(src_dom, op);
    if (err != CAP_ERR_OK) {
      g_nic_refused++;
      (void)u_sys_ipc_send_move((uint64_t)src_dom, a64_ipc_pack_rep(op, (uint16_t)err, A64_OUTCOME_CLEAN_NONE, 0U),
                                0ULL, A64_IPC_F_REPLY);
      continue;
    }

    if (op == OP_NIC_TX_RX_CTRL) {
      uint32_t slot_idx = arg & 63U;
      uint64_t io_op = (((arg >> 6) & 1U) == 0U) ? A64_NET_OP_TX_IDX : A64_NET_OP_RX_IDX;
      if (u_sys_blk_io(0ULL, io_op, (uint64_t)slot_idx, 0ULL) == A64_OK) {
        g_nic_posted++;
      } else {
        g_nic_refused++;
      }
      continue;
    }

    if (op == OP_NET_UDP_DIAL_SEND) {
      static const uint8_t tag[8] = {'A', 'O', 'S', 'N', '1', 'A', '6', '4'};
      uint32_t plen = (arg <= 8U) ? arg : 8U;
      uint32_t flen = (arg == 0U || arg > NIC_MAX_UDP_DATA || aux == 0U)
                        ? 0U
                        : a64_nic_build_udp_frame(g_tx_frame, (uint32_t)sizeof(g_tx_frame),
                                                  0x0a00020fU, 0x0a000202U, 49152U, aux, tag, plen);
      if (flen == 0U) {
        g_nic_refused++;
        (void)u_sys_ipc_send_move((uint64_t)src_dom,
                                  a64_ipc_pack_rep(op, CAP_ERR_NET_PROTO, A64_OUTCOME_CLEAN_NONE, 0U),
                                  0ULL, A64_IPC_F_REPLY);
        continue;
      }
      uint32_t slot = g_tx_slot % NIC_TX_RING_SLOTS;
      g_tx_slot++;
      int64_t rc = u_sys_blk_io(0ULL, A64_NET_OP_TX_IDX, (uint64_t)slot, (uint64_t)flen);
      uint16_t rep_err = (rc == A64_OK) ? CAP_ERR_OK : CAP_ERR_DEV_FAULT;
      if (rep_err == CAP_ERR_OK) {
        g_nic_posted++;
      } else {
        g_nic_refused++;
      }
      uint32_t oc = (rep_err == CAP_ERR_OK) ? (uint32_t)A64_OUTCOME_COMMITTED : (uint32_t)A64_OUTCOME_CLEAN_NONE;
      (void)u_sys_ipc_send_move((uint64_t)src_dom, a64_ipc_pack_rep(op, rep_err, oc, flen),
                                0ULL, A64_IPC_F_REPLY);
      continue;
    }

    int64_t rx_rc = u_sys_blk_io(0ULL, A64_NET_OP_RX_IDX, (uint64_t)(arg & 63U), 0ULL);
    uint16_t rx_err = (rx_rc == A64_OK) ? CAP_ERR_OK : CAP_ERR_DEV_FAULT;
    (void)u_sys_ipc_send_move((uint64_t)src_dom, a64_ipc_pack_rep(op, rx_err, A64_OUTCOME_CLEAN_NONE, 0U),
                              0ULL, A64_IPC_F_REPLY);
    (void)g_nic_posted;
    (void)g_nic_refused;
  }
}
#endif
