// UIKit SDK app for pulse_feed.ambc, counter.ambc, or an embedded AOT module.
#include "../AMUIKitHost.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <stdlib.h>

#ifdef ALIEN_MOBILE_EMBED_AOT
extern const AmAotVTable alien_mobile_aot_vtable;
#endif

static int compareDouble(const void *a, const void *b) {
  double x = *(const double *)a, y = *(const double *)b;
  return x < y ? -1 : x > y ? 1 : 0;
}

@interface AMAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) AMUIKitViewController *hostController;
- (void)runScrollBenchmark;
@end
@implementation AMAppDelegate
- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)options {
  (void)application;
  (void)options;
  self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  int rc = AM_ERR_INVALID;
#ifdef ALIEN_MOBILE_EMBED_AOT
  /* Embedded AOT: schema is linked in; feed tier is the safe default here
   * (keeps virtualized-list apps happy while still well under the historical
   * worst-case). Hosts needing the full slab can bump this to &AM_SLAB_MAX. */
  self.hostController =
      [[AMUIKitViewController alloc] initWithPolicyMask:AM_CAP_NONE
                                             slabConfig:&AM_SLAB_FEED];
  rc = am_ios_host_register_aot(self.hostController.alienHost,
                                &alien_mobile_aot_vtable);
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
    NSLog(@"Alien-Mobile module load failed: %d", rc);
  self.window.rootViewController = self.hostController;
  [self.window makeKeyAndVisible];
  if ([NSProcessInfo.processInfo.arguments containsObject:@"--bench-scroll"]) {
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
          [self runScrollBenchmark];
        });
  }
  return YES;
}
- (void)runScrollBenchmark {
  UIScrollView *s = [self.hostController primaryScrollView];
  if (!s) {
    NSLog(@"{\"bench\":\"synchronous-uikit-host-turn-microbench\","
           @"\"error\":\"no-scroll-view\"}");
    return;
  }
  const int warmup = 32, runs = 30, turnsPerRun = 100;
  for (int i = 0; i < warmup; i++) {
    CGFloat maxY = MAX(0, s.contentSize.height - s.bounds.size.height);
    CGFloat y = maxY * (CGFloat)((i % turnsPerRun) + 1) / turnsPerRun;
    [s setContentOffset:CGPointMake(0, y) animated:NO];
    [s layoutIfNeeded];
  }
  double samples[30];
  for (int run = 0; run < runs; run++) {
    CFTimeInterval t = CACurrentMediaTime();
    for (int turn = 0; turn < turnsPerRun; turn++) {
      /* A list turn may rebase its physical surface, so never reuse maxY. */
      CGFloat maxY = MAX(0, s.contentSize.height - s.bounds.size.height);
      CGFloat y = maxY * (CGFloat)(turn + 1) / turnsPerRun;
      [s setContentOffset:CGPointMake(0, y) animated:NO];
      [s layoutIfNeeded];
    }
    samples[run] = (CACurrentMediaTime() - t) * 1000.0;
  }
  qsort(samples, runs, sizeof(double), compareDouble);
  NSString *j = [NSString
      stringWithFormat:@"{\"bench\":\"synchronous-uikit-host-turn-microbench\","
                       @"\"warmup\":%d,\"runs\":%d,\"turns_per_run\":%d,"
                       @"\"p50_ms\":%.6f,\"p95_ms\":%.6f,\"p99_ms\":%.6f}",
                       warmup, runs, turnsPerRun, samples[14], samples[28],
                       samples[29]];
  printf("%s\n", j.UTF8String);
  NSLog(@"%@", j);
}
@end
int main(int argc, char *argv[]) {
  @autoreleasepool {
    return UIApplicationMain(argc, argv, nil,
                             NSStringFromClass(AMAppDelegate.class));
  }
}
