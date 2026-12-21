/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 wrapper
 * delegating MMIO probing, role classification, reset/barrier/poll, split-virtqueue setup/xfer,
 * AOSH1-A64 topology checks, atomic flags/locks, and SYS_BLK_IO admission to MIR-verified Typed
 * Alien-S leaves (a64_hal_leaves.aln + a64_os_virtio_leaves.aln + a64_os_ipc_leaves.aln). */
#include "unified_a64.h"

#define A64_VIO_BLK_T_IN     0U
#define A64_VIO_BLK_T_OUT    1U
#define A64_VIO_BLK_T_FLUSH  4U

/* Compiled MIR-verified --strict-unpriv Typed Alien-S VirtIO/PTE leaves. */
extern int64_t aos_a64_vio_v2_queue_init(uint8_t *mmio, uint64_t mlen, uint8_t *dma,
                                         uint64_t dlen, uint8_t *ring, uint64_t rlen);
extern int64_t aos_a64_vio_v2_xfer(uint8_t *mmio, uint64_t mlen, uint8_t *dma,
                                   uint64_t dlen, uint8_t *ring, uint64_t rlen);
extern int64_t aos_a64_vio_v2_io_buf(uint8_t *dma, uint64_t dlen, uint8_t *buf,
                                     uint64_t blen, const uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_vio_ctl(uint8_t *ks, uint64_t klen, uint8_t *vio, uint64_t vlen,
                               int64_t op, int64_t arg);
extern int64_t aos_a64_vio_ops(uint8_t *ks, uint64_t klen, uint8_t *vio, uint64_t vlen,
                               uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_sys_admit_pre(const uint8_t *doms, uint64_t dlen, const uint8_t *vio,
                                         uint64_t vlen, uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_sys_pre(uint8_t *dom, uint64_t dlen, const uint8_t *l3,
                                   uint64_t llen, uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_sys_post(uint8_t *dom, uint64_t dlen, const uint8_t *l3,
                                    uint64_t llen, const uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_finish_bounce(uint8_t *dst, uint64_t dlen, const uint8_t *vio,
                                         uint64_t vlen, int64_t rc);

#define VIO_CTL(op, arg) \
  aos_a64_vio_ctl((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)&g_vio, sizeof(g_vio), (op), (arg))
#define VIO_OPS(io) \
  aos_a64_vio_ops((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)&g_vio, sizeof(g_vio), \
                  (uint8_t *)(io), sizeof(io))

_Static_assert(sizeof(a64_virtio_slot_t) == 48U && offsetof(a64_virtio_slot_t, mmio_base) == 0U &&
                 offsetof(a64_virtio_slot_t, intid) == 8U && offsetof(a64_virtio_slot_t, owner_slot) == 16U &&
                 offsetof(a64_virtio_slot_t, dma_quarantined) == 20U &&
                 offsetof(a64_virtio_slot_t, owner_gen) == 24U &&
                 sizeof(a64_blk_cand_t) == 16U && offsetof(a64_blk_cand_t, bound) == 12U &&
                 sizeof(a64_kblk_ring_t) == 24U && offsetof(a64_kblk_ring_t, kernel_dma_pa) == 16U &&
                 sizeof(a64_vio_state_t) == 4376U &&
                 offsetof(a64_vio_state_t, sys_blk_bounce) == 0U &&
                 offsetof(a64_vio_state_t, vslots) == 4096U &&
                 offsetof(a64_vio_state_t, kblk_rings) == 4240U &&
                 offsetof(a64_vio_state_t, blk_cands) == 4312U &&
                 A64_OWNER_KERNEL == -1 && A64_OWNER_NONE == -2,
               "VirtIO state/slot/cand/ring layouts must match a64_os_virtio_leaves.aln");

#ifdef A64_HOST_TEST
#define A64_VIO_VIS
#else
#define A64_VIO_VIS static
#endif

A64_VIO_VIS a64_vio_state_t g_vio __attribute__((aligned(4096))) = {
  .vslots = {
    { 0ULL, 0U, 2U, A64_OWNER_NONE,   0U, 0ULL, A64_DMA_BLK_PA,   1ULL },
    { 0ULL, 0U, 1U, A64_OWNER_NONE,   0U, 0ULL, A64_DMA_NET_PA,   1ULL },
    { 0ULL, 0U, 2U, A64_OWNER_KERNEL, 0U, 0ULL, A64_DMA_FLOOR_PA, 1ULL },
  },
  .kblk_rings = {
    { 0U, 0U, 0U, 0U, A64_DMA_STAGE1_PA },
    { 0U, 0U, 0U, 0U, 0ULL },
    { 0U, 0U, 0U, 0U, A64_DMA_FLOOR_PA },
  },
};

#ifdef A64_HOST_TEST
static a64_host_blk_fn_t g_host_blk_fn = NULL;
static a64_host_hook_fn_t g_host_sys_blk_hook = NULL;
uint8_t g_host_mmio_slots[A64_VIRTIO_SCAN_MAX][A64_VIRTIO_STRIDE];

void a64_host_virtio_set_sys_blk_hook(a64_host_hook_fn_t hook) {
  g_host_sys_blk_hook = hook;
}

void a64_host_virtio_set_blk_cb(a64_host_blk_fn_t fn) {
  g_host_blk_fn = fn;
  g_host_sys_blk_hook = NULL;
}

_Static_assert(sizeof(g_host_mmio_slots) == 16384U && sizeof(g_vio.vslots) == 144U &&
                 sizeof(g_vio.kblk_rings) == 72U && sizeof(g_vio.sys_blk_bounce) == 4096U,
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

/* Executes one synchronous VirtIO-Blk request (IN/OUT/FLUSH) via MIR-verified aos_a64_vio_v2_xfer.
 * Returns 0 on success, -3 on timeout/ring-id mismatch (caller MUST quarantine slot). */
static int a64_virtio_v2_xfer_raw(uint64_t phys_base, uint64_t dma_pa, a64_kblk_ring_t *ring,
                                  uint32_t type, uint64_t sector, uint8_t *buf, uint32_t len) {
  uint8_t *mmio = a64_virtio_mmio_ptr(phys_base);
  uint8_t *dma_kva = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(dma_pa);
  if (!ring->ready) {
    if (hal_a64_virtio_probe_slot(mmio, A64_VIRTIO_STRIDE) != 2LL) {
      return -1;
    }
    if (hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE) != 0LL) {
      return -2;
    }
    ring->kernel_dma_pa = dma_pa;
    int64_t irc = aos_a64_vio_v2_queue_init(mmio, A64_VIRTIO_STRIDE, dma_kva, 12288ULL,
                                            (uint8_t *)ring, sizeof(*ring));
    if (irc != 0LL) {
      (void)hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
      return (int)irc;
    }
  }
  static uint8_t dummy[1] = {0U};
  uint64_t meta[4] = { ((uint64_t)type << 32), (uint64_t)len, sector, dma_pa };
  uint8_t *bp = (buf != NULL) ? buf : dummy;
  uint64_t bl = (buf != NULL) ? (uint64_t)len : 0ULL;
  int64_t rc = aos_a64_vio_v2_io_buf(dma_kva, 12288ULL, bp, bl, (const uint8_t *)meta, sizeof(meta));
  rc = (rc == 0LL) ? aos_a64_vio_v2_xfer(mmio, A64_VIRTIO_STRIDE, dma_kva, 12288ULL,
                                         (uint8_t *)ring, sizeof(*ring)) : rc;
  if (rc == 0LL && type == A64_VIO_BLK_T_IN && len > 0U) {
    meta[0] |= 1ULL;
    rc = aos_a64_vio_v2_io_buf(dma_kva, 12288ULL, bp, bl, (const uint8_t *)meta, sizeof(meta));
  }
  return (int)rc;
}
#endif

static int64_t a64_vio_reset_slot(uint8_t *mmio) {
#ifdef A64_HOST_TEST
  if (g_kstate.host_inject_reset_fail) {
    return -2LL;
  }
#endif
  return hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
}

/* Probes QEMU virt MMIO slots via hal_a64_virtio_probe_slot, rejecting legacy v1 on blk/net,
 * binding net immediately and collecting block candidates for role binding. */
int a64_virtio_probe_all(void) {
  (void)VIO_CTL(A64_VIO_CTL_PROBE_INIT, 0LL);
  uint64_t pio[6] = { A64_VIO_OP_PROBE_STEP, 0ULL, 0ULL, 0ULL, 0ULL, 0ULL };
  for (uint32_t k = 0U; k < A64_VIRTIO_SCAN_MAX; k++) {
    uint64_t base = A64_VIRTIO_BASE + ((uint64_t)k * A64_VIRTIO_STRIDE);
    pio[1] = (uint64_t)hal_a64_virtio_probe_slot(a64_virtio_mmio_ptr(base), A64_VIRTIO_STRIDE);
    pio[2] = base;
    pio[3] = (uint64_t)(A64_INTID_BLK + k);
    int64_t act = VIO_OPS(pio);
    if (act == -2LL) {
      return -2;
    }
    if (act == 1LL && a64_gicv3_bind_spi((uint32_t)pio[3], (int32_t)pio[1]) != 0) {
      (void)VIO_CTL(A64_VIO_CTL_CLEAR, 0LL);
      return -4;
    }
  }
  g_kstate.blk_cand_cnt = pio[5];
  return (pio[4] != 0ULL && g_kstate.blk_cand_cnt >= 2ULL) ? 0 : -1;
}

/* Probes sector 0 of each discovered block candidate using kernel-only A64_DMA_STAGE1_PA,
 * binds roles via aos_a64_vio_bind_role_step, and verifies exact AOSH1-A64 topology/INTID match
 * BEFORE any Stage-1 or floor I/O proceeds. On any probe timeout, ring-ID mismatch, or reset
 * failure, permanently latches g_kstate.stage1_dma_quarantined = 1 so A64_DMA_STAGE1_PA is never reused. */
int a64_virtio_bind_all_roles(void) {
  int64_t pre = VIO_CTL(A64_VIO_CTL_BIND_PRE, 0LL);
  if (pre != 0LL) {
    return (int)pre;
  }
  for (uint32_t i = 0U; i < g_kstate.blk_cand_cnt; i++) {
    if (g_vio.blk_cands[i].bound) {
      continue;
    }
    if (KS_OP(A64_KS_OP_LOAD_ACQ, KS_S1_DMA_QUAR, 0LL) != 0LL) {
      (void)VIO_CTL(A64_VIO_CTL_CLEAR, 0LL);
      return -5;
    }
    uint64_t sec0[64];
    (void)aos_a64_memzero_u64((uint8_t *)sec0, sizeof(sec0));
#ifdef A64_HOST_TEST
    if (g_host_blk_fn == NULL) {
      (void)VIO_CTL(A64_VIO_CTL_CLEAR, 0LL);
      return -2;
    }
    uint32_t pslot = (g_vio.blk_cands[i].mmio_base == A64_FLOOR_MMIO_BASE)
                       ? A64_VSLOT_FLOOR
                       : A64_VSLOT_RELEASE;
    int rc = g_host_blk_fn(pslot, A64_VIO_BLK_T_IN, 0ULL, (uint8_t *)sec0, 512U);
#else
    a64_kblk_ring_t pring = { 0U, 0U, 0U, 0U, A64_DMA_STAGE1_PA };
    int rc = a64_virtio_v2_xfer_raw(g_vio.blk_cands[i].mmio_base, A64_DMA_STAGE1_PA, &pring,
                                    A64_VIO_BLK_T_IN, 0ULL, (uint8_t *)sec0, 512U);
#endif
    int64_t rrc = a64_vio_reset_slot(a64_virtio_mmio_ptr(g_vio.blk_cands[i].mmio_base));
    if (rc == -3 || rrc != 0LL) {
      (void)KS_OP(A64_KS_OP_STORE_REL, KS_S1_DMA_QUAR, 1LL);
      (void)VIO_CTL(A64_VIO_CTL_CLEAR, 0LL);
      return -2;
    }
    int64_t role = (rc == 0) ? hal_a64_virtio_role_classify((int64_t)sec0[0]) : -2LL;
    uint64_t meta[5] = {
      A64_VIO_OP_BIND_ROLE, (uint64_t)i, g_kstate.blk_cand_cnt, (uint64_t)role, 0ULL
    };
    int64_t intid = (role >= 0LL) ? VIO_OPS(meta) : -1LL;
    meta[4] = 1ULL;
    if (rc != 0 || role < 0LL || intid < 0LL ||
        a64_gicv3_bind_spi((uint32_t)intid, g_vio.vslots[(uint32_t)role].owner_slot) != 0 ||
        VIO_OPS(meta) != 0LL) {
      (void)VIO_CTL(A64_VIO_CTL_CLEAR, 0LL);
      return (rc != 0) ? -2 : -3;
    }
  }
  return (int)VIO_CTL(A64_VIO_CTL_BIND_POST, 0LL);
}

/* Binds or unbinds an EL0 domain (owner_slot, owner_gen) to VirtIO slot 0 (release blk) or slot 1 (net) and
 * updates its GICv3 SPI ownership. Slot 2 (AOSFLR1 floor) is permanently A64_OWNER_KERNEL. */
void a64_virtio_bind_owner(uint32_t slot_idx, int32_t owner_slot, uint64_t owner_gen) {
  uint64_t io[4] = {
    A64_VIO_OP_OWNER_SET, (uint64_t)slot_idx, (uint64_t)(int64_t)owner_slot, owner_gen
  };
  int64_t intid = VIO_OPS(io);
  if (intid >= 32LL && intid < 96LL) {
    (void)a64_gicv3_bind_spi((uint32_t)intid, owner_slot);
  }
}

/* Resets device (STATUS = 0, fence-seq, bounded poll) via hal_a64_virtio_reset_slot and PERMANENTLY
 * quarantines its DMA aperture (zero reuse). */
static void a64_virtio_reset_and_quarantine(uint32_t slot_idx) {
  if (slot_idx >= A64_VIRTIO_SLOTS) {
    return;
  }
  if (g_vio.vslots[slot_idx].mmio_base != 0ULL) {
    (void)a64_vio_reset_slot(a64_virtio_mmio_ptr(g_vio.vslots[slot_idx].mmio_base));
  }
  (void)VIO_CTL(A64_VIO_CTL_MARK_QUAR, (int64_t)slot_idx);
}

/* H3: Reset release VirtIO-Blk before EL0 handoff, zero the kernel-only Stage-1 DMA aperture
 * (A64_DMA_STAGE1_PA), and permanently prevent further direct kernel Stage-1 reads on slot 0. */
int a64_virtio_stage1_handoff_blk(void) {
  if (VIO_CTL(A64_VIO_CTL_HANDOFF_PRE, 0LL) != 0LL) {
    return -1;
  }
  if (a64_vio_reset_slot(a64_virtio_mmio_ptr(g_vio.vslots[A64_VSLOT_RELEASE].mmio_base)) != 0LL) {
    a64_virtio_reset_and_quarantine(A64_VSLOT_RELEASE);
    return -2;
  }
#ifdef A64_HOST_TEST
  g_kstate.host_release_resets++;
#else
  (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_DMA_STAGE1_PA), 12288ULL);
#endif
  return (int)VIO_CTL(A64_VIO_CTL_HANDOFF_FIN, 0LL);
}

int a64_virtio_slot_quarantined(uint32_t slot_idx) {
  return (int)VIO_CTL(A64_VIO_CTL_SLOT_QUAR, (int64_t)slot_idx);
}

int a64_virtio_stage1_dma_quarantined(void) {
  return (int)VIO_CTL(A64_VIO_CTL_S1_DMA_QUAR, 0LL);
}

int a64_virtio_topology_valid(void) {
  return (int)VIO_CTL(A64_VIO_CTL_TOPO_VALID, 0LL);
}

static int a64_virtio_blk_xfer(uint32_t slot_idx, uint32_t type, uint64_t sector, uint8_t *buf, uint32_t len) {
  uint64_t req[4] = { A64_VIO_OP_BLK_ADMIT, (uint64_t)slot_idx, (uint64_t)type, (uint64_t)len };
  int64_t adm = VIO_OPS(req);
  if (adm != 0LL) {
    return (int)adm;
  }
#ifdef A64_HOST_TEST
  int rc = (g_host_blk_fn != NULL) ? g_host_blk_fn(slot_idx, type, sector, buf, len) : -2;
#else
  a64_kblk_ring_t *ring = &g_vio.kblk_rings[slot_idx];
  int rc = a64_virtio_v2_xfer_raw(g_vio.vslots[slot_idx].mmio_base, ring->kernel_dma_pa,
                                  ring, type, sector, buf, len);
#endif
  if (rc == -3) {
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

/* EL1-mediated SYS_BLK_IO: enforces Region-3 sector bounds so a compromised blk_drv can never read
 * or overwrite signed boot slots or the floor device, pins EL0 heap page across bounce DMA, and
 * re-verifies ownership + PTE under FrameLock -> SchedLock before copying out. */
int64_t a64_virtio_sys_blk_io(uint32_t caller_slot, uint32_t caller_dom_id, uint64_t caller_gen,
                              uint64_t op, uint64_t a1, uint64_t a2) {
  uint64_t io[8] = { (uint64_t)caller_slot, (uint64_t)caller_dom_id, caller_gen, op, a1, a2, 0ULL, 0ULL };
  int64_t prc = aos_a64_vio_sys_admit_pre((const uint8_t *)g_doms, sizeof(g_doms),
                                          (const uint8_t *)&g_vio, sizeof(g_vio), (uint8_t *)io, sizeof(io));
  if (prc != AOS_OK) {
    return prc;
  }
  int64_t admit_rc = hal_a64_virtio_io_admit((int64_t)caller_slot, (int64_t)op,
                                             (int64_t)io[2], (int64_t)io[3], (int64_t)io[4]);
  if (admit_rc != AOS_OK || (int64_t)io[6] != AOS_OK) {
    return (admit_rc != AOS_OK) ? admit_rc : (int64_t)io[6];
  }
  if (io[5] == 0ULL) {
    return AOS_OK;
  }
  uint32_t idx = (uint32_t)io[0];
  a64_dom_t *d = &g_doms[caller_slot];
  uint64_t own[4] = { A64_VIO_OP_LOAD_OWNER, (uint64_t)idx, 0ULL, 0ULL };

  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_FRAME_LOCK, KS_SCHED_LOCK);
  (void)VIO_OPS(own);
  uint64_t pre_io[7] = { (uint64_t)caller_slot, io[1], caller_gen, own[2], own[3], op, a2 };
  int64_t pre_rc = (d->l3_pt != NULL)
                     ? aos_a64_vio_sys_pre((uint8_t *)d, sizeof(*d), (const uint8_t *)d->l3_pt,
                                           A64_PG_SZ, (uint8_t *)pre_io, sizeof(pre_io))
                     : AOS_ESTALE;
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, KS_FRAME_LOCK);
  if (pre_rc != AOS_OK || op == 3ULL) {
    return pre_rc;
  }
  uint64_t dst_pa = pre_io[0];
  uint64_t bmeta[4] = { A64_VIO_OP_BOUNCE_ENTER, (uint64_t)idx, (uint64_t)caller_slot, caller_gen };
  int64_t enter_rc = VIO_OPS(bmeta);
  int lock_held = (enter_rc >= 0LL);
  int64_t aborted = (enter_rc == 0LL) ? 0LL : 1LL;
  int rc = -2;
  if (aborted == 0LL) {
#ifdef A64_HOST_TEST
    rc = (g_host_blk_fn != NULL)
           ? g_host_blk_fn(A64_VSLOT_RELEASE, A64_VIO_BLK_T_IN, a1,
                           g_vio.sys_blk_bounce, (uint32_t)A64_PG_SZ)
           : -2;
    if (g_host_sys_blk_hook != NULL) {
      g_host_sys_blk_hook();
    }
#else
    a64_virtio_slot_t *s = &g_vio.vslots[idx];
    rc = a64_virtio_v2_xfer_raw(s->mmio_base, s->dma_pa, &g_vio.kblk_rings[A64_VSLOT_RELEASE],
                                A64_VIO_BLK_T_IN, a1, g_vio.sys_blk_bounce, (uint32_t)A64_PG_SZ);
#endif
    if (rc == -3) {
      a64_virtio_reset_and_quarantine(A64_VSLOT_RELEASE);
    }
  }
  int64_t final_rc = AOS_ESTALE;
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_FRAME_LOCK, KS_SCHED_LOCK);
  static const uint8_t dummy_l3[1] = {0U};
  (void)VIO_OPS(own);
  uint64_t post_io[8] = {
    (uint64_t)caller_slot, io[1], caller_gen, own[2], own[3], a2, dst_pa, (uint64_t)aborted
  };
  if (aos_a64_vio_sys_post((uint8_t *)d, sizeof(*d),
                           d->l3_pt != NULL ? (const uint8_t *)d->l3_pt : dummy_l3,
                           d->l3_pt != NULL ? A64_PG_SZ : 0ULL,
                           (const uint8_t *)post_io, sizeof(post_io)) == 1LL) {
    final_rc = aos_a64_vio_finish_bounce((uint8_t *)(uintptr_t)A64_PA_TO_KVA(dst_pa), A64_PG_SZ,
                                         (const uint8_t *)&g_vio, sizeof(g_vio), (int64_t)rc);
  }
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, KS_FRAME_LOCK);
  if (lock_held) {
    (void)VIO_CTL(A64_VIO_CTL_BOUNCE_EXIT, 0LL);
  }
  return final_rc;
}
