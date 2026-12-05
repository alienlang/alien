/*
 * bench/mobile/compile/pulse_feed_bench.m -- Matched ObjC iOS cross-object
 * `pulse_feed` implementation used for the docs/EXP-MOBILE.md section 7.2
 * compile suite.
 *
 * Two build modes (Neon H6):
 *
 * 1. Linux cross-object (ALIEN_MOBILE_IOS_SHIM): freestanding Mach-O 64-bit
 *    arm64 object compiled WITHOUT Foundation / UIKit, used to measure the
 *    Alien-Mobile iOS cross-object compile baseline on the Linux prototype
 *    host:
 *      clang --target=arm64-apple-ios17.0 -fobjc-arc \
 *          -DALIEN_MOBILE_IOS_SHIM -O2 -ffreestanding -nostdinc \
 *          -c bench/mobile/compile/pulse_feed_bench.m
 *
 * 2. Real Objective-C (default, when ALIEN_MOBILE_IOS_SHIM is NOT defined):
 *    Full @interface / @implementation on top of Foundation's NSObject so
 *    the matched baseline compiles like a normal iOS source file on a Mac
 *    host or in an Xcode target:
 *      clang -framework Foundation -fobjc-arc -O2 -c pulse_feed_bench.m
 *
 * Semantically identical to the Alien/C11/C++/Java/Go matched implementations.
 */

#if defined(ALIEN_MOBILE_IOS_SHIM)

#define ALIEN_MOBILE_IOS_SHIM_NOFOUNDATION 1

/* Freestanding minimal int / size typedefs so this file compiles against the
 * iOS Mach-O triple on hosts whose glibc headers do not ship stubs-32 for
 * the clang --target=arm64-apple-ios17.0 cross. Mirrors the ext/mobile/core
 * approach of avoiding libc headers inside cross-object code. */
typedef unsigned char      uint8_t;
typedef signed char        int8_t;
typedef unsigned short     uint16_t;
typedef short              int16_t;
typedef unsigned int       uint32_t;
typedef int                int32_t;
typedef unsigned long long uint64_t;
typedef long long          int64_t;
typedef unsigned long      size_t;
#ifndef __cplusplus
typedef unsigned char      bool;
#define true  1
#define false 0
#endif

extern int snprintf(char *s, size_t cap, const char *fmt, ...);
extern unsigned long strnlen(const char *s, size_t cap);
extern void *memcpy(void *dst, const void *src, size_t n);
extern int printf(const char *fmt, ...);

/* We deliberately avoid #import <Foundation/Foundation.h> so this compiles
 * off the Apple SDK as a pure Mach-O cross-object. Inline tiny shims for the
 * Objective-C runtime hooks we use (ARC alloc/retain/release). */

/* Plain C struct (no NSObject root class) so this file compiles with
 * -nostdinc under the arm64-apple-ios17.0 cross without the Objective-C
 * runtime forward class declarations shipping only on the Apple SDK. The
 * iOS host (ext/mobile/ios/) carries the real Objective-C class graph. */
typedef struct {
    int64_t bumped;
    int     filter_on;
    char    query[64];
} PFState;

static PFState g_state;

static PFState *make_state(void) {
    g_state.bumped = 0;
    g_state.filter_on = 1;
    g_state.query[0] = '\0';
    return &g_state;
}

static void state_bump(PFState *s)           { s->bumped += 1; }
static void state_toggle(PFState *s, int v)  { s->filter_on = v ? 1 : 0; }
static void state_set_query(PFState *s, const char *q) {
    size_t n = strnlen(q, sizeof(s->query) - 1);
    memcpy(s->query, q, n);
    s->query[n] = '\0';
}

static int row_text(const PFState *s, int64_t idx, char *out, size_t cap) {
    if (idx == 0) return snprintf(out, cap, "Likes: %lld", (long long)s->bumped);
    return snprintf(out, cap, "Pulse %lld", (long long)idx);
}

static uint64_t visible_hash(const PFState *s) {
    uint64_t h = 0xcbf29ce484222325ULL;
    char buf[64];
    int n = snprintf(buf, sizeof(buf), "Pulse Feed (%lld likes)", (long long)s->bumped);
    for (int i = 0; i < n; i++) h = (h ^ (uint8_t)buf[i]) * 0x100000001b3ULL;
    h = (h ^ (uint8_t)s->filter_on) * 0x100000001b3ULL;
    for (const char *p = s->query; *p; p++) h = (h ^ (uint8_t)*p) * 0x100000001b3ULL;
    for (int64_t row = 0; row < 16; row++) {
        int m = row_text(s, row, buf, sizeof(buf));
        for (int i = 0; i < m; i++) h = (h ^ (uint8_t)buf[i]) * 0x100000001b3ULL;
    }
    return h;
}

int pulse_feed_bench_main(int frames) {
    {
        PFState *s = make_state();
        for (int t = 0; t < frames; t++) {
            if (t % 3 == 0) state_bump(s);
            else if (t % 5 == 0) state_toggle(s, t & 1);
            else {
                char q[8];
                snprintf(q, sizeof(q), "q%03d", t);
                state_set_query(s, q);
            }
        }
        uint64_t h = visible_hash(s);
        printf("{\"impl\":\"objc\",\"frames\":%d,\"bumped\":%lld,"
               "\"filter_on\":%d,\"visible_hash\":\"%016llx\"}\n",
               frames, (long long)s->bumped, s->filter_on,
               (unsigned long long)h);
    }
    return 0;
}

#else  /* ALIEN_MOBILE_IOS_SHIM not defined: real Objective-C + Foundation */

#import <Foundation/Foundation.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

/* Real Objective-C NSObject subclass mirroring the Linux cross-object
 * struct exactly. Compiled with `clang -framework Foundation -fobjc-arc`
 * on a Mac host (or an Xcode target); the Linux cross-object path above
 * stays strictly freestanding so this file compiles both ways. */
@interface AMPulseFeedBenchState : NSObject
@property (nonatomic, assign) int64_t  bumped;
@property (nonatomic, assign) int       filterOn;
@property (nonatomic, copy)   NSString *query;
- (void)bump;
- (void)toggle:(BOOL)v;
- (void)setQueryString:(NSString *)q;
- (NSString *)rowTextForIndex:(int64_t)idx;
- (uint64_t)visibleHash;
@end

@implementation AMPulseFeedBenchState
- (instancetype)init {
    self = [super init];
    if (self) {
        _bumped = 0;
        _filterOn = 1;
        _query = @"";
    }
    return self;
}
- (void)bump { _bumped += 1; }
- (void)toggle:(BOOL)v { _filterOn = v ? 1 : 0; }
- (void)setQueryString:(NSString *)q {
    _query = q.length > 63 ? [q substringToIndex:63] : [q copy];
}
- (NSString *)rowTextForIndex:(int64_t)idx {
    if (idx == 0) return [NSString stringWithFormat:@"Likes: %lld", (long long)_bumped];
    return [NSString stringWithFormat:@"Pulse %lld", (long long)idx];
}
- (uint64_t)visibleHash {
    uint64_t h = 0xcbf29ce484222325ULL;
    NSString *header = [NSString stringWithFormat:@"Pulse Feed (%lld likes)",
                                                  (long long)_bumped];
    for (NSUInteger i = 0; i < header.length; i++) {
        h = (h ^ (uint8_t)[header characterAtIndex:i]) * 0x100000001b3ULL;
    }
    h = (h ^ (uint64_t)_filterOn) * 0x100000001b3ULL;
    for (NSUInteger i = 0; i < _query.length; i++) {
        h = (h ^ (uint8_t)[_query characterAtIndex:i]) * 0x100000001b3ULL;
    }
    for (int64_t row = 0; row < 16; row++) {
        NSString *s = [self rowTextForIndex:row];
        for (NSUInteger i = 0; i < s.length; i++) {
            h = (h ^ (uint8_t)[s characterAtIndex:i]) * 0x100000001b3ULL;
        }
    }
    return h;
}
@end

int pulse_feed_bench_main(int frames) {
    @autoreleasepool {
        AMPulseFeedBenchState *s = [[AMPulseFeedBenchState alloc] init];
        for (int t = 0; t < frames; t++) {
            if (t % 3 == 0) [s bump];
            else if (t % 5 == 0) [s toggle:((t & 1) == 1)];
            else [s setQueryString:[NSString stringWithFormat:@"q%03d", t]];
        }
        uint64_t h = [s visibleHash];
        printf("{\"impl\":\"objc\",\"frames\":%d,\"bumped\":%lld,"
               "\"filter_on\":%d,\"visible_hash\":\"%016llx\"}\n",
               frames, (long long)s.bumped, s.filterOn,
               (unsigned long long)h);
    }
    return 0;
}

#endif  /* ALIEN_MOBILE_IOS_SHIM */
