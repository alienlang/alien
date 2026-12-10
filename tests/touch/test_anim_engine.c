/*
 * tests/touch/test_anim_engine.c -- Comprehensive C11 + UBSan verification
 * suite for ext/touch/core/am_anim.{h,c}.
 */
#include "am_anim.h"

#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int g_fails = 0;

static void check_cond(int ok, const char *name) {
    if (!ok) {
        fprintf(stderr, "[FAIL] %s\n", name);
        g_fails += 1;
    }
}

static void check_near(double got, double want, double tol, const char *name) {
    if (!isfinite(got) || fabs(got - want) > tol) {
        fprintf(stderr, "[FAIL] %s: got=%.12g want=%.12g tol=%.3g\n",
                name, got, want, tol);
        g_fails += 1;
    }
}

/* Independent fine-step RK4 reference integrator for m*x'' + c*x' + k*x = 0. */
static void rk4_spring_ref(double *io_pos,
                           double *io_vel,
                           double target,
                           double k,
                           double c,
                           double m,
                           double total_dt_s,
                           int steps) {
    double h = total_dt_s / (double)steps;
    double x = *io_pos - target;
    double v = *io_vel;
    for (int i = 0; i < steps; ++i) {
        double k1x = v;
        double k1v = (-c * v - k * x) / m;

        double x2 = x + 0.5 * h * k1x;
        double v2 = v + 0.5 * h * k1v;
        double k2x = v2;
        double k2v = (-c * v2 - k * x2) / m;

        double x3 = x + 0.5 * h * k2x;
        double v3 = v + 0.5 * h * k2v;
        double k3x = v3;
        double k3v = (-c * v3 - k * x3) / m;

        double x4 = x + h * k3x;
        double v4 = v + h * k3v;
        double k4x = v4;
        double k4v = (-c * v4 - k * x4) / m;

        x += (h / 6.0) * (k1x + 2.0 * k2x + 2.0 * k3x + k4x);
        v += (h / 6.0) * (k1v + 2.0 * k2v + 2.0 * k3v + k4v);
    }
    *io_pos = target + x;
    *io_vel = v;
}

static void test_struct_layout(void) {
    check_cond(sizeof(AmAnimEngine) <= 8192U, "sizeof(AmAnimEngine) <= 8192");
    AmAnimEngine eng;
    am_anim_init(&eng);
    check_cond(am_anim_active_count(&eng) == 0U, "init active_count == 0");
    AmAnimOut out[AM_ANIM_MAX_SLOTS];
    check_cond(am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS) == 0U, "empty tick == 0");
}

static void test_spring_regimes_and_presets(void) {
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmAnimOut out[AM_ANIM_MAX_SLOTS];

    /* 1. Under-damped spring (BOUNCY: k=300, c=16, m=1, zeta~=0.462) vs RK4. */
    AmSpringConfig bouncy = am_anim_spring_preset(AM_SPRING_BOUNCY);
    AmAnimHandle hb = am_anim_spring_start(&eng, 1U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                           AM_ANIM_FMT_Q4, 0.0, 0.0, 200.0, bouncy);
    check_cond(am_anim_handle_valid(hb), "bouncy handle valid");

    double ref_pos = 0.0;
    double ref_vel = 0.0;
    double max_pos = 0.0;
    for (int f = 0; f < 60; ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        rk4_spring_ref(&ref_pos, &ref_vel, 200.0, bouncy.stiffness, bouncy.damping,
                       bouncy.mass, 0.008333, 50);
        double p = 0.0, v = 0.0;
        if (am_anim_get_state(&eng, hb, &p, &v)) {
            if (p > max_pos) {
                max_pos = p;
            }
            check_near(p, ref_pos, 1e-6, "under-damped pos matches RK4");
            check_near(v, ref_vel, 1e-4, "under-damped vel matches RK4");
        }
    }
    check_cond(max_pos > 220.0, "under-damped bouncy spring overshoots target");
    for (int f = 0; f < 400 && am_anim_is_active(&eng, hb); ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    }
    check_cond(!am_anim_is_active(&eng, hb), "under-damped settles within 460 frames");

    /* 2. Critically damped spring (k=400, c=40, m=1, w0=20, zeta=1.0). */
    AmSpringConfig crit = { 400.0, 40.0, 1.0, 0.001, 0.001 };
    AmAnimHandle hc = am_anim_spring_start(&eng, 2U, AM_ANIM_PROP_TRANSLATE_X_Q4,
                                           AM_ANIM_FMT_Q4, 0.0, 0.0, 150.0, crit);
    check_cond(am_anim_handle_valid(hc), "critical handle valid");
    int crit_overshoot = 0;
    double prev_p = -1.0;
    double t_acc = 0.0;
    for (int f = 1; f <= 200 && am_anim_is_active(&eng, hc); ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        t_acc += 0.008333;
        double p = 0.0, v = 0.0;
        if (am_anim_get_state(&eng, hc, &p, &v)) {
            double x0 = -150.0;
            double w0 = 20.0;
            double want_p = 150.0 + (x0 + (w0 * x0) * t_acc) * exp(-w0 * t_acc);
            check_near(p, want_p, 1e-9, "critical exact closed-form match");
            if (p > 150.0 + 1e-9) {
                crit_overshoot = 1;
            }
            check_cond(p >= prev_p - 1e-9, "critical monotonic approach");
            prev_p = p;
        }
    }
    check_cond(!crit_overshoot, "critically damped has zero overshoot");
    check_cond(!am_anim_is_active(&eng, hc), "critically damped settles cleanly");

    /* 3. Over-damped spring (k=100, c=40, m=1, w0=10, zeta=2.0). */
    AmSpringConfig over = { 100.0, 40.0, 1.0, 0.01, 0.01 };
    AmAnimHandle ho = am_anim_spring_start(&eng, 3U, AM_ANIM_PROP_TRANSLATE_X_Q4,
                                           AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, over);
    check_cond(am_anim_handle_valid(ho), "over-damped handle valid");
    ref_pos = 0.0;
    ref_vel = 0.0;
    int over_overshoot = 0;
    for (int f = 0; f < 400 && am_anim_is_active(&eng, ho); ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        rk4_spring_ref(&ref_pos, &ref_vel, 100.0, over.stiffness, over.damping,
                       over.mass, 0.008333, 40);
        double p = 0.0, v = 0.0;
        if (am_anim_get_state(&eng, ho, &p, &v)) {
            check_near(p, ref_pos, 1e-6, "over-damped pos matches RK4");
            if (p > 100.0 + 1e-9) {
                over_overshoot = 1;
            }
        }
    }
    check_cond(!over_overshoot, "over-damped has zero overshoot");
    for (int f = 0; f < 600 && am_anim_is_active(&eng, ho); ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    }
    check_cond(!am_anim_is_active(&eng, ho), "over-damped settles within 1000 frames");

    /* 4. All presets converge and STIFF settles faster than GENTLE. */
    int settle_frames[4] = { 0, 0, 0, 0 };
    AmSpringPreset presets[4] = {
        AM_SPRING_SNAPPY, AM_SPRING_BOUNCY, AM_SPRING_GENTLE, AM_SPRING_STIFF
    };
    for (int i = 0; i < 4; ++i) {
        AmSpringConfig cfg = am_anim_spring_preset(presets[i]);
        AmAnimHandle h = am_anim_spring_start(&eng, (uint32_t)(10 + i),
                                              AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                              AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, cfg);
        int frames = 0;
        int32_t final_q4 = 0;
        while (am_anim_is_active(&eng, h) && frames < 1000) {
            uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
            if (n > 0U) {
                final_q4 = out[0].value;
            }
            frames += 1;
        }
        check_cond(!am_anim_is_active(&eng, h), "preset converges within 1000 frames");
        check_cond(final_q4 == 1600, "preset emits exact target Q4 (100 * 16 = 1600)");
        settle_frames[i] = frames;
    }
    check_cond(settle_frames[3] < settle_frames[2], "STIFF settles faster than GENTLE");
}

static void test_midflight_retarget(void) {
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmAnimOut out[AM_ANIM_MAX_SLOTS];

    AmSpringConfig snappy = am_anim_spring_preset(AM_SPRING_SNAPPY);
    AmAnimHandle h = am_anim_spring_start(&eng, 42U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                          AM_ANIM_FMT_Q4, 0.0, 0.0, 300.0, snappy);
    for (int f = 0; f < 10; ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    }

    double p_before = 0.0, v_before = 0.0;
    check_cond(am_anim_get_state(&eng, h, &p_before, &v_before), "state before retarget");
    check_cond(p_before > 50.0 && p_before < 280.0, "mid-flight position in (50, 280)");
    check_cond(v_before > 300.0, "substantial positive velocity mid-flight");

    /* Retarget back to 0.0 mid-flight! */
    check_cond(am_anim_spring_retarget(&eng, h, 0.0), "retarget succeeds");

    double p_after = 0.0, v_after = 0.0;
    check_cond(am_anim_get_state(&eng, h, &p_after, &v_after), "state right after retarget");
    check_near(p_after, p_before, 0.0, "ZERO position discontinuity on retarget");
    check_near(v_after, v_before, 0.0, "ZERO velocity discontinuity on retarget");

    /* Next frame continues forward slightly on positive momentum (smooth arc, no teleport). */
    am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    double p_next = 0.0, v_next = 0.0;
    check_cond(am_anim_get_state(&eng, h, &p_next, &v_next), "state 1 frame after retarget");
    check_cond(p_next > p_before, "momentum carries position forward smoothly before reversing");
    check_cond(v_next < v_before, "spring decelerates velocity toward new target 0");

    /* Retarget again with new config mid-flight, then settle at 120.0. */
    AmSpringConfig stiff = am_anim_spring_preset(AM_SPRING_STIFF);
    check_cond(am_anim_spring_retarget_ex(&eng, h, 120.0, stiff), "retarget_ex succeeds");
    int32_t final_q4 = 0;
    for (int f = 0; f < 500 && am_anim_is_active(&eng, h); ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        if (n > 0U) {
            final_q4 = out[0].value;
        }
    }
    check_cond(!am_anim_is_active(&eng, h), "retargeted spring settles cleanly");
    check_cond(final_q4 == 1920, "retargeted spring lands exactly on 120.0 (Q4=1920)");
}

static void test_decay_and_rubber_band(void) {
    /* Rubber-band mathematical invariants. */
    check_near(am_anim_rubber_band(0.0, 400.0, 0.55), 0.0, 0.0, "rubber_band(0) == 0");
    double pts[] = { 1.0, 15.0, 80.0, 250.0, 1000.0, 100000.0 };
    double prev = 0.0;
    for (size_t i = 0; i < sizeof(pts) / sizeof(pts[0]); ++i) {
        double pos = am_anim_rubber_band(pts[i], 400.0, 0.55);
        double neg = am_anim_rubber_band(-pts[i], 400.0, 0.55);
        check_near(pos + neg, 0.0, 1e-12, "rubber_band odd symmetry");
        check_cond(pos > prev, "rubber_band strictly monotonic");
        check_cond(pos < 400.0, "rubber_band strictly bounded by dim");
        prev = pos;
    }
    double slope = am_anim_rubber_band(1e-6, 400.0, 0.55) / 1e-6;
    check_near(slope, 0.55, 1e-5, "rubber_band initial slope == coeff");

    /* Unbounded iOS normal (0.998) & fast (0.990) decay vs analytical projection. */
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmAnimOut out[AM_ANIM_MAX_SLOTS];

    double decels[2] = { AM_ANIM_DECEL_NORMAL, AM_ANIM_DECEL_FAST };
    for (int d = 0; d < 2; ++d) {
        AmDecayConfig cfg = am_anim_decay_default(decels[d]);
        cfg.vel_eps = 0.05;
        double p0 = 50.0;
        double v0 = 1500.0;
        double expected_rest = am_anim_project_resting(p0, v0, decels[d]);
        double want_rest = p0 + (v0 / 1000.0) / (-log(decels[d]));
        check_near(expected_rest, want_rest, 1e-9, "project_resting matches libm -log(decel)");

        AmAnimHandle h = am_anim_decay_start(&eng, (uint32_t)(100 + d),
                                             AM_ANIM_PROP_SCROLL_Y_Q4,
                                             AM_ANIM_FMT_Q4, p0, v0, cfg);
        /* Verify 1-frame velocity matches v0 * decel^(8.333). */
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        double p1 = 0.0, v1 = 0.0;
        check_cond(am_anim_get_state(&eng, h, &p1, &v1), "decay state after 1 frame");
        check_near(v1, v0 * pow(decels[d], 8.333), 1e-8, "decay velocity matches pow(decel, dt_ms)");

        int32_t final_q4 = 0;
        for (int f = 0; f < 1500 && am_anim_is_active(&eng, h); ++f) {
            uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
            if (n > 0U) {
                final_q4 = out[0].value;
            }
        }
        check_cond(!am_anim_is_active(&eng, h), "unbounded decay settles");
        check_near((double)final_q4 / 16.0, expected_rest, 0.25, "decay rests at projected point");
    }

    /* Bounded decay with rubber-band overscroll + automatic bounce-back. */
    AmDecayConfig bcfg = am_anim_decay_default(AM_ANIM_DECEL_NORMAL);
    bcfg.has_bounds = true;
    bcfg.bounce_back = true;
    bcfg.min_bound = 0.0;
    bcfg.max_bound = 500.0;
    bcfg.rubber_dim = 300.0;
    bcfg.rubber_coeff = AM_ANIM_RUBBER_COEFF;
    bcfg.vel_eps = 0.5;

    AmAnimHandle h_hi = am_anim_decay_start(&eng, 110U, AM_ANIM_PROP_SCROLL_Y_Q4,
                                            AM_ANIM_FMT_Q4, 420.0, 4000.0, bcfg);
    int32_t peak_q4 = 0;
    int32_t end_q4 = 0;
    for (int f = 0; f < 600 && am_anim_is_active(&eng, h_hi); ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        if (n > 0U) {
            if (out[0].value > peak_q4) {
                peak_q4 = out[0].value;
            }
            end_q4 = out[0].value;
        }
    }
    check_cond(!am_anim_is_active(&eng, h_hi), "high overscroll bounce-back settles");
    check_cond(peak_q4 > 500 * 16, "fling overshoots max_bound into rubber-band zone");
    check_cond(peak_q4 < (500 + 300) * 16, "rubber-band caps overscroll strictly below max + dim");
    check_cond(end_q4 == 500 * 16, "bounce-back returns exactly to max_bound (500.0)");

    /* Release from negative overscroll below min_bound -> bounces back to 0. */
    AmAnimHandle h_lo = am_anim_decay_start(&eng, 111U, AM_ANIM_PROP_SCROLL_Y_Q4,
                                            AM_ANIM_FMT_Q4, -140.0, -300.0, bcfg);
    int32_t min_q4 = 0;
    for (int f = 0; f < 600 && am_anim_is_active(&eng, h_lo); ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        if (n > 0U) {
            if (out[0].value < min_q4) {
                min_q4 = out[0].value;
            }
            end_q4 = out[0].value;
        }
    }
    check_cond(!am_anim_is_active(&eng, h_lo), "low overscroll bounce-back settles");
    check_cond(min_q4 > -300 * 16, "negative rubber-band stays above -dim");
    check_cond(end_q4 == 0, "low bounce-back returns exactly to min_bound (0.0)");

    /* Hard clamp mode stops immediately at bound. */
    bcfg.bounce_back = false;
    AmAnimHandle h_clamp = am_anim_decay_start(&eng, 112U, AM_ANIM_PROP_SCROLL_Y_Q4,
                                               AM_ANIM_FMT_Q4, 495.0, 3000.0, bcfg);
    am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    check_cond(!am_anim_is_active(&eng, h_clamp), "hard clamp settles immediately on crossing");
    check_cond(out[0].value == 500 * 16 && out[0].settled == 1U, "hard clamp emits exact bound");
}

static void test_detent_snap(void) {
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmAnimOut out[AM_ANIM_MAX_SLOTS];

    const double detents[3] = { 100.0, 420.0, 780.0 };
    AmSpringConfig cfg = am_anim_spring_preset(AM_SPRING_SNAPPY);
    uint32_t idx = 99U;

    /* Strong upward flick from middle detent -> snaps to top detent (0 -> 100.0). */
    AmAnimHandle h0 = am_anim_snap_detent(&eng, 200U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                          AM_ANIM_FMT_Q4, 420.0, -1200.0,
                                          AM_ANIM_DECEL_NORMAL, detents, 3U, cfg, &idx);
    check_cond(am_anim_handle_valid(h0) && idx == 0U, "upward flick picks detent 0");
    double p = 0.0, v = 0.0;
    am_anim_get_state(&eng, h0, &p, &v);
    check_near(p, 420.0, 0.0, "detent spring preserves initial pos");
    check_near(v, -1200.0, 0.0, "detent spring preserves initial velocity");

    /* Strong downward flick -> snaps to bottom detent (2 -> 780.0). */
    AmAnimHandle h2 = am_anim_snap_detent(&eng, 201U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                          AM_ANIM_FMT_Q4, 420.0, 1200.0,
                                          AM_ANIM_DECEL_NORMAL, detents, 3U, cfg, &idx);
    check_cond(am_anim_handle_valid(h2) && idx == 2U, "downward flick picks detent 2");

    /* Gentle nudge -> stays on middle detent (1 -> 420.0). */
    AmAnimHandle h1 = am_anim_snap_detent(&eng, 202U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                          AM_ANIM_FMT_Q4, 420.0, 60.0,
                                          AM_ANIM_DECEL_NORMAL, detents, 3U, cfg, &idx);
    check_cond(am_anim_handle_valid(h1) && idx == 1U, "gentle nudge stays on detent 1");

    int32_t last_val[3] = { 0, 0, 0 };
    for (int f = 0; f < 500 && am_anim_active_count(&eng) > 0U; ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        for (uint32_t i = 0U; i < n; ++i) {
            last_val[out[i].node_id - 200U] = out[i].value;
        }
    }
    check_cond(am_anim_active_count(&eng) == 0U, "all detent springs settle");
    check_cond(last_val[0] == 100 * 16, "detent 0 settles at 100.0");
    check_cond(last_val[1] == 780 * 16, "detent 2 settles at 780.0");
    check_cond(last_val[2] == 420 * 16, "detent 1 settles at 420.0");
}

static void test_hero_transition(void) {
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmAnimOut out[AM_ANIM_MAX_SLOTS];

    AmHeroRect card = { 16.0f, 220.0f, 170.0f, 170.0f, 16.0f, 0.85f };
    AmHeroRect full = { 0.0f, 0.0f, 390.0f, 844.0f, 0.0f, 1.0f };

    /* Direct eval checks including overshoot clamping. */
    AmHeroRect mid = am_anim_hero_eval(&card, &full, 0.5);
    check_near(mid.x, 8.0, 1e-4, "hero midpoint x");
    check_near(mid.y, 110.0, 1e-4, "hero midpoint y");
    check_near(mid.w, 280.0, 1e-4, "hero midpoint w");
    check_near(mid.h, 507.0, 1e-4, "hero midpoint h");
    check_near(mid.radius, 8.0, 1e-4, "hero midpoint radius");
    check_near(mid.opacity, 0.925, 1e-4, "hero midpoint opacity");

    AmHeroRect over = am_anim_hero_eval(&card, &full, 1.2);
    check_cond(over.opacity <= 1.0f && over.opacity >= 0.0f, "hero overshoot clamps opacity");
    check_cond(over.radius >= 0.0f, "hero overshoot clamps radius >= 0");

    /* Interruptible photo-card -> lightbox -> drag-to-dismiss reversal. */
    AmSpringConfig cfg = am_anim_spring_preset(AM_SPRING_SNAPPY);
    cfg.pos_eps = AM_ANIM_HERO_POS_EPS;
    cfg.vel_eps = AM_ANIM_HERO_VEL_EPS;

    AmAnimHandle hh = am_anim_hero_start(&eng, 300U, card, full, 0.0, 0.0, 1.0, cfg);
    check_cond(am_anim_handle_valid(hh), "hero handle valid");

    for (int f = 0; f < 10; ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    }
    double p_mid = 0.0, v_mid = 0.0;
    AmHeroRect r_mid;
    check_cond(am_anim_get_state(&eng, hh, &p_mid, &v_mid), "hero state mid-open");
    check_cond(am_anim_hero_get_rect(&eng, hh, &r_mid), "hero rect mid-open");
    check_cond(p_mid > 0.2 && p_mid < 0.95 && v_mid > 0.5, "hero actively expanding");
    check_cond(r_mid.w > card.w && r_mid.w < full.w, "hero rect smoothly between card & full");

    /* User interrupts mid-flight and drags to dismiss back to card (target = 0.0). */
    check_cond(am_anim_hero_retarget(&eng, hh, 0.0), "hero retarget back to 0");
    double p_chk = 0.0, v_chk = 0.0;
    am_anim_get_state(&eng, hh, &p_chk, &v_chk);
    check_near(p_chk, p_mid, 0.0, "hero retarget preserves progress");
    check_near(v_chk, v_mid, 0.0, "hero retarget preserves velocity");

    int32_t final_q8 = -1;
    for (int f = 0; f < 500 && am_anim_is_active(&eng, hh); ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        if (n > 0U) {
            final_q8 = out[0].value;
        }
    }
    check_cond(!am_anim_is_active(&eng, hh), "hero dismiss settles cleanly");
    check_cond(final_q8 == 0, "hero dismiss settles at exact Q8 progress 0");
}

static void test_piecewise_interp(void) {
    const double in_k[3] = { 0.0, 100.0, 250.0 };
    const double out_k[3] = { 120.0, 64.0, 48.0 };

    /* CLAMP vs EXTEND. */
    check_near(am_anim_interp(-50.0, in_k, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_LINEAR),
               120.0, 1e-12, "interp CLAMP below");
    check_near(am_anim_interp(400.0, in_k, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_LINEAR),
               48.0, 1e-12, "interp CLAMP above");
    check_near(am_anim_interp(-50.0, in_k, out_k, 3U, AM_INTERP_EXTEND, AM_EASE_LINEAR),
               148.0, 1e-12, "interp EXTEND below");
    check_near(am_anim_interp(400.0, in_k, out_k, 3U, AM_INTERP_EXTEND, AM_EASE_LINEAR),
               32.0, 1e-12, "interp EXTEND above");

    /* Interior keyframes & midpoint easing. */
    check_near(am_anim_interp(50.0, in_k, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_LINEAR),
               92.0, 1e-12, "interp linear midpoint");
    check_near(am_anim_interp(50.0, in_k, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_IN_OUT_CUBIC),
               92.0, 1e-12, "interp cubic in-out symmetric at 0.5");
    check_near(am_anim_interp(50.0, in_k, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_IN_OUT_QUAD),
               92.0, 1e-12, "interp quad in-out symmetric at 0.5");
    check_near(am_anim_interp(25.0, in_k, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_IN_OUT_CUBIC),
               120.0 + (64.0 - 120.0) * (4.0 * 0.25 * 0.25 * 0.25), 1e-12,
               "interp cubic in-out at 0.25");
    check_near(am_anim_interp(50.0, in_k, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_OUT_CUBIC),
               120.0 + (64.0 - 120.0) * 0.875, 1e-12, "interp out-cubic at 0.5");

    /* Non-monotonic input rejected cleanly. */
    const double bad_in[3] = { 0.0, 200.0, 100.0 };
    check_near(am_anim_interp(50.0, bad_in, out_k, 3U, AM_INTERP_CLAMP, AM_EASE_LINEAR),
               0.0, 1e-12, "non-monotonic keyframes return 0.0");
}

static void test_full_64_slots_1000_frames(void) {
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmAnimOut out[AM_ANIM_MAX_SLOTS];

    const double detents[3] = { 0.0, 250.0, 600.0 };
    AmHeroRect card = { 12.0f, 120.0f, 160.0f, 160.0f, 12.0f, 0.9f };
    AmHeroRect full = { 0.0f, 0.0f, 390.0f, 844.0f, 0.0f, 1.0f };

    for (uint32_t i = 0U; i < 24U; ++i) {
        AmSpringPreset pr = (AmSpringPreset)(i & 3U);
        AmAnimHandle h = am_anim_spring_start(&eng, i + 1U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                              AM_ANIM_FMT_Q4, 0.0, (double)(i * 15U),
                                              100.0 + (double)i * 8.0,
                                              am_anim_spring_preset(pr));
        check_cond(am_anim_handle_valid(h), "64-slot spring alloc");
    }
    for (uint32_t i = 0U; i < 20U; ++i) {
        AmDecayConfig dc = am_anim_decay_default((i & 1U) ? AM_ANIM_DECEL_FAST
                                                          : AM_ANIM_DECEL_NORMAL);
        dc.has_bounds = (i >= 10U);
        dc.bounce_back = true;
        dc.min_bound = 0.0;
        dc.max_bound = 800.0;
        dc.vel_eps = 2.0;
        AmAnimHandle h = am_anim_decay_start(&eng, 100U + i, AM_ANIM_PROP_SCROLL_Y_Q4,
                                             AM_ANIM_FMT_Q4, 200.0, 600.0 + (double)i * 60.0, dc);
        check_cond(am_anim_handle_valid(h), "64-slot decay alloc");
    }
    for (uint32_t i = 0U; i < 10U; ++i) {
        AmAnimHandle h = am_anim_snap_detent(&eng, 200U + i, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                             AM_ANIM_FMT_Q4, 250.0, -500.0 + (double)i * 150.0,
                                             AM_ANIM_DECEL_NORMAL, detents, 3U,
                                             am_anim_spring_preset(AM_SPRING_SNAPPY), NULL);
        check_cond(am_anim_handle_valid(h), "64-slot detent alloc");
    }
    for (uint32_t i = 0U; i < 10U; ++i) {
        AmSpringConfig hc = am_anim_spring_preset(AM_SPRING_SNAPPY);
        hc.pos_eps = AM_ANIM_HERO_POS_EPS;
        hc.vel_eps = AM_ANIM_HERO_VEL_EPS;
        AmAnimHandle h = am_anim_hero_start(&eng, 300U + i, card, full, 0.0, 0.0, 1.0, hc);
        check_cond(am_anim_handle_valid(h), "64-slot hero alloc");
    }

    check_cond(am_anim_active_count(&eng) == AM_ANIM_MAX_SLOTS, "all 64 slots active");

    /* 65th allocation must fail safely. */
    AmAnimHandle overflow = am_anim_spring_start(&eng, 999U, AM_ANIM_PROP_OPACITY_Q8,
                                                 AM_ANIM_FMT_Q8, 0.0, 0.0, 1.0,
                                                 am_anim_spring_preset(AM_SPRING_SNAPPY));
    check_cond(!am_anim_handle_valid(overflow), "65th slot cleanly rejected");
    check_cond(am_anim_active_count(&eng) == AM_ANIM_MAX_SLOTS, "active count stays 64");

    /* Simulate 1000 frames at 120 Hz (8.33 seconds). */
    uint32_t total_settled = 0U;
    for (int f = 0; f < 1000; ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        for (uint32_t i = 0U; i < n; ++i) {
            if (out[i].settled) {
                total_settled += 1U;
            }
        }
    }
    check_cond(am_anim_active_count(&eng) == 0U, "all 64 slots settled within 1000 frames");
    check_cond(total_settled == AM_ANIM_MAX_SLOTS, "every slot emitted exact 1 settled event");
    check_cond(am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS) == 0U, "post-settle tick == 0");
}

static void test_slot_reuse_and_hardening(void) {
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmAnimOut out[AM_ANIM_MAX_SLOTS];
    AmSpringConfig cfg = am_anim_spring_preset(AM_SPRING_SNAPPY);

    /* Stale handle cannot affect reused slot. */
    AmAnimHandle h1 = am_anim_spring_start(&eng, 1U, AM_ANIM_PROP_TRANSLATE_X_Q4,
                                           AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, cfg);
    check_cond(am_anim_cancel(&eng, h1), "cancel h1 succeeds");
    check_cond(!am_anim_cancel(&eng, h1), "double cancel fails");

    AmAnimHandle h2 = am_anim_spring_start(&eng, 2U, AM_ANIM_PROP_TRANSLATE_X_Q4,
                                           AM_ANIM_FMT_Q4, 10.0, 0.0, 500.0, cfg);
    check_cond(h2.slot == h1.slot && h2.generation != h1.generation,
               "reused slot bumps generation");
    check_cond(!am_anim_is_active(&eng, h1), "stale handle inactive");
    check_cond(!am_anim_spring_retarget(&eng, h1, -999.0), "stale handle cannot retarget");
    check_cond(!am_anim_cancel(&eng, h1), "stale handle cannot cancel reused slot");
    check_cond(am_anim_is_active(&eng, h2), "live handle unaffected by stale ops");

    /* 500 allocate/cancel churn cycles. */
    for (int i = 0; i < 500; ++i) {
        AmAnimHandle h = am_anim_spring_start(&eng, (uint32_t)i, AM_ANIM_PROP_SCALE_Q8,
                                              AM_ANIM_FMT_Q8, 1.0, 0.0, 2.0, cfg);
        check_cond(am_anim_handle_valid(h), "churn alloc valid");
        check_cond(am_anim_cancel(&eng, h), "churn cancel valid");
    }
    am_anim_cancel(&eng, h2);
    check_cond(am_anim_active_count(&eng) == 0U, "zero slots after churn");

    /* NaN / Inf / extreme dt / NULL / overflow hardening. */
    double nan_v = (double)NAN;
    double inf_v = (double)INFINITY;
    check_cond(!am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, nan_v, 0.0, 10.0, cfg)),
               "NaN pos rejected");
    check_cond(!am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, 0.0, inf_v, 10.0, cfg)),
               "Inf vel rejected");
    check_cond(!am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, 0.0, 0.0, -inf_v, cfg)),
               "-Inf target rejected");
    AmSpringConfig bad_cfg = { -10.0, 5.0, 1.0, 0.01, 0.01 };
    check_cond(!am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, 0.0, 0.0, 10.0, bad_cfg)),
               "negative stiffness rejected");
    AmDecayConfig bad_dec = am_anim_decay_default(AM_ANIM_DECEL_NORMAL);
    bad_dec.decel_per_ms = 1.0;
    check_cond(!am_anim_handle_valid(am_anim_decay_start(&eng, 1U, 0U, 0U, 0.0, 100.0, bad_dec)),
               "decel == 1.0 rejected");

    check_near(am_anim_rubber_band(nan_v, 400.0, 0.55), 0.0, 0.0, "NaN rubber_band -> 0");
    check_near(am_anim_rubber_band(100.0, 0.0, 0.55), 0.0, 0.0, "dim=0 rubber_band -> 0");
    check_near(am_anim_project_resting(10.0, inf_v, 0.998), 10.0, 0.0, "Inf vel project -> pos");
    check_cond(am_anim_to_fixed(nan_v, AM_ANIM_FMT_Q4) == 0, "NaN to_fixed -> 0");
    check_cond(am_anim_to_fixed(1e30, AM_ANIM_FMT_Q4) == 2147483520, "huge + to_fixed saturates");
    check_cond(am_anim_to_fixed(-1e30, AM_ANIM_FMT_Q8) == -2147483520, "huge - to_fixed saturates");

    /* dt_us == 0 and dt_us == UINT32_MAX (app resume). */
    AmAnimHandle h_dt = am_anim_spring_start(&eng, 50U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                             AM_ANIM_FMT_Q4, 10.0, 25.0, 200.0, cfg);
    check_cond(am_anim_handle_valid(h_dt), "dt test handle valid");
    check_cond(am_anim_tick(&eng, 0U, out, AM_ANIM_MAX_SLOTS) == 1U, "dt=0 emits current pos");
    check_cond(out[0].value == 160 && out[0].settled == 0U, "dt=0 preserves pos=10.0");
    check_cond(am_anim_tick(&eng, UINT32_MAX, out, AM_ANIM_MAX_SLOTS) == 1U,
               "dt=UINT32_MAX ticks cleanly");
    check_cond(out[0].value == 3200 && out[0].settled == 1U,
               "dt=UINT32_MAX settles cleanly to exact target 200.0");
    check_cond(am_anim_active_count(&eng) == 0U, "dt=UINT32_MAX deactivates slot");

    /* NULL engine & out == NULL safety. */
    check_cond(am_anim_tick(NULL, 8333U, out, AM_ANIM_MAX_SLOTS) == 0U, "NULL engine tick == 0");
    AmAnimHandle h_no_out = am_anim_spring_start(&eng, 51U, AM_ANIM_PROP_TRANSLATE_Y_Q4,
                                                 AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, cfg);
    check_cond(am_anim_tick(&eng, 8333U, NULL, 0U) == 1U, "out==NULL still ticks & returns count");
    am_anim_cancel(&eng, h_no_out);
}


static void test_review_regressions(void) {
    /* 1. out_cap < active slots must not drop a settled slot's final value. */
    AmAnimEngine eng;
    am_anim_init(&eng);
    AmSpringConfig sc = am_anim_spring_preset(AM_SPRING_STIFF);
    AmAnimHandle h1 = am_anim_spring_start(&eng, 10U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 1000.0, sc);
    AmAnimHandle h2 = am_anim_spring_start(&eng, 20U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, sc);
    if (!am_anim_handle_valid(h1) || !am_anim_handle_valid(h2)) { fprintf(stderr, "reg1 start\n"); exit(1); }
    int saw1 = 0, saw2 = 0;
    for (int i = 0; i < 600 && eng.active_count > 0U; ++i) {
        AmAnimOut o;
        uint32_t n = am_anim_tick(&eng, 8333U, &o, 1U);
        if (n != 1U) { fprintf(stderr, "reg1 tick\n"); exit(1); }
        if (o.node_id == 10U && o.settled) {
            if (o.value != am_anim_to_fixed(1000.0, AM_ANIM_FMT_Q4)) { fprintf(stderr, "reg1 v1\n"); exit(1); }
            saw1 = 1;
        }
        if (o.node_id == 20U && o.settled) {
            if (o.value != am_anim_to_fixed(10.0, AM_ANIM_FMT_Q4)) { fprintf(stderr, "reg1 v2\n"); exit(1); }
            saw2 = 1;
        }
    }
    if (saw1 != 1 || saw2 != 1 || eng.active_count != 0U) { fprintf(stderr, "reg1 final\n"); exit(1); }

    /* 2. Extreme over-damped spring (zeta = 1e8) still decays without cancellation. */
    AmSpringConfig od = {1.0, 2.0e8, 1.0, 0.01, 0.01};
    AmAnimHandle h3 = am_anim_spring_start(&eng, 30U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, od);
    if (!am_anim_handle_valid(h3)) { fprintf(stderr, "reg2 start\n"); exit(1); }
    double p0 = 0.0, v0 = 0.0;
    AmAnimOut o3;
    (void)am_anim_tick(&eng, 100000U, &o3, 1U);
    if (!am_anim_get_state(&eng, h3, &p0, &v0) || !(p0 > 0.0 && p0 <= 10.0)) { fprintf(stderr, "reg2 decay\n"); exit(1); }

    /* 3. Interior am_anim_interp with +/-1e308 outputs returns finite value (no NaN/Inf). */
    const double xs[2] = {0.0, 1.0};
    const double ys[2] = {-1.0e308, 1.0e308};
    double mid = am_anim_interp(0.0, xs, ys, 2U, AM_INTERP_CLAMP, AM_EASE_LINEAR);
    double mid2 = am_anim_interp(0.5, xs, ys, 2U, AM_INTERP_CLAMP, AM_EASE_LINEAR);
    if (mid != -1.0e308 || mid2 != 0.0) { fprintf(stderr, "reg3 interp\n"); exit(1); }

    /* 4. Large-mass spring (m=1e308, c=1e308, k=1e308) must not overflow 2*m to +Inf (gamma=0.5, not 0). */
    AmSpringConfig huge_m = {1.0e308, 1.0e308, 1.0e308, 0.01, 0.01};
    AmAnimHandle h4 = am_anim_spring_start(&eng, 40U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, huge_m);
    if (!am_anim_handle_valid(h4)) { fprintf(stderr, "reg4 huge_m start\n"); exit(1); }
    for (int i = 0; i < 600 && am_anim_is_active(&eng, h4); ++i) {
        (void)am_anim_tick(&eng, 100000U, NULL, 0U);
    }
    if (am_anim_is_active(&eng, h4)) { fprintf(stderr, "reg4 huge_m damped spring failed to settle\n"); exit(1); }

    /* 4b. c/m = 2e308 overflows but gamma = c/(2m) = 1e308 is finite: the config is valid, and the nearly
     * infinitely damped spring stays put (slow root -k/c) instead of being refused or snapping to target. */
    AmSpringConfig wide_c = {1.0, 1.5e308, 0.75, 0.01, 0.01};
    AmAnimHandle h4b = am_anim_spring_start(&eng, 45U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, wide_c);
    if (!am_anim_handle_valid(h4b)) { fprintf(stderr, "reg4b gamma=1e308 config refused\n"); exit(1); }
    (void)am_anim_tick(&eng, 100000U, NULL, 0U);
    double p4b = 1.0, v4b = 1.0;
    if (!am_anim_get_state(&eng, h4b, &p4b, &v4b) || p4b != 0.0 || !am_anim_is_active(&eng, h4b)) {
        fprintf(stderr, "reg4b gamma=1e308 spring moved p=%g v=%g\n", p4b, v4b);
        exit(1);
    }
    am_anim_cancel(&eng, h4b);

    /* 5. Extreme over-damped spring (zeta = 5e199 where zeta*zeta overflows) stays finite and decays at r1=-k/c. */
    AmSpringConfig z_inf = {1.0, 1.0e100, 1.0e-200, 0.01, 0.01};
    AmAnimHandle h5 = am_anim_spring_start(&eng, 50U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, z_inf);
    if (!am_anim_handle_valid(h5)) { fprintf(stderr, "reg5 z_inf start\n"); exit(1); }
    (void)am_anim_tick(&eng, 100000U, NULL, 0U);
    double p5 = 0.0, v5 = 0.0;
    if (!am_anim_get_state(&eng, h5, &p5, &v5) || !(p5 >= 0.0 && p5 < 1.0)) {
        fprintf(stderr, "reg5 z_inf wrong decay p=%g v=%g\n", p5, v5);
        exit(1);
    }
    am_anim_cancel(&eng, h5);

    /* 6. Decay with ultra-small k*dt_s (decel near 1.0) moves accurately without catastrophic cancellation. */
    AmDecayConfig tiny_k = am_anim_decay_default(1.0 - 1.0e-15);
    tiny_k.vel_eps = 0.1;
    AmAnimHandle h6 = am_anim_decay_start(&eng, 60U, AM_ANIM_PROP_SCROLL_Y_Q4, AM_ANIM_FMT_Q4, 0.0, 1000.0, tiny_k);
    if (!am_anim_handle_valid(h6)) { fprintf(stderr, "reg6 tiny_k start\n"); exit(1); }
    (void)am_anim_tick(&eng, 10000U, NULL, 0U); /* dt = 0.01s -> dx ~= 10.0 */
    double p6 = 0.0, v6 = 0.0;
    if (!am_anim_get_state(&eng, h6, &p6, &v6) || fabs(p6 - 10.0) > 1.0e-6) {
        fprintf(stderr, "reg6 tiny_k cancelled dx=%g\n", p6);
        exit(1);
    }
    am_anim_cancel(&eng, h6);

    /* 7. Rubber-band with huge dim & coeff does not overflow abs_off*coeff to +Inf. */
    double rb = am_anim_rubber_band(10.0, 1.0e308, 1.0e308);
    double rb_exp = (10.0 / 11.0) * 1.0e308;
    if (!(fabs(rb - rb_exp) / rb_exp < 1.0e-12)) { fprintf(stderr, "reg7 rubber_band overflow %g\n", rb); exit(1); }

    /* 8. pick_detent & snap_detent skip leading NaN even when remaining detent is DBL_MAX or +/-1.5e308 away. */
    double nan_v = 0.0 / 0.0;
    const double d_max[2] = {nan_v, 1.7976931348623157e+308};
    const double d_far[2] = {nan_v, -1.5e308};
    if (am_anim_pick_detent(0.0, 0.0, AM_ANIM_DECEL_NORMAL, d_max, 2U) != 1U) { fprintf(stderr, "reg8 d_max\n"); exit(1); }
    if (am_anim_pick_detent(1.5e308, 0.0, AM_ANIM_DECEL_NORMAL, d_far, 2U) != 1U) { fprintf(stderr, "reg8 d_far\n"); exit(1); }

    /* 9. hero_eval rejects NaN/Inf in from/to; hero_start rejects stiffness underflowing float to 0.0f. */
    AmHeroRect bad_from = { (float)nan_v, 0.0f, 10.0f, 10.0f, 0.0f, 1.0f };
    AmHeroRect ok_to = { 10.0f, 10.0f, 20.0f, 20.0f, 4.0f, 1.0f };
    AmHeroRect he = am_anim_hero_eval(&bad_from, &ok_to, 0.5);
    if (!isfinite(he.x) || he.x != 0.0f || he.w != 0.0f) { fprintf(stderr, "reg9 hero_eval nan\n"); exit(1); }
    AmSpringConfig tiny_stiff = { 1.0e-50, 1.0, 1.0, 1.0e-50, 1.0e-50 };
    if (am_anim_handle_valid(am_anim_hero_start(&eng, 90U, ok_to, ok_to, 0.0, 0.0, 1.0, tiny_stiff))) {
        fprintf(stderr, "reg9 tiny_stiff accepted\n");
        exit(1);
    }

    /* 10. interp with +/-1e308 input_range computes exact interior & extended values; count==1 rejects NaN input. */
    const double x_wide[2] = {-1.0e308, 1.0e308};
    const double y_wide[2] = {0.0, 100.0};
    double w_mid = am_anim_interp(0.0, x_wide, y_wide, 2U, AM_INTERP_CLAMP, AM_EASE_LINEAR);
    double w_ext = am_anim_interp(-1.5e308, x_wide, y_wide, 2U, AM_INTERP_EXTEND, AM_EASE_LINEAR);
    const double x_nan1[1] = {nan_v};
    const double y_ok1[1] = {42.0};
    if (fabs(w_mid - 50.0) > 1.0e-9 || fabs(w_ext - (-25.0)) > 1.0e-9 ||
        am_anim_interp(0.0, x_nan1, y_ok1, 1U, AM_INTERP_CLAMP, AM_EASE_LINEAR) != 0.0) {
        fprintf(stderr, "reg10 wide interp mid=%g ext=%g\n", w_mid, w_ext);
        exit(1);
    }

    /* 11. Spring target + x_new overflow to +Inf settles cleanly to target instead of leaving pos=+Inf. */
    am_anim_init(&eng);
    AmSpringConfig slow_osc = {0.01, 0.001, 1.0, 0.01, 0.01};
    AmAnimHandle h11 = am_anim_spring_start(&eng, 110U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                            1.0e307, 0.0, 1.7e308, slow_osc);
    if (!am_anim_handle_valid(h11)) { fprintf(stderr, "reg11 start\n"); exit(1); }
    AmAnimOut o11;
    uint32_t n11 = am_anim_tick(&eng, 31415926U, &o11, 1U);
    if (n11 != 1U || o11.settled != 1U || o11.value != am_anim_to_fixed(1.7e308, AM_ANIM_FMT_Q4) ||
        am_anim_is_active(&eng, h11)) {
        fprintf(stderr, "reg11 target+x_new overflow n=%u settled=%u val=%d active=%d\n",
                n11, o11.settled, o11.value, am_anim_is_active(&eng, h11));
        exit(1);
    }

    /* Wave 21C reg12: extreme overdamped spring (zeta overflows to +Inf with finite w0, gamma)
     * must decay slowly along r1 = -k/c instead of snapping immediately to target on tick 1. */
    am_anim_init(&eng);
    AmSpringConfig extreme_od = {1.0e-300, 1.0e300, 1.0, 0.01, 0.01};
    AmAnimHandle h12 = am_anim_spring_start(&eng, 120U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                            0.0, 0.0, 1000.0, extreme_od);
    if (!am_anim_handle_valid(h12)) { fprintf(stderr, "reg12 start\n"); exit(1); }
    AmAnimOut o12 = {0};
    uint32_t n12 = am_anim_tick(&eng, 16667U, &o12, 1U);
    if (n12 != 1U || o12.settled != 0U || o12.value != 0 || !am_anim_is_active(&eng, h12)) {
        fprintf(stderr, "reg12 extreme overdamped snapped n=%u settled=%u val=%d active=%d\n",
                n12, o12.settled, o12.value, am_anim_is_active(&eng, h12));
        exit(1);
    }

    /* Wave 21C reg13: per-slot generation counter prevents unrelated churn on other slots from
     * wrapping slot 0's handle generation into ABA collision at the exact old 16-bit wrap point. */
    am_anim_init(&eng);
    AmSpringConfig std_sp = {180.0, 20.0, 1.0, 0.5, 0.5};
    AmAnimHandle h0 = am_anim_spring_start(&eng, 130U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                           0.0, 0.0, 100.0, std_sp);
    AmAnimHandle h0_hold = am_anim_spring_start(&eng, 131U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                                0.0, 0.0, 100.0, std_sp);
    if (!am_anim_handle_valid(h0) || !am_anim_handle_valid(h0_hold)) { fprintf(stderr, "reg13 start\n"); exit(1); }
    am_anim_cancel(&eng, h0);
    /* Re-occupy slot 0 with h0_pin so slot 1 takes all churn, then release & reallocate slot 0
     * right where the old global 16-bit counter wrapped back to h0.generation (1). */
    AmAnimHandle h0_pin = am_anim_spring_start(&eng, 132U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                               0.0, 0.0, 100.0, std_sp);
    am_anim_cancel(&eng, h0_hold);
    /* Old global counter consumed: h0(1), h0_hold(2), cancel h0(3), h0_pin(4), cancel h0_hold(5) -> next=6.
     * 32,764 alloc+cancel cycles on slot 1 consume 65,528 -> next=65,534; allocating h1_stay on slot 1
     * consumes 65,534 -> next=65,535; canceling h0_pin consumes 65,535 -> next wraps to 1 (== h0.generation)! */
    for (uint32_t i = 0; i < 32764U; ++i) {
        AmAnimHandle tmp = am_anim_spring_start(&eng, 200U + i, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                                0.0, 0.0, 50.0, std_sp);
        if (tmp.slot != 1U) { fprintf(stderr, "reg13 expected slot 1 got %u\n", tmp.slot); exit(1); }
        am_anim_cancel(&eng, tmp);
    }
    AmAnimHandle h1_stay = am_anim_spring_start(&eng, 89999U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                                0.0, 0.0, 50.0, std_sp);
    if (h1_stay.slot != 1U) { fprintf(stderr, "reg13 h1_stay expected slot 1 got %u\n", h1_stay.slot); exit(1); }
    am_anim_cancel(&eng, h0_pin);
    /* Reallocate slot 0 right at the exact old wrap point; h0 must stay stale! */
    AmAnimHandle h0_reborn = am_anim_spring_start(&eng, 90000U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4,
                                                  0.0, 0.0, 50.0, std_sp);
    if (h0_reborn.slot != 0U || h0_reborn.generation == h0.generation || am_anim_is_active(&eng, h0)) {
        fprintf(stderr, "reg13 per-slot ABA collision on slot 0 reborn_gen=%u h0_gen=%u\n",
                h0_reborn.generation, h0.generation);
        exit(1);
    }
    am_anim_cancel(&eng, h0_reborn);
    am_anim_cancel(&eng, h1_stay);
}

int main(void) {
    test_review_regressions();
    test_struct_layout();
    test_spring_regimes_and_presets();
    test_midflight_retarget();
    test_decay_and_rubber_band();
    test_detent_snap();
    test_hero_transition();
    test_piecewise_interp();
    test_full_64_slots_1000_frames();
    test_slot_reuse_and_hardening();

    if (g_fails == 0) {
        printf("[PASS] test_anim_engine: all C11/UBSan physics checks passed (sizeof(AmAnimEngine)=%zu B)\n",
               sizeof(AmAnimEngine));
        return 0;
    }
    fprintf(stderr, "[FAIL] test_anim_engine: %d failure(s)\n", g_fails);
    return 1;
}
