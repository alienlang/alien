/* Pure host-side I/O port, kvm_run payload, and CLI argument policy helpers for K4. */
#ifndef ALIEN_OS_K4_POLICY_H
#define ALIEN_OS_K4_POLICY_H

#include <linux/kvm.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "kvm_abi.h"

/* Fail-closed K4 port policy: only 1-byte scalar OUT writes to K4_PORT (0xe9) are modeled. */
static inline int k4_io_allowed(uint16_t port, uint8_t dir, uint8_t size, uint32_t count) {
    return port == (uint16_t)K4_PORT && dir == KVM_EXIT_IO_OUT && size == 1u && count == 1u;
}

/* Overflow-safe bounds check on the shared kvm_run I/O payload before forming a data pointer. */
static inline int k4_io_payload_valid(const struct kvm_run *run, size_t map_size) {
    if (!run || map_size < sizeof(*run))
        return 0;
    if (run->io.size == 0u || run->io.count == 0u)
        return 0;
    const uint64_t off = run->io.data_offset;
    const uint64_t bytes = (uint64_t)run->io.size * (uint64_t)run->io.count;
    return off >= sizeof(*run) && off <= map_size && bytes <= (uint64_t)map_size - off;
}

/* Reject empty or option-like path arguments (e.g., `--kernel --kvm-dev`). */
static inline int k4_path_arg_valid(const char *path) {
    return path != NULL && path[0] != '\0' && strncmp(path, "--", 2) != 0;
}

/* Parse a strict unsigned decimal integer in [lo, hi]; reject signs, whitespace, junk, and overflow. */
static inline int k4_parse_u64_range(const char *s, uint64_t lo, uint64_t hi, uint64_t *out) {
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

#endif /* ALIEN_OS_K4_POLICY_H */
