/* Full in-memory AMUIKitOps implementation used by Linux tests. */
#include "AMUIKitMockRuntime.h"

void am_mock_uikit_init(AmMockUIKit *m) { am_memset(m, 0, sizeof(*m)); }
#define MOCK_INDEX_CAP (2U * AM_MOCK_MAX_VIEWS)

static uint32_t find_slot(const AmMockUIKit *m, uint32_t id) {
  return ios_index_get(m->ids, MOCK_INDEX_CAP, id);
}
static AmMockView *find(AmMockUIKit *m, uint32_t id) {
  uint32_t slot = find_slot(m, id);
  return slot ? &m->views[slot - 1U] : NULL;
}
const AmMockView *am_mock_uikit_find(const AmMockUIKit *m, uint32_t id) {
  uint32_t slot = m ? find_slot(m, id) : 0U;
  return slot ? &m->views[slot - 1U] : NULL;
}
static int bump(AmMockUIKit *m) {
  m->mutation_calls++;
  return m->fail_on_mutation_n && m->mutation_calls == m->fail_on_mutation_n
             ? AM_IOS_ERR_HOST_APPLY
             : AM_OK;
}
static int reset(void *c) {
  AmMockUIKit *m = c;
  m->reset_calls++;
  for (uint32_t i = 0; i < m->next_slot; i++)
    m->views[i].alive = false;
  am_memset(m->ids, 0, sizeof(m->ids));
  m->free_count = m->next_slot = 0;
  m->live_count = m->root_id = m->presentation_depth = 0;
  return AM_OK;
}
static int create(void *c, uint32_t id, AmViewKind k) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  if (!id || (uint32_t)k >= (uint32_t)AM_VIEW_KIND_COUNT_UI || find_slot(m, id))
    return AM_ERR_INVALID;
  if (m->live_count == AM_MOCK_MAX_VIEWS)
    return AM_ERR_OOM;
  uint32_t slot = m->free_count ? m->free_slots[--m->free_count] : m->next_slot++;
  AmMockView *v = &m->views[slot];
  am_memset(v, 0, sizeof(*v));
  v->alive = true;
  v->node_id = id;
  v->kind = k;
  for (uint32_t p = 1; p <= AM_PROP_FOCUSED; p++)
    v->props[p] = am_prop_i32_default((uint16_t)p);
  v->bg_rgba = v->props[AM_PROP_BG_RGBA];
  v->fg_rgba = v->props[AM_PROP_FG_RGBA];
  v->font_size_q4 = v->props[AM_PROP_FONT_SIZE_Q4];
  v->enabled = v->props[AM_PROP_ENABLED];
  ios_index_put(m->ids, MOCK_INDEX_CAP, id, slot + 1U);
  m->live_count++;
  return AM_OK;
}
static int destroy(void *c, uint32_t id) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v || v->child_count || v->parent_id || m->root_id == id)
    return AM_ERR_INVALID;
  ios_index_erase(m->ids, MOCK_INDEX_CAP, id);
  m->free_slots[m->free_count++] = (uint32_t)(v - m->views);
  v->alive = false;
  m->live_count--;
  return AM_OK;
}
static int root(void *c, uint32_t id) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  if (id && !find(m, id))
    return AM_ERR_INVALID;
  m->root_id = id;
  return AM_OK;
}
static int insert(void *c, uint32_t p, uint32_t id, uint32_t at) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  m->last_insert_order = m->mutation_calls;
  AmMockView *pv = find(m, p), *v = find(m, id);
  if (!pv || !v || v->parent_id || at > pv->child_count ||
      pv->child_count >= AM_MOCK_MAX_CHILDREN)
    return AM_ERR_INVALID;
  if (at < pv->child_count)
    am_memmove(pv->children + at + 1, pv->children + at,
               (size_t)(pv->child_count - at) * 4U);
  pv->children[at] = id;
  pv->child_count++;
  v->parent_id = p;
  return AM_OK;
}
static int remove_c(void *c, uint32_t p, uint32_t id) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *pv = find(m, p), *v = find(m, id);
  if (!pv || !v || v->parent_id != p)
    return AM_ERR_INVALID;
  uint32_t i = 0;
  while (i < pv->child_count && pv->children[i] != id)
    i++;
  if (i == pv->child_count)
    return AM_ERR_INVALID;
  if (i + 1 < pv->child_count)
    am_memmove(pv->children + i, pv->children + i + 1,
               (size_t)(pv->child_count - i - 1) * 4U);
  pv->child_count--;
  v->parent_id = 0;
  return AM_OK;
}
static int move(void *c, uint32_t p, uint32_t id, uint32_t to) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, p);
  if (!v || to >= v->child_count)
    return AM_ERR_INVALID;
  uint32_t from = 0;
  while (from < v->child_count && v->children[from] != id)
    from++;
  if (from == v->child_count)
    return AM_ERR_INVALID;
  uint32_t x = v->children[from];
  if (from < to)
    am_memmove(v->children + from, v->children + from + 1,
               (size_t)(to - from) * 4U);
  else if (from > to)
    am_memmove(v->children + to + 1, v->children + to,
               (size_t)(from - to) * 4U);
  v->children[to] = x;
  return AM_OK;
}
static int frame(void *c, uint32_t id, int32_t x, int32_t y, int32_t w,
                 int32_t h) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v)
    return AM_ERR_INVALID;
  m->last_frame_order = m->mutation_calls;
  v->x_q4 = x;
  v->y_q4 = y;
  v->w_q4 = w;
  v->h_q4 = h;
  if (m->destroy_host_on_next_set_frame && m->host_for_reentrant_destroy) {
    m->destroy_host_on_next_set_frame = false;
    am_ios_host_destroy(m->host_for_reentrant_destroy);
  }
  return AM_OK;
}
static int i32(void *c, uint32_t id, uint16_t p, int32_t x) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v || p > AM_PROP_FOCUSED || !am_profile_prop_i32_admitted(AM_PROFILE_UI_V1, p))
    return AM_ERR_INVALID;
  v->props[p] = x;
  if (p == AM_PROP_BG_RGBA)
    v->bg_rgba = x;
  else if (p == AM_PROP_FG_RGBA)
    v->fg_rgba = x;
  else if (p == AM_PROP_FONT_SIZE_Q4)
    v->font_size_q4 = x;
  else if (p == AM_PROP_ENABLED)
    v->enabled = x;
  return AM_OK;
}
static int str(void *c, uint32_t id, uint16_t p, const uint8_t *s, uint16_t n) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v)
    return AM_ERR_INVALID;
  uint8_t *d = NULL;
  uint16_t *ln = NULL;
  uint16_t cap = (uint16_t)AM_MOCK_MAX_TEXT;
  if (p == AM_PROP_TEXT) {
    d = v->text;
    ln = &v->text_len;
  } else if (p == AM_PROP_PLACEHOLDER) {
    d = v->placeholder;
    ln = &v->placeholder_len;
  } else if (p == AM_PROP_NATIVE_KIND) {
    d = v->native_kind;
    ln = &v->native_kind_len;
    cap = (uint16_t)AM_NATIVE_KIND_MAX_BYTES;
  } else if (p == AM_PROP_NATIVE_CONFIG) {
    d = v->native_config;
    ln = &v->native_config_len;
    cap = (uint16_t)sizeof(v->native_config);
  }
  if (d) {
    uint16_t z = n < cap ? n : cap;
    if (z > 0)
      am_memcpy(d, s, z);
    *ln = z;
  }
  return AM_OK;
}
static int unset(void *c, uint32_t id, uint16_t p) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v)
    return AM_ERR_INVALID;
  if (p == AM_PROP_TEXT)
    v->text_len = 0;
  else if (p == AM_PROP_PLACEHOLDER)
    v->placeholder_len = 0;
  else if (p == AM_PROP_NATIVE_CONFIG)
    v->native_config_len = 0;
  else if (p <= AM_PROP_FOCUSED && am_profile_prop_i32_admitted(AM_PROFILE_UI_V1, p)) {
    v->props[p] = am_prop_i32_default(p);
    if (p == AM_PROP_BG_RGBA)
      v->bg_rgba = v->props[p];
    else if (p == AM_PROP_FG_RGBA)
      v->fg_rgba = v->props[p];
    else if (p == AM_PROP_FONT_SIZE_Q4)
      v->font_size_q4 = v->props[p];
    else if (p == AM_PROP_ENABLED)
      v->enabled = v->props[p];
  } else if (!am_profile_prop_str_admitted(AM_PROFILE_UI_V1, p))
    return AM_ERR_INVALID;
  return AM_OK;
}
static int bind_event(void *c, uint32_t id, uint8_t ev, uint32_t hd,
                      uint32_t ep, uint64_t incarnation, uint32_t gen,
                      uint32_t jump) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v || ev > AM_EV_KIND_MAX_UI || !am_profile_event_bindable(AM_PROFILE_UI_V1, v->kind, ev))
    return AM_ERR_INVALID;
  v->handlers[ev] = hd;
  v->handler_epoch[ev] = ep;
  if (ev == AM_EV_TAP) {
    v->tap_handler_id = hd;
    v->tap_view_epoch = ep;
  }
  if (ev == AM_EV_SCROLL) {
    v->bind_incarnation = incarnation;
    v->scroll_gen = gen;
    v->jump_seq = jump;
  }
  return AM_OK;
}
static int tap(void *c, uint32_t id, uint32_t hd, uint32_t ep) {
  return bind_event(c, id, AM_EV_TAP, hd, ep, 0, 0, 0);
}
static int present(void *c, const AmIosPresentation *e, uint8_t n,
                   uint32_t ep) {
  (void)ep;
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  if (n > AM_IOS_MAX_PRESENT_DEPTH)
    return AM_ERR_INVALID;
  for (uint32_t i = 0; i < n; i++)
    if (!find(m, e[i].root_node_id))
      return AM_ERR_INVALID;
  m->present_order = m->mutation_calls;
  m->presentation_depth = n;
  for (uint32_t i = 0; i < n; i++) {
    m->presentation[i] = e[i];
    uint16_t len = e[i].title_len < AM_MOCK_MAX_TEXT
                       ? e[i].title_len : AM_MOCK_MAX_TEXT;
    if (len)
      am_memcpy(m->presentation_titles[i], e[i].title_utf8, len);
    m->presentation[i].title_utf8 = m->presentation_titles[i];
    m->presentation[i].title_len = len;
  }
  return AM_OK;
}
static int window(void *c, uint32_t id, const AmIosListWindow *w) {
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v || v->kind != AM_VIEW_LAZY_LIST)
    return AM_ERR_INVALID;
  v->list_id = w->list_id;
  v->total = w->total_items;
  v->first = w->first_idx;
  v->end = w->end_idx;
  v->item_h_q4 = w->item_h_q4;
  v->content_h_q4 = w->content_h_q4;
  v->logical_base_y_q4 = w->logical_base_y_q4;
  v->window_origin_y_q4 = w->window_origin_y_q4;
  v->scroll_y_q4 = w->restore_scroll_y_q4;
  v->scroll_gen = w->scroll_gen;
  v->jump_seq = w->jump_seq;
  v->bind_incarnation = w->bind_incarnation;
  return AM_OK;
}
static int scroll(void *c, uint32_t id, int64_t y, uint32_t seq,
                  uint64_t incarnation, bool restore) {
  (void)restore;
  AmMockUIKit *m = c;
  int rc = bump(m);
  if (rc)
    return rc;
  AmMockView *v = find(m, id);
  if (!v || (v->kind != AM_VIEW_LAZY_LIST && v->kind != AM_VIEW_SCROLL_VIEW))
    return AM_ERR_INVALID;
  int64_t max =
      (v->kind == AM_VIEW_LAZY_LIST ? v->content_h_q4
                                    : v->props[AM_PROP_SCROLL_CONTENT_H]) -
      v->h_q4;
  if (max < 0)
    max = 0;
  v->scroll_y_q4 = am_clamp_i64(y, 0, max);
  v->jump_seq = seq;
  v->bind_incarnation = incarnation;
  return AM_OK;
}
static int measure(void *c, uint16_t fid, uint16_t fw, int32_t fs, int32_t mw,
                   uint16_t ml, const uint8_t *s, uint16_t n, int32_t *ow,
                   int32_t *oh) {
  (void)fid;
  (void)fw;
  AmMockUIKit *m = c;
  m->measure_calls++;
  int64_t w = (int64_t)am_utf8_codepoints(s, n) * (fs > 0 ? fs / 2 : 112);
  int32_t lines = 1;
  if (mw > 0 && w > mw) {
    lines = (int32_t)((w + mw - 1) / mw);
    w = mw;
  }
  if (ml && lines > ml)
    lines = ml;
  *ow = (int32_t)am_clamp_i64(w, 0, AM_Q4_COORD_MAX);
  *oh = (int32_t)am_clamp_i64((int64_t)lines * (fs > 0 ? (int64_t)fs * 5 / 4 : 280), 0,
                              AM_Q4_COORD_MAX);
  return AM_OK;
}
AMUIKitOps am_mock_uikit_ops(void) {
  AMUIKitOps o;
  am_memset(&o, 0, sizeof(o));
  o.reset_all = reset;
  o.create_view = create;
  o.destroy_view = destroy;
  o.set_root = root;
  o.insert_child = insert;
  o.remove_child = remove_c;
  o.move_child = move;
  o.set_frame = frame;
  o.set_prop_i32 = i32;
  o.set_prop_str = str;
  o.unset_prop = unset;
  o.bind_tap = tap;
  o.measure_text = measure;
  o.bind_event = bind_event;
  o.present_stack = present;
  o.list_window = window;
  o.scroll_to = scroll;
  return o;
}
