/* AMTouchKitAdapter.h -- Opt-in iOS AlienTouch Kit: sole-owner effect drain, default-deny, origin-checked pop. */
#ifndef ALIEN_TOUCH_KIT_IOS_ADAPTER_H
#define ALIEN_TOUCH_KIT_IOS_ADAPTER_H
#include "../../touch/ios/AMUIKitHost.h"
#include "../../touch/core/am_native_service_val.h"
enum { AM_TK_FLAT_MAX_KEYS = 4, AM_TK_FLAT_VAL_MAX = 2056 };
typedef struct { uint8_t vals[AM_TK_FLAT_MAX_KEYS][AM_TK_FLAT_VAL_MAX + 1]; size_t lens[AM_TK_FLAT_MAX_KEYS]; uint32_t mask; } AmTkFlatJson;
static inline int am_tk_eq(const uint8_t *b, size_t n, const char *lit) { size_t i = 0; while (lit[i] && i < n && b[i] == (uint8_t)lit[i]) i++; return i == n && !lit[i]; }
static inline int am_tk_parse_flat_json(const uint8_t *s, size_t n, const char *const *keys, size_t nkeys, AmTkFlatJson *out) {
  if (!s || !n || n > AM_NATIVE_EFF_BODY_MAX || !keys || nkeys > AM_TK_FLAT_MAX_KEYS || !out) return 0;
  out->mask = 0u; size_t i = am_nsv_ws(s, n, 0); if (i >= n || s[i] != '{') return 0;
  i = am_nsv_ws(s, n, i + 1); if (i < n && s[i] == '}') return am_nsv_ws(s, n, i + 1) == n;
  for (uint8_t kbuf[32];;) {
    size_t klen = 0, vlen = 0; int ki = -1;
    if (!am_nsv_decode_str(s, n, &i, kbuf, sizeof(kbuf), &klen)) return 0;
    for (size_t j = 0; j < nkeys; j++) if (am_tk_eq(kbuf, klen, keys[j])) { ki = (int)j; break; }
    if (ki < 0 || (out->mask & (1u << (unsigned)ki))) return 0;
    out->mask |= (1u << (unsigned)ki); i = am_nsv_ws(s, n, i); if (i >= n || s[i] != ':') return 0; i = am_nsv_ws(s, n, i + 1);
    if (!am_nsv_decode_str(s, n, &i, out->vals[ki], AM_TK_FLAT_VAL_MAX, &vlen)) return 0;
    out->vals[ki][vlen] = 0; out->lens[ki] = vlen; i = am_nsv_ws(s, n, i); if (i >= n) return 0;
    if (s[i] == ',') { i = am_nsv_ws(s, n, i + 1); continue; } return s[i] == '}' && am_nsv_ws(s, n, i + 1) == n;
  } }
static inline int am_tk_has_bad_ctrl(const uint8_t *b, size_t n, int multi) { for (size_t i = 0; i < n; i++) if (b[i] == 0x7F || (b[i] < 0x20 && !(multi && (b[i] == '\n' || b[i] == '\r' || b[i] == '\t')))) return 1; return 0; }
static inline int am_tk_parse_delay_sec(const uint8_t *b, size_t n) {
  if (!b || n < 1u || n > 5u || (n > 1u && b[0] == '0')) return -1;
  int v = 0; for (size_t i = 0; i < n; i++) { if (b[i] < '0' || b[i] > '9') return -1; v = v * 10 + (int)(b[i] - '0'); } return v <= 86400 ? v : -1;
}
static inline int am_tk_parse_vault_req(const uint8_t *s, size_t n, AmTkFlatJson *out, int *out_op) {
  static const char *const k[3] = {"op", "key", "val"};
  if (!out_op || !am_tk_parse_flat_json(s, n, k, 3u, out) || (out->mask & 3u) != 3u || out->lens[1] < 1u || out->lens[1] > 64u) return 0;
  for (size_t i = 0; i < out->lens[1]; i++) { uint8_t c = out->vals[1][i]; if (!((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '-')) return 0; }
  int hv = (out->mask & 4u) != 0u;
  if (am_tk_eq(out->vals[0], out->lens[0], "set")) return (hv && out->lens[2] >= 1u && out->lens[2] <= 2048u) ? (*out_op = 1, 1) : 0;
  if (am_tk_eq(out->vals[0], out->lens[0], "exists") && !hv) { *out_op = 2; return 1; }
  return (am_tk_eq(out->vals[0], out->lens[0], "delete") && !hv) ? (*out_op = 3, 1) : 0; }
static inline int am_tk_parse_notify_req(const uint8_t *s, size_t n, AmTkFlatJson *out, int *out_delay) {
  static const char *const k[3] = {"title", "body", "delay_s"};
  if (!out_delay || !am_tk_parse_flat_json(s, n, k, 3u, out) || (out->mask & 3u) != 3u) return 0;
  int d = (out->mask & 4u) ? am_tk_parse_delay_sec(out->vals[2], out->lens[2]) : 0;
  if (out->lens[0] < 1u || out->lens[0] > 96u || am_tk_has_bad_ctrl(out->vals[0], out->lens[0], 0) || out->lens[1] < 1u || out->lens[1] > 256u || am_tk_has_bad_ctrl(out->vals[1], out->lens[1], 1) || d < 0) return 0;
  *out_delay = d; return 1;
}
#if defined(__APPLE__) && !defined(ALIEN_TOUCH_IOS_SHIM) && defined(__OBJC__)
#import <Security/Security.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
@protocol AMTouchKitDismissOrigin <NSObject> @property(nonatomic, readonly) uint32_t screenId, resultingDepth; @end
@interface AMTouchKitOriginTag : NSObject
@property(nonatomic, readonly) uint32_t screenId, resultingDepth, viewEpoch; @property(nonatomic, weak, readonly) UIView *owningView;
- (instancetype)initWithScreenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep owningView:(UIView *)view;
@property(nonatomic) uint64_t instanceId; @end
@implementation AMTouchKitOriginTag
- (instancetype)initWithScreenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep owningView:(UIView *)view { if ((self = [super init])) { _screenId = sid; _resultingDepth = depth; _viewEpoch = ep; _owningView = view; } return self; }
@end
@interface AMTouchKitTimerEntry : NSObject @property(nonatomic) uint64_t seq, instId; @property(nonatomic) uint32_t effectId, codeEpoch; @property(nonatomic) double dueSec; @property(nonatomic) BOOL cancelled; @end
@implementation AMTouchKitTimerEntry @end
@interface AMTouchKitCtrlBox : UIView <UIPickerViewDataSource, UIPickerViewDelegate>
@property(nonatomic, strong) UISlider *slider; @property(nonatomic, strong) UIPickerView *picker;
@property(nonatomic, copy) NSArray<NSString *> *options; @property(nonatomic, copy) AMNativeEventEmitBlock emit;
@property(nonatomic) int64_t bindId, sliderMin, sliderMax, sliderStep; @property(nonatomic) uint64_t bindInc, cfgGen; @property(nonatomic) uint32_t kindBit;
@property(nonatomic) BOOL alive, selecting, fallback, configFallback; @end
@implementation AMTouchKitCtrlBox
static int64_t tkSnapSlider(int64_t v, int64_t lo, int64_t hi, int64_t step) {
  if (lo > hi) return lo; int64_t c = v < lo ? lo : (v > hi ? hi : v); if (step <= 1) return c;
  int64_t lt = lo + ((hi - lo) / step) * step;
  if (c <= lt) { int64_t r = (c - lo) % step, b = c - r; return r * 2 >= step ? b + step : b; } return (c - lt) >= (hi - c) ? hi : lt;
}
- (void)tkSliderChanged:(UISlider *)s {
  if (!self.alive || self.fallback || self.configFallback) return;
  int32_t v = (int32_t)tkSnapSlider((int64_t)llround((double)s.value), self.sliderMin, self.sliderMax, self.sliderStep);
  if (self.emit) self.emit(1, (uint32_t)v, v, [NSString stringWithFormat:@"%d", v]);
}
- (void)layoutSubviews { [super layoutSubviews]; if (self.slider) self.slider.frame = self.bounds; if (self.picker) { self.picker.frame = self.bounds; [self.picker reloadAllComponents]; } }
- (NSInteger)numberOfComponentsInPickerView:(UIPickerView *)pv { (void)pv; return 1; }
- (NSInteger)pickerView:(UIPickerView *)pv numberOfRowsInComponent:(NSInteger)c { (void)pv; (void)c; return (NSInteger)self.options.count; }
- (NSString *)pickerView:(UIPickerView *)pv titleForRow:(NSInteger)r forComponent:(NSInteger)c { (void)pv; (void)c; return (r >= 0 && (NSUInteger)r < self.options.count) ? self.options[(NSUInteger)r] : @""; }
- (void)pickerView:(UIPickerView *)pv didSelectRow:(NSInteger)r inComponent:(NSInteger)c { (void)pv; (void)c; self.selecting = NO; if (self.alive && !self.fallback && !self.configFallback && r >= 0 && (NSUInteger)r < self.options.count && self.emit) self.emit(2, (uint32_t)r, 0, self.options[(NSUInteger)r]); }
@end
@interface AMTouchKitViewController : AMUIKitViewController <UISheetPresentationControllerDelegate>
@property(nonatomic, readonly) uint32_t tkNativeViewsMask;
@property(nonatomic, copy) void (^tkNotifyHandler)(NSString *title, NSString *body, NSInteger delaySec);
@property(nonatomic, copy) uint32_t (^tkCommittedTopScreenProvider)(void); @property(nonatomic, copy) void (^tkFlushPendingQueue)(void);
- (void)installTouchKitDefaults; - (void)invalidateRuntimeInstance;
- (void)setAllowedNativeServices:(NSSet<NSString *> *)services; - (void)setForceFailViewKinds:(NSSet<NSString *> *)kinds;
- (AMTouchKitOriginTag *)stampOriginTagOnView:(UIView *)view screenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep;
- (void)attachSheetDelegate:(UIPresentationController *)pc;
- (AMTouchKitOriginTag *)tkSyncPlainOverlayTags;
- (BOOL)requestSerializedOriginPop:(uint32_t)originScreenId resultingDepth:(uint32_t)depth;
- (BOOL)requestSerializedOriginPop:(uint32_t)originScreenId resultingDepth:(uint32_t)depth originViewEpoch:(uint32_t)originViewEpoch;
- (void)registerCapsProbeNodeId:(uint32_t)nodeId handlerId:(uint32_t)handlerId; - (void)notifyCodeEpochCommitted;
- (void)stepCapsProbeForCommittedEpoch:(uint32_t)nodeId handlerId:(uint32_t)handlerId; @end
@implementation AMTouchKitViewController {
  uint64_t _activeInstanceId, _timerSeq; uint32_t _tkNativeViewsMask, _lastProbedEpoch, _capsNodeId, _capsHandlerId;
  BOOL _deferReloadEffects; double _headDueSec; dispatch_source_t _headTimer;
  AMNativeEventEmitBlock _capsEmit; __weak UIView *_capsView;
  NSSet<NSString *> *_allowedServices, *_failViewKinds;
  NSMutableArray<AMTouchKitTimerEntry *> *_timerHeap;
  NSMutableDictionary<NSString *, AMNativeEffectHandlerBlock> *_kitServiceHandlers, *_customServiceHandlers; }
static const void *kAMTouchKitOriginTagKey = &kAMTouchKitOriginTagKey;
- (uint64_t)activeInstanceId { return _activeInstanceId ? _activeInstanceId : 1ULL; }
static inline BOOL tkHeapLess(AMTouchKitTimerEntry *a, AMTouchKitTimerEntry *b) { return a.dueSec != b.dueSec ? a.dueSec < b.dueSec : a.seq < b.seq; }
static void tkHeapPush(NSMutableArray<AMTouchKitTimerEntry *> *h, AMTouchKitTimerEntry *en) {
  [h addObject:en]; for (NSUInteger i = h.count - 1; i > 0;) { NSUInteger p = (i - 1) >> 1; if (!tkHeapLess(h[i], h[p])) break; [h exchangeObjectAtIndex:i withObjectAtIndex:p]; i = p; }
}
static AMTouchKitTimerEntry *tkHeapPop(NSMutableArray<AMTouchKitTimerEntry *> *h) {
  if (!h.count) return nil;
  AMTouchKitTimerEntry *top = h[0], *last = h.lastObject; [h removeLastObject];
  if (h.count) {
    h[0] = last;
    for (NSUInteger i = 0, n = h.count;;) {
      NSUInteger l = (i << 1) + 1, r = l + 1, s = i;
      if (l < n && tkHeapLess(h[l], h[s])) s = l; if (r < n && tkHeapLess(h[r], h[s])) s = r;
      if (s == i) break; [h exchangeObjectAtIndex:i withObjectAtIndex:s]; i = s;
    }
  } return top;
}
static uint16_t tkUtf8ClampedLen(const uint8_t *b, NSUInteger len, uint16_t maxB) {
  if (!b || !len) return 0; NSUInteger n = MIN(len, (NSUInteger)maxB); if (n < len) while (n > 0 && (b[n] & 0xC0U) == 0x80U) n--; return (uint16_t)n;
}
static int64_t tkParseTimerMs(const uint8_t *p, uint16_t plen) {
  size_t a = am_nsv_ws(p, plen, 0), b = plen; while (b > a && (p[b - 1] == ' ' || p[b - 1] == '\t' || p[b - 1] == '\n' || p[b - 1] == '\r')) b--;
  if (a == b || b - a > 8) return 0; int64_t v = 0; for (size_t i = a; i < b; i++) { if (p[i] < '0' || p[i] > '9') return 0; v = v * 10 + (p[i] - '0'); } return MIN(86400000LL, v);
}
static NSString *tkUtf8Str(const uint8_t *b, size_t n) { return [[NSString alloc] initWithBytes:b length:n encoding:NSUTF8StringEncoding]; }
static BOOL tkValidateStdSvc(const char *svc, NSString *body, AmNativeServiceArgs *a) { NSData *d = [(body ?: @"") dataUsingEncoding:NSUTF8StringEncoding]; return d != nil && am_validate_native_service_json(svc, d.bytes, d.length, a) == AM_OK; }
static NSDictionary *tkJsonDict(NSString *cfg) { id d = cfg.length ? [NSJSONSerialization JSONObjectWithData:[cfg dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil; return [d isKindOfClass:[NSDictionary class]] ? (NSDictionary *)d : nil; }
static NSString *tkOpaqueHandle(void) {
  uint8_t buf[16]; if (SecRandomCopyBytes(kSecRandomDefault, sizeof(buf), buf) != errSecSuccess) for (size_t i = 0; i < sizeof(buf); i++) buf[i] = (uint8_t)arc4random_uniform(256);
  NSMutableString *s = [NSMutableString stringWithString:@"tkv_"]; for (size_t i = 0; i < sizeof(buf); i++) [s appendFormat:@"%02x", buf[i]]; return s;
}
static void tkEncodeTimerEvent(uint8_t out[64], uint32_t ve, uint32_t fs, uint32_t eid, uint32_t ce) {
  memset(out, 0, 64); am_wr_u32(out, AM_MAGIC_AMEV); am_wr_u16(out + 4, AM_PROTO_VERSION); am_wr_u32(out + 8, ve); am_wr_u32(out + 12, fs); am_wr_u32(out + 16, 1); out[20] = (uint8_t)AM_EV_TIMER; am_wr_u32(out + 44, eid); am_wr_u32(out + 52, ce);
}
- (void)registerNativeEffectService:(NSString *)serviceId handler:(AMNativeEffectHandlerBlock)handler {
  if (!_customServiceHandlers) _customServiceHandlers = [NSMutableDictionary dictionary];
  if (serviceId.length && handler) _customServiceHandlers[serviceId] = [handler copy]; [super registerNativeEffectService:serviceId handler:handler];
}
- (void)installTouchKitDefaults {
  _tkNativeViewsMask = 3; _allowedServices = [NSSet set]; _timerHeap = [NSMutableArray array]; _kitServiceHandlers = [NSMutableDictionary dictionary];
  __weak AMTouchKitViewController *wSelf = self;
  _kitServiceHandlers[@"native.clipboard"] = ^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc; AmNativeServiceArgs a; if (!tkValidateStdSvc("native.clipboard", body, &a)) { done(AM_ERR_DISPATCH_FAILED, @""); return; }
    UIPasteboard.generalPasteboard.string = tkUtf8Str(a.text, a.text_len) ?: @""; done(AM_OK, @"");
  };
  _kitServiceHandlers[@"native.open_url"] = ^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc; AmNativeServiceArgs a; if (!tkValidateStdSvc("native.open_url", body, &a)) { done(AM_ERR_DISPATCH_FAILED, @""); return; }
    NSURL *u = [NSURL URLWithString:tkUtf8Str(a.url, a.url_len) ?: @""]; if (!u) { done(AM_ERR_DISPATCH_FAILED, @""); return; }
    [UIApplication.sharedApplication openURL:u options:@{} completionHandler:^(BOOL ok) { done(ok ? AM_OK : AM_ERR_UNAVAILABLE, @""); }];
  };
  _kitServiceHandlers[@"native.share"] = ^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc; AMTouchKitViewController *s = wSelf; AmNativeServiceArgs a;
    if (!s || !tkValidateStdSvc("native.share", body, &a)) { done(AM_ERR_DISPATCH_FAILED, @""); return; }
    NSMutableArray *items = [NSMutableArray array];
    if (a.has_text) [items addObject:tkUtf8Str(a.text, a.text_len) ?: @""];
    if (a.has_url) { NSURL *u = [NSURL URLWithString:tkUtf8Str(a.url, a.url_len) ?: @""]; if (u) [items addObject:u]; }
    UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    avc.completionWithItemsHandler = ^(UIActivityType at, BOOL ok, NSArray *ri, NSError *err) { (void)at; (void)ri; (void)err; done(ok ? AM_OK : AM_ERR_CANCELLED, @""); };
    [s presentViewController:avc animated:YES completion:nil];
  };
  _kitServiceHandlers[@"touch_kit.secure_store"] = ^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc; NSData *bd = body.length ? [body dataUsingEncoding:NSUTF8StringEncoding] : nil; AmTkFlatJson fj; int op = 0;
    if (!bd || !am_tk_parse_vault_req((const uint8_t *)bd.bytes, bd.length, &fj, &op)) { done(AM_ERR_DISPATCH_FAILED, @""); return; }
    NSDictionary *q = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword, (__bridge id)kSecAttrService: @"com.alien.touch_kit.vault", (__bridge id)kSecAttrAccount: tkUtf8Str(fj.vals[1], fj.lens[1])};
    if (op == 1) {
      NSDictionary *upd = @{(__bridge id)kSecValueData: [NSData dataWithBytes:fj.vals[2] length:fj.lens[2]], (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly};
      OSStatus st = SecItemUpdate((__bridge CFDictionaryRef)q, (__bridge CFDictionaryRef)upd);
      if (st == errSecItemNotFound) { NSMutableDictionary *add = [q mutableCopy]; [add addEntriesFromDictionary:upd]; st = SecItemAdd((__bridge CFDictionaryRef)add, NULL); }
      done(st == errSecSuccess ? AM_OK : AM_ERR_DISPATCH_FAILED, st == errSecSuccess ? tkOpaqueHandle() : @"");
    } else if (op == 2) { OSStatus st = SecItemCopyMatching((__bridge CFDictionaryRef)q, NULL); done(st == errSecSuccess || st == errSecItemNotFound ? AM_OK : AM_ERR_DISPATCH_FAILED, st == errSecSuccess ? @"1" : @"0");
    } else { OSStatus st = SecItemDelete((__bridge CFDictionaryRef)q); done((st == errSecSuccess || st == errSecItemNotFound) ? AM_OK : AM_ERR_DISPATCH_FAILED, @""); }
  };
  _kitServiceHandlers[@"touch_kit.notify"] = ^(uint32_t eid, NSString *svc, NSString *body, AMNativeEffectCompleteBlock done) {
    (void)eid; (void)svc; NSData *bd = body.length ? [body dataUsingEncoding:NSUTF8StringEncoding] : nil; AmTkFlatJson fj; int dsec = 0;
    if (!bd || !am_tk_parse_notify_req((const uint8_t *)bd.bytes, bd.length, &fj, &dsec)) { done(AM_ERR_DISPATCH_FAILED, @""); return; }
    NSString *ti = tkUtf8Str(fj.vals[0], fj.lens[0]), *tx = tkUtf8Str(fj.vals[1], fj.lens[1]); AMTouchKitViewController *s = wSelf;
    if (!ti || !tx) { done(AM_ERR_DISPATCH_FAILED, @""); return; } if (s && s.tkNotifyHandler) s.tkNotifyHandler(ti, tx, (NSInteger)dsec); done(AM_OK, @"");
  };
  [self registerNativeViewKind:@"touch_kit.caps" create:^UIView *(NSString *k, NSString *cfg, UIViewController *pvc, AMNativeEventEmitBlock emit) {
    (void)k; (void)pvc; UIView *v = [[UIView alloc] initWithFrame:CGRectZero]; v.hidden = YES;
    AMTouchKitViewController *s0 = wSelf; uint64_t ci = s0 ? s0.activeInstanceId : 0;
    if (s0) { s0->_capsEmit = [emit copy]; s0->_capsView = v; [s0 tkCaptureCapsIdsFromConfig:cfg]; }
    dispatch_async(dispatch_get_main_queue(), ^{ AMTouchKitViewController *s = wSelf; if (!s || !s.alienHost || ci != s.activeInstanceId) return; uint32_t ep = am_app_committed_code_epoch(am_ios_host_app(s.alienHost)); if (ep > s->_lastProbedEpoch) { s->_lastProbedEpoch = ep; emit((int32_t)s.tkNativeViewsMask, ep, 0, @""); } }); return v;
  } update:^(UIView *v, NSString *c) { (void)v; AMTouchKitViewController *s = wSelf; [s tkCaptureCapsIdsFromConfig:c]; }
   destroy:^(UIView *v) { AMTouchKitViewController *s = wSelf; if (s && s->_capsView == v) { s->_capsEmit = nil; s->_capsView = nil; } }];
  for (NSString *kind in @[@"touch_kit.slider", @"touch_kit.picker"]) {
    BOOL isSlider = [kind isEqualToString:@"touch_kit.slider"]; uint32_t bit = isSlider ? 1U : 2U;
    [self registerNativeViewKind:kind create:^UIView *(NSString *k, NSString *cfg, UIViewController *pvc, AMNativeEventEmitBlock emit) {
      (void)pvc; AMTouchKitCtrlBox *box = [[AMTouchKitCtrlBox alloc] initWithFrame:CGRectZero]; box.clipsToBounds = YES; box.alive = YES; box.emit = emit; box.kindBit = bit; box.options = @[]; box.sliderStep = 1; AMTouchKitViewController *s = wSelf;
      @try {
        if (s && [s->_failViewKinds containsObject:k]) @throw [NSException exceptionWithName:@"TKInit" reason:@"fail" userInfo:nil];
        if (isSlider) { UISlider *sl = [[UISlider alloc] initWithFrame:CGRectZero]; sl.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; [sl addTarget:box action:@selector(tkSliderChanged:) forControlEvents:UIControlEventValueChanged]; [box addSubview:sl]; box.slider = sl; }
        else { UIPickerView *pv = [[UIPickerView alloc] initWithFrame:CGRectZero]; pv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; pv.dataSource = box; pv.delegate = box; [box addSubview:pv]; box.picker = pv; }
      } @catch (NSException *ex) { (void)ex; box.fallback = YES; if (s) s->_tkNativeViewsMask &= ~bit; }
      [s tkUpdateCtrl:box config:cfg]; return box;
    } update:^(UIView *v, NSString *cfg) { AMTouchKitViewController *s = wSelf; [s tkUpdateCtrl:(AMTouchKitCtrlBox *)v config:cfg]; }
     destroy:^(UIView *v) { ((AMTouchKitCtrlBox *)v).alive = NO; }];
  } }
- (void)tkCaptureCapsIdsFromConfig:(NSString *)cfg {
  NSDictionary *d = tkJsonDict(cfg); if (!d) return;
  if ([d[@"node_id"] isKindOfClass:[NSNumber class]]) _capsNodeId = [d[@"node_id"] unsignedIntValue];
  if ([d[@"handler_id"] isKindOfClass:[NSNumber class]]) _capsHandlerId = [d[@"handler_id"] unsignedIntValue];
}
- (void)tkEmitFallback:(AMTouchKitCtrlBox *)box bindId:(int64_t)fbid {
  uint64_t ci = self.activeInstanceId, g = box.cfgGen; __weak AMTouchKitViewController *wSelf = self;
  dispatch_async(dispatch_get_main_queue(), ^{ AMTouchKitViewController *s = wSelf; if (s && box.alive && (box.fallback || box.configFallback) && ci == s.activeInstanceId && box.bindId == fbid && box.cfgGen == g && box.emit) box.emit(-1, box.kindBit, 0, @""); });
}
- (void)tkUpdateCtrl:(AMTouchKitCtrlBox *)box config:(NSString *)cfg {
  NSDictionary *d = tkJsonDict(cfg); if (!d) return;
  box.cfgGen++; int64_t bid = [d[@"bind_id"] longLongValue]; if (bid != box.bindId) { box.bindId = bid; box.bindInc++; }
  if (box.fallback) { [self tkEmitFallback:box bindId:bid]; return; }
  if (box.slider) {
    box.configFallback = NO; box.sliderMin = d[@"min"] ? [d[@"min"] longLongValue] : 0; box.sliderMax = d[@"max"] ? [d[@"max"] longLongValue] : 100;
    box.sliderStep = d[@"step"] ? MAX(1LL, [d[@"step"] longLongValue]) : 1; box.slider.minimumValue = (float)box.sliderMin; box.slider.maximumValue = (float)box.sliderMax;
    box.slider.enabled = ![d[@"disabled"] boolValue]; if (!box.slider.tracking && d[@"val"]) box.slider.value = [d[@"val"] floatValue];
  } else if (box.picker) {
    id rawOpts = d[@"options"]; BOOL valid = [rawOpts isKindOfClass:[NSArray class]] && [(NSArray *)rawOpts count] > 0;
    NSMutableArray<NSString *> *cl = [NSMutableArray array];
    if (valid) for (NSUInteger i = 0; i < [(NSArray *)rawOpts count] && i < 32; i++) { id it = ((NSArray *)rawOpts)[i]; if (![it isKindOfClass:[NSString class]]) { valid = NO; break; } [cl addObject:(NSString *)it]; }
    if (!valid || !cl.count) { box.configFallback = YES; box.options = @[]; [box.picker reloadAllComponents]; [self tkEmitFallback:box bindId:bid]; return; }
    box.configFallback = NO; box.options = cl; [box.picker reloadAllComponents]; box.picker.userInteractionEnabled = ![d[@"disabled"] boolValue];
    if (!box.selecting && [d[@"selected"] isKindOfClass:[NSNumber class]]) [box.picker selectRow:MAX(0, MIN((NSInteger)cl.count - 1, [d[@"selected"] integerValue])) inComponent:0 animated:NO];
  } }
- (void)tkCancelHeadTimer { if (_headTimer) { dispatch_source_cancel(_headTimer); _headTimer = nil; } _headDueSec = 0.0; }
- (void)tkRescheduleHeadTimer {
  while (_timerHeap.count > 0 && (_timerHeap[0].cancelled || _timerHeap[0].instId != self.activeInstanceId)) (void)tkHeapPop(_timerHeap);
  if (!_timerHeap.count) { [self tkCancelHeadTimer]; return; }
  double due = _timerHeap[0].dueSec; if (_headTimer && due >= _headDueSec) return;
  [self tkCancelHeadTimer]; _headDueSec = due; uint64_t ci = self.activeInstanceId;
  dispatch_source_t src = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
  dispatch_source_set_timer(src, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MAX(0.0, due - CACurrentMediaTime()) * (double)NSEC_PER_SEC)), DISPATCH_TIME_FOREVER, 0);
  __weak AMTouchKitViewController *wSelf = self;
  dispatch_source_set_event_handler(src, ^{
    AMTouchKitViewController *s = wSelf; if (!s) return;
    if (s->_headTimer == src) { dispatch_source_cancel(src); s->_headTimer = nil; s->_headDueSec = 0.0; }
    if (ci != s.activeInstanceId) return; double now = MAX(CACurrentMediaTime(), due);
    while (s->_timerHeap.count > 0) {
      AMTouchKitTimerEntry *top = s->_timerHeap[0];
      if (top.cancelled || top.instId != s.activeInstanceId) { (void)tkHeapPop(s->_timerHeap); continue; }
      if (top.dueSec > now) break; (void)tkHeapPop(s->_timerHeap); top.cancelled = YES; AmIosHost *h = s.alienHost;
      if (!h || top.instId != s.activeInstanceId || top.codeEpoch != am_app_committed_code_epoch(am_ios_host_app(h))) continue;
      uint8_t ev[64]; tkEncodeTimerEvent(ev, am_ios_host_view_epoch(h), am_ios_host_frame_seq(h), top.effectId, top.codeEpoch);
      (void)am_ios_host_step_raw(h, ev, sizeof(ev)); [s dispatchCommittedEffects];
    } [s tkRescheduleHeadTimer];
  }); _headTimer = src; dispatch_resume(src);
}
- (void)invalidateRuntimeInstance { _activeInstanceId = (_activeInstanceId ? _activeInstanceId : 1ULL) + 1ULL; _lastProbedEpoch = 0; [self tkCancelHeadTimer]; for (AMTouchKitTimerEntry *t in _timerHeap) t.cancelled = YES; [_timerHeap removeAllObjects]; }
- (void)dealloc { [self tkCancelHeadTimer]; }
- (void)setAllowedNativeServices:(NSSet<NSString *> *)services { _allowedServices = services ? [services copy] : [NSSet set]; }
- (void)setForceFailViewKinds:(NSSet<NSString *> *)kinds { _failViewKinds = kinds ? [kinds copy] : [NSSet set]; }
- (void)registerCapsProbeNodeId:(uint32_t)nodeId handlerId:(uint32_t)handlerId { _capsNodeId = nodeId; _capsHandlerId = handlerId; }
- (AMTouchKitOriginTag *)tkTag:(uint32_t)s depth:(uint32_t)d epoch:(uint32_t)e view:(UIView *)v instance:(uint64_t)i {
  AMTouchKitOriginTag *tag = [[AMTouchKitOriginTag alloc] initWithScreenId:s resultingDepth:d viewEpoch:e owningView:v];
  tag.instanceId = i;
  return tag; }
- (AMTouchKitOriginTag *)stampOriginTagOnView:(UIView *)view screenId:(uint32_t)sid resultingDepth:(uint32_t)depth viewEpoch:(uint32_t)ep {
  AMTouchKitOriginTag *ex = objc_getAssociatedObject(view, kAMTouchKitOriginTagKey);
  if (ex || !ep || !view) return ex;
  AMTouchKitOriginTag *tag = [self tkTag:sid depth:depth epoch:ep view:view instance:self.activeInstanceId];
  objc_setAssociatedObject(view, kAMTouchKitOriginTagKey, tag, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  return tag; }
- (void)tkStampPresentedController:(UIViewController *)vc {
  if (!vc || ![vc respondsToSelector:@selector(screenId)] || objc_getAssociatedObject(vc, kAMTouchKitOriginTagKey)) return;
  uint32_t sid = [[vc valueForKey:@"screenId"] unsignedIntValue], d = [vc respondsToSelector:@selector(resultingDepth)] ? [[vc valueForKey:@"resultingDepth"] unsignedIntValue] : 0;
  uint32_t ep = [vc respondsToSelector:@selector(viewEpoch)] ? [[vc valueForKey:@"viewEpoch"] unsignedIntValue] : (self.alienHost ? am_ios_host_view_epoch(self.alienHost) : 0);
  AMTouchKitOriginTag *tag = [self stampOriginTagOnView:vc.view screenId:sid resultingDepth:d viewEpoch:ep]; if (tag) objc_setAssociatedObject(vc, kAMTouchKitOriginTagKey, tag, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (AMTouchKitOriginTag *)tkSyncPlainOverlayTags {
  return [self stampOriginTagOnView:self.topPresentationOverlay screenId:(uint32_t)(self.topPresentationTag >> 4) resultingDepth:(uint32_t)(self.topPresentationTag & 15) - 1 viewEpoch:self.presentationEpoch]; }
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; [self tkSyncPlainOverlayTags]; [self tkAttachActiveSheetDelegates]; }
- (void)tkAttachActiveSheetDelegates { for (UIViewController *p = self.presentedViewController; p; p = p.presentedViewController) if ([p respondsToSelector:@selector(screenId)] && p.presentationController) [self attachSheetDelegate:p.presentationController]; }
- (void)dispatchCommittedEffects { /* SOLE owner of am_ios_host_read_effects + ack + dispatch (NEVER calls super). */
  [self tkSyncPlainOverlayTags]; [self tkAttachActiveSheetDelegates]; if (_deferReloadEffects) return;
  AmIosHost *host = self.alienHost; if (!host) return;
  const uint8_t *ef = NULL; uint32_t len = 0; if (am_ios_host_read_effects(host, &ef, &len) != AM_OK || len <= AM_AMEF_HDR_SIZE) return;
  NSData *copy = [NSData dataWithBytes:ef length:len]; if (am_ios_host_ack_effects(host) != AM_OK) return;
  const uint8_t *b = (const uint8_t *)copy.bytes; uint32_t codeEpoch = am_rd_u32(b + 8), count = am_rd_u32(b + 12);
  size_t pos = AM_AMEF_HDR_SIZE; uint64_t instId = self.activeInstanceId; __weak AMTouchKitViewController *wSelf = self;
  for (uint32_t i = 0; i < count && pos + 8 <= copy.length; ++i) {
    uint32_t eid = am_rd_u32(b + pos); uint8_t kind = b[pos + 4]; uint16_t plen = am_rd_u16(b + pos + 6);
    pos += 8; if (pos + plen > copy.length) break; const uint8_t *p = b + pos;
    if (kind == AM_EFF_TIMER) {
      AMTouchKitTimerEntry *en = [AMTouchKitTimerEntry new]; en.seq = ++_timerSeq; en.instId = instId; en.effectId = eid; en.codeEpoch = codeEpoch;
      en.dueSec = CACurrentMediaTime() + (double)tkParseTimerMs(p, plen) / 1000.0; tkHeapPush(_timerHeap, en); [self tkRescheduleHeadTimer];
    } else if (kind == AM_EFF_HAPTIC) {
      NSString *st = [[NSString alloc] initWithBytes:p length:plen encoding:NSUTF8StringEncoding] ?: @"";
      if ([st isEqualToString:@"selection"]) [[[UISelectionFeedbackGenerator alloc] init] selectionChanged];
      else { UIImpactFeedbackStyle sty = [st isEqualToString:@"heavy"] ? UIImpactFeedbackStyleHeavy : [st isEqualToString:@"medium"] ? UIImpactFeedbackStyleMedium : UIImpactFeedbackStyleLight; UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:sty]; [g prepare]; [g impactOccurred]; }
    } else if (kind == AM_EFF_NATIVE) {
      uint16_t lf = 0; while (lf < plen && p[lf] != 0x0A) lf++;
      BOOL ok = (lf > 0 && lf < plen && lf <= AM_NATIVE_EFF_SVC_MAX && (plen - lf - 1) <= AM_NATIVE_EFF_BODY_MAX);
      for (uint16_t k = 0; ok && k < lf; k++) { uint8_t c = p[k]; if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '-')) ok = NO; }
      for (uint16_t k = lf + 1; ok && k < plen; k++) if (p[k] == 0) ok = NO;
      NSString *svc = ok ? [[NSString alloc] initWithBytes:p length:lf encoding:NSASCIIStringEncoding] : nil;
      NSString *body = ok ? [[NSString alloc] initWithBytes:p + lf + 1 length:plen - lf - 1 encoding:NSUTF8StringEncoding] : nil;
      __block BOOL replied = NO;
      AMNativeEffectCompleteBlock done = ^(int32_t status, NSString *detail) {
        dispatch_block_t reply = ^{
          AMTouchKitViewController *s = wSelf; if (replied || !s || !s.alienHost || instId != s.activeInstanceId) return;
          replied = YES; NSData *dd = [(detail ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
          uint16_t dlen = tkUtf8ClampedLen(dd ? (const uint8_t *)dd.bytes : NULL, dd ? dd.length : 0, 4096U);
          (void)am_ios_host_send_effect_result(s.alienHost, eid, status, codeEpoch, dd ? dd.bytes : NULL, dlen, 0); [s dispatchCommittedEffects];
        };
        if ([NSThread isMainThread]) reply(); else dispatch_async(dispatch_get_main_queue(), reply);
      };
      AMNativeEffectHandlerBlock h = svc ? (_kitServiceHandlers[svc] ?: _customServiceHandlers[svc]) : nil;
      if (!svc || !body) done(AM_ERR_INVALID, @"");
      else if (![_allowedServices containsObject:svc] || !h) done(AM_ERR_POLICY_DENIED, @"");
      else dispatch_async(dispatch_get_main_queue(), ^{
        AMTouchKitViewController *s = wSelf; if (!s || instId != s.activeInstanceId) return;
        if (![s->_allowedServices containsObject:svc]) { done(AM_ERR_POLICY_DENIED, @""); return; } h(eid, svc, body, done);
      }); }
    pos += plen;
  } }
- (void)stepCapsProbeForCommittedEpoch:(uint32_t)nodeId handlerId:(uint32_t)handlerId {
  AmIosHost *h = self.alienHost;
  uint32_t ep = h ? am_app_committed_code_epoch(am_ios_host_app(h)) : 0;
  if (ep <= _lastProbedEpoch || (!(nodeId && handlerId) && !_capsEmit)) return;
  _lastProbedEpoch = ep;
  if (nodeId && handlerId) {
    (void)am_ios_host_send_native_event(h, nodeId, handlerId, am_ios_host_view_epoch(h), (int32_t)_tkNativeViewsMask, ep, 0, NULL, 0, 0);
    [self dispatchCommittedEffects];
  } else {
    _capsEmit((int32_t)_tkNativeViewsMask, ep, 0, @"");
  }
}
- (void)notifyCodeEpochCommitted { [self stepCapsProbeForCommittedEpoch:_capsNodeId handlerId:_capsHandlerId]; }
#if !defined(ALIEN_TOUCH_RELEASE) && !defined(ALIEN_TOUCH_AOT_ONLY)
- (int)tkRunReload:(int (^)(void))op { BOOL prev = _deferReloadEffects; _deferReloadEffects = YES; int rc = op(); _deferReloadEffects = prev; if (rc == AM_OK && !prev) { [self notifyCodeEpochCommitted]; [self dispatchCommittedEffects]; } return rc; }
- (int)hotReloadDiffWithBytecodeData:(NSData *)d { return [self tkRunReload:^{ return [super hotReloadDiffWithBytecodeData:d]; }]; }
- (int)hotReloadLiveWithBytecodeData:(NSData *)d flags:(uint32_t)flags { return [self tkRunReload:^{ return [super hotReloadLiveWithBytecodeData:d flags:flags]; }]; }
- (int)hotReloadDeltaAmdp:(NSData *)amdp baseAmbc:(NSData *)baseAmbc flags:(uint32_t)flags outAmbc:(NSData **)outAmbc { return [self tkRunReload:^{ return [super hotReloadDeltaAmdp:amdp baseAmbc:baseAmbc flags:flags outAmbc:outAmbc]; }]; }
- (int)hotReloadReplayTapeWithBytecodeData:(NSData *)d flags:(uint32_t)flags { return [self tkRunReload:^{ return [super hotReloadReplayTapeWithBytecodeData:d flags:flags]; }]; }
#endif
- (void)presentViewController:(UIViewController *)vc animated:(BOOL)flag completion:(void (^)(void))completion { [self tkStampPresentedController:vc]; if ([vc respondsToSelector:@selector(screenId)] && vc.presentationController) [self attachSheetDelegate:vc.presentationController]; [super presentViewController:vc animated:flag completion:completion]; [self tkAttachActiveSheetDelegates]; }
- (void)tkFlushPendingInput { if (self.tkFlushPendingQueue) { self.tkFlushPendingQueue(); return; } AmIosHost *h = self.alienHost; while (h && am_ios_host_pending_deep_links(h) > 0) { if (am_ios_host_drain_deep_link(h, 0) != AM_OK) break; [self dispatchCommittedEffects]; } }
- (BOOL)requestSerializedOriginPop:(uint32_t)originScreenId resultingDepth:(uint32_t)depth { return [self requestSerializedOriginPop:originScreenId resultingDepth:depth originViewEpoch:self.topPresentationTag ? self.presentationEpoch : am_ios_host_view_epoch(self.alienHost)]; }
- (BOOL)requestSerializedOriginPop:(uint32_t)sid resultingDepth:(uint32_t)depth originViewEpoch:(uint32_t)ep {
  return [self tkPopOrigin:[self tkTag:sid depth:depth epoch:ep view:nil instance:self.activeInstanceId] from:nil]; }
- (void)dismissSheet:(UIViewController *)sc instance:(uint64_t)inst epoch:(uint32_t)ep depth:(uint32_t)depth {
  uint64_t top = self.topPresentationTag;
  if (!sc || sc != self.topPresentationSheet || self.topPresentationOverlay || !top || (top & 15) != depth + 1L || inst != self.activeInstanceId || ep != self.presentationEpoch) return;
  [self tkPopOrigin:[self tkTag:(uint32_t)(top >> 4) depth:depth epoch:ep view:nil instance:inst] from:sc];
}
- (BOOL)tkLive:(AMTouchKitOriginTag *)t from:(id)origin over:(UIView *)overlay hosted:(BOOL)hosted at:(uint64_t)at {
  NSInteger top = self.topPresentationTag; /* nonzero means occupied, even by screen 0 */
  if (!self.alienHost || !t || !t.viewEpoch || t.viewEpoch != (hosted || top ? self.presentationEpoch : am_ios_host_view_epoch(self.alienHost)) /* app stacks commit past presentationEpoch */ || overlay != self.topPresentationOverlay || t.instanceId != self.activeInstanceId || at != ((uint64_t)am_ios_host_view_epoch(self.alienHost) << 32 | am_ios_host_frame_seq(self.alienHost))) return NO;
  if (top && ((top >> 4) != t.screenId || (top & 15) != t.resultingDepth + 1L)) return NO;
  if ([origin isKindOfClass:UIView.class]) return [(UIView *)origin window] && [origin isDescendantOfView:t.owningView] && t.owningView == (overlay ?: self.topPresentationSheet.view ?: t.owningView); /* a host stack: its top view */
  return !origin || origin == self.topPresentationSheet; /* sender view, native sheet, or nil (programmatic) */
}
- (BOOL)tkPopOrigin:(AMTouchKitOriginTag *)t from:(id)origin {
  uint64_t at = ((uint64_t)am_ios_host_view_epoch(self.alienHost) << 32 | am_ios_host_frame_seq(self.alienHost)); /* any later commit refuses */
  UIView *overlay = self.topPresentationOverlay;
  BOOL hosted = self.topPresentationTag != 0;
  if (![self tkLive:t from:origin over:overlay hosted:hosted at:at]) return NO;
  [self tkFlushPendingInput];
  if (![self tkLive:t from:origin over:overlay hosted:hosted at:at]) return NO;
  uint32_t (^provider)(void) = self.tkCommittedTopScreenProvider;
  if ((provider && provider() != t.screenId) || ![self tkLive:t from:origin over:overlay hosted:hosted at:at]) return NO;
  if (!self.topPresentationTag && (!provider || !t.screenId)) return NO;
  if (am_ios_host_send_dismiss_modal(self.alienHost, (uint32_t)(at >> 32), t.resultingDepth, 0) != AM_OK) return NO;
  [self dispatchCommittedEffects];
  return YES; }
- (void)attachSheetDelegate:(UIPresentationController *)pc { if (!pc) return; [self tkStampPresentedController:pc.presentedViewController]; pc.delegate = self; }
- (AMTouchKitOriginTag *)tkFindOriginTagForView:(UIView *)view { for (UIView *c = view; c; c = c.superview) { AMTouchKitOriginTag *t = objc_getAssociatedObject(c, kAMTouchKitOriginTagKey); if (t) return t; } return nil; }
- (void)presentationControllerDidAttemptToDismiss:(UIPresentationController *)pc {
  [self tkPopOrigin:[self tkFindOriginTagForView:pc.presentedViewController.view] from:pc.presentedViewController.view];
}
- (void)dismissPresentation:(id)sender {
  NSInteger top = self.topPresentationTag; /* 0: an app-owned view, routed by its stamped origin */
  if (![sender isKindOfClass:UIView.class] || (top && [(UIView *)sender tag] != top)) return;
  [self tkPopOrigin:top ? [self tkSyncPlainOverlayTags] : [self tkFindOriginTagForView:sender] from:sender];
}
@end
#endif
#endif
