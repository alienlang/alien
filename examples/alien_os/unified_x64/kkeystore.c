/* AlienOS Capstone V2.1 Ring-0 KeystoreCap Broker & Encrypted AOSKBLK1 CoW (kkeystore.c).
 * Holds shared Ring-0 keystore buffers and compile-time ABI locks; ks_run_fsm and shims emit
 * from Pure-Alien x64_kks_fsm_emit.aln / x64_kcap_emit.aln around MIR-verified Typed Alien-S
 * leaves in capstone_ks{,2,3,4,5,_aead,_test}_leaves.aln. */
#include "kkeystore.h"
#include "kcapstone.h"
#include "ktpm.h"

u8 cap_pq_scratch[65536] __attribute__((aligned(4096)));
u8 g_ks[83200] __attribute__((aligned(8))), g_ks_caps[1792] __attribute__((aligned(8)));

_Static_assert(AOSK_PEND_NONE == 0u && AOSK_PEND_STAGED == 2u && ST_ND == 16 &&
                   G_DMA_STAGE_LEN == 262144ULL && BOOT_ERR_CLEAN == 1 && AOS_EPERM == -1 &&
                   AOS_EAGAIN == -11 && AOS_ENOMEM == -12 && AOS_EINVAL == -22 &&
                   AOS_ESTALE == -117 && AOS_EREVOKED == -118 && AOS_EAOSK_STALE == -121 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 && AOS_EKEY_SEALED == -123 &&
                   KS_OP_MASK_R3 == 16352u && KS_OP_MASK_ALL == 16382u,
               "kkeystore constant ABI mismatch with capstone_ks{,2,3,4,5,_test}_leaves.aln");
