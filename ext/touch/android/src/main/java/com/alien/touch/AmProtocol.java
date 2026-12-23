package com.alien.touch;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * Complete Phase 0 wire protocol constants, LazyList geometry math, and
 * unsigned-safe little-endian codecs mirroring ext/touch/core/am_protocol.h.
 */
public final class AmProtocol {
    private AmProtocol() {}

    /* ===================================================================== */
    /* Status and Error Codes                                                */
    /* ===================================================================== */

    public static final int AM_OK                     =  0;
    public static final int AM_STATUS_MEASURE_PENDING =  1;
    public static final int AM_STATUS_PATCH_PENDING   =  2;

    public static final int AM_ERR_INVALID            = -1;
    public static final int AM_ERR_OVERFLOW           = -2;
    public static final int AM_ERR_DIV_ZERO           = -3;
    public static final int AM_ERR_SHIFT              = -4;
    public static final int AM_ERR_FUEL               = -5;
    public static final int AM_ERR_STACK              = -6;
    public static final int AM_ERR_OOM                = -7;
    public static final int AM_ERR_FRAME_LIMIT        = -8;
    public static final int AM_ERR_STATE_TOO_LARGE    = -9;
    public static final int AM_ERR_SCHEMA_MISMATCH    = -10;
    public static final int AM_ERR_VIEWPORT_ROWS      = -11;
    public static final int AM_ERR_NO_ROW_RENDERER    = -12;
    public static final int AM_ERR_DUP_KEY            = -13;
    public static final int AM_ERR_MEASURE_LIMIT      = -14;
    public static final int AM_ERR_MEASURE_ENV        = -15;
    public static final int AM_ERR_PENDING            = -16;
    public static final int AM_ERR_EFFECTS_PENDING    = -17;
    public static final int AM_ERR_EPOCH_EXHAUSTED    = -18;
    public static final int AM_ERR_EFFECT_CAP         = -19;
    public static final int AM_ERR_WRONG_THREAD       = -20;
    public static final int AM_ERR_BUSY               = -21;
    public static final int AM_ERR_VERIFY             = -22;
    public static final int AM_ERR_CAP_DENIED         = -23;
    public static final int AM_ERR_UTF8               = -24;
    public static final int AM_ERR_POLICY_DENIED      = -25;
    public static final int AM_ERR_DISPATCH_FAILED    = -26;
    public static final int AM_ERR_PAYLOAD_TOO_LARGE  = -27;
    public static final int AM_ERR_AUTH               = -28;
    public static final int AM_ERR_RELOAD_SEQ         = -29;

    /* Host-side event rejection (matches iOS AM_IOS_ERR_STALE_EVENT) */
    public static final int AM_ERR_STALE_EVENT        = -102;

    /* Abort reasons */
    public static final int AM_ABORT_VALIDATION       = 1;
    public static final int AM_ABORT_HOST_RESET       = 2;

    /* ===================================================================== */
    /* Normative Limits                                                      */
    /* ===================================================================== */

    public static final int  AM_Q4_UNIT               = 16;
    public static final int  AM_Q4_COORD_MIN          = -536870912; /* -2^29 */
    public static final int  AM_Q4_COORD_MAX          =  536870911; /*  2^29 - 1 */
    public static final int  AM_MAX_CHILDREN          = 65536;
    public static final int  AM_MAX_TREE_DEPTH        = 256;
    public static final int  AM_MAX_PRESENT_DEPTH     = 8;
    public static final long AM_MAX_LAZY_TOTAL        = 16777216L;  /* 2^24 */
    public static final int  AM_LAZY_ITEM_H_MIN       = 16;
    public static final int  AM_LAZY_ITEM_H_MAX       = 65536;
    public static final int  AM_MAX_LAZY_ROWS         = 256;
    public static final int  AM_SCALE_Q4_MIN          = 16;
    public static final int  AM_SCALE_Q4_MAX          = 128;
    public static final long AM_PHYS_SCROLL_MAX_PX    = 4194304L;
    public static final long AM_WINDOW_SPAN_MAX_PX    = 2097152L;

    public static final int  AM_PATCH_BUF_BYTES       = 4 * 1024 * 1024;
    public static final int  AM_EFFECT_BUF_BYTES      = 256 * 1024;
    public static final int  AM_EVENT_BUF_MAX_BYTES   = 1024 * 1024;
    public static final int  AM_STR_MAX_BYTES         = 65535;
    public static final int  AM_MAX_PATCH_OPS         = 65536;
    public static final int  AM_MAX_EVENTS_PER_BATCH  = 1024;
    public static final int  AM_MAX_EFFECTS_LIVE      = 256;
    public static final int  AM_MAX_MEASURE_BATCH     = 512;
    public static final long AM_ROLLOVER_LIMIT        = 0xFFFFFF00L;

    /* ===================================================================== */
    /* Wire Magics (LE u32) and Header Sizes                                 */
    /* ===================================================================== */

    public static final int AM_MAGIC_AMBP             = 0x50424D41; /* "AMBP" */
    public static final int AM_MAGIC_AMEV             = 0x56454D41; /* "AMEV" */
    public static final int AM_MAGIC_AMEF             = 0x46454D41; /* "AMEF" */
    public static final int AM_MAGIC_AMMQ             = 0x514D4D41; /* "AMMQ" */
    public static final int AM_MAGIC_AMMR             = 0x524D4D41; /* "AMMR" */
    public static final int AM_MAGIC_AMST             = 0x54534D41; /* "AMST" */
    public static final int AM_MAGIC_AMBC             = 0x43424D41; /* "AMBC" */

    public static final int AM_PROTO_VERSION          = 1;
    public static final int AM_AMBP_HDR_SIZE          = 20;
    public static final int AM_AMEV_HDR_SIZE          = 20;
    public static final int AM_AMEV_REC_HDR_SIZE      = 44;
    public static final int AM_AMEF_HDR_SIZE          = 16;
    public static final int AM_AMMQ_HDR_SIZE          = 24;
    public static final int AM_AMMR_HDR_SIZE          = 24;

    /* AMBP flags */
    public static final int AMBP_FLAG_FULL_RESET      = 0x0001;

    /* AMEV flags */
    public static final int AM_EV_FLAG_REQUEST_RESET    = 0x0001;
    public static final int AM_EV_FLAG_QUARANTINE_ASYNC = 0x0002;

    /* ===================================================================== */
    /* View Kinds, Presentation Kinds, Opcodes, Props, Events, Effects       */
    /* ===================================================================== */

    public static final int VIEW_BOX                  = 0;
    public static final int VIEW_VSTACK               = 1;
    public static final int VIEW_HSTACK               = 2;
    public static final int VIEW_ZSTACK               = 3;
    public static final int VIEW_TEXT                 = 4;
    public static final int VIEW_BUTTON               = 5;
    public static final int VIEW_TEXT_FIELD           = 6;
    public static final int VIEW_IMAGE                = 7;
    public static final int VIEW_SCROLL_VIEW          = 8;
    public static final int VIEW_LAZY_LIST            = 9;
    public static final int VIEW_TOGGLE               = 10;
    public static final int VIEW_SPACER               = 11;
    public static final int VIEW_KIND_COUNT           = 12;

    public static final int PRES_NAV                  = 1;
    public static final int PRES_SHEET                = 2;
    public static final int PRES_ALERT                = 3;

    /* AMBP v1 opcodes */
    public static final int OP_CREATE                 = 0x01;
    public static final int OP_SET_ROOT               = 0x02;
    public static final int OP_PRESENT_STACK          = 0x03;
    public static final int OP_REMOVE_CHILD           = 0x04;
    public static final int OP_DESTROY                = 0x05;
    public static final int OP_MOVE_CHILD             = 0x06;
    public static final int OP_INSERT_CHILD           = 0x07;
    public static final int OP_SET_PROP_I32           = 0x08;
    public static final int OP_SET_PROP_STR           = 0x09;
    public static final int OP_UNSET_PROP             = 0x0A;
    public static final int OP_BIND_EVENT             = 0x0B;
    public static final int OP_SET_FRAME              = 0x0C;
    public static final int OP_LIST_WINDOW            = 0x0D;
    public static final int OP_SCROLL_TO              = 0x0E;
    public static final int OP_SCROLL_RESTORE         = 0x0F;

    /* Scalar i32 props (1..17) */
    public static final int PROP_BG_RGBA              = 1;
    public static final int PROP_FG_RGBA              = 2;
    public static final int PROP_FONT_SIZE_Q4         = 3;
    public static final int PROP_FONT_WEIGHT          = 4;
    public static final int PROP_RADIUS_Q4            = 5;
    public static final int PROP_BORDER_W_Q4          = 6;
    public static final int PROP_BORDER_RGBA          = 7;
    public static final int PROP_OPACITY_Q8           = 8;
    public static final int PROP_Z_INDEX              = 9;
    public static final int PROP_CHECKED              = 10;
    public static final int PROP_ENABLED              = 11;
    public static final int PROP_CLIP                 = 12;
    public static final int PROP_TEXT_REV             = 13;
    public static final int PROP_MAX_LINES            = 14;
    public static final int PROP_TEXT_ALIGN           = 15;
    public static final int PROP_FIELD_ID             = 16;
    public static final int PROP_SCROLL_CONTENT_H     = 17;

    /* UTF-8 string props (100..105) */
    public static final int PROP_TEXT                 = 100;
    public static final int PROP_PLACEHOLDER          = 101;
    public static final int PROP_ASSET_ID             = 102;
    public static final int PROP_A11Y_LABEL           = 103;
    public static final int PROP_A11Y_ROLE            = 104;
    public static final int PROP_TEST_ID              = 105;

    /* Event kinds (wire 1..9 + host convenience constants) */
    public static final int EV_VIEWPORT               = 1;
    public static final int EV_TAP                    = 2;
    public static final int EV_LONG_PRESS             = 3;
    public static final int EV_TEXT_CHANGE            = 4;
    public static final int EV_TOGGLE                 = 5;
    public static final int EV_SCROLL                 = 6;
    public static final int EV_NAV_POP                = 7;
    public static final int EV_DISMISS_MODAL          = 7; /* Wire alias of EV_NAV_POP */
    public static final int EV_TIMER                  = 8;
    public static final int EV_EFFECT_RESULT          = 9;
    public static final int EV_KIND_MAX               = 9;
    /** Host-only IME submit token (deprecated in place; reserved hole 10 on the wire). */
    public static final int EV_TEXT_SUBMIT            = 10;

    /* Wave 3 image fit, navigation transition, swipe direction, and accessibility trait constants */
    public static final int IMAGE_FIT_CONTAIN         = 0;
    public static final int IMAGE_FIT_COVER           = 1;
    public static final int IMAGE_FIT_STRETCH         = 2;

    public static final int NAV_TRANSITION_NONE       = 0;
    public static final int NAV_TRANSITION_FADE       = 1;
    public static final int NAV_TRANSITION_SLIDE      = 2;

    public static final int A11Y_TRAIT_HEADING        = 0x01;
    public static final int A11Y_TRAIT_SELECTED       = 0x02;
    public static final int A11Y_TRAIT_HIDDEN         = 0x04;

    public static final int SWIPE_DIR_LEFT            = 1;
    public static final int SWIPE_DIR_RIGHT           = 2;
    public static final int SWIPE_DIR_UP              = 3;
    public static final int SWIPE_DIR_DOWN            = 4;

    /* AMEF v1 effect kinds */
    public static final int EFF_TIMER                 = 1;
    public static final int EFF_LOG                   = 2;
    public static final int EFF_HAPTIC                = 3;
    public static final int EFF_HTTP                  = 4;
    public static final int EFF_STORAGE               = 5;

    /* Capability masks */
    public static final int CAP_NONE                  = 0x00000000;
    public static final int CAP_TIMER                 = 0x00000001;
    public static final int CAP_LOG                   = 0x00000002;
    public static final int CAP_HAPTIC                = 0x00000004;
    public static final int CAP_NET                   = 0x00000008;
    public static final int CAP_STORAGE               = 0x00000010;

    /* ===================================================================== */
    /* Wave 3 & Alien-UI v1 Extensions (Single Source of Truth)              */
    /* ===================================================================== */

    /* BEGIN GENERATED BY lib/touch/gen_proto_ids.aln */
    public static final int AM_ERR_CANCELLED = -30;
    public static final int AM_ERR_UNAVAILABLE = -31;
    public static final int PROFILE_LEGACY_V1 = 0;
    public static final int PROFILE_WAVE3_V1 = 1;
    public static final int PROFILE_UI_V1 = 2;
    public static final int PROFILE_MAX = 2;
    public static final int AM_SHEET_TOP_MARGIN_Q4 = 864;
    public static final int AM_NATIVE_KIND_MAX_BYTES = 64;
    public static final int AM_NATIVE_CONFIG_MAX_BYTES = 8192;
    public static final int AM_NATIVE_CONFIG_AGG_WIDGET = 8192;
    public static final int AM_NATIVE_CONFIG_AGG_LARGE = 65536;
    public static final int AM_NATIVE_EVENT_STR_MAX = 4096;
    public static final int AM_NATIVE_EFF_SVC_MAX = 64;
    public static final int AM_NATIVE_EFF_BODY_MAX = 8192;
    public static final int VIEW_NATIVE = 12;
    public static final int VIEW_KIND_COUNT_UI = 13;
    public static final int PROP_IMAGE_FIT = 18;
    public static final int PROP_IMAGE_ASPECT_Q4 = 19;
    public static final int PROP_REFRESHING = 20;
    public static final int PROP_NAV_TRANSITION = 21;
    public static final int PROP_A11Y_TRAITS = 22;
    public static final int PROP_SCALE_Q8 = 23;
    public static final int PROP_TRANSLATE_X_Q4 = 24;
    public static final int PROP_TRANSLATE_Y_Q4 = 25;
    public static final int PROP_ROTATE_Q4 = 26;
    public static final int PROP_ANIM_DURATION_MS = 27;
    public static final int PROP_ANIM_CURVE = 28;
    public static final int PROP_SHEET_DETENT = 29;
    public static final int PROP_INPUT_TYPE = 30;
    public static final int PROP_RETURN_KEY = 31;
    public static final int PROP_FOCUSED = 32;
    public static final int PROP_IMAGE_URI = 106;
    public static final int PROP_IMAGE_PLACEHOLDER = 107;
    public static final int PROP_NATIVE_KIND = 108;
    public static final int PROP_NATIVE_CONFIG = 109;
    public static final int ANIM_CURVE_LINEAR = 0;
    public static final int ANIM_CURVE_EASE_IN_OUT = 1;
    public static final int ANIM_CURVE_SPRING_SNAPPY = 2;
    public static final int ANIM_CURVE_SPRING_BOUNCY = 3;
    public static final int SHEET_DETENT_LARGE = 0;
    public static final int SHEET_DETENT_MEDIUM = 1;
    public static final int SHEET_DETENT_MEDIUM_AND_LARGE = 2;
    public static final int INPUT_TEXT = 0;
    public static final int INPUT_EMAIL = 1;
    public static final int INPUT_NUMBER = 2;
    public static final int INPUT_SEARCH = 3;
    public static final int INPUT_PASSWORD = 4;
    public static final int RETURN_DEFAULT = 0;
    public static final int RETURN_DONE = 1;
    public static final int RETURN_NEXT = 2;
    public static final int RETURN_SEARCH = 3;
    public static final int RETURN_SEND = 4;
    public static final int LIFECYCLE_FOREGROUND = 0;
    public static final int LIFECYCLE_BACKGROUND = 1;
    public static final int LIFECYCLE_MEMORY_WARN = 2;
    public static final int LIFECYCLE_THEME_LIGHT = 3;
    public static final int LIFECYCLE_THEME_DARK = 4;
    public static final int GEST_PHASE_BEGIN = 0;
    public static final int GEST_PHASE_CHANGE = 1;
    public static final int GEST_PHASE_END = 2;
    public static final int GEST_PHASE_CANCEL = 3;
    public static final int EV_SWIPE = 11;
    public static final int EV_REFRESH = 12;
    public static final int EV_INSETS = 13;
    public static final int EV_DEEP_LINK = 14;
    public static final int EV_KIND_MAX_WAVE3 = 14;
    public static final int EV_PINCH = 15;
    public static final int EV_PAN = 16;
    public static final int EV_DOUBLE_TAP = 17;
    public static final int EV_NATIVE_EVENT = 18;
    public static final int EV_KIND_MAX_UI = 18;
    public static final int EV_LIFECYCLE = 19;
    public static final int EFF_NATIVE = 6;
    public static final int CAP_NATIVE = 32;

    public static boolean isValidProfile(int profile) {
        return profile == PROFILE_LEGACY_V1 || profile == PROFILE_WAVE3_V1 || profile == PROFILE_UI_V1;
    }

    public static int profileViewCount(int profile) {
        if (profile == PROFILE_UI_V1) return VIEW_KIND_COUNT_UI;
        if (profile == PROFILE_LEGACY_V1 || profile == PROFILE_WAVE3_V1) return VIEW_KIND_COUNT;
        return 0;
    }

    public static boolean isProfileViewAdmitted(int profile, int kind) {
        return kind >= 0 && kind < profileViewCount(profile);
    }

    public static boolean isProfileI32Prop(int profile, int propId) {
        if (profile == PROFILE_LEGACY_V1) return propId >= PROP_BG_RGBA && propId <= PROP_SCROLL_CONTENT_H;
        if (profile == PROFILE_WAVE3_V1)  return propId >= PROP_BG_RGBA && propId <= PROP_A11Y_TRAITS;
        if (profile == PROFILE_UI_V1)     return propId >= PROP_BG_RGBA && propId <= PROP_FOCUSED;
        return false;
    }

    public static boolean isProfileStrProp(int profile, int propId) {
        if (profile == PROFILE_LEGACY_V1) return propId >= PROP_TEXT && propId <= PROP_TEST_ID;
        if (profile == PROFILE_WAVE3_V1)  return propId >= PROP_TEXT && propId <= PROP_IMAGE_PLACEHOLDER;
        if (profile == PROFILE_UI_V1)     return propId >= PROP_TEXT && propId <= PROP_NATIVE_CONFIG;
        return false;
    }

    public static boolean isProfileEventAdmitted(int profile, int evKind) {
        boolean legacy = evKind >= EV_VIEWPORT && evKind <= EV_EFFECT_RESULT;
        if (profile == PROFILE_LEGACY_V1) return legacy;
        if (profile == PROFILE_WAVE3_V1)  return legacy || (evKind >= EV_SWIPE && evKind <= EV_DEEP_LINK);
        if (profile == PROFILE_UI_V1)     return legacy || (evKind >= EV_SWIPE && evKind <= EV_LIFECYCLE);
        return false;
    }

    public static boolean isProfileEventBindable(int profile, int viewKind, int evKind) {
        if (!isProfileViewAdmitted(profile, viewKind)) return false;
        boolean base = evKind >= EV_TAP && evKind <= EV_SCROLL;
        boolean w3   = evKind == EV_SWIPE || evKind == EV_REFRESH;
        boolean uig  = evKind == EV_PINCH || evKind == EV_PAN || evKind == EV_DOUBLE_TAP;
        if (profile == PROFILE_LEGACY_V1) return base;
        if (profile == PROFILE_WAVE3_V1)  return base || w3;
        if (profile == PROFILE_UI_V1)     return base || w3 || uig || (evKind == EV_NATIVE_EVENT && viewKind == VIEW_NATIVE);
        return false;
    }

    public static boolean isProfileEffectAdmitted(int profile, int effKind) {
        if (profile == PROFILE_LEGACY_V1 || profile == PROFILE_WAVE3_V1) return effKind >= EFF_TIMER && effKind <= EFF_STORAGE;
        if (profile == PROFILE_UI_V1) return effKind >= EFF_TIMER && effKind <= EFF_NATIVE;
        return false;
    }

    public static int profileCapMask(int profile) {
        if (profile == PROFILE_LEGACY_V1 || profile == PROFILE_WAVE3_V1) return 0x1F;
        if (profile == PROFILE_UI_V1) return 0x3F;
        return 0;
    }
/* END GENERATED BY lib/touch/gen_proto_ids.aln */

    /* Classification, Validation, LazyList Geometry & Little-Endian Codecs */

    private static final String[] VIEW_KIND_NAMES = {
        "BOX", "VSTACK", "HSTACK", "ZSTACK", "TEXT", "BUTTON",
        "TEXT_FIELD", "IMAGE", "SCROLL_VIEW", "LAZY_LIST", "TOGGLE", "SPACER", "NATIVE"
    };

    public static boolean isValidViewKind(int kind) { return kind >= 0 && kind < VIEW_KIND_COUNT; }

    public static boolean isContainerKind(int kind) {
        return kind == VIEW_BOX || kind == VIEW_VSTACK || kind == VIEW_HSTACK
            || kind == VIEW_ZSTACK || kind == VIEW_SCROLL_VIEW || kind == VIEW_LAZY_LIST;
    }

    /** Strict ASCII identifier [a-z0-9._-]{1,maxLen} (C11 am_ascii_id_valid; am_and_s_ascii_id via mode 8). */
    public static boolean isValidAsciiId(String s, int maxLen) {
        if (s == null || maxLen <= 0 || s.length() > maxLen || s.isEmpty()) return false;
        for (int o = 0, n = s.length(); o < n; o += 2048) {
            int e = Math.min(n, o + 2048);
            if (AlienJniBridge.leafUri(o == 0 && e == n ? s : s.substring(o, e), 8) != 1L) return false;
        }
        return true;
    }

    public static boolean isI32Prop(int propId) { return propId >= PROP_BG_RGBA && propId <= PROP_SCROLL_CONTENT_H; }
    public static boolean isStrProp(int propId) { return propId >= PROP_TEXT && propId <= PROP_TEST_ID; }

    /** Wave 3 per-kind binding eligibility: restricts REFRESH to scroll containers and rejects LONG_PRESS/SWIPE on SPACER. */
    public static boolean isWave3EventBindable(int viewKind, int evKind) {
        if (!isProfileEventBindable(PROFILE_WAVE3_V1, viewKind, evKind)) return false;
        if (evKind == EV_REFRESH) return viewKind == VIEW_SCROLL_VIEW || viewKind == VIEW_LAZY_LIST;
        return !((evKind == EV_LONG_PRESS || evKind == EV_SWIPE) && viewKind == VIEW_SPACER);
    }

    /* Prop defaults/envelopes, saturating LazyList geometry, strict UTF-8, AMEV/AMEF codecs: am_android_leaf_s.aln. */
    public static int i32PropDefault(int propId) {
        return (int) AlienJniBridge.leaf(AlienJniBridge.LEAF_PROP_DEFAULT, propId, 0L);
    }

    public static boolean isValidI32PropValue(int propId, int val) {
        return AlienJniBridge.leaf(AlienJniBridge.LEAF_PROP_OK, propId, val) != 0L;
    }

    public static String viewKindName(int kind) {
        return (kind >= 0 && kind < VIEW_KIND_NAMES.length) ? VIEW_KIND_NAMES[kind] : ("UNKNOWN(" + kind + ")");
    }

    public static long clampLong(long v, long lo, long hi) { return v < lo ? lo : (v > hi ? hi : v); }

    /** Saturating signed 64-bit addition (mirrors C am_sat_add_i64). */
    public static long satAddLong(long a, long b) { return AlienJniBridge.leaf(AlienJniBridge.LEAF_SAT_ADD, a, b); }

    /** Saturating signed 64-bit subtraction (mirrors C am_sat_sub_i64). */
    public static long satSubLong(long a, long b) { return AlienJniBridge.leaf(AlienJniBridge.LEAF_SAT_SUB, a, b); }

    /** Max LazyList window span in Q4 at the live scale (0 for a non-positive scale). */
    public static long lazyMaxWindowSpanQ4(long displayScaleQ4) {
        return AlienJniBridge.leaf(AlienJniBridge.LEAF_LAZY_SPAN, displayScaleQ4, 0L);
    }

    public static long lazyPhysSurfaceQ4(long displayScaleQ4) { return 2L * lazyMaxWindowSpanQ4(displayScaleQ4); }

    public static int lazyMaxRows(long displayScaleQ4, int itemHQ4) {
        return (int) AlienJniBridge.leaf(AlienJniBridge.LEAF_LAZY_ROWS, displayScaleQ4, itemHQ4);
    }

    public static long lazyLogicalBaseQ4(long windowOriginYQ4, long windowSpanQ4,
                                         long contentHQ4, long displayScaleQ4) {
        return AlienJniBridge.leaf(AlienJniBridge.LEAF_LAZY_BASE, windowOriginYQ4, windowSpanQ4,
            contentHQ4, displayScaleQ4, 0L, 0L, 0L);
    }

    public static boolean lazyIsViewportCovered(long y, long contentHQ4, long listFrameHQ4,
                                                long logicalBaseYQ4, long sPhys,
                                                long windowOriginYQ4, long windowSpanQ4) {
        return AlienJniBridge.leaf(AlienJniBridge.LEAF_LAZY_COVERED, y, contentHQ4, listFrameHQ4,
            logicalBaseYQ4, sPhys, windowOriginYQ4, windowSpanQ4) != 0L;
    }

    public static int rdU8(byte[] b, int off)  { return b[off] & 0xFF; }
    public static int rdU16(byte[] b, int off) { return (b[off] & 0xFF) | ((b[off + 1] & 0xFF) << 8); }
    public static int rdI32(byte[] b, int off) {
        return (b[off] & 0xFF) | ((b[off + 1] & 0xFF) << 8)
            | ((b[off + 2] & 0xFF) << 16) | ((b[off + 3] & 0xFF) << 24);
    }
    public static long rdU32(byte[] b, int off) { return rdI32(b, off) & 0xFFFFFFFFL; }
    public static long rdI64(byte[] b, int off) { return rdU32(b, off) | (rdU32(b, off + 4) << 32); }

    public static void wrU16(byte[] b, int off, int v) {
        b[off] = (byte) (v & 0xFF);
        b[off + 1] = (byte) ((v >>> 8) & 0xFF);
    }
    public static void wrU32(byte[] b, int off, long v) {
        b[off] = (byte) (v & 0xFF);
        b[off + 1] = (byte) ((v >>> 8) & 0xFF);
        b[off + 2] = (byte) ((v >>> 16) & 0xFF);
        b[off + 3] = (byte) ((v >>> 24) & 0xFF);
    }
    public static void wrI32(byte[] b, int off, int v)  { wrU32(b, off, v & 0xFFFFFFFFL); }
    public static void wrI64(byte[] b, int off, long v) { wrU32(b, off, v & 0xFFFFFFFFL); wrU32(b, off + 4, (v >>> 32) & 0xFFFFFFFFL); }

    private static final byte[] EMPTY_BYTES = new byte[0];

    /** Strictly decode UTF-8 bytes (Alien-S RFC 3629 validator); throws IllegalArgumentException when malformed. */
    public static String decodeUtf8Strict(byte[] b, int off, int len) {
        if (b == null || off < 0 || len < 0 || off > b.length - len) {
            throw new IllegalArgumentException("Invalid UTF-8 slice");
        }
        if (len == 0) return "";
        if (AlienJniBridge.leafCall(AlienJniBridge.LEAF_UTF8, b, off, len, null, null, 0L, 0L, 0L, 0L, 0L, 0L)
                != 1L) {
            throw new IllegalArgumentException("Invalid UTF-8 sequence in wire payload");
        }
        return new String(b, off, len, StandardCharsets.UTF_8);
    }

    /* am_and_s_u16 counts UTF-16 units as StandardCharsets.UTF_8 encodes them; its state is bytes | PEND while a high
     * surrogate awaits its pair. Units stream through a per-thread 256-unit buffer (0 heap bytes once warm). */
    private static final long PEND = 1L << 62;
    private static final ThreadLocal<char[]> U16_BUF = ThreadLocal.withInitial(() -> new char[256]);

    /** Bounded UTF-8 byte-length check matching StandardCharsets.UTF_8 (0 heap allocs once warm). */
    public static boolean utf8Exceeds(CharSequence cs, int start, int end, int maxBytes) {
        if (maxBytes < 0) return true;
        if (cs == null || end <= start) return false;
        if (start >= 0 && end <= cs.length() && (long) end - (long) start > (long) maxBytes) return true;
        return utf8Over(countUtf8Seg(cs, start, end, 0L, maxBytes), maxBytes);
    }

    /** Zero-allocation bounded UTF-8 check for replacing dest[dstart..dend] with source[start..end]. */
    public static boolean utf8EditExceeds(CharSequence dest, int dstart, int dend,
                                          CharSequence source, int start, int end, int maxBytes) {
        if (maxBytes < 0) return true;
        int leftLen = Math.max(0, dstart), midLen = Math.max(0, end - start);
        int rightLen = (dest != null) ? Math.max(0, dest.length() - dend) : 0;
        if ((long) leftLen + (long) midLen + (long) rightLen > (long) maxBytes) return true;
        long st = countUtf8Seg(dest, 0, leftLen, 0L, maxBytes);
        st = countUtf8Seg(source, start, end, st, maxBytes);
        return utf8Over(countUtf8Seg(dest, dend, (dest != null) ? dest.length() : 0, st, maxBytes), maxBytes);
    }

    /** State st (a pending high surrogate is 1 byte) exceeds maxBytes; a failed leaf call (< 0) fails closed. */
    private static boolean utf8Over(long st, int maxBytes) { return st < 0L || (st & ~PEND) + (st >>> 62) > maxBytes; }

    private static long countUtf8Seg(CharSequence cs, int start, int end, long st, int maxBytes) {
        if (cs == null || start >= end || st < 0L || (st & ~PEND) > maxBytes) return st;
        char[] buf = U16_BUF.get();
        boolean custom = !(cs instanceof String);
        if (custom) U16_BUF.set(null);
        try {
            for (int i = start; i < end && st >= 0L && (st & ~PEND) <= maxBytes; ) {
                int avail = (i >= 0) ? cs.length() - i : 0;
                if (avail <= 0) cs.charAt(i);
                int k = (int) Math.min(buf.length, Math.min((long) end - (long) i, avail));
                for (int j = 0; j < k; j++) buf[j] = cs.charAt(i++);
                st = AlienJniBridge.leafCall(AlienJniBridge.LEAF_U16, buf, 0, k, null, null, st, maxBytes, 0L, 0L, 0L, 0L);
            }
            return st;
        } finally { if (custom) U16_BUF.set(buf); }
    }

    public static byte[] encodeUtf8(String s) {
        return (s == null || s.isEmpty()) ? EMPTY_BYTES : s.getBytes(StandardCharsets.UTF_8);
    }

    /* AMEV v1 Encoders & AMEF v1 Decoder (wire layout owned by am_and_s_amev / am_and_s_amef) */

    private static int amev(int mode, byte[] dst, byte[] str, long viewEpoch, long lastFrameSeq, int flags,
                            long f3, long f4, long f5, long f6, long f7, long f8, long f9, long f10,
                            long f11, long f12) {
        int r = AlienJniBridge.leafAmev(mode, dst, str, viewEpoch, lastFrameSeq, flags,
            f3, f4, f5, f6, f7, f8, f9, f10, f11, f12);
        if (r == -1) throw new IllegalArgumentException("AMEV string payload exceeds 65535 bytes");
        return r;
    }

    public static int encodeEmptyAmevInto(byte[] dst, long viewEpoch, long lastFrameSeq, int flags) {
        if (amev(0, dst, null, viewEpoch, lastFrameSeq, flags, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L, 0L) < 0) {
            throw new IllegalArgumentException("AMEV destination shorter than 20 bytes");
        }
        return AM_AMEV_HDR_SIZE;
    }

    public static byte[] encodeEmptyAmev(long viewEpoch, long lastFrameSeq, int flags) {
        byte[] buf = new byte[AM_AMEV_HDR_SIZE];
        encodeEmptyAmevInto(buf, viewEpoch, lastFrameSeq, flags);
        return buf;
    }

    public static int encodeSingleEventInto(byte[] dst,
                                            long viewEpoch, long lastFrameSeq, int flags,
                                            int kind, long targetNodeId, long handlerId,
                                            long timestampMs, long arg0,
                                            int arg1, int arg2, int arg3, int arg4,
                                            long auxSeq, byte[] strBytes) {
        return amev(1, dst, strBytes, viewEpoch, lastFrameSeq, flags, kind, targetNodeId, handlerId, timestampMs,
            arg0, arg1, arg2, arg3, arg4, auxSeq);
    }

    public static byte[] encodeSingleEvent(long viewEpoch, long lastFrameSeq, int flags,
                                           int kind, long targetNodeId, long handlerId,
                                           long timestampMs, long arg0,
                                           int arg1, int arg2, int arg3, int arg4,
                                           long auxSeq, String optUtf8Text) {
        /* O(1) pre-cap: a String of > 65,535 UTF-16 units always encodes to > 65,535 UTF-8 bytes. */
        byte[] strBytes = (optUtf8Text != null && optUtf8Text.length() > AM_STR_MAX_BYTES) ? null
            : encodeUtf8(optUtf8Text);
        if (strBytes == null || strBytes.length > AM_STR_MAX_BYTES) {
            throw new IllegalArgumentException("AMEV string payload exceeds 65535 bytes");
        }
        byte[] buf = new byte[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE + strBytes.length];
        encodeSingleEventInto(buf, viewEpoch, lastFrameSeq, flags, kind, targetNodeId,
            handlerId, timestampMs, arg0, arg1, arg2, arg3, arg4, auxSeq, strBytes);
        return buf;
    }

    public static int encodeViewportAndInsetsInto(byte[] dst,
                                                  long viewEpoch, long lastFrameSeq, int flags,
                                                  long timestampMs, int displayScaleQ4,
                                                  int wQ4, int hQ4,
                                                  int safeTopQ4, int safeBotQ4,
                                                  int safeLeftQ4, int safeRightQ4,
                                                  int keyboardBotQ4, long measureEnvGen) {
        return amev(2, dst, null, viewEpoch, lastFrameSeq, flags, timestampMs, displayScaleQ4, wQ4, hQ4,
            safeTopQ4, safeBotQ4, safeLeftQ4, safeRightQ4, keyboardBotQ4, measureEnvGen);
    }

    public static byte[] encodeViewportAndInsets(long viewEpoch, long lastFrameSeq, int flags,
                                                 long timestampMs, int displayScaleQ4,
                                                 int wQ4, int hQ4,
                                                 int safeTopQ4, int safeBotQ4,
                                                 int safeLeftQ4, int safeRightQ4,
                                                 int keyboardBotQ4, long measureEnvGen) {
        byte[] buf = new byte[AM_AMEV_HDR_SIZE + 2 * AM_AMEV_REC_HDR_SIZE];
        encodeViewportAndInsetsInto(buf, viewEpoch, lastFrameSeq, flags, timestampMs,
            displayScaleQ4, wQ4, hQ4, safeTopQ4, safeBotQ4, safeLeftQ4, safeRightQ4, keyboardBotQ4, measureEnvGen);
        return buf;
    }

    public static final class AmEffectRecord {
        public final long effectId;
        public final int kind;
        public final byte[] payload;
        public final String payloadUtf8;

        public AmEffectRecord(long effectId, int kind, byte[] payload, String payloadUtf8) {
            this.effectId = effectId;
            this.kind = kind;
            this.payload = payload;
            this.payloadUtf8 = payloadUtf8;
        }
    }

    public static final class AmEffectPacket {
        public final long codeEpoch;
        public final List<AmEffectRecord> effects;

        public AmEffectPacket(long codeEpoch, List<AmEffectRecord> effects) {
            this.codeEpoch = codeEpoch;
            this.effects = Collections.unmodifiableList(effects);
        }
    }

    public static AmEffectPacket decodeAmef(byte[] bytes) {
        return decodeAmef(bytes, (bytes != null) ? bytes.length : 0);
    }

    public static AmEffectPacket decodeAmef(byte[] bytes, int len) {
        if (bytes == null || len <= 0) return new AmEffectPacket(0L, Collections.<AmEffectRecord>emptyList());
        if (len > bytes.length || len < AM_AMEF_HDR_SIZE || len > AM_EFFECT_BUF_BYTES) {
            throw new IllegalArgumentException("Invalid AMEF length: " + len);
        }
        /* recs = [code_epoch, (effect_id, kind | off << 8 | len << 40)...]; every record is >= 8 bytes. */
        long[] recs = new long[1 + 2 * Math.min(AM_MAX_EFFECTS_LIVE, (len - AM_AMEF_HDR_SIZE) / 8)];
        int count = AlienJniBridge.leafCall(AlienJniBridge.LEAF_AMEF, bytes, len, recs, null, 0L, 0L, 0L, 0L);
        if (count < 0) throw new IllegalArgumentException("Malformed AMEF packet (reason " + (-count) + ")");
        List<AmEffectRecord> list = new ArrayList<AmEffectRecord>(count);
        for (int i = 0; i < count; i++) {
            long w = recs[2 + 2 * i];
            int off = (int) ((w >>> 8) & 0xFFFFFFFFL), plen = (int) (w >>> 40);
            list.add(new AmEffectRecord(recs[1 + 2 * i], (int) (w & 0xFF), Arrays.copyOfRange(bytes, off, off + plen),
                new String(bytes, off, plen, StandardCharsets.UTF_8)));
        }
        return new AmEffectPacket(recs[0], list);
    }

    /* Unboxed Primitive O(1) Hash Containers (Zero Long Boxing on Hot Path) */

    private static final long MAP_EMPTY_KEY   = Long.MIN_VALUE;
    private static final long MAP_DELETED_KEY = Long.MIN_VALUE + 1L;

    private static int mixHash64(long k) {
        long x = k * 0x9E3779B97F4A7C15L;
        return (int) (x ^ (x >>> 32));
    }

    private static int tableSizeFor(int expected) {
        int cap = 8, need = Math.max(8, (expected * 5) / 3 + 2);
        while (cap < need && cap < (1 << 30)) cap <<= 1;
        return cap;
    }

    /* Public superclass so cross-package reflection and method refs work on LongObjMap/LongLongMap/LongSet;
     * package-private constructor prevents external subclassing. */
    public abstract static class LongTable {
        long[] keys;
        int mask, size, used;

        LongTable(int expectedEntries) {
            int cap = tableSizeFor(expectedEntries);
            this.keys = new long[cap];
            java.util.Arrays.fill(this.keys, MAP_EMPTY_KEY);
            this.mask = cap - 1;
        }

        public final int size()                      { return size; }
        public final boolean isEmpty()               { return size == 0; }
        public final int capacity()                  { return keys.length; }
        public final long keyAt(int slot)            { return keys[slot]; }
        public final boolean isSlotOccupied(int s)   { long k = keys[s]; return k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY; }

        final int findSlot(long key) {
            long[] ks = keys;
            int m = mask, idx = mixHash64(key) & m;
            for (;;) {
                long k = ks[idx];
                if (k == key) return idx;
                if (k == MAP_EMPTY_KEY) return -1;
                idx = (idx + 1) & m;
            }
        }

        /* Returns >= 0 if key already exists at slot, or ~target (< 0) when newly inserted at target. */
        final int findOrInsertSlot(long key) {
            if ((used + 1) * 5 >= keys.length * 3) {
                rehash((size * 2 >= keys.length) ? (keys.length << 1) : keys.length);
            }
            long[] ks = keys;
            int m = mask, idx = mixHash64(key) & m, firstDeleted = -1;
            for (;;) {
                long k = ks[idx];
                if (k == key) return idx;
                if (k == MAP_EMPTY_KEY) {
                    int target = (firstDeleted >= 0) ? firstDeleted : idx;
                    if (firstDeleted < 0) used++;
                    ks[target] = key;
                    size++;
                    return ~target;
                }
                if (k == MAP_DELETED_KEY && firstDeleted < 0) firstDeleted = idx;
                idx = (idx + 1) & m;
            }
        }

        final int rehashProbe(long[] newKeys, int newMask, long k) {
            int idx = mixHash64(k) & newMask;
            while (newKeys[idx] != MAP_EMPTY_KEY) idx = (idx + 1) & newMask;
            newKeys[idx] = k;
            return idx;
        }

        abstract void rehash(int newCap);
    }

    /** Open-addressing primitive long -> V hash map (O(1) lookups, zero Long boxing). */
    public static final class LongObjMap<V> extends LongTable {
        private Object[] vals;

        public LongObjMap()                    { this(8); }
        public LongObjMap(int expectedEntries) { super(expectedEntries); this.vals = new Object[keys.length]; }

        @SuppressWarnings("unchecked") public V valueAt(int slot)  { return (V) vals[slot]; }
        public boolean containsKey(long key)                       { return findSlot(key) >= 0; }

        @SuppressWarnings("unchecked")
        public V get(long key) {
            int s = findSlot(key);
            return (s >= 0) ? (V) vals[s] : null;
        }

        @SuppressWarnings("unchecked")
        public V put(long key, V val) {
            int s = findOrInsertSlot(key);
            if (s >= 0) { V old = (V) vals[s]; vals[s] = val; return old; }
            vals[~s] = val;
            return null;
        }

        @SuppressWarnings("unchecked")
        public V remove(long key) {
            int s = findSlot(key);
            if (s < 0) return null;
            V old = (V) vals[s];
            keys[s] = MAP_DELETED_KEY;
            vals[s] = null;
            size--;
            return old;
        }

        public void clear() {
            if (used > 0) {
                java.util.Arrays.fill(keys, MAP_EMPTY_KEY);
                java.util.Arrays.fill(vals, null);
                size = 0; used = 0;
            }
        }

        @Override void rehash(int newCap) {
            long[] oldKeys = keys, newKeys = new long[newCap];
            Object[] oldVals = vals, newVals = new Object[newCap];
            java.util.Arrays.fill(newKeys, MAP_EMPTY_KEY);
            int newMask = newCap - 1, count = 0;
            for (int i = 0; i < oldKeys.length; i++) {
                long k = oldKeys[i];
                if (k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY) {
                    newVals[rehashProbe(newKeys, newMask, k)] = oldVals[i];
                    count++;
                }
            }
            keys = newKeys; vals = newVals; mask = newMask; size = count; used = count;
        }
    }

    /** Open-addressing primitive long -> long hash map (O(1) lookups, zero boxing). */
    public static final class LongLongMap extends LongTable {
        private long[] vals;

        public LongLongMap()                    { this(8); }
        public LongLongMap(int expectedEntries) { super(expectedEntries); this.vals = new long[keys.length]; }

        public long valueAt(int slot)                            { return vals[slot]; }
        public boolean containsKey(long key)                     { return findSlot(key) >= 0; }
        public long getOrDefault(long key, long defaultValue)    { int s = findSlot(key); return (s >= 0) ? vals[s] : defaultValue; }

        public void put(long key, long val) {
            int s = findOrInsertSlot(key);
            vals[(s >= 0) ? s : ~s] = val;
        }

        public boolean remove(long key) {
            int s = findSlot(key);
            if (s < 0) return false;
            keys[s] = MAP_DELETED_KEY;
            size--;
            return true;
        }

        public void clear() {
            if (used > 0) { java.util.Arrays.fill(keys, MAP_EMPTY_KEY); size = 0; used = 0; }
        }

        @Override void rehash(int newCap) {
            long[] oldKeys = keys, oldVals = vals, newKeys = new long[newCap], newVals = new long[newCap];
            java.util.Arrays.fill(newKeys, MAP_EMPTY_KEY);
            int newMask = newCap - 1, count = 0;
            for (int i = 0; i < oldKeys.length; i++) {
                long k = oldKeys[i];
                if (k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY) {
                    newVals[rehashProbe(newKeys, newMask, k)] = oldVals[i];
                    count++;
                }
            }
            keys = newKeys; vals = newVals; mask = newMask; size = count; used = count;
        }
    }

    /** Open-addressing primitive long hash set (O(1) lookups, zero boxing). */
    public static final class LongSet extends LongTable {
        public LongSet()                    { this(8); }
        public LongSet(int expectedEntries) { super(expectedEntries); }

        public boolean contains(long key) { return findSlot(key) >= 0; }
        public boolean add(long key)      { return findOrInsertSlot(key) < 0; }

        public boolean remove(long key) {
            int s = findSlot(key);
            if (s < 0) return false;
            keys[s] = MAP_DELETED_KEY;
            size--;
            return true;
        }

        public void clear() {
            if (used > 0) { java.util.Arrays.fill(keys, MAP_EMPTY_KEY); size = 0; used = 0; }
        }

        @Override void rehash(int newCap) {
            long[] oldKeys = keys, newKeys = new long[newCap];
            java.util.Arrays.fill(newKeys, MAP_EMPTY_KEY);
            int newMask = newCap - 1, count = 0;
            for (int i = 0; i < oldKeys.length; i++) {
                long k = oldKeys[i];
                if (k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY) {
                    rehashProbe(newKeys, newMask, k);
                    count++;
                }
            }
            keys = newKeys; mask = newMask; size = count; used = count;
        }
    }
}
