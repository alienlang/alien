package com.alien.touch;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;

/**
 * Pure bounded Wave 3 image LRU cache and work-queue manager (2 worker jobs, 64 queued,
 * 64 decoded slots, 16 MiB decoded budget, 8 MiB encoded cap, 4 MiB per-request, 4096 px max axis).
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

    public static final class Entry {
        public final Key key;
        public final long pixelBytes;
        public int pinCount;
        public long accessOrder;
        public Object payload;

        Entry(Key key, long pixelBytes, long accessOrder, Object payload) {
            this.key = key; this.pixelBytes = pixelBytes; this.accessOrder = accessOrder; this.payload = payload;
        }
    }

    private static final class InFlightJob {
        final long pixelBytes;
        final int encodedBytes;
        long requestGeneration;
        boolean cancelled;

        InFlightJob(long pixelBytes, int encodedBytes, long requestGeneration) {
            this.pixelBytes = pixelBytes; this.encodedBytes = encodedBytes; this.requestGeneration = requestGeneration;
        }
    }

    public static final class WaitingRequest {
        public final Key key;
        public final long requestGeneration;
        WaitingRequest(Key key, long requestGeneration) { this.key = key; this.requestGeneration = requestGeneration; }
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

    private final LinkedHashMap<Key, Entry> cache = new LinkedHashMap<Key, Entry>(16, 0.75f, true);
    private final HashMap<Key, InFlightJob> inFlight = new HashMap<Key, InFlightJob>();
    private final ArrayList<WaitingRequest> waitingQueue = new ArrayList<WaitingRequest>();
    private long decodedBytesUsed, encodedBytesReserved, nextAccessOrder = 1L, nextRequestGeneration = 1L;
    private long totalReservations, totalReleases;
    private int activeJobs;
    private boolean tornDown;

    public static int targetLongSide(int frameWQ4, int frameHQ4, int scaleQ4) {
        if (frameWQ4 <= 0 || frameHQ4 <= 0) return 0;
        long num = Math.max((long) frameWQ4, (long) frameHQ4) * (long) AlienInsetsTracker.clampScaleQ4(scaleQ4);
        return (int) Math.min((long) MAX_DECODE_LONG_SIDE, Math.max(1L, (num + 255L) / 256L));
    }

    public static int targetLongSideForSource(int frameWQ4, int frameHQ4, int scaleQ4, int srcWidthPx, int srcHeightPx) {
        int desired = targetLongSide(frameWQ4, frameHQ4, scaleQ4), srcLong = Math.max(srcWidthPx, srcHeightPx);
        return (desired <= 0 || srcLong <= 0) ? 0 : Math.min(desired, srcLong);
    }

    public static DrawRect computeDrawRect(int frameWQ4, int frameHQ4, int imgW, int imgH, int fit) {
        if (frameWQ4 <= 0 || frameHQ4 <= 0 || imgW <= 0 || imgH <= 0) return new DrawRect(0, 0, 0, 0);
        long w = frameWQ4, h = frameHQ4, iw = imgW, ih = imgH, dw, dh;
        if (fit == IMAGE_FIT_STRETCH) {
            dw = w; dh = h;
        } else if (fit == IMAGE_FIT_COVER) {
            if (w * ih <= h * iw) { dh = h; dw = (h * iw + ih - 1L) / ih; }
            else                  { dw = w; dh = (w * ih + iw - 1L) / iw; }
        } else {
            if (w * ih <= h * iw) { dw = w; dh = (w * ih) / iw; }
            else                  { dh = h; dw = (h * iw) / ih; }
        }
        return (dw <= 0L || dh <= 0L) ? new DrawRect(0, 0, 0, 0)
            : new DrawRect(Math.floorDiv(w - dw, 2L), Math.floorDiv(h - dh, 2L), dw, dh);
    }

    public static boolean isAcceptableSourceSize(int widthPx, int heightPx) {
        return widthPx > 0 && heightPx > 0 && widthPx <= MAX_SOURCE_AXIS_PX && heightPx <= MAX_SOURCE_AXIS_PX
            && (long) widthPx * (long) heightPx <= MAX_SOURCE_PIXELS;
    }

    public static long rgba8Bytes(int wPx, int hPx) { return (wPx <= 0 || hPx <= 0) ? 0L : 4L * (long) wPx * (long) hPx; }
    public long nextRequestGeneration()             { return nextRequestGeneration++; }
    public boolean isInFlight(Key key)              { return key != null && inFlight.containsKey(key); }
    public boolean isTornDown()                     { return tornDown; }
    public Key peekWaiting()                        { return waitingQueue.isEmpty() ? null : waitingQueue.get(0).key; }
    public Key dequeueWaiting()                     { return waitingQueue.isEmpty() ? null : waitingQueue.remove(0).key; }

    public Entry getCached(Key key) {
        if (tornDown || key == null) return null;
        Entry e = cache.get(key);
        if (e != null) e.accessOrder = nextAccessOrder++;
        return e;
    }

    public boolean reserveInFlight(Key key, long pixelBytes, int encodedBytes) {
        return reserveInFlight(key, pixelBytes, encodedBytes, nextRequestGeneration++);
    }

    /* Every reserveInFlight pairs with exactly one releaseInFlight (totalReservations == totalReleases at quiescence). */
    public boolean reserveInFlight(Key key, long pixelBytes, int encodedBytes, long requestGen) {
        if (tornDown || key == null || pixelBytes <= 0L || pixelBytes > MAX_DECODED_PIXEL_BUDGET_BYTES
                || encodedBytes < 0 || encodedBytes > MAX_ENCODED_PER_REQUEST || inFlight.containsKey(key)
                || activeJobs >= MAX_WORKER_JOBS || encodedBytesReserved + (long) encodedBytes > MAX_ENCODED_INPUT_BYTES
                || !evictToFit(pixelBytes, true)) {
            return false;
        }
        inFlight.put(key, new InFlightJob(pixelBytes, encodedBytes, requestGen));
        decodedBytesUsed += pixelBytes;
        encodedBytesReserved += encodedBytes;
        activeJobs++;
        totalReservations++;
        return true;
    }

    /* Cancel marks the job cancelled without freeing pixel storage until worker releaseInFlight. */
    public boolean cancelInFlight(Key key) {
        InFlightJob job = (key != null) ? inFlight.get(key) : null;
        if (job == null) return false;
        job.cancelled = true;
        return true;
    }

    public boolean uncancelInFlight(Key key, long requestGen) {
        InFlightJob job = (!tornDown && key != null) ? inFlight.get(key) : null;
        if (job == null) return false;
        job.cancelled = false;
        if (requestGen > job.requestGeneration) job.requestGeneration = requestGen;
        return true;
    }

    public boolean releaseInFlight(Key key, int ignoredEncodedBytes, boolean commitToCache) {
        return releaseInFlight(key, commitToCache, null);
    }

    public boolean releaseInFlight(Key key, boolean commitToCache, Object decodedPayload) {
        InFlightJob job = (key != null) ? inFlight.remove(key) : null;
        if (job == null) return false;
        if (activeJobs > 0) activeJobs--;
        encodedBytesReserved = Math.max(0L, encodedBytesReserved - job.encodedBytes);
        if (commitToCache && !job.cancelled && !tornDown) {
            Entry existing = cache.get(key);
            Entry rep = new Entry(key, job.pixelBytes, nextAccessOrder++,
                (decodedPayload != null || existing == null) ? decodedPayload : existing.payload);
            if (existing != null) {
                rep.pinCount = existing.pinCount;
                decodedBytesUsed = Math.max(0L, decodedBytesUsed - existing.pixelBytes);
                totalReleases++;
            }
            cache.put(key, rep);
            return true;
        }
        decodedBytesUsed = Math.max(0L, decodedBytesUsed - job.pixelBytes);
        totalReleases++;
        return false;
    }

    private int findWaitingIndex(Key key) {
        if (key == null) return -1;
        for (int i = 0, n = waitingQueue.size(); i < n; i++) if (waitingQueue.get(i).key.equals(key)) return i;
        return -1;
    }

    public boolean enqueueWaiting(Key key) { return enqueueWaiting(key, nextRequestGeneration++); }

    public boolean enqueueWaiting(Key key, long requestGen) {
        if (tornDown || key == null) return false;
        if (findWaitingIndex(key) >= 0) return true;
        if (waitingQueue.size() >= MAX_QUEUED_REQUESTS) return false;
        waitingQueue.add(new WaitingRequest(key, requestGen));
        waitingQueue.sort((a, b) -> Long.compare(a.requestGeneration, b.requestGeneration));
        return true;
    }

    public boolean removeWaiting(Key key) {
        int idx = findWaitingIndex(key);
        if (idx < 0) return false;
        waitingQueue.remove(idx);
        return true;
    }

    public boolean isWaiting(Key key) { return findWaitingIndex(key) >= 0; }

    public boolean pin(Key key) {
        Entry e = (!tornDown && key != null) ? cache.get(key) : null;
        if (e == null) return false;
        e.pinCount++;
        e.accessOrder = nextAccessOrder++;
        return true;
    }

    public void unpin(Key key) {
        Entry e = (key != null) ? cache.get(key) : null;
        if (e != null && e.pinCount > 0) e.pinCount--;
    }

    public boolean releaseCacheEntry(Key key) {
        Entry e = (key != null) ? cache.get(key) : null;
        if (e == null || e.pinCount > 0) return false;
        cache.remove(key);
        decodedBytesUsed = Math.max(0L, decodedBytesUsed - e.pixelBytes);
        totalReleases++;
        return true;
    }

    public int purgeIncompatiblePolicy(long keepPolicyGen) {
        int removed = 0;
        ArrayList<Key> toRemove = new ArrayList<Key>();
        for (Entry e : cache.values()) {
            if (e.key.policyGeneration != keepPolicyGen && e.pinCount == 0) toRemove.add(e.key);
        }
        for (Key k : toRemove) if (releaseCacheEntry(k)) removed++;
        for (int i = waitingQueue.size() - 1; i >= 0; i--) {
            if (waitingQueue.get(i).key.policyGeneration != keepPolicyGen) waitingQueue.remove(i);
        }
        return removed;
    }

    private boolean hasCapacity(long needBytes, boolean needSlot) {
        return (MAX_DECODED_PIXEL_BUDGET_BYTES - decodedBytesUsed) >= needBytes
            && (!needSlot || (cache.size() + inFlight.size()) < MAX_CACHE_ENTRIES);
    }

    private boolean evictToFit(long needBytes, boolean needSlot) {
        if (hasCapacity(needBytes, needSlot)) return true;
        ArrayList<Entry> candidates = new ArrayList<Entry>();
        for (Entry e : cache.values()) if (e.pinCount == 0) candidates.add(e);
        candidates.sort((a, b) -> Long.compare(a.accessOrder, b.accessOrder));
        for (Entry e : candidates) {
            if (hasCapacity(needBytes, needSlot)) break;
            cache.remove(e.key);
            decodedBytesUsed = Math.max(0L, decodedBytesUsed - e.pixelBytes);
            totalReleases++;
        }
        return hasCapacity(needBytes, needSlot);
    }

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

    public Snapshot snapshot() {
        ArrayList<Entry> entries = new ArrayList<Entry>(cache.values());
        entries.sort((a, b) -> Long.compare(a.accessOrder, b.accessOrder));
        ArrayList<Key> ordered = new ArrayList<Key>(entries.size());
        for (Entry e : entries) ordered.add(e.key);
        return new Snapshot(cache.size(), decodedBytesUsed, encodedBytesReserved, activeJobs,
            waitingQueue.size(), totalReservations, totalReleases, tornDown, ordered);
    }
}
