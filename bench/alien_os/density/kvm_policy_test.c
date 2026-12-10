/* Pure host-side unit tests for K4 I/O port policy, kvm_run payload bounds, and CLI parsers. */
#ifdef NDEBUG
#error "kvm_policy_test.c must not be built with NDEBUG"
#endif

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "kvm_policy.h"

#define CHECK(cond) do {                                                                       \
    if (!(cond)) {                                                                             \
        fprintf(stderr, "kvm_policy_test FAIL at %s:%d: %s\n", __FILE__, __LINE__, #cond);     \
        exit(1);                                                                               \
    }                                                                                          \
} while (0)

static void test_io_policy(void) {
    /* Only scalar 1-byte OUT to K4_PORT (0xe9) is permitted. */
    CHECK(k4_io_allowed(K4_PORT, KVM_EXIT_IO_OUT, 1u, 1u));

    /* Unmodeled ports, including adjacent boundaries and common x86 legacy ports. */
    CHECK(!k4_io_allowed(0x00u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!k4_io_allowed(0x80u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!k4_io_allowed(K4_PORT - 1u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!k4_io_allowed(K4_PORT + 1u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!k4_io_allowed(0x3f8u, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(!k4_io_allowed(0x604u, KVM_EXIT_IO_OUT, 2u, 1u));
    CHECK(!k4_io_allowed(0xffffu, KVM_EXIT_IO_OUT, 1u, 1u));

    /* Disallowed directions, widths, and counts on K4_PORT. */
    CHECK(!k4_io_allowed(K4_PORT, KVM_EXIT_IO_IN, 1u, 1u));
    CHECK(!k4_io_allowed(K4_PORT, 2u, 1u, 1u));
    CHECK(!k4_io_allowed(K4_PORT, 255u, 1u, 1u));
    CHECK(!k4_io_allowed(K4_PORT, KVM_EXIT_IO_OUT, 0u, 1u));
    CHECK(!k4_io_allowed(K4_PORT, KVM_EXIT_IO_OUT, 2u, 1u));
    CHECK(!k4_io_allowed(K4_PORT, KVM_EXIT_IO_OUT, 4u, 1u));
    CHECK(!k4_io_allowed(K4_PORT, KVM_EXIT_IO_OUT, 1u, 0u));
    CHECK(!k4_io_allowed(K4_PORT, KVM_EXIT_IO_OUT, 1u, 2u));
    CHECK(!k4_io_allowed(K4_PORT, KVM_EXIT_IO_OUT, 1u, UINT32_MAX));
}

static void test_io_payload_bounds(void) {
    struct kvm_run run;
    memset(&run, 0, sizeof(run));
    run.io.size = 1u;
    run.io.count = 1u;
    run.io.data_offset = sizeof(run);

    CHECK(k4_io_payload_valid(&run, sizeof(run) + 1u));
    CHECK(k4_io_payload_valid(&run, sizeof(run) + 4096u));
    CHECK(!k4_io_payload_valid(NULL, sizeof(run) + 4096u));
    CHECK(!k4_io_payload_valid(&run, sizeof(run)));
    CHECK(!k4_io_payload_valid(&run, sizeof(run) - 1u));

    /* Offset before end of struct kvm_run or past mmap end. */
    run.io.data_offset = sizeof(run) - 1u;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = 0u;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = sizeof(run) + 64u;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = UINT64_MAX;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 64u));

    /* Zero size or count, and 64-bit size * count overflow cases. */
    run.io.data_offset = sizeof(run);
    run.io.size = 0u;
    run.io.count = 1u;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.size = 1u;
    run.io.count = 0u;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.size = 4u;
    run.io.count = UINT32_MAX;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 4096u));
    run.io.size = 255u;
    run.io.count = UINT32_MAX;
    CHECK(!k4_io_payload_valid(&run, sizeof(run) + 4096u));
}

static void test_cli_parsers(void) {
    CHECK(k4_path_arg_valid("kvm_guest.elf"));
    CHECK(k4_path_arg_valid("/dev/kvm"));
    CHECK(k4_path_arg_valid("-"));
    CHECK(!k4_path_arg_valid(NULL));
    CHECK(!k4_path_arg_valid(""));
    CHECK(!k4_path_arg_valid("--"));
    CHECK(!k4_path_arg_valid("--kernel"));

    uint64_t out = 999;
    CHECK(k4_parse_u64_range("0", 0u, 3u, &out) && out == 0u);
    CHECK(k4_parse_u64_range("3", 0u, 3u, &out) && out == 3u);
    CHECK(k4_parse_u64_range("3600", 1u, 3600u, &out) && out == 3600u);
    CHECK(k4_parse_u64_range("18446744073709551615", 0u, UINT64_MAX, &out) && out == UINT64_MAX);
    CHECK(!k4_parse_u64_range("18446744073709551616", 0u, UINT64_MAX, &out));
    CHECK(!k4_parse_u64_range("99999999999999999999999", 0u, UINT64_MAX, &out));
    CHECK(!k4_parse_u64_range("", 0u, 3u, &out));
    CHECK(!k4_parse_u64_range(" 1", 0u, 3u, &out));
    CHECK(!k4_parse_u64_range("1 ", 0u, 3u, &out));
    CHECK(!k4_parse_u64_range("+1", 0u, 3u, &out));
    CHECK(!k4_parse_u64_range("-1", 0u, 3u, &out));
    CHECK(!k4_parse_u64_range("1x", 0u, 3u, &out));
    CHECK(!k4_parse_u64_range("4", 0u, 3u, &out));
    CHECK(!k4_parse_u64_range("0", 1u, 3600u, &out));
}

int main(void) {
    test_io_policy();
    test_io_payload_bounds();
    test_cli_parsers();
    puts("K4-POLICY-UNIT PASS");
    return 0;
}
