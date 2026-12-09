/* AMUIKitHostChrome.h -- SF Symbols, image cache, semantic chrome & frame helpers.
 * Internal implementation fragment included only by AMUIKitHost.m. */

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
  if (!cache) {
    cache = [NSCache new];
    cache.countLimit = 64;
  }
  return cache;
}

static BOOL rgbaIsDark(int32_t x) {
  uint32_t u = (uint32_t)x;
  double r = (double)((u >> 24) & 0xFF) / 255.0;
  double g = (double)((u >> 16) & 0xFF) / 255.0;
  double b = (double)((u >> 8) & 0xFF) / 255.0;
  return (0.299 * r + 0.587 * g + 0.114 * b) < 0.28;
}

static BOOL chromeOwnsBackground(NSString *role) {
  return [role isEqualToString:@"chrome:nav"] ||
         [role isEqualToString:@"chrome:tabbar"] ||
         [role isEqualToString:@"chrome:glass_pill"] ||
         [role isEqualToString:@"chrome:tab_active"] ||
         [role isEqualToString:@"chrome:chip"] ||
         [role isEqualToString:@"chrome:chip_active"] ||
         [role isEqualToString:@"chrome:action_btn"] ||
         [role isEqualToString:@"chrome:fab"];
}

static void tintIOSDescendants(AMUIKitViewController *vc, UIView *v, UIColor *c, BOOL setTextColor);

static void syncChromeLayout(AMUIKitViewController *vc, AMUIKitNode *n) {
  if (!n.chromeTinted) {
    if ([n.chromeRole isEqualToString:@"chrome:tab_active"]) {
      tintIOSDescendants(vc, n.view, UIColor.systemBlueColor, YES);
      n.chromeTinted = YES;
    } else if ([n.chromeRole isEqualToString:@"chrome:chip_active"]) {
      tintIOSDescendants(vc, n.view, UIColor.whiteColor, YES);
      n.chromeTinted = YES;
    }
  }
  if (!n.blurView)
    return;
  CGRect f = n.view.bounds;
  UIEdgeInsets sa = vc.viewIfLoaded ? vc.view.safeAreaInsets : UIEdgeInsetsZero;
  if ([n.chromeRole isEqualToString:@"chrome:nav"]) {
    f.origin.y -= sa.top;
    f.size.height += sa.top;
  } else if ([n.chromeRole isEqualToString:@"chrome:tabbar"]) {
    /* iOS 26 Liquid Glass floating capsule bar when tall enough, else full safe bottom chrome. */
    if (f.size.width >= 200.0 && f.size.height >= 44.0) {
      f = CGRectInset(f, 12.0, 4.0);
      n.blurView.layer.cornerRadius = MIN(26.0, f.size.height * 0.5);
      if (@available(iOS 13.0, *))
        n.blurView.layer.cornerCurve = kCACornerCurveContinuous;
      n.blurView.clipsToBounds = YES;
      n.blurView.layer.borderWidth = 0.5;
      n.blurView.layer.borderColor =
          [[UIColor separatorColor] colorWithAlphaComponent:0.35].CGColor;
    } else {
      f.size.height += sa.bottom;
    }
  }
  n.blurView.frame = f;
  if ([n.chromeRole isEqualToString:@"chrome:glass_pill"]) {
    n.blurView.layer.cornerRadius = n.view.layer.cornerRadius;
    n.blurView.clipsToBounds = YES;
  }
}


static void tintIOSDescendants(AMUIKitViewController *vc, UIView *v, UIColor *c, BOOL setTextColor) {
  for (UIView *sub in v.subviews) {
    if ([sub isKindOfClass:[UIImageView class]]) {
      sub.tintColor = c;
      AMUIKitNode *cn = nodeForView(vc, sub);
      if (cn) cn.hasFgRgba = NO;
    } else if (setTextColor && [sub isKindOfClass:[UILabel class]]) {
      ((UILabel *)sub).textColor = c;
      AMUIKitNode *cn = nodeForView(vc, sub);
      if (cn) cn.hasFgRgba = NO;
    }
    tintIOSDescendants(vc, sub, c, setTextColor);
  }
}

static void updateChromeCardAppearance(AMUIKitNode *n, BOOL dark) {
  UIView *v = n.view;
  n.hasBorderWQ4 = NO;
  n.hasBorderRgba = NO;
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
      if (other != n && [other.chromeRole isEqualToString:@"chrome:card"]) {
        updateChromeCardAppearance(other, dark);
      }
    }
  }
  [CATransaction commit];
}

static void applyChromeRole(AMUIKitViewController *vc, AMUIKitNode *n, NSString *role) {
  BOOL sameRole = (n.chromeRole && [n.chromeRole isEqualToString:role]);
  n.chromeRole = role;
  if (!sameRole)
    n.chromeTinted = NO;
  UIView *v = n.view;
  if ([role isEqualToString:@"chrome:root"]) {
    v.clipsToBounds = NO;
    if (n.hasBgRgba) {
      applyChromeRootTheme(vc, n, rgbaIsDark(n.lastBgRgba));
    }
  } else if ([role isEqualToString:@"chrome:nav"] || [role isEqualToString:@"chrome:tabbar"]) {
    v.clipsToBounds = NO;
    v.backgroundColor = UIColor.clearColor;
    if (!n.blurView) {
      UIBlurEffectStyle bs = [role isEqualToString:@"chrome:tabbar"]
                                 ? UIBlurEffectStyleSystemMaterial
                                 : UIBlurEffectStyleSystemChromeMaterial;
      UIBlurEffect *fx = [UIBlurEffect effectWithStyle:bs];
      UIVisualEffectView *bv = [[UIVisualEffectView alloc] initWithEffect:fx];
      bv.userInteractionEnabled = NO;
      [v insertSubview:bv atIndex:0];
      n.blurView = bv;
    }
    if ([role isEqualToString:@"chrome:tabbar"]) {
      v.layer.shadowColor = UIColor.blackColor.CGColor;
      v.layer.shadowOpacity = 0.14f;
      v.layer.shadowRadius = 14.0;
      v.layer.shadowOffset = CGSizeMake(0, 4);
    }
    syncChromeLayout(vc, n);
  } else if ([role isEqualToString:@"chrome:glass_pill"]) {
    v.backgroundColor = UIColor.clearColor;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.26].CGColor;
    n.hasBorderWQ4 = NO;
    n.hasBorderRgba = NO;
    if (!n.blurView) {
      UIBlurEffect *fx = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
      UIVisualEffectView *bv = [[UIVisualEffectView alloc] initWithEffect:fx];
      bv.userInteractionEnabled = NO;
      [v insertSubview:bv atIndex:0];
      n.blurView = bv;
    }
    syncChromeLayout(vc, n);
  } else if ([role isEqualToString:@"chrome:tab_active"]) {
    /* iOS 26 Liquid Glass active tab pill: subtle translucent Cupertino systemBlue glow. */
    v.backgroundColor = [[UIColor systemBlueColor] colorWithAlphaComponent:0.15];
    tintIOSDescendants(vc, v, UIColor.systemBlueColor, YES);
    v.layer.cornerRadius = 18.0;
    n.hasRadiusQ4 = NO;
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
  } else if ([role isEqualToString:@"chrome:chip"]) {
    v.backgroundColor = UIColor.secondarySystemFillColor;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [[UIColor separatorColor] colorWithAlphaComponent:0.22].CGColor;
    n.hasBorderWQ4 = NO;
    n.hasBorderRgba = NO;
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
  } else if ([role isEqualToString:@"chrome:chip_active"]) {
    v.backgroundColor = UIColor.systemBlueColor;
    v.layer.borderWidth = 0.0;
    n.hasBorderWQ4 = NO;
    tintIOSDescendants(vc, v, UIColor.whiteColor, YES);
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
  } else if ([role isEqualToString:@"chrome:action_btn"]) {
    v.backgroundColor = UIColor.secondarySystemFillColor;
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
  } else if ([role isEqualToString:@"chrome:fab"]) {
    v.backgroundColor = UIColor.systemBlueColor;
    v.layer.shadowColor = UIColor.systemBlueColor.CGColor;
    v.layer.shadowOpacity = 0.30f;
    v.layer.shadowRadius = 10.0;
    v.layer.shadowOffset = CGSizeMake(0, 4);
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
  } else if ([role isEqualToString:@"chrome:card"]) {
    updateChromeCardAppearance(n, vc.overrideUserInterfaceStyle == UIUserInterfaceStyleDark);
  } else if ([role isEqualToString:@"chrome:heart_burst"]) {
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
