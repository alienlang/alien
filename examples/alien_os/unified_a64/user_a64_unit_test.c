/* examples/alien_os/unified_a64/user_a64_unit_test.c -- Live EM_AARCH64 qemu-aarch64 unit harness
 * exercising:
 *   1. Pure policy, admission, path, and AOSN1-A64 UDP framing of all 4 EL0 services
 *   2. Section 2.2 IFC admission + AOSKBLK1 encrypted sector header framing (incl. flags, block_gen,
 *      and R9-01(b) fresh-pointer vs retained-block semantics) in user_a64_files.c
 *   3. Direct live a64_files_handle_req dispatch (Files-owned object metadata, per-domain sink
 *      ceilings, per-domain (dom_id, dom_gen) HWM + respawn reset, store-fence & mount-seal control
 *      ops, and live AOSKBLK1 read validation)
 *   4. Real AArch64 C-PQ1 FIPS 204 ML-DSA-65 verification (cap_mldsa65_verify linked from
 *      crypto-owner's mldsa65-leaf.a64.S) + NEG-13 negatives via shared capstone_a64_sigblk.h
 *      against a real packed CAPSTONE-A64-V1 disk image (AOSU1_wire + SigBlock). */
#define A64_USER_UNIT_TEST 1
#include "user_a64_rt.h"
#include "capstone_a64_sigblk.h"
#include "cap_mldsa65_verify.h"
#include "pq_a64_fixture.h"

/* Syscall hook for live a64_files_handle_req execution under qemu-aarch64 unit tests.
 * Simulates blk_drv IPC data-window reply population into g_fs_io_sec on OP_BLK_READ_4K. */
static uint32_t g_unit_svc_calls = 0U;
static const uint8_t *g_unit_blk_reply_sec = NULL;
static uint32_t g_unit_blk_reply_err = CAP_ERR_OK;
static uint16_t g_unit_blk_last_op = OP_BLK_READ_4K;
static uint64_t g_unit_blk_last_va = 0ULL;
static uint32_t g_unit_blk_ebusy_left = 0U;
static uint32_t g_unit_blk_bad_reply_mode = 0U; /* 1=wrong op, 2=missing reply bit, 3=src_word=0, 4=missing x2 page */

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4; (void)a5;
  g_unit_svc_calls++;
  if (out_x1 != NULL) {
    *out_x1 = 0ULL;
  }
  if (out_x2 != NULL) {
    *out_x2 = 0ULL;
  }
  if (nr == A64_SYS_IPC_SEND_MOVE && a0 == (uint64_t)A64_DOM_BLK) {
    uint16_t op = a64_ipc_msg_op(a1);
    g_unit_blk_last_op = op;
    g_unit_blk_last_va = 0ULL;
    if (op == OP_BLK_READ_4K && a2 != 0ULL) {
      if ((a3 & A64_IPC_F_MOVE_PAGE) == 0ULL) {
        return A64_EINVAL;
      }
      g_unit_blk_last_va = a2;
      if (g_unit_blk_reply_sec != NULL && g_unit_blk_reply_err == CAP_ERR_OK) {
        u_memcpy((uint8_t *)(uintptr_t)a2, g_unit_blk_reply_sec, A64_AOSKBLK1_SECTOR_BYTES);
      }
    }
    return 0LL;
  }
  if (nr == A64_SYS_IPC_WAIT) {
    if (g_unit_blk_ebusy_left > 0U) {
      g_unit_blk_ebusy_left--;
      return A64_EBUSY;
    }
    if (out_x1 != NULL) {
      *out_x1 = (g_unit_blk_bad_reply_mode == 3U) ? 0ULL : A64_IPC_SRC_PACK(A64_DOM_BLK, 1ULL);
    }
    if (out_x2 != NULL) {
      *out_x2 = (g_unit_blk_bad_reply_mode == 4U) ? 0ULL : g_unit_blk_last_va;
    }
    uint32_t oc = (g_unit_blk_reply_err == CAP_ERR_OK)
                    ? (uint32_t)A64_OUTCOME_COMMITTED
                    : (uint32_t)A64_OUTCOME_CLEAN_NONE;
    uint16_t rep_op = (g_unit_blk_bad_reply_mode == 1U) ? OP_BLK_PING : g_unit_blk_last_op;
    uint64_t rep = a64_ipc_pack_rep(rep_op, (uint16_t)g_unit_blk_reply_err, oc, 0U);
    if (g_unit_blk_bad_reply_mode == 2U) {
      rep &= ~A64_IPC_MSG_IS_REPLY;
    }
    return (int64_t)rep;
  }
  return 0LL;
}

extern uint32_t a64_init_fault_policy(uint32_t fault_dom, uint32_t nic_respawns, uint32_t max_respawns);
extern uint32_t a64_blk_admit_request(uint32_t src_dom, uint16_t op, uint32_t lba);
extern int      a64_files_path_valid(const uint8_t *path, uint32_t len);
extern uint32_t a64_files_space_op_admit(uint32_t src_dom, uint32_t space_id, uint16_t op);
extern uint32_t a64_files_udp_export_admit(uint32_t src_dom, uint32_t dst_ipv4_be,
                                           uint16_t dst_port, uint32_t payload_len);
extern uint32_t a64_files_ifc_admit(uint16_t op, uint32_t conf_cls, uint32_t dom_hwm,
                                    uint32_t dom_sinks_ceil, uint32_t req_sinks,
                                    uint32_t store_fenced, uint32_t bitmap_ready,
                                    uint32_t *out_hwm, uint32_t *out_sinks);
extern uint32_t a64_files_aoskblk1_check(const uint8_t *sec, uint32_t sec_len,
                                         uint64_t active_fresh_gen,
                                         uint32_t require_exact_fresh,
                                         uint32_t *out_plen, uint64_t *out_fgen,
                                         uint64_t *out_bgen,
                                         uint32_t *out_bseq, uint32_t *out_wctr);
extern void     a64_files_state_init(void);
extern uint32_t a64_files_get_dom_hwm(uint32_t dom_id);
extern uint32_t a64_files_get_dom_eff_sinks(uint32_t dom_id);
extern uint32_t a64_files_get_dom_last_sinks(uint32_t dom_id);
extern uint8_t *a64_files_io_sec_buf(void);
extern uint32_t a64_files_get_io_sec_mapped(void);
extern uint32_t a64_files_get_store_fenced(void);
extern uint32_t a64_files_get_mounted(void);
extern uint32_t a64_files_handle_req(uint32_t src_dom, uint64_t src_gen, uint64_t msg,
                                     const uint8_t *sec_opt, uint32_t sec_len,
                                     uint64_t *out_rep, uint32_t *out_sinks);
extern uint32_t a64_nic_admit_ipc(uint32_t src_dom, uint16_t op);
extern uint16_t a64_nic_ipv4_checksum(const uint8_t *hdr, uint32_t len);
extern uint32_t a64_nic_build_udp_frame(uint8_t *out, uint32_t out_cap,
                                        uint32_t src_ip_be, uint32_t dst_ip_be,
                                        uint16_t src_port, uint16_t dst_port,
                                        const uint8_t *payload, uint32_t payload_len);

static void linux_write(const char *s, uint64_t len) {
  register uint64_t x0 __asm__("x0") = 1ULL;
  register uint64_t x1 __asm__("x1") = (uint64_t)(uintptr_t)s;
  register uint64_t x2 __asm__("x2") = len;
  register uint64_t x8 __asm__("x8") = 64ULL; /* __NR_write */
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}

static void linux_exit(uint64_t code) {
  register uint64_t x0 __asm__("x0") = code;
  register uint64_t x8 __asm__("x8") = 94ULL; /* __NR_exit_group */
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8) : "memory");
  for (;;) {}
}

static uint32_t g_checks = 0U;
static uint8_t  g_frame[256];
static uint8_t  g_aosk_sec[A64_AOSKBLK1_SECTOR_BYTES];
static uint8_t  g_pq_scratch[CAP_MLDSA65_SCRATCH_MAX_ZERO] __attribute__((aligned(4096)));
static uint8_t  g_pq_msg_sig[A64_SIGBLK_PQ_INPUT_BYTES];
static uint8_t  g_multi_sigblk[1U + 3U * 3405U];

#define CHK(cond, code) do { \
  g_checks++; \
  if (!(cond)) { linux_exit((uint64_t)(code)); } \
} while (0)

static int buf_all_byte(const uint8_t *p, uint32_t n, uint8_t want) {
  for (uint32_t i = 0U; i < n; i++) {
    if (p[i] != want) {
      return 0;
    }
  }
  return 1;
}

/* Uses shared capstone_a64_sigblk.h helpers to mirror kernel_a64.c a64_stage1_verify_hybrid_pq
 * return semantics (-14 framing, -15 order/dup, -122 PQ sig, -17 missed threshold, 0 ok). */
static int64_t sigblock_verify_pq_aligned(const uint8_t *sigblk, uint64_t sigblk_len,
                                          const uint8_t aosu1_hash[32],
                                          uint8_t *scratch, uint64_t scratch_len,
                                          uint64_t *out_n_valid) {
  if (out_n_valid != NULL) {
    *out_n_valid = 0ULL;
  }
  if (aosu1_hash == NULL) {
    return A64_SIGBLK_ERR_FRAME;
  }
  int64_t f_rc = a64_sigblk_check_framing_and_order(sigblk, sigblk_len);
  if (f_rc != A64_SIGBLK_OK) {
    return f_rc;
  }
  uint8_t sig_cnt = sigblk[0];
  uint8_t stmt[A64_SIGBLK_STMT_BYTES];
  a64_sigblk_build_stmt(aosu1_hash, stmt);

  uint64_t prev_ord = 0ULL;
  uint64_t n_valid = 0ULL;
  int saw_pq_fail = 0;
  int order_ok = 1;
  for (uint32_t i = 0U; i < (uint32_t)sig_cnt; i++) {
    const uint8_t *ent = sigblk + 1U + (uint64_t)i * A64_SIGBLK_ENTRY_BYTES;
    uint64_t ord_id = a64_sigblk_next_ordinal(sigblk, i, prev_ord);
    if (ord_id <= prev_ord) {
      order_ok = 0;
    }
    prev_ord = ord_id;

    uint64_t is_known = 0ULL;
    uint64_t is_rel = 0ULL;
    a64_sigblk_classify_key(ent, PQ_FIX_KEY_ID, CAP_A64_AOST1_PLAT_KEY_ID,
                            &is_known, &is_rel);
    if (is_known == 1ULL && is_rel == 1ULL) {
      a64_sigblk_build_pq_input(stmt, ent + 96U, g_pq_msg_sig);
      int64_t rc = cap_mldsa65_verify(PQ_FIX_ML_PK, CAP_MLDSA65_PK_BYTES,
                                      g_pq_msg_sig, sizeof(g_pq_msg_sig),
                                      scratch, scratch_len);
      if (rc == 0LL) {
        n_valid++;
      } else {
        saw_pq_fail = 1;
      }
    }
  }
  int64_t admit = (order_ok && !saw_pq_fail && n_valid >= 1ULL) ? 1LL : 0LL;
  int64_t rc = a64_sigblk_finalize_rc(admit, saw_pq_fail, 0);
  if (rc == A64_SIGBLK_OK && out_n_valid != NULL) {
    *out_n_valid = n_valid;
  }
  return rc;
}

static void init_valid_aosk_sector(uint8_t sec[A64_AOSKBLK1_SECTOR_BYTES],
                                   uint16_t flags, uint32_t plen, uint64_t fgen,
                                   uint64_t bgen, uint32_t bseq, uint32_t wctr) {
  u_memset(sec, 0, A64_AOSKBLK1_SECTOR_BYTES);
  sec[0] = 'A'; sec[1] = 'O'; sec[2] = 'S'; sec[3] = 'K';
  sec[4] = 'B'; sec[5] = 'L'; sec[6] = 'K'; sec[7] = '1';
  u_wr16_le(sec, 0x08U, A64_AOSKBLK1_VERSION);
  u_wr16_le(sec, 0x0aU, flags);
  u_wr32_le(sec, 0x0cU, plen);
  u_wr64_le(sec, 0x10U, fgen);
  u_wr64_le(sec, 0x18U, bgen);
  u_wr32_le(sec, 0x20U, bseq);
  u_wr32_le(sec, 0x24U, wctr);
  sec[0x28] = 'A'; sec[0x29] = 'A'; sec[0x2a] = 'D'; sec[0x2b] = '1';
  u_wr32_le(sec, 0x2cU, 0U);
}

static void run_ifc_and_aoskblk1_checks(void) {
  /* 5. Section 2.2 IFC admission checks (user_a64_files.c) */
  uint32_t out_hwm = 99U;
  uint32_t out_sinks = 99U;
  CHK(a64_files_ifc_admit(OP_FS_READ, 2U, 0U, 0x1fU, 0x05U, 0U, 1U, &out_hwm, &out_sinks) == CAP_ERR_OK, 90);
  CHK(out_hwm == 2U && out_sinks == 0x05U, 91);
  CHK(a64_files_ifc_admit(OP_FS_READ, 0U, 2U, 0x1fU, 0x01U, 0U, 1U, &out_hwm, &out_sinks) == CAP_ERR_OK, 92);
  CHK(out_hwm == 2U && out_sinks == 0x01U, 93);
  CHK(a64_files_ifc_admit(OP_FS_WRITE, 2U, 2U, 0x07U, 0x05U, 0U, 1U, &out_hwm, &out_sinks) == CAP_ERR_OK, 94);
  CHK(out_hwm == 2U && out_sinks == 0x05U, 95);
  CHK(a64_files_ifc_admit(OP_FS_CREATE, 3U, 2U, 0x07U, 0x07U, 0U, 1U, &out_hwm, &out_sinks) == CAP_ERR_OK, 96);
  CHK(a64_files_ifc_admit(OP_FS_WRITE, 1U, 2U, 0x3fU, 0x01U, 0U, 1U, &out_hwm, &out_sinks) == CAP_ERR_PERM, 97);
  CHK(a64_files_ifc_admit(OP_FS_CREATE, 0U, 1U, 0x3fU, 0x01U, 0U, 1U, &out_hwm, &out_sinks) == CAP_ERR_PERM, 98);
  CHK(a64_files_ifc_admit(OP_FS_READ, 1U, 0U, 0x05U, 0x07U, 0U, 1U, NULL, NULL) == CAP_ERR_RIGHTS, 99);
  CHK(a64_files_ifc_admit(OP_FS_WRITE, 2U, 1U, 0x04U, 0x01U, 0U, 1U, NULL, NULL) == CAP_ERR_RIGHTS, 100);
  CHK(a64_files_ifc_admit(OP_FS_READ, 0U, 0U, 0x3fU, 0x01U, 1U, 1U, NULL, NULL) == CAP_ERR_STATE, 101);
  CHK(a64_files_ifc_admit(OP_FS_WRITE, 1U, 0U, 0x3fU, 0x01U, 1U, 1U, NULL, NULL) == CAP_ERR_STATE, 102);
  CHK(a64_files_ifc_admit(OP_FS_STAT, 0U, 0U, 0x3fU, 0x00U, 0U, 0U, NULL, NULL) == CAP_ERR_STATE, 103);
  CHK(a64_files_ifc_admit(OP_FS_LIST, 0U, 0U, 0x3fU, 0x00U, 0U, 0U, NULL, NULL) == CAP_ERR_STATE, 104);
  CHK(a64_files_ifc_admit(OP_FS_READ, 4U, 0U, 0x3fU, 0x01U, 0U, 1U, NULL, NULL) == CAP_ERR_ARG, 105);
  CHK(a64_files_ifc_admit(OP_FS_READ, 0U, 4U, 0x3fU, 0x01U, 0U, 1U, NULL, NULL) == CAP_ERR_ARG, 106);
  CHK(a64_files_ifc_admit(OP_FS_READ, 0U, 0U, 64U, 0x01U, 0U, 1U, NULL, NULL) == CAP_ERR_ARG, 107);
  CHK(a64_files_ifc_admit(OP_FS_READ, 0U, 0U, 0x3fU, 64U, 0U, 1U, NULL, NULL) == CAP_ERR_ARG, 108);
  CHK(a64_files_ifc_admit(0x9999U, 0U, 0U, 0x3fU, 0x01U, 0U, 1U, NULL, NULL) == CAP_ERR_NOSYS, 109);

  /* 6. AOSKBLK1 encrypted sector header framing checks (L2: flags, block_gen, R9-01(b) retained vs fresh) */
  uint32_t out_plen = 0U, out_bseq = 0U, out_wctr = 0U;
  uint64_t out_fgen = 0ULL, out_bgen = 0ULL;
  uint64_t active_fgen = 42ULL;
  init_valid_aosk_sector(g_aosk_sec, A64_AOSKBLK1_FLAG_SUPERBLOCK, 4032U,
                         active_fgen, 42ULL, (1U << 24) - 1U, (1U << 24) - 1U);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U,
                               &out_plen, &out_fgen, &out_bgen, &out_bseq, &out_wctr) == CAP_ERR_OK, 110);
  CHK(out_plen == 4032U && out_fgen == active_fgen && out_bgen == 42ULL &&
      out_bseq == ((1U << 24) - 1U) && out_wctr == ((1U << 24) - 1U), 111);
  /* Retained immutable block (require_exact_fresh == 0): fgen < active_fgen && bgen <= fgen admitted! */
  init_valid_aosk_sector(g_aosk_sec, 0U, 512U, 10ULL, 7ULL, 3U, 9U);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 0U,
                               &out_plen, &out_fgen, &out_bgen, &out_bseq, &out_wctr) == CAP_ERR_OK, 112);
  CHK(out_plen == 512U && out_fgen == 10ULL && out_bgen == 7ULL && out_bseq == 3U && out_wctr == 9U, 113);
  /* Same retained block rejected when require_exact_fresh == 1 -> CAP_ERR_AOSK_STALE */
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U,
                               NULL, NULL, NULL, NULL, NULL) == CAP_ERR_AOSK_STALE, 114);
  /* Negative: reserved flags bits non-zero -> CAP_ERR_CORRUPT */
  u_wr16_le(g_aosk_sec, 0x0aU, 0x0002U);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 0U,
                               NULL, NULL, NULL, NULL, NULL) == CAP_ERR_CORRUPT, 115);
  u_wr16_le(g_aosk_sec, 0x0aU, 0x8001U);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 0U,
                               NULL, NULL, NULL, NULL, NULL) == CAP_ERR_CORRUPT, 116);
  u_wr16_le(g_aosk_sec, 0x0aU, 0U);
  /* Negative: block_gen >= 2^48 -> CAP_ERR_LIMIT; block_gen > fgen or > active_fgen -> CAP_ERR_AOSK_STALE */
  u_wr64_le(g_aosk_sec, 0x18U, (1ULL << 48));
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 0U,
                               NULL, NULL, NULL, NULL, NULL) == CAP_ERR_LIMIT, 117);
  u_wr64_le(g_aosk_sec, 0x18U, 11ULL); /* bgen(11) > fgen(10) */
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 0U,
                               NULL, NULL, NULL, NULL, NULL) == CAP_ERR_AOSK_STALE, 118);
  u_wr64_le(g_aosk_sec, 0x10U, active_fgen + 1ULL); /* fgen > active_fgen */
  u_wr64_le(g_aosk_sec, 0x18U, active_fgen);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 0U,
                               NULL, NULL, NULL, NULL, NULL) == CAP_ERR_AOSK_STALE, 119);
  /* Restore fresh sector & check NULL / invalid args / bad magic / version / AAD / limits */
  init_valid_aosk_sector(g_aosk_sec, 0U, 4032U, active_fgen, active_fgen, 1U, 1U);
  CHK(a64_files_aoskblk1_check(NULL, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_ARG, 120);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, (1ULL << 48), 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_ARG, 121);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 2U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_ARG, 122);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 512U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_SIZE, 123);
  g_aosk_sec[7] = '2';
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_CORRUPT, 124);
  g_aosk_sec[7] = '1';
  u_wr16_le(g_aosk_sec, 0x08U, 2U);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_CORRUPT, 125);
  u_wr16_le(g_aosk_sec, 0x08U, A64_AOSKBLK1_VERSION);
  g_aosk_sec[0x2b] = '2';
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_CORRUPT, 126);
  g_aosk_sec[0x2b] = '1';
  u_wr32_le(g_aosk_sec, 0x2cU, 1U);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_CORRUPT, 127);
  u_wr32_le(g_aosk_sec, 0x2cU, 0U);
  u_wr32_le(g_aosk_sec, 0x0cU, 4033U);
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_SIZE, 128);
  u_wr32_le(g_aosk_sec, 0x0cU, 4032U);
  u_wr64_le(g_aosk_sec, 0x10U, (1ULL << 48));
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_LIMIT, 129);
  u_wr64_le(g_aosk_sec, 0x10U, active_fgen);
  u_wr32_le(g_aosk_sec, 0x20U, (1U << 24));
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_LIMIT, 130);
  u_wr32_le(g_aosk_sec, 0x20U, 0U);
  u_wr32_le(g_aosk_sec, 0x24U, (1U << 24));
  CHK(a64_files_aoskblk1_check(g_aosk_sec, 4096U, active_fgen, 1U, NULL, NULL, NULL, NULL, NULL) == CAP_ERR_LIMIT, 131);
  u_wr32_le(g_aosk_sec, 0x24U, 0U);
}

static void run_live_files_dispatch_checks(void) {
  /* 7. Live a64_files_handle_req dispatch checks (H1, M1, M2, L2) */
  uint64_t rep = 0ULL;
  uint32_t out_sinks = 0U;
  a64_files_state_init();
  CHK(a64_files_get_mounted() == 0U && a64_files_get_store_fenced() == 1U, 132);

  /* Unmounted & fenced: client reads/writes rejected with CAP_ERR_STATE */
  init_valid_aosk_sector(g_aosk_sec, 0U, 256U, 42ULL, 42ULL, 1U, 1U);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           g_aosk_sec, 4096U, &rep, &out_sinks) == CAP_ERR_STATE, 133);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_WRITE, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_STATE, 134);

  /* Non-KERNEL callers cannot invoke control ops (mount-seal, fence, policy, obj-meta) */
  init_valid_aosk_sector(g_aosk_sec, A64_AOSKBLK1_FLAG_SUPERBLOCK, 256U, 42ULL, 42ULL, 0U, 1U);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_CTL_MOUNT_SEAL, 0U, 42U),
                           g_aosk_sec, 4096U, &rep, NULL) == CAP_ERR_PERM, 135);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_CTL_STORE_FENCE, 0U, 0U),
                           NULL, 0U, &rep, NULL) == CAP_ERR_PERM, 136);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_CTL_SET_DOM_POLICY, A64_DOM_INIT, 63U),
                           NULL, 0U, &rep, NULL) == CAP_ERR_PERM, 137);
  CHK(a64_files_handle_req(A64_DOM_BLK, 1ULL, a64_ipc_pack_req(OP_FS_CTL_SET_OBJ_META, (3U << 8) | 2U, 0U),
                           NULL, 0U, &rep, NULL) == CAP_ERR_PERM, 138);

  /* OP_FS_CTL_MOUNT_SEAL rejects non-superblock / stale sectors before admitting valid superblock */
  init_valid_aosk_sector(g_aosk_sec, 0U, 256U, 42ULL, 42ULL, 0U, 1U);
  CHK(a64_files_handle_req(A64_DOM_KERNEL, 1ULL, a64_ipc_pack_req(OP_FS_CTL_MOUNT_SEAL, 0U, 42U),
                           g_aosk_sec, 4096U, &rep, NULL) == CAP_ERR_CORRUPT, 139);
  init_valid_aosk_sector(g_aosk_sec, A64_AOSKBLK1_FLAG_SUPERBLOCK, 256U, 41ULL, 41ULL, 0U, 1U);
  CHK(a64_files_handle_req(A64_DOM_KERNEL, 1ULL, a64_ipc_pack_req(OP_FS_CTL_MOUNT_SEAL, 0U, 42U),
                           g_aosk_sec, 4096U, &rep, NULL) == CAP_ERR_AOSK_STALE, 140);
  CHK(a64_files_get_mounted() == 0U && a64_files_get_store_fenced() == 1U, 141);
  init_valid_aosk_sector(g_aosk_sec, A64_AOSKBLK1_FLAG_SUPERBLOCK, 256U, 42ULL, 42ULL, 0U, 1U);
  CHK(a64_files_handle_req(A64_DOM_KERNEL, 1ULL, a64_ipc_pack_req(OP_FS_CTL_MOUNT_SEAL, 0U, 42U),
                           g_aosk_sec, 4096U, &rep, NULL) == CAP_ERR_OK, 142);
  CHK(a64_files_get_mounted() == 1U && a64_files_get_store_fenced() == 0U, 143);

  /* Store fence latch denies live writes/reads; un-fence restores access */
  CHK(a64_files_handle_req(A64_DOM_KERNEL, 1ULL, a64_ipc_pack_req(OP_FS_CTL_STORE_FENCE, 0U, 1U),
                           NULL, 0U, &rep, NULL) == CAP_ERR_OK && a64_files_get_store_fenced() == 1U, 144);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_WRITE, 3U, 2U),
                           NULL, 0U, &rep, NULL) == CAP_ERR_STATE, 145);
  CHK(a64_files_handle_req(A64_DOM_KERNEL, 1ULL, a64_ipc_pack_req(OP_FS_CTL_STORE_FENCE, 0U, 0U),
                           NULL, 0U, &rep, NULL) == CAP_ERR_OK && a64_files_get_store_fenced() == 0U, 146);

  /* H1: Client-supplied IFC bits in arg30 are IGNORED; Files resolves obj 3 (cls=2, sinks=0x01, retained) */
  g_unit_blk_reply_sec = g_aosk_sec;
  g_unit_blk_reply_err = CAP_ERR_OK;
  init_valid_aosk_sector(g_aosk_sec, 0U, 256U, 10ULL, 5ULL, 2U, 3U); /* R9-01(b) retained block */
  uint32_t spoof_read_arg = 3U | (0U << 28) | (0U << 22); /* client claims cls=0, sinks=0 */
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_READ, 3U, spoof_read_arg),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK, 147);
  CHK(out_sinks == 0x01U && a64_files_get_dom_last_sinks(A64_DOM_INIT) == 0x01U &&
      (a64_ipc_rep_val24(rep) >> 16) == 0x01U && a64_files_get_dom_hwm(A64_DOM_INIT) == 2U, 148);
  /* Client tries write-down to obj 2 (cls=0) while spoofing cls=3 in arg30 -> DENIED CAP_ERR_PERM! */
  uint32_t spoof_write_arg = 2U | (3U << 28) | (0U << 22);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_WRITE, 3U, spoof_write_arg),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_PERM, 149);
  /* H1: Sink-subset confinement from Files-owned dom_sinks_ceil[INIT]=0x01 rejects obj 4 (sinks=0x05) */
  init_valid_aosk_sector(g_aosk_sec, 0U, 256U, 42ULL, 42ULL, 4U, 5U);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 4U),
                           g_aosk_sec, 4096U, &rep, &out_sinks) == CAP_ERR_RIGHTS, 150);
  /* KERNEL raises INIT sink ceiling to 0x05 -> obj 4 read succeeds with resolved out_sinks == 0x05, hwm -> 3 */
  CHK(a64_files_handle_req(A64_DOM_KERNEL, 1ULL, a64_ipc_pack_req(OP_FS_CTL_SET_DOM_POLICY, A64_DOM_INIT, 0x05U),
                           NULL, 0U, &rep, NULL) == CAP_ERR_OK, 151);
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 4U),
                           g_aosk_sec, 4096U, &rep, &out_sinks) == CAP_ERR_OK, 152);
  CHK(out_sinks == 0x05U && a64_files_get_dom_hwm(A64_DOM_INIT) == 3U, 153);

  /* M1: Per-domain HWM isolation (FILES gen 1 unaffected by INIT hwm=3) + respawn gen reset + stale gen reject */
  CHK(a64_files_get_dom_hwm(A64_DOM_FILES) == 0U, 154);
  CHK(a64_files_handle_req(A64_DOM_FILES, 1ULL, a64_ipc_pack_req(OP_FS_WRITE, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK, 155);
  /* INIT respawns with gen=2 -> HWM resets to 0 -> write to cls=0 obj 2 now succeeds */
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_WRITE, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK &&
      a64_files_get_dom_hwm(A64_DOM_INIT) == 0U, 156);
  /* Stale INIT gen=1 < 2 rejected with CAP_ERR_STALE */
  CHK(a64_files_handle_req(A64_DOM_INIT, 1ULL, a64_ipc_pack_req(OP_FS_WRITE, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_STALE, 157);

  /* M2: Live AOSKBLK1 rejection on READ (stale fresh-ptr, tampered magic, bad retained bgen, NULL sec) */
  init_valid_aosk_sector(g_aosk_sec, 0U, 256U, 41ULL, 41ULL, 1U, 1U); /* stale for fresh-ptr obj 2 */
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           g_aosk_sec, 4096U, &rep, &out_sinks) == CAP_ERR_AOSK_STALE, 158);
  g_aosk_sec[0] = 'X';
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           g_aosk_sec, 4096U, &rep, &out_sinks) == CAP_ERR_CORRUPT, 159);
  init_valid_aosk_sector(g_aosk_sec, 0U, 256U, 10ULL, 43ULL, 1U, 1U); /* bgen > active_fgen */
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 3U),
                           g_aosk_sec, 4096U, &rep, &out_sinks) == CAP_ERR_AOSK_STALE &&
      a64_files_get_dom_hwm(A64_DOM_INIT) == 0U, 160);
  /* L-1: OP_FS_READ always validates live block-reply io_sec (ignoring sec_opt); empty sector -> CAP_ERR_CORRUPT */
  g_unit_blk_reply_sec = NULL;
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           g_aosk_sec, 4096U, &rep, &out_sinks) == CAP_ERR_CORRUPT, 161);

  /* W28 L-new-1: Canonical A64_IPC_SRC_PACK/DOM/GEN ABI & gen == 0 / reply-flagged msg fail closed */
  uint64_t sw = A64_IPC_SRC_PACK(A64_DOM_FILES, 0x123456789ULL);
  CHK(A64_IPC_SRC_DOM(sw) == A64_DOM_FILES && A64_IPC_SRC_GEN(sw) == 0x123456789ULL, 162);
  uint64_t sw0 = A64_IPC_SRC_PACK(A64_DOM_INIT, 0ULL);
  CHK(a64_files_handle_req(A64_IPC_SRC_DOM(sw0), A64_IPC_SRC_GEN(sw0),
                           a64_ipc_pack_req(OP_FS_WRITE, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_PERM, 163);

  /* W28 L-new-2a + H-1/M-1: Live block-reply io_sec population, EBUSY retry, and strict reply validation */
  uint8_t *io_sec = a64_files_io_sec_buf();
  u_memset(io_sec, 0, A64_AOSKBLK1_SECTOR_BYTES);
  init_valid_aosk_sector(g_aosk_sec, 0U, 512U, 42ULL, 42ULL, 7U, 9U);
  g_unit_blk_reply_sec = g_aosk_sec;
  g_unit_blk_reply_err = CAP_ERR_OK;
  g_unit_blk_ebusy_left = 2U; /* H-1: transient EBUSY retries cleanly */
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK &&
      g_unit_blk_ebusy_left == 0U, 164);
  CHK(io_sec[0] == 'A' && io_sec[7] == '1' && u_rd32_le(io_sec, 0x0cU) == 512U, 165);
  /* Stale sector from live block-reply -> CAP_ERR_AOSK_STALE + io_sec scrubbed */
  init_valid_aosk_sector(g_aosk_sec, 0U, 512U, 41ULL, 41ULL, 7U, 9U);
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_AOSK_STALE, 166);
  CHK(buf_all_byte(io_sec, A64_AOSKBLK1_SECTOR_BYTES, 0x00U) == 1, 205);
  /* Device fault + M-1 bad replies (wrong op, missing reply bit, src_word=0) -> CAP_ERR_DEV_FAULT */
  g_unit_blk_reply_err = CAP_ERR_DEV_FAULT;
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_DEV_FAULT, 167);
  g_unit_blk_reply_err = CAP_ERR_OK;
  init_valid_aosk_sector(g_aosk_sec, 0U, 512U, 42ULL, 42ULL, 7U, 9U);
  g_unit_blk_bad_reply_mode = 1U; /* wrong op */
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_DEV_FAULT, 168);
  g_unit_blk_bad_reply_mode = 2U; /* missing A64_IPC_MSG_IS_REPLY */
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_DEV_FAULT, 169);
  g_unit_blk_bad_reply_mode = 3U; /* src_word == 0 */
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_DEV_FAULT, 170);
  g_unit_blk_bad_reply_mode = 0U;

  /* H-2: Reply-flagged message passed to a64_files_handle_req must be rejected with CAP_ERR_PERM */
  CHK(a64_files_handle_req(A64_DOM_NIC, 1ULL,
                           a64_ipc_pack_rep(OP_NET_UDP_DIAL_SEND, CAP_ERR_OK, A64_OUTCOME_COMMITTED, 54U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_PERM, 171);

  /* W28 L-new-2b: Domain taint sink intersection on OP_NET_UDP_DIAL_SEND (FILES gen=1 -> read obj 3 -> DENIED) */
  CHK(a64_files_get_dom_eff_sinks(A64_DOM_FILES) == 0x03U &&
      a64_files_handle_req(A64_DOM_FILES, 1ULL, a64_ipc_pack_req(OP_NET_UDP_DIAL_SEND, 4433U, 64U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK, 172);
  init_valid_aosk_sector(g_aosk_sec, 0U, 256U, 10ULL, 5ULL, 2U, 3U); /* retained obj 3, sinks = 0x01 */
  CHK(a64_files_handle_req(A64_DOM_FILES, 1ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 3U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK &&
      a64_files_get_dom_eff_sinks(A64_DOM_FILES) == 0x01U, 173);
  CHK(a64_files_handle_req(A64_DOM_FILES, 1ULL, a64_ipc_pack_req(OP_NET_UDP_DIAL_SEND, 4433U, 64U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_RIGHTS, 174);
  /* Tainted FILES (eff_sinks=0x01) must be DENIED WRITE/CREATE into wider-sink obj 1 (sinks=0x03) */
  CHK(a64_files_handle_req(A64_DOM_FILES, 1ULL, a64_ipc_pack_req(OP_FS_WRITE, 2U, 1U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_RIGHTS, 206);
  CHK(a64_files_handle_req(A64_DOM_FILES, 1ULL, a64_ipc_pack_req(OP_FS_CREATE, 2U, 1U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_RIGHTS, 207);
  CHK(a64_files_handle_req(A64_DOM_FILES, 1ULL, a64_ipc_pack_req(OP_FS_WRITE, 3U, 3U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK, 208);
  CHK(a64_files_handle_req(0U, 1ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 3U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_PERM, 209);
  CHK(a64_files_handle_req(A64_DOM_KERNEL, 1ULL, a64_ipc_pack_req(OP_FS_CTL_SET_DOM_POLICY, 0U, 1U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_ARG, 210);
  /* FILES respawns with gen=2 -> eff_sinks resets to ceiling 0x03 -> OP_NET_UDP_DIAL_SEND admitted again */
  CHK(a64_files_handle_req(A64_DOM_FILES, 2ULL, a64_ipc_pack_req(OP_NET_UDP_DIAL_SEND, 4433U, 64U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_OK &&
      a64_files_get_dom_eff_sinks(A64_DOM_FILES) == 0x03U, 175);
  /* Missing page-move reply (x2 == 0) marks io_sec unmapped so next read fails closed without touching it */
  g_unit_blk_bad_reply_mode = 4U;
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_DEV_FAULT &&
      a64_files_get_io_sec_mapped() == 0U, 211);
  g_unit_blk_bad_reply_mode = 0U;
  uint32_t svc_before = g_unit_svc_calls;
  CHK(a64_files_handle_req(A64_DOM_INIT, 2ULL, a64_ipc_pack_req(OP_FS_READ, 3U, 2U),
                           NULL, 0U, &rep, &out_sinks) == CAP_ERR_DEV_FAULT &&
      g_unit_svc_calls == svc_before, 212);
  g_unit_blk_reply_sec = NULL;
}

static void run_live_a64_mldsa65_pq_checks(void) {
  /* 8. LIVE AArch64 C-PQ1 ML-DSA-65 verification & NEG-13 against real packed CAPSTONE-A64-V1 disk */
  CHK(PQ_FIX_SIGBLOCK_LEN == 1U + 3405U && PQ_FIX_SIGBLOCK[0] == 1U, 176);
  CHK(u_memeq(PQ_FIX_SIGBLOCK + 1U, PQ_FIX_KEY_ID, 32U) == 1, 177);
  CHK(PQ_FIX_AOSU1_LEN >= 389U && PQ_FIX_AOSU1_WIRE[0] == 'A' && PQ_FIX_AOSU1_WIRE[4] == '1', 178);

  /* Build Section 2.5 msg_and_sig = u32_le(40) || "AOSTS1\0" || u8(2) || sha256(AOSU1_wire) || sig[3309] */
  uint8_t stmt[A64_SIGBLK_STMT_BYTES];
  a64_sigblk_build_stmt(PQ_FIX_AOSU1_HASH, stmt);
  a64_sigblk_build_pq_input(stmt, PQ_FIX_SIGBLOCK + 1U + 96U, g_pq_msg_sig);

  /* Positive: valid hybrid AOSU1 + SigBlock -> cap_mldsa65_verify == 0 AND full 64 KiB scratch zeroized */
  u_memset(g_pq_scratch, 0xa5, sizeof(g_pq_scratch));
  CHK(cap_mldsa65_verify(PQ_FIX_ML_PK, CAP_MLDSA65_PK_BYTES,
                         g_pq_msg_sig, sizeof(g_pq_msg_sig),
                         g_pq_scratch, sizeof(g_pq_scratch)) == 0LL, 179);
  CHK(buf_all_byte(g_pq_scratch, (uint32_t)sizeof(g_pq_scratch), 0x00U) == 1, 180);

  /* Positive via shared kernel-aligned SigBlock validation path */
  uint64_t nv = 0ULL;
  u_memset(g_pq_scratch, 0x55, sizeof(g_pq_scratch));
  CHK(sigblock_verify_pq_aligned(PQ_FIX_SIGBLOCK, PQ_FIX_SIGBLOCK_LEN,
                                 PQ_FIX_AOSU1_HASH, g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_OK &&
      nv == 1ULL, 181);
  CHK(buf_all_byte(g_pq_scratch, (uint32_t)sizeof(g_pq_scratch), 0x00U) == 1, 182);

  /* NEG-13a: 1-bit flip inside 3,309-byte ML-DSA-65 signature (first, middle, last byte) -> 1 + 64 KiB zeroized */
  static const uint32_t flip_offs[3] = { 0U, 1500U, 3308U };
  for (uint32_t fi = 0U; fi < 3U; fi++) {
    uint32_t pos = 44U + flip_offs[fi];
    g_pq_msg_sig[pos] ^= 0x01U;
    u_memset(g_pq_scratch, 0x5a, sizeof(g_pq_scratch));
    CHK(cap_mldsa65_verify(PQ_FIX_ML_PK, CAP_MLDSA65_PK_BYTES,
                           g_pq_msg_sig, sizeof(g_pq_msg_sig),
                           g_pq_scratch, sizeof(g_pq_scratch)) == 1LL, 183U + fi * 2U);
    CHK(buf_all_byte(g_pq_scratch, (uint32_t)sizeof(g_pq_scratch), 0x00U) == 1, 184U + fi * 2U);
    g_pq_msg_sig[pos] ^= 0x01U;
  }

  /* NEG-13b: Wrong FIPS 204 context ("AOSTS2" valid signature over identical 40-byte stmt) -> 1 + 64 KiB zeroized */
  u_memcpy(g_pq_msg_sig + 44U, PQ_FIX_SIG_WRONG_CTX, CAP_MLDSA65_SIG_BYTES);
  u_memset(g_pq_scratch, 0x3c, sizeof(g_pq_scratch));
  CHK(cap_mldsa65_verify(PQ_FIX_ML_PK, CAP_MLDSA65_PK_BYTES,
                         g_pq_msg_sig, sizeof(g_pq_msg_sig),
                         g_pq_scratch, sizeof(g_pq_scratch)) == 1LL, 189);
  CHK(buf_all_byte(g_pq_scratch, (uint32_t)sizeof(g_pq_scratch), 0x00U) == 1, 190);
  u_memcpy(g_pq_msg_sig + 44U, PQ_FIX_SIGBLOCK + 1U + 96U, CAP_MLDSA65_SIG_BYTES);

  /* NEG-13c: Insufficient scratch (16383 B) -> 2 AND full 64 KiB scratch completely untouched */
  u_memset(g_pq_scratch, 0xc3, sizeof(g_pq_scratch));
  CHK(cap_mldsa65_verify(PQ_FIX_ML_PK, CAP_MLDSA65_PK_BYTES,
                         g_pq_msg_sig, sizeof(g_pq_msg_sig),
                         g_pq_scratch, 16383ULL) == 2LL, 191);
  CHK(buf_all_byte(g_pq_scratch, (uint32_t)sizeof(g_pq_scratch), 0xc3U) == 1, 192);

  /* L1: Kernel-aligned framing (-14), duplicate/unsorted (-15), unknown/wrong-role skip, and threshold (-17) */
  uint8_t bad_cnt0[1] = { 0U };
  CHK(sigblock_verify_pq_aligned(bad_cnt0, 1ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_ERR_FRAME, 193);
  CHK(sigblock_verify_pq_aligned(PQ_FIX_SIGBLOCK, PQ_FIX_SIGBLOCK_LEN - 1ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_ERR_FRAME, 194);
  g_multi_sigblk[0] = 2U;
  u_memcpy(g_multi_sigblk + 1U, PQ_FIX_SIGBLOCK + 1U, 3405U);
  u_memcpy(g_multi_sigblk + 1U + 3405U, PQ_FIX_SIGBLOCK + 1U, 3405U);
  CHK(sigblock_verify_pq_aligned(g_multi_sigblk, 1ULL + 2ULL * 3405ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_ERR_ORDER, 195);
  g_multi_sigblk[1U + 3405U + 96U] ^= 0x01U;
  CHK(sigblock_verify_pq_aligned(g_multi_sigblk, 1ULL + 2ULL * 3405ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_ERR_ORDER, 196);
  g_multi_sigblk[1U] = 0xffU;
  g_multi_sigblk[1U + 3405U] = 0x00U;
  CHK(sigblock_verify_pq_aligned(g_multi_sigblk, 1ULL + 2ULL * 3405ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_ERR_ORDER, 197);
  /* Unknown-only & wrong-role-only -> A64_SIGBLK_ERR_THR (-17, NOT PQ_SIG!) */
  g_multi_sigblk[0] = 1U;
  u_memset(g_multi_sigblk + 1U, 0x11, 3405U);
  CHK(sigblock_verify_pq_aligned(g_multi_sigblk, 1ULL + 3405ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_ERR_THR, 198);
  u_memcpy(g_multi_sigblk + 1U, CAP_A64_AOST1_PLAT_KEY_ID, 32U);
  CHK(sigblock_verify_pq_aligned(g_multi_sigblk, 1ULL + 3405ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_ERR_THR, 199);
  /* Mixed sorted [unknown(0x11..), valid release(0xe7..), wrong-role platform(0xf2..)] -> OK (nv=1) */
  g_multi_sigblk[0] = 3U;
  u_memset(g_multi_sigblk + 1U, 0x11, 3405U);
  u_memcpy(g_multi_sigblk + 1U + 3405U, PQ_FIX_SIGBLOCK + 1U, 3405U);
  u_memset(g_multi_sigblk + 1U + 2U * 3405U, 0x22, 3405U);
  u_memcpy(g_multi_sigblk + 1U + 2U * 3405U, CAP_A64_AOST1_PLAT_KEY_ID, 32U);
  CHK(sigblock_verify_pq_aligned(g_multi_sigblk, 1ULL + 3ULL * 3405ULL, PQ_FIX_AOSU1_HASH,
                                 g_pq_scratch, sizeof(g_pq_scratch), &nv) == A64_SIGBLK_OK &&
      nv == 1ULL, 200);

  /* Malformed pk_len / total_len -> 1 + scratch zeroized */
  u_memset(g_pq_scratch, 0x7e, sizeof(g_pq_scratch));
  CHK(cap_mldsa65_verify(PQ_FIX_ML_PK, CAP_MLDSA65_PK_BYTES - 1ULL,
                         g_pq_msg_sig, sizeof(g_pq_msg_sig),
                         g_pq_scratch, sizeof(g_pq_scratch)) == 1LL, 201);
  CHK(buf_all_byte(g_pq_scratch, (uint32_t)sizeof(g_pq_scratch), 0x00U) == 1, 202);
  u_memset(g_pq_scratch, 0x7e, sizeof(g_pq_scratch));
  CHK(cap_mldsa65_verify(PQ_FIX_ML_PK, CAP_MLDSA65_PK_BYTES,
                         g_pq_msg_sig, sizeof(g_pq_msg_sig) - 1ULL,
                         g_pq_scratch, sizeof(g_pq_scratch)) == 1LL, 203);
  CHK(buf_all_byte(g_pq_scratch, (uint32_t)sizeof(g_pq_scratch), 0x00U) == 1, 204);
}

int run_all_user_unit_checks(void) {
  /* 1. user_a64_init: fault supervision policy */
  CHK(a64_init_fault_policy(A64_DOM_BLK, 0U, 4U) == 2U, 10);
  CHK(a64_init_fault_policy(A64_DOM_FILES, 0U, 4U) == 2U, 11);
  CHK(a64_init_fault_policy(A64_DOM_NIC, 0U, 4U) == 1U, 12);
  CHK(a64_init_fault_policy(A64_DOM_NIC, 3U, 4U) == 1U, 13);
  CHK(a64_init_fault_policy(A64_DOM_NIC, 4U, 4U) == 2U, 14);
  CHK(a64_init_fault_policy(99U, 0U, 4U) == 0U, 15);

  /* 2. user_a64_blk: caller & Region-3 LBA bounds admission */
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_PING, 1U) == CAP_ERR_OK, 20);
  CHK(a64_blk_admit_request(A64_DOM_INIT, OP_BLK_PING, 1U) == CAP_ERR_OK, 21);
  CHK(a64_blk_admit_request(A64_DOM_NIC, OP_BLK_PING, 1U) == CAP_ERR_PERM, 22);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_READ_4K, 1026U) == CAP_ERR_OK, 23);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_WRITE_4K, 2047U) == CAP_ERR_OK, 24);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_WRITE_4K, 0U) == CAP_ERR_RO, 25);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_READ_4K, 1025U) == CAP_ERR_RO, 26);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_WRITE_4K, 2048U) == CAP_ERR_RO, 27);
  CHK(a64_blk_admit_request(A64_DOM_INIT, OP_BLK_WRITE_4K, 1026U) == CAP_ERR_PERM, 28);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_FLUSH, 0U) == CAP_ERR_OK, 29);
  CHK(a64_blk_admit_request(A64_DOM_INIT, OP_BLK_FLUSH, 0U) == CAP_ERR_PERM, 30);
  CHK(a64_blk_admit_request(A64_DOM_FILES, 0x9999U, 1026U) == CAP_ERR_NOSYS, 31);

  /* 3. user_a64_files: path, AOSP1 space grants, and AOSN1-A64 UDP export policy */
  static const uint8_t p_ok1[] = "etc/os-release";
  static const uint8_t p_ok2[] = "photos/2026/img_01.png";
  static const uint8_t p_bad1[] = "/etc/os-release";
  static const uint8_t p_bad2[] = "etc/../shadow";
  static const uint8_t p_bad3[] = "a//b";
  static const uint8_t p_bad4[] = "a/./b";
  static const uint8_t p_bad5[] = "dir/";
  CHK(a64_files_path_valid(p_ok1, 14U) == 1, 40);
  CHK(a64_files_path_valid(p_ok2, 22U) == 1, 41);
  CHK(a64_files_path_valid(p_ok1, 0U) == 0, 42);
  CHK(a64_files_path_valid(p_bad1, 15U) == 0, 43);
  CHK(a64_files_path_valid(p_bad2, 13U) == 0, 44);
  CHK(a64_files_path_valid(p_bad3, 4U) == 0, 45);
  CHK(a64_files_path_valid(p_bad4, 5U) == 0, 46);
  CHK(a64_files_path_valid(p_bad5, 4U) == 0, 47);

  CHK(a64_files_space_op_admit(A64_DOM_FILES, 1U, OP_FS_READ) == CAP_ERR_OK, 50);
  CHK(a64_files_space_op_admit(A64_DOM_FILES, 1U, OP_FS_WRITE) == CAP_ERR_RO, 51);
  CHK(a64_files_space_op_admit(A64_DOM_FILES, 2U, OP_FS_CREATE) == CAP_ERR_OK, 52);
  CHK(a64_files_space_op_admit(A64_DOM_INIT, 3U, OP_FS_WRITE) == CAP_ERR_OK, 53);
  CHK(a64_files_space_op_admit(A64_DOM_INIT, 2U, OP_FS_READ) == CAP_ERR_PERM, 54);
  CHK(a64_files_space_op_admit(A64_DOM_BLK, 3U, OP_FS_READ) == CAP_ERR_PERM, 55);
  CHK(a64_files_space_op_admit(A64_DOM_NIC, 3U, OP_FS_STAT) == CAP_ERR_PERM, 56);

  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 4433U, 128U) == CAP_ERR_OK, 60);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 5514U, 1400U) == CAP_ERR_OK, 61);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 80U, 64U) == CAP_ERR_PERM, 62);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x7f000001U, 4433U, 64U) == CAP_ERR_PERM, 63);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0xa9fe0101U, 4433U, 64U) == CAP_ERR_PERM, 64);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0xe0000001U, 4433U, 64U) == CAP_ERR_PERM, 65);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 4433U, 0U) == CAP_ERR_SIZE, 66);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 4433U, 1401U) == CAP_ERR_SIZE, 67);
  CHK(a64_files_udp_export_admit(A64_DOM_NIC, 0x0a000202U, 4433U, 64U) == CAP_ERR_PERM, 68);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a0002ffU, 4433U, 64U) == CAP_ERR_PERM, 213);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000200U, 4433U, 64U) == CAP_ERR_PERM, 214);

  /* 4. user_a64_nic: IPC admission & AOSN1-A64 Ethernet/IPv4/UDP frame encoder + RFC 791 checksum */
  CHK(a64_nic_admit_ipc(A64_DOM_KERNEL, OP_NIC_TX_RX_CTRL) == CAP_ERR_OK, 70);
  CHK(a64_nic_admit_ipc(A64_DOM_FILES, OP_NIC_TX_RX_CTRL) == CAP_ERR_PERM, 71);
  CHK(a64_nic_admit_ipc(A64_DOM_FILES, OP_NET_UDP_DIAL_SEND) == CAP_ERR_OK, 72);
  CHK(a64_nic_admit_ipc(A64_DOM_INIT, OP_NET_UDP_DIAL_SEND) == CAP_ERR_PERM, 73);
  CHK(a64_nic_admit_ipc(A64_DOM_BLK, OP_NET_RECV) == CAP_ERR_PERM, 74);

  static const uint8_t payload[] = "CAPSTONE-A64";
  uint32_t flen = a64_nic_build_udp_frame(g_frame, (uint32_t)sizeof(g_frame),
                                          0x0a00020fU, 0x0a000202U, 49152U, 4433U, payload, 12U);
  CHK(flen == 54U, 80);
  CHK(g_frame[12] == 0x08U && g_frame[13] == 0x00U, 81);
  CHK(g_frame[14] == 0x45U && g_frame[23] == 17U, 82);
  CHK(a64_nic_ipv4_checksum(g_frame + 14U, 20U) == 0U, 83);
  CHK(u_memeq(g_frame + 42U, payload, 12U) == 1, 84);
  CHK(a64_nic_build_udp_frame(g_frame, 32U, 0x0a00020fU, 0x0a000202U, 49152U, 4433U, payload, 12U) == 0U, 85);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x7f000001U, 49152U, 4433U, payload, 12U) == 0U, 86);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x0a000202U, 49152U, 0U, payload, 12U) == 0U, 87);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x0a000202U, 49152U, 4433U, payload, 1401U) == 0U, 88);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x0a0002ffU, 49152U, 4433U, payload, 12U) == 0U, 215);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x0a000200U, 49152U, 4433U, payload, 12U) == 0U, 216);

  run_ifc_and_aoskblk1_checks();
  run_live_files_dispatch_checks();
  run_live_a64_mldsa65_pq_checks();

  return (g_checks == 183U) ? 0 : 250;
}

__attribute__((section(".text.start")))
void _start(void) {
  int rc = run_all_user_unit_checks();
  if (rc == 0) {
    static const char ok_msg[] =
      "PASS qemu-aarch64 EL0 + C-PQ1 ML-DSA-65 unit suite (183/183 checks: init+blk+files+nic+IFC+AOSKBLK1+live-dispatch+IPC-taint+ML-DSA-65+NEG-13)\n";
    linux_write(ok_msg, sizeof(ok_msg) - 1U);
  }
  linux_exit((uint64_t)rc);
}
