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
_Static_assert(sizeof(struct tss64) == 104, "x86 TSS layout");
_Static_assert(sizeof(struct gate64) == 16, "x86 IDT gate layout");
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
void num(u64 v) {
    char d[20];
    size_t i = sizeof d;
    do {
        d[--i] = (char)('0' + v % 10);
        v /= 10;
    } while (v);
    uart_write(d + i, sizeof d - i);
}
void snum(i64 v) {
    if (v < 0) {
        print("-");
        num(0 - (u64)v);
    } else num((u64)v);
}
void hex(u64 v) {
    char d[18] = "0x";
    for (int i = 0; i < 16; ++i) d[2 + i] = "0123456789abcdef"[(v >> (60 - 4 * i)) & 15];
    uart_write(d, 18);
}
void kv(const char *k, u64 v) {
    char buf[96], d[20];
    size_t kl = 0;
    while (k[kl]) ++kl;
    size_t di = sizeof d;
    do {
        d[--di] = (char)('0' + v % 10);
        v /= 10;
    } while (v);
    size_t dl = sizeof d - di;
    if (kl + dl + 2 <= sizeof buf) {
        buf[0] = ' ';
        memcpy(buf + 1, k, kl);
        buf[1 + kl] = '=';
        memcpy(buf + 2 + kl, d + di, dl);
        uart_write(buf, 2 + kl + dl);
    } else {
        print(" ");
        uart_write(k, kl);
        print("=");
        uart_write(d + di, dl);
    }
}
int uart_readline(char *line, size_t cap) {
    size_t n = 0;
    int over = 0;
    for (;;) {
        while (!(in8(0x3fd) & 1)) pause();
        u8 ch = in8(0x3f8);
        if (ch == '\n' || ch == '\r') break;
        if (ch >= ' ' && ch <= '~') {
            if (n + 1 < cap) line[n++] = (char)ch;
            else over = 1;
        }
    }
    line[n] = 0;
    return !over;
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
    u8 *a = fpu_area[d];
    memset(a, 0, sizeof fpu_area[d]); /* XSTATE_BV = 0: every component restores to its init state */
    a[0] = 0x7f;                      /* FCW = 0x037f */
    a[1] = 0x03;
    p32(a, 24, 0x1f80);               /* MXCSR default; XRSTOR/FXRSTOR load it from memory */
}
/* Called under sched_lock after the leaf chose `next`, so no other CPU can resume `prev` before its registers
 * are saved and no domain ever observes another domain's vector registers. */
void fpu_switch(i64 prev, i64 next) {
    if (prev == next) return;
    if (prev >= 0) fpu_save_area(fpu_area[prev], (int)xsave_mode);
    if (next >= 0) fpu_restore_area(fpu_area[next], (int)xsave_mode);
}
static void fpu_detect(void) {
    u32 r[4];
    cpuid(1, 0, r);
    if (!(r[3] & (1u << 24)) || !(r[3] & (1u << 25))) panic("CPU lacks FXSR/SSE");
    xsave_mode = (r[2] >> 26) & 1;
    int avx = (r[2] >> 28) & 1;
    xcr0_val = 0;
    fpu_size = 512;
    if (xsave_mode) {
        u32 d[4];
        cpuid(0xd, 0, d);
        xcr0_val = 3 | ((avx && (d[0] & 4)) ? 4 : 0);
    }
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
static void set_gate(unsigned v, void (*isr)(void), u8 ist) {
    u64 a = (u64)(uintptr_t)isr;
    idt[v] = (struct gate64){(u16)a, KSEL_CODE, ist, 0x8e, (u16)(a >> 16), (u32)(a >> 32), 0};
}
static void idt_init(void) {
    static void (*const exc[22])(void) = {isr_0,  isr_1,  isr_2,  isr_3,  isr_4,  isr_5,  isr_6,  isr_7,
                                          isr_8,  isr_9,  isr_10, isr_11, isr_12, isr_13, isr_14, isr_15,
                                          isr_16, isr_17, isr_18, isr_19, isr_20, isr_21};
    for (unsigned v = 0; v < 256; ++v) set_gate(v, isr_other, 0);
    for (unsigned v = 0; v < 22; ++v) set_gate(v, exc[v], 0);
    set_gate(8, isr_8, 1);   /* #DF */
    set_gate(2, isr_2, 2);   /* NMI */
    set_gate(18, isr_18, 3); /* #MC */
    set_gate(1, isr_1, 4);   /* #DB */
    set_gate(14, isr_14, 5); /* #PF */
    set_gate(VEC_TIMER, isr_48, 0);
    set_gate(VEC_SHOOT, isr_64, 0);
    set_gate(VEC_KICK, isr_65, 0);
    set_gate(VEC_BLK, isr_80, 0);
    set_gate(VEC_NET, isr_81, 0);
    set_gate(VEC_GPU, isr_82, 0);
    set_gate(VEC_INP, isr_83, 0);
    set_gate(VEC_SPURIOUS, isr_255, 0);
}
/* Expected 4 KiB kernel PTE (address | flags) for physical page `pa` below 6 MiB. */
static u64 kernel_pte_want(u64 pa) {
    const u64 g = 0x101ull; /* P | G */
    u64 text_lo = (u64)(uintptr_t)__kernel_text_start, text_hi = (u64)(uintptr_t)__kernel_text_end;
    u64 ro_hi = (u64)(uintptr_t)__kernel_ro_end, lv = (u64)(uintptr_t)__alien_leaves_vma;
    u64 lv_hi = (u64)(uintptr_t)__alien_leaves_end;
    if (pa == 0) return 0;
    if (capstone_mode && pa == G_PVH_INFO) return pa | g | NX_BIT;
    if (pa == G_AP_TRAMP || (pa >= text_lo && pa < text_hi)) return pa | g;
    if (lv_hi > lv && pa >= (lv & ~4095ull) && pa < lv_hi) return pa | g;
    if (pa >= text_hi && pa < ro_hi) return pa | g | NX_BIT;
    return pa | g | 2ull | NX_BIT;
}
/* Demote the bootstrap huge pages over the kernel image (0..6 MiB) to 4 KiB W^X pages, leave page 0
 * unmapped and mark every other supervisor RAM and MMIO mapping non-executable. */
static void protect_kernel(void) {
    for (u64 i = 0; i < 3 * 512; ++i) kernel_pt[i / 512][i % 512] = kernel_pte_want(i * PG);
    for (unsigned i = 0; i < 3; ++i) kernel_pd[i] = (u64)(uintptr_t)kernel_pt[i] | 3ull;
    for (unsigned i = 3; i < 512; ++i) kernel_pd[i] |= NX_BIT;
    for (unsigned i = 0; i < 512; ++i) kernel_pd_mmio[i] |= NX_BIT;
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4 & ~0x80ull) : "memory");
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4) : "memory");
    write_cr3((u64)(uintptr_t)kernel_pml4);
    u32 r[4];
    cpuid(0, 0, r);
    u32 maxleaf = r[0];
    cpuid(1, 0, r);
    cr4_prot_bits = (r[2] & (1u << 17)) ? (1ull << 17) : 0; /* PCIDE */
    if (maxleaf >= 7) {
        cpuid(7, 0, r);
        if (r[1] & (1u << 7)) cr4_prot_bits |= (1ull << 20);  /* SMEP */
        if (r[1] & (1u << 20)) cr4_prot_bits |= (1ull << 21); /* SMAP */
        if (r[2] & (1u << 2)) cr4_prot_bits |= (1ull << 11);  /* UMIP: Ring-3 SGDT/SIDT/SLDT/SMSW/STR fault */
    }
    pcid_on = (cr4_prot_bits >> 17) & 1;
    cpuid(0x80000001u, 0, r);
    if ((r[3] & ((1u << 20) | (1u << 11))) != ((1u << 20) | (1u << 11))) panic("CPU lacks NX or SYSCALL");
}
static void syscall_msrs(void) {
    wrmsr(0xc0000080u, rdmsr(0xc0000080u) | 0x801ull); /* EFER.SCE | NXE */
    wrmsr(0xc0000081u, STAR_VAL);
    wrmsr(0xc0000082u, (u64)(uintptr_t)syscall_entry);
    wrmsr(0xc0000083u, 0); /* CSTAR: no compatibility-mode user code segment exists */
    wrmsr(0xc0000084u, FMASK_VAL);
    u32 r[4];
    cpuid(1, 0, r);
    if (r[3] & (1u << 11)) { /* never inherit a SYSENTER entry point */
        wrmsr(0x174, 0);
        wrmsr(0x175, 0);
        wrmsr(0x176, 0);
    }
}
static void gdt_tss_load(unsigned c) {
    struct tss64 *t = &tss[c];
    u64 base = (u64)(uintptr_t)t;
    memset(t, 0, sizeof *t);
    t->rsp[0] = (u64)(uintptr_t)(rsp0_stacks[c] + sizeof rsp0_stacks[c]);
    for (unsigned k = 0; k < 5; ++k) t->ist[k] = (u64)(uintptr_t)(ist_stacks[c][k] + sizeof ist_stacks[c][k]);
    t->iomap = sizeof *t;
    u64 *g = gdt[c];
    g[0] = 0;
    g[1] = 0x00cf9a000000ffffull; /* 0x08 code32 (bootstrap) */
    g[2] = 0x00cf92000000ffffull; /* 0x10 data (bootstrap) */
    g[3] = 0x00af9a000000ffffull; /* 0x18 kernel code64 */
    g[4] = 0x00cf92000000ffffull; /* 0x20 kernel data */
    g[5] = 0x00cff2000000ffffull; /* 0x28 user data */
    g[6] = 0x00affa000000ffffull; /* 0x30 user code64 */
    g[7] = (sizeof *t - 1) | ((base & 0xffffffull) << 16) | 0x890000000000ull | ((base & 0xff000000ull) << 32);
    g[8] = base >> 32;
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
    wrmsr(0xc0000100u, 0);                  /* FS_BASE */
    wrmsr(0xc0000101u, (u64)(uintptr_t)p);  /* GS_BASE (kernel) */
    wrmsr(0xc0000102u, 0);                  /* KERNEL_GS_BASE: the Ring-3 GS base */
    u64 self, idx;
    __asm__ volatile("mov %%gs:0, %0; mov %%gs:8, %1" : "=r"(self), "=r"(idx));
    p->gs_ok = self == (u64)(uintptr_t)p && idx == c;
    lapic_write(0x80, 0);
    lapic_write(0xf0, 0x100 | VEC_SPURIOUS);
    lapic_write(0x350, LVT_MASKED);
    lapic_write(0x360, LVT_MASKED);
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
    p->cr0 = cr0;
    p->cr4 = cr4;
    p->efer = rdmsr(0xc0000080u);
    p->xcr0 = xcr0;
    p->lstar = rdmsr(0xc0000082u);
    p->star = rdmsr(0xc0000081u);
    p->fmask = rdmsr(0xc0000084u);
    u64 cr4_want = CR4_BASE | cr4_prot_bits | (xsave_mode ? CR4_OSXSAVE : 0);
    p->prot_ok = (cr0 & (CR0_WANT | CR0_FPU_TRAP)) == CR0_WANT && (cr4 & cr4_want) == cr4_want &&
                 (p->efer & EFER_WANT) == EFER_WANT && p->lstar == (u64)(uintptr_t)syscall_entry &&
                 p->star == STAR_VAL && p->fmask == FMASK_VAL && xcr0 == xcr0_val && kernel_pt[0][0] == 0 &&
                 rdmsr(0xc0000102u) == 0;
    __atomic_store_n(&p->prot_gen, gen, __ATOMIC_RELEASE);
}

/* ---- Boot parameters, LAPIC calibration and AP bring-up ---- */
static u64 cmdline_value(const char *s, const char *key) {
    for (const char *p = s; *p; ++p) {
        const char *a = p, *k = key;
        while (*k && *a == *k) ++a, ++k;
        if (*k == 0 && *a == '=' && (p == s || p[-1] == ' ')) {
            u64 v = 0;
            for (++a; *a >= '0' && *a <= '9'; ++a) v = v * 10 + (u64)(*a - '0');
            return v;
        }
    }
    return 0;
}
static void parse_boot(void) {
    const struct hvm_start_info *si = (const void *)(uintptr_t)boot_info;
    if (si->magic != 0x336ec578u || si->cmdline_paddr == 0 || si->cmdline_paddr >= G_PVH_END)
        panic("PVH start_info without a command line");
    const char *cmd = (const char *)(uintptr_t)si->cmdline_paddr;
    tsc_khz = cmdline_value(cmd, "tsc_khz");
    ncpu_req = cmdline_value(cmd, "cpus");
    capstone_mode = cmdline_value(cmd, "capstone");
    if (tsc_khz < 100000 || ncpu_req < 1 || ncpu_req > MAX_CPUS) panic("bad cpus= or tsc_khz= boot parameter");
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
    u64 max_skew_cyc = 0, max_rtt_cyc = 0;
    for (unsigned c = 1; c < ncpu; ++c) {
        u64 best_rtt = ~0ull, best_diff = 0;
        i64 best_off = 0;
        for (unsigned r = 1; r <= TSC_PROBE_ROUNDS; ++r) {
            u64 tok = ((u64)c << 8) | (u64)r;
            u64 bsp_before = rdtsc_ser();
            __atomic_store_n(&g_tsc_probe_cpu, tok, __ATOMIC_RELEASE);
            while (__atomic_load_n(&g_tsc_probe_done, __ATOMIC_ACQUIRE) != tok) pause();
            u64 bsp_after = rdtsc_ser();
            u64 ap_tsc = __atomic_load_n(&g_tsc_probe_ap_tsc, __ATOMIC_ACQUIRE);
            u64 rtt = bsp_after >= bsp_before ? (bsp_after - bsp_before) : 0ull;
            if (r == 1 || rtt < best_rtt) {
                best_rtt = rtt;
                u64 bsp_mid = bsp_before + rtt / 2ull;
                best_off = (i64)(ap_tsc - bsp_mid);
                best_diff = ap_tsc >= bsp_mid ? (ap_tsc - bsp_mid) : (bsp_mid - ap_tsc);
            }
        }
        g_ap_tsc_offset_cyc[c] = best_off;
        if (best_diff > max_skew_cyc) max_skew_cyc = best_diff;
        if (best_rtt > max_rtt_cyc) max_rtt_cyc = best_rtt;
    }
    g_max_vcpu_tsc_skew_us = tsc_khz ? (max_skew_cyc * 1000ull) / tsc_khz : 0ull;
    g_max_vcpu_tsc_rtt_us = tsc_khz ? (max_rtt_cyc * 1000ull) / tsc_khz : 0ull;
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
static int live_domains(void) {
    for (unsigned d = 0; d < ST_ND; ++d) {
        u32 s = g32(st, ST_DOM(d) + D_STATE);
        if (s == DS_RUNNABLE || s == DS_RUNNING || s == DS_BLOCKED) return 1;
    }
    return 0;
}
/* Mask the timer before EOI and publish `stopped` only after CR3 and accounting are final. */
static int begin_stop_if_idle(struct percpu *p, i64 next) {
    if (next == -1 && __atomic_load_n((const u64 *)(st + ST_STOP), __ATOMIC_ACQUIRE) != 0 &&
        __atomic_load_n(&p->timer_on, __ATOMIC_ACQUIRE)) {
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
    if (c == 0 && sched_deadline && (t0 >= sched_deadline || !live_domains())) {
        run_timed_out = t0 >= sched_deadline && live_domains();
        sched_deadline = 0;
        __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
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
    u64 rip = f[F_RIP];
    print("kernel panic: trap vector=");
    num(f[F_VEC]);
    print(" error=");
    num(f[F_ERR]);
    print(" rip=");
    hex(rip);
    print(" cr2=");
    hex(read_cr2());
    print(" cpu=");
    num(cpu_id());
    u64 lv = (u64)(uintptr_t)__alien_leaves_vma;
    if (f[F_VEC] == 6 && rip >= lv && rip < (u64)(uintptr_t)__alien_leaves_end) print(" (Alien-S bounds trap)");
    print("\n");
    poweroff(1);
}
void trap_dispatch(u64 *f) {
    check_entry_flags();
    u64 vec = f[F_VEC];
    unsigned c = cpu_id();
    if (vec == VEC_TIMER) {
        if (__atomic_load_n(&percpu[c].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 1);
        else lapic_eoi(LAPIC, LAPIC_LEN);
    } else if (vec == VEC_SHOOT) shoot_ipi();
    else if (vec == VEC_KICK) {
        ++percpu[c].kicks;
        record_cpu_prot(&percpu[c]);
        lapic_eoi(LAPIC, LAPIC_LEN);
        if (__atomic_load_n(&percpu[c].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 0);
    } else if (vec == VEC_BLK || vec == VEC_NET || vec == VEC_GPU || vec == VEC_INP) dev_irq((unsigned)(vec - VEC_BLK));
    else if (vec == VEC_SPURIOUS) {
    } else if (vec < 32 && (f[F_CS] & 3) == 3) {
        if (f[F_RFLAGS] & (RFLAGS_AC | RFLAGS_DF)) ++percpu[c].dirty_faults;
        domain_fault(f, vec);
    } else kernel_trap(f);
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
void st_reset(void) {
    memset(st, 0, sizeof st);
    for (unsigned c = 0; c < MAX_CPUS; ++c) {
        p64(st, ST_CPU(c) + P_CUR, (u64)-1);
        p64(st, ST_CPU(c) + P_LAST, (u64)-1);
        percpu[c].ticks = percpu[c].tick_cycles = percpu[c].faults = percpu[c].shoot_ipis = 0;
        percpu[c].syscalls = percpu[c].sysret_fast = percpu[c].sysret_slow = percpu[c].dirty_faults = 0;
    }
}
static void start_aps(u32 mask, u64 count) {
    if (!count || count > 0xffffffffull) panic("AP timer count out of range");
    for (unsigned c = 1; c < ncpu; ++c)
        if (mask & (1u << c)) __atomic_store_n(&percpu[c].stopped, 0, __ATOMIC_RELAXED);
    sched_count = ((u64)mask << 32) | count;
    __atomic_store_n(&sched_cmd, (sched_cmd | 1) + 2, __ATOMIC_RELEASE);
    for (unsigned c = 1; c < ncpu; ++c)
        if ((mask & (1u << c)) && ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK) != 0) panic("scheduler start IPI");
}
static int wait_stopped(u32 mask, u64 ms) {
    u64 t0 = rdtsc();
    u64 want_cmd = __atomic_load_n(&sched_cmd, __ATOMIC_ACQUIRE);
    for (unsigned c = 0; c < ncpu; ++c) {
        if (!(mask & (1u << c))) continue;
        while (!__atomic_load_n(&percpu[c].stopped, __ATOMIC_ACQUIRE) ||
               __atomic_load_n(&percpu[c].timer_on, __ATOMIC_ACQUIRE) ||
               (c > 0 && __atomic_load_n(&percpu[c].seen_cmd, __ATOMIC_ACQUIRE) != want_cmd)) {
            if (c && ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK) != 0) return 0;
            /* CPU 0's timer is off: open an interrupt window so a device completion routed here (VEC_BLK) can
             * wake an AP sleeping in blk_kernel_read inside a syscall, letting it return and stop. */
            if (c) __asm__ volatile("sti; pause; cli" ::: "memory");
            delay_us(50);
            if (rdtsc() - t0 > ms * tsc_khz) return 0;
        }
    }
    return 1;
}
void sched_start_aps(u32 mask, u64 count) { start_aps(mask, count); }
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
    start_aps(all & ~1u, count);
    start_timer(&percpu[0], count);
    while (!__atomic_load_n(&percpu[0].stopped, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    *elapsed_us = (rdtsc() - t0) * 1000 / tsc_khz;
    if (!wait_stopped(all, 2000)) panic("an AP did not stop its scheduler");
    return (int)run_timed_out;
}

/* SYSRET guard: resume only a canonical user RIP inside the user window and an RSP inside it (CVE-2012-0217). */
int sysret_ok(const u64 *f) {
    u64 rip = f[F_RIP], rsp = f[F_RSP];
    return rip >= U_LO && rip < U_HI && rsp > U_LO && rsp <= U_HI && f[F_CS] == USEL_CODE && f[F_SS] == USEL_DATA;
}
static int sysret_guard_selftest(void) {
    u64 f[22] = {0};
    f[F_CS] = USEL_CODE;
    f[F_SS] = USEL_DATA;
    f[F_RIP] = U_LO + 0x100;
    f[F_RSP] = U_STACK_TOP;
    int ok = sysret_ok(f);
    static const u64 bad_rip[4] = {0x800000000000ull, 0xffff800000100000ull, 0x100000ull, U_HI};
    for (unsigned i = 0; i < 4; ++i) {
        f[F_RIP] = bad_rip[i];
        ok &= !sysret_ok(f);
    }
    f[F_RIP] = U_LO;
    f[F_RSP] = 0x800000000000ull;
    ok &= !sysret_ok(f);
    f[F_RSP] = U_STACK_TOP;
    f[F_CS] = KSEL_CODE;
    return ok && !sysret_ok(f);
}

/* ---- Shell reports ---- */
void cmd_smp(void) {
    print("smp cpus=");
    num(ncpu);
    for (unsigned c = 0; c < ncpu; ++c) {
        print(c ? "," : " apic=");
        num(percpu[c].apic);
    }
    for (unsigned c = 0; c < ncpu; ++c) {
        print(c ? "," : " gs=");
        print(percpu[c].gs_ok ? "ok" : "bad");
    }
    print("\n");
}
static int kernel_maps_ok(void) {
    const u64 addr = 0x000ffffffffff000ull, perm = NX_BIT | 0x187ull; /* NX | G | PS | U | W | P */
    int ok = (kernel_pml4[0] & (addr | perm)) == ((u64)(uintptr_t)kernel_pdpt | 3) &&
             (kernel_pdpt[3] & (addr | perm)) == ((u64)(uintptr_t)kernel_pd_mmio | 3);
    for (u64 i = 0; i < 3 * 512; ++i)
        if ((kernel_pt[i / 512][i % 512] & (addr | perm)) != kernel_pte_want(i * PG)) ok = 0;
    for (unsigned i = 0; i < 3; ++i)
        if ((kernel_pd[i] & (addr | perm)) != ((u64)(uintptr_t)kernel_pt[i] | 3)) ok = 0;
    for (u64 i = 3; i < 512; ++i)
        if ((kernel_pd[i] & (addr | perm)) != ((i << 21) | NX_BIT | 0x183ull)) ok = 0;
    for (u64 i = 0; i < 512; ++i)
        if ((kernel_pd_mmio[i] & (addr | perm)) != ((0xc0000000ull + (i << 21)) | NX_BIT | 0x83ull)) ok = 0;
    return ok;
}
static int ist_ok(void) {
    static const u8 want[5][2] = {{8, 1}, {2, 2}, {18, 3}, {1, 4}, {14, 5}};
    int ok = 1;
    for (unsigned k = 0; k < 5; ++k) ok &= idt[want[k][0]].ist == want[k][1];
    for (unsigned c = 0; c < ncpu; ++c)
        for (unsigned k = 0; k < 5; ++k)
            ok &= tss[c].ist[k] == (u64)(uintptr_t)(ist_stacks[c][k] + sizeof ist_stacks[c][k]);
    return ok;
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
    int all = synced, smep = (cr4_prot_bits >> 20) & 1, smap = (cr4_prot_bits >> 21) & 1;
    u64 umip_cpuid = umip_cpuid_bit();
    int umip = (int)((percpu[0].cr4 >> 11) & 1);
    u64 leaks = __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED);
    for (unsigned c = 0; synced && c < ncpu; ++c) all &= (int)percpu[c].prot_ok;
    int wx = kernel_maps_ok(), ist = ist_ok(), guard = sysret_guard_selftest(), page0 = kernel_pt[0][0] == 0;
    print(all && wx && ist && guard && page0 && leaks == 0 && umip == (int)umip_cpuid ? "prot ok" : "prot fail");
    kv("cpus", ncpu);
    kv("cr0_em", (percpu[0].cr0 >> 2) & 1);
    kv("cr0_ts", (percpu[0].cr0 >> 3) & 1);
    kv("cr0_mp", (percpu[0].cr0 >> 1) & 1);
    kv("osfxsr", (percpu[0].cr4 >> 9) & 1);
    kv("osxsave", (percpu[0].cr4 >> 18) & 1);
    print(" xcr0=");
    hex(xcr0_val);
    print(xsave_mode ? " fpu=xsave" : " fpu=fxsave");
    kv("fpu_bytes", fpu_size);
    kv("smep", (u64)smep);
    kv("smap", (u64)smap);
    kv("umip_cpuid", umip_cpuid);
    kv("umip", (u64)umip);
    kv("flag_leaks", leaks);
    kv("pcid", pcid_on);
    kv("sce", percpu[0].efer & 1);
    kv("wx", (u64)wx);
    kv("ist", ist ? 5 : 0);
    kv("sysret_guard", (u64)guard);
    kv("all_cpus", (u64)all);
    print(page0 ? " page0=unmapped\n" : " page0=mapped\n");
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
    u64 apic_base = rdmsr(0x1bu);
    if ((apic_base & (0x000ffffffffff000ull | 0xc00ull)) != (G_LAPIC | 0x800ull) || (lapic_read(0x20) >> 24) != 0)
        panic("unexpected BSP xAPIC configuration");
    cpu_init(0);
    percpu[0].online = 1;
    lapic_calibrate();
    smp_boot();
    st_reset();
    dom_boot();
    dev_boot();
    if (capstone_mode) capstone_boot_stage1();
    print("AlienOS unified x86-64");
    kv("cpus", ncpu);
    kv("tsc_khz", tsc_khz);
    kv("lapic_khz", lapic_khz);
    print(xsave_mode ? " fpu=xsave" : " fpu=fxsave");
    print(pcid_on ? " pcid=on" : " pcid=off");
    print(dev_blk_ok() ? " blk=ok" : " blk=none");
    print(dev_net_ok() ? " net=ok\n" : " net=none\n");
    cmd_smp();
    shell_loop();
}
