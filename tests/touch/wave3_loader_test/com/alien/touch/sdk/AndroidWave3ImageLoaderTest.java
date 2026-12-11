package com.alien.touch.sdk;

import android.content.Context;
import android.content.res.Resources;
import android.graphics.BitmapFactory;
import android.os.Handler;

import com.alien.touch.AlienImageLruCache;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/**
 * Deterministic multi-threaded JVM regression suite for AndroidWave3ImageLoader
 * (docs/TOUCH-WAVE3.md section A.5.1):
 *   1. MED-1: un-cancelling an in-flight job when a new waiter attaches before completion.
 *   2. MED-1: double-cancel (cancel -> re-request -> cancel again) drops cleanly without leaking.
 *   3. Shared live in-flight waiters both publish from a single decode.
 *   4. MED-2: 4 pinned 1024px (16 MiB) + 5th waiting -> unpin drains waiting queue immediately.
 *   5. MED-2: FIFO oldest-request-generation priority (newer small request does not jump ahead).
 *   6. MED-2: cancelling head waiter drains blocked waiters behind it.
 *   7. MED-2: policy allowlist purge + waiting-to-publish pin protection + exact teardown accounting.
 */
public final class AndroidWave3ImageLoaderTest {

    private static void check(boolean ok, String msg) {
        if (!ok) {
            throw new AssertionError("AndroidWave3ImageLoaderTest FAIL: " + msg);
        }
    }

    private static void drainMain() {
        Runnable r;
        while ((r = Handler.MAIN_QUEUE.poll()) != null) {
            r.run();
        }
    }

    private static AlienImageLruCache.Snapshot snap(AndroidWave3ImageLoader loader) {
        synchronized (loader.getCache()) {
            return loader.getCache().snapshot();
        }
    }

    private static void settle(AndroidWave3ImageLoader loader) throws Exception {
        for (int round = 0; round < 6; round++) {
            for (int i = 0; i < 400; i++) {
                if (snap(loader).activeJobs == 0) {
                    break;
                }
                Thread.sleep(5);
            }
            drainMain();
            if (snap(loader).activeJobs == 0 && Handler.MAIN_QUEUE.isEmpty()) {
                break;
            }
            Thread.sleep(10);
        }
        drainMain();
    }

    private static AndroidWave3ImageLoader.PublishCallback cb(final List<String> got,
                                                              final AndroidWave3ImageLoader loader,
                                                              final boolean pin) {
        return (ig, ce, ve, nid, rg, k, b) -> {
            check(b != null && !b.isRecycled(), "published bitmap must be non-null and not recycled");
            got.add("node" + nid);
            if (pin) {
                loader.pinIfResident(k);
            }
        };
    }

    private static void verifyTeardownExact(AndroidWave3ImageLoader loader, String label) {
        loader.tearDown();
        drainMain();
        AlienImageLruCache.Snapshot s = snap(loader);
        check(s.tornDown && s.activeJobs == 0 && s.queuedWaiting == 0 && s.cachedEntries == 0
                && s.decodedBytesUsed == 0L && s.encodedBytesReserved == 0L
                && s.totalReservations == s.totalReleases,
            label + ": teardown accounting exact (res=" + s.totalReservations + " rel=" + s.totalReleases + ")");
    }

    /* 1. MED-1: re-request of a cancelled in-flight key un-cancels the job and publishes the new waiter. */
    private static void testMed1CancelAndRerequest() throws Exception {
        Resources.reset();
        BitmapFactory.srcSide = 64;
        AndroidWave3ImageLoader loader = new AndroidWave3ImageLoader(new Context(), 1L);
        try {
            AlienImageLruCache.Key k = new AlienImageLruCache.Key("bundle://med1_a", 64, loader.getPolicyGeneration());
            CountDownLatch ent = new CountDownLatch(1);
            CountDownLatch gate = new CountDownLatch(1);
            Resources.entered.put("med1_a", ent);
            Resources.gates.put("med1_a", gate);
            List<String> got = Collections.synchronizedList(new ArrayList<String>());

            boolean e1 = loader.enqueuePostCommit(1L, 1L, 101L, loader.nextRequestGen(), k, cb(got, loader, true));
            check(e1, "initial enqueue starts worker");
            check(ent.await(5, TimeUnit.SECONDS), "worker entered decode");

            loader.cancelInFlightOnly(k);
            boolean e2 = loader.enqueuePostCommit(1L, 1L, 102L, loader.nextRequestGen(), k, cb(got, loader, true));
            check(e2, "re-request attaches to cancelled in-flight job");
            gate.countDown();
            settle(loader);

            AlienImageLruCache.Snapshot s = snap(loader);
            check(got.size() == 1 && "node102".equals(got.get(0)),
                "MED-1: only new waiter node102 published, got=" + got);
            check(s.cachedEntries == 1 && s.activeJobs == 0 && s.queuedWaiting == 0
                    && s.totalReservations == 1 && s.totalReleases == 0,
                "MED-1: cached=1 active=0 waiting=0 res=1 rel=0");
            check(Integer.valueOf(1).equals(Resources.opens.get("med1_a")), "MED-1: single decode reused");
        } finally {
            verifyTeardownExact(loader, "testMed1CancelAndRerequest");
        }
    }

    /* 2. MED-1 edge: cancel -> re-request (uncancel) -> cancel again before decode completes. */
    private static void testMed1DoubleCancel() throws Exception {
        Resources.reset();
        BitmapFactory.srcSide = 64;
        AndroidWave3ImageLoader loader = new AndroidWave3ImageLoader(new Context(), 2L);
        try {
            AlienImageLruCache.Key k = new AlienImageLruCache.Key("bundle://med1_dbl", 64, loader.getPolicyGeneration());
            CountDownLatch ent = new CountDownLatch(1);
            CountDownLatch gate = new CountDownLatch(1);
            Resources.entered.put("med1_dbl", ent);
            Resources.gates.put("med1_dbl", gate);
            List<String> got = Collections.synchronizedList(new ArrayList<String>());

            check(loader.enqueuePostCommit(1L, 1L, 111L, loader.nextRequestGen(), k, cb(got, loader, true)), "e1");
            check(ent.await(5, TimeUnit.SECONDS), "worker entered");
            loader.cancelInFlightOnly(k);
            check(loader.enqueuePostCommit(1L, 1L, 112L, loader.nextRequestGen(), k, cb(got, loader, true)), "e2");
            loader.cancelInFlightOnly(k);
            gate.countDown();
            settle(loader);

            AlienImageLruCache.Snapshot s = snap(loader);
            check(got.isEmpty(), "double-cancelled key publishes no callbacks, got=" + got);
            check(s.cachedEntries == 0 && s.activeJobs == 0 && s.queuedWaiting == 0
                    && s.totalReservations == 1 && s.totalReleases == 1,
                "double-cancelled reservation released exactly once");
        } finally {
            verifyTeardownExact(loader, "testMed1DoubleCancel");
        }
    }

    /* 3. Shared live in-flight waiters both publish from one decode. */
    private static void testSharedInFlightWaiters() throws Exception {
        Resources.reset();
        BitmapFactory.srcSide = 64;
        AndroidWave3ImageLoader loader = new AndroidWave3ImageLoader(new Context(), 3L);
        try {
            AlienImageLruCache.Key k = new AlienImageLruCache.Key("bundle://shared_b", 64, loader.getPolicyGeneration());
            CountDownLatch ent = new CountDownLatch(1);
            CountDownLatch gate = new CountDownLatch(1);
            Resources.entered.put("shared_b", ent);
            Resources.gates.put("shared_b", gate);
            List<String> got = Collections.synchronizedList(new ArrayList<String>());

            check(loader.enqueuePostCommit(1L, 1L, 201L, loader.nextRequestGen(), k, cb(got, loader, true)), "e1");
            check(ent.await(5, TimeUnit.SECONDS), "worker entered");
            check(loader.enqueuePostCommit(1L, 1L, 202L, loader.nextRequestGen(), k, cb(got, loader, true)), "e2");
            gate.countDown();
            settle(loader);

            check(got.contains("node201") && got.contains("node202") && got.size() == 2,
                "both live waiters published: " + got);
            check(Integer.valueOf(1).equals(Resources.opens.get("shared_b")), "single decode shared");
        } finally {
            verifyTeardownExact(loader, "testSharedInFlightWaiters");
        }
    }

    /* 4. MED-2: 4 pinned 1024px (16 MiB) + 5th waiting -> unpinOnly drains waiting queue immediately. */
    private static void testMed2UnpinDrainsWaitingQueue() throws Exception {
        Resources.reset();
        BitmapFactory.srcSide = 1024;
        AndroidWave3ImageLoader loader = new AndroidWave3ImageLoader(new Context(), 4L);
        try {
            List<String> got = Collections.synchronizedList(new ArrayList<String>());
            AlienImageLruCache.Key[] ks = new AlienImageLruCache.Key[6];
            for (int i = 1; i <= 4; i++) {
                ks[i] = new AlienImageLruCache.Key("bundle://big_" + i, 1024, loader.getPolicyGeneration());
                loader.enqueuePostCommit(1L, 1L, 300L + i, loader.nextRequestGen(), ks[i], cb(got, loader, true));
            }
            settle(loader);
            AlienImageLruCache.Snapshot s4 = snap(loader);
            check(s4.cachedEntries == 4 && s4.decodedBytesUsed == AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES
                    && s4.activeJobs == 0 && s4.queuedWaiting == 0 && got.size() == 4,
                "4 pinned 1024px fill exact 16 MiB budget");

            ks[5] = new AlienImageLruCache.Key("bundle://big_5", 1024, loader.getPolicyGeneration());
            boolean e5 = loader.enqueuePostCommit(1L, 1L, 305L, loader.nextRequestGen(), ks[5], cb(got, loader, true));
            settle(loader);
            check(!e5 && snap(loader).queuedWaiting == 1 && !got.contains("node305"),
                "5th 1024px waits while all 16 MiB is pinned");

            loader.unpinOnly(ks[1]);
            settle(loader);
            AlienImageLruCache.Snapshot s5 = snap(loader);
            check(got.contains("node305"), "MED-2: unpinOnly immediately admits waiting big_5 (node305)");
            check(s5.cachedEntries == 4 && s5.activeJobs == 0 && s5.queuedWaiting == 0
                    && s5.decodedBytesUsed == AlienImageLruCache.MAX_DECODED_PIXEL_BUDGET_BYTES,
                "MED-2: steady 16 MiB budget after admitting big_5");
        } finally {
            verifyTeardownExact(loader, "testMed2UnpinDrainsWaitingQueue");
        }
    }

    /* 5. MED-2 FIFO priority + cancel-head drain + waiting-to-publish pin protection. */
    private static void testMed2FifoAndCancelHeadAndPublishPin() throws Exception {
        Resources.reset();
        AndroidWave3ImageLoader loader = new AndroidWave3ImageLoader(new Context(), 5L);
        try {
            List<String> got = Collections.synchronizedList(new ArrayList<String>());
            /* Fill 13 MiB: three 1024px (12 MiB) + one 512px (1 MiB) -> 3 MiB free. */
            BitmapFactory.srcSide = 1024;
            AlienImageLruCache.Key[] bigs = new AlienImageLruCache.Key[4];
            for (int i = 1; i <= 3; i++) {
                bigs[i] = new AlienImageLruCache.Key("bundle://fifo_b" + i, 1024, loader.getPolicyGeneration());
                loader.enqueuePostCommit(1L, 1L, 400L + i, loader.nextRequestGen(), bigs[i], cb(got, loader, true));
            }
            settle(loader);
            BitmapFactory.srcSide = 512;
            AlienImageLruCache.Key med = new AlienImageLruCache.Key("bundle://fifo_med", 512, loader.getPolicyGeneration());
            loader.enqueuePostCommit(1L, 1L, 404L, loader.nextRequestGen(), med, cb(got, loader, true));
            settle(loader);
            check(snap(loader).decodedBytesUsed == 13L * 1024L * 1024L, "13 MiB pinned, 3 MiB free");

            /* Queue big_wait (4 MiB -> cannot fit in 3 MiB), then small_wait (16 KiB -> fits in 3 MiB, MUST wait!). */
            BitmapFactory.srcSide = 1024;
            AlienImageLruCache.Key bigWait = new AlienImageLruCache.Key("bundle://fifo_wait_big", 1024, loader.getPolicyGeneration());
            boolean eb = loader.enqueuePostCommit(1L, 1L, 405L, loader.nextRequestGen(), bigWait, cb(got, loader, true));
            check(!eb && snap(loader).queuedWaiting == 1, "bigWait queued behind 13 MiB pinned");

            BitmapFactory.srcSide = 64;
            AlienImageLruCache.Key smallWait = new AlienImageLruCache.Key("bundle://fifo_wait_sm", 64, loader.getPolicyGeneration());
            boolean es = loader.enqueuePostCommit(1L, 1L, 406L, loader.nextRequestGen(), smallWait, cb(got, loader, true));
            settle(loader);
            check(!es && snap(loader).queuedWaiting == 2 && !got.contains("node406"),
                "MED-2 FIFO: newer small request must NOT jump ahead of older waiting big request");

            /* Cancelling head waiter bigWait must immediately admit smallWait! */
            loader.cancelInFlightOnly(bigWait);
            settle(loader);
            check(got.contains("node406") && snap(loader).queuedWaiting == 0,
                "MED-2 cancel-head: cancelling bigWait immediately admits smallWait");

            /* Unpin smallWait and med (freeing >4 MiB), then verify waiting-to-publish pin protection:
             * fill back to 12 MiB pinned, run big4 (4 MiB) with callback that does NOT pin (stale fence)
             * while big5 (4 MiB) waits; before drainMain(), big5 must stay waiting; after drainMain(),
             * big4's publish pin drops and big5 is immediately admitted! */
            loader.unpinOnly(smallWait);
            loader.unpinOnly(med);
            settle(loader);

            BitmapFactory.srcSide = 1024;
            AlienImageLruCache.Key big4 = new AlienImageLruCache.Key("bundle://pubpin_4", 1024, loader.getPolicyGeneration());
            AlienImageLruCache.Key big5 = new AlienImageLruCache.Key("bundle://pubpin_5", 1024, loader.getPolicyGeneration());
            CountDownLatch ent4 = new CountDownLatch(1);
            CountDownLatch gate4 = new CountDownLatch(1);
            Resources.entered.put("pubpin_4", ent4);
            Resources.gates.put("pubpin_4", gate4);

            check(loader.enqueuePostCommit(1L, 1L, 414L, loader.nextRequestGen(), big4, cb(got, loader, false)), "start big4");
            check(ent4.await(5, TimeUnit.SECONDS), "big4 decoding");
            boolean e5 = loader.enqueuePostCommit(1L, 1L, 415L, loader.nextRequestGen(), big5, cb(got, loader, true));
            check(!e5 && snap(loader).queuedWaiting == 1, "big5 waiting while big4 holds last 4 MiB");

            /* Release big4 worker without draining mainHandler yet: publish pin must protect big4 from eviction! */
            gate4.countDown();
            for (int i = 0; i < 400; i++) {
                if (snap(loader).activeJobs == 0) break;
                Thread.sleep(5);
            }
            check(snap(loader).queuedWaiting == 1 && !loader.getCache().isInFlight(big5),
                "waiting-to-publish pin prevents big5 from evicting big4 before main-thread publication");

            /* Now drain mainHandler: node414 drops big4 without pinning -> finally unpinOnly admits big5! */
            settle(loader);
            check(got.contains("node414") && got.contains("node415") && snap(loader).queuedWaiting == 0,
                "dropping waiting-to-publish pin immediately drains waiting big5");

            /* MED-2 purge drain: bump policyGen to 2 while 4 policyGen=1 entries are pinned (16 MiB),
             * queue a policyGen=2 waiter, unpin one old entry on cache, then purgeIncompatiblePolicyAndDrain()
             * must drop the stale unpinned entry and immediately admit the policyGen=2 waiter! */
            Set<String> hosts = new HashSet<String>();
            hosts.add("cdn.example.com");
            loader.setHttpsAllowlist(hosts, Collections.<String>emptySet());
            check(loader.getPolicyGeneration() == 2L, "allowlist update advances policyGen");

            /* Currently bigs[1..3] (12 MiB) + big5 (4 MiB) = 16 MiB pinned at policyGen=1. */
            AlienImageLruCache.Key p2Wait = new AlienImageLruCache.Key(
                "bundle://purge_p2", 1024, loader.getPolicyGeneration());
            boolean ep2 = loader.enqueuePostCommit(1L, 1L, 420L, loader.nextRequestGen(), p2Wait, cb(got, loader, true));
            settle(loader);
            check(!ep2 && snap(loader).queuedWaiting == 1 && !got.contains("node420"),
                "policyGen=2 image waits while 16 MiB of policyGen=1 entries remain pinned");

            /* Unpin bigs[1] directly on cache (bypassing loader unpinOnly) so purge must be the sole drain trigger. */
            synchronized (loader.getCache()) {
                loader.getCache().unpin(bigs[1]);
            }
            loader.purgeIncompatiblePolicyAndDrain();
            settle(loader);
            check(got.contains("node420") && snap(loader).queuedWaiting == 0,
                "MED-2 purge drain: purgeIncompatiblePolicyAndDrain frees stale entry and immediately admits waiting policyGen=2 request");
        } finally {
            verifyTeardownExact(loader, "testMed2FifoAndCancelHeadAndPublishPin");
        }
    }

    /* 6. TextMeasureCache: identity fast-path, value hit, field isolation, 4-way eviction & clear(). */
    private static void testTextMeasureCache() {
        TextMeasureCache cache = new TextMeasureCache();
        String s1 = new String("AlienTouch 120 Hz");
        String s2 = new String("AlienTouch 120 Hz");
        int h1 = TextMeasureCache.hash(1, (224 << 1) | 1, 6400, 2, s1);
        check(cache.get(h1, 1, (224 << 1) | 1, 6400, 2, s1) == null, "empty cache miss");
        com.alien.touch.AlienViewBackend.MeasuredSize m1 =
            new com.alien.touch.AlienViewBackend.MeasuredSize(1280, 320);
        cache.put(h1, 1, (224 << 1) | 1, 6400, 2, s1, m1);
        check(cache.get(h1, 1, (224 << 1) | 1, 6400, 2, s1) == m1, "identity fast-path hit");
        check(cache.get(h1, 1, (224 << 1) | 1, 6400, 2, s2) == m1, "equal-string value hit");
        check(cache.get(TextMeasureCache.hash(2, (224 << 1) | 1, 6400, 2, s1), 2, (224 << 1) | 1, 6400, 2, s1) == null,
            "fontId isolation");
        check(cache.get(TextMeasureCache.hash(1, (224 << 1), 6400, 2, s1), 1, (224 << 1), 6400, 2, s1) == null,
            "bold weight isolation");
        check(cache.get(TextMeasureCache.hash(1, (224 << 1) | 1, 3200, 2, s1), 1, (224 << 1) | 1, 3200, 2, s1) == null,
            "maxWidth isolation");
        check(cache.get(TextMeasureCache.hash(1, (224 << 1) | 1, 6400, 1, s1), 1, (224 << 1) | 1, 6400, 1, s1) == null,
            "maxLines isolation");
        /* Force 5 distinct entries into the same bucket (fixed hash bucket 7) to test 4-way round-robin eviction. */
        for (int k = 0; k < 5; k++) {
            cache.put(7, 1, 448, 6400, 1, "row_" + k,
                new com.alien.touch.AlienViewBackend.MeasuredSize(100 + k, 200));
        }
        check(cache.get(7, 1, 448, 6400, 1, "row_0") == null, "4-way round-robin evicts oldest slot");
        for (int k = 1; k < 5; k++) {
            com.alien.touch.AlienViewBackend.MeasuredSize mk = cache.get(7, 1, 448, 6400, 1, "row_" + k);
            check(mk != null && mk.wQ4 == 100 + k && mk.hQ4 == 200, "4-way retains newest 4 entries");
        }
        cache.clear();
        check(cache.get(h1, 1, (224 << 1) | 1, 6400, 2, s1) == null, "clear() evicts all entries");
        check(cache.get(7, 1, 448, 6400, 1, "row_4") == null, "clear() resets bucket entries");

        /* Single-line LTR fast-measure range boundaries (ASCII + Latin-1/Ext-A/B + General Punctuation). */
        check(TextMeasureCache.isSimpleSingleLineLtr(""), "empty string admitted");
        check(TextMeasureCache.isSimpleSingleLineLtr(" ~"), "ASCII 0x20..0x7E bounds admitted");
        check(TextMeasureCache.isSimpleSingleLineLtr("3m \u00B7 42 likes \u2014 caf\u00E9 \u0153uvre\u2026"),
            "Latin-1 middle dot, em dash, accented Latin & ellipsis admitted");
        check(TextMeasureCache.isSimpleSingleLineLtr("\u00A0\u00AC\u00AE\u024F\u2010\u2027"),
            "exact upper/lower Latin & General Punctuation bounds admitted");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\nb"), "newline rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\tb"), "tab rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u001Fb"), "C0 0x1F rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u007Fb"), "DEL 0x7F rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u0085b"), "C1 NEL 0x85 rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u009Fb"), "C1 0x9F rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u00ADb"), "soft hyphen 0x00AD rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u0250b"), "IPA 0x0250 rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("e\u0301"), "combining accent 0x0301 rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("\u05D0"), "RTL Hebrew rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u200Fb"), "RLM 0x200F rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u2028b"), "line separator U+2028 rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u2029b"), "paragraph separator U+2029 rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("a\u202Eb"), "bidi RLO U+202E rejected");
        check(!TextMeasureCache.isSimpleSingleLineLtr("\uD83D\uDE80"), "surrogate/emoji rejected");
    }

    public static void main(String[] args) throws Exception {
        testMed1CancelAndRerequest();
        testMed1DoubleCancel();
        testSharedInFlightWaiters();
        testMed2UnpinDrainsWaitingQueue();
        testMed2FifoAndCancelHeadAndPublishPin();
        testTextMeasureCache();
        System.out.println("[PASS] AndroidWave3ImageLoaderTest: MED-1/MED-2 + TextMeasureCache 4-way/identity/clear/LTR");
    }
}
