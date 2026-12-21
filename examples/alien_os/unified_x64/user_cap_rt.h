/* Freestanding Ring-3 Capstone syscall wrappers and byte helpers (general-regs-only). */
#ifndef ALIENOS_USER_CAP_RT_H
#define ALIENOS_USER_CAP_RT_H

#include "user_rt.h"
#include "capstone_ipc.h"

typedef uint16_t u16;
#define sys5(n, a, b, c, d, e) sys6((n), (a), (b), (c), (d), (e))

extern i64 uapp2_mem_op(u8 *a, i64 al, const u8 *b, i64 bl, i64 op_arg);
static inline void u_memset(void *d, u8 v, size_t n) { (void)uapp2_mem_op((u8 *)d, (i64)n, 0, 0, (i64)((u64)v << 8)); }
static inline void u_memcpy(void *d, const void *s, size_t n) { (void)uapp2_mem_op((u8 *)d, (i64)n, (const u8 *)s, (i64)n, 1); }
static inline int u_memeq(const void *a, const void *b, size_t n) { return (int)uapp2_mem_op((u8 *)a, (i64)n, (const u8 *)b, (i64)n, 2); }
static inline uint16_t u_g16(const u8 *p, size_t o) { uint16_t v; u_memcpy(&v, p + o, 2); return v; }
static inline u32 u_g32(const u8 *p, size_t o) { u32 v; u_memcpy(&v, p + o, 4); return v; }
static inline u64 u_g64(const u8 *p, size_t o) { u64 v; u_memcpy(&v, p + o, 8); return v; }
static inline void u_p16(u8 *p, size_t o, uint16_t v) { u_memcpy(p + o, &v, 2); }
static inline void u_p32(u8 *p, size_t o, u32 v) { u_memcpy(p + o, &v, 4); }
static inline void u_p64(u8 *p, size_t o, u64 v) { u_memcpy(p + o, &v, 8); }

/* Generic Ring-3 SYSCALL returning RAX and optional secondary output in RDX. */
static inline i64 cap_sys_rdx(i64 nr, u64 a, u64 b, u64 c, u64 d, u64 e, u64 f, u64 *out_rdx) {
    register u64 r10 __asm__("r10") = d;
    register u64 r8 __asm__("r8") = e;
    register u64 r9 __asm__("r9") = f;
    u64 rdx = c;
    i64 ret;
    __asm__ volatile("syscall"
                     : "=a"(ret), "+d"(rdx), "+r"(r8), "+r"(r9)
                     : "a"(nr), "D"(a), "S"(b), "r"(r10)
                     : "rcx", "r11", "memory");
    if (out_rdx) *out_rdx = rdx;
    return ret;
}
static inline i64 cap_sys_send(u64 cap, u64 msg, u64 page_va, u64 rtok, u64 *out_tok) {
    return cap_sys_rdx((i64)SYS_IPC_SEND_MOVE, cap, msg, page_va, rtok, 0, 0, out_tok);
}
static inline i64 cap_sys_send_desc(u64 cap, u64 msg, u64 page_va, u64 rtok, u64 desc) {
    return cap_sys_rdx((i64)SYS_IPC_SEND_MOVE, cap, msg, page_va, rtok, desc, 0, 0);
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
    return cap_sys_rdx((i64)SYS_FLOOR_OP, cap, op, 0, 0, 0, 0, out_outcome);
}
static inline i64 cap_sys_keystore(u64 ks_cap, u64 op, u64 buf_va, u64 buf_len, u64 *out_outcome) {
    return cap_sys_rdx((i64)SYS_KEYSTORE_OP, ks_cap, op, 0, 0, buf_va, buf_len, out_outcome);
}

/* Freestanding Typed Alien-S Ring-3 service utility leaves (capstone_uapp_leaves.aln). */
_Static_assert(sizeof(struct cap_ipc_env) == 72 && sizeof(struct dom_ident_out) == 136 &&
                   offsetof(struct dom_ident_out, dep_count) == 32 && offsetof(struct dom_ident_out, deps) == 40 &&
                   sizeof(struct svc_ready_obs) == 104 && offsetof(struct svc_ready_obs, deps) == 8 &&
                   U_HEAP == 0x40100000ull && U_HEAP_END == 0x40180000ull && U_MOVE == 0x40180000ull &&
                   U_MOVE_END == 0x40190000ull && U_DMA == 0x40190000ull && U_DMA_END == 0x401a0000ull &&
                   SYS_MEM_ALLOC_PAGES == 0 && SYS_MEM_UNMAP == 1 && SYS_DMA_ALLOC_PINNED == 2 &&
                   SYS_CAP_INSPECT == 5 && SYS_IRQ_REGISTER == 11 && SYS_IRQ_ACK == 12 &&
                   SYS_CLOCK_NS == 13 && SYS_YIELD == 14 && SYS_CONSOLE_WRITE == 15 &&
                   SYS_IRQ_WAIT == 17 && SYS_BLK_IO == 19 && SYS_CAP32_OP == 20 && SYS_GPU_COMMIT == 21 &&
                   SYS_INP_RECV == 22 && SYS_DOM_IDENT == 23 && SYS_DOMAIN_SPAWN_CERT == 25 &&
                   SYS_SVC_READY == 26 && DOM_KERNEL == 1u && DOM_FILES == 3u && DOM_ALIEN_PIC == 6u &&
                   DOM_PROBE == 9u && DOM_ALIEN_AI == 13u && DOM_DISPLAY == 14u &&
                   DOM_BLK_DRV == 40u && DOM_NIC_DRV == 46u,
               "Ring-3 ABI constants mismatch with capstone_uapp/usvc/disp_leaves.aln");
typedef i64 (*uapp_step_fn)(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);
extern i64 uapp2_rt_guard(u8 *io, i64 il, u8 *meta, i64 ml);

/* Shared Ring-3 effect-handler trampoline driving MIR-verified Typed Alien-S service state machines
 * with fail-closed pointer/rx_mask validation in Typed Alien-S (capstone_uapp2_leaves.aln). */
static inline i64 uapp_run_machine(uapp_step_fn step, u8 *st, i64 sl, u64 a0, u64 a1, u64 a2) {
    u64 io[16] = {a0, a1, a2}, meta[4] = {(u64)(uintptr_t)st, sl > 0 ? (u64)sl : 0, 0, 0};
    for (;;) {
        meta[3] = 0;
        if (!uapp2_rt_guard((u8 *)io, sizeof io, (u8 *)meta, sizeof meta)) return AOS_EFAULT;
        i64 act = step(st, sl, (u8 *)io, sizeof io, io[11] ? (u8 *)(uintptr_t)io[11] : st, io[11] ? (i64)io[12] : 0);
        if (act == 0) return (i64)io[0];
        if (act == 1) {
            io[6] = (u64)sys6((i64)io[0], io[1], io[2], io[3], io[4], io[5]);
            meta[3] = 1; (void)uapp2_rt_guard((u8 *)io, sizeof io, (u8 *)meta, sizeof meta);
        } else if (act == 2) io[6] = (u64)cap_sys_send(io[0], io[1], io[2], io[3], &io[7]);
        else if (act == 3) {
            io[6] = (u64)cap_sys_recv((int)io[0], &io[7], &io[8], &io[9], &io[10]);
            meta[3] = 3; (void)uapp2_rt_guard((u8 *)io, sizeof io, (u8 *)meta, sizeof meta);
        } else if (act == 4) io[6] = (u64)cap_sys_floor(io[0], io[1], &io[7]);
        else if (act == 5) io[6] = (u64)cap_sys_keystore(io[0], io[1], io[2], io[3], &io[7]);
        else if (act == 6) { for (int p = 0; p < 512; ++p) __asm__ volatile("pause"); (void)sys0(SYS_YIELD); }
        else if (act == 7 || act == 8) {
            meta[3] = (u64)act;
            if (!uapp2_rt_guard((u8 *)io, sizeof io, (u8 *)meta, sizeof meta)) return AOS_EFAULT;
            if (act == 7) u_memcpy((void *)(uintptr_t)io[0], (const void *)(uintptr_t)io[1], (size_t)io[2]);
            else u_memset((void *)(uintptr_t)io[0], (u8)io[1], (size_t)io[2]);
        } else if (act != 9) return AOS_EINVAL;
    }
}

#endif
