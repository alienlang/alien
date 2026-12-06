package com.alien.mobile;

/**
 * Pure Wave 3 URI and asset-ID grammar validator shared by the Android image
 * loader and the deep-link ingress FIFO. Implements the HTTPS image URI
 * grammar, bundle:// cache-key normalization, lowercase ASCII asset-ID rule,
 * and the separate dot-free deep-link route grammar from
 * docs/EXP-MOBILE-WAVE3.md sections A.5.1 and A.5.4.
 *
 * All methods are O(n) in URI length and have zero Android SDK dependencies.
 */
public final class AlienImageUriValidator {
    private AlienImageUriValidator() {}

    public static final int MAX_URI_BYTES = 2048;
    public static final int MAX_ASSET_ID_BYTES = 64;
    public static final int MAX_HOST_BYTES = 253;
    public static final int MAX_HOST_LABEL_BYTES = 63;

    public static final String BUNDLE_SCHEME = "bundle://";
    public static final String HTTPS_SCHEME  = "https://";

    /** Match lowercase ASCII asset id {@code [a-z0-9_]{1,64}} exactly. */
    public static boolean isValidAssetId(String id) {
        if (id == null) return false;
        int n = id.length();
        if (n < 1 || n > MAX_ASSET_ID_BYTES) return false;
        for (int i = 0; i < n; i++) {
            char c = id.charAt(i);
            if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_')) {
                return false;
            }
        }
        return true;
    }

    /**
     * Accept {@code bundle://<asset_id>} where {@code <asset_id>} passes
     * {@link #isValidAssetId}; return the bare id, or null on reject.
     */
    public static String parseBundleUri(String uri) {
        if (uri == null || uri.length() > MAX_URI_BYTES) return null;
        if (!uri.startsWith(BUNDLE_SCHEME)) return null;
        String id = uri.substring(BUNDLE_SCHEME.length());
        return isValidAssetId(id) ? id : null;
    }

    /** Normalize a bundled asset_id or placeholder into its canonical {@code bundle://<id>} cache key. */
    public static String canonicalBundleAssetKey(String assetId) {
        return isValidAssetId(assetId) ? (BUNDLE_SCHEME + assetId) : null;
    }

    /** Lowercase ASCII DNS name (<= 253 bytes, >= 2 labels, final label starts with a letter). */
    public static boolean isValidHttpsHost(String host) {
        if (host == null) return false;
        int n = host.length();
        if (n < 3 || n > MAX_HOST_BYTES) return false;
        int labelStart = 0;
        int labelCount = 0;
        int lastLabelStart = 0;
        for (int i = 0; i <= n; i++) {
            char c = (i == n) ? '.' : host.charAt(i);
            if (c == '.') {
                int lenLabel = i - labelStart;
                if (!isValidHostLabel(host, labelStart, lenLabel)) return false;
                lastLabelStart = labelStart;
                labelCount++;
                labelStart = i + 1;
            } else if (!isLowerAlNum(c) && c != '-') {
                return false;
            }
        }
        if (labelCount < 2) return false;
        char first = host.charAt(lastLabelStart);
        return (first >= 'a' && first <= 'z');
    }

    private static boolean isLowerAlNum(char c) {
        return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9');
    }

    private static boolean isValidHostLabel(String host, int start, int len) {
        if (len < 1 || len > MAX_HOST_LABEL_BYTES) return false;
        char first = host.charAt(start);
        char last  = host.charAt(start + len - 1);
        return isLowerAlNum(first) && isLowerAlNum(last);
    }

    /**
     * Accept the Wave 3 image path grammar: {@code /} or {@code /} followed by
     * slash-separated nonempty ASCII {@code [A-Za-z0-9._-]+} segments,
     * case-sensitive, with no trailing slash except {@code /}. Rejects
     * standalone {@code .} and {@code ..} segments while permitting filename
     * dots such as {@code avatar.png}.
     */
    public static boolean isValidHttpsImagePath(String path) {
        if (path == null || path.isEmpty()) return false;
        int n = path.length();
        if (path.charAt(0) != '/') return false;
        if (n == 1) return true;
        if (path.charAt(n - 1) == '/') return false;
        int segStart = 1;
        for (int i = 1; i <= n; i++) {
            char c = (i == n) ? '/' : path.charAt(i);
            if (c == '/') {
                int segLen = i - segStart;
                if (!isValidImageSegment(path, segStart, segLen)) return false;
                segStart = i + 1;
            } else if (!isValidImagePathByte(c)) {
                return false;
            }
        }
        return true;
    }

    private static boolean isValidImageSegment(String s, int start, int len) {
        if (len < 1) return false;
        if (len == 1 && s.charAt(start) == '.') return false;
        if (len == 2 && s.charAt(start) == '.' && s.charAt(start + 1) == '.') return false;
        return true;
    }

    private static boolean isValidImagePathByte(char c) {
        return (c >= 'A' && c <= 'Z')
            || (c >= 'a' && c <= 'z')
            || (c >= '0' && c <= '9')
            || c == '.' || c == '_' || c == '-';
    }

    /**
     * Parse an {@code https://<host><image_path>} URI (length <= {@link #MAX_URI_BYTES}).
     * Requires an explicit {@code /} path with zero implicit canonicalization.
     * Returns {@code {host, path}} on success or null on reject.
     */
    public static String[] parseHttpsImage(String uri) {
        if (uri == null) return null;
        int n = uri.length();
        if (n < HTTPS_SCHEME.length() + 4 || n > MAX_URI_BYTES) return null;
        if (!uri.startsWith(HTTPS_SCHEME)) return null;
        int rest = HTTPS_SCHEME.length();
        int slash = uri.indexOf('/', rest);
        if (slash < 0) return null;
        String host = uri.substring(rest, slash);
        String path = uri.substring(slash);
        if (host.indexOf('@') >= 0 || host.indexOf(':') >= 0) return null;
        if (!isValidHttpsHost(host)) return null;
        if (path.indexOf('?') >= 0 || path.indexOf('#') >= 0 || path.indexOf('%') >= 0) return null;
        if (!isValidHttpsImagePath(path)) return null;
        return new String[]{host, path};
    }

    /** Validate any Wave 3 image URI (bundle:// or https://), returning its canonical cache key. */
    public static String canonicalImageCacheKey(String uri) {
        if (uri == null) return null;
        String id = parseBundleUri(uri);
        if (id != null) return BUNDLE_SCHEME + id;
        if (parseHttpsImage(uri) != null) return uri;
        return null;
    }

    /**
     * Deep-link route grammar: {@code /} or {@code /} followed by
     * slash-separated nonempty ASCII {@code [A-Za-z0-9_-]+} segments,
     * case-sensitive, no trailing slash except {@code /}. Rejects all dots,
     * query strings, fragments, percent escapes, and empty segments.
     */
    public static boolean isValidDeepLinkRoute(String route) {
        if (route == null || route.isEmpty()) return false;
        int n = route.length();
        if (n > MAX_URI_BYTES) return false;
        if (route.charAt(0) != '/') return false;
        if (n == 1) return true;
        if (route.charAt(n - 1) == '/') return false;
        int segStart = 1;
        for (int i = 1; i <= n; i++) {
            char c = (i == n) ? '/' : route.charAt(i);
            if (c == '/') {
                int segLen = i - segStart;
                if (segLen < 1) return false;
                segStart = i + 1;
            } else if (!isDeepLinkByte(c)) {
                return false;
            }
        }
        return true;
    }

    private static boolean isDeepLinkByte(char c) {
        return (c >= 'A' && c <= 'Z')
            || (c >= 'a' && c <= 'z')
            || (c >= '0' && c <= '9')
            || c == '_' || c == '-';
    }

    /**
     * Parse a verified {@code https://<host><route>} App Link URL into
     * {@code {host, route}} with zero implicit canonicalization (an explicit
     * leading {@code /} route is mandatory). Returns null on reject.
     */
    public static String[] parseDeepLinkUrl(String httpsUrl) {
        if (httpsUrl == null) return null;
        int n = httpsUrl.length();
        if (n < HTTPS_SCHEME.length() + 4 || n > MAX_URI_BYTES) return null;
        if (!httpsUrl.startsWith(HTTPS_SCHEME)) return null;
        int rest = HTTPS_SCHEME.length();
        int slash = httpsUrl.indexOf('/', rest);
        if (slash < 0) return null;
        String host = httpsUrl.substring(rest, slash);
        String route = httpsUrl.substring(slash);
        if (host.indexOf('@') >= 0 || host.indexOf(':') >= 0) return null;
        if (!isValidHttpsHost(host)) return null;
        if (route.indexOf('?') >= 0 || route.indexOf('#') >= 0 || route.indexOf('%') >= 0) return null;
        if (!isValidDeepLinkRoute(route)) return null;
        return new String[]{host, route};
    }

    /**
     * Extract the bare dot-free deep-link {@code <route>} from a verified
     * {@code https://<host><route>} URL, or return null on reject.
     */
    public static String extractDeepLinkRoute(String httpsUrl) {
        String[] parsed = parseDeepLinkUrl(httpsUrl);
        return (parsed != null) ? parsed[1] : null;
    }
}
