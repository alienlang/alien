/* AlienOS unified x86-64 kernel: freestanding platform core. Per-CPU GDT/TSS/IST/GS_BASE,
 * XSAVE/FXSAVE switching, SYSCALL MSRs, SMEP/SMAP/PCID, 4 KiB W^X kernel mappings, SMP bring-up
 * and LAPIC-timer scheduler trampoline around MIR-verified Typed Alien-S leaves. */
#include "kernel.h"

extern void isr_0(void), isr_1(void), isr_2(void), isr_3(void), isr_4(void), isr_5(void), isr_6(void);
extern void isr_7(void), isr_8(void), isr_9(void), isr_10(void), isr_11(void), isr_12(void), isr_13(void);
extern void isr_14(void), isr_15(void), isr_16(void), isr_17(void), isr_18(void), isr_19(void), isr_20(void);
extern void isr_21(void), isr_48(void), isr_64(void), isr_65(void), isr_80(void), isr_81(void), isr_82(void), isr_83(void), isr_255(void);
extern void isr_other(void), syscall_entry(void);
extern void fpu_save_area(void *area, int xsave), fpu_restore_area(void *area, int xsave);
extern u8 __kernel_text_start[], __kernel_text_end[], __kernel_ro_end[], __alien_leaves_vma[], __alien_leaves_end[];
extern u64 kernel_pd[512], kernel_pd_mmio[512];
extern u32 boot_info;

#define LVT_MASKED 0x10000u
#define CR4_BASE 0x6a0ull
#define CR4_OSXSAVE (1ull << 18)
#define STAR_VAL ((0x23ull << 48) | (0x18ull << 32))
#define FMASK_VAL 0x47700ull
#define TSC_PROBE_ROUNDS 8u

struct __attribute__((packed)) table_ptr {
    u16 limit;
    u64 base;
};
struct kern_ctl {
    volatile u64 deadline, cmd, count, prot_gen, timed_out, s1_gen, s1_done;
    volatile u64 tsc_cpu, tsc_ap, tsc_done;
    u64 ap_s1_seen[MAX_CPUS], req_op_a, req_arg;
};
_Static_assert(sizeof(struct kern_ctl) == 128 && offsetof(struct kern_ctl, cmd) == 8 &&
                   offsetof(struct kern_ctl, count) == 16 && offsetof(struct kern_ctl, prot_gen) == 24 &&
                   offsetof(struct kern_ctl, s1_gen) == 40 && offsetof(struct kern_ctl, s1_done) == 48 &&
                   offsetof(struct kern_ctl, ap_s1_seen) == 80 && offsetof(struct kern_ctl, req_op_a) == 112 &&
                   offsetof(struct kern_ctl, req_arg) == 120 && offsetof(struct percpu, kstack) == 16 &&
                   offsetof(struct percpu, uscratch) == 24,
               "kern_ctl/GS ABI mismatch with capstone_kcore3_leaves.aln");

struct percpu percpu[MAX_CPUS];
u8 st[ST_LEN] __attribute__((aligned(64)));
u8 mbox[MBOX_LEN] __attribute__((aligned(64)));
volatile u32 sched_lock, print_lock;
volatile u64 flag_leaks;
u64 tsc_khz, lapic_khz, ncpu, boot_tsc, xsave_mode, xcr0_val, pcid_on, cr4_prot_bits, capstone_mode;
u64 g_max_vcpu_tsc_skew_us, g_max_vcpu_tsc_rtt_us;
i64 g_ap_tsc_offset_cyc[MAX_CPUS];
static _Alignas(8) struct kern_ctl kctl;
static u64 ncpu_req, fpu_size;
static _Alignas(4096) u64 kernel_pt[3][512];
static _Alignas(16) u64 gdt[MAX_CPUS][9];
static _Alignas(16) u8 tss[MAX_CPUS][104];
static _Alignas(16) u8 idt[256][16];
static _Alignas(16) u8 rsp0_stacks[MAX_CPUS][16384];
static _Alignas(16) u8 ist_stacks[MAX_CPUS][5][8192];
static _Alignas(64) u8 fpu_area[ST_ND][4096];
static void (*volatile g_s1_par_fn)(unsigned cpu, void *ctx);
static void *volatile g_s1_par_ctx;

/* ---- Freestanding hardware primitives ---- */
void *memset(void *dst, int byte, size_t len) {
    void *d = dst;
    __asm__ volatile("rep stosb" : "+D"(d), "+c"(len) : "a"((u8)byte) : "memory");
    return dst;
}
void *memcpy(void *dst, const void *src, size_t len) {
    void *d = dst;
    __asm__ volatile("rep movsb" : "+D"(d), "+S"(src), "+c"(len) : : "memory");
    return dst;
}
static inline void out8(u16 p, u8 v) { (void)uk_out8((i64)p, (i64)v); }
static inline void out16(u16 p, u16 v) { (void)uk_out16((i64)p, (i64)v); }
static inline u8 in8(u16 p) { return (u8)uk_in8((i64)p); }
u64 rdtsc(void) { return (u64)uk_rdtsc(); }
static inline void pause(void) { __asm__ volatile("pause" ::: "memory"); }
static inline u64 rdmsr(u32 m) { return (u64)uk_rdmsr((i64)m); }
static inline void wrmsr(u32 m, u64 v) { (void)uk_wrmsr((i64)m, (i64)v); }
static inline u64 rdtsc_ser(void) {
    __asm__ volatile("lfence" ::: "memory");
    u64 v = rdtsc();
    __asm__ volatile("lfence" ::: "memory");
    return v;
}
static inline u64 read_cr2(void) { u64 v; __asm__ volatile("mov %%cr2, %0" : "=r"(v)); return v; }
static inline u64 read_cr4(void) { u64 v; __asm__ volatile("mov %%cr4, %0" : "=r"(v)); return v; }
static inline void write_cr3(u64 v) { __asm__ volatile("mov %0, %%cr3" : : "r"(v) : "memory"); }
static inline void write_cr4(u64 v) { __asm__ volatile("mov %0, %%cr4" : : "r"(v) : "memory"); }
void invlpg(u64 va) { __asm__ volatile("invlpg (%0)" : : "r"(va) : "memory"); }
unsigned cpu_id(void) { u64 c; __asm__ volatile("mov %%gs:8, %0" : "=r"(c)); return (unsigned)c; }
static inline void cpuid(u32 leaf, u32 sub, u32 r[4]) {
    __asm__ volatile("cpuid" : "=a"(r[0]), "=b"(r[1]), "=c"(r[2]), "=d"(r[3]) : "a"(leaf), "c"(sub));
}
void check_entry_flags(void) {
    u64 f;
    __asm__ volatile("pushfq; pop %0" : "=r"(f));
    if (f & ((1ull << 10) | (1ull << 18))) {
        __atomic_add_fetch(&flag_leaks, 1, __ATOMIC_RELAXED);
        __asm__ volatile("cld\n\tpushfq\n\tandq $~0x40000, (%%rsp)\n\tpopfq" ::: "cc", "memory");
    }
}
u64 umip_cpuid_bit(void) {
    u32 r[4];
    cpuid(0, 0, r);
    if (r[0] < 7) return 0;
    cpuid(7, 0, r);
    return (r[2] >> 2) & 1;
}
void spin_lock(volatile u32 *l) {
    while (__atomic_exchange_n(l, 1, __ATOMIC_ACQUIRE))
        while (*l) pause();
}
void spin_unlock(volatile u32 *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
u64 spin_lock_irqsave(volatile u32 *l) {
    u64 rf;
    __asm__ volatile("pushfq; popq %0; cli" : "=r"(rf) :: "memory");
    spin_lock(l);
    return rf;
}
void spin_unlock_irqrestore(volatile u32 *l, u64 rf) {
    spin_unlock(l);
    if (rf & 0x200ull) __asm__ volatile("sti" ::: "memory");
}
u64 g64(const u8 *p, u64 o) { u64 v; memcpy(&v, p + o, 8); return v; }
u32 g32(const u8 *p, u64 o) { u32 v; memcpy(&v, p + o, 4); return v; }
void p64(u8 *p, u64 o, u64 v) { memcpy(p + o, &v, 8); }
void p32(u8 *p, u64 o, u32 v) { memcpy(p + o, &v, 4); }
u64 clock_ns(void) { return (u64)kc3_clock_conv((i64)rdtsc(), (i64)boot_tsc, (i64)tsc_khz, 0); }

static i64 bsp_sched_ctl(u64 op_a, u64 arg) {
    kctl.req_op_a = op_a;
    kctl.req_arg = arg;
    return kc3_kern_sched_ctl((u8 *)&kctl, sizeof kctl, (u8 *)percpu, sizeof percpu, LAPIC, LAPIC_LEN);
}
static i64 lapic_op(u64 op_c, i64 arg) {
    return kc3_kern_lapic_op(LAPIC, LAPIC_LEN, (u8 *)percpu, sizeof percpu, (i64)op_c, arg);
}

/* ---- Polled COM1 & formatting ---- */
void uart_write(const char *s, size_t n) {
    while (n) {
        size_t c = n > 256 ? 256 : n;
        n -= c;
        while (!(in8(0x3fd) & 0x20)) pause();
        __asm__ volatile("rep outsb" : "+S"(s), "+c"(c) : "d"((u16)0x3f8) : "memory");
    }
}
void print(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    uart_write(s, n);
}
void emit_fmt(i64 kind, const void *a, i64 alen, const void *b, i64 blen, const void *hdr, size_t hlen) {
    u8 buf[512];
    p64(buf, 0, (u64)kind);
    if (hdr && hlen) memcpy(buf + 8, hdr, hlen);
    i64 n = kc2_fmt_dispatch((const u8 *)a, alen, (const u8 *)b, blen, buf, sizeof buf);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
}
static void emit_fmt_val(i64 v, i64 kind) {
    i64 args[2] = {v, kind};
    emit_fmt(9, args, 0, args, sizeof args, 0, 0);
}
void num(u64 v) { emit_fmt_val((i64)v, 0); }
void snum(i64 v) { emit_fmt_val(v, 1); }
void hex(u64 v) { emit_fmt_val((i64)v, 2); }
void kv(const char *k, u64 v) {
    u8 buf[96];
    size_t kl = 0;
    while (k[kl]) ++kl;
    i64 n = kcore_leaf_fmt_kv(buf, sizeof buf, (const u8 *)k, (i64)kl + 1, (i64)v);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
}
static void emit_kern_msg(const u64 meta[7]) { emit_fmt(0, percpu, sizeof percpu, meta, 56, 0, 0); }
int uart_readline(char *line, size_t cap) {
    i64 n = 0;
    int over = 0;
    for (;;) {
        while (!(in8(0x3fd) & 1)) pause();
        i64 r = kcore_leaf_uart_char((u8 *)line, (i64)cap, n, in8(0x3f8));
        if (r == -1) return !over;
        if (r == -2) over = 1;
        else n = r;
    }
}
_Noreturn void poweroff(int failure) {
    while (!(in8(0x3fd) & 0x40)) pause();
    out16(G_SHUTDOWN_PORT, failure ? 0x2001 : 0x2000);
    for (;;) __asm__ volatile("cli; hlt");
}
_Noreturn void panic(const char *why) {
    __asm__ volatile("cli");
    spin_lock(&print_lock);
    print("kernel panic: ");
    print(why);
    print("\n");
    poweroff(1);
}
void delay_us(u64 us) {
    u64 t0 = rdtsc(), n = tsc_khz * us / 1000;
    while (rdtsc() - t0 < n) pause();
}

/* ---- FPU/SIMD, W^X kernel page tables & per-CPU init ---- */
void fpu_scrub(unsigned d) { (void)kcore_leaf_kern_util(fpu_area[d], sizeof fpu_area[d], 0, 0); }
void fpu_switch(i64 prev, i64 next) {
    if (prev == next) return;
    if (prev >= 0) fpu_save_area(fpu_area[prev], (int)xsave_mode);
    if (next >= 0) fpu_restore_area(fpu_area[next], (int)xsave_mode);
}
_Static_assert(VEC_TIMER == 48 && VEC_SHOOT == 64 && VEC_KICK == 65 && VEC_BLK == 80 && VEC_NET == 81 &&
                   VEC_GPU == 82 && VEC_INP == 83 && VEC_SPURIOUS == 255 && G_PVH_INFO == 0x6000ull &&
                   G_AP_TRAMP == 0x8000ull && NX_BIT == (1ull << 63) && G_PVH_END == 28672 &&
                   sizeof(tss) == MAX_CPUS * 104 && sizeof(idt) == 4096 && sizeof(ist_stacks[0]) == 40960,
               "IDT/TSS/W^X/PVH constants ABI mismatch");
static int kmaps_op(int fill) {
    u64 b[10] = {(u64)(uintptr_t)__kernel_text_start, (u64)(uintptr_t)__kernel_text_end,
                 (u64)(uintptr_t)__kernel_ro_end,     (u64)(uintptr_t)__alien_leaves_vma,
                 (u64)(uintptr_t)__alien_leaves_end,  capstone_mode,
                 (u64)(uintptr_t)kernel_pt[0],        (u64)(uintptr_t)kernel_pt[1],
                 (u64)(uintptr_t)kernel_pt[2],        (u64)fill};
    if (!kcore_leaf_kmaps_fill_check((u8 *)kernel_pt, sizeof kernel_pt, (u8 *)kernel_pd, sizeof kernel_pd, (const u8 *)b, sizeof b))
        return 0;
    if (fill) return kcore_leaf_kern_util((u8 *)kernel_pd_mmio, sizeof kernel_pd_mmio, 4, 0) == 0;
    u64 km[7] = {kernel_pml4[0], kernel_pdpt[3], (u64)(uintptr_t)kernel_pdpt, (u64)(uintptr_t)kernel_pd_mmio, b[6], b[7], b[8]};
    return kcore_leaf_check_kmaps_pd((const u8 *)kernel_pd, sizeof kernel_pd, (const u8 *)kernel_pd_mmio, sizeof kernel_pd_mmio,
                                     (const u8 *)km, sizeof km) == 1;
}
static void cpu_init(unsigned c) {
    struct percpu *p = &percpu[c];
    p->self = p;
    p->kstack = (u64)(uintptr_t)(rsp0_stacks[c] + sizeof rsp0_stacks[c]);
    u64 tm[4] = {p->kstack, (u64)(uintptr_t)ist_stacks[c], sizeof ist_stacks[c][0], (u64)(uintptr_t)tss[c]};
    if (lapic_op(c << 8, (i64)(uintptr_t)kernel_pml4) < 0 ||
        kcore_leaf_gdt_tss_fill((u8 *)gdt[c], sizeof gdt[c], tss[c], sizeof tss[c], (const u8 *)tm, sizeof tm) != 0)
        panic("cpu_init");
    const struct table_ptr gdtr = {sizeof gdt[c] - 1, (u64)(uintptr_t)gdt[c]}, idtr = {sizeof idt - 1, (u64)(uintptr_t)idt};
    __asm__ volatile("lgdt %0\n\tpushq $0x18\n\tleaq 1f(%%rip), %%rax\n\tpushq %%rax\n\tlretq\n1:\n\t"
                     "mov $0x20, %%eax\n\tmov %%eax, %%ds\n\tmov %%eax, %%es\n\tmov %%eax, %%ss\n\t"
                     "ltr %w1\n\tlidt %2"
                     :
                     : "m"(gdtr), "r"(TSS_SEL), "m"(idtr)
                     : "rax", "memory");
    write_cr4(read_cr4() | CR4_BASE | (xsave_mode ? CR4_OSXSAVE : 0) | cr4_prot_bits);
    u32 r[4];
    if (xsave_mode) {
        __asm__ volatile("xsetbv" : : "c"(0u), "a"((u32)xcr0_val), "d"((u32)(xcr0_val >> 32)) : "memory");
        cpuid(0xd, 0, r);
        if ((fpu_size = r[1]) > sizeof fpu_area[0]) panic("XSAVE area exceeds 4 KiB");
    }
    const u64 mv[8] = {rdmsr(0xc0000080u) | 0x801ull, STAR_VAL, (u64)(uintptr_t)syscall_entry, 0,
                       FMASK_VAL, 0, (u64)(uintptr_t)p, 0};
    const u32 ma[8] = {0xc0000080u, 0xc0000081u, 0xc0000082u, 0xc0000083u, 0xc0000084u, 0xc0000100u, 0xc0000101u, 0xc0000102u};
    for (unsigned i = 0; i < 8; ++i) wrmsr(ma[i], mv[i]);
    cpuid(1, 0, r);
    if (r[3] & (1u << 11))
        for (u32 m = 0x174; m <= 0x176; ++m) wrmsr(m, 0);
    u64 self, idx;
    __asm__ volatile("mov %%gs:0, %0; mov %%gs:8, %1" : "=r"(self), "=r"(idx));
    p->gs_ok = self == (u64)(uintptr_t)p && idx == c;
}
static void record_cpu_prot(struct percpu *p) {
    u64 gen = __atomic_load_n(&kctl.prot_gen, __ATOMIC_ACQUIRE), cr0, xcr0 = 0;
    if (__atomic_load_n(&p->prot_gen, __ATOMIC_RELAXED) == gen) return;
    __asm__ volatile("mov %%cr0, %0" : "=r"(cr0));
    if (xsave_mode) {
        u32 lo, hi;
        __asm__ volatile("xgetbv" : "=a"(lo), "=d"(hi) : "c"(0u));
        xcr0 = ((u64)hi << 32) | lo;
    }
    u64 regs[13] = {cr0, read_cr4(), rdmsr(0xc0000080u), xcr0, rdmsr(0xc0000082u), rdmsr(0xc0000081u),
                    rdmsr(0xc0000084u), rdmsr(0xc0000102u), xsave_mode, cr4_prot_bits,
                    (u64)(uintptr_t)syscall_entry, xcr0_val, kernel_pt[0][0]};
    (void)kc2_record_cpu_prot((u8 *)percpu, sizeof percpu, (i64)p->cpu, (const u8 *)regs, sizeof regs);
    __atomic_store_n(&p->prot_gen, gen, __ATOMIC_RELEASE);
}

/* ---- SMP bring-up, scheduler & trap glue ---- */
static int wait_online(unsigned c, u64 ms) {
    u64 t0 = rdtsc();
    while (!__atomic_load_n(&percpu[c].online, __ATOMIC_ACQUIRE))
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
    return 1;
}
static void smp_boot(void) {
    ncpu = 1;
    mbox[MB_APIC] = (u8)percpu[0].apic;
    memset(g_ap_tsc_offset_cyc, 0, sizeof g_ap_tsc_offset_cyc);
    if (ncpu_req > 1) {
        for (unsigned c = 1; c < ncpu_req; ++c) mbox[MB_APIC + c] = (u8)c;
        if (lapic_op(4, (i64)ncpu_req) != 0) panic("INIT IPI");
        delay_us(20);
        i64 sipi = (i64)(0x4600 | (G_AP_TRAMP >> 12));
        for (unsigned c = 1; c < ncpu_req; ++c) {
            if (lapic_op(5u | (c << 8), sipi) != 0) panic("SIPI");
            if (!wait_online(c, 50) && (lapic_op(5u | (c << 8), sipi) != 0 || !wait_online(c, 1000)))
                panic("AP did not start");
            if (percpu[c].apic != c) panic("unexpected AP APIC id");
            ++ncpu;
        }
    }
    u64 tp[5] = {0, ~0ull};
    for (unsigned c = 1; c < ncpu; ++c) {
        for (unsigned r = 1; r <= TSC_PROBE_ROUNDS; ++r) {
            u64 tok = ((u64)c << 8) | (u64)r;
            (void)kc3_kern_tsc_probe((u8 *)&kctl, sizeof kctl, (u8 *)tp, sizeof tp, (i64)(tok << 8), (i64)rdtsc_ser());
            while (__atomic_load_n(&kctl.tsc_done, __ATOMIC_ACQUIRE) != tok) pause();
            (void)kc3_kern_tsc_probe((u8 *)&kctl, sizeof kctl, (u8 *)tp, sizeof tp, (i64)(1u | (tok << 8)), (i64)rdtsc_ser());
        }
        g_ap_tsc_offset_cyc[c] = kc3_kern_tsc_probe((u8 *)&kctl, sizeof kctl, (u8 *)tp, sizeof tp, 2, 0);
    }
    (void)kc3_kern_tsc_probe((u8 *)&kctl, sizeof kctl, (u8 *)tp, sizeof tp, 3, (i64)tsc_khz);
    g_max_vcpu_tsc_skew_us = tp[0];
    g_max_vcpu_tsc_rtt_us = tp[1];
}
void kick_cpu(unsigned c) { (void)lapic_op(3u | (c << 8), (i64)(cpu_id() | (ncpu << 8))); }

static void finish_switch(unsigned c, i64 prev, i64 next) {
    fpu_switch(prev, next);
    if (next >= 0) __atomic_or_fetch(&doms[next].loaded_cpu_mask, 1u << c, __ATOMIC_SEQ_CST);
    u64 ncr3 = (u64)kc3_kern_switch((u8 *)doms, sizeof doms, (u8 *)percpu, sizeof percpu,
                                    (i64)(c | ((u64)next << 8)), (i64)(uintptr_t)kernel_pml4);
    if (ncr3) write_cr3(ncr3);
}
void resched_locked(u64 *f, unsigned c) {
    i64 prev = (i64)g64(st, ST_CPU(c) + P_CUR), next = sched_tick(st, ST_LEN, f, CTX_BYTES, c);
    if (next < -1) panic("sched_tick");
    finish_switch(c, prev, next);
}
static i64 timer_end_flags(unsigned c, int eoi, int mode, i64 next) {
    u64 stop = __atomic_load_n((const u64 *)(st + ST_STOP), __ATOMIC_ACQUIRE) != 0 ? 1ull : 0ull;
    return (i64)((u64)c | ((u64)(eoi ? 1u : 0u) << 8) | ((u64)mode << 16) |
                 ((u64)(next < 0 ? 1u : 0u) << 24) | (stop << 25));
}
static void timer_tick(u64 *f, int eoi) {
    u64 t0 = rdtsc();
    unsigned c = cpu_id();
    if (capstone_mode && c == 0) capstone_timer_tick();
    if ((f[F_CS] & 3) == 0 && (i64)g64(st, ST_CPU(c) + P_CUR) >= 0) {
        if (eoi) (void)lapic_op(6, 0);
        return;
    }
    spin_lock(&sched_lock);
    if (c == 0) (void)kc3_kern_timer_dl((u8 *)&kctl, sizeof kctl, st, ST_LEN, (i64)t0);
    resched_locked(f, c);
    i64 next = (i64)g64(st, ST_CPU(c) + P_CUR);
    spin_unlock(&sched_lock);
    (void)kc3_kern_timer_end((u8 *)percpu, sizeof percpu, LAPIC, LAPIC_LEN,
                             timer_end_flags(c, eoi, 0, next), (i64)(rdtsc() - t0));
}
void fault_resched_locked(u64 *f, unsigned c, u64 vec) {
    i64 prev = (i64)g64(st, ST_CPU(c) + P_CUR);
    p64(st, ST_CPU(c) + P_CR2, read_cr2());
    i64 next = sched_fault(st, ST_LEN, f, CTX_BYTES, c, (i64)vec);
    if (next < -1) panic("sched_fault rejected the fault");
    finish_switch(c, prev, next);
    ++percpu[c].faults;
}
int stop_if_idle_now(unsigned c) {
    i64 next = (i64)g64(st, ST_CPU(c) + P_CUR);
    return (int)kc3_kern_timer_end((u8 *)percpu, sizeof percpu, LAPIC, LAPIC_LEN,
                                   timer_end_flags(c, 0, 1, next), 0);
}
void trap_dispatch(u64 *f) {
    check_entry_flags();
    unsigned c = cpu_id();
    i64 act = kc3_kern_trap_id((u8 *)percpu, sizeof percpu, (i64)(c | (f[F_VEC] << 8)), (i64)f[F_CS], (i64)f[F_RFLAGS]);
    if (act == 0) timer_tick(f, 1);
    else if (act == 1) (void)lapic_op(6, 0);
    else if (act == 2) {
        u64 seq = c;
        invlpg((u64)kc3_kern_shoot_pre(mbox, MBOX_LEN, (u8 *)percpu, sizeof percpu, (u8 *)&seq, sizeof seq));
        tlb_ack(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, c, (i64)seq);
    } else if (act == 3) {
        record_cpu_prot(&percpu[c]);
        (void)lapic_op(6, 0);
        if (__atomic_load_n(&percpu[c].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 0);
    } else if (act >= 4 && act <= 7) dev_irq((unsigned)(act - 4));
    else if (act == 9) domain_fault(f, f[F_VEC]);
    else if (act != 8) {
        __asm__ volatile("cli");
        spin_lock(&print_lock);
        u64 lv = (u64)(uintptr_t)__alien_leaves_vma, rip = f[F_RIP];
        u64 meta[7] = {2, f[F_VEC], f[F_ERR], rip, read_cr2(), c,
                       (f[F_VEC] == 6 && rip >= lv && rip < (u64)(uintptr_t)__alien_leaves_end) ? 1ull : 0ull};
        emit_kern_msg(meta);
        poweroff(1);
    }
}

void stage1_par_run(void (*fn)(unsigned cpu, void *ctx), void *ctx) {
    if (ncpu <= 1) {
        fn(0, ctx);
        return;
    }
    __atomic_store_n(&g_s1_par_fn, fn, __ATOMIC_RELEASE);
    __atomic_store_n(&g_s1_par_ctx, ctx, __ATOMIC_RELEASE);
    (void)bsp_sched_ctl(2u | (ncpu << 8), 0);
    fn(0, ctx);
    while (__atomic_load_n(&kctl.s1_done, __ATOMIC_ACQUIRE) < ncpu - 1) pause();
    __atomic_store_n(&g_s1_par_fn, 0, __ATOMIC_RELEASE);
}
_Noreturn void ap_main(u64 apic) {
    if (apic == 0 || apic >= MAX_CPUS) panic("AP APIC id out of range");
    cpu_init((unsigned)apic);
    __atomic_store_n(&percpu[apic].online, 1, __ATOMIC_RELEASE);
    for (unsigned r = 1; r <= TSC_PROBE_ROUNDS; ++r) {
        u64 tok = (apic << 8) | (u64)r;
        while (__atomic_load_n(&kctl.tsc_cpu, __ATOMIC_ACQUIRE) != tok) pause();
        __atomic_store_n(&kctl.tsc_ap, rdtsc_ser(), __ATOMIC_RELEASE);
        __atomic_store_n(&kctl.tsc_done, tok, __ATOMIC_RELEASE);
    }
    for (struct percpu *p = &percpu[apic];;) {
        i64 act = kc3_kern_ap_poll((u8 *)&kctl, sizeof kctl, (u8 *)p, sizeof *p, LAPIC, LAPIC_LEN);
        if (act < 0) panic("cannot start LAPIC timer");
        if (act == 1) {
            void (*fn)(unsigned, void *) = __atomic_load_n(&g_s1_par_fn, __ATOMIC_ACQUIRE);
            if (fn) fn((unsigned)p->cpu, __atomic_load_n(&g_s1_par_ctx, __ATOMIC_ACQUIRE));
            __atomic_add_fetch(&kctl.s1_done, 1, __ATOMIC_RELEASE);
        } else if (act == 0) __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
}

_Static_assert(sizeof(struct percpu) == 256 && offsetof(struct percpu, stopped) == 64 &&
                   offsetof(struct percpu, timer_on) == 56 && offsetof(struct percpu, seen_cmd) == 88 &&
                   offsetof(struct percpu, tick_cycles) == 168 && offsetof(struct percpu, syscalls) == 208 &&
                   offsetof(struct percpu, dirty_faults) == 232 && offsetof(struct percpu, apic) == 32 &&
                   offsetof(struct percpu, gs_ok) == 72 && offsetof(struct percpu, prot_ok) == 80 &&
                   offsetof(struct percpu, cr0) == 112 && offsetof(struct percpu, shoot_ipis) == 184 &&
                   U_LO == 0x40000000ull && U_HI == 0x40200000ull && USEL_CODE == 0x33 && USEL_DATA == 0x2b,
               "percpu/SYSRET ABI mismatch");
void st_reset(void) {
    (void)kcore_leaf_kern_util(st, ST_LEN, 1, 0);
    (void)kcore_leaf_kern_util((u8 *)percpu, sizeof percpu, 3, 0);
}
void sched_start_aps(u32 mask, u64 count) {
    i64 rc = bsp_sched_ctl(0u | ((u64)mask << 8) | (ncpu << 16), count);
    if (rc < 0) panic(rc == -1 ? "AP timer count out of range" : "scheduler start IPI");
}
static int wait_stopped(u32 mask, u64 ms) {
    u64 t0 = rdtsc(), wp[3] = {ncpu, mask, __atomic_load_n(&kctl.cmd, __ATOMIC_ACQUIRE)};
    for (i64 c;; delay_us(50)) {
        __atomic_thread_fence(__ATOMIC_ACQUIRE);
        if ((c = kcore_leaf_wait_stopped_cpu((const u8 *)percpu, sizeof percpu, (const u8 *)wp, sizeof wp)) < 0) return 1;
        if (c && ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK) != 0) return 0;
        if (c) __asm__ volatile("sti; pause; cli" ::: "memory");
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
    }
}
int sched_stop_aps(u32 mask) {
    spin_lock(&sched_lock);
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    spin_unlock(&sched_lock);
    return wait_stopped(mask, 2000);
}
int run_domains(u64 ms, u64 quantum_us, u64 *elapsed_us) {
    u32 all = (1u << ncpu) - 1;
    u64 count = lapic_khz * quantum_us / 1000, t0 = rdtsc();
    p64(st, ST_STOP, 0);
    kctl.timed_out = 0;
    kctl.deadline = t0 + ms * tsc_khz;
    sched_start_aps(all & ~1u, count);
    if (lapic_op(2, (i64)count) != 0) panic("cannot start LAPIC timer");
    while (!__atomic_load_n(&percpu[0].stopped, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    *elapsed_us = (u64)kc3_clock_conv((i64)rdtsc(), (i64)t0, (i64)tsc_khz, 1);
    if (!wait_stopped(all, 2000)) panic("an AP did not stop its scheduler");
    return (int)kctl.timed_out;
}
int sysret_ok(const u64 *f) { return kcore_leaf_sysret_ok((const u8 *)f, 22 * 8) == 1; }

void cmd_smp(void) {
    u64 meta[7] = {0, ncpu};
    emit_kern_msg(meta);
}
void cmd_prot(void) {
    u64 want_gen = (u64)bsp_sched_ctl(3u | (ncpu << 8), 0), t0 = rdtsc();
    u64 f_tmp[22] = {(u64)(uintptr_t)ist_stacks, ncpu};
    record_cpu_prot(&percpu[0]);
    int synced = 0;
    while (rdtsc() - t0 <= 200ull * tsc_khz && !(synced = (bsp_sched_ctl(4u | (ncpu << 8), want_gen) == 1))) pause();
    i64 ps = kcore_leaf_prot_all((const u8 *)idt, sizeof idt, (const u8 *)tss, sizeof tss, (u8 *)f_tmp, sizeof f_tmp);
    u64 meta[12] = {(u64)synced, ncpu, cr4_prot_bits, umip_cpuid_bit(),
                    __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED), (u64)kmaps_op(0), (u64)(ps & 1),
                    (u64)((ps >> 1) & 1) | ((u64)(kernel_pt[0][0] == 0) << 1), xcr0_val, xsave_mode, fpu_size, pcid_on};
    emit_fmt(1, percpu, sizeof percpu, meta, sizeof meta, 0, 0);
}

_Noreturn void kernel_main(void) {
    static const u8 ur[7][2] = {{1, 0}, {3, 0x80}, {0, 1}, {1, 0}, {3, 3}, {2, 7}, {4, 3}};
    for (unsigned i = 0; i < 7; ++i) out8((u16)(0x3f8 + ur[i][0]), ur[i][1]);
    const u8 *si = (const u8 *)(uintptr_t)boot_info;
    u64 out[5];
    i64 cp = kcore_leaf_parse_boot(si, 56, 0, 0, (u8 *)out, 24), clen = 0;
    if (cp < 0) panic("PVH start_info without a command line");
    const u8 *cmd = (const u8 *)(uintptr_t)(u64)cp;
    while (cmd[clen]) ++clen;
    if (kcore_leaf_parse_boot(si, 56, cmd, clen + 1, (u8 *)out, 24) != 0) panic("bad boot parameter");
    tsc_khz = out[0];
    ncpu_req = out[1];
    capstone_mode = out[2];
    boot_tsc = rdtsc();
    out8(0x21, 0xff);
    out8(0xa1, 0xff);
    void (*const addrs[31])(void) = {
        isr_other, isr_0,  isr_1,  isr_2,  isr_3,  isr_4,  isr_5,  isr_6,  isr_7,  isr_8,  isr_9,
        isr_10,    isr_11, isr_12, isr_13, isr_14, isr_15, isr_16, isr_17, isr_18, isr_19, isr_20,
        isr_21,    isr_48, isr_64, isr_65, isr_80, isr_81, isr_82, isr_83, isr_255,
    };
    if (kcore_leaf_idt_fill((u8 *)idt, sizeof idt, (const u8 *)addrs, sizeof addrs) != 0 || !kmaps_op(1))
        panic("idt/kmaps");
    u64 cr4 = read_cr4();
    write_cr4(cr4 & ~0x80ull);
    write_cr4(cr4);
    write_cr3((u64)(uintptr_t)kernel_pml4);
    u32 r0[4], r1[4], r7[4] = {0}, r81[4], rd[4] = {0};
    cpuid(0, 0, r0);
    cpuid(1, 0, r1);
    if (r0[0] >= 7) cpuid(7, 0, r7);
    cpuid(0x80000001u, 0, r81);
    if ((r1[2] >> 26) & 1) cpuid(0xd, 0, rd);
    u32 ci[8] = {r0[0], r1[2], r1[3], r7[1], r7[2], r81[3], rd[0], 0};
    i64 crc = kc3_kern_cpuid_all((const u8 *)ci, sizeof ci, (u8 *)out, sizeof out);
    if (crc < 0) panic(crc == -1 ? "CPU lacks NX or SYSCALL" : "CPU lacks FXSR/SSE");
    cr4_prot_bits = out[0];
    pcid_on = out[1];
    xsave_mode = out[2];
    xcr0_val = out[3];
    fpu_size = out[4];
    if (!lapic_op(7, (i64)rdmsr(0x1bu))) panic("unexpected BSP xAPIC configuration");
    cpu_init(0);
    percpu[0].online = 1;
    (void)lapic_op(8, 0);
    u64 t0 = rdtsc();
    while (rdtsc() - t0 < tsc_khz / 4) pause();
    i64 khz = lapic_op(1, 0);
    if (khz < 0) panic("LAPIC timer did not count");
    lapic_khz = (u64)khz;
    smp_boot();
    st_reset();
    dom_boot();
    dev_boot();
    if (capstone_mode) capstone_boot_stage1();
    u64 bm[7] = {1, ncpu, tsc_khz, lapic_khz,
                 (xsave_mode ? 1ull : 0ull) | (pcid_on ? 2ull : 0ull) | (dev_blk_ok() ? 4ull : 0ull) | (dev_net_ok() ? 8ull : 0ull)};
    emit_kern_msg(bm);
    cmd_smp();
    shell_loop();
}
