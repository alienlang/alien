/* AMTouchKitAdapter.h -- Opt-in iOS AlienTouch Kit. Import it from exactly one app .m file, which then defines the class.
 * The code is Typed Alien-S (touch_kit_*.als) in AlienTouchIosLeafS. The class gets its methods in its own +load, before those of
 * its categories and subclasses, or when it is first used if that is earlier. Call them on the main thread. docs/touch-kit.md has the rest. */
#ifndef ALIEN_TOUCH_KIT_IOS_ADAPTER_H
#define ALIEN_TOUCH_KIT_IOS_ADAPTER_H
#if __has_include("AMTouchConfig.h") /* a packaged app: the host's release defines */
#include "AMTouchConfig.h"
#include "AMUIKitHost.h"
#else
#include "../../touch/ios/AMUIKitHost.h"
#endif
#if defined(__APPLE__) && !defined(ALIEN_TOUCH_IOS_SHIM) && defined(__OBJC__)
#import <Security/Security.h>
#import <dispatch/dispatch.h>
#import <objc/message.h>
#include <stdlib.h>
@protocol AMTouchKitDismissOrigin <NSObject>
@property(nonatomic, readonly) uint32_t screenId, resultingDepth;
@end
/* Made at run time: use a tag that a method returned, or NSClassFromString. The class has no symbol to link. */
@interface AMTouchKitOriginTag : NSObject
@property(nonatomic, readonly) uint32_t screenId, resultingDepth, viewEpoch;
@property(nonatomic, weak, readonly) UIView *owningView;
@property(nonatomic) uint64_t instanceId;
- (instancetype)initWithScreenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep owningView:(UIView *)view;
@end
@interface AMTouchKitViewController : AMUIKitViewController <UISheetPresentationControllerDelegate>
@property(nonatomic, readonly) uint32_t tkNativeViewsMask;
@property(nonatomic, copy) void (^tkNotifyHandler)(NSString *title, NSString *body, NSInteger delaySec);
@property(nonatomic, copy) uint32_t (^tkCommittedTopScreenProvider)(void);
@property(nonatomic, copy) void (^tkFlushPendingQueue)(void);
@end
/* A category, because the compiler would ask for the methods of the class itself. */
@interface AMTouchKitViewController (TouchKit)
- (void)installTouchKitDefaults;
- (void)invalidateRuntimeInstance;
- (void)setAllowedNativeServices:(NSSet<NSString *> *)services;
- (void)setForceFailViewKinds:(NSSet<NSString *> *)kinds;
- (AMTouchKitOriginTag *)stampOriginTagOnView:(UIView *)view screenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep;
- (void)attachSheetDelegate:(UIPresentationController *)pc;
- (AMTouchKitOriginTag *)tkSyncPlainOverlayTags;
- (BOOL)requestSerializedOriginPop:(uint32_t)originScreenId resultingDepth:(uint32_t)depth;
- (BOOL)requestSerializedOriginPop:(uint32_t)originScreenId resultingDepth:(uint32_t)depth originViewEpoch:(uint32_t)originViewEpoch;
- (void)registerCapsProbeNodeId:(uint32_t)nodeId handlerId:(uint32_t)handlerId;
- (void)notifyCodeEpochCommitted;
- (void)stepCapsProbeForCommittedEpoch:(uint32_t)nodeId handlerId:(uint32_t)handlerId;
@end
#ifdef __cplusplus
extern "C" {
#endif
extern int64_t am_touch_kit_attach(const uintptr_t *args); /* does nothing if called again */
extern void *_NSConcreteStackBlock[];
#ifdef __cplusplus
}
#endif
static void attachTouchKit(void) {
  @autoreleasepool {
    /* touch_kit_attach.als reads these in order. The last one is this image's own class: an app and its hosted tests have one each. */
    const uintptr_t args[] = {(uintptr_t)&objc_msgSend, (uintptr_t)dispatch_get_main_queue(), (uintptr_t)_NSConcreteStackBlock,
      (uintptr_t)DISPATCH_SOURCE_TYPE_TIMER, (uintptr_t)kSecClass, (uintptr_t)kSecClassGenericPassword, (uintptr_t)kSecAttrService,
      (uintptr_t)kSecAttrAccount, (uintptr_t)kSecValueData, (uintptr_t)kSecAttrAccessible,
      (uintptr_t)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, (uintptr_t)kSecRandomDefault, (uintptr_t)kCFAllocatorNull,
      (uintptr_t)[AMTouchKitViewController class]};
    const int64_t rc = am_touch_kit_attach(args);
    if (rc) { NSLog(@"AlienTouch Kit could not attach its methods (%lld)", (long long)rc); abort(); }
  }
}
@interface AMTouchKitViewController (TouchKitShell)
- (void)tkPresent:(UIViewController *)vc done:(BOOL)done;
@end
@implementation AMTouchKitViewController
@dynamic tkNativeViewsMask, tkNotifyHandler, tkCommittedTopScreenProvider, tkFlushPendingQueue; /* no accessors from here */
+ (void)load { attachTouchKit(); }
+ (void)initialize { attachTouchKit(); }
/* These two are here because UIKit throws if it can't present, and no exception may cross an Alien frame. */
- (void)presentViewController:(UIViewController *)vc animated:(BOOL)animated completion:(void (^)(void))done {
  __attribute__((objc_precise_lifetime)) AMTouchKitViewController *me = self; /* a sheet's code may let go of both */
  __attribute__((objc_precise_lifetime)) UIViewController *sheet = vc;
  [me tkPresent:sheet done:NO];
  [super presentViewController:sheet animated:animated completion:done];
  [me tkPresent:sheet done:YES];
}
- (BOOL)tkTryPresent:(UIViewController *)vc on:(UIViewController *)up {
  @try { [up presentViewController:vc animated:YES completion:nil]; return YES; }
  @catch (NSException *ex) { NSLog(@"AlienTouch Kit share: %@", ex); return NO; }
}
@end
#endif
#endif
