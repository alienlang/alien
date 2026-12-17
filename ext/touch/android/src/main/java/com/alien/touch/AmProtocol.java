package com.alien.touch;

import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CharsetDecoder;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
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

    /* ===================================================================== */
    /* Classification & Validation Helpers                                   */
    /* ===================================================================== */

    public static boolean isValidViewKind(int kind) {
        return kind >= 0 && kind < VIEW_KIND_COUNT;
    }

    public static boolean isContainerKind(int kind) {
        return kind == VIEW_BOX
            || kind == VIEW_VSTACK
            || kind == VIEW_HSTACK
            || kind == VIEW_ZSTACK
            || kind == VIEW_SCROLL_VIEW
            || kind == VIEW_LAZY_LIST;
    }

    /** Strict ASCII identifier validator ([a-z0-9._-]+, 1..maxLen) matching C11 am_ascii_id_valid. */
    public static boolean isValidAsciiId(String s, int maxLen) {
        if (s == null || maxLen <= 0) {
            return false;
        }
        int n = s.length();
        if (n == 0 || n > maxLen) {
            return false;
        }
        for (int i = 0; i < n; i++) {
            char c = s.charAt(i);
            boolean ok = (c >= 'a' && c <= 'z')
                || (c >= '0' && c <= '9')
                || c == '.' || c == '_' || c == '-';
            if (!ok) {
                return false;
            }
        }
        return true;
    }

    public static boolean isI32Prop(int propId) {
        return propId >= PROP_BG_RGBA && propId <= PROP_SCROLL_CONTENT_H;
    }

    public static boolean isStrProp(int propId) {
        return propId >= PROP_TEXT && propId <= PROP_TEST_ID;
    }

    /**
     * Exact Wave 3 per-kind binding eligibility (docs/TOUCH-WAVE3.md sections A.4 & A.5.2):
     * admits only {2,3,4,5,6,11,12}, restricts REFRESH(12) to SCROLL_VIEW/LAZY_LIST,
     * and rejects LONG_PRESS(3)/SWIPE(11) on SPACER.
     */
    public static boolean isWave3EventBindable(int viewKind, int evKind) {
        if (!isProfileEventBindable(PROFILE_WAVE3_V1, viewKind, evKind)) {
            return false;
        }
        if (evKind == EV_REFRESH) {
            return viewKind == VIEW_SCROLL_VIEW || viewKind == VIEW_LAZY_LIST;
        }
        if ((evKind == EV_LONG_PRESS || evKind == EV_SWIPE) && viewKind == VIEW_SPACER) {
            return false;
        }
        return true;
    }

    public static int i32PropDefault(int propId) {
        switch (propId) {
            case PROP_BG_RGBA:          return 0;
            case PROP_FG_RGBA:          return 0x000000FF;
            case PROP_FONT_SIZE_Q4:     return 224; /* 14 pt */
            case PROP_FONT_WEIGHT:      return 400;
            case PROP_RADIUS_Q4:        return 0;
            case PROP_BORDER_W_Q4:      return 0;
            case PROP_BORDER_RGBA:      return 0;
            case PROP_OPACITY_Q8:       return 255;
            case PROP_Z_INDEX:          return 0;
            case PROP_CHECKED:          return 0;
            case PROP_ENABLED:          return 1;
            case PROP_CLIP:             return 0;
            case PROP_TEXT_REV:         return 0;
            case PROP_MAX_LINES:        return 0;
            case PROP_TEXT_ALIGN:       return 0;
            case PROP_FIELD_ID:         return 0;
            case PROP_SCROLL_CONTENT_H: return 0;
            case PROP_SCALE_Q8:         return 256;
            default:                    return 0;
        }
    }

    public static boolean isValidI32PropValue(int propId, int val) {
        switch (propId) {
            case PROP_BG_RGBA:
            case PROP_FG_RGBA:
            case PROP_BORDER_RGBA:
            case PROP_TEXT_REV:
            case PROP_FIELD_ID:
            case PROP_Z_INDEX:
                return true;
            case PROP_FONT_SIZE_Q4:
                return val >= 16 && val <= 4096;
            case PROP_FONT_WEIGHT:
                return val >= 100 && val <= 900;
            case PROP_RADIUS_Q4:
            case PROP_BORDER_W_Q4:
                return val >= 0 && val <= AM_Q4_COORD_MAX;
            case PROP_OPACITY_Q8:
                return val >= 0 && val <= 255;
            case PROP_CHECKED:
            case PROP_ENABLED:
            case PROP_CLIP:
            case PROP_REFRESHING:
            case PROP_FOCUSED:
                return val == 0 || val == 1;
            case PROP_MAX_LINES:
                return val >= 0 && val <= 65535;
            case PROP_TEXT_ALIGN:
            case PROP_IMAGE_FIT:
            case PROP_NAV_TRANSITION:
            case PROP_SHEET_DETENT:
                return val >= 0 && val <= 2;
            case PROP_SCROLL_CONTENT_H:
                return val >= 0 && val <= AM_Q4_COORD_MAX;
            case PROP_IMAGE_ASPECT_Q4:
                return val >= 0 && val <= 256;
            case PROP_A11Y_TRAITS:
                return (val & ~0x07) == 0;
            case PROP_SCALE_Q8:
                return val >= 16 && val <= 4096;
            case PROP_TRANSLATE_X_Q4:
            case PROP_TRANSLATE_Y_Q4:
                return val >= AM_Q4_COORD_MIN && val <= AM_Q4_COORD_MAX;
            case PROP_ROTATE_Q4:
                return val >= -5760 && val <= 5760;
            case PROP_ANIM_DURATION_MS:
                return val >= 0 && val <= 10000;
            case PROP_ANIM_CURVE:
                return val >= 0 && val <= 3;
            case PROP_INPUT_TYPE:
            case PROP_RETURN_KEY:
                return val >= 0 && val <= 4;
            default:
                return false;
        }
    }

    public static String viewKindName(int kind) {
        switch (kind) {
            case VIEW_BOX:         return "BOX";
            case VIEW_VSTACK:      return "VSTACK";
            case VIEW_HSTACK:      return "HSTACK";
            case VIEW_ZSTACK:      return "ZSTACK";
            case VIEW_TEXT:        return "TEXT";
            case VIEW_BUTTON:      return "BUTTON";
            case VIEW_TEXT_FIELD:  return "TEXT_FIELD";
            case VIEW_IMAGE:       return "IMAGE";
            case VIEW_SCROLL_VIEW: return "SCROLL_VIEW";
            case VIEW_LAZY_LIST:   return "LAZY_LIST";
            case VIEW_TOGGLE:      return "TOGGLE";
            case VIEW_SPACER:      return "SPACER";
            case VIEW_NATIVE:      return "NATIVE";
            default:               return "UNKNOWN(" + kind + ")";
        }
    }

    /* ===================================================================== */
    /* Shared LazyList Scale, Surface & Coverage Math (am_protocol.h parity) */
    /* ===================================================================== */

    public static long clampLong(long v, long lo, long hi) {
        if (v < lo) return lo;
        if (v > hi) return hi;
        return v;
    }

    /** Saturating signed 64-bit addition (mirrors C am_sat_add_i64, R15 H-2). */
    public static long satAddLong(long a, long b) {
        long r = a + b;
        if (((a ^ r) & (b ^ r)) < 0L) {
            return (a >= 0L) ? Long.MAX_VALUE : Long.MIN_VALUE;
        }
        return r;
    }

    /** Saturating signed 64-bit subtraction (mirrors C am_sat_sub_i64, R15 H-2). */
    public static long satSubLong(long a, long b) {
        long r = a - b;
        if (((a ^ b) & (a ^ r)) < 0L) {
            return (a >= 0L) ? Long.MAX_VALUE : Long.MIN_VALUE;
        }
        return r;
    }

    public static long lazyMaxWindowSpanQ4(long displayScaleQ4) {
        return (AM_WINDOW_SPAN_MAX_PX * 256L) / displayScaleQ4;
    }

    public static long lazyPhysSurfaceQ4(long displayScaleQ4) {
        return 2L * lazyMaxWindowSpanQ4(displayScaleQ4);
    }

    public static int lazyMaxRows(long displayScaleQ4, int itemHQ4) {
        long span = lazyMaxWindowSpanQ4(displayScaleQ4);
        long bySpan = span / (long) itemHQ4;
        if (bySpan > AM_MAX_LAZY_ROWS) return AM_MAX_LAZY_ROWS;
        return (bySpan < 0L) ? 0 : (int) bySpan;
    }

    public static long lazyLogicalBaseQ4(long windowOriginYQ4, long windowSpanQ4,
                                         long contentHQ4, long displayScaleQ4) {
        long sPhys = lazyPhysSurfaceQ4(displayScaleQ4);
        if (contentHQ4 <= sPhys) {
            return 0L;
        }
        long maxBase = satSubLong(contentHQ4, sPhys);
        long ideal = satSubLong(windowOriginYQ4, satSubLong(sPhys, windowSpanQ4) / 2L);
        return clampLong(ideal, 0L, maxBase);
    }

    public static boolean lazyIsViewportCovered(long y, long contentHQ4, long listFrameHQ4,
                                                long logicalBaseYQ4, long sPhys,
                                                long windowOriginYQ4, long windowSpanQ4) {
        long maxScroll = satSubLong(contentHQ4, listFrameHQ4);
        if (maxScroll < 0L) maxScroll = 0L;
        if (y < 0L || y > maxScroll) {
            return false;
        }
        long yEnd = satAddLong(y, listFrameHQ4);
        long needStart = clampLong(y, 0L, contentHQ4);
        long needEnd = clampLong(yEnd, 0L, contentHQ4);
        if (needStart >= needEnd) {
            return true;
        }
        boolean surfaceOk = (contentHQ4 <= sPhys)
            || (y >= logicalBaseYQ4 && yEnd <= satAddLong(logicalBaseYQ4, sPhys));
        boolean windowOk = (needStart >= windowOriginYQ4
            && needEnd <= satAddLong(windowOriginYQ4, windowSpanQ4));
        return surfaceOk && windowOk;
    }

    /* ===================================================================== */
    /* Unsigned-Safe Little-Endian Readers & Writers                         */
    /* ===================================================================== */

    public static int rdU8(byte[] b, int off) {
        return b[off] & 0xFF;
    }

    public static int rdU16(byte[] b, int off) {
        return (b[off] & 0xFF) | ((b[off + 1] & 0xFF) << 8);
    }

    public static int rdI32(byte[] b, int off) {
        return (b[off] & 0xFF)
            | ((b[off + 1] & 0xFF) << 8)
            | ((b[off + 2] & 0xFF) << 16)
            | ((b[off + 3] & 0xFF) << 24);
    }

    public static long rdU32(byte[] b, int off) {
        return rdI32(b, off) & 0xFFFFFFFFL;
    }

    public static long rdI64(byte[] b, int off) {
        long lo = rdU32(b, off);
        long hi = rdU32(b, off + 4);
        return lo | (hi << 32);
    }

    public static void wrU16(byte[] b, int off, int v) {
        b[off]     = (byte) (v & 0xFF);
        b[off + 1] = (byte) ((v >>> 8) & 0xFF);
    }

    public static void wrU32(byte[] b, int off, long v) {
        b[off]     = (byte) (v & 0xFF);
        b[off + 1] = (byte) ((v >>> 8) & 0xFF);
        b[off + 2] = (byte) ((v >>> 16) & 0xFF);
        b[off + 3] = (byte) ((v >>> 24) & 0xFF);
    }

    public static void wrI32(byte[] b, int off, int v) {
        wrU32(b, off, v & 0xFFFFFFFFL);
    }

    public static void wrI64(byte[] b, int off, long v) {
        wrU32(b, off, v & 0xFFFFFFFFL);
        wrU32(b, off + 4, (v >>> 32) & 0xFFFFFFFFL);
    }

    private static final byte[] EMPTY_BYTES = new byte[0];

    private static final ThreadLocal<CharsetDecoder> STRICT_UTF8_DECODER =
        new ThreadLocal<CharsetDecoder>() {
            @Override
            protected CharsetDecoder initialValue() {
                return StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT);
            }
        };

    /** Strictly decode UTF-8 bytes, throwing IllegalArgumentException on malformed UTF-8. */
    public static String decodeUtf8Strict(byte[] b, int off, int len) {
        if (b == null || off < 0 || len < 0 || off > b.length - len) {
            throw new IllegalArgumentException("Invalid UTF-8 slice");
        }
        if (len == 0) {
            return "";
        }
        /* Fast path: every byte in [0x00, 0x7F] is valid 1-byte UTF-8 (including NUL). */
        int end = off + len;
        boolean ascii = true;
        for (int i = off; i < end; i++) {
            if (b[i] < 0) {
                ascii = false;
                break;
            }
        }
        if (ascii) {
            return new String(b, off, len, StandardCharsets.US_ASCII);
        }
        CharsetDecoder dec = STRICT_UTF8_DECODER.get();
        dec.reset();
        try {
            return dec.decode(ByteBuffer.wrap(b, off, len)).toString();
        } catch (CharacterCodingException e) {
            throw new IllegalArgumentException("Invalid UTF-8 sequence in wire payload", e);
        }
    }

    /** Zero-allocation bounded UTF-8 byte-length check matching StandardCharsets.UTF_8 exactly
     * (unpaired surrogates -> 1 byte '?', valid surrogate pairs -> 4 bytes).
     * Since every UTF-16 code unit encodes to >= 1 byte, length > maxBytes rejects in O(1). */
    public static boolean utf8Exceeds(CharSequence cs, int start, int end, int maxBytes) {
        if (maxBytes < 0) return true;
        if (cs == null || end <= start) return false;
        if (end - start > maxBytes) return true;
        long st = countUtf8Seg(cs, start, end, 0L, (long) maxBytes);
        long bytes = st & Long.MAX_VALUE;
        long pend = (st < 0L) ? 1L : 0L;
        return (bytes + pend) > (long) maxBytes;
    }

    /** Zero-allocation bounded UTF-8 check for replacing dest[dstart..dend] with source[start..end],
     * carrying pending high-surrogate state in bit 63 and unsigned 63-bit byte count in bits 0..62. */
    public static boolean utf8EditExceeds(CharSequence dest, int dstart, int dend,
                                          CharSequence source, int start, int end, int maxBytes) {
        if (maxBytes < 0) return true;
        int leftLen = Math.max(0, dstart);
        int midLen = Math.max(0, end - start);
        int rightLen = (dest != null) ? Math.max(0, dest.length() - dend) : 0;
        long lim = (long) maxBytes;
        if ((long) leftLen + (long) midLen + (long) rightLen > lim) return true;
        long st = countUtf8Seg(dest, 0, leftLen, 0L, lim);
        if ((st & Long.MAX_VALUE) > lim) return true;
        st = countUtf8Seg(source, start, end, st, lim);
        if ((st & Long.MAX_VALUE) > lim) return true;
        st = countUtf8Seg(dest, dend, (dest != null) ? dest.length() : 0, st, lim);
        long bytes = st & Long.MAX_VALUE;
        long pend = (st < 0L) ? 1L : 0L;
        return (bytes + pend) > lim;
    }

    private static long countUtf8Seg(CharSequence cs, int start, int end, long state, long maxBytes) {
        if (cs == null || end <= start) return state;
        long bytes = state & Long.MAX_VALUE;
        boolean pendHi = (state < 0L);
        for (int i = start; i < end; i++) {
            char c = cs.charAt(i);
            if (pendHi) {
                if (Character.isLowSurrogate(c)) {
                    bytes += 4L;
                    pendHi = false;
                    if (bytes > maxBytes) break;
                    continue;
                }
                bytes += 1L; /* previous high surrogate was unpaired -> '?' (1 byte) */
                pendHi = false;
                if (bytes > maxBytes) break;
            }
            if (c < 0x80) {
                bytes += 1L;
            } else if (c < 0x800) {
                bytes += 2L;
            } else if (Character.isHighSurrogate(c)) {
                pendHi = true;
            } else if (Character.isLowSurrogate(c)) {
                bytes += 1L; /* unpaired low surrogate -> '?' (1 byte) */
            } else {
                bytes += 3L;
            }
            if (bytes > maxBytes) break;
        }
        return (pendHi ? Long.MIN_VALUE : 0L) | (bytes & Long.MAX_VALUE);
    }

    public static byte[] encodeUtf8(String s) {
        return (s == null || s.isEmpty()) ? EMPTY_BYTES : s.getBytes(StandardCharsets.UTF_8);
    }

    /* ===================================================================== */
    /* AMEV v1 Encoders                                                      */
    /* ===================================================================== */

    /** Write a 0-record AMEV v1 header into dst[0..20) and return 20. */
    public static int encodeEmptyAmevInto(byte[] dst, long viewEpoch, long lastFrameSeq, int flags) {
        wrU32(dst, 0, AM_MAGIC_AMEV & 0xFFFFFFFFL);
        wrU16(dst, 4, AM_PROTO_VERSION);
        wrU16(dst, 6, flags);
        wrU32(dst, 8, viewEpoch);
        wrU32(dst, 12, lastFrameSeq);
        wrU32(dst, 16, 0L);
        return AM_AMEV_HDR_SIZE;
    }

    /** Encode an empty 0-record AMEV v1 packet (e.g. AM_EV_FLAG_REQUEST_RESET). */
    public static byte[] encodeEmptyAmev(long viewEpoch, long lastFrameSeq, int flags) {
        byte[] buf = new byte[AM_AMEV_HDR_SIZE];
        encodeEmptyAmevInto(buf, viewEpoch, lastFrameSeq, flags);
        return buf;
    }

    /**
     * Write a 1-record AMEV v1 packet into dst (if large enough) and return written length,
     * or return -requiredLength if dst is too small.
     */
    public static int encodeSingleEventInto(byte[] dst,
                                            long viewEpoch, long lastFrameSeq, int flags,
                                            int kind, long targetNodeId, long handlerId,
                                            long timestampMs, long arg0,
                                            int arg1, int arg2, int arg3, int arg4,
                                            long auxSeq, byte[] strBytes) {
        int strLen = (strBytes == null) ? 0 : strBytes.length;
        if (strLen > AM_STR_MAX_BYTES) {
            throw new IllegalArgumentException("AMEV string payload exceeds 65535 bytes");
        }
        int total = AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE + strLen;
        if (dst == null || dst.length < total) {
            return -total;
        }
        wrU32(dst, 0, AM_MAGIC_AMEV & 0xFFFFFFFFL);
        wrU16(dst, 4, AM_PROTO_VERSION);
        wrU16(dst, 6, flags);
        wrU32(dst, 8, viewEpoch);
        wrU32(dst, 12, lastFrameSeq);
        wrU32(dst, 16, 1L);

        int r = AM_AMEV_HDR_SIZE;
        dst[r]     = (byte) (kind & 0xFF);
        dst[r + 1] = 0;
        wrU16(dst, r + 2, strLen);
        wrU32(dst, r + 4, targetNodeId);
        wrU32(dst, r + 8, handlerId);
        wrU32(dst, r + 12, timestampMs);
        wrI64(dst, r + 16, arg0);
        wrI32(dst, r + 24, arg1);
        wrI32(dst, r + 28, arg2);
        wrI32(dst, r + 32, arg3);
        wrI32(dst, r + 36, arg4);
        wrU32(dst, r + 40, auxSeq);
        if (strLen > 0) {
            System.arraycopy(strBytes, 0, dst, r + AM_AMEV_REC_HDR_SIZE, strLen);
        }
        return total;
    }

    /** Encode a 1-record AMEV v1 packet with optional UTF-8 string payload. */
    public static byte[] encodeSingleEvent(long viewEpoch, long lastFrameSeq, int flags,
                                           int kind, long targetNodeId, long handlerId,
                                           long timestampMs, long arg0,
                                           int arg1, int arg2, int arg3, int arg4,
                                           long auxSeq, String optUtf8Text) {
        byte[] strBytes = encodeUtf8(optUtf8Text);
        if (strBytes.length > AM_STR_MAX_BYTES) {
            throw new IllegalArgumentException("AMEV string payload exceeds 65535 bytes");
        }
        byte[] buf = new byte[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE + strBytes.length];
        encodeSingleEventInto(buf, viewEpoch, lastFrameSeq, flags, kind, targetNodeId,
            handlerId, timestampMs, arg0, arg1, arg2, arg3, arg4, auxSeq, strBytes);
        return buf;
    }

    /**
     * Write a Wave 3 paired 2-record AMEV v1 environment batch (VIEWPORT=1 then INSETS=13)
     * into dst[0..108) with matching timestampMs and auxSeq=measureEnvGen. Returns 108, or -108
     * if dst is too small.
     */
    public static int encodeViewportAndInsetsInto(byte[] dst,
                                                  long viewEpoch, long lastFrameSeq, int flags,
                                                  long timestampMs, int displayScaleQ4,
                                                  int wQ4, int hQ4,
                                                  int safeTopQ4, int safeBotQ4,
                                                  int safeLeftQ4, int safeRightQ4,
                                                  int keyboardBotQ4, long measureEnvGen) {
        int total = AM_AMEV_HDR_SIZE + 2 * AM_AMEV_REC_HDR_SIZE;
        if (dst == null || dst.length < total) {
            return -total;
        }
        wrU32(dst, 0, AM_MAGIC_AMEV & 0xFFFFFFFFL);
        wrU16(dst, 4, AM_PROTO_VERSION);
        wrU16(dst, 6, flags);
        wrU32(dst, 8, viewEpoch);
        wrU32(dst, 12, lastFrameSeq);
        wrU32(dst, 16, 2L);

        int r0 = AM_AMEV_HDR_SIZE;
        dst[r0]     = (byte) EV_VIEWPORT;
        dst[r0 + 1] = 0;
        wrU16(dst, r0 + 2, 0);
        wrU32(dst, r0 + 4, 0L);
        wrU32(dst, r0 + 8, 0L);
        wrU32(dst, r0 + 12, timestampMs);
        wrI64(dst, r0 + 16, displayScaleQ4);
        wrI32(dst, r0 + 24, wQ4);
        wrI32(dst, r0 + 28, hQ4);
        wrI32(dst, r0 + 32, safeTopQ4);
        wrI32(dst, r0 + 36, safeBotQ4);
        wrU32(dst, r0 + 40, measureEnvGen);

        int r1 = r0 + AM_AMEV_REC_HDR_SIZE;
        dst[r1]     = (byte) EV_INSETS;
        dst[r1 + 1] = 0;
        wrU16(dst, r1 + 2, 0);
        wrU32(dst, r1 + 4, 0L);
        wrU32(dst, r1 + 8, 0L);
        wrU32(dst, r1 + 12, timestampMs);
        wrI64(dst, r1 + 16, 0L);
        wrI32(dst, r1 + 24, safeLeftQ4);
        wrI32(dst, r1 + 28, safeRightQ4);
        wrI32(dst, r1 + 32, keyboardBotQ4);
        wrI32(dst, r1 + 36, 0);
        wrU32(dst, r1 + 40, measureEnvGen);
        return total;
    }

    /** Encode a Wave 3 paired VIEWPORT(1) + INSETS(13) AMEV v1 packet (108 bytes). */
    public static byte[] encodeViewportAndInsets(long viewEpoch, long lastFrameSeq, int flags,
                                                 long timestampMs, int displayScaleQ4,
                                                 int wQ4, int hQ4,
                                                 int safeTopQ4, int safeBotQ4,
                                                 int safeLeftQ4, int safeRightQ4,
                                                 int keyboardBotQ4, long measureEnvGen) {
        byte[] buf = new byte[AM_AMEV_HDR_SIZE + 2 * AM_AMEV_REC_HDR_SIZE];
        encodeViewportAndInsetsInto(buf, viewEpoch, lastFrameSeq, flags, timestampMs,
            displayScaleQ4, wQ4, hQ4, safeTopQ4, safeBotQ4,
            safeLeftQ4, safeRightQ4, keyboardBotQ4, measureEnvGen);
        return buf;
    }

    /* ===================================================================== */
    /* AMEF v1 Decoder                                                       */
    /* ===================================================================== */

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

    /** Strictly decode an AMEF v1 effect packet. Returns empty packet for empty/null input. */
    public static AmEffectPacket decodeAmef(byte[] bytes) {
        return decodeAmef(bytes, (bytes != null) ? bytes.length : 0);
    }

    public static AmEffectPacket decodeAmef(byte[] bytes, int len) {
        if (bytes == null || len <= 0) {
            return new AmEffectPacket(0L, Collections.<AmEffectRecord>emptyList());
        }
        if (len > bytes.length || len < AM_AMEF_HDR_SIZE || len > AM_EFFECT_BUF_BYTES) {
            throw new IllegalArgumentException("Invalid AMEF length: " + len);
        }
        int magic = rdI32(bytes, 0);
        if (magic != AM_MAGIC_AMEF) {
            throw new IllegalArgumentException("Bad AMEF magic: 0x" + Integer.toHexString(magic));
        }
        int version = rdU16(bytes, 4);
        int flags = rdU16(bytes, 6);
        if (version != AM_PROTO_VERSION || flags != 0) {
            throw new IllegalArgumentException("Invalid AMEF version/flags");
        }
        long codeEpoch = rdU32(bytes, 8);
        long countLong = rdU32(bytes, 12);
        if (countLong > AM_MAX_EFFECTS_LIVE) {
            throw new IllegalArgumentException("AMEF effect count exceeds cap: " + countLong);
        }
        int count = (int) countLong;
        List<AmEffectRecord> list = new ArrayList<AmEffectRecord>(count);
        int pos = AM_AMEF_HDR_SIZE;
        for (int i = 0; i < count; i++) {
            if (pos > len - 8) {
                throw new IllegalArgumentException("Truncated AMEF record");
            }
            long effId = rdU32(bytes, pos);
            int kind = rdU8(bytes, pos + 4);
            int reserved = rdU8(bytes, pos + 5);
            int payloadLen = rdU16(bytes, pos + 6);
            pos += 8;
            if (reserved != 0 || pos > len - payloadLen) {
                throw new IllegalArgumentException("Malformed AMEF record header/payload");
            }
            byte[] payload = new byte[payloadLen];
            System.arraycopy(bytes, pos, payload, 0, payloadLen);
            String utf8 = decodeUtf8Strict(bytes, pos, payloadLen);
            pos += payloadLen;
            list.add(new AmEffectRecord(effId, kind, payload, utf8));
        }
        if (pos != len) {
            throw new IllegalArgumentException("Trailing bytes in AMEF packet");
        }
        return new AmEffectPacket(codeEpoch, list);
    }

    /* ===================================================================== */
    /* Unboxed Primitive O(1) Hash Containers (Zero Long Boxing on Hot Path) */
    /* ===================================================================== */

    private static final long MAP_EMPTY_KEY   = Long.MIN_VALUE;
    private static final long MAP_DELETED_KEY = Long.MIN_VALUE + 1L;

    private static int mixHash64(long k) {
        long x = k * 0x9E3779B97F4A7C15L;
        return (int) (x ^ (x >>> 32));
    }

    private static int tableSizeFor(int expected) {
        int cap = 8;
        int need = Math.max(8, (expected * 5) / 3 + 2);
        while (cap < need && cap < (1 << 30)) {
            cap <<= 1;
        }
        return cap;
    }

    /** Open-addressing primitive long -> V hash map (O(1) lookups, zero Long boxing). */
    public static final class LongObjMap<V> {
        private long[] keys;
        private Object[] vals;
        private int mask;
        private int size;
        private int used;

        public LongObjMap() {
            this(8);
        }

        public LongObjMap(int expectedEntries) {
            int cap = tableSizeFor(expectedEntries);
            this.keys = new long[cap];
            this.vals = new Object[cap];
            java.util.Arrays.fill(this.keys, MAP_EMPTY_KEY);
            this.mask = cap - 1;
        }

        public int size() {
            return size;
        }

        public boolean isEmpty() {
            return size == 0;
        }

        public int capacity() {
            return keys.length;
        }

        public boolean isSlotOccupied(int slot) {
            long k = keys[slot];
            return k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY;
        }

        public long keyAt(int slot) {
            return keys[slot];
        }

        @SuppressWarnings("unchecked")
        public V valueAt(int slot) {
            return (V) vals[slot];
        }

        @SuppressWarnings("unchecked")
        public V get(long key) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    return (V) vals[idx];
                }
                if (k == MAP_EMPTY_KEY) {
                    return null;
                }
                idx = (idx + 1) & m;
            }
        }

        public boolean containsKey(long key) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    return true;
                }
                if (k == MAP_EMPTY_KEY) {
                    return false;
                }
                idx = (idx + 1) & m;
            }
        }

        @SuppressWarnings("unchecked")
        public V put(long key, V val) {
            if ((used + 1) * 5 >= keys.length * 3) {
                rehash((size * 2 >= keys.length) ? (keys.length << 1) : keys.length);
            }
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            int firstDeleted = -1;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    V old = (V) vals[idx];
                    vals[idx] = val;
                    return old;
                }
                if (k == MAP_EMPTY_KEY) {
                    int target = (firstDeleted >= 0) ? firstDeleted : idx;
                    if (firstDeleted < 0) {
                        used++;
                    }
                    ks[target] = key;
                    vals[target] = val;
                    size++;
                    return null;
                }
                if (k == MAP_DELETED_KEY && firstDeleted < 0) {
                    firstDeleted = idx;
                }
                idx = (idx + 1) & m;
            }
        }

        @SuppressWarnings("unchecked")
        public V remove(long key) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    V old = (V) vals[idx];
                    ks[idx] = MAP_DELETED_KEY;
                    vals[idx] = null;
                    size--;
                    return old;
                }
                if (k == MAP_EMPTY_KEY) {
                    return null;
                }
                idx = (idx + 1) & m;
            }
        }

        public void clear() {
            if (used > 0) {
                java.util.Arrays.fill(keys, MAP_EMPTY_KEY);
                java.util.Arrays.fill(vals, null);
                size = 0;
                used = 0;
            }
        }

        private void rehash(int newCap) {
            long[] oldKeys = keys;
            Object[] oldVals = vals;
            long[] newKeys = new long[newCap];
            Object[] newVals = new Object[newCap];
            java.util.Arrays.fill(newKeys, MAP_EMPTY_KEY);
            int newMask = newCap - 1;
            int count = 0;
            for (int i = 0; i < oldKeys.length; i++) {
                long k = oldKeys[i];
                if (k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY) {
                    int idx = mixHash64(k) & newMask;
                    while (newKeys[idx] != MAP_EMPTY_KEY) {
                        idx = (idx + 1) & newMask;
                    }
                    newKeys[idx] = k;
                    newVals[idx] = oldVals[i];
                    count++;
                }
            }
            this.keys = newKeys;
            this.vals = newVals;
            this.mask = newMask;
            this.size = count;
            this.used = count;
        }
    }

    /** Open-addressing primitive long -> long hash map (O(1) lookups, zero boxing). */
    public static final class LongLongMap {
        private long[] keys;
        private long[] vals;
        private int mask;
        private int size;
        private int used;

        public LongLongMap() {
            this(8);
        }

        public LongLongMap(int expectedEntries) {
            int cap = tableSizeFor(expectedEntries);
            this.keys = new long[cap];
            this.vals = new long[cap];
            java.util.Arrays.fill(this.keys, MAP_EMPTY_KEY);
            this.mask = cap - 1;
        }

        public int size() {
            return size;
        }

        public boolean isEmpty() {
            return size == 0;
        }

        public int capacity() {
            return keys.length;
        }

        public boolean isSlotOccupied(int slot) {
            long k = keys[slot];
            return k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY;
        }

        public long keyAt(int slot) {
            return keys[slot];
        }

        public long valueAt(int slot) {
            return vals[slot];
        }

        public long getOrDefault(long key, long defaultValue) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    return vals[idx];
                }
                if (k == MAP_EMPTY_KEY) {
                    return defaultValue;
                }
                idx = (idx + 1) & m;
            }
        }

        public boolean containsKey(long key) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    return true;
                }
                if (k == MAP_EMPTY_KEY) {
                    return false;
                }
                idx = (idx + 1) & m;
            }
        }

        public void put(long key, long val) {
            if ((used + 1) * 5 >= keys.length * 3) {
                rehash((size * 2 >= keys.length) ? (keys.length << 1) : keys.length);
            }
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            int firstDeleted = -1;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    vals[idx] = val;
                    return;
                }
                if (k == MAP_EMPTY_KEY) {
                    int target = (firstDeleted >= 0) ? firstDeleted : idx;
                    if (firstDeleted < 0) {
                        used++;
                    }
                    ks[target] = key;
                    vals[target] = val;
                    size++;
                    return;
                }
                if (k == MAP_DELETED_KEY && firstDeleted < 0) {
                    firstDeleted = idx;
                }
                idx = (idx + 1) & m;
            }
        }

        public boolean remove(long key) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    ks[idx] = MAP_DELETED_KEY;
                    size--;
                    return true;
                }
                if (k == MAP_EMPTY_KEY) {
                    return false;
                }
                idx = (idx + 1) & m;
            }
        }

        public void clear() {
            if (used > 0) {
                java.util.Arrays.fill(keys, MAP_EMPTY_KEY);
                size = 0;
                used = 0;
            }
        }

        private void rehash(int newCap) {
            long[] oldKeys = keys;
            long[] oldVals = vals;
            long[] newKeys = new long[newCap];
            long[] newVals = new long[newCap];
            java.util.Arrays.fill(newKeys, MAP_EMPTY_KEY);
            int newMask = newCap - 1;
            int count = 0;
            for (int i = 0; i < oldKeys.length; i++) {
                long k = oldKeys[i];
                if (k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY) {
                    int idx = mixHash64(k) & newMask;
                    while (newKeys[idx] != MAP_EMPTY_KEY) {
                        idx = (idx + 1) & newMask;
                    }
                    newKeys[idx] = k;
                    newVals[idx] = oldVals[i];
                    count++;
                }
            }
            this.keys = newKeys;
            this.vals = newVals;
            this.mask = newMask;
            this.size = count;
            this.used = count;
        }
    }

    /** Open-addressing primitive long hash set (O(1) lookups, zero boxing). */
    public static final class LongSet {
        private long[] keys;
        private int mask;
        private int size;
        private int used;

        public LongSet() {
            this(8);
        }

        public LongSet(int expectedEntries) {
            int cap = tableSizeFor(expectedEntries);
            this.keys = new long[cap];
            java.util.Arrays.fill(this.keys, MAP_EMPTY_KEY);
            this.mask = cap - 1;
        }

        public int size() {
            return size;
        }

        public boolean isEmpty() {
            return size == 0;
        }

        public int capacity() {
            return keys.length;
        }

        public boolean isSlotOccupied(int slot) {
            long k = keys[slot];
            return k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY;
        }

        public long keyAt(int slot) {
            return keys[slot];
        }

        public boolean contains(long key) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    return true;
                }
                if (k == MAP_EMPTY_KEY) {
                    return false;
                }
                idx = (idx + 1) & m;
            }
        }

        public boolean add(long key) {
            if ((used + 1) * 5 >= keys.length * 3) {
                rehash((size * 2 >= keys.length) ? (keys.length << 1) : keys.length);
            }
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            int firstDeleted = -1;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    return false;
                }
                if (k == MAP_EMPTY_KEY) {
                    int target = (firstDeleted >= 0) ? firstDeleted : idx;
                    if (firstDeleted < 0) {
                        used++;
                    }
                    ks[target] = key;
                    size++;
                    return true;
                }
                if (k == MAP_DELETED_KEY && firstDeleted < 0) {
                    firstDeleted = idx;
                }
                idx = (idx + 1) & m;
            }
        }

        public boolean remove(long key) {
            long[] ks = keys;
            int m = mask;
            int idx = mixHash64(key) & m;
            while (true) {
                long k = ks[idx];
                if (k == key) {
                    ks[idx] = MAP_DELETED_KEY;
                    size--;
                    return true;
                }
                if (k == MAP_EMPTY_KEY) {
                    return false;
                }
                idx = (idx + 1) & m;
            }
        }

        public void clear() {
            if (used > 0) {
                java.util.Arrays.fill(keys, MAP_EMPTY_KEY);
                size = 0;
                used = 0;
            }
        }

        private void rehash(int newCap) {
            long[] oldKeys = keys;
            long[] newKeys = new long[newCap];
            java.util.Arrays.fill(newKeys, MAP_EMPTY_KEY);
            int newMask = newCap - 1;
            int count = 0;
            for (int i = 0; i < oldKeys.length; i++) {
                long k = oldKeys[i];
                if (k != MAP_EMPTY_KEY && k != MAP_DELETED_KEY) {
                    int idx = mixHash64(k) & newMask;
                    while (newKeys[idx] != MAP_EMPTY_KEY) {
                        idx = (idx + 1) & newMask;
                    }
                    newKeys[idx] = k;
                    count++;
                }
            }
            this.keys = newKeys;
            this.mask = newMask;
            this.size = count;
            this.used = count;
        }
    }
}
