/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 HAL leaf
 * boundary and ABI locks (a64_vio_run orchestration lives in Pure-Alien a64_kcore_spec.aln +
 * --strict-unpriv Typed Alien-S leaves a64_hal + a64_os_virtio{,2}). */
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
                   offsetof(a64_vio_io_t, fsm) == 120U && offsetof(a64_vio_io_t, saved) == 136U,
               "VirtIO state/slot/cand/ring/io layouts must match a64_os_virtio{,2}_leaves.aln");

a64_vio_state_t g_vio __attribute__((aligned(4096)));
#ifdef A64_HOST_TEST
uint8_t g_host_mmio_slots[A64_VIRTIO_SCAN_MAX][A64_VIRTIO_STRIDE];
_Static_assert(sizeof(g_host_mmio_slots) == 16384U && sizeof(g_vio.vslots) == 144U &&
                   sizeof(g_vio.kblk_rings) == 72U && sizeof(g_vio.sys_blk_bounce) == 4096U,
               "Host VirtIO mock buffer sizes must match host_test_a64_abi.aln");
uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  uint64_t idx = (phys_base - A64_VIRTIO_BASE) / A64_VIRTIO_STRIDE;
  return (phys_base >= A64_VIRTIO_BASE && idx < A64_VIRTIO_SCAN_MAX) ? g_host_mmio_slots[idx]
                                                                     : NULL;
}
#else
uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  return (uint8_t *)(uintptr_t)A64_PA_TO_KVA(phys_base);
}
#endif

int64_t a64_vio_hal_act(int64_t act, const uint64_t *arg) {
  if (act == 1LL)
    return hal_a64_virtio_probe_slot(a64_virtio_mmio_ptr(arg[0]), A64_VIRTIO_STRIDE);
  if (act == 2LL)
    return hal_a64_virtio_role_classify((int64_t)arg[0]);
  if (act == 3LL) {
#ifdef A64_HOST_TEST
    if (g_kstate.host_inject_reset_fail)
      return -2LL;
#endif
    return hal_a64_virtio_reset_slot(a64_virtio_mmio_ptr(arg[0]), A64_VIRTIO_STRIDE);
  }
  return hal_a64_virtio_io_admit((int64_t)arg[0], (int64_t)arg[1], (int64_t)arg[2], (int64_t)arg[3],
                                 (int64_t)arg[4]);
}
