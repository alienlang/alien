package com.alien.touch;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

/**
 * Comprehensive live JVM -Xcheck:jni test suite for the full AlienTouch
 * Android Host Adapter (am_jni_bridge.c, AmProtocol, AlienJniBridge,
 * AlienViewReconciler, AlienTouchHost, HeadlessAndroidBackend).
 *
 * Usage:
 *   java -Xcheck:jni -Djava.library.path=... com.alien.touch.AndroidPulseFeedSmoke \
 *        COUNTER.ambc PULSE_FEED.ambc [COUNTER_V2.ambc] [EFFECT_TAP.ambc]
 */
public final class AndroidPulseFeedSmoke {

    private static void check(boolean cond, String msg) {
        if (!cond) {
            throw new AssertionError("CHECK FAILED: " + msg);
        }
    }

    static void expectPatchReject(AlienViewReconciler rec, HeadlessAndroidBackend backend,
                                  byte[] patch, int scaleQ4, String label) {
        long before = backend != null ? backend.getMutationCount() : 0L;
        try {
            rec.validatePatch(patch, scaleQ4);
        } catch (AlienViewReconciler.PatchValidationException expected) {
            if (backend != null) check(backend.getMutationCount() == before, label + ": Pass 1 rejection mutated backend");
            return;
        }
        throw new AssertionError("Expected PatchValidationException for: " + label);
    }

    static String repeatChar(char c, int n) {
        char[] arr = new char[n];
        java.util.Arrays.fill(arr, c);
        return new String(arr);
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

        AmbpBuilder create(long id, int kind) { u8(AmProtocol.OP_CREATE); u32(id); u8(kind); opCount++; return this; }
        AmbpBuilder setRoot(long id) { u8(AmProtocol.OP_SET_ROOT); u32(id); opCount++; return this; }
        AmbpBuilder removeChild(long p, long c) { u8(AmProtocol.OP_REMOVE_CHILD); u32(p); u32(c); opCount++; return this; }
        AmbpBuilder destroy(long id) { u8(AmProtocol.OP_DESTROY); u32(id); opCount++; return this; }
        AmbpBuilder insertChild(long p, long c, int idx) { u8(AmProtocol.OP_INSERT_CHILD); u32(p); u32(c); u32(idx); opCount++; return this; }
        AmbpBuilder moveChild(long p, long c, int idx) { u8(AmProtocol.OP_MOVE_CHILD); u32(p); u32(c); u32(idx); opCount++; return this; }
        AmbpBuilder setPropI32(long id, int prop, int val) { u8(AmProtocol.OP_SET_PROP_I32); u32(id); u16(prop); i32(val); opCount++; return this; }
        AmbpBuilder unsetProp(long id, int prop) { u8(AmProtocol.OP_UNSET_PROP); u32(id); u16(prop); opCount++; return this; }
        AmbpBuilder bindEvent(long id, int ev, long h) { u8(AmProtocol.OP_BIND_EVENT); u32(id); u8(ev); u32(h); opCount++; return this; }
        AmbpBuilder setFrame(long id, int x, int y, int w, int h) { u8(AmProtocol.OP_SET_FRAME); u32(id); i32(x); i32(y); i32(w); i32(h); opCount++; return this; }
        AmbpBuilder scrollTo(long id, long y, long j) { u8(AmProtocol.OP_SCROLL_TO); u32(id); i64(y); u32(j); opCount++; return this; }
        AmbpBuilder scrollRestore(long id, long y, long j) { u8(AmProtocol.OP_SCROLL_RESTORE); u32(id); i64(y); u32(j); opCount++; return this; }

        AmbpBuilder setPropStr(long id, int prop, String s) {
            byte[] utf8 = s.getBytes(StandardCharsets.UTF_8);
            if (utf8.length > 0xFFFF) throw new IllegalArgumentException("AMBP string > 65535 bytes");
            u8(AmProtocol.OP_SET_PROP_STR); u32(id); u16(prop); u16(utf8.length);
            body.write(utf8, 0, utf8.length); opCount++; return this;
        }

        AmbpBuilder presentStack(AlienViewBackend.PresentationEntry... entries) {
            if (entries.length > 0xFF) throw new IllegalArgumentException("AMBP presentStack > 255 entries");
            u8(AmProtocol.OP_PRESENT_STACK); u8(entries.length);
            for (AlienViewBackend.PresentationEntry pe : entries) {
                byte[] tb = pe.title.getBytes(StandardCharsets.UTF_8);
                if (tb.length > 0xFFFF) throw new IllegalArgumentException("AMBP title > 65535 bytes");
                u32(pe.screenId); u32(pe.rootNodeId); u8(pe.presKind); u16(tb.length);
                body.write(tb, 0, tb.length);
            }
            opCount++; return this;
        }

        AmbpBuilder listWindow(long nid, long lid, long tot, long first, long end, int ih,
                               long ch, long orig, long rest, long sgen, long jseq) {
            u8(AmProtocol.OP_LIST_WINDOW); u32(nid); u32(lid); u32(tot); u32(first); u32(end);
            i32(ih); i64(ch); i64(orig); i64(rest); u32(sgen); u32(jseq); opCount++; return this;
        }

        AmbpBuilder addChain(int from, int to, boolean bottomUp) {
            if (from > to || to == Integer.MAX_VALUE) throw new IllegalArgumentException("invalid addChain range");
            for (int i = from; i <= to; i++) create(i, AmProtocol.VIEW_BOX);
            if (bottomUp) { for (int i = to - 1; i >= from; i--) insertChild(i, i + 1, 0); }
            else { for (int i = from; i < to; i++) insertChild(i, i + 1, 0); }
            return this;
        }

        byte[] build(int flags, long viewEpoch, long frameSeq) {
            byte[] b = body.toByteArray();
            byte[] out = new byte[AmProtocol.AM_AMBP_HDR_SIZE + b.length];
            AmProtocol.wrU32(out, 0, AmProtocol.AM_MAGIC_AMBP & 0xFFFFFFFFL);
            AmProtocol.wrU16(out, 4, AmProtocol.AM_PROTO_VERSION);
            AmProtocol.wrU16(out, 6, flags);
            AmProtocol.wrU32(out, 8, viewEpoch);
            AmProtocol.wrU32(out, 12, frameSeq);
            AmProtocol.wrU32(out, 16, opCount);
            System.arraycopy(b, 0, out, AmProtocol.AM_AMBP_HDR_SIZE, b.length);
            return out;
        }
    }

    /* ===================================================================== */
    /* 1. Counter Boot + 12 Taps                                             */
    /* ===================================================================== */

    private static void testCounter12Taps(byte[] counterBc) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            check(host.loadBytecode(counterBc) == AmProtocol.AM_OK, "counter load");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "counter viewport");
            HeadlessAndroidBackend.HeadlessNode root = backend.getNode(backend.getRootId());
            check(root != null && root.kind == AmProtocol.VIEW_VSTACK && root.children.size() == 2,
                "counter hierarchy");
            long label = root.children.get(0);
            long button = root.children.get(1);
            for (int i = 0; i <= 12; i++) {
                check(("Count: " + i).equals(backend.getNode(label).getText()), "counter text @" + i);
                check(backend.getNodesView().size() == 3, "counter node count @" + i);
                if (i < 12) {
                    check(backend.simulateTap(button), "counter tap @" + i);
                }
            }
        }
        check(backend.getNodesView().isEmpty(), "counter cleanup");
        System.out.println("[PASS] 1. counter.ambc boot + 12 taps");
    }

    /* ===================================================================== */
    /* 2. pulse_feed.ambc 10,000-Row Scroll Trace + Deterministic Hash       */
    /* ===================================================================== */

    private static long runPulseFeedTrace(byte[] pulseBc) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        long traceHash = 0xcbf29ce484222325L;
        int vpW = 360 * 16;
        int vpH = 640 * 16; /* 16 rows visible at 40 pt (640 q4) each */
        int itemH = 640;
        long totalItems = 10000L;
        long contentH = totalItems * itemH;
        long maxScroll = contentH - vpH;

        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            check(host.loadBytecode(pulseBc) == AmProtocol.AM_OK, "pulse_feed load");
            check(host.sendViewport(16, vpW, vpH, 0, 0) == AmProtocol.AM_OK, "pulse_feed mount");

            HeadlessAndroidBackend.HeadlessNode list = backend.findFirstByKind(AmProtocol.VIEW_LAZY_LIST);
            check(list != null && list.listWindow != null, "LAZY_LIST mounted");
            check(list.listWindow.totalItems == totalItems, "10,000 items");
            check(list.listWindow.itemHQ4 == itemH, "40 pt row height");
            check(list.listWindow.firstIdx == 0L && list.listWindow.endIdx >= 16L, "initial visible rows");

            traceHash ^= backend.computeTreeHash();
            traceHash *= 0x100000001b3L;

            /* 120 scroll frames sweeping top -> middle -> end -> back to top */
            int totalFrames = 120;
            for (int f = 1; f <= totalFrames; f++) {
                long targetY;
                int vel;
                if (f <= 90) {
                    targetY = (maxScroll * f) / 90L;
                    vel = 512;
                } else if (f <= 115) {
                    int backStep = f - 90;
                    targetY = maxScroll - (maxScroll * backStep) / 25L;
                    vel = -512;
                } else {
                    targetY = (f == 120) ? 0L : ((long) (f - 115) * 1280L);
                    vel = 0;
                }
                check(host.sendScroll(list.id, targetY, vpH, vel) == AmProtocol.AM_OK,
                    "pulse_feed scroll frame " + f);

                HeadlessAndroidBackend.HeadlessNode liveList = backend.getNode(list.id);
                check(liveList != null && liveList.listWindow != null, "list live @" + f);
                HeadlessAndroidBackend.ListWindowState win = liveList.listWindow;
                long expectedVisFirst = targetY / itemH;
                long expectedVisEnd = Math.min(totalItems, (targetY + vpH + itemH - 1L) / itemH);

                check(win.firstIdx <= expectedVisFirst && win.endIdx >= expectedVisEnd,
                    "window [" + win.firstIdx + "," + win.endIdx + ") must cover ["
                        + expectedVisFirst + "," + expectedVisEnd + ") @" + f);
                long rowCount = win.endIdx - win.firstIdx;
                check(rowCount <= AmProtocol.AM_MAX_LAZY_ROWS, "row cap @" + f);
                check(liveList.children.size() == (int) rowCount, "mounted child count @" + f);

                for (int k = 0; k < liveList.children.size(); k++) {
                    long idx = win.firstIdx + k;
                    HeadlessAndroidBackend.HeadlessNode row = backend.getNode(liveList.children.get(k));
                    check(row != null, "row mounted @" + f + ":" + k);
                    check(("Pulse " + idx).equals(row.getText()),
                        "row text mismatch @" + f + ":" + k + " got=" + row.getText());
                    long expectedPhysY = win.windowOriginYQ4 - win.logicalBaseYQ4 + (long) k * itemH;
                    check(row.yQ4 == (int) expectedPhysY,
                        "row physY mismatch @" + f + ":" + k + " expected=" + expectedPhysY + " got=" + row.yQ4);
                }

                traceHash ^= backend.computeTreeHash();
                traceHash *= 0x100000001b3L;
            }
        }
        return traceHash;
    }

    private static void testPulseFeed120Frames(byte[] pulseBc) {
        long hash1 = runPulseFeedTrace(pulseBc);
        long hash2 = runPulseFeedTrace(pulseBc);
        check(hash1 == hash2 && hash1 != 0L,
            "pulse_feed deterministic trace hash mismatch: " + hash1 + " vs " + hash2);
        System.out.println("[PASS] 2. pulse_feed.ambc 120 scroll frames (10,000 items, deterministic hash=0x"
            + Long.toHexString(hash1) + ")");
    }

    /* ===================================================================== */
    /* 3. Deep-Offset Rebase & Atomic Mounted-Row Reprojection (0 Frame Ops) */
    /* ===================================================================== */

    private static void testDeepRebaseAtomicRowReprojection() {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        int scale8x = 128; /* S_phys = 2 * ((2097152 * 256) / 128) = 8,388,608 q4 */
        long total = 200000L;
        int itemH = 640;
        long contentH = total * itemH; /* 128,000,000 q4 >> 8,388,608 q4 -> requires rebase! */

        /* Frame 1: FULL_RESET at [0, 4) -> logicalBaseYQ4 == 0 */
        byte[] f1 = new AmbpBuilder()
            .create(1, AmProtocol.VIEW_LAZY_LIST)
            .create(10, AmProtocol.VIEW_TEXT)
            .create(11, AmProtocol.VIEW_TEXT)
            .create(12, AmProtocol.VIEW_TEXT)
            .create(13, AmProtocol.VIEW_TEXT)
            .setRoot(1)
            .presentStack()
            .insertChild(1, 10, 0)
            .insertChild(1, 11, 1)
            .insertChild(1, 12, 2)
            .insertChild(1, 13, 3)
            .setFrame(1, 0, 0, 320 * 16, 4 * itemH)
            .setFrame(10, 0, 0 * itemH, 320 * 16, itemH)
            .setFrame(11, 0, 1 * itemH, 320 * 16, itemH)
            .setFrame(12, 0, 2 * itemH, 320 * 16, itemH)
            .setFrame(13, 0, 3 * itemH, 320 * 16, itemH)
            .listWindow(1, 99, total, 0, 4, itemH, contentH, 0L, 0L, 0, 0)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);

        rec.applyValidated(rec.validatePatch(f1, scale8x), backend);
        check(backend.getNode(1).listWindow.logicalBaseYQ4 == 0L, "initial base == 0");
        check(backend.getNode(1).surfaceWidthQ4 == 320 * 16,
            "M-2: LAZY_LIST container width must be installed before setListWindow, got="
                + backend.getNode(1).surfaceWidthQ4);
        check(backend.getNode(10).yQ4 == 0 && backend.getNode(13).yQ4 == 3 * itemH, "initial row frames");

        /* Frame 2: Rebase to [100000, 100004) with ZERO OP_SET_FRAME ops on rows 10..13! */
        long origin2 = 100000L * itemH; /* 64,000,000 q4 */
        byte[] f2 = new AmbpBuilder()
            .listWindow(1, 99, total, 100000, 100004, itemH, contentH, origin2, origin2, 1, 7)
            .scrollTo(1, origin2, 7)
            .build(0, 1, 2);

        long prevCalls10 = backend.getNode(10).setFrameCalls;
        rec.applyValidated(rec.validatePatch(f2, scale8x), backend);

        HeadlessAndroidBackend.ListWindowState w2 = backend.getNode(1).listWindow;
        check(w2.logicalBaseYQ4 > 0L, "rebase must produce non-zero logicalBaseYQ4");
        check(w2.windowOriginYQ4 == origin2, "rebased windowOriginYQ4");
        check(w2.restoreScrollYQ4 == origin2 && w2.jumpSeq == 7L,
            "H-5: setListWindow must receive restoreScrollYQ4 and jumpSeq");
        check(backend.getNode(1).scrollJumpSeq == 7L && backend.getNode(1).committedScrollYQ4 == origin2,
            "H-5: backend scroll offset & jumpSeq watermark installed by setListWindow");
        check(backend.getNode(10).setFrameCalls == prevCalls10 + 1L,
            "retained row 10 must be atomically reprojected on rebase");
        for (int k = 0; k < 4; k++) {
            HeadlessAndroidBackend.HeadlessNode row = backend.getNode(10 + k);
            long expectedPhys = origin2 - w2.logicalBaseYQ4 + (long) k * itemH;
            check(row.yQ4 == (int) expectedPhys,
                "rebased row " + k + " expected physY=" + expectedPhys + " got=" + row.yQ4);
        }

        /* Frame 3 (FULL_RESET): verify non-zero restoreScrollYQ4 & jumpSeq restored without OP_SCROLL_TO */
        byte[] f3 = new AmbpBuilder()
            .create(1, AmProtocol.VIEW_LAZY_LIST)
            .create(20, AmProtocol.VIEW_TEXT)
            .create(21, AmProtocol.VIEW_TEXT)
            .create(22, AmProtocol.VIEW_TEXT)
            .create(23, AmProtocol.VIEW_TEXT)
            .setRoot(1)
            .presentStack()
            .insertChild(1, 20, 0)
            .insertChild(1, 21, 1)
            .insertChild(1, 22, 2)
            .insertChild(1, 23, 3)
            .setFrame(1, 0, 0, 400 * 16, 4 * itemH)
            .setFrame(20, 0, 0 * itemH, 400 * 16, itemH)
            .setFrame(21, 0, 1 * itemH, 400 * 16, itemH)
            .setFrame(22, 0, 2 * itemH, 400 * 16, itemH)
            .setFrame(23, 0, 3 * itemH, 400 * 16, itemH)
            .listWindow(1, 99, total, 100000, 100004, itemH, contentH, origin2, origin2, 2, 9)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1);
        rec.applyValidated(rec.validatePatch(f3, scale8x), backend);
        check(backend.getNode(1).surfaceWidthQ4 == 400 * 16, "M-2: FULL_RESET lazy width == 400pt");
        check(backend.getNode(1).scrollTargetYQ4 == origin2 && backend.getNode(1).scrollJumpSeq == 9L,
            "H-5: FULL_RESET OP_LIST_WINDOW restores offset & jumpSeq");

        System.out.println("[PASS] 3. deep-offset rebase, M-2 width, H-5 restore/jumpSeq & atomic row reprojection (base="
            + w2.logicalBaseYQ4 + ")");
    }

    /* ===================================================================== */
    /* 4. TEXT_FIELD Paired/Unpaired (PROP_TEXT, PROP_TEXT_REV) & TOGGLE     */
    /* ===================================================================== */

    private static void testTextFieldAndToggle(byte[] counterBc) {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();

        /* Valid FULL_RESET with TEXT_FIELD (paired TEXT + TEXT_REV) and TOGGLE */
        byte[] valid = new AmbpBuilder()
            .create(1, AmProtocol.VIEW_VSTACK)
            .create(2, AmProtocol.VIEW_TEXT_FIELD)
            .create(3, AmProtocol.VIEW_TOGGLE)
            .setRoot(1)
            .presentStack()
            .insertChild(1, 2, 0)
            .insertChild(1, 3, 1)
            .setPropI32(2, AmProtocol.PROP_FIELD_ID, 77)
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 1)
            .setPropStr(2, AmProtocol.PROP_TEXT, "hello")
            .setPropI32(3, AmProtocol.PROP_CHECKED, 1)
            .bindEvent(2, AmProtocol.EV_TEXT_CHANGE, 10)
            .bindEvent(3, AmProtocol.EV_TOGGLE, 11)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);

        rec.applyValidated(rec.validatePatch(valid, 16), backend);
        check("hello".equals(backend.getNode(2).getText()), "TEXT_FIELD initial text");
        check(backend.getNode(2).maxSeenTextRev == 1L, "TEXT_FIELD initial rev");
        check(backend.getNode(3).isChecked(), "TOGGLE initial checked");

        /* Valid update to rev 3, followed by stale rev 1 (ignored by backend) */
        byte[] rev3 = new AmbpBuilder()
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 3)
            .setPropStr(2, AmProtocol.PROP_TEXT, "world")
            .setPropI32(3, AmProtocol.PROP_CHECKED, 0)
            .build(0, 1, 2);
        rec.applyValidated(rec.validatePatch(rev3, 16), backend);
        check("world".equals(backend.getNode(2).getText()), "TEXT_FIELD rev 3 text");
        check(!backend.getNode(3).isChecked(), "TOGGLE unchecked");

        byte[] staleRev1 = new AmbpBuilder()
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 1)
            .setPropStr(2, AmProtocol.PROP_TEXT, "stale")
            .build(0, 1, 3);
        rec.applyValidated(rec.validatePatch(staleRev1, 16), backend);
        check("world".equals(backend.getNode(2).getText()), "stale rev 1 must not overwrite rev 3");

        /* Sol H-7: Reverse wire order (PROP_TEXT BEFORE PROP_TEXT_REV) must work identically! */
        byte[] textFirstRev5 = new AmbpBuilder()
            .setPropStr(2, AmProtocol.PROP_TEXT, "text-first-rev5")
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 5)
            .build(0, 1, 4);
        rec.applyValidated(rec.validatePatch(textFirstRev5, 16), backend);
        check("text-first-rev5".equals(backend.getNode(2).getText()),
            "H-7: PROP_TEXT before PROP_TEXT_REV must apply when rev advances");
        check(backend.getNode(2).maxSeenTextRev == 5L, "H-7: maxSeenTextRev == 5");

        /* Sol H-7: Stale rev in PROP_TEXT-first wire order must still be suppressed! */
        byte[] textFirstStaleRev2 = new AmbpBuilder()
            .setPropStr(2, AmProtocol.PROP_TEXT, "stale-text-first")
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 2)
            .build(0, 1, 5);
        rec.applyValidated(rec.validatePatch(textFirstStaleRev2, 16), backend);
        check("text-first-rev5".equals(backend.getNode(2).getText()),
            "H-7: stale PROP_TEXT-first rev 2 must not overwrite rev 5");

        /* Negative: unpaired PROP_TEXT without PROP_TEXT_REV */
        byte[] unpairedText = new AmbpBuilder()
            .setPropStr(2, AmProtocol.PROP_TEXT, "bad")
            .build(0, 1, 6);
        expectPatchReject(rec, backend, unpairedText, 16, "unpaired PROP_TEXT");

        /* Negative: unpaired PROP_TEXT_REV without PROP_TEXT */
        byte[] unpairedRev = new AmbpBuilder()
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 7)
            .build(0, 1, 6);
        expectPatchReject(rec, backend, unpairedRev, 16, "unpaired PROP_TEXT_REV");

        /* Negative: OP_UNSET_PROP(PROP_TEXT) and OP_UNSET_PROP(PROP_TEXT_REV) on TEXT_FIELD */
        byte[] unsetText = new AmbpBuilder().unsetProp(2, AmProtocol.PROP_TEXT).build(0, 1, 6);
        expectPatchReject(rec, backend, unsetText, 16, "unset PROP_TEXT on TEXT_FIELD");
        byte[] unsetRev = new AmbpBuilder().unsetProp(2, AmProtocol.PROP_TEXT_REV).build(0, 1, 6);
        expectPatchReject(rec, backend, unsetRev, 16, "unset PROP_TEXT_REV on TEXT_FIELD");

        /* Negative: mutating immutable PROP_FIELD_ID */
        byte[] mutateFieldId = new AmbpBuilder().setPropI32(2, AmProtocol.PROP_FIELD_ID, 88).build(0, 1, 6);
        expectPatchReject(rec, backend, mutateFieldId, 16, "immutable PROP_FIELD_ID");

        check("text-first-rev5".equals(rec.getCommittedNode(2).text)
            && rec.getCommittedNode(2).textRev == 5L, "stale pair did not overwrite shadow");
        byte[] duplicatePair = new AmbpBuilder()
            .setPropStr(2, AmProtocol.PROP_TEXT, "first")
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 11)
            .setPropI32(2, AmProtocol.PROP_TEXT_REV, 7)
            .setPropStr(2, AmProtocol.PROP_TEXT, "final")
            .build(0, 1, 6);
        rec.applyValidated(rec.validatePatch(duplicatePair, 16), backend);
        check("final".equals(backend.getNode(2).getText()) && backend.getNode(2).maxSeenTextRev == 7L
            && "final".equals(rec.getCommittedNode(2).text) && rec.getCommittedNode(2).textRev == 7L,
            "only the final TEXT/REV pair reached the widget and shadow");

        /* Live host encoding smoke for sendTextChange / sendTextSubmit / sendToggle / sendDismissModal */
        HeadlessAndroidBackend hb = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, hb)) {
            check(host.loadBytecode(counterBc) == AmProtocol.AM_OK, "load counter for event smoke");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "mount counter");
            long ep = host.getReconciler().getCommittedViewEpoch();
            check(host.sendTextChange(99, 0, "abc", ep) == AmProtocol.AM_ERR_STALE_EVENT,
                "unbound sendTextChange rejected with AM_ERR_STALE_EVENT");
            check(host.sendTextSubmit(99, 0, "abc", ep) == AmProtocol.AM_ERR_STALE_EVENT,
                "unbound sendTextSubmit rejected with AM_ERR_STALE_EVENT");
            check(host.sendToggle(99, 0, true, ep) == AmProtocol.AM_ERR_STALE_EVENT,
                "unbound sendToggle rejected with AM_ERR_STALE_EVENT");
            check(host.sendDismissModal(99, 0, 0, ep) == AmProtocol.AM_OK, "sendDismissModal wire valid");
            check(host.sendDismissModal(99, 0, 0, ep + 1L) == AmProtocol.AM_ERR_STALE_EVENT,
                "stale sendDismissModal rejected with AM_ERR_STALE_EVENT");
        }
        System.out.println("[PASS] 4. TEXT_FIELD paired/unpaired validation, stale rev guard & TOGGLE");
    }

    /* ===================================================================== */
    /* 5. PRESENT_STACK, Cycle Detection, Depth > 256 & SCROLL_TO/RESTORE    */
    /* ===================================================================== */

    private static void testPresentStackCycleDepthAndScrollTo() {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();

        /* Valid main root + 2 presentation stack entries (NAV + SHEET) */
        byte[] push2 = new AmbpBuilder()
            .create(1, AmProtocol.VIEW_VSTACK)
            .create(2, AmProtocol.VIEW_BOX)
            .create(3, AmProtocol.VIEW_BOX)
            .create(4, AmProtocol.VIEW_SCROLL_VIEW)
            .setRoot(1)
            .presentStack(
                new AlienViewBackend.PresentationEntry(101, 2, AmProtocol.PRES_NAV, "Detail"),
                new AlienViewBackend.PresentationEntry(102, 3, AmProtocol.PRES_SHEET, "Modal"))
            .insertChild(1, 4, 0)
            .setPropI32(4, AmProtocol.PROP_SCROLL_CONTENT_H, 50000)
            .scrollRestore(4, 1600, 1)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);

        rec.applyValidated(rec.validatePatch(push2, 16), backend);
        check(backend.getPresentStack().size() == 2, "present stack depth 2");
        check(backend.getPresentStack().get(0).rootNodeId == 2L, "present[0] root 2");
        check(backend.getPresentStack().get(1).rootNodeId == 3L, "present[1] root 3");
        check(backend.getNode(4).scrollTargetYQ4 == 1600L, "SCROLL_RESTORE applied");

        /* Valid OP_SCROLL_TO on SCROLL_VIEW */
        byte[] scrollTo = new AmbpBuilder()
            .scrollTo(4, 3200, 2)
            .build(0, 1, 2);
        rec.applyValidated(rec.validatePatch(scrollTo, 16), backend);
        check(backend.getNode(4).scrollTargetYQ4 == 3200L && backend.getNode(4).scrollJumpSeq == 2L,
            "OP_SCROLL_TO applied");

        /* Negative: OP_SCROLL_RESTORE on non-FULL_RESET frame */
        byte[] badRestore = new AmbpBuilder().scrollRestore(4, 100, 3).build(0, 1, 3);
        expectPatchReject(rec, backend, badRestore, 16, "OP_SCROLL_RESTORE on non-FULL_RESET");

        /* Negative: negative target in OP_SCROLL_TO */
        byte[] negScrollTo = new AmbpBuilder().scrollTo(4, -16, 3).build(0, 1, 3);
        expectPatchReject(rec, backend, negScrollTo, 16, "negative OP_SCROLL_TO");

        /* Negative: destroy active presentation root */
        byte[] destroyActivePres = new AmbpBuilder().destroy(3).build(0, 1, 3);
        expectPatchReject(rec, backend, destroyActivePres, 16, "destroy active presentation root");

        /* Valid dismiss modal (depth 2 -> 0) and destroy dismissed roots */
        byte[] dismiss = new AmbpBuilder()
            .presentStack()
            .destroy(2)
            .destroy(3)
            .build(0, 1, 3);
        rec.applyValidated(rec.validatePatch(dismiss, 16), backend);
        check(backend.getPresentStack().isEmpty(), "present stack dismissed");
        check(backend.getNode(2) == null && backend.getNode(3) == null, "dismissed roots destroyed");

        /* Negative: OP_PRESENT_STACK depth > 8 */
        AmbpBuilder tooDeepPres = new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setRoot(1);
        AlienViewBackend.PresentationEntry[] nine = new AlienViewBackend.PresentationEntry[9];
        for (int i = 0; i < 9; i++) {
            long nid = 10 + i;
            tooDeepPres.create(nid, AmProtocol.VIEW_BOX);
            nine[i] = new AlienViewBackend.PresentationEntry(200 + i, nid, AmProtocol.PRES_SHEET, "S" + i);
        }
        tooDeepPres.presentStack(nine);
        expectPatchReject(rec, backend, tooDeepPres.build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1), 16,
            "PRESENT_STACK depth 9 > 8");

        /* Negative: cycle detection (A -> B -> A) */
        byte[] cycle = new AmbpBuilder()
            .create(10, AmProtocol.VIEW_BOX)
            .create(11, AmProtocol.VIEW_BOX)
            .insertChild(10, 11, 0)
            .insertChild(11, 10, 0)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1);
        expectPatchReject(rec, backend, cycle, 16, "cycle A->B->A");

        /* Negative: tree depth 257 > 256 */
        AmbpBuilder deep = new AmbpBuilder();
        for (int i = 1; i <= 257; i++) {
            deep.create(i, AmProtocol.VIEW_BOX);
        }
        deep.setRoot(1);
        for (int i = 1; i <= 256; i++) {
            deep.insertChild(i, i + 1, 0);
        }
        expectPatchReject(rec, backend, deep.build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1), 16,
            "tree depth 257 > 256");

        System.out.println("[PASS] 5. PRESENT_STACK push/dismiss, depth<=8, cycle, depth<=256 & SCROLL_TO/RESTORE");
    }

    /* ===================================================================== */
    /* 6. Pass 2 Exception -> Automatic nativeAbort + Recovery Reset         */
    /* ===================================================================== */

    private static void testPass2FaultRecovery(byte[] counterBc) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            check(host.loadBytecode(counterBc) == AmProtocol.AM_OK, "recovery load");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "recovery mount");

            HeadlessAndroidBackend.HeadlessNode root = backend.getNode(backend.getRootId());
            long label = root.children.get(0);
            long button = root.children.get(1);
            check(backend.simulateTap(button), "tap 1");
            check("Count: 1".equals(backend.getNode(label).getText()), "Count: 1 before fault");

            /* Inject a one-shot Pass 2 backend exception on the very next mutation (tap 2). */
            backend.injectOneShotFailure(0, "simulated Android View exception");
            int rc = host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch());
            check(rc == AmProtocol.AM_ERR_DISPATCH_FAILED, "failed turn returns AM_ERR_DISPATCH_FAILED");
            check(host.getRecoveryCount() == 1, "automatic recovery executed once");

            /* Recovery reset rebuilt the mounted tree from committed snapshot ("Count: 1"). */
            HeadlessAndroidBackend.HeadlessNode recRoot = backend.getNode(backend.getRootId());
            check(recRoot != null && recRoot.children.size() == 2, "recovered tree intact");
            long recLabel = recRoot.children.get(0);
            long recButton = recRoot.children.get(1);
            check("Count: 1".equals(backend.getNode(recLabel).getText()),
                "recovered label stays Count: 1 (failed turn aborted)");

            /* Subsequent tap proceeds normally on the recovered tree -> Count: 2. */
            check(backend.simulateTap(recButton), "post-recovery tap");
            check("Count: 2".equals(backend.getNode(recLabel).getText()), "post-recovery Count: 2");
        }
        System.out.println("[PASS] 6. Pass 2 backend exception -> automatic nativeAbort + recovery reset");
    }

    /* ===================================================================== */
    /* 7. Reentrant Destroy Guard, Wrong-Thread Guard & JNI Staged Rollback  */
    /* ===================================================================== */

    private static void testGuardsAndJniRollback(byte[] counterBc) throws Exception {
        /* 7a. Wrong-thread guard returns AM_ERR_WRONG_THREAD (-20). */
        final long handle = AlienJniBridge.nativeCreate(0);
        check(handle != 0L, "handle create");
        try {
            check(AlienJniBridge.nativeLoadBytecode(handle, counterBc) == AmProtocol.AM_OK, "load bc");
            final AtomicInteger bgCommitRc = new AtomicInteger(0);
            final AtomicInteger bgDestroyRc = new AtomicInteger(0);
            Thread bg = new Thread(new Runnable() {
                @Override
                public void run() {
                    bgCommitRc.set(AlienJniBridge.nativeCommit(handle, 1L));
                    bgDestroyRc.set(AlienJniBridge.nativeDestroy(handle));
                }
            });
            bg.start();
            bg.join();
            check(bgCommitRc.get() == AmProtocol.AM_ERR_WRONG_THREAD, "bg commit WRONG_THREAD");
            check(bgDestroyRc.get() == AmProtocol.AM_ERR_WRONG_THREAD, "bg destroy WRONG_THREAD");

            /* 7b. Universal staged-response rollback: pass too-short outMeta[2] to nativeStep. */
            byte[] vpAmev = AmProtocol.encodeSingleEvent(
                0, 0, 0, AmProtocol.EV_VIEWPORT, 0, 0, 0, 16, 320 * 16, 640 * 16, 0, 0, 1, null);
            boolean threw = false;
            try {
                AlienJniBridge.nativeStep(handle, vpAmev, new long[2], null);
            } catch (IllegalArgumentException expected) {
                threw = true;
            }
            check(threw, "too-short outMeta must throw IllegalArgumentException");

            /* Verify core did NOT strand a pending token: immediate next step succeeds! */
            AlienJniBridge.StepResponse okResp = AlienJniBridge.step(handle, vpAmev);
            check(okResp.status == AmProtocol.AM_STATUS_MEASURE_PENDING
                    || okResp.status == AmProtocol.AM_STATUS_PATCH_PENDING,
                "staged rollback unblocked next step, got status=" + okResp.status);
            check(AlienJniBridge.nativeAbort(handle, okResp.pendingToken, AmProtocol.AM_ABORT_VALIDATION)
                == AmProtocol.AM_OK, "clean abort");
        } finally {
            check(AlienJniBridge.nativeDestroy(handle) == AmProtocol.AM_OK, "destroy handle");
        }

        /* 7c. Reentrant host.close() inside Pass 2 backend mutation defers cleanly. */
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        final AtomicReference<AlienTouchHost> hostRef = new AtomicReference<AlienTouchHost>();
        AlienTouchHost host = new AlienTouchHost(0, backend);
        hostRef.set(host);
        check(host.loadBytecode(counterBc) == AmProtocol.AM_OK, "reentrant load");
        backend.setOnNextMutationHook(new Runnable() {
            @Override
            public void run() {
                hostRef.get().close();
            }
        });
        int rc = host.sendViewport(16, 320 * 16, 640 * 16, 0, 0);
        check(rc == AmProtocol.AM_OK, "reentrant close turn completed cleanly");
        check(host.isClosed(), "host closed after deferred teardown");
        check(backend.getNodesView().isEmpty(), "backend cleared after deferred teardown");

        System.out.println("[PASS] 7. wrong-thread guard, reentrant deferred destroy & JNI staged rollback");
    }

    /* ===================================================================== */
    /* 8. Effect Read & Ack Cycle + nativeRegisterAot                        */
    /* ===================================================================== */

    private static void testEffectsAndRegisterAot(byte[] effectBc) {
        /* 8a. nativeRegisterAot returns AM_ERR_INVALID cleanly when module unregistered. */
        long h = AlienJniBridge.nativeCreate(0);
        check(h != 0L, "aot test handle");
        try {
            check(AlienJniBridge.nativeRegisterAot(h, "nonexistent_aot") == AmProtocol.AM_ERR_INVALID,
                "unregistered AOT returns AM_ERR_INVALID");
        } finally {
            check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "destroy aot handle");
        }

        /* 8b. Live AMEF effect read (retryable), AM_ERR_EFFECTS_PENDING before ack, then ack. */
        if (effectBc != null) {
            HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
            try (AlienTouchHost host = new AlienTouchHost(AmProtocol.CAP_LOG, backend)) {
                host.setAutoAckEffects(false);
                check(host.loadBytecode(effectBc) == AmProtocol.AM_OK, "effect app load");
                check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "effect mount");
                HeadlessAndroidBackend.HeadlessNode root = backend.getNode(backend.getRootId());
                long button = root.children.get(1);

                /* Tap emits EFF_LOG("log-1"); autoAck=false leaves effects unacked. */
                check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AmProtocol.AM_OK,
                    "effect tap 1");

                /* Retryable readEffects() returns identical AMEF packet twice. */
                AmProtocol.AmEffectPacket p1 = host.readEffects();
                AmProtocol.AmEffectPacket p2 = host.readEffects();
                check(p1.effects.size() == 1 && p2.effects.size() == 1, "1 committed effect");
                check(p1.effects.get(0).kind == AmProtocol.EFF_LOG, "effect kind == EFF_LOG");
                check("log-1".equals(p1.effects.get(0).payloadUtf8), "effect payload == log-1");
                check(p1.effects.get(0).effectId == p2.effects.get(0).effectId, "retryable read idempotent");

                /* Verify nativeReadEffectsInto zero-alloc fit, undersized overflow, and null-outBuf parity. */
                long eh = host.getHandle();
                int[] outLen = new int[1];
                byte[] fitBuf = new byte[256];
                byte[] fitRet = AlienJniBridge.nativeReadEffectsInto(eh, fitBuf, outLen);
                check(fitRet == null && outLen[0] >= AmProtocol.AM_AMEF_HDR_SIZE, "readEffectsInto scratch fit");
                AmProtocol.AmEffectPacket pFit = AmProtocol.decodeAmef(fitBuf, outLen[0]);
                check(pFit.effects.size() == 1 && "log-1".equals(pFit.effects.get(0).payloadUtf8),
                    "readEffectsInto scratch payload matches");
                int exactLen = outLen[0];
                byte[] exactBuf = new byte[exactLen];
                outLen[0] = 0;
                check(AlienJniBridge.nativeReadEffectsInto(eh, exactBuf, outLen) == null && outLen[0] == exactLen,
                    "readEffectsInto exact-capacity scratch fit");
                byte[] tinyBuf = new byte[exactLen - 1];
                outLen[0] = 0;
                byte[] ovf = AlienJniBridge.nativeReadEffectsInto(eh, tinyBuf, outLen);
                check(ovf != null && ovf.length == exactLen && outLen[0] == exactLen,
                    "readEffectsInto undersized scratch allocates exact overflow");
                AmProtocol.AmEffectPacket pOvf = AmProtocol.decodeAmef(ovf, outLen[0]);
                check(pOvf.effects.size() == 1 && "log-1".equals(pOvf.effects.get(0).payloadUtf8),
                    "readEffectsInto overflow payload matches");
                outLen[0] = 0;
                byte[] nullBufRet = AlienJniBridge.nativeReadEffectsInto(eh, null, outLen);
                check(nullBufRet != null && nullBufRet.length == exactLen && outLen[0] == exactLen,
                    "readEffectsInto null outBuf allocates exact overflow");

                /* Stepping BEFORE ackEffects() must fail closed with AM_ERR_EFFECTS_PENDING (-17). */
                int blocked = host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch());
                check(blocked == AmProtocol.AM_ERR_EFFECTS_PENDING,
                    "expected AM_ERR_EFFECTS_PENDING before ack, got " + blocked);

                /* Ack unblocks next step! */
                check(host.ackEffects() == AmProtocol.AM_OK, "ackEffects");
                check(host.readEffects().effects.isEmpty(), "effects empty after ack");
                check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AmProtocol.AM_OK,
                    "effect tap 2 after ack");
                AmProtocol.AmEffectPacket p3 = host.readEffects();
                check(p3.effects.size() == 1 && "log-2".equals(p3.effects.get(0).payloadUtf8),
                    "second effect payload == log-2");
                check(host.ackEffects() == AmProtocol.AM_OK, "ackEffects 2");
            }
            System.out.println("[PASS] 8. nativeRegisterAot + retryable AMEF read/AM_ERR_EFFECTS_PENDING/ack cycle");
        } else {
            System.out.println("[PASS] 8. nativeRegisterAot clean rejection (no effect_tap.ambc provided)");
        }
    }

    /* ===================================================================== */
    /* 9. nativeHotReload (Dev vs -DALIEN_TOUCH_RELEASE Exclusion)          */
    /* ===================================================================== */

    private static void testHotReloadOrReleaseExclusion(byte[] counterBc, byte[] counterV2Bc) {
        if (AlienJniBridge.nativeIsReleaseBuild()) {
            /* Release build MUST omit nativeHotReload completely (UnsatisfiedLinkError). */
            long h = AlienJniBridge.nativeCreate(0);
            check(h != 0L, "release handle");
            boolean missingSymbol = false;
            try {
                AlienJniBridge.hotReload(h, counterBc, null);
            } catch (UnsatisfiedLinkError expected) {
                missingSymbol = true;
            } finally {
                check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "release destroy");
            }
            check(missingSymbol, "nativeHotReload must be omitted in release build");
            long t = AlienJniBridge.nativeCreate(0);
            check(t != 0L, "release tape handle");
            boolean missingTape = false;
            try {
                AlienJniBridge.startGestureTape(t);
            } catch (UnsatisfiedLinkError expected) {
                missingTape = true;
            } finally {
                check(AlienJniBridge.nativeDestroy(t) == AmProtocol.AM_OK, "release tape destroy");
            }
            check(missingTape, "nativeTapeStart must be omitted in release build");
            System.out.println("[PASS] 9. -DALIEN_TOUCH_RELEASE verified: nativeHotReload + nativeTape* symbols absent (UnsatisfiedLinkError)");
            return;
        }

        byte[] v2 = (counterV2Bc != null) ? counterV2Bc : counterBc;
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            check(host.loadBytecode(counterBc) == AmProtocol.AM_OK, "reload base load");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "reload base mount");
            HeadlessAndroidBackend.HeadlessNode root = backend.getNode(backend.getRootId());
            long button = root.children.get(1);
            for (int i = 0; i < 3; i++) {
                check(backend.simulateTap(button), "pre-reload tap " + i);
            }
            check("Count: 3".equals(backend.getNode(root.children.get(0)).getText()), "Count: 3 pre-reload");
            check(host.getActiveCodeEpoch() == 1L, "initial codeEpoch == 1");

            check(host.hotReload(v2) == AmProtocol.AM_OK, "dev hotReload");
            check(host.getActiveCodeEpoch() == 2L, "post-reload codeEpoch == 2");
            HeadlessAndroidBackend.HeadlessNode newRoot = backend.getNode(backend.getRootId());
            long newLabel = newRoot.children.get(0);
            long newButton = newRoot.children.get(1);
            String expectedPrefix = (counterV2Bc != null) ? "Reloaded: " : "Count: ";
            check((expectedPrefix + "3").equals(backend.getNode(newLabel).getText()),
                "state preserved across hot reload, got=" + backend.getNode(newLabel).getText());
            check(backend.simulateTap(newButton), "post-reload tap");
            check((expectedPrefix + "4").equals(backend.getNode(newLabel).getText()),
                "post-reload increment, got=" + backend.getNode(newLabel).getText());
        }
        testGestureTape(counterBc);
        System.out.println("[PASS] 9. dev nativeHotReload state preservation + codeEpoch 1 -> 2");
    }

    /* Dev-only AmDevTape over JNI: record committed taps, replay them on reload. */
    private static void testGestureTape(byte[] counterBc) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        int flags = AlienTouchHost.RELOAD_FLAG_DIFF | AlienTouchHost.RELOAD_FLAG_AUTO_MIGRATE;
        try (AlienTouchHost host = new AlienTouchHost(0, backend)) {
            check(host.loadBytecode(counterBc) == AmProtocol.AM_OK, "tape load");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "tape mount");
            HeadlessAndroidBackend.HeadlessNode root = backend.getNode(backend.getRootId());
            long label = root.children.get(0);
            long button = root.children.get(1);
            check(host.gestureTapeCount() == 0, "no tape before start");
            check(host.hotReloadReplayTape(counterBc, flags) < 0, "replay without a tape is refused");
            check(backend.simulateTap(button), "pre-tape tap");
            check(host.startGestureTape() == AmProtocol.AM_OK, "tape start");
            for (int i = 0; i < 4; i++) {
                check(backend.simulateTap(button), "taped tap " + i);
            }
            check(host.gestureTapeCount() == 4, "four committed taps recorded, got=" + host.gestureTapeCount());
            check("Count: 5".equals(backend.getNode(label).getText()), "Count: 5 before replay");
            long epoch = host.getActiveCodeEpoch();
            check(host.hotReloadReplayTape(counterBc, flags) == AmProtocol.AM_OK, "tape replay");
            check(host.getActiveCodeEpoch() == epoch + 1L, "replay installs new code");
            check("Count: 5".equals(backend.getNode(label).getText()),
                "checkpoint 1 + 4 replayed taps, got=" + backend.getNode(label).getText());
            check(host.gestureTapeCount() == 4, "replay does not re-record its history");
            check(backend.simulateTap(button) && host.gestureTapeCount() == 5, "recording continues after replay");
            check(host.stopGestureTape() == AmProtocol.AM_OK, "tape stop");
            check(backend.simulateTap(button) && host.gestureTapeCount() == 5, "stopped tape records nothing");
            check("Count: 7".equals(backend.getNode(label).getText()), "Count: 7 after stop");
            check(host.hotReloadReplayTape(counterBc, flags) == AmProtocol.AM_OK, "replay after stop");
            check("Count: 6".equals(backend.getNode(label).getText()),
                "replay rebuilds checkpoint + 5 taps, got=" + backend.getNode(label).getText());
        }
        check(backend.getNodesView().isEmpty(), "tape host cleanup");
    }

    public static void main(String[] argv) throws Exception {
        check(argv.length >= 2 && argv.length <= 4,
            "usage: AndroidPulseFeedSmoke COUNTER.ambc PULSE_FEED.ambc [COUNTER_V2.ambc] [EFFECT_TAP.ambc]");
        byte[] counterBc = Files.readAllBytes(Paths.get(argv[0]));
        byte[] pulseBc = Files.readAllBytes(Paths.get(argv[1]));
        byte[] counterV2Bc = (argv.length >= 3) ? Files.readAllBytes(Paths.get(argv[2])) : null;
        byte[] effectBc = (argv.length >= 4) ? Files.readAllBytes(Paths.get(argv[3])) : null;

        AlienJniBridge.loadLibrary();

        testCounter12Taps(counterBc);
        testPulseFeed120Frames(pulseBc);
        testDeepRebaseAtomicRowReprojection();
        testTextFieldAndToggle(counterBc);
        testPresentStackCycleDepthAndScrollTo();
        testPass2FaultRecovery(counterBc);
        testGuardsAndJniRollback(counterBc);
        testEffectsAndRegisterAot(effectBc);
        testHotReloadOrReleaseExclusion(counterBc, counterV2Bc);

        /* 10. Sol Remediation Regression Suite (H-1, H-2, H-3, H-4, H-6, H-8, H-10, M-4) */
        testSolRemediationSuite(counterBc, pulseBc);

        /* 11. R15 M-6: Pass 2 never targets ids destroyed later in the same patch */
        testR15DestroyedTargets();

        /* 12. Malformed AMBP / AMEV / AMBC / AMEF wire-packet fuzzing + JNI scratch rollback */
        testMalformedWirePacketFuzz(counterBc);

        /* 13. UTF-8 / emoji / ZWJ / embedded NUL / surrogate / overlong edge cases */
        testUtf8EmojiSurrogateEdges(counterBc);

        /* 14. Nested PRESENT_STACK + LAZY_LIST (8x rebase) + TEXT_FIELD + config-change stress */
        testNestedPresentLazyTextFieldStress();

        System.out.println("[PASS] AndroidPulseFeedSmoke: ALL 14 suites passed under -Xcheck:jni ("
            + (AlienJniBridge.nativeIsReleaseBuild() ? "RELEASE" : "DEV") + " build)");
    }

    /* ===================================================================== */
    /* 11. R15 M-6: Pass 2 skips frame/window/scroll ops on destroyed ids    */
    /* ===================================================================== */

    /**
     * Backend proxy that behaves like a real view backend: a frame, list-window
     * or scroll call whose id has no live view (or whose view cannot scroll) is
     * recorded as a violation instead of being silently ignored the way
     * HeadlessAndroidBackend ignores unknown ids.
     */
    private static AlienViewBackend strictBackend(final HeadlessAndroidBackend inner,
                                                  final AtomicInteger violations) {
        return (AlienViewBackend) java.lang.reflect.Proxy.newProxyInstance(
            AlienViewBackend.class.getClassLoader(), new Class<?>[] {AlienViewBackend.class},
            new java.lang.reflect.InvocationHandler() {
                @Override
                public Object invoke(Object proxy, java.lang.reflect.Method m, Object[] args)
                        throws Throwable {
                    String name = m.getName();
                    boolean frame = name.equals("setFrame");
                    boolean window = name.equals("setListWindow");
                    boolean scroll = name.equals("scrollTo") || name.equals("scrollRestore");
                    if (frame || window || scroll) {
                        HeadlessAndroidBackend.HeadlessNode n = inner.getNode((Long) args[0]);
                        if (n == null
                                || (window && n.kind != AmProtocol.VIEW_LAZY_LIST)
                                || (scroll && n.kind != AmProtocol.VIEW_LAZY_LIST
                                    && n.kind != AmProtocol.VIEW_SCROLL_VIEW)) {
                            violations.incrementAndGet();
                        }
                    }
                    try {
                        return m.invoke(inner, args);
                    } catch (java.lang.reflect.InvocationTargetException e) {
                        throw e.getCause();
                    }
                }
            });
    }

    private static void applyStrict(byte[] patch, String label, long liveId, int liveKind) {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AtomicInteger violations = new AtomicInteger();
        rec.applyValidated(rec.validatePatch(patch, 16), strictBackend(backend, violations));
        check(violations.get() == 0, label + ": Pass 2 targeted a destroyed or wrong-kind id");
        HeadlessAndroidBackend.HeadlessNode n = backend.getNode(1);
        if (liveKind < 0) {
            check(n == null, label + ": destroyed id 1 stays destroyed");
        } else {
            check(n != null && n.kind == liveKind, label + ": re-created id 1 has its final kind");
        }
        check(backend.getNode(liveId) != null, label + ": root survives");
    }

    private static void testR15DestroyedTargets() {
        /* Root BOX 2 keeps every candidate tree non-empty. */
        applyStrict(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_LAZY_LIST)
                .listWindow(1, 42, 10, 0, 0, 640, 6400, 0, 0, 0, 0)
                .setFrame(1, 0, 0, 1600, 800)
                .destroy(1)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1),
            "LIST_WINDOW + SET_FRAME then DESTROY", 2, -1);
        applyStrict(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_SCROLL_VIEW)
                .setFrame(1, 0, 0, 1600, 800)
                .scrollTo(1, 160, 1)
                .destroy(1)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1),
            "SCROLL_TO then DESTROY", 2, -1);
        applyStrict(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_SCROLL_VIEW)
                .scrollRestore(1, 0, 1)
                .destroy(1)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1),
            "SCROLL_RESTORE then DESTROY", 2, -1);
        applyStrict(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_LAZY_LIST)
                .listWindow(1, 42, 10, 0, 0, 640, 6400, 0, 0, 0, 0)
                .destroy(1)
                .create(1, AmProtocol.VIEW_BOX)
                .insertChild(2, 1, 0)
                .setFrame(1, 0, 0, 1600, 800)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1),
            "LIST_WINDOW then re-create as BOX", 2, AmProtocol.VIEW_BOX);
        applyStrict(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_SCROLL_VIEW)
                .scrollTo(1, 160, 1)
                .destroy(1)
                .create(1, AmProtocol.VIEW_TEXT)
                .insertChild(2, 1, 0)
                .setFrame(1, 0, 0, 1600, 800)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1),
            "SCROLL_TO then re-create as TEXT", 2, AmProtocol.VIEW_TEXT);
        testR15SameIdReincarnation();
        System.out.println("[PASS] 11. R15 M-6 + Neon MEDIUM-1: Pass 2 skips setFrame/setListWindow/scrollTo on destroyed, re-kinded or re-created ids");
    }

    /**
     * Neon MEDIUM-1: CREATE -> op -> DESTROY -> CREATE of the SAME id and kind. Neither the
     * destroyed incarnation's Pass 1 evidence nor its queued Pass 2 frame/scroll ops may apply
     * to the new incarnation.
     */
    private static void testR15SameIdReincarnation() {
        /* SCROLL_TO queued for the destroyed incarnation is never replayed. */
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        rec.applyValidated(rec.validatePatch(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_SCROLL_VIEW)
                .scrollTo(1, 160, 1)
                .destroy(1)
                .create(1, AmProtocol.VIEW_SCROLL_VIEW)
                .insertChild(2, 1, 0)
                .setFrame(1, 0, 0, 1600, 800)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1), 16), backend);
        HeadlessAndroidBackend.HeadlessNode sv = backend.getNode(1);
        check(sv != null && sv.scrollTargetYQ4 == 0L && sv.scrollJumpSeq == 0L,
            "MEDIUM-1: re-created SCROLL_VIEW receives no stale SCROLL_TO");

        /* SET_FRAME queued for the destroyed incarnation is never replayed. */
        rec = new AlienViewReconciler();
        backend = new HeadlessAndroidBackend();
        rec.applyValidated(rec.validatePatch(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_BOX)
                .setFrame(1, 16, 32, 320, 480)
                .destroy(1)
                .create(1, AmProtocol.VIEW_BOX)
                .insertChild(2, 1, 0)
                .setFrame(1, 0, 0, 640, 160)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1), 16), backend);
        HeadlessAndroidBackend.HeadlessNode box = backend.getNode(1);
        check(box != null && box.setFrameCalls == 1L && box.xQ4 == 0 && box.wQ4 == 640,
            "MEDIUM-1: re-created node receives only its own SET_FRAME");

        /* A destroyed TEXT_FIELD's PROP_TEXT cannot pair a new incarnation's PROP_TEXT_REV. */
        AlienViewReconciler rec3 = new AlienViewReconciler();
        try {
            rec3.validatePatch(new AmbpBuilder()
                .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
                .create(1, AmProtocol.VIEW_TEXT_FIELD)
                .setPropI32(1, AmProtocol.PROP_FIELD_ID, 7)
                .setPropStr(1, AmProtocol.PROP_TEXT, "stale")
                .destroy(1)
                .create(1, AmProtocol.VIEW_TEXT_FIELD)
                .insertChild(2, 1, 0)
                .setPropI32(1, AmProtocol.PROP_FIELD_ID, 7)
                .setPropI32(1, AmProtocol.PROP_TEXT_REV, 1)
                .setFrame(1, 0, 0, 1600, 320)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1), 16);
            throw new AssertionError("MEDIUM-1: unpaired PROP_TEXT_REV on a re-created TEXT_FIELD accepted");
        } catch (AlienViewReconciler.PatchValidationException expected) {
            check(expected.getMessage().contains("PROP_TEXT_REV without paired PROP_TEXT"),
                "MEDIUM-1: re-created TEXT_FIELD rejected for its own unpaired PROP_TEXT_REV: "
                    + expected.getMessage());
        }
        /* Control: the same patch with the new incarnation's own paired TEXT is accepted. */
        rec3 = new AlienViewReconciler();
        rec3.validatePatch(new AmbpBuilder()
            .create(2, AmProtocol.VIEW_BOX).setRoot(2).setFrame(2, 0, 0, 1600, 1600)
            .create(1, AmProtocol.VIEW_TEXT_FIELD)
            .setPropI32(1, AmProtocol.PROP_FIELD_ID, 7)
            .setPropStr(1, AmProtocol.PROP_TEXT, "stale")
            .destroy(1)
            .create(1, AmProtocol.VIEW_TEXT_FIELD)
            .insertChild(2, 1, 0)
            .setPropI32(1, AmProtocol.PROP_FIELD_ID, 7)
            .setPropStr(1, AmProtocol.PROP_TEXT, "fresh")
            .setPropI32(1, AmProtocol.PROP_TEXT_REV, 1)
            .setFrame(1, 0, 0, 1600, 320)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1), 16);
    }

    /* ===================================================================== */
    /* 10. Sol Review Remediation Regressions (H-1..H-4, H-6, H-8, H-10, M-4)*/
    /* ===================================================================== */

    private static void testSolReconcilerAndJniGuards() {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        byte[] box = new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setRoot(1).build(0, 1, 1);
        expectPatchReject(rec, backend, box, 16, "H-1: incremental before FULL_RESET");
        expectPatchReject(rec, backend, new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setRoot(1).build(AmProtocol.AMBP_FLAG_FULL_RESET, 0, 1), 16, "H-1: viewEpoch==0");
        expectPatchReject(rec, backend, new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setRoot(1).build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 2), 16, "H-1: frameSeq!=1");

        byte[] boot = new AmbpBuilder().create(1, AmProtocol.VIEW_VSTACK).create(2, AmProtocol.VIEW_BOX)
            .create(3, AmProtocol.VIEW_BOX).setRoot(1).insertChild(1, 2, 0)
            .presentStack(new AlienViewBackend.PresentationEntry(50, 3, AmProtocol.PRES_SHEET, "Sheet"))
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        rec.applyValidated(rec.validatePatch(boot, 16), backend);

        long[][] badSeq = {{0, 1, 1}, {0, 1, 3}, {0, 2, 2}};
        for (long[] bs : badSeq) {
            expectPatchReject(rec, backend, new AmbpBuilder().setPropI32(2, AmProtocol.PROP_OPACITY_Q8, 200)
                .build((int) bs[0], bs[1], bs[2]), 16, "H-1 seq/epoch " + bs[1] + "/" + bs[2]);
        }
        expectPatchReject(rec, backend, new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setRoot(1)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1), 16, "H-1: reuse committedViewEpoch");

        AlienViewReconciler monoRec = new AlienViewReconciler();
        HeadlessAndroidBackend monoBackend = new HeadlessAndroidBackend();
        monoRec.applyValidated(monoRec.validatePatch(new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setRoot(1)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1), 16), monoBackend);
        check(monoRec.getCommittedViewEpoch() == 2L && monoRec.getCommittedFrameSeq() == 1L, "R2 H-1 epoch 2");
        for (long badEp : new long[]{1L, AmProtocol.AM_ROLLOVER_LIMIT, AmProtocol.AM_ROLLOVER_LIMIT + 1L}) {
            expectPatchReject(monoRec, monoBackend, new AmbpBuilder().create(1, AmProtocol.VIEW_BOX).setRoot(1)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, badEp, 1), 16, "R2 H-1 bad FULL_RESET epoch=" + badEp);
            check(monoRec.getCommittedViewEpoch() == 2L, "R2 H-1 epoch unchanged");
        }
        expectPatchReject(monoRec, monoBackend, new AmbpBuilder().setPropI32(1, AmProtocol.PROP_OPACITY_Q8, 200)
            .build(0, 2, AmProtocol.AM_ROLLOVER_LIMIT), 16, "R2 H-1 inc frameSeq rollover");
        check(monoRec.getCommittedViewEpoch() == 2L && monoRec.getCommittedFrameSeq() == 1L, "R2 H-1 inc unchanged");

        expectPatchReject(rec, backend, new AmbpBuilder().bindEvent(2, AmProtocol.EV_TEXT_SUBMIT, 77).build(0, 1, 2), 16, "H-3 evKind=10");
        expectPatchReject(rec, backend, new AmbpBuilder().bindEvent(2, 0, 77).build(0, 1, 2), 16, "H-3 evKind=0");

        byte[][] crossRole = {
            new AmbpBuilder().presentStack().setRoot(3).build(0, 1, 2),
            new AmbpBuilder().presentStack().insertChild(1, 3, 1).build(0, 1, 2),
            new AmbpBuilder().removeChild(1, 2).setRoot(2).build(0, 1, 2),
            new AmbpBuilder().removeChild(1, 2).presentStack(new AlienViewBackend.PresentationEntry(51, 2, AmProtocol.PRES_NAV, "Bad")).build(0, 1, 2),
            new AmbpBuilder().create(50, AmProtocol.VIEW_VSTACK).setRoot(50).insertChild(50, 1, 0).build(0, 1, 2),
            new AmbpBuilder().presentStack().destroy(3).create(3, AmProtocol.VIEW_BOX).setRoot(3).build(0, 1, 2)
        };
        for (int i = 0; i < crossRole.length; i++) expectPatchReject(rec, backend, crossRole[i], 16, "H-4 cross-role #" + i);
        rec.applyValidated(rec.validatePatch(new AmbpBuilder().presentStack().destroy(3).create(99, AmProtocol.VIEW_BOX)
            .setRoot(99).removeChild(1, 2).destroy(2).destroy(1).build(0, 1, 2), 16), backend);
        check(backend.getRootId() == 99L, "H-4: fresh ID allowed");

        int itemH = 640;
        byte[][] lazyBad = {
            new AmbpBuilder().create(1, AmProtocol.VIEW_LAZY_LIST).setRoot(1).setFrame(1, 0, 0, 320 * 16, 4 * itemH)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1),
            new AmbpBuilder().create(1, AmProtocol.VIEW_LAZY_LIST).create(10, AmProtocol.VIEW_TEXT).setRoot(1)
                .insertChild(1, 10, 0).setFrame(10, 0, 0, 320 * 16, itemH)
                .listWindow(1, 1, 1, 0, 1, itemH, itemH, 0L, 0L, 0, 0).build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1),
            new AmbpBuilder().create(1, AmProtocol.VIEW_LAZY_LIST).create(10, AmProtocol.VIEW_TEXT).setRoot(1)
                .insertChild(1, 10, 0).setFrame(1, 0, 0, 320 * 16, itemH)
                .listWindow(1, 1, 1, 0, 1, itemH, itemH, 0L, 0L, 0, 0).build(AmProtocol.AMBP_FLAG_FULL_RESET, 2, 1)
        };
        for (int i = 0; i < lazyBad.length; i++) expectPatchReject(rec, backend, lazyBad[i], 16, "H-2 lazy #" + i);

        check(AlienJniBridge.nativeCommit(0L, 1L) == AmProtocol.AM_ERR_INVALID, "M-4 handle 0");
        check(AlienJniBridge.nativeCommit(-1L, 1L) == AmProtocol.AM_ERR_INVALID, "M-4 handle -1");
        check(AlienJniBridge.nativeCommit(0x8000000000000000L, 1L) == AmProtocol.AM_ERR_INVALID, "M-4 high-bit");
        check(AlienJniBridge.nativeDestroy((0x80000001L << 32)) == AmProtocol.AM_ERR_INVALID, "M-4 gen >= 2^31");
    }

    private static void testSolMeasureAndScrollHost(byte[] counterBc, byte[] pulseBc) {
        HeadlessAndroidBackend envBackend = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, envBackend)) {
            check(host.loadBytecode(counterBc) == AmProtocol.AM_OK && host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "H-1 host mount");
            check(host.getMeasureEnvGen() == 1L, "H-1 initial gen");
            HeadlessAndroidBackend.HeadlessNode root = envBackend.getNode(envBackend.getRootId());
            long label = root.children.get(0), button = root.children.get(1);
            check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AmProtocol.AM_OK && "Count: 1".equals(envBackend.getNode(label).getText()), "H-1 tap 1");
            check(host.invalidateMeasureEnvDeferred() == 2L, "H-1 bump gen");
            long mb = envBackend.getMutationCount();
            check(host.sendTap(button, 1, host.getReconciler().getCommittedViewEpoch()) == AmProtocol.AM_ERR_MEASURE_ENV, "H-1 stale tap");
            check(envBackend.getMutationCount() == mb && "Count: 1".equals(envBackend.getNode(label).getText()), "H-1 0 muts");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "H-1 recovery vp");
            check("Count: 1".equals(envBackend.getNode(envBackend.getNode(envBackend.getRootId()).children.get(0)).getText()), "H-1 preserved");
            check(host.invalidateMeasureEnv() == AmProtocol.AM_OK && host.getMeasureEnvGen() == 3L, "H-10 invalidateMeasureEnv");
            check("Count: 1".equals(envBackend.getNode(envBackend.getNode(envBackend.getRootId()).children.get(0)).getText()), "H-10 rebuilt");
        }

        HeadlessAndroidBackend sb = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, sb)) {
            int vpW = 360 * 16, vpH = 640 * 16;
            check(host.loadBytecode(pulseBc) == AmProtocol.AM_OK && host.sendViewport(16, vpW, vpH, 0, 0) == AmProtocol.AM_OK, "H-6 mount");
            HeadlessAndroidBackend.HeadlessNode list = sb.findFirstByKind(AmProtocol.VIEW_LAZY_LIST);
            check(list != null && list.listWindow != null && list.surfaceWidthQ4 == vpW, "H-6/M-2 list");
            AlienTouchHost.ScrollTrack tr = host.getScrollTrack(list.id);
            check(tr != null && tr.bindIncarnation > 0L, "H-6 track");
            check(host.sendScroll(list.id, 3200L, vpH, 256) == AmProtocol.AM_OK && !tr.hasPendingScroll && tr.committedLogicalScrollYQ4 == 3200L, "H-6 commit");
            long drops = host.getStaleScrollDropCount(), muts = sb.getMutationCount();
            long ep = host.getReconciler().getCommittedViewEpoch();
            sb.simulateScrollWithProvenance(list.id, 9600L, vpH, 128, ep, tr.scrollGen + 99L, tr.bindIncarnation);
            sb.simulateScrollWithProvenance(list.id, 9600L, vpH, 128, ep, tr.scrollGen, tr.bindIncarnation + 1L);
            check(host.getStaleScrollDropCount() == drops + 2L && sb.getMutationCount() == muts, "H-6 stale drops");
            host.invalidateMeasureEnvDeferred();
            list.scrollTargetYQ4 = 9600L; int rb = list.restoreCount;
            check(host.sendScroll(list.id, 9600L, vpH, 512) == AmProtocol.AM_ERR_MEASURE_ENV, "H-6/H-8 abort");
            check(tr.hasPendingScroll && tr.pendingLogicalScrollYQ4 == 9600L && list.scrollTargetYQ4 == 3200L && list.restoreCount == rb + 1, "H-6/H-8 retain+restore");

            sb.createView(901L, AmProtocol.VIEW_TEXT_FIELD); sb.setPropInt(901L, AmProtocol.PROP_TEXT_REV, 1);
            sb.setPropString(901L, AmProtocol.PROP_TEXT, "committed-text"); sb.getNode(901L).strProps.put(AmProtocol.PROP_TEXT, "uncommitted-edit");
            int tr0 = sb.getNode(901L).restoreCount;
            check(host.sendTextChange(901L, 0L, "uncommitted-edit", ep) == AmProtocol.AM_ERR_STALE_EVENT
                && sb.getNode(901L).restoreCount == tr0 + 1 && "committed-text".equals(sb.getNode(901L).getText()), "R2 H-10 unbound text");
            sb.createView(902L, AmProtocol.VIEW_TOGGLE); sb.setPropInt(902L, AmProtocol.PROP_CHECKED, 1);
            sb.getNode(902L).intProps.put(AmProtocol.PROP_CHECKED, 0);
            int gr0 = sb.getNode(902L).restoreCount;
            check(host.sendToggle(902L, 0L, false, ep) == AmProtocol.AM_ERR_STALE_EVENT
                && sb.getNode(902L).restoreCount == gr0 + 1 && sb.getNode(902L).isChecked(), "R2 H-10 unbound toggle");
        }
    }

    private static void testSolStaleWidgets(byte[] counterBc) {
        HeadlessAndroidBackend sb = new HeadlessAndroidBackend();
        try (AlienTouchHost host = new AlienTouchHost(0, sb)) {
            check(host.loadBytecode(counterBc) == AmProtocol.AM_OK && host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "R2 H-10 boot");
            long ep1 = host.getReconciler().getCommittedViewEpoch(); check(ep1 == 1L, "ep1");
            check(host.sendViewport(32, 320 * 16, 640 * 16, 0, 0) == AmProtocol.AM_OK, "ep2 reset");
            long ep2 = host.getReconciler().getCommittedViewEpoch(), seq = host.getReconciler().getCommittedFrameSeq();
            check(ep2 == 2L && seq == 1L, "ep2 seq1");
            long rootId = host.getReconciler().getCommittedRootId();
            long labelId = sb.getNode(rootId).children.get(0), buttonId = sb.getNode(rootId).children.get(1);
            byte[] mount = new AmbpBuilder().create(901L, AmProtocol.VIEW_TEXT_FIELD).create(902L, AmProtocol.VIEW_TOGGLE)
                .insertChild(rootId, 901L, 2).insertChild(rootId, 902L, 3)
                .setPropI32(901L, AmProtocol.PROP_FIELD_ID, 77).setPropI32(901L, AmProtocol.PROP_TEXT_REV, 1)
                .setPropStr(901L, AmProtocol.PROP_TEXT, "committed-text").bindEvent(901L, AmProtocol.EV_TEXT_CHANGE, 10L)
                .setPropI32(902L, AmProtocol.PROP_CHECKED, 1).bindEvent(902L, AmProtocol.EV_TOGGLE, 11L)
                .build(0, ep2, seq + 1L);
            host.getReconciler().applyValidated(host.getReconciler().validatePatch(mount, host.getCommittedScaleQ4()), sb);
            check("committed-text".equals(sb.getNode(901L).getText()) && host.getCommittedTextRev(901L) == 1L
                && "committed-text".equals(host.getCommittedText(901L)) && sb.getNode(902L).isChecked(), "mounted");

            long muts = sb.getMutationCount();
            long[][] badText = {{10L, ep1}, {999L, ep2}, {0L, ep2}};
            for (long[] bt : badText) {
                sb.getNode(901L).strProps.put(AmProtocol.PROP_TEXT, "bad-edit");
                int r0 = sb.getNode(901L).restoreCount;
                check(host.sendTextChange(901L, bt[0], "bad-edit", bt[1]) == AmProtocol.AM_ERR_STALE_EVENT
                    && sb.getNode(901L).restoreCount == r0 + 1 && "committed-text".equals(sb.getNode(901L).getText())
                    && host.getCommittedTextRev(901L) == 1L && "committed-text".equals(host.getCommittedText(901L))
                    && sb.getNode(901L).maxSeenTextRev == 1L && sb.getMutationCount() == muts, "R2 H-10 bad text");
            }
            sb.getNode(901L).strProps.put(AmProtocol.PROP_TEXT, "stale-submit"); int sr0 = sb.getNode(901L).restoreCount;
            check(host.sendTextSubmit(901L, 0L, "stale-submit", ep1) == AmProtocol.AM_ERR_STALE_EVENT
                && sb.getNode(901L).restoreCount == sr0 + 1 && "committed-text".equals(sb.getNode(901L).getText())
                && host.getCommittedTextRev(901L) == 1L, "R2 H-10 stale submit");

            long[][] badTog = {{11L, ep1}, {888L, ep2}, {0L, ep2}};
            for (long[] bt : badTog) {
                sb.getNode(902L).intProps.put(AmProtocol.PROP_CHECKED, 0); int r0 = sb.getNode(902L).restoreCount;
                check(host.sendToggle(902L, bt[0], false, bt[1]) == AmProtocol.AM_ERR_STALE_EVENT
                    && sb.getNode(902L).restoreCount == r0 + 1 && sb.getNode(902L).isChecked()
                    && sb.getMutationCount() == muts, "R2 H-10 bad toggle");
            }
            check(host.sendTap(buttonId, 1L, ep1) == AmProtocol.AM_ERR_STALE_EVENT
                && host.sendTap(buttonId, 999L, ep2) == AmProtocol.AM_ERR_STALE_EVENT
                && "Count: 0".equals(sb.getNode(labelId).getText()) && sb.getMutationCount() == muts, "R2 H-10 bad tap");

            host.invalidateMeasureEnvDeferred();
            sb.getNode(901L).strProps.put(AmProtocol.PROP_TEXT, "core-rej"); int cr0 = sb.getNode(901L).restoreCount;
            check(host.sendTextChange(901L, 10L, "core-rej", ep2) == AmProtocol.AM_ERR_MEASURE_ENV
                && sb.getNode(901L).restoreCount == cr0 + 1 && "committed-text".equals(sb.getNode(901L).getText())
                && host.getCommittedTextRev(901L) == 1L, "H-8 text core reject");
            sb.getNode(902L).intProps.put(AmProtocol.PROP_CHECKED, 0); int cr1 = sb.getNode(902L).restoreCount;
            check(host.sendToggle(902L, 11L, false, ep2) == AmProtocol.AM_ERR_MEASURE_ENV
                && sb.getNode(902L).restoreCount == cr1 + 1 && sb.getNode(902L).isChecked(), "H-8 toggle core reject");
        }
    }

    private static void testSolRemediationSuite(byte[] counterBc, byte[] pulseBc) {
        testSolReconcilerAndJniGuards();
        testSolMeasureAndScrollHost(counterBc, pulseBc);
        testSolStaleWidgets(counterBc);
        System.out.println("[PASS] 10. Sol remediation regressions (H-1..H-4, H-6..H-8, H-10, M-2, M-4)");
    }

    private static long xorshift64(long[] state) {
        long x = state[0]; x ^= (x << 13); x ^= (x >>> 7); x ^= (x << 17); state[0] = x; return x;
    }

    private static int randInt(long[] state, int bound) { return (int) (Long.remainderUnsigned(xorshift64(state), bound)); }

    private static void testMalformedAmbpFuzz(long[] rng) {
        AlienViewReconciler rec = new AlienViewReconciler();
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        byte[] boot = new AmbpBuilder().create(1, AmProtocol.VIEW_VSTACK).create(2, AmProtocol.VIEW_TEXT)
            .create(3, AmProtocol.VIEW_TEXT_FIELD).setRoot(1).presentStack().insertChild(1, 2, 0).insertChild(1, 3, 1)
            .setPropStr(2, AmProtocol.PROP_TEXT, "alive").setPropI32(3, AmProtocol.PROP_FIELD_ID, 11)
            .setPropI32(3, AmProtocol.PROP_TEXT_REV, 1).setPropStr(3, AmProtocol.PROP_TEXT, "ok")
            .setFrame(1, 0, 0, 5120, 10240).setFrame(2, 0, 0, 5120, 320).setFrame(3, 0, 320, 5120, 480)
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        rec.applyValidated(rec.validatePatch(boot, 16), backend);
        long mutsBefore = backend.getMutationCount(), hashBefore = backend.computeTreeHash();
        byte[] incSeed = new AmbpBuilder().setPropStr(2, AmProtocol.PROP_TEXT, "next-label")
            .setPropI32(3, AmProtocol.PROP_TEXT_REV, 3).setPropStr(3, AmProtocol.PROP_TEXT, "edited").build(0, 1, 2);
        for (int cut = 0; cut < incSeed.length; cut++) {
            byte[] tr = new byte[cut]; System.arraycopy(incSeed, 0, tr, 0, cut);
            expectPatchReject(rec, backend, tr, 16, "AMBP trunc@" + cut);
        }
        for (int i = 0; i < 300; i++) {
            byte[] bad;
            if (i < 120) {
                bad = new byte[randInt(rng, 256)];
                for (int j = 0; j < bad.length; j++) bad[j] = (byte) randInt(rng, 256);
                if (bad.length >= AmProtocol.AM_AMBP_HDR_SIZE && (i % 2 == 0)) {
                    AmProtocol.wrU32(bad, 0, AmProtocol.AM_MAGIC_AMBP & 0xFFFFFFFFL);
                    AmProtocol.wrU16(bad, 4, AmProtocol.AM_PROTO_VERSION); AmProtocol.wrU16(bad, 6, 0);
                    AmProtocol.wrU32(bad, 8, 1L); AmProtocol.wrU32(bad, 12, 2L); AmProtocol.wrU32(bad, 16, 1L + randInt(rng, 16));
                }
            } else {
                bad = incSeed.clone(); int mode = i % 5;
                if (mode == 0) AmProtocol.wrU16(bad, 6, 0x0002 << randInt(rng, 14));
                else if (mode == 1) { byte[] e = new byte[bad.length + 1]; System.arraycopy(bad, 0, e, 0, bad.length); e[bad.length] = 0x55; bad = e; }
                else if (mode == 2) bad[AmProtocol.AM_AMBP_HDR_SIZE] = (byte) (0x10 + randInt(rng, 200));
                else if (mode == 3) {
                    for (int p = AmProtocol.AM_AMBP_HDR_SIZE; p + 4 < bad.length; p++)
                        if (bad[p] == 'n' && bad[p + 1] == 'e' && bad[p + 2] == 'x') {
                            bad[p] = (byte) 0xED; bad[p + 1] = (byte) 0xA0; bad[p + 2] = (byte) 0x80; break;
                        }
                } else {
                    bad = new AmbpBuilder().create(99, AmProtocol.VIEW_TEXT_FIELD).insertChild(1, 99, 2)
                        .setPropI32(99, AmProtocol.PROP_FIELD_ID, 11).setPropI32(99, AmProtocol.PROP_TEXT_REV, 1)
                        .setPropStr(99, AmProtocol.PROP_TEXT, "dup").build(0, 1, 2);
                }
            }
            try { rec.validatePatch(bad, 16); } catch (AlienViewReconciler.PatchValidationException expected) {}
            check(backend.getMutationCount() == mutsBefore && backend.computeTreeHash() == hashBefore, "AMBP fuzz @" + i);
        }
        rec.applyValidated(rec.validatePatch(incSeed, 16), backend);
        check("next-label".equals(backend.getNode(2).getText()) && "edited".equals(backend.getNode(3).getText()), "post AMBP fuzz");
    }

    private static void testMalformedWirePacketFuzz(byte[] counterBc) {
        long[] rng = new long[]{0x9e3779b97f4a7c15L};
        testMalformedAmbpFuzz(rng);

        long h = AlienJniBridge.nativeCreate(0); check(h != 0L, "fuzz jni handle");
        try {
            for (int i = 0; i < 60; i++) {
                byte[] badBc = i < 25 ? java.util.Arrays.copyOf(counterBc, i) : counterBc.clone();
                if (i >= 25) badBc[randInt(rng, Math.min(48, badBc.length))] ^= 0xFF;
                check(AlienJniBridge.nativeLoadBytecode(h, badBc) != AmProtocol.AM_OK || i >= 25, "truncated AMBC");
            }
        } finally { check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "destroy ambc fuzz"); }

        long h2 = AlienJniBridge.nativeCreate(0);
        check(h2 != 0L && AlienJniBridge.nativeLoadBytecode(h2, counterBc) == AmProtocol.AM_OK, "amev fuzz handle");
        try {
            long[] extMeta = new long[AlienJniBridge.META_EXT_LEN];
            int[] receipts = new int[AlienJniBridge.RECEIPTS_BUF_LEN];
            byte[] tiny = new byte[8], scratch = new byte[4096];
            byte[] vp = AmProtocol.encodeSingleEvent(0, 0, 0, AmProtocol.EV_VIEWPORT, 0, 0, 0, 16, 320 * 16, 640 * 16, 0, 0, 1, null);
            boolean threw = false;
            try { AlienJniBridge.nativeStepInto(h2, vp, vp.length, new long[4], receipts, tiny); } catch (IllegalArgumentException e) { threw = true; }
            check(threw, "short outMeta throws");
            AlienJniBridge.nativeStepInto(h2, vp, vp.length + 1, extMeta, receipts, tiny);
            check(extMeta[AlienJniBridge.META_STATUS] == AmProtocol.AM_ERR_INVALID, "amevLen > len");
            AlienJniBridge.nativeStepInto(h2, vp, -1, extMeta, receipts, tiny);
            check(extMeta[AlienJniBridge.META_STATUS] == AmProtocol.AM_ERR_INVALID, "amevLen < 0");
            byte[] ov = AlienJniBridge.nativeStepInto(h2, vp, vp.length, extMeta, receipts, tiny);
            int st = (int) extMeta[AlienJniBridge.META_STATUS];
            check((st == AmProtocol.AM_STATUS_MEASURE_PENDING || st == AmProtocol.AM_STATUS_PATCH_PENDING)
                && ov != null && ov.length == (int) extMeta[AlienJniBridge.META_PAYLOAD_LEN], "overflow fallback");
            check(AlienJniBridge.nativeAbort(h2, extMeta[AlienJniBridge.META_TOKEN], AmProtocol.AM_ABORT_VALIDATION) == AmProtocol.AM_OK, "abort ov");
            for (int i = 0; i < 150; i++) {
                byte[] badEv = new byte[randInt(rng, 180)];
                for (int j = 0; j < badEv.length; j++) badEv[j] = (byte) randInt(rng, 256);
                if (badEv.length >= AmProtocol.AM_AMEV_HDR_SIZE && (i % 2 == 0)) {
                    AmProtocol.wrU32(badEv, 0, AmProtocol.AM_MAGIC_AMEV & 0xFFFFFFFFL);
                    AmProtocol.wrU16(badEv, 4, AmProtocol.AM_PROTO_VERSION); AmProtocol.wrU16(badEv, 6, 0x0008);
                }
                AlienJniBridge.nativeStepInto(h2, badEv, badEv.length, extMeta, receipts, scratch);
                int rs = (int) extMeta[AlienJniBridge.META_STATUS];
                if (rs == AmProtocol.AM_STATUS_MEASURE_PENDING || rs == AmProtocol.AM_STATUS_PATCH_PENDING)
                    AlienJniBridge.nativeAbort(h2, extMeta[AlienJniBridge.META_TOKEN], AmProtocol.AM_ABORT_VALIDATION);
                else check(rs < 0, "malformed AMEV");
            }
        } finally { check(AlienJniBridge.nativeDestroy(h2) == AmProtocol.AM_OK, "destroy amev fuzz"); }

        for (int i = 0; i < 120; i++) {
            byte[] badEf = new byte[1 + randInt(rng, 128)];
            for (int j = 0; j < badEf.length; j++) badEf[j] = (byte) randInt(rng, 256);
            if (badEf.length >= AmProtocol.AM_AMEF_HDR_SIZE && (i % 2 == 0)) {
                AmProtocol.wrU32(badEf, 0, AmProtocol.AM_MAGIC_AMEF & 0xFFFFFFFFL);
                AmProtocol.wrU16(badEf, 4, AmProtocol.AM_PROTO_VERSION);
                AmProtocol.wrU16(badEf, 6, (i % 4 == 0) ? 1 : 0); AmProtocol.wrU32(badEf, 12, (i % 4 == 2) ? 999L : 1L);
            }
            boolean rej = false;
            try { AmProtocol.decodeAmef(badEf); } catch (IllegalArgumentException e) { rej = true; }
            check(rej || badEf.length >= 24, "malformed AMEF");
        }
        System.out.println("[PASS] 12. malformed AMBP/AMEV/AMBC/AMEF wire-packet fuzzing (600+ cases) + JNI scratch rollback");
    }

    private static void testUtf8EmojiSurrogateEdges(byte[] counterBc) {
        String[] valid = {
            "", "\u0000", "a\u0000\u007F", "\u0080\u07FF\u0800\uD7FF\uE000\uFFFF", "a\u0000\uD83D\uDE42z",
            "\uD83D\uDC68\u200D\uD83D\uDC69\u200D\uD83D\uDC67\u200D\uD83D\uDC66",
            "\uD83C\uDDEF\uD83C\uDDF5\u65E5\u672C\u8A9E\u0000\u30C6\u30B9\u30C8",
            new String(Character.toChars(0x10000)) + new String(Character.toChars(0x10FFFF))
        };
        for (String s : valid) {
            byte[] u = AmProtocol.encodeUtf8(s);
            check(s.equals(AmProtocol.decodeUtf8Strict(u, 0, u.length)), "UTF-8 round-trip");
        }
        AlienViewReconciler rec = new AlienViewReconciler(); HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        AmbpBuilder b = new AmbpBuilder().create(1, AmProtocol.VIEW_VSTACK).setRoot(1);
        for (int i = 0; i < valid.length; i++)
            b.create(10 + i, AmProtocol.VIEW_TEXT).insertChild(1, 10 + i, i).setPropStr(10 + i, AmProtocol.PROP_TEXT, valid[i]);
        b.create(50, AmProtocol.VIEW_BOX).presentStack(new AlienViewBackend.PresentationEntry(1, 50, AmProtocol.PRES_SHEET, valid[5]));
        rec.applyValidated(rec.validatePatch(b.build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1), 16), backend);
        for (int i = 0; i < valid.length; i++) check(valid[i].equals(backend.getNode(10 + i).getText()), "AMBP UTF-8 @" + i);
        check(valid[5].equals(backend.getPresentStack().get(0).title), "PRESENT_STACK ZWJ title");

        byte[][] inv = {
            {(byte)0x80}, {(byte)0xBF}, {(byte)0xC0,(byte)0x80}, {(byte)0xC1,(byte)0xBF}, {(byte)0xC2},
            {(byte)0xC2,(byte)0x41}, {(byte)0xE0,(byte)0x80,(byte)0x80}, {(byte)0xE0,(byte)0x9F,(byte)0xBF},
            {(byte)0xE0,(byte)0xA0}, {(byte)0xED,(byte)0xA0,(byte)0x80}, {(byte)0xED,(byte)0xAF,(byte)0xBF},
            {(byte)0xED,(byte)0xB0,(byte)0x80}, {(byte)0xED,(byte)0xBF,(byte)0xBF},
            {(byte)0xED,(byte)0xA0,(byte)0xBD,(byte)0xED,(byte)0xB8,(byte)0x80},
            {(byte)0xF0,(byte)0x80,(byte)0x80,(byte)0x80}, {(byte)0xF0,(byte)0x8F,(byte)0xBF,(byte)0xBF},
            {(byte)0xF0,(byte)0x9F,(byte)0x98}, {(byte)0xF4,(byte)0x90,(byte)0x80,(byte)0x80},
            {(byte)0xF5,(byte)0x80,(byte)0x80,(byte)0x80}, {(byte)0xFE}, {(byte)0xFF},
            {'a',(byte)0xED,(byte)0xA0,(byte)0x80,'z'}
        };
        for (int i = 0; i < inv.length; i++) {
            boolean th = false;
            try { AmProtocol.decodeUtf8Strict(inv[i], 0, inv[i].length); } catch (IllegalArgumentException e) { th = true; }
            check(th, "invalid UTF-8 @" + i);
        }
        long h = AlienJniBridge.nativeCreate(0);
        check(h != 0L && AlienJniBridge.nativeLoadBytecode(h, counterBc) == AmProtocol.AM_OK, "utf8 jni");
        try {
            byte[] badEv = new byte[AmProtocol.AM_AMEV_HDR_SIZE + AmProtocol.AM_AMEV_REC_HDR_SIZE + 3];
            AmProtocol.wrU32(badEv, 0, AmProtocol.AM_MAGIC_AMEV & 0xFFFFFFFFL);
            AmProtocol.wrU16(badEv, 4, AmProtocol.AM_PROTO_VERSION); AmProtocol.wrU32(badEv, 8, 1L);
            AmProtocol.wrU32(badEv, 12, 1L); AmProtocol.wrU32(badEv, 16, 1L);
            int r = AmProtocol.AM_AMEV_HDR_SIZE; badEv[r] = (byte) AmProtocol.EV_TEXT_CHANGE; AmProtocol.wrU16(badEv, r + 2, 3);
            badEv[r + AmProtocol.AM_AMEV_REC_HDR_SIZE] = (byte) 0xED; badEv[r + AmProtocol.AM_AMEV_REC_HDR_SIZE + 1] = (byte) 0xA0;
            badEv[r + AmProtocol.AM_AMEV_REC_HDR_SIZE + 2] = (byte) 0x80;
            check(AlienJniBridge.step(h, badEv).status < 0, "JNI lone surrogate");
        } finally { check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "destroy utf8 jni"); }
        check(AmProtocol.lazyLogicalBaseQ4(Long.MAX_VALUE, 640L, Long.MAX_VALUE, 128L) >= 0L, "saturating base");
        check(!AmProtocol.lazyIsViewportCovered(Long.MAX_VALUE, Long.MAX_VALUE, 640L, 0L, 8388608L, 0L, 640L), "saturating covered");
        System.out.println("[PASS] 13. UTF-8 / emoji / ZWJ / embedded NUL / surrogate / overlong edge cases");
    }

    private static long runNestedStressOnce() {
        AlienViewReconciler rec = new AlienViewReconciler(); HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        long traceHash = 0xcbf29ce484222325L, totalItems = 150000L, nextId = 100L, epoch = 0L;
        int itemH = 640, listW = 320 * 16, listH = 4 * itemH; long contentH = totalItems * (long) itemH;
        int[] scales = {128, 16, 64, 128}, depthPlan = {1, 4, 8, 2, 0};
        for (int c = 0; c < scales.length; c++) {
            int scale = scales[c]; epoch++; long seq = 1L;
            long rootId = nextId++, mainList = nextId++, mainTf = nextId++, mainToggle = nextId++;
            long[] mainRows = {nextId++, nextId++, nextId++, nextId++};
            AmbpBuilder boot = new AmbpBuilder().create(rootId, AmProtocol.VIEW_VSTACK).create(mainList, AmProtocol.VIEW_LAZY_LIST)
                .create(mainTf, AmProtocol.VIEW_TEXT_FIELD).create(mainToggle, AmProtocol.VIEW_TOGGLE);
            for (long r : mainRows) boot.create(r, AmProtocol.VIEW_TEXT);
            boot.setRoot(rootId).presentStack().insertChild(rootId, mainList, 0).insertChild(rootId, mainTf, 1).insertChild(rootId, mainToggle, 2);
            for (int k = 0; k < 4; k++) boot.insertChild(mainList, mainRows[k], k);
            boot.setPropI32(mainTf, AmProtocol.PROP_FIELD_ID, 501).setPropI32(mainTf, AmProtocol.PROP_TEXT_REV, 1)
                .setPropStr(mainTf, AmProtocol.PROP_TEXT, "init-\uD83D\uDE80-" + c).setPropI32(mainToggle, AmProtocol.PROP_CHECKED, c & 1)
                .setFrame(rootId, 0, 0, listW, listH + 960).setFrame(mainList, 0, 0, listW, listH)
                .setFrame(mainTf, 0, listH, listW, 480).setFrame(mainToggle, 0, listH + 480, 960, 480);
            for (int k = 0; k < 4; k++) boot.setFrame(mainRows[k], 0, k * itemH, listW, itemH).setPropStr(mainRows[k], AmProtocol.PROP_TEXT, "MainRow " + k);
            boot.listWindow(mainList, 10L, totalItems, 0L, 4L, itemH, contentH, 0L, 0L, 0L, 0L);
            rec.applyValidated(rec.validatePatch(boot.build(AmProtocol.AMBP_FLAG_FULL_RESET, epoch, seq), scale), backend);
            check(backend.getNodesView().size() == 8 && rec.getCommittedNodeCount() == 8, "stress boot == 8");

            long[] mRoots = new long[8], mLists = new long[8], mR0 = new long[8], mR1 = new long[8], mTfs = new long[8];
            AlienViewBackend.PresentationEntry[] allEntries = new AlienViewBackend.PresentationEntry[8];
            int curDepth = 0;
            for (int s = 0; s < depthPlan.length; s++) {
                seq++; int target = depthPlan[s]; AmbpBuilder step = new AmbpBuilder();
                if (target > curDepth) {
                    for (int d = curDepth; d < target; d++) {
                        mRoots[d] = nextId++; mLists[d] = nextId++; mR0[d] = nextId++; mR1[d] = nextId++; mTfs[d] = nextId++;
                        allEntries[d] = new AlienViewBackend.PresentationEntry(2000L + d, mRoots[d], AmProtocol.PRES_NAV + (d % 3), "Modal-" + d + "-\uD83D\uDD25");
                        step.create(mRoots[d], AmProtocol.VIEW_VSTACK).create(mLists[d], AmProtocol.VIEW_LAZY_LIST)
                            .create(mR0[d], AmProtocol.VIEW_TEXT).create(mR1[d], AmProtocol.VIEW_TEXT).create(mTfs[d], AmProtocol.VIEW_TEXT_FIELD)
                            .insertChild(mRoots[d], mLists[d], 0).insertChild(mRoots[d], mTfs[d], 1)
                            .insertChild(mLists[d], mR0[d], 0).insertChild(mLists[d], mR1[d], 1)
                            .setPropI32(mTfs[d], AmProtocol.PROP_FIELD_ID, 600 + d).setPropI32(mTfs[d], AmProtocol.PROP_TEXT_REV, 1)
                            .setPropStr(mTfs[d], AmProtocol.PROP_TEXT, "modal-tf-" + d)
                            .setFrame(mRoots[d], 0, 0, listW, 2000).setFrame(mLists[d], 0, 0, listW, 2 * itemH)
                            .setFrame(mR0[d], 0, 0, listW, itemH).setFrame(mR1[d], 0, itemH, listW, itemH).setFrame(mTfs[d], 0, 2 * itemH, listW, 480)
                            .listWindow(mLists[d], 100L + d, 50L, 0L, 2L, itemH, 50L * itemH, 0L, 0L, 0L, 0L);
                    }
                    step.presentStack(java.util.Arrays.copyOf(allEntries, target));
                } else {
                    step.presentStack(java.util.Arrays.copyOf(allEntries, target));
                    for (int d = target; d < curDepth; d++) {
                        step.removeChild(mLists[d], mR0[d]).removeChild(mLists[d], mR1[d]).removeChild(mRoots[d], mLists[d])
                            .removeChild(mRoots[d], mTfs[d]).destroy(mR0[d]).destroy(mR1[d]).destroy(mLists[d]).destroy(mTfs[d]).destroy(mRoots[d]);
                    }
                }
                curDepth = target;
                long first = (long) (s + 1) * 25000L, origin = first * (long) itemH; int rev = s * 2 + 3;
                step.listWindow(mainList, 10L, totalItems, first, first + 4L, itemH, contentH, origin, origin, s + 1L, s + 1L)
                    .scrollTo(mainList, origin, s + 1L);
                if ((s & 1) == 0) step.setPropI32(mainTf, AmProtocol.PROP_TEXT_REV, rev).setPropStr(mainTf, AmProtocol.PROP_TEXT, "rev-first-\u65E5\u672C-" + s);
                else step.setPropStr(mainTf, AmProtocol.PROP_TEXT, "txt-first-\uD83E\uDD8A-" + s).setPropI32(mainTf, AmProtocol.PROP_TEXT_REV, rev);
                rec.applyValidated(rec.validatePatch(step.build(0, epoch, seq), scale), backend);
                int expN = 8 + curDepth * 5;
                check(backend.getNodesView().size() == expN && rec.getCommittedNodeCount() == expN && backend.getPresentStack().size() == curDepth, "stress counts");
                HeadlessAndroidBackend.ListWindowState win = backend.getNode(mainList).listWindow;
                for (int k = 0; k < 4; k++) check(backend.getNode(mainRows[k]).yQ4 == (int) (win.windowOriginYQ4 - win.logicalBaseYQ4 + (long) k * itemH), "rebased row");
                traceHash ^= backend.computeTreeHash(); traceHash *= 0x100000001b3L;
            }
            check(backend.getNodesView().size() == 8 && rec.getCommittedNodeCount() == 8, "post-dismiss");
        }
        return traceHash;
    }

    private static void testNestedPresentLazyTextFieldStress() {
        long h1 = runNestedStressOnce();
        long h2 = runNestedStressOnce();
        check(h1 == h2 && h1 != 0L, "nested stress deterministic hash mismatch");
        System.out.println("[PASS] 14. nested PRESENT_STACK (depth 0..8) + LAZY_LIST (8x rebase) + TEXT_FIELD + scale-reset stress (hash=0x"
            + Long.toHexString(h1) + ")");
    }
}
