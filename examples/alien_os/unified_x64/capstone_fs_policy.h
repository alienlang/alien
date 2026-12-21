/* AlienOS Capstone AlienFS signed policy view check, shared by the kernel and the Files service (after
 * capstone_policy_tables.h). Verification and grant lookup live in MIR-verified freestanding Typed Alien-S
 * (capstone_fspol_leaves.aln, .text.alien_fspol), linked into both cap_files.elf and k_kdomain.o. */
#ifndef CAPSTONE_FS_POLICY_H
#define CAPSTONE_FS_POLICY_H
#include <stddef.h>
#include <stdint.h>

_Static_assert(sizeof(struct cap_fs_space_row) == 40 && offsetof(struct cap_fs_space_row, owner_dom) == 4 &&
                   offsetof(struct cap_fs_space_row, min_cls) == 8 && offsetof(struct cap_fs_space_row, max_bytes) == 16 &&
                   offsetof(struct cap_fs_space_row, max_snap_bytes) == 24 && offsetof(struct cap_fs_space_row, max_objs) == 32 &&
                   offsetof(struct cap_fs_space_row, max_ckpt_bytes) == 36 && sizeof(struct cap_fs_grant_row) == 16 &&
                   offsetof(struct cap_fs_grant_row, cap_kind) == 8 && offsetof(struct cap_fs_grant_row, op_mask) == 9 &&
                   offsetof(struct cap_fs_grant_row, type_mask) == 10 && offsetof(struct cap_fs_grant_row, sink_mask) == 12 &&
                   offsetof(struct cap_fs_grant_row, meta_mask) == 13 && offsetof(struct cap_fs_grant_row, max_cls) == 14 &&
                   offsetof(struct cap_fs_grant_row, flags) == 15 && sizeof(struct cap_fs_sealed_row) == 72 &&
                   offsetof(struct cap_fs_sealed_row, type_bit) == 4 && offsetof(struct cap_fs_sealed_row, conf_cls) == 8 &&
                   offsetof(struct cap_fs_sealed_row, size) == 16 && offsetof(struct cap_fs_sealed_row, label_len) == 24 &&
                   offsetof(struct cap_fs_sealed_row, cid) == 40,
               "cap_fs policy row ABI mismatch with capstone_fspol_leaves.aln");

extern int64_t fspol_leaf_aosp1_ok(const uint8_t *aosp1, int64_t alen, const uint8_t *spaces, int64_t slen,
                                   const uint8_t *grants, int64_t glen);
extern int64_t fspol_leaf_aosbs1_step(const uint8_t *rem, int64_t rlen, const uint8_t *row, int64_t rowlen,
                                      const uint8_t *label, int64_t llen);
extern int64_t fspol_leaf_grant_idx(const uint8_t *grants, int64_t glen, int64_t dom, int64_t sid);

static inline int cap_fs_aosp1_view_ok(void) {
    return fspol_leaf_aosp1_ok(CAP_AOSP1_BYTES, (int64_t)sizeof CAP_AOSP1_BYTES, (const uint8_t *)CAP_FS_SPACES,
                               (int64_t)sizeof CAP_FS_SPACES, (const uint8_t *)CAP_FS_GRANTS, (int64_t)sizeof CAP_FS_GRANTS) == 1;
}
static inline int cap_fs_aosbs1_view_ok(void) {
    int64_t off = fspol_leaf_aosbs1_step(CAP_AOSBS1_BYTES, (int64_t)sizeof CAP_AOSBS1_BYTES, 0, 0, 0, CAP_FS_SEALED_LEN);
    for (uint32_t i = 0; off > 0 && i < CAP_FS_SEALED_LEN; ++i) {
        if (!CAP_FS_SEALED[i].label) return 0;
        int64_t d = fspol_leaf_aosbs1_step(CAP_AOSBS1_BYTES + off, (int64_t)sizeof CAP_AOSBS1_BYTES - off,
                                           (const uint8_t *)&CAP_FS_SEALED[i], (int64_t)sizeof CAP_FS_SEALED[i],
                                           (const uint8_t *)CAP_FS_SEALED[i].label, CAP_FS_SEALED[i].label_len);
        off = d > 0 ? off + d : -1;
    }
    return off == (int64_t)sizeof CAP_AOSBS1_BYTES;
}
static inline const struct cap_fs_grant_row *cap_fs_grant(uint32_t dom, uint64_t sid) {
    int64_t idx = fspol_leaf_grant_idx((const uint8_t *)CAP_FS_GRANTS, (int64_t)sizeof CAP_FS_GRANTS, dom, (int64_t)sid);
    return idx >= 0 ? &CAP_FS_GRANTS[idx] : 0;
}

#endif
