const __m_protocol=(()=>{
const AM_OK = 0;
const AM_STATUS_MEASURE_PENDING = 1;
const AM_STATUS_PATCH_PENDING = 2;
const AM_ERR_INVALID = -1;
const AM_ERR_OVERFLOW = -2;
const AM_ERR_DIV_ZERO = -3;
const AM_ERR_SHIFT = -4;
const AM_ERR_FUEL = -5;
const AM_ERR_STACK = -6;
const AM_ERR_OOM = -7;
const AM_ERR_FRAME_LIMIT = -8;
const AM_ERR_STATE_TOO_LARGE = -9;
const AM_ERR_SCHEMA_MISMATCH = -10;
const AM_ERR_VIEWPORT_ROWS = -11;
const AM_ERR_NO_ROW_RENDERER = -12;
const AM_ERR_DUP_KEY = -13;
const AM_ERR_MEASURE_LIMIT = -14;
const AM_ERR_MEASURE_ENV = -15;
const AM_ERR_PENDING = -16;
const AM_ERR_EFFECTS_PENDING = -17;
const AM_ERR_EPOCH_EXHAUSTED = -18;
const AM_ERR_EFFECT_CAP = -19;
const AM_ERR_WRONG_THREAD = -20;
const AM_ERR_BUSY = -21;
const AM_ERR_VERIFY = -22;
const AM_ERR_CAP_DENIED = -23;
const AM_ERR_UTF8 = -24;
const AM_ERR_POLICY_DENIED = -25;
const AM_ERR_DISPATCH_FAILED = -26;
const AM_ERR_PAYLOAD_TOO_LARGE = -27;
const AM_ERR_AUTH = -28;
const AM_ERR_RELOAD_SEQ = -29;
const AM_ERR_CANCELLED = -30;
const AM_ERR_UNAVAILABLE = -31;
const AM_ABORT_VALIDATION = 1;
const AM_ABORT_HOST_RESET = 2;
const AM_PROFILE_LEGACY_V1 = 0;
const AM_PROFILE_WAVE3_V1 = 1;
const AM_PROFILE_UI_V1 = 2;
const AM_PROFILE_MAX = 2;
const AM_Q4_UNIT = 16;
const AM_Q4_COORD_MIN = -536870912;
const AM_Q4_COORD_MAX = 536870911;
const AM_SHEET_TOP_MARGIN_Q4 = 864;
const AM_PHYS_SCROLL_MAX_PX = 4194304;
const AM_NATIVE_KIND_MAX_BYTES = 64;
const AM_NATIVE_CONFIG_MAX_BYTES = 8192;
const AM_NATIVE_CONFIG_AGG_WIDGET = 8192;
const AM_NATIVE_CONFIG_AGG_LARGE = 65536;
const AM_NATIVE_EVENT_STR_MAX = 4096;
const AM_NATIVE_EFF_SVC_MAX = 64;
const AM_NATIVE_EFF_BODY_MAX = 8192;
const AM_MAGIC_AMBP = 1346522433;
const AM_MAGIC_AMEV = 1447382337;
const AM_MAGIC_AMEF = 1178946881;
const AM_MAGIC_AMMQ = 1364020545;
const AM_MAGIC_AMMR = 1380797761;
const AM_MAGIC_AMST = 1414745409;
const AM_MAGIC_AMBC = 1128418625;
const AM_PROTO_VERSION = 1;
const AM_AMBP_HDR_SIZE = 20;
const AM_AMEV_HDR_SIZE = 20;
const AM_AMEV_REC_HDR_SIZE = 44;
const AM_AMEF_HDR_SIZE = 16;
const AM_AMMQ_HDR_SIZE = 24;
const AM_AMMR_HDR_SIZE = 24;
const AMBP_FLAG_FULL_RESET = 1;
const AM_EV_FLAG_REQUEST_RESET = 1;
const AM_EV_FLAG_QUARANTINE_ASYNC = 2;
const AM_VIEW_BOX = 0;
const AM_VIEW_VSTACK = 1;
const AM_VIEW_HSTACK = 2;
const AM_VIEW_ZSTACK = 3;
const AM_VIEW_TEXT = 4;
const AM_VIEW_BUTTON = 5;
const AM_VIEW_TEXT_FIELD = 6;
const AM_VIEW_IMAGE = 7;
const AM_VIEW_SCROLL_VIEW = 8;
const AM_VIEW_LAZY_LIST = 9;
const AM_VIEW_TOGGLE = 10;
const AM_VIEW_SPACER = 11;
const AM_VIEW_KIND_COUNT = 12;
const AM_VIEW_NATIVE = 12;
const AM_VIEW_KIND_COUNT_UI = 13;
const AM_PRES_NAV = 1;
const AM_PRES_SHEET = 2;
const AM_PRES_ALERT = 3;
const AM_BP_CREATE = 1;
const AM_BP_SET_ROOT = 2;
const AM_BP_PRESENT_STACK = 3;
const AM_BP_REMOVE_CHILD = 4;
const AM_BP_DESTROY = 5;
const AM_BP_MOVE_CHILD = 6;
const AM_BP_INSERT_CHILD = 7;
const AM_BP_SET_PROP_I32 = 8;
const AM_BP_SET_PROP_STR = 9;
const AM_BP_UNSET_PROP = 10;
const AM_BP_BIND_EVENT = 11;
const AM_BP_SET_FRAME = 12;
const AM_BP_LIST_WINDOW = 13;
const AM_BP_SCROLL_TO = 14;
const AM_BP_SCROLL_RESTORE = 15;
const AM_PROP_BG_RGBA = 1;
const AM_PROP_FG_RGBA = 2;
const AM_PROP_FONT_SIZE_Q4 = 3;
const AM_PROP_FONT_WEIGHT = 4;
const AM_PROP_RADIUS_Q4 = 5;
const AM_PROP_BORDER_W_Q4 = 6;
const AM_PROP_BORDER_RGBA = 7;
const AM_PROP_OPACITY_Q8 = 8;
const AM_PROP_Z_INDEX = 9;
const AM_PROP_CHECKED = 10;
const AM_PROP_ENABLED = 11;
const AM_PROP_CLIP = 12;
const AM_PROP_TEXT_REV = 13;
const AM_PROP_MAX_LINES = 14;
const AM_PROP_TEXT_ALIGN = 15;
const AM_PROP_FIELD_ID = 16;
const AM_PROP_SCROLL_CONTENT_H = 17;
const AM_PROP_IMAGE_FIT = 18;
const AM_PROP_IMAGE_ASPECT_Q4 = 19;
const AM_PROP_REFRESHING = 20;
const AM_PROP_NAV_TRANSITION = 21;
const AM_PROP_A11Y_TRAITS = 22;
const AM_PROP_SCALE_Q8 = 23;
const AM_PROP_TRANSLATE_X_Q4 = 24;
const AM_PROP_TRANSLATE_Y_Q4 = 25;
const AM_PROP_ROTATE_Q4 = 26;
const AM_PROP_ANIM_DURATION_MS = 27;
const AM_PROP_ANIM_CURVE = 28;
const AM_PROP_SHEET_DETENT = 29;
const AM_PROP_TEXT = 100;
const AM_PROP_PLACEHOLDER = 101;
const AM_PROP_ASSET_ID = 102;
const AM_PROP_A11Y_LABEL = 103;
const AM_PROP_A11Y_ROLE = 104;
const AM_PROP_TEST_ID = 105;
const AM_PROP_IMAGE_URI = 106;
const AM_PROP_IMAGE_PLACEHOLDER = 107;
const AM_PROP_NATIVE_KIND = 108;
const AM_PROP_NATIVE_CONFIG = 109;
const AM_ANIM_CURVE_LINEAR = 0;
const AM_ANIM_CURVE_EASE_IN_OUT = 1;
const AM_ANIM_CURVE_SPRING_SNAPPY = 2;
const AM_ANIM_CURVE_SPRING_BOUNCY = 3;
const AM_SHEET_DETENT_LARGE = 0;
const AM_SHEET_DETENT_MEDIUM = 1;
const AM_SHEET_DETENT_MEDIUM_AND_LARGE = 2;
const AM_GEST_PHASE_BEGIN = 0;
const AM_GEST_PHASE_CHANGE = 1;
const AM_GEST_PHASE_END = 2;
const AM_GEST_PHASE_CANCEL = 3;
const AM_EV_VIEWPORT = 1;
const AM_EV_TAP = 2;
const AM_EV_LONG_PRESS = 3;
const AM_EV_TEXT_CHANGE = 4;
const AM_EV_TOGGLE = 5;
const AM_EV_SCROLL = 6;
const AM_EV_NAV_POP = 7;
const AM_EV_TIMER = 8;
const AM_EV_EFFECT_RESULT = 9;
const AM_EV_KIND_MAX = 9;
const AM_EV_SWIPE = 11;
const AM_EV_REFRESH = 12;
const AM_EV_INSETS = 13;
const AM_EV_DEEP_LINK = 14;
const AM_EV_KIND_MAX_WAVE3 = 14;
const AM_EV_PINCH = 15;
const AM_EV_PAN = 16;
const AM_EV_DOUBLE_TAP = 17;
const AM_EV_NATIVE_EVENT = 18;
const AM_EV_KIND_MAX_UI = 18;
const AM_EFF_TIMER = 1;
const AM_EFF_LOG = 2;
const AM_EFF_HAPTIC = 3;
const AM_EFF_HTTP = 4;
const AM_EFF_STORAGE = 5;
const AM_EFF_NATIVE = 6;
const AM_CAP_NONE = 0;
const AM_CAP_TIMER = 1;
const AM_CAP_LOG = 2;
const AM_CAP_HAPTIC = 4;
const AM_CAP_NET = 8;
const AM_CAP_STORAGE = 16;
const AM_CAP_NATIVE = 32;
function amProfileValid(profile) {
return profile === AM_PROFILE_LEGACY_V1 || profile === AM_PROFILE_WAVE3_V1 || profile === AM_PROFILE_UI_V1;
}
function amProfileViewCount(profile) {
if (profile === AM_PROFILE_UI_V1) return AM_VIEW_KIND_COUNT_UI;
if (profile === AM_PROFILE_LEGACY_V1 || profile === AM_PROFILE_WAVE3_V1) return AM_VIEW_KIND_COUNT;
return 0;
}
function amProfileViewAdmitted(profile, kind) {
return Number.isInteger(kind) && kind >= 0 && kind < amProfileViewCount(profile);
}
function amProfilePropI32Admitted(profile, propId) {
if (profile === AM_PROFILE_LEGACY_V1) return propId >= AM_PROP_BG_RGBA && propId <= AM_PROP_SCROLL_CONTENT_H;
if (profile === AM_PROFILE_WAVE3_V1) return propId >= AM_PROP_BG_RGBA && propId <= AM_PROP_A11Y_TRAITS;
if (profile === AM_PROFILE_UI_V1) return propId >= AM_PROP_BG_RGBA && propId <= AM_PROP_SHEET_DETENT;
return false;
}
function amProfilePropStrAdmitted(profile, propId) {
if (profile === AM_PROFILE_LEGACY_V1) return propId >= AM_PROP_TEXT && propId <= AM_PROP_TEST_ID;
if (profile === AM_PROFILE_WAVE3_V1) return propId >= AM_PROP_TEXT && propId <= AM_PROP_IMAGE_PLACEHOLDER;
if (profile === AM_PROFILE_UI_V1) return propId >= AM_PROP_TEXT && propId <= AM_PROP_NATIVE_CONFIG;
return false;
}
function amProfileEventAdmitted(profile, evKind) {
const legacy = evKind >= AM_EV_VIEWPORT && evKind <= AM_EV_EFFECT_RESULT;
if (profile === AM_PROFILE_LEGACY_V1) return legacy;
if (profile === AM_PROFILE_WAVE3_V1) return legacy || (evKind >= AM_EV_SWIPE && evKind <= AM_EV_DEEP_LINK);
if (profile === AM_PROFILE_UI_V1) return legacy || (evKind >= AM_EV_SWIPE && evKind <= AM_EV_NATIVE_EVENT);
return false;
}
function amProfileEventBindable(profile, viewKind, evKind) {
if (!amProfileViewAdmitted(profile, viewKind)) return false;
const base = evKind >= AM_EV_TAP && evKind <= AM_EV_SCROLL;
const w3 = evKind === AM_EV_SWIPE || evKind === AM_EV_REFRESH;
const uig = evKind === AM_EV_PINCH || evKind === AM_EV_PAN || evKind === AM_EV_DOUBLE_TAP;
if (profile === AM_PROFILE_LEGACY_V1) return base;
if (profile === AM_PROFILE_WAVE3_V1) return base || w3;
if (profile === AM_PROFILE_UI_V1) return base || w3 || uig || (evKind === AM_EV_NATIVE_EVENT && viewKind === AM_VIEW_NATIVE);
return false;
}
function amProfileEffectAdmitted(profile, effKind) {
if (profile === AM_PROFILE_LEGACY_V1 || profile === AM_PROFILE_WAVE3_V1) return effKind >= AM_EFF_TIMER && effKind <= AM_EFF_STORAGE;
if (profile === AM_PROFILE_UI_V1) return effKind >= AM_EFF_TIMER && effKind <= AM_EFF_NATIVE;
return false;
}
function amProfileCapMask(profile) {
if (profile === AM_PROFILE_LEGACY_V1 || profile === AM_PROFILE_WAVE3_V1) return 0x1F;
if (profile === AM_PROFILE_UI_V1) return 0x3F;
return 0;
}
function amPropI32Default(propId) {
switch (propId) {
case AM_PROP_FG_RGBA: return 0x000000FF;
case AM_PROP_FONT_SIZE_Q4: return 224;
case AM_PROP_FONT_WEIGHT: return 400;
case AM_PROP_OPACITY_Q8: return 255;
case AM_PROP_ENABLED: return 1;
case AM_PROP_SCALE_Q8: return 256;
default: return 0;
}
}
return{AM_OK,AM_STATUS_MEASURE_PENDING,AM_STATUS_PATCH_PENDING,AM_ERR_INVALID,AM_ERR_OVERFLOW,AM_ERR_DIV_ZERO,AM_ERR_SHIFT,AM_ERR_FUEL,AM_ERR_STACK,AM_ERR_OOM,AM_ERR_FRAME_LIMIT,AM_ERR_STATE_TOO_LARGE,AM_ERR_SCHEMA_MISMATCH,AM_ERR_VIEWPORT_ROWS,AM_ERR_NO_ROW_RENDERER,AM_ERR_DUP_KEY,AM_ERR_MEASURE_LIMIT,AM_ERR_MEASURE_ENV,AM_ERR_PENDING,AM_ERR_EFFECTS_PENDING,AM_ERR_EPOCH_EXHAUSTED,AM_ERR_EFFECT_CAP,AM_ERR_WRONG_THREAD,AM_ERR_BUSY,AM_ERR_VERIFY,AM_ERR_CAP_DENIED,AM_ERR_UTF8,AM_ERR_POLICY_DENIED,AM_ERR_DISPATCH_FAILED,AM_ERR_PAYLOAD_TOO_LARGE,AM_ERR_AUTH,AM_ERR_RELOAD_SEQ,AM_ERR_CANCELLED,AM_ERR_UNAVAILABLE,AM_ABORT_VALIDATION,AM_ABORT_HOST_RESET,AM_PROFILE_LEGACY_V1,AM_PROFILE_WAVE3_V1,AM_PROFILE_UI_V1,AM_PROFILE_MAX,AM_Q4_UNIT,AM_Q4_COORD_MIN,AM_Q4_COORD_MAX,AM_SHEET_TOP_MARGIN_Q4,AM_PHYS_SCROLL_MAX_PX,AM_NATIVE_KIND_MAX_BYTES,AM_NATIVE_CONFIG_MAX_BYTES,AM_NATIVE_CONFIG_AGG_WIDGET,AM_NATIVE_CONFIG_AGG_LARGE,AM_NATIVE_EVENT_STR_MAX,AM_NATIVE_EFF_SVC_MAX,AM_NATIVE_EFF_BODY_MAX,AM_MAGIC_AMBP,AM_MAGIC_AMEV,AM_MAGIC_AMEF,AM_MAGIC_AMMQ,AM_MAGIC_AMMR,AM_MAGIC_AMST,AM_MAGIC_AMBC,AM_PROTO_VERSION,AM_AMBP_HDR_SIZE,AM_AMEV_HDR_SIZE,AM_AMEV_REC_HDR_SIZE,AM_AMEF_HDR_SIZE,AM_AMMQ_HDR_SIZE,AM_AMMR_HDR_SIZE,AMBP_FLAG_FULL_RESET,AM_EV_FLAG_REQUEST_RESET,AM_EV_FLAG_QUARANTINE_ASYNC,AM_VIEW_BOX,AM_VIEW_VSTACK,AM_VIEW_HSTACK,AM_VIEW_ZSTACK,AM_VIEW_TEXT,AM_VIEW_BUTTON,AM_VIEW_TEXT_FIELD,AM_VIEW_IMAGE,AM_VIEW_SCROLL_VIEW,AM_VIEW_LAZY_LIST,AM_VIEW_TOGGLE,AM_VIEW_SPACER,AM_VIEW_KIND_COUNT,AM_VIEW_NATIVE,AM_VIEW_KIND_COUNT_UI,AM_PRES_NAV,AM_PRES_SHEET,AM_PRES_ALERT,AM_BP_CREATE,AM_BP_SET_ROOT,AM_BP_PRESENT_STACK,AM_BP_REMOVE_CHILD,AM_BP_DESTROY,AM_BP_MOVE_CHILD,AM_BP_INSERT_CHILD,AM_BP_SET_PROP_I32,AM_BP_SET_PROP_STR,AM_BP_UNSET_PROP,AM_BP_BIND_EVENT,AM_BP_SET_FRAME,AM_BP_LIST_WINDOW,AM_BP_SCROLL_TO,AM_BP_SCROLL_RESTORE,AM_PROP_BG_RGBA,AM_PROP_FG_RGBA,AM_PROP_FONT_SIZE_Q4,AM_PROP_FONT_WEIGHT,AM_PROP_RADIUS_Q4,AM_PROP_BORDER_W_Q4,AM_PROP_BORDER_RGBA,AM_PROP_OPACITY_Q8,AM_PROP_Z_INDEX,AM_PROP_CHECKED,AM_PROP_ENABLED,AM_PROP_CLIP,AM_PROP_TEXT_REV,AM_PROP_MAX_LINES,AM_PROP_TEXT_ALIGN,AM_PROP_FIELD_ID,AM_PROP_SCROLL_CONTENT_H,AM_PROP_IMAGE_FIT,AM_PROP_IMAGE_ASPECT_Q4,AM_PROP_REFRESHING,AM_PROP_NAV_TRANSITION,AM_PROP_A11Y_TRAITS,AM_PROP_SCALE_Q8,AM_PROP_TRANSLATE_X_Q4,AM_PROP_TRANSLATE_Y_Q4,AM_PROP_ROTATE_Q4,AM_PROP_ANIM_DURATION_MS,AM_PROP_ANIM_CURVE,AM_PROP_SHEET_DETENT,AM_PROP_TEXT,AM_PROP_PLACEHOLDER,AM_PROP_ASSET_ID,AM_PROP_A11Y_LABEL,AM_PROP_A11Y_ROLE,AM_PROP_TEST_ID,AM_PROP_IMAGE_URI,AM_PROP_IMAGE_PLACEHOLDER,AM_PROP_NATIVE_KIND,AM_PROP_NATIVE_CONFIG,AM_ANIM_CURVE_LINEAR,AM_ANIM_CURVE_EASE_IN_OUT,AM_ANIM_CURVE_SPRING_SNAPPY,AM_ANIM_CURVE_SPRING_BOUNCY,AM_SHEET_DETENT_LARGE,AM_SHEET_DETENT_MEDIUM,AM_SHEET_DETENT_MEDIUM_AND_LARGE,AM_GEST_PHASE_BEGIN,AM_GEST_PHASE_CHANGE,AM_GEST_PHASE_END,AM_GEST_PHASE_CANCEL,AM_EV_VIEWPORT,AM_EV_TAP,AM_EV_LONG_PRESS,AM_EV_TEXT_CHANGE,AM_EV_TOGGLE,AM_EV_SCROLL,AM_EV_NAV_POP,AM_EV_TIMER,AM_EV_EFFECT_RESULT,AM_EV_KIND_MAX,AM_EV_SWIPE,AM_EV_REFRESH,AM_EV_INSETS,AM_EV_DEEP_LINK,AM_EV_KIND_MAX_WAVE3,AM_EV_PINCH,AM_EV_PAN,AM_EV_DOUBLE_TAP,AM_EV_NATIVE_EVENT,AM_EV_KIND_MAX_UI,AM_EFF_TIMER,AM_EFF_LOG,AM_EFF_HAPTIC,AM_EFF_HTTP,AM_EFF_STORAGE,AM_EFF_NATIVE,AM_CAP_NONE,AM_CAP_TIMER,AM_CAP_LOG,AM_CAP_HAPTIC,AM_CAP_NET,AM_CAP_STORAGE,AM_CAP_NATIVE,amProfileValid,amProfileViewCount,amProfileViewAdmitted,amProfilePropI32Admitted,amProfilePropStrAdmitted,amProfileEventAdmitted,amProfileEventBindable,amProfileEffectAdmitted,amProfileCapMask,amPropI32Default};
})();
const __m_codec=(()=>{
const AM=__m_protocol;
const Q4MIN = AM.AM_Q4_COORD_MIN, Q4MAX = AM.AM_Q4_COORD_MAX;
const inQ4 = (v) => v >= Q4MIN && v <= Q4MAX;
const isI32 = (v) => Number.isInteger(v) && v >= -2147483648 && v <= 2147483647;
const viewCount = AM.amProfileViewCount, evAdmitted = AM.amProfileEventAdmitted, effAdmitted = AM.amProfileEffectAdmitted;
const capMask = AM.amProfileCapMask, propIsI32 = AM.amProfilePropI32Admitted, propIsStr = AM.amProfilePropStrAdmitted;
const evBindable = (p, k) => AM.amProfileEventBindable(p, p > 1 ? 12 : 0, k);
const R = { 3: [16, 4096], 4: [100, 900], 5: [0, Q4MAX], 6: [0, Q4MAX], 8: [0, 255], 10: [0, 1], 11: [0, 1], 12: [0, 1],
14: [0, 65535], 15: [0, 2], 17: [0, Q4MAX], 23: [16, 4096], 24: [Q4MIN, Q4MAX], 25: [Q4MIN, Q4MAX], 26: [-5760, 5760],
27: [0, 10000], 28: [0, 3], 29: [0, 2] };
const propValid = (p, id, v) => propIsI32(p, id) && isI32(v) && (!R[id] || (v >= R[id][0] && v <= R[id][1]));
const isKindId = (s) => typeof s === "string" && /^[a-z0-9._-]{1,64}$/.test(s);
const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const utf8 = (s) => TE.encode(s), utf8Len = (s) => TE.encode(s).length;
function utf8Decode(b) { try { return TD.decode(b); } catch { return null; } }
function trsInvert(w, h, tx, ty, rot, sc, px, py) {
const r = (rot / 16) * Math.PI / 180, s = sc / 256, c = Math.cos(r), n = Math.sin(r), dx = px - w / 2 - tx / 16, dy = py - h / 2 - ty / 16;
return [w / 2 + (dx * c + dy * n) / s, h / 2 + (-dx * n + dy * c) / s];
}
const cssTransform = (tx, ty, rot, sc) => `translate3d(${tx / 16}px, ${ty / 16}px, 0) rotate(${rot / 16}deg) scale(${sc / 256})`;
function packVel(vx, vy) { const c = (v) => Math.max(-32767, Math.min(32767, Math.round(v))) & 0xffff; return ((c(vx) << 16) | c(vy)) >>> 0; }
class AmInvalid extends Error { constructor(m, st = -1) { super(m); this.status = st; } }
const fail = (m, st) => { throw new AmInvalid(m, st); };
function reader(b, p = 0) {
const v = new DataView(b.buffer, b.byteOffset, b.length), at = (k) => { if (b.length - c.p < k) fail("tr"); c.p += k; return c.p - k; };
const c = { p, b, left: () => b.length - c.p, u8: () => b[at(1)], u16: () => v.getUint16(at(2), 1), u32: () => v.getUint32(at(4), 1),
i32: () => v.getInt32(at(4), 1), i64b: () => v.getBigInt64(at(8), 1), i64: () => Number(c.i64b()), u64: () => v.getBigUint64(at(8), 1),
bytes: (l) => b.subarray(at(l), c.p), str: (l) => utf8Decode(c.bytes(l)) ?? fail("utf8", -24) };
return c;
}
function writer(n) {
const b = new Uint8Array(n), v = new DataView(b.buffer), w = { b, p: 0 }, at = (k) => (w.p += k) - k;
return Object.assign(w, { u8: (x) => (b[at(1)] = x), u16: (x) => v.setUint16(at(2), x, 1), u32: (x) => v.setUint32(at(4), x >>> 0, 1),
i32: (x) => v.setInt32(at(4), x | 0, 1), i64: (x) => v.setBigInt64(at(8), BigInt(x), 1), u64: (x) => v.setBigUint64(at(8), BigInt(x), 1),
bytes: (x) => b.set(x, at(x.length)) });
}
const header = (r, m) => { if (r.u32() !== m || r.u16() !== 1) fail("h"); };
const done = (r) => { if (r.left()) fail("t"); };
function encodeEv(r) {
const s = r.str == null ? new Uint8Array(0) : utf8(r.str), w = writer(44 + s.length);
if (s.length > 65535) fail("str_len");
w.u8(r.kind); w.u8(0); w.u16(s.length);
[r.target, r.handler, r.ts | 0].forEach(w.u32);
w.i64(r.arg0 || 0); w.u32(r.arg1 || 0); w.i32(r.arg2 || 0);
[r.arg3 || 0, r.arg4 || 0, r.aux || 0].forEach(w.u32);
w.bytes(s); return w.b;
}
function encodeEvBatch(flags, viewEpoch, frameSeq, recs) {
const parts = recs.map(encodeEv), w = writer(parts.reduce((a, p) => a + p.length, 20));
w.u32(AM.AM_MAGIC_AMEV); w.u16(1); w.u16(flags); [viewEpoch, frameSeq, recs.length].forEach(w.u32); parts.forEach(w.bytes); return w.b;
}
const OPS = [, "id kind:8", "id", , "parent child", "id", "parent child index", "parent child index", "id prop:16 val:i",
"id prop:16 str:s", "id prop:16", "id ev:8 handler", "id x:i y:i w:i h:i",
"id list total first end itemH:i contentH:l origin:l restore:l scrollGen jump", "id target:l jump", "id target:l jump"];
const RD = { 8: "u8", 16: "u16", i: "i32", l: "i64", undefined: "u32" };
function decodeAmbp(b, profile) {
if (b.length < 20 || b.length > 4194304) fail("sz");
const r = reader(b); header(r, AM.AM_MAGIC_AMBP);
const flags = r.u16(), viewEpoch = r.u32(), frameSeq = r.u32(), n = r.u32(), ops = [];
if (flags & ~1 || n > 65536) fail("fl");
for (let i = 0; i < n; i++) {
const op = r.u8(), o = { op }, L = OPS[op];
if (op === 3) {
const d = r.u8(); o.entries = [];
for (let j = 0; j < d; j++) {
const e = { screen: r.u32(), root: r.u32(), pres: r.u8(), title: r.str(r.u16()) };
if (d > 8 || e.pres < 1 || e.pres > 3 || !e.root || o.entries.some((x) => x.screen === e.screen || x.root === e.root)) fail("pr");
o.entries.push(e);
}
} else if (!L) fail("op");
else for (const f of L.split(" ")) { const [k, t] = f.split(":"); o[k] = t === "s" ? r.str(r.u16()) : r[RD[t]](); }
const bad = {
1: o.kind >= viewCount(profile), 2: 0, 3: 0, 4: !o.parent || !o.child || o.parent === o.child || o.index >= 65536,
8: !propValid(profile, o.prop, o.val), 9: !propIsStr(profile, o.prop), 10: !propIsI32(profile, o.prop) && !propIsStr(profile, o.prop),
11: !evBindable(profile, o.ev), 12: !inQ4(o.x) || !inQ4(o.y) || o.w < 0 || o.h < 0,
13: o.total > 16777216 || o.itemH < 16 || o.itemH > 65536 || o.first > o.end || o.end > o.total || o.end - o.first > 256
|| o.contentH !== o.total * o.itemH || o.origin !== o.first * o.itemH || o.restore < 0 || o.restore > o.contentH || o.scrollGen >= 0xffffff00 || !o.list,
14: o.target < 0,
}[op === 6 || op === 7 ? 4 : op === 15 ? 14 : op];
if (bad || ("id" in o && !o.id && op !== 2)) fail(op);
ops.push(o);
}
done(r); return { flags, reset: (flags & 1) === 1, viewEpoch, frameSeq, ops };
}
function decodeAmef(b) {
if (b.length < 16 || b.length > 262144) fail("sz");
const r = reader(b); header(r, AM.AM_MAGIC_AMEF);
const flags = r.u16(), codeEpoch = r.u32(), n = r.u32(), effects = [];
if (flags || n > 256) fail("fl");
for (let i = 0; i < n; i++) {
const id = r.u32(), kind = r.u8();
if (r.u8()) fail("pad");
effects.push({ id, kind, payload: r.bytes(r.u16()).slice() });
}
done(r); return { codeEpoch, effects };
}
function parseNativePayload(bytes) {
const b = typeof bytes === "string" ? utf8(bytes) : bytes, lf = b.indexOf(10), body = b.subarray(lf + 1);
if (lf < 0 || body.length > 8192 || body.includes(0)) return { status: -1 };
const bs = utf8Decode(body), sid = utf8Decode(b.subarray(0, lf));
return bs === null ? { status: -24 } : isKindId(sid) ? { status: 0, service: sid, body: bs } : { status: -1 };
}
function decodeAmmq(b) {
const r = reader(b); header(r, AM.AM_MAGIC_AMMQ);
const q = { round: r.u16(), token: r.u64(), envGen: r.u32(), reqs: [] }, n = r.u32();
if (n > 512) fail("n");
for (let i = 0; i < n; i++) q.reqs.push({ id: r.u32(), font: r.u16(), weight: r.u16(), sizeQ4: r.i32(), maxWQ4: r.i32(), maxLines: r.u16(), text: r.str(r.u16()) });
done(r); return q;
}
function encodeAmmr(round, token, envGen, res) {
const w = writer(24 + 12 * res.length);
w.u32(AM.AM_MAGIC_AMMR); w.u16(1); w.u16(round); w.u64(token); w.u32(envGen); w.u32(res.length);
for (const x of res) { w.u32(x.id); w.i32(x.w); w.i32(x.h); }
return w.b;
}
return{AM,viewCount,evAdmitted,effAdmitted,capMask,propIsI32,propIsStr,evBindable,propValid,isKindId,utf8,utf8Len,utf8Decode,trsInvert,cssTransform,packVel,AmInvalid,reader,encodeEv,encodeEvBatch,decodeAmbp,decodeAmef,parseNativePayload,decodeAmmq,encodeAmmr};
})();
const __m_measure=(()=>{
const { AM, decodeAmmq, encodeAmmr }=__m_codec;
const AM_WEB_FONT_STACK = '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif';
const fontCss = (q, w) => `${w} ${q / 16}px ${AM_WEB_FONT_STACK}`;
const lineHQ4 = (q) => Math.ceil(q * 1.25);
class TextMeasurer {
constructor({ ctx, segmenter } = {}) {
this.ctx = ctx;
this.seg = segmenter !== undefined ? segmenter : typeof Intl !== "undefined" && Intl.Segmenter ? new Intl.Segmenter(undefined, { granularity: "grapheme" }) : null;
this.recent = new Map(); this.pinned = new Map();
}
wq4(s) { return Math.ceil(this.ctx.measureText(s).width * 16); }
graphemes(s) { return this.seg ? Array.from(this.seg.segment(s), (x) => x.segment) : Array.from(s); }
wrap(text, q, w, maxW, maxL = 0) {
this.ctx.font = fontCss(q, w);
const no = maxW <= 0 || maxW >= AM.AM_Q4_COORD_MAX, ls = [];
for (const para of text.split("\n")) {
if (no || this.wq4(para) <= maxW) { ls.push(para); continue; }
let ln = "";
for (const tok of para.split(/(?=\s)|(?<=\s)(?=\S)/)) {
const c = ln + tok;
if (this.wq4(c) <= maxW) { ln = c; continue; }
if (ln.trim()) { ls.push(ln.trimEnd()); ln = ""; }
const t = ln + (tok.trim() ? tok : "");
if (!t) continue;
if (this.wq4(t) <= maxW) { ln = t; continue; }
for (const g of this.graphemes(t)) { if (ln && this.wq4(ln + g) > maxW) { ls.push(ln); ln = ""; } ln += g; }
}
ls.push(ln.trimEnd());
}
if (maxL > 0 && ls.length > maxL) ls.length = maxL;
const lh = lineHQ4(q);
return { lines: ls, wQ4: ls.reduce((m, l) => Math.max(m, this.wq4(l)), 0), hQ4: ls.length * lh, lineH: lh, maxWQ4: maxW, ckey: `${q}|${w}|${maxL}|${text}` };
}
measureAmmq(ammq, envGen) {
const q = decodeAmmq(ammq);
if (this.recent.size > 4096) this.recent.clear();
return encodeAmmr(q.round, q.token, envGen, q.reqs.map((r) => {
const p = this.wrap(r.text, r.sizeQ4, r.weight, r.maxWQ4, r.maxLines);
this.recent.set(p.ckey, p);
return { id: r.id, w: p.wQ4, h: p.hQ4 };
}));
}
planFor(id, text, q, w, maxL, fw) {
const k = `${q}|${w}|${maxL}|${text}`, pin = this.pinned.get(id);
if (pin && pin.ckey === k && pin.wQ4 <= fw) return pin;
const r = this.recent.get(k);
const plan = r && r.wQ4 <= fw && (r.maxWQ4 === fw || r.lines.length === 1) ? r : this.wrap(text, q, w, fw, maxL);
this.pinned.set(id, plan);
return plan;
}
unpin(id) { this.pinned.delete(id); }
clear() { this.recent.clear(); this.pinned.clear(); }
}
function renderPlan(el, plan) {
el.textContent = plan.lines.map((l) => l || "\u200B").join("\n");
Object.assign(el.style, { whiteSpace: "pre", overflow: "hidden", lineHeight: plan.lineH / 16 + "px" });
}
function watchMeasureEnv(onChange, { win = globalThis, doc = globalThis.document } = {}) {
let mq, on = 1;
const f = (why) => on && onChange(why), fn = () => f("fonts");
const arm = () => { mq = win.matchMedia?.(`(resolution: ${win.devicePixelRatio || 1}dppx)`); mq?.addEventListener("change", () => { arm(); f("dpr"); }, { once: true }); };
arm(); doc?.fonts?.ready?.then(fn); doc?.fonts?.addEventListener?.("loadingdone", fn);
return () => { on = 0; doc?.fonts?.removeEventListener?.("loadingdone", fn); };
}
return{AM_WEB_FONT_STACK,fontCss,lineHQ4,TextMeasurer,renderPlan,watchMeasureEnv};
})();
const __m_native=(()=>{
const { isKindId, parseNativePayload, utf8Len }=__m_codec;
const STR = String.raw`"(?:[^"\\\x00-\x1f]|\\["\\/bfnrt]|\\u[0-9a-fA-F]{4})*"`;
const W = "[ \t\n\r]*", PAIR = STR + W + ":" + W + STR, LONE = /[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/;
const FLAT = new RegExp(`^${W}\\{${W}(?:${PAIR}(?:${W},${W}${PAIR})*)?${W}\\}${W}$`), TOK = new RegExp(`${W}(${STR})${W}:${W}(${STR})${W}[,}]`, "y");
function scanFlatJson(s) {
if (!FLAT.test(s)) return null;
const m = new Map();
TOK.lastIndex = s.indexOf("{") + 1;
for (let t; (t = TOK.exec(s));) {
const [k, v] = [JSON.parse(t[1]), JSON.parse(t[2])];
if (m.has(k) || LONE.test(k) || LONE.test(v)) return null;
m.set(k, v);
}
return JSON.parse(s) && m;
}
const PATH_RE = /^(?:[A-Za-z0-9\-._~!$&'()*+,;=/:@?#]|%[0-9A-Fa-f]{2})*$/;
const LABEL_RE = /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/;
function isHttpsUrl(u) {
if (typeof u !== "string" || utf8Len(u) > 2048 || /[\x00-\x20\x7f\\]/.test(u) || !u.startsWith("https://")) return false;
const r = u.slice(8), i = r.search(/[/?#]/), h = i < 0 ? r : r.slice(0, i), t = i < 0 ? "" : r.slice(i);
if (/[@:[\]]/.test(h) || h.length > 253) return false;
const ls = h.split(".");
return ls.length > 1 && ls.every((l) => LABEL_RE.test(l)) && /^[a-z]/.test(ls.at(-1)) && PATH_RE.test(t);
}
const SC = { "native.share": { title: [0, 120], text: [0, 1024], url: "url" }, "native.clipboard": { text: [1, 7800] }, "native.open_url": { url: "url" } };
function validateServiceBody(svc, body) {
const own = Object.hasOwn, sc = own(SC, svc) && SC[svc], m = sc && scanFlatJson(body);
if (!m || m.size > 3) return null;
const o = {};
for (const [k, v] of m) {
const r = own(sc, k) && sc[k];
if (!r || (r === "url" ? !isHttpsUrl(v) : utf8Len(v) < r[0] || utf8Len(v) > r[1])) return null;
o[k] = v;
}
if ((svc === "native.share" && !("text" in o || "url" in o)) || (svc === "native.open_url" && !("url" in o)) || (svc === "native.clipboard" && !("text" in o))) return null;
return o;
}
class AlienWebNativeRegistry {
#v = new Map(); #e = new Map();
registerView(k, f) { if (!isKindId(k) || typeof f?.create !== "function") throw new TypeError("registerView"); this.#v.set(k, f); }
registerEffect(id, handler, { activationSensitive = false } = {}) {
if (!isKindId(id) || typeof handler !== "function") throw new TypeError("registerEffect");
this.#e.set(id, Object.freeze({ handler, activationSensitive: activationSensitive === true }));
}
view(k) { return this.#v.get(k) || null; }
effect(id) { return this.#e.get(id) || null; }
}
const norm = (r) => (typeof r === "number" ? { status: r, detail: "" } : { status: r?.status | 0, detail: String(r?.detail ?? "") });
async function dispatchNative(reg, payload, permit, nav = globalThis.navigator) {
const f = parseNativePayload(payload);
if (f.status) return norm(f.status);
const s = reg.effect(f.service);
if (!s) return norm(-25);
if (s.activationSensitive && !(permit?.tryConsume() === true && nav?.userActivation?.isActive !== false)) return norm(-31);
try { return norm(await s.handler(f.body, { service: f.service })); } catch { return norm(-26); }
}
const mapErr = (e, table) => table[e?.name] ?? -26;
function installStandardServices(reg, { navigator: nav = globalThis.navigator, document: doc = globalThis.document } = {}) {
const a = (id, fn) => reg.registerEffect(id, (b) => { const o = validateServiceBody(id, b); return o ? fn(o) : -26; }, { activationSensitive: true });
a("native.share", async (o) => {
if (typeof nav?.share !== "function") return -31;
try { await nav.share(o); return 0; } catch (e) { return mapErr(e, { AbortError: -30, NotAllowedError: -31, InvalidStateError: -26 }); }
});
a("native.clipboard", async (o) => {
if (typeof nav?.clipboard?.writeText !== "function") return -31;
try { await nav.clipboard.writeText(o.text); return 0; } catch (e) { return mapErr(e, { NotAllowedError: -25 }); }
});
a("native.open_url", (o) => { Object.assign(doc.createElement("a"), { href: o.url, target: "_blank", rel: "noopener noreferrer" }).click(); return 0; });
return reg;
}
return{scanFlatJson,isHttpsUrl,validateServiceBody,AlienWebNativeRegistry,dispatchNative,installStandardServices};
})();
const __m_gestures=(()=>{
const { packVel }=__m_codec;
const TAP = 2, LONG = 3, TEXT = 4, TOGGLE = 5, PINCH = 15, PAN = 16, DTAP = 17;
const touchActionFor = (pinch, pan) => (pan ? "none" : "pan-y");
class ActivationPermit { #l = true; tryConsume() { const o = this.#l; this.#l = false; return o; } revoke() { this.#l = false; } }
const issuePermit = (ev, nav = globalThis.navigator) =>
(ev?.isTrusted === true && ["click", "pointerup", "touchend", "keydown"].includes(ev.type) && ev.eventPhase !== 0 && nav?.userActivation?.isActive !== false ? new ActivationPermit() : null);
const EMPTY_LEDGER = Object.freeze([]);
const frz = (l, n) => (n.length === l.length ? l : n.length ? Object.freeze(n) : EMPTY_LEDGER);
const ledgerRetain = (l, keep) => frz(l, l.filter((e) => keep(e[0], e[1])));
const ledgerRemove = (l, id, k) => ledgerRetain(l, (i, j) => i !== id || j !== k);
const ledgerAdd = (l, id, k) => (l.some((e) => e[0] === id && e[1] === k) ? l : Object.freeze([...l, Object.freeze([id, k])]));
const buildCancelBatch = (l, b, ep) => l.filter(([id, k]) => (k === PINCH || k === PAN) && b(id, k))
.map(([id, k]) => ({ kind: k, target: id, handler: b(id, k), arg0: k === PINCH ? 256 : 0, arg1: 0, arg2: 0, arg3: ep, arg4: 3, aux: 0 }));
class Coalescer {
constructor(sink, raf = globalThis.requestAnimationFrame || ((f) => setTimeout(f, 16))) { Object.assign(this, { q: [], sink, raf }); }
push(r) {
r.c = r.kind === 6 || r.arg4 === 1;
const i = r.c ? this.q.findIndex((x) => x.c && x.target === r.target && x.kind === r.kind) : -1;
if (i < 0) this.q.push(r); else this.q[i] = r;
if (!this.armed) { this.armed = 1; this.raf.call(globalThis, () => this.flush()); }
}
flush() { const q = this.q; this.q = []; this.armed = 0; if (q.length) this.sink(q); }
clear() { this.q = []; }
}
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const mid = (a, b) => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 });
const pt = (e) => ({ x: e.clientX || 0, y: e.clientY || 0 });
const isNat = (x, s) => { for (; x && x !== s; x = x.parentNode) { if (/^(INPUT|TEXTAREA|SELECT)$/.test(x.tagName) || (!x.amG && /^(BUTTON|A)$/.test(x.tagName))) return 1; if (x.amG) return 0; } return 1; };
class GestureController {
constructor(host, { now = () => performance.now(), timers = globalThis } = {}) {
Object.assign(this, { h: host, now, t: timers || globalThis, taps: new Map(), sess: new Map() });
this.gc = (e) => { if (this.sw(e)) { e.stopPropagation?.(); e.preventDefault?.(); } };
this.gp = (e) => { if (e.pointerType !== "touch" || isNat(e.target, host.mount)) this.g = 0; };
host.mount?.addEventListener?.("click", this.gc, true);
host.mount?.addEventListener?.("pointerdown", this.gp, true);
}
sw(e) {
const g = this.g;
if (e.detail === 0 || !g || this.now() > g.u || dist(g, pt(e)) > 28) return 0;
if (--g.n <= 0) this.g = 0;
return 1;
}
sync(el, id, b) {
el.style.touchAction = touchActionFor(b[PINCH], b[PAN]);
el.style.cursor = b[TAP] || b[DTAP] ? "pointer" : "";
const on = (t, f, ps) => el.addEventListener(t, f, { passive: ps });
if (b[PINCH] && !el.amP) { el.amP = 1; on("touchmove", (e) => this.touch(e, id), false); on("wheel", (e) => this.wheel(e, id), false); }
if (el.amG) return;
el.amG = new Map();
for (const [t, f] of Object.entries({ click: this.click, pointerdown: this.down, pointermove: this.move, pointerup: this.up, pointercancel: this.cancel, lostpointercapture: this.cancel, touchstart: this.touch, touchend: this.touch, touchcancel: this.touch, change: this.change, input: this.input })) on(t, (e) => f.call(this, e, id, el), true);
}
rec(kind, id, a) { return { kind, target: id, handler: this.h.bound(id, kind), arg0: 0, arg1: 0, arg2: 0, arg3: this.h.epoch(), arg4: 0, aux: 0, ...a }; }
click(e, id) {
const h = this.h, p = pt(e), prev = this.taps.get(id);
if (e.type === "click" && (this.sw(e) || (e.target && isNat(e.target, h.mount)))) return;
if (!h.bound(id, DTAP)) return h.bound(id, TAP) && h.emitDirect(this.rec(TAP, id), e);
if (prev) this.t.clearTimeout(prev.timer);
this.taps.delete(id);
if (prev && this.now() - prev.at <= 300 && dist(prev, p) <= 24) {
const [x, y] = h.local(id, p.x, p.y);
return h.emitDirect(this.rec(DTAP, id, { arg0: x, arg2: y }), e);
}
this.taps.set(id, { ...p, at: this.now(), timer: this.t.setTimeout(() => { this.taps.delete(id); h.bound(id, TAP) && h.emitDirect(this.rec(TAP, id), null); }, 300) });
}
change(e, id, el) { el.type === "checkbox" && this.h.bound(id, TOGGLE) && this.h.emitDirect(this.rec(TOGGLE, id, { arg1: +el.checked }), e); }
input(e, id, el) {
el.amRev = (((el.amRev & ~1) + 2) >>> 0) || 2;
if (this.h.bound(id, TEXT)) this.h.emitDirect(this.rec(TEXT, id, { arg1: el.amRev, str: el.value }), e);
}
begin(id, kind, pts) {
const h = this.h, s = { kind, T: h.transform(id), inv: h.parentInv(id), p0: pts[0], last: { ...pts[0], at: this.now() }, v: [0, 0], d: [0, 0] };
this.sess.set(id, s); h.gesture(id, kind, true);
if (kind === PAN) return this.emit(id, s, {});
s.d0 = Math.max(1, dist(...pts)); const m = mid(...pts), [x, y] = h.local(id, m.x, m.y, s.T);
this.emit(id, s, (s.a = { arg0: 256, arg1: x >>> 0, arg2: y }));
}
step(id, pts) {
const s = this.sess.get(id), now = this.now(); if (!s) return;
if (s.kind === PINCH) {
const m = mid(...pts), [x, y] = this.h.local(id, m.x, m.y, s.T);
s.a = { arg0: Math.max(16, Math.min(4096, Math.round((256 * dist(...pts)) / s.d0))), arg1: x >>> 0, arg2: y };
} else {
const p = pts[0], dt = Math.max(1, now - s.last.at);
s.v = s.inv((p.x - s.last.x) * 16000 / dt, (p.y - s.last.y) * 16000 / dt).map((q) => q / 16);
s.last = { ...p, at: now }; s.d = s.inv((p.x - s.p0.x) * 16, (p.y - s.p0.y) * 16);
s.a = { arg0: s.d[0], arg1: packVel(...s.v), arg2: s.d[1] };
}
this.emit(id, s, { ...s.a, arg4: 1 });
}
end(id, ph) {
const s = this.sess.get(id); if (!s) return;
this.sess.delete(id);
this.emit(id, s, ph === 3 ? { arg0: s.kind === PINCH ? 256 : 0, arg4: 3 } : { ...s.a, arg4: 2 });
this.h.gesture(id, s.kind, false);
}
emit(id, s, a) { if (this.h.bound(id, s.kind)) this.h.emitContinuous(this.rec(s.kind, id, a)); }
kd() { if (this.tp) this.tp.d = 1; }
down(e, id, el) {
const h = this.h, ep = h.epoch(), pid = e.pointerId;
if (e.pointerType !== "touch") this.g = this.tp = 0;
else if (e.isPrimary === false) this.kd();
else if (this.tp?.ev !== e && !isNat(e.target || el, h.mount) && (h.bound(id, TAP) || h.bound(id, DTAP)))
this.tp = { ev: e, id, pid, ...pt(e) };
if (this.lpE !== e) { this.t.clearTimeout(this.lp); this.lp = 0; }
if (h.bound(id, LONG)) { this.lpE = e; this.lp = this.t.setTimeout(() => { this.lp = 0; this.kd(); if (h.epoch() === ep && h.bound(id, LONG)) h.emitDirect(this.rec(LONG, id), null); }, 500); }
if (!h.bound(id, PAN)) return;
el.setPointerCapture?.(pid); el.amG.set(pid, pt(e));
const pts = [...el.amG.values()];
if (pts.length === 1) this.begin(id, PAN, pts);
else if (pts.length === 2 && h.bound(id, PINCH)) { this.kd(); this.end(id, 2); this.begin(id, PINCH, pts); }
}
move(e, id, el) {
const pid = e.pointerId; this.t.clearTimeout(this.lp);
if (this.tp?.pid === pid && dist(this.tp, pt(e)) > 10) this.kd();
if (el.amG.has(pid)) { el.amG.set(pid, pt(e)); this.step(id, [...el.amG.values()]); }
}
up(e, id, el) {
const tp = this.tp, p = pt(e), own = tp && tp.id === id && tp.pid === e.pointerId;
this.lift(e, id, el, 2); if (!own) return;
this.tp = 0; const now = this.now(), g = this.g;
this.g = { ...p, u: now + 500, n: g && g.u > now && dist(g, p) <= 28 ? g.n + 1 : 1 };
if (!tp.d && dist(tp, p) <= 10 && !el.disabled) this.click(e, id);
}
cancel(e, id, el) { this.lift(e, id, el, 3); }
lift(e, id, el, ph) { if (ph === 3 && this.tp?.pid === e.pointerId) this.tp = 0; this.t.clearTimeout(this.lp); if (el.amG.delete(e.pointerId)) this.end(id, ph); }
touch(e, id) {
if (!this.h.bound(id, PINCH) || this.h.bound(id, PAN)) return;
const ts = Array.from(e.touches || [], pt).slice(0, 2);
if (ts.length > 1) this.kd();
if (e.type === "touchmove" && ts.length > 1) e.preventDefault();
if (ts.length > 1) this.sess.has(id) ? this.step(id, ts) : this.begin(id, PINCH, ts);
else this.end(id, e.type === "touchcancel" ? 3 : 2);
}
wheel(e, id) {
if (!e.ctrlKey || !this.h.bound(id, PINCH)) return;
e.preventDefault();
const c = pt(e), at = (r) => [{ x: c.x - r, y: c.y }, { x: c.x + r, y: c.y }];
if (!this.sess.has(id)) { this.begin(id, PINCH, at(50)); this.sess.get(id).k = 1; }
const s = this.sess.get(id); s.k *= Math.exp(-e.deltaY / 100); this.step(id, at(50 * s.k));
this.t.clearTimeout(s.timer); s.timer = this.t.setTimeout(() => this.end(id, 2), 150);
}
reset(d) {
for (const p of this.taps.values()) this.t.clearTimeout(p.timer);
this.t.clearTimeout(this.lp); this.lp = this.lpE = this.tp = 0;
this.taps.clear(); this.sess.clear();
if (d) { this.g = 0; this.h.mount?.removeEventListener?.("click", this.gc, true); this.h.mount?.removeEventListener?.("pointerdown", this.gp, true); }
}
}
return{touchActionFor,ActivationPermit,issuePermit,EMPTY_LEDGER,ledgerRetain,ledgerRemove,ledgerAdd,buildCancelBatch,Coalescer,GestureController};
})();
const __m_reconciler=(()=>{
const { AM, AmInvalid, isKindId, utf8Len, cssTransform }=__m_codec;
const { EMPTY_LEDGER, ledgerRetain }=__m_gestures;
const { fontCss, renderPlan }=__m_measure;
const bad = (m) => { throw new AmInvalid(String(m)); };
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const AM_WEB_MAX_SENTINEL_PX = 4194304;
class AbortBreaker {
constructor(now) { this.now = now; this.h = []; }
hit() { const t = this.now(); this.h = this.h.filter((x) => t - x < 10000).concat(t); return this.h.length >= 3; }
}
const emptyShadow = () => ({ nodes: new Map(), root: 0, stack: [] });
const cloneShadow = (sh) => ({ ...sh, stack: sh.stack.slice(),
nodes: new Map([...sh.nodes].map(([k, n]) => [k, { ...n, children: n.children.slice(), p: { ...n.p }, s: { ...n.s }, b: { ...n.b } }])) });
function prepare(patch, committed, ledger = EMPTY_LEDGER) {
const sh = patch.reset ? emptyShadow() : cloneShadow(committed), N = sh.nodes, td = new Set(), cr = new Set(), st = new Set(), sc = [];
const get = (i) => N.get(i) || bad(i), role = (i) => i === sh.root || sh.stack.some((e) => e.root === i);
for (const o of patch.ops) {
const n = o.id ? N.get(o.id) : null, op = o.op;
if (op > 7 && !n) bad(op);
switch (op) {
case 1: if (n || (!patch.reset && committed.nodes.has(o.id))) bad(1); N.set(o.id, { id: o.id, kind: o.kind, parent: 0, children: [], p: {}, s: {}, b: {}, f: null, lw: null }); cr.add(o.id); break;
case 2: if (o.id && (get(o.id).parent || role(o.id))) bad(2); sh.root = o.id; st.add(0); continue;
case 3: for (const e of o.entries) if (get(e.root).parent || e.root === sh.root) bad(3); sh.stack = o.entries; st.add(0); continue;
case 4: case 6: case 7: {
const p = get(o.parent), c = get(o.child), i = p.children.indexOf(o.child);
if (op === 7) {
if (c.parent || role(o.child)) bad(7);
for (let a = p, d = 0; a; a = N.get(a.parent), d++) if (a.id === o.child || d > 256) bad(7);
} else {
if (c.parent !== o.parent || i < 0) bad(op);
p.children.splice(i, 1); c.parent = 0;
}
if (op !== 4) { if (o.index > p.children.length) bad(op); p.children.splice(o.index, 0, o.child); c.parent = o.parent; }
st.add(o.parent); continue;
}
case 5: if (!n || n.children.length || n.parent || role(o.id)) bad(5); N.delete(o.id); td.delete(o.id); cr.delete(o.id); continue;
case 8: n.p[o.prop] = o.val; break;
case 9: if (o.prop >= 108 && (n.kind !== 12 || (o.prop === 108 ? !isKindId(o.str) || (n.s[108] ?? o.str) !== o.str
: utf8Len(o.str) > 8192 || o.str.includes("\0")))) bad(9);
n.s[o.prop] = o.str; break;
case 10: if (o.prop === 108 || (n.kind === 6 && (o.prop === 100 || o.prop === 13))) bad(10); delete n[o.prop >= 100 ? "s" : "p"][o.prop]; break;
case 11: if (o.ev === 18 && n.kind !== 12) bad(11); if (o.handler) n.b[o.ev] = o.handler; else delete n.b[o.ev]; break;
case 12: n.f = [o.x, o.y, o.w, o.h]; break;
case 13: if (n.kind !== 9 || (n.lw && n.lw.list !== o.list) || [...N.values()].some((m) => m !== n && m.lw?.list === o.list)) bad(13); n.lw = o; break;
case 14: case 15: if (op === 15 ? !patch.reset || n.kind !== 8 : n.kind !== 8 && n.kind !== 9) bad(op); sc.push(o);
}
td.add(o.id);
}
const seen = new Set(), walk = (id, d, lz) => {
const m = N.get(id); if (!m || seen.has(id) || d > 256 || (m.kind === 12 && (m.children.length || lz))) bad(0);
seen.add(id); m.children.forEach((c) => walk(c, d + 1, lz || m.kind === 9));
};
[sh.root, ...sh.stack.map((e) => e.root)].forEach((r) => r && walk(r, 1));
for (const m of N.values()) if (m.kind === 12 && !m.s[108]) bad(108);
return { patch, sh, td, cr, st, sc, nextLedger: patch.reset ? EMPTY_LEDGER : ledgerRetain(ledger, (id, k) => !!N.get(id)?.b[k]) };
}
const sentinelPx = (q) => Math.min(q / 16, AM_WEB_MAX_SENTINEL_PX);
const fwdScroll = (l, m, p) => (p <= 0 || m <= 0 || l <= 0 ? 0 : l >= m ? p : clamp((l / m) * p, 0, p));
const invScroll = (p, m, mp, e) => (mp <= 0 || m <= 0 || p <= 0 ? 0 : p >= mp - e ? m : clamp(Math.round((p / mp) * m), 0, m));
function sheetGeometry(vp, d) { const large = Math.max(0, vp.hQ4 - vp.safeTopQ4 - AM.AM_SHEET_TOP_MARGIN_Q4) / 16; return { large, height: d ? Math.round(large / 2) : large }; }
class ModalHistory {
constructor(h, id, count, navPop) { Object.assign(this, { h, id, count, navPop, seq: 0, active: 0, cleanup: false }); }
st(amModal, amBase, markerSeq) { return { amModal, amBase, hostId: this.id, markerSeq }; }
mark(fn) { this.active = ++this.seq; this.h[fn](this.st(true, false, this.active), ""); }
push() {
const s = this.h.state;
if (!(s?.amBase && s.hostId === this.id)) this.h.replaceState({ ...s, ...this.st(false, true, 0) }, "");
this.mark("pushState");
}
back() { this.cleanup = true; this.h.back(); }
resume() {
const s = this.h.state; this.cleanup = false;
if (this.count()) s?.amModal === true ? this.mark("replaceState") : this.push();
else { this.active = 0; if (s?.amModal === true) this.h.replaceState({ ...s, ...this.st(false, true, 0) }, ""); }
}
changed(prev, next) {
if (this.cleanup) return;
if (!prev && next && !this.active) this.push();
else if (prev && !next && this.active) { this.active = 0; this.back(); }
}
pop(ev) {
const s = ev.state, n = this.count(), st = s?.amModal === true;
if (this.cleanup) { this.cleanup = false; if (st) n ? this.mark("replaceState") : this.back(); else if (n) this.push(); else this.active = 0; }
else if (!n) { if (st) this.back(); }
else if (this.active && !(st && s.hostId === this.id && s.markerSeq === this.active)) { this.active = 0; this.navPop(() => this.settle()); }
}
settle() { if (!this.cleanup && !this.active && this.count()) this.h.state?.amModal === true ? this.mark("replaceState") : this.push(); }
}
function springEasing(c) {
const z = c === 2 ? .86 : .62, w = 2 * Math.PI, d = w * Math.sqrt(1 - z * z), p = [];
for (let i = 0; i < 15; i++) { const t = i / 15; p.push(+(1 - Math.exp(-z * w * t) * (Math.cos(d * t) + (z * w / d) * Math.sin(d * t))).toFixed(4)); }
return `linear(${p.join(", ")}, 1)`;
}
const EASE = "cubic-bezier(0.42, 0, 0.58, 1)";
const color = (v) => `rgba(${v >>> 24}, ${(v >>> 16) & 255}, ${(v >>> 8) & 255}, ${(v & 255) / 255})`;
const visual = (p) => ({ transform: cssTransform(p[24] | 0, p[25] | 0, p[26] | 0, p[23] ?? 256), opacity: "" + (p[8] ?? 255) / 255, backgroundColor: p[1] ? color(p[1]) : "", color: color(p[2] ?? 255) });
const TX = ["", "fade", "slide", "sheet", "alert"];
const txOf = (e, sh) => { const m = sh.nodes.get(e.root)?.p[21]; return TX[m > 0 && m < 3 ? m : m === 0 ? 0 : e.pres > 1 ? e.pres + 1 : 0] || ""; };
const lKey = (e) => `${e.screen}:${e.root}:${e.pres}`;
const px = (v) => v / 16 + "px";
const TAGS = { 5: "button", 6: "input", 7: "img", 10: "input" };
class Reconciler {
constructor(o) {
Object.assign(this, o, { els: new Map(), committed: emptyShadow(), vp: { wQ4: 0, hQ4: 0, safeTopQ4: 0 }, layers: [], gen: 0 });
this.assetUrl ||= (id) => "./assets/" + id;
if (this.win?.getComputedStyle?.(o.mount)?.position === "static") o.mount.style.position = "relative";
(this.main = this.div(o.mount, { position: "absolute", inset: "0" })).className = "am-m";
}
div(p, s) { const d = this.doc.createElement("div"); Object.assign(d.style, s); p.appendChild(d); return d; }
red() { return !!this.win?.matchMedia?.("(prefers-reduced-motion: reduce)")?.matches; }
publish({ patch, sh, td, cr, st, sc }) {
const prev = this.committed, count = prev.stack.length, old = patch.reset ? emptyShadow() : prev;
if (!patch.reset && st.has(0) && count > sh.stack.length) this.ghostPop(sh);
if (patch.reset) this.teardown();
for (const [id, r] of this.els) if (!sh.nodes.has(id)) this.drop(id, r);
for (const id of cr) this.create(sh.nodes.get(id));
for (const p of st) if (sh.nodes.has(p)) this.els.get(p).box.replaceChildren(...sh.nodes.get(p).children.map((c) => this.els.get(c).el));
for (const id of td) if (sh.nodes.has(id)) this.apply(sh.nodes.get(id), old.nodes.get(id), cr.has(id));
for (const o of sc) { const r = this.els.get(o.id); if (o.op === 15 || o.jump > r.list.jump) { r.list.jump = o.jump; this.setScroll(r, o.target); } }
if (st.has(0) || patch.reset) this.present(sh, patch.reset);
else this.layers.forEach((l, i) => this.sizeL(l, sh.stack[i], sh));
this.committed = sh; this.cb.modalChanged(count, sh.stack.length);
}
ghostPop(sh) {
const top = this.layers.at(-1), tx = top?.dataset?.amTx;
if (!top || !tx || !top.cloneNode || this.red() || sh.stack.some((e) => lKey(e) === top.amK)) return;
const g = top.cloneNode(true), rm = (x) => { x.removeAttribute?.("role"); x.removeAttribute?.("data-am-id"); for (const c of x.children || []) rm(c); };
rm(g); g.inert = true; g.style.zIndex = "1090"; g.className = "am-l am-out"; this.mount.appendChild(g);
const done = () => g.remove(); g.addEventListener?.("animationend", done, { once: true }); setTimeout(done, 380);
}
create(n) {
const k = n.kind, el = this.doc.createElement(TAGS[k] || "div"), r = { el, box: el };
Object.assign(el.style, { position: "absolute", boxSizing: "border-box", margin: "0", padding: "0" });
if (k === 10) el.type = "checkbox";
if (k === 5) el.type = "button";
if (k === 7) { el.draggable = false; el.alt = ""; }
if (k === 8 || k === 9) {
Object.assign(el.style, { overflowY: "auto", overscrollBehaviorY: "contain" });
r.box = this.div(el, { position: "relative", width: "100%" });
if (k === 9) {
el.setAttribute("role", "list"); (r.track = r.box).style.overflow = "hidden";
r.box = r.win = this.div(r.track, { position: "absolute", left: "0", top: "0", width: "100%" });
}
r.list = { gen: 0, seq: 0, jump: 0, exp: null, log: 0, t: 0 };
const ps = { passive: true };
el.addEventListener("scroll", () => this.onScroll(n.id, r), ps);
for (const t of ["pointerdown", "touchstart", "wheel", "keydown"]) el.addEventListener(t, () => { r.list.exp = null; }, ps);
}
el.dataset.amId = n.id; this.els.set(n.id, r);
}
apply(n, prev, fresh) {
const r = this.els.get(n.id), p = n.p, str = n.s, k = n.kind, text = str[100] ?? "", v = visual(p), el = this.mount.amHook?.(n, r) || r.el;
const fz = p[3] ?? 224, fw = p[4] ?? 400;
Object.assign(el.style, n.f ? { left: px(n.f[0]), top: px(n.f[1]), width: px(n.f[2]), height: px(n.f[3]) } : {}, {
backgroundColor: v.backgroundColor, opacity: v.opacity, color: v.color, font: fontCss(fz, fw),
borderRadius: px(p[5] | 0), border: p[6] ? `${px(p[6])} solid ${color(p[7] | 0)}` : "", zIndex: "" + (p[9] | 0),
textAlign: ["left", "center", "right"][p[15] | 0], transformOrigin: "50% 50%",
transform: p[23] === undefined && !p[24] && !p[25] && !p[26] ? "" : v.transform });
if (k !== 8 && k !== 9 && k !== 4) el.style.overflow = p[12] ? "hidden" : "visible";
if (TAGS[k]) el.disabled = p[11] === 0;
if (k === 10) el.checked = p[10] === 1;
for (const [a, i] of [["aria-label", 103], ["role", 104], ["data-testid", 105]])
if (k !== 9 || i !== 104) str[i] === undefined ? el.removeAttribute(a) : el.setAttribute(a, str[i]);
if (k === 4 && n.f) renderPlan(el, this.measurer.planFor(n.id, text, fz, fw, p[14] | 0, n.f[2]));
if (k === 5) el.textContent = text;
if (k === 6) { if (this.doc.activeElement !== el || (p[13] | 0) & 1) el.value = text; el.placeholder = str[101] ?? ""; }
if (k === 7) {
if (/^[\w.-]+(\/[\w.-]+)*$/.test(str[102] || "") && !str[102].includes("..")) { const u = this.assetUrl(str[102]); if (el.amSrc !== u) el.src = el.amSrc = u; }
el.style.objectFit = ["contain", "cover", "fill"][p[18] | 0] || "contain";
}
if (k === 8) r.box.style.height = px(p[17] | 0);
if (k === 9 && n.lw) this.listWindow(n.lw, r, fresh);
if (k === 12) this.native(n, prev, fresh, r);
if (this.gestures && (Object.keys(n.b).length || el.amG)) this.gestures.sync(el, n.id, n.b);
if (!fresh && prev) this.animate(r, p, visual(prev.p), v, prev.parent !== n.parent);
}
animate(r, p, a, b, mv) {
const d = p[27] | 0, c = p[28] | 0, el = r.el, tC = a.transform !== b.transform;
if (d && !mv && (!el.animate || (!tC && a.opacity === b.opacity && a.backgroundColor === b.backgroundColor && a.color === b.color))) return;
const cs = (r.anim?.playState === "running" || r.anim2?.playState === "running") && this.win.getComputedStyle?.(el);
const [t, o, bg, fg] = ["transform", "opacity", "backgroundColor", "color"].map((k) => (cs && cs[k]) || a[k]);
r.anim?.cancel(); r.anim2?.cancel(); r.anim = r.anim2 = null;
if (!d || mv) return;
const red = this.red();
if (tC && !red) r.anim = el.animate([{ transform: t }, { transform: b.transform }], { duration: d, easing: c > 1 ? springEasing(c) : c ? EASE : "linear" });
r.anim2 = el.animate([{ opacity: o, backgroundColor: bg, color: fg }, { opacity: b.opacity, backgroundColor: b.backgroundColor, color: b.color }],
{ duration: red ? Math.min(150, d) : d, easing: c ? EASE : "linear" });
}
native(n, prev, fresh, r) {
const cfg = n.s[109] ?? "", w = n.f ? n.f[2] / 16 : 0, h = n.f ? n.f[3] / 16 : 0;
if (fresh || !r.nat) {
const nat = (r.nat = { mount: ++this.gen, bind: ++this.gen, scope: new AbortController() }), f = this.registry?.view(n.s[108]), m = nat.mount;
if (f) try {
nat.inst = f.create(n.s[108], { signal: nat.scope.signal, emitEvent: (c, a1, a2, s, ev) => this.cb.native(n.id, nat, m, c, a1, a2, s, ev) });
const i = nat.inst; r.el.appendChild(i.el); i.updateConfig(cfg); i.setFrame(w, h);
} catch { this.kill(r, true); }
return;
}
const nat = r.nat, cfgC = (prev?.s[109] ?? "") !== cfg;
if ((prev?.b[18] | 0) !== (n.b[18] | 0)) nat.bind = ++this.gen;
const i = nat.inst; if (i) try { if (cfgC) i.updateConfig(cfg); if (cfgC || String(prev?.f) !== String(n.f)) i.setFrame(w, h); } catch { this.kill(r, true); }
}
kill(r, destroy) {
const nat = r.nat, i = nat.inst;
nat.mount = nat.bind = -1; nat.inst = null; nat.scope.abort();
if (destroy) try { i?.destroy(); } catch {}
r.el.replaceChildren();
}
drop(id, r) {
if (r.nat?.inst) this.kill(r, true);
else if (r.nat) { r.nat.mount = r.nat.bind = -1; r.nat.scope.abort(); }
r.el.remove(); this.measurer?.unpin(id); this.els.delete(id);
}
teardown() {
for (const [id, r] of [...this.els]) this.drop(id, r);
for (const l of [...(this.mount.children || [])]) if (l !== this.main) l.remove();
this.layers = []; this.main.replaceChildren(); this.main.className = "am-m"; this.committed = emptyShadow();
}
sizeL(l, e, sh) {
const n = sh.nodes.get(e.root), s = e.pres === 2, kb = this.vp.kb | 0;
l.style.bottom = kb ? kb + "px" : "0";
if (s) l.style.height = sheetGeometry(this.vp, n.p[29] | 0).height + "px";
if (l.firstChild) l.firstChild.style.height = s && n?.f ? px(n.f[1] + n.f[3]) : "100%";
}
present(sh, reset) {
const m = this.els.get(sh.root)?.el, prev = new Map(this.layers.map((l) => [l.amK, l])), red = this.red();
if (m ? this.main.firstChild !== m : this.main.firstChild) this.main.replaceChildren(...(m ? [m] : []));
const next = sh.stack.map((e, i) => {
const k = lKey(e), tx = txOf(e, sh);
let l = prev.get(k);
if (l) prev.delete(k);
else {
l = this.div(this.mount, { position: "absolute", left: "0", right: "0",
overflowY: "auto", overscrollBehaviorY: "contain", ...(e.pres === 2 ? {} : { top: "0" }) });
l.amK = k; l.setAttribute("role", "dialog");
l.addEventListener("keydown", (ev) => ev.key === "Escape" && this.cb.navPop(() => {}));
this.div(l, { position: "relative", width: "100%" }).appendChild(this.els.get(e.root).el);
const a = !reset && tx && !red;
l.className = a ? "am-l am-in" : "am-l";
if (a) l.addEventListener?.("animationend", () => { if (l.className === "am-l am-in") l.className = "am-l"; }, { once: true });
}
l.style.zIndex = String(1000 + i); l.setAttribute("aria-label", e.title);
if (tx) l.dataset.amTx = tx; else delete l.dataset.amTx;
this.sizeL(l, e, sh); return l;
});
for (const l of prev.values()) l.remove();
const t = next.at(-1)?.dataset?.amTx || "";
this.main.className = next.length && t ? "am-m am-u-" + t : "am-m";
next.forEach((l, i) => { if (l.className !== "am-l am-in") l.className = i < next.length - 1 && t ? "am-l am-u-" + t : "am-l"; });
this.layers = next;
}
metrics(r) {
const c = r.lw?.contentH || 0, el = r.el;
return { scaled: c / 16 > AM_WEB_MAX_SENTINEL_PX, maxPhys: Math.max(0, el.scrollHeight - el.clientHeight),
maxLog: Math.max(0, c - el.clientHeight * 16), eps: Math.max(1, 1 / (this.win.devicePixelRatio || 1)) };
}
toLog(r, phys) { const m = this.metrics(r); return m.scaled ? invScroll(phys, m.maxLog, m.maxPhys, m.eps) : Math.round(phys * 16); }
setScroll(r, log) {
const m = this.metrics(r);
r.el.scrollTop = m.scaled ? fwdScroll(log, m.maxLog, m.maxPhys) : clamp(log, 0, r.lw ? m.maxLog : Infinity) / 16;
r.list.exp = { gen: r.list.gen, top: r.el.scrollTop, until: this.cb.now() + 100 };
this.place(r);
}
place(r) { if (r.lw) { const top = r.el.scrollTop; r.win.style.transform = `translate3d(0, ${top - (this.toLog(r, top) - r.lw.origin) / 16}px, 0)`; } }
listWindow(lw, r, fresh) {
if (r.list.gen !== lw.scrollGen) r.list.seq = 0;
r.lw = lw; r.list.gen = lw.scrollGen; r.track.style.height = sentinelPx(lw.contentH) + "px";
if (fresh) { r.list.jump = lw.jump; this.setScroll(r, lw.restore); } else this.place(r);
}
onScroll(id, r) {
const L = r.list, top = r.el.scrollTop, t = this.cb.now(), e = L.exp;
this.place(r); L.exp = null;
if (e && Math.abs(top - e.top) <= 1 && t <= e.until && L.gen === e.gen) return;
const log = this.toLog(r, top), vel = L.t ? Math.round(((log - L.log) * 1000) / Math.max(1, t - L.t)) : 0;
Object.assign(L, { log, t, seq: L.seq + 1 });
this.cb.emitContinuous({ kind: 6, target: id, handler: this.cb.bound(id, 6), arg0: log, arg1: r.el.clientHeight * 16,
arg2: vel | 0, arg3: this.cb.epoch(), arg4: r.lw ? L.gen : 0, aux: L.seq });
}
}
return{AM_WEB_MAX_SENTINEL_PX,AbortBreaker,emptyShadow,prepare,sentinelPx,fwdScroll,invScroll,sheetGeometry,ModalHistory,springEasing,Reconciler};
})();
const __m_host=(()=>{
const { AM, AmInvalid, decodeAmbp, decodeAmef, encodeEvBatch, trsInvert, utf8Len }=__m_codec;
const { TextMeasurer, watchMeasureEnv }=__m_measure;
const { AlienWebNativeRegistry, dispatchNative, installStandardServices }=__m_native;
const { AbortBreaker, ModalHistory, Reconciler, prepare }=__m_reconciler;
const { Coalescer, EMPTY_LEDGER, GestureController, buildCancelBatch, issuePermit, ledgerAdd, ledgerRemove }=__m_gestures;
const WASM_EXPORTS = Object.freeze(("init destroy turn_state instance_gen out_ptr buf_ptr buf_cap load_bytecode step "
+ "provide_measures commit abort emit_recovery_reset read_effects ack_effects committed_view_epoch committed_code_epoch "
+ "committed_frame_seq").split(" ").map((n) => "am_wasm_" + n));
const HALT = Symbol("halt");
class AlienWebHost {
constructor(o) {
const x = o.wasm.exports || o.wasm, win = o.win || globalThis, doc = o.doc || win.document, nav = o.navigator || win.navigator, now = o.now || (() => performance.now());
for (const n of WASM_EXPORTS) if (typeof x[n] !== "function") throw new TypeError("missing export " + n);
if (!(x.memory?.buffer instanceof ArrayBuffer)) throw new TypeError("missing memory");
Object.assign(this, { x, mem: x.memory, win, doc, nav, now, mount: o.mount, profile: o.profile ?? 2, policy: o.policy ?? 63, tier: o.tier ?? 1,
onFault: o.onFault, onCoreError: o.onCoreError, effects: o.effects || {}, state: "NEW", busy: false, hasTree: false,
queue: [], cancelQ: [], fifo: [], applied: [0, 0], envGen: 1, breaker: new AbortBreaker(now), ledger: EMPTY_LEDGER, preReset: EMPTY_LEDGER,
registry: o.registry || installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc }),
measurer: o.measurer || new TextMeasurer({ ctx: doc.createElement("canvas").getContext("2d") }) });
this.coal = new Coalescer((r) => { this.guard(() => this.turn(r, null)); this.drain(1); }, o.raf);
this.gestures = new GestureController(this, { now, timers: o.timers });
this.rec = new Reconciler({ doc, mount: o.mount, measurer: this.measurer, gestures: this.gestures, registry: this.registry, win, assetUrl: o.assetUrl, cb: this });
if (o.history) this.modal = new ModalHistory(o.history, o.hostId || Math.random().toString(36).slice(2), () => this.rec.committed.stack.length, (d) => this.navPop(d));
}
call(n, ...a) {
if (!this.x) throw HALT;
try { return (this.x[n] || this.x["am_wasm_" + n])(...a); } catch (e) { if (e === HALT) throw e; this.x = null; this.fault("trap: " + (e?.name || e), true); }
}
out() {
const v = new DataView(this.mem.buffer, this.outPtr, 32), u = (o) => v.getUint32(o, 1); return { status: v.getInt32(0, 1), flags: u(4), token: v.getBigUint64(8, 1), ptr: u(16), len: u(20), meta0: u(24) };
}
okOut(o, st = 0) { return o.status === st && o.ptr + o.len <= this.mem.buffer.byteLength; }
span(o, st = 0) { if (!this.okOut(o, st)) this.fault("out"); return new Uint8Array(this.mem.buffer).slice(o.ptr, o.ptr + o.len); }
write(k, b) {
const p = this.call("buf_ptr", k) >>> 0;
if (b.length > this.call("buf_cap", k) >>> 0 || p + b.length > this.mem.buffer.byteLength) return false;
new Uint8Array(this.mem.buffer).set(b, p); return true;
}
guard(fn) { try { return fn(); } catch (e) { if (e !== HALT) try { this.fault("host: " + e); } catch {} return -1; } }
start(bc) {
return this.guard(() => {
if (this.call("init", this.profile, this.policy, this.tier)) this.fault("init");
this.outPtr = this.call("out_ptr") >>> 0; this.instGen = this.call("instance_gen") >>> 0;
if (!this.write(0, bc) || this.call("load_bytecode", bc.length)) this.fault("load");
this.state = "READY";
this.stopEnv = watchMeasureEnv(() => { this.envGen++; this.measurer.clear(); this.viewport(); }, { win: this.win, doc: this.doc });
this.modal?.resume(); this.viewport(); return 0;
});
}
fault(reason, trapped) {
if (this.state[0] === "F" || this.state[0] === "D") throw HALT;
this.state = "FAULTED"; this.clear(trapped);
const n = this.doc.createElement("div");
n.setAttribute("role", "alert"); n.textContent = "This app stopped. Reload to retry.";
this.rec.main.replaceChildren(n); this.onFault?.(reason); throw HALT;
}
clear(t) {
const x = this.x; this.x = null;
this.preReset = this.ledger = EMPTY_LEDGER; this.cancelQ = []; this.queue = []; this.fifo = [];
this.ac?.abort(); this.coal.clear(); this.gestures.reset(1); this.stopEnv?.(); this.rec.teardown();
if (x && !t) try { x.am_wasm_destroy(); } catch {}
}
destroy() { if (this.state !== "DESTROYED") { this.state = "DESTROYED"; this.clear(); } }
epoch() { return this.applied[0]; }
node(id) { return this.rec.committed.nodes.get(id); }
bound(id, k) { return this.node(id)?.b[k] | 0; }
gesture(id, k, on) { this.ledger = (on ? ledgerAdd : ledgerRemove)(this.ledger, id, k); }
transform(id) { const p = this.node(id)?.p || {}; return [p[24] | 0, p[25] | 0, p[26] | 0, p[23] ?? 256]; }
local(id, cx, cy, T = this.transform(id)) {
const n = this.node(id), pr = this.rec.els.get(id)?.el.parentNode?.getBoundingClientRect?.();
if (!n?.f || !pr) return [0, 0];
const q = (v) => Math.max(AM.AM_Q4_COORD_MIN, Math.min(AM.AM_Q4_COORD_MAX, Math.round(v * 16)));
return trsInvert(n.f[2] / 16, n.f[3] / 16, ...T, cx - pr.left - n.f[0] / 16, cy - pr.top - n.f[1] / 16).map(q);
}
parentInv(id) {
let a = 0, s = 1;
for (let n = this.node(this.node(id)?.parent); n; n = this.node(n.parent)) { a += (n.p[26] | 0) * Math.PI / 2880; s *= (n.p[23] ?? 256) / 256; }
const c = Math.cos(a) / s, sn = Math.sin(a) / s;
return (dx, dy) => [Math.round(dx * c + dy * sn), Math.round(dy * c - dx * sn)];
}
ready() { return this.state === "READY"; }
emitContinuous(r) { if (this.ready()) this.coal.push(r); }
emitDirect(r, ev) {
if (!this.ready()) return;
if (this.busy) return this.enqueue(r);
const p = issuePermit(ev, this.nav);
try { this.coal.flush(); this.drain(1); if (!this.busy && this.live(r)) this.guard(() => this.turn([r], p)); } finally { p?.revoke(); }
this.drain();
}
enqueue(r) { this.queue.push(r); if (!this.sched) { this.sched = 1; queueMicrotask(() => { this.sched = 0; this.drain(); }); } }
drain(c) {
while (this.ready() && !this.busy && (this.cancelQ.length || (!c && this.queue.length))) {
const b = this.cancelQ.length ? this.cancelQ.splice(0) : this.queue.splice(0, 64);
this.guard(() => this.turn(b, null)); for (const r of b) r.done?.();
}
}
live(r) {
if ([1, 7, 8, 9].includes(r.kind)) return true;
if (r.arg3 !== this.epoch() || !this.node(r.target)) return false;
const n = r.nat, h = this.bound(r.target, r.kind);
return n ? n.mount === r.snap[0] && n.bind === r.snap[1] && h && r.handler === h : r.handler === h && (h || r.kind === 6);
}
viewport() {
if (!this.ready()) return;
const w = this.win, v = w.visualViewport, m = this.mount, r = m?.getBoundingClientRect?.(), mh = m?.clientHeight || 0;
const kb = mh && v?.height && (v.scale || 1) <= 1.01 && r ? Math.max(0, r.top + mh - ((v.offsetTop || 0) + v.height)) : 0;
const vp = this.rec.vp = { wQ4: Math.round((m?.clientWidth || v?.width || w.innerWidth || 0) * 16), hQ4: Math.round((mh ? Math.max(0, mh - kb) : v?.height || w.innerHeight || 0) * 16), safeTopQ4: 0, safeBotQ4: 0, kb };
this.enqueue({ kind: 1, arg0: Math.max(16, Math.min(128, Math.round((w.devicePixelRatio || 1) * 16))), arg1: vp.wQ4, arg2: vp.hQ4, aux: this.envGen });
}
navPop(done) { this.enqueue({ kind: 7, arg1: Math.max(0, this.rec.committed.stack.length - 1), arg3: this.epoch(), done }); }
modalChanged(a, b) { this.modal?.changed(a, b); }
native(id, nat, m, code, a1, a2, s, ev) {
const str = String(s ?? "");
if (nat.mount !== m || !this.ready() || !(code === (code | 0)) || utf8Len(str) > 4096 || str.includes("\0")) return false;
const r = { kind: 18, target: id, handler: this.bound(id, 18), arg0: code, arg1: a1 >>> 0, arg2: a2 | 0, arg3: this.epoch(), str, nat, snap: [nat.mount, nat.bind] };
ev ? this.emitDirect(r, ev) : this.enqueue(r); return true;
}
turn(recs, permit) {
recs = recs.filter((r) => this.live(r));
if (!recs.length || !this.ready()) return 0;
this.busy = true;
try {
const amev = encodeEvBatch(0, ...this.applied, recs);
if (!this.write(1, amev)) return -1;
const rc = this.pump(this.call("step", amev.length));
if (rc === 2) this.transact(permit); else if (rc < 0) this.onCoreError?.(rc);
return rc;
} finally { this.busy = false; }
}
pump(rc) {
while (rc === 1) {
const o = this.out();
if (o.flags !== 2) this.fault("m");
if (o.meta0 !== this.envGen) { this.call("abort", o.token, 1); this.viewport(); return 0; }
const m = this.measurer.measureAmmq(this.span(o, 1), this.envGen);
if (!this.write(2, m)) this.fault("ammr");
rc = this.call("provide_measures", o.token, m.length);
if (rc < 0 && this.call("turn_state") === 3) { this.call("abort", o.token, 1); return rc; }
}
return rc;
}
transact(permit, rec) {
const o = this.out(), retry = () => (rec ? false : this.recover());
if (o.flags !== 1) this.fault("p");
let prep;
try { prep = prepare(decodeAmbp(this.span(o, 2), this.profile), this.rec.committed, this.ledger); } catch (e) {
if (!(e instanceof AmInvalid)) throw e;
this.call("abort", o.token, 1);
if (this.breaker.hit() || !this.hasTree) this.fault("val");
return retry();
}
if (this.call("commit", o.token)) { if (this.call("turn_state") !== 4) this.fault("cm"); this.call("abort", o.token, 2); return retry(); }
const pre = this.ledger, { reset, viewEpoch, frameSeq } = prep.patch;
this.hasTree = true; this.applied = [viewEpoch, frameSeq]; this.intake();
if (reset && !this.preReset.length) this.preReset = pre;
try { this.rec.publish(prep); } catch (e) {
if (e === HALT) throw e;
permit?.revoke(); if (!this.preReset.length) this.preReset = pre;
this.gestures.reset(); try { this.rec.teardown(); } catch { this.fault("td"); }
return retry();
}
this.ledger = prep.nextLedger;
if (reset) {
this.gestures.reset();
try { this.cancelQ = this.cancelQ.concat(buildCancelBatch(this.preReset, (i, k) => this.bound(i, k), viewEpoch)); this.preReset = EMPTY_LEDGER; } catch {}
}
this.dispatch(rec ? null : permit); return true;
}
recover() {
for (let i = 0; i < 2; i++) if (!this.hasTree || this.call("emit_recovery_reset") !== 2) this.fault("rec"); else if (this.transact(null, 1)) return true;
this.fault("rec2");
}
intake() {
let rc = this.call("read_effects"), o = this.out();
const empty = () => !rc && this.okOut(o) && !o.flags && !o.len;
if (empty()) return;
if (rc || o.flags !== 4 || !this.okOut(o)) this.fault("ef");
const key = `${this.instGen}:${o.meta0}:${this.call("committed_frame_seq")}`;
if (!this.fifo.some((e) => e.key === key)) this.fifo.push({ key, bytes: this.span(o) });
for (let i = 0; i < 3; i++) {
if (!this.call("ack_effects")) return;
rc = this.call("read_effects"); o = this.out();
if (empty()) return;
if (rc || !this.okOut(o)) break;
}
this.fifo = []; this.fault("ack");
}
dispatch(permit) {
const fifo = this.fifo; this.fifo = [];
for (const e of fifo) {
let a; try { a = decodeAmef(e.bytes); } catch { this.fault("amef"); }
for (const f of a.effects) {
let o = 0;
const done = (st, d = "") => !o++ && this.complete(f.id, a.codeEpoch, st, d);
f.kind === 6 ? dispatchNative(this.registry, f.payload, permit, this.nav).then((r) => done(r.status, r.detail)) : this.effects[f.kind]?.(f.payload, { id: f.id, codeEpoch: a.codeEpoch, complete: done, host: this });
}
}
}
complete(id, e, st, d) {
if (!this.ready() || e !== this.call("committed_code_epoch")) return;
let s = String(d);
if (utf8Len(s) > 4096) { s = ""; st = AM.AM_ERR_PAYLOAD_TOO_LARGE; }
this.enqueue({ kind: 9, arg1: id, arg2: st, arg3: e, str: s });
}
}
const meta = (n) => globalThis.document?.querySelector?.(`meta[name="${n}"]`)?.content;
async function boot() {
const doc = document, win = window, sw = navigator.serviceWorker, id = (s) => doc.getElementById(s),
ab = (n) => fetch(meta(n)).then((r) => r.arrayBuffer());
doc.documentElement.style.overscrollBehaviorY = doc.body.style.overscrollBehaviorY = "contain";
const [mod, bc] = await Promise.all([ab("alien-wasm").then((b) => WebAssembly.instantiate(b, {})), ab("alien-ambc")]);
const host = new AlienWebHost({ wasm: mod.instance, mount: id("app"), history: win.history, tier: 2, assetUrl: (k) => meta("alien-assets") + k });
const o = { signal: (host.ac = new AbortController()).signal };
for (const [e, f] of [["resize", () => host.viewport()], ["popstate", (v) => host.modal.pop(v)], ["pageshow", (v) => v.persisted && host.modal.resume()]]) win.addEventListener(e, f, o);
host.start(new Uint8Array(bc));
if (id("aw-dev-cfg")) { if (/[?&]dev=1(&|$)/.test(location.search)) (await import("./am_web_dev_client.mjs")).connectDevClient({ host, win, bc }); }
else if (sw) {
const reg = await sw.register("./sw.js", { scope: "./" });
sw.ready.then((r) => r.active.postMessage({ type: "ALIEN_PIN_GEN", gen: meta("alien-gen") }));
const bn = () => {
if (!reg.waiting || id("aw-update")) return;
const b = Object.assign(doc.createElement("button"), { id: "aw-update", textContent: "Update available. Reload", onclick: () => { sw.oncontrollerchange = () => location.reload(); reg.waiting.postMessage({ type: "ALIEN_ACTIVATE_UPDATE" }); } });
Object.assign(b.style, { position: "fixed", bottom: "16px", left: "16px", zIndex: 9999 }); doc.body.appendChild(b);
};
bn(); reg.onupdatefound = () => reg.installing.addEventListener("statechange", bn);
}
return host;
}
if (meta("alien-wasm")) boot().catch((e) => console.error(e));
return{WASM_EXPORTS,AlienWebHost,boot};
})();
export const {AlienWebHost,boot}=__m_host;
export const {AlienWebNativeRegistry,installStandardServices,scanFlatJson}=__m_native;
export const {TextMeasurer}=__m_measure;
