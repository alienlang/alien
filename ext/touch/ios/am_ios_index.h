/* Internal open-addressed index entry. Zero is the empty key and missing value.
 * Hash/probe/put/erase live in the Typed Alien-S leaf `am_ios_s_index_op` (`lib/touch/am_ios_leaf_s.aln`). */
#ifndef ALIEN_TOUCH_IOS_INDEX_H
#define ALIEN_TOUCH_IOS_INDEX_H
#include "../core/am_protocol.h"

typedef struct {
  uint32_t key, value;
} AmIosIndexEntry;
#endif
