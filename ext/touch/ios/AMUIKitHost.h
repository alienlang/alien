/* The UIKit host. Its methods are written in Typed Alien-S, in ext/touch/ios/host, and are there before main(). Call them on the main thread. */
#ifndef ALIEN_TOUCH_UIKIT_HOST_H
#define ALIEN_TOUCH_UIKIT_HOST_H
#include "am_ios_reconciler.h"
#include "../core/am_anim.h"
#include "../core/am_primitives.h"
#ifdef __cplusplus
extern "C" {
#endif
/* Its operations. Their context is an AMUIKitViewController. All are NULL before the class has loaded. */
AMUIKitOps am_uikit_host_ops(void);
#ifdef __cplusplus
}
#endif
#if defined(__APPLE__) && !defined(ALIEN_TOUCH_IOS_SHIM) && defined(__OBJC__)
#if !__has_feature(objc_arc)
#error "AMUIKitHost and TouchKit require ARC for weak host and delegate references"
#endif
#import <UIKit/UIKit.h>

typedef void (^AMNativeEventEmitBlock)(int32_t eventCode, uint32_t arg1, int32_t arg2, NSString *payload);
typedef UIView * (^AMNativeViewCreateBlock)(NSString *kind, NSString *config, UIViewController *parentVC,
                                            AMNativeEventEmitBlock emitEvent);
typedef void (^AMNativeViewUpdateBlock)(UIView *view, NSString *config);
typedef void (^AMNativeViewDestroyBlock)(UIView *view);
typedef void (^AMNativeEffectCompleteBlock)(int32_t status, NSString *detail);
typedef void (^AMNativeEffectHandlerBlock)(uint32_t effectId, NSString *serviceId, NSString *body,
                                           AMNativeEffectCompleteBlock complete);

/* Normative T*R*S transform builder. */
CGAffineTransform am_uikit_build_transform(int32_t txQ4, int32_t tyQ4, int32_t rotQ4, int32_t scaleQ8);

@interface AMUIKitViewController : UIViewController
@property(nonatomic, readonly) AmIosHost *alienHost;
- (instancetype)initWithPolicyMask:(uint32_t)mask;
- (instancetype)initWithPolicyMask:(uint32_t)mask slabConfig:(const AmSlabConfig *)cfg;
- (instancetype)initWithProfile:(uint32_t)profile policyMask:(uint32_t)mask slabConfig:(const AmSlabConfig *)cfg;
/* Presentation identity: native sheets have a tag, no overlay. */
@property(nonatomic, readonly) uint32_t presentationEpoch;
- (NSInteger)topPresentationTag;
- (UIView *)topPresentationOverlay;
- (UIViewController *)topPresentationSheet;
/* Native swipe of sheet sc, presented by runtime instance inst (always 0 here). */
@property(nonatomic, readonly) uint64_t activeInstanceId;
- (void)dismissSheet:(UIViewController *)sc instance:(uint64_t)inst epoch:(uint32_t)ep depth:(uint32_t)depth;
#ifndef ALIEN_TOUCH_AOT_ONLY
- (int)loadBytecodeData:(NSData *)data;
#endif
- (int)registerAotModule:(const AmAotVTable *)vtable;
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
/* A target that does not say it is a debug build most likely links a release, which has none of these. The same rule as at the top of
 * am_ios_reconciler.h: -DDEBUG=0 and -DDEBUG= are no debug build, whatever the optimization. */
#if !defined(ALIEN_TOUCH_DEBUG) && (!defined(DEBUG) || (DEBUG + 0) == 0)
#define AM_DEBUG_ONLY __attribute__((unavailable("a release of the UIKit host has no hot reload; for a debug build define ALIEN_TOUCH_DEBUG=1")))
#else
#define AM_DEBUG_ONLY
#endif
- (int)hotReloadDiffWithBytecodeData:(NSData *)data AM_DEBUG_ONLY;
- (int)hotReloadLiveWithBytecodeData:(NSData *)data flags:(uint32_t)flags AM_DEBUG_ONLY;
- (int)hotReloadDeltaAmdp:(NSData *)amdp baseAmbc:(NSData *)baseAmbc flags:(uint32_t)flags outAmbc:(NSData **)outAmbc AM_DEBUG_ONLY;
- (void)showDevErrorHud:(NSString *)message AM_DEBUG_ONLY;
- (void)clearDevErrorHud AM_DEBUG_ONLY;
/* Dev-only AmDevTape: checkpoint committed State and record every committed
 * gesture turn, then replay them against edited AMBC (AMDV REPLAY_AMBC). */
- (int)startGestureTape AM_DEBUG_ONLY;
- (void)stopGestureTape AM_DEBUG_ONLY;
- (uint32_t)gestureTapeCount AM_DEBUG_ONLY;
- (int)hotReloadReplayTapeWithBytecodeData:(NSData *)data flags:(uint32_t)flags AM_DEBUG_ONLY;
#undef AM_DEBUG_ONLY
#endif
- (UIScrollView *)primaryScrollView;
/* 120 Hz CADisplayLink-driven interruptible physics & hero engine (am_anim). */
- (AmAnimHandle)startSpringForNodeId:(uint32_t)nodeId propKind:(uint8_t)propKind valueFormat:(uint8_t)valueFormat
                                from:(double)pos velocity:(double)vel to:(double)target
                           stiffness:(double)stiffness damping:(double)damping;
- (AmAnimHandle)startHeroForNodeId:(uint32_t)nodeId from:(AmHeroRect)fromRect to:(AmHeroRect)toRect
                         stiffness:(double)stiffness damping:(double)damping;
- (BOOL)retargetSpring:(AmAnimHandle)handle to:(double)newTarget;
- (void)cancelPhysicsAnimation:(AmAnimHandle)handle;
- (uint32_t)activePhysicsAnimations;
/* Per-instance native escape hatches (default-deny; zero SwiftUI link dep). */
- (void)registerNativeViewKind:(NSString *)kind create:(AMNativeViewCreateBlock)createBlock
                        update:(AMNativeViewUpdateBlock)updateBlock destroy:(AMNativeViewDestroyBlock)destroyBlock;
- (void)registerNativeEffectService:(NSString *)serviceId handler:(AMNativeEffectHandlerBlock)handler;
- (void)registerStandardNativeEffects;
- (void)dispatchCommittedEffects;
/* HTTPS image & Universal Link allowlists + ingress. */
- (void)setAllowedImageHosts:(NSArray<NSString *> *)hosts;
- (void)setAllowedDeepLinkHosts:(NSArray<NSString *> *)hosts;
- (BOOL)handleDeepLinkURL:(NSURL *)url;
/* Multi-chunk AMBS v2 host transport (main-thread only). */
- (int)applyAmbsChunk:(NSData *)chunk;
/* Variable-height LazyList, sticky headers & gesture reducers (main-thread only). */
- (int)varlistInitCount:(uint32_t)count defaultHeightQ4:(int32_t)defaultHeightQ4;
- (int)varlistSetHeightAtIndex:(uint32_t)idx heightQ4:(int32_t)heightQ4 anchorIndex:(uint32_t)anchorIdx
                     scrollYQ4:(int64_t)oldScrollQ4 viewportHQ4:(int64_t)viewportHQ4
                      outDelta:(int64_t *)outDelta outScrollQ4:(int64_t *)outScrollQ4;
- (int)varlistWindowForScrollYQ4:(int64_t)scrollYQ4 viewportHQ4:(int64_t)viewportHQ4
                        overscan:(uint32_t)overscan outWindow:(AmVarListWindow *)outWindow;
- (int)stickyHeaderForSections:(const AmPrimSection *)sections count:(size_t)count
                     scrollYQ4:(int64_t)scrollYQ4 outPinned:(AmPrimPinned *)outPinned;
- (AmPrimGesture)pullStepState:(AmPrimGesture)state event:(AmPrimEvent)ev dragQ4:(int64_t)dragQ4;
- (AmPrimGesture)sheetStepState:(AmPrimGesture)state event:(AmPrimEvent)ev yQ4:(int64_t)yQ4
                     velocityQ4:(int64_t)velQ4 viewportHQ4:(int64_t)vpHQ4 keyboardQ4:(int64_t)kbQ4
                         peekQ4:(int64_t)peekQ4 topQ4:(int64_t)topQ4 dismiss:(BOOL)dismiss;
- (AmPrimGesture)swipeStepState:(AmPrimGesture)state event:(AmPrimEvent)ev travelQ4:(int64_t)travelQ4
                     rowWidthQ4:(int64_t)rowWidthQ4 actionWidthQ4:(int64_t)actionWidthQ4;
@end
#endif
#endif
