/* AlienOS unified x86-64 kernel: global CPU/scheduler/page-table state and ABI locks.
 * Per-CPU GDT/TSS/IST/GS_BASE, XSAVE/FXSAVE switching, SYSCALL MSRs, SMEP/SMAP/PCID, 4 KiB W^X
 * kernel mappings, SMP bring-up, AP loop, protection audit, and LAPIC-timer scheduler live in
 * MIR-verified Typed Alien-S leaves (kernel_emit.aln + capstone_kcore{,2,3,4,5,6,7}_leaves.aln)
 * driven by Pure-Alien x64_kern_emit.aln (x64_kern_fsm.o). */
#include "kernel.h"

struct kern_ctl {
  volatile u64 deadline, cmd, count, prot_gen, timed_out, s1_gen, s1_done, tsc_cpu, tsc_ap,
      tsc_done;
  u64 ap_s1_seen[MAX_CPUS], req_op_a, req_arg;
};
_Static_assert(
    sizeof(struct kern_ctl) == 128 && offsetof(struct kern_ctl, cmd) == 8 &&
        offsetof(struct kern_ctl, count) == 16 && offsetof(struct kern_ctl, prot_gen) == 24 &&
        offsetof(struct kern_ctl, s1_gen) == 40 && offsetof(struct kern_ctl, s1_done) == 48 &&
        offsetof(struct kern_ctl, ap_s1_seen) == 80 && offsetof(struct kern_ctl, req_op_a) == 112 &&
        offsetof(struct kern_ctl, req_arg) == 120 && offsetof(struct percpu, kstack) == 16 &&
        offsetof(struct percpu, uscratch) == 24 && sizeof(struct percpu) == 256 &&
        offsetof(struct percpu, stopped) == 64 && offsetof(struct percpu, timer_on) == 56 &&
        offsetof(struct percpu, seen_cmd) == 88 && offsetof(struct percpu, tick_cycles) == 168 &&
        offsetof(struct percpu, syscalls) == 208 && offsetof(struct percpu, dirty_faults) == 232 &&
        offsetof(struct percpu, apic) == 32 && offsetof(struct percpu, gs_ok) == 72 &&
        offsetof(struct percpu, prot_ok) == 80 && offsetof(struct percpu, cr0) == 112 &&
        offsetof(struct percpu, shoot_ipis) == 184 && U_LO == 0x40000000ull &&
        U_HI == 0x40200000ull && USEL_CODE == 0x33 && USEL_DATA == 0x2b && VEC_TIMER == 48 &&
        VEC_SHOOT == 64 && VEC_KICK == 65 && VEC_BLK == 80 && VEC_NET == 81 && VEC_GPU == 82 &&
        VEC_INP == 83 && VEC_SPURIOUS == 255 && G_PVH_INFO == 0x6000ull &&
        G_AP_TRAMP == 0x8000ull && NX_BIT == (1ull << 63) && G_PVH_END == 28672 && P_CR2 == 40 &&
        ST_STOP == 6144 && U_SHARED == 0x401a0000ull,
    "kern_ctl/percpu/IDT/W^X/PVH ABI mismatch with capstone_kcore*_leaves.aln");

struct percpu percpu[MAX_CPUS];
u8 st[ST_LEN] __attribute__((aligned(64))), mbox[MBOX_LEN] __attribute__((aligned(64)));
volatile u32 sched_lock, print_lock;
volatile u64 flag_leaks;
u64 kglob[16];
i64 g_ap_tsc_offset_cyc[MAX_CPUS];
_Alignas(8) struct kern_ctl kctl;
u64 shared_frame, sh_full[512], sh_ipi[512];
_Alignas(4096) u64 kernel_pt[3][512];
_Alignas(16) u64 gdt[MAX_CPUS][9];
_Alignas(16) u8 tss[MAX_CPUS][104], idt[256][16], rsp0_stacks[MAX_CPUS][16384],
    ist_stacks[MAX_CPUS][5][8192];
_Alignas(64) u8 fpu_area[ST_ND][4096];
_Static_assert(sizeof(tss) == MAX_CPUS * 104 && sizeof(idt) == 4096 &&
                   sizeof(rsp0_stacks[0]) == 16384 && sizeof(ist_stacks[0]) == 40960,
               "TSS/IDT/stack stride ABI mismatch with capstone_kcore6_leaves.aln");
void (*volatile g_s1_par_fn)(unsigned cpu, void *ctx);
void *volatile g_s1_par_ctx;
