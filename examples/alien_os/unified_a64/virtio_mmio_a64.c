/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 (force-legacy=false),
 * role-verified dual block slots (AOSC slot 0, AOSFLR1 slot 2), exclusive DMA apertures, and permanent
 * DMA aperture quarantine on reset or driver death (A64-R1-05). */
#include "unified_a64.h"

#define VIRTIO_MMIO_MAGIC      0x000ULL
#define VIRTIO_MMIO_VERSION    0x004ULL
#define VIRTIO_MMIO_DEVICE_ID  0x008ULL
#define VIRTIO_MMIO_STATUS     0x070ULL
#define VIRTIO_MAGIC_VALUE     0x74726976U
#define A64_MAGIC_AOSC_LO32    0x43534f41U        /* "AOSC" */
#define A64_MAGIC_AOSFLR1_64   0x0031524c46534f41ULL /* "AOSFLR1\0" */

typedef struct {
  uint64_t mmio_base;
  uint32_t intid;
  uint32_t bound;
} a64_blk_cand_t;

static a64_blk_cand_t g_blk_cands[4];
static uint32_t g_blk_cand_cnt = 0U;

static a64_virtio_slot_t g_vslots[A64_VIRTIO_SLOTS] = {
  { 0ULL, 0U, 2U, 4,                0U, A64_DMA_BLK_PA,   1ULL },
  { 0ULL, 0U, 1U, 5,                0U, A64_DMA_NET_PA,   1ULL },
  { 0ULL, 0U, 2U, A64_OWNER_KERNEL, 0U, A64_DMA_FLOOR_PA, 1ULL },
};

static inline uint32_t v_r32(uint64_t base, uint64_t off) {
  return *(volatile uint32_t *)(base + off);
}

static inline void v_w32(uint64_t base, uint64_t off, uint32_t val) {
  *(volatile uint32_t *)(base + off) = val;
}

/* Dynamically probes QEMU virt MMIO slots [0x0a000000..0x0a003e00]:
 * - Skips unrelated devices; rejects legacy v1 ONLY on target blk/net device IDs (1 or 2).
 * - Binds net immediately (updating GICv3 owner + ISENABLER for its actual discovered INTID).
 * - Collects block candidates without assuming scan order; callers MUST bind blk ("AOSC") vs
 *   floor ("AOSFLR1") by content magic via a64_virtio_bind_blk_role() before any EL0 I/O! */
int a64_virtio_probe_all(void) {
  uint32_t found_net = 0U;
  g_blk_cand_cnt = 0U;
  for (uint32_t i = 0; i < A64_VIRTIO_SLOTS; i++) {
    g_vslots[i].mmio_base = 0ULL;
    g_vslots[i].intid = 0U;
  }
  for (uint32_t k = 0; k < A64_VIRTIO_SCAN_MAX; k++) {
    uint64_t base = A64_VIRTIO_BASE + ((uint64_t)k * A64_VIRTIO_STRIDE);
    if (v_r32(base, VIRTIO_MMIO_MAGIC) != VIRTIO_MAGIC_VALUE) {
      continue;
    }
    uint32_t dev_id = v_r32(base, VIRTIO_MMIO_DEVICE_ID);
    if (dev_id != 1U && dev_id != 2U) {
      continue; /* ignore unrelated transports (e.g. entropy/console/legacy non-target devices) */
    }
    if (v_r32(base, VIRTIO_MMIO_VERSION) != 2U) {
      return -2; /* fail closed on legacy VirtIO v1 for target blk/net device */
    }
    uint32_t intid = A64_INTID_BLK + k;
    if (dev_id == 1U && !found_net) {
      g_vslots[1].mmio_base = base;
      g_vslots[1].intid = intid;
      a64_gicv3_bind_spi(intid, g_vslots[1].owner_slot);
      found_net = 1U;
    } else if (dev_id == 2U && g_blk_cand_cnt < 4U) {
      g_blk_cands[g_blk_cand_cnt].mmio_base = base;
      g_blk_cands[g_blk_cand_cnt].intid = intid;
      g_blk_cands[g_blk_cand_cnt].bound = 0U;
      g_blk_cand_cnt++;
    }
  }
  return (found_net && g_blk_cand_cnt >= 2U) ? 0 : -1;
}

/* Content-based role binding: binds a discovered block candidate strictly by verified sector-0 magic
 * ("AOSC" -> EL0 blk_drv slot 0; "AOSFLR1\0" -> kernel-only floor slot 2) and updates GICv3 dynamically. */
int a64_virtio_bind_blk_role(uint32_t cand_idx, uint64_t sector0_magic_le) {
  if (cand_idx >= g_blk_cand_cnt || g_blk_cands[cand_idx].bound) {
    return -1;
  }
  uint32_t target_slot;
  if ((uint32_t)(sector0_magic_le & 0xffffffffULL) == A64_MAGIC_AOSC_LO32) {
    target_slot = 0U;
  } else if (sector0_magic_le == A64_MAGIC_AOSFLR1_64) {
    target_slot = 2U;
  } else {
    return -2; /* reject unknown/swapped role magic */
  }
  if (g_vslots[target_slot].mmio_base != 0ULL) {
    return -3; /* reject duplicate role binding */
  }
  g_vslots[target_slot].mmio_base = g_blk_cands[cand_idx].mmio_base;
  g_vslots[target_slot].intid = g_blk_cands[cand_idx].intid;
  g_blk_cands[cand_idx].bound = 1U;
  a64_gicv3_bind_spi(g_vslots[target_slot].intid, g_vslots[target_slot].owner_slot);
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
  if (s->mmio_base == 0ULL) {
    return AOS_ESTALE; /* refuse EL0 I/O before role-verified binding completes */
  }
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
