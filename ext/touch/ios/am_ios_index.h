/* Internal open-addressed index entry and hash. Zero is the empty key and missing value.
 * Probe/put/erase live in the Typed Alien-S leaf `am_ios_s_index_op` (`lib/touch/am_ios_leaf_s.aln`). */
#ifndef ALIEN_TOUCH_IOS_INDEX_H
#define ALIEN_TOUCH_IOS_INDEX_H
#include "../core/am_protocol.h"

typedef struct {
  uint32_t key, value;
} AmIosIndexEntry;

static inline uint32_t ios_index_hash(uint32_t key) {
  key ^= key >> 16;
  key *= UINT32_C(0x7feb352d);
  return key ^ (key >> 15);
}
#endif
