/* UIKit implementation of AMUIKitOps, with a freestanding Linux cross shim. */
#ifndef ALIEN_TOUCH_UIKIT_HOST_H
#define ALIEN_TOUCH_UIKIT_HOST_H
#include "am_ios_reconciler.h"
#include "../core/am_anim.h"
#include "../core/am_primitives.h"
#ifdef __cplusplus
extern "C" {
#endif
AMUIKitOps am_uikit_host_ops(void);
#ifdef __cplusplus
}
#endif
#if defined(__APPLE__) && !defined(ALIEN_TOUCH_IOS_SHIM) && defined(__OBJC__)
#import <UIKit/UIKit.h>

typedef void (^AMNativeEventEmitBlock)(int32_t eventCode, uint32_t arg1,
                                       int32_t arg2, NSString *payload);
typedef UIView * (^AMNativeViewCreateBlock)(NSString *kind, NSString *config,
                                            UIViewController *parentVC,
                                            AMNativeEventEmitBlock emitEvent);
typedef void (^AMNativeViewUpdateBlock)(UIView *view, NSString *config);
typedef void (^AMNativeViewDestroyBlock)(UIView *view);
typedef void (^AMNativeEffectCompleteBlock)(int32_t status, NSString *detail);
typedef void (^AMNativeEffectHandlerBlock)(uint32_t effectId,
                                           NSString *serviceId, NSString *body,
                                           AMNativeEffectCompleteBlock complete);

/* Normative T*R*S transform builder (ALIEN-UI-DESIGN §2.2.B). */
CGAffineTransform am_uikit_build_transform(int32_t txQ4, int32_t tyQ4,
                                           int32_t rotQ4, int32_t scaleQ8);

@interface AMUIKitViewController : UIViewController
@property(nonatomic, readonly) AmIosHost *alienHost;
- (instancetype)initWithPolicyMask:(uint32_t)mask;
- (instancetype)initWithPolicyMask:(uint32_t)mask
                        slabConfig:(const AmSlabConfig *)cfg;
- (instancetype)initWithProfile:(uint32_t)profile
                     policyMask:(uint32_t)mask
                     slabConfig:(const AmSlabConfig *)cfg;
#ifndef ALIEN_TOUCH_AOT_ONLY
- (int)loadBytecodeData:(NSData *)data;
#endif
- (int)registerAotModule:(const AmAotVTable *)vtable;
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
- (int)hotReloadDiffWithBytecodeData:(NSData *)data;
- (int)hotReloadLiveWithBytecodeData:(NSData *)data flags:(uint32_t)flags;
- (int)hotReloadDeltaAmdp:(NSData *)amdp
                 baseAmbc:(NSData *)baseAmbc
                    flags:(uint32_t)flags
                  outAmbc:(NSData **)outAmbc;
- (void)showDevErrorHud:(NSString *)message;
- (void)clearDevErrorHud;
/* Dev-only AmDevTape: checkpoint committed State and record every committed
 * gesture turn, then replay them against edited AMBC (AMDV REPLAY_AMBC). */
- (int)startGestureTape;
- (void)stopGestureTape;
- (uint32_t)gestureTapeCount;
- (int)hotReloadReplayTapeWithBytecodeData:(NSData *)data flags:(uint32_t)flags;
#endif
- (UIScrollView *)primaryScrollView;
/* Wave 12A: 120 Hz CADisplayLink-driven interruptible physics & hero engine (am_anim). */
- (AmAnimHandle)startSpringForNodeId:(uint32_t)nodeId
                            propKind:(uint8_t)propKind
                         valueFormat:(uint8_t)valueFormat
                                from:(double)pos
                            velocity:(double)vel
                                  to:(double)target
                           stiffness:(double)stiffness
                             damping:(double)damping;
- (AmAnimHandle)startHeroForNodeId:(uint32_t)nodeId
                              from:(AmHeroRect)fromRect
                                to:(AmHeroRect)toRect
                         stiffness:(double)stiffness
                           damping:(double)damping;
- (BOOL)retargetSpring:(AmAnimHandle)handle to:(double)newTarget;
- (void)cancelPhysicsAnimation:(AmAnimHandle)handle;
- (uint32_t)activePhysicsAnimations;
/* Per-instance native escape hatches (default-deny; zero SwiftUI link dep). */
- (void)registerNativeViewKind:(NSString *)kind
                        create:(AMNativeViewCreateBlock)createBlock
                        update:(AMNativeViewUpdateBlock)updateBlock
                       destroy:(AMNativeViewDestroyBlock)destroyBlock;
- (void)registerNativeEffectService:(NSString *)serviceId
                            handler:(AMNativeEffectHandlerBlock)handler;
- (void)registerStandardNativeEffects;
- (void)dispatchCommittedEffects;
/* Wave 3 (§A.5.1, §A.5.4) HTTPS image & Universal Link allowlists + ingress. */
- (void)setAllowedImageHosts:(NSArray<NSString *> *)hosts;
- (void)setAllowedDeepLinkHosts:(NSArray<NSString *> *)hosts;
- (BOOL)handleDeepLinkURL:(NSURL *)url;
/* Wave 13B: multi-chunk AMBS v2 host transport (main-thread only). */
- (int)applyAmbsChunk:(NSData *)chunk;
@end
#endif
#endif
