/* AlienOS Capstone AlienFS signed policy view check, shared by the kernel and the Files service
 * (after capstone_policy_tables.h). Verification and grant lookup live in MIR-verified Typed
 * Alien-S (capstone_fspol_leaves.aln) driven by Pure-Alien x64_fspol_emit.aln (x64_fspol.o). */
#ifndef CAPSTONE_FS_POLICY_H
#define CAPSTONE_FS_POLICY_H
#include <stddef.h>
#include <stdint.h>

_Static_assert(
    sizeof(struct cap_fs_space_row) == 40 && offsetof(struct cap_fs_space_row, owner_dom) == 4 &&
        offsetof(struct cap_fs_space_row, min_cls) == 8 &&
        offsetof(struct cap_fs_space_row, max_bytes) == 16 &&
        offsetof(struct cap_fs_space_row, max_snap_bytes) == 24 &&
        offsetof(struct cap_fs_space_row, max_objs) == 32 &&
        offsetof(struct cap_fs_space_row, max_ckpt_bytes) == 36 &&
        sizeof(struct cap_fs_grant_row) == 16 && offsetof(struct cap_fs_grant_row, cap_kind) == 8 &&
        offsetof(struct cap_fs_grant_row, op_mask) == 9 &&
        offsetof(struct cap_fs_grant_row, type_mask) == 10 &&
        offsetof(struct cap_fs_grant_row, sink_mask) == 12 &&
        offsetof(struct cap_fs_grant_row, meta_mask) == 13 &&
        offsetof(struct cap_fs_grant_row, max_cls) == 14 &&
        offsetof(struct cap_fs_grant_row, flags) == 15 && sizeof(struct cap_fs_sealed_row) == 72 &&
        offsetof(struct cap_fs_sealed_row, type_bit) == 4 &&
        offsetof(struct cap_fs_sealed_row, conf_cls) == 8 &&
        offsetof(struct cap_fs_sealed_row, size) == 16 &&
        offsetof(struct cap_fs_sealed_row, label_len) == 24 &&
        offsetof(struct cap_fs_sealed_row, label) == 32 &&
        offsetof(struct cap_fs_sealed_row, cid) == 40,
    "cap_fs policy row ABI mismatch with capstone_fspol_leaves.aln & x64_fspol_emit.aln");

extern int cap_fs_aosp1_view_ok(void);
extern int cap_fs_aosbs1_view_ok(void);
extern const struct cap_fs_grant_row *cap_fs_grant(uint32_t dom, uint64_t sid);
extern const void *const g_fspol_cfg[11];

#define CAP_FSPOL_CFG_INIT                                                                         \
  {CAP_AOSP1_BYTES,                                                                                \
   (const void *)sizeof CAP_AOSP1_BYTES,                                                           \
   CAP_AOSBS1_BYTES,                                                                               \
   (const void *)sizeof CAP_AOSBS1_BYTES,                                                          \
   CAP_FS_SPACES,                                                                                  \
   (const void *)sizeof CAP_FS_SPACES,                                                             \
   CAP_FS_GRANTS,                                                                                  \
   (const void *)sizeof CAP_FS_GRANTS,                                                             \
   CAP_FS_SEALED,                                                                                  \
   (const void *)sizeof CAP_FS_SEALED,                                                             \
   (const void *)(uintptr_t)CAP_FS_SEALED_LEN}

#endif
