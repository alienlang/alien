/* Shared C ABI helpers for native AMPK callers. */
#ifndef AMPK_INTERNAL_H
#define AMPK_INTERNAL_H
#include "ampk_validate.h"
#if defined(__GNUC__) || defined(__clang__)
#define AMPK_INTERNAL __attribute__((visibility("hidden")))
#else
#define AMPK_INTERNAL
#endif
/* One Typed Alien-S slice parameter: a read-only or mutable (pointer, byte length) pair. */
#define AMPK_RO const void *, int64_t
#define AMPK_RW void *, int64_t
static inline int ampk_reject(ampk_diag *d, uint32_t check, uint64_t where) { d->check = check; d->where = where; return AMPK_ERR_FORMAT; }
static inline uint32_t ampk_meta32(const ampk_prefix_info *pi, uint32_t off) { return ampk_le32(pi->meta + off); }
#endif /* AMPK_INTERNAL_H */
