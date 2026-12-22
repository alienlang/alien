/* AMPK structural validation (Sections 4.1-4.3, 7.3 steps 2 & 6, Appendix A; freestanding). */
#ifndef AMPK_VALIDATE_H
#define AMPK_VALIDATE_H

#include "ampk_format.h"
#include "ampk_numerics.h"

typedef struct { uint32_t kind, flags; uint64_t offset, size; uint32_t align; } ampk_section;
typedef struct {
    uint64_t file_size;
    uint32_t count;
    ampk_section sec[AMPK_SLOTS];
    int idx[7];
    uint64_t unknown_optional;
    const uint8_t *meta;
} ampk_prefix_info;
typedef struct { uint32_t check; uint64_t where; } ampk_diag;

int ampk_validate_prefix(const uint8_t *prefix, uint64_t observed_size, int wasm32,
                         ampk_prefix_info *out, ampk_diag *diag);
int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *diag);

#endif /* AMPK_VALIDATE_H */
