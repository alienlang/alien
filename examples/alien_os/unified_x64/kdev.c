/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block, network, GPU and input device trampoline.
 * MMIO sequences, IOAPIC pin gating, virtqueue dataplanes, reset, wait loops, GPU/Input and
 * lifecycle FSMs live in MIR-verified Typed Alien-S leaves (kernel_emit.aln +
 * capstone_kcore{,2,3,4,5,6}_leaves.aln). */
#include "capstone_ipc.h"
#include "kernel.h"

#define VBLK ((u8 *)(uintptr_t)G_VBLK_MMIO)
#define VNET ((u8 *)(uintptr_t)G_VNET_MMIO)
#define VGPU ((u8 *)(uintptr_t)G_VGPU_MMIO)
#define VINP ((u8 *)(uintptr_t)G_VINP_MMIO)
#define IOAPIC ((u8 *)(uintptr_t)G_IOAPIC)
#define BLKQ ((u8 *)(uintptr_t)G_DMA_BLKQ)
#define NETQ ((u8 *)(uintptr_t)G_DMA_NETQ)
#define GPUQ ((u8 *)(uintptr_t)G_DMA_GPUQ)
#define INPQ ((u8 *)(uintptr_t)G_DMA_INPQ)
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
                   offsetof(struct kdev_priv, inp_ring) == 440 && G_DMA_BLKQ == 33554432ull &&
                   G_DMA_NETRX == 36978688ull,
               "kdev_priv/DMA ABI mismatch with capstone_kcore{4,5}_leaves.aln");

static _Alignas(8) struct kdev_priv kd = {
    .ks = {.inp_waiter_slot = -1},
    .lines = {{GSI_BLK, VEC_BLK, -1, 0, 0},
              {GSI_NET, VEC_NET, -1, 1, 0},
              {GSI_GPU, VEC_GPU, -1, 0, 0},
              {GSI_INP, VEC_INP, -1, 0, 0}},
};
#define ks (kd.ks)
static volatile u32 dev_lock, io_lock, inp_lock;

i64 kdev_exec(u64 mode, u64 ctx[64], u8 *buf4k, unsigned d, u64 buf_va, u64 ms, u64 *srf_out) {
  static volatile u32 *const lks[5] = {&dev_lock, &frame_lock, &io_lock, &inp_lock, &sched_lock};
  static u8 cap32_tbl[CAP32_LEN];
  u8 *const mm[4] = {VBLK, VNET, VGPU, VINP}, *const qs[4] = {BLKQ, NETQ, GPUQ, INPQ};
  u8 *const auxp[8] = {
      (u8 *)(uintptr_t)G_DMA_GPU_CMD, IOAPIC, VBLK, VNET, VGPU, VINP, buf4k ? buf4k : (u8 *)ctx,
      (u8 *)(uintptr_t)G_DMA_INP_EVT};
  const i64 auxl[8] = {4096, 4096, VDEV_LEN, VDEV_LEN, VDEV_LEN, VDEV_LEN, buf4k ? 32 : 0, 16};
  u64 rf[4] = {0}, *c = ctx + 52;
  ctx[46] = ms;
  ctx[48] = mode;
  ctx[63] = tsc_khz;
  for (i64 act;;) {
    u64 sel = ctx[51] < 8u ? ctx[51] : 0u;
    if ((act = kc5_kdev_step((u8 *)&kd, sizeof kd, (u8 *)ctx, 64 * 8, auxp[sel], auxl[sel])) == 0) {
      if (srf_out)
        *srf_out = rf[0];
      return (i64)c[6];
    }
    if (act == 15)
      continue;
    if (act == 1) {
      if (c[1] == 2)
        __asm__ volatile("pushfq; popq %0; cli" : "=r"(rf[c[2]])::"memory");
      else if (c[1])
        rf[c[2]] = spin_lock_irqsave(lks[c[0]]);
      else
        spin_lock(lks[c[0]]);
    } else if (act == 2) {
      if (c[1] == 2) {
        if (rf[c[2]] & 0x200ull)
          __asm__ volatile("sti" ::: "memory");
      } else if (c[1])
        spin_unlock_irqrestore(lks[c[0]], rf[c[2]]);
      else
        spin_unlock(lks[c[0]]);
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
      if (c[0] <= 2) {
        ks.io_cmd |= (c[0] + 1ull) << 56;
        c[6] = (u64)kc6_tri_call((u8 *)&kd, sizeof kd, qs[c[0]], c[0] == 1 ? 2048 : VQ_LEN,
                                 mm[c[0]], VDEV_LEN);
      } else if (c[0] == 3)
        c[6] = (u64)kc6_tri_call((u8 *)&kd, sizeof kd, mm[c[1]], VDEV_LEN, qs[c[1]],
                                 c[1] == 1 ? 2048 : VQ_LEN);
      else if (c[0] == 4 || c[0] == 8) {
        u64 w[3] = {c[0] == 4 ? c[1] : 6, c[0] == 4 && c[1] ? G_DMA_INP_EVT : 0,
                    c[0] == 4 ? 118 : 109};
        c[6] = (u64)kc6_leaf_call(c[0] == 4 ? INPQ : LAPIC, c[0] == 4 ? VQ_LEN : LAPIC_LEN,
                                  c[0] == 4 ? VINP : (u8 *)percpu,
                                  c[0] == 4 ? VDEV_LEN : sizeof percpu, (u8 *)w, sizeof w);
      } else if (c[0] == 5) {
        u8 *const pa[4] = {VBLK, VNET, (u8 *)(uintptr_t)G_DMA_GPU_FB, cap32_tbl};
        u8 *const pb[4] = {BLKQ, NETQ, (u8 *)(uintptr_t)G_DMA_GPU_OVL, objs};
        const i64 la[4] = {VDEV_LEN, VDEV_LEN, (i64)VGPU_W * VGPU_H * 4, (i64)sizeof cap32_tbl};
        const i64 lb[4] = {VQ_LEN, 2048, (i64)VGPU_W * VGPU_OVL_H * 4, OBJS_LEN};
        i64 r = kc6_leaf_call(pa[c[1]], la[c[1]], pb[c[1]], lb[c[1]],
                              (u8 *)(c[1] == 3 ? (ctx + 16) : (ctx + 35)), c[1] == 3 ? 31 * 8 : 40);
        c[6] = c[1] == 1 ? (r == 0) : (u64)r;
      } else if (c[0] == 6)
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
        c[6] = (u64)netbroker_nic_is_live_locked(c[1]);
      else if (c[0] == 4)
        netbroker_on_irq();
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
  u64 ctx[64] = {0, 0, 0, 0, x0, x1};
  ctx[56] = a0;
  ctx[57] = a1;
  return kdev_exec(mode, ctx, buf, 0, 0, 0, srf);
}
static i64 blk_xfer(u64 s, u64 b, u8 *buf, int wr, int ai, u64 ms, int cap) {
  u64 ctx[64] = {0, 0, 0, 0, 0, 0, 0, s, b, buf != 0, (u64)wr, (u64)ai, ms, (u64)cap};
  return kdev_exec(0, ctx, buf, 0, 0, 0, 0);
}
i64 blk_kernel_read(u64 s, u64 b) { return blk_xfer(s, b, 0, 0, 0, 0, 0); }
i64 blk_kernel_read_timeout(u64 s, u64 b, u64 ms) { return blk_xfer(s, b, 0, 0, 0, ms, 1); }
i64 blk_kernel_rw4k_timeout(u64 s, u8 *buf, int wr, u64 ms) {
  return blk_xfer(s, 4096, buf, wr, 1, ms, 1);
}
i64 irq_take(unsigned w, unsigned d) { return kdev_dir(9, 6u | (w << 8), d, 3, 0, 0, 0); }
int capstone_gpu_boot_init(void) {
  u64 ctx[64] = {1};
  return (int)kdev_exec(1, ctx, 0, 0, 0, 500, 0);
}
i64 capstone_gpu_commit_user(unsigned d, u32 b, u32 rx, u32 ry, u32 rw, u32 rh, u64 va, u64 ms) {
  u64 ctx[64] = {2, 0, 0, 0, 0, 0, 0, b, rx, ry, rw, rh};
  return kdev_exec(1, ctx, 0, d, va, ms, 0);
}
i64 capstone_gpu_emergency_takeover(u64 ms) {
  u64 ctx[64] = {3, 0, 0, 0, 0, 0, 0, 0, ms};
  return kdev_exec(1, ctx, 0, 0, 0, ms, 0);
}
int capstone_display_quarantined(void) { return (int)kdev_dir(12, 0, 0, 0, 0, 0, 0); }
i64 capstone_blk_reset_sync(u64 ms) {
  u64 ctx[64] = {1};
  return kdev_exec(0, ctx, 0, 0, 0, ms, 0);
}
i64 capstone_net_reset_sync(u64 ms) {
  u64 ctx[64] = {1, 0, 0, 0, 0, 0, 0, 1};
  return kdev_exec(0, ctx, 0, 0, 0, ms, 0);
}
i64 capstone_blk_init(u64 gen) { return kdev_dir(3, gen, 0, 0, 0, 0, 0); }
i64 capstone_blk_io(unsigned d, u64 gen, u64 op, u64 sec, u64 phys, u64 rtok) {
  u64 ctx[64] = {3, 0, 0, 0, 0, 0, 0, d, gen, op, sec, phys, rtok};
  return kdev_exec(0, ctx, 0, 0, 0, 0, 0);
}
i64 capstone_blk_irq_gate(unsigned w, unsigned d, u64 gen, int ack) {
  return kdev_dir(4, w ? 2u : 0u, d, gen, (u64)ack, 0, 0);
}
i64 capstone_net_irq_gate(unsigned d, u64 gen, int ack) {
  return kdev_dir(4, 1, d, gen, (u64)ack, 0, 0);
}
int capstone_blk_idle_locked(u64 gen) { return (int)kdev_dir(13, gen, 0, 0, 0, 0, 0); }
void capstone_blk_close_locked(u64 gen) { (void)kdev_dir(9, 9u, gen, 0, 0, 0, 0); }
void capstone_blk_quarantine_latch_locked(void) { (void)kdev_dir(9, 10u, 0, 0, 0, 0, 0); }
int capstone_dma_quarantined(void) {
  return (int)__atomic_load_n(&ks.dma_quarantined, __ATOMIC_ACQUIRE);
}
int capstone_blk_saw_needs_reset(void) {
  return (int)__atomic_load_n(&ks.blk_saw_needs_reset, __ATOMIC_ACQUIRE);
}
int capstone_blk_saw_cfg_irq(void) {
  return (int)__atomic_load_n(&ks.blk_saw_cfg_irq, __ATOMIC_ACQUIRE);
}
void capstone_blk_clear_owner(unsigned d) { (void)kdev_dir(9, 4u, d, 2, 0, 0, 0); }
void capstone_net_clear_owner(unsigned d) { (void)kdev_dir(9, 4u | (1u << 8), d, 2, 0, 0, 0); }
void capstone_net_mask_pin(int masked) { (void)kdev_dir(9, 1u << 8, (u64)(i64)masked, 0, 0, 0, 0); }
int capstone_net_reinit_queues(void) { return (int)kdev_dir(8, 0, 0, 0, 0, 0, 0); }
void capstone_inp_boot_init(void) { (void)kdev_dir(5, 0, 0, 0, 0, 0, 0); }
int capstone_inp_try_pop(void *out32) { return (int)kdev_dir(10, 2u, 0, 0, 0, (u8 *)out32, 0); }
int capstone_inp_arm_wait(unsigned d, void *out32, u64 *srf_out) {
  return (int)kdev_dir(6, d, 0, 0, 0, (u8 *)out32, srf_out);
}
void capstone_inp_clear_waiter(unsigned d) { (void)kdev_dir(7, d, 0, 0, 0, 0, 0); }
#ifdef CAPSTONE_W1_TESTS
void capstone_inp_test_inject_overflow(void) { (void)kdev_dir(10, 5u, 1, 0, 0, 0, 0); }
#endif
