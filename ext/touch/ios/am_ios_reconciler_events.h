/* am_ios_reconciler_events.h -- Event builders, URI/deep-link validation, effect reads & host getters.
 * Internal implementation fragment included only by am_ios_reconciler.c. */

static int send_event(AmIosHost *h, uint8_t kind, uint32_t node,
                      uint32_t handler, uint32_t ts, int64_t a0, int32_t a1,
                      int32_t a2, int32_t a3, int32_t a4, uint32_t aux,
                      const uint8_t *s, uint16_t sl) {
  uint8_t small[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
  size_t cap = sizeof(small) + sl;
  uint8_t *b = sl ? (uint8_t *)ios_calloc(cap, 1) : small;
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
  int m = n > 0 ? am_amev_write_record(b + n, cap - (size_t)n, &e) : n;
  int rc = m > 0 ? step_raw(h, b, (size_t)n + (size_t)m, &e) : AM_ERR_INVALID;
  if (sl)
    ios_free(b);
  return rc;
}
static const ShadowNode *event_node(AmIosHost *h, uint32_t id, uint8_t ev,
                                    uint32_t handler, uint32_t epoch) {
  if (!h || epoch != h->committed_view_epoch ||
      ev > AM_EV_KIND_MAX_UI || !am_profile_event_admitted(h->profile, ev))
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
  if (!h->app)
    return AM_ERR_INVALID;
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  uint16_t flags = request_reset ? AM_EV_FLAG_REQUEST_RESET : 0U;
  h->prev_scale_q4 = h->display_scale_q4;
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
  if (n <= 0 || m <= 0) {
    h->display_scale_q4 = h->prev_scale_q4;
    return AM_ERR_INVALID;
  }
  h->pending_scale_rollback = true;
  return am_ios_host_step_raw(h, b, (size_t)n + (size_t)m);
}

int am_ios_host_send_viewport(AmIosHost *h, int32_t w, int32_t hh, int32_t st,
                              int32_t sb, int32_t scale) {
  return send_viewport_impl(h, w, hh, st, sb, scale, false);
}

int am_ios_host_send_viewport_reset(AmIosHost *h, int32_t w, int32_t hh,
                                    int32_t st, int32_t sb, int32_t scale) {
  return send_viewport_impl(h, w, hh, st, sb, scale, true);
}

static bool is_dns_alnum_lc(uint8_t c) {
  return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9');
}

static bool is_bundle_id_char(uint8_t c) {
  return is_dns_alnum_lc(c) || c == '_';
}

static bool is_img_path_char(uint8_t c) {
  return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
         (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '-';
}

static bool valid_dns_host_lc(const uint8_t *s, size_t n) {
  if (n == 0U || n > 253U) return false;
  size_t labels = 0, i = 0, last_start = 0;
  while (i < n) {
    size_t start = i;
    while (i < n && s[i] != '.') {
      uint8_t c = s[i];
      if (!is_dns_alnum_lc(c) && c != '-') return false;
      i++;
    }
    size_t llen = i - start;
    if (llen == 0U || llen > 63U) return false;
    if (!is_dns_alnum_lc(s[start]) || !is_dns_alnum_lc(s[i - 1U])) return false;
    last_start = start;
    labels++;
    if (i < n) {
      i++;
      if (i == n) return false;
    }
  }
  return labels >= 2U && (s[last_start] >= 'a' && s[last_start] <= 'z');
}

bool am_ios_valid_image_uri(const uint8_t *uri, size_t len) {
  if (!uri || len == 0U || len > 2048U) return false;
  if (len > 9U && am_memcmp(uri, "bundle://", 9) == 0) {
    size_t idlen = len - 9U;
    if (idlen == 0U || idlen > 64U) return false;
    for (size_t i = 9U; i < len; ++i) {
      if (!is_bundle_id_char(uri[i])) return false;
    }
    return true;
  }
  if (len <= 9U || am_memcmp(uri, "https://", 8) != 0) return false;
  size_t slash = 8U;
  while (slash < len && uri[slash] != '/') slash++;
  if (slash >= len) return false;
  if (!valid_dns_host_lc(uri + 8U, slash - 8U)) return false;
  const uint8_t *p = uri + slash;
  size_t plen = len - slash;
  if (plen == 1U) return p[0] == '/';
  if (p[plen - 1U] == '/') return false;
  size_t i = 1U;
  while (i < plen) {
    size_t start = i;
    while (i < plen && p[i] != '/') {
      if (!is_img_path_char(p[i])) return false;
      i++;
    }
    size_t slen = i - start;
    if (slen == 0U) return false;
    if ((slen == 1U && p[start] == '.') ||
        (slen == 2U && p[start] == '.' && p[start + 1U] == '.')) {
      return false;
    }
    if (i < plen) i++;
  }
  return true;
}

bool am_ios_valid_deep_link_route(const uint8_t *route, size_t len) {
  if (!route || len == 0U || len > 2048U || route[0] != '/') return false;
  if (len == 1U) return true;
  if (route[len - 1U] == '/') return false;
  size_t i = 1U;
  while (i < len) {
    size_t start = i;
    while (i < len && route[i] != '/') {
      uint8_t c = route[i];
      bool ok = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
                (c >= '0' && c <= '9') || c == '_' || c == '-';
      if (!ok) return false;
      i++;
    }
    if (i == start) return false;
    if (i < len) i++;
  }
  return true;
}

int am_ios_host_send_viewport_insets(AmIosHost *h, int32_t w, int32_t hh,
                                     int32_t st, int32_t sb, int32_t sl,
                                     int32_t sr, int32_t kb, int32_t scale,
                                     bool request_reset, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  if (w < 0 || hh < 0 || st < 0 || sb < 0 || sl < 0 || sr < 0 || kb < 0 ||
      w > AM_Q4_COORD_MAX || hh > AM_Q4_COORD_MAX || st > AM_Q4_COORD_MAX ||
      sb > AM_Q4_COORD_MAX || sl > AM_Q4_COORD_MAX || sr > AM_Q4_COORD_MAX ||
      kb > AM_Q4_COORD_MAX || scale < AM_SCALE_Q4_MIN || scale > AM_SCALE_Q4_MAX)
    return AM_ERR_INVALID;
  if (h->apply_in_progress) return AM_ERR_BUSY;
  bool changed = !h->w3_has_env || w != h->w3_vp_w || hh != h->w3_vp_h ||
                 st != h->w3_safe_top || sb != h->w3_safe_bot ||
                 sl != h->w3_safe_left || sr != h->w3_safe_right ||
                 kb != h->w3_kb_bot || scale != h->display_scale_q4;
  uint16_t flags = request_reset ? AM_EV_FLAG_REQUEST_RESET : 0U;
  if (h->committed_frame_seq != 0U && changed) {
    int rc = am_ios_host_invalidate_measure_env(h);
    if (rc != AM_OK) return rc;
    if (scale != h->display_scale_q4) flags = AM_EV_FLAG_REQUEST_RESET;
  }
  size_t z = AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE;
  uint8_t b[AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE];
  int n = am_amev_write_header(b, z, flags, h->committed_view_epoch,
                               h->committed_frame_seq, 2);
  AmEvRec r0, r1;
  am_memset(&r0, 0, sizeof(r0));
  am_memset(&r1, 0, sizeof(r1));
  r0.kind = AM_EV_VIEWPORT; r0.timestamp_ms = ts;
  r0.arg0 = scale; r0.arg1 = w; r0.arg2 = hh; r0.arg3 = st; r0.arg4 = sb;
  r0.aux_seq = h->measure_env_gen;
  r1.kind = AM_EV_INSETS; r1.timestamp_ms = ts;
  r1.arg1 = sl; r1.arg2 = sr; r1.arg3 = kb;
  r1.aux_seq = h->measure_env_gen;
  int m0 = (n > 0) ? am_amev_write_record(b + n, z - (size_t)n, &r0) : -1;
  int m1 = (m0 > 0) ? am_amev_write_record(b + n + m0, z - (size_t)(n + m0), &r1) : -1;
  if (n <= 0 || m0 <= 0 || m1 <= 0) return AM_ERR_INVALID;
  if (!h->app) return AM_ERR_INVALID;
  if (h->apply_in_progress) return AM_ERR_BUSY;
  /* Stage candidate scale for Pass 1; finish_turn commits w3_vp_* on AM_OK or rolls
   * display_scale_q4 back on error BEFORE any deferred_destroy frees h. */
  h->prev_scale_q4 = h->display_scale_q4;
  h->display_scale_q4 = scale;
  h->pend_w3_w = w; h->pend_w3_h = hh; h->pend_w3_st = st; h->pend_w3_sb = sb;
  h->pend_w3_sl = sl; h->pend_w3_sr = sr; h->pend_w3_kb = kb;
  h->pending_w3_env = true;
  return am_ios_host_step_raw(h, b, (size_t)(n + m0 + m1));
}

int am_ios_host_send_long_press(AmIosHost *h, uint32_t id, uint32_t hd,
                                uint32_t ep, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_LONG_PRESS, hd, ep);
  if (!n) return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_LONG_PRESS, id, hd, ts, 0, 0, 0,
                    am_u32_to_i32(ep), 0, 0, NULL, 0);
}

int am_ios_host_send_swipe(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
                           int32_t dx_q4, uint32_t direction, int32_t dy_q4,
                           uint32_t elapsed_ms, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_SWIPE, hd, ep);
  if (!n) return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_SWIPE, id, hd, ts, (int64_t)dx_q4,
                    am_u32_to_i32(direction), dy_q4, am_u32_to_i32(ep),
                    am_u32_to_i32(elapsed_ms), 0, NULL, 0);
}

int am_ios_host_send_refresh(AmIosHost *h, uint32_t id, uint32_t hd,
                             uint32_t ep, int64_t pull_q4, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_REFRESH, hd, ep);
  if (!n || (n->kind != AM_VIEW_SCROLL_VIEW && n->kind != AM_VIEW_LAZY_LIST))
    return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_REFRESH, id, hd, ts, pull_q4, 0, 0,
                    am_u32_to_i32(ep), 0, 0, NULL, 0);
}

int am_ios_host_send_deep_link(AmIosHost *h, const uint8_t *route_utf8,
                               uint16_t route_len, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  if (!am_ios_valid_deep_link_route(route_utf8, route_len)) return AM_ERR_INVALID;
  uint32_t cep = h->app ? h->app->committed_code_epoch : 0U;
  return send_event(h, AM_EV_DEEP_LINK, 0, 0, ts, 0, 0, 0, am_u32_to_i32(cep),
                    0, 0, route_utf8, route_len);
}

int am_ios_host_send_lifecycle(AmIosHost *h, uint32_t kind, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  if (kind > (uint32_t)AM_LIFECYCLE_THEME_DARK) return AM_ERR_INVALID;
  uint32_t cep = h->app ? h->app->committed_code_epoch : 0U;
  return send_event(h, AM_EV_LIFECYCLE, 0, 0, ts, (int64_t)kind, 0, 0,
                    am_u32_to_i32(cep), 0, 0, NULL, 0);
}

static void dl_evict_stale(AmIosHost *h) {
  if (!h || !h->app) return;
  uint32_t cur = h->app->committed_code_epoch;
  while (h->dl_count > 0U) {
    uint32_t idx = h->dl_head & 15U;
    uint32_t ep = h->dl_fifo[idx].code_epoch;
    if (ep != 0U && ep != cur) {
      h->dl_head = (h->dl_head + 1U) & 15U;
      h->dl_count -= 1U;
    } else {
      break;
    }
  }
}

int am_ios_host_enqueue_deep_link(AmIosHost *h, const uint8_t *route_utf8,
                                  uint16_t route_len) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  if (!am_ios_valid_deep_link_route(route_utf8, route_len)) return AM_ERR_INVALID;
  dl_evict_stale(h);
  if (h->dl_count >= 16U) return AM_OK;
  uint32_t slot = (h->dl_head + h->dl_count) & 15U;
  h->dl_fifo[slot].code_epoch = (h->app && h->app->code[h->app->code_active].loaded)
                                    ? h->app->committed_code_epoch : 0U;
  h->dl_fifo[slot].len = route_len;
  am_memcpy(h->dl_fifo[slot].route, route_utf8, route_len);
  h->dl_fifo[slot].route[route_len] = 0;
  h->dl_count += 1U;
  return AM_OK;
}

int am_ios_host_drain_deep_link(AmIosHost *h, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK) return guard;
  dl_evict_stale(h);
  if (h->dl_count == 0U) return AM_OK;
  uint32_t idx = h->dl_head & 15U;
  if (h->dl_fifo[idx].code_epoch == 0U && h->app) {
    h->dl_fifo[idx].code_epoch = h->app->committed_code_epoch;
  }
  int rc = am_ios_host_send_deep_link(h, h->dl_fifo[idx].route, h->dl_fifo[idx].len, ts);
  if (rc == AM_OK) {
    h->dl_head = (h->dl_head + 1U) & 15U;
    h->dl_count -= 1U;
  }
  return rc;
}

uint32_t am_ios_host_pending_deep_links(const AmIosHost *h) {
  return on_owner_thread(h) ? h->dl_count : 0U;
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
  ShadowNode *n = ep == h->committed_view_epoch ? node_local(&h->live, id) : NULL;
  uint32_t live_jump = n && n->kind == AM_VIEW_LAZY_LIST
                           ? n->list.jump_seq
                           : (n ? n->scroll_jump_seq : 0U);
  if (!n || (n->kind != AM_VIEW_LAZY_LIST && n->kind != AM_VIEW_SCROLL_VIEW) ||
      n->handlers[AM_EV_SCROLL] != hd || n->list.bind_incarnation != incarnation ||
      (n->kind == AM_VIEW_LAZY_LIST && n->list.scroll_gen != gen) ||
      live_jump != jump_seq || seq <= n->last_scroll_sample_seq)
    return AM_IOS_ERR_STALE_EVENT;
  /* Inside a host callback the step is refused: do not stage a pending
   * scroll sample that no event will ever carry. Also reject malformed
   * scroll geometry before mutating pending_scrolls or last_scroll_sample_seq. */
  if (!h->app)
    return AM_ERR_INVALID;
  if (h->apply_in_progress)
    return AM_ERR_BUSY;
  if (y < 0 || y > (int64_t)AM_MAX_LAZY_TOTAL * (int64_t)AM_LAZY_ITEM_H_MAX ||
      vh < 0 || vel < AM_Q4_COORD_MIN || vel > AM_Q4_COORD_MAX)
    return AM_ERR_INVALID;
  PendingScroll *pending = NULL;
  if (n->kind == AM_VIEW_LAZY_LIST) {
    pending = pending_get(h, n->list.list_id);
    if (pending == NULL)
      return AM_ERR_OOM;
    pending->logical_scroll_y_q4 = y;
    pending->sent_scroll_gen = gen;
    pending->sent_sample_seq = seq;
    pending->sent_jump_seq = jump_seq;
  }
  n->last_scroll_sample_seq = seq;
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
  uint32_t slot = n->kind == AM_VIEW_LAZY_LIST ? pending_slot(h, n->list.list_id)
                                              : UINT32_MAX;
  const PendingScroll *p = slot != UINT32_MAX ? &h->pending_scrolls[slot] : NULL;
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
    *has_pending = p != NULL;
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
  /* finish_turn records the revision only on success, before unwinding a
   * deferred destroy. An aborted or refused revision remains retryable. */
  return send_event(h, AM_EV_TEXT_CHANGE, id, hd, ts, 0, am_u32_to_i32(rev), 0,
                    am_u32_to_i32(ep), 0, 0, s, sl);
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
int am_ios_host_send_pinch(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
                           int32_t scale_q8, int32_t focal_x_q4,
                           int32_t focal_y_q4, uint32_t phase, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_PINCH, hd, ep);
  if (!n)
    return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_PINCH, id, hd, ts, (int64_t)scale_q8, focal_x_q4,
                    focal_y_q4, am_u32_to_i32(ep), am_u32_to_i32(phase), 0,
                    NULL, 0);
}
int am_ios_host_send_pan(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
                         int32_t dx_q4, int32_t dy_q4, int16_t vx_pt_s,
                         int16_t vy_pt_s, uint32_t phase, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_PAN, hd, ep);
  if (!n)
    return AM_IOS_ERR_STALE_EVENT;
  uint32_t vel_packed = (phase == AM_GEST_PHASE_BEGIN || phase == AM_GEST_PHASE_CANCEL)
                            ? 0U
                            : (((uint32_t)(uint16_t)vx_pt_s << 16) |
                               (uint32_t)(uint16_t)vy_pt_s);
  return send_event(h, AM_EV_PAN, id, hd, ts, (int64_t)dx_q4,
                    am_u32_to_i32(vel_packed), dy_q4, am_u32_to_i32(ep),
                    am_u32_to_i32(phase), 0, NULL, 0);
}
int am_ios_host_send_double_tap(AmIosHost *h, uint32_t id, uint32_t hd,
                                uint32_t ep, int32_t x_q4, int32_t y_q4,
                                uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_DOUBLE_TAP, hd, ep);
  if (!n)
    return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_DOUBLE_TAP, id, hd, ts, (int64_t)x_q4, 0, y_q4,
                    am_u32_to_i32(ep), 0, 0, NULL, 0);
}
int am_ios_host_send_native_event(AmIosHost *h, uint32_t id, uint32_t hd,
                                  uint32_t ep, int32_t event_code,
                                  uint32_t arg1_u, int32_t arg2,
                                  const uint8_t *utf8, uint16_t len,
                                  uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  const ShadowNode *n = event_node(h, id, AM_EV_NATIVE_EVENT, hd, ep);
  if (!n || n->kind != AM_VIEW_NATIVE)
    return AM_IOS_ERR_STALE_EVENT;
  if ((utf8 == NULL && len != 0U) || len > AM_NATIVE_EVENT_STR_MAX ||
      am_bytes_have_nul(utf8, len) || !am_utf8_valid(utf8, len))
    return AM_ERR_INVALID;
  return send_event(h, AM_EV_NATIVE_EVENT, id, hd, ts, (int64_t)event_code,
                    am_u32_to_i32(arg1_u), arg2, am_u32_to_i32(ep), 0, 0,
                    utf8, len);
}
int am_ios_host_send_effect_result(AmIosHost *h, uint32_t effect_id,
                                   int32_t status, uint32_t origin_code_epoch,
                                   const uint8_t *detail_utf8,
                                   uint16_t detail_len, uint32_t ts) {
  int guard = owner_status(h);
  if (guard != AM_OK)
    return guard;
  if ((detail_utf8 == NULL && detail_len != 0U) ||
      !am_utf8_valid(detail_utf8, detail_len))
    return AM_ERR_INVALID;
  return send_event(h, AM_EV_EFFECT_RESULT, 0, 0, ts, 0,
                    am_u32_to_i32(effect_id), status,
                    am_u32_to_i32(origin_code_epoch), 0, 0, detail_utf8,
                    detail_len);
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
