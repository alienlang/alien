/* Deterministic Linux implementation of the full AMUIKitOps surface. */
#ifndef ALIEN_MOBILE_UIKIT_MOCK_RUNTIME_H
#define ALIEN_MOBILE_UIKIT_MOCK_RUNTIME_H
#include "am_ios_reconciler.h"
#include "am_ios_index.h"
#ifdef __cplusplus
extern "C" {
#endif
#define AM_MOCK_MAX_VIEWS 512U
#define AM_MOCK_MAX_CHILDREN 256U
#define AM_MOCK_MAX_TEXT 1024U

typedef struct {
    bool alive;
    uint32_t node_id;
    AmViewKind kind;
    uint32_t parent_id, children[AM_MOCK_MAX_CHILDREN], child_count;
    int32_t x_q4,y_q4,w_q4,h_q4;
    int32_t props[AM_PROP_SHEET_DETENT + 1U];
    /* Legacy counter-smoke aliases retained for source compatibility. */
    int32_t bg_rgba, fg_rgba, font_size_q4, enabled;
    uint8_t text[AM_MOCK_MAX_TEXT], placeholder[AM_MOCK_MAX_TEXT];
    uint16_t text_len, placeholder_len;
    uint8_t native_kind[AM_NATIVE_KIND_MAX_BYTES + 1U];
    uint16_t native_kind_len;
    uint8_t native_config[128U];
    uint16_t native_config_len;
    uint32_t handlers[AM_EV_KIND_MAX_UI + 1U], handler_epoch[AM_EV_KIND_MAX_UI + 1U];
    uint32_t tap_handler_id, tap_view_epoch;
    uint32_t list_id,total,first,end,scroll_gen,jump_seq;
    uint64_t bind_incarnation;
    int32_t item_h_q4;
    int64_t content_h_q4,logical_base_y_q4,window_origin_y_q4,scroll_y_q4;
} AmMockView;

typedef struct {
    AmMockView views[AM_MOCK_MAX_VIEWS];
    AmIosIndexEntry ids[2U * AM_MOCK_MAX_VIEWS];
    uint32_t free_slots[AM_MOCK_MAX_VIEWS], free_count, next_slot;
    uint32_t live_count,root_id,mutation_calls,reset_calls,measure_calls;
    uint32_t last_insert_order,last_frame_order,present_order;
    AmIosPresentation presentation[AM_IOS_MAX_PRESENT_DEPTH];
    /* Like text and placeholder, mock titles retain at most MAX_TEXT bytes. */
    uint8_t presentation_titles[AM_IOS_MAX_PRESENT_DEPTH][AM_MOCK_MAX_TEXT];
    uint8_t presentation_depth;
    uint32_t fail_on_mutation_n;
    bool destroy_host_on_next_set_frame;
    AmIosHost *host_for_reentrant_destroy;
} AmMockUIKit;

void am_mock_uikit_init(AmMockUIKit *m);
AMUIKitOps am_mock_uikit_ops(void);
const AmMockView *am_mock_uikit_find(const AmMockUIKit *m,uint32_t node_id);
#ifdef __cplusplus
}
#endif
#endif
