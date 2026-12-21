/* Read-only VirtIO-MMIO modern v2 block device header shared with standalone warm_kvm_bench.c.
 * Full writable, multi-slot, and quirk-mode VirtIO-blk emulation for kvm_boot lives in Pure Alien
 * (kvm_boot_virtio.aln). */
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
    uint64_t disk_size, capacity_sectors;
    uint8_t *ram;
    uint64_t ram_size;
    void (*mark_host_dirty)(void *, uint64_t, size_t);
    void *dirty_ctx;
    uint32_t df_sel, gf_sel, gf_lo, gf_hi, status, isr, qsel, qnum, qready;
    uint64_t qaddr[3]; /* 0=desc, 1=avail, 2=used */
    uint16_t last_avail_idx, used_idx;
    uint32_t ident_reads;
} VirtioBlk;

static inline uint16_t vblk_rd16(const uint8_t *p) { uint16_t v; memcpy(&v, p, 2); return v; }
static inline uint32_t vblk_rd32(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static inline uint64_t vblk_rd64(const uint8_t *p) { uint64_t v; memcpy(&v, p, 8); return v; }
static inline void vblk_wr64(uint8_t *p, uint64_t v) { memcpy(p, &v, 8); }

static inline int vblk_ram_range_ok(uint64_t ram_size, uint64_t addr, uint64_t len) {
    return len > 0 && addr <= ram_size && len <= ram_size - addr;
}

static inline int vblk_ranges_overlap(uint64_t a0, uint64_t alen, uint64_t b0, uint64_t blen) {
    return alen && blen && ((a0 < b0) ? ((b0 - a0) < alen) : ((a0 - b0) < blen));
}

static inline int vblk_bad_buf(const VirtioBlk *vb, uint64_t addr, uint64_t len) {
    uint64_t sz[3] = {(uint64_t)vb->qnum * 16u, 4u + (uint64_t)vb->qnum * 2u, 4u + (uint64_t)vb->qnum * 8u};
    if (!vblk_ram_range_ok(vb->ram_size, addr, len)) return 1;
    for (int i = 0; i < 3; ++i)
        if (vblk_ranges_overlap(addr, len, vb->qaddr[i], sz[i])) return 1;
    return 0;
}

/* O_NONBLOCK lets a FIFO reach the regular-file check instead of blocking open(); it is cleared again before any
 * disk I/O, so the regular-file reads below keep their blocking semantics. */
static inline int vblk_open_disk(const char *path, int read_only, int *out_fd, uint64_t *out_size) {
    int fd = read_only ? open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK) : -1;
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open disk '%s': %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    int fl = fcntl(fd, F_GETFL);
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || fl < 0 ||
        fcntl(fd, F_SETFL, fl & ~O_NONBLOCK) != 0 || st.st_size < (off_t)VBLK_SECTOR_SIZE ||
        ((uint64_t)st.st_size % VBLK_SECTOR_SIZE) != 0) {
        fprintf(stderr, "kvm_boot: invalid disk '%s'\n", path);
        close(fd);
        return -1;
    }
    *out_fd = fd;
    *out_size = (uint64_t)st.st_size;
    return 0;
}

static inline void vblk_init(VirtioBlk *vb, int disk_fd, uint64_t disk_size, uint8_t *ram,
                             uint64_t ram_size, int read_only) {
    /* Also resets descriptor addresses/indices, queue-ready, and interrupt state. */
    (void)read_only;
    *vb = (VirtioBlk){.disk_fd = disk_fd, .disk_size = disk_size,
                      .capacity_sectors = disk_size / VBLK_SECTOR_SIZE, .ram = ram, .ram_size = ram_size};
}

static inline int vblk_validate_queue(const VirtioBlk *vb) {
    static const uint64_t align[3] = {15u, 1u, 3u};
    if ((vb->status & VBLK_STATUS_FEAT_READY) != VBLK_STATUS_FEAT_READY ||
        (vb->status & (VIRTIO_CONFIG_S_NEEDS_RESET | VIRTIO_CONFIG_S_FAILED)) != 0u ||
        !vb->qnum || vb->qnum > VBLK_QUEUE_MAX || (vb->qnum & (vb->qnum - 1u)) != 0u)
        return 0;
    uint64_t sz[3] = {(uint64_t)vb->qnum * 16u, 4u + (uint64_t)vb->qnum * 2u, 4u + (uint64_t)vb->qnum * 8u};
    for (int i = 0; i < 3; ++i) {
        if ((vb->qaddr[i] & align[i]) != 0u || !vblk_ram_range_ok(vb->ram_size, vb->qaddr[i], sz[i]))
            return 0;
        for (int j = 0; j < i; ++j)
            if (vblk_ranges_overlap(vb->qaddr[i], sz[i], vb->qaddr[j], sz[j])) return 0;
    }
    return 1;
}

static inline void vblk_mark_dirty(const VirtioBlk *vb, uint64_t addr, size_t len) {
    if (vb->mark_host_dirty) vb->mark_host_dirty(vb->dirty_ctx, addr, len);
}

static inline int pread_exact(int fd, void *buf, size_t len, uint64_t off) {
    uint8_t *dst = (uint8_t *)buf;
    for (size_t done = 0; done < len;) {
        ssize_t n = pread(fd, dst + done, len - done, (off_t)(off + done));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return -1;
        done += (size_t)n;
    }
    return 0;
}

static inline int vblk_exec_chain(VirtioBlk *vb, uint16_t head) {
    struct { uint64_t addr; uint32_t len; uint16_t flags, next; } ch[VBLK_QUEUE_MAX];
    _Static_assert(sizeof(ch[0]) == 16u, "VirtIO split-ring descriptor layout");
    uint32_t cnt = 0;
    uint64_t visited = 0;
    for (uint16_t idx = head;;) {
        if (idx >= vb->qnum || (visited & (UINT64_C(1) << idx)) || cnt >= vb->qnum) return -1;
        visited |= UINT64_C(1) << idx;
        memcpy(&ch[cnt], vb->ram + vb->qaddr[0] + (uint64_t)idx * 16u, 16u);
        if (ch[cnt].flags & VRING_DESC_F_INDIRECT) return -1;
        if (!(ch[cnt++].flags & VRING_DESC_F_NEXT)) break;
        idx = ch[cnt - 1u].next;
    }
    if (cnt < 2u || !(ch[cnt - 1u].flags & VRING_DESC_F_WRITE) || ch[cnt - 1u].len != 1u ||
        vblk_bad_buf(vb, ch[cnt - 1u].addr, 1u))
        return -1;
    uint64_t sa = ch[cnt - 1u].addr, ha = ch[0].addr, tot = 0;
    vblk_mark_dirty(vb, sa, 1u); /* Every path below writes status. */
    uint8_t st = VIRTIO_BLK_S_IOERR;
    uint32_t ulen = 1u;
    if ((ch[0].flags & VRING_DESC_F_WRITE) || ch[0].len != 16u ||
        vblk_bad_buf(vb, ha, 16u) || vblk_ranges_overlap(ha, 16u, sa, 1u))
        goto done;
    uint32_t rtype = vblk_rd32(vb->ram + ha);
    uint64_t sector = vblk_rd64(vb->ram + ha + 8);
    if (rtype != VIRTIO_BLK_T_IN && rtype != VIRTIO_BLK_T_OUT) {
        st = VIRTIO_BLK_S_UNSUPP;
        goto done;
    }
    if (cnt < 3u || rtype == VIRTIO_BLK_T_OUT) goto done; /* Warm benchmarks must not modify the backing file. */
    for (uint32_t i = 1u; i + 1u < cnt; ++i) {
        if (!(ch[i].flags & VRING_DESC_F_WRITE) || vblk_bad_buf(vb, ch[i].addr, ch[i].len) ||
            vblk_ranges_overlap(ch[i].addr, ch[i].len, sa, 1u) || ch[i].len > 4096u - tot)
            goto done;
        for (uint32_t j = 0u; j < i; ++j)
            if (vblk_ranges_overlap(ch[i].addr, ch[i].len, ch[j].addr, ch[j].len)) goto done;
        tot += ch[i].len;
    }
    if ((tot != 512u && tot != 4096u) || sector > vb->capacity_sectors ||
        tot / VBLK_SECTOR_SIZE > vb->capacity_sectors - sector)
        goto done;
    for (uint64_t i = 1u, cur = sector * VBLK_SECTOR_SIZE; i + 1u < cnt; cur += ch[i].len, ++i) {
        /* Mark before pread: a failed request may have written a prefix. */
        vblk_mark_dirty(vb, ch[i].addr, ch[i].len);
        if (pread_exact(vb->disk_fd, vb->ram + ch[i].addr, ch[i].len, cur) != 0) goto done;
    }
    st = VIRTIO_BLK_S_OK;
    ulen = (uint32_t)tot + 1u;
done:
    vb->ram[sa] = st;
    uint64_t slot = vb->qaddr[2] + 4u + (uint64_t)(vb->used_idx % vb->qnum) * 8u;
    uint32_t uent[2] = {head, ulen};
    vblk_mark_dirty(vb, slot, 8u);
    vblk_mark_dirty(vb, vb->qaddr[2] + 2u, 2u);
    memcpy(vb->ram + slot, uent, 8u);
    __atomic_thread_fence(__ATOMIC_RELEASE);
    ++vb->used_idx;
    memcpy(vb->ram + vb->qaddr[2] + 2u, &vb->used_idx, 2u);
    vb->isr |= VIRTIO_MMIO_INT_VRING;
    return 0;
}

static inline void vblk_process_queue(VirtioBlk *vb) {
    if (!vb->qready || !vblk_validate_queue(vb) || !(vb->status & VIRTIO_CONFIG_S_DRIVER_OK)) return;
    __atomic_thread_fence(__ATOMIC_ACQUIRE);
    uint16_t aidx = vblk_rd16(vb->ram + vb->qaddr[1] + 2u), pend = (uint16_t)(aidx - vb->last_avail_idx);
    if (!pend) return;
    int bad = pend > vb->qnum;
    while (!bad && vb->last_avail_idx != aidx) {
        uint16_t head = vblk_rd16(vb->ram + vb->qaddr[1] + 4u + (uint64_t)(vb->last_avail_idx++ % vb->qnum) * 2u);
        bad = vblk_exec_chain(vb, head) != 0;
    }
    if (bad) vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
}

/* Routes an access in the 4 KiB aperture: slot 0, or an empty (even) or virtio-net decoy (odd) window. */
static inline int vblk_window_access(VirtioBlk *vb, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    uint64_t slot = off / VBLK_SLOT_SIZE, soff = off % VBLK_SLOT_SIZE;
    if (!is_write) {
        memset(data, 0, 8u);
        if (slot == 0u && soff >= VIRTIO_MMIO_CONFIG) {
            uint64_t coff = soff - VIRTIO_MMIO_CONFIG;
            if ((len != 1u && len != 2u && len != 4u && len != 8u) || (coff & (len - 1u)) != 0u ||
                coff > VBLK_CONFIG_SIZE || len > VBLK_CONFIG_SIZE - coff)
                return -1;
            /* capacity, size_max=4096, seg_max=6 (queue size 8 minus hdr+status), blk_size=512. */
            uint64_t cfg[8] = {vb->capacity_sectors, UINT64_C(4096) | (UINT64_C(6) << 32), UINT64_C(512) << 32};
            memcpy(data, (const uint8_t *)cfg + coff, len);
            return 0;
        }
        if (len != 4u || (soff & 3u) != 0u) return -1;
        uint32_t v = 0;
        if (slot != 0u) {
            /* Odd slots: a well-formed virtio-net (DeviceID 1) transport. */
            if ((slot & 1u) && soff <= 8u) v = soff == 0u ? VBLK_MAGIC : (soff == 4u ? VBLK_VERSION : VIRTIO_ID_NET);
        } else if (soff <= VIRTIO_MMIO_VENDOR_ID) {
            static const uint32_t idv[4] = {VBLK_MAGIC, VBLK_VERSION, VIRTIO_ID_BLOCK, VBLK_VENDOR_ID};
            v = idv[soff >> 2];
            if (soff <= VIRTIO_MMIO_DEVICE_ID) vb->ident_reads |= 1u << (soff >> 2);
        } else if (soff == VIRTIO_MMIO_DEVICE_FEATURES) v = vb->df_sel == 1u;
        else if (soff == VIRTIO_MMIO_QUEUE_NUM_MAX) v = vb->qsel == 0u ? VBLK_QUEUE_MAX : 0u;
        else if (soff == VIRTIO_MMIO_QUEUE_READY) v = vb->qsel == 0u ? vb->qready : 0u;
        else if (soff == VIRTIO_MMIO_INTERRUPT_STATUS) v = vb->isr;
        else if (soff == VIRTIO_MMIO_STATUS) v = vb->status;
        memcpy(data, &v, 4u);
        return 0;
    }
    if (slot != 0u || vb->ident_reads != VBLK_IDENT_READS || soff >= VIRTIO_MMIO_CONFIG || len != 4u || (soff & 3u) != 0u)
        return -1;
    uint32_t val = vblk_rd32(data), prev = vb->status & VBLK_STATUS_DRIVER_MASK;
    if (soff == VIRTIO_MMIO_DEVICE_FEATURES_SEL) vb->df_sel = val;
    else if (soff == VIRTIO_MMIO_DRIVER_FEATURES_SEL) vb->gf_sel = val;
    else if (soff == VIRTIO_MMIO_DRIVER_FEATURES && !(vb->status & VIRTIO_CONFIG_S_FEATURES_OK) && vb->gf_sel <= 1u)
        (vb->gf_sel ? &vb->gf_hi : &vb->gf_lo)[0] = val;
    else if (soff == VIRTIO_MMIO_QUEUE_SEL) vb->qsel = val;
    else if (soff == VIRTIO_MMIO_QUEUE_NUM && !vb->qsel && !vb->qready) vb->qnum = val;
    else if (soff == VIRTIO_MMIO_QUEUE_READY && !vb->qsel) {
        int ok = val == 0u || (val == 1u && vblk_validate_queue(vb));
        vb->qready = ok ? val : 0u;
        vb->last_avail_idx = vb->used_idx = 0u;
        if (!ok) vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
    } else if (soff == VIRTIO_MMIO_QUEUE_NOTIFY && val == 0u) vblk_process_queue(vb);
    else if (soff == VIRTIO_MMIO_INTERRUPT_ACK) vb->isr &= ~val;
    else if (soff == VIRTIO_MMIO_STATUS) {
        if (val == 0u) memset(&vb->df_sel, 0, offsetof(VirtioBlk, ident_reads) - offsetof(VirtioBlk, df_sel));
        else if ((val & ~(uint32_t)VBLK_STATUS_DRIVER_MASK) != 0u ||
                 /* VirtIO spec 2.1.2: driver must not clear previously set status bits. */
                 (val & prev) != prev)
            vb->status |= VIRTIO_CONFIG_S_NEEDS_RESET;
        else {
            uint32_t next = val | (vb->status & VIRTIO_CONFIG_S_NEEDS_RESET);
            if (!(next & VIRTIO_CONFIG_S_FAILED)) {
                if ((next & VIRTIO_CONFIG_S_DRIVER) && !(next & VIRTIO_CONFIG_S_ACKNOWLEDGE))
                    next |= VIRTIO_CONFIG_S_NEEDS_RESET;
                if ((next & VIRTIO_CONFIG_S_FEATURES_OK) && ((next & 3u) != 3u || vb->gf_lo != 0u || vb->gf_hi != 1u))
                    next &= ~(uint32_t)VIRTIO_CONFIG_S_FEATURES_OK;
                if ((next & VIRTIO_CONFIG_S_DRIVER_OK) && (!vb->qready || !vblk_validate_queue(vb)))
                    next = (next & ~(uint32_t)VIRTIO_CONFIG_S_DRIVER_OK) | VIRTIO_CONFIG_S_NEEDS_RESET;
            }
            vb->status = next;
        }
    } else if (!vb->qsel && !vb->qready && soff >= 0x80u && soff <= 0xa4u && ((soff - 0x80u) & 0xfu) <= 4u) {
        uint64_t *qa = &vb->qaddr[(soff - 0x80u) >> 4];
        *qa = (soff & 4u) ? ((*qa & UINT64_C(0xffffffff)) | ((uint64_t)val << 32))
                          : ((*qa & UINT64_C(0xffffffff00000000)) | val);
    }
    return 0;
}

#endif /* ALIEN_OS_KVM_BOOT_VIRTIO_H */
