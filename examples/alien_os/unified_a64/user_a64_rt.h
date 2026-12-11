/* examples/alien_os/unified_a64/user_a64_rt.h -- Freestanding EM_AARCH64 EL0 syscall ABI & helpers.
 * Matches entry_a64.S (.Lel0_sync: x8 = nr, x0..x5 = args, x0/x1 = ret/aux, x2..x4 restored, x5..x18 zeroed on return)
 * and unified_a64.h (CAPSTONE-A64-V1, syscalls 0..26, zero libc, zero FP/SIMD). */
#ifndef A64_IPC_SRC_PACK
#include <stdint.h>
/* Canonical SYS_IPC_WAIT / SYS_IPC_RECV x1 source-identity word and message reply bit shared by
 * EL1 kernel_a64.c and EL0 services: bits[11:0] = src_dom (12-bit domain ID),
 * bits[63:12] = src_gen (52-bit gen). */
#define A64_IPC_SRC_DOM_MASK       0xfffULL
#define A64_IPC_SRC_GEN_SHIFT      12U
#define A64_IPC_SRC_PACK(dom, gen) \
  ((((uint64_t)(dom)) & A64_IPC_SRC_DOM_MASK) | (((uint64_t)(gen)) << A64_IPC_SRC_GEN_SHIFT))
#define A64_IPC_SRC_DOM(w)         ((uint32_t)(((uint64_t)(w)) & A64_IPC_SRC_DOM_MASK))
#define A64_IPC_SRC_GEN(w)         (((uint64_t)(w)) >> A64_IPC_SRC_GEN_SHIFT)
#define A64_IPC_MSG_IS_REPLY       (1ULL << 62)
#endif

#ifndef A64_U_HEAP_LO
#define A64_U_HEAP_LO              0x0000000000500000ULL
#define A64_U_HEAP_HI              0x00000000005ff000ULL
#endif

/* ---- Region-3 AlienFS LBA bounds (8 MiB disk = 2048 x 4 KiB blocks; Region 3 = LBA 1026..2047) ---- */
#ifndef A64_REGION3_MIN_LBA
#define A64_REGION3_MIN_LBA        1026U
#define A64_REGION3_MAX_LBA        2048U
#endif

#ifndef A64_IPC_ABI_ONLY
#ifndef ALIEN_OS_USER_A64_RT_H
#define ALIEN_OS_USER_A64_RT_H

#include <stdint.h>
#include <stddef.h>

/* ---- Syscall numbers (exact parity with unified_a64.h) ---- */
#define A64_SYS_EXIT               0ULL
#define A64_SYS_IPC_SEND_MOVE      6ULL
#define A64_SYS_IPC_RECV           7ULL
#define A64_SYS_IPC_WAIT           8ULL
#define A64_SYS_DOMAIN_SPAWN       9ULL   /* disabled in CAPSTONE-A64-V1 -> AOS_ENOSYS */
#define A64_SYS_DOMAIN_SPAWN_ELF   18ULL  /* disabled in CAPSTONE-A64-V1 -> AOS_ENOSYS */
#define A64_SYS_BLK_IO             19ULL  /* BLK_OP_* (1..5) + NET_OP_TX_IDX(7)/RX_IDX(8) */
#define A64_SYS_CAP32_OP           20ULL  /* SpaceEpoch subops (0..2) for files(3) only */
#define A64_SYS_GPU_COMMIT         21ULL  /* deferred -> AOS_ENOSYS */
#define A64_SYS_INP_RECV           22ULL  /* deferred -> AOS_ENOSYS */
#define A64_SYS_DOM_IDENT          23ULL
#define A64_SYS_FLOOR_OP           24ULL
#define A64_SYS_DOMAIN_SPAWN_CERT  25ULL
#define A64_SYS_SVC_READY          26ULL

/* ---- Signed AOSI1-A64 domain IDs ---- */
#define A64_DOM_KERNEL             1U
#define A64_DOM_INIT               2U
#define A64_DOM_FILES              3U
#define A64_DOM_BLK                40U
#define A64_DOM_NIC                46U

/* ---- Seeded init(2) capability slots & floor ops ---- */
#define A64_CAP_FLOOR_SLOT         0ULL
#define A64_CAP_SPAWN_SLOT         1ULL
#define A64_FLOOR_OP_READ          0ULL
#define A64_FLOOR_OP_ADVANCE       1ULL
#define A64_OUTCOME_CLEAN_NONE     0ULL
#define A64_OUTCOME_COMMITTED      1ULL
#define A64_OUTCOME_INDETERMINATE  3ULL

/* ---- IPC send flags & SYS_BLK_IO subops ---- */
#define A64_IPC_F_MOVE_PAGE        1ULL
#define A64_IPC_F_REPLY            2ULL

#define A64_BLK_OP_INIT            1ULL
#define A64_BLK_OP_READ            2ULL
#define A64_BLK_OP_WRITE           3ULL
#define A64_BLK_OP_FLUSH           4ULL
#define A64_BLK_OP_STATUS          5ULL
#define A64_NET_OP_TX_IDX          7ULL
#define A64_NET_OP_RX_IDX          8ULL

/* ---- SpaceEpoch subops (SYS_CAP32_OP for files=3) ---- */
#define A64_CAP32_EPOCH_READ       0ULL
#define A64_CAP32_EPOCH_BEGIN      1ULL
#define A64_CAP32_EPOCH_END        2ULL

/* ---- Kernel errno codes (unified_a64.h) ---- */
#define A64_OK                     0LL
#define A64_EPERM                  (-1LL)
#define A64_ENOMEM                 (-12LL)
#define A64_EFAULT                 (-14LL)
#define A64_EBUSY                  (-16LL)
#define A64_EEXIST                 (-17LL)
#define A64_EINVAL                 (-22LL)
#define A64_ENOSYS                 (-38LL)
#define A64_ESTALE                 (-116LL)

/* ---- Canonical Capstone wire error codes ---- */
#define CAP_ERR_OK                 0U
#define CAP_ERR_ARG                1U
#define CAP_ERR_PATH               2U
#define CAP_ERR_RIGHTS             3U
#define CAP_ERR_STALE              5U
#define CAP_ERR_STATE              7U
#define CAP_ERR_PERM               9U
#define CAP_ERR_ENOENT             10U
#define CAP_ERR_EXIST              11U
#define CAP_ERR_RO                 14U
#define CAP_ERR_SIZE               17U
#define CAP_ERR_LIMIT              18U
#define CAP_ERR_NOSYS              19U
#define CAP_ERR_CORRUPT            21U
#define CAP_ERR_DEV_FAULT          24U
#define CAP_ERR_NET_PROTO          28U
#define CAP_ERR_AOSK_STALE         31U
#define CAP_ERR_PQ_SIG             32U
#define CAP_ERR_THR                33U

/* ---- Section 2.2 IFC & AOSKBLK1 encrypted sector framing constants ---- */
#define A64_IFC_MAX_CLS              3U
#define A64_IFC_MAX_SINKS            63U
#define A64_FILES_MAX_DOMS           64U
#define A64_FILES_MAX_OBJS           32U
#define A64_AOSKBLK1_SECTOR_BYTES    4096U
#define A64_AOSKBLK1_HDR_BYTES       64U
#define A64_AOSKBLK1_VERSION         0x0001U
#define A64_AOSKBLK1_FLAG_SUPERBLOCK 0x0001U
#define A64_AOSKBLK1_FLAGS_MASK      0x0001U
#define A64_AOSKBLK1_MAX_PLEN        4032U
#define A64_AOSKBLK1_MAX_FGEN        (1ULL << 48)
#define A64_AOSKBLK1_MAX_BSEQ        (1U << 24)
#define A64_AOSKBLK1_MAX_WCTR        (1U << 24)

/* ---- Closed Capstone IPC opcodes ---- */
#define OP_BLK_PING                0x00ffU
#define OP_FS_STAT                 0x0100U
#define OP_FS_READ                 0x0101U
#define OP_FS_CREATE               0x0102U
#define OP_FS_WRITE                0x0103U
#define OP_FS_LIST                 0x0104U
#define OP_FS_CTL_SET_OBJ_META     0x0110U
#define OP_FS_CTL_SET_DOM_POLICY   0x0111U
#define OP_FS_CTL_STORE_FENCE      0x0112U
#define OP_FS_CTL_MOUNT_SEAL       0x0113U
#define OP_NET_UDP_DIAL_SEND       0x0300U
#define OP_NET_RECV                0x0302U
#define OP_BLK_READ_4K             0x0400U
#define OP_BLK_WRITE_4K            0x0401U
#define OP_BLK_FLUSH               0x0402U
#define OP_NIC_TX_RX_CTRL          0x0403U
#define OP_INIT_SHUTDOWN           0x0500U
#define OP_INIT_CHILD_FAULT        0x0501U

/* Region-3 LBA bounds are defined in the shared A64_IPC_ABI_ONLY section above. */

/* ---- IPC message word packing ---- */

static inline uint64_t a64_ipc_pack_req(uint16_t op, uint16_t aux16, uint32_t arg30) {
  return (uint64_t)op | ((uint64_t)aux16 << 16) | ((uint64_t)(arg30 & 0x3fffffffU) << 32);
}

static inline uint64_t a64_ipc_pack_rep(uint16_t op, uint16_t err_code, uint32_t outcome, uint32_t val24) {
  return A64_IPC_MSG_IS_REPLY | (uint64_t)op | ((uint64_t)err_code << 16) |
         ((uint64_t)(outcome & 0xfU) << 32) | ((uint64_t)(val24 & 0xffffffU) << 36);
}

static inline uint16_t a64_ipc_msg_op(uint64_t msg) {
  return (uint16_t)(msg & 0xffffU);
}

static inline uint16_t a64_ipc_msg_aux16(uint64_t msg) {
  return (uint16_t)((msg >> 16) & 0xffffU);
}

static inline uint32_t a64_ipc_msg_arg30(uint64_t msg) {
  return (uint32_t)((msg >> 32) & 0x3fffffffU);
}

static inline uint16_t a64_ipc_rep_err(uint64_t rep) {
  return (uint16_t)((rep >> 16) & 0xffffU);
}

static inline uint32_t a64_ipc_rep_outcome(uint64_t rep) {
  return (uint32_t)((rep >> 32) & 0xfU);
}

static inline uint32_t a64_ipc_rep_val24(uint64_t rep) {
  return (uint32_t)((rep >> 36) & 0xffffffU);
}

/* ---- Freestanding zero-FP/zero-libc byte helpers ---- */
static inline void *u_memcpy(void *dst, const void *src, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  const uint8_t *s = (const uint8_t *)src;
  for (size_t i = 0U; i < n; i++) {
    d[i] = s[i];
  }
  return dst;
}

static inline void *u_memset(void *dst, int c, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  uint8_t v = (uint8_t)c;
  for (size_t i = 0U; i < n; i++) {
    d[i] = v;
  }
  return dst;
}

static inline int u_memcmp(const void *a, const void *b, size_t n) {
  const uint8_t *x = (const uint8_t *)a;
  const uint8_t *y = (const uint8_t *)b;
  for (size_t i = 0U; i < n; i++) {
    if (x[i] != y[i]) {
      return (x[i] < y[i]) ? -1 : 1;
    }
  }
  return 0;
}

static inline int u_memeq(const void *a, const void *b, size_t n) {
  const uint8_t *x = (const uint8_t *)a;
  const uint8_t *y = (const uint8_t *)b;
  uint8_t diff = 0U;
  for (size_t i = 0U; i < n; i++) {
    diff |= (uint8_t)(x[i] ^ y[i]);
  }
  return diff == 0U;
}

static inline uint16_t u_rd16_le(const uint8_t *p, size_t off) {
  return (uint16_t)((uint16_t)p[off] | ((uint16_t)p[off + 1U] << 8));
}

static inline uint32_t u_rd32_le(const uint8_t *p, size_t off) {
  return (uint32_t)p[off] | ((uint32_t)p[off + 1U] << 8) |
         ((uint32_t)p[off + 2U] << 16) | ((uint32_t)p[off + 3U] << 24);
}

static inline uint64_t u_rd64_le(const uint8_t *p, size_t off) {
  return (uint64_t)u_rd32_le(p, off) | ((uint64_t)u_rd32_le(p, off + 4U) << 32);
}

static inline void u_wr16_le(uint8_t *p, size_t off, uint16_t v) {
  p[off] = (uint8_t)(v & 0xffU);
  p[off + 1U] = (uint8_t)((v >> 8) & 0xffU);
}

static inline void u_wr32_le(uint8_t *p, size_t off, uint32_t v) {
  p[off] = (uint8_t)(v & 0xffU);
  p[off + 1U] = (uint8_t)((v >> 8) & 0xffU);
  p[off + 2U] = (uint8_t)((v >> 16) & 0xffU);
  p[off + 3U] = (uint8_t)((v >> 24) & 0xffU);
}

static inline void u_wr64_le(uint8_t *p, size_t off, uint64_t v) {
  u_wr32_le(p, off, (uint32_t)(v & 0xffffffffULL));
  u_wr32_le(p, off + 4U, (uint32_t)(v >> 32));
}

static inline void u_wr16_be(uint8_t *p, size_t off, uint16_t v) {
  p[off] = (uint8_t)((v >> 8) & 0xffU);
  p[off + 1U] = (uint8_t)(v & 0xffU);
}

static inline void u_wr32_be(uint8_t *p, size_t off, uint32_t v) {
  p[off] = (uint8_t)((v >> 24) & 0xffU);
  p[off + 1U] = (uint8_t)((v >> 16) & 0xffU);
  p[off + 2U] = (uint8_t)((v >> 8) & 0xffU);
  p[off + 3U] = (uint8_t)(v & 0xffU);
}

/* ---- Raw EL0 AArch64 SVC #0 syscall primitive ---- */
#ifdef A64_USER_UNIT_TEST
extern int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                                 uint64_t a3, uint64_t a4, uint64_t a5,
                                 uint64_t *out_x1, uint64_t *out_x2);

static inline int64_t a64_svc6_x2(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                                  uint64_t a3, uint64_t a4, uint64_t a5,
                                  uint64_t *out_x1, uint64_t *out_x2) {
  return a64_unit_svc_hook(nr, a0, a1, a2, a3, a4, a5, out_x1, out_x2);
}
#else
static inline int64_t a64_svc6_x2(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                                  uint64_t a3, uint64_t a4, uint64_t a5,
                                  uint64_t *out_x1, uint64_t *out_x2) {
  register uint64_t x0 __asm__("x0") = a0;
  register uint64_t x1 __asm__("x1") = a1;
  register uint64_t x2 __asm__("x2") = a2;
  register uint64_t x3 __asm__("x3") = a3;
  register uint64_t x4 __asm__("x4") = a4;
  register uint64_t x5 __asm__("x5") = a5;
  register uint64_t x8 __asm__("x8") = nr;
  __asm__ volatile(
    "svc #0"
    : "+r"(x0), "+r"(x1), "+r"(x2), "+r"(x3), "+r"(x4), "+r"(x5), "+r"(x8)
    :
    : "x6", "x7", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "x18", "memory"
  );
  if (out_x1 != NULL) {
    *out_x1 = x1;
  }
  if (out_x2 != NULL) {
    *out_x2 = x2;
  }
  return (int64_t)x0;
}
#endif

static inline int64_t a64_svc6(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                               uint64_t a3, uint64_t a4, uint64_t a5, uint64_t *out_x1) {
  return a64_svc6_x2(nr, a0, a1, a2, a3, a4, a5, out_x1, NULL);
}

/* ---- Typed EL0 syscall wrappers (0..26) ---- */
static inline void u_sys_exit(uint64_t code) {
  (void)a64_svc6(A64_SYS_EXIT, code, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
}

static inline int64_t u_sys_ipc_send_move(uint64_t dst_dom, uint64_t msg, uint64_t page_va, uint64_t flags) {
  return a64_svc6(A64_SYS_IPC_SEND_MOVE, dst_dom, msg, page_va, flags, 0ULL, 0ULL, NULL);
}

static inline int64_t u_sys_ipc_recv(uint64_t *out_src_word) {
  return a64_svc6_x2(A64_SYS_IPC_RECV, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, out_src_word, NULL);
}

static inline int64_t u_sys_ipc_wait(uint64_t *out_src_word) {
  return a64_svc6_x2(A64_SYS_IPC_WAIT, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, out_src_word, NULL);
}

static inline int64_t u_sys_ipc_wait_ex(uint64_t *out_src_word, uint64_t *out_page_va) {
  return a64_svc6_x2(A64_SYS_IPC_WAIT, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, out_src_word, out_page_va);
}

static inline int64_t u_sys_ipc_wait_reply(uint32_t peer_dom, uint64_t rx_va_hint,
                                           uint64_t *out_src_word, uint64_t *out_page_va) {
  return a64_svc6_x2(A64_SYS_IPC_WAIT, (uint64_t)peer_dom, rx_va_hint, 0ULL, 0ULL, 0ULL, 0ULL,
                     out_src_word, out_page_va);
}

static inline int64_t u_sys_blk_io(uint64_t cap, uint64_t op, uint64_t a1, uint64_t a2) {
  return a64_svc6(A64_SYS_BLK_IO, cap, op, a1, a2, 0ULL, 0ULL, NULL);
}

static inline int64_t u_sys_cap32_op(uint64_t cap, uint64_t subop, uint64_t a1, uint64_t a2) {
  return a64_svc6(A64_SYS_CAP32_OP, cap, subop, a1, a2, 0ULL, 0ULL, NULL);
}

static inline int64_t u_sys_dom_ident(void) {
  return a64_svc6(A64_SYS_DOM_IDENT, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
}

static inline int64_t u_sys_floor_op(uint64_t cap, uint64_t op, uint64_t *out_outcome) {
  return a64_svc6(A64_SYS_FLOOR_OP, cap, op, 0ULL, 0ULL, 0ULL, 0ULL, out_outcome);
}

static inline int64_t u_sys_domain_spawn_cert(uint64_t cap, uint32_t dom_id) {
  return a64_svc6(A64_SYS_DOMAIN_SPAWN_CERT, cap, (uint64_t)dom_id, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
}

static inline int64_t u_sys_svc_ready(void) {
  return a64_svc6(A64_SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL, NULL);
}

static inline void u_cpu_yield(void) {
#if !defined(A64_USER_UNIT_TEST) && defined(__aarch64__)
  __asm__ volatile("yield" ::: "memory");
#endif
}

#endif
#endif /* !A64_IPC_ABI_ONLY */
