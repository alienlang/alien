package com.alien.mobile;

import java.util.List;

/**
 * Pure Wave 3 navigation transition classifier and overlay-budget helper
 * implementing docs/EXP-MOBILE-WAVE3.md section A.5.4:
 *
 * <ul>
 *   <li>Compares ordered committed vs candidate {@code (screenId, rootNodeId, presKind)}
 *       identities; title or prop changes alone never trigger a transition.</li>
 *   <li>Strict prefix extension of exactly one NAV entry (over an all-NAV prefix)
 *       classifies as {@link Kind#PUSH} using the entering root's transition style.</li>
 *   <li>Strict prefix removal of exactly one NAV entry (over an all-NAV prefix)
 *       classifies as {@link Kind#POP} using the departing root's transition style.</li>
 *   <li>Replacements, multi-entry deltas, modal changes, initial mount, FULL_RESET,
 *       reload, recovery, and reduced motion snap immediately.</li>
 *   <li>Post-commit overlay decoration is bounded to 4 MiB of RGBA8 pixels and 200 ms.</li>
 * </ul>
 *
 * Pure JVM with zero Android SDK dependencies.
 */
public final class AlienNavTransition {
    private AlienNavTransition() {}

    public static final int STYLE_NONE  = 0;
    public static final int STYLE_FADE  = 1;
    public static final int STYLE_SLIDE = 2;

    public static final long MAX_OVERLAY_BYTES       = 4L * 1024L * 1024L;
    public static final int  TRANSITION_DURATION_MS  = 200;

    public enum Kind { SNAP, PUSH, POP }

    public static final class TransitionPlan {
        public static final TransitionPlan SNAP_NONE = new TransitionPlan(Kind.SNAP, STYLE_NONE, 0L, 0L);
        public final Kind kind;
        public final int style;
        public final long outgoingRootId;
        public final long destinationRootId;

        public TransitionPlan(Kind kind, int style, long outgoingRootId, long destinationRootId) {
            this.kind = kind;
            this.style = style;
            this.outgoingRootId = outgoingRootId;
            this.destinationRootId = destinationRootId;
        }

        public boolean isAnimated() {
            return (kind == Kind.PUSH || kind == Kind.POP) && style != STYLE_NONE;
        }
    }

    /** Check whether a post-commit overlay bitmap of {@code wPx * hPx} RGBA8 fits the 4 MiB cap. */
    public static boolean canAllocateOverlay(int wPx, int hPx) {
        if (wPx <= 0 || hPx <= 0) return false;
        return 4L * (long) wPx * (long) hPx <= MAX_OVERLAY_BYTES;
    }

    private static boolean sameIdentity(AlienViewBackend.PresentationEntry a,
                                        AlienViewBackend.PresentationEntry b) {
        return a.screenId == b.screenId
            && a.rootNodeId == b.rootNodeId
            && a.presKind == b.presKind;
    }

    private static boolean isValidStyle(int style) {
        return style == STYLE_NONE || style == STYLE_FADE || style == STYLE_SLIDE;
    }

    /**
     * Classify the transition from {@code committed} to {@code candidate}.
     *
     * @param committed              previous committed stack (never null)
     * @param candidate              new candidate stack (never null)
     * @param isFullReset            true on initial mount, FULL_RESET, reload, or recovery
     * @param reducedMotion          true when OS reduced-motion preference is active
     * @param mainRootId             committed main root id (used as outgoing/destination at depth 0)
     * @param enteringTransitionProp PROP_NAV_TRANSITION on the newly pushed NAV root
     * @param departingTransitionProp PROP_NAV_TRANSITION on the pre-turn departing NAV root
     */
    public static TransitionPlan classify(List<AlienViewBackend.PresentationEntry> committed,
                                          List<AlienViewBackend.PresentationEntry> candidate,
                                          boolean isFullReset,
                                          boolean reducedMotion,
                                          long mainRootId,
                                          int enteringTransitionProp,
                                          int departingTransitionProp) {
        if (isFullReset || reducedMotion || committed == null || candidate == null) {
            return TransitionPlan.SNAP_NONE;
        }
        int oldLen = committed.size();
        int newLen = candidate.size();
        if (newLen == oldLen + 1) {
            for (int i = 0; i < oldLen; i++) {
                AlienViewBackend.PresentationEntry prev = committed.get(i);
                AlienViewBackend.PresentationEntry next = candidate.get(i);
                if (prev.presKind != AmProtocol.PRES_NAV || !sameIdentity(prev, next)) {
                    return TransitionPlan.SNAP_NONE;
                }
            }
            AlienViewBackend.PresentationEntry entering = candidate.get(oldLen);
            if (entering.presKind != AmProtocol.PRES_NAV) {
                return TransitionPlan.SNAP_NONE;
            }
            int style = isValidStyle(enteringTransitionProp) ? enteringTransitionProp : STYLE_NONE;
            if (style == STYLE_NONE) {
                return TransitionPlan.SNAP_NONE;
            }
            long outgoing = (oldLen > 0) ? committed.get(oldLen - 1).rootNodeId : mainRootId;
            return new TransitionPlan(Kind.PUSH, style, outgoing, entering.rootNodeId);
        }
        if (oldLen == newLen + 1) {
            for (int i = 0; i < newLen; i++) {
                AlienViewBackend.PresentationEntry prev = committed.get(i);
                AlienViewBackend.PresentationEntry next = candidate.get(i);
                if (prev.presKind != AmProtocol.PRES_NAV || !sameIdentity(prev, next)) {
                    return TransitionPlan.SNAP_NONE;
                }
            }
            AlienViewBackend.PresentationEntry departing = committed.get(newLen);
            if (departing.presKind != AmProtocol.PRES_NAV) {
                return TransitionPlan.SNAP_NONE;
            }
            int style = isValidStyle(departingTransitionProp) ? departingTransitionProp : STYLE_NONE;
            if (style == STYLE_NONE) {
                return TransitionPlan.SNAP_NONE;
            }
            long destination = (newLen > 0) ? candidate.get(newLen - 1).rootNodeId : mainRootId;
            return new TransitionPlan(Kind.POP, style, departing.rootNodeId, destination);
        }
        return TransitionPlan.SNAP_NONE;
    }

    /**
     * Drain-time validation for a captured NAV_POP request per section A.5.4:
     * the committed stack must still have the exact captured top entry and
     * {@code resultingDepth == committed.size() - 1}.
     */
    public static boolean isNavPopStillValid(List<AlienViewBackend.PresentationEntry> committed,
                                             long capturedTopScreenId,
                                             long capturedTopRootId,
                                             int resultingDepth) {
        if (committed == null || committed.isEmpty()) return false;
        int topIdx = committed.size() - 1;
        if (resultingDepth != topIdx) return false;
        AlienViewBackend.PresentationEntry top = committed.get(topIdx);
        return top.screenId == capturedTopScreenId && top.rootNodeId == capturedTopRootId;
    }
}
