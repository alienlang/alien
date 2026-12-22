/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block, network, GPU and input state and ABI locks.
 * MMIO sequences, IOAPIC pin gating, virtqueue dataplanes, reset, wait loops, GPU/Input and
 * lifecycle FSMs live in MIR-verified Typed Alien-S leaves (kernel_emit.aln +
 * capstone_kcore{,2,3,4,5,6,7}_leaves.aln) driven by Pure-Alien x64_kdev_emit.aln. */
#include "capstone_ipc.h"
#include "kernel.h"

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

_Alignas(8) struct kdev_priv kdev_kd = {
    .ks = {.inp_waiter_slot = -1},
    .lines = {{GSI_BLK, VEC_BLK, -1, 0, 0},
              {GSI_NET, VEC_NET, -1, 1, 0},
              {GSI_GPU, VEC_GPU, -1, 0, 0},
              {GSI_INP, VEC_INP, -1, 0, 0}},
};
volatile u32 kdev_dev_lock, kdev_io_lock, kdev_inp_lock;
