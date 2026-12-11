/*
 * ext/touch/desktop/am_desktop_host.h -- Freestanding C11 AMBP v1 Native Desktop Host
 *
 * Drives ext/touch/core/am_runtime.h (AM_PROFILE_UI_V1 = 2) with zero external GUI
 * library dependencies, implementing the complete 4-phase transaction & recovery protocol
 * (docs/ALIEN-MVC-UNIVERSAL-DESIGN.md §2.5.2, docs/ALIEN-UI-DESIGN.md §4.2):
 *   - Phase 1: profile-aware AMBP shadow decode/validation BEFORE am_app_commit
 *   - Phase 2: am_app_commit + pre-reserved AMEF effect FIFO intake & ACK proof
 *   - Phase 3: pre-swap input quarantine gate + shadow commit + present_frame callback
 *   - Phase 4: at-most-once staged FIFO effect dispatch after clean publication
 *
 * Includes a deterministic software RGBA/PPM rasterizer fixture for headless CI testing
 * (distinct from future windowed Cocoa/Wayland/Win32 surface adapters).
 */
#ifndef ALIEN_TOUCH_DESKTOP_HOST_H
#define ALIEN_TOUCH_DESKTOP_HOST_H

#include "../core/am_runtime.h"

#ifdef __cplusplus
extern "C" {
#endif

#define AM_DESKTOP_MAX_NODES       256U
#define AM_DESKTOP_MAX_CHILDREN    64U
#define AM_DESKTOP_MAX_TEXT        128U
#define AM_DESKTOP_MAX_NATIVE_KIND 64U
#define AM_DESKTOP_EFFECT_BUF_CAP  65536U
#define AM_DESKTOP_AMMR_BUF_CAP    (AM_AMMR_HDR_SIZE + AM_MAX_MEASURE_BATCH * 12U)

typedef enum {
    AM_DESKTOP_OK      = 0,
    AM_DESKTOP_FAULTED = 1
} AmDesktopHealth;

typedef enum {
    AM_DESKTOP_INJECT_NONE                 = 0,
    AM_DESKTOP_INJECT_COMMIT_UNCOMMITTED   = 1, /* Phase-2 commit err with core still in PATCH */
    AM_DESKTOP_INJECT_COMMIT_UNCERTAIN     = 2, /* Phase-2 commit err with uncertain/committed state */
    AM_DESKTOP_INJECT_PRESENT_FAIL_ONCE    = 3, /* Phase-3 present_frame failure (recovers cleanly) */
    AM_DESKTOP_INJECT_PRESENT_FAIL_ALWAYS  = 4  /* Phase-3 fails through 2 recoveries -> FAULTED */
} AmDesktopFaultInject;

typedef struct {
    bool     used;
    uint32_t id;
    uint8_t  kind;
    uint32_t parent_id;
    uint32_t children[AM_DESKTOP_MAX_CHILDREN];
    uint32_t child_count;
    int32_t  x_q4, y_q4, w_q4, h_q4;
    uint32_t bg_rgba;
    uint32_t fg_rgba;
    uint32_t border_rgba;
    int32_t  border_w_q4;
    int32_t  font_size_q4;
    int32_t  clip;
    uint32_t tap_handler;
    uint32_t tap_epoch;
    char     text[AM_DESKTOP_MAX_TEXT];
    uint16_t text_len;
    char     native_kind[AM_DESKTOP_MAX_NATIVE_KIND];
    uint16_t native_kind_len;
} AmDesktopNode;

typedef struct {
    AmDesktopNode nodes[AM_DESKTOP_MAX_NODES];
    uint32_t      root_id;
    bool          has_tree;
    uint32_t      view_epoch;
    uint32_t      frame_seq;
} AmDesktopTree;

typedef struct AmDesktopHost AmDesktopHost;

typedef struct {
    int  (*measure_text)(void *ctx, uint16_t font_size_q4, uint16_t weight,
                         int32_t max_w_q4, int32_t max_lines, uint16_t font_id,
                         const uint8_t *utf8, uint16_t len,
                         int32_t *out_w_q4, int32_t *out_h_q4);
    int  (*present_frame)(void *ctx, const AmDesktopHost *host, const AmDesktopTree *tree);
    void (*handle_effect)(void *ctx, uint32_t effect_id, uint8_t kind,
                          const uint8_t *payload, uint32_t payload_len);
} AmDesktopCallbacks;

struct AmDesktopHost {
    AmApp              *app;
    uint32_t            profile;
    uint32_t            host_policy_mask;
    uint32_t            measure_env_gen;
    AmDesktopHealth     health;
    bool                input_quarantined;
    bool                in_turn;
    bool                has_committed_frame;
    AmDesktopTree       committed;
    AmDesktopTree       shadow;
    /* Pre-reserved AMEF FIFO buffer allocated at init so Phase-2 intake cannot OOM. */
    uint8_t             effect_fifo[AM_DESKTOP_EFFECT_BUF_CAP];
    uint32_t            effect_fifo_len;
    bool                effect_fifo_staged;
    uint8_t             ammr_buf[AM_DESKTOP_AMMR_BUF_CAP];
    AmDesktopCallbacks  cb;
    void               *cb_ctx;
    /* Diagnostics & deterministic fault-injection knobs (test-only). */
    AmDesktopFaultInject fault_inject;
    uint32_t            present_calls;
    uint32_t            recovery_resets;
    uint32_t            effects_dispatched;
};

/* Initialize host over caller-owned AmApp slab (AM_PROFILE_UI_V1 = 2, zero libc malloc). */
int am_desktop_host_init(AmDesktopHost *h, uint32_t host_policy_mask,
                         void *slab, size_t slab_bytes, const AmSlabConfig *cfg,
                         const AmDesktopCallbacks *cb, void *cb_ctx);

void am_desktop_host_destroy(AmDesktopHost *h);
int  am_desktop_host_load_bytecode(AmDesktopHost *h, const uint8_t *ambc, size_t len);

/* Event ingress helpers (bound to committed view_epoch & node IDs; blocked while quarantined). */
int am_desktop_host_send_viewport(AmDesktopHost *h, int32_t w_q4, int32_t h_q4, uint32_t scale_q4);
int am_desktop_host_send_tap(AmDesktopHost *h, uint32_t node_id, uint32_t handler_id,
                             uint32_t view_epoch, uint32_t ts_ms);

/* Inspect committed tree node by ID (NULL if absent). */
const AmDesktopNode *am_desktop_find_node(const AmDesktopTree *tree, uint32_t id);

/* Phase-1 shadow AMBP decode/validate and AMMQ->AMMR measure helpers. */
int am_desktop_validate_patch(AmDesktopHost *h, const uint8_t *patch_bytes, uint32_t patch_len,
                              uint16_t *out_flags);
int am_desktop_answer_ammq(AmDesktopHost *h, uint64_t pending_token,
                           const uint8_t *ammq_bytes, uint32_t ammq_len,
                           size_t *out_ammr_len);

/* Software RGBA framebuffer rasterizer for committed tree (w_px * h_px * 4 bytes). */
int am_desktop_render_rgba(const AmDesktopTree *tree, uint32_t w_px, uint32_t h_px,
                           uint32_t clear_rgba, uint8_t *out_rgba, size_t out_cap);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_DESKTOP_HOST_H */
