/* examples/alienpic/ios/AlienPicApp/main.m -- AlienPic native iOS entry point.
 * Boots AMUIKitViewController on AM_PROFILE_UI_V1 + AM_SLAB_FEED, registers
 * SwiftUI native view ("alienpic.world_card") and standard native effects
 * ("native.share", "native.clipboard", "native.open_url"), and loads bundled
 * alienpic.ambc (or embedded AOT vtable when ALIEN_MOBILE_EMBED_AOT is defined).
 */
#import <UIKit/UIKit.h>
#import "AMUIKitHost.h"
#import "AlienPic-Swift.h"

#ifdef ALIEN_MOBILE_EMBED_AOT
extern const AmAotVTable alien_mobile_aot_vtable;
#endif

@interface AlienPicAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@property(nonatomic, strong) AMUIKitViewController *hostController;
@end

@implementation AlienPicAppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)application;
    (void)options;
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];

    uint32_t policyMask = AM_CAP_TIMER | AM_CAP_HAPTIC | AM_CAP_NATIVE;
    self.hostController =
        [[AMUIKitViewController alloc] initWithProfile:AM_PROFILE_UI_V1
                                            policyMask:policyMask
                                            slabConfig:&AM_SLAB_FEED];
    [AlienPicNativeBridge registerOn:self.hostController];

    int rc = AM_ERR_INVALID;
#ifdef ALIEN_MOBILE_EMBED_AOT
    rc = am_ios_host_register_aot(self.hostController.alienHost, &alien_mobile_aot_vtable);
#else
    NSString *path = [NSBundle.mainBundle pathForResource:@"alienpic" ofType:@"ambc"];
    NSData *data = path ? [NSData dataWithContentsOfFile:path] : nil;
    if (data != nil) {
        rc = [self.hostController loadBytecodeData:data];
    }
#endif
    if (rc != AM_OK) {
        NSLog(@"AlienPic: module load failed with status %d", rc);
    }

    self.window.rootViewController = self.hostController;
    [self.window makeKeyAndVisible];
    return YES;
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AlienPicAppDelegate class]));
    }
}
