/* Checked scalar helpers for emitted C11 apps and the C adapters built on them. */
#ifndef ALIEN_TOUCH_MEM_H
#define ALIEN_TOUCH_MEM_H

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Two's complement without implementation-defined casts. Emitted C11 decodes fixnums and
 * combines operand bits through this, so it stays inline beside the checks around it. */
static inline int64_t am_u64_to_i64(uint64_t u) {
    if (u <= (uint64_t)INT64_MAX) return (int64_t)u;
    return -(int64_t)(~u) - 1;
}

/* Checked signed 59-bit I_MOB arithmetic. */
#define AM_I_MOB_MIN (-INT64_C(288230376151711744)) /* -2^58 */
#define AM_I_MOB_MAX ( INT64_C(288230376151711743)) /*  2^58 - 1 */

static inline bool am_i_mob_in_range(int64_t x) { return x >= AM_I_MOB_MIN && x <= AM_I_MOB_MAX; }

/* Checked operations whose result can leave the range are leaves of am_rt_leaf_s.als, which every build links
 * for the am_rt_* calls generated C11 already makes. An error leaves *out untouched: division and remainder
 * return -3 on a zero divisor, shifts -4 on a count outside 0..58, and an out-of-range operand or result is
 * -2, or false for multiplication. */
bool am_mob_mul(int64_t a, int64_t b, int64_t *out);
int am_mob_div_trunc(int64_t a, int64_t b, int64_t *out);
int am_mob_mod_trunc(int64_t a, int64_t b, int64_t *out);
int am_mob_shl(int64_t a, int64_t s, int64_t *out);
int am_mob_shr_arith(int64_t a, int64_t s, int64_t *out);
int am_mob_shr_log(int64_t a, int64_t s, int64_t *out);
static inline int64_t am_clamp_i64(int64_t x, int64_t lo, int64_t hi) {
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_MEM_H */
