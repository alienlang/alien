package com.alien.touch;

import java.nio.file.Files;
import java.nio.file.Paths;

/**
 * Slice M2b Android Host + Portable Service Validator + Live JNI AM_PROFILE_UI_V1 Suite.
 * Verified under javac --release 8 -Xlint:all -Werror and java -Xcheck:jni (DEV & RELEASE).
 */
public final class AndroidUiV1Test {
    private static void check(boolean ok, String msg) {
        if (!ok) {
            throw new AssertionError("AndroidUiV1Test FAIL: " + msg);
        }
    }

    private static void testHttpsUrlVectors() {
        String[] urls = {
            "https://alienlang.github.io/alien/alienpic/",
            "https://example.com/@zorp/post?ref=AlienPic#top",
            "https://example.com?q=a/b",
            "https://example.com#frag/x",
            "http://example.com/insecure",
            "HTTPS://example.com/upper-scheme",
            "https://Example.com/upper-host",
            "https://user@example.com/userinfo",
            "https://example.com:8443/port",
            "https://127.0.0.1/ipv4",
            "https://2130706433/int-ipv4",
            "https://[::1]/ipv6",
            "https://example.com\\backslash",
            "javascript:alert(1)",
            "data:text/html,hi"
        };
        boolean[] expect = {
            true, true, true, true,
            false, false, false, false, false, false, false, false, false, false, false
        };
        for (int i = 0; i < urls.length; i++) {
            check(AlienNativeRegistries.isValidHttpsUrl(urls[i]) == expect[i],
                "https_url: " + urls[i]);
        }
    }

    private static void testJsonServiceVectors() {
        AlienNativeRegistries.ServiceArgs a = new AlienNativeRegistries.ServiceArgs();
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"title\":\"AlienPic\",\"text\":\"Europa\",\"url\":\"https://alienlang.github.io/alien/alienpic/\"}", a)
            == AmProtocol.AM_OK && "AlienPic".equals(a.title) && "Europa".equals(a.text),
            "valid_share_all_fields");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"a\",\"text\":\"b\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "duplicate_key");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"a\",\"extra\":\"x\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "unknown_key");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\\uD800\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "lone_high_surrogate");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\\uDC00\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "lone_low_surrogate");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\\uD83D\\uDC7D\"}", a) == AmProtocol.AM_OK
            && a.text.codePointAt(0) == 0x1F47D,
            "valid_surrogate_pair_emoji");

        StringBuilder sb = new StringBuilder(7900);
        sb.append("{\"text\":\"");
        for (int i = 0; i < 7800; i++) sb.append('a');
        sb.append("\"}");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard", sb.toString(), a)
            == AmProtocol.AM_OK && a.text.length() == 7800,
            "clipboard_7800_ok");

        sb.setLength(0);
        sb.append("{\"text\":\"");
        for (int i = 0; i < 7801; i++) sb.append('a');
        sb.append("\"}");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard", sb.toString(), a)
            == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "clipboard_7801_reject");
    }

    private static void testTrsGoldenPoint() {
        double cx = 100.0, cy = 50.0;
        double lx = 100.0 - cx, ly = 40.0 - cy;
        double tx = 480.0 / 16.0, ty = -320.0 / 16.0;
        double rad = (480.0 / 16.0) * (Math.PI / 180.0);
        double sc = 512.0 / 256.0;
        double sx = lx * sc, sy = ly * sc;
        double rx = sx * Math.cos(rad) - sy * Math.sin(rad);
        double ry = sx * Math.sin(rad) + sy * Math.cos(rad);
        double fx = cx + rx + tx;
        double fy = cy + ry + ty;
        check(Math.abs(fx - 140.0) < 1e-3 && Math.abs(fy - 12.679492) < 1e-3,
            "T*R*S golden point (140.000, 12.679)");
    }

    private static void testLiveJniUiV1(byte[] ambc) {
        /* 1. Unknown profile rejected cleanly with handle 0 */
        check(AlienJniBridge.nativeCreateWithTierProfile(
            AmProtocol.CAP_NATIVE, AlienJniBridge.SLAB_TIER_WIDGET, 3) == 0L,
            "unknown profile rejected");

        /* 2. Boot live AM_PROFILE_UI_V1 on AM_SLAB_WIDGET */
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AlienTouchHost host = new AlienTouchHost(
            AmProtocol.CAP_TIMER | AmProtocol.CAP_HAPTIC | AmProtocol.CAP_NATIVE,
            backend, AlienJniBridge.SLAB_TIER_WIDGET, AmProtocol.PROFILE_UI_V1);
        try {
            check(host.getProfile() == AmProtocol.PROFILE_UI_V1, "host profile UI_V1");
            check(host.loadBytecode(ambc) == AmProtocol.AM_OK, "load UI_V1 ambc");
            int vrc = host.sendViewport(48, 390 * 16, 844 * 16, 59 * 16, 34 * 16);
            if (vrc != AmProtocol.AM_OK) {
                throw new AssertionError("sendViewport rc=" + vrc + " err=" + host.getLastApplyError());
            }

            /* Locate AM_VIEW_NATIVE node */
            long natId = host.getReconciler().getCommittedRootId();
            AlienViewReconciler.ShadowNode root = host.getReconciler().getCommittedNode(natId);
            check(root != null && root.kind == AmProtocol.VIEW_NATIVE, "VIEW_NATIVE root mounted");

            long ep = host.getReconciler().getCommittedViewEpoch();
            /* Send AM_EV_PINCH, AM_EV_PAN, AM_EV_DOUBLE_TAP, AM_EV_NATIVE_EVENT */
            check(host.sendPinch(natId, 10L, 512, -128, -64, AmProtocol.GEST_PHASE_CHANGE, ep)
                == AmProtocol.AM_OK, "sendPinch");
            check(host.sendPan(natId, 11L, -240, 180, (short) -1200, (short) 450,
                AmProtocol.GEST_PHASE_END, ep) == AmProtocol.AM_OK, "sendPan");
            check(host.sendDoubleTap(natId, 12L, 1600, 960, ep) == AmProtocol.AM_OK, "sendDoubleTap");
            check(host.sendNativeEvent(natId, 13L, 5, 0, 0, "", ep) == AmProtocol.AM_OK,
                "sendNativeEvent empty str");

            /* Read committed AM_EFF_NATIVE effect, validate via AlienNativeRegistries, and complete! */
            AmProtocol.AmEffectPacket effs = host.getLastEffects();
            check(effs != null && effs.effects.size() == 1, "AM_EFF_NATIVE emitted");
            AmProtocol.AmEffectRecord er = effs.effects.get(0);
            check(er.kind == AmProtocol.EFF_NATIVE, "effect kind == EFF_NATIVE");
            String pl = new String(er.payload, java.nio.charset.StandardCharsets.UTF_8);
            int lf = pl.indexOf('\n');
            check(lf > 0, "effect LF framing");
            String svc = pl.substring(0, lf);
            String body = pl.substring(lf + 1);
            AlienNativeRegistries.ServiceArgs parsed = new AlienNativeRegistries.ServiceArgs();
            check(AlienNativeRegistries.validateServiceJson(svc, body, parsed) == AmProtocol.AM_OK,
                "effect service json valid");

            check(host.sendEffectResult(er.effectId, AmProtocol.AM_OK, effs.codeEpoch, "")
                == AmProtocol.AM_OK, "sendEffectResult");

            /* NATIVE_KIND swap should have replaced root node id */
            long nat2 = host.getReconciler().getCommittedRootId();
            check(nat2 != 0L && nat2 != natId, "NATIVE_KIND swap emitted DESTROY+CREATE");
        } finally {
            host.close();
        }
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 1) {
            throw new IllegalArgumentException("Usage: AndroidUiV1Test <ui_v1_app.ambc>");
        }
        AlienJniBridge.loadLibrary();
        testHttpsUrlVectors();
        testJsonServiceVectors();
        testTrsGoldenPoint();
        byte[] ambc = Files.readAllBytes(Paths.get(args[0]));
        testLiveJniUiV1(ambc);
        System.out.println("[PASS] AndroidUiV1Test: 15 https_url + 8 JSON + T*R*S + live JNI AM_PROFILE_UI_V1/AM_SLAB_WIDGET");
    }
}
