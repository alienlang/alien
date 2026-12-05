/* UIKit implementation of AMUIKitOps, with a freestanding Linux cross shim. */
#ifndef ALIEN_MOBILE_UIKIT_HOST_H
#define ALIEN_MOBILE_UIKIT_HOST_H
#include "am_ios_reconciler.h"
#ifdef __cplusplus
extern "C" {
#endif
AMUIKitOps am_uikit_host_ops(void);
#ifdef __cplusplus
}
#endif
#if defined(__APPLE__) && !defined(ALIEN_MOBILE_IOS_SHIM) && defined(__OBJC__)
#import <UIKit/UIKit.h>
@interface AMUIKitViewController : UIViewController
@property(nonatomic, readonly) AmIosHost *alienHost;
- (instancetype)initWithPolicyMask:(uint32_t)mask;
- (int)loadBytecodeData:(NSData *)data;
- (UIScrollView *)primaryScrollView;
@end
#endif
#endif
