/* AMUIKitHostChrome.h -- SF Symbols, image cache, semantic chrome & frame helpers.
 * Internal implementation fragment included only by AMUIKitHost.m. */

/* AMUIKitNode.chromeBits layout produced by the Typed Alien-S am_uikit_s_chrome_bits leaf. */
enum { AMC_ID_MASK = 0xFF, AMC_OWNS_BG = 0x100, AMC_OWNS_BORDER = 0x200, AMC_TINTED = 0x400,
       AMC_NO_CLIP = 0x800, AMC_TAP_POP = 0x1000 };
enum { AMC_ROOT = 1, AMC_NAV, AMC_TABBAR, AMC_GLASS_PILL, AMC_TAB_ACTIVE, AMC_CHIP, AMC_CHIP_ACTIVE,
       AMC_ACTION_BTN, AMC_FAB, AMC_CARD, AMC_HEART_BURST };
#define CHROME_ID(n) ((n).chromeBits & AMC_ID_MASK)
_Static_assert(AMC_NAV == 2 && AMC_TABBAR == 3, "am_uikit_s_chrome_frame role ids");

static void applyFont(AMUIKitViewController *vc, AMUIKitNode *n) {
  UIFont *f = nil;
  if (vc.measureAttrCache) {
    uint64_t k = ((uint64_t)(uint16_t)n.fontWeight << 32) | (uint32_t)n.fontSize;
    NSDictionary<NSAttributedStringKey, id> *attrs = [vc.measureAttrCache objectForKey:@(k)];
    if (!attrs) {
      CGFloat size = [[UIFontMetrics defaultMetrics] scaledValueForValue:pt(n.fontSize)];
      f = [UIFont systemFontOfSize:size weight:weight(n.fontWeight)];
      if (f) [vc.measureAttrCache setObject:@{NSFontAttributeName : f} forKey:@(k)];
    } else {
      f = attrs[NSFontAttributeName];
    }
  }
  if (!f) {
    CGFloat size = [[UIFontMetrics defaultMetrics] scaledValueForValue:pt(n.fontSize)];
    f = [UIFont systemFontOfSize:size weight:weight(n.fontWeight)];
  }
  if (n.kind == AM_VIEW_TEXT) {
    UILabel *lbl = (UILabel *)n.view;
    if (lbl.font != f) lbl.font = f;
  } else if (n.kind == AM_VIEW_BUTTON) {
    UILabel *tl = ((UIButton *)n.view).titleLabel;
    if (tl.font != f) tl.font = f;
  } else if (n.kind == AM_VIEW_TEXT_FIELD) {
    UITextField *tf = (UITextField *)n.view;
    if (tf.font != f) tf.font = f;
  }
}

static NSString *sfSymbolForIcon(NSString *name) {
  static NSDictionary<NSString *, NSString *> *map = nil;
  if (!map) {
    map = @{
      @"heart": @"heart",
      @"heart.fill": @"heart.fill",
      @"comment": @"bubble.right",
      @"share": @"square.and.arrow.up",
      @"send": @"paperplane",
      @"bookmark": @"bookmark",
      @"bookmark.fill": @"bookmark.fill",
      @"more": @"ellipsis",
      @"home": @"house",
      @"home.fill": @"house.fill",
      @"feed": @"photo.stack.fill",
      @"worlds": @"globe.americas",
      @"worlds.fill": @"globe.americas.fill",
      @"albums": @"square.grid.2x2",
      @"albums.fill": @"square.grid.2x2.fill",
      @"studio": @"slider.horizontal.3",
      @"search": @"magnifyingglass",
      @"add": @"plus.circle",
      @"bell": @"bell",
      @"camera": @"camera",
      @"verified": @"checkmark.seal.fill",
      @"sparkles": @"sparkles",
      @"pin": @"mappin.and.ellipse",
      @"refresh": @"arrow.clockwise",
      @"sun": @"sun.max.fill",
      @"moon": @"moon.stars.fill",
      @"expand": @"arrow.up.left.and.arrow.down.right",
    };
  }
  return map[name] ?: name;
}

static NSCache<NSString *, UIImage *> *photoAssetCache(void) {
  static NSCache<NSString *, UIImage *> *cache = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    cache = [NSCache new];
    cache.countLimit = 256;
    cache.totalCostLimit = 64 * 1024 * 1024;
  });
  return cache;
}

static NSOperationQueue *photoDecodeQueue(void) {
  static NSOperationQueue *q = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    q = [NSOperationQueue new];
    q.name = @"com.alien.touch.photo_decode";
    q.qualityOfService = NSQualityOfServiceUserInitiated;
    q.maxConcurrentOperationCount = 4;
  });
  return q;
}

/* photoAssetCache() insert costed by the Typed Alien-S decoded-bitmap size (w * h * scale^2 * 4 B, >= 1). */
static void cachePhoto(UIImage *img, NSString *key) {
  int64_t cost = am_uikit_s_img_cost(img.size.width, img.size.height, img.scale);
  [photoAssetCache() setObject:img forKey:key cost:(NSUInteger)cost];
}

/* iOS 15+ pre-decoded display bitmap off the main thread (falls back to the raw image). */
static UIImage *preparedForDisplay(UIImage *raw) {
  if (@available(iOS 15.0, *)) {
    UIImage *prep = [raw imageByPreparingForDisplay];
    if (prep) return prep;
  }
  return raw;
}

static dispatch_queue_t photoPrefetchQueue(void) {
  static dispatch_queue_t q = nil;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    dispatch_queue_attr_t attr = dispatch_queue_attr_make_with_qos_class(
        DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0);
    q = dispatch_queue_create("com.alien.touch.photo_prefetch", attr);
  });
  return q;
}

/* Pre-decode upcoming bundled photo_NNN assets off the main thread on image transitions/cache misses
 * so 120 Hz LazyList scroll turns hit warm decoded bitmaps in photoAssetCache(). Coalesces repeated
 * calls for the same base index and remembers only missing bundle keys so evicted valid photos can
 * always be re-prefetched cleanly. */
static void prefetchBundledPhotoSiblings(NSString *assetId) {
  if (assetId.length < 7 || assetId.length > 15 || ![assetId hasPrefix:@"photo_"]) return; /* O(1), 0 alloc */
  NSData *ad = [assetId dataUsingEncoding:NSUTF8StringEncoding];
  int64_t pk = am_uikit_s_photo_key(ad.bytes, (int64_t)ad.length); /* photo_<1..9 digits> */
  if (pk < 0) return;
  NSInteger baseIdx = (NSInteger)(pk & 0xFFFFFFFF);
  static NSInteger lastPrefetchedBase = -1;
  if (baseIdx == lastPrefetchedBase) return;
  lastPrefetchedBase = baseIdx;
  BOOL zeroPadded = ((pk >> 40) & 1) != 0;
  NSUInteger digits = (NSUInteger)((pk >> 32) & 0xFF);
  NSCache<NSString *, UIImage *> *cache = photoAssetCache();
  static NSMutableSet<NSString *> *missingKeys = nil;
  dispatch_async(photoPrefetchQueue(), ^{
    if (!missingKeys) missingKeys = [NSMutableSet setWithCapacity:16];
    for (NSInteger off = 1; off <= 3; ++off) {
      NSInteger nxt = baseIdx + off;
      NSString *key = zeroPadded
          ? [NSString stringWithFormat:@"photo_%0*ld", (int)digits, (long)nxt]
          : [NSString stringWithFormat:@"photo_%ld", (long)nxt];
      if ([cache objectForKey:key] || [missingKeys containsObject:key]) continue;
      NSString *bp = [[NSBundle mainBundle] pathForResource:key ofType:@"jpg"];
      if (!bp) bp = [[NSBundle mainBundle] pathForResource:key ofType:@"png"];
      if (!bp) {
        if (missingKeys.count < 256) [missingKeys addObject:key];
        continue;
      }
      UIImage *raw = [UIImage imageWithContentsOfFile:bp];
      if (!raw) {
        if (missingKeys.count < 256) [missingKeys addObject:key];
        continue;
      }
      cachePhoto(preparedForDisplay(raw), key);
    }
  });
}

static UIColor *activeTintedChromeColorForNode(AMUIKitNode *n) {
  for (AMUIKitNode *cur = n; cur != nil; cur = cur.parent) {
    if (CHROME_ID(cur) == AMC_TAB_ACTIVE)
      return UIColor.systemBlueColor;
    if (CHROME_ID(cur) == AMC_CHIP_ACTIVE)
      return UIColor.whiteColor;
  }
  return nil;
}

static void tintIOSDescendants(AMUIKitViewController *vc, UIView *v, UIColor *c, BOOL setTextColor);
static void restoreIOSDescendantColors(AMUIKitViewController *vc, UIView *v);

static void applyTintedChromeColor(AMUIKitViewController *vc, AMUIKitNode *n, UIColor *c) {
  if (n.kind == AM_VIEW_BUTTON) {
    [(UIButton *)n.view setTitleColor:c forState:UIControlStateNormal];
    return;
  }
  if (n.kind == AM_VIEW_TEXT) {
    ((UILabel *)n.view).textColor = c;
    return;
  }
  if (n.kind == AM_VIEW_IMAGE) {
    if (n.isIcon) {
      n.view.tintColor = c;
    }
    return;
  }
  tintIOSDescendants(vc, n.view, c, YES);
}

static void syncChromeLayout(AMUIKitViewController *vc, AMUIKitNode *n) {
  if (!n.chromeTinted) {
    if (CHROME_ID(n) == AMC_TAB_ACTIVE) {
      applyTintedChromeColor(vc, n, UIColor.systemBlueColor);
      n.chromeTinted = YES;
    } else if (CHROME_ID(n) == AMC_CHIP_ACTIVE) {
      applyTintedChromeColor(vc, n, UIColor.whiteColor);
      n.chromeTinted = YES;
    }
  }
  if (!n.blurView)
    return;
  CGRect b = n.view.bounds;
  UIEdgeInsets sa = vc.viewIfLoaded ? vc.view.safeAreaInsets : UIEdgeInsetsZero;
  /* Typed Alien-S: nav grows under the safe top; tabbar is an iOS 26 Liquid Glass floating capsule when tall
   * enough (3, io[4] = radius), else full safe-bottom chrome. */
  double io[6] = {b.origin.x, b.origin.y, b.size.width, b.size.height, sa.top, sa.bottom};
  if (am_uikit_s_chrome_frame(CHROME_ID(n), io) == 3) {
    n.blurView.layer.cornerRadius = io[4];
    if (@available(iOS 13.0, *))
      n.blurView.layer.cornerCurve = kCACornerCurveContinuous;
    n.blurView.clipsToBounds = YES;
    n.blurView.layer.borderWidth = 0.5;
    n.blurView.layer.borderColor = [[UIColor separatorColor] colorWithAlphaComponent:0.35].CGColor;
  }
  n.blurView.frame = CGRectMake(io[0], io[1], io[2], io[3]);
  if (CHROME_ID(n) == AMC_GLASS_PILL) {
    n.blurView.layer.cornerRadius = n.view.layer.cornerRadius;
    n.blurView.clipsToBounds = YES;
  }
}


static void tintIOSDescendants(AMUIKitViewController *vc, UIView *v, UIColor *c, BOOL setTextColor) {
  for (UIView *sub in v.subviews) {
    AMUIKitNode *cn = nodeForView(vc, sub);
    if (cn && (cn.chromeBits & AMC_TINTED)) {
      continue;
    }
    if ([sub isKindOfClass:[UIButton class]]) {
      if (setTextColor) {
        [(UIButton *)sub setTitleColor:c forState:UIControlStateNormal];
      }
      continue;
    }
    if ([sub isKindOfClass:[UIImageView class]] && (!cn || cn.isIcon)) {
      sub.tintColor = c;
    } else if (setTextColor && [sub isKindOfClass:[UILabel class]]) {
      ((UILabel *)sub).textColor = c;
    }
    tintIOSDescendants(vc, sub, c, setTextColor);
  }
}

static void restoreIOSDescendantColors(AMUIKitViewController *vc, UIView *v) {
  for (UIView *sub in v.subviews) {
    AMUIKitNode *cn = nodeForView(vc, sub);
    if (cn && (cn.chromeBits & AMC_TINTED)) {
      continue;
    }
    if (cn) {
      if (cn.kind == AM_VIEW_IMAGE) {
        ((UIImageView *)sub).tintColor = cn.isIcon ? (cn.hasFgColor ? cn.fgColor : UIColor.labelColor) : nil;
      } else if (cn.kind == AM_VIEW_TEXT) {
        ((UILabel *)sub).textColor = cn.hasFgColor ? cn.fgColor : UIColor.labelColor;
      } else if (cn.kind == AM_VIEW_BUTTON) {
        [(UIButton *)sub setTitleColor:(cn.hasFgColor ? cn.fgColor : UIColor.labelColor)
                              forState:UIControlStateNormal];
        continue;
      }
    }
    restoreIOSDescendantColors(vc, sub);
  }
}

static void updateChromeCardAppearance(AMUIKitNode *n, BOOL dark) {
  UIView *v = n.view;
  if (@available(iOS 13.0, *))
    v.layer.cornerCurve = kCACornerCurveContinuous;
  if (dark) {
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.10].CGColor;
    v.layer.shadowOpacity = 0.0f;
  } else {
    v.layer.borderWidth = 0.0;
    v.layer.shadowColor = UIColor.blackColor.CGColor;
    v.layer.shadowOpacity = 0.06f;
    v.layer.shadowRadius = 10.0;
    v.layer.shadowOffset = CGSizeMake(0, 3);
  }
}

static void applyChromeRootTheme(AMUIKitViewController *vc, AMUIKitNode *n, BOOL dark) {
  UIUserInterfaceStyle st = dark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
  BOOL styleChanged = (vc.overrideUserInterfaceStyle != st);
  UIColor *canvas = dark ? UIColor.blackColor : UIColor.systemGroupedBackgroundColor;
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  if (styleChanged) {
    vc.themeSwitching = YES;
    vc.overrideUserInterfaceStyle = st;
    __weak AMUIKitViewController *wvc = vc;
    dispatch_async(dispatch_get_main_queue(), ^{
      AMUIKitViewController *svc = wvc;
      if (svc) {
        svc.themeSwitching = NO;
        [svc setNeedsStatusBarAppearanceUpdate];
      }
    });
  }
  vc.view.backgroundColor = canvas;
  n.view.backgroundColor = canvas;
  if (styleChanged) {
    AMUIKitNode *other;
    for (uint32_t i = 0; (other = node_map_next(&vc->_nodes, &i));) {
      if (other != n && CHROME_ID(other) == AMC_CARD) {
        updateChromeCardAppearance(other, dark);
      }
    }
  }
  [CATransaction commit];
}

static void restoreTintedChromeSubtree(AMUIKitViewController *vc, AMUIKitNode *n) {
  UIView *v = n.view;
  if (n.kind == AM_VIEW_BUTTON) {
    [(UIButton *)v setTitleColor:(n.hasFgColor ? n.fgColor : UIColor.labelColor)
                        forState:UIControlStateNormal];
  } else if (n.kind == AM_VIEW_TEXT) {
    ((UILabel *)v).textColor = n.hasFgColor ? n.fgColor : UIColor.labelColor;
  } else if (n.kind == AM_VIEW_IMAGE) {
    ((UIImageView *)v).tintColor = n.isIcon ? (n.hasFgColor ? n.fgColor : UIColor.labelColor) : nil;
  } else {
    restoreIOSDescendantColors(vc, v);
  }
}

static void clearChromeRole(AMUIKitViewController *vc, AMUIKitNode *n) {
  NSString *oldRole = n.chromeRole;
  int64_t oldBits = n.chromeBits;
  if (n.blurView) {
    [n.blurView removeFromSuperview];
    n.blurView = nil;
  }
  n.chromeRole = nil;
  n.chromeBits = 0;
  n.chromeTinted = NO;
  if (!oldRole.length) return;
  UIView *v = n.view;
  v.backgroundColor = n.hasBgRgba ? color(n.lastBgRgba) : nil;
  v.layer.cornerRadius = n.hasRadiusQ4 ? pt(n.lastRadiusQ4) : 0.0;
  v.layer.borderWidth = n.hasBorderWQ4 ? pt(n.lastBorderWQ4) : 0.0;
  v.layer.borderColor = n.hasBorderRgba ? color(n.lastBorderRgba).CGColor : NULL;
  v.layer.shadowOpacity = 0.0f;
  v.layer.shadowRadius = 0.0;
  v.layer.shadowOffset = CGSizeZero;
  if (oldBits & AMC_TINTED) {
    UIColor *ancTint = activeTintedChromeColorForNode(n.parent);
    if (ancTint) {
      applyTintedChromeColor(vc, n, ancTint);
    } else {
      restoreTintedChromeSubtree(vc, n);
    }
  }
}

static void applyChromeRole(AMUIKitViewController *vc, AMUIKitNode *n, NSString *role) {
  BOOL sameRole = (n.chromeRole && [n.chromeRole isEqualToString:role]);
  if (!sameRole && n.chromeRole.length) {
    clearChromeRole(vc, n);
  }
  n.chromeRole = role;
  if (!sameRole) {
    /* O(1) gate before UTF-8: valid chrome:* roles are ASCII, 8..23 B (the leaf rejects anything else). */
    NSData *rd = role.length >= 8 && role.length <= 23 ? [role dataUsingEncoding:NSUTF8StringEncoding] : nil;
    n.chromeBits = am_uikit_s_chrome_bits(rd.bytes, (int64_t)rd.length);
    n.chromeTinted = NO;
  }
  UIView *v = n.view;
  switch (CHROME_ID(n)) {
  case AMC_ROOT: /* "chrome:root" */
    v.clipsToBounds = NO;
    if (n.hasBgRgba) {
      applyChromeRootTheme(vc, n, am_uikit_s_rgba_dark(n.lastBgRgba) != 0);
    }
    break;
  case AMC_NAV: /* "chrome:nav" */
  case AMC_TABBAR: /* "chrome:tabbar" */
    v.clipsToBounds = NO;
    v.backgroundColor = UIColor.clearColor;
    if (!n.blurView) {
      UIBlurEffectStyle bs = CHROME_ID(n) == AMC_TABBAR
                                 ? UIBlurEffectStyleSystemMaterial
                                 : UIBlurEffectStyleSystemChromeMaterial;
      UIBlurEffect *fx = [UIBlurEffect effectWithStyle:bs];
      UIVisualEffectView *bv = [[UIVisualEffectView alloc] initWithEffect:fx];
      bv.userInteractionEnabled = NO;
      [v insertSubview:bv atIndex:0];
      n.blurView = bv;
    }
    if (CHROME_ID(n) == AMC_TABBAR) {
      v.layer.shadowColor = UIColor.blackColor.CGColor;
      v.layer.shadowOpacity = 0.14f;
      v.layer.shadowRadius = 14.0;
      v.layer.shadowOffset = CGSizeMake(0, 4);
    }
    syncChromeLayout(vc, n);
    break;
  case AMC_GLASS_PILL: /* "chrome:glass_pill" */
    v.backgroundColor = UIColor.clearColor;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.26].CGColor;
    if (!n.blurView) {
      UIBlurEffect *fx = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
      UIVisualEffectView *bv = [[UIVisualEffectView alloc] initWithEffect:fx];
      bv.userInteractionEnabled = NO;
      [v insertSubview:bv atIndex:0];
      n.blurView = bv;
    }
    syncChromeLayout(vc, n);
    break;
  case AMC_TAB_ACTIVE: /* "chrome:tab_active" */
    /* iOS 26 Liquid Glass active tab pill: subtle translucent Cupertino systemBlue glow. */
    v.backgroundColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.15];
    applyTintedChromeColor(vc, n, UIColor.systemBlueColor);
    n.chromeTinted = NO;
    v.layer.cornerRadius = 18.0;
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
    break;
  case AMC_CHIP: /* "chrome:chip" */
    v.backgroundColor = UIColor.secondarySystemFillColor;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [[UIColor separatorColor] colorWithAlphaComponent:0.22].CGColor;
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
    break;
  case AMC_CHIP_ACTIVE: /* "chrome:chip_active" */
    v.backgroundColor = UIColor.systemBlueColor;
    v.layer.borderWidth = 0.0;
    applyTintedChromeColor(vc, n, UIColor.whiteColor);
    n.chromeTinted = NO;
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
    break;
  case AMC_ACTION_BTN: /* "chrome:action_btn" */
    v.backgroundColor = UIColor.secondarySystemFillColor;
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
    break;
  case AMC_FAB: /* "chrome:fab" */
    v.backgroundColor = UIColor.systemBlueColor;
    v.layer.shadowColor = UIColor.systemBlueColor.CGColor;
    v.layer.shadowOpacity = 0.30f;
    v.layer.shadowRadius = 10.0;
    v.layer.shadowOffset = CGSizeMake(0, 4);
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
    break;
  case AMC_CARD: /* "chrome:card" */
    updateChromeCardAppearance(n, vc.overrideUserInterfaceStyle == UIUserInterfaceStyleDark);
    break;
  case AMC_HEART_BURST: /* "chrome:heart_burst" */
    v.layer.shadowColor = UIColor.blackColor.CGColor;
    v.layer.shadowOpacity = 0.42f;
    v.layer.shadowRadius = 10.0;
    v.layer.shadowOffset = CGSizeMake(0, 4);
    if (n.kind == AM_VIEW_IMAGE) {
      UIImageSymbolConfiguration *cfg =
          [UIImageSymbolConfiguration configurationWithPointSize:68.0 weight:UIImageSymbolWeightSemibold];
      UIImage *sym = [UIImage systemImageNamed:@"heart.fill" withConfiguration:cfg];
      ((UIImageView *)v).image = [sym imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    break;
  default:
    break;
  }
}

/* Normative bounds + center frame application (NEVER view.frame, ALIEN-UI-DESIGN §2.2.B). */
static void applyFrame(AMUIKitViewController *vc, AMUIKitNode *n) {
  CGRect frame = n.layoutFrame;
  UIScrollView *body = n.presentationContent;
  BOOL presented = body && n.view.superview == body;
  if (presented)
    frame.origin.y -= pt(q4(vc.view.safeAreaInsets.top));
  CGRect targetBounds = CGRectMake(0, 0, frame.size.width, frame.size.height);
  CGPoint targetCenter = CGPointMake(frame.origin.x + frame.size.width * 0.5,
                                     frame.origin.y + frame.size.height * 0.5);
  if (!CGRectEqualToRect(n.view.bounds, targetBounds))
    n.view.bounds = targetBounds;
  if (!CGPointEqualToPoint(n.view.center, targetCenter))
    n.view.center = targetCenter;
  syncChromeLayout(vc, n);
  if (n.kind == AM_VIEW_NATIVE && n.nativeHostedView) {
    n.nativeHostedView.frame = n.view.bounds;
  }
  n.hasAppliedInitialFrame = YES;
  if (presented) {
    CGSize extent = CGSizeMake(MAX(0, CGRectGetMaxX(frame)),
                               MAX(0, CGRectGetMaxY(frame)));
    if (!CGSizeEqualToSize(body.contentSize, extent))
      body.contentSize = extent;
  }
}
