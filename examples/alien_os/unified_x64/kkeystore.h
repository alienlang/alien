/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.h). */
#ifndef ALIENOS_KKEYSTORE_H
#define ALIENOS_KKEYSTORE_H

#include "kernel.h"

/* SYS_KEYSTORE_OP (27) opcodes (Section 2.4). */
#define KS_OP_COUNTER_READ      1u
#define KS_OP_COUNTER_ADVANCE   2u
#define KS_OP_CAP_MINT          3u
#define KS_OP_CAP_REVOKE        4u
#define KS_OP_AOSK_RECONCILE    5u
#define KS_OP_AOSK_RESERVE      6u
#define KS_OP_AOSK_SEAL_BLOCK   7u
#define KS_OP_AOSK_UNSEAL_BLOCK 8u
#define KS_OP_AOSK_STAGE_ROOT   9u
#define KS_OP_AOSK_COMMIT       10u
#define KS_OP_AOSK_ABORT        11u
#define KS_OP_AOSK_GENESIS      12u
#define KS_OP_AOSK_ATTACH_READ  13u

#define KS_CAP_FLAG_ONESHOT     1u

#define KS_OP_MASK_INIT  ((1u << 1) | (1u << 2) | (1u << 3) | (1u << 4))
#define KS_OP_MASK_R3    ((1u << 5) | (1u << 6) | (1u << 7) | (1u << 8) | \
                          (1u << 9) | (1u << 10) | (1u << 11) | (1u << 12) | (1u << 13))
#define KS_OP_MASK_ALL   (KS_OP_MASK_INIT | KS_OP_MASK_R3)

/* OutcomeCode returned in RDX (Section 2.4). */
#define BOOT_OK                 0u
#define BOOT_ERR_CLEAN          1u
#define BOOT_ERR_INDET          2u
#define BOOT_COMMITTED_REPAIR   3u

/* TPM_H_FRESH (112 B) pending state enum. */
#define AOSK_PEND_NONE              0u
#define AOSK_PEND_RESERVED          1u
#define AOSK_PEND_STAGED            2u
#define AOSK_PEND_GENESIS_RESERVED  3u

/* Extracted Typed Alien-S V2.1 decision leaves (capstone_v21_leaves.aln). */
extern i64 cap_ks_op_admit(const u8 *args, u64 len);
extern i64 cap_aosk_fresh_admit(const u8 *args, u64 len);
extern i64 cap_hybrid_sig_count(const u8 *args, u64 len);
extern i64 cap_classical_sig_count(const u8 *args, u64 len);

/* Ring-0 bounce & PQ scratch buffers (zeroed on exit; DMA-protected). */
extern u8 g_ks_req_buf[4096];
extern u8 g_ks_rsp_buf[4096];
extern u8 cap_pq_scratch[65536];

/* Constant-time freestanding AES-256-GCM-SIV (RFC 8452, zero SSE/AVX). */
int cap_aes256_gcm_siv_seal(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *pt, u64 pt_len,
                            u8 *ct_out, u8 tag_out[16]);
int cap_aes256_gcm_siv_open(const u8 key[32], const u8 nonce[12],
                            const u8 *aad, u64 aad_len,
                            const u8 *ct, u64 ct_len,
                            const u8 tag[16], u8 *pt_out);

/* Canonical 112-byte TPM_H_FRESH anchor validator (Section 2.4). */
int aosk_anchor_wellformed(const u8 a[112]);

/* Initialize root KeystoreCap for init (dom=2) after Stage-1 TPM init. */
void kkeystore_init_root(u64 aosu1_svn);
void kkeystore_bind_init_gen(u64 init_gen);
void kkeystore_stage1_preload_r3(void);

/* SYS_KEYSTORE_OP (27) handler. Returns RAX; writes OutcomeCode to *rdx_out. */
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen,
                      u64 ks_cap, u64 op, u64 arg1, u64 arg2,
                      u64 buf_va, u64 buf_len, u64 *rdx_out);

/* Deferred Cut-2 reaper handoff for KeystoreOpMutex contention & inflight drain.
 * Returns 0 if idle, 1 if still pending, 2 when deferred files Cut-2 just completed. */
int kkeystore_reap_step(void);

/* Region-3 SYS_BLK_IO atomic write admission / completion & superblock tracking hooks. */
int kkeystore_r3_write_admit_locked(u32 lba);
void kkeystore_r3_write_done_locked(void);
int kkeystore_r3_write_admit(u32 lba);
void kkeystore_r3_write_done(void);
u32 kkeystore_r3_inflight_count(void);
void kkeystore_r3_on_blk_write(u32 rel_lba, const u8 sec4k[4096]);
void kkeystore_r3_on_blk_flush(void);
void kkeystore_r3_invalidate_lba_locked(u32 rel_lba);

/* Domain retirement hooks (Cut-1 under SchedLock; Cut-2 reaper returns 1 done / 0 deferred). */
void kkeystore_on_dom_cut1(u32 dom, u64 dying_gen);
int kkeystore_on_dom_cut2(u32 dom, u64 dying_gen);

/* Stage-1 C-PQ1 / Classical signature admission helper calling extracted leaves. */
i64 kkeystore_stage1_verify_sigs(int frame_ok, u64 n_entries, u64 thr_release,
                                 const u64 *entries_5x, int pq_mode);

#ifdef CAPSTONE_W1_TESTS
/* Wave V2.1-W2/W3 in-guest test & CAP-B4 benchmark runner (unified_test.elf ONLY). */
void kkeystore_run_v21_test(u64 test_mode, u64 rel_svn);
void kkeystore_run_v21_genesis_crash_setup(u64 rel_svn);
void kkeystore_run_v21_gen1_sb_crash_setup(u64 rel_svn);
int kkeystore_test_r3_tx_write_valid(u32 rel_lba);
int kkeystore_test_r3_disk_slot_valid(u32 slot_idx);
u64 kkeystore_test_cur_gen(void);
void kkeystore_test_reset_bitmap_ready(void);
u64 kkeystore_test_mint_files_cap(u64 fgen);
u64 kkeystore_test_reap_pending(void);
u64 kkeystore_test_tx_token(void);
int kkeystore_test_bitmap_ready(void);
#endif

#endif
