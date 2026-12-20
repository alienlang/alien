package com.alien.touch;

import com.alien.touch.AndroidPulseFeedSmoke.AmbpBuilder;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.concurrent.atomic.AtomicInteger;

/** Exercises hostile array boundaries and synchronous callback failures on a real JNI library. */
public final class AndroidBridgeHardening {
    private static void check(boolean ok, String msg) { if (!ok) throw new AssertionError(msg); }

    private static void expect(Class<? extends Throwable> type, Runnable action) {
        try { action.run(); } catch (RuntimeException | Error e) { if (type.isInstance(e)) return; throw e; }
        throw new AssertionError("Expected " + type.getSimpleName());
    }

    private static byte[] viewport() {
        return AmProtocol.encodeSingleEvent(0, 0, 0, AmProtocol.EV_VIEWPORT, 0, 0, 0, 16, 5120, 10240, 0, 0, 1, null);
    }

    private static void testJniSlices(byte[] bytecode, int tier) {
        long h = AlienJniBridge.nativeCreateWithTier(0, tier); check(h != 0, "create tier");
        try {
            int cap = (tier == AlienJniBridge.SLAB_TIER_COMPACT) ? 128 * 1024 : 256 * 1024;
            check(AlienJniBridge.nativeLoadBytecode(h, new byte[cap + 1]) == AmProtocol.AM_ERR_VERIFY, "AMBC cap");
            check(AlienJniBridge.nativeRegisterAot(h, AndroidPulseFeedSmoke.repeatChar('a', 128)) == AmProtocol.AM_ERR_INVALID, "AOT utf16");
            check(AlienJniBridge.nativeRegisterAot(h, AndroidPulseFeedSmoke.repeatChar('\u0800', 43)) == AmProtocol.AM_ERR_INVALID, "AOT utf8");
            check(AlienJniBridge.nativeLoadBytecode(h, bytecode) == AmProtocol.AM_OK, "load bc");
            byte[] ev = viewport(), payload = new byte[4096];
            long[] meta = new long[AlienJniBridge.META_EXT_LEN];
            for (int bad : new int[]{-1, ev.length + 1, ev.length - 1}) {
                AlienJniBridge.nativeStepInto(h, ev, bad, meta, null, payload);
                check(meta[0] == AmProtocol.AM_ERR_INVALID, "bad AMEV slice");
            }
            byte[] badUtf8 = AmProtocol.encodeSingleEvent(0, 0, 0, AmProtocol.EV_TEXT_CHANGE, 1, 1, 0, 0, 2, 0, 0, 0, 0, "x");
            badUtf8[badUtf8.length - 1] = (byte) 0xc0;
            AlienJniBridge.nativeStepInto(h, badUtf8, badUtf8.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_ERR_UTF8, "bad UTF-8");
            expect(IllegalArgumentException.class, () -> AlienJniBridge.nativeStepInto(h, ev, ev.length, new long[1], null, payload));
            AlienJniBridge.nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_STATUS_MEASURE_PENDING, "meta rollback");
            long tok = meta[AlienJniBridge.META_TOKEN];
            byte[] big = new byte[AmProtocol.AM_AMMR_HDR_SIZE + 12 * AmProtocol.AM_MAX_MEASURE_BATCH + 1];
            AlienJniBridge.nativeProvideMeasuresInto(h, tok, big, big.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_ERR_PAYLOAD_TOO_LARGE && AlienJniBridge.nativeAbort(h, tok, AmProtocol.AM_ABORT_VALIDATION) == AmProtocol.AM_OK, "AMMR cap");
            AlienJniBridge.nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_STATUS_MEASURE_PENDING, "stage adopt");
            meta[AlienJniBridge.META_SCROLL_ACK_COUNT] = Long.MAX_VALUE;
            expect(IllegalArgumentException.class, () -> AlienJniBridge.adoptResponse(h, meta, payload, null));
            AlienJniBridge.nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_STATUS_MEASURE_PENDING && AlienJniBridge.nativeAbort(h, meta[AlienJniBridge.META_TOKEN], AmProtocol.AM_ABORT_VALIDATION) == AmProtocol.AM_OK, "adopt abort");
        } finally { check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "destroy"); }
    }

    private static void testValidatedPatchOwnership() {
        byte[] reset = new AmbpBuilder().build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        AlienViewReconciler rec = new AlienViewReconciler(); HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AlienViewReconciler.ValidatedPatch first = rec.validatePatch(reset), sibling = rec.validatePatch(reset);
        expect(AlienViewReconciler.PatchValidationException.class, () -> new AlienViewReconciler().applyValidated(first, backend));
        check(backend.getMutationCount() == 0, "foreign patch");
        rec.applyValidated(first, backend); long muts = backend.getMutationCount();
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(first, backend));
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(sibling, backend));
        rec.resetShadow();
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(sibling, backend));
        check(backend.getMutationCount() == muts, "replayed patch");

        byte[] oneOp = new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        AlienViewReconciler.ValidatedPatch p1 = rec.validatePatch(oneOp), sib = rec.validatePatch(oneOp);
        rec.applyValidated(sib, backend);
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(p1, backend));
        AmProtocol.wrU32(oneOp, 8, 2);
        AlienViewReconciler.ValidatedPatch after = rec.validatePatch(oneOp);
        check(after.ops == p1.ops, "opPool reused");
        rec.applyValidated(after, backend); rec.resetShadow();

        AmProtocol.wrU32(reset, 16, AmProtocol.AM_MAX_PATCH_OPS);
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.validatePatch(reset));
        byte[] badId = new AmbpBuilder().create(0, AmProtocol.VIEW_BOX).build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.validatePatch(badId));
        expect(IllegalArgumentException.class, () -> AmProtocol.decodeUtf8Strict(reset, Integer.MAX_VALUE, 2));
        expect(IllegalArgumentException.class, () -> AmProtocol.decodeUtf8Strict(reset, -1, 0));
    }

    private static final class TestBackend {
        final HeadlessAndroidBackend views = new HeadlessAndroidBackend();
        AlienTouchHost host; boolean failInstall, failApply; int measureMode; AlienViewBackend.TapListener tap;
        AlienViewBackend proxy() {
            return (AlienViewBackend) Proxy.newProxyInstance(AlienViewBackend.class.getClassLoader(),
                new Class<?>[]{AlienViewBackend.class}, (self, m, args) -> {
                    String nm = m.getName();
                    if ("setTapListener".equals(nm)) tap = (AlienViewBackend.TapListener) args[0];
                    else if ("setScrollListener".equals(nm) && failInstall && args[0] != null) throw new IllegalStateException("install");
                    else if ("measureText".equals(nm)) {
                        if (measureMode == 1) return new AlienViewBackend.MeasuredSize(Integer.MAX_VALUE, 16);
                        if (measureMode == 2) throw new AssertionError("measure");
                        if (measureMode == 3) {
                            check(host.sendViewport(16, 1, 1, 0, 0) == AmProtocol.AM_ERR_BUSY
                                && host.sendScroll(12345, 0, 0, 1, 0, 0, 0) == AmProtocol.AM_ERR_BUSY, "nested busy");
                            tap.onTap(0, 0, 0);
                        }
                        if (measureMode == 4) host.close();
                    } else if ("createView".equals(nm) && failApply) throw new AssertionError("apply");
                    try { return m.invoke(views, args); } catch (InvocationTargetException e) { throw e.getCause(); }
                });
        }
    }

    private static void testHostFailures(byte[] bytecode, int tier) {
        TestBackend tb = new TestBackend(); tb.failInstall = true; AlienViewBackend failing = tb.proxy();
        for (int i = 0; i < 65; ++i) {
            expect(IllegalStateException.class, () -> new AlienTouchHost(0, failing, tier));
            check(tb.tap == null, "cleared callbacks");
        }
        tb.failInstall = false;
        try (AlienTouchHost host = new AlienTouchHost(0, tb.proxy(), tier)) {
            tb.host = host; check(host.loadBytecode(bytecode) == AmProtocol.AM_OK, "load");
            tb.measureMode = 1; check(host.sendViewport(16, 5120, 10240, 0, 0) == AmProtocol.AM_ERR_INVALID, "bad measure");
            tb.measureMode = 2; expect(AssertionError.class, () -> host.sendViewport(16, 5120, 10240, 0, 0));
            tb.measureMode = 3; tb.failApply = true;
            expect(AssertionError.class, () -> host.sendViewport(16, 5120, 10240, 0, 0));
            check(host.getReconciler().getCommittedNodeCount() == 0, "Pass 2 Error rollback");
            tb.failApply = false; check(host.sendViewport(16, 5120, 10240, 0, 0) == AmProtocol.AM_OK, "later turn ok");
            long ep = host.getReconciler().getCommittedViewEpoch(), sq = host.getReconciler().getCommittedFrameSeq();
            check(host.sendScroll(12345, 0, 0, 1, 0, ep, 0) == AmProtocol.AM_OK
                && host.getScrollTrack(12345) == null && host.getReconciler().getCommittedFrameSeq() == sq, "forged id");
            tb.measureMode = 4;
            check(host.invalidateMeasureEnv(32, 5120, 10240, 0, 0) == AmProtocol.AM_OK
                && host.isClosed() && host.getHandle() == 0 && tb.views.getNodesView().isEmpty(), "reentrant close");
        }
    }

    private static byte[] ambs(int flags, int epoch, int seq, int idx, int total, byte[] bp, int from, int to) {
        byte[] b = new byte[28 + (to - from)];
        AmProtocol.wrU32(b, 0, 0x53424D41); AmProtocol.wrU16(b, 4, 2); AmProtocol.wrU16(b, 6, flags);
        AmProtocol.wrU32(b, 8, epoch); AmProtocol.wrU32(b, 12, seq); AmProtocol.wrU16(b, 16, idx);
        AmProtocol.wrU16(b, 18, total); AmProtocol.wrU32(b, 20, 0); AmProtocol.wrU32(b, 24, to - from);
        System.arraycopy(bp, from, b, 28, to - from); return b;
    }

    private static void testAmbsAndPhysics(byte[] bytecode, int tier) {
        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend(), tier)) {
            long h = host.startSpringAnimation(1, 23, 1, 0.0, 0.0, 10.0, 300.0, 26.0);
            check(h >= 0L && (h >>> 32) == 0L && host.activePhysicsAnimations() == 1, "spring handle");
            for (long bad : new long[]{ h | (1L << 33), h | (1L << 40), h | (1L << 63) })
                check(!host.retargetSpringAnimation(bad, 5.0) && !host.cancelPhysicsAnimation(bad), "forged handle");
            check(host.activePhysicsAnimations() == 1 && host.startSpringAnimation(3, 23, 7, 0.0, 0.0, 10.0, 300.0, 26.0) == -1L, "bad fmt");
            expect(IllegalStateException.class, () -> host.tickPhysics(8333, (n, p, f, s, v) -> host.tickPhysics(8333, null)));
            check(host.tickPhysics(8333, null) == 1 && host.retargetSpringAnimation(h, 5.0)
                && host.cancelPhysicsAnimation(h) && host.activePhysicsAnimations() == 0, "physics lifecycle");
        }
        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend(), tier)) {
            long h = host.getHandle(); int[] ol = { 99 };
            expect(IllegalArgumentException.class, () -> AlienJniBridge.nativeReadEffectsInto(h, new byte[64], null));
            expect(IllegalArgumentException.class, () -> AlienJniBridge.nativeReadEffectsInto(h, new byte[64], new int[0]));
            check(AlienJniBridge.nativeReadEffectsInto(0L, new byte[64], ol) == null && ol[0] == 0, "bad handle");
            check(host.loadBytecode(bytecode) == AmProtocol.AM_OK && host.sendViewport(16, 5120, 10240, 0, 0) == AmProtocol.AM_OK, "mount");
            ol[0] = 55; check(AlienJniBridge.nativeReadEffectsInto(h, new byte[64], ol) == null && ol[0] == 0, "no eff");
            ol[0] = 44; check(AlienJniBridge.nativeReadEffectsInto(h, null, ol) == null && ol[0] == 0, "null buf");
            check(AmProtocol.decodeAmef(null, 0).effects.isEmpty() && AmProtocol.decodeAmef(new byte[32], 0).effects.isEmpty()
                && AmProtocol.decodeAmef(new byte[32], -1).effects.isEmpty(), "empty amef");
            expect(IllegalArgumentException.class, () -> AmProtocol.decodeAmef(new byte[16], 17));
            expect(IllegalArgumentException.class, () -> AmProtocol.decodeAmef(new byte[32], AmProtocol.AM_AMEF_HDR_SIZE - 1));
            byte[] ve = new byte[64]; AmProtocol.wrU32(ve, 0, AmProtocol.AM_MAGIC_AMEF);
            AmProtocol.wrU16(ve, 4, AmProtocol.AM_PROTO_VERSION); AmProtocol.wrU32(ve, 8, 7);
            AmProtocol.AmEffectPacket pkt = AmProtocol.decodeAmef(ve, AmProtocol.AM_AMEF_HDR_SIZE);
            check(pkt.codeEpoch == 7L && pkt.effects.isEmpty(), "exactLen amef");
        }
    }

    private static void testAmbsGatedTransport() {
        byte[] mount = new AmbpBuilder().create(1, AmProtocol.VIEW_VSTACK).setRoot(1).build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        byte[] bg2 = new AmbpBuilder().setPropI32(1, AmProtocol.PROP_BG_RGBA, 0x11223344).build(0, 1, 2);
        byte[] bg3 = new AmbpBuilder().setPropI32(1, AmProtocol.PROP_BG_RGBA, 0x01020304).build(0, 1, 3);
        byte[] bg4 = new AmbpBuilder().setPropI32(1, AmProtocol.PROP_BG_RGBA, 0x02030405).build(0, 1, 4);
        byte[] bg5 = new AmbpBuilder().setPropI32(1, AmProtocol.PROP_BG_RGBA, 0x03040506).build(0, 1, 5);
        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            long h = host.getHandle();
            check(host.applyDirectAmbpGated(mount) == AmProtocol.AM_OK
                && host.applyDirectAmbpGated(mount) == AmProtocol.AM_ERR_RELOAD_SEQ
                && host.applyDirectAmbpGated(bg2) == AmProtocol.AM_OK
                && host.applyAmbsChunk(ambs(2, 1, 3, 0, 2, bg3, 0, 15)) == AmProtocol.AM_STATUS_PATCH_PENDING
                && host.applyAmbsChunk(ambs(0, 1, 3, 1, 2, bg3, 15, bg3.length)) == AmProtocol.AM_OK
                && AlienJniBridge.nativeAmbsTakeCompleted(h) == null
                && host.applyAmbsChunk(ambs(0, 1, 3, 0, 1, bg3, 0, bg3.length)) == AmProtocol.AM_ERR_RELOAD_SEQ
                && AlienJniBridge.nativeAmbsCommitDirect(h, 1, 0) == AmProtocol.AM_ERR_RELOAD_SEQ, "AMBS flow");
            long[][] badES = { {-1L, 0L}, {1L << 32, 1L}, {2L, -1L}, {2L, 1L << 32} };
            for (long[] es : badES) {
                check(AlienJniBridge.nativeAmbsCommitDirect(h, es[0], es[1]) == AmProtocol.AM_ERR_INVALID
                    && AlienJniBridge.nativeAmbsCommitCompleted(h, es[0], es[1]) == AmProtocol.AM_ERR_INVALID, "u32 bounds");
            }
            check(AlienJniBridge.nativeAmbsAdmitDirect(h, bg4, new long[1]) == AmProtocol.AM_ERR_INVALID
                && host.applyDirectAmbpGated(bg4) == AmProtocol.AM_OK
                && AlienJniBridge.nativeAmbsFeedChunk(h, ambs(0, 1, 5, 0, 1, bg5, 0, bg5.length), new long[1]) == AmProtocol.AM_ERR_INVALID, "short out");
            AlienJniBridge.nativeAmbsAbortInflight(h);
        }
        try (AlienTouchHost md = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            check(AlienJniBridge.nativeAmbsCommitDirect(md.getHandle(), 0xFFFFFFFFL, 0xFFFFFFFFL) == AmProtocol.AM_OK, "max direct");
        }
        try (AlienTouchHost ma = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            byte[] mp = new AmbpBuilder().create(1, AmProtocol.VIEW_VSTACK).setRoot(1).build(0, 0xFFFFFFFFL, 0xFFFFFFFFL);
            long[] out = new long[2];
            check(AlienJniBridge.nativeAmbsFeedChunk(ma.getHandle(), ambs(0, -1, -1, 0, 1, mp, 0, mp.length), out) == AmProtocol.AM_OK
                && out[0] == 0xFFFFFFFFL && out[1] == 0xFFFFFFFFL
                && AlienJniBridge.nativeAmbsCommitCompleted(ma.getHandle(), 0xFFFFFFFFL, 0xFFFFFFFFL) == AmProtocol.AM_OK, "max AMBS");
        }
    }

    public static void main(String[] args) throws Exception {
        AlienJniBridge.loadLibrary();
        long handle = AlienJniBridge.nativeCreateWithTier(0, AlienJniBridge.SLAB_TIER_COMPACT);
        check(handle != 0, "create slot");
        AtomicInteger st = new AtomicInteger();
        Thread t = new Thread(() -> st.set(AlienJniBridge.nativeDestroy(handle)));
        t.setDaemon(true); t.start(); t.join(5000);
        check(!t.isAlive() && st.get() == AmProtocol.AM_ERR_WRONG_THREAD && AlienJniBridge.nativeDestroy(handle) == AmProtocol.AM_OK, "foreign thread");
        byte[] bytecode = Files.readAllBytes(Paths.get(args[0]));
        testValidatedPatchOwnership();
        testAmbsGatedTransport();
        for (int tier : new int[]{AlienJniBridge.SLAB_TIER_COMPACT, AlienJniBridge.SLAB_TIER_FEED}) {
            testJniSlices(bytecode, tier);
            testHostFailures(bytecode, tier);
            testAmbsAndPhysics(bytecode, tier);
        }
        System.out.println("[PASS] Android/JNI hardening, COMPACT and FEED tiers");
    }
}
