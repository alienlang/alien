/* am_ios_reconciler_events.h -- iOS event, deep-link and getter ABI over `lib/touch/am_ios_leaf_s.aln`, which admits and
 * encodes every event. Internal implementation fragment included only by am_ios_reconciler.c. */

/* One event record. `ep` is the origin view epoch, or a code epoch for app events, which have no node or handler. */
static int send_event(AmIosHost *h, uint8_t ev, uint32_t id, uint32_t hd, uint32_t ep, uint32_t ts, int64_t a0, int64_t a1,
                      int64_t a2, int64_t a4, const uint8_t *s, uint16_t n) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t f[F_COUNT] = {[F_KIND] = ev, id, hd, ts, a0, a1, a2, ep, a4, [F_STR] = (int64_t)(uintptr_t)s, [F_STR_LEN] = n};
  return run_turn(h, IOS_EVENT, f);
}
static uint32_t code_epoch(const AmIosHost *h) { return on_owner_thread(h) ? am_app_committed_code_epoch(h->app) : 0U; }

int am_ios_host_invalidate_measure_env(AmIosHost *h) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  h->w[W_GEN] = h->w[W_GEN] + 1U >= AM_ROLLOVER_LIMIT ? 1U : h->w[W_GEN] + 1U; return AM_OK;
}
static int send_viewport_common(AmIosHost *h, const int32_t env[7], int32_t scale, bool with_insets, bool request_reset, uint32_t ts) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t f[F_COUNT] = {[F_KIND] = AM_EV_VIEWPORT, with_insets, request_reset, ts, scale};
  am_memcpy(&f[F_ENV], env, 7U * sizeof(*env));
  return run_turn(h, IOS_VIEWPORT, f);
}
int am_ios_host_send_viewport(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t sc) { return send_viewport_common(h, (const int32_t[7]){w, hh, st, sb}, sc, false, false, 0); }
int am_ios_host_send_viewport_reset(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t sc) { return send_viewport_common(h, (const int32_t[7]){w, hh, st, sb}, sc, false, true, 0); }
int am_ios_host_send_viewport_insets(AmIosHost *h, int32_t w, int32_t hh, int32_t st, int32_t sb, int32_t sl, int32_t sr, int32_t kb, int32_t sc, bool rr, uint32_t ts) { return send_viewport_common(h, (const int32_t[7]){w, hh, st, sb, sl, sr, kb}, sc, true, rr, ts); }

bool am_ios_valid_image_uri(const uint8_t *u, size_t n) { return u && n <= 2048U && am_ios_s_valid_uri(u, (int64_t)n, 0) != 0; }
bool am_ios_valid_deep_link_route(const uint8_t *r, size_t n) { return r && n <= 2048U && am_ios_s_valid_uri(r, (int64_t)n, 1) != 0; }

int am_ios_host_send_tap(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t ts) { return send_event(h, AM_EV_TAP, id, hd, ep, ts, 0, 0, 0, 0, NULL, 0); }
int am_ios_host_send_long_press(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t ts) { return send_event(h, AM_EV_LONG_PRESS, id, hd, ep, ts, 0, 0, 0, 0, NULL, 0); }
int am_ios_host_send_swipe(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t dx, uint32_t dir, int32_t dy, uint32_t ms, uint32_t ts) { return send_event(h, AM_EV_SWIPE, id, hd, ep, ts, dx, dir, dy, ms, NULL, 0); }
int am_ios_host_send_refresh(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int64_t pull, uint32_t ts) { return send_event(h, AM_EV_REFRESH, id, hd, ep, ts, pull, 0, 0, 0, NULL, 0); }
int am_ios_host_send_toggle(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, bool on, uint32_t ts) { return send_event(h, AM_EV_TOGGLE, id, hd, ep, ts, 0, on, 0, 0, NULL, 0); }
int am_ios_host_send_pinch(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t sc, int32_t fx, int32_t fy, uint32_t ph, uint32_t ts) { return send_event(h, AM_EV_PINCH, id, hd, ep, ts, sc, fx, fy, ph, NULL, 0); }
int am_ios_host_send_double_tap(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t x, int32_t y, uint32_t ts) { return send_event(h, AM_EV_DOUBLE_TAP, id, hd, ep, ts, x, 0, y, 0, NULL, 0); }
int am_ios_host_send_gesture(AmIosHost *h, uint8_t ev, uint32_t id, uint32_t hd, uint32_t ep, const int32_t a[4],
                             uint32_t ts) {
  const uint32_t evs = 1U << AM_EV_TAP | 1U << AM_EV_LONG_PRESS | 1U << AM_EV_SWIPE | 1U << AM_EV_REFRESH |
                       1U << AM_EV_PINCH | 1U << AM_EV_PAN | 1U << AM_EV_DOUBLE_TAP;
  int rc = owner_status(h);
  if (rc != AM_OK) return rc;
  if (!a || ev > AM_EV_KIND_MAX_UI || !((evs >> ev) & 1U)) return AM_ERR_INVALID;
  return send_event(h, ev, id, hd, ep, ts, a[0], a[1], a[2], a[3], NULL, 0);
}
int am_ios_host_send_deep_link(AmIosHost *h, const uint8_t *r, uint16_t n, uint32_t ts) { return send_event(h, AM_EV_DEEP_LINK, 0, 0, code_epoch(h), ts, 0, 0, 0, 0, r, n); }
int am_ios_host_send_lifecycle(AmIosHost *h, uint32_t k, uint32_t ts) { return send_event(h, AM_EV_LIFECYCLE, 0, 0, code_epoch(h), ts, k, 0, 0, 0, NULL, 0); }
/* Deep-link FIFO ops of am_ios_s_dl_op; m[2] and m[3] return the slot and route length of a peek. */
static int64_t deep_links(AmIosHost *h, const uint8_t *r, uint16_t n, int64_t mode, int64_t m[4]) {
  m[0] = h->w[W_DL_HEAD]; m[1] = h->w[W_DL_COUNT]; m[2] = am_app_committed_code_epoch(h->app); m[3] = h->app->code[h->app->code_active].loaded;
  int64_t rc = am_ios_s_dl_op(h->dl, (int64_t)sizeof(h->dl), r, r ? n : 0, m, mode);
  h->w[W_DL_HEAD] = (uint32_t)m[0]; h->w[W_DL_COUNT] = (uint32_t)m[1]; return rc;
}
int am_ios_host_enqueue_deep_link(AmIosHost *h, const uint8_t *r, uint16_t n) {
  int64_t m[4]; int rc = owner_status(h); return rc != AM_OK ? rc : (int)deep_links(h, r, n, 0, m);
}
int am_ios_host_drain_deep_link(AmIosHost *h, uint32_t ts) {
  int64_t m[4]; int rc = owner_status(h);
  if (rc != AM_OK || deep_links(h, NULL, 0, 1, m) <= 0) return rc;
  if ((rc = am_ios_host_send_deep_link(h, &h->dl[m[2] * (int64_t)IOS_DL_BYTES + 6], (uint16_t)m[3], ts)) == AM_OK) (void)deep_links(h, NULL, 0, 2, m);
  return rc;
}
uint32_t am_ios_host_pending_deep_links(const AmIosHost *h) { return on_owner_thread(h) ? h->w[W_DL_COUNT] : 0U; }

/* Without `known`, the leaf takes the bind incarnation and jump sequence from the node itself. */
static int send_scroll(AmIosHost *h, bool known, uint32_t id, uint32_t hd, uint32_t ep, uint64_t inc, uint32_t gen, uint32_t jseq,
                       uint32_t seq, int64_t y, int32_t vh, int32_t vel, uint32_t ts) {
  int rc = owner_status(h); if (rc != AM_OK) return rc;
  int64_t f[F_COUNT] = {[F_KIND] = AM_EV_SCROLL, id, hd, ts, y, vh, vel, ep, gen, seq, [F_INC] = (int64_t)inc, jseq, known};
  return run_turn(h, IOS_EVENT, f);
}
int am_ios_host_send_scroll_provenance(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint64_t inc,
                                       uint32_t gen, uint32_t jseq, uint32_t seq, int64_t y, int32_t vh, int32_t vel, uint32_t ts) { return send_scroll(h, true, id, hd, ep, inc, gen, jseq, seq, y, vh, vel, ts); }
int am_ios_host_send_scroll(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t gen, uint32_t seq, int64_t y, int32_t vh, int32_t vel, uint32_t ts) { return send_scroll(h, false, id, hd, ep, 0, gen, 0, seq, y, vh, vel, ts); }
int am_ios_host_get_scroll_state(const AmIosHost *h, uint32_t id, uint64_t *inc, uint32_t *gen, uint32_t *jseq, int64_t *py, bool *hp) {
  int64_t s[5]; int rc = owner_status(h); if (rc != AM_OK) return rc;
  if ((rc = (int)am_ios_s_scroll_state(h->w, id, s)) != AM_OK) return rc;
  if (inc) *inc = (uint64_t)s[0];
  if (gen) *gen = (uint32_t)s[1];
  if (jseq) *jseq = (uint32_t)s[2];
  if (py) *py = s[3];
  if (hp) *hp = s[4] != 0;
  return AM_OK;
}
int am_ios_host_send_text_change(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t rev, const uint8_t *s, uint16_t sl, uint32_t ts) { return send_event(h, AM_EV_TEXT_CHANGE, id, hd, ep, ts, 0, rev, 0, 0, s, sl); }
int am_ios_host_send_text_submit(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, uint32_t rev, const uint8_t *s, uint16_t sl, uint32_t ts) { return am_ios_host_send_text_change(h, id, hd, ep, rev, s, sl, ts); }
int am_ios_host_send_dismiss_modal(AmIosHost *h, uint32_t ep, uint32_t depth, uint32_t ts) { return send_event(h, AM_EV_NAV_POP, 0, 0, ep, ts, 0, depth, 0, 0, NULL, 0); }
int am_ios_host_send_pan(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t dx, int32_t dy, int16_t vx, int16_t vy, uint32_t ph, uint32_t ts) { return send_event(h, AM_EV_PAN, id, hd, ep, ts, dx, INT64_C(1) << 32 | (int64_t)(uint16_t)vx << 16 | (uint16_t)vy, dy, ph, NULL, 0); }
int am_ios_host_send_native_event(AmIosHost *h, uint32_t id, uint32_t hd, uint32_t ep, int32_t code, uint32_t a1, int32_t a2, const uint8_t *s, uint16_t n, uint32_t ts) { return send_event(h, AM_EV_NATIVE_EVENT, id, hd, ep, ts, code, a1, a2, 0, s, n); }
int am_ios_host_send_effect_result(AmIosHost *h, uint32_t eid, int32_t st, uint32_t oep, const uint8_t *s, uint16_t n, uint32_t ts) { return send_event(h, AM_EV_EFFECT_RESULT, 0, 0, oep, ts, 0, eid, st, 0, s, n); }

int am_ios_host_read_effects(AmIosHost *h, const uint8_t **b, uint32_t *n) { int rc = owner_status(h); return rc != AM_OK ? rc : am_app_read_effects(h->app, b, n); }
int am_ios_host_ack_effects(AmIosHost *h) { int rc = owner_status(h); return rc != AM_OK ? rc : am_app_ack_effects(h->app); }
AmApp *am_ios_host_app(AmIosHost *h) { return on_owner_thread(h) ? h->app : NULL; }
uint32_t am_ios_host_view_epoch(const AmIosHost *h) { return on_owner_thread(h) ? h->w[W_EPOCH] : 0; }
uint32_t am_ios_host_frame_seq(const AmIosHost *h) { return on_owner_thread(h) ? h->w[W_SEQ] : 0; }
uint32_t am_ios_host_measure_env_gen(const AmIosHost *h) { return on_owner_thread(h) ? h->w[W_GEN] : 0; }
uint32_t am_ios_host_root_id(const AmIosHost *h) { return on_owner_thread(h) ? h->w[W_ROOT] : 0; }
uint32_t am_ios_host_live_count(const AmIosHost *h) { return on_owner_thread(h) ? h->w[W_LIVE_COUNT] : 0; }
bool am_ios_host_is_bulk_update(const AmIosHost *h) { return on_owner_thread(h) && h->w[W_BULK] != 0; }
bool am_ios_host_is_full_reset(const AmIosHost *h) { return on_owner_thread(h) && h->w[W_FULL_RESET] != 0; }
