/* Ring-3 test programs of the unified kernel, one static ELF64 per USER_KIND: bench (spin/count/TLB probe/
 * syscall latency), fpu (XMM/YMM/x87 stress and entry-state probe), spawner and child (SYS_DOMAIN_SPAWN_ELF with
 * attenuated capabilities), irqio (IRQ-driven VirtIO-Blk and VirtIO-Net), mover (linear moved-page IPC) and
 * rogue (deliberate faults). Each prints one result line and exits 0 on success. */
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

/* Control page at U_CTRL: counters and results the kernel reads through the page tables. */
volatile u64 ctrl[512] __attribute__((section(".data.ctrl"), aligned(4096))) = {0};

i64 user_main(u64 a0, u64 a1, u64 a2);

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
    u64 cyc = rdtsc() - t0;
    struct line l = {.n = 0};
    l_str(&l, "bench syscall");
    l_kv(&l, "n", (i64)n);
    l_kv(&l, "cyc_per_call", (i64)(cyc / n));
    l_end(&l);
    return 0;
}

#elif USER_KIND == KIND_FPU
extern u64 fpu_stress(u32 *state, u64 iters, u64 avx, u64 seed);
static u32 state[128] __attribute__((aligned(16))), ref[64];
static u32 lane_init(u64 seed, unsigned i, unsigned j) { return (u32)(seed * 0x9e3779b1ull + i * 16 + j * 4 + 1); }
static u32 lane_hi(u64 seed, unsigned i, unsigned j) { return (u32)((seed << 16) ^ (i * 4 + j) ^ 0xa5a5a5a5u); }
static i64 probe(void) {
    int avx = (entry_fpu.hw & AOS_HW_AVX) != 0;
    u64 bad = 0;
    for (unsigned i = 0; i < 16; ++i) {
        bad += (entry_fpu.xmm[i][0] != 0) + (entry_fpu.xmm[i][1] != 0);
        if (avx) bad += (entry_fpu.ymm_hi[i][0] != 0) + (entry_fpu.ymm_hi[i][1] != 0);
    }
    int ok = bad == 0 && entry_fpu.mxcsr == 0x1f80 && (entry_fpu.fcw & 0xffff) == 0x37f;
    struct line l = {.n = 0};
    l_str(&l, ok ? "fpu-probe clean" : "fpu-probe leak");
    l_kv(&l, "avx", avx);
    l_kv(&l, "nonzero", (i64)bad);
    l_str(&l, " mxcsr=");
    l_hex(&l, entry_fpu.mxcsr);
    l_str(&l, " fcw=");
    l_hex(&l, entry_fpu.fcw & 0xffff);
    l_end(&l);
    return ok ? 0 : 1;
}
i64 user_main(u64 seed, u64 iters, u64 mode) {
    if (mode == 1) return probe();
    int avx = (entry_fpu.hw & AOS_HW_AVX) != 0;
    u32 sum = 0, want = 0;
    for (unsigned i = 0; i < 16; ++i)
        for (unsigned j = 0; j < 4; ++j) {
            state[i * 4 + j] = ref[i * 4 + j] = lane_init(seed, i, j);
            state[64 + i * 4 + j] = lane_hi(seed, i, j);
        }
    u64 x87 = fpu_stress(state, iters, (u64)avx, seed);
    for (u64 t = 0; t < iters; ++t) { /* the same chain in general registers, as an in-domain reference */
        for (unsigned i = 0; i < 60; ++i) ref[i] += ref[i + 4];
        for (unsigned j = 0; j < 4; ++j) ref[60 + j] += ref[j];
    }
    int ok = x87 == seed + iters;
    for (unsigned k = 0; k < 64; ++k) {
        ok &= state[k] == ref[k];
        sum += state[k];
        want += ref[k];
        if (avx) {
            ok &= state[64 + k] == lane_hi(seed, k / 4, k % 4);
            sum += state[64 + k];
            want += lane_hi(seed, k / 4, k % 4);
        }
    }
    sum += (u32)x87;
    want += (u32)(seed + iters);
    struct line l = {.n = 0};
    l_str(&l, "fpu");
    l_kv(&l, "seed", (i64)seed);
    l_kv(&l, "iters", (i64)iters);
    l_kv(&l, "avx", avx);
    l_kv(&l, "x87", (i64)x87);
    l_str(&l, " sum=");
    l_hex(&l, sum);
    l_str(&l, " ref=");
    l_hex(&l, want);
    l_str(&l, ok && sum == want ? " ok" : " bad");
    l_end(&l);
    return ok && sum == want ? 0 : 1;
}

#elif USER_KIND == KIND_SPAWNER
i64 user_main(u64 good_sector, u64 good_len, u64 bad) {
    i64 child = sys6(SYS_DOMAIN_SPAWN_ELF, CAP_SPAWN, good_sector, good_len, 1u << CAP_CONSOLE, 7);
    i64 rej = sys6(SYS_DOMAIN_SPAWN_ELF, CAP_SPAWN, bad & 0xffffffffu, bad >> 32, 1u << CAP_CONSOLE, 0);
    u64 src = 0, page = 0;
    i64 msg = child >= 0 ? sys_recv(SYS_IPC_WAIT, CAP_SELF, &src, &page) : -1;
    i64 spin = sys6(SYS_DOMAIN_SPAWN, CAP_SPAWN, 0, 0, 0, 0); /* in-memory bench image, mode 0: spins */
    i64 kill = spin >= 0 ? sys1(SYS_DOMAIN_KILL, CAP_CHILD) : -1;
    i64 after = sys1(SYS_CAP_INSPECT, CAP_CHILD); /* the kill revoked the child's endpoint epoch */
    /* A zero-rights derive is refused without occupying the slot; owner revoke-all of CAP_SELF returns 0. */
    i64 zero = sys3(SYS_CAP_DERIVE, CAP_SPAWN, 12, 0);
    i64 der = sys3(SYS_CAP_DERIVE, CAP_SPAWN, 12, AOS_R_USE);
    i64 rvk = sys1(SYS_CAP_REVOKE, CAP_SELF);
    i64 capchk = (zero == AOS_EPERM) | (der == AOS_R_USE) << 1 | (rvk == 0) << 2;
    int ok = capchk == 7 && child >= 0 && rej == AOS_ENOEXEC && msg == (i64)(CHILD_MAGIC | 0x3f) && (i64)src == child &&
             spin >= 0 && kill == 0 && after == AOS_EPERM;
    struct line l = {.n = 0};
    l_str(&l, "spawner");
    l_kv(&l, "child", child);
    l_kv(&l, "rejected", rej);
    l_str(&l, " msg=");
    l_hex(&l, (u64)msg);
    l_kv(&l, "spin", spin);
    l_kv(&l, "kill", kill);
    l_kv(&l, "inspect_after_kill", after);
    l_kv(&l, "capchk", capchk);
    l_str(&l, ok ? " ok" : " bad");
    l_end(&l);
    return ok ? 0 : 1;
}

#elif USER_KIND == KIND_CHILD
i64 user_main(u64 arg, u64 parent, u64 unused) {
    (void)parent;
    (void)unused;
    i64 hello = sys3(SYS_CONSOLE_WRITE, CAP_CONSOLE, (u64)(uintptr_t)"child hello\n", 12);
    i64 sp = sys6(SYS_DOMAIN_SPAWN_ELF, CAP_SPAWN, 0, 512, 0, 0);
    i64 blk = sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_STATUS, 0, 0);
    i64 ins = sys1(SYS_CAP_INSPECT, CAP_CONSOLE);
    i64 der = sys3(SYS_CAP_DERIVE, CAP_CONSOLE, 11, AOS_R_USE);
    i64 kil = sys1(SYS_DOMAIN_KILL, CAP_PARENT);
    u64 bits = (u64)(sp == AOS_EPERM) | (u64)(blk == AOS_EPERM) << 1 | (u64)(ins == (AOS_R_USE | AOS_R_WRITE)) << 2 |
               (u64)(der == AOS_EPERM) << 3 | (u64)(kil == AOS_EPERM) << 4 | (u64)(arg == 7 && hello == 12) << 5;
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
    /* Fail-closed argument checks: a non-DMA page, a status poll with nothing in flight, a foreign IRQ. */
    if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_READ, base, U_HEAP) != AOS_EFAULT ||
        sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_STATUS, 0, 0) != AOS_EINVAL || sys1(SYS_IRQ_ACK, CAP_IRQ_NET) != AOS_EPERM)
        return -10;
    for (u64 i = 0; i < count; ++i) {
        u64 sector = base + i * 8;
        if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_READ, sector, U_DMA) != 0) return -2;
        if (wait_done(CAP_BLK, CAP_IRQ_BLK, BLK_OP_STATUS, waits) != 1) return -3;
        for (u64 k = 0; k < 4096; ++k)
            if (buf[k] != (u8)((sector + k / 512) * 31 + k % 512)) return -4;
    }
    for (u64 k = 0; k < 4096; ++k) wbuf[k] = (u8)(k * 7 + 0x5a);
    if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_WRITE, SCRATCH_SECTOR, U_DMA + 4096) != 0) return -5;
    if (wait_done(CAP_BLK, CAP_IRQ_BLK, BLK_OP_STATUS, waits) != 1) return -6;
    if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_READ, SCRATCH_SECTOR, U_DMA) != 0) return -7;
    if (wait_done(CAP_BLK, CAP_IRQ_BLK, BLK_OP_STATUS, waits) != 1) return -8;
    for (u64 k = 0; k < 4096; ++k)
        if (buf[k] != wbuf[k]) return -9;
    return 0;
}
static i64 net_test(u64 count, u64 *waits) {
    static const u8 host[6] = {HOST_MAC_BYTES}, guest[6] = {GUEST_MAC_BYTES};
    u8 *tx = (u8 *)U_DMA, *rx = (u8 *)(U_DMA + 4096);
    const u64 len = 12 + 14 + 64;
    if (sys1(SYS_IRQ_REGISTER, CAP_IRQ_NET) != 0 || sys2(SYS_DMA_ALLOC_PINNED, CAP_DMA, U_DMA) != 0 ||
        sys2(SYS_DMA_ALLOC_PINNED, CAP_DMA, U_DMA + 4096) != 0)
        return -1;
    /* Oversized transmits and undersized receive buffers are refused before they reach the device. */
    if (sys4(SYS_BLK_IO, CAP_NET, NET_OP_TX, 4096, U_DMA) != AOS_EINVAL ||
        sys4(SYS_BLK_IO, CAP_NET, NET_OP_RX_POST, 64, U_DMA + 4096) != AOS_EINVAL)
        return -10;
    for (u64 i = 0; i < count; ++i) {
        for (unsigned k = 0; k < 12; ++k) tx[k] = 0;
        for (unsigned k = 0; k < 6; ++k) tx[12 + k] = host[k], tx[18 + k] = guest[k];
        tx[24] = 0x88;
        tx[25] = 0xb5;
        for (unsigned k = 0; k < 64; ++k) tx[26 + k] = (u8)(i * 13 + k);
        if (sys4(SYS_BLK_IO, CAP_NET, NET_OP_RX_POST, 2048, U_DMA + 4096) != 0) return -2;
        if (sys4(SYS_BLK_IO, CAP_NET, NET_OP_TX, len, U_DMA) != 0) return -3;
        i64 r = wait_done(CAP_NET, CAP_IRQ_NET, NET_OP_RX_POLL, waits);
        if (r != (i64)len) return -4;
        for (unsigned k = 0; k < 6; ++k)
            if (rx[12 + k] != guest[k] || rx[18 + k] != host[k]) return -5;
        for (unsigned k = 0; k < 66; ++k)
            if (rx[24 + k] != tx[24 + k]) return -6;
    }
    return 0;
}
i64 user_main(u64 mode, u64 count, u64 base) {
    u64 waits = 0;
    i64 rc = mode == 0 ? blk_test(count, base, &waits) : net_test(count, &waits);
    struct line l = {.n = 0};
    l_str(&l, mode == 0 ? "blkirq" : "netirq");
    l_kv(&l, "ops", (i64)count);
    l_kv(&l, "irq_waits", (i64)waits);
    l_kv(&l, "rc", rc);
    l_str(&l, rc == 0 && waits >= count ? " ok" : " bad");
    l_end(&l);
    return rc == 0 && waits >= count ? 0 : 1;
}

#elif USER_KIND == KIND_MOVER
static u64 pattern(u64 token, u64 i) { return token ^ (i * 0x9e3779b97f4a7c15ull); }
static int page_ok(u64 page, u64 msg) {
    int ok = page >= U_MOVE && page < U_MOVE_END;
    for (u64 i = 0; ok && i < 512; ++i) ok = ((volatile u64 *)page)[i] == pattern(msg, i);
    return ok;
}
/* Stress sink: first proves a queued, undelivered slot cannot be unmapped (EBUSY), then receives and unmaps
 * nsend * per moved pages while the senders keep moving pages from the other vCPUs. Messages are
 * (token << 32) | seq and must arrive in per-sender order on the page they name. */
static i64 mover_sink(u64 nsend, u64 per) {
    u64 t0 = (u64)sys0(SYS_CLOCK_NS), seq[16] = {0}, got = 0, bad = 0;
    i64 busy = 0;
    while (busy != AOS_EBUSY && (u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull)
        if ((busy = sys2(SYS_MEM_UNMAP, U_MOVE, 16)) != AOS_EBUSY) sys0(SYS_YIELD);
    for (; got < nsend * per && bad < 16; ++got) {
        u64 src = 0, page = 0;
        i64 msg = sys_recv(SYS_IPC_WAIT, CAP_SELF, &src, &page);
        u64 tok = (u64)msg >> 32, n = (u64)msg & 0xffffffffull;
        int ok = msg > 0 && tok >= 1 && tok <= nsend && tok < 16 && n == seq[tok] + 1 && page_ok(page, (u64)msg);
        if (ok) seq[tok] = n;
        if (!ok || sys2(SYS_MEM_UNMAP, page, 1) != 1) ++bad;
    }
    struct line l = {.n = 0};
    l_str(&l, "mover stress recv");
    l_kv(&l, "got", (i64)got);
    l_kv(&l, "bad", (i64)bad);
    l_kv(&l, "busy", busy);
    int ok = got == nsend * per && bad == 0 && busy == AOS_EBUSY;
    l_str(&l, ok ? " ok" : " bad");
    l_end(&l);
    return ok ? 0 : 1;
}
/* Stress source: moves `per` freshly filled heap pages to the parent, retrying while its ring or slots are full. */
static i64 mover_source(u64 token, u64 per) {
    u64 retries = 0;
    i64 rc = 0;
    for (u64 i = 1; rc == 0 && i <= per; ++i) {
        u64 msg = (token << 32) | i;
        sys2(SYS_MEM_UNMAP, U_HEAP, 1); /* clears the previous tombstone */
        if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 2;
        for (u64 w = 0; w < 512; ++w) ((volatile u64 *)U_HEAP)[w] = pattern(msg, w);
        while ((rc = sys3(SYS_IPC_SEND_MOVE, CAP_PARENT, msg, U_HEAP)) == AOS_EAGAIN || rc == AOS_ENOMEM ||
               rc == AOS_EBUSY) {
            if (++retries > 50000000ull) break;
            sys0(SYS_YIELD);
        }
    }
    struct line l = {.n = 0};
    l_str(&l, "mover stress send");
    l_kv(&l, "token", (i64)token);
    l_kv(&l, "rc", rc);
    l_kv(&l, "retries", (i64)retries);
    l_str(&l, rc == 0 ? " ok" : " bad");
    l_end(&l);
    return rc == 0 ? 0 : 3;
}
i64 user_main(u64 mode, u64 token, u64 count) {
    struct line l = {.n = 0};
    if (mode == 2) return mover_sink(token, count);
    if (mode == 3) return mover_source(token, count);
    if (mode == 0) {
        u64 src = 0, page = 0;
        i64 msg = sys_recv(SYS_IPC_WAIT, CAP_SELF, &src, &page);
        int ok = msg > 0 && page_ok(page, (u64)msg);
        i64 un = ok ? sys2(SYS_MEM_UNMAP, page, 1) : -1;
        l_str(&l, "mover recv");
        l_kv(&l, "src", (i64)src);
        l_str(&l, " page=");
        l_hex(&l, page);
        l_kv(&l, "unmap", un);
        l_str(&l, ok && un == 1 ? " ok" : " bad");
        l_end(&l);
        return ok && un == 1 ? 0 : 1;
    }
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 2;
    for (u64 i = 0; i < 512; ++i) ((volatile u64 *)U_HEAP)[i] = pattern(token, i);
    i64 first = sys3(SYS_IPC_SEND_MOVE, CAP_PARENT, token, U_HEAP);
    i64 again = sys3(SYS_IPC_SEND_MOVE, CAP_PARENT, token, U_HEAP);
    l_str(&l, "mover send");
    l_kv(&l, "first", first);
    l_kv(&l, "again", again);
    l_str(&l, first == 0 && again == AOS_ERR_MOVED ? " ok" : " bad");
    l_end(&l);
    if (first != 0 || again != AOS_ERR_MOVED) return 4;
    return (i64)*(volatile u64 *)U_HEAP; /* must fault: the page is a moved-away tombstone */
}

#elif USER_KIND == KIND_ROGUE
i64 user_main(u64 mode, u64 unused1, u64 unused2) {
    (void)unused1;
    (void)unused2;
    switch (mode) {
    case 1: *(volatile u64 *)0x200000 = 1; break;                 /* kernel data write: #PF 7 */
    case 2: return (i64) * (volatile u64 *)0;                     /* NULL read: #PF 4 */
    case 3: ((void (*)(void))(uintptr_t)U_CTRL)(); break;          /* NX data page: #PF 0x15 */
    case 4: *(volatile u8 *)(uintptr_t)U_LO = 0xcc; break;         /* write to own text: #PF 7 */
    case 5: __asm__ volatile("ud2"); break;                        /* #UD */
    case 6: {                                                      /* #DE */
        volatile u64 z = 0;
        return (i64)(1000 / z);
    }
    case 7: __asm__ volatile("cli"); break;                         /* privileged: #GP */
    case 8: return (i64) * (volatile u64 *)0x800000000000ull;       /* non-canonical: #GP */
    case 9: __asm__ volatile("mov %%rsp, %%rbx; movabs $0x800000000000, %%rsp; syscall; mov %%rbx, %%rsp"
                             : : "a"(SYS_YIELD) : "rbx", "rcx", "r11", "memory"); break; /* SYSRET guard */
    case 10: __asm__ volatile("int $0x30"); break;                  /* spoofed timer vector: #GP */
    case 11: return (i64) * (volatile u64 *)0x100000;               /* kernel text read: #PF 5 */
    case 12: /* TF across SYSCALL: the entry #DB is absorbed, the kernel survives, the domain exits 0 */
        __asm__ volatile("pushfq; orq $0x100, (%%rsp); popfq; syscall" : : "a"(SYS_YIELD) : "rcx", "r11", "memory");
        return 0;
    default: return 3;
    }
    return 2;
}
#else
#error "unknown USER_KIND"
#endif
