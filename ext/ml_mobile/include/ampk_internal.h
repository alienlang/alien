/* Runtime helpers, and the validator ABI that Typed Alien-S uses. */
#ifndef AMPK_INTERNAL_H
#define AMPK_INTERNAL_H
#include "ampk_plan.h"
#if defined(__GNUC__) || defined(__clang__)
#define AMPK_INTERNAL __attribute__((visibility("hidden")))
#else
#define AMPK_INTERNAL
#endif
#ifdef __cplusplus
#define AMPK_EXTERN_C extern "C"
#else
#define AMPK_EXTERN_C
#endif
/* One Typed Alien-S slice parameter: a read-only or mutable (pointer, byte length) pair. */
#define AMPK_RO const void *, int64_t
#define AMPK_RW void *, int64_t
static inline uint32_t ampk_meta32(const ampk_prefix_info *pi, uint32_t off) { return ampk_le32(pi->meta + off); }
/* Literals in the validator leaves. */
#ifndef __cplusplus
#define AMPK_AT(t, f, n) (offsetof(t, f) == (n))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && sizeof(ampk_section) == AMPK_SLOT_BYTES &&
    AMPK_AT(ampk_section, kind, AMPK_S_KIND) && AMPK_AT(ampk_section, flags, AMPK_S_FLAGS) && AMPK_AT(ampk_section, offset, AMPK_S_OFFSET) &&
    AMPK_AT(ampk_section, size, AMPK_S_SIZE) && AMPK_AT(ampk_section, align, AMPK_S_ALIGN), "AMPK slot ABI");
_Static_assert(sizeof(ampk_prefix_info) == 576 && AMPK_AT(ampk_prefix_info, file_size, 0) && AMPK_AT(ampk_prefix_info, count, 8) &&
    AMPK_AT(ampk_prefix_info, sec, 16) && AMPK_AT(ampk_prefix_info, idx, 528) && AMPK_AT(ampk_prefix_info, unknown_optional, 560) &&
    AMPK_AT(ampk_prefix_info, meta, 568) && sizeof(ampk_diag) == 16 && AMPK_AT(ampk_diag, check, 0) && AMPK_AT(ampk_diag, where, 8), "AMPK validator ABI");
_Static_assert(AMPK_OP_SLOTS == 6 && AMPK_BUF_MAX_OPS_PER_PROG == 256 && AMPK_INIT_RECENT_WRITES == 16 && AMPK_VIEW_COUNT_MAX == 65536 && AMPK_BUFFER_COUNT_MAX == 1024 && AMPK_OP_COUNT_MAX == 65536 &&
    AMPK_VALUE_LIMIT == (UINT64_C(1) << 48) && AMPK_STATIC_REGION_MAX == (UINT64_C(1) << 32), "PLAN bounds");
#undef AMPK_AT
#endif
#endif /* AMPK_INTERNAL_H */
