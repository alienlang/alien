/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.c).
 * Thin Ring-0 CRB transport & FSM runner backed by MIR-verified freestanding Typed Alien-S
 * leaves (including checked CRB MMIO) in capstone_tpm_leaves.aln and capstone_tpm2_leaves.aln. */
#include "ktpm.h"
#include "kcapstone.h"

u8 g_tpm_cdi_auth[32];
u8 g_tpm_kek_root[32];
int g_tpm_frozen;
u64 g_tpm_svn_base;
u64 g_tpm_effective_svn;
int g_tpm_pcr12_closed = 0;
u64 g_tpm_nv_write_count = 0;

static u8 g_tpm_sha_scratch[1024];
static u8 g_tpm_cmd_buf[TPM_CRB_DATA_BUFFER_SIZE];
static u8 g_tpm_rsp_buf[TPM_CRB_DATA_BUFFER_SIZE];
static int g_tpm_crb_ready = 0;
static int g_tpm_last_timed_out = 0;
static u32 g_tpm_last_rc = 0;

/* ---- Freestanding Typed Alien-S TPM 2.0 Leaf Prototypes (capstone_tpm{,2}_leaves.aln) ---- */
extern i64 ktpm_leaf_is_zero(const u8 *a, i64 alen);
extern i64 tpm_zero_range(u8 *buf, i64 blen, i64 off, i64 n);
extern i64 ktpm_leaf_hkdf_sha256(const u8 *ikm, i64 ikm_len, const u8 *dom, i64 dom_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_policies_and_pubs(u8 *out, i64 out_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_build_cmd(u8 *cmd, i64 cmd_len, i64 kind, i64 a0, i64 a1, i64 a2);
extern i64 ktpm_leaf_build_pcr12_13(const u8 *aosu1, i64 alen, u8 *out128, i64 olen, u8 *sc, i64 sc_len);
extern i64 ktpm2_crb_reg_op(u8 *regs, i64 rlen, i64 op, i64 off, i64 arg);
extern i64 ktpm2_crb_tx_start(u8 *regs, i64 rlen, const u8 *cmd, i64 clen);
extern i64 ktpm2_crb_rx_finish(u8 *regs, i64 rlen, u8 *rsp, i64 rsplen, i64 cmd_len);
extern i64 ktpm2_unseal_step(u8 *uctx, i64 ulen, u8 *io, i64 iolen, u8 *sc, i64 sclen);
extern i64 ktpm2_svn_inc_step(u8 *uctx, i64 ulen, u8 *io, i64 iolen);
extern i64 ktpm2_fresh_step(u8 *fctx, i64 flen, u8 *io, i64 iolen, u8 *sc, i64 sclen);
extern i64 ktpm2_stage1_step(u8 *sctx, i64 slen, u8 *io, i64 iolen, u8 *sc, i64 sclen);
#ifdef CAPSTONE_W1_TESTS
extern i64 ktpm_leaf_build_cmd_hmac(u8 *cmd, i64 cmd_len, const u8 *req, i64 req_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_verify_rsp_hmac(const u8 *rsp, i64 rsp_len, u8 *sm, i64 sm_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_parse_pub(const u8 *rsp, i64 rsp_len, i64 rlen, i64 kind, u8 *out, i64 out_len);
extern i64 ktpm_leaf_pcr_sel_parse(const u8 *rp, i64 rplen, u8 *io, i64 iolen, i64 mode);
extern i64 ktpm_leaf_sess_pack_hmac(u8 *req, i64 rlen, const u8 *sess, i64 slen, i64 pk, i64 h01);
extern i64 ktpm_leaf_pack_nv_cmd(const u8 *name, i64 nlen, const u8 *data, i64 dlen, u8 *out, i64 olen);
extern i64 ktpm_leaf_pcr_expected(const u8 *aosu1, i64 a_len, u8 *out, i64 out_len, u8 *sc, i64 sc_len);
extern i64 ktpm_test_leaf_step(u8 *tctx, i64 tlen);
#endif

typedef struct {
    u32 cc, rsp_nh, rlen, _pad, handle;
    u8 nonce_caller[32], nonce_tpm[32];
    u32 last_rc, param_off, param_len;
} ktpm_sess_t;

typedef struct {
    int present;
    u32 attrs;
    u16 data_size, policy_len;
    u8 policy[32], name[34];
} ktpm_nv_info_t;

typedef struct {
    ktpm_sess_t sess;
    u8 fresh_name[34], _p0[6];
    u64 fresh_seq, nv_write_count;
    u32 fresh_cached, fresh_sess_open, frozen, last_timed_out, last_rc, _p1;
    u32 is_write, has_pre, attempt, in_rb;
    u32 step, rlen, settled_post, was_to;
    i64 err_rc;
    u32 _p2, retry_flag;
    u8 buf112[112], pre112[112], _p3[64], scratch[512];
} KtpmFreshCtx;

_Static_assert(sizeof(ktpm_sess_t) == 96 && offsetof(ktpm_sess_t, handle) == 16 &&
                   offsetof(ktpm_sess_t, nonce_caller) == 20 && offsetof(ktpm_sess_t, nonce_tpm) == 52 &&
                   offsetof(ktpm_sess_t, last_rc) == 84 && offsetof(ktpm_sess_t, param_off) == 88 &&
                   offsetof(ktpm_sess_t, param_len) == 92 && sizeof(ktpm_nv_info_t) == 80 &&
                   sizeof(KtpmFreshCtx) == 1024 && offsetof(KtpmFreshCtx, fresh_name) == 96 &&
                   offsetof(KtpmFreshCtx, fresh_seq) == 136 && offsetof(KtpmFreshCtx, nv_write_count) == 144 &&
                   offsetof(KtpmFreshCtx, fresh_cached) == 152 && offsetof(KtpmFreshCtx, is_write) == 176 &&
                   offsetof(KtpmFreshCtx, step) == 192 && offsetof(KtpmFreshCtx, err_rc) == 208 &&
                   offsetof(KtpmFreshCtx, buf112) == 224 && offsetof(KtpmFreshCtx, pre112) == 336 &&
                   G_TPM_CRB_SIZE == 4096u && TPM_LOC_STATE_0 == 0u && TPM_LOC_CTRL_0 == 8u &&
                   TPM_CRB_CTRL_REQ_0 == 0x40u && TPM_CRB_CTRL_STS_0 == 0x44u &&
                   TPM_CRB_CTRL_START_0 == 0x4cu && TPM_CRB_DATA_BUFFER_0 == 0x80u &&
                   TPM_CRB_DATA_BUFFER_SIZE == 3968u &&
                   TPM_H_SRK == 2164367792u && TPM_H_SEED == 2164367793u &&
                   TPM_H_CTR_SVN == 27373582u && TPM_H_FRESH == 27373587u && TPM_H_MARKER == 27373576u &&
                   AOS_EAOSK_STALE == -121 && AOS_EKEY_SEALED == -123 &&
                   AOS_ETPM_FAULT == -119 && AOS_ETPM_TAMPER == -120,
               "ktpm struct/MMIO/constant ABI mismatch with capstone_tpm{,2}_leaves.aln");

static KtpmFreshCtx g_tpm_fresh;

static void ktpm_zero(void *p, u64 n) { if (n > 0) (void)tpm_zero_range((u8 *)p, (i64)n, 0, (i64)n); }
static void ktpm_cpy(void *dst, const void *src, u64 n) { if (n > 0) memcpy(dst, src, (size_t)n); }
static inline u8 *ktpm_regs(void) { return (u8 *)(uintptr_t)G_TPM_CRB_MMIO; }
static u32 ktpm_le32(const u8 *p) { u32 v; __builtin_memcpy(&v, p, 4); return v; }
static u64 ktpm_le64(const u8 *p) { u64 v; __builtin_memcpy(&v, p, 8); return v; }
static void ktpm_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }
static void ktpm_wr_le64(u8 *p, u64 v) { __builtin_memcpy(p, &v, 8); }

static void ktpm_hkdf_sha256(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) {
    u64 dlen = 0;
    while (domain[dlen] && dlen < 115u) dlen++;
    if (ktpm_leaf_hkdf_sha256(ikm, (i64)ikm_len, (const u8 *)domain, (i64)dlen,
                              g_tpm_sha_scratch, sizeof g_tpm_sha_scratch) == 0)
        ktpm_cpy(out, g_tpm_sha_scratch, 32);
    else
        ktpm_zero(out, 32);
    ktpm_zero(g_tpm_sha_scratch, 32);
}

/* ---- Ring-0 PTP CRB Checked-MMIO Transport ---- */
static int ktpm_poll_crb(u32 reg, u32 mask, u32 want, u64 timeout_ns, int pauses) {
    u64 t0 = clock_ns();
    while ((u32)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 0, (i64)reg, (i64)mask) != want) {
        if (clock_ns() - t0 > timeout_ns) return -1;
        for (int sp = 0; sp < pauses; sp++) __asm__ volatile("pause");
    }
    return 0;
}

static int ktpm_go_idle_quiesce(void) {
    g_tpm_crb_ready = 0;
    g_tpm_fresh.fresh_sess_open = g_tpm_fresh.fresh_cached = 0;
    (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_REQ_0, 2);
    if (ktpm_poll_crb(TPM_CRB_CTRL_STS_0, 2u, 2u, 500000000ull, 1) != 0) {
        g_tpm_frozen = 1;
        return -1;
    }
    return 0;
}

static int ktpm_crb_prepare(void) {
    (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_LOC_CTRL_0, 1);
    if (ktpm_poll_crb(TPM_LOC_STATE_0, 2u, 2u, 500000000ull, 1) != 0) return -1;
    (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_REQ_0, 1);
    if (ktpm_poll_crb(TPM_CRB_CTRL_STS_0, 2u, 0u, 500000000ull, 1) != 0) return -1;
    g_tpm_crb_ready = 1;
    return 0;
}

static i64 ktpm_transact(const u8 *cmd, u32 cmd_len, u8 *rsp, u32 *rsp_len_out) {
    g_tpm_last_timed_out = 0;
    g_tpm_last_rc = 0;
    if (g_tpm_frozen) return AOS_ETPM_FAULT;
    if (cmd_len < 10u || cmd_len > TPM_CRB_DATA_BUFFER_SIZE) return AOS_EINVAL;
    if (!g_tpm_crb_ready && ktpm_crb_prepare() != 0) return AOS_ETPM_FAULT;
    if (ktpm2_crb_tx_start(ktpm_regs(), (i64)G_TPM_CRB_SIZE, cmd, (i64)cmd_len) != 0) return AOS_ETPM_FAULT;
    if (ktpm_poll_crb(TPM_CRB_CTRL_START_0, 1u, 0u, 1000000000ull, 16) != 0) {
        g_tpm_last_timed_out = 1;
        ktpm_go_idle_quiesce();
        return AOS_ETPM_FAULT;
    }
    i64 rlen = ktpm2_crb_rx_finish(ktpm_regs(), (i64)G_TPM_CRB_SIZE, rsp, TPM_CRB_DATA_BUFFER_SIZE, (i64)cmd_len);
    if (rlen < 0) {
        g_tpm_crb_ready = 0;
        return AOS_ETPM_FAULT;
    }
    *rsp_len_out = (u32)rlen;
    return 0;
}

/* Generic transaction loop for Typed Alien-S TPM FSM leaves (returns 0 ok, <0 fail). */
static i64 ktpm_run_fsm(u8 *ctx, i64 clen_ctx, u32 rlen_off, int kind) {
    for (;;) {
        i64 clen = (kind == 0) ? ktpm2_stage1_step(ctx, clen_ctx, g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch)
                 : (kind == 1) ? ktpm2_fresh_step(ctx, clen_ctx, g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch)
                 : (kind == 2) ? ktpm2_unseal_step(ctx, clen_ctx, g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch)
                               : ktpm2_svn_inc_step(ctx, clen_ctx, g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
        if (clen <= 0) {
            ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
            ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
            return clen;
        }
        u32 rlen = 0;
        i64 tr = ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
        ktpm_zero(g_tpm_cmd_buf, (u64)clen);
        if (kind == 1) {
            g_tpm_fresh.frozen = (u32)g_tpm_frozen;
            g_tpm_fresh.last_timed_out = (u32)g_tpm_last_timed_out;
        }
        if (tr != 0) {
            ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
            ktpm_wr_le32(ctx + rlen_off, 0xFFFFFFFFu);
        } else {
            ktpm_cpy(g_tpm_cmd_buf, g_tpm_rsp_buf, rlen);
            ktpm_zero(g_tpm_rsp_buf, rlen);
            ktpm_wr_le32(ctx + rlen_off, rlen);
        }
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
    ktpm_zero(sctx, sizeof sctx);
    ktpm_wr_le64(sctx + 1048, rel_svn);
    ktpm_leaf_policies_and_pubs(sctx + 96, 192, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    sctx[1608 + 64] = pq_active ? 2u : 1u;
    (void)ktpm_leaf_build_pcr12_13(aosu1_hash, 32, sctx + 1608, 128, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);

    i64 res = ktpm_run_fsm(sctx, sizeof sctx, 1028u, 0);
    g_tpm_pcr12_closed = (int)ktpm_le32(sctx + 1100);
    if (res != 0) {
        u32 ti = ktpm_le32(sctx + 1040), ri = ktpm_le32(sctx + 1044);
        i64 erc = (i64)ktpm_le64(sctx + 1032);
        if (ktpm_le32(sctx + 1096)) { ktpm_zero(g_tpm_cdi_auth, 32); ktpm_zero(g_tpm_kek_root, 32); }
        *err_tag = tags[ti < 3u ? ti : 0u];
        *err_reason = reasons[ri < 33u ? ri : 0u];
        ktpm_zero(sctx, sizeof sctx);
        return erc < 0 ? erc : AOS_ETPM_FAULT;
    }
    g_tpm_svn_base = ktpm_le64(sctx + 1056);
    g_tpm_effective_svn = ktpm_le64(sctx + 1064) - g_tpm_svn_base;
    ktpm_hkdf_sha256(sctx + 1144, 32, "bpk-kdf-dom-dsk", g_tpm_cdi_auth);
    ktpm_hkdf_sha256(sctx + 1144, 32, "bpk-kdf-dom-kek-root", g_tpm_kek_root);
    if (ktpm_le32(sctx + 1108)) {
        ktpm_cpy(g_tpm_fresh.fresh_name, sctx + 1800, 34u);
        g_tpm_fresh.fresh_cached = 1u;
    }
    if (ktpm_le32(sctx + 16) != 0u) {
        ktpm_cpy(&g_tpm_fresh.sess, sctx, sizeof(ktpm_sess_t));
        g_tpm_fresh.fresh_sess_open = 1u;
    }
    u32 nprov = ktpm_le32(sctx + 1092), nclean = ktpm_le32(sctx + 1088);
    ktpm_zero(sctx, sizeof sctx);
    print("CAPSTONE_V21_TPM_OK");
    kv("svn_base", g_tpm_svn_base); kv("eff_svn", g_tpm_effective_svn);
    kv("provisioned", nprov ? 1u : 0u); kv("cleaned", nclean ? 1u : 0u);
    print("\n");
    return 0;
}

/* ---- Public Helpers for Ring-0 KeystoreCap Broker (kkeystore.c) ---- */
void ktpm_sha256_pub(const void *data, u64 n, u8 out[32]) { cap_sha256(data, (i64)n, out, 32, g_tpm_sha_scratch, 512); }
void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) { ktpm_hkdf_sha256(ikm, ikm_len, domain, out); }

int ktpm_go_idle_quiesce_pub(void) {
    if (g_tpm_fresh.fresh_sess_open && !g_tpm_frozen && g_tpm_fresh.sess.handle != 0u) {
        i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, 0x165u, g_tpm_fresh.sess.handle, 0);
        u32 rl = 0;
        if (cl > 0) (void)ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rl);
    }
    g_tpm_fresh.fresh_sess_open = g_tpm_fresh.fresh_cached = 0u;
    g_tpm_fresh.sess.handle = 0u;
    return ktpm_go_idle_quiesce();
}

static i64 ktpm_fresh_io(int is_write, u8 *buf112, const u8 *pre_anchor, int *settled_post_out) {
    if (settled_post_out) *settled_post_out = 0;
    g_tpm_fresh.nv_write_count = g_tpm_nv_write_count;
    g_tpm_fresh.frozen = (u32)g_tpm_frozen;
    g_tpm_fresh.is_write = (u32)(is_write ? 1 : 0);
    g_tpm_fresh.has_pre = (u32)((pre_anchor && buf112) ? 1 : 0);
    g_tpm_fresh.attempt = g_tpm_fresh.in_rb = g_tpm_fresh.step = g_tpm_fresh.settled_post = 0u;
    g_tpm_fresh.was_to = g_tpm_fresh.retry_flag = 0u;
    g_tpm_fresh.err_rc = AOS_ETPM_FAULT;
    if (is_write && buf112) ktpm_cpy(g_tpm_fresh.buf112, buf112, 112u);
    if (pre_anchor) ktpm_cpy(g_tpm_fresh.pre112, pre_anchor, 112u);
    i64 res = ktpm_run_fsm((u8 *)&g_tpm_fresh, sizeof g_tpm_fresh, 196u, 1);
    g_tpm_frozen = (int)g_tpm_fresh.frozen;
    g_tpm_nv_write_count = g_tpm_fresh.nv_write_count;
    g_tpm_last_rc = g_tpm_fresh.last_rc;
    if (settled_post_out) *settled_post_out = (int)g_tpm_fresh.settled_post;
    if (res == 0 && !is_write && buf112) ktpm_cpy(buf112, g_tpm_fresh.buf112, 112u);
    return res == 0 ? 0 : g_tpm_fresh.err_rc;
}

i64 ktpm_fresh_read(u8 out112[112]) { return ktpm_fresh_io(0, out112, NULL, NULL); }
i64 ktpm_fresh_write_settled(const u8 pre_anchor[112], const u8 post_anchor[112], int *settled_post_out) {
    return ktpm_fresh_io(1, (u8 *)post_anchor, pre_anchor, settled_post_out);
}
i64 ktpm_fresh_write(const u8 in112[112]) { return ktpm_fresh_write_settled(NULL, in112, NULL); }

i64 ktpm_ctr_svn_increment(void) {
    u8 uctx[16];
    ktpm_zero(uctx, sizeof uctx);
    if (ktpm_run_fsm(uctx, sizeof uctx, 4u, 3) != 0) return AOS_ETPM_FAULT;
    g_tpm_nv_write_count++;
    return 0;
}

i64 ktpm_try_unseal_post_stage1(void) {
    u8 uctx[64];
    ktpm_zero(uctx, sizeof uctx);
    i64 res = ktpm_run_fsm(uctx, sizeof uctx, 4u, 2);
    return res == 0 ? 0 : (i64)ktpm_le64(uctx + 16);
}

#ifdef CAPSTONE_W1_TESTS
typedef struct {
    u64 mode, pc;
    i64 last_rc;
    u64 last_tpm_rc, pq_active, pcr12_closed, bufs_zero;
    u64 a0, a1, a2, a3, a4, a5;
    u8 tag[32], p12_a[32], p12_b[32], p13_exp[64], nv_info[240], buf[64];
} KtpmTestCtx;
_Static_assert(sizeof(KtpmTestCtx) == 568 && offsetof(KtpmTestCtx, a0) == 56 &&
                   offsetof(KtpmTestCtx, tag) == 104 && offsetof(KtpmTestCtx, p12_a) == 136 &&
                   offsetof(KtpmTestCtx, p13_exp) == 200 && offsetof(KtpmTestCtx, nv_info) == 264 &&
                   offsetof(KtpmTestCtx, buf) == 504,
               "KtpmTestCtx ABI mismatch with capstone_ks_test_leaves.aln");

static void ktpm_test_halt(int ok, const char *name) {
    print(ok ? "V21_W1_TEST_PASS " : "V21_W1_TEST_FAIL ");
    print(name);
    print("\n");
    __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
    for (;;) __asm__ volatile("hlt");
}

static i64 ktpm_t_hmac(ktpm_sess_t *s, u32 cc, const u32 *hs, u32 nh, const u8 *hn, u32 hnl,
                       const u8 *p, u32 pl, const u8 **rp, u32 *rpl) {
    static u8 req[116 + 512];
    u64 pk = (u64)cc | ((u64)nh << 32) | ((u64)hnl << 36) | ((u64)pl << 49);
    u64 h01 = (nh >= 1u ? (u64)hs[0] : 0ull) | (nh >= 2u ? ((u64)hs[1] << 32) : 0ull);
    if (ktpm_leaf_sess_pack_hmac(req, 116, (const u8 *)s, sizeof *s, (i64)pk, (i64)h01) != 0) return AOS_EINVAL;
    ktpm_cpy(req + 116, hn, hnl);
    ktpm_cpy(req + 116 + hnl, p, pl);
    i64 cl = ktpm_leaf_build_cmd_hmac(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, req, (i64)(116u + hnl + pl),
                                      g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    u32 rlen = 0;
    if (cl < 0 || ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0) return AOS_ETPM_FAULT;
    s->cc = cc;
    s->rsp_nh = 0;
    s->rlen = rlen;
    s->_pad = 0;
    i64 v = ktpm_leaf_verify_rsp_hmac(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (u8 *)s, sizeof *s,
                                      g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    g_tpm_last_rc = s->last_rc;
    if (v == 0) {
        if (rp) *rp = g_tpm_rsp_buf + s->param_off;
        if (rpl) *rpl = s->param_len;
        return 0;
    }
    return (v == -1) ? AOS_ETPM_FAULT : (v == -2 ? AOS_ETPM_TAMPER : v);
}

static i64 ktpm_t_crb_act(u64 op, u64 a1, u64 a2, u64 a3, u64 a4) {
    if (op == 0) return ktpm_crb_prepare();
    if (op == 1) return ktpm_go_idle_quiesce();
    if (op == 2) return ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, (i64)a1, (i64)a2, (i64)a3);
    if (op == 4 || op == 5) {
        u8 cmd[64]; ktpm_leaf_build_cmd(cmd, sizeof cmd, 6, 32, 0, 0);
        for (u32 i = 0; i < 3u; i++)
            (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_DATA_BUFFER_0 + i * 4u, ktpm_le32(cmd + i * 4u));
        (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_START_0, 1);
        if (op == 4) {
            u64 spins = 0;
            while (ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 0, TPM_CRB_CTRL_START_0, 1) != 0) { spins++; __asm__ volatile("pause"); }
            (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 0, TPM_CRB_DATA_BUFFER_0, 0xFFFFFFFFu);
            print("V21_SPIKE"); kv("spins", spins); print("\n");
            return 0;
        }
        u64 t0 = clock_ns();
        while (clock_ns() - t0 < 15000000ull) __asm__ volatile("pause");
        (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_START_0, 1);
        return ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 0, TPM_CRB_CTRL_STS_0, 1);
    }
    if (op == 6) {
        (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_REQ_0, 2);
        (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_REQ_0, 1);
        return (ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 0, TPM_CRB_CTRL_REQ_0, 1) == 0 &&
                ktpm_poll_crb(TPM_CRB_CTRL_STS_0, 2u, 2u, 500000000ull, 1) == 0 &&
                ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 0, TPM_CRB_DATA_BUFFER_0, 0xFFFFFFFFu) == 0) ? 0 : -1;
    }
    if (a1 && ktpm_crb_prepare() != 0) return 0;
    if (a2 == 0) {
        (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_DATA_BUFFER_0, (i64)a3);
        (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_DATA_BUFFER_0 + 4u, (i64)a4);
        (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_START_0, 1);
    } else if (a2 == 1) (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 1, TPM_CRB_CTRL_START_0, 1);
    else if (a2 == 2) (void)ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 2, TPM_LOC_STATE_0, 0);
    else { u32 tmp = 0u; __asm__ volatile("movl (%1), %0" : "=r"(tmp) : "r"((u64)(G_TPM_CRB_MMIO + 1u)) : "memory"); (void)tmp; }
    return ktpm2_crb_reg_op(ktpm_regs(), (i64)G_TPM_CRB_SIZE, 0, TPM_CRB_CTRL_STS_0, 1);
}

void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn) {
    (void)rel_svn;
    static KtpmTestCtx tc;
    ktpm_sess_t sess[2];
    u8 srk_name[34], io[304];
    u32 rlen = 0;
    ktpm_zero(&tc, sizeof tc);
    ktpm_zero(sess, sizeof sess);
    tc.mode = test_mode;
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
    tc.pq_active = 2u;
#else
    tc.pq_active = 1u;
#endif
    for (;;) {
        tc.last_tpm_rc = g_tpm_last_rc;
        tc.pcr12_closed = g_tpm_pcr12_closed ? 1u : 0u;
        tc.bufs_zero = (ktpm_leaf_is_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf) == 1 &&
                        ktpm_leaf_is_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf) == 1) ? 1u : 0u;
        i64 act = ktpm_test_leaf_step((u8 *)&tc, sizeof tc);
        if (act == 0) ktpm_test_halt(1, (const char *)tc.tag);
        if (act < 0) {
            for (int k = 1; k >= 0; --k) if (sess[k].handle) {
                i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, 0x165u, sess[k].handle, 0);
                if (cl > 0) (void)ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen);
            }
            ktpm_test_halt(0, "ktpm_w1_script_fail");
        }
        if (act == 1) {
            i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, (i64)tc.a0, (i64)tc.a1,
                                         tc.a0 == 1 ? (i64)sess[tc.a2].handle : (i64)tc.a2, (i64)tc.a3);
            u32 rc = (cl >= 0 && ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) == 0)
                         ? (((u32)g_tpm_rsp_buf[6] << 24) | ((u32)g_tpm_rsp_buf[7] << 16) |
                            ((u32)g_tpm_rsp_buf[8] << 8) | g_tpm_rsp_buf[9]) : 0xFFFFFFFFu;
            tc.last_rc = (rc == (u32)tc.a4 || rc == (u32)tc.a5) ? 0 : AOS_ETPM_FAULT;
        } else if (act == 2) {
            ktpm_zero(&sess[tc.a1], sizeof(ktpm_sess_t));
            i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 3, (i64)tc.a0, 0, 0);
            ktpm_cpy(sess[tc.a1].nonce_caller, g_tpm_cmd_buf + 20, 32);
            tc.last_rc = (cl >= 0 && ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) == 0 &&
                          ktpm_leaf_parse_pub(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (i64)rlen, 3,
                                              (u8 *)&sess[tc.a1], sizeof(ktpm_sess_t)) == 0) ? 0 : AOS_ETPM_FAULT;
        } else if (act == 3) {
            i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, 0x165u, sess[tc.a0].handle, 0);
            if (cl > 0) (void)ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen);
            sess[tc.a0].handle = 0;
            tc.last_rc = 0;
        } else if (act == 4) {
            tc.last_rc = ktpm_t_hmac(&sess[tc.a0], (u32)tc.a1, NULL, 0, NULL, 0, tc.buf, (u32)tc.a2, NULL, NULL);
            if (tc.a3) {
                ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
                ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
            }
        } else if (act == 5) {
            const u8 *rp = NULL;
            u32 rpl = 0;
            io[0] = (u8)tc.a0;
            io[1] = (u8)tc.a1;
            (void)ktpm_leaf_pcr_sel_parse(io, 0, io, 80, 0);
            i64 rc = ktpm_t_hmac(&sess[0], 0x17Eu, NULL, 0, NULL, 0, io, 10, &rp, &rpl);
            i64 mode = (tc.a0 == tc.a1) ? 1 : 2;
            tc.last_rc = (rc == 0 && ktpm_leaf_pcr_sel_parse(rp, (i64)rpl, io, 80, mode) == 0) ? 0 : AOS_ETPM_TAMPER;
            if (tc.last_rc == 0) {
                ktpm_cpy(tc.p12_a + tc.a2, io + 16, 32);
                if (mode == 2 && tc.a3) ktpm_cpy(tc.p12_a + tc.a3, io + 48, 32);
            }
        } else if (act == 6) {
            tc.last_rc = ktpm_try_unseal_post_stage1();
        } else if (act == 7) {
            ktpm_leaf_pcr_expected(aosu1_hash, 32, tc.p13_exp, 64, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
            tc.last_rc = 0;
        }
        else if (act == 8 || act == 10) {
            i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, act == 8 ? 0x169u : 0x173u, act == 8 ? (i64)tc.a0 : (i64)TPM_H_SRK, 0);
            i64 tr = (cl >= 0) ? ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) : AOS_ETPM_FAULT;
            i64 pr = (tr == 0) ? ktpm_leaf_parse_pub(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (i64)rlen, act == 8 ? 2 : 1,
                                                     act == 8 ? (tc.nv_info + tc.a1 * 80u) : io, act == 8 ? 80 : 296) : -1;
            if (act == 10 && pr == 0) ktpm_cpy(srk_name, io + 4, 34);
            tc.last_rc = pr == 0 ? 0 : (pr == 1 ? 1 : AOS_ETPM_FAULT);
        } else if (act == 9 || act == 11) {
            u32 hs[2] = { 0x40000001u, act == 9 ? (u32)tc.a0 : TPM_H_SRK };
            ktpm_wr_le32(io, act == 9 ? 1u : 2u);
            ktpm_wr_le32(io + 4, 0u);
            i64 pl = ktpm_leaf_pack_nv_cmd(act == 9 ? (tc.nv_info + tc.a1 * 80u + 44u) : srk_name, 34,
                                           act == 9 ? tc.buf : io, act == 9 ? (i64)tc.a2 : 0, io, sizeof io);
            tc.last_rc = ktpm_t_hmac(&sess[0], act == 9 ? 0x137u : 0x120u, hs, 2u, io, 38u,
                                     act == 9 ? (io + 40) : tc.buf, act == 9 ? (u32)pl : 4u, NULL, NULL);
        } else if (act == 12) tc.last_rc = ktpm_t_crb_act(tc.a0, tc.a1, tc.a2, tc.a3, tc.a4);
    }
}
#endif
