/* examples/alien_os/unified_a64/capstone_a64_sigblk.h -- Shared freestanding SIG-HYBRID-1
 * SigBlock ABI constants, platform-role key_id anchor, and compiled Typed Alien-S externs. */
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

/* Compiled MIR-verified --strict-unpriv Typed Alien-S SigBlock leaves (a64_os_user_leaves.aln). */
extern int64_t aos_a64_sigblk_check_order(const uint8_t *sig, uint64_t len);
extern int64_t aos_a64_sigblk_next_ord(const uint8_t *sig, uint64_t len, int64_t idx, int64_t prev_ord);
extern int64_t aos_a64_sigblk_build_stmt(const uint8_t *hash, uint64_t hlen, uint8_t *out, uint64_t olen);
extern int64_t aos_a64_sigblk_build_pq(const uint8_t *stmt, uint64_t slen,
                                       const uint8_t *msig, uint64_t mlen,
                                       uint8_t *out, uint64_t olen);
extern int64_t aos_a64_sigblk_classify_key(const uint8_t *ent, uint64_t elen,
                                           const uint8_t *rel_kid, uint64_t rlen,
                                           const uint8_t *plat_kid, uint64_t plen);
extern int64_t aos_a64_sigblk_finalize_rc(int64_t admit, int64_t saw_pq, int64_t saw_ed);
extern int64_t aos_a64_sigblk_pack_row(uint8_t *h_args, uint64_t hlen,
                                       int64_t idx, int64_t ord_id, int64_t flags);

#endif /* ALIEN_OS_CAPSTONE_A64_SIGBLK_H */
