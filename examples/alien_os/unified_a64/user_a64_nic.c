/* examples/alien_os/unified_a64/user_a64_nic.c -- Freestanding EM_AARCH64 EL0 nic_drv service (DOM_NIC=46).
 * Serves VirtIO-Net MMIO TX/RX queue kicks (SYS_BLK_IO NET_OP_TX_IDX/NET_OP_RX_IDX) and AOSN1-A64
 * connected-UDP export framing (Ethernet + IPv4 + UDP) strictly for authorized callers. */
#include "user_a64_rt.h"

#define NIC_ETH_HDR_LEN    14U
#define NIC_IPV4_HDR_LEN   20U
#define NIC_UDP_HDR_LEN    8U
#define NIC_FRAME_OVERHEAD (NIC_ETH_HDR_LEN + NIC_IPV4_HDR_LEN + NIC_UDP_HDR_LEN)
#define NIC_MAX_UDP_DATA   1400U
#define NIC_TX_RING_SLOTS  64U

/* Pure caller/opcode admission check for nic_drv (AOSN1-A64). */
uint32_t a64_nic_admit_ipc(uint32_t src_dom, uint16_t op) {
  if (op == OP_NIC_TX_RX_CTRL) {
    return (src_dom == A64_DOM_KERNEL || src_dom == A64_DOM_INIT) ? CAP_ERR_OK : CAP_ERR_PERM;
  }
  if (op == OP_NET_UDP_DIAL_SEND || op == OP_NET_RECV) {
    return (src_dom == A64_DOM_FILES) ? CAP_ERR_OK : CAP_ERR_PERM;
  }
  return CAP_ERR_NOSYS;
}

/* Pure RFC 791 IPv4 header checksum (integer-only, zero FP/SIMD). */
uint16_t a64_nic_ipv4_checksum(const uint8_t *hdr, uint32_t len) {
  uint32_t sum = 0U;
  for (uint32_t i = 0U; i + 1U < len; i += 2U) {
    uint32_t word = ((uint32_t)hdr[i] << 8) | (uint32_t)hdr[i + 1U];
    sum += word;
  }
  while ((sum >> 16) != 0U) {
    sum = (sum & 0xffffU) + (sum >> 16);
  }
  return (uint16_t)(~sum & 0xffffU);
}

/* Pure AOSN1-A64 connected-UDP Ethernet/IPv4/UDP frame encoder.
 * Returns total frame bytes (>= 43) on success, or 0 on policy/bounds rejection. */
uint32_t a64_nic_build_udp_frame(uint8_t *out, uint32_t out_cap,
                                 uint32_t src_ip_be, uint32_t dst_ip_be,
                                 uint16_t src_port, uint16_t dst_port,
                                 const uint8_t *payload, uint32_t payload_len) {
  if (out == NULL || payload == NULL || payload_len == 0U || payload_len > NIC_MAX_UDP_DATA) {
    return 0U;
  }
  if (dst_port == 0U || src_port == 0U) {
    return 0U;
  }
  uint32_t b0 = (dst_ip_be >> 24) & 0xffU;
  uint32_t b1 = (dst_ip_be >> 16) & 0xffU;
  uint32_t b3 = dst_ip_be & 0xffU;
  if (b0 == 0U || b0 == 127U || b0 >= 224U || b3 == 0U || b3 == 255U || (b0 == 169U && b1 == 254U)) {
    return 0U;
  }
  uint32_t total_len = NIC_FRAME_OVERHEAD + payload_len;
  if (total_len > out_cap) {
    return 0U;
  }

  /* Ethernet header (14 B): QEMU user-net gateway MAC 52:55:0a:00:02:02, local 52:54:00:12:34:56 */
  out[0] = 0x52U; out[1] = 0x55U; out[2] = 0x0aU; out[3] = 0x00U; out[4] = 0x02U; out[5] = 0x02U;
  out[6] = 0x52U; out[7] = 0x54U; out[8] = 0x00U; out[9] = 0x12U; out[10] = 0x34U; out[11] = 0x56U;
  u_wr16_be(out, 12U, 0x0800U); /* EtherType IPv4 */

  /* IPv4 header (20 B) */
  uint8_t *ip = out + NIC_ETH_HDR_LEN;
  u_memset(ip, 0, NIC_IPV4_HDR_LEN);
  ip[0] = 0x45U; /* IPv4, IHL=5 */
  u_wr16_be(ip, 2U, (uint16_t)(NIC_IPV4_HDR_LEN + NIC_UDP_HDR_LEN + payload_len));
  ip[6] = 0x40U; /* DF */
  ip[8] = 64U;   /* TTL */
  ip[9] = 17U;   /* UDP */
  u_wr32_be(ip, 12U, src_ip_be);
  u_wr32_be(ip, 16U, dst_ip_be);
  u_wr16_be(ip, 10U, a64_nic_ipv4_checksum(ip, NIC_IPV4_HDR_LEN));

  /* UDP header (8 B) + payload */
  uint8_t *udp = ip + NIC_IPV4_HDR_LEN;
  u_wr16_be(udp, 0U, src_port);
  u_wr16_be(udp, 2U, dst_port);
  u_wr16_be(udp, 4U, (uint16_t)(NIC_UDP_HDR_LEN + payload_len));
  u_wr16_be(udp, 6U, 0U); /* IPv4 UDP optional checksum */
  u_memcpy(udp + NIC_UDP_HDR_LEN, payload, payload_len);
  return total_len;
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
      uint32_t dir = (arg >> 6) & 1U;
      uint64_t io_op = (dir == 0U) ? A64_NET_OP_TX_IDX : A64_NET_OP_RX_IDX;
      int64_t rc = u_sys_blk_io(0ULL, io_op, (uint64_t)slot_idx, 0ULL);
      if (rc == A64_OK) {
        g_nic_posted++;
      } else {
        g_nic_refused++;
      }
      continue;
    }

    if (op == OP_NET_UDP_DIAL_SEND) {
      static const uint8_t tag[8] = {'A', 'O', 'S', 'N', '1', 'A', '6', '4'};
      if (arg == 0U || arg > NIC_MAX_UDP_DATA || aux == 0U) {
        g_nic_refused++;
        (void)u_sys_ipc_send_move((uint64_t)src_dom, a64_ipc_pack_rep(op, CAP_ERR_NET_PROTO, A64_OUTCOME_CLEAN_NONE, 0U),
                                  0ULL, A64_IPC_F_REPLY);
        continue;
      }
      uint32_t plen = (arg <= 8U) ? arg : 8U;
      uint32_t flen = a64_nic_build_udp_frame(g_tx_frame, (uint32_t)sizeof(g_tx_frame),
                                              0x0a00020fU, 0x0a000202U,
                                              49152U, aux,
                                              tag, plen);
      if (flen == 0U) {
        g_nic_refused++;
        (void)u_sys_ipc_send_move((uint64_t)src_dom, a64_ipc_pack_rep(op, CAP_ERR_NET_PROTO, A64_OUTCOME_CLEAN_NONE, 0U),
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
      (void)u_sys_ipc_send_move((uint64_t)src_dom, a64_ipc_pack_rep(op, rep_err,
                                                                    (rep_err == CAP_ERR_OK) ? A64_OUTCOME_COMMITTED : A64_OUTCOME_CLEAN_NONE,
                                                                    flen),
                                0ULL, A64_IPC_F_REPLY);
      continue;
    }

    /* OP_NET_RECV */
    int64_t rx_rc = u_sys_blk_io(0ULL, A64_NET_OP_RX_IDX, (uint64_t)(arg & 63U), 0ULL);
    uint16_t rx_err = (rx_rc == A64_OK) ? CAP_ERR_OK : CAP_ERR_DEV_FAULT;
    (void)u_sys_ipc_send_move((uint64_t)src_dom, a64_ipc_pack_rep(op, rx_err, A64_OUTCOME_CLEAN_NONE, 0U),
                              0ULL, A64_IPC_F_REPLY);
    (void)g_nic_posted;
    (void)g_nic_refused;
  }
}
#endif
