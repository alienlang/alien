// UIKit SDK app for pulse_feed.ambc, counter.ambc, or an embedded AOT module.
#include "../AMUIKitHost.h"
#include "../am_ios_leaf_s.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <stdlib.h>

#ifdef ALIEN_TOUCH_EMBED_AOT
extern const AmAotVTable alien_touch_aot_vtable;
#endif

static BOOL am_uikit_smoke_view_is_visible(UIView *view, UIView *window) {
  CGRect r = [view convertRect:view.bounds toView:window];
  double st[5] = {r.origin.x, r.origin.y, r.size.width, r.size.height, 1.0}; /* Typed Alien-S rect + alpha product */
  for (UIView *v = view; v; v = v.superview) {
    BOOL clip = v.clipsToBounds || v == window;
    CGRect b = clip ? [v convertRect:v.bounds toView:window] : CGRectZero;
    double anc[4] = {b.origin.x, b.origin.y, b.size.width, b.size.height};
    int64_t step = am_uikit_s_visible_step(st, anc, v.alpha,
                                           (v.hidden ? 1 : 0) | (clip ? 2 : 0) | (v == window ? 4 : 0));
    if (step) return step > 0;
  }
  return NO;
}

#ifdef ALIEN_TOUCH_SIM_SMOKE
/* The Alien driver calls these exact projection callbacks by signature. */
void *am_sim_op(uint32_t i) {
  AMUIKitOps o = am_uikit_host_ops();
  void *f[] = {(void *)o.create_view, (void *)o.destroy_view, (void *)o.set_root, (void *)o.set_frame,
               (void *)o.reset_all, (void *)o.bind_event, (void *)o.scroll_to, (void *)o.set_prop_i32,
               (void *)o.unset_prop, (void *)o.insert_child, (void *)o.move_child};
  return i < sizeof(f) / sizeof(*f) ? f[i] : NULL;
}
int32_t am_sim_reset_releases(void *c) {
  AMUIKitViewController *vc = (__bridge AMUIKitViewController *)c;
  __weak UIScrollView *scroll;
  @autoreleasepool { scroll = [vc primaryScrollView]; if (!scroll || am_uikit_host_ops().reset_all(c) != AM_OK) return 0; }
  return !scroll && ![vc primaryScrollView];
}
int32_t am_sim_window(void *c, uint32_t first, int64_t height, int64_t base, int64_t origin, int64_t restore,
                      uint32_t jump, uint64_t incarnation) {
  AmIosListWindow w = {.list_id = 42, .first_idx = first, .end_idx = first + 16, .item_h_q4 = 640,
      .content_h_q4 = height, .logical_base_y_q4 = base, .window_origin_y_q4 = origin,
      .restore_scroll_y_q4 = restore, .jump_seq = jump, .bind_incarnation = incarnation};
  return am_uikit_host_ops().list_window(c, 1, &w);
}
double am_sim_offset(void *c) {
  UIScrollView *v = [(__bridge AMUIKitViewController *)c primaryScrollView]; return v ? v.contentOffset.y : -1;
}
void *am_sim_view(void *c, int32_t i) {
  UIView *r = ((__bridge AMUIKitViewController *)c).view.subviews.firstObject;
  if (r.subviews.count != 2 || i > 1) return NULL;
  return (__bridge void *)(i < 0 ? [r hitTest:CGPointMake(10, 10) withEvent:nil] : r.subviews[i]);
}
int32_t am_sim_body(void *c, uint32_t kind, double height) {
  AmIosPresentation e = {.screen_id = 2, .root_node_id = 1, .pres_kind = kind};
  if (am_uikit_host_ops().present_stack(c, &e, 1, 1) != AM_OK) return -1;
  NSArray<UIView *> *v = ((__bridge AMUIKitViewController *)c).view.subviews.lastObject.subviews.lastObject.subviews;
  UIScrollView *b = (UIScrollView *)v.firstObject;
  if (v.count < 3 || ![b isKindOfClass:UIScrollView.class]) return -1;
  [b setContentOffset:CGPointMake(0, b.contentSize.height - b.bounds.size.height) animated:NO];
  return b.clipsToBounds | (CGRectIsEmpty(CGRectIntersection(b.frame, v[1].frame)) << 1) |
      (CGRectIsEmpty(CGRectIntersection(b.frame, v.lastObject.frame)) << 2) |
      ((b.contentSize.height == height && b.bounds.size.height < height) << 3) | ((CGRectGetMaxY(b.bounds) == height) << 4);
}
int32_t am_sim_visible(bool hidden, double alpha, bool clip, double x) {
  UIView *w = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
  UIView *p = [[UIView alloc] initWithFrame:w.bounds], *f = [[UIView alloc] initWithFrame:w.bounds];
  [w addSubview:p]; [p addSubview:f]; p.hidden = hidden; f.alpha = alpha; p.clipsToBounds = clip;
  if (clip) p.frame = CGRectMake(-10, 0, 80, 100);
  f.transform = CGAffineTransformMakeTranslation(x, 0);
  CGRect r = CGRectIntersection([f convertRect:f.bounds toView:w], p.frame);
  return am_uikit_smoke_view_is_visible(f, w) | ((!CGRectIsEmpty(CGRectIntersection(r, w.bounds))) << 1);
}
int32_t am_sim_hud(void *c) {
  AMUIKitViewController *vc = (__bridge AMUIKitViewController *)c;
  [vc showDevErrorHud:@"compile error 1"]; UIView *hud = vc.view.subviews.lastObject;
  int32_t checks = [hud isKindOfClass:UILabel.class]; [hud removeFromSuperview]; checks |= (hud.superview == nil) << 1;
  [vc showDevErrorHud:@"compile error 2"]; checks |= (hud.superview == vc.view) << 2;
  [vc clearDevErrorHud]; checks |= (hud.superview == nil) << 3;
  [NSNotificationCenter.defaultCenter postNotificationName:UIContentSizeCategoryDidChangeNotification object:nil];
  return checks;
}
extern int32_t am_uikit_projection_run(void *ctx);
#endif

/* One batch of synchronous offset requests. A list turn may rebase its physical surface, so every turn reads the
 * content size again rather than reusing the first maximum offset. */
static void scrollTurns(UIScrollView *s, int turns, int turnsPerRun) {
  for (int i = 0; i < turns; i++) {
    CGFloat maxY = MAX(0, s.contentSize.height - s.bounds.size.height);
    [s setContentOffset:CGPointMake(0, maxY * (CGFloat)((i % turnsPerRun) + 1) / turnsPerRun) animated:NO];
  }
}

@interface AMAppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AMAppDelegate
@end

@interface AMSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) AMUIKitViewController *hostController;
- (void)runScrollBenchmarkWhenReady:(unsigned)remaining;
@end
@implementation AMSceneDelegate
- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
                 options:(UISceneConnectionOptions *)options {
  (void)session;
  (void)options;
  if (![scene isKindOfClass:UIWindowScene.class])
    return;
  self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
#ifdef ALIEN_TOUCH_EMBED_AOT
  const AmSlabConfig *cfg = &AM_SLAB_FEED; /* Embedded AOT supports virtualized lists by default. */
#else
  NSBundle *b = NSBundle.mainBundle;
  NSString *feed = [b pathForResource:@"pulse_feed" ofType:@"ambc"];
  NSString *p = feed ?: [b pathForResource:@"counter" ofType:@"ambc"];
  const AmSlabConfig *cfg = feed ? &AM_SLAB_FEED : p ? &AM_SLAB_COMPACT : &AM_SLAB_MAX;
#endif
  self.hostController = [[AMUIKitViewController alloc] initWithPolicyMask:AM_CAP_NONE slabConfig:cfg];
#ifdef ALIEN_TOUCH_EMBED_AOT
  int rc = am_ios_host_register_aot(self.hostController.alienHost, &alien_touch_aot_vtable);
#else
  NSData *d = p ? [NSData dataWithContentsOfFile:p] : nil;
  int rc = d ? [self.hostController loadBytecodeData:d] : AM_ERR_INVALID;
#endif
  if (rc != AM_OK)
    NSLog(@"AlienTouch module load failed: %d", rc);
  self.window.rootViewController = self.hostController;
  [self.window makeKeyAndVisible];
  NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
  if (rc == AM_OK && ([args containsObject:@"--bench-scroll"] ||
                      [args containsObject:@"--sim-smoke"]))
    [self runScrollBenchmarkWhenReady:50];
}
- (void)runScrollBenchmarkWhenReady:(unsigned)remaining {
  UIScrollView *s = [self.hostController primaryScrollView];
  AmIosHost *host = self.hostController.alienHost;
  if (self.window.windowScene.activationState != UISceneActivationStateForegroundActive ||
      !self.window.isKeyWindow || !s || s.window != self.window ||
      !am_uikit_smoke_view_is_visible(s, self.window) ||
      s.contentSize.height <= s.bounds.size.height ||
      am_ios_host_frame_seq(host) == 0) {
    if (remaining > 0)
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC),
                     dispatch_get_main_queue(), ^{
        [self runScrollBenchmarkWhenReady:remaining - 1];
      });
    else
      NSLog(@"AlienTouch smoke: no committed, scrollable first window");
    return;
  }
#ifdef ALIEN_TOUCH_SIM_SMOKE
  if ([NSProcessInfo.processInfo.arguments containsObject:@"--sim-smoke"]) {
    AMUIKitViewController *probe = [[AMUIKitViewController alloc] initWithPolicyMask:AM_CAP_NONE slabConfig:&AM_SLAB_COMPACT];
    probe.view.frame = CGRectMake(0, 0, 390, 800);
    int32_t stage = am_uikit_projection_run((__bridge void *)probe);
    static NSString *const stages[] = {@"visibility", @"node registry and ARC", @"list scroll offsets",
        @"sibling hit order", @"sheet body", @"alert body", @"developer-error HUD"};
    if (stage) {
      NSString *name = stage >= 1 && stage <= 7 ? stages[stage - 1] : @"projection runner";
      NSLog(@"UIKit projection check failed at stage %d (%@)", stage, name);
      return;
    }
  }
#endif
  enum { warmup = 32, runs = 30, turnsPerRun = 100 };
  scrollTurns(s, warmup, turnsPerRun);
  uint32_t epoch = am_ios_host_view_epoch(host);
  uint32_t startFrame = am_ios_host_frame_seq(host);
  double samples[runs];
  for (int run = 0; run < runs; run++) {
    CFTimeInterval t = CACurrentMediaTime();
    scrollTurns(s, turnsPerRun, turnsPerRun);
    samples[run] = (CACurrentMediaTime() - t) * 1000.0;
  }
  uint32_t endFrame = am_ios_host_frame_seq(host);
  if (am_ios_host_view_epoch(host) != epoch || endFrame <= startFrame ||
      s.window != self.window || !am_uikit_smoke_view_is_visible(s, self.window)) {
    NSLog(@"AlienTouch smoke: no committed scroll turns in the first window");
    return;
  }
  if (am_uikit_s_sort_samples(samples, runs) != 0) return;
  NSString *j = [NSString
      stringWithFormat:@"{\"bench\":\"synchronous-uikit-host-turn-microbench\","
                       @"\"warmup\":%d,\"runs\":%d,\"turns_per_run\":%d,"
                       @"\"first_window_ready\":true,\"accepted_scroll_turns\":%u,"
                       @"\"p50_batch_ms\":%.6f,\"p95_batch_ms\":%.6f,\"p99_batch_ms\":%.6f}",
                       warmup, runs, turnsPerRun, endFrame - startFrame,
                       samples[14], samples[28], samples[29]];
  printf("%s\n", j.UTF8String);
  fflush(stdout);
  NSLog(@"%@", j);
  if ([NSProcessInfo.processInfo.arguments containsObject:@"--sim-smoke"]) {
    NSString *path = [NSHomeDirectory()
        stringByAppendingPathComponent:@"Documents/sim-smoke.json"];
    NSError *error = nil;
    if (![j writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&error])
      NSLog(@"AlienTouch smoke report: %@", error);
  }
}
@end
int main(int argc, char *argv[]) {
  @autoreleasepool {
    return UIApplicationMain(argc, argv, nil,
                             NSStringFromClass(AMAppDelegate.class));
  }
}
