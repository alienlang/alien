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

    public static void main(String[] args) throws Exception {
        AlienJniBridge.loadLibrary();
        testForeignFirstCall();
        byte[] bytecode = Files.readAllBytes(Paths.get(args[0]));
        testValidatedPatchOwnership();
        for (int tier : new int[]{AlienJniBridge.SLAB_TIER_COMPACT, AlienJniBridge.SLAB_TIER_FEED}) {
            testJniSlices(bytecode, tier);
            testHostFailures(bytecode, tier);
            testPhysicsHandlesAndReentrancy(tier);
        }
        System.out.println("[PASS] Android/JNI hardening, COMPACT and FEED tiers");
    }
}
