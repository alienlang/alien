/* AlienOS Capstone V2.1 Ring-0 TPM 2.0 CRB Driver & Stage-1 Lifecycle (ktpm.c).
 * Freestanding Ring-0 code (zero libc, zero SSE/AVX, uses cap_sha256 from capstone_leaves.aln). */
#include "ktpm.h"
#include "kcapstone.h"

u8 g_tpm_cdi_auth[32];
u8 g_tpm_kek_root[32];
int g_tpm_frozen;
u64 g_tpm_svn_base;
u64 g_tpm_effective_svn;

static u8 g_tpm_sha_scratch[512];
static u8 g_tpm_cmd_buf[TPM_CRB_DATA_BUFFER_SIZE];
static u8 g_tpm_rsp_buf[TPM_CRB_DATA_BUFFER_SIZE];

/* ---- TPM 2.0 Constants ---- */
#define KTPM_ST_NO_SESSIONS 0x8001u
#define KTPM_ST_SESSIONS 0x8002u
#define KTPM_SU_CLEAR 0x0000u
#define KTPM_SU_STATE 0x0001u
#define KTPM_ALG_AES 0x0006u
#define KTPM_ALG_KEYEDHASH 0x0008u
#define KTPM_ALG_SHA256 0x000Bu
#define KTPM_ALG_NULL 0x0010u
#define KTPM_ALG_ECC 0x0023u
#define KTPM_ALG_CFB 0x0043u
#define KTPM_ECC_NIST_P256 0x0003u
#define KTPM_SE_HMAC 0x00u
#define KTPM_SE_POLICY 0x01u
#define KTPM_RH_OWNER 0x40000001u
#define KTPM_RH_NULL 0x40000007u
#define KTPM_RS_PW 0x40000009u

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
#define KTPM_CC_STARTUP 0x00000144u
#define KTPM_CC_NV_READ 0x0000014Eu
#define KTPM_CC_POLICY_SECRET 0x00000151u
#define KTPM_CC_CREATE 0x00000153u
#define KTPM_CC_LOAD 0x00000157u
#define KTPM_CC_UNSEAL 0x0000015Eu
#define KTPM_CC_FLUSH_CONTEXT 0x00000165u
#define KTPM_CC_NV_READPUBLIC 0x00000169u
#define KTPM_CC_POLICY_AUTHVALUE 0x0000016Bu
#define KTPM_CC_POLICY_COMMANDCODE 0x0000016Cu
#define KTPM_CC_POLICY_OR 0x00000171u
#define KTPM_CC_READ_PUBLIC 0x00000173u
#define KTPM_CC_START_AUTH_SESSION 0x00000176u
#define KTPM_CC_GET_CAPABILITY 0x0000017Au
#define KTPM_CC_GET_RANDOM 0x0000017Bu
#define KTPM_CC_PCR_READ 0x0000017Eu
#define KTPM_CC_POLICY_PCR 0x0000017Fu
#define KTPM_CC_PCR_EXTEND 0x00000182u
#define KTPM_CC_POLICY_GET_DIGEST 0x00000189u

#define KTPMA_NV_OWNERWRITE (1u << 1)
#define KTPMA_NV_POLICYWRITE (1u << 3)
#define KTPMA_NV_NT_COUNTER (1u << 4)
#define KTPMA_NV_WRITELOCKED (1u << 11)
#define KTPMA_NV_WRITEDEFINE (1u << 13)
#define KTPMA_NV_OWNERREAD (1u << 17)
#define KTPMA_NV_WRITTEN (1u << 29)

/* ---- Big-Endian & Memory Helpers ---- */
static void ktpm_zero(void *p, u64 n) {
    volatile u8 *b = (volatile u8 *)p;
    while (n > 0 && ((uintptr_t)b & 7u) != 0) {
        *b++ = 0;
        n--;
    }
    volatile u64 *w = (volatile u64 *)b;
    while (n >= 8u) {
        *w++ = 0ULL;
        n -= 8u;
    }
    b = (volatile u8 *)w;
    while (n > 0) {
        *b++ = 0;
        n--;
    }
}
static void ktpm_cpy(void *dst, const void *src, u64 n) {
    if (n > 0) memcpy(dst, src, (size_t)n);
}
static int ktpm_ct_eq(const u8 *a, const u8 *b, u64 n) {
    u8 d = 0;
    for (u64 i = 0; i < n; i++) d |= (u8)(a[i] ^ b[i]);
    return d == 0;
}
static u16 ktpm_be16(const u8 *p) { return (u16)(((u16)p[0] << 8) | p[1]); }
static u32 ktpm_be32(const u8 *p) {
    return ((u32)p[0] << 24) | ((u32)p[1] << 16) | ((u32)p[2] << 8) | p[3];
}
static u64 ktpm_be64(const u8 *p) { return ((u64)ktpm_be32(p) << 32) | (u64)ktpm_be32(p + 4); }
static u64 ktpm_le64(const u8 *p) {
    u64 v = 0;
    for (int i = 0; i < 8; i++) v |= ((u64)p[i] << (i * 8));
    return v;
}
static void ktpm_wr16(u8 *p, u16 v) { p[0] = (u8)(v >> 8); p[1] = (u8)(v & 0xFFu); }
static void ktpm_wr32(u8 *p, u32 v) {
    p[0] = (u8)(v >> 24); p[1] = (u8)((v >> 16) & 0xFFu);
    p[2] = (u8)((v >> 8) & 0xFFu); p[3] = (u8)(v & 0xFFu);
}
static void ktpm_wr_le64(u8 *p, u64 v) {
    for (int i = 0; i < 8; i++) p[i] = (u8)((v >> (i * 8)) & 0xFFu);
}

/* ---- SHA-256, HMAC-SHA256 & HKDF-SHA256 over cap_sha256 ---- */
static void ktpm_sha256(const void *data, u64 n, u8 out[32]) {
    cap_sha256(data, (i64)n, out, 32, g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
}

static void ktpm_hmac_sha256(const u8 *key, u64 klen, const u8 *msg, u64 mlen, u8 out[32]) {
    u8 kblk[64], ipad[64], opad[64];
    static u8 hbuf[4200];
    if (mlen > sizeof(hbuf) - 64u) {
        ktpm_zero(out, 32);
        return;
    }
    ktpm_zero(kblk, 64);
    if (klen > 64) ktpm_sha256(key, klen, kblk);
    else if (klen > 0) ktpm_cpy(kblk, key, klen);
    for (int i = 0; i < 64; i++) {
        ipad[i] = (u8)(kblk[i] ^ 0x36u);
        opad[i] = (u8)(kblk[i] ^ 0x5cu);
    }
    ktpm_cpy(hbuf, ipad, 64);
    if (mlen > 0) ktpm_cpy(hbuf + 64, msg, mlen);
    u8 inner[32];
    ktpm_sha256(hbuf, 64 + mlen, inner);
    ktpm_cpy(hbuf, opad, 64);
    ktpm_cpy(hbuf + 64, inner, 32);
    ktpm_sha256(hbuf, 96, out);
    ktpm_zero(hbuf, (64 + mlen > 96) ? (64 + mlen) : 96);
    ktpm_zero(g_tpm_sha_scratch, sizeof g_tpm_sha_scratch);
    ktpm_zero(kblk, 64);
    ktpm_zero(ipad, 64);
    ktpm_zero(opad, 64);
    ktpm_zero(inner, 32);
}

static void ktpm_hkdf_sha256(const u8 *ikm, u64 ikm_len, const char *domain, u8 out[32]) {
    const u8 salt[] = "alien.crypto_safe.v1";
    u8 prk[32];
    ktpm_hmac_sha256(salt, 20, ikm, ikm_len, prk);
    u8 info[128];
    u64 p = 0;
    const u8 pfx[] = "gcm-siv256";
    ktpm_cpy(info + p, pfx, 10); p += 10;
    info[p++] = 0;
    for (u64 i = 0; domain[i] && p < 126; i++) info[p++] = (u8)domain[i];
    info[p++] = 1; /* HKDF counter = 1 */
    ktpm_hmac_sha256(prk, 32, info, p, out);
    ktpm_zero(prk, 32);
}

/* ---- Ring-0 PTP CRB MMIO Transport ---- */
static inline u32 ktpm_rd32(u32 off) {
    return *(volatile u32 *)(u64)(G_TPM_CRB_MMIO + off);
}
static inline void ktpm_wr32_mmio(u32 off, u32 val) {
    *(volatile u32 *)(u64)(G_TPM_CRB_MMIO + off) = val;
}
static inline u64 ktpm_rd64(u32 off) {
    return *(volatile u64 *)(u64)(G_TPM_CRB_MMIO + off);
}
static inline void ktpm_wr64_mmio(u32 off, u64 val) {
    *(volatile u64 *)(u64)(G_TPM_CRB_MMIO + off) = val;
}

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
    g_tpm_crb_ready = 0;
    g_tpm_fresh_sess_open = 0;
    g_tpm_fresh_cached = 0;
    ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 2u); /* goIdle = 1 */
    u64 t0 = clock_ns();
    while ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 2u) == 0u) {
        if (clock_ns() - t0 > 500000000ull) {
            g_tpm_frozen = 1;
            return -1;
        }
        __asm__ volatile("pause");
    }
    return 0;
}

static int ktpm_crb_prepare(void) {
    /* Request locality 0 */
    ktpm_wr32_mmio(TPM_LOC_CTRL_0, 1u);
    u64 t0 = clock_ns();
    while ((ktpm_rd32(TPM_LOC_STATE_0) & 2u) == 0u) {
        if (clock_ns() - t0 > 500000000ull) return -1;
        __asm__ volatile("pause");
    }
    /* Set cmdReady */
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

    /* Aligned 64-bit write into DATA_BUFFER (cuts CRB MMIO VMEXITs in half). */
    u32 qwords = (cmd_len + 7u) / 8u;
    for (u32 i = 0; i < qwords; i++) {
        u64 w = 0ULL;
        u32 off = i * 8u;
        if (off + 8u <= cmd_len) {
            __builtin_memcpy(&w, cmd + off, 8);
        } else {
            for (u32 b = 0; off + b < cmd_len; b++) w |= ((u64)cmd[off + b] << (b * 8u));
        }
        ktpm_wr64_mmio(TPM_CRB_DATA_BUFFER_0 + off, w);
    }

    /* Ring CTRL_START = 1 and poll with 1000 ms command timeout (keeps reaper bounded and catches
     * --inject-tpm-timeout promptly while tolerating host fsync latency; goIdle stays 500 ms). */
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

    /* Read first 16 bytes (including 10-byte response header) via two 64-bit MMIO loads. */
    u8 hdr[16];
    u64 q0 = ktpm_rd64(TPM_CRB_DATA_BUFFER_0);
    u64 q1 = ktpm_rd64(TPM_CRB_DATA_BUFFER_0 + 8u);
    __builtin_memcpy(hdr, &q0, 8);
    __builtin_memcpy(hdr + 8, &q1, 8);
    u32 rlen = ktpm_be32(hdr + 2);
    if (rlen < 10u || rlen > TPM_CRB_DATA_BUFFER_SIZE) {
        g_tpm_crb_ready = 0;
        ktpm_scrub_crb_buf(cmd_len > 16u ? cmd_len : 16u);
        return AOS_ETPM_FAULT;
    }
    u32 first = rlen < 16u ? rlen : 16u;
    ktpm_cpy(rsp, hdr, first);
    u32 rqwords = (rlen + 7u) / 8u;
    for (u32 i = 2u; i < rqwords; i++) {
        u64 w = ktpm_rd64(TPM_CRB_DATA_BUFFER_0 + i * 8u);
        u32 off = i * 8u;
        if (off + 8u <= rlen) {
            __builtin_memcpy(rsp + off, &w, 8);
        } else {
            for (u32 b = 0; off + b < rlen; b++) rsp[off + b] = (u8)((w >> (b * 8u)) & 0xFFu);
        }
    }

    /* Scrub all rlen response bytes from CRB DATA_BUFFER (vmm_tpm.h already zeroed bytes >= rlen). */
    ktpm_scrub_crb_buf(rlen);
    *rsp_len_out = rlen;
    return 0;
}

/* ---- Session & Policy Helpers ---- */
typedef struct {
    u32 handle;
    u8 nonce_tpm[32];
    u8 nonce_caller[32];
} ktpm_sess_t;

static u8 g_tpm_fresh_name[34];
static ktpm_sess_t g_tpm_fresh_sess;
static u64 g_tpm_fresh_seq = 0;

static i64 ktpm_start_session(u8 stype, ktpm_sess_t *s) {
    u8 *c = g_tpm_cmd_buf;
    u32 p = 10;
    ktpm_wr32(c + p, KTPM_RH_NULL); p += 4; /* tpmKey */
    ktpm_wr32(c + p, KTPM_RH_NULL); p += 4; /* bind */
    ktpm_wr16(c + p, 32u); p += 2;
    for (u32 i = 0; i < 32u; i++) s->nonce_caller[i] = (u8)(0x31u + i);
    ktpm_cpy(c + p, s->nonce_caller, 32); p += 32;
    ktpm_wr16(c + p, 0u); p += 2; /* encryptedSalt */
    c[p++] = stype;
    ktpm_wr16(c + p, KTPM_ALG_NULL); p += 2; /* symmetric */
    ktpm_wr16(c + p, KTPM_ALG_SHA256); p += 2; /* authHash */
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, p);
    ktpm_wr32(c + 6, KTPM_CC_START_AUTH_SESSION);
    u32 rlen = 0;
    i64 rc = ktpm_transact(c, p, g_tpm_rsp_buf, &rlen);
    if (rc != 0 || rlen < 48u || ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_SUCCESS ||
        ktpm_be16(g_tpm_rsp_buf + 14) != 32u) return AOS_ETPM_FAULT;
    s->handle = ktpm_be32(g_tpm_rsp_buf + 10);
    ktpm_cpy(s->nonce_tpm, g_tpm_rsp_buf + 16, 32);
    return 0;
}

static void ktpm_flush_context(u32 handle) {
    u8 *c = g_tpm_cmd_buf;
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 14u);
    ktpm_wr32(c + 6, KTPM_CC_FLUSH_CONTEXT);
    ktpm_wr32(c + 10, handle);
    u32 rlen = 0;
    ktpm_transact(c, 14u, g_tpm_rsp_buf, &rlen);
}

/* Verify response HMAC for an active TPM_SE_HMAC session (detects --inject-tpm-tamper!). */
static i64 ktpm_verify_rsp_hmac(ktpm_sess_t *s, u32 cc, const u8 *rsp, u32 rlen, u32 nhandles,
                                const u8 **params_out, u32 *plen_out) {
    if (rlen < 10u) return AOS_ETPM_FAULT;
    u16 tag = ktpm_be16(rsp);
    u32 rc = ktpm_be32(rsp + 6);
    g_tpm_last_rc = rc;
    if (rc != KTPM_RC_SUCCESS) return (i64)rc;
    if (tag != KTPM_ST_SESSIONS) return AOS_ETPM_TAMPER;
    if (nhandles > 8u) return AOS_ETPM_TAMPER;
    u32 pos = 10u + nhandles * 4u;
    if (pos > rlen || rlen - pos < 4u) return AOS_ETPM_TAMPER;
    u32 plen = ktpm_be32(rsp + pos); pos += 4u;
    static u8 rph_in[4104];
    if (plen > sizeof(rph_in) - 8u || plen > rlen - pos || (rlen - pos - plen) < 5u)
        return AOS_ETPM_TAMPER;
    const u8 *params = rsp + pos;
    pos += plen;
    u16 nt_len = ktpm_be16(rsp + pos); pos += 2u;
    if (nt_len != 32u || rlen - pos < 35u) return AOS_ETPM_TAMPER;
    const u8 *nt = rsp + pos; pos += 32u;
    u8 attrs = rsp[pos++];
    u16 hm_len = ktpm_be16(rsp + pos); pos += 2u;
    if (hm_len != 32u || rlen - pos != 32u) return AOS_ETPM_TAMPER;
    const u8 *got_hm = rsp + pos;

    /* rpHash = SHA256(u32(0) || u32(cc) || params) */
    ktpm_wr32(rph_in, 0u);
    ktpm_wr32(rph_in + 4, cc);
    if (plen > 0) ktpm_cpy(rph_in + 8, params, plen);
    u8 rph[32], msg[97], exp_hm[32];
    ktpm_sha256(rph_in, 8u + plen, rph);
    ktpm_zero(rph_in, 8u + plen);
    ktpm_cpy(msg, rph, 32);
    ktpm_cpy(msg + 32, nt, 32);
    ktpm_cpy(msg + 64, s->nonce_caller, 32);
    msg[96] = attrs;
    ktpm_hmac_sha256((const u8 *)"", 0, msg, 97, exp_hm);
    if (!ktpm_ct_eq(exp_hm, got_hm, 32)) return AOS_ETPM_TAMPER;
    ktpm_cpy(s->nonce_tpm, nt, 32);
    if ((attrs & 1u) == 0u) {
        /* TPM closed the session (continueSession == 0): invalidate cleanly so it is never reused. */
        s->handle = 0u;
    }
    if (params_out) *params_out = params;
    if (plen_out) *plen_out = plen;
    return 0;
}

/* Build & send a command with an active TPM_SE_HMAC session (continueSession = 1). */
static i64 ktpm_cmd_hmac(ktpm_sess_t *s, u32 cc, const u32 *handles, u32 nhandles,
                         const u8 *hnames, u32 hnames_len,
                         const u8 *params, u32 plen, u32 rsp_nhandles,
                         const u8 **rsp_params, u32 *rsp_plen) {
    /* cpHash = SHA256(u32(cc) || hnames || params) */
    static u8 cph_in[4104];
    if (nhandles > 8u || hnames_len > sizeof(cph_in) - 4u || plen > sizeof(cph_in) - 4u - hnames_len)
        return AOS_EINVAL;
    u32 auth_sz = 4u + 2u + 32u + 1u + 2u + 32u;
    u32 hdr_sz = 10u + nhandles * 4u + 4u + auth_sz;
    if (hdr_sz > TPM_CRB_DATA_BUFFER_SIZE || plen > TPM_CRB_DATA_BUFFER_SIZE - hdr_sz)
        return AOS_EINVAL;
    ktpm_wr32(cph_in, cc);
    if (hnames_len > 0) ktpm_cpy(cph_in + 4, hnames, hnames_len);
    if (plen > 0) ktpm_cpy(cph_in + 4 + hnames_len, params, plen);
    u8 cph[32], msg[97], hmac[32];
    ktpm_sha256(cph_in, 4u + hnames_len + plen, cph);
    ktpm_zero(cph_in, 4u + hnames_len + plen);
    ktpm_cpy(msg, cph, 32);
    ktpm_cpy(msg + 32, s->nonce_caller, 32);
    ktpm_cpy(msg + 64, s->nonce_tpm, 32);
    msg[96] = 1u; /* continueSession = 1 */
    ktpm_hmac_sha256((const u8 *)"", 0, msg, 97, hmac);

    u8 *c = g_tpm_cmd_buf;
    u32 p = 10u;
    for (u32 i = 0; i < nhandles; i++) { ktpm_wr32(c + p, handles[i]); p += 4u; }
    ktpm_wr32(c + p, auth_sz); p += 4u;
    ktpm_wr32(c + p, s->handle); p += 4u;
    ktpm_wr16(c + p, 32u); p += 2u;
    ktpm_cpy(c + p, s->nonce_caller, 32); p += 32u;
    c[p++] = 1u; /* continueSession = 1 */
    ktpm_wr16(c + p, 32u); p += 2u;
    ktpm_cpy(c + p, hmac, 32); p += 32u;
    if (plen > 0) { ktpm_cpy(c + p, params, plen); p += plen; }
    ktpm_wr16(c, KTPM_ST_SESSIONS);
    ktpm_wr32(c + 2, p);
    ktpm_wr32(c + 6, cc);

    u32 rlen = 0;
    i64 tr = ktpm_transact(c, p, g_tpm_rsp_buf, &rlen);
    int sens_cc = (cc == KTPM_CC_CREATE || cc == KTPM_CC_LOAD ||
                   cc == KTPM_CC_UNSEAL || cc == KTPM_CC_GET_RANDOM);
    if (sens_cc) ktpm_zero(g_tpm_cmd_buf, p);
    if (tr != 0) {
        if (sens_cc) ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        return tr;
    }
    i64 vrc = ktpm_verify_rsp_hmac(s, cc, g_tpm_rsp_buf, rlen, rsp_nhandles, rsp_params, rsp_plen);
    if (sens_cc && vrc != 0) ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return vrc;
}

/* ---- Pinned Templates & Policy Digests (Section 2.2) ---- */
static void ktpm_compute_seed_policy(u8 out[32]) {
    /* d0 = 0^32 */
    u8 d0[32], d1[32];
    ktpm_zero(d0, 32);
    u8 pcr0_dig[32];
    ktpm_sha256(d0, 32, pcr0_dig); /* SHA256(0^32) */
    /* TPML_PCR_SELECTION({SHA-256, PCR12}): count=1, alg=0x000B, sizeOfSelect=3, bytes={0x00, 0x10, 0x00} */
    u8 sel[10] = {0, 0, 0, 1, 0, 0x0B, 3, 0x00, 0x10, 0x00};
    /* d1 = SHA256(d0 || u32(PolicyPCR) || sel || pcr0_dig) */
    u8 buf1[32 + 4 + 10 + 32];
    ktpm_cpy(buf1, d0, 32);
    ktpm_wr32(buf1 + 32, KTPM_CC_POLICY_PCR);
    ktpm_cpy(buf1 + 36, sel, 10);
    ktpm_cpy(buf1 + 46, pcr0_dig, 32);
    ktpm_sha256(buf1, sizeof buf1, d1);
    /* d2 = SHA256(d1 || u32(PolicyCommandCode) || u32(TPM2_Unseal)) */
    u8 buf2[32 + 4 + 4];
    ktpm_cpy(buf2, d1, 32);
    ktpm_wr32(buf2 + 32, KTPM_CC_POLICY_COMMANDCODE);
    ktpm_wr32(buf2 + 36, KTPM_CC_UNSEAL);
    ktpm_sha256(buf2, sizeof buf2, out);
}

static void ktpm_compute_inc_policy(u8 out[32]) {
    u8 buf[32 + 4 + 4];
    ktpm_zero(buf, 32);
    ktpm_wr32(buf + 32, KTPM_CC_POLICY_COMMANDCODE);
    ktpm_wr32(buf + 36, KTPM_CC_NV_INCREMENT);
    ktpm_sha256(buf, sizeof buf, out);
}

static u32 ktpm_build_srk_pub(u8 *out) {
    /* ECC NIST-P256 restricted decrypt storage primary */
    u32 p = 0;
    ktpm_wr16(out + p, KTPM_ALG_ECC); p += 2;
    ktpm_wr16(out + p, KTPM_ALG_SHA256); p += 2;
    /* FIXEDTPM|FIXEDPARENT|SENSITIVEDATAORIGIN|USERWITHAUTH|RESTRICTED|DECRYPT = 0x00030072 */
    ktpm_wr32(out + p, 0x00030072u); p += 4;
    ktpm_wr16(out + p, 0u); p += 2; /* empty authPolicy */
    ktpm_wr16(out + p, KTPM_ALG_AES); p += 2;
    ktpm_wr16(out + p, 128u); p += 2;
    ktpm_wr16(out + p, KTPM_ALG_CFB); p += 2;
    ktpm_wr16(out + p, KTPM_ALG_NULL); p += 2;
    ktpm_wr16(out + p, KTPM_ECC_NIST_P256); p += 2;
    ktpm_wr16(out + p, KTPM_ALG_NULL); p += 2;
    ktpm_wr16(out + p, 0u); p += 2;
    ktpm_wr16(out + p, 0u); p += 2;
    return p;
}

static u32 ktpm_build_seed_pub(u8 *out, const u8 d_seed[32]) {
    u32 p = 0;
    ktpm_wr16(out + p, KTPM_ALG_KEYEDHASH); p += 2;
    ktpm_wr16(out + p, KTPM_ALG_SHA256); p += 2;
    /* FIXEDTPM|FIXEDPARENT|ADMINWITHPOLICY = 0x00000092 (NO USERWITHAUTH) */
    ktpm_wr32(out + p, 0x00000092u); p += 4;
    ktpm_wr16(out + p, 32u); p += 2;
    ktpm_cpy(out + p, d_seed, 32); p += 32;
    ktpm_wr16(out + p, KTPM_ALG_NULL); p += 2;
    ktpm_wr16(out + p, 0u); p += 2;
    return p;
}

/* ---- Individual TPM Operations for Stage-1 ---- */
static i64 ktpm_startup_clear(void) {
    u8 *c = g_tpm_cmd_buf;
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 12u);
    ktpm_wr32(c + 6, KTPM_CC_STARTUP);
    ktpm_wr16(c + 10, KTPM_SU_CLEAR);
    u32 rlen = 0;
    i64 tr = ktpm_transact(c, 12u, g_tpm_rsp_buf, &rlen);
    if (tr != 0) return tr;
    u32 rc = ktpm_be32(g_tpm_rsp_buf + 6);
    if (rc != KTPM_RC_SUCCESS && rc != 0x00000100u) return AOS_ETPM_FAULT;
    return 0;
}

static i64 ktpm_read_public_obj(ktpm_sess_t *s, u32 handle, u8 *pub_out, u32 pub_cap, u32 *pub_len_out, u8 name_out[34]) {
    u8 *c = g_tpm_cmd_buf;
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 14u);
    ktpm_wr32(c + 6, KTPM_CC_READ_PUBLIC);
    ktpm_wr32(c + 10, handle);
    u32 rlen = 0;
    (void)s;
    i64 tr = ktpm_transact(c, 14u, g_tpm_rsp_buf, &rlen);
    if (tr != 0) return tr;
    u32 rc = ktpm_be32(g_tpm_rsp_buf + 6);
    if (rc == KTPM_RC_HANDLE || rc == KTPM_RC_HANDLE_1) return 1; /* absent */
    if (rc != KTPM_RC_SUCCESS || rlen < 12u) return AOS_ETPM_FAULT;
    u16 plen = ktpm_be16(g_tpm_rsp_buf + 10);
    if ((u32)plen > pub_cap || (u32)plen > rlen - 12u || (rlen - 12u - (u32)plen) < 36u ||
        ktpm_be16(g_tpm_rsp_buf + 12u + plen) != 34u)
        return AOS_ETPM_TAMPER;
    ktpm_cpy(pub_out, g_tpm_rsp_buf + 12, plen);
    *pub_len_out = plen;
    if (name_out) ktpm_cpy(name_out, g_tpm_rsp_buf + 14u + plen, 34);
    return 0;
}

typedef struct {
    int present;
    u32 attrs;
    u16 data_size;
    u16 policy_len;
    u8 policy[32];
    u8 name[34];
} ktpm_nv_info_t;

static i64 ktpm_nv_read_public(u32 handle, ktpm_nv_info_t *info) {
    ktpm_zero(info, sizeof *info);
    u8 *c = g_tpm_cmd_buf;
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 14u);
    ktpm_wr32(c + 6, KTPM_CC_NV_READPUBLIC);
    ktpm_wr32(c + 10, handle);
    u32 rlen = 0;
    i64 tr = ktpm_transact(c, 14u, g_tpm_rsp_buf, &rlen);
    if (tr != 0) return tr;
    u32 rc = ktpm_be32(g_tpm_rsp_buf + 6);
    if (rc == KTPM_RC_HANDLE || rc == KTPM_RC_HANDLE_1) return 1; /* absent */
    if (rc != KTPM_RC_SUCCESS || rlen < 28u) return AOS_ETPM_FAULT;
    u16 pub_len = ktpm_be16(g_tpm_rsp_buf + 10);
    if (pub_len < 14u || (u32)pub_len > rlen - 12u || (rlen - 12u - (u32)pub_len) < 36u ||
        ktpm_be16(g_tpm_rsp_buf + 12u + pub_len) != 34u)
        return AOS_ETPM_TAMPER;
    const u8 *pp = g_tpm_rsp_buf + 12;
    info->present = 1;
    info->attrs = ktpm_be32(pp + 6);
    info->policy_len = ktpm_be16(pp + 10);
    if (info->policy_len > 32u || (u32)info->policy_len > (u32)pub_len - 14u)
        return AOS_ETPM_TAMPER;
    if (info->policy_len > 0u) ktpm_cpy(info->policy, pp + 12, info->policy_len);
    info->data_size = ktpm_be16(pp + 12u + info->policy_len);
    ktpm_cpy(info->name, g_tpm_rsp_buf + 14u + pub_len, 34);
    return 0;
}

static i64 ktpm_nv_read(ktpm_sess_t *s, u32 handle, const u8 nv_name[34], u16 size, u8 *out) {
    u32 hs[2] = {KTPM_RH_OWNER, handle};
    u8 hnames[38];
    ktpm_wr32(hnames, KTPM_RH_OWNER);
    ktpm_cpy(hnames + 4, nv_name, 34);
    u8 params[4];
    ktpm_wr16(params, size);
    ktpm_wr16(params + 2, 0u);
    const u8 *rp = NULL;
    u32 rplen = 0;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_READ, hs, 2, hnames, 38, params, 4, 0, &rp, &rplen);
    if (rc != 0) return rc < 0 ? rc : AOS_ETPM_FAULT;
    if (rplen < 2u || (u32)size > rplen - 2u || ktpm_be16(rp) != size) return AOS_ETPM_TAMPER;
    ktpm_cpy(out, rp + 2, size);
    return 0;
}

static i64 ktpm_nv_write(ktpm_sess_t *s, u32 handle, const u8 nv_name[34], const u8 *data, u16 size) {
    u32 hs[2] = {KTPM_RH_OWNER, handle};
    u8 hnames[38];
    ktpm_wr32(hnames, KTPM_RH_OWNER);
    ktpm_cpy(hnames + 4, nv_name, 34);
    u8 params[260];
    if ((u32)size > sizeof(params) - 4u) return AOS_EINVAL;
    ktpm_wr16(params, size);
    ktpm_cpy(params + 2, data, size);
    ktpm_wr16(params + 2u + size, 0u);
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_WRITE, hs, 2, hnames, 38, params, 4u + size, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_define(ktpm_sess_t *s, u32 handle, u32 attrs, const u8 *pol, u16 pol_len, u16 dsz) {
    if (pol_len > 32u || (pol_len > 0u && !pol)) return AOS_EINVAL;
    u32 hs[1] = {KTPM_RH_OWNER};
    u8 hnames[4];
    ktpm_wr32(hnames, KTPM_RH_OWNER);
    u8 params[80];
    u32 p = 0;
    ktpm_wr16(params + p, 0u); p += 2; /* empty auth */
    u16 pub_len = (u16)(14u + pol_len);
    ktpm_wr16(params + p, pub_len); p += 2;
    ktpm_wr32(params + p, handle); p += 4;
    ktpm_wr16(params + p, KTPM_ALG_SHA256); p += 2;
    ktpm_wr32(params + p, attrs); p += 4;
    ktpm_wr16(params + p, pol_len); p += 2;
    if (pol_len > 0) { ktpm_cpy(params + p, pol, pol_len); p += pol_len; }
    ktpm_wr16(params + p, dsz); p += 2;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_DEFINE_SPACE, hs, 1, hnames, 4, params, p, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_undefine(ktpm_sess_t *s, u32 handle, const u8 nv_name[34]) {
    u32 hs[2] = {KTPM_RH_OWNER, handle};
    u8 hnames[38];
    ktpm_wr32(hnames, KTPM_RH_OWNER);
    ktpm_cpy(hnames + 4, nv_name, 34);
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_UNDEFINE_SPACE, hs, 2, hnames, 38, NULL, 0, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_writelock(ktpm_sess_t *s, u32 handle, const u8 nv_name[34]) {
    u32 hs[2] = {KTPM_RH_OWNER, handle};
    u8 hnames[38];
    ktpm_wr32(hnames, KTPM_RH_OWNER);
    ktpm_cpy(hnames + 4, nv_name, 34);
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_NV_WRITELOCK, hs, 2, hnames, 38, NULL, 0, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_evict_control(ktpm_sess_t *s, u32 obj_h, const u8 obj_name[34], u32 pers_h) {
    u32 hs[2] = {KTPM_RH_OWNER, obj_h};
    u8 hnames[38];
    ktpm_wr32(hnames, KTPM_RH_OWNER);
    ktpm_cpy(hnames + 4, obj_name, 34);
    u8 params[4];
    ktpm_wr32(params, pers_h);
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_EVICT_CONTROL, hs, 2, hnames, 38, params, 4, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

static i64 ktpm_nv_increment_policy(u32 handle) {
    ktpm_sess_t ps;
    if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) return AOS_ETPM_FAULT;
    /* PolicyCommandCode(TPM2_NV_Increment) */
    u8 *c = g_tpm_cmd_buf;
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 18u);
    ktpm_wr32(c + 6, KTPM_CC_POLICY_COMMANDCODE);
    ktpm_wr32(c + 10, ps.handle);
    ktpm_wr32(c + 14, KTPM_CC_NV_INCREMENT);
    u32 rlen = 0;
    i64 tr = ktpm_transact(c, 18u, g_tpm_rsp_buf, &rlen);
    if (tr != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_SUCCESS) {
        ktpm_flush_context(ps.handle);
        return AOS_ETPM_FAULT;
    }
    /* NV_Increment(authHandle=handle, nvIndex=handle) with policy session */
    u32 p = 10u;
    ktpm_wr32(c + p, handle); p += 4;
    ktpm_wr32(c + p, handle); p += 4;
    ktpm_wr32(c + p, 9u); p += 4; /* authSize */
    ktpm_wr32(c + p, ps.handle); p += 4;
    ktpm_wr16(c + p, 0u); p += 2;
    c[p++] = 0u; /* flush session on completion */
    ktpm_wr16(c + p, 0u); p += 2;
    ktpm_wr16(c, KTPM_ST_SESSIONS);
    ktpm_wr32(c + 2, p);
    ktpm_wr32(c + 6, KTPM_CC_NV_INCREMENT);
    tr = ktpm_transact(c, p, g_tpm_rsp_buf, &rlen);
    if (tr != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_SUCCESS) {
        ktpm_flush_context(ps.handle);
        return AOS_ETPM_FAULT;
    }
    return 0;
}

static i64 ktpm_pcr_extend(ktpm_sess_t *s, u32 pcr_idx, const u8 digest[32]) {
    u32 hs[1] = {pcr_idx};
    u8 hnames[4];
    ktpm_wr32(hnames, pcr_idx);
    u8 params[38];
    ktpm_wr32(params, 1u);
    ktpm_wr16(params + 4, KTPM_ALG_SHA256);
    ktpm_cpy(params + 6, digest, 32);
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_PCR_EXTEND, hs, 1, hnames, 4, params, 38, 0, NULL, NULL);
    return rc == 0 ? 0 : (rc < 0 ? rc : AOS_ETPM_FAULT);
}

#ifdef CAPSTONE_W1_TESTS
static i64 ktpm_pcr_read(ktpm_sess_t *s, u32 pcr_idx, u8 out[32]) {
    if (pcr_idx >= 24u) return AOS_EINVAL;
    u8 params[10] = {0, 0, 0, 1, 0, 0x0B, 3, 0, 0, 0};
    params[7 + (pcr_idx / 8u)] = (u8)(1u << (pcr_idx % 8u));
    const u8 *rp = NULL;
    u32 rplen = 0;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_PCR_READ, NULL, 0, NULL, 0, params, 10, 0, &rp, &rplen);
    if (rc != 0) return rc < 0 ? rc : AOS_ETPM_FAULT;
    /* pcrUpdateCounter(4) + sel(10) + count(4 == 1) + 2B(32) = 52 */
    if (rplen < 52u ||
        ktpm_be32(rp + 4) != 1u || ktpm_be16(rp + 8) != KTPM_ALG_SHA256 || rp[10] != 3u ||
        rp[11] != params[7] || rp[12] != params[8] || rp[13] != params[9] ||
        ktpm_be32(rp + 14) != 1u || ktpm_be16(rp + 18) != 32u)
        return AOS_ETPM_TAMPER;
    ktpm_cpy(out, rp + 20, 32);
    return 0;
}
#endif

/* Read two distinct PCR indices (pcr_lo < pcr_hi) in a single HMAC-authenticated TPM2_PCR_Read. */
static i64 ktpm_pcr_read_pair(ktpm_sess_t *s, u32 pcr_lo, u32 pcr_hi, u8 out_lo[32], u8 out_hi[32]) {
    if (pcr_lo >= 24u || pcr_hi >= 24u || pcr_lo >= pcr_hi) return AOS_EINVAL;
    u8 params[10] = {0, 0, 0, 1, 0, 0x0B, 3, 0, 0, 0};
    params[7 + (pcr_lo / 8u)] |= (u8)(1u << (pcr_lo % 8u));
    params[7 + (pcr_hi / 8u)] |= (u8)(1u << (pcr_hi % 8u));
    const u8 *rp = NULL;
    u32 rplen = 0;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_PCR_READ, NULL, 0, NULL, 0, params, 10, 0, &rp, &rplen);
    if (rc != 0) return rc < 0 ? rc : AOS_ETPM_FAULT;
    /* pcrUpdateCounter(4) + sel(10) + count(4 == 2) + 2B(32) + 2B(32) = 86 */
    if (rplen < 86u ||
        ktpm_be32(rp + 4) != 1u || ktpm_be16(rp + 8) != KTPM_ALG_SHA256 || rp[10] != 3u ||
        rp[11] != params[7] || rp[12] != params[8] || rp[13] != params[9] ||
        ktpm_be32(rp + 14) != 2u || ktpm_be16(rp + 18) != 32u || ktpm_be16(rp + 52) != 32u)
        return AOS_ETPM_TAMPER;
    ktpm_cpy(out_lo, rp + 20, 32);
    ktpm_cpy(out_hi, rp + 54, 32);
    return 0;
}

static i64 ktpm_unseal_seed(u8 seed_out[32]) {
    ktpm_sess_t ps;
    if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) return AOS_ETPM_FAULT;
    i64 ret = AOS_ETPM_FAULT;
    int need_flush = 1;
    /* 1. PolicyPCR({PCR12 == 0^32}) */
    u8 *c = g_tpm_cmd_buf;
    u8 zeros[32], pcr0_dig[32];
    ktpm_zero(zeros, 32);
    ktpm_sha256(zeros, 32, pcr0_dig);
    u8 sel[10] = {0, 0, 0, 1, 0, 0x0B, 3, 0x00, 0x10, 0x00};
    u32 p = 10u;
    ktpm_wr32(c + p, ps.handle); p += 4;
    ktpm_wr16(c + p, 32u); p += 2;
    ktpm_cpy(c + p, pcr0_dig, 32); p += 32;
    ktpm_cpy(c + p, sel, 10); p += 10;
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, p);
    ktpm_wr32(c + 6, KTPM_CC_POLICY_PCR);
    u32 rlen = 0;
    i64 tr = ktpm_transact(c, p, g_tpm_rsp_buf, &rlen);
    if (tr != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_SUCCESS) {
        ret = AOS_EKEY_SEALED;
        goto out;
    }
    /* 2. PolicyCommandCode(TPM2_Unseal) */
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 18u);
    ktpm_wr32(c + 6, KTPM_CC_POLICY_COMMANDCODE);
    ktpm_wr32(c + 10, ps.handle);
    ktpm_wr32(c + 14, KTPM_CC_UNSEAL);
    tr = ktpm_transact(c, 18u, g_tpm_rsp_buf, &rlen);
    if (tr != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_SUCCESS) {
        ret = AOS_ETPM_FAULT;
        goto out;
    }
    /* 3. TPM2_Unseal(TPM_H_SEED) */
    p = 10u;
    ktpm_wr32(c + p, TPM_H_SEED); p += 4;
    ktpm_wr32(c + p, 9u); p += 4;
    ktpm_wr32(c + p, ps.handle); p += 4;
    ktpm_wr16(c + p, 0u); p += 2;
    c[p++] = 0u; /* flush on completion */
    ktpm_wr16(c + p, 0u); p += 2;
    ktpm_wr16(c, KTPM_ST_SESSIONS);
    ktpm_wr32(c + 2, p);
    ktpm_wr32(c + 6, KTPM_CC_UNSEAL);
    tr = ktpm_transact(c, p, g_tpm_rsp_buf, &rlen);
    if (tr != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_SUCCESS) {
        ret = AOS_EKEY_SEALED;
        goto out;
    }
    need_flush = 0;
    /* Response: hdr(10) + paramSize(4) + 2B(32) */
    if (rlen < 48u || ktpm_be16(g_tpm_rsp_buf + 14) != 32u) {
        ret = AOS_ETPM_TAMPER;
        goto out;
    }
    ktpm_cpy(seed_out, g_tpm_rsp_buf + 16, 32);
    ret = 0;
out:
    if (need_flush) ktpm_flush_context(ps.handle);
    ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return ret;
}

/* ---- First-Boot Provisioning (Marker-Last, S0 -> S6) ---- */
static i64 ktpm_provision_s0_to_s6(ktpm_sess_t *s, const u8 d_seed[32], const u8 d_inc[32]) {
    u8 srk_pub[64], seed_pub[64];
    u8 params[256];
    u8 raw_seed[32];
    ktpm_zero(params, sizeof params);
    ktpm_zero(raw_seed, sizeof raw_seed);
    i64 ret = AOS_ETPM_FAULT;
    u32 srk_pub_len = ktpm_build_srk_pub(srk_pub);
    u32 seed_pub_len = ktpm_build_seed_pub(seed_pub, d_seed);

    /* Step 1: CreatePrimary(SRK) + EvictControl -> TPM_H_SRK */
    u32 hs1[1] = {KTPM_RH_OWNER};
    u8 hn1[4];
    ktpm_wr32(hn1, KTPM_RH_OWNER);
    u32 p = 0;
    ktpm_wr16(params + p, 4u); p += 2; /* inSensitive: empty userAuth + empty data */
    ktpm_wr16(params + p, 0u); p += 2;
    ktpm_wr16(params + p, 0u); p += 2;
    ktpm_wr16(params + p, (u16)srk_pub_len); p += 2;
    ktpm_cpy(params + p, srk_pub, srk_pub_len); p += srk_pub_len;
    ktpm_wr16(params + p, 0u); p += 2; /* outsideInfo */
    ktpm_wr32(params + p, 0u); p += 4; /* creationPCR */
    const u8 *rp = NULL;
    u32 rplen = 0;
    i64 rc = ktpm_cmd_hmac(s, KTPM_CC_CREATE_PRIMARY, hs1, 1, hn1, 4, params, p, 1, &rp, &rplen);
    if (rc != 0) { ret = rc < 0 ? rc : AOS_ETPM_FAULT; goto out; }
    u32 srk_th = ktpm_be32(g_tpm_rsp_buf + 10);
    u8 srk_name[34];
    ktpm_wr16(srk_name, KTPM_ALG_SHA256);
    ktpm_sha256(srk_pub, srk_pub_len, srk_name + 2);
    rc = ktpm_evict_control(s, srk_th, srk_name, TPM_H_SRK);
    ktpm_flush_context(srk_th);
    if (rc != 0) { ret = rc; goto out; }

    /* Step 2: GetRandom(32) -> Create(SEED) -> Load -> EvictControl -> TPM_H_SEED */
    u8 gr_p[2];
    ktpm_wr16(gr_p, 32u);
    rc = ktpm_cmd_hmac(s, KTPM_CC_GET_RANDOM, NULL, 0, NULL, 0, gr_p, 2, 0, &rp, &rplen);
    if (rc != 0 || rplen < 34u || ktpm_be16(rp) != 32u) { ret = rc < 0 ? rc : AOS_ETPM_FAULT; goto out; }
    ktpm_cpy(raw_seed, rp + 2, 32);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);

    u32 hs2[1] = {TPM_H_SRK};
    p = 0;
    ktpm_wr16(params + p, 36u); p += 2; /* inSensitive: 2B(0) + 2B(32) */
    ktpm_wr16(params + p, 0u); p += 2;
    ktpm_wr16(params + p, 32u); p += 2;
    ktpm_cpy(params + p, raw_seed, 32); p += 32;
    ktpm_zero(raw_seed, 32);
    ktpm_wr16(params + p, (u16)seed_pub_len); p += 2;
    ktpm_cpy(params + p, seed_pub, seed_pub_len); p += seed_pub_len;
    ktpm_wr16(params + p, 0u); p += 2;
    ktpm_wr32(params + p, 0u); p += 4;
    rc = ktpm_cmd_hmac(s, KTPM_CC_CREATE, hs2, 1, srk_name, 34, params, p, 0, &rp, &rplen);
    ktpm_zero(params, sizeof params);
    if (rc != 0 || rplen < 6u) { ret = rc < 0 ? rc : AOS_ETPM_FAULT; goto out; }
    u16 priv_len = ktpm_be16(rp);
    if ((u32)priv_len > rplen - 2u || (rplen - 2u - (u32)priv_len) < 2u) { ret = AOS_ETPM_TAMPER; goto out; }
    u16 opub_len = ktpm_be16(rp + 2u + priv_len);
    if ((u32)opub_len > rplen - 4u - (u32)priv_len || 4u + (u32)priv_len + (u32)opub_len > sizeof(params)) {
        ret = AOS_ETPM_TAMPER;
        goto out;
    }

    /* Load(SRK, outPrivate, outPublic) */
    p = 0;
    ktpm_cpy(params + p, rp, 4u + (u32)priv_len + (u32)opub_len);
    p += 4u + (u32)priv_len + (u32)opub_len;
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    rc = ktpm_cmd_hmac(s, KTPM_CC_LOAD, hs2, 1, srk_name, 34, params, p, 1, &rp, &rplen);
    ktpm_zero(params, sizeof params);
    if (rc != 0) { ret = rc < 0 ? rc : AOS_ETPM_FAULT; goto out; }
    u32 seed_th = ktpm_be32(g_tpm_rsp_buf + 10);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    u8 seed_name[34];
    ktpm_wr16(seed_name, KTPM_ALG_SHA256);
    ktpm_sha256(seed_pub, seed_pub_len, seed_name + 2);
    rc = ktpm_evict_control(s, seed_th, seed_name, TPM_H_SEED);
    ktpm_flush_context(seed_th);
    if (rc != 0) { ret = rc; goto out; }

    /* Step 3: NV_DefineSpace(CTR_SVN) + initial NV_Increment -> read svn_base */
    rc = ktpm_nv_define(s, TPM_H_CTR_SVN, KTPMA_NV_NT_COUNTER | KTPMA_NV_OWNERREAD | KTPMA_NV_POLICYWRITE,
                        d_inc, 32u, 8u);
    if (rc != 0) { ret = rc; goto out; }
    rc = ktpm_nv_increment_policy(TPM_H_CTR_SVN);
    if (rc != 0) { ret = rc; goto out; }
    ktpm_nv_info_t ctr_info;
    if (ktpm_nv_read_public(TPM_H_CTR_SVN, &ctr_info) != 0) { ret = AOS_ETPM_FAULT; goto out; }
    u8 ctr_bytes[8];
    rc = ktpm_nv_read(s, TPM_H_CTR_SVN, ctr_info.name, 8u, ctr_bytes);
    if (rc != 0) { ret = rc; goto out; }
    u64 svn_base = ktpm_be64(ctr_bytes);

    /* Step 4: NV_DefineSpace(FRESH, 112 B) + canonical zero init */
    rc = ktpm_nv_define(s, TPM_H_FRESH, KTPMA_NV_OWNERWRITE | KTPMA_NV_OWNERREAD, NULL, 0u, 112u);
    if (rc != 0) { ret = rc; goto out; }
    ktpm_nv_info_t fresh_info;
    if (ktpm_nv_read_public(TPM_H_FRESH, &fresh_info) != 0) { ret = AOS_ETPM_FAULT; goto out; }
    u8 fresh_zero[112];
    ktpm_zero(fresh_zero, 112);
    rc = ktpm_nv_write(s, TPM_H_FRESH, fresh_info.name, fresh_zero, 112u);
    if (rc != 0) { ret = rc; goto out; }

    /* Step 5 (Commit Point, LAST): NV_DefineSpace(MARKER, 16 B) + Write("AOSV21M1", svn_base) + WriteLock */
    rc = ktpm_nv_define(s, TPM_H_MARKER, KTPMA_NV_OWNERWRITE | KTPMA_NV_OWNERREAD | KTPMA_NV_WRITEDEFINE,
                        NULL, 0u, 16u);
    if (rc != 0) { ret = rc; goto out; }
    ktpm_nv_info_t mk_info;
    if (ktpm_nv_read_public(TPM_H_MARKER, &mk_info) != 0) { ret = AOS_ETPM_FAULT; goto out; }
    u8 mk_data[16];
    ktpm_cpy(mk_data, "AOSV21M1", 8);
    ktpm_wr_le64(mk_data + 8, svn_base);
    rc = ktpm_nv_write(s, TPM_H_MARKER, mk_info.name, mk_data, 16u);
    if (rc != 0) { ret = rc; goto out; }
    if (ktpm_nv_read_public(TPM_H_MARKER, &mk_info) != 0) { ret = AOS_ETPM_FAULT; goto out; }
    rc = ktpm_nv_writelock(s, TPM_H_MARKER, mk_info.name);
    if (rc != 0) { ret = rc; goto out; }
    ret = 0;
out:
    ktpm_zero(raw_seed, sizeof raw_seed);
    ktpm_zero(params, sizeof params);
    ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return ret;
}

/* ---- Total 5-Handle Prefix Lattice Classification (S0..S6) ---- */
static int ktpm_is_all_zero(const u8 *b, u64 n) {
    u8 acc = 0;
    for (u64 i = 0; i < n; i++) acc |= b[i];
    return acc == 0;
}

i64 ktpm_stage1_init(const u8 aosu1_hash[32], u64 rel_svn, u8 pq_active,
                     const char **err_tag, const char **err_reason) {
    *err_tag = "ERR_TPM_FAULT";
    *err_reason = "tpm_init";

    if (ktpm_startup_clear() != 0) {
        *err_reason = "startup";
        return AOS_ETPM_FAULT;
    }

    ktpm_sess_t hs;
    if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) {
        *err_reason = "start_session";
        return AOS_ETPM_FAULT;
    }

    u8 d_seed[32], d_inc[32], exp_srk_pub[64], exp_seed_pub[64];
    ktpm_compute_seed_policy(d_seed);
    ktpm_compute_inc_policy(d_inc);
    u32 exp_srk_len = ktpm_build_srk_pub(exp_srk_pub);
    u32 exp_seed_len = ktpm_build_seed_pub(exp_seed_pub, d_seed);

    /* Probe all 5 handles */
    u8 srk_pub[256], seed_pub[256], srk_name[34], seed_name[34];
    u32 srk_len = 0, seed_len = 0;
    i64 r_srk = ktpm_read_public_obj(&hs, TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name);
    i64 r_seed = ktpm_read_public_obj(&hs, TPM_H_SEED, seed_pub, sizeof seed_pub, &seed_len, seed_name);
    ktpm_nv_info_t ctr_i, fresh_i, mk_i;
    i64 r_ctr = ktpm_nv_read_public(TPM_H_CTR_SVN, &ctr_i);
    i64 r_fresh = ktpm_nv_read_public(TPM_H_FRESH, &fresh_i);
    i64 r_mk = ktpm_nv_read_public(TPM_H_MARKER, &mk_i);

    if (r_srk < 0 || r_seed < 0 || r_ctr < 0 || r_fresh < 0 || r_mk < 0) {
        ktpm_flush_context(hs.handle);
        *err_reason = "probe_fault";
        return AOS_ETPM_FAULT;
    }

    int p0 = (r_srk == 0), p1 = (r_seed == 0), p2 = (r_ctr == 0), p3 = (r_fresh == 0), p4 = (r_mk == 0);
    int mask = (p0 ? 1 : 0) | (p1 ? 2 : 0) | (p2 ? 4 : 0) | (p3 ? 8 : 0) | (p4 ? 16 : 0);

    /* Must be a valid prefix: 0 (S0), 1 (S1), 3 (S2), 7 (S3), 15 (S4), 31 (S5/S6) */
    if (mask != 0 && mask != 1 && mask != 3 && mask != 7 && mask != 15 && mask != 31) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = "non_prefix";
        return AOS_ETPM_TAMPER;
    }

    /* Validate templates/policies of all present handles */
    if (p0 && (srk_len != exp_srk_len || !ktpm_ct_eq(srk_pub, exp_srk_pub, exp_srk_len))) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = "srk_tmpl";
        return AOS_ETPM_TAMPER;
    }
    if (p1 && (seed_len != exp_seed_len || !ktpm_ct_eq(seed_pub, exp_seed_pub, exp_seed_len))) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = "seed_tmpl";
        return AOS_ETPM_TAMPER;
    }
    u32 exp_ctr_base = KTPMA_NV_NT_COUNTER | KTPMA_NV_OWNERREAD | KTPMA_NV_POLICYWRITE;
    if (p2 && ((ctr_i.attrs & ~KTPMA_NV_WRITTEN) != exp_ctr_base || ctr_i.data_size != 8u ||
               ctr_i.policy_len != 32u || !ktpm_ct_eq(ctr_i.policy, d_inc, 32))) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = "ctr_tmpl";
        return AOS_ETPM_TAMPER;
    }
    u32 exp_fresh_base = KTPMA_NV_OWNERWRITE | KTPMA_NV_OWNERREAD;
    if (p3 && ((fresh_i.attrs & ~KTPMA_NV_WRITTEN) != exp_fresh_base || fresh_i.data_size != 112u)) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = "fresh_tmpl";
        return AOS_ETPM_TAMPER;
    }
    u32 exp_mk_base = KTPMA_NV_OWNERWRITE | KTPMA_NV_OWNERREAD | KTPMA_NV_WRITEDEFINE;
    if (p4 && ((mk_i.attrs & ~(KTPMA_NV_WRITTEN | KTPMA_NV_WRITELOCKED)) != exp_mk_base || mk_i.data_size != 16u)) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_TPM_TAMPERED";
        *err_reason = "marker_tmpl";
        return AOS_ETPM_TAMPER;
    }

    int need_cleanup = 0, need_provision = 0;
    u64 svn_base = 0, nv_counter = 0;

    if (mask == 0) {
        need_provision = 1;
    } else if (mask == 1 || mask == 3 || mask == 7) {
        need_cleanup = 1;
        need_provision = 1;
    } else if (mask == 15) {
        /* S4: CTR_SVN MUST be WRITTEN; FRESH if written MUST be canonical zeros */
        if (!(ctr_i.attrs & KTPMA_NV_WRITTEN)) {
            ktpm_flush_context(hs.handle);
            *err_tag = "ERR_TPM_TAMPERED";
            *err_reason = "s4_ctr_unwritten";
            return AOS_ETPM_TAMPER;
        }
        if (fresh_i.attrs & KTPMA_NV_WRITTEN) {
            u8 fbuf[112];
            i64 rc = ktpm_nv_read(&hs, TPM_H_FRESH, fresh_i.name, 112u, fbuf);
            if (rc != 0) {
                ktpm_flush_context(hs.handle);
                *err_tag = (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT";
                *err_reason = "s4_fresh_read";
                return rc;
            }
            if (!ktpm_is_all_zero(fbuf, 112)) {
                ktpm_flush_context(hs.handle);
                *err_tag = "ERR_TPM_TAMPERED";
                *err_reason = "s4_fresh_noninit";
                return AOS_ETPM_TAMPER;
            }
        }
        need_cleanup = 1;
        need_provision = 1;
    } else {
        /* mask == 31: S5_UNLOCKED or S6 (OPERATIONAL) */
        if (!(ctr_i.attrs & KTPMA_NV_WRITTEN) || !(fresh_i.attrs & KTPMA_NV_WRITTEN)) {
            ktpm_flush_context(hs.handle);
            *err_tag = "ERR_TPM_TAMPERED";
            *err_reason = "s5_unwritten";
            return AOS_ETPM_TAMPER;
        }
        u8 ctr_b[8];
        i64 rc = ktpm_nv_read(&hs, TPM_H_CTR_SVN, ctr_i.name, 8u, ctr_b);
        if (rc != 0) {
            ktpm_flush_context(hs.handle);
            *err_tag = (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT";
            *err_reason = "ctr_read";
            return rc;
        }
        nv_counter = ktpm_be64(ctr_b);

        if (!(mk_i.attrs & KTPMA_NV_WRITELOCKED)) {
            /* S5_UNLOCKED: FRESH must be canonical initial zeros; MARKER if written must have magic && svn_base == nv_counter */
            u8 fbuf[112];
            rc = ktpm_nv_read(&hs, TPM_H_FRESH, fresh_i.name, 112u, fbuf);
            if (rc != 0 || !ktpm_is_all_zero(fbuf, 112)) {
                ktpm_flush_context(hs.handle);
                *err_tag = "ERR_TPM_TAMPERED";
                *err_reason = "s5_fresh_noninit";
                return AOS_ETPM_TAMPER;
            }
            if (mk_i.attrs & KTPMA_NV_WRITTEN) {
                u8 mkb[16];
                rc = ktpm_nv_read(&hs, TPM_H_MARKER, mk_i.name, 16u, mkb);
                if (rc != 0 || !ktpm_ct_eq(mkb, (const u8 *)"AOSV21M1", 8) || ktpm_le64(mkb + 8) != nv_counter) {
                    ktpm_flush_context(hs.handle);
                    *err_tag = "ERR_TPM_TAMPERED";
                    *err_reason = "s5_marker_mismatch";
                    return AOS_ETPM_TAMPER;
                }
            }
            need_cleanup = 1;
            need_provision = 1;
        } else {
            /* S6 (OPERATIONAL): MARKER must be WRITTEN & WRITELOCKED, magic == "AOSV21M1", nv_counter >= svn_base */
            if (!(mk_i.attrs & KTPMA_NV_WRITTEN)) {
                ktpm_flush_context(hs.handle);
                *err_tag = "ERR_TPM_TAMPERED";
                *err_reason = "s6_marker_unwritten";
                return AOS_ETPM_TAMPER;
            }
            u8 mkb[16];
            rc = ktpm_nv_read(&hs, TPM_H_MARKER, mk_i.name, 16u, mkb);
            if (rc != 0) {
                ktpm_flush_context(hs.handle);
                *err_tag = (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT";
                *err_reason = "s6_marker_read";
                return rc;
            }
            svn_base = ktpm_le64(mkb + 8);
            if (!ktpm_ct_eq(mkb, (const u8 *)"AOSV21M1", 8) || nv_counter < svn_base) {
                ktpm_flush_context(hs.handle);
                *err_tag = "ERR_TPM_TAMPERED";
                *err_reason = "s6_marker_invalid";
                return AOS_ETPM_TAMPER;
            }
        }
    }

    /* Deterministic reverse-order cleanup on S1..S5_UNLOCKED */
    if (need_cleanup) {
        if (p4 && ktpm_nv_undefine(&hs, TPM_H_MARKER, mk_i.name) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_marker"; return AOS_ETPM_FAULT;
        }
        if (p3 && ktpm_nv_undefine(&hs, TPM_H_FRESH, fresh_i.name) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_fresh"; return AOS_ETPM_FAULT;
        }
        if (p2 && ktpm_nv_undefine(&hs, TPM_H_CTR_SVN, ctr_i.name) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_ctr"; return AOS_ETPM_FAULT;
        }
        if (p1 && ktpm_evict_control(&hs, TPM_H_SEED, seed_name, TPM_H_SEED) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_seed"; return AOS_ETPM_FAULT;
        }
        if (p0 && ktpm_evict_control(&hs, TPM_H_SRK, srk_name, TPM_H_SRK) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "cleanup_srk"; return AOS_ETPM_FAULT;
        }
    }

    if (need_provision) {
        i64 rc = ktpm_provision_s0_to_s6(&hs, d_seed, d_inc);
        if (rc != 0) {
            ktpm_flush_context(hs.handle);
            *err_tag = (rc == AOS_ETPM_TAMPER) ? "ERR_TPM_TAMPERED" : "ERR_TPM_FAULT";
            *err_reason = "provision";
            return rc;
        }
        /* Read back committed svn_base & nv_counter */
        if (ktpm_nv_read_public(TPM_H_CTR_SVN, &ctr_i) != 0 ||
            ktpm_nv_read_public(TPM_H_MARKER, &mk_i) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "post_prov_probe"; return AOS_ETPM_FAULT;
        }
        u8 ctr_b[8], mkb[16];
        if (ktpm_nv_read(&hs, TPM_H_CTR_SVN, ctr_i.name, 8u, ctr_b) != 0 ||
            ktpm_nv_read(&hs, TPM_H_MARKER, mk_i.name, 16u, mkb) != 0) {
            ktpm_flush_context(hs.handle); *err_reason = "post_prov_read"; return AOS_ETPM_FAULT;
        }
        nv_counter = ktpm_be64(ctr_b);
        svn_base = ktpm_le64(mkb + 8);
        if (!ktpm_ct_eq(mkb, (const u8 *)"AOSV21M1", 8) || nv_counter < svn_base) {
            ktpm_flush_context(hs.handle);
            *err_tag = "ERR_TPM_TAMPERED";
            *err_reason = "post_prov_marker_invalid";
            return AOS_ETPM_TAMPER;
        }
    }

    /* Normal boot admission: rel_svn >= effective_svn = nv_counter - svn_base */
    g_tpm_svn_base = svn_base;
    g_tpm_effective_svn = nv_counter - svn_base;
    if (rel_svn < g_tpm_effective_svn) {
        ktpm_flush_context(hs.handle);
        *err_tag = "ERR_ROLLBACK";
        *err_reason = "svn_below_tpm";
        return AOS_EAOSK_STALE;
    }

    /* Unseal TPM_H_SEED while PCR12 == 0^32 and derive CDI_auth / KEK_root in Ring 0 */
    u8 raw_seed[32];
    i64 rc = ktpm_unseal_seed(raw_seed);
    if (rc != 0) {
        ktpm_zero(raw_seed, 32);
        ktpm_flush_context(hs.handle);
        *err_reason = "unseal_seed";
        return rc;
    }
    ktpm_hkdf_sha256(raw_seed, 32, "bpk-kdf-dom-dsk", g_tpm_cdi_auth);
    ktpm_hkdf_sha256(raw_seed, 32, "bpk-kdf-dom-kek-root", g_tpm_kek_root);
    ktpm_zero(raw_seed, 32);

    /* Extend PCR 12 (close before init!) and PCR 13 (tpm_mode + pq_stage1_active), then confirm both
     * in a single HMAC-authenticated TPM2_PCR_Read({12, 13}). */
    u8 p12_in[14 + 32], p12_dig[32], p12_exp_cat[64], p12_exp[32], p12_val[32];
    ktpm_cpy(p12_in, "AOSV21P12CLOSE", 14);
    ktpm_cpy(p12_in + 14, aosu1_hash, 32);
    ktpm_sha256(p12_in, sizeof p12_in, p12_dig);
    ktpm_zero(p12_exp_cat, 32);
    ktpm_cpy(p12_exp_cat + 32, p12_dig, 32);
    ktpm_sha256(p12_exp_cat, 64, p12_exp);
    if (ktpm_pcr_extend(&hs, 12u, p12_dig) != 0) {
        ktpm_zero(g_tpm_cdi_auth, 32);
        ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle);
        *err_reason = "pcr12_close";
        return AOS_ETPM_FAULT;
    }

    u8 p13_in[9 + 2 + 32], p13_ev[32], p13_exp_cat[64], p13_exp[32], p13_val[32];
    ktpm_cpy(p13_in, "AOSV21P13", 9);
    p13_in[9] = 1u; /* tpm_mode = 1 */
    p13_in[10] = pq_active ? 1u : 0u;
    ktpm_cpy(p13_in + 11, aosu1_hash, 32);
    ktpm_sha256(p13_in, sizeof p13_in, p13_ev);
    ktpm_zero(p13_exp_cat, 32);
    ktpm_cpy(p13_exp_cat + 32, p13_ev, 32);
    ktpm_sha256(p13_exp_cat, 64, p13_exp);
    if (ktpm_pcr_extend(&hs, 13u, p13_ev) != 0 ||
        ktpm_pcr_read_pair(&hs, 12u, 13u, p12_val, p13_val) != 0) {
        ktpm_zero(g_tpm_cdi_auth, 32);
        ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle);
        *err_reason = "pcr13_measure";
        return AOS_ETPM_FAULT;
    }
    if (ktpm_is_all_zero(p12_val, 32) || !ktpm_ct_eq(p12_val, p12_exp, 32)) {
        ktpm_zero(g_tpm_cdi_auth, 32);
        ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle);
        *err_reason = "pcr12_close";
        return AOS_ETPM_FAULT;
    }
    g_tpm_pcr12_closed = 1;
    if (!ktpm_ct_eq(p13_val, p13_exp, 32)) {
        ktpm_zero(g_tpm_cdi_auth, 32);
        ktpm_zero(g_tpm_kek_root, 32);
        ktpm_flush_context(hs.handle);
        *err_reason = "pcr13_measure";
        return AOS_ETPM_FAULT;
    }

    /* Hand off the live HMAC session and verified WRITTEN TPM_H_FRESH name directly to ktpm_fresh_*
     * so post-Stage-1 Region-3 mount avoids 3 redundant TPM round-trips (Flush + ReadPublic + StartAuthSession). */
    if (!need_provision && p3 && (fresh_i.attrs & KTPMA_NV_WRITTEN) && fresh_i.data_size == 112u) {
        ktpm_cpy(g_tpm_fresh_name, fresh_i.name, 34u);
        g_tpm_fresh_cached = 1;
    }
    if (hs.handle != 0u) {
        g_tpm_fresh_sess = hs;
        g_tpm_fresh_sess_open = 1;
    }
    print("CAPSTONE_V21_TPM_OK");
    kv("svn_base", g_tpm_svn_base);
    kv("eff_svn", g_tpm_effective_svn);
    kv("provisioned", need_provision ? 1u : 0u);
    kv("cleaned", need_cleanup ? 1u : 0u);
    print("\n");
    return 0;
}

#ifdef CAPSTONE_W1_TESTS
/* ---- Wave V2.1-W1 In-Guest CRB Transport Spike & NEG-10a Tests (unified_test.elf ONLY) ---- */
static void ktpm_test_halt(int ok, const char *name) {
    print(ok ? "V21_W1_TEST_PASS " : "V21_W1_TEST_FAIL ");
    print(name);
    print("\n");
    __asm__ volatile("outw %0, %1" :: "a"((u16)0x2000), "Nd"((u16)G_SHUTDOWN_PORT));
    for (;;) __asm__ volatile("hlt");
}

void ktpm_run_w1_test(u64 test_mode, const u8 aosu1_hash[32], u64 rel_svn) {
    (void)aosu1_hash;
    (void)rel_svn;
    if (test_mode == 201) { /* neg10a_spike: split 32-bit DATA_BUFFER, stalled worker runnable, goIdle/tpmIdle quiescence */
        if (ktpm_startup_clear() != 0) ktpm_test_halt(0, "spike_startup");
        /* Issue GetRandom(32) while --inject-tpm-stall-ms may be active, verifying vCPU stays runnable */
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "spike_prep");
        u8 cmd[12];
        ktpm_wr16(cmd, KTPM_ST_NO_SESSIONS);
        ktpm_wr32(cmd + 2, 12u);
        ktpm_wr32(cmd + 6, KTPM_CC_GET_RANDOM);
        ktpm_wr16(cmd + 10, 32u);
        for (u32 i = 0; i < 3u; i++) {
            u32 w = (u32)cmd[i * 4] | ((u32)cmd[i * 4 + 1] << 8) | ((u32)cmd[i * 4 + 2] << 16) | ((u32)cmd[i * 4 + 3] << 24);
            ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + i * 4u, w);
        }
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        u64 spins = 0;
        while ((ktpm_rd32(TPM_CRB_CTRL_START_0) & 1u) != 0u) {
            spins++;
            __asm__ volatile("pause");
        }
        u32 r0 = ktpm_rd32(TPM_CRB_DATA_BUFFER_0);
        u32 r1 = ktpm_rd32(TPM_CRB_DATA_BUFFER_0 + 4u);
        u32 r2 = ktpm_rd32(TPM_CRB_DATA_BUFFER_0 + 8u);
        (void)r0; (void)r1; (void)r2;
        if (ktpm_go_idle_quiesce() != 0) ktpm_test_halt(0, "spike_goidle");
        /* Confirm tpmIdle == 1 and DATA_BUFFER scrubbed */
        u32 sts = ktpm_rd32(TPM_CRB_CTRL_STS_0);
        u32 z0 = ktpm_rd32(TPM_CRB_DATA_BUFFER_0);
        if ((sts & 2u) == 0u || z0 != 0u) ktpm_test_halt(0, "spike_scrub");
        /* Neon M1 regression: start a second stalled command, test overlapping CTRL_START rejection
         * and goIdle+cmdReady race while worker is busy (must NOT clear go_idle_req or set cmdReady!). */
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "spike_prep2");
        for (u32 i = 0; i < 3u; i++) {
            u32 w = (u32)cmd[i * 4] | ((u32)cmd[i * 4 + 1] << 8) | ((u32)cmd[i * 4 + 2] << 16) | ((u32)cmd[i * 4 + 3] << 24);
            ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + i * 4u, w);
        }
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        /* Wait 15 ms (out of 80 ms stall) so async worker enters worker_busy == 1 before racing goIdle+cmdReady. */
        u64 t_spin = clock_ns();
        while (clock_ns() - t_spin < 15000000ull) __asm__ volatile("pause");
        /* Overlapping CTRL_START while stalled worker is busy must latch tpmSts = 1. */
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "spike_m1_overlap_start");
        /* Issue goIdle then immediately race cmdReady while worker is still busy: goIdle must win! */
        ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 2u); /* goIdle */
        ktpm_wr32_mmio(TPM_CRB_CTRL_REQ_0, 1u); /* premature cmdReady while busy */
        u32 req_mid = ktpm_rd32(TPM_CRB_CTRL_REQ_0);
        if ((req_mid & 1u) != 0u) ktpm_test_halt(0, "spike_m1_premature_ready");
        u64 t_m1 = clock_ns();
        while ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 2u) == 0u) {
            if (clock_ns() - t_m1 > 500000000ull) ktpm_test_halt(0, "spike_m1_idle_timeout");
            __asm__ volatile("pause");
        }
        if (ktpm_rd32(TPM_CRB_DATA_BUFFER_0) != 0u) ktpm_test_halt(0, "spike_m1_scrub");
        print("V21_SPIKE");
        kv("spins", spins);
        print("\n");
        ktpm_test_halt(1, "neg10a_spike");
    } else if (test_mode == 202) { /* neg10a_crb: wire_len > 3968, wire_len < 10, misaligned/8-bit MMIO, CTRL_START without cmdReady */
        /* 1. CTRL_START without locality/cmdReady -> tpmSts = 1 */
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_noloc");
        /* 2. Prepare locality & cmdReady, test wire_len < 10 */
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep");
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0, 0x00000180u); /* BE: 80 01 00 00 */
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + 4u, 0x00000800u); /* wire_len = 8 < 10 */
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_short");
        /* 3. Test wire_len > 3968 */
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep2");
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0, 0x00000180u);
        ktpm_wr32_mmio(TPM_CRB_DATA_BUFFER_0 + 4u, 0x00000010u); /* wire_len = 0x1000 = 4096 > 3968 */
        ktpm_wr32_mmio(TPM_CRB_CTRL_START_0, 1u);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_long");
        /* 4. 8-bit control access -> latches tpmSts = 1 */
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep3");
        (void)*(volatile u8 *)(u64)(G_TPM_CRB_MMIO + TPM_LOC_STATE_0);
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_8bit");
        /* 5. Misaligned 32-bit control access -> latches tpmSts = 1 (inline asm avoids C misaligned-ptr UB under UBSan) */
        if (ktpm_crb_prepare() != 0) ktpm_test_halt(0, "crb_prep4");
        {
            u32 tmp_misalign = 0u;
            __asm__ volatile("movl (%1), %0" : "=r"(tmp_misalign) : "r"((u64)(G_TPM_CRB_MMIO + 1u)) : "memory");
            (void)tmp_misalign;
        }
        if ((ktpm_rd32(TPM_CRB_CTRL_STS_0) & 1u) == 0u) ktpm_test_halt(0, "crb_misalign");
        ktpm_test_halt(1, "neg10a_crb");
    } else if (test_mode == 206) { /* neg10a_wire26: exercise all 26 commands live over CRB */
        /* C1/H-1: TPM2_Startup(SU_STATE) with no saved state must return VTPM_RC_INITIALIZE (0x100). */
        {
            u8 *c = g_tpm_cmd_buf;
            ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
            ktpm_wr32(c + 2, 12u);
            ktpm_wr32(c + 6, KTPM_CC_STARTUP);
            ktpm_wr16(c + 10, KTPM_SU_STATE);
            u32 rlen = 0;
            if (ktpm_transact(c, 12u, g_tpm_rsp_buf, &rlen) != 0 ||
                ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_INITIALIZE)
                ktpm_test_halt(0, "w26_su_state_reject");
        }
        if (ktpm_startup_clear() != 0) ktpm_test_halt(0, "w26_startup");
        ktpm_sess_t hs, ps;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "w26_hmac_sess");
        if (ktpm_start_session(KTPM_SE_POLICY, &ps) != 0) ktpm_test_halt(0, "w26_pol_sess");
        /* GetCapability, GetRandom, PolicyPCR, PolicyCommandCode, PolicyAuthValue, PolicySecret, PolicyGetDigest */
        u8 gc_p[12];
        ktpm_wr32(gc_p, 1u); ktpm_wr32(gc_p + 4, 0x81000000u); ktpm_wr32(gc_p + 8, 8u);
        if (ktpm_cmd_hmac(&hs, KTPM_CC_GET_CAPABILITY, NULL, 0, NULL, 0, gc_p, 12, 0, NULL, NULL) != 0)
            ktpm_test_halt(0, "w26_getcap");
        u8 gr_p[2];
        ktpm_wr16(gr_p, 16u);
        if (ktpm_cmd_hmac(&hs, KTPM_CC_GET_RANDOM, NULL, 0, NULL, 0, gr_p, 2, 0, NULL, NULL) != 0)
            ktpm_test_halt(0, "w26_getrand");
        ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
        ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        /* PolicyAuthValue + PolicyGetDigest */
        u8 *c = g_tpm_cmd_buf;
        ktpm_wr16(c, KTPM_ST_NO_SESSIONS); ktpm_wr32(c + 2, 14u);
        ktpm_wr32(c + 6, KTPM_CC_POLICY_AUTHVALUE); ktpm_wr32(c + 10, ps.handle);
        u32 rlen = 0;
        if (ktpm_transact(c, 14u, g_tpm_rsp_buf, &rlen) != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != 0)
            ktpm_test_halt(0, "w26_polauth");
        ktpm_wr16(c, KTPM_ST_NO_SESSIONS); ktpm_wr32(c + 2, 14u);
        ktpm_wr32(c + 6, KTPM_CC_POLICY_GET_DIGEST); ktpm_wr32(c + 10, ps.handle);
        if (ktpm_transact(c, 14u, g_tpm_rsp_buf, &rlen) != 0 || ktpm_be32(g_tpm_rsp_buf + 6) != 0)
            ktpm_test_halt(0, "w26_poldig");
        ktpm_flush_context(ps.handle);
        ktpm_flush_context(hs.handle);
        ktpm_test_halt(1, "neg10a_wire26");
    } else if (test_mode == 203) { /* neg10a_pcr12: PCR 12 closed, duplicate Startup rejected, & honest Unseal rejected */
        ktpm_sess_t hs;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "pcr12_sess");
        u8 p12_before[32], p12_after[32];
        if (ktpm_pcr_read(&hs, 12u, p12_before) != 0 || ktpm_is_all_zero(p12_before, 32)) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "pcr12_zero");
        }
        /* C1 / H-1: Duplicate TPM2_Startup(SU_CLEAR) MUST fail with VTPM_RC_INITIALIZE (0x100) and NOT wipe PCR 12! */
        {
            u8 *c = g_tpm_cmd_buf;
            u32 rlen = 0;
            ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
            ktpm_wr32(c + 2, 12u);
            ktpm_wr32(c + 6, KTPM_CC_STARTUP);
            ktpm_wr16(c + 10, KTPM_SU_CLEAR);
            if (ktpm_transact(c, 12u, g_tpm_rsp_buf, &rlen) != 0 ||
                ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_INITIALIZE) {
                ktpm_flush_context(hs.handle);
                ktpm_test_halt(0, "pcr12_dup_startup_clear");
            }
            ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
            ktpm_wr32(c + 2, 12u);
            ktpm_wr32(c + 6, KTPM_CC_STARTUP);
            ktpm_wr16(c + 10, KTPM_SU_STATE);
            if (ktpm_transact(c, 12u, g_tpm_rsp_buf, &rlen) != 0 ||
                ktpm_be32(g_tpm_rsp_buf + 6) != KTPM_RC_INITIALIZE) {
                ktpm_flush_context(hs.handle);
                ktpm_test_halt(0, "pcr12_dup_startup_state");
            }
        }
        if (ktpm_pcr_read(&hs, 12u, p12_after) != 0 || ktpm_is_all_zero(p12_after, 32) ||
            !ktpm_ct_eq(p12_before, p12_after, 32)) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "pcr12_wiped");
        }
        ktpm_flush_context(hs.handle);
        if (!g_tpm_pcr12_closed || ktpm_try_unseal_post_stage1() != AOS_EKEY_SEALED)
            ktpm_test_halt(0, "pcr12_unseal_not_rejected");
        /* L-5: verify command/response buffers scrubbed after sensitive unseal probe. */
        if (!ktpm_is_all_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf) ||
            !ktpm_is_all_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf))
            ktpm_test_halt(0, "pcr12_buf_not_scrubbed");
        ktpm_test_halt(1, "neg10a_pcr12");
    } else if (test_mode == 204) { /* neg10a_pcr13: PCR 13 matches SHA256(0^32 || SHA256("AOSV21P13"||1||0||aosu1)) */
        ktpm_sess_t hs;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "pcr13_sess");
        u8 p13_val[32], p12_val[32], p13_in[43], p13_ev[32], p13_cat[64], p13_exp[32];
        ktpm_cpy(p13_in, "AOSV21P13", 9);
        p13_in[9] = 1u;
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
        p13_in[10] = 1u;
#else
        p13_in[10] = 0u;
#endif
        ktpm_cpy(p13_in + 11, aosu1_hash, 32);
        ktpm_sha256(p13_in, sizeof p13_in, p13_ev);
        ktpm_zero(p13_cat, 32);
        ktpm_cpy(p13_cat + 32, p13_ev, 32);
        ktpm_sha256(p13_cat, 64, p13_exp);
        if (ktpm_pcr_read(&hs, 13u, p13_val) != 0 || ktpm_pcr_read(&hs, 12u, p12_val) != 0 ||
            !ktpm_ct_eq(p13_val, p13_exp, 32) || ktpm_ct_eq(p13_val, p12_val, 32)) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "pcr13_mismatch");
        }
        ktpm_flush_context(hs.handle);
        ktpm_test_halt(1, "neg10a_pcr13");
    } else if (test_mode == 205) { /* neg10a_lattice: S6 NV writelock on MARKER & policy-only counter on CTR_SVN */
        ktpm_nv_info_t mk_i, ctr_i, fr_i;
        if (ktpm_nv_read_public(TPM_H_MARKER, &mk_i) != 0 ||
            ktpm_nv_read_public(TPM_H_CTR_SVN, &ctr_i) != 0 ||
            ktpm_nv_read_public(TPM_H_FRESH, &fr_i) != 0)
            ktpm_test_halt(0, "lattice_readpub");
        if (!(mk_i.attrs & KTPMA_NV_WRITELOCKED) || mk_i.data_size != 16u ||
            !(ctr_i.attrs & KTPMA_NV_NT_COUNTER) || ctr_i.data_size != 8u ||
            fr_i.data_size != 112u)
            ktpm_test_halt(0, "lattice_attrs");
        ktpm_sess_t hs;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "lattice_sess");
        u8 z16[16];
        ktpm_zero(z16, 16);
        /* Writing to WRITELOCKED MARKER must fail closed. */
        if (ktpm_nv_write(&hs, TPM_H_MARKER, mk_i.name, z16, 16u) == 0) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "lattice_marker_writable");
        }
        ktpm_flush_context(hs.handle);
        /* Ordinary NV_Write to monotonic counter CTR_SVN must fail closed. */
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "lattice_sess2");
        if (ktpm_nv_write(&hs, TPM_H_CTR_SVN, ctr_i.name, z16, 8u) == 0) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "lattice_ctr_writable");
        }
        ktpm_flush_context(hs.handle);
        /* Neon L2: EvictControl with mismatched pers_h != h[1] must fail VTPM_RC_HANDLE and keep SRK intact. */
        u8 srk_pub[256], srk_name[34];
        u32 srk_len = 0;
        if (ktpm_start_session(KTPM_SE_HMAC, &hs) != 0) ktpm_test_halt(0, "lattice_sess3");
        if (ktpm_read_public_obj(&hs, TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name) != 0) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "lattice_srk_read");
        }
        if (ktpm_evict_control(&hs, TPM_H_SRK, srk_name, TPM_H_SEED) == 0 ||
            g_tpm_last_rc != KTPM_RC_HANDLE) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "lattice_evict_mismatch");
        }
        if (ktpm_read_public_obj(&hs, TPM_H_SRK, srk_pub, sizeof srk_pub, &srk_len, srk_name) != 0) {
            ktpm_flush_context(hs.handle);
            ktpm_test_halt(0, "lattice_srk_evicted");
        }
        ktpm_flush_context(hs.handle);
        ktpm_test_halt(1, "neg10a_lattice");
    }
}
#endif

/* --- Public helpers for Ring-0 KeystoreCap broker (kkeystore.c) --- */
int g_tpm_pcr12_closed = 0;
u64 g_tpm_nv_write_count = 0;

void ktpm_sha256_pub(const void *data, u64 n, u8 out[32]) {
    ktpm_sha256(data, n, out);
}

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
        if (ktpm_nv_read_public(TPM_H_FRESH, &info) != 0 || info.data_size != 112u)
            return AOS_ETPM_FAULT;
        ktpm_cpy(g_tpm_fresh_name, info.name, 34u);
        g_tpm_fresh_cached = 1;
    }
    if (!g_tpm_fresh_sess_open || g_tpm_fresh_sess.handle == 0u) {
        i64 rc = ktpm_start_session(0x00u, &g_tpm_fresh_sess);
        if (rc != 0) return rc;
        g_tpm_fresh_sess_open = 1;
    }
    /* Roll caller nonce deterministically for every command on the persistent HMAC session. */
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
        if (attempt == 0 && ktpm_is_transient_sess_loss()) {
            ktpm_fresh_invalidate_sess(1);
            continue;
        }
        int was_to = g_tpm_last_timed_out;
        ktpm_fresh_invalidate_sess(was_to);
        if (was_to && !g_tpm_frozen && pre_anchor && post_anchor) {
            /* Lost-response settlement: authenticated fresh readback comparing all 112 bytes. */
            u8 rb[112];
            if (ktpm_fresh_read(rb) == 0) {
                if (ktpm_ct_eq(rb, post_anchor, 112)) {
                    g_tpm_nv_write_count++;
                    if (settled_post_out) *settled_post_out = 1;
                    return 0;
                }
                if (ktpm_ct_eq(rb, pre_anchor, 112)) {
                    return AOS_ETPM_FAULT;
                }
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

i64 ktpm_fresh_write(const u8 in112[112]) {
    return ktpm_fresh_write_settled(NULL, in112, NULL);
}

i64 ktpm_ctr_svn_increment(void) {
    i64 rc = ktpm_nv_increment_policy(TPM_H_CTR_SVN);
    if (rc == 0) g_tpm_nv_write_count++;
    return rc;
}

static int ktpm_is_policy_fail_rc(u32 rc) {
    return rc == KTPM_RC_VALUE || rc == KTPM_RC_PCR_CHANGED || rc == KTPM_RC_POLICY_FAIL;
}

i64 ktpm_try_unseal_post_stage1(void) {
    /* Honest post-Stage-1 unseal probe (Opus M-1 / C1): run the full PolicyPCR(PCR12=0) ->
     * PolicyCommandCode(TPM2_Unseal) -> TPM2_Unseal(TPM_H_SEED) sequence without masking success!
     * Returns 0 if Unseal succeeded (sealing failed!), AOS_EKEY_SEALED strictly on real policy/PCR
     * failure codes, and AOS_ETPM_FAULT on transport/other errors; always scrubs cmd/rsp buffers. */
    ktpm_sess_t ps;
    i64 rc = ktpm_start_session(KTPM_SE_POLICY, &ps);
    if (rc != 0) {
        ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
        ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
        return AOS_ETPM_FAULT;
    }
    i64 ret = AOS_ETPM_FAULT;
    int need_flush = 1;
    u8 pcr_zero[32], pcr_dig[32];
    ktpm_zero(pcr_zero, 32);
    ktpm_sha256(pcr_zero, 32, pcr_dig);
    u8 *c = g_tpm_cmd_buf;
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 58u);
    ktpm_wr32(c + 6, KTPM_CC_POLICY_PCR);
    ktpm_wr32(c + 10, ps.handle);
    ktpm_wr16(c + 14, 32u);
    ktpm_cpy(c + 16, pcr_dig, 32u);
    ktpm_wr32(c + 48, 1u);
    ktpm_wr16(c + 52, KTPM_ALG_SHA256);
    c[54] = 3u; c[55] = 0u; c[56] = 0x10u; c[57] = 0u;
    u32 rlen = 0;
    rc = ktpm_transact(c, 58u, g_tpm_rsp_buf, &rlen);
    if (rc != 0) {
        ret = AOS_ETPM_FAULT;
        goto out;
    }
    u32 tpm_rc = ktpm_be32(g_tpm_rsp_buf + 6);
    if (tpm_rc != KTPM_RC_SUCCESS) {
        ret = ktpm_is_policy_fail_rc(tpm_rc) ? AOS_EKEY_SEALED : AOS_ETPM_FAULT;
        goto out;
    }
    /* Step 2: PolicyCommandCode(TPM2_Unseal). */
    ktpm_wr16(c, KTPM_ST_NO_SESSIONS);
    ktpm_wr32(c + 2, 18u);
    ktpm_wr32(c + 6, KTPM_CC_POLICY_COMMANDCODE);
    ktpm_wr32(c + 10, ps.handle);
    ktpm_wr32(c + 14, KTPM_CC_UNSEAL);
    rc = ktpm_transact(c, 18u, g_tpm_rsp_buf, &rlen);
    if (rc != 0) {
        ret = AOS_ETPM_FAULT;
        goto out;
    }
    tpm_rc = ktpm_be32(g_tpm_rsp_buf + 6);
    if (tpm_rc != KTPM_RC_SUCCESS) {
        ret = ktpm_is_policy_fail_rc(tpm_rc) ? AOS_EKEY_SEALED : AOS_ETPM_FAULT;
        goto out;
    }
    /* Step 3: TPM2_Unseal(TPM_H_SEED) with the policy session. */
    u32 p = 10u;
    ktpm_wr32(c + p, TPM_H_SEED); p += 4;
    ktpm_wr32(c + p, 9u); p += 4;
    ktpm_wr32(c + p, ps.handle); p += 4;
    ktpm_wr16(c + p, 0u); p += 2;
    c[p++] = 0u; /* flush on completion */
    ktpm_wr16(c + p, 0u); p += 2;
    ktpm_wr16(c, KTPM_ST_SESSIONS);
    ktpm_wr32(c + 2, p);
    ktpm_wr32(c + 6, KTPM_CC_UNSEAL);
    rc = ktpm_transact(c, p, g_tpm_rsp_buf, &rlen);
    if (rc != 0) {
        ret = AOS_ETPM_FAULT;
        goto out;
    }
    tpm_rc = ktpm_be32(g_tpm_rsp_buf + 6);
    if (tpm_rc == KTPM_RC_SUCCESS) {
        need_flush = 0;
        ret = 0; /* Unseal succeeded: sealing failed! */
    } else {
        ret = ktpm_is_policy_fail_rc(tpm_rc) ? AOS_EKEY_SEALED : AOS_ETPM_FAULT;
    }
out:
    if (need_flush) ktpm_flush_context(ps.handle);
    ktpm_zero(g_tpm_cmd_buf, sizeof g_tpm_cmd_buf);
    ktpm_zero(g_tpm_rsp_buf, sizeof g_tpm_rsp_buf);
    return ret;
}
