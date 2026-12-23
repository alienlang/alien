package com.alien.touch;

/** Pure Wave 3 accessibility semantics shared between AndroidViewBackend and headless tests. */
public final class AlienAccessibility {
    private AlienAccessibility() {}

    public static final int A11Y_TRAIT_HEADING    = 0x01;
    public static final int A11Y_TRAIT_SELECTED   = 0x02;
    public static final int A11Y_TRAIT_HIDDEN     = 0x04;
    public static final int A11Y_TRAIT_VALID_MASK = A11Y_TRAIT_HEADING | A11Y_TRAIT_SELECTED | A11Y_TRAIT_HIDDEN;

    public enum Role { NATURAL, BUTTON, IMAGE, HEADER, LINK, TEXT, PROGRESS }
    private static final Role[] ROLES = Role.values();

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

    /** Role / trait / kind resolution runs in am_and_s_a11y (role | heading 16 | selected 32 | hidden 64 | name 128) */
    public static Semantics resolve(int viewKind, String label, String roleStr, int traitMask, boolean enabled) {
        Role role = parseRole(roleStr);
        int r = (int) AlienJniBridge.leaf(AlienJniBridge.LEAF_A11Y, viewKind, (role == null) ? -1 : role.ordinal(),
            traitMask, 0L, 0L, 0L, 0L);
        return new Semantics(((r & 128) == 0 || label == null || label.isEmpty()) ? null : label, ROLES[r & 15],
            (r & 16) != 0, (r & 32) != 0, (r & 64) != 0, enabled);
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
