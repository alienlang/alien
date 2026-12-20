/* Ring-3 test programs of the unified kernel, one static ELF64 per USER_KIND: bench (spin/count/TLB probe/
 * syscall latency), fpu (XMM/YMM/x87 stress and entry-state probe), spawner and child (SYS_DOMAIN_SPAWN_ELF with
 * attenuated capabilities), irqio (IRQ-driven VirtIO-Blk and VirtIO-Net), mover (linear moved-page IPC) and
 * rogue (deliberate faults). Pure verification, pattern and line-formatting logic runs in MIR-verified
 * freestanding Typed Alien-S leaves (capstone_uprog_leaves.aln, .text.alien_uprog). */
#include "unified.h"
#include "user_rt.h"

#define KIND_BENCH 0
#define KIND_FPU 1
#define KIND_SPAWNER 2
#define KIND_CHILD 3
#define KIND_IRQIO 4
#define KIND_MOVER 5
#define KIND_ROGUE 6
#define CHILD_MAGIC 0xc417d000ull
#define SCRATCH_SECTOR 8192u

/* Freestanding Typed Alien-S Ring-3 test program leaves (capstone_uprog_leaves.aln). */
extern i64 uprog_leaf_fmt(u8 *out, i64 olen, const u8 *tpl, i64 tlen, const u8 *vals, i64 vlen);
extern i64 uprog_leaf_fpu_probe(const u8 *ef, i64 eflen, u8 *out, i64 olen);
extern i64 uprog_leaf_fpu_init(u8 *st, i64 stlen, u8 *ref, i64 rlen, i64 seed);
extern i64 uprog_leaf_fpu_verify(const u8 *st, i64 stlen, u8 *ref, i64 rlen, u8 *args, i64 alen);
extern i64 uprog_leaf_spawner_eval(u8 *v, i64 vlen);
extern i64 uprog_leaf_child_bits(const u8 *v, i64 vlen);
extern i64 uprog_leaf_blk_pat(u8 *buf, i64 blen, const u8 *wbuf, i64 wlen, i64 mode_sec);
extern i64 uprog_leaf_net_frame(u8 *tx, i64 txlen, const u8 *rx, i64 rxlen, i64 mode_iter);
extern i64 uprog_leaf_mover_fill(u8 *pg, i64 pglen, i64 msg);
extern i64 uprog_leaf_mover_check(const u8 *pg, i64 pglen, i64 msg, i64 pg_va);
extern i64 uprog_leaf_mover_sink_step(const u8 *pg, i64 pglen, u8 *seq, i64 slen, const u8 *args, i64 alen);

_Static_assert(sizeof(struct entry_fpu) == 528 && offsetof(struct entry_fpu, ymm_hi) == 256 &&
                   offsetof(struct entry_fpu, mxcsr) == 512 && offsetof(struct entry_fpu, fcw) == 516 &&
                   offsetof(struct entry_fpu, hw) == 520,
               "entry_fpu ABI mismatch with capstone_uprog_leaves.aln");
_Static_assert(U_MOVE == 0x40180000ull && U_MOVE_END == 0x40190000ull && AOS_EPERM == -1 && AOS_ENOEXEC == -8 &&
                   AOS_R_USE == 1 && AOS_R_WRITE == 2 && CHILD_MAGIC == 0xc417d000ull,
               "Ring-3 ABI constants mismatch with capstone_uprog_leaves.aln");

/* Control page at U_CTRL: counters and results the kernel reads through the page tables. */
volatile u64 ctrl[512] __attribute__((section(".data.ctrl"), aligned(4096))) = {0};

i64 user_main(u64 a0, u64 a1, u64 a2);

#if USER_KIND != KIND_CHILD && USER_KIND != KIND_ROGUE
static void u_fmt_write(const char *tpl, const u64 *vals, size_t nvals) {
    u8 lb[240];
    i64 n = uprog_leaf_fmt(lb, sizeof lb, (const u8 *)tpl, (i64)u_strlen(tpl), (const u8 *)vals,
                           (i64)(nvals * sizeof(u64)));
    if (n > 0) (void)sys3(SYS_CONSOLE_WRITE, CAP_CONSOLE, (u64)(uintptr_t)lb, (u64)n);
}
#endif

#if USER_KIND == KIND_BENCH
static inline u64 rdtsc(void) {
    u32 lo, hi;
    __asm__ volatile("lfence; rdtsc" : "=a"(lo), "=d"(hi) : : "memory");
    return ((u64)hi << 32) | lo;
}
i64 user_main(u64 mode, u64 n, u64 unused) {
    (void)unused;
    if (mode == 0)
        for (;;) __asm__ volatile("" ::: "memory");
    if (mode == 1)
        for (;;) ++ctrl[0];
    if (mode == 2)
        for (;;) {
            ctrl[1] = *(volatile u64 *)U_SHARED;
            ++ctrl[0];
        }
    if (mode == 3) return 42;
    if (mode == 10) __asm__ volatile("std; pushfq; orq $0x40000, (%%rsp); popfq; ud2" ::: "memory");
    if (mode == 11)
        __asm__ volatile("std; pushfq; orq $0x40000, (%%rsp); popfq; mov (%0), %%rax; ud2"
                         : : "r"((u64)U_SHARED) : "rax", "memory");
    if (mode == 12) __asm__ volatile("std; pushfq; orq $0x40000, (%%rsp); popfq; hlt; ud2" ::: "memory");
    if (mode == 13) __asm__ volatile("sgdt (%0); ud2" : : "r"(&ctrl[2]) : "memory");
    if (n == 0 || n > 10000000) n = 100000;
    u64 t0 = rdtsc();
    for (u64 i = 0; i < n; ++i) sys0(SYS_CLOCK_NS);
    u64 vals[2] = {n, (rdtsc() - t0) / n};
    u_fmt_write("bench syscall n=%d cyc_per_call=%d\n", vals, 2);
    return 0;
}

#elif USER_KIND == KIND_FPU
extern u64 fpu_stress(u32 *state, u64 iters, u64 avx, u64 seed);
static u32 state[128] __attribute__((aligned(16))), ref[64];
i64 user_main(u64 seed, u64 iters, u64 mode) {
    if (mode == 1) {
        u64 out[5];
        i64 ok = uprog_leaf_fpu_probe((const u8 *)&entry_fpu, sizeof entry_fpu, (u8 *)out, sizeof out);
        u_fmt_write("fpu-probe %c avx=%d nonzero=%d mxcsr=%x fcw=%x\n", out, 5);
        return ok ? 0 : 1;
    }
    u64 avx = (entry_fpu.hw & AOS_HW_AVX) != 0;
    (void)uprog_leaf_fpu_init((u8 *)state, sizeof state, (u8 *)ref, sizeof ref, (i64)seed);
    u64 x87 = fpu_stress(state, iters, avx, seed);
    u64 args[7] = {seed, iters, avx, x87, 0, 0, 0};
    i64 ok = uprog_leaf_fpu_verify((const u8 *)state, sizeof state, (u8 *)ref, sizeof ref, (u8 *)args, sizeof args);
    u_fmt_write("fpu seed=%d iters=%d avx=%d x87=%d sum=%x ref=%x %o\n", args, 7);
    return ok ? 0 : 1;
}

#elif USER_KIND == KIND_SPAWNER
i64 user_main(u64 good_sector, u64 good_len, u64 bad) {
    i64 child = sys6(SYS_DOMAIN_SPAWN_ELF, CAP_SPAWN, good_sector, good_len, 1u << CAP_CONSOLE, 7);
    i64 rej = sys6(SYS_DOMAIN_SPAWN_ELF, CAP_SPAWN, bad & 0xffffffffu, bad >> 32, 1u << CAP_CONSOLE, 0);
    u64 src = 0, page = 0;
    i64 msg = child >= 0 ? sys_recv(SYS_IPC_WAIT, CAP_SELF, &src, &page) : -1;
    i64 spin = sys6(SYS_DOMAIN_SPAWN, CAP_SPAWN, 0, 0, 0, 0);
    i64 kill = spin >= 0 ? sys1(SYS_DOMAIN_KILL, CAP_CHILD) : -1;
    u64 vals[10] = {(u64)child, (u64)rej, (u64)msg, src, (u64)spin, (u64)kill,
                    (u64)sys1(SYS_CAP_INSPECT, CAP_CHILD), (u64)sys3(SYS_CAP_DERIVE, CAP_SPAWN, 12, 0),
                    (u64)sys3(SYS_CAP_DERIVE, CAP_SPAWN, 12, AOS_R_USE), (u64)sys1(SYS_CAP_REVOKE, CAP_SELF)};
    i64 ok = uprog_leaf_spawner_eval((u8 *)vals, sizeof vals);
    u_fmt_write("spawner child=%d rejected=%d msg=%x spin=%d kill=%d inspect_after_kill=%d capchk=%d %o\n", vals, 8);
    return ok ? 0 : 1;
}

#elif USER_KIND == KIND_CHILD
i64 user_main(u64 arg, u64 parent, u64 unused) {
    (void)parent;
    (void)unused;
    i64 hello = sys3(SYS_CONSOLE_WRITE, CAP_CONSOLE, (u64)(uintptr_t)"child hello\n", 12);
    u64 vals[7] = {(u64)sys6(SYS_DOMAIN_SPAWN_ELF, CAP_SPAWN, 0, 512, 0, 0),
                   (u64)sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_STATUS, 0, 0), (u64)sys1(SYS_CAP_INSPECT, CAP_CONSOLE),
                   (u64)sys3(SYS_CAP_DERIVE, CAP_CONSOLE, 11, AOS_R_USE), (u64)sys1(SYS_DOMAIN_KILL, CAP_PARENT),
                   arg, (u64)hello};
    u64 bits = (u64)uprog_leaf_child_bits((const u8 *)vals, sizeof vals);
    return sys3(SYS_IPC_SEND_MOVE, CAP_PARENT, CHILD_MAGIC | bits, 0) == 0 && bits == 0x3f ? 0 : 1;
}

#elif USER_KIND == KIND_IRQIO
static i64 wait_done(u64 cap, u64 irq, u64 op, u64 *waits) {
    for (;;) {
        i64 w = sys1(SYS_IRQ_WAIT, irq);
        if (w <= 0) return -100 + w;
        ++*waits;
        if (sys1(SYS_IRQ_ACK, irq) != 0) return -200;
        i64 s = sys4(SYS_BLK_IO, cap, op, 0, 0);
        if (s != AOS_EAGAIN) return s;
    }
}
static i64 blk_test(u64 count, u64 base, u64 *waits) {
    u8 *buf = (u8 *)U_DMA, *wbuf = (u8 *)(U_DMA + 4096);
    if (sys1(SYS_IRQ_REGISTER, CAP_IRQ_BLK) != 0 || sys2(SYS_DMA_ALLOC_PINNED, CAP_DMA, U_DMA) != 0 ||
        sys2(SYS_DMA_ALLOC_PINNED, CAP_DMA, U_DMA + 4096) != 0)
        return -1;
    if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_READ, base, U_HEAP) != AOS_EFAULT ||
        sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_STATUS, 0, 0) != AOS_EINVAL || sys1(SYS_IRQ_ACK, CAP_IRQ_NET) != AOS_EPERM)
        return -10;
    for (u64 i = 0; i < count; ++i) {
        u64 sector = base + i * 8;
        if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_READ, sector, U_DMA) != 0) return -2;
        if (wait_done(CAP_BLK, CAP_IRQ_BLK, BLK_OP_STATUS, waits) != 1) return -3;
        if (!uprog_leaf_blk_pat(buf, 4096, wbuf, 4096, (i64)sector)) return -4;
    }
    (void)uprog_leaf_blk_pat(wbuf, 4096, buf, 4096, (i64)(1ull << 60));
    if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_WRITE, SCRATCH_SECTOR, U_DMA + 4096) != 0) return -5;
    if (wait_done(CAP_BLK, CAP_IRQ_BLK, BLK_OP_STATUS, waits) != 1) return -6;
    if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_READ, SCRATCH_SECTOR, U_DMA) != 0) return -7;
    if (wait_done(CAP_BLK, CAP_IRQ_BLK, BLK_OP_STATUS, waits) != 1) return -8;
    return uprog_leaf_blk_pat(buf, 4096, wbuf, 4096, (i64)(2ull << 60)) ? 0 : -9;
}
static i64 net_test(u64 count, u64 *waits) {
    u8 *tx = (u8 *)U_DMA, *rx = (u8 *)(U_DMA + 4096);
    const u64 len = 12 + 14 + 64;
    if (sys1(SYS_IRQ_REGISTER, CAP_IRQ_NET) != 0 || sys2(SYS_DMA_ALLOC_PINNED, CAP_DMA, U_DMA) != 0 ||
        sys2(SYS_DMA_ALLOC_PINNED, CAP_DMA, U_DMA + 4096) != 0)
        return -1;
    if (sys4(SYS_BLK_IO, CAP_NET, NET_OP_TX, 4096, U_DMA) != AOS_EINVAL ||
        sys4(SYS_BLK_IO, CAP_NET, NET_OP_RX_POST, 64, U_DMA + 4096) != AOS_EINVAL)
        return -10;
    for (u64 i = 0; i < count; ++i) {
        (void)uprog_leaf_net_frame(tx, 90, rx, 90, (i64)i);
        if (sys4(SYS_BLK_IO, CAP_NET, NET_OP_RX_POST, 2048, U_DMA + 4096) != 0) return -2;
        if (sys4(SYS_BLK_IO, CAP_NET, NET_OP_TX, len, U_DMA) != 0) return -3;
        if (wait_done(CAP_NET, CAP_IRQ_NET, NET_OP_RX_POLL, waits) != (i64)len) return -4;
        i64 chk = uprog_leaf_net_frame(tx, 90, rx, 90, (i64)((1ull << 60) | i));
        if (chk != 0) return chk;
    }
    return 0;
}
i64 user_main(u64 mode, u64 count, u64 base) {
    u64 waits = 0;
    i64 rc = mode == 0 ? blk_test(count, base, &waits) : net_test(count, &waits);
    u64 ok = (rc == 0 && waits >= count) ? 1ull : 0ull;
    u64 vals[4] = {count, waits, (u64)rc, ok};
    u_fmt_write(mode == 0 ? "blkirq ops=%d irq_waits=%d rc=%d %o\n" : "netirq ops=%d irq_waits=%d rc=%d %o\n", vals, 4);
    return ok ? 0 : 1;
}

#elif USER_KIND == KIND_MOVER
static i64 mover_sink(u64 nsend, u64 per) {
    u64 t0 = (u64)sys0(SYS_CLOCK_NS), seq[16] = {0}, got = 0, bad = 0;
    i64 busy = 0;
    while (busy != AOS_EBUSY && (u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull)
        if ((busy = sys2(SYS_MEM_UNMAP, U_MOVE, 16)) != AOS_EBUSY) sys0(SYS_YIELD);
    for (; got < nsend * per && bad < 16; ++got) {
        u64 src = 0, page = 0;
        i64 msg = sys_recv(SYS_IPC_WAIT, CAP_SELF, &src, &page);
        u64 args[3] = {(u64)msg, page, nsend};
        int ok = uprog_leaf_mover_sink_step(page ? (const u8 *)(uintptr_t)page : (const u8 *)seq,
                                            page ? 4096 : 0, (u8 *)seq, sizeof seq, (const u8 *)args, sizeof args) == 1;
        if (!ok || sys2(SYS_MEM_UNMAP, page, 1) != 1) ++bad;
    }
    u64 ok = (got == nsend * per && bad == 0 && busy == AOS_EBUSY) ? 1ull : 0ull;
    u64 vals[4] = {got, bad, (u64)busy, ok};
    u_fmt_write("mover stress recv got=%d bad=%d busy=%d %o\n", vals, 4);
    return ok ? 0 : 1;
}
static i64 mover_source(u64 token, u64 per) {
    u64 retries = 0;
    i64 rc = 0;
    for (u64 i = 1; rc == 0 && i <= per; ++i) {
        u64 msg = (token << 32) | i;
        sys2(SYS_MEM_UNMAP, U_HEAP, 1);
        if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 2;
        (void)uprog_leaf_mover_fill((u8 *)(uintptr_t)U_HEAP, 4096, (i64)msg);
        while ((rc = sys3(SYS_IPC_SEND_MOVE, CAP_PARENT, msg, U_HEAP)) == AOS_EAGAIN || rc == AOS_ENOMEM ||
               rc == AOS_EBUSY) {
            if (++retries > 50000000ull) break;
            sys0(SYS_YIELD);
        }
    }
    u64 vals[4] = {token, (u64)rc, retries, rc == 0 ? 1ull : 0ull};
    u_fmt_write("mover stress send token=%d rc=%d retries=%d %o\n", vals, 4);
    return rc == 0 ? 0 : 3;
}
i64 user_main(u64 mode, u64 token, u64 count) {
    if (mode == 2) return mover_sink(token, count);
    if (mode == 3) return mover_source(token, count);
    if (mode == 0) {
        u64 src = 0, page = 0;
        i64 msg = sys_recv(SYS_IPC_WAIT, CAP_SELF, &src, &page);
        int ok = msg > 0 && page && uprog_leaf_mover_check((const u8 *)(uintptr_t)page, 4096, msg, (i64)page) == 1;
        i64 un = ok ? sys2(SYS_MEM_UNMAP, page, 1) : -1;
        u64 vals[4] = {src, page, (u64)un, (ok && un == 1) ? 1ull : 0ull};
        u_fmt_write("mover recv src=%d page=%x unmap=%d %o\n", vals, 4);
        return ok && un == 1 ? 0 : 1;
    }
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 2;
    (void)uprog_leaf_mover_fill((u8 *)(uintptr_t)U_HEAP, 4096, (i64)token);
    i64 first = sys3(SYS_IPC_SEND_MOVE, CAP_PARENT, token, U_HEAP);
    i64 again = sys3(SYS_IPC_SEND_MOVE, CAP_PARENT, token, U_HEAP);
    u64 vals[3] = {(u64)first, (u64)again, (first == 0 && again == AOS_ERR_MOVED) ? 1ull : 0ull};
    u_fmt_write("mover send first=%d again=%d %o\n", vals, 3);
    if (first != 0 || again != AOS_ERR_MOVED) return 4;
    return (i64)*(volatile u64 *)U_HEAP;
}

#elif USER_KIND == KIND_ROGUE
i64 user_main(u64 mode, u64 unused1, u64 unused2) {
    (void)unused1;
    (void)unused2;
    switch (mode) {
    case 1: *(volatile u64 *)0x200000 = 1; break;
    case 2: return (i64) * (volatile u64 *)0;
    case 3: ((void (*)(void))(uintptr_t)U_CTRL)(); break;
    case 4: *(volatile u8 *)(uintptr_t)U_LO = 0xcc; break;
    case 5: __asm__ volatile("ud2"); break;
    case 6: {
        volatile u64 z = 0;
        return (i64)(1000 / z);
    }
    case 7: __asm__ volatile("cli"); break;
    case 8: return (i64) * (volatile u64 *)0x800000000000ull;
    case 9: __asm__ volatile("mov %%rsp, %%rbx; movabs $0x800000000000, %%rsp; syscall; mov %%rbx, %%rsp"
                             : : "a"(SYS_YIELD) : "rbx", "rcx", "r11", "memory"); break;
    case 10: __asm__ volatile("int $0x30"); break;
    case 11: return (i64) * (volatile u64 *)0x100000;
    case 12:
        __asm__ volatile("pushfq; orq $0x100, (%%rsp); popfq; syscall" : : "a"(SYS_YIELD) : "rcx", "r11", "memory");
        return 0;
    default: return 3;
    }
    return 2;
}
#else
#error "unknown USER_KIND"
#endif
