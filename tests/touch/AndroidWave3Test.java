package com.alien.touch;

import com.alien.touch.AndroidPulseFeedSmoke.AmbpBuilder;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Headless OpenJDK 17 -Xcheck:jni test suite for Wave 3 Android host semantics:
 * URI/route grammar, bounded LruCache async IMAGE lifecycle, gesture & pull-to-refresh
 * classifier, WindowInsets/IME tracker, navigation transitions, deep-link FIFO,
 * TalkBack accessibility, Wave 3 reconciler Pass 1/2, and live DEV/RELEASE JNI checks.
 */
public final class AndroidWave3Test {
    private static void check(boolean ok, String msg) {
        if (!ok) throw new AssertionError("AndroidWave3Test FAIL: " + msg);
    }

    private static void expectIAE(Runnable r, String label) {
        try { r.run(); } catch (IllegalArgumentException expected) { return; }
        throw new AssertionError("Expected IllegalArgumentException for: " + label);
    }

    private static void expectReject(AlienViewReconciler rec, HeadlessAndroidBackend backend, byte[] p, String l) {
        AndroidPulseFeedSmoke.expectPatchReject(rec, backend, p, 16, l);
    }

    private static AlienGestureClassifier.Result gClassify(long x1, long y1, long t0, long t1, boolean rel,
            AlienGestureClassifier.Binding lp, AlienGestureClassifier.Binding sw, AlienGestureClassifier.Binding rf,
            AlienGestureClassifier.NativeScrollAxis ax, long off) {
        return AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, t0, false, false),
            new AlienGestureClassifier.Sample(0, x1, y1, t1, rel, false)
        }, lp, sw, rf, ax, off, false);
    }

    private static void testUriValidator() {
        check(AlienImageUriValidator.isValidAssetId("a") && AlienImageUriValidator.isValidAssetId("hero_banner_01")
            && AlienImageUriValidator.isValidAssetId(AndroidPulseFeedSmoke.repeatChar('a', 64)), "valid asset ids");
        for (String bad : new String[]{ "", AndroidPulseFeedSmoke.repeatChar('a', 65), "Hero", "a-b", "a.png" })
            check(!AlienImageUriValidator.isValidAssetId(bad), "bad asset id: " + bad);
        check("avatar_1".equals(AlienImageUriValidator.parseBundleUri("bundle://avatar_1"))
            && "bundle://avatar_1".equals(AlienImageUriValidator.canonicalImageCacheKey("bundle://avatar_1"))
            && "bundle://avatar_1".equals(AlienImageUriValidator.canonicalBundleAssetKey("avatar_1"))
            && AlienImageUriValidator.parseBundleUri("bundle://Bad") == null, "bundle uris");

        String[] okImg = AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/images/avatar.png");
        check(okImg != null && "cdn.example.com".equals(okImg[0]) && "/images/avatar.png".equals(okImg[1])
            && AlienImageUriValidator.parseHttpsImage("https://cdn.example.com/") != null, "valid https images");
        check(AlienImageUriValidator.canonicalImageCacheKey("https://cdn.example.com") == null, "no-slash cache key");
        for (String bad : new String[]{
            "https://cdn.example.com", "http://cdn.example.com/a.png", "https://CDN.example.com/a.png",
            "https://localhost/a.png", "https://127.0.0.1/a.png", "https://cdn.example.com:443/a.png",
            "https://user@cdn.example.com/a.png", "https://cdn.example.com/images/../a.png",
            "https://cdn.example.com/images/./a.png", "https://cdn.example.com/a.png?x=1",
            "https://cdn.example.com/a.png#top", "https://cdn.example.com/%2e%2e/a.png",
            "https://cdn.example.com/images/"
        }) check(AlienImageUriValidator.parseHttpsImage(bad) == null, "reject https: " + bad);

        check(AlienImageUriValidator.isValidDeepLinkRoute("/") && AlienImageUriValidator.isValidDeepLinkRoute("/feed/item_42-ok"), "valid routes");
        for (String bad : new String[]{ "/feed/item.png", "/feed/", "/feed//1" })
            check(!AlienImageUriValidator.isValidDeepLinkRoute(bad), "bad route: " + bad);
        check("/feed".equals(AlienImageUriValidator.extractDeepLinkRoute("https://alien.example.com/feed"))
            && "/".equals(AlienImageUriValidator.extractDeepLinkRoute("https://alien.example.com/"))
            && AlienImageUriValidator.extractDeepLinkRoute("https://alien.example.com") == null
            && AlienImageUriValidator.parseDeepLinkUrl("https://alien.example.com") == null, "deep link urls");
    }

    private static void testImageLruCache() {
        check(AlienImageLruCache.targetLongSide(0, 100, 16) == 0 && AlienImageLruCache.targetLongSide(100, 0, 16) == 0
            && AlienImageLruCache.targetLongSide(1600, 800, 32) == 200
            && AlienImageLruCache.targetLongSide(32000, 1600, 48) == 1024
            && AlienImageLruCache.targetLongSideForSource(1600, 1600, 48, 80, 60) == 80, "targetLongSide");
        AlienImageLruCache.DrawRect c = AlienImageLruCache.computeDrawRect(1600, 1600, 400, 200, 0);
        AlienImageLruCache.DrawRect cv = AlienImageLruCache.computeDrawRect(1600, 1600, 400, 200, 1);
        AlienImageLruCache.DrawRect st = AlienImageLruCache.computeDrawRect(1600, 800, 100, 100, 2);
        AlienImageLruCache.DrawRect big = AlienImageLruCache.computeDrawRect(1000000, 1000000, 4096, 1, AlienImageLruCache.IMAGE_FIT_COVER);
        check(c.dwQ4 == 1600 && c.dhQ4 == 800 && c.dxQ4 == 0 && c.dyQ4 == 400
            && cv.dwQ4 == 3200 && cv.dhQ4 == 1600 && cv.dxQ4 == -800 && cv.dyQ4 == 0
            && st.dwQ4 == 1600 && st.dhQ4 == 800 && st.dxQ4 == 0 && st.dyQ4 == 0
            && AlienImageLruCache.computeDrawRect(0, 100, 100, 100, 0).isEmpty()
            && !big.isEmpty() && big.dwQ4 == 4096000000L && big.dhQ4 == 1000000L && big.dxQ4 == -2047500000L && big.dyQ4 == 0L, "draw rects");
        check(AlienImageLruCache.isAcceptableSourceSize(4096, 4096) && !AlienImageLruCache.isAcceptableSourceSize(4097, 100)
            && !AlienImageLruCache.isAcceptableSourceSize(0, 100), "source size");

        AlienImageLruCache cache = new AlienImageLruCache();
        AlienImageLruCache.Key k1 = new AlienImageLruCache.Key("bundle://a", 128, 1);
        AlienImageLruCache.Key k2 = new AlienImageLruCache.Key("bundle://b", 128, 1);
        AlienImageLruCache.Key k3 = new AlienImageLruCache.Key("bundle://c", 128, 1);
        check(cache.reserveInFlight(k1, 1 << 20, 4 << 20) && !cache.reserveInFlight(k1, 1 << 20, 0)
            && cache.reserveInFlight(k2, 1 << 20, 4 << 20) && !cache.reserveInFlight(k3, 1 << 20, 0), "2-worker cap");
        check(cache.cancelInFlight(k2) && cache.snapshot().activeJobs == 2 && cache.snapshot().decodedBytesUsed == 2L << 20
            && cache.uncancelInFlight(k2, 999L) && cache.snapshot().activeJobs == 2 && cache.snapshot().totalReservations == 2
            && cache.cancelInFlight(k2) && !cache.releaseInFlight(k2, true, "ignored")
            && cache.getCached(k2) == null && cache.snapshot().activeJobs == 1 && !cache.uncancelInFlight(k2, 1000L), "cancel/uncancel");
        check(cache.reserveInFlight(k2, 1 << 20, 512) && cache.cancelInFlight(k2) && cache.uncancelInFlight(k2, 1001L)
            && cache.releaseInFlight(k2, true, "bmpB") && "bmpB".equals(cache.getCached(k2).payload)
            && cache.releaseCacheEntry(k2) && cache.releaseInFlight(k1, true, "bmpA") && cache.pin(k1), "uncancel commit + pin k1");

        for (int i = 0; i < 63; i++) {
            AlienImageLruCache.Key ki = new AlienImageLruCache.Key("bundle://img_" + i, 32, 1);
            check(cache.reserveInFlight(ki, 4096, 100) && cache.releaseInFlight(ki, true, "p" + i), "fill " + i);
        }
        AlienImageLruCache.Key k65 = new AlienImageLruCache.Key("bundle://img_65", 32, 1);
        check(cache.snapshot().cachedEntries == 64 && cache.reserveInFlight(k65, 4096, 100)
            && cache.releaseInFlight(k65, true, "p65") && cache.snapshot().cachedEntries == 64 && cache.getCached(k1) != null, "64-entry evict");

        AlienImageLruCache full = new AlienImageLruCache();
        AlienImageLruCache.Key fk0 = null;
        for (int i = 0; i < 64; i++) {
            AlienImageLruCache.Key fk = new AlienImageLruCache.Key("bundle://full_" + i, 32, 1);
            if (i == 0) fk0 = fk;
            check(full.reserveInFlight(fk, 1024, 0) && full.releaseInFlight(fk, true, "p" + i) && full.pin(fk), "full " + i);
        }
        check(!full.reserveInFlight(fk0, 1024, 0) && full.tearDown() == 64
            && full.snapshot().totalReservations == full.snapshot().totalReleases, "64 pinned cap");
        for (int i = 0; i < 70; i++) check(cache.enqueueWaiting(new AlienImageLruCache.Key("bundle://wait_" + i, 32, 1)) == (i < 64), "wait cap");
        cache.unpin(k1);
        check(cache.reserveInFlight(k3, 8192, 50) && cache.tearDown() == 64, "teardown 64");
        AlienImageLruCache.Snapshot s = cache.snapshot();
        check(s.tornDown && s.decodedBytesUsed == 0L && s.encodedBytesReserved == 0L && s.activeJobs == 0 && s.queuedWaiting == 0
            && s.totalReservations == s.totalReleases && !cache.reserveInFlight(k2, 4096, 0) && !cache.enqueueWaiting(k2), "post-teardown");
    }

    private static void testGestures() {
        AlienGestureClassifier.Binding lp = new AlienGestureClassifier.Binding(10, 100, 1, 1, true, true);
        AlienGestureClassifier.Binding sw = new AlienGestureClassifier.Binding(10, 101, 1, 1, true, true);
        AlienGestureClassifier.Binding rf = new AlienGestureClassifier.Binding(20, 102, 1, 1, true, true);
        AlienGestureClassifier.NativeScrollAxis NO = AlienGestureClassifier.NativeScrollAxis.NONE, V = AlienGestureClassifier.NativeScrollAxis.VERTICAL;

        check(gClassify(128, 128, 1000, 1499, true, lp, sw, rf, NO, 0).kind == AlienGestureClassifier.Kind.NONE, "lp 499ms");
        check(gClassify(128, -128, 1000, 1500, false, lp, sw, rf, NO, 0).kind == AlienGestureClassifier.Kind.LONG_PRESS, "lp 500ms");
        check(gClassify(129, 0, 1000, 1500, true, lp, sw, rf, NO, 0).kind == AlienGestureClassifier.Kind.NONE, "lp 129q4");
        check(gClassify(767, 0, 100, 200, true, null, sw, null, NO, 0).kind == AlienGestureClassifier.Kind.NONE, "sw 767");
        AlienGestureClassifier.Result rR = gClassify(768, 384, 100, 600, true, null, sw, null, V, 0);
        check(rR.kind == AlienGestureClassifier.Kind.SWIPE && rR.direction == 2 && rR.elapsedMs == 500, "sw right");
        check(gClassify(768, 385, 100, 200, true, null, sw, null, NO, 0).kind == AlienGestureClassifier.Kind.NONE, "sw dom");
        check(gClassify(0, 800, 100, 200, true, null, sw, null, V, 0).kind == AlienGestureClassifier.Kind.NONE, "sw vert blocked");
        check(gClassify(800, 0, 100, 601, true, null, sw, null, NO, 0).kind == AlienGestureClassifier.Kind.NONE, "sw 501ms");
        check(gClassify(0, 1023, 100, 250, true, null, null, rf, NO, 0).kind == AlienGestureClassifier.Kind.NONE, "rf 1023");
        AlienGestureClassifier.Result rRef = gClassify(512, 1024, 100, 250, true, null, sw, rf, NO, 0);
        check(rRef.kind == AlienGestureClassifier.Kind.REFRESH && rRef.arg0 == 1024, "rf wins");
        check(gClassify(0, 1200, 100, 250, true, null, null, rf, NO, 16).kind == AlienGestureClassifier.Kind.NONE, "rf off>0");
        AlienGestureClassifier.Result rVR = gClassify(0, 1200, 100, 250, true, null, sw, rf, V, 0);
        check(rVR.kind == AlienGestureClassifier.Kind.REFRESH && rVR.arg0 == 1200, "rf vert off=0");
        check(gClassify(0, 1200, 100, 250, true, null, sw, rf, V, 16).kind == AlienGestureClassifier.Kind.NONE, "rf vert off>0");

        check(AlienGestureClassifier.accessibilityRefresh(rf).arg0 == 1024 && AlienGestureClassifier.isSwipeRecordValid(-768, 0, 1, 1)
            && !AlienGestureClassifier.isSwipeRecordValid(-768, 0, 2, 1) && AlienGestureClassifier.isRefreshRecordValid(1024)
            && !AlienGestureClassifier.isRefreshRecordValid(1023) && AlienGestureClassifier.dominantDirection(Long.MIN_VALUE, 0L) == 1
            && AlienGestureClassifier.dominantDirection(0L, Long.MIN_VALUE) == 3, "gesture helpers");
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, Long.MAX_VALUE, 0, 1000, false, false),
            new AlienGestureClassifier.Sample(0, Long.MIN_VALUE, 0, 1600, true, false)
        }, lp, sw, rf, NO, 0, false).kind == AlienGestureClassifier.Kind.NONE, "coord wraparound");
        check(gClassify(1000, 0, Long.MIN_VALUE, 100L, true, lp, sw, rf, NO, 0).kind == AlienGestureClassifier.Kind.NONE, "ts overflow");
        check(AlienGestureClassifier.classify(new AlienGestureClassifier.Sample[]{
            new AlienGestureClassifier.Sample(0, 0, 0, 100, false, false),
            new AlienGestureClassifier.Sample(0, 10, 0, 200, true, false),
            new AlienGestureClassifier.Sample(0, 1000, 0, 300, true, false)
        }, lp, sw, rf, NO, 0, false).kind == AlienGestureClassifier.Kind.NONE, "mid release");
    }

    private static void testInsetsTracker() {
        Runnable[] badCalls = {
            () -> AlienInsetsTracker.pointsToQ4Nonneg(Double.NaN), () -> AlienInsetsTracker.pointsToQ4Nonneg(Double.POSITIVE_INFINITY),
            () -> AlienInsetsTracker.pointsToQ4Nonneg(-1.0), () -> AlienInsetsTracker.pointsToQ4Nonneg(40_000_000.0),
            () -> AlienInsetsTracker.pointsToQ4Signed(Double.NaN), () -> AlienInsetsTracker.pointsToQ4Signed(Double.NEGATIVE_INFINITY),
            () -> AlienInsetsTracker.pxToQ4Android(500_000_000L, 16), () -> AlienInsetsTracker.pxToQ4Android(100L, 15),
            () -> AlienInsetsTracker.q4ToPxAndroid((long) AmProtocol.AM_Q4_COORD_MAX + 1L, 16),
            () -> AlienInsetsTracker.computeScaleQ4FromPxPerDp(Double.NaN), () -> AlienInsetsTracker.computeScaleQ4FromPxPerDp(0.0),
            () -> AlienInsetsTracker.maxMergeEdgePx(-1, 10),
            () -> AlienInsetsTracker.dockedImeBottomPxFromRect(-1, 900, 1080, 1280, 1080, 1280),
            () -> AlienInsetsTracker.dockedImeBottomPxFromInsets(-1, 0, 0, 380, 1080, 1280),
            () -> AlienInsetsTracker.dockedImeBottomPxFromInsets(0, 0, 0, 1281, 1080, 1280)
        };
        for (int i = 0; i < badCalls.length; i++) expectIAE(badCalls[i], "insets IAE #" + i);

        check(AlienInsetsTracker.pointsToQ4Nonneg(10.5) == 168 && AlienInsetsTracker.pointsToQ4Signed(-10.5) == -168
            && AlienInsetsTracker.pxToQ4Android(100, 32) == 800 && AlienInsetsTracker.q4ToPxAndroid(800, 32) == 100
            && AlienInsetsTracker.computeScaleQ4FromPxPerDp(2.75) == 44 && AlienInsetsTracker.maxMergeEdgePx(48, 84) == 84
            && AlienInsetsTracker.dockedImeBottomPxFromRect(0, 900, 1080, 1280, 1080, 1280) == 380
            && AlienInsetsTracker.dockedImeBottomPxFromRect(40, 900, 1040, 1280, 1080, 1280) == 0
            && AlienInsetsTracker.dockedImeBottomPxFromRect(0, 800, 1080, 1180, 1080, 1280) == 0
            && AlienInsetsTracker.dockedImeBottomPxFromInsets(0, 0, 0, 380, 1080, 1280) == 380
            && AlienInsetsTracker.dockedImeBottomPxFromInsets(20, 0, 0, 380, 1080, 1280) == 0, "insets math");

        AlienInsetsTracker.RootRect rr = AlienInsetsTracker.computeOfferedRoot(new AlienInsetsTracker.Env(32, 6000, 12000, 400, 300, 100, 200, 3000, 1));
        AlienInsetsTracker.RootRect neg = AlienInsetsTracker.computeOfferedRoot(new AlienInsetsTracker.Env(16, -50, -20, 10, 10, 10, 10, 10, 1));
        check(rr.xQ4 == 100 && rr.yQ4 == 400 && rr.wQ4 == 5700 && rr.hQ4 == 8600
            && neg.xQ4 == 0 && neg.yQ4 == 0 && neg.wQ4 == 0 && neg.hQ4 == 0, "offered root");

        AlienInsetsTracker tr = new AlienInsetsTracker();
        check(tr.validateStaged(new AlienInsetsTracker.Env(16, 1000, 2000, 0, 0, 0, 0, 0, 0)) == AmProtocol.AM_ERR_INVALID
            && tr.validateStaged(new AlienInsetsTracker.Env(16, 1000, 2000, 0, 0, 0, 0, 0, AmProtocol.AM_ROLLOVER_LIMIT)) == AmProtocol.AM_ERR_INVALID
            && tr.validateStaged(new AlienInsetsTracker.Env(16, -1, 2000, 0, 0, 0, 0, 0, 1)) == AmProtocol.AM_ERR_INVALID, "null committed checks");
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 0);
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        AlienInsetsTracker.Env c1 = tr.commitTuple();
        check(c1.measureEnvGen == 1L && c1.keyboardBottomQ4 == 2400, "burst coalesce");
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tr.commitTuple().measureEnvGen == 1L
            && tr.validateStaged(new AlienInsetsTracker.Env(32, 6000, 12000, 100, 100, 0, 0, 0, 1)) == AmProtocol.AM_ERR_MEASURE_ENV
            && tr.validateStaged(new AlienInsetsTracker.Env(32, 6000, 12000, 100, 100, 0, 0, 0, AmProtocol.AM_ROLLOVER_LIMIT)) == AmProtocol.AM_ERR_INVALID, "gen checks");
        tr.markEnvGenFaulted(1L, 1L);
        check(tr.isEnvGenFaulted(1L, 1L) && !tr.isEnvGenFaulted(1L, 2L) && !tr.isEnvGenFaulted(2L, 1L), "faulted pair");
        long fg = tr.bumpGenerationForFontChange();
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tr.getPending().measureEnvGen == fg && fg > c1.measureEnvGen && tr.commitTuple().measureEnvGen == fg, "font bump");
        tr.syncMinimumGen(fg + 5L);
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tr.getPending().measureEnvGen == fg + 5L && tr.commitTuple().measureEnvGen == fg + 5L, "syncMinimumGen");
    }

    private static void testDeepLinkQueue() {
        AlienDeepLinkQueue q = new AlienDeepLinkQueue(1L, null);
        for (int i = 0; i < 20; i++) check((i < 16) ? (q.enqueue("/item_" + i) == i + 1L) : (q.enqueue("/item_" + i) == 0L), "fifo " + i);
        check(q.size() == 16 && q.overflowDropCount() == 4L && q.peekDrainable() == null, "pre-mount");
        expectIAE(() -> q.markFirstMountCommitted(0L), "ce 0"); expectIAE(() -> q.markFirstMountCommitted(-1L), "ce -1");
        q.markFirstMountCommitted(1L);
        AlienDeepLinkQueue.Entry h = q.peekDrainable();
        check(h != null && "/item_0".equals(h.route) && h.codeEpoch == 1L && !q.retireHead(999L) && q.retireHead(h.ingressId) && q.size() == 15, "retire head");
        AlienDeepLinkQueue.Entry tr = q.peekDrainable();
        check(tr != null && "/item_1".equals(tr.route) && !q.dropFaultedHead(999L) && q.dropFaultedHead(tr.ingressId) && q.size() == 14
            && "/item_2".equals(q.peekDrainable().route), "drop faulted head");
        q.onCodeEpochAdvanced(2L);
        check(q.size() == 0 && q.staleEpochDropCount() == 14L, "stale epoch drop");
        expectIAE(() -> q.onCodeEpochAdvanced(1L), "ce regress"); expectIAE(() -> q.onCodeEpochAdvanced(0L), "ce zero");
        Set<String> hosts = Collections.singleton("alien.example.com"), routes = new HashSet<String>(Arrays.asList("/", "/feed"));
        check(q.enqueueVerifiedUrl("https://alien.example.com/feed", hosts, routes) != 0L
            && q.enqueueVerifiedUrl("https://alien.example.com", hosts, routes) == 0L
            && q.enqueueVerifiedUrl("https://evil.example.com/feed", hosts, routes) == 0L
            && q.enqueueVerifiedUrl("https://alien.example.com/secret", hosts, routes) == 0L, "allowlist");
        check(q.tearDown() == 1 && q.isTornDown() && q.tearDown() == 0
            && q.enqueue("/feed") == 0L && q.size() == 0 && q.postTeardownIgnoredCount() == 1L
            && q.peekDrainable() == null && !q.retireHead(1L), "teardown");
    }

    private static void testAccessibilityAndNav() {
        check(AlienAccessibility.parseRole("") == AlienAccessibility.Role.NATURAL
            && AlienAccessibility.parseRole("progress") == AlienAccessibility.Role.PROGRESS
            && AlienAccessibility.parseRole("progressbar") == AlienAccessibility.Role.PROGRESS
            && AlienAccessibility.parseRole("Button") == null
            && AlienAccessibility.isValidTraitMask(0x07) && !AlienAccessibility.isValidTraitMask(0x08), "roles/traits");
        for (int k = 0; k < AmProtocol.VIEW_KIND_COUNT; k++) check(!AlienAccessibility.isRoleAllowedForKind(k, null), "null role " + k);
        check(!AlienAccessibility.isRoleAllowedForKind(AmProtocol.VIEW_TEXT_FIELD, AlienAccessibility.Role.BUTTON)
            && !AlienAccessibility.isRoleAllowedForKind(AmProtocol.VIEW_TOGGLE, AlienAccessibility.Role.BUTTON)
            && AlienAccessibility.isRoleAllowedForKind(AmProtocol.VIEW_BOX, AlienAccessibility.Role.BUTTON), "role/kind");
        AlienAccessibility.Semantics hdr = AlienAccessibility.resolve(AmProtocol.VIEW_TEXT, "Title", "header", 0, true);
        AlienAccessibility.Semantics hid = AlienAccessibility.resolve(AmProtocol.VIEW_BUTTON, "Secret", "button", AlienAccessibility.A11Y_TRAIT_HIDDEN | 0x03, true);
        AlienAccessibility.Semantics nat = AlienAccessibility.resolve(AmProtocol.VIEW_BOX, "", "", 0, true);
        check(hdr.heading && "Title".equals(hdr.name) && hid.hidden && hid.name == null && !hid.heading && !hid.selected
            && hid.role == AlienAccessibility.Role.NATURAL, "resolve");
        for (int k : new int[]{ AmProtocol.VIEW_BOX, AmProtocol.VIEW_VSTACK, AmProtocol.VIEW_HSTACK, AmProtocol.VIEW_ZSTACK,
            AmProtocol.VIEW_SCROLL_VIEW, AmProtocol.VIEW_LAZY_LIST, AmProtocol.VIEW_IMAGE, AmProtocol.VIEW_SPACER })
            check(!AlienAccessibility.isAccessibilityStop(k, nat, false, false), "non-stop " + k);
        check(AlienAccessibility.isAccessibilityStop(AmProtocol.VIEW_BOX, nat, true, false)
            && AlienAccessibility.isAccessibilityStop(AmProtocol.VIEW_TEXT, nat, false, false)
            && !AlienAccessibility.isAccessibilityStop(AmProtocol.VIEW_BUTTON, hid, true, false)
            && "android.widget.ProgressBar".equals(AlienAccessibility.androidClassNameFor(AlienAccessibility.Role.PROGRESS))
            && AlienAccessibility.androidClassNameFor(null) == null, "stops/class");

        List<AlienViewBackend.PresentationEntry> empty = Collections.emptyList();
        List<AlienViewBackend.PresentationEntry> nav1 = Collections.singletonList(new AlienViewBackend.PresentationEntry(1, 10, AmProtocol.PRES_NAV, "Detail"));
        List<AlienViewBackend.PresentationEntry> nav1R = Collections.singletonList(new AlienViewBackend.PresentationEntry(1, 10, AmProtocol.PRES_NAV, "Renamed"));
        List<AlienViewBackend.PresentationEntry> sheet1 = Collections.singletonList(new AlienViewBackend.PresentationEntry(1, 10, AmProtocol.PRES_SHEET, "Sheet"));
        AlienNavTransition.TransitionPlan push = AlienNavTransition.classify(empty, nav1, false, false, 1, AmProtocol.NAV_TRANSITION_SLIDE, 0);
        AlienNavTransition.TransitionPlan pop = AlienNavTransition.classify(nav1, empty, false, false, 1, 0, AmProtocol.NAV_TRANSITION_FADE);
        check(push.kind == AlienNavTransition.Kind.PUSH && push.style == AmProtocol.NAV_TRANSITION_SLIDE && push.outgoingRootId == 1 && push.destinationRootId == 10
            && pop.kind == AlienNavTransition.Kind.POP && pop.style == AmProtocol.NAV_TRANSITION_FADE && pop.outgoingRootId == 10 && pop.destinationRootId == 1
            && AlienNavTransition.classify(nav1, nav1R, false, false, 1, 2, 2).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.classify(empty, sheet1, false, false, 1, 2, 0).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.classify(empty, nav1, true, false, 1, 2, 0).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.classify(empty, nav1, false, true, 1, 2, 0).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.canAllocateOverlay(1024, 1024) && !AlienNavTransition.canAllocateOverlay(1025, 1024)
            && AlienNavTransition.isNavPopStillValid(nav1, 1, 10, 0) && !AlienNavTransition.isNavPopStillValid(nav1, 2, 10, 0), "nav transitions");
    }

    private static void testHeadlessImageDrainAndSharing() {
        HeadlessAndroidBackend sb = new HeadlessAndroidBackend(); sb.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        sb.createView(1, AmProtocol.VIEW_BOX); sb.createView(2, AmProtocol.VIEW_IMAGE); sb.createView(3, AmProtocol.VIEW_IMAGE);
        sb.setRoot(1); sb.insertChild(1, 2, 0); sb.insertChild(1, 3, 1);
        sb.setFrame(2, 0, 0, 1024, 1024); sb.setFrame(3, 0, 0, 1024, 1024);
        sb.setPropString(2, AmProtocol.PROP_ASSET_ID, "shared_icon"); sb.setPropString(3, AmProtocol.PROP_ASSET_ID, "shared_icon");
        sb.onCommitPublished(1L, 1L, 1L);
        AlienImageLruCache.Key sk = sb.getNode(2).committedImageKey;
        check(sb.getImageCache().isInFlight(sk), "shared admitted");
        sb.destroyView(3);
        check(sb.getImageCache().isInFlight(sk) && sb.completeHeadlessImageJob(2, sk, sb.getNode(2).imageRequestGen, true), "shared survives");
        sb.clearAll();

        HeadlessAndroidBackend db = new HeadlessAndroidBackend(); db.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        db.createView(1, AmProtocol.VIEW_BOX); db.setRoot(1);
        for (int i = 1; i <= 4; i++) {
            long id = 100 + i; db.createView(id, AmProtocol.VIEW_IMAGE); db.insertChild(1, id, i - 1);
            db.setFrame(id, 0, 0, 1024 * 16, 1024 * 16); db.setPropString(id, AmProtocol.PROP_ASSET_ID, "big_" + i);
        }
        db.onCommitPublished(1L, 1L, 1L);
        for (int p = 0; p < 4; p++) for (int i = 1; i <= 4; i++) {
            HeadlessAndroidBackend.HeadlessNode hn = db.getNode(100 + i);
            if (db.getImageCache().isInFlight(hn.committedImageKey)) check(db.completeHeadlessImageJob(hn.id, hn.committedImageKey, hn.imageRequestGen, true), "big_" + i);
        }
        AlienImageLruCache.Snapshot f4 = db.getImageCache().snapshot();
        check(f4.cachedEntries == 4 && f4.decodedBytesUsed == AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES && f4.activeJobs == 0 && f4.queuedWaiting == 0, "4x1024");
        db.createView(105, AmProtocol.VIEW_IMAGE); db.insertChild(1, 105, 4); db.setFrame(105, 0, 0, 1024 * 16, 1024 * 16);
        db.setPropString(105, AmProtocol.PROP_ASSET_ID, "big_5"); db.onCommitPublished(1L, 1L, 2L);
        AlienImageLruCache.Key k5 = db.getNode(105).committedImageKey;
        check(db.getImageCache().isWaiting(k5) && db.getImageCache().snapshot().activeJobs == 0, "big_5 waits");
        db.destroyView(101);
        check(db.getImageCache().isInFlight(k5) && !db.getImageCache().isWaiting(k5) && db.completeHeadlessImageJob(105, k5, db.getNode(105).imageRequestGen, true), "big_5 drains");

        db.destroyView(102);
        db.createView(106, AmProtocol.VIEW_IMAGE); db.insertChild(1, 106, 0); db.setFrame(106, 0, 0, 512 * 16, 512 * 16);
        db.setPropString(106, AmProtocol.PROP_ASSET_ID, "med_1"); db.onCommitPublished(1L, 1L, 3L);
        check(db.completeHeadlessImageJob(106, db.getNode(106).committedImageKey, db.getNode(106).imageRequestGen, true), "med_1");
        db.createView(107, AmProtocol.VIEW_IMAGE); db.insertChild(1, 107, 1); db.setFrame(107, 0, 0, 1024 * 16, 1024 * 16);
        db.setPropString(107, AmProtocol.PROP_ASSET_ID, "big_6"); db.onCommitPublished(1L, 1L, 4L);
        db.createView(108, AmProtocol.VIEW_IMAGE); db.insertChild(1, 108, 2); db.setFrame(108, 0, 0, 64 * 16, 64 * 16);
        db.setPropString(108, AmProtocol.PROP_ASSET_ID, "small_1"); db.onCommitPublished(1L, 1L, 5L);
        AlienImageLruCache.Key kS = db.getNode(108).committedImageKey;
        check(db.getImageCache().isWaiting(db.getNode(107).committedImageKey) && !db.getImageCache().isInFlight(kS) && db.getImageCache().isWaiting(kS), "FIFO wait");
        db.destroyView(107);
        check(db.getImageCache().isInFlight(kS) && !db.getImageCache().isWaiting(kS), "cancel-head drains");
        AlienImageLruCache dc = db.getImageCache(); db.clearAll();
        check(dc.snapshot().totalReservations == dc.snapshot().totalReleases, "drain clearAll");
    }

    private static void testReconcilerAndHeadlessWave3() {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        backend.setProfile(AmProtocol.PROFILE_WAVE3_V1);
        backend.configureImageHttpsAllowlist(Collections.singleton("cdn.example.com"), new HashSet<String>(Arrays.asList("/a.png", "/b.png")), 16);
        AlienViewReconciler rec = new AlienViewReconciler(AmProtocol.PROFILE_WAVE3_V1);
        byte[] init = new AmbpBuilder().create(1, AmProtocol.VIEW_VSTACK).create(2, AmProtocol.VIEW_IMAGE)
            .create(3, AmProtocol.VIEW_SCROLL_VIEW).create(4, AmProtocol.VIEW_SPACER).create(5, AmProtocol.VIEW_TEXT)
            .setRoot(1).presentStack().insertChild(1, 2, 0).insertChild(1, 3, 1).insertChild(1, 4, 2).insertChild(1, 5, 3)
            .setFrame(1, 0, 0, 1600, 3200).setFrame(2, 0, 0, 1600, 1600).setFrame(3, 0, 1600, 1600, 1600)
            .setPropStr(2, AmProtocol.PROP_ASSET_ID, "hero_1").setPropI32(2, AmProtocol.PROP_IMAGE_FIT, AmProtocol.IMAGE_FIT_COVER)
            .setPropI32(2, AmProtocol.PROP_IMAGE_ASPECT_Q4, 16).bindEvent(3, AmProtocol.EV_REFRESH, 50)
            .setPropI32(3, AmProtocol.PROP_REFRESHING, 1).setPropStr(5, AmProtocol.PROP_A11Y_ROLE, "header")
            .build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1);
        rec.applyValidated(rec.validatePatch(init, 16), backend);
        check(backend.getImageJobsAdmittedCount() == 0L, "0 pre-commit");
        backend.onCommitPublished(1L, 1L, 1L);
        check(backend.getImageJobsAdmittedCount() == 1L, "T1 admits 1");
        long t1Gen = backend.getNode(2).imageRequestGen;

        AlienViewReconciler.ValidatedPatch vpB = rec.validatePatch(new AmbpBuilder()
            .setPropStr(2, AmProtocol.PROP_IMAGE_URI, "https://cdn.example.com/b.png").unsetProp(2, AmProtocol.PROP_ASSET_ID).build(0, 1, 2), 16);
        backend.onCandidateAborted(); check(vpB != null && backend.getImageJobsAdmittedCount() == 1L, "abort 0 jobs");
        rec.applyValidated(vpB, backend); backend.onCommitPublished(1L, 1L, 2L);
        check(backend.getImageJobsAdmittedCount() == 2L && backend.getImageCache().snapshot().activeJobs == 1, "T2 B");
        rec.applyValidated(rec.validatePatch(new AmbpBuilder().unsetProp(2, AmProtocol.PROP_IMAGE_URI).setPropStr(2, AmProtocol.PROP_ASSET_ID, "hero_1").build(0, 1, 3), 16), backend);
        backend.onCommitPublished(1L, 1L, 3L);
        check(backend.getNode(2).imageRequestGen > t1Gen, "T3 A->B->A gen");

        for (int k = 0; k <= 255; k++) {
            byte[] p = new AmbpBuilder().bindEvent(3, k, 99).build(0, 1, 4);
            if ((k >= 2 && k <= 6) || k == 11 || k == 12) rec.validatePatch(p, 16);
            else expectReject(rec, backend, p, "bind k=" + k);
        }
        byte[][] badP = {
            new AmbpBuilder().bindEvent(5, AmProtocol.EV_REFRESH, 99).build(0, 1, 4),
            new AmbpBuilder().bindEvent(4, AmProtocol.EV_LONG_PRESS, 99).build(0, 1, 4),
            new AmbpBuilder().bindEvent(4, AmProtocol.EV_SWIPE, 99).build(0, 1, 4),
            new AmbpBuilder().setPropStr(2, AmProtocol.PROP_IMAGE_URI, "https://cdn.example.com/a.png").build(0, 1, 4),
            new AmbpBuilder().setPropI32(5, AmProtocol.PROP_IMAGE_FIT, 0).build(0, 1, 4),
            new AmbpBuilder().bindEvent(3, AmProtocol.EV_REFRESH, 0).build(0, 1, 4),
            new AmbpBuilder().setPropI32(5, AmProtocol.PROP_NAV_TRANSITION, 1).build(0, 1, 4),
            new AmbpBuilder().setPropStr(5, AmProtocol.PROP_A11Y_ROLE, "bogus").build(0, 1, 4)
        };
        for (int i = 0; i < badP.length; i++) expectReject(rec, backend, badP[i], "wave3 reject #" + i);

        check(!backend.isNodeAccessibilityStop(1) && !backend.isNodeAccessibilityStop(2) && backend.isNodeAccessibilityStop(5), "stops");
        rec.applyValidated(rec.validatePatch(new AmbpBuilder().setPropI32(1, AmProtocol.PROP_A11Y_TRAITS, AmProtocol.A11Y_TRAIT_HIDDEN).build(0, 1, 4), 16), backend);
        check(backend.isHiddenInAccessibilitySubtree(5) && !backend.isNodeAccessibilityStop(5), "hidden subtree");
        expectReject(new AlienViewReconciler(AmProtocol.PROFILE_LEGACY_V1), backend,
            new AmbpBuilder().create(1, AmProtocol.VIEW_IMAGE).setRoot(1).setPropI32(1, AmProtocol.PROP_IMAGE_FIT, 1).build(AmProtocol.AMBP_FLAG_FULL_RESET, 1, 1), "legacy reject");
        AlienImageLruCache bc = backend.getImageCache(); backend.clearAll();
        check(bc.snapshot().tornDown && bc.snapshot().totalReservations == bc.snapshot().totalReleases, "clearAll");
        testHeadlessImageDrainAndSharing();
    }

    private static void testLiveJniWave3() {
        check(AlienJniBridge.nativeCreateWithTierProfile(0, -1, AmProtocol.PROFILE_WAVE3_V1) == 0L
            && AlienJniBridge.nativeCreateWithTierProfile(0, 4, AmProtocol.PROFILE_WAVE3_V1) == 0L
            && AlienJniBridge.nativeCreateWithTierProfile(0, 0, 99) == 0L
            && AlienJniBridge.nativeCreateWithTierProfile(0x20, 0, AmProtocol.PROFILE_WAVE3_V1) == 0L, "bad create args");
        for (int tier : new int[]{ AlienJniBridge.SLAB_TIER_MAX, AlienJniBridge.SLAB_TIER_COMPACT, AlienJniBridge.SLAB_TIER_FEED, AlienJniBridge.SLAB_TIER_WIDGET }) {
            long h = AlienJniBridge.nativeCreateWithTierProfile(AmProtocol.CAP_TIMER | AmProtocol.CAP_NET, tier, AmProtocol.PROFILE_WAVE3_V1);
            check(h != 0L && AlienJniBridge.nativeCommittedProfile(h) == AmProtocol.PROFILE_WAVE3_V1
                && AlienJniBridge.nativeBindEmbeddedAot(h) == AmProtocol.AM_ERR_UNAVAILABLE, "tier " + tier);
            if (!AlienJniBridge.nativeIsReleaseBuild()) {
                long[] meta = new long[AlienJniBridge.META_LEN];
                check(AlienJniBridge.nativeHotReload(h, new byte[4], null, meta, new int[AlienJniBridge.RECEIPTS_BUF_LEN]) == null
                    && meta[AlienJniBridge.META_STATUS] == AmProtocol.AM_ERR_INVALID, "DEV reload reject");
            } else {
                boolean th = false;
                try { AlienJniBridge.nativeHotReload(h, new byte[4], null, new long[AlienJniBridge.META_LEN], new int[16]); }
                catch (UnsatisfiedLinkError e) { th = true; }
                check(th, "RELEASE omits hotReload");
            }
            check(AlienJniBridge.nativeDestroy(h) == AmProtocol.AM_OK, "destroy");
        }
        try (AlienTouchHost ih = new AlienTouchHost(0x1F, new HeadlessAndroidBackend(), AlienJniBridge.SLAB_TIER_FEED, AmProtocol.PROFILE_WAVE3_V1)) {
            check(ih.invalidateMeasureEnv() == AmProtocol.AM_OK, "pre-layout inv");
            ih.getInsetsTracker().setPendingFromAbsolutes(32, 6400, 12800, 400, 200, 0, 0, 0);
            check(ih.getInsetsTracker().getPending().measureEnvGen >= ih.getMeasureEnvGen(), "insets gen synced");
        }
        byte[] eb = AmProtocol.encodeViewportAndInsets(1L, 2L, AmProtocol.AM_EV_FLAG_REQUEST_RESET, 1234L, 32, 6000, 12000, 400, 300, 100, 200, 2400, 7L);
        check(eb.length == 108 && AmProtocol.rdU32(eb, 16) == 2L && AmProtocol.rdU8(eb, 20) == AmProtocol.EV_VIEWPORT
            && AmProtocol.rdU32(eb, 60) == 7L && AmProtocol.rdU8(eb, 64) == AmProtocol.EV_INSETS
            && AmProtocol.rdI32(eb, 88) == 100 && AmProtocol.rdI32(eb, 92) == 200 && AmProtocol.rdI32(eb, 96) == 2400
            && AmProtocol.rdU32(eb, 104) == 7L && AmProtocol.rdU32(eb, 32) == AmProtocol.rdU32(eb, 76), "paired AMEV 108B");
    }

    public static void main(String[] args) {
        AlienJniBridge.loadLibrary();
        testUriValidator();
        testImageLruCache();
        testGestures();
        testInsetsTracker();
        testDeepLinkQueue();
        testAccessibilityAndNav();
        testReconcilerAndHeadlessWave3();
        testLiveJniWave3();
        System.out.println("[PASS] AndroidWave3Test: URI/cache/gestures/insets/deep-link/a11y/nav/reconciler/JNI ("
            + (AlienJniBridge.nativeIsReleaseBuild() ? "RELEASE" : "DEV") + ")");
    }
}
