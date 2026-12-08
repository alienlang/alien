/*
 * ext/touch/core/am_anim.h -- Freestanding C11 120 Hz Interruptible Physics
 * & Gesture-Driven Animation Engine ('Zero-JS Reanimated') for AlienTouch.
 *
 * Design invariants:
 * - Zero libc malloc/free, zero <math.h>, zero global mutable state.
 * - 100% caller-owned fixed-capacity AmAnimEngine (AM_ANIM_MAX_SLOTS = 64,
 *   sizeof(AmAnimEngine) <= 8192 bytes).
 * - Compiles cleanly freestanding (-ffreestanding -nostdinc) for iOS arm64,
 *   Android aarch64, and Wasm32 (-nostdlib), as well as -std=c11 -Wall
 *   -Wextra -Werror -O2 and UBSan.
 * - All velocities are in units/second; deceleration rates are per millisecond
 *   (iOS UIScrollView convention: 0.998 normal, 0.990 fast); time deltas are
 *   in microseconds (8333 us = 120 Hz).
 *
 * Mirrored in pure Alien by lib/touch/anim.aln.
 */
#ifndef ALIEN_TOUCH_ANIM_H
#define ALIEN_TOUCH_ANIM_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* Constants & Fixed Capacity                                                */
/* ========================================================================= */

#define AM_ANIM_MAX_SLOTS 64U
#define AM_ANIM_INVALID_SLOT 0xFFFFU

/* Standard iOS UIScrollView deceleration rates (per millisecond). */
#define AM_ANIM_DECEL_NORMAL 0.998
#define AM_ANIM_DECEL_FAST 0.990

/* Standard Apple rubber-band resistance coefficient. */
#define AM_ANIM_RUBBER_COEFF 0.55

/* Default settle thresholds. */
#define AM_ANIM_DEFAULT_POS_EPS 0.01
#define AM_ANIM_DEFAULT_VEL_EPS 0.01
#define AM_ANIM_HERO_POS_EPS 0.001
#define AM_ANIM_HERO_VEL_EPS 0.001

/* ========================================================================= */
/* Enums & Handle Types                                                      */
/* ========================================================================= */

typedef enum {
    AM_ANIM_NONE = 0,
    AM_ANIM_SPRING = 1,
    AM_ANIM_DECAY = 2,
    AM_ANIM_HERO = 3
} AmAnimKind;

typedef enum {
    AM_ANIM_FMT_Q4 = 0, /* 1/16 unit fixed point (px/pt coords, radius, deg) */
    AM_ANIM_FMT_Q8 = 1  /* 1/256 unit fixed point (opacity, scale, progress) */
} AmAnimValueFormat;

/* Matches AmPropId wire IDs in am_protocol.h plus animation-only targets. */
typedef enum {
    AM_ANIM_PROP_RADIUS_Q4 = 5,
    AM_ANIM_PROP_OPACITY_Q8 = 8,
    AM_ANIM_PROP_SCALE_Q8 = 23,
    AM_ANIM_PROP_TRANSLATE_X_Q4 = 24,
    AM_ANIM_PROP_TRANSLATE_Y_Q4 = 25,
    AM_ANIM_PROP_ROTATE_Q4 = 26,
    AM_ANIM_PROP_SCROLL_X_Q4 = 30,
    AM_ANIM_PROP_SCROLL_Y_Q4 = 31,
    AM_ANIM_PROP_HERO_PROGRESS_Q8 = 32
} AmAnimPropKind;

typedef enum {
    AM_SPRING_SNAPPY = 0,
    AM_SPRING_BOUNCY = 1,
    AM_SPRING_GENTLE = 2,
    AM_SPRING_STIFF = 3
} AmSpringPreset;

typedef enum {
    AM_INTERP_CLAMP = 0,
    AM_INTERP_EXTEND = 1
} AmInterpExtrapolate;

typedef enum {
    AM_EASE_LINEAR = 0,
    AM_EASE_IN_OUT_CUBIC = 1,
    AM_EASE_IN_OUT_QUAD = 2,
    AM_EASE_OUT_CUBIC = 3
} AmEaseKind;

/* Slot flags (bitmask). */
enum {
    AM_ANIM_FLAG_HAS_BOUNDS = 1U << 0,
    AM_ANIM_FLAG_BOUNCE_BACK = 1U << 1,
    AM_ANIM_FLAG_IN_BOUNCE = 1U << 2
};

typedef struct {
    uint16_t slot;
    uint16_t generation;
} AmAnimHandle;

#define AM_ANIM_INVALID_HANDLE ((AmAnimHandle){ AM_ANIM_INVALID_SLOT, 0U })

static inline bool am_anim_handle_valid(AmAnimHandle h) {
    return h.slot < AM_ANIM_MAX_SLOTS && h.generation != 0U;
}

/* ========================================================================= */
/* Configuration, Geometry & Output Structs                                  */
/* ========================================================================= */

typedef struct {
    double stiffness; /* k > 0 */
    double damping;   /* c >= 0 */
    double mass;      /* m > 0 */
    double pos_eps;   /* settle position threshold (>= 0) */
    double vel_eps;   /* settle velocity threshold (>= 0) */
} AmSpringConfig;

typedef struct {
    double decel_per_ms; /* (0, 1), e.g. AM_ANIM_DECEL_NORMAL (0.998) */
    double vel_eps;      /* settle speed threshold (units/sec, >= 0) */
    double min_bound;    /* lower clamp/bounce bound */
    double max_bound;    /* upper clamp/bounce bound */
    double rubber_dim;   /* viewport dimension for rubber-band (> 0) */
    double rubber_coeff; /* resistance factor (e.g. 0.55) */
    bool has_bounds;     /* enforce [min_bound, max_bound] */
    bool bounce_back;    /* true = rubber-band + spring bounce; false = hard clamp */
} AmDecayConfig;

/* Shared-element hero transition geometry (24 bytes). */
typedef struct {
    float x;
    float y;
    float w;
    float h;
    float radius;
    float opacity;
} AmHeroRect;

/* Output record written by am_anim_tick ready for CALayer / View / DOM commit. */
typedef struct {
    uint32_t node_id;
    uint8_t prop_kind;
    uint8_t value_format; /* AmAnimValueFormat: AM_ANIM_FMT_Q4 or AM_ANIM_FMT_Q8 */
    uint8_t settled;      /* 1 if the slot reached rest on this tick */
    uint8_t slot_index;   /* 0..AM_ANIM_MAX_SLOTS-1 */
    int32_t value;        /* Q4 or Q8 fixed-point value */
} AmAnimOut;

/* ========================================================================= */
/* Internal Slot & Caller-Owned Engine Struct (<= 8 KiB)                     */
/* ========================================================================= */

typedef struct {
    double stiffness;
    double damping;
    double mass;
    double pos_eps;
    double vel_eps;
} AmAnimSpringParams;

typedef struct {
    double decel_per_ms;
    double min_bound;
    double max_bound;
    double rubber_dim;
    double rubber_coeff;
    double vel_eps;
    float bounce_stiffness;
    float bounce_damping;
} AmAnimDecayParams;

typedef struct {
    AmHeroRect from;
    AmHeroRect to;
    float stiffness;
    float damping;
    float mass;
    float pos_eps;
    float vel_eps;
} AmAnimHeroParams;

typedef struct {
    double pos;
    double vel;
    double target;
    uint32_t node_id;
    uint16_t generation;
    uint8_t kind;
    uint8_t prop_kind;
    uint8_t value_format;
    uint8_t flags;
    uint16_t pad;
    union {
        AmAnimSpringParams spring;
        AmAnimDecayParams decay;
        AmAnimHeroParams hero;
    } u;
} AmAnimSlot;

typedef struct {
    uint64_t active_mask;
    uint64_t total_ticks;
    uint32_t next_gen;
    uint32_t active_count;
    AmAnimSlot slots[AM_ANIM_MAX_SLOTS];
} AmAnimEngine;

_Static_assert(sizeof(AmAnimEngine) <= 8192U, "AmAnimEngine must fit within 8 KiB");

/* ========================================================================= */
/* Lifecycle & Query API                                                     */
/* ========================================================================= */

/* Zero-initialize a caller-owned engine (no allocation, no global state). */
void am_anim_init(AmAnimEngine *eng);

/* Return number of currently active animation slots (0..AM_ANIM_MAX_SLOTS). */
uint32_t am_anim_active_count(const AmAnimEngine *eng);

/* Return true iff handle refers to a currently active animation slot. */
bool am_anim_is_active(const AmAnimEngine *eng, AmAnimHandle handle);

/* Cancel an active animation slot; returns true if cancelled. */
bool am_anim_cancel(AmAnimEngine *eng, AmAnimHandle handle);

/* Read instantaneous (pos, vel) of an active slot; returns false if inactive/invalid. */
bool am_anim_get_state(const AmAnimEngine *eng,
                       AmAnimHandle handle,
                       double *out_pos,
                       double *out_vel);

/* ========================================================================= */
/* Presets & Pure Stateless Physics Primitives                               */
/* ========================================================================= */

/* Return standard spring preset configuration (SNAPPY, BOUNCY, GENTLE, STIFF). */
AmSpringConfig am_anim_spring_preset(AmSpringPreset preset);

/* Return default iOS-style decay configuration (unbounded by default). */
AmDecayConfig am_anim_decay_default(double decel_per_ms);

/*
 * Exact Apple UIScrollView rubber-band displacement:
 *   sign(offset) * (1 - 1 / (|offset| * coeff / dim + 1)) * dim
 * Odd-symmetric, strictly monotonic, asymptotes to +/-dim.
 */
double am_anim_rubber_band(double offset, double dim, double coeff);

/*
 * Project natural resting position for exponential decay:
 *   x + (vel / 1000.0) / (-ln(decel_per_ms))
 * where vel is in units/sec and decel_per_ms is in (0, 1).
 */
double am_anim_project_resting(double pos, double vel, double decel_per_ms);

/*
 * Pick index of closest detent to projected resting position.
 * Returns 0 if detents is NULL or count == 0.
 */
uint32_t am_anim_pick_detent(double pos,
                             double vel,
                             double decel_per_ms,
                             const double *detents,
                             uint32_t count);

/* Evaluate shared-element hero geometry at scalar spring progress p. */
AmHeroRect am_anim_hero_eval(const AmHeroRect *from,
                             const AmHeroRect *to,
                             double progress);

/*
 * Scroll-linked / gesture-driven piecewise interpolation across monotonic
 * input_range[0..count-1] -> output_range[0..count-1] with CLAMP or EXTEND
 * extrapolation and optional ease shaping.
 */
double am_anim_interp(double x,
                      const double *input_range,
                      const double *output_range,
                      uint32_t count,
                      AmInterpExtrapolate mode,
                      AmEaseKind ease);

/* Convert a double value to saturated Q4 (x16) or Q8 (x256) signed int32. */
int32_t am_anim_to_fixed(double value, AmAnimValueFormat fmt);

/* ========================================================================= */
/* Stateful Slot Launch, Retargeting & 120 Hz Tick                           */
/* ========================================================================= */

/* Launch an analytical damped harmonic oscillator spring slot. */
AmAnimHandle am_anim_spring_start(AmAnimEngine *eng,
                                  uint32_t node_id,
                                  uint8_t prop_kind,
                                  uint8_t value_format,
                                  double pos,
                                  double vel,
                                  double target,
                                  AmSpringConfig cfg);

/*
 * Mid-flight interruptible retargeting: updates target while seamlessly
 * preserving instantaneous position AND velocity (zero discontinuity).
 */
bool am_anim_spring_retarget(AmAnimEngine *eng,
                             AmAnimHandle handle,
                             double new_target);

/* Retarget a spring slot with both a new target and updated spring config. */
bool am_anim_spring_retarget_ex(AmAnimEngine *eng,
                                AmAnimHandle handle,
                                double new_target,
                                AmSpringConfig new_cfg);

/* Launch an exponential friction fling decay slot (with optional bounce-back). */
AmAnimHandle am_anim_decay_start(AmAnimEngine *eng,
                                 uint32_t node_id,
                                 uint8_t prop_kind,
                                 uint8_t value_format,
                                 double pos,
                                 double vel,
                                 AmDecayConfig cfg);

/*
 * Project resting point onto detents[0..detent_count-1] and launch a
 * velocity-matched spring targeting the winning detent.
 */
AmAnimHandle am_anim_snap_detent(AmAnimEngine *eng,
                                 uint32_t node_id,
                                 uint8_t prop_kind,
                                 uint8_t value_format,
                                 double pos,
                                 double vel,
                                 double decel_per_ms,
                                 const double *detents,
                                 uint32_t detent_count,
                                 AmSpringConfig cfg,
                                 uint32_t *out_detent_idx);

/* Launch a shared-element hero transition driven by a single spring slot. */
AmAnimHandle am_anim_hero_start(AmAnimEngine *eng,
                                uint32_t node_id,
                                AmHeroRect from,
                                AmHeroRect to,
                                double initial_progress,
                                double initial_vel,
                                double target_progress,
                                AmSpringConfig cfg);

/* Mid-flight retarget a hero transition (e.g. drag-to-dismiss reversal). */
bool am_anim_hero_retarget(AmAnimEngine *eng,
                           AmAnimHandle handle,
                           double new_target_progress);

/* Evaluate the current interpolated AmHeroRect for an active hero slot. */
bool am_anim_hero_get_rect(const AmAnimEngine *eng,
                           AmAnimHandle handle,
                           AmHeroRect *out_rect);

/*
 * Advance all active animations by dt_us microseconds (e.g. 8333 for 120 Hz).
 * Writes updated (node_id, prop_kind, q4_or_q8_value) records into out[0..out_cap-1],
 * including the final exact target value on the frame a slot settles.
 * Returns the number of output entries written (or active slots ticked if out == NULL).
 */
uint32_t am_anim_tick(AmAnimEngine *eng,
                      uint32_t dt_us,
                      AmAnimOut *out,
                      uint32_t out_cap);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_ANIM_H */
