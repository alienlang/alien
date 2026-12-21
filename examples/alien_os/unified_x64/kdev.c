/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block, network, GPU and input device trampoline.
 * MMIO sequences, IOAPIC pin gating, virtqueue dataplanes, reset, wait loops, GPU/Input and
 * lifecycle FSMs live in MIR-verified Typed Alien-S leaves (kernel_emit.aln +
 * capstone_kcore{,2,3,4,5,6}_leaves.aln). */
#include "capstone_ipc.h"
#include "kernel.h"

#define VBLK ((u8 *)(uintptr_t)G_VBLK_MMIO)
#define BLKQ ((u8 *)(uintptr_t)G_DMA_BLKQ)
#define VDEV_LEN ((i64)G_VDEV_MMIO_SIZE)

struct irqline {
  u32 pin, vec;
  volatile int owner, masked;
  volatile u64 pending;
};
struct kdev_state {
  u64 blk_closed_gen, blk_owner_gen, blk_cur_tok, blk_cur_resv, blk_cur_op, rx_user_pa, rx_user_len;
  i64 blk_busy, rx_busy, tx_busy;
  u32 blk_up, net_up, gpu_up, inp_up, dma_quarantined, blk_saw_needs_reset, blk_saw_cfg_irq, res;
  volatile u64 gpu_busy_flag, display_quarantined, blk_kdone, gpu_kdone, inp_kdone, blk_kcpu;
  i64 inp_waiter_slot;
  u64 inp_cap_armed, irq_count[4], irq_spurious, io_cmd, io_a0, io_a1, io_a2, gpu_io[4];
};
struct inp_mev {
  u32 op, head, tail, res;
  u64 seq, overflow;
  u8 ev[32];
};
struct kdev_priv {
  struct kdev_state ks;
  struct irqline lines[4];
  struct inp_mev inp_st;
  struct cap_inp_event inp_ring[32];
};
_Static_assert(sizeof(struct kdev_priv) == 1464 && offsetof(struct kdev_priv, lines) == 280 &&
                   offsetof(struct kdev_priv, inp_st) == 376 &&
                   offsetof(struct kdev_priv, inp_ring) == 440 &&
                   offsetof(struct kdev_state, dma_quarantined) == 96 &&
                   offsetof(struct kdev_state, blk_saw_needs_reset) == 100 &&
                   offsetof(struct kdev_state, blk_saw_cfg_irq) == 104 &&
                   G_DMA_BLKQ == 33554432ull && G_DMA_NETRX == 36978688ull,
               "kdev_priv/DMA ABI mismatch with capstone_kcore{4,5,7}_leaves.aln");

static _Alignas(8) struct kdev_priv kd = {
    .ks = {.inp_waiter_slot = -1},
    .lines = {{GSI_BLK, VEC_BLK, -1, 0, 0},
              {GSI_NET, VEC_NET, -1, 1, 0},
              {GSI_GPU, VEC_GPU, -1, 0, 0},
              {GSI_INP, VEC_INP, -1, 0, 0}},
};
#define ks (kd.ks)
static volatile u32 dev_lock, io_lock, inp_lock;

static inline u8 *kd_bp(u8 *const *base, u64 b, u64 off) {
  return b == 6 ? (u8 *)(uintptr_t)off : (base[b] + off);
}

i64 kdev_exec(u64 mode, u64 ctx_in[64], u8 *buf4k, unsigned d, u64 buf_va, u64 ms, u64 *srf_out) {
  static volatile u32 *const lks[5] = {&dev_lock, &frame_lock, &io_lock, &inp_lock, &sched_lock};
  static u8 cap32_tbl[CAP32_LEN];
  u64 ctx[82] = {[64] = 6, [65] = G_DMA_GPU_CMD, [66] = 4096}, rf[4] = {0}, *c = ctx + 52;
  memcpy(ctx, ctx_in, 64 * 8);
  u8 *const base[6] = {(u8 *)&kd, (u8 *)ctx, buf4k ? buf4k : (u8 *)ctx,
                       cap32_tbl, objs,      (u8 *)percpu};
  ctx[46] = ms;
  ctx[48] = mode;
  ctx[63] = tsc_khz;
  for (i64 act;;) {
    i64 auxl = (ctx[64] == 2 && !buf4k) ? 0 : (i64)ctx[66];
    if ((act = kc7_kdev_step((u8 *)&kd, sizeof kd, (u8 *)ctx, sizeof ctx,
                             kd_bp(base, ctx[64], ctx[65]), auxl)) == 0) {
      if (srf_out)
        *srf_out = rf[0];
      return (i64)c[6];
    }
    if (act == 15)
      continue;
    if (act == 1 || act == 2) {
      if (c[1] == 2) {
        if (act == 1)
          __asm__ volatile("pushfq; popq %0; cli" : "=r"(rf[c[2]])::"memory");
        else if (rf[c[2]] & 0x200ull)
          __asm__ volatile("sti" ::: "memory");
      } else if (c[1])
        act == 1 ? (void)(rf[c[2]] = spin_lock_irqsave(lks[c[0]]))
                 : spin_unlock_irqrestore(lks[c[0]], rf[c[2]]);
      else
        act == 1 ? spin_lock(lks[c[0]]) : spin_unlock(lks[c[0]]);
    } else if (act == 3) {
      if (c[0] == 0)
        c[6] = rdtsc();
      else if (c[0] == 1)
        c[6] = clock_ns();
      else if (c[0] == 2)
        __asm__ volatile("pause" ::: "memory");
      else if (c[0] == 3)
        (void)kern_exec(17, c[1], 0, 0, 0, 0, 0);
      else if (c[0] == 4)
        __asm__ volatile("sti; pause; cli" ::: "memory");
      else if (c[0] == 5)
        __asm__ volatile("sti; hlt; cli" ::: "memory");
      else
        c[6] = cpu_id();
    } else if (act == 4) {
      if (c[0] == 0)
        memcpy(c[1] ? (void *)(uintptr_t)G_DMA_STAGE : buf4k,
               c[1] ? buf4k : (const void *)(uintptr_t)G_DMA_STAGE, 4096);
      else if (c[0] == 1)
        memcpy((void *)(uintptr_t)c[1], (const void *)(uintptr_t)c[2], c[3]);
      else if (c[0] == 2)
        c[6] = (u64)dom_copy_from_user(d, (u8 *)(uintptr_t)c[1], buf_va + c[2], c[3]);
      else if (c[1] == 1) {
        memset((void *)(uintptr_t)G_DMA_GPU_FB, 0, (size_t)VGPU_W * VGPU_H * 4);
        memset((void *)(uintptr_t)G_DMA_GPU_OVL, 0, (size_t)VGPU_W * VGPU_OVL_H * 4);
      } else
        memset((void *)(uintptr_t)G_DMA_INP_EVT, 0, 16);
    } else if (act == 5) {
      if (ctx[67] <= 1) {
        u8 *pa = kd_bp(base, ctx[69], ctx[70]), *pb = kd_bp(base, ctx[72], ctx[73]),
           *pc = kd_bp(base, ctx[75], ctx[76]);
        c[6] = (u64)(ctx[67] ? kc6_leaf_call(pa, (i64)ctx[71], pb, (i64)ctx[74], pc, (i64)ctx[77])
                             : kc6_tri_call(pa, (i64)ctx[71], pb, (i64)ctx[74], pc, (i64)ctx[77]));
      } else if (ctx[67] == 2)
        c[6] = (u64)blk_done(BLKQ, VQ_LEN);
      else
        (void)vdev_reset(VBLK, VDEV_LEN);
    } else if (act == 6) {
      if (c[0] == 0)
        capstone_afs_dev_complete_locked(ctx[32], ctx[33], c[3], c[4], (int)c[1], (int)c[2]);
      else if (c[0] == 1) {
        int rl = 0;
        c[6] = (u64)capstone_afs_dev_submit_locked(c[1], c[2], c[3], c[4], &ctx[32], &ctx[33], &rl);
        ctx[34] = (u64)rl;
      } else if (c[0] == 2)
        capstone_afs_resv_authority_lost_framelocked();
      else if (c[0] == 3)
        c[6] = (u64)netbroker_ctl(1, c[1], 0, 0);
      else if (c[0] == 4)
        (void)netbroker_ctl(7, 0, 0, 0);
      else if (c[0] == 5)
        kick_cpu((unsigned)c[1]);
      else if (c[0] == 6)
        (void)kdom_dir(7, c[1], c[2], 0, 0, 0);
      else if (c[0] == 7)
        capstone_inp_wake_slot((unsigned)c[1]);
      else if (c[0] == 8) {
        if (kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, c[2] ? 8 : 7, (i64)c[1]) ==
                1 &&
            c[2])
          sched_set(st, ST_LEN, (i64)c[1], DS_BLOCKED);
      } else if (c[0] == 9) {
        if (c[1] == 0)
          emit_fmt(0, percpu, sizeof percpu, ctx, 56, 0, 0);
        else
          emit_fmt(2, ctx + 16, 240, (void *)(uintptr_t)G_DMA_INP_EVT, 16, 0, 0);
      } else if (c[0] == 10)
        print("gpuinput result=fail reason=devices-down\n");
      else
        panic(c[1] ? "ioapic_route" : "block request never completed");
    }
  }
}

i64 kdev_dir(u64 mode, u64 a0, u64 a1, u64 x0, u64 x1, u8 *buf, u64 *srf) {
  if (mode >= 16) {
    u64 ctx[64] = {a0, 0, 0, 0, 0, 0, 0, a1, x1};
    return kdev_exec(mode - 16, ctx, 0, 0, 0, x0, 0);
  }
  u64 ctx[64] = {0, 0, 0, 0, x0, x1};
  ctx[56] = a0;
  ctx[57] = a1;
  return kdev_exec(mode, ctx, buf, 0, 0, 0, srf);
}
i64 blk_xfer(u64 s, u64 b, u8 *buf, int wr, int ai, u64 ms, int cap) {
  u64 ctx[64] = {0, 0, 0, 0, 0, 0, 0, s, b, buf != 0, (u64)wr, (u64)ai, ms, (u64)cap};
  return kdev_exec(0, ctx, buf, 0, 0, 0, 0);
}
i64 capstone_gpu_commit_user(unsigned d, u32 b, u32 rx, u32 ry, u32 rw, u32 rh, u64 va, u64 ms) {
  u64 ctx[64] = {2, 0, 0, 0, 0, 0, 0, b, rx, ry, rw, rh};
  return kdev_exec(1, ctx, 0, d, va, ms, 0);
}
i64 capstone_blk_io(unsigned d, u64 gen, u64 op, u64 sec, u64 phys, u64 rtok) {
  u64 ctx[64] = {3, 0, 0, 0, 0, 0, 0, d, gen, op, sec, phys, rtok};
  return kdev_exec(0, ctx, 0, 0, 0, 0, 0);
}
