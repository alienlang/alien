/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.c).
 * Thin Ring-0 CRB & FSM runner backed by MIR-verified freestanding Typed Alien-S leaves
 * in capstone_tpm{,2}_leaves.aln (and strictly test-only capstone_tpm_test_leaves.aln). */
#include "ktpm.h"
#include "kcapstone.h"

u8 g_tpm_cdi_auth[32];
u8 g_tpm_kek_root[32];
int g_tpm_frozen;
u64 g_tpm_svn_base;
u64 g_tpm_effective_svn;
int g_tpm_pcr12_closed = 0;
u64 g_tpm_nv_write_count = 0;

/* ---- Freestanding Typed Alien-S TPM 2.0 Leaf Prototypes (capstone_tpm{,2,_test}_leaves.aln) ---- */
extern i64 tpm_zero_range(u8 *buf, i64 blen, i64 off, i64 n);
extern i64 ktpm_leaf_hkdf_sha256(const u8 *ikm, i64 ikm_len, const u8 *dom, i64 dom_len, u8 *sc, i64 sc_len);
extern i64 ktpm2_crb_step(u8 *regs, i64 rlen, u8 *io, i64 iolen, i64 now_ns);
extern i64 ktpm2_fsm_dispatch(u8 *ctx, i64 clen, u8 *io, i64 iolen, u8 *sc, i64 sclen);
extern i64 ktpm2_stage1_prep(u8 *sctx, i64 slen, const u8 *aosu1, i64 alen, u8 *sc, i64 sclen);
extern i64 ktpm2_quiesce_cmd(u8 *io, i64 iolen, u8 *fctx, i64 flen, i64 frozen);
extern i64 ktpm2_stage1_post(u8 *sctx, i64 slen, u8 *fctx, i64 flen);
extern i64 ktpm2_fresh_prep_post(u8 *fctx, i64 flen, u8 *buf, i64 blen, i64 flags);
#ifdef CAPSTONE_W1_TESTS
extern i64 ktpm_leaf_build_cmd_hmac(u8 *cmd, i64 cmd_len, const u8 *req, i64 req_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_verify_rsp_hmac(const u8 *rsp, i64 rsp_len, u8 *sm, i64 sm_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_pcr_expected(const u8 *aosu1, i64 a_len, u8 *out, i64 out_len, u8 *sc, i64 sc_len);
extern i64 ktpm_test_crb_step(u8 *regs, i64 rlen, u8 *tc, i64 tclen, i64 now_ns);
extern i64 ktpm_test_run_step(u8 *tc, i64 tclen, u8 *io, i64 iolen);
#endif

_Static_assert(G_TPM_CRB_SIZE == 4096u && TPM_CRB_DATA_BUFFER_SIZE == 3968u &&
                   TPM_H_SRK == 2164367792u && TPM_H_SEED == 2164367793u &&
                   TPM_H_CTR_SVN == 27373582u && TPM_H_FRESH == 27373587u && TPM_H_MARKER == 27373576u &&
                   AOS_EAOSK_STALE == -121 && AOS_EKEY_SEALED == -123 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120,
               "ktpm MMIO/constant ABI mismatch with capstone_tpm{,2,_test}_leaves.aln");

static u8 g_tpm_sha_scratch[1024] __attribute__((aligned(8)));
static u8 g_tpm_io[8000] __attribute__((aligned(8)));
static u8 g_tpm_fresh[1024] __attribute__((aligned(8)));
static u32 g_tpm_last_rc = 0;

static void ktpm_zero(void *p, u64 n) {
    if (n > 0) (void)tpm_zero_range((u8 *)p, (i64)n, 0, (i64)n);
}

static inline u8 *ktpm_regs(void) { return (u8 *)(uintptr_t)G_TPM_CRB_MMIO; }

static u32 ktpm_le32(const u8 *p) {
    u32 v;
    __builtin_memcpy(&v, p, 4);
    return v;
}

static u64 ktpm_le64(const u8 *p) {
    u64 v;
    __builtin_memcpy(&v, p, 8);
    return v;
}

static void ktpm_wr_le64(u8 *p, u64 v) { __builtin_memcpy(p, &v, 8); }

static void ktpm_hkdf_sha256(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) {
    u64 dlen = 0;
    while (domain[dlen] && dlen < 115u) dlen++;
    if (ktpm_leaf_hkdf_sha256(ikm, (i64)ikm_len, (const u8 *)domain, (i64)dlen,
                              g_tpm_sha_scratch, sizeof g_tpm_sha_scratch) == 0)
        memcpy(out, g_tpm_sha_scratch, 32);
    else
        ktpm_zero(out, 32);
    ktpm_zero(g_tpm_sha_scratch, 32);
}

/* ---- Ring-0 PTP CRB Checked-MMIO Transport & Generic FSM Loop ---- */
static i64 ktpm_crb_run(int mode, u32 cmd_len) {
    ktpm_wr_le64(g_tpm_io + 7936, (u64)mode);
    ktpm_wr_le64(g_tpm_io + 7952, (u64)g_tpm_frozen);
    ktpm_wr_le64(g_tpm_io + 7960, (u64)cmd_len);
    ktpm_wr_le64(g_tpm_io + 7984, 0);
    if (mode == 2) g_tpm_last_rc = 0;
    for (;;) {
        i64 r = ktpm2_crb_step(ktpm_regs(), (i64)G_TPM_CRB_SIZE, g_tpm_io, sizeof g_tpm_io, (i64)clock_ns());
        if (r > 0) {
            for (i64 k = 0; k < r; k++) __asm__ volatile("pause");
            continue;
        }
        g_tpm_frozen = (int)ktpm_le64(g_tpm_io + 7952);
        if (mode == 0 || ktpm_le64(g_tpm_io + 7968) != 0)
            (void)ktpm2_fresh_prep_post(g_tpm_fresh, sizeof g_tpm_fresh, g_tpm_fresh, 0, 64);
        return r;
    }
}

static i64 ktpm_run_fsm(u8 *ctx, i64 clen_ctx, u32 rlen_off, int kind) {
    u64 has_tr = 0;
    u64 tr_ok = 0;
    for (;;) {
        ktpm_wr_le64(g_tpm_io + 7952, (u64)g_tpm_frozen);
        ktpm_wr_le64(g_tpm_io + 7984, (u64)kind | ((u64)rlen_off << 8) | (has_tr << 24) | (tr_ok << 25));
        i64 clen = ktpm2_fsm_dispatch(ctx, clen_ctx, g_tpm_io, sizeof g_tpm_io,
                                      g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
        if (clen <= 0) return clen;
        tr_ok = (ktpm_crb_run(2, (u32)clen) == 0) ? 1ull : 0ull;
        has_tr = 1;
    }
}

/* ---- Stage-1 V2.1 TPM Lifecycle (driven by ktpm2_stage1_step) ---- */
i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active,
                     const char **err_tag, const char **err_reason) {
    static const char *const tags[3] = { "ERR_TPM_FAULT", "ERR_TPM_TAMPERED", "ERR_ROLLBACK" };
    static const char *const reasons[33] = {
        "tpm_init", "startup", "start_session", "probe_fault", "non_prefix", "srk_tmpl", "seed_tmpl",
        "ctr_tmpl", "fresh_tmpl", "marker_tmpl", "s4_ctr_unwritten", "s5_unwritten", "s6_marker_unwritten",
        "s4_fresh_read", "s4_fresh_noninit", "ctr_read", "s5_fresh_noninit", "s5_marker_mismatch",
        "s6_marker_read", "s6_marker_invalid", "cleanup_marker", "cleanup_fresh", "cleanup_ctr",
        "cleanup_seed", "cleanup_srk", "provision", "post_prov_probe", "post_prov_read",
        "post_prov_marker_invalid", "svn_below_tpm", "unseal_seed", "pcr12_close", "pcr13_measure"
    };
    static u8 sctx[2048];
    ktpm_wr_le64(sctx + 1048, rel_svn);
    sctx[1672] = pq_active;
    (void)ktpm2_stage1_prep(sctx, sizeof sctx, aosu1_hash, 32, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);

    i64 res = ktpm_run_fsm(sctx, sizeof sctx, 1028u, 0);
    g_tpm_pcr12_closed = (int)ktpm_le32(sctx + 1100);
    if (res != 0) {
        u32 ti = ktpm_le32(sctx + 1040);
        u32 ri = ktpm_le32(sctx + 1044);
        i64 erc = (i64)ktpm_le64(sctx + 1032);
        if (ktpm_le32(sctx + 1096)) {
            ktpm_zero(g_tpm_cdi_auth, 32);
            ktpm_zero(g_tpm_kek_root, 32);
        }
        *err_tag = tags[ti < 3u ? ti : 0u];
        *err_reason = reasons[ri < 33u ? ri : 0u];
        ktpm_zero(sctx, sizeof sctx);
        return erc < 0 ? erc : AOS_ETPM_FAULT;
    }
    g_tpm_svn_base = ktpm_le64(sctx + 1056);
    g_tpm_effective_svn = ktpm_le64(sctx + 1064) - g_tpm_svn_base;
    ktpm_hkdf_sha256(sctx + 1144, 32, "bpk-kdf-dom-dsk", g_tpm_cdi_auth);
    ktpm_hkdf_sha256(sctx + 1144, 32, "bpk-kdf-dom-kek-root", g_tpm_kek_root);
    u32 nprov = ktpm_le32(sctx + 1092);
    u32 nclean = ktpm_le32(sctx + 1088);
    (void)ktpm2_stage1_post(sctx, sizeof sctx, g_tpm_fresh, sizeof g_tpm_fresh);
    print("CAPSTONE_V21_TPM_OK");
    kv("svn_base", g_tpm_svn_base);
    kv("eff_svn", g_tpm_effective_svn);
    kv("provisioned", nprov ? 1u : 0u);
    kv("cleaned", nclean ? 1u : 0u);
    print("\n");
    return 0;
}

/* ---- Public Helpers for Ring-0 KeystoreCap Broker (kkeystore.c) ---- */
void ktpm_sha256_pub(const void *data, u64 n, u8 out[32]) {
    cap_sha256(data, (i64)n, out, 32, g_tpm_sha_scratch, 512);
}

void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) {
    ktpm_hkdf_sha256(ikm, ikm_len, domain, out);
}

int ktpm_go_idle_quiesce_pub(void) {
    i64 cl = ktpm2_quiesce_cmd(g_tpm_io, sizeof g_tpm_io, g_tpm_fresh, sizeof g_tpm_fresh, g_tpm_frozen);
    if (cl > 0) (void)ktpm_crb_run(2, (u32)cl);
    return (int)ktpm_crb_run(0, 0);
}

static i64 ktpm_fresh_io(int is_write, u8 *buf112, const u8 *pre_anchor, int *settled_post_out) {
    if (settled_post_out) *settled_post_out = 0;
    ktpm_wr_le64(g_tpm_fresh + 144, g_tpm_nv_write_count);
    i64 fl = (is_write ? 2 : 0) | (pre_anchor ? 4 : 0) | (buf112 ? 8 : 0) | (g_tpm_frozen ? 32 : 0);
    (void)ktpm2_fresh_prep_post(g_tpm_fresh, sizeof g_tpm_fresh, buf112 ? buf112 : g_tpm_fresh, buf112 ? 112 : 0, fl);
    if (pre_anchor) memcpy(g_tpm_fresh + 336, pre_anchor, 112u);
    i64 res = ktpm_run_fsm(g_tpm_fresh, sizeof g_tpm_fresh, 196u, 1);
    g_tpm_frozen = (int)ktpm_le32(g_tpm_fresh + 160);
    g_tpm_nv_write_count = ktpm_le64(g_tpm_fresh + 144);
    g_tpm_last_rc = ktpm_le32(g_tpm_fresh + 168);
    if (settled_post_out) *settled_post_out = (int)ktpm_le32(g_tpm_fresh + 200);
    (void)ktpm2_fresh_prep_post(g_tpm_fresh, sizeof g_tpm_fresh, buf112 ? buf112 : g_tpm_fresh, buf112 ? 112 : 0,
                                fl | 1 | (res == 0 ? 16 : 0));
    return res == 0 ? 0 : (i64)ktpm_le64(g_tpm_fresh + 208);
}

i64 ktpm_fresh_read(u8 out112[112]) { return ktpm_fresh_io(0, out112, NULL, NULL); }
i64 ktpm_fresh_write(const u8 in112[112]) { return ktpm_fresh_io(1, (u8 *)in112, NULL, NULL); }
i64 ktpm_fresh_write_settled(const u8 pre_anchor[112], const u8 post_anchor[112], int *settled_post_out) {
    return ktpm_fresh_io(1, (u8 *)post_anchor, pre_anchor, settled_post_out);
}

static i64 ktpm_simple_fsm(int kind) {
    u8 uctx[64];
    ktpm_zero(uctx, sizeof uctx);
    i64 res = ktpm_run_fsm(uctx, sizeof uctx, 4u, kind);
    if (kind == 3) {
        if (res != 0) return AOS_ETPM_FAULT;
        g_tpm_nv_write_count++;
        return 0;
    }
    return res == 0 ? 0 : (i64)ktpm_le64(uctx + 16);
}

i64 ktpm_ctr_svn_increment(void) { return ktpm_simple_fsm(3); }
i64 ktpm_try_unseal_post_stage1(void) { return ktpm_simple_fsm(2); }

#ifdef CAPSTONE_W1_TESTS
static void ktpm_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }

static void ktpm_test_halt(int ok, const char *name) {
    print(ok ? "V21_W1_TEST_PASS " : "V21_W1_TEST_FAIL ");
    print(name);
    print("\n");
    __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
    for (;;) __asm__ volatile("hlt");
}

void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn) {
    (void)rel_svn;
    static u8 tc[2048] __attribute__((aligned(8)));
    ktpm_zero(tc, sizeof tc);
    ktpm_wr_le64(tc, test_mode);
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
    ktpm_wr_le64(tc + 32, 2u);
#else
    ktpm_wr_le64(tc + 32, 1u);
#endif
    for (;;) {
        ktpm_wr_le64(tc + 24, g_tpm_last_rc);
        ktpm_wr_le64(tc + 40, g_tpm_pcr12_closed ? 1u : 0u);
        i64 act = ktpm_test_run_step(tc, sizeof tc, g_tpm_io, sizeof g_tpm_io);
        if (act <= 0) ktpm_test_halt(act == 0, act == 0 ? (const char *)(tc + 104) : "ktpm_w1_script_fail");
        if (act == 1) {
            ktpm_wr_le64(tc + 592, (u64)ktpm_crb_run(2, (u32)ktpm_le64(tc + 608)));
            ktpm_wr_le64(tc + 600, ktpm_le64(g_tpm_io + 7976));
        } else if (act == 2) {
            u8 *s = tc + 648 + (ktpm_le64(tc + 616) & 1u) * 96u;
            i64 cl = ktpm_leaf_build_cmd_hmac(g_tpm_io, TPM_CRB_DATA_BUFFER_SIZE, tc + 1184, (i64)ktpm_le64(tc + 624),
                                              g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
            i64 v = -1;
            if (cl >= 0 && ktpm_crb_run(2, (u32)cl) == 0) {
                ktpm_wr_le32(s + 8, (u32)ktpm_le64(g_tpm_io + 7976));
                v = ktpm_leaf_verify_rsp_hmac(g_tpm_io + 3968, TPM_CRB_DATA_BUFFER_SIZE, s, 96,
                                              g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
                g_tpm_last_rc = ktpm_le32(s + 84);
            }
            ktpm_wr_le64(tc + 592, (u64)(v == 0 ? 0 : (v == -1 ? AOS_ETPM_FAULT : (v == -2 ? AOS_ETPM_TAMPER : v))));
        } else if (act == 3) {
            ktpm_wr_le64(tc + 592, (u64)ktpm_try_unseal_post_stage1());
        } else if (act == 4) {
            ktpm_leaf_pcr_expected(aosu1_hash, 32, tc + 200, 64, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
        } else if (act == 12) {
            for (;;) {
                i64 ca = ktpm_test_crb_step(ktpm_regs(), (i64)G_TPM_CRB_SIZE, tc, sizeof tc, (i64)clock_ns());
                if (ca == 0) break;
                if (ca == 5) {
                    u32 tmp = 0u;
                    __asm__ volatile("movl (%1), %0" : "=r"(tmp) : "r"((u64)(G_TPM_CRB_MMIO + 1u)) : "memory");
                    (void)tmp;
                } else if (ca == 6) {
                    print("V21_SPIKE");
                    kv("spins", ktpm_le64(tc + 584));
                    print("\n");
                    break;
                } else if (ca == 7) {
                    __asm__ volatile("pause");
                } else {
                    ktpm_wr_le64(tc + 592, (u64)ktpm_crb_run(ca == 10 ? 1 : 0, 0));
                }
            }
        }
    }
}
#endif
