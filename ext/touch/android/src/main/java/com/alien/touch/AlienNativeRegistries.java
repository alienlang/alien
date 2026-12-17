package com.alien.touch;

import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/**
 * Per-instance native escape-hatch registries and portable flat-JSON / https_url
 * service validators for AM_PROFILE_UI_V1 (ALIEN-UI-DESIGN §2.2.E.4 & §5.2).
 * Zero Android SDK or Jetpack Compose dependency (compiles on desktop JDK 8+).
 */
public final class AlienNativeRegistries {
    private AlienNativeRegistries() {}

    /** Event callback exposed to mounted AM_VIEW_NATIVE widgets. */
    public interface NativeEventEmitter {
        void emit(int eventCode, long arg1U, int arg2, String payload);
    }

    /** Factory registered per kind for AM_VIEW_NATIVE widgets. */
    public interface NativeViewFactory<V> {
        V create(String kind, String initialConfig, NativeEventEmitter emitter);
        void updateConfig(V view, String config);
        void destroy(V view);
    }

    /** Per-instance default-deny AM_VIEW_NATIVE factory registry. */
    public static final class ViewRegistry<V> {
        private final Map<String, NativeViewFactory<V>> factories =
            new HashMap<String, NativeViewFactory<V>>();

        public void register(String kind, NativeViewFactory<V> factory) {
            if (kind == null || kind.length() == 0 || factory == null) {
                throw new IllegalArgumentException("Invalid native view registration");
            }
            factories.put(kind, factory);
        }

        public NativeViewFactory<V> get(String kind) {
            return (kind != null) ? factories.get(kind) : null;
        }
    }

    /** Completion callback for asynchronous AM_EFF_NATIVE service handlers. */
    public interface EffectCompletion {
        void complete(int status, String detail);
    }

    /** Per-service handler registered for AM_EFF_NATIVE. */
    public interface NativeEffectHandler {
        void handle(long effectId, String serviceId, String body, EffectCompletion done);
    }

    /** Per-instance default-deny AM_EFF_NATIVE handler registry. */
    public static final class EffectRegistry {
        private final Map<String, NativeEffectHandler> handlers =
            new HashMap<String, NativeEffectHandler>();

        public void register(String serviceId, NativeEffectHandler handler) {
            if (serviceId == null || serviceId.length() == 0 || handler == null) {
                throw new IllegalArgumentException("Invalid native effect registration");
            }
            handlers.put(serviceId, handler);
        }

        public void dispatch(long effectId, String serviceId, String body, EffectCompletion done) {
            NativeEffectHandler h = (serviceId != null) ? handlers.get(serviceId) : null;
            if (h == null) {
                done.complete(AmProtocol.AM_ERR_POLICY_DENIED, "unregistered service");
                return;
            }
            h.handle(effectId, serviceId, (body != null) ? body : "", done);
        }
    }

    /** Parsed validated arguments for native.share / native.clipboard / native.open_url. */
    public static final class ServiceArgs {
        public String title;
        public String text;
        public String url;
    }

    private static int hexVal(int c) {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return 10 + (c - 'a');
        if (c >= 'A' && c <= 'F') return 10 + (c - 'A');
        return -1;
    }

    private static boolean isUrlRestChar(int c) {
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) return true;
        switch (c) {
            case '-': case '.': case '_': case '~':
            case '!': case '$': case '&': case '\'': case '(': case ')':
            case '*': case '+': case ',': case ';': case '=':
            case ':': case '@': case '/': case '?': case '#':
                return true;
            default:
                return false;
        }
    }

    /** Common https_url component grammar (ALIEN-UI-DESIGN §2.2.E.4). */
    public static boolean isValidHttpsUrl(String url) {
        if (url == null) return false;
        byte[] s = url.getBytes(StandardCharsets.UTF_8);
        int len = s.length;
        if (len < 11 || len > 2048) return false;
        if (!url.startsWith("https://")) return false;
        for (int i = 0; i < len; i++) {
            int c = s[i] & 0xFF;
            if (c <= 0x20 || c == 0x7F || c == '\\') return false;
        }
        int split = len;
        for (int i = 8; i < len; i++) {
            int c = s[i] & 0xFF;
            if (c == '/' || c == '?' || c == '#') {
                split = i;
                break;
            }
        }
        int authLen = split - 8;
        if (authLen <= 0 || authLen > 253) return false;
        int labels = 0, lblLen = 0, lastFirst = 0, prev = 0;
        for (int i = 8; i < split; i++) {
            int c = s[i] & 0xFF;
            if (c == '@' || c == ':' || c == '[' || c == ']') return false;
            if (c == '.') {
                if (lblLen == 0 || lblLen > 63 || prev == '-') return false;
                labels++;
                lblLen = 0;
                continue;
            }
            boolean ok = (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-';
            if (!ok) return false;
            if (lblLen == 0) {
                if (c == '-') return false;
                lastFirst = c;
            }
            lblLen++;
            if (lblLen > 63) return false;
            prev = c;
        }
        if (lblLen == 0 || prev == '-') return false;
        labels++;
        if (labels < 2 || lastFirst < 'a' || lastFirst > 'z') return false;

        for (int i = split; i < len; i++) {
            int c = s[i] & 0xFF;
            if (c == '%') {
                if (i + 2 >= len) return false;
                if (hexVal(s[i + 1] & 0xFF) < 0 || hexVal(s[i + 2] & 0xFF) < 0) return false;
                i += 2;
            } else if (!isUrlRestChar(c)) {
                return false;
            }
        }
        return true;
    }

    private static int skipWs(String s, int i) {
        int n = s.length();
        while (i < n) {
            char c = s.charAt(i);
            if (c == ' ' || c == '\t' || c == '\n' || c == '\r') i++;
            else break;
        }
        return i;
    }

    private static int parseHex4(String s, int i) {
        if (i + 4 > s.length()) return -1;
        int v = 0;
        for (int k = 0; k < 4; k++) {
            int h = hexVal(s.charAt(i + k));
            if (h < 0) return -1;
            v = (v << 4) | h;
        }
        return v;
    }

    private static String decodeJsonString(String s, int[] posRef) {
        int i = posRef[0], n = s.length();
        if (i >= n || s.charAt(i) != '"') return null;
        i++;
        StringBuilder sb = new StringBuilder();
        while (i < n) {
            char c = s.charAt(i++);
            if (c == '"') {
                posRef[0] = i;
                return sb.toString();
            }
            if (c < 0x20) return null;
            if (c >= 0xD800 && c <= 0xDBFF) {
                if (i >= n) return null;
                char c2 = s.charAt(i);
                if (c2 < 0xDC00 || c2 > 0xDFFF) return null;
                i++;
                sb.append(c);
                sb.append(c2);
                continue;
            }
            if (c >= 0xDC00 && c <= 0xDFFF) return null;
            if (c != '\\') {
                sb.append(c);
                continue;
            }
            if (i >= n) return null;
            char e = s.charAt(i++);
            switch (e) {
                case '"':  sb.append('"');  break;
                case '\\': sb.append('\\'); break;
                case '/':  sb.append('/');  break;
                case 'b':  sb.append('\b'); break;
                case 'f':  sb.append('\f'); break;
                case 'n':  sb.append('\n'); break;
                case 'r':  sb.append('\r'); break;
                case 't':  sb.append('\t'); break;
                case 'u': {
                    int u1 = parseHex4(s, i);
                    if (u1 < 0 || (u1 >= 0xDC00 && u1 <= 0xDFFF)) return null;
                    i += 4;
                    if (u1 >= 0xD800 && u1 <= 0xDBFF) {
                        if (i + 6 > n || s.charAt(i) != '\\' || s.charAt(i + 1) != 'u') return null;
                        int u2 = parseHex4(s, i + 2);
                        if (u2 < 0xDC00 || u2 > 0xDFFF) return null;
                        i += 6;
                        sb.append((char) u1);
                        sb.append((char) u2);
                    } else {
                        if (u1 == 0) return null;
                        sb.append((char) u1);
                    }
                    break;
                }
                default:
                    return null;
            }
        }
        return null;
    }

    /**
     * Validate a standard v1 AM_EFF_NATIVE flat-JSON body rejecting lone UTF-16
     * surrogates, duplicate keys, unknown keys, and over-cap byte lengths.
     * Returns AM_OK or AM_ERR_DISPATCH_FAILED (-26).
     */
    public static int validateServiceJson(String serviceId, String body, ServiceArgs out) {
        if (serviceId == null || body == null || out == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        out.title = null;
        out.text = null;
        out.url = null;
        int svc;
        if ("native.share".equals(serviceId)) svc = 1;
        else if ("native.clipboard".equals(serviceId)) svc = 2;
        else if ("native.open_url".equals(serviceId)) svc = 3;
        else return AmProtocol.AM_ERR_DISPATCH_FAILED;

        int i = skipWs(body, 0);
        int n = body.length();
        if (i >= n || body.charAt(i) != '{') return AmProtocol.AM_ERR_DISPATCH_FAILED;
        i = skipWs(body, i + 1);
        if (i < n && body.charAt(i) == '}') return AmProtocol.AM_ERR_DISPATCH_FAILED;

        int seen = 0;
        int[] posRef = new int[] { i };
        for (;;) {
            String key = decodeJsonString(body, posRef);
            if (key == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
            i = skipWs(body, posRef[0]);
            if (i >= n || body.charAt(i) != ':') return AmProtocol.AM_ERR_DISPATCH_FAILED;
            posRef[0] = skipWs(body, i + 1);
            String val = decodeJsonString(body, posRef);
            if (val == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
            int vBytes = val.getBytes(StandardCharsets.UTF_8).length;

            if (svc == 1 && "title".equals(key)) {
                if ((seen & 1) != 0 || vBytes > 120) return AmProtocol.AM_ERR_DISPATCH_FAILED;
                seen |= 1;
                out.title = val;
            } else if ((svc == 1 || svc == 2) && "text".equals(key)) {
                int cap = (svc == 1) ? 1024 : 7800;
                if ((seen & 2) != 0 || vBytes > cap || (svc == 2 && vBytes == 0)) {
                    return AmProtocol.AM_ERR_DISPATCH_FAILED;
                }
                seen |= 2;
                out.text = val;
            } else if ((svc == 1 || svc == 3) && "url".equals(key)) {
                if ((seen & 4) != 0 || !isValidHttpsUrl(val)) return AmProtocol.AM_ERR_DISPATCH_FAILED;
                seen |= 4;
                out.url = val;
            } else {
                return AmProtocol.AM_ERR_DISPATCH_FAILED;
            }

            i = skipWs(body, posRef[0]);
            if (i >= n) return AmProtocol.AM_ERR_DISPATCH_FAILED;
            char sep = body.charAt(i);
            if (sep == ',') {
                posRef[0] = skipWs(body, i + 1);
                continue;
            }
            if (sep == '}') {
                i = skipWs(body, i + 1);
                if (i != n) return AmProtocol.AM_ERR_DISPATCH_FAILED;
                break;
            }
            return AmProtocol.AM_ERR_DISPATCH_FAILED;
        }
        if (svc == 1 && out.text == null && out.url == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        if (svc == 2 && out.text == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        if (svc == 3 && out.url == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        return AmProtocol.AM_OK;
    }
}
