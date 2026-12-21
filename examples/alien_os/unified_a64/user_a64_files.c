/* examples/alien_os/unified_a64/user_a64_files.c -- Razor-thin freestanding EM_AARCH64 EL0 SVC #0
 * shell shared by all 4 Capstone EL0 services (init=0, blk=1, files=2, nic=3 via A64_EL0_SVC_ID).
 * All AOSP1/IFC/AOSKBLK1/AOSN1-A64/IPC/supervision/page-zeroing live in a64_os_user_leaves.aln. */
#include "user_a64_rt.h"

extern int64_t aos_a64_zero_page(uint8_t *buf, uint64_t blen);
extern int64_t aos_a64_files_handle_ctl(uint8_t *st, uint64_t slen, const uint8_t *sec,
                                        uint64_t seclen, int64_t hdr, int64_t arg);
extern int64_t aos_a64_el0_files_req_step(uint8_t *st, uint64_t slen, uint8_t *io_sec,
                                          uint64_t ilen, uint8_t *cmd, uint64_t clen);
#ifndef A64_USER_UNIT_TEST
extern int64_t aos_a64_el0_init_step(uint8_t *cmd, uint64_t clen);
extern int64_t aos_a64_el0_blk_step(uint8_t *work, uint64_t wlen, uint8_t *cmd, uint64_t clen);
extern int64_t aos_a64_el0_nic_step(uint8_t *txf, uint64_t tlen, uint8_t *plan, uint64_t plen,
                                    uint8_t *cmd, uint64_t clen);
extern int64_t aos_a64_el0_files_main_step(uint8_t *st, uint64_t slen, uint8_t *io_sec,
                                           uint64_t ilen, uint8_t *cmd, uint64_t clen);
#endif

#ifndef A64_EL0_SVC_ID
#define A64_EL0_SVC_ID 2
#endif

static void el0_exec_cmd(uint64_t cmd[16]) {
  if (cmd[0] == 1ULL) {
    cmd[6] =
        (uint64_t)a64_svc6_x2(cmd[1], cmd[2], cmd[3], cmd[4], cmd[5], 0ULL, 0ULL, &cmd[7], &cmd[8]);
  } else if (cmd[0] == 2ULL) {
    u_cpu_yield();
  } else if (cmd[0] == 3ULL && cmd[1] != 0ULL) {
    (void)aos_a64_zero_page((uint8_t *)(uintptr_t)cmd[1], A64_AOSKBLK1_SECTOR_BYTES);
  }
}

#if defined(A64_USER_UNIT_TEST) || A64_EL0_SVC_ID == 2
typedef struct {
  uint64_t req_ok, req_deny, active_fresh_gen, last_rep;
  uint32_t mounted, store_fenced, io_sec_mapped, last_out_sinks;
  uint8_t body[2376];
} a64_files_state_t;

_Static_assert(sizeof(a64_files_state_t) == 2424U && offsetof(a64_files_state_t, last_rep) == 24U &&
                   offsetof(a64_files_state_t, mounted) == 32U &&
                   offsetof(a64_files_state_t, store_fenced) == 36U &&
                   offsetof(a64_files_state_t, io_sec_mapped) == 40U &&
                   offsetof(a64_files_state_t, last_out_sinks) == 44U,
               "a64_files_state_t header ABI must match a64_os_user_leaves.aln");

static a64_files_state_t g_fs __attribute__((used)) = {.store_fenced = 1U, .io_sec_mapped = 1U};

#ifdef A64_USER_UNIT_TEST
extern int64_t aos_a64_mock_svc_hook(uint8_t *ctl, uint64_t clen, uint8_t *dst, uint64_t dlen,
                                     const uint8_t *bsec, uint64_t blen);

typedef struct {
  uint32_t svc_calls, blk_err, ebusy_left, bad_rep;
  uint64_t blk_sec;
  uint32_t last_op, _pad;
  uint64_t last_va, io[7];
} a64_svc_ctl_t;

_Static_assert(
    sizeof(a64_svc_ctl_t) == 96U && offsetof(a64_svc_ctl_t, svc_calls) == 0U &&
        offsetof(a64_svc_ctl_t, blk_err) == 4U && offsetof(a64_svc_ctl_t, ebusy_left) == 8U &&
        offsetof(a64_svc_ctl_t, bad_rep) == 12U && offsetof(a64_svc_ctl_t, blk_sec) == 16U &&
        offsetof(a64_svc_ctl_t, last_op) == 24U && offsetof(a64_svc_ctl_t, last_va) == 32U &&
        offsetof(a64_svc_ctl_t, io) == 40U,
    "a64_svc_ctl_t layout must match {host_test,user}_a64_*_abi.aln and a64_mock_leaves.aln");

static a64_svc_ctl_t g_sctl = {.last_op = 0x0400U};
static uint8_t g_fs_io_sec[A64_AOSKBLK1_SECTOR_BYTES] __attribute__((aligned(4096)));
#define FILES_IO_SEC() g_fs_io_sec

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3,
                          uint64_t a4, uint64_t a5, uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4;
  (void)a5;
  static uint8_t dummy[1] = {0U};
  g_sctl.io[0] = nr;
  g_sctl.io[1] = a0;
  g_sctl.io[2] = a1;
  g_sctl.io[3] = a2;
  g_sctl.io[4] = a3;
  uint8_t *dst = (nr == A64_SYS_IPC_SEND_MOVE && a0 == A64_DOM_BLK_ID && a2 != 0ULL)
                     ? (uint8_t *)(uintptr_t)a2
                     : dummy;
  const uint8_t *bsec =
      (g_sctl.blk_sec != 0ULL) ? (const uint8_t *)(uintptr_t)g_sctl.blk_sec : dummy;
  int64_t rc = aos_a64_mock_svc_hook((uint8_t *)&g_sctl, sizeof(g_sctl), dst,
                                     (dst != dummy) ? A64_AOSKBLK1_SECTOR_BYTES : 0ULL, bsec,
                                     (g_sctl.blk_sec != 0ULL) ? A64_AOSKBLK1_SECTOR_BYTES : 0ULL);
  if (out_x1 != NULL) {
    *out_x1 = g_sctl.io[5];
  }
  if (out_x2 != NULL) {
    *out_x2 = g_sctl.io[6];
  }
  return rc;
}

uint8_t *a64_files_buf(int which) {
  return (which == 0) ? (uint8_t *)&g_fs : (which == 1) ? g_fs_io_sec : (uint8_t *)&g_sctl;
}
#else
#define FILES_IO_SEC() ((uint8_t *)(uintptr_t)A64_U_HEAP_LO)
uint8_t *a64_files_buf(int which) { return (which == 0) ? (uint8_t *)&g_fs : FILES_IO_SEC(); }
#endif

uint32_t a64_files_handle_req(uint32_t src_dom, uint64_t src_gen, uint64_t msg,
                              const uint8_t *sec_opt, uint32_t sec_len, uint64_t *out_rep,
                              uint32_t *out_sinks) {
  static const uint8_t empty_sec[1] = {0U};
  uint8_t *io_sec = FILES_IO_SEC();
  uint64_t cmd[24] = {[10] = (sec_opt != NULL) ? 1ULL : 0ULL,
                      [11] = (uint64_t)(uintptr_t)io_sec,
                      [12] = src_dom,
                      [13] = src_gen,
                      [14] = msg};
  uint32_t err = 0U;
  for (;;) {
    (void)aos_a64_el0_files_req_step((uint8_t *)&g_fs, sizeof(g_fs), io_sec,
                                     A64_AOSKBLK1_SECTOR_BYTES, (uint8_t *)cmd, sizeof(cmd));
    if (cmd[0] == 0ULL) {
      err = (uint32_t)cmd[1];
      break;
    }
    if (cmd[0] == 5ULL) {
      err = (uint32_t)aos_a64_files_handle_ctl(
          (uint8_t *)&g_fs, sizeof(g_fs), sec_opt != NULL ? sec_opt : empty_sec,
          sec_opt != NULL ? (uint64_t)sec_len : 0ULL, (int64_t)cmd[1], (int64_t)cmd[2]);
      break;
    }
    el0_exec_cmd(cmd);
  }
  if (out_rep != NULL) {
    *out_rep = g_fs.last_rep;
  }
  if (out_sinks != NULL) {
    *out_sinks = g_fs.last_out_sinks;
  }
  return err;
}
#endif

#ifndef A64_USER_UNIT_TEST
#if A64_EL0_SVC_ID == 3
static uint8_t g_tx_frame[1536] __attribute__((used));
#endif
#if A64_EL0_SVC_ID != 2
static uint64_t g_el0_work[8] __attribute__((used));
#endif

int main(void) {
  uint64_t cmd[24] = {0};
#if A64_EL0_SVC_ID == 2
  uint8_t *io_sec = FILES_IO_SEC();
  cmd[11] = (uint64_t)(uintptr_t)io_sec;
#endif
  for (;;) {
#if A64_EL0_SVC_ID == 0
    (void)aos_a64_el0_init_step((uint8_t *)cmd, sizeof(cmd));
#elif A64_EL0_SVC_ID == 1
    (void)aos_a64_el0_blk_step((uint8_t *)g_el0_work, sizeof(g_el0_work), (uint8_t *)cmd,
                               sizeof(cmd));
#elif A64_EL0_SVC_ID == 3
    (void)aos_a64_el0_nic_step(g_tx_frame, sizeof(g_tx_frame), (uint8_t *)g_el0_work,
                               sizeof(g_el0_work), (uint8_t *)cmd, sizeof(cmd));
#else
    (void)aos_a64_el0_files_main_step((uint8_t *)&g_fs, sizeof(g_fs), io_sec,
                                      A64_AOSKBLK1_SECTOR_BYTES, (uint8_t *)cmd, sizeof(cmd));
#endif
    if (cmd[0] == 0ULL) {
      return (int)cmd[1];
    }
#if A64_EL0_SVC_ID == 2
    if (cmd[0] == 4ULL) {
      const uint8_t *csec = (cmd[4] != 0ULL) ? (const uint8_t *)(uintptr_t)cmd[4] : io_sec;
      (void)a64_files_handle_req((uint32_t)cmd[1], cmd[2], cmd[3], csec, A64_AOSKBLK1_SECTOR_BYTES,
                                 &cmd[6], NULL);
    } else
#endif
    {
      el0_exec_cmd(cmd);
    }
  }
}
#endif
