/*
 * bench/touch/bench_anim_120hz.c -- 120 Hz micro-benchmark for
 * ext/touch/core/am_anim.{h,c} across 1, 16, and 64 simultaneous slots.
 *
 * Prints clean JSON stats: ns/tick, us/frame (mean & p99), and % of the
 * 8.333 ms (8333.33 us) 120 Hz frame budget.
 */
#define _POSIX_C_SOURCE 199309L

#include "am_anim.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_double(const void *a, const void *b) {
    double da = *(const double *)a;
    double db = *(const double *)b;
    if (da < db) {
        return -1;
    }
    if (da > db) {
        return 1;
    }
    return 0;
}

typedef struct {
    uint32_t slots;
    double mean_ns_per_frame;
    double mean_ns_per_slot;
    double mean_us_per_frame;
    double p50_us_per_frame;
    double p99_us_per_frame;
    double pct_120hz_budget;
    uint64_t checksum;
} BenchResult;

/* Populate exactly `slot_count` active animations with a realistic mix. */
static void seed_slots(AmAnimEngine *eng,
                       uint32_t slot_count,
                       AmAnimHandle *handles,
                       uint8_t *kinds,
                       uint32_t phase) {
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
            handles[i] = am_anim_spring_start(eng, i + 1U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                              AM_ANIM_FMT_Q4, 0.0, 400.0 * dir,
                                              300.0 * dir, am_anim_spring_preset(pr));
            kinds[i] = (uint8_t)AM_ANIM_SPRING;
        } else if (role == 2U) {
            /* Bounded fling decay with rubber-band bounce-back. */
            AmDecayConfig dc = am_anim_decay_default((i & 1U) ? AM_ANIM_DECEL_FAST
                                                              : AM_ANIM_DECEL_NORMAL);
            dc.has_bounds = true;
            dc.bounce_back = true;
            dc.min_bound = 0.0;
            dc.max_bound = 600.0;
            handles[i] = am_anim_decay_start(eng, 100U + i, AM_ANIM_PROP_SCROLL_Y_Q4,
                                             AM_ANIM_FMT_Q4, 250.0, 2400.0 * dir, dc);
            kinds[i] = (uint8_t)AM_ANIM_DECAY;
        } else if ((i & 4U) == 0U) {
            /* Velocity-projected detent snap spring. */
            handles[i] = am_anim_snap_detent(eng, 200U + i, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                             AM_ANIM_FMT_Q4, 420.0, 900.0 * dir,
                                             AM_ANIM_DECEL_NORMAL, detents, 3U,
                                             am_anim_spring_preset(AM_SPRING_SNAPPY), NULL);
            kinds[i] = (uint8_t)AM_ANIM_SPRING;
        } else {
            /* Shared-element hero transition spring. */
            AmSpringConfig hc = am_anim_spring_preset(AM_SPRING_SNAPPY);
            hc.pos_eps = AM_ANIM_HERO_POS_EPS;
            hc.vel_eps = AM_ANIM_HERO_VEL_EPS;
            handles[i] = am_anim_hero_start(eng, 300U + i, card, full, 0.0, 0.0, 1.0, hc);
            kinds[i] = (uint8_t)AM_ANIM_HERO;
        }
    }
}

static BenchResult run_scenario(uint32_t slot_count) {
    AmAnimEngine eng;
    AmAnimHandle handles[AM_ANIM_MAX_SLOTS];
    uint8_t kinds[AM_ANIM_MAX_SLOTS];
    AmAnimOut out[AM_ANIM_MAX_SLOTS];

    /* Run 20-frame bursts per reseed so all slots stay 100% active on every measured tick. */
    const uint32_t burst_frames = 20U;
    const uint32_t warmup_bursts = 200U;
    const uint32_t sample_bursts = 2000U;
    double sample_us[2000];
    uint64_t checksum = 0ULL;

    for (uint32_t b = 0U; b < warmup_bursts; ++b) {
        seed_slots(&eng, slot_count, handles, kinds, b);
        for (uint32_t f = 0U; f < burst_frames; ++f) {
            uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
            if (n > 0U) {
                checksum += (uint64_t)(uint32_t)out[n - 1U].value;
            }
        }
    }

    uint64_t total_ns = 0ULL;
    for (uint32_t b = 0U; b < sample_bursts; ++b) {
        seed_slots(&eng, slot_count, handles, kinds, b + warmup_bursts);
        uint64_t t0 = now_ns();
        for (uint32_t f = 0U; f < burst_frames; ++f) {
            uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
            for (uint32_t i = 0U; i < n; ++i) {
                checksum += (uint64_t)(uint32_t)out[i].value;
            }
        }
        uint64_t dt = now_ns() - t0;
        total_ns += dt;
        sample_us[b] = ((double)dt / (double)burst_frames) / 1000.0;
    }

    qsort(sample_us, sample_bursts, sizeof(double), cmp_double);

    BenchResult res;
    res.slots = slot_count;
    res.mean_ns_per_frame = (double)total_ns / (double)(sample_bursts * burst_frames);
    res.mean_ns_per_slot = res.mean_ns_per_frame / (double)slot_count;
    res.mean_us_per_frame = res.mean_ns_per_frame / 1000.0;
    res.p50_us_per_frame = sample_us[sample_bursts / 2U];
    res.p99_us_per_frame = sample_us[(sample_bursts * 99U) / 100U];
    res.pct_120hz_budget = (res.mean_us_per_frame / 8333.333333333334) * 100.0;
    res.checksum = checksum;
    return res;
}

int main(void) {
    const uint32_t counts[3] = { 1U, 16U, 64U };
    BenchResult results[3];
    for (int i = 0; i < 3; ++i) {
        results[i] = run_scenario(counts[i]);
    }

    printf("{\n");
    printf("  \"engine\": \"am_anim\",\n");
    printf("  \"max_slots\": %u,\n", AM_ANIM_MAX_SLOTS);
    printf("  \"struct_bytes\": %zu,\n", sizeof(AmAnimEngine));
    printf("  \"frame_budget_us_120hz\": 8333.33,\n");
    printf("  \"scenarios\": [\n");
    for (int i = 0; i < 3; ++i) {
        const BenchResult *r = &results[i];
        printf("    {\n");
        printf("      \"active_slots\": %u,\n", r->slots);
        printf("      \"mean_ns_per_frame\": %.2f,\n", r->mean_ns_per_frame);
        printf("      \"mean_ns_per_slot\": %.2f,\n", r->mean_ns_per_slot);
        printf("      \"mean_us_per_frame\": %.4f,\n", r->mean_us_per_frame);
        printf("      \"p50_us_per_frame\": %.4f,\n", r->p50_us_per_frame);
        printf("      \"p99_us_per_frame\": %.4f,\n", r->p99_us_per_frame);
        printf("      \"pct_120hz_budget\": %.5f,\n", r->pct_120hz_budget);
        printf("      \"checksum\": %llu\n", (unsigned long long)r->checksum);
        printf("    }%s\n", (i < 2) ? "," : "");
    }
    printf("  ]\n");
    printf("}\n");
    return 0;
}
