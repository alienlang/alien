/* AlienOS unified x86-64 kernel: Ring-3 domains. Frame pools, per-domain CR3 address spaces with
 * W^X user PTEs, static ELF64 loader, capability tables, moved-page IPC and Layer-0 SYSCALL
 * trampoline around MIR-verified Typed Alien-S leaves (kernel_emit.aln +
 * capstone_kcore{,2,3,4,5,6}_leaves.aln). */
#include "kernel.h"

struct dom doms[ST_ND];
u8 objs[OBJS_LEN] __attribute__((aligned(64))),
    caps_all[ST_ND * CAPS_DOM] __attribute__((aligned(64)));
static u8 frame_meta[2 * (G_POOL_FRAMES / 8)], dma_meta[2 * (G_DMA_USER_FRAMES / 8)];
u8 frame_owner[G_POOL_FRAMES], dma_owner[G_DMA_USER_FRAMES];
volatile u32 frame_lock;

static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
u8 *dom_pt(unsigned d) { return pa_ptr(doms[d].pt); }
static inline u64 read_cr2(void) {
  u64 v;
  __asm__ volatile("mov %%cr2, %0" : "=r"(v));
  return v;
}

_Static_assert(
    U_LO == 0x40000000ull && G_POOL == 0x1000000ull && G_DMA_USER == 0x2044000ull &&
        sizeof(struct dom) == 1256 && offsetof(struct dom, pml4) == 0 &&
        offsetof(struct dom, cr3) == 32 && offsetof(struct dom, used) == 72 &&
        offsetof(struct dom, move_slots) == 108 && offsetof(struct dom, pages) == 152 &&
        offsetof(struct dom, dom_id) == 368 && offsetof(struct dom, svc_ready) == 392 &&
        offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, ring32) == 456 &&
        offsetof(struct dom, move_pa) == 984 && offsetof(struct dom, move_slot_state) == 1112 &&
        offsetof(struct dom, move_slot_owner_gen) == 1128 && offsetof(struct percpu, cr3) == 40,
    "ELF/pool/struct dom/percpu ABI mismatch with capstone_kcore{,2,3,4,5,6}_leaves.aln");

static i64 pool_call(int is_dma, unsigned op, unsigned arg, u64 pa) {
  u64 w[3] = {op | ((unsigned)is_dma << 4) | (arg << 8), pa, 121};
  return kc6_leaf_call(is_dma ? dma_meta : frame_meta,
                       is_dma ? (i64)sizeof dma_meta : (i64)sizeof frame_meta,
                       is_dma ? dma_owner : frame_owner,
                       is_dma ? (i64)sizeof dma_owner : (i64)sizeof frame_owner, (u8 *)w, sizeof w);
}
u64 kpool_op(int is_dma, int is_free, u8 own, u64 pa, int fl) {
  if (is_free) {
    if (!is_dma && (pa < G_POOL || pa >= G_POOL + (u64)G_POOL_FRAMES * PG))
      panic("frame_free outside the pool");
    if (fl)
      memset(pa_ptr(pa), 0, PG);
  }
  u64 rf = fl ? spin_lock_irqsave(&frame_lock) : 0,
      res = (u64)pool_call(is_dma, (unsigned)is_free, own, pa);
  if (fl)
    spin_unlock_irqrestore(&frame_lock, rf);
  if (is_free) {
    if (!is_dma && (i64)res != 0)
      panic((i64)res == -1 ? "frame_free outside the pool" : "phys_free_frame");
    return 0;
  }
  u64 out = res & ~(1ull << 63);
  if (out && fl == 2 && (res >> 63))
    memset(pa_ptr(out), 0, PG);
  return out;
}

static inline u8 *kdom_bp(u8 *const *base, u64 b, u64 off) {
  return b == 11 ? pa_ptr(off) : (b == 0 ? 0 : base[b] + off);
}

static i64 kdom_run(u64 fid, u64 dm, const u64 init[20], u64 p62, u64 p63, u64 p66, u64 p67,
                    u64 p68, u64 p69, u64 *f) {
  static volatile u32 *const locks[3] = {&sched_lock, &frame_lock, &print_lock};
  static u64 g_dom_vm[MAX_CPUS][4][340];
  static volatile u32 g_dom_sp[MAX_CPUS];
  unsigned c = cpu_id();
  u32 sp = __atomic_fetch_add(&g_dom_sp[c], 1, __ATOMIC_ACQ_REL);
  u64 *vm = g_dom_vm[c][sp & 3u];
  memset(vm, 0, 340 * 8);
  if (init)
    memcpy(vm, init, 20 * 8);
  vm[0] = fid;
  vm[62] = p62;
  vm[63] = p63;
  vm[64] = dm;
  vm[66] = p66;
  vm[67] = p67;
  vm[68] = p68;
  vm[69] = p69;
  vm[321] = pcid_on;
  u8 *const base[11] = {0,         (u8 *)doms,   st,   caps_all, objs,    frame_owner,
                        dma_owner, (u8 *)percpu, mbox, (u8 *)f,  (u8 *)vm};
  u64 lrf[8] = {0};
  for (i64 act;
       (act = kc7_dom_step((u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)vm, 340 * 8)) != 0;) {
    if (act == 15)
      continue;
    u64 a0 = vm[4], a1 = vm[5], a2 = vm[6], a3 = vm[7], a4 = vm[8], a5 = vm[9];
    if (act == 1 || act == 2) {
      if (a1)
        act == 1 ? (void)(lrf[a2] = spin_lock_irqsave(locks[a0]))
                 : spin_unlock_irqrestore(locks[a0], lrf[a2]);
      else
        act == 1 ? spin_lock(locks[a0]) : spin_unlock(locks[a0]);
    } else if (act == 3) {
      u8 *pc = (u8 *)vm + a3;
      vm[3] =
          (u64)(a0 == 0   ? kc6_leaf_call(kdom_bp(base, vm[322], vm[323]), (i64)vm[324],
                                          kdom_bp(base, vm[325], vm[326]), (i64)vm[327], pc, (i64)a4)
                : a0 == 4 ? pool_call((unsigned)g64(pc, 0), (unsigned)g64(pc, 8),
                                      (unsigned)g64(pc, 16), g64(pc, 24))
                          : -22);
    } else if (act == 4) {
      if (a0 <= 3)
        vm[3] = kpool_op((int)(a0 >> 1), (int)(a0 & 1), (u8)(a0 == 2 ? a1 + 1 : a1), a1,
                         (a0 & 1) ? 1 : 2);
      else if (a0 == 4)
        vm[3] = (u64)upt_map(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3, (i64)a4);
      else if (a0 == 5)
        vm[3] = (u64)upt_lookup(dom_pt((unsigned)a1), PG, (i64)a2, (i64)a3);
      else if (a0 == 6) {
        struct dom *dm0 = &doms[a1];
        u64 w[5] = {dm0->pdpt, dm0->pd, dm0->pt, kernel_pdpt[0], kernel_pdpt[3]};
        memcpy(pa_ptr(dm0->pml4), w, sizeof w);
        (void)kc6_leaf_call(pa_ptr(dm0->pml4), PG, pa_ptr(dm0->pdpt), PG, pa_ptr(dm0->pd), PG);
      } else if (a0 == 7)
        invlpg(a1);
      else
        vm[3] = (u64)dom_map_fresh((unsigned)a1, a2, (i64)a3);
    } else if (act == 5) {
      if (a0 == 0)
        sched_wake(st, ST_LEN, (unsigned)a1);
      else if (a0 == 1) {
        if (obj_get_epoch(objs, OBJS_LEN, (i64)a1) > 0)
          obj_revoke_all(objs, OBJS_LEN, (i64)a1);
      } else if (a0 == 2)
        kick_cpu((unsigned)a1);
      else if (a0 == 4)
        fpu_scrub((unsigned)a1);
      else if (a0 == 5)
        vm[3] = clock_ns();
      else if (a0 == 7)
        uart_write((const char *)vm + a1, a2);
      else if (a0 == 8) {
        static const char *const errs[4] = {"ipc ring", "domain object retired",
                                            "SYSCALL without a current domain",
                                            "kernel object table"};
        panic(errs[a1 & 3u]);
      } else if (a0 == 9)
        vm[3] = (u64)dom_copy_from_user((unsigned)a1, (u8 *)vm + a2, a3, a4);
      else if (a0 == 12) {
        u64 dx[64] = {4, 0, 0, 0, 0, 0, 0, a1, 2000ull * tsc_khz};
        (void)kdev_exec(0, dx, 0, 0, 0, 0, 0);
      } else if (a0 == 13)
        memset(caps_all + a1 * CAPS_DOM, 0, CAPS_DOM);
    } else if (act == 6) {
      if (a0 == 1)
        vm[3] = (u64)kdev_dir(9, a1, a2, a3, 0, 0, 0);
      else if (a0 == 3) {
        u64 dx[64] = {2, 0, 0, 0, 0, 0, 0, a1, a2, a3, a4, a5};
        vm[3] = (u64)kdev_exec(0, dx, 0, 0, 0, 0, 0);
      } else if (a0 == 4 || a0 == 5) {
        u64 av[3] = {f[F_R8], a1, 0};
        vm[3] = (u64)(a0 == 4 ? dom_spawn(img_bench, (u64)(img_bench_end - img_bench), (int)a1,
                                          (u32)a3 & 0xff, 0, av, -1)
                              : stage_spawn(a2, a3, (int)a1, (u32)a4 & 0xff, 0, av, -1));
      } else if (a0 == 7)
        memcpy(a1 ? (u8 *)f : ((u8 *)vm + a2), a1 ? ((u8 *)vm + a2) : (u8 *)f, CTX_BYTES);
      else if (a0 == 13) {
        if (a2 == 0)
          f[F_RIP] -= 2;
        if (a2 <= 1)
          resched_locked(f, (unsigned)a1);
        else
          fault_resched_locked(f, (unsigned)a1, a3);
        spin_unlock(&sched_lock);
        stop_if_idle_now((unsigned)a1);
      } else if (a0 == 14)
        f[F_RAX] = a1;
      else if (a0 == 15)
        ++percpu[a1].sysret_slow;
      else if (a0 == 19)
        vm[3] = (u64)elf_hdr_check((const u8 *)(uintptr_t)vm[62], (i64)vm[63]);
      else if (a0 == 23) {
        u8 *ub = (u8 *)(uintptr_t)vm[69];
        memcpy(a1 ? pa_ptr(a2) : (ub + a3), a1 ? (ub + a3) : pa_ptr(a2), a4);
      } else if (a0 == 26)
        capstone_cut1_fault(f, (unsigned)a1, 13);
      else if (a0 == 27)
        vm[3] = (u64)capstone_syscall_dispatch((unsigned)a1, (unsigned)a2, f);
    }
  }
  i64 res = (i64)vm[3];
  __atomic_fetch_sub(&g_dom_sp[c], 1, __ATOMIC_ACQ_REL);
  return res;
}

i64 kdom_dir(u64 dm, u64 d, u64 p0, u64 p1, u64 p2, u64 p3) {
  u64 init[20] = {0, 0, d};
  return kdom_run(0, dm, init, p0, p1, p0, p1, p2, p3, 0);
}
i64 dom_elf_plan(const u8 *img, u64 n, u64 *nload) {
  u64 used[4], op = 117;
  i64 nl = kc6_leaf_call((u8 *)img, (i64)n, (u8 *)used, sizeof used, (u8 *)&op, 8);
  if (nl < 0)
    return nl;
  *nload = (u64)nl;
  return 0;
}
i64 dom_spawn(const u8 *img, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3],
              int peer) {
  u64 init[20] = {0}, hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
  u64 a[10] = {(u64)(i64)parent,
               capmask,
               aff,
               arg[0],
               arg[1],
               arg[2],
               (u64)(i64)peer,
               (1u << ncpu) - 1u,
               hw,
               len >= 64 ? g64(img, 24) : 0};
  memcpy(init + 10, a, sizeof a);
  return kdom_run(0, 5, init, (u64)(uintptr_t)img, len, 0, 0, 0, 0, 0);
}
i64 stage_spawn(u64 sector, u64 len, int parent, u32 capmask, u32 aff, const u64 arg[3], int peer) {
  static volatile u32 stage_busy;
  if (len < 64 || len > G_DMA_STAGE_LEN)
    return -15;
  if (__atomic_exchange_n(&stage_busy, 1, __ATOMIC_ACQUIRE))
    return -19;
  i64 rc = blk_kernel_read(sector, (len + 511) & ~511ull) == 0
               ? dom_spawn(pa_ptr(G_DMA_STAGE), len, parent, capmask, aff, arg, peer)
               : -16;
  __atomic_store_n(&stage_busy, 0, __ATOMIC_RELEASE);
  return rc;
}
u64 *dom_user_word(unsigned d, u64 va) {
  i64 pa = upt_lookup(dom_pt(d), PG, (i64)(va & ~(PG - 1)), 0);
  return pa < 0 ? 0 : (u64 *)(uintptr_t)((u64)pa + (va & (PG - 1) & ~7ull));
}
void domain_fault(u64 *f, u64 vec) {
  unsigned c = cpu_id();
  if (capstone_mode) {
    capstone_cut1_fault(f, c, vec);
    return;
  }
  u64 init[20] = {[10] = c, [11] = vec, [12] = read_cr2(), [13] = f[F_RIP]};
  (void)kdom_run(514u, 0, init, 0, 0, 0, 0, 0, 0, f);
}
int syscall_dispatch(u64 *f) {
  check_entry_flags();
  u64 init[20] = {[10] = cpu_id(), [11] = f[F_RAX], [12] = f[F_RDI], [13] = f[F_RSI],
                  [14] = f[F_RDX], [15] = f[F_R10], [16] = f[F_R8],  [17] = ncpu};
  return (int)kdom_run(0, 6, init, 0, 0, capstone_mode, 0, 0, 0, f);
}
