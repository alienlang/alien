/* Full two-pass AMBP v1 reconciler and transactional iOS host adapter. */
#include "am_ios_reconciler.h"

#if defined(__STDC_HOSTED__) && __STDC_HOSTED__ &&                         \
    (defined(__unix__) || defined(__APPLE__))
#include <pthread.h>
#define IOS_HAS_OWNER_THREAD 1
#endif

#if !defined(AM_HOST_ALLOC) && !defined(AM_NO_HOST_ALLOC) &&                   \
    defined(__STDC_HOSTED__)
#if __STDC_HOSTED__
#define AM_HOST_ALLOC 1
#endif
#endif
#ifdef AM_HOST_ALLOC
#include <stdlib.h>
#define ios_calloc(n, s) calloc((n), (s))
#define ios_realloc(p, s) realloc((p), (s))
#define ios_free(p) free((p))
#else
extern void *calloc(size_t, size_t);
extern void *realloc(void *, size_t);
extern void free(void *);
#define ios_calloc(n, s) calloc((n), (s))
#define ios_realloc(p, s) realloc((p), (s))
#define ios_free(p) free((p))
#endif

#define IOS_STR_PROP_COUNT 6U
#define IOS_EVENT_SLOTS (AM_EV_KIND_MAX + 1U)
#define IOS_PROP_BIT(p) (UINT32_C(1) << (p))

typedef struct {
  uint8_t *bytes;
  uint16_t len;
} IosString;

typedef enum {
  AM_ROLE_MAIN_ROOT = 1,
  AM_ROLE_CHILD = 2,
  AM_ROLE_PRES_ROOT = 3,
  AM_ROLE_DETACHED_NEW = 4
} IosNodeRole;

typedef struct {
  uint32_t node_id;
  uint8_t kind;
  uint8_t frame_role;
  uint32_t parent_id;
  uint32_t *children;
  uint32_t child_count, child_cap;
  uint32_t handlers[IOS_EVENT_SLOTS];
  uint32_t i32_set;
  int32_t i32_props[AM_PROP_SCROLL_CONTENT_H + 1U];
  IosString str_props[IOS_STR_PROP_COUNT];
  IosString committed_text;
  int32_t x, y, w, h;
  bool has_frame;
  bool saw_text, saw_text_rev, saw_list_window, saw_scroll_to, frame_h_changed;
  bool committed_checked;
  uint32_t committed_text_rev, local_text_rev;
  int64_t committed_scroll_y_q4, scroll_target_y_q4;
  uint32_t scroll_jump_seq;
  AmIosListWindow list;
} ShadowNode;

typedef struct {
  uint32_t screen_id, root_id;
  uint8_t kind;
  IosString title;
} ShadowPresentation;

typedef struct {
  uint32_t list_id;
  int64_t logical_scroll_y_q4;
  uint32_t sent_scroll_gen, sent_sample_seq;
  bool active;
} PendingScroll;

typedef struct {
  ShadowNode *nodes;
  uint32_t count, cap, root_id;
  ShadowPresentation present[AM_IOS_MAX_PRESENT_DEPTH];
  uint8_t present_count;
} ShadowTree;

struct AmIosHost {
  AmApp *app;
  AMUIKitOps ops;
  void *ops_ctx;
  ShadowTree live;
  uint32_t committed_view_epoch, committed_frame_seq;
  uint32_t measure_env_gen;
  int32_t display_scale_q4;
  uint64_t next_bind_incarnation;
  PendingScroll *pending_scrolls;
  uint32_t pending_scroll_count, pending_scroll_cap;
  bool apply_in_progress, deferred_destroy;
  /* Liveness token of the innermost API frame that must touch the host after
   * a turn returns; destroy_now() clears it so that frame can tell the host
   * was freed by a deferred destroy inside the turn (R15 M-4). */
  bool *liveness;
#ifdef IOS_HAS_OWNER_THREAD
  pthread_t owner_thread;
#endif
};

static bool on_owner_thread(const AmIosHost *h) {
  if (h == NULL)
    return false;
#ifdef IOS_HAS_OWNER_THREAD
  return pthread_equal(h->owner_thread, pthread_self()) != 0;
#else
  return true;
#endif
}

static int owner_status(const AmIosHost *h) {
  return h == NULL ? AM_ERR_INVALID
                   : (on_owner_thread(h) ? AM_OK : AM_ERR_THREAD);
}

static PendingScroll *pending_find(AmIosHost *h, uint32_t list_id) {
  for (uint32_t i = 0; i < h->pending_scroll_count; ++i)
    if (h->pending_scrolls[i].list_id == list_id)
      return &h->pending_scrolls[i];
  return NULL;
}

static PendingScroll *pending_get(AmIosHost *h, uint32_t list_id) {
  PendingScroll *p = pending_find(h, list_id);
  if (p != NULL)
    return p;
  if (h->pending_scroll_count == h->pending_scroll_cap) {
    uint32_t cap = h->pending_scroll_cap == 0U ? 8U : h->pending_scroll_cap * 2U;
    if (cap < h->pending_scroll_cap)
      return NULL;
    p = (PendingScroll *)ios_realloc(h->pending_scrolls,
                                     (size_t)cap * sizeof(PendingScroll));
    if (p == NULL)
      return NULL;
    h->pending_scrolls = p;
    h->pending_scroll_cap = cap;
  }
  p = &h->pending_scrolls[h->pending_scroll_count++];
  am_memset(p, 0, sizeof(*p));
  p->list_id = list_id;
  return p;
}

static void retire_scroll_acks(AmIosHost *h, const AmPatchEnvelope *env) {
  for (uint32_t i = 0; i < env->committed_scroll_ack_count; ++i) {
    const AmScrollAckReceipt *ack = &env->committed_scroll_acks[i];
    PendingScroll *p = pending_find(h, ack->list_id);
    if (p != NULL && p->active && p->sent_scroll_gen == ack->origin_scroll_gen &&
        p->sent_sample_seq == ack->sample_seq)
      p->active = false;
  }
}

static uint32_t str_slot(uint16_t prop) {
  return (uint32_t)(prop - AM_PROP_TEXT);
}

static void string_clear(IosString *s) {
  ios_free(s->bytes);
  s->bytes = NULL;
  s->len = 0;
}

static int string_set(IosString *s, const uint8_t *p, uint16_t len) {
  uint8_t *copy = NULL;
  if (len != 0U) {
    copy = (uint8_t *)ios_calloc(len, 1U);
    if (copy == NULL)
      return AM_ERR_OOM;
    am_memcpy(copy, p, len);
  }
  string_clear(s);
  s->bytes = copy;
  s->len = len;
  return AM_OK;
}

static void node_clear(ShadowNode *n) {
  ios_free(n->children);
  for (uint32_t i = 0; i < IOS_STR_PROP_COUNT; ++i)
    string_clear(&n->str_props[i]);
  string_clear(&n->committed_text);
  am_memset(n, 0, sizeof(*n));
}

static void tree_clear(ShadowTree *t) {
  if (t == NULL)
    return;
  for (uint32_t i = 0; i < t->count; ++i)
    node_clear(&t->nodes[i]);
  ios_free(t->nodes);
  for (uint32_t i = 0; i < t->present_count; ++i)
    string_clear(&t->present[i].title);
  am_memset(t, 0, sizeof(*t));
}

static int32_t node_index(const ShadowTree *t, uint32_t id) {
  if (id == 0U)
    return -1;
  for (uint32_t i = 0; i < t->count; ++i)
    if (t->nodes[i].node_id == id)
      return (int32_t)i;
  return -1;
}
static ShadowNode *node_find(ShadowTree *t, uint32_t id) {
  int32_t i = node_index(t, id);
  return i < 0 ? NULL : &t->nodes[i];
}
static const ShadowNode *node_find_c(const ShadowTree *t, uint32_t id) {
  int32_t i = node_index(t, id);
  return i < 0 ? NULL : &t->nodes[i];
}

static bool is_present_root(const ShadowTree *t, uint32_t id);

static void classify_frame_roles(ShadowTree *t) {
  for (uint32_t i = 0; i < t->count; ++i) {
    ShadowNode *n = &t->nodes[i];
    if (n->node_id == t->root_id)
      n->frame_role = AM_ROLE_MAIN_ROOT;
    else if (is_present_root(t, n->node_id))
      n->frame_role = AM_ROLE_PRES_ROOT;
    else
      n->frame_role = AM_ROLE_CHILD;
  }
}

static int node_copy(const ShadowNode *s, ShadowNode *d) {
  *d = *s;
  /* The clone owns a buffer of exactly child_count slots (none when empty):
   * keeping the source's child_cap for an emptied node made the next
   * INSERT_CHILD skip the realloc and write through a NULL array. */
  d->children = NULL;
  d->child_cap = 0;
  d->committed_text.bytes = NULL;
  d->committed_text.len = 0;
  for (uint32_t i = 0; i < IOS_STR_PROP_COUNT; ++i) {
    d->str_props[i].bytes = NULL;
    d->str_props[i].len = 0;
  }
  if (s->child_count != 0U) {
    d->children = (uint32_t *)ios_calloc(s->child_count, sizeof(uint32_t));
    if (d->children == NULL)
      return AM_ERR_OOM;
    am_memcpy(d->children, s->children,
              (size_t)s->child_count * sizeof(uint32_t));
    d->child_cap = s->child_count;
  }
  for (uint32_t i = 0; i < IOS_STR_PROP_COUNT; ++i) {
    int rc = string_set(&d->str_props[i], s->str_props[i].bytes,
                        s->str_props[i].len);
    if (rc != AM_OK) {
      node_clear(d);
      return rc;
    }
  }
  int rc = string_set(&d->committed_text, s->committed_text.bytes,
                      s->committed_text.len);
  if (rc != AM_OK) {
    node_clear(d);
    return rc;
  }
  d->saw_text = d->saw_text_rev = d->saw_list_window = false;
  d->saw_scroll_to = d->frame_h_changed = false;
  return AM_OK;
}

static int tree_clone(const ShadowTree *s, ShadowTree *d) {
  am_memset(d, 0, sizeof(*d));
  d->root_id = s->root_id;
  if (s->count != 0U) {
    d->nodes = (ShadowNode *)ios_calloc(s->count, sizeof(ShadowNode));
    if (d->nodes == NULL)
      return AM_ERR_OOM;
    d->cap = d->count = s->count;
    for (uint32_t i = 0; i < s->count; ++i) {
      int rc = node_copy(&s->nodes[i], &d->nodes[i]);
      if (rc != AM_OK) {
        tree_clear(d);
        return rc;
      }
    }
  }
  for (uint32_t i = 0; i < s->present_count; ++i) {
    d->present[i].screen_id = s->present[i].screen_id;
    d->present[i].root_id = s->present[i].root_id;
    d->present[i].kind = s->present[i].kind;
    int rc = string_set(&d->present[i].title, s->present[i].title.bytes,
                        s->present[i].title.len);
    if (rc != AM_OK) {
      tree_clear(d);
      return rc;
    }
    d->present_count++;
  }
  return AM_OK;
}

static int tree_create(ShadowTree *t, uint32_t id, uint8_t kind) {
  if (id == 0U || kind >= AM_VIEW_KIND_COUNT || node_index(t, id) >= 0)
    return AM_ERR_INVALID;
  if (t->count == t->cap) {
    uint32_t nc = t->cap == 0U ? 16U : t->cap * 2U;
    if (nc < t->cap)
      return AM_ERR_OOM;
    ShadowNode *p =
        (ShadowNode *)ios_realloc(t->nodes, (size_t)nc * sizeof(ShadowNode));
    if (p == NULL)
      return AM_ERR_OOM;
    t->nodes = p;
    t->cap = nc;
  }
  ShadowNode *n = &t->nodes[t->count++];
  am_memset(n, 0, sizeof(*n));
  n->node_id = id;
  n->kind = kind;
  n->frame_role = AM_ROLE_DETACHED_NEW;
  for (uint32_t p = 1; p <= AM_PROP_SCROLL_CONTENT_H; ++p)
    n->i32_props[p] = am_prop_i32_default((uint16_t)p);
  return AM_OK;
}

static bool is_present_root(const ShadowTree *t, uint32_t id) {
  for (uint32_t i = 0; i < t->present_count; ++i)
    if (t->present[i].root_id == id)
      return true;
  return false;
}

static int tree_destroy(ShadowTree *t, uint32_t id) {
  int32_t ix = node_index(t, id);
  if (ix < 0)
    return AM_ERR_INVALID;
  ShadowNode *n = &t->nodes[ix];
  if (n->parent_id != 0U || n->child_count != 0U || t->root_id == id ||
      is_present_root(t, id))
    return AM_ERR_INVALID;
  node_clear(n);
  if ((uint32_t)ix != t->count - 1U)
    t->nodes[ix] = t->nodes[t->count - 1U];
  t->count--;
  return AM_OK;
}

static bool ancestor(const ShadowTree *t, uint32_t a, uint32_t id) {
  for (uint32_t k = 0; id != 0U && k <= AM_MAX_TREE_DEPTH; ++k) {
    if (id == a)
      return true;
    const ShadowNode *n = node_find_c(t, id);
    if (n == NULL)
      return false;
    id = n->parent_id;
  }
  return id != 0U;
}
static uint32_t up_depth(const ShadowTree *t, uint32_t id) {
  uint32_t d = 0;
  while (id != 0U && d <= AM_MAX_TREE_DEPTH) {
    const ShadowNode *n = node_find_c(t, id);
    if (!n)
      break;
    id = n->parent_id;
    d++;
  }
  return d;
}
static uint32_t height(const ShadowTree *t, uint32_t id, uint32_t guard) {
  if (guard > AM_MAX_TREE_DEPTH)
    return AM_MAX_TREE_DEPTH + 1U;
  const ShadowNode *n = node_find_c(t, id);
  if (!n)
    return AM_MAX_TREE_DEPTH + 1U;
  uint32_t best = 0;
  for (uint32_t i = 0; i < n->child_count; ++i) {
    uint32_t h = height(t, n->children[i], guard + 1U);
    if (h > best)
      best = h;
  }
  return best + 1U;
}

static int insert_child(ShadowTree *t, uint32_t pid, uint32_t cid,
                        uint32_t at) {
  ShadowNode *p = node_find(t, pid), *c = node_find(t, cid);
  if (!p || !c || c->parent_id != 0U || cid == t->root_id ||
      is_present_root(t, cid) ||
      (c->frame_role != AM_ROLE_CHILD &&
       c->frame_role != AM_ROLE_DETACHED_NEW) || at > p->child_count ||
      p->child_count >= AM_MAX_CHILDREN || ancestor(t, cid, pid))
    return AM_ERR_INVALID;
  if (up_depth(t, pid) + height(t, cid, 0) > AM_MAX_TREE_DEPTH)
    return AM_ERR_INVALID;
  if (p->child_count == p->child_cap) {
    uint32_t nc = p->child_cap == 0U ? 4U : p->child_cap * 2U;
    uint32_t *v =
        (uint32_t *)ios_realloc(p->children, (size_t)nc * sizeof(uint32_t));
    if (!v)
      return AM_ERR_OOM;
    p->children = v;
    p->child_cap = nc;
  }
  if (at < p->child_count)
    am_memmove(p->children + at + 1U, p->children + at,
               (size_t)(p->child_count - at) * sizeof(uint32_t));
  p->children[at] = cid;
  p->child_count++;
  c->parent_id = pid;
  return AM_OK;
}
static int remove_child(ShadowTree *t, uint32_t pid, uint32_t cid) {
  ShadowNode *p = node_find(t, pid), *c = node_find(t, cid);
  if (!p || !c || c->parent_id != pid)
    return AM_ERR_INVALID;
  uint32_t at = 0;
  while (at < p->child_count && p->children[at] != cid)
    at++;
  if (at == p->child_count)
    return AM_ERR_INVALID;
  if (++at < p->child_count)
    am_memmove(p->children + at - 1U, p->children + at,
               (size_t)(p->child_count - at) * sizeof(uint32_t));
  p->child_count--;
  c->parent_id = 0;
  return AM_OK;
}
static int move_child(ShadowTree *t, uint32_t pid, uint32_t cid, uint32_t to) {
  ShadowNode *p = node_find(t, pid);
  ShadowNode *c = node_find(t, cid);
  if (!p || !c || c->parent_id != pid || to >= p->child_count)
    return AM_ERR_INVALID;
  uint32_t from = 0;
  while (from < p->child_count && p->children[from] != cid)
    from++;
  if (from == p->child_count)
    return AM_ERR_INVALID;
  uint32_t val = p->children[from];
  if (from < to)
    am_memmove(p->children + from, p->children + from + 1U,
               (size_t)(to - from) * sizeof(uint32_t));
  else if (from > to)
    am_memmove(p->children + to + 1U, p->children + to,
               (size_t)(from - to) * sizeof(uint32_t));
  p->children[to] = val;
  return AM_OK;
}

static int parse_present(ShadowTree *t, const AmBpOp *op) {
  if (op->a > AM_IOS_MAX_PRESENT_DEPTH)
    return AM_ERR_INVALID;
  for (uint32_t i = 0; i < t->present_count; ++i)
    string_clear(&t->present[i].title);
  t->present_count = 0;
  const uint8_t *p = op->payload + 1U;
  for (uint32_t i = 0; i < op->a; ++i) {
    ShadowPresentation *e = &t->present[i];
    e->screen_id = am_rd_u32(p);
    e->root_id = am_rd_u32(p + 4);
    e->kind = p[8];
    uint16_t n = am_rd_u16(p + 9);
    const ShadowNode *root = node_find_c(t, e->root_id);
    if (e->screen_id == 0U || e->root_id == 0U || root == NULL ||
        (root->frame_role != AM_ROLE_PRES_ROOT &&
         root->frame_role != AM_ROLE_DETACHED_NEW))
      return AM_ERR_INVALID;
    int rc = string_set(&e->title, p + 11, n);
    if (rc != AM_OK)
      return rc;
    t->present_count++;
    p += 11U + n;
  }
  return AM_OK;
}

static int validate_final(const AmIosHost *host, const ShadowTree *old,
                          ShadowTree *t, uint16_t flags) {
  const ShadowNode *root = t->root_id ? node_find_c(t, t->root_id) : NULL;
  if (t->root_id && (!root || root->parent_id != 0U))
    return AM_ERR_INVALID;
  for (uint32_t i = 0; i < t->present_count; ++i) {
    const ShadowPresentation *e = &t->present[i];
    const ShadowNode *n = node_find_c(t, e->root_id);
    if (!n || n->parent_id != 0U || e->root_id == t->root_id)
      return AM_ERR_INVALID;
    for (uint32_t j = 0; j < i; ++j)
      if (t->present[j].root_id == e->root_id ||
          t->present[j].screen_id == e->screen_id)
        return AM_ERR_INVALID;
  }
  for (uint32_t i = 0; i < t->count; ++i) {
    ShadowNode *n = &t->nodes[i];
    if (n->kind == AM_VIEW_TEXT_FIELD) {
      if (n->saw_text != n->saw_text_rev)
        return AM_ERR_INVALID;
      uint32_t fid = (uint32_t)n->i32_props[AM_PROP_FIELD_ID];
      if (fid == 0U)
        return AM_ERR_INVALID;
      for (uint32_t j = 0; j < i; ++j)
        if (t->nodes[j].kind == AM_VIEW_TEXT_FIELD &&
            (uint32_t)t->nodes[j].i32_props[AM_PROP_FIELD_ID] == fid)
          return AM_ERR_DUP_KEY;
    }
    if (n->kind == AM_VIEW_LAZY_LIST) {
      if (n->list.list_id == 0U)
        return AM_ERR_INVALID;
      for (uint32_t j = 0; j < i; ++j)
        if (t->nodes[j].kind == AM_VIEW_LAZY_LIST &&
            t->nodes[j].list.list_id == n->list.list_id)
          return AM_ERR_DUP_KEY;
      if (n->frame_h_changed && !n->saw_list_window)
        return AM_ERR_INVALID;
      if (n->list.total_items > AM_MAX_LAZY_TOTAL ||
          n->list.item_h_q4 < AM_LAZY_ITEM_H_MIN ||
          n->list.item_h_q4 > AM_LAZY_ITEM_H_MAX ||
          n->list.first_idx > n->list.end_idx ||
          n->list.end_idx > n->list.total_items ||
          n->list.end_idx - n->list.first_idx > AM_MAX_LAZY_ROWS)
        return AM_ERR_INVALID;
      int64_t expect_content = (int64_t)n->list.total_items * n->list.item_h_q4;
      int64_t expect_origin = (int64_t)n->list.first_idx * n->list.item_h_q4;
      if (n->list.content_h_q4 != expect_content ||
          n->list.window_origin_y_q4 != expect_origin)
        return AM_ERR_INVALID;
      int64_t span =
          (int64_t)(n->list.end_idx - n->list.first_idx) * n->list.item_h_q4;
      if (span * host->display_scale_q4 > AM_WINDOW_SPAN_MAX_PX * INT64_C(256))
        return AM_ERR_INVALID;
      int64_t max_scroll = expect_content - n->h;
      if (max_scroll < 0)
        max_scroll = 0;
      if (n->list.restore_scroll_y_q4 < 0 ||
          n->list.restore_scroll_y_q4 > max_scroll)
        return AM_ERR_INVALID;
      if (!am_lazy_is_viewport_covered(
              n->list.restore_scroll_y_q4, expect_content, n->h,
              n->list.logical_base_y_q4,
              am_lazy_phys_surface_q4(host->display_scale_q4), expect_origin,
              span))
        return AM_ERR_INVALID;
      if (n->child_count != n->list.end_idx - n->list.first_idx)
        return AM_ERR_INVALID;
      for (uint32_t k = 0; k < n->child_count; ++k) {
        const ShadowNode *r = node_find_c(t, n->children[k]);
        if (!r || !r->has_frame ||
            r->y != (int32_t)((int64_t)k * n->list.item_h_q4) ||
            r->h != n->list.item_h_q4)
          return AM_ERR_INVALID;
      }
      if (n->saw_scroll_to &&
          (!n->saw_list_window || n->list.jump_seq != n->scroll_jump_seq ||
           n->list.restore_scroll_y_q4 !=
               am_clamp_i64(n->scroll_target_y_q4, 0, max_scroll)))
        return AM_ERR_INVALID;
    } else if (n->kind == AM_VIEW_SCROLL_VIEW) {
      int64_t ch = n->i32_props[AM_PROP_SCROLL_CONTENT_H];
      if (ch * host->display_scale_q4 > AM_PHYS_SCROLL_MAX_PX * INT64_C(256))
        return AM_ERR_OVERFLOW;
    }
    (void)old;
  }
  (void)flags;
  return AM_OK;
}

typedef struct {
  uint16_t flags;
  uint32_t epoch, seq, count;
} PatchHeader;

static int pass1(const AmIosHost *host, const uint8_t *buf, size_t len,
                 PatchHeader *h, ShadowTree *cand) {
  int rc =
      am_ambp_parse_header(buf, len, &h->flags, &h->epoch, &h->seq, &h->count);
  if (rc != AM_OK)
    return rc;
  bool reset = (h->flags & AMBP_FLAG_FULL_RESET) != 0U;
  if (reset) {
    if (h->seq != 1U || (host->committed_view_epoch != 0U &&
                         h->epoch == host->committed_view_epoch))
      return AM_ERR_INVALID;
  } else if (h->epoch != host->committed_view_epoch ||
             h->seq != host->committed_frame_seq + 1U)
    return AM_ERR_INVALID;
  am_memset(cand, 0, sizeof(*cand));
  if (!reset) {
    rc = tree_clone(&host->live, cand);
    if (rc != AM_OK)
      return rc;
    classify_frame_roles(cand);
  }
  uint64_t next_bind = host->next_bind_incarnation;
  size_t pos = AM_AMBP_HDR_SIZE;
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) {
    AmBpOp op;
    rc = am_ambp_next_op(buf, len, &pos, &op);
    if (rc != AM_OK)
      break;
    ShadowNode *n;
    switch (op.op) {
    case AM_BP_CREATE:
      /* A node ID that existed at frame start can never be recycled into a
       * different ownership role, even if this frame destroyed it first. */
      rc = !reset && node_find_c(&host->live, op.node_id)
               ? AM_ERR_INVALID
               : tree_create(cand, op.node_id, (uint8_t)op.a);
      break;
    case AM_BP_SET_ROOT: {
      const ShadowNode *root = node_find_c(cand, op.node_id);
      if (op.node_id &&
          (!root || root->parent_id ||
           (root->frame_role != AM_ROLE_MAIN_ROOT &&
            root->frame_role != AM_ROLE_DETACHED_NEW)))
        rc = AM_ERR_INVALID;
      else
        cand->root_id = op.node_id;
      break;
    }
    case AM_BP_PRESENT_STACK:
      rc = parse_present(cand, &op);
      break;
    case AM_BP_REMOVE_CHILD:
      rc = remove_child(cand, op.a, op.b);
      break;
    case AM_BP_DESTROY:
      rc = tree_destroy(cand, op.node_id);
      break;
    case AM_BP_MOVE_CHILD:
      rc = move_child(cand, op.a, op.b, op.c);
      break;
    case AM_BP_INSERT_CHILD:
      rc = insert_child(cand, op.a, op.b, op.c);
      break;
    case AM_BP_SET_PROP_I32:
      n = node_find(cand, op.node_id);
      if (!n || !am_prop_i32_valid(op.prop_id, op.i32)) {
        rc = AM_ERR_INVALID;
        break;
      }
      if (op.prop_id == AM_PROP_FIELD_ID && n->kind == AM_VIEW_TEXT_FIELD &&
          (n->i32_set & IOS_PROP_BIT(AM_PROP_FIELD_ID)) &&
          n->i32_props[op.prop_id] != op.i32) {
        rc = AM_ERR_INVALID;
        break;
      }
      n->i32_props[op.prop_id] = op.i32;
      n->i32_set |= IOS_PROP_BIT(op.prop_id);
      if (op.prop_id == AM_PROP_CHECKED && n->kind == AM_VIEW_TOGGLE)
        n->committed_checked = op.i32 != 0;
      if (op.prop_id == AM_PROP_TEXT_REV && n->kind == AM_VIEW_TEXT_FIELD) {
        n->saw_text_rev = true;
        n->committed_text_rev = (uint32_t)op.i32;
      }
      break;
    case AM_BP_SET_PROP_STR:
      n = node_find(cand, op.node_id);
      if (!n) {
        rc = AM_ERR_INVALID;
        break;
      }
      rc = string_set(&n->str_props[str_slot(op.prop_id)], op.str,
                      (uint16_t)op.str_len);
      if (rc == AM_OK && op.prop_id == AM_PROP_TEXT &&
          n->kind == AM_VIEW_TEXT_FIELD) {
        rc = string_set(&n->committed_text, op.str, (uint16_t)op.str_len);
        if (rc == AM_OK)
          n->saw_text = true;
      }
      break;
    case AM_BP_UNSET_PROP:
      n = node_find(cand, op.node_id);
      if (!n || (!am_prop_is_i32(op.prop_id) && !am_prop_is_str(op.prop_id))) {
        rc = AM_ERR_INVALID;
        break;
      }
      if (n->kind == AM_VIEW_TEXT_FIELD &&
          (op.prop_id == AM_PROP_TEXT || op.prop_id == AM_PROP_TEXT_REV ||
           op.prop_id == AM_PROP_FIELD_ID)) {
        rc = AM_ERR_INVALID;
        break;
      }
      if (am_prop_is_i32(op.prop_id)) {
        n->i32_props[op.prop_id] = am_prop_i32_default(op.prop_id);
        n->i32_set &= ~IOS_PROP_BIT(op.prop_id);
        if (op.prop_id == AM_PROP_CHECKED && n->kind == AM_VIEW_TOGGLE)
          n->committed_checked = false;
      } else
        string_clear(&n->str_props[str_slot(op.prop_id)]);
      break;
    case AM_BP_BIND_EVENT:
      n = node_find(cand, op.node_id);
      if (!n || op.a == 0U || op.a > AM_EV_KIND_MAX) {
        rc = AM_ERR_INVALID;
        break;
      }
      if (op.a != AM_EV_TAP && host->ops.bind_event == NULL) {
        rc = AM_IOS_ERR_UNSUPPORTED;
        break;
      }
      n->handlers[op.a] = op.b;
      if (op.a == AM_EV_SCROLL) {
        if (next_bind == UINT64_MAX) {
          rc = AM_ERR_EPOCH_EXHAUSTED;
          break;
        }
        n->list.bind_incarnation = ++next_bind;
      }
      break;
    case AM_BP_SET_FRAME:
      n = node_find(cand, op.node_id);
      if (!n || op.x < AM_Q4_COORD_MIN || op.x > AM_Q4_COORD_MAX ||
          op.y < AM_Q4_COORD_MIN || op.y > AM_Q4_COORD_MAX ||
          op.w > AM_Q4_COORD_MAX || op.h > AM_Q4_COORD_MAX) {
        rc = AM_ERR_INVALID;
        break;
      }
      n->frame_h_changed = !n->has_frame || n->h != op.h;
      n->x = op.x;
      n->y = op.y;
      n->w = op.w;
      n->h = op.h;
      n->has_frame = true;
      break;
    case AM_BP_LIST_WINDOW: {
      n = node_find(cand, op.node_id);
      if (!n || n->kind != AM_VIEW_LAZY_LIST || host->ops.list_window == NULL) {
        rc = n ? AM_IOS_ERR_UNSUPPORTED : AM_ERR_INVALID;
        break;
      }
      if (n->list.list_id && n->list.list_id != op.list_id) {
        rc = AM_ERR_INVALID;
        break;
      }
      /* Range-check every geometry field BEFORE deriving the logical base:
       * the raw wire origin/content_h are arbitrary int64 values, and
       * validate_final() only runs after this op has been folded in. These
       * are the same exact-equality and bound rules validate_final()
       * enforces on the final shadow (R15 H-2). */
      if (op.total > AM_MAX_LAZY_TOTAL || op.item_h < AM_LAZY_ITEM_H_MIN ||
          op.item_h > AM_LAZY_ITEM_H_MAX || op.first > op.end ||
          op.end > op.total || op.end - op.first > AM_MAX_LAZY_ROWS ||
          op.content_h != (int64_t)op.total * op.item_h ||
          op.origin != (int64_t)op.first * op.item_h) {
        rc = AM_ERR_INVALID;
        break;
      }
      bool provenance_reset =
          reset || n->list.list_id == 0U || n->list.scroll_gen != op.scroll_gen ||
          n->list.jump_seq != op.jump_seq;
      if (provenance_reset) {
        if (next_bind == UINT64_MAX) {
          rc = AM_ERR_EPOCH_EXHAUSTED;
          break;
        }
        n->list.bind_incarnation = ++next_bind;
      }
      n->list.list_id = op.list_id;
      n->list.total_items = op.total;
      n->list.first_idx = op.first;
      n->list.end_idx = op.end;
      n->list.item_h_q4 = op.item_h;
      n->list.content_h_q4 = op.content_h;
      n->list.window_origin_y_q4 = op.origin;
      n->list.restore_scroll_y_q4 = op.restore;
      n->list.scroll_gen = op.scroll_gen;
      n->list.jump_seq = op.jump_seq;
      n->list.logical_base_y_q4 = am_lazy_logical_base_q4(
          op.origin, (int64_t)(op.end - op.first) * op.item_h, op.content_h,
          host->display_scale_q4);
      n->committed_scroll_y_q4 = op.restore;
      n->saw_list_window = true;
      break;
    }
    case AM_BP_SCROLL_TO:
    case AM_BP_SCROLL_RESTORE:
      n = node_find(cand, op.node_id);
      if (!n ||
          (n->kind != AM_VIEW_LAZY_LIST && n->kind != AM_VIEW_SCROLL_VIEW) ||
          host->ops.scroll_to == NULL) {
        rc = n ? AM_IOS_ERR_UNSUPPORTED : AM_ERR_INVALID;
        break;
      }
      if (op.op == AM_BP_SCROLL_RESTORE && !reset) {
        rc = AM_ERR_INVALID;
        break;
      }
      n->saw_scroll_to = true;
      n->scroll_target_y_q4 = op.target;
      if (n->kind == AM_VIEW_SCROLL_VIEW && n->scroll_jump_seq != op.jump_seq) {
        if (next_bind == UINT64_MAX) {
          rc = AM_ERR_EPOCH_EXHAUSTED;
          break;
        }
        n->list.bind_incarnation = ++next_bind;
      }
      n->scroll_jump_seq = op.jump_seq;
      n->committed_scroll_y_q4 = op.target;
      break;
    default:
      rc = AM_ERR_INVALID;
      break;
    }
  }
  if (rc == AM_OK && pos != len)
    rc = AM_ERR_INVALID;
  if (rc == AM_OK)
    rc = validate_final(host, &host->live, cand, h->flags);
  if (rc == AM_OK)
    classify_frame_roles(cand);
  if (rc != AM_OK)
    tree_clear(cand);
  return rc;
}

static int callback_result(AmIosHost *h, int rc) {
  if (h->deferred_destroy || rc != AM_OK)
    return AM_IOS_ERR_HOST_APPLY;
  return AM_OK;
}

/* Commit-boundary replay of OP_LIST_WINDOW / OP_SCROLL_TO /
 * OP_SCROLL_RESTORE (second Pass 2 loop). last_create[k] / last_lw[k] hold
 * 1 + the stream index of the last CREATE / LIST_WINDOW of candidate node k
 * (0 = none). An op runs only for the incarnation of its id that survives the
 * patch (it comes after that id's last CREATE) and with the right kind, and
 * only the last LIST_WINDOW of a list is projected; by then every row CREATE,
 * INSERT and raw SET_FRAME has run (Neon MEDIUM-2, R15 C-2). */
static int pass2_windows(AmIosHost *host, const PatchHeader *h,
                         const ShadowTree *cand, const uint8_t *buf,
                         size_t len, const uint32_t *last_create,
                         const uint32_t *last_lw) {
  int rc = AM_OK;
  size_t pos = AM_AMBP_HDR_SIZE;
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) {
    AmBpOp op;
    if (am_ambp_next_op(buf, len, &pos, &op) != AM_OK)
      return AM_IOS_ERR_HOST_APPLY;
    if (op.op != AM_BP_LIST_WINDOW && op.op != AM_BP_SCROLL_TO &&
        op.op != AM_BP_SCROLL_RESTORE)
      continue;
    int32_t k = node_index(cand, op.node_id);
    if (k < 0 || i + 1U < last_create[k])
      continue; /* destroyed later in this patch, maybe re-created */
    const ShadowNode *n = &cand->nodes[k];
    if (op.op == AM_BP_LIST_WINDOW) {
      if (n->kind != AM_VIEW_LAZY_LIST || i + 1U != last_lw[k])
        continue;
      rc = host->ops.list_window(host->ops_ctx, op.node_id, &n->list);
      for (uint32_t c = 0; c < n->child_count && rc == AM_OK; ++c) {
        const ShadowNode *row = node_find_c(cand, n->children[c]);
        if (row == NULL) {
          rc = AM_ERR_INVALID;
          break;
        }
        int64_t py =
            n->list.window_origin_y_q4 - n->list.logical_base_y_q4 + row->y;
        if (py < AM_Q4_COORD_MIN || py > AM_Q4_COORD_MAX) {
          rc = AM_ERR_INVALID;
          break;
        }
        rc = host->ops.set_frame(host->ops_ctx, row->node_id, row->x,
                                 (int32_t)py, row->w, row->h);
      }
    } else {
      if (n->kind != AM_VIEW_LAZY_LIST && n->kind != AM_VIEW_SCROLL_VIEW)
        continue;
      rc = host->ops.scroll_to(host->ops_ctx, op.node_id, op.target,
                               op.jump_seq, n->list.bind_incarnation,
                               op.op == AM_BP_SCROLL_RESTORE);
    }
    rc = callback_result(host, rc);
  }
  return rc;
}

static int pass2(AmIosHost *host, const PatchHeader *h, const ShadowTree *cand,
                 const uint8_t *buf, size_t len) {
  int rc = AM_OK;
  bool present_seen = false;
  if ((h->flags & AMBP_FLAG_FULL_RESET) != 0U) {
    rc = callback_result(host, host->ops.reset_all(host->ops_ctx));
    if (rc != AM_OK)
      return rc;
  }
  uint32_t *marks = NULL;
  if (cand->count != 0U) {
    marks = (uint32_t *)ios_calloc((size_t)cand->count * 2U, sizeof(uint32_t));
    if (marks == NULL)
      return AM_IOS_ERR_HOST_APPLY;
  }
  uint32_t *last_create = marks;
  uint32_t *last_lw = marks != NULL ? marks + cand->count : NULL;
  size_t pos = AM_AMBP_HDR_SIZE;
  for (uint32_t i = 0; i < h->count && rc == AM_OK; ++i) {
    AmBpOp op;
    if (am_ambp_next_op(buf, len, &pos, &op) != AM_OK) {
      rc = AM_IOS_ERR_HOST_APPLY;
      break;
    }
    switch (op.op) {
    case AM_BP_CREATE: {
      int32_t k = node_index(cand, op.node_id);
      if (k >= 0)
        last_create[k] = i + 1U;
      rc = host->ops.create_view(host->ops_ctx, op.node_id, (AmViewKind)op.a);
      break;
    }
    case AM_BP_SET_ROOT:
      rc = host->ops.set_root(host->ops_ctx, op.node_id);
      break;
    case AM_BP_PRESENT_STACK:
      /* UIKit presentation is a commit-boundary operation. The roots must
       * first receive all children, props, frames, and list windows. */
      present_seen = true;
      break;
    case AM_BP_REMOVE_CHILD:
      rc = host->ops.remove_child(host->ops_ctx, op.a, op.b);
      break;
    case AM_BP_DESTROY:
      rc = host->ops.destroy_view(host->ops_ctx, op.node_id);
      break;
    case AM_BP_MOVE_CHILD:
      rc = host->ops.move_child(host->ops_ctx, op.a, op.b, op.c);
      break;
    case AM_BP_INSERT_CHILD:
      rc = host->ops.insert_child(host->ops_ctx, op.a, op.b, op.c);
      break;
    case AM_BP_SET_PROP_I32:
      rc =
          host->ops.set_prop_i32(host->ops_ctx, op.node_id, op.prop_id, op.i32);
      break;
    case AM_BP_SET_PROP_STR:
      rc = host->ops.set_prop_str(host->ops_ctx, op.node_id, op.prop_id, op.str,
                                  (uint16_t)op.str_len);
      break;
    case AM_BP_UNSET_PROP:
      rc = host->ops.unset_prop(host->ops_ctx, op.node_id, op.prop_id);
      break;
    case AM_BP_BIND_EVENT: {
      const ShadowNode *n = node_find_c(cand, op.node_id);
      uint32_t gen =
          n && n->kind == AM_VIEW_LAZY_LIST ? n->list.scroll_gen : 0U;
      if (host->ops.bind_event)
        rc = host->ops.bind_event(
            host->ops_ctx, op.node_id, (uint8_t)op.a, op.b, h->epoch,
            n ? n->list.bind_incarnation : 0U, gen,
            n && n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq
                                               : (n ? n->scroll_jump_seq : 0U));
      else
        rc = host->ops.bind_tap(host->ops_ctx, op.node_id, op.b, h->epoch);
      break;
    }
    case AM_BP_SET_FRAME:
      rc = host->ops.set_frame(host->ops_ctx, op.node_id, op.x, op.y, op.w,
                               op.h);
      break;
    case AM_BP_LIST_WINDOW: {
      /* Deferred to pass2_windows(): rows may be created after this op and
       * the id may be destroyed and re-created later in the patch. */
      int32_t k = node_index(cand, op.node_id);
      if (k >= 0)
        last_lw[k] = i + 1U;
      break;
    }
    case AM_BP_SCROLL_TO:
    case AM_BP_SCROLL_RESTORE:
      break; /* Deferred to pass2_windows() with the list windows. */
    default:
      rc = AM_ERR_INVALID;
      break;
    }
    rc = callback_result(host, rc);
  }
  if (rc == AM_OK && pos == len)
    rc = pass2_windows(host, h, cand, buf, len, last_create, last_lw);
  ios_free(marks);
  if (rc == AM_OK && pos == len && present_seen) {
    AmIosPresentation entries[AM_IOS_MAX_PRESENT_DEPTH];
    for (uint32_t i = 0; i < cand->present_count; ++i) {
      entries[i].screen_id = cand->present[i].screen_id;
      entries[i].root_node_id = cand->present[i].root_id;
      entries[i].pres_kind = cand->present[i].kind;
      entries[i].title_utf8 = cand->present[i].title.bytes;
      entries[i].title_len = cand->present[i].title.len;
    }
    rc = host->ops.present_stack
             ? host->ops.present_stack(host->ops_ctx, entries,
                                       cand->present_count, h->epoch)
             : (cand->present_count == 0U ? AM_OK : AM_IOS_ERR_UNSUPPORTED);
    rc = callback_result(host, rc);
  }
  return (rc == AM_OK && pos == len) ? AM_OK : AM_IOS_ERR_HOST_APPLY;
}

static int measure_once(AmIosHost *host, const AmMeasureEnvelope *m,
                        AmPatchEnvelope *patch, AmMeasureEnvelope *next) {
  if (!host->ops.measure_text || !m->ammq_bytes ||
      m->ammq_len < AM_AMMQ_HDR_SIZE)
    return AM_IOS_ERR_UNSUPPORTED;
  const uint8_t *q = m->ammq_bytes;
  uint32_t count = am_rd_u32(q + 20);
  size_t qp = AM_AMMQ_HDR_SIZE;
  if (am_rd_u32(q) != AM_MAGIC_AMMQ || am_rd_u16(q + 4) != AM_PROTO_VERSION ||
      am_rd_u64(q + 8) != m->pending_token ||
      am_rd_u32(q + 16) != host->measure_env_gen ||
      count > AM_MAX_MEASURE_BATCH)
    return AM_ERR_MEASURE_ENV;
  size_t bytes = AM_AMMR_HDR_SIZE + (size_t)count * 12U;
  uint8_t *r = (uint8_t *)ios_calloc(bytes, 1U);
  if (!r)
    return AM_ERR_OOM;
  am_ammr_write_header(r, bytes, am_rd_u16(q + 6), m->pending_token,
                       host->measure_env_gen, count);
  int rc = AM_OK;
  for (uint32_t i = 0; i < count && rc == AM_OK; ++i) {
    if (m->ammq_len - qp < 20U) {
      rc = AM_ERR_INVALID;
      break;
    }
    uint16_t sl = am_rd_u16(q + qp + 18);
    if (m->ammq_len - qp - 20U < sl) {
      rc = AM_ERR_INVALID;
      break;
    }
    int32_t w = 0, hh = 0;
    rc = host->ops.measure_text(host->ops_ctx, am_rd_u16(q + qp + 4),
                                am_rd_u16(q + qp + 6), am_rd_i32(q + qp + 8),
                                am_rd_i32(q + qp + 12), am_rd_u16(q + qp + 16),
                                q + qp + 20, sl, &w, &hh);
    /* measure_text asked to destroy the host: stop measuring and never feed
     * this round to the core; finish_turn aborts the turn and frees the host
     * once the turn has unwound (Neon HIGH-2). */
    if (host->deferred_destroy) {
      rc = AM_IOS_ERR_HOST_APPLY;
      break;
    }
    if (rc == AM_OK &&
        (w < 0 || hh < 0 || w > AM_Q4_COORD_MAX || hh > AM_Q4_COORD_MAX))
      rc = AM_ERR_INVALID;
    uint8_t *d = r + AM_AMMR_HDR_SIZE + (size_t)i * 12U;
    am_wr_u32(d, am_rd_u32(q + qp));
    am_wr_i32(d + 4, w);
    am_wr_i32(d + 8, hh);
    qp += 20U + sl;
  }
  if (rc == AM_OK && qp != m->ammq_len)
    rc = AM_ERR_INVALID;
  if (rc == AM_OK && am_rd_u32(q + 16) != host->measure_env_gen)
    rc = AM_ERR_STALE;
  if (rc == AM_OK)
    rc = am_app_provide_measures(host->app, m->pending_token, r, bytes, patch,
                                 next);
  ios_free(r);
  return rc;
}

static void destroy_now(AmIosHost *h) {
  if (!h)
    return;
  if (h->liveness)
    *h->liveness = false;
  tree_clear(&h->live);
  ios_free(h->pending_scrolls);
  if (h->app)
    am_app_destroy(h->app);
  ios_free(h);
}
static bool ops_ok(const AMUIKitOps *o) {
  return o && o->reset_all && o->create_view && o->destroy_view &&
         o->set_root && o->insert_child && o->remove_child && o->move_child &&
         o->set_frame && o->set_prop_i32 && o->set_prop_str && o->unset_prop &&
         o->bind_tap;
}

AmIosHost *am_ios_host_create(uint32_t mask, const AMUIKitOps *ops, void *ctx) {
  if (!ops_ok(ops))
    return NULL;
  AmIosHost *h = (AmIosHost *)ios_calloc(1, sizeof(*h));
  if (!h)
    return NULL;
  h->app = am_app_create(mask);
  if (!h->app) {
    ios_free(h);
    return NULL;
  }
  h->ops = *ops;
  h->ops_ctx = ctx;
#ifdef IOS_HAS_OWNER_THREAD
  h->owner_thread = pthread_self();
#endif
  h->measure_env_gen = 1;
  h->display_scale_q4 = AM_SCALE_Q4_MIN;
  return h;
}
void am_ios_host_destroy(AmIosHost *h) {
  if (!h || !on_owner_thread(h))
    return;
  if (h->apply_in_progress) {
    h->deferred_destroy = true;
    return;
  }
  destroy_now(h);
}
int am_ios_host_load_bytecode(AmIosHost *h, const uint8_t *b, size_t n) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (!h->app || !b || !n)
    return AM_ERR_INVALID;
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  return am_app_load_bytecode(h->app, b, n);
}
int am_ios_host_register_aot(AmIosHost *h, const AmAotVTable *v) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (!h->app || !v)
    return AM_ERR_INVALID;
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  return am_app_register_aot(h->app, v);
}

/* Pass 1, Pass 2 and the live-tree swap for one patch. The caller holds
 * apply_in_progress for the whole call and frees a host whose destroy was
 * deferred by a callback only after the turn has unwound. */
static int apply_patch_locked(AmIosHost *h, const AmPatchEnvelope *e,
                              bool *need_reset) {
  if (need_reset)
    *need_reset = false;
  if (!e || !e->patch_bytes)
    return AM_ERR_INVALID;
  if (e->measure_env_gen && e->measure_env_gen != h->measure_env_gen)
    return AM_ERR_STALE;
  PatchHeader ph;
  ShadowTree cand;
  int rc = pass1(h, e->patch_bytes, e->patch_len, &ph, &cand);
  if (rc != AM_OK)
    return rc;
  rc = pass2(h, &ph, &cand, e->patch_bytes, e->patch_len);
  if (rc == AM_OK && e->measure_env_gen != 0U &&
      e->measure_env_gen != h->measure_env_gen)
    rc = AM_ERR_STALE;
  if (rc != AM_OK) {
    (void)h->ops.reset_all(h->ops_ctx);
    tree_clear(&h->live);
    tree_clear(&cand);
    if (need_reset)
      *need_reset = true;
  } else {
    tree_clear(&h->live);
    h->live = cand;
    h->committed_view_epoch = ph.epoch;
    h->committed_frame_seq = ph.seq;
    for (uint32_t i = 0; i < h->live.count; ++i)
      if (h->live.nodes[i].list.bind_incarnation > h->next_bind_incarnation)
        h->next_bind_incarnation = h->live.nodes[i].list.bind_incarnation;
  }
  return rc;
}

int am_ios_host_apply_patch(AmIosHost *h, const AmPatchEnvelope *e,
                            bool *need_reset) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (need_reset)
    *need_reset = false;
  /* A patch applied from inside a host callback (a UIKit op or measure_text)
   * would replace the live tree under the turn that is running (Neon HIGH-2). */
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  h->apply_in_progress = true;
  int rc = apply_patch_locked(h, e, need_reset);
  h->apply_in_progress = false;
  if (h->deferred_destroy)
    destroy_now(h);
  return rc;
}

/* Measure rounds, patch apply and commit/abort of one staged turn; runs with
 * apply_in_progress held by finish_turn. */
static int finish_turn_locked(AmIosHost *h, int rc, AmPatchEnvelope *p,
                              AmMeasureEnvelope *m) {
  uint32_t rounds = 0;
  while (rc == AM_STATUS_MEASURE_PENDING) {
    if (++rounds > 16U) {
      am_app_abort(h->app, m->pending_token, AM_ABORT_VALIDATION);
      return AM_ERR_MEASURE_LIMIT;
    }
    uint64_t tok = m->pending_token;
    rc = measure_once(h, m, p, m);
    if (rc < 0) {
      am_app_abort(h->app, tok, AM_ABORT_VALIDATION);
      return rc;
    }
  }
  if (rc != AM_STATUS_PATCH_PENDING)
    return rc;
  bool reset = false;
  int ar = apply_patch_locked(h, p, &reset);
  if (ar != AM_OK) {
    am_app_abort(h->app, p->pending_token,
                 reset ? AM_ABORT_HOST_RESET : AM_ABORT_VALIDATION);
    return ar;
  }
  int out = am_app_commit(h->app, p->pending_token);
  if (out == AM_OK) {
    h->committed_view_epoch = am_app_committed_view_epoch(h->app);
    h->committed_frame_seq = am_app_committed_frame_seq(h->app);
    retire_scroll_acks(h, p);
  }
  return out;
}

/* Run the rest of a staged turn as ONE host callback window: every
 * measure_text and UIKit callback sees apply_in_progress, so a re-entrant
 * apply, step, reload or viewport call is refused with AM_ERR_BUSY and a
 * destroy is deferred until the turn has unwound (Neon HIGH-2). Callers must
 * not touch h after a turn during which it may have been destroyed. */
static int finish_turn(AmIosHost *h, int rc, AmPatchEnvelope *p,
                       AmMeasureEnvelope *m) {
  h->apply_in_progress = true;
  int out = finish_turn_locked(h, rc, p, m);
  h->apply_in_progress = false;
  if (h->deferred_destroy)
    destroy_now(h);
  return out;
}
int am_ios_host_step_raw(AmIosHost *h, const uint8_t *b, size_t n) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (!h->app || !b || n < AM_AMEV_HDR_SIZE || n > AM_EVENT_BUF_MAX_BYTES)
    return AM_ERR_INVALID;
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  AmPatchEnvelope p;
  AmMeasureEnvelope m;
  am_memset(&p, 0, sizeof(p));
  am_memset(&m, 0, sizeof(m));
  return finish_turn(h, am_app_step(h->app, b, n, &p, &m), &p, &m);
}

#ifndef ALIEN_MOBILE_RELEASE
int am_ios_host_hot_reload(AmIosHost *h, const uint8_t *b, size_t n,
                           const uint8_t *vp, size_t vn) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (!h->app || !b)
    return AM_ERR_INVALID;
  /* A reload issued from inside a host callback would start a nested turn
   * and apply a second patch over the one being applied (R15 M-4). */
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  AmPatchEnvelope p;
  AmMeasureEnvelope m;
  am_memset(&p, 0, sizeof(p));
  am_memset(&m, 0, sizeof(m));
  return finish_turn(h, am_app_hot_reload(h->app, b, n, vp, vn, &p, &m), &p,
                     &m);
}
int am_ios_host_hot_reload_authenticated(AmIosHost *h, AmReloadAuth *a,
                                         const uint8_t *r, size_t rn,
                                         const uint8_t *vp, size_t vn,
                                         uint8_t mac[32]) {
  /* The host MAC is an output on every path: never leave caller garbage in
   * it when the request is refused before reaching the core. */
  if (mac != NULL)
    am_memset(mac, 0, 32);
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (!h->app || !a || !r)
    return AM_ERR_INVALID;
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  AmPatchEnvelope p;
  AmMeasureEnvelope m;
  am_memset(&p, 0, sizeof(p));
  am_memset(&m, 0, sizeof(m));
  return finish_turn(
      h, am_app_hot_reload_authenticated(h->app, a, r, rn, vp, vn, &p, &m, mac),
      &p, &m);
}
#endif

static int send_event(AmIosHost *h, uint8_t kind, uint32_t node,
                      uint32_t handler, uint32_t ts, int64_t a0, int32_t a1,
                      int32_t a2, int32_t a3, int32_t a4, uint32_t aux,
                      const uint8_t *s, uint16_t sl) {
  size_t cap = AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE + sl;
  uint8_t *b = (uint8_t *)ios_calloc(cap, 1);
  if (!b)
    return AM_ERR_OOM;
  int n = am_amev_write_header(b, cap, 0, h->committed_view_epoch,
                               h->committed_frame_seq, 1);
  AmEvRec e;
  am_memset(&e, 0, sizeof(e));
  e.kind = kind;
  e.target_node_id = node;
  e.handler_id = handler;
  e.timestamp_ms = ts;
  e.arg0 = a0;
  e.arg1 = a1;
  e.arg2 = a2;
  e.arg3 = a3;
  e.arg4 = a4;
  e.aux_seq = aux;
  e.str = s;
  e.str_len = sl;
  int m = am_amev_write_record(b + n, cap - (size_t)n, &e);
  int rc = (n > 0 && m > 0) ? am_ios_host_step_raw(h, b, (size_t)n + (size_t)m)
                            : AM_ERR_INVALID;
  ios_free(b);
  return rc;
}
static const ShadowNode *event_node(AmIosHost *h, uint32_t id, uint8_t ev,
                                    uint32_t handler, uint32_t epoch) {
  if (!h || epoch != h->committed_view_epoch || ev > AM_EV_KIND_MAX)
    return NULL;
  const ShadowNode *n = node_find_c(&h->live, id);
  return n && n->handlers[ev] == handler ? n : NULL;
}
int am_ios_host_invalidate_measure_env(AmIosHost *h) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  h->measure_env_gen =
      h->measure_env_gen + 1U >= AM_ROLLOVER_LIMIT ? 1U
                                                   : h->measure_env_gen + 1U;
  return AM_OK;
}

static int send_viewport_impl(AmIosHost *h, int32_t w, int32_t hh, int32_t st,
                              int32_t sb, int32_t scale,
                              bool request_reset) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (w < 0 || hh < 0 || st < 0 || sb < 0 || w > AM_Q4_COORD_MAX ||
      hh > AM_Q4_COORD_MAX || st > AM_Q4_COORD_MAX || sb > AM_Q4_COORD_MAX ||
      scale < AM_SCALE_Q4_MIN || scale > AM_SCALE_Q4_MAX)
    return AM_ERR_INVALID;
  /* Refuse before touching display scale or the measurement environment:
   * the step below would be refused anyway inside a host callback. */
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  uint16_t flags = request_reset ? AM_EV_FLAG_REQUEST_RESET : 0U;
  if (h->display_scale_q4 != scale) {
    if (h->committed_frame_seq != 0U) {
      int rc = am_ios_host_invalidate_measure_env(h);
      if (rc != AM_OK)
        return rc;
      flags = AM_EV_FLAG_REQUEST_RESET;
    }
    h->display_scale_q4 = scale;
  }
  size_t z = AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE;
  uint8_t b[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
  int n = am_amev_write_header(b, z, flags, h->committed_view_epoch,
                               h->committed_frame_seq, 1);
  AmEvRec e;
  am_memset(&e, 0, sizeof(e));
  e.kind = AM_EV_VIEWPORT;
  e.arg0 = scale;
  e.arg1 = w;
  e.arg2 = hh;
  e.arg3 = st;
  e.arg4 = sb;
  e.aux_seq = h->measure_env_gen;
  int m = am_amev_write_record(b + n, z - (size_t)n, &e);
  return (n > 0 && m > 0) ? am_ios_host_step_raw(h, b, (size_t)n + (size_t)m)
                          : AM_ERR_INVALID;
}

int am_ios_host_send_viewport(AmIosHost *h, int32_t w, int32_t hh, int32_t st,
                              int32_t sb, int32_t scale) {
  return send_viewport_impl(h, w, hh, st, sb, scale, false);
}

int am_ios_host_send_viewport_reset(AmIosHost *h, int32_t w, int32_t hh,
                                    int32_t st, int32_t sb, int32_t scale) {
  return send_viewport_impl(h, w, hh, st, sb, scale, true);
}
int am_ios_host_send_tap(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
                         uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (!event_node(h, id, AM_EV_TAP, hd, ep))
    return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_TAP, id, hd, ts, 0, 0, 0, (int32_t)ep, 0, 0, NULL,
                    0);
}
int am_ios_host_send_scroll_provenance(
    AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
    uint64_t incarnation, uint32_t gen, uint32_t jump_seq, uint32_t seq,
    int64_t y, int32_t vh, int32_t vel, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_SCROLL, hd, ep);
  uint32_t live_jump = n && n->kind == AM_VIEW_LAZY_LIST
                           ? n->list.jump_seq
                           : (n ? n->scroll_jump_seq : 0U);
  if (!n || n->list.bind_incarnation != incarnation ||
      (n->kind == AM_VIEW_LAZY_LIST && n->list.scroll_gen != gen) ||
      live_jump != jump_seq)
    return AM_IOS_ERR_STALE_EVENT;
  /* Inside a host callback the step is refused: do not stage a pending
   * scroll sample that no event will ever carry. */
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  PendingScroll *pending = NULL;
  if (n->kind == AM_VIEW_LAZY_LIST) {
    pending = pending_get(h, n->list.list_id);
    if (pending == NULL)
      return AM_ERR_OOM;
    pending->logical_scroll_y_q4 = y;
    pending->sent_scroll_gen = gen;
    pending->sent_sample_seq = seq;
    pending->active = true;
  }
  return send_event(h, AM_EV_SCROLL, id, hd, ts, y, vh, vel, (int32_t)ep,
                    (int32_t)gen, seq, NULL, 0);
}

int am_ios_host_send_scroll(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
                            uint32_t gen, uint32_t seq, int64_t y, int32_t vh,
                            int32_t vel, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_SCROLL, hd, ep);
  if (n == NULL)
    return AM_IOS_ERR_STALE_EVENT;
  uint32_t jump = n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq
                                               : n->scroll_jump_seq;
  return am_ios_host_send_scroll_provenance(
      h, id, hd, ep, n->list.bind_incarnation, gen, jump, seq, y, vh, vel, ts);
}

int am_ios_host_get_scroll_state(const AmIosHost *h, uint32_t id,
                                 uint64_t *incarnation, uint32_t *gen,
                                 uint32_t *jump_seq, int64_t *pending_y,
                                 bool *has_pending) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = node_find_c(&h->live, id);
  if (n == NULL || (n->kind != AM_VIEW_LAZY_LIST &&
                    n->kind != AM_VIEW_SCROLL_VIEW))
    return AM_ERR_INVALID;
  const PendingScroll *p = n->kind == AM_VIEW_LAZY_LIST
                               ? pending_find((AmIosHost *)(uintptr_t)h,
                                              n->list.list_id)
                               : NULL;
  if (incarnation)
    *incarnation = n->list.bind_incarnation;
  if (gen)
    *gen = n->kind == AM_VIEW_LAZY_LIST ? n->list.scroll_gen : 0U;
  if (jump_seq)
    *jump_seq = n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq
                                             : n->scroll_jump_seq;
  if (pending_y)
    *pending_y = p ? p->logical_scroll_y_q4 : 0;
  if (has_pending)
    *has_pending = p != NULL && p->active;
  return AM_OK;
}
int am_ios_host_send_text_change(AmIosHost *h, uint32_t id, uint32_t hd,
                                 uint32_t ep, uint32_t rev, const uint8_t *s,
                                 uint16_t sl, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_TEXT_CHANGE, hd, ep);
  /* An emptied field may legitimately report (NULL, 0); only a NULL buffer
   * with a non-zero length is malformed (R15 M-4). */
  if (!n || n->kind != AM_VIEW_TEXT_FIELD || (s == NULL && sl != 0U) ||
      (sl != 0U && !am_utf8_valid(s, sl)) || rev == 0U || (rev & 1U) ||
      rev <= n->local_text_rev || rev <= n->committed_text_rev)
    return AM_IOS_ERR_STALE_EVENT;
  /* Burn the revision only once the turn succeeded: a refused or failed step
   * (BUSY, OOM, a trapping update, a rejected patch) leaves rev reusable for
   * a retry. The applied patch replaces the live shadow tree, so the node is
   * looked up again, and only within the same view epoch (node ids are only
   * stable inside one epoch). A host destroyed by a callback inside the turn
   * is never touched again (R15 M-4). */
  bool alive = true;
  bool *outer = h->liveness;
  h->liveness = &alive;
  uint32_t epoch = h->committed_view_epoch;
  int rc = send_event(h, AM_EV_TEXT_CHANGE, id, hd, ts, 0, (int32_t)rev, 0,
                      (int32_t)ep, 0, 0, s, sl);
  if (!alive) {
    if (outer != NULL)
      *outer = false;
    return rc;
  }
  h->liveness = outer;
  if (rc == AM_OK && h->committed_view_epoch == epoch) {
    ShadowNode *live = node_find(&h->live, id);
    if (live != NULL && live->kind == AM_VIEW_TEXT_FIELD &&
        rev > live->local_text_rev)
      live->local_text_rev = rev;
  }
  return rc;
}
int am_ios_host_send_text_submit(AmIosHost *h, uint32_t id, uint32_t hd,
                                 uint32_t ep, uint32_t rev, const uint8_t *s,
                                 uint16_t sl, uint32_t ts) {
  return am_ios_host_send_text_change(h, id, hd, ep, rev, s, sl, ts);
}
int am_ios_host_send_toggle(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
                            bool on, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_TOGGLE, hd, ep);
  if (!n || n->kind != AM_VIEW_TOGGLE)
    return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_TOGGLE, id, hd, ts, 0, on ? 1 : 0, 0, (int32_t)ep,
                    0, 0, NULL, 0);
}
int am_ios_host_send_dismiss_modal(AmIosHost *h, uint32_t ep, uint32_t depth,
                                   uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if (ep != h->committed_view_epoch || depth > h->live.present_count)
    return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_NAV_POP, 0, 0, ts, 0, (int32_t)depth, 0,
                    (int32_t)ep, 0, 0, NULL, 0);
}
int am_ios_host_read_effects(AmIosHost *h, const uint8_t **b, uint32_t *n) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  return h->app ? am_app_read_effects(h->app, b, n) : AM_ERR_INVALID;
}
int am_ios_host_ack_effects(AmIosHost *h) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  return h->app ? am_app_ack_effects(h->app) : AM_ERR_INVALID;
}
AmApp *am_ios_host_app(AmIosHost *h) {
  return on_owner_thread(h) ? h->app : NULL;
}
uint32_t am_ios_host_view_epoch(const AmIosHost *h) {
  return on_owner_thread(h) ? h->committed_view_epoch : 0;
}
uint32_t am_ios_host_frame_seq(const AmIosHost *h) {
  return on_owner_thread(h) ? h->committed_frame_seq : 0;
}
uint32_t am_ios_host_measure_env_gen(const AmIosHost *h) {
  return on_owner_thread(h) ? h->measure_env_gen : 0;
}
uint32_t am_ios_host_root_id(const AmIosHost *h) {
  return on_owner_thread(h) ? h->live.root_id : 0;
}
uint32_t am_ios_host_live_count(const AmIosHost *h) {
  return on_owner_thread(h) ? h->live.count : 0;
}
