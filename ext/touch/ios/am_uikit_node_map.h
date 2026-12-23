/* Private main-thread UIKit registry: unboxed nonzero node IDs own ARC values. */
#ifndef ALIEN_TOUCH_UIKIT_NODE_MAP_H
#define ALIEN_TOUCH_UIKIT_NODE_MAP_H

#include "am_ios_index.h"
#include "am_ios_leaf_s.h"
#include <stdlib.h>

@class AMUIKitNode;

typedef struct {
  uint32_t key;
  AMUIKitNode *__strong value;
} AMUIKitNodeEntry;
_Static_assert(sizeof(AMUIKitNodeEntry) == 16U && offsetof(AMUIKitNodeEntry, key) == 0U, "am_uikit_s_node_index");

typedef struct {
  AMUIKitNodeEntry *entries;
  uint32_t cap, count;
} AMUIKitNodeMap;

/* Typed Alien-S: key's bucket, else the empty one ending its chain; -1 for key 0 or no table. */
static inline int64_t node_map_probe(const AMUIKitNodeMap *map, uint32_t key) {
  return am_uikit_s_node_index((uint32_t *)(void *)map->entries, map->cap, key, 0);
}

static inline AMUIKitNode *node_map_get(const AMUIKitNodeMap *map, uint32_t key) {
  int64_t i = map->count ? node_map_probe(map, key) : -1;
  return i >= 0 ? map->entries[i].value : NULL;
}

/* Callers reserve and check absence before adding a nonzero key. */
static inline void node_map_add(AMUIKitNodeMap *map, uint32_t key, AMUIKitNode *value) {
  int64_t i = node_map_probe(map, key);
  if (i < 0)
    return;
  map->entries[i].key = key;
  map->entries[i].value = value;
  ++map->count;
}

/* Clear strong slots individually; never realloc/memcpy/memset live ARC slots. */
static inline void node_map_clear(AMUIKitNodeMap *map) {
  if (!map->count) return;
  map->count = 0;
  for (uint32_t i = 0; i < map->cap; ++i)
    if (map->entries[i].key) { map->entries[i].key = 0; map->entries[i].value = NULL; }
}

static inline void node_map_dispose(AMUIKitNodeMap *map) {
  node_map_clear(map);
  free(map->entries);
  *map = (AMUIKitNodeMap){0};
}

/* Keep >= half buckets empty; leave old map intact on OOM. */
static inline bool node_map_reserve_insert(AMUIKitNodeMap *map) {
  if (map->count < map->cap / 2U) return true;
  uint64_t cap = map->cap ? (uint64_t)map->cap * 2U : 16U;
  if (cap > UINT32_MAX || cap > SIZE_MAX / sizeof(*map->entries)) return false;
  AMUIKitNodeEntry *entries = calloc((size_t)cap, sizeof(*entries));
  if (!entries) return false;
  AMUIKitNodeMap grown = {entries, (uint32_t)cap, 0}, old = *map;
  for (uint32_t i = 0; i < old.cap; ++i)
    if (old.entries[i].key) node_map_add(&grown, old.entries[i].key, old.entries[i].value);
  *map = grown;
  node_map_dispose(&old);
  return true;
}

/* Backward-shift erase (leaf step: next hole, -1 at chain end); keep removed ARC node alive until chain is repaired. */
static inline void node_map_erase(AMUIKitNodeMap *map, uint32_t key) {
  int64_t hole = map->count ? node_map_probe(map, key) : -1;
  if (hole < 0 || !map->entries[hole].key)
    return;
  __attribute__((objc_precise_lifetime)) AMUIKitNode *removed = map->entries[hole].value;
  (void)removed;
  for (int64_t i; (i = am_uikit_s_node_index((uint32_t *)(void *)map->entries, map->cap, hole, 1)) >= 0; hole = i)
    map->entries[hole].value = map->entries[i].value;
  map->entries[hole].value = NULL;
  --map->count;
}

/* Full-table walk without allocation; reconciler rejects nested writes. */
static inline AMUIKitNode *node_map_next(const AMUIKitNodeMap *map, uint32_t *i) {
  while (map->count && *i < map->cap) {
    const AMUIKitNodeEntry *entry = &map->entries[(*i)++];
    if (entry->key) return entry->value;
  }
  return NULL;
}

#endif
