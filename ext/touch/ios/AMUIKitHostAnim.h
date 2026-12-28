/* AMUIKitHostAnim.h -- 120 Hz CADisplayLink physics, AMBS streaming, AmVarList & gesture primitives.
 * Internal implementation fragment included only by AMUIKitHost.m. */

/* Only a leaf-admitted start may index hero arrays or start the clock. */
static BOOL recordSlot(AMUIKitViewController *vc, AmAnimHandle h, int64_t op) {
  return am_uikit_s_anim_slot((uint16_t *)(void *)vc->_animSlotHandles, vc->_animSt,
                              (const uint16_t *)(const void *)&h, op) == 1;
}
- (void)ensureAnimDisplayLink {
  if (_animDisplayLink) return;
  AMUIKitCallbackProxy *proxy = [AMUIKitCallbackProxy new];
  proxy.controller = self;
  CADisplayLink *dl = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(onTick:)];
  if (@available(iOS 15.0, *))
    dl.preferredFrameRateRange = CAFrameRateRangeMake(60.0f, 120.0f, 120.0f);
  _animLastTs = 0.0;
  _animDisplayLink = dl;
  [dl addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)stopAnimDisplayLink {
  [_animDisplayLink invalidate];
  _animDisplayLink = nil;
  _animLastTs = 0.0;
}
- (void)onAnimDisplayLink:(CADisplayLink *)link {
  /* [1000, 33333] us, else 8333; a finite timestamp becomes _animLastTs. */
  uint32_t dtUs = (uint32_t)am_uikit_s_anim_dt_us(link.timestamp, &_animLastTs);
  AmAnimOut outs[AM_ANIM_MAX_SLOTS];
  uint32_t n = (uint32_t)am_anim_s_tick(&_animEngine, sizeof(_animEngine), dtUs, outs, sizeof(outs));
  if (n > 0U) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (uint32_t i = 0U; i < n; ++i) {
      AMUIKitNode *node = node_map_get(&_nodes, outs[i].node_id);
      /* Tick plan: retires settled slots (handle + hero bit), then 1 alpha / 2 corner radius in dv,
       * 3 transform field written straight into node->_ps (xf = {scale, tx, ty, rot}), 4 hero progress in dv with
       * _animSt[1] = the pre-settle slot handle. A nil / view-less node gets a scratch xf. */
      uint32_t xz[4] = {0U, 0U, 0U, 0U}, *xf = node.view ? node->_ps + AM_PROP_SCALE_Q8 : xz;
      double dv = 0.0;
      int64_t act = am_uikit_s_anim_out((const uint32_t *)(const void *)&outs[i], (uint16_t *)(void *)_animSlotHandles,
                                        _animSt, xf, &dv);
      if (!node || !node.view) continue;
      UIView *v = node.view;
      if (act == 1)
        v.alpha = dv;
      else if (act == 2)
        v.layer.cornerRadius = dv;
      else if (act == 3)
        v.transform = nodeTransform(node);
      else if (act == 4) {
        uint8_t si = outs[i].slot_index;
        AmAnimHandle slotHandle = {(uint16_t)_animSt[1], (uint16_t)(_animSt[1] >> 16)};
        AmHeroRect hr;
        /* Mid-flight: am_anim_s_hero_get_rect populates hr. Settled tick: am_anim_s_tick already retired the slot,
         * so am_anim_s_hero_eval evaluates the final clamped geometry at progress dv. */
        if (!am_anim_s_hero_get_rect(&_animEngine, sizeof(_animEngine), slotHandle, &hr, sizeof(hr)))
          am_anim_s_hero_eval(&_animHeroFrom[si], sizeof(hr), &_animHeroTo[si], sizeof(hr), dv, &hr, sizeof(hr));
        double g[6]; /* {bounds w, h, center x, y, radius, alpha}, MAX(0, .) clamped */
        (void)am_uikit_s_hero_geom((const float *)(const void *)&hr, g);
        v.bounds = CGRectMake(0.0, 0.0, g[0], g[1]);
        v.center = CGPointMake(g[2], g[3]);
        v.layer.cornerRadius = g[4];
        v.alpha = g[5];
      }
      (void)am_uikit_s_prop_state(node->_ps, 4, act, 0); /* after the writes: act 1 / 4 drop opacity, 2 / 4 radius */
    }
    [CATransaction commit];
  }
  if (am_anim_s_active_count(&_animEngine, sizeof(_animEngine)) == 0)
    [self stopAnimDisplayLink];
}
- (AmAnimHandle)startSpringForNodeId:(uint32_t)nodeId propKind:(uint8_t)propKind valueFormat:(uint8_t)valueFormat
                                from:(double)pos velocity:(double)vel to:(double)target
                           stiffness:(double)stiffness damping:(double)damping {
  assertMain(@"Alien physics animation");
  if (valueFormat != AM_ANIM_FMT_Q4 && valueFormat != AM_ANIM_FMT_Q8)
    return AM_ANIM_INVALID_HANDLE;
  if (_animEngine.next_gen == 0U) am_anim_s_init(&_animEngine, sizeof(_animEngine));
  AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
  AmAnimHandle h = am_anim_s_spring_start(&_animEngine, sizeof(_animEngine), nodeId, propKind, valueFormat, pos, vel, target,
                                        &cfg, sizeof(cfg));
  if (recordSlot(self, h, 1)) [self ensureAnimDisplayLink];
  return h;
}
- (AmAnimHandle)startHeroForNodeId:(uint32_t)nodeId from:(AmHeroRect)fromRect to:(AmHeroRect)toRect
                         stiffness:(double)stiffness damping:(double)damping {
  assertMain(@"Alien physics animation");
  if (_animEngine.next_gen == 0U) am_anim_s_init(&_animEngine, sizeof(_animEngine));
  AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_HERO_POS_EPS, AM_ANIM_HERO_VEL_EPS};
  AmAnimHandle h = am_anim_s_hero_start(&_animEngine, sizeof(_animEngine), nodeId, &fromRect, sizeof(fromRect), &toRect,
                                      sizeof(toRect), 0.0, 0.0, 1.0, &cfg, sizeof(cfg));
  if (recordSlot(self, h, 2)) {
    _animHeroFrom[h.slot] = fromRect;
    _animHeroTo[h.slot] = toRect;
    [self ensureAnimDisplayLink];
  }
  return h;
}
- (BOOL)retargetSpring:(AmAnimHandle)handle to:(double)newTarget {
  assertMain(@"Alien physics animation");
  return am_anim_s_spring_retarget(&_animEngine, sizeof(_animEngine), handle, newTarget) ? YES : NO;
}
- (void)cancelPhysicsAnimation:(AmAnimHandle)handle {
  assertMain(@"Alien physics animation");
  if (am_anim_s_cancel(&_animEngine, sizeof(_animEngine), handle)) /* slot < 64 -> {0xFFFF, 0}, hero bit cleared */
    (void)recordSlot(self, handle, 3);
  if (am_anim_s_active_count(&_animEngine, sizeof(_animEngine)) == 0)
    [self stopAnimDisplayLink];
}
- (uint32_t)activePhysicsAnimations {
  assertMain(@"Alien physics animation");
  return (uint32_t)am_anim_s_active_count(&_animEngine, sizeof(_animEngine));
}
- (int)applyAmbsChunk:(NSData *)chunk {
  assertMain(@"Alien applyAmbsChunk");
  /* NULL host: AM_ERR_INVALID; else off the owner thread: AM_ERR_THREAD; else an empty chunk: AM_ERR_INVALID. */
  return am_ios_host_apply_ambs_chunk(_alienHost, chunk.bytes, chunk.length, NULL);
}
- (int)varlistInitCount:(uint32_t)count defaultHeightQ4:(int32_t)defaultHeightQ4 {
  assertMain(@"Alien varlistInit");
  return am_ios_host_varlist_init(_alienHost, count, defaultHeightQ4);
}
- (int)varlistSetHeightAtIndex:(uint32_t)idx heightQ4:(int32_t)heightQ4 anchorIndex:(uint32_t)anchorIdx
                     scrollYQ4:(int64_t)oldScrollQ4 viewportHQ4:(int64_t)viewportHQ4
                      outDelta:(int64_t *)outDelta outScrollQ4:(int64_t *)outScrollQ4 {
  assertMain(@"Alien varlistSetHeight");
  return am_ios_host_varlist_set_height_anchored(_alienHost, idx, heightQ4, anchorIdx, oldScrollQ4, viewportHQ4,
                                                 outDelta, outScrollQ4);
}
- (int)varlistWindowForScrollYQ4:(int64_t)scrollYQ4 viewportHQ4:(int64_t)viewportHQ4
                        overscan:(uint32_t)overscan outWindow:(AmVarListWindow *)outWindow {
  assertMain(@"Alien varlistWindow");
  return am_ios_host_varlist_window(_alienHost, scrollYQ4, viewportHQ4, overscan, outWindow);
}
- (int)stickyHeaderForSections:(const AmPrimSection *)sections count:(size_t)count
                     scrollYQ4:(int64_t)scrollYQ4 outPinned:(AmPrimPinned *)outPinned {
  assertMain(@"Alien stickyHeader");
  return am_ios_host_sticky_header(sections, count, scrollYQ4, outPinned);
}
- (AmPrimGesture)pullStepState:(AmPrimGesture)state event:(AmPrimEvent)ev dragQ4:(int64_t)dragQ4 {
  return am_prim_pull_step(state, ev, dragQ4);
}
- (AmPrimGesture)sheetStepState:(AmPrimGesture)state event:(AmPrimEvent)ev yQ4:(int64_t)yQ4
                     velocityQ4:(int64_t)velQ4 viewportHQ4:(int64_t)vpHQ4 keyboardQ4:(int64_t)kbQ4
                         peekQ4:(int64_t)peekQ4 topQ4:(int64_t)topQ4 dismiss:(BOOL)dismiss {
  return am_prim_sheet_step(state, ev, yQ4, velQ4, vpHQ4, kbQ4, peekQ4, topQ4, dismiss ? true : false);
}
- (AmPrimGesture)swipeStepState:(AmPrimGesture)state event:(AmPrimEvent)ev travelQ4:(int64_t)travelQ4
                     rowWidthQ4:(int64_t)rowWidthQ4 actionWidthQ4:(int64_t)actionWidthQ4 {
  return am_prim_swipe_step(state, ev, travelQ4, rowWidthQ4, actionWidthQ4);
}
