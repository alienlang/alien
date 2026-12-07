/* Pure host-side unit tests for K3 I/O port policy, kvm_run payload bounds, layout parity, and CLI parsers. */
#ifdef NDEBUG
#error "kvm_md_policy_test.c must not be built with NDEBUG"
#endif

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "kvm_md_policy.h"

#define CHECK(cond) do {                                                                       \
    if (!(cond)) {                                                                             \
        fprintf(stderr, "kvm_md_policy_test FAIL at %s:%d: %s\n", __FILE__, __LINE__, #cond);  \
        exit(1);                                                                               \
    }                                                                                          \
} while (0)

static void test_io_policy(void) {
    /* Only scalar 1-byte OUT to EXIT_PORT (0xf4) is permitted. */
    CHECK(kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_OUT, 1u, 1u));

    /* Unmodeled ports, including adjacent boundaries and common x86 legacy ports. */
    CHECK(!kmd_io_allowed(0x00u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!kmd_io_allowed(0x80u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!kmd_io_allowed(0xe9u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT - 1u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT + 1u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!kmd_io_allowed(0x3f8u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!kmd_io_allowed(0x604u, KVM_EXIT_IO_OUT, 2u, 1u));
    CHECK(!kmd_io_allowed(0xffffu, KVM_EXIT_IO_OUT, 1u, 1u));

    /* Disallowed directions, widths, and counts on EXIT_PORT. */
    CHECK(!kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_IN, 1u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT, 2u, 1u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT, 255u, 1u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_OUT, 0u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_OUT, 2u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_OUT, 4u, 1u));
    CHECK(!kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_OUT, 1u, 0u));
    CHECK(!kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_OUT, 1u, 2u));
    CHECK(!kmd_io_allowed(EXIT_PORT, KVM_EXIT_IO_OUT, 1u, UINT32_MAX));
}

static void test_io_payload_bounds(void) {
    struct kvm_run run;
    memset(&run, 0, sizeof(run));
    run.io.size = 1u;
    run.io.count = 1u;
    run.io.data_offset = sizeof(run);

    CHECK(kmd_io_payload_valid(&run, sizeof(run) + 1u));
    CHECK(kmd_io_payload_valid(&run, sizeof(run) + 4096u));
    CHECK(!kmd_io_payload_valid(NULL, sizeof(run) + 4096u));
    CHECK(!kmd_io_payload_valid(&run, sizeof(run)));
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) - 1u));

    /* Offset before end of struct kvm_run or past mmap end. */
    run.io.data_offset = sizeof(run) - 1u;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = 0u;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = sizeof(run) + 64u;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = UINT64_MAX;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 64u));

    /* Zero size or count, and 64-bit size * count overflow cases. */
    run.io.data_offset = sizeof(run);
    run.io.size = 0u;
    run.io.count = 1u;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.size = 1u;
    run.io.count = 0u;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.size = 4u;
    run.io.count = UINT32_MAX;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 4096u));
    run.io.size = 255u;
    run.io.count = UINT32_MAX;
    CHECK(!kmd_io_payload_valid(&run, sizeof(run) + 4096u));
}

static void test_cli_and_layout(void) {
    CHECK(kmd_path_arg_valid("aos.elf"));
    CHECK(kmd_path_arg_valid("/dev/kvm"));
    CHECK(kmd_path_arg_valid("-"));
    CHECK(!kmd_path_arg_valid(NULL));
    CHECK(!kmd_path_arg_valid(""));
    CHECK(!kmd_path_arg_valid("--"));
    CHECK(!kmd_path_arg_valid("--kernel"));

    uint64_t out = 999;
    CHECK(kmd_parse_u64_range("0", 0u, 3u, &out) && out == 0u);
    CHECK(kmd_parse_u64_range("3", 0u, 3u, &out) && out == 3u);
    CHECK(kmd_parse_u64_range("3600", 1u, 3600u, &out) && out == 3600u);
    CHECK(kmd_parse_u64_range("18446744073709551615", 0u, UINT64_MAX, &out) && out == UINT64_MAX);
    CHECK(!kmd_parse_u64_range("18446744073709551616", 0u, UINT64_MAX, &out));
    CHECK(!kmd_parse_u64_range("99999999999999999999999", 0u, UINT64_MAX, &out));
    CHECK(!kmd_parse_u64_range("", 0u, 3u, &out));
    CHECK(!kmd_parse_u64_range(" 1", 0u, 3u, &out));
    CHECK(!kmd_parse_u64_range("1 ", 0u, 3u, &out));
    CHECK(!kmd_parse_u64_range("+1", 0u, 3u, &out));
    CHECK(!kmd_parse_u64_range("-1", 0u, 3u, &out));
    CHECK(!kmd_parse_u64_range("1x", 0u, 3u, &out));
    CHECK(!kmd_parse_u64_range("4", 0u, 3u, &out));
    CHECK(!kmd_parse_u64_range("0", 1u, 3600u, &out));

    /* FNV-1a vector cross-checked with kvm_md_build.aln. */
    static const uint8_t msg[] = "Hello, AlienOS K3!";
    const uint64_t h = kmd_fnv1a64(msg, sizeof(msg) - 1u);
    CHECK(h == UINT64_C(4268009621150056365));

    struct kmd_aos_layout l = {
        .magic = KMD_LAYOUT_MAGIC,
        .version = KMD_LAYOUT_VERSION,
        .entry = G_IMG_LO + 0xc0u,
        .rx_lo = G_IMG_LO,
        .rx_filesz = 7051u,
        .rx_pg_hi = G_IMG_LO + 8192u,
        .rw_lo = G_IMG_LO + 8192u,
        .file_size = 8192u,
        .trap_off = 7039u,
        .fn_count = KMD_ROUTINES_COUNT,
        .elf_hash = h,
        .offsets_hash = h ^ UINT64_C(0x55),
    };
    CHECK(kmd_layout_matches(&l, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                             l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    CHECK(!kmd_layout_matches(NULL, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    /* Per-field mutation checks across every field of struct kmd_aos_layout. */
    struct kmd_aos_layout m = l;
    m.magic ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.version ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.entry ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.rx_lo ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.rx_filesz ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.rx_pg_hi ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.rw_lo ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.file_size ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.trap_off ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.fn_count = 19u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.elf_hash ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
    m = l; m.offsets_hash ^= 1u;
    CHECK(!kmd_layout_matches(&m, l.entry, l.rx_lo, l.rx_filesz, l.rx_pg_hi, l.rw_lo,
                              l.file_size, l.trap_off, l.elf_hash, l.offsets_hash));
}

int main(void) {
    test_io_policy();
    test_io_payload_bounds();
    test_cli_and_layout();
    puts("K3-POLICY-UNIT PASS");
    return 0;
}
