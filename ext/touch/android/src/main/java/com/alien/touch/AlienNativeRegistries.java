package com.alien.touch;

import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/** Per-instance native registries and flat-JSON / https_url validators for AM_PROFILE_UI_V1. */
public final class AlienNativeRegistries {
    private AlienNativeRegistries() {}

    public interface NativeEventEmitter { void emit(int eventCode, long arg1U, int arg2, String payload); }

    public interface NativeViewFactory<V> {
        V create(String kind, String initialConfig, NativeEventEmitter emitter);
        void updateConfig(V view, String config);
        void destroy(V view);
    }

    public static final class ViewRegistry<V> {
        private final Map<String, NativeViewFactory<V>> factories = new HashMap<String, NativeViewFactory<V>>();

        public void register(String kind, NativeViewFactory<V> factory) {
            if (kind == null || kind.isEmpty() || factory == null) {
                throw new IllegalArgumentException("Invalid native view registration");
            }
            factories.put(kind, factory);
        }

        public NativeViewFactory<V> get(String kind) { return (kind != null) ? factories.get(kind) : null; }
    }

    public interface EffectCompletion { void complete(int status, String detail); }

    public interface NativeEffectHandler {
        void handle(long effectId, String serviceId, String body, EffectCompletion done);
    }

    public static final class EffectRegistry {
        private final Map<String, NativeEffectHandler> handlers = new HashMap<String, NativeEffectHandler>();

        public void register(String serviceId, NativeEffectHandler handler) {
            if (serviceId == null || serviceId.isEmpty() || handler == null) {
                throw new IllegalArgumentException("Invalid native effect registration");
            }
            handlers.put(serviceId, handler);
        }

        public void dispatch(long effectId, String serviceId, String body, EffectCompletion done) {
            NativeEffectHandler h = (serviceId != null) ? handlers.get(serviceId) : null;
            if (h == null) { done.complete(AmProtocol.AM_ERR_POLICY_DENIED, "unregistered service"); return; }
            h.handle(effectId, serviceId, (body != null) ? body : "", done);
        }
    }

    public static final class ServiceArgs { public String title, text, url; }

    private static int hexVal(int c) {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return 10 + (c - 'a');
        if (c >= 'A' && c <= 'F') return 10 + (c - 'A');
        return -1;
    }

    private static boolean isUrlRestChar(int c) {
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) return true;
        switch (c) {
            case '-': case '.': case '_': case '~': case '!': case '$': case '&': case '\'':
            case '(': case ')': case '*': case '+': case ',': case ';': case '=':
            case ':': case '@': case '/': case '?': case '#': return true;
            default: return false;
        }
    }

    /** Common https_url component grammar (fail-closed lowercase DNS authority >= 2 labels; rejects @, :, [, ], IP literals). */
    public static boolean isValidHttpsUrl(String url) {
        if (url == null || !url.startsWith("https://")) return false;
        byte[] s = url.getBytes(StandardCharsets.UTF_8);
        int len = s.length;
        if (len < 11 || len > 2048) return false;
        int split = len;
        for (int i = 0; i < len; i++) {
            int c = s[i] & 0xFF;
            if (c <= 0x20 || c == 0x7F || c == '\\') return false;
            if (split == len && i >= 8 && (c == '/' || c == '?' || c == '#')) split = i;
        }
        int authLen = split - 8;
        if (authLen <= 0 || authLen > 253) return false;
        int labels = 0, lblLen = 0, lastFirst = 0, prev = 0;
        for (int i = 8; i < split; i++) {
            int c = s[i] & 0xFF;
            if (c == '.') {
                if (lblLen == 0 || lblLen > 63 || prev == '-') return false;
                labels++; lblLen = 0; continue;
            }
            if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-')) return false;
            if (lblLen == 0) { if (c == '-') return false; lastFirst = c; }
            if (++lblLen > 63) return false;
            prev = c;
        }
        if (lblLen == 0 || prev == '-' || labels + 1 < 2 || lastFirst < 'a' || lastFirst > 'z') return false;
        for (int i = split; i < len; i++) {
            int c = s[i] & 0xFF;
            if (c == '%') {
                if (i + 2 >= len || hexVal(s[i + 1] & 0xFF) < 0 || hexVal(s[i + 2] & 0xFF) < 0) return false;
                i += 2;
            } else if (!isUrlRestChar(c)) {
                return false;
            }
        }
        return true;
    }

    private static int skipWs(String s, int i) {
        for (int n = s.length(); i < n; i++) {
            char c = s.charAt(i);
            if (c != ' ' && c != '\t' && c != '\n' && c != '\r') break;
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
            if (c == '"') { posRef[0] = i; return sb.toString(); }
            if (c < 0x20 || Character.isLowSurrogate(c)) return null;
            if (Character.isHighSurrogate(c)) {
                if (i >= n || !Character.isLowSurrogate(s.charAt(i))) return null;
                sb.append(c).append(s.charAt(i++));
                continue;
            }
            if (c != '\\') { sb.append(c); continue; }
            if (i >= n) return null;
            char e = s.charAt(i++);
            switch (e) {
                case '"': case '\\': case '/': sb.append(e); break;
                case 'b': sb.append('\b'); break;
                case 'f': sb.append('\f'); break;
                case 'n': sb.append('\n'); break;
                case 'r': sb.append('\r'); break;
                case 't': sb.append('\t'); break;
                case 'u': {
                    int u1 = parseHex4(s, i);
                    if (u1 <= 0 || (u1 >= 0xDC00 && u1 <= 0xDFFF)) return null;
                    i += 4;
                    if (u1 >= 0xD800 && u1 <= 0xDBFF) {
                        if (i + 6 > n || s.charAt(i) != '\\' || s.charAt(i + 1) != 'u') return null;
                        int u2 = parseHex4(s, i + 2);
                        if (u2 < 0xDC00 || u2 > 0xDFFF) return null;
                        i += 6;
                        sb.append((char) u1).append((char) u2);
                    } else {
                        sb.append((char) u1);
                    }
                    break;
                }
                default: return null;
            }
        }
        return null;
    }

    /** Validate a v1 AM_EFF_NATIVE flat-JSON body (rejects lone surrogates, dup/unknown keys, over-cap lengths). */
    public static int validateServiceJson(String serviceId, String body, ServiceArgs out) {
        if (serviceId == null || body == null || out == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        out.title = null; out.text = null; out.url = null;
        int svc = "native.share".equals(serviceId) ? 1
            : "native.clipboard".equals(serviceId) ? 2 : "native.open_url".equals(serviceId) ? 3 : 0;
        if (svc == 0) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        int n = body.length(), i = skipWs(body, 0);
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
                seen |= 1; out.title = val;
            } else if ((svc == 1 || svc == 2) && "text".equals(key)) {
                if ((seen & 2) != 0 || vBytes > ((svc == 1) ? 1024 : 7800) || (svc == 2 && vBytes == 0)) {
                    return AmProtocol.AM_ERR_DISPATCH_FAILED;
                }
                seen |= 2; out.text = val;
            } else if ((svc == 1 || svc == 3) && "url".equals(key)) {
                if ((seen & 4) != 0 || !isValidHttpsUrl(val)) return AmProtocol.AM_ERR_DISPATCH_FAILED;
                seen |= 4; out.url = val;
            } else {
                return AmProtocol.AM_ERR_DISPATCH_FAILED;
            }
            i = skipWs(body, posRef[0]);
            if (i >= n) return AmProtocol.AM_ERR_DISPATCH_FAILED;
            char sep = body.charAt(i);
            if (sep == ',') { posRef[0] = skipWs(body, i + 1); continue; }
            if (sep == '}' && skipWs(body, i + 1) == n) break;
            return AmProtocol.AM_ERR_DISPATCH_FAILED;
        }
        boolean ok = (svc == 1) ? (out.text != null || out.url != null) : (svc == 2 ? out.text != null : out.url != null);
        return ok ? AmProtocol.AM_OK : AmProtocol.AM_ERR_DISPATCH_FAILED;
    }
}
