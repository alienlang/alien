/* Real UIKit backend. ALIEN_TOUCH_IOS_SHIM deliberately precedes __APPLE__. */
#if defined(ALIEN_TOUCH_IOS_SHIM)
int am_uikit_host_ios_shim_object(void) { return 0; }

#elif defined(__APPLE__)
#include "AMUIKitHost.h"
#include "am_ios_leaf_s.h"
#include <stdlib.h>
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
_Static_assert(AM_EFF_TIMER == 1 && AM_EFF_HAPTIC == 3, "AMEF kinds");
_Static_assert(AM_ANIM_CURVE_LINEAR == 0 && AM_ANIM_CURVE_EASE_IN_OUT == 1 && AM_ANIM_CURVE_SPRING_SNAPPY == 2 &&
               AM_ANIM_CURVE_SPRING_BOUNCY == 3 && AM_PRES_NAV == 1 && AM_EFF_NATIVE == 6 && AM_AMEF_HDR_SIZE == 16U,
               "am_uikit_s_* mirrored wire enums");
_Static_assert(NSTextAlignmentLeft == 0 && NSTextAlignmentCenter == 1 && NSTextAlignmentRight == 2 &&
               UIViewContentModeScaleToFill == 0 && UIViewContentModeScaleAspectFit == 1 &&
               UIViewContentModeScaleAspectFill == 2 && UIKeyboardTypeDefault == 0 && UIKeyboardTypeNumberPad == 4 &&
               UIKeyboardTypeEmailAddress == 7 && UIKeyboardTypeWebSearch == 10 && UIReturnKeyDefault == 0 &&
               UIReturnKeyNext == 4 && UIReturnKeySearch == 6 && UIReturnKeySend == 7 && UIReturnKeyDone == 9 &&
               UIGestureRecognizerStateBegan == 1 && UIGestureRecognizerStateEnded == 3 &&
               UIGestureRecognizerStateCancelled == 4 && UIGestureRecognizerStateFailed == 5 &&
               UISwipeGestureRecognizerDirectionRight == 1 && UISwipeGestureRecognizerDirectionLeft == 2 &&
               UISwipeGestureRecognizerDirectionUp == 4 && UIImageSymbolWeightMedium == 5 &&
               UIImageSymbolWeightSemibold == 6 && UISwipeGestureRecognizerDirectionDown == 8 &&
               UIViewAutoresizingFlexibleLeftMargin == 1 &&
               UIViewAutoresizingFlexibleWidth == 2 && UIViewAutoresizingFlexibleRightMargin == 4 &&
               UIViewAutoresizingFlexibleTopMargin == 8 && UIViewAutoresizingFlexibleHeight == 16 &&
               UIViewAutoresizingFlexibleBottomMargin == 32 && AM_INPUT_EMAIL == 1 && AM_INPUT_NUMBER == 2 &&
               AM_INPUT_SEARCH == 3 && AM_INPUT_PASSWORD == 4 && AM_RETURN_DONE == 1 && AM_RETURN_NEXT == 2 &&
               AM_RETURN_SEARCH == 3 && AM_RETURN_SEND == 4 && AM_GEST_PHASE_BEGIN == 0 && AM_GEST_PHASE_CHANGE == 1 &&
               AM_GEST_PHASE_END == 2 && AM_GEST_PHASE_CANCEL == 3 && AM_PRES_SHEET == 2 && AM_PRES_ALERT == 3 &&
               AM_ROLLOVER_LIMIT == 0xFFFFFF00U && AM_EVENT_BUF_MAX_BYTES - AM_AMEV_HDR_SIZE - AM_AMEV_REC_HDR_SIZE ==
               1048512U, "am_uikit_s_* mirrored UIKit enums");
/* Leaf views: AmHeroRect f32[6], AmAnimOut u32[3], AmAnimHandle u16[2]. */
#define AMH_F(T, f, o, ty) (offsetof(T, f) == (o) && _Generic(((T *)0)->f, ty: 1, default: 0))
_Static_assert(sizeof(AmHeroRect) == 24U && AMH_F(AmHeroRect, x, 0U, float) && AMH_F(AmHeroRect, y, 4U, float) &&
               AMH_F(AmHeroRect, w, 8U, float) && AMH_F(AmHeroRect, h, 12U, float) &&
               AMH_F(AmHeroRect, radius, 16U, float) && AMH_F(AmHeroRect, opacity, 20U, float),
               "am_uikit_s_hero_geom AmHeroRect ABI");
_Static_assert(sizeof(AmAnimOut) == 12U && _Alignof(AmAnimOut) >= _Alignof(uint32_t) &&
               AMH_F(AmAnimOut, node_id, 0U, uint32_t) && AMH_F(AmAnimOut, prop_kind, 4U, uint8_t) &&
               AMH_F(AmAnimOut, value_format, 5U, uint8_t) && AMH_F(AmAnimOut, settled, 6U, uint8_t) &&
               AMH_F(AmAnimOut, slot_index, 7U, uint8_t) && AMH_F(AmAnimOut, value, 8U, int32_t) &&
               sizeof(AmAnimHandle) == 4U && _Alignof(AmAnimHandle) >= _Alignof(uint16_t) &&
               AMH_F(AmAnimHandle, slot, 0U, uint16_t) && AMH_F(AmAnimHandle, generation, 2U, uint16_t) &&
               AM_ANIM_MAX_SLOTS == 64U && AM_ANIM_INVALID_SLOT == 0xFFFFU && AM_ANIM_PROP_RADIUS_Q4 == 5 &&
               AM_ANIM_PROP_OPACITY_Q8 == 8 && AM_ANIM_PROP_SCALE_Q8 == 23 && AM_ANIM_PROP_TRANSLATE_X_Q4 == 24 &&
               AM_ANIM_PROP_TRANSLATE_Y_Q4 == 25 && AM_ANIM_PROP_ROTATE_Q4 == 26 &&
               AM_ANIM_PROP_HERO_PROGRESS_Q8 == 32, "am_uikit_s_anim_out AmAnimOut / AmAnimHandle ABI");
#undef AMH_F
_Static_assert(AM_EV_TAP == 2 && AM_EV_LONG_PRESS == 3 && AM_EV_TEXT_CHANGE == 4 && AM_EV_SCROLL == 6 &&
               AM_EV_SWIPE == 11 && AM_EV_REFRESH == 12 &&
               AM_EV_PINCH == 15 && AM_EV_PAN == 16 && AM_EV_DOUBLE_TAP == 17 && AM_EV_KIND_MAX_UI == 18,
               "am_uikit_s_gesture_* mirrored AM_EV_* events");
/* Recognizer slots and list state indices shared with the leaves. */
enum { AMG_SLOTS = 9, AMG_BUTTON = 9, AMG_REFRESH = 10 };
enum { AMP_LABEL = 1, AMP_IMAGE, AMP_BOX }; /* am_uikit_s_kind_bits_v2 reuse pool codes (bits 1..2) */
enum { AML_PARKED, AML_BASE, AML_CONTENT_H, AML_LIST_ID, AML_INC, AML_GEN, AML_JUMP, AML_WIN_JUMP, AML_COMMITTED,
       AML_N };
_Static_assert(AM_VIEW_BOX == 0 && AM_VIEW_VSTACK == 1 && AM_VIEW_HSTACK == 2 && AM_VIEW_ZSTACK == 3 &&
               AM_VIEW_TEXT == 4 && AM_VIEW_BUTTON == 5 && AM_VIEW_TEXT_FIELD == 6 && AM_VIEW_IMAGE == 7 &&
               AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 && AM_VIEW_TOGGLE == 10 && AM_VIEW_SPACER == 11 &&
               AM_VIEW_NATIVE == 12 && AM_SHEET_DETENT_LARGE == 0 && AM_SHEET_DETENT_MEDIUM == 1 &&
               AM_SHEET_DETENT_MEDIUM_AND_LARGE == 2, "am_uikit_s_kind_bits_v2 / ui_enum(6) mirrored enums");
_Static_assert(AM_PROP_BG_RGBA == 1 && AM_PROP_FG_RGBA == 2 && AM_PROP_FONT_SIZE_Q4 == 3 &&
               AM_PROP_FONT_WEIGHT == 4 && AM_PROP_RADIUS_Q4 == 5 && AM_PROP_BORDER_W_Q4 == 6 &&
               AM_PROP_BORDER_RGBA == 7 && AM_PROP_OPACITY_Q8 == 8 && AM_PROP_Z_INDEX == 9 &&
               AM_PROP_CHECKED == 10 && AM_PROP_ENABLED == 11 && AM_PROP_CLIP == 12 && AM_PROP_TEXT_REV == 13 &&
               AM_PROP_MAX_LINES == 14 && AM_PROP_TEXT_ALIGN == 15 && AM_PROP_FIELD_ID == 16 &&
               AM_PROP_SCROLL_CONTENT_H == 17 && AM_PROP_IMAGE_FIT == 18 && AM_PROP_IMAGE_ASPECT_Q4 == 19 &&
               AM_PROP_REFRESHING == 20 && AM_PROP_NAV_TRANSITION == 21 &&
               AM_PROP_A11Y_TRAITS == 22 && AM_PROP_SCALE_Q8 == 23 && AM_PROP_TRANSLATE_X_Q4 == 24 &&
               AM_PROP_TRANSLATE_Y_Q4 == 25 && AM_PROP_ROTATE_Q4 == 26 && AM_PROP_ANIM_DURATION_MS == 27 &&
               AM_PROP_ANIM_CURVE == 28 && AM_PROP_SHEET_DETENT == 29 && AM_PROP_INPUT_TYPE == 30 &&
               AM_PROP_RETURN_KEY == 31 && AM_PROP_FOCUSED == 32, "am_uikit_s_prop_state / prop_write AM_PROP_* ids");

CGAffineTransform am_uikit_build_transform(int32_t txQ4, int32_t tyQ4, int32_t rotQ4, int32_t scaleQ8) {
  double p[4]; /* {tx pt, ty pt, rotation rad, scale} */
  (void)am_uikit_s_xform(txQ4, tyQ4, rotQ4, scaleQ8, p);
  CGAffineTransform t = CGAffineTransformTranslate(CGAffineTransformIdentity, p[0], p[1]);
  return CGAffineTransformScale(CGAffineTransformRotate(t, p[2]), p[3], p[3]);
}

static CGFloat pt(int32_t q4) { return (CGFloat)q4 / 16.0; }
static int32_t q4(CGFloat x) { return (int32_t)am_uikit_s_q4(x); }
static UIColor *color(int32_t rgba) {
  static int32_t cacheKeys[64];
  static UIColor *cacheVals[64];
  int64_t slot = am_uikit_s_rgba_unit(rgba, NULL);
  if (cacheVals[slot] && cacheKeys[slot] == rgba) return cacheVals[slot];
  double ch[4]; /* unit RGBA channels on cache miss */
  am_uikit_s_rgba_unit(rgba, ch);
  UIColor *c = [UIColor colorWithRed:ch[0] green:ch[1] blue:ch[2] alpha:ch[3]];
  cacheKeys[slot] = rgba;
  cacheVals[slot] = c;
  return c;
}
static UIFontWeight weight(int32_t w) {
  const UIFontWeight ws[6] = {UIFontWeightLight, UIFontWeightRegular, UIFontWeightMedium,
                              UIFontWeightSemibold, UIFontWeightBold, UIFontWeightHeavy};
  return ws[am_uikit_s_weight_idx(w)];
}

@interface AMUIKitNativeFactory : NSObject
@property(nonatomic, copy) AMNativeViewCreateBlock createBlock;
@property(nonatomic, copy) AMNativeViewUpdateBlock updateBlock;
@property(nonatomic, copy) AMNativeViewDestroyBlock destroyBlock;
@end
@implementation AMUIKitNativeFactory @end

@protocol AMTextStyle
@property(nonatomic, strong) UIFont *font;
@property(nonatomic, strong) UIColor *textColor;
@property(nonatomic) NSTextAlignment textAlignment;
@end

@interface AMUIKitNode : NSObject {
@public
  uint32_t _handlers[AM_EV_KIND_MAX_UI + 1];
  uint32_t _ps[AM_PROP_FOCUSED + 1]; /* has-mask, then values */
  int64_t _ls[AML_N];
  UIGestureRecognizer *_gr[AMG_SLOTS]; /* tap, double tap, pinch, pan, long, 4 swipes */
  uint32_t _tx[3]; /* local, applied and pending revisions */
  CGFloat _pinchStartScale;
  uint64_t _appTransformGen;
  BOOL _appTransformAnimating, _hostBase, _clips; /* own clipping, which some chrome roles turn off */
  UIAccessibilityTraits _intrinsic;
  uint8_t _role; /* row from am_uikit_s_a11y_role */
  NSString *_label, *_hostLabel, *_appliedLabel, *_source; /* node's, hosted view's own, last applied, image source */
  uint32_t _bindings;
  uint16_t _sourceProp; /* AM_PROP_* that set _source */
  uint64_t _nested, _weight; /* am_uikit_s_element weights: children, self */
}
@property(nonatomic) uint32_t nodeId;
@property(nonatomic) AmViewKind kind;
@property(nonatomic, strong) UIView *view, *nativeHostedView;
@property(nonatomic, strong) NSMutableArray<AMUIKitNode *> *children;
@property(nonatomic, weak) AMUIKitNode *parent;
@property(nonatomic) NSUInteger nonzeroChildZCount;
@property(nonatomic, weak) UIScrollView *presentationContent;
@property(nonatomic) CGRect layoutFrame;
@property(nonatomic) BOOL hasAppliedInitialFrame, nativeMounted, isIcon, chromeTinted;
@property(nonatomic, strong) NSString *pendingText;
@property(nonatomic, strong) UIRefreshControl *refreshControl;
@property(nonatomic, copy) NSString *imagePlaceholder, *nativeKind, *nativeConfig, *committedText, *chromeRole;
@property(atomic) uint64_t imageRequestGen;
@property(nonatomic, strong) NSURLSessionDataTask *imageTask;
@property(nonatomic) uint64_t mountGen;
@property(nonatomic) int64_t chromeBits; /* am_uikit_s_chrome_bits(chromeRole): id | AMC_* traits */
@property(nonatomic, strong) UIVisualEffectView *blurView;
@property(nonatomic, strong) UIColor *fgColor;
@end
@implementation AMUIKitNode @end

/* The registry borrows key bytes to Alien; only UIKit assigns strong slots. */
typedef struct { uint32_t key; AMUIKitNode *__strong value; } AMUIKitNodeEntry;
typedef struct { AMUIKitNodeEntry *entries; uint32_t cap, count; } AMUIKitNodeMap;

static int64_t node_map_index(const AMUIKitNodeMap *map, int64_t a, int64_t op) {
  const size_t stride = sizeof(*map->entries), off = offsetof(AMUIKitNodeEntry, key);
  return am_uikit_s_node_index(map->entries ? (uint8_t *)map->entries + off : NULL,
                               map->cap ? (int64_t)map->cap * (int64_t)stride - (int64_t)off : 0,
                               map->cap, stride, a, op);
}
static AMUIKitNode *node_map_get(const AMUIKitNodeMap *map, uint32_t key) {
  int64_t i = map->count ? node_map_index(map, key, 0) : -1;
  return i >= 0 ? map->entries[i].value : nil;
}
static void node_map_add(AMUIKitNodeMap *map, uint32_t key, AMUIKitNode *value) {
  int64_t i = node_map_index(map, key, 0);
  if (i < 0) return;
  map->entries[i].key = key; map->entries[i].value = value;
  ++map->count;
}
static AMUIKitNode *node_map_next(const AMUIKitNodeMap *map, uint32_t *i) {
  int64_t k = map->count ? node_map_index(map, *i, 2) : -1;
  *i = k < 0 ? map->cap : (uint32_t)k + 1;
  return k < 0 ? nil : map->entries[k].value;
}
static void node_map_clear(AMUIKitNodeMap *map) {
  if (!map->count) return;
  map->count = 0;
  for (uint32_t i = 0; i < map->cap; ++i)
    if (map->entries[i].key) { map->entries[i].key = 0; map->entries[i].value = nil; }
}
static bool node_map_reserve_insert(AMUIKitNodeMap *map) {
  int64_t cap = am_uikit_s_map_cap(map->count, map->cap);
  AMUIKitNodeEntry *entries = cap > 0 ? calloc((size_t)cap, sizeof(*entries)) : NULL;
  if (!entries) return cap == 0;
  AMUIKitNodeMap old = *map, grown = {entries, (uint32_t)cap, 0};
  for (uint32_t i = 0; i < old.cap; ++i)
    if (old.entries[i].key) node_map_add(&grown, old.entries[i].key, old.entries[i].value);
  *map = grown;
  node_map_clear(&old);
  free(old.entries);
  return true;
}
static void node_map_erase(AMUIKitNodeMap *map, uint32_t key) {
  int64_t hole = map->count ? node_map_index(map, key, 0) : -1;
  if (hole < 0 || !map->entries[hole].key) return;
  __attribute__((objc_precise_lifetime, unused)) AMUIKitNode *removed = map->entries[hole].value;
  for (int64_t i; (i = node_map_index(map, hole, 1)) >= 0; hole = i)
    map->entries[hole].value = map->entries[i].value;
  map->entries[hole].value = nil;
  --map->count;
}

#define PS_HAS(n, p) (((n)->_ps[0] >> ((p) - 1)) & 1U)
#define PS_VAL(n, p) ((int32_t)(n)->_ps[p])

@interface AMUIKitViewController () <UITextFieldDelegate, UIScrollViewDelegate> {
@package
  AMUIKitNodeMap _nodes;
  NSUInteger _effectBatches;
  __weak AMUIKitNode *_pendingFocus;
  AmAnimEngine _animEngine;
  AmAnimHandle _animSlotHandles[AM_ANIM_MAX_SLOTS];
  int64_t _animSt[2]; /* hero slot mask, pre-settle handle */
  AmHeroRect _animHeroFrom[AM_ANIM_MAX_SLOTS];
  AmHeroRect _animHeroTo[AM_ANIM_MAX_SLOTS];
  CFTimeInterval _animLastTs;
  int64_t _scrollSt[3]; /* epoch, sample seq, clamped y */
  NSMutableArray *_pools[AMP_BOX + 1];
  /* Screen id and pushing epoch per modal. */
  uint32_t _presIds[AM_IOS_MAX_PRESENT_DEPTH], _presEpochs[AM_IOS_MAX_PRESENT_DEPTH];
}
@property(nonatomic, strong) CADisplayLink *animDisplayLink;
@property(nonatomic) AmIosHost *alienHost;
@property(nonatomic) uint32_t uiProfile;
@property(nonatomic, strong) UIView *rootNodeView;
@property(nonatomic, strong) NSMutableArray *modalViews;
@property(nonatomic, strong) NSMutableArray<UIViewController *> *presentedSheets;
@property(nonatomic, strong) NSMutableDictionary<NSString *, AMUIKitNativeFactory *> *nativeViewFactories;
@property(nonatomic, strong) NSMutableDictionary<NSString *, AMNativeEffectHandlerBlock> *nativeEffectHandlers;
@property(nonatomic, copy) NSSet<NSString *> *allowedImageHostSet, *allowedDeepLinkHostSet;
@property(nonatomic) CGFloat keyboardBottomPt;
@property(nonatomic, strong) NSURLSession *imageSession;
@property(nonatomic) uint64_t nextImageReqGen, nextMountGen;
@property(nonatomic) BOOL suppressCallbacks, suppressAnimations, themeSwitching;
@property(nonatomic) int32_t displayScaleQ4;
/* Both caches depend on Dynamic Type. */
@property(nonatomic, strong) NSCache<NSNumber *, NSDictionary<NSAttributedStringKey, id> *> *measureAttrCache;
@property(nonatomic, strong) NSCache<NSString *, NSNumber *> *measureSizeCache;
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
@property(nonatomic, strong) UILabel *devErrorHudLabel;
#endif
- (void)sampleScroll:(AMUIKitNode *)node retry:(BOOL)retry;
- (void)stopAnimDisplayLink;
- (void)onAnimDisplayLink:(CADisplayLink *)link;
@end

static NSData *utf8(NSString *s) { return [s dataUsingEncoding:NSUTF8StringEncoding]; }
/* The session and display link retain their callbacks, never the host. */
@interface AMUIKitCallbackProxy : NSObject <NSURLSessionTaskDelegate>
@property(nonatomic, weak) AMUIKitViewController *controller;
@end
@implementation AMUIKitCallbackProxy
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest * _Nullable))completionHandler {
  (void)session; (void)task; (void)response;
  NSURL *u = request.URL;
  NSData *ud = utf8(u.absoluteString);
  /* Require the same HTTPS route and host allowlist on redirects. */
  BOOL ok = ud && am_ios_valid_image_uri(ud.bytes, ud.length) &&
            (am_uikit_s_img_src(ud.bytes, (int64_t)ud.length, 5, 0) & 7) == 5 && u.host &&
            [self.controller.allowedImageHostSet containsObject:u.host];
  completionHandler(ok ? request : nil);
}
- (void)onTick:(CADisplayLink *)link {
  AMUIKitViewController *vc = self.controller;
  if (vc) [vc onAnimDisplayLink:link];
  else [link invalidate];
}
@end

static const UIViewAutoresizing AMFlexible = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
static void assertMain(NSString *what) {
  (void)what; /* assertions may be compiled out */
  NSCAssert([NSThread isMainThread], @"%@ off main thread", what);
}
static AMUIKitViewController *VC(void *p) {
  assertMain(@"Alien UIKit mutation");
  return (__bridge AMUIKitViewController *)p;
}
static AMUIKitNode *N(AMUIKitViewController *v, uint32_t i) {
  return v ? node_map_get(&v->_nodes, i) : nil;
}
/* x as a UIView, else nil (a native sheet's NSNull modalViews entry). */
static UIView *asView(id x) {
  return [x isKindOfClass:UIView.class] ? (UIView *)x : nil;
}
static uint32_t viewEpoch(AMUIKitViewController *vc) { return am_ios_host_view_epoch(vc.alienHost); }
static char nodeIdKey;
static AMUIKitNode *nodeForView(AMUIKitViewController *vc, UIView *v) {
  NSNumber *key = v ? objc_getAssociatedObject(v, &nodeIdKey) : nil;
  AMUIKitNode *n = key ? N(vc, key.unsignedIntValue) : nil;
  return n.view == v ? n : nil;
}
static void applyFont(AMUIKitViewController *vc, AMUIKitNode *n);
static void withSuppressedCallbacks(AMUIKitViewController *vc, void (^body)(void)) {
  BOOL wasSuppressed = vc.suppressCallbacks;
  vc.suppressCallbacks = YES;
  body();
  vc.suppressCallbacks = wasSuppressed;
}
static void applyPendingText(AMUIKitViewController *vc, AMUIKitNode *n) {
  if (n.kind != AM_VIEW_TEXT_FIELD || n.pendingText == nil)
    return;
  UITextField *tf = (UITextField *)n.view;
  /* Marked text defers the write, not the commit. */
  int64_t ta = am_uikit_s_text_state(n->_tx, 1, tf.markedTextRange != nil);
  if (ta == 3) withSuppressedCallbacks(vc, ^{ tf.text = n.pendingText; });
  if (ta > 0) n.committedText = n.pendingText;
  if (ta < 2) return;
  (void)am_uikit_s_text_state(n->_tx, 2, ta);
  n.pendingText = nil;
}

/* Native callbacks may arrive off main. Keep synchronous delivery on the owner thread. */
static void onMain(dispatch_block_t callback) {
  if ([NSThread isMainThread]) callback();
  else dispatch_async(dispatch_get_main_queue(), callback);
}
/* UIView's getter returns only a label that was set. A control's override falls back to its text. */
static NSString *storedLabel(UIView *v) {
  SEL get = @selector(accessibilityLabel);
  return ((id (*)(id, SEL))[UIView instanceMethodForSelector:get])(v, get);
}
/* Reads as _appliedLabel did. Without super in both accessors, an explicit default looks computed. */
static NSString *heldLabel(UIView *hv, BOOL base) { return base ? storedLabel(hv) : hv.accessibilityLabel; }
/* Relabel the hosted view, or hand back its own label unless the view has since set another. */
static void nameHosted(AMUIKitNode *n, NSString *label) {
  UIView *hv = n.nativeHostedView;
  NSString *stored = hv ? storedLabel(hv) : nil, *now = stored ?: hv.accessibilityLabel;
  int64_t op = am_uikit_s_host_label(hv != nil, label != nil, [n->_appliedLabel isEqual:heldLabel(hv, n->_hostBase)]);
  if (op == 3) {
    hv.accessibilityLabel = nil; /* a subclass may store its own */
    n->_hostLabel = stored || ![now isEqual:hv.accessibilityLabel] ? [now copy] : nil;
  }
  if (op) hv.accessibilityLabel = op & 2 ? label : n->_hostLabel;
  n->_hostBase = op & 2 && storedLabel(hv);
  n->_appliedLabel = op & 2 ? [heldLabel(hv, n->_hostBase) copy] : nil;
  if (op < 2) n->_hostLabel = nil;
}
static void destroyNativeHostedView(AMUIKitViewController *vc, AMUIKitNode *n) {
  n.mountGen = ++vc.nextMountGen;
  UIView *hv = n.nativeHostedView;
  if (!hv) return;
  nameHosted(n, nil);
  AMUIKitNativeFactory *f = vc.nativeViewFactories[n.nativeKind];
  n.nativeHostedView = nil;
  n.nativeMounted = NO;
  @try { if (f.destroyBlock) f.destroyBlock(hv); } @catch (NSException *ex) { (void)ex; }
  [hv removeFromSuperview];
}

static void mountNativeHostedViewIfReady(AMUIKitViewController *vc, AMUIKitNode *n) {
  if (n.nativeMounted || !n.nativeKind.length) return;
  n.nativeMounted = YES;
  AMUIKitNativeFactory *f = vc.nativeViewFactories[n.nativeKind];
  if (!f.createBlock) return; /* Unregistered kind mounts inert empty UIView placeholder. */
  uint64_t capturedMountGen = n.mountGen;
  uint32_t nodeId = n.nodeId;
  __weak AMUIKitViewController *weakVC = vc;
  AMNativeEventEmitBlock emit = ^(int32_t code, uint32_t arg1, int32_t arg2, NSString *payload) {
    onMain(^{
      AMUIKitViewController *host = weakVC;
      AMUIKitNode *cur = N(host, nodeId); /* nil once the controller is gone */
      uint32_t hd = cur && cur.mountGen == capturedMountGen ? cur->_handlers[AM_EV_NATIVE_EVENT] : 0;
      if (!hd) return;
      NSData *d = utf8(payload ?: @"");
      if (!d || d.length > AM_NATIVE_EVENT_STR_MAX) return;
      (void)am_ios_host_send_native_event(host.alienHost, nodeId, hd, viewEpoch(host), code, arg1, arg2,
                                          d.bytes, (uint16_t)d.length, 0);
      [host dispatchCommittedEffects];
    });
  };
  UIView *hv = nil;
  @try { hv = f.createBlock(n.nativeKind, n.nativeConfig ?: @"", vc, emit); } @catch (NSException *ex) { (void)ex; }
  if (!hv) return;
  hv.frame = n.view.bounds;
  hv.autoresizingMask = AMFlexible;
  [n.view addSubview:hv];
  n.nativeHostedView = hv;
  nameHosted(n, n->_label);
}

static BOOL hostAllowsMotion(AMUIKitViewController *vc) {
  return !vc.suppressAnimations && !am_ios_host_is_bulk_update(vc.alienHost) &&
         !am_ios_host_is_full_reset(vc.alienHost);
}
static void applyVisualProps(AMUIKitViewController *vc, AMUIKitNode *n, dispatch_block_t changes, BOOL isColorOrAlpha,
                             dispatch_block_t completion) {
  int32_t ms = PS_VAL(n, AM_PROP_ANIM_DURATION_MS);
  BOOL skip = vc.themeSwitching || !hostAllowsMotion(vc) || !n.hasAppliedInitialFrame || ms <= 0;
  /* ap = {duration, stiffness, damping} */
  double ap[3] = {0};
  int64_t mode = am_uikit_s_anim_plan(ms, PS_VAL(n, AM_PROP_ANIM_CURVE),
      (skip ? 1 : 0) | (isColorOrAlpha ? 2 : 0) | (!skip && UIAccessibilityIsReduceMotionEnabled() ? 4 : 0), ap);
  if (mode <= 0) {
    changes();
    if (completion) completion();
    return;
  }
  id<UITimingCurveProvider> tp;
  if (mode == 1)
    tp = [[UISpringTimingParameters alloc] initWithMass:1.0 stiffness:ap[1] damping:ap[2]
                                        initialVelocity:CGVectorMake(0, 0)];
  else
    tp = [[UICubicTimingParameters alloc]
        initWithAnimationCurve:mode == 2 ? UIViewAnimationCurveLinear : UIViewAnimationCurveEaseInOut];
  UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:ap[0] timingParameters:tp];
  [anim addAnimations:changes];
  if (completion) [anim addCompletion:^(UIViewAnimatingPosition pos) { (void)pos; completion(); }];
  [anim startAnimation];
}

static CGAffineTransform nodeTransform(AMUIKitNode *n) {
  const uint32_t *xf = n->_ps + AM_PROP_SCALE_Q8;
  return am_uikit_build_transform((int32_t)xf[1], (int32_t)xf[2], (int32_t)xf[3], (int32_t)xf[0]);
}
static void applyTransform(AMUIKitViewController *vc, AMUIKitNode *n) {
  CGAffineTransform target = nodeTransform(n);
  CALayer *layer = n.view.layer;
  if (PS_VAL(n, AM_PROP_ANIM_DURATION_MS) <= 0 && layer.animationKeys.count)
    [layer removeAnimationForKey:@"transform"];
  BOOL change = layer.animationKeys.count || !CGAffineTransformEqualToTransform(n.view.transform, target);
  uint64_t gen = ++n->_appTransformGen;
  n->_appTransformAnimating = change;
  if (!change) return;
  __weak AMUIKitNode *wn = n;
  applyVisualProps(vc, n, ^{ n.view.transform = target; }, NO, ^{
    AMUIKitNode *sn = wn;
    if (sn && sn->_appTransformGen == gen) sn->_appTransformAnimating = NO;
  });
}

static uint64_t cancelImageLoad(AMUIKitViewController *vc, AMUIKitNode *n) {
  [n.imageTask cancel];
  n.imageTask = nil;
  n.imageRequestGen = ++vc.nextImageReqGen;
  return n.imageRequestGen;
}
/* Dismisses all native sheets and drops entries above keep; pres_plan keeps none under a sheet. */
static void dropModals(AMUIKitViewController *vc, NSUInteger keep) {
  for (UIViewController *sc in vc.presentedSheets)
    if (sc.presentingViewController)
      [sc dismissViewControllerAnimated:NO completion:nil];
  [vc.presentedSheets removeAllObjects];
  while (vc.modalViews.count > keep) {
    [asView(vc.modalViews.lastObject) removeFromSuperview];
    [vc.modalViews removeLastObject];
    vc->_presEpochs[vc.modalViews.count] = 0;
  }
}
static void detachNode(AMUIKitViewController *vc, AMUIKitNode *n) {
  UIView *v = n.view;
  if (vc->_pendingFocus == n) vc->_pendingFocus = nil;
  if (n.kind == AM_VIEW_TEXT_FIELD) ((UITextField *)v).delegate = nil;
  if ([v isKindOfClass:UIScrollView.class]) ((UIScrollView *)v).delegate = nil;
  if (v.isFirstResponder) [v resignFirstResponder];
  objc_setAssociatedObject(v, &nodeIdKey, nil, OBJC_ASSOCIATION_ASSIGN);
  if (n.kind == AM_VIEW_NATIVE) destroyNativeHostedView(vc, n);
  (void)cancelImageLoad(vc, n);
  [n.refreshControl endRefreshing];
  [n.blurView removeFromSuperview];
  [v removeFromSuperview];
}
static int ui_reset(void *c) {
  AMUIKitViewController *v = VC(c);
  BOOL wasSuppressed = v.suppressCallbacks;
  v.suppressCallbacks = YES;
  v.suppressAnimations = YES;
  [v stopAnimDisplayLink];
  am_anim_s_init(&v->_animEngine, sizeof(v->_animEngine));
  (void)am_uikit_s_anim_slot((uint16_t *)(void *)v->_animSlotHandles, v->_animSt, NULL, 0); /* all invalid */
  AMUIKitNode *n;
  for (uint32_t i = 0; (n = node_map_next(&v->_nodes, &i));) detachNode(v, n);
  dropModals(v, 0);
  node_map_clear(&v->_nodes);
  for (int k = AMP_LABEL; k <= AMP_BOX; ++k) [v->_pools[k] removeAllObjects];
  v.rootNodeView = nil;
  v.suppressAnimations = NO;
  v.suppressCallbacks = wasSuppressed;
  return AM_OK;
}
/* An unused view of v's class: UIKit's defaults vary by class and iOS release. */
static UIView *unusedLike(UIView *v) {
  static NSMutableDictionary<id<NSCopying>, UIView *> *views;
  if (!views) views = [NSMutableDictionary new];
  id<NSCopying> cls = (id<NSCopying>)v.class;
  return views[cls] ?: (views[cls] = [v.class new]);
}
/* UIKit computes whether a view is a VoiceOver element until it is set, so only syncAccessibility may write that. */
static void resetPooledView(UIView *v, int64_t pool) {
  UIView *d = unusedLike(v);
  v.gestureRecognizers = nil;
  if (pool == AMP_IMAGE) ((UIImageView *)v).image = nil;
  if (pool == AMP_LABEL) ((UILabel *)v).text = nil;
  v.transform = CGAffineTransformIdentity;
  v.alpha = 1; v.hidden = v.clipsToBounds = NO;
  v.userInteractionEnabled = d.userInteractionEnabled;
  v.opaque = d.opaque; v.backgroundColor = d.backgroundColor; v.tintColor = nil;
  v.tag = 0; v.frame = CGRectZero; v.autoresizingMask = UIViewAutoresizingNone;
  CALayer *ly = v.layer, *dl = d.layer;
  BOOL redraw = pool == AMP_BOX && ly.contents;
  ly.contents = nil;
  ly.cornerRadius = ly.borderWidth = ly.zPosition = ly.shadowOpacity = 0;
  ly.cornerCurve = dl.cornerCurve; ly.borderColor = dl.borderColor;
  ly.shadowRadius = dl.shadowRadius; ly.shadowOffset = dl.shadowOffset;
  ly.shadowColor = dl.shadowColor; ly.shadowPath = NULL; ly.mask = nil;
  [ly removeAllAnimations];
  v.accessibilityTraits = d.accessibilityTraits; v.accessibilityElementsHidden = v.accessibilityViewIsModal = NO;
  v.accessibilityLabel = v.accessibilityHint = v.accessibilityValue = v.accessibilityIdentifier = nil;
  if (redraw) [v setNeedsDisplay];
}
/* Update ancestors only when subtree activity changes. Never rescan siblings on insert or rebind. */
static void syncAccessibility(AMUIKitNode *n) {
  const int64_t traits[] = {UIAccessibilityTraitNone, UIAccessibilityTraitButton, UIAccessibilityTraitImage,
      UIAccessibilityTraitHeader, UIAccessibilityTraitLink, UIAccessibilityTraitStaticText,
      UIAccessibilityTraitUpdatesFrequently, UIAccessibilityTraitSearchField,
      UIAccessibilityTraitNotEnabled, UIAccessibilityTraitSelected};
  for (; n; n = n.parent) {
    UIView *v = n.view;
    int32_t mask = PS_VAL(n, AM_PROP_A11Y_TRAITS);
    v.accessibilityTraits = am_uikit_s_a11y_project(n->_intrinsic, n->_role, n->_bindings, mask, traits,
        (PS_HAS(n, AM_PROP_ENABLED) && !PS_VAL(n, AM_PROP_ENABLED)) ||
        ([v isKindOfClass:UIControl.class] && !((UIControl *)v).enabled));
    v.accessibilityElementsHidden = (mask & 4) != 0;
    NSString *name = n->_label;
    if (!name && am_uikit_s_a11y_caption(n.children.count, n->_nested, n->_bindings)) {
      AMUIKitNode *child = n.children.firstObject;
      if (child.kind == AM_VIEW_TEXT && !child.view.accessibilityElementsHidden) name = ((UILabel *)child.view).text;
    }
    int semantic = name.length ? (n.isIcon && !n->_role ? 1 : 2) : (n->_role ? 3 : 0);
    int64_t plan = am_uikit_s_element(n.kind, mask, n.children.count, n->_nested, semantic, n->_bindings);
    v.isAccessibilityElement = plan & 1;
    v.accessibilityLabel = (plan & 1) && name.length ? name : n->_label;
    uint64_t weight = plan >> 1;
    if (weight == n->_weight) break;
    if (n.parent) n.parent->_nested += weight - n->_weight;
    n->_weight = weight;
  }
}
static id popPooled(NSMutableArray *pool, Class cls) {
  id x = pool.lastObject;
  if (x) [pool removeLastObject];
  return x ?: [cls new];
}
static int ui_create(void *c, uint32_t id, AmViewKind k) {
  AMUIKitViewController *vc = VC(c);
  if (!id || N(vc, id)) return AM_ERR_INVALID;
  if (!node_map_reserve_insert(&vc->_nodes)) return AM_ERR_OOM;
  int64_t cp = am_uikit_s_kind_bits_v2(k);
  Class cls[7] = {UIView.class, UILabel.class, UIButton.class, UITextField.class, UISwitch.class,
                  UIImageView.class, UIScrollView.class};
  UIView *v = ((cp >> 4) & 7) == 2 ? [UIButton buttonWithType:UIButtonTypeCustom]
                                    : popPooled(vc->_pools[(cp >> 7) & 3], cls[(cp >> 4) & 7]);
  UIControl *control = (UIControl *)v;
  switch ((cp >> 4) & 7) {
  case 1:
    ((UILabel *)v).numberOfLines = 0;
    ((UILabel *)v).textColor = UIColor.labelColor;
    ((UILabel *)v).textAlignment = NSTextAlignmentNatural;
    break;
  case 2:
    [(UIButton *)v setTitleColor:UIColor.labelColor forState:UIControlStateNormal];
    [(UIButton *)v setTitleColor:UIColor.tertiaryLabelColor forState:UIControlStateDisabled];
    [control addTarget:vc action:@selector(buttonTouchDown:) forControlEvents:UIControlEventTouchDown];
    [control addTarget:vc action:@selector(buttonTouchUp:)
        forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    break;
  case 3:
    control.enabled = NO;
    ((UITextField *)v).delegate = vc;
    [control addTarget:vc action:@selector(controlChanged:)
        forControlEvents:UIControlEventEditingChanged | UIControlEventEditingDidEndOnExit];
    break;
  case 4:
    [control addTarget:vc action:@selector(controlChanged:) forControlEvents:UIControlEventValueChanged];
    break;
  case 5:
    v.contentMode = UIViewContentModeScaleAspectFit;
    break;
  case 6:
    ((UIScrollView *)v).contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    ((UIScrollView *)v).delegate = vc;
    break;
  }
  AMUIKitNode *n = [AMUIKitNode new];
  n.nodeId = id; n.kind = k; n.view = v; n->_clips = v.clipsToBounds;
  (void)am_uikit_s_list_state(n->_ls, 0, NULL, (cp & 512) != 0, 0, 0);
  (void)am_uikit_s_prop_state(n->_ps, 1, 0, 0);
  n->_intrinsic = k == AM_VIEW_TEXT ? UIAccessibilityTraitStaticText : k == AM_VIEW_IMAGE ? UIAccessibilityTraitImage :
                  v.accessibilityTraits & ~UIAccessibilityTraitNotEnabled;
  syncAccessibility(n);
  n.mountGen = ++vc.nextMountGen;
  n.committedText = @"";
  node_map_add(&vc->_nodes, id, n);
  objc_setAssociatedObject(v, &nodeIdKey, @(id), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  if (cp & 1) applyFont(vc, n);
  return AM_OK;
}
static int ui_destroy(void *c, uint32_t id) {
  AMUIKitViewController *v = VC(c);
  AMUIKitNode *n = N(v, id);
  if (!n) return AM_ERR_INVALID;
  detachNode(v, n);
  if (v.rootNodeView == n.view) v.rootNodeView = nil;
  int64_t pool = (am_uikit_s_kind_bits_v2(n.kind) >> 1) & 3;
  NSMutableArray *pl = v->_pools[pool]; /* nil for pool 0 */
  if (pl && pl.count < 64 && n.view.subviews.count == 0 && n.chromeRole.length == 0) {
    resetPooledView(n.view, pool);
    [pl addObject:n.view];
  }
  node_map_erase(&v->_nodes, id);
  return AM_OK;
}
#include "AMUIKitHostChrome.h"

static int ui_root(void *c, uint32_t id) {
  AMUIKitViewController *v = VC(c);
  [v.rootNodeView removeFromSuperview];
  v.rootNodeView = nil;
  if (!id) return AM_OK;
  AMUIKitNode *n = N(v, id);
  if (!n) return AM_ERR_INVALID;
  v.rootNodeView = n.view;
  [v.view insertSubview:n.view atIndex:0];
  applyFrame(v, n);
  return AM_OK;
}

/* Keep logical indexing separate from UIKit's drawing and hit-test order.
 * Move only the affected view, relative to Alien siblings, never decoration. */
static void ui_place(AMUIKitNode *p, AMUIKitNode *child, NSUInteger at) {
  NSUInteger cnt = p.children.count;
  /* zp = {before idx, before z, after idx, after z, child z} */
  int64_t zp[5] = {-1, 0, -1, 0, PS_VAL(child, AM_PROP_Z_INDEX)};
  (void)am_uikit_s_z_place(zp, (int64_t)at, -1, 0, p.nonzeroChildZCount ? 0 : (int64_t)cnt);
  for (NSUInteger i = 0; p.nonzeroChildZCount && i < cnt; ++i)
    (void)am_uikit_s_z_place(zp, (int64_t)at, (int64_t)i, PS_VAL(p.children[i], AM_PROP_Z_INDEX), (int64_t)cnt);
  AMUIKitNode *before = zp[0] >= 0 && (uint64_t)zp[0] < cnt ? p.children[(NSUInteger)zp[0]] : nil;
  AMUIKitNode *after = zp[2] >= 0 && (uint64_t)zp[2] < cnt ? p.children[(NSUInteger)zp[2]] : nil;
  if (after) [p.view insertSubview:child.view belowSubview:after.view];
  else if (before) [p.view insertSubview:child.view aboveSubview:before.view];
  else if (child.view.superview != p.view) [p.view addSubview:child.view];
}
static int ui_insert(void *c, uint32_t p, uint32_t id, uint32_t at) {
  AMUIKitViewController *v = VC(c);
  AMUIKitNode *a = N(v, p), *b = N(v, id);
  if (!a || !b || at > a.children.count) return AM_ERR_INVALID;
  if (!a.children) a.children = [NSMutableArray new];
  [a.children insertObject:b atIndex:at];
  b.parent = a;
  a->_nested += b->_weight;
  syncAccessibility(a);
  a.nonzeroChildZCount += PS_VAL(b, AM_PROP_Z_INDEX) != 0;
  ui_place(a, b, at);
  UIColor *chromeTint = activeTintedChromeColorForNode(b);
  if (chromeTint) applyTintedChromeColor(v, b, chromeTint);
  if (b.presentationContent) applyFrame(v, b);
  return AM_OK;
}
static int ui_remove(void *c, uint32_t p, uint32_t id) {
  AMUIKitViewController *v = VC(c);
  AMUIKitNode *a = N(v, p), *b = N(v, id);
  if (!a || !b || b.view.superview != a.view) return AM_ERR_INVALID;
  [a.children removeObjectIdenticalTo:b];
  a->_nested -= b->_weight;
  syncAccessibility(a);
  a.nonzeroChildZCount -= PS_VAL(b, AM_PROP_Z_INDEX) != 0;
  BOOL wasInTintedChrome = !(b.chromeBits & AMC_TINTED) && activeTintedChromeColorForNode(a) != nil;
  b.parent = nil;
  [b.view removeFromSuperview];
  if (wasInTintedChrome) restoreTintedChromeSubtree(v, b);
  return AM_OK;
}
static int ui_move(void *c, uint32_t p, uint32_t id, uint32_t at) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *a = N(vc, p), *b = N(vc, id);
  if (!a || !b || b.view.superview != a.view || at >= a.children.count) return AM_ERR_INVALID;
  if (a.children[at] != b) {
    [a.children removeObjectIdenticalTo:b];
    [a.children insertObject:b atIndex:at];
    ui_place(a, b, at);
  }
  return AM_OK;
}
static int ui_frame(void *c, uint32_t id, int32_t x, int32_t y, int32_t w, int32_t h) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n) return AM_ERR_INVALID;
  CGRect next = CGRectMake(pt(x), pt(y), pt(w), pt(h));
  BOOL needsChromeSync = n.blurView != nil || (!n.chromeTinted && (n.chromeBits & AMC_TINTED));
  if (n.hasAppliedInitialFrame && !n.presentationContent && !needsChromeSync && CGRectEqualToRect(n.layoutFrame, next))
    return AM_OK;
  withSuppressedCallbacks(vc, ^{
    n.layoutFrame = next;
    applyFrame(vc, n);
    if (n.kind == AM_VIEW_SCROLL_VIEW || n.kind == AM_VIEW_LAZY_LIST) {
      UIScrollView *s = (UIScrollView *)n.view;
      if (s.contentSize.width != s.bounds.size.width)
        s.contentSize = CGSizeMake(s.bounds.size.width, s.contentSize.height);
    }
  });
  return AM_OK;
}
/* Only the latest request survives late binding, attachment or a user-initiated focus transfer. */
static void focusIfDesired(AMUIKitViewController *vc, AMUIKitNode *n, BOOL direct) {
  if (!vc || !n || (!direct && vc->_pendingFocus != n)) return;
  UITextField *tf = (UITextField *)n.view;
  BOOL want = PS_VAL(n, AM_PROP_FOCUSED), visible = tf.window && tf.enabled;
  int64_t action = am_uikit_s_focus(want, direct, visible, tf.isFirstResponder);
  if (want) vc->_pendingFocus = tf.isFirstResponder ? nil : n;
  else if (vc->_pendingFocus == n) vc->_pendingFocus = nil;
  if (action == 1) [tf resignFirstResponder];
  if (action == 2 && [tf becomeFirstResponder] && vc->_pendingFocus == n) vc->_pendingFocus = nil;
  if (direct && vc->_pendingFocus == n) {
    __weak AMUIKitNode *wn = n;
    __weak AMUIKitViewController *owner = vc;
    dispatch_async(dispatch_get_main_queue(), ^{ focusIfDesired(owner, wn, NO); });
  }
}
static int ui_i32(void *c, uint32_t id, uint16_t p, int32_t x) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n) return AM_ERR_INVALID;
  UIView *v = n.view;
  if (p == AM_PROP_FOCUSED && x && PS_VAL(n, AM_PROP_FOCUSED)) return AM_OK;
  int64_t ps = am_uikit_s_prop_state(n->_ps, 0, p, x);
  int64_t r = am_uikit_s_prop_write(p, x, n.kind, n.chromeBits, ps | (ps == 2 && v.layer.animationKeys.count ? 16 : 0) |
                                    (n.isIcon ? 32 : 0) | (n->_handlers[AM_EV_TEXT_CHANGE] ? 64 : 0) |
                                    (n.chromeTinted ? 128 : 0) | (n.blurView ? 256 : 0));
  if (r <= 0) return AM_OK;
  int64_t op = r & 255, arg = r >> 16;
  BOOL b = (r >> 8) & 1, alt = (r >> 9) & 1;
  BOOL wasSuppressed = vc.suppressCallbacks;
  vc.suppressCallbacks = wasSuppressed || (r & 1024);
  if (op == AM_PROP_BG_RGBA) {
    if (alt) applyChromeRootTheme(vc, n, b);
    else applyVisualProps(vc, n, ^{ v.backgroundColor = color(x); }, YES, nil);
  } else if (op == AM_PROP_FG_RGBA) {
    n.fgColor = color(x);
    (void)setNodeFg(n, nil, 0);
  } else if (op == AM_PROP_FONT_SIZE_Q4)
    applyFont(vc, n);
  else if (op == AM_PROP_RADIUS_Q4) {
    if (b) {
      v.layer.cornerRadius = pt(x);
      v.layer.cornerCurve = kCACornerCurveContinuous;
    }
    if (alt) syncChromeLayout(vc, n);
  } else if (op == AM_PROP_BORDER_W_Q4)
    v.layer.borderWidth = pt(x);
  else if (op == AM_PROP_BORDER_RGBA)
    v.layer.borderColor = color(x).CGColor;
  else if (op == AM_PROP_OPACITY_Q8) {
    CGFloat alpha = (CGFloat)x / 255.0;
    if (v.layer.animationKeys.count || v.alpha != alpha)
      applyVisualProps(vc, n, ^{ v.alpha = alpha; }, YES, nil);
  } else if (op == AM_PROP_Z_INDEX) {
    AMUIKitNode *parent = n.parent;
    parent.nonzeroChildZCount += (NSUInteger)arg - 1U;
    if (parent) ui_place(parent, n, [parent.children indexOfObjectIdenticalTo:n]);
  } else if (op == AM_PROP_CHECKED)
    [(UISwitch *)v setOn:b animated:NO];
  else if (op == AM_PROP_ENABLED) {
    if (alt) ((UIControl *)v).enabled = b;
    else v.userInteractionEnabled = b;
    syncAccessibility(n);
    if (b && n.kind == AM_VIEW_TEXT_FIELD) focusIfDesired(vc, n, NO);
  } else if (op == AM_PROP_CLIP)
    v.clipsToBounds = b, n->_clips = x != 0;
  else if (op == AM_PROP_TEXT_REV) {
    (void)am_uikit_s_text_state(n->_tx, 0, x);
    applyPendingText(vc, n);
  } else if (op == AM_PROP_MAX_LINES)
    ((UILabel *)v).numberOfLines = x;
  else if (op == AM_PROP_TEXT_ALIGN)
    ((NSObject<AMTextStyle> *)v).textAlignment = (NSTextAlignment)arg;
  else if (op == AM_PROP_SCROLL_CONTENT_H) {
    n->_ls[AML_CONTENT_H] = x;
    ((UIScrollView *)v).contentSize = CGSizeMake(v.bounds.size.width, pt(x));
  } else if (op == AM_PROP_IMAGE_FIT)
    ((UIImageView *)v).contentMode = (UIViewContentMode)arg;
  else if (op == AM_PROP_SCALE_Q8)
    applyTransform(vc, n);
  else if (op == AM_PROP_INPUT_TYPE) {
    UITextField *tf = (UITextField *)v;
    tf.secureTextEntry = b;
    tf.keyboardType = (UIKeyboardType)arg;
    tf.autocapitalizationType = alt ? UITextAutocapitalizationTypeNone : UITextAutocapitalizationTypeSentences;
    tf.autocorrectionType = alt ? UITextAutocorrectionTypeNo : UITextAutocorrectionTypeDefault;
  } else if (op == AM_PROP_RETURN_KEY)
    ((UITextField *)v).returnKeyType = (UIReturnKeyType)arg;
  else if (op == AM_PROP_FOCUSED) {
    focusIfDesired(vc, n, YES);
  } else if (op == AM_PROP_NAV_TRANSITION) {
    if (v.superview && [vc.modalViews containsObject:v.superview]) v.superview.tag = arg;
  } else if (op == AM_PROP_REFRESHING) {
    if (b) [n.refreshControl beginRefreshing];
    else [n.refreshControl endRefreshing];
  } else if (op == AM_PROP_A11Y_TRAITS) {
    syncAccessibility(n);
    if (n.kind == AM_VIEW_TEXT && n.parent.children.count == 1) syncAccessibility(n.parent);
  }
  vc.suppressCallbacks = wasSuppressed;
  return AM_OK;
}
static NSString *S(const uint8_t *s, uint16_t n) {
  return n ? [[NSString alloc] initWithBytes:s length:n encoding:NSUTF8StringEncoding] ?: @"" : @"";
}
static AMUIKitNode *imageGenOwner(AMUIKitViewController *vc, AMUIKitNode *n, uint64_t gen) {
  return n && N(vc, n.nodeId) == n && n.kind == AM_VIEW_IMAGE && n.imageRequestGen == gen ? n : nil;
}
/* Apply only to the original request. Placeholders also require an empty, non-icon view for the same key. */
static BOOL decodeBundledOffMain(AMUIKitViewController *vc, AMUIKitNode *n, NSString *key, BOOL placeholder) {
  NSString *bp = bundledPhotoPath(key);
  if (!bp) return NO;
  static NSOperationQueue *q = nil; /* main thread only */
  if (!q) {
    q = [NSOperationQueue new];
    q.name = @"com.alien.touch.photo_decode";
    q.qualityOfService = NSQualityOfServiceUserInitiated;
    q.maxConcurrentOperationCount = 4;
  }
  uint64_t reqGen = n.imageRequestGen;
  __weak AMUIKitViewController *wvc = vc;
  __weak AMUIKitNode *wn = n;
  [q addOperationWithBlock:^{
    AMUIKitNode *bn = wn;
    if (!wvc || !bn || bn.imageRequestGen != reqGen) return;
    UIImage *ready = [photoAssetCache() objectForKey:key];
    if (!ready) {
      UIImage *raw = [UIImage imageWithContentsOfFile:bp];
      if (!raw || bn.imageRequestGen != reqGen) return;
      ready = preparedForDisplay(raw);
      cachePhoto(ready, key);
    }
    if (bn.imageRequestGen != reqGen) return;
    dispatch_async(dispatch_get_main_queue(), ^{
      AMUIKitNode *sn = imageGenOwner(wvc, wn, reqGen);
      UIImageView *siv = (UIImageView *)sn.view;
      if (sn && (!placeholder || (!siv.image && !sn.isIcon && [sn.imagePlaceholder isEqualToString:key])))
        siv.image = ready;
    });
  }];
  return YES;
}
/* Cache hit for k, else imageNamed when tryNamed (cached), applied to iv: the bundled path always writes a named
 * hit, other writes need a different or contents-less view. 0 miss, 1 hit left alone, 2 hit written; k may be nil. */
static int64_t applyCachedPhoto(UIImageView *iv, NSString *k, BOOL tryNamed, BOOL clearOnMiss) {
  UIImage *im = k.length ? [photoAssetCache() objectForKey:k] : nil;
  UIImage *named = im || !tryNamed || !k.length ? nil : [UIImage imageNamed:k];
  if (named) cachePhoto(named, k);
  UIImage *hit = named ?: im;
  BOOL write = (named && !clearOnMiss) || ((hit || clearOnMiss) && (iv.image != hit || iv.layer.contents == nil));
  if (write) iv.image = hit;
  return hit ? (write ? 2 : 1) : 0;
}
static void showPlaceholder(AMUIKitViewController *vc, AMUIKitNode *n, UIImageView *iv) {
  NSString *k = n.isIcon ? nil : n.imagePlaceholder;
  if (!applyCachedPhoto(iv, k, YES, YES) && k.length)
    (void)decodeBundledOffMain(vc, n, k, YES);
}
static void loadBundledImageOffMain(AMUIKitViewController *vc, AMUIKitNode *n,
                                    UIImageView *iv, NSString *assetKey, BOOL tryNamed) {
  int64_t hit = applyCachedPhoto(iv, assetKey, tryNamed, NO);
  if (hit == 2) prefetchBundledPhotoSiblings(assetKey);
  if (hit) return;
  showPlaceholder(vc, n, iv);
  if (decodeBundledOffMain(vc, n, assetKey, NO)) prefetchBundledPhotoSiblings(assetKey);
}
/* Allowlist before cache lookup. Apply every remote hit, but only deliver a decoded miss to its generation. */
static void fetchRemoteImage(AMUIKitViewController *vc, AMUIKitNode *n, UIImageView *iv, NSString *x, uint64_t reqGen) {
  NSURL *url = [NSURL URLWithString:x];
  if (!url.host || ![vc.allowedImageHostSet containsObject:url.host]) {
    showPlaceholder(vc, n, iv);
    return;
  }
  UIImage *cached = [photoAssetCache() objectForKey:x];
  if (cached) { iv.image = cached; return; }
  if (!vc.imageSession) {
    NSURLSessionConfiguration *sc = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    sc.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyNever;
    sc.URLCache = nil;
    AMUIKitCallbackProxy *del = [AMUIKitCallbackProxy new];
    del.controller = vc;
    vc.imageSession = [NSURLSession sessionWithConfiguration:sc delegate:del delegateQueue:nil];
  }
  __weak AMUIKitViewController *wvc = vc;
  __weak AMUIKitNode *wn = n;
  n.imageTask = [vc.imageSession dataTaskWithURL:url
      completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        /* Check status and length before data.bytes flattens the body. */
        NSInteger sc = [resp isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        NSUInteger dl = data.length;
        if (err || sc != 200 || dl == 0 || dl > (4U << 20) || !am_uikit_s_img_gate(data.bytes, (int64_t)dl, 0, sc, 0))
          return;
        UIImage *decoded = [UIImage imageWithData:data];
        CGImageRef cg = decoded.CGImage;
        int64_t cost = cg ? am_uikit_s_img_gate(NULL, 0, 1, (int64_t)CGImageGetWidth(cg),
                                                (int64_t)CGImageGetHeight(cg)) : 0;
        if (cost <= 0) return;
        UIImage *ready = preparedForDisplay(decoded);
        [photoAssetCache() setObject:ready forKey:x cost:(NSUInteger)cost];
        dispatch_async(dispatch_get_main_queue(), ^{
          UIImageView *siv = (UIImageView *)imageGenOwner(wvc, wn, reqGen).view; /* nil once stale */
          siv.image = ready;
        });
      }];
  [n.imageTask resume];
}
static int ui_str(void *c, uint32_t id, uint16_t p, const uint8_t *s, uint16_t z) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n) return AM_ERR_INVALID;
  NSString *x = S(s, z);
  /* (b, bl) = the UTF-8 bytes of x for the leaf routes: S() drops one leading BOM, and invalid UTF-8 decodes to @"". */
  int bom = z >= 3 && s[0] == 0xEF && s[1] == 0xBB && s[2] == 0xBF ? 3 : 0;
  const uint8_t *b = bom ? s + 3 : s;
  uint16_t bl = x.length ? (uint16_t)(z - bom) : 0;
  if (p == AM_PROP_TEXT) {
    int64_t ts = am_uikit_s_view_slot(n.kind, 0, 3); /* applyFont targets: 1 button, 2 label, 3 field */
    UILabel *lb = ts == 2 ? (UILabel *)n.view : nil;
    UIButton *btn = ts == 1 ? (UIButton *)n.view : nil;
    if (lb && ![lb.text isEqualToString:x]) {
      lb.text = x;
      if (n.parent.children.count == 1) syncAccessibility(n.parent);
    }
    if (btn && ![[btn titleForState:UIControlStateNormal] isEqualToString:x])
      [UIView performWithoutAnimation:^{ [btn setTitle:x forState:UIControlStateNormal]; }];
    if (ts == 3) {
      n.pendingText = x;
      applyPendingText(vc, n);
    }
  } else if (p == AM_PROP_PLACEHOLDER && n.kind == AM_VIEW_TEXT_FIELD)
    ((UITextField *)n.view).placeholder = x;
  else if (p == AM_PROP_IMAGE_PLACEHOLDER && n.kind == AM_VIEW_IMAGE) {
    n.imagePlaceholder = x;
    if (!((UIImageView *)n.view).image)
      showPlaceholder(vc, n, (UIImageView *)n.view);
  } else if ((p == AM_PROP_ASSET_ID || p == AM_PROP_IMAGE_URI) && n.kind == AM_VIEW_IMAGE) {
    /* Invalidate even a placeholder decode when an empty URI keeps an icon. */
    uint64_t reqGen = cancelImageLoad(vc, n);
    BOOL uri = p == AM_PROP_IMAGE_URI;
    int64_t f = (uri ? 1 : 0) | (n.isIcon ? 2 : 0) | (uri && am_ios_valid_image_uri(b, bl) ? 4 : 0) |
                (PS_HAS(n, AM_PROP_IMAGE_FIT) ? 8 : 0);
    /* route | set mode << 3 | mode << 4 | ASCII key offset << 8 */
    int64_t r = am_uikit_s_img_src(b, bl, f, PS_VAL(n, AM_PROP_IMAGE_FIT));
    if (r <= 0)
      return AM_OK;
    UIImageView *iv = (UIImageView *)n.view;
    uint16_t off = (uint16_t)(r >> 8);
    NSString *key = off ? [x substringFromIndex:off] : x; /* ASCII icon: / bundle:// prefix: off bytes == off units */
    n.isIcon = (r & 7) == 1;
    n->_source = x, n->_sourceProp = p;
    if (n->_label) syncAccessibility(n);
    UIViewContentMode mode = (UIViewContentMode)((r >> 4) & 3);
    if ((r & 8) && iv.contentMode != mode) iv.contentMode = mode;
    if (r & 8) iv.clipsToBounds = n->_clips = !n.isIcon;
    UIColor *chromeTint = n.isIcon ? activeTintedChromeColorForNode(n) : nil;
    iv.tintColor = !n.isIcon ? nil : chromeTint ?: (PS_HAS(n, AM_PROP_FG_RGBA) ? n.fgColor : UIColor.labelColor);
    switch (r & 7) {
    case 1: {
      UIImage *tmpl = sfTemplate(key, CHROME_ID(n) == AMC_HEART_BURST);
      if (iv.image != tmpl || (tmpl != nil && iv.layer.contents == nil))
        iv.image = tmpl;
      break;
    }
    case 2:
    case 3:
      loadBundledImageOffMain(vc, n, iv, key, (r & 7) == 2);
      break;
    case 4:
      showPlaceholder(vc, n, iv);
      break;
    case 5:
      fetchRemoteImage(vc, n, iv, x, reqGen);
      break;
    }
  } else if (p == AM_PROP_A11Y_LABEL) {
    n->_label = x.length ? x : nil;
    syncAccessibility(n);
    nameHosted(n, n->_label);
  } else if (p == AM_PROP_A11Y_ROLE) {
    n->_role = 0;
    if ([x hasPrefix:@"chrome:"]) {
      applyChromeRole(vc, n, x, b, bl);
    } else {
      clearChromeRole(vc, n);
      n->_role = (uint8_t)am_uikit_s_a11y_role(b, bl);
    }
    syncAccessibility(n);
  } else if (p == AM_PROP_TEST_ID)
    n.view.accessibilityIdentifier = x.length ? x : nil;
  else if (p == AM_PROP_NATIVE_KIND && n.kind == AM_VIEW_NATIVE) {
    n.nativeKind = x;
    mountNativeHostedViewIfReady(vc, n);
  } else if (p == AM_PROP_NATIVE_CONFIG && n.kind == AM_VIEW_NATIVE) {
    n.nativeConfig = x;
    AMUIKitNativeFactory *f = n.nativeHostedView ? vc.nativeViewFactories[n.nativeKind] : nil;
    if (!f.updateBlock) return AM_OK;
    nameHosted(n, nil); /* the block may set its own */
    @try {
      f.updateBlock(n.nativeHostedView, x);
      nameHosted(n, n->_label);
    } @catch (NSException *ex) { (void)ex; destroyNativeHostedView(vc, n); }
  }
  return AM_OK;
}
/* Unset nav transition == the host default push slide 2 (prop state init), as the tag. */
static int ui_unset(void *c, uint32_t id, uint16_t p) {
  static const uint8_t e[1] = {0};
  if (am_profile_prop_i32_admitted(AM_PROFILE_UI_V1, p))
    return ui_i32(c, id, p, p == AM_PROP_NAV_TRANSITION ? 2 : am_prop_i32_default(p));
  return ui_str(c, id, p, e, 0);
}
static int ui_bind(void *c, uint32_t id, uint8_t ev, uint32_t hd, uint32_t ep,
                   uint64_t incarnation, uint32_t gen, uint32_t jump) {
  AMUIKitViewController *vc = VC(c);
  AMUIKitNode *n = N(vc, id);
  if (!n || ev > AM_EV_KIND_MAX_UI || !am_profile_event_bindable(AM_PROFILE_UI_V1, n.kind, ev)) return AM_ERR_INVALID;
  (void)ep;
  double gc[7];
  int64_t gb = am_uikit_s_bind(ev, n.kind, hd, n->_ps, ev == AM_EV_REFRESH && n.refreshControl, gc);
  n->_handlers[ev] = hd;
  if (hd && (ev != AM_EV_TAP || gb > 0)) n->_bindings |= 1U << ev;
  else n->_bindings &= ~(1U << ev);
  if (gb == 1)
    (void)am_uikit_s_list_state(n->_ls, 1, NULL, (int64_t)incarnation, gen, jump);
  else if (gb == 2 || gb == 3) {
    UIButton *b = (UIButton *)n.view;
    [b removeTarget:vc action:@selector(touchFired:) forControlEvents:UIControlEventTouchUpInside];
    if (gb == 3) [b addTarget:vc action:@selector(touchFired:) forControlEvents:UIControlEventTouchUpInside];
  } else if (gb == 4 || gb == 5)
    ((UITextField *)n.view).enabled = gb == 5;
  else if (gb == 6) {
    [n.refreshControl endRefreshing];
    ((UIScrollView *)n.view).refreshControl = n.refreshControl = nil;
  } else if (gb == 7 || gb == 8) {
    UIRefreshControl *rc = [UIRefreshControl new];
    [rc addTarget:vc action:@selector(touchFired:) forControlEvents:UIControlEventValueChanged];
    ((UIScrollView *)n.view).refreshControl = n.refreshControl = rc;
    if (gb == 8) [rc beginRefreshing];
  } else if (gb > 255) { /* leaf-pinned: class 1..5, slots and peer < AMG_SLOTS */
    Class cls[5] = {UITapGestureRecognizer.class, UIPinchGestureRecognizer.class, UIPanGestureRecognizer.class,
                    UILongPressGestureRecognizer.class, UISwipeGestureRecognizer.class};
    int64_t pr = ((gb >> 12) & 15) - 1, ci = (gb >> 8) & 15; /* 1 tap, 2 pinch, 3 pan, 4 long press, 5 swipe */
    for (int64_t k = 0, s = gb & 15; k < ((gb >> 4) & 15); ++k, ++s) {
      UIGestureRecognizer *g = hd ? [[cls[ci - 1] alloc] initWithTarget:vc action:@selector(touchFired:)] : nil;
      if (g && ci == 1) ((UITapGestureRecognizer *)g).numberOfTapsRequired = (NSUInteger)gc[0];
      if (g && ci == 4) {
        ((UILongPressGestureRecognizer *)g).minimumPressDuration = gc[1];
        ((UILongPressGestureRecognizer *)g).allowableMovement = gc[2];
      }
      if (g && ci == 5) /* the leaf binds exactly the four swipe slots */
        ((UISwipeGestureRecognizer *)g).direction = (UISwipeGestureRecognizerDirection)gc[3 + k];
      if (g && pr >= 0 && n->_gr[pr]) {
        if (gb & 0x10000) [n->_gr[pr] requireGestureRecognizerToFail:g];
        else [g requireGestureRecognizerToFail:n->_gr[pr]];
      }
      if (n->_gr[s]) [n.view removeGestureRecognizer:n->_gr[s]]; /* swap the slot: detach, attach (nil unbinds) */
      if (g) {
        n.view.userInteractionEnabled = n->_ps[AM_PROP_ENABLED] != 0;
        [n.view addGestureRecognizer:g];
      }
      n->_gr[s] = g;
    }
  }
  syncAccessibility(n);
  if (gb == 5) focusIfDesired(vc, n, NO);
  return AM_OK;
}
static int ui_tap(void *c, uint32_t id, uint32_t hd, uint32_t ep) {
  return ui_bind(c, id, AM_EV_TAP, hd, ep, 0, 0, 0);
}
#include "AMUIKitHostPresent.h"

@implementation AMUIKitViewController
- (instancetype)initWithPolicyMask:(uint32_t)mask {
  return [self initWithPolicyMask:mask slabConfig:NULL];
}
- (instancetype)initWithPolicyMask:(uint32_t)mask slabConfig:(const AmSlabConfig *)cfg {
  return [self initWithProfile:AM_PROFILE_LEGACY_V1 policyMask:mask slabConfig:cfg];
}
- (instancetype)initWithProfile:(uint32_t)profile policyMask:(uint32_t)mask slabConfig:(const AmSlabConfig *)cfg {
  if ((self = [super init])) {
    _uiProfile = profile;
    _modalViews = [NSMutableArray new];
    _presentedSheets = [NSMutableArray new];
    _nativeViewFactories = [NSMutableDictionary new];
    _nativeEffectHandlers = [NSMutableDictionary new];
    _displayScaleQ4 = AM_SCALE_Q4_MIN;
    _measureAttrCache = newCache(128, @"com.alien.touch.ui_measure.attrs"); /* a few dozen font variants at most */
    _measureSizeCache = newCache(256, @"com.alien.touch.ui_measure.sizes");
    for (int k = AMP_LABEL; k <= AMP_BOX; ++k) _pools[k] = [NSMutableArray arrayWithCapacity:64];
    AMUIKitOps o = am_uikit_host_ops();
    _alienHost = am_ios_host_create_with_config_profile(profile, mask, &o, (__bridge void *)self,
                                                        cfg ? cfg : &AM_SLAB_MAX);
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(contentSizeCategoryDidChange:)
               name:UIContentSizeCategoryDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(keyboardWillChangeFrame:) name:UIKeyboardWillChangeFrameNotification
             object:nil];
    [nc addObserver:self selector:@selector(keyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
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
  NSString *host = url.host; /* nil for a nil url; a nil allowlist admits no host */
  if (!_alienHost || !host || ![_allowedDeepLinkHostSet containsObject:host]) return NO;
  /* Bound UTF-16 units before UTF-8 conversion. NSURL.path would decode the route. */
  NSString *raw = url.absoluteString;
  NSData *rd = raw.length <= 8U + 2048U + host.length ? utf8(raw) : nil;
  const uint8_t *rb = rd.bytes;
  NSData *hd = utf8(host);
  int64_t sl = am_uikit_s_deep_route(rb, (int64_t)rd.length, hd.bytes, (int64_t)hd.length);
  if (sl < 0) return NO;
  const uint8_t *path = sl ? rb + sl : (const uint8_t *)"/";
  size_t pathLen = sl ? rd.length - (size_t)sl : 1U;
  if (!am_ios_valid_deep_link_route(path, pathLen)) return NO;
  if (am_ios_host_enqueue_deep_link(_alienHost, path, (uint16_t)pathLen) != AM_OK) return NO;
  (void)am_ios_host_drain_deep_link(_alienHost, 0);
  [self dispatchCommittedEffects];
  return YES;
}
- (void)registerNativeViewKind:(NSString *)kind create:(AMNativeViewCreateBlock)createBlock
                        update:(AMNativeViewUpdateBlock)updateBlock destroy:(AMNativeViewDestroyBlock)destroyBlock {
  if (!kind.length || !createBlock) return;
  AMUIKitNativeFactory *f = [AMUIKitNativeFactory new];
  f.createBlock = createBlock; f.updateBlock = updateBlock; f.destroyBlock = destroyBlock;
  _nativeViewFactories[kind] = f;
}
- (void)registerNativeEffectService:(NSString *)serviceId handler:(AMNativeEffectHandlerBlock)handler {
  if (!serviceId.length || !handler) return;
  _nativeEffectHandlers[serviceId] = [handler copy];
}
- (void)registerStandardNativeEffects {
  __weak AMUIKitViewController *weakSelf = self;
  AMNativeEffectHandlerBlock h = ^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid;
    BOOL clipboard = [svc isEqualToString:@"native.clipboard"], openUrl = [svc isEqualToString:@"native.open_url"];
    NSData *d = utf8(body);
    AmNativeServiceArgs args;
    if (!d || am_validate_native_service_json(svc.UTF8String, d.bytes, d.length, &args) != AM_OK) {
      done(AM_ERR_DISPATCH_FAILED, clipboard ? @"invalid clipboard payload"
                                             : openUrl ? @"invalid url payload" : @"invalid share payload");
      return;
    }
    if (clipboard) {
      UIPasteboard.generalPasteboard.string = S(args.text, (uint16_t)args.text_len);
      done(AM_OK, @"");
      return;
    }
    NSURL *u = args.has_url ? [NSURL URLWithString:S(args.url, (uint16_t)args.url_len)] : nil;
    if (openUrl) {
      if (!u) { done(AM_ERR_DISPATCH_FAILED, @"bad url"); return; }
      [UIApplication.sharedApplication openURL:u options:@{} completionHandler:^(BOOL ok) {
        done(ok ? AM_OK : AM_ERR_UNAVAILABLE, @"");
      }];
      return;
    }
    AMUIKitViewController *host = weakSelf;
    NSMutableArray *items = [NSMutableArray new];
    if (args.has_text) [items addObject:S(args.text, (uint16_t)args.text_len)]; /* validated UTF-8 */
    if (u) [items addObject:u];
    UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:items
                                                                       applicationActivities:nil];
    avc.completionWithItemsHandler = ^(UIActivityType at, BOOL completed, NSArray *ri, NSError *e2) {
      (void)at; (void)ri; (void)e2;
      done(completed ? AM_OK : AM_ERR_CANCELLED, @"");
    };
    UIPopoverPresentationController *pop = avc.popoverPresentationController;
    UIView *root = pop ? host.view : nil;
    if (root) {
      pop.sourceView = root;
      pop.sourceRect = CGRectMake(CGRectGetMidX(root.bounds), CGRectGetMidY(root.bounds), 1.0, 1.0);
      pop.permittedArrowDirections = 0;
    }
    [host presentViewController:avc animated:YES completion:nil];
  };
  for (NSString *svc in @[ @"native.clipboard", @"native.open_url", @"native.share" ])
    [self registerNativeEffectService:svc handler:h];
}
/* Ack each snapshot before callbacks. Queue nested batches FIFO without recursing or blocking the next commit. */
- (void)dispatchCommittedEffects {
  const uint8_t *ef = NULL;
  uint32_t len = 0;
  if (am_ios_host_read_effects(_alienHost, &ef, &len) != AM_OK || !ef || !len) return;
  NSData *copy = [NSData dataWithBytes:ef length:len];
  if (!copy || am_ios_host_ack_effects(_alienHost) != AM_OK || len <= AM_AMEF_HDR_SIZE) return;
  __weak AMUIKitViewController *owner = self;
  dispatch_block_t run = ^{
    AMUIKitViewController *vc = owner;
    if (!vc) return;
    @try { [vc dispatchBatch:copy]; } @finally { --vc->_effectBatches; }
  };
  if (++_effectBatches == 1) run();
  else dispatch_async(dispatch_get_main_queue(), run);
}
/* A reentrant turn needs a queue hop with owned bytes. Only a failed turn needs quarantine. */
static void deliverReceipt(AMUIKitViewController *vc, int kind, uint32_t eid, uint32_t epoch,
                           int32_t status, NSData *data, uint16_t len, int flags, unsigned retries) {
  AmIosHost *h = vc.alienHost;
  while (h && epoch == am_app_committed_code_epoch(am_ios_host_app(h))) {
    int rc;
    if (!flags && kind == AM_EV_EFFECT_RESULT)
      rc = am_ios_host_send_effect_result(h, eid, status, epoch, data.bytes, len, 0);
    else {
      uint8_t ev[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
      int64_t hdr[] = {flags, am_ios_host_view_epoch(h), am_ios_host_frame_seq(h), 1};
      int64_t rec[] = {kind, 0, 0, 0, 0, eid, 0, epoch, 0, 0};
      if (am_ios_s_amev_write(ev, sizeof ev, NULL, 0, hdr, rec) != sizeof ev) return;
      rc = am_ios_host_step_raw(h, ev, sizeof ev);
    }
    if (rc == AM_ERR_BUSY) {
      __weak AMUIKitViewController *owner = vc;
      if (retries) dispatch_async(dispatch_get_main_queue(), ^{
        deliverReceipt(owner, kind, eid, epoch, status, data, len, flags, retries - 1);
      });
      return;
    }
    if (rc == AM_OK || flags) { [vc dispatchCommittedEffects]; return; }
    flags = AM_EV_FLAG_QUARANTINE_ASYNC;
  }
}
- (void)dispatchBatch:(NSData *)copy {
  const uint8_t *b = copy.bytes;
  int64_t ec[7] = {0}, er;
  __weak AMUIKitViewController *weakSelf = self;
  while ((er = am_uikit_s_amef_next(b, (int64_t)copy.length, ec)) >= 0) {
    if (!er) continue;
    uint32_t eid = (uint32_t)ec[1], codeEpoch = (uint32_t)ec[6];
    if (codeEpoch != am_app_committed_code_epoch(am_ios_host_app(_alienHost))) break;
    if (er == 2 || er == 4) { /* HTTP / storage are unsupported, but their pending slot needs a receipt. */
      int32_t deny = er == 4 ? AM_ERR_POLICY_DENIED : 0;
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, ec[3] * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        deliverReceipt(weakSelf, deny ? AM_EV_EFFECT_RESULT : AM_EV_TIMER, eid, codeEpoch, deny, nil, 0, 0, 3);
      });
      continue;
    }
    if (er == 3) {
      const UIImpactFeedbackStyle styles[] = {UIImpactFeedbackStyleLight, UIImpactFeedbackStyleMedium,
                                             UIImpactFeedbackStyleHeavy};
      if (ec[3] == 3) [[UISelectionFeedbackGenerator new] selectionChanged];
      else [[[UIImpactFeedbackGenerator alloc] initWithStyle:styles[ec[3]]] impactOccurred];
      continue;
    }
    const uint8_t *p = b + ec[2];
    NSUInteger lf = (NSUInteger)ec[3], plen = (NSUInteger)ec[4];
    NSString *svc = S(p, (uint16_t)lf), *body = S(p + lf + 1, (uint16_t)(plen - lf - 1));
    AMNativeEffectHandlerBlock h = _nativeEffectHandlers[svc];
    __block BOOL completed = NO;
    AMNativeEffectCompleteBlock done = ^(int32_t status, NSString *detail) {
      onMain(^{
        if (completed) return;
        completed = YES;
        NSData *d = utf8(detail);
        uint16_t len = (uint16_t)am_uikit_s_utf8_clamp(d.bytes, (int64_t)d.length, UINT16_MAX);
        deliverReceipt(weakSelf, AM_EV_EFFECT_RESULT, eid, codeEpoch, status, d, len, 0, 3);
      });
    };
    if (h) h(eid, svc, body, done); else done(AM_ERR_POLICY_DENIED, @"unregistered service");
  }
}
- (void)textFieldDidBeginEditing:(UITextField *)field { (void)field; _pendingFocus = nil; }
- (void)viewDidAppear:(BOOL)animated {
  [super viewDidAppear:animated];
  focusIfDesired(self, _pendingFocus, NO);
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = UIColor.systemBackgroundColor;
}
- (UIStatusBarStyle)preferredStatusBarStyle {
  return self.overrideUserInterfaceStyle == UIUserInterfaceStyleDark ? UIStatusBarStyleLightContent
             : UIStatusBarStyleDarkContent;
}
#ifndef ALIEN_TOUCH_AOT_ONLY
- (int)loadBytecodeData:(NSData *)d {
  return am_ios_host_load_bytecode(_alienHost, d.bytes, d.length);
}
#endif
- (int)registerAotModule:(const AmAotVTable *)vtable {
  return am_ios_host_register_aot(_alienHost, vtable);
}
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
static int reloadTail(AMUIKitViewController *vc, int rc) {
  if (rc == AM_OK) {
    [vc clearDevErrorHud];
    [vc dispatchCommittedEffects];
  } else if (rc != AM_ERR_THREAD) {
    [vc showDevErrorHud:[NSString stringWithFormat:@"reload failed (rc=%d)", rc]];
  }
  return rc;
}
/* One bytecode reload with implicit layer actions off, so a patch lands as a single frame. */
static int reloadBytes(AMUIKitViewController *vc, NSData *d, int (^load)(void)) {
  if (!vc.alienHost || !d.length) return AM_ERR_INVALID;
  [CATransaction begin];
  [CATransaction setDisableActions:YES];
  int rc = load();
  [CATransaction commit];
  return reloadTail(vc, rc);
}
- (int)hotReloadDiffWithBytecodeData:(NSData *)d {
  return reloadBytes(self, d, ^{ return am_ios_host_hot_reload_diff(_alienHost, d.bytes, d.length, NULL, 0); });
}
- (int)hotReloadLiveWithBytecodeData:(NSData *)d flags:(uint32_t)flags {
  return reloadBytes(self, d, ^{ return am_ios_host_hot_reload_live(_alienHost, d.bytes, d.length, flags, NULL); });
}
- (int)hotReloadDeltaAmdp:(NSData *)amdp baseAmbc:(NSData *)baseAmbc flags:(uint32_t)flags outAmbc:(NSData **)outAmbc {
  /* Base + 2 * delta + 4 KiB, capped; empty / oversized inputs -> -1. */
  int64_t cap = am_uikit_s_delta_cap((int64_t)baseAmbc.length, (int64_t)amdp.length, AM_BC_MAX_BYTES);
  if (!_alienHost || cap < 0) return AM_ERR_INVALID;
  NSMutableData *patched = [NSMutableData dataWithLength:(NSUInteger)cap];
  if (!patched) return AM_ERR_OOM;
  size_t patchedLen = 0;
  int rc = am_bc_apply_delta_unverified(baseAmbc.bytes, baseAmbc.length, amdp.bytes, amdp.length,
                             patched.mutableBytes, (size_t)cap, &patchedLen);
  if (rc != AM_OK) return rc;
  patched.length = patchedLen;
  rc = [self hotReloadLiveWithBytecodeData:patched flags:flags];
  if (rc == AM_OK && outAmbc != NULL) *outAmbc = [patched copy];
  return rc;
}
- (void)showDevErrorHud:(NSString *)message {
  UILabel *lbl = _devErrorHudLabel;
  if (!lbl) {
    lbl = [UILabel new];
    lbl.numberOfLines = 3;
    lbl.font = [UIFont monospacedSystemFontOfSize:11.0 weight:UIFontWeightSemibold];
    lbl.textColor = [UIColor whiteColor];
    lbl.backgroundColor = [UIColor colorWithRed:0.65 green:0.10 blue:0.12 alpha:0.94];
    lbl.layer.cornerRadius = 10.0;
    lbl.layer.masksToBounds = YES;
    lbl.textAlignment = NSTextAlignmentLeft;
    _devErrorHudLabel = lbl;
  }
  if (lbl.superview != self.view) [self.view addSubview:lbl];
  lbl.text = [NSString stringWithFormat:@"  AlienTouch: %@", message ?: @"compile error"];
  lbl.frame = CGRectMake(12.0, self.view.safeAreaInsets.top + 8.0,
                         MAX(120.0, self.view.bounds.size.width - 24.0), 46.0);
  [self.view bringSubviewToFront:lbl];
}
- (void)clearDevErrorHud {
  [_devErrorHudLabel removeFromSuperview];
  _devErrorHudLabel = nil;
}
- (int)startGestureTape { return am_ios_host_tape_start(_alienHost); }
- (void)stopGestureTape { (void)am_ios_host_tape_stop(_alienHost); }
- (uint32_t)gestureTapeCount { return am_ios_host_tape_count(_alienHost); }
- (int)hotReloadReplayTapeWithBytecodeData:(NSData *)d flags:(uint32_t)flags {
  if (!_alienHost || !d.length) return AM_ERR_INVALID;
  AmTapeReplayReport rep = {.failed_turn_idx = -1};
  int rc = reloadTail(self, am_ios_host_tape_replay_reload(_alienHost, d.bytes, d.length, flags, &rep));
  if (rc != AM_OK && rep.failed_turn_idx >= 0) /* rolled back: keep the last good UI, name the turn */
    [self showDevErrorHud:[NSString stringWithFormat:@"gesture replay trapped at turn %d (rc=%d)",
                                                     (int)rep.failed_turn_idx, rc]];
  return rc;
}
#endif
- (void)keyboardWillChangeFrame:(NSNotification *)note {
  NSValue *v = note.userInfo[UIKeyboardFrameEndUserInfoKey];
  if (!v || !self.viewIfLoaded.window) return;
  CGRect endLocal = [self.view convertRect:v.CGRectValue fromView:nil];
  _keyboardBottomPt = am_uikit_s_kb_inset(self.view.bounds.size.width, self.view.bounds.size.height,
                                          endLocal.origin.y, endLocal.size.width, endLocal.size.height);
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
  assertMain(@"Alien viewport");
  UIView *view = self.viewIfLoaded;
  if (!_alienHost || !view.window || view.bounds.size.width <= 0) return AM_ERR_INVALID;
  UIEdgeInsets x = view.safeAreaInsets;
  /* Batch Q4: {width, height, top, bottom, left, right, keyboard, display scale}. */
  const double pts[8] = {view.bounds.size.width, view.bounds.size.height, x.top, x.bottom, x.left, x.right,
                         _keyboardBottomPt, view.traitCollection.displayScale};
  int32_t q[8] = {0};
  (void)am_uikit_s_q4_vec(pts, (uint32_t *)(void *)q, 8);
  _displayScaleQ4 = MAX(AM_SCALE_Q4_MIN, q[7]);
  BOOL insets = _uiProfile == AM_PROFILE_WAVE3_V1;
  int rc = insets ? am_ios_host_send_viewport_insets(_alienHost, q[0], q[1], q[2], q[3], q[4], q[5], q[6],
                                                    _displayScaleQ4, reset, 0)
                  : (reset ? am_ios_host_send_viewport_reset : am_ios_host_send_viewport)(
                        _alienHost, q[0], q[1], q[2], q[3], _displayScaleQ4);
  [self dispatchCommittedEffects];
  if (insets && rc == AM_OK && am_ios_host_drain_deep_link(_alienHost, 0) == AM_OK) [self dispatchCommittedEffects];
  return rc;
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  int r = [self sendViewportRequestReset:NO];
  if (r != AM_OK && r != AM_ERR_INVALID) NSLog(@"Alien viewport: %d", r);
}
- (void)contentSizeCategoryDidChange:(NSNotification *)notification {
  (void)notification;
  assertMain(@"Dynamic Type");
  [_measureAttrCache removeAllObjects];
  [_measureSizeCache removeAllObjects];
  _themeSwitching = NO;
  AMUIKitNode *n;
  for (uint32_t i = 0; (n = node_map_next(&_nodes, &i));) applyFont(self, n);
  int r = am_ios_host_invalidate_measure_env(_alienHost);
  if (r == AM_OK) r = [self sendViewportRequestReset:YES];
  if (r != AM_OK) NSLog(@"Alien Dynamic Type reset: %d", r);
}
/* Press feedback (phase 0 touch down, 1 touch up, 2 tap pop): alpha, immediate and animated scale. */
static void pressFeedback(UIView *v, AMUIKitNode *n, int64_t phase) {
  if (!n) return;
  double o[6];
  int64_t f = (UIAccessibilityIsReduceMotionEnabled() ? 1 : 0) | (n->_appTransformAnimating ? 2 : 0) |
              (v.alpha != 1.0 ? 8 : 0);
  int64_t a = am_uikit_s_feedback(phase, n->_ps, n.kind, n.chromeBits, f, o);
  if (a < 0) return;
  if (a & 1) v.alpha = o[0];
  if (a & 2) v.transform = CGAffineTransformMakeScale(o[1], o[1]);
  if (!(a & 4)) return;
  CGAffineTransform t = CGAffineTransformMakeScale(o[2], o[2]);
  UIViewAnimationOptions opt = UIViewAnimationOptionAllowUserInteraction;
  if (o[4] > 0.0)
    [UIView animateWithDuration:o[3] delay:0 usingSpringWithDamping:o[4] initialSpringVelocity:o[5] options:opt
                     animations:^{ v.transform = t; } completion:nil];
  else
    [UIView animateWithDuration:o[3] delay:0 options:opt | UIViewAnimationOptionCurveEaseOut
                     animations:^{ v.transform = t; } completion:nil];
}
- (void)buttonTouchDown:(UIButton *)b { pressFeedback(b, nodeForView(self, b), 0); }
- (void)buttonTouchUp:(UIButton *)b { pressFeedback(b, nodeForView(self, b), 1); }
/* Gesture plan: handler << 24 | tap pop << 16 | event. */
- (void)touchFired:(id)sender {
  assertMain(@"Alien touch");
  UIGestureRecognizer *g = [sender isKindOfClass:UIGestureRecognizer.class] ? (UIGestureRecognizer *)sender : nil;
  UIRefreshControl *rc = [sender isKindOfClass:UIRefreshControl.class] ? (UIRefreshControl *)sender : nil;
  AMUIKitNode *n = nodeForView(self, g ? g.view : rc ? rc.superview : (UIView *)sender);
  int64_t k = g ? 0 : rc ? AMG_REFRESH : AMG_BUTTON;
  while (n && g && k < AMG_SLOTS && n->_gr[k] != g) ++k;
  if (!n || (g ? k >= AMG_SLOTS : rc ? n.refreshControl != rc : n.kind != AM_VIEW_BUTTON)) {
    [rc endRefreshing]; /* a stale or unbound pull never spins forever */
    return;
  }
  UIPanGestureRecognizer *pg = k == 3 ? (UIPanGestureRecognizer *)g : nil; /* slots 2 pinch, 3 pan */
  UIView *pv = n.view.superview ?: self.view, *tapped = n.view;
  CGPoint loc = g ? [g locationInView:n.view] : CGPointZero;
  CGPoint tr = pg ? [pg translationInView:pv] : CGPointZero, vel = pg ? [pg velocityInView:pv] : CGPointZero;
  CGFloat sc = k == 2 ? ((UIPinchGestureRecognizer *)g).scale : 1.0;
  double gv[8] = {loc.x, loc.y, tr.x, tr.y, vel.x, vel.y, sc, n->_pinchStartScale};
  int32_t q[4]; /* AM_EV_* record args a0, a1, a2, a4 */
  int64_t ev = am_uikit_s_bound_fire(k, g.state, gv, (uint32_t *)(void *)q, n->_handlers);
  n->_pinchStartScale = gv[7]; /* a pinch begin captures the clamped start scale */
  if (!ev) { [rc endRefreshing]; return; }
  (void)am_ios_host_send_gesture(_alienHost, (uint8_t)ev, n.nodeId, (uint32_t)(ev >> 24), viewEpoch(self), q, 0);
  [self dispatchCommittedEffects];
  if ((ev & 0x10000) && N(self, n.nodeId) == n && n.view == tapped) pressFeedback(tapped, n, 2);
}
- (void)controlChanged:(UIControl *)sender {
  assertMain(@"Alien control edit");
  AMUIKitNode *n = _suppressCallbacks ? nil : nodeForView(self, sender);
  if (!n) return;
  if (n.kind == AM_VIEW_TOGGLE) {
    UISwitch *s = (UISwitch *)sender;
    uint32_t hd = n->_handlers[AM_EV_TOGGLE];
    if (hd) {
      (void)am_ios_host_send_toggle(_alienHost, n.nodeId, hd, viewEpoch(self), s.on, 0);
      [self dispatchCommittedEffects];
    }
    /* The model may decline the toggle without emitting a property patch. */
    if (N(self, n.nodeId) == n && s.on != (n->_ps[AM_PROP_CHECKED] != 0))
      withSuppressedCallbacks(self, ^{ [s setOn:n->_ps[AM_PROP_CHECKED] != 0 animated:NO]; });
    return;
  }
  UITextField *f = (UITextField *)sender;
  uint32_t hd = n->_handlers[AM_EV_TEXT_CHANGE];
  if (n.kind != AM_VIEW_TEXT_FIELD || !hd || f.markedTextRange) return;
  NSData *d = utf8(f.text ?: @"");
  uint32_t oldRev = n->_tx[0]; /* local edit revision */
  /* -1 revision rollover reset, 0 oversized edit, else the next even local revision. */
  int64_t rev = am_uikit_s_text_rev(n->_ps[AM_PROP_TEXT_REV], oldRev, d ? (int64_t)d.length : -1);
  int rc = AM_ERR_INVALID;
  if (rev > 0) {
    n->_tx[0] = (uint32_t)rev;
    rc = am_ios_host_send_text_change(_alienHost, n.nodeId, hd, viewEpoch(self), (uint32_t)rev,
                                      d.bytes, (uint16_t)d.length, 0);
  }
  if (rc == AM_OK) {
    if (N(self, n.nodeId) == n) n.committedText = f.text ?: @"";
    [self dispatchCommittedEffects];
    return;
  }
  if (N(self, n.nodeId) != n) return;
  n->_tx[0] = oldRev;
  withSuppressedCallbacks(self, ^{ f.text = n.committedText ?: @""; });
  if (rev < 0 && (rc = [self sendViewportRequestReset:YES]) != AM_OK)
    NSLog(@"Alien text revision reset: %d", rc);
}
static bool pendingScroll(AmIosHost *host, uint32_t node, int64_t *y) {
  bool pending = false;
  return am_ios_host_get_scroll_state(host, node, NULL, NULL, NULL, y, &pending) == AM_OK && pending;
}
- (void)scrollViewDidScroll:(UIScrollView *)s {
  assertMain(@"Alien scroll");
  if (!_suppressCallbacks) [self sampleScroll:nodeForView(self, s) retry:NO];
}
- (void)sampleScroll:(AMUIKitNode *)n retry:(BOOL)retry {
  int64_t y = 0;
  if (!n || (retry && (N(self, n.nodeId) != n || !pendingScroll(_alienHost, n.nodeId, &y)))) return;
  UIScrollView *s = (UIScrollView *)n.view;
  int32_t h = q4(s.bounds.size.height);
  if (n.kind == AM_VIEW_LAZY_LIST && (n->_ls[AML_PARKED] || h <= 0)) return;
  if (!retry) y = am_uikit_s_list_state(n->_ls, 6, NULL, q4(s.contentOffset.y), 0, 0);
  uint32_t ep = viewEpoch(self);
  int64_t seq = am_uikit_s_scroll_sample(_scrollSt, ep, y, n->_ls[AML_CONTENT_H], h);
  if (seq < 0) { (void)[self sendViewportRequestReset:YES]; return; }
  /* Lazy windows still need scroll samples when there is no app handler. */
  int rc = am_ios_host_send_scroll_provenance(_alienHost, n.nodeId, n->_handlers[AM_EV_SCROLL], ep,
      (uint64_t)n->_ls[AML_INC], (uint32_t)n->_ls[AML_GEN], (uint32_t)n->_ls[AML_JUMP], (uint32_t)seq,
      _scrollSt[2], h, 0, 0);
  if (rc == AM_OK) [self dispatchCommittedEffects];
  if (rc == AM_ERR_BUSY || N(self, n.nodeId) != n) return;
  if (rc != AM_OK) snapScroll(self, n, s, n->_ls[AML_COMMITTED], NULL);
  else if (!pendingScroll(_alienHost, n.nodeId, NULL)) /* Re-read the native offset after a possible jump. */
    (void)am_uikit_s_list_state(n->_ls, 5, NULL, q4(s.contentOffset.y), q4(s.bounds.size.height), 0);
}
- (UIScrollView *)primaryScrollView {
  AMUIKitNode *n;
  for (uint32_t i = 0; (n = node_map_next(&_nodes, &i));)
    if (n.kind == AM_VIEW_SCROLL_VIEW || n.kind == AM_VIEW_LAZY_LIST)
      return (UIScrollView *)n.view;
  return nil;
}
- (NSInteger)topPresentationTag {
  return am_ios_s_modal_tag(_presIds, (int64_t)_modalViews.count);
}
- (UIView *)topPresentationOverlay {
  return asView(_modalViews.lastObject);
}
- (UIViewController *)topPresentationSheet {
  return _presentedSheets.lastObject;
}
- (uint32_t)presentationEpoch { /* sheets hold an entry too */
  NSUInteger n = _modalViews.count;
  return n && n <= AM_IOS_MAX_PRESENT_DEPTH ? _presEpochs[n - 1] : 0;
}
- (uint64_t)activeInstanceId { return 0; }
- (void)dismissSheet:(UIViewController *)sc instance:(uint64_t)inst epoch:(uint32_t)ep depth:(uint32_t)depth {
  if (!sc || sc != self.topPresentationSheet || inst != self.activeInstanceId) return;
  (void)am_ios_host_send_dismiss_modal(_alienHost, ep, depth, 0);
  [self dispatchCommittedEffects];
}
- (void)dismissPresentation:(UIButton *)sender {
  assertMain(@"Alien dismissal");
  int64_t depth = am_uikit_s_dismiss(_presIds, (int64_t)_modalViews.count, sender.tag);
  UIView *overlay = depth < 0 ? nil : asView(_modalViews[depth]);
  if (!overlay || ![sender isDescendantOfView:overlay]) return;
  (void)am_ios_host_send_dismiss_modal(_alienHost, viewEpoch(self), (uint32_t)depth, 0);
  [self dispatchCommittedEffects];
}
#include "AMUIKitHostAnim.h"
- (void)dealloc {
  [self stopAnimDisplayLink];
  [NSNotificationCenter.defaultCenter removeObserver:self];
  [_imageSession invalidateAndCancel];
  am_ios_host_destroy(_alienHost);
  /* A cached hosted view outlives its node: hand its label back on main. */
  AMUIKitNode *n;
  for (uint32_t i = 0; (n = node_map_next(&_nodes, &i));) {
    UIView *hv = n.nativeHostedView;
    BOOL base = n->_hostBase;
    NSString *applied = n->_appliedLabel, *own = n->_hostLabel;
    if (applied) onMain(^{
      if ([applied isEqual:heldLabel(hv, base)]) hv.accessibilityLabel = own;
    });
  }
  node_map_clear(&_nodes);
  free(_nodes.entries);
}
@end

#else
#include "AMUIKitHost.h"
AMUIKitOps am_uikit_host_ops(void) {
  AMUIKitOps o = {0};
  return o;
}
#endif
