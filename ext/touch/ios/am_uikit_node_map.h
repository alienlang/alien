/* Private main-thread UIKit registry: unboxed nonzero node IDs own ARC values. */
#ifndef ALIEN_TOUCH_UIKIT_NODE_MAP_H
#define ALIEN_TOUCH_UIKIT_NODE_MAP_H

#include "am_ios_index.h"
#include <stdlib.h>

@class AMUIKitNode;

typedef struct {
  uint32_t key;
  AMUIKitNode *__strong value;
} AMUIKitNodeEntry;

typedef struct {
  AMUIKitNodeEntry *entries;
  uint32_t cap, count;
} AMUIKitNodeMap;

static inline uint32_t node_map_probe(const AMUIKitNodeMap *map, uint32_t key) {
  uint32_t mask = map->cap - 1U, i = ios_index_hash(key) & mask;
  while (map->entries[i].key && map->entries[i].key != key)
    i = (i + 1U) & mask;
  return i;
}

static inline AMUIKitNode *node_map_get(const AMUIKitNodeMap *map, uint32_t key) {
  return key && map->count ? map->entries[node_map_probe(map, key)].value : NULL;
}

/* Callers reserve and check absence before adding a nonzero key. */
static inline void node_map_add(AMUIKitNodeMap *map, uint32_t key,
                                AMUIKitNode *value) {
  AMUIKitNodeEntry *entry = &map->entries[node_map_probe(map, key)];
  entry->key = key;
  entry->value = value;
  ++map->count;
}

/* Clear strong slots individually, including before freeing a rehashed table.
 * Never realloc, memcpy, or memset slots with live ARC references. */
static inline void node_map_clear(AMUIKitNodeMap *map) {
  if (!map->count)
    return;
  map->count = 0;
  for (uint32_t i = 0; i < map->cap; ++i) {
    if (map->entries[i].key) {
      map->entries[i].key = 0;
      map->entries[i].value = NULL;
    }
  }
}

static inline void node_map_dispose(AMUIKitNodeMap *map) {
  node_map_clear(map);
  free(map->entries);
  *map = (AMUIKitNodeMap){0};
}

/* Keep at least half the buckets empty, and leave the old map intact on OOM. */
static inline bool node_map_reserve_insert(AMUIKitNodeMap *map) {
  if (map->count < map->cap / 2U)
    return true;
  uint64_t cap = map->cap ? (uint64_t)map->cap * 2U : 16U;
  if (cap > UINT32_MAX || cap > SIZE_MAX / sizeof(*map->entries))
    return false;
  AMUIKitNodeEntry *entries = calloc((size_t)cap, sizeof(*entries));
  if (!entries)
    return false;
  AMUIKitNodeMap grown = {entries, (uint32_t)cap, 0};
  AMUIKitNodeMap old = *map;
  for (uint32_t i = 0; i < old.cap; ++i)
    if (old.entries[i].key)
      node_map_add(&grown, old.entries[i].key, old.entries[i].value);
  *map = grown;
  node_map_dispose(&old);
  return true;
}

/* Backward-shift deletion, including clusters that wrap past the last slot.
 * Keep the removed node alive until its probe chain has been repaired. */
static inline void node_map_erase(AMUIKitNodeMap *map, uint32_t key) {
  if (!key || !map->count)
    return;
  uint32_t mask = map->cap - 1U, hole = node_map_probe(map, key);
  AMUIKitNodeEntry *entries = map->entries;
  if (!entries[hole].key)
    return;
  __attribute__((objc_precise_lifetime)) AMUIKitNode *removed = entries[hole].value;
  (void)removed;
  for (uint32_t i = (hole + 1U) & mask; entries[i].key; i = (i + 1U) & mask) {
    uint32_t h = ios_index_hash(entries[i].key) & mask;
    if (((hole - h) & mask) < ((i - h) & mask)) {
      entries[hole].key = entries[i].key;
      entries[hole].value = entries[i].value;
      hole = i;
    }
  }
  entries[hole].key = 0;
  entries[hole].value = NULL;
  --map->count;
}

/* Full-table walk without allocating an allValues array. The reconciler is
 * the only mutator and rejects nested writes from UIKit callbacks. */
static inline AMUIKitNode *node_map_next(const AMUIKitNodeMap *map, uint32_t *i) {
  while (map->count && *i < map->cap) {
    const AMUIKitNodeEntry *entry = &map->entries[(*i)++];
    if (entry->key)
      return entry->value;
  }
  return NULL;
}

#endif
