/* What of the UIKit host has to be Objective-C. Its methods are Typed Alien-S, in ios/host. Compile this file like the engine. */
#if defined(ALIEN_TOUCH_IOS_SHIM) || !defined(__APPLE__)
#include "AMUIKitHost.h"
AMUIKitOps am_uikit_host_ops(void) { return (AMUIKitOps){0}; }
#else
#import "AMUIKitHost.h"
#include <stdlib.h>
#pragma clang diagnostic ignored "-Wincomplete-implementation" /* the methods of the header come at launch */

extern int64_t am_uikit_host_attach_class(const void *, const void *const *, int64_t);
extern const char amUIKitClass __asm("_OBJC_CLASS_$_AMUIKitViewController"); /* this image's own class */
__attribute__((visibility("hidden"))) void am_uikit_host_start(void); /* does nothing if called again */

@interface AMUIKitViewController () <UITextFieldDelegate, UIScrollViewDelegate>
@end
@implementation AMUIKitViewController { void *_alien; /* the state, from init to dealloc */ }
@dynamic alienHost, presentationEpoch, activeInstanceId; /* no accessors from here */
/* The methods are there before any +load of a category or a subclass. +initialize is for another class's +load that comes even earlier. */
+ (void)load { am_uikit_host_start(); }
+ (void)initialize { am_uikit_host_start(); }
@end

/* No exception may cross an Alien frame. Create answers nil and the others 0 if the app's code or UIKit threw. */
#define AM_TRY(call) @try { call; return 1; } @catch (NSException *ex) { (void)ex; return 0; }
UIView *am_host_try_create(AMNativeViewCreateBlock b, NSString *kind, NSString *config, UIViewController *vc, AMNativeEventEmitBlock emit) {
  @try { return b(kind, config, vc, emit); } @catch (NSException *ex) { (void)ex; return nil; }
}
int am_host_try_update(AMNativeViewUpdateBlock b, UIView *view, NSString *config) { AM_TRY(b(view, config)) }
int am_host_try_destroy(AMNativeViewDestroyBlock b, UIView *view) { AM_TRY(b(view)) }
int am_host_try_effect(AMNativeEffectHandlerBlock b, uint32_t effect, NSString *service, NSString *body, AMNativeEffectCompleteBlock done) {
  AM_TRY(b(effect, service, body, done))
}
/* Presents next, or dismisses what vc has presented if next is nil. */
int am_host_try_present(UIViewController *vc, UIViewController *next, int animated, void (^done)(void)) {
  @try {
    if (next) [vc presentViewController:next animated:animated != 0 completion:done];
    else [vc dismissViewControllerAnimated:animated != 0 completion:done];
    return 1;
  } @catch (NSException *ex) { NSLog(@"Alien presentation: %@", ex); return 0; }
}
static int64_t tryLabel(UIView *view, NSString *value) { AM_TRY(view.accessibilityLabel = value) }
int64_t (*am_host_label_setter(void))(UIView *, NSString *) { return tryLabel; }

/* Always nine places, 0 for a function that this build leaves out. host_control.als and host_dev.als give the order. The last one is all
 * that pulls uikit_host_dev.o into an app, so a release has nothing of it. */
extern int64_t am_uikit_host_dev(int64_t, int64_t);
static const void *const amOptional[9] = {
#ifndef ALIEN_TOUCH_AOT_ONLY
    (const void *)am_ios_host_load_bytecode,
#ifndef ALIEN_TOUCH_RELEASE
    (const void *)am_ios_host_hot_reload_diff, (const void *)am_ios_host_hot_reload_live, (const void *)am_bc_apply_delta_unverified,
    (const void *)am_ios_host_tape_start, (const void *)am_ios_host_tape_stop, (const void *)am_ios_host_tape_count,
    (const void *)am_ios_host_tape_replay_reload, (const void *)am_uikit_host_dev,
#endif
#endif
};
void am_uikit_host_start(void) {
  int64_t scrollAPI = 0; /* stopScrollingAndZooming */
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 170400
  if (@available(iOS 17.4, *)) scrollAPI = 1;
#endif
  if (am_uikit_host_attach_class(&amUIKitClass, amOptional, scrollAPI) != 0) abort();
}
#endif
