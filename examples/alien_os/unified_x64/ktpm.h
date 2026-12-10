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

/* Ring-0 derived key custody (never leaves Ring 0; scrubbed on fault/shutdown). */
extern u8 g_tpm_cdi_auth[32];
extern u8 g_tpm_kek_root[32];
extern int g_tpm_frozen;
extern u64 g_tpm_svn_base;
extern u64 g_tpm_effective_svn;

/* Stage-1 V2.1 TPM lifecycle: Startup -> S0..S6 prefix lattice -> cleanup/provision ->
 * SVN anti-rollback -> PolicyPCR12+Unseal -> HKDF(CDI_auth, KEK_root) -> PCR 12/13 closure.
 * Returns 0 on success, or negative AOS_E* on failure (with *err_tag / *err_reason set). */
i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active,
                     const char **err_tag, const char **err_reason);

/* Public helpers for kkeystore.c (Ring-0 KeystoreCap broker). */
void ktpm_sha256_pub(const void *data, u64 n, u8 out[32]);
void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]);
int ktpm_go_idle_quiesce_pub(void);
i64 ktpm_fresh_read(u8 out112[112]);
i64 ktpm_fresh_write(const u8 in112[112]);
i64 ktpm_fresh_write_settled(const u8 pre_anchor[112], const u8 post_anchor[112], int *settled_post_out);
i64 ktpm_ctr_svn_increment(void);
i64 ktpm_try_unseal_post_stage1(void);
extern int g_tpm_pcr12_closed;
extern u64 g_tpm_nv_write_count;

#ifdef CAPSTONE_W1_TESTS
/* Wave V2.1-W1 in-guest CRB transport spike & NEG-10a test runner (unified_test.elf ONLY). */
void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn);
#endif

#endif
