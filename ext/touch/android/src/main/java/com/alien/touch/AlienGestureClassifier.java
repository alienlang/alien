package com.alien.touch;

/** Pure Wave 3 gesture classifier for LONG_PRESS (3), SWIPE (11), and REFRESH (12). */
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
        Sample down = samples[0];
        long prevTs = down.timestampMs;
        for (int i = 0; i < samples.length; i++) {
            Sample s = samples[i];
            if (s == null || s.cancelled || s.pointerId != down.pointerId
                    || (i < samples.length - 1 && s.release) || s.timestampMs < prevTs) {
                return Result.NONE;
            }
            prevTs = s.timestampMs;
        }
        Sample last = samples[samples.length - 1];
        long elapsed = last.timestampMs - down.timestampMs;
        long dx = last.xQ4 - down.xQ4, dy = last.yQ4 - down.yQ4;
        if (elapsed < 0L || subOverflows(last.xQ4, down.xQ4, dx) || subOverflows(last.yQ4, down.yQ4, dy)
                || !inQ4Range(dx) || !inQ4Range(dy)) {
            return Result.NONE;
        }
        long adx = Math.abs(dx), ady = Math.abs(dy), a = Math.max(adx, ady), b = Math.min(adx, ady);

        if (elapsed >= LONG_PRESS_MIN_MS && longPressBinding != null && longPressBinding.isEligible()
                && allWithinSquare(samples, down.xQ4, down.yQ4, LONG_PRESS_MAX_MOVE_Q4)) {
            return new Result(Kind.LONG_PRESS, longPressBinding.nodeId, 0, 0L, 0L, elapsed);
        }
        if (!last.release) return Result.NONE;
        if (refreshBinding != null && refreshBinding.isEligible() && !refreshOutstanding
                && logicalScrollYQ4 == 0L && dy >= REFRESH_MIN_PX_Q4 && dy <= AmProtocol.AM_Q4_COORD_MAX && dy >= 2L * adx) {
            return new Result(Kind.REFRESH, refreshBinding.nodeId, 0, dy, 0L, elapsed);
        }
        if (swipeBinding != null && swipeBinding.isEligible()
                && elapsed >= 1L && elapsed <= SWIPE_MAX_MS && a >= SWIPE_MIN_PX_Q4 && a >= 2L * b) {
            int dir = dominantDirection(dx, dy);
            if ((scrollAxisOwner == NativeScrollAxis.VERTICAL && (dir == 3 || dir == 4))
                    || (scrollAxisOwner == NativeScrollAxis.HORIZONTAL && (dir == 1 || dir == 2))) {
                return Result.NONE;
            }
            return new Result(Kind.SWIPE, swipeBinding.nodeId, dir, dx, dy, elapsed);
        }
        return Result.NONE;
    }

    private static boolean subOverflows(long a, long b, long diff) { return ((a ^ b) & (a ^ diff)) < 0L; }
    private static boolean inQ4Range(long v) { return v >= AmProtocol.AM_Q4_COORD_MIN && v <= AmProtocol.AM_Q4_COORD_MAX; }

    private static boolean allWithinSquare(Sample[] samples, long baseX, long baseY, int maxMoveQ4) {
        for (Sample s : samples) {
            long dx = s.xQ4 - baseX, dy = s.yQ4 - baseY;
            if (subOverflows(s.xQ4, baseX, dx) || subOverflows(s.yQ4, baseY, dy)
                    || !inQ4Range(dx) || !inQ4Range(dy) || Math.max(Math.abs(dx), Math.abs(dy)) > maxMoveQ4) {
                return false;
            }
        }
        return true;
    }

    public static int dominantDirection(long dx, long dy) {
        long negAdx = dx > 0L ? -dx : dx, negAdy = dy > 0L ? -dy : dy;
        return (negAdx < negAdy) ? (dx < 0L ? 1 : 2) : (dy < 0L ? 3 : 4);
    }

    public static boolean isSwipeRecordValid(long dxQ4, long dyQ4, int direction, long elapsedMs) {
        if (direction < 1 || direction > 4 || elapsedMs < 1L || elapsedMs > SWIPE_MAX_MS
                || !inQ4Range(dxQ4) || !inQ4Range(dyQ4)) {
            return false;
        }
        long adx = Math.abs(dxQ4), ady = Math.abs(dyQ4), a = Math.max(adx, ady), b = Math.min(adx, ady);
        return a >= SWIPE_MIN_PX_Q4 && a >= 2L * b && dominantDirection(dxQ4, dyQ4) == direction;
    }

    public static boolean isRefreshRecordValid(long pullQ4) {
        return pullQ4 >= REFRESH_MIN_PX_Q4 && pullQ4 <= AmProtocol.AM_Q4_COORD_MAX;
    }

    public static Result accessibilityRefresh(Binding refreshBinding) {
        return (refreshBinding == null || !refreshBinding.isEligible())
            ? Result.NONE : new Result(Kind.REFRESH, refreshBinding.nodeId, 0, REFRESH_MIN_PX_Q4, 0L, 0L);
    }
}
