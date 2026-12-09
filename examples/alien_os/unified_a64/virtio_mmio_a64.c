/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 wrapper delegating
 * all MMIO probing, role classification, reset/barrier/poll, and SYS_BLK_IO admission to
 * MIR-verified, compiled Typed Alien-S EM_AARCH64 HW-HAL leaves (a64_hal_leaves.aln). */
#include "unified_a64.h"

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

/* Probes QEMU virt MMIO slots via hal_a64_virtio_probe_slot, rejecting legacy v1 on blk/net,
 * binding net immediately and collecting block candidates for role binding. */
int a64_virtio_probe_all(void) {
  uint32_t found_net = 0U;
  g_blk_cand_cnt = 0U;
  for (uint32_t i = 0; i < A64_VIRTIO_SLOTS; i++) {
    g_vslots[i].mmio_base = 0ULL;
    g_vslots[i].intid = 0U;
  }
  for (uint32_t k = 0; k < A64_VIRTIO_SCAN_MAX; k++) {
    uint64_t base = A64_VIRTIO_BASE + ((uint64_t)k * A64_VIRTIO_STRIDE);
    int64_t rc = hal_a64_virtio_probe_slot((const uint8_t *)(uintptr_t)base, A64_VIRTIO_STRIDE);
    if (rc == -2LL) {
      return -2; /* fail closed on legacy VirtIO v1 for target blk/net device */
    }
    if (rc <= 0LL) {
      continue;
    }
    uint32_t dev_id = (uint32_t)rc;
    uint32_t intid = A64_INTID_BLK + k;
    if (dev_id == 1U && !found_net) {
      if (a64_gicv3_bind_spi(intid, g_vslots[1].owner_slot) != 0) {
        g_vslots[1].mmio_base = 0ULL;
        g_vslots[1].intid = 0U;
        return -4;
      }
      g_vslots[1].mmio_base = base;
      g_vslots[1].intid = intid;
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

/* Content-based role binding via hal_a64_virtio_role_classify ("AOSC" -> slot 0, "AOSFLR1\0" -> slot 2). */
int a64_virtio_bind_blk_role(uint32_t cand_idx, uint64_t sector0_magic_le) {
  if (cand_idx >= g_blk_cand_cnt || g_blk_cands[cand_idx].bound) {
    return -1;
  }
  int64_t role = hal_a64_virtio_role_classify((int64_t)sector0_magic_le);
  if (role < 0LL) {
    return (int)role; /* reject unknown/swapped role magic */
  }
  uint32_t target_slot = (uint32_t)role;
  if (g_vslots[target_slot].mmio_base != 0ULL) {
    return -3; /* reject duplicate role binding */
  }
  if (a64_gicv3_bind_spi(g_blk_cands[cand_idx].intid, g_vslots[target_slot].owner_slot) != 0) {
    g_vslots[target_slot].mmio_base = 0ULL;
    g_vslots[target_slot].intid = 0U;
    return -4;
  }
  g_vslots[target_slot].mmio_base = g_blk_cands[cand_idx].mmio_base;
  g_vslots[target_slot].intid = g_blk_cands[cand_idx].intid;
  g_blk_cands[cand_idx].bound = 1U;
  return 0;
}

/* Resets device (STATUS = 0, fence-seq, bounded poll) via hal_a64_virtio_reset_slot and PERMANENTLY
 * quarantines its DMA aperture (zero reuse). */
void a64_virtio_reset_and_quarantine(uint32_t slot_idx) {
  if (slot_idx >= A64_VIRTIO_SLOTS) {
    return;
  }
  a64_virtio_slot_t *s = &g_vslots[slot_idx];
  if (s->mmio_base != 0ULL) {
    (void)hal_a64_virtio_reset_slot((uint8_t *)(uintptr_t)s->mmio_base, A64_VIRTIO_STRIDE);
  }
  /* Permanent quarantine under stock qemu-system-aarch64 (aio=threads): never reuse retired aperture. */
  s->dma_quarantined = 1U;
}

/* EL1-mediated SYS_BLK_IO (19): routes BLK_OP_* (1..5) to blk and NET_OP_TX_IDX(7)/NET_OP_RX_IDX(8)
 * to nic, delegating admission checks to hal_a64_virtio_io_admit. */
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
  (void)a1;
  (void)a2;
  return hal_a64_virtio_io_admit((int64_t)caller_slot, (int64_t)op,
                                 (int64_t)s->mmio_base, (int64_t)s->owner_slot,
                                 (int64_t)s->dma_quarantined);
}
