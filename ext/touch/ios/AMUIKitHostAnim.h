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
  uint32_t dtUs = 8333U;
  if (isfinite(ts)) {
    if (_animLastTs > 0.0 && ts > _animLastTs) {
      double d = (ts - _animLastTs) * 1e6;
      if (d < 1000.0) d = 1000.0;
      if (d > 33333.0) d = 33333.0;
      dtUs = (uint32_t)d;
    }
    _animLastTs = ts;
  }
  AmAnimOut outs[AM_ANIM_MAX_SLOTS];
  uint32_t n = am_anim_tick(&_animEngine, dtUs, outs, AM_ANIM_MAX_SLOTS);
  if (n > 0U) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (uint32_t i = 0U; i < n; ++i) {
      uint8_t si = outs[i].slot_index;
      BOOL isHero = (si < AM_ANIM_MAX_SLOTS) && ((_animHeroMask & (1ULL << si)) != 0ULL);
      AmAnimHandle slotHandle = (si < AM_ANIM_MAX_SLOTS) ? _animSlotHandles[si] : AM_ANIM_INVALID_HANDLE;
      if (outs[i].settled && si < AM_ANIM_MAX_SLOTS) {
        _animSlotHandles[si] = AM_ANIM_INVALID_HANDLE;
        _animHeroMask &= ~(1ULL << si);
      }
      AMUIKitNode *node = node_map_get(&_nodes, outs[i].node_id);
      if (!node || !node.view) continue;
      UIView *v = node.view;
      switch (outs[i].prop_kind) {
        case AM_ANIM_PROP_OPACITY_Q8: {
          CGFloat a = (CGFloat)outs[i].value / 256.0;
          if (a < 0.0) a = 0.0;
          if (a > 1.0) a = 1.0;
          v.alpha = a;
          node.hasOpacityQ8 = NO;
          break;
        }
        case AM_ANIM_PROP_RADIUS_Q4: {
          CGFloat r = (CGFloat)outs[i].value / 16.0;
          v.layer.cornerRadius = (r < 0.0) ? 0.0 : r;
          node.hasRadiusQ4 = NO;
          break;
        }
        case AM_ANIM_PROP_SCALE_Q8: {
          int32_t sc = outs[i].value;
          node.scaleQ8 = (sc < 1) ? 1 : sc;
          v.transform = am_uikit_build_transform(node.translateXQ4, node.translateYQ4, node.rotateQ4, node.scaleQ8);
          break;
        }
        case AM_ANIM_PROP_TRANSLATE_X_Q4:
          node.translateXQ4 = outs[i].value;
          v.transform = am_uikit_build_transform(node.translateXQ4, node.translateYQ4, node.rotateQ4, node.scaleQ8);
          break;
        case AM_ANIM_PROP_TRANSLATE_Y_Q4:
          node.translateYQ4 = outs[i].value;
          v.transform = am_uikit_build_transform(node.translateXQ4, node.translateYQ4, node.rotateQ4, node.scaleQ8);
          break;
        case AM_ANIM_PROP_ROTATE_Q4:
          node.rotateQ4 = outs[i].value;
          v.transform = am_uikit_build_transform(node.translateXQ4, node.translateYQ4, node.rotateQ4, node.scaleQ8);
          break;
        case AM_ANIM_PROP_HERO_PROGRESS_Q8: {
          if (isHero) {
            AmHeroRect hr;
            /* Mid-flight: am_anim_hero_get_rect populates hr and returns true.
             * Settled tick: am_anim_tick already retired the slot, so fallback
             * evaluates the final clamped geometry via am_anim_hero_eval. */
            BOOL midFlight = am_anim_hero_get_rect(&_animEngine, slotHandle, &hr);
            if (!midFlight) {
              double p = (double)outs[i].value / 256.0;
              hr = am_anim_hero_eval(&_animHeroFrom[si], &_animHeroTo[si], p);
            }
            CGFloat hw = MAX(0.0, (CGFloat)hr.w);
            CGFloat hh = MAX(0.0, (CGFloat)hr.h);
            v.bounds = CGRectMake(0.0, 0.0, hw, hh);
            v.center = CGPointMake((CGFloat)hr.x + hw * 0.5, (CGFloat)hr.y + hh * 0.5);
            v.layer.cornerRadius = MAX(0.0, (CGFloat)hr.radius);
            v.alpha = MAX(0.0, MIN(1.0, (CGFloat)hr.opacity));
            node.hasRadiusQ4 = NO;
            node.hasOpacityQ8 = NO;
          }
          break;
        }
        default:
          break;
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
    _animSlotHandles[h.slot] = h;
    _animHeroMask &= ~(1ULL << h.slot);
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
    _animSlotHandles[h.slot] = h;
    _animHeroMask |= (1ULL << h.slot);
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
  if (am_anim_cancel(&_animEngine, handle) && handle.slot < AM_ANIM_MAX_SLOTS) {
    _animSlotHandles[handle.slot] = AM_ANIM_INVALID_HANDLE;
    _animHeroMask &= ~(1ULL << handle.slot);
  }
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
