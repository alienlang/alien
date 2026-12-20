/* Freestanding Ring-3 Capstone syscall wrappers and byte helpers (general-regs-only). */
#ifndef ALIENOS_USER_CAP_RT_H
#define ALIENOS_USER_CAP_RT_H

#include "user_rt.h"
#include "capstone_ipc.h"

typedef uint16_t u16;
#define sys5(n, a, b, c, d, e) sys6((n), (a), (b), (c), (d), (e))

static inline void u_memset(void *dst, u8 val, size_t n) {
    u8 *p = (u8 *)dst;
    for (size_t i = 0; i < n; ++i) p[i] = val;
}
static inline void u_memcpy(void *dst, const void *src, size_t n) {
    u8 *d = (u8 *)dst;
    const u8 *s = (const u8 *)src;
    for (size_t i = 0; i < n; ++i) d[i] = s[i];
}
static inline int u_memeq(const void *a, const void *b, size_t n) {
    const u8 *x = (const u8 *)a, *y = (const u8 *)b;
    u8 diff = 0;
    for (size_t i = 0; i < n; ++i) diff |= (u8)(x[i] ^ y[i]);
    return diff == 0;
}
static inline uint16_t u_g16(const u8 *p, size_t o) { return (uint16_t)(p[o] | ((uint16_t)p[o + 1] << 8)); }
static inline u32 u_g32(const u8 *p, size_t o) {
    return (u32)p[o] | ((u32)p[o + 1] << 8) | ((u32)p[o + 2] << 16) | ((u32)p[o + 3] << 24);
}
static inline u64 u_g64(const u8 *p, size_t o) { return (u64)u_g32(p, o) | ((u64)u_g32(p, o + 4) << 32); }
static inline void u_p16(u8 *p, size_t o, uint16_t v) {
    p[o] = (u8)(v & 0xff);
    p[o + 1] = (u8)(v >> 8);
}
static inline void u_p32(u8 *p, size_t o, u32 v) {
    p[o] = (u8)(v & 0xff);
    p[o + 1] = (u8)((v >> 8) & 0xff);
    p[o + 2] = (u8)((v >> 16) & 0xff);
    p[o + 3] = (u8)(v >> 24);
}
static inline void u_p64(u8 *p, size_t o, u64 v) {
    u_p32(p, o, (u32)v);
    u_p32(p, o + 4, (u32)(v >> 32));
}

static inline i64 cap_sys_send(u64 cap, u64 msg, u64 page_va, u64 rtok, u64 *out_tok) {
    register u64 r10 __asm__("r10") = rtok;
    u64 rdx = page_va;
    i64 ret;
    __asm__ volatile("syscall"
                     : "=a"(ret), "+d"(rdx)
                     : "a"((i64)SYS_IPC_SEND_MOVE), "D"(cap), "S"(msg), "r"(r10)
                     : "rcx", "r11", "r8", "r9", "memory");
    if (out_tok) *out_tok = rdx;
    return ret;
}

/* SYS_IPC_SEND_MOVE carrying a Files reply policy descriptor in R8 (interpreted by the kernel for Files replies only). */
static inline i64 cap_sys_send_desc(u64 cap, u64 msg, u64 page_va, u64 rtok, u64 desc) {
    register u64 r10 __asm__("r10") = rtok;
    register u64 r8 __asm__("r8") = desc;
    u64 rdx = page_va;
    i64 ret;
    __asm__ volatile("syscall"
                     : "=a"(ret), "+d"(rdx), "+r"(r8)
                     : "a"((i64)SYS_IPC_SEND_MOVE), "D"(cap), "S"(msg), "r"(r10)
                     : "rcx", "r11", "r9", "memory");
    return ret;
}

static inline i64 cap_sys_recv(int wait, u64 *out_rdx, u64 *out_page, u64 *out_src_gen, u64 *out_rtok) {
    register u64 r8 __asm__("r8") = 0;
    register u64 r9 __asm__("r9") = 0;
    register u64 r10 __asm__("r10") = 0;
    u64 rdx = 0;
    i64 ret;
    __asm__ volatile("syscall"
                     : "=a"(ret), "+d"(rdx), "+r"(r8), "+r"(r9), "+r"(r10)
                     : "a"((i64)(wait ? SYS_IPC_WAIT : SYS_IPC_RECV)), "D"((u64)CAP_SELF)
                     : "rcx", "r11", "rsi", "memory");
    if (out_rdx) *out_rdx = rdx;
    if (out_page) *out_page = r8;
    if (out_src_gen) *out_src_gen = r9;
    if (out_rtok) *out_rtok = r10;
    return ret;
}

/* V2.1 SYS_KEYSTORE_OP (27) opcodes, flags, outcomes & init->files attach IPC opcode. */
#define KS_OP_COUNTER_READ      1u
#define KS_OP_COUNTER_ADVANCE   2u
#define KS_OP_CAP_MINT          3u
#define KS_OP_CAP_REVOKE        4u
#define KS_OP_AOSK_RECONCILE    5u
#define KS_OP_AOSK_RESERVE      6u
#define KS_OP_AOSK_SEAL_BLOCK   7u
#define KS_OP_AOSK_UNSEAL_BLOCK 8u
#define KS_OP_AOSK_STAGE_ROOT   9u
#define KS_OP_AOSK_COMMIT       10u
#define KS_OP_AOSK_ABORT        11u
#define KS_OP_AOSK_GENESIS      12u
#define KS_OP_AOSK_ATTACH_READ  13u

#define KS_OP_MASK_R3 ((1u << 5) | (1u << 6) | (1u << 7) | (1u << 8) | \
                       (1u << 9) | (1u << 10) | (1u << 11) | (1u << 12) | (1u << 13))

#define BOOT_OK               0u
#define BOOT_ERR_CLEAN        1u
#define BOOT_ERR_INDET        2u
#define BOOT_COMMITTED_REPAIR 3u

static inline i64 cap_sys_floor(u64 cap, u64 op, u64 *out_outcome) {
    u64 rdx = 0;
    i64 ret;
    __asm__ volatile("syscall"
                     : "=a"(ret), "+d"(rdx)
                     : "a"((i64)SYS_FLOOR_OP), "D"(cap), "S"(op)
                     : "rcx", "r11", "r8", "r9", "r10", "memory");
    if (out_outcome) *out_outcome = rdx;
    return ret;
}

static inline i64 cap_sys_keystore(u64 ks_cap, u64 op, u64 buf_va, u64 buf_len, u64 *out_outcome) {
    register u64 r10 __asm__("r10") = 0;
    register u64 r8 __asm__("r8") = buf_va;
    register u64 r9 __asm__("r9") = buf_len;
    u64 rdx = 0;
    i64 ret;
    __asm__ volatile("syscall"
                     : "=a"(ret), "+d"(rdx)
                     : "a"((i64)SYS_KEYSTORE_OP), "D"(ks_cap), "S"(op), "r"(r10), "r"(r8), "r"(r9)
                     : "rcx", "r11", "memory");
    if (out_outcome) *out_outcome = rdx;
    return ret;
}

/* Freestanding Typed Alien-S Ring-3 service utility leaves (capstone_uapp_leaves.aln). */
_Static_assert(sizeof(struct cap_ipc_env) == 72, "cap_ipc_env ABI mismatch with capstone_uapp_leaves.aln");
_Static_assert(sizeof(struct dom_ident_out) == 136 && offsetof(struct dom_ident_out, dep_count) == 32 &&
                   offsetof(struct dom_ident_out, deps) == 40 && sizeof(struct svc_ready_obs) == 104 &&
                   offsetof(struct svc_ready_obs, deps) == 8,
               "dom_ident_out/svc_ready_obs ABI mismatch with capstone_uapp_leaves.aln");
extern i64 uapp_leaf_build_ipc_env(u8 *pg, i64 pglen, const u8 *pl, i64 plen, const u8 *hdr, i64 hlen);
extern i64 uapp_leaf_ident_check(const u8 *id, i64 ilen, i64 target_dom, i64 mode);
extern i64 uapp_leaf_build_ks_mint_r3(u8 *mb, i64 mlen);
extern i64 uapp_leaf_build_fs_name_req(u8 *pl, i64 plen, const u8 *name, i64 nlen, i64 sid);
extern i64 uapp_leaf_check_fs_read_rep(const u8 *pg, i64 pglen, const u8 *want, i64 wlen);
extern i64 uapp_leaf_build_pic_dl(u8 *dl, i64 dlen, i64 green);
extern i64 uapp_leaf_build_pic_consent_req(u8 *creq, i64 clen, i64 gtok);
extern i64 uapp_leaf_build_pic_net_req(u8 *nreq, i64 nlen, i64 cap32_h);
extern i64 uapp_leaf_check_pic_rcpt(const u8 *pg, i64 pglen, i64 rep_msg);
extern i64 uapp_leaf_build_pic_export_req(u8 *pl, i64 plen, i64 seq);
extern i64 uapp_leaf_files_enc_commit_sp(u8 *o, i64 olen, const u8 *sp3, i64 slen, const u8 *pm, i64 plen);
extern i64 uapp_leaf_files_parse_sb(const u8 *sb, i64 slen, u8 *out, i64 olen);
extern i64 uapp_leaf_disp_build_ticket(u8 *treq, i64 tlen, u8 *nreq, i64 nlen, const u8 *p, i64 plen);
extern i64 uapp_leaf_disp_gesture_valid(const u8 *inp, i64 ilen, const u8 *p, i64 plen);
extern i64 uapp_leaf_init_build_create_req(u8 *out, i64 olen, const u8 *name, i64 nlen, const u8 *data, i64 dlen);
extern i64 uapp_leaf_files_replay_check(const u8 *frame, i64 flen, u8 *st, i64 slen, u8 *ckpt, i64 clen);
extern i64 uapp_leaf_files_eff_policy(const u8 *meta, i64 mlen, const u8 *fp, i64 flen, u8 *out, i64 olen);
extern i64 uapp_leaf_disp_step_consent(const u8 *ev, i64 elen, u8 *st, i64 slen);
extern i64 uapp_leaf_files_check_policy_hdr(const u8 *pi, i64 pilen, const u8 *digs, i64 dlen, const u8 *hashes, i64 hlen);
extern i64 uapp_leaf_files_pack_mut_plan(u8 *plan, i64 plen, const u8 *meta, i64 mlen, const u8 *rep, i64 rlen);
extern i64 uapp_leaf_disp_check_consent(const u8 *pl, i64 plen, const u8 *eg, i64 elen);
extern i64 uapp_leaf_init_parse_stat_rep(const u8 *pg, i64 pglen, u8 *out, i64 olen);
extern i64 uapp_leaf_files_check_sealed(const u8 *meta, i64 mlen, const u8 *row, i64 rlen);
extern i64 uapp_leaf_files_verify_core(const u8 *core, i64 clen, const u8 *rows, i64 rlen, i64 nrows);
extern i64 uapp_leaf_fill_svc_obs(u8 *obs, i64 olen, const u8 *id, i64 ilen, const u8 *extra32, i64 elen);
extern i64 uapp_leaf_pic_parse_consent(const u8 *pg, i64 pglen, u8 *out, i64 olen);
extern i64 uapp_leaf_disp_check_env(const u8 *pg, i64 pglen, i64 op, i64 plen);

static inline u64 uapp_fill_ipc_env(u64 page_va, const struct dom_ident_out *id, u16 op, u16 err, u16 is_rep,
                                    u64 cap32_h, u64 arg0, u64 arg1, u64 arg3, const u8 *pl, u16 plen) {
    u8 hdr[56];
    u_memset(hdr, 0, sizeof hdr);
    u_p16(hdr, 0, op);
    u_p16(hdr, 2, err);
    u_p16(hdr, 4, is_rep);
    u_p32(hdr, 8, (u32)id->dom_id);
    u_p64(hdr, 16, id->dom_gen);
    u_p64(hdr, 24, cap32_h);
    u_p64(hdr, 32, arg0);
    u_p64(hdr, 40, arg1);
    u_p64(hdr, 48, arg3);
    i64 r = uapp_leaf_build_ipc_env((u8 *)(uintptr_t)page_va, 4096, pl ? pl : hdr,
                                    pl ? (i64)plen : 0, hdr, sizeof hdr);
    return r < 0 ? 0ull : (u64)r;
}

#endif
