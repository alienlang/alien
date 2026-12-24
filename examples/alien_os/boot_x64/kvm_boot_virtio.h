/* Read-only VirtIO-MMIO modern v2 block device header shared with standalone warm_kvm_bench.c.
 * Full writable, multi-slot, and quirk-mode VirtIO-blk emulation for kvm_boot lives in Pure Alien
 * (kvm_boot_virtio.aln); standalone warm VMM emulation lives in dual-arch --strict-unpriv Typed
 * Alien-S (boot_warm_leaves.aln) and the linked boot_warm_emit.aln bridge.
 */
#ifndef ALIEN_OS_KVM_BOOT_VIRTIO_H
#define ALIEN_OS_KVM_BOOT_VIRTIO_H

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/virtio_config.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#define VBLK_MMIO_BASE UINT64_C(0xfeb00000)
#define VBLK_MMIO_SIZE UINT64_C(0x1000)
#define VBLK_QUEUE_MAX UINT32_C(8)
#define VBLK_STATUS_LIVE                                                                           \
  (VIRTIO_CONFIG_S_ACKNOWLEDGE | VIRTIO_CONFIG_S_DRIVER | VIRTIO_CONFIG_S_FEATURES_OK |            \
   VIRTIO_CONFIG_S_DRIVER_OK)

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

#include "boot-policy.h"
#define vblk_rd16(p) boot_rd16((p), 2)
#define vblk_rd64(p) boot_rd64((p), 8)
#define vblk_wr64(p, v) ((void)boot_wr64((p), 8, (v)))
int bw_pread_exact(int, void *, size_t, uint64_t);
int bw_vblk_open_disk(const char *, int, int *, uint64_t *);
void bw_vblk_init(VirtioBlk *, int, uint64_t, uint8_t *, uint64_t);
int bw_vblk_window_access(VirtioBlk *, uint64_t, int, uint8_t *, uint32_t);
#define pread_exact bw_pread_exact
#define vblk_window_access bw_vblk_window_access
static inline int vblk_open_disk(const char *path, int read_only, int *out_fd, uint64_t *out_size) {
  int rc = bw_vblk_open_disk(path, read_only, out_fd, out_size);
  if (rc > 0)
    fprintf(stderr, "kvm_boot: open disk '%s': %s\n", path, strerror(rc));
  else if (rc < 0)
    fprintf(stderr, "kvm_boot: invalid disk '%s'\n", path);
  return rc == 0 ? 0 : -1;
}

static inline void vblk_init(VirtioBlk *vb, int disk_fd, uint64_t disk_size, uint8_t *ram,
                             uint64_t ram_size, int read_only) {
  (void)read_only;
  bw_vblk_init(vb, disk_fd, disk_size, ram, ram_size);
}

#endif /* ALIEN_OS_KVM_BOOT_VIRTIO_H */
