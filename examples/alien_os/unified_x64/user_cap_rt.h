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
_Static_assert(sizeof(struct cap_ipc_env) == 72 && sizeof(struct dom_ident_out) == 136 &&
                   offsetof(struct dom_ident_out, dep_count) == 32 && offsetof(struct dom_ident_out, deps) == 40 &&
                   sizeof(struct svc_ready_obs) == 104 && offsetof(struct svc_ready_obs, deps) == 8 &&
                   U_HEAP == 0x40100000ull && U_DMA == 0x40190000ull &&
                   SYS_MEM_ALLOC_PAGES == 0 && SYS_MEM_UNMAP == 1 && SYS_DMA_ALLOC_PINNED == 2 &&
                   SYS_CAP_INSPECT == 5 && SYS_IRQ_REGISTER == 11 && SYS_IRQ_ACK == 12 &&
                   SYS_CLOCK_NS == 13 && SYS_YIELD == 14 && SYS_CONSOLE_WRITE == 15 &&
                   SYS_IRQ_WAIT == 17 && SYS_BLK_IO == 19 && SYS_CAP32_OP == 20 && SYS_GPU_COMMIT == 21 &&
                   SYS_INP_RECV == 22 && SYS_DOM_IDENT == 23 && SYS_DOMAIN_SPAWN_CERT == 25 &&
                   SYS_SVC_READY == 26 && DOM_KERNEL == 1u && DOM_FILES == 3u && DOM_ALIEN_PIC == 6u &&
                   DOM_PROBE == 9u && DOM_ALIEN_AI == 13u && DOM_DISPLAY == 14u &&
                   DOM_BLK_DRV == 40u && DOM_NIC_DRV == 46u,
               "Ring-3 ABI constants mismatch with capstone_uapp/usvc/disp_leaves.aln");
extern i64 uapp_leaf_build_ipc_env(u8 *pg, i64 pglen, const u8 *pl, i64 plen, const u8 *hdr, i64 hlen);
extern i64 uapp_leaf_ident_check(const u8 *id, i64 ilen, i64 target_dom, i64 mode);
extern i64 uapp_leaf_files_enc_commit_sp(u8 *o, i64 olen, const u8 *sp3, i64 slen, const u8 *pm, i64 plen);
extern i64 uapp_leaf_files_parse_sb(const u8 *sb, i64 slen, u8 *out, i64 olen);
extern i64 uapp_leaf_files_replay_check(const u8 *frame, i64 flen, u8 *st, i64 slen, u8 *ckpt, i64 clen);
extern i64 uapp_leaf_files_check_policy_hdr(const u8 *pi, i64 pilen, const u8 *digs, i64 dlen, const u8 *hashes, i64 hlen);
extern i64 uapp_leaf_files_pack_mut_plan(u8 *plan, i64 plen, const u8 *meta, i64 mlen, const u8 *rep, i64 rlen);
extern i64 uapp_leaf_files_check_sealed(const u8 *meta, i64 mlen, const u8 *row, i64 rlen);
extern i64 uapp_leaf_files_verify_core(const u8 *core, i64 clen, const u8 *rows, i64 rlen, i64 nrows);
extern i64 uapp_leaf_fill_svc_obs(u8 *obs, i64 olen, const u8 *id, i64 ilen, const u8 *extra32, i64 elen);
extern i64 uapp_leaf_err_map(i64 kind, i64 code, i64 outcome);
extern i64 uapp_leaf_files_eval_obj(const u8 *core, i64 clen, const u8 *meta, i64 mlen, u8 *io, i64 iolen);

typedef i64 (*uapp_step_fn)(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

/* Fail-closed Ring-3 pointer allowlist: state buffer, U_HEAP, U_DMA, or kernel-received U_MOVE slot. */
static inline int uapp_range_ok(uintptr_t addr, size_t n, uintptr_t st_base, size_t st_len, u32 rx_mask) {
    if (n == 0) return 1;
    if (addr + n < addr) return 0;
    if (addr >= st_base && addr <= st_base + st_len && n <= (st_base + st_len) - addr) return 1;
    if (addr >= (uintptr_t)U_HEAP && addr < (uintptr_t)U_HEAP_END && n <= (uintptr_t)U_HEAP_END - addr) return 1;
    if (addr >= (uintptr_t)U_DMA && addr < (uintptr_t)U_DMA_END && n <= (uintptr_t)U_DMA_END - addr) return 1;
    if (addr >= (uintptr_t)U_MOVE && addr < (uintptr_t)U_MOVE_END) {
        u32 slot = (u32)((addr - (uintptr_t)U_MOVE) >> 12);
        uintptr_t slot_end = (uintptr_t)U_MOVE + ((uintptr_t)(slot + 1u) << 12);
        if (slot < 16u && (rx_mask & (1u << slot)) != 0u && n <= slot_end - addr) return 1;
    }
    return 0;
}

/* Shared Ring-3 effect-handler trampoline driving MIR-verified Typed Alien-S service state machines. */
static inline i64 uapp_run_machine(uapp_step_fn step, u8 *st, i64 sl, u64 a0, u64 a1, u64 a2) {
    u64 io[16] = {a0, a1, a2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    u32 rx_mask = 0;
    uintptr_t st_base = (uintptr_t)st;
    size_t st_len = sl > 0 ? (size_t)sl : 0;
    for (;;) {
        u8 *mem = st;
        i64 mlen = 0;
        if (io[11] != 0) {
            if ((i64)io[12] < 0 || !uapp_range_ok((uintptr_t)io[11], (size_t)io[12], st_base, st_len, rx_mask))
                return AOS_EFAULT;
            mem = (u8 *)(uintptr_t)io[11];
            mlen = (i64)io[12];
        }
        i64 act = step(st, sl, (u8 *)io, sizeof io, mem, mlen);
        if (act == 0) return (i64)io[0];
        if (act == 1) {
            i64 r = sys6((i64)io[0], io[1], io[2], io[3], io[4], io[5]);
            io[6] = (u64)r;
            if ((i64)io[0] == SYS_MEM_UNMAP && r > 0 && (io[1] & 4095ull) == 0) {
                u64 u_lo = io[1];
                u64 u_hi = u_lo + ((u64)r << 12);
                if (u_lo >= U_MOVE && u_lo < U_MOVE_END) {
                    u32 base = (u32)((u_lo - U_MOVE) >> 12);
                    for (i64 k = 0; k < r && base + (u32)k < 16u; ++k) rx_mask &= ~(1u << (base + (u32)k));
                }
                if (io[11] >= u_lo && io[11] < u_hi) {
                    io[11] = 0;
                    io[12] = 0;
                }
            }
        } else if (act == 2) {
            io[6] = (u64)cap_sys_send(io[0], io[1], io[2], io[3], &io[7]);
        } else if (act == 3) {
            i64 r = cap_sys_recv((int)io[0], &io[7], &io[8], &io[9], &io[10]);
            io[6] = (u64)r;
            if (r >= 0 && io[8] >= U_MOVE && io[8] < U_MOVE_END && (io[8] & 4095ull) == 0)
                rx_mask |= (1u << (u32)((io[8] - U_MOVE) >> 12));
        } else if (act == 4) {
            io[6] = (u64)cap_sys_floor(io[0], io[1], &io[7]);
        } else if (act == 5) {
            io[6] = (u64)cap_sys_keystore(io[0], io[1], io[2], io[3], &io[7]);
        } else if (act == 6) {
            for (int p = 0; p < 512; ++p) __asm__ volatile("pause");
            (void)sys0(SYS_YIELD);
        } else if (act == 7) {
            if (!uapp_range_ok((uintptr_t)io[0], (size_t)io[2], st_base, st_len, rx_mask) ||
                !uapp_range_ok((uintptr_t)io[1], (size_t)io[2], st_base, st_len, rx_mask))
                return AOS_EFAULT;
            u_memcpy((void *)(uintptr_t)io[0], (const void *)(uintptr_t)io[1], (size_t)io[2]);
        } else if (act == 8) {
            if (!uapp_range_ok((uintptr_t)io[0], (size_t)io[2], st_base, st_len, rx_mask))
                return AOS_EFAULT;
            u_memset((void *)(uintptr_t)io[0], (u8)io[1], (size_t)io[2]);
        } else if (act != 9) {
            return AOS_EINVAL;
        }
    }
}

static inline u64 uapp_fill_ipc_env(u64 page_va, const struct dom_ident_out *id, u16 op, u16 err, u16 is_rep,
                                    u64 cap32_h, u64 arg0, u64 arg1, u64 arg3, const u8 *pl, u16 plen) {
    u64 hdr[7] = {(u64)op | ((u64)err << 16) | ((u64)is_rep << 32), (u32)id->dom_id, id->dom_gen, cap32_h, arg0, arg1, arg3};
    i64 r = uapp_leaf_build_ipc_env((u8 *)(uintptr_t)page_va, 4096, pl ? pl : (const u8 *)hdr,
                                    pl ? (i64)plen : 0, (const u8 *)hdr, sizeof hdr);
    return r < 0 ? 0ull : (u64)r;
}

#endif
