/* AlienOS SMP + VirtIO-Net guest kernel: ABI layout locks, shared kernel BSS buffers,
 * and razor-thin freestanding x86-64 C primitives (memset/memcpy, pause, spin_lock, and
 * LGDT/LRETQ/LTR/LIDT/CR0/CR4 hardware load). All kernel control-plane, BSP/AP/trap/IRQ
 * orchestration, and leaf dispatch run in Pure Alien (smp_ring0_emit.aln -> smp-kcore.o)
 * and Typed Alien-S (net_emit.aln, smp_hal_isa.aln, smp_kernel_{ctrl,leaves,leaves_2}.aln). */
#include <stddef.h>
#include <stdint.h>

#include "smp_net.h"

typedef int64_t i64;
typedef uint64_t u64;
typedef uint32_t u32;
typedef uint16_t u16;
typedef uint8_t u8;

extern i64 sk_aln_sync_op(void *ksync, i64 kn, void *pcs, i64 pn, i64 cmd, i64 arg);
extern i64 sk2_aln_ksync_op(void *ksync, i64 kn, i64 op, i64 val);

#define DOM_BYTES 0x8000u
#define DOM_POOL_LEN ((i64)(ST_ND * DOM_BYTES + 4096u))
#define SHARED_FRAME (G_DOM_POOL + ST_ND * DOM_BYTES)
#define LVT_MASKED 0x10000u
#define RFLAGS_DF (1ull << 10)
#define RFLAGS_AC (1ull << 18)

enum { LOCK_SCHED = 0, LOCK_PRINT = 1 };
enum { KSYNC_OP_GET_CR4 = 1 };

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
  u64 dirty_faults;
  u64 scratch[2];
} __attribute__((aligned(64)));

_Static_assert(ST_LEN == 8192 && ST_ND == 16 && ST_DOM(1) == 256 && ST_CPU(0) == 4096 &&
                   ST_CPU(1) == 4352 && ST_STOP == 6144 && P_CUR == 0 && P_LAST == 8 &&
                   P_TICKS == 16 && P_SWITCH == 24 && P_IDLE == 32 && P_CR2 == 40 &&
                   MAX_CPUS == 4 && D_STATE == 0 && D_AFF == 4 && D_KIND == 12 && D_RUNS == 16 &&
                   D_PREEMPT == 24 && D_MIGR == 32 && D_CR3 == 40 && D_FVEC == 48 && D_FCPU == 52 &&
                   D_FCR2 == 56 && D_FRIP == 64 && D_FERR == 72 && D_CTX == 80 &&
                   CTX_BYTES == 176 && F_VEC == 15 && F_ERR == 16 && F_RIP == 17 && F_CS == 18 &&
                   F_RFLAGS == 19 && F_RSP == 20 && F_SS == 21 && NET_PT == 256 &&
                   NET_CAPS == 512 && NET_OBJS == 768 && NET_LEN == 274432 && G_NET == 25165824 &&
                   G_DOM_POOL == 16777216 && DOM_BYTES == 32768u && DOM_POOL_LEN == 528384 &&
                   SHARED_FRAME == 17301504ull && G_PVH_END == 28672ull &&
                   G_LAPIC == 4276092928ull && H_BASE == 0 && H_STOP == 64 && H_MAC == 40 &&
                   H_IP == 48 && C_RX == 128 && C_TX == 136 && C_ARP == 144 && C_ECHO == 152 &&
                   C_HTTP == 160 && C_RPC == 168 && C_DETH == 176 && C_DCSUM == 184 &&
                   C_DCAP == 192 && C_DOTHER == 200 && C_TXFULL == 208 && C_KICK == 216 &&
                   C_NOKICK == 224 && C_DPORT == 232 && SVC_ECHO == 1 && SVC_HTTP == 2 &&
                   SVC_RPC == 3 && USEL_DATA == 0x23 && USEL_CODE == 0x2b && KSEL_CODE == 0x18 &&
                   U_CODE == 0x40000000ull && U_DATA == 0x40002000ull &&
                   U_SHARED == 0x40003000ull && DS_FREE == 0 && DS_RUNNABLE == 1 &&
                   DS_FAULTED == 3 && G_AP_TRAMP == 0x8000ull && VEC_TIMER == 48 &&
                   VEC_SHOOT == 64 && VEC_KICK == 65 && VEC_SPURIOUS == 255 &&
                   LVT_MASKED == 65536u && (LVT_MASKED | VEC_TIMER) == 65584u && MB_SEQ == 0 &&
                   MB_VA == 8 && MB_APIC == 16 && MB_OTHERS == 24,
               "smp_net.h constants must match sk_aln_*, sk2_aln_*, and smp_ring0_emit.aln");
_Static_assert(
    sizeof(struct percpu) == 192 && MAX_CPUS * sizeof(struct percpu) == 768 &&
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
        offsetof(struct percpu, dirty_faults) == 160 && offsetof(struct percpu, scratch) == 168 &&
        sizeof(struct tss64) == 104 && offsetof(struct tss64, rsp) == 4 &&
        offsetof(struct tss64, ist) == 36 && offsetof(struct tss64, ist) + 2 * sizeof(u64) == 52 &&
        offsetof(struct tss64, iomap) == 102 && sizeof(struct gate64) == 16 &&
        offsetof(struct hvm_start_info, magic) == 0 &&
        offsetof(struct hvm_start_info, cmdline_paddr) == 24 && RFLAGS_DF == (1ull << 10) &&
        RFLAGS_AC == (1ull << 18) && (RFLAGS_AC | RFLAGS_DF) == 263168ull &&
        (RFLAGS_AC | RFLAGS_DF | 0x202ull) == 263682ull,
    "x86 percpu/TSS/IDT/PVH/RFLAGS layout must match sk_aln_* and smp_ring0_emit.aln");

struct percpu sk_percpu[MAX_CPUS];
_Alignas(4096) u64 sk_kernel_pt0[512], sk_kernel_pt2[512];
_Alignas(16) u64 sk_gdt[MAX_CPUS][8];
_Alignas(16) struct tss64 sk_tss[MAX_CPUS];
_Alignas(16) struct gate64 sk_idt[256];
_Alignas(16) u8 sk_rsp0_stacks[MAX_CPUS][16384], sk_irq_stacks[MAX_CPUS][8192];
_Alignas(16) u8 sk_df_stacks[MAX_CPUS][4096], sk_nmi_stacks[MAX_CPUS][4096];
_Alignas(64) u8 sk_st[ST_LEN], sk_mbox[MBOX_LEN];
_Alignas(16) u8 sk_kmem[384];
_Alignas(64) u64 sk_ksync[8];
char sk_kout[4096], sk_kline[256];
u64 sk_kfull[512], sk_kipi[512], sk_kctx[136];

_Static_assert(
    sizeof sk_percpu == 768 && sizeof sk_tss[0] == 104 && sizeof sk_idt == 4096 &&
        sizeof sk_kctx == 1088 && sizeof sk_ksync == 64 && sizeof sk_kmem == 384 &&
        sizeof sk_nmi_stacks[0] == 4096 && MBOX_LEN == 512,
    "kctx/ksync/kmem/percpu/tss/idt sizes must match smp_kernel_* and smp_ring0_emit.aln");

/* ---- Freestanding Ring-0 C primitives ---- */
void *memset(void *dst, int byte, size_t len) {
  void *d = dst;
  __asm__ volatile("rep stosb" : "+D"(d), "+c"(len) : "a"((u8)byte) : "memory");
  return dst;
}
void *memcpy(void *dst, const void *src, size_t len) {
  void *d = dst;
  __asm__ volatile("rep movsb" : "+D"(d), "+S"(src), "+c"(len)::"memory");
  return dst;
}
void sk_pause(void) { __asm__ volatile("pause" ::: "memory"); }
/* Non-spinning Alien-S TTAS trylock wrapped with x86 PAUSE for KVM PLE friendliness. */
void sk_spin_lock(u64 lock_id) {
  while (sk_aln_sync_op(sk_ksync, sizeof sk_ksync, sk_percpu, sizeof sk_percpu, (i64)(lock_id << 4),
                        1) != 1)
    sk_pause();
}
/* Load per-CPU GDT/CS/data-segs/TR/IDT and enable CR0.WP|TS|MP + CR4 protection bits. */
void sk_load_cpu_hw(unsigned c) {
  const struct table_ptr gdtr = {sizeof sk_gdt[c] - 1, (u64)(uintptr_t)sk_gdt[c]};
  const struct table_ptr idtr = {sizeof sk_idt - 1, (u64)(uintptr_t)sk_idt};
  __asm__ volatile("lgdt %0\n\tpushq $0x18\n\tleaq 1f(%%rip), %%rax\n\tpushq %%rax\n\tlretq\n1:\n\t"
                   "mov $0x10, %%eax\n\tmov %%eax, %%ds\n\tmov %%eax, %%es\n\tmov %%eax, %%ss\n\t"
                   "ltr %w1\n\tlidt %2"
                   :
                   : "m"(gdtr), "r"(0x30), "m"(idtr)
                   : "rax", "memory");
  u64 cr0, cr4;
  __asm__ volatile("mov %%cr0, %0; mov %%cr4, %1" : "=r"(cr0), "=r"(cr4));
  cr0 |= 0x1000aull; /* WP | TS | MP */
  cr4 |= (u64)sk2_aln_ksync_op(sk_ksync, sizeof sk_ksync, KSYNC_OP_GET_CR4, 0);
  __asm__ volatile("mov %0, %%cr0; mov %1, %%cr4" : : "r"(cr0), "r"(cr4) : "memory");
}
