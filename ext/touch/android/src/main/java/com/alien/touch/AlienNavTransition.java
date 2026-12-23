package com.alien.touch;

import java.util.List;

/** Pure Wave 3 navigation transition classifier and overlay-budget helper. */
public final class AlienNavTransition {
    private AlienNavTransition() {}

    public static final int  STYLE_NONE             = 0;
    public static final int  STYLE_FADE             = 1;
    public static final int  STYLE_SLIDE            = 2;
    public static final long MAX_OVERLAY_BYTES      = 4L * 1024L * 1024L;
    public static final int  TRANSITION_DURATION_MS = 200;

    public enum Kind { SNAP, PUSH, POP }

    public static final class TransitionPlan {
        public static final TransitionPlan SNAP_NONE = new TransitionPlan(Kind.SNAP, STYLE_NONE, 0L, 0L);
        public final Kind kind;
        public final int style;
        public final long outgoingRootId, destinationRootId;

        public TransitionPlan(Kind kind, int style, long outgoingRootId, long destinationRootId) {
            this.kind = kind; this.style = style;
            this.outgoingRootId = outgoingRootId; this.destinationRootId = destinationRootId;
        }

        public boolean isAnimated() { return (kind == Kind.PUSH || kind == Kind.POP) && style != STYLE_NONE; }
    }

    public static boolean canAllocateOverlay(int wPx, int hPx) {
        return wPx > 0 && hPx > 0 && 4L * (long) wPx * (long) hPx <= MAX_OVERLAY_BYTES;
    }

    /** PRES_NAV push / pop plan; the prefix match, entry kinds and style gate run in am_and_s_nav. */
    public static TransitionPlan classify(List<AlienViewBackend.PresentationEntry> committed,
                                          List<AlienViewBackend.PresentationEntry> candidate,
                                          boolean isFullReset, boolean reducedMotion, long mainRootId,
                                          int enteringTransitionProp, int departingTransitionProp) {
        if (isFullReset || reducedMotion || committed == null || candidate == null
                || Math.abs(candidate.size() - committed.size()) != 1) return TransitionPlan.SNAP_NONE;
        int oldLen = committed.size(), n = oldLen + candidate.size();
        long[] p = new long[3 * n], out = new long[3];
        for (int i = 0; i < n; i++) {
            AlienViewBackend.PresentationEntry e = (i < oldLen) ? committed.get(i) : candidate.get(i - oldLen);
            p[3 * i] = e.screenId; p[3 * i + 1] = e.rootNodeId; p[3 * i + 2] = e.presKind;
        }
        long k = AlienJniBridge.leafCall(AlienJniBridge.LEAF_NAV, p, 0, p.length, out, null, oldLen, mainRootId,
            enteringTransitionProp, departingTransitionProp, 0L, 0L);
        return (k != 1L && k != 2L) ? TransitionPlan.SNAP_NONE
            : new TransitionPlan((k == 1L) ? Kind.PUSH : Kind.POP, (int) out[0], out[1], out[2]);
    }

    public static boolean isNavPopStillValid(List<AlienViewBackend.PresentationEntry> committed,
                                             long capturedTopScreenId, long capturedTopRootId, int resultingDepth) {
        if (committed == null || committed.isEmpty() || resultingDepth != committed.size() - 1) return false;
        AlienViewBackend.PresentationEntry top = committed.get(committed.size() - 1);
        return top.screenId == capturedTopScreenId && top.rootNodeId == capturedTopRootId;
    }
}
