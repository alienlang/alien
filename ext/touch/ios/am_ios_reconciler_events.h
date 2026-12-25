/* am_ios_reconciler_events.h -- Thin iOS event/URI/deep-link/getter wrappers over `lib/touch/am_ios_leaf_s.aln`.
 * Internal implementation fragment included only by am_ios_reconciler.c. */

static int send_event(AmIosHost *h, uint8_t kind, uint32_t node, uint32_t handler, uint32_t ts,
                      int64_t a0, int32_t a1, int32_t a2, int32_t a3, int32_t a4, uint32_t aux,
                      const uint8_t *s, uint16_t sl) {
  if (sl && !s) return AM_ERR_INVALID;
  uint8_t small[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
  size_t cap = sizeof(small) + sl;
  uint8_t *b = sl ? (uint8_t *)ios_calloc(cap, 1) : small;
  if (!b) return AM_ERR_OOM;
  int64_t hdr[4] = {0, h->committed_view_epoch, h->committed_frame_seq, 1};
  int64_t rec[10] = {kind, node, handler, ts, a0, a1, a2, a3, a4, aux};
  int64_t w = am_ios_s_amev_write(b, (int64_t)cap, s, s ? sl : 0, hdr, rec);
  AmEvRec e = {.kind = kind, .target_node_id = node, .arg1 = a1, .arg3 = a3};
  int rc = w > 0 ? step_raw(h, b, (size_t)w, &e) : AM_ERR_INVALID;
  if (sl) ios_free(b);
  return rc;
}
static int bound_ev_check(AmIosHost *h, uint8_t ev, uint32_t id, uint32_t hd, uint32_t ep,
                          const uint8_t *s, uint16_t sl, int64_t xa, int64_t xb, int64_t ph, int64_t *m) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  m[0] = 0; m[1] = id; m[2] = ev; m[3] = hd; m[4] = ep; m[5] = h->committed_view_epoch; m[6] = h->live.ids.cap;
  m[7] = (ev <= AM_EV_KIND_MAX_UI && am_profile_event_admitted(h->profile, ev)) ? 1 : 0; m[8] = xa; m[9] = xb; m[10] = ph;
  return (int)am_ios_s_event_op(CU32P(h->live.nodes), CU32P(h->live.ids.entries), NULL, s, s ? sl : 0, m);
}
static int send_bound_event(AmIosHost *h, uint8_t ev, uint32_t id, uint32_t hd, uint32_t ep,
                            uint32_t ts, int64_t a0, int32_t a1, int32_t a2, int32_t a4) {
  int64_t m[11]; int rc = bound_ev_check(h, ev, id, hd, ep, NULL, 0, 0, 0, 0, m);
  return rc != AM_OK ? rc : send_event(h, ev, id, hd, ts, a0, a1, a2, am_u32_to_i32(ep), a4, 0, NULL, 0);
}
static int send_app_event(AmIosHost *h, uint8_t kind, int64_t a0, const uint8_t *s, uint16_t sl, uint32_t ts) {
  return send_event(h, kind, 0, 0, ts, a0, 0, 0, am_u32_to_i32(h->app ? h->app->committed_code_epoch : 0U), 0, 0, s, sl);
}

int am_ios_host_invalidate_measure_env(AmIosHost *h) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  h->measure_env_gen = h->measure_env_gen + 1U >= AM_ROLLOVER_LIMIT ? 1U : h->measure_env_gen + 1U; return AM_OK;
}
static int send_viewport_common(AmIosHost *h, IosViewportEnv env, int32_t scale, bool with_insets, bool request_reset, uint32_t ts) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t m[10] = {3, scale, with_insets, request_reset, h->display_scale_q4, h->w3_has_env,
                   h->committed_frame_seq, h->measure_env_gen, h->app != NULL, h->apply_in_progress};
  if ((rc = (int)am_ios_s_event_op(CU32P(&h->w3_env), NULL, U32P(&env), NULL, 0, m)) != AM_OK) return rc;
  h->measure_env_gen = (uint32_t)m[1];
  uint8_t b[AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE];
  int64_t hdr[4] = {m[0], h->committed_view_epoch, h->committed_frame_seq, with_insets ? 2 : 1};
  int64_t rec[20] = {AM_EV_VIEWPORT, 0, 0, ts, scale, env.w, env.h, env.st, env.sb, h->measure_env_gen,
                     AM_EV_INSETS, 0, 0, ts, 0, env.sl, env.sr, env.kb, 0, h->measure_env_gen};
  int64_t w = am_ios_s_amev_write(b, (int64_t)sizeof(b), NULL, 0, hdr, rec);
  if (w <= 0) return AM_ERR_INVALID;
  h->prev_scale_q4 = h->display_scale_q4; h->display_scale_q4 = scale;
  if (with_insets) { h->pend_w3_env = env; h->pending_w3_env = true; } else h->pending_scale_rollback = true;
  return am_ios_host_step_raw(h, b, (size_t)w);
}
int am_ios_host_send_viewport(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t sc) { return send_viewport_common(h, (IosViewportEnv){w, hh, st, sb, 0, 0, 0}, sc, false, false, 0); }
int am_ios_host_send_viewport_reset(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t sc) { return send_viewport_common(h, (IosViewportEnv){w, hh, st, sb, 0, 0, 0}, sc, false, true, 0); }
int am_ios_host_send_viewport_insets(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t sl, int32_t sr, int32_t kb, int32_t sc, bool rr, uint32_t ts) { return send_viewport_common(h, (IosViewportEnv){w, hh, st, sb, sl, sr, kb}, sc, true, rr, ts); }

bool am_ios_valid_image_uri(const uint8_t *u, size_t n) { return u && n <= 2048U && am_ios_s_valid_uri(u, (int64_t)n, 0) != 0; }
bool am_ios_valid_deep_link_route(const uint8_t *r, size_t n) { return r && n <= 2048U && am_ios_s_valid_uri(r, (int64_t)n, 1) != 0; }

int am_ios_host_send_tap(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t ts) { return send_bound_event(h, AM_EV_TAP, id, hd, ep, ts, 0, 0, 0, 0); }
int am_ios_host_send_long_press(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t ts) { return send_bound_event(h, AM_EV_LONG_PRESS, id, hd, ep, ts, 0, 0, 0, 0); }
int am_ios_host_send_swipe(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t dx, uint32_t dir, int32_t dy, uint32_t ms, uint32_t ts) { return send_bound_event(h, AM_EV_SWIPE, id, hd, ep, ts, dx, am_u32_to_i32(dir), dy, am_u32_to_i32(ms)); }
int am_ios_host_send_refresh(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int64_t pull, uint32_t ts) { return send_bound_event(h, AM_EV_REFRESH, id, hd, ep, ts, pull, 0, 0, 0); }
int am_ios_host_send_toggle(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, bool on, uint32_t ts) { return send_bound_event(h, AM_EV_TOGGLE, id, hd, ep, ts, 0, on ? 1 : 0, 0, 0); }
int am_ios_host_send_pinch(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t sc, int32_t fx, int32_t fy, uint32_t ph, uint32_t ts) { return send_bound_event(h, AM_EV_PINCH, id, hd, ep, ts, sc, fx, fy, am_u32_to_i32(ph)); }
int am_ios_host_send_double_tap(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t x, int32_t y, uint32_t ts) { return send_bound_event(h, AM_EV_DOUBLE_TAP, id, hd, ep, ts, x, 0, y, 0); }
int am_ios_host_send_gesture(AmIosHost *h, uint8_t ev, uint32_t id, uint32_t hd, uint32_t ep, const int32_t a[4],
                             uint32_t ts) {
  const uint32_t evs = 1U << AM_EV_TAP | 1U << AM_EV_LONG_PRESS | 1U << AM_EV_SWIPE | 1U << AM_EV_REFRESH |
                       1U << AM_EV_PINCH | 1U << AM_EV_PAN | 1U << AM_EV_DOUBLE_TAP;
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (!a || ev > AM_EV_KIND_MAX_UI || !((evs >> ev) & 1U)) return AM_ERR_INVALID;
  return send_bound_event(h, ev, id, hd, ep, ts, a[0], a[1], a[2], a[3]);
}
int am_ios_host_send_deep_link(AmIosHost *h, const uint8_t *r, uint16_t n, uint32_t ts) { int rc = owner_status(h); return rc != AM_OK ? rc : (am_ios_valid_deep_link_route(r, n) ? send_app_event(h, AM_EV_DEEP_LINK, 0, r, n, ts) : AM_ERR_INVALID); }
int am_ios_host_send_lifecycle(AmIosHost *h, uint32_t k, uint32_t ts) { int rc = owner_status(h); return rc != AM_OK ? rc : (k <= (uint32_t)AM_LIFECYCLE_THEME_DARK ? send_app_event(h, AM_EV_LIFECYCLE, k, NULL, 0, ts) : AM_ERR_INVALID); }
int am_ios_host_enqueue_deep_link(AmIosHost *h, const uint8_t *r, uint16_t n) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t m[4] = {h->dl_head, h->dl_count, h->app ? (int64_t)h->app->committed_code_epoch : -1,
                  (h->app && h->app->code[h->app->code_active].loaded) ? 1 : 0};
  rc = (int)am_ios_s_dl_op((uint8_t *)h->dl_fifo, (int64_t)sizeof(h->dl_fifo), r, r ? n : 0, m, 0);
  h->dl_head = (uint32_t)m[0]; h->dl_count = (uint32_t)m[1]; return rc;
}
int am_ios_host_drain_deep_link(AmIosHost *h, uint32_t ts) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t m[4] = {h->dl_head, h->dl_count, h->app ? (int64_t)h->app->committed_code_epoch : -1, 0};
  int64_t has = am_ios_s_dl_op((uint8_t *)h->dl_fifo, (int64_t)sizeof(h->dl_fifo), NULL, 0, m, 1);
  h->dl_head = (uint32_t)m[0]; h->dl_count = (uint32_t)m[1];
  if (has <= 0) return AM_OK;
  if ((rc = am_ios_host_send_deep_link(h, h->dl_fifo[m[2]].route, (uint16_t)m[3], ts)) == AM_OK) {
    m[0] = h->dl_head; m[1] = h->dl_count;
    (void)am_ios_s_dl_op((uint8_t *)h->dl_fifo, (int64_t)sizeof(h->dl_fifo), NULL, 0, m, 2);
    h->dl_head = (uint32_t)m[0]; h->dl_count = (uint32_t)m[1];
  }
  return rc;
}
uint32_t am_ios_host_pending_deep_links(const AmIosHost *h) { return on_owner_thread(h) ? h->dl_count : 0U; }

int am_ios_host_send_scroll_provenance(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint64_t inc,
                                       uint32_t gen, uint32_t jseq, uint32_t seq, int64_t y, int32_t vh, int32_t vel, uint32_t ts) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t m[15] = {1, id, hd, ep, h->committed_view_epoch, h->live.ids.cap, (int64_t)inc, gen, jseq, seq, y, vh, vel, h->app != NULL, h->apply_in_progress};
  if ((rc = (int)am_ios_s_event_op(CU32P(h->live.nodes), CU32P(h->live.ids.entries), NULL, NULL, 0, m)) != AM_OK) return rc;
  if (m[1] == AM_VIEW_LAZY_LIST) {
    PendingScroll *p = pending_get(h, (uint32_t)m[2]); if (!p) return AM_ERR_OOM;
    *p = (PendingScroll){(uint32_t)m[2], y, gen, seq, jseq};
  }
  h->live.nodes[m[0]].last_scroll_sample_seq = seq;
  return send_event(h, AM_EV_SCROLL, id, hd, ts, y, vh, vel, (int32_t)ep, (int32_t)gen, seq, NULL, 0);
}
int am_ios_host_send_scroll(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t gen, uint32_t seq, int64_t y, int32_t vh, int32_t vel, uint32_t ts) {
  int64_t m[11]; int rc = bound_ev_check(h, AM_EV_SCROLL, id, hd, ep, NULL, 0, 0, 0, 0, m);
  return rc != AM_OK ? rc : am_ios_host_send_scroll_provenance(h, id, hd, ep, (uint64_t)m[8], gen, (uint32_t)m[9], seq, y, vh, vel, ts);
}
int am_ios_host_get_scroll_state(const AmIosHost *h, uint32_t id, uint64_t *inc, uint32_t *gen, uint32_t *jseq, int64_t *py, bool *hp) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t m[4] = {2, id, h->live.ids.cap, h->pending_idx.cap};
  if ((rc = (int)am_ios_s_event_op(CU32P(h->live.nodes), CU32P(h->live.ids.entries), U32P(h->pending_idx.entries), NULL, 0, m)) != AM_OK) return rc;
  const PendingScroll *p = (m[3] >= 0 && (uint32_t)m[3] < h->pending_scroll_count) ? &h->pending_scrolls[m[3]] : NULL;
  if (inc) *inc = (uint64_t)m[0];
  if (gen) *gen = (uint32_t)m[1];
  if (jseq) *jseq = (uint32_t)m[2];
  if (py) *py = p ? p->logical_scroll_y_q4 : 0;
  if (hp) *hp = p != NULL;
  return AM_OK;
}
int am_ios_host_send_text_change(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t rev, const uint8_t *s, uint16_t sl, uint32_t ts) {
  int64_t m[11]; int rc = bound_ev_check(h, AM_EV_TEXT_CHANGE, id, hd, ep, s, sl, rev, (!s && sl) ? 1 : 0, 0, m);
  return rc != AM_OK ? rc : send_event(h, AM_EV_TEXT_CHANGE, id, hd, ts, 0, am_u32_to_i32(rev), 0, am_u32_to_i32(ep), 0, 0, s, sl);
}
int am_ios_host_send_text_submit(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t rev, const uint8_t *s, uint16_t sl, uint32_t ts) { return am_ios_host_send_text_change(h, id, hd, ep, rev, s, sl, ts); }
int am_ios_host_send_dismiss_modal(AmIosHost *h, uint32_t ep, uint32_t depth, uint32_t ts) { int rc = owner_status(h); return rc != AM_OK ? rc : ((ep != h->committed_view_epoch || depth > h->live.present_count) ? AM_IOS_ERR_STALE_EVENT : send_event(h, AM_EV_NAV_POP, 0, 0, ts, 0, (int32_t)depth, 0, (int32_t)ep, 0, 0, NULL, 0)); }
int am_ios_host_send_pan(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t dx, int32_t dy, int16_t vx, int16_t vy, uint32_t ph, uint32_t ts) {
  int64_t m[11]; int rc = bound_ev_check(h, AM_EV_PAN, id, hd, ep, NULL, 0, (uint16_t)vx, (uint16_t)vy, ph, m);
  return rc != AM_OK ? rc : send_event(h, AM_EV_PAN, id, hd, ts, dx, am_u32_to_i32((uint32_t)m[8]), dy, am_u32_to_i32(ep), am_u32_to_i32(ph), 0, NULL, 0);
}
int am_ios_host_send_native_event(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t code, uint32_t a1, int32_t a2, const uint8_t *s, uint16_t n, uint32_t ts) {
  int64_t m[11]; int rc = bound_ev_check(h, AM_EV_NATIVE_EVENT, id, hd, ep, s, n, 0, (!s && n) ? 1 : 0, 0, m);
  return rc != AM_OK ? rc : send_event(h, AM_EV_NATIVE_EVENT, id, hd, ts, code, am_u32_to_i32(a1), a2, am_u32_to_i32(ep), 0, 0, s, n);
}
int am_ios_host_send_effect_result(AmIosHost *h, uint32_t eid, int32_t st, uint32_t oep, const uint8_t *s, uint16_t n, uint32_t ts) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  if ((!s && n) || (n && !am_ios_s_utf8_ok(s, n, 0))) return AM_ERR_INVALID;
  return send_event(h, AM_EV_EFFECT_RESULT, 0, 0, ts, 0, am_u32_to_i32(eid), st, am_u32_to_i32(oep), 0, 0, s, n);
}

int am_ios_host_read_effects(AmIosHost *h, const uint8_t **b, uint32_t *n) { int rc = owner_status(h); return rc != AM_OK ? rc : (h->app ? am_app_read_effects(h->app, b, n) : AM_ERR_INVALID); }
int am_ios_host_ack_effects(AmIosHost *h) { int rc = owner_status(h); return rc != AM_OK ? rc : (h->app ? am_app_ack_effects(h->app) : AM_ERR_INVALID); }
AmApp *am_ios_host_app(AmIosHost *h) { return on_owner_thread(h) ? h->app : NULL; }
uint32_t am_ios_host_view_epoch(const AmIosHost *h) { return on_owner_thread(h) ? h->committed_view_epoch : 0; }
uint32_t am_ios_host_frame_seq(const AmIosHost *h) { return on_owner_thread(h) ? h->committed_frame_seq : 0; }
uint32_t am_ios_host_measure_env_gen(const AmIosHost *h) { return on_owner_thread(h) ? h->measure_env_gen : 0; }
uint32_t am_ios_host_root_id(const AmIosHost *h) { return on_owner_thread(h) ? h->live.roots.id : 0; }
uint32_t am_ios_host_live_count(const AmIosHost *h) { return on_owner_thread(h) ? h->live.count : 0; }
