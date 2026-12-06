package com.alien.mobile;

/**
 * Pure Wave 3 accessibility semantics shared between the live
 * AndroidViewBackend TalkBack AccessibilityDelegate and headless tests.
 * Implements the exact role/trait/hidden rules from
 * docs/EXP-MOBILE-WAVE3.md section A.5.5:
 *
 * <ul>
 *   <li>Role strings are exact, case-sensitive; TEXT_FIELD and TOGGLE admit
 *       only the natural (empty) role.</li>
 *   <li>Trait mask admits only 0x01 heading, 0x02 selected, 0x04 hidden.</li>
 *   <li>hidden dominates label/role/selection and excludes the entire subtree.</li>
 *   <li>Unset or empty label falls back to native defaults, never test_id.</li>
 *   <li>Unlabelled, unbound layout containers, decorative IMAGE, and SPACER
 *       are not accessibility stops.</li>
 * </ul>
 *
 * Zero Android SDK dependencies.
 */
public final class AlienAccessibility {
    private AlienAccessibility() {}

    public static final int A11Y_TRAIT_HEADING  = 0x01;
    public static final int A11Y_TRAIT_SELECTED = 0x02;
    public static final int A11Y_TRAIT_HIDDEN   = 0x04;
    public static final int A11Y_TRAIT_VALID_MASK =
        A11Y_TRAIT_HEADING | A11Y_TRAIT_SELECTED | A11Y_TRAIT_HIDDEN;

    public enum Role {
        NATURAL,      // "" or unset: keep widget natural semantics
        BUTTON,       // "button"
        IMAGE,        // "image"
        HEADER,       // "header" (implies heading trait)
        LINK,         // "link"
        TEXT,         // "text"
        PROGRESS      // "progress" (also accepts "progressbar")
    }

    /** Immutable resolved accessibility semantics for one node. */
    public static final class Semantics {
        public final String name;        // null for natural fallback
        public final Role role;
        public final boolean heading;
        public final boolean selected;
        public final boolean hidden;
        public final boolean enabled;

        public Semantics(String name, Role role, boolean heading, boolean selected,
                         boolean hidden, boolean enabled) {
            this.name = name;
            this.role = role;
            this.heading = heading;
            this.selected = selected;
            this.hidden = hidden;
            this.enabled = enabled;
        }
    }

    /**
     * Parse a canonical Wave 3 role string. Returns null on unknown non-empty
     * role (caller fails Pass 1 validation with AM_ERR_INVALID). Empty or null
     * maps to {@link Role#NATURAL}.
     */
    public static Role parseRole(String role) {
        if (role == null || role.isEmpty()) return Role.NATURAL;
        switch (role) {
            case "button":      return Role.BUTTON;
            case "image":       return Role.IMAGE;
            case "header":      return Role.HEADER;
            case "link":        return Role.LINK;
            case "text":        return Role.TEXT;
            case "progress":    return Role.PROGRESS;
            case "progressbar": return Role.PROGRESS;
            default:            return null;
        }
    }

    /** Validate the Wave 3 trait mask: only bits {@code 0x01 | 0x02 | 0x04}. */
    public static boolean isValidTraitMask(int mask) {
        return (mask & ~A11Y_TRAIT_VALID_MASK) == 0;
    }

    /**
     * Enforce the role/kind rule: null roles are rejected; TEXT_FIELD and
     * TOGGLE admit only {@link Role#NATURAL}.
     */
    public static boolean isRoleAllowedForKind(int viewKind, Role role) {
        if (role == null) return false;
        if (role == Role.NATURAL) return true;
        if (viewKind == AmProtocol.VIEW_TEXT_FIELD || viewKind == AmProtocol.VIEW_TOGGLE) {
            return false;
        }
        return true;
    }

    /**
     * Resolve the final accessibility semantics for a Wave 3 node. {@code hidden}
     * dominates and clears label/role/selection; {@code header} implies heading.
     */
    public static Semantics resolve(int viewKind, String label, String roleStr, int traitMask,
                                    boolean enabled) {
        Role role = parseRole(roleStr);
        if (role == null || !isValidTraitMask(traitMask)) {
            return new Semantics(null, Role.NATURAL, false, false, false, enabled);
        }
        if (!isRoleAllowedForKind(viewKind, role)) {
            role = Role.NATURAL;
        }
        boolean hidden   = (traitMask & A11Y_TRAIT_HIDDEN)   != 0;
        boolean selected = (traitMask & A11Y_TRAIT_SELECTED) != 0;
        boolean heading  = (traitMask & A11Y_TRAIT_HEADING)  != 0 || role == Role.HEADER;
        if (hidden) {
            return new Semantics(null, Role.NATURAL, false, false, true, enabled);
        }
        String name = (label == null || label.isEmpty()) ? null : label;
        return new Semantics(name, role, heading, selected, false, enabled);
    }

    /**
     * Map the resolved role to a TalkBack Android class name for
     * {@code AccessibilityNodeInfo.setClassName}. Returns null to keep the
     * widget's natural class unchanged.
     */
    public static String androidClassNameFor(Role role) {
        if (role == null) return null;
        switch (role) {
            case BUTTON:   return "android.widget.Button";
            case IMAGE:    return "android.widget.ImageView";
            case TEXT:     return "android.widget.TextView";
            case LINK:     return "android.widget.TextView";
            case PROGRESS: return "android.widget.ProgressBar";
            case HEADER:
            case NATURAL:
            default:       return null;
        }
    }

    /**
     * True if a view kind naturally represents content or an interactive leaf
     * even without an explicit label, role, or TAP/TOGGLE binding.
     */
    public static boolean isNaturalAccessibilityLeaf(int viewKind) {
        return viewKind == AmProtocol.VIEW_TEXT
            || viewKind == AmProtocol.VIEW_BUTTON
            || viewKind == AmProtocol.VIEW_TEXT_FIELD
            || viewKind == AmProtocol.VIEW_TOGGLE;
    }

    /**
     * Determine whether a node is a TalkBack accessibility stop.
     * Hidden nodes are never stops; bound TAP/TOGGLE, explicit labels, explicit
     * roles, or heading/selected traits make a node a stop. Unlabelled, unbound
     * layout containers, decorative IMAGE, and SPACER are not stops.
     */
    public static boolean isAccessibilityStop(int viewKind, Semantics sem,
                                              boolean hasBoundTap, boolean hasBoundToggle) {
        if (sem == null || sem.hidden) return false;
        if (hasBoundTap || hasBoundToggle) return true;
        if (sem.name != null) return true;
        if (sem.role != Role.NATURAL || sem.heading || sem.selected) return true;
        return isNaturalAccessibilityLeaf(viewKind);
    }
}
