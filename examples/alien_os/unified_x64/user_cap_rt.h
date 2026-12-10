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

#define OP_FS_ATTACH_KEYSTORE 0x0107u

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

#endif
