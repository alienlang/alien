/* Real UIKit backend. ALIEN_MOBILE_IOS_SHIM deliberately precedes __APPLE__. */
#if defined(ALIEN_MOBILE_IOS_SHIM)
/* The Linux cross-object check deliberately has no Apple or host-libc headers.
 */
int am_uikit_host_ios_shim_object(void) { return 0; }

#elif defined(__APPLE__)
#include "AMUIKitHost.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <math.h>

static CGFloat pt(int32_t q4) { return (CGFloat)q4 / 16.0; }
static int32_t q4(CGFloat x) {
  CGFloat units = x * 16.0;
  if (isnan(units))
    return 0;
  return (int32_t)llround(MIN((CGFloat)INT32_MAX, MAX((CGFloat)INT32_MIN, units)));
}
static UIColor *color(int32_t rgba) {
  uint32_t u = (uint32_t)rgba;
  return [UIColor colorWithRed:((u >> 24) & 255) / 255.0
                         green:((u >> 16) & 255) / 255.0
                          blue:((u >> 8) & 255) / 255.0
                         alpha:(u & 255) / 255.0];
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

@interface AMUIKitNode : NSObject {
@public
  uint32_t _handlers[AM_EV_KIND_MAX + 1];
  uint32_t _epochs[AM_EV_KIND_MAX + 1];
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
@property(nonatomic) BOOL enabled;
@property(nonatomic) int32_t fontSize;
@property(nonatomic) int32_t fontWeight;
@property(nonatomic) uint32_t textRev;
@property(nonatomic) uint32_t localEditRev;
@property(nonatomic) uint32_t lastAppliedTextRev;
@property(nonatomic) uint32_t pendingTextRev;
@property(nonatomic, strong) NSString *pendingText;
@property(nonatomic, strong) UITapGestureRecognizer *tapGesture;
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

@interface AMUIKitViewController () <UITextFieldDelegate, UIScrollViewDelegate>
@property(nonatomic) AmIosHost *alienHost;
@property(nonatomic, strong)
    NSMutableDictionary<NSNumber *, AMUIKitNode *> *nodes;
@property(nonatomic, strong) UIView *rootNodeView;
@property(nonatomic, strong) NSMutableArray<UIView *> *modalViews;
@property(nonatomic, strong) NSMutableArray<NSNumber *> *modalScreenIds;
@property(nonatomic) BOOL suppressCallbacks;
@property(nonatomic) uint32_t scrollSampleSeq;
@property(nonatomic) uint32_t scrollSampleEpoch;
@property(nonatomic) int32_t displayScaleQ4;
- (int)sendViewportRequestReset:(BOOL)reset;
- (void)retryPendingScrollForNode:(AMUIKitNode *)node;
- (void)dismissPresentation:(AMUIKitDismissControl *)sender;
@end

static AMUIKitViewController *VC(void *p) {
  NSCAssert([NSThread isMainThread], @"Alien UIKit mutation off main thread");
  return (__bridge AMUIKitViewController *)p;
}
static AMUIKitNode *N(AMUIKitViewController *v, uint32_t i) {
  return v.nodes[@(i)];
}
static char nodeIdKey;
static AMUIKitNode *nodeForView(AMUIKitViewController *vc, UIView *v) {
  NSNumber *key = v ? objc_getAssociatedObject(v, &nodeIdKey) : nil;
  AMUIKitNode *n = key ? vc.nodes[key] : nil;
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

static int ui_reset(void *c) {
  AMUIKitViewController *v = VC(c);
  BOOL wasSuppressed = v.suppressCallbacks;
  v.suppressCallbacks = YES;
  for (AMUIKitNode *n in v.nodes.allValues)
    [n.view removeFromSuperview];
  for (UIView *overlay in v.modalViews)
    [overlay removeFromSuperview];
  [v.nodes removeAllObjects];
  [v.modalViews removeAllObjects];
  [v.modalScreenIds removeAllObjects];
  v.rootNodeView = nil;
  v.suppressCallbacks = wasSuppressed;
  return AM_OK;
}
static int ui_create(void *c, uint32_t id, AmViewKind k) {
  AMUIKitViewController *vc = VC(c);
  if (N(vc, id))
    return AM_ERR_INVALID;
  UIView *v = nil;
  switch (k) {
  case AM_VIEW_TEXT: {
    UILabel *x = [UILabel new];
    x.numberOfLines = 0;
    v = x;
    break;
  }
  case AM_VIEW_BUTTON:
    v = [UIButton buttonWithType:UIButtonTypeSystem];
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
  case AM_VIEW_IMAGE:
    v = [UIImageView new];
    break;
  case AM_VIEW_SCROLL_VIEW:
  case AM_VIEW_LAZY_LIST: {
    UIScrollView *x = [UIScrollView new];
    x.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    x.delegate = vc;
    v = x;
    break;
  }
  default:
    v = [UIView new];
    break;
  }
  AMUIKitNode *n = [AMUIKitNode new];
  n.nodeId = id;
  n.kind = k;
  n.scrollParked = k == AM_VIEW_LAZY_LIST;
  n.view = v;
  n.enabled = YES;
  n.fontSize = 224;
  n.fontWeight = 400;
  n.committedText = @"";
  NSNumber *key = @(id);
  vc.nodes[key] = n;
  objc_setAssociatedObject(v, &nodeIdKey, key, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  applyFont(n);
  return AM_OK;
}
static int ui_destroy(void *c, uint32_t id) {
  AMUIKitViewController *v = VC(c);
  AMUIKitNode *n = N(v, id);
  if (!n)
    return AM_ERR_INVALID;
  [n.view removeFromSuperview];
  [v.nodes removeObjectForKey:@(id)];
  return AM_OK;
}
/* Presented roots are laid out in the main safe-area coordinates by the
 * engine. Their clipped content container supplies a new local origin. */
static void applyFrame(AMUIKitViewController *vc, AMUIKitNode *n) {
  CGRect frame = n.layoutFrame;
  UIScrollView *body = n.presentationContent;
  BOOL presented = body && n.view.superview == body;
  if (presented)
    frame.origin.y -= pt(q4(vc.view.safeAreaInsets.top));
  if (!CGRectEqualToRect(n.view.frame, frame))
    n.view.frame = frame;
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
  BOOL wasSuppressed = vc.suppressCallbacks;
  vc.suppressCallbacks = YES;
  n.layoutFrame = CGRectMake(pt(x), pt(y), pt(w), pt(h));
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
  AMUIKitNode *n = N(VC(c), id);
  if (!n)
    return AM_ERR_INVALID;
  UIView *v = n.view;
  switch (p) {
  case AM_PROP_BG_RGBA:
    v.backgroundColor = color(x);
    break;
  case AM_PROP_FG_RGBA:
    if (n.kind == AM_VIEW_TEXT)
      ((UILabel *)v).textColor = color(x);
    else if (n.kind == AM_VIEW_BUTTON)
      [(UIButton *)v setTitleColor:color(x) forState:UIControlStateNormal];
    else if (n.kind == AM_VIEW_TEXT_FIELD)
      ((UITextField *)v).textColor = color(x);
    break;
  case AM_PROP_FONT_SIZE_Q4:
    n.fontSize = x;
    applyFont(n);
    break;
  case AM_PROP_FONT_WEIGHT:
    n.fontWeight = x;
    applyFont(n);
    break;
  case AM_PROP_RADIUS_Q4:
    v.layer.cornerRadius = pt(x);
    break;
  case AM_PROP_BORDER_W_Q4:
    v.layer.borderWidth = pt(x);
    break;
  case AM_PROP_BORDER_RGBA:
    v.layer.borderColor = color(x).CGColor;
    break;
  case AM_PROP_OPACITY_Q8:
    v.alpha = (CGFloat)x / 255.0;
    break;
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
    v.clipsToBounds = x != 0;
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
      AMUIKitViewController *vc = VC(c);
      BOOL wasSuppressed = vc.suppressCallbacks;
      vc.suppressCallbacks = YES;
      n.contentHeight = x;
      ((UIScrollView *)v).contentSize = CGSizeMake(v.bounds.size.width, pt(x));
      vc.suppressCallbacks = wasSuppressed;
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
    if (n.kind == AM_VIEW_TEXT)
      ((UILabel *)n.view).text = x;
    else if (n.kind == AM_VIEW_BUTTON)
      [(UIButton *)n.view setTitle:x forState:UIControlStateNormal];
    else if (n.kind == AM_VIEW_TEXT_FIELD) {
      n.pendingText = x;
      applyPendingText(vc, n);
    }
  } else if (p == AM_PROP_PLACEHOLDER && n.kind == AM_VIEW_TEXT_FIELD)
    ((UITextField *)n.view).placeholder = x;
  else if (p == AM_PROP_ASSET_ID && n.kind == AM_VIEW_IMAGE)
    ((UIImageView *)n.view).image = [UIImage imageNamed:x];
  else if (p == AM_PROP_A11Y_LABEL)
    n.view.accessibilityLabel = x;
  else if (p == AM_PROP_A11Y_ROLE)
    n.view.accessibilityHint = x;
  else if (p == AM_PROP_TEST_ID)
    n.view.accessibilityIdentifier = x;
  return AM_OK;
}
static int ui_unset(void *c, uint32_t id, uint16_t p) {
  if (am_prop_is_i32(p))
    return ui_i32(c, id, p, am_prop_i32_default(p));
  static const uint8_t e[1] = {0};
  return ui_str(c, id, p, e, 0);
}
static int ui_bind(void *c, uint32_t id, uint8_t ev, uint32_t hd, uint32_t ep,
                   uint64_t incarnation, uint32_t gen, uint32_t jump) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n || ev == 0 || ev > AM_EV_KIND_MAX)
    return AM_ERR_INVALID;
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
        n.view.userInteractionEnabled = n.enabled;
        [n.view addGestureRecognizer:n.tapGesture];
      }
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

static int ui_present(void *c, const AmIosPresentation *es, uint8_t depth,
                      uint32_t ep) {
  AMUIKitViewController *vc = VC(c);
  for (UIView *v in vc.modalViews)
    [v removeFromSuperview];
  [vc.modalViews removeAllObjects];
  [vc.modalScreenIds removeAllObjects];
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
      [overlay addSubview:n.view];
      applyFrame(vc, n);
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
    } else if (es[i].pres_kind == AM_PRES_SHEET) {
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
static int ui_measure(void *c, uint16_t fid, uint16_t fw, int32_t fs,
                      int32_t mw, uint16_t ml, const uint8_t *s, uint16_t z,
                      int32_t *ow, int32_t *oh) {
  (void)c;
  (void)fid;
  NSString *x = S(s, z);
  CGFloat scaled =
      [[UIFontMetrics defaultMetrics] scaledValueForValue:pt(fs)];
  UIFont *font = [UIFont systemFontOfSize:scaled weight:weight(fw)];
  CGRect r =
      [x boundingRectWithSize:CGSizeMake(MAX(1, pt(mw)), CGFLOAT_MAX)
                      options:NSStringDrawingUsesLineFragmentOrigin |
                              NSStringDrawingUsesFontLeading
                   attributes:@{NSFontAttributeName : font}
                      context:nil];
  CGFloat lh = font.lineHeight;
  if (ml && r.size.height > lh * ml)
    r.size.height = lh * ml;
  *ow = MIN(mw, q4(ceil(r.size.width)));
  *oh = q4(ceil(r.size.height));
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
  return [self initWithPolicyMask:mask slabConfig:&AM_SLAB_MAX];
}
- (instancetype)initWithPolicyMask:(uint32_t)mask
                        slabConfig:(const AmSlabConfig *)cfg {
  if ((self = [super init])) {
    _nodes = [NSMutableDictionary new];
    _modalViews = [NSMutableArray new];
    _modalScreenIds = [NSMutableArray new];
    _displayScaleQ4 = AM_SCALE_Q4_MIN;
    AMUIKitOps o = am_uikit_host_ops();
    const AmSlabConfig *effective = (cfg != NULL) ? cfg : &AM_SLAB_MAX;
    _alienHost = am_ios_host_create_with_config(mask, &o,
                                                (__bridge void *)self, effective);
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(contentSizeCategoryDidChange:)
               name:UIContentSizeCategoryDidChangeNotification
             object:nil];
  }
  return self;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = UIColor.systemBackgroundColor;
}
- (int)loadBytecodeData:(NSData *)d {
  return _alienHost && d.length
             ? am_ios_host_load_bytecode(_alienHost, d.bytes, d.length)
             : AM_ERR_INVALID;
}
- (int)sendViewportRequestReset:(BOOL)reset {
  NSCAssert([NSThread isMainThread], @"Alien viewport off main thread");
  UIView *view = self.viewIfLoaded;
  if (!_alienHost || !view.window || view.bounds.size.width <= 0)
    return AM_ERR_INVALID;
  _displayScaleQ4 = MAX(AM_SCALE_Q4_MIN, q4(view.traitCollection.displayScale));
  UIEdgeInsets x = view.safeAreaInsets;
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
  for (AMUIKitNode *n in _nodes.allValues)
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
  if (n)
    am_ios_host_send_tap(_alienHost, n.nodeId, n->_handlers[AM_EV_TAP],
                         n->_epochs[AM_EV_TAP], 0);
}
- (void)gestureTap:(UITapGestureRecognizer *)g {
  NSCAssert([NSThread isMainThread], @"Alien tap off main thread");
  AMUIKitNode *n = nodeForView(self, g.view);
  if (n && n.tapGesture == g && n->_handlers[AM_EV_TAP])
    am_ios_host_send_tap(_alienHost, n.nodeId, n->_handlers[AM_EV_TAP],
                         n->_epochs[AM_EV_TAP], 0);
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
                                  n->_epochs[AM_EV_TOGGLE], s.on, 0);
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
        n->_epochs[AM_EV_TEXT_CHANGE], rev, d.bytes, (uint16_t)d.length, 0);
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
  for (AMUIKitNode *n in _nodes.allValues)
    if ([n.view isKindOfClass:UIScrollView.class])
      return (UIScrollView *)n.view;
  return nil;
}
- (void)dismissPresentation:(AMUIKitDismissControl *)sender {
  NSCAssert([NSThread isMainThread], @"Alien dismissal off main thread");
  uint32_t depth = sender.resultingDepth;
  if (depth < _modalScreenIds.count &&
      _modalScreenIds[depth].unsignedIntValue == sender.screenId &&
      [sender isDescendantOfView:_modalViews[depth]])
    (void)am_ios_host_send_dismiss_modal(_alienHost, sender.viewEpoch, depth, 0);
}
- (void)dealloc {
  [NSNotificationCenter.defaultCenter removeObserver:self];
  if (_alienHost)
    am_ios_host_destroy(_alienHost);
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
