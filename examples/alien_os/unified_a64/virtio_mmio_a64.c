/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 transport & wrapper
 * delegating MMIO probing, role classification, reset/barrier/poll, and SYS_BLK_IO admission to
 * MIR-verified, compiled Typed Alien-S EM_AARCH64 HW-HAL leaves (a64_hal_leaves.aln).
 * Uses zero raw asm/volatile tokens, dedicated kernel-only Stage-1 & floor DMA apertures,
 * VIRTIO_F_VERSION_1 + VIRTIO_BLK_F_FLUSH negotiation, used->ring[].id validation, clean
 * pre-handoff device reset, and permanent VIRTIO_QUARANTINED on timeout. */
#include "unified_a64.h"

#define A64_VIO_REG_DEV_FEAT       0x010U
#define A64_VIO_REG_DEV_FEAT_SEL   0x014U
#define A64_VIO_REG_DRV_FEAT       0x020U
#define A64_VIO_REG_DRV_FEAT_SEL   0x024U
#define A64_VIO_REG_QUEUE_SEL      0x030U
#define A64_VIO_REG_QUEUE_MAX      0x034U
#define A64_VIO_REG_QUEUE_NUM      0x038U
#define A64_VIO_REG_QUEUE_READY    0x044U
#define A64_VIO_REG_QUEUE_NOTIFY   0x050U
#define A64_VIO_REG_INT_STATUS     0x060U
#define A64_VIO_REG_INT_ACK        0x064U
#define A64_VIO_REG_STATUS         0x070U
#define A64_VIO_REG_DESC_LO        0x080U
#define A64_VIO_REG_DESC_HI        0x084U
#define A64_VIO_REG_AVAIL_LO       0x090U
#define A64_VIO_REG_AVAIL_HI       0x094U
#define A64_VIO_REG_USED_LO        0x0a0U
#define A64_VIO_REG_USED_HI        0x0a4U

#define A64_VIO_STATUS_ACK         1U
#define A64_VIO_STATUS_DRIVER      2U
#define A64_VIO_STATUS_DRIVER_OK   4U
#define A64_VIO_STATUS_FEATURES_OK 8U

#define A64_VIO_BLK_F_FLUSH        (1U << 9)
#define A64_VIO_F_VERSION_1_HI     (1U << 0)

#define A64_VIO_BLK_T_IN           0U
#define A64_VIO_BLK_T_OUT          1U
#define A64_VIO_BLK_T_FLUSH        4U

#define A64_VRING_DESC_F_NEXT      1U
#define A64_VRING_DESC_F_WRITE     2U
#define A64_VIO_POLL_LIMIT         2000000U

typedef struct {
  uint64_t mmio_base;
  uint32_t intid;
  uint32_t bound;
} a64_blk_cand_t;

typedef struct {
  uint64_t addr;
  uint32_t len;
  uint16_t flags;
  uint16_t next;
} a64_vq_desc_t;

typedef struct {
  uint16_t flags;
  uint16_t idx;
  uint16_t ring[8];
} a64_vq_avail_t;

typedef struct {
  uint32_t id;
  uint32_t len;
} a64_vq_used_elem_t;

typedef struct {
  uint16_t flags;
  uint16_t idx;
  a64_vq_used_elem_t ring[8];
} a64_vq_used_t;

typedef struct {
  uint32_t type;
  uint32_t reserved;
  uint64_t sector;
} a64_vblk_req_hdr_t;

typedef struct {
  uint32_t ready;
  uint32_t handed_off;
  uint16_t avail_idx;
  uint16_t last_used;
  uint64_t kernel_dma_pa;
} a64_kblk_ring_t;

static a64_blk_cand_t g_blk_cands[4];
static uint32_t g_blk_cand_cnt = 0U;
static uint32_t g_virtio_topology_ok = 0U;
uint32_t g_stage1_dma_quarantined = 0U;
static a64_spinlock_t g_vio_blk_lock = {0U};
static uint8_t g_sys_blk_bounce[A64_PG_SZ] __attribute__((aligned(4096)));

static a64_virtio_slot_t g_vslots[A64_VIRTIO_SLOTS] = {
  { 0ULL, 0U, 2U, A64_OWNER_NONE,   0U, 0ULL, A64_DMA_BLK_PA,   1ULL },
  { 0ULL, 0U, 1U, A64_OWNER_NONE,   0U, 0ULL, A64_DMA_NET_PA,   1ULL },
  { 0ULL, 0U, 2U, A64_OWNER_KERNEL, 0U, 0ULL, A64_DMA_FLOOR_PA, 1ULL },
};

/* Kernel block virtqueues use strictly kernel-only DMA apertures (Stage-1 uses A64_DMA_STAGE1_PA,
 * NEVER sharing blk_drv's A64_DMA_BLK_PA; floor uses A64_DMA_FLOOR_PA). */
static a64_kblk_ring_t g_kblk_rings[A64_VIRTIO_SLOTS] = {
  { 0U, 0U, 0U, 0U, A64_DMA_STAGE1_PA },
  { 0U, 0U, 0U, 0U, 0ULL },
  { 0U, 0U, 0U, 0U, A64_DMA_FLOOR_PA },
};

static void a64_vio_copy(uint8_t *dst, const uint8_t *src, uint32_t n) {
  for (uint32_t i = 0U; i < n; i++) {
    dst[i] = src[i];
  }
}

static void a64_vio_zero(uint8_t *dst, uint32_t n) {
  for (uint32_t i = 0U; i < n; i++) {
    dst[i] = 0U;
  }
}

static uint64_t a64_vio_rd_u64_le(const uint8_t *p) {
  uint64_t lo = (uint64_t)p[0] | ((uint64_t)p[1] << 8) |
                ((uint64_t)p[2] << 16) | ((uint64_t)p[3] << 24);
  uint64_t hi = (uint64_t)p[4] | ((uint64_t)p[5] << 8) |
                ((uint64_t)p[6] << 16) | ((uint64_t)p[7] << 24);
  return lo | (hi << 32);
}

#ifdef A64_HOST_TEST
static a64_host_blk_fn_t g_host_blk_fn = NULL;
static a64_host_hook_fn_t g_host_sys_blk_hook = NULL;
static uint8_t g_host_mmio_slots[A64_VIRTIO_SCAN_MAX][A64_VIRTIO_STRIDE];
static uint32_t g_host_mmio_count = 0U;
static uint32_t g_host_release_resets = 0U;
static int g_host_inject_reset_fail = 0;

void a64_host_virtio_set_sys_blk_hook(a64_host_hook_fn_t hook) {
  g_host_sys_blk_hook = hook;
}

void a64_host_virtio_install_mock(a64_host_blk_fn_t fn,
                                  const uint8_t *mmio_slots, uint32_t num_slots) {
  g_host_blk_fn = fn;
  g_host_sys_blk_hook = NULL;
  g_vio_blk_lock.locked = 0U;
  a64_vio_zero(g_sys_blk_bounce, (uint32_t)A64_PG_SZ);
  g_host_mmio_count = (num_slots > A64_VIRTIO_SCAN_MAX) ? A64_VIRTIO_SCAN_MAX : num_slots;
  a64_vio_zero((uint8_t *)g_host_mmio_slots, (uint32_t)sizeof(g_host_mmio_slots));
  if (mmio_slots != NULL && g_host_mmio_count > 0U) {
    a64_vio_copy((uint8_t *)g_host_mmio_slots, mmio_slots,
                 g_host_mmio_count * (uint32_t)A64_VIRTIO_STRIDE);
  }
  g_host_release_resets = 0U;
  g_host_inject_reset_fail = 0;
  g_virtio_topology_ok = 0U;
  g_stage1_dma_quarantined = 0U;
  for (uint32_t i = 0U; i < A64_VIRTIO_SLOTS; i++) {
    g_vslots[i].mmio_base = 0ULL;
    g_vslots[i].intid = 0U;
    g_vslots[i].owner_slot = (i == A64_VSLOT_FLOOR) ? A64_OWNER_KERNEL : A64_OWNER_NONE;
    g_vslots[i].owner_gen = 0ULL;
    g_vslots[i].dma_quarantined = 0U;
    g_kblk_rings[i].ready = 0U;
    g_kblk_rings[i].handed_off = 0U;
    g_kblk_rings[i].avail_idx = 0U;
    g_kblk_rings[i].last_used = 0U;
  }
  g_blk_cand_cnt = 0U;
}

void a64_host_virtio_inject_reset_fail(int fail) {
  g_host_inject_reset_fail = fail ? 1 : 0;
}

uint32_t a64_host_virtio_release_reset_count(void) {
  return g_host_release_resets;
}

static uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  if (phys_base < A64_VIRTIO_BASE) {
    return NULL;
  }
  uint64_t idx = (phys_base - A64_VIRTIO_BASE) / A64_VIRTIO_STRIDE;
  if (idx >= A64_VIRTIO_SCAN_MAX) {
    return NULL;
  }
  return g_host_mmio_slots[idx];
}
#else
static uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  return (uint8_t *)(uintptr_t)A64_PA_TO_KVA(phys_base);
}

static uint32_t a64_vio_reg_rd32(uint64_t phys_base, uint32_t off) {
  uint32_t *reg = (uint32_t *)(uintptr_t)(A64_PA_TO_KVA(phys_base) + (uint64_t)off);
  return __atomic_load_n(reg, __ATOMIC_ACQUIRE);
}

static void a64_vio_reg_wr32(uint64_t phys_base, uint32_t off, uint32_t val) {
  uint32_t *reg = (uint32_t *)(uintptr_t)(A64_PA_TO_KVA(phys_base) + (uint64_t)off);
  __atomic_store_n(reg, val, __ATOMIC_RELEASE);
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
}

/* Initializes VirtIO-MMIO v2 split virtqueue 0 with strict VIRTIO_F_VERSION_1 + VIRTIO_BLK_F_FLUSH
 * feature negotiation over a dedicated kernel-only DMA aperture. */
static int a64_virtio_v2_queue_init(uint64_t phys_base, uint64_t dma_pa, a64_kblk_ring_t *ring) {
  uint8_t *mmio = a64_virtio_mmio_ptr(phys_base);
  if (hal_a64_virtio_probe_slot(mmio, A64_VIRTIO_STRIDE) != 2LL) {
    return -1;
  }
  if (hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE) != 0LL) {
    return -2;
  }
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_STATUS, A64_VIO_STATUS_ACK | A64_VIO_STATUS_DRIVER);

  /* Negotiate VIRTIO_BLK_F_FLUSH (word 0 bit 9) and VIRTIO_F_VERSION_1 (word 1 bit 0). */
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DEV_FEAT_SEL, 0U);
  uint32_t dev_f0 = a64_vio_reg_rd32(phys_base, A64_VIO_REG_DEV_FEAT);
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DEV_FEAT_SEL, 1U);
  uint32_t dev_f1 = a64_vio_reg_rd32(phys_base, A64_VIO_REG_DEV_FEAT);
  if ((dev_f0 & A64_VIO_BLK_F_FLUSH) == 0U || (dev_f1 & A64_VIO_F_VERSION_1_HI) == 0U) {
    (void)hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
    return -3;
  }
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DRV_FEAT_SEL, 0U);
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DRV_FEAT, A64_VIO_BLK_F_FLUSH);
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DRV_FEAT_SEL, 1U);
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DRV_FEAT, A64_VIO_F_VERSION_1_HI);

  a64_vio_reg_wr32(phys_base, A64_VIO_REG_STATUS,
                   A64_VIO_STATUS_ACK | A64_VIO_STATUS_DRIVER | A64_VIO_STATUS_FEATURES_OK);
  if ((a64_vio_reg_rd32(phys_base, A64_VIO_REG_STATUS) & A64_VIO_STATUS_FEATURES_OK) == 0U) {
    (void)hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
    return -4;
  }

  a64_vio_reg_wr32(phys_base, A64_VIO_REG_QUEUE_SEL, 0U);
  if (a64_vio_reg_rd32(phys_base, A64_VIO_REG_QUEUE_MAX) < 8U) {
    (void)hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
    return -5;
  }

  uint8_t *dma_kva = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(dma_pa);
  a64_vio_zero(dma_kva, 8192U);
  uint64_t desc_pa = dma_pa;
  uint64_t avail_pa = dma_pa + 0x100ULL;
  uint64_t used_pa = dma_pa + 0x200ULL;
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_QUEUE_NUM, 8U);
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DESC_LO, (uint32_t)(desc_pa & 0xffffffffULL));
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_DESC_HI, (uint32_t)(desc_pa >> 32));
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_AVAIL_LO, (uint32_t)(avail_pa & 0xffffffffULL));
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_AVAIL_HI, (uint32_t)(avail_pa >> 32));
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_USED_LO, (uint32_t)(used_pa & 0xffffffffULL));
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_USED_HI, (uint32_t)(used_pa >> 32));
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_QUEUE_READY, 1U);
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_STATUS,
                   A64_VIO_STATUS_ACK | A64_VIO_STATUS_DRIVER |
                   A64_VIO_STATUS_FEATURES_OK | A64_VIO_STATUS_DRIVER_OK);

  ring->avail_idx = 0U;
  ring->last_used = 0U;
  ring->ready = 1U;
  return 0;
}

/* Executes one synchronous VirtIO-Blk request (IN/OUT/FLUSH), validating used->ring[].id == head_desc.
 * Returns 0 on success, -3 on timeout/ring-id mismatch (caller MUST quarantine slot). */
static int a64_virtio_v2_xfer_raw(uint64_t phys_base, uint64_t dma_pa, a64_kblk_ring_t *ring,
                                  uint32_t type, uint64_t sector, uint8_t *buf, uint32_t len) {
  if (!ring->ready && a64_virtio_v2_queue_init(phys_base, dma_pa, ring) != 0) {
    return -2;
  }
  uint64_t dma_kva = A64_PA_TO_KVA(dma_pa);
  a64_vq_desc_t *desc = (a64_vq_desc_t *)(uintptr_t)dma_kva;
  a64_vq_avail_t *avail = (a64_vq_avail_t *)(uintptr_t)(dma_kva + 0x100ULL);
  a64_vq_used_t *used = (a64_vq_used_t *)(uintptr_t)(dma_kva + 0x200ULL);
  a64_vblk_req_hdr_t *hdr = (a64_vblk_req_hdr_t *)(uintptr_t)(dma_kva + 0x300ULL);
  uint8_t *status = (uint8_t *)(uintptr_t)(dma_kva + 0x340ULL);
  uint8_t *dma_data = (uint8_t *)(uintptr_t)(dma_kva + 0x1000ULL);

  const uint16_t head_desc = 0U;
  __atomic_store_n(&hdr->type, type, __ATOMIC_RELAXED);
  __atomic_store_n(&hdr->reserved, 0U, __ATOMIC_RELAXED);
  __atomic_store_n(&hdr->sector, (type == A64_VIO_BLK_T_FLUSH) ? 0ULL : sector, __ATOMIC_RELAXED);
  __atomic_store_n(status, (uint8_t)0xffU, __ATOMIC_RELAXED);
  if (type == A64_VIO_BLK_T_OUT && len > 0U) {
    a64_vio_copy(dma_data, buf, len);
  }

  desc[0].addr = dma_pa + 0x300ULL;
  desc[0].len = 16U;
  desc[0].flags = A64_VRING_DESC_F_NEXT;
  desc[0].next = 1U;
  if (type == A64_VIO_BLK_T_FLUSH) {
    desc[1].addr = dma_pa + 0x340ULL;
    desc[1].len = 1U;
    desc[1].flags = A64_VRING_DESC_F_WRITE;
    desc[1].next = 0U;
  } else {
    desc[1].addr = dma_pa + 0x1000ULL;
    desc[1].len = len;
    desc[1].flags = (uint16_t)(A64_VRING_DESC_F_NEXT |
                               ((type == A64_VIO_BLK_T_IN) ? A64_VRING_DESC_F_WRITE : 0U));
    desc[1].next = 2U;
    desc[2].addr = dma_pa + 0x340ULL;
    desc[2].len = 1U;
    desc[2].flags = A64_VRING_DESC_F_WRITE;
    desc[2].next = 0U;
  }

  __atomic_thread_fence(__ATOMIC_SEQ_CST);
  __atomic_store_n(&avail->ring[ring->avail_idx & 7U], head_desc, __ATOMIC_RELEASE);
  ring->avail_idx++;
  __atomic_store_n(&avail->idx, ring->avail_idx, __ATOMIC_RELEASE);
  a64_vio_reg_wr32(phys_base, A64_VIO_REG_QUEUE_NOTIFY, 0U);

  for (uint32_t spin = 0U; spin < A64_VIO_POLL_LIMIT; spin++) {
    uint16_t cur_used = __atomic_load_n(&used->idx, __ATOMIC_ACQUIRE);
    if (cur_used != ring->last_used) {
      uint16_t delta = (uint16_t)(cur_used - ring->last_used);
      uint32_t used_id = __atomic_load_n(&used->ring[ring->last_used & 7U].id, __ATOMIC_ACQUIRE);
      ring->last_used = cur_used;
      uint32_t isr = a64_vio_reg_rd32(phys_base, A64_VIO_REG_INT_STATUS);
      if (isr != 0U) {
        a64_vio_reg_wr32(phys_base, A64_VIO_REG_INT_ACK, isr);
      }
      if (delta != 1U || used_id != (uint32_t)head_desc) {
        return -3; /* mismatched or spurious completion: trigger permanent quarantine */
      }
      if (__atomic_load_n(status, __ATOMIC_ACQUIRE) != 0U) {
        return -4;
      }
      if (type == A64_VIO_BLK_T_IN && len > 0U) {
        a64_vio_copy(buf, dma_data, len);
      }
      return 0;
    }
    __atomic_thread_fence(__ATOMIC_ACQUIRE);
  }
  return -3; /* timeout: caller must permanently quarantine slot */
}
#endif

static int64_t a64_vio_reset_slot(uint8_t *mmio) {
#ifdef A64_HOST_TEST
  if (g_host_inject_reset_fail) {
    return -2LL;
  }
#endif
  return hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
}

static void a64_virtio_clear_bindings(void) {
  __atomic_store_n(&g_virtio_topology_ok, 0U, __ATOMIC_RELEASE);
  for (uint32_t i = 0U; i < A64_VIRTIO_SLOTS; i++) {
    g_vslots[i].mmio_base = 0ULL;
    g_vslots[i].intid = 0U;
    g_kblk_rings[i].ready = 0U;
  }
}

/* Probes QEMU virt MMIO slots via hal_a64_virtio_probe_slot, rejecting legacy v1 on blk/net,
 * binding net immediately and collecting block candidates for role binding. */
int a64_virtio_probe_all(void) {
  uint32_t found_net = 0U;
  g_blk_cand_cnt = 0U;
  a64_virtio_clear_bindings();
  for (uint32_t i = 0U; i < A64_VIRTIO_SLOTS; i++) {
    g_kblk_rings[i].handed_off = 0U;
  }
  for (uint32_t k = 0U; k < A64_VIRTIO_SCAN_MAX; k++) {
    uint64_t base = A64_VIRTIO_BASE + ((uint64_t)k * A64_VIRTIO_STRIDE);
    uint8_t *mmio = a64_virtio_mmio_ptr(base);
    int64_t rc = hal_a64_virtio_probe_slot(mmio, A64_VIRTIO_STRIDE);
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
  if (target_slot >= A64_VIRTIO_SLOTS || g_vslots[target_slot].mmio_base != 0ULL) {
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

/* Probes sector 0 of each discovered block candidate using kernel-only A64_DMA_STAGE1_PA,
 * binds roles via a64_virtio_bind_blk_role, and verifies exact AOSH1-A64 topology/INTID match
 * BEFORE any Stage-1 or floor I/O proceeds. On any probe timeout, ring-ID mismatch, or reset
 * failure, permanently latches g_stage1_dma_quarantined = 1 so A64_DMA_STAGE1_PA is never reused. */
int a64_virtio_bind_all_roles(void) {
  __atomic_store_n(&g_virtio_topology_ok, 0U, __ATOMIC_RELEASE);
  if (__atomic_load_n(&g_stage1_dma_quarantined, __ATOMIC_ACQUIRE) != 0U) {
    a64_virtio_clear_bindings();
    return -5;
  }
  if (g_blk_cand_cnt < 2U) {
    a64_virtio_clear_bindings();
    return -1;
  }
  for (uint32_t i = 0U; i < g_blk_cand_cnt; i++) {
    if (g_blk_cands[i].bound) {
      continue;
    }
    if (__atomic_load_n(&g_stage1_dma_quarantined, __ATOMIC_ACQUIRE) != 0U) {
      a64_virtio_clear_bindings();
      return -5;
    }
    uint8_t sec0[512];
    a64_vio_zero(sec0, 512U);
#ifdef A64_HOST_TEST
    if (g_host_blk_fn == NULL) {
      a64_virtio_clear_bindings();
      return -2;
    }
    uint32_t probe_slot = (g_blk_cands[i].mmio_base == A64_FLOOR_MMIO_BASE) ?
                          A64_VSLOT_FLOOR : A64_VSLOT_RELEASE;
    int rc = g_host_blk_fn(probe_slot, A64_VIO_BLK_T_IN, 0ULL, sec0, 512U);
#else
    a64_kblk_ring_t probe_ring = { 0U, 0U, 0U, 0U, A64_DMA_STAGE1_PA };
    int rc = a64_virtio_v2_xfer_raw(g_blk_cands[i].mmio_base, A64_DMA_STAGE1_PA, &probe_ring,
                                    A64_VIO_BLK_T_IN, 0ULL, sec0, 512U);
#endif
    int64_t reset_rc = a64_vio_reset_slot(a64_virtio_mmio_ptr(g_blk_cands[i].mmio_base));
    if (rc == -3 || reset_rc != 0LL) {
      /* Permanent quarantine of A64_DMA_STAGE1_PA on timeout, ring-ID mismatch, or reset failure. */
      __atomic_store_n(&g_stage1_dma_quarantined, 1U, __ATOMIC_SEQ_CST);
      a64_virtio_clear_bindings();
      return -2;
    }
    if (rc != 0) {
      a64_virtio_clear_bindings();
      return -2;
    }
    uint64_t magic_le = a64_vio_rd_u64_le(sec0);
    if (a64_virtio_bind_blk_role(i, magic_le) != 0) {
      a64_virtio_clear_bindings();
      return -3;
    }
  }
  /* Verify bound devices match signed AOSH1-A64 topology and pinned INTIDs (48/49/50). */
  if (g_vslots[A64_VSLOT_RELEASE].mmio_base != A64_VIRTIO_BASE ||
      g_vslots[A64_VSLOT_RELEASE].intid != A64_INTID_BLK ||
      g_vslots[A64_VSLOT_NET].mmio_base != (A64_VIRTIO_BASE + A64_VIRTIO_STRIDE) ||
      g_vslots[A64_VSLOT_NET].intid != A64_INTID_NET ||
      g_vslots[A64_VSLOT_FLOOR].mmio_base != A64_FLOOR_MMIO_BASE ||
      g_vslots[A64_VSLOT_FLOOR].intid != A64_INTID_FLOOR) {
    a64_virtio_clear_bindings();
    return -4;
  }
  __atomic_store_n(&g_virtio_topology_ok, 1U, __ATOMIC_RELEASE);
  return 0;
}

/* Binds or unbinds an EL0 domain (slot, dom_gen) to VirtIO slot 0 (release blk) or slot 1 (net) and
 * updates its GICv3 SPI ownership. Slot 2 (AOSFLR1 floor) is permanently A64_OWNER_KERNEL. */
void a64_virtio_bind_owner(uint32_t slot_idx, int32_t owner_slot, uint64_t owner_gen) {
  if (slot_idx != A64_VSLOT_RELEASE && slot_idx != A64_VSLOT_NET) {
    return;
  }
  if (owner_slot == A64_OWNER_NONE) {
    __atomic_store_n(&g_vslots[slot_idx].owner_slot, A64_OWNER_NONE, __ATOMIC_RELEASE);
    __atomic_store_n(&g_vslots[slot_idx].owner_gen, 0ULL, __ATOMIC_RELEASE);
  } else if (owner_slot >= 0 && owner_slot < (int32_t)ST_ND && owner_gen != 0ULL) {
    __atomic_store_n(&g_vslots[slot_idx].owner_gen, owner_gen, __ATOMIC_RELEASE);
    __atomic_store_n(&g_vslots[slot_idx].owner_slot, owner_slot, __ATOMIC_RELEASE);
  } else {
    return;
  }
  if (g_vslots[slot_idx].intid >= 32U && g_vslots[slot_idx].intid < 96U) {
    (void)a64_gicv3_bind_spi(g_vslots[slot_idx].intid, owner_slot);
  }
}

/* Resets device (STATUS = 0, fence-seq, bounded poll) via hal_a64_virtio_reset_slot and PERMANENTLY
 * quarantines its DMA aperture (zero reuse). */
void a64_virtio_reset_and_quarantine(uint32_t slot_idx) {
  if (slot_idx >= A64_VIRTIO_SLOTS) {
    return;
  }
  a64_virtio_slot_t *s = &g_vslots[slot_idx];
  if (s->mmio_base != 0ULL) {
    (void)a64_vio_reset_slot(a64_virtio_mmio_ptr(s->mmio_base));
  }
  g_kblk_rings[slot_idx].ready = 0U;
  /* Permanent quarantine: never reuse a retired or timed-out aperture. */
  __atomic_store_n(&s->dma_quarantined, 1U, __ATOMIC_SEQ_CST);
  if (slot_idx == A64_VSLOT_RELEASE) {
    __atomic_store_n(&g_stage1_dma_quarantined, 1U, __ATOMIC_SEQ_CST);
  }
}

/* Resets the Stage-1 release block device via hal_a64_virtio_reset_slot and scrubs the kernel-only
 * Stage-1 DMA aperture before handing off device ownership to blk_drv (40). */
int a64_virtio_stage1_handoff_blk(void) {
  a64_virtio_slot_t *s = &g_vslots[A64_VSLOT_RELEASE];
  if (__atomic_load_n(&g_virtio_topology_ok, __ATOMIC_ACQUIRE) == 0U ||
      __atomic_load_n(&g_stage1_dma_quarantined, __ATOMIC_ACQUIRE) != 0U ||
      s->mmio_base == 0ULL || __atomic_load_n(&s->dma_quarantined, __ATOMIC_ACQUIRE) != 0U) {
    return -1;
  }
  if (a64_vio_reset_slot(a64_virtio_mmio_ptr(s->mmio_base)) != 0LL) {
    a64_virtio_reset_and_quarantine(A64_VSLOT_RELEASE);
    return -2;
  }
#ifdef A64_HOST_TEST
  g_host_release_resets++;
#else
  a64_vio_zero((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_DMA_STAGE1_PA), 8192U);
#endif
  g_kblk_rings[A64_VSLOT_RELEASE].ready = 0U;
  g_kblk_rings[A64_VSLOT_RELEASE].handed_off = 1U;
  return 0;
}

int a64_virtio_slot_quarantined(uint32_t slot_idx) {
  if (slot_idx >= A64_VIRTIO_SLOTS) {
    return 1;
  }
  return (__atomic_load_n(&g_vslots[slot_idx].dma_quarantined, __ATOMIC_ACQUIRE) != 0U) ? 1 : 0;
}

int a64_virtio_stage1_dma_quarantined(void) {
  return (__atomic_load_n(&g_stage1_dma_quarantined, __ATOMIC_ACQUIRE) != 0U) ? 1 : 0;
}

int a64_virtio_topology_valid(void) {
  return (__atomic_load_n(&g_virtio_topology_ok, __ATOMIC_ACQUIRE) != 0U) ? 1 : 0;
}

static int a64_virtio_blk_xfer(uint32_t slot_idx, uint32_t type, uint64_t sector,
                               uint8_t *buf, uint32_t len) {
  if (slot_idx != A64_VSLOT_RELEASE && slot_idx != A64_VSLOT_FLOOR) {
    return -1;
  }
  if (len > 8192U || (type != A64_VIO_BLK_T_FLUSH && (len == 0U || (len & 511U) != 0U))) {
    return -1;
  }
  a64_virtio_slot_t *s = &g_vslots[slot_idx];
  a64_kblk_ring_t *ring = &g_kblk_rings[slot_idx];
  if (__atomic_load_n(&g_virtio_topology_ok, __ATOMIC_ACQUIRE) == 0U ||
      s->mmio_base == 0ULL || __atomic_load_n(&s->dma_quarantined, __ATOMIC_ACQUIRE) != 0U) {
    return (int)AOS_ESTALE;
  }
  if (slot_idx == A64_VSLOT_RELEASE &&
      __atomic_load_n(&g_stage1_dma_quarantined, __ATOMIC_ACQUIRE) != 0U) {
    return (int)AOS_ESTALE;
  }
  if (slot_idx == A64_VSLOT_RELEASE && ring->handed_off) {
    return (int)AOS_EPERM;
  }
#ifdef A64_HOST_TEST
  if (g_host_blk_fn == NULL) {
    return -2;
  }
  int rc = g_host_blk_fn(slot_idx, type, sector, buf, len);
#else
  int rc = a64_virtio_v2_xfer_raw(s->mmio_base, ring->kernel_dma_pa, ring, type, sector, buf, len);
#endif
  if (rc == -3) {
    /* Timeout or mismatched used->ring[].id -> permanent VIRTIO_QUARANTINED. */
    a64_virtio_reset_and_quarantine(slot_idx);
  }
  return rc;
}

int a64_virtio_blk_read(uint32_t slot_idx, uint64_t sector, uint8_t *buf, uint32_t len) {
  return a64_virtio_blk_xfer(slot_idx, A64_VIO_BLK_T_IN, sector, buf, len);
}

int a64_virtio_blk_write(uint32_t slot_idx, uint64_t sector, const uint8_t *buf, uint32_t len) {
  return a64_virtio_blk_xfer(slot_idx, A64_VIO_BLK_T_OUT, sector, (uint8_t *)(uintptr_t)buf, len);
}

int a64_virtio_blk_flush(uint32_t slot_idx) {
  return a64_virtio_blk_xfer(slot_idx, A64_VIO_BLK_T_FLUSH, 0ULL, NULL, 0U);
}

/* EL1-mediated SYS_BLK_IO (19): routes BLK_OP_* (1..5) strictly to live blk_drv(40) and
 * NET_OP_TX_IDX(7)/NET_OP_RX_IDX(8) strictly to live nic_drv(46), validating caller dom_id,
 * dom_gen, and bound owner_slot/owner_gen before delegating to hal_a64_virtio_io_admit. */
int64_t a64_virtio_sys_blk_io(uint32_t caller_slot, uint32_t caller_dom_id, uint64_t caller_gen,
                              uint64_t op, uint64_t a1, uint64_t a2) {
  uint32_t idx;
  uint32_t want_dom_id;
  if (op >= 1ULL && op <= 5ULL) {
    idx = A64_VSLOT_RELEASE;
    want_dom_id = A64_DOM_BLK;
  } else if (op == 7ULL || op == 8ULL) {
    idx = A64_VSLOT_NET;
    want_dom_id = A64_DOM_NIC;
  } else {
    return AOS_EINVAL;
  }
  if (caller_slot >= ST_ND || caller_gen == 0ULL || caller_dom_id != want_dom_id) {
    return AOS_EPERM;
  }
  a64_dom_t *d = &g_doms[caller_slot];
  if (!d->used || (d->d_state != DS_RUNNABLE && d->d_state != DS_RUNNING && d->d_state != DS_BLOCKED) ||
      d->dom_id != want_dom_id || d->dom_gen != caller_gen) {
    return AOS_EPERM;
  }
  a64_virtio_slot_t *s = &g_vslots[idx];
  int32_t owner_slot = __atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE);
  uint64_t owner_gen = __atomic_load_n(&s->owner_gen, __ATOMIC_ACQUIRE);
  if (owner_slot != (int32_t)caller_slot || owner_gen == 0ULL || owner_gen != caller_gen ||
      __atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE) != owner_slot) {
    return AOS_EPERM;
  }
  int64_t admit_rc = hal_a64_virtio_io_admit((int64_t)caller_slot, (int64_t)op,
                                             (int64_t)s->mmio_base,
                                             (int64_t)owner_slot,
                                             (int64_t)__atomic_load_n(&s->dma_quarantined, __ATOMIC_ACQUIRE));
  if (admit_rc != AOS_OK) {
    return admit_rc;
  }
  /* Enforce EL1 Region-3 4 KiB-aligned sector bounds on READ (op=2) and WRITE (op=3), preventing
   * a compromised EL0 blk_drv from reading boot slots (AOSC/Stage-1) or overflowing sector * 512. */
  if (op == 2ULL || op == 3ULL) {
    const uint64_t r3_min_sec = (uint64_t)A64_REGION3_MIN_LBA * 8ULL;
    const uint64_t r3_max_sec = (uint64_t)A64_REGION3_MAX_LBA * 8ULL;
    if ((a1 & 7ULL) != 0ULL) {
      return AOS_EINVAL;
    }
    if (a1 < r3_min_sec || a1 >= r3_max_sec) {
      return AOS_EPERM;
    }
  }
  /* Live 4 KiB sector read (and buffer validation on write) into caller-owned mapped RW non-exec
   * EL0 heap page when a2 != 0. Uses kernel bounce buffer + move_inflight_cnt pin + post-I/O
   * lock-protected PTE/PA re-verification to close SMP TOCTOU / cross-domain UAF and ring races. */
  if ((op == 2ULL || op == 3ULL) && a2 != 0ULL) {
    if ((a2 & (A64_PG_SZ - 1ULL)) != 0ULL) {
      return AOS_EINVAL;
    }
    if (a2 < A64_U_HEAP_LO || a2 >= A64_U_HEAP_HI) {
      return AOS_EFAULT;
    }
    uint32_t l3_idx = (uint32_t)((a2 - A64_U_LO) >> 12);
    a64_spin_lock(&g_frame_lock);
    a64_spin_lock(&g_sched_lock);
    if (!d->used || (d->d_state != DS_RUNNABLE && d->d_state != DS_RUNNING && d->d_state != DS_BLOCKED) ||
        d->dom_id != want_dom_id || d->dom_gen != caller_gen || d->l3_pt == NULL ||
        __atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE) != (int32_t)caller_slot ||
        __atomic_load_n(&s->owner_gen, __ATOMIC_ACQUIRE) != caller_gen) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_ESTALE;
    }
    uint64_t cur_pte = __atomic_load_n(&d->l3_pt[l3_idx], __ATOMIC_ACQUIRE);
    int64_t cur_cls = a64_pte_classify((int64_t)cur_pte);
    if (cur_cls != 1LL || ((cur_pte >> 6) & 3ULL) != 1ULL ||
        ((cur_pte >> 2) & 7ULL) != 0ULL || (cur_pte & (1ULL << 54)) == 0ULL) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return (cur_cls == -2LL) ? AOS_ESTALE : AOS_EFAULT;
    }
    uint64_t dst_pa = cur_pte & 0x0000fffffffff000ULL;
    if (dst_pa == 0ULL) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EFAULT;
    }
    if (op == 3ULL) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_OK;
    }
    if (d->move_inflight_cnt == 0xffffffffU) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
    d->move_inflight_cnt++;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);

    a64_spin_lock(&g_vio_blk_lock);
    a64_vio_zero(g_sys_blk_bounce, (uint32_t)A64_PG_SZ);
    int aborted_stale = 0;
    int rc = -2;
    if (__atomic_load_n(&s->dma_quarantined, __ATOMIC_ACQUIRE) != 0U ||
        __atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE) != (int32_t)caller_slot ||
        __atomic_load_n(&s->owner_gen, __ATOMIC_ACQUIRE) != caller_gen) {
      aborted_stale = 1;
    } else {
#ifdef A64_HOST_TEST
      rc = (g_host_blk_fn != NULL)
             ? g_host_blk_fn(A64_VSLOT_RELEASE, A64_VIO_BLK_T_IN, a1, g_sys_blk_bounce, (uint32_t)A64_PG_SZ)
             : -2;
      if (g_host_sys_blk_hook != NULL) {
        g_host_sys_blk_hook();
      }
#else
      rc = a64_virtio_v2_xfer_raw(s->mmio_base, s->dma_pa, &g_kblk_rings[A64_VSLOT_RELEASE],
                                  A64_VIO_BLK_T_IN, a1, g_sys_blk_bounce, (uint32_t)A64_PG_SZ);
#endif
      if (rc == -3) {
        a64_virtio_reset_and_quarantine(A64_VSLOT_RELEASE);
      }
    }

    int64_t final_rc = AOS_OK;
    a64_spin_lock(&g_frame_lock);
    a64_spin_lock(&g_sched_lock);
    if (d->move_inflight_cnt > 0U) {
      d->move_inflight_cnt--;
    }
    if (aborted_stale || !d->used ||
        (d->d_state != DS_RUNNABLE && d->d_state != DS_RUNNING && d->d_state != DS_BLOCKED) ||
        d->dom_id != want_dom_id || d->dom_gen != caller_gen || d->l3_pt == NULL ||
        __atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE) != (int32_t)caller_slot ||
        __atomic_load_n(&s->owner_gen, __ATOMIC_ACQUIRE) != caller_gen) {
      final_rc = AOS_ESTALE;
    } else {
      uint64_t cur_pte2 = __atomic_load_n(&d->l3_pt[l3_idx], __ATOMIC_ACQUIRE);
      int64_t cur_cls2 = a64_pte_classify((int64_t)cur_pte2);
      if (cur_cls2 != 1LL || ((cur_pte2 >> 6) & 3ULL) != 1ULL ||
          ((cur_pte2 >> 2) & 7ULL) != 0ULL || (cur_pte2 & (1ULL << 54)) == 0ULL ||
          (cur_pte2 & 0x0000fffffffff000ULL) != dst_pa) {
        final_rc = AOS_ESTALE;
      } else {
        uint8_t *dst_kva = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(dst_pa);
        if (rc != 0) {
          a64_vio_zero(dst_kva, (uint32_t)A64_PG_SZ);
          final_rc = AOS_EIO;
        } else {
          a64_vio_copy(dst_kva, g_sys_blk_bounce, (uint32_t)A64_PG_SZ);
          final_rc = AOS_OK;
        }
      }
    }
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    a64_vio_zero(g_sys_blk_bounce, (uint32_t)A64_PG_SZ);
    a64_spin_unlock(&g_vio_blk_lock);
    return final_rc;
  }
  return AOS_OK;
}
