/* Pure host-side K1 policy shared by kvm_os_bench.c and kvm_policy_probe.aln: the fail-closed KVM_EXIT_IO
 * port/width/direction rules, overflow-safe kvm_run payload bounds, and strict CLI argument parsers. */
#ifndef ALIEN_OS_K1_POLICY_H
#define ALIEN_OS_K1_POLICY_H

#include <linux/kvm.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

/* Exit status for "no usable /dev/kvm" in KVM-only modes (the automake/ctest skip convention). */
#define EXIT_NO_KVM 77

/* The only modeled port: one-byte supervisor diagnostics (the debug-console convention at 0xe9). */
#define K1_DIAG_PORT 0xe9u

enum { K1_IO_OK, K1_IO_BAD_PORT, K1_IO_BAD_DIR, K1_IO_BAD_WIDTH };

/* Classify one KVM_EXIT_IO: the port is checked first, then the direction, then width and count. */
static inline int k1_io_classify(uint16_t port, uint8_t dir, uint8_t size, uint32_t count) {
    if (port != (uint16_t)K1_DIAG_PORT)
        return K1_IO_BAD_PORT;
    if (dir != KVM_EXIT_IO_OUT)
        return K1_IO_BAD_DIR;
    if (size != 1u || count != 1u)
        return K1_IO_BAD_WIDTH;
    return K1_IO_OK;
}

/* Fail-closed K1 port policy: only scalar one-byte OUT writes to K1_DIAG_PORT are modeled. */
static inline int k1_io_allowed(uint16_t port, uint8_t dir, uint8_t size, uint32_t count) {
    return k1_io_classify(port, dir, size, count) == K1_IO_OK;
}

/* Stable diagnostic for each rejected class (the test suite matches these strings). */
static inline const char *k1_io_reason(int cls) {
    switch (cls) {
    case K1_IO_OK: return "modeled diagnostic write";
    case K1_IO_BAD_PORT: return "access to an unmodeled I/O port";
    case K1_IO_BAD_DIR: return "disallowed I/O port direction";
    default: return "disallowed I/O access width or count";
    }
}

/* Overflow-safe bounds check on the shared kvm_run I/O payload before forming a data pointer. */
static inline int k1_io_payload_valid(const struct kvm_run *run, size_t map_size) {
    if (!run || map_size < sizeof(*run))
        return 0;
    if (run->io.size == 0u || run->io.count == 0u)
        return 0;
    const uint64_t off = run->io.data_offset;
    const uint64_t bytes = (uint64_t)run->io.size * (uint64_t)run->io.count;
    return off >= sizeof(*run) && off <= map_size && bytes <= (uint64_t)map_size - off;
}

/* Reject empty or option-like path arguments (for example `--kernel --kvm-dev`). */
static inline int k1_path_arg_valid(const char *path) {
    return path != NULL && path[0] != '\0' && path[0] != '-';
}

/* Parse a strict unsigned decimal integer in [lo, hi]; reject signs, whitespace, junk, and overflow. */
static inline int k1_parse_u64_range(const char *s, uint64_t lo, uint64_t hi, uint64_t *out) {
    if (!s || !s[0] || !out || lo > hi)
        return 0;
    uint64_t v = 0;
    for (size_t i = 0; s[i] != '\0'; ++i) {
        const unsigned char ch = (unsigned char)s[i];
        if (ch < '0' || ch > '9')
            return 0;
        const uint64_t d = (uint64_t)(ch - '0');
        if (v > (UINT64_MAX - d) / 10u)
            return 0;
        v = v * 10u + d;
    }
    if (v < lo || v > hi)
        return 0;
    *out = v;
    return 1;
}

/* Exact 4 KiB page floor and overflow-safe page ceiling (UINT64_MAX when the ceiling would wrap). */
static inline uint64_t k1_page_floor(uint64_t a) {
    return a & ~(uint64_t)4095u;
}

static inline uint64_t k1_page_ceil(uint64_t a) {
    return a > UINT64_MAX - 4095u ? UINT64_MAX : (a + 4095u) & ~(uint64_t)4095u;
}

#endif /* ALIEN_OS_K1_POLICY_H */
