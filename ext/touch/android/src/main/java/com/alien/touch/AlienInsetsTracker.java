package com.alien.touch;

/** Pure Wave 3 window-insets, IME geometry, and measure_env_gen freshness tracker. */
public final class AlienInsetsTracker {

    public static final int DEFAULT_MEASURE_ENV_GEN = 1;
    private static final long MAX_SAFE_PX_MUL = Long.MAX_VALUE / 256L;

    public static final class Env {
        public final int scaleQ4, wQ4, hQ4, safeTopQ4, safeBottomQ4, safeLeftQ4, safeRightQ4, keyboardBottomQ4;
        public final long measureEnvGen;

        public Env(int scaleQ4, int wQ4, int hQ4, int safeTopQ4, int safeBottomQ4,
                   int safeLeftQ4, int safeRightQ4, int keyboardBottomQ4, long measureEnvGen) {
            this.scaleQ4 = scaleQ4; this.wQ4 = wQ4; this.hQ4 = hQ4;
            this.safeTopQ4 = safeTopQ4; this.safeBottomQ4 = safeBottomQ4;
            this.safeLeftQ4 = safeLeftQ4; this.safeRightQ4 = safeRightQ4;
            this.keyboardBottomQ4 = keyboardBottomQ4; this.measureEnvGen = measureEnvGen;
        }

        public boolean geometryEquals(Env o) {
            return o != null && scaleQ4 == o.scaleQ4 && wQ4 == o.wQ4 && hQ4 == o.hQ4
                && safeTopQ4 == o.safeTopQ4 && safeBottomQ4 == o.safeBottomQ4
                && safeLeftQ4 == o.safeLeftQ4 && safeRightQ4 == o.safeRightQ4
                && keyboardBottomQ4 == o.keyboardBottomQ4;
        }

        Env withGen(long gen) {
            return new Env(scaleQ4, wQ4, hQ4, safeTopQ4, safeBottomQ4, safeLeftQ4, safeRightQ4, keyboardBottomQ4, gen);
        }
    }

    public static final class RootRect {
        public final int xQ4, yQ4, wQ4, hQ4;
        public RootRect(int xQ4, int yQ4, int wQ4, int hQ4) { this.xQ4 = xQ4; this.yQ4 = yQ4; this.wQ4 = wQ4; this.hQ4 = hQ4; }
    }

    private Env committed, pending;
    private long nextGen = DEFAULT_MEASURE_ENV_GEN, faultedCodeEpoch, faultedEnvGen;
    private boolean forceNextGenBump, hasFaultedEnv;

    public static int pointsToQ4Nonneg(double pt) {
        if (!Double.isFinite(pt) || pt < 0.0) throw new IllegalArgumentException("Non-finite or negative point geometry: " + pt);
        double scaled = Math.floor(pt * 16.0 + 0.5);
        if (!Double.isFinite(scaled) || scaled < 0.0 || scaled > (double) AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Out-of-envelope point geometry: " + pt);
        }
        return (int) scaled;
    }

    public static int pointsToQ4Signed(double pt) {
        if (!Double.isFinite(pt)) throw new IllegalArgumentException("Non-finite signed point geometry: " + pt);
        if (pt == 0.0) return 0;
        double scaled = Math.floor(Math.abs(pt) * 16.0 + 0.5);
        if (!Double.isFinite(scaled) || scaled > (double) (-((long) AmProtocol.AM_Q4_COORD_MIN))) {
            throw new IllegalArgumentException("Out-of-envelope signed point geometry: " + pt);
        }
        long signed = (pt < 0.0) ? -((long) scaled) : (long) scaled;
        if (signed < AmProtocol.AM_Q4_COORD_MIN || signed > AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Out-of-envelope signed q4 coordinate: " + signed);
        }
        return (int) signed;
    }

    private static long roundAwayDiv(long num, long den) {
        long q = num / den, r = num - q * den;
        if (num >= 0L) { if (2L * r >= den) q++; }
        else           { if (2L * -r >= den) q--; }
        return q;
    }

    public static int pxToQ4Android(long px, int scaleQ4) {
        if (scaleQ4 < AmProtocol.AM_SCALE_Q4_MIN || scaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) {
            throw new IllegalArgumentException("Out-of-range scaleQ4: " + scaleQ4);
        }
        if (px > MAX_SAFE_PX_MUL || px < -MAX_SAFE_PX_MUL) {
            throw new IllegalArgumentException("Pixel coordinate overflows q4 rational product: " + px);
        }
        long q = roundAwayDiv(px * 256L, scaleQ4);
        if (q < AmProtocol.AM_Q4_COORD_MIN || q > AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Pixel coordinate exceeds q4 envelope: px=" + px + " q4=" + q);
        }
        return (int) q;
    }

    public static int q4ToPxAndroid(long q4, int scaleQ4) {
        if (scaleQ4 < AmProtocol.AM_SCALE_Q4_MIN || scaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) {
            throw new IllegalArgumentException("Out-of-range scaleQ4: " + scaleQ4);
        }
        if (q4 < AmProtocol.AM_Q4_COORD_MIN || q4 > AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Out-of-envelope q4 coordinate: " + q4);
        }
        long q = roundAwayDiv(q4 * (long) scaleQ4, 256L);
        if (q < Integer.MIN_VALUE || q > Integer.MAX_VALUE) {
            throw new IllegalArgumentException("Projected pixel coordinate overflows int32: " + q);
        }
        return (int) q;
    }

    public static int clampScaleQ4(int scaleQ4) {
        return Math.max(AmProtocol.AM_SCALE_Q4_MIN, Math.min(AmProtocol.AM_SCALE_Q4_MAX, scaleQ4));
    }

    public static int computeScaleQ4FromPxPerDp(double pxPerDp) {
        if (!Double.isFinite(pxPerDp) || pxPerDp <= 0.0) {
            throw new IllegalArgumentException("Non-finite or non-positive pxPerDp: " + pxPerDp);
        }
        double u = Math.floor(pxPerDp * 16.0 + 0.5);
        return (u >= AmProtocol.AM_SCALE_Q4_MAX) ? AmProtocol.AM_SCALE_Q4_MAX
             : (u <= AmProtocol.AM_SCALE_Q4_MIN) ? AmProtocol.AM_SCALE_Q4_MIN : (int) u;
    }

    public static int maxMergeEdgePx(int systemBarPx, int cutoutPx) {
        if (systemBarPx < 0 || cutoutPx < 0) throw new IllegalArgumentException("Negative edge inset");
        return Math.max(systemBarPx, cutoutPx);
    }

    public static int dockedImeBottomPxFromRect(int imeLeftPx, int imeTopPx, int imeRightPx, int imeBottomPx,
                                                int containerWPx, int containerHPx) {
        if (containerWPx <= 0 || containerHPx <= 0) throw new IllegalArgumentException("Non-positive container dimensions");
        if (imeLeftPx < 0 || imeTopPx < 0 || imeRightPx < 0 || imeBottomPx < 0) {
            throw new IllegalArgumentException("Negative IME rectangle coordinates");
        }
        if (imeBottomPx <= imeTopPx || imeRightPx <= imeLeftPx
                || imeLeftPx != 0 || imeRightPx != containerWPx || imeBottomPx != containerHPx) {
            return 0;
        }
        return imeBottomPx - imeTopPx;
    }

    public static int dockedImeBottomPxFromInsets(int imeLeftInsetPx, int imeTopInsetPx, int imeRightInsetPx,
                                                  int imeBottomInsetPx, int containerWPx, int containerHPx) {
        if (containerWPx <= 0 || containerHPx <= 0) throw new IllegalArgumentException("Non-positive container dimensions");
        if (imeLeftInsetPx < 0 || imeTopInsetPx < 0 || imeRightInsetPx < 0 || imeBottomInsetPx < 0) {
            throw new IllegalArgumentException("Negative IME edge insets");
        }
        if (imeBottomInsetPx == 0) return 0;
        if (imeBottomInsetPx > containerHPx) throw new IllegalArgumentException("IME bottom inset exceeds container height");
        return (imeLeftInsetPx > 0 || imeRightInsetPx > 0 || imeTopInsetPx > 0) ? 0 : imeBottomInsetPx;
    }

    public static RootRect computeOfferedRoot(Env env) {
        if (env == null) throw new IllegalArgumentException("env must not be null");
        long w = Math.max(0L, (long) env.wQ4), h = Math.max(0L, (long) env.hQ4);
        long x = Math.min(w, Math.max(0L, (long) env.safeLeftQ4));
        long y = Math.min(h, Math.max(0L, (long) env.safeTopQ4));
        long W = Math.min(w - x, Math.max(0L, w - x - Math.max(0L, (long) env.safeRightQ4)));
        long H = Math.min(h - y, Math.max(0L, h - y - Math.max(Math.max(0L, (long) env.safeBottomQ4),
            Math.max(0L, (long) env.keyboardBottomQ4))));
        return new RootRect((int) x, (int) y, (int) W, (int) H);
    }

    private static boolean inEnvelope(int q4) { return q4 >= 0 && q4 <= AmProtocol.AM_Q4_COORD_MAX; }

    public static boolean isValidEnv(Env env) {
        return env != null && env.measureEnvGen > 0L && env.measureEnvGen < AmProtocol.AM_ROLLOVER_LIMIT
            && env.scaleQ4 >= AmProtocol.AM_SCALE_Q4_MIN && env.scaleQ4 <= AmProtocol.AM_SCALE_Q4_MAX
            && inEnvelope(env.wQ4) && inEnvelope(env.hQ4) && inEnvelope(env.safeTopQ4)
            && inEnvelope(env.safeBottomQ4) && inEnvelope(env.safeLeftQ4) && inEnvelope(env.safeRightQ4)
            && inEnvelope(env.keyboardBottomQ4);
    }

    public void setPendingFromAbsolutes(int scaleQ4, int wQ4, int hQ4, int safeTopQ4, int safeBottomQ4,
                                        int safeLeftQ4, int safeRightQ4, int keyboardBottomQ4) {
        if (!forceNextGenBump && committed != null
                && committed.scaleQ4 == scaleQ4 && committed.wQ4 == wQ4 && committed.hQ4 == hQ4
                && committed.safeTopQ4 == safeTopQ4 && committed.safeBottomQ4 == safeBottomQ4
                && committed.safeLeftQ4 == safeLeftQ4 && committed.safeRightQ4 == safeRightQ4
                && committed.keyboardBottomQ4 == keyboardBottomQ4) {
            pending = committed;
            return;
        }
        Env candidate = new Env(scaleQ4, wQ4, hQ4, safeTopQ4, safeBottomQ4, safeLeftQ4, safeRightQ4, keyboardBottomQ4, nextGen);
        if (!isValidEnv(candidate)) throw new IllegalArgumentException("out-of-envelope or rollover Wave 3 insets tuple");
        pending = candidate;
    }

    public long bumpGenerationForFontChange() {
        if (committed == null || forceNextGenBump) {
            if (nextGen + 1L >= AmProtocol.AM_ROLLOVER_LIMIT) throw new IllegalStateException("measure_env_gen rollover limit reached");
            nextGen++;
        } else if (nextGen >= AmProtocol.AM_ROLLOVER_LIMIT) {
            throw new IllegalStateException("measure_env_gen rollover limit reached");
        }
        forceNextGenBump = true;
        if (pending != null) pending = pending.withGen(nextGen);
        return nextGen;
    }

    public void syncMinimumGen(long minGen) {
        if (minGen <= 0L) return;
        if (minGen >= AmProtocol.AM_ROLLOVER_LIMIT) throw new IllegalStateException("measure_env_gen rollover limit reached");
        if (minGen > nextGen) nextGen = minGen;
        if (committed != null && minGen > committed.measureEnvGen) forceNextGenBump = true;
        if (pending != null && pending.measureEnvGen < nextGen) pending = pending.withGen(nextGen);
    }

    public Env commitTuple() {
        if (pending == null) {
            if (committed == null) throw new IllegalStateException("no pending or committed Wave 3 environment");
            return committed;
        }
        if (!forceNextGenBump && committed != null && pending.geometryEquals(committed)) {
            committed = committed.withGen(committed.measureEnvGen);
            pending = null;
            return committed;
        }
        if (nextGen >= AmProtocol.AM_ROLLOVER_LIMIT) throw new IllegalStateException("measure_env_gen rollover limit reached");
        forceNextGenBump = false;
        committed = pending.withGen(nextGen++);
        pending = null;
        return committed;
    }

    public int validateStaged(Env staged) {
        if (!isValidEnv(staged)) return AmProtocol.AM_ERR_INVALID;
        if (committed == null) return AmProtocol.AM_OK;
        if (staged.measureEnvGen < committed.measureEnvGen
                || (staged.measureEnvGen == committed.measureEnvGen && !staged.geometryEquals(committed))) {
            return AmProtocol.AM_ERR_MEASURE_ENV;
        }
        return AmProtocol.AM_OK;
    }

    public void markEnvGenFaulted(long codeEpoch, long measureEnvGen) {
        hasFaultedEnv = true; faultedCodeEpoch = codeEpoch; faultedEnvGen = measureEnvGen;
    }

    public boolean isEnvGenFaulted(long codeEpoch, long measureEnvGen) {
        return hasFaultedEnv && faultedCodeEpoch == codeEpoch && faultedEnvGen == measureEnvGen;
    }

    public void clearFaultedEnv() { hasFaultedEnv = false; faultedCodeEpoch = 0L; faultedEnvGen = 0L; }
    public Env getCommitted()     { return committed; }
    public Env getPending()       { return pending; }
    public long getNextGen()      { return nextGen; }
}
