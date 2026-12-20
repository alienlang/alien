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

    private static Key key(AndroidWave3ImageLoader l, String name, int side) {
        return new Key("bundle://" + name, side, l.getPolicyGeneration());
    }

    private static CountDownLatch[] latch(String name) {
        CountDownLatch ent = new CountDownLatch(1), gate = new CountDownLatch(1);
        Resources.entered.put(name, ent); Resources.gates.put(name, gate);
        return new CountDownLatch[]{ent, gate};
    }

    private static boolean enq(AndroidWave3ImageLoader l, long nid, Key k, List<String> got, boolean pin) {
        return l.enqueuePostCommit(1L, 1L, nid, l.nextRequestGen(), k, (ig, ce, ve, id, rg, kk, b) -> {
            check(b != null && !b.isRecycled(), "published bitmap valid");
            got.add("node" + id);
            if (pin) l.pinIfResident(kk);
        });
    }

    private static void verifyTeardownExact(AndroidWave3ImageLoader l, String label) {
        l.tearDown(); drainMain();
        Snapshot s = snap(l);
        check(s.tornDown && s.activeJobs == 0 && s.queuedWaiting == 0 && s.cachedEntries == 0
            && s.decodedBytesUsed == 0L && s.encodedBytesReserved == 0L && s.totalReservations == s.totalReleases,
            label + ": teardown exact (res=" + s.totalReservations + " rel=" + s.totalReleases + ")");
    }

    /* 1-3. MED-1 cancel/re-request, double-cancel, and shared live in-flight waiters. */
    private static void testMed1AndSharedWaiters() throws Exception {
        Resources.reset(); BitmapFactory.srcSide = 64;
        AndroidWave3ImageLoader l1 = new AndroidWave3ImageLoader(new Context(), 1L);
        try {
            Key k = key(l1, "med1_a", 64); CountDownLatch[] lg = latch("med1_a");
            List<String> got = Collections.synchronizedList(new ArrayList<String>());
            check(enq(l1, 101L, k, got, true) && lg[0].await(5, TimeUnit.SECONDS), "e1 entered");
            l1.cancelInFlightOnly(k);
            check(enq(l1, 102L, k, got, true), "re-request attaches");
            lg[1].countDown(); settle(l1);
            Snapshot s = snap(l1);
            check(got.size() == 1 && "node102".equals(got.get(0)) && s.cachedEntries == 1 && s.activeJobs == 0
                && s.queuedWaiting == 0 && s.totalReservations == 1 && s.totalReleases == 0
                && Integer.valueOf(1).equals(Resources.opens.get("med1_a")), "MED-1 re-request");
        } finally { verifyTeardownExact(l1, "testMed1CancelAndRerequest"); }

        Resources.reset(); BitmapFactory.srcSide = 64;
        AndroidWave3ImageLoader l2 = new AndroidWave3ImageLoader(new Context(), 2L);
        try {
            Key k = key(l2, "med1_dbl", 64); CountDownLatch[] lg = latch("med1_dbl");
            List<String> got = Collections.synchronizedList(new ArrayList<String>());
            check(enq(l2, 111L, k, got, true) && lg[0].await(5, TimeUnit.SECONDS), "dbl entered");
            l2.cancelInFlightOnly(k); check(enq(l2, 112L, k, got, true), "e2"); l2.cancelInFlightOnly(k);
            lg[1].countDown(); settle(l2);
            Snapshot s = snap(l2);
            check(got.isEmpty() && s.cachedEntries == 0 && s.activeJobs == 0 && s.queuedWaiting == 0
                && s.totalReservations == 1 && s.totalReleases == 1, "MED-1 double-cancel");
        } finally { verifyTeardownExact(l2, "testMed1DoubleCancel"); }

        Resources.reset(); BitmapFactory.srcSide = 64;
        AndroidWave3ImageLoader l3 = new AndroidWave3ImageLoader(new Context(), 3L);
        try {
            Key k = key(l3, "shared_b", 64); CountDownLatch[] lg = latch("shared_b");
            List<String> got = Collections.synchronizedList(new ArrayList<String>());
            check(enq(l3, 201L, k, got, true) && lg[0].await(5, TimeUnit.SECONDS) && enq(l3, 202L, k, got, true), "shared");
            lg[1].countDown(); settle(l3);
            check(got.contains("node201") && got.contains("node202") && got.size() == 2
                && Integer.valueOf(1).equals(Resources.opens.get("shared_b")), "both shared waiters published");
        } finally { verifyTeardownExact(l3, "testSharedInFlightWaiters"); }
    }

    /* 4. MED-2: 4 pinned 1024px (16 MiB) + 5th waiting -> unpinOnly drains immediately. */
    private static void testMed2UnpinDrainsWaitingQueue() throws Exception {
        Resources.reset(); BitmapFactory.srcSide = 1024;
        AndroidWave3ImageLoader l = new AndroidWave3ImageLoader(new Context(), 4L);
        try {
            List<String> got = Collections.synchronizedList(new ArrayList<String>());
            Key[] ks = new Key[6];
            for (int i = 1; i <= 4; i++) { ks[i] = key(l, "big_" + i, 1024); enq(l, 300L + i, ks[i], got, true); }
            settle(l);
            Snapshot s4 = snap(l);
            check(s4.cachedEntries == 4 && s4.decodedBytesUsed == AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES
                && s4.activeJobs == 0 && s4.queuedWaiting == 0 && got.size() == 4, "4 pinned 16 MiB");
            ks[5] = key(l, "big_5", 1024);
            boolean e5 = enq(l, 305L, ks[5], got, true); settle(l);
            check(!e5 && snap(l).queuedWaiting == 1 && !got.contains("node305"), "5th waits");
            l.unpinOnly(ks[1]); settle(l);
            Snapshot s5 = snap(l);
            check(got.contains("node305") && s5.cachedEntries == 4 && s5.activeJobs == 0 && s5.queuedWaiting == 0
                && s5.decodedBytesUsed == AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES, "unpinOnly drains");
        } finally { verifyTeardownExact(l, "testMed2UnpinDrainsWaitingQueue"); }
    }

    /* 5. MED-2 FIFO priority, cancel-head drain, publish-pin protection & policy purge drain. */
    private static void testMed2FifoAndCancelHeadAndPublishPin() throws Exception {
        Resources.reset();
        AndroidWave3ImageLoader l = new AndroidWave3ImageLoader(new Context(), 5L);
        try {
            List<String> got = Collections.synchronizedList(new ArrayList<String>());
            BitmapFactory.srcSide = 1024; Key[] bigs = new Key[4];
            for (int i = 1; i <= 3; i++) { bigs[i] = key(l, "fifo_b" + i, 1024); enq(l, 400L + i, bigs[i], got, true); }
            settle(l);
            BitmapFactory.srcSide = 512; Key med = key(l, "fifo_med", 512); enq(l, 404L, med, got, true); settle(l);
            check(snap(l).decodedBytesUsed == 13L << 20, "13 MiB pinned");

            BitmapFactory.srcSide = 1024; Key bigWait = key(l, "fifo_wait_big", 1024);
            check(!enq(l, 405L, bigWait, got, true) && snap(l).queuedWaiting == 1, "bigWait queued");
            BitmapFactory.srcSide = 64; Key smallWait = key(l, "fifo_wait_sm", 64);
            boolean es = enq(l, 406L, smallWait, got, true); settle(l);
            check(!es && snap(l).queuedWaiting == 2 && !got.contains("node406"), "FIFO blocks smallWait");
            l.cancelInFlightOnly(bigWait); settle(l);
            check(got.contains("node406") && snap(l).queuedWaiting == 0, "cancel-head drains smallWait");

            l.unpinOnly(smallWait); l.unpinOnly(med); settle(l);
            BitmapFactory.srcSide = 1024;
            Key big4 = key(l, "pubpin_4", 1024), big5 = key(l, "pubpin_5", 1024);
            CountDownLatch[] lg4 = latch("pubpin_4");
            check(enq(l, 414L, big4, got, false) && lg4[0].await(5, TimeUnit.SECONDS), "big4 decoding");
            check(!enq(l, 415L, big5, got, true) && snap(l).queuedWaiting == 1, "big5 waits");
            lg4[1].countDown(); waitIdle(l);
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
        } finally { verifyTeardownExact(l, "testMed2FifoAndCancelHeadAndPublishPin"); }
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
        for (int k = 0; k < 5; k++) cache.put(7, 1, 448, 6400, 1, "row_" + k, new MeasuredSize(100 + k, 200));
        check(cache.get(7, 1, 448, 6400, 1, "row_0") == null, "4-way evicts row_0");
        for (int k = 1; k < 5; k++) {
            MeasuredSize mk = cache.get(7, 1, 448, 6400, 1, "row_" + k);
            check(mk != null && mk.wQ4 == 100 + k && mk.hQ4 == 200, "4-way retains row_" + k);
        }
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
        testTextMeasureCache();
        System.out.println("[PASS] AndroidWave3ImageLoaderTest: MED-1/MED-2 + TextMeasureCache 4-way/identity/clear/LTR");
    }
}
