/* Apple SDK regressions. Exercise the same native projection callbacks used
 * by Pass 2, without manufacturing wire patches or relying on swipe timing. */
#include "../AMUIKitHost.h"
#include "../am_ios_leaf_s.h"
#import <UIKit/UIKit.h>

#define CHECK(condition) do { \
  if (!(condition)) { \
    NSLog(@"UIKit projection check failed at %s:%d: %s", __FILE__, __LINE__, #condition); \
    return NO; \
  } \
} while (0)

static BOOL windowAt(AMUIKitOps ops, void *ctx, AmIosListWindow *w, UIScrollView *s, CGFloat y) {
  return ops.list_window(ctx, 1, w) == AM_OK && s.contentOffset.y == y;
}

static BOOL checkList(AMUIKitViewController *vc, AMUIKitOps ops) {
  void *ctx = (__bridge void *)vc;
  CHECK(ops.create_view(ctx, 1, AM_VIEW_LAZY_LIST) == AM_OK);
  CHECK(ops.set_root(ctx, 1) == AM_OK);
  UIScrollView *scroll = [vc primaryScrollView];
  CHECK(scroll != nil);
  const int64_t y = INT64_C(4294967680);
  AmIosListWindow w = {
      .list_id = 42, .first_idx = (uint32_t)(y / 640 - 1),
      .item_h_q4 = 640, .content_h_q4 = y + 640000,
      .logical_base_y_q4 = y - 6400, .window_origin_y_q4 = y - 640,
      .restore_scroll_y_q4 = y, .bind_incarnation = 1};
  w.end_idx = w.first_idx + 16;
  CHECK(ops.set_frame(ctx, 1, 0, 0, 3200, 1600) == AM_OK);
  CHECK(windowAt(ops, ctx, &w, scroll, 400));

  w.restore_scroll_y_q4 = y + 640;
  CHECK(windowAt(ops, ctx, &w, scroll, 400));
  w.first_idx += 2;
  w.end_idx += 2;
  w.window_origin_y_q4 += 1280;
  CHECK(windowAt(ops, ctx, &w, scroll, 440));

  // BIND_EVENT can already carry the new provenance when LIST_WINDOW arrives.
  w.jump_seq = 1;
  w.bind_incarnation = 2;
  w.restore_scroll_y_q4 = y + 1280;
  CHECK(ops.bind_event(ctx, 1, AM_EV_SCROLL, 0, 1, 2, 0, 1) == AM_OK);
  CHECK(windowAt(ops, ctx, &w, scroll, 480));

  CHECK(ops.set_frame(ctx, 1, 0, 0, 3200, 0) == AM_OK);
  CHECK(windowAt(ops, ctx, &w, scroll, 0));
  w.jump_seq = 2;
  w.bind_incarnation = 3;
  w.logical_base_y_q4 += 640;
  w.restore_scroll_y_q4 = y + 1920;
  CHECK(windowAt(ops, ctx, &w, scroll, 0));
  CHECK(ops.scroll_to(ctx, 1, w.restore_scroll_y_q4, 2, 3, false) == AM_OK);
  CHECK(scroll.contentOffset.y == 0);
  CHECK(ops.set_frame(ctx, 1, 0, 0, 3200, 1600) == AM_OK);
  CHECK(windowAt(ops, ctx, &w, scroll, 480));
  w.logical_base_y_q4 -= 640;
  CHECK(windowAt(ops, ctx, &w, scroll, 520));
  return YES;
}

static BOOL checkNodeRegistry(AMUIKitViewController *vc, AMUIKitOps ops) {
  void *ctx = (__bridge void *)vc;
  // Collide at the last bucket of the initial table to force wraparound.
  uint32_t ids[9], empty[64] = {0}; /* an empty 16-bucket index probes at the home bucket */
  for (uint32_t key = UINT32_MAX, n = 0; n < 9; --key)
    if (am_uikit_s_node_index(empty, 16, key, 0) == 15)
      ids[n++] = key;
  CHECK(ops.create_view(ctx, 0, AM_VIEW_BOX) == AM_ERR_INVALID);
  for (uint32_t i = 0; i < 8; ++i)
    CHECK(ops.create_view(ctx, ids[i], AM_VIEW_BOX) == AM_OK);
  CHECK(ops.create_view(ctx, ids[3], AM_VIEW_BOX) == AM_ERR_INVALID);
  CHECK(ops.destroy_view(ctx, ids[3]) == AM_OK);
  CHECK(ops.set_frame(ctx, ids[3], 0, 0, 16, 16) == AM_ERR_INVALID);
  for (uint32_t i = 0; i < 8; ++i)
    if (i != 3)
      CHECK(ops.set_frame(ctx, ids[i], 0, 0, 16, 16) == AM_OK);
  CHECK(ops.create_view(ctx, ids[3], AM_VIEW_BOX) == AM_OK);
  CHECK(ops.create_view(ctx, ids[8], AM_VIEW_SCROLL_VIEW) == AM_OK);
  for (uint32_t i = 0; i < 9; ++i)
    CHECK(ops.set_frame(ctx, ids[i], 0, 0, 16, 16) == AM_OK);
  __weak UIScrollView *scroll;
  @autoreleasepool {
    scroll = [vc primaryScrollView];
    CHECK(scroll != nil && ops.reset_all(ctx) == AM_OK);
  }
  CHECK(scroll == nil && [vc primaryScrollView] == nil);
  CHECK(ops.set_frame(ctx, ids[0], 0, 0, 16, 16) == AM_ERR_INVALID);
  CHECK(ops.create_view(ctx, ids[0], AM_VIEW_BOX) == AM_OK);
  return ops.reset_all(ctx) == AM_OK;
}

static BOOL checkOrder(AMUIKitViewController *vc, AMUIKitOps ops) {
  void *ctx = (__bridge void *)vc;
  CHECK(ops.create_view(ctx, 1, AM_VIEW_BOX) == AM_OK);
  CHECK(ops.set_root(ctx, 1) == AM_OK);
  for (uint32_t i = 1; i <= 3; ++i) {
    if (i > 1)
      CHECK(ops.create_view(ctx, i, AM_VIEW_BOX) == AM_OK);
    CHECK(ops.set_frame(ctx, i, 0, 0, 3200, 1600) == AM_OK);
  }
  CHECK(ops.set_prop_i32(ctx, 2, AM_PROP_Z_INDEX, 4) == AM_OK);
  CHECK(ops.insert_child(ctx, 1, 2, 0) == AM_OK);
  CHECK(ops.insert_child(ctx, 1, 3, 1) == AM_OK);
  UIView *root = vc.view.subviews.firstObject;
  CHECK(root.subviews.count == 2);
  UIView *a = root.subviews.lastObject, *b = root.subviews.firstObject;
  CGPoint touch = CGPointMake(10, 10);
  CHECK([root hitTest:touch withEvent:nil] == a);
  CHECK(ops.unset_prop(ctx, 2, AM_PROP_Z_INDEX) == AM_OK);
  CHECK([root hitTest:touch withEvent:nil] == b);
  CHECK(ops.move_child(ctx, 1, 3, 0) == AM_OK);
  CHECK([root hitTest:touch withEvent:nil] == a);
  CHECK(ops.set_prop_i32(ctx, 2, AM_PROP_Z_INDEX, -4) == AM_OK);
  CHECK([root hitTest:touch withEvent:nil] == b);
  return YES;
}

static BOOL checkBody(AMUIKitViewController *vc, AMUIKitOps ops, uint8_t kind) {
  void *ctx = (__bridge void *)vc;
  CHECK(ops.create_view(ctx, 1, AM_VIEW_BOX) == AM_OK);
  CHECK(ops.set_frame(ctx, 1, 0, 0, 6240, 12800) == AM_OK);
  AmIosPresentation entry = {.screen_id = 2, .root_node_id = 1, .pres_kind = kind};
  CHECK(ops.present_stack(ctx, &entry, 1, 1) == AM_OK);
  UIView *card = vc.view.subviews.lastObject.subviews.lastObject;
  UIScrollView *body = (UIScrollView *)card.subviews.firstObject;
  UIView *title = card.subviews[1], *dismiss = card.subviews.lastObject;
  CHECK([body isKindOfClass:UIScrollView.class] && body.clipsToBounds);
  CHECK(CGRectIsEmpty(CGRectIntersection(body.frame, title.frame)));
  CHECK(CGRectIsEmpty(CGRectIntersection(body.frame, dismiss.frame)));
  CHECK(body.contentSize.height == 800 && body.bounds.size.height < 800);
  CGFloat bottom = body.contentSize.height - body.bounds.size.height;
  [body setContentOffset:CGPointMake(0, bottom) animated:NO];
  CHECK(CGRectGetMaxY(body.bounds) == 800);
  return YES;
}

extern BOOL am_uikit_smoke_view_is_visible(UIView *view, UIView *window);

static BOOL checkVisibility(void) {
  UIView *window = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
  UIView *parent = [[UIView alloc] initWithFrame:window.bounds];
  UIView *feed = [[UIView alloc] initWithFrame:parent.bounds];
  [window addSubview:parent];
  [parent addSubview:feed];
  CHECK(am_uikit_smoke_view_is_visible(feed, window));
  parent.hidden = YES;
  CHECK(!am_uikit_smoke_view_is_visible(feed, window));
  parent.hidden = NO;
  feed.alpha = 0;
  CHECK(!am_uikit_smoke_view_is_visible(feed, window));
  feed.alpha = 1;
  parent.clipsToBounds = YES;
  parent.frame = CGRectMake(-10, 0, 80, 100);
  for (CGFloat x = 79.875; x <= 80.125; x += 0.125) { /* sliver, edge contact, disjoint */
    feed.transform = CGAffineTransformMakeTranslation(x, 0);
    CGRect r = CGRectIntersection([feed convertRect:feed.bounds toView:window], parent.frame);
    BOOL visible = !CGRectIsEmpty(CGRectIntersection(r, window.bounds));
    CHECK(visible == (x < 80) && am_uikit_smoke_view_is_visible(feed, window) == visible);
  }
  return YES;
}

static BOOL checkDevHudAndDynamicType(AMUIKitViewController *vc) {
  (void)vc;
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
  [vc showDevErrorHud:@"compile error 1"];
  UIView *hud = vc.view.subviews.lastObject;
  CHECK([hud isKindOfClass:[UILabel class]]);
  [hud removeFromSuperview];
  CHECK(hud.superview == nil);
  [vc showDevErrorHud:@"compile error 2"];
  CHECK(hud.superview == vc.view);
  [vc clearDevErrorHud];
  CHECK(hud.superview == nil);
#endif
  [NSNotificationCenter.defaultCenter
      postNotificationName:UIContentSizeCategoryDidChangeNotification
                    object:nil];
  return YES;
}

BOOL am_uikit_projection_checks(void) {
  AMUIKitViewController *vc = [[AMUIKitViewController alloc]
      initWithPolicyMask:AM_CAP_NONE slabConfig:&AM_SLAB_COMPACT];
  vc.view.frame = CGRectMake(0, 0, 390, 800);
  AMUIKitOps ops = am_uikit_host_ops();
  void *ctx = (__bridge void *)vc;
  return checkVisibility() && checkNodeRegistry(vc, ops) &&
         checkList(vc, ops) && ops.reset_all(ctx) == AM_OK &&
         checkOrder(vc, ops) && ops.reset_all(ctx) == AM_OK &&
         checkBody(vc, ops, AM_PRES_SHEET) && ops.reset_all(ctx) == AM_OK &&
         checkBody(vc, ops, AM_PRES_ALERT) && ops.reset_all(ctx) == AM_OK &&
         checkDevHudAndDynamicType(vc);
}
