/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.h). */
#ifndef ALIENOS_KKEYSTORE_H
#define ALIENOS_KKEYSTORE_H

#include "capstone_ipc.h"
#include "kernel.h"

/* TPM_H_FRESH (112 B) pending state enum. */
#define AOSK_PEND_NONE 0u
#define AOSK_PEND_RESERVED 1u
#define AOSK_PEND_STAGED 2u
#define AOSK_PEND_GENESIS_RESERVED 3u

/* Ring-0 PQ scratch buffer (zeroed on exit; DMA-protected). */
extern u8 cap_pq_scratch[65536];

/* Unified Ring-0 Keystore lifecycle & Region-3 dispatch (kind: 0=bind_init_gen, 1=preload_r3,
 * 2=reap_step, 3=init_root, 4=r3_blk_write, 5=dom_cut2, 6=r3_blk_flush, 7=r3_inval_lba_locked,
 * 8=r3_write_admit_locked, 9=r3_write_done_locked, 10=dom_cut1, 11=r3_inflight_count). */
i64 kkeystore_op(u64 kind, u64 a0, u64 a1, const u8 *buf);
#define kkeystore_r3_inflight_count() ((u32)kkeystore_op(11, 0, 0, 0))

/* SYS_KEYSTORE_OP (27) handler. Returns RAX; writes OutcomeCode to *rdx_out. */
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen, u64 ks_cap, u64 op,
                      u64 arg1, u64 arg2, u64 buf_va, u64 buf_len, u64 *rdx_out);

/* Stage-1 C-PQ1 / Classical signature admission helper calling extracted leaves. */
i64 kkeystore_stage1_verify_sigs(int frame_ok, u64 n_entries, u64 thr_release,
                                 const u64 *entries_5x, int pq_mode);

#ifdef CAPSTONE_W1_TESTS
/* Wave V2.1-W2/W3 in-guest test & CAP-B4 benchmark runner (unified_test.elf ONLY). */
void kkeystore_run_v21_test(u64 test_mode, u64 rel_svn);
u64 kkeystore_test_q(i64 op, i64 arg);
u64 kkeystore_test_mint_files_cap(u64 fgen);
#endif

#endif
