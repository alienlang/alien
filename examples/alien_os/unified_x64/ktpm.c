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

static u8 g_tpm_sha_scratch[1024];
static u8 g_tpm_cmd_buf[TPM_CRB_DATA_BUFFER_SIZE];
static u8 g_tpm_rsp_buf[TPM_CRB_DATA_BUFFER_SIZE];

/* ---- Freestanding Typed Alien-S TPM 2.0 Leaf Prototypes (capstone_tpm_leaves.aln) ---- */
extern i64 ktpm_leaf_ct_eq(const u8 *a, i64 alen, const u8 *b, i64 blen);
extern i64 ktpm_leaf_is_zero(const u8 *a, i64 alen);
extern i64 ktpm_leaf_hkdf_sha256(const u8 *ikm, i64 ikm_len, const u8 *dom, i64 dom_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_policies_and_pubs(u8 *out, i64 out_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_pcr_expected(const u8 *aosu1, i64 a_len, u8 *out, i64 out_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_build_cmd_hmac(u8 *cmd, i64 cmd_len, const u8 *req, i64 req_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_verify_rsp_hmac(const u8 *rsp, i64 rsp_len, u8 *sm, i64 sm_len, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_build_cmd(u8 *cmd, i64 cmd_len, i64 kind, i64 a0, i64 a1, i64 a2);
extern i64 ktpm_leaf_build_pol_pcr(u8 *cmd, i64 cmd_len, i64 ps_h, u8 *sc, i64 sc_len);
extern i64 ktpm_leaf_build_nv_define(u8 *params, i64 plen, const u8 *inb, i64 ilen);
extern i64 ktpm_leaf_parse_pub(const u8 *rsp, i64 rsp_len, i64 rlen, i64 kind, u8 *out, i64 out_len);
extern i64 ktpm_leaf_pcr_sel_parse(const u8 *rp, i64 rplen, u8 *io, i64 iolen, i64 mode);
extern i64 ktpm_leaf_validate_stage1_handles(const u8 *inb, i64 ilen);
extern i64 ktpm_leaf_build_create_seed(const u8 *seed, i64 slen, const u8 *pub, i64 plen, u8 *out, i64 olen);
extern i64 ktpm_leaf_parse_create_rsp(const u8 *rp, i64 rcap, i64 rplen, i64 cap);
extern i64 ktpm_leaf_check_marker(const u8 *mkb, i64 mlen, i64 nv_ctr, i64 locked);
extern i64 ktpm_leaf_pack_create_primary(const u8 *srk_pub, i64 slen, u8 *params, i64 plen);
extern i64 ktpm_leaf_pack_hmac_req(u8 *req, i64 rlen, const u8 *meta, i64 mlen, const u8 *hs, i64 hslen);
extern i64 ktpm_leaf_pack_nv_cmd(const u8 *name, i64 nlen, const u8 *data, i64 dlen, u8 *out, i64 olen);
extern i64 ktpm_leaf_check_nv_read_rsp(const u8 *rp, i64 rplen, i64 sz, u8 *out, i64 olen);
extern i64 ktpm_leaf_unseal_rc_map(i64 step, i64 trc, i64 has_seed);
extern i64 ktpm_leaf_stage1_classify(i64 mask, i64 ctr_a, i64 fr_a, i64 mk_a);

/* ---- TPM 2.0 Constants ---- */
#define KTPM_SU_CLEAR 0x0000u
#define KTPM_SU_STATE 0x0001u
#define KTPM_ALG_SHA256 0x000Bu
#define KTPM_SE_HMAC 0x00u
#define KTPM_SE_POLICY 0x01u
#define KTPM_RH_OWNER 0x40000001u
#define KTPM_RC_SUCCESS 0x00000000u
#define KTPM_RC_VALUE 0x00000084u
#define KTPM_RC_HANDLE 0x0000008Bu
#define KTPM_RC_INITIALIZE 0x00000100u
#define KTPM_RC_PCR_CHANGED 0x00000127u
#define KTPM_RC_HANDLE_1 0x0000018Bu
#define KTPM_RC_REFERENCE_H0 0x00000910u
#define KTPM_RC_POLICY_FAIL 0x0000099Du

#define KTPM_CC_EVICT_CONTROL 0x00000120u
#define KTPM_CC_NV_UNDEFINE_SPACE 0x00000122u
#define KTPM_CC_NV_DEFINE_SPACE 0x0000012Au
#define KTPM_CC_CREATE_PRIMARY 0x00000131u
#define KTPM_CC_NV_INCREMENT 0x00000134u
#define KTPM_CC_NV_WRITE 0x00000137u
#define KTPM_CC_NV_WRITELOCK 0x00000138u
#define KTPM_CC_NV_READ 0x0000014Eu
#define KTPM_CC_CREATE 0x00000153u
#define KTPM_CC_LOAD 0x00000157u
#define KTPM_CC_UNSEAL 0x0000015Eu
#define KTPM_CC_FLUSH_CONTEXT 0x00000165u
#define KTPM_CC_NV_READPUBLIC 0x00000169u
#define KTPM_CC_POLICY_AUTHVALUE 0x0000016Bu
#define KTPM_CC_POLICY_COMMANDCODE 0x0000016Cu
#define KTPM_CC_READ_PUBLIC 0x00000173u
#define KTPM_CC_GET_CAPABILITY 0x0000017Au
#define KTPM_CC_GET_RANDOM 0x0000017Bu
#define KTPM_CC_PCR_READ 0x0000017Eu
#define KTPM_CC_PCR_EXTEND 0x00000182u
#define KTPM_CC_POLICY_GET_DIGEST 0x00000189u

#define KTPMA_NV_OWNERWRITE (1u << 1)
#define KTPMA_NV_POLICYWRITE (1u << 3)
#define KTPMA_NV_NT_COUNTER (1u << 4)
#define KTPMA_NV_WRITELOCKED (1u << 11)
#define KTPMA_NV_WRITEDEFINE (1u << 13)
#define KTPMA_NV_OWNERREAD (1u << 17)
#define KTPMA_NV_WRITTEN (1u << 29)

/* ---- Memory & Endian Helpers ---- */
static void ktpm_zero(void *p, u64 n) {
    volatile u8 *b = (volatile u8 *)p;
    while (n > 0 && ((uintptr_t)b & 7u) != 0) { *b++ = 0; n--; }
    volatile u64 *w = (volatile u64 *)b;
    while (n >= 8u) { *w++ = 0ULL; n -= 8u; }
    b = (volatile u8 *)w;
    while (n > 0) { *b++ = 0; n--; }
}
static void ktpm_cpy(void *dst, const void *src, u64 n) { if (n > 0) memcpy(dst, src, (size_t)n); }
static int ktpm_ct_eq(const u8 *a, const u8 *b, u64 n) { return ktpm_leaf_ct_eq(a, (i64)n, b, (i64)n) == 1; }
static int ktpm_is_all_zero(const u8 *b, u64 n) { return ktpm_leaf_is_zero(b, (i64)n) == 1; }
static u16 ktpm_be16(const u8 *p) { return (u16)(((u16)p[0] << 8) | p[1]); }
static u32 ktpm_be32(const u8 *p) {
    return ((u32)p[0] << 24) | ((u32)p[1] << 16) | ((u32)p[2] << 8) | p[3];
}
static u64 ktpm_be64(const u8 *p) { return ((u64)ktpm_be32(p) << 32) | (u64)ktpm_be32(p + 4); }
static void ktpm_wr16(u8 *p, u16 v) { p[0] = (u8)(v >> 8); p[1] = (u8)(v & 0xFFu); }
static void ktpm_wr32(u8 *p, u32 v) {
    p[0] = (u8)(v >> 24); p[1] = (u8)((v >> 16) & 0xFFu);
    p[2] = (u8)((v >> 8) & 0xFFu); p[3] = (u8)(v & 0xFFu);
}
static void ktpm_wr_le16(u8 *p, u16 v) { __builtin_memcpy(p, &v, 2); }
static void ktpm_wr_le32(u8 *p, u32 v) { __builtin_memcpy(p, &v, 4); }
static void ktpm_wr_le64(u8 *p, u64 v) { __builtin_memcpy(p, &v, 8); }
static u32 ktpm_le32(const u8 *p) { u32 v; __builtin_memcpy(&v, p, 4); return v; }
static u16 ktpm_le16(const u8 *p) { u16 v; __builtin_memcpy(&v, p, 2); return v; }

static void ktpm_sha256(const void *data, u64 n, u8 out[32]) {
    cap_sha256(data, (i64)n, out, 32, g_tpm_sha_scratch, 512);
}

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

static int ktpm_go_idle_quiesce(void) {
    g_tpm_crb_ready = g_tpm_fresh_sess_open = g_tpm_fresh_cached = 0;
    ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 2u);
    u64 t0 = clock_ns();
    while ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 2u) == 0u) {
        if (clock_ns() - t0 > 500000000ull) { g_tpm_frozen = 1; return -1; }
        __asm__ volatile("pause");
    }
    return 0;
}

static int ktpm_crb_prepare(void) {
    ktpm_wr32_mmio(TPM_LOC_CTRL_0, 1u);
    u64 t0 = clock_ns();
    while ((ktpm_rd32(TPM_LOC_STATE_0) & 2u) == 0u) {
        if (clock_ns() - t0 > 500000000ull) return -1;
        __asm__ volatile("pause");
    }
    ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 1u);
    t0 = clock_ns();
    while ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 2u) != 0u) {
        if (clock_ns() - t0 > 500000000ull) return -1;
        __asm__ volatile("pause");
    }
    g_tpm_crb_ready = 1;
    return 0;
}

static i64 ktpm_transact(const u8 *cmd, u32 cmd_len, u8 *rsp, u32 *rsp_len_out) {
    g_tpm_last_timed_out = 0;
    g_tpm_last_rc = 0;
    if (g_tpm_frozen) return AOS_ETPM_FAULT;
    if (cmd_len < 10u || cmd_len > TPM_CRB_DATA_BUFFER_SIZE) return AOS_EINVAL;
    if (!g_tpm_crb_ready && ktpm_crb_prepare() != 0) return AOS_ETPM_FAULT;
    u32 qwords = (cmd_len + 7u) / 8u;
    for (u32 i = 0; i < qwords; i++) {
        u64 w = 0ULL;
        u32 off = i * 8u;
        if (off + 8u <= cmd_len) __builtin_memcpy(&w, cmd + off, 8);
        else for (u32 b = 0; off + b < cmd_len; b++) w |= ((u64)cmd[off + b] << (b * 8u));
        ktpm_wr64_mmio(TPM_CRB_DATA_BUFFER_0 + off, w);
    }
    ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
    u64 t0 = clock_ns();
    while ((ktpm_rd32(TPM_CRB_CTRL_START_0) & 1u) != 0u) {
        if (clock_ns() - t0 > 1000000000ull) {
            g_tpm_last_timed_out = 1;
            ktpm_go_idle_quiesce();
            return AOS_ETPM_FAULT;
        }
        for (int sp = 0; sp < 16; sp++) __asm__ volatile("pause");
    }
    u8 hdr[16];
    u64 q0 = ktpm_rd64(TPM_CRB_DATA_BUFFER_0), q1 = ktpm_rd64(TPM_CRB_DATA_BUFFER_0 + 8u);
    __builtin_memcpy(hdr, &q0, 8);
    __builtin_memcpy(hdr + 8, &q1, 8);
    u32 rlen = ktpm_be32(hdr + 2);
    if (rlen < 10u || rlen > TPM_CRB_DATA_BUFFER_SIZE) {
        g_tpm_crb_ready = 0;
        ktpm_scrub_crb_buf(cmd_len > 16u ? cmd_len : 16u);
        return AOS_ETPM_FAULT;
    }
    ktpm_cpy(rsp, hdr, rlen < 16u ? rlen : 16u);
    u32 rqwords = (rlen + 7u) / 8u;
    for (u32 i = 2u; i < rqwords; i++) {
        u64 w = ktpm_rd64(TPM_CRB_DATA_BUFFER_0 + i * 8u);
        u32 off = i * 8u;
        if (off + 8u <= rlen) __builtin_memcpy(rsp + off, &w, 8);
        else for (u32 b = 0; off + b < rlen; b++) rsp[off + b] = (u8)((w >> (b * 8u)) & 0xFFu);
    }
    ktpm_scrub_crb_buf(rlen);
    *rsp_len_out = rlen;
    return 0;
}

/* ---- Session & Command Dispatch via Typed Alien-S Leaves ---- */
typedef struct {
    u32 handle;
    u8 nonce_tpm[32];
    u8 nonce_caller[32];
} ktpm_sess_t;

typedef struct {
    int present;
    u32 attrs;
    u16 data_size;
    u16 policy_len;
    u8 policy[32];
    u8 name[34];
} ktpm_nv_info_t;

static u8 g_tpm_fresh_name[34];
static ktpm_sess_t g_tpm_fresh_sess;
static u64 g_tpm_fresh_seq = 0;

static i64 ktpm_start_session(u8 stype, ktpm_sess_t *s) {
    i64 clen = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 3, stype, 0, 0);
    if (clen < 0) return AOS_ETPM_FAULT;
    ktpm_cpy(s->nonce_caller, g_tpm_cmd_buf + 20, 32);
    u32 rlen = 0;
    if (ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen) != 0) return AOS_ETPM_FAULT;
    u8 out[36];
    if (ktpm_leaf_parse_pub(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (i64)rlen, 0, out, sizeof out) != 0)
        return AOS_ETPM_FAULT;
    s->handle = ktpm_le32(out);
    ktpm_cpy(s->nonce_tpm, out + 4, 32);
    return 0;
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
    if (nhandles > 8u || hnames_len > 4100u || plen > 4100u - hnames_len) return AOS_EINVAL;
    u8 meta[84];
    ktpm_wr_le32(meta + 0, cc);
    ktpm_wr_le32(meta + 4, nhandles);
    ktpm_wr_le32(meta + 8, hnames_len);
    ktpm_wr_le32(meta + 12, plen);
    ktpm_wr_le32(meta + 16, s->handle);
    ktpm_cpy(meta + 20, s->nonce_caller, 32);
    ktpm_cpy(meta + 52, s->nonce_tpm, 32);
    if (ktpm_leaf_pack_hmac_req(req_buf, 116, meta, sizeof meta,
                                handles ? (const u8 *)handles : meta, (i64)(nhandles * 4u)) != 0)
        return AOS_EINVAL;
    if (hnames_len > 0) ktpm_cpy(req_buf + 116, hnames, hnames_len);
    if (plen > 0) ktpm_cpy(req_buf + 116 + hnames_len, params, plen);
    i64 clen = ktpm_leaf_build_cmd_hmac(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf,
                                        req_buf, (i64)(116u + hnames_len + plen),
                                        g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    int sens_cc = (cc == KTPM_CC_CREATE || cc == KTPM_CC_LOAD ||
                   cc == KTPM_CC_UNSEAL || cc == KTPM_CC_GET_RANDOM);
    if (sens_cc) ktpm_zero(req_buf, 116u + hnames_len + plen);
    if (clen < 0) return AOS_EINVAL;

    u32 rlen = 0;
    i64 tr = ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
    if (sens_cc) ktpm_zero(g_tpm_cmd_buf, (u64)clen);
    if (tr != 0) {
        if (sens_cc) ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        return tr;
    }
    u8 sm[96];
    ktpm_zero(sm, sizeof sm);
    ktpm_wr_le32(sm + 0, cc);
    ktpm_wr_le32(sm + 4, rsp_nhandles);
    ktpm_wr_le32(sm + 8, rlen);
    ktpm_wr_le32(sm + 16, s->handle);
    ktpm_cpy(sm + 20, s->nonce_caller, 32);
    ktpm_cpy(sm + 52, s->nonce_tpm, 32);
    i64 vrc = ktpm_leaf_verify_rsp_hmac(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, sm, sizeof sm,
                                        g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    g_tpm_last_rc = ktpm_le32(sm + 84);
    if (vrc == 0) {
        s->handle = ktpm_le32(sm + 16);
        ktpm_cpy(s->nonce_tpm, sm + 52, 32);
        if (rsp_params) *rsp_params = g_tpm_rsp_buf + ktpm_le32(sm + 88);
        if (rsp_plen) *rsp_plen = ktpm_le32(sm + 92);
        return 0;
    }
    if (sens_cc) ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    if (vrc == -1) return AOS_ETPM_FAULT;
    if (vrc == -2) return AOS_ETPM_TAMPER;
    return vrc;
}

/* ---- Individual TPM Operations ---- */
static i64 ktpm_startup_clear(void) {
    i64 clen = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 0, KTPM_SU_CLEAR, 0, 0);
    u32 rlen = 0;
    i64 tr = ktpm_transact(g_tpm_cmd_buf, (u32)clen, g_tpm_rsp_buf, &rlen);
    if (tr != 0) return tr;
    u32 rc = ktpm_be32(g_tpm_rsp_buf + 6);
    return (rc == KTPM_RC_SUCCESS || rc == KTPM_RC_INITIALIZE) ? 0 : AOS_ETPM_FAULT;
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
    u8 out[80];
    i64 pr = ktpm_leaf_parse_pub(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf, (i64)rlen, 2, out, sizeof out);
    if (pr != 0) return pr == 1 ? 1 : (pr == -2 ? AOS_ETPM_TAMPER : AOS_ETPM_FAULT);
    info->present = 1;
    info->attrs = ktpm_le32(out + 4);
    info->data_size = ktpm_le16(out + 8);
    info->policy_len = ktpm_le16(out + 10);
    if (info->policy_len > 0) ktpm_cpy(info->policy, out + 12, info->policy_len);
    ktpm_cpy(info->name, out + 44, 34);
    return 0;
}

_Static_assert(KTPM_RH_OWNER == 0x40000001u && KTPM_ALG_SHA256 == 0x000Bu &&
                   KTPM_RC_VALUE == 0x84u && KTPM_RC_PCR_CHANGED == 0x127u && KTPM_RC_POLICY_FAIL == 0x99Du &&
                   KTPMA_NV_WRITTEN == (1u << 29) && KTPMA_NV_WRITELOCKED == (1u << 11),
               "TPM constants ABI mismatch with capstone_tpm_leaves.aln");

static i64 ktpm_nv_read(ktpm_sess_t *s, u32 handle, const u8 nv_name[34], u16 size, u8 *out) {
    u32 hs[2] = {KTPM_RH_OWNER, handle};
    u8 buf[304];
    ktpm_wr_le32(buf + 0, 0u);
    ktpm_wr_le32(buf + 4, (u32)size);
    if (ktpm_leaf_pack_nv_cmd(nv_name, 34, buf, 0, buf, sizeof buf) != 4) return AOS_EINVAL;
    const u8 *rp = NULL;
    u32 rplen = 0;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_READ, hs, 2, buf, 38, buf + 40, 4, 0, &rp, &rplen);
    if (rc != 0) return rc < 0 ? rc : AOS_ETPM_FAULT;
    return ktpm_leaf_check_nv_read_rsp(rp, (i64)rplen, (i64)size, out, (i64)size) == 0 ? 0 : AOS_ETPM_TAMPER;
}

static i64 ktpm_nv_write(ktpm_sess_t *s, u32 handle, const u8 nv_name[34], const u8 *data, u16 size) {
    u32 hs[2] = {KTPM_RH_OWNER, handle};
    u8 buf[304];
    ktpm_wr_le32(buf + 0, 1u);
    ktpm_wr_le32(buf + 4, 0u);
    i64 plen = ktpm_leaf_pack_nv_cmd(nv_name, 34, data, (i64)size, buf, sizeof buf);
    if (plen < 0) return AOS_EINVAL;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_WRITE, hs, 2, buf, 38, buf + 40, (u32)plen, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_define(ktpm_sess_t *s, u32 handle, u32 attrs, const u8 *pol, u16 pol_len, u16 dsz) {
    if (pol_len > 32u || (pol_len > 0u && !pol)) return AOS_EINVAL;
    u32 hs[1] = {KTPM_RH_OWNER};
    u8 hn[4], inb[44], params[80];
    ktpm_wr32(hn, KTPM_RH_OWNER);
    ktpm_wr_le32(inb, handle);
    ktpm_wr_le32(inb + 4, attrs);
    ktpm_wr_le16(inb + 8, dsz);
    ktpm_wr_le16(inb + 10, pol_len);
    if (pol_len > 0) ktpm_cpy(inb + 12, pol, pol_len);
    i64 plen = ktpm_leaf_build_nv_define(params, sizeof params, inb, (i64)(12u + pol_len));
    if (plen < 0) return AOS_EINVAL;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_DEFINE_SPACE, hs, 1, hn, 4, params, (u32)plen, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_simple_owner(ktpm_sess_t *s, u32 cc, u32 handle, const u8 name[34], const u8 *p, u32 plen) {
    u32 hs[2] = {KTPM_RH_OWNER, handle};
    u8 buf[304];
    ktpm_wr_le32(buf + 0, 2u);
    ktpm_wr_le32(buf + 4, 0u);
    if (ktpm_leaf_pack_nv_cmd(name, 34, buf, 0, buf, sizeof buf) != 0) return AOS_EINVAL;
    i64 rc = ktpm_cmd_hmac(s, cc, hs, 2, buf, 38, p, plen, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_increment_policy(u32 handle) {
    ktpm_sess_t ps;
    if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) return AOS_ETPM_FAULT;
    u32 rlen = 0;
    i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 2, KTPM_CC_POLICY_COMMANDCODE, ps.handle, KTPM_CC_NV_INCREMENT);
    if (ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != 0) {
        ktpm_flush_context(ps.handle);
        return AOS_ETPM_FAULT;
    }
    cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 5, KTPM_CC_NV_INCREMENT, handle, ps.handle);
    if (ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != 0) {
        ktpm_flush_context(ps.handle);
        return AOS_ETPM_FAULT;
    }
    return 0;
}

static i64 ktpm_pcr_extend(ktpm_sess_t *s, u32 pcr_idx, const u8 digest[32]) {
    u32 hs[1] = {pcr_idx};
    u8 buf[304];
    ktpm_wr_le32(buf + 0, 3u);
    ktpm_wr_le32(buf + 4, pcr_idx);
    if (ktpm_leaf_pack_nv_cmd(buf, 0, digest, 32, buf, sizeof buf) != 38) return AOS_EINVAL;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_PCR_EXTEND, hs, 1, buf, 4, buf + 40, 38, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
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

/* Executes PolicyPCR(PCR12=0^32) -> PolicyCommandCode(Unseal) -> TPM2_Unseal(TPM_H_SEED).
 * When seed_out != NULL (Stage-1), copies 32-byte seed; when NULL (post-Stage-1 probe), returns 0 on unseal. */
static i64 ktpm_unseal_seed_impl(u8 *seed_out) {
    ktpm_sess_t ps;
    if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) {
        ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
        ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        return AOS_ETPM_FAULT;
    }
    i64 ret = AOS_ETPM_FAULT;
    i64 hs = seed_out ? 1 : 0;
    int need_flush = 1;
    u32 rlen = 0;
    i64 cls[3] = {
        ktpm_leaf_build_pol_pcr(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, ps.handle,
                                g_tpm_sha_scratch, sizeof g_tpm_sha_scratch),
        0,
        0
    };
    for (i64 step = 0; step < 3; ++step) {
        if (step == 1)
            cls[1] = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 2,
                                         KTPM_CC_POLICY_COMMANDCODE, ps.handle, KTPM_CC_UNSEAL);
        else if (step == 2)
            cls[2] = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 4,
                                         KTPM_CC_UNSEAL, TPM_H_SEED, ps.handle);
        if (cls[step] < 0 || ktpm_transact(g_tpm_cmd_buf, (u32)cls[step], g_tpm_rsp_buf, &rlen) != 0) {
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

/* ---- First-Boot Provisioning (Marker-Last, S0 -> S6) ---- */
static i64 ktpm_provision_s0_to_s6(ktpm_sess_t *s, const u8 pp[192]) {
    const u8 *d_inc = pp + 32, *srk_pub = pp + 64, *seed_pub = pp + 128;
    u8 params[256], raw_seed[32], hn1[4], srk_name[34], seed_name[34], evp[4];
    ktpm_zero(params, sizeof params); ktpm_zero(raw_seed, sizeof raw_seed);
    i64 ret = AOS_ETPM_FAULT;
    u32 hs1[1] = {KTPM_RH_OWNER}, hs2[1] = {TPM_H_SRK};
    ktpm_wr32(hn1, KTPM_RH_OWNER);
    const u8 *rp = NULL; u32 rplen = 0;

    /* Step 1: CreatePrimary(SRK) + EvictControl -> TPM_H_SRK */
    if (ktpm_leaf_pack_create_primary(srk_pub, 26, params, sizeof params) != 40) goto out;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_CREATE_PRIMARY, hs1, 1, hn1, 4, params, 40u, 1, &rp, &rplen);
    if (rc != 0) { ret = rc < 0 ? rc : AOS_ETPM_FAULT; goto out; }
    u32 srk_th = ktpm_be32(g_tpm_rsp_buf + 10);
    ktpm_wr16(srk_name, KTPM_ALG_SHA256); ktpm_sha256(srk_pub, 26u, srk_name + 2);
    ktpm_wr32(evp, TPM_H_SRK);
    rc = ktpm_nv_simple_owner(s, KTPM_CC_EVICT_CONTROL, srk_th, srk_name, evp, 4);
    ktpm_flush_context(srk_th);
    if (rc != 0) { ret = rc; goto out; }

    /* Step 2: GetRandom(32) -> Create(SEED) -> Load -> EvictControl -> TPM_H_SEED */
    u8 gr_p[2]; ktpm_wr16(gr_p, 32u);
    rc = ktpm_cmd_hmac(s, KTPM_CC_GET_RANDOM, NULL, 0, NULL, 0, gr_p, 2, 0, &rp, &rplen);
    if (rc != 0 || rplen < 34u || ktpm_be16(rp) != 32u) { ret = rc < 0 ? rc : AOS_ETPM_FAULT; goto out; }
    ktpm_cpy(raw_seed, rp + 2, 32);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);

    if (ktpm_leaf_build_create_seed(raw_seed, 32, seed_pub, 46, params, sizeof params) != 92) {
        ktpm_zero(raw_seed, 32);
        goto out;
    }
    ktpm_zero(raw_seed, 32);
    rc = ktpm_cmd_hmac(s, KTPM_CC_CREATE, hs2, 1, srk_name, 34, params, 92u, 0, &rp, &rplen);
    ktpm_zero(params, sizeof params);
    if (rc != 0) {
        ret = rc < 0 ? rc : AOS_ETPM_FAULT;
        goto out;
    }
    i64 load_len_i = ktpm_leaf_parse_create_rsp(rp, (i64)rplen, (i64)rplen, (i64)sizeof params);
    if (load_len_i < 0) {
        ret = (load_len_i == -2) ? AOS_ETPM_FAULT : AOS_ETPM_TAMPER;
        goto out;
    }
    u32 load_len = (u32)load_len_i;

    ktpm_cpy(params, rp, load_len);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    rc = ktpm_cmd_hmac(s, KTPM_CC_LOAD, hs2, 1, srk_name, 34, params, load_len, 1, &rp, &rplen);
    ktpm_zero(params, sizeof params);
    if (rc != 0) { ret = rc < 0 ? rc : AOS_ETPM_FAULT; goto out; }
    u32 seed_th = ktpm_be32(g_tpm_rsp_buf + 10);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    ktpm_wr16(seed_name, KTPM_ALG_SHA256); ktpm_sha256(seed_pub, 46u, seed_name + 2);
    ktpm_wr32(evp, TPM_H_SEED);
    rc = ktpm_nv_simple_owner(s, KTPM_CC_EVICT_CONTROL, seed_th, seed_name, evp, 4);
    ktpm_flush_context(seed_th);
    if (rc != 0) { ret = rc; goto out; }

    /* Steps 3..5: CTR_SVN -> FRESH(112 zero) -> MARKER("AOSV21M1", svn_base) + WriteLock (LAST) */
    ktpm_nv_info_t info;
    u8 ctr_b[8], fzero[112], mk_d[16];
    ktpm_zero(fzero, 112);
    if ((rc = ktpm_nv_define(s, TPM_H_CTR_SVN, KTPMA_NV_NT_COUNTER | KTPMA_NV_OWNERREAD | KTPMA_NV_POLICYWRITE, d_inc, 32u, 8u)) != 0 ||
        (rc = ktpm_nv_increment_policy(TPM_H_CTR_SVN)) != 0 ||
        ktpm_nv_read_public(TPM_H_CTR_SVN, &info) != 0 ||
        (rc = ktpm_nv_read(s, TPM_H_CTR_SVN, info.name, 8u, ctr_b)) != 0) { ret = rc ? rc : AOS_ETPM_FAULT; goto out; }
    u64 svn_base = ktpm_be64(ctr_b);
    if ((rc = ktpm_nv_define(s, TPM_H_FRESH, KTPMA_NV_OWNERWRITE | KTPMA_NV_OWNERREAD, NULL, 0u, 112u)) != 0 ||
        ktpm_nv_read_public(TPM_H_FRESH, &info) != 0 ||
        (rc = ktpm_nv_write(s, TPM_H_FRESH, info.name, fzero, 112u)) != 0) { ret = rc ? rc : AOS_ETPM_FAULT; goto out; }
    ktpm_cpy(mk_d, "AOSV21M1", 8); ktpm_wr_le64(mk_d + 8, svn_base);
    if ((rc = ktpm_nv_define(s, TPM_H_MARKER, KTPMA_NV_OWNERWRITE | KTPMA_NV_OWNERREAD | KTPMA_NV_WRITEDEFINE, NULL, 0u, 16u)) != 0 ||
        ktpm_nv_read_public(TPM_H_MARKER, &info) != 0 ||
        (rc = ktpm_nv_write(s, TPM_H_MARKER, info.name, mk_d, 16u)) != 0 ||
        ktpm_nv_read_public(TPM_H_MARKER, &info) != 0 ||
        (rc = ktpm_nv_simple_owner(s, KTPM_CC_NV_WRITELOCK, TPM_H_MARKER, info.name, NULL, 0)) != 0) {
        ret = rc ? rc : AOS_ETPM_FAULT; goto out;
    }
    ret = 0;
out:
    ktpm_zero(raw_seed, sizeof raw_seed);
    ktpm_zero(params, sizeof params);
    ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return ret;
}

/* ---- Total 5-Handle Prefix Lattice Classification (S0..S6) ---- */
i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active,
                     const char **err_tag, const char **err_reason) {
    static const char *const h_reasons[7] = {
        "", "non_prefix", "srk_tmpl", "seed_tmpl", "ctr_tmpl", "fresh_tmpl", "marker_tmpl"
    };
    *err_tag = "ERR_TPM_FAULT";
    *err_reason = "tpm_init";
    if (ktpm_startup_clear() != 0) { *err_reason = "startup"; return AOS_ETPM_FAULT; }
    ktpm_sess_t hs;
    if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) { *err_reason = "start_session"; return AOS_ETPM_FAULT; }

    u8 pp[192];
    ktpm_leaf_policies_and_pubs(pp, sizeof pp, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);

    u8 srk_pub[256], seed_pub[256], srk_name[34], seed_name[34];
    u32 srk_len = 0, seed_len = 0;
    ktpm_nv_info_t ctr_i, fresh_i, mk_i;
    i64 r_srk = ktpm_read_public_obj(TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name);
    i64 r_seed = ktpm_read_public_obj(TPM_H_SEED, seed_pub, sizeof seed_pub, &seed_len, seed_name);
    i64 r_ctr = ktpm_nv_read_public(TPM_H_CTR_SVN, &ctr_i);
    i64 r_fresh = ktpm_nv_read_public(TPM_H_FRESH, &fresh_i);
    i64 r_mk = ktpm_nv_read_public(TPM_H_MARKER, &mk_i);
    if (r_srk < 0 || r_seed < 0 || r_ctr < 0 || r_fresh < 0 || r_mk < 0) {
        ktpm_flush_context(hs.handle); *err_reason = "probe_fault"; return AOS_ETPM_FAULT;
    }

    int p0 = (r_srk == 0), p1 = (r_seed == 0), p2 = (r_ctr == 0), p3 = (r_fresh == 0), p4 = (r_mk == 0);
    u32 mask = (u32)((p0 ? 1 : 0) | (p1 ? 2 : 0) | (p2 ? 4 : 0) | (p3 ? 8 : 0) | (p4 ? 16 : 0));
    u8 vin[248];
    ktpm_zero(vin, sizeof vin);
    ktpm_wr_le32(vin + 0, mask);
    ktpm_wr_le32(vin + 4, srk_len); ktpm_wr_le32(vin + 8, seed_len);
    ktpm_wr_le32(vin + 12, ctr_i.attrs); ktpm_wr_le32(vin + 16, ctr_i.data_size); ktpm_wr_le32(vin + 20, ctr_i.policy_len);
    ktpm_wr_le32(vin + 24, fresh_i.attrs); ktpm_wr_le32(vin + 28, fresh_i.data_size);
    ktpm_wr_le32(vin + 32, mk_i.attrs); ktpm_wr_le32(vin + 36, mk_i.data_size);
    ktpm_cpy(vin + 40, pp + 64, 26);
    if (p0 && srk_len == 26u) ktpm_cpy(vin + 66, srk_pub, 26);
    ktpm_cpy(vin + 92, pp + 128, 46);
    if (p1 && seed_len == 46u) ktpm_cpy(vin + 138, seed_pub, 46);
    ktpm_cpy(vin + 184, pp + 32, 32);
    ktpm_cpy(vin + 216, ctr_i.policy, 32);
    i64 hv = ktpm_leaf_validate_stage1_handles(vin, sizeof vin);
    if (hv != 0) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = (hv >= 1 && hv <= 6) ? h_reasons[hv] : "non_prefix";
        return AOS_ETPM_TAMPER;
    }

    int need_cleanup = 0, need_provision = 0;
    u64 svn_base = 0, nv_counter = 0;
    i64 cls = ktpm_leaf_stage1_classify((i64)mask, (i64)ctr_i.attrs, (i64)fresh_i.attrs, (i64)mk_i.attrs);
    if (cls < 0) {
        static const char *const cls_r[3] = {"s4_ctr_unwritten", "s5_unwritten", "s6_marker_unwritten"};
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = cls_r[(-cls - 1) < 3 ? (-cls - 1) : 0];
        return AOS_ETPM_TAMPER;
    }
    if (cls == 1) {
        need_provision = 1;
    } else if (cls == 2) {
        need_cleanup = need_provision = 1;
    } else if (cls == 3) {
        u8 fbuf[112];
        i64 rc = ktpm_nv_read(&hs, TPM_H_FRESH, fresh_i.name, 112u, fbuf);
        if (rc != 0 || !ktpm_is_all_zero(fbuf, 112)) {
            ktpm_flush_context(hs.handle);
            *err_tag = (rc != 0 && rc != AOS_ETPM_TAMPER) ? "ERR_TPM_FAULT" : "ERR_TPM_TAMPERED";
            *err_reason = rc != 0 ? "s4_fresh_read" : "s4_fresh_noninit";
            return rc != 0 ? rc : AOS_ETPM_TAMPER;
        }
        need_cleanup = need_provision = 1;
    } else {
        u8 ctr_b[8], mkb[16];
        i64 rc = ktpm_nv_read(&hs, TPM_H_CTR_SVN, ctr_i.name, 8u, ctr_b);
        if (rc != 0) {
            ktpm_flush_context(hs.handle);
            *err_tag = (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT";
            *err_reason = "ctr_read";
            return rc;
        }
        nv_counter = ktpm_be64(ctr_b);
        if (cls == 4) {
            u8 fbuf[112];
            if (ktpm_nv_read(&hs, TPM_H_FRESH, fresh_i.name, 112u, fbuf) != 0 || !ktpm_is_all_zero(fbuf, 112)) {
                ktpm_flush_context(hs.handle);
                *err_tag = "ERR_TPM_TAMPERED";
                *err_reason = "s5_fresh_noninit";
                return AOS_ETPM_TAMPER;
            }
            if ((mk_i.attrs & KTPMA_NV_WRITTEN) &&
                (ktpm_nv_read(&hs, TPM_H_MARKER, mk_i.name, 16u, mkb) != 0 ||
                 ktpm_leaf_check_marker(mkb, sizeof mkb, (i64)nv_counter, 0) < 0)) {
                ktpm_flush_context(hs.handle);
                *err_tag = "ERR_TPM_TAMPERED";
                *err_reason = "s5_marker_mismatch";
                return AOS_ETPM_TAMPER;
            }
            need_cleanup = need_provision = 1;
        } else {
            if ((rc = ktpm_nv_read(&hs, TPM_H_MARKER, mk_i.name, 16u, mkb)) != 0) {
                ktpm_flush_context(hs.handle);
                *err_tag = (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT";
                *err_reason = "s6_marker_read";
                return rc;
            }
            i64 sb_i = ktpm_leaf_check_marker(mkb, sizeof mkb, (i64)nv_counter, 1);
            if (sb_i < 0) {
                ktpm_flush_context(hs.handle);
                *err_tag = "ERR_TPM_TAMPERED";
                *err_reason = "s6_marker_invalid";
                return AOS_ETPM_TAMPER;
            }
            svn_base = (u64)sb_i;
        }
    }

    if (need_cleanup) {
        u8 evp[4];
        if (p4 && ktpm_nv_simple_owner(&hs, KTPM_CC_NV_UNDEFINE_SPACE, TPM_H_MARKER, mk_i.name, NULL, 0) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_marker"; return AOS_ETPM_FAULT;
        }
        if (p3 && ktpm_nv_simple_owner(&hs, KTPM_CC_NV_UNDEFINE_SPACE, TPM_H_FRESH, fresh_i.name, NULL, 0) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_fresh"; return AOS_ETPM_FAULT;
        }
        if (p2 && ktpm_nv_simple_owner(&hs, KTPM_CC_NV_UNDEFINE_SPACE, TPM_H_CTR_SVN, ctr_i.name, NULL, 0) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_ctr"; return AOS_ETPM_FAULT;
        }
        ktpm_wr32(evp, TPM_H_SEED);
        if (p1 && ktpm_nv_simple_owner(&hs, KTPM_CC_EVICT_CONTROL, TPM_H_SEED, seed_name, evp, 4) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_seed"; return AOS_ETPM_FAULT;
        }
        ktpm_wr32(evp, TPM_H_SRK);
        if (p0 && ktpm_nv_simple_owner(&hs, KTPM_CC_EVICT_CONTROL, TPM_H_SRK, srk_name, evp, 4) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_srk"; return AOS_ETPM_FAULT;
        }
    }

    if (need_provision) {
        i64 rc = ktpm_provision_s0_to_s6(&hs, pp);
        if (rc != 0) {
            ktpm_flush_context(hs.handle);
            *err_tag = (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT";
            *err_reason = "provision"; return rc;
        }
        u8 ctr_b[8], mkb[16];
        if (ktpm_nv_read_public(TPM_H_CTR_SVN, &ctr_i) != 0 || ktpm_nv_read_public(TPM_H_MARKER, &mk_i) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "post_prov_probe"; return AOS_ETPM_FAULT;
        }
        if (ktpm_nv_read(&hs, TPM_H_CTR_SVN, ctr_i.name, 8u, ctr_b) != 0 ||
            ktpm_nv_read(&hs, TPM_H_MARKER, mk_i.name, 16u, mkb) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "post_prov_read"; return AOS_ETPM_FAULT;
        }
        nv_counter = ktpm_be64(ctr_b);
        i64 sb_i = ktpm_leaf_check_marker(mkb, sizeof mkb, (i64)nv_counter, 1);
        if (sb_i < 0) {
            ktpm_flush_context(hs.handle); *err_tag = "ERR_TPM_TAMPERED"; *err_reason = "post_prov_marker_invalid"; return AOS_ETPM_TAMPER;
        }
        svn_base = (u64)sb_i;
    }

    g_tpm_svn_base = svn_base;
    g_tpm_effective_svn = nv_counter - svn_base;
    if (rel_svn < g_tpm_effective_svn) {
        ktpm_flush_context(hs.handle); *err_tag = "ERR_ROLLBACK"; *err_reason = "svn_below_tpm"; return AOS_EAOSK_STALE;
    }

    u8 raw_seed[32];
    i64 rc = ktpm_unseal_seed_impl(raw_seed);
    if (rc != 0) {
        ktpm_zero(raw_seed, 32); ktpm_flush_context(hs.handle); *err_reason = "unseal_seed"; return rc;
    }
    ktpm_hkdf_sha256(raw_seed, 32, "bpk-kdf-dom-dsk", g_tpm_cdi_auth);
    ktpm_hkdf_sha256(raw_seed, 32, "bpk-kdf-dom-kek-root", g_tpm_kek_root);
    ktpm_zero(raw_seed, 32);

    u8 p12[64], p13[64], p12_val[32], p13_val[32];
    p12[0] = 0u;
    ktpm_leaf_pcr_expected(aosu1_hash, 32, p12, sizeof p12, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    p13[0] = pq_active ? 2u : 1u;
    ktpm_leaf_pcr_expected(aosu1_hash, 32, p13, sizeof p13, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    if (ktpm_pcr_extend(&hs, 12u, p12) != 0) {
        ktpm_zero(g_tpm_cdi_auth, 32); ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle); *err_reason = "pcr12_close"; return AOS_ETPM_FAULT;
    }
    if (ktpm_pcr_extend(&hs, 13u, p13) != 0 || ktpm_pcr_read_range(&hs, 12u, 13u, p12_val, p13_val) != 0) {
        ktpm_zero(g_tpm_cdi_auth, 32); ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle); *err_reason = "pcr13_measure"; return AOS_ETPM_FAULT;
    }
    if (ktpm_is_all_zero(p12_val, 32) || !ktpm_ct_eq(p12_val, p12 + 32, 32)) {
        ktpm_zero(g_tpm_cdi_auth, 32); ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle); *err_reason = "pcr12_close"; return AOS_ETPM_FAULT;
    }
    g_tpm_pcr12_closed = 1;
    if (!ktpm_ct_eq(p13_val, p13 + 32, 32)) {
        ktpm_zero(g_tpm_cdi_auth, 32); ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle); *err_reason = "pcr13_measure"; return AOS_ETPM_FAULT;
    }

    if (!need_provision && p3 && (fresh_i.attrs & KTPMA_NV_WRITTEN) && fresh_i.data_size == 112u) {
        ktpm_cpy(g_tpm_fresh_name, fresh_i.name, 34u);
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
static void ktpm_test_halt(int ok, const char *name) {
    print(ok ? "V21_W1_TEST_PASS " : "V21_W1_TEST_FAIL ");
    print(name); print("\n");
    __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
    for (;;) __asm__ volatile("hlt");
}

void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn) {
    (void)rel_svn;
    if (test_mode == 201) {
        if (ktpm_startup_clear() != 0) ktpm_test_halt(0, "spike_startup");
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "spike_prep");
        u8 cmd[64];
        ktpm_leaf_build_cmd(cmd, sizeof cmd, 6, 32, 0, 0);
        for (u32 i = 0; i < 3u; i++) ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + i * 4u, ktpm_le32(cmd + i * 4u));
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        u64 spins = 0;
        while ((ktpm_rd32(TPM_CRB_CTRL_START_0) & 1u) != 0u) { spins++; __asm__ volatile("pause"); }
        (void)ktpm_rd32(TPM_CRB_DATA_BUFFER_0);
        if (ktpm_go_idle_quiesce() != 0) ktpm_test_halt(0, "spike_goidle");
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 2u) == 0u || ktpm_rd32(TPM_CRB_DATA_BUFFER_0) != 0u)
            ktpm_test_halt(0, "spike_scrub");
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "spike_prep2");
        for (u32 i = 0; i < 3u; i++) ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + i * 4u, ktpm_le32(cmd + i * 4u));
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        u64 t_spin = clock_ns();
        while (clock_ns() - t_spin < 15000000ull) __asm__ volatile("pause");
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "spike_m1_overlap_start");
        ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 2u);
        ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_REQ_0) & 1u) != 0u) ktpm_test_halt(0, "spike_m1_premature_ready");
        u64 t_m1 = clock_ns();
        while ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 2u) == 0u) {
            if (clock_ns() - t_m1 > 500000000ull) ktpm_test_halt(0, "spike_m1_idle_timeout");
            __asm__ volatile("pause");
        }
        if (ktpm_rd32(TPM_CRB_DATA_BUFFER_0) != 0u) ktpm_test_halt(0, "spike_m1_scrub");
        print("V21_SPIKE"); kv("spins", spins); print("\n");
        ktpm_test_halt(1, "neg10a_spike");
    } else if (test_mode == 202) {
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_noloc");
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep");
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0, 0x00000180u);
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + 4u, 0x00000800u);
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_short");
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep2");
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0, 0x00000180u);
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + 4u, 0x00000010u);
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_long");
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep3");
        (void)*(volatile u8 *)(u64)(G_TPM_CRB_MMIO + TPM_LOC_STATE_0);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_8bit");
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep4");
        u32 tmp_misalign = 0u;
        __asm__ volatile("movl (%1), %0" : "=r"(tmp_misalign) : "r"((u64)(G_TPM_CRB_MMIO + 1u)) : "memory");
        (void)tmp_misalign;
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_misalign");
        ktpm_test_halt(1, "neg10a_crb");
    } else if (test_mode == 206) {
        u32 rlen = 0;
        i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 0, KTPM_SU_STATE, 0, 0);
        if (ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0 ||
            ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_INITIALIZE)
            ktpm_test_halt(0, "w26_su_state_reject");
        if (ktpm_startup_clear() != 0) ktpm_test_halt(0, "w26_startup");
        ktpm_sess_t hs, ps;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "w26_hmac_sess");
        if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) ktpm_test_halt(0, "w26_pol_sess");
        u8 gc_p[12], gr_p[2];
        ktpm_wr32(gc_p, 1u); ktpm_wr32(gc_p + 4, 0x81000000u); ktpm_wr32(gc_p + 8, 8u);
        if (ktpm_cmd_hmac(&hs, KTPM_CC_GET_CAPABILITY, NULL, 0, NULL, 0, gc_p, 12, 0, NULL, NULL) != 0)
            ktpm_test_halt(0, "w26_getcap");
        ktpm_wr16(gr_p, 16u);
        if (ktpm_cmd_hmac(&hs, KTPM_CC_GET_RANDOM, NULL, 0, NULL, 0, gr_p, 2, 0, NULL, NULL) != 0)
            ktpm_test_halt(0, "w26_getrand");
        ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf); ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, KTPM_CC_POLICY_AUTHVALUE, ps.handle, 0);
        if (ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != 0)
            ktpm_test_halt(0, "w26_polauth");
        cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 1, KTPM_CC_POLICY_GET_DIGEST, ps.handle, 0);
        if (ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != 0)
            ktpm_test_halt(0, "w26_poldig");
        ktpm_flush_context(ps.handle); ktpm_flush_context(hs.handle);
        ktpm_test_halt(1, "neg10a_wire26");
    } else if (test_mode == 203) {
        ktpm_sess_t hs;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "pcr12_sess");
        u8 p12_before[32], p12_after[32];
        if (ktpm_pcr_read_range(&hs, 12u, 12u, p12_before, NULL) != 0 || ktpm_is_all_zero(p12_before, 32)) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "pcr12_zero");
        }
        u32 rlen = 0;
        for (u32 su = 0; su < 2u; su++) {
            i64 cl = ktpm_leaf_build_cmd(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf, 0, su ? KTPM_SU_STATE : KTPM_SU_CLEAR, 0, 0);
            if (ktpm_transact(g_tpm_cmd_buf, (u32)cl, g_tpm_rsp_buf, &rlen) != 0 ||
                ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_INITIALIZE) {
                ktpm_flush_context(hs.handle);
                ktpm_test_halt(0, su ? "pcr12_dup_startup_state" : "pcr12_dup_startup_clear");
            }
        }
        if (ktpm_pcr_read_range(&hs, 12u, 12u, p12_after, NULL) != 0 || ktpm_is_all_zero(p12_after, 32) ||
            !ktpm_ct_eq(p12_before, p12_after, 32)) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "pcr12_wiped");
        }
        ktpm_flush_context(hs.handle);
        if (!g_tpm_pcr12_closed || ktpm_try_unseal_post_stage1() != AOS_EKEY_SEALED)
            ktpm_test_halt(0, "pcr12_unseal_not_rejected");
        if (!ktpm_is_all_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf) ||
            !ktpm_is_all_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf))
            ktpm_test_halt(0, "pcr12_buf_not_scrubbed");
        ktpm_test_halt(1, "neg10a_pcr12");
    } else if (test_mode == 204) {
        ktpm_sess_t hs;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "pcr13_sess");
        u8 p13_val[32], p12_val[32], p13[64];
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
        p13[0] = 2u;
#else
        p13[0] = 1u;
#endif
        ktpm_leaf_pcr_expected(aosu1_hash, 32, p13, sizeof p13, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
        if (ktpm_pcr_read_range(&hs, 12u, 13u, p12_val, p13_val) != 0 ||
            !ktpm_ct_eq(p13_val, p13 + 32, 32) || ktpm_ct_eq(p13_val, p12_val, 32)) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "pcr13_mismatch");
        }
        ktpm_flush_context(hs.handle);
        ktpm_test_halt(1, "neg10a_pcr13");
    } else if (test_mode == 205) {
        ktpm_nv_info_t mk_i, ctr_i, fr_i;
        if (ktpm_nv_read_public(TPM_H_MARKER, &mk_i) != 0 || ktpm_nv_read_public(TPM_H_CTR_SVN, &ctr_i) != 0 ||
            ktpm_nv_read_public(TPM_H_FRESH, &fr_i) != 0) ktpm_test_halt(0, "lattice_readpub");
        if (!(mk_i.attrs & KTPMA_NV_WRITELOCKED) || mk_i.data_size != 16u ||
            !(ctr_i.attrs & KTPMA_NV_NT_COUNTER) || ctr_i.data_size != 8u || fr_i.data_size != 112u)
            ktpm_test_halt(0, "lattice_attrs");
        ktpm_sess_t hs;
        u8 z16[16], srk_pub[256], srk_name[34], evp[4];
        ktpm_zero(z16, 16);
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "lattice_sess");
        if (ktpm_nv_write(&hs, TPM_H_MARKER, mk_i.name, z16, 16u) == 0) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "lattice_marker_writable");
        }
        ktpm_flush_context(hs.handle);
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "lattice_sess2");
        if (ktpm_nv_write(&hs, TPM_H_CTR_SVN, ctr_i.name, z16, 8u) == 0) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "lattice_ctr_writable");
        }
        ktpm_flush_context(hs.handle);
        u32 srk_len = 0;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "lattice_sess3");
        if (ktpm_read_public_obj(TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name) != 0) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "lattice_srk_read");
        }
        ktpm_wr32(evp, TPM_H_SEED);
        if (ktpm_nv_simple_owner(&hs, KTPM_CC_EVICT_CONTROL, TPM_H_SRK, srk_name, evp, 4) == 0 ||
            g_tpm_last_rc != KTPM_RC_HANDLE) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "lattice_evict_mismatch");
        }
        if (ktpm_read_public_obj(TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name) != 0) {
            ktpm_flush_context(hs.handle); ktpm_test_halt(0, "lattice_srk_evicted");
        }
        ktpm_flush_context(hs.handle);
        ktpm_test_halt(1, "neg10a_lattice");
    }
}
#endif

/* --- Public helpers for Ring-0 KeystoreCap broker (kkeystore.c) --- */
int g_tpm_pcr12_closed = 0;
u64 g_tpm_nv_write_count = 0;

void ktpm_sha256_pub(const void *data, u64 n, u8 out[32]) { ktpm_sha256(data, n, out); }
void ktpm_hkdf_sha256_pub(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) {
    ktpm_hkdf_sha256(ikm, ikm_len, domain, out);
}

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
    ktpm_wr_le64(g_tpm_fresh_sess.nonce_caller, g_tpm_fresh_seq);
    return 0;
}

static int ktpm_is_transient_sess_loss(void) {
    return !g_tpm_last_timed_out && !g_tpm_frozen &&
           (g_tpm_last_rc == KTPM_RC_REFERENCE_H0 || g_tpm_last_rc == KTPM_RC_HANDLE ||
            g_tpm_last_rc == KTPM_RC_HANDLE_1);
}

i64 ktpm_fresh_read(u8 out112[112]) {
    for (int attempt = 0; attempt < 2; attempt++) {
        i64 rc = ktpm_fresh_ensure_ready();
        if (rc != 0) return rc;
        rc = ktpm_nv_read(&g_tpm_fresh_sess, TPM_H_FRESH, g_tpm_fresh_name, 112u, out112);
        if (rc == 0) {
            if (g_tpm_fresh_sess.handle == 0u) g_tpm_fresh_sess_open = 0;
            return 0;
        }
        int retry = (attempt == 0) && ktpm_is_transient_sess_loss();
        ktpm_fresh_invalidate_sess(g_tpm_last_timed_out || retry);
        if (!retry) return rc;
    }
    return AOS_ETPM_FAULT;
}

i64 ktpm_fresh_write_settled(const u8 pre_anchor[112], const u8 post_anchor[112], int *settled_post_out) {
    if (settled_post_out) *settled_post_out = 0;
    for (int attempt = 0; attempt < 2; attempt++) {
        i64 rc = ktpm_fresh_ensure_ready();
        if (rc != 0) return rc;
        rc = ktpm_nv_write(&g_tpm_fresh_sess, TPM_H_FRESH, g_tpm_fresh_name, post_anchor, 112u);
        if (rc == 0) {
            if (g_tpm_fresh_sess.handle == 0u) g_tpm_fresh_sess_open = 0;
            g_tpm_nv_write_count++;
            if (settled_post_out) *settled_post_out = 1;
            return 0;
        }
        if (attempt == 0 && ktpm_is_transient_sess_loss()) { ktpm_fresh_invalidate_sess(1); continue; }
        int was_to = g_tpm_last_timed_out;
        ktpm_fresh_invalidate_sess(was_to);
        if (was_to && !g_tpm_frozen && pre_anchor && post_anchor) {
            u8 rb[112];
            if (ktpm_fresh_read(rb) == 0) {
                if (ktpm_ct_eq(rb, post_anchor, 112)) {
                    g_tpm_nv_write_count++;
                    if (settled_post_out) *settled_post_out = 1;
                    return 0;
                }
                if (ktpm_ct_eq(rb, pre_anchor, 112)) return AOS_ETPM_FAULT;
                g_tpm_frozen = 1;
                return AOS_ETPM_TAMPER;
            }
            g_tpm_frozen = 1;
            return AOS_ETPM_FAULT;
        }
        return rc;
    }
    return AOS_ETPM_FAULT;
}

i64 ktpm_fresh_write(const u8 in112[112]) { return ktpm_fresh_write_settled(NULL, in112, NULL); }

i64 ktpm_ctr_svn_increment(void) {
    i64 rc = ktpm_nv_increment_policy(TPM_H_CTR_SVN);
    if (rc == 0) g_tpm_nv_write_count++;
    return rc;
}

i64 ktpm_try_unseal_post_stage1(void) { return ktpm_unseal_seed_impl(NULL); }
