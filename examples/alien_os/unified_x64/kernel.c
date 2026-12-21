/* AlienOS unified x86-64 kernel: freestanding platform trampoline. Per-CPU GDT/TSS/IST/GS_BASE,
 * XSAVE/FXSAVE switching, SYSCALL MSRs, SMEP/SMAP/PCID, 4 KiB W^X kernel mappings, SMP bring-up,
 * AP loop, protection audit, and LAPIC-timer scheduler live in MIR-verified Typed Alien-S leaves
 * (kernel_emit.aln + capstone_kcore{,2,3,4,5,6}_leaves.aln). */
#include "kernel.h"

extern void isr_0(void), isr_1(void), isr_2(void), isr_3(void), isr_4(void), isr_5(void),
    isr_6(void);
extern void isr_7(void), isr_8(void), isr_9(void), isr_10(void), isr_11(void), isr_12(void),
    isr_13(void);
extern void isr_14(void), isr_15(void), isr_16(void), isr_17(void), isr_18(void), isr_19(void),
    isr_20(void);
extern void isr_21(void), isr_48(void), isr_64(void), isr_65(void), isr_80(void), isr_81(void),
    isr_82(void), isr_83(void), isr_255(void);
extern void isr_other(void), syscall_entry(void);
extern void fpu_save_area(void *area, int xsave), fpu_restore_area(void *area, int xsave);
extern u8 __kernel_text_start[], __kernel_text_end[], __kernel_ro_end[], __alien_leaves_vma[],
    __alien_leaves_end[];
extern u64 kernel_pd[512], kernel_pd_mmio[512];
extern u32 boot_info;

struct __attribute__((packed)) table_ptr {
  u16 limit;
  u64 base;
};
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
u64 tsc_khz, lapic_khz, ncpu, boot_tsc, xsave_mode, xcr0_val, pcid_on, cr4_prot_bits, capstone_mode;
u64 g_max_vcpu_tsc_skew_us, g_max_vcpu_tsc_rtt_us;
i64 g_ap_tsc_offset_cyc[MAX_CPUS];
static _Alignas(8) struct kern_ctl kctl;
static u64 ncpu_req, fpu_size, shared_frame, sh_full[512], sh_ipi[512];
static _Alignas(4096) u64 kernel_pt[3][512];
static _Alignas(16) u64 gdt[MAX_CPUS][9];
static _Alignas(16) u8 tss[MAX_CPUS][104], idt[256][16], rsp0_stacks[MAX_CPUS][16384],
    ist_stacks[MAX_CPUS][5][8192];
static _Alignas(64) u8 fpu_area[ST_ND][4096];
_Static_assert(sizeof(tss) == MAX_CPUS * 104 && sizeof(idt) == 4096 &&
                   sizeof(rsp0_stacks[0]) == 16384 && sizeof(ist_stacks[0]) == 40960,
               "TSS/IDT/stack stride ABI mismatch with capstone_kcore6_leaves.aln");
static void (*volatile g_s1_par_fn)(unsigned cpu, void *ctx);
static void *volatile g_s1_par_ctx;

static i64 kc6_op(void *a, i64 al, void *b, i64 bl, u64 w0, u64 w1, u64 op) {
  u64 w[3] = {w0, w1, op};
  return kc6_leaf_call((u8 *)a, al, (u8 *)b, bl, (u8 *)w, sizeof w);
}

/* ---- Core freestanding hardware primitives ---- */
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
u64 rdtsc(void) { return (u64)uk_rdtsc(); }
void invlpg(u64 va) { __asm__ volatile("invlpg (%0)" : : "r"(va) : "memory"); }
unsigned cpu_id(void) {
  u64 c;
  __asm__ volatile("mov %%gs:8, %0" : "=r"(c));
  return (unsigned)c;
}
void spin_lock(volatile u32 *l) {
  while (__atomic_exchange_n(l, 1, __ATOMIC_ACQUIRE))
    while (*l)
      __asm__ volatile("pause" ::: "memory");
}
void spin_unlock(volatile u32 *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
u64 spin_lock_irqsave(volatile u32 *l) {
  u64 rf;
  __asm__ volatile("pushfq; popq %0; cli" : "=r"(rf)::"memory");
  spin_lock(l);
  return rf;
}
void spin_unlock_irqrestore(volatile u32 *l, u64 rf) {
  spin_unlock(l);
  if (rf & 0x200ull)
    __asm__ volatile("sti" ::: "memory");
}
u64 g64(const u8 *p, u64 o) {
  u64 v;
  memcpy(&v, p + o, 8);
  return v;
}
u32 g32(const u8 *p, u64 o) {
  u32 v;
  memcpy(&v, p + o, 4);
  return v;
}
void p64(u8 *p, u64 o, u64 v) { memcpy(p + o, &v, 8); }
void p32(u8 *p, u64 o, u32 v) { memcpy(p + o, &v, 4); }
u64 clock_ns(void) {
  u64 w[5] = {rdtsc(), boot_tsc, tsc_khz, 0, 15};
  return (u64)kc6_leaf_call(0, 0, 0, 0, (u8 *)w, sizeof w);
}
void fpu_scrub(unsigned d) { (void)kc6_op(fpu_area[d], sizeof fpu_area[0], 0, 0, 0, 0, 105); }
void check_entry_flags(void) {
  u64 f;
  __asm__ volatile("pushfq; pop %0" : "=r"(f));
  if (f & ((1ull << 10) | (1ull << 18))) {
    __atomic_add_fetch(&flag_leaks, 1, __ATOMIC_RELAXED);
    __asm__ volatile("cld\n\tpushfq\n\tandq $~0x40000, (%%rsp)\n\tpopfq" ::: "cc", "memory");
  }
}
void uart_write(const char *s, size_t n) {
  while (n) {
    size_t c = n > 256 ? 256 : n;
    n -= c;
    while (!(uk_in8(0x3fd) & 0x20))
      __asm__ volatile("pause" ::: "memory");
    __asm__ volatile("rep outsb" : "+S"(s), "+c"(c) : "d"((u16)0x3f8) : "memory");
  }
}
void print(const char *s) {
  size_t n = 0;
  while (s[n])
    ++n;
  uart_write(s, n);
}
void emit_fmt(i64 kind, const void *a, i64 alen, const void *b, i64 blen, const void *hdr,
              size_t hlen) {
  u8 buf[520];
  p64(buf, 0, (u64)kind);
  if (hdr && hlen)
    memcpy(buf + 8, hdr, hlen);
  p64(buf, 512, 16);
  i64 n = kc6_leaf_call((u8 *)a, alen, (u8 *)b, blen, buf, sizeof buf);
  if (n > 0)
    uart_write((const char *)buf, (size_t)n);
}
void num(u64 v) {
  i64 a[2] = {(i64)v, 0};
  emit_fmt(9, a, 0, a, sizeof a, 0, 0);
}
void kv(const char *k, u64 v) {
  u8 buf[96];
  size_t kl = 0;
  while (k[kl])
    ++kl;
  i64 n = kc6_op(buf, sizeof buf, (void *)k, (i64)kl + 1, v, 0, 120);
  if (n > 0)
    uart_write((const char *)buf, (size_t)n);
}
_Noreturn void poweroff(int failure) {
  while (!(uk_in8(0x3fd) & 0x40))
    __asm__ volatile("pause" ::: "memory");
  (void)uk_out16(G_SHUTDOWN_PORT, failure ? 0x2001 : 0x2000);
  for (;;)
    __asm__ volatile("cli; hlt");
}
_Noreturn void panic(const char *why) {
  __asm__ volatile("cli");
  spin_lock(&print_lock);
  print("kernel panic: ");
  print(why);
  print("\n");
  poweroff(1);
}

/* ---- Unified HW/ISA trampoline driving MIR-verified kc6_kern_step ---- */
i64 kern_exec(u64 mode, u64 a0, u64 a1, u64 *f, char *line, size_t cap, u64 *out_extra) {
  static u64 *const gv[11] = {&tsc_khz,  &lapic_khz, &ncpu,          &xsave_mode,
                              &xcr0_val, &pcid_on,   &cr4_prot_bits, &capstone_mode,
                              &ncpu_req, &fpu_size,  &boot_tsc};
  static const u8 ltab[11][3] = {
      {3, 7, 109}, {0, 0, 0},   {7, 3, 111}, {4, 7, 110}, {2, 7, 112}, {0, 8, 114},
      {0, 0, 0},   {0, 1, 115}, {9, 8, 116}, {7, 8, 108}, {7, 8, 107},
  };
  static const void *const kpa[15] = {__kernel_text_start,
                                      __kernel_text_end,
                                      __kernel_ro_end,
                                      __alien_leaves_vma,
                                      __alien_leaves_end,
                                      kernel_pt[0],
                                      kernel_pt[1],
                                      kernel_pt[2],
                                      kernel_pdpt,
                                      kernel_pd_mmio,
                                      0,
                                      0,
                                      ist_stacks,
                                      rsp0_stacks,
                                      tss};
  static const u8 smap[9] = {4, 1, 7, 10, 11, 12, 13, 14, 9};
  u64 km[15], ctx[128] = {mode, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, a0, a1};
  for (unsigned i = 0; i < 15; ++i)
    km[i] = (u64)(uintptr_t)kpa[i];
  km[10] = kernel_pml4[0];
  km[11] = kernel_pdpt[3];
  for (unsigned i = 0; i < 11; ++i)
    ctx[50 + i] = *gv[i];
  ctx[61] = (u64)(uintptr_t)kernel_pml4;
  ctx[62] = (u64)(uintptr_t)syscall_entry;
  ctx[63] = kernel_pt[0][0];
  if (mode == 18) {
    ctx[0] = 0;
    ctx[119] = ncpu;
    ctx[120] = lapic_khz;
    ctx[121] = tsc_khz;
    ctx[122] = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
    ctx[123] = cr4_prot_bits;
  }
  u8 *tp[15] = {(u8 *)&kctl,
                st,
                mbox,
                LAPIC,
                (u8 *)doms,
                (u8 *)f,
                (u8 *)line,
                (u8 *)percpu,
                (u8 *)(ctx + 32),
                (u8 *)(ctx + 40),
                caps_all,
                objs,
                (u8 *)(ctx + 64),
                (u8 *)ctx,
                (u8 *)(ctx + 96)};
  i64 tl[15] = {sizeof kctl,     ST_LEN,   MBOX_LEN,      LAPIC_LEN, sizeof doms,
                f ? 176 : 0,     (i64)cap, sizeof percpu, 104,       48,
                sizeof caps_all, OBJS_LEN, 256,           512,       64};
  int sh = mode == 18;
  u64 *c = sh ? (ctx + 106) : (ctx + 5), *rvp = sh ? (ctx + 113) : (ctx + 12), *a = ctx + 96;
  for (i64 act;;) {
    u64 sel = ctx[4] < 7u ? ctx[4] : 0u;
    act = sh ? kc5_shell_kern((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)ctx, sizeof ctx)
             : kc6_kern_step((u8 *)percpu, sizeof percpu, (u8 *)ctx, sizeof ctx, tp[sel], tl[sel]);
    if (act == 0) {
      if (out_extra)
        *out_extra = ctx[15];
      return (i64)*rvp;
    }
    if (act == 15)
      continue;
    if (act == 1) {
      if (c[0] == 0)
        *rvp = (u64)uk_in8((i64)c[1]);
      else if (c[0] == 1)
        (void)uk_out8((i64)c[1], (i64)c[2]);
      else if (c[0] == 3)
        *rvp = (u64)uk_rdtsc();
      else if (c[0] == 4) {
        __asm__ volatile("lfence" ::: "memory");
        *rvp = rdtsc();
        __asm__ volatile("lfence" ::: "memory");
      } else if (c[0] == 5)
        *rvp = (u64)uk_rdmsr((i64)c[1]);
      else if (c[0] == 6)
        (void)uk_wrmsr((i64)c[1], (i64)c[2]);
      else {
        u32 r[4];
        __asm__ volatile("cpuid"
                         : "=a"(r[0]), "=b"(r[1]), "=c"(r[2]), "=d"(r[3])
                         : "a"((u32)c[1]), "c"((u32)c[2]));
        for (unsigned k = 0; k < 4; ++k)
          ctx[32 + k] = r[k];
      }
    } else if (act == 2) {
      u64 v = 0;
      if (c[0] == 0) {
        __asm__ volatile("mov %%cr0, %0" : "=r"(v));
        *rvp = v;
      } else if (c[0] == 1) {
        __asm__ volatile("mov %%cr2, %0" : "=r"(v));
        *rvp = v;
      } else if (c[0] == 2) {
        __asm__ volatile("mov %%cr4, %0" : "=r"(v));
        *rvp = v;
      } else if (c[0] == 3)
        __asm__ volatile("mov %0, %%cr3" : : "r"(c[1]) : "memory");
      else if (c[0] == 4)
        __asm__ volatile("mov %0, %%cr4" : : "r"(c[1]) : "memory");
      else if (c[0] == 5)
        invlpg(c[1]);
      else if (c[0] == 6) {
        u32 lo, hi;
        __asm__ volatile("xgetbv" : "=a"(lo), "=d"(hi) : "c"(0u));
        *rvp = ((u64)hi << 32) | lo;
      } else if (c[0] == 7)
        __asm__ volatile("xsetbv" : : "c"(0u), "a"((u32)c[1]), "d"((u32)(c[1] >> 32)) : "memory");
      else if (c[0] == 8)
        __asm__ volatile("pause" ::: "memory");
      else if (c[0] == 9)
        __asm__ volatile("sti; hlt; cli" ::: "memory");
      else if (c[0] == 10)
        __asm__ volatile("sti; pause; cli" ::: "memory");
      else if (c[0] == 11)
        __asm__ volatile("cli");
      else if (c[0] == 12) {
        const struct table_ptr gdtr = {sizeof gdt[c[1]] - 1, (u64)(uintptr_t)gdt[c[1]]},
                               idtr = {sizeof idt - 1, (u64)(uintptr_t)idt};
        __asm__ volatile(
            "lgdt %0\n\tpushq $0x18\n\tleaq 1f(%%rip), %%rax\n\tpushq %%rax\n\tlretq\n1:\n\t"
            "mov $0x20, %%eax\n\tmov %%eax, %%ds\n\tmov %%eax, %%es\n\tmov %%eax, %%ss\n\tltr "
            "%w1\n\tlidt %2"
            :
            : "m"(gdtr), "r"(TSS_SEL), "m"(idtr)
            : "rax", "memory");
      } else {
        u64 self, idx;
        __asm__ volatile("mov %%gs:0, %0; mov %%gs:8, %1" : "=r"(self), "=r"(idx));
        *rvp = self == (u64)(uintptr_t)&percpu[c[1]] && idx == c[1];
      }
    } else if (act == 3) {
      if (c[0] == 0)
        spin_lock(&sched_lock);
      else if (c[0] == 1)
        spin_unlock(&sched_lock);
      else if (c[0] == 2)
        spin_lock(&print_lock);
      else if (c[0] == 3) {
        if ((i64)c[1] != (i64)c[2]) {
          if ((i64)c[1] >= 0)
            fpu_save_area(fpu_area[c[1]], (int)xsave_mode);
          if ((i64)c[2] >= 0)
            fpu_restore_area(fpu_area[c[2]], (int)xsave_mode);
        }
      } else if (c[0] == 4)
        __atomic_or_fetch(&doms[c[1]].loaded_cpu_mask, 1u << c[2], __ATOMIC_SEQ_CST);
      else {
        if (sh)
          ctx[124] = percpu[0].dirty_faults;
        *rvp = __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED);
      }
    } else if (act == 4) {
      if (c[0] == 24)
        *rvp = (u64)kc6_leaf_call(tp[smap[c[1]]], tl[smap[c[1]]], tp[smap[c[2]]], tl[smap[c[2]]],
                                  (u8 *)(c + 3), 32);
      else if (c[0] == 0) {
        u8 *cmd = c[1] ? (u8 *)(uintptr_t)c[1] : 0;
        i64 cl = 0;
        if (cmd)
          while (cmd[cl])
            ++cl;
        ctx[35] = 106;
        *rvp = (u64)kc6_leaf_call((u8 *)(uintptr_t)boot_info, 56, cmd, cmd ? cl + 1 : 0,
                                  (u8 *)(ctx + 32), 32);
      } else if (c[0] == 1) {
        void (*const addrs[31])(void) = {isr_other, isr_0,  isr_1,  isr_2,  isr_3,  isr_4,  isr_5,
                                         isr_6,     isr_7,  isr_8,  isr_9,  isr_10, isr_11, isr_12,
                                         isr_13,    isr_14, isr_15, isr_16, isr_17, isr_18, isr_19,
                                         isr_20,    isr_21, isr_48, isr_64, isr_65, isr_80, isr_81,
                                         isr_82,    isr_83, isr_255};
        ctx[12] = (u64)kc6_op(idt, sizeof idt, (void *)addrs, sizeof addrs, 0, 0, 100);
      } else if (c[0] == 3) {
        percpu[c[1]].self = &percpu[c[1]];
        percpu[c[1]].kstack = (u64)kc6_pack_meta((const u8 *)km, sizeof km, (u8 *)ctx, sizeof ctx,
                                                 (i64)(2 | (c[1] << 8)));
        *rvp = (u64)kc6_leaf_call((u8 *)gdt[c[1]], sizeof gdt[0], tss[c[1]], sizeof tss[0],
                                  (u8 *)(ctx + 32), 40);
      } else if (c[0] == 4) {
        (void)kc6_pack_meta((const u8 *)km, sizeof km, (u8 *)ctx, sizeof ctx, 3);
        *rvp =
            (u64)kc6_leaf_call((u8 *)idt, sizeof idt, (u8 *)tss, sizeof tss, (u8 *)(ctx + 64), 184);
      } else if (c[0] == 21) {
        (void)kc6_pack_meta((const u8 *)km, sizeof km, (u8 *)ctx, sizeof ctx, (i64)(c[1] << 8));
        *rvp = kc6_leaf_call((u8 *)kernel_pt, sizeof kernel_pt, (u8 *)kernel_pd, sizeof kernel_pd,
                             (u8 *)(ctx + 32), 88) != 0;
      } else if (c[0] == 22)
        *rvp = kc6_op(kernel_pd_mmio, sizeof kernel_pd_mmio, 0, 0, 4, 0, 105) == 0;
      else if (c[0] == 23) {
        (void)kc6_pack_meta((const u8 *)km, sizeof km, (u8 *)ctx, sizeof ctx, 1);
        *rvp = kc6_leaf_call((u8 *)kernel_pd, sizeof kernel_pd, (u8 *)kernel_pd_mmio,
                             sizeof kernel_pd_mmio, (u8 *)(ctx + 32), 64) == 1;
      } else if (c[0] == 5)
        ctx[12] = (u64)sched_tick(st, ST_LEN, f, CTX_BYTES, (i64)c[1]);
      else if (c[0] == 6)
        ctx[12] = (u64)sched_fault(st, ST_LEN, f, CTX_BYTES, (i64)c[1], (i64)c[2]);
      else if (c[0] == 7)
        (void)tlb_ack(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)c[1], (i64)c[2]);
      else if (c[0] == 8)
        ctx[12] = (u64)ipi_send(LAPIC, LAPIC_LEN, (i64)c[1], (i64)c[2]);
      else if (c[0] == 9 || c[0] == 11) {
        if (c[0] == 9) {
          kctl.req_op_a = c[1];
          kctl.req_arg = c[2];
        }
        *rvp = (u64)kc6_tri_call((u8 *)&kctl, sizeof kctl,
                                 c[0] == 11 ? (u8 *)&percpu[c[1]] : (u8 *)percpu,
                                 c[0] == 11 ? sizeof percpu[0] : sizeof percpu, LAPIC, LAPIC_LEN);
      } else {
        const u8 *e = ltab[c[0] - 10];
        if (e[2] == 112) {
          u64 sq[2] = {c[1], 112};
          *rvp =
              (u64)kc6_leaf_call(mbox, MBOX_LEN, (u8 *)percpu, sizeof percpu, (u8 *)sq, sizeof sq);
          ctx[32] = sq[0];
        } else
          *rvp = (u64)kc6_op(tp[e[0]], tl[e[0]], tp[e[1]], tl[e[1]], c[1],
                             e[2] == 110 ? (u64)(uintptr_t)kernel_pml4 : c[2], e[2]);
      }
    } else if (act == 5) {
      if (c[0] == 0)
        (void)kdom_dir(8, 0, 0, 0, 0, 0);
      else if (c[0] == 1)
        (void)kdev_dir(2, 0, 0, 0, 0, 0, 0);
      else if (c[0] == 2)
        capstone_boot_stage1();
      else if (c[0] == 3)
        capstone_timer_tick();
      else if (c[0] == 4) {
        u64 dx[64] = {5, 0, 0, 0, 0, 0, 0, c[1], capstone_mode};
        (void)kdev_exec(0, dx, 0, 0, 0, 0, 0);
      } else if (c[0] == 5)
        domain_fault(f, c[1]);
      else if (c[0] == 6) {
        if (c[1] == 2)
          ctx[38] = (ctx[33] == 6 && ctx[35] >= km[3] && ctx[35] < km[4]) ? 1ull : 0ull;
        emit_fmt(c[1] == 1 ? 1 : 0, percpu, sizeof percpu, ctx + 32, c[1] == 1 ? 96 : 56, 0, 0);
      } else if (c[0] == 7)
        poweroff((int)c[1]);
      else if (c[0] == 8) {
        if (sh) {
          u8 eb[64];
          (void)kc6_op(eb, 64, 0, 0, 0, c[1], 122);
          panic((const char *)eb);
        }
        panic((const char *)(ctx + 32));
      } else if (c[0] == 9)
        shell_loop();
      else if (c[0] == 10) {
        void (*fn)(unsigned, void *) = __atomic_load_n(&g_s1_par_fn, __ATOMIC_ACQUIRE);
        if (fn)
          fn((unsigned)c[1], __atomic_load_n(&g_s1_par_ctx, __ATOMIC_ACQUIRE));
        if (c[1])
          __atomic_add_fetch(&kctl.s1_done, 1, __ATOMIC_RELEASE);
      } else if (c[0] == 11) {
        for (unsigned i = 0; i < 11; ++i)
          *gv[i] = ctx[50 + i];
        g_max_vcpu_tsc_skew_us = ctx[32];
        g_max_vcpu_tsc_rtt_us = ctx[33];
        ctx[63] = kernel_pt[0][0];
      } else if (c[0] == 12)
        *rvp = (u64)kdev_dir(14, 0, 0, 0, 0, 0, 0);
      else if (c[0] == 13)
        g_ap_tsc_offset_cyc[c[1]] = (i64)c[2];
      else if (c[0] == 14) {
        emit_fmt(18, 0, 0, 0, 0, &c[1], 8);
        if (c[1] == 1)
          poweroff(0);
        if (c[1] == 2) {
          __asm__ volatile("int $2" ::: "memory");
          panic("NMI");
        }
      } else if (c[0] == 16)
        *rvp = (u64)kern_exec(c[1], c[2], c[1] == 12 ? cpu_id() : c[3], 0,
                              c[1] == 10 ? (char *)(ctx + 64) : 0, 256, c[1] == 7 ? &ctx[13] : 0);
      else if (c[0] == 17) {
        if (c[1] == 0) {
          (void)kdom_dir(10, 0, 0, 0, 0, 0);
          (void)kern_exec(14, 0, 0, 0, 0, 0, 0);
        } else if (c[1] == 9 || c[1] == 10)
          (void)kdev_dir(c[1] == 9 ? 11 : 15, 0, 0, 0, 0, 0, 0);
        else if (c[1] == 4) {
          p64(mbox, 24, c[2]);
          sched_start_aps((u32)c[2], lapic_khz);
        } else {
          u64 av[3] = {c[1] == 1 ? c[2] : a[4], c[1] == 1 ? 0 : a[5], c[1] == 1 ? 0 : a[6]};
          int pr = c[1] == 3 && a[7] < ST_ND ? (int)a[7] : -1;
          i64 d = c[1] == 3 && c[2] ? stage_spawn(a[0], a[1], -1, (u32)a[2], (u32)a[3], av, pr)
                                    : dom_spawn(img_bench, (u64)(img_bench_end - img_bench), -1,
                                                c[1] == 1 ? 0 : (u32)a[2],
                                                (u32)(c[1] == 1 ? c[3] : a[3]), av, pr);
          if (c[1] == 1) {
            if (d < 0 || (c[4] && d != (i64)c[4] - 1))
              panic("domain index");
          } else
            emit_fmt(5, doms, sizeof doms, &d, 8, 0, 0);
        }
      } else if (c[0] == 18) {
        u64 *cw =
            c[1] <= 2 ? dom_user_word((unsigned)c[2], U_CTRL + 8ull * (c[1] == 0 ? c[3] : 0)) : 0;
        if (c[1] <= 1 && !cw)
          panic("domain control page unmapped");
        if (c[1] <= 1)
          *rvp = __atomic_load_n(cw, __ATOMIC_ACQUIRE);
        else if (c[1] == 2) {
          if ((*rvp = (u64)(upt_map(dom_pt((unsigned)c[2]), PG, (i64)U_SHARED, (i64)shared_frame,
                                    0) == 0)))
            cw[0] = cw[1] = 0;
        } else if (c[1] == 3)
          *rvp = (u64)tlb_unmap(dom_pt((unsigned)c[2]), PG, (i64)U_SHARED);
        else if (c[1] == 4) {
          i64 sq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)c[2], (i64)U_SHARED);
          *rvp = (u64)(sq < 0 ? -1 : tlb_wait(mbox, MBOX_LEN, (i64)c[2], sq, 4000000000ll));
        } else if (c[1] == 5)
          *rvp = g64(dom_pt((unsigned)c[2]), ((U_SHARED >> 12) & 511) * 8);
        else if (c[1] == 6)
          *rvp = (u64)cap_check(caps_all + c[2] * CAPS_DOM, CAPS_DOM, objs, OBJS_LEN, CAP_SHARED,
                                AOS_R_USE);
        else if (c[1] == 7) {
          if (!shared_frame && !(shared_frame = frame_alloc(0xfd)))
            panic("shared frame");
          p64((u8 *)(uintptr_t)shared_frame, 0, 0x5a5a5a5a5a5a5a5aull);
        } else if (c[1] == 8)
          emit_fmt(17, sh_full, (i64)(ctx[7] * 8), sh_ipi, (i64)(ctx[7] * 8), ctx + 64, 56);
        else {
          sh_full[c[2]] = c[3];
          sh_ipi[c[2]] = c[4];
        }
      }
    } else if (act == 6)
      emit_fmt((i64)c[0], tp[smap[c[1]]], c[0] == 8 ? 0 : tl[smap[c[1]]], tp[smap[c[2]]] + c[3],
               c[4] ? (i64)c[4] : tl[smap[c[2]]], c[6] ? tp[smap[c[5]]] : 0, (size_t)c[6]);
  }
}

void stage1_par_run(void (*fn)(unsigned cpu, void *ctx), void *ctx) {
  __atomic_store_n(&g_s1_par_fn, fn, __ATOMIC_RELEASE);
  __atomic_store_n(&g_s1_par_ctx, ctx, __ATOMIC_RELEASE);
  (void)kern_exec(11, 0, 0, 0, 0, 0, 0);
  __atomic_store_n(&g_s1_par_fn, 0, __ATOMIC_RELEASE);
}
void kick_cpu(unsigned c) { (void)kern_exec(12, c, cpu_id(), 0, 0, 0, 0); }
void sched_start_aps(u32 mask, u64 count) { (void)kern_exec(13, mask, count, 0, 0, 0, 0); }
void resched_locked(u64 *f, unsigned c) { (void)kern_exec(4, c, 0, f, 0, 0, 0); }
void fault_resched_locked(u64 *f, unsigned c, u64 vec) { (void)kern_exec(5, c, vec, f, 0, 0, 0); }
int stop_if_idle_now(unsigned c) { return (int)kern_exec(6, c, 0, 0, 0, 0, 0); }
int sched_stop_aps(u32 mask) { return (int)kern_exec(8, mask, 0, 0, 0, 0, 0); }
void trap_dispatch(u64 *f) {
  check_entry_flags();
  (void)kern_exec(2, cpu_id(), 0, f, 0, 0, 0);
}
_Noreturn void ap_main(u64 apic) {
  (void)kern_exec(1, apic, 0, 0, 0, 0, 0);
  for (;;)
    __asm__ volatile("cli; hlt");
}
_Noreturn void kernel_main(void) {
  (void)kern_exec(0, 0, 0, 0, 0, 0, 0);
  for (;;)
    __asm__ volatile("cli; hlt");
}
