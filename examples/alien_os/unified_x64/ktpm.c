/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.c).
 * Holds the shared Ring-0 CRB I/O buffer and compile-time ABI locks; CRB poll/exec/Stage-1/HKDF/
 * op/test trampolines emit from Pure-Alien x64_kshim_emit.aln around MIR-verified Typed Alien-S
 * leaves in capstone_tpm{,2,3,4,_test}_leaves.aln. */
#include "ktpm.h"
#include "kcapstone.h"

u8 g_tpm_io[8160] __attribute__((aligned(8)));

_Static_assert(
    G_TPM_CRB_MMIO == 0xd0005000ull && G_TPM_CRB_SIZE == 4096u &&
        TPM_CRB_DATA_BUFFER_SIZE == 3968u && TPM_H_SRK == 2164367792u &&
        TPM_H_SEED == 2164367793u && TPM_H_CTR_SVN == 27373582u && TPM_H_FRESH == 27373587u &&
        TPM_H_MARKER == 27373576u && AOS_EAOSK_STALE == -121 && AOS_EKEY_SEALED == -123 &&
        AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 && sizeof(struct tpm_pub) == 128 &&
        offsetof(struct tpm_pub, svn_base) == 64 && offsetof(struct tpm_pub, frozen) == 88 &&
        offsetof(struct tpm_pub, last_rc) == 96 && offsetof(struct tpm_pub, settled) == 100 &&
        offsetof(struct tpm_pub, op_mode) == 104,
    "ktpm MMIO/constant/pub ABI mismatch with x64_kshim_emit.aln & capstone_tpm*_leaves.aln");
