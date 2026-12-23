package com.alien.touch;

/** Pure Wave 3 window-insets, IME geometry, and measure_env_gen freshness tracker. */
public final class AlienInsetsTracker {

    public static final int DEFAULT_MEASURE_ENV_GEN = 1;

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

        /** The 9 am_and_s_env words [scale, w, h, top, bottom, left, right, keyboard, gen] of this env. */
        long[] words() {
            return new long[]{scaleQ4, wQ4, hQ4, safeTopQ4, safeBottomQ4, safeLeftQ4, safeRightQ4, keyboardBottomQ4,
                measureEnvGen};
        }
    }

    public static final class RootRect {
        public final int xQ4, yQ4, wQ4, hQ4;
        public RootRect(int xQ4, int yQ4, int wQ4, int hQ4) { this.xQ4 = xQ4; this.yQ4 = yQ4; this.wQ4 = wQ4; this.hQ4 = hQ4; }
    }

    /* Env generation state machine in am_and_s_ins (am_android_leaf_s.aln): st words 0..8 / 9 committed env /
     * presence, 10..18 / 19 pending env / presence, 20 next_gen, 21 forced-bump latch. */
    private static final int INS_SET = 0, INS_BUMP = 1, INS_SYNC = 2, INS_COMMIT = 3, INS_CHECK = 4;
    private static final String[] INS_ERR = {"", "", "measure_env_gen rollover limit reached",
        "no pending or committed Wave 3 environment"};
    private final long[] st = new long[22];
    private long faultedCodeEpoch, faultedEnvGen;
    private boolean hasFaultedEnv;

    public AlienInsetsTracker() { st[20] = DEFAULT_MEASURE_ENV_GEN; }

    /** Run tracker op on st (a = optional input words); ISE on rollover (-2) or with no env at all (-3). */
    private long ins(int op, long[] a, long v) {
        long r = AlienJniBridge.leafCall(AlienJniBridge.LEAF_INSETS, a, 0, (a != null) ? a.length : 0, st, null,
            op, v, 0L, 0L, 0L, 0L);
        if (r == -2L || r == -3L) throw new IllegalStateException(INS_ERR[(int) -r]);
        return r;
    }

    /** Snapshot of the env at state word w (0 committed, 10 pending), or null when absent. */
    private Env envAt(int w) {
        return (st[w + 9] == 0L) ? null : new Env((int) st[w], (int) st[w + 1], (int) st[w + 2], (int) st[w + 3],
            (int) st[w + 4], (int) st[w + 5], (int) st[w + 6], (int) st[w + 7], st[w + 8]);
    }

    /* Exact IEEE floor(|v| * 16 + 0.5) point / density -> Q4 rounding runs integer-only on the raw double bits in
     * am_and_s_pt_q4; an out-of-int result carries the reason (1 non-finite / domain, 2 magnitude, 3 signed range). */
    private static final String[] PT_ERR = {"", "Non-finite or out-of-domain ", "Out-of-envelope ",
        "Out-of-envelope signed q4 coordinate for "};

    private static int pointOrThrow(double v, int mode, String what) {
        long r = AlienJniBridge.leaf(AlienJniBridge.LEAF_PT_Q4, Double.doubleToRawLongBits(v), mode);
        if (r != (int) r) throw new IllegalArgumentException(PT_ERR[(int) (r & 3L)] + what + ": " + v);
        return (int) r;
    }

    public static int pointsToQ4Nonneg(double pt) { return pointOrThrow(pt, 0, "point geometry"); }

    public static int pointsToQ4Signed(double pt) { return pointOrThrow(pt, 1, "signed point geometry"); }

    /* px <-> Q4 rounding (half away from zero) and docked-IME geometry live in am_android_leaf_s.aln. */
    private static final String[] PROJ_ERR = {"", "scaleQ4 outside [16, 128]", "input outside q4/px envelope",
        "projected value outside its envelope"};
    private static final String[] IME_ERR = {"", "Non-positive container dimensions", "Negative IME coordinates",
        "IME bottom inset exceeds container height"};

    private static int projectOrThrow(long v, int scaleQ4, int toPx) {
        long r = AlienJniBridge.leaf(AlienJniBridge.LEAF_PX_Q4, v, scaleQ4, toPx, 0L, 0L, 0L, 0L);
        if (r != (int) r) {
            throw new IllegalArgumentException("Invalid px/q4 projection (" + PROJ_ERR[(int) (r & 3L)] + "): v=" + v
                + " scaleQ4=" + scaleQ4);
        }
        return (int) r;
    }

    public static int pxToQ4Android(long px, int scaleQ4) { return projectOrThrow(px, scaleQ4, 0); }

    public static int q4ToPxAndroid(long q4, int scaleQ4) { return projectOrThrow(q4, scaleQ4, 1); }

    private static int imeOrThrow(int l, int t, int r, int b, int containerWPx, int containerHPx, int mode) {
        long v = AlienJniBridge.leaf(AlienJniBridge.LEAF_IME, l, t, r, b, containerWPx, containerHPx, mode);
        if (v < 0L) throw new IllegalArgumentException(IME_ERR[(int) Math.min(3L, -v)]);
        return (int) v;
    }

    public static int clampScaleQ4(int scaleQ4) {
        return Math.max(AmProtocol.AM_SCALE_Q4_MIN, Math.min(AmProtocol.AM_SCALE_Q4_MAX, scaleQ4));
    }

    /** floor(pxPerDp * 16 + 0.5) clamped to [16, 128]; IAE on a non-finite or non-positive density. */
    public static int computeScaleQ4FromPxPerDp(double pxPerDp) { return pointOrThrow(pxPerDp, 2, "pxPerDp"); }

    public static int maxMergeEdgePx(int systemBarPx, int cutoutPx) {
        if (systemBarPx < 0 || cutoutPx < 0) throw new IllegalArgumentException("Negative edge inset");
        return Math.max(systemBarPx, cutoutPx);
    }

    /** IME rect height when it spans the container's full width and bottom edge (floating IMEs count as 0). */
    public static int dockedImeBottomPxFromRect(int imeLeftPx, int imeTopPx, int imeRightPx, int imeBottomPx,
                                                int containerWPx, int containerHPx) {
        return imeOrThrow(imeLeftPx, imeTopPx, imeRightPx, imeBottomPx, containerWPx, containerHPx, 0);
    }

    /** Bottom IME edge inset when it is the only non-zero edge (floating IMEs count as 0). */
    public static int dockedImeBottomPxFromInsets(int imeLeftInsetPx, int imeTopInsetPx, int imeRightInsetPx,
                                                  int imeBottomInsetPx, int containerWPx, int containerHPx) {
        return imeOrThrow(imeLeftInsetPx, imeTopInsetPx, imeRightInsetPx, imeBottomInsetPx, containerWPx,
            containerHPx, 1);
    }

    /** Window minus safe-area and keyboard insets (am_and_s_root). */
    public static RootRect computeOfferedRoot(Env env) {
        if (env == null) throw new IllegalArgumentException("env must not be null");
        long[] w = env.words(), r = new long[4];
        AlienJniBridge.leafCall(AlienJniBridge.LEAF_ENV, w, 0, w.length, r, null, 1L, 0L, 0L, 0L, 0L, 0L);
        return new RootRect((int) r[0], (int) r[1], (int) r[2], (int) r[3]);
    }

    public static boolean isValidEnv(Env env) {
        long[] w = (env != null) ? env.words() : null;
        return w != null && AlienJniBridge.leafCall(AlienJniBridge.LEAF_ENV, w, 0, w.length, null, null,
            0L, 0L, 0L, 0L, 0L, 0L) == 1L;
    }

    /** Stage absolutes: the committed env when unchanged and no bump is forced, else a fresh env at next_gen. */
    public void setPendingFromAbsolutes(int scaleQ4, int wQ4, int hQ4, int safeTopQ4, int safeBottomQ4,
                                        int safeLeftQ4, int safeRightQ4, int keyboardBottomQ4) {
        if (ins(INS_SET, new long[]{scaleQ4, wQ4, hQ4, safeTopQ4, safeBottomQ4, safeLeftQ4, safeRightQ4,
                keyboardBottomQ4}, 0L) < 0L) {
            throw new IllegalArgumentException("out-of-envelope or rollover Wave 3 insets tuple");
        }
    }

    public long bumpGenerationForFontChange() { return ins(INS_BUMP, null, 0L); }

    public void syncMinimumGen(long minGen) { if (minGen > 0L) ins(INS_SYNC, null, minGen); }

    public Env commitTuple() {
        ins(INS_COMMIT, null, 0L);
        return envAt(0);
    }

    /** AM_OK, AM_ERR_INVALID (invalid env) or AM_ERR_MEASURE_ENV (older gen, or same gen with new geometry). */
    public int validateStaged(Env staged) {
        return (staged == null) ? AmProtocol.AM_ERR_INVALID : (int) ins(INS_CHECK, staged.words(), 0L);
    }

    public void markEnvGenFaulted(long codeEpoch, long measureEnvGen) {
        hasFaultedEnv = true; faultedCodeEpoch = codeEpoch; faultedEnvGen = measureEnvGen;
    }

    public boolean isEnvGenFaulted(long codeEpoch, long measureEnvGen) {
        return hasFaultedEnv && faultedCodeEpoch == codeEpoch && faultedEnvGen == measureEnvGen;
    }

    public void clearFaultedEnv() { hasFaultedEnv = false; faultedCodeEpoch = 0L; faultedEnvGen = 0L; }
    public Env getCommitted()     { return envAt(0); }
    public Env getPending()       { return envAt(10); }
    public long getNextGen()      { return st[20]; }
}
