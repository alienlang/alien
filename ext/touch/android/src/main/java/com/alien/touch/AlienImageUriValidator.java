package com.alien.touch;

/** Wave 3 URI, asset-ID, and deep-link route grammar validator (O(n), zero Android SDK deps); the byte grammar
 * runs in the Typed Alien-S leaf am_and_s_uri, which binds libalien_touch_jni lazily on first call. */
public final class AlienImageUriValidator {
    private AlienImageUriValidator() {}

    public static final int MAX_URI_BYTES        = 2048;
    public static final int MAX_ASSET_ID_BYTES   = 64;
    public static final int MAX_HOST_BYTES       = 253;
    public static final int MAX_HOST_LABEL_BYTES = 63;

    public static final String BUNDLE_SCHEME = "bundle://";
    public static final String HTTPS_SCHEME  = "https://";

    /* Every grammar is ASCII-only. nativeLeafUri reads the String's UTF-16 units in 256-unit GetStringRegion chunks
     * (0 Java heap bytes) and maps each non-ASCII unit, including each half of a surrogate pair, to one rejected
     * byte, so byte index == char index. Modes are documented on am_and_s_uri; capped modes reject > 2,048 units in
     * O(1) and uncapped mode 3 streams. The path modes 3 / 4 first apply the O(1) shape gate (non-empty, leading
     * '/', no trailing '/' unless exactly "/"). */
    private static long uri(String s, int mode) {
        if (s == null) return 0L;
        int n = s.length();
        if ((mode == 3 || mode == 4) && (n == 0 || s.charAt(0) != '/' || (n > 1 && s.charAt(n - 1) == '/'))) return 0L;
        return AlienJniBridge.leafUri(s, mode);
    }

    /** Match lowercase ASCII asset id [a-z0-9_]{1,64} exactly. */
    public static boolean isValidAssetId(String id) { return uri(id, 0) == 1L; }

    public static String parseBundleUri(String uri) {
        return (uri(uri, 1) == 1L) ? uri.substring(BUNDLE_SCHEME.length()) : null;
    }

    public static String canonicalBundleAssetKey(String assetId) {
        return isValidAssetId(assetId) ? (BUNDLE_SCHEME + assetId) : null;
    }

    /** Lowercase ASCII DNS name (<= 253 bytes, >= 2 labels, final label starts with a letter). */
    public static boolean isValidHttpsHost(String host) { return uri(host, 2) == 1L; }

    public static boolean isValidHttpsImagePath(String path) { return uri(path, 3) == 1L; }

    /* Strict Wave 3 deep-link route grammar: "/" or "/seg(/seg)*" over [A-Za-z0-9_-], <= MAX_URI_BYTES. */
    public static boolean isValidDeepLinkRoute(String route) { return uri(route, 4) == 1L; }

    private static String[] parseHttpsHostPath(String uri, boolean allowDots) {
        int slash = (int) uri(uri, allowDots ? 5 : 6);
        return (slash <= 0) ? null : new String[]{uri.substring(HTTPS_SCHEME.length(), slash), uri.substring(slash)};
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
