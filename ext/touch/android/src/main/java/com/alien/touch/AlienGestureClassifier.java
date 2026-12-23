package com.alien.touch;

/** Wave 3 gesture classifier for LONG_PRESS (3), SWIPE (11), and REFRESH (12); thresholds run in am_and_s_gesture. */
public final class AlienGestureClassifier {

    public static final long LONG_PRESS_MIN_MS      = 500L;
    public static final int  LONG_PRESS_MAX_MOVE_Q4 = 128;
    public static final long SWIPE_MAX_MS           = 500L;
    public static final int  SWIPE_MIN_PX_Q4        = 768;
    public static final long REFRESH_MIN_MS         = 1L;
    public static final int  REFRESH_MIN_PX_Q4      = 1024;

    public static final class Sample {
        public final int pointerId;
        public final long xQ4, yQ4, timestampMs;
        public final boolean release, cancelled;

        public Sample(int pointerId, long xQ4, long yQ4, long timestampMs, boolean release, boolean cancelled) {
            this.pointerId = pointerId; this.xQ4 = xQ4; this.yQ4 = yQ4;
            this.timestampMs = timestampMs; this.release = release; this.cancelled = cancelled;
        }
    }

    public static final class Binding {
        public final long nodeId, handlerId, viewEpoch, bindIncarnation;
        public final boolean enabled, visible;

        public Binding(long nodeId, long handlerId, long viewEpoch, long bindIncarnation, boolean enabled, boolean visible) {
            this.nodeId = nodeId; this.handlerId = handlerId; this.viewEpoch = viewEpoch;
            this.bindIncarnation = bindIncarnation; this.enabled = enabled; this.visible = visible;
        }

        public boolean isEligible() { return nodeId != 0L && handlerId != 0L && enabled && visible; }
    }

    public enum Kind { LONG_PRESS, SWIPE, REFRESH, NONE }
    private static final Kind[] KINDS = Kind.values();
    public enum NativeScrollAxis { NONE, VERTICAL, HORIZONTAL }

    public static final class Result {
        public static final Result NONE = new Result(Kind.NONE, 0L, 0, 0L, 0L, 0L);
        public final Kind kind;
        public final long targetNodeId, arg0, arg2, elapsedMs;
        public final int direction;

        public Result(Kind kind, long target, int dir, long arg0, long arg2, long elapsedMs) {
            this.kind = kind; this.targetNodeId = target; this.direction = dir;
            this.arg0 = arg0; this.arg2 = arg2; this.elapsedMs = elapsedMs;
        }
    }

    public static Result classify(Sample[] samples, Binding longPressBinding, Binding swipeBinding,
                                  Binding refreshBinding, NativeScrollAxis scrollAxisOwner,
                                  long logicalScrollYQ4, boolean refreshOutstanding) {
        return classify(samples, longPressBinding, swipeBinding, refreshBinding,
            scrollAxisOwner, logicalScrollYQ4, refreshOutstanding, false);
    }

    public static Result classify(Sample[] samples, Binding longPressBinding, Binding swipeBinding,
                                  Binding refreshBinding, NativeScrollAxis scrollAxisOwner,
                                  long logicalScrollYQ4, boolean refreshOutstanding, boolean scrollClaimed) {
        if (samples == null || samples.length == 0 || scrollClaimed || samples[0] == null) return Result.NONE;
        long lp = eligibleNode(longPressBinding), sw = eligibleNode(swipeBinding), rf = eligibleNode(refreshBinding);
        if (lp == 0L && sw == 0L && rf == 0L) return Result.NONE;
        /* Reject a broken trace (null, cancelled, foreign pointer, early release, time going back) at its first bad
         * sample, before any O(n) allocation; am_and_s_gesture re-checks every invariant. */
        for (int i = 0, p = samples[0].pointerId; i < samples.length; i++) {
            Sample s = samples[i];
            if (s == null || s.cancelled || s.pointerId != p || (i < samples.length - 1 && s.release)
                    || (i > 0 && s.timestampMs < samples[i - 1].timestampMs)) return Result.NONE;
        }
        /* Packed [x, y, ts, pointer | release << 32 | cancelled << 33] samples for am_and_s_gesture. */
        long[] packed = new long[samples.length * 4], out = new long[6];
        for (int i = 0; i < samples.length; i++) {
            Sample s = samples[i];
            packed[4 * i] = s.xQ4; packed[4 * i + 1] = s.yQ4; packed[4 * i + 2] = s.timestampMs;
            packed[4 * i + 3] = (s.pointerId & 0xFFFFFFFFL) | (s.release ? 1L << 32 : 0L)
                | (s.cancelled ? 1L << 33 : 0L);
        }
        int k = (int) AlienJniBridge.leafCall(AlienJniBridge.LEAF_GESTURE, packed, 0, packed.length, out, null,
            lp, sw, rf, scrollAxisOwner == null ? 0 : scrollAxisOwner.ordinal(),
            logicalScrollYQ4, refreshOutstanding ? 1 : 0);
        return (k < 0 || k >= 3) ? Result.NONE
            : new Result(KINDS[k], out[1], (int) out[2], out[3], out[4], out[5]);
    }

    private static long eligibleNode(Binding b) { return (b != null && b.isEligible()) ? b.nodeId : 0L; }

    public static int dominantDirection(long dx, long dy) {
        return (int) AlienJniBridge.leaf(AlienJniBridge.LEAF_SWIPE_DIR, dx, dy);
    }

    public static boolean isSwipeRecordValid(long dxQ4, long dyQ4, int direction, long elapsedMs) {
        return AlienJniBridge.leaf(AlienJniBridge.LEAF_SWIPE_OK, dxQ4, dyQ4, direction, elapsedMs,
            0L, 0L, 0L) != 0L;
    }

    public static boolean isRefreshRecordValid(long pullQ4) {
        return AlienJniBridge.leaf(AlienJniBridge.LEAF_REFRESH_OK, pullQ4, 0L) != 0L;
    }

    public static Result accessibilityRefresh(Binding refreshBinding) {
        return (refreshBinding == null || !refreshBinding.isEligible())
            ? Result.NONE : new Result(Kind.REFRESH, refreshBinding.nodeId, 0, REFRESH_MIN_PX_Q4, 0L, 0L);
    }
}
