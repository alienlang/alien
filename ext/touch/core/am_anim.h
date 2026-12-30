/* Host declarations for the engine in am_anim_abi.als. Record and array lengths are in bytes. */
#ifndef ALIEN_TOUCH_ANIM_H
#define ALIEN_TOUCH_ANIM_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define AM_ANIM_MAX_SLOTS 64U
#define AM_ANIM_INVALID_SLOT 0xFFFFU
#define AM_ANIM_DEFAULT_POS_EPS 0.01
#define AM_ANIM_DEFAULT_VEL_EPS 0.01

/* Fixed-point output: 1/16 for lengths and angles, 1/256 for opacity, scale and progress. */
enum { AM_ANIM_FMT_Q4 = 0, AM_ANIM_FMT_Q8 = 1 };

/* Native callers pass slot | generation << 16 in one register; Wasm32 would pass the struct indirectly. */
#ifdef __wasm32__
typedef int64_t AmAnimHandle;
#else
typedef struct { uint16_t slot, generation; } AmAnimHandle;
#endif
typedef struct { double stiffness, damping, mass, pos_eps, vel_eps; } AmSpringConfig;
typedef struct { float x, y, w, h, radius, opacity; } AmHeroRect;

typedef struct {
    uint32_t node_id;
    uint8_t prop_kind, value_format;
    uint8_t settled;                 /* 1 in the last record of an animation */
    uint8_t slot_index;
    int32_t value;
} AmAnimOut;

typedef struct {
    uint64_t active_mask, total_ticks;
    uint32_t next_gen, active_count;
    uint64_t slots[AM_ANIM_MAX_SLOTS][14];
} AmAnimEngine;

#ifndef AM_ANIM_RECORDS_ONLY
#pragma GCC visibility push(hidden)
int64_t am_anim_s_init(AmAnimEngine *eng, int64_t eng_len);
int64_t am_anim_s_active_count(const AmAnimEngine *eng, int64_t eng_len);
int64_t am_anim_s_cancel(AmAnimEngine *eng, int64_t eng_len, AmAnimHandle h);
AmAnimHandle am_anim_s_spring_start(AmAnimEngine *eng, int64_t eng_len, int64_t node_id, int64_t prop_kind,
                                  int64_t value_format, double pos, double vel, double target,
                                  const AmSpringConfig *cfg, int64_t cfg_len);
int64_t am_anim_s_spring_retarget(AmAnimEngine *eng, int64_t eng_len, AmAnimHandle h, double target);
int64_t am_anim_s_tick(AmAnimEngine *eng, int64_t eng_len, int64_t dt_us, AmAnimOut *out, int64_t out_len);
#pragma GCC visibility pop
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_ANIM_H */
