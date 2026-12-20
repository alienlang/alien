/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.c).
 * Thin Ring-0 CRB MMIO transport and Stage-1/Freshness lifecycle driver backed by
 * MIR-verified freestanding Typed Alien-S leaves in capstone_tpm_leaves.aln. */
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

/* ---- Freestanding Typed Alien-S TPM 2.0 Leaf Prototypes (capstone_tpm_leaves.aln) ---- */
extern i64 ktpm_leaf_is_zero(const u8 *a, i64 alen);
extern i64 tpm_zero_range(u8 *buf, i64 blen, i64 off, i64 n);
extern i64 ktpm_leaf_hkdf_sha256(const u8 *ikm, i64 ikm_len, const u8 *dom, i64 dom_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_policies_and_pubs(u8 *out, i64 out_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_build_cmd_hmac(u8 *cmd, i64 cmd_len, const u8 *req, i64 req_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_verify_rsp_hmac(const u8 *rsp, i64 rsp_len, u8 *sm, i64 sm_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_build_cmd(u8 *cmd, i64 cmd_len, i64 kind, i64 a0, i64 a1, i64 a2);
extern i64 ktpm_leaf_parse_pub(const u8 *rsp, i64 rsp_len, i64 rlen, i64 kind, u8 *out, i64 out_len);
extern i64 ktpm_leaf_pcr_sel_parse(const u8 *rp, i64 rplen, u8 *io, i64 iolen, i64 mode);
extern i64 ktpm_leaf_check_marker(const u8 *mkb, i64 mlen, i64 nv_ctr, i64 locked);
extern i64 ktpm_leaf_sess_pack_hmac(u8 *req, i64 rlen, const u8 *sess, i64 slen, i64 pk, i64 h01);
extern i64 ktpm_leaf_pack_nv_cmd(const u8 *name, i64 nlen, const u8 *data, i64 dlen, u8 *out, i64 olen);
extern i64 ktpm_leaf_check_nv_read_rsp(const u8 *rp, i64 rplen, i64 sz, u8 *out, i64 olen);
extern i64 ktpm_leaf_unseal_rc_map(i64 step, i64 trc, i64 has_seed);
extern i64 ktpm_leaf_check_pcr12_13(const u8 *p12, i64 p12l, const u8 *p13, i64 p13l, const u8 *vals, i64 vlen);
extern i64 ktpm_leaf_check_fresh_rb(const u8 *rb, i64 rblen, const u8 *pre, i64 prelen, const u8 *post, i64 postlen);
extern i64 ktpm_leaf_is_transient_rc(i64 rc, i64 flags);
extern i64 ktpm_leaf_unseal_build_step(u8 *cmd, i64 clen, u8 *sc, i64 sclen, i64 step, i64 ps_h);
extern i64 ktpm_leaf_crb_rsp_len(i64 q0);
extern i64 ktpm_leaf_qword_pack(const u8 *buf, i64 blen, i64 off, i64 total);
extern i64 ktpm_leaf_qword_unpack(u8 *buf, i64 blen, i64 off, i64 total, i64 w);
extern i64 ktpm_leaf_build_pcr12_13(const u8 *aosu1, i64 alen, u8 *out128, i64 olen, u8 *sc, i64 sclen);
extern i64 ktpm_leaf_s1_eval_probes(const u8 *nvs, i64 nlen, const u8 *pubs, i64 plen, const u8 *pp, i64 pplen);
extern i64 ktpm_leaf_prov_step(u8 *pctx, i64 pclen, u8 *io, i64 iolen, u8 *sc, i64 sclen);
#ifdef CAPSTONE_W1_TESTS
extern i64 ktpm_leaf_pcr_expected(const u8 *aosu1, i64 a_len, u8 *out, i64 out_len, u8 *sc, i64 sc_len);
extern i64 ktpm_test_leaf_step(u8 *tctx, i64 tlen);
#endif

/* ---- TPM 2.0 Constants & Memory Helpers ---- */
#define KTPM_SU_CLEAR 0x0000u
#define KTPM_SE_HMAC 0x00u
#define KTPM_SE_POLICY 0x01u
#define KTPM_RH_OWNER 0x40000001u
#define KTPM_RC_SUCCESS 0x00000000u
#define KTPM_RC_INITIALIZE 0x00000100u
#define KTPM_CC_EVICT_CONTROL 0x00000120u
#define KTPM_CC_NV_UNDEFINE_SPACE 0x00000122u
#define KTPM_CC_NV_INCREMENT 0x00000134u
#define KTPM_CC_NV_WRITE 0x00000137u
#define KTPM_CC_NV_READ 0x0000014Eu
#define KTPM_CC_CREATE 0x00000153u
#define KTPM_CC_LOAD 0x00000157u
#define KTPM_CC_UNSEAL 0x0000015Eu
#define KTPM_CC_FLUSH_CONTEXT 0x00000165u
#define KTPM_CC_NV_READPUBLIC 0x00000169u
#define KTPM_CC_POLICY_COMMANDCODE 0x0000016Cu
#define KTPM_CC_READ_PUBLIC 0x00000173u
#define KTPM_CC_GET_RANDOM 0x0000017Bu
#define KTPM_CC_PCR_READ 0x0000017Eu
#define KTPM_CC_PCR_EXTEND 0x00000182u
#define KTPMA_NV_WRITTEN (1u << 29)

static void ktpm_zero(void *p, u64 n) { if (n > 0) (void)tpm_zero_range((u8 *)p, (i64)n, 0, (i64)n); }
static void ktpm_cpy(void *dst, const void *src, u64 n) { if (n > 0) memcpy(dst, src, (size_t)n); }
static int ktpm_is_all_zero(const u8 *b, u64 n) { return ktpm_leaf_is_zero(b, (i64)n) == 1; }
static u16 ktpm_be16(const u8 *p) { return (u16)(((u16)p[0] << 8) | p[1]); }
static u32 ktpm_be32(const u8 *p) { return ((u32)p[0] << 24) | ((u32)p[1] << 16) | ((u32)p[2] << 8) | p[3]; }
static u64 ktpm_be64(const u8 *p) { return ((u64)ktpm_be32(p) << 32) | (u64)ktpm_be32(p + 4); }
static void ktpm_wr32(u8 *p, u32 v) { p[0] = (u8)(v >> 24); p[1] = (u8)(v >> 16); p[2] = (u8)(v >> 8); p[3] = (u8)v; }
static void ktpm_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }
static u32 ktpm_le32(const u8 *p) { u32 v; __builtin_memcpy(&v, p, 4); return v; }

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

/* ---- Ring-0 PTP CRB MMIO Transport ---- */
static inline u32 ktpm_rd32(u32 off) { return *(volatile u32 *)(u64)(G_TPM_CRB_MMIO + off); }
static inline void ktpm_wr32_mmio(u32 off, u32 val) { *(volatile u32 *)(u64)(G_TPM_CRB_MMIO + off) = val; }
static inline u64 ktpm_rd64(u32 off) { return *(volatile u64 *)(u64)(G_TPM_CRB_MMIO + off); }
static inline void ktpm_wr64_mmio(u32 off, u64 val) { *(volatile u64 *)(u64)(G_TPM_CRB_MMIO + off) = val; }

static void ktpm_scrub_crb_buf(u32 nbytes) {
    u32 qwords = (nbytes + 7u) / 8u;
    if (qwords > TPM_CRB_DATA_BUFFER_SIZE / 8u) qwords = TPM_CRB_DATA_BUFFER_SIZE / 8u;
    for (u32 i = 0; i < qwords; i++) ktpm_wr64_mmio(TPM_CRB_DATA_BUFFER_0 + i * 8u, 0ULL);
}

static int g_tpm_crb_ready = 0;
static int g_tpm_fresh_cached = 0;
static int g_tpm_fresh_sess_open = 0;
static int g_tpm_last_timed_out = 0;
static u32 g_tpm_last_rc = 0;

static int ktpm_poll_crb(u32 reg, u32 mask, u32 want, u64 timeout_ns, int pauses) {
    u64 t0 = clock_ns();
    while ((ktpm_rd32(reg) & mask) != want) {
        if (clock_ns() - t0 > timeout_ns) return -1;
        for (int sp = 0; sp < pauses; sp++) __asm__ volatile("pause");
    }
    return 0;
}

static int ktpm_go_idle_quiesce(void) {
    g_tpm_crb_ready = g_tpm_fresh_sess_open = g_tpm_fresh_cached = 0;
    ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 2u);
    if (ktpm_poll_crb(TPM_CRB_CTRL_STS_0, 2u, 2u, 500000000ull, 1) != 0) { g_tpm_frozen = 1; return -1; }
    return 0;
}

static int ktpm_crb_prepare(void) {
    ktpm_wr32_mmio(TPM_LOC_CTRL_0, 1u);
    if (ktpm_poll_crb(TPM_LOC_STATE_0, 2u, 2u, 500000000ull, 1) != 0) return -1;
    ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 1u);
    if (ktpm_poll_crb(TPM_CRB_CTRL_STS_0, 2u, 0u, 500000000ull, 1) != 0) return -1;
    g_tpm_crb_ready = 1;
    return 0;
}

static i64 ktpm_transact(const u8 *cmd, u32 cmd_len, u8 *rsp, u32 *rsp_len_out) {
    g_tpm_last_timed_out = 0; g_tpm_last_rc = 0;
    if (g_tpm_frozen) return AOS_ETPM_FAULT;
    if (cmd_len < 10u || cmd_len > TPM_CRB_DATA_BUFFER_SIZE) return AOS_EINVAL;
    if (!g_tpm_crb_ready && ktpm_crb_prepare() != 0) return AOS_ETPM_FAULT;
    u32 qwords = (cmd_len + 7u) / 8u;
    for (u32 i = 0; i < qwords; i++)
        ktpm_wr64_mmio(TPM_CRB_DATA_BUFFER_0 + i * 8u,
                       (u64)ktpm_leaf_qword_pack(cmd, (i64)cmd_len, (i64)(i * 8u), (i64)cmd_len));
    ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
    if (ktpm_poll_crb(TPM_CRB_CTRL_START_0, 1u, 0u, 1000000000ull, 16) != 0) {
        g_tpm_last_timed_out = 1;
        ktpm_go_idle_quiesce();
        return AOS_ETPM_FAULT;
    }
    u64 q0 = ktpm_rd64(TPM_CRB_DATA_BUFFER_0), q1 = ktpm_rd64(TPM_CRB_DATA_BUFFER_0 + 8u);
    i64 rlen_i = ktpm_leaf_crb_rsp_len((i64)q0);
    if (rlen_i < 0) {
        g_tpm_crb_ready = 0;
        ktpm_scrub_crb_buf(cmd_len > 16u ? cmd_len : 16u);
        return AOS_ETPM_FAULT;
    }
    u32 rlen = (u32)rlen_i, rqwords = (rlen + 7u) / 8u;
    (void)ktpm_leaf_qword_unpack(rsp, (i64)rlen, 0, (i64)rlen, (i64)q0);
    (void)ktpm_leaf_qword_unpack(rsp, (i64)rlen, 8, (i64)rlen, (i64)q1);
    for (u32 i = 2u; i < rqwords; i++)
        (void)ktpm_leaf_qword_unpack(rsp, (i64)rlen, (i64)(i * 8u), (i64)rlen,
                                     (i64)ktpm_rd64(TPM_CRB_DATA_BUFFER_0 + i * 8u));
    ktpm_scrub_crb_buf(rlen);
    *rsp_len_out = rlen;
    return 0;
}

/* ---- Session & Command Dispatch via Typed Alien-S Leaves ---- */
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

_Static_assert(sizeof(ktpm_sess_t) == 96 && offsetof(ktpm_sess_t, handle) == 16 &&
                   offsetof(ktpm_sess_t, nonce_caller) == 20 && offsetof(ktpm_sess_t, nonce_tpm) == 52 &&
                   offsetof(ktpm_sess_t, last_rc) == 84 && offsetof(ktpm_sess_t, param_off) == 88 &&
                   offsetof(ktpm_sess_t, param_len) == 92 &&
                   sizeof(ktpm_nv_info_t) == 80 && offsetof(ktpm_nv_info_t, attrs) == 4 &&
                   offsetof(ktpm_nv_info_t, data_size) == 8 && offsetof(ktpm_nv_info_t, policy_len) == 10 &&
                   offsetof(ktpm_nv_info_t, policy) == 12 && offsetof(ktpm_nv_info_t, name) == 44 &&
                   KTPM_RH_OWNER == 0x40000001u && KTPM_CC_UNSEAL == 350u &&
                   TPM_H_SRK == 2164367792u && TPM_H_SEED == 2164367793u &&
                   TPM_H_CTR_SVN == 27373582u && TPM_H_FRESH == 27373587u && TPM_H_MARKER == 27373576u &&
                   KTPMA_NV_WRITTEN == (1u << 29) &&
                   TPM_CRB_DATA_BUFFER_SIZE == 3968u && AOS_EKEY_SEALED == -123,
               "ktpm struct/constant ABI mismatch with capstone_tpm/ks_test_leaves.aln");

static u8 g_tpm_fresh_name[34];
static ktpm_sess_t g_tpm_fresh_sess;
static u64 g_tpm_fresh_seq = 0;

static i64 ktpm_start_session(u8 stype, ktpm_sess_t *s) {
    ktpm_zero(s, sizeof *s);
    i64 clen = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 3, stype, 0, 0);
    if (clen < 0) return AOS_ETPM_FAULT;
    ktpm_cpy(s->nonce_caller, g_tpm_cmd_buf + 20, 32);
    u32 rlen = 0;
    if (ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen) != 0) return AOS_ETPM_FAULT;
    return ktpm_leaf_parse_pub(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (i64)rlen, 3, (u8 *)s, sizeof *s) == 0 ? 0 : AOS_ETPM_FAULT;
}

static void ktpm_flush_context(u32 handle) {
    i64 clen = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, KTPM_CC_FLUSH_CONTEXT, handle, 0);
    u32 rlen = 0;
    if (clen > 0) ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
}

static i64 ktpm_cmd_hmac(ktpm_sess_t *s, u32 cc, const u32 *handles, u32 nhandles,
                         const u8 *hnames, u32 hnames_len, const u8 *params, u32 plen,
                         u32 rsp_nhandles, const u8 **rsp_params, u32 *rsp_plen) {
    static u8 req_buf[116 + 4100];
    if (nhandles > 2u || hnames_len > 4100u || plen > 4100u - hnames_len) return AOS_EINVAL;
    u64 pk = (u64)cc | ((u64)nhandles << 32) | ((u64)hnames_len << 36) | ((u64)plen << 49);
    u64 h01 = (nhandles >= 1u ? (u64)handles[0] : 0ull) | (nhandles >= 2u ? ((u64)handles[1] << 32) : 0ull);
    if (ktpm_leaf_sess_pack_hmac(req_buf, 116, (const u8 *)s, sizeof *s, (i64)pk, (i64)h01) != 0) return AOS_EINVAL;
    if (hnames_len > 0) ktpm_cpy(req_buf + 116, hnames, hnames_len);
    if (plen > 0) ktpm_cpy(req_buf + 116 + hnames_len, params, plen);
    i64 clen = ktpm_leaf_build_cmd_hmac(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf,
                                        req_buf, (i64)(116u + hnames_len + plen),
                                        g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    int sens_cc = (cc == KTPM_CC_CREATE || cc == KTPM_CC_LOAD || cc == KTPM_CC_UNSEAL || cc == KTPM_CC_GET_RANDOM);
    if (sens_cc) ktpm_zero(req_buf, 116u + hnames_len + plen);
    if (clen < 0) return AOS_EINVAL;

    u32 rlen = 0;
    i64 tr = ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
    if (sens_cc) ktpm_zero(g_tpm_cmd_buf, (u64)clen);
    if (tr != 0) {
        if (sens_cc) ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        return tr;
    }
    s->cc = cc;
    s->rsp_nh = rsp_nhandles;
    s->rlen = rlen;
    s->_pad = 0;
    i64 vrc = ktpm_leaf_verify_rsp_hmac(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (u8 *)s, sizeof *s,
                                        g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    g_tpm_last_rc = s->last_rc;
    if (vrc == 0) {
        if (rsp_params) *rsp_params = g_tpm_rsp_buf + s->param_off;
        if (rsp_plen) *rsp_plen = s->param_len;
        return 0;
    }
    if (sens_cc) ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return (vrc == -1) ? AOS_ETPM_FAULT : (vrc == -2 ? AOS_ETPM_TAMPER : vrc);
}

static i64 ktpm_cmd_expect_rc(i64 kind, i64 a0, i64 a1, i64 a2, u32 rc1, u32 rc2) {
    u32 rlen = 0;
    i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, kind, a0, a1, a2);
    if (cl < 0 || ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0) return AOS_ETPM_FAULT;
    u32 rc = ktpm_be32(g_tpm_rsp_buf + 6);
    return (rc == rc1 || rc == rc2) ? 0 : AOS_ETPM_FAULT;
}

static i64 ktpm_startup_clear(void) {
    return ktpm_cmd_expect_rc(0, KTPM_SU_CLEAR, 0, 0, KTPM_RC_SUCCESS, KTPM_RC_INITIALIZE);
}

static i64 ktpm_read_public_obj(u32 handle, u8 *pub_out, u32 pub_cap, u32 *pub_len_out, u8 name_out[34]) {
    i64 clen = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, KTPM_CC_READ_PUBLIC, handle, 0);
    u32 rlen = 0;
    i64 tr = ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
    if (tr != 0) return tr;
    u8 out[40 + 256];
    u32 cap = pub_cap > 256u ? 256u : pub_cap;
    i64 pr = ktpm_leaf_parse_pub(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (i64)rlen, 1, out, (i64)(40u + cap));
    if (pr != 0) return pr == 1 ? 1 : (pr == -2 ? AOS_ETPM_TAMPER : AOS_ETPM_FAULT);
    *pub_len_out = ktpm_le32(out);
    ktpm_cpy(pub_out, out + 40, *pub_len_out);
    if (name_out) ktpm_cpy(name_out, out + 4, 34);
    return 0;
}

static i64 ktpm_nv_read_public(u32 handle, ktpm_nv_info_t *info) {
    ktpm_zero(info, sizeof *info);
    i64 clen = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, KTPM_CC_NV_READPUBLIC, handle, 0);
    u32 rlen = 0;
    i64 tr = ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
    if (tr != 0) return tr;
    i64 pr = ktpm_leaf_parse_pub(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (i64)rlen, 2, (u8 *)info, sizeof *info);
    return pr == 0 ? 0 : (pr == 1 ? 1 : (pr == -2 ? AOS_ETPM_TAMPER : AOS_ETPM_FAULT));
}

static i64 ktpm_nv_hmac_op(ktpm_sess_t *s, u32 mode, u32 arg, u32 cc, u32 handle, const u8 *name,
                           const u8 *data, u32 dlen, const u8 *extra_p, u32 extra_plen,
                           const u8 **rp_out, u32 *rplen_out) {
    u32 hs[2] = { mode == 3u ? handle : KTPM_RH_OWNER, handle };
    u8 buf[304];
    ktpm_wr_le32(buf + 0, mode);
    ktpm_wr_le32(buf + 4, arg);
    i64 plen = ktpm_leaf_pack_nv_cmd(name ? name : buf, name ? 34 : 0, data ? data : buf, (i64)dlen, buf, sizeof buf);
    if (plen < 0) return AOS_EINVAL;
    i64 rc = ktpm_cmd_hmac(s, cc, hs, mode == 3u ? 1u : 2u, buf, mode == 3u ? 4u : 38u,
                           extra_p ? extra_p : (buf + 40), extra_p ? extra_plen : (u32)plen, 0, rp_out, rplen_out);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_read(ktpm_sess_t *s, u32 handle, const u8 nv_name[34], u16 size, u8 *out) {
    const u8 *rp = NULL;
    u32 rplen = 0;
    i64 rc = ktpm_nv_hmac_op(s, 0u, size, KTPM_CC_NV_READ, handle, nv_name, NULL, 0, NULL, 0, &rp, &rplen);
    return rc != 0 ? rc : (ktpm_leaf_check_nv_read_rsp(rp, (i64)rplen, (i64)size, out, (i64)size) == 0 ? 0 : AOS_ETPM_TAMPER);
}

static i64 ktpm_nv_write(ktpm_sess_t *s, u32 handle, const u8 nv_name[34], const u8 *data, u16 size) {
    return ktpm_nv_hmac_op(s, 1u, 0u, KTPM_CC_NV_WRITE, handle, nv_name, data, size, NULL, 0, NULL, NULL);
}

static i64 ktpm_nv_simple_owner(ktpm_sess_t *s, u32 cc, u32 handle, const u8 name[34], const u8 *p, u32 plen) {
    return ktpm_nv_hmac_op(s, 2u, 0u, cc, handle, name, NULL, 0, p, plen, NULL, NULL);
}

static i64 ktpm_pcr_read_range(ktpm_sess_t *s, u32 lo, u32 hi, u8 out_lo[32], u8 out_hi[32]) {
    u8 io[80];
    io[0] = (u8)lo;
    io[1] = (u8)hi;
    if (ktpm_leaf_pcr_sel_parse(io, 0, io, sizeof io, 0) != 10) return AOS_EINVAL;
    const u8 *rp = NULL;
    u32 rplen = 0;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_PCR_READ, NULL, 0, NULL, 0, io, 10, 0, &rp, &rplen);
    if (rc != 0) return rc < 0 ? rc : AOS_ETPM_FAULT;
    i64 mode = (lo == hi) ? 1 : 2;
    if (ktpm_leaf_pcr_sel_parse(rp, (i64)rplen, io, sizeof io, mode) != 0) return AOS_ETPM_TAMPER;
    ktpm_cpy(out_lo, io + 16, 32);
    if (mode == 2 && out_hi) ktpm_cpy(out_hi, io + 48, 32);
    return 0;
}

static i64 ktpm_unseal_seed_impl(u8 *seed_out) {
    ktpm_sess_t ps;
    if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) {
        ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
        ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        return AOS_ETPM_FAULT;
    }
    i64 ret = AOS_ETPM_FAULT, hs = seed_out ? 1 : 0;
    int need_flush = 1;
    u32 rlen = 0;
    for (i64 step = 0; step < 3; ++step) {
        i64 cl = ktpm_leaf_unseal_build_step(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf,
                                             g_tpm_sha_scratch, sizeof g_tpm_sha_scratch, step, ps.handle);
        if (cl < 0 || ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0) {
            ret = (step != 1 && hs) ? AOS_EKEY_SEALED : AOS_ETPM_FAULT;
            goto out;
        }
        i64 mapped = ktpm_leaf_unseal_rc_map(step, (i64)ktpm_be32(g_tpm_rsp_buf + 6), hs);
        if (mapped != 0) {
            ret = (mapped == 1) ? AOS_EKEY_SEALED : AOS_ETPM_FAULT;
            goto out;
        }
    }
    need_flush = 0;
    if (seed_out) {
        if (rlen < 48u || ktpm_be16(g_tpm_rsp_buf + 14) != 32u) {
            ret = AOS_ETPM_TAMPER;
            goto out;
        }
        ktpm_cpy(seed_out, g_tpm_rsp_buf + 16, 32);
    }
    ret = 0;
out:
    if (need_flush) ktpm_flush_context(ps.handle);
    ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return ret;
}

/* ---- First-Boot Provisioning (Marker-Last S0 -> S6 driven by ktpm_leaf_prov_step) ---- */
static i64 ktpm_provision_s0_to_s6(ktpm_sess_t *s, const u8 pp[192]) {
    static u8 pctx[1024];
    ktpm_zero(pctx, sizeof pctx);
    ktpm_cpy(pctx, s, sizeof *s);
    ktpm_cpy(pctx + 96, pp, 192);
    i64 ret = AOS_ETPM_FAULT;
    for (;;) {
        i64 clen = ktpm_leaf_prov_step(pctx, sizeof pctx, g_tpm_cmd_buf, sizeof g_tpm_cmd_buf,
                                       g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
        if (clen == 0) {
            ret = 0;
            break;
        }
        if (clen < 0) {
            ret = (clen == -2) ? AOS_ETPM_TAMPER : AOS_ETPM_FAULT;
            break;
        }
        u32 rlen = 0;
        i64 tr = ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
        ktpm_zero(g_tpm_cmd_buf, (u64)clen);
        if (tr != 0) {
            ret = tr;
            break;
        }
        ktpm_cpy(g_tpm_cmd_buf, g_tpm_rsp_buf, rlen);
        ktpm_zero(g_tpm_rsp_buf, rlen);
        ktpm_wr_le32(pctx + 408, rlen);
    }
    u32 ps_h = ktpm_le32(pctx + 416);
    if (ret != 0 && ps_h != 0u) ktpm_flush_context(ps_h);
    ktpm_cpy(s, pctx, sizeof *s);
    ktpm_zero(pctx, sizeof pctx);
    ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return ret;
}

static i64 ktpm_s1_fail(ktpm_sess_t *hs, const char **err_tag, const char **err_reason,
                        const char *tag, const char *reason, i64 rc, int scrub_keys) {
    if (scrub_keys) { ktpm_zero(g_tpm_cdi_auth, 32); ktpm_zero(g_tpm_kek_root, 32); }
    if (hs && hs->handle != 0u) ktpm_flush_context(hs->handle);
    if (tag) *err_tag = tag;
    *err_reason = reason;
    return rc;
}

static i64 ktpm_read_marker_base(ktpm_sess_t *hs, const u8 mk_name[34], u64 nv_ctr, i64 locked,
                                 u64 *svn_base_out, const char **err_tag, const char **err_reason,
                                 const char *r_read, const char *r_inv) {
    u8 mkb[16];
    i64 rc = ktpm_nv_read(hs, TPM_H_MARKER, mk_name, 16u, mkb);
    if (rc != 0)
        return ktpm_s1_fail(hs, err_tag, err_reason,
                            (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT", r_read, rc, 0);
    i64 sb_i = ktpm_leaf_check_marker(mkb, sizeof mkb, (i64)nv_ctr, locked);
    if (sb_i < 0) return ktpm_s1_fail(hs, err_tag, err_reason, "ERR_TPM_TAMPERED", r_inv, AOS_ETPM_TAMPER, 0);
    if (svn_base_out) *svn_base_out = (u64)sb_i;
    return 0;
}

static i64 ktpm_s1_fresh_zero(ktpm_sess_t *hs, const u8 name[34], const char **err_tag, const char **err_reason,
                              const char *r_read, const char *r_nz, int force_tamper) {
    u8 fbuf[112];
    i64 rc = ktpm_nv_read(hs, TPM_H_FRESH, name, 112u, fbuf);
    if (rc != 0 || !ktpm_is_all_zero(fbuf, 112))
        return ktpm_s1_fail(hs, err_tag, err_reason,
                            (!force_tamper && rc != 0 && rc != AOS_ETPM_TAMPER) ? "ERR_TPM_FAULT" : "ERR_TPM_TAMPERED",
                            rc != 0 ? r_read : r_nz, (!force_tamper && rc != 0) ? rc : AOS_ETPM_TAMPER, 0);
    return 0;
}

/* ---- Total 5-Handle Prefix Lattice Classification (S0..S6) ---- */
i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active,
                     const char **err_tag, const char **err_reason) {
    static const char *const probe_reasons[10] = {
        "", "non_prefix", "srk_tmpl", "seed_tmpl", "ctr_tmpl", "fresh_tmpl", "marker_tmpl",
        "s4_ctr_unwritten", "s5_unwritten", "s6_marker_unwritten"
    };
    *err_tag = "ERR_TPM_FAULT"; *err_reason = "tpm_init";
    if (ktpm_startup_clear() != 0) { *err_reason = "startup"; return AOS_ETPM_FAULT; }
    ktpm_sess_t hs;
    if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) { *err_reason = "start_session"; return AOS_ETPM_FAULT; }

    u8 pp[192], srk_pub[256], seed_pub[256], srk_name[34], seed_name[34];
    ktpm_leaf_policies_and_pubs(pp, sizeof pp, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);

    u32 srk_len = 0, seed_len = 0;
    ktpm_nv_info_t nvs[3];
    i64 r_srk = ktpm_read_public_obj(TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name);
    i64 r_seed = ktpm_read_public_obj(TPM_H_SEED, seed_pub, sizeof seed_pub, &seed_len, seed_name);
    i64 r_ctr = ktpm_nv_read_public(TPM_H_CTR_SVN, &nvs[0]);
    i64 r_fresh = ktpm_nv_read_public(TPM_H_FRESH, &nvs[1]);
    i64 r_mk = ktpm_nv_read_public(TPM_H_MARKER, &nvs[2]);
    if (r_srk < 0 || r_seed < 0 || r_ctr < 0 || r_fresh < 0 || r_mk < 0)
        return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "probe_fault", AOS_ETPM_FAULT, 0);

    int p0 = (r_srk == 0), p1 = (r_seed == 0), p2 = (r_ctr == 0), p3 = (r_fresh == 0), p4 = (r_mk == 0);
    u32 mask = (u32)((p0 ? 1 : 0) | (p1 ? 2 : 0) | (p2 ? 4 : 0) | (p3 ? 8 : 0) | (p4 ? 16 : 0));
    u32 pubs_w[21] = {mask, srk_len, seed_len};
    if (p0 && srk_len == 26u) ktpm_cpy((u8 *)pubs_w + 12, srk_pub, 26);
    if (p1 && seed_len == 46u) ktpm_cpy((u8 *)pubs_w + 38, seed_pub, 46);
    i64 cls = ktpm_leaf_s1_eval_probes((const u8 *)nvs, sizeof nvs, (const u8 *)pubs_w, sizeof pubs_w, pp, sizeof pp);
    if (cls < 0)
        return ktpm_s1_fail(&hs, err_tag, err_reason, "ERR_TPM_TAMPERED",
                            (-cls <= 9) ? probe_reasons[-cls] : "non_prefix", AOS_ETPM_TAMPER, 0);

    int need_cleanup = (cls >= 2 && cls <= 4), need_provision = (cls <= 4);
    u64 svn_base = 0, nv_counter = 0;
    if (cls == 3) {
        i64 frc = ktpm_s1_fresh_zero(&hs, nvs[1].name, err_tag, err_reason, "s4_fresh_read", "s4_fresh_noninit", 0);
        if (frc != 0) return frc;
    } else if (cls >= 4) {
        u8 ctr_b[8];
        i64 rc = ktpm_nv_read(&hs, TPM_H_CTR_SVN, nvs[0].name, 8u, ctr_b);
        if (rc != 0)
            return ktpm_s1_fail(&hs, err_tag, err_reason,
                                (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT", "ctr_read", rc, 0);
        nv_counter = ktpm_be64(ctr_b);
        if (cls == 4) {
            i64 frc = ktpm_s1_fresh_zero(&hs, nvs[1].name, err_tag, err_reason, "s5_fresh_noninit", "s5_fresh_noninit", 1);
            if (frc != 0) return frc;
            if (nvs[2].attrs & KTPMA_NV_WRITTEN) {
                i64 mrc = ktpm_read_marker_base(&hs, nvs[2].name, nv_counter, 0, NULL,
                                                err_tag, err_reason, "s5_marker_mismatch", "s5_marker_mismatch");
                if (mrc != 0) return mrc;
            }
        } else {
            i64 mrc = ktpm_read_marker_base(&hs, nvs[2].name, nv_counter, 1, &svn_base,
                                            err_tag, err_reason, "s6_marker_read", "s6_marker_invalid");
            if (mrc != 0) return mrc;
        }
    }

    if (need_cleanup) {
        static const u32 ch[5] = {TPM_H_MARKER, TPM_H_FRESH, TPM_H_CTR_SVN, TPM_H_SEED, TPM_H_SRK};
        static const char *const cr[5] = {"cleanup_marker", "cleanup_fresh", "cleanup_ctr", "cleanup_seed", "cleanup_srk"};
        const u8 *cn[5] = {nvs[2].name, nvs[1].name, nvs[0].name, seed_name, srk_name};
        int cp[5] = {p4, p3, p2, p1, p0};
        for (int i = 0; i < 5; ++i) {
            if (!cp[i]) continue;
            u8 evp[4]; ktpm_wr32(evp, ch[i]);
            if (ktpm_nv_simple_owner(&hs, i < 3 ? KTPM_CC_NV_UNDEFINE_SPACE : KTPM_CC_EVICT_CONTROL,
                                     ch[i], cn[i], i < 3 ? NULL : evp, i < 3 ? 0u : 4u) != 0)
                return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, cr[i], AOS_ETPM_FAULT, 0);
        }
    }

    if (need_provision) {
        i64 rc = ktpm_provision_s0_to_s6(&hs, pp);
        if (rc != 0)
            return ktpm_s1_fail(&hs, err_tag, err_reason,
                                (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT", "provision", rc, 0);
        u8 ctr_b[8];
        if (ktpm_nv_read_public(TPM_H_CTR_SVN, &nvs[0]) != 0 || ktpm_nv_read_public(TPM_H_MARKER, &nvs[2]) != 0)
            return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "post_prov_probe", AOS_ETPM_FAULT, 0);
        if (ktpm_nv_read(&hs, TPM_H_CTR_SVN, nvs[0].name, 8u, ctr_b) != 0)
            return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "post_prov_read", AOS_ETPM_FAULT, 0);
        nv_counter = ktpm_be64(ctr_b);
        i64 mrc = ktpm_read_marker_base(&hs, nvs[2].name, nv_counter, 1, &svn_base,
                                        err_tag, err_reason, "post_prov_read", "post_prov_marker_invalid");
        if (mrc != 0) return mrc;
    }

    g_tpm_svn_base = svn_base;
    g_tpm_effective_svn = nv_counter - svn_base;
    if (rel_svn < g_tpm_effective_svn)
        return ktpm_s1_fail(&hs, err_tag, err_reason, "ERR_ROLLBACK", "svn_below_tpm", AOS_EAOSK_STALE, 0);

    u8 raw_seed[32];
    i64 rc = ktpm_unseal_seed_impl(raw_seed);
    if (rc != 0) { ktpm_zero(raw_seed, 32); return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "unseal_seed", rc, 0); }
    ktpm_hkdf_sha256(raw_seed, 32, "bpk-kdf-dom-dsk", g_tpm_cdi_auth);
    ktpm_hkdf_sha256(raw_seed, 32, "bpk-kdf-dom-kek-root", g_tpm_kek_root);
    ktpm_zero(raw_seed, 32);

    u8 p12_13[128], pvals[64];
    p12_13[64] = pq_active ? 2u : 1u;
    (void)ktpm_leaf_build_pcr12_13(aosu1_hash, 32, p12_13, sizeof p12_13, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    if (ktpm_nv_hmac_op(&hs, 3u, 12u, KTPM_CC_PCR_EXTEND, 12u, NULL, p12_13, 32, NULL, 0, NULL, NULL) != 0)
        return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "pcr12_close", AOS_ETPM_FAULT, 1);
    if (ktpm_nv_hmac_op(&hs, 3u, 13u, KTPM_CC_PCR_EXTEND, 13u, NULL, p12_13 + 64, 32, NULL, 0, NULL, NULL) != 0 ||
        ktpm_pcr_read_range(&hs, 12u, 13u, pvals, pvals + 32) != 0)
        return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "pcr13_measure", AOS_ETPM_FAULT, 1);
    i64 pchk = ktpm_leaf_check_pcr12_13(p12_13, 64, p12_13 + 64, 64, pvals, sizeof pvals);
    if (pchk == -1) return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "pcr12_close", AOS_ETPM_FAULT, 1);
    g_tpm_pcr12_closed = 1;
    if (pchk == -2) return ktpm_s1_fail(&hs, err_tag, err_reason, NULL, "pcr13_measure", AOS_ETPM_FAULT, 1);

    if (!need_provision && p3 && (nvs[1].attrs & KTPMA_NV_WRITTEN) && nvs[1].data_size == 112u) {
        ktpm_cpy(g_tpm_fresh_name, nvs[1].name, 34u);
        g_tpm_fresh_cached = 1;
    }
    if (hs.handle != 0u) { g_tpm_fresh_sess = hs; g_tpm_fresh_sess_open = 1; }
    print("CAPSTONE_V21_TPM_OK");
    kv("svn_base", g_tpm_svn_base); kv("eff_svn", g_tpm_effective_svn);
    kv("provisioned", need_provision ? 1u : 0u); kv("cleaned", need_cleanup ? 1u : 0u);
    print("\n");
    return 0;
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
    print(name); print("\n");
    __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
    for (;;) __asm__ volatile("hlt");
}

static void ktpm_t_crb_err(int need_prep, const char *prep_tag, u32 d0, u32 d4, int op, const char *err_tag) {
    if (need_prep && ktpm_crb_prepare() != 0) ktpm_test_halt(0, prep_tag);
    if (op == 0) {
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0, d0);
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + 4u, d4);
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
    } else if (op == 1) ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
    else if (op == 2) (void)*(volatile u8 *)(u64)(G_TPM_CRB_MMIO + TPM_LOC_STATE_0);
    else {
        u32 tmp = 0u;
        __asm__ volatile("movl (%1), %0" : "=r"(tmp) : "r"((u64)(G_TPM_CRB_MMIO + 1u)) : "memory");
        (void)tmp;
    }
    if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, err_tag);
}

void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn) {
    (void)rel_svn;
    if (test_mode == 201) {
        if (ktpm_startup_clear() != 0 || ktpm_crb_prepare() != 0) ktpm_test_halt(0, "spike_prep");
        u8 cmd[64]; ktpm_leaf_build_cmd(cmd, sizeof cmd, 6, 32, 0, 0);
        for (u32 i = 0; i < 3u; i++) ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + i * 4u, ktpm_le32(cmd + i * 4u));
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        u64 spins = 0;
        while ((ktpm_rd32(TPM_CRB_CTRL_START_0) & 1u) != 0u) { spins++; __asm__ volatile("pause"); }
        (void)ktpm_rd32(TPM_CRB_DATA_BUFFER_0);
        if (ktpm_go_idle_quiesce() != 0 || (ktpm_rd32(TPM_CRB_CTRL_STS_0) & 2u) == 0u ||
            ktpm_rd32(TPM_CRB_DATA_BUFFER_0) != 0u || ktpm_crb_prepare() != 0) ktpm_test_halt(0, "spike_scrub");
        for (u32 i = 0; i < 3u; i++) ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + i * 4u, ktpm_le32(cmd + i * 4u));
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        u64 t0 = clock_ns();
        while (clock_ns() - t0 < 15000000ull) __asm__ volatile("pause");
        ktpm_t_crb_err(0, NULL, 0, 0, 1, "spike_m1_overlap_start");
        ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 2u);
        ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_REQ_0) & 1u) != 0u ||
            ktpm_poll_crb(TPM_CRB_CTRL_STS_0, 2u, 2u, 500000000ull, 1) != 0 ||
            ktpm_rd32(TPM_CRB_DATA_BUFFER_0) != 0u) ktpm_test_halt(0, "spike_m1_scrub");
        print("V21_SPIKE"); kv("spins", spins); print("\n");
        ktpm_test_halt(1, "neg10a_spike");
    }
    if (test_mode == 202) {
        ktpm_t_crb_err(0, NULL, 0, 0, 1, "crb_noloc");
        ktpm_t_crb_err(1, "crb_prep", 0x00000180u, 0x00000800u, 0, "crb_short");
        ktpm_t_crb_err(1, "crb_prep2", 0x00000180u, 0x00000010u, 0, "crb_long");
        ktpm_t_crb_err(1, "crb_prep3", 0, 0, 2, "crb_8bit");
        ktpm_t_crb_err(1, "crb_prep4", 0, 0, 3, "crb_misalign");
        ktpm_test_halt(1, "neg10a_crb");
    }
    static KtpmTestCtx tc;
    ktpm_sess_t sess[2];
    u8 srk_pub[256];
    u8 srk_name[34];
    u32 srk_len = 0;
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
        tc.bufs_zero = (ktpm_is_all_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf) &&
                        ktpm_is_all_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf)) ? 1u : 0u;
        i64 act = ktpm_test_leaf_step((u8 *)&tc, sizeof tc);
        if (act == 0) ktpm_test_halt(1, (const char *)tc.tag);
        if (act < 0) {
            if (sess[1].handle) ktpm_flush_context(sess[1].handle);
            if (sess[0].handle) ktpm_flush_context(sess[0].handle);
            ktpm_test_halt(0, "ktpm_w1_script_fail");
        }
        if (act == 1) tc.last_rc = ktpm_cmd_expect_rc((i64)tc.a0, (i64)tc.a1, tc.a0 == 1 ? (i64)sess[tc.a2].handle : (i64)tc.a2, (i64)tc.a3, (u32)tc.a4, (u32)tc.a5);
        else if (act == 2) tc.last_rc = ktpm_start_session((u8)tc.a0, &sess[tc.a1]);
        else if (act == 3) {
            ktpm_flush_context(sess[tc.a0].handle);
            sess[tc.a0].handle = 0;
            tc.last_rc = 0;
        } else if (act == 4) {
            tc.last_rc = ktpm_cmd_hmac(&sess[tc.a0], (u32)tc.a1, NULL, 0, NULL, 0, tc.buf, (u32)tc.a2, 0, NULL, NULL);
            if (tc.a3) {
                ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
                ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
            }
        } else if (act == 5) {
            tc.last_rc = ktpm_pcr_read_range(&sess[0], (u32)tc.a0, (u32)tc.a1, tc.p12_a + tc.a2, tc.a3 ? (tc.p12_a + tc.a3) : NULL);
        } else if (act == 6) {
            tc.last_rc = ktpm_try_unseal_post_stage1();
        } else if (act == 7) {
            ktpm_leaf_pcr_expected(aosu1_hash, 32, tc.p13_exp, 64, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
            tc.last_rc = 0;
        }
        else if (act == 8) tc.last_rc = ktpm_nv_read_public((u32)tc.a0, (ktpm_nv_info_t *)(tc.nv_info + tc.a1 * 80u));
        else if (act == 9) tc.last_rc = ktpm_nv_write(&sess[0], (u32)tc.a0, tc.nv_info + tc.a1 * 80u + 44u, tc.buf, (u16)tc.a2);
        else if (act == 10) tc.last_rc = ktpm_read_public_obj(TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name);
        else if (act == 11) tc.last_rc = ktpm_nv_simple_owner(&sess[0], KTPM_CC_EVICT_CONTROL, TPM_H_SRK, srk_name, tc.buf, 4);
    }
}
#endif

/* --- Public helpers for Ring-0 KeystoreCap broker (kkeystore.c) --- */
void ktpm_sha256_pub(const void *data, u64 n, u8 out[32]) { cap_sha256(data, (i64)n, out, 32, g_tpm_sha_scratch, 512); }
void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) { ktpm_hkdf_sha256(ikm, ikm_len, domain, out); }

static void ktpm_fresh_invalidate_sess(int after_timeout) {
    if (g_tpm_fresh_sess_open) {
        if (!after_timeout && !g_tpm_frozen && g_tpm_fresh_sess.handle != 0u)
            ktpm_flush_context(g_tpm_fresh_sess.handle);
        g_tpm_fresh_sess_open = 0;
    }
    g_tpm_fresh_sess.handle = 0u;
    g_tpm_fresh_cached = 0;
}

int ktpm_go_idle_quiesce_pub(void) {
    ktpm_fresh_invalidate_sess(0);
    return ktpm_go_idle_quiesce();
}

static i64 ktpm_fresh_ensure_ready(void) {
    if (!g_tpm_fresh_cached) {
        ktpm_nv_info_t info;
        if (ktpm_nv_read_public(TPM_H_FRESH, &info) != 0 || info.data_size != 112u) return AOS_ETPM_FAULT;
        ktpm_cpy(g_tpm_fresh_name, info.name, 34u);
        g_tpm_fresh_cached = 1;
    }
    if (!g_tpm_fresh_sess_open || g_tpm_fresh_sess.handle == 0u) {
        i64 rc = ktpm_start_session(0x00u, &g_tpm_fresh_sess);
        if (rc != 0) return rc;
        g_tpm_fresh_sess_open = 1;
    }
    g_tpm_fresh_seq++;
    __builtin_memcpy(g_tpm_fresh_sess.nonce_caller, &g_tpm_fresh_seq, 8);
    return 0;
}

static i64 ktpm_fresh_io(int is_write, u8 *buf112, const u8 *pre_anchor, int *settled_post_out) {
    if (settled_post_out) *settled_post_out = 0;
    for (int attempt = 0; attempt < 2; attempt++) {
        i64 rc = ktpm_fresh_ensure_ready();
        if (rc != 0) return rc;
        rc = is_write ? ktpm_nv_write(&g_tpm_fresh_sess, TPM_H_FRESH, g_tpm_fresh_name, buf112, 112u)
                      : ktpm_nv_read(&g_tpm_fresh_sess, TPM_H_FRESH, g_tpm_fresh_name, 112u, buf112);
        if (rc == 0) {
            if (g_tpm_fresh_sess.handle == 0u) g_tpm_fresh_sess_open = 0;
            if (is_write) {
                g_tpm_nv_write_count++;
                if (settled_post_out) *settled_post_out = 1;
            }
            return 0;
        }
        i64 fl = (g_tpm_last_timed_out ? 2 : 0) | (g_tpm_frozen ? 1 : 0);
        int retry = (attempt == 0) && (ktpm_leaf_is_transient_rc((i64)g_tpm_last_rc, fl) == 1);
        int was_to = g_tpm_last_timed_out;
        ktpm_fresh_invalidate_sess(was_to || retry);
        if (retry) continue;
        if (is_write && was_to && !g_tpm_frozen && pre_anchor && buf112) {
            u8 rb[112];
            if (ktpm_fresh_read(rb) == 0) {
                i64 rbc = ktpm_leaf_check_fresh_rb(rb, 112, pre_anchor, 112, buf112, 112);
                if (rbc == 1) {
                    g_tpm_nv_write_count++;
                    if (settled_post_out) *settled_post_out = 1;
                    return 0;
                }
                if (rbc == 0) return AOS_ETPM_FAULT;
                g_tpm_frozen = 1; return AOS_ETPM_TAMPER;
            }
            g_tpm_frozen = 1; return AOS_ETPM_FAULT;
        }
        return rc;
    }
    return AOS_ETPM_FAULT;
}

i64 ktpm_fresh_read(u8 out112[112]) { return ktpm_fresh_io(0, out112, NULL, NULL); }
i64 ktpm_fresh_write_settled(const u8 pre_anchor[112], const u8 post_anchor[112], int *settled_post_out) {
    return ktpm_fresh_io(1, (u8 *)post_anchor, pre_anchor, settled_post_out);
}
i64 ktpm_fresh_write(const u8 in112[112]) { return ktpm_fresh_write_settled(NULL, in112, NULL); }

i64 ktpm_ctr_svn_increment(void) {
    ktpm_sess_t ps;
    if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) return AOS_ETPM_FAULT;
    if (ktpm_cmd_expect_rc(2, KTPM_CC_POLICY_COMMANDCODE, ps.handle, KTPM_CC_NV_INCREMENT, 0, 0) != 0 ||
        ktpm_cmd_expect_rc(5, KTPM_CC_NV_INCREMENT, TPM_H_CTR_SVN, ps.handle, 0, 0) != 0) {
        ktpm_flush_context(ps.handle);
        return AOS_ETPM_FAULT;
    }
    g_tpm_nv_write_count++;
    return 0;
}

i64 ktpm_try_unseal_post_stage1(void) { return ktpm_unseal_seed_impl(NULL); }
