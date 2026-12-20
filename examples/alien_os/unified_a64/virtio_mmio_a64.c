/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 transport & wrapper
 * delegating MMIO probing, role classification, reset/barrier/poll, split-virtqueue setup/xfer,
 * AOSH1-A64 topology checks, and SYS_BLK_IO admission to MIR-verified, compiled Typed Alien-S
 * EM_AARCH64 leaves (a64_hal_leaves.aln + a64_os_virtio_leaves.aln + a64_os_ipc_leaves.aln).
 * Uses zero raw asm/volatile tokens, dedicated kernel-only Stage-1 & floor DMA apertures,
 * VIRTIO_F_VERSION_1 + VIRTIO_BLK_F_FLUSH negotiation, used->ring[].id validation, clean
 * pre-handoff device reset, and permanent VIRTIO_QUARANTINED on timeout. */
#include "unified_a64.h"

#define A64_VIO_BLK_T_IN           0U
#define A64_VIO_BLK_T_OUT          1U
#define A64_VIO_BLK_T_FLUSH        4U

/* Compiled MIR-verified --strict-unpriv Typed Alien-S VirtIO/PTE leaves. */
extern int64_t aos_a64_vio_v2_queue_init(uint8_t *mmio, uint64_t mlen,
                                         uint8_t *dma, uint64_t dlen,
                                         uint8_t *ring, uint64_t rlen);
extern int64_t aos_a64_vio_v2_xfer(uint8_t *mmio, uint64_t mlen,
                                   uint8_t *dma, uint64_t dlen,
                                   uint8_t *ring, uint64_t rlen);
extern int64_t aos_a64_vio_v2_io_buf(uint8_t *dma, uint64_t dlen,
                                     uint8_t *buf, uint64_t blen,
                                     const uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_vio_check_topology(const uint8_t *vslots, uint64_t vlen);
extern int64_t aos_a64_vio_blk_xfer_check(const uint8_t *vslots, uint64_t vlen,
                                          const uint8_t *rings, uint64_t rlen,
                                          const uint8_t *args, uint64_t alen);
extern int64_t aos_a64_vio_clear_state(uint8_t *vslots, uint64_t vlen,
                                       uint8_t *rings, uint64_t rlen, int64_t full_reset);
extern int64_t aos_a64_vio_probe_step(uint8_t *vslots, uint64_t vlen,
                                      uint8_t *cands, uint64_t clen,
                                      uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_handoff_step(const uint8_t *vslots, uint64_t vlen,
                                        uint8_t *rings, uint64_t rlen, int64_t flags);
extern int64_t aos_a64_vio_bind_role_step(uint8_t *vslots, uint64_t vlen,
                                          uint8_t *cands, uint64_t clen,
                                          const uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_vio_owner_set(uint8_t *vslots, uint64_t vlen,
                                     int64_t slot_idx, int64_t owner_slot, int64_t owner_gen);
extern int64_t aos_a64_vio_mark_quar(uint8_t *vslots, uint64_t vlen,
                                     uint8_t *rings, uint64_t rlen, int64_t slot_idx);
extern int64_t aos_a64_vio_sys_admit_pre(const uint8_t *doms, uint64_t dlen,
                                         const uint8_t *vslots, uint64_t vlen,
                                         uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_sys_pre(uint8_t *dom, uint64_t dlen, const uint8_t *l3, uint64_t llen,
                                   uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_sys_post(uint8_t *dom, uint64_t dlen, const uint8_t *l3, uint64_t llen,
                                    const uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_finish_bounce(uint8_t *dst, uint64_t dlen,
                                         const uint8_t *bounce, uint64_t blen, int64_t rc);
extern int64_t aos_a64_memcopy(uint8_t *dst, uint64_t dlen,
                               const uint8_t *src, uint64_t slen, int64_t n);
extern int64_t aos_a64_memzero_u64(uint8_t *buf, uint64_t len);

typedef struct {
  uint64_t mmio_base;
  uint32_t intid;
  uint32_t bound;
} a64_blk_cand_t;

typedef struct {
  uint32_t ready;
  uint32_t handed_off;
  uint16_t avail_idx;
  uint16_t last_used;
  uint64_t kernel_dma_pa;
} a64_kblk_ring_t;

_Static_assert(sizeof(a64_virtio_slot_t) == 48U &&
                 offsetof(a64_virtio_slot_t, mmio_base) == 0U &&
                 offsetof(a64_virtio_slot_t, intid) == 8U &&
                 offsetof(a64_virtio_slot_t, owner_slot) == 16U &&
                 offsetof(a64_virtio_slot_t, dma_quarantined) == 20U &&
                 offsetof(a64_virtio_slot_t, owner_gen) == 24U &&
                 sizeof(a64_blk_cand_t) == 16U &&
                 offsetof(a64_blk_cand_t, mmio_base) == 0U &&
                 offsetof(a64_blk_cand_t, intid) == 8U &&
                 offsetof(a64_blk_cand_t, bound) == 12U &&
                 sizeof(a64_kblk_ring_t) == 24U &&
                 offsetof(a64_kblk_ring_t, ready) == 0U &&
                 offsetof(a64_kblk_ring_t, handed_off) == 4U &&
                 offsetof(a64_kblk_ring_t, avail_idx) == 8U &&
                 offsetof(a64_kblk_ring_t, last_used) == 10U &&
                 offsetof(a64_kblk_ring_t, kernel_dma_pa) == 16U &&
                 A64_OWNER_KERNEL == -1 && A64_OWNER_NONE == -2,
               "VirtIO slot/cand/ring struct layouts must match a64_os_virtio_leaves.aln");

#ifdef A64_HOST_TEST
#define A64_VIO_VIS
#else
#define A64_VIO_VIS static
#endif

static a64_blk_cand_t g_blk_cands[4];
A64_VIO_VIS uint32_t g_blk_cand_cnt = 0U;
A64_VIO_VIS uint32_t g_virtio_topology_ok = 0U;
uint32_t g_stage1_dma_quarantined = 0U;
A64_VIO_VIS a64_spinlock_t g_vio_blk_lock = {0U};
A64_VIO_VIS uint8_t g_sys_blk_bounce[A64_PG_SZ] __attribute__((aligned(4096)));

A64_VIO_VIS a64_virtio_slot_t g_vslots[A64_VIRTIO_SLOTS] = {
  { 0ULL, 0U, 2U, A64_OWNER_NONE,   0U, 0ULL, A64_DMA_BLK_PA,   1ULL },
  { 0ULL, 0U, 1U, A64_OWNER_NONE,   0U, 0ULL, A64_DMA_NET_PA,   1ULL },
  { 0ULL, 0U, 2U, A64_OWNER_KERNEL, 0U, 0ULL, A64_DMA_FLOOR_PA, 1ULL },
};

/* Kernel block virtqueues use strictly kernel-only DMA apertures (Stage-1 uses A64_DMA_STAGE1_PA,
 * NEVER sharing blk_drv's A64_DMA_BLK_PA; floor uses A64_DMA_FLOOR_PA). */
A64_VIO_VIS a64_kblk_ring_t g_kblk_rings[A64_VIRTIO_SLOTS] = {
  { 0U, 0U, 0U, 0U, A64_DMA_STAGE1_PA },
  { 0U, 0U, 0U, 0U, 0ULL },
  { 0U, 0U, 0U, 0U, A64_DMA_FLOOR_PA },
};

#ifdef A64_HOST_TEST
static a64_host_blk_fn_t g_host_blk_fn = NULL;
static a64_host_hook_fn_t g_host_sys_blk_hook = NULL;
uint8_t g_host_mmio_slots[A64_VIRTIO_SCAN_MAX][A64_VIRTIO_STRIDE];
uint32_t g_host_mmio_count = 0U;
uint32_t g_host_release_resets = 0U;
int g_host_inject_reset_fail = 0;

void a64_host_virtio_set_sys_blk_hook(a64_host_hook_fn_t hook) {
  g_host_sys_blk_hook = hook;
}

void a64_host_virtio_set_blk_cb(a64_host_blk_fn_t fn) {
  g_host_blk_fn = fn;
  g_host_sys_blk_hook = NULL;
}
_Static_assert(sizeof(g_host_mmio_slots) == 16384U && sizeof(g_vslots) == 144U &&
                 sizeof(g_kblk_rings) == 72U && sizeof(g_sys_blk_bounce) == 4096U,
               "Host VirtIO mock buffer sizes must match host_test_a64_abi.aln");

static uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  if (phys_base < A64_VIRTIO_BASE) {
    return NULL;
  }
  uint64_t idx = (phys_base - A64_VIRTIO_BASE) / A64_VIRTIO_STRIDE;
  return (idx < A64_VIRTIO_SCAN_MAX) ? g_host_mmio_slots[idx] : NULL;
}
#else
static uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  return (uint8_t *)(uintptr_t)A64_PA_TO_KVA(phys_base);
}

/* Initializes VirtIO-MMIO v2 split virtqueue 0 via MIR-verified HAL + aos_a64_vio_v2_queue_init. */
static int a64_virtio_v2_queue_init(uint64_t phys_base, uint64_t dma_pa, a64_kblk_ring_t *ring) {
  uint8_t *mmio = a64_virtio_mmio_ptr(phys_base);
  if (hal_a64_virtio_probe_slot(mmio, A64_VIRTIO_STRIDE) != 2LL) {
    return -1;
  }
  if (hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE) != 0LL) {
    return -2;
  }
  ring->kernel_dma_pa = dma_pa;
  uint8_t *dma_kva = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(dma_pa);
  int64_t rc = aos_a64_vio_v2_queue_init(mmio, A64_VIRTIO_STRIDE, dma_kva, 8192ULL,
                                         (uint8_t *)ring, sizeof(*ring));
  if (rc != 0LL) {
    (void)hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
  }
  return (int)rc;
}

/* Executes one synchronous VirtIO-Blk request (IN/OUT/FLUSH) via MIR-verified aos_a64_vio_v2_xfer.
 * Returns 0 on success, -3 on timeout/ring-id mismatch (caller MUST quarantine slot). */
static int a64_virtio_v2_xfer_raw(uint64_t phys_base, uint64_t dma_pa, a64_kblk_ring_t *ring,
                                  uint32_t type, uint64_t sector, uint8_t *buf, uint32_t len) {
  if (!ring->ready && a64_virtio_v2_queue_init(phys_base, dma_pa, ring) != 0) {
    return -2;
  }
  static uint8_t dummy[1] = {0U};
  uint8_t *mmio = a64_virtio_mmio_ptr(phys_base);
  uint8_t *dma_kva = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(dma_pa);
  uint64_t meta[4] = { ((uint64_t)type << 32), (uint64_t)len, sector, dma_pa };
  uint8_t *bp = (buf != NULL) ? buf : dummy;
  uint64_t bl = (buf != NULL) ? (uint64_t)len : 0ULL;
  (void)aos_a64_vio_v2_io_buf(dma_kva, 8192ULL, bp, bl, (const uint8_t *)meta, sizeof(meta));
  int64_t rc = aos_a64_vio_v2_xfer(mmio, A64_VIRTIO_STRIDE, dma_kva, 8192ULL,
                                   (uint8_t *)ring, sizeof(*ring));
  if (rc == 0LL && type == A64_VIO_BLK_T_IN && len > 0U) {
    meta[0] |= 1ULL;
    (void)aos_a64_vio_v2_io_buf(dma_kva, 8192ULL, bp, bl, (const uint8_t *)meta, sizeof(meta));
  }
  return (int)rc;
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
  (void)aos_a64_vio_clear_state((uint8_t *)g_vslots, sizeof(g_vslots),
                                (uint8_t *)g_kblk_rings, sizeof(g_kblk_rings), 0LL);
}

/* Probes QEMU virt MMIO slots via hal_a64_virtio_probe_slot, rejecting legacy v1 on blk/net,
 * binding net immediately and collecting block candidates for role binding. */
int a64_virtio_probe_all(void) {
  g_blk_cand_cnt = 0U;
  a64_virtio_clear_bindings();
  for (uint32_t i = 0U; i < A64_VIRTIO_SLOTS; i++) {
    g_kblk_rings[i].handed_off = 0U;
  }
  uint64_t pio[5] = { 0ULL, 0ULL, 0ULL, 0ULL, 0ULL };
  for (uint32_t k = 0U; k < A64_VIRTIO_SCAN_MAX; k++) {
    uint64_t base = A64_VIRTIO_BASE + ((uint64_t)k * A64_VIRTIO_STRIDE);
    pio[0] = (uint64_t)hal_a64_virtio_probe_slot(a64_virtio_mmio_ptr(base), A64_VIRTIO_STRIDE);
    pio[1] = base;
    pio[2] = (uint64_t)(A64_INTID_BLK + k);
    int64_t act = aos_a64_vio_probe_step((uint8_t *)g_vslots, sizeof(g_vslots),
                                         (uint8_t *)g_blk_cands, sizeof(g_blk_cands),
                                         (uint8_t *)pio, sizeof(pio));
    if (act == -2LL) {
      /* Fail closed on legacy VirtIO v1 on blk/net slots. */
      return -2;
    }
    if (act == 1LL && a64_gicv3_bind_spi((uint32_t)pio[2], (int32_t)pio[0]) != 0) {
      a64_virtio_clear_bindings();
      return -4;
    }
  }
  g_blk_cand_cnt = (uint32_t)pio[4];
  return (pio[3] != 0ULL && g_blk_cand_cnt >= 2U) ? 0 : -1;
}

/* Content-based role binding via hal_a64_virtio_role_classify ("AOSC" -> slot 0, "AOSFLR1\0" -> slot 2);
 * checks candidate bounds before role magic and rejects duplicate role binding. */
int a64_virtio_bind_blk_role(uint32_t cand_idx, uint64_t sector0_magic_le) {
  if (cand_idx >= g_blk_cand_cnt || g_blk_cands[cand_idx].bound) {
    return -1;
  }
  int64_t role = hal_a64_virtio_role_classify((int64_t)sector0_magic_le);
  if (role < 0LL) {
    return (int)role;
  }
  uint64_t meta[4] = { (uint64_t)cand_idx, (uint64_t)g_blk_cand_cnt, (uint64_t)role, 0ULL };
  int64_t intid = aos_a64_vio_bind_role_step((uint8_t *)g_vslots, sizeof(g_vslots),
                                             (uint8_t *)g_blk_cands, sizeof(g_blk_cands),
                                             (const uint8_t *)meta, sizeof(meta));
  if (intid < 0LL) {
    return (int)intid;
  }
  if (a64_gicv3_bind_spi((uint32_t)intid, g_vslots[(uint32_t)role].owner_slot) != 0) {
    return -4;
  }
  meta[3] = 1ULL;
  return (int)aos_a64_vio_bind_role_step((uint8_t *)g_vslots, sizeof(g_vslots),
                                         (uint8_t *)g_blk_cands, sizeof(g_blk_cands),
                                         (const uint8_t *)meta, sizeof(meta));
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
    (void)aos_a64_memzero_u64(sec0, sizeof(sec0));
#ifdef A64_HOST_TEST
    if (g_host_blk_fn == NULL) {
      a64_virtio_clear_bindings();
      return -2;
    }
    uint32_t probe_slot = (g_blk_cands[i].mmio_base == A64_FLOOR_MMIO_BASE)
                            ? A64_VSLOT_FLOOR : A64_VSLOT_RELEASE;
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
    uint64_t magic_le = 0ULL;
    (void)aos_a64_memcopy((uint8_t *)&magic_le, 8ULL, sec0, 8ULL, 8LL);
    if (a64_virtio_bind_blk_role(i, magic_le) != 0) {
      a64_virtio_clear_bindings();
      return -3;
    }
  }
  if (aos_a64_vio_check_topology((const uint8_t *)g_vslots, sizeof(g_vslots)) != 1LL) {
    a64_virtio_clear_bindings();
    return -4;
  }
  __atomic_store_n(&g_virtio_topology_ok, 1U, __ATOMIC_RELEASE);
  return 0;
}

/* Binds or unbinds an EL0 domain (slot, dom_gen) to VirtIO slot 0 (release blk) or slot 1 (net) and
 * updates its GICv3 SPI ownership. Slot 2 (AOSFLR1 floor) is permanently A64_OWNER_KERNEL. */
void a64_virtio_bind_owner(uint32_t slot_idx, int32_t owner_slot, uint64_t owner_gen) {
  int64_t intid = aos_a64_vio_owner_set((uint8_t *)g_vslots, sizeof(g_vslots),
                                        (int64_t)slot_idx, (int64_t)owner_slot, (int64_t)owner_gen);
  if (intid >= 32LL && intid < 96LL) {
    (void)a64_gicv3_bind_spi((uint32_t)intid, owner_slot);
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
  if (aos_a64_vio_mark_quar((uint8_t *)g_vslots, sizeof(g_vslots),
                            (uint8_t *)g_kblk_rings, sizeof(g_kblk_rings),
                            (int64_t)slot_idx) != 0LL) {
    __atomic_store_n(&g_stage1_dma_quarantined, 1U, __ATOMIC_SEQ_CST);
  }
}

/* Resets the Stage-1 release block device via hal_a64_virtio_reset_slot and scrubs the kernel-only
 * Stage-1 DMA aperture before handing off device ownership to blk_drv (40); never reuse a retired aperture. */
int a64_virtio_stage1_handoff_blk(void) {
  int64_t fl = (int64_t)((__atomic_load_n(&g_virtio_topology_ok, __ATOMIC_ACQUIRE) != 0U ? 1ULL : 0ULL) |
                         (__atomic_load_n(&g_stage1_dma_quarantined, __ATOMIC_ACQUIRE) != 0U ? 2ULL : 0ULL));
  if (aos_a64_vio_handoff_step((const uint8_t *)g_vslots, sizeof(g_vslots),
                               (uint8_t *)g_kblk_rings, sizeof(g_kblk_rings), fl) != 0LL) {
    return -1;
  }
  if (a64_vio_reset_slot(a64_virtio_mmio_ptr(g_vslots[A64_VSLOT_RELEASE].mmio_base)) != 0LL) {
    a64_virtio_reset_and_quarantine(A64_VSLOT_RELEASE);
    return -2;
  }
#ifdef A64_HOST_TEST
  g_host_release_resets++;
#else
  (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_DMA_STAGE1_PA), 8192ULL);
#endif
  return (int)aos_a64_vio_handoff_step((const uint8_t *)g_vslots, sizeof(g_vslots),
                                       (uint8_t *)g_kblk_rings, sizeof(g_kblk_rings), 4LL);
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
  uint64_t args[5] = {
    (uint64_t)slot_idx, (uint64_t)type, (uint64_t)len,
    (uint64_t)__atomic_load_n(&g_virtio_topology_ok, __ATOMIC_ACQUIRE),
    (uint64_t)__atomic_load_n(&g_stage1_dma_quarantined, __ATOMIC_ACQUIRE)
  };
  int64_t adm = aos_a64_vio_blk_xfer_check((const uint8_t *)g_vslots, sizeof(g_vslots),
                                           (const uint8_t *)g_kblk_rings, sizeof(g_kblk_rings),
                                           (const uint8_t *)args, sizeof(args));
  if (adm != 0LL) {
    return (int)adm;
  }
#ifdef A64_HOST_TEST
  int rc = (g_host_blk_fn != NULL) ? g_host_blk_fn(slot_idx, type, sector, buf, len) : -2;
#else
  a64_kblk_ring_t *ring = &g_kblk_rings[slot_idx];
  int rc = a64_virtio_v2_xfer_raw(g_vslots[slot_idx].mmio_base, ring->kernel_dma_pa, ring,
                                  type, sector, buf, len);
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
  uint64_t io[8] = { (uint64_t)caller_slot, (uint64_t)caller_dom_id, caller_gen, op, a1, a2, 0ULL, 0ULL };
  int64_t prc = aos_a64_vio_sys_admit_pre((const uint8_t *)g_doms, sizeof(g_doms),
                                          (const uint8_t *)g_vslots, sizeof(g_vslots),
                                          (uint8_t *)io, sizeof(io));
  if (prc != AOS_OK) {
    return prc;
  }
  int64_t admit_rc = hal_a64_virtio_io_admit((int64_t)caller_slot, (int64_t)op,
                                             (int64_t)io[2], (int64_t)io[3], (int64_t)io[4]);
  if (admit_rc != AOS_OK) {
    return admit_rc;
  }
  /* Enforce Region-3 sector bounds so a compromised blk_drv can never access Stage-1 or floor sectors. */
  if ((int64_t)io[6] != AOS_OK) {
    return (int64_t)io[6];
  }
  if (io[5] == 0ULL) {
    return AOS_OK;
  }
  uint32_t idx = (uint32_t)io[0];
  uint32_t want_dom_id = (uint32_t)io[1];
  a64_dom_t *d = &g_doms[caller_slot];
  a64_virtio_slot_t *s = &g_vslots[idx];

  /* Live 4 KiB sector read (and buffer validation on write) into caller-owned mapped RW non-exec
   * EL0 heap page using kernel bounce buffer + move_inflight_cnt pin + post-I/O PTE/PA recheck. */
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  uint64_t pre_io[7] = {
    (uint64_t)caller_slot, (uint64_t)want_dom_id, caller_gen,
    (uint64_t)(uint32_t)__atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE),
    __atomic_load_n(&s->owner_gen, __ATOMIC_ACQUIRE), op, a2
  };
  int64_t pre_rc = (d->l3_pt != NULL)
                     ? aos_a64_vio_sys_pre((uint8_t *)d, sizeof(*d), (const uint8_t *)d->l3_pt,
                                           A64_PG_SZ, (uint8_t *)pre_io, sizeof(pre_io))
                     : AOS_ESTALE;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
  if (pre_rc != AOS_OK || op == 3ULL) {
    return pre_rc;
  }
  uint64_t dst_pa = pre_io[0];

  a64_spin_lock(&g_vio_blk_lock);
  (void)aos_a64_memzero_u64(g_sys_blk_bounce, sizeof(g_sys_blk_bounce));
  int aborted_stale = (__atomic_load_n(&s->dma_quarantined, __ATOMIC_ACQUIRE) != 0U ||
                       __atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE) != (int32_t)caller_slot ||
                       __atomic_load_n(&s->owner_gen, __ATOMIC_ACQUIRE) != caller_gen) ? 1 : 0;
  int rc = -2;
  if (!aborted_stale) {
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

  int64_t final_rc = AOS_ESTALE;
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  static const uint8_t dummy_l3[1] = {0U};
  uint64_t post_io[8] = {
    (uint64_t)caller_slot, (uint64_t)want_dom_id, caller_gen,
    (uint64_t)(uint32_t)__atomic_load_n(&s->owner_slot, __ATOMIC_ACQUIRE),
    __atomic_load_n(&s->owner_gen, __ATOMIC_ACQUIRE), a2, dst_pa, (uint64_t)aborted_stale
  };
  if (aos_a64_vio_sys_post((uint8_t *)d, sizeof(*d),
                           d->l3_pt != NULL ? (const uint8_t *)d->l3_pt : dummy_l3,
                           d->l3_pt != NULL ? A64_PG_SZ : 0ULL,
                           (const uint8_t *)post_io, sizeof(post_io)) == 1LL) {
    final_rc = aos_a64_vio_finish_bounce((uint8_t *)(uintptr_t)A64_PA_TO_KVA(dst_pa), A64_PG_SZ,
                                         g_sys_blk_bounce, sizeof(g_sys_blk_bounce), (int64_t)rc);
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
  (void)aos_a64_memzero_u64(g_sys_blk_bounce, sizeof(g_sys_blk_bounce));
  a64_spin_unlock(&g_vio_blk_lock);
  return final_rc;
}
