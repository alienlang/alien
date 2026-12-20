/*
 * ext/touch/core/am_anim.c -- Freestanding C11 120 Hz Interruptible Physics
 * & Gesture-Driven Animation Engine ('Zero-JS Reanimated') for AlienTouch.
 *
 * Zero libc malloc/free, zero <math.h>, zero global mutable state.
 * All transcendental functions (sqrt, exp, ln, sincos) are self-contained
 * IEEE-754 double implementations accurate to < 1e-14 relative error.
 */
#include "am_anim.h"

/* ========================================================================= */
/* Freestanding IEEE-754 Double Math Helpers (Zero <math.h> / Zero libc)     */
/* ========================================================================= */

static inline uint64_t am_f64_to_bits(double x) {
    union { double d; uint64_t u; } v;
    v.d = x;
    return v.u;
}

static inline double am_bits_to_f64(uint64_t u) {
    union { double d; uint64_t u; } v;
    v.u = u;
    return v.d;
}

static inline bool am_isfinite_d(double x) {
    return (am_f64_to_bits(x) & 0x7FF0000000000000ULL) != 0x7FF0000000000000ULL;
}

static inline bool am_isfinite_f(float x) { return am_isfinite_d((double)x); }
static inline double am_fabs_d(double x) { return am_bits_to_f64(am_f64_to_bits(x) & 0x7FFFFFFFFFFFFFFFULL); }
static inline double am_clamp_d(double x, double lo, double hi) { return x < lo ? lo : (x > hi ? hi : x); }

static double am_horner_d(double x, const double *c, size_t n) {
    double p = c[0];
    for (size_t i = 1; i < n; ++i) p = c[i] + x * p;
    return p;
}

static inline double am_ldexp_pos(double x, int64_t k) {
    if (k > 1023) return 1.7976931348623157e+308;
    if (k < -1074) return 0.0;
    if (k >= -1022) return x * am_bits_to_f64((uint64_t)(k + 1023) << 52);
    /* Subnormal range: split into two normal power-of-two scales. */
    return (x * am_bits_to_f64(1ULL << 52)) * am_bits_to_f64((uint64_t)(k + 2045) << 52);
}

/* Full 53-bit IEEE-754 square root via exponent halving + 5 Newton steps. */
static double am_sqrt_d(double x) {
    if (!am_isfinite_d(x) || x <= 0.0) return 0.0;
    double post_scale = 1.0;
    if (x < 2.2250738585072014e-308) {
        x *= 1.8014398509481984e+16; /* 2^54 */
        post_scale = 7.450580596923828125e-9; /* 2^-27 */
    }
    uint64_t u = am_f64_to_bits(x);
    int64_t e = (int64_t)((u >> 52) & 0x7FFULL) - 1023;
    double m = am_bits_to_f64((u & 0x000FFFFFFFFFFFFFULL) | (1023ULL << 52));
    if ((e & 1) != 0) { m *= 2.0; e -= 1; }
    double y = (0.58 + 0.36 * m) * am_bits_to_f64((uint64_t)(e / 2 + 1023) << 52);
    for (int i = 0; i < 5; ++i) y = 0.5 * (y + x / y);
    return y * post_scale;
}

/* Full-precision freestanding exp(x) via Cody-Waite reduction + degree-13 Horner. */
static double am_exp_d(double x) {
    static const double c[14] = {
        1.0 / 6227020800.0, 1.0 / 479001600.0, 1.0 / 39916800.0, 1.0 / 3628800.0,
        1.0 / 362880.0, 1.0 / 40320.0, 1.0 / 5040.0, 1.0 / 720.0,
        1.0 / 120.0, 1.0 / 24.0, 1.0 / 6.0, 0.5, 1.0, 1.0
    };
    if (!am_isfinite_d(x)) return (x > 0.0) ? 1.7976931348623157e+308 : 0.0;
    if (x < -745.0) return 0.0;
    if (x > 709.0) return 1.7976931348623157e+308;
    double kf = x * 1.44269504088896340736;
    int64_t k = (kf >= 0.0) ? (int64_t)(kf + 0.5) : (int64_t)(kf - 0.5);
    double dk = (double)k;
    double r = (x - dk * 0.693147180369123816490) - dk * 1.90821492927058770002e-10;
    return am_ldexp_pos(am_horner_d(r, c, 14), k);
}

/* Full-precision freestanding ln(x) for x > 0 via atanh series on [sqrt(0.5), sqrt(2)]. */
static double am_ln_d(double x) {
    static const double c[9] = {
        1.0 / 17.0, 1.0 / 15.0, 1.0 / 13.0, 1.0 / 11.0,
        1.0 / 9.0, 1.0 / 7.0, 1.0 / 5.0, 1.0 / 3.0, 1.0
    };
    if (!am_isfinite_d(x) || x <= 0.0) return -1.0e300;
    int64_t e_bias = 0;
    if (x < 2.2250738585072014e-308) { x *= 1.8014398509481984e+16; e_bias = -54; }
    uint64_t u = am_f64_to_bits(x);
    int64_t e = (int64_t)((u >> 52) & 0x7FFULL) - 1023 + e_bias;
    double m = am_bits_to_f64((u & 0x000FFFFFFFFFFFFFULL) | (1023ULL << 52));
    if (m > 1.41421356237309504880) { m *= 0.5; e += 1; }
    double t = (m - 1.0) / (m + 1.0);
    return (double)e * 0.693147180559945309417 + 2.0 * t * am_horner_d(t * t, c, 9);
}

/* Simultaneous sin/cos via Cody-Waite pi/2 reduction + degree-15/16 Horner. */
static void am_sincos_d(double x, double *out_sin, double *out_cos) {
    static const double cs[7] = {
        -1.0 / 1307674368000.0, 1.0 / 6227020800.0, -1.0 / 39916800.0,
        1.0 / 362880.0, -1.0 / 5040.0, 1.0 / 120.0, -1.0 / 6.0
    };
    static const double cc[8] = {
        1.0 / 20922789888000.0, -1.0 / 87178291200.0, 1.0 / 479001600.0,
        -1.0 / 3628800.0, 1.0 / 40320.0, -1.0 / 720.0, 1.0 / 24.0, -0.5
    };
    if (!am_isfinite_d(x) || am_fabs_d(x) >= 1.0e15) { *out_sin = 0.0; *out_cos = 1.0; return; }
    const double two_pi = 6.28318530717958647693;
    if (am_fabs_d(x) > 1.0e8) x -= (double)(int64_t)(x / two_pi) * two_pi;
    double qf = x * 0.636619772367581343076;
    int64_t q = (qf >= 0.0) ? (int64_t)(qf + 0.5) : (int64_t)(qf - 0.5);
    double dq = (double)q;
    double r = (x - dq * 1.57079632673412561417e+00) - dq * 6.07710050650619224932e-11;
    double r2 = r * r;
    double s = r * (1.0 + r2 * am_horner_d(r2, cs, 7));
    double c = 1.0 + r2 * am_horner_d(r2, cc, 8);
    uint64_t quad = ((uint64_t)q) & 3ULL;
    *out_sin = (quad == 0ULL) ? s : (quad == 1ULL) ? c : (quad == 2ULL) ? -s : -c;
    *out_cos = (quad == 0ULL) ? c : (quad == 1ULL) ? -s : (quad == 2ULL) ? -c : s;
}

static inline uint32_t am_ctz64(uint64_t mask) {
#if defined(__GNUC__) || defined(__clang__)
    return (uint32_t)__builtin_ctzll(mask);
#else
    uint32_t n = 0U;
    while ((mask & 1ULL) == 0ULL) {
        mask >>= 1;
        n += 1U;
    }
    return n;
#endif
}

/* ========================================================================= */
/* Internal Validation, Slot Allocation & Analytical Step Helpers            */
/* ========================================================================= */

static bool am_spring_cfg_valid(AmSpringConfig cfg) {
    if (!am_isfinite_d(cfg.stiffness) || !am_isfinite_d(cfg.damping) ||
        !am_isfinite_d(cfg.mass) || !am_isfinite_d(cfg.pos_eps) || !am_isfinite_d(cfg.vel_eps) ||
        !(cfg.stiffness > 0.0 && cfg.damping >= 0.0 && cfg.mass > 0.0 &&
          cfg.pos_eps >= 0.0 && cfg.vel_eps >= 0.0)) {
        return false;
    }
    double km = cfg.stiffness / cfg.mass;
    /* Halve before dividing: c/m alone overflows for DBL_MAX < c/m <= 2*DBL_MAX, where c/(2m) is finite. */
    double gm = (0.5 * cfg.damping) / cfg.mass;
    return am_isfinite_d(km) && am_isfinite_d(gm) && km > 0.0;
}

static bool am_hero_rect_valid(AmHeroRect r) {
    return am_isfinite_f(r.x) && am_isfinite_f(r.y) && am_isfinite_f(r.w) &&
           am_isfinite_f(r.h) && am_isfinite_f(r.radius) && am_isfinite_f(r.opacity);
}

static uint16_t am_slot_next_gen(AmAnimSlot *s) {
    uint16_t g = (uint16_t)(s->generation + 1U);
    return g == 0U ? 1U : g;
}

static AmAnimSlot *am_alloc_slot_init(AmAnimEngine *eng,
                                      uint32_t node_id,
                                      uint8_t kind,
                                      uint8_t prop_kind,
                                      uint8_t value_format,
                                      uint8_t flags,
                                      double pos,
                                      double vel,
                                      double target,
                                      AmAnimHandle *out_handle) {
    uint64_t free_mask = ~eng->active_mask;
    if (free_mask == 0ULL) return NULL;
    uint32_t idx = am_ctz64(free_mask);
    if (idx >= AM_ANIM_MAX_SLOTS) return NULL;
    AmAnimSlot *s = &eng->slots[idx];
    uint16_t gen = am_slot_next_gen(s);
    eng->active_mask |= (1ULL << idx);
    eng->active_count += 1U;
    s->generation = gen;
    s->pos = pos;
    s->vel = vel;
    s->target = target;
    s->node_id = node_id;
    s->kind = kind;
    s->prop_kind = prop_kind;
    s->value_format = value_format;
    s->flags = flags;
    out_handle->slot = (uint16_t)idx;
    out_handle->generation = gen;
    return s;
}

static void am_deactivate_slot(AmAnimEngine *eng, uint32_t idx) {
    uint64_t bit = 1ULL << idx;
    if ((eng->active_mask & bit) != 0ULL) {
        eng->active_mask &= ~bit;
        if (eng->active_count > 0U) eng->active_count -= 1U;
    }
    eng->slots[idx].kind = (uint8_t)AM_ANIM_NONE;
    /* Bump per-slot generation so retained handles become stale without cross-slot wrap exhaustion. */
    eng->slots[idx].generation = am_slot_next_gen(&eng->slots[idx]);
}

static int am_slot_idx(const AmAnimEngine *eng, AmAnimHandle h) {
    if (eng == NULL || !am_anim_handle_valid(h) || (eng->active_mask & (1ULL << h.slot)) == 0ULL) {
        return -1;
    }
    const AmAnimSlot *s = &eng->slots[h.slot];
    return (s->generation == h.generation && s->kind != (uint8_t)AM_ANIM_NONE) ? (int)h.slot : -1;
}

static const AmAnimSlot *am_lookup_slot_const(const AmAnimEngine *eng, AmAnimHandle h) {
    int idx = am_slot_idx(eng, h);
    return idx < 0 ? NULL : &eng->slots[idx];
}

static AmAnimSlot *am_lookup_slot(AmAnimEngine *eng, AmAnimHandle h) {
    int idx = am_slot_idx(eng, h);
    return idx < 0 ? NULL : &eng->slots[idx];
}

/*
 * Exact analytical damped harmonic oscillator step for:
 *   m * x'' + c * x' + k * x = 0,  x(t) = pos(t) - target.
 * Returns true iff settled at target.
 */
static bool am_step_spring_ode(double *io_pos,
                               double *io_vel,
                               double target,
                               double k,
                               double c,
                               double m,
                               double pos_eps,
                               double vel_eps,
                               double dt_s) {
    double x0 = *io_pos - target;
    double v0 = *io_vel;
    if (dt_s <= 0.0) {
        if (am_fabs_d(x0) <= pos_eps && am_fabs_d(v0) <= vel_eps) goto settle;
        return false;
    }
    double w0 = am_sqrt_d(k / m);
    double gamma = (0.5 * c) / m;
    double zeta = (w0 > 0.0) ? (gamma / w0) : 1.0;
    if (!am_isfinite_d(w0) || w0 <= 0.0 || !am_isfinite_d(gamma)) goto settle;

    double x_new = 0.0, v_new = 0.0;
    bool slow_overdamp = !am_isfinite_d(zeta);
    if (!slow_overdamp && zeta < 1.0 - 1.0e-6) {
        double wd = w0 * am_sqrt_d(1.0 - zeta * zeta);
        double decay = am_exp_d(-gamma * dt_s);
        double b = (v0 + gamma * x0) / wd;
        double s = 0.0, co = 1.0;
        am_sincos_d(wd * dt_s, &s, &co);
        x_new = decay * (x0 * co + b * s);
        v_new = decay * ((b * wd - gamma * x0) * co - (x0 * wd + gamma * b) * s);
    } else if (!slow_overdamp && zeta <= 1.0 + 1.0e-6) {
        double decay = am_exp_d(-w0 * dt_s);
        double b = v0 + w0 * x0;
        double lin = x0 + b * dt_s;
        x_new = decay * lin;
        v_new = decay * (b - w0 * lin);
    } else if (!slow_overdamp) {
        /* For zeta > 1e8, sqrt(zeta^2 - 1) == zeta to 53-bit precision without overflow. */
        double sz = (zeta > 1.0e8) ? zeta : am_sqrt_d(zeta * zeta - 1.0);
        double zs = zeta + sz;
        double r2 = -w0 * zs, r1 = -w0 / zs, diff = r1 - r2;
        if (!am_isfinite_d(diff) || diff <= 0.0) {
            slow_overdamp = true;
        } else {
            double c1 = (v0 - r2 * x0) / diff, c2 = (r1 * x0 - v0) / diff;
            double e1 = am_exp_d(r1 * dt_s), e2 = am_exp_d(r2 * dt_s);
            x_new = c1 * e1 + c2 * e2;
            v_new = c1 * r1 * e1 + c2 * r2 * e2;
        }
    }
    if (slow_overdamp) {
        /* Extreme overdamping: fast mode decays instantaneously, leaving slow root r1 = -k/c. */
        double r1 = (c > 0.0) ? (-k / c) : 0.0;
        double e1 = am_exp_d(r1 * dt_s);
        x_new = x0 * e1;
        v_new = x0 * r1 * e1;
    }

    if (!am_isfinite_d(x_new) || !am_isfinite_d(v_new) ||
        (am_fabs_d(x_new) <= pos_eps && am_fabs_d(v_new) <= vel_eps)) {
        goto settle;
    }
    double next_pos = target + x_new;
    if (!am_isfinite_d(next_pos)) goto settle;
    *io_pos = next_pos;
    *io_vel = v_new;
    return false;

settle:
    *io_pos = target;
    *io_vel = 0.0;
    return true;
}

/* Compute display coordinate for a decay slot (applies rubber-band in overscroll). */
static double am_decay_display_pos(const AmAnimSlot *s) {
    if ((s->flags & (AM_ANIM_FLAG_HAS_BOUNDS | AM_ANIM_FLAG_BOUNCE_BACK)) !=
        (AM_ANIM_FLAG_HAS_BOUNDS | AM_ANIM_FLAG_BOUNCE_BACK)) {
        return s->pos;
    }
    double lo = s->u.decay.min_bound, hi = s->u.decay.max_bound;
    if (s->pos < lo) {
        return lo + am_anim_rubber_band(s->pos - lo, s->u.decay.rubber_dim, s->u.decay.rubber_coeff);
    }
    if (s->pos > hi) {
        return hi + am_anim_rubber_band(s->pos - hi, s->u.decay.rubber_dim, s->u.decay.rubber_coeff);
    }
    return s->pos;
}

static bool am_decay_step_bounce(AmAnimSlot *s, double dt_s, double *out_display_pos) {
    bool settled = am_step_spring_ode(&s->pos, &s->vel, s->target,
                                      (double)s->u.decay.bounce_stiffness,
                                      (double)s->u.decay.bounce_damping,
                                      1.0, AM_ANIM_DEFAULT_POS_EPS, s->u.decay.vel_eps, dt_s);
    *out_display_pos = settled ? s->target : am_decay_display_pos(s);
    return settled;
}

/* Step a decay slot (free exponential friction, bounds clamp, or bounce-back spring). */
static bool am_step_decay(AmAnimSlot *s, double dt_s, double *out_display_pos) {
    const bool bounded = (s->flags & AM_ANIM_FLAG_HAS_BOUNDS) != 0U;
    const bool bounce = (s->flags & AM_ANIM_FLAG_BOUNCE_BACK) != 0U;
    const double lo = s->u.decay.min_bound, hi = s->u.decay.max_bound;

    if ((s->flags & AM_ANIM_FLAG_IN_BOUNCE) != 0U) {
        return am_decay_step_bounce(s, dt_s, out_display_pos);
    }
    if (bounded && (s->pos < lo || s->pos > hi)) {
        double bound = (s->pos < lo) ? lo : hi;
        if (!bounce) { s->pos = bound; s->vel = 0.0; *out_display_pos = bound; return true; }
        s->target = bound;
        s->flags |= (uint8_t)AM_ANIM_FLAG_IN_BOUNCE;
        return am_decay_step_bounce(s, dt_s, out_display_pos);
    }

    /* Exact exponential velocity decay: v(t) = v0 * decel^(1000*t). */
    double k = -1000.0 * am_ln_d(s->u.decay.decel_per_ms);
    if (dt_s > 0.0 && k > 0.0 && am_isfinite_d(k)) {
        double v0 = s->vel, u = k * dt_s, v1 = v0 * am_exp_d(-u);
        double dx = (u < 1.0e-4)
                        ? (v0 * dt_s * (1.0 - u * (0.5 - u * ((1.0 / 6.0) - u * (1.0 / 24.0)))))
                        : ((v0 - v1) / k);
        double next_pos = s->pos + dx;
        if (!am_isfinite_d(next_pos) || !am_isfinite_d(v1)) {
            s->vel = 0.0;
            *out_display_pos = am_isfinite_d(s->pos) ? s->pos : 0.0;
            return true;
        }
        s->pos = next_pos;
        s->vel = v1;
    }

    if (bounded && (s->pos < lo || s->pos > hi)) {
        double bound = (s->pos < lo) ? lo : hi;
        if (!bounce) { s->pos = bound; s->vel = 0.0; *out_display_pos = bound; return true; }
        s->target = bound;
        s->flags |= (uint8_t)AM_ANIM_FLAG_IN_BOUNCE;
        *out_display_pos = am_decay_display_pos(s);
        return false;
    }
    if (am_fabs_d(s->vel) <= s->u.decay.vel_eps) {
        s->vel = 0.0;
        *out_display_pos = s->pos;
        return true;
    }
    *out_display_pos = s->pos;
    return false;
}

/* ========================================================================= */
/* Public Lifecycle & Query API                                              */
/* ========================================================================= */

void am_anim_init(AmAnimEngine *eng) {
    if (eng == NULL) return;
    /* Volatile byte loop avoids compiler libc memset synthesis in freestanding builds. */
    volatile uint8_t *p = (volatile uint8_t *)eng;
    for (size_t i = 0; i < sizeof(AmAnimEngine); ++i) p[i] = 0U;
    eng->next_gen = 1U;
}

uint32_t am_anim_active_count(const AmAnimEngine *eng) { return eng ? eng->active_count : 0U; }
bool am_anim_is_active(const AmAnimEngine *eng, AmAnimHandle handle) { return am_lookup_slot_const(eng, handle) != NULL; }

bool am_anim_cancel(AmAnimEngine *eng, AmAnimHandle handle) {
    if (am_lookup_slot(eng, handle) == NULL) return false;
    am_deactivate_slot(eng, (uint32_t)handle.slot);
    return true;
}

bool am_anim_get_state(const AmAnimEngine *eng, AmAnimHandle handle, double *out_pos, double *out_vel) {
    const AmAnimSlot *s = am_lookup_slot_const(eng, handle);
    if (s == NULL) return false;
    if (out_pos != NULL) *out_pos = (s->kind == (uint8_t)AM_ANIM_DECAY) ? am_decay_display_pos(s) : s->pos;
    if (out_vel != NULL) *out_vel = s->vel;
    return true;
}

/* ========================================================================= */
/* Public Presets & Pure Stateless Physics Primitives                        */
/* ========================================================================= */

AmSpringConfig am_anim_spring_preset(AmSpringPreset preset) {
    AmSpringConfig cfg = { 400.0, 36.0, 1.0, AM_ANIM_DEFAULT_POS_EPS, AM_ANIM_DEFAULT_VEL_EPS };
    if (preset == AM_SPRING_BOUNCY) { cfg.stiffness = 300.0; cfg.damping = 16.0; }
    else if (preset == AM_SPRING_GENTLE) { cfg.stiffness = 120.0; cfg.damping = 20.0; }
    else if (preset == AM_SPRING_STIFF) { cfg.stiffness = 600.0; cfg.damping = 48.0; }
    return cfg;
}

AmDecayConfig am_anim_decay_default(double decel_per_ms) {
    double d = (am_isfinite_d(decel_per_ms) && decel_per_ms > 0.0 && decel_per_ms < 1.0)
                   ? decel_per_ms : AM_ANIM_DECEL_NORMAL;
    AmDecayConfig cfg = { d, 1.0, 0.0, 0.0, 400.0, AM_ANIM_RUBBER_COEFF, false, true };
    return cfg;
}

double am_anim_rubber_band(double offset, double dim, double coeff) {
    if (!am_isfinite_d(offset) || !am_isfinite_d(dim) || !am_isfinite_d(coeff) ||
        dim <= 0.0 || coeff <= 0.0 || offset == 0.0) {
        return 0.0;
    }
    double abs_off = am_fabs_d(offset);
    double ratio = (abs_off * coeff) / dim;
    if (!am_isfinite_d(ratio)) ratio = (abs_off / dim) * coeff;
    double disp = (1.0 - 1.0 / (ratio + 1.0)) * dim;
    return (offset < 0.0) ? -disp : disp;
}

double am_anim_project_resting(double pos, double vel, double decel_per_ms) {
    if (!am_isfinite_d(pos) || !am_isfinite_d(vel) || !am_isfinite_d(decel_per_ms) ||
        decel_per_ms <= 0.0 || decel_per_ms >= 1.0) {
        return am_isfinite_d(pos) ? pos : 0.0;
    }
    double k = -1000.0 * am_ln_d(decel_per_ms);
    if (k <= 0.0 || !am_isfinite_d(k)) return pos;
    double proj = pos + vel / k;
    return am_isfinite_d(proj) ? proj : pos;
}

uint32_t am_anim_pick_detent(double pos, double vel, double decel_per_ms,
                             const double *detents, uint32_t count) {
    if (detents == NULL || count == 0U) return 0U;
    double proj = am_anim_project_resting(pos, vel, decel_per_ms);
    uint32_t best_idx = 0U;
    double best_hdist = 1.7976931348623157e+308;
    bool found = false;
    for (uint32_t i = 0U; i < count; ++i) {
        if (!am_isfinite_d(detents[i])) continue;
        /* Half-scaled distance never overflows to +Inf for any finite (d, proj). */
        double hdist = am_fabs_d(detents[i] * 0.5 - proj * 0.5);
        if (!found || hdist < best_hdist) { best_hdist = hdist; best_idx = i; found = true; }
    }
    return best_idx;
}

static inline float am_hero_lerp(float a, float b, double t, double lo, double hi) {
    return (float)am_clamp_d((double)a + ((double)b - (double)a) * t, lo, hi);
}

AmHeroRect am_anim_hero_eval(const AmHeroRect *from, const AmHeroRect *to, double progress) {
    AmHeroRect out = { 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f };
    if (from == NULL || to == NULL || !am_hero_rect_valid(*from) || !am_hero_rect_valid(*to) ||
        !am_isfinite_d(progress)) {
        return out;
    }
    double t = am_clamp_d(progress, -0.5, 1.5);
    const double lim = 3.4e38;
    out.x = am_hero_lerp(from->x, to->x, t, -lim, lim);
    out.y = am_hero_lerp(from->y, to->y, t, -lim, lim);
    out.w = am_hero_lerp(from->w, to->w, t, 0.0, lim);
    out.h = am_hero_lerp(from->h, to->h, t, 0.0, lim);
    out.radius = am_hero_lerp(from->radius, to->radius, t, 0.0, lim);
    out.opacity = am_hero_lerp(from->opacity, to->opacity, t, 0.0, 1.0);
    return out;
}

int32_t am_anim_to_fixed(double value, AmAnimValueFormat fmt) {
    if (!am_isfinite_d(value)) return 0;
    double scaled = value * ((fmt == AM_ANIM_FMT_Q8) ? 256.0 : 16.0);
    const double lim = 2147483520.0;
    if (scaled >= lim) return 2147483520;
    if (scaled <= -lim) return -2147483520;
    return (int32_t)((scaled >= 0.0) ? (scaled + 0.5) : (scaled - 0.5));
}

/* ========================================================================= */
/* Public Stateful Slot Launch, Retargeting & 120 Hz Tick                    */
/* ========================================================================= */

AmAnimHandle am_anim_spring_start(AmAnimEngine *eng, uint32_t node_id, uint8_t prop_kind,
                                  uint8_t value_format, double pos, double vel,
                                  double target, AmSpringConfig cfg) {
    if (eng == NULL || !am_isfinite_d(pos) || !am_isfinite_d(vel) ||
        !am_isfinite_d(target) || !am_spring_cfg_valid(cfg)) {
        return AM_ANIM_INVALID_HANDLE;
    }
    AmAnimHandle h = AM_ANIM_INVALID_HANDLE;
    AmAnimSlot *s = am_alloc_slot_init(eng, node_id, (uint8_t)AM_ANIM_SPRING, prop_kind,
                                       value_format, 0U, pos, vel, target, &h);
    if (s == NULL) return AM_ANIM_INVALID_HANDLE;
    s->u.spring.stiffness = cfg.stiffness;
    s->u.spring.damping = cfg.damping;
    s->u.spring.mass = cfg.mass;
    s->u.spring.pos_eps = cfg.pos_eps;
    s->u.spring.vel_eps = cfg.vel_eps;
    return h;
}

bool am_anim_spring_retarget(AmAnimEngine *eng, AmAnimHandle handle, double new_target) {
    if (!am_isfinite_d(new_target)) return false;
    AmAnimSlot *s = am_lookup_slot(eng, handle);
    if (s == NULL || s->kind != (uint8_t)AM_ANIM_SPRING) return false;
    s->target = new_target;
    return true;
}

AmAnimHandle am_anim_decay_start(AmAnimEngine *eng, uint32_t node_id, uint8_t prop_kind,
                                 uint8_t value_format, double pos, double vel, AmDecayConfig cfg) {
    if (eng == NULL || !am_isfinite_d(pos) || !am_isfinite_d(vel) ||
        !am_isfinite_d(cfg.decel_per_ms) || !am_isfinite_d(cfg.vel_eps) ||
        cfg.decel_per_ms <= 0.0 || cfg.decel_per_ms >= 1.0 || cfg.vel_eps < 0.0) {
        return AM_ANIM_INVALID_HANDLE;
    }
    if (cfg.has_bounds &&
        (!am_isfinite_d(cfg.min_bound) || !am_isfinite_d(cfg.max_bound) ||
         cfg.min_bound > cfg.max_bound ||
         (cfg.bounce_back && (!am_isfinite_d(cfg.rubber_dim) || !am_isfinite_d(cfg.rubber_coeff) ||
                              cfg.rubber_dim <= 0.0 || cfg.rubber_coeff <= 0.0)))) {
        return AM_ANIM_INVALID_HANDLE;
    }
    uint8_t flags = cfg.has_bounds
                        ? (uint8_t)(AM_ANIM_FLAG_HAS_BOUNDS | (cfg.bounce_back ? AM_ANIM_FLAG_BOUNCE_BACK : 0U))
                        : 0U;
    AmAnimHandle h = AM_ANIM_INVALID_HANDLE;
    AmAnimSlot *s = am_alloc_slot_init(eng, node_id, (uint8_t)AM_ANIM_DECAY, prop_kind,
                                       value_format, flags, pos, vel, pos, &h);
    if (s == NULL) return AM_ANIM_INVALID_HANDLE;
    s->u.decay.decel_per_ms = cfg.decel_per_ms;
    s->u.decay.min_bound = cfg.min_bound;
    s->u.decay.max_bound = cfg.max_bound;
    s->u.decay.rubber_dim = cfg.rubber_dim;
    s->u.decay.rubber_coeff = cfg.rubber_coeff;
    s->u.decay.vel_eps = cfg.vel_eps;
    s->u.decay.bounce_stiffness = 220.0f;
    s->u.decay.bounce_damping = 28.0f;
    return h;
}

AmAnimHandle am_anim_snap_detent(AmAnimEngine *eng, uint32_t node_id, uint8_t prop_kind,
                                 uint8_t value_format, double pos, double vel,
                                 double decel_per_ms, const double *detents, uint32_t detent_count,
                                 AmSpringConfig cfg, uint32_t *out_detent_idx) {
    if (eng == NULL || detents == NULL || detent_count == 0U ||
        !am_isfinite_d(pos) || !am_isfinite_d(vel) ||
        !am_isfinite_d(decel_per_ms) || decel_per_ms <= 0.0 || decel_per_ms >= 1.0) {
        return AM_ANIM_INVALID_HANDLE;
    }
    uint32_t best_idx = am_anim_pick_detent(pos, vel, decel_per_ms, detents, detent_count);
    double target = detents[best_idx];
    if (!am_isfinite_d(target)) return AM_ANIM_INVALID_HANDLE;
    if (out_detent_idx != NULL) *out_detent_idx = best_idx;
    return am_anim_spring_start(eng, node_id, prop_kind, value_format, pos, vel, target, cfg);
}

AmAnimHandle am_anim_hero_start(AmAnimEngine *eng, uint32_t node_id, AmHeroRect from, AmHeroRect to,
                                double initial_progress, double initial_vel, double target_progress,
                                AmSpringConfig cfg) {
    if (eng == NULL || !am_hero_rect_valid(from) || !am_hero_rect_valid(to) ||
        !am_isfinite_d(initial_progress) || !am_isfinite_d(initial_vel) ||
        !am_isfinite_d(target_progress) || !am_spring_cfg_valid(cfg) ||
        cfg.stiffness < 1.0e-18 || cfg.stiffness > 1.0e18 || cfg.damping > 1.0e18 ||
        cfg.mass < 1.0e-18 || cfg.mass > 1.0e18 || cfg.pos_eps > 1.0e18 || cfg.vel_eps > 1.0e18) {
        return AM_ANIM_INVALID_HANDLE;
    }
    AmAnimHandle h = AM_ANIM_INVALID_HANDLE;
    AmAnimSlot *s = am_alloc_slot_init(eng, node_id, (uint8_t)AM_ANIM_HERO,
                                       (uint8_t)AM_ANIM_PROP_HERO_PROGRESS_Q8,
                                       (uint8_t)AM_ANIM_FMT_Q8, 0U,
                                       initial_progress, initial_vel, target_progress, &h);
    if (s == NULL) return AM_ANIM_INVALID_HANDLE;
    s->u.hero.from = from;
    s->u.hero.to = to;
    s->u.hero.stiffness = (float)cfg.stiffness;
    s->u.hero.damping = (float)cfg.damping;
    s->u.hero.mass = (float)cfg.mass;
    float fpe = (float)cfg.pos_eps, fve = (float)cfg.vel_eps;
    s->u.hero.pos_eps = (fpe > 0.0f) ? fpe : (float)AM_ANIM_HERO_POS_EPS;
    s->u.hero.vel_eps = (fve > 0.0f) ? fve : (float)AM_ANIM_HERO_VEL_EPS;
    return h;
}

bool am_anim_hero_get_rect(const AmAnimEngine *eng, AmAnimHandle handle, AmHeroRect *out_rect) {
    if (out_rect == NULL) return false;
    const AmAnimSlot *s = am_lookup_slot_const(eng, handle);
    if (s == NULL || s->kind != (uint8_t)AM_ANIM_HERO) return false;
    *out_rect = am_anim_hero_eval(&s->u.hero.from, &s->u.hero.to, s->pos);
    return true;
}

uint32_t am_anim_tick(AmAnimEngine *eng, uint32_t dt_us, AmAnimOut *out, uint32_t out_cap) {
    if (eng == NULL || eng->active_mask == 0ULL) return 0U;
    double dt_s = (double)dt_us * 1.0e-6;
    if (dt_s > 60.0) dt_s = 60.0;

    uint64_t mask = eng->active_mask;
    uint32_t ticked = 0U, written = 0U;
    while (mask != 0ULL) {
        uint32_t idx = am_ctz64(mask);
        mask &= (mask - 1ULL);
        AmAnimSlot *s = &eng->slots[idx];

        double emit_val = s->pos;
        bool settled = false;
        if (s->kind == (uint8_t)AM_ANIM_SPRING) {
            settled = am_step_spring_ode(&s->pos, &s->vel, s->target, s->u.spring.stiffness,
                                         s->u.spring.damping, s->u.spring.mass,
                                         s->u.spring.pos_eps, s->u.spring.vel_eps, dt_s);
            emit_val = s->pos;
        } else if (s->kind == (uint8_t)AM_ANIM_DECAY) {
            settled = am_step_decay(s, dt_s, &emit_val);
        } else if (s->kind == (uint8_t)AM_ANIM_HERO) {
            settled = am_step_spring_ode(&s->pos, &s->vel, s->target, (double)s->u.hero.stiffness,
                                         (double)s->u.hero.damping, (double)s->u.hero.mass,
                                         (double)s->u.hero.pos_eps, (double)s->u.hero.vel_eps, dt_s);
            emit_val = s->pos;
        } else {
            am_deactivate_slot(eng, idx);
            continue;
        }

        ticked += 1U;
        bool emitted = (out == NULL);
        if (out != NULL && written < out_cap) {
            out[written].node_id = s->node_id;
            out[written].prop_kind = s->prop_kind;
            out[written].value_format = s->value_format;
            out[written].settled = settled ? 1U : 0U;
            out[written].slot_index = (uint8_t)idx;
            out[written].value = am_anim_to_fixed(emit_val, (AmAnimValueFormat)s->value_format);
            written += 1U;
            emitted = true;
        }
        /* Keep a settled slot alive if out_cap truncated its final target record. */
        if (settled && emitted) am_deactivate_slot(eng, idx);
    }

    eng->total_ticks += 1ULL;
    return (out != NULL) ? written : ticked;
}
