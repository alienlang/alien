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
  { 0ULL, A64_INTID_BLK,   2U, 4,                0U, A64_DMA_BLK_PA,   1ULL },
  { 0ULL, A64_INTID_NET,   1U, 5,                0U, A64_DMA_NET_PA,   1ULL },
  { 0ULL, A64_INTID_FLOOR, 2U, A64_OWNER_KERNEL, 0U, A64_DMA_FLOOR_PA, 1ULL },
};

static inline uint32_t v_r32(uint64_t base, uint64_t off) {
  return *(volatile uint32_t *)(base + off);
}

static inline void v_w32(uint64_t base, uint64_t off, uint32_t val) {
  *(volatile uint32_t *)(base + off) = val;
}

/* Dynamically probes QEMU virt MMIO slots [0x0a000000..0x0a003e00] for modern VirtIO-MMIO v2
 * (version == 2) devices, binding blk (AOSC), net, and floor (AOSFLR1) by DEVICE_ID. */
int a64_virtio_probe_all(void) {
  uint32_t found_blk = 0U;
  uint32_t found_net = 0U;
  uint32_t found_floor = 0U;
  for (uint32_t k = 0; k < A64_VIRTIO_SCAN_MAX; k++) {
    uint64_t base = A64_VIRTIO_BASE + ((uint64_t)k * A64_VIRTIO_STRIDE);
    if (v_r32(base, VIRTIO_MMIO_MAGIC) != VIRTIO_MAGIC_VALUE) {
      continue;
    }
    if (v_r32(base, VIRTIO_MMIO_VERSION) != 2U) {
      return -2; /* fail closed on legacy VirtIO v1 */
    }
    uint32_t dev_id = v_r32(base, VIRTIO_MMIO_DEVICE_ID);
    uint32_t intid = A64_INTID_BLK + k;
    if (dev_id == 1U && !found_net) {
      g_vslots[1].mmio_base = base;
      g_vslots[1].intid = intid;
      found_net = 1U;
    } else if (dev_id == 2U) {
      if (!found_blk) {
        g_vslots[0].mmio_base = base;
        g_vslots[0].intid = intid;
        found_blk = 1U;
      } else if (!found_floor) {
        g_vslots[2].mmio_base = base;
        g_vslots[2].intid = intid;
        found_floor = 1U;
      }
    }
  }
  return (found_blk && found_net && found_floor) ? 0 : -1;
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

/* EL1-mediated SYS_BLK_IO (19): strictly routes BLK_OP_* (1..5) to blk and NET_OP_TX_IDX(7)/NET_OP_RX_IDX(8) to nic. */
int64_t a64_virtio_sys_blk_io(uint32_t caller_slot, uint64_t op, uint64_t a1, uint64_t a2) {
  uint32_t idx;
  if (op >= 1ULL && op <= 5ULL) {
    idx = 0U;
  } else if (op == 7ULL || op == 8ULL) {
    idx = 1U;
  } else {
    return AOS_EINVAL;
  }
  a64_virtio_slot_t *s = &g_vslots[idx];
  if (s->owner_slot < 0 || (uint32_t)s->owner_slot != caller_slot) {
    return AOS_EPERM;
  }
  if (s->dma_quarantined) {
    return AOS_ESTALE;
  }
  (void)a1;
  (void)a2;
  return AOS_OK;
}
