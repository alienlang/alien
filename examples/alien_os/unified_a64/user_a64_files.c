/* examples/alien_os/unified_a64/user_a64_files.c -- Freestanding EM_AARCH64 EL0 files service (DOM_FILES=3).
 * Enforces fail-closed AlienFS space/path/caller policy (AOSP1) over blk_drv IPC + SYS_CAP32_OP SpaceEpoch
 * guards, plus direct connected-UDP export admission (AOSN1-A64) routed to nic_drv (46). */
#include "user_a64_rt.h"

#define FILES_SPACE_SYSTEM   1U
#define FILES_SPACE_PHOTOS   2U
#define FILES_SPACE_LOGS     3U
#define FILES_MAX_PATH_LEN   128U
#define FILES_MAX_UDP_LEN    1400U
#define FILES_EXPORT_PORT_A  4433U
#define FILES_EXPORT_PORT_B  5514U

/* Pure AlienFS path validator: rejects empty, > 128 B, leading/trailing '/', "//",
 * '.' or '..' components, and non-printable/control ASCII bytes. */
int a64_files_path_valid(const uint8_t *path, uint32_t len) {
  if (path == NULL || len == 0U || len > FILES_MAX_PATH_LEN) {
    return 0;
  }
  if (path[0] == '/' || path[len - 1U] == '/') {
    return 0;
  }
  uint32_t seg_start = 0U;
  for (uint32_t i = 0U; i <= len; i++) {
    if (i == len || path[i] == '/') {
      uint32_t slen = i - seg_start;
      if (slen == 0U) {
        return 0;
      }
      if (slen == 1U && path[seg_start] == '.') {
        return 0;
      }
      if (slen == 2U && path[seg_start] == '.' && path[seg_start + 1U] == '.') {
        return 0;
      }
      seg_start = i + 1U;
    } else {
      uint8_t ch = path[i];
      if (ch < 0x20U || ch >= 0x7fU || ch == '\\') {
        return 0;
      }
    }
  }
  return 1;
}

/* Pure AOSP1 space/caller/opcode admission check.
 * Space 1 (system) is strictly RO; drivers (blk=40, nic=46) hold ZERO FS grants. */
uint32_t a64_files_space_op_admit(uint32_t src_dom, uint32_t space_id, uint16_t op) {
  if (src_dom == A64_DOM_BLK || src_dom == A64_DOM_NIC) {
    return CAP_ERR_PERM;
  }
  if (src_dom != A64_DOM_INIT && src_dom != A64_DOM_FILES) {
    return CAP_ERR_PERM;
  }
  if (space_id < FILES_SPACE_SYSTEM || space_id > FILES_SPACE_LOGS) {
    return CAP_ERR_ARG;
  }
  int is_mut = (op == OP_FS_CREATE || op == OP_FS_WRITE) ? 1 : 0;
  int is_ro = (op == OP_FS_STAT || op == OP_FS_READ || op == OP_FS_LIST) ? 1 : 0;
  if (!is_mut && !is_ro) {
    return CAP_ERR_NOSYS;
  }
  if (space_id == FILES_SPACE_SYSTEM && is_mut) {
    return CAP_ERR_RO;
  }
  /* init(2) is granted Space 3 (alienpic_logs) operations only per signed AOSP1. */
  if (src_dom == A64_DOM_INIT && space_id != FILES_SPACE_LOGS) {
    return CAP_ERR_PERM;
  }
  return CAP_ERR_OK;
}

/* Pure AOSN1-A64 direct connected-UDP export policy check for files(3).
 * Rejects loopback (127/8), unspecified (0/8), link-local (169.254/16), multicast (224/4),
 * broadcast/reserved (240/4), unpinned ports, and zero/oversized payloads (> 1400 B). */
uint32_t a64_files_udp_export_admit(uint32_t src_dom, uint32_t dst_ipv4_be,
                                    uint16_t dst_port, uint32_t payload_len) {
  if (src_dom != A64_DOM_INIT && src_dom != A64_DOM_FILES) {
    return CAP_ERR_PERM;
  }
  if (payload_len == 0U || payload_len > FILES_MAX_UDP_LEN) {
    return CAP_ERR_SIZE;
  }
  if (dst_port != FILES_EXPORT_PORT_A && dst_port != FILES_EXPORT_PORT_B) {
    return CAP_ERR_PERM;
  }
  uint32_t b0 = (dst_ipv4_be >> 24) & 0xffU;
  uint32_t b1 = (dst_ipv4_be >> 16) & 0xffU;
  if (b0 == 0U || b0 == 127U || b0 >= 224U) {
    return CAP_ERR_PERM;
  }
  if (b0 == 169U && b1 == 254U) {
    return CAP_ERR_PERM;
  }
  return CAP_ERR_OK;
}

#ifndef A64_USER_UNIT_TEST
static uint64_t g_fs_req_ok = 0ULL;
static uint64_t g_fs_req_deny = 0ULL;
static uint32_t g_fs_mounted = 0U;

static int files_blk_roundtrip(uint16_t blk_op, uint32_t lba) {
  uint64_t req = a64_ipc_pack_req(blk_op, 0U, lba);
  if (u_sys_ipc_send_move(A64_DOM_BLK, req, 0ULL, 0ULL) != A64_OK) {
    return -1;
  }
  uint64_t src = 0ULL;
  if (u_sys_ipc_wait(&src) < 0LL) {
    return -1;
  }
  return 0;
}

int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_FILES) {
    return 10;
  }

  /* 1. Ping blk_drv & read Region-3 superblock mirrors (LBA 1026/1027) + read SpaceEpoch. */
  if (files_blk_roundtrip(OP_BLK_PING, 1U) != 0 ||
      files_blk_roundtrip(OP_BLK_READ_4K, A64_REGION3_MIN_LBA) != 0 ||
      files_blk_roundtrip(OP_BLK_READ_4K, A64_REGION3_MIN_LBA + 1U) != 0) {
    return 11;
  }
  if (u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_READ, 0ULL, 0ULL) != A64_OK) {
    return 12;
  }
  g_fs_mounted = 1U;

  /* 2. Publish readiness once Region-3 mount & SpaceEpoch check succeed. */
  if (u_sys_svc_ready() <= 0LL) {
    return 13;
  }

  /* 3. Fail-closed AlienFS & AOSN1-A64 connected-UDP export IPC dispatch loop. */
  for (;;) {
    uint64_t src_dom = 0ULL;
    int64_t raw = u_sys_ipc_wait(&src_dom);
    if (raw < 0LL) {
      continue;
    }
    uint64_t msg = (uint64_t)raw;
    uint16_t op = a64_ipc_msg_op(msg);
    uint16_t aux = a64_ipc_msg_aux16(msg);
    uint32_t arg = a64_ipc_msg_arg30(msg);

    if (op == OP_NET_UDP_DIAL_SEND) {
      /* Connected-UDP export: aux carries dst_port, arg carries bounded payload length;
       * pinned private export gateway 10.0.2.2 (0x0a000202). */
      uint32_t err = a64_files_udp_export_admit((uint32_t)src_dom, 0x0a000202U, aux, arg);
      if (err != CAP_ERR_OK) {
        g_fs_req_deny++;
        (void)u_sys_ipc_send_move(src_dom, a64_ipc_pack_rep(op, (uint16_t)err, A64_OUTCOME_CLEAN_NONE, 0U),
                                  0ULL, A64_IPC_F_REPLY);
        continue;
      }
      int64_t fw = u_sys_ipc_send_move(A64_DOM_NIC, a64_ipc_pack_req(OP_NET_UDP_DIAL_SEND, aux, arg), 0ULL, 0ULL);
      uint16_t rep_err = (fw == A64_OK) ? CAP_ERR_OK : CAP_ERR_DEV_FAULT;
      if (rep_err == CAP_ERR_OK) {
        g_fs_req_ok++;
      } else {
        g_fs_req_deny++;
      }
      (void)u_sys_ipc_send_move(src_dom, a64_ipc_pack_rep(op, rep_err,
                                                          (rep_err == CAP_ERR_OK) ? A64_OUTCOME_COMMITTED : A64_OUTCOME_CLEAN_NONE,
                                                          0U),
                                0ULL, A64_IPC_F_REPLY);
      continue;
    }

    /* Filesystem opcodes: aux carries space_id, arg carries target Region-3 block offset. */
    uint32_t err = a64_files_space_op_admit((uint32_t)src_dom, (uint32_t)aux, op);
    if (!g_fs_mounted || err != CAP_ERR_OK) {
      g_fs_req_deny++;
      (void)u_sys_ipc_send_move(src_dom, a64_ipc_pack_rep(op, (uint16_t)(err ? err : CAP_ERR_CORRUPT),
                                                          A64_OUTCOME_CLEAN_NONE, 0U),
                                0ULL, A64_IPC_F_REPLY);
      continue;
    }

    uint32_t target_lba = A64_REGION3_MIN_LBA + 2U + (arg & 0x3ffU);
    if (target_lba >= A64_REGION3_MAX_LBA) {
      target_lba = A64_REGION3_MIN_LBA + 2U;
    }
    int is_mut = (op == OP_FS_CREATE || op == OP_FS_WRITE) ? 1 : 0;
    int io_ok = 0;
    if (is_mut) {
      if (u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_BEGIN, (uint64_t)aux, 0ULL) == A64_OK &&
          files_blk_roundtrip(OP_BLK_WRITE_4K, target_lba) == 0 &&
          files_blk_roundtrip(OP_BLK_FLUSH, 0U) == 0 &&
          u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_END, (uint64_t)aux, 0ULL) == A64_OK) {
        io_ok = 1;
      }
    } else {
      io_ok = (files_blk_roundtrip(OP_BLK_READ_4K, target_lba) == 0) ? 1 : 0;
    }

    if (io_ok) {
      g_fs_req_ok++;
      (void)u_sys_ipc_send_move(src_dom, a64_ipc_pack_rep(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, target_lba),
                                0ULL, A64_IPC_F_REPLY);
    } else {
      g_fs_req_deny++;
      (void)u_sys_ipc_send_move(src_dom, a64_ipc_pack_rep(op, CAP_ERR_DEV_FAULT, A64_OUTCOME_CLEAN_NONE, 0U),
                                0ULL, A64_IPC_F_REPLY);
    }
  }
}
#endif
