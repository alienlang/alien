/* Defensive VirtIO-MMIO v2 block device model for the AlienOS KVM microkernel VMM.
 *
 * Textual include intended for kvm_md_bench.c near the original VirtIO device routines.
 * Expects vmg (with vmg.mem), p16/p32/p64/g64, VQ_* offsets, kvm_md.h layout macros
 * (G_MEM_SIZE, G_VIRTIO, LEN_VIRTIO, G_VQ, LEN_VQ), <linux/kvm.h>, and C11 standard headers.
 *
 * Enforces:
 * - Strict 4-byte aligned MMIO within [G_VIRTIO, G_VIRTIO + LEN_VIRTIO) plus floor register 0x1f0.
 * - Fail-closed VirtIO 1.2 status lifecycle and feature negotiation (only VIRTIO_F_VERSION_1).
 * - Frozen feature registers after FEATURES_OK and frozen queue registers once QueueReady is armed.
 * - Power-of-two queue depth and modular uint16 avail wrap bounded by active queue depth.
 * - Dedicated VirtIO DMA aperture [G_VQ, G_VQ + LEN_VQ) partitioned into mutually disjoint
 *   control rings [VQ_DESC, VQ_AI), excluded driver metadata [VQ_AI, VQ_HDR) (covering VQ_AI and
 *   VQ_PA), and request data buffers [VQ_HDR, LEN_VQ), plus pairwise buffer/ring disjointness. */
#ifndef KVM_MD_VIRTIO_H
#define KVM_MD_VIRTIO_H

#define VIO_MAGIC          UINT32_C(0x74726976)
#define VIO_VERSION        UINT32_C(2)
#define VIO_DEVICE_BLK     UINT32_C(2)
#define VIO_VENDOR_ID      UINT32_C(0x4b4d4441)
#define VIO_QUEUE_MAX      UINT32_C(8)
#define VIO_DISK_SECTORS   UINT32_C(64)
#define VIO_SECTOR_SIZE    UINT32_C(512)
#define VIO_BLK_HDR_LEN    UINT32_C(16)
#define VIO_BLK_STATUS_LEN UINT32_C(1)
#define VIO_REG_FLOOR      UINT64_C(0x1f0)

#define VIO_STATUS_ACK         UINT32_C(1)
#define VIO_STATUS_DRIVER      UINT32_C(2)
#define VIO_STATUS_DRIVER_OK   UINT32_C(4)
#define VIO_STATUS_FEATURES_OK UINT32_C(8)
#define VIO_STATUS_NEEDS_RESET UINT32_C(64)
#define VIO_STATUS_FAILED      UINT32_C(128)
#define VIO_STATUS_DRIVER_MASK \
    (VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_DRIVER_OK | VIO_STATUS_FEATURES_OK | VIO_STATUS_FAILED)
#define VIO_STATUS_LIVE_MASK \
    (VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK | VIO_STATUS_DRIVER_OK)

#define VIO_DESC_F_NEXT  UINT16_C(1)
#define VIO_DESC_F_WRITE UINT16_C(2)
#define VIO_DESC_F_MASK  (VIO_DESC_F_NEXT | VIO_DESC_F_WRITE)

/* Dedicated DMA aperture and disjoint control / excluded-metadata / data extents. */
#define VIO_DMA_LO      ((uint64_t)(G_VQ))
#define VIO_DMA_HI      ((uint64_t)(G_VQ) + (uint64_t)(LEN_VQ))
#define VIO_CTRL_LO     (VIO_DMA_LO + (uint64_t)(VQ_DESC))
#define VIO_CTRL_HI     (VIO_DMA_LO + (uint64_t)(VQ_AI))
#define VIO_META_AI_LO  (VIO_DMA_LO + (uint64_t)(VQ_AI))
#define VIO_META_AI_LEN UINT64_C(4)
#define VIO_META_PA_LO  (VIO_DMA_LO + (uint64_t)(VQ_PA))
#define VIO_META_PA_LEN UINT64_C(8)
#define VIO_META_LO     (VIO_DMA_LO + (uint64_t)(VQ_AI))
#define VIO_META_HI     (VIO_DMA_LO + (uint64_t)(VQ_HDR))
#define VIO_DATA_LO     (VIO_DMA_LO + (uint64_t)(VQ_HDR))
#define VIO_DATA_HI     VIO_DMA_HI

_Static_assert((uint64_t)(G_VQ) + (uint64_t)(LEN_VQ) <= (uint64_t)(G_MEM_SIZE),
               "VirtIO DMA aperture must lie within guest RAM");
_Static_assert((uint64_t)(VQ_DESC) < (uint64_t)(VQ_AI), "VirtIO control region must precede VQ_AI");
_Static_assert((uint64_t)(VQ_AI) + 4 <= (uint64_t)(VQ_PA) && (uint64_t)(VQ_PA) + 8 <= (uint64_t)(VQ_HDR),
               "Driver metadata (VQ_AI, VQ_PA) must lie inside excluded metadata region before VQ_HDR");
_Static_assert((uint64_t)(VQ_HDR) + 16 <= (uint64_t)(VQ_STATUS) &&
                   (uint64_t)(VQ_STATUS) + 1 <= (uint64_t)(LEN_VQ),
               "VQ_HDR and VQ_STATUS must fit within dedicated data region");
_Static_assert((uint64_t)(VQ_WBUF) >= (uint64_t)(VQ_HDR) && (uint64_t)(VQ_WBUF) + 512 <= (uint64_t)(LEN_VQ) &&
                   (uint64_t)(VQ_RBUF) >= (uint64_t)(VQ_HDR) && (uint64_t)(VQ_RBUF) + 512 <= (uint64_t)(LEN_VQ),
               "VQ_WBUF and VQ_RBUF must fit within dedicated data region");
_Static_assert((uint64_t)(LEN_VIRTIO) >= VIO_REG_FLOOR + 4 && ((uint64_t)(LEN_VIRTIO) & 3u) == 0u,
               "MMIO floor register 0x1f0 must fit in 4-byte aligned LEN_VIRTIO");

typedef struct {
    uint32_t status, dfsel, drvsel, qsel, qnum, ready, isr;
    uint32_t drv_feat_lo, drv_feat_hi, drv_feat_bad_hi;
    uint8_t bad_features, feat_rejected, q_frozen;
    uint64_t desc, avail, used;
    uint16_t last_avail, used_idx;
    uint64_t requests;
    uint8_t disk[VIO_DISK_SECTORS * VIO_SECTOR_SIZE];
} Virtio;
static Virtio vio;
_Static_assert(offsetof(Virtio, requests) < offsetof(Virtio, disk),
               "vio_reset must clear vio.requests before each guest run");
/* Device-model refusals (fail-closed transitions, rejected feature sets, a driver-set FAILED) and total
 * completed requests since the VMM last prepared a guest run (not cleared by guest-initiated device resets). */
static uint64_t vio_faults;
static uint64_t vio_run_requests;

/* ---- Isolated validation helpers (pure / side-effect free) ---- */

/* True iff [addr, addr + len) is non-empty, does not wrap uint64_t, and lies within [lo, hi). */
static inline int vio_in_extent(uint64_t addr, uint64_t len, uint64_t lo, uint64_t hi) {
    if (len == 0 || lo > hi || addr < lo || addr > hi) return 0;
    return len <= hi - addr;
}

/* True iff half-open intervals [a0, a0 + n0) and [a1, a1 + n1) do not wrap and do not overlap. */
static inline int vio_extents_disjoint(uint64_t a0, uint64_t n0, uint64_t a1, uint64_t n1) {
    if (n0 == 0 || n1 == 0) return 1;
    if (n0 > UINT64_MAX - a0 || n1 > UINT64_MAX - a1) return 0;
    return (a0 + n0 <= a1) || (a1 + n1 <= a0);
}

/* True iff [addr, addr + len) does not overlap VQ_AI, VQ_PA, or the excluded driver metadata window. */
static inline int vio_meta_disjoint(uint64_t addr, uint64_t len) {
    return vio_extents_disjoint(addr, len, VIO_META_AI_LO, VIO_META_AI_LEN) &&
           vio_extents_disjoint(addr, len, VIO_META_PA_LO, VIO_META_PA_LEN) &&
           vio_extents_disjoint(addr, len, VIO_META_LO, VIO_META_HI - VIO_META_LO);
}

/* True iff [addr, addr + len) lies strictly inside the dedicated control extent (disjoint from metadata/data). */
static inline int vio_ctrl_extent_valid(uint64_t addr, uint64_t len) {
    return vio_in_extent(addr, len, 0, (uint64_t)G_MEM_SIZE) &&
           vio_in_extent(addr, len, VIO_DMA_LO, VIO_DMA_HI) &&
           vio_in_extent(addr, len, VIO_CTRL_LO, VIO_CTRL_HI) &&
           vio_meta_disjoint(addr, len) &&
           vio_extents_disjoint(addr, len, VIO_DATA_LO, VIO_DATA_HI - VIO_DATA_LO);
}

/* True iff [addr, addr + len) lies strictly inside the dedicated data extent (disjoint from control/metadata). */
static inline int vio_data_extent_valid(uint64_t addr, uint64_t len) {
    return vio_in_extent(addr, len, 0, (uint64_t)G_MEM_SIZE) &&
           vio_in_extent(addr, len, VIO_DMA_LO, VIO_DMA_HI) &&
           vio_in_extent(addr, len, VIO_DATA_LO, VIO_DATA_HI) &&
           vio_meta_disjoint(addr, len) &&
           vio_extents_disjoint(addr, len, VIO_CTRL_LO, VIO_CTRL_HI - VIO_CTRL_LO);
}

/* True iff qnum is a valid power-of-two VirtIO split queue depth within [1, VIO_QUEUE_MAX]. */
static inline int vio_qnum_valid(uint32_t qnum) {
    return qnum >= 1u && qnum <= VIO_QUEUE_MAX && (qnum & (qnum - 1u)) == 0u;
}

static inline uint64_t vio_desc_bytes(uint32_t qnum) { return UINT64_C(16) * (uint64_t)qnum; }
static inline uint64_t vio_avail_bytes(uint32_t qnum) { return UINT64_C(6) + UINT64_C(2) * (uint64_t)qnum; }
static inline uint64_t vio_used_bytes(uint32_t qnum) { return UINT64_C(6) + UINT64_C(8) * (uint64_t)qnum; }

/* Validates queue depth, VirtIO ring alignment, control-extent confinement, and pairwise disjointness. */
static int vio_rings_valid(uint32_t qnum, uint64_t desc, uint64_t avail, uint64_t used) {
    if (!vio_qnum_valid(qnum)) return 0;
    if ((desc & 15u) != 0u || (avail & 1u) != 0u || (used & 3u) != 0u) return 0;
    uint64_t dsz = vio_desc_bytes(qnum), asz = vio_avail_bytes(qnum), usz = vio_used_bytes(qnum);
    if (!vio_ctrl_extent_valid(desc, dsz) || !vio_ctrl_extent_valid(avail, asz) || !vio_ctrl_extent_valid(used, usz))
        return 0;
    return vio_extents_disjoint(desc, dsz, avail, asz) && vio_extents_disjoint(desc, dsz, used, usz) &&
           vio_extents_disjoint(avail, asz, used, usz);
}

/* True iff modular 16-bit available-ring advance is bounded by the active queue depth. */
static inline int vio_avail_pending_valid(uint16_t last_avail, uint16_t aidx, uint32_t qnum) {
    if (!vio_qnum_valid(qnum)) return 0;
    return (uint32_t)(uint16_t)(aidx - last_avail) <= qnum;
}

/* Validates a 3-buffer block request: lengths, dedicated data confinement, metadata exclusion, pairwise disjointness. */
static int vio_req_extents_valid(uint64_t a0, uint32_t l0, uint64_t a1, uint32_t l1, uint64_t a2, uint32_t l2) {
    if (l0 < VIO_BLK_HDR_LEN || l1 != VIO_SECTOR_SIZE || l2 < VIO_BLK_STATUS_LEN) return 0;
    if (!vio_data_extent_valid(a0, l0) || !vio_data_extent_valid(a1, l1) || !vio_data_extent_valid(a2, l2))
        return 0;
    return vio_extents_disjoint(a0, l0, a1, l1) && vio_extents_disjoint(a0, l0, a2, l2) &&
           vio_extents_disjoint(a1, l1, a2, l2);
}

/* Defense-in-depth check that request buffers are also explicitly disjoint from active ring extents. */
static int vio_req_disjoint_from_rings(uint64_t a0, uint32_t l0, uint64_t a1, uint32_t l1, uint64_t a2, uint32_t l2,
                                       uint32_t qnum, uint64_t desc, uint64_t avail, uint64_t used) {
    uint64_t dsz = vio_desc_bytes(qnum), asz = vio_avail_bytes(qnum), usz = vio_used_bytes(qnum);
    uint64_t ba[3] = {a0, a1, a2};
    uint64_t bl[3] = {l0, l1, l2};
    for (int k = 0; k < 3; ++k) {
        if (!vio_extents_disjoint(ba[k], bl[k], desc, dsz) || !vio_extents_disjoint(ba[k], bl[k], avail, asz) ||
            !vio_extents_disjoint(ba[k], bl[k], used, usz))
            return 0;
    }
    return 1;
}

/* Parses and validates a 3-descriptor virtio-blk chain (bounds, no cycles, allowed flags, buffer extents). */
static int vio_desc_chain_valid(uint32_t qnum, uint16_t head, const uint8_t *desc_p, uint64_t addr[3], uint32_t len[3],
                                uint16_t flags[3]) {
    if (!desc_p || !vio_qnum_valid(qnum)) return 0;
    uint16_t d = head, seen = 0u;
    for (int k = 0; k < 3; ++k) {
        if (d >= qnum || (seen & (uint16_t)(1u << d)) != 0u) return 0;
        seen |= (uint16_t)(1u << d);
        const uint8_t *de = desc_p + 16 * (uint64_t)d;
        memcpy(&addr[k], de, 8);
        memcpy(&len[k], de + 8, 4);
        memcpy(&flags[k], de + 12, 2);
        memcpy(&d, de + 14, 2);
        if ((flags[k] & ~VIO_DESC_F_MASK) != 0u || (k < 2) != ((flags[k] & VIO_DESC_F_NEXT) != 0u)) return 0;
    }
    if ((flags[0] & VIO_DESC_F_WRITE) != 0u || (flags[2] & VIO_DESC_F_WRITE) == 0u) return 0;
    return vio_req_extents_valid(addr[0], len[0], addr[1], len[1], addr[2], len[2]);
}

/* ---- Bounded DMA pointer helpers (never abort VMM on invalid GPA) ---- */

static inline uint8_t *vio_ctrl_ptr(uint64_t a, uint64_t n) {
    if (!vmg.mem || !vio_ctrl_extent_valid(a, n)) return NULL;
    return vmg.mem + a;
}

static inline uint8_t *vio_data_ptr(uint64_t a, uint64_t n) {
    if (!vmg.mem || !vio_data_extent_valid(a, n)) return NULL;
    return vmg.mem + a;
}

/* ---- Device lifecycle and fail-closed MMIO transport ---- */

/* Resets VirtIO transport and queue state while preserving the backing RAM disk image. */
static void vio_reset(void) { memset(&vio, 0, offsetof(Virtio, disk)); }

/* Enters fail-closed state: stops queue execution, freezes queue config, and sets DEVICE_NEEDS_RESET. */
static void vio_fail(void) {
    ++vio_faults;
    vio.ready = 0u;
    vio.q_frozen = 1u;
    vio.status |= VIO_STATUS_NEEDS_RESET;
}

static inline int vio_is_faulted(void) {
    return (vio.status & (VIO_STATUS_FAILED | VIO_STATUS_NEEDS_RESET)) != 0u || vio.feat_rejected != 0u;
}

static inline int vio_features_valid(void) {
    return vio.bad_features == 0u && vio.drv_feat_lo == 0u && vio.drv_feat_hi == 1u && vio.drv_feat_bad_hi == 0u;
}

static inline int vio_can_negotiate_features(void) {
    return !vio_is_faulted() &&
           (vio.status & (VIO_STATUS_ACK | VIO_STATUS_DRIVER)) == (VIO_STATUS_ACK | VIO_STATUS_DRIVER) &&
           (vio.status & (VIO_STATUS_FEATURES_OK | VIO_STATUS_DRIVER_OK)) == 0u;
}

static inline int vio_can_config_queue(void) {
    return !vio_is_faulted() && vio.qsel == 0u &&
           (vio.status & (VIO_STATUS_FEATURES_OK | VIO_STATUS_DRIVER_OK)) == VIO_STATUS_FEATURES_OK &&
           vio.ready == 0u && vio.q_frozen == 0u;
}

static void vio_write_driver_features(uint32_t v) {
    if (!vio_can_negotiate_features()) {
        if ((vio.status & VIO_STATUS_FEATURES_OK) == 0u) vio.bad_features = 1u;
        return;
    }
    if (vio.drvsel == 0u) {
        vio.drv_feat_lo = v;
    } else if (vio.drvsel == 1u) {
        vio.drv_feat_hi = v;
    } else if (v != 0u) {
        vio.drv_feat_bad_hi |= v;
    }
}

static void vio_write_status(uint32_t v) {
    if (v == 0u) {
        vio_reset();
        return;
    }
    if ((v & VIO_STATUS_FAILED) != 0u) {
        ++vio_faults;
        vio.ready = 0u;
        vio.q_frozen = 1u;
        vio.status |= VIO_STATUS_FAILED;
        if ((v & ~VIO_STATUS_DRIVER_MASK) != 0u) vio.status |= VIO_STATUS_NEEDS_RESET;
        return;
    }
    if (vio_is_faulted()) {
        vio_fail();
        return;
    }
    if ((v & ~VIO_STATUS_DRIVER_MASK) != 0u || (v & vio.status) != vio.status) {
        vio_fail();
        return;
    }
    if (v == vio.status) return;
    switch (v) {
    case VIO_STATUS_ACK:
        if (vio.status == 0u) {
            vio.status = v;
            return;
        }
        break;
    case VIO_STATUS_ACK | VIO_STATUS_DRIVER:
        if (vio.status == 0u || vio.status == VIO_STATUS_ACK) {
            vio.status = v;
            return;
        }
        break;
    case VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK:
        if (vio.status == (VIO_STATUS_ACK | VIO_STATUS_DRIVER)) {
            if (vio_features_valid()) {
                vio.status = v;
            } else {
                ++vio_faults;
                vio.feat_rejected = 1u; /* VirtIO 1.2: leave FEATURES_OK clear so driver observes rejection */
            }
            return;
        }
        break;
    case VIO_STATUS_LIVE_MASK:
        if (vio.status == (VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK) && vio.ready && vio.q_frozen) {
            vio.status = v;
            return;
        }
        break;
    default:
        break;
    }
    vio_fail();
}

static void vio_write_queue_ready(uint32_t v) {
    if (vio.qsel != 0u) return;
    if (vio_is_faulted() || (vio.status & VIO_STATUS_FEATURES_OK) == 0u) {
        if (v != 0u) vio_fail();
        return;
    }
    if (v == 0u) {
        if (vio.ready != 0u) {
            vio.ready = 0u;
            vio.q_frozen = 1u;
        }
        return;
    }
    if (v != 1u) {
        vio_fail();
        return;
    }
    if (vio.ready != 0u) return;
    if (vio.q_frozen != 0u || !vio_rings_valid(vio.qnum, vio.desc, vio.avail, vio.used)) {
        vio_fail();
        return;
    }
    vio.last_avail = 0u;
    vio.used_idx = 0u;
    vio.ready = 1u;
    vio.q_frozen = 1u;
}

/* Synchronously completes bounded newly available block requests on queue 0; fails closed on any violation. */
static void vio_notify(uint32_t qidx) {
    if (qidx != 0u || vio_is_faulted() || vio.ready == 0u || vio.status != VIO_STATUS_LIVE_MASK ||
        !vio_rings_valid(vio.qnum, vio.desc, vio.avail, vio.used)) {
        vio_fail();
        return;
    }
    uint8_t *desc_p = vio_ctrl_ptr(vio.desc, vio_desc_bytes(vio.qnum));
    uint8_t *avail_p = vio_ctrl_ptr(vio.avail, vio_avail_bytes(vio.qnum));
    uint8_t *used_p = vio_ctrl_ptr(vio.used, vio_used_bytes(vio.qnum));
    if (!desc_p || !avail_p || !used_p) {
        vio_fail();
        return;
    }
    uint16_t aidx = __atomic_load_n((const uint16_t *)(avail_p + 2), __ATOMIC_ACQUIRE);
    if (!vio_avail_pending_valid(vio.last_avail, aidx, vio.qnum)) {
        vio_fail();
        return;
    }
    uint16_t pending = (uint16_t)(aidx - vio.last_avail);
    uint32_t mask = vio.qnum - 1u;
    for (uint16_t step = 0; step < pending; ++step) {
        uint16_t head = 0u;
        memcpy(&head, avail_p + 4 + 2 * (uint64_t)(vio.last_avail & mask), 2);
        uint64_t addr[3];
        uint32_t len[3];
        uint16_t flags[3];
        if (!vio_desc_chain_valid(vio.qnum, head, desc_p, addr, len, flags) ||
            !vio_req_disjoint_from_rings(addr[0], len[0], addr[1], len[1], addr[2], len[2], vio.qnum, vio.desc,
                                         vio.avail, vio.used)) {
            vio_fail();
            return;
        }
        uint8_t *hdr_p = vio_data_ptr(addr[0], len[0]);
        uint8_t *buf_p = vio_data_ptr(addr[1], len[1]);
        uint8_t *st_p = vio_data_ptr(addr[2], len[2]);
        if (!hdr_p || !buf_p || !st_p) {
            vio_fail();
            return;
        }
        uint32_t type = 0u;
        uint64_t sector = 0u;
        memcpy(&type, hdr_p, 4);
        memcpy(&sector, hdr_p + 8, 8);
        uint8_t status = 0u;
        uint32_t used_len = 1u;
        if (sector >= VIO_DISK_SECTORS || type > 1u || (type == 1u) == ((flags[1] & VIO_DESC_F_WRITE) != 0u)) {
            status = 1u;
        } else if (type == 1u) {
            memcpy(vio.disk + (uint64_t)VIO_SECTOR_SIZE * sector, buf_p, VIO_SECTOR_SIZE);
        } else {
            memcpy(buf_p, vio.disk + (uint64_t)VIO_SECTOR_SIZE * sector, VIO_SECTOR_SIZE);
            used_len = VIO_SECTOR_SIZE + 1u;
        }
        *st_p = status;
        uint8_t *ue = used_p + 4 + 8 * (uint64_t)(vio.used_idx & mask);
        uint32_t id = head;
        memcpy(ue, &id, 4);
        memcpy(ue + 4, &used_len, 4);
        ++vio.used_idx;
        __atomic_store_n((uint16_t *)(used_p + 2), vio.used_idx, __ATOMIC_RELEASE);
        ++vio.last_avail;
        vio.isr |= 1u;
        ++vio.requests;
        ++vio_run_requests;
    }
}

/* Handles KVM_EXIT_MMIO for the VirtIO-MMIO v2 window [G_VIRTIO, G_VIRTIO + LEN_VIRTIO). */
static void vio_mmio(struct kvm_run *run) {
    if (!run) return;
    int in_window = run->mmio.phys_addr >= G_VIRTIO && run->mmio.phys_addr - G_VIRTIO < (uint64_t)LEN_VIRTIO;
    uint64_t off = in_window ? (run->mmio.phys_addr - G_VIRTIO) : (uint64_t)LEN_VIRTIO;
    if (!in_window || (off & 3u) != 0u || run->mmio.len != 4u) {
        if (!run->mmio.is_write) memset(run->mmio.data, 0, sizeof run->mmio.data);
        if (in_window) vio_fail();
        return;
    }
    uint32_t v = 0u;
    if (run->mmio.is_write) {
        if (off == VIO_REG_FLOOR) return; /* benchmark MMIO exit floor register */
        memcpy(&v, run->mmio.data, 4);
        switch (off) {
        case 0x14: vio.dfsel = v; break;
        case 0x20: vio_write_driver_features(v); break;
        case 0x24:
            if (vio_can_negotiate_features()) vio.drvsel = v;
            break;
        case 0x30: vio.qsel = v; break;
        case 0x38:
            if (vio_can_config_queue()) vio.qnum = v;
            break;
        case 0x44: vio_write_queue_ready(v); break;
        case 0x50: vio_notify(v); break;
        case 0x64: vio.isr &= ~v; break;
        case 0x70: vio_write_status(v); break;
        case 0x80:
            if (vio_can_config_queue()) vio.desc = (vio.desc & UINT64_C(0xffffffff00000000)) | (uint64_t)v;
            break;
        case 0x84:
            if (vio_can_config_queue()) vio.desc = (vio.desc & UINT64_C(0x00000000ffffffff)) | ((uint64_t)v << 32);
            break;
        case 0x90:
            if (vio_can_config_queue()) vio.avail = (vio.avail & UINT64_C(0xffffffff00000000)) | (uint64_t)v;
            break;
        case 0x94:
            if (vio_can_config_queue()) vio.avail = (vio.avail & UINT64_C(0x00000000ffffffff)) | ((uint64_t)v << 32);
            break;
        case 0xa0:
            if (vio_can_config_queue()) vio.used = (vio.used & UINT64_C(0xffffffff00000000)) | (uint64_t)v;
            break;
        case 0xa4:
            if (vio_can_config_queue()) vio.used = (vio.used & UINT64_C(0x00000000ffffffff)) | ((uint64_t)v << 32);
            break;
        default:
            break;
        }
        return;
    }
    switch (off) {
    case 0x00: v = VIO_MAGIC; break;
    case 0x04: v = VIO_VERSION; break;
    case 0x08: v = VIO_DEVICE_BLK; break;
    case 0x0c: v = VIO_VENDOR_ID; break;
    case 0x10: v = (vio.dfsel == 1u) ? 1u : 0u; break; /* VIRTIO_F_VERSION_1 */
    case 0x34: v = (vio.qsel == 0u) ? VIO_QUEUE_MAX : 0u; break;
    case 0x44: v = (vio.qsel == 0u) ? vio.ready : 0u; break;
    case 0x60: v = vio.isr; break;
    case 0x70: v = vio.status; break;
    case 0x100: v = VIO_DISK_SECTORS; break;
    default: v = 0u; break;
    }
    memcpy(run->mmio.data, &v, 4);
}

/* ---- Self-check using isolated validation helpers and benign MMIO/I/O cases ---- */

static void vio_sc_wr_raw(uint64_t addr, uint32_t len, uint32_t val) {
    struct kvm_run run;
    memset(&run, 0, sizeof run);
    run.mmio.phys_addr = addr;
    run.mmio.len = len;
    run.mmio.is_write = 1;
    uint32_t copy = len < 4u ? len : 4u;
    memcpy(run.mmio.data, &val, copy);
    vio_mmio(&run);
}

static uint32_t vio_sc_rd_raw(uint64_t addr, uint32_t len) {
    struct kvm_run run;
    memset(&run, 0, sizeof run);
    memset(run.mmio.data, 0xaa, sizeof run.mmio.data);
    run.mmio.phys_addr = addr;
    run.mmio.len = len;
    run.mmio.is_write = 0;
    vio_mmio(&run);
    uint32_t v = 0u;
    memcpy(&v, run.mmio.data, 4);
    return v;
}

static inline void vio_sc_wr(uint64_t off, uint32_t val) { vio_sc_wr_raw(G_VIRTIO + off, 4u, val); }
static inline uint32_t vio_sc_rd(uint64_t off) { return vio_sc_rd_raw(G_VIRTIO + off, 4u); }

/* Drives the stock benign VirtIO-MMIO initialization sequence up to DRIVER_OK. */
static int vio_sc_init_stock(void) {
    vio_sc_wr(0x70, 0u);
    if (vio_sc_rd(0x00) != VIO_MAGIC || vio_sc_rd(0x04) != VIO_VERSION || vio_sc_rd(0x08) != VIO_DEVICE_BLK ||
        vio_sc_rd(0x0c) != VIO_VENDOR_ID || vio_sc_rd(0x100) != VIO_DISK_SECTORS)
        return -1;
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER);
    vio_sc_wr(0x14, 1u);
    if ((vio_sc_rd(0x10) & 1u) == 0u) return -2;
    vio_sc_wr(0x24, 1u);
    vio_sc_wr(0x20, 1u);
    vio_sc_wr(0x24, 0u);
    vio_sc_wr(0x20, 0u);
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK);
    if ((vio_sc_rd(0x70) & VIO_STATUS_FEATURES_OK) == 0u) return -3;
    vio_sc_wr(0x30, 0u);
    if (vio_sc_rd(0x34) != VIO_QUEUE_MAX) return -4;
    vio_sc_wr(0x38, VIO_QUEUE_MAX);
    uint64_t pa = VIO_DMA_LO;
    vio_sc_wr(0x80, (uint32_t)(pa + VQ_DESC));
    vio_sc_wr(0x84, (uint32_t)((pa + VQ_DESC) >> 32));
    vio_sc_wr(0x90, (uint32_t)(pa + VQ_AVAIL));
    vio_sc_wr(0x94, (uint32_t)((pa + VQ_AVAIL) >> 32));
    vio_sc_wr(0xa0, (uint32_t)(pa + VQ_USED));
    vio_sc_wr(0xa4, (uint32_t)((pa + VQ_USED) >> 32));
    vio_sc_wr(0x44, 1u);
    if (vio_sc_rd(0x44) != 1u) return -5;
    vio_sc_wr(0x70, VIO_STATUS_LIVE_MASK);
    if (vio_sc_rd(0x70) != VIO_STATUS_LIVE_MASK) return -6;
    return 0;
}

/* Populates a benign 3-descriptor chain at desc slots 0..2 inside vmg.mem + G_VQ. */
static void vio_sc_fill_req(uint8_t *m, uint32_t type, uint64_t sector, uint64_t buf_off, uint16_t buf_flags) {
    uint64_t pa = VIO_DMA_LO;
    p32(m, pa + VQ_HDR, type);
    p32(m, pa + VQ_HDR + 4, 0u);
    p64(m, pa + VQ_HDR + 8, sector);
    p64(m, pa + VQ_DESC + 0, pa + VQ_HDR);
    p32(m, pa + VQ_DESC + 8, VIO_BLK_HDR_LEN);
    p16(m, pa + VQ_DESC + 12, VIO_DESC_F_NEXT);
    p16(m, pa + VQ_DESC + 14, 1u);
    p64(m, pa + VQ_DESC + 16, pa + buf_off);
    p32(m, pa + VQ_DESC + 24, VIO_SECTOR_SIZE);
    p16(m, pa + VQ_DESC + 28, buf_flags);
    p16(m, pa + VQ_DESC + 30, 2u);
    p64(m, pa + VQ_DESC + 32, pa + VQ_STATUS);
    p32(m, pa + VQ_DESC + 40, VIO_BLK_STATUS_LEN);
    p16(m, pa + VQ_DESC + 44, VIO_DESC_F_WRITE);
    p16(m, pa + VQ_DESC + 46, 0u);
    m[pa + VQ_STATUS] = 0xffu;
}

static int vio_sc_helpers(void) {
    /* Extent containment and overflow-safe disjointness. */
    if (!vio_in_extent(VIO_DMA_LO, LEN_VQ, VIO_DMA_LO, VIO_DMA_HI)) return -10;
    if (vio_in_extent(VIO_DMA_LO, 0, VIO_DMA_LO, VIO_DMA_HI)) return -11;
    if (vio_in_extent(VIO_DMA_HI - 1, 2, VIO_DMA_LO, VIO_DMA_HI)) return -12;
    if (vio_in_extent(UINT64_MAX - 8, 16, 0, UINT64_MAX)) return -13;
    if (!vio_extents_disjoint(VIO_DATA_LO, 16, VIO_DATA_LO + 16, 1)) return -14;
    if (vio_extents_disjoint(VIO_DATA_LO, 17, VIO_DATA_LO + 16, 1)) return -15;
    if (vio_extents_disjoint(UINT64_MAX - 4, 8, 0, 4)) return -16;

    /* Control / excluded driver metadata (VQ_AI, VQ_PA) / data partition checks. */
    if (!vio_ctrl_extent_valid(VIO_DMA_LO + VQ_DESC, 128) || !vio_ctrl_extent_valid(VIO_DMA_LO + VQ_USED, 70))
        return -17;
    if (vio_ctrl_extent_valid(VIO_META_AI_LO, 4) || vio_ctrl_extent_valid(VIO_META_PA_LO, 8) ||
        vio_ctrl_extent_valid(VIO_CTRL_HI - 4, 8) || vio_ctrl_extent_valid(VIO_DATA_LO, 16) ||
        vio_ctrl_extent_valid(0, 16))
        return -18;
    if (!vio_data_extent_valid(VIO_DMA_LO + VQ_HDR, 16) || !vio_data_extent_valid(VIO_DMA_LO + VQ_WBUF, 512))
        return -19;
    if (vio_data_extent_valid(VIO_META_AI_LO, 4) || vio_data_extent_valid(VIO_META_PA_LO, 8) ||
        vio_data_extent_valid(VIO_META_HI - 1, 16) || vio_data_extent_valid(VIO_CTRL_LO, 16) ||
        vio_data_extent_valid(VIO_DMA_HI - 8, 16))
        return -20;

    /* Ring validation: stock + smaller power-of-two depth vs invalid depth/alignment/overlap/metadata/bounds. */
    if (!vio_rings_valid(8u, VIO_DMA_LO + VQ_DESC, VIO_DMA_LO + VQ_AVAIL, VIO_DMA_LO + VQ_USED)) return -21;
    if (!vio_rings_valid(4u, VIO_DMA_LO, VIO_DMA_LO + 64, VIO_DMA_LO + 128)) return -22;
    if (vio_rings_valid(0u, VIO_DMA_LO, VIO_DMA_LO + 128, VIO_DMA_LO + 256) ||
        vio_rings_valid(3u, VIO_DMA_LO, VIO_DMA_LO + 128, VIO_DMA_LO + 256) ||
        vio_rings_valid(16u, VIO_DMA_LO, VIO_DMA_LO + 128, VIO_DMA_LO + 256))
        return -23;
    if (vio_rings_valid(8u, VIO_DMA_LO + 8, VIO_DMA_LO + 128, VIO_DMA_LO + 256) ||
        vio_rings_valid(8u, VIO_DMA_LO, VIO_DMA_LO + 129, VIO_DMA_LO + 256) ||
        vio_rings_valid(8u, VIO_DMA_LO, VIO_DMA_LO + 128, VIO_DMA_LO + 258))
        return -24;
    if (vio_rings_valid(8u, VIO_DMA_LO, VIO_DMA_LO + 120, VIO_DMA_LO + 256) ||
        vio_rings_valid(8u, VIO_DMA_LO, VIO_DMA_LO + 128, VIO_DMA_LO + 148) ||
        vio_rings_valid(8u, VIO_DMA_LO, VIO_DMA_LO + 128, VIO_META_AI_LO - 64) ||
        vio_rings_valid(8u, VIO_DMA_LO, VIO_DMA_LO + 128, VIO_META_PA_LO))
        return -25;

    /* Avail modular wrap bounded by queue depth. */
    if (!vio_avail_pending_valid(0u, 0u, 8u) || !vio_avail_pending_valid(0u, 8u, 8u) ||
        !vio_avail_pending_valid(65535u, 0u, 8u) || !vio_avail_pending_valid(65532u, 4u, 8u))
        return -26;
    if (vio_avail_pending_valid(0u, 9u, 8u) || vio_avail_pending_valid(65535u, 8u, 8u) ||
        vio_avail_pending_valid(10u, 9u, 8u) || vio_avail_pending_valid(0u, 5u, 4u))
        return -27;

    /* Request buffer extents and isolated descriptor chain validation (stack-local table). */
    if (!vio_req_extents_valid(VIO_DMA_LO + VQ_HDR, 16u, VIO_DMA_LO + VQ_WBUF, 512u, VIO_DMA_LO + VQ_STATUS, 1u) ||
        !vio_req_disjoint_from_rings(VIO_DMA_LO + VQ_HDR, 16u, VIO_DMA_LO + VQ_WBUF, 512u, VIO_DMA_LO + VQ_STATUS, 1u,
                                     8u, VIO_DMA_LO + VQ_DESC, VIO_DMA_LO + VQ_AVAIL, VIO_DMA_LO + VQ_USED))
        return -28;
    if (vio_req_disjoint_from_rings(VIO_DMA_LO + VQ_DESC, 16u, VIO_DMA_LO + VQ_WBUF, 512u, VIO_DMA_LO + VQ_STATUS, 1u,
                                    8u, VIO_DMA_LO + VQ_DESC, VIO_DMA_LO + VQ_AVAIL, VIO_DMA_LO + VQ_USED))
        return -33;
    if (vio_req_extents_valid(VIO_DMA_LO + VQ_HDR, 20u, VIO_DMA_LO + VQ_WBUF, 512u, VIO_DMA_LO + VQ_STATUS, 1u) ||
        vio_req_extents_valid(VIO_META_AI_LO, 16u, VIO_DMA_LO + VQ_WBUF, 512u, VIO_DMA_LO + VQ_STATUS, 1u) ||
        vio_req_extents_valid(VIO_DMA_LO + VQ_HDR, 16u, VIO_DMA_LO + VQ_WBUF, 512u, VIO_META_PA_LO, 1u) ||
        vio_req_extents_valid(VIO_DMA_LO + VQ_HDR, 16u, VIO_DMA_LO + VQ_WBUF, 512u, VIO_DMA_LO + VQ_WBUF + 16, 1u))
        return -29;

    uint8_t dt[8 * 16];
    memset(dt, 0, sizeof dt);
    uint64_t a[3];
    uint32_t l[3];
    uint16_t f[3];
    p64(dt, 0, VIO_DMA_LO + VQ_HDR);
    p32(dt, 8, 16u);
    p16(dt, 12, VIO_DESC_F_NEXT);
    p16(dt, 14, 1u);
    p64(dt, 16, VIO_DMA_LO + VQ_WBUF);
    p32(dt, 24, 512u);
    p16(dt, 28, VIO_DESC_F_NEXT);
    p16(dt, 30, 2u);
    p64(dt, 32, VIO_DMA_LO + VQ_STATUS);
    p32(dt, 40, 1u);
    p16(dt, 44, VIO_DESC_F_WRITE);
    p16(dt, 46, 0u);
    if (!vio_desc_chain_valid(8u, 0u, dt, a, l, f)) return -30;
    p16(dt, 28, (uint16_t)(VIO_DESC_F_NEXT | 4u)); /* unsupported INDIRECT flag bit */
    if (vio_desc_chain_valid(8u, 0u, dt, a, l, f)) return -31;
    p16(dt, 28, VIO_DESC_F_NEXT);
    p16(dt, 30, 0u); /* descriptor cycle 0 -> 1 -> 0 */
    if (vio_desc_chain_valid(8u, 0u, dt, a, l, f)) return -32;
    return 0;
}

static int vio_sc_status_and_freeze(void) {
    /* Floor register 0x1f0 accepted at reset without side effects. */
    vio_reset();
    vio_sc_wr(VIO_REG_FLOOR, 0u);
    if (vio_sc_rd(0x70) != 0u) return -40;

    /* Bad MMIO width/alignment/out-of-window fail closed and zero read buffer. */
    if (vio_sc_rd_raw(G_VIRTIO - 4, 4u) != 0u || vio_sc_rd_raw(G_VIRTIO + LEN_VIRTIO, 4u) != 0u) return -41;
    if (vio_sc_rd_raw(G_VIRTIO + 2, 4u) != 0u || (vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -42;
    vio_sc_wr(0x70, 0u);
    if (vio_sc_rd_raw(G_VIRTIO, 2u) != 0u || (vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -43;
    vio_sc_wr(0x70, 0u);

    /* Fail-closed status ordering and feature negotiation. */
    vio_sc_wr(0x70, VIO_STATUS_DRIVER); /* missing ACK */
    if ((vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -44;
    vio_sc_wr(0x70, 0u);

    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER);
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK); /* missing VERSION_1 */
    if ((vio_sc_rd(0x70) & VIO_STATUS_FEATURES_OK) != 0u) return -45;
    vio_sc_wr(0x70, VIO_STATUS_LIVE_MASK);
    if ((vio_sc_rd(0x70) & VIO_STATUS_DRIVER_OK) != 0u || (vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -46;
    vio_sc_wr(0x70, 0u);

    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER);
    vio_sc_wr(0x24, 1u);
    vio_sc_wr(0x20, 3u); /* VERSION_1 + unoffered bit */
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK);
    if ((vio_sc_rd(0x70) & VIO_STATUS_FEATURES_OK) != 0u) return -47;
    vio_sc_wr(0x70, 0u);

    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER);
    vio_sc_wr(0x70, VIO_STATUS_ACK); /* clearing DRIVER bit must fail closed */
    if ((vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -48;
    vio_sc_wr(0x70, 0u);

    /* FAILED status latches fail-closed and blocks QueueReady/DRIVER_OK until reset. */
    vio_sc_wr(0x70, VIO_STATUS_FAILED);
    if ((vio_sc_rd(0x70) & VIO_STATUS_FAILED) == 0u) return -55;
    vio_sc_wr(0x44, 1u);
    if (vio_sc_rd(0x44) != 0u) return -56;
    vio_sc_wr(0x70, 0u);

    /* QueueReady rejects non-boolean values and invalid ring placement touching VQ_AI. */
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER);
    vio_sc_wr(0x24, 1u);
    vio_sc_wr(0x20, 1u);
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK);
    vio_sc_wr(0x30, 0u);
    vio_sc_wr(0x38, VIO_QUEUE_MAX);
    vio_sc_wr(0x80, (uint32_t)(VIO_DMA_LO + VQ_DESC));
    vio_sc_wr(0x90, (uint32_t)(VIO_DMA_LO + VQ_AVAIL));
    vio_sc_wr(0xa0, (uint32_t)(VIO_META_AI_LO - 64)); /* spills into VQ_AI */
    vio_sc_wr(0x44, 1u);
    if (vio_sc_rd(0x44) != 0u || (vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -57;
    vio_sc_wr(0x70, 0u);

    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER);
    vio_sc_wr(0x24, 1u);
    vio_sc_wr(0x20, 1u);
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK);
    vio_sc_wr(0x30, 0u);
    vio_sc_wr(0x38, VIO_QUEUE_MAX);
    vio_sc_wr(0x80, (uint32_t)(VIO_DMA_LO + VQ_DESC));
    vio_sc_wr(0x90, (uint32_t)(VIO_DMA_LO + VQ_AVAIL));
    vio_sc_wr(0xa0, (uint32_t)(VIO_DMA_LO + VQ_USED));
    vio_sc_wr(0x44, 3u); /* non-boolean QueueReady value must not arm queue */
    if (vio_sc_rd(0x44) != 0u || (vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -58;
    vio_sc_wr(0x70, 0u);

    /* DRIVER_OK requires a ready queue in this single-queue device. */
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER);
    vio_sc_wr(0x24, 1u);
    vio_sc_wr(0x20, 1u);
    vio_sc_wr(0x70, VIO_STATUS_ACK | VIO_STATUS_DRIVER | VIO_STATUS_FEATURES_OK);
    vio_sc_wr(0x70, VIO_STATUS_LIVE_MASK);
    if ((vio_sc_rd(0x70) & (VIO_STATUS_NEEDS_RESET | VIO_STATUS_DRIVER_OK)) != VIO_STATUS_NEEDS_RESET) return -59;
    vio_sc_wr(0x70, 0u);

    /* Non-existent queue selection returns 0 max/ready and leaves queue 0 untouched. */
    if (vio_sc_init_stock() != 0) return -49;
    vio_sc_wr(0x30, 1u);
    if (vio_sc_rd(0x34) != 0u || vio_sc_rd(0x44) != 0u) return -50;
    vio_sc_wr(0x30, 0u);

    /* Frozen registers after FEATURES_OK and QueueReady = 1 must ignore mutation attempts. */
    uint32_t old_qnum = vio.qnum, old_fhi = vio.drv_feat_hi, old_flo = vio.drv_feat_lo;
    uint64_t old_desc = vio.desc, old_avail = vio.avail, old_used = vio.used;
    vio_sc_wr(0x24, 1u);
    vio_sc_wr(0x20, 0u);
    vio_sc_wr(0x38, 4u);
    vio_sc_wr(0x80, (uint32_t)(VIO_DMA_LO + 64));
    vio_sc_wr(0x84, 1u);
    vio_sc_wr(0x90, (uint32_t)(VIO_DMA_LO + 192));
    vio_sc_wr(0x94, 1u);
    vio_sc_wr(0xa0, (uint32_t)(VIO_DMA_LO + 320));
    vio_sc_wr(0xa4, 1u);
    if (vio.drv_feat_hi != old_fhi || vio.drv_feat_lo != old_flo || vio.qnum != old_qnum ||
        vio.desc != old_desc || vio.avail != old_avail || vio.used != old_used)
        return -51;

    /* Stopping queue with QueueReady = 0 stops execution and keeps registers frozen until reset. */
    vio_sc_wr(0x44, 0u);
    if (vio_sc_rd(0x44) != 0u) return -52;
    vio_sc_wr(0x80, (uint32_t)(VIO_DMA_LO + 64));
    if (vio.desc != old_desc) return -53;
    vio_sc_wr(0x44, 1u);
    if (vio_sc_rd(0x44) != 0u || (vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u) return -54;
    vio_sc_wr(0x70, 0u);
    return 0;
}

static int vio_sc_benign_io(uint8_t *m) {
    memset(m + G_VQ, 0, LEN_VQ);
    const uint32_t ai_sentinel = UINT32_C(0x13572468);
    p32(m, VIO_DMA_LO + VQ_AI, ai_sentinel);
    p64(m, VIO_DMA_LO + VQ_PA, VIO_DMA_LO);
    for (uint32_t i = 0; i < VIO_SECTOR_SIZE; ++i) m[VIO_DMA_LO + VQ_WBUF + i] = (uint8_t)((i * 13u + 5u) & 0xffu);
    if (vio_sc_init_stock() != 0) return -60;
    vio_sc_wr(VIO_REG_FLOOR, 0u); /* floor write while live stays clean */

    /* Benign write to sector 0. */
    vio_sc_fill_req(m, 1u, 0u, VQ_WBUF, VIO_DESC_F_NEXT);
    p16(m, VIO_DMA_LO + VQ_AVAIL + 4, 0u);
    p16(m, VIO_DMA_LO + VQ_AVAIL + 2, 1u);
    vio_sc_wr(0x50, 0u);
    if (vio_sc_rd(0x60) != 1u || m[VIO_DMA_LO + VQ_STATUS] != 0u) return -61;
    vio_sc_wr(0x64, 1u);
    if (vio_sc_rd(0x60) != 0u) return -62;
    uint16_t uidx = 0u;
    uint32_t ulen = 0u;
    memcpy(&uidx, m + VIO_DMA_LO + VQ_USED + 2, 2);
    memcpy(&ulen, m + VIO_DMA_LO + VQ_USED + 8, 4);
    if (uidx != 1u || ulen != 1u) return -63;

    /* Benign read-back from sector 0 into VQ_RBUF. */
    vio_sc_fill_req(m, 0u, 0u, VQ_RBUF, (uint16_t)(VIO_DESC_F_NEXT | VIO_DESC_F_WRITE));
    p16(m, VIO_DMA_LO + VQ_AVAIL + 6, 0u);
    p16(m, VIO_DMA_LO + VQ_AVAIL + 2, 2u);
    vio_sc_wr(0x50, 0u);
    if (m[VIO_DMA_LO + VQ_STATUS] != 0u || memcmp(m + VIO_DMA_LO + VQ_WBUF, m + VIO_DMA_LO + VQ_RBUF, VIO_SECTOR_SIZE) != 0)
        return -64;
    memcpy(&uidx, m + VIO_DMA_LO + VQ_USED + 2, 2);
    memcpy(&ulen, m + VIO_DMA_LO + VQ_USED + 16, 4);
    if (uidx != 2u || ulen != VIO_SECTOR_SIZE + 1u) return -65;

    /* Out-of-range sector and direction mismatch report VIRTIO_BLK_S_IOERR (1) without failing transport. */
    vio_sc_fill_req(m, 0u, VIO_DISK_SECTORS, VQ_RBUF, (uint16_t)(VIO_DESC_F_NEXT | VIO_DESC_F_WRITE));
    p16(m, VIO_DMA_LO + VQ_AVAIL + 8, 0u);
    p16(m, VIO_DMA_LO + VQ_AVAIL + 2, 3u);
    vio_sc_wr(0x50, 0u);
    if (m[VIO_DMA_LO + VQ_STATUS] != 1u || vio_sc_rd(0x70) != VIO_STATUS_LIVE_MASK) return -66;

    vio_sc_fill_req(m, 1u, 0u, VQ_WBUF, (uint16_t)(VIO_DESC_F_NEXT | VIO_DESC_F_WRITE)); /* write w/ WRITE flag */
    p16(m, VIO_DMA_LO + VQ_AVAIL + 10, 0u);
    p16(m, VIO_DMA_LO + VQ_AVAIL + 2, 4u);
    vio_sc_wr(0x50, 0u);
    if (m[VIO_DMA_LO + VQ_STATUS] != 1u || vio_sc_rd(0x70) != VIO_STATUS_LIVE_MASK) return -69;

    /* Spurious doorbell (pending == 0) is a benign no-op. */
    uint64_t reqs_before = vio.requests;
    vio_sc_wr(0x50, 0u);
    if (vio.requests != reqs_before || vio_sc_rd(0x70) != VIO_STATUS_LIVE_MASK) return -70;

    /* Benign uint16_t avail wraparound across 65535 -> 0 (pending == 1 <= depth). */
    vio.last_avail = 65535u;
    vio.used_idx = 65535u;
    vio_sc_fill_req(m, 0u, 0u, VQ_RBUF, (uint16_t)(VIO_DESC_F_NEXT | VIO_DESC_F_WRITE));
    p16(m, VIO_DMA_LO + VQ_AVAIL + 4 + 2 * 7, 0u);
    p16(m, VIO_DMA_LO + VQ_AVAIL + 2, 0u);
    vio_sc_wr(0x50, 0u);
    memcpy(&uidx, m + VIO_DMA_LO + VQ_USED + 2, 2);
    if (m[VIO_DMA_LO + VQ_STATUS] != 0u || uidx != 0u || vio.last_avail != 0u) return -67;

    /* Avail advance exceeding queue depth fails closed without modifying used ring or disk. */
    reqs_before = vio.requests;
    p16(m, VIO_DMA_LO + VQ_AVAIL + 2, (uint16_t)(vio.last_avail + VIO_QUEUE_MAX + 1u));
    vio_sc_wr(0x50, 0u);
    if (vio.requests != reqs_before || vio_sc_rd(0x44) != 0u ||
        (vio_sc_rd(0x70) & VIO_STATUS_NEEDS_RESET) == 0u)
        return -71;

    /* Driver metadata (VQ_AI, VQ_PA) remained untouched throughout device operation. */
    uint32_t ai_now = 0u;
    memcpy(&ai_now, m + VIO_DMA_LO + VQ_AI, 4);
    if (ai_now != ai_sentinel || g64(m, VIO_DMA_LO + VQ_PA) != VIO_DMA_LO) return -68;
    return 0;
}

/* Self-check for VirtIO validation helpers and benign MMIO/I/O paths. Requires vmg.mem initialized;
 * preserves guest G_VQ and disk contents, and leaves vio reset and ready for guest_prepare/vio_reset. */
static __attribute__((unused)) int vio_selfcheck(void) {
    if (!vmg.mem) return -1;
    uint8_t *saved_vq = (uint8_t *)malloc(LEN_VQ);
    if (!saved_vq) return -2;
    uint8_t saved_sec0[VIO_SECTOR_SIZE];
    memcpy(saved_vq, vmg.mem + G_VQ, LEN_VQ);
    memcpy(saved_sec0, vio.disk, sizeof saved_sec0);

    int rc = vio_sc_helpers();
    if (rc == 0) rc = vio_sc_status_and_freeze();
    if (rc == 0) rc = vio_sc_benign_io(vmg.mem);

    memcpy(vio.disk, saved_sec0, sizeof saved_sec0);
    memcpy(vmg.mem + G_VQ, saved_vq, LEN_VQ);
    free(saved_vq);
    vio_reset();
    vio_faults = 0;
    vio_run_requests = 0;
    return rc;
}

#endif
