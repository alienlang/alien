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

#ifdef ALIEN_TOUCH_SIM_SMOKE
extern BOOL am_uikit_projection_checks(void);
#endif

BOOL am_uikit_smoke_view_is_visible(UIView *view, UIView *window) {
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
  int rc = AM_ERR_INVALID;
#ifdef ALIEN_TOUCH_EMBED_AOT
  /* Embedded AOT: schema is linked in; feed tier is the safe default here
   * (keeps virtualized-list apps happy while still well under the historical
   * worst-case). Hosts needing the full slab can bump this to &AM_SLAB_MAX. */
  self.hostController =
      [[AMUIKitViewController alloc] initWithPolicyMask:AM_CAP_NONE
                                             slabConfig:&AM_SLAB_FEED];
  rc = am_ios_host_register_aot(self.hostController.alienHost,
                                &alien_touch_aot_vtable);
#else
  NSBundle *b = NSBundle.mainBundle;
  /* feat-compact-slab: default pulse_feed to the <8 MiB FEED tier and
   * counter to the <4 MiB COMPACT tier, falling back to the historical
   * worst-case only when neither fixture is present. */
  const AmSlabConfig *cfg = &AM_SLAB_MAX;
  NSString *p = [b pathForResource:@"pulse_feed" ofType:@"ambc"];
  if (p) {
    cfg = &AM_SLAB_FEED;
  } else {
    p = [b pathForResource:@"counter" ofType:@"ambc"];
    if (p) cfg = &AM_SLAB_COMPACT;
  }
  self.hostController =
      [[AMUIKitViewController alloc] initWithPolicyMask:AM_CAP_NONE
                                             slabConfig:cfg];
  NSData *d = p ? [NSData dataWithContentsOfFile:p] : nil;
  if (d)
    rc = [self.hostController loadBytecodeData:d];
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
  if ([NSProcessInfo.processInfo.arguments containsObject:@"--sim-smoke"] &&
      !am_uikit_projection_checks())
    return;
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
