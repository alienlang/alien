/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.h). */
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
#define g_tpm_cdi_auth (g_tpm_pub.cdi_auth)
#define g_tpm_kek_root (g_tpm_pub.kek_root)
#define g_tpm_svn_base (g_tpm_pub.svn_base)
#define g_tpm_effective_svn (g_tpm_pub.effective_svn)
#define g_tpm_nv_write_count (g_tpm_pub.nv_write_count)
#define g_tpm_frozen (g_tpm_pub.frozen)
#define g_tpm_pcr12_closed (g_tpm_pub.pcr12_closed)

/* Stage-1 V2.1 TPM lifecycle: Startup -> S0..S6 prefix lattice -> cleanup/provision ->
 * SVN anti-rollback -> PolicyPCR12+Unseal -> HKDF(CDI_auth, KEK_root) -> PCR 12/13 closure.
 * Returns 0 on success, or negative AOS_E* on failure (with *err_tag / *err_reason set). */
i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active, const char **err_tag,
                     const char **err_reason);

/* Public helpers for kkeystore.c (op: 0=fresh_read, 1=fresh_write[_settled], 2=unseal, 3=svn_inc).
 */
void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]);
i64 ktpm_op(int op, u8 *buf, const u8 *pre, int *settled);

#ifdef CAPSTONE_W1_TESTS
/* Wave V2.1-W1 in-guest CRB transport spike & NEG-10a test runner (unified_test.elf ONLY). */
void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn);
#endif

#endif
