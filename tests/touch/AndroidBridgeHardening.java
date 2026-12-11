package com.alien.touch;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicInteger;

/** Exercises hostile array boundaries and synchronous callback failures on a real JNI library. */
public final class AndroidBridgeHardening {
    private static void check(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }

    private static void expect(Class<? extends Throwable> type, Runnable action) {
        try {
            action.run();
        } catch (RuntimeException | Error e) {
            if (type.isInstance(e)) return;
            throw e;
        }
        throw new AssertionError("Expected " + type.getSimpleName());
    }

    private static String repeatStr(String s, int count) {
        StringBuilder sb = new StringBuilder(s.length() * count);
        for (int i = 0; i < count; ++i) sb.append(s);
        return sb.toString();
    }

    private static byte[] viewport() {
        return AmProtocol.encodeSingleEvent(0, 0, 0, AmProtocol.EV_VIEWPORT, 0, 0, 0,
            16, 5120, 10240, 0, 0, 1, null);
    }

    private static void testJniSlices(byte[] bytecode, int tier) {
        long h = AlienJniBridge.nativeCreateWithTier(0, tier);
        check(h != 0, "create tier");
        try {
            int cap = (tier == AlienJniBridge.SLAB_TIER_COMPACT) ? 128 * 1024 : 256 * 1024;
            check(AlienJniBridge.nativeLoadBytecode(h, new byte[cap + 1]) == AmProtocol.AM_ERR_VERIFY,
                "AMBC tier limit");
            check(AlienJniBridge.nativeRegisterAot(h, repeatStr("a", 128)) == AmProtocol.AM_ERR_INVALID,
                "AOT name UTF-16 cap");
            check(AlienJniBridge.nativeRegisterAot(h, repeatStr("\u0800", 43)) == AmProtocol.AM_ERR_INVALID,
                "AOT name modified UTF-8 cap");
            check(AlienJniBridge.nativeLoadBytecode(h, bytecode) == AmProtocol.AM_OK, "load after rejections");
            byte[] ev = viewport();
            long[] meta = new long[AlienJniBridge.META_EXT_LEN];
            byte[] payload = new byte[4096];
            for (int badLen : new int[]{-1, ev.length + 1, ev.length - 1}) {
                AlienJniBridge.nativeStepInto(h, ev, badLen, meta, null, payload);
                check(meta[0] == AmProtocol.AM_ERR_INVALID, "bad AMEV slice length");
            }
            byte[] badUtf8 = AmProtocol.encodeSingleEvent(0, 0, 0, AmProtocol.EV_TEXT_CHANGE, 1, 1, 0,
                0, 2, 0, 0, 0, 0, "x");
            badUtf8[badUtf8.length - 1] = (byte) 0xc0;
            AlienJniBridge.nativeStepInto(h, badUtf8, badUtf8.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_ERR_UTF8, "invalid AMEV UTF-8");
            expect(IllegalArgumentException.class,
                () -> AlienJniBridge.nativeStepInto(h, ev, ev.length, new long[1], null, payload));
            AlienJniBridge.nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_STATUS_MEASURE_PENDING, "metadata failure rolled back token");
            long token = meta[AlienJniBridge.META_TOKEN];
            byte[] oversized = new byte[AmProtocol.AM_AMMR_HDR_SIZE + 12 * AmProtocol.AM_MAX_MEASURE_BATCH + 1];
            AlienJniBridge.nativeProvideMeasuresInto(h, token, oversized, oversized.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_ERR_PAYLOAD_TOO_LARGE, "AMMR oversize bounded before copy");
            check(AlienJniBridge.nativeAbort(h, token, AmProtocol.AM_ABORT_VALIDATION) == AmProtocol.AM_OK,
                "low-level malformed AMMR remains abortable");
            AlienJniBridge.nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_STATUS_MEASURE_PENDING, "stage response before Java adoption");
            meta[AlienJniBridge.META_SCROLL_ACK_COUNT] = Long.MAX_VALUE;
            expect(IllegalArgumentException.class,
                () -> AlienJniBridge.adoptResponse(h, meta, payload, null));
            AlienJniBridge.nativeStepInto(h, ev, ev.length, meta, null, payload);
            check(meta[0] == AmProtocol.AM_STATUS_MEASURE_PENDING, "failed Java adoption aborted token");
            check(AlienJniBridge.nativeAbort(h, meta[AlienJniBridge.META_TOKEN], AmProtocol.AM_ABORT_VALIDATION)
                == AmProtocol.AM_OK, "abort after adoption test");
        } finally {
            check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "destroy tier");
        }
    }

    private static void testValidatedPatchOwnership() {
        byte[] reset = new byte[20];
        AmProtocol.wrI32(reset, 0, AmProtocol.AM_MAGIC_AMBP);
        AmProtocol.wrU16(reset, 4, AmProtocol.AM_PROTO_VERSION);
        AmProtocol.wrU16(reset, 6, AmProtocol.AMBP_FLAG_FULL_RESET);
        AmProtocol.wrU32(reset, 8, 1);
        AmProtocol.wrU32(reset, 12, 1);
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AlienViewReconciler.ValidatedPatch first = rec.validatePatch(reset);
        AlienViewReconciler.ValidatedPatch sibling = rec.validatePatch(reset);
        expect(AlienViewReconciler.PatchValidationException.class,
            () -> new AlienViewReconciler().applyValidated(first, backend));
        check(backend.getMutationCount() == 0, "foreign patch cannot touch backend");
        rec.applyValidated(first, backend);
        long mutations = backend.getMutationCount();
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(first, backend));
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(sibling, backend));
        rec.resetShadow();
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(sibling, backend));
        check(backend.getMutationCount() == mutations, "replayed patches cannot touch backend");

        // Non-empty sibling patches: applying sibling must also release opPool borrowed by first.
        byte[] oneOp = Arrays.copyOf(reset, 26);
        AmProtocol.wrU32(oneOp, 16, 1);
        oneOp[20] = AmProtocol.OP_CREATE;
        AmProtocol.wrU32(oneOp, 21, 1);
        oneOp[25] = AmProtocol.VIEW_BOX;
        AlienViewReconciler.ValidatedPatch pooledFirst = rec.validatePatch(oneOp);
        AlienViewReconciler.ValidatedPatch freshSibling = rec.validatePatch(oneOp);
        rec.applyValidated(freshSibling, backend);
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.applyValidated(pooledFirst, backend));
        AmProtocol.wrU32(oneOp, 8, 2);
        AlienViewReconciler.ValidatedPatch afterSibling = rec.validatePatch(oneOp);
        check(afterSibling.ops == pooledFirst.ops, "opPool reused after sibling commit");
        rec.applyValidated(afterSibling, backend);
        rec.resetShadow();

        AmProtocol.wrU32(reset, 16, AmProtocol.AM_MAX_PATCH_OPS);
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.validatePatch(reset));
        byte[] badId = Arrays.copyOf(reset, 26);
        AmProtocol.wrU32(badId, 16, 1);
        badId[20] = AmProtocol.OP_CREATE;
        AmProtocol.wrU32(badId, 21, 0);
        badId[25] = AmProtocol.VIEW_BOX;
        expect(AlienViewReconciler.PatchValidationException.class, () -> rec.validatePatch(badId));
        expect(IllegalArgumentException.class, () -> AmProtocol.decodeUtf8Strict(reset, Integer.MAX_VALUE, 2));
        expect(IllegalArgumentException.class, () -> AmProtocol.decodeUtf8Strict(reset, -1, 0));
    }

    /** Allows deterministic callbacks from Pass 2 or measurement without an Android SDK. */
    private static final class TestBackend {
        final HeadlessAndroidBackend views = new HeadlessAndroidBackend();
        AlienTouchHost host;
        boolean failInstall;
        int measureMode;
        boolean failApply;
        AlienViewBackend.TapListener tap;

        AlienViewBackend proxy() {
            return (AlienViewBackend) Proxy.newProxyInstance(AlienViewBackend.class.getClassLoader(),
                new Class<?>[]{AlienViewBackend.class}, (self, method, args) -> {
                    switch (method.getName()) {
                        case "setTapListener":
                            tap = (AlienViewBackend.TapListener) args[0];
                            break;
                        case "setScrollListener":
                            if (failInstall && args[0] != null) throw new IllegalStateException("listener install");
                            break;
                        case "measureText":
                            if (measureMode == 1) return new AlienViewBackend.MeasuredSize(Integer.MAX_VALUE, 16);
                            if (measureMode == 2) throw new AssertionError("measure");
                            if (measureMode == 3) {
                                check(host.sendViewport(16, 1, 1, 0, 0) == AmProtocol.AM_ERR_BUSY,
                                    "nested viewport back-pressure");
                                check(host.sendScroll(12345, 0, 0, 1, 0, 0, 0) == AmProtocol.AM_ERR_BUSY,
                                    "nested scroll back-pressure");
                                tap.onTap(0, 0, 0);
                            }
                            if (measureMode == 4) host.close();
                            break;
                        case "createView":
                            if (failApply) throw new AssertionError("apply");
                            break;
                        default:
                            break;
                    }
                    try {
                        return method.invoke(views, args);
                    } catch (InvocationTargetException e) {
                        throw e.getCause();
                    }
                });
        }
    }

    private static void testHostFailures(byte[] bytecode, int tier) {
        TestBackend backend = new TestBackend();
        backend.failInstall = true;
        AlienViewBackend failing = backend.proxy();
        for (int i = 0; i < 65; ++i) {
            expect(IllegalStateException.class, () -> new AlienTouchHost(0, failing, tier));
            check(backend.tap == null, "failed construction clears registered callbacks");
        }
        backend.failInstall = false;
        try (AlienTouchHost host = new AlienTouchHost(0, backend.proxy(), tier)) {
            backend.host = host;
            check(host.loadBytecode(bytecode) == AmProtocol.AM_OK, "constructor failures did not exhaust slots");
            backend.measureMode = 1;
            check(host.sendViewport(16, 5120, 10240, 0, 0) == AmProtocol.AM_ERR_INVALID, "bad measure result");
            backend.measureMode = 2;
            expect(AssertionError.class, () -> host.sendViewport(16, 5120, 10240, 0, 0));
            backend.measureMode = 3;
            backend.failApply = true;
            expect(AssertionError.class, () -> host.sendViewport(16, 5120, 10240, 0, 0));
            check(host.getReconciler().getCommittedNodeCount() == 0, "Pass 2 Error did not publish");
            backend.failApply = false;
            check(host.sendViewport(16, 5120, 10240, 0, 0) == AmProtocol.AM_OK, "later turn not stranded");
            long epoch = host.getReconciler().getCommittedViewEpoch();
            long seq = host.getReconciler().getCommittedFrameSeq();
            check(host.sendScroll(12345, 0, 0, 1, 0, epoch, 0) == AmProtocol.AM_OK, "stale scroll ignored");
            check(host.getScrollTrack(12345) == null && host.getReconciler().getCommittedFrameSeq() == seq,
                "forged id cannot allocate scroll state or stage a turn");
            backend.measureMode = 4;
            check(host.invalidateMeasureEnv(32, 5120, 10240, 0, 0) == AmProtocol.AM_OK,
                "reentrant close during measurement");
            check(host.isClosed() && host.getHandle() == 0 && backend.views.getNodesView().isEmpty(),
                "closed host released native and view state");
        }
    }

    private static void testForeignFirstCall() throws InterruptedException {
        long handle = AlienJniBridge.nativeCreateWithTier(0, AlienJniBridge.SLAB_TIER_COMPACT);
        check(handle != 0, "create thread-owned slot");
        AtomicInteger status = new AtomicInteger();
        Thread outsider = new Thread(() -> status.set(AlienJniBridge.nativeDestroy(handle)));
        outsider.setDaemon(true);
        outsider.start();
        outsider.join(5000);
        check(!outsider.isAlive() && status.get() == AmProtocol.AM_ERR_WRONG_THREAD,
            "first native call is rejected without taking ownership or deadlocking");
        check(AlienJniBridge.nativeDestroy(handle) == AmProtocol.AM_OK, "owner can still destroy handle");
    }

    private static void testPhysicsHandlesAndReentrancy(int tier) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, backend, tier)) {
            long h = host.startSpringAnimation(1, 23, 1, 0.0, 0.0, 10.0, 300.0, 26.0);
            check(h >= 0L && (h >>> 32) == 0L, "spring handle valid uint32");
            check(host.activePhysicsAnimations() == 1, "one active spring");
            check(!host.retargetSpringAnimation(h | (1L << 33), 5.0),
                "forged high-bit (bit 33) handle rejected by retarget");
            check(!host.cancelPhysicsAnimation(h | (1L << 40)),
                "forged high-bit (bit 40) handle rejected by cancel");
            check(!host.retargetSpringAnimation(h | (1L << 63), 5.0),
                "negative forged handle rejected by retarget");
            check(!host.cancelPhysicsAnimation(h | (1L << 63)),
                "negative forged handle rejected by cancel");
            check(host.activePhysicsAnimations() == 1,
                "forged cancel leaves live spring untouched");
            check(host.startSpringAnimation(3, 23, 7, 0.0, 0.0, 10.0, 300.0, 26.0) == -1L,
                "invalid valueFormat rejected");
            expect(IllegalStateException.class, () ->
                host.tickPhysics(8333, (n, p, f, s, v) -> host.tickPhysics(8333, null)));
            check(host.tickPhysics(8333, null) == 1,
                "physics tick works again after re-entrancy exception");
            check(host.retargetSpringAnimation(h, 5.0), "valid handle retarget succeeds");
            check(host.cancelPhysicsAnimation(h), "valid handle cancel succeeds");
            check(host.activePhysicsAnimations() == 0, "spring removed after cancel");
        }
    }

    /** AMBP v1 header (magic, version, flags, view_epoch, frame_seq, op_count) followed by payload. */
    private static byte[] ambp(int flags, int epoch, int seq, int ops, byte[] payload) {
        byte[] b = new byte[AmProtocol.AM_AMBP_HDR_SIZE + payload.length];
        AmProtocol.wrU32(b, 0, AmProtocol.AM_MAGIC_AMBP);
        AmProtocol.wrU16(b, 4, AmProtocol.AM_PROTO_VERSION);
        AmProtocol.wrU16(b, 6, flags);
        AmProtocol.wrU32(b, 8, epoch);
        AmProtocol.wrU32(b, 12, seq);
        AmProtocol.wrU32(b, 16, ops);
        System.arraycopy(payload, 0, b, AmProtocol.AM_AMBP_HDR_SIZE, payload.length);
        return b;
    }

    /** AMBS v2 chunk header (28 bytes) followed by bp[from, to). */
    private static byte[] ambs(int flags, int epoch, int seq, int idx, int total, byte[] bp, int from, int to) {
        byte[] b = new byte[28 + (to - from)];
        AmProtocol.wrU32(b, 0, 0x53424D41);
        AmProtocol.wrU16(b, 4, 2);
        AmProtocol.wrU16(b, 6, flags);
        AmProtocol.wrU32(b, 8, epoch);
        AmProtocol.wrU32(b, 12, seq);
        AmProtocol.wrU16(b, 16, idx);
        AmProtocol.wrU16(b, 18, total);
        AmProtocol.wrU32(b, 20, 0);
        AmProtocol.wrU32(b, 24, to - from);
        System.arraycopy(bp, from, b, 28, to - from);
        return b;
    }

    /** Wave 13B gated direct AMBP and AMBS v2 transports admit real multi-op patches exactly once. */
    private static void testAmbsGatedTransport() {
        byte[] mount = ambp(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1, 2,
            new byte[]{AmProtocol.OP_CREATE, 1, 0, 0, 0, AmProtocol.VIEW_VSTACK, AmProtocol.OP_SET_ROOT, 1, 0, 0, 0});
        byte[] bg = ambp(0, 1, 2, 1, new byte[]{AmProtocol.OP_SET_PROP_I32, 1, 0, 0, 0,
            AmProtocol.PROP_BG_RGBA, 0, 0x44, 0x33, 0x22, 0x11});
        byte[] bg3 = ambp(0, 1, 3, 1, new byte[]{AmProtocol.OP_SET_PROP_I32, 1, 0, 0, 0,
            AmProtocol.PROP_BG_RGBA, 0, 0x04, 0x03, 0x02, 0x01});
        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            check(host.applyDirectAmbpGated(mount) == AmProtocol.AM_OK, "direct gated 2-op FULL_RESET admitted");
            check(host.applyDirectAmbpGated(mount) == AmProtocol.AM_ERR_RELOAD_SEQ, "direct replay rejected");
            check(host.applyDirectAmbpGated(bg) == AmProtocol.AM_OK, "direct gated 1-op incremental admitted");
            check(host.applyAmbsChunk(ambs(2, 1, 3, 0, 2, bg3, 0, 15)) == AmProtocol.AM_STATUS_PATCH_PENDING,
                "AMBS chunk 0/2 pending");
            check(host.applyAmbsChunk(ambs(0, 1, 3, 1, 2, bg3, 15, bg3.length)) == AmProtocol.AM_OK,
                "AMBS chunk 1/2 applied");
            check(AlienJniBridge.nativeAmbsTakeCompleted(host.getHandle()) == null,
                "committed AMBS frame is no longer handed out");
            check(host.applyAmbsChunk(ambs(0, 1, 3, 0, 1, bg3, 0, bg3.length)) == AmProtocol.AM_ERR_RELOAD_SEQ,
                "AMBS replay rejected");
            check(AlienJniBridge.nativeAmbsCommitDirect(host.getHandle(), 1, 0) == AmProtocol.AM_ERR_RELOAD_SEQ,
                "direct commit rollback rejected");
            check(AlienJniBridge.nativeAmbsCommitDirect(host.getHandle(), -1L, 0L) == AmProtocol.AM_ERR_INVALID,
                "negative epoch rejected without u32 truncation");
            check(AlienJniBridge.nativeAmbsCommitDirect(host.getHandle(), 1L << 32, 1L) == AmProtocol.AM_ERR_INVALID,
                "over-u32 epoch rejected without u32 truncation");
            check(AlienJniBridge.nativeAmbsCommitDirect(host.getHandle(), 2L, -1L) == AmProtocol.AM_ERR_INVALID,
                "negative seq rejected without u32 truncation");
            check(AlienJniBridge.nativeAmbsCommitDirect(host.getHandle(), 2L, 1L << 32) == AmProtocol.AM_ERR_INVALID,
                "over-u32 seq rejected without u32 truncation");
            check(AlienJniBridge.nativeAmbsCommitCompleted(host.getHandle(), -1L, 0L) == AmProtocol.AM_ERR_INVALID,
                "AMBS commit negative epoch rejected");
            check(AlienJniBridge.nativeAmbsCommitCompleted(host.getHandle(), 1L << 32, 1L) == AmProtocol.AM_ERR_INVALID,
                "AMBS commit over-u32 epoch rejected");
            check(AlienJniBridge.nativeAmbsCommitCompleted(host.getHandle(), 1L, -1L) == AmProtocol.AM_ERR_INVALID,
                "AMBS commit negative seq rejected");
            check(AlienJniBridge.nativeAmbsCommitCompleted(host.getHandle(), 1L, 1L << 32) == AmProtocol.AM_ERR_INVALID,
                "AMBS commit over-u32 seq rejected");
            byte[] bg4 = ambp(0, 1, 4, 1, new byte[]{AmProtocol.OP_SET_PROP_I32, 1, 0, 0, 0,
                AmProtocol.PROP_BG_RGBA, 0, 0x05, 0x04, 0x03, 0x02});
            check(AlienJniBridge.nativeAmbsAdmitDirect(host.getHandle(), bg4, new long[1]) == AmProtocol.AM_ERR_INVALID,
                "short outEpochSeq array rejected by nativeAmbsAdmitDirect");
            check(host.applyDirectAmbpGated(bg4) == AmProtocol.AM_OK,
                "out-of-range commit attempts do not poison monotonic watermark");
            byte[] bg5 = ambp(0, 1, 5, 1, new byte[]{AmProtocol.OP_SET_PROP_I32, 1, 0, 0, 0,
                AmProtocol.PROP_BG_RGBA, 0, 0x06, 0x05, 0x04, 0x03});
            check(AlienJniBridge.nativeAmbsFeedChunk(host.getHandle(),
                    ambs(0, 1, 5, 0, 1, bg5, 0, bg5.length), new long[1]) == AmProtocol.AM_ERR_INVALID,
                "short outEpochSeq array rejected by nativeAmbsFeedChunk");
            AlienJniBridge.nativeAmbsAbortInflight(host.getHandle());
        }
        try (AlienTouchHost maxDirect = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            check(AlienJniBridge.nativeAmbsCommitDirect(maxDirect.getHandle(), 0xFFFFFFFFL, 0xFFFFFFFFL)
                == AmProtocol.AM_OK, "direct commit accepts inclusive UINT32_MAX epoch and seq");
        }
        try (AlienTouchHost maxAmbs = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            byte[] maxPatch = ambp(0, -1, -1, 2,
                new byte[]{AmProtocol.OP_CREATE, 1, 0, 0, 0, AmProtocol.VIEW_VSTACK, AmProtocol.OP_SET_ROOT, 1, 0, 0, 0});
            long[] out = new long[2];
            check(AlienJniBridge.nativeAmbsFeedChunk(maxAmbs.getHandle(),
                    ambs(0, -1, -1, 0, 1, maxPatch, 0, maxPatch.length), out) == AmProtocol.AM_OK,
                "AMBS feed accepts UINT32_MAX epoch and seq");
            check(out[0] == 0xFFFFFFFFL && out[1] == 0xFFFFFFFFL, "AMBS feed reports unsigned UINT32_MAX tuple");
            check(AlienJniBridge.nativeAmbsCommitCompleted(maxAmbs.getHandle(), 0xFFFFFFFFL, 0xFFFFFFFFL)
                == AmProtocol.AM_OK, "AMBS commit accepts inclusive UINT32_MAX epoch and seq");
        }
    }

    /** Verify nativeReadEffectsInto scratch/overflow/error contracts & AmProtocol.decodeAmef(buf, len) bounds. */
    private static void testReadEffectsInto(byte[] bytecode, int tier) {
        try (AlienTouchHost host = new AlienTouchHost(tier, new HeadlessAndroidBackend())) {
            long h = host.getHandle();
            int[] outLen = new int[]{99};
            expect(IllegalArgumentException.class,
                () -> AlienJniBridge.nativeReadEffectsInto(h, new byte[64], null));
            expect(IllegalArgumentException.class,
                () -> AlienJniBridge.nativeReadEffectsInto(h, new byte[64], new int[0]));

            outLen[0] = 77;
            check(AlienJniBridge.nativeReadEffectsInto(0L, new byte[64], outLen) == null && outLen[0] == 0,
                "nativeReadEffectsInto invalid handle resets outLen[0] to 0");

            check(host.loadBytecode(bytecode) == AmProtocol.AM_OK, "loadBytecode succeeds for readEffectsInto test");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK,
                "initial mount turn succeeds for readEffectsInto test");
            outLen[0] = 55;
            check(AlienJniBridge.nativeReadEffectsInto(h, new byte[64], outLen) == null && outLen[0] == 0,
                "nativeReadEffectsInto with no pending effects returns null and outLen[0] == 0");
            outLen[0] = 44;
            check(AlienJniBridge.nativeReadEffectsInto(h, null, outLen) == null && outLen[0] == 0,
                "nativeReadEffectsInto with null outBuf and no effects returns null and outLen[0] == 0");

            /* AmProtocol.decodeAmef(bytes, len) boundary & slice validation */
            check(AmProtocol.decodeAmef(null, 0).effects.isEmpty(), "decodeAmef(null, 0) returns empty packet");
            check(AmProtocol.decodeAmef(new byte[32], 0).effects.isEmpty(), "decodeAmef(buf, 0) returns empty packet");
            check(AmProtocol.decodeAmef(new byte[32], -1).effects.isEmpty(), "decodeAmef(buf, -1) returns empty packet");
            expect(IllegalArgumentException.class, () -> AmProtocol.decodeAmef(new byte[16], 17));
            expect(IllegalArgumentException.class,
                () -> AmProtocol.decodeAmef(new byte[32], AmProtocol.AM_AMEF_HDR_SIZE - 1));
            byte[] validEmpty = new byte[64];
            AmProtocol.wrU32(validEmpty, 0, AmProtocol.AM_MAGIC_AMEF);
            AmProtocol.wrU16(validEmpty, 4, AmProtocol.AM_PROTO_VERSION);
            AmProtocol.wrU16(validEmpty, 6, 0);
            AmProtocol.wrU32(validEmpty, 8, 7);
            AmProtocol.wrU32(validEmpty, 12, 0);
            AmProtocol.AmEffectPacket pkt = AmProtocol.decodeAmef(validEmpty, AmProtocol.AM_AMEF_HDR_SIZE);
            check(pkt.codeEpoch == 7L && pkt.effects.isEmpty(),
                "decodeAmef(scratchBuf, exactLen) ignores trailing bytes beyond len");
        }
    }

    public static void main(String[] args) throws Exception {
        AlienJniBridge.loadLibrary();
        testForeignFirstCall();
        byte[] bytecode = Files.readAllBytes(Paths.get(args[0]));
        testValidatedPatchOwnership();
        testAmbsGatedTransport();
        for (int tier : new int[]{AlienJniBridge.SLAB_TIER_COMPACT, AlienJniBridge.SLAB_TIER_FEED}) {
            testJniSlices(bytecode, tier);
            testReadEffectsInto(bytecode, tier);
            testHostFailures(bytecode, tier);
            testPhysicsHandlesAndReentrancy(tier);
        }
        System.out.println("[PASS] Android/JNI hardening, COMPACT and FEED tiers");
    }
}
