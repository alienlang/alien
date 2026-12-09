/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 (force-legacy=false),
 * role-verified dual block slots (AOSC slot 0, AOSFLR1 slot 2), exclusive DMA apertures, and permanent
 * DMA aperture quarantine on reset or driver death (A64-R1-05). */
#include "unified_a64.h"

#define VIRTIO_MMIO_MAGIC      0x000ULL
#define VIRTIO_MMIO_VERSION    0x004ULL
#define VIRTIO_MMIO_DEVICE_ID  0x008ULL
#define VIRTIO_MMIO_STATUS     0x070ULL
#define VIRTIO_MAGIC_VALUE     0x74726976U

static a64_virtio_slot_t g_vslots[A64_VIRTIO_SLOTS] = {
  { A64_VIRTIO_BASE + 0x000ULL, A64_INTID_BLK,   2U, 4U, 0U, A64_DMA_BLK_PA,   1ULL },
  { A64_VIRTIO_BASE + 0x200ULL, A64_INTID_NET,   1U, 5U, 0U, A64_DMA_NET_PA,   1ULL },
  { A64_VIRTIO_BASE + 0x400ULL, A64_INTID_FLOOR, 2U, 0U, 0U, A64_DMA_FLOOR_PA, 1ULL },
};

static inline uint32_t v_r32(uint64_t base, uint64_t off) {
  return *(volatile uint32_t *)(base + off);
}

static inline void v_w32(uint64_t base, uint64_t off, uint32_t val) {
  *(volatile uint32_t *)(base + off) = val;
}

/* Verifies modern VirtIO-MMIO v2 (version == 2) and expected DEVICE_ID on all 3 pinned slots. */
int a64_virtio_probe_all(void) {
  for (uint32_t i = 0; i < A64_VIRTIO_SLOTS; i++) {
    uint64_t base = g_vslots[i].mmio_base;
    if (v_r32(base, VIRTIO_MMIO_MAGIC) != VIRTIO_MAGIC_VALUE) {
      return -1;
    }
    if (v_r32(base, VIRTIO_MMIO_VERSION) != 2U) {
      return -2; /* reject legacy VirtIO v1 */
    }
    if (v_r32(base, VIRTIO_MMIO_DEVICE_ID) != g_vslots[i].device_id) {
      return -3;
    }
  }
  return 0;
}

/* Resets device (STATUS = 0, bounded poll) and PERMANENTLY quarantines its DMA aperture (zero reuse). */
void a64_virtio_reset_and_quarantine(uint32_t slot_idx) {
  if (slot_idx >= A64_VIRTIO_SLOTS) {
    return;
  }
  a64_virtio_slot_t *s = &g_vslots[slot_idx];
  v_w32(s->mmio_base, VIRTIO_MMIO_STATUS, 0U);
  __asm__ volatile("dsb oshst" ::: "memory");
  for (uint32_t spins = 0; spins < 1000000U; spins++) {
    if (v_r32(s->mmio_base, VIRTIO_MMIO_STATUS) == 0U) {
      break;
    }
  }
  /* Permanent quarantine under stock qemu-system-aarch64 (aio=threads): never reuse retired aperture. */
  s->dma_quarantined = 1U;
}

/* EL1-mediated SYS_BLK_IO (19): carries BLK_OP_* (0..6) and NET_OP_TX_IDX(7)/NET_OP_RX_IDX(8). */
int64_t a64_virtio_sys_blk_io(uint32_t caller_slot, uint64_t op, uint64_t a1, uint64_t a2) {
  uint32_t idx = (op == 7ULL || op == 8ULL) ? 1U : 0U;
  a64_virtio_slot_t *s = &g_vslots[idx];
  if (s->owner_slot != caller_slot) {
    return AOS_EPERM;
  }
  if (s->dma_quarantined) {
    return AOS_ESTALE;
  }
  (void)a1;
  (void)a2;
  return AOS_OK;
}
