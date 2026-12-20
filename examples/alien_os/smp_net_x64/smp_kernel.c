/* AlienOS SMP + VirtIO-Net guest kernel: freestanding x86-64 platform glue. Per-CPU GDT/TSS/IST stacks,
 * GS_BASE, INIT-SIPI-SIPI AP bring-up, timer/IPI synchronization and hardware assembly live here.
 * Scheduling decisions, context save/restore, LAPIC/TLB/capability/VirtIO-Net leaves (net_emit.aln or
 * net_c.c) and W^X, domain setup, shell parser and reporting leaves (smp_kernel_leaves.aln) run in Alien-S. */
#include <stddef.h>
#include <stdint.h>

#include "smp_net.h"

typedef int64_t i64;
typedef uint64_t u64;
typedef uint32_t u32;
typedef uint16_t u16;
typedef uint8_t u8;

/* ---- Core leaves (smp-net-leaves.o or net_c.o): slices are (pointer, byte length) pairs ---- */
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

/* ---- Freestanding Typed Alien-S kernel auxiliary leaves (smp-kernel-leaves.o) ---- */
extern i64 sk_aln_wx_pt(void *pt0, i64 n0, void *pt2, i64 n2, const void *args, i64 an);
extern i64 sk_aln_wx_pd(void *pd, i64 n0, void *pd_mmio, i64 n1, i64 pt0_pa, i64 pt2_pa);
extern i64 sk_aln_parse_boot(const void *cmd, i64 cn, void *out, i64 on);
extern i64 sk_aln_st_reset(void *st_buf, i64 sn, void *pcs, i64 pn);
extern i64 sk_aln_trap_classify(const void *f, i64 fn, void *pcs, i64 pn, i64 cpu);
extern i64 sk_aln_fmt_trap(void *buf, i64 bn, const void *f, i64 fn, i64 cr2, i64 cpu);
extern i64 sk_aln_parse_cmd(const void *line, i64 ln, void *out, i64 on);
extern i64 sk_aln_dom_setup(void *pool, i64 pn, void *st_buf, i64 sn, void *env, i64 en);
extern i64 sk_aln_sort_u64_stats(void *arr, i64 an, void *out, i64 on, i64 n);
extern i64 sk_aln_shoot_ops(const void *st_buf, i64 sn, const void *pool, i64 pn, const void *args, i64 an);
extern i64 sk_aln_fmt_shoot(void *buf, i64 bn, const void *pcs, i64 pn, const void *meta, i64 mn);
extern i64 sk_aln_sched_collect(const void *pool, i64 pn, void *meta, i64 mn, i64 ncnt);
extern i64 sk_aln_sched_fmt_doms(void *buf, i64 bn, const void *st_buf, i64 sn, void *meta, i64 mn);
extern i64 sk_aln_sched_fmt_tail(void *buf, i64 bn, const void *pcs, i64 pn, const void *meta, i64 mn);
extern i64 sk_aln_witness_report(void *buf, i64 bn, const void *st_buf, i64 sn, const void *args, i64 an);
extern i64 sk_aln_fmt_boot(void *buf, i64 bn, const void *pcs, i64 pn, const void *args, i64 an);
extern i64 sk_aln_prot_report(void *buf, i64 bn, const void *pcs, i64 pn, const void *args, i64 an);
extern i64 sk_aln_net_ops(void *buf, i64 bn, void *netp, i64 nn, void *args, i64 an);
extern i64 sk_aln_init_cpu_tables(void *gdt_buf, i64 gn, void *tss_buf, i64 tn, const void *args, i64 an);
extern i64 sk_aln_init_idt(void *idt_buf, i64 in_len, const void *exc, i64 en, const void *misc, i64 mn);
extern i64 sk_aln_record_cpu_prot(void *pcs, i64 pn, const void *regs, i64 rn, i64 c);
extern i64 sk_aln_lapic_op(void *lapic, i64 ln, void *pcs, i64 pn, i64 c, i64 kpml4);
extern i64 sk_aln_check_nmi_ist(const void *tss_buf, i64 tn, const void *idt_buf, i64 in_len, i64 ncpu_v, i64 nmi0);

/* ---- Assembly symbols ---- */
extern void isr_0(void), isr_1(void), isr_2(void), isr_3(void), isr_4(void), isr_5(void), isr_6(void);
extern void isr_7(void), isr_8(void), isr_9(void), isr_10(void), isr_11(void), isr_12(void), isr_13(void);
extern void isr_14(void), isr_15(void), isr_16(void), isr_17(void), isr_18(void), isr_19(void), isr_20(void);
extern void isr_21(void), isr_22(void), isr_23(void), isr_24(void), isr_25(void), isr_26(void), isr_27(void);
extern void isr_28(void), isr_29(void), isr_30(void), isr_31(void);
extern void isr_48(void), isr_64(void), isr_65(void), isr_255(void), isr_other(void);
extern u8 u_spin[], u_count[], u_probe[], u_dirty_ud[], u_dirty_pf[], u_dirty_gp[], u_umip[], user_code_start[];
extern u8 __kernel_text_start[], __kernel_text_end[], __kernel_ro_end[], __alien_leaves_vma[], __alien_leaves_end[];
extern u64 kernel_pml4[512], kernel_pdpt[512], kernel_pd[512], kernel_pd_mmio[512];
extern u32 boot_info;

#define LAPIC ((void *)(uintptr_t)G_LAPIC)
#define LAPIC_LEN 4096
#define VNET ((void *)(uintptr_t)G_VNET_MMIO)
#define NETP ((u8 *)(uintptr_t)G_NET)
#define LEAVES_LO 0x400000u
#define LEAVES_HI 0x500000u
#define DOM_BYTES 0x8000u
#define DOM_POOL ((u8 *)(uintptr_t)G_DOM_POOL)
#define DOM_POOL_LEN ((i64)(ST_ND * DOM_BYTES + 4096u))
#define SHARED_FRAME (G_DOM_POOL + ST_ND * DOM_BYTES)
#define PROBE_MAGIC 0x5a5a5a5a5a5a5a5aull
#define LVT_MASKED 0x10000u
#define LVT_PERIODIC 0x20000u
#define UVA(sym) (U_CODE + (u64)((sym) - user_code_start))
#define RFLAGS_DF (1ull << 10)
#define RFLAGS_AC (1ull << 18)

enum {
    EXC_DE = 0,
    EXC_DB = 1,
    EXC_BP = 3,
    EXC_OF = 4,
    EXC_BR = 5,
    EXC_UD = 6,
    EXC_NM = 7,
    EXC_TS = 10,
    EXC_NP = 11,
    EXC_SS = 12,
    EXC_GP = 13,
    EXC_PF = 14,
    EXC_MF = 16,
    EXC_AC = 17,
    EXC_XM = 19,
    EXC_CP = 21
};

/* Exceptions a Ring-3 domain can raise by itself; anything else (NMI, #DF, #MC, reserved or virtualization
 * vectors) is a kernel-level event and panics even when the saved CS is Ring 3. */
#define DOMAIN_FAULT_VECS                                                                                  \
    ((1u << EXC_DE) | (1u << EXC_DB) | (1u << EXC_BP) | (1u << EXC_OF) | (1u << EXC_BR) | (1u << EXC_UD) | \
     (1u << EXC_NM) | (1u << EXC_TS) | (1u << EXC_NP) | (1u << EXC_SS) | (1u << EXC_GP) | (1u << EXC_PF) | \
     (1u << EXC_MF) | (1u << EXC_AC) | (1u << EXC_XM) | (1u << EXC_CP))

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

_Static_assert(ST_LEN == 8192 && ST_ND == 16 && ST_DOM(1) == 256 && ST_CPU(0) == 4096 &&
               ST_CPU(1) == 4352 && P_CUR == 0 && P_LAST == 8 && P_TICKS == 16 && P_SWITCH == 24 &&
               P_IDLE == 32 && MAX_CPUS == 4 && D_STATE == 0 && D_AFF == 4 && D_KIND == 12 &&
               D_RUNS == 16 && D_PREEMPT == 24 && D_MIGR == 32 && D_CR3 == 40 && D_FVEC == 48 &&
               D_FCPU == 52 && D_FCR2 == 56 && D_FRIP == 64 && D_FERR == 72 && D_CTX == 80 &&
               CTX_BYTES == 176 && F_VEC == 15 && F_ERR == 16 && F_RIP == 17 && F_CS == 18 &&
               F_RFLAGS == 19 && F_RSP == 20 && F_SS == 21 && NET_PT == 256 && NET_CAPS == 512 &&
               NET_OBJS == 768 && NET_LEN == 274432 && G_NET == 25165824 && G_DOM_POOL == 16777216 &&
               DOM_BYTES == 32768u && DOM_POOL_LEN == 528384 && (SHARED_FRAME - G_DOM_POOL) == 524288u &&
               PROBE_MAGIC == 6510615555426900570ull && LEAVES_LO == 4194304u && LEAVES_HI == 5242880u &&
               H_BASE == 0 && H_MAC == 40 && H_IP == 48 && C_RX == 128 && C_TX == 136 && C_ARP == 144 &&
               C_ECHO == 152 && C_HTTP == 160 && C_RPC == 168 && C_DETH == 176 && C_DCSUM == 184 &&
               C_DCAP == 192 && C_DOTHER == 200 && C_TXFULL == 208 && C_KICK == 216 && C_NOKICK == 224 &&
               C_DPORT == 232 && SVC_ECHO == 1 && SVC_HTTP == 2 && SVC_RPC == 3 && USEL_DATA == 0x23 &&
               USEL_CODE == 0x2b && KSEL_CODE == 0x18 && U_DATA == 0x40002000ull &&
               U_SHARED == 0x40003000ull && DS_FREE == 0 && DS_RUNNABLE == 1 && DS_FAULTED == 3 &&
               G_AP_TRAMP == 0x8000ull && VEC_TIMER == 48 && VEC_SHOOT == 64 && VEC_KICK == 65 &&
               VEC_SPURIOUS == 255 && LVT_MASKED == 65536u && (LVT_MASKED | VEC_TIMER) == 65584u,
               "smp_net.h constants must match sk_aln_* leaves");
_Static_assert(sizeof(struct percpu) == 192 && MAX_CPUS * sizeof(struct percpu) == 768 &&
               offsetof(struct percpu, cpu) == 8 && offsetof(struct percpu, apic) == 16 &&
               offsetof(struct percpu, cr3) == 24 && offsetof(struct percpu, gs_ok) == 56 &&
               offsetof(struct percpu, prot_ok) == 64 && offsetof(struct percpu, cr0) == 80 &&
               offsetof(struct percpu, cr4) == 88 && offsetof(struct percpu, efer) == 96 &&
               offsetof(struct percpu, tick_cycles) == 112 && offsetof(struct percpu, ticks) == 120 &&
               offsetof(struct percpu, shoot_ipis) == 128 && offsetof(struct percpu, faults) == 136 &&
               offsetof(struct percpu, dirty_traps) == 152 && offsetof(struct percpu, dirty_faults) == 160 &&
               sizeof(struct tss64) == 104 && offsetof(struct tss64, rsp) == 4 &&
               offsetof(struct tss64, ist) == 36 && offsetof(struct tss64, ist) + 2 * sizeof(u64) == 52 &&
               offsetof(struct tss64, iomap) == 102 && sizeof(struct gate64) == 16 &&
               offsetof(struct gate64, selector) == 2 && offsetof(struct gate64, ist) == 4 &&
               offsetof(struct gate64, type) == 5 && offsetof(struct gate64, mid) == 6 &&
               offsetof(struct gate64, hi) == 8 && offsetof(struct gate64, reserved) == 12 &&
               RFLAGS_DF == (1ull << 10) && RFLAGS_AC == (1ull << 18) &&
               (RFLAGS_AC | RFLAGS_DF) == 263168ull && (RFLAGS_AC | RFLAGS_DF | 0x202ull) == 263682ull &&
               DOMAIN_FAULT_VECS == 2850043u,
               "x86 percpu/TSS/IDT/RFLAGS/fault-vec layout must match sk_aln_* leaves");

static struct percpu percpu[MAX_CPUS];
static _Alignas(4096) u64 kernel_pt0[512];
static _Alignas(4096) u64 kernel_pt2[512];
static u64 cr4_prot_bits, wx_args[10], k_env[20];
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
static char kout[4096];
static volatile u32 sched_lock, print_lock;
static volatile u64 sched_deadline, sched_cmd, sched_count, prot_req_gen;
static volatile u64 flag_leaks; /* Ring-0 C entries that observed RFLAGS.AC or RFLAGS.DF set (must stay 0) */
static u64 tsc_khz, lapic_khz, ncpu_req, ncpu, net_ok;
static i64 net_rc;

/* ---- Small freestanding hardware primitives ---- */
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
extern i64 smp_in8(i64 port);
extern i64 smp_in16(i64 port);
extern i64 smp_out8(i64 port, i64 val);
extern i64 smp_out16(i64 port, i64 val);
extern i64 smp_rdtsc(void);
extern i64 smp_rdmsr(i64 msr);
extern i64 smp_wrmsr(i64 msr, i64 val);

static inline void out8(u16 port, u8 v) { (void)smp_out8((i64)port, (i64)v); }
static inline void out16(u16 port, u16 v) { (void)smp_out16((i64)port, (i64)v); }
static inline u8 in8(u16 port) { return (u8)smp_in8((i64)port); }
static inline u16 in16(u16 port) { return (u16)smp_in16((i64)port); }
static inline u64 rdtsc(void) { return (u64)smp_rdtsc(); }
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
static inline u64 rdmsr(u32 msr) { return (u64)smp_rdmsr((i64)msr); }
static inline void wrmsr(u32 msr, u64 v) { (void)smp_wrmsr((i64)msr, (i64)v); }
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
static void spin_lock(volatile u32 *l) {
    while (__atomic_exchange_n(l, 1, __ATOMIC_ACQUIRE))
        while (*l) pause();
}
static void spin_unlock(volatile u32 *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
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
static void uart_put(i64 n) {
    if (n > 0) uart_write(kout, (size_t)n);
}
static void print(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    uart_write(s, n);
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
static void idt_init(void) {
    /* One stub per architectural exception vector, so vectors that push an error code (#VC, #SX) keep the frame
     * layout exact instead of reaching the error-less isr_other. NMI uses IST3, #DF uses IST1, and
     * timer/shootdown/kick/spurious share IST2 (interrupt gates never nest them on one CPU). */
    static void (*const exc[32])(void) = {isr_0,  isr_1,  isr_2,  isr_3,  isr_4,  isr_5,  isr_6,  isr_7,
                                          isr_8,  isr_9,  isr_10, isr_11, isr_12, isr_13, isr_14, isr_15,
                                          isr_16, isr_17, isr_18, isr_19, isr_20, isr_21, isr_22, isr_23,
                                          isr_24, isr_25, isr_26, isr_27, isr_28, isr_29, isr_30, isr_31};
    const u64 misc[5] = {(u64)(uintptr_t)isr_other, (u64)(uintptr_t)isr_48, (u64)(uintptr_t)isr_64,
                         (u64)(uintptr_t)isr_65, (u64)(uintptr_t)isr_255};
    if (sk_aln_init_idt(idt, sizeof idt, exc, sizeof exc, misc, sizeof misc) != 0) panic("init IDT");
}
/* Demote bootstrap huge pages containing kernel code and leaves to 4 KiB W^X pages,
 * unmap page 0, and mark all remaining supervisor RAM and MMIO non-executable. */
static void protect_kernel(void) {
    u32 max_leaf, a, b = 0, c = 0, d;
    __asm__ volatile("cpuid" : "=a"(max_leaf), "=b"(b), "=c"(c), "=d"(d) : "a"(0u));
    b = c = 0;
    if (max_leaf >= 7) __asm__ volatile("cpuid" : "=a"(a), "=b"(b), "=c"(c), "=d"(d) : "a"(7u), "c"(0u));
    u64 lv = (u64)(uintptr_t)__alien_leaves_vma;
    wx_args[0] = (u64)(uintptr_t)__kernel_text_start;
    wx_args[1] = (u64)(uintptr_t)__kernel_text_end;
    wx_args[2] = (u64)(uintptr_t)__kernel_ro_end;
    wx_args[3] = lv;
    wx_args[4] = lv & ~4095ull;
    wx_args[5] = (u64)(uintptr_t)__alien_leaves_end;
    wx_args[6] = max_leaf;
    wx_args[7] = b;
    wx_args[8] = c;
    wx_args[9] = 0;
    i64 prot = sk_aln_wx_pt(kernel_pt0, sizeof kernel_pt0, kernel_pt2, sizeof kernel_pt2, wx_args, sizeof wx_args);
    if (prot < 0 || sk_aln_wx_pd(kernel_pd, sizeof kernel_pd, kernel_pd_mmio, sizeof kernel_pd_mmio,
                                 (i64)(uintptr_t)kernel_pt0, (i64)(uintptr_t)kernel_pt2) != 0)
        panic("protect_kernel");
    cr4_prot_bits = (u64)prot;
    /* Toggle CR4.PGE to flush pre-existing global 2 MiB TLB entries on the BSP. */
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4 & ~0x80ull) : "memory");
    __asm__ volatile("mov %0, %%cr4" : : "r"(cr4) : "memory");
    write_cr3((u64)(uintptr_t)kernel_pml4);
}
/* Read back live CR0, CR4 and IA32_EFER on the current CPU and publish the protection snapshot. */
static void record_cpu_prot(struct percpu *p) {
    u64 gen = __atomic_load_n(&prot_req_gen, __ATOMIC_ACQUIRE);
    /* A delayed or duplicate kick must not rewrite a snapshot after publishing its generation. */
    if (__atomic_load_n(&p->prot_gen, __ATOMIC_RELAXED) == gen) return;
    u64 cr0, cr3, cr4;
    __asm__ volatile("mov %%cr0, %0; mov %%cr3, %1; mov %%cr4, %2" : "=r"(cr0), "=r"(cr3), "=r"(cr4));
    u64 pregs[7] = {cr0, cr4, rdmsr(0xc0000080u), cr3, cr4_prot_bits, (u64)(uintptr_t)kernel_pml4, kernel_pt0[0]};
    (void)sk_aln_record_cpu_prot(percpu, sizeof percpu, pregs, sizeof pregs, (i64)p->cpu);
    __atomic_store_n(&p->prot_gen, gen, __ATOMIC_RELEASE);
}
static void cpu_init(unsigned c) {
    struct percpu *p = &percpu[c];
    p->self = p;
    u64 targs[5] = {(u64)(uintptr_t)&tss[c],
                    (u64)(uintptr_t)(rsp0_stacks[c] + sizeof rsp0_stacks[c]),
                    (u64)(uintptr_t)(df_stacks[c] + sizeof df_stacks[c]),
                    (u64)(uintptr_t)(irq_stacks[c] + sizeof irq_stacks[c]),
                    (u64)(uintptr_t)(nmi_stacks[c] + sizeof nmi_stacks[c])};
    if (sk_aln_init_cpu_tables(gdt[c], sizeof gdt[c], &tss[c], sizeof tss[c], targs, sizeof targs) != 0)
        panic("init cpu tables");
    const struct table_ptr gdtr = {sizeof gdt[c] - 1, (u64)(uintptr_t)gdt[c]};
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
    if (sk_aln_lapic_op(LAPIC, LAPIC_LEN, percpu, sizeof percpu, (i64)c, (i64)(uintptr_t)kernel_pml4) != 0)
        panic("lapic_init");
    u64 self, idx;
    __asm__ volatile("mov %%gs:0, %0; mov %%gs:8, %1" : "=r"(self), "=r"(idx));
    p->gs_ok = self == (u64)(uintptr_t)p && idx == c;
}

/* ---- Boot parameters, LAPIC calibration and AP bring-up ---- */
static void parse_boot(void) {
    const struct hvm_start_info *si = (const void *)(uintptr_t)boot_info;
    if (si->magic != 0x336ec578u || si->cmdline_paddr < 0x1000 || si->cmdline_paddr >= G_PVH_END)
        panic("PVH start_info without a command line");
    u64 out[2] = {0, 0};
    if (sk_aln_parse_boot((const char *)(uintptr_t)si->cmdline_paddr,
                          (i64)(G_PVH_END - si->cmdline_paddr), out, sizeof out) != 0)
        panic("bad cpus= or tsc_khz= boot parameter");
    tsc_khz = out[0];
    ncpu_req = out[1];
}
static void lapic_calibrate(void) {
    lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0xffffffff);
    u64 t0 = rdtsc();
    while (rdtsc() - t0 < tsc_khz * 2) pause();
    lapic_khz = (u64)sk_aln_lapic_op(LAPIC, LAPIC_LEN, percpu, sizeof percpu, -2, 0);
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

/* ---- Scheduler & trap glue ---- */
/* Mask the timer before EOI, then publish stopped with release ordering only after
 * CR3, EOI and per-CPU accounting updates have finished. */
static int sched_commit(struct percpu *p, i64 next, u64 cr3, int eoi, const char *err) {
    if (next < -1) panic(err);
    int stopping = 0;
    if (next == -1 && __atomic_load_n((const u64 *)(st + ST_STOP), __ATOMIC_ACQUIRE) != 0 &&
        __atomic_load_n(&p->timer_on, __ATOMIC_ACQUIRE)) {
        lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0);
        __atomic_store_n(&p->timer_on, 0, __ATOMIC_RELEASE);
        stopping = 1;
    }
    if (p->cr3 != cr3) {
        write_cr3(cr3);
        p->cr3 = cr3;
    }
    if (eoi) lapic_eoi(LAPIC, LAPIC_LEN);
    return stopping;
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
    u64 cr3 = next >= 0 ? *(const u64 *)(st + ST_DOM(next) + D_CR3) : (u64)(uintptr_t)kernel_pml4;
    spin_unlock(&sched_lock);
    int stopping = sched_commit(p, next, cr3, eoi, "sched_tick rejected the scheduler table");
    p->tick_cycles += rdtsc() - t0;
    ++p->ticks;
    if (stopping) __atomic_store_n(&p->stopped, 1, __ATOMIC_RELEASE);
}
static void domain_fault(u64 *f, u64 vec) {
    unsigned c = cpu_id();
    struct percpu *p = &percpu[c];
    u64 cr2 = read_cr2();
    spin_lock(&sched_lock);
    *(u64 *)(st + ST_CPU(c) + P_CR2) = cr2;
    i64 next = sched_fault(st, ST_LEN, f, CTX_BYTES, c, (i64)vec);
    u64 cr3 = next >= 0 ? *(const u64 *)(st + ST_DOM(next) + D_CR3) : (u64)(uintptr_t)kernel_pml4;
    spin_unlock(&sched_lock);
    int stopping = sched_commit(p, next, cr3, 0, "sched_fault rejected the fault");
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
    uart_put(sk_aln_fmt_trap(kout, sizeof kout, f, CTX_BYTES, (i64)read_cr2(), (i64)cpu_id()));
    poweroff(1);
}
void trap_dispatch(u64 *f) {
    check_entry_flags();
    unsigned c = cpu_id();
    i64 act = sk_aln_trap_classify(f, CTX_BYTES, percpu, sizeof percpu, (i64)c);
    if (act == 1) {
        if (__atomic_load_n(&percpu[c].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 1);
        else lapic_eoi(LAPIC, LAPIC_LEN); /* drop a tick latched before the LVT mask */
    } else if (act == 2) shoot_ipi();
    else if (act == 3) {
        ++percpu[c].kicks;
        record_cpu_prot(&percpu[c]);
        lapic_eoi(LAPIC, LAPIC_LEN);
        if (__atomic_load_n(&percpu[c].timer_on, __ATOMIC_ACQUIRE)) timer_tick(f, 0);
    } else if (act == 4) domain_fault(f, f[F_VEC]);
    else if (act == 5) kernel_trap(f);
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

/* ---- Domain pool & AP synchronization ---- */
static u8 *dom_pt(unsigned d) { return DOM_POOL + (u64)d * DOM_BYTES + 0x3000; }
static u8 *dom_data(unsigned d) { return DOM_POOL + (u64)d * DOM_BYTES + 0x4000; }
static void st_reset(void) {
    if (sk_aln_st_reset(st, sizeof st, percpu, sizeof percpu) != 0) panic("st_reset");
}
static i64 run_dom_setup(u64 mode, u64 a0, u64 a1, u64 a2, u64 a3) {
    k_env[11] = mode;
    k_env[12] = a0;
    k_env[13] = a1;
    k_env[14] = a2;
    k_env[15] = a3;
    return sk_aln_dom_setup(DOM_POOL, DOM_POOL_LEN, st, sizeof st, k_env, sizeof k_env);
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
    u64 t0 = rdtsc(), want_cmd = __atomic_load_n(&sched_cmd, __ATOMIC_ACQUIRE);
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

/* ---- Shell commands (formatting, validation & accounting run in sk_aln_* leaves) ---- */
static void cmd_smp(void) {
    u64 args[5] = {1, ncpu, 0, 0, 0};
    uart_put(sk_aln_fmt_boot(kout, sizeof kout, percpu, sizeof percpu, args, sizeof args));
}
static void cmd_prot(void) {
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
    wx_args[9] = 1;
    u64 wx_pt = (u64)sk_aln_wx_pt(kernel_pt0, sizeof kernel_pt0, kernel_pt2, sizeof kernel_pt2, wx_args, sizeof wx_args);
    u64 wx_pd = (u64)sk_aln_wx_pd(kernel_pd, sizeof kernel_pd, kernel_pd_mmio, sizeof kernel_pd_mmio,
                                  (i64)((uintptr_t)kernel_pt0 | 1u), (i64)(uintptr_t)kernel_pt2);
    _Static_assert(sizeof nmi_stacks[0] == 4096, "nmi_stacks stride must match sk_aln_check_nmi_ist");
    u64 nmi_ok = (u64)sk_aln_check_nmi_ist(tss, sizeof tss, idt, sizeof idt, (i64)ncpu,
                                           (i64)(uintptr_t)(nmi_stacks[0] + sizeof nmi_stacks[0]));
    u64 pargs[14] = {ncpu, (u64)synced, cr4_prot_bits, __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED),
                     kernel_pt0[0] == 0, wx_pt, wx_pd, kernel_pml4[0], kernel_pdpt[0], kernel_pdpt[3],
                     (u64)(uintptr_t)kernel_pdpt, (u64)(uintptr_t)kernel_pd, (u64)(uintptr_t)kernel_pd_mmio, nmi_ok};
    uart_put(sk_aln_prot_report(kout, sizeof kout, percpu, sizeof percpu, pargs, sizeof pargs));
}
/* Preemptive round robin: domain 0 spins forever on vCPU 0; odd counters share vCPU 0, even ones float. */
static void cmd_sched(u64 ms, u64 ncount, u64 quantum_us) {
    st_reset();
    i64 rc = run_dom_setup(0, ncpu, ncount, ms, quantum_us);
    if (rc == -2) {
        print("error: usage: sched <ms 1..60000> <counters 0..15> <quantum_us 50..100000>\n");
        return;
    }
    if (rc != 0) panic("sched dom_setup");
    u32 all = (1u << ncpu) - 1;
    u64 count = lapic_khz * quantum_us / 1000, t0 = rdtsc();
    sched_deadline = t0 + ms * tsc_khz;
    start_aps(all & ~1u, count);
    start_timer(&percpu[0], count);
    while (!__atomic_load_n(&percpu[0].stopped, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    u64 elapsed = rdtsc() - t0;
    if (!wait_stopped(all, 2000)) panic("an AP did not stop its scheduler");
    u64 meta[46] = {ncpu, ncount, ms, quantum_us, lapic_khz, elapsed, tsc_khz,
                    __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED)};
    if (sk_aln_sched_collect(DOM_POOL, DOM_POOL_LEN, meta, sizeof meta, (i64)ncount) != 0) panic("sched collect");
    (void)sk_aln_sched_fmt_doms(kout, sizeof kout, st, sizeof st, meta, sizeof meta);
    uart_put(sk_aln_sched_fmt_tail(kout, sizeof kout, percpu, sizeof percpu, meta, sizeof meta));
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
        int faulted = *(const u32 *)(st + ST_DOM(d) + D_STATE) == DS_FAULTED;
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
        if (tlb_map(dom_pt(d), 4096, (i64)U_SHARED, pte_encode((i64)SHARED_FRAME, 0x5, 1)) != 0 ||
            run_dom_setup(3, d, 0, 0, 0) != 0)
            panic("shoot_arm");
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
    u64 margs[4] = {0, ncpu, nprobe, 0};
    i64 mask = sk_aln_shoot_ops(st, sizeof st, DOM_POOL, DOM_POOL_LEN, margs, sizeof margs);
    spin_unlock(&sched_lock);
    u64 t1 = rdtsc();
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, mask, (i64)U_SHARED);
    if (mask < 0 || seq < 0 || tlb_wait(mbox, MBOX_LEN, mask, seq, 4000000000ll) < 0)
        panic("shootdown acknowledgement");
    u64 t2 = rdtsc();
    for (unsigned d = 0; d < nprobe; ++d) ack_cnt[d] = vread64(dom_data(d), 0);
    *full = t2 - t0;
    *ipi = t2 - t1;
    u64 stale = 0;
    for (unsigned d = 0; d < nprobe; ++d) {
        if (!wait_faulted(d, 1000)) panic("probe kept reading a revoked page");
        u64 cargs[4] = {1, d, k_env[6], ack_cnt[d]};
        i64 after = sk_aln_shoot_ops(st, sizeof st, DOM_POOL, DOM_POOL_LEN, cargs, sizeof cargs);
        if (after < 0) panic("unexpected probe fault record");
        if (cap_check(mem_caps, sizeof mem_caps, mem_objs, sizeof mem_objs, d, 1) != 0) panic("capability survived");
        if ((u64)after > stale) stale = (u64)after;
    }
    return stale;
}
static void cmd_shoot(u64 iters) {
    static u64 full[512], ipi[512];
    st_reset();
    i64 rc = run_dom_setup(1, ncpu, iters, 0, 0);
    if (rc == -3) {
        print("shoot result=skip reason=needs-2-cpus\n");
        return;
    }
    if (rc == -2) {
        print("error: usage: shoot <iters 1..512>\n");
        return;
    }
    if (rc != 0) panic("shoot dom_setup");
    unsigned nprobe = (unsigned)ncpu - 1;
    u32 apmask = ((1u << ncpu) - 1) & ~1u;
    memset(mem_caps, 0, sizeof mem_caps);
    memset(mem_objs, 0, sizeof mem_objs);
    if (obj_init(mem_objs, sizeof mem_objs, 0, 0, 2) != 0) panic("obj_init");
    *(u64 *)(mbox + MB_OTHERS) = apmask;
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
    u64 fargs[4] = {2, nprobe, 0, 0};
    if (sk_aln_shoot_ops(st, sizeof st, DOM_POOL, DOM_POOL_LEN, fargs, sizeof fargs) != 1)
        panic("probe re-armed after the final shootdown");
    for (unsigned d = 0; d < nprobe; ++d)
        if (cap_check(mem_caps, sizeof mem_caps, mem_objs, sizeof mem_objs, d, 1) != 0)
            panic("probe re-armed after the final shootdown");
    u64 meta[12] = {ncpu, nprobe, iters, faults, stale, tsc_khz};
    if (sk_aln_sort_u64_stats(full, (i64)iters * 8, &meta[6], 24, (i64)iters) != 0 ||
        sk_aln_sort_u64_stats(ipi, (i64)iters * 8, &meta[9], 24, (i64)iters) != 0)
        panic("sort_u64_stats");
    uart_put(sk_aln_fmt_shoot(kout, sizeof kout, percpu, sizeof percpu, meta, sizeof meta));
}
/* Live Ring-3 architectural witness on vCPU 0: three domains set RFLAGS.AC|DF and raise #UD, #PF (read of the
 * unmapped shared page) and #GP (CPL-3 HLT), and a fourth runs SGDT. Exactly 3 dirty domain faults with
 * flag_leaks=0 shows the stubs clear AC and DF before any C code; umip_vec is the SGDT fault vector (13 = #GP)
 * when the live CR4.UMIP is set, else SGDT must store the GDTR and reach #UD (umip_gp=0 umip_vec=0). */
static void cmd_witness(void) {
    u64 cr4, t0, chk[12] = {0};
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    st_reset();
    if (run_dom_setup(2, 0, 0, 0, 0) != 0) panic("witness setup");
    t0 = rdtsc();
    int faulted = 0;
    start_timer(&percpu[0], lapic_khz);
    while (!faulted && rdtsc() - t0 < 2000ull * tsc_khz) {
        __asm__ volatile("sti; hlt; cli" ::: "memory");
        spin_lock(&sched_lock);
        faulted = (int)sk_aln_witness_report(kout, sizeof kout, st, sizeof st, chk, sizeof chk);
        spin_unlock(&sched_lock);
    }
    spin_lock(&sched_lock);
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    spin_unlock(&sched_lock);
    while (!__atomic_load_n(&percpu[0].stopped, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    u16 gdt_limit;
    memcpy(&gdt_limit, dom_data(3) + 0x10, 2);
    u64 wargs[12] = {1, (u64)faulted, ncpu, cr4, cr4_prot_bits, percpu[0].dirty_faults,
                     __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED), gdt_limit,
                     k_env[7], k_env[8], k_env[9], k_env[10]};
    uart_put(sk_aln_witness_report(kout, sizeof kout, st, sizeof st, wargs, sizeof wargs));
}

/* ---- Network service ---- */
static void net_boot(void) {
    u64 args[6] = {0};
    if (sk_aln_net_ops(kout, sizeof kout, NETP, NET_LEN, args, sizeof args) != 0) panic("net_prep");
    for (int i = 0; i < 3; ++i) {
        if (obj_init(NETP + NET_OBJS, 128, i, i + 1, 3) != 0 ||
            cap_mint(NETP + NET_CAPS, 256, NETP + NET_OBJS, 128, i | ((i64)i << 32), 3) != 0)
            panic("service capability");
    }
    net_rc = vnet_init(VNET, G_VNET_MMIO_SIZE, NETP, NET_LEN);
    net_ok = net_rc == 0;
}
static void cmd_net(void) {
    if (!net_ok) {
        print("net: no device\n");
        return;
    }
    u64 busy = 0, frames = 0, batches = 0;
    *(u64 *)(NETP + H_STOP) = 0;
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
            u64 eargs[6] = {3, (u64)n, (u64)vnet_reset(VNET, G_VNET_MMIO_SIZE)};
            uart_put(sk_aln_net_ops(kout, sizeof kout, NETP, NET_LEN, eargs, sizeof eargs));
            net_ok = 0;
            return;
        }
        if (vread64(NETP, H_STOP)) break;
        if (n == 0) pause();
    }
    u64 dargs[6] = {2, batches, busy, frames};
    uart_put(sk_aln_net_ops(kout, sizeof kout, NETP, NET_LEN, dargs, sizeof dargs));
}
static void cmd_netcap(i64 op_id, u64 port) {
    u64 args[6] = {4, port};
    if (sk_aln_net_ops(kout, sizeof kout, NETP, NET_LEN, args, sizeof args) != 0) {
        print("error: unbound port\n");
        return;
    }
    u8 *caps = NETP + NET_CAPS, *objs = NETP + NET_OBJS;
    u64 slot = args[2], oid = args[3];
    i64 epoch;
    if (op_id == 7) epoch = obj_revoke_all(objs, 128, (i64)oid);
    else if (op_id == 8) epoch = cap_mint(caps, 256, objs, 128, (i64)(slot | (oid << 32)), 3) == 0 ? -2 : -1;
    else {
        print("error: usage: netcap <revoke|grant> <port>\n");
        return;
    }
    u64 fargs[6] = {5, port, slot, oid, (u64)epoch, (u64)cap_check(caps, 256, objs, 128, (i64)slot, 1)};
    uart_put(sk_aln_net_ops(kout, sizeof kout, NETP, NET_LEN, fargs, sizeof fargs));
}

/* ---- Command dispatch ---- */
static void dispatch(char *line, size_t cap) {
    u64 a[4] = {0, 0, 0, 0};
    i64 cmd = sk_aln_parse_cmd(line, (i64)cap, a, sizeof a);
    if (cmd == 0) return;
    if (cmd == 1) cmd_smp();
    else if (cmd == 2) cmd_prot();
    else if (cmd == 3) cmd_witness();
    else if (cmd == 4) cmd_sched(a[0], a[1], a[2]);
    else if (cmd == 5) cmd_shoot(a[0]);
    else if (cmd == 6) cmd_net();
    else if (cmd >= 7 && cmd <= 9) cmd_netcap(cmd, a[0]);
    else if (cmd == 10) {
        /* Checked-access probe: a 64-byte view whose checksum range runs past its end must trap in the leaf. */
        print("trap: csum_add over a truncated slice\n");
        csum_fold(csum_add(NETP, 64, 60, 8, 0));
        print("error: the out-of-bounds access returned\n");
    } else if (cmd == 11) {
        /* Exercise the fatal vector and its IST gate without injecting an asynchronous event. */
        print("nmi-test: entering fatal handler\n");
        __asm__ volatile("int $2" ::: "memory");
        panic("NMI handler returned");
    } else if (cmd == 12) {
        /* VMM port-policy probe: each access below must stop the VM before this command returns. */
        print("io-test: issuing a rejected port access\n");
        while (!(in8(0x3fd) & 0x40)) pause(); /* let the line above reach the VMM first */
        u8 buf[4], *p = buf;
        size_t n = 2;
        if (a[0] == 0) (void)in8(0x80);        /* unmodeled port */
        else if (a[0] == 1) (void)in16(0x3f8); /* COM1 is byte-wide */
        else if (a[0] == 2) (void)in8(G_SHUTDOWN_PORT);
        else if (a[0] == 3) __asm__ volatile("rep insb" : "+D"(p), "+c"(n) : "d"((u16)0x3f8) : "memory"); /* count 2 */
        else if (a[0] == 4) out8(0x3fd, 0);    /* LSR is read-only */
        else {
            print("error: usage: io-test <0..4>\n");
            return;
        }
        panic("rejected port access returned");
    } else if (cmd == 13) {
        print("halt\n");
        poweroff(0);
    } else if (cmd == 14) print("help smp prot witness sched shoot net netcap trap nmi-test io-test halt\n");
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
    if ((apic_base & (0x000ffffffffff000ull | 0xc00ull)) != (G_LAPIC | 0x800ull) ||
        sk_aln_lapic_op(LAPIC, LAPIC_LEN, percpu, sizeof percpu, -1, 0) != 0)
        panic("unexpected BSP xAPIC configuration");
    cpu_init(0);
    percpu[0].online = 1;
    lapic_calibrate();
    smp_boot();
    net_boot();
    k_env[0] = kernel_pdpt[0];
    k_env[1] = kernel_pdpt[3];
    k_env[2] = (u64)pte_encode((i64)(uintptr_t)user_code_start, 0x5, 0);
    k_env[3] = (u64)pte_encode((i64)(uintptr_t)dom_data(0), 0x7, 1);
    k_env[4] = UVA(u_spin);
    k_env[5] = UVA(u_count);
    k_env[6] = UVA(u_probe);
    k_env[7] = UVA(u_dirty_ud);
    k_env[8] = UVA(u_dirty_pf);
    k_env[9] = UVA(u_dirty_gp);
    k_env[10] = UVA(u_umip);
    u64 bargs[5] = {0, ncpu, smp_leaves_name[0] == 'a', tsc_khz, lapic_khz};
    uart_put(sk_aln_fmt_boot(kout, sizeof kout, percpu, sizeof percpu, bargs, sizeof bargs));
    u64 nargs[6] = {1, net_ok, (u64)net_rc};
    uart_put(sk_aln_net_ops(kout, sizeof kout, NETP, NET_LEN, nargs, sizeof nargs));
    for (;;) {
        print("os> ");
        if (readline(line, sizeof line)) dispatch(line, sizeof line);
        else print("error: line too long\n");
    }
}
