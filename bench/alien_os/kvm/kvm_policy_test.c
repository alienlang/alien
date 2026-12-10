/* Pure host-side unit tests for the K1 I/O port policy, kvm_run payload bounds, CLI parsers and page math.
 * Every check uses CHECK, never assert(), and the file refuses -DNDEBUG so no check can compile away. */
#ifdef NDEBUG
#error "kvm_policy_test.c must not be built with NDEBUG"
#endif

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "kvm_policy.h"

static unsigned checks;

#define CHECK(cond)                                                                          \
    do {                                                                                     \
        ++checks;                                                                            \
        if (!(cond)) {                                                                       \
            fprintf(stderr, "kvm_policy_test FAIL at %s:%d: %s\n", __FILE__, __LINE__, #cond); \
            exit(1);                                                                         \
        }                                                                                    \
    } while (0)

static void test_io_policy(void) {
    /* Only a scalar one-byte OUT to K1_DIAG_PORT (0xe9) is modeled. */
    CHECK(k1_io_allowed(K1_DIAG_PORT, KVM_EXIT_IO_OUT, 1u, 1u));
    CHECK(k1_io_classify(K1_DIAG_PORT, KVM_EXIT_IO_OUT, 1u, 1u) == K1_IO_OK);

    /* Unmodeled ports, including the adjacent boundaries and common legacy ports. */
    static const uint16_t bad_ports[] = {0x00u, 0x80u, K1_DIAG_PORT - 1u, K1_DIAG_PORT + 1u, 0x3f8u, 0x604u, 0xffffu};
    for (size_t i = 0; i < sizeof bad_ports / sizeof bad_ports[0]; ++i) {
        CHECK(!k1_io_allowed(bad_ports[i], KVM_EXIT_IO_OUT, 1u, 1u));
        CHECK(k1_io_classify(bad_ports[i], KVM_EXIT_IO_OUT, 1u, 1u) == K1_IO_BAD_PORT);
        /* The port rule wins even when the direction and width are also wrong. */
        CHECK(k1_io_classify(bad_ports[i], KVM_EXIT_IO_IN, 4u, 7u) == K1_IO_BAD_PORT);
    }

    /* Disallowed directions on the modeled port. */
    CHECK(k1_io_classify(K1_DIAG_PORT, KVM_EXIT_IO_IN, 1u, 1u) == K1_IO_BAD_DIR);
    CHECK(k1_io_classify(K1_DIAG_PORT, 2u, 1u, 1u) == K1_IO_BAD_DIR);
    CHECK(k1_io_classify(K1_DIAG_PORT, 255u, 1u, 1u) == K1_IO_BAD_DIR);
    CHECK(k1_io_classify(K1_DIAG_PORT, KVM_EXIT_IO_IN, 2u, 3u) == K1_IO_BAD_DIR);

    /* Disallowed widths and counts (string I/O included) on the modeled port. */
    static const uint8_t bad_sizes[] = {0u, 2u, 3u, 4u, 8u, 255u};
    for (size_t i = 0; i < sizeof bad_sizes / sizeof bad_sizes[0]; ++i)
        CHECK(k1_io_classify(K1_DIAG_PORT, KVM_EXIT_IO_OUT, bad_sizes[i], 1u) == K1_IO_BAD_WIDTH);
    static const uint32_t bad_counts[] = {0u, 2u, 16u, UINT32_MAX};
    for (size_t i = 0; i < sizeof bad_counts / sizeof bad_counts[0]; ++i)
        CHECK(k1_io_classify(K1_DIAG_PORT, KVM_EXIT_IO_OUT, 1u, bad_counts[i]) == K1_IO_BAD_WIDTH);

    /* Each class maps to its stable diagnostic. */
    CHECK(strcmp(k1_io_reason(K1_IO_BAD_PORT), "access to an unmodeled I/O port") == 0);
    CHECK(strcmp(k1_io_reason(K1_IO_BAD_DIR), "disallowed I/O port direction") == 0);
    CHECK(strcmp(k1_io_reason(K1_IO_BAD_WIDTH), "disallowed I/O access width or count") == 0);
}

static void test_io_payload_bounds(void) {
    struct kvm_run run;
    memset(&run, 0, sizeof(run));
    run.io.size = 1u;
    run.io.count = 1u;
    run.io.data_offset = sizeof(run);

    CHECK(k1_io_payload_valid(&run, sizeof(run) + 1u));
    CHECK(k1_io_payload_valid(&run, sizeof(run) + 4096u));
    CHECK(!k1_io_payload_valid(NULL, sizeof(run) + 4096u));
    CHECK(!k1_io_payload_valid(&run, sizeof(run)));
    CHECK(!k1_io_payload_valid(&run, sizeof(run) - 1u));
    CHECK(!k1_io_payload_valid(&run, 0u));

    /* The payload ends exactly at the mapping end, and one byte past it. */
    run.io.data_offset = sizeof(run) + 63u;
    CHECK(k1_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = sizeof(run) + 64u;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 64u));

    /* Offsets inside struct kvm_run, at zero, and wrapping. */
    run.io.data_offset = sizeof(run) - 1u;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = 0u;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = UINT64_MAX;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.data_offset = UINT64_MAX - 1u;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 64u));

    /* Zero size or count, multi-byte payloads, and 64-bit size * count products that a 32-bit multiply would wrap. */
    run.io.data_offset = sizeof(run);
    run.io.size = 0u;
    run.io.count = 1u;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.size = 1u;
    run.io.count = 0u;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 64u));
    run.io.size = 4u;
    run.io.count = 16u;
    CHECK(k1_io_payload_valid(&run, sizeof(run) + 64u));
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 63u));
    run.io.size = 4u;
    run.io.count = UINT32_MAX;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 4096u));
    run.io.size = 255u;
    run.io.count = UINT32_MAX;
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 4096u));
    run.io.size = 2u;
    run.io.count = UINT32_C(0x80000000); /* 2^32 bytes: wraps to 0 in uint32 arithmetic */
    CHECK(!k1_io_payload_valid(&run, sizeof(run) + 4096u));
}

static void test_cli_parsers(void) {
    CHECK(k1_path_arg_valid("aos.elf"));
    CHECK(k1_path_arg_valid("/dev/kvm"));
    CHECK(k1_path_arg_valid("./kvm_os_bench"));
    CHECK(!k1_path_arg_valid(NULL));
    CHECK(!k1_path_arg_valid(""));
    CHECK(!k1_path_arg_valid("-"));
    CHECK(!k1_path_arg_valid("--"));
    CHECK(!k1_path_arg_valid("--kernel"));
    CHECK(!k1_path_arg_valid("-x"));

    uint64_t out = 999;
    CHECK(k1_parse_u64_range("0", 0u, 3u, &out) && out == 0u);
    CHECK(k1_parse_u64_range("3", 0u, 3u, &out) && out == 3u);
    CHECK(k1_parse_u64_range("1000", 1000u, 50000000u, &out) && out == 1000u);
    CHECK(k1_parse_u64_range("50000000", 1000u, 50000000u, &out) && out == 50000000u);
    CHECK(k1_parse_u64_range("18446744073709551615", 0u, UINT64_MAX, &out) && out == UINT64_MAX);
    out = 7;
    CHECK(!k1_parse_u64_range("18446744073709551616", 0u, UINT64_MAX, &out));
    CHECK(!k1_parse_u64_range("99999999999999999999999", 0u, UINT64_MAX, &out));
    CHECK(!k1_parse_u64_range("", 0u, 3u, &out));
    CHECK(!k1_parse_u64_range(NULL, 0u, 3u, &out));
    CHECK(!k1_parse_u64_range("1", 0u, 3u, NULL));
    CHECK(!k1_parse_u64_range("1", 3u, 0u, &out));
    CHECK(!k1_parse_u64_range(" 1", 0u, 3u, &out));
    CHECK(!k1_parse_u64_range("1 ", 0u, 3u, &out));
    CHECK(!k1_parse_u64_range("+1", 0u, 3u, &out));
    CHECK(!k1_parse_u64_range("-1", 0u, 3u, &out));
    CHECK(!k1_parse_u64_range("1x", 0u, 3u, &out));
    CHECK(!k1_parse_u64_range("0x10", 0u, 100u, &out));
    CHECK(!k1_parse_u64_range("4", 0u, 3u, &out));
    CHECK(!k1_parse_u64_range("999", 1000u, 50000000u, &out));
    CHECK(!k1_parse_u64_range("50000001", 1000u, 50000000u, &out));
    CHECK(out == 7); /* rejected parses never write the output */
}

static void test_page_math(void) {
    CHECK(k1_page_floor(0) == 0);
    CHECK(k1_page_floor(4095) == 0);
    CHECK(k1_page_floor(4096) == 4096);
    CHECK(k1_page_floor(0x40a06c) == 0x40a000);
    CHECK(k1_page_floor(UINT64_MAX) == UINT64_MAX - 4095u);
    CHECK(k1_page_ceil(0) == 0);
    CHECK(k1_page_ceil(1) == 4096);
    CHECK(k1_page_ceil(4096) == 4096);
    CHECK(k1_page_ceil(0x40a06d) == 0x40b000);
    CHECK(k1_page_ceil(UINT64_MAX - 4095u) == UINT64_MAX - 4095u);
    CHECK(k1_page_ceil(UINT64_MAX - 4094u) == UINT64_MAX);
    CHECK(k1_page_ceil(UINT64_MAX) == UINT64_MAX);
}

int main(void) {
    test_io_policy();
    test_io_payload_bounds();
    test_cli_parsers();
    test_page_math();
    printf("K1-POLICY-UNIT PASS checks=%u\n", checks);
    return 0;
}
