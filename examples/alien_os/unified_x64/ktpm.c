/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.c).
 * Thin Ring-0 CRB/FSM trampoline backed by MIR-verified freestanding Typed Alien-S leaves
 * in capstone_tpm{,2,3,4}_leaves.aln (and strictly test-only capstone_tpm_test_leaves.aln). */
#include "ktpm.h"
#include "kcapstone.h"

u8 g_tpm_io[8160] __attribute__((aligned(8)));
static u8 g_tpm_sc[1024] __attribute__((aligned(8))), g_tpm_fresh[1024] __attribute__((aligned(8)));

extern i64 ktpm4_crb_poll(u8 *, i64, u8 *, i64, u8 *, i64),
    ktpm4_util(u8 *, i64, u8 *, i64, u8 *, i64);
#ifdef CAPSTONE_W1_TESTS
extern i64 ktpm_test_all(u8 *, i64, u8 *, i64, u8 *, i64);
#endif

_Static_assert(G_TPM_CRB_SIZE == 4096u && TPM_CRB_DATA_BUFFER_SIZE == 3968u &&
                   TPM_H_SRK == 2164367792u && TPM_H_SEED == 2164367793u &&
                   TPM_H_CTR_SVN == 27373582u && TPM_H_FRESH == 27373587u &&
                   TPM_H_MARKER == 27373576u && AOS_EAOSK_STALE == -121 &&
                   AOS_EKEY_SEALED == -123 && AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120 &&
                   sizeof(struct tpm_pub) == 128 && offsetof(struct tpm_pub, svn_base) == 64 &&
                   offsetof(struct tpm_pub, frozen) == 88 &&
                   offsetof(struct tpm_pub, last_rc) == 96 &&
                   offsetof(struct tpm_pub, op_mode) == 104,
               "ktpm MMIO/constant/pub ABI mismatch with capstone_tpm{,2,3,4,_test}_leaves.aln");

static i64 ktpm_crb_poll(void) {
  for (i64 r;;) {
    p64(g_tpm_io, 8024, clock_ns());
    r = ktpm4_crb_poll((u8 *)(uintptr_t)G_TPM_CRB_MMIO, (i64)G_TPM_CRB_SIZE, g_tpm_io,
                       sizeof g_tpm_io, g_tpm_fresh, sizeof g_tpm_fresh);
    if (r <= 0)
      return r;
    for (i64 k = 0; k < r; k++)
      __asm__ volatile("pause");
  }
}

static i64 ktpm_exec(int op, u8 *ctx, i64 clen, u64 aux) {
  g_tpm_pub.op_mode = (u64)op;
  g_tpm_pub.aux0 = 0;
  g_tpm_pub.aux1 = aux;
  while (ktpm4_util(ctx, clen, g_tpm_io, sizeof g_tpm_io, g_tpm_sc, sizeof g_tpm_sc) > 0)
    (void)ktpm_crb_poll();
  return (i64)g_tpm_pub.aux1;
}

i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active, const char **err_tag,
                     const char **err_reason) {
  static u8 sctx[2048] __attribute__((aligned(8)));
  memcpy(g_tpm_io, aosu1_hash, 32);
  p64(sctx, 1048, rel_svn);
  sctx[1672] = pq_active;
  (void)ktpm_exec(0, sctx, sizeof sctx, 0);
  g_tpm_pub.op_mode = 10;
  g_tpm_pub.aux1 = (u64)ktpm4_util(sctx, sizeof sctx, g_tpm_fresh, sizeof g_tpm_fresh, g_tpm_sc,
                                   sizeof g_tpm_sc);
  i64 rc = ktpm4_util(sctx, sizeof sctx, g_tpm_io, sizeof g_tpm_io, g_tpm_sc, sizeof g_tpm_sc);
  if (rc != 0) {
    *err_tag = (const char *)(sctx + 1856);
    *err_reason = (const char *)(sctx + 1888);
    return rc;
  }
  uart_write((const char *)(g_tpm_sc + 64), (size_t)g64(sctx, 24));
  return 0;
}

void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) {
  u64 dlen = 0;
  while (domain[dlen] && dlen < 115u)
    dlen++;
  (void)ktpm4_util((u8 *)ikm, (i64)ikm_len, (u8 *)domain, (i64)dlen, g_tpm_sc, sizeof g_tpm_sc);
  memcpy(out, g_tpm_sc, 32);
  memset(g_tpm_sc, 0, 32);
}

i64 ktpm_op(int op, u8 *buf, const u8 *pre, int *settled) {
  if (op >= 2) {
    u8 uctx[64];
    return ktpm_exec(op, uctx, sizeof uctx, 0);
  }
  if (op && buf)
    memcpy(g_tpm_sc, buf, 112u);
  if (pre)
    memcpy(g_tpm_fresh + 336, pre, 112u);
  i64 rc = ktpm_exec(1, g_tpm_fresh, sizeof g_tpm_fresh,
                     (u64)((op ? 2 : 0) | (pre ? 4 : 0) | (buf ? 8 : 0)));
  if (settled)
    *settled = (int)g_tpm_pub.settled;
  if (!op && buf && rc == 0)
    memcpy(buf, g_tpm_sc, 112u);
  return rc;
}

#ifdef CAPSTONE_W1_TESTS
void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn) {
  (void)rel_svn;
  static u8 tc[2048] __attribute__((aligned(8)));
  memset(tc, 0, sizeof tc);
  p64(tc, 0, test_mode);
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
  p64(tc, 32, 2u);
#else
  p64(tc, 32, 1u);
#endif
  for (;;) {
    p64(tc, 1960, clock_ns());
    i64 act = ktpm_test_all((u8 *)(uintptr_t)G_TPM_CRB_MMIO, (i64)G_TPM_CRB_SIZE, tc, sizeof tc,
                            g_tpm_io, sizeof g_tpm_io);
    if (act == 8)
      continue;
    if (act == 0 || act == 6) {
      uart_write((const char *)(tc + 1800), (size_t)g64(tc, 1968));
      if (act == 0)
        poweroff(0);
    } else if (act == 1 || act == 3)
      p64(tc, 592, (u64)(act == 1 ? ktpm_crb_poll() : ktpm_op(2, NULL, NULL, NULL)));
    else if (act == 2) {
      g_tpm_pub.op_mode = 11;
      p64(tc, 592,
          (u64)ktpm4_util(tc + 1184, (i64)g64(tc, 624), g_tpm_io, sizeof g_tpm_io, g_tpm_sc,
                          sizeof g_tpm_sc));
    } else if (act == 9)
      p64(tc, 592,
          (u64)ktpm4_util(g_tpm_io + 3968, TPM_CRB_DATA_BUFFER_SIZE, tc + g64(tc, 1984), 96,
                          g_tpm_sc, sizeof g_tpm_sc));
    else if (act == 4)
      (void)ktpm4_util((u8 *)aosu1_hash, 32, tc + 200, 64, g_tpm_sc, sizeof g_tpm_sc);
    else if (act == 5) {
      u32 tmp = 0u;
      __asm__ volatile("movl (%1), %0" : "=r"(tmp) : "r"((u64)(G_TPM_CRB_MMIO + 1u)) : "memory");
      (void)tmp;
    } else
      __asm__ volatile("pause");
  }
}
#endif
