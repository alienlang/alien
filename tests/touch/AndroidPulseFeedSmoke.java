package com.alien.touch;

import static com.alien.touch.AlienJniBridge.*;
import static com.alien.touch.AmProtocol.*;

import com.alien.touch.AlienViewBackend.PresentationEntry;
import com.alien.touch.HeadlessAndroidBackend.HeadlessNode;
import java.io.ByteArrayOutputStream;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

/**
 * Live JVM -Xcheck:jni test suite for the AlienTouch Android Host Adapter
 * (14 suites) plus shared package helpers for sibling com.alien.touch tests.
 */
public final class AndroidPulseFeedSmoke {

    static void check(boolean cond, String msg) {
        if (!cond) throw new AssertionError("CHECK FAILED: " + msg);
    }

    static void expectThrows(Class<? extends Throwable> type, Runnable action, String label) {
        try { action.run(); } catch (Throwable e) { if (type.isInstance(e)) return; throw e; }
        throw new AssertionError("Expected " + type.getSimpleName() + " for: " + label);
    }

    static void expectPatchReject(AlienViewReconciler rec, HeadlessAndroidBackend backend,
                                  byte[] patch, int scaleQ4, String label) {
        long before = backend != null ? backend.getMutationCount() : 0L;
        expectThrows(AlienViewReconciler.PatchValidationException.class,
            () -> rec.validatePatch(patch, scaleQ4), label);
        if (backend != null) check(backend.getMutationCount() == before, label + ": Pass 1 mutated backend");
    }

    static void rejectAll(AlienViewReconciler rec, HeadlessAndroidBackend backend, String pfx, byte[]... patches) {
        for (int i = 0; i < patches.length; i++) expectPatchReject(rec, backend, patches[i], 16, pfx + " #" + i);
    }

    static void apply(AlienViewReconciler rec, AlienViewBackend b, byte[] p, int scaleQ4) {
        rec.applyValidated(rec.validatePatch(p, p.length, scaleQ4), b);
    }

    static void apply(AlienViewReconciler rec, AlienViewBackend b, byte[] p) { apply(rec, b, p, 16); }
    static AmbpBuilder bp() { return new AmbpBuilder(); }

    static String repeatChar(char c, int n) {
        char[] arr = new char[n]; Arrays.fill(arr, c); return new String(arr);
    }

    static String repeatStr(String s, int n) {
        StringBuilder sb = new StringBuilder(s.length() * n);
        for (int i = 0; i < n; i++) sb.append(s);
        return sb.toString();
    }

    /** Shared mounted counter check (boot + 12 taps + optional display-scale change). */
    static void verifyMountedCounter(byte[] bc, int slabTier, boolean checkScale) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = (slabTier < 0)
                ? new AlienTouchHost(0, backend) : new AlienTouchHost(0, backend, slabTier)) {
            check(host.loadBytecode(bc) == AM_OK && host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AM_OK, "counter mount");
            HeadlessNode root = backend.getNode(backend.getRootId());
            check(root != null && root.kind == VIEW_VSTACK && root.children.size() == 2, "counter hierarchy");
            long label = root.children.get(0), button = root.children.get(1);
            for (int i = 0; i <= 12; i++) {
                check(("Count: " + i).equals(backend.getNode(label).getText()) && backend.getNodesView().size() == 3, "frame " + i);
                if (i < 12) check(backend.simulateTap(button), "tap " + i);
            }
            if (checkScale) {
                check(host.sendViewport(32, 320 * 16, 640 * 16, 0, 0) == AM_OK
                    && "Count: 12".equals(backend.getNode(label).getText()), "scale change preserved counter");
            }
        }
        check(backend.getNodesView().isEmpty(), "counter cleanup");
    }

    /** Compact AMBP v1 builder shared by Android Java test suites in com.alien.touch. */
    static final class AmbpBuilder {
        private final ByteArrayOutputStream body = new ByteArrayOutputStream();
        private int opCount = 0;

        private void u8(int v) { body.write(v & 0xFF); }
        private void u16(int v) { u8(v); u8(v >>> 8); }
        private void u32(long v) { u16((int) v); u16((int) (v >>> 16)); }
        private void i32(int v) { u32(v & 0xFFFFFFFFL); }
        private void i64(long v) { u32(v & 0xFFFFFFFFL); u32((v >>> 32) & 0xFFFFFFFFL); }

        AmbpBuilder create(long id, int kind) { u8(OP_CREATE); u32(id); u8(kind); opCount++; return this; }
        AmbpBuilder setRoot(long id) { u8(OP_SET_ROOT); u32(id); opCount++; return this; }
        AmbpBuilder removeChild(long p, long c) { u8(OP_REMOVE_CHILD); u32(p); u32(c); opCount++; return this; }
        AmbpBuilder destroy(long id) { u8(OP_DESTROY); u32(id); opCount++; return this; }
        AmbpBuilder insertChild(long p, long c, int idx) { u8(OP_INSERT_CHILD); u32(p); u32(c); u32(idx); opCount++; return this; }
        AmbpBuilder moveChild(long p, long c, int idx) { u8(OP_MOVE_CHILD); u32(p); u32(c); u32(idx); opCount++; return this; }
        AmbpBuilder setPropI32(long id, int prop, int val) { u8(OP_SET_PROP_I32); u32(id); u16(prop); i32(val); opCount++; return this; }
        AmbpBuilder unsetProp(long id, int prop) { u8(OP_UNSET_PROP); u32(id); u16(prop); opCount++; return this; }
        AmbpBuilder bindEvent(long id, int ev, long h) { u8(OP_BIND_EVENT); u32(id); u8(ev); u32(h); opCount++; return this; }
        AmbpBuilder setFrame(long id, int x, int y, int w, int h) { u8(OP_SET_FRAME); u32(id); i32(x); i32(y); i32(w); i32(h); opCount++; return this; }
        AmbpBuilder scrollTo(long id, long y, long j) { u8(OP_SCROLL_TO); u32(id); i64(y); u32(j); opCount++; return this; }
        AmbpBuilder scrollRestore(long id, long y, long j) { u8(OP_SCROLL_RESTORE); u32(id); i64(y); u32(j); opCount++; return this; }

        AmbpBuilder setPropStr(long id, int prop, String s) {
            byte[] utf8 = s.getBytes(StandardCharsets.UTF_8);
            if (utf8.length > 0xFFFF) throw new IllegalArgumentException("AMBP string > 65535 bytes");
            u8(OP_SET_PROP_STR); u32(id); u16(prop); u16(utf8.length);
            body.write(utf8, 0, utf8.length); opCount++; return this;
        }

        AmbpBuilder presentStack(PresentationEntry... entries) {
            if (entries.length > 0xFF) throw new IllegalArgumentException("AMBP presentStack > 255 entries");
            u8(OP_PRESENT_STACK); u8(entries.length);
            for (PresentationEntry pe : entries) {
                byte[] tb = pe.title.getBytes(StandardCharsets.UTF_8);
                if (tb.length > 0xFFFF) throw new IllegalArgumentException("AMBP title > 65535 bytes");
                u32(pe.screenId); u32(pe.rootNodeId); u8(pe.presKind); u16(tb.length);
                body.write(tb, 0, tb.length);
            }
            opCount++; return this;
        }

        AmbpBuilder listWindow(long nid, long lid, long tot, long first, long end, int ih,
                               long ch, long orig, long rest, long sgen, long jseq) {
            u8(OP_LIST_WINDOW); u32(nid); u32(lid); u32(tot); u32(first); u32(end);
            i32(ih); i64(ch); i64(orig); i64(rest); u32(sgen); u32(jseq); opCount++; return this;
        }

        AmbpBuilder addChain(int from, int to, boolean bottomUp) {
            if (from > to || to == Integer.MAX_VALUE) throw new IllegalArgumentException("invalid addChain range");
            for (int i = from; i <= to; i++) create(i, VIEW_BOX);
            if (bottomUp) { for (int i = to - 1; i >= from; i--) insertChild(i, i + 1, 0); }
            else { for (int i = from; i < to; i++) insertChild(i, i + 1, 0); }
            return this;
        }

        byte[] reset(long viewEpoch) { return build(AMBP_FLAG_FULL_RESET, viewEpoch, 1); }
        byte[] inc(long viewEpoch, long frameSeq) { return build(0, viewEpoch, frameSeq); }

        byte[] build(int flags, long viewEpoch, long frameSeq) {
            byte[] b = body.toByteArray(), out = new byte[AM_AMBP_HDR_SIZE + b.length];
            wrU32(out, 0, AM_MAGIC_AMBP & 0xFFFFFFFFL); wrU16(out, 4, AM_PROTO_VERSION);
            wrU16(out, 6, flags); wrU32(out, 8, viewEpoch); wrU32(out, 12, frameSeq); wrU32(out, 16, opCount);
            System.arraycopy(b, 0, out, AM_AMBP_HDR_SIZE, b.length);
            return out;
        }
    }

    private static AmbpBuilder boxRoot2() { return bp().create(2, VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600); }

    private static void mountCounter(AlienTouchHost host, byte[] bc, String tag) {
        check(host.loadBytecode(bc) == AM_OK && host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AM_OK, tag + " mount");
    }

    /* 2. pulse_feed.ambc 10,000-row scroll trace + deterministic hash */
    private static long runPulseFeedTrace(byte[] pulseBc) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        long hash = 0xcbf29ce484222325L, total = 10000L;
        int vpW = 360 * 16, vpH = 640 * 16, itemH = 640;
        long maxScroll = total * itemH - vpH;
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            check(host.loadBytecode(pulseBc) == AM_OK && host.sendViewport(16, vpW, vpH, 0, 0) == AM_OK, "pulse mount");
            HeadlessNode list = backend.findFirstByKind(VIEW_LAZY_LIST);
            check(list != null && list.listWindow != null && list.listWindow.totalItems == total
                && list.listWindow.itemHQ4 == itemH && list.listWindow.firstIdx == 0L && list.listWindow.endIdx >= 16L, "LAZY_LIST");
            hash = (hash ^ backend.computeTreeHash()) * 0x100000001b3L;
            for (int f = 1; f <= 120; f++) {
                long targetY = (f <= 90) ? (maxScroll * f) / 90L
                    : (f <= 115) ? maxScroll - (maxScroll * (f - 90)) / 25L
                    : (f == 120 ? 0L : (long) (f - 115) * 1280L);
                int vel = (f <= 90) ? 512 : (f <= 115 ? -512 : 0);
                check(host.sendScroll(list.id, targetY, vpH, vel) == AM_OK, "pulse scroll @" + f);
                HeadlessNode live = backend.getNode(list.id);
                check(live != null && live.listWindow != null, "list live @" + f);
                HeadlessAndroidBackend.ListWindowState win = live.listWindow;
                long expFirst = targetY / itemH, expEnd = Math.min(total, (targetY + vpH + itemH - 1L) / itemH);
                long rows = win.endIdx - win.firstIdx;
                check(win.firstIdx <= expFirst && win.endIdx >= expEnd && rows <= AM_MAX_LAZY_ROWS
                    && live.children.size() == (int) rows, "window @" + f);
                for (int k = 0; k < live.children.size(); k++) {
                    HeadlessNode row = backend.getNode(live.children.get(k));
                    long expY = win.windowOriginYQ4 - win.logicalBaseYQ4 + (long) k * itemH;
                    check(row != null && ("Pulse " + (win.firstIdx + k)).equals(row.getText()) && row.yQ4 == (int) expY, "row @" + f);
                }
                hash = (hash ^ backend.computeTreeHash()) * 0x100000001b3L;
            }
        }
        return hash;
    }

    /* 3. Deep-offset rebase & atomic mounted-row reprojection (0 frame ops) */
    private static byte[] lazy4ResetPatch(int r0, int w, long total, int ih, long first, long orig, long sg, long js, long ep) {
        AmbpBuilder b = bp().create(1, VIEW_LAZY_LIST);
        for (int k = 0; k < 4; k++) b.create(r0 + k, VIEW_TEXT);
        b.setRoot(1).presentStack();
        for (int k = 0; k < 4; k++) b.insertChild(1, r0 + k, k);
        b.setFrame(1, 0, 0, w, 4 * ih);
        for (int k = 0; k < 4; k++) b.setFrame(r0 + k, 0, k * ih, w, ih);
        return b.listWindow(1, 99, total, first, first + 4, ih, total * ih, orig, orig, sg, js).reset(ep);
    }

    private static void testDeepRebaseAtomicRowReprojection() {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        int scale8x = 128, itemH = 640;
        long total = 200000L, contentH = total * itemH, origin2 = 100000L * itemH;
        apply(rec, backend, lazy4ResetPatch(10, 320 * 16, total, itemH, 0, 0L, 0, 0, 1), scale8x);
        check(backend.getNode(1).listWindow.logicalBaseYQ4 == 0L && backend.getNode(1).surfaceWidthQ4 == 320 * 16
            && backend.getNode(10).yQ4 == 0 && backend.getNode(13).yQ4 == 3 * itemH, "initial lazy4");

        long prevCalls10 = backend.getNode(10).setFrameCalls;
        apply(rec, backend, bp().listWindow(1, 99, total, 100000, 100004, itemH, contentH, origin2, origin2, 1, 7)
            .scrollTo(1, origin2, 7).inc(1, 2), scale8x);
        HeadlessAndroidBackend.ListWindowState w2 = backend.getNode(1).listWindow;
        check(w2.logicalBaseYQ4 > 0L && w2.windowOriginYQ4 == origin2 && w2.restoreScrollYQ4 == origin2
            && w2.jumpSeq == 7L && backend.getNode(1).scrollJumpSeq == 7L && backend.getNode(1).committedScrollYQ4 == origin2
            && backend.getNode(10).setFrameCalls == prevCalls10 + 1L, "rebased window/scroll");
        for (int k = 0; k < 4; k++)
            check(backend.getNode(10 + k).yQ4 == (int) (origin2 - w2.logicalBaseYQ4 + (long) k * itemH), "row " + k);

        apply(rec, backend, lazy4ResetPatch(20, 400 * 16, total, itemH, 100000, origin2, 2, 9, 2), scale8x);
        check(backend.getNode(1).surfaceWidthQ4 == 400 * 16 && backend.getNode(1).scrollTargetYQ4 == origin2
            && backend.getNode(1).scrollJumpSeq == 9L, "FULL_RESET lazy restore");
        System.out.println("[PASS] 3. deep-offset rebase, M-2 width, H-5 restore/jumpSeq & atomic row reprojection (base=" + w2.logicalBaseYQ4 + ")");
    }

    /* 4. TEXT_FIELD paired/unpaired (PROP_TEXT, PROP_TEXT_REV) & TOGGLE */
    private static void testTextFieldAndToggle(byte[] counterBc) {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        apply(rec, backend, bp().create(1, VIEW_VSTACK).create(2, VIEW_TEXT_FIELD).create(3, VIEW_TOGGLE)
            .setRoot(1).presentStack().insertChild(1, 2, 0).insertChild(1, 3, 1)
            .setPropI32(2, PROP_FIELD_ID, 77).setPropI32(2, PROP_TEXT_REV, 1).setPropStr(2, PROP_TEXT, "hello")
            .setPropI32(3, PROP_CHECKED, 1).bindEvent(2, EV_TEXT_CHANGE, 10).bindEvent(3, EV_TOGGLE, 11).reset(1));
        check("hello".equals(backend.getNode(2).getText()) && backend.getNode(2).maxSeenTextRev == 1L && backend.getNode(3).isChecked(), "init");

        apply(rec, backend, bp().setPropI32(2, PROP_TEXT_REV, 3).setPropStr(2, PROP_TEXT, "world").setPropI32(3, PROP_CHECKED, 0).inc(1, 2));
        check("world".equals(backend.getNode(2).getText()) && !backend.getNode(3).isChecked(), "rev 3");
        apply(rec, backend, bp().setPropI32(2, PROP_TEXT_REV, 1).setPropStr(2, PROP_TEXT, "stale").inc(1, 3));
        check("world".equals(backend.getNode(2).getText()), "stale rev 1 ignored");
        apply(rec, backend, bp().setPropStr(2, PROP_TEXT, "text-first-rev5").setPropI32(2, PROP_TEXT_REV, 5).inc(1, 4));
        check("text-first-rev5".equals(backend.getNode(2).getText()) && backend.getNode(2).maxSeenTextRev == 5L, "H-7 rev 5");
        apply(rec, backend, bp().setPropStr(2, PROP_TEXT, "stale-text-first").setPropI32(2, PROP_TEXT_REV, 2).inc(1, 5));
        check("text-first-rev5".equals(backend.getNode(2).getText()), "H-7 stale rev 2 suppressed");

        rejectAll(rec, backend, "TF",
            bp().setPropStr(2, PROP_TEXT, "bad").inc(1, 6), bp().setPropI32(2, PROP_TEXT_REV, 7).inc(1, 6),
            bp().unsetProp(2, PROP_TEXT).inc(1, 6), bp().unsetProp(2, PROP_TEXT_REV).inc(1, 6),
            bp().setPropI32(2, PROP_FIELD_ID, 88).inc(1, 6));
        check("text-first-rev5".equals(rec.getCommittedNode(2).text) && rec.getCommittedNode(2).textRev == 5L, "shadow intact");

        apply(rec, backend, bp().setPropStr(2, PROP_TEXT, "first").setPropI32(2, PROP_TEXT_REV, 11)
            .setPropI32(2, PROP_TEXT_REV, 7).setPropStr(2, PROP_TEXT, "final").inc(1, 6));
        check("final".equals(backend.getNode(2).getText()) && backend.getNode(2).maxSeenTextRev == 7L
            && "final".equals(rec.getCommittedNode(2).text) && rec.getCommittedNode(2).textRev == 7L, "final pair wins");

        try (AlienTouchHost host = new AlienTouchHost(0, new HeadlessAndroidBackend())) {
            mountCounter(host, counterBc, "event smoke");
            long ep = host.getReconciler().getCommittedViewEpoch();
            check(host.sendTextChange(99, 0, "abc", ep) == AM_ERR_STALE_EVENT
                && host.sendTextSubmit(99, 0, "abc", ep) == AM_ERR_STALE_EVENT
                && host.sendToggle(99, 0, true, ep) == AM_ERR_STALE_EVENT
                && host.sendDismissModal(99, 0, 0, ep) == AM_OK
                && host.sendDismissModal(99, 0, 0, ep + 1L) == AM_ERR_STALE_EVENT, "unbound/dismiss");
        }
        System.out.println("[PASS] 4. TEXT_FIELD paired/unpaired validation, stale rev guard & TOGGLE");
    }

    /* 5. PRESENT_STACK, cycle detection, depth > 256 & SCROLL_TO/RESTORE */
    private static void testPresentStackCycleDepthAndScrollTo() {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        apply(rec, backend, bp().create(1, VIEW_VSTACK).create(2, VIEW_BOX).create(3, VIEW_BOX).create(4, VIEW_SCROLL_VIEW).setRoot(1)
            .presentStack(new PresentationEntry(101, 2, PRES_NAV, "Detail"), new PresentationEntry(102, 3, PRES_SHEET, "Modal"))
            .insertChild(1, 4, 0).setPropI32(4, PROP_SCROLL_CONTENT_H, 50000).scrollRestore(4, 1600, 1).reset(1));
        check(backend.getPresentStack().size() == 2 && backend.getPresentStack().get(0).rootNodeId == 2L
            && backend.getPresentStack().get(1).rootNodeId == 3L && backend.getNode(4).scrollTargetYQ4 == 1600L, "push2");

        apply(rec, backend, bp().scrollTo(4, 3200, 2).inc(1, 2));
        check(backend.getNode(4).scrollTargetYQ4 == 3200L && backend.getNode(4).scrollJumpSeq == 2L, "scrollTo");
        rejectAll(rec, backend, "pres/scroll",
            bp().scrollRestore(4, 100, 3).inc(1, 3), bp().scrollTo(4, -16, 3).inc(1, 3), bp().destroy(3).inc(1, 3));

        apply(rec, backend, bp().presentStack().destroy(2).destroy(3).inc(1, 3));
        check(backend.getPresentStack().isEmpty() && backend.getNode(2) == null && backend.getNode(3) == null, "dismiss");

        AmbpBuilder tooDeep = bp().create(1, VIEW_BOX).setRoot(1);
        PresentationEntry[] nine = new PresentationEntry[9];
        for (int i = 0; i < 9; i++) {
            tooDeep.create(10 + i, VIEW_BOX);
            nine[i] = new PresentationEntry(200 + i, 10 + i, PRES_SHEET, "S" + i);
        }
        rejectAll(rec, backend, "graph", tooDeep.presentStack(nine).reset(2),
            bp().create(10, VIEW_BOX).create(11, VIEW_BOX).insertChild(10, 11, 0).insertChild(11, 10, 0).reset(2),
            bp().addChain(1, 257, false).setRoot(1).reset(2));
        System.out.println("[PASS] 5. PRESENT_STACK push/dismiss, depth<=8, cycle, depth<=256 & SCROLL_TO/RESTORE");
    }

    /* 6. Pass 2 exception -> automatic nativeAbort + recovery reset */
    private static void testPass2FaultRecovery(byte[] counterBc) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            mountCounter(host, counterBc, "recovery");
            HeadlessNode root = backend.getNode(backend.getRootId());
            long label = root.children.get(0), button = root.children.get(1);
            check(backend.simulateTap(button) && "Count: 1".equals(backend.getNode(label).getText()), "tap 1");
            backend.injectOneShotFailure(0, "simulated Android View exception");
            check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AM_ERR_DISPATCH_FAILED
                && host.getRecoveryCount() == 1, "Pass 2 recovery");
            HeadlessNode r2 = backend.getNode(backend.getRootId());
            check(r2 != null && r2.children.size() == 2, "recovered tree intact");
            long recLabel = r2.children.get(0), recButton = r2.children.get(1);
            check("Count: 1".equals(backend.getNode(recLabel).getText())
                && backend.simulateTap(recButton) && "Count: 2".equals(backend.getNode(recLabel).getText()), "post-recovery");
        }
        System.out.println("[PASS] 6. Pass 2 backend exception -> automatic nativeAbort + recovery reset");
    }

    /* 7. Wrong-thread guard, reentrant deferred destroy & JNI staged rollback */
    private static void testGuardsAndJniRollback(byte[] counterBc) throws Exception {
        final long h = nativeCreate(0);
        check(h != 0L, "handle create");
        try {
            check(nativeLoadBytecode(h, counterBc) == AM_OK, "load bc");
            AtomicInteger bgCommit = new AtomicInteger(), bgDestroy = new AtomicInteger();
            Thread bg = new Thread(() -> { bgCommit.set(nativeCommit(h, 1L)); bgDestroy.set(nativeDestroy(h)); });
            bg.start(); bg.join();
            check(bgCommit.get() == AM_ERR_WRONG_THREAD && bgDestroy.get() == AM_ERR_WRONG_THREAD, "wrong thread");

            byte[] vp = encodeSingleEvent(0, 0, 0, EV_VIEWPORT, 0, 0, 0, 16, 320 * 16, 640 * 16, 0, 0, 1, null);
            expectThrows(IllegalArgumentException.class, () -> nativeStep(h, vp, new long[2], null), "short outMeta");
            StepResponse ok = step(h, vp);
            check((ok.status == AM_STATUS_MEASURE_PENDING || ok.status == AM_STATUS_PATCH_PENDING)
                && nativeAbort(h, ok.pendingToken, AM_ABORT_VALIDATION) == AM_OK, "staged rollback");
        } finally { check(nativeDestroy(h) == AM_OK, "destroy handle"); }

        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AtomicReference<AlienTouchHost> ref = new AtomicReference<AlienTouchHost>();
        AlienTouchHost host = new AlienTouchHost(0, backend);
        ref.set(host);
        check(host.loadBytecode(counterBc) == AM_OK, "reentrant load");
        backend.setOnNextMutationHook(() -> ref.get().close());
        check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AM_OK && host.isClosed() && backend.getNodesView().isEmpty(), "reentrant close");
        System.out.println("[PASS] 7. wrong-thread guard, reentrant deferred destroy & JNI staged rollback");
    }

    /* 8. Effect read & ack cycle + nativeRegisterAot */
    private static void testEffectsAndRegisterAot(byte[] effectBc) {
        long h = nativeCreate(0); check(h != 0L, "aot handle");
        try { check(nativeRegisterAot(h, "nonexistent_aot") == AM_ERR_INVALID, "unregistered AOT"); }
        finally { check(nativeDestroy(h) == AM_OK, "destroy aot handle"); }
        if (effectBc == null) {
            System.out.println("[PASS] 8. nativeRegisterAot clean rejection (no effect_tap.ambc provided)");
            return;
        }
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(CAP_LOG, backend)) {
            host.setAutoAckEffects(false); mountCounter(host, effectBc, "effect app");
            long button = backend.getNode(backend.getRootId()).children.get(1);
            check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AM_OK, "effect tap 1");
            AmEffectPacket p1 = host.readEffects(), p2 = host.readEffects();
            check(p1.effects.size() == 1 && p2.effects.size() == 1 && p1.effects.get(0).kind == EFF_LOG
                && "log-1".equals(p1.effects.get(0).payloadUtf8) && p1.effects.get(0).effectId == p2.effects.get(0).effectId, "AMEF");

            long eh = host.getHandle(); int[] ol = new int[1]; byte[] fitBuf = new byte[256];
            check(nativeReadEffectsInto(eh, fitBuf, ol) == null && ol[0] >= AM_AMEF_HDR_SIZE, "scratch fit");
            int exact = ol[0];
            AmEffectPacket pFit = decodeAmef(fitBuf, exact);
            check(pFit.effects.size() == 1 && "log-1".equals(pFit.effects.get(0).payloadUtf8), "scratch payload");
            ol[0] = 0; check(nativeReadEffectsInto(eh, new byte[exact], ol) == null && ol[0] == exact, "exact fit");
            ol[0] = 0; byte[] ovf = nativeReadEffectsInto(eh, new byte[exact - 1], ol);
            check(ovf != null && ovf.length == exact && ol[0] == exact, "ovf");
            AmEffectPacket pOvf = decodeAmef(ovf, exact);
            check(pOvf.effects.size() == 1 && "log-1".equals(pOvf.effects.get(0).payloadUtf8), "ovf payload");
            ol[0] = 0; byte[] nr = nativeReadEffectsInto(eh, null, ol);
            check(nr != null && nr.length == exact && ol[0] == exact, "null ovf");

            check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AM_ERR_EFFECTS_PENDING
                && host.ackEffects() == AM_OK && host.readEffects().effects.isEmpty()
                && host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AM_OK, "ack & tap 2");
            AmEffectPacket p3 = host.readEffects();
            check(p3.effects.size() == 1 && "log-2".equals(p3.effects.get(0).payloadUtf8) && host.ackEffects() == AM_OK, "ack 2");
        }
        System.out.println("[PASS] 8. nativeRegisterAot + retryable AMEF read/AM_ERR_EFFECTS_PENDING/ack cycle");
    }

    /* 9. nativeHotReload (Dev vs -DALIEN_TOUCH_RELEASE exclusion) + gesture tape */
    private static void testHotReloadOrReleaseExclusion(byte[] counterBc, byte[] counterV2Bc) {
        if (nativeIsReleaseBuild()) {
            long h = nativeCreate(0), t = nativeCreate(0);
            try {
                check(h != 0L && t != 0L, "release handles");
                expectThrows(UnsatisfiedLinkError.class, () -> hotReload(h, counterBc, null), "release hotReload");
                expectThrows(UnsatisfiedLinkError.class, () -> startGestureTape(t), "release tape");
            } finally {
                int d1 = (h != 0L) ? nativeDestroy(h) : AM_OK, d2 = (t != 0L) ? nativeDestroy(t) : AM_OK;
                check(d1 == AM_OK && d2 == AM_OK, "release destroy");
            }
            System.out.println("[PASS] 9. -DALIEN_TOUCH_RELEASE verified: nativeHotReload + nativeTape* symbols absent (UnsatisfiedLinkError)");
            return;
        }
        byte[] v2 = (counterV2Bc != null) ? counterV2Bc : counterBc;
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            mountCounter(host, counterBc, "reload base");
            HeadlessNode root = backend.getNode(backend.getRootId());
            for (int i = 0; i < 3; i++) check(backend.simulateTap(root.children.get(1)), "pre-reload tap " + i);
            check("Count: 3".equals(backend.getNode(root.children.get(0)).getText()) && host.getActiveCodeEpoch() == 1L
                && host.hotReload(v2) == AM_OK && host.getActiveCodeEpoch() == 2L, "dev hotReload");
            HeadlessNode nr = backend.getNode(backend.getRootId());
            long newLabel = nr.children.get(0), newButton = nr.children.get(1);
            String pfx = (counterV2Bc != null) ? "Reloaded: " : "Count: ";
            check((pfx + "3").equals(backend.getNode(newLabel).getText()) && backend.simulateTap(newButton)
                && (pfx + "4").equals(backend.getNode(newLabel).getText()), "post-reload");
        }
        testGestureTape(counterBc);
        System.out.println("[PASS] 9. dev nativeHotReload state preservation + codeEpoch 1 -> 2");
    }

    private static void testGestureTape(byte[] counterBc) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        int flags = AlienTouchHost.RELOAD_FLAG_DIFF | AlienTouchHost.RELOAD_FLAG_AUTO_MIGRATE;
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            mountCounter(host, counterBc, "tape");
            HeadlessNode root = backend.getNode(backend.getRootId()); long label = root.children.get(0), button = root.children.get(1);
            check(host.gestureTapeCount() == 0 && host.hotReloadReplayTape(counterBc, flags) < 0 && backend.simulateTap(button)
                && host.startGestureTape() == AM_OK && backend.simulateTap(button) && step(host.getHandle(), new byte[]{0, 1, 2}).status < 0
                && backend.simulateTap(button) && host.gestureTapeCount() == 2 && host.startGestureTape() == AM_OK, "tape err + start");
            for (int i = 0; i < 4; i++) check(backend.simulateTap(button), "taped tap " + i);
            long ep = host.getActiveCodeEpoch();
            check(host.gestureTapeCount() == 4 && "Count: 7".equals(backend.getNode(label).getText())
                && host.hotReloadReplayTape(counterBc, flags) == AM_OK && host.getActiveCodeEpoch() == ep + 1L
                && "Count: 7".equals(backend.getNode(label).getText()) && host.gestureTapeCount() == 4
                && backend.simulateTap(button) && host.gestureTapeCount() == 5 && host.stopGestureTape() == AM_OK
                && backend.simulateTap(button) && host.gestureTapeCount() == 5
                && "Count: 9".equals(backend.getNode(label).getText()) && host.hotReloadReplayTape(counterBc, flags) == AM_OK
                && "Count: 8".equals(backend.getNode(label).getText()), "tape replay lifecycle");
        }
        check(backend.getNodesView().isEmpty(), "tape host cleanup");
    }

    /* 10. Sol review remediation regressions (H-1..H-4, H-6..H-8, H-10, M-2, M-4) */
    private static void testSolReconcilerAndJniGuards() {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        rejectAll(rec, backend, "H-1 preBoot",
            bp().create(1, VIEW_BOX).setRoot(1).inc(1, 1),
            bp().create(1, VIEW_BOX).setRoot(1).reset(0),
            bp().create(1, VIEW_BOX).setRoot(1).build(AMBP_FLAG_FULL_RESET, 1, 2));

        apply(rec, backend, bp().create(1, VIEW_VSTACK).create(2, VIEW_BOX).create(3, VIEW_BOX)
            .setRoot(1).insertChild(1, 2, 0).presentStack(new PresentationEntry(50, 3, PRES_SHEET, "Sheet")).reset(1));
        rejectAll(rec, backend, "H-1 seq",
            bp().setPropI32(2, PROP_OPACITY_Q8, 200).inc(1, 1), bp().setPropI32(2, PROP_OPACITY_Q8, 200).inc(1, 3),
            bp().setPropI32(2, PROP_OPACITY_Q8, 200).inc(2, 2), bp().create(1, VIEW_BOX).setRoot(1).reset(1),
            bp().bindEvent(2, EV_TEXT_SUBMIT, 77).inc(1, 2), bp().bindEvent(2, 0, 77).inc(1, 2));

        AlienViewReconciler mr = new AlienViewReconciler(); HeadlessAndroidBackend mb = new HeadlessAndroidBackend();
        apply(mr, mb, bp().create(1, VIEW_BOX).setRoot(1).reset(2));
        check(mr.getCommittedViewEpoch() == 2L && mr.getCommittedFrameSeq() == 1L, "R2 H-1 epoch 2");
        for (long badEp : new long[]{1L, AM_ROLLOVER_LIMIT, AM_ROLLOVER_LIMIT + 1L}) {
            expectPatchReject(mr, mb, bp().create(1, VIEW_BOX).setRoot(1).reset(badEp), 16, "R2 H-1 ep=" + badEp);
            check(mr.getCommittedViewEpoch() == 2L, "R2 H-1 unchanged");
        }
        expectPatchReject(mr, mb, bp().setPropI32(1, PROP_OPACITY_Q8, 200).inc(2, AM_ROLLOVER_LIMIT), 16, "R2 H-1 rollover");
        check(mr.getCommittedViewEpoch() == 2L && mr.getCommittedFrameSeq() == 1L, "R2 H-1 inc unchanged");

        rejectAll(rec, backend, "H-4",
            bp().presentStack().setRoot(3).inc(1, 2), bp().presentStack().insertChild(1, 3, 1).inc(1, 2),
            bp().removeChild(1, 2).setRoot(2).inc(1, 2),
            bp().removeChild(1, 2).presentStack(new PresentationEntry(51, 2, PRES_NAV, "Bad")).inc(1, 2),
            bp().create(50, VIEW_VSTACK).setRoot(50).insertChild(50, 1, 0).inc(1, 2),
            bp().presentStack().destroy(3).create(3, VIEW_BOX).setRoot(3).inc(1, 2));
        apply(rec, backend, bp().presentStack().destroy(3).create(99, VIEW_BOX).setRoot(99)
            .removeChild(1, 2).destroy(2).destroy(1).inc(1, 2));
        check(backend.getRootId() == 99L, "H-4 fresh ID");

        int ih = 640;
        rejectAll(rec, backend, "H-2 lazy",
            bp().create(1, VIEW_LAZY_LIST).setRoot(1).setFrame(1, 0, 0, 320 * 16, 4 * ih).reset(2),
            bp().create(1, VIEW_LAZY_LIST).create(10, VIEW_TEXT).setRoot(1).insertChild(1, 10, 0)
                .setFrame(10, 0, 0, 320 * 16, ih).listWindow(1, 1, 1, 0, 1, ih, ih, 0L, 0L, 0, 0).reset(2),
            bp().create(1, VIEW_LAZY_LIST).create(10, VIEW_TEXT).setRoot(1).insertChild(1, 10, 0)
                .setFrame(1, 0, 0, 320 * 16, ih).listWindow(1, 1, 1, 0, 1, ih, ih, 0L, 0L, 0, 0).reset(2));
        check(nativeCommit(0L, 1L) == AM_ERR_INVALID && nativeCommit(-1L, 1L) == AM_ERR_INVALID
            && nativeCommit(0x8000000000000000L, 1L) == AM_ERR_INVALID
            && nativeDestroy(0x80000001L << 32) == AM_ERR_INVALID, "M-4 handles");
    }

    private static void testSolMeasureAndScrollHost(byte[] counterBc, byte[] pulseBc) {
        HeadlessAndroidBackend eb = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, eb)) {
            mountCounter(host, counterBc, "H-1");
            HeadlessNode root = eb.getNode(eb.getRootId());
            long label = root.children.get(0), button = root.children.get(1);
            check(host.getMeasureEnvGen() == 1L && host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AM_OK
                && "Count: 1".equals(eb.getNode(label).getText()) && host.invalidateMeasureEnvDeferred() == 2L, "H-1 bump");
            long mb = eb.getMutationCount();
            check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AM_ERR_MEASURE_ENV
                && eb.getMutationCount() == mb && "Count: 1".equals(eb.getNode(label).getText())
                && host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AM_OK
                && "Count: 1".equals(eb.getNode(eb.getNode(eb.getRootId()).children.get(0)).getText())
                && host.invalidateMeasureEnv() == AM_OK && host.getMeasureEnvGen() == 3L
                && "Count: 1".equals(eb.getNode(eb.getNode(eb.getRootId()).children.get(0)).getText()), "H-1/H-10");
        }

        HeadlessAndroidBackend sb = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, sb)) {
            int vpW = 360 * 16, vpH = 640 * 16;
            check(host.loadBytecode(pulseBc) == AM_OK && host.sendViewport(16, vpW, vpH, 0, 0) == AM_OK, "H-6 mount");
            HeadlessNode list = sb.findFirstByKind(VIEW_LAZY_LIST);
            check(list != null && list.listWindow != null && list.surfaceWidthQ4 == vpW, "H-6/M-2 list");
            AlienTouchHost.ScrollTrack tr = host.getScrollTrack(list.id);
            check(tr != null && tr.bindIncarnation > 0L
                && host.sendScroll(list.id, 3200L, vpH, 256) == AM_OK && !tr.hasPendingScroll
                && tr.committedLogicalScrollYQ4 == 3200L, "H-6 commit");
            long drops = host.getStaleScrollDropCount(), muts = sb.getMutationCount(), ep = host.getReconciler().getCommittedViewEpoch();
            sb.simulateScrollWithProvenance(list.id, 9600L, vpH, 128, ep, tr.scrollGen + 99L, tr.bindIncarnation);
            sb.simulateScrollWithProvenance(list.id, 9600L, vpH, 128, ep, tr.scrollGen, tr.bindIncarnation + 1L);
            check(host.getStaleScrollDropCount() == drops + 2L && sb.getMutationCount() == muts, "H-6 drops");
            host.invalidateMeasureEnvDeferred();
            list.scrollTargetYQ4 = 9600L; int rb = list.restoreCount;
            check(host.sendScroll(list.id, 9600L, vpH, 512) == AM_ERR_MEASURE_ENV && tr.hasPendingScroll
                && tr.pendingLogicalScrollYQ4 == 9600L && list.scrollTargetYQ4 == 3200L && list.restoreCount == rb + 1, "H-8");

            sb.createView(901L, VIEW_TEXT_FIELD); sb.setPropInt(901L, PROP_TEXT_REV, 1);
            sb.setPropString(901L, PROP_TEXT, "committed-text"); sb.getNode(901L).strProps.put(PROP_TEXT, "uncommitted-edit");
            int tr0 = sb.getNode(901L).restoreCount;
            check(host.sendTextChange(901L, 0L, "uncommitted-edit", ep) == AM_ERR_STALE_EVENT
                && sb.getNode(901L).restoreCount == tr0 + 1 && "committed-text".equals(sb.getNode(901L).getText()), "R2 H-10 text");
            sb.createView(902L, VIEW_TOGGLE); sb.setPropInt(902L, PROP_CHECKED, 1); sb.getNode(902L).intProps.put(PROP_CHECKED, 0);
            int gr0 = sb.getNode(902L).restoreCount;
            check(host.sendToggle(902L, 0L, false, ep) == AM_ERR_STALE_EVENT
                && sb.getNode(902L).restoreCount == gr0 + 1 && sb.getNode(902L).isChecked(), "R2 H-10 toggle");
        }
    }

    private static void testSolStaleWidgets(byte[] counterBc) {
        HeadlessAndroidBackend sb = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, sb)) {
            mountCounter(host, counterBc, "R2 H-10");
            long ep1 = host.getReconciler().getCommittedViewEpoch();
            check(ep1 == 1L && host.sendViewport(32, 320 * 16, 640 * 16, 0, 0) == AM_OK, "ep2 reset");
            long ep2 = host.getReconciler().getCommittedViewEpoch(), seq = host.getReconciler().getCommittedFrameSeq();
            check(ep2 == 2L && seq == 1L, "ep2 seq1");
            long rootId = host.getReconciler().getCommittedRootId();
            long labelId = sb.getNode(rootId).children.get(0), buttonId = sb.getNode(rootId).children.get(1);
            apply(host.getReconciler(), sb, bp().create(901L, VIEW_TEXT_FIELD).create(902L, VIEW_TOGGLE)
                .insertChild(rootId, 901L, 2).insertChild(rootId, 902L, 3)
                .setPropI32(901L, PROP_FIELD_ID, 77).setPropI32(901L, PROP_TEXT_REV, 1)
                .setPropStr(901L, PROP_TEXT, "committed-text").bindEvent(901L, EV_TEXT_CHANGE, 10L)
                .setPropI32(902L, PROP_CHECKED, 1).bindEvent(902L, EV_TOGGLE, 11L).inc(ep2, seq + 1L), host.getCommittedScaleQ4());
            check("committed-text".equals(sb.getNode(901L).getText()) && host.getCommittedTextRev(901L) == 1L
                && "committed-text".equals(host.getCommittedText(901L)) && sb.getNode(902L).isChecked(), "mounted");

            long muts = sb.getMutationCount();
            for (long[] bt : new long[][]{{10L, ep1}, {999L, ep2}, {0L, ep2}}) {
                sb.getNode(901L).strProps.put(PROP_TEXT, "bad-edit"); int r0 = sb.getNode(901L).restoreCount;
                check(host.sendTextChange(901L, bt[0], "bad-edit", bt[1]) == AM_ERR_STALE_EVENT
                    && sb.getNode(901L).restoreCount == r0 + 1 && "committed-text".equals(sb.getNode(901L).getText())
                    && host.getCommittedTextRev(901L) == 1L && "committed-text".equals(host.getCommittedText(901L))
                    && sb.getNode(901L).maxSeenTextRev == 1L && sb.getMutationCount() == muts, "R2 H-10 bad text");
            }
            sb.getNode(901L).strProps.put(PROP_TEXT, "stale-submit"); int sr0 = sb.getNode(901L).restoreCount;
            check(host.sendTextSubmit(901L, 0L, "stale-submit", ep1) == AM_ERR_STALE_EVENT
                && sb.getNode(901L).restoreCount == sr0 + 1 && "committed-text".equals(sb.getNode(901L).getText())
                && host.getCommittedTextRev(901L) == 1L, "R2 H-10 stale submit");
            for (long[] bt : new long[][]{{11L, ep1}, {888L, ep2}, {0L, ep2}}) {
                sb.getNode(902L).intProps.put(PROP_CHECKED, 0); int r0 = sb.getNode(902L).restoreCount;
                check(host.sendToggle(902L, bt[0], false, bt[1]) == AM_ERR_STALE_EVENT
                    && sb.getNode(902L).restoreCount == r0 + 1 && sb.getNode(902L).isChecked()
                    && sb.getMutationCount() == muts, "R2 H-10 bad toggle");
            }
            check(host.sendTap(buttonId, 1L, ep1) == AM_ERR_STALE_EVENT && host.sendTap(buttonId, 999L, ep2) == AM_ERR_STALE_EVENT
                && "Count: 0".equals(sb.getNode(labelId).getText()) && sb.getMutationCount() == muts, "R2 H-10 bad tap");

            host.invalidateMeasureEnvDeferred();
            sb.getNode(901L).strProps.put(PROP_TEXT, "core-rej"); int cr0 = sb.getNode(901L).restoreCount;
            check(host.sendTextChange(901L, 10L, "core-rej", ep2) == AM_ERR_MEASURE_ENV && sb.getNode(901L).restoreCount == cr0 + 1
                && "committed-text".equals(sb.getNode(901L).getText()) && host.getCommittedTextRev(901L) == 1L, "H-8 text");
            sb.getNode(902L).intProps.put(PROP_CHECKED, 0); int cr1 = sb.getNode(902L).restoreCount;
            check(host.sendToggle(902L, 11L, false, ep2) == AM_ERR_MEASURE_ENV
                && sb.getNode(902L).restoreCount == cr1 + 1 && sb.getNode(902L).isChecked(), "H-8 toggle");
        }
    }

    /* 11. R15 M-6 + Neon MEDIUM-1: Pass 2 skips ops on destroyed/re-created ids */
    private static void applyStrict(byte[] patch, String label, long liveId, int liveKind) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AtomicInteger violations = new AtomicInteger();
        AlienViewBackend strict = (AlienViewBackend) Proxy.newProxyInstance(
            AlienViewBackend.class.getClassLoader(), new Class<?>[]{AlienViewBackend.class},
            (p, m, args) -> {
                String nm = m.getName();
                boolean win = nm.equals("setListWindow"), scr = nm.equals("scrollTo") || nm.equals("scrollRestore");
                if (nm.equals("setFrame") || win || scr) {
                    HeadlessNode n = backend.getNode((Long) args[0]);
                    if (n == null || (win && n.kind != VIEW_LAZY_LIST)
                        || (scr && n.kind != VIEW_LAZY_LIST && n.kind != VIEW_SCROLL_VIEW)) violations.incrementAndGet();
                }
                try { return m.invoke(backend, args); } catch (InvocationTargetException e) { throw e.getCause(); }
            });
        apply(new AlienViewReconciler(), strict, patch);
        HeadlessNode n = backend.getNode(1);
        check(violations.get() == 0 && (liveKind < 0 ? n == null : (n != null && n.kind == liveKind))
            && backend.getNode(liveId) != null, label);
    }

    private static void testR15DestroyedTargets() {
        applyStrict(boxRoot2().create(1, VIEW_LAZY_LIST).listWindow(1, 42, 10, 0, 0, 640, 6400, 0, 0, 0, 0)
            .setFrame(1, 0, 0, 1600, 800).destroy(1).reset(1), "LIST_WINDOW->DESTROY", 2, -1);
        applyStrict(boxRoot2().create(1, VIEW_SCROLL_VIEW).setFrame(1, 0, 0, 1600, 800).scrollTo(1, 160, 1)
            .destroy(1).reset(1), "SCROLL_TO->DESTROY", 2, -1);
        applyStrict(boxRoot2().create(1, VIEW_SCROLL_VIEW).scrollRestore(1, 0, 1).destroy(1).reset(1), "RESTORE->DESTROY", 2, -1);
        applyStrict(boxRoot2().create(1, VIEW_LAZY_LIST).listWindow(1, 42, 10, 0, 0, 640, 6400, 0, 0, 0, 0)
            .destroy(1).create(1, VIEW_BOX).insertChild(2, 1, 0).setFrame(1, 0, 0, 1600, 800).reset(1), "->BOX", 2, VIEW_BOX);
        applyStrict(boxRoot2().create(1, VIEW_SCROLL_VIEW).scrollTo(1, 160, 1).destroy(1).create(1, VIEW_TEXT)
            .insertChild(2, 1, 0).setFrame(1, 0, 0, 1600, 800).reset(1), "->TEXT", 2, VIEW_TEXT);

        HeadlessAndroidBackend b1 = new HeadlessAndroidBackend(), b2 = new HeadlessAndroidBackend();
        apply(new AlienViewReconciler(), b1, boxRoot2().create(1, VIEW_SCROLL_VIEW).scrollTo(1, 160, 1).destroy(1)
            .create(1, VIEW_SCROLL_VIEW).insertChild(2, 1, 0).setFrame(1, 0, 0, 1600, 800).reset(1));
        check(b1.getNode(1) != null && b1.getNode(1).scrollTargetYQ4 == 0L && b1.getNode(1).scrollJumpSeq == 0L, "M1 SV");
        apply(new AlienViewReconciler(), b2, boxRoot2().create(1, VIEW_BOX).setFrame(1, 16, 32, 320, 480).destroy(1)
            .create(1, VIEW_BOX).insertChild(2, 1, 0).setFrame(1, 0, 0, 640, 160).reset(1));
        check(b2.getNode(1) != null && b2.getNode(1).setFrameCalls == 1L && b2.getNode(1).xQ4 == 0 && b2.getNode(1).wQ4 == 640, "M1 BOX");

        try {
            new AlienViewReconciler().validatePatch(boxRoot2().create(1, VIEW_TEXT_FIELD).setPropI32(1, PROP_FIELD_ID, 7)
                .setPropStr(1, PROP_TEXT, "stale").destroy(1).create(1, VIEW_TEXT_FIELD).insertChild(2, 1, 0)
                .setPropI32(1, PROP_FIELD_ID, 7).setPropI32(1, PROP_TEXT_REV, 1).setFrame(1, 0, 0, 1600, 320).reset(1), 16);
            throw new AssertionError("MEDIUM-1: unpaired PROP_TEXT_REV accepted");
        } catch (AlienViewReconciler.PatchValidationException e) {
            check(e.getMessage().contains("PROP_TEXT_REV without paired PROP_TEXT"), "MEDIUM-1 msg: " + e.getMessage());
        }
        new AlienViewReconciler().validatePatch(boxRoot2().create(1, VIEW_TEXT_FIELD).setPropI32(1, PROP_FIELD_ID, 7)
            .setPropStr(1, PROP_TEXT, "stale").destroy(1).create(1, VIEW_TEXT_FIELD).insertChild(2, 1, 0)
            .setPropI32(1, PROP_FIELD_ID, 7).setPropStr(1, PROP_TEXT, "fresh").setPropI32(1, PROP_TEXT_REV, 1)
            .setFrame(1, 0, 0, 1600, 320).reset(1), 16);
        System.out.println("[PASS] 11. R15 M-6 + Neon MEDIUM-1: Pass 2 skips setFrame/setListWindow/scrollTo on destroyed, re-kinded or re-created ids");
    }

    /* 12. Malformed AMBP / AMEV / AMBC / AMEF wire-packet fuzzing + JNI scratch rollback */
    private static int randInt(long[] s, int bound) {
        long x = s[0]; x ^= (x << 13); x ^= (x >>> 7); x ^= (x << 17); s[0] = x;
        return (int) Long.remainderUnsigned(x, bound);
    }

    private static byte[] randBytes(long[] rng, int len) {
        byte[] b = new byte[len];
        for (int j = 0; j < len; j++) b[j] = (byte) randInt(rng, 256);
        return b;
    }

    private static void testMalformedAmbpFuzz(long[] rng) {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        apply(rec, backend, bp().create(1, VIEW_VSTACK).create(2, VIEW_TEXT).create(3, VIEW_TEXT_FIELD)
            .setRoot(1).presentStack().insertChild(1, 2, 0).insertChild(1, 3, 1)
            .setPropStr(2, PROP_TEXT, "alive").setPropI32(3, PROP_FIELD_ID, 11).setPropI32(3, PROP_TEXT_REV, 1)
            .setPropStr(3, PROP_TEXT, "ok").setFrame(1, 0, 0, 5120, 10240).setFrame(2, 0, 0, 5120, 320)
            .setFrame(3, 0, 320, 5120, 480).reset(1));
        long mutsBefore = backend.getMutationCount(), hashBefore = backend.computeTreeHash();
        byte[] incSeed = bp().setPropStr(2, PROP_TEXT, "next-label")
            .setPropI32(3, PROP_TEXT_REV, 3).setPropStr(3, PROP_TEXT, "edited").inc(1, 2);
        for (int cut = 0; cut < incSeed.length; cut++) expectPatchReject(rec, backend, Arrays.copyOf(incSeed, cut), 16, "trunc@" + cut);
        for (int i = 0; i < 300; i++) {
            byte[] bad;
            if (i < 120) {
                bad = randBytes(rng, randInt(rng, 256));
                if (bad.length >= AM_AMBP_HDR_SIZE && (i % 2 == 0)) {
                    wrU32(bad, 0, AM_MAGIC_AMBP & 0xFFFFFFFFL); wrU16(bad, 4, AM_PROTO_VERSION); wrU16(bad, 6, 0);
                    wrU32(bad, 8, 1L); wrU32(bad, 12, 2L); wrU32(bad, 16, 1L + randInt(rng, 16));
                }
            } else {
                bad = incSeed.clone(); int mode = i % 5;
                if (mode == 0) wrU16(bad, 6, 0x0002 << randInt(rng, 14));
                else if (mode == 1) { bad = Arrays.copyOf(bad, bad.length + 1); bad[bad.length - 1] = 0x55; }
                else if (mode == 2) bad[AM_AMBP_HDR_SIZE] = (byte) (0x10 + randInt(rng, 200));
                else if (mode == 3) {
                    for (int p = AM_AMBP_HDR_SIZE; p + 4 < bad.length; p++)
                        if (bad[p] == 'n' && bad[p + 1] == 'e' && bad[p + 2] == 'x') {
                            bad[p] = (byte) 0xED; bad[p + 1] = (byte) 0xA0; bad[p + 2] = (byte) 0x80; break;
                        }
                } else {
                    bad = bp().create(99, VIEW_TEXT_FIELD).insertChild(1, 99, 2).setPropI32(99, PROP_FIELD_ID, 11)
                        .setPropI32(99, PROP_TEXT_REV, 1).setPropStr(99, PROP_TEXT, "dup").inc(1, 2);
                }
            }
            try { rec.validatePatch(bad, 16); } catch (AlienViewReconciler.PatchValidationException expected) {}
            check(backend.getMutationCount() == mutsBefore && backend.computeTreeHash() == hashBefore, "AMBP fuzz @" + i);
        }
        apply(rec, backend, incSeed);
        check("next-label".equals(backend.getNode(2).getText()) && "edited".equals(backend.getNode(3).getText()), "post fuzz");
    }

    private static void testMalformedWirePacketFuzz(byte[] counterBc) {
        long[] rng = {0x9e3779b97f4a7c15L};
        testMalformedAmbpFuzz(rng);

        long h = nativeCreate(0); check(h != 0L, "fuzz handle");
        try {
            for (int i = 0; i < 60; i++) {
                byte[] badBc = i < 25 ? Arrays.copyOf(counterBc, i) : counterBc.clone();
                if (i >= 25) badBc[randInt(rng, Math.min(48, badBc.length))] ^= 0xFF;
                check(nativeLoadBytecode(h, badBc) != AM_OK || i >= 25, "truncated AMBC");
            }
        } finally { check(nativeDestroy(h) == AM_OK, "destroy ambc fuzz"); }

        long h2 = nativeCreate(0);
        check(h2 != 0L && nativeLoadBytecode(h2, counterBc) == AM_OK, "amev fuzz handle");
        try {
            long[] extMeta = new long[META_EXT_LEN]; int[] receipts = new int[RECEIPTS_BUF_LEN];
            byte[] tiny = new byte[8], scratch = new byte[4096];
            byte[] vp = encodeSingleEvent(0, 0, 0, EV_VIEWPORT, 0, 0, 0, 16, 320 * 16, 640 * 16, 0, 0, 1, null);
            expectThrows(IllegalArgumentException.class, () -> nativeStepInto(h2, vp, vp.length, new long[4], receipts, tiny), "short meta");
            for (int badLen : new int[]{vp.length + 1, -1}) {
                nativeStepInto(h2, vp, badLen, extMeta, receipts, tiny);
                check(extMeta[META_STATUS] == AM_ERR_INVALID, "bad amevLen " + badLen);
            }
            byte[] ov = nativeStepInto(h2, vp, vp.length, extMeta, receipts, tiny);
            int st = (int) extMeta[META_STATUS];
            check((st == AM_STATUS_MEASURE_PENDING || st == AM_STATUS_PATCH_PENDING) && ov != null
                && ov.length == (int) extMeta[META_PAYLOAD_LEN]
                && nativeAbort(h2, extMeta[META_TOKEN], AM_ABORT_VALIDATION) == AM_OK, "overflow");
            for (int i = 0; i < 150; i++) {
                byte[] badEv = randBytes(rng, randInt(rng, 180));
                if (badEv.length >= AM_AMEV_HDR_SIZE && (i % 2 == 0)) {
                    wrU32(badEv, 0, AM_MAGIC_AMEV & 0xFFFFFFFFL); wrU16(badEv, 4, AM_PROTO_VERSION); wrU16(badEv, 6, 0x0008);
                }
                nativeStepInto(h2, badEv, badEv.length, extMeta, receipts, scratch);
                int rs = (int) extMeta[META_STATUS];
                if (rs == AM_STATUS_MEASURE_PENDING || rs == AM_STATUS_PATCH_PENDING)
                    nativeAbort(h2, extMeta[META_TOKEN], AM_ABORT_VALIDATION);
                else check(rs < 0, "malformed AMEV");
            }
        } finally { check(nativeDestroy(h2) == AM_OK, "destroy amev fuzz"); }

        for (int i = 0; i < 120; i++) {
            byte[] badEf = randBytes(rng, 1 + randInt(rng, 128));
            if (badEf.length >= AM_AMEF_HDR_SIZE && (i % 2 == 0)) {
                wrU32(badEf, 0, AM_MAGIC_AMEF & 0xFFFFFFFFL); wrU16(badEf, 4, AM_PROTO_VERSION);
                wrU16(badEf, 6, (i % 4 == 0) ? 1 : 0); wrU32(badEf, 12, (i % 4 == 2) ? 999L : 1L);
            }
            boolean rej = false;
            try { decodeAmef(badEf); } catch (IllegalArgumentException e) { rej = true; }
            check(rej || badEf.length >= 24, "malformed AMEF");
        }
        System.out.println("[PASS] 12. malformed AMBP/AMEV/AMBC/AMEF wire-packet fuzzing (600+ cases) + JNI scratch rollback");
    }

    /* 13. UTF-8 / emoji / ZWJ / embedded NUL / surrogate / overlong edge cases */
    private static void testUtf8EmojiSurrogateEdges(byte[] counterBc) {
        String[] valid = {
            "", "\u0000", "a\u0000\u007F", "\u0080\u07FF\u0800\uD7FF\uE000\uFFFF", "a\u0000\uD83D\uDE42z",
            "\uD83D\uDC68\u200D\uD83D\uDC69\u200D\uD83D\uDC67\u200D\uD83D\uDC66",
            "\uD83C\uDDEF\uD83C\uDDF5\u65E5\u672C\u8A9E\u0000\u30C6\u30B9\u30C8",
            new String(Character.toChars(0x10000)) + new String(Character.toChars(0x10FFFF))
        };
        for (String s : valid) { byte[] u = encodeUtf8(s); check(s.equals(decodeUtf8Strict(u, 0, u.length)), "UTF-8 rt"); }
        AlienViewReconciler rec = new AlienViewReconciler(); HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AmbpBuilder b = bp().create(1, VIEW_VSTACK).setRoot(1);
        for (int i = 0; i < valid.length; i++) b.create(10 + i, VIEW_TEXT).insertChild(1, 10 + i, i).setPropStr(10 + i, PROP_TEXT, valid[i]);
        b.create(50, VIEW_BOX).presentStack(new PresentationEntry(1, 50, PRES_SHEET, valid[5]));
        apply(rec, backend, b.reset(1));
        for (int i = 0; i < valid.length; i++) check(valid[i].equals(backend.getNode(10 + i).getText()), "AMBP UTF-8 @" + i);
        check(valid[5].equals(backend.getPresentStack().get(0).title), "PRESENT_STACK ZWJ");

        byte[][] inv = {
            {(byte)0x80}, {(byte)0xBF}, {(byte)0xC0,(byte)0x80}, {(byte)0xC1,(byte)0xBF}, {(byte)0xC2}, {(byte)0xC2,(byte)0x41},
            {(byte)0xE0,(byte)0x80,(byte)0x80}, {(byte)0xE0,(byte)0x9F,(byte)0xBF}, {(byte)0xE0,(byte)0xA0},
            {(byte)0xED,(byte)0xA0,(byte)0x80}, {(byte)0xED,(byte)0xAF,(byte)0xBF}, {(byte)0xED,(byte)0xB0,(byte)0x80},
            {(byte)0xED,(byte)0xBF,(byte)0xBF}, {(byte)0xED,(byte)0xA0,(byte)0xBD,(byte)0xED,(byte)0xB8,(byte)0x80},
            {(byte)0xF0,(byte)0x80,(byte)0x80,(byte)0x80}, {(byte)0xF0,(byte)0x8F,(byte)0xBF,(byte)0xBF}, {(byte)0xF0,(byte)0x9F,(byte)0x98},
            {(byte)0xF4,(byte)0x90,(byte)0x80,(byte)0x80}, {(byte)0xF5,(byte)0x80,(byte)0x80,(byte)0x80},
            {(byte)0xFE}, {(byte)0xFF}, {'a',(byte)0xED,(byte)0xA0,(byte)0x80,'z'}
        };
        for (int i = 0; i < inv.length; i++) {
            final byte[] v = inv[i];
            expectThrows(IllegalArgumentException.class, () -> decodeUtf8Strict(v, 0, v.length), "inv UTF-8 @" + i);
        }
        long h = nativeCreate(0); check(h != 0L && nativeLoadBytecode(h, counterBc) == AM_OK, "utf8 jni");
        try {
            byte[] badEv = new byte[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE + 3];
            wrU32(badEv, 0, AM_MAGIC_AMEV & 0xFFFFFFFFL); wrU16(badEv, 4, AM_PROTO_VERSION);
            wrU32(badEv, 8, 1L); wrU32(badEv, 12, 1L); wrU32(badEv, 16, 1L);
            int r = AM_AMEV_HDR_SIZE; badEv[r] = (byte) EV_TEXT_CHANGE; wrU16(badEv, r + 2, 3);
            badEv[r + AM_AMEV_REC_HDR_SIZE] = (byte) 0xED; badEv[r + AM_AMEV_REC_HDR_SIZE + 1] = (byte) 0xA0;
            badEv[r + AM_AMEV_REC_HDR_SIZE + 2] = (byte) 0x80;
            check(step(h, badEv).status < 0, "JNI lone surrogate");
        } finally { check(nativeDestroy(h) == AM_OK, "destroy utf8 jni"); }
        check(lazyLogicalBaseQ4(Long.MAX_VALUE, 640L, Long.MAX_VALUE, 128L) >= 0L
            && !lazyIsViewportCovered(Long.MAX_VALUE, Long.MAX_VALUE, 640L, 0L, 8388608L, 0L, 640L), "saturating");
        System.out.println("[PASS] 13. UTF-8 / emoji / ZWJ / embedded NUL / surrogate / overlong edge cases");
    }

    /* 14. Nested PRESENT_STACK + LAZY_LIST (8x rebase) + TEXT_FIELD + scale-reset stress */
    private static long runNestedStressOnce() {
        AlienViewReconciler rec = new AlienViewReconciler(); HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        long hash = 0xcbf29ce484222325L, total = 150000L, nextId = 100L, epoch = 0L;
        int itemH = 640, listW = 320 * 16, listH = 4 * itemH; long contentH = total * itemH;
        int[] scales = {128, 16, 64, 128}, depthPlan = {1, 4, 8, 2, 0};
        for (int c = 0; c < scales.length; c++) {
            int scale = scales[c]; epoch++; long seq = 1L;
            long rootId = nextId++, mainList = nextId++, mainTf = nextId++, mainToggle = nextId++;
            long[] mainRows = {nextId++, nextId++, nextId++, nextId++};
            AmbpBuilder boot = bp().create(rootId, VIEW_VSTACK).create(mainList, VIEW_LAZY_LIST)
                .create(mainTf, VIEW_TEXT_FIELD).create(mainToggle, VIEW_TOGGLE);
            for (long r : mainRows) boot.create(r, VIEW_TEXT);
            boot.setRoot(rootId).presentStack().insertChild(rootId, mainList, 0).insertChild(rootId, mainTf, 1).insertChild(rootId, mainToggle, 2);
            for (int k = 0; k < 4; k++) boot.insertChild(mainList, mainRows[k], k);
            boot.setPropI32(mainTf, PROP_FIELD_ID, 501).setPropI32(mainTf, PROP_TEXT_REV, 1)
                .setPropStr(mainTf, PROP_TEXT, "init-\uD83D\uDE80-" + c).setPropI32(mainToggle, PROP_CHECKED, c & 1)
                .setFrame(rootId, 0, 0, listW, listH + 960).setFrame(mainList, 0, 0, listW, listH)
                .setFrame(mainTf, 0, listH, listW, 480).setFrame(mainToggle, 0, listH + 480, 960, 480);
            for (int k = 0; k < 4; k++) boot.setFrame(mainRows[k], 0, k * itemH, listW, itemH).setPropStr(mainRows[k], PROP_TEXT, "MainRow " + k);
            apply(rec, backend, boot.listWindow(mainList, 10L, total, 0L, 4L, itemH, contentH, 0L, 0L, 0L, 0L).reset(epoch), scale);
            check(backend.getNodesView().size() == 8 && rec.getCommittedNodeCount() == 8, "stress boot == 8");

            long[] mRoots = new long[8], mLists = new long[8], mR0 = new long[8], mR1 = new long[8], mTfs = new long[8];
            PresentationEntry[] allEntries = new PresentationEntry[8];
            int curDepth = 0;
            for (int s = 0; s < depthPlan.length; s++) {
                seq++; int target = depthPlan[s]; AmbpBuilder step = bp();
                if (target > curDepth) {
                    for (int d = curDepth; d < target; d++) {
                        mRoots[d] = nextId++; mLists[d] = nextId++; mR0[d] = nextId++; mR1[d] = nextId++; mTfs[d] = nextId++;
                        allEntries[d] = new PresentationEntry(2000L + d, mRoots[d], PRES_NAV + (d % 3), "Modal-" + d + "-\uD83D\uDD25");
                        step.create(mRoots[d], VIEW_VSTACK).create(mLists[d], VIEW_LAZY_LIST).create(mR0[d], VIEW_TEXT)
                            .create(mR1[d], VIEW_TEXT).create(mTfs[d], VIEW_TEXT_FIELD)
                            .insertChild(mRoots[d], mLists[d], 0).insertChild(mRoots[d], mTfs[d], 1)
                            .insertChild(mLists[d], mR0[d], 0).insertChild(mLists[d], mR1[d], 1)
                            .setPropI32(mTfs[d], PROP_FIELD_ID, 600 + d).setPropI32(mTfs[d], PROP_TEXT_REV, 1)
                            .setPropStr(mTfs[d], PROP_TEXT, "modal-tf-" + d).setFrame(mRoots[d], 0, 0, listW, 2000)
                            .setFrame(mLists[d], 0, 0, listW, 2 * itemH).setFrame(mR0[d], 0, 0, listW, itemH)
                            .setFrame(mR1[d], 0, itemH, listW, itemH).setFrame(mTfs[d], 0, 2 * itemH, listW, 480)
                            .listWindow(mLists[d], 100L + d, 50L, 0L, 2L, itemH, 50L * itemH, 0L, 0L, 0L, 0L);
                    }
                    step.presentStack(Arrays.copyOf(allEntries, target));
                } else {
                    step.presentStack(Arrays.copyOf(allEntries, target));
                    for (int d = target; d < curDepth; d++) {
                        step.removeChild(mLists[d], mR0[d]).removeChild(mLists[d], mR1[d]).removeChild(mRoots[d], mLists[d])
                            .removeChild(mRoots[d], mTfs[d]).destroy(mR0[d]).destroy(mR1[d]).destroy(mLists[d]).destroy(mTfs[d]).destroy(mRoots[d]);
                    }
                }
                curDepth = target;
                long first = (long) (s + 1) * 25000L, origin = first * itemH; int rev = s * 2 + 3;
                step.listWindow(mainList, 10L, total, first, first + 4L, itemH, contentH, origin, origin, s + 1L, s + 1L)
                    .scrollTo(mainList, origin, s + 1L);
                if ((s & 1) == 0) step.setPropI32(mainTf, PROP_TEXT_REV, rev).setPropStr(mainTf, PROP_TEXT, "rev-first-\u65E5\u672C-" + s);
                else step.setPropStr(mainTf, PROP_TEXT, "txt-first-\uD83E\uDD8A-" + s).setPropI32(mainTf, PROP_TEXT_REV, rev);
                apply(rec, backend, step.inc(epoch, seq), scale);
                int expN = 8 + curDepth * 5;
                check(backend.getNodesView().size() == expN && rec.getCommittedNodeCount() == expN && backend.getPresentStack().size() == curDepth, "stress counts");
                HeadlessAndroidBackend.ListWindowState win = backend.getNode(mainList).listWindow;
                for (int k = 0; k < 4; k++) check(backend.getNode(mainRows[k]).yQ4 == (int) (win.windowOriginYQ4 - win.logicalBaseYQ4 + (long) k * itemH), "row");
                hash = (hash ^ backend.computeTreeHash()) * 0x100000001b3L;
            }
            check(backend.getNodesView().size() == 8 && rec.getCommittedNodeCount() == 8, "post-dismiss");
        }
        return hash;
    }

    public static void main(String[] argv) throws Exception {
        check(argv.length >= 2 && argv.length <= 4,
            "usage: AndroidPulseFeedSmoke COUNTER.ambc PULSE_FEED.ambc [COUNTER_V2.ambc] [EFFECT_TAP.ambc]");
        byte[] counterBc = Files.readAllBytes(Paths.get(argv[0])), pulseBc = Files.readAllBytes(Paths.get(argv[1]));
        byte[] counterV2Bc = (argv.length >= 3) ? Files.readAllBytes(Paths.get(argv[2])) : null;
        byte[] effectBc = (argv.length >= 4) ? Files.readAllBytes(Paths.get(argv[3])) : null;
        loadLibrary();

        verifyMountedCounter(counterBc, -1, false);
        System.out.println("[PASS] 1. counter.ambc boot + 12 taps");
        long h1 = runPulseFeedTrace(pulseBc), h2 = runPulseFeedTrace(pulseBc);
        check(h1 == h2 && h1 != 0L, "pulse_feed deterministic hash mismatch");
        System.out.println("[PASS] 2. pulse_feed.ambc 120 scroll frames (10,000 items, deterministic hash=0x" + Long.toHexString(h1) + ")");
        testDeepRebaseAtomicRowReprojection();
        testTextFieldAndToggle(counterBc);
        testPresentStackCycleDepthAndScrollTo();
        testPass2FaultRecovery(counterBc);
        testGuardsAndJniRollback(counterBc);
        testEffectsAndRegisterAot(effectBc);
        testHotReloadOrReleaseExclusion(counterBc, counterV2Bc);
        testSolReconcilerAndJniGuards();
        testSolMeasureAndScrollHost(counterBc, pulseBc);
        testSolStaleWidgets(counterBc);
        System.out.println("[PASS] 10. Sol remediation regressions (H-1..H-4, H-6..H-8, H-10, M-2, M-4)");
        testR15DestroyedTargets();
        testMalformedWirePacketFuzz(counterBc);
        testUtf8EmojiSurrogateEdges(counterBc);
        long s1 = runNestedStressOnce(), s2 = runNestedStressOnce();
        check(s1 == s2 && s1 != 0L, "nested stress deterministic hash mismatch");
        System.out.println("[PASS] 14. nested PRESENT_STACK (depth 0..8) + LAZY_LIST (8x rebase) + TEXT_FIELD + scale-reset stress (hash=0x" + Long.toHexString(s1) + ")");
        System.out.println("[PASS] AndroidPulseFeedSmoke: ALL 14 suites passed under -Xcheck:jni ("
            + (nativeIsReleaseBuild() ? "RELEASE" : "DEV") + " build)");
    }
}
