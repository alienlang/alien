package com.alien.touch;

/** Pure Wave 3 accessibility semantics shared between AndroidViewBackend and headless tests. */
public final class AlienAccessibility {
    private AlienAccessibility() {}

    public static final int A11Y_TRAIT_HEADING    = 0x01;
    public static final int A11Y_TRAIT_SELECTED   = 0x02;
    public static final int A11Y_TRAIT_HIDDEN     = 0x04;
    public static final int A11Y_TRAIT_VALID_MASK = A11Y_TRAIT_HEADING | A11Y_TRAIT_SELECTED | A11Y_TRAIT_HIDDEN;

    public enum Role { NATURAL, BUTTON, IMAGE, HEADER, LINK, TEXT, PROGRESS }

    public static final class Semantics {
        public final String name;
        public final Role role;
        public final boolean heading, selected, hidden, enabled;

        public Semantics(String name, Role role, boolean heading, boolean selected, boolean hidden, boolean enabled) {
            this.name = name; this.role = role; this.heading = heading;
            this.selected = selected; this.hidden = hidden; this.enabled = enabled;
        }
    }

    public static Role parseRole(String role) {
        if (role == null || role.isEmpty()) return Role.NATURAL;
        switch (role) {
            case "button": return Role.BUTTON;
            case "image":  return Role.IMAGE;
            case "header": return Role.HEADER;
            case "link":   return Role.LINK;
            case "text":   return Role.TEXT;
            case "progress": case "progressbar": return Role.PROGRESS;
            default:       return null;
        }
    }

    public static boolean isValidTraitMask(int mask) { return (mask & ~A11Y_TRAIT_VALID_MASK) == 0; }

    public static boolean isRoleAllowedForKind(int viewKind, Role role) {
        if (role == null) return false;
        return role == Role.NATURAL || (viewKind != AmProtocol.VIEW_TEXT_FIELD && viewKind != AmProtocol.VIEW_TOGGLE);
    }

    public static Semantics resolve(int viewKind, String label, String roleStr, int traitMask, boolean enabled) {
        Role role = parseRole(roleStr);
        if (role == null || !isValidTraitMask(traitMask)) {
            return new Semantics(null, Role.NATURAL, false, false, false, enabled);
        }
        if (!isRoleAllowedForKind(viewKind, role)) role = Role.NATURAL;
        if ((traitMask & A11Y_TRAIT_HIDDEN) != 0) {
            return new Semantics(null, Role.NATURAL, false, false, true, enabled);
        }
        boolean heading = (traitMask & A11Y_TRAIT_HEADING) != 0 || role == Role.HEADER;
        boolean selected = (traitMask & A11Y_TRAIT_SELECTED) != 0;
        return new Semantics((label == null || label.isEmpty()) ? null : label, role, heading, selected, false, enabled);
    }

    public static String androidClassNameFor(Role role) {
        if (role == null) return null;
        switch (role) {
            case BUTTON:   return "android.widget.Button";
            case IMAGE:    return "android.widget.ImageView";
            case TEXT: case LINK: return "android.widget.TextView";
            case PROGRESS: return "android.widget.ProgressBar";
            default:       return null;
        }
    }

    public static boolean isNaturalAccessibilityLeaf(int viewKind) {
        return viewKind == AmProtocol.VIEW_TEXT || viewKind == AmProtocol.VIEW_BUTTON
            || viewKind == AmProtocol.VIEW_TEXT_FIELD || viewKind == AmProtocol.VIEW_TOGGLE;
    }

    public static boolean isAccessibilityStop(int viewKind, Semantics sem, boolean hasBoundTap, boolean hasBoundToggle) {
        if (sem == null || sem.hidden) return false;
        return hasBoundTap || hasBoundToggle || sem.name != null || sem.role != Role.NATURAL
            || sem.heading || sem.selected || isNaturalAccessibilityLeaf(viewKind);
    }
}
