package com.alien.touch;

import java.nio.ByteBuffer;
import java.nio.CharBuffer;
import java.nio.charset.CharsetEncoder;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/** Per-instance native registries for AM_PROFILE_UI_V1; flat-JSON / https_url grammars run in am_android_leaf_s. */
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

    /** Common https_url component grammar (fail-closed lowercase DNS authority >= 2 labels; rejects @, :, [, ], IP literals). */
    public static boolean isValidHttpsUrl(String url) {
        if (url == null || url.length() > 2048 || !url.startsWith("https://")) return false;
        byte[] s = url.getBytes(StandardCharsets.UTF_8);
        return AlienJniBridge.leafCall(AlienJniBridge.LEAF_URL, s, s.length, null, null, 0L, 0L, 0L, 0L) == 1;
    }

    /** Strict UTF-8 encoding of s into one fixed AM_NATIVE_EFF_BODY_MAX buffer (bytes [0, position)), or null on
     * a lone surrogate (which the flat-JSON grammar rejects) or overflow (> 8,192 bytes, before any copy). */
    private static ByteBuffer strictUtf8(String s) {
        CharsetEncoder enc = StandardCharsets.UTF_8.newEncoder().onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT);
        ByteBuffer bb = ByteBuffer.allocate(AmProtocol.AM_NATIVE_EFF_BODY_MAX);
        return (enc.encode(CharBuffer.wrap(s), bb, true).isUnderflow() && enc.flush(bb).isUnderflow()) ? bb : null;
    }

    /** Validate a v1 AM_EFF_NATIVE flat-JSON body (rejects lone surrogates, dup/unknown keys, over-cap lengths). */
    public static int validateServiceJson(String serviceId, String body, ServiceArgs out) {
        if (serviceId == null || body == null || out == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        out.title = null; out.text = null; out.url = null;
        int svc = "native.share".equals(serviceId) ? 1
            : "native.clipboard".equals(serviceId) ? 2 : "native.open_url".equals(serviceId) ? 3 : 0;
        /* 8,192-byte body cap: O(1) on UTF-16 length (<= UTF-8 length) before encoding, then exact on bytes. */
        ByteBuffer src = (svc == 0 || body.length() > AmProtocol.AM_NATIVE_EFF_BODY_MAX) ? null : strictUtf8(body);
        if (src == null) return AmProtocol.AM_ERR_DISPATCH_FAILED;
        /* am_and_s_svc_json decodes escapes into dst (never longer than src) and reports [off, len] per field. */
        int n = src.position();
        byte[] dst = new byte[n];
        long[] f = new long[6];
        if (AlienJniBridge.leafCall(AlienJniBridge.LEAF_SVC_JSON, src.array(), n, dst, f, svc, 0L, 0L, 0L) != 0) {
            return AmProtocol.AM_ERR_DISPATCH_FAILED;
        }
        out.title = (f[0] < 0L) ? null : new String(dst, (int) f[0], (int) f[1], StandardCharsets.UTF_8);
        out.text = (f[2] < 0L) ? null : new String(dst, (int) f[2], (int) f[3], StandardCharsets.UTF_8);
        out.url = (f[4] < 0L) ? null : new String(dst, (int) f[4], (int) f[5], StandardCharsets.UTF_8);
        return AmProtocol.AM_OK;
    }
}
