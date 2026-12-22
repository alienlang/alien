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
 * above WARM_GUEST_LOW_GPA and ending at or below WARM_GUEST_HIGH_GPA (exclusive). */
static inline int boot_hybrid_span_valid(uint64_t start, uint64_t end) {
  return start > WARM_GUEST_LOW_GPA && end <= WARM_GUEST_HIGH_GPA && start < end &&
         ((start | end) & (GUEST_PAGE_SIZE - 1u)) == 0u;
}

/* Dirty-bitmap, snapshot-RAM, and CLI path guards validated by boot-warm-vmm.bin. */
static inline int boot_dirty_bitmap_valid(uint64_t base, uint64_t pages, const uint64_t *bits,
                                          size_t words) {
  return ((int (*)(uint64_t, uint64_t, const uint64_t *, size_t))boot_warm_fn(12u))(base, pages,
                                                                                    bits, words);
}
static inline int boot_snapshot_ram_valid(const void *g, const void *c, size_t n) {
  return ((int (*)(const void *, const void *, size_t))boot_warm_fn(15u))(g, c, n);
}
static inline int boot_path_arg_valid(const char *path) {
  return ((int (*)(const char *))boot_warm_fn(16u))(path);
}

#ifdef ALIEN_OS_KVM_BOOT_POLICY_EXPORT
uint64_t boot_policy_test(int op, uint64_t a, uint64_t b, uint64_t c, uint64_t d) {
  if (op == 0)
    return (uint64_t)boot_io_allowed((uint16_t)a, (uint8_t)b, (uint8_t)c, (uint32_t)d,
                                     (int)((a >> 16) & 1u), (int)((a >> 24) & 1u));
  if (op == 1)
    return (uint64_t)sizeof(struct kvm_run);
  if (op == 2) {
    struct kvm_run r = {.io = {.size = (uint8_t)a, .count = (uint32_t)b, .data_offset = c}};
    return (uint64_t)boot_io_payload_valid(&r, (size_t)d);
  }
  if (op == 3)
    return (uint64_t)boot_hybrid_span_valid(a, b);
  if (op == 4)
    return (uint64_t)boot_dirty_bitmap_valid(a, b, (const uint64_t *)(uintptr_t)c, (size_t)d);
  if (op == 5)
    return (uint64_t)boot_snapshot_ram_valid((const void *)(uintptr_t)a, (const void *)(uintptr_t)b,
                                             (size_t)c);
  return (uint64_t)boot_path_arg_valid((const char *)(uintptr_t)a);
}
#endif

#endif /* ALIEN_OS_KVM_BOOT_POLICY_H */
