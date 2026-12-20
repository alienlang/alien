/* AlienOS unified x86-64 kernel: freestanding platform core. Per-CPU GDT/TSS (IST1..IST5) and GS_BASE,
 * SSE/AVX enablement (CR0.MP, CR4.OSFXSR|OSXMMEXCPT|OSXSAVE, XCR0) with per-domain XSAVE/FXSAVE switching,
 * SYSCALL MSRs, SMEP/SMAP/PCID, 4 KiB W^X kernel mappings, INIT-SIPI-SIPI AP bring-up and the preemptive
 * LAPIC-timer scheduler glue around the Alien-S sched_* leaves. */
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
#define LVT_PERIODIC 0x20000u
#define CR0_WANT 0x80010023ull /* PG | WP | NE | MP | PE */
#define CR0_FPU_TRAP 0xcull    /* EM | TS must stay clear */
#define CR4_BASE 0x6a0ull      /* PAE | PGE | OSFXSR | OSXMMEXCPT */
#define CR4_OSXSAVE (1ull << 18)
#define RFLAGS_DF (1ull << 10)
#define RFLAGS_AC (1ull << 18)
#define EFER_WANT 0xd01ull     /* NXE | LMA | LME | SCE */
#define STAR_VAL ((0x23ull << 48) | (0x18ull << 32)) /* SYSRET base 0x20 with RPL 3: AMD copies the RPL into SS */
#define FMASK_VAL 0x47700ull   /* TF | IF | DF | IOPL | NT | AC */

struct __attribute__((packed)) tss64 {
    u32 reserved0;
    u64 rsp[3], reserved1, ist[7], reserved2;
    u16 reserved3, iomap;
};
struct __attribute__((packed)) gate64 {
    u16 lo, selector;
    u8 ist, type;
    u16 mid;
    u32 hi, reserved;
};
struct __attribute__((packed)) table_ptr {
    u16 limit;
    u64 base;
};
struct hvm_start_info {
    u32 magic, version, flags, nr_modules;
    u64 modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
    u32 memmap_entries, reserved;
};
_Static_assert(sizeof(struct tss64) == 104 && offsetof(struct tss64, rsp) == 4 &&
                   offsetof(struct tss64, ist) == 36 && offsetof(struct tss64, iomap) == 102,
               "x86 TSS layout ABI mismatch with capstone_kcore_leaves.aln");
_Static_assert(sizeof(struct gate64) == 16 && offsetof(struct gate64, selector) == 2 &&
                   offsetof(struct gate64, ist) == 4 && offsetof(struct gate64, type) == 5 &&
                   offsetof(struct gate64, mid) == 6 && offsetof(struct gate64, hi) == 8,
               "x86 IDT gate layout ABI mismatch with capstone_kcore_leaves.aln");
_Static_assert(offsetof(struct percpu, kstack) == 16 && offsetof(struct percpu, uscratch) == 24, "SYSCALL GS layout");

struct percpu percpu[MAX_CPUS];
u8 st[ST_LEN] __attribute__((aligned(64)));
u8 mbox[MBOX_LEN] __attribute__((aligned(64)));
volatile u32 sched_lock, print_lock;
volatile u64 flag_leaks;
u64 tsc_khz, lapic_khz, ncpu, boot_tsc, xsave_mode, xcr0_val, pcid_on, cr4_prot_bits, capstone_mode;
u64 g_max_vcpu_tsc_skew_us;
u64 g_max_vcpu_tsc_rtt_us;
i64 g_ap_tsc_offset_cyc[MAX_CPUS];
static volatile u64 g_tsc_probe_cpu, g_tsc_probe_ap_tsc, g_tsc_probe_done;
static u64 ncpu_req, fpu_size;
static _Alignas(4096) u64 kernel_pt[3][512];
static _Alignas(16) u64 gdt[MAX_CPUS][9];
static _Alignas(16) struct tss64 tss[MAX_CPUS];
static _Alignas(16) struct gate64 idt[256];
static _Alignas(16) u8 rsp0_stacks[MAX_CPUS][16384];
static _Alignas(16) u8 ist_stacks[MAX_CPUS][5][8192];
static _Alignas(64) u8 fpu_area[ST_ND][4096];
static volatile u64 sched_deadline, sched_cmd, sched_count, prot_req_gen, run_timed_out;
static void (*volatile g_s1_par_fn)(unsigned cpu, void *ctx);
static void *volatile g_s1_par_ctx;
static volatile u64 g_s1_par_gen, g_s1_par_done;
static u64 ap_s1_seen[MAX_CPUS];

/* ---- Freestanding helpers ---- */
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
static inline void out8(u16 port, u8 v) { (void)uk_out8((i64)port, (i64)v); }
static inline void out16(u16 port, u16 v) { (void)uk_out16((i64)port, (i64)v); }
static inline u8 in8(u16 port) { return (u8)uk_in8((i64)port); }
u64 rdtsc(void) { return (u64)uk_rdtsc(); }
static inline void pause(void) { __asm__ volatile("pause" ::: "memory"); }
static inline u64 rdmsr(u32 msr) { return (u64)uk_rdmsr((i64)msr); }
static inline void wrmsr(u32 msr, u64 v) { (void)uk_wrmsr((i64)msr, (i64)v); }
static inline u64 read_rflags(void) {
    u64 f;
    __asm__ volatile("pushfq; pop %0" : "=r"(f));
    return f;
}
void check_entry_flags(void) {
    if (read_rflags() & (RFLAGS_AC | RFLAGS_DF)) {
        __atomic_add_fetch(&flag_leaks, 1, __ATOMIC_RELAXED);
        __asm__ volatile("cld\n\tpushfq\n\tandq $~0x40000, (%%rsp)\n\tpopfq" ::: "cc", "memory");
    }
}
static inline void cpuid(u32 leaf, u32 sub, u32 r[4]) {
    __asm__ volatile("cpuid" : "=a"(r[0]), "=b"(r[1]), "=c"(r[2]), "=d"(r[3]) : "a"(leaf), "c"(sub));
}
u64 umip_cpuid_bit(void) {
    u32 r[4];
    cpuid(0, 0, r);
    if (r[0] < 7) return 0;
    cpuid(7, 0, r);
    return (r[2] >> 2) & 1;
}
static inline u64 read_cr2(void) {
    u64 v;
    __asm__ volatile("mov %%cr2, %0" : "=r"(v));
    return v;
}
static inline void write_cr3(u64 v) { __asm__ volatile("mov %0, %%cr3" : : "r"(v) : "memory"); }
void invlpg(u64 va) { __asm__ volatile("invlpg (%0)" : : "r"(va) : "memory"); }
unsigned cpu_id(void) {
    u64 c;
    __asm__ volatile("mov %%gs:8, %0" : "=r"(c));
    return (unsigned)c;
}
static inline u32 lapic_read(u32 off) { return *(volatile u32 *)(uintptr_t)(G_LAPIC + off); }
static inline void lapic_write(u32 off, u32 v) { *(volatile u32 *)(uintptr_t)(G_LAPIC + off) = v; }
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
u64 g64(const u8 *p, u64 off) {
    u64 v;
    memcpy(&v, p + off, 8);
    return v;
}
u32 g32(const u8 *p, u64 off) {
    u32 v;
    memcpy(&v, p + off, 4);
    return v;
}
void p64(u8 *p, u64 off, u64 v) { memcpy(p + off, &v, 8); }
void p32(u8 *p, u64 off, u32 v) { memcpy(p + off, &v, 4); }
u64 clock_ns(void) {
    u64 t = rdtsc() - boot_tsc;
    return t / tsc_khz * 1000000ull + t % tsc_khz * 1000000ull / tsc_khz;
}

/* ---- Polled COM1 ---- */
static void uart_init(void) {
    static const u8 regs[7][2] = {{1, 0}, {3, 0x80}, {0, 1}, {1, 0}, {3, 3}, {2, 7}, {4, 3}};
    for (unsigned i = 0; i < 7; ++i) out8((u16)(0x3f8 + regs[i][0]), regs[i][1]);
}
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
static void emit_fmt_val(i64 v, i64 kind) {
    u8 d[24];
    i64 n = kc2_fmt_val(d, sizeof d, v, kind);
    if (n > 0) uart_write((const char *)d, (size_t)n);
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

/* ---- Per-domain FPU/SIMD state: XSAVE (XCR0 = x87|SSE[|AVX]) or the FXSAVE fallback ---- */
void fpu_scrub(unsigned d) {
    (void)kcore_leaf_kern_util(fpu_area[d], sizeof fpu_area[d], 0, 0);
}
/* Called under sched_lock after the leaf chose `next`, so no other CPU can resume `prev` before its registers
 * are saved and no domain ever observes another domain's vector registers. */
void fpu_switch(i64 prev, i64 next) {
    if (prev == next) return;
    if (prev >= 0) fpu_save_area(fpu_area[prev], (int)xsave_mode);
    if (next >= 0) fpu_restore_area(fpu_area[next], (int)xsave_mode);
}
static void fpu_detect(void) {
    u32 r[4], d[4] = {0, 0, 0, 0};
    u64 out[3];
    cpuid(1, 0, r);
    if ((r[2] >> 26) & 1) cpuid(0xd, 0, d);
    if (kcore_leaf_fpu_detect(r[2], r[3], d[0], (u8 *)out, sizeof out) != 0) panic("CPU lacks FXSR/SSE");
    xsave_mode = out[0];
    xcr0_val = out[1];
    fpu_size = out[2];
}
static void fpu_enable(void) {
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    cr4 |= CR4_BASE | (xsave_mode ? CR4_OSXSAVE : 0);
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4) : "memory");
    if (xsave_mode) {
        __asm__ volatile("xsetbv" : : "c"(0u), "a"((u32)xcr0_val), "d"((u32)(xcr0_val >> 32)) : "memory");
        u32 d[4];
        cpuid(0xd, 0, d);
        fpu_size = d[1];
        if (fpu_size > sizeof fpu_area[0]) panic("XSAVE area exceeds 4 KiB");
    }
}

/* ---- Descriptor tables, kernel W^X page tables and per-CPU state ---- */
_Static_assert(VEC_TIMER == 48 && VEC_SHOOT == 64 && VEC_KICK == 65 && VEC_BLK == 80 && VEC_NET == 81 &&
                   VEC_GPU == 82 && VEC_INP == 83 && VEC_SPURIOUS == 255,
               "IDT vectors ABI mismatch with capstone_kcore_leaves.aln");
static void idt_init(void) {
    void (*const addrs[31])(void) = {
        isr_other, isr_0,  isr_1,  isr_2,  isr_3,  isr_4,  isr_5,  isr_6,  isr_7,  isr_8,  isr_9,
        isr_10,    isr_11, isr_12, isr_13, isr_14, isr_15, isr_16, isr_17, isr_18, isr_19, isr_20,
        isr_21,    isr_48, isr_64, isr_65, isr_80, isr_81, isr_82, isr_83, isr_255,
    };
    if (kcore_leaf_idt_fill((u8 *)idt, sizeof idt, (const u8 *)addrs, sizeof addrs) != 0) panic("idt_fill");
}
/* Expected 4 KiB kernel PTE (address | flags) for physical page `pa` below 6 MiB. */
_Static_assert(G_PVH_INFO == 0x6000ull && G_AP_TRAMP == 0x8000ull && NX_BIT == (1ull << 63),
               "Kernel W^X constants ABI mismatch with capstone_kcore_leaves.aln");
static void kernel_pte_bounds(u64 b[6]) {
    b[0] = (u64)(uintptr_t)__kernel_text_start;
    b[1] = (u64)(uintptr_t)__kernel_text_end;
    b[2] = (u64)(uintptr_t)__kernel_ro_end;
    b[3] = (u64)(uintptr_t)__alien_leaves_vma;
    b[4] = (u64)(uintptr_t)__alien_leaves_end;
    b[5] = capstone_mode;
}
/* Demote the bootstrap huge pages over the kernel image (0..6 MiB) to 4 KiB W^X pages, leave page 0
 * unmapped and mark every other supervisor RAM and MMIO mapping non-executable. */
static void protect_kernel(void) {
    u64 meta[9];
    kernel_pte_bounds(meta);
    meta[6] = (u64)(uintptr_t)kernel_pt[0];
    meta[7] = (u64)(uintptr_t)kernel_pt[1];
    meta[8] = (u64)(uintptr_t)kernel_pt[2];
    if (kcore_leaf_fill_kmaps((u8 *)kernel_pt, sizeof kernel_pt, (u8 *)kernel_pd, sizeof kernel_pd,
                              (const u8 *)meta, sizeof meta) != 0 ||
        kcore_leaf_kern_util((u8 *)kernel_pd_mmio, sizeof kernel_pd_mmio, 4, 0) != 0)
        panic("protect_kernel");
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4 & ~0x80ull) : "memory");
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4) : "memory");
    write_cr3((u64)(uintptr_t)kernel_pml4);
    u32 r0[4], r1[4], r7[4] = {0, 0, 0, 0}, r81[4];
    cpuid(0, 0, r0);
    cpuid(1, 0, r1);
    if (r0[0] >= 7) cpuid(7, 0, r7);
    cpuid(0x80000001u, 0, r81);
    i64 bits = kcore_leaf_cpuid_prot_bits(r1[2], r7[1], r7[2], r81[3], r0[0] >= 7);
    if (bits < 0) panic("CPU lacks NX or SYSCALL");
    cr4_prot_bits = (u64)bits;
    pcid_on = (cr4_prot_bits >> 17) & 1;
}
static void syscall_msrs(void) {
    const struct { u32 m; u64 v; } ms[5] = {
        {0xc0000080u, rdmsr(0xc0000080u) | 0x801ull}, {0xc0000081u, STAR_VAL},
        {0xc0000082u, (u64)(uintptr_t)syscall_entry}, {0xc0000083u, 0}, {0xc0000084u, FMASK_VAL},
    };
    for (unsigned i = 0; i < 5; ++i) wrmsr(ms[i].m, ms[i].v);
    u32 r[4];
    cpuid(1, 0, r);
    if (r[3] & (1u << 11)) /* never inherit a SYSENTER entry point */
        for (u32 m = 0x174; m <= 0x176; ++m) wrmsr(m, 0);
}
static void gdt_tss_load(unsigned c) {
    struct tss64 *t = &tss[c];
    u64 base = (u64)(uintptr_t)t;
    u64 rsp0 = (u64)(uintptr_t)(rsp0_stacks[c] + sizeof rsp0_stacks[c]);
    if (kcore_leaf_tss_fill((u8 *)t, sizeof *t, (i64)rsp0, (i64)(uintptr_t)ist_stacks[c], sizeof ist_stacks[c][0]) != 0)
        panic("tss_fill");
    u64 *g = gdt[c];
    if (kcore_leaf_gdt_fill((u8 *)g, sizeof gdt[c], (i64)base, (i64)(sizeof *t - 1)) != 0) panic("gdt_fill");
    const struct table_ptr gdtr = {sizeof gdt[c] - 1, (u64)(uintptr_t)g};
    const struct table_ptr idtr = {sizeof idt - 1, (u64)(uintptr_t)idt};
    __asm__ volatile("lgdt %0\n\t"
                     "pushq $0x18\n\t"
                     "leaq 1f(%%rip), %%rax\n\t"
                     "pushq %%rax\n\t"
                     "lretq\n"
                     "1:\n\t"
                     "mov $0x20, %%eax\n\t"
                     "mov %%eax, %%ds\n\t"
                     "mov %%eax, %%es\n\t"
                     "mov %%eax, %%ss\n\t"
                     "ltr %w1\n\t"
                     "lidt %2"
                     :
                     : "m"(gdtr), "r"(TSS_SEL), "m"(idtr)
                     : "rax", "memory");
}
static void cpu_init(unsigned c) {
    struct percpu *p = &percpu[c];
    p->self = p;
    p->cpu = c;
    p->kstack = (u64)(uintptr_t)(rsp0_stacks[c] + sizeof rsp0_stacks[c]);
    p->apic = lapic_read(0x20) >> 24;
    p->cr3 = (u64)(uintptr_t)kernel_pml4;
    gdt_tss_load(c);
    fpu_enable();
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4 | cr4_prot_bits) : "memory");
    syscall_msrs();
    const struct { u32 m; u64 v; } gs_msrs[3] = {{0xc0000100u, 0}, {0xc0000101u, (u64)(uintptr_t)p}, {0xc0000102u, 0}};
    for (unsigned i = 0; i < 3; ++i) wrmsr(gs_msrs[i].m, gs_msrs[i].v);
    u64 self, idx;
    __asm__ volatile("mov %%gs:0, %0; mov %%gs:8, %1" : "=r"(self), "=r"(idx));
    p->gs_ok = self == (u64)(uintptr_t)p && idx == c;
    const struct { u32 off, v; } lap[4] = {{0x80, 0}, {0xf0, 0x100 | VEC_SPURIOUS}, {0x350, LVT_MASKED}, {0x360, LVT_MASKED}};
    for (unsigned i = 0; i < 4; ++i) lapic_write(lap[i].off, lap[i].v);
    lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0);
}
/* Read back live control registers, MSRs and XCR0 and publish this CPU's protection snapshot. */
static void record_cpu_prot(struct percpu *p) {
    u64 gen = __atomic_load_n(&prot_req_gen, __ATOMIC_ACQUIRE);
    if (__atomic_load_n(&p->prot_gen, __ATOMIC_RELAXED) == gen) return;
    u64 cr0, cr4, xcr0 = 0;
    __asm__ volatile("mov %%cr0, %0; mov %%cr4, %1" : "=r"(cr0), "=r"(cr4));
    if (xsave_mode) {
        u32 lo, hi;
        __asm__ volatile("xgetbv" : "=a"(lo), "=d"(hi) : "c"(0u));
        xcr0 = ((u64)hi << 32) | lo;
    }
    u64 regs[13] = {cr0, cr4, rdmsr(0xc0000080u), xcr0, rdmsr(0xc0000082u), rdmsr(0xc0000081u), rdmsr(0xc0000084u),
                    rdmsr(0xc0000102u), xsave_mode, cr4_prot_bits, (u64)(uintptr_t)syscall_entry, xcr0_val, kernel_pt[0][0]};
    (void)kc2_record_cpu_prot((u8 *)percpu, sizeof percpu, (i64)p->cpu, (const u8 *)regs, sizeof regs);
    __atomic_store_n(&p->prot_gen, gen, __ATOMIC_RELEASE);
}

/* ---- Boot parameters, LAPIC calibration and AP bring-up ---- */
_Static_assert(sizeof(struct hvm_start_info) == 56 && offsetof(struct hvm_start_info, cmdline_paddr) == 24 &&
                   G_PVH_END == 28672,
               "hvm_start_info ABI mismatch with capstone_kcore_leaves.aln");
static void parse_boot(void) {
    const u8 *si = (const u8 *)(uintptr_t)boot_info;
    u64 out[3];
    i64 cp = kcore_leaf_parse_boot(si, sizeof(struct hvm_start_info), 0, 0, (u8 *)out, sizeof out);
    if (cp < 0) panic("PVH start_info without a command line");
    const u8 *cmd = (const u8 *)(uintptr_t)(u64)cp;
    i64 clen = 0;
    while (cmd[clen]) ++clen;
    if (kcore_leaf_parse_boot(si, sizeof(struct hvm_start_info), cmd, clen + 1, (u8 *)out, sizeof out) != 0)
        panic("bad cpus= or tsc_khz= boot parameter");
    tsc_khz = out[0];
    ncpu_req = out[1];
    capstone_mode = out[2];
}
static void lapic_calibrate(void) {
    lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0xffffffff);
    u64 t0 = rdtsc(), span = tsc_khz / 4;
    while (rdtsc() - t0 < span) pause();
    lapic_khz = (0xffffffffu - lapic_read(0x390)) * 4;
    lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0);
    if (lapic_khz < 1000) panic("LAPIC timer did not count");
}
static int wait_online(unsigned c, u64 ms) {
    u64 t0 = rdtsc();
    while (!__atomic_load_n(&percpu[c].online, __ATOMIC_ACQUIRE))
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
    return 1;
}
static inline u64 rdtsc_ser(void) {
    __asm__ volatile("lfence" ::: "memory");
    u64 v = rdtsc();
    __asm__ volatile("lfence" ::: "memory");
    return v;
}
#define TSC_PROBE_ROUNDS 8u
static void smp_boot(void) {
    ncpu = 1;
    mbox[MB_APIC] = (u8)percpu[0].apic;
    for (unsigned c = 0; c < MAX_CPUS; ++c) g_ap_tsc_offset_cyc[c] = 0;
    if (ncpu_req > 1) {
        /* Issue INIT IPIs to all APs up front and wait once, then SIPI strictly one AP at a time
         * (preserving entry.S single ap_boot_stack_top ownership during 32-bit trampoline). */
        for (unsigned c = 1; c < ncpu_req; ++c) {
            mbox[MB_APIC + c] = (u8)c;
            if (ipi_send(LAPIC, LAPIC_LEN, c, 0x4500) != 0) panic("INIT IPI");
        }
        delay_us(20);
        u64 sipi = 0x4600 | (G_AP_TRAMP >> 12);
        for (unsigned c = 1; c < ncpu_req; ++c) {
            if (ipi_send(LAPIC, LAPIC_LEN, c, (i64)sipi) != 0) panic("SIPI");
            if (!wait_online(c, 50)) {
                if (ipi_send(LAPIC, LAPIC_LEN, c, (i64)sipi) != 0 || !wait_online(c, 1000)) panic("AP did not start");
            }
            if (percpu[c].apic != c) panic("unexpected AP APIC id");
            ++ncpu;
        }
    }
    /* Multi-round minimum-RTT Cristian/NTP probe per AP: isolates true vCPU TSC skew from host
     * preemption noise and calibrates g_ap_tsc_offset_cyc[c] = (ap_tsc - bsp_mid) at min-RTT. */
    u64 tp[5] = {~0ull, 0, 0, 0, 0};
    for (unsigned c = 1; c < ncpu; ++c) {
        for (unsigned r = 1; r <= TSC_PROBE_ROUNDS; ++r) {
            u64 tok = ((u64)c << 8) | (u64)r;
            u64 bsp_before = rdtsc_ser();
            __atomic_store_n(&g_tsc_probe_cpu, tok, __ATOMIC_RELEASE);
            while (__atomic_load_n(&g_tsc_probe_done, __ATOMIC_ACQUIRE) != tok) pause();
            u64 bsp_after = rdtsc_ser();
            u64 ap_tsc = __atomic_load_n(&g_tsc_probe_ap_tsc, __ATOMIC_ACQUIRE);
            (void)kcore_leaf_tsc_probe_step((u8 *)tp, sizeof tp, (i64)bsp_before, (i64)bsp_after, (i64)ap_tsc, (i64)r);
        }
        g_ap_tsc_offset_cyc[c] = (i64)tp[2];
        (void)kcore_leaf_tsc_probe_step((u8 *)tp, sizeof tp, 0, 0, 0, 0);
    }
    u64 tm[5] = {3, tp[3], tp[4], tsc_khz, 0};
    (void)kc2_kern_trap_timer(st, ST_LEN, (u8 *)percpu, sizeof percpu, (u8 *)tm, sizeof tm);
    g_max_vcpu_tsc_skew_us = tm[0];
    g_max_vcpu_tsc_rtt_us = tm[1];
}
void kick_cpu(unsigned c) {
    if (c < ncpu && c != cpu_id()) ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK);
}

/* ---- Scheduler glue: the leaves pick and swap contexts; the glue switches FPU state and CR3 under the lock ---- */
static void switch_cr3(struct percpu *p, u64 cr3) {
    if (__atomic_load_n(&p->cr3, __ATOMIC_RELAXED) != cr3) {
        write_cr3(cr3); /* no PCID no-flush bit: a resumed PCID always starts with a cold TLB */
        __atomic_store_n(&p->cr3, cr3, __ATOMIC_RELEASE);
    }
}
static void finish_switch(unsigned c, i64 prev, i64 next) {
    fpu_switch(prev, next);
    if (next >= 0) {
        doms[next].cpu_mask |= 1u << c;
        __atomic_or_fetch(&doms[next].loaded_cpu_mask, 1u << c, __ATOMIC_SEQ_CST);
    }
    switch_cr3(&percpu[c], next >= 0 ? doms[next].cr3 : (u64)(uintptr_t)kernel_pml4);
    __atomic_add_fetch(&percpu[c].cr3_gen, 1, __ATOMIC_RELEASE);
}
void resched_locked(u64 *f, unsigned c) {
    i64 prev = (i64)g64(st, ST_CPU(c) + P_CUR);
    i64 next = sched_tick(st, ST_LEN, f, CTX_BYTES, c);
    if (next < -1) panic("sched_tick rejected the scheduler table");
    finish_switch(c, prev, next);
}
/* Mask the timer before EOI and publish `stopped` only after CR3 and accounting are final. */
static int begin_stop_if_idle(struct percpu *p, i64 next) {
    u64 m[5] = {1, p->cpu, (u64)next, 0, 0};
    if (kc2_kern_trap_timer(st, ST_LEN, (u8 *)percpu, sizeof percpu, (u8 *)m, sizeof m) == 1) {
        lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0);
        __atomic_store_n(&p->timer_on, 0, __ATOMIC_RELEASE);
        return 1;
    }
    return 0;
}
static void timer_tick(u64 *f, int eoi) {
    u64 t0 = rdtsc();
    unsigned c = cpu_id();
    struct percpu *p = &percpu[c];
    if ((f[F_CS] & 3) == 0 && (i64)g64(st, ST_CPU(c) + P_CUR) >= 0) {
        if (capstone_mode && c == 0) capstone_timer_tick();
        if (eoi) lapic_eoi(LAPIC, LAPIC_LEN); /* a syscall waiting for I/O is never preempted */
        return;
    }
    if (capstone_mode && c == 0) capstone_timer_tick();
    spin_lock(&sched_lock);
    if (c == 0 && sched_deadline) {
        u64 dm[5] = {2, t0, sched_deadline, 0, 0};
        i64 dr = kc2_kern_trap_timer(st, ST_LEN, (u8 *)percpu, sizeof percpu, (u8 *)dm, sizeof dm);
        if (dr & 2) {
            run_timed_out = (u64)(dr & 1);
            sched_deadline = 0;
        }
    }
    resched_locked(f, c);
    i64 next = (i64)g64(st, ST_CPU(c) + P_CUR);
    spin_unlock(&sched_lock);
    int stopping = begin_stop_if_idle(p, next);
    if (eoi) lapic_eoi(LAPIC, LAPIC_LEN);
    p->tick_cycles += rdtsc() - t0;
    ++p->ticks;
    if (stopping) __atomic_store_n(&p->stopped, 1, __ATOMIC_RELEASE);
}
/* Ring-3 exception: record the fault through the leaf, which marks the domain faulted and picks the next one. */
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
    if (begin_stop_if_idle(&percpu[c], next)) {
        __atomic_store_n(&percpu[c].stopped, 1, __ATOMIC_RELEASE);
        return 1;
    }
    return 0;
}
/* Shootdown IPI: capture the sequence (acquire), then the address, flush and acknowledge exactly that sequence. */
static void shoot_ipi(void) {
    unsigned c = cpu_id();
    u64 seq = __atomic_load_n((const volatile u64 *)(mbox + MB_SEQ), __ATOMIC_ACQUIRE);
    invlpg(__atomic_load_n((const volatile u64 *)(mbox + MB_VA), __ATOMIC_ACQUIRE));
    ++percpu[c].shoot_ipis;
    tlb_ack(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, c, (i64)seq);
}
static _Noreturn void kernel_trap(const u64 *f) {
    __asm__ volatile("cli");
    spin_lock(&print_lock);
    u64 lv = (u64)(uintptr_t)__alien_leaves_vma, rip = f[F_RIP];
    u64 meta[7] = {2, f[F_VEC], f[F_ERR], rip, read_cr2(), cpu_id(),
                   (f[F_VEC] == 6 && rip >= lv && rip < (u64)(uintptr_t)__alien_leaves_end) ? 1ull : 0ull};
    u8 buf[384];
    i64 n = kc2_fmt_kern_msg((const u8 *)percpu, sizeof percpu, (const u8 *)meta, sizeof meta, buf, sizeof buf);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
    poweroff(1);
}
void trap_dispatch(u64 *f) {
    check_entry_flags();
    unsigned c = cpu_id();
    u64 m[5] = {0, c, f[F_VEC], f[F_CS], f[F_RFLAGS]};
    i64 act = kc2_kern_trap_timer(st, ST_LEN, (u8 *)percpu, sizeof percpu, (u8 *)m, sizeof m);
    if (act == 0) timer_tick(f, 1);
    else if (act == 1) lapic_eoi(LAPIC, LAPIC_LEN);
    else if (act == 2) shoot_ipi();
    else if (act == 3) {
        record_cpu_prot(&percpu[c]);
        lapic_eoi(LAPIC, LAPIC_LEN);
        if (__atomic_load_n(&percpu[c].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 0);
    } else if (act >= 4 && act <= 7) dev_irq((unsigned)(act - 4));
    else if (act == 9) domain_fault(f, f[F_VEC]);
    else if (act != 8) kernel_trap(f);
}
static void start_timer(struct percpu *p, u64 count) {
    if (!count || count > 0xffffffffull || lapic_timer(LAPIC, LAPIC_LEN, LVT_PERIODIC | VEC_TIMER, (i64)count) != 0)
        panic("cannot start LAPIC timer");
    __atomic_store_n(&p->stopped, 0, __ATOMIC_RELEASE);
    __atomic_store_n(&p->timer_on, 1, __ATOMIC_RELEASE);
}
/* Run fn(cpu, ctx) concurrently on BSP and all idle APs during Stage-1 (strictly before scheduler start). */
void stage1_par_run(void (*fn)(unsigned cpu, void *ctx), void *ctx) {
    if (ncpu <= 1) {
        fn(0, ctx);
        return;
    }
    __atomic_store_n(&g_s1_par_fn, fn, __ATOMIC_RELEASE);
    __atomic_store_n(&g_s1_par_ctx, ctx, __ATOMIC_RELEASE);
    __atomic_store_n(&g_s1_par_done, 0, __ATOMIC_RELEASE);
    __atomic_add_fetch(&g_s1_par_gen, 1, __ATOMIC_ACQ_REL);
    for (unsigned c = 1; c < ncpu; ++c) kick_cpu(c);
    fn(0, ctx);
    while (__atomic_load_n(&g_s1_par_done, __ATOMIC_ACQUIRE) < ncpu - 1) pause();
    __atomic_store_n(&g_s1_par_fn, 0, __ATOMIC_RELEASE);
}

/* Idle loop of every AP: wakes on IPIs, runs Stage-1 parallel work hooks, and starts its LAPIC timer. */
static _Noreturn void ap_idle(struct percpu *p) {
    for (;;) {
        u64 s1g = __atomic_load_n(&g_s1_par_gen, __ATOMIC_ACQUIRE);
        if (s1g != ap_s1_seen[p->cpu]) {
            ap_s1_seen[p->cpu] = s1g;
            void (*fn)(unsigned, void *) = __atomic_load_n(&g_s1_par_fn, __ATOMIC_ACQUIRE);
            void *ctx = __atomic_load_n(&g_s1_par_ctx, __ATOMIC_ACQUIRE);
            if (fn) fn(p->cpu, ctx);
            __atomic_add_fetch(&g_s1_par_done, 1, __ATOMIC_RELEASE);
            continue;
        }
        u64 cmd = __atomic_load_n(&sched_cmd, __ATOMIC_ACQUIRE);
        if (cmd != p->seen_cmd) {
            if ((cmd & 1) && (sched_count >> 32 & (1ull << p->cpu))) start_timer(p, sched_count & 0xffffffffu);
            __atomic_store_n(&p->seen_cmd, cmd, __ATOMIC_RELEASE);
            continue;
        }
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
}
_Noreturn void ap_main(u64 apic) {
    if (apic == 0 || apic >= MAX_CPUS) panic("AP APIC id out of range");
    cpu_init((unsigned)apic);
    __atomic_store_n(&percpu[apic].online, 1, __ATOMIC_RELEASE);
    for (unsigned r = 1; r <= TSC_PROBE_ROUNDS; ++r) {
        u64 tok = (apic << 8) | (u64)r;
        while (__atomic_load_n(&g_tsc_probe_cpu, __ATOMIC_ACQUIRE) != tok) pause();
        __atomic_store_n(&g_tsc_probe_ap_tsc, rdtsc_ser(), __ATOMIC_RELEASE);
        __atomic_store_n(&g_tsc_probe_done, tok, __ATOMIC_RELEASE);
    }
    ap_idle(&percpu[apic]);
}
_Static_assert(sizeof(struct percpu) == 256 && offsetof(struct percpu, tick_cycles) == 168 &&
                   offsetof(struct percpu, syscalls) == 208 && offsetof(struct percpu, dirty_faults) == 232,
               "percpu stats ABI mismatch with capstone_kcore_leaves.aln");
void st_reset(void) {
    (void)kcore_leaf_kern_util(st, ST_LEN, 1, 0);
    (void)kcore_leaf_kern_util((u8 *)percpu, sizeof percpu, 3, 0);
}
void sched_start_aps(u32 mask, u64 count) {
    if (!count || count > 0xffffffffull) panic("AP timer count out of range");
    for (unsigned c = 1; c < ncpu; ++c)
        if (mask & (1u << c)) __atomic_store_n(&percpu[c].stopped, 0, __ATOMIC_RELAXED);
    sched_count = ((u64)mask << 32) | count;
    __atomic_store_n(&sched_cmd, (sched_cmd | 1) + 2, __ATOMIC_RELEASE);
    for (unsigned c = 1; c < ncpu; ++c)
        if ((mask & (1u << c)) && ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK) != 0) panic("scheduler start IPI");
}
_Static_assert(offsetof(struct percpu, stopped) == 64 && offsetof(struct percpu, timer_on) == 56 &&
                   offsetof(struct percpu, seen_cmd) == 88,
               "percpu stop-wait ABI mismatch with capstone_kcore_leaves.aln");
static int wait_stopped(u32 mask, u64 ms) {
    u64 t0 = rdtsc(), wp[3] = {ncpu, mask, __atomic_load_n(&sched_cmd, __ATOMIC_ACQUIRE)};
    for (;;) {
        __atomic_thread_fence(__ATOMIC_ACQUIRE);
        i64 c = kcore_leaf_wait_stopped_cpu((const u8 *)percpu, sizeof percpu, (const u8 *)wp, sizeof wp);
        if (c < 0) return 1;
        if (c && ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK) != 0) return 0;
        /* CPU 0's timer is off: open an interrupt window so a device completion routed here (VEC_BLK) can
         * wake an AP sleeping in blk_kernel_read inside a syscall, letting it return and stop. */
        if (c) __asm__ volatile("sti; pause; cli" ::: "memory");
        delay_us(50);
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
    }
}
int sched_stop_aps(u32 mask) {
    spin_lock(&sched_lock);
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    spin_unlock(&sched_lock);
    return wait_stopped(mask, 2000);
}
/* Runs every runnable domain on all vCPUs until none is live or `ms` elapse; returns 1 on a timeout. */
int run_domains(u64 ms, u64 quantum_us, u64 *elapsed_us) {
    u32 all = (1u << ncpu) - 1;
    u64 count = lapic_khz * quantum_us / 1000, t0 = rdtsc();
    p64(st, ST_STOP, 0);
    run_timed_out = 0;
    sched_deadline = t0 + ms * tsc_khz;
    sched_start_aps(all & ~1u, count);
    start_timer(&percpu[0], count);
    while (!__atomic_load_n(&percpu[0].stopped, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    *elapsed_us = (rdtsc() - t0) * 1000 / tsc_khz;
    if (!wait_stopped(all, 2000)) panic("an AP did not stop its scheduler");
    return (int)run_timed_out;
}

/* SYSRET guard: resume only a canonical user RIP inside the user window and an RSP inside it (CVE-2012-0217). */
_Static_assert(U_LO == 0x40000000ull && U_HI == 0x40200000ull && U_STACK_TOP == 0x40200000ull &&
                   USEL_CODE == 0x33 && USEL_DATA == 0x2b && KSEL_CODE == 0x18 &&
                   F_RIP == 17 && F_CS == 18 && F_RSP == 20 && F_SS == 21,
               "SYSRET guard ABI mismatch with capstone_kcore_leaves.aln");
int sysret_ok(const u64 *f) { return kcore_leaf_sysret_ok((const u8 *)f, 22 * 8) == 1; }
static int sysret_guard_selftest(void) {
    u64 f[22];
    return kcore_leaf_sysret_selftest((u8 *)f, sizeof f) == 1;
}

/* ---- Shell reports ---- */
void cmd_smp(void) {
    u64 meta[7] = {0, ncpu, 0, 0, 0, 0, 0};
    u8 buf[384];
    i64 n = kc2_fmt_kern_msg((const u8 *)percpu, sizeof percpu, (const u8 *)meta, sizeof meta, buf, sizeof buf);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
}
static int kernel_maps_ok(void) {
    u64 b[6];
    kernel_pte_bounds(b);
    u64 meta[7] = {
        kernel_pml4[0], kernel_pdpt[3], (u64)(uintptr_t)kernel_pdpt, (u64)(uintptr_t)kernel_pd_mmio,
        (u64)(uintptr_t)kernel_pt[0], (u64)(uintptr_t)kernel_pt[1], (u64)(uintptr_t)kernel_pt[2]
    };
    return kcore_leaf_check_kmaps_pt((const u8 *)kernel_pt, sizeof kernel_pt, (const u8 *)b, sizeof b) == 1 &&
           kcore_leaf_check_kmaps_pd((const u8 *)kernel_pd, sizeof kernel_pd, (const u8 *)kernel_pd_mmio,
                                     sizeof kernel_pd_mmio, (const u8 *)meta, sizeof meta) == 1;
}
_Static_assert(sizeof(tss) == MAX_CPUS * 104 && sizeof(ist_stacks[0]) == 40960 &&
                   offsetof(struct percpu, apic) == 32 && offsetof(struct percpu, gs_ok) == 72 &&
                   offsetof(struct percpu, prot_ok) == 80 && offsetof(struct percpu, cr0) == 112 &&
                   offsetof(struct percpu, cr4) == 120 && offsetof(struct percpu, efer) == 128 &&
                   offsetof(struct percpu, shoot_ipis) == 184 && offsetof(struct percpu, faults) == 192,
               "TSS/IST/percpu ABI mismatch with capstone_kcore_leaves.aln / capstone_kcore2_leaves.aln");
static int ist_ok(void) {
    return kcore_leaf_ist_ok((const u8 *)idt, sizeof idt, (const u8 *)tss, sizeof tss,
                             (i64)(uintptr_t)ist_stacks, (i64)ncpu) == 1;
}
void cmd_prot(void) {
    u64 want_gen = __atomic_add_fetch(&prot_req_gen, 1, __ATOMIC_RELEASE);
    record_cpu_prot(&percpu[0]);
    for (unsigned c = 1; c < ncpu; ++c) ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK);
    int synced = 1;
    u64 t0 = rdtsc();
    for (unsigned c = 1; c < ncpu && synced; ++c)
        while (__atomic_load_n(&percpu[c].prot_gen, __ATOMIC_ACQUIRE) != want_gen) {
            if (rdtsc() - t0 > 200ull * tsc_khz) {
                synced = 0;
                break;
            }
            pause();
        }
    u64 meta[12] = {(u64)synced, ncpu, cr4_prot_bits, umip_cpuid_bit(),
                    __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED), (u64)kernel_maps_ok(), (u64)ist_ok(),
                    (u64)sysret_guard_selftest() | ((u64)(kernel_pt[0][0] == 0) << 1),
                    xcr0_val, xsave_mode, fpu_size, pcid_on};
    u8 buf[512];
    i64 n = kc2_fmt_prot((const u8 *)percpu, sizeof percpu, (const u8 *)meta, sizeof meta, buf, sizeof buf);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
}

_Noreturn void kernel_main(void) {
    uart_init();
    parse_boot();
    boot_tsc = rdtsc();
    out8(0x21, 0xff); /* the 8259 PICs stay masked: the IOAPIC delivers device interrupts */
    out8(0xa1, 0xff);
    idt_init();
    protect_kernel();
    fpu_detect();
    if (!kcore_leaf_sys_check(3, (i64)rdmsr(0x1bu), (i64)(lapic_read(0x20) >> 24), 0, 0))
        panic("unexpected BSP xAPIC configuration");
    cpu_init(0);
    percpu[0].online = 1;
    lapic_calibrate();
    smp_boot();
    st_reset();
    dom_boot();
    dev_boot();
    if (capstone_mode) capstone_boot_stage1();
    u64 bm[7] = {1, ncpu, tsc_khz, lapic_khz,
                 (xsave_mode ? 1ull : 0ull) | (pcid_on ? 2ull : 0ull) | (dev_blk_ok() ? 4ull : 0ull) |
                     (dev_net_ok() ? 8ull : 0ull), 0, 0};
    u8 buf[384];
    i64 n = kc2_fmt_kern_msg((const u8 *)percpu, sizeof percpu, (const u8 *)bm, sizeof bm, buf, sizeof buf);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
    cmd_smp();
    shell_loop();
}
