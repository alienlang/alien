/* examples/alien_os/unified_a64/capstone_a64_sigblk.h -- Shared freestanding SIG-HYBRID-1
 * SigBlock framing, strict key_id ordering, monotonic ordinal mapping, and return-code helpers
 * shared by kernel_a64.c (EL1 Stage-1) and user_a64_unit_shim.c / user_a64_unit_pq.aln (live qemu-aarch64 suite). */
#ifndef ALIEN_OS_CAPSTONE_A64_SIGBLK_H
#define ALIEN_OS_CAPSTONE_A64_SIGBLK_H

#include <stdint.h>
#include <stddef.h>

#define A64_SIGBLK_ENTRY_BYTES      3405ULL
#define A64_SIGBLK_MAX_ENTRIES      16U
#define A64_SIGBLK_STMT_BYTES       40U
#define A64_SIGBLK_MLDSA_SIG_BYTES  3309U
#define A64_SIGBLK_PQ_INPUT_BYTES   (4U + A64_SIGBLK_STMT_BYTES + A64_SIGBLK_MLDSA_SIG_BYTES)

/* Exact Stage-1 hybrid signature verification return codes. */
#define A64_SIGBLK_OK               0LL
#define A64_SIGBLK_ERR_FRAME        (-14LL)
#define A64_SIGBLK_ERR_ORDER        (-15LL)
#define A64_SIGBLK_ERR_ED           (-16LL)
#define A64_SIGBLK_ERR_THR          (-17LL)
#define A64_SIGBLK_ERR_PQ           (-122LL)

/* Deterministic platform-role (non-release) AOST1 key_id (os_capstone_pack.aln PLATFORM anchor). */
static const uint8_t CAP_A64_AOST1_PLAT_KEY_ID[32] = {
  0xf2, 0x58, 0xbc, 0x80, 0x27, 0x2b, 0x44, 0x38, 0x86, 0xf9, 0x50, 0xe6,
  0x41, 0x7b, 0x46, 0xfc, 0x06, 0x27, 0xf3, 0x60, 0x02, 0x39, 0x57, 0x0b,
  0x28, 0x3b, 0x0f, 0x8a, 0xac, 0x7d, 0x29, 0x39
};

static inline int a64_sigblk_mem_eq(const uint8_t *a, const uint8_t *b, uint64_t n) {
  uint8_t diff = 0U;
  for (uint64_t i = 0ULL; i < n; i++) {
    diff |= (uint8_t)(a[i] ^ b[i]);
  }
  return diff == 0U;
}

static inline int a64_sigblk_mem_lt(const uint8_t *a, const uint8_t *b, uint64_t n) {
  for (uint64_t i = 0ULL; i < n; i++) {
    if (a[i] < b[i]) {
      return 1;
    }
    if (a[i] > b[i]) {
      return 0;
    }
  }
  return 0;
}

/* Validates SIG-HYBRID-1 SigBlock framing (1..16 entries, exact length) and strict ascending
 * 32-byte key_id uniqueness BEFORE any cryptographic verification runs. */
static inline int64_t a64_sigblk_check_framing_and_order(const uint8_t *sig_buf,
                                                         uint64_t sig_buf_len) {
  if (sig_buf == NULL || sig_buf_len < 1ULL) {
    return A64_SIGBLK_ERR_FRAME;
  }
  uint8_t sig_cnt = sig_buf[0];
  if (sig_cnt < 1U || sig_cnt > A64_SIGBLK_MAX_ENTRIES ||
      sig_buf_len != 1ULL + A64_SIGBLK_ENTRY_BYTES * (uint64_t)sig_cnt) {
    return A64_SIGBLK_ERR_FRAME;
  }
  for (uint32_t i = 1U; i < (uint32_t)sig_cnt; i++) {
    const uint8_t *prev = sig_buf + 1U + (uint64_t)(i - 1U) * A64_SIGBLK_ENTRY_BYTES;
    const uint8_t *cur = sig_buf + 1U + (uint64_t)i * A64_SIGBLK_ENTRY_BYTES;
    if (!a64_sigblk_mem_lt(prev, cur, 32ULL)) {
      return A64_SIGBLK_ERR_ORDER;
    }
  }
  return A64_SIGBLK_OK;
}

/* Order-preserving monotonic ordinal key_id mapping fed into MIR-verified cap_hybrid_sig_count:
 *   i == 0              -> 1
 *   prev < ent          -> prev_ord + 1 (strictly ascending)
 *   prev == ent         -> prev_ord     (preserves duplicate -> rejected by cap_hybrid_sig_count)
 *   prev > ent          -> 0            (preserves out-of-order -> rejected by cap_hybrid_sig_count) */
static inline uint64_t a64_sigblk_next_ordinal(const uint8_t *sig_buf, uint32_t idx,
                                               uint64_t prev_ord) {
  if (idx == 0U) {
    return 1ULL;
  }
  const uint8_t *prev = sig_buf + 1U + (uint64_t)(idx - 1U) * A64_SIGBLK_ENTRY_BYTES;
  const uint8_t *ent = sig_buf + 1U + (uint64_t)idx * A64_SIGBLK_ENTRY_BYTES;
  if (a64_sigblk_mem_lt(prev, ent, 32ULL)) {
    return prev_ord + 1ULL;
  }
  if (a64_sigblk_mem_eq(prev, ent, 32ULL)) {
    return prev_ord;
  }
  return 0ULL;
}

/* Builds exact Section 2.5 statement: "AOSTS1\0" || u8(2 = BPK_KIND_RELEASE) || aosu1_hash[32]. */
static inline void a64_sigblk_build_stmt(const uint8_t aosu1_hash[32], uint8_t stmt_out[40]) {
  stmt_out[0] = 'A'; stmt_out[1] = 'O'; stmt_out[2] = 'S'; stmt_out[3] = 'T';
  stmt_out[4] = 'S'; stmt_out[5] = '1'; stmt_out[6] = 0U; stmt_out[7] = 2U;
  for (uint32_t i = 0U; i < 32U; i++) {
    stmt_out[8U + i] = aosu1_hash[i];
  }
}

/* Builds exact Section 2.5 ML-DSA-65 input: u32_le(40) || stmt[40] || mldsa65_sig[3309] (3,353 B). */
static inline void a64_sigblk_build_pq_input(const uint8_t stmt[40],
                                             const uint8_t mldsa_sig[3309],
                                             uint8_t out[A64_SIGBLK_PQ_INPUT_BYTES]) {
  out[0] = 40U; out[1] = 0U; out[2] = 0U; out[3] = 0U;
  for (uint32_t i = 0U; i < 40U; i++) {
    out[4U + i] = stmt[i];
  }
  for (uint32_t i = 0U; i < A64_SIGBLK_MLDSA_SIG_BYTES; i++) {
    out[44U + i] = mldsa_sig[i];
  }
}

/* Classifies an entry's 32-byte key_id into (is_known, is_rel) for cap_hybrid_sig_count. */
static inline void a64_sigblk_classify_key(const uint8_t ent_kid[32],
                                           const uint8_t rel_kid[32],
                                           const uint8_t plat_kid[32],
                                           uint64_t *out_is_known,
                                           uint64_t *out_is_rel) {
  if (a64_sigblk_mem_eq(ent_kid, rel_kid, 32ULL)) {
    *out_is_known = 1ULL;
    *out_is_rel = 1ULL;
  } else if (a64_sigblk_mem_eq(ent_kid, plat_kid, 32ULL)) {
    *out_is_known = 1ULL;
    *out_is_rel = 0ULL;
  } else {
    *out_is_known = 0ULL;
    *out_is_rel = 0ULL;
  }
}

/* Maps hybrid admission outcome and leg failure flags to canonical Stage-1 return codes. */
static inline int64_t a64_sigblk_finalize_rc(int64_t hybrid_admitted,
                                             int saw_pq_fail, int saw_ed_fail) {
  if (hybrid_admitted == 1LL) {
    return A64_SIGBLK_OK;
  }
  if (saw_pq_fail) {
    return A64_SIGBLK_ERR_PQ;
  }
  if (saw_ed_fail) {
    return A64_SIGBLK_ERR_ED;
  }
  return A64_SIGBLK_ERR_THR;
}

#endif /* ALIEN_OS_CAPSTONE_A64_SIGBLK_H */
