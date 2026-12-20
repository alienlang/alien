/* examples/alien_os/unified_a64/user_a64_files.c -- Freestanding EM_AARCH64 EL0 files service (DOM_FILES=3).
 * Thin syscall/IPC transport shell delegating AlienFS path/space/caller admission (AOSP1),
 * Section 2.2 per-domain IFC & store-fence state machine, AOSKBLK1 encrypted sector validation,
 * and AOSN1-A64 connected-UDP export policy to MIR-verified Typed Alien-S leaves (a64_os_user_leaves.aln). */
#include "user_a64_rt.h"

/* Compiled MIR-verified --strict-unpriv Typed Alien-S EL0 Files leaves (a64_os_user_leaves.aln). */
extern int64_t aos_a64_files_path_valid(const uint8_t *path, uint64_t len);
extern int64_t aos_a64_files_space_op_admit(int64_t src_dom, int64_t space_id, int64_t op);
extern int64_t aos_a64_files_udp_export_admit(int64_t src_dom, int64_t dst_ipv4_be,
                                              int64_t dst_port, int64_t payload_len);
extern int64_t aos_a64_files_ifc_admit(const uint8_t *args, uint64_t alen, uint8_t *out, uint64_t olen);
extern int64_t aos_a64_files_aoskblk1_check(const uint8_t *sec, uint64_t slen,
                                            int64_t active_fgen, int64_t req_exact,
                                            uint8_t *out, uint64_t olen);
extern int64_t aos_a64_files_state_init(uint8_t *st, uint64_t slen);
extern int64_t aos_a64_files_handle_ctl(uint8_t *st, uint64_t slen,
                                        const uint8_t *sec, uint64_t seclen,
                                        int64_t hdr, int64_t arg);
extern int64_t aos_a64_files_req_pre(uint8_t *st, uint64_t slen,
                                     int64_t src_dom, int64_t src_gen, int64_t msg);
extern int64_t aos_a64_files_req_post(uint8_t *st, uint64_t slen,
                                      uint8_t *io_sec, uint64_t iolen,
                                      int64_t src_dom, int64_t io_ok);

typedef struct {
  uint32_t valid;
  uint32_t space_id;
  uint32_t conf_cls;
  uint32_t sinks_mask;
  uint32_t lba;
  uint32_t is_fresh_ptr;
} a64_files_obj_meta_t;

typedef struct {
  uint64_t req_ok;
  uint64_t req_deny;
  uint64_t active_fresh_gen;
  uint64_t last_rep;
  uint32_t mounted;
  uint32_t store_fenced;
  uint32_t io_sec_mapped;
  uint32_t last_out_sinks;
  uint32_t plan_op;
  uint32_t plan_aux;
  uint32_t plan_arg;
  uint32_t plan_lba;
  uint32_t plan_next_hwm;
  uint32_t plan_resolved_sinks;
  uint32_t plan_is_fresh;
  uint32_t _pad;
  uint64_t aosk_tmp[5];
  a64_files_obj_meta_t objs[A64_FILES_MAX_OBJS];
  uint32_t dom_hwm[A64_FILES_MAX_DOMS];
  uint64_t dom_gen[A64_FILES_MAX_DOMS];
  uint32_t dom_sinks_ceil[A64_FILES_MAX_DOMS];
  uint32_t dom_eff_sinks[A64_FILES_MAX_DOMS];
  uint32_t dom_last_sinks[A64_FILES_MAX_DOMS];
} a64_files_state_t;

_Static_assert(sizeof(a64_files_obj_meta_t) == 24U && sizeof(a64_files_state_t) == 2424U &&
                 offsetof(a64_files_state_t, mounted) == 32U &&
                 offsetof(a64_files_state_t, store_fenced) == 36U &&
                 offsetof(a64_files_state_t, io_sec_mapped) == 40U &&
                 offsetof(a64_files_state_t, plan_op) == 48U &&
                 offsetof(a64_files_state_t, aosk_tmp) == 80U &&
                 offsetof(a64_files_state_t, objs) == 120U &&
                 offsetof(a64_files_state_t, dom_hwm) == 888U &&
                 offsetof(a64_files_state_t, dom_gen) == 1144U &&
                 offsetof(a64_files_state_t, dom_sinks_ceil) == 1656U &&
                 offsetof(a64_files_state_t, dom_eff_sinks) == 1912U &&
                 offsetof(a64_files_state_t, dom_last_sinks) == 2168U,
               "a64_files_state_t layout must match a64_os_user_leaves.aln");

/* Fail-closed pre-init defaults: store_fenced=1 and io_sec_mapped=1 even before state_init. */
static a64_files_state_t g_fs __attribute__((used)) = { .store_fenced = 1U, .io_sec_mapped = 1U };

#ifdef A64_USER_UNIT_TEST
static uint8_t g_fs_io_sec_backing[A64_AOSKBLK1_SECTOR_BYTES] __attribute__((aligned(4096)));
static inline uint8_t *files_io_sec_ptr(void) {
  return g_fs_io_sec_backing;
}
#else
/* On bare-metal EL0, the 4 KiB sector I/O page lives in the kernel-mapped EL0 heap window
 * [A64_U_HEAP_LO, A64_U_HEAP_HI) so SYS_IPC_SEND_MOVE(A64_IPC_F_MOVE_PAGE) moves it cleanly. */
static inline uint8_t *files_io_sec_ptr(void) {
  return (uint8_t *)(uintptr_t)A64_U_HEAP_LO;
}
#endif

int a64_files_path_valid(const uint8_t *path, uint32_t len) {
  if (path == NULL) {
    return 0;
  }
  return (int)aos_a64_files_path_valid(path, (uint64_t)len);
}

uint32_t a64_files_space_op_admit(uint32_t src_dom, uint32_t space_id, uint16_t op) {
  return (uint32_t)aos_a64_files_space_op_admit((int64_t)src_dom, (int64_t)space_id, (int64_t)op);
}

uint32_t a64_files_udp_export_admit(uint32_t src_dom, uint32_t dst_ipv4_be,
                                    uint16_t dst_port, uint32_t payload_len) {
  return (uint32_t)aos_a64_files_udp_export_admit((int64_t)src_dom, (int64_t)dst_ipv4_be,
                                                  (int64_t)dst_port, (int64_t)payload_len);
}

uint32_t a64_files_ifc_admit(uint16_t op, uint32_t conf_cls, uint32_t dom_hwm,
                             uint32_t dom_sinks_ceil, uint32_t req_sinks,
                             uint32_t store_fenced, uint32_t bitmap_ready,
                             uint32_t *out_hwm, uint32_t *out_sinks) {
  uint32_t args[8] = {
    (uint32_t)op, conf_cls, dom_hwm, dom_sinks_ceil, req_sinks, store_fenced, bitmap_ready, 0U
  };
  uint32_t out[2] = {0U, 0U};
  uint32_t err = (uint32_t)aos_a64_files_ifc_admit((const uint8_t *)args, sizeof(args),
                                                   (uint8_t *)out, sizeof(out));
  if (err == CAP_ERR_OK) {
    if (out_hwm != NULL) {
      *out_hwm = out[0];
    }
    if (out_sinks != NULL) {
      *out_sinks = out[1];
    }
  }
  return err;
}

uint32_t a64_files_aoskblk1_check(const uint8_t *sec, uint32_t sec_len,
                                  uint64_t active_fresh_gen, uint32_t require_exact_fresh,
                                  uint32_t *out_plen, uint64_t *out_fgen,
                                  uint64_t *out_bgen, uint32_t *out_bseq, uint32_t *out_wctr) {
  if (sec == NULL) {
    return CAP_ERR_ARG;
  }
  uint64_t out[5] = {0ULL, 0ULL, 0ULL, 0ULL, 0ULL};
  uint32_t err = (uint32_t)aos_a64_files_aoskblk1_check(sec, (uint64_t)sec_len,
                                                        (int64_t)active_fresh_gen,
                                                        (int64_t)require_exact_fresh,
                                                        (uint8_t *)out, sizeof(out));
  if (err == CAP_ERR_OK) {
    if (out_plen != NULL) {
      *out_plen = (uint32_t)out[0];
    }
    if (out_fgen != NULL) {
      *out_fgen = out[1];
    }
    if (out_bgen != NULL) {
      *out_bgen = out[2];
    }
    if (out_bseq != NULL) {
      *out_bseq = (uint32_t)out[3];
    }
    if (out_wctr != NULL) {
      *out_wctr = (uint32_t)out[4];
    }
  }
  return err;
}

void a64_files_state_init(void) {
  (void)aos_a64_files_state_init((uint8_t *)&g_fs, sizeof(g_fs));
  u_memset(files_io_sec_ptr(), 0, A64_AOSKBLK1_SECTOR_BYTES);
}

uint32_t a64_files_get_dom_hwm(uint32_t dom_id) {
  return (dom_id < A64_FILES_MAX_DOMS) ? g_fs.dom_hwm[dom_id] : 0U;
}

uint32_t a64_files_get_dom_eff_sinks(uint32_t dom_id) {
  return (dom_id < A64_FILES_MAX_DOMS) ? g_fs.dom_eff_sinks[dom_id] : 0U;
}

uint32_t a64_files_get_dom_last_sinks(uint32_t dom_id) {
  return (dom_id < A64_FILES_MAX_DOMS) ? g_fs.dom_last_sinks[dom_id] : 0U;
}

uint8_t *a64_files_io_sec_buf(void) {
  return files_io_sec_ptr();
}

uint32_t a64_files_get_io_sec_mapped(void) {
  return g_fs.io_sec_mapped;
}

uint32_t a64_files_get_store_fenced(void) {
  return g_fs.store_fenced;
}

uint32_t a64_files_get_mounted(void) {
  return g_fs.mounted;
}

static int files_blk_roundtrip_sec(uint16_t blk_op, uint32_t lba, uint8_t *io_buf, uint32_t io_len) {
  uint64_t win_va = 0ULL;
  uint64_t send_flags = 0ULL;
  int use_page_move = (blk_op == OP_BLK_READ_4K && io_buf != NULL &&
                       io_len == A64_AOSKBLK1_SECTOR_BYTES) ? 1 : 0;
  if (use_page_move) {
    if (g_fs.io_sec_mapped == 0U) {
      return -1;
    }
    u_memset(io_buf, 0, io_len);
    win_va = (uint64_t)(uintptr_t)io_buf;
    send_flags = A64_IPC_F_MOVE_PAGE;
  }
  if (u_sys_ipc_send_move(A64_DOM_BLK, a64_ipc_pack_req(blk_op, 0U, lba), win_va, send_flags) != A64_OK) {
    return -1;
  }
  if (use_page_move) {
    g_fs.io_sec_mapped = 0U;
  }
  uint64_t src_word = 0ULL;
  uint64_t rx_page_va = 0ULL;
  int64_t rep = A64_EBUSY;
  for (uint32_t tries = 0U; tries < 1024U; tries++) {
    src_word = 0ULL;
    rx_page_va = 0ULL;
    rep = u_sys_ipc_wait_reply(A64_DOM_BLK, win_va, &src_word, &rx_page_va);
    if (rep != A64_EBUSY) {
      break;
    }
    u_cpu_yield();
  }
  if (rep < 0LL) {
    return -1;
  }
  if (use_page_move && rx_page_va == win_va) {
    g_fs.io_sec_mapped = 1U;
  } else if (rx_page_va != 0ULL) {
    (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
  }
  uint64_t urep = (uint64_t)rep;
  if (src_word == 0ULL || A64_IPC_SRC_DOM(src_word) != A64_DOM_BLK ||
      A64_IPC_SRC_GEN(src_word) == 0ULL || (urep & A64_IPC_MSG_IS_REPLY) == 0ULL ||
      a64_ipc_msg_op(urep) != blk_op || a64_ipc_rep_err(urep) != CAP_ERR_OK) {
    return -1;
  }
  return (use_page_move && rx_page_va != win_va) ? -1 : 0;
}

/* Live Files IPC request dispatcher: pure policy, IFC, and AOSKBLK1 transitions run in
 * Typed Alien-S leaves; C performs only EL0 syscall I/O (SpaceEpoch, blk_drv, nic_drv). */
uint32_t a64_files_handle_req(uint32_t src_dom, uint64_t src_gen, uint64_t msg,
                              const uint8_t *sec_opt, uint32_t sec_len,
                              uint64_t *out_rep, uint32_t *out_sinks) {
  if (out_sinks != NULL) {
    *out_sinks = 0U;
  }
  /* Delegate Section 2.2 IFC + L-4 sink intersection (FILES_SINK_NET_EXP intersection prevents
   * taint laundering across domains; effective sinks are enforced on every write) to the verified leaf. */
  int64_t act = aos_a64_files_req_pre((uint8_t *)&g_fs, sizeof(g_fs),
                                      (int64_t)src_dom, (int64_t)src_gen, (int64_t)msg);
  uint32_t err = CAP_ERR_OK;
  if (act == 0LL) {
    err = a64_ipc_rep_err(g_fs.last_rep);
  } else if (act == 4LL) {
    static const uint8_t empty_sec[1] = {0U};
    int64_t hdr = (int64_t)src_dom | ((int64_t)g_fs.plan_op << 16) | ((int64_t)g_fs.plan_aux << 32);
    int64_t ctl_arg = (g_fs.plan_op == OP_FS_CTL_MOUNT_SEAL && sec_opt == NULL)
                        ? -1LL : (int64_t)g_fs.plan_arg;
    err = (uint32_t)aos_a64_files_handle_ctl((uint8_t *)&g_fs, sizeof(g_fs),
                                             sec_opt != NULL ? sec_opt : empty_sec,
                                             sec_opt != NULL ? (uint64_t)sec_len : 0ULL,
                                             hdr, ctl_arg);
  } else {
    int io_ok = 0;
    uint8_t *io_sec = files_io_sec_ptr();
    if (act == 1LL) {
      io_ok = (u_sys_ipc_send_move(A64_DOM_NIC,
                                   a64_ipc_pack_req(OP_NET_UDP_DIAL_SEND,
                                                    (uint16_t)g_fs.plan_aux, g_fs.plan_arg),
                                   0ULL, 0ULL) == A64_OK) ? 1 : 0;
    } else if (act == 2LL) {
      io_ok = (u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_BEGIN, (uint64_t)g_fs.plan_aux, 0ULL) == A64_OK &&
               files_blk_roundtrip_sec(OP_BLK_WRITE_4K, g_fs.plan_lba, NULL, 0U) == 0 &&
               files_blk_roundtrip_sec(OP_BLK_FLUSH, 0U, NULL, 0U) == 0 &&
               u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_END, (uint64_t)g_fs.plan_aux, 0ULL) == A64_OK)
              ? 1 : 0;
    } else if (act == 3LL) {
      io_ok = (files_blk_roundtrip_sec(OP_BLK_READ_4K, g_fs.plan_lba,
                                       io_sec, A64_AOSKBLK1_SECTOR_BYTES) == 0) ? 1 : 0;
    }
    err = (uint32_t)aos_a64_files_req_post((uint8_t *)&g_fs, sizeof(g_fs),
                                           io_sec, A64_AOSKBLK1_SECTOR_BYTES,
                                           (int64_t)src_dom, (int64_t)io_ok);
  }
  if (out_rep != NULL) {
    *out_rep = g_fs.last_rep;
  }
  if (out_sinks != NULL) {
    *out_sinks = g_fs.last_out_sinks;
  }
  return err;
}

#ifndef A64_USER_UNIT_TEST
int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_FILES) {
    return 10;
  }
  a64_files_state_init();
  uint8_t *io_sec = files_io_sec_ptr();

  /* 1. Ping blk_drv & read Region-3 superblock mirrors (LBA 1026/1027) + read SpaceEpoch. */
  if (files_blk_roundtrip_sec(OP_BLK_PING, 1U, NULL, 0U) != 0 ||
      files_blk_roundtrip_sec(OP_BLK_READ_4K, A64_REGION3_MIN_LBA,
                              io_sec, A64_AOSKBLK1_SECTOR_BYTES) != 0 ||
      files_blk_roundtrip_sec(OP_BLK_READ_4K, A64_REGION3_MIN_LBA + 1U,
                              io_sec, A64_AOSKBLK1_SECTOR_BYTES) != 0) {
    return 11;
  }
  if (u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_READ, 0ULL, 0ULL) != A64_OK) {
    return 12;
  }

  /* 2. Publish readiness once Region-3 probes & SpaceEpoch check succeed.
   * Store remains fenced/unmounted until privileged KERNEL OP_FS_CTL_MOUNT_SEAL succeeds. */
  if (u_sys_svc_ready() <= 0LL) {
    return 13;
  }

  /* 3. Fail-closed AlienFS & AOSN1-A64 IPC dispatch loop routed strictly through a64_files_handle_req. */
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
    const uint8_t *ctl_sec = (rx_page_va != 0ULL) ? (const uint8_t *)(uintptr_t)rx_page_va : io_sec;
    uint64_t rep_msg = 0ULL;
    uint32_t resolved_sinks = 0U;
    (void)a64_files_handle_req(src_dom, src_gen, msg, ctl_sec, A64_AOSKBLK1_SECTOR_BYTES,
                               &rep_msg, &resolved_sinks);
    if (rx_page_va != 0ULL && rx_page_va != (uint64_t)(uintptr_t)io_sec) {
      u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
      (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
    }
    (void)u_sys_ipc_send_move((uint64_t)src_dom, rep_msg, 0ULL, A64_IPC_F_REPLY);
  }
}
#endif
