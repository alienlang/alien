package com.alien.touch;

import static com.alien.touch.AlienGestureClassifier.*;
import static com.alien.touch.AlienImageLruCache.*;
import static com.alien.touch.AlienImageUriValidator.*;
import static com.alien.touch.AlienInsetsTracker.*;
import static com.alien.touch.AlienJniBridge.*;
import static com.alien.touch.AmProtocol.*;
import static com.alien.touch.AndroidPulseFeedSmoke.*;

import com.alien.touch.AlienViewBackend.PresentationEntry;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** Headless JVM -Xcheck:jni test suite for Wave 3 Android host semantics. */
public final class AndroidWave3Test {
    private static void iae(Runnable r, String label) { expectThrows(IllegalArgumentException.class, r, label); }

    private static Result gClassify(long x1, long y1, long t0, long t1, boolean rel,
            Binding lp, Binding sw, Binding rf, NativeScrollAxis ax, long off) {
        return classify(new Sample[]{new Sample(0, 0, 0, t0, false, false), new Sample(0, x1, y1, t1, rel, false)},
            lp, sw, rf, ax, off, false);
    }

    private static void mountImg(HeadlessAndroidBackend db, long id, int idx, int side, String asset, long seq) {
        db.createView(id, VIEW_IMAGE); db.insertChild(1, id, idx);
        db.setFrame(id, 0, 0, side * 16, side * 16); db.setPropString(id, PROP_ASSET_ID, asset);
        db.onCommitPublished(1L, 1L, seq);
    }

    private static void testUriValidator() {
        check(isValidAssetId("a") && isValidAssetId("hero_banner_01") && isValidAssetId(repeatChar('a', 64)), "valid assets");
        for (String bad : new String[]{"", repeatChar('a', 65), "Hero", "a-b", "a.png"}) check(!isValidAssetId(bad), "bad asset: " + bad);
        check("avatar_1".equals(parseBundleUri("bundle://avatar_1"))
            && "bundle://avatar_1".equals(canonicalImageCacheKey("bundle://avatar_1"))
            && "bundle://avatar_1".equals(canonicalBundleAssetKey("avatar_1"))
            && parseBundleUri("bundle://Bad") == null, "bundle uris");

        String[] okImg = parseHttpsImage("https://cdn.example.com/images/avatar.png");
        check(okImg != null && "cdn.example.com".equals(okImg[0]) && "/images/avatar.png".equals(okImg[1])
            && parseHttpsImage("https://cdn.example.com/") != null && canonicalImageCacheKey("https://cdn.example.com") == null, "https imgs");
        for (String bad : new String[]{
            "https://cdn.example.com", "http://cdn.example.com/a.png", "https://CDN.example.com/a.png",
            "https://localhost/a.png", "https://127.0.0.1/a.png", "https://cdn.example.com:443/a.png",
            "https://user@cdn.example.com/a.png", "https://cdn.example.com/images/../a.png",
            "https://cdn.example.com/images/./a.png", "https://cdn.example.com/a.png?x=1",
            "https://cdn.example.com/a.png#top", "https://cdn.example.com/%2e%2e/a.png", "https://cdn.example.com/images/"
        }) check(parseHttpsImage(bad) == null, "reject https: " + bad);

        check(isValidDeepLinkRoute("/") && isValidDeepLinkRoute("/feed/item_42-ok"), "valid routes");
        for (String bad : new String[]{"/feed/item.png", "/feed/", "/feed//1"}) check(!isValidDeepLinkRoute(bad), "bad route: " + bad);
        check("/feed".equals(extractDeepLinkRoute("https://alien.example.com/feed"))
            && "/".equals(extractDeepLinkRoute("https://alien.example.com/"))
            && extractDeepLinkRoute("https://alien.example.com") == null
            && parseDeepLinkUrl("https://alien.example.com") == null, "deep link urls");
    }

    private static void testImageLruCache() {
        check(targetLongSide(0, 100, 16) == 0 && targetLongSide(100, 0, 16) == 0 && targetLongSide(1600, 800, 32) == 200
            && targetLongSide(32000, 1600, 48) == 1024 && targetLongSideForSource(1600, 1600, 48, 80, 60) == 80, "targetLongSide");
        DrawRect c = computeDrawRect(1600, 1600, 400, 200, 0), cv = computeDrawRect(1600, 1600, 400, 200, 1);
        DrawRect st = computeDrawRect(1600, 800, 100, 100, 2), big = computeDrawRect(1000000, 1000000, 4096, 1, AlienImageLruCache.IMAGE_FIT_COVER);
        check(c.dwQ4 == 1600 && c.dhQ4 == 800 && c.dxQ4 == 0 && c.dyQ4 == 400 && cv.dwQ4 == 3200 && cv.dhQ4 == 1600 && cv.dxQ4 == -800 && cv.dyQ4 == 0
            && st.dwQ4 == 1600 && st.dhQ4 == 800 && st.dxQ4 == 0 && st.dyQ4 == 0 && computeDrawRect(0, 100, 100, 100, 0).isEmpty()
            && !big.isEmpty() && big.dwQ4 == 4096000000L && big.dhQ4 == 1000000L && big.dxQ4 == -2047500000L && big.dyQ4 == 0L
            && isAcceptableSourceSize(4096, 4096) && !isAcceptableSourceSize(4097, 100) && !isAcceptableSourceSize(0, 100), "rects/size");

        AlienImageLruCache cache = new AlienImageLruCache();
        Key k1 = new Key("bundle://a", 128, 1), k2 = new Key("bundle://b", 128, 1), k3 = new Key("bundle://c", 128, 1);
        check(cache.reserveInFlight(k1, 1 << 20, 4 << 20) && !cache.reserveInFlight(k1, 1 << 20, 0)
            && cache.reserveInFlight(k2, 1 << 20, 4 << 20) && !cache.reserveInFlight(k3, 1 << 20, 0), "2-worker cap");
        check(cache.cancelInFlight(k2) && cache.snapshot().activeJobs == 2 && cache.snapshot().decodedBytesUsed == 2L << 20
            && cache.uncancelInFlight(k2, 999L) && cache.snapshot().activeJobs == 2 && cache.snapshot().totalReservations == 2
            && cache.cancelInFlight(k2) && !cache.releaseInFlight(k2, true, "ignored")
            && cache.getCached(k2) == null && cache.snapshot().activeJobs == 1 && !cache.uncancelInFlight(k2, 1000L), "cancel/uncancel");
        check(cache.reserveInFlight(k2, 1 << 20, 512) && cache.cancelInFlight(k2) && cache.uncancelInFlight(k2, 1001L)
            && cache.releaseInFlight(k2, true, "bmpB") && "bmpB".equals(cache.getCached(k2).payload)
            && cache.releaseCacheEntry(k2) && cache.releaseInFlight(k1, true, "bmpA") && cache.pin(k1), "uncancel commit");

        for (int i = 0; i < 63; i++) {
            Key ki = new Key("bundle://img_" + i, 32, 1);
            check(cache.reserveInFlight(ki, 4096, 100) && cache.releaseInFlight(ki, true, "p" + i), "fill " + i);
        }
        Key k65 = new Key("bundle://img_65", 32, 1);
        check(cache.snapshot().cachedEntries == 64 && cache.reserveInFlight(k65, 4096, 100)
            && cache.releaseInFlight(k65, true, "p65") && cache.snapshot().cachedEntries == 64 && cache.getCached(k1) != null, "64 evict");

        AlienImageLruCache full = new AlienImageLruCache(); Key fk0 = null;
        for (int i = 0; i < 64; i++) {
            Key fk = new Key("bundle://full_" + i, 32, 1); if (i == 0) fk0 = fk;
            check(full.reserveInFlight(fk, 1024, 0) && full.releaseInFlight(fk, true, "p" + i) && full.pin(fk), "full " + i);
        }
        check(!full.reserveInFlight(fk0, 1024, 0) && full.tearDown() == 64
            && full.snapshot().totalReservations == full.snapshot().totalReleases, "64 pinned cap");
        for (int i = 0; i < 70; i++) check(cache.enqueueWaiting(new Key("bundle://wait_" + i, 32, 1)) == (i < 64), "wait cap");
        cache.unpin(k1);
        check(cache.reserveInFlight(k3, 8192, 50) && cache.tearDown() == 64, "teardown 64");
        Snapshot s = cache.snapshot();
        check(s.tornDown && s.decodedBytesUsed == 0L && s.encodedBytesReserved == 0L && s.activeJobs == 0 && s.queuedWaiting == 0
            && s.totalReservations == s.totalReleases && !cache.reserveInFlight(k2, 4096, 0) && !cache.enqueueWaiting(k2), "post-teardown");
    }

    private static void testGestures() {
        Binding lp = new Binding(10, 100, 1, 1, true, true), sw = new Binding(10, 101, 1, 1, true, true), rf = new Binding(20, 102, 1, 1, true, true);
        NativeScrollAxis NO = NativeScrollAxis.NONE, V = NativeScrollAxis.VERTICAL;
        Result rR = gClassify(768, 384, 100, 600, true, null, sw, null, V, 0);
        Result rRef = gClassify(512, 1024, 100, 250, true, null, sw, rf, NO, 0);
        Result rVR = gClassify(0, 1200, 100, 250, true, null, sw, rf, V, 0);
        check(gClassify(128, 128, 1000, 1499, true, lp, sw, rf, NO, 0).kind == Kind.NONE
            && gClassify(128, -128, 1000, 1500, false, lp, sw, rf, NO, 0).kind == Kind.LONG_PRESS
            && gClassify(129, 0, 1000, 1500, true, lp, sw, rf, NO, 0).kind == Kind.NONE
            && gClassify(767, 0, 100, 200, true, null, sw, null, NO, 0).kind == Kind.NONE
            && rR.kind == Kind.SWIPE && rR.direction == 2 && rR.elapsedMs == 500
            && gClassify(768, 385, 100, 200, true, null, sw, null, NO, 0).kind == Kind.NONE
            && gClassify(0, 800, 100, 200, true, null, sw, null, V, 0).kind == Kind.NONE
            && gClassify(800, 0, 100, 601, true, null, sw, null, NO, 0).kind == Kind.NONE
            && gClassify(0, 1023, 100, 250, true, null, null, rf, NO, 0).kind == Kind.NONE
            && rRef.kind == Kind.REFRESH && rRef.arg0 == 1024
            && gClassify(0, 1200, 100, 250, true, null, null, rf, NO, 16).kind == Kind.NONE
            && rVR.kind == Kind.REFRESH && rVR.arg0 == 1200
            && gClassify(0, 1200, 100, 250, true, null, sw, rf, V, 16).kind == Kind.NONE, "gesture classify");

        check(accessibilityRefresh(rf).arg0 == 1024 && isSwipeRecordValid(-768, 0, 1, 1) && !isSwipeRecordValid(-768, 0, 2, 1)
            && isRefreshRecordValid(1024) && !isRefreshRecordValid(1023)
            && dominantDirection(Long.MIN_VALUE, 0L) == 1 && dominantDirection(0L, Long.MIN_VALUE) == 3, "gesture helpers");
        check(classify(new Sample[]{new Sample(0, Long.MAX_VALUE, 0, 1000, false, false), new Sample(0, Long.MIN_VALUE, 0, 1600, true, false)},
                lp, sw, rf, NO, 0, false).kind == Kind.NONE
            && gClassify(1000, 0, Long.MIN_VALUE, 100L, true, lp, sw, rf, NO, 0).kind == Kind.NONE
            && classify(new Sample[]{new Sample(0, 0, 0, 100, false, false), new Sample(0, 10, 0, 200, true, false),
                new Sample(0, 1000, 0, 300, true, false)}, lp, sw, rf, NO, 0, false).kind == Kind.NONE, "edge gestures");
    }

    private static void testInsetsTracker() {
        Runnable[] badCalls = {
            () -> pointsToQ4Nonneg(Double.NaN), () -> pointsToQ4Nonneg(Double.POSITIVE_INFINITY),
            () -> pointsToQ4Nonneg(-1.0), () -> pointsToQ4Nonneg(40_000_000.0),
            () -> pointsToQ4Signed(Double.NaN), () -> pointsToQ4Signed(Double.NEGATIVE_INFINITY),
            () -> pxToQ4Android(500_000_000L, 16), () -> pxToQ4Android(100L, 15),
            () -> q4ToPxAndroid((long) AM_Q4_COORD_MAX + 1L, 16),
            () -> computeScaleQ4FromPxPerDp(Double.NaN), () -> computeScaleQ4FromPxPerDp(0.0),
            () -> maxMergeEdgePx(-1, 10), () -> dockedImeBottomPxFromRect(-1, 900, 1080, 1280, 1080, 1280),
            () -> dockedImeBottomPxFromInsets(-1, 0, 0, 380, 1080, 1280), () -> dockedImeBottomPxFromInsets(0, 0, 0, 1281, 1080, 1280)
        };
        for (int i = 0; i < badCalls.length; i++) iae(badCalls[i], "insets IAE #" + i);

        check(pointsToQ4Nonneg(10.5) == 168 && pointsToQ4Signed(-10.5) == -168 && pxToQ4Android(100, 32) == 800
            && q4ToPxAndroid(800, 32) == 100 && computeScaleQ4FromPxPerDp(2.75) == 44 && maxMergeEdgePx(48, 84) == 84
            && dockedImeBottomPxFromRect(0, 900, 1080, 1280, 1080, 1280) == 380
            && dockedImeBottomPxFromRect(40, 900, 1040, 1280, 1080, 1280) == 0
            && dockedImeBottomPxFromRect(0, 800, 1080, 1180, 1080, 1280) == 0
            && dockedImeBottomPxFromInsets(0, 0, 0, 380, 1080, 1280) == 380
            && dockedImeBottomPxFromInsets(20, 0, 0, 380, 1080, 1280) == 0, "insets math");

        RootRect rr = computeOfferedRoot(new Env(32, 6000, 12000, 400, 300, 100, 200, 3000, 1));
        RootRect neg = computeOfferedRoot(new Env(16, -50, -20, 10, 10, 10, 10, 10, 1));
        check(rr.xQ4 == 100 && rr.yQ4 == 400 && rr.wQ4 == 5700 && rr.hQ4 == 8600
            && neg.xQ4 == 0 && neg.yQ4 == 0 && neg.wQ4 == 0 && neg.hQ4 == 0, "offered root");

        AlienInsetsTracker tr = new AlienInsetsTracker();
        check(tr.validateStaged(new Env(16, 1000, 2000, 0, 0, 0, 0, 0, 0)) == AM_ERR_INVALID
            && tr.validateStaged(new Env(16, 1000, 2000, 0, 0, 0, 0, 0, AM_ROLLOVER_LIMIT)) == AM_ERR_INVALID
            && tr.validateStaged(new Env(16, -1, 2000, 0, 0, 0, 0, 0, 1)) == AM_ERR_INVALID, "null committed");
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 0);
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        Env c1 = tr.commitTuple();
        check(c1.measureEnvGen == 1L && c1.keyboardBottomQ4 == 2400, "burst coalesce");
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tr.commitTuple().measureEnvGen == 1L
            && tr.validateStaged(new Env(32, 6000, 12000, 100, 100, 0, 0, 0, 1)) == AM_ERR_MEASURE_ENV
            && tr.validateStaged(new Env(32, 6000, 12000, 100, 100, 0, 0, 0, AM_ROLLOVER_LIMIT)) == AM_ERR_INVALID, "gen checks");
        tr.markEnvGenFaulted(1L, 1L);
        check(tr.isEnvGenFaulted(1L, 1L) && !tr.isEnvGenFaulted(1L, 2L) && !tr.isEnvGenFaulted(2L, 1L), "faulted pair");
        long fg = tr.bumpGenerationForFontChange();
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tr.getPending().measureEnvGen == fg && fg > c1.measureEnvGen && tr.commitTuple().measureEnvGen == fg, "font bump");
        tr.syncMinimumGen(fg + 5L);
        tr.setPendingFromAbsolutes(32, 6000, 12000, 100, 100, 0, 0, 2400);
        check(tr.getPending().measureEnvGen == fg + 5L && tr.commitTuple().measureEnvGen == fg + 5L, "syncMinimumGen");
    }

    private static void testDeepLinkAndA11yAndNav() {
        AlienDeepLinkQueue q = new AlienDeepLinkQueue(1L, null);
        for (int i = 0; i < 20; i++) check((i < 16) ? (q.enqueue("/item_" + i) == i + 1L) : (q.enqueue("/item_" + i) == 0L), "fifo " + i);
        check(q.size() == 16 && q.overflowDropCount() == 4L && q.peekDrainable() == null, "pre-mount");
        iae(() -> q.markFirstMountCommitted(0L), "ce 0"); iae(() -> q.markFirstMountCommitted(-1L), "ce -1");
        q.markFirstMountCommitted(1L);
        AlienDeepLinkQueue.Entry h = q.peekDrainable();
        check(h != null && "/item_0".equals(h.route) && h.codeEpoch == 1L && !q.retireHead(999L) && q.retireHead(h.ingressId) && q.size() == 15, "retire");
        AlienDeepLinkQueue.Entry tr = q.peekDrainable();
        check(tr != null && "/item_1".equals(tr.route) && !q.dropFaultedHead(999L) && q.dropFaultedHead(tr.ingressId)
            && q.size() == 14 && "/item_2".equals(q.peekDrainable().route), "drop faulted");
        q.onCodeEpochAdvanced(2L);
        check(q.size() == 0 && q.staleEpochDropCount() == 14L, "stale epoch drop");
        iae(() -> q.onCodeEpochAdvanced(1L), "ce regress"); iae(() -> q.onCodeEpochAdvanced(0L), "ce zero");
        Set<String> hosts = Collections.singleton("alien.example.com"), routes = new HashSet<String>(Arrays.asList("/", "/feed"));
        check(q.enqueueVerifiedUrl("https://alien.example.com/feed", hosts, routes) != 0L
            && q.enqueueVerifiedUrl("https://alien.example.com", hosts, routes) == 0L
            && q.enqueueVerifiedUrl("https://evil.example.com/feed", hosts, routes) == 0L
            && q.enqueueVerifiedUrl("https://alien.example.com/secret", hosts, routes) == 0L, "allowlist");
        check(q.tearDown() == 1 && q.isTornDown() && q.tearDown() == 0 && q.enqueue("/feed") == 0L
            && q.size() == 0 && q.postTeardownIgnoredCount() == 1L && q.peekDrainable() == null && !q.retireHead(1L), "teardown");

        check(AlienAccessibility.parseRole("") == AlienAccessibility.Role.NATURAL
            && AlienAccessibility.parseRole("progress") == AlienAccessibility.Role.PROGRESS
            && AlienAccessibility.parseRole("progressbar") == AlienAccessibility.Role.PROGRESS
            && AlienAccessibility.parseRole("Button") == null && AlienAccessibility.isValidTraitMask(0x07)
            && !AlienAccessibility.isValidTraitMask(0x08), "roles/traits");
        for (int k = 0; k < VIEW_KIND_COUNT; k++) check(!AlienAccessibility.isRoleAllowedForKind(k, null), "null role " + k);
        check(!AlienAccessibility.isRoleAllowedForKind(VIEW_TEXT_FIELD, AlienAccessibility.Role.BUTTON)
            && !AlienAccessibility.isRoleAllowedForKind(VIEW_TOGGLE, AlienAccessibility.Role.BUTTON)
            && AlienAccessibility.isRoleAllowedForKind(VIEW_BOX, AlienAccessibility.Role.BUTTON), "role/kind");
        AlienAccessibility.Semantics hdr = AlienAccessibility.resolve(VIEW_TEXT, "Title", "header", 0, true);
        AlienAccessibility.Semantics hid = AlienAccessibility.resolve(VIEW_BUTTON, "Secret", "button", AlienAccessibility.A11Y_TRAIT_HIDDEN | 0x03, true);
        AlienAccessibility.Semantics nat = AlienAccessibility.resolve(VIEW_BOX, "", "", 0, true);
        check(hdr.heading && "Title".equals(hdr.name) && hid.hidden && hid.name == null && !hid.heading && !hid.selected
            && hid.role == AlienAccessibility.Role.NATURAL, "resolve");
        for (int k : new int[]{VIEW_BOX, VIEW_VSTACK, VIEW_HSTACK, VIEW_ZSTACK, VIEW_SCROLL_VIEW, VIEW_LAZY_LIST, VIEW_IMAGE, VIEW_SPACER})
            check(!AlienAccessibility.isAccessibilityStop(k, nat, false, false), "non-stop " + k);
        check(AlienAccessibility.isAccessibilityStop(VIEW_BOX, nat, true, false)
            && AlienAccessibility.isAccessibilityStop(VIEW_TEXT, nat, false, false)
            && !AlienAccessibility.isAccessibilityStop(VIEW_BUTTON, hid, true, false)
            && "android.widget.ProgressBar".equals(AlienAccessibility.androidClassNameFor(AlienAccessibility.Role.PROGRESS))
            && AlienAccessibility.androidClassNameFor(null) == null, "stops/class");

        List<PresentationEntry> empty = Collections.emptyList();
        List<PresentationEntry> nav1 = Collections.singletonList(new PresentationEntry(1, 10, PRES_NAV, "Detail"));
        List<PresentationEntry> nav1R = Collections.singletonList(new PresentationEntry(1, 10, PRES_NAV, "Renamed"));
        List<PresentationEntry> sheet1 = Collections.singletonList(new PresentationEntry(1, 10, PRES_SHEET, "Sheet"));
        AlienNavTransition.TransitionPlan push = AlienNavTransition.classify(empty, nav1, false, false, 1, NAV_TRANSITION_SLIDE, 0);
        AlienNavTransition.TransitionPlan pop = AlienNavTransition.classify(nav1, empty, false, false, 1, 0, NAV_TRANSITION_FADE);
        check(push.kind == AlienNavTransition.Kind.PUSH && push.style == NAV_TRANSITION_SLIDE && push.outgoingRootId == 1 && push.destinationRootId == 10
            && pop.kind == AlienNavTransition.Kind.POP && pop.style == NAV_TRANSITION_FADE && pop.outgoingRootId == 10 && pop.destinationRootId == 1
            && AlienNavTransition.classify(nav1, nav1R, false, false, 1, 2, 2).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.classify(empty, sheet1, false, false, 1, 2, 0).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.classify(empty, nav1, true, false, 1, 2, 0).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.classify(empty, nav1, false, true, 1, 2, 0).kind == AlienNavTransition.Kind.SNAP
            && AlienNavTransition.canAllocateOverlay(1024, 1024) && !AlienNavTransition.canAllocateOverlay(1025, 1024)
            && AlienNavTransition.isNavPopStillValid(nav1, 1, 10, 0) && !AlienNavTransition.isNavPopStillValid(nav1, 2, 10, 0), "nav");
    }

    private static void testHeadlessImageDrainAndSharing() {
        HeadlessAndroidBackend sb = new HeadlessAndroidBackend(); sb.setProfile(PROFILE_WAVE3_V1);
        sb.createView(1, VIEW_BOX); sb.createView(2, VIEW_IMAGE); sb.createView(3, VIEW_IMAGE);
        sb.setRoot(1); sb.insertChild(1, 2, 0); sb.insertChild(1, 3, 1);
        sb.setFrame(2, 0, 0, 1024, 1024); sb.setFrame(3, 0, 0, 1024, 1024);
        sb.setPropString(2, PROP_ASSET_ID, "shared_icon"); sb.setPropString(3, PROP_ASSET_ID, "shared_icon");
        sb.onCommitPublished(1L, 1L, 1L);
        Key sk = sb.getNode(2).committedImageKey;
        check(sb.getImageCache().isInFlight(sk), "shared admitted");
        sb.destroyView(3);
        check(sb.getImageCache().isInFlight(sk) && sb.completeHeadlessImageJob(2, sk, sb.getNode(2).imageRequestGen, true), "shared survives");
        sb.clearAll();

        HeadlessAndroidBackend db = new HeadlessAndroidBackend(); db.setProfile(PROFILE_WAVE3_V1);
        db.createView(1, VIEW_BOX); db.setRoot(1);
        for (int i = 1; i <= 4; i++) {
            long id = 100 + i; db.createView(id, VIEW_IMAGE); db.insertChild(1, id, i - 1);
            db.setFrame(id, 0, 0, 1024 * 16, 1024 * 16); db.setPropString(id, PROP_ASSET_ID, "big_" + i);
        }
        db.onCommitPublished(1L, 1L, 1L);
        for (int p = 0; p < 4; p++) for (int i = 1; i <= 4; i++) {
            HeadlessAndroidBackend.HeadlessNode hn = db.getNode(100 + i);
            if (db.getImageCache().isInFlight(hn.committedImageKey))
                check(db.completeHeadlessImageJob(hn.id, hn.committedImageKey, hn.imageRequestGen, true), "big_" + i);
        }
        Snapshot f4 = db.getImageCache().snapshot();
        check(f4.cachedEntries == 4 && f4.decodedBytesUsed == MAX_DECODED_PIXEL_BUDGET_BYTES && f4.activeJobs == 0 && f4.queuedWaiting == 0, "4x1024");
        mountImg(db, 105, 4, 1024, "big_5", 2L);
        Key k5 = db.getNode(105).committedImageKey;
        check(db.getImageCache().isWaiting(k5) && db.getImageCache().snapshot().activeJobs == 0, "big_5 waits");
        db.destroyView(101);
        check(db.getImageCache().isInFlight(k5) && !db.getImageCache().isWaiting(k5)
            && db.completeHeadlessImageJob(105, k5, db.getNode(105).imageRequestGen, true), "big_5 drains");

        db.destroyView(102);
        mountImg(db, 106, 0, 512, "med_1", 3L);
        check(db.completeHeadlessImageJob(106, db.getNode(106).committedImageKey, db.getNode(106).imageRequestGen, true), "med_1");
        mountImg(db, 107, 1, 1024, "big_6", 4L);
        mountImg(db, 108, 2, 64, "small_1", 5L);
        Key kS = db.getNode(108).committedImageKey;
        check(db.getImageCache().isWaiting(db.getNode(107).committedImageKey) && !db.getImageCache().isInFlight(kS) && db.getImageCache().isWaiting(kS), "FIFO");
        db.destroyView(107);
        check(db.getImageCache().isInFlight(kS) && !db.getImageCache().isWaiting(kS), "cancel-head drains");
        AlienImageLruCache dc = db.getImageCache(); db.clearAll();
        check(dc.snapshot().totalReservations == dc.snapshot().totalReleases, "drain clearAll");
    }

    private static void testReconcilerAndHeadlessWave3() {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        backend.setProfile(PROFILE_WAVE3_V1);
        backend.configureImageHttpsAllowlist(Collections.singleton("cdn.example.com"), new HashSet<String>(Arrays.asList("/a.png", "/b.png")), 16);
        AlienViewReconciler rec = new AlienViewReconciler(PROFILE_WAVE3_V1);
        apply(rec, backend, bp().create(1, VIEW_VSTACK).create(2, VIEW_IMAGE).create(3, VIEW_SCROLL_VIEW).create(4, VIEW_SPACER).create(5, VIEW_TEXT)
            .setRoot(1).presentStack().insertChild(1, 2, 0).insertChild(1, 3, 1).insertChild(1, 4, 2).insertChild(1, 5, 3)
            .setFrame(1, 0, 0, 1600, 3200).setFrame(2, 0, 0, 1600, 1600).setFrame(3, 0, 1600, 1600, 1600)
            .setPropStr(2, PROP_ASSET_ID, "hero_1").setPropI32(2, PROP_IMAGE_FIT, AmProtocol.IMAGE_FIT_COVER)
            .setPropI32(2, PROP_IMAGE_ASPECT_Q4, 16).bindEvent(3, EV_REFRESH, 50)
            .setPropI32(3, PROP_REFRESHING, 1).setPropStr(5, PROP_A11Y_ROLE, "header").reset(1));
        check(backend.getImageJobsAdmittedCount() == 0L, "0 pre-commit");
        backend.onCommitPublished(1L, 1L, 1L);
        check(backend.getImageJobsAdmittedCount() == 1L, "T1 admits 1");
        long t1Gen = backend.getNode(2).imageRequestGen;

        AlienViewReconciler.ValidatedPatch vpB = rec.validatePatch(
            bp().setPropStr(2, PROP_IMAGE_URI, "https://cdn.example.com/b.png").unsetProp(2, PROP_ASSET_ID).inc(1, 2), 16);
        backend.onCandidateAborted(); check(vpB != null && backend.getImageJobsAdmittedCount() == 1L, "abort 0 jobs");
        rec.applyValidated(vpB, backend); backend.onCommitPublished(1L, 1L, 2L);
        check(backend.getImageJobsAdmittedCount() == 2L && backend.getImageCache().snapshot().activeJobs == 1, "T2 B");
        apply(rec, backend, bp().unsetProp(2, PROP_IMAGE_URI).setPropStr(2, PROP_ASSET_ID, "hero_1").inc(1, 3));
        backend.onCommitPublished(1L, 1L, 3L);
        check(backend.getNode(2).imageRequestGen > t1Gen, "T3 A->B->A gen");

        for (int k = 0; k <= 255; k++) {
            byte[] p = bp().bindEvent(3, k, 99).inc(1, 4);
            if ((k >= 2 && k <= 6) || k == 11 || k == 12) rec.validatePatch(p, 16);
            else expectPatchReject(rec, backend, p, 16, "bind k=" + k);
        }
        rejectAll(rec, backend, "wave3",
            bp().bindEvent(5, EV_REFRESH, 99).inc(1, 4), bp().bindEvent(4, EV_LONG_PRESS, 99).inc(1, 4),
            bp().bindEvent(4, EV_SWIPE, 99).inc(1, 4), bp().setPropStr(2, PROP_IMAGE_URI, "https://cdn.example.com/a.png").inc(1, 4),
            bp().setPropI32(5, PROP_IMAGE_FIT, 0).inc(1, 4), bp().bindEvent(3, EV_REFRESH, 0).inc(1, 4),
            bp().setPropI32(5, PROP_NAV_TRANSITION, 1).inc(1, 4), bp().setPropStr(5, PROP_A11Y_ROLE, "bogus").inc(1, 4));

        check(!backend.isNodeAccessibilityStop(1) && !backend.isNodeAccessibilityStop(2) && backend.isNodeAccessibilityStop(5), "stops");
        apply(rec, backend, bp().setPropI32(1, PROP_A11Y_TRAITS, AmProtocol.A11Y_TRAIT_HIDDEN).inc(1, 4));
        check(backend.isHiddenInAccessibilitySubtree(5) && !backend.isNodeAccessibilityStop(5), "hidden subtree");
        expectPatchReject(new AlienViewReconciler(PROFILE_LEGACY_V1), backend,
            bp().create(1, VIEW_IMAGE).setRoot(1).setPropI32(1, PROP_IMAGE_FIT, 1).reset(1), 16, "legacy reject");
        AlienImageLruCache bc = backend.getImageCache(); backend.clearAll();
        check(bc.snapshot().tornDown && bc.snapshot().totalReservations == bc.snapshot().totalReleases, "clearAll");
        testHeadlessImageDrainAndSharing();
    }

    private static void testLiveJniWave3() {
        check(nativeCreateWithTierProfile(0, -1, PROFILE_WAVE3_V1) == 0L
            && nativeCreateWithTierProfile(0, 4, PROFILE_WAVE3_V1) == 0L
            && nativeCreateWithTierProfile(0, 0, 99) == 0L
            && nativeCreateWithTierProfile(0x20, 0, PROFILE_WAVE3_V1) == 0L, "bad create args");
        for (int tier : new int[]{SLAB_TIER_MAX, SLAB_TIER_COMPACT, SLAB_TIER_FEED, SLAB_TIER_WIDGET}) {
            long h = nativeCreateWithTierProfile(CAP_TIMER | CAP_NET, tier, PROFILE_WAVE3_V1);
            check(h != 0L && nativeCommittedProfile(h) == PROFILE_WAVE3_V1 && nativeBindEmbeddedAot(h) == AM_ERR_UNAVAILABLE, "tier " + tier);
            if (!nativeIsReleaseBuild()) {
                long[] meta = new long[META_LEN];
                check(nativeHotReload(h, new byte[4], null, meta, new int[RECEIPTS_BUF_LEN]) == null
                    && meta[META_STATUS] == AM_ERR_INVALID, "DEV reload reject");
            } else {
                expectThrows(UnsatisfiedLinkError.class, () -> nativeHotReload(h, new byte[4], null, new long[META_LEN], new int[16]), "RELEASE reload");
            }
            check(nativeDestroy(h) == AM_OK, "destroy");
        }
        try (AlienTouchHost ih = new AlienTouchHost(0x1F, new HeadlessAndroidBackend(), SLAB_TIER_FEED, PROFILE_WAVE3_V1)) {
            check(ih.invalidateMeasureEnv() == AM_OK, "pre-layout inv");
            ih.getInsetsTracker().setPendingFromAbsolutes(32, 6400, 12800, 400, 200, 0, 0, 0);
            check(ih.getInsetsTracker().getPending().measureEnvGen >= ih.getMeasureEnvGen(), "insets gen synced");
        }
        byte[] eb = encodeViewportAndInsets(1L, 2L, AM_EV_FLAG_REQUEST_RESET, 1234L, 32, 6000, 12000, 400, 300, 100, 200, 2400, 7L);
        check(eb.length == 108 && rdU32(eb, 16) == 2L && rdU8(eb, 20) == EV_VIEWPORT && rdU32(eb, 60) == 7L
            && rdU8(eb, 64) == EV_INSETS && rdI32(eb, 88) == 100 && rdI32(eb, 92) == 200 && rdI32(eb, 96) == 2400
            && rdU32(eb, 104) == 7L && rdU32(eb, 32) == rdU32(eb, 76), "paired AMEV 108B");
    }

    public static void main(String[] args) {
        loadLibrary();
        testUriValidator();
        testImageLruCache();
        testGestures();
        testInsetsTracker();
        testDeepLinkAndA11yAndNav();
        testReconcilerAndHeadlessWave3();
        testLiveJniWave3();
        System.out.println("[PASS] AndroidWave3Test: URI/cache/gestures/insets/deep-link/a11y/nav/reconciler/JNI ("
            + (nativeIsReleaseBuild() ? "RELEASE" : "DEV") + ")");
    }
}
