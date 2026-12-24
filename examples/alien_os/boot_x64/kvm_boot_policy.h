/* Shared Linux UAPI adapters. Both launchers link the same checked policy. */
#ifndef ALIEN_OS_KVM_BOOT_POLICY_H
#define ALIEN_OS_KVM_BOOT_POLICY_H
#include "boot-policy.h"

/* Widen Linux's narrow fields to the full-word Typed Alien-S calling convention. */
static inline int boot_io_allowed(uint16_t port, uint8_t dir, uint8_t size, uint32_t count,
                                  int packed_tx, int dlab) {
  return boot_port_allowed(port, dir, size, count, packed_tx, dlab);
}
_Static_assert(sizeof(struct kvm_run) == 2352 && KVM_EXIT_IO_IN == 0 && KVM_EXIT_IO_OUT == 1 &&
                   COM1_BASE == 0x3f8 && COM1_END == 0x3ff && ACPI_PORT == 0x604 &&
                   GUEST_PAGE_SIZE == 4096 && GUEST_RAM_SIZE == 0x800000 &&
                   WARM_GUEST_LOW_GPA == 0x7000 && WARM_GUEST_HIGH_GPA == 0x7fe000,
               "kvm_boot_policy.aln constants must match both VMMs");
static inline int boot_io_payload_valid(const struct kvm_run *run, size_t map_size) {
  return boot_payload_ok(run->io.size, run->io.count, run->io.data_offset, map_size);
}
int bw_dirty_bitmap_valid(uint64_t, uint64_t, const uint64_t *, size_t);
int bw_snapshot_ram_valid(const void *, const void *, size_t);
int bw_path_arg_valid(const char *);
#define boot_dirty_bitmap_valid bw_dirty_bitmap_valid
#define boot_snapshot_ram_valid bw_snapshot_ram_valid
#define boot_path_arg_valid bw_path_arg_valid
#endif
