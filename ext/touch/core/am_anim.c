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
    union {
        double d;
        uint64_t u;
    } v;
    v.d = x;
    return v.u;
}

static inline double am_bits_to_f64(uint64_t u) {
    union {
        double d;
        uint64_t u;
    } v;
    v.u = u;
    return v.d;
}

static inline bool am_isfinite_d(double x) {
    return (am_f64_to_bits(x) & 0x7FF0000000000000ULL) != 0x7FF0000000000000ULL;
}

static inline bool am_isfinite_f(float x) {
    return am_isfinite_d((double)x);
}

static inline double am_fabs_d(double x) {
    return am_bits_to_f64(am_f64_to_bits(x) & 0x7FFFFFFFFFFFFFFFULL);
}

static inline double am_clamp_d(double x, double lo, double hi) {
    if (x < lo) {
        return lo;
    }
    if (x > hi) {
        return hi;
    }
    return x;
}

static inline double am_ldexp_pos(double x, int64_t k) {
    if (k > 1023) {
        return 1.7976931348623157e+308;
    }
    if (k < -1074) {
        return 0.0;
    }
    if (k >= -1022) {
        uint64_t bits = (uint64_t)(k + 1023) << 52;
        return x * am_bits_to_f64(bits);
    }
    /* Subnormal range: split into two normal power-of-two scales. */
    int64_t k2 = k + 1022;
    uint64_t b1 = (uint64_t)(1ULL) << 52; /* 2^-1022 */
    uint64_t b2 = (uint64_t)(k2 + 1023) << 52;
    return (x * am_bits_to_f64(b1)) * am_bits_to_f64(b2);
}

/* Full 53-bit IEEE-754 square root via exponent halving + 5 Newton steps. */
static double am_sqrt_d(double x) {
    if (!am_isfinite_d(x) || x <= 0.0) {
        return 0.0;
    }
    double post_scale = 1.0;
    if (x < 2.2250738585072014e-308) {
        x *= 1.8014398509481984e+16; /* 2^54 */
        post_scale = 7.450580596923828125e-9; /* 2^-27 */
    }
    uint64_t u = am_f64_to_bits(x);
    int64_t e = (int64_t)((u >> 52) & 0x7FFULL) - 1023;
    double m = am_bits_to_f64((u & 0x000FFFFFFFFFFFFFULL) | (1023ULL << 52));
    if ((e & 1) != 0) {
        m *= 2.0;
        e -= 1;
    }
    int64_t he = e / 2;
    double y = 0.58 + 0.36 * m;
    y *= am_bits_to_f64((uint64_t)(he + 1023) << 52);
    /* Five Newton-Raphson iterations converge to full 53-bit precision. */
    y = 0.5 * (y + x / y);
    y = 0.5 * (y + x / y);
    y = 0.5 * (y + x / y);
    y = 0.5 * (y + x / y);
    y = 0.5 * (y + x / y);
    return y * post_scale;
}

/* Full-precision freestanding exp(x) via Cody-Waite reduction + degree-13 Horner. */
static double am_exp_d(double x) {
    if (!am_isfinite_d(x)) {
        return (x > 0.0) ? 1.7976931348623157e+308 : 0.0;
    }
    if (x < -745.0) {
        return 0.0;
    }
    if (x > 709.0) {
        return 1.7976931348623157e+308;
    }
    const double inv_ln2 = 1.44269504088896340736;
    const double ln2_hi = 0.693147180369123816490;
    const double ln2_lo = 1.90821492927058770002e-10;
    double kf = x * inv_ln2;
    int64_t k = (kf >= 0.0) ? (int64_t)(kf + 0.5) : (int64_t)(kf - 0.5);
    double dk = (double)k;
    double r = (x - dk * ln2_hi) - dk * ln2_lo;
    double p = 1.0 / 6227020800.0;
    p = 1.0 / 479001600.0 + r * p;
    p = 1.0 / 39916800.0 + r * p;
    p = 1.0 / 3628800.0 + r * p;
    p = 1.0 / 362880.0 + r * p;
    p = 1.0 / 40320.0 + r * p;
    p = 1.0 / 5040.0 + r * p;
    p = 1.0 / 720.0 + r * p;
    p = 1.0 / 120.0 + r * p;
    p = 1.0 / 24.0 + r * p;
    p = 1.0 / 6.0 + r * p;
    p = 0.5 + r * p;
    p = 1.0 + r * p;
    p = 1.0 + r * p;
    return am_ldexp_pos(p, k);
}

/* Full-precision freestanding ln(x) for x > 0 via atanh series on [sqrt(0.5), sqrt(2)]. */
static double am_ln_d(double x) {
    if (!am_isfinite_d(x) || x <= 0.0) {
        return -1.0e300;
    }
    int64_t e_bias = 0;
    if (x < 2.2250738585072014e-308) {
        x *= 1.8014398509481984e+16; /* 2^54 */
        e_bias = -54;
    }
    uint64_t u = am_f64_to_bits(x);
    int64_t e = (int64_t)((u >> 52) & 0x7FFULL) - 1023 + e_bias;
    double m = am_bits_to_f64((u & 0x000FFFFFFFFFFFFFULL) | (1023ULL << 52));
    if (m > 1.41421356237309504880) {
        m *= 0.5;
        e += 1;
    }
    double t = (m - 1.0) / (m + 1.0);
    double t2 = t * t;
    double s = 1.0 / 17.0;
    s = 1.0 / 15.0 + t2 * s;
    s = 1.0 / 13.0 + t2 * s;
    s = 1.0 / 11.0 + t2 * s;
    s = 1.0 / 9.0 + t2 * s;
    s = 1.0 / 7.0 + t2 * s;
    s = 1.0 / 5.0 + t2 * s;
    s = 1.0 / 3.0 + t2 * s;
    s = 1.0 + t2 * s;
    const double ln2 = 0.693147180559945309417;
    return (double)e * ln2 + 2.0 * t * s;
}

/* Simultaneous sin/cos via Cody-Waite pi/2 reduction + degree-15/16 Horner. */
static void am_sincos_d(double x, double *out_sin, double *out_cos) {
    if (!am_isfinite_d(x)) {
        *out_sin = 0.0;
        *out_cos = 1.0;
        return;
    }
    /* Guard huge arguments without overflow in int64 quadrant cast. */
    const double two_pi = 6.28318530717958647693;
    if (am_fabs_d(x) >= 1.0e15) {
        *out_sin = 0.0;
        *out_cos = 1.0;
        return;
    }
    if (am_fabs_d(x) > 1.0e8) {
        double turns = x / two_pi;
        double whole = (double)(int64_t)turns;
        x -= whole * two_pi;
    }
    const double inv_pio2 = 0.636619772367581343076;
    const double pio2_hi = 1.57079632673412561417e+00;
    const double pio2_lo = 6.07710050650619224932e-11;

    double qf = x * inv_pio2;
    int64_t q = (qf >= 0.0) ? (int64_t)(qf + 0.5) : (int64_t)(qf - 0.5);
    double dq = (double)q;
    double r = (x - dq * pio2_hi) - dq * pio2_lo;
    double r2 = r * r;

    double ps = -1.0 / 1307674368000.0;
    ps = 1.0 / 6227020800.0 + r2 * ps;
    ps = -1.0 / 39916800.0 + r2 * ps;
    ps = 1.0 / 362880.0 + r2 * ps;
    ps = -1.0 / 5040.0 + r2 * ps;
    ps = 1.0 / 120.0 + r2 * ps;
    ps = -1.0 / 6.0 + r2 * ps;
    double s = r * (1.0 + r2 * ps);

    double pc = 1.0 / 20922789888000.0;
    pc = -1.0 / 87178291200.0 + r2 * pc;
    pc = 1.0 / 479001600.0 + r2 * pc;
    pc = -1.0 / 3628800.0 + r2 * pc;
    pc = 1.0 / 40320.0 + r2 * pc;
    pc = -1.0 / 720.0 + r2 * pc;
    pc = 1.0 / 24.0 + r2 * pc;
    pc = -0.5 + r2 * pc;
    double c = 1.0 + r2 * pc;

    uint64_t quad = ((uint64_t)q) & 3ULL;
    switch (quad) {
        case 0ULL:
            *out_sin = s;
            *out_cos = c;
            break;
        case 1ULL:
            *out_sin = c;
            *out_cos = -s;
            break;
        case 2ULL:
            *out_sin = -s;
            *out_cos = -c;
            break;
        default:
            *out_sin = -c;
            *out_cos = s;
            break;
    }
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
        !am_isfinite_d(cfg.mass) || !am_isfinite_d(cfg.pos_eps) ||
        !am_isfinite_d(cfg.vel_eps)) {
        return false;
    }
    if (!(cfg.stiffness > 0.0 && cfg.damping >= 0.0 && cfg.mass > 0.0 &&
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

static bool am_alloc_slot(AmAnimEngine *eng, uint32_t *out_idx, AmAnimHandle *out_handle) {
    uint64_t free_mask = ~eng->active_mask;
    if (free_mask == 0ULL) {
        return false;
    }
    uint32_t idx = am_ctz64(free_mask);
    if (idx >= AM_ANIM_MAX_SLOTS) {
        return false;
    }
    uint16_t gen = am_slot_next_gen(&eng->slots[idx]);
    eng->active_mask |= (1ULL << idx);
    eng->active_count += 1U;
    eng->slots[idx].generation = gen;
    *out_idx = idx;
    out_handle->slot = (uint16_t)idx;
    out_handle->generation = gen;
    return true;
}

static void am_deactivate_slot(AmAnimEngine *eng, uint32_t idx) {
    uint64_t bit = 1ULL << idx;
    if ((eng->active_mask & bit) != 0ULL) {
        eng->active_mask &= ~bit;
        if (eng->active_count > 0U) {
            eng->active_count -= 1U;
        }
    }
    eng->slots[idx].kind = (uint8_t)AM_ANIM_NONE;
    /* Bump per-slot generation so retained handles become stale without cross-slot wrap exhaustion. */
    eng->slots[idx].generation = am_slot_next_gen(&eng->slots[idx]);
}

static const AmAnimSlot *am_lookup_slot_const(const AmAnimEngine *eng, AmAnimHandle h) {
    if (eng == NULL || !am_anim_handle_valid(h)) {
        return NULL;
    }
    if ((eng->active_mask & (1ULL << h.slot)) == 0ULL) {
        return NULL;
    }
    const AmAnimSlot *s = &eng->slots[h.slot];
    if (s->generation != h.generation || s->kind == (uint8_t)AM_ANIM_NONE) {
        return NULL;
    }
    return s;
}

static AmAnimSlot *am_lookup_slot(AmAnimEngine *eng, AmAnimHandle h) {
    if (eng == NULL || !am_anim_handle_valid(h)) {
        return NULL;
    }
    if ((eng->active_mask & (1ULL << h.slot)) == 0ULL) {
        return NULL;
    }
    AmAnimSlot *s = &eng->slots[h.slot];
    if (s->generation != h.generation || s->kind == (uint8_t)AM_ANIM_NONE) {
        return NULL;
    }
    return s;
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
        if (am_fabs_d(x0) <= pos_eps && am_fabs_d(v0) <= vel_eps) {
            *io_pos = target;
            *io_vel = 0.0;
            return true;
        }
        return false;
    }

    double w0 = am_sqrt_d(k / m);
    double gamma = (0.5 * c) / m; /* overflows only when c/(2m) itself does (see am_spring_cfg_valid) */
    double zeta = (w0 > 0.0) ? (gamma / w0) : 1.0;
    if (!am_isfinite_d(w0) || w0 <= 0.0 || !am_isfinite_d(gamma)) {
        *io_pos = target;
        *io_vel = 0.0;
        return true;
    }

    double x_new = 0.0;
    double v_new = 0.0;

    if (!am_isfinite_d(zeta)) {
        /* Extreme overdamping (zeta overflowed to +Inf with finite w0, gamma):
         * fast mode decays instantaneously, leaving the slow root r1 = -k/c. */
        double r1 = (c > 0.0) ? (-k / c) : 0.0;
        double e1 = am_exp_d(r1 * dt_s);
        x_new = x0 * e1;
        v_new = x0 * r1 * e1;
    } else if (zeta < 1.0 - 1.0e-6) {
        /* Under-damped: oscillatory exponential envelope. */
        double wd = w0 * am_sqrt_d(1.0 - zeta * zeta);
        double decay = am_exp_d(-gamma * dt_s);
        double a = x0;
        double b = (v0 + gamma * x0) / wd;
        double s = 0.0;
        double co = 1.0;
        am_sincos_d(wd * dt_s, &s, &co);
        x_new = decay * (a * co + b * s);
        v_new = decay * ((b * wd - gamma * a) * co - (a * wd + gamma * b) * s);
    } else if (zeta <= 1.0 + 1.0e-6) {
        /* Critically damped: fastest non-oscillatory return. */
        double decay = am_exp_d(-w0 * dt_s);
        double a = x0;
        double b = v0 + w0 * x0;
        double lin = a + b * dt_s;
        x_new = decay * lin;
        v_new = decay * (b - w0 * lin);
    } else {
        /* Over-damped: dual real negative exponential roots r2 < r1 < 0.
         * For zeta > 1e8, sqrt(zeta^2 - 1) == zeta to 53-bit precision without
         * overflowing zeta*zeta (e.g. zeta > 1.34e154). Rationalize r1 = -w0/(zeta+sz). */
        double sz = (zeta > 1.0e8) ? zeta : am_sqrt_d(zeta * zeta - 1.0);
        double zs = zeta + sz;
        double r2 = -w0 * zs;
        double r1 = -w0 / zs;
        double diff = r1 - r2; /* 2 * w0 * sz > 0 */
        if (!am_isfinite_d(diff) || diff <= 0.0) {
            /* Extreme w0*zs overflow: fast root e2 = exp(-Inf) = 0, slow root r1 = -k/c. */
            double r1_slow = (c > 0.0) ? (-k / c) : 0.0;
            double e1 = am_exp_d(r1_slow * dt_s);
            x_new = x0 * e1;
            v_new = x0 * r1_slow * e1;
        } else {
            double c1 = (v0 - r2 * x0) / diff;
            double c2 = (r1 * x0 - v0) / diff;
            double e1 = am_exp_d(r1 * dt_s);
            double e2 = am_exp_d(r2 * dt_s);
            x_new = c1 * e1 + c2 * e2;
            v_new = c1 * r1 * e1 + c2 * r2 * e2;
        }
    }

    if (!am_isfinite_d(x_new) || !am_isfinite_d(v_new)) {
        *io_pos = target;
        *io_vel = 0.0;
        return true;
    }

    if (am_fabs_d(x_new) <= pos_eps && am_fabs_d(v_new) <= vel_eps) {
        *io_pos = target;
        *io_vel = 0.0;
        return true;
    }

    double next_pos = target + x_new;
    if (!am_isfinite_d(next_pos)) {
        *io_pos = target;
        *io_vel = 0.0;
        return true;
    }

    *io_pos = next_pos;
    *io_vel = v_new;
    return false;
}

/* Compute display coordinate for a decay slot (applies rubber-band in overscroll). */
static double am_decay_display_pos(const AmAnimSlot *s) {
    if ((s->flags & AM_ANIM_FLAG_HAS_BOUNDS) == 0U ||
        (s->flags & AM_ANIM_FLAG_BOUNCE_BACK) == 0U) {
        return s->pos;
    }
    double lo = s->u.decay.min_bound;
    double hi = s->u.decay.max_bound;
    if (s->pos < lo) {
        return lo + am_anim_rubber_band(s->pos - lo, s->u.decay.rubber_dim,
                                        s->u.decay.rubber_coeff);
    }
    if (s->pos > hi) {
        return hi + am_anim_rubber_band(s->pos - hi, s->u.decay.rubber_dim,
                                        s->u.decay.rubber_coeff);
    }
    return s->pos;
}

/* Step a decay slot (free exponential friction, bounds clamp, or bounce-back spring). */
static bool am_step_decay(AmAnimSlot *s, double dt_s, double *out_display_pos) {
    const bool bounded = (s->flags & AM_ANIM_FLAG_HAS_BOUNDS) != 0U;
    const bool bounce = (s->flags & AM_ANIM_FLAG_BOUNCE_BACK) != 0U;
    const double lo = s->u.decay.min_bound;
    const double hi = s->u.decay.max_bound;

    /* Already in bounce-back spring phase: integrate analytically toward boundary target. */
    if ((s->flags & AM_ANIM_FLAG_IN_BOUNCE) != 0U) {
        bool settled = am_step_spring_ode(&s->pos, &s->vel, s->target,
                                          (double)s->u.decay.bounce_stiffness,
                                          (double)s->u.decay.bounce_damping,
                                          1.0, AM_ANIM_DEFAULT_POS_EPS,
                                          s->u.decay.vel_eps, dt_s);
        *out_display_pos = settled ? s->target : am_decay_display_pos(s);
        return settled;
    }

    /* Check if started outside bounds before advancing. */
    if (bounded && (s->pos < lo || s->pos > hi)) {
        double bound = (s->pos < lo) ? lo : hi;
        if (!bounce) {
            s->pos = bound;
            s->vel = 0.0;
            *out_display_pos = bound;
            return true;
        }
        s->target = bound;
        s->flags |= (uint8_t)AM_ANIM_FLAG_IN_BOUNCE;
        bool settled = am_step_spring_ode(&s->pos, &s->vel, s->target,
                                          (double)s->u.decay.bounce_stiffness,
                                          (double)s->u.decay.bounce_damping,
                                          1.0, AM_ANIM_DEFAULT_POS_EPS,
                                          s->u.decay.vel_eps, dt_s);
        *out_display_pos = settled ? s->target : am_decay_display_pos(s);
        return settled;
    }

    /* Exact exponential velocity decay: v(t) = v0 * decel^(1000*t). */
    double k = -1000.0 * am_ln_d(s->u.decay.decel_per_ms);
    if (dt_s > 0.0 && k > 0.0 && am_isfinite_d(k)) {
        double v0 = s->vel;
        double u = k * dt_s;
        double decay = am_exp_d(-u);
        double v1 = v0 * decay;
        /* Avoid catastrophic cancellation in (v0 - v1)/k when u = k*dt_s is small. */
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

    /* Check boundary crossing after free decay step. */
    if (bounded && (s->pos < lo || s->pos > hi)) {
        double bound = (s->pos < lo) ? lo : hi;
        if (!bounce) {
            s->pos = bound;
            s->vel = 0.0;
            *out_display_pos = bound;
            return true;
        }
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
    if (eng == NULL) {
        return;
    }
    /* Volatile byte loop avoids compiler libc memset synthesis in freestanding builds. */
    volatile uint8_t *p = (volatile uint8_t *)eng;
    for (size_t i = 0; i < sizeof(AmAnimEngine); ++i) {
        p[i] = 0U;
    }
    eng->next_gen = 1U;
}

uint32_t am_anim_active_count(const AmAnimEngine *eng) {
    if (eng == NULL) {
        return 0U;
    }
    return eng->active_count;
}

bool am_anim_is_active(const AmAnimEngine *eng, AmAnimHandle handle) {
    return am_lookup_slot_const(eng, handle) != NULL;
}

bool am_anim_cancel(AmAnimEngine *eng, AmAnimHandle handle) {
    AmAnimSlot *s = am_lookup_slot(eng, handle);
    if (s == NULL) {
        return false;
    }
    am_deactivate_slot(eng, (uint32_t)handle.slot);
    return true;
}

bool am_anim_get_state(const AmAnimEngine *eng,
                       AmAnimHandle handle,
                       double *out_pos,
                       double *out_vel) {
    const AmAnimSlot *s = am_lookup_slot_const(eng, handle);
    if (s == NULL) {
        return false;
    }
    if (out_pos != NULL) {
        *out_pos = (s->kind == (uint8_t)AM_ANIM_DECAY) ? am_decay_display_pos(s) : s->pos;
    }
    if (out_vel != NULL) {
        *out_vel = s->vel;
    }
    return true;
}

/* ========================================================================= */
/* Public Presets & Pure Stateless Physics Primitives                        */
/* ========================================================================= */

AmSpringConfig am_anim_spring_preset(AmSpringPreset preset) {
    AmSpringConfig cfg;
    cfg.mass = 1.0;
    cfg.pos_eps = AM_ANIM_DEFAULT_POS_EPS;
    cfg.vel_eps = AM_ANIM_DEFAULT_VEL_EPS;
    switch (preset) {
        case AM_SPRING_BOUNCY:
            cfg.stiffness = 300.0;
            cfg.damping = 16.0;
            break;
        case AM_SPRING_GENTLE:
            cfg.stiffness = 120.0;
            cfg.damping = 20.0;
            break;
        case AM_SPRING_STIFF:
            cfg.stiffness = 600.0;
            cfg.damping = 48.0;
            break;
        case AM_SPRING_SNAPPY:
        default:
            cfg.stiffness = 400.0;
            cfg.damping = 36.0;
            break;
    }
    return cfg;
}

AmDecayConfig am_anim_decay_default(double decel_per_ms) {
    AmDecayConfig cfg;
    cfg.decel_per_ms = (am_isfinite_d(decel_per_ms) && decel_per_ms > 0.0 && decel_per_ms < 1.0)
                           ? decel_per_ms
                           : AM_ANIM_DECEL_NORMAL;
    cfg.vel_eps = 1.0;
    cfg.min_bound = 0.0;
    cfg.max_bound = 0.0;
    cfg.rubber_dim = 400.0;
    cfg.rubber_coeff = AM_ANIM_RUBBER_COEFF;
    cfg.has_bounds = false;
    cfg.bounce_back = true;
    return cfg;
}

double am_anim_rubber_band(double offset, double dim, double coeff) {
    if (!am_isfinite_d(offset) || !am_isfinite_d(dim) || !am_isfinite_d(coeff) ||
        dim <= 0.0 || coeff <= 0.0) {
        return 0.0;
    }
    if (offset == 0.0) {
        return 0.0;
    }
    double sign = (offset < 0.0) ? -1.0 : 1.0;
    double abs_off = am_fabs_d(offset);
    double ratio = (abs_off * coeff) / dim;
    if (!am_isfinite_d(ratio)) {
        ratio = (abs_off / dim) * coeff;
    }
    double disp = (1.0 - 1.0 / (ratio + 1.0)) * dim;
    return sign * disp;
}

double am_anim_project_resting(double pos, double vel, double decel_per_ms) {
    if (!am_isfinite_d(pos) || !am_isfinite_d(vel) || !am_isfinite_d(decel_per_ms) ||
        decel_per_ms <= 0.0 || decel_per_ms >= 1.0) {
        return am_isfinite_d(pos) ? pos : 0.0;
    }
    double k = -1000.0 * am_ln_d(decel_per_ms);
    if (k <= 0.0 || !am_isfinite_d(k)) {
        return pos;
    }
    double proj = pos + vel / k;
    return am_isfinite_d(proj) ? proj : pos;
}

uint32_t am_anim_pick_detent(double pos,
                             double vel,
                             double decel_per_ms,
                             const double *detents,
                             uint32_t count) {
    if (detents == NULL || count == 0U) {
        return 0U;
    }
    double proj = am_anim_project_resting(pos, vel, decel_per_ms);
    uint32_t best_idx = 0U;
    double best_hdist = 1.7976931348623157e+308;
    bool found = false;
    for (uint32_t i = 0U; i < count; ++i) {
        double d = detents[i];
        if (!am_isfinite_d(d)) {
            continue;
        }
        /* Half-scaled distance never overflows to +Inf for any finite (d, proj). */
        double hdist = am_fabs_d(d * 0.5 - proj * 0.5);
        if (!found || hdist < best_hdist) {
            best_hdist = hdist;
            best_idx = i;
            found = true;
        }
    }
    return best_idx;
}

AmHeroRect am_anim_hero_eval(const AmHeroRect *from,
                             const AmHeroRect *to,
                             double progress) {
    AmHeroRect out;
    out.x = 0.0f;
    out.y = 0.0f;
    out.w = 0.0f;
    out.h = 0.0f;
    out.radius = 0.0f;
    out.opacity = 0.0f;
    if (from == NULL || to == NULL || !am_hero_rect_valid(*from) || !am_hero_rect_valid(*to) ||
        !am_isfinite_d(progress)) {
        return out;
    }
    /* Clamp extreme spring progress while allowing natural subtle overshoot. */
    double t = am_clamp_d(progress, -0.5, 1.5);
    double rx = (double)from->x + ((double)to->x - (double)from->x) * t;
    double ry = (double)from->y + ((double)to->y - (double)from->y) * t;
    double rw = (double)from->w + ((double)to->w - (double)from->w) * t;
    double rh = (double)from->h + ((double)to->h - (double)from->h) * t;
    double rr = (double)from->radius + ((double)to->radius - (double)from->radius) * t;
    double ro = (double)from->opacity + ((double)to->opacity - (double)from->opacity) * t;

    const double flt_lim = 3.4e38;
    out.x = (float)am_clamp_d(rx, -flt_lim, flt_lim);
    out.y = (float)am_clamp_d(ry, -flt_lim, flt_lim);
    out.w = (float)am_clamp_d(rw < 0.0 ? 0.0 : rw, 0.0, flt_lim);
    out.h = (float)am_clamp_d(rh < 0.0 ? 0.0 : rh, 0.0, flt_lim);
    out.radius = (float)am_clamp_d(rr < 0.0 ? 0.0 : rr, 0.0, flt_lim);
    out.opacity = (float)am_clamp_d(ro, 0.0, 1.0);
    return out;
}

static double am_apply_ease(double t, AmEaseKind ease) {
    double c = am_clamp_d(t, 0.0, 1.0);
    switch (ease) {
        case AM_EASE_IN_OUT_QUAD:
            if (c < 0.5) {
                return 2.0 * c * c;
            } else {
                double u = 1.0 - c;
                return 1.0 - 2.0 * u * u;
            }
        case AM_EASE_IN_OUT_CUBIC:
            if (c < 0.5) {
                return 4.0 * c * c * c;
            } else {
                double u = 1.0 - c;
                return 1.0 - 4.0 * u * u * u;
            }
        case AM_EASE_OUT_CUBIC: {
            double u = 1.0 - c;
            return 1.0 - u * u * u;
        }
        case AM_EASE_LINEAR:
        default:
            return c;
    }
}

double am_anim_interp(double x,
                      const double *input_range,
                      const double *output_range,
                      uint32_t count,
                      AmInterpExtrapolate mode,
                      AmEaseKind ease) {
    if (input_range == NULL || output_range == NULL || count == 0U || !am_isfinite_d(x)) {
        return 0.0;
    }
    if (count == 1U) {
        return (am_isfinite_d(input_range[0]) && am_isfinite_d(output_range[0])) ? output_range[0] : 0.0;
    }
    /* Validate monotonic non-decreasing finite input keyframes. */
    for (uint32_t i = 0U; i < count; ++i) {
        if (!am_isfinite_d(input_range[i]) || !am_isfinite_d(output_range[i])) {
            return 0.0;
        }
        if (i > 0U && input_range[i] < input_range[i - 1U]) {
            return 0.0;
        }
    }

    /* Below lower bound. */
    if (x <= input_range[0]) {
        if (mode == AM_INTERP_CLAMP) {
            return output_range[0];
        }
        double dx = input_range[1] - input_range[0];
        if (dx == 0.0) {
            return output_range[0];
        }
        double res = 0.0;
        if (!am_isfinite_d(dx)) {
            double hdx = input_range[1] * 0.5 - input_range[0] * 0.5;
            double hdy = output_range[1] * 0.5 - output_range[0] * 0.5;
            double hx = x * 0.5 - input_range[0] * 0.5;
            res = output_range[0] + (hx / hdx) * (2.0 * hdy);
        } else {
            double slope = (output_range[1] - output_range[0]) / dx;
            res = output_range[0] + (x - input_range[0]) * slope;
        }
        return am_isfinite_d(res) ? res : output_range[0];
    }

    /* Above upper bound. */
    uint32_t last = count - 1U;
    if (x >= input_range[last]) {
        if (mode == AM_INTERP_CLAMP) {
            return output_range[last];
        }
        double dx = input_range[last] - input_range[last - 1U];
        if (dx == 0.0) {
            return output_range[last];
        }
        double res = 0.0;
        if (!am_isfinite_d(dx)) {
            double hdx = input_range[last] * 0.5 - input_range[last - 1U] * 0.5;
            double hdy = output_range[last] * 0.5 - output_range[last - 1U] * 0.5;
            double hx = x * 0.5 - input_range[last] * 0.5;
            res = output_range[last] + (hx / hdx) * (2.0 * hdy);
        } else {
            double slope = (output_range[last] - output_range[last - 1U]) / dx;
            res = output_range[last] + (x - input_range[last]) * slope;
        }
        return am_isfinite_d(res) ? res : output_range[last];
    }

    /* Binary search for interior segment [lo, lo + 1] containing x. */
    uint32_t lo = 0U;
    uint32_t hi = last;
    while (lo + 1U < hi) {
        uint32_t mid = lo + (hi - lo) / 2U;
        if (input_range[mid] <= x) {
            lo = mid;
        } else {
            hi = mid;
        }
    }

    double x0 = input_range[lo];
    double x1 = input_range[lo + 1U];
    double y0 = output_range[lo];
    double y1 = output_range[lo + 1U];
    double span = x1 - x0;
    double t = 0.0;
    if (!am_isfinite_d(span)) {
        double hspan = x1 * 0.5 - x0 * 0.5;
        t = (hspan > 0.0) ? ((x * 0.5 - x0 * 0.5) / hspan) : 0.0;
    } else if (span > 0.0) {
        t = (x - x0) / span;
    }
    double u = am_apply_ease(t, ease);
    double res = y0 + (y1 - y0) * u;
    if (!am_isfinite_d(res)) {
        res = y0 * (1.0 - u) + y1 * u;
    }
    return am_isfinite_d(res) ? res : ((u < 0.5) ? y0 : y1);
}

int32_t am_anim_to_fixed(double value, AmAnimValueFormat fmt) {
    if (!am_isfinite_d(value)) {
        return 0;
    }
    double scale = (fmt == AM_ANIM_FMT_Q8) ? 256.0 : 16.0;
    double scaled = value * scale;
    /* Saturate strictly inside int32 range before cast (UBSan float-cast-overflow safe). */
    const double lim = 2147483520.0;
    if (scaled >= lim) {
        return 2147483520;
    }
    if (scaled <= -lim) {
        return -2147483520;
    }
    double rounded = (scaled >= 0.0) ? (scaled + 0.5) : (scaled - 0.5);
    return (int32_t)rounded;
}

/* ========================================================================= */
/* Public Stateful Slot Launch, Retargeting & 120 Hz Tick                    */
/* ========================================================================= */

AmAnimHandle am_anim_spring_start(AmAnimEngine *eng,
                                  uint32_t node_id,
                                  uint8_t prop_kind,
                                  uint8_t value_format,
                                  double pos,
                                  double vel,
                                  double target,
                                  AmSpringConfig cfg) {
    if (eng == NULL || !am_isfinite_d(pos) || !am_isfinite_d(vel) ||
        !am_isfinite_d(target) || !am_spring_cfg_valid(cfg)) {
        return AM_ANIM_INVALID_HANDLE;
    }
    uint32_t idx = 0U;
    AmAnimHandle h = AM_ANIM_INVALID_HANDLE;
    if (!am_alloc_slot(eng, &idx, &h)) {
        return AM_ANIM_INVALID_HANDLE;
    }
    AmAnimSlot *s = &eng->slots[idx];
    s->pos = pos;
    s->vel = vel;
    s->target = target;
    s->node_id = node_id;
    s->kind = (uint8_t)AM_ANIM_SPRING;
    s->prop_kind = prop_kind;
    s->value_format = value_format;
    s->flags = 0U;
    s->u.spring.stiffness = cfg.stiffness;
    s->u.spring.damping = cfg.damping;
    s->u.spring.mass = cfg.mass;
    s->u.spring.pos_eps = cfg.pos_eps;
    s->u.spring.vel_eps = cfg.vel_eps;
    return h;
}

bool am_anim_spring_retarget(AmAnimEngine *eng,
                             AmAnimHandle handle,
                             double new_target) {
    if (!am_isfinite_d(new_target)) {
        return false;
    }
    AmAnimSlot *s = am_lookup_slot(eng, handle);
    if (s == NULL || s->kind != (uint8_t)AM_ANIM_SPRING) {
        return false;
    }
    /* Seamless interruptible retarget: instantaneous pos and vel stay untouched. */
    s->target = new_target;
    return true;
}

bool am_anim_spring_retarget_ex(AmAnimEngine *eng,
                                AmAnimHandle handle,
                                double new_target,
                                AmSpringConfig new_cfg) {
    if (!am_isfinite_d(new_target) || !am_spring_cfg_valid(new_cfg)) {
        return false;
    }
    AmAnimSlot *s = am_lookup_slot(eng, handle);
    if (s == NULL || s->kind != (uint8_t)AM_ANIM_SPRING) {
        return false;
    }
    s->target = new_target;
    s->u.spring.stiffness = new_cfg.stiffness;
    s->u.spring.damping = new_cfg.damping;
    s->u.spring.mass = new_cfg.mass;
    s->u.spring.pos_eps = new_cfg.pos_eps;
    s->u.spring.vel_eps = new_cfg.vel_eps;
    return true;
}

AmAnimHandle am_anim_decay_start(AmAnimEngine *eng,
                                 uint32_t node_id,
                                 uint8_t prop_kind,
                                 uint8_t value_format,
                                 double pos,
                                 double vel,
                                 AmDecayConfig cfg) {
    if (eng == NULL || !am_isfinite_d(pos) || !am_isfinite_d(vel) ||
        !am_isfinite_d(cfg.decel_per_ms) || !am_isfinite_d(cfg.vel_eps) ||
        cfg.decel_per_ms <= 0.0 || cfg.decel_per_ms >= 1.0 || cfg.vel_eps < 0.0) {
        return AM_ANIM_INVALID_HANDLE;
    }
    if (cfg.has_bounds) {
        if (!am_isfinite_d(cfg.min_bound) || !am_isfinite_d(cfg.max_bound) ||
            cfg.min_bound > cfg.max_bound) {
            return AM_ANIM_INVALID_HANDLE;
        }
        if (cfg.bounce_back) {
            if (!am_isfinite_d(cfg.rubber_dim) || !am_isfinite_d(cfg.rubber_coeff) ||
                cfg.rubber_dim <= 0.0 || cfg.rubber_coeff <= 0.0) {
                return AM_ANIM_INVALID_HANDLE;
            }
        }
    }
    uint32_t idx = 0U;
    AmAnimHandle h = AM_ANIM_INVALID_HANDLE;
    if (!am_alloc_slot(eng, &idx, &h)) {
        return AM_ANIM_INVALID_HANDLE;
    }
    AmAnimSlot *s = &eng->slots[idx];
    s->pos = pos;
    s->vel = vel;
    s->target = pos;
    s->node_id = node_id;
    s->kind = (uint8_t)AM_ANIM_DECAY;
    s->prop_kind = prop_kind;
    s->value_format = value_format;
    s->flags = 0U;
    if (cfg.has_bounds) {
        s->flags |= (uint8_t)AM_ANIM_FLAG_HAS_BOUNDS;
        if (cfg.bounce_back) {
            s->flags |= (uint8_t)AM_ANIM_FLAG_BOUNCE_BACK;
        }
    }
    s->u.decay.decel_per_ms = cfg.decel_per_ms;
    s->u.decay.min_bound = cfg.min_bound;
    s->u.decay.max_bound = cfg.max_bound;
    s->u.decay.rubber_dim = cfg.rubber_dim;
    s->u.decay.rubber_coeff = cfg.rubber_coeff;
    s->u.decay.vel_eps = cfg.vel_eps;
    /* Critically-leaning iOS bounce-back spring (zeta ~= 0.94). */
    s->u.decay.bounce_stiffness = 220.0f;
    s->u.decay.bounce_damping = 28.0f;
    return h;
}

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
                                 uint32_t *out_detent_idx) {
    if (eng == NULL || detents == NULL || detent_count == 0U ||
        !am_isfinite_d(pos) || !am_isfinite_d(vel) ||
        !am_isfinite_d(decel_per_ms) || decel_per_ms <= 0.0 || decel_per_ms >= 1.0) {
        return AM_ANIM_INVALID_HANDLE;
    }
    uint32_t best_idx = am_anim_pick_detent(pos, vel, decel_per_ms, detents, detent_count);
    double target = detents[best_idx];
    if (!am_isfinite_d(target)) {
        return AM_ANIM_INVALID_HANDLE;
    }
    if (out_detent_idx != NULL) {
        *out_detent_idx = best_idx;
    }
    return am_anim_spring_start(eng, node_id, prop_kind, value_format, pos, vel, target, cfg);
}

AmAnimHandle am_anim_hero_start(AmAnimEngine *eng,
                                uint32_t node_id,
                                AmHeroRect from,
                                AmHeroRect to,
                                double initial_progress,
                                double initial_vel,
                                double target_progress,
                                AmSpringConfig cfg) {
    if (eng == NULL || !am_hero_rect_valid(from) || !am_hero_rect_valid(to) ||
        !am_isfinite_d(initial_progress) || !am_isfinite_d(initial_vel) ||
        !am_isfinite_d(target_progress) || !am_spring_cfg_valid(cfg) ||
        cfg.stiffness < 1.0e-18 || cfg.stiffness > 1.0e18 || cfg.damping > 1.0e18 ||
        cfg.mass < 1.0e-18 || cfg.mass > 1.0e18 ||
        cfg.pos_eps > 1.0e18 || cfg.vel_eps > 1.0e18) {
        return AM_ANIM_INVALID_HANDLE;
    }
    uint32_t idx = 0U;
    AmAnimHandle h = AM_ANIM_INVALID_HANDLE;
    if (!am_alloc_slot(eng, &idx, &h)) {
        return AM_ANIM_INVALID_HANDLE;
    }
    AmAnimSlot *s = &eng->slots[idx];
    s->pos = initial_progress;
    s->vel = initial_vel;
    s->target = target_progress;
    s->node_id = node_id;
    s->kind = (uint8_t)AM_ANIM_HERO;
    s->prop_kind = (uint8_t)AM_ANIM_PROP_HERO_PROGRESS_Q8;
    s->value_format = (uint8_t)AM_ANIM_FMT_Q8;
    s->flags = 0U;
    s->u.hero.from = from;
    s->u.hero.to = to;
    s->u.hero.stiffness = (float)cfg.stiffness;
    s->u.hero.damping = (float)cfg.damping;
    s->u.hero.mass = (float)cfg.mass;
    float fpe = (float)cfg.pos_eps;
    float fve = (float)cfg.vel_eps;
    s->u.hero.pos_eps = (fpe > 0.0f) ? fpe : (float)AM_ANIM_HERO_POS_EPS;
    s->u.hero.vel_eps = (fve > 0.0f) ? fve : (float)AM_ANIM_HERO_VEL_EPS;
    return h;
}

bool am_anim_hero_retarget(AmAnimEngine *eng,
                           AmAnimHandle handle,
                           double new_target_progress) {
    if (!am_isfinite_d(new_target_progress)) {
        return false;
    }
    AmAnimSlot *s = am_lookup_slot(eng, handle);
    if (s == NULL || s->kind != (uint8_t)AM_ANIM_HERO) {
        return false;
    }
    s->target = new_target_progress;
    return true;
}

bool am_anim_hero_get_rect(const AmAnimEngine *eng,
                           AmAnimHandle handle,
                           AmHeroRect *out_rect) {
    if (out_rect == NULL) {
        return false;
    }
    const AmAnimSlot *s = am_lookup_slot_const(eng, handle);
    if (s == NULL || s->kind != (uint8_t)AM_ANIM_HERO) {
        return false;
    }
    *out_rect = am_anim_hero_eval(&s->u.hero.from, &s->u.hero.to, s->pos);
    return true;
}

uint32_t am_anim_tick(AmAnimEngine *eng,
                      uint32_t dt_us,
                      AmAnimOut *out,
                      uint32_t out_cap) {
    if (eng == NULL || eng->active_mask == 0ULL) {
        return 0U;
    }
    /* Cap extreme app-resume deltas cleanly at 60 s (analytical formulas stay exact). */
    double dt_s = (double)dt_us * 1.0e-6;
    if (dt_s > 60.0) {
        dt_s = 60.0;
    }

    uint64_t mask = eng->active_mask;
    uint32_t ticked = 0U;
    uint32_t written = 0U;

    while (mask != 0ULL) {
        uint32_t idx = am_ctz64(mask);
        mask &= (mask - 1ULL);
        AmAnimSlot *s = &eng->slots[idx];

        double emit_val = s->pos;
        bool settled = false;

        if (s->kind == (uint8_t)AM_ANIM_SPRING) {
            settled = am_step_spring_ode(&s->pos, &s->vel, s->target,
                                         s->u.spring.stiffness,
                                         s->u.spring.damping,
                                         s->u.spring.mass,
                                         s->u.spring.pos_eps,
                                         s->u.spring.vel_eps,
                                         dt_s);
            emit_val = s->pos;
        } else if (s->kind == (uint8_t)AM_ANIM_DECAY) {
            settled = am_step_decay(s, dt_s, &emit_val);
        } else if (s->kind == (uint8_t)AM_ANIM_HERO) {
            settled = am_step_spring_ode(&s->pos, &s->vel, s->target,
                                         (double)s->u.hero.stiffness,
                                         (double)s->u.hero.damping,
                                         (double)s->u.hero.mass,
                                         (double)s->u.hero.pos_eps,
                                         (double)s->u.hero.vel_eps,
                                         dt_s);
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

        /* Never deactivate a settled slot whose final exact target record was
         * truncated by out_cap; keep it alive so the next tick flushes it. */
        if (settled && emitted) {
            am_deactivate_slot(eng, idx);
        }
    }

    eng->total_ticks += 1ULL;
    return (out != NULL) ? written : ticked;
}
