package com.alien.mobile;

/**
 * Pure Wave 3 window-insets and IME geometry tracker implementing the exact
 * arithmetic and freshness rules from docs/EXP-MOBILE-WAVE3.md section A.5.3:
 *
 * <ul>
 *   <li>Per-edge safe-area merge (system bars + display cutout) via max, never addition.</li>
 *   <li>Docked full-width bottom-connected IME occlusion via explicit rect or
 *       Android WindowInsets.Type.ime() edge-inset adapters; floating or split
 *       keyboards report 0.</li>
 *   <li>Non-finite and out-of-envelope values are rejected (IllegalArgumentException)
 *       rather than wrapped or silently clamped.</li>
 *   <li>Offered root rectangle in i64 with H = max(0, h - y - max(safe_bottom, keyboard_bottom)).</li>
 *   <li>measure_env_gen freshness fence and non-spinning EvInsets trap quiescence.</li>
 * </ul>
 *
 * Zero Android SDK dependencies so all math is directly verified in headless OpenJDK tests.
 */
public final class AlienInsetsTracker {

    public static final int DEFAULT_MEASURE_ENV_GEN = 1;

    private static final long MAX_SAFE_PX_MUL = Long.MAX_VALUE / 256L;

    public static final class Env {
        public final int scaleQ4;
        public final int wQ4;
        public final int hQ4;
        public final int safeTopQ4;
        public final int safeBottomQ4;
        public final int safeLeftQ4;
        public final int safeRightQ4;
        public final int keyboardBottomQ4;
        public final long measureEnvGen;

        public Env(int scaleQ4, int wQ4, int hQ4, int safeTopQ4, int safeBottomQ4,
                   int safeLeftQ4, int safeRightQ4, int keyboardBottomQ4, long measureEnvGen) {
            this.scaleQ4 = scaleQ4;
            this.wQ4 = wQ4;
            this.hQ4 = hQ4;
            this.safeTopQ4 = safeTopQ4;
            this.safeBottomQ4 = safeBottomQ4;
            this.safeLeftQ4 = safeLeftQ4;
            this.safeRightQ4 = safeRightQ4;
            this.keyboardBottomQ4 = keyboardBottomQ4;
            this.measureEnvGen = measureEnvGen;
        }

        public boolean geometryEquals(Env o) {
            return o != null
                && scaleQ4 == o.scaleQ4
                && wQ4 == o.wQ4 && hQ4 == o.hQ4
                && safeTopQ4 == o.safeTopQ4 && safeBottomQ4 == o.safeBottomQ4
                && safeLeftQ4 == o.safeLeftQ4 && safeRightQ4 == o.safeRightQ4
                && keyboardBottomQ4 == o.keyboardBottomQ4;
        }
    }

    /** Offered root rectangle in q4; always non-negative and within the full host. */
    public static final class RootRect {
        public final int xQ4;
        public final int yQ4;
        public final int wQ4;
        public final int hQ4;

        public RootRect(int xQ4, int yQ4, int wQ4, int hQ4) {
            this.xQ4 = xQ4;
            this.yQ4 = yQ4;
            this.wQ4 = wQ4;
            this.hQ4 = hQ4;
        }
    }

    private Env committed;
    private Env pending;
    private long nextGen = DEFAULT_MEASURE_ENV_GEN;
    private boolean forceNextGenBump;
    private boolean hasFaultedEnv;
    private long faultedCodeEpoch;
    private long faultedEnvGen;

    /** Nonnegative point-to-q4 conversion: {@code floor(pt * 16 + 0.5)}. Rejects non-finite, negative, or out-of-envelope values. */
    public static int pointsToQ4Nonneg(double pt) {
        if (!Double.isFinite(pt) || pt < 0.0) {
            throw new IllegalArgumentException("Non-finite or negative point geometry: " + pt);
        }
        double scaled = Math.floor(pt * 16.0 + 0.5);
        if (!Double.isFinite(scaled) || scaled < 0.0 || scaled > (double) AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Out-of-envelope point geometry: " + pt);
        }
        return (int) scaled;
    }

    /** Signed touch-position point-to-q4: nearest on magnitude, sign restored. Rejects non-finite or out-of-envelope values. */
    public static int pointsToQ4Signed(double pt) {
        if (!Double.isFinite(pt)) {
            throw new IllegalArgumentException("Non-finite signed point geometry: " + pt);
        }
        if (pt == 0.0) return 0;
        double mag = Math.abs(pt);
        double scaled = Math.floor(mag * 16.0 + 0.5);
        if (!Double.isFinite(scaled) || scaled > (double) (-((long) AmProtocol.AM_Q4_COORD_MIN))) {
            throw new IllegalArgumentException("Out-of-envelope signed point geometry: " + pt);
        }
        long signed = (pt < 0.0) ? -((long) scaled) : (long) scaled;
        if (signed < AmProtocol.AM_Q4_COORD_MIN || signed > AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Out-of-envelope signed q4 coordinate: " + signed);
        }
        return (int) signed;
    }

    /** {@code roundAway(px * 256 / scale_q4)}: half-away-from-zero integer rational. Rejects invalid scale or q4 overflow. */
    public static int pxToQ4Android(long px, int scaleQ4) {
        if (scaleQ4 < AmProtocol.AM_SCALE_Q4_MIN || scaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) {
            throw new IllegalArgumentException("Out-of-range scaleQ4: " + scaleQ4);
        }
        if (px > MAX_SAFE_PX_MUL || px < -MAX_SAFE_PX_MUL) {
            throw new IllegalArgumentException("Pixel coordinate overflows q4 rational product: " + px);
        }
        long num = px * 256L;
        long den = scaleQ4;
        long q = num / den;
        long r = num - q * den;
        if (num >= 0L) {
            if (2L * r >= den) q++;
        } else {
            if (2L * -r >= den) q--;
        }
        if (q < AmProtocol.AM_Q4_COORD_MIN || q > AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Pixel coordinate exceeds q4 envelope: px=" + px + " q4=" + q);
        }
        return (int) q;
    }

    /** Project committed q4 edges back to native pixels: {@code roundAway(q4 * scale / 256)}. Rejects out-of-envelope inputs. */
    public static int q4ToPxAndroid(long q4, int scaleQ4) {
        if (scaleQ4 < AmProtocol.AM_SCALE_Q4_MIN || scaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) {
            throw new IllegalArgumentException("Out-of-range scaleQ4: " + scaleQ4);
        }
        if (q4 < AmProtocol.AM_Q4_COORD_MIN || q4 > AmProtocol.AM_Q4_COORD_MAX) {
            throw new IllegalArgumentException("Out-of-envelope q4 coordinate: " + q4);
        }
        long num = q4 * (long) scaleQ4;
        long den = 256L;
        long q = num / den;
        long r = num - q * den;
        if (num >= 0L) {
            if (2L * r >= den) q++;
        } else {
            if (2L * -r >= den) q--;
        }
        if (q < Integer.MIN_VALUE || q > Integer.MAX_VALUE) {
            throw new IllegalArgumentException("Projected pixel coordinate overflows int32: " + q);
        }
        return (int) q;
    }

    public static int clampScaleQ4(int scaleQ4) {
        if (scaleQ4 < AmProtocol.AM_SCALE_Q4_MIN) return AmProtocol.AM_SCALE_Q4_MIN;
        if (scaleQ4 > AmProtocol.AM_SCALE_Q4_MAX) return AmProtocol.AM_SCALE_Q4_MAX;
        return scaleQ4;
    }

    /** Compute {@code scale_q4 = clamp(roundAway(px_per_dp * 16), 16, 128)}. Rejects non-finite or non-positive values. */
    public static int computeScaleQ4FromPxPerDp(double pxPerDp) {
        if (!Double.isFinite(pxPerDp) || pxPerDp <= 0.0) {
            throw new IllegalArgumentException("Non-finite or non-positive pxPerDp: " + pxPerDp);
        }
        double unclamped = Math.floor(pxPerDp * 16.0 + 0.5);
        if (unclamped >= (double) AmProtocol.AM_SCALE_Q4_MAX) {
            return AmProtocol.AM_SCALE_Q4_MAX;
        }
        if (unclamped <= (double) AmProtocol.AM_SCALE_Q4_MIN) {
            return AmProtocol.AM_SCALE_Q4_MIN;
        }
        return (int) unclamped;
    }

    /** Max-merge a system-bar edge inset with a display-cutout edge inset in pixels. Rejects negative insets. */
    public static int maxMergeEdgePx(int systemBarPx, int cutoutPx) {
        if (systemBarPx < 0 || cutoutPx < 0) {
            throw new IllegalArgumentException("Negative edge inset: sys=" + systemBarPx + " cutout=" + cutoutPx);
        }
        return Math.max(systemBarPx, cutoutPx);
    }

    /**
     * Detect a docked, full-width, bottom-connected IME from a container-space
     * IME bounding rectangle {@code (left, top, right, bottom)} in pixels.
     * Floating, split, or undocked keyboards report 0. Rejects negative coordinates.
     */
    public static int dockedImeBottomPxFromRect(int imeLeftPx, int imeTopPx,
                                                int imeRightPx, int imeBottomPx,
                                                int containerWPx, int containerHPx) {
        if (containerWPx <= 0 || containerHPx <= 0) {
            throw new IllegalArgumentException("Non-positive container dimensions");
        }
        if (imeLeftPx < 0 || imeTopPx < 0 || imeRightPx < 0 || imeBottomPx < 0) {
            throw new IllegalArgumentException("Negative IME rectangle coordinates");
        }
        if (imeBottomPx <= imeTopPx || imeRightPx <= imeLeftPx) {
            return 0;
        }
        if (imeLeftPx != 0 || imeRightPx != containerWPx) {
            return 0;
        }
        if (imeBottomPx != containerHPx) {
            return 0;
        }
        return imeBottomPx - imeTopPx;
    }

    /**
     * Detect a docked, full-width, bottom-connected IME directly from Android
     * {@code WindowInsets.Type.ime()} edge insets {@code (left, top, right, bottom)}.
     * Floating/split/top/side IME insets report 0. Rejects negative insets or insets
     * exceeding the container height.
     */
    public static int dockedImeBottomPxFromInsets(int imeLeftInsetPx, int imeTopInsetPx,
                                                  int imeRightInsetPx, int imeBottomInsetPx,
                                                  int containerWPx, int containerHPx) {
        if (containerWPx <= 0 || containerHPx <= 0) {
            throw new IllegalArgumentException("Non-positive container dimensions");
        }
        if (imeLeftInsetPx < 0 || imeTopInsetPx < 0 || imeRightInsetPx < 0 || imeBottomInsetPx < 0) {
            throw new IllegalArgumentException("Negative IME edge insets");
        }
        if (imeBottomInsetPx == 0) {
            return 0;
        }
        if (imeBottomInsetPx > containerHPx) {
            throw new IllegalArgumentException("IME bottom inset exceeds container height");
        }
        if (imeLeftInsetPx > 0 || imeRightInsetPx > 0 || imeTopInsetPx > 0) {
            return 0;
        }
        return imeBottomInsetPx;
    }

    /**
     * Compute the offered root rectangle inside the host container:
     * {@code x = min(w, safe_left)}, {@code y = min(h, safe_top)},
     * {@code W = max(0, w - x - safe_right)},
     * {@code H = max(0, h - y - max(safe_bottom, keyboard_bottom))}.
     */
    public static RootRect computeOfferedRoot(Env env) {
        if (env == null) {
            throw new IllegalArgumentException("env must not be null");
        }
        long w  = Math.max(0L, (long) env.wQ4);
        long h  = Math.max(0L, (long) env.hQ4);
        long sl = Math.max(0L, (long) env.safeLeftQ4);
        long sr = Math.max(0L, (long) env.safeRightQ4);
        long st = Math.max(0L, (long) env.safeTopQ4);
        long sb = Math.max(0L, (long) env.safeBottomQ4);
        long kb = Math.max(0L, (long) env.keyboardBottomQ4);
        long x = Math.min(w, sl);
        long y = Math.min(h, st);
        long W = Math.max(0L, w - x - sr);
        long H = Math.max(0L, h - y - Math.max(sb, kb));
        if (x + W > w) W = w - x;
        if (y + H > h) H = h - y;
        return new RootRect((int) x, (int) y, (int) W, (int) H);
    }

    private static boolean inEnvelope(int q4) {
        return q4 >= 0 && q4 <= AmProtocol.AM_Q4_COORD_MAX;
    }

    public static boolean isValidEnv(Env env) {
        if (env == null) return false;
        if (env.measureEnvGen <= 0L || env.measureEnvGen >= AmProtocol.AM_ROLLOVER_LIMIT) {
            return false;
        }
        return env.scaleQ4 >= AmProtocol.AM_SCALE_Q4_MIN
            && env.scaleQ4 <= AmProtocol.AM_SCALE_Q4_MAX
            && inEnvelope(env.wQ4)
            && inEnvelope(env.hQ4)
            && inEnvelope(env.safeTopQ4)
            && inEnvelope(env.safeBottomQ4)
            && inEnvelope(env.safeLeftQ4)
            && inEnvelope(env.safeRightQ4)
            && inEnvelope(env.keyboardBottomQ4);
    }

    /** Accumulate a coalesced terminal sample without committing. */
    public void setPendingFromAbsolutes(int scaleQ4, int wQ4, int hQ4,
                                        int safeTopQ4, int safeBottomQ4,
                                        int safeLeftQ4, int safeRightQ4,
                                        int keyboardBottomQ4) {
        long candidateGen = (!forceNextGenBump && committed != null
            && committed.scaleQ4 == scaleQ4
            && committed.wQ4 == wQ4 && committed.hQ4 == hQ4
            && committed.safeTopQ4 == safeTopQ4 && committed.safeBottomQ4 == safeBottomQ4
            && committed.safeLeftQ4 == safeLeftQ4 && committed.safeRightQ4 == safeRightQ4
            && committed.keyboardBottomQ4 == keyboardBottomQ4)
            ? committed.measureEnvGen
            : nextGen;
        Env candidate = new Env(scaleQ4, wQ4, hQ4, safeTopQ4, safeBottomQ4,
            safeLeftQ4, safeRightQ4, keyboardBottomQ4, candidateGen);
        if (!isValidEnv(candidate)) {
            throw new IllegalArgumentException("out-of-envelope or rollover Wave 3 insets tuple");
        }
        pending = candidate;
    }

    /** Force a generation bump (e.g., on font-environment change) for the next commit, even if geometry is unchanged. */
    public long bumpGenerationForFontChange() {
        if (committed == null || forceNextGenBump) {
            if (nextGen + 1L >= AmProtocol.AM_ROLLOVER_LIMIT) {
                throw new IllegalStateException("measure_env_gen rollover limit reached; restart instance");
            }
            nextGen++;
        } else if (nextGen >= AmProtocol.AM_ROLLOVER_LIMIT) {
            throw new IllegalStateException("measure_env_gen rollover limit reached; restart instance");
        }
        forceNextGenBump = true;
        if (pending != null) {
            pending = new Env(pending.scaleQ4, pending.wQ4, pending.hQ4,
                pending.safeTopQ4, pending.safeBottomQ4,
                pending.safeLeftQ4, pending.safeRightQ4,
                pending.keyboardBottomQ4, nextGen);
        }
        return nextGen;
    }

    /** Advance the minimum generation floor to match host-level measure_env_gen invalidations. */
    public void syncMinimumGen(long minGen) {
        if (minGen <= 0L) return;
        if (minGen >= AmProtocol.AM_ROLLOVER_LIMIT) {
            throw new IllegalStateException("measure_env_gen rollover limit reached; restart instance");
        }
        if (minGen > nextGen) {
            nextGen = minGen;
        }
        if (committed != null && minGen > committed.measureEnvGen) {
            forceNextGenBump = true;
        }
        if (pending != null && pending.measureEnvGen < nextGen) {
            pending = new Env(pending.scaleQ4, pending.wQ4, pending.hQ4,
                pending.safeTopQ4, pending.safeBottomQ4,
                pending.safeLeftQ4, pending.safeRightQ4,
                pending.keyboardBottomQ4, nextGen);
        }
    }

    /**
     * Commit the pending sample. Identical retries reuse the committed
     * generation unless a font-environment bump is pending; canonical geometry,
     * scale, or font changes advance strictly monotonically and fail closed
     * before {@link AmProtocol#AM_ROLLOVER_LIMIT}.
     */
    public Env commitTuple() {
        if (pending == null) {
            if (committed == null) {
                throw new IllegalStateException("no pending or committed Wave 3 environment");
            }
            return committed;
        }
        if (!forceNextGenBump && committed != null && pending.geometryEquals(committed)) {
            committed = new Env(committed.scaleQ4, committed.wQ4, committed.hQ4,
                committed.safeTopQ4, committed.safeBottomQ4,
                committed.safeLeftQ4, committed.safeRightQ4,
                committed.keyboardBottomQ4, committed.measureEnvGen);
            pending = null;
            return committed;
        }
        if (nextGen >= AmProtocol.AM_ROLLOVER_LIMIT) {
            throw new IllegalStateException("measure_env_gen rollover limit reached; restart instance");
        }
        long g = nextGen++;
        forceNextGenBump = false;
        committed = new Env(pending.scaleQ4, pending.wQ4, pending.hQ4,
            pending.safeTopQ4, pending.safeBottomQ4,
            pending.safeLeftQ4, pending.safeRightQ4,
            pending.keyboardBottomQ4, g);
        pending = null;
        return committed;
    }

    /**
     * Validate a staged tuple against the Wave 3 envelope and committed tuple.
     * Out-of-envelope geometry or invalid generation returns AM_ERR_INVALID;
     * generation regression or reuse with different geometry returns AM_ERR_MEASURE_ENV.
     */
    public int validateStaged(Env staged) {
        if (!isValidEnv(staged)) {
            return AmProtocol.AM_ERR_INVALID;
        }
        if (committed == null) {
            return AmProtocol.AM_OK;
        }
        if (staged.measureEnvGen < committed.measureEnvGen) {
            return AmProtocol.AM_ERR_MEASURE_ENV;
        }
        if (staged.measureEnvGen == committed.measureEnvGen && !staged.geometryEquals(committed)) {
            return AmProtocol.AM_ERR_MEASURE_ENV;
        }
        return AmProtocol.AM_OK;
    }

    /** Record a terminal deterministic EvInsets trap so the host does not spin-retry this pair. */
    public void markEnvGenFaulted(long codeEpoch, long measureEnvGen) {
        this.hasFaultedEnv = true;
        this.faultedCodeEpoch = codeEpoch;
        this.faultedEnvGen = measureEnvGen;
    }

    /** Check whether (codeEpoch, measureEnvGen) is currently quiesced after a deterministic trap. */
    public boolean isEnvGenFaulted(long codeEpoch, long measureEnvGen) {
        return hasFaultedEnv
            && faultedCodeEpoch == codeEpoch
            && faultedEnvGen == measureEnvGen;
    }

    public void clearFaultedEnv() {
        this.hasFaultedEnv = false;
        this.faultedCodeEpoch = 0L;
        this.faultedEnvGen = 0L;
    }

    public Env getCommitted() { return committed; }
    public Env getPending()   { return pending; }
    public long getNextGen()  { return nextGen; }
}
