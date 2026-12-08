/* Real UIKit backend. ALIEN_TOUCH_IOS_SHIM deliberately precedes __APPLE__. */
#if defined(ALIEN_TOUCH_IOS_SHIM)
/* The Linux cross-object check deliberately has no Apple or host-libc headers.
 */
int am_uikit_host_ios_shim_object(void) { return 0; }

#elif defined(__APPLE__)
#include "AMUIKitHost.h"
#include "am_uikit_node_map.h"
#include "../core/am_native_service_val.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <math.h>

CGAffineTransform am_uikit_build_transform(int32_t txQ4, int32_t tyQ4,
                                           int32_t rotQ4, int32_t scaleQ8) {
  CGFloat tx = (CGFloat)txQ4 / 16.0;
  CGFloat ty = (CGFloat)tyQ4 / 16.0;
  CGFloat rotRad = ((CGFloat)rotQ4 / 16.0) * (CGFloat)(M_PI / 180.0);
  CGFloat sc = (CGFloat)scaleQ8 / 256.0;
  CGAffineTransform t = CGAffineTransformIdentity;
  t = CGAffineTransformTranslate(t, tx, ty);
  t = CGAffineTransformRotate(t, rotRad);
  t = CGAffineTransformScale(t, sc, sc);
  return t;
}

static CGFloat pt(int32_t q4) { return (CGFloat)q4 / 16.0; }
static int32_t q4(CGFloat x) {
  CGFloat units = x * 16.0;
  if (isnan(units))
    return 0;
  return (int32_t)llround(MIN((CGFloat)INT32_MAX, MAX((CGFloat)INT32_MIN, units)));
}
static UIColor *color(int32_t rgba) {
  static int32_t cacheKeys[64];
  static BOOL cacheValid[64];
  static UIColor *cacheVals[64];
  uint32_t u = (uint32_t)rgba;
  uint32_t slot = (u ^ (u >> 8) ^ (u >> 16) ^ (u >> 24)) & 63U;
  if (cacheValid[slot] && cacheKeys[slot] == rgba)
    return cacheVals[slot];
  UIColor *c = [UIColor colorWithRed:((u >> 24) & 255) / 255.0
                               green:((u >> 16) & 255) / 255.0
                                blue:((u >> 8) & 255) / 255.0
                               alpha:(u & 255) / 255.0];
  cacheKeys[slot] = rgba;
  cacheValid[slot] = YES;
  cacheVals[slot] = c;
  return c;
}
static UIFontWeight weight(int32_t w) {
  if (w >= 800)
    return UIFontWeightHeavy;
  if (w >= 700)
    return UIFontWeightBold;
  if (w >= 600)
    return UIFontWeightSemibold;
  if (w >= 500)
    return UIFontWeightMedium;
  if (w <= 300)
    return UIFontWeightLight;
  return UIFontWeightRegular;
}

@interface AMUIKitNativeFactory : NSObject
@property(nonatomic, copy) AMNativeViewCreateBlock createBlock;
@property(nonatomic, copy) AMNativeViewUpdateBlock updateBlock;
@property(nonatomic, copy) AMNativeViewDestroyBlock destroyBlock;
@end
@implementation AMUIKitNativeFactory
@end

@interface AMUIKitSheetController : UIViewController <UISheetPresentationControllerDelegate>
@property(nonatomic, weak) AMUIKitViewController *hostVC;
@property(nonatomic) uint32_t screenId;
@property(nonatomic) uint32_t viewEpoch;
@property(nonatomic) uint32_t resultingDepth;
@property(nonatomic, strong) UIScrollView *bodyScroll;
@end
@implementation AMUIKitSheetController
- (void)presentationControllerDidAttemptToDismiss:(UIPresentationController *)pc {
  (void)pc;
  AMUIKitViewController *vc = self.hostVC;
  if (vc && vc.alienHost) {
    (void)am_ios_host_send_dismiss_modal(vc.alienHost, self.viewEpoch,
                                         self.resultingDepth, 0);
  }
}
@end

@interface AMUIKitNode : NSObject {
@public
  uint32_t _handlers[AM_EV_KIND_MAX_UI + 1];
  uint32_t _epochs[AM_EV_KIND_MAX_UI + 1];
}
@property(nonatomic) uint32_t nodeId;
@property(nonatomic) AmViewKind kind;
@property(nonatomic, strong) UIView *view;
@property(nonatomic, strong) NSMutableArray<AMUIKitNode *> *children;
@property(nonatomic, weak) AMUIKitNode *parent;
@property(nonatomic) NSUInteger nonzeroChildZCount;
@property(nonatomic) int32_t zIndex;
@property(nonatomic, weak) UIScrollView *presentationContent;
@property(nonatomic) CGRect layoutFrame;
@property(nonatomic) BOOL hasAppliedInitialFrame;
@property(nonatomic) BOOL enabled;
@property(nonatomic) int32_t fontSize;
@property(nonatomic) int32_t fontWeight;
@property(nonatomic) uint32_t textRev;
@property(nonatomic) uint32_t localEditRev;
@property(nonatomic) uint32_t lastAppliedTextRev;
@property(nonatomic) uint32_t pendingTextRev;
@property(nonatomic, strong) NSString *pendingText;
@property(nonatomic, strong) UITapGestureRecognizer *tapGesture;
@property(nonatomic, strong) UITapGestureRecognizer *doubleTapGesture;
@property(nonatomic, strong) UIPinchGestureRecognizer *pinchGesture;
@property(nonatomic, strong) UIPanGestureRecognizer *panGesture;
@property(nonatomic, strong) UILongPressGestureRecognizer *longPressGesture;
@property(nonatomic, strong) NSArray<UISwipeGestureRecognizer *> *swipeGestures;
@property(nonatomic, strong) UIRefreshControl *refreshControl;
@property(nonatomic) uint32_t a11yTraitsMask;
@property(nonatomic, copy) NSString *imageUri;
@property(nonatomic, copy) NSString *imagePlaceholder;
@property(nonatomic) uint64_t imageRequestGen;
@property(nonatomic, strong) NSURLSessionDataTask *imageTask;
@property(nonatomic) CGFloat pinchStartScale;
@property(nonatomic) CGAffineTransform pinchStartTransform;
@property(nonatomic) int32_t scaleQ8;
@property(nonatomic) int32_t translateXQ4;
@property(nonatomic) int32_t translateYQ4;
@property(nonatomic) int32_t rotateQ4;
@property(nonatomic) int32_t animDurationMs;
@property(nonatomic) int32_t animCurve;
@property(nonatomic) int32_t sheetDetent;
@property(nonatomic) uint8_t navTransition;
@property(nonatomic) uint64_t mountGen;
@property(nonatomic) uint64_t bindGen;
@property(nonatomic, copy) NSString *nativeKind;
@property(nonatomic, copy) NSString *nativeConfig;
@property(nonatomic, strong) UIView *nativeHostedView;
@property(nonatomic) BOOL nativeMounted;
@property(nonatomic) uint64_t bindIncarnation;
@property(nonatomic) uint32_t listId;
@property(nonatomic) uint32_t scrollGen;
@property(nonatomic) uint32_t jumpSeq;
@property(nonatomic) uint32_t windowJumpSeq;
@property(nonatomic) BOOL scrollParked;
@property(nonatomic) int64_t logicalBase;
@property(nonatomic) int64_t contentHeight;
@property(nonatomic, copy) NSString *committedText;
@property(nonatomic) BOOL committedChecked;
@property(nonatomic) int64_t committedScrollY;
@property(nonatomic, copy) NSString *chromeRole;
@property(nonatomic, strong) UIVisualEffectView *blurView;
@property(nonatomic) BOOL isIcon;
@property(nonatomic) BOOL hasFgColor;
@property(nonatomic, strong) UIColor *fgColor;
@property(nonatomic) int32_t lastFgRgba;
@property(nonatomic) BOOL hasFgRgba;
@property(nonatomic) int32_t lastBgRgba;
@property(nonatomic) BOOL hasBgRgba;
@property(nonatomic) int32_t lastBorderRgba;
@property(nonatomic) BOOL hasBorderRgba;
@property(nonatomic) int32_t lastBorderWQ4;
@property(nonatomic) BOOL hasBorderWQ4;
@property(nonatomic) int32_t lastRadiusQ4;
@property(nonatomic) BOOL hasRadiusQ4;
@property(nonatomic) int32_t lastOpacityQ8;
@property(nonatomic) BOOL hasOpacityQ8;
@property(nonatomic) BOOL hasFontSize;
@property(nonatomic) BOOL hasFontWeight;
@property(nonatomic) int32_t imageFit;
@property(nonatomic) BOOL hasImageFit;
@property(nonatomic) BOOL chromeTinted;
@end
@implementation AMUIKitNode
@end

@interface AMUIKitDismissControl : UIButton
@property(nonatomic) uint32_t screenId;
@property(nonatomic) uint32_t viewEpoch;
@property(nonatomic) uint32_t resultingDepth;
@end
@implementation AMUIKitDismissControl
@end

@interface AMUIKitViewController (AMAnimTick)
- (void)onAnimDisplayLink:(CADisplayLink *)link;
@end

@interface AMUIKitDisplayLinkProxy : NSObject
@property(nonatomic, weak) AMUIKitViewController *target;
@end
@implementation AMUIKitDisplayLinkProxy
- (void)onTick:(CADisplayLink *)link {
  AMUIKitViewController *vc = self.target;
  if (vc) {
    [vc onAnimDisplayLink:link];
  } else {
    [link invalidate];
  }
}
@end

@interface AMUIKitViewController () <UITextFieldDelegate, UIScrollViewDelegate> {
@package
  AMUIKitNodeMap _nodes;
  AmAnimEngine _animEngine;
  AmAnimHandle _animSlotHandles[AM_ANIM_MAX_SLOTS];
  uint64_t _animHeroMask;
  AmHeroRect _animHeroFrom[AM_ANIM_MAX_SLOTS];
  AmHeroRect _animHeroTo[AM_ANIM_MAX_SLOTS];
  CFTimeInterval _animLastTs;
}
@property(nonatomic, strong) CADisplayLink *animDisplayLink;
@property(nonatomic) AmIosHost *alienHost;
@property(nonatomic) uint32_t uiProfile;
@property(nonatomic, strong) UIView *rootNodeView;
@property(nonatomic, strong) NSMutableArray<UIView *> *modalViews;
@property(nonatomic, strong) NSMutableArray<NSNumber *> *modalScreenIds;
@property(nonatomic, strong)
    NSMutableArray<AMUIKitSheetController *> *presentedSheets;
@property(nonatomic, strong)
    NSMutableDictionary<NSString *, AMUIKitNativeFactory *> *nativeViewFactories;
@property(nonatomic, strong)
    NSMutableDictionary<NSString *, AMNativeEffectHandlerBlock> *nativeEffectHandlers;
@property(nonatomic, copy) NSSet<NSString *> *allowedImageHostSet;
@property(nonatomic, copy) NSSet<NSString *> *allowedDeepLinkHostSet;
@property(nonatomic) CGFloat keyboardBottomPt;
@property(nonatomic, strong) NSURLSession *imageSession;
@property(nonatomic) uint64_t nextImageReqGen;
@property(nonatomic) uint64_t nextMountGen;
@property(nonatomic) BOOL suppressCallbacks;
@property(nonatomic) BOOL suppressAnimations;
@property(nonatomic) BOOL themeSwitching;
@property(nonatomic) uint32_t scrollSampleSeq;
@property(nonatomic) uint32_t scrollSampleEpoch;
@property(nonatomic) int32_t displayScaleQ4;
/* ui_measure font + NSStringDrawing attribute cache. Keys are packed
 * (fid,fw,fs) NSNumbers (NSCache requires reference-type keys); values are
 * immutable NSDictionary attribute bags that boundingRectWithSize re-uses
 * so every repeated label on a scrolling feed skips the UIFontMetrics
 * scaling + UIFont construction + NSDictionary allocation (w6 hot-path
 * PERF). The cache is flushed on every Dynamic Type content size change
 * (contentSizeCategoryDidChange:) so a user bumping Dynamic Type never
 * sees a stale font. NSCache additionally evicts automatically under
 * memory pressure, so zero unbounded growth on long sessions. */
@property(nonatomic, strong)
    NSCache<NSNumber *, NSDictionary<NSAttributedStringKey, id> *> *measureAttrCache;
@property(nonatomic, strong) NSCache<NSString *, NSNumber *> *measureSizeCache;
@property(nonatomic, strong) NSMutableArray<UIView *> *boxPool;
@property(nonatomic, strong) NSMutableArray<UILabel *> *labelPool;
@property(nonatomic, strong) NSMutableArray<UIImageView *> *imagePool;
- (int)sendViewportRequestReset:(BOOL)reset;
- (void)retryPendingScrollForNode:(AMUIKitNode *)node;
- (void)dismissPresentation:(AMUIKitDismissControl *)sender;
- (void)gestureDoubleTap:(UITapGestureRecognizer *)g;
- (void)gesturePinch:(UIPinchGestureRecognizer *)g;
- (void)gesturePan:(UIPanGestureRecognizer *)g;
- (void)gestureLongPress:(UILongPressGestureRecognizer *)g;
- (void)gestureSwipe:(UISwipeGestureRecognizer *)g;
- (void)refreshTriggered:(UIRefreshControl *)rc;
- (void)keyboardWillChangeFrame:(NSNotification *)n;
- (void)keyboardWillHide:(NSNotification *)n;
@end

static AMUIKitViewController *VC(void *p) {
  NSCAssert([NSThread isMainThread], @"Alien UIKit mutation off main thread");
  return (__bridge AMUIKitViewController *)p;
}
static AMUIKitNode *N(AMUIKitViewController *v, uint32_t i) {
  return v ? node_map_get(&v->_nodes, i) : nil;
}
static char nodeIdKey;
static AMUIKitNode *nodeForView(AMUIKitViewController *vc, UIView *v) {
  NSNumber *key = v ? objc_getAssociatedObject(v, &nodeIdKey) : nil;
  AMUIKitNode *n = key ? N(vc, key.unsignedIntValue) : nil;
  return n.view == v ? n : nil;
}
static void applyFont(AMUIKitNode *n) {
  CGFloat size = [[UIFontMetrics defaultMetrics] scaledValueForValue:pt(n.fontSize)];
  UIFont *f = [UIFont systemFontOfSize:size weight:weight(n.fontWeight)];
  if (n.kind == AM_VIEW_TEXT)
    ((UILabel *)n.view).font = f;
  else if (n.kind == AM_VIEW_BUTTON)
    ((UIButton *)n.view).titleLabel.font = f;
  else if (n.kind == AM_VIEW_TEXT_FIELD)
    ((UITextField *)n.view).font = f;
}
static bool supportsGestureTap(AmViewKind kind) {
  switch (kind) {
  case AM_VIEW_BOX:
  case AM_VIEW_VSTACK:
  case AM_VIEW_HSTACK:
  case AM_VIEW_ZSTACK:
  case AM_VIEW_TEXT:
  case AM_VIEW_IMAGE:
    return true;
  default:
    return false;
  }
}
static void applyPendingText(AMUIKitViewController *vc, AMUIKitNode *n) {
  if (n.kind != AM_VIEW_TEXT_FIELD || n.pendingText == nil ||
      n.pendingTextRev == 0)
    return;
  if (n.pendingTextRev != n.lastAppliedTextRev &&
      n.pendingTextRev > n.localEditRev) {
    BOOL wasSuppressed = vc.suppressCallbacks;
    vc.suppressCallbacks = YES;
    ((UITextField *)n.view).text = n.pendingText;
    vc.suppressCallbacks = wasSuppressed;
    n.lastAppliedTextRev = n.pendingTextRev;
  }
  n.committedText = n.pendingText;
  n.pendingText = nil;
  n.pendingTextRev = 0;
}

static void destroyNativeHostedView(AMUIKitViewController *vc, AMUIKitNode *n) {
  n.mountGen = ++vc.nextMountGen;
  n.bindGen += 1;
  if (n.nativeHostedView) {
    AMUIKitNativeFactory *f = n.nativeKind ? vc.nativeViewFactories[n.nativeKind] : nil;
    UIView *hv = n.nativeHostedView;
    n.nativeHostedView = nil;
    n.nativeMounted = NO;
    if (f && f.destroyBlock) {
      @try { f.destroyBlock(hv); } @catch (NSException *ex) { (void)ex; }
    }
    [hv removeFromSuperview];
  }
}

static void mountNativeHostedViewIfReady(AMUIKitViewController *vc, AMUIKitNode *n) {
  if (n.kind != AM_VIEW_NATIVE || n.nativeMounted || !n.nativeKind.length)
    return;
  n.nativeMounted = YES;
  AMUIKitNativeFactory *f = vc.nativeViewFactories[n.nativeKind];
  if (!f || !f.createBlock)
    return; /* Unregistered kind mounts inert empty UIView placeholder. */
  uint64_t capturedMountGen = n.mountGen;
  uint32_t nodeId = n.nodeId;
  __weak AMUIKitViewController *weakVC = vc;
  AMNativeEventEmitBlock emit = ^(int32_t code, uint32_t arg1, int32_t arg2, NSString *payload) {
    dispatch_block_t fire = ^{
      AMUIKitViewController *strongVC = weakVC;
      if (!strongVC || !strongVC.alienHost) return;
      AMUIKitNode *cur = N(strongVC, nodeId);
      if (!cur || cur.mountGen != capturedMountGen) return;
      uint32_t hd = cur->_handlers[AM_EV_NATIVE_EVENT];
      uint32_t ep = am_ios_host_view_epoch(strongVC.alienHost);
      if (hd == 0) return;
      NSData *d = [(payload ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
      if (!d || d.length > AM_NATIVE_EVENT_STR_MAX) return;
      (void)am_ios_host_send_native_event(strongVC.alienHost, nodeId, hd, ep,
                                          code, arg1, arg2,
                                          (const uint8_t *)d.bytes,
                                          (uint16_t)d.length, 0);
      [strongVC dispatchCommittedEffects];
    };
    if ([NSThread isMainThread]) fire();
    else dispatch_async(dispatch_get_main_queue(), fire);
  };
  UIView *hv = nil;
  @try {
    hv = f.createBlock(n.nativeKind, n.nativeConfig ?: @"", vc, emit);
  } @catch (NSException *ex) {
    (void)ex;
    hv = nil;
  }
  if (hv) {
    hv.frame = n.view.bounds;
    hv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [n.view addSubview:hv];
    n.nativeHostedView = hv;
  }
}

static void applyVisualProps(AMUIKitViewController *vc, AMUIKitNode *n,
                             void (^changes)(void), BOOL isColorOrAlpha) {
  int32_t durMs = n.animDurationMs;
  if (vc.suppressAnimations || vc.themeSwitching ||
      am_ios_host_is_bulk_update(vc.alienHost) ||
      !n.hasAppliedInitialFrame || durMs <= 0) {
    changes();
    return;
  }
  BOOL reduceMotion = UIAccessibilityIsReduceMotionEnabled();
  if (reduceMotion) {
    if (!isColorOrAlpha) {
      changes();
      return;
    }
    if (durMs > 150) durMs = 150;
  }
  NSTimeInterval dur = (NSTimeInterval)durMs / 1000.0;
  int32_t curve = n.animCurve;
  if (isColorOrAlpha && (curve == AM_ANIM_CURVE_SPRING_SNAPPY ||
                         curve == AM_ANIM_CURVE_SPRING_BOUNCY)) {
    curve = AM_ANIM_CURVE_EASE_IN_OUT;
  }
  if (curve == AM_ANIM_CURVE_SPRING_SNAPPY || curve == AM_ANIM_CURVE_SPRING_BOUNCY) {
    CGFloat zeta = (curve == AM_ANIM_CURVE_SPRING_BOUNCY) ? 0.62 : 0.86;
    CGFloat omega = (CGFloat)(2.0 * M_PI / MAX(0.016, dur));
    UISpringTimingParameters *tp = [[UISpringTimingParameters alloc]
        initWithMass:1.0
           stiffness:omega * omega
             damping:2.0 * zeta * omega
     initialVelocity:CGVectorMake(0, 0)];
    UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:dur timingParameters:tp];
    [anim addAnimations:changes];
    [anim startAnimation];
  } else {
    UIViewAnimationCurve c = (curve == AM_ANIM_CURVE_LINEAR)
                                 ? UIViewAnimationCurveLinear
                                 : UIViewAnimationCurveEaseInOut;
    UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:dur curve:c animations:changes];
    [anim startAnimation];
  }
}

static void applyTransform(AMUIKitViewController *vc, AMUIKitNode *n) {
  CGAffineTransform target = am_uikit_build_transform(
      n.translateXQ4, n.translateYQ4, n.rotateQ4, n.scaleQ8);
  applyVisualProps(vc, n, ^{ n.view.transform = target; }, NO);
}

static int ui_reset(void *c) {
  AMUIKitViewController *v = VC(c);
  BOOL wasSuppressed = v.suppressCallbacks;
  v.suppressCallbacks = YES;
  v.suppressAnimations = YES;
  AMUIKitNode *n;
  for (uint32_t i = 0; (n = node_map_next(&v->_nodes, &i));) {
    if (n.kind == AM_VIEW_NATIVE) destroyNativeHostedView(v, n);
    [n.view removeFromSuperview];
  }
  for (AMUIKitSheetController *sc in v.presentedSheets) {
    if (sc.presentingViewController) [sc dismissViewControllerAnimated:NO completion:nil];
  }
  [v.presentedSheets removeAllObjects];
  for (UIView *overlay in v.modalViews)
    [overlay removeFromSuperview];
  node_map_clear(&v->_nodes);
  [v.modalViews removeAllObjects];
  [v.modalScreenIds removeAllObjects];
  [v.boxPool removeAllObjects];
  [v.labelPool removeAllObjects];
  [v.imagePool removeAllObjects];
  v.rootNodeView = nil;
  v.suppressAnimations = NO;
  v.suppressCallbacks = wasSuppressed;
  return AM_OK;
}
static void resetPooledView(UIView *v) {
  for (UIGestureRecognizer *g in [v.gestureRecognizers copy]) {
    [v removeGestureRecognizer:g];
  }
  v.transform = CGAffineTransformIdentity;
  v.alpha = 1.0;
  v.hidden = NO;
  v.userInteractionEnabled = YES;
  v.backgroundColor = UIColor.clearColor;
  v.opaque = NO;
  v.clipsToBounds = NO;
  v.layer.backgroundColor = NULL;
  v.layer.contents = nil;
  v.layer.cornerRadius = 0.0;
  v.layer.borderWidth = 0.0;
  v.layer.borderColor = NULL;
  v.layer.shadowOpacity = 0.0;
  v.layer.shadowRadius = 0.0;
  v.layer.shadowOffset = CGSizeZero;
  v.layer.zPosition = 0.0;
  v.isAccessibilityElement = NO;
  v.accessibilityLabel = nil;
  v.accessibilityHint = nil;
  v.accessibilityValue = nil;
  v.accessibilityIdentifier = nil;
  v.accessibilityTraits = UIAccessibilityTraitNone;
  v.frame = CGRectZero;
  [v setNeedsDisplay];
}
static int ui_create(void *c, uint32_t id, AmViewKind k) {
  AMUIKitViewController *vc = VC(c);
  if (!id || N(vc, id))
    return AM_ERR_INVALID;
  if (!node_map_reserve_insert(&vc->_nodes))
    return AM_ERR_OOM;
  UIView *v = nil;
  BOOL needsFont = NO;
  switch (k) {
  case AM_VIEW_TEXT: {
    UILabel *x = vc.labelPool.lastObject;
    if (x) {
      [vc.labelPool removeLastObject];
    } else {
      x = [UILabel new];
    }
    x.numberOfLines = 0;
    x.text = nil;
    x.textColor = UIColor.labelColor;
    x.textAlignment = NSTextAlignmentNatural;
    v = x;
    needsFont = YES;
    break;
  }
  case AM_VIEW_BUTTON:
    v = [UIButton buttonWithType:UIButtonTypeSystem];
    needsFont = YES;
    break;
  case AM_VIEW_TEXT_FIELD: {
    UITextField *x = [UITextField new];
    x.enabled = NO;
    x.delegate = vc;
    [x addTarget:vc
                  action:@selector(textChanged:)
        forControlEvents:UIControlEventEditingChanged];
    [x addTarget:vc
                  action:@selector(textSubmitted:)
        forControlEvents:UIControlEventEditingDidEndOnExit];
    v = x;
    needsFont = YES;
    break;
  }
  case AM_VIEW_TOGGLE: {
    UISwitch *x = [UISwitch new];
    [x addTarget:vc
                  action:@selector(toggleChanged:)
        forControlEvents:UIControlEventValueChanged];
    v = x;
    break;
  }
  case AM_VIEW_IMAGE: {
    UIImageView *x = vc.imagePool.lastObject;
    if (x) {
      [vc.imagePool removeLastObject];
    } else {
      x = [UIImageView new];
    }
    x.image = nil;
    x.tintColor = nil;
    x.contentMode = UIViewContentModeScaleAspectFit;
    v = x;
    break;
  }
  case AM_VIEW_SCROLL_VIEW:
  case AM_VIEW_LAZY_LIST: {
    UIScrollView *x = [UIScrollView new];
    x.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    x.delegate = vc;
    v = x;
    break;
  }
  default: {
    UIView *x = vc.boxPool.lastObject;
    if (x) {
      [vc.boxPool removeLastObject];
    } else {
      x = [UIView new];
    }
    v = x;
    break;
  }
  }
  AMUIKitNode *n = [AMUIKitNode new];
  n.nodeId = id;
  n.kind = k;
  n.scrollParked = k == AM_VIEW_LAZY_LIST;
  n.view = v;
  n.enabled = YES;
  n.fontSize = 224;
  n.fontWeight = 400;
  n.scaleQ8 = am_prop_i32_default(AM_PROP_SCALE_Q8);
  n.mountGen = ++vc.nextMountGen;
  n.committedText = @"";
  node_map_add(&vc->_nodes, id, n);
  objc_setAssociatedObject(v, &nodeIdKey, @(id), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  if (needsFont) {
    applyFont(n);
  }
  return AM_OK;
}
static int ui_destroy(void *c, uint32_t id) {
  AMUIKitViewController *v = VC(c);
  AMUIKitNode *n = N(v, id);
  if (!n)
    return AM_ERR_INVALID;
  if (n.kind == AM_VIEW_NATIVE) destroyNativeHostedView(v, n);
  if (n.imageTask) { [n.imageTask cancel]; n.imageTask = nil; }
  if (n.refreshControl) { [n.refreshControl endRefreshing]; n.refreshControl = nil; }
  if (n.blurView) { [n.blurView removeFromSuperview]; n.blurView = nil; }
  [n.view removeFromSuperview];
  objc_setAssociatedObject(n.view, &nodeIdKey, nil, OBJC_ASSOCIATION_ASSIGN);
  if (n.view.subviews.count == 0 && n.chromeRole.length == 0) {
    if (n.kind == AM_VIEW_TEXT && [n.view isKindOfClass:UILabel.class] && v.labelPool.count < 64) {
      resetPooledView(n.view);
      ((UILabel *)n.view).attributedText = nil;
      ((UILabel *)n.view).text = nil;
      [v.labelPool addObject:(UILabel *)n.view];
    } else if (n.kind == AM_VIEW_IMAGE && [n.view isKindOfClass:UIImageView.class] && v.imagePool.count < 64) {
      resetPooledView(n.view);
      ((UIImageView *)n.view).image = nil;
      [v.imagePool addObject:(UIImageView *)n.view];
    } else if ((n.kind == AM_VIEW_BOX || n.kind == AM_VIEW_VSTACK || n.kind == AM_VIEW_HSTACK ||
                n.kind == AM_VIEW_ZSTACK || n.kind == AM_VIEW_SPACER) &&
               [n.view isMemberOfClass:UIView.class] && v.boxPool.count < 64) {
      resetPooledView(n.view);
      [v.boxPool addObject:n.view];
    }
  }
  node_map_erase(&v->_nodes, id);
  return AM_OK;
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

static int ui_root(void *c, uint32_t id) {
  AMUIKitViewController *v = VC(c);
  [v.rootNodeView removeFromSuperview];
  v.rootNodeView = nil;
  if (!id)
    return AM_OK;
  AMUIKitNode *n = N(v, id);
  if (!n)
    return AM_ERR_INVALID;
  v.rootNodeView = n.view;
  [v.view insertSubview:n.view atIndex:0];
  applyFrame(v, n);
  return AM_OK;
}

/* Keep logical indexing separate from UIKit's drawing and hit-test order.
 * Move only the affected view, relative to Alien siblings, never decoration. */
static void ui_place(AMUIKitNode *p, AMUIKitNode *child, NSUInteger at) {
  AMUIKitNode *before = nil, *after = nil;
  if (p.nonzeroChildZCount == 0) {
    if (at > 0)
      before = p.children[at - 1];
    if (at + 1 < p.children.count)
      after = p.children[at + 1];
  }
  for (NSUInteger i = 0; p.nonzeroChildZCount && i < p.children.count; ++i) {
    AMUIKitNode *sibling = p.children[i];
    if (i == at)
      continue;
    int32_t z = sibling.zIndex;
    if (z < child.zIndex || (z == child.zIndex && i < at)) {
      if (!before || z >= before.zIndex)
        before = sibling;
    } else if (!after || z < after.zIndex) {
      after = sibling;
    }
  }
  if (after)
    [p.view insertSubview:child.view belowSubview:after.view];
  else if (before)
    [p.view insertSubview:child.view aboveSubview:before.view];
  else if (child.view.superview != p.view)
    [p.view addSubview:child.view];
}
static int ui_insert(void *c, uint32_t p, uint32_t id, uint32_t at) {
  AMUIKitViewController *v = VC(c);
  AMUIKitNode *a = N(v, p), *b = N(v, id);
  if (!a || !b || at > a.children.count)
    return AM_ERR_INVALID;
  if (!a.children)
    a.children = [NSMutableArray new];
  [a.children insertObject:b atIndex:at];
  b.parent = a;
  if (b.zIndex != 0)
    ++a.nonzeroChildZCount;
  ui_place(a, b, at);
  if (b.presentationContent)
    applyFrame(v, b);
  return AM_OK;
}
static int ui_remove(void *c, uint32_t p, uint32_t id) {
  AMUIKitViewController *v = VC(c);
  AMUIKitNode *a = N(v, p), *b = N(v, id);
  if (!a || !b || b.view.superview != a.view)
    return AM_ERR_INVALID;
  [a.children removeObjectIdenticalTo:b];
  if (b.zIndex != 0)
    --a.nonzeroChildZCount;
  b.parent = nil;
  [b.view removeFromSuperview];
  return AM_OK;
}
static int ui_move(void *c, uint32_t p, uint32_t id, uint32_t at) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *a = N(vc, p), *b = N(vc, id);
  if (!a || !b || b.view.superview != a.view || at >= a.children.count)
    return AM_ERR_INVALID;
  if (a.children[at] != b) {
    [a.children removeObjectIdenticalTo:b];
    [a.children insertObject:b atIndex:at];
    ui_place(a, b, at);
  }
  return AM_OK;
}
static int ui_frame(void *c, uint32_t id, int32_t x, int32_t y, int32_t w,
                    int32_t h) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n)
    return AM_ERR_INVALID;
  CGRect next = CGRectMake(pt(x), pt(y), pt(w), pt(h));
  BOOL needsChromeSync = n.blurView != nil ||
      (!n.chromeTinted &&
       ([n.chromeRole isEqualToString:@"chrome:tab_active"] ||
        [n.chromeRole isEqualToString:@"chrome:chip_active"]));
  if (n.hasAppliedInitialFrame && !n.presentationContent && !needsChromeSync &&
      CGRectEqualToRect(n.layoutFrame, next))
    return AM_OK;
  BOOL wasSuppressed = vc.suppressCallbacks;
  vc.suppressCallbacks = YES;
  n.layoutFrame = next;
  applyFrame(vc, n);
  if (n.kind == AM_VIEW_SCROLL_VIEW || n.kind == AM_VIEW_LAZY_LIST) {
    UIScrollView *s = (UIScrollView *)n.view;
    if (s.contentSize.width != s.bounds.size.width)
      s.contentSize = CGSizeMake(s.bounds.size.width, s.contentSize.height);
  }
  vc.suppressCallbacks = wasSuppressed;
  return AM_OK;
}
static int ui_i32(void *c, uint32_t id, uint16_t p, int32_t x) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n)
    return AM_ERR_INVALID;
  UIView *v = n.view;
  switch (p) {
  case AM_PROP_BG_RGBA: {
    if (n.hasBgRgba && n.lastBgRgba == x)
      break;
    n.lastBgRgba = x;
    n.hasBgRgba = YES;
    if ([n.chromeRole isEqualToString:@"chrome:root"]) {
      applyChromeRootTheme(vc, n, rgbaIsDark(x));
      break;
    }
    if (chromeOwnsBackground(n.chromeRole))
      break;
    UIColor *bg = color(x);
    if (vc.suppressAnimations || vc.themeSwitching ||
        am_ios_host_is_bulk_update(vc.alienHost) ||
        !n.hasAppliedInitialFrame || n.animDurationMs <= 0) {
      v.backgroundColor = bg;
    } else {
      applyVisualProps(vc, n, ^{ v.backgroundColor = bg; }, YES);
    }
    break;
  }
  case AM_PROP_FG_RGBA:
    if (n.hasFgRgba && n.lastFgRgba == x)
      break;
    n.lastFgRgba = x;
    n.hasFgRgba = YES;
    n.fgColor = color(x);
    n.hasFgColor = YES;
    if (n.kind == AM_VIEW_TEXT)
      ((UILabel *)v).textColor = n.fgColor;
    else if (n.kind == AM_VIEW_BUTTON)
      [(UIButton *)v setTitleColor:n.fgColor forState:UIControlStateNormal];
    else if (n.kind == AM_VIEW_TEXT_FIELD)
      ((UITextField *)v).textColor = n.fgColor;
    else if (n.kind == AM_VIEW_IMAGE && n.isIcon)
      ((UIImageView *)v).tintColor = n.fgColor;
    break;
  case AM_PROP_FONT_SIZE_Q4:
    if (n.hasFontSize && n.fontSize == x)
      break;
    n.fontSize = x;
    n.hasFontSize = YES;
    applyFont(n);
    break;
  case AM_PROP_FONT_WEIGHT:
    if (n.hasFontWeight && n.fontWeight == x)
      break;
    n.fontWeight = x;
    n.hasFontWeight = YES;
    applyFont(n);
    break;
  case AM_PROP_RADIUS_Q4:
    if (n.hasRadiusQ4 && n.lastRadiusQ4 == x)
      break;
    n.lastRadiusQ4 = x;
    n.hasRadiusQ4 = YES;
    v.layer.cornerRadius = pt(x);
    if (@available(iOS 13.0, *))
      v.layer.cornerCurve = kCACornerCurveContinuous;
    if (n.blurView || !n.chromeTinted)
      syncChromeLayout(vc, n);
    break;
  case AM_PROP_BORDER_W_Q4:
    if (n.hasBorderWQ4 && n.lastBorderWQ4 == x)
      break;
    n.lastBorderWQ4 = x;
    n.hasBorderWQ4 = YES;
    v.layer.borderWidth = pt(x);
    break;
  case AM_PROP_BORDER_RGBA:
    if (n.hasBorderRgba && n.lastBorderRgba == x)
      break;
    n.lastBorderRgba = x;
    n.hasBorderRgba = YES;
    v.layer.borderColor = color(x).CGColor;
    break;
  case AM_PROP_OPACITY_Q8: {
    if (n.hasOpacityQ8 && n.lastOpacityQ8 == x)
      break;
    n.lastOpacityQ8 = x;
    n.hasOpacityQ8 = YES;
    CGFloat alpha = (CGFloat)x / 255.0;
    if (vc.suppressAnimations || vc.themeSwitching ||
        am_ios_host_is_bulk_update(vc.alienHost) ||
        !n.hasAppliedInitialFrame || n.animDurationMs <= 0) {
      v.alpha = alpha;
    } else {
      applyVisualProps(vc, n, ^{ v.alpha = alpha; }, YES);
    }
    break;
  }
  case AM_PROP_Z_INDEX:
    if (n.zIndex != x) {
      AMUIKitNode *parent = n.parent;
      if (parent) {
        if (x == 0)
          --parent.nonzeroChildZCount;
        else if (n.zIndex == 0)
          ++parent.nonzeroChildZCount;
      }
      n.zIndex = x;
      if (parent)
        ui_place(parent, n, [parent.children indexOfObjectIdenticalTo:n]);
    }
    break;
  case AM_PROP_CHECKED:
    if (n.kind == AM_VIEW_TOGGLE) {
      n.committedChecked = x != 0;
      AMUIKitViewController *vc = VC(c);
      BOOL wasSuppressed = vc.suppressCallbacks;
      vc.suppressCallbacks = YES;
      [(UISwitch *)v setOn:n.committedChecked animated:NO];
      vc.suppressCallbacks = wasSuppressed;
    }
    break;
  case AM_PROP_ENABLED:
    n.enabled = x != 0;
    if ([v isKindOfClass:UIControl.class])
      ((UIControl *)v).enabled = n.enabled &&
          (n.kind != AM_VIEW_TEXT_FIELD || n->_handlers[AM_EV_TEXT_CHANGE] != 0);
    else
      v.userInteractionEnabled = n.enabled;
    break;
  case AM_PROP_CLIP:
    v.clipsToBounds = ([n.chromeRole isEqualToString:@"chrome:root"] ||
                       [n.chromeRole isEqualToString:@"chrome:nav"] ||
                       [n.chromeRole isEqualToString:@"chrome:tabbar"])
                          ? NO
                          : (x != 0);
    break;
  case AM_PROP_TEXT_REV:
    n.textRev = (uint32_t)x;
    n.pendingTextRev = (uint32_t)x;
    applyPendingText(VC(c), n);
    break;
  case AM_PROP_MAX_LINES:
    if (n.kind == AM_VIEW_TEXT)
      ((UILabel *)v).numberOfLines = x;
    break;
  case AM_PROP_TEXT_ALIGN: {
    NSTextAlignment a = x == 1   ? NSTextAlignmentCenter
                        : x == 2 ? NSTextAlignmentRight
                                 : NSTextAlignmentLeft;
    if (n.kind == AM_VIEW_TEXT)
      ((UILabel *)v).textAlignment = a;
    else if (n.kind == AM_VIEW_TEXT_FIELD)
      ((UITextField *)v).textAlignment = a;
    break;
  }
  case AM_PROP_SCROLL_CONTENT_H:
    if (n.kind == AM_VIEW_SCROLL_VIEW) {
      BOOL wasSuppressed = vc.suppressCallbacks;
      vc.suppressCallbacks = YES;
      n.contentHeight = x;
      ((UIScrollView *)v).contentSize = CGSizeMake(v.bounds.size.width, pt(x));
      vc.suppressCallbacks = wasSuppressed;
    }
    break;
  case AM_PROP_IMAGE_FIT:
    n.imageFit = x;
    n.hasImageFit = YES;
    if (n.kind == AM_VIEW_IMAGE && !n.isIcon) {
      UIImageView *iv = (UIImageView *)v;
      iv.contentMode = (x == 1) ? UIViewContentModeScaleAspectFill
                       : (x == 2) ? UIViewContentModeScaleToFill
                                  : UIViewContentModeScaleAspectFit;
    }
    break;
  case AM_PROP_SCALE_Q8:
    n.scaleQ8 = x;
    applyTransform(vc, n);
    break;
  case AM_PROP_TRANSLATE_X_Q4:
    n.translateXQ4 = x;
    applyTransform(vc, n);
    break;
  case AM_PROP_TRANSLATE_Y_Q4:
    n.translateYQ4 = x;
    applyTransform(vc, n);
    break;
  case AM_PROP_ROTATE_Q4:
    n.rotateQ4 = x;
    applyTransform(vc, n);
    break;
  case AM_PROP_ANIM_DURATION_MS:
    n.animDurationMs = x;
    break;
  case AM_PROP_ANIM_CURVE:
    n.animCurve = x;
    break;
  case AM_PROP_SHEET_DETENT:
    n.sheetDetent = x;
    break;
  case AM_PROP_NAV_TRANSITION:
    n.navTransition = (uint8_t)x;
    break;
  case AM_PROP_REFRESHING:
    if (n.refreshControl) {
      if (x != 0) [n.refreshControl beginRefreshing];
      else [n.refreshControl endRefreshing];
    }
    break;
  case AM_PROP_A11Y_TRAITS:
    n.a11yTraitsMask = (uint32_t)x;
    {
      UIAccessibilityTraits traits = v.accessibilityTraits;
      if (x & 1) traits |= UIAccessibilityTraitHeader;
      else traits &= ~UIAccessibilityTraitHeader;
      if (x & 2) traits |= UIAccessibilityTraitSelected;
      else traits &= ~UIAccessibilityTraitSelected;
      v.accessibilityTraits = traits;
      BOOL hidden = (x & 4) != 0;
      v.accessibilityElementsHidden = hidden;
      if (hidden) v.isAccessibilityElement = NO;
    }
    break;
  default:
    break;
  }
  return AM_OK;
}
static NSString *S(const uint8_t *s, uint16_t n) {
  if (!n)
    return @"";
  return [[NSString alloc] initWithBytes:s
                                  length:n
                                encoding:NSUTF8StringEncoding]
             ?: @"";
}
static int ui_str(void *c, uint32_t id, uint16_t p, const uint8_t *s,
                  uint16_t z) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n)
    return AM_ERR_INVALID;
  NSString *x = S(s, z);
  if (p == AM_PROP_TEXT) {
    if (n.kind == AM_VIEW_TEXT) {
      UILabel *lbl = (UILabel *)n.view;
      if (!lbl.text || ![lbl.text isEqualToString:x])
        lbl.text = x;
    } else if (n.kind == AM_VIEW_BUTTON)
      [(UIButton *)n.view setTitle:x forState:UIControlStateNormal];
    else if (n.kind == AM_VIEW_TEXT_FIELD) {
      n.pendingText = x;
      applyPendingText(vc, n);
    }
  } else if (p == AM_PROP_PLACEHOLDER && n.kind == AM_VIEW_TEXT_FIELD)
    ((UITextField *)n.view).placeholder = x;
  else if (p == AM_PROP_ASSET_ID && n.kind == AM_VIEW_IMAGE) {
    UIImageView *iv = (UIImageView *)n.view;
    if ([x hasPrefix:@"icon:"]) {
      n.isIcon = YES;
      NSString *sf = sfSymbolForIcon([x substringFromIndex:5]);
      CGFloat symPt = [n.chromeRole isEqualToString:@"chrome:heart_burst"] ? 68.0 : 20.0;
      UIImageSymbolWeight symW = ([sf hasSuffix:@".fill"] ? UIImageSymbolWeightSemibold
                                                          : UIImageSymbolWeightMedium);
      NSString *sfKey = [NSString stringWithFormat:@"sf:%@:%.0f:%ld", sf, symPt, (long)symW];
      UIImage *tmpl = [photoAssetCache() objectForKey:sfKey];
      if (!tmpl) {
        UIImageSymbolConfiguration *cfg =
            [UIImageSymbolConfiguration configurationWithPointSize:symPt weight:symW];
        UIImage *sym = [UIImage systemImageNamed:sf withConfiguration:cfg];
        tmpl = [sym imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        if (tmpl) [photoAssetCache() setObject:tmpl forKey:sfKey];
      }
      if (iv.image != tmpl) iv.image = tmpl;
      iv.contentMode = UIViewContentModeScaleAspectFit;
      iv.clipsToBounds = NO;
      iv.tintColor = n.hasFgColor ? n.fgColor : UIColor.labelColor;
    } else {
      n.isIcon = NO;
      iv.contentMode = !n.hasImageFit     ? UIViewContentModeScaleAspectFill
                       : (n.imageFit == 1) ? UIViewContentModeScaleAspectFill
                       : (n.imageFit == 2) ? UIViewContentModeScaleToFill
                                           : UIViewContentModeScaleAspectFit;
      iv.clipsToBounds = YES;
      iv.tintColor = nil;
      UIImage *im = [photoAssetCache() objectForKey:x];
      if (!im) {
        im = [UIImage imageNamed:x];
        if (!im) {
          NSString *bp = [[NSBundle mainBundle] pathForResource:x ofType:@"jpg"];
          if (!bp) bp = [[NSBundle mainBundle] pathForResource:x ofType:@"png"];
          if (bp) im = [UIImage imageWithContentsOfFile:bp];
        }
        if (im) [photoAssetCache() setObject:im forKey:x];
      }
      iv.image = im;
    }
  } else if (p == AM_PROP_IMAGE_PLACEHOLDER && n.kind == AM_VIEW_IMAGE) {
    n.imagePlaceholder = x;
    UIImageView *iv = (UIImageView *)n.view;
    if (!iv.image && x.length) {
      UIImage *ph = [photoAssetCache() objectForKey:x];
      if (!ph) {
        NSString *bp = [[NSBundle mainBundle] pathForResource:x ofType:@"jpg"];
        if (!bp) bp = [[NSBundle mainBundle] pathForResource:x ofType:@"png"];
        if (bp) ph = [UIImage imageWithContentsOfFile:bp];
        if (ph) [photoAssetCache() setObject:ph forKey:x];
      }
      if (ph) iv.image = ph;
    }
  } else if (p == AM_PROP_IMAGE_URI && n.kind == AM_VIEW_IMAGE) {
    if (n.imageTask) { [n.imageTask cancel]; n.imageTask = nil; }
    n.imageUri = x;
    n.imageRequestGen = ++vc.nextImageReqGen;
    UIImageView *iv = (UIImageView *)n.view;
    NSData *ud = [x dataUsingEncoding:NSUTF8StringEncoding];
    if (!ud || !am_ios_valid_image_uri(ud.bytes, ud.length)) {
      iv.image = n.imagePlaceholder.length ? [photoAssetCache() objectForKey:n.imagePlaceholder] : nil;
      return AM_OK;
    }
    if ([x hasPrefix:@"bundle://"]) {
      NSString *bid = [x substringFromIndex:9];
      UIImage *im = [photoAssetCache() objectForKey:bid];
      if (!im) {
        NSString *bp = [[NSBundle mainBundle] pathForResource:bid ofType:@"jpg"];
        if (!bp) bp = [[NSBundle mainBundle] pathForResource:bid ofType:@"png"];
        if (bp) im = [UIImage imageWithContentsOfFile:bp];
        if (im) [photoAssetCache() setObject:im forKey:bid];
      }
      iv.image = im;
      return AM_OK;
    }
    UIImage *cached = [photoAssetCache() objectForKey:x];
    if (cached) { iv.image = cached; return AM_OK; }
    NSURL *url = [NSURL URLWithString:x];
    if (!url.host || !vc.allowedImageHostSet || ![vc.allowedImageHostSet containsObject:url.host]) {
      iv.image = n.imagePlaceholder.length ? [photoAssetCache() objectForKey:n.imagePlaceholder] : nil;
      return AM_OK;
    }
    if (!vc.imageSession) {
      NSURLSessionConfiguration *sc = [NSURLSessionConfiguration ephemeralSessionConfiguration];
      sc.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyNever;
      sc.URLCache = nil;
      vc.imageSession = [NSURLSession sessionWithConfiguration:sc];
    }
    uint64_t reqGen = n.imageRequestGen;
    __weak AMUIKitViewController *wvc = vc;
    __weak AMUIKitNode *wn = n;
    NSURLSessionDataTask *task = [vc.imageSession dataTaskWithURL:url
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
          (void)resp;
          if (err || !data || data.length == 0 || data.length > (4U * 1024U * 1024U)) return;
          UIImage *decoded = [UIImage imageWithData:data];
          if (!decoded) return;
          [photoAssetCache() setObject:decoded forKey:x cost:(NSUInteger)(decoded.size.width * decoded.size.height * 4)];
          dispatch_async(dispatch_get_main_queue(), ^{
            AMUIKitViewController *svc = wvc;
            AMUIKitNode *sn = wn;
            if (!svc || !sn || sn.imageRequestGen != reqGen) return;
            ((UIImageView *)sn.view).image = decoded;
          });
        }];
    n.imageTask = task;
    [task resume];
  } else if (p == AM_PROP_A11Y_LABEL)
    n.view.accessibilityLabel = x;
  else if (p == AM_PROP_A11Y_ROLE) {
    if ([x hasPrefix:@"chrome:"]) {
      applyChromeRole(vc, n, x);
    } else {
      UIAccessibilityTraits t = UIAccessibilityTraitNone;
      if ([x isEqualToString:@"button"]) t = UIAccessibilityTraitButton;
      else if ([x isEqualToString:@"image"]) t = UIAccessibilityTraitImage;
      else if ([x isEqualToString:@"header"]) t = UIAccessibilityTraitHeader;
      else if ([x isEqualToString:@"link"]) t = UIAccessibilityTraitLink;
      else if ([x isEqualToString:@"text"]) t = UIAccessibilityTraitStaticText;
      else if ([x isEqualToString:@"progress"] || [x isEqualToString:@"progressbar"])
        t = UIAccessibilityTraitUpdatesFrequently;
      if (n.a11yTraitsMask & 1) t |= UIAccessibilityTraitHeader;
      if (n.a11yTraitsMask & 2) t |= UIAccessibilityTraitSelected;
      n.view.accessibilityTraits = t;
    }
  }
  else if (p == AM_PROP_TEST_ID)
    n.view.accessibilityIdentifier = x;
  else if (p == AM_PROP_NATIVE_KIND && n.kind == AM_VIEW_NATIVE) {
    n.nativeKind = x;
    mountNativeHostedViewIfReady(vc, n);
  } else if (p == AM_PROP_NATIVE_CONFIG && n.kind == AM_VIEW_NATIVE) {
    n.nativeConfig = x;
    if (n.nativeMounted && n.nativeHostedView && n.nativeKind) {
      AMUIKitNativeFactory *f = vc.nativeViewFactories[n.nativeKind];
      if (f && f.updateBlock) {
        @try {
          f.updateBlock(n.nativeHostedView, x);
        } @catch (NSException *ex) {
          (void)ex;
          destroyNativeHostedView(vc, n);
        }
      }
    }
  }
  return AM_OK;
}
static int ui_unset(void *c, uint32_t id, uint16_t p) {
  if (am_profile_prop_i32_admitted(AM_PROFILE_UI_V1, p))
    return ui_i32(c, id, p, am_prop_i32_default(p));
  static const uint8_t e[1] = {0};
  return ui_str(c, id, p, e, 0);
}
static int ui_bind(void *c, uint32_t id, uint8_t ev, uint32_t hd, uint32_t ep,
                   uint64_t incarnation, uint32_t gen, uint32_t jump) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n || !am_profile_event_admitted(AM_PROFILE_UI_V1, ev))
    return AM_ERR_INVALID;
  if (ev == AM_EV_NATIVE_EVENT && n->_handlers[ev] != hd)
    n.bindGen += 1;
  n->_handlers[ev] = hd;
  n->_epochs[ev] = ep;
  if (ev == AM_EV_SCROLL) {
    n.bindIncarnation = incarnation;
    n.scrollGen = gen;
    n.jumpSeq = jump;
  }
  if (ev == AM_EV_TAP) {
    if (n.kind == AM_VIEW_BUTTON) {
      UIButton *b = (UIButton *)n.view;
      [b removeTarget:vc
                    action:@selector(buttonTap:)
          forControlEvents:UIControlEventTouchUpInside];
      if (hd)
        [b addTarget:vc
                      action:@selector(buttonTap:)
            forControlEvents:UIControlEventTouchUpInside];
    } else if (supportsGestureTap(n.kind)) {
      if (n.tapGesture) {
        [n.view removeGestureRecognizer:n.tapGesture];
        n.tapGesture = nil;
      }
      if (hd) {
        n.tapGesture = [[UITapGestureRecognizer alloc]
            initWithTarget:vc
                    action:@selector(gestureTap:)];
        if (n.doubleTapGesture)
          [n.tapGesture requireGestureRecognizerToFail:n.doubleTapGesture];
        n.view.userInteractionEnabled = n.enabled;
        [n.view addGestureRecognizer:n.tapGesture];
      }
    }
  } else if (ev == AM_EV_DOUBLE_TAP) {
    if (n.doubleTapGesture) {
      [n.view removeGestureRecognizer:n.doubleTapGesture];
      n.doubleTapGesture = nil;
    }
    if (hd) {
      n.doubleTapGesture = [[UITapGestureRecognizer alloc]
          initWithTarget:vc
                  action:@selector(gestureDoubleTap:)];
      n.doubleTapGesture.numberOfTapsRequired = 2;
      if (n.tapGesture)
        [n.tapGesture requireGestureRecognizerToFail:n.doubleTapGesture];
      n.view.userInteractionEnabled = n.enabled;
      [n.view addGestureRecognizer:n.doubleTapGesture];
    }
  } else if (ev == AM_EV_PINCH) {
    if (n.pinchGesture) {
      [n.view removeGestureRecognizer:n.pinchGesture];
      n.pinchGesture = nil;
    }
    if (hd) {
      n.pinchGesture = [[UIPinchGestureRecognizer alloc]
          initWithTarget:vc
                  action:@selector(gesturePinch:)];
      n.view.userInteractionEnabled = n.enabled;
      [n.view addGestureRecognizer:n.pinchGesture];
    }
  } else if (ev == AM_EV_PAN) {
    if (n.panGesture) {
      [n.view removeGestureRecognizer:n.panGesture];
      n.panGesture = nil;
    }
    if (hd) {
      n.panGesture = [[UIPanGestureRecognizer alloc]
          initWithTarget:vc
                  action:@selector(gesturePan:)];
      n.view.userInteractionEnabled = n.enabled;
      [n.view addGestureRecognizer:n.panGesture];
    }
  } else if (ev == AM_EV_LONG_PRESS) {
    if (n.longPressGesture) {
      [n.view removeGestureRecognizer:n.longPressGesture];
      n.longPressGesture = nil;
    }
    if (hd) {
      UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc]
          initWithTarget:vc action:@selector(gestureLongPress:)];
      lp.minimumPressDuration = 0.5;
      lp.allowableMovement = 8.0;
      n.longPressGesture = lp;
      n.view.userInteractionEnabled = n.enabled;
      [n.view addGestureRecognizer:lp];
    }
  } else if (ev == AM_EV_SWIPE) {
    for (UISwipeGestureRecognizer *sg in n.swipeGestures) [n.view removeGestureRecognizer:sg];
    n.swipeGestures = nil;
    if (hd) {
      NSMutableArray<UISwipeGestureRecognizer *> *arr = [NSMutableArray arrayWithCapacity:4];
      UISwipeGestureRecognizerDirection dirs[4] = {
        UISwipeGestureRecognizerDirectionLeft, UISwipeGestureRecognizerDirectionRight,
        UISwipeGestureRecognizerDirectionUp, UISwipeGestureRecognizerDirectionDown
      };
      for (int di = 0; di < 4; di++) {
        UISwipeGestureRecognizer *sg = [[UISwipeGestureRecognizer alloc]
            initWithTarget:vc action:@selector(gestureSwipe:)];
        sg.direction = dirs[di];
        [n.view addGestureRecognizer:sg];
        [arr addObject:sg];
      }
      n.swipeGestures = arr;
      n.view.userInteractionEnabled = n.enabled;
    }
  } else if (ev == AM_EV_REFRESH && (n.kind == AM_VIEW_SCROLL_VIEW || n.kind == AM_VIEW_LAZY_LIST)) {
    UIScrollView *sv = (UIScrollView *)n.view;
    if (hd) {
      if (!n.refreshControl) {
        UIRefreshControl *rc = [[UIRefreshControl alloc] init];
        [rc addTarget:vc action:@selector(refreshTriggered:) forControlEvents:UIControlEventValueChanged];
        n.refreshControl = rc;
        sv.refreshControl = rc;
      }
    } else if (n.refreshControl) {
      [n.refreshControl endRefreshing];
      sv.refreshControl = nil;
      n.refreshControl = nil;
    }
  }
  if (ev == AM_EV_TEXT_CHANGE && n.kind == AM_VIEW_TEXT_FIELD)
    ((UITextField *)n.view).enabled = n.enabled && hd != 0;
  return AM_OK;
}
static int ui_tap(void *c, uint32_t id, uint32_t hd, uint32_t ep) {
  return ui_bind(c, id, AM_EV_TAP, hd, ep, 0, 0, 0);
}
static AMUIKitDismissControl *dismissControl(AMUIKitViewController *vc,
                                             const AmIosPresentation *entry,
                                             uint32_t depth,
                                             NSString *title) {
  AMUIKitDismissControl *button =
      [[AMUIKitDismissControl alloc] initWithFrame:CGRectZero];
  [button setTitleColor:vc.view.tintColor forState:UIControlStateNormal];
  button.screenId = entry->screen_id;
  button.resultingDepth = depth;
  [button setTitle:title forState:UIControlStateNormal];
  [button addTarget:vc
                action:@selector(dismissPresentation:)
      forControlEvents:UIControlEventTouchUpInside];
  return button;
}

/* Keep chrome outside the clipped body. The outer scroll view exposes
 * overflow without changing the engine's viewport for any nested list. */
static void attachPresentedBody(AMUIKitViewController *vc, AMUIKitNode *n,
                                UIView *card, CGFloat top, CGFloat bottom) {
  CGRect bounds = card.bounds;
  UIScrollView *body = [[UIScrollView alloc] initWithFrame:CGRectMake(
      0, top, bounds.size.width, MAX(0, bounds.size.height - top - bottom))];
  body.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
  body.scrollsToTop = NO;
  body.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                          UIViewAutoresizingFlexibleHeight;
  body.clipsToBounds = YES;
  [card addSubview:body];
  n.presentationContent = body;
  [body addSubview:n.view];
  applyFrame(vc, n);
}

static BOOL nodeHasChromeNav(AMUIKitNode *n) {
  if (!n) return NO;
  if ([n.chromeRole isEqualToString:@"chrome:nav"]) return YES;
  for (AMUIKitNode *c in n.children) {
    if ([c.chromeRole isEqualToString:@"chrome:nav"]) return YES;
  }
  return NO;
}

static void animateNavPush(UIView *entering, UIView *underlay, uint8_t tx, CGFloat width) {
  if (tx == 0 || UIAccessibilityIsReduceMotionEnabled()) return;
  if (tx == 1) {
    entering.alpha = 0.0;
    [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionCurveEaseOut
                     animations:^{ entering.alpha = 1.0; } completion:nil];
    return;
  }
  entering.transform = CGAffineTransformMakeTranslation(width, 0);
  entering.layer.shadowColor = UIColor.blackColor.CGColor;
  entering.layer.shadowOpacity = 0.32f;
  entering.layer.shadowRadius = 16.0;
  entering.layer.shadowOffset = CGSizeMake(-6.0, 0);
  UISpringTimingParameters *tp = [[UISpringTimingParameters alloc] initWithDampingRatio:0.92 initialVelocity:CGVectorMake(0, 0)];
  UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:0.34 timingParameters:tp];
  [anim addAnimations:^{
    entering.transform = CGAffineTransformIdentity;
    if (underlay) underlay.transform = CGAffineTransformMakeTranslation(-width * 0.24, 0);
  }];
  [anim startAnimation];
}

static void animateNavPop(UIView *hostView, UIView *departing, UIView *underlay, uint8_t tx, CGFloat width) {
  if (!hostView || !departing || tx == 0 || UIAccessibilityIsReduceMotionEnabled()) {
    if (underlay) underlay.transform = CGAffineTransformIdentity;
    return;
  }
  UIView *snap = [departing snapshotViewAfterScreenUpdates:NO];
  if (!snap) {
    if (underlay) underlay.transform = CGAffineTransformIdentity;
    return;
  }
  snap.frame = departing.frame;
  snap.userInteractionEnabled = NO;
  snap.accessibilityElementsHidden = YES;
  [hostView addSubview:snap];
  if (underlay && tx == 2) underlay.transform = CGAffineTransformMakeTranslation(-width * 0.24, 0);
  UISpringTimingParameters *tp = [[UISpringTimingParameters alloc] initWithDampingRatio:0.94 initialVelocity:CGVectorMake(0, 0)];
  UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:0.30 timingParameters:tp];
  [anim addAnimations:^{
    if (tx == 1) snap.alpha = 0.0;
    else snap.transform = CGAffineTransformMakeTranslation(width, 0);
    if (underlay) underlay.transform = CGAffineTransformIdentity;
  }];
  [anim addCompletion:^(UIViewAnimatingPosition pos) {
    (void)pos;
    [snap removeFromSuperview];
  }];
  [anim startAnimation];
}

static int ui_present(void *c, const AmIosPresentation *es, uint8_t depth,
                      uint32_t ep) {
  AMUIKitViewController *vc = VC(c);
  NSUInteger oldNavCount = vc.modalViews.count;
  UIView *prevTop = oldNavCount > 0 ? vc.modalViews.lastObject : nil;
  uint8_t prevTopTx = prevTop ? (uint8_t)prevTop.tag : 0;
  NSArray<NSNumber *> *oldIds = [vc.modalScreenIds copy];
  BOOL samePrefix = (depth >= oldNavCount && oldNavCount > 0);
  if (samePrefix) {
    for (NSUInteger i = 0; i < oldNavCount; i++) {
      if (oldIds[i].unsignedIntValue != es[i].screen_id || es[i].pres_kind != AM_PRES_NAV) {
        samePrefix = NO;
        break;
      }
    }
  }
  /* Fast path: identical AM_PRES_NAV stack prefix preserves existing overlays in place
   * so likes/comments/scroll never flash, and animates only newly pushed nav screens. */
  if (samePrefix && vc.presentedSheets.count == 0) {
    BOOL allNav = YES;
    for (uint32_t i = 0; i < depth; i++) {
      if (es[i].pres_kind != AM_PRES_NAV) { allNav = NO; break; }
    }
    if (allNav) {
      for (uint32_t i = (uint32_t)oldNavCount; i < depth; i++) {
        AMUIKitNode *n = N(vc, es[i].root_node_id);
        if (!n) return AM_ERR_INVALID;
        UIView *underlay = vc.modalViews.count > 0 ? vc.modalViews.lastObject : vc.rootNodeView;
        UIView *overlay = [[UIView alloc] initWithFrame:vc.view.bounds];
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        overlay.accessibilityViewIsModal = (i + 1U == depth);
        overlay.backgroundColor = UIColor.systemBackgroundColor;
        overlay.tag = n.navTransition;
        [overlay addSubview:n.view];
        applyFrame(vc, n);
        if (!nodeHasChromeNav(n)) {
          NSString *title = S(es[i].title_utf8, es[i].title_len);
          AMUIKitDismissControl *dismiss = dismissControl(vc, &es[i], i, @"Back");
          dismiss.viewEpoch = ep;
          UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, overlay.bounds.size.width, 56)];
          bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
          bar.backgroundColor = UIColor.secondarySystemBackgroundColor;
          UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(72, 0, MAX(0, bar.bounds.size.width - 144), 56)];
          label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
          label.textAlignment = NSTextAlignmentCenter;
          label.text = title;
          dismiss.frame = CGRectMake(8, 8, 64, 40);
          [bar addSubview:label];
          [bar addSubview:dismiss];
          [overlay addSubview:bar];
        }
        [vc.view addSubview:overlay];
        [vc.modalViews addObject:overlay];
        [vc.modalScreenIds addObject:@(es[i].screen_id)];
        animateNavPush(overlay, underlay, n.navTransition, vc.view.bounds.size.width);
      }
      for (NSUInteger i = 0; i < vc.modalViews.count; i++) {
        vc.modalViews[i].accessibilityViewIsModal = (i + 1U == vc.modalViews.count);
      }
      return AM_OK;
    }
  }
  /* Pop path: strict prefix pop of AM_PRES_NAV stack -> snapshot & slide departing screen out! */
  BOOL isNavPop = (oldNavCount > depth && vc.presentedSheets.count == 0);
  if (isNavPop) {
    for (uint32_t i = 0; i < depth; i++) {
      if (oldIds[i].unsignedIntValue != es[i].screen_id || es[i].pres_kind != AM_PRES_NAV) {
        isNavPop = NO;
        break;
      }
    }
  }
  if (isNavPop && prevTop) {
    UIView *underlay = depth > 0 ? vc.modalViews[depth - 1] : vc.rootNodeView;
    animateNavPop(vc.view, prevTop, underlay, prevTopTx, vc.view.bounds.size.width);
    while (vc.modalViews.count > depth) {
      [vc.modalViews.lastObject removeFromSuperview];
      [vc.modalViews removeLastObject];
      [vc.modalScreenIds removeLastObject];
    }
    if (vc.modalViews.count > 0) vc.modalViews.lastObject.accessibilityViewIsModal = YES;
    return AM_OK;
  }

  for (AMUIKitSheetController *sc in vc.presentedSheets) {
    if (sc.presentingViewController) [sc dismissViewControllerAnimated:NO completion:nil];
  }
  [vc.presentedSheets removeAllObjects];
  for (UIView *v in vc.modalViews)
    [v removeFromSuperview];
  [vc.modalViews removeAllObjects];
  [vc.modalScreenIds removeAllObjects];
  if (vc.rootNodeView) vc.rootNodeView.transform = CGAffineTransformIdentity;
  for (uint32_t i = 0; i < depth; i++) {
    AMUIKitNode *n = N(vc, es[i].root_node_id);
    if (!n)
      return AM_ERR_INVALID;
    UIView *overlay = [[UIView alloc] initWithFrame:vc.view.bounds];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                               UIViewAutoresizingFlexibleHeight;
    overlay.accessibilityViewIsModal = i + 1U == depth;
    NSString *title = S(es[i].title_utf8, es[i].title_len);
    AMUIKitDismissControl *dismiss =
        dismissControl(vc, &es[i], i, @"Dismiss");
    dismiss.viewEpoch = ep;

    if (es[i].pres_kind == AM_PRES_NAV) {
      overlay.backgroundColor = UIColor.systemBackgroundColor;
      overlay.tag = n.navTransition;
      [overlay addSubview:n.view];
      applyFrame(vc, n);
      if (!nodeHasChromeNav(n)) {
        UIView *bar = [[UIView alloc]
            initWithFrame:CGRectMake(0, 0, overlay.bounds.size.width, 56)];
        bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        bar.backgroundColor = UIColor.secondarySystemBackgroundColor;
        UILabel *label = [[UILabel alloc]
            initWithFrame:CGRectMake(72, 0, MAX(0, bar.bounds.size.width - 144),
                                     56)];
        label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        label.textAlignment = NSTextAlignmentCenter;
        label.text = title;
        dismiss.frame = CGRectMake(8, 8, 64, 40);
        [dismiss setTitle:@"Back" forState:UIControlStateNormal];
        [bar addSubview:label];
        [bar addSubview:dismiss];
        [overlay addSubview:bar];
      }
      if (oldNavCount == 0 && i + 1U == depth) {
        UIView *underlay = i > 0 ? vc.modalViews.lastObject : vc.rootNodeView;
        animateNavPush(overlay, underlay, n.navTransition, vc.view.bounds.size.width);
      }
    } else if (es[i].pres_kind == AM_PRES_SHEET) {
      /* On iOS 16+ with an attached window under AM_PROFILE_UI_V1, present a
       * native UISheetPresentationController (custom detent + dismiss guard).
       * Pre-iOS-16 or pre-window-attachment frames fall through to the overlay
       * sheet container below so presentation state stays deterministic. */
      if (vc.uiProfile == AM_PROFILE_UI_V1 && vc.viewIfLoaded.window != nil) {
        if (@available(iOS 16.0, *)) {
          AMUIKitSheetController *sc = [[AMUIKitSheetController alloc] init];
          sc.hostVC = vc;
          sc.screenId = es[i].screen_id;
          sc.viewEpoch = ep;
          sc.resultingDepth = i;
          sc.modalPresentationStyle = UIModalPresentationPageSheet;
          sc.modalInPresentation = YES;
          sc.view.backgroundColor = UIColor.systemBackgroundColor;
          UIScrollView *body = [[UIScrollView alloc] initWithFrame:sc.view.bounds];
          body.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
          body.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
          [sc.view addSubview:body];
          sc.bodyScroll = body;
          n.presentationContent = body;
          [body addSubview:n.view];
          applyFrame(vc, n);
          UISheetPresentationController *sp = sc.sheetPresentationController;
          if (sp) {
            sp.delegate = sc;
            CGFloat largeH = MAX(120.0, n.layoutFrame.size.height);
            UISheetPresentationControllerDetent *largeDetent =
                [UISheetPresentationControllerDetent
                    customDetentWithIdentifier:@"alien.sheet.large"
                                      resolver:^CGFloat(id<UISheetPresentationControllerDetentResolutionContext> ctx) {
                                        return MIN(largeH, ctx.maximumDetentValue);
                                      }];
            UISheetPresentationControllerDetent *medDetent =
                [UISheetPresentationControllerDetent mediumDetent];
            if (n.sheetDetent == AM_SHEET_DETENT_MEDIUM) {
              sp.detents = @[medDetent];
            } else if (n.sheetDetent == AM_SHEET_DETENT_MEDIUM_AND_LARGE) {
              sp.detents = @[medDetent, largeDetent];
              sp.selectedDetentIdentifier = UISheetPresentationControllerDetentIdentifierMedium;
            } else {
              sp.detents = @[largeDetent];
            }
            sp.prefersGrabberVisible = YES;
          }
          UIViewController *presenter = vc;
          while (presenter.presentedViewController) presenter = presenter.presentedViewController;
          [presenter presentViewController:sc animated:YES completion:nil];
          [vc.presentedSheets addObject:sc];
          [vc.modalScreenIds addObject:@(es[i].screen_id)];
          continue;
        }
      }
      overlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
      AMUIKitDismissControl *backdrop =
          dismissControl(vc, &es[i], i, @"");
      backdrop.viewEpoch = ep;
      backdrop.frame = overlay.bounds;
      backdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                                  UIViewAutoresizingFlexibleHeight;
      [overlay addSubview:backdrop];
      UIView *card = [[UIView alloc]
          initWithFrame:CGRectInset(overlay.bounds, 20, 48)];
      card.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                              UIViewAutoresizingFlexibleHeight;
      card.backgroundColor = UIColor.systemBackgroundColor;
      card.layer.cornerRadius = 16;
      UILabel *label = [[UILabel alloc]
          initWithFrame:CGRectMake(20, 8, MAX(0, card.bounds.size.width - 100),
                                   44)];
      label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
      label.text = title;
      dismiss.frame = CGRectMake(MAX(0, card.bounds.size.width - 80), 8, 72, 44);
      dismiss.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
      attachPresentedBody(vc, n, card, 56, 0);
      [card addSubview:label];
      [card addSubview:dismiss];
      [overlay addSubview:card];
    } else if (es[i].pres_kind == AM_PRES_ALERT) {
      overlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
      AMUIKitDismissControl *backdrop =
          dismissControl(vc, &es[i], i, @"");
      backdrop.viewEpoch = ep;
      backdrop.frame = overlay.bounds;
      backdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                                  UIViewAutoresizingFlexibleHeight;
      [overlay addSubview:backdrop];
      CGFloat width = MIN(320, MAX(200, overlay.bounds.size.width - 48));
      UIView *card = [[UIView alloc]
          initWithFrame:CGRectMake((overlay.bounds.size.width - width) / 2,
                                   (overlay.bounds.size.height - 240) / 2,
                                   width, 240)];
      card.autoresizingMask = UIViewAutoresizingFlexibleTopMargin |
                              UIViewAutoresizingFlexibleBottomMargin |
                              UIViewAutoresizingFlexibleLeftMargin |
                              UIViewAutoresizingFlexibleRightMargin;
      card.backgroundColor = UIColor.systemBackgroundColor;
      card.layer.cornerRadius = 14;
      UILabel *label = [[UILabel alloc]
          initWithFrame:CGRectMake(20, 12, width - 40, 44)];
      label.textAlignment = NSTextAlignmentCenter;
      label.text = title;
      dismiss.frame = CGRectMake(20, 188, width - 40, 40);
      attachPresentedBody(vc, n, card, 56, 52);
      [card addSubview:label];
      [card addSubview:dismiss];
      [overlay addSubview:card];
    } else {
      return AM_ERR_INVALID;
    }
    [vc.view addSubview:overlay];
    [vc.modalViews addObject:overlay];
    [vc.modalScreenIds addObject:@(es[i].screen_id)];
  }
  return AM_OK;
}
/* Only discontinuities may stop native motion. Cancel while delegate
 * callbacks are suppressed, then change the physical projection. */
static void stopNativeScroll(UIScrollView *s) {
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 170400
  if (@available(iOS 17.4, *)) {
    [s stopScrollingAndZooming];
    return;
  }
#endif
  if (s.scrollEnabled) {
    s.scrollEnabled = NO;
    s.scrollEnabled = YES;
  }
}

static CGPoint physicalOffset(AMUIKitNode *n, UIScrollView *s, int64_t y) {
  CGFloat maxY = MAX(0, s.contentSize.height - s.bounds.size.height);
  CGFloat offset = n.scrollParked ? 0 : (CGFloat)(y - n.logicalBase) / 16.0;
  return CGPointMake(0, MIN(maxY, MAX(0, offset)));
}

static BOOL windowCoversNativeOffset(UIScrollView *s, const AmIosListWindow *w,
                                     int64_t surface, int32_t viewport) {
  int64_t y = am_clamp_i64(w->logical_base_y_q4 + q4(s.contentOffset.y),
      0, MAX(INT64_C(0), w->content_h_q4 - viewport));
  int64_t span = (int64_t)(w->end_idx - w->first_idx) * w->item_h_q4;
  return am_lazy_is_viewport_covered(y, w->content_h_q4, viewport,
      w->logical_base_y_q4, surface, w->window_origin_y_q4, span);
}

static int ui_window(void *c, uint32_t id, const AmIosListWindow *w) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n || n.kind != AM_VIEW_LAZY_LIST)
    return AM_ERR_INVALID;
  UIScrollView *s = (UIScrollView *)n.view;
  int32_t viewport = q4(s.bounds.size.height);
  BOOL parked = viewport <= 0;
  /* Use the same scale as validation, even for detached presentation roots. */
  int64_t surface = am_lazy_phys_surface_q4(vc.displayScaleQ4);
  CGSize size = CGSizeMake(s.bounds.size.width,
      pt((int32_t)MIN(surface, w->content_h_q4)));
  BOOL reanchor = n.scrollParked != parked ||
      n.logicalBase != w->logical_base_y_q4 || n.windowJumpSeq != w->jump_seq ||
      !CGSizeEqualToSize(s.contentSize, size) ||
      (parked ? !CGPointEqualToPoint(s.contentOffset, CGPointZero)
              : !windowCoversNativeOffset(s, w, surface, viewport));
  n.scrollParked = parked;
  n.logicalBase = w->logical_base_y_q4;
  n.contentHeight = w->content_h_q4;
  n.listId = w->list_id;
  n.bindIncarnation = w->bind_incarnation;
  n.scrollGen = w->scroll_gen;
  n.jumpSeq = w->jump_seq;
  n.windowJumpSeq = w->jump_seq;
  n.committedScrollY = w->restore_scroll_y_q4;
  if (reanchor) {
    BOOL wasSuppressed = vc.suppressCallbacks;
    vc.suppressCallbacks = YES;
    stopNativeScroll(s);
    if (!CGSizeEqualToSize(s.contentSize, size))
      s.contentSize = size;
    [s setContentOffset:physicalOffset(n, s, n.committedScrollY) animated:NO];
    vc.suppressCallbacks = wasSuppressed;
  }
  if (parked)
    return AM_OK;
  __weak AMUIKitViewController *weakVC = vc;
  __weak AMUIKitNode *weakNode = n;
  dispatch_async(dispatch_get_main_queue(), ^{
    [weakVC retryPendingScrollForNode:weakNode];
  });
  return AM_OK;
}
static int ui_scroll(void *c, uint32_t id, int64_t y, uint32_t seq,
                     uint64_t incarnation, bool restore) {
  (void)restore;
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n || ![n.view isKindOfClass:UIScrollView.class])
    return AM_ERR_INVALID;
  UIScrollView *s = (UIScrollView *)n.view;
  BOOL wasSuppressed = vc.suppressCallbacks;
  vc.suppressCallbacks = YES;
  n.committedScrollY = y;
  n.jumpSeq = seq;
  n.bindIncarnation = incarnation;
  if (n.kind == AM_VIEW_LAZY_LIST && q4(s.bounds.size.height) <= 0)
    n.scrollParked = YES;
  stopNativeScroll(s);
  [s setContentOffset:physicalOffset(n, s, y) animated:NO];
  vc.suppressCallbacks = wasSuppressed;
  return AM_OK;
}
/* Pack (fid,fw,fs) into a single 64-bit key. fid and fw are 16-bit; fs is
 * 32-bit, so the tuple fits with zero collisions. */
static NSNumber *measureAttrKey(uint16_t fid, uint16_t fw, int32_t fs) {
  uint64_t k = ((uint64_t)fid << 48) | ((uint64_t)fw << 32) | (uint32_t)fs;
  return @(k);
}

/* Build or reuse the cached (font, attributes-dict) bag for one
 * (fid,fw,fs) tuple. Called exclusively from ui_measure which runs on the
 * owner (main) thread; NSCache is internally synchronized, but we never
 * race the lookup+insert against a concurrent flush because flushing is
 * also main-thread-only. */
static NSDictionary<NSAttributedStringKey, id> *
measureAttrsFor(AMUIKitViewController *vc, uint16_t fid, uint16_t fw,
                int32_t fs) {
  NSCache<NSNumber *, NSDictionary<NSAttributedStringKey, id> *> *cache =
      vc.measureAttrCache;
  NSNumber *key = measureAttrKey(fid, fw, fs);
  NSDictionary<NSAttributedStringKey, id> *attrs = [cache objectForKey:key];
  if (attrs)
    return attrs;
  CGFloat scaled =
      [[UIFontMetrics defaultMetrics] scaledValueForValue:pt(fs)];
  UIFont *font = [UIFont systemFontOfSize:scaled weight:weight(fw)];
  attrs = @{NSFontAttributeName : font};
  [cache setObject:attrs forKey:key];
  return attrs;
}

static int ui_measure(void *c, uint16_t fid, uint16_t fw, int32_t fs,
                      int32_t mw, uint16_t ml, const uint8_t *s, uint16_t z,
                      int32_t *ow, int32_t *oh) {
  AMUIKitViewController *vc = VC(c);
  NSString *x = S(s, z);
  NSString *skey = nil;
  if (z <= 160U) {
    skey = [NSString stringWithFormat:@"%u:%u:%d:%d:%u:%@", fid, fw, fs, mw, ml, x];
    NSNumber *cached = [vc.measureSizeCache objectForKey:skey];
    if (cached) {
      uint64_t packed = cached.unsignedLongLongValue;
      *ow = (int32_t)(uint32_t)(packed >> 32);
      *oh = (int32_t)(uint32_t)(packed & 0xFFFFFFFFULL);
      return AM_OK;
    }
  }
  NSDictionary<NSAttributedStringKey, id> *attrs =
      measureAttrsFor(vc, fid, fw, fs);
  UIFont *font = attrs[NSFontAttributeName];
  CGRect r =
      [x boundingRectWithSize:CGSizeMake(MAX(1, pt(mw)), CGFLOAT_MAX)
                      options:NSStringDrawingUsesLineFragmentOrigin |
                              NSStringDrawingUsesFontLeading
                   attributes:attrs
                      context:nil];
  CGFloat lh = font.lineHeight;
  if (ml && r.size.height > lh * ml)
    r.size.height = lh * ml;
  int32_t rw = MIN(mw, q4(ceil(r.size.width)));
  int32_t rh = q4(ceil(r.size.height));
  *ow = rw;
  *oh = rh;
  if (skey) {
    uint64_t packed = ((uint64_t)(uint32_t)rw << 32) | (uint32_t)rh;
    [vc.measureSizeCache setObject:@(packed) forKey:skey];
  }
  return AM_OK;
}

AMUIKitOps am_uikit_host_ops(void) {
  AMUIKitOps o;
  am_memset(&o, 0, sizeof(o));
  o.reset_all = ui_reset;
  o.create_view = ui_create;
  o.destroy_view = ui_destroy;
  o.set_root = ui_root;
  o.insert_child = ui_insert;
  o.remove_child = ui_remove;
  o.move_child = ui_move;
  o.set_frame = ui_frame;
  o.set_prop_i32 = ui_i32;
  o.set_prop_str = ui_str;
  o.unset_prop = ui_unset;
  o.bind_tap = ui_tap;
  o.measure_text = ui_measure;
  o.bind_event = ui_bind;
  o.present_stack = ui_present;
  o.list_window = ui_window;
  o.scroll_to = ui_scroll;
  return o;
}

@implementation AMUIKitViewController
- (instancetype)initWithPolicyMask:(uint32_t)mask {
  return [self initWithProfile:AM_PROFILE_LEGACY_V1 policyMask:mask slabConfig:&AM_SLAB_MAX];
}
- (instancetype)initWithPolicyMask:(uint32_t)mask
                        slabConfig:(const AmSlabConfig *)cfg {
  return [self initWithProfile:AM_PROFILE_LEGACY_V1 policyMask:mask slabConfig:cfg];
}
- (instancetype)initWithProfile:(uint32_t)profile
                     policyMask:(uint32_t)mask
                     slabConfig:(const AmSlabConfig *)cfg {
  if ((self = [super init])) {
    _uiProfile = profile;
    _modalViews = [NSMutableArray new];
    _modalScreenIds = [NSMutableArray new];
    _presentedSheets = [NSMutableArray new];
    _nativeViewFactories = [NSMutableDictionary new];
    _nativeEffectHandlers = [NSMutableDictionary new];
    _displayScaleQ4 = AM_SCALE_Q4_MIN;
    _measureAttrCache = [NSCache new];
    /* Bound the cached (fid,fw,fs) tuples. In practice feeds and chats
     * stay well under a few dozen distinct font variants; this matches
     * the per-view font attachment path and NSCache will also evict
     * automatically under memory pressure. */
    _measureAttrCache.countLimit = 128;
    _measureAttrCache.name = @"com.alien.touch.ui_measure.attrs";
    _measureSizeCache = [NSCache new];
    _measureSizeCache.countLimit = 256;
    _measureSizeCache.name = @"com.alien.touch.ui_measure.sizes";
    _boxPool = [NSMutableArray arrayWithCapacity:64];
    _labelPool = [NSMutableArray arrayWithCapacity:64];
    _imagePool = [NSMutableArray arrayWithCapacity:64];
    AMUIKitOps o = am_uikit_host_ops();
    const AmSlabConfig *effective = (cfg != NULL) ? cfg : &AM_SLAB_MAX;
    _alienHost = am_ios_host_create_with_config_profile(profile, mask, &o,
                                                        (__bridge void *)self, effective);
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(contentSizeCategoryDidChange:)
               name:UIContentSizeCategoryDidChangeNotification
             object:nil];
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(keyboardWillChangeFrame:)
               name:UIKeyboardWillChangeFrameNotification
             object:nil];
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(keyboardWillHide:)
               name:UIKeyboardWillHideNotification
             object:nil];
  }
  return self;
}
- (void)setAllowedImageHosts:(NSArray<NSString *> *)hosts {
  _allowedImageHostSet = hosts ? [NSSet setWithArray:hosts] : nil;
}
- (void)setAllowedDeepLinkHosts:(NSArray<NSString *> *)hosts {
  _allowedDeepLinkHostSet = hosts ? [NSSet setWithArray:hosts] : nil;
}
- (BOOL)handleDeepLinkURL:(NSURL *)url {
  if (!_alienHost || !url || ![url.scheme isEqualToString:@"https"]) return NO;
  if (!_allowedDeepLinkHostSet || !url.host || ![_allowedDeepLinkHostSet containsObject:url.host]) return NO;
  if (url.query.length > 0 || url.fragment.length > 0 || url.port != nil || url.user != nil) return NO;
  NSString *path = url.path.length > 0 ? url.path : @"/";
  NSData *d = [path dataUsingEncoding:NSUTF8StringEncoding];
  if (!d || d.length > UINT16_MAX || !am_ios_valid_deep_link_route(d.bytes, d.length)) return NO;
  int rc = am_ios_host_enqueue_deep_link(_alienHost, d.bytes, (uint16_t)d.length);
  if (rc != AM_OK) return NO;
  (void)am_ios_host_drain_deep_link(_alienHost, 0);
  [self dispatchCommittedEffects];
  return YES;
}
- (void)registerNativeViewKind:(NSString *)kind
                        create:(AMNativeViewCreateBlock)createBlock
                        update:(AMNativeViewUpdateBlock)updateBlock
                       destroy:(AMNativeViewDestroyBlock)destroyBlock {
  if (!kind.length || !createBlock) return;
  AMUIKitNativeFactory *f = [[AMUIKitNativeFactory alloc] init];
  f.createBlock = createBlock;
  f.updateBlock = updateBlock;
  f.destroyBlock = destroyBlock;
  _nativeViewFactories[kind] = f;
}
- (void)registerNativeEffectService:(NSString *)serviceId
                            handler:(AMNativeEffectHandlerBlock)handler {
  if (!serviceId.length || !handler) return;
  _nativeEffectHandlers[serviceId] = [handler copy];
}
- (void)registerStandardNativeEffects {
  __weak AMUIKitViewController *weakSelf = self;
  [self registerNativeEffectService:@"native.clipboard"
                            handler:^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc;
    NSData *d = [(body ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
    AmNativeServiceArgs args;
    if (!d || am_validate_native_service_json("native.clipboard", d.bytes, d.length, &args) != AM_OK) {
      done(AM_ERR_DISPATCH_FAILED, @"invalid clipboard payload");
      return;
    }
    NSString *txt = [[NSString alloc] initWithBytes:args.text length:args.text_len encoding:NSUTF8StringEncoding];
    UIPasteboard.generalPasteboard.string = txt ?: @"";
    done(AM_OK, @"");
  }];
  [self registerNativeEffectService:@"native.open_url"
                            handler:^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc;
    NSData *d = [(body ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
    AmNativeServiceArgs args;
    if (!d || am_validate_native_service_json("native.open_url", d.bytes, d.length, &args) != AM_OK) {
      done(AM_ERR_DISPATCH_FAILED, @"invalid url payload");
      return;
    }
    NSString *us = [[NSString alloc] initWithBytes:args.url length:args.url_len encoding:NSUTF8StringEncoding];
    NSURL *u = us ? [NSURL URLWithString:us] : nil;
    if (!u) { done(AM_ERR_DISPATCH_FAILED, @"bad url"); return; }
    [UIApplication.sharedApplication openURL:u options:@{} completionHandler:^(BOOL ok) {
      done(ok ? AM_OK : AM_ERR_UNAVAILABLE, @"");
    }];
  }];
  [self registerNativeEffectService:@"native.share"
                            handler:^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc;
    AMUIKitViewController *strongSelf = weakSelf;
    NSData *d = [(body ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
    AmNativeServiceArgs args;
    if (!strongSelf || !d || am_validate_native_service_json("native.share", d.bytes, d.length, &args) != AM_OK) {
      done(AM_ERR_DISPATCH_FAILED, @"invalid share payload");
      return;
    }
    NSMutableArray *items = [NSMutableArray new];
    if (args.has_text) {
      NSString *t = [[NSString alloc] initWithBytes:args.text length:args.text_len encoding:NSUTF8StringEncoding];
      if (t) [items addObject:t];
    }
    if (args.has_url) {
      NSString *us = [[NSString alloc] initWithBytes:args.url length:args.url_len encoding:NSUTF8StringEncoding];
      NSURL *u = us ? [NSURL URLWithString:us] : nil;
      if (u) [items addObject:u];
    }
    UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    avc.completionWithItemsHandler = ^(UIActivityType at, BOOL completed, NSArray *ri, NSError *err) {
      (void)at; (void)ri; (void)err;
      done(completed ? AM_OK : AM_ERR_CANCELLED, @"");
    };
    [strongSelf presentViewController:avc animated:YES completion:nil];
  }];
}
- (void)dispatchCommittedEffects {
  if (!_alienHost) return;
  const uint8_t *ef = NULL;
  uint32_t len = 0;
  if (am_ios_host_read_effects(_alienHost, &ef, &len) != AM_OK || len <= AM_AMEF_HDR_SIZE)
    return;
  NSData *copy = [NSData dataWithBytes:ef length:len];
  if (am_ios_host_ack_effects(_alienHost) != AM_OK) return;
  const uint8_t *b = (const uint8_t *)copy.bytes;
  uint32_t codeEpoch = am_rd_u32(b + 8);
  uint32_t count = am_rd_u32(b + 12);
  size_t pos = AM_AMEF_HDR_SIZE;
  __weak AMUIKitViewController *weakSelf = self;
  for (uint32_t i = 0; i < count && pos + 8 <= copy.length; ++i) {
    uint32_t eid = am_rd_u32(b + pos);
    uint8_t kind = b[pos + 4];
    uint16_t plen = am_rd_u16(b + pos + 6);
    pos += 8;
    if (pos + plen > copy.length) break;
    if (kind == AM_EFF_NATIVE) {
      const uint8_t *p = b + pos;
      uint16_t lf = 0;
      while (lf < plen && p[lf] != 0x0A) lf++;
      if (lf < plen) {
        NSString *svc = [[NSString alloc] initWithBytes:p length:lf encoding:NSUTF8StringEncoding];
        NSString *body = [[NSString alloc] initWithBytes:p + lf + 1 length:plen - lf - 1 encoding:NSUTF8StringEncoding];
        AMNativeEffectHandlerBlock h = svc ? _nativeEffectHandlers[svc] : nil;
        __block BOOL completed = NO;
        AMNativeEffectCompleteBlock done = ^(int32_t status, NSString *detail) {
          dispatch_block_t reply = ^{
            if (completed) return;
            completed = YES;
            AMUIKitViewController *strongSelf = weakSelf;
            if (!strongSelf || !strongSelf.alienHost) return;
            NSData *dd = [(detail ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
            (void)am_ios_host_send_effect_result(strongSelf.alienHost, eid, status, codeEpoch,
                                                 dd ? dd.bytes : NULL,
                                                 dd ? (uint16_t)MIN(dd.length, UINT16_MAX) : 0, 0);
          };
          if ([NSThread isMainThread]) reply();
          else dispatch_async(dispatch_get_main_queue(), reply);
        };
        if (h) h(eid, svc, body ?: @"", done);
        else done(AM_ERR_POLICY_DENIED, @"unregistered service");
      }
    }
    pos += plen;
  }
}
- (void)gestureDoubleTap:(UITapGestureRecognizer *)g {
  AMUIKitNode *n = nodeForView(self, g.view);
  if (!n || n.doubleTapGesture != g || !n->_handlers[AM_EV_DOUBLE_TAP]) return;
  CGPoint loc = [g locationInView:n.view];
  (void)am_ios_host_send_double_tap(_alienHost, n.nodeId, n->_handlers[AM_EV_DOUBLE_TAP],
                                    am_ios_host_view_epoch(_alienHost), q4(loc.x), q4(loc.y), 0);
  [self dispatchCommittedEffects];
}
- (void)gesturePinch:(UIPinchGestureRecognizer *)g {
  AMUIKitNode *n = nodeForView(self, g.view);
  if (!n || n.pinchGesture != g || !n->_handlers[AM_EV_PINCH]) return;
  uint32_t phase = AM_GEST_PHASE_CHANGE;
  if (g.state == UIGestureRecognizerStateBegan) {
    phase = AM_GEST_PHASE_BEGIN;
    n.pinchStartScale = MAX(0.01, g.scale);
    n.pinchStartTransform = n.view.transform;
  } else if (g.state == UIGestureRecognizerStateEnded) {
    phase = AM_GEST_PHASE_END;
  } else if (g.state == UIGestureRecognizerStateCancelled ||
             g.state == UIGestureRecognizerStateFailed) {
    phase = AM_GEST_PHASE_CANCEL;
  }
  CGFloat relScale = (phase == AM_GEST_PHASE_BEGIN) ? 1.0 : (g.scale / MAX(0.01, n.pinchStartScale));
  int32_t scaleQ8 = (int32_t)llround(MIN(4096.0, MAX(16.0, relScale * 256.0)));
  CGPoint loc = [g locationInView:n.view];
  (void)am_ios_host_send_pinch(_alienHost, n.nodeId, n->_handlers[AM_EV_PINCH],
                               am_ios_host_view_epoch(_alienHost), scaleQ8, q4(loc.x), q4(loc.y), phase, 0);
  [self dispatchCommittedEffects];
}
- (void)gesturePan:(UIPanGestureRecognizer *)g {
  AMUIKitNode *n = nodeForView(self, g.view);
  if (!n || n.panGesture != g || !n->_handlers[AM_EV_PAN]) return;
  uint32_t phase = AM_GEST_PHASE_CHANGE;
  if (g.state == UIGestureRecognizerStateBegan) phase = AM_GEST_PHASE_BEGIN;
  else if (g.state == UIGestureRecognizerStateEnded) phase = AM_GEST_PHASE_END;
  else if (g.state == UIGestureRecognizerStateCancelled ||
           g.state == UIGestureRecognizerStateFailed) phase = AM_GEST_PHASE_CANCEL;
  UIView *parentView = n.view.superview ?: self.view;
  CGPoint tr = (phase == AM_GEST_PHASE_BEGIN) ? CGPointZero : [g translationInView:parentView];
  CGPoint vel = (phase == AM_GEST_PHASE_BEGIN || phase == AM_GEST_PHASE_CANCEL)
                    ? CGPointZero : [g velocityInView:parentView];
  int16_t vx = (int16_t)llround(MIN(32767.0, MAX(-32767.0, vel.x)));
  int16_t vy = (int16_t)llround(MIN(32767.0, MAX(-32767.0, vel.y)));
  (void)am_ios_host_send_pan(_alienHost, n.nodeId, n->_handlers[AM_EV_PAN],
                             am_ios_host_view_epoch(_alienHost), q4(tr.x), q4(tr.y), vx, vy, phase, 0);
  [self dispatchCommittedEffects];
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = UIColor.systemBackgroundColor;
}
- (UIStatusBarStyle)preferredStatusBarStyle {
  return self.overrideUserInterfaceStyle == UIUserInterfaceStyleDark
             ? UIStatusBarStyleLightContent
             : UIStatusBarStyleDarkContent;
}
#ifndef ALIEN_TOUCH_AOT_ONLY
- (int)loadBytecodeData:(NSData *)d {
  return _alienHost && d.length
             ? am_ios_host_load_bytecode(_alienHost, d.bytes, d.length)
             : AM_ERR_INVALID;
}
#endif
- (int)registerAotModule:(const AmAotVTable *)vtable {
  return _alienHost && vtable
             ? am_ios_host_register_aot(_alienHost, vtable)
             : AM_ERR_INVALID;
}
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
- (int)hotReloadDiffWithBytecodeData:(NSData *)d {
  if (!_alienHost || !d.length) return AM_ERR_INVALID;
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  int rc = am_ios_host_hot_reload_diff(_alienHost, d.bytes, d.length, NULL, 0);
  [CATransaction commit];
  if (rc == AM_OK) {
    [self clearDevErrorHud];
    [self dispatchCommittedEffects];
  }
  return rc;
}
- (int)hotReloadLiveWithBytecodeData:(NSData *)d flags:(uint32_t)flags {
  if (!_alienHost || !d.length) return AM_ERR_INVALID;
  AmLiveReloadReport rep;
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  int rc = am_ios_host_hot_reload_live(_alienHost, d.bytes, d.length, flags, &rep);
  [CATransaction commit];
  if (rc == AM_OK) {
    [self clearDevErrorHud];
    [self dispatchCommittedEffects];
  }
  return rc;
}
- (int)hotReloadDeltaAmdp:(NSData *)amdp
                 baseAmbc:(NSData *)baseAmbc
                    flags:(uint32_t)flags
                  outAmbc:(NSData **)outAmbc {
  if (!_alienHost || !amdp.length || !baseAmbc.length) return AM_ERR_INVALID;
  if (baseAmbc.length > AM_BC_MAX_BYTES || amdp.length > AM_BC_MAX_BYTES) return AM_ERR_INVALID;
  size_t cap = baseAmbc.length + amdp.length * 2U + 4096U;
  if (cap > AM_BC_MAX_BYTES) cap = AM_BC_MAX_BYTES;
  NSMutableData *patched = [NSMutableData dataWithLength:cap];
  if (!patched) return AM_ERR_OOM;
  size_t patchedLen = 0;
  int rc = am_bc_apply_delta(baseAmbc.bytes, baseAmbc.length,
                             amdp.bytes, amdp.length,
                             patched.mutableBytes, cap, &patchedLen);
  if (rc != AM_OK) return rc;
  patched.length = patchedLen;
  rc = [self hotReloadLiveWithBytecodeData:patched flags:flags];
  if (rc == AM_OK && outAmbc != NULL) *outAmbc = [patched copy];
  return rc;
}
- (void)showDevErrorHud:(NSString *)message {
  static const NSInteger kAlienDevHudTag = 90142;
  UIView *existing = [self.view viewWithTag:kAlienDevHudTag];
  UILabel *lbl = [existing isKindOfClass:[UILabel class]] ? (UILabel *)existing : nil;
  if (!lbl) {
    lbl = [[UILabel alloc] initWithFrame:CGRectZero];
    lbl.tag = kAlienDevHudTag;
    lbl.numberOfLines = 3;
    lbl.font = [UIFont monospacedSystemFontOfSize:11.0 weight:UIFontWeightSemibold];
    lbl.textColor = [UIColor whiteColor];
    lbl.backgroundColor = [UIColor colorWithRed:0.65 green:0.10 blue:0.12 alpha:0.94];
    lbl.layer.cornerRadius = 10.0;
    lbl.layer.masksToBounds = YES;
    lbl.textAlignment = NSTextAlignmentLeft;
    [self.view addSubview:lbl];
  }
  lbl.text = [NSString stringWithFormat:@"  AlienTouch: %@", message ?: @"compile error"];
  CGFloat top = self.view.safeAreaInsets.top + 8.0;
  CGFloat w = MAX(120.0, self.view.bounds.size.width - 24.0);
  lbl.frame = CGRectMake(12.0, top, w, 46.0);
  [self.view bringSubviewToFront:lbl];
}
- (void)clearDevErrorHud {
  UIView *existing = [self.view viewWithTag:90142];
  if (existing) [existing removeFromSuperview];
}
- (int)startGestureTape {
  return _alienHost ? am_ios_host_tape_start(_alienHost) : AM_ERR_INVALID;
}
- (void)stopGestureTape {
  if (_alienHost) (void)am_ios_host_tape_stop(_alienHost);
}
- (uint32_t)gestureTapeCount {
  return _alienHost ? am_ios_host_tape_count(_alienHost) : 0U;
}
- (int)hotReloadReplayTapeWithBytecodeData:(NSData *)d flags:(uint32_t)flags {
  if (!_alienHost || !d.length) return AM_ERR_INVALID;
  AmTapeReplayReport rep;
  int rc = am_ios_host_tape_replay_reload(_alienHost, d.bytes, d.length, flags, &rep);
  if (rc == AM_OK) {
    [self clearDevErrorHud];
    [self dispatchCommittedEffects];
  } else if (rep.failed_turn_idx >= 0) {
    /* The host rolled back; keep the last good UI and name the trapping turn. */
    [self showDevErrorHud:[NSString stringWithFormat:@"gesture replay trapped at turn %d (rc=%d)",
                                                     (int)rep.failed_turn_idx, rc]];
  }
  return rc;
}
#endif
- (void)gestureLongPress:(UILongPressGestureRecognizer *)g {
  if (g.state != UIGestureRecognizerStateBegan) return;
  AMUIKitNode *n = nodeForView(self, g.view);
  if (!n || n.longPressGesture != g || !n->_handlers[AM_EV_LONG_PRESS]) return;
  (void)am_ios_host_send_long_press(_alienHost, n.nodeId, n->_handlers[AM_EV_LONG_PRESS],
                                    am_ios_host_view_epoch(_alienHost), 0);
  [self dispatchCommittedEffects];
}
- (void)gestureSwipe:(UISwipeGestureRecognizer *)g {
  AMUIKitNode *n = nodeForView(self, g.view);
  if (!n || !n->_handlers[AM_EV_SWIPE]) return;
  uint32_t dir = 2;
  int32_t dx = 1024, dy = 0;
  if (g.direction == UISwipeGestureRecognizerDirectionLeft) { dir = 1; dx = -1024; dy = 0; }
  else if (g.direction == UISwipeGestureRecognizerDirectionUp) { dir = 3; dx = 0; dy = -1024; }
  else if (g.direction == UISwipeGestureRecognizerDirectionDown) { dir = 4; dx = 0; dy = 1024; }
  (void)am_ios_host_send_swipe(_alienHost, n.nodeId, n->_handlers[AM_EV_SWIPE],
                               am_ios_host_view_epoch(_alienHost), dx, dir, dy, 120, 0);
  [self dispatchCommittedEffects];
}
- (void)refreshTriggered:(UIRefreshControl *)rc {
  AMUIKitNode *n = nodeForView(self, rc.superview);
  if (!n || n.refreshControl != rc || !n->_handlers[AM_EV_REFRESH]) {
    [rc endRefreshing];
    return;
  }
  (void)am_ios_host_send_refresh(_alienHost, n.nodeId, n->_handlers[AM_EV_REFRESH],
                                 am_ios_host_view_epoch(_alienHost), 1024, 0);
  [self dispatchCommittedEffects];
}
- (void)keyboardWillChangeFrame:(NSNotification *)note {
  NSValue *v = note.userInfo[UIKeyboardFrameEndUserInfoKey];
  if (!v || !self.viewIfLoaded.window) return;
  CGRect endScreen = v.CGRectValue;
  CGRect endLocal = [self.view convertRect:endScreen fromView:nil];
  CGFloat occ = MAX(0.0, self.view.bounds.size.height - endLocal.origin.y);
  BOOL docked = (endLocal.size.width >= self.view.bounds.size.width - 2.0) &&
                (CGRectGetMaxY(endLocal) >= self.view.bounds.size.height - 2.0);
  _keyboardBottomPt = docked ? occ : 0.0;
  (void)[self sendViewportRequestReset:NO];
}
- (void)keyboardWillHide:(NSNotification *)note {
  (void)note;
  _keyboardBottomPt = 0.0;
  (void)[self sendViewportRequestReset:NO];
}
- (void)viewSafeAreaInsetsDidChange {
  [super viewSafeAreaInsetsDidChange];
  (void)[self sendViewportRequestReset:NO];
}
- (int)sendViewportRequestReset:(BOOL)reset {
  NSCAssert([NSThread isMainThread], @"Alien viewport off main thread");
  UIView *view = self.viewIfLoaded;
  if (!_alienHost || !view.window || view.bounds.size.width <= 0)
    return AM_ERR_INVALID;
  _displayScaleQ4 = MAX(AM_SCALE_Q4_MIN, q4(view.traitCollection.displayScale));
  UIEdgeInsets x = view.safeAreaInsets;
  if (_uiProfile == AM_PROFILE_WAVE3_V1) {
    int rc = am_ios_host_send_viewport_insets(
        _alienHost, q4(self.view.bounds.size.width),
        q4(self.view.bounds.size.height), q4(x.top), q4(x.bottom),
        q4(x.left), q4(x.right), q4(_keyboardBottomPt), _displayScaleQ4,
        reset, 0);
    if (rc == AM_OK) (void)am_ios_host_drain_deep_link(_alienHost, 0);
    return rc;
  }
  if (reset)
    return am_ios_host_send_viewport_reset(
        _alienHost, q4(self.view.bounds.size.width),
        q4(self.view.bounds.size.height), q4(x.top), q4(x.bottom), _displayScaleQ4);
  return am_ios_host_send_viewport(
      _alienHost, q4(self.view.bounds.size.width), q4(self.view.bounds.size.height),
      q4(x.top), q4(x.bottom), _displayScaleQ4);
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  int r = [self sendViewportRequestReset:NO];
  if (r != AM_OK && r != AM_ERR_INVALID)
    NSLog(@"Alien viewport: %d", r);
}
- (void)contentSizeCategoryDidChange:(NSNotification *)notification {
  (void)notification;
  NSCAssert([NSThread isMainThread], @"Dynamic Type off main thread");
  /* Dynamic Type changes every scaled font size so the cached attribute
   * bags (which hold the pre-scaled UIFont) must go first. Flushing
   * before applyFont avoids every subsequent ui_measure call feeding a
   * stale bag into NSStringDrawing. */
  [_measureAttrCache removeAllObjects];
  [_measureSizeCache removeAllObjects];
  /* A Dynamic Type event implies the user has moved past any earlier
   * style transition, so clear any stuck themeSwitching latch as a
   * defense in depth against the main-queue async never firing (for
   * example a zombie VC still receiving notifications). The regular
   * dispatch_async path still clears it on the next runloop tick in the
   * common case. */
  _themeSwitching = NO;
  AMUIKitNode *n;
  for (uint32_t i = 0; (n = node_map_next(&_nodes, &i));)
    applyFont(n);
  int r = am_ios_host_invalidate_measure_env(_alienHost);
  if (r == AM_OK)
    r = [self sendViewportRequestReset:YES];
  if (r != AM_OK)
    NSLog(@"Alien Dynamic Type reset: %d", r);
}
- (void)buttonTap:(UIButton *)b {
  NSCAssert([NSThread isMainThread], @"Alien tap off main thread");
  AMUIKitNode *n = nodeForView(self, b);
  if (n) {
    (void)am_ios_host_send_tap(_alienHost, n.nodeId, n->_handlers[AM_EV_TAP],
                               am_ios_host_view_epoch(_alienHost), 0);
    [self dispatchCommittedEffects];
  }
}
- (void)gestureTap:(UITapGestureRecognizer *)g {
  NSCAssert([NSThread isMainThread], @"Alien tap off main thread");
  AMUIKitNode *n = nodeForView(self, g.view);
  if (n && n.tapGesture == g && n->_handlers[AM_EV_TAP]) {
    (void)am_ios_host_send_tap(_alienHost, n.nodeId, n->_handlers[AM_EV_TAP],
                               am_ios_host_view_epoch(_alienHost), 0);
    [self dispatchCommittedEffects];
  }
}
- (void)toggleChanged:(UISwitch *)s {
  NSCAssert([NSThread isMainThread], @"Alien toggle off main thread");
  if (_suppressCallbacks)
    return;
  AMUIKitNode *n = nodeForView(self, s);
  if (!n)
    return;
  if (n->_handlers[AM_EV_TOGGLE])
    (void)am_ios_host_send_toggle(_alienHost, n.nodeId, n->_handlers[AM_EV_TOGGLE],
                                  am_ios_host_view_epoch(_alienHost), s.on, 0);
  /* The model may decline the toggle without emitting a property patch. */
  if (N(self, n.nodeId) == n && s.on != n.committedChecked) {
    _suppressCallbacks = YES;
    [s setOn:n.committedChecked animated:NO];
    _suppressCallbacks = NO;
  }
}
- (void)textChanged:(UITextField *)f {
  NSCAssert([NSThread isMainThread], @"Alien text edit off main thread");
  if (_suppressCallbacks || f.markedTextRange)
    return;
  AMUIKitNode *n = nodeForView(self, f);
  if (!n || !n->_handlers[AM_EV_TEXT_CHANGE])
    return;
  NSData *d = [(f.text ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
  uint32_t oldRev = n.localEditRev, base = MAX(n.textRev, oldRev);
  if (base >= AM_ROLLOVER_LIMIT - 2U) {
    _suppressCallbacks = YES;
    f.text = n.committedText ?: @"";
    _suppressCallbacks = NO;
    int rc = [self sendViewportRequestReset:YES];
    if (rc != AM_OK)
      NSLog(@"Alien text revision reset: %d", rc);
    return;
  }
  int rc = AM_ERR_INVALID;
  if (d && d.length <= UINT16_MAX &&
      d.length <= AM_EVENT_BUF_MAX_BYTES - AM_AMEV_HDR_SIZE - AM_AMEV_REC_HDR_SIZE) {
    uint32_t rev = (base + 2U) & ~1U;
    n.localEditRev = rev;
    rc = am_ios_host_send_text_change(
        _alienHost, n.nodeId, n->_handlers[AM_EV_TEXT_CHANGE],
        am_ios_host_view_epoch(_alienHost), rev, d.bytes, (uint16_t)d.length, 0);
  }
  if (N(self, n.nodeId) != n)
    return; /* The edit remounted the field, or Pass 2 reset the host. */
  if (rc == AM_OK) {
    /* An accepted edit need not echo TEXT/TEXT_REV in the patch. */
    n.committedText = f.text ?: @"";
  } else {
    n.localEditRev = oldRev;
    _suppressCallbacks = YES;
    f.text = n.committedText ?: @"";
    _suppressCallbacks = NO;
  }
}
- (void)textSubmitted:(UITextField *)f {
  [self textChanged:f];
}
- (void)sendScrollForNode:(AMUIKitNode *)n logicalY:(int64_t)y {
  UIScrollView *s = (UIScrollView *)n.view;
  int32_t h = q4(s.bounds.size.height);
  if (n.kind == AM_VIEW_LAZY_LIST && (n.scrollParked || h <= 0))
    return;
  uint32_t epoch = am_ios_host_view_epoch(_alienHost);
  if (_scrollSampleEpoch != epoch) {
    _scrollSampleEpoch = epoch;
    _scrollSampleSeq = 0;
  }
  if (_scrollSampleSeq >= AM_ROLLOVER_LIMIT - 1U) {
    (void)[self sendViewportRequestReset:YES];
    return;
  }
  y = am_clamp_i64(y, 0, MAX(INT64_C(0), n.contentHeight - h));
  /* Lazy windows still need scroll samples when there is no app handler. */
  int rc = am_ios_host_send_scroll_provenance(
      _alienHost, n.nodeId, n->_handlers[AM_EV_SCROLL], epoch,
      n.bindIncarnation, n.scrollGen, n.jumpSeq, ++_scrollSampleSeq, y, h, 0, 0);
  if (rc == AM_ERR_BUSY || N(self, n.nodeId) != n)
    return; /* An in-flight patch or reset already controls this view. */
  if (rc == AM_OK) {
    bool pending = false;
    (void)am_ios_host_get_scroll_state(_alienHost, n.nodeId, NULL, NULL, NULL,
                                       NULL, &pending);
    if (!pending && !n.scrollParked) /* A window or jump may have re-anchored. */
      n.committedScrollY = am_clamp_i64(n.logicalBase + q4(s.contentOffset.y), 0,
          MAX(INT64_C(0), n.contentHeight - q4(s.bounds.size.height)));
  } else {
    BOOL wasSuppressed = _suppressCallbacks;
    _suppressCallbacks = YES;
    stopNativeScroll(s);
    [s setContentOffset:physicalOffset(n, s, n.committedScrollY) animated:NO];
    _suppressCallbacks = wasSuppressed;
  }
}
- (void)scrollViewDidScroll:(UIScrollView *)s {
  NSCAssert([NSThread isMainThread], @"Alien scroll off main thread");
  if (_suppressCallbacks)
    return;
  AMUIKitNode *n = nodeForView(self, s);
  if (n)
    [self sendScrollForNode:n logicalY:n.logicalBase + q4(s.contentOffset.y)];
}
- (void)retryPendingScrollForNode:(AMUIKitNode *)n {
  NSCAssert([NSThread isMainThread], @"Alien scroll retry off main thread");
  if (!n || N(self, n.nodeId) != n)
    return;
  int64_t pending = 0;
  bool hasPending = false;
  if (am_ios_host_get_scroll_state(_alienHost, n.nodeId, NULL, NULL, NULL,
                                   &pending, &hasPending) == AM_OK && hasPending)
    [self sendScrollForNode:n logicalY:pending];
}
- (UIScrollView *)primaryScrollView {
  AMUIKitNode *n;
  for (uint32_t i = 0; (n = node_map_next(&_nodes, &i));)
    if ([n.view isKindOfClass:UIScrollView.class])
      return (UIScrollView *)n.view;
  return nil;
}
- (void)dismissPresentation:(AMUIKitDismissControl *)sender {
  NSCAssert([NSThread isMainThread], @"Alien dismissal off main thread");
  uint32_t depth = sender.resultingDepth;
  if (depth < _modalScreenIds.count &&
      _modalScreenIds[depth].unsignedIntValue == sender.screenId &&
      [sender isDescendantOfView:_modalViews[depth]]) {
    (void)am_ios_host_send_dismiss_modal(_alienHost, am_ios_host_view_epoch(_alienHost), depth, 0);
    [self dispatchCommittedEffects];
  }
}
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
          break;
        }
        case AM_ANIM_PROP_RADIUS_Q4: {
          CGFloat r = (CGFloat)outs[i].value / 16.0;
          v.layer.cornerRadius = (r < 0.0) ? 0.0 : r;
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
- (void)dealloc {
  [self stopAnimDisplayLink];
  [NSNotificationCenter.defaultCenter removeObserver:self];
  [_imageSession invalidateAndCancel];
  if (_alienHost)
    am_ios_host_destroy(_alienHost);
  node_map_dispose(&_nodes);
}
@end

#else
#include "AMUIKitHost.h"
AMUIKitOps am_uikit_host_ops(void) {
  AMUIKitOps o;
  am_memset(&o, 0, sizeof(o));
  return o;
}
#endif
