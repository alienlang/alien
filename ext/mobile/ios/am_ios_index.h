/* Internal open-addressed index. Zero is the empty key and missing value. */
#ifndef ALIEN_MOBILE_IOS_INDEX_H
#define ALIEN_MOBILE_IOS_INDEX_H
#include "../core/am_protocol.h"

typedef struct {
  uint32_t key, value;
} AmIosIndexEntry;

static inline uint32_t ios_index_hash(uint32_t key) {
  key ^= key >> 16;
  key *= UINT32_C(0x7feb352d);
  return key ^ (key >> 15);
}

/* Capacity is a power of two and at least one bucket is always empty. */
static inline uint32_t ios_index_probe(const AmIosIndexEntry *entries,
                                       uint32_t cap, uint32_t key) {
  uint32_t mask = cap - 1U, i = ios_index_hash(key) & mask;
  while (entries[i].key != 0U && entries[i].key != key)
    i = (i + 1U) & mask;
  return i;
}

static inline uint32_t ios_index_get(const AmIosIndexEntry *entries,
                                     uint32_t cap, uint32_t key) {
  return cap && key ? entries[ios_index_probe(entries, cap, key)].value : 0U;
}

static inline void ios_index_put(AmIosIndexEntry *entries, uint32_t cap,
                                 uint32_t key, uint32_t value) {
  const AmIosIndexEntry entry = {key, value};
  entries[ios_index_probe(entries, cap, key)] = entry;
}

/* Fill holes by shifting entries whose probe chain crosses the hole. This
 * avoids accumulating tombstones on long-running churn-heavy lists. */
static inline void ios_index_erase(AmIosIndexEntry *entries, uint32_t cap,
                                   uint32_t key) {
  uint32_t mask = cap - 1U;
  uint32_t hole = ios_index_probe(entries, cap, key);
  if (entries[hole].key == 0U)
    return;
  for (uint32_t i = (hole + 1U) & mask; entries[i].key; i = (i + 1U) & mask) {
    uint32_t h = ios_index_hash(entries[i].key);
    if (((hole - h) & mask) < ((i - h) & mask)) {
      entries[hole] = entries[i];
      hole = i;
    }
  }
  const AmIosIndexEntry empty = {0, 0};
  entries[hole] = empty;
}
#endif
