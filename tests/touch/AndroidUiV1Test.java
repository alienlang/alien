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
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"title\":\"Hi \uD83D\uDC7D\",\"text\":\"Hello \uD83D\uDD25\"}", a) == AmProtocol.AM_OK
            && a.title.codePointAt(3) == 0x1F47D && a.text.codePointAt(6) == 0x1F525,
            "literal_utf16_surrogate_pair_emoji_share");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard",
            "{\"text\":\"\uD83D\uDE00\"}", a) == AmProtocol.AM_OK
            && a.text.codePointAt(0) == 0x1F600,
            "literal_utf16_surrogate_pair_emoji_clipboard");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD83D\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "literal_lone_high_surrogate_end");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD83Dx\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "literal_lone_high_surrogate_followed_by_ascii");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDC7D\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "literal_lone_low_surrogate");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDC7D\uD83D\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "literal_reversed_surrogates");
        // Surrogate-pair boundary and lone/malformed edge cases
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD83D", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "unterminated_trailing_high_surrogate");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD83D\uE000\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "high_surrogate_followed_by_pua");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD83D\uFFFD\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "high_surrogate_followed_by_replacement");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD83D\uD83D\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "high_plus_high_surrogate");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD83D" + "\\uDD25\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "literal_high_plus_escaped_low");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDC00\uDC00\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "low_plus_low_surrogate");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDC00\uDFFF\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "low_min_plus_low_max_surrogate");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD800\uDC00\"}", a) == AmProtocol.AM_OK && a.text.codePointAt(0) == 0x10000,
            "surrogate_corner_U10000");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD800\uDFFF\"}", a) == AmProtocol.AM_OK && a.text.codePointAt(0) == 0x103FF,
            "surrogate_corner_U103FF");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDBFF\uDC00\"}", a) == AmProtocol.AM_OK && a.text.codePointAt(0) == 0x10FC00,
            "surrogate_corner_U10FC00");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDBFF\uDFFF\"}", a) == AmProtocol.AM_OK && a.text.codePointAt(0) == 0x10FFFF,
            "surrogate_corner_U10FFFF");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDC00\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "lone_low_DC00");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDFFF\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "lone_low_DFFF");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uD800\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "lone_high_D800");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\uDBFF\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "lone_high_DBFF");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\"\u001F\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "control_char_0x1F_reject");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"text\":\" \"}", a) == AmProtocol.AM_OK && " ".equals(a.text),
            "space_0x20_accept");

        StringBuilder e30 = new StringBuilder(60);
        for (int i = 0; i < 30; i++) e30.append("\uD83D\uDD25");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"title\":\"" + e30 + "\",\"text\":\"x\"}", a) == AmProtocol.AM_OK && a.title.length() == 60,
            "share_title_30_emoji_120B_ok");
        check(AlienNativeRegistries.validateServiceJson("native.share",
            "{\"title\":\"" + e30 + "\uD83D\uDD25\",\"text\":\"x\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "share_title_31_emoji_124B_reject");
        StringBuilder e1950 = new StringBuilder(3900);
        for (int i = 0; i < 1950; i++) e1950.append("\uD83D\uDD25");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard",
            "{\"text\":\"" + e1950 + "\"}", a) == AmProtocol.AM_OK && a.text.length() == 3900,
            "clipboard_1950_emoji_7800B_ok");
        check(AlienNativeRegistries.validateServiceJson("native.clipboard",
            "{\"text\":\"" + e1950 + "a\"}", a) == AmProtocol.AM_ERR_DISPATCH_FAILED,
            "clipboard_1950_emoji_plus_1B_reject");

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

    private static byte[] makeAmbp(int flags, int epoch, int seq, int opCount, byte[] body) {
        java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream(20 + body.length);
        putU32(o, AmProtocol.AM_MAGIC_AMBP);
        putU16(o, 1);
        putU16(o, flags);
        putU32(o, epoch);
        putU32(o, seq);
        putU32(o, opCount);
        o.write(body, 0, body.length);
        return o.toByteArray();
    }

    private static void emitCreate(java.io.ByteArrayOutputStream o, int id, int kind) {
        o.write(AmProtocol.OP_CREATE); putU32(o, id); o.write(kind);
    }

    private static void emitSetRoot(java.io.ByteArrayOutputStream o, int id) {
        o.write(AmProtocol.OP_SET_ROOT); putU32(o, id);
    }

    private static void emitInsert(java.io.ByteArrayOutputStream o, int p, int c, int idx) {
        o.write(AmProtocol.OP_INSERT_CHILD); putU32(o, p); putU32(o, c); putU32(o, idx);
    }

    private static void emitRemove(java.io.ByteArrayOutputStream o, int p, int c) {
        o.write(AmProtocol.OP_REMOVE_CHILD); putU32(o, p); putU32(o, c);
    }

    private static void emitMove(java.io.ByteArrayOutputStream o, int p, int c, int targetIdx) {
        o.write(AmProtocol.OP_MOVE_CHILD); putU32(o, p); putU32(o, c); putU32(o, targetIdx);
    }

    private static void emitDestroy(java.io.ByteArrayOutputStream o, int id) {
        o.write(AmProtocol.OP_DESTROY); putU32(o, id);
    }

    private static void emitSetStr(java.io.ByteArrayOutputStream o, int id, int prop, String s) {
        byte[] bs = s.getBytes(java.nio.charset.StandardCharsets.UTF_8);
        o.write(AmProtocol.OP_SET_PROP_STR); putU32(o, id); putU16(o, prop); putU16(o, bs.length);
        o.write(bs, 0, bs.length);
    }

    private static void emitUnset(java.io.ByteArrayOutputStream o, int id, int prop) {
        o.write(AmProtocol.OP_UNSET_PROP); putU32(o, id); putU16(o, prop);
    }

    private static void expectPatchReject(AlienViewReconciler rec, byte[] patch, String label) {
        try {
            rec.validatePatch(patch, patch.length, 16);
            throw new AssertionError("AndroidUiV1Test FAIL: expected rejection for " + label);
        } catch (AlienViewReconciler.PatchValidationException expected) {
            // expected
        }
    }

    private static void testNativeViewPass1Validation() {
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_UI_V1);
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();

        // Missing PROP_NATIVE_KIND on live VIEW_NATIVE must fail Pass 1
        java.io.ByteArrayOutputStream b = new java.io.ByteArrayOutputStream();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 2, b.toByteArray()),
            "VIEW_NATIVE without PROP_NATIVE_KIND");

        // PROP_NATIVE_KIND on non-VIEW_NATIVE must fail
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_BOX);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 3, b.toByteArray()),
            "PROP_NATIVE_KIND on VIEW_BOX");

        // Invalid PROP_NATIVE_KIND spellings (empty, >64, uppercase, slash, colon, backtick, brace, NUL) must fail
        StringBuilder k65 = new StringBuilder(65);
        for (int i = 0; i < 65; i++) k65.append('a');
        String[] badKinds = { "", k65.toString(), "Map", "../evil", "a/b", "a:b", "a`b", "a{b", "a\0b", "a b" };
        for (String bk : badKinds) {
            b.reset();
            emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
            emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, bk);
            emitSetRoot(b, 1);
            expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 3, b.toByteArray()),
                "invalid PROP_NATIVE_KIND: " + bk);
        }
        // Boundary valid kinds ('z', '9', '0', 'a', '.', '_', '-') and isValidAsciiId guard checks
        check(!AmProtocol.isValidAsciiId(null, AmProtocol.AM_NATIVE_KIND_MAX_BYTES), "null ascii id rejected");
        check(!AmProtocol.isValidAsciiId("a", 0), "maxLen 0 rejected");
        check(!AmProtocol.isValidAsciiId("a", -1), "maxLen -1 rejected");
        String[] okKinds = { "z", "a9", "0", ".", "_", "-", "az09._-" };
        for (String okk : okKinds) {
            b.reset();
            emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
            emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, okk);
            emitSetRoot(b, 1);
            byte[] pOkKind = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 3, b.toByteArray());
            rec.validatePatch(pOkKind, pOkKind.length, 16);
        }

        // Mutating immutable PROP_NATIVE_KIND in same patch must fail
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "video");
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 4, b.toByteArray()),
            "mutating PROP_NATIVE_KIND in same patch");

        // PROP_NATIVE_CONFIG on non-VIEW_NATIVE, with NUL, or >8192 UTF-8 bytes must fail
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_BOX);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_CONFIG, "{}");
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 3, b.toByteArray()),
            "PROP_NATIVE_CONFIG on VIEW_BOX");

        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_CONFIG, "a\0b");
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 4, b.toByteArray()),
            "PROP_NATIVE_CONFIG with mid NUL");

        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_CONFIG, "\0{}");
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 4, b.toByteArray()),
            "PROP_NATIVE_CONFIG with leading NUL at index 0");

        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_CONFIG, "{}\0");
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 4, b.toByteArray()),
            "PROP_NATIVE_CONFIG with trailing NUL");

        // OP_UNSET_PROP of PROP_NATIVE_KIND on non-VIEW_NATIVE (VIEW_BOX) must fail
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_BOX);
        emitUnset(b, 1, AmProtocol.PROP_NATIVE_KIND);
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 3, b.toByteArray()),
            "OP_UNSET_PROP PROP_NATIVE_KIND on VIEW_BOX");

        // OP_UNSET_PROP of PROP_NATIVE_CONFIG on VIEW_BOX is allowed (matching C11/Web)
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_BOX);
        emitUnset(b, 1, AmProtocol.PROP_NATIVE_CONFIG);
        emitSetRoot(b, 1);
        byte[] okUnsetCfgBox = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 3, b.toByteArray());
        rec.validatePatch(okUnsetCfgBox, okUnsetCfgBox.length, 16);

        // FULL_RESET: VIEW_NATIVE destroyed and id re-created as VIEW_BOX must succeed
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitDestroy(b, 1);
        emitCreate(b, 1, AmProtocol.VIEW_BOX);
        emitSetRoot(b, 1);
        byte[] okRecreateAsBox = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 4, b.toByteArray());
        rec.validatePatch(okRecreateAsBox, okRecreateAsBox.length, 16);

        // FULL_RESET: VIEW_NATIVE destroyed and id re-created as VIEW_NATIVE with different kind must succeed
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitDestroy(b, 1);
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "video");
        emitSetRoot(b, 1);
        byte[] okRecreateDiffKind = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 6, b.toByteArray());
        rec.validatePatch(okRecreateDiffKind, okRecreateDiffKind.length, 16);

        // 2048 4-byte emojis = 8192 UTF-8 bytes (exact cap -> OK); +1 byte = 8193 -> reject
        StringBuilder emojis = new StringBuilder(4098);
        for (int i = 0; i < 2048; i++) emojis.append("\uD83D\uDE00");
        String cfg8192 = emojis.toString();
        String cfg8193 = cfg8192 + "x";

        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_CONFIG, cfg8193);
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 4, b.toByteArray()),
            "PROP_NATIVE_CONFIG 8193 UTF-8 bytes");

        // Valid 64-byte kind + 8192-byte multi-byte config + idempotent kind repeat + ephemeral destroyed native node
        StringBuilder k64 = new StringBuilder(64);
        for (int i = 0; i < 64; i++) k64.append("a0._-".charAt(i % 5));
        String kind64 = k64.toString();
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, kind64);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, kind64);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_CONFIG, cfg8192);
        emitCreate(b, 2, AmProtocol.VIEW_NATIVE);
        emitDestroy(b, 2);
        emitSetRoot(b, 1);
        byte[] okFull = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 7, b.toByteArray());
        rec.applyValidated(rec.validatePatch(okFull, okFull.length, 16), backend);

        // Incremental mutation of PROP_NATIVE_KIND (both direct and after ShadowNode.copy via OP_SET_FRAME) must fail
        check(!AmProtocol.isValidAsciiId("", AmProtocol.AM_NATIVE_KIND_MAX_BYTES), "empty ascii id rejected");
        b.reset();
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "other.kind");
        expectPatchReject(rec, makeAmbp(0, 1, 2, 1, b.toByteArray()),
            "incremental mutate PROP_NATIVE_KIND");

        b.reset();
        b.write(AmProtocol.OP_SET_FRAME); putU32(b, 1); putU32(b, 0); putU32(b, 0); putU32(b, 32); putU32(b, 32);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "other.kind");
        expectPatchReject(rec, makeAmbp(0, 1, 2, 2, b.toByteArray()),
            "incremental mutate PROP_NATIVE_KIND after staging copy");

        b.reset();
        emitUnset(b, 1, AmProtocol.PROP_NATIVE_KIND);
        expectPatchReject(rec, makeAmbp(0, 1, 2, 1, b.toByteArray()),
            "incremental unset PROP_NATIVE_KIND");

        // Incremental idempotent PROP_NATIVE_KIND repeat + unset PROP_NATIVE_CONFIG must succeed
        b.reset();
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, kind64);
        emitUnset(b, 1, AmProtocol.PROP_NATIVE_CONFIG);
        byte[] okInc = makeAmbp(0, 1, 2, 2, b.toByteArray());
        rec.applyValidated(rec.validatePatch(okInc, okInc.length, 16), backend);

        // FULL_RESET reusing id 1: create+set kind, destroy, recreate without kind must fail
        b.reset();
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetStr(b, 1, AmProtocol.PROP_NATIVE_KIND, "map");
        emitDestroy(b, 1);
        emitCreate(b, 1, AmProtocol.VIEW_NATIVE);
        emitSetRoot(b, 1);
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1, 5, b.toByteArray()),
            "FULL_RESET destroy and recreate VIEW_NATIVE without kind");
    }

    private static void testSubtreeHeightDepthAndScale() {
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_UI_V1);
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();

        // 1. No-early-stop propagation counterexample (B -> M -> A):
        //    A has stale height 10 (exact 1), M has stale height 11 (exact 2) under B;
        //    B is refreshed by exact fallback to 3 (while M stays stale 11);
        //    inserting height-5 chain under A has candH=6 at A, candH=7 <= M(11) at M (hits else branch),
        //    candH=8 > B(3) at B -> trueHeight(B)=8; attaching B at depth 249 gives 258 -> MUST reject!
        java.io.ByteArrayOutputStream b = new java.io.ByteArrayOutputStream();
        int ops = 0;
        emitCreate(b, 1, AmProtocol.VIEW_BOX); ops++; // A
        emitCreate(b, 2, AmProtocol.VIEW_BOX); ops++; // B
        emitCreate(b, 3, AmProtocol.VIEW_BOX); ops++; // M
        for (int i = 101; i <= 110; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        emitInsert(b, 1, 101, 0); ops++;
        for (int i = 101; i < 110; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitInsert(b, 3, 1, 0); ops++; // M -> A (M.h = 11)
        emitInsert(b, 2, 3, 0); ops++; // B -> M (B.h = 12)
        emitRemove(b, 101, 102); ops++; // shrink: exact A=1, M=2, B=3; stale A=10, M=11, B=12
        for (int i = 1001; i <= 1249; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1001; i < 1249; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        // Attach B under 1249 (depth 249): 250 + 12 > 256 -> exact fallback refreshes B.h = 3 (250+3=253 OK!)
        emitInsert(b, 1249, 2, 0); ops++;
        emitRemove(b, 1249, 2); ops++;
        for (int i = 2001; i <= 2006; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 2001; i < 2006; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitInsert(b, 1, 2001, 0); ops++; // candH: A=6, M=7 (<= stale 11 -> else branch!), B=8 (> 3 -> updated!)
        emitInsert(b, 1249, 2, 0); ops++; // 250 + 8 = 258 > 256 -> MUST reject!
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray()),
            "no-early-stop stale-height depth 258");

        // 1b. Exact fallback acceptance at exact depth 256 (stale height > 256, exact depth == 256 -> MUST accept!)
        //     and bottom-up parent.subtreeHeight update check (single-level parent receives height-3 child):
        b.reset();
        ops = 0;
        for (int i = 1; i <= 253; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 253; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        // Build chain 300..305 (height 5) bottom-up, shrink to height 2 (300->301->302, stale 300.h = 5),
        // then attach 300 under 253 (ancestorDepth=254): 254 + stale(5) = 259 > 256 -> exact fallback sees 2 -> 254 + 2 = 256 OK!
        for (int i = 300; i <= 305; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 304; i >= 300; i--) { emitInsert(b, i, i + 1, 0); ops++; }
        emitRemove(b, 302, 303); ops++;
        emitInsert(b, 253, 300, 0); ops++;
        emitSetRoot(b, 1); ops++;
        byte[] pExact256Fallback = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray());
        long fallbackBefore = AlienReconcilerSupport.subtreeDepthCalls;
        rec.validatePatch(pExact256Fallback, pExact256Fallback.length, 16);
        check(AlienReconcilerSupport.subtreeDepthCalls > fallbackBefore,
            "lazy exact fallback must invoke subtreeDepth() when stale bound exceeds 256");

        // 1b2. Lazy-store soundness pin: X has real height 3 plus a cut stale branch (stale bound 11).
        //      Attaching X under 247 (ancestorDepth 248) forces exact refresh (248+11=259 > 256 -> exact 3, 248+3=251 OK)
        //      and MUST store exact height 3 on X (not exact-1 or 0). Detaching X and re-attaching under 253
        //      (ancestorDepth 254, 254+3=257) MUST reject; under 252 (ancestorDepth 253, 253+3=256) MUST accept!
        b.reset();
        ops = 0;
        for (int i = 1; i <= 253; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 253; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        for (int i = 300; i <= 311; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 300; i < 311; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitRemove(b, 303, 304); ops++; // X=300: real height 3 (300->301->302->303), stale bound 11
        emitInsert(b, 247, 300, 1); ops++; // 248 + 11 = 259 > 256 -> lazy refresh stores 300.subtreeHeight = 3
        emitRemove(b, 247, 300); ops++;
        emitInsert(b, 253, 300, 0); ops++; // 254 + 3 = 257 > 256 -> MUST reject!
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray()),
            "lazy-store soundness depth 257 after refresh");

        b.reset();
        ops = 0;
        for (int i = 1; i <= 253; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 253; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        for (int i = 300; i <= 311; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 300; i < 311; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitRemove(b, 303, 304); ops++;
        emitInsert(b, 247, 300, 1); ops++;
        emitRemove(b, 247, 300); ops++;
        emitInsert(b, 252, 300, 1); ops++; // 253 + 3 = 256 <= 256 -> MUST accept!
        emitSetRoot(b, 1); ops++;
        byte[] pLazy256Ok = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray());
        rec.validatePatch(pLazy256Ok, pLazy256Ok.length, 16);

        // 1b3. Lazy refresh over subtree containing non-container leaves (VIEW_TEXT/BUTTON/IMAGE where childrenRaw == null)
        b.reset();
        ops = 0;
        for (int i = 1; i <= 253; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 253; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        for (int i = 300; i <= 305; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 300; i < 305; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitRemove(b, 301, 302); ops++; // 300->301 (height 1, stale bound 5)
        emitCreate(b, 310, AmProtocol.VIEW_TEXT); ops++;
        emitCreate(b, 311, AmProtocol.VIEW_BUTTON); ops++;
        emitCreate(b, 312, AmProtocol.VIEW_IMAGE); ops++;
        emitInsert(b, 301, 310, 0); ops++; // exact height of 300 = 2 with non-container leaves
        emitInsert(b, 301, 311, 1); ops++;
        emitInsert(b, 300, 312, 1); ops++;
        emitInsert(b, 253, 300, 0); ops++; // 254 + stale(5) > 256 -> refresh walks leaves -> 254 + 2 = 256 OK!
        emitSetRoot(b, 1); ops++;
        byte[] pRefreshLeaves = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray());
        rec.validatePatch(pRefreshLeaves, pRefreshLeaves.length, 16);

        // 1b4. subtreeDepth() must inspect ALL children (not just child index 0):
        //      child 0 of 300 is a leaf (height 0); child 1 is a height-4 chain -> real height of 300 is 5.
        b.reset();
        ops = 0;
        for (int i = 1; i <= 251; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 251; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitCreate(b, 300, AmProtocol.VIEW_BOX); ops++;
        emitCreate(b, 301, AmProtocol.VIEW_TEXT); ops++;
        emitInsert(b, 300, 301, 0); ops++; // child 0: shallow leaf
        for (int i = 310; i <= 314; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 310; i < 314; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitInsert(b, 300, 310, 1); ops++; // child 1: height 4 -> 300 exact height = 5
        for (int i = 320; i <= 329; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 320; i < 329; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitInsert(b, 300, 320, 2); ops++; // inflate stale bound of 300 to 10
        emitRemove(b, 300, 320); ops++;    // cut it so exact height = 5, stale = 10
        emitInsert(b, 251, 300, 0); ops++; // 252 + 10 > 256 -> refresh -> exact 5 -> 252 + 5 = 257 > 256 REJECT!
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray()),
            "subtreeDepth multi-child max height 257 reject");

        // 1c. Single-level bottom-up parent.subtreeHeight update: create 400 (root of 2-node subtree 400->401)
        //     where 400 has parentId=0 (so ancestor while-loop runs 0 times); then attach 400 at depth 255 -> 256 + 1 = 257 -> MUST reject!
        b.reset();
        ops = 0;
        for (int i = 1; i <= 255; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 255; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitCreate(b, 400, AmProtocol.VIEW_BOX); ops++;
        emitCreate(b, 401, AmProtocol.VIEW_BOX); ops++;
        emitInsert(b, 400, 401, 0); ops++; // 400.subtreeHeight = 1 via parent update only!
        emitInsert(b, 255, 400, 0); ops++; // 256 + 1 = 257 > 256 -> MUST reject!
        expectPatchReject(rec, makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray()),
            "bottom-up single-level parent subtreeHeight depth 257");

        // 2. Exact 256 boundary accepted after shrink + atomic rollback on 257 reject
        b.reset();
        ops = 0;
        for (int i = 1; i <= 256; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 256; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitSetRoot(b, 1); ops++;
        byte[] p256 = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, ops, b.toByteArray());
        rec.applyValidated(rec.validatePatch(p256, p256.length, 16), backend);

        // Incremental depth 257 must reject and keep committed shadow untouched
        b.reset();
        emitCreate(b, 257, AmProtocol.VIEW_BOX);
        emitInsert(b, 256, 257, 0);
        expectPatchReject(rec, makeAmbp(0, 1, 2, 2, b.toByteArray()), "incremental depth 257");

        // Incremental shrink (detach 256) + bottom-up reattach at depth 256 must succeed
        b.reset();
        emitRemove(b, 255, 256);
        emitCreate(b, 257, AmProtocol.VIEW_BOX);
        emitInsert(b, 255, 257, 0);
        byte[] pShrink = makeAmbp(0, 1, 2, 3, b.toByteArray());
        rec.applyValidated(rec.validatePatch(pShrink, pShrink.length, 16), backend);

        // Incremental copy of committed non-leaf subtree (height 3) must preserve subtreeHeight:
        // Frame 3 commits trunk 1..254 plus side chain 300->301->302->303 attached under 1 (height 3);
        // Frame 4 detaches 300 from 1 and attaches 300 under 254 -> depth 254 + 1 + 3 = 258 -> MUST reject!
        b.reset();
        ops = 0;
        for (int i = 1; i <= 254; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 1; i < 254; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        for (int i = 300; i <= 303; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        emitInsert(b, 1, 300, 1); ops++;
        for (int i = 300; i < 303; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitSetRoot(b, 1); ops++;
        byte[] pCopyBase = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1, ops, b.toByteArray());
        rec.applyValidated(rec.validatePatch(pCopyBase, pCopyBase.length, 16), backend);

        b.reset();
        emitRemove(b, 1, 300);
        emitInsert(b, 254, 300, 0);
        expectPatchReject(rec, makeAmbp(0, 2, 2, 2, b.toByteArray()),
            "incremental reparent of committed height-3 subtree at depth 254 -> depth 258");

        // Attaching same committed height-3 subtree at depth 252 -> depth 252 + 1 + 3 = 256 -> MUST accept!
        b.reset();
        emitRemove(b, 1, 300);
        emitInsert(b, 252, 300, 1);
        byte[] pCopyOk = makeAmbp(0, 2, 2, 2, b.toByteArray());
        rec.applyValidated(rec.validatePatch(pCopyOk, pCopyOk.length, 16), backend);

        // 2b. Copy-on-write invariant for ancestor propagation: validate-only Pass 1 AND rejected Pass 1
        //     that raise trunk subtreeHeight in overlay must leave committed ShadowNode.subtreeHeight untouched.
        b.reset();
        ops = 0;
        emitCreate(b, 1, AmProtocol.VIEW_BOX); ops++;
        emitCreate(b, 2, AmProtocol.VIEW_BOX); ops++;
        emitCreate(b, 3, AmProtocol.VIEW_BOX); ops++;
        emitInsert(b, 1, 2, 0); ops++;
        emitInsert(b, 2, 3, 0); ops++;
        emitSetRoot(b, 1); ops++;
        byte[] pCowBase = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 3, 1, ops, b.toByteArray());
        rec.applyValidated(rec.validatePatch(pCowBase, pCowBase.length, 16), backend);
        check(rec.getCommittedNode(1).subtreeHeight == 2
            && rec.getCommittedNode(2).subtreeHeight == 1
            && rec.getCommittedNode(3).subtreeHeight == 0,
            "initial committed trunk subtreeHeight == (2,1,0)");

        // Validate-only incremental Pass 1 raising 3->6, 2->7, 1->8 without applying
        b.reset();
        ops = 0;
        for (int i = 40; i <= 45; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 40; i < 45; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitInsert(b, 3, 40, 0); ops++;
        byte[] pCowValOnly = makeAmbp(0, 3, 2, ops, b.toByteArray());
        rec.validatePatch(pCowValOnly, pCowValOnly.length, 16);
        check(rec.getCommittedNode(1).subtreeHeight == 2
            && rec.getCommittedNode(2).subtreeHeight == 1
            && rec.getCommittedNode(3).subtreeHeight == 0,
            "validate-only Pass 1 must not mutate committed ancestor subtreeHeight");

        // Rejected incremental Pass 1 raising 3->6, 2->7, 1->8 then failing on unknown destroy
        b.reset();
        ops = 0;
        for (int i = 50; i <= 55; i++) { emitCreate(b, i, AmProtocol.VIEW_BOX); ops++; }
        for (int i = 50; i < 55; i++) { emitInsert(b, i, i + 1, 0); ops++; }
        emitInsert(b, 3, 50, 0); ops++;
        emitDestroy(b, 999999); ops++;
        expectPatchReject(rec, makeAmbp(0, 3, 2, ops, b.toByteArray()),
            "rejected Pass 1 ancestor propagation rollback");
        check(rec.getCommittedNode(1).subtreeHeight == 2
            && rec.getCommittedNode(2).subtreeHeight == 1
            && rec.getCommittedNode(3).subtreeHeight == 0,
            "rejected Pass 1 must not mutate committed ancestor subtreeHeight");

        // 2c. OP_MOVE_CHILD (last index, target order, removal, bounds) and non-container REMOVE/MOVE guards
        b.reset();
        ops = 0;
        emitCreate(b, 1, AmProtocol.VIEW_BOX); ops++;
        emitCreate(b, 2, AmProtocol.VIEW_TEXT); ops++;
        emitCreate(b, 3, AmProtocol.VIEW_TEXT); ops++;
        emitCreate(b, 4, AmProtocol.VIEW_TEXT); ops++;
        emitInsert(b, 1, 2, 0); ops++;
        emitInsert(b, 1, 3, 1); ops++;
        emitInsert(b, 1, 4, 2); ops++;
        emitSetRoot(b, 1); ops++;
        byte[] pMoveBase = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 4, 1, ops, b.toByteArray());
        rec.applyValidated(rec.validatePatch(pMoveBase, pMoveBase.length, 16), backend);

        b.reset();
        emitMove(b, 1, 2, 2); // move child 2 to last index (== size after removal) -> [3, 4, 2]
        byte[] pMoveLast = makeAmbp(0, 4, 2, 1, b.toByteArray());
        rec.applyValidated(rec.validatePatch(pMoveLast, pMoveLast.length, 16), backend);
        java.util.List<Long> kids = rec.getCommittedNode(1).children;
        check(kids.size() == 3 && kids.get(0) == 3L && kids.get(1) == 4L && kids.get(2) == 2L,
            "OP_MOVE_CHILD to last index must yield [3,4,2], got " + kids);

        b.reset();
        emitMove(b, 1, 2, 3); // out of range (> size after removal)
        expectPatchReject(rec, makeAmbp(0, 4, 3, 1, b.toByteArray()), "OP_MOVE_CHILD target out of range");

        b.reset();
        emitMove(b, 2, 3, 0); // non-container parent (childrenRaw == null)
        expectPatchReject(rec, makeAmbp(0, 4, 3, 1, b.toByteArray()), "OP_MOVE_CHILD on non-container");

        b.reset();
        emitRemove(b, 2, 3); // non-container parent (childrenRaw == null)
        expectPatchReject(rec, makeAmbp(0, 4, 3, 1, b.toByteArray()), "OP_REMOVE_CHILD on non-container");

        // 3. Scale guard: repeated detach/reattach of W=2000 subtree K=500 times stays O(K), not O(K*W)
        b.reset();
        ops = 0;
        emitCreate(b, 1, AmProtocol.VIEW_BOX); ops++;
        emitCreate(b, 2, AmProtocol.VIEW_BOX); ops++;
        for (int j = 0; j < 2000; j++) {
            emitCreate(b, 3 + j, AmProtocol.VIEW_TEXT); ops++;
            emitInsert(b, 2, 3 + j, j); ops++;
        }
        emitInsert(b, 1, 2, 0); ops++;
        for (int k = 0; k < 500; k++) {
            emitRemove(b, 1, 2); ops++;
            emitInsert(b, 1, 2, 0); ops++;
        }
        emitSetRoot(b, 1); ops++;
        byte[] pScale = makeAmbp(AmProtocol.AMBP_FLAG_FULL_RESET, 5, 1, ops, b.toByteArray());
        long scaleCallsBefore = AlienReconcilerSupport.subtreeDepthCalls;
        rec.validatePatch(pScale, pScale.length, 16);
        long scaleCallsDelta = AlienReconcilerSupport.subtreeDepthCalls - scaleCallsBefore;
        check(scaleCallsDelta == 0L,
            "O(1) scale guard: expected 0 exact subtreeDepth() walks on non-boundary W=2000 K=500 detach/reattach, got "
                + scaleCallsDelta);
    }

    /** Guard against HotSpot's 8,000-byte DontCompileHugeMethods cliff on AlienViewReconciler.validatePatch. */
    private static void testValidatePatchBytecodeSizeGuard() throws Exception {
        java.io.InputStream in = AlienViewReconciler.class.getResourceAsStream("AlienViewReconciler.class");
        check(in != null, "AlienViewReconciler.class resource readable");
        try {
            java.io.DataInputStream d = new java.io.DataInputStream(new java.io.BufferedInputStream(in));
            check(d.readInt() == 0xCAFEBABE, "valid classfile magic");
            d.readUnsignedShort(); // minor
            d.readUnsignedShort(); // major
            int cpCount = d.readUnsignedShort();
            String[] utf8 = new String[cpCount];
            for (int i = 1; i < cpCount; i++) {
                int tag = d.readUnsignedByte();
                switch (tag) {
                    case 1: utf8[i] = d.readUTF(); break;
                    case 3: case 4: case 9: case 10: case 11: case 12: case 17: case 18:
                        d.skipBytes(4); break;
                    case 5: case 6:
                        d.skipBytes(8); i++; break;
                    case 7: case 8: case 16: case 19: case 20:
                        d.skipBytes(2); break;
                    case 15:
                        d.skipBytes(3); break;
                    default:
                        throw new AssertionError("Unknown CP tag: " + tag);
                }
            }
            d.skipBytes(6); // access_flags, this_class, super_class
            int ifaces = d.readUnsignedShort();
            d.skipBytes(ifaces * 2);
            int fields = d.readUnsignedShort();
            for (int i = 0; i < fields; i++) {
                d.skipBytes(6);
                int ac = d.readUnsignedShort();
                for (int a = 0; a < ac; a++) { d.skipBytes(2); d.skipBytes(d.readInt()); }
            }
            int methods = d.readUnsignedShort();
            int validateCodeLen = -1;
            for (int i = 0; i < methods; i++) {
                d.skipBytes(2); // access_flags
                String name = utf8[d.readUnsignedShort()];
                String desc = utf8[d.readUnsignedShort()];
                int ac = d.readUnsignedShort();
                for (int a = 0; a < ac; a++) {
                    String aname = utf8[d.readUnsignedShort()];
                    int alen = d.readInt();
                    if ("validatePatch".equals(name)
                            && "([BII)Lcom/alien/touch/AlienViewReconciler$ValidatedPatch;".equals(desc)
                            && "Code".equals(aname)) {
                        d.skipBytes(4); // max_stack, max_locals
                        validateCodeLen = d.readInt();
                        d.skipBytes(alen - 8);
                    } else {
                        d.skipBytes(alen);
                    }
                }
            }
            check(validateCodeLen > 0 && validateCodeLen < 7950,
                "validatePatch bytecode length " + validateCodeLen + " must stay below HotSpot 8,000 B HugeMethodLimit");
        } finally {
            in.close();
        }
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
        testNativeViewPass1Validation();
        testSubtreeHeightDepthAndScale();
        testValidatePatchBytecodeSizeGuard();
        byte[] ambc = Files.readAllBytes(Paths.get(args[0]));
        testLiveJniUiV1(ambc);
        System.out.println("[PASS] AndroidUiV1Test: 15 https_url + 14 JSON + T*R*S + W22B/native/depth reconciler + live JNI AM_PROFILE_UI_V1/AM_SLAB_WIDGET");
    }
}
