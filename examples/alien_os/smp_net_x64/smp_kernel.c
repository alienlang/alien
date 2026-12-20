/* AlienOS SMP + VirtIO-Net guest kernel: razor-thin freestanding x86-64 hardware platform glue.
 * Retains only x86-64 system-register/table/paging instructions (LGDT/LIDT/LTR/CR0-4/INVLPG/GS/
 * pushfq/STI+HLT/INT2/rep insb) and twin-dispatched core-leaf glue. All scheduling, VirtIO-Net,
 * LAPIC/TLB/capability leaves (net_emit.aln or net_c.c), COM1/ACPI/CPUID/MSR/RDTSC/panic HAL
 * (smp_hal_isa.aln), and atomic spinlocks, sync/AP/scheduler helpers, and BSP control-plane logic
 * (smp_kernel_leaves.aln + smp_kernel_ctrl.aln) run in Typed Alien-S. */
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
extern const char smp_leaves_name[];

/* ---- Freestanding Typed Alien-S unprivileged kernel leaves (smp-kernel-leaves.o) ---- */
extern i64 sk_aln_init_idt(void *idt_buf, i64 in_len, const void *exc, i64 en, const void *misc, i64 mn);
extern i64 sk_aln_init_cpu_tables(void *gdt_buf, i64 gn, void *tss_buf, i64 tn, const void *args, i64 an);
extern i64 sk_aln_lapic_op(void *lapic, i64 ln, void *pcs, i64 pn, i64 c, i64 kpml4);
extern i64 sk_aln_record_cpu_prot(void *pcs, i64 pn, const void *regs, i64 rn, i64 c);
extern i64 sk_aln_trap_classify(const void *f, i64 fn, void *pcs, i64 pn, i64 cpu);
extern i64 sk_aln_fmt_trap(void *buf, i64 bn, const void *f, i64 fn, i64 cr2, i64 cpu);
extern i64 sk_aln_ctrl_step(void *ctx, i64 cn, void *b0, i64 n0, void *b1, i64 n1);
extern i64 sk_aln_sync_op(void *ksync, i64 kn, void *pcs, i64 pn, i64 cmd, i64 arg);
extern i64 sk_aln_exec_atomic(void *ksync, i64 kn, void *aux, i64 an, void *ctx, i64 cn);
extern i64 sk_aln_sched_pre(void *ksync, i64 kn, void *st_buf, i64 sn, i64 c_fault, i64 val);
extern i64 sk_aln_sched_unlock(void *ksync, i64 kn, const void *st_buf, i64 sn, i64 next, i64 kpml4);
extern i64 sk_aln_sched_stop_p(const void *st_buf, i64 sn, const void *pcs, i64 pn, i64 c, i64 next);
extern i64 sk_aln_sched_done(void *pcs, i64 pn, i64 c_flags, i64 dt);
extern i64 sk_aln_shoot_prep(const void *mb, i64 mn, void *pcs, i64 pn, i64 c);

/* ---- Privileged x86-64 ISA HAL leaves (smp-hal-isa.o) and assembly symbols ---- */
extern i64 hal_com1_status(void);
extern i64 hal_com1_getc_now(void);
extern _Noreturn void hal_poweroff(i64 failure);
extern i64 hal_rdtsc(void);
extern i64 hal_msr_op(i64 msr, i64 val);
extern i64 hal_bsp_op(void *ctx, i64 cn);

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
#define DOM_BYTES 0x8000u
#define DOM_POOL ((u8 *)(uintptr_t)G_DOM_POOL)
#define DOM_POOL_LEN ((i64)(ST_ND * DOM_BYTES + 4096u))
#define SHARED_FRAME (G_DOM_POOL + ST_ND * DOM_BYTES)
#define LVT_MASKED 0x10000u
#define LVT_PERIODIC 0x20000u
#define UVA(sym) (U_CODE + (u64)((sym) - user_code_start))
#define RFLAGS_DF (1ull << 10)
#define RFLAGS_AC (1ull << 18)
#define PANIC(s) panic(s)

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
    u64 dirty_faults; /* Ring-3 domain faults whose saved RFLAGS had both AC and DF set */
    u64 scratch[2];   /* [0]=pending AP cmd, [1]=captured shootdown VA */
} __attribute__((aligned(64)));

_Static_assert(ST_LEN == 8192 && ST_ND == 16 && ST_DOM(1) == 256 && ST_CPU(0) == 4096 &&
               ST_CPU(1) == 4352 && ST_STOP == 6144 && P_CUR == 0 && P_LAST == 8 && P_TICKS == 16 &&
               P_SWITCH == 24 && P_IDLE == 32 && P_CR2 == 40 && MAX_CPUS == 4 && D_STATE == 0 &&
               D_AFF == 4 && D_KIND == 12 && D_RUNS == 16 && D_PREEMPT == 24 && D_MIGR == 32 &&
               D_CR3 == 40 && D_FVEC == 48 && D_FCPU == 52 && D_FCR2 == 56 && D_FRIP == 64 &&
               D_FERR == 72 && D_CTX == 80 && CTX_BYTES == 176 && F_VEC == 15 && F_ERR == 16 &&
               F_RIP == 17 && F_CS == 18 && F_RFLAGS == 19 && F_RSP == 20 && F_SS == 21 &&
               NET_PT == 256 && NET_CAPS == 512 && NET_OBJS == 768 && NET_LEN == 274432 &&
               G_NET == 25165824 && G_DOM_POOL == 16777216 && DOM_BYTES == 32768u &&
               DOM_POOL_LEN == 528384 && SHARED_FRAME == 17301504ull && G_PVH_END == 28672ull &&
               G_LAPIC == 4276092928ull && H_BASE == 0 && H_STOP == 64 && H_MAC == 40 && H_IP == 48 &&
               C_RX == 128 && C_TX == 136 && C_ARP == 144 && C_ECHO == 152 && C_HTTP == 160 &&
               C_RPC == 168 && C_DETH == 176 && C_DCSUM == 184 && C_DCAP == 192 && C_DOTHER == 200 &&
               C_TXFULL == 208 && C_KICK == 216 && C_NOKICK == 224 && C_DPORT == 232 && SVC_ECHO == 1 &&
               SVC_HTTP == 2 && SVC_RPC == 3 && USEL_DATA == 0x23 && USEL_CODE == 0x2b &&
               KSEL_CODE == 0x18 && U_DATA == 0x40002000ull && U_SHARED == 0x40003000ull &&
               DS_FREE == 0 && DS_RUNNABLE == 1 && DS_FAULTED == 3 && G_AP_TRAMP == 0x8000ull &&
               VEC_TIMER == 48 && VEC_SHOOT == 64 && VEC_KICK == 65 && VEC_SPURIOUS == 255 &&
               LVT_MASKED == 65536u && (LVT_MASKED | VEC_TIMER) == 65584u && MB_SEQ == 0 &&
               MB_VA == 8 && MB_APIC == 16 && MB_OTHERS == 24,
               "smp_net.h constants must match sk_aln_* leaves");
_Static_assert(sizeof(struct percpu) == 192 && MAX_CPUS * sizeof(struct percpu) == 768 &&
               offsetof(struct percpu, cpu) == 8 && offsetof(struct percpu, apic) == 16 &&
               offsetof(struct percpu, cr3) == 24 && offsetof(struct percpu, online) == 32 &&
               offsetof(struct percpu, timer_on) == 40 && offsetof(struct percpu, stopped) == 48 &&
               offsetof(struct percpu, gs_ok) == 56 && offsetof(struct percpu, prot_ok) == 64 &&
               offsetof(struct percpu, seen_cmd) == 72 && offsetof(struct percpu, cr0) == 80 &&
               offsetof(struct percpu, cr4) == 88 && offsetof(struct percpu, efer) == 96 &&
               offsetof(struct percpu, prot_gen) == 104 && offsetof(struct percpu, tick_cycles) == 112 &&
               offsetof(struct percpu, ticks) == 120 && offsetof(struct percpu, shoot_ipis) == 128 &&
               offsetof(struct percpu, faults) == 136 && offsetof(struct percpu, kicks) == 144 &&
               offsetof(struct percpu, dirty_traps) == 152 &&
               offsetof(struct percpu, dirty_faults) == 160 &&
               offsetof(struct percpu, scratch) == 168 && sizeof(struct tss64) == 104 &&
               offsetof(struct tss64, rsp) == 4 && offsetof(struct tss64, ist) == 36 &&
               offsetof(struct tss64, ist) + 2 * sizeof(u64) == 52 &&
               offsetof(struct tss64, iomap) == 102 && sizeof(struct gate64) == 16 &&
               offsetof(struct hvm_start_info, magic) == 0 &&
               offsetof(struct hvm_start_info, cmdline_paddr) == 24 &&
               RFLAGS_DF == (1ull << 10) && RFLAGS_AC == (1ull << 18) &&
               (RFLAGS_AC | RFLAGS_DF) == 263168ull && (RFLAGS_AC | RFLAGS_DF | 0x202ull) == 263682ull,
               "x86 percpu/TSS/IDT/PVH/RFLAGS layout must match sk_aln_* leaves");

static struct percpu percpu[MAX_CPUS];
static _Alignas(4096) u64 kernel_pt0[512], kernel_pt2[512];
static _Alignas(16) u64 gdt[MAX_CPUS][8];
static _Alignas(16) struct tss64 tss[MAX_CPUS];
static _Alignas(16) struct gate64 idt[256];
static _Alignas(16) u8 rsp0_stacks[MAX_CPUS][16384], irq_stacks[MAX_CPUS][8192];
static _Alignas(16) u8 df_stacks[MAX_CPUS][4096], nmi_stacks[MAX_CPUS][4096];
static _Alignas(64) u8 st[ST_LEN], mbox[MBOX_LEN];
static _Alignas(16) u8 kmem[384]; /* [0..256)=mem_caps, [256..384)=mem_objs */
/* Atomic kernel sync block: [0]=sched_lock [1]=print_lock [2]=deadline [3]=cmd [4]=count [5]=prot_gen [6]=leaks [7]=cr4 */
static _Alignas(64) u64 ksync[8];
static char kout[4096], kline[256];
static u64 kfull[512], kipi[512], kctx[136];

_Static_assert(sizeof kctx == 1088 && sizeof ksync == 64 && sizeof kmem == 384 &&
               sizeof nmi_stacks[0] == 4096,
               "kctx/ksync/kmem sizes and nmi_stacks stride must match smp_kernel_{ctrl,leaves}.aln");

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
static inline void pause(void) { __asm__ volatile("pause" ::: "memory"); }
static inline u64 read_cr2(void) {
    u64 v;
    __asm__ volatile("mov %%cr2, %0" : "=r"(v));
    return v;
}
static inline void write_cr3(u64 v) { __asm__ volatile("mov %0, %%cr3" : : "r"(v) : "memory"); }
static inline unsigned cpu_id(void) {
    u64 c;
    __asm__ volatile("mov %%gs:8, %0" : "=r"(c));
    return (unsigned)c;
}
/* Every Ring-0 C entry point checks that entry stubs cleared RFLAGS.AC and DF before any C code. */
static inline void check_entry_flags(void) {
    u64 f;
    __asm__ volatile("pushfq; popq %0" : "=r"(f) : : "memory");
    if (f & (RFLAGS_AC | RFLAGS_DF)) __atomic_add_fetch(&ksync[6], 1, __ATOMIC_RELAXED);
}
/* Non-spinning Alien-S TTAS trylock/release wrapped with x86 PAUSE for KVM PLE friendliness. */
static void spin_lock(u64 lock_id) {
    while (sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, (i64)(lock_id << 4), 1) != 1) pause();
}
static void spin_unlock(u64 lock_id) {
    (void)sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, (i64)(lock_id << 4), 0);
}

/* ---- Polled COM1 (16-byte FIFO batched via rep outsb) and fatal halt ---- */
static void uart_write(const char *s, size_t n) {
    while (n) {
        size_t c = n > 16 ? 16 : n;
        n -= c;
        while (!(hal_com1_status() & 0x20)) pause();
        __asm__ volatile("rep outsb" : "+S"(s), "+c"(c) : "d"((u16)0x3f8) : "memory");
    }
}
static u8 uart_getc(void) {
    while (!(hal_com1_status() & 0x01)) pause();
    return (u8)hal_com1_getc_now();
}
static _Noreturn void poweroff(int failure) {
    while (!(hal_com1_status() & 0x40)) pause();
    hal_poweroff(failure ? 1 : 0);
}
static _Noreturn void panic(const char *why) {
    spin_lock(1);
    size_t n = 0;
    while (why[n]) ++n;
    uart_write("kernel panic: ", 14);
    uart_write(why, n);
    uart_write("\n", 1);
    poweroff(1);
}

/* ---- Per-CPU hardware initialization (BSP & APs) ---- */
/* Read back live CR0, CR4 and IA32_EFER on the current CPU and publish the protection snapshot. */
static void record_cpu_prot(unsigned c) {
    /* A delayed or duplicate kick must not rewrite a snapshot after publishing its generation. */
    i64 gen = sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, (i64)((c << 4) | 2u), -1);
    if (gen < 0) return;
    u64 cr0, cr3, cr4;
    __asm__ volatile("mov %%cr0, %0; mov %%cr3, %1; mov %%cr4, %2" : "=r"(cr0), "=r"(cr3), "=r"(cr4));
    u64 pregs[7] = {cr0, cr4, (u64)hal_msr_op(0xc0000080u, -1), cr3, ksync[7],
                    (u64)(uintptr_t)kernel_pml4, kernel_pt0[0]};
    (void)sk_aln_record_cpu_prot(percpu, sizeof percpu, pregs, sizeof pregs, (i64)c);
    (void)sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, (i64)((c << 4) | 2u), gen);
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
        PANIC("init cpu tables");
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
    cr4 |= ksync[7];
    __asm__ volatile("mov %0, %%cr0; mov %1, %%cr4" : : "r"(cr0), "r"(cr4) : "memory");
    (void)hal_msr_op(0, (i64)(uintptr_t)p); /* IA32_GS_BASE=p, IA32_KERNEL_GS_BASE=0 */
    if (sk_aln_lapic_op(LAPIC, LAPIC_LEN, percpu, sizeof percpu, (i64)c, (i64)(uintptr_t)kernel_pml4) != 0)
        PANIC("lapic_init");
    u64 self, idx;
    __asm__ volatile("mov %%gs:0, %0; mov %%gs:8, %1" : "=r"(self), "=r"(idx));
    p->gs_ok = self == (u64)(uintptr_t)p && idx == c;
}
static void start_timer(unsigned c, u64 count, i64 mode) {
    /* The caller has interrupts disabled until both the timer and accounting are ready. */
    if (!count || count > 0xffffffffull || lapic_timer(LAPIC, LAPIC_LEN, LVT_PERIODIC | VEC_TIMER, (i64)count) != 0)
        PANIC("cannot start LAPIC timer");
    (void)sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, (i64)((c << 4) | 1u), mode);
}

/* ---- Concurrent Ring-0 IRQ & trap handlers (BSP + APs) ---- */
/* Mask the timer before EOI, then publish stopped with release ordering only after
 * CR3, EOI and per-CPU accounting updates have finished. */
static void sched_step(u64 *f, int eoi, int is_fault, u64 vec) {
    u64 t0 = is_fault ? 0 : (u64)hal_rdtsc();
    unsigned c = cpu_id();
    u64 cr2 = is_fault ? read_cr2() : 0;
    spin_lock(0);
    (void)sk_aln_sched_pre(ksync, sizeof ksync, st, ST_LEN, (i64)(c | ((unsigned)is_fault << 2)),
                           is_fault ? (i64)cr2 : (i64)t0);
    i64 next = is_fault ? sched_fault(st, ST_LEN, f, CTX_BYTES, c, (i64)vec)
                        : sched_tick(st, ST_LEN, f, CTX_BYTES, c);
    u64 cr3 = (u64)sk_aln_sched_unlock(ksync, sizeof ksync, st, ST_LEN, next, (i64)(uintptr_t)kernel_pml4);
    if (next < -1) PANIC("sched leaf rejected the scheduler table");
    i64 stopping = sk_aln_sched_stop_p(st, ST_LEN, percpu, sizeof percpu, (i64)c, next);
    if (stopping) {
        lapic_timer(LAPIC, LAPIC_LEN, LVT_MASKED | VEC_TIMER, 0);
        (void)sk_aln_sched_done(percpu, sizeof percpu, (i64)(c | 16u), 0);
    }
    if (percpu[c].cr3 != cr3) {
        write_cr3(cr3);
        percpu[c].cr3 = cr3;
    }
    if (eoi) lapic_eoi(LAPIC, LAPIC_LEN);
    i64 dt = is_fault ? 0 : (i64)((u64)hal_rdtsc() - t0);
    (void)sk_aln_sched_done(percpu, sizeof percpu, (i64)(c | ((unsigned)is_fault << 2) | ((unsigned)stopping << 3)), dt);
}
void trap_dispatch(u64 *f) {
    check_entry_flags();
    unsigned c = cpu_id();
    i64 act = sk_aln_trap_classify(f, CTX_BYTES, percpu, sizeof percpu, (i64)c);
    if (act == 1) sched_step(f, 1, 0, 0);
    else if (act == 6) lapic_eoi(LAPIC, LAPIC_LEN); /* drop a tick latched before the LVT mask */
    else if (act == 2) {
        /* Shootdown IPI: capture the request sequence first (acquire), then its address, flush, and acknowledge
         * exactly that sequence, so an acknowledgement can never cover an address this CPU has not flushed. */
        i64 seq = sk_aln_shoot_prep(mbox, MBOX_LEN, percpu, sizeof percpu, (i64)c);
        __asm__ volatile("invlpg (%0)" : : "r"(percpu[c].scratch[1]) : "memory");
        tlb_ack(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, c, seq);
    } else if (act == 3 || act == 7) {
        record_cpu_prot(c);
        lapic_eoi(LAPIC, LAPIC_LEN);
        if (act == 7) sched_step(f, 0, 0, 0);
    } else if (act == 4) {
        sched_step(f, 0, 1, f[F_VEC]);
    } else if (act == 5) {
        spin_lock(1);
        i64 n = sk_aln_fmt_trap(kout, sizeof kout, f, CTX_BYTES, (i64)read_cr2(), (i64)c);
        if (n > 0) uart_write(kout, (size_t)n <= sizeof kout ? (size_t)n : sizeof kout);
        poweroff(1);
    }
}
/* Idle loop of every AP: wakes on IPIs, starts its own LAPIC timer when the BSP posts a new command. */
_Noreturn void ap_main(u64 apic) {
    check_entry_flags();
    if (apic == 0 || apic >= MAX_CPUS) PANIC("AP APIC id out of range");
    cpu_init((unsigned)apic);
    (void)sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, (i64)((apic << 4) | 1u), 0);
    for (;;) {
        __asm__ volatile("sti; hlt; cli" ::: "memory");
        i64 cnt = sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, (i64)((apic << 4) | 1u), 1);
        if (cnt > 0) start_timer((unsigned)apic, (u64)cnt, 2);
        else if (cnt < 0) PANIC("AP timer count out of range");
    }
}

/* ---- Thin BSP twin-leaf & system-instruction executor driven by sk_aln_ctrl_step() ---- */
static i64 exec_core_leaf(u64 lid, u64 a1, u64 a2, u64 a3, u64 a4) {
    u8 *objs = a1 ? NETP + NET_OBJS : kmem + 256, *caps = a1 ? NETP + NET_CAPS : kmem;
    if (lid == 0) return vnet_init(VNET, G_VNET_MMIO_SIZE, NETP, NET_LEN);
    if (lid == 1) return vnet_reset(VNET, G_VNET_MMIO_SIZE);
    if (lid == 2) return csum_fold(csum_add(NETP, 64, 60, 8, 0));
    if (lid == 3) return lapic_timer(LAPIC, LAPIC_LEN, (i64)a1, (i64)a2);
    if (lid == 4) return ipi_send(LAPIC, LAPIC_LEN, (i64)a1, (i64)a2);
    if (lid == 5 || lid == 6) {
        if (a1 >= ST_ND) PANIC("exec_core_leaf dom out of range");
        u8 *pt = DOM_POOL + a1 * DOM_BYTES + 0x3000;
        return lid == 5 ? tlb_map(pt, 4096, (i64)a2, (i64)a3) : tlb_unmap(pt, 4096, (i64)a2);
    }
    if (lid == 7) return tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)a1, (i64)a2);
    if (lid == 8) return tlb_wait(mbox, MBOX_LEN, (i64)a1, (i64)a2, (i64)a3);
    if (lid == 9) return pte_encode((i64)a1, (i64)a2, (i64)a3);
    if (lid == 10) return obj_init(objs, 128, (i64)a2, (i64)a3, (i64)a4);
    if (lid == 11) return obj_revoke_all(objs, 128, (i64)a2);
    if (lid == 12) return cap_mint(caps, 256, objs, 128, (i64)a2, (i64)a3);
    if (lid == 13) return cap_check(caps, 256, objs, 128, (i64)a2, (i64)a3);
    return -1;
}
static i64 exec_net_poll_loop(void) {
    u64 busy = 0, frames = 0, batches = 0;
    for (;;) {
        u64 t0 = (u64)hal_rdtsc();
        i64 n = net_poll(VNET, G_VNET_MMIO_SIZE, NETP, NET_LEN, 32);
        if (n > 0) {
            busy += (u64)hal_rdtsc() - t0;
            frames += (u64)n;
            ++batches;
        }
        if (n < 0) return n;
        if (*(const volatile u64 *)(NETP + H_STOP)) {
            kctx[57] = busy;
            kctx[121] = frames;
            return (i64)batches;
        }
        if (n == 0) pause();
    }
}
static _Noreturn void sk_run_bsp(void) {
    struct {
        void *p;
        i64 n;
    } bufs[17] = {{kout, sizeof kout},      {st, ST_LEN},
                  {percpu, sizeof percpu},  {DOM_POOL, DOM_POOL_LEN},
                  {NETP, NET_LEN},          {LAPIC, LAPIC_LEN},
                  {kernel_pt0, 4096},       {kernel_pt2, 4096},
                  {kernel_pd, 4096},        {kernel_pd_mmio, 4096},
                  {idt, sizeof idt},        {tss, sizeof tss},
                  {mbox, MBOX_LEN},         {kfull, sizeof kfull},
                  {kipi, sizeof kipi},      {kline, sizeof kline},
                  {(void *)(uintptr_t)0x1000, (i64)(G_PVH_END - 0x1000)}};
    u64 b0 = 0, b1 = 0;
    for (;;) {
        if (sk_aln_ctrl_step(kctx, sizeof kctx, bufs[b0].p, bufs[b0].n, bufs[b1].p, bufs[b1].n) != 0)
            PANIC("ctrl_step");
        u64 op = kctx[48], a0 = kctx[51], a1 = kctx[52], a2 = kctx[53], a3 = kctx[54], a4 = kctx[55];
        b0 = kctx[49] < 17 ? kctx[49] : 0;
        b1 = kctx[50] < 17 ? kctx[50] : 0;
        if (op == 20)
            while (!(hal_com1_status() & 0x40)) pause();
        i64 hrc = hal_bsp_op(kctx, sizeof kctx);
        if (hrc == 1) continue;
        if (hrc == 2) {
            u8 buf[4], *p = buf;
            size_t n = 2;
            __asm__ volatile("rep insb" : "+D"(p), "+c"(n) : "d"((u16)0x3f8) : "memory");
            kctx[56] = 0;
            continue;
        }
        i64 ret = 0;
        if (op == 2) uart_write(kout, a0 <= sizeof kout ? (size_t)a0 : sizeof kout);
        else if (op == 3) ret = (i64)uart_getc();
        else if (op == 4) poweroff((int)a0);
        else if (op == 5) {
            spin_lock(1);
            uart_write(kout, a0 <= sizeof kout ? (size_t)a0 : sizeof kout);
            poweroff(1);
        } else if (op == 7) pause();
        else if (op == 8) __asm__ volatile("sti; hlt; cli" ::: "memory");
        else if (op == 10) {
            ksync[7] = a0;
            u64 cr4;
            __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
            __asm__ volatile("mov %0, %%cr4" : : "r"(cr4 & ~0x80ull) : "memory");
            __asm__ volatile("mov %0, %%cr4" : : "r"(cr4) : "memory");
            write_cr3((u64)(uintptr_t)kernel_pml4);
        } else if (op == 11) {
            cpu_init(0);
            (void)sk_aln_sync_op(ksync, sizeof ksync, percpu, sizeof percpu, 1, 0);
        } else if (op == 12) {
            record_cpu_prot(0);
            kctx[96] = kernel_pml4[0];
            kctx[70] = kernel_pdpt[0];
            kctx[71] = kernel_pdpt[3];
        } else if (op == 13) {
            u64 cr4;
            __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
            ret = (i64)cr4;
        } else if (op == 14) start_timer(0, a0, 3);
        else if (op == 15) {
            if (a0) spin_lock(0);
            else spin_unlock(0);
        } else if (op == 16) {
            void *aux = a0 == 9 ? (void *)st : (a0 == 12 ? (void *)DOM_POOL : (a0 == 13 ? (void *)kmem : (void *)percpu));
            i64 alen = a0 == 9 ? ST_LEN : (a0 == 12 ? DOM_POOL_LEN : (a0 == 13 ? (i64)sizeof kmem : (i64)sizeof percpu));
            if (sk_aln_exec_atomic(ksync, sizeof ksync, aux, alen, kctx, sizeof kctx) != 0) PANIC("exec_atomic");
            continue;
        } else if (op == 17) ret = exec_core_leaf(a0, a1, a2, a3, a4);
        else if (op == 18) ret = exec_net_poll_loop();
        else if (op == 19) __asm__ volatile("int $2" ::: "memory");
        kctx[56] = (u64)ret;
    }
}

_Noreturn void kernel_main(void) {
    check_entry_flags();
    static void (*const exc[32])(void) = {isr_0,  isr_1,  isr_2,  isr_3,  isr_4,  isr_5,  isr_6,  isr_7,
                                          isr_8,  isr_9,  isr_10, isr_11, isr_12, isr_13, isr_14, isr_15,
                                          isr_16, isr_17, isr_18, isr_19, isr_20, isr_21, isr_22, isr_23,
                                          isr_24, isr_25, isr_26, isr_27, isr_28, isr_29, isr_30, isr_31};
    const u64 misc[5] = {(u64)(uintptr_t)isr_other, (u64)(uintptr_t)isr_48, (u64)(uintptr_t)isr_64,
                         (u64)(uintptr_t)isr_65, (u64)(uintptr_t)isr_255};
    if (sk_aln_init_idt(idt, sizeof idt, exc, sizeof exc, misc, sizeof misc) != 0) PANIC("init IDT");
    u64 syms[24] = {(u64)(uintptr_t)__kernel_text_start, (u64)(uintptr_t)__kernel_text_end,
                    (u64)(uintptr_t)__kernel_ro_end,     (u64)(uintptr_t)__alien_leaves_vma,
                    (u64)(uintptr_t)__alien_leaves_end,  (u64)(uintptr_t)kernel_pt0,
                    (u64)(uintptr_t)kernel_pt2,          (u64)(uintptr_t)kernel_pml4,
                    (u64)(uintptr_t)kernel_pdpt,         (u64)(uintptr_t)kernel_pd,
                    (u64)(uintptr_t)kernel_pd_mmio,      (u64)(uintptr_t)(nmi_stacks[0] + sizeof nmi_stacks[0]),
                    kernel_pdpt[0],                      kernel_pdpt[3],
                    (u64)(uintptr_t)user_code_start,     (u64)(uintptr_t)(DOM_POOL + 0x4000),
                    UVA(u_spin),                         UVA(u_count),
                    UVA(u_probe),                        UVA(u_dirty_ud),
                    UVA(u_dirty_pf),                     UVA(u_dirty_gp),
                    UVA(u_umip),                         smp_leaves_name[0] == 'a'};
    memcpy(&kctx[58], syms, sizeof syms);
    kctx[95] = boot_info;
    sk_run_bsp();
}
