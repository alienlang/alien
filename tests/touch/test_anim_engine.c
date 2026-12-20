/*
 * tests/touch/test_anim_engine.c -- C11 + UBSan verification suite for
 * ext/touch/core/am_anim.{h,c} (springs, retarget, decay, rubber-band,
 * detents, hero transitions, 64-slot stress, hardening, and numerical edge cases).
 */
#include "am_anim.h"
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int g_fails = 0;

static void check_cond(int ok, const char *name) {
    if (!ok) { fprintf(stderr, "[FAIL] %s\n", name); g_fails++; }
}

static void check_near(double got, double want, double tol, const char *name) {
    if (!isfinite(got) || fabs(got - want) > tol) {
        fprintf(stderr, "[FAIL] %s: got=%.12g want=%.12g tol=%.3g\n", name, got, want, tol);
        g_fails++;
    }
}

static void rk4_spring_ref(double *io_pos, double *io_vel, double target, double k,
                           double c, double m, double dt, int steps) {
    double h = dt / (double)steps, x = *io_pos - target, v = *io_vel;
    for (int i = 0; i < steps; ++i) {
        double k1x = v, k1v = (-c * v - k * x) / m;
        double x2 = x + 0.5 * h * k1x, v2 = v + 0.5 * h * k1v;
        double k2x = v2, k2v = (-c * v2 - k * x2) / m;
        double x3 = x + 0.5 * h * k2x, v3 = v + 0.5 * h * k2v;
        double k3x = v3, k3v = (-c * v3 - k * x3) / m;
        double x4 = x + h * k3x, v4 = v + h * k3v;
        double k4x = v4, k4v = (-c * v4 - k * x4) / m;
        x += (h / 6.0) * (k1x + 2.0 * k2x + 2.0 * k3x + k4x);
        v += (h / 6.0) * (k1v + 2.0 * k2v + 2.0 * k3v + k4v);
    }
    *io_pos = target + x; *io_vel = v;
}

static int tick_until_settled(AmAnimEngine *eng, AmAnimHandle h, int max_f, int32_t *out_last,
                              int32_t *out_peak, int32_t *out_min) {
    AmAnimOut out[AM_ANIM_MAX_SLOTS];
    int frames = 0;
    for (; frames < max_f && am_anim_is_active(eng, h); ++frames) {
        uint32_t n = am_anim_tick(eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        if (n > 0U) {
            if (out_last) *out_last = out[0].value;
            if (out_peak && out[0].value > *out_peak) *out_peak = out[0].value;
            if (out_min && out[0].value < *out_min) *out_min = out[0].value;
        }
    }
    return frames;
}

static void test_spring_regimes_and_retarget(void) {
    AmAnimEngine eng; am_anim_init(&eng); AmAnimOut out[AM_ANIM_MAX_SLOTS];
    check_cond(sizeof(AmAnimEngine) <= 8192U && am_anim_active_count(&eng) == 0U
               && am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS) == 0U, "layout+init");

    AmSpringConfig bouncy = am_anim_spring_preset(AM_SPRING_BOUNCY);
    AmAnimHandle hb = am_anim_spring_start(&eng, 1U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 200.0, bouncy);
    check_cond(am_anim_handle_valid(hb), "bouncy");
    double rp = 0.0, rv = 0.0, mp = 0.0, p = 0.0, v = 0.0;
    for (int f = 0; f < 60; ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        rk4_spring_ref(&rp, &rv, 200.0, bouncy.stiffness, bouncy.damping, bouncy.mass, 0.008333, 50);
        if (am_anim_get_state(&eng, hb, &p, &v)) {
            if (p > mp) mp = p;
            check_near(p, rp, 1e-6, "under pos"); check_near(v, rv, 1e-4, "under vel");
        }
    }
    tick_until_settled(&eng, hb, 400, NULL, NULL, NULL);
    check_cond(mp > 220.0 && !am_anim_is_active(&eng, hb), "under overshoot+settle");

    AmSpringConfig crit = { 400.0, 40.0, 1.0, 0.001, 0.001 }, over = { 100.0, 40.0, 1.0, 0.01, 0.01 };
    AmAnimHandle hc = am_anim_spring_start(&eng, 2U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 150.0, crit);
    check_cond(am_anim_handle_valid(hc), "crit valid");
    int co = 0, oo = 0; double prev = -1.0, t = 0.0;
    for (int f = 1; f <= 200 && am_anim_is_active(&eng, hc); ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS); t += 0.008333;
        if (am_anim_get_state(&eng, hc, &p, &v)) {
            check_near(p, 150.0 + (-150.0 + (-3000.0) * t) * exp(-20.0 * t), 1e-9, "crit closed-form");
            if (p > 150.0 + 1e-9) co = 1;
            check_cond(p >= prev - 1e-9, "crit mono"); prev = p;
        }
    }
    check_cond(!co && !am_anim_is_active(&eng, hc), "crit ok");

    AmAnimHandle ho = am_anim_spring_start(&eng, 3U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, over);
    check_cond(am_anim_handle_valid(ho), "over valid");
    rp = rv = 0.0;
    for (int f = 0; f < 400 && am_anim_is_active(&eng, ho); ++f) {
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        rk4_spring_ref(&rp, &rv, 100.0, over.stiffness, over.damping, over.mass, 0.008333, 40);
        if (am_anim_get_state(&eng, ho, &p, &v)) { check_near(p, rp, 1e-6, "over pos"); if (p > 100.0 + 1e-9) oo = 1; }
    }
    tick_until_settled(&eng, ho, 600, NULL, NULL, NULL);
    check_cond(!oo && !am_anim_is_active(&eng, ho), "over ok");

    int sf[4] = {0}; AmSpringPreset ps[4] = { AM_SPRING_SNAPPY, AM_SPRING_BOUNCY, AM_SPRING_GENTLE, AM_SPRING_STIFF };
    for (int i = 0; i < 4; ++i) {
        AmAnimHandle h = am_anim_spring_start(&eng, (uint32_t)(10 + i), AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4,
                                              0.0, 0.0, 100.0, am_anim_spring_preset(ps[i]));
        int32_t fq4 = 0; sf[i] = tick_until_settled(&eng, h, 1000, &fq4, NULL, NULL);
        check_cond(!am_anim_is_active(&eng, h) && fq4 == 1600, "preset settle");
    }
    check_cond(sf[3] < sf[2], "STIFF < GENTLE");

    /* Mid-flight retarget continuity */
    AmAnimHandle h = am_anim_spring_start(&eng, 42U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4,
                                          0.0, 0.0, 300.0, am_anim_spring_preset(AM_SPRING_SNAPPY));
    for (int f = 0; f < 10; ++f) am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    double pb = 0.0, vb = 0.0, pa = 0.0, va = 0.0, pn = 0.0, vn = 0.0;
    check_cond(am_anim_get_state(&eng, h, &pb, &vb) && pb > 50.0 && pb < 280.0 && vb > 300.0, "midflight");
    check_cond(am_anim_spring_retarget(&eng, h, 0.0) && am_anim_get_state(&eng, h, &pa, &va), "retarget 0");
    check_near(pa, pb, 0.0, "pos cont"); check_near(va, vb, 0.0, "vel cont");
    am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    check_cond(am_anim_get_state(&eng, h, &pn, &vn) && pn > pb && vn < vb && am_anim_spring_retarget(&eng, h, 120.0), "momentum");
    int32_t fq4 = 0; tick_until_settled(&eng, h, 500, &fq4, NULL, NULL);
    check_cond(!am_anim_is_active(&eng, h) && fq4 == 1920, "retarget settle 120");
}

static void test_decay_detent_and_hero(void) {
    check_near(am_anim_rubber_band(0.0, 400.0, 0.55), 0.0, 0.0, "rb(0)");
    static const double pts[6] = { 1.0, 15.0, 80.0, 250.0, 1000.0, 100000.0 };
    double prev = 0.0;
    for (int i = 0; i < 6; ++i) {
        double pos = am_anim_rubber_band(pts[i], 400.0, 0.55), neg = am_anim_rubber_band(-pts[i], 400.0, 0.55);
        check_near(pos + neg, 0.0, 1e-12, "rb odd"); check_cond(pos > prev && pos < 400.0, "rb mono"); prev = pos;
    }
    check_near(am_anim_rubber_band(1e-6, 400.0, 0.55) / 1e-6, 0.55, 1e-5, "rb slope");

    AmAnimEngine eng; am_anim_init(&eng); AmAnimOut out[AM_ANIM_MAX_SLOTS];
    double decels[2] = { AM_ANIM_DECEL_NORMAL, AM_ANIM_DECEL_FAST };
    for (int d = 0; d < 2; ++d) {
        AmDecayConfig cfg = am_anim_decay_default(decels[d]); cfg.vel_eps = 0.05;
        double er = am_anim_project_resting(50.0, 1500.0, decels[d]);
        check_near(er, 50.0 + 1.5 / (-log(decels[d])), 1e-9, "project_resting");
        AmAnimHandle h = am_anim_decay_start(&eng, (uint32_t)(100 + d), AM_ANIM_PROP_SCROLL_Y_Q4, AM_ANIM_FMT_Q4, 50.0, 1500.0, cfg);
        am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        double p1 = 0.0, v1 = 0.0; check_cond(am_anim_get_state(&eng, h, &p1, &v1), "decay 1f");
        check_near(v1, 1500.0 * pow(decels[d], 8.333), 1e-8, "decay vel");
        int32_t fq4 = 0; tick_until_settled(&eng, h, 1500, &fq4, NULL, NULL);
        check_cond(!am_anim_is_active(&eng, h), "decay settle"); check_near((double)fq4 / 16.0, er, 0.25, "decay rest");
    }
    AmDecayConfig bc = am_anim_decay_default(AM_ANIM_DECEL_NORMAL);
    bc.has_bounds = true; bc.bounce_back = true; bc.min_bound = 0.0; bc.max_bound = 500.0;
    bc.rubber_dim = 300.0; bc.rubber_coeff = AM_ANIM_RUBBER_COEFF; bc.vel_eps = 0.5;
    int32_t pk = 0, eq = 0, mn = 0;
    AmAnimHandle hhi = am_anim_decay_start(&eng, 110U, AM_ANIM_PROP_SCROLL_Y_Q4, AM_ANIM_FMT_Q4, 420.0, 4000.0, bc);
    tick_until_settled(&eng, hhi, 600, &eq, &pk, NULL);
    check_cond(!am_anim_is_active(&eng, hhi) && pk > 8000 && pk < 12800 && eq == 8000, "hi bounce");
    AmAnimHandle hlo = am_anim_decay_start(&eng, 111U, AM_ANIM_PROP_SCROLL_Y_Q4, AM_ANIM_FMT_Q4, -140.0, -300.0, bc);
    tick_until_settled(&eng, hlo, 600, &eq, NULL, &mn);
    check_cond(!am_anim_is_active(&eng, hlo) && mn > -4800 && eq == 0, "lo bounce");
    bc.bounce_back = false;
    AmAnimHandle hcl = am_anim_decay_start(&eng, 112U, AM_ANIM_PROP_SCROLL_Y_Q4, AM_ANIM_FMT_Q4, 495.0, 3000.0, bc);
    am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    check_cond(!am_anim_is_active(&eng, hcl) && out[0].value == 8000 && out[0].settled == 1U, "hard clamp");

    const double det[3] = { 100.0, 420.0, 780.0 };
    AmSpringConfig sc = am_anim_spring_preset(AM_SPRING_SNAPPY); uint32_t idx = 99U;
    AmAnimHandle d0 = am_anim_snap_detent(&eng, 200U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4, 420.0, -1200.0, AM_ANIM_DECEL_NORMAL, det, 3U, sc, &idx);
    double dp = 0.0, dv = 0.0; am_anim_get_state(&eng, d0, &dp, &dv);
    check_cond(am_anim_handle_valid(d0) && idx == 0U && dp == 420.0 && dv == -1200.0, "detent 0");
    AmAnimHandle d2 = am_anim_snap_detent(&eng, 201U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4, 420.0, 1200.0, AM_ANIM_DECEL_NORMAL, det, 3U, sc, &idx);
    check_cond(am_anim_handle_valid(d2) && idx == 2U, "detent 2");
    AmAnimHandle d1 = am_anim_snap_detent(&eng, 202U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4, 420.0, 60.0, AM_ANIM_DECEL_NORMAL, det, 3U, sc, &idx);
    check_cond(am_anim_handle_valid(d1) && idx == 1U, "detent 1");
    int32_t lv[3] = {0};
    for (int f = 0; f < 500 && am_anim_active_count(&eng) > 0U; ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        for (uint32_t i = 0; i < n; ++i) lv[out[i].node_id - 200U] = out[i].value;
    }
    check_cond(am_anim_active_count(&eng) == 0U && lv[0] == 1600 && lv[1] == 12480 && lv[2] == 6720, "detents settled");

    AmHeroRect card = { 16.0f, 220.0f, 170.0f, 170.0f, 16.0f, 0.85f }, full = { 0.0f, 0.0f, 390.0f, 844.0f, 0.0f, 1.0f };
    AmHeroRect mid = am_anim_hero_eval(&card, &full, 0.5), ov = am_anim_hero_eval(&card, &full, 1.2);
    check_near(mid.x, 8.0, 1e-4, "hx"); check_near(mid.y, 110.0, 1e-4, "hy"); check_near(mid.w, 280.0, 1e-4, "hw");
    check_near(mid.h, 507.0, 1e-4, "hh"); check_near(mid.radius, 8.0, 1e-4, "hr"); check_near(mid.opacity, 0.925, 1e-4, "ho");
    check_cond(ov.opacity <= 1.0f && ov.opacity >= 0.0f && ov.radius >= 0.0f, "hero clamp");
    sc.pos_eps = AM_ANIM_HERO_POS_EPS; sc.vel_eps = AM_ANIM_HERO_VEL_EPS;
    AmAnimHandle hh = am_anim_hero_start(&eng, 300U, card, full, 0.0, 0.0, 1.0, sc);
    for (int f = 0; f < 10; ++f) am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
    AmHeroRect rm; check_cond(am_anim_get_state(&eng, hh, &dp, &dv) && am_anim_hero_get_rect(&eng, hh, &rm)
                              && dp > 0.2 && dp < 0.95 && dv > 0.5 && rm.w > card.w && rm.w < full.w, "hero mid");
    int32_t fq8 = -1; tick_until_settled(&eng, hh, 500, &fq8, NULL, NULL);
    check_cond(!am_anim_is_active(&eng, hh) && fq8 == 256, "hero settle");
}

static void test_64_slots_and_hardening(void) {
    AmAnimEngine eng; am_anim_init(&eng); AmAnimOut out[AM_ANIM_MAX_SLOTS];
    const double det[3] = { 0.0, 250.0, 600.0 };
    AmHeroRect card = { 12.0f, 120.0f, 160.0f, 160.0f, 12.0f, 0.9f }, full = { 0.0f, 0.0f, 390.0f, 844.0f, 0.0f, 1.0f };
    AmSpringConfig cfg = am_anim_spring_preset(AM_SPRING_SNAPPY), hc = cfg;
    hc.pos_eps = AM_ANIM_HERO_POS_EPS; hc.vel_eps = AM_ANIM_HERO_VEL_EPS;
    for (uint32_t i = 0; i < 24U; ++i)
        check_cond(am_anim_handle_valid(am_anim_spring_start(&eng, i + 1U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4,
                   0.0, (double)(i * 15U), 100.0 + (double)i * 8.0, am_anim_spring_preset((AmSpringPreset)(i & 3U)))), "64 sp");
    for (uint32_t i = 0; i < 20U; ++i) {
        AmDecayConfig dc = am_anim_decay_default((i & 1U) ? AM_ANIM_DECEL_FAST : AM_ANIM_DECEL_NORMAL);
        dc.has_bounds = (i >= 10U); dc.bounce_back = true; dc.max_bound = 800.0; dc.vel_eps = 2.0;
        check_cond(am_anim_handle_valid(am_anim_decay_start(&eng, 100U + i, AM_ANIM_PROP_SCROLL_Y_Q4, AM_ANIM_FMT_Q4, 200.0, 600.0 + (double)i * 60.0, dc)), "64 dc");
    }
    for (uint32_t i = 0; i < 10U; ++i) {
        check_cond(am_anim_handle_valid(am_anim_snap_detent(&eng, 200U + i, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4,
                   250.0, -500.0 + (double)i * 150.0, AM_ANIM_DECEL_NORMAL, det, 3U, cfg, NULL)), "64 dt");
        check_cond(am_anim_handle_valid(am_anim_hero_start(&eng, 300U + i, card, full, 0.0, 0.0, 1.0, hc)), "64 hr");
    }
    check_cond(am_anim_active_count(&eng) == AM_ANIM_MAX_SLOTS, "64 active");
    check_cond(!am_anim_handle_valid(am_anim_spring_start(&eng, 999U, AM_ANIM_PROP_OPACITY_Q8, AM_ANIM_FMT_Q8, 0.0, 0.0, 1.0, cfg)), "65th rej");
    check_cond(am_anim_active_count(&eng) == AM_ANIM_MAX_SLOTS, "still 64 active");
    uint32_t ts = 0;
    for (int f = 0; f < 1000; ++f) {
        uint32_t n = am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS);
        for (uint32_t i = 0; i < n; ++i) if (out[i].settled) ts++;
    }
    check_cond(am_anim_active_count(&eng) == 0U && ts == AM_ANIM_MAX_SLOTS && am_anim_tick(&eng, 8333U, out, AM_ANIM_MAX_SLOTS) == 0U, "64 settled");

    AmAnimHandle h1 = am_anim_spring_start(&eng, 1U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, cfg);
    check_cond(am_anim_cancel(&eng, h1) && !am_anim_cancel(&eng, h1), "cancel");
    AmAnimHandle h2 = am_anim_spring_start(&eng, 2U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 10.0, 0.0, 500.0, cfg);
    check_cond(h2.slot == h1.slot && h2.generation != h1.generation && !am_anim_is_active(&eng, h1)
               && !am_anim_spring_retarget(&eng, h1, -999.0) && !am_anim_cancel(&eng, h1) && am_anim_is_active(&eng, h2), "stale");
    for (int i = 0; i < 500; ++i) {
        AmAnimHandle h = am_anim_spring_start(&eng, (uint32_t)i, AM_ANIM_PROP_SCALE_Q8, AM_ANIM_FMT_Q8, 1.0, 0.0, 2.0, cfg);
        check_cond(am_anim_handle_valid(h) && am_anim_cancel(&eng, h), "churn");
    }
    am_anim_cancel(&eng, h2); check_cond(am_anim_active_count(&eng) == 0U, "churn 0");

    double nv = (double)NAN, iv = (double)INFINITY;
    AmSpringConfig bcfg = { -10.0, 5.0, 1.0, 0.01, 0.01 };
    AmDecayConfig bdec = am_anim_decay_default(AM_ANIM_DECEL_NORMAL); bdec.decel_per_ms = 1.0;
    check_cond(!am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, nv, 0.0, 10.0, cfg))
               && !am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, 0.0, iv, 10.0, cfg))
               && !am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, 0.0, 0.0, -iv, cfg))
               && !am_anim_handle_valid(am_anim_spring_start(&eng, 1U, 0U, 0U, 0.0, 0.0, 10.0, bcfg))
               && !am_anim_handle_valid(am_anim_decay_start(&eng, 1U, 0U, 0U, 0.0, 100.0, bdec)), "bad starts");
    check_cond(am_anim_rubber_band(nv, 400.0, 0.55) == 0.0 && am_anim_rubber_band(100.0, 0.0, 0.55) == 0.0
               && am_anim_project_resting(10.0, iv, 0.998) == 10.0 && am_anim_to_fixed(nv, AM_ANIM_FMT_Q4) == 0
               && am_anim_to_fixed(1e30, AM_ANIM_FMT_Q4) == 2147483520 && am_anim_to_fixed(-1e30, AM_ANIM_FMT_Q8) == -2147483520, "nan/sat");

    AmAnimHandle hdt = am_anim_spring_start(&eng, 50U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4, 10.0, 25.0, 200.0, cfg);
    check_cond(am_anim_handle_valid(hdt) && am_anim_tick(&eng, 0U, out, AM_ANIM_MAX_SLOTS) == 1U && out[0].value == 160 && out[0].settled == 0U
               && am_anim_tick(&eng, UINT32_MAX, out, AM_ANIM_MAX_SLOTS) == 1U && out[0].value == 3200
               && out[0].settled == 1U && am_anim_active_count(&eng) == 0U, "dt=0/MAX");
    AmAnimHandle hno = am_anim_spring_start(&eng, 51U, AM_ANIM_PROP_TRANSLATE_Y_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, cfg);
    check_cond(am_anim_tick(NULL, 8333U, out, AM_ANIM_MAX_SLOTS) == 0U && am_anim_tick(&eng, 8333U, NULL, 0U) == 1U, "null out");
    am_anim_cancel(&eng, hno);
}

static void test_review_regressions(void) {
    AmAnimEngine eng; am_anim_init(&eng);
    AmSpringConfig sc = am_anim_spring_preset(AM_SPRING_STIFF);
    AmAnimHandle h1 = am_anim_spring_start(&eng, 10U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 1000.0, sc);
    AmAnimHandle h2 = am_anim_spring_start(&eng, 20U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, sc);
    int s1 = 0, s2 = 0; AmAnimOut o;
    for (int i = 0; i < 600 && eng.active_count > 0U; ++i) {
        check_cond(am_anim_tick(&eng, 8333U, &o, 1U) == 1U, "reg1 tick");
        if (o.node_id == 10U && o.settled) { check_cond(o.value == am_anim_to_fixed(1000.0, AM_ANIM_FMT_Q4), "reg1 v1"); s1 = 1; }
        if (o.node_id == 20U && o.settled) { check_cond(o.value == am_anim_to_fixed(10.0, AM_ANIM_FMT_Q4), "reg1 v2"); s2 = 1; }
    }
    check_cond(am_anim_handle_valid(h1) && am_anim_handle_valid(h2) && s1 && s2 && eng.active_count == 0U, "reg1");

    double p = 0.0, v = 0.0;
    AmSpringConfig od = {1.0, 2.0e8, 1.0, 0.01, 0.01}, hm = {1.0e308, 1.0e308, 1.0e308, 0.01, 0.01};
    AmSpringConfig wc = {1.0, 1.5e308, 0.75, 0.01, 0.01}, zi = {1.0, 1.0e100, 1.0e-200, 0.01, 0.01};
    AmAnimHandle h3 = am_anim_spring_start(&eng, 30U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, od);
    (void)am_anim_tick(&eng, 100000U, &o, 1U);
    check_cond(am_anim_get_state(&eng, h3, &p, &v) && p > 0.0 && p <= 10.0, "reg2"); am_anim_cancel(&eng, h3);

    AmAnimHandle h4 = am_anim_spring_start(&eng, 40U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, hm);
    for (int i = 0; i < 600 && am_anim_is_active(&eng, h4); ++i) (void)am_anim_tick(&eng, 100000U, NULL, 0U);
    check_cond(am_anim_handle_valid(h4) && !am_anim_is_active(&eng, h4), "reg4");

    AmAnimHandle h4b = am_anim_spring_start(&eng, 45U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, wc);
    (void)am_anim_tick(&eng, 100000U, NULL, 0U); p = v = 1.0;
    check_cond(am_anim_get_state(&eng, h4b, &p, &v) && p == 0.0 && am_anim_is_active(&eng, h4b), "reg4b"); am_anim_cancel(&eng, h4b);

    AmAnimHandle h5 = am_anim_spring_start(&eng, 50U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 10.0, zi);
    (void)am_anim_tick(&eng, 100000U, NULL, 0U);
    check_cond(am_anim_get_state(&eng, h5, &p, &v) && p >= 0.0 && p < 1.0, "reg5"); am_anim_cancel(&eng, h5);

    AmDecayConfig tk = am_anim_decay_default(1.0 - 1.0e-15); tk.vel_eps = 0.1;
    AmAnimHandle h6 = am_anim_decay_start(&eng, 60U, AM_ANIM_PROP_SCROLL_Y_Q4, AM_ANIM_FMT_Q4, 0.0, 1000.0, tk);
    (void)am_anim_tick(&eng, 10000U, NULL, 0U);
    check_cond(am_anim_get_state(&eng, h6, &p, &v) && fabs(p - 10.0) <= 1.0e-6, "reg6"); am_anim_cancel(&eng, h6);

    double rb = am_anim_rubber_band(10.0, 1.0e308, 1.0e308), re = (10.0 / 11.0) * 1.0e308;
    double nv = (double)NAN;
    const double dm[2] = {nv, 1.7976931348623157e+308}, df[2] = {nv, -1.5e308};
    AmHeroRect bf = { (float)nv, 0.0f, 10.0f, 10.0f, 0.0f, 1.0f }, ot = { 10.0f, 10.0f, 20.0f, 20.0f, 4.0f, 1.0f };
    AmHeroRect he = am_anim_hero_eval(&bf, &ot, 0.5);
    AmSpringConfig ts = { 1.0e-50, 1.0, 1.0, 1.0e-50, 1.0e-50 }, so = {0.01, 0.001, 1.0, 0.01, 0.01};
    AmSpringConfig eo = {1.0e-300, 1.0e300, 1.0, 0.01, 0.01}, sp = {180.0, 20.0, 1.0, 0.5, 0.5};
    check_cond(fabs(rb - re) / re < 1.0e-12 && am_anim_pick_detent(0.0, 0.0, AM_ANIM_DECEL_NORMAL, dm, 2U) == 1U
               && am_anim_pick_detent(1.5e308, 0.0, AM_ANIM_DECEL_NORMAL, df, 2U) == 1U
               && isfinite(he.x) && he.x == 0.0f && he.w == 0.0f
               && !am_anim_handle_valid(am_anim_hero_start(&eng, 90U, ot, ot, 0.0, 0.0, 1.0, ts)), "reg7-9");

    am_anim_init(&eng);
    AmAnimHandle h11 = am_anim_spring_start(&eng, 110U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 1.0e307, 0.0, 1.7e308, so);
    check_cond(am_anim_tick(&eng, 31415926U, &o, 1U) == 1U && o.settled == 1U
               && o.value == am_anim_to_fixed(1.7e308, AM_ANIM_FMT_Q4) && !am_anim_is_active(&eng, h11), "reg11");

    am_anim_init(&eng);
    AmAnimHandle h12 = am_anim_spring_start(&eng, 120U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 1000.0, eo);
    check_cond(am_anim_tick(&eng, 16667U, &o, 1U) == 1U && o.settled == 0U && o.value == 0 && am_anim_is_active(&eng, h12), "reg12");

    am_anim_init(&eng);
    AmAnimHandle h0 = am_anim_spring_start(&eng, 130U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, sp);
    AmAnimHandle h0h = am_anim_spring_start(&eng, 131U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, sp);
    am_anim_cancel(&eng, h0);
    AmAnimHandle h0p = am_anim_spring_start(&eng, 132U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, sp);
    am_anim_cancel(&eng, h0h);
    for (uint32_t i = 0; i < 32764U; ++i) {
        AmAnimHandle tmp = am_anim_spring_start(&eng, 200U + i, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 50.0, sp);
        check_cond(tmp.slot == 1U, "reg13 slot 1"); am_anim_cancel(&eng, tmp);
    }
    AmAnimHandle h1s = am_anim_spring_start(&eng, 89999U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 50.0, sp);
    am_anim_cancel(&eng, h0p);
    AmAnimHandle h0r = am_anim_spring_start(&eng, 90000U, AM_ANIM_PROP_TRANSLATE_X_Q4, AM_ANIM_FMT_Q4, 0.0, 0.0, 100.0, sp);
    check_cond(h1s.slot == 1U && h0r.slot == 0U && h0r.generation != h0.generation && !am_anim_is_active(&eng, h0), "reg13 ABA");
    am_anim_cancel(&eng, h0r); am_anim_cancel(&eng, h1s);
}

int main(void) {
    test_review_regressions();
    test_spring_regimes_and_retarget();
    test_decay_detent_and_hero();
    test_64_slots_and_hardening();
    if (g_fails == 0) {
        printf("[PASS] test_anim_engine: all C11/UBSan physics checks passed (sizeof(AmAnimEngine)=%zu B)\n", sizeof(AmAnimEngine));
        return 0;
    }
    fprintf(stderr, "[FAIL] test_anim_engine: %d failure(s)\n", g_fails);
    return 1;
}
