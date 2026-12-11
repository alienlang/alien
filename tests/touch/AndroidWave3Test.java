package com.alien.touch;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Comprehensive headless OpenJDK 17 -Xcheck:jni test suite for Wave 3 Android
 * host semantics (docs/TOUCH-WAVE3.md sections A.2-A.6 and C.1-C.3):
 * URI/route grammar, bounded LruCache async IMAGE lifecycle, gesture &
 * pull-to-refresh classifier, WindowInsets/IME tracker, navigation transitions,
 * deep-link ingress FIFO, TalkBack accessibility, Wave 3 reconciler Pass 1/2,
 * and live DEV/RELEASE JNI bridge checks.
 */
public final class AndroidWave3Test {

    private static void check(boolean ok, String msg) {
        if (!ok) {
            throw new AssertionError("AndroidWave3Test FAIL: " + msg);
        }
    }

    private static void expectIAE(Runnable r, String label) {
        try {
            r.run();
        } catch (IllegalArgumentException expected) {
            return;
        }
        throw new AssertionError("Expected IllegalArgumentException for: " + label);
    }

    private static void expectPatchReject(AlienViewReconciler rec, HeadlessAndroidBackend backend,
                                          byte[] patch, String label) {
        long before = backend.getMutationCount();
        try {
            rec.validatePatch(patch, 16);
        } catch (AlienViewReconciler.PatchValidationException expected) {
            check(backend.getMutationCount() == before, label + ": mutated backend");
            return;
        }
        throw new AssertionError("Expected PatchValidationException for: " + label);
    }

    private static final class AmbpBuilder {
        private final ByteArrayOutputStream body = new ByteArrayOutputStream();
        private int opCount = 0;

        private void u8(int v) { body.write(v & 0xFF); }
        private void u16(int v) { u8(v); u8(v >>> 8); }
        private void u32(long v) { u16((int) v); u16((int) (v >>> 16)); }
        private void i32(int v) { u32(v & 0xFFFFFFFFL); }

        AmbpBuilder create(long id, int kind) {
            u8(AmProtocol.OP_CREATE); u32(id); u8(kind); opCount++; return this;
        }
        AmbpBuilder setRoot(long id) {
            u8(AmProtocol.OP_SET_ROOT); u32(id); opCount++; return this;
        }
        AmbpBuilder presentStack(AlienViewBackend.PresentationEntry... entries) {
            u8(AmProtocol.OP_PRESENT_STACK); u8(entries.length);
            for (AlienViewBackend.PresentationEntry pe : entries) {
                byte[] tb = pe.title.getBytes(StandardCharsets.UTF_8);
                u32(pe.screenId); u32(pe.rootNodeId); u8(pe.presKind); u16(tb.length);
                body.write(tb, 0, tb.length);
            }
            opCount++; return this;
        }
        AmbpBuilder insertChild(long parentId, long childId, int idx) {
            u8(AmProtocol.OP_INSERT_CHILD); u32(parentId); u32(childId); u32(idx); opCount++; return this;
        }
        AmbpBuilder setPropI32(long id, int propId, int val) {
            u8(AmProtocol.OP_SET_PROP_I32); u32(id); u16(propId); i32(val); opCount++; return this;
        }
        AmbpBuilder setPropStr(long id, int propId, String s) {
            byte[] utf8 = s.getBytes(StandardCharsets.UTF_8);
            u8(AmProtocol.OP_SET_PROP_STR); u32(id); u16(propId); u16(utf8.length);
            body.write(utf8, 0, utf8.length); opCount++; return this;
        }
        AmbpBuilder unsetProp(long id, int propId) {
            u8(AmProtocol.OP_UNSET_PROP); u32(id); u16(propId); opCount++; return this;
        }
        AmbpBuilder bindEvent(long id, int evKind, long handlerId) {
            u8(AmProtocol.OP_BIND_EVENT); u32(id); u8(evKind); u32(handlerId); opCount++; return this;
        }
        AmbpBuilder setFrame(long id, int x, int y, int w, int h) {
            u8(AmProtocol.OP_SET_FRAME); u32(id); i32(x); i32(y); i32(w); i32(h); opCount++; return this;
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

    private static String repeatChar(char c, int n) {
        char[] arr = new char[n];
        Arrays.fill(arr, c);
        return new String(arr);
    }

    /* ===================================================================== */
    /* 1. URI / Asset ID / Deep-Link Grammar                                 */
    /* ===================================================================== */

    private static void testUriValidator() {
        check(AlienImageUriValidator.isValidAssetId("a"), "1-char asset id");
        check(AlienImageUriValidator.isValidAssetId("hero_banner_01"), "valid asset id");
        check(AlienImageUriValidator.isValidAssetId(repeatChar('a', 64)), "64-char asset id");
        check(!AlienImageUriValidator.isValidAssetId(""), "empty asset id");
        check(!AlienImageUriValidator.isValidAssetId(repeatChar('a', 65)), "65-char asset id");
        check(!AlienImageUriValidator.isValidAssetId("Hero"), "uppercase asset id");
        check(!AlienImageUriValidator.isValidAssetId("a-b"), "hyphen asset id");
        check(!AlienImageUriValidator.isValidAssetId("a.png"), "dot asset id");

        check("avatar_1".equals(AlienImageUriValidator.parseBundleUri("bundle://avatar_1")), "bundle uri");
        check("bundle://avatar_1".equals(AlienImageUriValidator.canonicalImageCacheKey("bundle://avatar_1")),
            "bundle canonical key");
        check("bundle://avatar_1".equals(AlienImageUriValidator.canonicalBundleAssetKey("avatar_1")),
            "asset id normalizes to bundle:// key");
        check(AlienImageUriValidator.parseBundleUri("bundle://Bad") == null, "bundle uppercase reject");

        /* HTTPS image URIs */
        String[] okImg = AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/images/avatar.png");
        check(okImg != null && "cdn.example.com".equals(okImg[0]) && "/images/avatar.png".equals(okImg[1]),
            "valid https image");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/") != null, "root slash valid");
        /* Regression: missing slash MUST be rejected (zero implicit canonicalization) */
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com") == null,
            "reject https image without leading slash");
        check(AlienImageUriValidator.canonicalImageCacheKey("https://cdn.example.com") == null,
            "reject cache key without leading slash");
        check(AlienImageUriValidator.parseHttpsImage("http://cdn.example.com/a.png") == null, "reject http");
        check(AlienImageUriValidator.parseHttpsImage("https://CDN.example.com/a.png") == null, "reject upper host");
        check(AlienImageUriValidator.parseHttpsImage("https://localhost/a.png") == null, "reject 1-label host");
        check(AlienImageUriValidator.parseHttpsImage("https://127.0.0.1/a.png") == null, "reject ip literal");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com:443/a.png") == null, "reject port");
        check(AlienImageUriValidator.parseHttpsImage("https://user@cdn.example.com/a.png") == null, "reject userinfo");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/images/../a.png") == null, "reject ..");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/images/./a.png") == null, "reject .");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/a.png?x=1") == null, "reject query");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/a.png#top") == null, "reject frag");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/%2e%2e/a.png") == null, "reject escape");
        check(AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/images/") == null, "reject trailing /");

        /* Deep-link routes and URLs */
        check(AlienImageUriValidator.isValidDeepLinkRoute("/"), "root route");
        check(AlienImageUriValidator.isValidDeepLinkRoute("/feed/item_42-ok"), "valid route");
        check(!AlienImageUriValidator.isValidDeepLinkRoute("/feed/item.png"), "reject dot in route");
        check(!AlienImageUriValidator.isValidDeepLinkRoute("/feed/"), "reject trailing slash route");
        check(!AlienImageUriValidator.isValidDeepLinkRoute("/feed//1"), "reject empty segment");
        check("/feed".equals(AlienImageUriValidator.extractDeepLinkRoute("https://alien.example.com/feed")),
            "extract deep link route");
        check("/".equals(AlienImageUriValidator.extractDeepLinkRoute("https://alien.example.com/")),
            "extract root deep link route");
        /* Regression: missing slash MUST be rejected on deep-link URLs */
        check(AlienImageUriValidator.extractDeepLinkRoute("https://alien.example.com") == null,
            "reject deep link url without slash");
        check(AlienImageUriValidator.parseDeepLinkUrl("https://alien.example.com") == null,
            "parseDeepLinkUrl reject missing slash");
    }

    /* ===================================================================== */
    /* 2. Bounded IMAGE LruCache & Draw Geometry                             */
    /* ===================================================================== */

    private static void testImageLruCache() {
        check(AlienImageLruCache.targetLongSide(0, 100, 16) == 0, "zero-width non-enqueue");
        check(AlienImageLruCache.targetLongSide(100, 0, 16) == 0, "zero-height non-enqueue");
        check(AlienImageLruCache.targetLongSide(100 * 16, 50 * 16, 32) == 200, "targetLongSide 2x");
        check(AlienImageLruCache.targetLongSide(2000 * 16, 100 * 16, 48) == 1024, "targetLongSide cap 1024");
        check(AlienImageLruCache.targetLongSideForSource(100 * 16, 100 * 16, 48, 80, 60) == 80,
            "never upsample past source");

        /* Exact i64 draw geometry */
        AlienImageLruCache.DrawRect contain = AlienImageLruCache.computeDrawRect(1600, 1600, 400, 200, 0);
        check(contain.dwQ4 == 1600 && contain.dhQ4 == 800 && contain.dxQ4 == 0 && contain.dyQ4 == 400,
            "contain 2:1 into square");
        AlienImageLruCache.DrawRect cover = AlienImageLruCache.computeDrawRect(1600, 1600, 400, 200, 1);
        check(cover.dwQ4 == 3200 && cover.dhQ4 == 1600 && cover.dxQ4 == -800 && cover.dyQ4 == 0,
            "cover 2:1 into square");
        AlienImageLruCache.DrawRect stretch = AlienImageLruCache.computeDrawRect(1600, 800, 100, 100, 2);
        check(stretch.dwQ4 == 1600 && stretch.dhQ4 == 800 && stretch.dxQ4 == 0 && stretch.dyQ4 == 0,
            "stretch fills frame");
        check(AlienImageLruCache.computeDrawRect(0, 100, 100, 100, 0).isEmpty(), "zero frame empty");
        /* Regression: large COVER draw rect must stay exact i64 without int32 overflow */
        AlienImageLruCache.DrawRect bigCover = AlienImageLruCache.computeDrawRect(
            1000000, 1000000, 4096, 1, AlienImageLruCache.IMAGE_FIT_COVER);
        check(!bigCover.isEmpty() && bigCover.dwQ4 == 4096000000L && bigCover.dhQ4 == 1000000L
            && bigCover.dxQ4 == -2047500000L && bigCover.dyQ4 == 0L,
            "large COVER draw rect stays exact i64");

        check(AlienImageLruCache.isAcceptableSourceSize(4096, 4096), "4096x4096 max source");
        check(!AlienImageLruCache.isAcceptableSourceSize(4097, 100), "4097 axis reject");
        check(!AlienImageLruCache.isAcceptableSourceSize(0, 100), "0 axis reject");

        AlienImageLruCache cache = new AlienImageLruCache();
        AlienImageLruCache.Key k1 = new AlienImageLruCache.Key("bundle://a", 128, 1);
        AlienImageLruCache.Key k2 = new AlienImageLruCache.Key("bundle://b", 128, 1);
        AlienImageLruCache.Key k3 = new AlienImageLruCache.Key("bundle://c", 128, 1);

        /* 2-worker cap & duplicate in-flight rejection */
        check(cache.reserveInFlight(k1, 1024 * 1024, 4 * 1024 * 1024), "reserve k1");
        check(!cache.reserveInFlight(k1, 1024 * 1024, 0), "reject duplicate in-flight key");
        check(cache.reserveInFlight(k2, 1024 * 1024, 4 * 1024 * 1024), "reserve k2");
        check(!cache.reserveInFlight(k3, 1024 * 1024, 0), "reject 3rd concurrent worker");

        /* Cancel-while-running holds storage until worker calls releaseInFlight */
        check(cache.cancelInFlight(k2), "cancel k2 in flight");
        check(cache.snapshot().activeJobs == 2 && cache.snapshot().decodedBytesUsed == 2 * 1024 * 1024,
            "cancelled worker still holds bytes until completion");
        /* MED-1: uncancelInFlight re-activates a cancelled in-flight job without double-accounting */
        check(cache.uncancelInFlight(k2, 999L), "uncancel k2 in flight");
        check(cache.snapshot().activeJobs == 2 && cache.snapshot().totalReservations == 2,
            "uncancel preserves exact reservation count");
        check(cache.cancelInFlight(k2), "re-cancel k2 in flight");
        check(!cache.releaseInFlight(k2, true, "ignored"), "cancelled job does not commit to cache");
        check(cache.getCached(k2) == null && cache.snapshot().activeJobs == 1, "cancelled bytes released once");
        check(!cache.uncancelInFlight(k2, 1000L), "uncancel absent key returns false");

        /* Re-test uncancelInFlight commits cleanly when not re-cancelled */
        check(cache.reserveInFlight(k2, 1024 * 1024, 512), "reserve k2 again");
        check(cache.cancelInFlight(k2), "cancel k2 before re-request");
        check(cache.uncancelInFlight(k2, 1001L), "uncancel k2 on new waiter");
        check(cache.releaseInFlight(k2, true, "bmpB"), "uncancelled k2 commits to cache");
        check(cache.getCached(k2) != null && "bmpB".equals(cache.getCached(k2).payload),
            "uncancelled k2 payload resident");
        check(cache.releaseCacheEntry(k2), "drop unpinned k2 before 64-entry test");

        /* Commit k1 to cache & pin it */
        check(cache.releaseInFlight(k1, true, "bmpA"), "commit k1");
        check(cache.pin(k1), "pin k1");

        /* 64-entry cap: fill remaining 63 unpinned entries, then verify 65th evicts oldest unpinned */
        for (int i = 0; i < 63; i++) {
            AlienImageLruCache.Key ki = new AlienImageLruCache.Key("bundle://img_" + i, 32, 1);
            check(cache.reserveInFlight(ki, 4096, 100), "reserve fill " + i);
            check(cache.releaseInFlight(ki, true, "p" + i), "commit fill " + i);
        }
        check(cache.snapshot().cachedEntries == 64, "cache at 64-entry cap");
        AlienImageLruCache.Key k65 = new AlienImageLruCache.Key("bundle://img_65", 32, 1);
        check(cache.reserveInFlight(k65, 4096, 100), "65th evicts unpinned LRU");
        check(cache.releaseInFlight(k65, true, "p65"), "commit 65th");
        check(cache.snapshot().cachedEntries == 64, "cache never exceeds 64");
        check(cache.getCached(k1) != null, "pinned k1 survived eviction");

        /* Regression: 64 pinned cached entries must NOT allow a 65th live buffer via reserveInFlight(k1) */
        AlienImageLruCache fullCache = new AlienImageLruCache();
        AlienImageLruCache.Key fk0 = null;
        for (int i = 0; i < 64; i++) {
            AlienImageLruCache.Key fk = new AlienImageLruCache.Key("bundle://full_" + i, 32, 1);
            if (i == 0) fk0 = fk;
            check(fullCache.reserveInFlight(fk, 1024, 0), "fullCache reserve " + i);
            check(fullCache.releaseInFlight(fk, true, "p" + i), "fullCache commit " + i);
            check(fullCache.pin(fk), "fullCache pin " + i);
        }
        check(!fullCache.reserveInFlight(fk0, 1024, 0),
            "64 pinned cached entries reject duplicate-key reserveInFlight (strict 64-slot cap)");
        check(fullCache.tearDown() == 64 && fullCache.snapshot().totalReservations == fullCache.snapshot().totalReleases,
            "fullCache teardown accounting exact");

        /* Waiting queue bounded at 64 distinct entries */
        for (int i = 0; i < 70; i++) {
            AlienImageLruCache.Key kw = new AlienImageLruCache.Key("bundle://wait_" + i, 32, 1);
            boolean enq = cache.enqueueWaiting(kw);
            check(enq == (i < 64), "waiting cap at 64 idx=" + i);
        }

        /* Teardown releases every reservation exactly once (63 cached + 1 in-flight = 64 slot cap) */
        cache.unpin(k1);
        check(cache.reserveInFlight(k3, 8192, 50), "active job before teardown");
        int released = cache.tearDown();
        check(released == 64, "teardown released 63 cached + 1 in-flight = 64 total slots");
        AlienImageLruCache.Snapshot snap = cache.snapshot();
        check(snap.tornDown && snap.decodedBytesUsed == 0L && snap.encodedBytesReserved == 0L
            && snap.activeJobs == 0 && snap.queuedWaiting == 0, "clean zero state after teardown");
        check(snap.totalReservations == snap.totalReleases,
            "exactly-once accounting: res=" + snap.totalReservations + " rel=" + snap.totalReleases);
        check(!cache.reserveInFlight(k2, 4096, 0), "post-teardown reserve rejected");
        check(!cache.enqueueWaiting(k2), "post-teardown enqueue rejected");
    }

    /* ===================================================================== */
    /* 3. Gesture & Pull-to-Refresh Classifier                               */
    /* ===================================================================== */

    private static void testGestures() {
        AlienGestureClassifier.Binding lp = new AlienGestureClassifier.Binding(10, 100, 1, 1, true, true);
        AlienGestureClassifier.Binding sw = new AlienGestureClassifier.Binding(10, 101, 1, 1, true, true);
        AlienGestureClassifier.Binding rf = new AlienGestureClassifier.Binding(20, 102, 1, 1, true, true);

        /* LONG_PRESS: 499ms reject, 500ms accept even BEFORE release (deadline timer!) */
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 1000, false, false),
            new AlienGestureClassifier.Sample(0, 128, 128, 1499, true, false)
        }, lp, sw, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "long-press 499ms reject");

        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 1000, false, false),
            new AlienGestureClassifier.Sample(0, 128, -128, 1500, false, false)
        }, lp, sw, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.LONG_PRESS, "long-press 500ms deadline without release");

        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 1000, false, false),
            new AlienGestureClassifier.Sample(0, 129, 0, 1500, true, false)
        }, lp, sw, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "long-press 129q4 reject");

        /* SWIPE exact boundaries: 1..500ms, 767/768q4, a>=2*b, scroll-axis ownership */
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 767, 0, 200, true, false)
        }, null, sw, null, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "swipe 767q4 reject");

        AlienGestureClassifier.Result rRight = AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 768, 384, 600, true, false)
        }, null, sw, null, AlienGestureClassifier.NativeScrollAxis.VERTICAL, 0, false);
        check(rRight.kind == AlienGestureClassifier.Kind.SWIPE && rRight.direction == 2
            && rRight.elapsedMs == 500, "horizontal swipe right inside vertical scroller");

        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 768, 385, 200, true, false)
        }, null, sw, null, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "swipe dominance a<2*b reject");

        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 0, 800, 200, true, false)
        }, null, sw, null, AlienGestureClassifier.NativeScrollAxis.VERTICAL, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "vertical swipe blocked inside vertical scroller");

        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 800, 0, 601, true, false)
        }, null, sw, null, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "swipe 501ms reject");

        /* REFRESH: 1023/1024q4, logical offset 0, precedence over SWIPE */
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 0, 1023, 250, true, false)
        }, null, null, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "refresh 1023q4 reject");

        AlienGestureClassifier.Result rRef = AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 512, 1024, 250, true, false)
        }, null, sw, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false);
        check(rRef.kind == AlienGestureClassifier.Kind.REFRESH && rRef.arg0 == 1024,
            "refresh 1024q4 wins over swipe");

        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 0, 1200, 250, true, false)
        }, null, null, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 16, false).kind
            == AlienGestureClassifier.Kind.NONE, "refresh rejected at nonzero logical scroll");

        /* Regression: vertical scroll container allows REFRESH at offset 0 AND blocks vertical SWIPE at offset > 0 */
        AlienGestureClassifier.Result rVertRef = AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 0, 1200, 250, true, false)
        }, null, sw, rf, AlienGestureClassifier.NativeScrollAxis.VERTICAL, 0, false);
        check(rVertRef.kind == AlienGestureClassifier.Kind.REFRESH && rVertRef.arg0 == 1200,
            "vertical scroll container admits REFRESH at logical offset 0");
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 0, 1200, 250, true, false)
        }, null, sw, rf, AlienGestureClassifier.NativeScrollAxis.VERTICAL, 16, false).kind
            == AlienGestureClassifier.Kind.NONE,
            "vertical scroll container with REFRESH bound still blocks vertical SWIPE at offset > 0");

        check(AlienGestureClassifier.accessibilityRefresh(rf).arg0 == 1024, "a11y refresh pull=1024");
        check(AlienGestureClassifier.isSwipeRecordValid(-768, 0, 1, 1), "swipe wire valid left");
        check(!AlienGestureClassifier.isSwipeRecordValid(-768, 0, 2, 1), "swipe wire sign mismatch");
        check(AlienGestureClassifier.isRefreshRecordValid(1024), "refresh wire valid 1024");
        check(!AlienGestureClassifier.isRefreshRecordValid(1023), "refresh wire invalid 1023");

        /* R357: overflow/wraparound & Long.MIN_VALUE guards */
        check(AlienGestureClassifier.dominantDirection(Long.MIN_VALUE, 0L) == 1, "dominantDirection(Long.MIN_VALUE, 0) == LEFT");
        check(AlienGestureClassifier.dominantDirection(0L, Long.MIN_VALUE) == 3, "dominantDirection(0, Long.MIN_VALUE) == UP");
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, Long.MAX_VALUE, 0, 1000, false, false),
            new AlienGestureClassifier.Sample(0, Long.MIN_VALUE, 0, 1600, true, false)
        }, lp, sw, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "coord subtraction wraparound cannot forge LONG_PRESS");
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, Long.MIN_VALUE, false, false),
            new AlienGestureClassifier.Sample(0, 1000, 0, 100L, true, false)
        }, lp, sw, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "timestamp overflow rejected");
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 10, 0, 200, true, false),
            new AlienGestureClassifier.Sample(0, 1000, 0, 300, true, false)
        }, lp, sw, rf, AlienGestureClassifier.NativeScrollAxis.NONE, 0, false).kind
            == AlienGestureClassifier.Kind.NONE, "intermediate release sample rejected");
    }

    /* ===================================================================== */
    /* 4. WindowInsets / IME Tracker (Finding #5 Regressions + A.5.3)        */
    /* ===================================================================== */

    private static void testInsetsTracker() {
        /* Non-finite & overflow rejections */
        expectIAE(() -> AlienInsetsTracker.pointsToQ4Nonneg(Double.NaN), "pointsToQ4Nonneg NaN");
        expectIAE(() -> AlienInsetsTracker.pointsToQ4Nonneg(Double.POSITIVE_INFINITY), "pointsToQ4Nonneg +Inf");
        expectIAE(() -> AlienInsetsTracker.pointsToQ4Nonneg(-1.0), "pointsToQ4Nonneg negative");
        expectIAE(() -> AlienInsetsTracker.pointsToQ4Nonneg(40_000_000.0), "pointsToQ4Nonneg overflow");
        expectIAE(() -> AlienInsetsTracker.pointsToQ4Signed(Double.NaN), "pointsToQ4Signed NaN");
        expectIAE(() -> AlienInsetsTracker.pointsToQ4Signed(Double.NEGATIVE_INFINITY), "pointsToQ4Signed -Inf");
        expectIAE(() -> AlienInsetsTracker.pxToQ4Android(500_000_000L, 16), "pxToQ4Android overflow");
        expectIAE(() -> AlienInsetsTracker.pxToQ4Android(100L, 15), "pxToQ4Android bad scale");
        expectIAE(() -> AlienInsetsTracker.q4ToPxAndroid((long) AmProtocol.AM_Q4_COORD_MAX + 1L, 16),
            "q4ToPxAndroid overflow");
        expectIAE(() -> AlienInsetsTracker.computeScaleQ4FromPxPerDp(Double.NaN), "scale NaN");
        expectIAE(() -> AlienInsetsTracker.computeScaleQ4FromPxPerDp(0.0), "scale 0");

        check(AlienInsetsTracker.pointsToQ4Nonneg(10.5) == 168, "pointsToQ4Nonneg 10.5");
        check(AlienInsetsTracker.pointsToQ4Signed(-10.5) == -168, "pointsToQ4Signed -10.5");
        check(AlienInsetsTracker.pxToQ4Android(100, 32) == 800, "pxToQ4Android 2x");
        check(AlienInsetsTracker.q4ToPxAndroid(800, 32) == 100, "q4ToPxAndroid 2x");
        check(AlienInsetsTracker.computeScaleQ4FromPxPerDp(2.75) == 44, "2.75x density -> 44");
        check(AlienInsetsTracker.maxMergeEdgePx(48, 84) == 84, "maxMergeEdgePx");
        expectIAE(() -> AlienInsetsTracker.maxMergeEdgePx(-1, 10), "maxMergeEdgePx negative");

        /* Docked IME contracts (Rect + Android WindowInsets.Type.ime()) */
        check(AlienInsetsTracker.dockedImeBottomPxFromRect(0, 900, 1080, 1280, 1080, 1280) == 380,
            "docked IME rect");
        check(AlienInsetsTracker.dockedImeBottomPxFromRect(40, 900, 1040, 1280, 1080, 1280) == 0,
            "floating IME rect -> 0");
        check(AlienInsetsTracker.dockedImeBottomPxFromRect(0, 800, 1080, 1180, 1080, 1280) == 0,
            "undocked IME rect -> 0");
        expectIAE(() -> AlienInsetsTracker.dockedImeBottomPxFromRect(-1, 900, 1080, 1280, 1080, 1280),
            "negative IME rect");

        check(AlienInsetsTracker.dockedImeBottomPxFromInsets(0, 0, 0, 380, 1080, 1280) == 380,
            "Android WindowInsets.Type.ime() docked keyboard");
        check(AlienInsetsTracker.dockedImeBottomPxFromInsets(20, 0, 0, 380, 1080, 1280) == 0,
            "non-full-width IME insets -> 0");
        expectIAE(() -> AlienInsetsTracker.dockedImeBottomPxFromInsets(-1, 0, 0, 380, 1080, 1280),
            "negative IME inset");
        expectIAE(() -> AlienInsetsTracker.dockedImeBottomPxFromInsets(0, 0, 0, 1281, 1080, 1280),
            "IME inset exceeds container height");

        /* Offered root rect union + negative clamp */
        AlienInsetsTracker.Env env = new AlienInsetsTracker.Env(32, 6000, 12000, 400, 300, 100, 200, 3000, 1);
        AlienInsetsTracker.RootRect rr = AlienInsetsTracker.computeOfferedRoot(env);
        check(rr.xQ4 == 100 && rr.yQ4 == 400 && rr.wQ4 == 5700 && rr.hQ4 == 8600,
            "offered root uses max(safe_bottom=300, kb=3000)=3000");
        AlienInsetsTracker.RootRect neg = AlienInsetsTracker.computeOfferedRoot(
            new AlienInsetsTracker.Env(16, -50, -20, 10, 10, 10, 10, 10, 1));
        check(neg.xQ4 == 0 && neg.yQ4 == 0 && neg.wQ4 == 0 && neg.hQ4 == 0,
            "negative w/h clamped to non-negative RootRect");

        /* validateStaged: committed == null AND rollover/out-of-envelope checks */
        AlienInsetsTracker tracker = new AlienInsetsTracker();
        check(tracker.validateStaged(new AlienInsetsTracker.Env(16, 1000, 2000, 0, 0, 0, 0, 0, 0))
            == AmProtocol.AM_ERR_INVALID, "committed==null rejects gen 0");
        check(tracker.validateStaged(new AlienInsetsTracker.Env(16, 1000, 2000, 0, 0, 0, 0, 0,
            AmProtocol.AM_ROLLOVER_LIMIT)) == AmProtocol.AM_ERR_INVALID, "committed==null rejects rollover");
        check(tracker.validateStaged(new AlienInsetsTracker.Env(16, -1, 2000, 0, 0, 0, 0, 0, 1))
            == AmProtocol.AM_ERR_INVALID, "committed==null rejects negative dim");

        /* Burst coalescing + gen monotonicity + regression rejection */
        tracker.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 0);
        tracker.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        AlienInsetsTracker.Env c1 = tracker.commitTuple();
        check(c1.measureEnvGen == 1L && c1.keyboardBottomQ4 == 2400, "burst coalesced to gen 1");
        tracker.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tracker.commitTuple().measureEnvGen == 1L, "identical retry reuses gen 1");
        check(tracker.validateStaged(new AlienInsetsTracker.Env(32, 6000, 12000, 100, 100, 0, 0, 0, 1))
            == AmProtocol.AM_ERR_MEASURE_ENV, "same gen different geometry rejected");
        check(tracker.validateStaged(new AlienInsetsTracker.Env(32, 6000, 12000, 100, 100, 0, 0, 0,
            AmProtocol.AM_ROLLOVER_LIMIT)) == AmProtocol.AM_ERR_INVALID, "committed!=null rejects rollover");

        /* Non-spinning faulted pair quiescence */
        tracker.markEnvGenFaulted(1L, 1L);
        check(tracker.isEnvGenFaulted(1L, 1L) && !tracker.isEnvGenFaulted(1L, 2L)
            && !tracker.isEnvGenFaulted(2L, 1L), "faulted pair quiescence scoped to (codeEpoch, gen)");

        /* Regression: font-change bump MUST advance measureEnvGen even when geometry is unchanged */
        long fontGen = tracker.bumpGenerationForFontChange();
        tracker.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tracker.getPending().measureEnvGen == fontGen && fontGen > c1.measureEnvGen,
            "font-change bump advances pending gen on identical geometry");
        AlienInsetsTracker.Env c2 = tracker.commitTuple();
        check(c2.measureEnvGen == fontGen, "font-change bump commits new gen on identical geometry");

        /* Regression: syncMinimumGen keeps insetsTracker aligned with hostMeasureEnvGen */
        tracker.syncMinimumGen(fontGen + 5L);
        tracker.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tracker.getPending().measureEnvGen == fontGen + 5L,
            "syncMinimumGen advances pending gen to host floor");
        check(tracker.commitTuple().measureEnvGen == fontGen + 5L,
            "syncMinimumGen commits at host floor");
    }

    /* ===================================================================== */
    /* 5. Deep-Link Ingress FIFO (Finding #6 Regressions + A.5.4)            */
    /* ===================================================================== */

    private static void testDeepLinkQueue() {
        AlienDeepLinkQueue q = new AlienDeepLinkQueue(1L, null);
        /* Cold launch: enqueue 20, retain first 16 in order, drop newest 4 */
        for (int i = 0; i < 20; i++) {
            long id = q.enqueue("/item_" + i);
            check((i < 16) ? (id == i + 1L) : (id == 0L), "fifo 16 cap idx=" + i);
        }
        check(q.size() == 16 && q.overflowDropCount() == 4L, "4 newest dropped");
        check(q.peekDrainable() == null, "cannot drain before first mount");

        /* Reject non-positive codeEpoch on markFirstMountCommitted */
        expectIAE(() -> q.markFirstMountCommitted(0L), "codeEpoch 0 reject");
        expectIAE(() -> q.markFirstMountCommitted(-1L), "codeEpoch -1 reject");

        q.markFirstMountCommitted(1L);
        AlienDeepLinkQueue.Entry head = q.peekDrainable();
        check(head != null && "/item_0".equals(head.route) && head.codeEpoch == 1L, "cold-launch stamped");
        check(!q.retireHead(999L), "mismatched retireHead no-op");
        check(q.retireHead(head.ingressId) && q.size() == 15, "exact head retired");

        /* Regression: dropFaultedHead clears a trapped head entry without head-of-line blocking */
        AlienDeepLinkQueue.Entry trapped = q.peekDrainable();
        check(trapped != null && "/item_1".equals(trapped.route), "second entry at head");
        check(!q.dropFaultedHead(999L) && q.size() == 15, "mismatched dropFaultedHead no-op");
        check(q.dropFaultedHead(trapped.ingressId) && q.size() == 14, "trapped head dropped cleanly");
        check("/item_2".equals(q.peekDrainable().route), "queue advances past trapped head");

        /* Code epoch advance immediately dequeues stale entries; rejects regressed epoch */
        q.onCodeEpochAdvanced(2L);
        check(q.size() == 0 && q.staleEpochDropCount() == 14L, "stale entries dequeued immediately");
        expectIAE(() -> q.onCodeEpochAdvanced(1L), "regressed codeEpoch reject");
        expectIAE(() -> q.onCodeEpochAdvanced(0L), "zero codeEpoch reject");

        /* Verified URL allowlist check */
        Set<String> hosts = Collections.singleton("alien.example.com");
        Set<String> routes = new HashSet<String>(Arrays.asList("/", "/feed"));
        check(q.enqueueVerifiedUrl("https://alien.example.com/feed", hosts, routes) != 0L, "allowlisted url");
        check(q.enqueueVerifiedUrl("https://alien.example.com", hosts, routes) == 0L, "missing slash url reject");
        check(q.enqueueVerifiedUrl("https://evil.example.com/feed", hosts, routes) == 0L, "host denied");
        check(q.enqueueVerifiedUrl("https://alien.example.com/secret", hosts, routes) == 0L, "route denied");

        /* Post-teardown ignores late OS callbacks */
        check(q.tearDown() == 1 && q.isTornDown(), "teardown freed 1 entry");
        check(q.tearDown() == 0, "second teardown returns 0");
        check(q.enqueue("/feed") == 0L && q.size() == 0 && q.postTeardownIgnoredCount() == 1L,
            "post-teardown enqueue ignored");
        check(q.peekDrainable() == null && !q.retireHead(1L), "post-teardown drain/retire disabled");
    }

    /* ===================================================================== */
    /* 6. TalkBack Accessibility (Finding #7 Regressions + A.5.5)            */
    /* ===================================================================== */

    private static void testAccessibility() {
        check(AlienAccessibility.parseRole("") == AlienAccessibility.Role.NATURAL, "empty role");
        check(AlienAccessibility.parseRole("progress") == AlienAccessibility.Role.PROGRESS, "progress role");
        check(AlienAccessibility.parseRole("progressbar") == AlienAccessibility.Role.PROGRESS, "progressbar alias");
        check(AlienAccessibility.parseRole("Button") == null, "case-sensitive role reject");
        check(AlienAccessibility.isValidTraitMask(0x07), "valid trait mask");
        check(!AlienAccessibility.isValidTraitMask(0x08), "invalid trait bit");

        /* Finding #7: null role rejected for every view kind */
        for (int k = 0; k < AmProtocol.VIEW_KIND_COUNT; k++) {
            check(!AlienAccessibility.isRoleAllowedForKind(k, null), "null role rejected for kind " + k);
        }
        check(!AlienAccessibility.isRoleAllowedForKind(AmProtocol.VIEW_TEXT_FIELD, AlienAccessibility.Role.BUTTON),
            "TEXT_FIELD rejects non-natural role");
        check(!AlienAccessibility.isRoleAllowedForKind(AmProtocol.VIEW_TOGGLE, AlienAccessibility.Role.BUTTON),
            "TOGGLE rejects non-natural role");
        check(AlienAccessibility.isRoleAllowedForKind(AmProtocol.VIEW_BOX, AlienAccessibility.Role.BUTTON),
            "BOX accepts button role");

        AlienAccessibility.Semantics hdr = AlienAccessibility.resolve(
            AmProtocol.VIEW_TEXT, "Title", "header", 0, true);
        check(hdr.heading && "Title".equals(hdr.name), "header implies heading");
        AlienAccessibility.Semantics hid = AlienAccessibility.resolve(
            AmProtocol.VIEW_BUTTON, "Secret", "button", AlienAccessibility.A11Y_TRAIT_HIDDEN | 0x03, true);
        check(hid.hidden && hid.name == null && !hid.heading && !hid.selected
            && hid.role == AlienAccessibility.Role.NATURAL, "hidden dominates");

        /* Finding #7: unlabelled unbound containers, decorative IMAGE, and SPACER are NOT stops */
        AlienAccessibility.Semantics natural = AlienAccessibility.resolve(
            AmProtocol.VIEW_BOX, "", "", 0, true);
        int[] nonStops = {
            AmProtocol.VIEW_BOX, AmProtocol.VIEW_VSTACK, AmProtocol.VIEW_HSTACK,
            AmProtocol.VIEW_ZSTACK, AmProtocol.VIEW_SCROLL_VIEW, AmProtocol.VIEW_LAZY_LIST,
            AmProtocol.VIEW_IMAGE, AmProtocol.VIEW_SPACER
        };
        for (int k : nonStops) {
            check(!AlienAccessibility.isAccessibilityStop(k, natural, false, false),
                "unlabelled unbound kind " + k + " is NOT a stop");
        }
        check(AlienAccessibility.isAccessibilityStop(AmProtocol.VIEW_BOX, natural, true, false),
            "bound TAP makes container a stop");
        check(AlienAccessibility.isAccessibilityStop(AmProtocol.VIEW_TEXT, natural, false, false),
            "VIEW_TEXT is natural stop");
        check(!AlienAccessibility.isAccessibilityStop(AmProtocol.VIEW_BUTTON, hid, true, false),
            "hidden overrides bound TAP");
        check("android.widget.ProgressBar".equals(
            AlienAccessibility.androidClassNameFor(AlienAccessibility.Role.PROGRESS)), "ProgressBar class");
        check(AlienAccessibility.androidClassNameFor(null) == null, "null role class");
    }

    /* ===================================================================== */
    /* 7. Navigation Transitions (A.5.4)                                     */
    /* ===================================================================== */

    private static void testNavTransitions() {
        List<AlienViewBackend.PresentationEntry> empty = Collections.emptyList();
        List<AlienViewBackend.PresentationEntry> nav1 = Collections.singletonList(
            new AlienViewBackend.PresentationEntry(1, 10, AmProtocol.PRES_NAV, "Detail"));
        List<AlienViewBackend.PresentationEntry> nav1Rename = Collections.singletonList(
            new AlienViewBackend.PresentationEntry(1, 10, AmProtocol.PRES_NAV, "Renamed"));
        List<AlienViewBackend.PresentationEntry> sheet1 = Collections.singletonList(
            new AlienViewBackend.PresentationEntry(1, 10, AmProtocol.PRES_SHEET, "Sheet"));

        AlienNavTransition.TransitionPlan push = AlienNavTransition.classify(
            empty, nav1, false, false, 1, AmProtocol.NAV_TRANSITION_SLIDE, 0);
        check(push.kind == AlienNavTransition.Kind.PUSH && push.style == AmProtocol.NAV_TRANSITION_SLIDE
            && push.outgoingRootId == 1 && push.destinationRootId == 10, "NAV push slide");

        AlienNavTransition.TransitionPlan pop = AlienNavTransition.classify(
            nav1, empty, false, false, 1, 0, AmProtocol.NAV_TRANSITION_FADE);
        check(pop.kind == AlienNavTransition.Kind.POP && pop.style == AmProtocol.NAV_TRANSITION_FADE
            && pop.outgoingRootId == 10 && pop.destinationRootId == 1, "NAV pop fade");

        check(AlienNavTransition.classify(nav1, nav1Rename, false, false, 1, 2, 2).kind
            == AlienNavTransition.Kind.SNAP, "title change snaps");
        check(AlienNavTransition.classify(empty, sheet1, false, false, 1, 2, 0).kind
            == AlienNavTransition.Kind.SNAP, "modal sheet snaps");
        check(AlienNavTransition.classify(empty, nav1, true, false, 1, 2, 0).kind
            == AlienNavTransition.Kind.SNAP, "FULL_RESET snaps");
        check(AlienNavTransition.classify(empty, nav1, false, true, 1, 2, 0).kind
            == AlienNavTransition.Kind.SNAP, "reducedMotion snaps");

        check(AlienNavTransition.canAllocateOverlay(1024, 1024), "4 MiB exact overlay fits");
        check(!AlienNavTransition.canAllocateOverlay(1025, 1024), ">4 MiB overlay rejected");
        check(AlienNavTransition.isNavPopStillValid(nav1, 1, 10, 0), "nav pop valid");
        check(!AlienNavTransition.isNavPopStillValid(nav1, 2, 10, 0), "nav pop mismatched screen");
    }

    /* ===================================================================== */
    /* 8. Wave 3 Reconciler + Headless Post-Commit IMAGE / A11y / Sweep      */
    /* ===================================================================== */

    private static void testReconcilerAndHeadlessWave3() {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        backend.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        backend.configureImageHttpsAllowlist(
            Collections.singleton("cdn.example.com"),
            new HashSet<String>(Arrays.asList("/a.png", "/b.png")), 16);
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_WAVE3_V1);

        /* Mount root VSTACK + IMAGE + SCROLL_VIEW + SPACER */
        byte[] init = new AmbpBuilder()
            .create(1, AmProtocol.VIEW_VSTACK)
            .create(2, AmProtocol.VIEW_IMAGE)
            .create(3, AmProtocol.VIEW_SCROLL_VIEW)
            .create(4, AmProtocol.VIEW_SPACER)
            .create(5, AmProtocol.VIEW_TEXT)
            .setRoot(1)
            .presentStack()
            .insertChild(1, 2, 0)
            .insertChild(1, 3, 1)
            .insertChild(1, 4, 2)
            .insertChild(1, 5, 3)
            .setFrame(1, 0, 0, 1600, 3200)
            .setFrame(2, 0, 0, 1600, 1600)
            .setFrame(3, 0, 1600, 1600, 1600)
            .setPropStr(2, AmProtocol.PROP_ASSET_ID, "hero_1")
            .setPropI32(2, AmProtocol.PROP_IMAGE_FIT, AmProtocol.IMAGE_FIT_COVER)
            .setPropI32(2, AmProtocol.PROP_IMAGE_ASPECT_Q4, 16)
            .bindEvent(3, AmProtocol.EV_REFRESH, 50)
            .setPropI32(3, AmProtocol.PROP_REFRESHING, 1)
            .setPropStr(5, AmProtocol.PROP_A11Y_ROLE, "header")
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        rec.applyValidated(rec.validatePatch(init, 16), backend);

        /* Pass 2 launched ZERO jobs before commit */
        check(backend.getImageJobsAdmittedCount() == 0L, "Pass 2 launches zero image jobs before commit");
        backend.onCommitPublished(1L, 1L, 1L);
        check(backend.getImageJobsAdmittedCount() == 1L, "T1 commit admits 1 image job");
        long t1ReqGen = backend.getNode(2).imageRequestGen;

        /* Uncommitted candidate B followed by abort launches ZERO jobs */
        byte[] swapToB = new AmbpBuilder()
            .setPropStr(2, AmProtocol.PROP_IMAGE_URI, "https://cdn.example.com/b.png")
            .unsetProp(2, AmProtocol.PROP_ASSET_ID)
            .build(0, 1, 2);
        /* Validate replacing asset_id with image_uri even when SET precedes UNSET */
        AlienViewReconciler.ValidatedPatch vpB = rec.validatePatch(swapToB, 16);
        check(vpB != null, "final-candidate allows SET IMAGE_URI before UNSET ASSET_ID");
        backend.onCandidateAborted();
        check(backend.getImageJobsAdmittedCount() == 1L, "aborted candidate launches zero jobs");

        /* Turn T2 commit B -> cancels A and admits B */
        rec.applyValidated(vpB, backend);
        backend.onCommitPublished(1L, 1L, 2L);
        check(backend.getImageJobsAdmittedCount() == 2L, "T2 commit admits B");
        check(backend.getImageCache().snapshot().activeJobs == 1, "T2 cancelled A cleanly");

        /* Turn T3 commit A again -> requestGeneration strictly advances */
        byte[] backToA = new AmbpBuilder()
            .unsetProp(2, AmProtocol.PROP_IMAGE_URI)
            .setPropStr(2, AmProtocol.PROP_ASSET_ID, "hero_1")
            .build(0, 1, 3);
        rec.applyValidated(rec.validatePatch(backToA, 16), backend);
        backend.onCommitPublished(1L, 1L, 3L);
        check(backend.getNode(2).imageRequestGen > t1ReqGen, "T3 A->B->A advances requestGeneration");

        /* Exhaustive Layer A OP_BIND_EVENT sweep 0..255 on Wave 3 */
        for (int k = 0; k <= 255; k++) {
            byte[] p = new AmbpBuilder().bindEvent(3, k, 99).build(0, 1, 4);
            boolean expectedOk = (k >= 2 && k <= 6) || k == 11 || k == 12;
            if (expectedOk) {
                rec.validatePatch(p, 16);
            } else {
                expectPatchReject(rec, backend, p, "Wave3 OP_BIND_EVENT kind=" + k);
            }
        }
        /* Kind-specific bind rejections */
        expectPatchReject(rec, backend,
            new AmbpBuilder().bindEvent(5, AmProtocol.EV_REFRESH, 99).build(0, 1, 4),
            "EV_REFRESH on TEXT rejected");
        expectPatchReject(rec, backend,
            new AmbpBuilder().bindEvent(4, AmProtocol.EV_LONG_PRESS, 99).build(0, 1, 4),
            "EV_LONG_PRESS on SPACER rejected");
        expectPatchReject(rec, backend,
            new AmbpBuilder().bindEvent(4, AmProtocol.EV_SWIPE, 99).build(0, 1, 4),
            "EV_SWIPE on SPACER rejected");

        /* Wave 3 prop conflict & applicability rejections */
        expectPatchReject(rec, backend,
            new AmbpBuilder().setPropStr(2, AmProtocol.PROP_IMAGE_URI, "https://cdn.example.com/a.png")
                .build(0, 1, 4),
            "conflicting asset_id + image_uri rejected");
        expectPatchReject(rec, backend,
            new AmbpBuilder().setPropI32(5, AmProtocol.PROP_IMAGE_FIT, 0).build(0, 1, 4),
            "IMAGE_FIT=0 on non-IMAGE rejected");
        expectPatchReject(rec, backend,
            new AmbpBuilder().bindEvent(3, AmProtocol.EV_REFRESH, 0).build(0, 1, 4),
            "unbinding EV_REFRESH while refreshing=1 rejected");
        expectPatchReject(rec, backend,
            new AmbpBuilder().setPropI32(5, AmProtocol.PROP_NAV_TRANSITION, 1).build(0, 1, 4),
            "NAV_TRANSITION on non-NAV-root rejected");
        expectPatchReject(rec, backend,
            new AmbpBuilder().setPropStr(5, AmProtocol.PROP_A11Y_ROLE, "bogus").build(0, 1, 4),
            "unknown A11Y_ROLE rejected");

        /* Headless TalkBack subtree hidden + non-stop checks */
        check(!backend.isNodeAccessibilityStop(1), "unlabelled VSTACK not a stop");
        check(!backend.isNodeAccessibilityStop(2), "unlabelled unbound IMAGE not a stop");
        check(backend.isNodeAccessibilityStop(5), "header TEXT is a stop");
        byte[] hideRoot = new AmbpBuilder()
            .setPropI32(1, AmProtocol.PROP_A11Y_TRAITS, AmProtocol.A11Y_TRAIT_HIDDEN)
            .build(0, 1, 4);
        rec.applyValidated(rec.validatePatch(hideRoot, 16), backend);
        check(backend.isHiddenInAccessibilitySubtree(5) && !backend.isNodeAccessibilityStop(5),
            "hidden VSTACK hides descendant TEXT");

        /* Legacy reconciler rejects Wave 3 props and events */
        AlienViewReconciler legacyRec = new AlienViewReconciler(AmProtocol.PROFILE_LEGACY_V1);
        expectPatchReject(legacyRec, backend,
            new AmbpBuilder().create(1, AmProtocol.VIEW_IMAGE).setRoot(1)
                .setPropI32(1, AmProtocol.PROP_IMAGE_FIT, 1)
                .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1),
            "legacy rejects PROP_IMAGE_FIT");

        /* Regression: shared in-flight image key survives destroying one sibling VIEW_IMAGE node */
        HeadlessAndroidBackend shareBackend = new HeadlessAndroidBackend();
        shareBackend.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        shareBackend.createView(1, AmProtocol.VIEW_BOX);
        shareBackend.createView(2, AmProtocol.VIEW_IMAGE);
        shareBackend.createView(3, AmProtocol.VIEW_IMAGE);
        shareBackend.setRoot(1);
        shareBackend.insertChild(1, 2, 0);
        shareBackend.insertChild(1, 3, 1);
        shareBackend.setFrame(2, 0, 0, 1024, 1024);
        shareBackend.setFrame(3, 0, 0, 1024, 1024);
        shareBackend.setPropString(2, AmProtocol.PROP_ASSET_ID, "shared_icon");
        shareBackend.setPropString(3, AmProtocol.PROP_ASSET_ID, "shared_icon");
        shareBackend.onCommitPublished(1L, 1L, 1L);
        AlienImageLruCache.Key sharedKey = shareBackend.getNode(2).committedImageKey;
        check(shareBackend.getImageCache().isInFlight(sharedKey), "shared key admitted once");
        shareBackend.destroyView(3);
        check(shareBackend.getImageCache().isInFlight(sharedKey),
            "destroying sibling node 3 must NOT cancel shared in-flight job needed by node 2");
        check(shareBackend.completeHeadlessImageJob(2, sharedKey, shareBackend.getNode(2).imageRequestGen, true),
            "surviving node 2 completes shared image job cleanly");
        shareBackend.clearAll();

        /* MED-2 headless regression: 4 pinned 1024px (16 MiB) + 5th waiting -> unpin/destroy drains waiting queue */
        HeadlessAndroidBackend drainBackend = new HeadlessAndroidBackend();
        drainBackend.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        drainBackend.createView(1, AmProtocol.VIEW_BOX);
        drainBackend.setRoot(1);
        for (int i = 1; i <= 4; i++) {
            long nid = 100 + i;
            drainBackend.createView(nid, AmProtocol.VIEW_IMAGE);
            drainBackend.insertChild(1, nid, i - 1);
            drainBackend.setFrame(nid, 0, 0, 1024 * 16, 1024 * 16);
            drainBackend.setPropString(nid, AmProtocol.PROP_ASSET_ID, "big_" + i);
        }
        drainBackend.onCommitPublished(1L, 1L, 1L);
        /* Complete the 4 jobs in batches of 2 workers (completion automatically drains the next 2) */
        for (int pass = 0; pass < 4; pass++) {
            for (int i = 1; i <= 4; i++) {
                HeadlessAndroidBackend.HeadlessNode hn = drainBackend.getNode(100 + i);
                if (drainBackend.getImageCache().isInFlight(hn.committedImageKey)) {
                    check(drainBackend.completeHeadlessImageJob(hn.id, hn.committedImageKey, hn.imageRequestGen, true),
                        "complete big_" + i);
                }
            }
        }
        AlienImageLruCache.Snapshot full4 = drainBackend.getImageCache().snapshot();
        check(full4.cachedEntries == 4 && full4.decodedBytesUsed == AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES
                && full4.activeJobs == 0 && full4.queuedWaiting == 0,
            "4 pinned 1024px fill exact 16 MiB budget");
        /* 5th 1024px image waits */
        drainBackend.createView(105, AmProtocol.VIEW_IMAGE);
        drainBackend.insertChild(1, 105, 4);
        drainBackend.setFrame(105, 0, 0, 1024 * 16, 1024 * 16);
        drainBackend.setPropString(105, AmProtocol.PROP_ASSET_ID, "big_5");
        drainBackend.onCommitPublished(1L, 1L, 2L);
        AlienImageLruCache.Key k5 = drainBackend.getNode(105).committedImageKey;
        check(drainBackend.getImageCache().isWaiting(k5) && drainBackend.getImageCache().snapshot().activeJobs == 0,
            "5th 1024px waits while 16 MiB is fully pinned");
        /* Destroying node 101 unpins big_1 -> waiting queue drains IMMEDIATELY and admits big_5 */
        drainBackend.destroyView(101);
        check(drainBackend.getImageCache().isInFlight(k5) && !drainBackend.getImageCache().isWaiting(k5),
            "MED-2: unpinning big_1 via destroyView immediately admits waiting big_5");
        check(drainBackend.completeHeadlessImageJob(105, k5, drainBackend.getNode(105).imageRequestGen, true),
            "big_5 completes and publishes cleanly");

        /* MED-2 FIFO priority: newer small request must NOT jump ahead of older waiting large request */
        drainBackend.destroyView(102); /* frees 4 MiB (12 MiB pinned) */
        drainBackend.createView(106, AmProtocol.VIEW_IMAGE);
        drainBackend.insertChild(1, 106, 0);
        drainBackend.setFrame(106, 0, 0, 512 * 16, 512 * 16); /* 1 MiB -> 13 MiB pinned, 3 MiB free */
        drainBackend.setPropString(106, AmProtocol.PROP_ASSET_ID, "med_1");
        drainBackend.onCommitPublished(1L, 1L, 3L);
        HeadlessAndroidBackend.HeadlessNode n106 = drainBackend.getNode(106);
        check(drainBackend.completeHeadlessImageJob(106, n106.committedImageKey, n106.imageRequestGen, true),
            "pin med_1 (13 MiB used, 3 MiB free)");
        /* Enqueue big_6 (4 MiB -> waits) then small_1 (16 KiB -> must queue behind big_6!) */
        drainBackend.createView(107, AmProtocol.VIEW_IMAGE);
        drainBackend.insertChild(1, 107, 1);
        drainBackend.setFrame(107, 0, 0, 1024 * 16, 1024 * 16);
        drainBackend.setPropString(107, AmProtocol.PROP_ASSET_ID, "big_6");
        drainBackend.onCommitPublished(1L, 1L, 4L);
        AlienImageLruCache.Key k6 = drainBackend.getNode(107).committedImageKey;
        check(drainBackend.getImageCache().isWaiting(k6), "big_6 queued when only 3 MiB free");

        drainBackend.createView(108, AmProtocol.VIEW_IMAGE);
        drainBackend.insertChild(1, 108, 2);
        drainBackend.setFrame(108, 0, 0, 64 * 16, 64 * 16);
        drainBackend.setPropString(108, AmProtocol.PROP_ASSET_ID, "small_1");
        drainBackend.onCommitPublished(1L, 1L, 5L);
        AlienImageLruCache.Key kSmall = drainBackend.getNode(108).committedImageKey;
        check(!drainBackend.getImageCache().isInFlight(kSmall) && drainBackend.getImageCache().isWaiting(kSmall),
            "MED-2 FIFO: newer small_1 must NOT jump ahead of older waiting big_6");
        /* Cancelling head waiter big_6 via destroyView(107) immediately drains small_1 */
        drainBackend.destroyView(107);
        check(drainBackend.getImageCache().isInFlight(kSmall) && !drainBackend.getImageCache().isWaiting(kSmall),
            "MED-2 cancel-head: removing big_6 immediately admits waiting small_1");
        AlienImageLruCache drainCacheBeforeClear = drainBackend.getImageCache();
        drainBackend.clearAll();
        check(drainCacheBeforeClear.snapshot().totalReservations == drainCacheBeforeClear.snapshot().totalReleases,
            "drainBackend clearAll accounting exact");

        /* Teardown releases every reservation exactly once */
        AlienImageLruCache beforeClear = backend.getImageCache();
        backend.clearAll();
        AlienImageLruCache.Snapshot ts = beforeClear.snapshot();
        check(ts.tornDown && ts.totalReservations == ts.totalReleases,
            "headless clearAll released all image reservations exactly once");
    }

    /* ===================================================================== */
    /* 9. Live JNI Bridge Wave 3 Checks (DEV & RELEASE -Xcheck:jni)          */
    /* ===================================================================== */

    private static void testLiveJniWave3() {
        /* Unknown tier, unknown profile, and Wave 3 unknown cap bits fail closed with 0 */
        check(AlienJniBridge.nativeCreateWithTierProfile(0, -1, AmProtocol.PROFILE_WAVE3_V1) == 0L,
            "negative tier rejected");
        check(AlienJniBridge.nativeCreateWithTierProfile(0, 4, AmProtocol.PROFILE_WAVE3_V1) == 0L,
            "unknown tier 4 rejected");
        check(AlienJniBridge.nativeCreateWithTierProfile(0, 0, 99) == 0L,
            "unknown profile rejected");
        check(AlienJniBridge.nativeCreateWithTierProfile(0x20, 0, AmProtocol.PROFILE_WAVE3_V1) == 0L,
            "Wave 3 unknown policy cap bit 0x20 rejected");

        /* Valid Wave 3 handle creation across all 4 slab tiers */
        int[] tiers = {
            AlienJniBridge.SLAB_TIER_MAX,
            AlienJniBridge.SLAB_TIER_COMPACT,
            AlienJniBridge.SLAB_TIER_FEED,
            AlienJniBridge.SLAB_TIER_WIDGET
        };
        for (int tier : tiers) {
            long h = AlienJniBridge.nativeCreateWithTierProfile(
                AmProtocol.CAP_TIMER | AmProtocol.CAP_NET, tier, AmProtocol.PROFILE_WAVE3_V1);
            check(h != 0L, "Wave 3 create tier=" + tier);
            check(AlienJniBridge.nativeCommittedProfile(h) == AmProtocol.PROFILE_WAVE3_V1,
                "nativeCommittedProfile == WAVE3");
            check(AlienJniBridge.nativeBindEmbeddedAot(h) == AmProtocol.AM_ERR_UNAVAILABLE,
                "nativeBindEmbeddedAot cleanly reports UNAVAILABLE without embedded AOT");

            if (!AlienJniBridge.nativeIsReleaseBuild()) {
                long[] meta = new long[AlienJniBridge.META_LEN];
                int[] receipts = new int[AlienJniBridge.RECEIPTS_BUF_LEN];
                byte[] res = AlienJniBridge.nativeHotReload(h, new byte[4], null, meta, receipts);
                check(res == null && meta[AlienJniBridge.META_STATUS] == AmProtocol.AM_ERR_INVALID,
                    "DEV nativeHotReload rejects Wave 3 handle");
            } else {
                boolean threw = false;
                try {
                    AlienJniBridge.nativeHotReload(h, new byte[4], null,
                        new long[AlienJniBridge.META_LEN], new int[16]);
                } catch (UnsatisfiedLinkError expected) {
                    threw = true;
                }
                check(threw, "RELEASE omits nativeHotReload");
            }
            check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "destroy Wave 3 handle");
        }

        /* Regression: AlienTouchHost.invalidateMeasureEnv() keeps insetsTracker gen >= hostMeasureEnvGen */
        HeadlessAndroidBackend invBackend = new HeadlessAndroidBackend();
        AlienTouchHost invHost = new AlienTouchHost(
            0x1F, invBackend, AlienJniBridge.SLAB_TIER_FEED, AmProtocol.PROFILE_WAVE3_V1);
        try {
            check(invHost.invalidateMeasureEnv() == AmProtocol.AM_OK, "pre-layout invalidateMeasureEnv ok");
            invHost.getInsetsTracker().setPendingFromAbsolutes(32, 6400, 12800, 400, 200, 0, 0, 0);
            check(invHost.getInsetsTracker().getPending().measureEnvGen >= invHost.getMeasureEnvGen(),
                "insetsTracker staged gen stays synchronized with hostMeasureEnvGen");
        } finally {
            invHost.close();
        }

        /* Golden paired VIEWPORT(1) + INSETS(13) AMEV encoding (108 bytes) */
        byte[] envBatch = AmProtocol.encodeViewportAndInsets(
            1L, 2L, AmProtocol.AM_EV_FLAG_REQUEST_RESET, 1234L,
            32, 6000, 12000, 400, 300, 100, 200, 2400, 7L);
        check(envBatch.length == 108, "paired VIEWPORT+INSETS length == 108");
        check(AmProtocol.rdU32(envBatch, 16) == 2L, "paired batch count == 2");
        check(AmProtocol.rdU8(envBatch, 20) == AmProtocol.EV_VIEWPORT, "rec0 == VIEWPORT");
        check(AmProtocol.rdU32(envBatch, 20 + 40) == 7L, "rec0 aux_seq == 7");
        check(AmProtocol.rdU8(envBatch, 64) == AmProtocol.EV_INSETS, "rec1 == INSETS");
        check(AmProtocol.rdI32(envBatch, 64 + 24) == 100, "rec1 safe_left == 100");
        check(AmProtocol.rdI32(envBatch, 64 + 28) == 200, "rec1 safe_right == 200");
        check(AmProtocol.rdI32(envBatch, 64 + 32) == 2400, "rec1 keyboard_bottom == 2400");
        check(AmProtocol.rdU32(envBatch, 64 + 40) == 7L, "rec1 aux_seq == 7");
        check(AmProtocol.rdU32(envBatch, 20 + 12) == AmProtocol.rdU32(envBatch, 64 + 12),
            "rec0 and rec1 timestamps match");
    }

    public static void main(String[] args) {
        AlienJniBridge.loadLibrary();
        testUriValidator();
        testImageLruCache();
        testGestures();
        testInsetsTracker();
        testDeepLinkQueue();
        testAccessibility();
        testNavTransitions();
        testReconcilerAndHeadlessWave3();
        testLiveJniWave3();
        System.out.println("[PASS] AndroidWave3Test: URI/cache/gestures/insets/deep-link/a11y/nav/reconciler/JNI ("
            + (AlienJniBridge.nativeIsReleaseBuild() ? "RELEASE" : "DEV") + ")");
    }
}
