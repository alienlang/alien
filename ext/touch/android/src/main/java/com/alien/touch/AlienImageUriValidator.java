package com.alien.touch;

/** Pure Wave 3 URI, asset-ID, and deep-link route grammar validator (O(n), zero Android SDK deps). */
public final class AlienImageUriValidator {
    private AlienImageUriValidator() {}

    public static final int MAX_URI_BYTES        = 2048;
    public static final int MAX_ASSET_ID_BYTES   = 64;
    public static final int MAX_HOST_BYTES       = 253;
    public static final int MAX_HOST_LABEL_BYTES = 63;

    public static final String BUNDLE_SCHEME = "bundle://";
    public static final String HTTPS_SCHEME  = "https://";

    private static boolean isLowerAlNum(char c) { return (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9'); }
    private static boolean isAsciiAlNum(char c) { return (c >= 'A' && c <= 'Z') || isLowerAlNum(c); }

    /** Match lowercase ASCII asset id [a-z0-9_]{1,64} exactly. */
    public static boolean isValidAssetId(String id) {
        if (id == null) return false;
        int n = id.length();
        if (n < 1 || n > MAX_ASSET_ID_BYTES) return false;
        for (int i = 0; i < n; i++) {
            char c = id.charAt(i);
            if (!isLowerAlNum(c) && c != '_') return false;
        }
        return true;
    }

    public static String parseBundleUri(String uri) {
        if (uri == null || uri.length() > MAX_URI_BYTES || !uri.startsWith(BUNDLE_SCHEME)) return null;
        String id = uri.substring(BUNDLE_SCHEME.length());
        return isValidAssetId(id) ? id : null;
    }

    public static String canonicalBundleAssetKey(String assetId) {
        return isValidAssetId(assetId) ? (BUNDLE_SCHEME + assetId) : null;
    }

    /** Lowercase ASCII DNS name (<= 253 bytes, >= 2 labels, final label starts with a letter). */
    public static boolean isValidHttpsHost(String host) {
        if (host == null) return false;
        int n = host.length();
        if (n < 3 || n > MAX_HOST_BYTES) return false;
        int labelStart = 0, labelCount = 0, lastLabelStart = 0;
        for (int i = 0; i <= n; i++) {
            char c = (i == n) ? '.' : host.charAt(i);
            if (c == '.') {
                int len = i - labelStart;
                if (len < 1 || len > MAX_HOST_LABEL_BYTES
                        || !isLowerAlNum(host.charAt(labelStart)) || !isLowerAlNum(host.charAt(i - 1))) {
                    return false;
                }
                lastLabelStart = labelStart;
                labelCount++;
                labelStart = i + 1;
            } else if (!isLowerAlNum(c) && c != '-') {
                return false;
            }
        }
        char first = host.charAt(lastLabelStart);
        return labelCount >= 2 && first >= 'a' && first <= 'z';
    }

    private static boolean isValidPath(String path, boolean allowDots) {
        if (path == null || path.isEmpty() || path.charAt(0) != '/') return false;
        int n = path.length();
        if (n == 1) return true;
        if (path.charAt(n - 1) == '/') return false;
        int segStart = 1;
        for (int i = 1; i <= n; i++) {
            char c = (i == n) ? '/' : path.charAt(i);
            if (c == '/') {
                int segLen = i - segStart;
                if (segLen < 1) return false;
                if (allowDots && ((segLen == 1 && path.charAt(segStart) == '.')
                        || (segLen == 2 && path.charAt(segStart) == '.' && path.charAt(segStart + 1) == '.'))) {
                    return false;
                }
                segStart = i + 1;
            } else if (!isAsciiAlNum(c) && c != '_' && c != '-' && !(allowDots && c == '.')) {
                return false;
            }
        }
        return true;
    }

    public static boolean isValidHttpsImagePath(String path) { return isValidPath(path, true); }

    /* Strict Wave 3 deep-link route grammar: "/" or "/seg(/seg)*" over [A-Za-z0-9_-], <= MAX_URI_BYTES. */
    public static boolean isValidDeepLinkRoute(String route) {
        return route != null && route.length() <= MAX_URI_BYTES && isValidPath(route, false);
    }

    private static String[] parseHttpsHostPath(String uri, boolean allowDots) {
        if (uri == null) return null;
        int n = uri.length();
        if (n < HTTPS_SCHEME.length() + 4 || n > MAX_URI_BYTES || !uri.startsWith(HTTPS_SCHEME)) return null;
        int slash = uri.indexOf('/', HTTPS_SCHEME.length());
        if (slash < 0) return null;
        String host = uri.substring(HTTPS_SCHEME.length(), slash), path = uri.substring(slash);
        if (host.indexOf('@') >= 0 || host.indexOf(':') >= 0 || !isValidHttpsHost(host)) return null;
        if (path.indexOf('?') >= 0 || path.indexOf('#') >= 0 || path.indexOf('%') >= 0 || !isValidPath(path, allowDots)) {
            return null;
        }
        return new String[]{host, path};
    }

    public static String[] parseHttpsImage(String uri)      { return parseHttpsHostPath(uri, true); }
    public static String[] parseDeepLinkUrl(String httpsUrl){ return parseHttpsHostPath(httpsUrl, false); }

    public static String canonicalImageCacheKey(String uri) {
        if (uri == null) return null;
        String id = parseBundleUri(uri);
        if (id != null) return BUNDLE_SCHEME + id;
        return (parseHttpsImage(uri) != null) ? uri : null;
    }

    public static String extractDeepLinkRoute(String httpsUrl) {
        String[] parsed = parseDeepLinkUrl(httpsUrl);
        return (parsed != null) ? parsed[1] : null;
    }
}
