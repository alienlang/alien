/* Interruptible 120 Hz spring, fling and hero-transition engine. am_anim_abi.als implements it without an allocator,
 * libc or static state, over an engine record that the caller owns.
 *
 * Every record and array comes with its size in bytes, so pass sizeof. Speeds are in units per second, decay rates per
 * millisecond as in UIScrollView, and ticks in microseconds (8333 at 120 Hz). A flag result is 1 or 0.
 * The hidden am_anim_s_* slice ABI is not link-compatible with the former C engine. Only the scalar
 * am_anim_rubber_band and am_anim_project_resting entry points keep their old names and signatures. */
#ifndef ALIEN_TOUCH_ANIM_H
#define ALIEN_TOUCH_ANIM_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define AM_ANIM_MAX_SLOTS 64U
#define AM_ANIM_INVALID_SLOT 0xFFFFU
#define AM_ANIM_DECEL_NORMAL 0.998
#define AM_ANIM_DECEL_FAST 0.990
#define AM_ANIM_RUBBER_COEFF 0.55
/* Rest thresholds for position and speed. */
#define AM_ANIM_DEFAULT_POS_EPS 0.01
#define AM_ANIM_DEFAULT_VEL_EPS 0.01
#define AM_ANIM_HERO_POS_EPS 0.001
#define AM_ANIM_HERO_VEL_EPS 0.001

/* Fixed-point output: 1/16 for lengths and angles, 1/256 for opacity, scale and progress. */
typedef enum { AM_ANIM_FMT_Q4 = 0, AM_ANIM_FMT_Q8 = 1 } AmAnimValueFormat;

/* The AmPropId values of am_protocol.h, and targets that only animations have. */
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

typedef enum { AM_SPRING_SNAPPY = 0, AM_SPRING_BOUNCY = 1, AM_SPRING_GENTLE = 2, AM_SPRING_STIFF = 3 } AmSpringPreset;

/* A handle travels as slot | generation << 16 in one integer register. Native ABIs pass this struct that way, but
 * wasm32 passes it by address, so there a handle is the integer. */
#ifdef __wasm32__
typedef int64_t AmAnimHandle;
#else
typedef struct { uint16_t slot, generation; } AmAnimHandle;
#define AM_ANIM_INVALID_HANDLE ((AmAnimHandle){ AM_ANIM_INVALID_SLOT, 0U })
#endif

/* k > 0, c >= 0, m > 0 and rest thresholds >= 0. */
typedef struct { double stiffness, damping, mass, pos_eps, vel_eps; } AmSpringConfig;

typedef struct {
    double decel_per_ms;             /* in (0, 1) */
    double vel_eps;                  /* speed at rest */
    double min_bound, max_bound;
    double rubber_dim, rubber_coeff; /* viewport length and resistance past a bound */
    bool has_bounds;
    bool bounce_back;                /* stretch and spring back instead of stopping at a bound */
} AmDecayConfig;

typedef struct { float x, y, w, h, radius, opacity; } AmHeroRect;

typedef struct {
    uint32_t node_id;
    uint8_t prop_kind, value_format;
    uint8_t settled;                 /* 1 in the last record of an animation */
    uint8_t slot_index;
    int32_t value;
} AmAnimOut;

/* Hosts only test next_gen, which is 0 until am_anim_s_init. am_anim_abi.als describes the slots. */
typedef struct {
    uint64_t active_mask, total_ticks;
    uint32_t next_gen, active_count;
    uint64_t slots[AM_ANIM_MAX_SLOTS][14];
} AmAnimEngine;

#pragma GCC visibility push(hidden)
int64_t am_anim_s_init(AmAnimEngine *eng, int64_t eng_len);
int64_t am_anim_s_active_count(const AmAnimEngine *eng, int64_t eng_len);
int64_t am_anim_s_is_active(const AmAnimEngine *eng, int64_t eng_len, AmAnimHandle h);
int64_t am_anim_s_cancel(AmAnimEngine *eng, int64_t eng_len, AmAnimHandle h);
/* Either result pointer may be NULL. */
int64_t am_anim_s_get_state(const AmAnimEngine *eng, int64_t eng_len, AmAnimHandle h, double *pos, double *vel);

/* Preset writers return -1 and write nothing on a NULL or undersized output view. */
int64_t am_anim_s_spring_preset(int64_t preset, AmSpringConfig *cfg, int64_t cfg_len);
int64_t am_anim_s_decay_default(double decel_per_ms, AmDecayConfig *cfg, int64_t cfg_len);
double am_anim_rubber_band(double offset, double dim, double coeff);
/* Where a fling comes to rest, and the index of the detent nearest to that. */
double am_anim_project_resting(double pos, double vel, double decel_per_ms);
int64_t am_anim_s_pick_detent(double pos, double vel, double decel_per_ms, const double *detents, int64_t detents_len);
/* A valid output may overlap either input. Invalid inputs write a zero rect to a valid output. */
int64_t am_anim_s_hero_eval(const AmHeroRect *from, int64_t from_len, const AmHeroRect *to, int64_t to_len,
                          double progress, AmHeroRect *out, int64_t out_len);
int64_t am_anim_s_to_fixed(double value, int64_t value_format);

/* A start returns slot AM_ANIM_INVALID_SLOT, generation 0 if an argument is invalid or every slot is busy. */
AmAnimHandle am_anim_s_spring_start(AmAnimEngine *eng, int64_t eng_len, int64_t node_id, int64_t prop_kind,
                                  int64_t value_format, double pos, double vel, double target,
                                  const AmSpringConfig *cfg, int64_t cfg_len);
/* Position and speed carry over to the new target. */
int64_t am_anim_s_spring_retarget(AmAnimEngine *eng, int64_t eng_len, AmAnimHandle h, double target);
AmAnimHandle am_anim_s_decay_start(AmAnimEngine *eng, int64_t eng_len, int64_t node_id, int64_t prop_kind,
                                 int64_t value_format, double pos, double vel, const AmDecayConfig *cfg, int64_t cfg_len);
/* A spring to the picked detent, whose index goes to `index` unless that's NULL. */
AmAnimHandle am_anim_s_snap_detent(AmAnimEngine *eng, int64_t eng_len, int64_t node_id, int64_t prop_kind,
                                 int64_t value_format, double pos, double vel, double decel_per_ms,
                                 const double *detents, int64_t detents_len, const AmSpringConfig *cfg, int64_t cfg_len,
                                 uint32_t *index);
AmAnimHandle am_anim_s_hero_start(AmAnimEngine *eng, int64_t eng_len, int64_t node_id, const AmHeroRect *from,
                                int64_t from_len, const AmHeroRect *to, int64_t to_len, double progress, double vel,
                                double target, const AmSpringConfig *cfg, int64_t cfg_len);
int64_t am_anim_s_hero_get_rect(const AmAnimEngine *eng, int64_t eng_len, AmAnimHandle h, AmHeroRect *out, int64_t out_len);

/* Advance every animation and write one record each. Returns the number written, or the number of animations if `out`
 * is NULL. An animation that comes to rest without room for its record reports it on a later tick. */
int64_t am_anim_s_tick(AmAnimEngine *eng, int64_t eng_len, int64_t dt_us, AmAnimOut *out, int64_t out_len);
/* The same for a host that only starts springs, without linking the rest. It drops any fling or hero unrecorded. */
int64_t am_anim_s_tick_spring(AmAnimEngine *eng, int64_t eng_len, int64_t dt_us, AmAnimOut *out, int64_t out_len);
#pragma GCC visibility pop

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_ANIM_H */
