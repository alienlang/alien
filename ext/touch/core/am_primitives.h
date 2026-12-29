/* Temporary UIKit, Wasm and C ABI-test compatibility. The implementation is Typed Alien-S. */
#ifndef AM_PRIMITIVES_H
#define AM_PRIMITIVES_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct { int64_t id, top, height; } AmPrimSection;
typedef struct { int64_t id, y; } AmPrimPinned;

typedef enum {
    AM_PRIM_DRAG, AM_PRIM_RELEASE, AM_PRIM_CANCEL, AM_PRIM_FINISH, AM_PRIM_SETTLED,
    AM_PRIM_OPEN, AM_PRIM_INSETS, AM_PRIM_RESET
} AmPrimEvent;
/* A nonnegative immediate: low three bits are the phase, upper bits the Q4 offset. */
typedef int64_t AmPrimGesture;

/* Pin the layouts and event codes still exposed by the compatibility ABI. */
#if defined(__STDC_VERSION__) && !defined(__cplusplus)
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_core_leaf_s requires a little-endian target"
#endif
#define AM_PRIM_PIN(S, f, off) (offsetof(S, f) == (off) && _Generic(((S *)0)->f, int64_t: 1, default: 0))
_Static_assert(sizeof(AmPrimSection) == 24U && AM_PRIM_PIN(AmPrimSection, id, 0U) &&
               AM_PRIM_PIN(AmPrimSection, top, 8U) && AM_PRIM_PIN(AmPrimSection, height, 16U) &&
               sizeof(AmPrimPinned) == 16U && AM_PRIM_PIN(AmPrimPinned, id, 0U) &&
               AM_PRIM_PIN(AmPrimPinned, y, 8U) && sizeof(AmPrimEvent) == 4U, "AmPrimSection/Pinned ABI drift");
_Static_assert(AM_PRIM_DRAG == 0 && AM_PRIM_RELEASE == 1 && AM_PRIM_CANCEL == 2 && AM_PRIM_FINISH == 3 &&
               AM_PRIM_SETTLED == 4 && AM_PRIM_OPEN == 5 && AM_PRIM_INSETS == 6 && AM_PRIM_RESET == 7,
               "AmPrimEvent codes");
#undef AM_PRIM_PIN
#endif

#ifdef __wasm__
AmPrimGesture am_prim_pull_step(AmPrimGesture, AmPrimEvent, int64_t);
AmPrimGesture am_prim_sheet_step(AmPrimGesture, AmPrimEvent, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, bool);
AmPrimGesture am_prim_swipe_step(AmPrimGesture, AmPrimEvent, int64_t, int64_t, int64_t);
#endif
#endif
