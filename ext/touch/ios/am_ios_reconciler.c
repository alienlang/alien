/* Full two-pass AMBP v1 reconciler and transactional iOS host adapter. */
#include "am_ios_reconciler.h"
#include "am_ios_index.h"
#include "am_ambp_stream.h"

#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ && (defined(__unix__) || defined(__APPLE__))
#include <pthread.h>
#define IOS_HAS_OWNER_THREAD 1
#endif
#if !defined(AM_HOST_ALLOC) && !defined(AM_NO_HOST_ALLOC) && defined(__STDC_HOSTED__) && __STDC_HOSTED__
#define AM_HOST_ALLOC 1
#endif
#ifdef AM_HOST_ALLOC
#include <stdlib.h>
#else
extern void *calloc(size_t, size_t);
extern void *realloc(void *, size_t);
extern void free(void *);
#endif
#define ios_calloc(n, s) calloc((n), (s))
#define ios_realloc(p, s) realloc((p), (s))
#define ios_free(p) free((p))
#define IOS_EVENT_SLOTS (AM_EV_KIND_MAX_UI + 1U)
#define IOS_NODE_EMPTY  ((uint8_t)AM_VIEW_KIND_COUNT_UI)

typedef struct { uint8_t *bytes; uint16_t len; } IosString;
typedef struct { int32_t w, h, st, sb, sl, sr, kb; } IosViewportEnv;
_Static_assert(sizeof(IosViewportEnv) == 7U * sizeof(int32_t), "IosViewportEnv has no padding");
_Static_assert(AM_NATIVE_KIND_MAX_BYTES <= 255U, "native_kind_len fits in uint8_t");
typedef enum { AM_ROLE_MAIN_ROOT = 1, AM_ROLE_CHILD = 2, AM_ROLE_PRES_ROOT = 3, AM_ROLE_DETACHED_NEW = 4 } IosNodeRole;

typedef struct {
  uint32_t node_id;
  uint8_t kind, frame_role;
  uint16_t subtree_h;
  uint32_t parent_id, *children, child_count, child_cap, handlers[IOS_EVENT_SLOTS], field_id;
  int32_t scroll_content_h, x, y, w, h;
  uint32_t committed_text_rev, local_text_rev;
  int64_t scroll_target_y_q4;
  uint32_t scroll_jump_seq, last_scroll_sample_seq, last_create, last_frame;
  const uint8_t *text;
  uint16_t text_len;
  uint8_t native_kind[AM_NATIVE_KIND_MAX_BYTES], native_kind_len;
  bool has_frame, owns_children, reparented, saw_text, saw_text_rev, saw_list_window, saw_scroll_to, scroll_restore;
  AmIosListWindow list;
} ShadowNode;

typedef struct { uint32_t screen_id, root_id; uint8_t kind; IosString title; } ShadowPresentation;
typedef struct { uint32_t list_id; int64_t logical_scroll_y_q4; uint32_t sent_scroll_gen, sent_sample_seq, sent_jump_seq; } PendingScroll;
typedef struct { AmIosIndexEntry *entries; uint32_t cap, count; } IosIndex;

/* Staging overlay holds only touched IDs; tombstones mask committed entries, untouched children are borrowed. */
typedef struct ShadowTree {
  const struct ShadowTree *base;
  ShadowNode *nodes;
  IosIndex ids, fields, lists;
  uint32_t count, cap, root_id;
  ShadowPresentation present[AM_IOS_MAX_PRESENT_DEPTH];
  uint8_t present_count;
  bool owns_present, oom;
} ShadowTree;

struct AmIosHost {
  AmApp *app;
  uint32_t profile;
  AMUIKitOps ops;
  void *ops_ctx;
  ShadowTree live, stage;
  uint32_t committed_view_epoch, committed_frame_seq, measure_env_gen;
  int32_t display_scale_q4, prev_scale_q4;
  IosViewportEnv w3_env, pend_w3_env;
  bool w3_has_env, pending_w3_env, pending_scale_rollback;
  /* Bounded 16-entry drop-newest deep-link FIFO (sec. A.5.4). */
  struct { uint32_t code_epoch; uint16_t len; uint8_t route[2049]; } dl_fifo[16];
  uint32_t dl_head, dl_count;
  uint64_t next_bind_incarnation;
  AmBpOp *decoded_ops;
  uint32_t decoded_ops_cap;
  PendingScroll *pending_scrolls;
  IosIndex pending_idx;
  uint32_t pending_scroll_count, pending_scroll_cap;
  bool apply_in_progress, bulk_update_in_progress, full_reset_in_progress, deferred_destroy, needs_full_reset;
  AmAmbsHostGate ambs_gate;
  uint8_t *ambs_buf;
  bool ambs_gate_active;
  AmVarList varlist;
  int32_t *varlist_heights;
  int64_t *varlist_bit;
  bool varlist_inited;
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  /* Lazy dev-only AmDevTape; tape_pending borrows in-flight raw AMEV until commit. */
  AmDevTape *dev_tape;
  bool dev_tape_recording;
  const uint8_t *tape_pending;
  size_t tape_pending_len;
#endif
#ifdef IOS_HAS_OWNER_THREAD
  pthread_t owner_thread;
#endif
};

static bool on_owner_thread(const AmIosHost *h) {
  if (!h) return false;
#ifdef IOS_HAS_OWNER_THREAD
  return pthread_equal(h->owner_thread, pthread_self()) != 0;
#else
  return true;
#endif
}
static int owner_status(const AmIosHost *h) { return !h ? AM_ERR_INVALID : (on_owner_thread(h) ? AM_OK : AM_ERR_THREAD); }
static int host_ready_guard(const AmIosHost *h, bool valid_args) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  return (!h->app || !valid_args) ? AM_ERR_INVALID : (h->apply_in_progress ? AM_ERR_BUSY : AM_OK);
}
static void *grow_pow2(void *buf, uint32_t *cap_io, uint64_t need, uint32_t init, uint32_t max_cap, size_t elem_sz) {
  uint64_t c = *cap_io ? *cap_io : init;
  while (c < need) c = (c > max_cap / 2U) ? max_cap : c * 2U;
  if (c > SIZE_MAX / elem_sz) return NULL;
  void *p = ios_realloc(buf, (size_t)c * elem_sz);
  if (p) *cap_io = (uint32_t)c;
  return p;
}

static void string_clear(IosString *s) { ios_free(s->bytes); *s = (IosString){0}; }
static int string_set(IosString *s, const uint8_t *p, uint16_t len) {
  uint8_t *copy = NULL;
  if (len) {
    if (!(copy = (uint8_t *)ios_calloc(len, 1U))) return AM_ERR_OOM;
    am_memcpy(copy, p, len);
  }
  string_clear(s);
  s->bytes = copy; s->len = len;
  return AM_OK;
}

static uint32_t index_get(const IosIndex *m, uint32_t key) { return ios_index_get(m->entries, m->cap, key); }
static void index_add(IosIndex *m, uint32_t key, uint32_t val) { ios_index_put(m->entries, m->cap, key, val); ++m->count; }
static void index_remove(IosIndex *m, uint32_t key) { ios_index_erase(m->entries, m->cap, key); --m->count; }
static void ios_index_free(IosIndex *m) { ios_free(m->entries); *m = (IosIndex){0}; }
static bool index_reserve(IosIndex *m, uint64_t count) {
  if (count > UINT32_MAX / 2U) return false;
  if (count <= m->cap / 2U) return true;
  uint64_t cap = m->cap ? m->cap : 16U;
  while (cap / 2U < count) cap *= 2U;
  if (cap > UINT32_MAX || cap > SIZE_MAX / sizeof(*m->entries)) return false;
  AmIosIndexEntry *p = ios_calloc((size_t)cap, sizeof(*p));
  if (!p) return false;
  for (uint32_t i = 0; i < m->cap; ++i)
    if (m->entries[i].key) ios_index_put(p, (uint32_t)cap, m->entries[i].key, m->entries[i].value);
  ios_free(m->entries);
  m->entries = p; m->cap = (uint32_t)cap;
  return true;
}

/* O(1) pending-scroll index keyed by list_id -> (slot + 1); kept in lockstep with pending_scrolls[]. */
static uint32_t pending_slot(const AmIosHost *h, uint32_t list_id) {
  uint32_t s = index_get(&h->pending_idx, list_id);
  return s ? s - 1U : UINT32_MAX;
}
static void pending_remove(AmIosHost *h, uint32_t slot) {
  index_remove(&h->pending_idx, h->pending_scrolls[slot].list_id);
  uint32_t last = --h->pending_scroll_count;
  if (slot != last) {
    h->pending_scrolls[slot] = h->pending_scrolls[last];
    ios_index_put(h->pending_idx.entries, h->pending_idx.cap, h->pending_scrolls[slot].list_id, slot + 1U);
  }
}
static PendingScroll *pending_get(AmIosHost *h, uint32_t list_id) {
  if (!list_id) return NULL;
  uint32_t slot = pending_slot(h, list_id);
  if (slot != UINT32_MAX) return &h->pending_scrolls[slot];
  uint64_t need = (uint64_t)h->pending_scroll_count + 1U;
  if (need > UINT32_MAX || !index_reserve(&h->pending_idx, need)) return NULL;
  if (need > h->pending_scroll_cap) {
    PendingScroll *p = grow_pow2(h->pending_scrolls, &h->pending_scroll_cap, need, 8U, UINT32_MAX, sizeof(*p));
    if (!p) return NULL;
    h->pending_scrolls = p;
  }
  uint32_t idx = h->pending_scroll_count++;
  index_add(&h->pending_idx, list_id, idx + 1U);
  PendingScroll *p = &h->pending_scrolls[idx];
  *p = (PendingScroll){.list_id = list_id};
  return p;
}
static void retire_scroll_acks(AmIosHost *h, const AmPatchEnvelope *env) {
  for (uint32_t i = 0; i < env->committed_scroll_ack_count; ++i) {
    const AmScrollAckReceipt *ack = &env->committed_scroll_acks[i];
    uint32_t slot = pending_slot(h, ack->list_id);
    if (slot != UINT32_MAX && h->pending_scrolls[slot].sent_scroll_gen == ack->origin_scroll_gen &&
        h->pending_scrolls[slot].sent_sample_seq == ack->sample_seq)
      pending_remove(h, slot);
  }
}

static void present_clear(ShadowTree *t) {
  if (t->owns_present) for (uint32_t i = 0; i < t->present_count; ++i) string_clear(&t->present[i].title);
  t->present_count = 0; t->owns_present = false;
}
static void tree_clear(ShadowTree *t) {
  for (uint32_t i = 0; i < t->count; ++i) if (t->nodes[i].owns_children) ios_free(t->nodes[i].children);
  present_clear(t);
  ios_free(t->nodes); ios_index_free(&t->ids); ios_index_free(&t->fields); ios_index_free(&t->lists);
  am_memset(t, 0, sizeof(*t));
}
static ShadowNode *node_local(ShadowTree *t, uint32_t id) {
  uint32_t slot = index_get(&t->ids, id);
  return slot ? &t->nodes[slot - 1U] : NULL;
}
static const ShadowNode *node_find_c(const ShadowTree *t, uint32_t id) {
  uint32_t slot = index_get(&t->ids, id);
  if (slot) return t->nodes[slot - 1U].kind == IOS_NODE_EMPTY ? NULL : &t->nodes[slot - 1U];
  return t->base ? node_find_c(t->base, id) : NULL;
}
static bool tree_reserve(ShadowTree *t, uint64_t count) {
  if (count > UINT32_MAX || !index_reserve(&t->ids, count)) return false;
  if (count <= t->cap) return true;
  ShadowNode *p = grow_pow2(t->nodes, &t->cap, count, 16U, UINT32_MAX, sizeof(*t->nodes));
  if (!p) return false;
  t->nodes = p;
  return true;
}
static ShadowNode *node_append(ShadowTree *t, uint32_t id) {
  if (!tree_reserve(t, (uint64_t)t->count + 1U)) { t->oom = true; return NULL; }
  index_add(&t->ids, id, ++t->count);
  return &t->nodes[t->count - 1U];
}
/* Copy scalars on first write; children stay borrowed until edited. */
static ShadowNode *node_stage(ShadowTree *t, uint32_t id) {
  ShadowNode *n = node_local(t, id);
  if (n) return n->kind == IOS_NODE_EMPTY ? NULL : n;
  const ShadowNode *old = t->base ? node_find_c(t->base, id) : NULL;
  if (!old || !(n = node_append(t, id))) return NULL;
  *n = *old;
  n->owns_children = n->reparented = n->saw_text = n->saw_text_rev = n->saw_list_window = n->saw_scroll_to = false;
  n->last_create = n->last_frame = 0;
  return n;
}

static int tree_create(ShadowTree *t, uint32_t id, uint8_t kind, uint32_t op) {
  /* Committed IDs may not be recycled in the same frame. */
  if (t->base && node_find_c(t->base, id)) return AM_ERR_INVALID;
  ShadowNode *n = node_local(t, id);
  if (n && n->kind != IOS_NODE_EMPTY) return AM_ERR_INVALID;
  if (!n && !(n = node_append(t, id))) return AM_ERR_OOM;
  *n = (ShadowNode){.node_id = id, .kind = kind, .frame_role = AM_ROLE_DETACHED_NEW, .subtree_h = 1U,
                    .last_create = op, .scroll_content_h = am_prop_i32_default(AM_PROP_SCROLL_CONTENT_H)};
  return AM_OK;
}
/* Compact vector and repair the moved slot's index. */
static void tree_remove_slot(ShadowTree *t, ShadowNode *n) {
  index_remove(&t->ids, n->node_id);
  ShadowNode *last = &t->nodes[--t->count];
  if (n != last) {
    *n = *last;
    ios_index_put(t->ids.entries, t->ids.cap, n->node_id, (uint32_t)(n - t->nodes) + 1U);
  }
}
static void tree_erase(ShadowTree *t, ShadowNode *n) {
  if (n->kind == AM_VIEW_TEXT_FIELD) index_remove(&t->fields, n->field_id);
  if (n->kind == AM_VIEW_LAZY_LIST) index_remove(&t->lists, n->list.list_id);
  ios_free(n->children);
  tree_remove_slot(t, n);
}
static void stage_discard(ShadowTree *t) {
  /* Dense stages clear in bulk; sparse stages erase per node to avoid O(high-water) sweeps. */
  bool dense = t->count >= t->ids.cap / 4U;
  if (dense && t->count) am_memset(t->ids.entries, 0, (size_t)t->ids.cap * sizeof(*t->ids.entries));
  for (uint32_t i = 0; i < t->count; ++i) {
    ShadowNode *n = &t->nodes[i];
    if (!dense) index_remove(&t->ids, n->node_id);
    if (n->owns_children) ios_free(n->children);
    if (n->kind == AM_VIEW_TEXT_FIELD && index_get(&t->fields, n->field_id) == n->node_id) index_remove(&t->fields, n->field_id);
    if (n->kind == AM_VIEW_LAZY_LIST && index_get(&t->lists, n->list.list_id) == n->node_id) index_remove(&t->lists, n->list.list_id);
  }
  t->count = t->ids.count = t->root_id = 0; t->base = NULL; t->oom = false;
  present_clear(t);
}
static bool is_present_root(const ShadowTree *t, uint32_t id) {
  for (uint32_t i = 0; i < t->present_count; ++i) if (t->present[i].root_id == id) return true;
  return false;
}
static int tree_destroy(ShadowTree *t, uint32_t id) {
  ShadowNode *n = node_stage(t, id);
  if (!n || n->parent_id || n->child_count || t->root_id == id || is_present_root(t, id)) return AM_ERR_INVALID;
  if (n->owns_children) ios_free(n->children);
  n->children = NULL; n->owns_children = false; n->kind = IOS_NODE_EMPTY;
  return AM_OK;
}

static bool ancestor(const ShadowTree *t, uint32_t a, uint32_t id) {
  for (uint32_t k = 0; id && k <= AM_MAX_TREE_DEPTH; ++k) {
    if (id == a) return true;
    const ShadowNode *n = node_find_c(t, id);
    if (!n) return false;
    id = n->parent_id;
  }
  return id != 0U;
}
static uint32_t up_depth(const ShadowTree *t, uint32_t id) {
  uint32_t d = 0;
  for (; id && d <= AM_MAX_TREE_DEPTH; ++d) {
    const ShadowNode *n = node_find_c(t, id);
    if (!n) break;
    id = n->parent_id;
  }
  return d;
}
static uint32_t height(const ShadowTree *t, uint32_t id, uint32_t guard) {
  const ShadowNode *n = guard <= AM_MAX_TREE_DEPTH ? node_find_c(t, id) : NULL;
  if (!n) return AM_MAX_TREE_DEPTH + 1U;
  uint32_t best = 0;
  for (uint32_t i = 0; i < n->child_count; ++i) {
    uint32_t h = height(t, n->children[i], guard + 1U);
    if (h > best) best = h;
  }
  return best + 1U;
}
/* subtree_h is a monotone upper bound; walk full ancestor chain without early-stop. */
static bool subtree_h_grow(ShadowTree *t, uint32_t id, uint16_t min_h) {
  for (uint32_t k = 0; id && k <= AM_MAX_TREE_DEPTH; ++k, ++min_h) {
    const ShadowNode *cn = node_find_c(t, id);
    if (!cn) return true;
    if (min_h > cn->subtree_h) {
      ShadowNode *sn = node_stage(t, id);
      if (!sn) return false;
      sn->subtree_h = min_h;
      id = sn->parent_id;
    } else id = cn->parent_id;
  }
  return true;
}
/* Stage both nodes before taking pointers so realloc cannot invalidate either. */
static bool stage_pair(ShadowTree *t, uint32_t pid, uint32_t cid, ShadowNode **p, ShadowNode **c) {
  if (!node_stage(t, pid) || !node_stage(t, cid)) return false;
  *p = node_local(t, pid); *c = node_local(t, cid);
  return true;
}
static uint32_t find_child(const ShadowNode *p, uint32_t cid) {
  uint32_t i = 0;
  while (i < p->child_count && p->children[i] != cid) ++i;
  return i;
}
static bool children_write(ShadowNode *n, uint32_t count) {
  uint32_t cap = n->child_cap;
  if (n->owns_children && count <= cap) return true;
  if (count > cap) cap = cap ? cap * 2U : 4U;
  uint32_t *p = ios_realloc(n->owns_children ? n->children : NULL, (size_t)cap * sizeof(*p));
  if (!p) return false;
  if (!n->owns_children && n->child_count) am_memcpy(p, n->children, (size_t)n->child_count * sizeof(*p));
  n->children = p; n->child_cap = cap; n->owns_children = true;
  return true;
}

static int insert_child(ShadowTree *t, uint32_t pid, uint32_t cid, uint32_t at) {
  ShadowNode *p, *c;
  if (!stage_pair(t, pid, cid, &p, &c)) return AM_ERR_INVALID;
  if (!p || !c || c->parent_id || cid == t->root_id || is_present_root(t, cid) ||
      (c->frame_role != AM_ROLE_CHILD && c->frame_role != AM_ROLE_DETACHED_NEW) ||
      at > p->child_count || p->child_count >= AM_MAX_CHILDREN || ancestor(t, cid, pid))
    return AM_ERR_INVALID;
  uint32_t ud = up_depth(t, pid);
  if (ud + (uint32_t)c->subtree_h > AM_MAX_TREE_DEPTH) {
    uint32_t exact_h = height(t, cid, 0U);
    if (exact_h > AM_MAX_TREE_DEPTH || ud + exact_h > AM_MAX_TREE_DEPTH) return AM_ERR_INVALID;
    c->subtree_h = (uint16_t)exact_h;
  }
  if (!children_write(p, p->child_count + 1U)) return AM_ERR_OOM;
  if (at < p->child_count)
    am_memmove(p->children + at + 1U, p->children + at, (size_t)(p->child_count - at) * sizeof(uint32_t));
  p->children[at] = cid; p->child_count++;
  c->parent_id = pid; c->reparented = true; c->frame_role = AM_ROLE_CHILD;
  return subtree_h_grow(t, pid, (uint16_t)(c->subtree_h + 1U)) ? AM_OK : AM_ERR_OOM;
}
static int remove_child(ShadowTree *t, uint32_t pid, uint32_t cid) {
  ShadowNode *p, *c;
  if (!stage_pair(t, pid, cid, &p, &c) || c->parent_id != pid) return AM_ERR_INVALID;
  uint32_t at = find_child(p, cid);
  if (at == p->child_count) return AM_ERR_INVALID;
  if (!children_write(p, p->child_count)) return AM_ERR_OOM;
  if (++at < p->child_count)
    am_memmove(p->children + at - 1U, p->children + at, (size_t)(p->child_count - at) * sizeof(uint32_t));
  p->child_count--; c->parent_id = 0; c->reparented = true;
  return AM_OK;
}
static int move_child(ShadowTree *t, uint32_t pid, uint32_t cid, uint32_t to) {
  ShadowNode *p = node_stage(t, pid);
  const ShadowNode *c = node_find_c(t, cid);
  if (!p || !c || c->parent_id != pid || to >= p->child_count) return AM_ERR_INVALID;
  uint32_t from = find_child(p, cid);
  if (from == p->child_count) return AM_ERR_INVALID;
  if (from == to) return AM_OK;
  if (!children_write(p, p->child_count)) return AM_ERR_OOM;
  uint32_t val = p->children[from];
  if (from < to) am_memmove(p->children + from, p->children + from + 1U, (size_t)(to - from) * sizeof(uint32_t));
  else am_memmove(p->children + to + 1U, p->children + to, (size_t)(from - to) * sizeof(uint32_t));
  p->children[to] = val;
  return AM_OK;
}
static int parse_present(ShadowTree *t, const AmBpOp *op) {
  if (op->a > AM_IOS_MAX_PRESENT_DEPTH) return AM_ERR_INVALID;
  present_clear(t);
  t->owns_present = true;
  const uint8_t *p = op->payload + 1U;
  for (uint32_t i = 0; i < op->a; ++i) {
    ShadowPresentation *e = &t->present[i];
    e->screen_id = am_rd_u32(p); e->root_id = am_rd_u32(p + 4); e->kind = p[8];
    uint16_t n = am_rd_u16(p + 9);
    ShadowNode *root = node_stage(t, e->root_id);
    if (!root || (root->frame_role != AM_ROLE_PRES_ROOT && root->frame_role != AM_ROLE_DETACHED_NEW))
      return AM_ERR_INVALID;
    root->frame_role = AM_ROLE_PRES_ROOT;
    e->title = (IosString){0};
    int rc = string_set(&e->title, p + 11, n);
    if (rc != AM_OK) return rc;
    t->present_count++; p += 11U + n;
  }
  return AM_OK;
}

/* Field/list IDs are immutable per node; reuse requires this delta to erase the prior owner. */
static int validate_identity(ShadowTree *t, IosIndex *m, const IosIndex *base, uint32_t key, uint32_t id) {
  if (!key) return AM_ERR_INVALID;
  uint32_t old = base ? index_get(base, key) : 0U;
  if (old == id) return AM_OK;
  if (index_get(m, key) || (old && node_find_c(t, old))) return AM_ERR_DUP_KEY;
  if (!index_reserve(m, (uint64_t)m->count + 1U)) return AM_ERR_OOM;
  index_add(m, key, id);
  return AM_OK;
}
static int64_t projected_y(const ShadowNode *parent, int32_t y) {
  return parent && parent->kind == AM_VIEW_LAZY_LIST
             ? parent->list.window_origin_y_q4 - parent->list.logical_base_y_q4 + y : y;
}
static int validate_lazy_list(const AmIosHost *host, ShadowTree *t, ShadowNode *n) {
  int rc = validate_identity(t, &t->lists, t->base ? &t->base->lists : NULL, n->list.list_id, n->node_id);
  if (rc != AM_OK) return rc;
  const ShadowNode *old = t->base ? node_find_c(t->base, n->node_id) : NULL;
  if (n->last_frame && !n->saw_list_window && (!old || !old->has_frame || old->h != n->h)) return AM_ERR_INVALID;
  if (n->list.total_items > AM_MAX_LAZY_TOTAL || n->list.item_h_q4 < AM_LAZY_ITEM_H_MIN ||
      n->list.item_h_q4 > AM_LAZY_ITEM_H_MAX || n->list.first_idx > n->list.end_idx ||
      n->list.end_idx > n->list.total_items || n->list.end_idx - n->list.first_idx > AM_MAX_LAZY_ROWS)
    return AM_ERR_INVALID;
  int64_t expect_content = (int64_t)n->list.total_items * n->list.item_h_q4;
  int64_t expect_origin = (int64_t)n->list.first_idx * n->list.item_h_q4;
  int64_t span = (int64_t)(n->list.end_idx - n->list.first_idx) * n->list.item_h_q4;
  int64_t max_scroll = expect_content > n->h ? expect_content - n->h : 0;
  if (n->list.content_h_q4 != expect_content || n->list.window_origin_y_q4 != expect_origin ||
      span * host->display_scale_q4 > AM_WINDOW_SPAN_MAX_PX * INT64_C(256) ||
      n->list.restore_scroll_y_q4 < 0 || n->list.restore_scroll_y_q4 > max_scroll ||
      !am_lazy_is_viewport_covered(n->list.restore_scroll_y_q4, expect_content, n->h, n->list.logical_base_y_q4,
                                   am_lazy_phys_surface_q4(host->display_scale_q4), expect_origin, span) ||
      n->child_count != n->list.end_idx - n->list.first_idx)
    return AM_ERR_INVALID;
  for (uint32_t k = 0; k < n->child_count; ++k) {
    const ShadowNode *r = node_find_c(t, n->children[k]);
    int64_t py = r ? projected_y(n, r->y) : 0;
    if (!r || !r->has_frame || r->y != (int32_t)((int64_t)k * n->list.item_h_q4) ||
        r->h != n->list.item_h_q4 || py < AM_Q4_COORD_MIN || py > AM_Q4_COORD_MAX)
      return AM_ERR_INVALID;
  }
  int64_t clamped = am_clamp_i64(n->scroll_target_y_q4, 0, max_scroll);
  if (n->saw_scroll_to &&
      (!n->saw_list_window || n->list.jump_seq != n->scroll_jump_seq || n->list.restore_scroll_y_q4 != clamped))
    return AM_ERR_INVALID;
  n->scroll_target_y_q4 = clamped;
  return AM_OK;
}
static int validate_final(const AmIosHost *host, ShadowTree *t) {
  const ShadowNode *root = t->root_id ? node_find_c(t, t->root_id) : NULL;
  if (t->root_id && (!root || root->parent_id)) return AM_ERR_INVALID;
  for (uint32_t i = 0; i < t->present_count; ++i) {
    const ShadowPresentation *e = &t->present[i];
    const ShadowNode *n = node_find_c(t, e->root_id);
    if (!n || n->parent_id || e->root_id == t->root_id) return AM_ERR_INVALID;
    for (uint32_t j = 0; j < i; ++j)
      if (t->present[j].root_id == e->root_id || t->present[j].screen_id == e->screen_id) return AM_ERR_INVALID;
  }
  for (uint32_t i = 0; i < t->count; ++i) {
    ShadowNode *n = &t->nodes[i];
    if (n->kind == AM_VIEW_NATIVE && (n->child_count || !n->native_kind_len)) return AM_ERR_INVALID;
    if (n->kind == AM_VIEW_TEXT_FIELD) {
      if (n->saw_text != n->saw_text_rev) return AM_ERR_INVALID;
      int rc = validate_identity(t, &t->fields, t->base ? &t->base->fields : NULL, n->field_id, n->node_id);
      if (rc != AM_OK) return rc;
    } else if (n->kind == AM_VIEW_LAZY_LIST) {
      int rc = validate_lazy_list(host, t, n);
      if (rc != AM_OK) return rc;
    } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
      int64_t ch = n->scroll_content_h;
      if (ch * host->display_scale_q4 > AM_PHYS_SCROLL_MAX_PX * INT64_C(256)) return AM_ERR_OVERFLOW;
      n->scroll_target_y_q4 = am_clamp_i64(n->scroll_target_y_q4, 0, ch > n->h ? ch - n->h : 0);
    }
  }
  return AM_OK;
}

typedef struct { uint16_t flags; uint32_t epoch, seq, count, frame_run; uint64_t next_bind; bool may_have_lazy; } PatchHeader;

static void write_shadow_frame(ShadowNode *n, const AmBpOp *op, uint32_t number) {
  n->last_frame = number; n->x = op->x; n->y = op->y; n->w = op->w; n->h = op->h; n->has_frame = true;
}
/* Journal pure frame runs on retained non-scroll nodes without staging; flush before any non-frame op. */
static int stage_frame(ShadowTree *cand, AmBpOp *op, PatchHeader *h, uint32_t i) {
  ShadowNode *n;
  if (cand->base && !h->may_have_lazy) {
    if (!(n = node_local(cand, op->node_id))) {
      uint32_t slot = index_get(&cand->base->ids, op->node_id);
      if (!slot) return AM_ERR_INVALID;
      if (cand->base->nodes[slot - 1U].kind != AM_VIEW_SCROLL_VIEW) {
        op->a = slot;
        if (h->frame_run == h->count) h->frame_run = i;
        return AM_OK;
      }
      n = node_stage(cand, op->node_id);
    }
  } else n = node_stage(cand, op->node_id);
  if (!n || n->kind == IOS_NODE_EMPTY) return AM_ERR_INVALID;
  write_shadow_frame(n, op, i + 1U);
  if (h->may_have_lazy) {
    const ShadowNode *parent = node_find_c(cand, n->parent_id);
    /* Row-only frame updates must still validate an otherwise untouched lazy list. */
    if (parent && parent->kind == AM_VIEW_LAZY_LIST) (void)node_stage(cand, parent->node_id);
  }
  return AM_OK;
}
static int flush_frame_run(ShadowTree *cand, const AmBpOp *ops, uint32_t first, uint32_t end) {
  for (uint32_t j = first; j < end; ++j)
    if (ops[j].a) {
      ShadowNode *n = node_stage(cand, ops[j].node_id);
      if (!n) return AM_ERR_OOM;
      write_shadow_frame(n, &ops[j], j + 1U);
    }
  return AM_OK;
}
static bool reserve_decoded_ops(AmIosHost *host, uint32_t count) {
  if (count > AM_MAX_PATCH_OPS) return false;
  if (count <= host->decoded_ops_cap) return true;
  AmBpOp *p = grow_pow2(host->decoded_ops, &host->decoded_ops_cap, count, 16U, AM_MAX_PATCH_OPS, sizeof(*p));
  if (!p) return false;
  host->decoded_ops = p;
  return true;
}
static int bump_bind_incarnation(ShadowNode *n, uint64_t *next_bind) {
  if (*next_bind == UINT64_MAX) return AM_ERR_EPOCH_EXHAUSTED;
  n->list.bind_incarnation = ++(*next_bind);
  n->last_scroll_sample_seq = 0;
  return AM_OK;
}

/* Reuse decoded->a for 1-based stage slot on text pairs so slots survive growth/recreate. */
static int pass1_prop(ShadowTree *cand, AmBpOp *decoded) {
  const AmBpOp op = *decoded;
  const ShadowNode *view = node_find_c(cand, op.node_id);
  if (!view) return AM_ERR_INVALID;
  ShadowNode *n;
  if (op.op == AM_BP_SET_PROP_I32 || op.op == AM_BP_UNSET_PROP) {
    if (op.op == AM_BP_UNSET_PROP &&
        (op.prop_id == AM_PROP_NATIVE_KIND ||
         (view->kind == AM_VIEW_TEXT_FIELD &&
          (op.prop_id == AM_PROP_TEXT || op.prop_id == AM_PROP_TEXT_REV || op.prop_id == AM_PROP_FIELD_ID))))
      return AM_ERR_INVALID;
    if (view->kind == AM_VIEW_SCROLL_VIEW && op.prop_id == AM_PROP_SCROLL_CONTENT_H) {
      if (!(n = node_stage(cand, op.node_id))) return AM_ERR_OOM;
      n->scroll_content_h = op.op == AM_BP_UNSET_PROP ? am_prop_i32_default(op.prop_id) : op.i32;
    } else if (op.op == AM_BP_SET_PROP_I32 && view->kind == AM_VIEW_TEXT_FIELD &&
               (op.prop_id == AM_PROP_FIELD_ID || op.prop_id == AM_PROP_TEXT_REV)) {
      if (!(n = node_stage(cand, op.node_id))) return AM_ERR_OOM;
      if (op.prop_id == AM_PROP_FIELD_ID) {
        uint32_t fid = (uint32_t)op.i32;
        if (!fid || (n->field_id && n->field_id != fid)) return AM_ERR_INVALID;
        n->field_id = fid;
      } else {
        decoded->a = (uint32_t)(n - cand->nodes) + 1U;
        n->saw_text_rev = true; n->committed_text_rev = (uint32_t)op.i32;
      }
    }
    return AM_OK;
  }
  /* AM_BP_SET_PROP_STR */
  if (op.prop_id == AM_PROP_TEXT && view->kind == AM_VIEW_TEXT_FIELD) {
    if (!(n = node_stage(cand, op.node_id))) return AM_ERR_OOM;
    decoded->a = (uint32_t)(n - cand->nodes) + 1U;
    n->saw_text = true; n->text = op.str; n->text_len = (uint16_t)op.str_len;
  } else if (op.prop_id == AM_PROP_NATIVE_KIND) {
    if (view->kind != AM_VIEW_NATIVE || !am_ascii_id_valid(op.str, op.str_len, AM_NATIVE_KIND_MAX_BYTES))
      return AM_ERR_INVALID;
    if (view->native_kind_len) {
      if (view->native_kind_len != op.str_len || am_memcmp(view->native_kind, op.str, op.str_len) != 0)
        return AM_ERR_INVALID;
    } else {
      if (!(n = node_stage(cand, op.node_id))) return AM_ERR_OOM;
      am_memcpy(n->native_kind, op.str, op.str_len);
      n->native_kind_len = (uint8_t)op.str_len;
    }
  } else if (op.prop_id == AM_PROP_NATIVE_CONFIG &&
             (view->kind != AM_VIEW_NATIVE || op.str_len > AM_NATIVE_CONFIG_MAX_BYTES ||
              am_bytes_have_nul(op.str, op.str_len))) {
    return AM_ERR_INVALID;
  }
  return AM_OK;
}

static int pass1_scroll(const AmIosHost *host, ShadowTree *cand, const AmBpOp *op, bool reset, uint64_t *next_bind) {
  ShadowNode *n = node_stage(cand, op->node_id);
  if (!n) return cand->oom ? AM_ERR_OOM : AM_ERR_INVALID;
  if (op->op == AM_BP_BIND_EVENT) {
    if (!am_profile_event_bindable(host->profile, n->kind, op->a)) return AM_ERR_INVALID;
    if (op->a != AM_EV_TAP && !host->ops.bind_event) return AM_IOS_ERR_UNSUPPORTED;
    n->handlers[op->a] = op->b;
    return op->a == AM_EV_SCROLL ? bump_bind_incarnation(n, next_bind) : AM_OK;
  }
  if (op->op == AM_BP_LIST_WINDOW) {
    if (n->kind != AM_VIEW_LAZY_LIST || !host->ops.list_window) return AM_IOS_ERR_UNSUPPORTED;
    if (n->list.list_id && n->list.list_id != op->list_id) return AM_ERR_INVALID;
    /* Decoder verified geometry/origin/content height before deriving logical_base_y_q4. */
    if (reset || !n->list.list_id || n->list.scroll_gen != op->scroll_gen || n->list.jump_seq != op->jump_seq) {
      int rc = bump_bind_incarnation(n, next_bind);
      if (rc != AM_OK) return rc;
    }
    n->list = (AmIosListWindow){
        .list_id = op->list_id, .total_items = op->total, .first_idx = op->first, .end_idx = op->end,
        .item_h_q4 = op->item_h, .content_h_q4 = op->content_h,
        .logical_base_y_q4 = am_lazy_logical_base_q4(
            op->origin, (int64_t)(op->end - op->first) * op->item_h, op->content_h, host->display_scale_q4),
        .window_origin_y_q4 = op->origin, .restore_scroll_y_q4 = op->restore,
        .scroll_gen = op->scroll_gen, .jump_seq = op->jump_seq, .bind_incarnation = n->list.bind_incarnation};
    n->saw_list_window = true;
    return AM_OK;
  }
  if ((n->kind != AM_VIEW_LAZY_LIST && n->kind != AM_VIEW_SCROLL_VIEW) || !host->ops.scroll_to)
    return AM_IOS_ERR_UNSUPPORTED;
  if (op->op == AM_BP_SCROLL_RESTORE && !reset) return AM_ERR_INVALID;
  n->saw_scroll_to = true; n->scroll_restore = op->op == AM_BP_SCROLL_RESTORE; n->scroll_target_y_q4 = op->target;
  if (n->kind == AM_VIEW_SCROLL_VIEW && n->scroll_jump_seq != op->jump_seq) {
    int rc = bump_bind_incarnation(n, next_bind);
    if (rc != AM_OK) return rc;
  }
  n->scroll_jump_seq = op->jump_seq;
  return AM_OK;
}

static int pass1(AmIosHost *host, const uint8_t *buf, size_t len, PatchHeader *h, ShadowTree *cand) {
  int rc = am_ambp_parse_header(buf, len, &h->flags, &h->epoch, &h->seq, &h->count);
  if (rc != AM_OK) return rc;
  bool reset = (h->flags & AMBP_FLAG_FULL_RESET) != 0U;
  if (reset ? (h->seq != 1U || (host->committed_view_epoch && h->epoch == host->committed_view_epoch))
            : (host->needs_full_reset || h->epoch != host->committed_view_epoch ||
               h->seq != host->committed_frame_seq + 1U))
    return AM_ERR_INVALID;
  if (!reserve_decoded_ops(host, h->count)) return AM_ERR_OOM;
  if (!reset) {
    cand->base = &host->live; cand->root_id = host->live.root_id; cand->present_count = host->live.present_count;
    am_memcpy(cand->present, host->live.present, (size_t)cand->present_count * sizeof(*cand->present));
  }
  h->frame_run = h->count;
  h->may_have_lazy = cand->base && cand->base->lists.count;
  uint64_t next_bind = host->next_bind_incarnation;
  size_t pos = AM_AMBP_HDR_SIZE;
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) {
    AmBpOp *decoded = &host->decoded_ops[i];
    if ((rc = am_ambp_next_op_profile(host->profile, buf, len, &pos, decoded)) != AM_OK) break;
    const AmBpOp op = *decoded;
    if (op.op != AM_BP_SET_FRAME && h->frame_run != h->count) {
      if ((rc = flush_frame_run(cand, host->decoded_ops, h->frame_run, i)) != AM_OK) break;
      h->frame_run = h->count;
    }
    switch (op.op) {
    case AM_BP_CREATE:
      h->may_have_lazy |= op.a == AM_VIEW_LAZY_LIST;
      rc = tree_create(cand, op.node_id, (uint8_t)op.a, i + 1U);
      break;
    case AM_BP_SET_ROOT:
      if (op.node_id) {
        ShadowNode *root = node_stage(cand, op.node_id);
        if (!root || root->parent_id ||
            (root->frame_role != AM_ROLE_MAIN_ROOT && root->frame_role != AM_ROLE_DETACHED_NEW))
          { rc = AM_ERR_INVALID; break; }
        root->frame_role = AM_ROLE_MAIN_ROOT;
      }
      cand->root_id = op.node_id;
      break;
    case AM_BP_PRESENT_STACK:
      rc = op.a && !host->ops.present_stack ? AM_IOS_ERR_UNSUPPORTED : parse_present(cand, decoded);
      break;
    case AM_BP_REMOVE_CHILD: rc = remove_child(cand, op.a, op.b); break;
    case AM_BP_DESTROY: rc = tree_destroy(cand, op.node_id); break;
    case AM_BP_MOVE_CHILD: rc = move_child(cand, op.a, op.b, op.c); break;
    case AM_BP_INSERT_CHILD: rc = insert_child(cand, op.a, op.b, op.c); break;
    case AM_BP_SET_PROP_I32: case AM_BP_SET_PROP_STR: case AM_BP_UNSET_PROP: rc = pass1_prop(cand, decoded); break;
    case AM_BP_SET_FRAME: rc = stage_frame(cand, decoded, h, i); break;
    case AM_BP_BIND_EVENT: case AM_BP_LIST_WINDOW: case AM_BP_SCROLL_TO: case AM_BP_SCROLL_RESTORE:
      rc = pass1_scroll(host, cand, decoded, reset, &next_bind); break;
    default: rc = AM_ERR_INVALID; break;
    }
  }
  if (cand->oom) return AM_ERR_OOM;
  if (rc == AM_OK && pos != len) rc = AM_ERR_INVALID;
  h->next_bind = next_bind;
  return rc == AM_OK ? validate_final(host, cand) : rc;
}

static int callback_result(AmIosHost *h, int rc) { return (h->deferred_destroy || rc != AM_OK) ? AM_IOS_ERR_HOST_APPLY : AM_OK; }
static int project_frame(AmIosHost *host, const ShadowNode *n, const ShadowNode *parent) {
  return callback_result(host, host->ops.set_frame(host->ops_ctx, n->node_id, n->x, (int32_t)projected_y(parent, n->y), n->w, n->h));
}
/* Project surviving incarnations: window precedes scroll_to even if wire ops were reordered. */
static int pass2_deferred(AmIosHost *host, const ShadowTree *cand, bool may_have_lazy) {
  int rc = AM_OK;
  for (uint32_t i = 0; i < cand->count && rc == AM_OK; ++i) {
    const ShadowNode *n = &cand->nodes[i];
    if (n->kind == IOS_NODE_EMPTY) continue;
    if (n->saw_text) {
      rc = callback_result(host, host->ops.set_prop_str(host->ops_ctx, n->node_id, AM_PROP_TEXT, n->text, n->text_len));
      if (rc == AM_OK)
        rc = callback_result(host, host->ops.set_prop_i32(host->ops_ctx, n->node_id, AM_PROP_TEXT_REV, am_u32_to_i32(n->committed_text_rev)));
    }
    if (rc == AM_OK && n->saw_list_window) {
      rc = callback_result(host, host->ops.list_window(host->ops_ctx, n->node_id, &n->list));
      for (uint32_t c = 0; c < n->child_count && rc == AM_OK; ++c) rc = project_frame(host, node_find_c(cand, n->children[c]), n);
    }
    if (rc == AM_OK && n->saw_scroll_to)
      rc = callback_result(host, host->ops.scroll_to(host->ops_ctx, n->node_id, n->scroll_target_y_q4, n->scroll_jump_seq,
                                                     n->list.bind_incarnation, n->scroll_restore));
    if (rc != AM_OK || !may_have_lazy || !n->has_frame || (!n->last_frame && !n->reparented)) continue;
    const ShadowNode *parent = node_find_c(cand, n->parent_id);
    if (parent && parent->kind == AM_VIEW_LAZY_LIST) {
      if (!parent->saw_list_window) rc = project_frame(host, n, parent);
    } else if (!n->last_frame && cand->base) {
      /* Retained view leaving a lazy list carries an old projected y; restore raw y. */
      const ShadowNode *old = node_find_c(cand->base, n->node_id);
      const ShadowNode *old_p = old ? node_find_c(cand->base, old->parent_id) : NULL;
      if (old_p && old_p->kind == AM_VIEW_LAZY_LIST) rc = project_frame(host, n, NULL);
    }
  }
  return rc;
}

static int pass2_op(AmIosHost *host, const PatchHeader *h, const ShadowTree *cand, uint32_t i) {
  const AmBpOp op = host->decoded_ops[i];
  switch (op.op) {
  case AM_BP_CREATE: return host->ops.create_view(host->ops_ctx, op.node_id, (AmViewKind)op.a);
  case AM_BP_SET_ROOT: return host->ops.set_root(host->ops_ctx, op.node_id);
  case AM_BP_REMOVE_CHILD: return host->ops.remove_child(host->ops_ctx, op.a, op.b);
  case AM_BP_DESTROY: return host->ops.destroy_view(host->ops_ctx, op.node_id);
  case AM_BP_MOVE_CHILD: return host->ops.move_child(host->ops_ctx, op.a, op.b, op.c);
  case AM_BP_INSERT_CHILD: return host->ops.insert_child(host->ops_ctx, op.a, op.b, op.c);
  case AM_BP_UNSET_PROP: return host->ops.unset_prop(host->ops_ctx, op.node_id, op.prop_id);
  case AM_BP_SET_FRAME: return host->ops.set_frame(host->ops_ctx, op.node_id, op.x, op.y, op.w, op.h);
  case AM_BP_PRESENT_STACK: case AM_BP_LIST_WINDOW: case AM_BP_SCROLL_TO: case AM_BP_SCROLL_RESTORE: return AM_OK;
  case AM_BP_SET_PROP_I32: case AM_BP_SET_PROP_STR:
    if (op.a && cand->nodes[op.a - 1U].kind == AM_VIEW_TEXT_FIELD && i + 1U > cand->nodes[op.a - 1U].last_create)
      return AM_OK; /* Defer only the surviving incarnation's text pair. */
    return op.op == AM_BP_SET_PROP_I32
               ? host->ops.set_prop_i32(host->ops_ctx, op.node_id, op.prop_id, op.i32)
               : host->ops.set_prop_str(host->ops_ctx, op.node_id, op.prop_id, op.str, (uint16_t)op.str_len);
  case AM_BP_BIND_EVENT: {
    const ShadowNode *n = op.a == AM_EV_SCROLL ? node_find_c(cand, op.node_id) : NULL;
    if (n && i + 1U < n->last_create) n = NULL;
    if (!host->ops.bind_event) return host->ops.bind_tap(host->ops_ctx, op.node_id, op.b, h->epoch);
    uint32_t gen = n && n->kind == AM_VIEW_LAZY_LIST ? n->list.scroll_gen : 0U;
    uint32_t jmp = n && n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq : (n ? n->scroll_jump_seq : 0U);
    return host->ops.bind_event(host->ops_ctx, op.node_id, (uint8_t)op.a, op.b, h->epoch,
                                n ? n->list.bind_incarnation : 0U, gen, jmp);
  }
  default: return AM_ERR_INVALID;
  }
}

/* Replay synchronously after Pass 1 validated the full buffer (strings borrow caller bytes). */
static int pass2(AmIosHost *host, const PatchHeader *h, const ShadowTree *cand) {
  int rc = AM_OK;
  bool prev_full_reset = host->full_reset_in_progress;
  if (h->flags & AMBP_FLAG_FULL_RESET) {
    host->full_reset_in_progress = true;
    if ((rc = callback_result(host, host->ops.reset_all(host->ops_ctx))) != AM_OK) {
      host->full_reset_in_progress = prev_full_reset;
      return rc;
    }
  }
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) rc = callback_result(host, pass2_op(host, h, cand, i));
  if (rc == AM_OK) rc = pass2_deferred(host, cand, h->may_have_lazy);
  if (rc == AM_OK && cand->owns_present) {
    AmIosPresentation entries[AM_IOS_MAX_PRESENT_DEPTH];
    for (uint32_t i = 0; i < cand->present_count; ++i)
      entries[i] = (AmIosPresentation){cand->present[i].screen_id, cand->present[i].root_id, cand->present[i].kind,
                                       cand->present[i].title.bytes, cand->present[i].title.len};
    rc = callback_result(host, host->ops.present_stack
                                   ? host->ops.present_stack(host->ops_ctx, entries, cand->present_count, h->epoch)
                                   : (cand->present_count ? AM_IOS_ERR_UNSUPPORTED : AM_OK));
  }
  host->full_reset_in_progress = prev_full_reset;
  return rc == AM_OK ? AM_OK : AM_IOS_ERR_HOST_APPLY;
}

static int measure_once(AmIosHost *host, const AmMeasureEnvelope *m, AmPatchEnvelope *patch, AmMeasureEnvelope *next) {
  if (!host->ops.measure_text || !m->ammq_bytes || m->ammq_len < AM_AMMQ_HDR_SIZE) return AM_IOS_ERR_UNSUPPORTED;
  const uint8_t *q = m->ammq_bytes;
  uint32_t count = am_rd_u32(q + 20);
  size_t qp = AM_AMMQ_HDR_SIZE;
  if (am_rd_u32(q) != AM_MAGIC_AMMQ || am_rd_u16(q + 4) != AM_PROTO_VERSION ||
      am_rd_u64(q + 8) != m->pending_token || am_rd_u32(q + 16) != host->measure_env_gen ||
      count > AM_MAX_MEASURE_BATCH)
    return AM_ERR_MEASURE_ENV;
  size_t bytes = AM_AMMR_HDR_SIZE + (size_t)count * 12U;
  uint8_t *r = (uint8_t *)ios_calloc(bytes, 1U);
  if (!r) return AM_ERR_OOM;
  am_ammr_write_header(r, bytes, am_rd_u16(q + 6), m->pending_token, host->measure_env_gen, count);
  int rc = AM_OK;
  for (uint32_t i = 0; i < count && rc == AM_OK; ++i) {
    if (m->ammq_len - qp < 20U) { rc = AM_ERR_INVALID; break; }
    uint16_t sl = am_rd_u16(q + qp + 18);
    if (m->ammq_len - qp - 20U < sl) { rc = AM_ERR_INVALID; break; }
    int32_t w = 0, hh = 0;
    rc = host->ops.measure_text(host->ops_ctx, am_rd_u16(q + qp + 4), am_rd_u16(q + qp + 6),
                                am_rd_i32(q + qp + 8), am_rd_i32(q + qp + 12), am_rd_u16(q + qp + 16),
                                q + qp + 20, sl, &w, &hh);
    /* Stop immediately if measure_text requested deferred destroy. */
    if (host->deferred_destroy) { rc = AM_IOS_ERR_HOST_APPLY; break; }
    if (rc == AM_OK && (w < 0 || hh < 0 || w > AM_Q4_COORD_MAX || hh > AM_Q4_COORD_MAX)) rc = AM_ERR_INVALID;
    uint8_t *d = r + AM_AMMR_HDR_SIZE + (size_t)i * 12U;
    am_wr_u32(d, am_rd_u32(q + qp)); am_wr_i32(d + 4, w); am_wr_i32(d + 8, hh);
    qp += 20U + sl;
  }
  if (rc == AM_OK && qp != m->ammq_len) rc = AM_ERR_INVALID;
  if (rc == AM_OK && am_rd_u32(q + 16) != host->measure_env_gen) rc = AM_ERR_STALE;
  if (rc == AM_OK) rc = am_app_provide_measures(host->app, m->pending_token, r, bytes, patch, next);
  ios_free(r);
  return rc;
}

static void destroy_now(AmIosHost *h) {
  if (!h) return;
  tree_clear(&h->stage); tree_clear(&h->live);
  ios_free(h->pending_scrolls); ios_index_free(&h->pending_idx); ios_free(h->decoded_ops); ios_free(h->ambs_buf);
  ios_free(h->varlist_heights); ios_free(h->varlist_bit);
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  ios_free(h->dev_tape);
#endif
  if (h->app) am_app_destroy(h->app);
  ios_free(h);
}
static bool ops_ok(const AMUIKitOps *o) {
  return o && o->reset_all && o->create_view && o->destroy_view && o->set_root && o->insert_child &&
         o->remove_child && o->move_child && o->set_frame && o->set_prop_i32 && o->set_prop_str &&
         o->unset_prop && o->bind_tap;
}
AmIosHost *am_ios_host_create(uint32_t mask, const AMUIKitOps *ops, void *ctx) {
  return am_ios_host_create_with_config_profile(AM_PROFILE_LEGACY_V1, mask, ops, ctx, &AM_SLAB_MAX);
}
AmIosHost *am_ios_host_create_with_config(uint32_t mask, const AMUIKitOps *ops, void *ctx, const AmSlabConfig *cfg) {
  return am_ios_host_create_with_config_profile(AM_PROFILE_LEGACY_V1, mask, ops, ctx, cfg);
}
AmIosHost *am_ios_host_create_with_config_profile(uint32_t profile, uint32_t mask, const AMUIKitOps *ops,
                                                  void *ctx, const AmSlabConfig *cfg) {
  if (!am_profile_valid(profile) || !ops_ok(ops) || !am_slab_config_valid(cfg)) return NULL;
  AmIosHost *h = (AmIosHost *)ios_calloc(1, sizeof(*h));
  if (!h) return NULL;
  if (!(h->app = am_app_create_with_config_profile(profile, mask, cfg))) { ios_free(h); return NULL; }
  h->profile = profile; h->ops = *ops; h->ops_ctx = ctx;
#ifdef IOS_HAS_OWNER_THREAD
  h->owner_thread = pthread_self();
#endif
  h->measure_env_gen = 1; h->display_scale_q4 = AM_SCALE_Q4_MIN;
  return h;
}
uint32_t am_ios_host_profile(const AmIosHost *h) { return on_owner_thread(h) ? h->profile : 0U; }
void am_ios_host_destroy(AmIosHost *h) {
  if (!h || !on_owner_thread(h)) return;
  if (h->apply_in_progress) h->deferred_destroy = true;
  else destroy_now(h);
}
#ifndef ALIEN_TOUCH_AOT_ONLY
int am_ios_host_load_bytecode(AmIosHost *h, const uint8_t *b, size_t n) {
  int rc = host_ready_guard(h, b && n);
  return rc != AM_OK ? rc : am_app_load_bytecode(h->app, b, n);
}
#endif
int am_ios_host_register_aot(AmIosHost *h, const AmAotVTable *v) {
  int rc = host_ready_guard(h, v != NULL);
  return rc != AM_OK ? rc : am_app_register_aot(h->app, v);
}

static void node_publish(ShadowNode *n) {
  if (n->frame_role == AM_ROLE_DETACHED_NEW) n->frame_role = AM_ROLE_CHILD;
  n->owns_children = true; n->saw_list_window = false; n->text = NULL;
}
/* Reserve before Pass 2 so publication is allocation-free and committed tree stays readable. */
static bool stage_reserve_publish(ShadowTree *live, const ShadowTree *stage) {
  uint64_t count = live->count;
  for (uint32_t i = 0; i < stage->count; ++i) {
    const ShadowNode *n = &stage->nodes[i];
    if (n->kind == IOS_NODE_EMPTY) count -= node_find_c(live, n->node_id) != NULL;
    else count += n->last_create != 0U;
  }
  return tree_reserve(live, count) &&
         index_reserve(&live->fields, (uint64_t)live->fields.count + stage->fields.count) &&
         index_reserve(&live->lists, (uint64_t)live->lists.count + stage->lists.count);
}
static void stage_publish(ShadowTree *live, ShadowTree *stage) {
  if (!stage->base) {
    for (uint32_t i = 0; i < stage->count;) {
      if (stage->nodes[i].kind == IOS_NODE_EMPTY) tree_remove_slot(stage, &stage->nodes[i]);
      else node_publish(&stage->nodes[i++]);
    }
    ShadowTree old = *live; *live = *stage; *stage = old;
  } else {
    for (uint32_t i = 0; i < stage->count; ++i)
      if (stage->nodes[i].kind == IOS_NODE_EMPTY) {
        ShadowNode *old = node_local(live, stage->nodes[i].node_id);
        if (old) tree_erase(live, old);
      }
    for (uint32_t i = 0; i < stage->count; ++i) {
      ShadowNode *n = &stage->nodes[i], *dst;
      if (n->kind == IOS_NODE_EMPTY) continue;
      if (n->last_create) {
        index_add(&live->ids, n->node_id, ++live->count);
        dst = &live->nodes[live->count - 1U];
        if (n->kind == AM_VIEW_TEXT_FIELD) index_add(&live->fields, n->field_id, n->node_id);
        if (n->kind == AM_VIEW_LAZY_LIST) index_add(&live->lists, n->list.list_id, n->node_id);
      } else {
        dst = node_local(live, n->node_id);
        if (n->owns_children) ios_free(dst->children);
      }
      *dst = *n; node_publish(dst); n->owns_children = false;
    }
    live->root_id = stage->root_id;
    if (stage->owns_present) {
      present_clear(live);
      live->present_count = stage->present_count;
      am_memcpy(live->present, stage->present, (size_t)stage->present_count * sizeof(*stage->present));
      live->owns_present = true; stage->owns_present = false;
    }
  }
  stage_discard(stage);
}

/* Pass 1, Pass 2, and publication for one patch; caller holds apply_in_progress. */
static int apply_patch_locked(AmIosHost *h, const AmPatchEnvelope *e, bool *need_reset, bool commit_turn) {
  if (need_reset) *need_reset = false;
  if (!e || !e->patch_bytes) return AM_ERR_INVALID;
  if (e->measure_env_gen && e->measure_env_gen != h->measure_env_gen) return AM_ERR_STALE;
  PatchHeader ph;
  ShadowTree *cand = &h->stage;
  int rc = pass1(h, e->patch_bytes, e->patch_len, &ph, cand);
  if (rc == AM_OK && cand->base && !stage_reserve_publish(&h->live, cand)) rc = AM_ERR_OOM;
  if (rc != AM_OK) { stage_discard(cand); return rc; }
  /* Never recycle bind incarnations exposed to callbacks, even if Pass 2 fails. */
  h->next_bind_incarnation = ph.next_bind;
  rc = pass2(h, &ph, cand);
  if (rc == AM_OK && e->measure_env_gen && e->measure_env_gen != h->measure_env_gen) rc = AM_ERR_STALE;
  if (rc == AM_OK && commit_turn) rc = am_app_commit(h->app, e->pending_token);
  if (rc != AM_OK) {
    if (!h->deferred_destroy) (void)h->ops.reset_all(h->ops_ctx);
    stage_discard(cand); tree_clear(&h->live); h->needs_full_reset = true;
    if (need_reset) *need_reset = true;
    return rc;
  }
  /* Newer committed jump retires unacked drag; unchanged jump provenance leaves drag pending. */
  for (uint32_t i = 0; i < cand->count && h->pending_scroll_count; ++i) {
    const ShadowNode *n = &cand->nodes[i];
    if (n->kind != AM_VIEW_LAZY_LIST || !n->saw_list_window) continue;
    uint32_t slot = pending_slot(h, n->list.list_id);
    if (slot != UINT32_MAX &&
        ((n->saw_scroll_to && !n->scroll_restore) || n->list.jump_seq > h->pending_scrolls[slot].sent_jump_seq))
      pending_remove(h, slot);
  }
  /* Commit trailing frame-run geometry before stage_publish compacts live slots. */
  for (uint32_t i = ph.frame_run; i < ph.count; ++i)
    if (h->decoded_ops[i].a) write_shadow_frame(&h->live.nodes[h->decoded_ops[i].a - 1U], &h->decoded_ops[i], i + 1U);
  stage_publish(&h->live, cand);
  h->committed_view_epoch = ph.epoch; h->committed_frame_seq = ph.seq; h->needs_full_reset = false;
  return AM_OK;
}

static int ensure_ambs_gate(AmIosHost *h, bool need_buf) {
  if (!h->ambs_gate_active) {
    int rc = am_ambs_gate_init(&h->ambs_gate, h->ambs_buf, h->ambs_buf ? 65536U : 0U);
    if (rc != AM_OK) return rc;
    h->ambs_gate_active = true;
  }
  if (need_buf && !h->ambs_buf) {
    if (!(h->ambs_buf = (uint8_t *)ios_calloc(1U, 65536U))) return AM_ERR_OOM;
    h->ambs_gate.dst = h->ambs_gate.reader.dst = h->ambs_buf;
    h->ambs_gate.dst_cap = h->ambs_gate.reader.dst_cap = 65536U;
  }
  return AM_OK;
}
static int direct_apply_guard(AmIosHost *h, bool *need_reset, bool valid_args) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (need_reset) *need_reset = false;
  return !valid_args ? AM_ERR_INVALID : (h->apply_in_progress ? AM_ERR_BUSY : AM_OK);
}
/* gate_mode: 0 = ungated, 1 = direct gated AMBP, 2 = AMBS v2 chunk. */
static int run_apply_window(AmIosHost *h, const AmPatchEnvelope *e, bool *need_reset,
                            int gate_mode, uint32_t epoch, uint32_t seq) {
  h->apply_in_progress = true;
  int rc = apply_patch_locked(h, e, need_reset, false);
  if (gate_mode == 1 && rc == AM_OK) rc = am_ambs_gate_commit_direct(&h->ambs_gate, epoch, seq);
  else if (gate_mode == 2) {
    if (rc == AM_OK) rc = am_ambs_gate_commit_ambs(&h->ambs_gate, epoch, seq);
    else am_ambs_gate_abort_inflight(&h->ambs_gate);
  }
  h->apply_in_progress = false;
  if (h->deferred_destroy) destroy_now(h);
  return rc;
}

int am_ios_host_apply_patch_gated(AmIosHost *h, const AmPatchEnvelope *e, bool *need_reset) {
  int rc = direct_apply_guard(h, need_reset, e && e->patch_bytes);
  if (rc != AM_OK || (rc = ensure_ambs_gate(h, false)) != AM_OK) return rc;
  uint32_t epoch = 0U, seq = 0U;
  if ((rc = am_ambs_gate_admit_direct(&h->ambs_gate, e->patch_bytes, e->patch_len, &epoch, &seq)) != AM_OK) return rc;
  return run_apply_window(h, e, need_reset, 1, epoch, seq);
}
int am_ios_host_apply_ambs_chunk(AmIosHost *h, const uint8_t *chunk, size_t len, bool *need_reset) {
  int rc = direct_apply_guard(h, need_reset, chunk && len && len <= 65536U + AM_AMBS_HDR_SIZE);
  if (rc != AM_OK || (rc = ensure_ambs_gate(h, true)) != AM_OK) return rc;
  const uint8_t *bp = NULL;
  uint32_t bp_len = 0U, epoch = 0U, seq = 0U;
  if ((rc = am_ambs_gate_feed_chunk(&h->ambs_gate, chunk, (uint32_t)len, &bp, &bp_len, &epoch, &seq)) != AM_OK)
    return rc;
  AmPatchEnvelope env = {.patch_bytes = bp, .patch_len = bp_len};
  return run_apply_window(h, &env, need_reset, 2, epoch, seq);
}
int am_ios_host_apply_patch(AmIosHost *h, const AmPatchEnvelope *e, bool *need_reset) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (h->ambs_gate_active) return am_ios_host_apply_patch_gated(h, e, need_reset);
  if ((rc = direct_apply_guard(h, need_reset, true)) != AM_OK) return rc;
  return run_apply_window(h, e, need_reset, 0, 0U, 0U);
}

static int varlist_ready(const AmIosHost *h) {
  int rc = owner_status(h);
  return rc != AM_OK ? rc : (h->varlist_inited ? AM_OK : AM_ERR_INVALID);
}
int am_ios_host_varlist_init(AmIosHost *h, uint32_t count, int32_t default_h_q4) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (!count || count > AM_VARLIST_MAX_ITEMS) return AM_ERR_INVALID;
  /* Allocate-before-free atomic re-init: prior valid list stays intact on OOM. */
  int32_t *nh = (int32_t *)ios_calloc((size_t)count, sizeof(int32_t));
  int64_t *nb = nh ? (int64_t *)ios_calloc((size_t)count + 1U, sizeof(int64_t)) : NULL;
  if (!nb) { ios_free(nh); return AM_ERR_OOM; }
  AmVarList next = {0};
  if ((rc = am_varlist_init(&next, nh, nb, count, count, NULL, default_h_q4)) != AM_OK) {
    ios_free(nh); ios_free(nb);
    return rc;
  }
  ios_free(h->varlist_heights); ios_free(h->varlist_bit);
  h->varlist_heights = nh; h->varlist_bit = nb; h->varlist = next; h->varlist_inited = true;
  return AM_OK;
}
int am_ios_host_varlist_set_height_anchored(AmIosHost *h, uint32_t idx, int32_t new_h_q4, uint32_t anchor_idx,
                                            int64_t old_scroll_q4, int64_t viewport_h_q4,
                                            int64_t *out_delta, int64_t *out_new_scroll) {
  int rc = varlist_ready(h);
  return rc != AM_OK ? rc : am_varlist_set_height_anchored(&h->varlist, idx, new_h_q4, anchor_idx,
                                                           old_scroll_q4, viewport_h_q4, out_delta, out_new_scroll);
}
int am_ios_host_varlist_window(const AmIosHost *h, int64_t scroll_y_q4, int64_t viewport_h_q4,
                               uint32_t overscan, AmVarListWindow *out) {
  if (!out) return AM_ERR_INVALID;
  *out = (AmVarListWindow){0};
  int rc = varlist_ready(h);
  return rc != AM_OK ? rc : am_varlist_window_checked(&h->varlist, scroll_y_q4, viewport_h_q4, overscan, out);
}
int am_ios_host_sticky_header(const AmPrimSection *sections, size_t count, int64_t scroll_y_q4, AmPrimPinned *out) {
  if (!out || scroll_y_q4 < -AM_VARLIST_COORD_MAX || scroll_y_q4 > AM_VARLIST_COORD_MAX) return AM_ERR_INVALID;
  if (!count) return 0;
  if (!sections || count > 4096U) return AM_ERR_INVALID;
  for (size_t i = 0U; i < count; ++i)
    if (sections[i].top < -AM_VARLIST_COORD_MAX || sections[i].top > AM_VARLIST_COORD_MAX ||
        sections[i].height < 0 || sections[i].height > AM_PRIM_MAX_EXTENT_Q4 ||
        (i > 0U && sections[i].top < sections[i - 1U].top))
      return AM_ERR_INVALID;
  return am_prim_sticky_header(sections, count, scroll_y_q4, out) ? 1 : 0;
}

static int finish_turn_locked(AmIosHost *h, int rc, AmPatchEnvelope *p, AmMeasureEnvelope *m) {
  uint32_t rounds = 0;
  while (rc == AM_STATUS_MEASURE_PENDING) {
    if (++rounds > 16U) { am_app_abort(h->app, m->pending_token, AM_ABORT_VALIDATION); return AM_ERR_MEASURE_LIMIT; }
    uint64_t tok = m->pending_token;
    if ((rc = measure_once(h, m, p, m)) < 0) { am_app_abort(h->app, tok, AM_ABORT_VALIDATION); return rc; }
  }
  if (rc != AM_STATUS_PATCH_PENDING) return rc;
  /* Core-only async quarantine receipt at current seq commits without consuming a UI frame. */
  if (p->patch_len == AM_AMBP_HDR_SIZE && p->consumed_count) {
    PatchHeader ph;
    if (am_ambp_parse_header(p->patch_bytes, p->patch_len, &ph.flags, &ph.epoch, &ph.seq, &ph.count) == AM_OK &&
        !ph.flags && !ph.count && ph.epoch == am_app_committed_view_epoch(h->app) &&
        ph.seq == am_app_committed_frame_seq(h->app))
      return am_app_commit(h->app, p->pending_token);
  }
  bool reset = false;
  int ar = apply_patch_locked(h, p, &reset, true);
  if (ar != AM_OK) am_app_abort(h->app, p->pending_token, reset ? AM_ABORT_HOST_RESET : AM_ABORT_VALIDATION);
  else retire_scroll_acks(h, p);
  return ar;
}

#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
/* Record only committed step_raw turns; stop recording if the 64-turn tape fills. */
static void tape_note_turn(AmIosHost *h, int rc, int out) {
  const uint8_t *b = h->tape_pending;
  size_t n = h->tape_pending_len;
  h->tape_pending = NULL; h->tape_pending_len = 0U;
  if (!b || out != AM_OK || !h->dev_tape_recording || !h->dev_tape ||
      (rc != AM_STATUS_PATCH_PENDING && rc != AM_STATUS_MEASURE_PENDING))
    return;
  if (am_dev_tape_record(h->dev_tape, b, n) != AM_OK) h->dev_tape_recording = false;
}
#endif

/* Run staged turn in one re-entrancy-locked window; clear bulk flag BEFORE deferred destroy. */
static int finish_turn(AmIosHost *h, int rc, AmPatchEnvelope *p, AmMeasureEnvelope *m,
                       const AmEvRec *origin, bool bulk) {
  h->apply_in_progress = true;
  if (bulk) h->bulk_update_in_progress = true;
  int out = finish_turn_locked(h, rc, p, m);
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  tape_note_turn(h, rc, out);
#endif
  if (out == AM_OK && origin && origin->kind == AM_EV_TEXT_CHANGE &&
      h->committed_view_epoch == (uint32_t)origin->arg3) {
    ShadowNode *n = node_local(&h->live, origin->target_node_id);
    uint32_t rev = (uint32_t)origin->arg1;
    if (n && n->kind == AM_VIEW_TEXT_FIELD && rev > n->local_text_rev) n->local_text_rev = rev;
  }
  if (h->pending_w3_env) {
    h->pending_w3_env = false;
    if (out == AM_OK) { h->w3_env = h->pend_w3_env; h->w3_has_env = true; }
    else h->display_scale_q4 = h->prev_scale_q4;
  }
  if (h->pending_scale_rollback) {
    h->pending_scale_rollback = false;
    if (out != AM_OK) h->display_scale_q4 = h->prev_scale_q4;
  }
  h->apply_in_progress = false;
  if (bulk) h->bulk_update_in_progress = false;
  if (h->deferred_destroy) destroy_now(h);
  return out;
}

static int step_raw(AmIosHost *h, const uint8_t *b, size_t n, const AmEvRec *origin) {
  int rc = host_ready_guard(h, b && n >= AM_AMEV_HDR_SIZE && n <= AM_EVENT_BUF_MAX_BYTES);
  if (rc != AM_OK) return rc;
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  if (h->dev_tape_recording) { h->tape_pending = b; h->tape_pending_len = n; }
#endif
  return finish_turn(h, am_app_step(h->app, b, n, &p, &m), &p, &m, origin, false);
}
int am_ios_host_step_raw(AmIosHost *h, const uint8_t *b, size_t n) { return step_raw(h, b, n, NULL); }

#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
static int hot_reload_simple(AmIosHost *h, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn, bool diff) {
  int rc = host_ready_guard(h, b != NULL);
  if (rc != AM_OK) return rc;
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  int sr = diff ? am_app_hot_reload_diff(h->app, b, n, vp, vn, &p, &m)
                : am_app_hot_reload(h->app, b, n, vp, vn, &p, &m);
  return finish_turn(h, sr, &p, &m, NULL, true);
}
int am_ios_host_hot_reload(AmIosHost *h, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn) {
  return hot_reload_simple(h, b, n, vp, vn, false);
}
int am_ios_host_hot_reload_diff(AmIosHost *h, const uint8_t *b, size_t n, const uint8_t *vp, size_t vn) {
  return hot_reload_simple(h, b, n, vp, vn, true);
}
int am_ios_host_hot_reload_authenticated(AmIosHost *h, AmReloadAuth *a, const uint8_t *r, size_t rn,
                                         const uint8_t *vp, size_t vn, uint8_t mac[32]) {
  /* Always zero caller MAC buffer on every path before early returns. */
  if (mac) am_memset(mac, 0, 32);
  int rc = host_ready_guard(h, a && r);
  if (rc != AM_OK) return rc;
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  return finish_turn(h, am_app_hot_reload_authenticated(h->app, a, r, rn, vp, vn, &p, &m, mac), &p, &m, NULL, true);
}
int am_ios_host_hot_reload_live(AmIosHost *h, const uint8_t *b, size_t n, uint32_t flags, AmLiveReloadReport *rep) {
  int rc = host_ready_guard(h, b != NULL);
  if (rc != AM_OK) return rc;
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  if (rep) am_memset(rep, 0, sizeof(*rep));
  return finish_turn(h, am_app_hot_reload_live(h->app, b, n, NULL, 0, flags, &p, &m, rep), &p, &m, NULL, true);
}
int am_ios_host_tape_start(AmIosHost *h) {
  int rc = host_ready_guard(h, true);
  if (rc != AM_OK) return rc;
  h->dev_tape_recording = false;
  if (!h->dev_tape && !(h->dev_tape = (AmDevTape *)ios_calloc(1, sizeof(AmDevTape)))) return AM_ERR_OOM;
  am_dev_tape_init(h->dev_tape);
  if ((rc = am_dev_tape_checkpoint(h->dev_tape, h->app)) != AM_OK) { am_dev_tape_init(h->dev_tape); return rc; }
  h->dev_tape_recording = true;
  return AM_OK;
}
int am_ios_host_tape_stop(AmIosHost *h) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (h->apply_in_progress) return AM_ERR_BUSY;
  h->dev_tape_recording = false;
  return AM_OK;
}
uint32_t am_ios_host_tape_count(const AmIosHost *h) { return on_owner_thread(h) && h->dev_tape ? h->dev_tape->turn_count : 0U; }
bool am_ios_host_tape_recording(const AmIosHost *h) { return on_owner_thread(h) && h->dev_tape_recording; }
int am_ios_host_tape_replay_reload(AmIosHost *h, const uint8_t *b, size_t n, uint32_t flags, AmTapeReplayReport *rep) {
  if (rep) { am_memset(rep, 0, sizeof(*rep)); rep->failed_turn_idx = -1; }
  int rc = host_ready_guard(h, b && n);
  if (rc != AM_OK) return rc;
  if (!h->dev_tape || !h->dev_tape->has_ckpt) return AM_ERR_INVALID;
  AmPatchEnvelope p = {0}; AmMeasureEnvelope m = {0};
  return finish_turn(h, am_dev_tape_replay_reload(h->app, h->dev_tape, b, n, flags, &p, &m, rep), &p, &m, NULL, true);
}
#endif

bool am_ios_host_is_bulk_update(const AmIosHost *h) { return on_owner_thread(h) && h->bulk_update_in_progress; }
bool am_ios_host_is_full_reset(const AmIosHost *h) { return on_owner_thread(h) && h->full_reset_in_progress; }

#include "am_ios_reconciler_events.h"
