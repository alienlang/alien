/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.c).
 * Thin Ring-0 CRB/FSM trampoline backed by MIR-verified freestanding Typed Alien-S leaves
 * in capstone_tpm{,2,3}_leaves.aln (and strictly test-only capstone_tpm_test_leaves.aln). */
#include "ktpm.h"
#include "kcapstone.h"

u8 g_tpm_cdi_auth[32], g_tpm_kek_root[32];
int g_tpm_frozen, g_tpm_pcr12_closed;
u64 g_tpm_svn_base, g_tpm_effective_svn, g_tpm_nv_write_count;

extern i64 ktpm2_crb_step(u8 *, i64, u8 *, i64, i64), ktpm3_s1_finish(u8 *, i64, u8 *, i64, u8 *, i64);
extern i64 ktpm3_fsm_step(u8 *, i64, u8 *, i64, u8 *, i64), ktpm3_util(u8 *, i64, u8 *, i64, u8 *, i64);
#ifdef CAPSTONE_W1_TESTS
extern i64 ktpm_leaf_build_cmd_hmac(u8 *, i64, const u8 *, i64, u8 *, i64);
extern i64 ktpm_leaf_verify_rsp_hmac(const u8 *, i64, u8 *, i64, u8 *, i64);
extern i64 ktpm_leaf_pcr_expected(const u8 *, i64, u8 *, i64, u8 *, i64);
extern i64 ktpm_test_hmac_io(u8 *, i64, u8 *, i64, i64, i64), ktpm_test_all(u8 *, i64, u8 *, i64, u8 *, i64);
#endif

_Static_assert(G_TPM_CRB_SIZE == 4096u && TPM_CRB_DATA_BUFFER_SIZE == 3968u &&
                   TPM_H_SRK == 2164367792u && TPM_H_SEED == 2164367793u &&
                   TPM_H_CTR_SVN == 27373582u && TPM_H_FRESH == 27373587u && TPM_H_MARKER == 27373576u &&
                   AOS_EAOSK_STALE == -121 && AOS_EKEY_SEALED == -123 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120,
               "ktpm MMIO/constant ABI mismatch with capstone_tpm{,2,3,_test}_leaves.aln");

static u8 g_tpm_sc[1024] __attribute__((aligned(8))), g_tpm_io[8024] __attribute__((aligned(8)));
static u8 g_tpm_fresh[1024] __attribute__((aligned(8)));
static u32 g_tpm_last_rc;

static i64 ktpm_crb_poll(void) {
    if (g64(g_tpm_io, 7936) == 2) g_tpm_last_rc = 0;
    for (i64 r;;) {
        r = ktpm2_crb_step((u8 *)(uintptr_t)G_TPM_CRB_MMIO, (i64)G_TPM_CRB_SIZE, g_tpm_io, sizeof g_tpm_io, (i64)clock_ns());
        if (r > 0) { for (i64 k = 0; k < r; k++) __asm__ volatile("pause"); continue; }
        g_tpm_frozen = (int)g64(g_tpm_io, 7952);
        if (g64(g_tpm_io, 7936) == 0 || g64(g_tpm_io, 7968) != 0) {
            u64 fl[2] = {64, 0};
            (void)ktpm3_util(g_tpm_fresh, sizeof g_tpm_fresh, g_tpm_io, 0, (u8 *)fl, sizeof fl);
        }
        p64(g_tpm_io, 8008, (u64)r);
        return r;
    }
}

static i64 ktpm_exec(int op, u8 *ctx, i64 clen) {
    p64(g_tpm_io, 8000, (u64)op | ((u64)(g_tpm_frozen ? 1u : 0u) << 16));
    for (i64 act;;) {
        if ((act = ktpm3_fsm_step(ctx, clen, g_tpm_io, sizeof g_tpm_io, g_tpm_sc, sizeof g_tpm_sc)) <= 0) return act;
        i64 cr = ktpm_crb_poll();
        p64(g_tpm_io, 8000, (g64(g_tpm_io, 8000) & ~((1ull << 16) | (1ull << 24))) |
                            ((u64)(g_tpm_frozen ? 1u : 0u) << 16) | ((cr == 0 ? 1ull : 0ull) << 24));
    }
}

i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active, const char **err_tag, const char **err_reason) {
    static u8 sctx[2048] __attribute__((aligned(8)));
    memcpy(g_tpm_io, aosu1_hash, 32);
    p64(sctx, 1048, rel_svn);
    sctx[1672] = pq_active;
    p64(sctx, 1976, ktpm_exec(0, sctx, sizeof sctx) == 0 ? 1ull : 0ull);
    i64 rc = ktpm3_s1_finish(sctx, sizeof sctx, g_tpm_fresh, sizeof g_tpm_fresh, g_tpm_sc, sizeof g_tpm_sc);
    if (rc != 0) {
        g_tpm_pcr12_closed = (int)g64(sctx, 1952);
        if (g64(sctx, 1960)) { (void)ktpm3_util(g_tpm_cdi_auth, 32, 0, 0, 0, 0); (void)ktpm3_util(g_tpm_kek_root, 32, 0, 0, 0, 0); }
        *err_tag = (const char *)(sctx + 1856);
        *err_reason = (const char *)(sctx + 1888);
        return rc;
    }
    g_tpm_svn_base = g64(sctx, 0); g_tpm_effective_svn = g64(sctx, 8); g_tpm_pcr12_closed = (int)g64(sctx, 16);
    memcpy(g_tpm_cdi_auth, g_tpm_sc, 32); memcpy(g_tpm_kek_root, g_tpm_sc + 32, 32);
    uart_write((const char *)(g_tpm_sc + 64), (size_t)g64(sctx, 24));
    (void)ktpm3_util(g_tpm_sc, 64, 0, 0, 0, 0);
    return 0;
}

void ktpm_sha256_pub(const void *data, u64 n, u8 out[32]) { cap_sha256(data, (i64)n, out, 32, g_tpm_sc, 512); }
void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) {
    u64 dlen = 0;
    while (domain[dlen] && dlen < 115u) dlen++;
    (void)ktpm3_util((u8 *)ikm, (i64)ikm_len, (u8 *)domain, (i64)dlen, g_tpm_sc, sizeof g_tpm_sc);
    memcpy(out, g_tpm_sc, 32);
    (void)ktpm3_util(g_tpm_sc, 32, 0, 0, 0, 0);
}
int ktpm_go_idle_quiesce_pub(void) { return (int)ktpm_exec(4, g_tpm_fresh, sizeof g_tpm_fresh); }

static i64 ktpm_fresh_io(int wr, u8 *buf, const u8 *pre, int *settled) {
    if (settled) *settled = 0;
    p64(g_tpm_fresh, 144, g_tpm_nv_write_count);
    p64(g_tpm_io, 8016, (u64)((wr ? 2 : 0) | (pre ? 4 : 0) | (buf ? 8 : 0) | (g_tpm_frozen ? 32 : 0)));
    if (wr && buf) memcpy(g_tpm_sc, buf, 112u);
    if (pre) memcpy(g_tpm_fresh + 336, pre, 112u);
    i64 res = ktpm_exec(1, g_tpm_fresh, sizeof g_tpm_fresh);
    g_tpm_frozen = (int)g32(g_tpm_fresh, 160); g_tpm_nv_write_count = g64(g_tpm_fresh, 144); g_tpm_last_rc = g32(g_tpm_fresh, 168);
    if (settled) *settled = (int)g32(g_tpm_fresh, 200);
    if (!wr && buf && res == 0) memcpy(buf, g_tpm_sc, 112u);
    return res == 0 ? 0 : (i64)g64(g_tpm_fresh, 208);
}
i64 ktpm_fresh_read(u8 out[112]) { return ktpm_fresh_io(0, out, NULL, NULL); }
i64 ktpm_fresh_write(const u8 in[112]) { return ktpm_fresh_io(1, (u8 *)in, NULL, NULL); }
i64 ktpm_fresh_write_settled(const u8 pre[112], const u8 post[112], int *out) { return ktpm_fresh_io(1, (u8 *)post, pre, out); }
static i64 ktpm_simple(int kind) {
    u8 uctx[64];
    i64 res = ktpm_exec(kind, uctx, sizeof uctx);
    return kind == 3 ? (res ? AOS_ETPM_FAULT : (++g_tpm_nv_write_count, 0)) : (res ? (i64)g64(uctx, 16) : 0);
}
i64 ktpm_ctr_svn_increment(void) { return ktpm_simple(3); }
i64 ktpm_try_unseal_post_stage1(void) { return ktpm_simple(2); }

#ifdef CAPSTONE_W1_TESTS
void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn) {
    (void)rel_svn;
    static u8 tc[2048] __attribute__((aligned(8)));
    (void)ktpm3_util(tc, sizeof tc, 0, 0, 0, 0);
    p64(tc, 0, test_mode);
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
    p64(tc, 32, 2u);
#else
    p64(tc, 32, 1u);
#endif
    for (;;) {
        p64(tc, 24, g_tpm_last_rc); p64(tc, 40, g_tpm_pcr12_closed ? 1u : 0u);
        p64(tc, 1952, (u64)g_tpm_frozen); p64(tc, 1960, clock_ns());
        i64 act = ktpm_test_all((u8 *)(uintptr_t)G_TPM_CRB_MMIO, (i64)G_TPM_CRB_SIZE, tc, sizeof tc, g_tpm_io, sizeof g_tpm_io);
        if (act == 8) continue;
        if (act == 0 || act == 6) { uart_write((const char *)(tc + 1800), (size_t)g64(tc, 1968)); if (act == 0) poweroff(0); }
        else if (act == 1) { p64(tc, 592, (u64)ktpm_crb_poll()); p64(tc, 600, g64(g_tpm_io, 7976)); }
        else if (act == 2) {
            i64 cl = ktpm_leaf_build_cmd_hmac(g_tpm_io, TPM_CRB_DATA_BUFFER_SIZE, tc + 1184, (i64)g64(tc, 624), g_tpm_sc, sizeof g_tpm_sc), v = -1;
            if (cl >= 0 && (ktpm_test_hmac_io(tc, sizeof tc, g_tpm_io, sizeof g_tpm_io, 0, cl), ktpm_crb_poll() == 0)) {
                i64 so = ktpm_test_hmac_io(tc, sizeof tc, g_tpm_io, sizeof g_tpm_io, 2, 0);
                v = ktpm_leaf_verify_rsp_hmac(g_tpm_io + 3968, TPM_CRB_DATA_BUFFER_SIZE, tc + so, 96, g_tpm_sc, sizeof g_tpm_sc);
                g_tpm_last_rc = (u32)ktpm_test_hmac_io(tc, sizeof tc, g_tpm_io, sizeof g_tpm_io, 1, v);
            } else (void)ktpm_test_hmac_io(tc, sizeof tc, g_tpm_io, sizeof g_tpm_io, 1, -1);
        } else if (act == 3) p64(tc, 592, (u64)ktpm_try_unseal_post_stage1());
        else if (act == 4) (void)ktpm_leaf_pcr_expected(aosu1_hash, 32, tc + 200, 64, g_tpm_sc, sizeof g_tpm_sc);
        else if (act == 5) { u32 tmp = 0u; __asm__ volatile("movl (%1), %0" : "=r"(tmp) : "r"((u64)(G_TPM_CRB_MMIO + 1u)) : "memory"); (void)tmp; }
        else __asm__ volatile("pause");
    }
}
#endif
