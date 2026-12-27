package com.alien.touch.sdk;

import android.content.Context;
import android.content.res.Resources;
import android.graphics.BitmapFactory;
import android.os.Handler;
import com.alien.touch.AlienImageLruCache;
import com.alien.touch.AlienImageLruCache.Key;
import com.alien.touch.AlienImageLruCache.Snapshot;
import com.alien.touch.AlienViewBackend.MeasuredSize;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/** Multi-threaded JVM regression suite for AndroidWave3ImageLoader & TextMeasureCache. */
public final class AndroidWave3ImageLoaderTest {
    private static void check(boolean ok, String msg) {
        if (!ok) throw new AssertionError("AndroidWave3ImageLoaderTest FAIL: " + msg);
    }

    private static void drainMain() {
        for (Runnable r; (r = Handler.MAIN_QUEUE.poll()) != null;) r.run();
    }

    private static Snapshot snap(AndroidWave3ImageLoader l) { synchronized (l.getCache()) { return l.getCache().snapshot(); } }

    private static void waitIdle(AndroidWave3ImageLoader l) throws Exception {
        for (int i = 0; i < 400 && snap(l).activeJobs != 0; i++) Thread.sleep(5);
    }

    private static void settle(AndroidWave3ImageLoader l) throws Exception {
        for (int round = 0; round < 6; round++) {
            waitIdle(l); drainMain();
            if (snap(l).activeJobs == 0 && Handler.MAIN_QUEUE.isEmpty()) break;
            Thread.sleep(10);
        }
        drainMain();
    }

    /** The key of a source that is side x side, like the target. */
    private static Key key(AndroidWave3ImageLoader l, String name, int side) {
        BitmapFactory.srcSide = side;
        return new Key("bundle://" + name, side, l.getPolicyGeneration());
    }

    private static boolean enq(AndroidWave3ImageLoader l, long nid, Key k, List<String> got, boolean pin) {
        return l.enqueuePostCommit(1L, 1L, nid, l.nextRequestGen(), k, (ig, ce, ve, id, rg, kk, b) -> {
            check(b != null && !b.isRecycled(), "published bitmap valid");
            got.add("node" + id);
            if (pin) l.pinIfResident(kk);
        });
    }

    /** Start a job and wait until it reads its source, which then blocks until the returned latch opens. */
    private static CountDownLatch start(AndroidWave3ImageLoader l, long nid, Key k, List<String> got, boolean pin) throws Exception {
        String name = k.canonicalSource.substring(9);
        CountDownLatch entered = new CountDownLatch(1), gate = new CountDownLatch(1);
        Resources.entered.put(name, entered); Resources.gates.put(name, gate);
        check(enq(l, nid, k, got, pin) && entered.await(5, TimeUnit.SECONDS), name + " entered");
        return gate;
    }

    /** Cached entries, active jobs, waiting jobs, reservations, releases, and cached MiB. */
    private static String counts(AndroidWave3ImageLoader l) {
        Snapshot s = snap(l);
        return s.cachedEntries + " " + s.activeJobs + " " + s.queuedWaiting + " " + s.totalReservations + " " + s.totalReleases
            + " " + s.decodedBytesUsed / 1048576.0;
    }

    private interface Body { void run(AndroidWave3ImageLoader l, List<String> got) throws Exception; }

    /** Run body with a fresh loader, then require an exact teardown. */
    private static void with(String label, Body body) throws Exception {
        Resources.reset();
        AndroidWave3ImageLoader l = new AndroidWave3ImageLoader(new Context(), 1L);
        try { body.run(l, Collections.synchronizedList(new ArrayList<>())); } finally { l.tearDown(); drainMain(); }
        Snapshot s = snap(l);
        String all = s.totalReservations + " " + s.totalReservations;
        check(s.tornDown && s.encodedBytesReserved == 0L && counts(l).equals("0 0 0 " + all + " 0.0"), label + ": teardown " + counts(l));
    }

    /* 1-3. MED-1 cancel/re-request, double-cancel, and shared live in-flight waiters. */
    private static void testMed1AndSharedWaiters() throws Exception {
        for (boolean again : new boolean[]{false, true}) with("testMed1 double-cancel=" + again, (l, got) -> {
            Key k = key(l, "med1", 64); CountDownLatch gate = start(l, 101L, k, got, true);
            l.cancelInFlightOnly(k);
            check(enq(l, 102L, k, got, true), "re-request attaches");
            if (again) l.cancelInFlightOnly(k);
            gate.countDown(); settle(l);
            check(got.toString().equals(again ? "[]" : "[node102]") && Resources.opens.get("med1") == 1
                && counts(l).equals(again ? "0 0 0 1 1 0.0" : "1 0 0 1 0 0.015625"), "MED-1 double-cancel=" + again);
        });
        with("testSharedInFlightWaiters", (l, got) -> {
            Key k = key(l, "shared_b", 64); CountDownLatch gate = start(l, 201L, k, got, true);
            check(enq(l, 202L, k, got, true), "shared");
            gate.countDown(); settle(l);
            check(got.toString().equals("[node201, node202]") && Resources.opens.get("shared_b") == 1, "both shared waiters published");
        });
    }

    /* 4. MED-2: 4 pinned 1024px (16 MiB) + 5th waiting -> unpinOnly drains immediately. */
    private static void testMed2UnpinDrainsWaitingQueue() throws Exception {
        with("testMed2UnpinDrainsWaitingQueue", (l, got) -> {
            Key[] ks = new Key[6];
            for (int i = 1; i <= 4; i++) { ks[i] = key(l, "big_" + i, 1024); enq(l, 300L + i, ks[i], got, true); }
            settle(l);
            check(counts(l).equals("4 0 0 4 0 16.0") && got.size() == 4, "4 pinned 16 MiB");
            ks[5] = key(l, "big_5", 1024);
            boolean e5 = enq(l, 305L, ks[5], got, true); settle(l);
            check(!e5 && snap(l).queuedWaiting == 1 && !got.contains("node305"), "5th waits");
            l.unpinOnly(ks[1]); settle(l);
            check(got.contains("node305") && counts(l).equals("4 0 0 5 1 16.0"), "unpinOnly drains");
        });
    }

    /* 5. MED-2 FIFO priority, cancel-head drain, publish-pin protection & policy purge drain. */
    private static void testMed2FifoAndCancelHeadAndPublishPin() throws Exception {
        with("testMed2FifoAndCancelHeadAndPublishPin", (l, got) -> {
            Key[] bigs = new Key[4];
            for (int i = 1; i <= 3; i++) { bigs[i] = key(l, "fifo_b" + i, 1024); enq(l, 400L + i, bigs[i], got, true); }
            settle(l);
            Key med = key(l, "fifo_med", 512); enq(l, 404L, med, got, true); settle(l);
            check(counts(l).equals("4 0 0 4 0 13.0"), "13 MiB pinned");

            Key bigWait = key(l, "fifo_wait_big", 1024);
            check(!enq(l, 405L, bigWait, got, true) && snap(l).queuedWaiting == 1, "bigWait queued");
            Key smallWait = key(l, "fifo_wait_sm", 64);
            boolean es = enq(l, 406L, smallWait, got, true); settle(l);
            check(!es && snap(l).queuedWaiting == 2 && !got.contains("node406"), "FIFO blocks smallWait");
            l.cancelInFlightOnly(bigWait); settle(l);
            check(got.contains("node406") && snap(l).queuedWaiting == 0, "cancel-head drains smallWait");

            l.unpinOnly(smallWait); l.unpinOnly(med); settle(l);
            Key big4 = key(l, "pubpin_4", 1024), big5 = key(l, "pubpin_5", 1024);
            CountDownLatch gate = start(l, 414L, big4, got, false);
            check(!enq(l, 415L, big5, got, true) && snap(l).queuedWaiting == 1, "big5 waits");
            gate.countDown(); waitIdle(l);
            check(snap(l).queuedWaiting == 1 && !l.getCache().isInFlight(big5), "publish pin protects big4");
            settle(l);
            check(got.contains("node414") && got.contains("node415") && snap(l).queuedWaiting == 0, "publish pin drops -> big5");

            l.setHttpsAllowlist(Collections.singleton("cdn.example.com"), Collections.<String>emptySet());
            check(l.getPolicyGeneration() == 2L, "policyGen == 2");
            Key p2Wait = key(l, "purge_p2", 1024);
            boolean ep2 = enq(l, 420L, p2Wait, got, true); settle(l);
            check(!ep2 && snap(l).queuedWaiting == 1 && !got.contains("node420"), "p2Wait waits");
            synchronized (l.getCache()) { l.getCache().unpin(bigs[1]); }
            l.purgeIncompatiblePolicyAndDrain(); settle(l);
            check(got.contains("node420") && snap(l).queuedWaiting == 0, "purge drain admits node420");
        });
    }

    /* A failed decode or scaling frees its slot and its bitmap, and the image can load later. Running out of memory
     * is no uncaught error; a bug still reaches the handler of the app. */
    private static void testFailedDecodes() throws Exception {
        Thread.UncaughtExceptionHandler before = Thread.getDefaultUncaughtExceptionHandler();
        List<String> uncaught = Collections.synchronizedList(new ArrayList<>());
        Thread.setDefaultUncaughtExceptionHandler((t, e) -> uncaught.add(e.getMessage()));
        try {
            for (String at : new String[]{"decode", "scale"}) for (int bugs = 0; bugs <= 1; bugs++) {
                String label = bugs + " bug in " + at;
                RuntimeException bug = bugs == 1 ? new IllegalStateException(label) : null;
                with(label, (l, got) -> {
                    BitmapFactory.hook = stage -> {
                        if (stage.equals(at)) { if (bug != null) throw bug; throw new OutOfMemoryError(label); }
                    };
                    Key k = key(l, "oom", 48); BitmapFactory.srcSide = 64;
                    enq(l, 601L, k, got, true); settle(l);
                    BitmapFactory.hook = stage -> {};
                    for (int i = 0; bug != null && uncaught.isEmpty() && i < 400; i++) Thread.sleep(5);
                    check(counts(l).equals("0 0 0 1 1 0.0") && uncaught.remove(label) == (bug != null) && uncaught.isEmpty(), label);
                    check(at.equals("decode") || BitmapFactory.last.isRecycled(), label + " keeps the unscaled bitmap");
                    enq(l, 602L, k, got, true); settle(l);
                    check(got.toString().equals("[node602]"), label + " blocks a later load");
                });
            }
        } finally { BitmapFactory.hook = stage -> {}; Thread.setDefaultUncaughtExceptionHandler(before); }
    }

    /* 6. TextMeasureCache: identity fast-path, value hit, field isolation, 4-way eviction & clear(). */
    private static void testTextMeasureCache() {
        TextMeasureCache cache = new TextMeasureCache();
        String s1 = new String("AlienTouch 120 Hz"), s2 = new String("AlienTouch 120 Hz");
        int w1 = (224 << 1) | 1, h1 = TextMeasureCache.hash(1, w1, 6400, 2, s1);
        check(cache.get(h1, 1, w1, 6400, 2, s1) == null, "empty miss");
        MeasuredSize m1 = new MeasuredSize(1280, 320);
        cache.put(h1, 1, w1, 6400, 2, s1, m1);
        check(cache.get(h1, 1, w1, 6400, 2, s1) == m1 && cache.get(h1, 1, w1, 6400, 2, s2) == m1
            && cache.get(TextMeasureCache.hash(2, w1, 6400, 2, s1), 2, w1, 6400, 2, s1) == null
            && cache.get(TextMeasureCache.hash(1, 224 << 1, 6400, 2, s1), 1, 224 << 1, 6400, 2, s1) == null
            && cache.get(TextMeasureCache.hash(1, w1, 3200, 2, s1), 1, w1, 3200, 2, s1) == null
            && cache.get(TextMeasureCache.hash(1, w1, 6400, 1, s1), 1, w1, 6400, 1, s1) == null, "hits & isolation");
        MeasuredSize[] rows = new MeasuredSize[5];
        for (int k = 0; k < 5; k++) cache.put(7, 1, 448, 6400, 1, "row_" + k, rows[k] = new MeasuredSize(100 + k, 200));
        check(cache.get(7, 1, 448, 6400, 1, "row_0") == null, "4-way evicts row_0");
        for (int k = 1; k < 5; k++) check(cache.get(7, 1, 448, 6400, 1, "row_" + k) == rows[k], "4-way retains row_" + k);
        cache.clear();
        check(cache.get(h1, 1, w1, 6400, 2, s1) == null && cache.get(7, 1, 448, 6400, 1, "row_4") == null, "clear");

        for (String ok : new String[]{"", " ~", "3m \u00B7 42 likes \u2014 caf\u00E9 \u0153uvre\u2026", "\u00A0\u00AC\u00AE\u024F\u2010\u2027"})
            check(TextMeasureCache.isSimpleSingleLineLtr(ok), "admit LTR: " + ok);
        for (String bad : new String[]{"a\nb", "a\tb", "a\u001Fb", "a\u007Fb", "a\u0085b", "a\u009Fb", "a\u00ADb",
            "a\u0250b", "e\u0301", "\u05D0", "a\u200Fb", "a\u2028b", "a\u2029b", "a\u202Eb", "\uD83D\uDE80"})
            check(!TextMeasureCache.isSimpleSingleLineLtr(bad), "reject LTR: " + bad);
    }

    public static void main(String[] args) throws Exception {
        testMed1AndSharedWaiters();
        testMed2UnpinDrainsWaitingQueue();
        testMed2FifoAndCancelHeadAndPublishPin();
        testFailedDecodes();
        testTextMeasureCache();
        System.out.println("[PASS] AndroidWave3ImageLoaderTest: MED-1/MED-2 + failed decodes + TextMeasureCache 4-way/identity/clear/LTR");
    }
}
