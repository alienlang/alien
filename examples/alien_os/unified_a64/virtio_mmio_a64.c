/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 HAL leaf
 * boundary and ABI locks (a64_vio_run, a64_virtio_mmio_ptr, and BSS state live in Pure-Alien
 * a64_kcore{,2}_spec.aln + --strict-unpriv Typed Alien-S leaves). */
#include "unified_a64.h"

typedef struct {
  uint64_t sub_io[8], op, res, arg[5], fsm, is_host, saved[23];
} a64_vio_io_t;

_Static_assert(sizeof(a64_virtio_slot_t) == 48U && offsetof(a64_virtio_slot_t, mmio_base) == 0U &&
                   offsetof(a64_virtio_slot_t, intid) == 8U &&
                   offsetof(a64_virtio_slot_t, owner_slot) == 16U &&
                   offsetof(a64_virtio_slot_t, dma_quarantined) == 20U &&
                   offsetof(a64_virtio_slot_t, owner_gen) == 24U && sizeof(a64_blk_cand_t) == 16U &&
                   offsetof(a64_blk_cand_t, bound) == 12U && sizeof(a64_kblk_ring_t) == 24U &&
                   offsetof(a64_kblk_ring_t, kernel_dma_pa) == 16U &&
                   sizeof(a64_vio_state_t) == 4376U &&
                   offsetof(a64_vio_state_t, sys_blk_bounce) == 0U &&
                   offsetof(a64_vio_state_t, vslots) == 4096U &&
                   offsetof(a64_vio_state_t, kblk_rings) == 4240U &&
                   offsetof(a64_vio_state_t, blk_cands) == 4312U && A64_OWNER_KERNEL == -1 &&
                   A64_OWNER_NONE == -2 && sizeof(a64_vio_io_t) == 320U &&
                   offsetof(a64_vio_io_t, op) == 64U && offsetof(a64_vio_io_t, arg) == 80U &&
                   offsetof(a64_vio_io_t, fsm) == 120U && offsetof(a64_vio_io_t, saved) == 136U &&
                   A64_VIRTIO_SCAN_MAX * A64_VIRTIO_STRIDE == 16384U,
               "VirtIO state/slot/cand/ring/io layouts must match a64_os_virtio{,2}_leaves.aln");

int64_t a64_vio_hal_act(int64_t act, uint8_t *mmio, const uint64_t *arg) {
  if (act == 1LL)
    return hal_a64_virtio_probe_slot(mmio, A64_VIRTIO_STRIDE);
  if (act == 2LL)
    return hal_a64_virtio_role_classify((int64_t)arg[0]);
  if (act == 3LL)
    return hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
  return hal_a64_virtio_io_admit((int64_t)arg[0], (int64_t)arg[1], (int64_t)arg[2], (int64_t)arg[3],
                                 (int64_t)arg[4]);
}
