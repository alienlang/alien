/* bench/touch/bench_anim_120hz.c -- The timed ticks behind anim_bench.aln.
 *
 * A call from hosted Alien into C costs far more than a one-slot tick, so the loops that the clock
 * covers stay here and run exactly the engine calls and checksum work they always did. Seeding stays
 * too, because the spring, decay and hero starts take their configs by value; wrappers and layout
 * assertions for those structs would cost more C than the seeding itself, and keeping the structs
 * here means Alien touches no engine memory at all. The workspace is opaque and uninitialized, as
 * the stack buffers it replaces were. Counts, statistics and JSON are Alien. */
#define _POSIX_C_SOURCE 199309L
#include "am_anim.h"
#include <stdlib.h>
#include <time.h>

typedef struct {
    AmAnimEngine eng;
    AmAnimOut out[AM_ANIM_MAX_SLOTS];
    int64_t dt;
    uint64_t checksum;
} AnimBench;

AnimBench *anim_bench_new(void) { return malloc(sizeof(AnimBench)); }
void anim_bench_free(AnimBench *b) { free(b); }
int64_t anim_bench_max_slots(void) { return AM_ANIM_MAX_SLOTS; }
int64_t anim_bench_struct_bytes(void) { return (int64_t)sizeof(AmAnimEngine); }
int64_t anim_bench_dt(const AnimBench *b) { return b->dt; }
int64_t anim_bench_checksum(const AnimBench *b) { return (int64_t)b->checksum; }

/* Populate exactly `slot_count` active animations with a realistic mix. */
void anim_bench_seed(AnimBench *b, uint32_t slot_count, uint32_t phase) {
    AmAnimEngine *eng = &b->eng;
    am_anim_init(eng);
    AmHeroRect card = { 16.0f, 200.0f, 170.0f, 170.0f, 16.0f, 0.85f };
    AmHeroRect full = { 0.0f, 0.0f, 390.0f, 844.0f, 0.0f, 1.0f };
    const double detents[3] = { 100.0, 420.0, 780.0 };

    for (uint32_t i = 0U; i < slot_count; ++i) {
        uint32_t role = (slot_count == 1U) ? 0U : (i % 4U);
        double dir = ((phase + i) & 1U) ? 1.0 : -1.0;
        if (role == 0U || role == 1U) {
            /* Analytical spring (mix of under/stiff/bouncy/gentle). */
            AmSpringPreset pr = (AmSpringPreset)((i + phase) & 3U);
            am_anim_spring_start(eng, i + 1U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                 AM_ANIM_FMT_Q4, 0.0, 400.0 * dir,
                                 300.0 * dir, am_anim_spring_preset(pr));
        } else if (role == 2U) {
            /* Bounded fling decay with rubber-band bounce-back. */
            AmDecayConfig dc = am_anim_decay_default((i & 1U) ? AM_ANIM_DECEL_FAST
                                                              : AM_ANIM_DECEL_NORMAL);
            dc.has_bounds = true;
            dc.bounce_back = true;
            dc.min_bound = 0.0;
            dc.max_bound = 600.0;
            am_anim_decay_start(eng, 100U + i, AM_ANIM_PROP_SCROLL_Y_Q4,
                                AM_ANIM_FMT_Q4, 250.0, 2400.0 * dir, dc);
        } else if ((i & 4U) == 0U) {
            /* Velocity-projected detent snap spring. */
            am_anim_snap_detent(eng, 200U + i, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                AM_ANIM_FMT_Q4, 420.0, 900.0 * dir,
                                AM_ANIM_DECEL_NORMAL, detents, 3U,
                                am_anim_spring_preset(AM_SPRING_SNAPPY), NULL);
        } else {
            /* Shared-element hero transition spring. */
            AmSpringConfig hc = am_anim_spring_preset(AM_SPRING_SNAPPY);
            hc.pos_eps = AM_ANIM_HERO_POS_EPS;
            hc.vel_eps = AM_ANIM_HERO_VEL_EPS;
            am_anim_hero_start(eng, 300U + i, card, full, 0.0, 0.0, 1.0, hc);
        }
    }
}

/* One warm-up burst of 20 ticks, folding only the last record of each tick into the checksum. */
void anim_bench_warm(AnimBench *b) {
    uint64_t checksum = 0ULL;
    for (uint32_t f = 0U; f < 20U; ++f) {
        uint32_t n = am_anim_tick(&b->eng, 8333U, b->out, AM_ANIM_MAX_SLOTS);
        if (n > 0U) {
            checksum += (uint64_t)(uint32_t)b->out[n - 1U].value;
        }
    }
    b->checksum = checksum;
}

/* One measured burst. The clock covers 20 ticks and their checksums and nothing else. Returns -1
 * when either clock read fails or the interval can't be represented, with no usable interval. */
int64_t anim_bench_sample(AnimBench *b) {
    uint64_t checksum = 0ULL;
    struct timespec t0, t1;
    int r0 = clock_gettime(CLOCK_MONOTONIC, &t0);
    for (uint32_t f = 0U; f < 20U; ++f) {
        uint32_t n = am_anim_tick(&b->eng, 8333U, b->out, AM_ANIM_MAX_SLOTS);
        for (uint32_t i = 0U; i < n; ++i) {
            checksum += (uint64_t)(uint32_t)b->out[i].value;
        }
    }
    int r1 = clock_gettime(CLOCK_MONOTONIC, &t1);
    b->checksum = checksum;
    if (r0 != 0 || r1 != 0 || (uint64_t)t0.tv_nsec > 999999999U || (uint64_t)t1.tv_nsec > 999999999U) {
        b->dt = 0;
        return -1;
    }
    int64_t sec, nsec, scaled;
    if (__builtin_sub_overflow((int64_t)t1.tv_sec, (int64_t)t0.tv_sec, &sec) ||
        __builtin_sub_overflow((int64_t)t1.tv_nsec, (int64_t)t0.tv_nsec, &nsec) ||
        __builtin_mul_overflow(sec, (int64_t)1000000000, &scaled) ||
        __builtin_add_overflow(scaled, nsec, &b->dt)) {
        b->dt = 0;
        return -1;
    }
    return 0;
}
