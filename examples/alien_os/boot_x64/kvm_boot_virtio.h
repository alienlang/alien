/* Read-only VirtIO-MMIO modern v2 block device header shared with standalone warm_kvm_bench.c.
 * Full writable, multi-slot, and quirk-mode VirtIO-blk emulation for kvm_boot lives in Pure Alien
 * (kvm_boot_virtio.aln); standalone warm VMM emulation lives in dual-arch --strict-unpriv Typed
 * Alien-S (boot_warm_leaves.aln) + Pure-Alien PIC bridge (boot_warm_emit.aln -> boot-warm-vmm.bin).
 */
#ifndef ALIEN_OS_KVM_BOOT_VIRTIO_H
#define ALIEN_OS_KVM_BOOT_VIRTIO_H

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/virtio_config.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#define VBLK_MMIO_BASE UINT64_C(0xfeb00000)
#define VBLK_MMIO_SIZE UINT64_C(0x1000)
#define VBLK_QUEUE_MAX UINT32_C(8)
#define VBLK_SECTOR_SIZE UINT64_C(512)
#define VBLK_STATUS_FEAT_READY                                                                     \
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

_Static_assert(sizeof(VirtioBlk) == 128u && offsetof(VirtioBlk, disk_size) == 8u &&
                   offsetof(VirtioBlk, capacity_sectors) == 16u &&
                   offsetof(VirtioBlk, ram) == 24u && offsetof(VirtioBlk, ram_size) == 32u &&
                   offsetof(VirtioBlk, mark_host_dirty) == 40u &&
                   offsetof(VirtioBlk, dirty_ctx) == 48u && offsetof(VirtioBlk, df_sel) == 56u &&
                   offsetof(VirtioBlk, status) == 72u && offsetof(VirtioBlk, qsel) == 80u &&
                   offsetof(VirtioBlk, qnum) == 84u && offsetof(VirtioBlk, qready) == 88u &&
                   offsetof(VirtioBlk, qaddr) == 96u &&
                   offsetof(VirtioBlk, last_avail_idx) == 120u &&
                   offsetof(VirtioBlk, used_idx) == 122u &&
                   offsetof(VirtioBlk, ident_reads) == 124u,
               "VirtioBlk ABI layout must match boot_warm_leaves.aln and boot_warm_emit.aln");

static inline uint16_t vblk_rd16(const uint8_t *p) {
  uint16_t v;
  memcpy(&v, p, 2);
  return v;
}
static inline uint64_t vblk_rd64(const uint8_t *p) {
  uint64_t v;
  memcpy(&v, p, 8);
  return v;
}
static inline void vblk_wr64(uint8_t *p, uint64_t v) { memcpy(p, &v, 8); }

static inline int vblk_ranges_overlap(uint64_t a0, uint64_t alen, uint64_t b0, uint64_t blen) {
  return alen && blen && ((a0 < b0) ? ((b0 - a0) < alen) : ((a0 - b0) < blen));
}

/* Map sibling <work>/boot-warm-vmm.bin once (fail-closed) and return jump-table slot idx. */
static inline uintptr_t boot_warm_fn(unsigned idx) {
  static const uint8_t *base;
  if (!base) {
    char p[4096];
    ssize_t n = readlink("/proc/self/exe", p, sizeof p - 24u);
    char *sl = NULL;
    if (n > 0 && (size_t)n < sizeof p - 24u) {
      p[n] = '\0';
      sl = strrchr(p, '/');
    }
    int fd = -1;
    if (sl) {
      memcpy(sl + 1, "boot-warm-vmm.bin", 18u);
      fd = open(p, O_RDONLY | O_CLOEXEC);
    }
    struct stat st;
    void *m = (fd >= 0 && fstat(fd, &st) == 0 && st.st_size >= 144)
                  ? mmap(NULL, (size_t)st.st_size, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, 0)
                  : MAP_FAILED;
    if (fd >= 0)
      close(fd);
    if (m == MAP_FAILED || vblk_rd64((const uint8_t *)m) != UINT64_C(0x000000014d4d5642))
      _exit(127);
    base = (const uint8_t *)m;
  }
  if (idx >= 17u)
    _exit(127);
  return (uintptr_t)(base + 8u + (size_t)idx * 8u);
}

static inline int pread_exact(int fd, void *buf, size_t len, uint64_t off) {
  return ((int (*)(int, void *, size_t, uint64_t))boot_warm_fn(0u))(fd, buf, len, off);
}

static inline int vblk_open_disk(const char *path, int read_only, int *out_fd, uint64_t *out_size) {
  int rc = ((int (*)(const char *, int, int *, uint64_t *))boot_warm_fn(1u))(path, read_only,
                                                                             out_fd, out_size);
  if (rc > 0)
    fprintf(stderr, "kvm_boot: open disk '%s': %s\n", path, strerror(rc));
  else if (rc < 0)
    fprintf(stderr, "kvm_boot: invalid disk '%s'\n", path);
  return rc == 0 ? 0 : -1;
}

static inline void vblk_init(VirtioBlk *vb, int disk_fd, uint64_t disk_size, uint8_t *ram,
                             uint64_t ram_size, int read_only) {
  (void)read_only;
  ((void (*)(VirtioBlk *, int, uint64_t, uint8_t *, uint64_t))boot_warm_fn(2u))(
      vb, disk_fd, disk_size, ram, ram_size);
}

static inline int vblk_window_access(VirtioBlk *vb, uint64_t off, int is_write, uint8_t *data,
                                     uint32_t len) {
  return ((int (*)(VirtioBlk *, uint64_t, int, uint8_t *, uint32_t))boot_warm_fn(3u))(
      vb, off, is_write, data, len);
}

#endif /* ALIEN_OS_KVM_BOOT_VIRTIO_H */
