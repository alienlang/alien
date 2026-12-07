/* Pure host-side I/O port, kvm_run payload, guest layout metadata, and CLI policy helpers for K3. */
#ifndef ALIEN_OS_K3_POLICY_H
#define ALIEN_OS_K3_POLICY_H

#include <linux/kvm.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#include "kvm_md.h"

#define KMD_LAYOUT_MAGIC   UINT64_C(0x4b334c41594f5554) /* "K3LAYOUT" */
#define KMD_LAYOUT_VERSION UINT64_C(1)
#define KMD_ROUTINES_COUNT UINT64_C(20)
#define KMD_EXIT_NO_KVM    77

/* Host-only build metadata emitted alongside aos.elf so embedded and --layout loads verify exact parity. */
struct kmd_aos_layout {
    uint64_t magic;
    uint64_t version;
    uint64_t entry;
    uint64_t rx_lo;
    uint64_t rx_filesz;
    uint64_t rx_pg_hi;
    uint64_t rw_lo;
    uint64_t file_size;
    uint64_t trap_off;
    uint64_t fn_count;
    uint64_t elf_hash;
    uint64_t offsets_hash;
};
_Static_assert(sizeof(struct kmd_aos_layout) == 12 * sizeof(uint64_t), "kmd_aos_layout ABI");

/* Fail-closed K3 port policy: only 1-byte scalar OUT writes to EXIT_PORT (0xf4) are modeled. */
static inline int kmd_io_allowed(uint16_t port, uint8_t dir, uint8_t size, uint32_t count) {
    return port == (uint16_t)EXIT_PORT && dir == KVM_EXIT_IO_OUT && size == 1u && count == 1u;
}

/* Overflow-safe bounds check on the shared kvm_run I/O payload before forming a data pointer. */
static inline int kmd_io_payload_valid(const struct kvm_run *run, size_t map_size) {
    if (!run || map_size < sizeof(*run))
        return 0;
    if (run->io.size == 0u || run->io.count == 0u)
        return 0;
    const uint64_t off = run->io.data_offset;
    const uint64_t bytes = (uint64_t)run->io.size * (uint64_t)run->io.count;
    return off >= sizeof(*run) && off <= (uint64_t)map_size && bytes <= (uint64_t)map_size - off;
}

/* Reject empty or option-like path arguments (e.g., `--kernel --kvm-dev`). */
static inline int kmd_path_arg_valid(const char *path) {
    return path != NULL && path[0] != '\0' && strncmp(path, "--", 2) != 0;
}

/* Parse a strict unsigned decimal integer in [lo, hi]; reject signs, whitespace, junk, and overflow. */
static inline int kmd_parse_u64_range(const char *s, uint64_t lo, uint64_t hi, uint64_t *out) {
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

/* Unsigned 64-bit FNV-1a digest matching kvm_md_build.aln bit-for-bit. */
static inline uint64_t kmd_fnv1a64(const uint8_t *buf, size_t len) {
    uint64_t h = UINT64_C(14695981039346656037);
    for (size_t i = 0; i < len; ++i)
        h = (h ^ (uint64_t)buf[i]) * UINT64_C(1099511628211);
    return h;
}

/* Validate kmd_aos_layout invariants against parsed ELF segment geometry and digest hashes. */
static inline int kmd_layout_matches(const struct kmd_aos_layout *l, uint64_t entry, uint64_t rx_lo,
                                     uint64_t rx_filesz, uint64_t rx_pg_hi, uint64_t rw_lo,
                                     uint64_t file_size, uint64_t trap_off, uint64_t elf_hash,
                                     uint64_t offsets_hash) {
    if (!l)
        return 0;
    return l->magic == KMD_LAYOUT_MAGIC && l->version == KMD_LAYOUT_VERSION &&
           l->entry == entry && l->rx_lo == rx_lo && l->rx_filesz == rx_filesz &&
           l->rx_pg_hi == rx_pg_hi && l->rw_lo == rw_lo && l->file_size == file_size &&
           l->trap_off == trap_off && l->fn_count == KMD_ROUTINES_COUNT &&
           l->elf_hash == elf_hash && l->offsets_hash == offsets_hash;
}

#endif /* ALIEN_OS_K3_POLICY_H */
