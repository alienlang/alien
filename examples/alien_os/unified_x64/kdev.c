/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block, network, GPU and input ABI locks.
 * MMIO sequences, IOAPIC pin gating, virtqueue dataplanes, reset, wait loops, GPU/Input and
 * lifecycle FSMs, plus kdev_kd and locks live in MIR-verified Typed Alien-S leaves and
 * Pure-Alien x64_kdev_emit.aln. */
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
_Static_assert(sizeof(struct kdev_priv) == 1464 && offsetof(struct kdev_priv, ks) == 0 &&
                   offsetof(struct kdev_state, inp_waiter_slot) == 160 &&
                   offsetof(struct kdev_priv, lines) == 280 && sizeof(struct irqline) == 24 &&
                   offsetof(struct irqline, owner) == 8 &&
                   offsetof(struct kdev_priv, inp_st) == 376 &&
                   offsetof(struct kdev_priv, inp_ring) == 440 &&
                   offsetof(struct kdev_state, dma_quarantined) == 96 &&
                   offsetof(struct kdev_state, blk_saw_needs_reset) == 100 &&
                   offsetof(struct kdev_state, blk_saw_cfg_irq) == 104 &&
                   G_DMA_BLKQ == 33554432ull && G_DMA_NETRX == 36978688ull && GSI_BLK == 16 &&
                   GSI_NET == 17 && GSI_GPU == 18 && GSI_INP == 19 && VEC_BLK == 80 &&
                   VEC_NET == 81 && VEC_GPU == 82 && VEC_INP == 83 &&
                   sizeof(struct cap_inp_event) == 32,
               "kdev_priv/DMA/IRQ/input ABI mismatch with x64_kdev_emit.aln & leaves");
