package com.alien.touch;

import static com.alien.touch.AlienJniBridge.*;
import static com.alien.touch.AlienNativeRegistries.*;
import static com.alien.touch.AmProtocol.*;
import static com.alien.touch.AndroidPulseFeedSmoke.*;

import com.alien.touch.AlienViewBackend.PresentationEntry;
import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.InputStream;
import java.lang.reflect.Proxy;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;

/** Slice M2b Android Host, Portable Service Validator, and Live JNI AM_PROFILE_UI_V1 Suite. */
public final class AndroidUiV1Test {
    private static void rej(AlienViewReconciler rec, byte[] p, String l) { expectPatchReject(rec, null, p, 16, l); }

    private static AlienTouchHost bootUiV1(HeadlessAndroidBackend b, byte[] ambc, String tag) {
        AlienTouchHost h = new AlienTouchHost(CAP_TIMER | CAP_HAPTIC | CAP_NATIVE, b, SLAB_TIER_WIDGET, PROFILE_UI_V1);
        boolean ok = false;
        try {
            check(h.getProfile() == PROFILE_UI_V1 && h.loadBytecode(ambc) == AM_OK, tag + " load");
            int rc = h.sendViewport(48, 390 * 16, 844 * 16, 59 * 16, 34 * 16);
            check(rc == AM_OK, tag + " vp rc=" + rc + " err=" + h.getLastApplyError());
            ok = true;
            return h;
        } finally {
            if (!ok) h.close();
        }
    }

    private static void testHttpsUrlAndJsonVectors() {
        String[] urls = {
            "https://alienlang.github.io/alien/alienpic/", "https://example.com/@zorp/post?ref=AlienPic#top",
            "https://example.com?q=a/b", "https://example.com#frag/x",
            "http://example.com/insecure", "HTTPS://example.com/upper-scheme", "https://Example.com/upper-host",
            "https://user@example.com/userinfo", "https://example.com:8443/port", "https://127.0.0.1/ipv4",
            "https://2130706433/int-ipv4", "https://[::1]/ipv6", "https://example.com\\backslash",
            "javascript:alert(1)", "data:text/html,hi"
        };
        for (int i = 0; i < urls.length; i++) check(isValidHttpsUrl(urls[i]) == (i < 4), "https_url: " + urls[i]);

        ServiceArgs a = new ServiceArgs();
        check(validateServiceJson("native.share",
            "{\"title\":\"AlienPic\",\"text\":\"Europa\",\"url\":\"https://alienlang.github.io/alien/alienpic/\"}", a) == AM_OK
            && "AlienPic".equals(a.title) && "Europa".equals(a.text), "valid_share_all_fields");
        check(validateServiceJson("native.share", "{\"text\":\"\\uD83D\\uDC7D\"}", a) == AM_OK && a.text.codePointAt(0) == 0x1F47D, "surr_pair");
        check(validateServiceJson("native.share", "{\"title\":\"Hi \uD83D\uDC7D\",\"text\":\"Hello \uD83D\uDD25\"}", a) == AM_OK
            && a.title.codePointAt(3) == 0x1F47D && a.text.codePointAt(6) == 0x1F525, "literal_utf16_share");
        check(validateServiceJson("native.clipboard", "{\"text\":\"\uD83D\uDE00\"}", a) == AM_OK && a.text.codePointAt(0) == 0x1F600, "clip_emoji");
        check(validateServiceJson("native.share", "{\"text\":\" \"}", a) == AM_OK && " ".equals(a.text), "space_0x20");

        String[] corner = {"{\"text\":\"\uD800\uDC00\"}", "{\"text\":\"\uD800\uDFFF\"}", "{\"text\":\"\uDBFF\uDC00\"}", "{\"text\":\"\uDBFF\uDFFF\"}"};
        int[] ccp = {0x10000, 0x103FF, 0x10FC00, 0x10FFFF};
        for (int i = 0; i < corner.length; i++)
            check(validateServiceJson("native.share", corner[i], a) == AM_OK && a.text.codePointAt(0) == ccp[i], "corner_" + i);

        String[] badShare = {
            "{\"text\":\"a\",\"text\":\"b\"}", "{\"text\":\"a\",\"extra\":\"x\"}", "{\"text\":\"\\uD800\"}",
            "{\"text\":\"\\uDC00\"}", "{\"text\":\"\uD83D\"}", "{\"text\":\"\uD83Dx\"}", "{\"text\":\"\uDC7D\"}",
            "{\"text\":\"\uDC7D\uD83D\"}", "{\"text\":\"\uD83D", "{\"text\":\"\uD83D\uE000\"}",
            "{\"text\":\"\uD83D\uFFFD\"}", "{\"text\":\"\uD83D\uD83D\"}", "{\"text\":\"\uD83D" + "\\uDD25\"}",
            "{\"text\":\"\uDC00\uDC00\"}", "{\"text\":\"\uDC00\uDFFF\"}", "{\"text\":\"\uDC00\"}",
            "{\"text\":\"\uDFFF\"}", "{\"text\":\"\uD800\"}", "{\"text\":\"\uDBFF\"}", "{\"text\":\"\u001F\"}"
        };
        for (int i = 0; i < badShare.length; i++)
            check(validateServiceJson("native.share", badShare[i], a) == AM_ERR_DISPATCH_FAILED, "bad_share_" + i);

        String e30 = repeatStr("\uD83D\uDD25", 30), e1950 = repeatStr("\uD83D\uDD25", 1950), a7800 = repeatChar('a', 7800);
        check(validateServiceJson("native.share", "{\"title\":\"" + e30 + "\",\"text\":\"x\"}", a) == AM_OK && a.title.length() == 60, "share_30");
        check(validateServiceJson("native.share", "{\"title\":\"" + e30 + "\uD83D\uDD25\",\"text\":\"x\"}", a) == AM_ERR_DISPATCH_FAILED, "share_31");
        check(validateServiceJson("native.clipboard", "{\"text\":\"" + e1950 + "\"}", a) == AM_OK && a.text.length() == 3900, "clip_1950");
        check(validateServiceJson("native.clipboard", "{\"text\":\"" + e1950 + "a\"}", a) == AM_ERR_DISPATCH_FAILED, "clip_1950+1");
        check(validateServiceJson("native.clipboard", "{\"text\":\"" + a7800 + "\"}", a) == AM_OK && a.text.length() == 7800, "clip_7800");
        check(validateServiceJson("native.clipboard", "{\"text\":\"" + a7800 + "a\"}", a) == AM_ERR_DISPATCH_FAILED, "clip_7801");

        double rad = Math.toRadians(30.0), sy = -20.0;
        double fx = 100.0 - sy * Math.sin(rad) + 30.0, fy = 50.0 + sy * Math.cos(rad) - 20.0;
        check(Math.abs(fx - 140.0) < 1e-3 && Math.abs(fy - 12.679492) < 1e-3, "T*R*S golden point");
    }

    private static void testLiveJniUiV1Faults(byte[] ambc) {
        byte[] reset2 = bp().create(1, VIEW_BOX).setFrame(1, 0, 0, 1600, 1600).setRoot(1).reset(2);
        AlienTouchHost[] hBox = new AlienTouchHost[1];
        int[] reenterRc = {999}, clearCalls = {0}; boolean[] closedDuring = {true};
        HeadlessAndroidBackend fb = new HeadlessAndroidBackend();
        try (AlienTouchHost h2 = bootUiV1(fb, ambc, "h2")) {
            hBox[0] = h2; check(h2.getReconciler().getCommittedViewEpoch() == 1L, "h2 ep1");
            fb.injectOneShotFailure(0, "simulated Pass-2 createView fault");
            fb.setOnClearAllHook(() -> fb.setOnClearAllHook(() -> {
                clearCalls[0]++; reenterRc[0] = hBox[0].sendTap(1L, 1L, 1L);
                hBox[0].close(); closedDuring[0] = hBox[0].isClosed();
            }));
            check(h2.applyDirectAmbpGated(reset2) == AM_ERR_INVALID && clearCalls[0] == 1
                && reenterRc[0] == AM_ERR_BUSY && !closedDuring[0] && h2.isClosed(), "Pass-2 cleanup & close");
        }

        HeadlessAndroidBackend dfb = new HeadlessAndroidBackend();
        Error abortErr = new AssertionError("abort fatal error"), clearErr = new AssertionError("clear fatal error");
        int[] clearRan = {0};
        try (AlienTouchHost h3 = bootUiV1(dfb, ambc, "h3")) {
            check(h3.getReconciler().getCommittedViewEpoch() == 1L, "h3 ep1");
            dfb.injectOneShotFailure(0, "Pass-2 createView fault");
            dfb.setOnCandidateAbortedHook(() -> { throw abortErr; });
            dfb.setOnClearAllHook(() -> dfb.setOnClearAllHook(() -> { clearRan[0]++; throw clearErr; }));
            Throwable c1 = null;
            try { h3.applyDirectAmbpGated(reset2); } catch (Throwable ex) { c1 = ex; }
            check(clearRan[0] == 1 && c1 == abortErr && c1.getSuppressed().length == 2
                && "Pass-2 createView fault".equals(c1.getSuppressed()[0].getMessage())
                && c1.getSuppressed()[1] == clearErr && h3.getReconciler().getCommittedViewEpoch() == 0L, "abort Error precedence");
            check(h3.applyDirectAmbpGated(bp().inc(1, 2)) == AM_ERR_INVALID, "inc rejected post-reset");
            byte[] ep3 = bp().create(1, VIEW_BOX).setFrame(1, 0, 0, 1600, 1600).setRoot(1).reset(3);
            check(h3.applyDirectAmbpGated(ep3) == AM_OK && h3.getReconciler().getCommittedViewEpoch() == 3L, "FULL_RESET recovery");

            Error applyErr = new AssertionError("original Pass-2 Error");
            RuntimeException abRt = new IllegalStateException("abort runtime"), clRt = new IllegalStateException("clear runtime");
            dfb.setOnNextMutationHook(() -> { throw applyErr; });
            dfb.setOnCandidateAbortedHook(() -> { throw abRt; });
            dfb.setOnClearAllHook(() -> dfb.setOnClearAllHook(() -> { throw clRt; }));
            Throwable c2 = null;
            try { h3.applyDirectAmbpGated(bp().create(1, VIEW_BOX).setFrame(1, 0, 0, 1600, 1600).setRoot(1).reset(4)); }
            catch (Throwable ex) { c2 = ex; }
            check(c2 == applyErr && c2.getSuppressed().length == 2 && c2.getSuppressed()[0] == abRt
                && c2.getSuppressed()[1] == clRt && h3.getReconciler().getCommittedViewEpoch() == 0L, "apply Error precedence");
        }
    }

    private static void testLiveJniUiV1(byte[] ambc) {
        check(nativeCreateWithTierProfile(CAP_NATIVE, SLAB_TIER_WIDGET, 3) == 0L, "unknown profile rejected");
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = bootUiV1(backend, ambc, "ui_v1")) {
            long natId = host.getReconciler().getCommittedRootId();
            AlienViewReconciler.ShadowNode root = host.getReconciler().getCommittedNode(natId);
            check(root != null && root.kind == VIEW_NATIVE, "VIEW_NATIVE root");
            long ep = host.getReconciler().getCommittedViewEpoch();
            check(host.sendPinch(natId, 10L, 512, -128, -64, GEST_PHASE_CHANGE, ep) == AM_OK
                && host.sendPan(natId, 11L, -240, 180, (short) -1200, (short) 450, GEST_PHASE_END, ep) == AM_OK
                && host.sendDoubleTap(natId, 12L, 1600, 960, ep) == AM_OK
                && host.sendNativeEvent(natId, 13L, 5, 0, 0, "", ep) == AM_OK, "UI_V1 gestures/native");
            AmEffectPacket effs = host.getLastEffects();
            check(effs != null && effs.effects.size() == 1 && effs.effects.get(0).kind == EFF_NATIVE, "EFF_NATIVE");
            String pl = new String(effs.effects.get(0).payload, StandardCharsets.UTF_8);
            int lf = pl.indexOf('\n');
            check(lf > 0 && validateServiceJson(pl.substring(0, lf), pl.substring(lf + 1), new ServiceArgs()) == AM_OK
                && host.sendEffectResult(effs.effects.get(0).effectId, AM_OK, effs.codeEpoch, "") == AM_OK, "eff json & result");

            String hugeStr = repeatChar('a', 70000);
            long curEp = host.getReconciler().getCommittedViewEpoch();
            check(host.sendNativeEvent(natId, 13L, 5, 0, 0, hugeStr, curEp) == AM_ERR_INVALID
                && host.sendEffectResult(effs.effects.get(0).effectId, AM_OK, effs.codeEpoch, hugeStr) == AM_ERR_INVALID, "huge rejected");
            String bMax = repeatChar('a', AM_STR_MAX_BYTES - 1) + "\uD83D";
            String bEmoji = repeatChar('a', AM_STR_MAX_BYTES - 4) + "\uD83D\uDE00";
            check(!utf8Exceeds(bMax, 0, bMax.length(), AM_STR_MAX_BYTES)
                && !utf8EditExceeds(bEmoji, bEmoji.length() - 1, bEmoji.length(), "\uDE00", 0, 1, AM_STR_MAX_BYTES)
                && utf8EditExceeds(bEmoji, bEmoji.length() - 1, bEmoji.length(), "\uDE00", 0, 1, AM_STR_MAX_BYTES - 1)
                && utf8EditExceeds(bEmoji, bEmoji.length(), bEmoji.length(), "x", 0, 1, AM_STR_MAX_BYTES), "UTF-8 boundaries");
            long nat2 = host.getReconciler().getCommittedRootId();
            check(nat2 != 0L && nat2 != natId, "NATIVE_KIND swap");
        }
        testLiveJniUiV1Faults(ambc);
    }

    private static void testReconcilerWave22b() {
        List<String> order = new ArrayList<String>();
        int[] pushStyle = {-1}, popStyle = {-1};
        AlienNavTransition.Kind[] pushKind = {null}, popKind = {null};
        HeadlessAndroidBackend inner = new HeadlessAndroidBackend();
        AlienViewBackend spy = (AlienViewBackend) Proxy.newProxyInstance(
            AlienViewBackend.class.getClassLoader(), new Class<?>[]{AlienViewBackend.class},
            (proxy, m, args) -> {
                String nm = m.getName();
                if ("beginApplyBatch".equals(nm)) order.add("beginBatch");
                else if ("endApplyBatch".equals(nm)) order.add("endBatch");
                else if ("setPropInt".equals(nm)) order.add("prop:" + args[0]);
                else if ("presentStackWithTransition".equals(nm)) {
                    PresentationEntry[] es = (PresentationEntry[]) args[0];
                    AlienNavTransition.TransitionPlan plan = (AlienNavTransition.TransitionPlan) args[1];
                    order.add("present:" + es.length);
                    if (es.length == 1) { pushKind[0] = plan.kind; pushStyle[0] = plan.style; }
                    else if (es.length == 0) { popKind[0] = plan.kind; popStyle[0] = plan.style; }
                } else if ("destroyView".equals(nm)) order.add("destroy:" + args[0]);
                return m.invoke(inner, args);
            });
        AlienViewReconciler rec = new AlienViewReconciler(PROFILE_UI_V1);
        apply(rec, spy, bp().create(1, 1).setRoot(1).setFrame(1, 0, 0, 100, 100).reset(1));
        order.clear();
        apply(rec, spy, bp().create(2, 1).setPropI32(2, PROP_NAV_TRANSITION, AlienNavTransition.STYLE_SLIDE)
            .setFrame(2, 0, 0, 100, 100).presentStack(new PresentationEntry(10, 2, 1, "")).inc(1, 2));
        int ib = order.indexOf("beginBatch"), ip = order.indexOf("prop:2"), ie = order.indexOf("endBatch"), ipr = order.indexOf("present:1");
        check(pushKind[0] == AlienNavTransition.Kind.PUSH && pushStyle[0] == AlienNavTransition.STYLE_SLIDE
            && ib == 0 && ip > ib && ie > ip && ipr > ie && order.lastIndexOf("endBatch") == ie, "batch order: " + order);
        order.clear();
        apply(rec, spy, bp().presentStack().destroy(2).inc(1, 3));
        check(popKind[0] == AlienNavTransition.Kind.POP && popStyle[0] == AlienNavTransition.STYLE_SLIDE
            && order.indexOf("present:0") >= 0 && order.indexOf("destroy:2") > order.indexOf("present:0"), "destroy after pop: " + order);
    }

    private static void testNativeViewPass1Validation() {
        AlienViewReconciler rec = new AlienViewReconciler(PROFILE_UI_V1);
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        rejectAll(rec, null, "nativePass1",
            bp().create(1, VIEW_NATIVE).setRoot(1).reset(1),
            bp().create(1, VIEW_BOX).setPropStr(1, PROP_NATIVE_KIND, "map").setRoot(1).reset(1),
            bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, "map").setPropStr(1, PROP_NATIVE_KIND, "video").setRoot(1).reset(1),
            bp().create(1, VIEW_BOX).setPropStr(1, PROP_NATIVE_CONFIG, "{}").setRoot(1).reset(1),
            bp().create(1, VIEW_BOX).unsetProp(1, PROP_NATIVE_KIND).setRoot(1).reset(1));
        for (String bk : new String[]{"", repeatChar('a', 65), "Map", "../evil", "a/b", "a:b", "a`b", "a{b", "a\0b", "a b"})
            rej(rec, bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, bk).setRoot(1).reset(1), "bad kind " + bk);
        check(!isValidAsciiId(null, AM_NATIVE_KIND_MAX_BYTES) && !isValidAsciiId("a", 0)
            && !isValidAsciiId("a", -1) && !isValidAsciiId("", AM_NATIVE_KIND_MAX_BYTES), "ascii id guards");
        for (String okk : new String[]{"z", "a9", "0", ".", "_", "-", "az09._-"})
            rec.validatePatch(bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, okk).setRoot(1).reset(1), 16);
        for (String badCfg : new String[]{"a\0b", "\0{}", "{}\0"})
            rej(rec, bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, "map").setPropStr(1, PROP_NATIVE_CONFIG, badCfg).setRoot(1).reset(1), "cfg NUL");
        rec.validatePatch(bp().create(1, VIEW_BOX).unsetProp(1, PROP_NATIVE_CONFIG).setRoot(1).reset(1), 16);
        rec.validatePatch(bp().create(1, VIEW_NATIVE).destroy(1).create(1, VIEW_BOX).setRoot(1).reset(1), 16);
        rec.validatePatch(bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, "map").destroy(1)
            .create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, "video").setRoot(1).reset(1), 16);

        String cfg8192 = repeatStr("\uD83D\uDE00", 2048);
        StringBuilder k64 = new StringBuilder(64);
        for (int i = 0; i < 64; i++) k64.append("a0._-".charAt(i % 5));
        String kind64 = k64.toString();
        rej(rec, bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, "map")
            .setPropStr(1, PROP_NATIVE_CONFIG, cfg8192 + "x").setRoot(1).reset(1), "cfg 8193B");
        apply(rec, backend, bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, kind64)
            .setPropStr(1, PROP_NATIVE_KIND, kind64).setPropStr(1, PROP_NATIVE_CONFIG, cfg8192)
            .create(2, VIEW_NATIVE).destroy(2).setRoot(1).reset(1));
        rejectAll(rec, null, "incNative",
            bp().setPropStr(1, PROP_NATIVE_KIND, "other.kind").inc(1, 2),
            bp().setFrame(1, 0, 0, 32, 32).setPropStr(1, PROP_NATIVE_KIND, "other.kind").inc(1, 2),
            bp().unsetProp(1, PROP_NATIVE_KIND).inc(1, 2));
        apply(rec, backend, bp().setPropStr(1, PROP_NATIVE_KIND, kind64).unsetProp(1, PROP_NATIVE_CONFIG).inc(1, 2));
        rej(rec, bp().create(1, VIEW_NATIVE).setPropStr(1, PROP_NATIVE_KIND, "map").destroy(1)
            .create(1, VIEW_NATIVE).setRoot(1).reset(2), "recreate without kind");
    }

    private static void testSubtreeDepthFallback(AlienViewReconciler rec) {
        rejectAll(rec, null, "depthFb",
            bp().create(1, 1).create(2, 1).create(3, 1).addChain(101, 110, false).insertChild(1, 101, 0)
                .insertChild(3, 1, 0).insertChild(2, 3, 0).removeChild(101, 102).addChain(1001, 1249, false)
                .insertChild(1249, 2, 0).removeChild(1249, 2).addChain(2001, 2006, false).insertChild(1, 2001, 0)
                .insertChild(1249, 2, 0).reset(1),
            bp().addChain(1, 253, false).addChain(300, 311, false).removeChild(303, 304)
                .insertChild(247, 300, 1).removeChild(247, 300).insertChild(253, 300, 0).reset(1),
            bp().addChain(1, 251, false).create(300, 1).create(301, VIEW_TEXT).insertChild(300, 301, 0)
                .addChain(310, 314, false).insertChild(300, 310, 1).addChain(320, 329, false)
                .insertChild(300, 320, 2).removeChild(300, 320).insertChild(251, 300, 0).reset(1),
            bp().addChain(1, 255, false).create(400, 1).create(401, 1).insertChild(400, 401, 0).insertChild(255, 400, 0).reset(1));

        long fb0 = AlienReconcilerSupport.subtreeDepthCalls;
        rec.validatePatch(bp().addChain(1, 253, false).addChain(300, 305, true).removeChild(302, 303)
            .insertChild(253, 300, 0).setRoot(1).reset(1), 16);
        check(AlienReconcilerSupport.subtreeDepthCalls > fb0, "lazy exact fallback invoked");
        rec.validatePatch(bp().addChain(1, 253, false).addChain(300, 311, false).removeChild(303, 304)
            .insertChild(247, 300, 1).removeChild(247, 300).insertChild(252, 300, 1).setRoot(1).reset(1), 16);
        rec.validatePatch(bp().addChain(1, 253, false).addChain(300, 305, false).removeChild(301, 302)
            .create(310, VIEW_TEXT).create(311, VIEW_BUTTON).create(312, VIEW_IMAGE)
            .insertChild(301, 310, 0).insertChild(301, 311, 1).insertChild(300, 312, 1).insertChild(253, 300, 0).setRoot(1).reset(1), 16);
    }

    private static void testSubtreeHeightDepthAndScale() {
        AlienViewReconciler rec = new AlienViewReconciler(PROFILE_UI_V1);
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        testSubtreeDepthFallback(rec);

        apply(rec, backend, bp().addChain(1, 256, false).setRoot(1).reset(1));
        rej(rec, bp().create(257, 1).insertChild(256, 257, 0).inc(1, 2), "inc depth 257");
        apply(rec, backend, bp().removeChild(255, 256).create(257, 1).insertChild(255, 257, 0).inc(1, 2));

        apply(rec, backend, bp().addChain(1, 254, false).addChain(300, 303, false).insertChild(1, 300, 1).setRoot(1).reset(2));
        rej(rec, bp().removeChild(1, 300).insertChild(254, 300, 0).inc(2, 2), "reparent height-3 -> 258");
        apply(rec, backend, bp().removeChild(1, 300).insertChild(252, 300, 1).inc(2, 2));

        apply(rec, backend, bp().addChain(1, 3, false).setRoot(1).reset(3));
        check(rec.getCommittedNode(1).subtreeHeight == 2 && rec.getCommittedNode(2).subtreeHeight == 1
            && rec.getCommittedNode(3).subtreeHeight == 0, "init heights");
        rec.validatePatch(bp().addChain(40, 45, false).insertChild(3, 40, 0).inc(3, 2), 16);
        check(rec.getCommittedNode(1).subtreeHeight == 2 && rec.getCommittedNode(2).subtreeHeight == 1
            && rec.getCommittedNode(3).subtreeHeight == 0, "cow validate-only");
        rej(rec, bp().addChain(50, 55, false).insertChild(3, 50, 0).destroy(999999).inc(3, 2), "cow rollback");
        check(rec.getCommittedNode(1).subtreeHeight == 2 && rec.getCommittedNode(2).subtreeHeight == 1
            && rec.getCommittedNode(3).subtreeHeight == 0, "cow post-reject");

        apply(rec, backend, bp().create(1, 1).create(2, VIEW_TEXT).create(3, VIEW_TEXT).create(4, VIEW_TEXT)
            .insertChild(1, 2, 0).insertChild(1, 3, 1).insertChild(1, 4, 2).setRoot(1).reset(4));
        apply(rec, backend, bp().moveChild(1, 2, 2).inc(4, 2));
        List<Long> kids = rec.getCommittedNode(1).children;
        check(kids.size() == 3 && kids.get(0) == 3L && kids.get(1) == 4L && kids.get(2) == 2L, "moveChild -> [3,4,2]");
        rejectAll(rec, null, "childOps", bp().moveChild(1, 2, 3).inc(4, 3), bp().moveChild(2, 3, 0).inc(4, 3), bp().removeChild(2, 3).inc(4, 3));

        AmbpBuilder sb = bp().create(1, 1).create(2, 1);
        for (int j = 0; j < 2000; j++) sb.create(3 + j, VIEW_TEXT).insertChild(2, 3 + j, j);
        sb.insertChild(1, 2, 0);
        for (int k = 0; k < 500; k++) sb.removeChild(1, 2).insertChild(1, 2, 0);
        long sc0 = AlienReconcilerSupport.subtreeDepthCalls;
        rec.validatePatch(sb.setRoot(1).reset(5), 16);
        check(AlienReconcilerSupport.subtreeDepthCalls == sc0, "O(1) scale guard");
    }

    private static void testValidatePatchBytecodeSizeGuard() throws Exception {
        InputStream in = AlienViewReconciler.class.getResourceAsStream("AlienViewReconciler.class");
        check(in != null, "AlienViewReconciler.class readable");
        try {
            DataInputStream d = new DataInputStream(new BufferedInputStream(in));
            check(d.readInt() == 0xCAFEBABE, "classfile magic"); d.skipBytes(4);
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
        loadLibrary();
        testHttpsUrlAndJsonVectors();
        testReconcilerWave22b();
        testNativeViewPass1Validation();
        testSubtreeHeightDepthAndScale();
        testValidatePatchBytecodeSizeGuard();
        testLiveJniUiV1(Files.readAllBytes(Paths.get(args[0])));
        System.out.println("[PASS] AndroidUiV1Test: 15 https_url + 14 JSON + T*R*S + W22B/native/depth reconciler + live JNI AM_PROFILE_UI_V1/AM_SLAB_WIDGET");
    }
}
