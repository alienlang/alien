/* Private host header for kvm_boot.c: VirtIO-MMIO modern v2 block device.
 *
 * Implements a single split virtqueue (queue 0, max size 8) VirtIO 1.0+ block
 * device in one 512-byte slot of the 4 KiB MMIO aperture at guest physical
 * address 0xfeb00000, offering VIRTIO_F_VERSION_1 only. Supports
 * VIRTIO_BLK_T_IN and VIRTIO_BLK_T_OUT with 512-byte or 4096-byte transfers,
 * full DMA pointer and LBA validation against guest RAM and backing disk
 * capacity, automatic 1 MiB sizing of empty disk files, and fdatasync() on
 * every write. Even slots without the device read as empty windows and odd ones
 * as a virtio-net decoy; a write to either, or to the device before the driver
 * has read MagicValue, Version and DeviceID, is a fatal VMM error.
 */
#ifndef ALIEN_OS_KVM_BOOT_VIRTIO_H
#define ALIEN_OS_KVM_BOOT_VIRTIO_H

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/virtio_blk.h>
#include <linux/virtio_config.h>
#include <linux/virtio_ids.h>
#include <linux/virtio_mmio.h>
#include <linux/virtio_ring.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define VBLK_MMIO_BASE UINT64_C(0xfeb00000)
#define VBLK_MMIO_SIZE UINT64_C(0x1000)
#define VBLK_MAGIC UINT32_C(0x74726976) /* "virt" */
#define VBLK_VERSION UINT32_C(2)
#define VBLK_VENDOR_ID UINT32_C(0x414c494e)
#define VBLK_QUEUE_MAX UINT32_C(8)
#define VBLK_SECTOR_SIZE UINT64_C(512)
#define VBLK_DEFAULT_DISK_SIZE (UINT64_C(1024) * UINT64_C(1024)) /* 1 MiB */
#define VBLK_CONFIG_SIZE UINT64_C(64)
#define VBLK_SLOT_SIZE UINT64_C(0x200)
#define VBLK_IDENT_READS 7u /* MagicValue, Version and DeviceID bits */

#define VBLK_STATUS_FEAT_READY \
    (VIRTIO_CONFIG_S_ACKNOWLEDGE | VIRTIO_CONFIG_S_DRIVER | VIRTIO_CONFIG_S_FEATURES_OK)
#define VBLK_STATUS_LIVE (VBLK_STATUS_FEAT_READY | VIRTIO_CONFIG_S_DRIVER_OK)
#define VBLK_STATUS_DRIVER_MASK (VBLK_STATUS_LIVE | VIRTIO_CONFIG_S_FAILED)

_Static_assert(VBLK_QUEUE_MAX <= 64u, "virtio descriptor visited mask capacity");

typedef struct {
    int disk_fd;
    uint64_t disk_size;
    uint64_t capacity_sectors;
    uint8_t *ram;
    uint64_t ram_size;
    void (*mark_host_dirty)(void *, uint64_t, size_t);
    void *dirty_ctx;

    uint32_t device_features_sel;
    uint32_t driver_features_sel;
    uint32_t driver_features_lo;
    uint32_t driver_features_hi;
    uint32_t status;
    uint32_t interrupt_status;

    uint32_t queue_sel;
    uint32_t queue_num;
    uint32_t queue_ready;
    uint64_t desc_addr;
    uint64_t avail_addr;
    uint64_t used_addr;
    uint16_t last_avail_idx;
    uint16_t used_idx;

    /* Survive guest device reset: disk policy, identification state and test-only quirks. */
    int read_only;
    uint32_t ident_reads;
    unsigned slot;
    int legacy_used_len;
    int stall; /* 0 disables; N > 0 stalls after permitting N - 1 notifications. */
    int stall_pending;
    unsigned stall_resets;
} VirtioBlk;

static inline uint16_t vblk_rd16(const uint8_t *p) {
    uint16_t v;
    memcpy(&v, p, sizeof v);
    return v;
}

static inline uint32_t vblk_rd32(const uint8_t *p) {
    uint32_t v;
    memcpy(&v, p, sizeof v);
    return v;
}

static inline uint64_t vblk_rd64(const uint8_t *p) {
    uint64_t v;
    memcpy(&v, p, sizeof v);
    return v;
}

static inline void vblk_wr16(uint8_t *p, uint16_t v) { memcpy(p, &v, sizeof v); }
static inline void vblk_wr32(uint8_t *p, uint32_t v) { memcpy(p, &v, sizeof v); }
static inline void vblk_wr64(uint8_t *p, uint64_t v) { memcpy(p, &v, sizeof v); }

static inline int vblk_ram_range_ok(uint64_t ram_size, uint64_t addr, uint64_t len) {
    return len > 0 && addr <= ram_size && len <= ram_size - addr;
}

static inline int vblk_ranges_overlap(uint64_t a0, uint64_t alen, uint64_t b0, uint64_t blen) {
    if (alen == 0u || blen == 0u) return 0;
    return (a0 < b0) ? ((b0 - a0) < alen) : ((a0 - b0) < blen);
}

static int vblk_overlaps_ring(const VirtioBlk *vb, uint64_t addr, uint64_t len) {
    uint64_t desc_sz = (uint64_t)vb->queue_num * 16u;
    uint64_t avail_sz = 4u + (uint64_t)vb->queue_num * 2u;
    uint64_t used_sz = 4u + (uint64_t)vb->queue_num * 8u;
    return vblk_ranges_overlap(addr, len, vb->desc_addr, desc_sz) ||
           vblk_ranges_overlap(addr, len, vb->avail_addr, avail_sz) ||
           vblk_ranges_overlap(addr, len, vb->used_addr, used_sz);
}

/* O_NONBLOCK lets a FIFO reach the regular-file check instead of blocking open(); it is cleared again before any
 * disk I/O, so the regular-file reads and writes below keep their blocking semantics. */
static int vblk_open_disk(const char *path, int read_only, int *out_fd, uint64_t *out_size) {
    int flags = read_only ? O_RDONLY : O_RDWR | O_CREAT;
    int fd = open(path, flags | O_CLOEXEC | O_NONBLOCK, 0644);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open disk '%s': %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0) {
        fprintf(stderr, "kvm_boot: fstat disk '%s': %s\n", path, strerror(errno));
        close(fd);
        return -1;
    }
    if (!S_ISREG(st.st_mode)) {
        fprintf(stderr, "kvm_boot: disk '%s' is not a regular file\n", path);
        close(fd);
        return -1;
    }
    int fl = fcntl(fd, F_GETFL);
    if (fl < 0 || fcntl(fd, F_SETFL, fl & ~O_NONBLOCK) != 0) {
        fprintf(stderr, "kvm_boot: fcntl disk '%s': %s\n", path, strerror(errno));
        close(fd);
        return -1;
    }
    uint64_t sz = (uint64_t)st.st_size;
    if (st.st_size < 0) {
        fprintf(stderr, "kvm_boot: disk '%s' has negative size\n", path);
        close(fd);
        return -1;
    }
    if (sz == 0 && !read_only) {
        int rc;
        do {
            rc = ftruncate(fd, (off_t)VBLK_DEFAULT_DISK_SIZE);
        } while (rc < 0 && errno == EINTR);
        if (rc != 0) {
            fprintf(stderr, "kvm_boot: ftruncate disk '%s' to 1 MiB: %s\n", path, strerror(errno));
            close(fd);
            return -1;
        }
        sz = VBLK_DEFAULT_DISK_SIZE;
    }
    if (sz < VBLK_SECTOR_SIZE || (sz % VBLK_SECTOR_SIZE) != 0) {
        fprintf(stderr, "kvm_boot: disk '%s' size must be a non-zero multiple of 512 bytes\n", path);
        close(fd);
        return -1;
    }
    *out_fd = fd;
    *out_size = sz;
    return 0;
}

static void vblk_reset(VirtioBlk *vb) {
    vb->device_features_sel = 0;
    vb->driver_features_sel = 0;
    vb->driver_features_lo = 0;
    vb->driver_features_hi = 0;
    vb->status = 0;
    vb->interrupt_status = 0;
    vb->queue_sel = 0;
    vb->queue_num = 0;
    vb->queue_ready = 0;
    vb->desc_addr = 0;
    vb->avail_addr = 0;
    vb->used_addr = 0;
    vb->last_avail_idx = 0;
    vb->used_idx = 0;
}

static void vblk_init(VirtioBlk *vb, int disk_fd, uint64_t disk_size, uint8_t *ram, uint64_t ram_size,
                      int read_only) {
    /* Also resets descriptor addresses/indices, queue-ready, interrupts and stall state. */
    memset(vb, 0, sizeof *vb);
    vb->disk_fd = disk_fd;
    vb->read_only = read_only;
    vb->disk_size = disk_size;
    vb->capacity_sectors = disk_size / VBLK_SECTOR_SIZE;
    vb->ram = ram;
    vb->ram_size = ram_size;
}

static int vblk_pread_all(int fd, uint8_t *buf, size_t len, uint64_t off) {
    size_t done = 0;
    while (done < len) {
        ssize_t n = pread(fd, buf + done, len - done, (off_t)(off + done));
        if (n < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (n == 0) return -1;
        done += (size_t)n;
    }
    return 0;
}

static int vblk_pwrite_all(int fd, const uint8_t *buf, size_t len, uint64_t off) {
    size_t done = 0;
    while (done < len) {
        ssize_t n = pwrite(fd, buf + done, len - done, (off_t)(off + done));
        if (n < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (n == 0) return -1;
        done += (size_t)n;
    }
    return 0;
}

static int vblk_fdatasync_all(int fd) {
    int rc;
    do {
        rc = fdatasync(fd);
    } while (rc < 0 && errno == EINTR);
    return rc == 0 ? 0 : -1;
}

static int vblk_validate_queue(const VirtioBlk *vb) {
    if ((vb->status & VBLK_STATUS_FEAT_READY) != VBLK_STATUS_FEAT_READY) return 0;
    if ((vb->status & (VIRTIO_CONFIG_S_NEEDS_RESET | VIRTIO_CONFIG_S_FAILED)) != 0u) return 0;
    if (vb->queue_num == 0 || vb->queue_num > VBLK_QUEUE_MAX) return 0;
    if ((vb->queue_num & (vb->queue_num - 1u)) != 0) return 0;
    if ((vb->desc_addr & 15u) != 0 || (vb->avail_addr & 1u) != 0 || (vb->used_addr & 3u) != 0) return 0;

    uint64_t desc_sz = (uint64_t)vb->queue_num * 16u;
    uint64_t avail_sz = 4u + (uint64_t)vb->queue_num * 2u;
    uint64_t used_sz = 4u + (uint64_t)vb->queue_num * 8u;
    if (!vblk_ram_range_ok(vb->ram_size, vb->desc_addr, desc_sz) ||
        !vblk_ram_range_ok(vb->ram_size, vb->avail_addr, avail_sz) ||
        !vblk_ram_range_ok(vb->ram_size, vb->used_addr, used_sz)) {
        return 0;
    }
    if (vblk_ranges_overlap(vb->desc_addr, desc_sz, vb->avail_addr, avail_sz) ||
        vblk_ranges_overlap(vb->desc_addr, desc_sz, vb->used_addr, used_sz) ||
        vblk_ranges_overlap(vb->avail_addr, avail_sz, vb->used_addr, used_sz)) {
        return 0;
    }
    return 1;
}

typedef struct {
    uint64_t addr;
    uint32_t len;
    uint16_t flags;
    uint16_t next;
} VblkDesc;

static VblkDesc vblk_load_desc(const VirtioBlk *vb, uint16_t idx) {
    const uint8_t *p = vb->ram + vb->desc_addr + (uint64_t)idx * 16u;
    VblkDesc d;
    d.addr = vblk_rd64(p + 0);
    d.len = vblk_rd32(p + 8);
    d.flags = vblk_rd16(p + 12);
    d.next = vblk_rd16(p + 14);
    return d;
}

static inline void vblk_mark_dirty(const VirtioBlk *vb, uint64_t addr, size_t len) {
    if (vb->mark_host_dirty) vb->mark_host_dirty(vb->dirty_ctx, addr, len);
}

static void vblk_push_used(VirtioBlk *vb, uint16_t head, uint32_t written_len) {
    uint64_t slot = vb->used_addr + 4u + (uint64_t)(vb->used_idx % vb->queue_num) * 8u;
    vblk_mark_dirty(vb, slot, 8u);
    vblk_mark_dirty(vb, vb->used_addr + 2u, 2u);
    vblk_wr32(vb->ram + slot + 0, (uint32_t)head);
    vblk_wr32(vb->ram + slot + 4, written_len);
    __atomic_thread_fence(__ATOMIC_RELEASE);
    vb->used_idx = (uint16_t)(vb->used_idx + 1u);
    vblk_wr16(vb->ram + vb->used_addr + 2u, vb->used_idx);
    vb->interrupt_status |= VIRTIO_MMIO_INT_VRING;
}

/* Legacy transports leave the status byte out of used.len (exercised by --blk-legacy-used). */
static uint32_t vblk_used_len(const VirtioBlk *vb, uint32_t written_len) {
    return vb->legacy_used_len ? written_len - 1u : written_len;
}

static int vblk_exec_chain(VirtioBlk *vb, uint16_t head) {
    VblkDesc chain[VBLK_QUEUE_MAX];
    uint32_t count = 0;
    uint64_t visited = 0;
    uint16_t idx = head;

    for (;;) {
        if (idx >= vb->queue_num) return -1;
        uint64_t bit = UINT64_C(1) << idx;
        if ((visited & bit) != 0 || count >= vb->queue_num) return -1;
        visited |= bit;
        VblkDesc d = vblk_load_desc(vb, idx);
        if ((d.flags & VRING_DESC_F_INDIRECT) != 0) return -1;
        chain[count++] = d;
        if ((d.flags & VRING_DESC_F_NEXT) == 0) break;
        idx = d.next;
    }

    if (count < 2u) return -1;
    const VblkDesc *st_desc = &chain[count - 1u];
    if ((st_desc->flags & VRING_DESC_F_WRITE) == 0 || st_desc->len != 1u ||
        !vblk_ram_range_ok(vb->ram_size, st_desc->addr, 1u) ||
        vblk_overlaps_ring(vb, st_desc->addr, 1u)) {
        return -1;
    }

    vblk_mark_dirty(vb, st_desc->addr, 1u); /* Every path below writes status. */
    uint8_t *status_ptr = vb->ram + st_desc->addr;
    uint8_t req_status = VIRTIO_BLK_S_IOERR;
    uint32_t used_len = 1u;

    const VblkDesc *hdr_desc = &chain[0];
    if ((hdr_desc->flags & VRING_DESC_F_WRITE) != 0 || hdr_desc->len != 16u ||
        !vblk_ram_range_ok(vb->ram_size, hdr_desc->addr, 16u) ||
        vblk_overlaps_ring(vb, hdr_desc->addr, 16u) ||
        vblk_ranges_overlap(hdr_desc->addr, 16u, st_desc->addr, 1u)) {
        *status_ptr = VIRTIO_BLK_S_IOERR;
        vblk_push_used(vb, head, vblk_used_len(vb, 1u));
        return 0;
    }

    const uint8_t *hdr_p = vb->ram + hdr_desc->addr;
    uint32_t req_type = vblk_rd32(hdr_p + 0);
    uint64_t sector = vblk_rd64(hdr_p + 8);

    if (req_type != VIRTIO_BLK_T_IN && req_type != VIRTIO_BLK_T_OUT) {
        *status_ptr = VIRTIO_BLK_S_UNSUPP;
        vblk_push_used(vb, head, vblk_used_len(vb, 1u));
        return 0;
    }
    if (count < 3u) {
        *status_ptr = VIRTIO_BLK_S_IOERR;
        vblk_push_used(vb, head, vblk_used_len(vb, 1u));
        return 0;
    }

    uint64_t total_len = 0;
    for (uint32_t i = 1u; i + 1u < count; ++i) {
        const VblkDesc *d = &chain[i];
        int is_wr = (d->flags & VRING_DESC_F_WRITE) != 0;
        if (req_type == VIRTIO_BLK_T_IN && !is_wr) goto finish;
        if (req_type == VIRTIO_BLK_T_OUT && is_wr) goto finish;
        if (!vblk_ram_range_ok(vb->ram_size, d->addr, (uint64_t)d->len)) goto finish;
        if (vblk_overlaps_ring(vb, d->addr, (uint64_t)d->len)) goto finish;
        if (vblk_ranges_overlap(d->addr, (uint64_t)d->len, hdr_desc->addr, 16u)) goto finish;
        if (vblk_ranges_overlap(d->addr, (uint64_t)d->len, st_desc->addr, 1u)) goto finish;
        for (uint32_t j = 1u; j < i; ++j) {
            if (vblk_ranges_overlap(d->addr, (uint64_t)d->len, chain[j].addr, (uint64_t)chain[j].len))
                goto finish;
        }
        if (d->len > UINT64_C(4096) - total_len) goto finish;
        total_len += (uint64_t)d->len;
    }

    if (total_len != UINT64_C(512) && total_len != UINT64_C(4096)) goto finish;

    uint64_t nsectors = total_len / VBLK_SECTOR_SIZE;
    if (sector > vb->capacity_sectors || nsectors > vb->capacity_sectors - sector) goto finish;

    uint64_t disk_off = sector * VBLK_SECTOR_SIZE;
    if (req_type == VIRTIO_BLK_T_IN) {
        uint64_t cur = disk_off;
        for (uint32_t i = 1u; i + 1u < count; ++i) {
            /* Mark before pread: a failed request may have written a prefix. */
            vblk_mark_dirty(vb, chain[i].addr, (size_t)chain[i].len);
            if (vblk_pread_all(vb->disk_fd, vb->ram + chain[i].addr, (size_t)chain[i].len, cur) != 0)
                goto finish;
            cur += (uint64_t)chain[i].len;
        }
        req_status = VIRTIO_BLK_S_OK;
        used_len = (uint32_t)total_len + 1u;
    } else {
        if (vb->read_only) goto finish; /* Warm benchmarks must not modify the backing file. */
        uint64_t cur = disk_off;
        for (uint32_t i = 1u; i + 1u < count; ++i) {
            if (vblk_pwrite_all(vb->disk_fd, vb->ram + chain[i].addr, (size_t)chain[i].len, cur) != 0)
                goto finish;
            cur += (uint64_t)chain[i].len;
        }
        if (vblk_fdatasync_all(vb->disk_fd) != 0) goto finish;
        req_status = VIRTIO_BLK_S_OK;
        used_len = 1u;
    }

finish:
    *status_ptr = req_status;
    vblk_push_used(vb, head, vblk_used_len(vb, used_len));
    return 0;
}

static void vblk_process_queue(VirtioBlk *vb) {
    if (!vb->queue_ready || vb->queue_num == 0u || vb->queue_num > VBLK_QUEUE_MAX) return;
    if ((vb->queue_num & (vb->queue_num - 1u)) != 0u) return;
    if ((vb->status & VBLK_STATUS_LIVE) != VBLK_STATUS_LIVE) return;
    if ((vb->status & (VIRTIO_CONFIG_S_NEEDS_RESET | VIRTIO_CONFIG_S_FAILED)) != 0u) return;

    __atomic_thread_fence(__ATOMIC_ACQUIRE);
    uint16_t avail_idx = vblk_rd16(vb->ram + vb->avail_addr + 2u);
    uint16_t pending = (uint16_t)(avail_idx - vb->last_avail_idx);
    if (pending == 0) return;
    if (pending > vb->queue_num) {
        vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
        return;
    }

    while (vb->last_avail_idx != avail_idx) {
        uint64_t ring_off = vb->avail_addr + 4u + (uint64_t)(vb->last_avail_idx % vb->queue_num) * 2u;
        uint16_t head = vblk_rd16(vb->ram + ring_off);
        vb->last_avail_idx = (uint16_t)(vb->last_avail_idx + 1u);
        if (vblk_exec_chain(vb, head) != 0) {
            vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
            return;
        }
    }
}

static int vblk_mmio_read(VirtioBlk *vb, uint64_t offset, uint8_t *data, uint32_t len) {
    memset(data, 0, 8u);
    if (offset >= VIRTIO_MMIO_CONFIG) {
        uint64_t coff = offset - VIRTIO_MMIO_CONFIG;
        if ((len != 1u && len != 2u && len != 4u && len != 8u) || (coff & (len - 1u)) != 0 ||
            coff > VBLK_CONFIG_SIZE || (uint64_t)len > VBLK_CONFIG_SIZE - coff) {
            return -1;
        }
        uint8_t cfg[VBLK_CONFIG_SIZE];
        memset(cfg, 0, sizeof cfg);
        vblk_wr64(cfg + 0, vb->capacity_sectors);
        vblk_wr32(cfg + 8, UINT32_C(4096)); /* size_max */
        vblk_wr32(cfg + 12, UINT32_C(6));   /* seg_max (queue size 8 minus hdr+status) */
        vblk_wr32(cfg + 20, UINT32_C(512)); /* blk_size */
        memcpy(data, cfg + coff, len);
        return 0;
    }

    if (len != 4u || (offset & 3u) != 0) return -1;

    uint32_t val = 0;
    switch (offset) {
    case VIRTIO_MMIO_MAGIC_VALUE: val = VBLK_MAGIC; vb->ident_reads |= 1u; break;
    case VIRTIO_MMIO_VERSION: val = VBLK_VERSION; vb->ident_reads |= 2u; break;
    case VIRTIO_MMIO_DEVICE_ID: val = VIRTIO_ID_BLOCK; vb->ident_reads |= 4u; break;
    case VIRTIO_MMIO_VENDOR_ID: val = VBLK_VENDOR_ID; break;
    case VIRTIO_MMIO_DEVICE_FEATURES:
        val = (vb->device_features_sel == 1u) ? (UINT32_C(1) << (VIRTIO_F_VERSION_1 - 32u)) : 0u;
        break;
    case VIRTIO_MMIO_QUEUE_NUM_MAX: val = (vb->queue_sel == 0u) ? VBLK_QUEUE_MAX : 0u; break;
    case VIRTIO_MMIO_QUEUE_READY: val = (vb->queue_sel == 0u) ? vb->queue_ready : 0u; break;
    case VIRTIO_MMIO_INTERRUPT_STATUS: val = vb->interrupt_status; break;
    case VIRTIO_MMIO_STATUS: val = vb->status; break;
    case VIRTIO_MMIO_CONFIG_GENERATION: val = 0u; break;
    default: val = 0u; break;
    }
    vblk_wr32(data, val);
    return 0;
}

static int vblk_mmio_write(VirtioBlk *vb, uint64_t offset, const uint8_t *data, uint32_t len) {
    if (vb->ident_reads != VBLK_IDENT_READS) {
        fprintf(stderr, "kvm_boot: virtio-mmio write before MagicValue/Version/DeviceID reads\n");
        return -1;
    }
    if (offset >= VIRTIO_MMIO_CONFIG) return -1;

    if (len != 4u || (offset & 3u) != 0) return -1;

    uint32_t val = vblk_rd32(data);
    switch (offset) {
    case VIRTIO_MMIO_DEVICE_FEATURES_SEL: vb->device_features_sel = val; break;
    case VIRTIO_MMIO_DRIVER_FEATURES_SEL: vb->driver_features_sel = val; break;
    case VIRTIO_MMIO_DRIVER_FEATURES:
        if ((vb->status & VIRTIO_CONFIG_S_FEATURES_OK) != 0) break;
        if (vb->driver_features_sel == 0u) vb->driver_features_lo = val;
        else if (vb->driver_features_sel == 1u) vb->driver_features_hi = val;
        break;
    case VIRTIO_MMIO_QUEUE_SEL: vb->queue_sel = val; break;
    case VIRTIO_MMIO_QUEUE_NUM:
        if (vb->queue_sel == 0u && !vb->queue_ready) vb->queue_num = val;
        break;
    case VIRTIO_MMIO_QUEUE_READY:
        if (vb->queue_sel == 0u) {
            if (val == 0u) {
                vb->queue_ready = 0u;
                vb->last_avail_idx = 0u;
                vb->used_idx = 0u;
            } else if (val == 1u) {
                if (vblk_validate_queue(vb)) {
                    vb->queue_ready = 1u;
                    vb->last_avail_idx = 0u;
                    vb->used_idx = 0u;
                } else {
                    vb->queue_ready = 0u;
                    vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
                }
            } else {
                vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
            }
        }
        break;
    case VIRTIO_MMIO_QUEUE_NOTIFY:
        if (val == 0u) {
            if (vb->stall == 1) vb->stall_pending = 1;
            else {
                if (vb->stall > 1) --vb->stall;
                vblk_process_queue(vb);
            }
        }
        break;
    case VIRTIO_MMIO_INTERRUPT_ACK: vb->interrupt_status &= ~val; break;
    case VIRTIO_MMIO_STATUS:
        if (val == 0u) {
            vblk_reset(vb);
            if (vb->stall_pending) ++vb->stall_resets;
            vb->stall_pending = 0;
        } else if ((val & ~(uint32_t)VBLK_STATUS_DRIVER_MASK) != 0u) {
            vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
        } else {
            uint32_t prev = vb->status & VBLK_STATUS_DRIVER_MASK;
            uint32_t sticky_reset = vb->status & VIRTIO_CONFIG_S_NEEDS_RESET;
            if ((val & prev) != prev) {
                /* VirtIO spec 2.1.2: driver must not clear previously set status bits. */
                vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
                break;
            }
            uint32_t next = val | sticky_reset;
            if ((next & VIRTIO_CONFIG_S_FAILED) == 0u) {
                if ((next & VIRTIO_CONFIG_S_DRIVER) != 0u &&
                    (next & VIRTIO_CONFIG_S_ACKNOWLEDGE) == 0u) {
                    next |= VIRTIO_CONFIG_S_NEEDS_RESET;
                }
                if ((next & VIRTIO_CONFIG_S_FEATURES_OK) != 0u) {
                    uint64_t df =
                        ((uint64_t)vb->driver_features_hi << 32) | (uint64_t)vb->driver_features_lo;
                    uint64_t want = UINT64_C(1) << VIRTIO_F_VERSION_1;
                    if ((next & (VIRTIO_CONFIG_S_ACKNOWLEDGE | VIRTIO_CONFIG_S_DRIVER)) !=
                            (VIRTIO_CONFIG_S_ACKNOWLEDGE | VIRTIO_CONFIG_S_DRIVER) ||
                        df != want) {
                        next &= ~(uint32_t)VIRTIO_CONFIG_S_FEATURES_OK;
                    }
                }
                if ((next & VIRTIO_CONFIG_S_DRIVER_OK) != 0u) {
                    if ((next & VBLK_STATUS_FEAT_READY) != VBLK_STATUS_FEAT_READY ||
                        !vb->queue_ready || !vblk_validate_queue(vb)) {
                        next &= ~(uint32_t)VIRTIO_CONFIG_S_DRIVER_OK;
                        next |= VIRTIO_CONFIG_S_NEEDS_RESET;
                    }
                }
            }
            vb->status = next;
        }
        break;
    case VIRTIO_MMIO_QUEUE_DESC_LOW:
        if (vb->queue_sel == 0u && !vb->queue_ready)
            vb->desc_addr = (vb->desc_addr & UINT64_C(0xffffffff00000000)) | (uint64_t)val;
        break;
    case VIRTIO_MMIO_QUEUE_DESC_HIGH:
        if (vb->queue_sel == 0u && !vb->queue_ready)
            vb->desc_addr = (vb->desc_addr & UINT64_C(0x00000000ffffffff)) | ((uint64_t)val << 32);
        break;
    case VIRTIO_MMIO_QUEUE_AVAIL_LOW:
        if (vb->queue_sel == 0u && !vb->queue_ready)
            vb->avail_addr = (vb->avail_addr & UINT64_C(0xffffffff00000000)) | (uint64_t)val;
        break;
    case VIRTIO_MMIO_QUEUE_AVAIL_HIGH:
        if (vb->queue_sel == 0u && !vb->queue_ready)
            vb->avail_addr = (vb->avail_addr & UINT64_C(0x00000000ffffffff)) | ((uint64_t)val << 32);
        break;
    case VIRTIO_MMIO_QUEUE_USED_LOW:
        if (vb->queue_sel == 0u && !vb->queue_ready)
            vb->used_addr = (vb->used_addr & UINT64_C(0xffffffff00000000)) | (uint64_t)val;
        break;
    case VIRTIO_MMIO_QUEUE_USED_HIGH:
        if (vb->queue_sel == 0u && !vb->queue_ready)
            vb->used_addr = (vb->used_addr & UINT64_C(0x00000000ffffffff)) | ((uint64_t)val << 32);
        break;
    default: break;
    }
    return 0;
}

/* Routes an access in the 4 KiB aperture: the device slot, or an empty or decoy window. */
static int vblk_window_access(VirtioBlk *vb, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    uint64_t slot = off / VBLK_SLOT_SIZE, soff = off % VBLK_SLOT_SIZE;
    if (slot == vb->slot) {
        return is_write ? vblk_mmio_write(vb, soff, data, len) : vblk_mmio_read(vb, soff, data, len);
    }
    if (is_write) {
        fprintf(stderr, "kvm_boot: write to non-block virtio-mmio slot %" PRIu64 "\n", slot);
        return -1;
    }
    if (len != 4u || (soff & 3u) != 0) return -1;
    uint32_t val = 0;
    if ((slot & 1u) != 0u) { /* Odd slots: a well-formed virtio-net (DeviceID 1) transport. */
        if (soff == VIRTIO_MMIO_MAGIC_VALUE) val = VBLK_MAGIC;
        else if (soff == VIRTIO_MMIO_VERSION) val = VBLK_VERSION;
        else if (soff == VIRTIO_MMIO_DEVICE_ID) val = VIRTIO_ID_NET;
    }
    memset(data, 0, 8u);
    vblk_wr32(data, val);
    return 0;
}

#endif /* ALIEN_OS_KVM_BOOT_VIRTIO_H */
