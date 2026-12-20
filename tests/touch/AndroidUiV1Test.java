package com.alien.touch;

import com.alien.touch.AndroidPulseFeedSmoke.AmbpBuilder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;

/**
 * Slice M2b Android Host + Portable Service Validator + Live JNI AM_PROFILE_UI_V1 Suite.
 * Verified under javac -Xlint:all -Werror and java -Xcheck:jni (DEV & RELEASE).
 */
public final class AndroidUiV1Test {
    private static void check(boolean ok, String msg) {
        if (!ok) throw new AssertionError("AndroidUiV1Test FAIL: " + msg);
    }

    private static void expectReject(AlienViewReconciler rec, byte[] patch, String label) {
        AndroidPulseFeedSmoke.expectPatchReject(rec, null, patch, 16, label);
    }

    private static void apply(AlienViewReconciler rec, HeadlessAndroidBackend b, byte[] p) {
        rec.applyValidated(rec.validatePatch(p, p.length, 16), b);
    }

    private static void testHttpsUrlVectors() {
        String[] urls = {
            "https://alienlang.github.io/alien/alienpic/", "https://example.com/@zorp/post?ref=AlienPic#top",
            "https://example.com?q=a/b", "https://example.com#frag/x",
            "http://example.com/insecure", "HTTPS://example.com/upper-scheme", "https://Example.com/upper-host",
            "https://user@example.com/userinfo", "https://example.com:8443/port", "https://127.0.0.1/ipv4",
            "https://2130706433/int-ipv4", "https://[::1]/ipv6", "https://example.com\\backslash",
            "javascript:alert(1)", "data:text/html,hi"
        };
        for (int i = 0; i < urls.length; i++) {
            check(AlienNativeRegistries.isValidHttpsUrl(urls[i]) == (i < 4), "https_url: " + urls[i]);
        }
    }

    private static void testJsonServiceVectors() {
        AlienNativeRegistries.ServiceArgs a = new AlienNativeRegistries.ServiceArgs();
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"title\":\"AlienPic\",\"text\":\"Europa\",\"url\":\"https://alienlang.github.io/alien/alienpic/\"}", a) == AmProtocol.AM_OK
            && "AlienPic".equals(a.title) && "Europa".equals(a.text), "valid_share_all_fields");
        check(AlienNativeRegistries.validateServiceJson("native.share", "{\"text\":\"\\uD83D\\uDC7D\"}", a) == AmProtocol.AM_OK
            && a.text.codePointAt(0) == 0x1F47D, "valid_surrogate_pair_emoji");
        check(AlienNativeRegistries.validateServiceJson("native.share", "{\"title\":\"Hi \uD83D\uDC7D\",\"text\":\"Hello \uD83D\uDD25\"}", a) == AmProtocol.AM_OK
            && a.title.codePointAt(3) == 0x1F47D && a.text.codePointAt(6) == 0x1F525, "literal_utf16_share");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard", "{\"text\":\"\uD83D\uDE00\"}", a) == AmProtocol.AM_OK
            && a.text.codePointAt(0) == 0x1F600, "literal_utf16_clipboard");
        check(AlienNativeRegistries.validateServiceJson("native.share", "{\"text\":\" \"}", a) == AmProtocol.AM_OK
            && " ".equals(a.text), "space_0x20_accept");

        String[] cornerJson = { "{\"text\":\"\uD800\uDC00\"}", "{\"text\":\"\uD800\uDFFF\"}", "{\"text\":\"\uDBFF\uDC00\"}", "{\"text\":\"\uDBFF\uDFFF\"}" };
        int[] cornerCp = { 0x10000, 0x103FF, 0x10FC00, 0x10FFFF };
        for (int i = 0; i < cornerJson.length; i++) {
            check(AlienNativeRegistries.validateServiceJson("native.share", cornerJson[i], a) == AmProtocol.AM_OK
                && a.text.codePointAt(0) == cornerCp[i], "surrogate_corner_" + i);
        }

        String[] badShare = {
            "{\"text\":\"a\",\"text\":\"b\"}", "{\"text\":\"a\",\"extra\":\"x\"}", "{\"text\":\"\\uD800\"}",
            "{\"text\":\"\\uDC00\"}", "{\"text\":\"\uD83D\"}", "{\"text\":\"\uD83Dx\"}", "{\"text\":\"\uDC7D\"}",
            "{\"text\":\"\uDC7D\uD83D\"}", "{\"text\":\"\uD83D", "{\"text\":\"\uD83D\uE000\"}",
            "{\"text\":\"\uD83D\uFFFD\"}", "{\"text\":\"\uD83D\uD83D\"}", "{\"text\":\"\uD83D" + "\\uDD25\"}",
            "{\"text\":\"\uDC00\uDC00\"}", "{\"text\":\"\uDC00\uDFFF\"}", "{\"text\":\"\uDC00\"}",
            "{\"text\":\"\uDFFF\"}", "{\"text\":\"\uD800\"}", "{\"text\":\"\uDBFF\"}", "{\"text\":\"\u001F\"}"
        };
        for (int i = 0; i < badShare.length; i++) {
            check(AlienNativeRegistries.validateServiceJson("native.share", badShare[i], a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
                "bad_share_" + i);
        }

        StringBuilder e30 = new StringBuilder(60), e1950 = new StringBuilder(3900);
        for (int i = 0; i < 30; i++) e30.append("\uD83D\uDD25");
        for (int i = 0; i < 1950; i++) e1950.append("\uD83D\uDD25");
        check(AlienNativeRegistries.validateServiceJson("native.share", "{\"title\":\"" + e30 + "\",\"text\":\"x\"}", a) == AmProtocol.AM_OK && a.title.length() == 60, "share_30_emoji");
        check(AlienNativeRegistries.validateServiceJson("native.share", "{\"title\":\"" + e30 + "\uD83D\uDD25\",\"text\":\"x\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED, "share_31_emoji");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard", "{\"text\":\"" + e1950 + "\"}", a) == AmProtocol.AM_OK && a.text.length() == 3900, "clip_1950_emoji");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard", "{\"text\":\"" + e1950 + "a\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED, "clip_1950_emoji+1");
        String a7800 = AndroidPulseFeedSmoke.repeatChar('a', 7800);
        check(AlienNativeRegistries.validateServiceJson("native.clipboard", "{\"text\":\"" + a7800 + "\"}", a) == AmProtocol.AM_OK && a.text.length() == 7800, "clip_7800");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard", "{\"text\":\"" + a7800 + "a\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED, "clip_7801");
    }

    private static void testTrsGoldenPoint() {
        double cx = 100.0, cy = 50.0, lx = 0.0, ly = -10.0, tx = 30.0, ty = -20.0;
        double rad = 30.0 * (Math.PI / 180.0), sx = lx * 2.0, sy = ly * 2.0;
        double fx = cx + sx * Math.cos(rad) - sy * Math.sin(rad) + tx;
        double fy = cy + sx * Math.sin(rad) + sy * Math.cos(rad) + ty;
        check(Math.abs(fx - 140.0) < 1e-3 && Math.abs(fy - 12.679492) < 1e-3, "T*R*S golden point");
    }

    private static void testLiveJniUiV1Faults(byte[] ambc) {
        byte[] validResetBp = new AmbpBuilder().create(1, AmProtocol.VIEW_BOX)
            .setFrame(1, 0, 0, 1600, 1600).setRoot(1).build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1);

        final AlienTouchHost[] hBox = new AlienTouchHost[1];
        final int[] reenterRc = { 999 }, clearCalls = { 0 };
        final boolean[] closedDuring = { true };
        HeadlessAndroidBackend fb = new HeadlessAndroidBackend();
        try (AlienTouchHost h2 = new AlienTouchHost(AmProtocol.CAP_TIMER | AmProtocol.CAP_HAPTIC | AmProtocol.CAP_NATIVE,
                fb, AlienJniBridge.SLAB_TIER_WIDGET, AmProtocol.PROFILE_UI_V1)) {
            hBox[0] = h2;
            check(h2.loadBytecode(ambc) == AmProtocol.AM_OK && h2.sendViewport(48, 390 * 16, 844 * 16, 59 * 16, 34 * 16) == AmProtocol.AM_OK, "h2 boot");
            check(h2.getReconciler().getCommittedViewEpoch() == 1L, "h2 epoch 1");
            fb.injectOneShotFailure(0, "simulated Pass-2 createView fault");
            fb.setOnClearAllHook(() -> fb.setOnClearAllHook(() -> {
                clearCalls[0]++;
                reenterRc[0] = hBox[0].sendTap(1L, 1L, 1L);
                hBox[0].close();
                closedDuring[0] = hBox[0].isClosed();
            }));
            check(h2.applyDirectAmbpGated(validResetBp) == AmProtocol.AM_ERR_INVALID, "Pass-2 throw -> AM_ERR_INVALID");
            check(clearCalls[0] == 1 && reenterRc[0] == AmProtocol.AM_ERR_BUSY && !closedDuring[0] && h2.isClosed(), "Pass-2 cleanup & deferred close");
        }

        final HeadlessAndroidBackend dfb = new HeadlessAndroidBackend();
        final Error abortErr = new AssertionError("abort fatal error"), clearErr = new AssertionError("clear fatal error");
        final int[] clearRan = { 0 };
        try (AlienTouchHost h3 = new AlienTouchHost(AmProtocol.CAP_TIMER | AmProtocol.CAP_HAPTIC | AmProtocol.CAP_NATIVE,
                dfb, AlienJniBridge.SLAB_TIER_WIDGET, AmProtocol.PROFILE_UI_V1)) {
            check(h3.loadBytecode(ambc) == AmProtocol.AM_OK && h3.sendViewport(48, 390 * 16, 844 * 16, 59 * 16, 34 * 16) == AmProtocol.AM_OK
                && h3.getReconciler().getCommittedViewEpoch() == 1L, "h3 boot");
            dfb.injectOneShotFailure(0, "Pass-2 createView fault");
            dfb.setOnCandidateAbortedHook(() -> { throw abortErr; });
            dfb.setOnClearAllHook(() -> dfb.setOnClearAllHook(() -> { clearRan[0]++; throw clearErr; }));
            Throwable caught = null;
            try { h3.applyDirectAmbpGated(validResetBp); } catch (Throwable ex) { caught = ex; }
            check(clearRan[0] == 1 && caught == abortErr && caught.getSuppressed().length == 2
                && "Pass-2 createView fault".equals(caught.getSuppressed()[0].getMessage())
                && caught.getSuppressed()[1] == clearErr && h3.getReconciler().getCommittedViewEpoch() == 0L, "abort Error precedence");
            check(h3.applyDirectAmbpGated(new AmbpBuilder().build(0, 1, 2)) == AmProtocol.AM_ERR_INVALID, "inc rejected after reset");
            byte[] ep3 = new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setFrame(1, 0, 0, 1600, 1600).setRoot(1)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 3, 1);
            check(h3.applyDirectAmbpGated(ep3) == AmProtocol.AM_OK && h3.getReconciler().getCommittedViewEpoch() == 3L, "FULL_RESET recovery");

            final Error applyErr = new AssertionError("original Pass-2 Error");
            final RuntimeException abRt = new IllegalStateException("abort runtime"), clRt = new IllegalStateException("clear runtime");
            dfb.setOnNextMutationHook(() -> { throw applyErr; });
            dfb.setOnCandidateAbortedHook(() -> { throw abRt; });
            dfb.setOnClearAllHook(() -> dfb.setOnClearAllHook(() -> { throw clRt; }));
            byte[] ep4 = new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setFrame(1, 0, 0, 1600, 1600).setRoot(1)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 4, 1);
            Throwable caught2 = null;
            try { h3.applyDirectAmbpGated(ep4); } catch (Throwable ex) { caught2 = ex; }
            check(caught2 == applyErr && caught2.getSuppressed().length == 2
                && caught2.getSuppressed()[0] == abRt && caught2.getSuppressed()[1] == clRt
                && h3.getReconciler().getCommittedViewEpoch() == 0L, "original apply Error precedence");
        }
    }

    private static void testLiveJniUiV1(byte[] ambc) {
        check(AlienJniBridge.nativeCreateWithTierProfile(AmProtocol.CAP_NATIVE, AlienJniBridge.SLAB_TIER_WIDGET, 3) == 0L, "unknown profile rejected");
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(AmProtocol.CAP_TIMER | AmProtocol.CAP_HAPTIC | AmProtocol.CAP_NATIVE,
                backend, AlienJniBridge.SLAB_TIER_WIDGET, AmProtocol.PROFILE_UI_V1)) {
            check(host.getProfile() == AmProtocol.PROFILE_UI_V1 && host.loadBytecode(ambc) == AmProtocol.AM_OK, "load UI_V1");
            int vrc = host.sendViewport(48, 390 * 16, 844 * 16, 59 * 16, 34 * 16);
            check(vrc == AmProtocol.AM_OK, "sendViewport rc=" + vrc + " err=" + host.getLastApplyError());
            long natId = host.getReconciler().getCommittedRootId();
            AlienViewReconciler.ShadowNode root = host.getReconciler().getCommittedNode(natId);
            check(root != null && root.kind == AmProtocol.VIEW_NATIVE, "VIEW_NATIVE root");
            long ep = host.getReconciler().getCommittedViewEpoch();
            check(host.sendPinch(natId, 10L, 512, -128, -64, AmProtocol.GEST_PHASE_CHANGE, ep) == AmProtocol.AM_OK, "sendPinch");
            check(host.sendPan(natId, 11L, -240, 180, (short) -1200, (short) 450, AmProtocol.GEST_PHASE_END, ep) == AmProtocol.AM_OK, "sendPan");
            check(host.sendDoubleTap(natId, 12L, 1600, 960, ep) == AmProtocol.AM_OK, "sendDoubleTap");
            check(host.sendNativeEvent(natId, 13L, 5, 0, 0, "", ep) == AmProtocol.AM_OK, "sendNativeEvent");
            AmProtocol.AmEffectPacket effs = host.getLastEffects();
            check(effs != null && effs.effects.size() == 1 && effs.effects.get(0).kind == AmProtocol.EFF_NATIVE, "EFF_NATIVE");
            String pl = new String(effs.effects.get(0).payload, StandardCharsets.UTF_8);
            int lf = pl.indexOf('\n'); check(lf > 0, "effect LF");
            check(AlienNativeRegistries.validateServiceJson(pl.substring(0, lf), pl.substring(lf + 1), new AlienNativeRegistries.ServiceArgs()) == AmProtocol.AM_OK, "eff json");
            check(host.sendEffectResult(effs.effects.get(0).effectId, AmProtocol.AM_OK, effs.codeEpoch, "") == AmProtocol.AM_OK, "sendEffectResult");

            String hugeStr = AndroidPulseFeedSmoke.repeatChar('a', 70000);
            long curEp = host.getReconciler().getCommittedViewEpoch();
            check(host.sendNativeEvent(natId, 13L, 5, 0, 0, hugeStr, curEp) == AmProtocol.AM_ERR_INVALID, "huge nativeEvent");
            check(host.sendEffectResult(effs.effects.get(0).effectId, AmProtocol.AM_OK, effs.codeEpoch, hugeStr) == AmProtocol.AM_ERR_INVALID, "huge effResult");
            String bMax = AndroidPulseFeedSmoke.repeatChar('a', AmProtocol.AM_STR_MAX_BYTES - 1) + "\uD83D";
            check(!AmProtocol.utf8Exceeds(bMax, 0, bMax.length(), AmProtocol.AM_STR_MAX_BYTES), "unpaired surrogate boundary");
            String bEmoji = AndroidPulseFeedSmoke.repeatChar('a', AmProtocol.AM_STR_MAX_BYTES - 4) + "\uD83D\uDE00";
            check(!AmProtocol.utf8EditExceeds(bEmoji, bEmoji.length() - 1, bEmoji.length(), "\uDE00", 0, 1, AmProtocol.AM_STR_MAX_BYTES), "cross-seg exact");
            check(AmProtocol.utf8EditExceeds(bEmoji, bEmoji.length() - 1, bEmoji.length(), "\uDE00", 0, 1, AmProtocol.AM_STR_MAX_BYTES - 1), "cross-seg over");
            check(AmProtocol.utf8EditExceeds(bEmoji, bEmoji.length(), bEmoji.length(), "x", 0, 1, AmProtocol.AM_STR_MAX_BYTES), "+1B over");
            long nat2 = host.getReconciler().getCommittedRootId();
            check(nat2 != 0L && nat2 != natId, "NATIVE_KIND swap");
        }
        testLiveJniUiV1Faults(ambc);
    }

    private static void testReconcilerWave22b() {
        final List<String> order = new ArrayList<String>();
        final int[] pushStyle = { -1 }, popStyle = { -1 };
        final AlienNavTransition.Kind[] pushKind = { null }, popKind = { null };
        final HeadlessAndroidBackend inner = new HeadlessAndroidBackend();
        AlienViewBackend spy = (AlienViewBackend) java.lang.reflect.Proxy.newProxyInstance(
            AlienViewBackend.class.getClassLoader(), new Class<?>[] { AlienViewBackend.class },
            (proxy, m, args) -> {
                String nm = m.getName();
                if ("beginApplyBatch".equals(nm)) order.add("beginBatch");
                else if ("endApplyBatch".equals(nm)) order.add("endBatch");
                else if ("setPropInt".equals(nm)) order.add("prop:" + args[0]);
                else if ("presentStackWithTransition".equals(nm)) {
                    AlienViewBackend.PresentationEntry[] es = (AlienViewBackend.PresentationEntry[]) args[0];
                    AlienNavTransition.TransitionPlan plan = (AlienNavTransition.TransitionPlan) args[1];
                    order.add("present:" + es.length);
                    if (es.length == 1) { pushKind[0] = plan.kind; pushStyle[0] = plan.style; }
                    else if (es.length == 0) { popKind[0] = plan.kind; popStyle[0] = plan.style; }
                } else if ("destroyView".equals(nm)) order.add("destroy:" + args[0]);
                return m.invoke(inner, args);
            });
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_UI_V1);
        byte[] b1 = new AmbpBuilder().create(1, 1).setRoot(1).setFrame(1, 0, 0, 100, 100)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        rec.applyValidated(rec.validatePatch(b1, b1.length, 16), spy);
        order.clear();
        byte[] b2 = new AmbpBuilder().create(2, 1).setPropI32(2, AmProtocol.PROP_NAV_TRANSITION, AlienNavTransition.STYLE_SLIDE)
            .setFrame(2, 0, 0, 100, 100).presentStack(new AlienViewBackend.PresentationEntry(10, 2, 1, "")).build(0, 1, 2);
        rec.applyValidated(rec.validatePatch(b2, b2.length, 16), spy);
        check(pushKind[0] == AlienNavTransition.Kind.PUSH && pushStyle[0] == AlienNavTransition.STYLE_SLIDE, "push slide");
        int ib = order.indexOf("beginBatch"), ip = order.indexOf("prop:2"), ie = order.indexOf("endBatch"), ipr = order.indexOf("present:1");
        check(ib == 0 && ip > ib && ie > ip && ipr > ie && order.lastIndexOf("endBatch") == ie, "batch order: " + order);
        order.clear();
        byte[] b3 = new AmbpBuilder().presentStack().destroy(2).build(0, 1, 3);
        rec.applyValidated(rec.validatePatch(b3, b3.length, 16), spy);
        check(popKind[0] == AlienNavTransition.Kind.POP && popStyle[0] == AlienNavTransition.STYLE_SLIDE, "pop slide");
        check(order.indexOf("present:0") >= 0 && order.indexOf("destroy:2") > order.indexOf("present:0"), "destroy after pop: " + order);
    }

    private static void testNativeViewPass1Validation() {
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_UI_V1);
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        int FR = AmProtocol.AMBP_FLAG_FULL_RESET;
        expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setRoot(1).build(FR, 1, 1), "missing kind");
        expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "map").setRoot(1).build(FR, 1, 1), "kind on box");
        for (String bk : new String[]{ "", AndroidPulseFeedSmoke.repeatChar('a', 65), "Map", "../evil", "a/b", "a:b", "a`b", "a{b", "a\0b", "a b" }) {
            expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, bk).setRoot(1).build(FR, 1, 1), "bad kind " + bk);
        }
        check(!AmProtocol.isValidAsciiId(null, AmProtocol.AM_NATIVE_KIND_MAX_BYTES) && !AmProtocol.isValidAsciiId("a", 0)
            && !AmProtocol.isValidAsciiId("a", -1) && !AmProtocol.isValidAsciiId("", AmProtocol.AM_NATIVE_KIND_MAX_BYTES), "ascii id guards");
        for (String okk : new String[]{ "z", "a9", "0", ".", "_", "-", "az09._-" }) {
            byte[] p = new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, okk).setRoot(1).build(FR, 1, 1);
            rec.validatePatch(p, p.length, 16);
        }
        expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "map")
            .setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "video").setRoot(1).build(FR, 1, 1), "mutate kind same patch");
        expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setPropStr(1, AmProtocol.PROP_NATIVE_CONFIG, "{}").setRoot(1).build(FR, 1, 1), "cfg on box");
        for (String badCfg : new String[]{ "a\0b", "\0{}", "{}\0" }) {
            expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "map")
                .setPropStr(1, AmProtocol.PROP_NATIVE_CONFIG, badCfg).setRoot(1).build(FR, 1, 1), "cfg NUL");
        }
        expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).unsetProp(1, AmProtocol.PROP_NATIVE_KIND).setRoot(1).build(FR, 1, 1), "unset kind on box");
        byte[] okUnset = new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).unsetProp(1, AmProtocol.PROP_NATIVE_CONFIG).setRoot(1).build(FR, 1, 1);
        rec.validatePatch(okUnset, okUnset.length, 16);
        byte[] okRecBox = new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).destroy(1).create(1, AmProtocol.VIEW_BOX).setRoot(1).build(FR, 1, 1);
        rec.validatePatch(okRecBox, okRecBox.length, 16);
        byte[] okRecDiff = new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "map")
            .destroy(1).create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "video").setRoot(1).build(FR, 1, 1);
        rec.validatePatch(okRecDiff, okRecDiff.length, 16);

        StringBuilder em = new StringBuilder(4098), k64 = new StringBuilder(64);
        for (int i = 0; i < 2048; i++) em.append("\uD83D\uDE00");
        for (int i = 0; i < 64; i++) k64.append("a0._-".charAt(i % 5));
        String cfg8192 = em.toString(), kind64 = k64.toString();
        expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "map")
            .setPropStr(1, AmProtocol.PROP_NATIVE_CONFIG, cfg8192 + "x").setRoot(1).build(FR, 1, 1), "cfg 8193B");
        apply(rec, backend, new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, kind64)
            .setPropStr(1, AmProtocol.PROP_NATIVE_KIND, kind64).setPropStr(1, AmProtocol.PROP_NATIVE_CONFIG, cfg8192)
            .create(2, AmProtocol.VIEW_NATIVE).destroy(2).setRoot(1).build(FR, 1, 1));
        expectReject(rec, new AmbpBuilder().setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "other.kind").build(0, 1, 2), "inc mutate kind");
        expectReject(rec, new AmbpBuilder().setFrame(1, 0, 0, 32, 32).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "other.kind").build(0, 1, 2), "inc mutate after copy");
        expectReject(rec, new AmbpBuilder().unsetProp(1, AmProtocol.PROP_NATIVE_KIND).build(0, 1, 2), "inc unset kind");
        apply(rec, backend, new AmbpBuilder().setPropStr(1, AmProtocol.PROP_NATIVE_KIND, kind64).unsetProp(1, AmProtocol.PROP_NATIVE_CONFIG).build(0, 1, 2));
        expectReject(rec, new AmbpBuilder().create(1, AmProtocol.VIEW_NATIVE).setPropStr(1, AmProtocol.PROP_NATIVE_KIND, "map")
            .destroy(1).create(1, AmProtocol.VIEW_NATIVE).setRoot(1).build(FR, 2, 1), "recreate without kind");
    }

    private static void testSubtreeDepthFallback(AlienViewReconciler rec) {
        int FR = AmProtocol.AMBP_FLAG_FULL_RESET;
        expectReject(rec, new AmbpBuilder().create(1, 1).create(2, 1).create(3, 1).addChain(101, 110, false)
            .insertChild(1, 101, 0).insertChild(3, 1, 0).insertChild(2, 3, 0).removeChild(101, 102)
            .addChain(1001, 1249, false).insertChild(1249, 2, 0).removeChild(1249, 2)
            .addChain(2001, 2006, false).insertChild(1, 2001, 0).insertChild(1249, 2, 0).build(FR, 1, 1), "no-early-stop 258");

        byte[] p256 = new AmbpBuilder().addChain(1, 253, false).addChain(300, 305, true)
            .removeChild(302, 303).insertChild(253, 300, 0).setRoot(1).build(FR, 1, 1);
        long fb0 = AlienReconcilerSupport.subtreeDepthCalls;
        rec.validatePatch(p256, p256.length, 16);
        check(AlienReconcilerSupport.subtreeDepthCalls > fb0, "lazy exact fallback invoked");

        expectReject(rec, new AmbpBuilder().addChain(1, 253, false).addChain(300, 311, false)
            .removeChild(303, 304).insertChild(247, 300, 1).removeChild(247, 300).insertChild(253, 300, 0).build(FR, 1, 1), "lazy-store 257");
        byte[] pLazyOk = new AmbpBuilder().addChain(1, 253, false).addChain(300, 311, false)
            .removeChild(303, 304).insertChild(247, 300, 1).removeChild(247, 300).insertChild(252, 300, 1).setRoot(1).build(FR, 1, 1);
        rec.validatePatch(pLazyOk, pLazyOk.length, 16);

        byte[] pLeaves = new AmbpBuilder().addChain(1, 253, false).addChain(300, 305, false).removeChild(301, 302)
            .create(310, AmProtocol.VIEW_TEXT).create(311, AmProtocol.VIEW_BUTTON).create(312, AmProtocol.VIEW_IMAGE)
            .insertChild(301, 310, 0).insertChild(301, 311, 1).insertChild(300, 312, 1).insertChild(253, 300, 0).setRoot(1).build(FR, 1, 1);
        rec.validatePatch(pLeaves, pLeaves.length, 16);

        expectReject(rec, new AmbpBuilder().addChain(1, 251, false).create(300, 1).create(301, AmProtocol.VIEW_TEXT).insertChild(300, 301, 0)
            .addChain(310, 314, false).insertChild(300, 310, 1).addChain(320, 329, false)
            .insertChild(300, 320, 2).removeChild(300, 320).insertChild(251, 300, 0).build(FR, 1, 1), "multi-child max 257");

        expectReject(rec, new AmbpBuilder().addChain(1, 255, false).create(400, 1).create(401, 1)
            .insertChild(400, 401, 0).insertChild(255, 400, 0).build(FR, 1, 1), "single-level parent 257");
    }

    private static void testSubtreeHeightDepthAndScale() {
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_UI_V1);
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        int FR = AmProtocol.AMBP_FLAG_FULL_RESET;
        testSubtreeDepthFallback(rec);

        apply(rec, backend, new AmbpBuilder().addChain(1, 256, false).setRoot(1).build(FR, 1, 1));
        expectReject(rec, new AmbpBuilder().create(257, 1).insertChild(256, 257, 0).build(0, 1, 2), "inc depth 257");
        apply(rec, backend, new AmbpBuilder().removeChild(255, 256).create(257, 1).insertChild(255, 257, 0).build(0, 1, 2));

        apply(rec, backend, new AmbpBuilder().addChain(1, 254, false).addChain(300, 303, false).insertChild(1, 300, 1).setRoot(1).build(FR, 2, 1));
        expectReject(rec, new AmbpBuilder().removeChild(1, 300).insertChild(254, 300, 0).build(0, 2, 2), "reparent height-3 -> 258");
        apply(rec, backend, new AmbpBuilder().removeChild(1, 300).insertChild(252, 300, 1).build(0, 2, 2));

        apply(rec, backend, new AmbpBuilder().addChain(1, 3, false).setRoot(1).build(FR, 3, 1));
        check(rec.getCommittedNode(1).subtreeHeight == 2 && rec.getCommittedNode(2).subtreeHeight == 1 && rec.getCommittedNode(3).subtreeHeight == 0, "init heights");
        byte[] pVal = new AmbpBuilder().addChain(40, 45, false).insertChild(3, 40, 0).build(0, 3, 2);
        rec.validatePatch(pVal, pVal.length, 16);
        check(rec.getCommittedNode(1).subtreeHeight == 2 && rec.getCommittedNode(2).subtreeHeight == 1 && rec.getCommittedNode(3).subtreeHeight == 0, "cow validate-only");
        expectReject(rec, new AmbpBuilder().addChain(50, 55, false).insertChild(3, 50, 0).destroy(999999).build(0, 3, 2), "cow rollback");
        check(rec.getCommittedNode(1).subtreeHeight == 2 && rec.getCommittedNode(2).subtreeHeight == 1 && rec.getCommittedNode(3).subtreeHeight == 0, "cow post-reject");

        apply(rec, backend, new AmbpBuilder().create(1, 1).create(2, AmProtocol.VIEW_TEXT).create(3, AmProtocol.VIEW_TEXT)
            .create(4, AmProtocol.VIEW_TEXT).insertChild(1, 2, 0).insertChild(1, 3, 1).insertChild(1, 4, 2).setRoot(1).build(FR, 4, 1));
        apply(rec, backend, new AmbpBuilder().moveChild(1, 2, 2).build(0, 4, 2));
        List<Long> kids = rec.getCommittedNode(1).children;
        check(kids.size() == 3 && kids.get(0) == 3L && kids.get(1) == 4L && kids.get(2) == 2L, "moveChild -> [3,4,2]");
        expectReject(rec, new AmbpBuilder().moveChild(1, 2, 3).build(0, 4, 3), "moveChild OOB");
        expectReject(rec, new AmbpBuilder().moveChild(2, 3, 0).build(0, 4, 3), "moveChild non-container");
        expectReject(rec, new AmbpBuilder().removeChild(2, 3).build(0, 4, 3), "removeChild non-container");

        AmbpBuilder sb = new AmbpBuilder().create(1, 1).create(2, 1);
        for (int j = 0; j < 2000; j++) sb.create(3 + j, AmProtocol.VIEW_TEXT).insertChild(2, 3 + j, j);
        sb.insertChild(1, 2, 0);
        for (int k = 0; k < 500; k++) sb.removeChild(1, 2).insertChild(1, 2, 0);
        byte[] pScale = sb.setRoot(1).build(FR, 5, 1);
        long sc0 = AlienReconcilerSupport.subtreeDepthCalls;
        rec.validatePatch(pScale, pScale.length, 16);
        check(AlienReconcilerSupport.subtreeDepthCalls == sc0, "O(1) scale guard");
    }

    private static void testValidatePatchBytecodeSizeGuard() throws Exception {
        java.io.InputStream in = AlienViewReconciler.class.getResourceAsStream("AlienViewReconciler.class");
        check(in != null, "AlienViewReconciler.class readable");
        try {
            java.io.DataInputStream d = new java.io.DataInputStream(new java.io.BufferedInputStream(in));
            check(d.readInt() == 0xCAFEBABE, "classfile magic");
            d.skipBytes(4);
            int cpCount = d.readUnsignedShort(); String[] utf8 = new String[cpCount];
            for (int i = 1; i < cpCount; i++) {
                int tag = d.readUnsignedByte();
                if (tag == 1) utf8[i] = d.readUTF();
                else if (tag == 5 || tag == 6) { d.skipBytes(8); i++; }
                else if (tag == 7 || tag == 8 || tag == 16 || tag == 19 || tag == 20) d.skipBytes(2);
                else if (tag == 15) d.skipBytes(3);
                else d.skipBytes(4);
            }
            d.skipBytes(6); d.skipBytes(d.readUnsignedShort() * 2);
            for (int f = d.readUnsignedShort(); f > 0; f--) {
                d.skipBytes(6);
                for (int a = d.readUnsignedShort(); a > 0; a--) { d.skipBytes(2); d.skipBytes(d.readInt()); }
            }
            int validateCodeLen = -1;
            for (int m = d.readUnsignedShort(); m > 0; m--) {
                d.skipBytes(2); String name = utf8[d.readUnsignedShort()], desc = utf8[d.readUnsignedShort()];
                for (int a = d.readUnsignedShort(); a > 0; a--) {
                    String aname = utf8[d.readUnsignedShort()]; int alen = d.readInt();
                    if ("validatePatch".equals(name) && "([BII)Lcom/alien/touch/AlienViewReconciler$ValidatedPatch;".equals(desc) && "Code".equals(aname)) {
                        d.skipBytes(4); validateCodeLen = d.readInt(); d.skipBytes(alen - 8);
                    } else d.skipBytes(alen);
                }
            }
            check(validateCodeLen > 0 && validateCodeLen < 7950, "validatePatch bytecode " + validateCodeLen + " < 7950");
        } finally { in.close(); }
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 1) throw new IllegalArgumentException("Usage: AndroidUiV1Test <ui_v1_app.ambc>");
        AlienJniBridge.loadLibrary();
        testHttpsUrlVectors();
        testJsonServiceVectors();
        testTrsGoldenPoint();
        testReconcilerWave22b();
        testNativeViewPass1Validation();
        testSubtreeHeightDepthAndScale();
        testValidatePatchBytecodeSizeGuard();
        testLiveJniUiV1(Files.readAllBytes(Paths.get(args[0])));
        System.out.println("[PASS] AndroidUiV1Test: 15 https_url + 14 JSON + T*R*S + W22B/native/depth reconciler + live JNI AM_PROFILE_UI_V1/AM_SLAB_WIDGET");
    }
}
