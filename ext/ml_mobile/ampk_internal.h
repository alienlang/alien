/* Private helpers shared across the AMPK structural and plan validators (ext/ml_mobile/ampk_validate.c and
 * ext/ml_mobile/ampk_plan.c). Every product checked here stays below 2^48 (Section 4.1). */
#ifndef AMPK_INTERNAL_H
#define AMPK_INTERNAL_H

#include "ampk_validate.h"

/* Record a structural rejection (check id and offset/index) and return AMPK_ERR_FORMAT. */
static inline int ampk_reject(ampk_diag *d, uint32_t check, uint64_t where) {
    d->check = check;
    d->where = where;
    return AMPK_ERR_FORMAT;
}

/* A u32 field of the accepted META fixed prefix. */
static inline uint32_t ampk_meta32(const ampk_prefix_info *pi, uint32_t off) {
    return ampk_le32(pi->meta + off);
}

/* a * b when it stays below 2^48, else UINT64_MAX (operands below 2^48 too). */
static inline uint64_t ampk_mul48(uint64_t a, uint64_t b) {
    if (a >= AMPK_VALUE_LIMIT || b >= AMPK_VALUE_LIMIT) return UINT64_MAX;
    if (a != 0 && b > (AMPK_VALUE_LIMIT - 1) / a) return UINT64_MAX;
    return a * b;
}

/* Block geometry of a data type: elements per block and bytes per block (layout 0). Returns 0 for an unknown type. */
static inline int ampk_block_geometry(uint32_t dt, uint32_t *elems, uint32_t *bytes) {
    switch (dt) {
        case AMPK_DT_F32: *elems = 1; *bytes = 4; return 1;
        case AMPK_DT_F16: *elems = 1; *bytes = 2; return 1;
        case AMPK_DT_Q4_0: *elems = 32; *bytes = 18; return 1;
        case AMPK_DT_Q8_0: *elems = 32; *bytes = 34; return 1;
        case AMPK_DT_Q4_K: *elems = 256; *bytes = 144; return 1;
        case AMPK_DT_Q6_K: *elems = 256; *bytes = 210; return 1;
        default: return 0;
    }
}

#endif /* AMPK_INTERNAL_H */
