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

    private static boolean navPrefixMatches(List<AlienViewBackend.PresentationEntry> a,
                                            List<AlienViewBackend.PresentationEntry> b, int len) {
        for (int i = 0; i < len; i++) {
            AlienViewBackend.PresentationEntry p = a.get(i), q = b.get(i);
            if (p.presKind != AmProtocol.PRES_NAV || p.screenId != q.screenId
                    || p.rootNodeId != q.rootNodeId || p.presKind != q.presKind) {
                return false;
            }
        }
        return true;
    }

    public static TransitionPlan classify(List<AlienViewBackend.PresentationEntry> committed,
                                          List<AlienViewBackend.PresentationEntry> candidate,
                                          boolean isFullReset, boolean reducedMotion, long mainRootId,
                                          int enteringTransitionProp, int departingTransitionProp) {
        if (isFullReset || reducedMotion || committed == null || candidate == null) return TransitionPlan.SNAP_NONE;
        int oldLen = committed.size(), newLen = candidate.size();
        if (newLen == oldLen + 1) {
            if (!navPrefixMatches(committed, candidate, oldLen)) return TransitionPlan.SNAP_NONE;
            AlienViewBackend.PresentationEntry entering = candidate.get(oldLen);
            if (entering.presKind != AmProtocol.PRES_NAV
                    || (enteringTransitionProp != STYLE_FADE && enteringTransitionProp != STYLE_SLIDE)) {
                return TransitionPlan.SNAP_NONE;
            }
            long outgoing = (oldLen > 0) ? committed.get(oldLen - 1).rootNodeId : mainRootId;
            return new TransitionPlan(Kind.PUSH, enteringTransitionProp, outgoing, entering.rootNodeId);
        }
        if (oldLen == newLen + 1) {
            if (!navPrefixMatches(committed, candidate, newLen)) return TransitionPlan.SNAP_NONE;
            AlienViewBackend.PresentationEntry departing = committed.get(newLen);
            if (departing.presKind != AmProtocol.PRES_NAV
                    || (departingTransitionProp != STYLE_FADE && departingTransitionProp != STYLE_SLIDE)) {
                return TransitionPlan.SNAP_NONE;
            }
            long dest = (newLen > 0) ? candidate.get(newLen - 1).rootNodeId : mainRootId;
            return new TransitionPlan(Kind.POP, departingTransitionProp, departing.rootNodeId, dest);
        }
        return TransitionPlan.SNAP_NONE;
    }

    public static boolean isNavPopStillValid(List<AlienViewBackend.PresentationEntry> committed,
                                             long capturedTopScreenId, long capturedTopRootId, int resultingDepth) {
        if (committed == null || committed.isEmpty() || resultingDepth != committed.size() - 1) return false;
        AlienViewBackend.PresentationEntry top = committed.get(committed.size() - 1);
        return top.screenId == capturedTopScreenId && top.rootNodeId == capturedTopRootId;
    }
}
