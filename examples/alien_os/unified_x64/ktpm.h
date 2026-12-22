/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver ABI constants and public state layout (ktpm.h).
 */
#ifndef ALIENOS_KTPM_H
#define ALIENOS_KTPM_H

#include "kernel.h"

/* Normative 5-handle CAPSTONE-VTPM-V1 inventory (reusing Appendix B.12 handles). */
#define TPM_H_SRK 0x8101A1B0u
#define TPM_H_SEED 0x8101A1B1u
#define TPM_H_CTR_SVN 0x01A1B00Eu
#define TPM_H_FRESH 0x01A1B013u
#define TPM_H_MARKER 0x01A1B008u

/* Ring-0 derived key custody & TPM public state at g_tpm_io[8032..8160) (scrubbed on fault). */
struct tpm_pub {
  u8 cdi_auth[32], kek_root[32];
  u64 svn_base, effective_svn, nv_write_count;
  int frozen, pcr12_closed;
  u32 last_rc, settled;
  u64 op_mode, aux0, aux1;
};
extern u8 g_tpm_io[8160];
#define g_tpm_pub (*(struct tpm_pub *)(g_tpm_io + 8032))
#define g_tpm_effective_svn (g_tpm_pub.effective_svn)

#endif
