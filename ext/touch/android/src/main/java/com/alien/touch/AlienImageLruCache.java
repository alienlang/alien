package com.alien.touch;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;

/**
 * Bounded Wave 3 image LRU cache and work-queue manager (2 worker jobs, 64 queued,
 * 64 decoded slots, 16 MiB decoded budget, 8 MiB encoded cap, 4 MiB per-request, 4096 px max axis).
 * Byte budgets, pins, LRU access order, eviction, job accounting and the generation-ordered waiting queue live in a
 * long[] ledger driven by the Typed Alien-S leaf am_and_s_img (am_android_leaf_s.aln); Java only maps each Key to
 * its ledger slot and holds the decoded payloads.
 */
public final class AlienImageLruCache {

    public static final int  MAX_WORKER_JOBS                = 2;
    public static final int  MAX_QUEUED_REQUESTS            = 64;
    public static final int  MAX_CACHE_ENTRIES              = 64;
    public static final long MAX_ENCODED_INPUT_BYTES        = 8L * 1024L * 1024L;
    public static final int  MAX_ENCODED_PER_REQUEST        = 4 * 1024 * 1024;
    public static final long MAX_DECODED_PIXEL_BUDGET_BYTES = 16L * 1024L * 1024L;
    public static final int  MAX_SOURCE_AXIS_PX             = 4096;
    public static final long MAX_SOURCE_PIXELS              = 16L * 1024L * 1024L;
    public static final int  MAX_DECODE_LONG_SIDE           = 1024;

    public static final int IMAGE_FIT_CONTAIN = 0;
    public static final int IMAGE_FIT_COVER   = 1;
    public static final int IMAGE_FIT_STRETCH = 2;

    public static final class Key {
        public final String canonicalSource;
        public final int targetLongSide;
        public final long policyGeneration;

        public Key(String canonicalSource, int targetLongSide, long policyGeneration) {
            this.canonicalSource = canonicalSource;
            this.targetLongSide = targetLongSide;
            this.policyGeneration = policyGeneration;
        }

        @Override public int hashCode() {
            int h = (canonicalSource == null) ? 0 : canonicalSource.hashCode();
            return (h * 31 + targetLongSide) * 31 + (int) (policyGeneration ^ (policyGeneration >>> 32));
        }

        @Override public boolean equals(Object o) {
            if (!(o instanceof Key)) return false;
            Key k = (Key) o;
            return targetLongSide == k.targetLongSide && policyGeneration == k.policyGeneration
                && ((canonicalSource == null) ? k.canonicalSource == null : canonicalSource.equals(k.canonicalSource));
        }

        @Override public String toString() { return "Key(" + canonicalSource + "," + targetLongSide + "," + policyGeneration + ")"; }
    }

    /** Decoded cache entry; its pins and LRU access order live in the ledger. */
    public static final class Entry {
        public final Key key;
        public final long pixelBytes;
        public final Object payload;

        Entry(Key key, long pixelBytes, Object payload) {
            this.key = key; this.pixelBytes = pixelBytes; this.payload = payload;
        }
    }

    public static final class DrawRect {
        public final long dxQ4, dyQ4, dwQ4, dhQ4;
        public DrawRect(long dxQ4, long dyQ4, long dwQ4, long dhQ4) { this.dxQ4 = dxQ4; this.dyQ4 = dyQ4; this.dwQ4 = dwQ4; this.dhQ4 = dhQ4; }
        public boolean isEmpty() { return dwQ4 <= 0L || dhQ4 <= 0L; }
    }

    public static final class Snapshot {
        public final int cachedEntries, activeJobs, queuedWaiting;
        public final long decodedBytesUsed, encodedBytesReserved, totalReservations, totalReleases;
        public final boolean tornDown;
        public final List<Key> lruOldestFirst;

        public Snapshot(int cachedEntries, long decodedBytesUsed, long encodedBytesReserved, int activeJobs, int queuedWaiting,
                        long totalReservations, long totalReleases, boolean tornDown, List<Key> lruOldestFirst) {
            this.cachedEntries = cachedEntries; this.decodedBytesUsed = decodedBytesUsed;
            this.encodedBytesReserved = encodedBytesReserved; this.activeJobs = activeJobs;
            this.queuedWaiting = queuedWaiting; this.totalReservations = totalReservations;
            this.totalReleases = totalReleases; this.tornDown = tornDown; this.lruOldestFirst = lruOldestFirst;
        }
    }

    /* am_and_s_img ops and ledger layout (header words, waiting queue at word 16, report list at word 80, then
     * SLOTS records of REC words [roles, cached bytes, ..., LRU prev, LRU next]); see am_android_leaf_s.aln. */
    static final int IMG_ALLOC = 0, IMG_RESERVE = 1, IMG_RELEASE = 2, IMG_TOUCH = 3, IMG_PIN = 4, IMG_CANCEL = 5;
    static final int IMG_DROP = 6, IMG_ENQUEUE = 7, IMG_UNWAIT = 8, IMG_PURGE = 9, IMG_TEARDOWN = 10, IMG_LRU = 11;
    private static final int SLOTS = 130, REC = 11, REC0 = 210, WAITQ = 16, REPORT = 80;
    private static final long CACHED = 1L, IN_FLIGHT = 2L, WAITING = 8L;

    private final long[] led = new long[REC0 + SLOTS * REC];
    private final HashMap<Key, Integer> slots = new HashMap<Key, Integer>();
    private final Key[] keys = new Key[SLOTS];
    private final Entry[] entries = new Entry[SLOTS];
    private long nextRequestGeneration = 1L;

    /** Run ledger op on slot s, then drop the entry / key identity of every slot the leaf reported. */
    private long run(int op, int s, long a, long b, long c) {
        long r = AlienJniBridge.leafCall(AlienJniBridge.LEAF_IMG, null, 0, 0, led, null, op, s, a, b, c, 0L);
        if (r < 0L) throw new IllegalStateException("image ledger op " + op + " rejected");
        for (int i = 0, n = (int) led[10]; i < n; i++) {
            int d = (int) led[REPORT + i];
            long roles = led[REC0 + d * REC];
            if ((roles & CACHED) == 0L) entries[d] = null;
            if (roles == 0L && keys[d] != null) { slots.remove(keys[d]); keys[d] = null; }
        }
        return r;
    }

    private int slot(Key key) {
        Integer s = (key != null) ? slots.get(key) : null;
        return (s != null) ? s.intValue() : -1;
    }

    /** RESERVE / ENQUEUE claim a fresh ledger slot for an unknown key; its mapping is rolled back whenever op leaves
     *  that slot role-free, including when run() throws, so a failed call never poisons the slot. */
    private boolean ok(int op, Key key, long a, long b, long c) {
        int s = slot(key);
        boolean claim = s < 0 && key != null && (op == IMG_RESERVE || op == IMG_ENQUEUE);
        if (!claim) return s >= 0 && run(op, s, a, b, c) == 1L;
        s = (int) run(IMG_ALLOC, 0, key.policyGeneration, 0L, 0L) - 1;
        if (s < 0 || keys[s] != null) return false;
        slots.put(key, s);
        keys[s] = key;
        try {
            return run(op, s, a, b, c) == 1L;
        } finally {
            if (led[REC0 + s * REC] == 0L && keys[s] == key) { slots.remove(key); keys[s] = null; }
        }
    }

    private boolean has(Key key, long role) {
        int s = slot(key);
        return s >= 0 && (led[REC0 + s * REC] & role) != 0L;
    }

    /* Decode-size, source-size and draw-rect math: am_and_s_img_side / am_and_s_img_src_ok / am_and_s_draw_rect. */
    public static int targetLongSide(int frameWQ4, int frameHQ4, int scaleQ4) {
        return (int) AlienJniBridge.leaf(AlienJniBridge.LEAF_IMG_SIDE, frameWQ4, frameHQ4, scaleQ4, 0L, 0L, 0L, 0L);
    }

    public static int targetLongSideForSource(int frameWQ4, int frameHQ4, int scaleQ4, int srcWidthPx, int srcHeightPx) {
        return (int) AlienJniBridge.leaf(AlienJniBridge.LEAF_IMG_SIDE, frameWQ4, frameHQ4, scaleQ4, srcWidthPx,
            srcHeightPx, 1L, 0L);
    }

    public static DrawRect computeDrawRect(int frameWQ4, int frameHQ4, int imgW, int imgH, int fit) {
        long[] r = new long[4];
        AlienJniBridge.leafCall(AlienJniBridge.LEAF_DRAW_RECT, null, 0, 0, r, null, frameWQ4, frameHQ4, imgW, imgH,
            fit, 0L);
        return new DrawRect(r[0], r[1], r[2], r[3]);
    }

    public static boolean isAcceptableSourceSize(int widthPx, int heightPx) {
        return AlienJniBridge.leaf(AlienJniBridge.LEAF_IMG_SRC_OK, widthPx, heightPx) != 0L;
    }

    public static long rgba8Bytes(int wPx, int hPx) { return (wPx <= 0 || hPx <= 0) ? 0L : 4L * (long) wPx * (long) hPx; }
    public long nextRequestGeneration()             { return nextRequestGeneration++; }
    public boolean isInFlight(Key key)              { return has(key, IN_FLIGHT); }
    public boolean isWaiting(Key key)               { return has(key, WAITING); }
    public boolean isTornDown()                     { return led[6] != 0L; }
    public Key peekWaiting()                        { return (led[9] == 0L) ? null : keys[(int) led[WAITQ]]; }

    public Key dequeueWaiting() {
        Key head = peekWaiting();
        if (head != null) run(IMG_UNWAIT, (int) led[WAITQ], 0L, 0L, 0L);
        return head;
    }

    public Entry getCached(Key key) {
        int s = slot(key);
        return (s >= 0 && run(IMG_TOUCH, s, 0L, 0L, 0L) == 1L) ? entries[s] : null;
    }

    public boolean reserveInFlight(Key key, long pixelBytes, int encodedBytes) {
        return reserveInFlight(key, pixelBytes, encodedBytes, nextRequestGeneration++);
    }

    /* Every reserveInFlight pairs with exactly one releaseInFlight (totalReservations == totalReleases at quiescence). */
    public boolean reserveInFlight(Key key, long pixelBytes, int encodedBytes, long requestGen) {
        return ok(IMG_RESERVE, key, pixelBytes, encodedBytes, requestGen);
    }

    /* Cancel marks the job cancelled without freeing pixel storage until worker releaseInFlight. */
    public boolean cancelInFlight(Key key)                      { return ok(IMG_CANCEL, key, 1L, 0L, 0L); }
    public boolean uncancelInFlight(Key key, long requestGen)   { return ok(IMG_CANCEL, key, 0L, requestGen, 0L); }

    public boolean releaseInFlight(Key key, int ignoredEncodedBytes, boolean commitToCache) {
        return releaseInFlight(key, commitToCache, null);
    }

    public boolean releaseInFlight(Key key, boolean commitToCache, Object decodedPayload) {
        int s = slot(key);
        Entry old = (s >= 0) ? entries[s] : null;
        if (s < 0 || run(IMG_RELEASE, s, commitToCache ? 1L : 0L, 0L, 0L) != 1L) return false;
        entries[s] = new Entry(key, led[REC0 + s * REC + 1],
            (decodedPayload != null || old == null) ? decodedPayload : old.payload);
        return true;
    }

    public boolean enqueueWaiting(Key key)                  { return enqueueWaiting(key, nextRequestGeneration++); }
    public boolean enqueueWaiting(Key key, long requestGen) { return ok(IMG_ENQUEUE, key, requestGen, 0L, 0L); }
    public boolean removeWaiting(Key key)                   { return ok(IMG_UNWAIT, key, 0L, 0L, 0L); }
    public boolean pin(Key key)                             { return ok(IMG_PIN, key, 1L, 0L, 0L); }
    public void unpin(Key key)                              { ok(IMG_PIN, key, 0L, 0L, 0L); }
    public boolean releaseCacheEntry(Key key)               { return ok(IMG_DROP, key, 0L, 0L, 0L); }
    public int purgeIncompatiblePolicy(long keepPolicyGen)  { return (int) run(IMG_PURGE, 0, keepPolicyGen, 0L, 0L); }
    public int tearDown()                                   { return (int) run(IMG_TEARDOWN, 0, 0L, 0L, 0L); }

    public Snapshot snapshot() {
        int n = (int) run(IMG_LRU, 0, 0L, 0L, 0L);
        ArrayList<Key> ordered = new ArrayList<Key>(n);
        for (int i = 0; i < n; i++) ordered.add(keys[(int) led[REPORT + i]]);
        return new Snapshot((int) led[7], led[0], led[1], (int) led[5], (int) led[9], led[3], led[4], isTornDown(),
            ordered);
    }
}
