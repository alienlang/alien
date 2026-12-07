/* Pure host-side policy checks. No guest instructions or KVM ioctls are needed. */
#ifdef NDEBUG
#error "vmm_policy_test.c must not be built with NDEBUG"
#endif

#include <linux/kvm.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>

#include "boot_bench_protocol.h"

#define GUEST_RAM_SIZE (UINT64_C(8) * 1024u * 1024u)
#define GUEST_PAGE_SIZE UINT64_C(4096)
#define COM1_BASE 0x3f8u
#define COM1_END 0x3ffu
#define ACPI_PORT 0x604u
#include "kvm_boot_policy.h"

#define CHECK(cond) do {                                                                      \
    if (!(cond)) {                                                                            \
        fprintf(stderr, "vmm_policy_test FAIL at %s:%d: %s\n", __FILE__, __LINE__, #cond);    \
        exit(1);                                                                              \
    }                                                                                         \
} while (0)

static void check_io(void) {
    /* Unmodeled ports and port boundaries. */
    CHECK(!boot_io_allowed(0x123u, KVM_EXIT_IO_IN, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(0x123u, KVM_EXIT_IO_OUT, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(0x80u, KVM_EXIT_IO_OUT, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(0xf4u, KVM_EXIT_IO_OUT, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE - 1u, KVM_EXIT_IO_IN, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE - 1u, KVM_EXIT_IO_OUT, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_END + 1u, KVM_EXIT_IO_IN, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_END + 1u, KVM_EXIT_IO_OUT, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(ACPI_PORT - 1u, KVM_EXIT_IO_IN, 2u, 1u, 0, 0));
    CHECK(!boot_io_allowed(ACPI_PORT - 1u, KVM_EXIT_IO_OUT, 2u, 1u, 0, 0));
    CHECK(!boot_io_allowed(ACPI_PORT + 1u, KVM_EXIT_IO_IN, 2u, 1u, 0, 0));
    CHECK(!boot_io_allowed(ACPI_PORT + 1u, KVM_EXIT_IO_OUT, 2u, 1u, 0, 0));

    /* ACPI shutdown port: scalar 2-byte OUT only. */
    CHECK(!boot_io_allowed(ACPI_PORT, KVM_EXIT_IO_IN, 2u, 1u, 0, 0));
    CHECK(!boot_io_allowed(ACPI_PORT, KVM_EXIT_IO_OUT, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(ACPI_PORT, KVM_EXIT_IO_OUT, 4u, 1u, 0, 0));
    CHECK(!boot_io_allowed(ACPI_PORT, KVM_EXIT_IO_OUT, 2u, 2u, 0, 0));
    CHECK(boot_io_allowed(ACPI_PORT, KVM_EXIT_IO_OUT, 2u, 1u, 0, 0));

    /* COM1 register permissions, string batches, and packed TX gating. */
    CHECK(!boot_io_allowed(COM1_BASE, 2u, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 1u, 0u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 1u, 17u, 0, 0));
    CHECK(boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 1u, 16u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 1u, 2u, 0, 1));
    CHECK(!boot_io_allowed(COM1_BASE, KVM_EXIT_IO_IN, 2u, 1u, 1, 0));
    CHECK(!boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 2u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 4u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 4u, 1u, 1, 1));
    CHECK(!boot_io_allowed(COM1_BASE + 1u, KVM_EXIT_IO_OUT, 4u, 1u, 1, 0));
    CHECK(boot_io_allowed(COM1_BASE + 5u, KVM_EXIT_IO_IN, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE + 5u, KVM_EXIT_IO_OUT, 1u, 1u, 1, 0));
    CHECK(boot_io_allowed(COM1_BASE + 6u, KVM_EXIT_IO_IN, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_BASE + 6u, KVM_EXIT_IO_OUT, 1u, 1u, 1, 0));
    CHECK(boot_io_allowed(COM1_END, KVM_EXIT_IO_IN, 1u, 1u, 0, 0));
    CHECK(boot_io_allowed(COM1_END, KVM_EXIT_IO_OUT, 1u, 1u, 0, 0));
    CHECK(!boot_io_allowed(COM1_END, KVM_EXIT_IO_OUT, 2u, 1u, 1, 0));
    CHECK(!boot_io_allowed(COM1_END, KVM_EXIT_IO_OUT, 1u, 2u, 1, 0));
    CHECK(boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 2u, 1u, 1, 0));
    CHECK(boot_io_allowed(COM1_BASE, KVM_EXIT_IO_OUT, 4u, 1u, 1, 0));

    /* kvm_run shared payload bounds, including 64-bit size*count overflow cases. */
    struct kvm_run run = {.io = {.size = 2u, .count = 1u, .data_offset = sizeof run}};
    CHECK(boot_io_payload_valid(&run, sizeof run + 2u));
    CHECK(!boot_io_payload_valid(&run, sizeof run + 1u));
    run.io.size = 1u;
    run.io.count = 1u;
    CHECK(!boot_io_payload_valid(&run, sizeof run));
    run.io.data_offset = sizeof run - 1u;
    CHECK(!boot_io_payload_valid(&run, sizeof run + 2u));
    run.io.data_offset = UINT64_MAX;
    CHECK(!boot_io_payload_valid(&run, sizeof run + 2u));
    run.io.data_offset = sizeof run;
    run.io.size = 4u;
    run.io.count = UINT32_MAX;
    CHECK(!boot_io_payload_valid(&run, sizeof run + 4096u));
    run.io.size = 255u;
    run.io.count = UINT32_MAX;
    CHECK(!boot_io_payload_valid(&run, sizeof run + 4096u));
}

static void check_restore(void) {
    const uint64_t last_page = GUEST_RAM_SIZE / GUEST_PAGE_SIZE - 1u;
    const uint64_t bits[] = {0u, 1u}, bad_padding[] = {0u, 2u};
    CHECK(boot_dirty_bitmap_valid(0u, 65u, bits, 2u));
    CHECK(boot_dirty_bitmap_valid(last_page, 1u, bits, 1u));
    CHECK(!boot_dirty_bitmap_valid(0u, 65u, bits, 1u));
    CHECK(!boot_dirty_bitmap_valid(0u, 65u, bad_padding, 2u));
    CHECK(!boot_dirty_bitmap_valid(0u, 64u, bits, 2u));
    CHECK(!boot_dirty_bitmap_valid(last_page, 2u, bits, 2u));
    CHECK(!boot_dirty_bitmap_valid(UINT64_MAX, 1u, bits, 1u));
    CHECK(!boot_dirty_bitmap_valid(0u, UINT64_MAX, bits, 2u));

    /* [start, end) is half-open and interior: start > WARM_GUEST_LOW_GPA and
     * end <= WARM_GUEST_HIGH_GPA (leaving Slot 2 >= 2 pages for high witnesses). */
    CHECK(boot_hybrid_span_valid(0x100000u, 0x120000u));
    CHECK(boot_hybrid_span_valid(WARM_GUEST_LOW_GPA + GUEST_PAGE_SIZE, WARM_GUEST_HIGH_GPA));
    CHECK(!boot_hybrid_span_valid(WARM_GUEST_LOW_GPA, 0x120000u));
    CHECK(!boot_hybrid_span_valid(0x100000u, WARM_GUEST_HIGH_GPA + GUEST_PAGE_SIZE));
    CHECK(!boot_hybrid_span_valid(0x100001u, 0x120000u));
    CHECK(!boot_hybrid_span_valid(0x120000u, 0x100000u));
    CHECK(!boot_hybrid_span_valid(0x100000u, GUEST_RAM_SIZE));

    uint8_t guest = 0, clean = 0;
    CHECK(!boot_snapshot_ram_valid(&guest, &clean, GUEST_RAM_SIZE - 1u));
    CHECK(!boot_snapshot_ram_valid(&guest, MAP_FAILED, GUEST_RAM_SIZE));
    CHECK(!boot_snapshot_ram_valid(&guest, &guest, GUEST_RAM_SIZE));
    /* No byte is read by this metadata guard. The real mappings are exercised by the witness. */
    CHECK(boot_snapshot_ram_valid(&guest, &clean, GUEST_RAM_SIZE));

    CHECK(!boot_path_arg_valid(""));
    CHECK(!boot_path_arg_valid("--"));
    CHECK(!boot_path_arg_valid("--kernel"));
    CHECK(boot_path_arg_valid("-"));
    CHECK(boot_path_arg_valid("disk.img"));
}

int main(void) {
    check_io();
    check_restore();
    return 0;
}
