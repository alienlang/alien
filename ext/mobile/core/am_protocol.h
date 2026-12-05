/*
 * ext/mobile/core/am_protocol.h -- Phase 0 Frozen Wire Protocol Contract
 * for Alien-Mobile (exp.mobile): AMBP v1, AMEV v1, AMEF v1, AMMQ/AMMR v1,
 * AMST v1, property registry, status codes, and shared LazyList geometry math.
 *
 * Mirrored 1-to-1 by lib/exp/mobile/proto_ids.aln.
 */
#ifndef ALIEN_MOBILE_PROTOCOL_H
#define ALIEN_MOBILE_PROTOCOL_H

#include "am_mem.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* Status and Error Codes                                                    */
/* ========================================================================= */

typedef enum {
    AM_OK                    =  0,
    AM_STATUS_MEASURE_PENDING = 1,
    AM_STATUS_PATCH_PENDING   = 2,

    AM_ERR_INVALID           = -1,
    AM_ERR_OVERFLOW          = -2,
    AM_ERR_DIV_ZERO          = -3,
    AM_ERR_SHIFT             = -4,
    AM_ERR_FUEL              = -5,
    AM_ERR_STACK             = -6,
    AM_ERR_OOM               = -7,
    AM_ERR_FRAME_LIMIT       = -8,
    AM_ERR_STATE_TOO_LARGE   = -9,
    AM_ERR_SCHEMA_MISMATCH   = -10,
    AM_ERR_VIEWPORT_ROWS     = -11,
    AM_ERR_NO_ROW_RENDERER   = -12,
    AM_ERR_DUP_KEY           = -13,
    AM_ERR_MEASURE_LIMIT     = -14,
    AM_ERR_MEASURE_ENV       = -15,
    AM_ERR_PENDING           = -16,
    AM_ERR_EFFECTS_PENDING   = -17,
    AM_ERR_EPOCH_EXHAUSTED   = -18,
    AM_ERR_EFFECT_CAP        = -19,
    AM_ERR_WRONG_THREAD      = -20,
    AM_ERR_BUSY              = -21,
    AM_ERR_VERIFY            = -22,
    AM_ERR_CAP_DENIED        = -23,
    AM_ERR_UTF8              = -24,
    AM_ERR_POLICY_DENIED     = -25,
    AM_ERR_DISPATCH_FAILED   = -26,
    AM_ERR_PAYLOAD_TOO_LARGE = -27,
    AM_ERR_AUTH              = -28,
    AM_ERR_RELOAD_SEQ        = -29
} AmStatus;

typedef enum {
    AM_ABORT_VALIDATION = 1,
    AM_ABORT_HOST_RESET = 2
} AmAbortReason;

/* ========================================================================= */
/* Normative Envelope and Resource Limits                                    */
/* ========================================================================= */

#define AM_Q4_UNIT              16
#define AM_Q4_COORD_MIN         (-536870912) /* -2^29 */
#define AM_Q4_COORD_MAX         ( 536870911) /*  2^29 - 1 */
#define AM_FLEX_WEIGHT_MAX      4096
#define AM_MAX_CHILDREN         65536U
#define AM_MAX_TREE_DEPTH       256U
#define AM_MAX_PRESENT_DEPTH    8U
#define AM_MAX_CALL_DEPTH       256U
#define AM_MAX_LAZY_TOTAL       16777216U    /* 2^24 */
#define AM_LAZY_ITEM_H_MIN      16
#define AM_LAZY_ITEM_H_MAX      65536
#define AM_LAZY_OVERSCAN_MAX    64U
#define AM_MAX_LAZY_ROWS        256U
#define AM_SCALE_Q4_MIN         16           /* 1x */
#define AM_SCALE_Q4_MAX         128          /* 8x */
#define AM_PHYS_SCROLL_MAX_PX   INT64_C(4194304)
#define AM_WINDOW_SPAN_MAX_PX   INT64_C(2097152)

#define AM_FRAME_ARENA_BYTES    (4U * 1024U * 1024U)
#define AM_PATCH_BUF_BYTES      (4U * 1024U * 1024U)
#define AM_EFFECT_BUF_BYTES     (256U * 1024U)
#define AM_STATE_NURSERY_BYTES  (4U * 1024U * 1024U)
#define AM_TREE_SNAPSHOT_BYTES  (6U * 1024U * 1024U)
#define AM_OLD_GEN_BYTES        (16U * 1024U * 1024U)
#define AM_EVENT_BUF_MAX_BYTES  (1024U * 1024U)
#define AM_BC_MAX_BYTES         (4U * 1024U * 1024U)
#define AM_STR_MAX_BYTES        65535U

#define AM_MAX_PATCH_OPS        65536U
#define AM_MAX_EVENTS_PER_BATCH 1024U
#define AM_MAX_EFFECTS_LIVE     256U
#define AM_MAX_MEASURE_BATCH    512U
#define AM_MAX_MEASURE_FRAME    4096U
#define AM_MAX_FUEL_INSTR       500000LL
#define AM_MAX_WORK_UNITS       1000000LL
#define AM_ROLLOVER_LIMIT       0xFFFFFF00U

#define AM_AMST_MAX_DEPTH       64U
#define AM_AMST_MAX_NODES       100000U
#define AM_AMST_MAX_BYTES       (4U * 1024U * 1024U)

/* ========================================================================= */
/* Wire Magics and Header Sizes                                              */
/* ========================================================================= */

#define AM_MAGIC_AMBP           0x50424D41U /* "AMBP" LE */
#define AM_MAGIC_AMEV           0x56454D41U /* "AMEV" LE */
#define AM_MAGIC_AMEF           0x46454D41U /* "AMEF" LE */
#define AM_MAGIC_AMMQ           0x514D4D41U /* "AMMQ" LE */
#define AM_MAGIC_AMMR           0x524D4D41U /* "AMMR" LE */
#define AM_MAGIC_AMST           0x54534D41U /* "AMST" LE */
#define AM_MAGIC_AMBC           0x43424D41U /* "AMBC" LE */

#define AM_PROTO_VERSION        1U
#define AM_AMBP_HDR_SIZE        20U
#define AM_AMEV_HDR_SIZE        20U
#define AM_AMEV_REC_HDR_SIZE    44U
#define AM_AMEF_HDR_SIZE        16U
#define AM_AMMQ_HDR_SIZE        24U
#define AM_AMMR_HDR_SIZE        24U
#define AM_AMST_HDR_SIZE        16U
#define AM_AMBC_HDR_SIZE        48U

/* AMBP flags */
#define AMBP_FLAG_FULL_RESET    0x0001U

/* AMEV flags */
#define AM_EV_FLAG_REQUEST_RESET    0x0001U
#define AM_EV_FLAG_QUARANTINE_ASYNC 0x0002U

/* ========================================================================= */
/* View Kinds, Presentation Kinds, Opcodes, Props, Events, Effects, AMST     */
/* ========================================================================= */

typedef enum {
    AM_VIEW_BOX         = 0,
    AM_VIEW_VSTACK      = 1,
    AM_VIEW_HSTACK      = 2,
    AM_VIEW_ZSTACK      = 3,
    AM_VIEW_TEXT        = 4,
    AM_VIEW_BUTTON      = 5,
    AM_VIEW_TEXT_FIELD  = 6,
    AM_VIEW_IMAGE       = 7,
    AM_VIEW_SCROLL_VIEW = 8,
    AM_VIEW_LAZY_LIST   = 9,
    AM_VIEW_TOGGLE      = 10,
    AM_VIEW_SPACER      = 11,
    AM_VIEW_KIND_COUNT  = 12
} AmViewKind;

typedef enum {
    AM_PRES_NAV   = 1,
    AM_PRES_SHEET = 2,
    AM_PRES_ALERT = 3
} AmPresKind;

typedef enum {
    AM_BP_CREATE         = 0x01,
    AM_BP_SET_ROOT       = 0x02,
    AM_BP_PRESENT_STACK  = 0x03,
    AM_BP_REMOVE_CHILD   = 0x04,
    AM_BP_DESTROY        = 0x05,
    AM_BP_MOVE_CHILD     = 0x06,
    AM_BP_INSERT_CHILD   = 0x07,
    AM_BP_SET_PROP_I32   = 0x08,
    AM_BP_SET_PROP_STR   = 0x09,
    AM_BP_UNSET_PROP     = 0x0A,
    AM_BP_BIND_EVENT     = 0x0B,
    AM_BP_SET_FRAME      = 0x0C,
    AM_BP_LIST_WINDOW    = 0x0D,
    AM_BP_SCROLL_TO      = 0x0E,
    AM_BP_SCROLL_RESTORE = 0x0F
} AmBpOpcode;

/* Scalar i32 props (1..17) and UTF-8 string props (100..105) */
typedef enum {
    AM_PROP_BG_RGBA           = 1,
    AM_PROP_FG_RGBA           = 2,
    AM_PROP_FONT_SIZE_Q4      = 3,
    AM_PROP_FONT_WEIGHT       = 4,
    AM_PROP_RADIUS_Q4         = 5,
    AM_PROP_BORDER_W_Q4       = 6,
    AM_PROP_BORDER_RGBA       = 7,
    AM_PROP_OPACITY_Q8        = 8,
    AM_PROP_Z_INDEX           = 9,
    AM_PROP_CHECKED           = 10,
    AM_PROP_ENABLED           = 11,
    AM_PROP_CLIP              = 12,
    AM_PROP_TEXT_REV          = 13,
    AM_PROP_MAX_LINES         = 14,
    AM_PROP_TEXT_ALIGN        = 15,
    AM_PROP_FIELD_ID          = 16,
    AM_PROP_SCROLL_CONTENT_H  = 17,

    AM_PROP_TEXT              = 100,
    AM_PROP_PLACEHOLDER       = 101,
    AM_PROP_ASSET_ID          = 102,
    AM_PROP_A11Y_LABEL        = 103,
    AM_PROP_A11Y_ROLE         = 104,
    AM_PROP_TEST_ID           = 105
} AmPropId;

typedef enum {
    AM_ALIGN_START   = 0,
    AM_ALIGN_CENTER  = 1,
    AM_ALIGN_END     = 2,
    AM_ALIGN_STRETCH = 3
} AmAlign;

typedef enum {
    AM_JUSTIFY_START   = 0,
    AM_JUSTIFY_CENTER  = 1,
    AM_JUSTIFY_END     = 2,
    AM_JUSTIFY_BETWEEN = 3,
    AM_JUSTIFY_AROUND  = 4,
    AM_JUSTIFY_EVENLY  = 5
} AmJustify;

typedef enum {
    AM_EV_VIEWPORT      = 1,
    AM_EV_TAP           = 2,
    AM_EV_LONG_PRESS    = 3,
    AM_EV_TEXT_CHANGE   = 4,
    AM_EV_TOGGLE        = 5,
    AM_EV_SCROLL        = 6,
    AM_EV_NAV_POP       = 7,
    AM_EV_TIMER         = 8,
    AM_EV_EFFECT_RESULT = 9,
    AM_EV_KIND_MAX      = 9
} AmEventKind;

typedef enum {
    AM_EFF_TIMER   = 1,
    AM_EFF_LOG     = 2,
    AM_EFF_HAPTIC  = 3,
    AM_EFF_HTTP    = 4,
    AM_EFF_STORAGE = 5
} AmEffectKind;

/* Capability bitmask (AMBC.cap_mask & host_policy_mask) */
#define AM_CAP_NONE     0x00000000U
#define AM_CAP_TIMER    0x00000001U
#define AM_CAP_LOG      0x00000002U
#define AM_CAP_HAPTIC   0x00000004U
#define AM_CAP_NET      0x00000008U
#define AM_CAP_STORAGE  0x00000010U

/* AMST v1 tagged value kinds */
typedef enum {
    AMST_TAG_NIL    = 0,
    AMST_TAG_BOOL   = 1,
    AMST_TAG_I59    = 2,
    AMST_TAG_UTF8   = 3,
    AMST_TAG_LIST   = 4,
    AMST_TAG_VEC    = 5,
    AMST_TAG_STRUCT = 6,
    AMST_TAG_ADT    = 7
} AmstTag;

/* ========================================================================= */
/* Normative Property Defaults and Validation Helpers                        */
/* ========================================================================= */

static inline bool am_prop_is_i32(uint16_t prop_id) {
    return prop_id >= AM_PROP_BG_RGBA && prop_id <= AM_PROP_SCROLL_CONTENT_H;
}

static inline bool am_prop_is_str(uint16_t prop_id) {
    return prop_id >= AM_PROP_TEXT && prop_id <= AM_PROP_TEST_ID;
}

static inline int32_t am_prop_i32_default(uint16_t prop_id) {
    switch (prop_id) {
        case AM_PROP_BG_RGBA:          return 0;
        case AM_PROP_FG_RGBA:          return (int32_t)0x000000FFU;
        case AM_PROP_FONT_SIZE_Q4:     return 224; /* 14 pt */
        case AM_PROP_FONT_WEIGHT:      return 400;
        case AM_PROP_RADIUS_Q4:        return 0;
        case AM_PROP_BORDER_W_Q4:      return 0;
        case AM_PROP_BORDER_RGBA:      return 0;
        case AM_PROP_OPACITY_Q8:       return 255;
        case AM_PROP_Z_INDEX:          return 0;
        case AM_PROP_CHECKED:          return 0;
        case AM_PROP_ENABLED:          return 1;
        case AM_PROP_CLIP:             return 0;
        case AM_PROP_TEXT_REV:         return 0;
        case AM_PROP_MAX_LINES:        return 0;
        case AM_PROP_TEXT_ALIGN:       return 0;
        case AM_PROP_FIELD_ID:         return 0;
        case AM_PROP_SCROLL_CONTENT_H: return 0;
        default:                       return 0;
    }
}

static inline bool am_prop_i32_valid(uint16_t prop_id, int32_t val) {
    switch (prop_id) {
        case AM_PROP_BG_RGBA:
        case AM_PROP_FG_RGBA:
        case AM_PROP_BORDER_RGBA:
        case AM_PROP_TEXT_REV:
        case AM_PROP_FIELD_ID:
        case AM_PROP_Z_INDEX:
            return true;
        case AM_PROP_FONT_SIZE_Q4:
            return val >= 16 && val <= 4096;
        case AM_PROP_FONT_WEIGHT:
            return val >= 100 && val <= 900;
        case AM_PROP_RADIUS_Q4:
        case AM_PROP_BORDER_W_Q4:
            return val >= 0 && val <= AM_Q4_COORD_MAX;
        case AM_PROP_OPACITY_Q8:
            return val >= 0 && val <= 255;
        case AM_PROP_CHECKED:
        case AM_PROP_ENABLED:
        case AM_PROP_CLIP:
            return val == 0 || val == 1;
        case AM_PROP_MAX_LINES:
            return val >= 0 && val <= 65535;
        case AM_PROP_TEXT_ALIGN:
            return val >= 0 && val <= 2;
        case AM_PROP_SCROLL_CONTENT_H:
            return val >= 0 && val <= AM_Q4_COORD_MAX;
        default:
            return false;
    }
}

/* ========================================================================= */
/* Shared Normative LazyList Scale, Budget & Coverage Math (EXP-MOBILE §4.2) */
/* ========================================================================= */

static inline int64_t am_lazy_max_window_span_q4(int64_t display_scale_q4) {
    return (AM_WINDOW_SPAN_MAX_PX * INT64_C(256)) / display_scale_q4;
}

static inline int64_t am_lazy_phys_surface_q4(int64_t display_scale_q4) {
    return 2 * am_lazy_max_window_span_q4(display_scale_q4);
}

static inline uint32_t am_lazy_max_rows(int64_t display_scale_q4, int32_t item_h_q4) {
    int64_t span = am_lazy_max_window_span_q4(display_scale_q4);
    int64_t by_span = span / (int64_t)item_h_q4;
    if (by_span > (int64_t)AM_MAX_LAZY_ROWS) {
        return AM_MAX_LAZY_ROWS;
    }
    return (by_span < 0) ? 0U : (uint32_t)by_span;
}

/* Offset-independent worst-case visible row count (proven >= vis_count for all scroll). */
static inline uint32_t am_lazy_worst_vis_rows(uint32_t total, int32_t viewport_h_q4,
                                              int32_t item_h_q4) {
    if (total == 0U || viewport_h_q4 <= 0) {
        return 0U;
    }
    int64_t w = (((int64_t)viewport_h_q4 - 1) / (int64_t)item_h_q4) + 2;
    if (w > (int64_t)total) {
        return total;
    }
    return (uint32_t)w;
}

static inline int64_t am_lazy_logical_base_q4(int64_t window_origin_y_q4,
                                              int64_t window_span_q4,
                                              int64_t content_h_q4,
                                              int64_t display_scale_q4) {
    int64_t s_phys = am_lazy_phys_surface_q4(display_scale_q4);
    if (content_h_q4 <= s_phys) {
        return 0;
    }
    /* Every term saturates: hosts may call this on wire values before every
     * range check has run, and validated inputs never saturate, so the result
     * is unchanged on every legal frame (R15 H-2). */
    int64_t max_base = am_sat_sub_i64(content_h_q4, s_phys);
    int64_t ideal = am_sat_sub_i64(window_origin_y_q4,
                                   am_sat_sub_i64(s_phys, window_span_q4) / 2);
    return am_clamp_i64(ideal, 0, max_base);
}

/* Shared coverage predicate used identically by Pass 1, Pass 2, and drag callbacks.
 * Sums saturate so arbitrary int64 inputs are well defined (R15 H-2). */
static inline bool am_lazy_is_viewport_covered(int64_t y,
                                               int64_t content_h_q4,
                                               int64_t list_frame_h_q4,
                                               int64_t logical_base_y_q4,
                                               int64_t s_phys,
                                               int64_t window_origin_y_q4,
                                               int64_t window_span_q4) {
    int64_t max_scroll = am_sat_sub_i64(content_h_q4, list_frame_h_q4);
    if (max_scroll < 0) max_scroll = 0;
    if (y < 0 || y > max_scroll) {
        return false;
    }
    int64_t y_end = am_sat_add_i64(y, list_frame_h_q4);
    int64_t need_start = am_clamp_i64(y, 0, content_h_q4);
    int64_t need_end = am_clamp_i64(y_end, 0, content_h_q4);
    if (need_start >= need_end) {
        return true;
    }
    bool surface_ok = (content_h_q4 <= s_phys) ||
                      (y >= logical_base_y_q4 &&
                       y_end <= am_sat_add_i64(logical_base_y_q4, s_phys));
    bool window_ok = (need_start >= window_origin_y_q4 &&
                      need_end <= am_sat_add_i64(window_origin_y_q4, window_span_q4));
    return surface_ok && window_ok;
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_MOBILE_PROTOCOL_H */
