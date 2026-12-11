package com.alien.touch;

/**
 * Pure Wave 3 gesture classifier for LONG_PRESS (3), SWIPE (11), and
 * REFRESH (12) implementing the exact thresholds, precedence, and wire
 * validation rules from docs/TOUCH-WAVE3.md sections A.4 and A.5.2.
 *
 * <ul>
 *   <li>LONG_PRESS: single pointer held >= 500 ms with max(|dx|,|dy|) <= 128 q4
 *       at every sample; emits at threshold deadline or release, suppressing
 *       TAP, SWIPE, and REFRESH.</li>
 *   <li>REFRESH: single pointer release with dy >= 1024 q4, dy >= 2*|dx|,
 *       logical scroll offset 0, refreshing=0, no outstanding refresh, and no
 *       claimed scroll or positive content scroll.</li>
 *   <li>SWIPE: single pointer release in 1..500 ms, a >= 768 q4, a >= 2*b,
 *       dx/dy in [-536870912, 536870911], respecting native scroll-axis ownership.</li>
 * </ul>
 *
 * Pure JVM with zero Android SDK dependencies.
 */
public final class AlienGestureClassifier {

    public static final long LONG_PRESS_MIN_MS      = 500L;
    public static final int  LONG_PRESS_MAX_MOVE_Q4 = 128;

    public static final long SWIPE_MAX_MS    = 500L;
    public static final int  SWIPE_MIN_PX_Q4 = 768;

    public static final long REFRESH_MIN_MS    = 1L;
    public static final int  REFRESH_MIN_PX_Q4 = 1024;

    /** One normalized touch sample in root coordinates. */
    public static final class Sample {
        public final int pointerId;
        public final long xQ4;
        public final long yQ4;
        public final long timestampMs;
        public final boolean release;
        public final boolean cancelled;

        public Sample(int pointerId, long xQ4, long yQ4, long timestampMs,
                      boolean release, boolean cancelled) {
            this.pointerId = pointerId;
            this.xQ4 = xQ4;
            this.yQ4 = yQ4;
            this.timestampMs = timestampMs;
            this.release = release;
            this.cancelled = cancelled;
        }
    }

    /** Capture-time binding tuple for a gesture. */
    public static final class Binding {
        public final long nodeId;
        public final long handlerId;
        public final long viewEpoch;
        public final long bindIncarnation;
        public final boolean enabled;
        public final boolean visible;

        public Binding(long nodeId, long handlerId, long viewEpoch,
                       long bindIncarnation, boolean enabled, boolean visible) {
            this.nodeId = nodeId;
            this.handlerId = handlerId;
            this.viewEpoch = viewEpoch;
            this.bindIncarnation = bindIncarnation;
            this.enabled = enabled;
            this.visible = visible;
        }

        public boolean isEligible() {
            return nodeId != 0L && handlerId != 0L && enabled && visible;
        }
    }

    public enum Kind { LONG_PRESS, SWIPE, REFRESH, NONE }

    public static final class Result {
        public static final Result NONE = new Result(Kind.NONE, 0L, 0, 0L, 0L, 0L);
        public final Kind kind;
        public final long targetNodeId;
        public final int  direction;     // SWIPE: 1 left / 2 right / 3 up / 4 down
        public final long arg0;          // SWIPE: dx_q4, REFRESH: pull_q4
        public final long arg2;          // SWIPE: dy_q4
        public final long elapsedMs;

        public Result(Kind kind, long target, int dir, long arg0, long arg2, long elapsedMs) {
            this.kind = kind;
            this.targetNodeId = target;
            this.direction = dir;
            this.arg0 = arg0;
            this.arg2 = arg2;
            this.elapsedMs = elapsedMs;
        }
    }

    public enum NativeScrollAxis { NONE, VERTICAL, HORIZONTAL }

    /**
     * Classify one gesture sequence without scroll-claim cancellation.
     */
    public static Result classify(Sample[] samples,
                                  Binding longPressBinding,
                                  Binding swipeBinding,
                                  Binding refreshBinding,
                                  NativeScrollAxis scrollAxisOwner,
                                  long logicalScrollYQ4,
                                  boolean refreshOutstanding) {
        return classify(samples, longPressBinding, swipeBinding, refreshBinding,
            scrollAxisOwner, logicalScrollYQ4, refreshOutstanding, false);
    }

    /**
     * Classify one gesture sequence from primary down through deadline/release/cancel.
     *
     * @param samples            root-coordinate q4 samples in non-decreasing timestamp order
     * @param longPressBinding   capture-time binding for LONG_PRESS (nullable)
     * @param swipeBinding       capture-time binding for SWIPE (nullable)
     * @param refreshBinding     REFRESH binding for SCROLL_VIEW/LAZY_LIST (nullable)
     * @param scrollAxisOwner    native scroll container axis, or NONE
     * @param logicalScrollYQ4   committed logical scroll offset at down
     * @param refreshOutstanding true if refreshing=1 or an earlier refresh is pending
     * @param scrollClaimed      true if native scroll/back/IME recognizer claimed the sequence
     */
    public static Result classify(Sample[] samples,
                                  Binding longPressBinding,
                                  Binding swipeBinding,
                                  Binding refreshBinding,
                                  NativeScrollAxis scrollAxisOwner,
                                  long logicalScrollYQ4,
                                  boolean refreshOutstanding,
                                  boolean scrollClaimed) {
        if (samples == null || samples.length == 0 || scrollClaimed) return Result.NONE;
        Sample down = samples[0];
        if (down == null) return Result.NONE;
        long prevTs = down.timestampMs;
        for (int i = 0; i < samples.length; i++) {
            Sample s = samples[i];
            if (s == null || s.cancelled || s.pointerId != down.pointerId) {
                return Result.NONE;
            }
            if (i < samples.length - 1 && s.release) {
                return Result.NONE;
            }
            if (s.timestampMs < prevTs) {
                return Result.NONE;
            }
            prevTs = s.timestampMs;
        }
        Sample last = samples[samples.length - 1];
        long elapsed = last.timestampMs - down.timestampMs;
        if (elapsed < 0L) {
            return Result.NONE;
        }

        // Safe i64 difference check against overflow and the q4 envelope.
        long dx = last.xQ4 - down.xQ4;
        long dy = last.yQ4 - down.yQ4;
        if (subOverflows(last.xQ4, down.xQ4, dx) || subOverflows(last.yQ4, down.yQ4, dy)
            || !inQ4Range(dx) || !inQ4Range(dy)) {
            return Result.NONE;
        }
        long adx = Math.abs(dx);
        long ady = Math.abs(dy);
        long a = Math.max(adx, ady);
        long b = Math.min(adx, ady);

        // (1) LONG_PRESS: emits at threshold deadline (>= 500 ms) even before release,
        // or on the first delivered sample/release after it, suppressing TAP/SWIPE/REFRESH.
        if (elapsed >= LONG_PRESS_MIN_MS
            && longPressBinding != null && longPressBinding.isEligible()
            && allWithinSquare(samples, down.xQ4, down.yQ4, LONG_PRESS_MAX_MOVE_Q4)) {
            return new Result(Kind.LONG_PRESS, longPressBinding.nodeId, 0, 0L, 0L, elapsed);
        }

        if (!last.release) {
            return Result.NONE;
        }

        // (2) REFRESH takes precedence over SWIPE for a downward pull from logical offset 0.
        if (refreshBinding != null && refreshBinding.isEligible()
            && !refreshOutstanding
            && logicalScrollYQ4 == 0L
            && dy >= REFRESH_MIN_PX_Q4
            && dy <= AmProtocol.AM_Q4_COORD_MAX
            && dy >= 2L * adx) {
            return new Result(Kind.REFRESH, refreshBinding.nodeId, 0, dy, 0L, elapsed);
        }

        // (3) SWIPE on release in 1..500 ms, a >= 768 q4, a >= 2*b, and scroll-axis compatible.
        if (swipeBinding != null && swipeBinding.isEligible()
            && elapsed >= 1L && elapsed <= SWIPE_MAX_MS
            && a >= SWIPE_MIN_PX_Q4
            && a >= 2L * b) {
            int dir = dominantDirection(dx, dy);
            if (scrollAxisOwner == NativeScrollAxis.VERTICAL && (dir == 3 || dir == 4)) {
                return Result.NONE;
            }
            if (scrollAxisOwner == NativeScrollAxis.HORIZONTAL && (dir == 1 || dir == 2)) {
                return Result.NONE;
            }
            return new Result(Kind.SWIPE, swipeBinding.nodeId, dir, dx, dy, elapsed);
        }
        return Result.NONE;
    }

    private static boolean subOverflows(long a, long b, long diff) {
        return ((a ^ b) & (a ^ diff)) < 0L;
    }

    private static boolean inQ4Range(long v) {
        return v >= AmProtocol.AM_Q4_COORD_MIN && v <= AmProtocol.AM_Q4_COORD_MAX;
    }

    private static boolean allWithinSquare(Sample[] samples, long baseX, long baseY, int maxMoveQ4) {
        for (Sample s : samples) {
            long dx = s.xQ4 - baseX;
            long dy = s.yQ4 - baseY;
            if (subOverflows(s.xQ4, baseX, dx) || subOverflows(s.yQ4, baseY, dy)
                || !inQ4Range(dx) || !inQ4Range(dy)) return false;
            if (Math.max(Math.abs(dx), Math.abs(dy)) > maxMoveQ4) return false;
        }
        return true;
    }

    /** Return 1 (left), 2 (right), 3 (up), 4 (down); dominant axis decides sign. */
    public static int dominantDirection(long dx, long dy) {
        long negAdx = dx > 0L ? -dx : dx;
        long negAdy = dy > 0L ? -dy : dy;
        if (negAdx < negAdy) {
            return dx < 0L ? 1 : 2;
        }
        return dy < 0L ? 3 : 4;
    }

    /**
     * Validate a Wave 3 SWIPE AMEV record per docs/TOUCH-WAVE3.md section A.4.
     */
    public static boolean isSwipeRecordValid(long dxQ4, long dyQ4, int direction, long elapsedMs) {
        if (direction < 1 || direction > 4) return false;
        if (elapsedMs < 1L || elapsedMs > SWIPE_MAX_MS) return false;
        if (!inQ4Range(dxQ4) || !inQ4Range(dyQ4)) return false;
        long adx = Math.abs(dxQ4);
        long ady = Math.abs(dyQ4);
        long a = Math.max(adx, ady);
        long b = Math.min(adx, ady);
        if (a < SWIPE_MIN_PX_Q4) return false;
        if (a < 2L * b) return false;
        return dominantDirection(dxQ4, dyQ4) == direction;
    }

    /** Validate a Wave 3 REFRESH AMEV record pull_q4 in [1024, 536870911]. */
    public static boolean isRefreshRecordValid(long pullQ4) {
        return pullQ4 >= REFRESH_MIN_PX_Q4 && pullQ4 <= AmProtocol.AM_Q4_COORD_MAX;
    }

    /** Accessibility refresh action emits REFRESH with pull_q4 = 1024. */
    public static Result accessibilityRefresh(Binding refreshBinding) {
        if (refreshBinding == null || !refreshBinding.isEligible()) return Result.NONE;
        return new Result(Kind.REFRESH, refreshBinding.nodeId, 0, REFRESH_MIN_PX_Q4, 0L, 0L);
    }
}
