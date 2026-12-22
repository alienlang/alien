/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker ABI constants and live C hooks (kkeystore.h). */
#ifndef ALIENOS_KKEYSTORE_H
#define ALIENOS_KKEYSTORE_H

#include "capstone_ipc.h"
#include "kernel.h"

/* TPM_H_FRESH (112 B) pending state enum. */
#define AOSK_PEND_NONE 0u
#define AOSK_PEND_STAGED 2u

/* Ring-0 PQ scratch buffer (zeroed on exit; DMA-protected). */
extern u8 cap_pq_scratch[65536];

i64 kkeystore_op(u64 kind, u64 a0, u64 a1, const u8 *buf);
#define kkeystore_r3_inflight_count() ((u32)kkeystore_op(11, 0, 0, 0))
i64 kkeystore_syscall(unsigned caller_slot, u32 caller_dom, u64 caller_gen, u64 ks_cap, u64 op,
                      u64 arg1, u64 arg2, u64 buf_va, u64 buf_len, u64 *rdx_out);

#ifdef CAPSTONE_W1_TESTS
#define kkeystore_test_mint_files_cap(fg) ((u64)kkeystore_op(16, (fg), 0, 0))
#endif

#endif
