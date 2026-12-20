/* am_ios_reconciler_events.h -- Event builders, URI/deep-link validators, effect reads & host getters.
 * Internal implementation fragment included only by am_ios_reconciler.c. */

static int send_event(AmIosHost *h, uint8_t kind, uint32_t node, uint32_t handler, uint32_t ts,
                      int64_t a0, int32_t a1, int32_t a2, int32_t a3, int32_t a4, uint32_t aux,
                      const uint8_t *s, uint16_t sl) {
  uint8_t small[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
  size_t cap = sizeof(small) + sl;
  uint8_t *b = sl ? (uint8_t *)ios_calloc(cap, 1) : small;
  if (!b) return AM_ERR_OOM;
  int n = am_amev_write_header(b, cap, 0, h->committed_view_epoch, h->committed_frame_seq, 1);
  AmEvRec e = {.kind = kind, .target_node_id = node, .handler_id = handler, .timestamp_ms = ts,
               .arg0 = a0, .arg1 = a1, .arg2 = a2, .arg3 = a3, .arg4 = a4, .aux_seq = aux, .str = s, .str_len = sl};
  int m = n > 0 ? am_amev_write_record(b + n, cap - (size_t)n, &e) : n;
  int rc = m > 0 ? step_raw(h, b, (size_t)n + (size_t)m, &e) : AM_ERR_INVALID;
  if (sl) ios_free(b);
  return rc;
}
static const ShadowNode *event_node(AmIosHost *h, uint32_t id, uint8_t ev, uint32_t handler, uint32_t epoch) {
  if (!h || epoch != h->committed_view_epoch || ev > AM_EV_KIND_MAX_UI || !am_profile_event_admitted(h->profile, ev))
    return NULL;
  const ShadowNode *n = node_find_c(&h->live, id);
  return n && n->handlers[ev] == handler ? n : NULL;
}
static int bound_node_check(AmIosHost *h, uint32_t id, uint8_t ev, uint32_t hd, uint32_t ep, const ShadowNode **out) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  const ShadowNode *n = event_node(h, id, ev, hd, ep);
  if (!n) return AM_IOS_ERR_STALE_EVENT;
  if (out) *out = n;
  return AM_OK;
}
static int send_bound_event(AmIosHost *h, uint8_t ev, uint32_t id, uint32_t hd, uint32_t ep,
                            uint32_t ts, int64_t a0, int32_t a1, int32_t a2, int32_t a4) {
  int rc = bound_node_check(h, id, ev, hd, ep, NULL);
  return rc != AM_OK ? rc : send_event(h, ev, id, hd, ts, a0, a1, a2, am_u32_to_i32(ep), a4, 0, NULL, 0);
}
static int send_app_event(AmIosHost *h, uint8_t kind, int64_t a0, const uint8_t *s, uint16_t sl, uint32_t ts) {
  uint32_t cep = h->app ? h->app->committed_code_epoch : 0U;
  return send_event(h, kind, 0, 0, ts, a0, 0, 0, am_u32_to_i32(cep), 0, 0, s, sl);
}
static bool q4_coord_ok(int32_t v) { return v >= 0 && v <= AM_Q4_COORD_MAX; }

int am_ios_host_invalidate_measure_env(AmIosHost *h) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  h->measure_env_gen = h->measure_env_gen + 1U >= AM_ROLLOVER_LIMIT ? 1U : h->measure_env_gen + 1U;
  return AM_OK;
}

static int send_viewport_common(AmIosHost *h, IosViewportEnv env, int32_t scale,
                                bool with_insets, bool request_reset, uint32_t ts) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (!q4_coord_ok(env.w) || !q4_coord_ok(env.h) || !q4_coord_ok(env.st) || !q4_coord_ok(env.sb) ||
      (with_insets && (!q4_coord_ok(env.sl) || !q4_coord_ok(env.sr) || !q4_coord_ok(env.kb))) ||
      scale < AM_SCALE_Q4_MIN || scale > AM_SCALE_Q4_MAX)
    return AM_ERR_INVALID;
  /* Refuse before mutating display scale or measure_env_gen inside a host callback. */
  if (!h->app) return AM_ERR_INVALID;
  if (h->apply_in_progress) return AM_ERR_BUSY;
  bool scale_changed = scale != h->display_scale_q4;
  bool inv = with_insets ? (!h->w3_has_env || scale_changed || am_memcmp(&h->w3_env, &env, sizeof(env)) != 0)
                         : scale_changed;
  uint16_t flags = request_reset ? AM_EV_FLAG_REQUEST_RESET : 0U;
  if (h->committed_frame_seq && inv) {
    if ((rc = am_ios_host_invalidate_measure_env(h)) != AM_OK) return rc;
    if (scale_changed) flags = AM_EV_FLAG_REQUEST_RESET;
  }
  uint8_t b[AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE];
  size_t z = AM_AMEV_HDR_SIZE + (with_insets ? 2U : 1U) * AM_AMEV_REC_HDR_SIZE;
  int n = am_amev_write_header(b, z, flags, h->committed_view_epoch, h->committed_frame_seq, with_insets ? 2 : 1);
  AmEvRec r0 = {.kind = AM_EV_VIEWPORT, .timestamp_ms = ts, .arg0 = scale,
                .arg1 = env.w, .arg2 = env.h, .arg3 = env.st, .arg4 = env.sb, .aux_seq = h->measure_env_gen};
  int m0 = n > 0 ? am_amev_write_record(b + n, z - (size_t)n, &r0) : -1, m1 = 0;
  if (with_insets && m0 > 0) {
    AmEvRec r1 = {.kind = AM_EV_INSETS, .timestamp_ms = ts,
                  .arg1 = env.sl, .arg2 = env.sr, .arg3 = env.kb, .aux_seq = h->measure_env_gen};
    m1 = am_amev_write_record(b + n + m0, z - (size_t)(n + m0), &r1);
  }
  if (n <= 0 || m0 <= 0 || (with_insets && m1 <= 0)) return AM_ERR_INVALID;
  /* Stage candidate scale/insets; finish_turn commits or rolls back before deferred destroy. */
  h->prev_scale_q4 = h->display_scale_q4; h->display_scale_q4 = scale;
  if (with_insets) { h->pend_w3_env = env; h->pending_w3_env = true; }
  else h->pending_scale_rollback = true;
  return am_ios_host_step_raw(h, b, (size_t)(n + m0 + m1));
}

int am_ios_host_send_viewport(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t scale) {
  return send_viewport_common(h, (IosViewportEnv){w, hh, st, sb, 0, 0, 0}, scale, false, false, 0);
}
int am_ios_host_send_viewport_reset(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t scale) {
  return send_viewport_common(h, (IosViewportEnv){w, hh, st, sb, 0, 0, 0}, scale, false, true, 0);
}
int am_ios_host_send_viewport_insets(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb,
                                     int32_t sl, int32_t sr, int32_t kb, int32_t scale, bool request_reset, uint32_t ts) {
  return send_viewport_common(h, (IosViewportEnv){w, hh, st, sb, sl, sr, kb}, scale, true, request_reset, ts);
}

static bool is_alnum_lc(uint8_t c) { return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9'); }
static bool valid_dns_host_lc(const uint8_t *s, size_t n) {
  if (!n || n > 253U) return false;
  size_t labels = 0, i = 0, last_start = 0;
  while (i < n) {
    size_t start = i;
    while (i < n && s[i] != '.') { if (!is_alnum_lc(s[i]) && s[i] != '-') return false; i++; }
    size_t llen = i - start;
    if (!llen || llen > 63U || !is_alnum_lc(s[start]) || !is_alnum_lc(s[i - 1U])) return false;
    last_start = start; labels++;
    if (i < n && ++i == n) return false;
  }
  return labels >= 2U && s[last_start] >= 'a' && s[last_start] <= 'z';
}
static bool valid_slash_path(const uint8_t *p, size_t len, bool allow_dot) {
  if (!p || !len || len > 2048U || p[0] != '/') return false;
  if (len == 1U) return true;
  if (p[len - 1U] == '/') return false;
  for (size_t i = 1U; i < len;) {
    size_t start = i;
    while (i < len && p[i] != '/') {
      uint8_t c = p[i++];
      if (!(is_alnum_lc(c) || (c >= 'A' && c <= 'Z') || c == '_' || c == '-' || (allow_dot && c == '.'))) return false;
    }
    size_t slen = i - start;
    if (!slen || (allow_dot && p[start] == '.' && (slen == 1U || (slen == 2U && p[start + 1U] == '.')))) return false;
    if (i < len) i++;
  }
  return true;
}
bool am_ios_valid_image_uri(const uint8_t *uri, size_t len) {
  if (!uri || !len || len > 2048U) return false;
  if (len > 9U && am_memcmp(uri, "bundle://", 9) == 0) {
    if (len - 9U > 64U) return false;
    for (size_t i = 9U; i < len; ++i) if (!is_alnum_lc(uri[i]) && uri[i] != '_') return false;
    return true;
  }
  if (len <= 9U || am_memcmp(uri, "https://", 8) != 0) return false;
  size_t slash = 8U;
  while (slash < len && uri[slash] != '/') slash++;
  return slash < len && valid_dns_host_lc(uri + 8U, slash - 8U) && valid_slash_path(uri + slash, len - slash, true);
}
bool am_ios_valid_deep_link_route(const uint8_t *route, size_t len) { return valid_slash_path(route, len, false); }

int am_ios_host_send_tap(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t ts) {
  return send_bound_event(h, AM_EV_TAP, id, hd, ep, ts, 0, 0, 0, 0);
}
int am_ios_host_send_long_press(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t ts) {
  return send_bound_event(h, AM_EV_LONG_PRESS, id, hd, ep, ts, 0, 0, 0, 0);
}
int am_ios_host_send_swipe(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t dx_q4,
                           uint32_t direction, int32_t dy_q4, uint32_t elapsed_ms, uint32_t ts) {
  return send_bound_event(h, AM_EV_SWIPE, id, hd, ep, ts, (int64_t)dx_q4,
                          am_u32_to_i32(direction), dy_q4, am_u32_to_i32(elapsed_ms));
}
int am_ios_host_send_refresh(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int64_t pull_q4, uint32_t ts) {
  const ShadowNode *n;
  int rc = bound_node_check(h, id, AM_EV_REFRESH, hd, ep, &n);
  if (rc != AM_OK) return rc;
  return (n->kind != AM_VIEW_SCROLL_VIEW && n->kind != AM_VIEW_LAZY_LIST)
             ? AM_IOS_ERR_STALE_EVENT : send_event(h, AM_EV_REFRESH, id, hd, ts, pull_q4, 0, 0, am_u32_to_i32(ep), 0, 0, NULL, 0);
}
int am_ios_host_send_deep_link(AmIosHost *h, const uint8_t *route_utf8, uint16_t route_len, uint32_t ts) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  return am_ios_valid_deep_link_route(route_utf8, route_len)
             ? send_app_event(h, AM_EV_DEEP_LINK, 0, route_utf8, route_len, ts) : AM_ERR_INVALID;
}
int am_ios_host_send_lifecycle(AmIosHost *h, uint32_t kind, uint32_t ts) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  return kind <= (uint32_t)AM_LIFECYCLE_THEME_DARK ? send_app_event(h, AM_EV_LIFECYCLE, (int64_t)kind, NULL, 0, ts)
                                                   : AM_ERR_INVALID;
}

static void dl_evict_stale(AmIosHost *h) {
  if (!h || !h->app) return;
  uint32_t cur = h->app->committed_code_epoch;
  while (h->dl_count) {
    uint32_t ep = h->dl_fifo[h->dl_head & 15U].code_epoch;
    if (ep && ep != cur) { h->dl_head = (h->dl_head + 1U) & 15U; h->dl_count--; }
    else break;
  }
}
int am_ios_host_enqueue_deep_link(AmIosHost *h, const uint8_t *route_utf8, uint16_t route_len) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (!am_ios_valid_deep_link_route(route_utf8, route_len)) return AM_ERR_INVALID;
  dl_evict_stale(h);
  if (h->dl_count >= 16U) return AM_OK;
  uint32_t slot = (h->dl_head + h->dl_count++) & 15U;
  h->dl_fifo[slot].code_epoch = (h->app && h->app->code[h->app->code_active].loaded) ? h->app->committed_code_epoch : 0U;
  h->dl_fifo[slot].len = route_len;
  am_memcpy(h->dl_fifo[slot].route, route_utf8, route_len);
  h->dl_fifo[slot].route[route_len] = 0;
  return AM_OK;
}
int am_ios_host_drain_deep_link(AmIosHost *h, uint32_t ts) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  dl_evict_stale(h);
  if (!h->dl_count) return AM_OK;
  uint32_t idx = h->dl_head & 15U;
  if (!h->dl_fifo[idx].code_epoch && h->app) h->dl_fifo[idx].code_epoch = h->app->committed_code_epoch;
  if ((rc = am_ios_host_send_deep_link(h, h->dl_fifo[idx].route, h->dl_fifo[idx].len, ts)) == AM_OK) {
    h->dl_head = (h->dl_head + 1U) & 15U; h->dl_count--;
  }
  return rc;
}
uint32_t am_ios_host_pending_deep_links(const AmIosHost *h) { return on_owner_thread(h) ? h->dl_count : 0U; }

int am_ios_host_send_scroll_provenance(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint64_t incarnation,
                                       uint32_t gen, uint32_t jump_seq, uint32_t seq, int64_t y,
                                       int32_t vh, int32_t vel, uint32_t ts) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  ShadowNode *n = ep == h->committed_view_epoch ? node_local(&h->live, id) : NULL;
  uint32_t live_jump = n && n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq : (n ? n->scroll_jump_seq : 0U);
  if (!n || (n->kind != AM_VIEW_LAZY_LIST && n->kind != AM_VIEW_SCROLL_VIEW) ||
      n->handlers[AM_EV_SCROLL] != hd || n->list.bind_incarnation != incarnation ||
      (n->kind == AM_VIEW_LAZY_LIST && n->list.scroll_gen != gen) || live_jump != jump_seq ||
      seq <= n->last_scroll_sample_seq)
    return AM_IOS_ERR_STALE_EVENT;
  /* Validate app/re-entrancy/geometry before mutating pending_scrolls or last_scroll_sample_seq. */
  if (!h->app) return AM_ERR_INVALID;
  if (h->apply_in_progress) return AM_ERR_BUSY;
  if (y < 0 || y > (int64_t)AM_MAX_LAZY_TOTAL * (int64_t)AM_LAZY_ITEM_H_MAX ||
      vh < 0 || vel < AM_Q4_COORD_MIN || vel > AM_Q4_COORD_MAX)
    return AM_ERR_INVALID;
  if (n->kind == AM_VIEW_LAZY_LIST) {
    PendingScroll *pending = pending_get(h, n->list.list_id);
    if (!pending) return AM_ERR_OOM;
    *pending = (PendingScroll){n->list.list_id, y, gen, seq, jump_seq};
  }
  n->last_scroll_sample_seq = seq;
  return send_event(h, AM_EV_SCROLL, id, hd, ts, y, vh, vel, (int32_t)ep, (int32_t)gen, seq, NULL, 0);
}
int am_ios_host_send_scroll(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t gen,
                            uint32_t seq, int64_t y, int32_t vh, int32_t vel, uint32_t ts) {
  const ShadowNode *n;
  int rc = bound_node_check(h, id, AM_EV_SCROLL, hd, ep, &n);
  if (rc != AM_OK) return rc;
  return am_ios_host_send_scroll_provenance(h, id, hd, ep, n->list.bind_incarnation, gen,
                                            n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq : n->scroll_jump_seq,
                                            seq, y, vh, vel, ts);
}
int am_ios_host_get_scroll_state(const AmIosHost *h, uint32_t id, uint64_t *incarnation, uint32_t *gen,
                                 uint32_t *jump_seq, int64_t *pending_y, bool *has_pending) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  const ShadowNode *n = node_find_c(&h->live, id);
  if (!n || (n->kind != AM_VIEW_LAZY_LIST && n->kind != AM_VIEW_SCROLL_VIEW)) return AM_ERR_INVALID;
  uint32_t slot = n->kind == AM_VIEW_LAZY_LIST ? pending_slot(h, n->list.list_id) : UINT32_MAX;
  const PendingScroll *p = slot != UINT32_MAX ? &h->pending_scrolls[slot] : NULL;
  if (incarnation) *incarnation = n->list.bind_incarnation;
  if (gen) *gen = n->kind == AM_VIEW_LAZY_LIST ? n->list.scroll_gen : 0U;
  if (jump_seq) *jump_seq = n->kind == AM_VIEW_LAZY_LIST ? n->list.jump_seq : n->scroll_jump_seq;
  if (pending_y) *pending_y = p ? p->logical_scroll_y_q4 : 0;
  if (has_pending) *has_pending = p != NULL;
  return AM_OK;
}

int am_ios_host_send_text_change(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t rev,
                                 const uint8_t *s, uint16_t sl, uint32_t ts) {
  const ShadowNode *n;
  int rc = bound_node_check(h, id, AM_EV_TEXT_CHANGE, hd, ep, &n);
  if (rc != AM_OK) return rc;
  /* Empty field may pass (NULL, 0); only NULL with nonzero length is malformed. */
  if (n->kind != AM_VIEW_TEXT_FIELD || (!s && sl) || (sl && !am_utf8_valid(s, sl)) ||
      !rev || (rev & 1U) || rev <= n->local_text_rev || rev <= n->committed_text_rev)
    return AM_IOS_ERR_STALE_EVENT;
  return send_event(h, AM_EV_TEXT_CHANGE, id, hd, ts, 0, am_u32_to_i32(rev), 0, am_u32_to_i32(ep), 0, 0, s, sl);
}
int am_ios_host_send_text_submit(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t rev,
                                 const uint8_t *s, uint16_t sl, uint32_t ts) {
  return am_ios_host_send_text_change(h, id, hd, ep, rev, s, sl, ts);
}
int am_ios_host_send_toggle(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, bool on, uint32_t ts) {
  const ShadowNode *n;
  int rc = bound_node_check(h, id, AM_EV_TOGGLE, hd, ep, &n);
  if (rc != AM_OK) return rc;
  return n->kind != AM_VIEW_TOGGLE ? AM_IOS_ERR_STALE_EVENT
                                   : send_event(h, AM_EV_TOGGLE, id, hd, ts, 0, on ? 1 : 0, 0, (int32_t)ep, 0, 0, NULL, 0);
}
int am_ios_host_send_dismiss_modal(AmIosHost *h, uint32_t ep, uint32_t depth, uint32_t ts) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  return (ep != h->committed_view_epoch || depth > h->live.present_count)
             ? AM_IOS_ERR_STALE_EVENT : send_event(h, AM_EV_NAV_POP, 0, 0, ts, 0, (int32_t)depth, 0, (int32_t)ep, 0, 0, NULL, 0);
}
int am_ios_host_send_pinch(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t scale_q8,
                           int32_t focal_x_q4, int32_t focal_y_q4, uint32_t phase, uint32_t ts) {
  return send_bound_event(h, AM_EV_PINCH, id, hd, ep, ts, (int64_t)scale_q8, focal_x_q4, focal_y_q4, am_u32_to_i32(phase));
}
int am_ios_host_send_pan(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t dx_q4,
                         int32_t dy_q4, int16_t vx_pt_s, int16_t vy_pt_s, uint32_t phase, uint32_t ts) {
  uint32_t vel = (phase == AM_GEST_PHASE_BEGIN || phase == AM_GEST_PHASE_CANCEL)
                     ? 0U : (((uint32_t)(uint16_t)vx_pt_s << 16) | (uint32_t)(uint16_t)vy_pt_s);
  return send_bound_event(h, AM_EV_PAN, id, hd, ep, ts, (int64_t)dx_q4, am_u32_to_i32(vel), dy_q4, am_u32_to_i32(phase));
}
int am_ios_host_send_double_tap(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep,
                                int32_t x_q4, int32_t y_q4, uint32_t ts) {
  return send_bound_event(h, AM_EV_DOUBLE_TAP, id, hd, ep, ts, (int64_t)x_q4, 0, y_q4, 0);
}
int am_ios_host_send_native_event(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t event_code,
                                  uint32_t arg1_u, int32_t arg2, const uint8_t *utf8, uint16_t len, uint32_t ts) {
  const ShadowNode *n;
  int rc = bound_node_check(h, id, AM_EV_NATIVE_EVENT, hd, ep, &n);
  if (rc != AM_OK) return rc;
  if (n->kind != AM_VIEW_NATIVE) return AM_IOS_ERR_STALE_EVENT;
  if ((!utf8 && len) || len > AM_NATIVE_EVENT_STR_MAX || am_bytes_have_nul(utf8, len) || !am_utf8_valid(utf8, len))
    return AM_ERR_INVALID;
  return send_event(h, AM_EV_NATIVE_EVENT, id, hd, ts, (int64_t)event_code, am_u32_to_i32(arg1_u),
                    arg2, am_u32_to_i32(ep), 0, 0, utf8, len);
}
int am_ios_host_send_effect_result(AmIosHost *h, uint32_t effect_id, int32_t status, uint32_t origin_code_epoch,
                                   const uint8_t *detail_utf8, uint16_t detail_len, uint32_t ts) {
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if ((!detail_utf8 && detail_len) || !am_utf8_valid(detail_utf8, detail_len)) return AM_ERR_INVALID;
  return send_event(h, AM_EV_EFFECT_RESULT, 0, 0, ts, 0, am_u32_to_i32(effect_id), status,
                    am_u32_to_i32(origin_code_epoch), 0, 0, detail_utf8, detail_len);
}

int am_ios_host_read_effects(AmIosHost *h, const uint8_t **b, uint32_t *n) {
  int rc = owner_status(h);
  return rc != AM_OK ? rc : (h->app ? am_app_read_effects(h->app, b, n) : AM_ERR_INVALID);
}
int am_ios_host_ack_effects(AmIosHost *h) {
  int rc = owner_status(h);
  return rc != AM_OK ? rc : (h->app ? am_app_ack_effects(h->app) : AM_ERR_INVALID);
}
AmApp *am_ios_host_app(AmIosHost *h) { return on_owner_thread(h) ? h->app : NULL; }
uint32_t am_ios_host_view_epoch(const AmIosHost *h) { return on_owner_thread(h) ? h->committed_view_epoch : 0; }
uint32_t am_ios_host_frame_seq(const AmIosHost *h) { return on_owner_thread(h) ? h->committed_frame_seq : 0; }
uint32_t am_ios_host_measure_env_gen(const AmIosHost *h) { return on_owner_thread(h) ? h->measure_env_gen : 0; }
uint32_t am_ios_host_root_id(const AmIosHost *h) { return on_owner_thread(h) ? h->live.root_id : 0; }
uint32_t am_ios_host_live_count(const AmIosHost *h) { return on_owner_thread(h) ? h->live.count : 0; }
