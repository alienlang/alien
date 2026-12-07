/* AlienOS SMP + VirtIO-Net guest kernel: freestanding x86-64 platform glue. Per-CPU GDT/TSS/IST stacks
 * and GS_BASE, INIT-SIPI-SIPI AP bring-up, the serial shell and the domain address spaces live here.
 * Scheduling decisions, context save/restore, LAPIC timer/EOI/IPI writes, PTE updates, the TLB shootdown
 * protocol, the virtio-net driver and the network stack run in the leaves (Typed Alien-S, or the C -O3
 * twin in net_c.c for the comparison build). */
#include <stddef.h>
#include <stdint.h>

#include "smp_net.h"

typedef int64_t i64;
typedef uint64_t u64;
typedef uint32_t u32;
typedef uint16_t u16;
typedef uint8_t u8;

/* ---- Leaves: slices are (pointer, byte length) pairs ---- */
extern i64 vnet_init(void *mmio, i64 mn, void *net, i64 nl);
extern i64 net_poll(void *mmio, i64 mn, void *net, i64 nl, i64 budget);
extern i64 vnet_reset(void *mmio, i64 mn);
extern i64 csum_add(const void *net, i64 nl, i64 off, i64 n, i64 acc);
extern i64 csum_fold(i64 s);
extern i64 sched_tick(void *st, i64 sn, void *f, i64 fn, i64 cpu);
extern i64 sched_fault(void *st, i64 sn, void *f, i64 fn, i64 cpu, i64 vec);
extern i64 lapic_eoi(void *l, i64 ln);
extern i64 lapic_timer(void *l, i64 ln, i64 lvt, i64 count);
extern i64 ipi_send(void *l, i64 ln, i64 apic, i64 icr);
extern i64 tlb_unmap(void *pt, i64 pn, i64 va);
extern i64 tlb_map(void *pt, i64 pn, i64 va, i64 pte);
extern i64 tlb_shoot(void *mb, i64 mn, void *l, i64 ln, i64 mask, i64 va);
extern i64 tlb_wait(const void *mb, i64 mn, i64 mask, i64 seq, i64 limit);
extern i64 tlb_ack(void *mb, i64 mn, void *l, i64 ln, i64 cpu, i64 seq);
extern i64 pte_encode(i64 phys, i64 flags, i64 nx);
extern i64 obj_init(void *objs, i64 on, i64 id, i64 owner, i64 kind);
extern i64 obj_revoke_all(void *objs, i64 on, i64 id);
extern i64 cap_mint(void *caps, i64 cn, const void *objs, i64 on, i64 slot_obj, i64 rights);
extern i64 cap_check(const void *caps, i64 cn, const void *objs, i64 on, i64 slot, i64 req);
extern i64 cap_revoke_slot(void *caps, i64 cn, i64 slot);
extern const char smp_leaves_name[];

/* ---- Assembly ---- */
extern void isr_0(void), isr_1(void), isr_2(void), isr_3(void), isr_4(void), isr_5(void), isr_6(void);
extern void isr_7(void), isr_8(void), isr_9(void), isr_10(void), isr_11(void), isr_12(void), isr_13(void);
extern void isr_14(void), isr_15(void), isr_16(void), isr_17(void), isr_18(void), isr_19(void), isr_20(void);
extern void isr_21(void), isr_22(void), isr_23(void), isr_24(void), isr_25(void), isr_26(void), isr_27(void);
extern void isr_28(void), isr_29(void), isr_30(void), isr_31(void);
extern void isr_48(void), isr_64(void), isr_65(void), isr_255(void), isr_other(void);
extern u8 u_spin[], u_count[], u_probe[], u_dirty_ud[], u_dirty_pf[], u_dirty_gp[], u_umip[], user_code_start[];
extern u8 ap_tramp_start[];
extern u8 __kernel_text_start[], __kernel_text_end[], __kernel_ro_end[], __alien_leaves_vma[], __alien_leaves_end[];
extern u64 kernel_pml4[512], kernel_pdpt[512], kernel_pd[512], kernel_pd_mmio[512];
extern u32 boot_info;
extern u8 __image_end[];

#define LAPIC ((void *)(uintptr_t)G_LAPIC)
#define LAPIC_LEN 4096
#define VNET ((void *)(uintptr_t)G_VNET_MMIO)
#define NETP ((u8 *)(uintptr_t)G_NET)
#define LEAVES_LO 0x400000u
#define LEAVES_HI 0x500000u
#define DOM_BYTES 0x8000u
#define SHARED_FRAME (G_DOM_POOL + ST_ND * DOM_BYTES)
#define PROBE_MAGIC 0x5a5a5a5a5a5a5a5aull
#define KIND_SPIN 1
#define KIND_COUNT 2
#define KIND_PROBE 3
#define KIND_DIRTY_UD 4 /* `witness` domains: AC|DF then #UD, #PF, #GP; SGDT (UMIP witness) */
#define KIND_DIRTY_PF 5
#define KIND_DIRTY_GP 6
#define KIND_UMIP 7
#define LVT_MASKED 0x10000u
#define LVT_PERIODIC 0x20000u
#define UVA(sym) (U_CODE + (u64)((sym) - user_code_start))
#define RFLAGS_DF (1ull << 10)
#define RFLAGS_AC (1ull << 18)
/* Exceptions a Ring-3 domain can raise by itself; anything else (NMI, #DF, #MC, reserved or virtualization
 * vectors) is a kernel-level event and panics even when the saved CS is Ring 3. */
#define DOMAIN_FAULT_VECS                                                                                  \
    ((1u << 0) | (1u << 1) | (1u << 3) | (1u << 4) | (1u << 5) | (1u << 6) | (1u << 7) | (1u << 10) |      \
     (1u << 11) | (1u << 12) | (1u << 13) | (1u << 14) | (1u << 16) | (1u << 17) | (1u << 19) | (1u << 21))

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
/* GS_BASE points here; gs:0 is the self pointer and gs:8 the CPU index. */
struct percpu {
    struct percpu *self;
    u64 cpu, apic, cr3;
    volatile u64 online, timer_on, stopped, gs_ok, prot_ok, seen_cmd;
    volatile u64 cr0, cr4, efer, prot_gen;
    u64 tick_cycles, ticks, shoot_ipis, faults, kicks, dirty_traps;
    u64 dirty_faults; /* Ring-3 domain faults (not ticks or IPIs) whose saved RFLAGS had both AC and DF set */
} __attribute__((aligned(64)));

_Static_assert(sizeof(struct tss64) == 104, "x86 TSS layout");
_Static_assert(sizeof(struct gate64) == 16, "x86 IDT gate layout");

static struct percpu percpu[MAX_CPUS];
static _Alignas(4096) u64 kernel_pt0[512];
static _Alignas(4096) u64 kernel_pt2[512];
static u64 cr4_prot_bits;
static _Alignas(16) u64 gdt[MAX_CPUS][8];
static _Alignas(16) struct tss64 tss[MAX_CPUS];
static _Alignas(16) struct gate64 idt[256];
static _Alignas(16) u8 rsp0_stacks[MAX_CPUS][16384];
static _Alignas(16) u8 irq_stacks[MAX_CPUS][8192];
static _Alignas(16) u8 df_stacks[MAX_CPUS][4096];
static _Alignas(16) u8 nmi_stacks[MAX_CPUS][4096];
static _Alignas(64) u8 st[ST_LEN];
static _Alignas(64) u8 mbox[MBOX_LEN];
static _Alignas(16) u8 mem_caps[8 * 32], mem_objs[8 * 16];
static volatile u32 sched_lock, print_lock;
static volatile u64 sched_deadline, sched_cmd, sched_count, prot_req_gen;
static volatile u64 flag_leaks; /* Ring-0 C entries that observed RFLAGS.AC or RFLAGS.DF set (must stay 0) */
static u64 tsc_khz, lapic_khz, ncpu_req, ncpu, net_ok;
static i64 net_rc;

/* ---- Small freestanding helpers ---- */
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
static inline void out8(u16 port, u8 v) { __asm__ volatile("outb %0,%1" : : "a"(v), "Nd"(port)); }
static inline void out16(u16 port, u16 v) { __asm__ volatile("outw %0,%1" : : "a"(v), "Nd"(port)); }
static inline u8 in8(u16 port) {
    u8 v;
    __asm__ volatile("inb %1,%0" : "=a"(v) : "Nd"(port));
    return v;
}
static inline u16 in16(u16 port) {
    u16 v;
    __asm__ volatile("inw %1,%0" : "=a"(v) : "Nd"(port));
    return v;
}
static inline u64 rdtsc(void) {
    u32 lo, hi;
    __asm__ volatile("lfence; rdtsc" : "=a"(lo), "=d"(hi) : : "memory");
    return ((u64)hi << 32) | lo;
}
static inline void pause(void) { __asm__ volatile("pause" ::: "memory"); }
static inline u64 read_rflags(void) {
    u64 f;
    __asm__ volatile("pushfq; popq %0" : "=r"(f) : : "memory");
    return f;
}
/* Every Ring-0 C entry point (kernel_main, ap_main, trap_dispatch) runs this first: the entry stubs must have
 * cleared AC (SMAP override) and DF (string direction) before any C code, whatever the interrupted context set. */
static inline void check_entry_flags(void) {
    if (read_rflags() & (RFLAGS_AC | RFLAGS_DF)) __atomic_add_fetch(&flag_leaks, 1, __ATOMIC_RELAXED);
}
static inline u64 rdmsr(u32 msr) {
    u32 lo, hi;
    __asm__ volatile("rdmsr" : "=a"(lo), "=d"(hi) : "c"(msr));
    return ((u64)hi << 32) | lo;
}
static inline void wrmsr(u32 msr, u64 v) {
    __asm__ volatile("wrmsr" : : "c"(msr), "a"((u32)v), "d"((u32)(v >> 32)));
}
static inline u64 read_cr2(void) {
    u64 v;
    __asm__ volatile("mov %%cr2, %0" : "=r"(v));
    return v;
}
static inline void write_cr3(u64 v) { __asm__ volatile("mov %0, %%cr3" : : "r"(v) : "memory"); }
static inline void invlpg(u64 va) { __asm__ volatile("invlpg (%0)" : : "r"(va) : "memory"); }
static inline unsigned cpu_id(void) {
    u64 c;
    __asm__ volatile("mov %%gs:8, %0" : "=r"(c));
    return (unsigned)c;
}
static inline u32 lapic_read(u32 off) { return *(volatile u32 *)(uintptr_t)(G_LAPIC + off); }
static inline void lapic_write(u32 off, u32 v) { *(volatile u32 *)(uintptr_t)(G_LAPIC + off) = v; }
static void spin_lock(volatile u32 *l) {
    while (__atomic_exchange_n(l, 1, __ATOMIC_ACQUIRE))
        while (*l) pause();
}
static void spin_unlock(volatile u32 *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
static u64 g64(const u8 *p, u64 off) {
    u64 v;
    memcpy(&v, p + off, 8);
    return v;
}
static u32 g32(const u8 *p, u64 off) {
    u32 v;
    memcpy(&v, p + off, 4);
    return v;
}
static void p64(u8 *p, u64 off, u64 v) { memcpy(p + off, &v, 8); }
static void p32(u8 *p, u64 off, u32 v) { memcpy(p + off, &v, 4); }
static void p16(u8 *p, u64 off, u16 v) { memcpy(p + off, &v, 2); }
static u64 vread64(const u8 *p, u64 off) { return *(const volatile u64 *)(p + off); }

/* ---- Polled COM1 ---- */
static void uart_init(void) {
    out8(0x3f9, 0);
    out8(0x3fb, 0x80);
    out8(0x3f8, 1);
    out8(0x3f9, 0);
    out8(0x3fb, 3);
    out8(0x3fa, 7);
    out8(0x3fc, 3);
}
static void uart_write(const char *s, size_t n) {
    while (n) {
        size_t c = n > 16 ? 16 : n;
        n -= c;
        while (!(in8(0x3fd) & 0x20)) pause();
        __asm__ volatile("rep outsb" : "+S"(s), "+c"(c) : "d"((u16)0x3f8) : "memory");
    }
}
static void print(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    uart_write(s, n);
}
static void num(u64 v) {
    char d[20];
    size_t i = sizeof d;
    do {
        d[--i] = (char)('0' + v % 10);
        v /= 10;
    } while (v);
    uart_write(d + i, sizeof d - i);
}
static void snum(i64 v) {
    if (v < 0) {
        print("-");
        num(0 - (u64)v);
    } else num((u64)v);
}
static void hex(u64 v) {
    char d[18] = "0x";
    for (int i = 0; i < 16; ++i) d[2 + i] = "0123456789abcdef"[(v >> (60 - 4 * i)) & 15];
    uart_write(d, 18);
}
static void kv(const char *k, u64 v) {
    print(" ");
    print(k);
    print("=");
    num(v);
}
static u8 uart_get(void) {
    while (!(in8(0x3fd) & 1)) pause();
    return in8(0x3f8);
}
static int readline(char *line, size_t cap) {
    size_t n = 0;
    int over = 0;
    for (;;) {
        u8 ch = uart_get();
        if (ch == '\n' || ch == '\r') break;
        if (ch >= ' ' && ch <= '~') {
            if (n + 1 < cap) line[n++] = (char)ch;
            else over = 1;
        }
    }
    line[n] = 0;
    return !over;
}
static _Noreturn void poweroff(int failure) {
    while (!(in8(0x3fd) & 0x40)) pause();
    out16(G_SHUTDOWN_PORT, failure ? 0x2001 : 0x2000);
    for (;;) __asm__ volatile("cli; hlt");
}
static _Noreturn void panic(const char *why) {
    spin_lock(&print_lock);
    print("kernel panic: ");
    print(why);
    print("\n");
    poweroff(1);
}
static void delay_us(u64 us) {
    u64 t0 = rdtsc(), n = tsc_khz * us / 1000;
    while (rdtsc() - t0 < n) pause();
}

/* ---- Per-CPU descriptor tables, GS_BASE and LAPIC ---- */
static void set_gate(unsigned v, void (*isr)(void), u8 ist) {
    u64 a = (u64)(uintptr_t)isr;
    idt[v] = (struct gate64){(u16)a, KSEL_CODE, ist, 0x8e, (u16)(a >> 16), (u32)(a >> 32), 0};
}
static void idt_init(void) {
    /* One stub per architectural exception vector, so vectors that push an error code (#VC, #SX) keep the frame
     * layout exact instead of reaching the error-less isr_other. */
    static void (*const exc[32])(void) = {isr_0,  isr_1,  isr_2,  isr_3,  isr_4,  isr_5,  isr_6,  isr_7,
                                          isr_8,  isr_9,  isr_10, isr_11, isr_12, isr_13, isr_14, isr_15,
                                          isr_16, isr_17, isr_18, isr_19, isr_20, isr_21, isr_22, isr_23,
                                          isr_24, isr_25, isr_26, isr_27, isr_28, isr_29, isr_30, isr_31};
    for (unsigned v = 0; v < 256; ++v) set_gate(v, isr_other, 0);
    for (unsigned v = 0; v < 32; ++v) set_gate(v, exc[v], 0);
    set_gate(2, isr_2, 3); /* NMI must not overwrite a double-fault frame. */
    set_gate(8, isr_8, 1);
    /* Timer, shootdown and kick share IST2: interrupt gates never nest them on one CPU. */
    set_gate(VEC_TIMER, isr_48, 2);
    set_gate(VEC_SHOOT, isr_64, 2);
    set_gate(VEC_KICK, isr_65, 2);
    set_gate(VEC_SPURIOUS, isr_255, 2);
}
/* Demote bootstrap huge pages containing kernel code and leaves to 4 KiB W^X pages,
 * unmap page 0, and mark all remaining supervisor RAM and MMIO non-executable. */
static void protect_kernel(void) {
    const u64 nx = 1ull << 63, pg_base = 0x101ull; /* P | G */
    u64 text_lo = (u64)(uintptr_t)__kernel_text_start;
    u64 text_hi = (u64)(uintptr_t)__kernel_text_end;
    u64 ro_hi = (u64)(uintptr_t)__kernel_ro_end;
    u64 leaves_vma = (u64)(uintptr_t)__alien_leaves_vma;
    u64 leaves_lo = leaves_vma & ~4095ull;
    u64 leaves_hi = (u64)(uintptr_t)__alien_leaves_end;
    int has_leaves = leaves_hi > leaves_vma;
    kernel_pt0[0] = 0;
    for (u64 i = 1; i < 512; ++i) {
        u64 pa = i * 4096ull;
        int exec = (pa == G_AP_TRAMP) || (pa >= text_lo && pa < text_hi);
        int ro = pa >= text_hi && pa < ro_hi;
        kernel_pt0[i] = pa | pg_base | (exec ? 0ull : ro ? nx : (2ull | nx));
    }
    for (u64 i = 0; i < 512; ++i) {
        u64 pa = 0x400000ull + i * 4096ull;
        int exec = has_leaves && pa >= leaves_lo && pa < leaves_hi;
        kernel_pt2[i] = pa | pg_base | (exec ? 0ull : (2ull | nx));
    }
    kernel_pd[0] = (u64)(uintptr_t)kernel_pt0 | 3ull;
    kernel_pd[1] |= nx;
    kernel_pd[2] = (u64)(uintptr_t)kernel_pt2 | 3ull;
    for (unsigned i = 3; i < 512; ++i) kernel_pd[i] |= nx;
    for (unsigned i = 0; i < 512; ++i) kernel_pd_mmio[i] |= nx;
    /* Toggle CR4.PGE to flush pre-existing global 2 MiB TLB entries on the BSP. */
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4 & ~0x80ull) : "memory");
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4) : "memory");
    write_cr3((u64)(uintptr_t)kernel_pml4);
    u32 a, b, c, d;
    __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(0u));
    cr4_prot_bits = 0;
    if (a >= 7) {
        __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(7u), "c"(0u));
        if (b & (1u << 7)) cr4_prot_bits |= (1ull << 20);  /* SMEP */
        if (b & (1u << 20)) cr4_prot_bits |= (1ull << 21); /* SMAP */
        if (c & (1u << 2)) cr4_prot_bits |= (1ull << 11);  /* UMIP: Ring-3 SGDT/SIDT/SLDT/SMSW/STR fault */
    }
}
/* Read back live CR0, CR4 and IA32_EFER on the current CPU and publish the protection snapshot. */
static void record_cpu_prot(struct percpu *p) {
    u64 gen = __atomic_load_n(&prot_req_gen, __ATOMIC_ACQUIRE);
    /* A delayed or duplicate kick must not rewrite a snapshot after publishing its generation. */
    if (__atomic_load_n(&p->prot_gen, __ATOMIC_RELAXED) == gen) return;
    u64 cr0, cr3, cr4;
    __asm__ volatile("mov %%cr0, %0; mov %%cr3, %1; mov %%cr4, %2" : "=r"(cr0), "=r"(cr3), "=r"(cr4));
    u64 efer = rdmsr(0xc0000080u);
    p->cr0 = cr0;
    p->cr4 = cr4;
    p->efer = efer;
    p->prot_ok = (cr0 & 0x8001000bull) == 0x8001000bull && /* PG | WP | TS | MP | PE */
                 (cr4 & (cr4_prot_bits | 0x20ull)) == (cr4_prot_bits | 0x20ull) && /* PAE */
                 (efer & 0xc01ull) == 0xc00ull && /* NXE | LMA, no SCE */
                 cr3 == (u64)(uintptr_t)kernel_pml4 && kernel_pt0[0] == 0;
    __atomic_store_n(&p->prot_gen, gen, __ATOMIC_RELEASE);
}
static void cpu_init(unsigned c) {
    struct percpu *p = &percpu[c];
    struct tss64 *t = &tss[c];
    u64 base = (u64)(uintptr_t)t;
    p->self = p;
    p->cpu = c;
    p->apic = lapic_read(0x20) >> 24;
    p->cr3 = (u64)(uintptr_t)kernel_pml4;
    memset(t, 0, sizeof *t);
    t->rsp[0] = (u64)(uintptr_t)(rsp0_stacks[c] + sizeof rsp0_stacks[c]);
    t->ist[0] = (u64)(uintptr_t)(df_stacks[c] + sizeof df_stacks[c]);
    t->ist[1] = (u64)(uintptr_t)(irq_stacks[c] + sizeof irq_stacks[c]);
    t->ist[2] = (u64)(uintptr_t)(nmi_stacks[c] + sizeof nmi_stacks[c]);
    t->iomap = sizeof *t;
    u64 *g = gdt[c];
    g[0] = 0;
    g[1] = 0x00cf9a000000ffffull;
    g[2] = 0x00cf92000000ffffull;
    g[3] = 0x00af9a000000ffffull;
    g[4] = 0x00cff2000000ffffull;
    g[5] = 0x00affa000000ffffull;
    g[6] = (sizeof *t - 1) | ((base & 0xffffffull) << 16) | 0x890000000000ull | ((base & 0xff000000ull) << 32);
    g[7] = base >> 32;
    const struct table_ptr gdtr = {sizeof gdt[c] - 1, (u64)(uintptr_t)g};
    const struct table_ptr idtr = {sizeof idt - 1, (u64)(uintptr_t)idt};
    __asm__ volatile("lgdt %0\n\t"
                     "pushq $0x18\n\t"
                     "leaq 1f(%%rip), %%rax\n\t"
                     "pushq %%rax\n\t"
                     "lretq\n"
                     "1:\n\t"
                     "mov $0x10, %%eax\n\t"
                     "mov %%eax, %%ds\n\t"
                     "mov %%eax, %%es\n\t"
                     "mov %%eax, %%ss\n\t"
                     "ltr %w1\n\t"
                     "lidt %2"
                     :
                     : "m"(gdtr), "r"(0x30), "m"(idtr)
                     : "rax", "memory");
    u64 cr0, cr4;
    __asm__ volatile("mov %%cr0, %0; mov %%cr4, %1" : "=r"(cr0), "=r"(cr4));
    cr0 |= 0x1000aull; /* WP | TS | MP */
    cr4 |= cr4_prot_bits;
    __asm__ volatile("mov %0, %%cr0; mov %1, %%cr4" : : "r"(cr0), "r"(cr4) : "memory");
    wrmsr(0xc0000101, (u64)(uintptr_t)p); /* IA32_GS_BASE */
    wrmsr(0xc0000102, 0);                 /* IA32_KERNEL_GS_BASE: the Ring-3 GS base */
    u64 self, idx;
    __asm__ volatile("mov %%gs:0, %0; mov %%gs:8, %1" : "=r"(self), "=r"(idx));
    p->gs_ok = self == (u64)(uintptr_t)p && idx == c;
    lapic_write(0x80, 0);
    lapic_write(0xf0, 0x100 | VEC_SPURIOUS);
    lapic_write(0x350, LVT_MASKED);
    lapic_write(0x360, LVT_MASKED);
    lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0);
}

/* ---- Boot parameters, LAPIC calibration and AP bring-up ---- */
/* Appends one decimal digit, saturating to ~0 so an overlong number can never wrap into the accepted range. */
static u64 dec_push(u64 v, char ch) {
    u64 d = (u64)(ch - '0');
    return v > (~0ull - d) / 10 ? ~0ull : v * 10 + d;
}
/* Value of `key=` in the n-byte command line s (0 when absent); the scan never leaves the PVH page. */
static u64 cmdline_value(const char *s, u64 n, const char *key) {
    for (u64 i = 0; i < n && s[i]; ++i) {
        u64 j = i;
        const char *k = key;
        while (*k && j < n && s[j] == *k) ++j, ++k;
        if (*k == 0 && j < n && s[j] == '=' && (i == 0 || s[i - 1] == ' ')) {
            u64 v = 0;
            for (++j; j < n && s[j] >= '0' && s[j] <= '9'; ++j) v = dec_push(v, s[j]);
            return v;
        }
    }
    return 0;
}
static void parse_boot(void) {
    const struct hvm_start_info *si = (const void *)(uintptr_t)boot_info;
    if (si->magic != 0x336ec578u || si->cmdline_paddr < 0x1000 || si->cmdline_paddr >= G_PVH_END)
        panic("PVH start_info without a command line");
    const char *cmd = (const char *)(uintptr_t)si->cmdline_paddr;
    tsc_khz = cmdline_value(cmd, G_PVH_END - si->cmdline_paddr, "tsc_khz");
    ncpu_req = cmdline_value(cmd, G_PVH_END - si->cmdline_paddr, "cpus");
    if (tsc_khz < 100000 || tsc_khz > 100000000 || ncpu_req < 1 || ncpu_req > MAX_CPUS)
        panic("bad cpus= or tsc_khz= boot parameter");
}
static void lapic_calibrate(void) {
    lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0xffffffff);
    u64 t0 = rdtsc();
    while (rdtsc() - t0 < tsc_khz * 2) pause();
    lapic_khz = (0xffffffffu - lapic_read(0x390)) / 2;
    lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0);
    if (lapic_khz < 1000) panic("LAPIC timer did not count");
}
static int wait_online(unsigned c, u64 ms) {
    u64 t0 = rdtsc();
    while (!__atomic_load_n(&percpu[c].online, __ATOMIC_ACQUIRE))
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
    return 1;
}
static void smp_boot(void) {
    ncpu = 1;
    mbox[MB_APIC] = (u8)percpu[0].apic;
    for (unsigned c = 1; c < ncpu_req; ++c) {
        mbox[MB_APIC + c] = (u8)c;
        /* MultiProcessor Specification timing: 10 ms after INIT, 200 us after each SIPI (KVM needs less). */
        if (ipi_send(LAPIC, LAPIC_LEN, c, 0x4500) != 0) panic("INIT IPI");
        delay_us(10000);
        u64 sipi = 0x4600 | (G_AP_TRAMP >> 12);
        if (ipi_send(LAPIC, LAPIC_LEN, c, (i64)sipi) != 0) panic("SIPI");
        delay_us(200);
        if (!wait_online(c, 200)) {
            if (ipi_send(LAPIC, LAPIC_LEN, c, (i64)sipi) != 0 || !wait_online(c, 1000)) panic("AP did not start");
        }
        if (percpu[c].apic != c) panic("unexpected AP APIC id");
        ++ncpu;
    }
}

/* ---- Scheduler glue ---- */
static u64 dom_cr3(i64 d) { return g64(st, ST_DOM(d) + D_CR3); }
static void switch_cr3(struct percpu *p, u64 cr3) {
    if (p->cr3 != cr3) {
        write_cr3(cr3);
        p->cr3 = cr3;
    }
}
/* Mask the timer before EOI, then publish stopped with release ordering only after
 * CR3, EOI and per-CPU accounting updates have finished. */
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
    spin_lock(&sched_lock);
    if (c == 0 && sched_deadline && t0 >= sched_deadline) {
        sched_deadline = 0;
        __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    }
    i64 next = sched_tick(st, ST_LEN, f, CTX_BYTES, c);
    u64 cr3 = next >= 0 ? dom_cr3(next) : (u64)(uintptr_t)kernel_pml4;
    spin_unlock(&sched_lock);
    if (next < -1) panic("sched_tick rejected the scheduler table");
    int stopping = begin_stop_if_idle(p, next);
    switch_cr3(p, cr3);
    if (eoi) lapic_eoi(LAPIC, LAPIC_LEN);
    p->tick_cycles += rdtsc() - t0;
    ++p->ticks;
    if (stopping) __atomic_store_n(&p->stopped, 1, __ATOMIC_RELEASE);
}
static void domain_fault(u64 *f, u64 vec) {
    unsigned c = cpu_id();
    struct percpu *p = &percpu[c];
    u64 cr2 = read_cr2();
    spin_lock(&sched_lock);
    p64(st, ST_CPU(c) + P_CR2, cr2);
    i64 next = sched_fault(st, ST_LEN, f, CTX_BYTES, c, (i64)vec);
    u64 cr3 = next >= 0 ? dom_cr3(next) : (u64)(uintptr_t)kernel_pml4;
    spin_unlock(&sched_lock);
    if (next < -1) panic("sched_fault rejected the fault");
    int stopping = begin_stop_if_idle(p, next);
    switch_cr3(p, cr3);
    ++p->faults;
    if (stopping) __atomic_store_n(&p->stopped, 1, __ATOMIC_RELEASE);
}
/* Shootdown IPI: capture the request sequence first (acquire), then its address, flush, and acknowledge exactly
 * that sequence, so an acknowledgement can never cover an address this CPU has not flushed. */
static void shoot_ipi(void) {
    unsigned c = cpu_id();
    u64 seq = __atomic_load_n((const volatile u64 *)(mbox + MB_SEQ), __ATOMIC_ACQUIRE);
    invlpg(__atomic_load_n((const volatile u64 *)(mbox + MB_VA), __ATOMIC_ACQUIRE));
    ++percpu[c].shoot_ipis;
    tlb_ack(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, c, (i64)seq);
}
static _Noreturn void kernel_trap(const u64 *f) {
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
    if (f[F_VEC] == 6 && rip >= LEAVES_LO && rip < LEAVES_HI) print(" (Alien-S bounds trap)");
    print("\n");
    poweroff(1);
}
void trap_dispatch(u64 *f) {
    check_entry_flags();
    u64 vec = f[F_VEC];
    int user = (f[F_CS] & 3) == 3;
    if (user && (f[F_RFLAGS] & (RFLAGS_AC | RFLAGS_DF))) ++percpu[cpu_id()].dirty_traps;
    if (vec == VEC_TIMER) {
        if (__atomic_load_n(&percpu[cpu_id()].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 1);
        else lapic_eoi(LAPIC, LAPIC_LEN); /* drop a tick latched before the LVT mask */
    } else if (vec == VEC_SHOOT) shoot_ipi();
    else if (vec == VEC_KICK) {
        ++percpu[cpu_id()].kicks;
        record_cpu_prot(&percpu[cpu_id()]);
        lapic_eoi(LAPIC, LAPIC_LEN);
        if (__atomic_load_n(&percpu[cpu_id()].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 0);
    } else if (vec == VEC_SPURIOUS) {
    } else if (user && vec < 32 && (DOMAIN_FAULT_VECS >> vec & 1u)) {
        if ((f[F_RFLAGS] & (RFLAGS_AC | RFLAGS_DF)) == (RFLAGS_AC | RFLAGS_DF)) ++percpu[cpu_id()].dirty_faults;
        domain_fault(f, vec);
    } else kernel_trap(f);
}
static void start_timer(struct percpu *p, u64 count) {
    /* The caller has interrupts disabled until both the timer and accounting are ready. */
    if (!count || count > 0xffffffffull || lapic_timer(LAPIC, LAPIC_LEN, LVT_PERIODIC | VEC_TIMER, (i64)count) != 0)
        panic("cannot start LAPIC timer");
    __atomic_store_n(&p->stopped, 0, __ATOMIC_RELEASE);
    __atomic_store_n(&p->timer_on, 1, __ATOMIC_RELEASE);
}
/* Idle loop of every AP: wakes on IPIs, starts its own LAPIC timer when the BSP posts a new command. */
static _Noreturn void ap_idle(struct percpu *p) {
    for (;;) {
        __asm__ volatile("sti; hlt; cli" ::: "memory");
        u64 cmd = __atomic_load_n(&sched_cmd, __ATOMIC_ACQUIRE); /* pairs with start_aps' release store */
        if (cmd != p->seen_cmd) {
            if ((cmd & 1) && (sched_count >> 32 & (1ull << p->cpu))) start_timer(p, sched_count & 0xffffffffu);
            __atomic_store_n(&p->seen_cmd, cmd, __ATOMIC_RELEASE);
        }
    }
}
_Noreturn void ap_main(u64 apic) {
    check_entry_flags();
    if (apic == 0 || apic >= MAX_CPUS) panic("AP APIC id out of range");
    cpu_init((unsigned)apic);
    __atomic_store_n(&percpu[apic].online, 1, __ATOMIC_RELEASE);
    ap_idle(&percpu[apic]);
}

/* ---- Domains: per-domain PML4/PDPT/PD/PT with the shared supervisor kernel half ---- */
static u8 *dom_base(unsigned d) { return (u8 *)(uintptr_t)(G_DOM_POOL + (u64)d * DOM_BYTES); }
static u8 *dom_pt(unsigned d) { return dom_base(d) + 0x3000; }
static u8 *dom_data(unsigned d) { return dom_base(d) + 0x4000; }
/* Spinning and counting domains start with RFLAGS.AC|DF already set (as their DIRTY_FLAGS prologue sets them), so
 * every tick that interrupts one is a dirty Ring-3 trap and `sched` can require dirty_traps == ticks - idle_ticks. */
static void dom_ctx(unsigned d, u8 *entry) {
    u8 *c = st + ST_DOM(d) + D_CTX;
    int dirty = entry == u_spin || entry == u_count;
    memset(c, 0, CTX_BYTES);
    p64(c, 8 * F_RIP, UVA(entry));
    p64(c, 8 * F_CS, USEL_CODE);
    p64(c, 8 * F_RFLAGS, dirty ? 0x202 | RFLAGS_AC | RFLAGS_DF : 0x202);
    p64(c, 8 * F_RSP, U_DATA + 4096);
    p64(c, 8 * F_SS, USEL_DATA);
}
static void dom_create(unsigned d, unsigned kind, u32 aff) {
    u8 *b = dom_base(d);
    memset(b, 0, 0x5000);
    u64 pml4 = (u64)(uintptr_t)b;
    p64(b, 0, (pml4 + 0x1000) | 7);
    p64(b, 0x1000, kernel_pdpt[0]);
    p64(b, 0x1008, (pml4 + 0x2000) | 7);
    p64(b, 0x1018, kernel_pdpt[3]);
    p64(b, 0x2000, (pml4 + 0x3000) | 7);
    p64(dom_pt(d), 0, (u64)pte_encode((i64)(uintptr_t)user_code_start, 0x5, 0));
    p64(dom_pt(d), 16, (u64)pte_encode((i64)(uintptr_t)dom_data(d), 0x7, 1));
    u8 *e = st + ST_DOM(d);
    memset(e, 0, 80);
    p32(e, D_STATE, DS_RUNNABLE);
    p32(e, D_AFF, aff);
    p32(e, D_KIND, kind);
    p64(e, D_CR3, pml4);
    dom_ctx(d, kind == KIND_SPIN       ? u_spin
               : kind == KIND_PROBE    ? u_probe
               : kind == KIND_DIRTY_UD ? u_dirty_ud
               : kind == KIND_DIRTY_PF ? u_dirty_pf
               : kind == KIND_DIRTY_GP ? u_dirty_gp
               : kind == KIND_UMIP     ? u_umip
                                       : u_count);
}
static void st_reset(void) {
    memset(st, 0, sizeof st);
    for (unsigned c = 0; c < MAX_CPUS; ++c) {
        p64(st, ST_CPU(c) + P_CUR, (u64)-1);
        p64(st, ST_CPU(c) + P_LAST, (u64)-1);
        percpu[c].ticks = percpu[c].tick_cycles = percpu[c].faults = percpu[c].shoot_ipis = 0;
        percpu[c].dirty_traps = percpu[c].dirty_faults = 0;
    }
}
/* Posts a timer start to the APs in `mask` (each programs its own LAPIC) and kicks them out of HLT. */
static void start_aps(u32 mask, u64 count) {
    if (!count || count > 0xffffffffull) panic("AP timer count out of range");
    for (unsigned c = 1; c < ncpu; ++c)
        if (mask & (1u << c)) __atomic_store_n(&percpu[c].stopped, 0, __ATOMIC_RELAXED);
    sched_count = ((u64)mask << 32) | count;
    __atomic_store_n(&sched_cmd, (sched_cmd | 1) + 2, __ATOMIC_RELEASE);
    for (unsigned c = 1; c < ncpu; ++c)
        if ((mask & (1u << c)) && ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK) != 0)
            panic("scheduler start IPI");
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
            delay_us(50);
            if (rdtsc() - t0 > ms * tsc_khz) return 0;
        }
    }
    return 1;
}

/* ---- Shell commands ---- */
static void cmd_smp(void) {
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
static void cmd_prot(void) {
    const u64 nx = 1ull << 63, addr = 0x000ffffffffff000ull;
    const u64 perm = nx | 0x87ull; /* NX | PS/PAT | U | W | P, excluding hardware A/D bits. */
    u64 want_gen = __atomic_add_fetch(&prot_req_gen, 1, __ATOMIC_RELEASE);
    record_cpu_prot(&percpu[0]);
    for (unsigned c = 1; c < ncpu; ++c) ipi_send(LAPIC, LAPIC_LEN, c, 0x4000 | VEC_KICK);
    int synced = 1;
    u64 t0 = rdtsc();
    for (unsigned c = 1; c < ncpu; ++c) {
        while (__atomic_load_n(&percpu[c].prot_gen, __ATOMIC_ACQUIRE) != want_gen) {
            if (rdtsc() - t0 > 200ull * tsc_khz) {
                synced = 0;
                break;
            }
            pause();
        }
    }
    int page0_ok = kernel_pt0[0] == 0;
    u64 text_lo = (u64)(uintptr_t)__kernel_text_start;
    u64 text_hi = (u64)(uintptr_t)__kernel_text_end;
    u64 ro_hi = (u64)(uintptr_t)__kernel_ro_end;
    u64 leaves_vma = (u64)(uintptr_t)__alien_leaves_vma;
    u64 leaves_lo = leaves_vma & ~4095ull;
    u64 leaves_hi = (u64)(uintptr_t)__alien_leaves_end;
    int has_leaves = leaves_hi > leaves_vma;
    int wx_ok = page0_ok &&
                (kernel_pml4[0] & (addr | perm)) == ((u64)(uintptr_t)kernel_pdpt | 3) &&
                (kernel_pdpt[0] & (addr | perm)) == ((u64)(uintptr_t)kernel_pd | 3) &&
                (kernel_pdpt[3] & (addr | perm)) == ((u64)(uintptr_t)kernel_pd_mmio | 3) &&
                (kernel_pd[0] & (addr | perm)) == ((u64)(uintptr_t)kernel_pt0 | 3) &&
                (kernel_pd[2] & (addr | perm)) == ((u64)(uintptr_t)kernel_pt2 | 3);
    for (u64 i = 1; i < 512; ++i) {
        u64 pa = i * 4096ull, e = kernel_pt0[i];
        int exec = (pa == G_AP_TRAMP) || (pa >= text_lo && pa < text_hi);
        int ro = pa >= text_hi && pa < ro_hi;
        u64 want = exec ? 0ull : ro ? nx : (2ull | nx);
        if ((e & (addr | perm)) != (pa | want | 1)) wx_ok = 0;
    }
    for (u64 i = 0; i < 512; ++i) {
        u64 pa = 0x400000ull + i * 4096ull, e = kernel_pt2[i];
        int exec = has_leaves && pa >= leaves_lo && pa < leaves_hi;
        u64 want = exec ? 0ull : (2ull | nx);
        if ((e & (addr | perm)) != (pa | want | 1)) wx_ok = 0;
    }
    for (u64 i = 1; i < 512; ++i)
        if (i != 2 && (kernel_pd[i] & (addr | perm)) != ((i << 21) | nx | 0x83ull)) wx_ok = 0;
    for (u64 i = 0; i < 512; ++i)
        if ((kernel_pd_mmio[i] & (addr | perm)) != ((0xc0000000ull + (i << 21)) | nx | 0x83ull)) wx_ok = 0;
    int cr0_ts_all = synced, cr4_all = synced, no_sce_all = synced, prot_all = synced;
    int smep_all = synced && (cr4_prot_bits & (1ull << 20)) != 0;
    int smap_all = synced && (cr4_prot_bits & (1ull << 21)) != 0;
    for (unsigned c = 0; synced && c < ncpu; ++c) {
        u64 c0 = percpu[c].cr0, c4 = percpu[c].cr4, ef = percpu[c].efer;
        if ((c0 & 0x1000aull) != 0x1000aull) cr0_ts_all = 0;
        if ((c4 & cr4_prot_bits) != cr4_prot_bits) cr4_all = 0;
        if (!(c4 & (1ull << 20))) smep_all = 0;
        if (!(c4 & (1ull << 21))) smap_all = 0;
        if ((ef & 1ull) != 0) no_sce_all = 0;
        if (!percpu[c].prot_ok) prot_all = 0;
    }
    int nmi_ist = idt[2].ist == 3;
    for (unsigned c = 0; c < ncpu; ++c)
        if (tss[c].ist[2] != (u64)(uintptr_t)(nmi_stacks[c] + sizeof nmi_stacks[c])) nmi_ist = 0;
    u64 leaks = __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED);
    int ok = synced && page0_ok && wx_ok && cr0_ts_all && cr4_all && no_sce_all && prot_all && nmi_ist && leaks == 0;
    print(ok ? "prot ok" : "prot fail");
    kv("cpus", ncpu);
    kv("cr0_ts", (u64)cr0_ts_all);
    kv("smep", (u64)smep_all);
    kv("smap", (u64)smap_all);
    kv("wx", (u64)wx_ok);
    kv("no_sce", (u64)no_sce_all);
    kv("nmi_ist", (u64)nmi_ist);
    kv("umip", (cr4_prot_bits >> 11) & 1);
    kv("flag_leaks", leaks);
    print(" page0=");
    print(page0_ok ? "unmapped" : "mapped");
    print("\n");
}

/* Preemptive round robin: domain 0 spins forever on vCPU 0; odd counters share vCPU 0, even ones float. */
static void cmd_sched(u64 ms, u64 ncount, u64 quantum_us) {
    if (ncount > ST_ND - 1 || ms == 0 || ms > 60000 || quantum_us < 50 || quantum_us > 100000) {
        print("error: usage: sched <ms 1..60000> <counters 0..15> <quantum_us 50..100000>\n");
        return;
    }
    u32 all = (1u << ncpu) - 1;
    st_reset();
    dom_create(0, KIND_SPIN, 1);
    for (unsigned i = 1; i <= ncount; ++i) dom_create(i, KIND_COUNT, (i & 1) ? 1u : all);
    u64 count = lapic_khz * quantum_us / 1000, t0 = rdtsc();
    sched_deadline = t0 + ms * tsc_khz;
    start_aps(all & ~1u, count);
    start_timer(&percpu[0], count);
    while (!__atomic_load_n(&percpu[0].stopped, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    u64 elapsed = rdtsc() - t0;
    if (!wait_stopped(all, 2000)) panic("an AP did not stop its scheduler");
    u64 total = 0, minc = ~0ull, ticks = 0, sw = 0, idle = 0, cyc = 0, migr = 0;
    print("sched cpus=");
    num(ncpu);
    kv("doms", ncount + 1);
    kv("ms", ms);
    kv("quantum_us", quantum_us);
    kv("lapic_khz", lapic_khz);
    print("\n");
    for (unsigned d = 0; d <= ncount; ++d) {
        const u8 *e = st + ST_DOM(d);
        u64 cnt = d ? g64(dom_data(d), 0) : 0;
        print("dom=");
        num(d);
        print(d ? " kind=count" : " kind=spin");
        kv("aff", g32(e, D_AFF));
        kv("runs", g64(e, D_RUNS));
        kv("preempts", g64(e, D_PREEMPT));
        kv("migr", g64(e, D_MIGR));
        if (d) kv("count", cnt);
        print("\n");
        migr += g64(e, D_MIGR);
        if (d) {
            total += cnt;
            if (cnt < minc) minc = cnt;
        }
    }
    for (unsigned c = 0; c < ncpu; ++c) {
        const u8 *pc = st + ST_CPU(c);
        ticks += g64(pc, P_TICKS);
        sw += g64(pc, P_SWITCH);
        idle += g64(pc, P_IDLE);
        cyc += percpu[c].tick_cycles;
        print("sched-cpu cpu=");
        num(c);
        kv("ticks", g64(pc, P_TICKS));
        kv("switches", g64(pc, P_SWITCH));
        kv("idle", g64(pc, P_IDLE));
        kv("tick_cyc", percpu[c].ticks ? percpu[c].tick_cycles / percpu[c].ticks : 0);
        print("\n");
    }
    if (ncount == 0) minc = 0;
    u64 dirty = 0, leaks = __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED);
    for (unsigned c = 0; c < ncpu; ++c) dirty += percpu[c].dirty_traps;
    u64 spin_pre = g64(st, ST_DOM(0) + D_PREEMPT), us = elapsed * 1000 / tsc_khz;
    int ok = g64(st, ST_DOM(0) + D_RUNS) > 0 && (ncount == 0 || (minc > 0 && spin_pre > 0)) && leaks == 0;
    print("sched result=");
    print(ok ? "ok" : leaks ? "flag-leak" : "starved");
    kv("spin_preempts", spin_pre);
    kv("min_count", minc);
    kv("total_count", total);
    kv("elapsed_us", us);
    kv("work_per_ms", us ? total * 1000 / us : 0);
    kv("ticks", ticks);
    kv("switches", sw);
    kv("migrations", migr);
    kv("idle_ticks", idle);
    kv("tick_cyc_mean", ticks ? cyc / ticks : 0);
    kv("dirty_traps", dirty);
    kv("flag_leaks", leaks);
    print("\n");
}

static void sort_u64(u64 *a, unsigned n) {
    for (unsigned i = 1; i < n; ++i)
        for (unsigned j = i; j > 0 && a[j - 1] > a[j]; --j) {
            u64 t = a[j];
            a[j] = a[j - 1];
            a[j - 1] = t;
        }
}
static int wait_until(volatile const u64 *word, u64 at_least, u64 ms) {
    u64 t0 = rdtsc();
    while (*word < at_least)
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
    return 1;
}
static int wait_faulted(unsigned d, u64 ms) {
    u64 t0 = rdtsc();
    for (;;) {
        spin_lock(&sched_lock);
        int faulted = g32(st, ST_DOM(d) + D_STATE) == DS_FAULTED;
        spin_unlock(&sched_lock);
        if (faulted) return 1; /* The caller alone can re-arm this domain. */
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
        pause();
    }
}
/* Re-mints every probe's capability to the shared frame, maps it again and restarts the probes. */
static void shoot_arm(unsigned nprobe) {
    for (unsigned d = 0; d < nprobe; ++d) {
        if (cap_mint(mem_caps, sizeof mem_caps, mem_objs, sizeof mem_objs, (i64)d, 3) != 0 ||
            cap_check(mem_caps, sizeof mem_caps, mem_objs, sizeof mem_objs, d, 3) != 1)
            panic("shared-frame capability");
    }
    spin_lock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d) {
        if (tlb_map(dom_pt(d), 4096, (i64)U_SHARED, pte_encode((i64)SHARED_FRAME, 0x5, 1)) != 0) panic("tlb_map");
        p64(dom_data(d), 0, 0);
        p64(dom_data(d), 8, 0);
        dom_ctx(d, u_probe);
        p32(st, ST_DOM(d) + D_STATE, DS_RUNNABLE);
    }
    spin_unlock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d) ipi_send(LAPIC, LAPIC_LEN, d + 1, 0x4000 | VEC_KICK);
}
/* One revocation: unmap from every probe's page table and bump the object epoch under the scheduler lock,
 * IPI exactly the CPUs currently running a probe, wait for their acknowledgements, then check that every
 * probe faulted on its next access to the revoked page. Returns the max reads after the acknowledgement. */
static u64 shoot_once(unsigned nprobe, u64 *full, u64 *ipi) {
    u64 ack_cnt[MAX_CPUS];
    for (unsigned d = 0; d < nprobe; ++d)
        if (!wait_until((volatile const u64 *)dom_data(d), 2, 1000)) panic("probe domain did not run");
    u64 t0 = rdtsc();
    spin_lock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d)
        if (tlb_unmap(dom_pt(d), 4096, (i64)U_SHARED) != 0) panic("tlb_unmap");
    if (obj_revoke_all(mem_objs, sizeof mem_objs, 0) < 2) panic("obj_revoke_all");
    u32 mask = 0;
    for (unsigned c = 0; c < ncpu; ++c) {
        i64 cur = (i64)g64(st, ST_CPU(c) + P_CUR);
        if (cur >= 0 && (u64)cur < nprobe) mask |= 1u << c;
    }
    spin_unlock(&sched_lock);
    u64 t1 = rdtsc();
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, mask, (i64)U_SHARED);
    if (seq < 0 || tlb_wait(mbox, MBOX_LEN, mask, seq, 4000000000ll) < 0) panic("shootdown acknowledgement");
    u64 t2 = rdtsc();
    for (unsigned d = 0; d < nprobe; ++d) ack_cnt[d] = vread64(dom_data(d), 0);
    *full = t2 - t0;
    *ipi = t2 - t1;
    u64 stale = 0;
    for (unsigned d = 0; d < nprobe; ++d) {
        if (!wait_faulted(d, 1000)) panic("probe kept reading a revoked page");
        const u8 *e = st + ST_DOM(d);
        u64 err = g64(e, D_FERR), after = vread64(dom_data(d), 0) - ack_cnt[d];
        if (g32(e, D_FVEC) != 14 || g64(e, D_FCR2) != U_SHARED || (err & 5) != 4 || g32(e, D_FCPU) != d + 1 ||
            g64(e, D_FRIP) != UVA(u_probe) || g64(dom_data(d), 8) != PROBE_MAGIC)
            panic("unexpected probe fault record");
        if (cap_check(mem_caps, sizeof mem_caps, mem_objs, sizeof mem_objs, d, 1) != 0) panic("capability survived");
        if (after > stale) stale = after;
    }
    if (cap_check(mem_caps, sizeof mem_caps, mem_objs, sizeof mem_objs, 0, 1) != 0) panic("revoked cap check");
    return stale;
}
static void print_stats(const char *name, u64 *a, unsigned n) {
    sort_u64(a, n);
    u64 sum = 0;
    for (unsigned i = 0; i < n; ++i) sum += a[i];
    print(" ");
    print(name);
    print("_cyc_med=");
    num(a[n / 2]);
    print(" ");
    print(name);
    print("_ns_med=");
    num(a[n / 2] * 1000000 / tsc_khz);
    print(" ");
    print(name);
    print("_cyc_min=");
    num(a[0]);
    print(" ");
    print(name);
    print("_cyc_mean=");
    num(sum / n);
}
static void cmd_shoot(u64 iters) {
    static u64 full[512], ipi[512];
    if (ncpu < 2) {
        print("shoot result=skip reason=needs-2-cpus\n");
        return;
    }
    if (iters == 0 || iters > 512) {
        print("error: usage: shoot <iters 1..512>\n");
        return;
    }
    unsigned nprobe = (unsigned)ncpu - 1;
    u32 apmask = ((1u << ncpu) - 1) & ~1u;
    st_reset();
    memset(mem_caps, 0, sizeof mem_caps);
    memset(mem_objs, 0, sizeof mem_objs);
    p64((u8 *)(uintptr_t)SHARED_FRAME, 0, PROBE_MAGIC);
    if (obj_init(mem_objs, sizeof mem_objs, 0, 0, 2) != 0) panic("obj_init");
    for (unsigned d = 0; d < nprobe; ++d) {
        dom_create(d, KIND_PROBE, 1u << (d + 1));
        p32(st, ST_DOM(d) + D_STATE, DS_FREE);
    }
    p64(mbox, MB_OTHERS, apmask);
    shoot_arm(nprobe);
    start_aps(apmask, lapic_khz);
    u64 stale = 0, faults = 0;
    for (unsigned i = 0; i < iters; ++i) {
        u64 s = shoot_once(nprobe, &full[i], &ipi[i]);
        if (s > stale) stale = s;
        faults += nprobe;
        if (s > 1) panic("stale TLB read after the shootdown acknowledgement");
        if (i + 1 < iters) shoot_arm(nprobe);
    }
    spin_lock(&sched_lock);
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    spin_unlock(&sched_lock);
    if (!wait_stopped(apmask, 2000)) panic("an AP did not stop its scheduler");
    for (unsigned d = 0; d < nprobe; ++d)
        if (g32(st, ST_DOM(d) + D_STATE) != DS_FAULTED || g64(dom_pt(d), ((U_SHARED >> 12) & 511) * 8) != 0 ||
            cap_check(mem_caps, sizeof mem_caps, mem_objs, sizeof mem_objs, d, 1) != 0)
            panic("probe re-armed after the final shootdown");
    u64 acks = 0;
    for (unsigned c = 1; c < ncpu; ++c) acks += percpu[c].shoot_ipis;
    print("shoot result=ok");
    kv("cpus", ncpu);
    kv("targets", nprobe);
    kv("iters", iters);
    kv("faults", faults);
    kv("ipis", acks);
    kv("stale_max", stale);
    kv("final_revoked", 1);
    print_stats("full", full, (unsigned)iters);
    print_stats("ipi", ipi, (unsigned)iters);
    print("\n");
}

/* Checks one `witness` domain's fault record: vector, error code, faulting vCPU 0 and a RIP inside its stub. */
static int witness_fault_ok(unsigned d, u32 vec, u64 err, u8 *entry) {
    const u8 *e = st + ST_DOM(d);
    u64 rip = g64(e, D_FRIP);
    return g32(e, D_STATE) == DS_FAULTED && g32(e, D_FVEC) == vec && g64(e, D_FERR) == err && g32(e, D_FCPU) == 0 &&
           rip >= UVA(entry) && rip < UVA(entry) + 16;
}
/* Live Ring-3 architectural witness on vCPU 0: three domains set RFLAGS.AC|DF and raise #UD, #PF (read of the
 * unmapped shared page) and #GP (CPL-3 HLT), and a fourth runs SGDT. Exactly 3 dirty domain faults with
 * flag_leaks=0 shows the stubs clear AC and DF before any C code; umip_vec is the SGDT fault vector (13 = #GP)
 * when the live CR4.UMIP is set, else SGDT must store the GDTR and reach #UD (umip_gp=0 umip_vec=0). */
static void cmd_witness(void) {
    static const unsigned kinds[4] = {KIND_DIRTY_UD, KIND_DIRTY_PF, KIND_DIRTY_GP, KIND_UMIP};
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    int umip = (cr4 >> 11) & 1;
    st_reset();
    for (unsigned d = 0; d < 4; ++d) dom_create(d, kinds[d], 1u); /* zeroes each domain's pages, incl. the GDTR slot */
    u64 t0 = rdtsc();
    int faulted = 0;
    start_timer(&percpu[0], lapic_khz); /* 1 ms quantum on vCPU 0 only */
    while (!faulted && rdtsc() - t0 < 2000ull * tsc_khz) {
        __asm__ volatile("sti; hlt; cli" ::: "memory");
        faulted = 1;
        spin_lock(&sched_lock);
        for (unsigned d = 0; d < 4; ++d)
            if (g32(st, ST_DOM(d) + D_STATE) != DS_FAULTED) faulted = 0;
        spin_unlock(&sched_lock);
    }
    spin_lock(&sched_lock);
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    spin_unlock(&sched_lock);
    while (!__atomic_load_n(&percpu[0].stopped, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    u32 uvec = g32(st, ST_DOM(3) + D_FVEC);
    u16 gdt_limit;
    memcpy(&gdt_limit, dom_data(3) + 0x10, 2);
    int umip_ok = umip ? witness_fault_ok(3, 13, 0, u_umip) : witness_fault_ok(3, 6, 0, u_umip) && gdt_limit != 0;
    u64 dirty = percpu[0].dirty_faults, leaks = __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED);
    int ok = faulted && witness_fault_ok(0, 6, 0, u_dirty_ud) && witness_fault_ok(1, 14, 4, u_dirty_pf) &&
             g64(st, ST_DOM(1) + D_FCR2) == U_SHARED && witness_fault_ok(2, 13, 0, u_dirty_gp) && umip_ok &&
             dirty == 3 && leaks == 0 && (cr4 & cr4_prot_bits) == cr4_prot_bits;
    print(ok ? "witness ok" : "witness fail");
    kv("cpus", ncpu);
    kv("dirty_traps", dirty);
    kv("flag_leaks", leaks);
    kv("smep", (cr4 >> 20) & 1);
    kv("smap", (cr4 >> 21) & 1);
    kv("umip", (u64)umip);
    kv("umip_gp", (u64)(umip && uvec == 13));
    kv("umip_vec", umip ? uvec : 0);
    print(" vecs=");
    for (unsigned d = 0; d < 4; ++d) {
        if (d) print(",");
        num(g32(st, ST_DOM(d) + D_FVEC));
    }
    print("\n");
}

/* ---- Network service ---- */
static int port_entry(u64 port) {
    for (int i = 0; i < 4; ++i)
        if (*(u16 *)(NETP + NET_PT + 16 * i) == port && *(u32 *)(NETP + NET_PT + 16 * i + 4) != 0) return i;
    return -1;
}
static void net_boot(void) {
    static const u8 ip[4] = {GUEST_IP_BYTES};
    static const u16 ports[3] = {7, 80, 9000};
    memset(NETP, 0, NET_LEN);
    p64(NETP, H_BASE, G_NET);
    memcpy(NETP + H_IP, ip, 4);
    for (int i = 0; i < 3; ++i) {
        p16(NETP, NET_PT + 16 * i, ports[i]);
        p16(NETP, NET_PT + 16 * i + 2, (u16)i);
        p32(NETP, NET_PT + 16 * i + 4, (u32)(i + 1));
        if (obj_init(NETP + NET_OBJS, 128, i, i + 1, 3) != 0 ||
            cap_mint(NETP + NET_CAPS, 256, NETP + NET_OBJS, 128, i | ((i64)i << 32), 3) != 0)
            panic("service capability");
    }
    net_rc = vnet_init(VNET, G_VNET_MMIO_SIZE, NETP, NET_LEN);
    net_ok = net_rc == 0;
}
static void print_mac(void) {
    for (int i = 0; i < 6; ++i) {
        u8 b = NETP[H_MAC + i];
        char s[3] = {"0123456789abcdef"[b >> 4], "0123456789abcdef"[b & 15], 0};
        if (i) print(":");
        print(s);
    }
}
static void net_counters(void) {
    static const struct {
        const char *k;
        u64 off;
    } c[] = {{"rx", C_RX},         {"tx", C_TX},         {"arp", C_ARP},           {"echo", C_ECHO},
             {"http", C_HTTP},     {"rpc", C_RPC},       {"drop_eth", C_DETH},     {"drop_csum", C_DCSUM},
             {"drop_cap", C_DCAP}, {"drop_port", C_DPORT}, {"drop_other", C_DOTHER}, {"tx_full", C_TXFULL},
             {"kicks", C_KICK},    {"no_kicks", C_NOKICK}};
    for (unsigned i = 0; i < sizeof c / sizeof c[0]; ++i) kv(c[i].k, g64(NETP, c[i].off));
}
static void cmd_net(void) {
    if (!net_ok) {
        print("net: no device\n");
        return;
    }
    u64 busy = 0, frames = 0, batches = 0;
    p64(NETP, H_STOP, 0);
    print("net: ready\n");
    for (;;) {
        u64 t0 = rdtsc();
        i64 n = net_poll(VNET, G_VNET_MMIO_SIZE, NETP, NET_LEN, 32);
        if (n > 0) {
            busy += rdtsc() - t0;
            frames += (u64)n;
            ++batches;
        }
        if (n < 0) {
            /* A malformed used ring is terminal: reset the device so it stops touching guest memory. */
            print("net: error rc=");
            snum(n);
            print(" device reset rc=");
            snum(vnet_reset(VNET, G_VNET_MMIO_SIZE));
            print("\n");
            net_ok = 0;
            return;
        }
        if (vread64(NETP, H_STOP)) break;
        if (n == 0) pause();
    }
    print("net done");
    net_counters();
    kv("batches", batches);
    kv("poll_cyc_per_frame", frames ? busy / frames : 0);
    print("\n");
}
static int eq(const char *a, const char *b) {
    while (*a && *a == *b) ++a, ++b;
    return *a == *b;
}
static void cmd_netcap(const char *op, u64 port) {
    int e = port_entry(port);
    if (e < 0) {
        print("error: unbound port\n");
        return;
    }
    u8 *caps = NETP + NET_CAPS, *objs = NETP + NET_OBJS;
    u64 slot = *(u16 *)(NETP + NET_PT + 16 * e + 2), oid = g64(caps, slot * 32);
    i64 epoch;
    if (eq(op, "revoke")) epoch = obj_revoke_all(objs, 128, (i64)oid);
    else if (eq(op, "grant")) {
        epoch = cap_mint(caps, 256, objs, 128, (i64)(slot | (oid << 32)), 3) == 0 ? (i64)g64(objs, oid * 16) : -1;
    } else {
        print("error: usage: netcap <revoke|grant> <port>\n");
        return;
    }
    print("netcap port=");
    num(port);
    kv("slot", slot);
    print(" epoch=");
    snum(epoch);
    kv("cap", (u64)cap_check(caps, 256, objs, 128, (i64)slot, 1));
    print("\n");
}

/* ---- Command line ---- */
static char *word(char **rest) {
    char *s = *rest;
    while (*s == ' ') ++s;
    char *e = s;
    while (*e && *e != ' ') ++e;
    if (*e) *e++ = 0;
    *rest = e;
    return s;
}
static u64 arg(char **rest, u64 dflt) {
    char *w = word(rest);
    if (!*w) return dflt;
    u64 v = 0;
    for (; *w >= '0' && *w <= '9'; ++w) v = dec_push(v, *w);
    return *w ? ~0ull : v;
}
static void dispatch(char *line) {
    char *rest = line;
    const char *cmd = word(&rest);
    if (!*cmd) return;
    if (eq(cmd, "smp")) cmd_smp();
    else if (eq(cmd, "prot")) cmd_prot();
    else if (eq(cmd, "witness")) cmd_witness();
    else if (eq(cmd, "sched")) {
        u64 ms = arg(&rest, 200), n = arg(&rest, 6), q = arg(&rest, 1000);
        cmd_sched(ms, n, q);
    } else if (eq(cmd, "shoot")) cmd_shoot(arg(&rest, 32));
    else if (eq(cmd, "net")) cmd_net();
    else if (eq(cmd, "netcap")) {
        const char *op = word(&rest);
        cmd_netcap(op, arg(&rest, 0));
    } else if (eq(cmd, "trap")) {
        /* Checked-access probe: a 64-byte view whose checksum range runs past its end must trap in the leaf. */
        print("trap: csum_add over a truncated slice\n");
        csum_fold(csum_add(NETP, 64, 60, 8, 0));
        print("error: the out-of-bounds access returned\n");
    } else if (eq(cmd, "nmi-test")) {
        /* Exercise the fatal vector and its IST gate without injecting an asynchronous event. */
        print("nmi-test: entering fatal handler\n");
        __asm__ volatile("int $2" ::: "memory");
        panic("NMI handler returned");
    } else if (eq(cmd, "io-test")) {
        /* VMM port-policy probe: each access below must stop the VM before this command returns. */
        u64 k = arg(&rest, 9);
        print("io-test: issuing a rejected port access\n");
        while (!(in8(0x3fd) & 0x40)) pause(); /* let the line above reach the VMM first */
        u8 buf[4];
        u8 *p = buf;
        size_t n = 2;
        if (k == 0) (void)in8(0x80);          /* unmodeled port */
        else if (k == 1) (void)in16(0x3f8);   /* COM1 is byte-wide */
        else if (k == 2) (void)in8(G_SHUTDOWN_PORT);
        else if (k == 3) __asm__ volatile("rep insb" : "+D"(p), "+c"(n) : "d"((u16)0x3f8) : "memory"); /* count 2 */
        else if (k == 4) out8(0x3fd, 0);      /* LSR is read-only */
        else {
            print("error: usage: io-test <0..4>\n");
            return;
        }
        panic("rejected port access returned");
    } else if (eq(cmd, "halt")) {
        print("halt\n");
        poweroff(0);
    } else if (eq(cmd, "help")) print("help smp prot witness sched shoot net netcap trap nmi-test io-test halt\n");
    else print("error: unknown command\n");
}

_Noreturn void kernel_main(void) {
    char line[256];
    check_entry_flags();
    uart_init();
    parse_boot();
    out8(0x21, 0xff);
    out8(0xa1, 0xff);
    idt_init();
    protect_kernel();
    /* The reference VMM supplies an enabled xAPIC at G_LAPIC and contiguous IDs starting at zero. */
    u64 apic_base = rdmsr(0x1bu);
    const u64 apic_base_mask = 0x000ffffffffff000ull | 0xc00ull; /* Address, enable and x2APIC bits. */
    if ((apic_base & apic_base_mask) != (G_LAPIC | 0x800ull) || (lapic_read(0x20) >> 24) != 0)
        panic("unexpected BSP xAPIC configuration");
    cpu_init(0);
    percpu[0].online = 1;
    lapic_calibrate();
    smp_boot();
    net_boot();
    print("AlienOS smp-net x86-64 leaves=");
    print(smp_leaves_name);
    kv("cpus", ncpu);
    kv("tsc_khz", tsc_khz);
    kv("lapic_khz", lapic_khz);
    print("\n");
    cmd_smp();
    if (net_ok) {
        print("net=ok mac=");
        print_mac();
        print(" ip=10.0.2.15\n");
    } else {
        print("net=none rc=");
        snum(net_rc);
        print("\n");
    }
    for (;;) {
        print("os> ");
        if (readline(line, sizeof line)) dispatch(line);
        else print("error: line too long\n");
    }
}
