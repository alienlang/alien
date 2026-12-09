/* AMPK structural validation (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.1 to 4.3, 7.3 steps 2 and 6, and
 * Appendix A). Freestanding: every function reads caller-owned bytes only and allocates nothing. Each
 * rejection names the rule (an AMPK_CHK_* id of ampk_format.h) so tests can compare it with the Alien
 * checker in lib/ml_mobile/ampk_check.aln. */
#ifndef AMPK_VALIDATE_H
#define AMPK_VALIDATE_H

#include "ampk_format.h"
#include "ampk_numerics.h"

/* One section descriptor as validated. */
typedef struct {
    uint32_t kind;
    uint32_t flags;
    uint64_t offset;
    uint64_t size;
    uint32_t align;
} ampk_section;

/* What the prefix determines: the sections (slot order is offset order), the index of each known kind
 * (-1 when absent), the unknown optional bytes, and the raw META fixed prefix. */
typedef struct {
    uint64_t file_size;
    uint32_t count;
    ampk_section sec[AMPK_SLOTS];
    int idx[7];
    uint64_t unknown_optional;
    const uint8_t *meta;
} ampk_prefix_info;

/* The rule a rejection broke and where (a byte offset or an index, for diagnostics). */
typedef struct {
    uint32_t check;
    uint64_t where;
} ampk_diag;

/* Step 2: validate the 1,152-byte prefix of a file of observed_size bytes. wasm32 selects the 2^32 file
 * limit. Returns AMPK_OK or AMPK_ERR_FORMAT with diag set; out->meta points into prefix. */
int ampk_validate_prefix(const uint8_t *prefix, uint64_t observed_size, int wasm32, ampk_prefix_info *out,
                         ampk_diag *diag);

/* Step 6: validate the TENSORS section (its slab copy) against the prefix: exact length, ids, types and
 * layouts, dimensions, recomputed sizes, alignment and spans. pi must come from an accepted prefix (AMPK_ERR_ARG
 * otherwise). Returns AMPK_OK or AMPK_ERR_FORMAT. */
int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *diag);

#endif /* AMPK_VALIDATE_H */
