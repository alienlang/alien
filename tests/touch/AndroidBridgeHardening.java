package com.alien.touch;

import static com.alien.touch.AlienJniBridge.*;
import static com.alien.touch.AmProtocol.*;
import static com.alien.touch.AndroidPulseFeedSmoke.*;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.concurrent.atomic.AtomicInteger;

/** Exercises hostile array boundaries and synchronous callback failures on a real JNI library. */
public final class AndroidBridgeHardening {
    private static byte[] viewport() {
        return encodeSingleEvent(0, 0, 0, EV_VIEWPORT, 0, 0, 0, 16, 5120, 10240, 0, 0, 1, null);
    }

    private static void testJniSlices(byte[] bytecode, int tier) {
        long h = nativeCreateWithTier(0, tier); check(h != 0, "create tier");
        try {
            int cap = (tier == SLAB_TIER_COMPACT) ? 128 * 1024 : 256 * 1024;
            check(nativeLoadBytecode(h, new byte[cap + 1]) == AM_ERR_VERIFY
                && nativeRegisterAot(h, repeatChar('a', 128)) == AM_ERR_INVALID
                && nativeRegisterAot(h, repeatChar('\u0800', 43)) == AM_ERR_INVALID
                && nativeLoadBytecode(h, bytecode) == AM_OK, "caps & load");
            byte[] ev = viewport(), payload = new byte[4096]; long[] meta = new long[META_EXT_LEN];
            for (int bad : new int[]{-1, ev.length + 1, ev.length - 1}) {
                nativeStepInto(h, ev, bad, meta, null, payload);
                check(meta[0] == AM_ERR_INVALID, "bad AMEV slice");
            }
            byte[] badUtf8 = encodeSingleEvent(0, 0, 0, EV_TEXT_CHANGE, 1, 1, 0, 0, 2, 0, 0, 0, 0, "x");
            badUtf8[badUtf8.length - 1] = (byte) 0xc0;
            nativeStepInto(h, badUtf8, badUtf8.length, meta, null, payload);
            check(meta[0] == AM_ERR_UTF8, "bad UTF-8");
            expectThrows(IllegalArgumentException.class, () -> nativeStepInto(h, ev, ev.length, new long[1], null, payload), "short meta");
            nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AM_STATUS_MEASURE_PENDING, "meta rollback");
            long tok = meta[META_TOKEN];
            byte[] big = new byte[AM_AMMR_HDR_SIZE + 12 * AM_MAX_MEASURE_BATCH + 1];
            nativeProvideMeasuresInto(h, tok, big, big.length, meta, null, payload);
            check(meta[0] == AM_ERR_PAYLOAD_TOO_LARGE && nativeAbort(h, tok, AM_ABORT_VALIDATION) == AM_OK, "AMMR cap");
            nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AM_STATUS_MEASURE_PENDING, "stage adopt");
            meta[META_SCROLL_ACK_COUNT] = Long.MAX_VALUE;
            expectThrows(IllegalArgumentException.class, () -> adoptResponse(h, meta, payload, null), "adopt ovf");
            nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AM_STATUS_MEASURE_PENDING && nativeAbort(h, meta[META_TOKEN], AM_ABORT_VALIDATION) == AM_OK, "adopt abort");
        } finally { check(nativeDestroy(h) == AM_OK, "destroy"); }
    }

    private static void testValidatedPatchOwnership() {
        byte[] reset = bp().reset(1);
        AlienViewReconciler rec = new AlienViewReconciler(); HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AlienViewReconciler.ValidatedPatch first = rec.validatePatch(reset), sibling = rec.validatePatch(reset);
        Class<AlienViewReconciler.PatchValidationException> PVE = AlienViewReconciler.PatchValidationException.class;
        expectThrows(PVE, () -> new AlienViewReconciler().applyValidated(first, backend), "foreign");
        check(backend.getMutationCount() == 0, "foreign 0 muts");
        rec.applyValidated(first, backend); long muts = backend.getMutationCount();
        expectThrows(PVE, () -> rec.applyValidated(first, backend), "replay first");
        expectThrows(PVE, () -> rec.applyValidated(sibling, backend), "replay sibling");
        rec.resetShadow();
        expectThrows(PVE, () -> rec.applyValidated(sibling, backend), "replay reset");
        check(backend.getMutationCount() == muts, "replayed 0 muts");

        byte[] oneOp = bp().create(1, VIEW_BOX).reset(1);
        AlienViewReconciler.ValidatedPatch p1 = rec.validatePatch(oneOp), sib = rec.validatePatch(oneOp);
        rec.applyValidated(sib, backend);
        expectThrows(PVE, () -> rec.applyValidated(p1, backend), "stale p1");
        wrU32(oneOp, 8, 2);
        AlienViewReconciler.ValidatedPatch after = rec.validatePatch(oneOp);
        check(after.ops == p1.ops, "opPool reused");
        rec.applyValidated(after, backend); rec.resetShadow();

        wrU32(reset, 16, AM_MAX_PATCH_OPS);
        rejectAll(rec, null, "badPatch", reset, bp().create(0, VIEW_BOX).reset(1));
        expectThrows(IllegalArgumentException.class, () -> decodeUtf8Strict(reset, Integer.MAX_VALUE, 2), "utf8 ovf");
        expectThrows(IllegalArgumentException.class, () -> decodeUtf8Strict(reset, -1, 0), "utf8 neg");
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
                            check(host.sendViewport(16, 1, 1, 0, 0) == AM_ERR_BUSY
                                && host.sendScroll(12345, 0, 0, 1, 0, 0, 0) == AM_ERR_BUSY, "nested busy");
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
            expectThrows(IllegalStateException.class, () -> new AlienTouchHost(0, failing, tier), "failInstall");
            check(tb.tap == null, "cleared callbacks");
        }
        tb.failInstall = false;
        try (AlienTouchHost host = new AlienTouchHost(0, tb.proxy(), tier)) {
            tb.host = host; check(host.loadBytecode(bytecode) == AM_OK, "load");
            tb.measureMode = 1; check(host.sendViewport(16, 5120, 10240, 0, 0) == AM_ERR_INVALID, "bad measure");
            tb.measureMode = 2; expectThrows(AssertionError.class, () -> host.sendViewport(16, 5120, 10240, 0, 0), "measure err");
            tb.measureMode = 3; tb.failApply = true;
            expectThrows(AssertionError.class, () -> host.sendViewport(16, 5120, 10240, 0, 0), "apply err");
            check(host.getReconciler().getCommittedNodeCount() == 0, "Pass 2 rollback");
            tb.failApply = false; check(host.sendViewport(16, 5120, 10240, 0, 0) == AM_OK, "later turn ok");
            long ep = host.getReconciler().getCommittedViewEpoch(), sq = host.getReconciler().getCommittedFrameSeq();
            check(host.sendScroll(12345, 0, 0, 1, 0, ep, 0) == AM_OK && host.getScrollTrack(12345) == null
                && host.getReconciler().getCommittedFrameSeq() == sq, "forged id");
            tb.measureMode = 4;
            check(host.invalidateMeasureEnv(32, 5120, 10240, 0, 0) == AM_OK && host.isClosed()
                && host.getHandle() == 0 && tb.views.getNodesView().isEmpty(), "reentrant close");
        }
    }

    private static byte[] ambs(int flags, int epoch, int seq, int idx, int total, byte[] bp, int from, int to) {
        byte[] b = new byte[28 + (to - from)];
        wrU32(b, 0, 0x53424D41); wrU16(b, 4, 2); wrU16(b, 6, flags); wrU32(b, 8, epoch); wrU32(b, 12, seq);
        wrU16(b, 16, idx); wrU16(b, 18, total); wrU32(b, 20, 0); wrU32(b, 24, to - from);
        System.arraycopy(bp, from, b, 28, to - from); return b;
    }

    private static void testAmbsAndPhysics(byte[] bytecode, int tier) {
        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend(), tier)) {
            long h = host.startSpringAnimation(1, 23, 1, 0.0, 0.0, 10.0, 300.0, 26.0);
            check(h >= 0L && (h >>> 32) == 0L && host.activePhysicsAnimations() == 1, "spring handle");
            for (long bad : new long[]{h | (1L << 33), h | (1L << 40), h | (1L << 63)})
                check(!host.retargetSpringAnimation(bad, 5.0) && !host.cancelPhysicsAnimation(bad), "forged handle");
            check(host.activePhysicsAnimations() == 1 && host.startSpringAnimation(3, 23, 7, 0.0, 0.0, 10.0, 300.0, 26.0) == -1L, "bad fmt");
            expectThrows(IllegalStateException.class, () -> host.tickPhysics(8333, (n, p, f, s, v) -> host.tickPhysics(8333, null)), "reentrant tick");
            check(host.tickPhysics(8333, null) == 1 && host.retargetSpringAnimation(h, 5.0)
                && host.cancelPhysicsAnimation(h) && host.activePhysicsAnimations() == 0, "physics lifecycle");
        }
        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend(), tier)) {
            long h = host.getHandle(); int[] ol = {99};
            expectThrows(IllegalArgumentException.class, () -> nativeReadEffectsInto(h, new byte[64], null), "null outLen");
            expectThrows(IllegalArgumentException.class, () -> nativeReadEffectsInto(h, new byte[64], new int[0]), "empty outLen");
            check(nativeReadEffectsInto(0L, new byte[64], ol) == null && ol[0] == 0
                && host.loadBytecode(bytecode) == AM_OK && host.sendViewport(16, 5120, 10240, 0, 0) == AM_OK, "mount");
            ol[0] = 55; check(nativeReadEffectsInto(h, new byte[64], ol) == null && ol[0] == 0, "no eff");
            ol[0] = 44; check(nativeReadEffectsInto(h, null, ol) == null && ol[0] == 0, "null buf");
            check(decodeAmef(null, 0).effects.isEmpty() && decodeAmef(new byte[32], 0).effects.isEmpty()
                && decodeAmef(new byte[32], -1).effects.isEmpty(), "empty amef");
            expectThrows(IllegalArgumentException.class, () -> decodeAmef(new byte[16], 17), "amef over");
            expectThrows(IllegalArgumentException.class, () -> decodeAmef(new byte[32], AM_AMEF_HDR_SIZE - 1), "amef short");
            byte[] ve = new byte[64]; wrU32(ve, 0, AM_MAGIC_AMEF); wrU16(ve, 4, AM_PROTO_VERSION); wrU32(ve, 8, 7);
            AmEffectPacket pkt = decodeAmef(ve, AM_AMEF_HDR_SIZE);
            check(pkt.codeEpoch == 7L && pkt.effects.isEmpty(), "exactLen amef");
        }
    }

    private static void testAmbsGatedTransport() {
        byte[] mount = bp().create(1, VIEW_VSTACK).setRoot(1).reset(1);
        byte[] bg2 = bp().setPropI32(1, PROP_BG_RGBA, 0x11223344).inc(1, 2);
        byte[] bg3 = bp().setPropI32(1, PROP_BG_RGBA, 0x01020304).inc(1, 3);
        byte[] bg4 = bp().setPropI32(1, PROP_BG_RGBA, 0x02030405).inc(1, 4);
        byte[] bg5 = bp().setPropI32(1, PROP_BG_RGBA, 0x03040506).inc(1, 5);
        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            long h = host.getHandle();
            check(host.applyDirectAmbpGated(mount) == AM_OK && host.applyDirectAmbpGated(mount) == AM_ERR_RELOAD_SEQ
                && host.applyDirectAmbpGated(bg2) == AM_OK
                && host.applyAmbsChunk(ambs(2, 1, 3, 0, 2, bg3, 0, 15)) == AM_STATUS_PATCH_PENDING
                && host.applyAmbsChunk(ambs(0, 1, 3, 1, 2, bg3, 15, bg3.length)) == AM_OK && nativeAmbsTakeCompleted(h) == null
                && host.applyAmbsChunk(ambs(0, 1, 3, 0, 1, bg3, 0, bg3.length)) == AM_ERR_RELOAD_SEQ
                && nativeAmbsCommitDirect(h, 1, 0) == AM_ERR_RELOAD_SEQ, "AMBS flow");
            for (long[] es : new long[][]{{-1L, 0L}, {1L << 32, 1L}, {2L, -1L}, {2L, 1L << 32}})
                check(nativeAmbsCommitDirect(h, es[0], es[1]) == AM_ERR_INVALID
                    && nativeAmbsCommitCompleted(h, es[0], es[1]) == AM_ERR_INVALID, "u32 bounds");
            check(nativeAmbsAdmitDirect(h, bg4, new long[1]) == AM_ERR_INVALID && host.applyDirectAmbpGated(bg4) == AM_OK
                && nativeAmbsFeedChunk(h, ambs(0, 1, 5, 0, 1, bg5, 0, bg5.length), new long[1]) == AM_ERR_INVALID, "short out");
            nativeAmbsAbortInflight(h);
        }
        try (AlienTouchHost md = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            check(nativeAmbsCommitDirect(md.getHandle(), 0xFFFFFFFFL, 0xFFFFFFFFL) == AM_OK, "max direct");
        }
        try (AlienTouchHost ma = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            byte[] mp = bp().create(1, VIEW_VSTACK).setRoot(1).inc(0xFFFFFFFFL, 0xFFFFFFFFL);
            long[] out = new long[2];
            check(nativeAmbsFeedChunk(ma.getHandle(), ambs(0, -1, -1, 0, 1, mp, 0, mp.length), out) == AM_OK
                && out[0] == 0xFFFFFFFFL && out[1] == 0xFFFFFFFFL
                && nativeAmbsCommitCompleted(ma.getHandle(), 0xFFFFFFFFL, 0xFFFFFFFFL) == AM_OK, "max AMBS");
        }
    }

    public static void main(String[] args) throws Exception {
        loadLibrary();
        long handle = nativeCreateWithTier(0, SLAB_TIER_COMPACT); check(handle != 0, "create slot");
        AtomicInteger st = new AtomicInteger();
        Thread t = new Thread(() -> st.set(nativeDestroy(handle)));
        t.setDaemon(true); t.start(); t.join(5000);
        check(!t.isAlive() && st.get() == AM_ERR_WRONG_THREAD && nativeDestroy(handle) == AM_OK, "foreign thread");
        byte[] bytecode = Files.readAllBytes(Paths.get(args[0]));
        testValidatedPatchOwnership(); testAmbsGatedTransport();
        for (int tier : new int[]{SLAB_TIER_COMPACT, SLAB_TIER_FEED}) {
            testJniSlices(bytecode, tier); testHostFailures(bytecode, tier); testAmbsAndPhysics(bytecode, tier);
        }
        System.out.println("[PASS] Android/JNI hardening, COMPACT and FEED tiers");
    }
}
