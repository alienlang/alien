/* Ring-3 test programs of the unified kernel, one static ELF64 per USER_KIND: bench, fpu, spawner, child,
 * irqio, mover, and rogue. All 7 state machines, verification, pattern codecs, and console formatting live in
 * MIR-verified freestanding Typed Alien-S (capstone_uprog_leaves.aln); C executes only raw SYSCALLs, rdtsc,
 * fpu_stress, and deliberate inline-asm fault instructions. */
#include "unified.h"
#include "user_rt.h"

#define KIND_BENCH 0
#define KIND_FPU 1
#define KIND_ROGUE 6

extern i64 uprog_leaf_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

_Static_assert(sizeof(struct entry_fpu) == 528 && offsetof(struct entry_fpu, ymm_hi) == 256 &&
                   offsetof(struct entry_fpu, mxcsr) == 512 && offsetof(struct entry_fpu, fcw) == 516 &&
                   offsetof(struct entry_fpu, hw) == 520 && U_HEAP == 0x40100000ull && U_MOVE == 0x40180000ull &&
                   U_MOVE_END == 0x40190000ull && U_DMA == 0x40190000ull && AOS_EPERM == -1 && AOS_ENOEXEC == -8 &&
                   AOS_EAGAIN == -11 && AOS_ENOMEM == -12 && AOS_EFAULT == -14 && AOS_EBUSY == -16 &&
                   AOS_EINVAL == -22 && AOS_ERR_MOVED == -116,
               "Ring-3 ABI constants mismatch with capstone_uprog_leaves.aln");

/* Control page at U_CTRL: counters and results the kernel reads through the page tables. */
volatile u64 ctrl[512] __attribute__((section(".data.ctrl"), aligned(4096))) = {0};

#if USER_KIND == KIND_FPU
extern u64 fpu_stress(u32 *state, u64 iters, u64 avx, u64 seed);
#elif USER_KIND == KIND_BENCH
static inline u64 rdtsc(void) {
    u32 lo, hi;
    __asm__ volatile("lfence; rdtsc" : "=a"(lo), "=d"(hi) : : "memory");
    return ((u64)hi << 32) | lo;
}
#endif

i64 user_main(u64 a0, u64 a1, u64 a2) {
    static u8 st[1280] __attribute__((aligned(16)));
    u64 io[12] = {USER_KIND, a0, a1, a2};
    u8 *const mtbl[4] = {st, (u8 *)&entry_fpu, (u8 *)(uintptr_t)U_DMA, (u8 *)(uintptr_t)U_HEAP};
    const i64 ltbl[4] = {0, (i64)sizeof entry_fpu, 8192, 4096};
    u32 rx_mask = 0;
    for (;;) {
        u8 *mem = st;
        i64 mlen = 0;
        if (io[11] < 4ull) {
            mem = mtbl[io[11]];
            mlen = ltbl[io[11]];
        } else if (io[11] >= U_MOVE && io[11] < U_MOVE_END && (io[11] & 4095ull) == 0) {
            u32 slot = (u32)((io[11] - U_MOVE) >> 12);
            if (slot >= 16u || (rx_mask & (1u << slot)) == 0u) return AOS_EFAULT;
            mem = (u8 *)(uintptr_t)io[11];
            mlen = 4096;
        } else {
            return AOS_EFAULT;
        }
        i64 act = uprog_leaf_step(st, sizeof st, (u8 *)io, sizeof io, mem, mlen);
        if (act == 0) return (i64)io[0];
        if (act == 1) {
            i64 r = sys6((i64)io[0], io[1], io[2], io[3], io[4], io[5]);
            io[6] = (u64)r;
            if ((i64)io[0] == SYS_MEM_UNMAP && r > 0 && (io[1] & 4095ull) == 0 &&
                io[1] >= U_MOVE && io[1] < U_MOVE_END) {
                u32 base = (u32)((io[1] - U_MOVE) >> 12);
                for (i64 k = 0; k < r && base + (u32)k < 16u; ++k) rx_mask &= ~(1u << (base + (u32)k));
                if (io[11] >= io[1] && io[11] < io[1] + ((u64)r << 12)) io[11] = 0;
            }
        } else if (act == 2) {
            i64 r = sys_recv((i64)io[0], io[1], &io[7], &io[8]);
            io[6] = (u64)r;
            if (r >= 0 && io[8] >= U_MOVE && io[8] < U_MOVE_END && (io[8] & 4095ull) == 0)
                rx_mask |= (1u << (u32)((io[8] - U_MOVE) >> 12));
        } else if (act == 3) {
            if (io[0] <= sizeof st && io[1] <= sizeof st - io[0])
                io[6] = (u64)sys3(SYS_CONSOLE_WRITE, CAP_CONSOLE, (u64)(uintptr_t)(st + io[0]), io[1]);
        } else if (act == 4) {
            return (i64)*(volatile u64 *)U_HEAP;
        }
#if USER_KIND == KIND_FPU
        else if (act == 5) io[6] = fpu_stress((u32 *)st, io[0], io[1], io[2]);
#elif USER_KIND == KIND_BENCH
        else if (act == 6) {
            if (io[0] == 0) for (;;) __asm__ volatile("" ::: "memory");
            if (io[0] == 1) for (;;) ++ctrl[0];
            if (io[0] == 2) {
                for (;;) {
                    ctrl[1] = *(volatile u64 *)U_SHARED;
                    ++ctrl[0];
                }
            }
            if (io[0] == 10) __asm__ volatile("std; pushfq; orq $0x40000, (%%rsp); popfq; ud2" ::: "memory");
            if (io[0] == 11) __asm__ volatile("std; pushfq; orq $0x40000, (%%rsp); popfq; mov (%0), %%rax; ud2"
                                              : : "r"((u64)U_SHARED) : "rax", "memory");
            if (io[0] == 12) __asm__ volatile("std; pushfq; orq $0x40000, (%%rsp); popfq; hlt; ud2" ::: "memory");
            if (io[0] == 13) __asm__ volatile("sgdt (%0); ud2" : : "r"(&ctrl[2]) : "memory");
        } else if (act == 7) {
            u64 t0 = rdtsc();
            for (u64 i = 0; i < io[0]; ++i) sys0(SYS_CLOCK_NS);
            io[6] = (rdtsc() - t0) / io[0];
        }
#elif USER_KIND == KIND_ROGUE
        else if (act == 8) {
            switch (io[0]) {
            case 1: *(volatile u64 *)0x200000 = 1; break;
            case 2: return (i64) * (volatile u64 *)0;
            case 3: ((void (*)(void))(uintptr_t)U_CTRL)(); break;
            case 4: *(volatile u8 *)(uintptr_t)U_LO = 0xcc; break;
            case 5: __asm__ volatile("ud2"); break;
            case 6: { volatile u64 z = 0; return (i64)(1000 / z); }
            case 7: __asm__ volatile("cli"); break;
            case 8: return (i64) * (volatile u64 *)0x800000000000ull;
            case 9: __asm__ volatile("mov %%rsp, %%rbx; movabs $0x800000000000, %%rsp; syscall; mov %%rbx, %%rsp"
                                     : : "a"(SYS_YIELD) : "rbx", "rcx", "r11", "memory"); break;
            case 10: __asm__ volatile("int $0x30"); break;
            case 11: return (i64) * (volatile u64 *)0x100000;
            case 12: __asm__ volatile("pushfq; orq $0x100, (%%rsp); popfq; syscall"
                                      : : "a"(SYS_YIELD) : "rcx", "r11", "memory"); break;
            }
        }
#endif
        else if (act != 9) return AOS_EINVAL;
    }
}
