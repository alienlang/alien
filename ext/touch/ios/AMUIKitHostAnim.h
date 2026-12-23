/* AMUIKitHostAnim.h -- 120 Hz CADisplayLink physics, AMBS streaming, AmVarList & gesture primitives.
 * Internal implementation fragment included only by AMUIKitHost.m. */

- (void)ensureAnimDisplayLink {
  if (_animDisplayLink != nil) return;
  AMUIKitDisplayLinkProxy *proxy = [[AMUIKitDisplayLinkProxy alloc] init];
  proxy.target = self;
  CADisplayLink *dl = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(onTick:)];
  if (@available(iOS 15.0, *)) {
    dl.preferredFrameRateRange = CAFrameRateRangeMake(60.0f, 120.0f, 120.0f);
  }
  _animLastTs = 0.0;
  _animDisplayLink = dl;
  [dl addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)stopAnimDisplayLink {
  if (_animDisplayLink != nil) {
    [_animDisplayLink invalidate];
    _animDisplayLink = nil;
    _animLastTs = 0.0;
  }
}
- (void)onAnimDisplayLink:(CADisplayLink *)link {
  CFTimeInterval ts = link.timestamp;
  uint32_t dtUs = (uint32_t)am_uikit_s_anim_dt_us(ts, _animLastTs); /* [1000, 33333] us, else 8333 */
  if (isfinite(ts)) _animLastTs = ts;
  AmAnimOut outs[AM_ANIM_MAX_SLOTS];
  uint32_t n = am_anim_tick(&_animEngine, dtUs, outs, AM_ANIM_MAX_SLOTS);
  if (n > 0U) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (uint32_t i = 0U; i < n; ++i) {
      AMUIKitNode *node = node_map_get(&_nodes, outs[i].node_id);
      /* Typed Alien-S tick plan: retires settled slots (handle + hero bit), then 1 alpha / 2 corner radius in dv,
       * 3 transform field written straight into node->_ps (xf = {scale, tx, ty, rot}), 4 hero progress in dv with
       * _animSt[1] = the pre-settle slot handle. A nil / view-less node gets a scratch xf. */
      uint32_t xz[4] = {0U, 0U, 0U, 0U}, *xf = node.view ? node->_ps + AM_PROP_SCALE_Q8 : xz;
      double dv = 0.0;
      int64_t act = am_uikit_s_anim_out((const uint32_t *)(const void *)&outs[i], (uint16_t *)(void *)_animSlotHandles,
                                        _animSt, xf, &dv);
      if (!node || !node.view) continue;
      UIView *v = node.view;
      if (act == 1) {
        v.alpha = dv;
        (void)am_uikit_s_prop_state(node->_ps, 2, AM_PROP_OPACITY_Q8, 0);
      } else if (act == 2) {
        v.layer.cornerRadius = dv;
        (void)am_uikit_s_prop_state(node->_ps, 2, AM_PROP_RADIUS_Q4, 0);
      } else if (act == 3) {
        v.transform = am_uikit_build_transform((int32_t)xf[1], (int32_t)xf[2], (int32_t)xf[3], (int32_t)xf[0]);
      } else if (act == 4) {
        uint8_t si = outs[i].slot_index;
        AmAnimHandle slotHandle = {(uint16_t)_animSt[1], (uint16_t)(_animSt[1] >> 16)};
        AmHeroRect hr;
        /* Mid-flight: am_anim_hero_get_rect populates hr. Settled tick: am_anim_tick already retired the slot,
         * so am_anim_hero_eval evaluates the final clamped geometry at progress dv. */
        if (!am_anim_hero_get_rect(&_animEngine, slotHandle, &hr))
          hr = am_anim_hero_eval(&_animHeroFrom[si], &_animHeroTo[si], dv);
        double g[6]; /* Typed Alien-S: {bounds w, h, center x, y, radius, alpha}, MAX(0, .) clamped */
        (void)am_uikit_s_hero_geom((const float *)(const void *)&hr, g);
        v.bounds = CGRectMake(0.0, 0.0, g[0], g[1]);
        v.center = CGPointMake(g[2], g[3]);
        v.layer.cornerRadius = g[4];
        v.alpha = g[5];
        (void)am_uikit_s_prop_state(node->_ps, 2, AM_PROP_OPACITY_Q8, 0);
        (void)am_uikit_s_prop_state(node->_ps, 2, AM_PROP_RADIUS_Q4, 0);
      }
    }
    [CATransaction commit];
  }
  if (am_anim_active_count(&_animEngine) == 0U) {
    [self stopAnimDisplayLink];
  }
}
- (AmAnimHandle)startSpringForNodeId:(uint32_t)nodeId
                            propKind:(uint8_t)propKind
                         valueFormat:(uint8_t)valueFormat
                                from:(double)pos
                            velocity:(double)vel
                                  to:(double)target
                           stiffness:(double)stiffness
                             damping:(double)damping {
  NSCAssert([NSThread isMainThread], @"Alien physics animation off main thread");
  if (valueFormat != AM_ANIM_FMT_Q4 && valueFormat != AM_ANIM_FMT_Q8) {
    return AM_ANIM_INVALID_HANDLE;
  }
  if (_animEngine.next_gen == 0U) am_anim_init(&_animEngine);
  AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS};
  AmAnimHandle h = am_anim_spring_start(&_animEngine, nodeId, propKind, valueFormat, pos, vel, target, cfg);
  if (am_anim_handle_valid(h)) {
    (void)am_uikit_s_anim_slot((uint16_t *)(void *)_animSlotHandles, _animSt, (const uint16_t *)(const void *)&h, 1);
    [self ensureAnimDisplayLink];
  }
  return h;
}
- (AmAnimHandle)startHeroForNodeId:(uint32_t)nodeId
                              from:(AmHeroRect)fromRect
                                to:(AmHeroRect)toRect
                         stiffness:(double)stiffness
                           damping:(double)damping {
  NSCAssert([NSThread isMainThread], @"Alien physics animation off main thread");
  if (_animEngine.next_gen == 0U) am_anim_init(&_animEngine);
  AmSpringConfig cfg = {stiffness, damping, 1.0, AM_ANIM_HERO_POS_EPS, AM_ANIM_HERO_VEL_EPS};
  AmAnimHandle h = am_anim_hero_start(&_animEngine, nodeId, fromRect, toRect, 0.0, 0.0, 1.0, cfg);
  if (am_anim_handle_valid(h)) {
    (void)am_uikit_s_anim_slot((uint16_t *)(void *)_animSlotHandles, _animSt, (const uint16_t *)(const void *)&h, 2);
    _animHeroFrom[h.slot] = fromRect;
    _animHeroTo[h.slot] = toRect;
    [self ensureAnimDisplayLink];
  }
  return h;
}
- (BOOL)retargetSpring:(AmAnimHandle)handle to:(double)newTarget {
  NSCAssert([NSThread isMainThread], @"Alien physics animation off main thread");
  return am_anim_spring_retarget(&_animEngine, handle, newTarget) ? YES : NO;
}
- (void)cancelPhysicsAnimation:(AmAnimHandle)handle {
  NSCAssert([NSThread isMainThread], @"Alien physics animation off main thread");
  if (am_anim_cancel(&_animEngine, handle)) /* Typed Alien-S: slot < 64 -> {0xFFFF, 0}, hero bit cleared */
    (void)am_uikit_s_anim_slot((uint16_t *)(void *)_animSlotHandles, _animSt,
                               (const uint16_t *)(const void *)&handle, 3);
  if (am_anim_active_count(&_animEngine) == 0U) {
    [self stopAnimDisplayLink];
  }
}
- (uint32_t)activePhysicsAnimations {
  NSCAssert([NSThread isMainThread], @"Alien physics animation off main thread");
  return am_anim_active_count(&_animEngine);
}
- (int)applyAmbsChunk:(NSData *)chunk {
  NSCAssert([NSThread isMainThread], @"Alien applyAmbsChunk off main thread");
  if (!_alienHost || !chunk || chunk.length == 0U)
    return AM_ERR_INVALID;
  bool needReset = false;
  return am_ios_host_apply_ambs_chunk(_alienHost, (const uint8_t *)chunk.bytes,
                                      (size_t)chunk.length, &needReset);
}
- (int)varlistInitCount:(uint32_t)count defaultHeightQ4:(int32_t)defaultHeightQ4 {
  NSCAssert([NSThread isMainThread], @"Alien varlistInit off main thread");
  return _alienHost ? am_ios_host_varlist_init(_alienHost, count, defaultHeightQ4) : AM_ERR_INVALID;
}
- (int)varlistSetHeightAtIndex:(uint32_t)idx heightQ4:(int32_t)heightQ4
                   anchorIndex:(uint32_t)anchorIdx scrollYQ4:(int64_t)oldScrollQ4
                   viewportHQ4:(int64_t)viewportHQ4
                      outDelta:(int64_t *)outDelta
                   outScrollQ4:(int64_t *)outScrollQ4 {
  NSCAssert([NSThread isMainThread], @"Alien varlistSetHeight off main thread");
  return _alienHost ? am_ios_host_varlist_set_height_anchored(
                          _alienHost, idx, heightQ4, anchorIdx, oldScrollQ4, viewportHQ4,
                          outDelta, outScrollQ4)
                    : AM_ERR_INVALID;
}
- (int)varlistWindowForScrollYQ4:(int64_t)scrollYQ4 viewportHQ4:(int64_t)viewportHQ4
                        overscan:(uint32_t)overscan outWindow:(AmVarListWindow *)outWindow {
  NSCAssert([NSThread isMainThread], @"Alien varlistWindow off main thread");
  return _alienHost ? am_ios_host_varlist_window(_alienHost, scrollYQ4, viewportHQ4, overscan, outWindow)
                    : AM_ERR_INVALID;
}
- (int)stickyHeaderForSections:(const AmPrimSection *)sections count:(size_t)count
                     scrollYQ4:(int64_t)scrollYQ4 outPinned:(AmPrimPinned *)outPinned {
  NSCAssert([NSThread isMainThread], @"Alien stickyHeader off main thread");
  return am_ios_host_sticky_header(sections, count, scrollYQ4, outPinned);
}
- (AmPrimGesture)pullStepState:(AmPrimGesture)state event:(AmPrimEvent)ev dragQ4:(int64_t)dragQ4 {
  return am_prim_pull_step(state, ev, dragQ4);
}
- (AmPrimGesture)sheetStepState:(AmPrimGesture)state event:(AmPrimEvent)ev yQ4:(int64_t)yQ4
                     velocityQ4:(int64_t)velQ4 viewportHQ4:(int64_t)vpHQ4
                     keyboardQ4:(int64_t)kbQ4 peekQ4:(int64_t)peekQ4
                          topQ4:(int64_t)topQ4 dismiss:(BOOL)dismiss {
  return am_prim_sheet_step(state, ev, yQ4, velQ4, vpHQ4, kbQ4, peekQ4, topQ4, dismiss ? true : false);
}
- (AmPrimGesture)swipeStepState:(AmPrimGesture)state event:(AmPrimEvent)ev travelQ4:(int64_t)travelQ4
                     rowWidthQ4:(int64_t)rowWidthQ4 actionWidthQ4:(int64_t)actionWidthQ4 {
  return am_prim_swipe_step(state, ev, travelQ4, rowWidthQ4, actionWidthQ4);
}
