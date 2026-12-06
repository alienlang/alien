package com.alien.mobile;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Pure bounded Wave 3 image LRU cache and work-queue manager implementing the
 * exact admission, eviction, draw-geometry, and reservation accounting from
 * docs/EXP-MOBILE-WAVE3.md section A.5.1:
 *
 * <ul>
 *   <li>At most 2 worker jobs, 64 queued distinct requests (shared with
 *       placeholders), 64 total decoded slots (ready + pinned + in-flight),
 *       16 MiB decoded-pixel budget, 8 MiB encoded-input cap, 4 MiB per-request
 *       encoded cap, 4096 px max source axis, and 16,777,216 max source pixels.</li>
 *   <li>Cache keys are exact {@code (canonicalSource, targetLongSide, policyGeneration)}.
 *       Unpinned entries evict in monotonic oldest-access order.</li>
 *   <li>Cancelling a running in-flight job marks it cancelled without freeing
 *       pixel storage the worker can still write; storage is released exactly
 *       once on worker completion or instance teardown.</li>
 *   <li>Every reservation is released exactly once: after {@link #tearDown()},
 *       {@code totalReservations == totalReleases} always holds.</li>
 * </ul>
 *
 * Pure JVM with zero Android SDK dependencies.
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
        public final int    targetLongSide;
        public final long   policyGeneration;

        public Key(String canonicalSource, int targetLongSide, long policyGeneration) {
            this.canonicalSource = canonicalSource;
            this.targetLongSide = targetLongSide;
            this.policyGeneration = policyGeneration;
        }

        @Override public int hashCode() {
            int h = (canonicalSource == null) ? 0 : canonicalSource.hashCode();
            h = h * 31 + targetLongSide;
            h = h * 31 + (int) (policyGeneration ^ (policyGeneration >>> 32));
            return h;
        }

        @Override public boolean equals(Object o) {
            if (!(o instanceof Key)) return false;
            Key k = (Key) o;
            return targetLongSide == k.targetLongSide
                && policyGeneration == k.policyGeneration
                && ((canonicalSource == null)
                    ? k.canonicalSource == null
                    : canonicalSource.equals(k.canonicalSource));
        }

        @Override public String toString() {
            return "Key(" + canonicalSource + "," + targetLongSide + "," + policyGeneration + ")";
        }
    }

    public static final class Entry {
        public final Key key;
        public final long pixelBytes;
        public int pinCount;
        public long accessOrder;
        public Object payload;

        Entry(Key key, long pixelBytes, long accessOrder, Object payload) {
            this.key = key;
            this.pixelBytes = pixelBytes;
            this.accessOrder = accessOrder;
            this.payload = payload;
        }
    }

    private static final class InFlightJob {
        final Key key;
        final long pixelBytes;
        final int encodedBytes;
        long requestGeneration;
        boolean cancelled;

        InFlightJob(Key key, long pixelBytes, int encodedBytes, long requestGeneration) {
            this.key = key;
            this.pixelBytes = pixelBytes;
            this.encodedBytes = encodedBytes;
            this.requestGeneration = requestGeneration;
        }
    }

    public static final class WaitingRequest {
        public final Key key;
        public final long requestGeneration;

        WaitingRequest(Key key, long requestGeneration) {
            this.key = key;
            this.requestGeneration = requestGeneration;
        }
    }

    /** Host draw geometry inside frame (W, H) in exact i64 q4 coordinates. */
    public static final class DrawRect {
        public final long dxQ4;
        public final long dyQ4;
        public final long dwQ4;
        public final long dhQ4;

        public DrawRect(long dxQ4, long dyQ4, long dwQ4, long dhQ4) {
            this.dxQ4 = dxQ4;
            this.dyQ4 = dyQ4;
            this.dwQ4 = dwQ4;
            this.dhQ4 = dhQ4;
        }

        public boolean isEmpty() {
            return dwQ4 <= 0L || dhQ4 <= 0L;
        }
    }

    /** Snapshot for diagnostics and deterministic tests. */
    public static final class Snapshot {
        public final int cachedEntries;
        public final long decodedBytesUsed;
        public final long encodedBytesReserved;
        public final int activeJobs;
        public final int queuedWaiting;
        public final long totalReservations;
        public final long totalReleases;
        public final boolean tornDown;
        public final List<Key> lruOldestFirst;

        public Snapshot(int cachedEntries, long decodedBytesUsed, long encodedBytesReserved,
                        int activeJobs, int queuedWaiting,
                        long totalReservations, long totalReleases, boolean tornDown,
                        List<Key> lruOldestFirst) {
            this.cachedEntries = cachedEntries;
            this.decodedBytesUsed = decodedBytesUsed;
            this.encodedBytesReserved = encodedBytesReserved;
            this.activeJobs = activeJobs;
            this.queuedWaiting = queuedWaiting;
            this.totalReservations = totalReservations;
            this.totalReleases = totalReleases;
            this.tornDown = tornDown;
            this.lruOldestFirst = lruOldestFirst;
        }
    }

    private final LinkedHashMap<Key, Entry> cache = new LinkedHashMap<Key, Entry>(16, 0.75f, true);
    private final HashMap<Key, InFlightJob> inFlight = new HashMap<Key, InFlightJob>();
    private final ArrayList<WaitingRequest> waitingQueue = new ArrayList<WaitingRequest>();
    private long decodedBytesUsed;
    private long encodedBytesReserved;
    private int activeJobs;
    private long nextAccessOrder = 1L;
    private long nextRequestGeneration = 1L;
    private long totalReservations;
    private long totalReleases;
    private boolean tornDown;

    /**
     * Target decode long side from frame dimensions (W, H) in q4 and display
     * scale in q4: {@code min(1024, max(1, ceil(max(W,H) * scale_q4 / 256)))}.
     * Zero-size frames return 0 (do not enqueue).
     */
    public static int targetLongSide(int frameWQ4, int frameHQ4, int scaleQ4) {
        if (frameWQ4 <= 0 || frameHQ4 <= 0) return 0;
        int sq = AlienInsetsTracker.clampScaleQ4(scaleQ4);
        long frameLongQ4 = Math.max((long) frameWQ4, (long) frameHQ4);
        long num = frameLongQ4 * (long) sq;
        long den = 256L;
        long ceilDiv = (num + den - 1L) / den;
        long bounded = Math.min((long) MAX_DECODE_LONG_SIDE, Math.max(1L, ceilDiv));
        return (int) bounded;
    }

    /**
     * Target decode long side bounded by source pixels (never upsample).
     */
    public static int targetLongSideForSource(int frameWQ4, int frameHQ4, int scaleQ4,
                                              int srcWidthPx, int srcHeightPx) {
        int desired = targetLongSide(frameWQ4, frameHQ4, scaleQ4);
        int srcLong = Math.max(srcWidthPx, srcHeightPx);
        if (desired <= 0 || srcLong <= 0) return 0;
        return Math.min(desired, srcLong);
    }

    /**
     * Compute exact i64 host draw geometry inside frame (frameWQ4, frameHQ4)
     * for positive decoded dimensions (imgW, imgH) and fit mode (0=contain,
     * 1=cover, 2=stretch), centered by mathematical floor of half difference.
     */
    public static DrawRect computeDrawRect(int frameWQ4, int frameHQ4, int imgW, int imgH, int fit) {
        if (frameWQ4 <= 0 || frameHQ4 <= 0 || imgW <= 0 || imgH <= 0) {
            return new DrawRect(0, 0, 0, 0);
        }
        long w = frameWQ4;
        long h = frameHQ4;
        long iw = imgW;
        long ih = imgH;
        long dw;
        long dh;
        if (fit == IMAGE_FIT_STRETCH) {
            dw = w;
            dh = h;
        } else if (fit == IMAGE_FIT_COVER) {
            if (w * ih <= h * iw) {
                dh = h;
                dw = (h * iw + ih - 1L) / ih;
            } else {
                dw = w;
                dh = (w * ih + iw - 1L) / iw;
            }
        } else {
            if (w * ih <= h * iw) {
                dw = w;
                dh = (w * ih) / iw;
            } else {
                dh = h;
                dw = (h * iw) / ih;
            }
        }
        if (dw <= 0L || dh <= 0L) {
            return new DrawRect(0, 0, 0, 0);
        }
        long dx = Math.floorDiv(w - dw, 2L);
        long dy = Math.floorDiv(h - dh, 2L);
        return new DrawRect(dx, dy, dw, dh);
    }

    /** Validate static PNG/JPEG source dimensions before decode output allocation. */
    public static boolean isAcceptableSourceSize(int widthPx, int heightPx) {
        if (widthPx <= 0 || heightPx <= 0) return false;
        if (widthPx > MAX_SOURCE_AXIS_PX || heightPx > MAX_SOURCE_AXIS_PX) return false;
        long area = (long) widthPx * (long) heightPx;
        return area <= MAX_SOURCE_PIXELS;
    }

    /** Decoded RGBA8 byte cost for {@code wPx * hPx} pixels. */
    public static long rgba8Bytes(int wPx, int hPx) {
        if (wPx <= 0 || hPx <= 0) return 0L;
        return 4L * (long) wPx * (long) hPx;
    }

    /** Allocate a strictly monotonic request generation for a new committed image request. */
    public long nextRequestGeneration() {
        return nextRequestGeneration++;
    }

    /** Look up a ready cached entry (refreshing LRU access order). */
    public Entry getCached(Key key) {
        if (tornDown || key == null) return null;
        Entry e = cache.get(key);
        if (e != null) {
            e.accessOrder = nextAccessOrder++;
        }
        return e;
    }

    public boolean isInFlight(Key key) {
        return key != null && inFlight.containsKey(key);
    }

    /**
     * Try to reserve pixel and encoded budgets for an in-flight decode of {@code key}.
     * Rejects duplicate in-flight keys, over-budget sizes, worker-cap overflow,
     * and post-teardown calls. Evicts unpinned LRU entries when needed.
     */
    public boolean reserveInFlight(Key key, long pixelBytes, int encodedBytes) {
        return reserveInFlight(key, pixelBytes, encodedBytes, nextRequestGeneration++);
    }

    public boolean reserveInFlight(Key key, long pixelBytes, int encodedBytes, long requestGen) {
        if (tornDown || key == null) return false;
        if (pixelBytes <= 0L || pixelBytes > MAX_DECODED_PIXEL_BUDGET_BYTES) return false;
        if (encodedBytes < 0 || encodedBytes > MAX_ENCODED_PER_REQUEST) return false;
        if (inFlight.containsKey(key)) return false;
        if (activeJobs >= MAX_WORKER_JOBS) return false;
        if (encodedBytesReserved + (long) encodedBytes > MAX_ENCODED_INPUT_BYTES) return false;
        if (!evictToFit(pixelBytes, true)) return false;
        inFlight.put(key, new InFlightJob(key, pixelBytes, encodedBytes, requestGen));
        decodedBytesUsed += pixelBytes;
        encodedBytesReserved += encodedBytes;
        activeJobs++;
        totalReservations++;
        return true;
    }

    /**
     * Mark a running in-flight job as cancelled without prematurely freeing its
     * pixel buffer (the worker may still write into it). The reservation is
     * released exactly once when the worker finishes via {@link #releaseInFlight}.
     */
    public boolean cancelInFlight(Key key) {
        InFlightJob job = (key != null) ? inFlight.get(key) : null;
        if (job == null) return false;
        job.cancelled = true;
        return true;
    }

    /**
     * Re-activate a cancelled in-flight job when a fresh live waiter attaches
     * before the running worker completes. Preserves the existing pixel and
     * encoded reservation (zero double-accounting) and advances requestGeneration.
     */
    public boolean uncancelInFlight(Key key, long requestGen) {
        if (tornDown || key == null) return false;
        InFlightJob job = inFlight.get(key);
        if (job == null) return false;
        job.cancelled = false;
        if (requestGen > job.requestGeneration) {
            job.requestGeneration = requestGen;
        }
        return true;
    }

    /**
     * Complete an in-flight job. When {@code commitToCache} is true and the job
     * was not cancelled, transfers its reserved decoded pixel bytes into a
     * resident cache entry (keeping totalReservations - totalReleases == live
     * buffers). Otherwise releases the pixel bytes immediately.
     */
    public boolean releaseInFlight(Key key, int ignoredEncodedBytes, boolean commitToCache) {
        return releaseInFlight(key, commitToCache, null);
    }

    public boolean releaseInFlight(Key key, boolean commitToCache, Object decodedPayload) {
        InFlightJob job = (key != null) ? inFlight.remove(key) : null;
        if (job == null) return false;
        if (activeJobs > 0) activeJobs--;
        encodedBytesReserved -= job.encodedBytes;
        if (encodedBytesReserved < 0L) encodedBytesReserved = 0L;

        if (commitToCache && !job.cancelled && !tornDown) {
            Entry existing = cache.get(key);
            if (existing == null) {
                cache.put(key, new Entry(key, job.pixelBytes, nextAccessOrder++, decodedPayload));
            } else {
                Entry replacement = new Entry(key, job.pixelBytes, nextAccessOrder++,
                    decodedPayload != null ? decodedPayload : existing.payload);
                replacement.pinCount = existing.pinCount;
                cache.put(key, replacement);
                decodedBytesUsed -= existing.pixelBytes;
                if (decodedBytesUsed < 0L) decodedBytesUsed = 0L;
                totalReleases++;
            }
            return true;
        }
        decodedBytesUsed -= job.pixelBytes;
        if (decodedBytesUsed < 0L) decodedBytesUsed = 0L;
        totalReleases++;
        return false;
    }

    /** Enqueue a distinct waiting descriptor (bounded at 64; drop-newest on overflow). */
    public boolean enqueueWaiting(Key key) {
        return enqueueWaiting(key, nextRequestGeneration++);
    }

    public boolean enqueueWaiting(Key key, long requestGen) {
        if (tornDown || key == null) return false;
        for (int i = 0; i < waitingQueue.size(); i++) {
            if (waitingQueue.get(i).key.equals(key)) {
                return true;
            }
        }
        if (waitingQueue.size() >= MAX_QUEUED_REQUESTS) return false;
        waitingQueue.add(new WaitingRequest(key, requestGen));
        waitingQueue.sort((a, b) -> Long.compare(a.requestGeneration, b.requestGeneration));
        return true;
    }

    public boolean removeWaiting(Key key) {
        if (key == null) return false;
        for (int i = 0; i < waitingQueue.size(); i++) {
            if (waitingQueue.get(i).key.equals(key)) {
                waitingQueue.remove(i);
                return true;
            }
        }
        return false;
    }

    public boolean isWaiting(Key key) {
        if (key == null) return false;
        for (int i = 0; i < waitingQueue.size(); i++) {
            if (waitingQueue.get(i).key.equals(key)) {
                return true;
            }
        }
        return false;
    }

    public Key peekWaiting() {
        return waitingQueue.isEmpty() ? null : waitingQueue.get(0).key;
    }

    public Key dequeueWaiting() {
        return waitingQueue.isEmpty() ? null : waitingQueue.remove(0).key;
    }

    /** Pin a resident entry so LRU eviction cannot remove it while displayed. */
    public boolean pin(Key key) {
        if (tornDown || key == null) return false;
        Entry e = cache.get(key);
        if (e == null) return false;
        e.pinCount++;
        e.accessOrder = nextAccessOrder++;
        return true;
    }

    public void unpin(Key key) {
        if (key == null) return;
        Entry e = cache.get(key);
        if (e != null && e.pinCount > 0) {
            e.pinCount--;
        }
    }

    /** Explicitly drop an unpinned cache entry. Returns true if removed. */
    public boolean releaseCacheEntry(Key key) {
        if (key == null) return false;
        Entry e = cache.get(key);
        if (e == null || e.pinCount > 0) return false;
        cache.remove(key);
        decodedBytesUsed -= e.pixelBytes;
        if (decodedBytesUsed < 0L) decodedBytesUsed = 0L;
        totalReleases++;
        return true;
    }

    /** Drop all unpinned entries and waiting requests not matching {@code keepPolicyGen} (e.g. reset/policy change). */
    public int purgeIncompatiblePolicy(long keepPolicyGen) {
        int removed = 0;
        ArrayList<Key> toRemove = new ArrayList<Key>();
        for (Entry e : cache.values()) {
            if (e.key.policyGeneration != keepPolicyGen && e.pinCount == 0) {
                toRemove.add(e.key);
            }
        }
        for (Key k : toRemove) {
            if (releaseCacheEntry(k)) removed++;
        }
        for (int i = waitingQueue.size() - 1; i >= 0; i--) {
            if (waitingQueue.get(i).key.policyGeneration != keepPolicyGen) {
                waitingQueue.remove(i);
            }
        }
        return removed;
    }

    private boolean evictToFit(long needBytes, boolean needSlot) {
        long available = MAX_DECODED_PIXEL_BUDGET_BYTES - decodedBytesUsed;
        int slotsUsed = cache.size() + inFlight.size();
        boolean bytesOk = available >= needBytes;
        boolean slotsOk = !needSlot || slotsUsed < MAX_CACHE_ENTRIES;
        if (bytesOk && slotsOk) {
            return true;
        }
        ArrayList<Entry> candidates = new ArrayList<Entry>();
        for (Entry e : cache.values()) {
            if (e.pinCount == 0) candidates.add(e);
        }
        candidates.sort((a, b) -> Long.compare(a.accessOrder, b.accessOrder));
        for (Entry e : candidates) {
            available = MAX_DECODED_PIXEL_BUDGET_BYTES - decodedBytesUsed;
            slotsUsed = cache.size() + inFlight.size();
            if (available >= needBytes && (!needSlot || slotsUsed < MAX_CACHE_ENTRIES)) {
                break;
            }
            cache.remove(e.key);
            decodedBytesUsed -= e.pixelBytes;
            if (decodedBytesUsed < 0L) decodedBytesUsed = 0L;
            totalReleases++;
        }
        available = MAX_DECODED_PIXEL_BUDGET_BYTES - decodedBytesUsed;
        slotsUsed = cache.size() + inFlight.size();
        return available >= needBytes && (!needSlot || slotsUsed < MAX_CACHE_ENTRIES);
    }

    /**
     * Permanently tear down all resident and in-flight reservations, releasing
     * every outstanding reservation exactly once. Returns count of released buffers.
     */
    public int tearDown() {
        if (tornDown) return 0;
        tornDown = true;
        int released = cache.size() + inFlight.size();
        totalReleases += released;
        cache.clear();
        inFlight.clear();
        waitingQueue.clear();
        decodedBytesUsed = 0L;
        encodedBytesReserved = 0L;
        activeJobs = 0;
        return released;
    }

    public boolean isTornDown() {
        return tornDown;
    }

    public Snapshot snapshot() {
        ArrayList<Entry> entries = new ArrayList<Entry>(cache.values());
        entries.sort((a, b) -> Long.compare(a.accessOrder, b.accessOrder));
        ArrayList<Key> ordered = new ArrayList<Key>(entries.size());
        for (Entry e : entries) ordered.add(e.key);
        return new Snapshot(cache.size(), decodedBytesUsed, encodedBytesReserved,
            activeJobs, waitingQueue.size(), totalReservations, totalReleases, tornDown, ordered);
    }
}
