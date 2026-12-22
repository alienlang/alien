/* Shared userspace policy for the boot VMM and standalone warm benchmark. */
#ifndef ALIEN_OS_KVM_BOOT_POLICY_H
#define ALIEN_OS_KVM_BOOT_POLICY_H

/* The guest batches up to 16 byte writes to THR. Wider accesses are an explicit
 * protocol extension for THR only, with DLAB clear, or the scalar ACPI word. */
static inline int boot_io_allowed(uint16_t port, uint8_t dir, uint8_t size, uint32_t count,
                                  int packed_tx, int dlab) {
  if (count == 0u || (dir != KVM_EXIT_IO_IN && dir != KVM_EXIT_IO_OUT))
    return 0;
  if (port == ACPI_PORT)
    return count == 1u && dir == KVM_EXIT_IO_OUT && size == 2u;
  if (port < COM1_BASE || port > COM1_END)
    return 0;
  unsigned reg = port - COM1_BASE;
  if (dir == KVM_EXIT_IO_IN)
    return count == 1u && size == 1u;
  if (count != 1u)
    return count <= 16u && reg == 0u && !dlab && size == 1u;
  if (size == 1u)
    return reg != 5u && reg != 6u; /* LSR and MSR are read-only. */
  return reg == 0u && !dlab && packed_tx && (size == 2u || size == 4u);
}

/* Check the shared run buffer before forming a pointer into its payload. */
static inline int boot_io_payload_valid(const struct kvm_run *run, size_t map_size) {
  uint64_t off = run->io.data_offset;
  uint64_t bytes = (uint64_t)run->io.count * run->io.size;
  return off >= sizeof *run && off <= map_size && bytes <= map_size - off;
}

/* All resets use a half-open [start, end) page-aligned interior hot RW slot strictly
 * above WARM_GUEST_LOW_GPA and ending at or below WARM_GUEST_HIGH_GPA (exclusive),
 * leaving non-empty dirty-logged Slots 1 and 2 covering both witness regions. */
static inline int boot_hybrid_span_valid(uint64_t start, uint64_t end) {
  return start > WARM_GUEST_LOW_GPA && end <= WARM_GUEST_HIGH_GPA && start < end &&
         ((start | end) & (GUEST_PAGE_SIZE - 1u)) == 0u;
}

/* KVM's in-memory bitmap contains slot-relative pages; validated by Typed Alien-S
 * bw_dirty_bitmap_valid_s. */
static inline int boot_dirty_bitmap_valid(uint64_t base_page, uint64_t pages, const uint64_t *bits,
                                          size_t words) {
  return ((int (*)(uint64_t, uint64_t, const uint64_t *, size_t))boot_warm_fn(12u))(
      base_page, pages, bits, words);
}

/* Checkpoint RAM and CLI path guards validated by Typed Alien-S in boot_warm_leaves.aln. */
static inline int boot_snapshot_ram_valid(const void *guest, const void *clean,
                                          size_t clean_bytes) {
  return ((int (*)(const void *, const void *, size_t))boot_warm_fn(15u))(guest, clean,
                                                                          clean_bytes);
}

static inline int boot_path_arg_valid(const char *path) {
  return ((int (*)(const char *))boot_warm_fn(16u))(path);
}

#ifdef ALIEN_OS_KVM_BOOT_POLICY_EXPORT
int boot_policy_io_allowed(uint32_t port, uint32_t dir, uint32_t size, uint32_t count,
                           int packed_tx, int dlab) {
  return boot_io_allowed((uint16_t)port, (uint8_t)dir, (uint8_t)size, count, packed_tx, dlab);
}
uint64_t boot_policy_kvm_run_size(void) { return (uint64_t)sizeof(struct kvm_run); }
int boot_policy_io_payload_valid(uint32_t size, uint32_t count, uint64_t off, uint64_t map_size) {
  struct kvm_run run;
  memset(&run, 0, sizeof run);
  run.io.size = (uint8_t)size;
  run.io.count = count;
  run.io.data_offset = off;
  return boot_io_payload_valid(&run, (size_t)map_size);
}
int boot_policy_hybrid_span_valid(uint64_t start, uint64_t end) {
  return boot_hybrid_span_valid(start, end);
}
int boot_policy_dirty_bitmap_valid(uint64_t base_page, uint64_t pages, const uint64_t *bits,
                                   uint64_t words) {
  return boot_dirty_bitmap_valid(base_page, pages, bits, (size_t)words);
}
int boot_policy_snapshot_ram_valid(uint64_t guest_addr, uint64_t clean_addr, uint64_t clean_bytes) {
  return boot_snapshot_ram_valid((const void *)(uintptr_t)guest_addr,
                                 (const void *)(uintptr_t)clean_addr, (size_t)clean_bytes);
}
int boot_policy_path_arg_valid(const char *path) { return boot_path_arg_valid(path); }
#endif

#endif /* ALIEN_OS_KVM_BOOT_POLICY_H */
