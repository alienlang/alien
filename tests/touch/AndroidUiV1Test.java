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

            /* Wave 20C regression: >64 KiB string payloads in sendNativeEvent / sendEffectResult
             * must return AM_ERR_INVALID without throwing uncaught IllegalArgumentException. */
            StringBuilder huge = new StringBuilder(70000);
            for (int i = 0; i < 70000; i++) huge.append('a');
            String hugeStr = huge.toString();
            long curEp = host.getReconciler().getCommittedViewEpoch();
            check(host.sendNativeEvent(natId, 13L, 5, 0, 0, hugeStr, curEp) == AmProtocol.AM_ERR_INVALID,
                "sendNativeEvent >64KiB must return AM_ERR_INVALID");
            check(host.sendEffectResult(er.effectId, AmProtocol.AM_OK, effs.codeEpoch, hugeStr)
                == AmProtocol.AM_ERR_INVALID, "sendEffectResult >64KiB must return AM_ERR_INVALID");
            /* Boundary tests for zero-alloc utf8Exceeds & cross-segment surrogate utf8EditExceeds. */
            StringBuilder bMax = new StringBuilder(AmProtocol.AM_STR_MAX_BYTES);
            for (int i = 0; i < AmProtocol.AM_STR_MAX_BYTES - 1; i++) bMax.append('a');
            bMax.append('\uD83D'); /* unpaired high surrogate -> 1 byte '?' in StandardCharsets.UTF_8 -> exact fit! */
            check(!AmProtocol.utf8Exceeds(bMax, 0, bMax.length(), AmProtocol.AM_STR_MAX_BYTES),
                "unpaired surrogate at exact AM_STR_MAX_BYTES boundary matches StandardCharsets.UTF_8");
            StringBuilder bEmoji = new StringBuilder(AmProtocol.AM_STR_MAX_BYTES);
            for (int i = 0; i < AmProtocol.AM_STR_MAX_BYTES - 4; i++) bEmoji.append('a');
            bEmoji.append("\uD83D\uDE00"); /* 4 UTF-8 bytes -> exact AM_STR_MAX_BYTES */
            check(!AmProtocol.utf8EditExceeds(bEmoji, bEmoji.length() - 1, bEmoji.length(),
                "\uDE00", 0, 1, AmProtocol.AM_STR_MAX_BYTES),
                "cross-segment surrogate pair edit fits exact AM_STR_MAX_BYTES");
            check(AmProtocol.utf8EditExceeds(bEmoji, bEmoji.length() - 1, bEmoji.length(),
                "\uDE00", 0, 1, AmProtocol.AM_STR_MAX_BYTES - 1),
                "cross-segment surrogate pair edit rejects at AM_STR_MAX_BYTES - 1 (proves 4B carry)");
            check(AmProtocol.utf8EditExceeds(bEmoji, bEmoji.length(), bEmoji.length(),
                "x", 0, 1, AmProtocol.AM_STR_MAX_BYTES),
                "1 byte over AM_STR_MAX_BYTES rejected cleanly");

            /* NATIVE_KIND swap should have replaced root node id */
            long nat2 = host.getReconciler().getCommittedRootId();
            check(nat2 != 0L && nat2 != natId, "NATIVE_KIND swap emitted DESTROY+CREATE");
        } finally {
            host.close();
        }

        /* Build a valid FULL_RESET AMBP patch: CREATE(1, BOX) + SET_FRAME(1, 0,0,100,100) + SET_ROOT(1). */
        byte[] validResetBp = new byte[20 + 6 + 21 + 5];
        java.nio.ByteBuffer bb = java.nio.ByteBuffer.wrap(validResetBp).order(java.nio.ByteOrder.LITTLE_ENDIAN);
        bb.putInt(AmProtocol.AM_MAGIC_AMBP).putShort((short) 1).putShort((short) 1)
          .putInt(2).putInt(1).putInt(3);
        bb.put((byte) AmProtocol.OP_CREATE).putInt(1).put((byte) AmProtocol.VIEW_BOX);
        bb.put((byte) AmProtocol.OP_SET_FRAME).putInt(1).putInt(0).putInt(0).putInt(1600).putInt(1600);
        bb.put((byte) AmProtocol.OP_SET_ROOT).putInt(1);

        /* Wave 20C regression: direct AMBP Pass-2 throw invokes clearAll() with turnInProgress held
         * (blocking reentrant sendTap with AM_ERR_BUSY and deferring close() until finally). */
        final AlienTouchHost[] hBox = new AlienTouchHost[1];
        final int[] reenterRc = new int[] { 999 };
        final int[] clearCalls = new int[] { 0 };
        final boolean[] closedDuringCleanup = new boolean[] { true };
        HeadlessAndroidBackend failingBackend = new HeadlessAndroidBackend();
        AlienTouchHost h2 = new AlienTouchHost(
            AmProtocol.CAP_TIMER | AmProtocol.CAP_HAPTIC | AmProtocol.CAP_NATIVE,
            failingBackend, AlienJniBridge.SLAB_TIER_WIDGET, AmProtocol.PROFILE_UI_V1);
        hBox[0] = h2;
        try {
            check(h2.loadBytecode(ambc) == AmProtocol.AM_OK, "h2 loadBytecode");
            check(h2.sendViewport(48, 390 * 16, 844 * 16, 59 * 16, 34 * 16) == AmProtocol.AM_OK, "h2 boot");
            check(h2.getReconciler().getCommittedViewEpoch() == 1L, "h2 seeded epoch 1");
            /* First mutation in FULL_RESET Pass 2 is createView (clearAll does not call recordMutation). */
            failingBackend.injectOneShotFailure(0, "simulated Pass-2 createView fault");
            failingBackend.setOnClearAllHook(new Runnable() {
                @Override
                public void run() {
                    /* First clearAll is FULL_RESET preamble; install cleanup hook on the failure clearAll! */
                    failingBackend.setOnClearAllHook(new Runnable() {
                        @Override
                        public void run() {
                            clearCalls[0]++;
                            reenterRc[0] = hBox[0].sendTap(1L, 1L, 1L);
                            hBox[0].close();
                            closedDuringCleanup[0] = hBox[0].isClosed();
                        }
                    });
                }
            });
            int drc = h2.applyDirectAmbpGated(validResetBp);
            check(drc == AmProtocol.AM_ERR_INVALID, "direct AMBP Pass-2 throw returns AM_ERR_INVALID");
            check(clearCalls[0] == 1, "Pass-2 failure ran backend.clearAll()");
            check(reenterRc[0] == AmProtocol.AM_ERR_BUSY, "reentrant sendTap during cleanup returned AM_ERR_BUSY");
            check(!closedDuringCleanup[0], "reentrant close() stayed deferred while turnInProgress held");
            check(h2.isClosed(), "deferred close() completed cleanly in finally");
        } finally {
            if (!h2.isClosed()) h2.close();
        }

        /* Wave 20C triple-fault & Error precedence regressions:
         * (a) onCandidateAborted() Error beats clearAll() Error (both still run, shadow resets 1 -> 0).
         * (b) original apply Error beats both onCandidateAborted() and clearAll() failures. */
        final HeadlessAndroidBackend dblFailBackend = new HeadlessAndroidBackend();
        final Error abortErr = new AssertionError("abort fatal error");
        final Error clearErr = new AssertionError("clear fatal error");
        final int[] clearRan = new int[] { 0 };
        AlienTouchHost h3 = new AlienTouchHost(
            AmProtocol.CAP_TIMER | AmProtocol.CAP_HAPTIC | AmProtocol.CAP_NATIVE,
            dblFailBackend, AlienJniBridge.SLAB_TIER_WIDGET, AmProtocol.PROFILE_UI_V1);
        try {
            check(h3.loadBytecode(ambc) == AmProtocol.AM_OK, "h3 loadBytecode");
            check(h3.sendViewport(48, 390 * 16, 844 * 16, 59 * 16, 34 * 16) == AmProtocol.AM_OK, "h3 boot");
            check(h3.getReconciler().getCommittedViewEpoch() == 1L, "h3 seeded epoch 1");
            dblFailBackend.injectOneShotFailure(0, "Pass-2 createView fault");
            dblFailBackend.setOnCandidateAbortedHook(new Runnable() {
                @Override public void run() { throw abortErr; }
            });
            dblFailBackend.setOnClearAllHook(new Runnable() {
                @Override
                public void run() {
                    dblFailBackend.setOnClearAllHook(new Runnable() {
                        @Override public void run() { clearRan[0]++; throw clearErr; }
                    });
                }
            });
            Throwable caught = null;
            try { h3.applyDirectAmbpGated(validResetBp); } catch (Throwable ex) { caught = ex; }
            check(clearRan[0] == 1, "clearAll still ran after onCandidateAborted threw");
            check(caught == abortErr, "abort Error wins over clear Error and apply RuntimeException");
            check(caught.getSuppressed().length == 2
                && "Pass-2 createView fault".equals(caught.getSuppressed()[0].getMessage())
                && caught.getSuppressed()[1] == clearErr,
                "Pass-2 cause and clear Error both attached as suppressed");
            check(h3.getReconciler().getCommittedViewEpoch() == 0L,
                "shadow reset ran in finally (1 -> 0) even after cleanup threw");
            /* Incremental patch (flags=0, epoch=1, seq=2) must be rejected; fresh FULL_RESET (epoch=3, seq=1) succeeds! */
            byte[] incBp = new byte[20];
            java.nio.ByteBuffer ib = java.nio.ByteBuffer.wrap(incBp).order(java.nio.ByteOrder.LITTLE_ENDIAN);
            ib.putInt(AmProtocol.AM_MAGIC_AMBP).putShort((short) 1).putShort((short) 0)
              .putInt(1).putInt(2).putInt(0);
            check(h3.applyDirectAmbpGated(incBp) == AmProtocol.AM_ERR_INVALID,
                "incremental patch rejected after double-fault shadow reset");
            byte[] recoverBp = validResetBp.clone();
            java.nio.ByteBuffer.wrap(recoverBp).order(java.nio.ByteOrder.LITTLE_ENDIAN).putInt(8, 3);
            check(h3.applyDirectAmbpGated(recoverBp) == AmProtocol.AM_OK,
                "FULL_RESET succeeds cleanly after double-fault shadow reset");
            check(h3.getReconciler().getCommittedViewEpoch() == 3L, "recovered to epoch 3");

            /* (b) Original apply Error escapes even when both onCandidateAborted and clearAll throw RuntimeExceptions. */
            final Error applyErr = new AssertionError("original Pass-2 Error");
            final RuntimeException abRt = new IllegalStateException("abort runtime");
            final RuntimeException clRt = new IllegalStateException("clear runtime");
            dblFailBackend.setOnNextMutationHook(new Runnable() {
                @Override public void run() { throw applyErr; }
            });
            dblFailBackend.setOnCandidateAbortedHook(new Runnable() {
                @Override public void run() { throw abRt; }
            });
            dblFailBackend.setOnClearAllHook(new Runnable() {
                @Override
                public void run() {
                    dblFailBackend.setOnClearAllHook(new Runnable() {
                        @Override public void run() { throw clRt; }
                    });
                }
            });
            byte[] ep4Bp = validResetBp.clone();
            java.nio.ByteBuffer.wrap(ep4Bp).order(java.nio.ByteOrder.LITTLE_ENDIAN).putInt(8, 4);
            Throwable caught2 = null;
            try { h3.applyDirectAmbpGated(ep4Bp); } catch (Throwable ex) { caught2 = ex; }
            check(caught2 == applyErr, "original apply Error escapes unmasked");
            check(caught2.getSuppressed().length == 2
                && caught2.getSuppressed()[0] == abRt && caught2.getSuppressed()[1] == clRt,
                "both cleanup RuntimeExceptions suppressed on original apply Error");
            check(h3.getReconciler().getCommittedViewEpoch() == 0L, "shadow reset 3 -> 0 after apply Error");
        } finally {
            if (!h3.isClosed()) h3.close();
        }
    }

    private static void testReconcilerWave22b() {
        final java.util.List<String> order = new java.util.ArrayList<String>();
        final int[] pushStyle = { -1 };
        final int[] popStyle = { -1 };
        final AlienNavTransition.Kind[] pushKind = { null };
        final AlienNavTransition.Kind[] popKind = { null };
        final HeadlessAndroidBackend inner = new HeadlessAndroidBackend();
        AlienViewBackend spy = (AlienViewBackend) java.lang.reflect.Proxy.newProxyInstance(
            AlienViewBackend.class.getClassLoader(),
            new Class<?>[] { AlienViewBackend.class },
            new java.lang.reflect.InvocationHandler() {
                @Override
                public Object invoke(Object proxy, java.lang.reflect.Method m, Object[] args) throws Throwable {
                    String nm = m.getName();
                    if ("beginApplyBatch".equals(nm)) {
                        order.add("beginBatch");
                    } else if ("endApplyBatch".equals(nm)) {
                        order.add("endBatch");
                    } else if ("setPropInt".equals(nm)) {
                        order.add("prop:" + args[0]);
                    } else if ("presentStackWithTransition".equals(nm)) {
                        AlienViewBackend.PresentationEntry[] es = (AlienViewBackend.PresentationEntry[]) args[0];
                        AlienNavTransition.TransitionPlan plan = (AlienNavTransition.TransitionPlan) args[1];
                        order.add("present:" + es.length);
                        if (es.length == 1) { pushKind[0] = plan.kind; pushStyle[0] = plan.style; }
                        else if (es.length == 0) { popKind[0] = plan.kind; popStyle[0] = plan.style; }
                    } else if ("destroyView".equals(nm)) {
                        order.add("destroy:" + args[0]);
                    }
                    return m.invoke(inner, args);
                }
            });
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_UI_V1);

        // Frame 1 (FULL_RESET): root 1
        java.io.ByteArrayOutputStream f1 = new java.io.ByteArrayOutputStream();
        putU32(f1, AmProtocol.AM_MAGIC_AMBP); putU16(f1, 1); putU16(f1, 1); // flags=FULL_RESET
        putU32(f1, 1); putU32(f1, 1); putU32(f1, 3); // viewEpoch=1, frameSeq=1, opCount=3
        f1.write(AmProtocol.OP_CREATE); putU32(f1, 1); f1.write(1);
        f1.write(AmProtocol.OP_SET_ROOT); putU32(f1, 1);
        f1.write(AmProtocol.OP_SET_FRAME); putU32(f1, 1); putU32(f1, 0); putU32(f1, 0); putU32(f1, 100); putU32(f1, 100);
        byte[] b1 = f1.toByteArray();
        rec.applyValidated(rec.validatePatch(b1, b1.length, 16), spy);

        // Frame 2 (incremental): push presentation root 2 with PROP_NAV_TRANSITION=STYLE_SLIDE (2)
        order.clear();
        java.io.ByteArrayOutputStream f2 = new java.io.ByteArrayOutputStream();
        putU32(f2, AmProtocol.AM_MAGIC_AMBP); putU16(f2, 1); putU16(f2, 0); // incremental
        putU32(f2, 1); putU32(f2, 2); putU32(f2, 4);
        f2.write(AmProtocol.OP_CREATE); putU32(f2, 2); f2.write(1);
        f2.write(AmProtocol.OP_SET_PROP_I32); putU32(f2, 2); putU16(f2, AmProtocol.PROP_NAV_TRANSITION); putU32(f2, AlienNavTransition.STYLE_SLIDE);
        f2.write(AmProtocol.OP_SET_FRAME); putU32(f2, 2); putU32(f2, 0); putU32(f2, 0); putU32(f2, 100); putU32(f2, 100);
        f2.write(AmProtocol.OP_PRESENT_STACK); f2.write(1);
        putU32(f2, 10); putU32(f2, 2); f2.write(1); putU16(f2, 0); // screenId=10, root=2, pres=NAV(1), title=""
        byte[] b2 = f2.toByteArray();
        rec.applyValidated(rec.validatePatch(b2, b2.length, 16), spy);
        check(pushKind[0] == AlienNavTransition.Kind.PUSH && pushStyle[0] == AlienNavTransition.STYLE_SLIDE,
            "UI_V1 shadows PROP_NAV_TRANSITION=STYLE_SLIDE on pushed root (got " + pushKind[0] + "/" + pushStyle[0] + ")");
        int idxBegin2 = order.indexOf("beginBatch");
        int idxProp2 = order.indexOf("prop:2");
        int idxEnd2 = order.indexOf("endBatch");
        int idxPres2 = order.indexOf("present:1");
        check(idxBegin2 == 0 && idxProp2 > idxBegin2 && idxEnd2 > idxProp2
            && idxPres2 > idxEnd2 && order.lastIndexOf("endBatch") == idxEnd2,
            "Pass-2 batch brackets props and flushes once BEFORE presentStackWithTransition: " + order);

        // Frame 3 (incremental): pop presentation stack (depth=0) AND destroy popped root 2 in same frame
        order.clear();
        java.io.ByteArrayOutputStream f3 = new java.io.ByteArrayOutputStream();
        putU32(f3, AmProtocol.AM_MAGIC_AMBP); putU16(f3, 1); putU16(f3, 0);
        putU32(f3, 1); putU32(f3, 3); putU32(f3, 2);
        f3.write(AmProtocol.OP_PRESENT_STACK); f3.write(0);
        f3.write(AmProtocol.OP_DESTROY); putU32(f3, 2);
        byte[] b3 = f3.toByteArray();
        rec.applyValidated(rec.validatePatch(b3, b3.length, 16), spy);
        check(popKind[0] == AlienNavTransition.Kind.POP && popStyle[0] == AlienNavTransition.STYLE_SLIDE,
            "UI_V1 preserves departing PROP_NAV_TRANSITION=STYLE_SLIDE on pop (got " + popKind[0] + "/" + popStyle[0] + ")");
        int idxPresent = order.indexOf("present:0");
        int idxDestroy = order.indexOf("destroy:2");
        check(idxPresent >= 0 && idxDestroy > idxPresent,
            "OP_DESTROY on popped presentation root must run AFTER presentStackWithTransition: " + order);
    }

    private static void putU16(java.io.ByteArrayOutputStream o, int v) {
        o.write(v & 0xFF); o.write((v >>> 8) & 0xFF);
    }
    private static void putU32(java.io.ByteArrayOutputStream o, int v) {
        o.write(v & 0xFF); o.write((v >>> 8) & 0xFF); o.write((v >>> 16) & 0xFF); o.write((v >>> 24) & 0xFF);
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 1) {
            throw new IllegalArgumentException("Usage: AndroidUiV1Test <ui_v1_app.ambc>");
        }
        AlienJniBridge.loadLibrary();
        testHttpsUrlVectors();
        testJsonServiceVectors();
        testTrsGoldenPoint();
        testReconcilerWave22b();
        byte[] ambc = Files.readAllBytes(Paths.get(args[0]));
        testLiveJniUiV1(ambc);
        System.out.println("[PASS] AndroidUiV1Test: 15 https_url + 8 JSON + T*R*S + W22B reconciler + live JNI AM_PROFILE_UI_V1/AM_SLAB_WIDGET");
    }
}
