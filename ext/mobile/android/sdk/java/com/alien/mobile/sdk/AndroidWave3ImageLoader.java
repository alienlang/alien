package com.alien.mobile.sdk;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;

import com.alien.mobile.AlienImageLruCache;
import com.alien.mobile.AlienImageUriValidator;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.ThreadFactory;

/**
 * Android SDK Wave 3 bounded off-Looper image loader backing AndroidViewBackend.
 *
 * Enforces every bound from docs/EXP-MOBILE-WAVE3.md section A.5.1:
 * <ul>
 *   <li>2 background worker threads, 64-entry / 16 MiB RGBA8 LRU cache,
 *       8 MiB encoded reservation cap, 4 MiB per-request encoded byte cap.</li>
 *   <li>Immutable HTTPS host/path allowlist checked before cache lookup and fetch.</li>
 *   <li>No redirect following, no cookies/auth, no persistent HTTP cache.</li>
 *   <li>Static PNG/JPEG sniffing (rejects animated PNG acTL) and bounds-first
 *       BitmapFactory decode (rejects >4096 axis or >16,777,216 pixels before
 *       allocating pixel output).</li>
 *   <li>Main-thread publication checks live fence tuple before assigning pixels.</li>
 * </ul>
 */
final class AndroidWave3ImageLoader {

    interface PublishCallback {
        void onBitmapReady(long instanceGen, long codeEpoch, long viewEpoch,
                           long nodeId, long requestGen, AlienImageLruCache.Key key,
                           Bitmap bitmap);
    }

    private static final class PendingRequest {
        final long codeEpoch;
        final long viewEpoch;
        final long nodeId;
        final long requestGen;
        final AlienImageLruCache.Key key;
        final PublishCallback callback;

        PendingRequest(long codeEpoch, long viewEpoch, long nodeId, long requestGen,
                       AlienImageLruCache.Key key, PublishCallback callback) {
            this.codeEpoch = codeEpoch;
            this.viewEpoch = viewEpoch;
            this.nodeId = nodeId;
            this.requestGen = requestGen;
            this.key = key;
            this.callback = callback;
        }
    }

    private final Context context;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final AlienImageLruCache cache = new AlienImageLruCache();
    private final Map<AlienImageLruCache.Key, List<PendingRequest>> waiters =
        new HashMap<AlienImageLruCache.Key, List<PendingRequest>>();
    private final ExecutorService executor;
    private final long instanceGen;
    private long policyGen = 1L;
    private Set<String> allowedHosts = Collections.emptySet();
    private Set<String> allowedPaths = Collections.emptySet();
    private volatile boolean shutDown;

    AndroidWave3ImageLoader(Context context, long instanceGen) {
        this.context = context.getApplicationContext() != null
            ? context.getApplicationContext() : context;
        this.instanceGen = instanceGen;
        this.executor = Executors.newFixedThreadPool(
            AlienImageLruCache.MAX_WORKER_JOBS,
            new ThreadFactory() {
                private int idx = 1;
                @Override
                public Thread newThread(Runnable r) {
                    Thread t = new Thread(r, "alien-img-" + (idx++));
                    t.setDaemon(true);
                    return t;
                }
            });
    }

    long getPolicyGeneration() {
        return policyGen;
    }

    AlienImageLruCache getCache() {
        return cache;
    }

    void setHttpsAllowlist(Set<String> hosts, Set<String> exactPaths) {
        this.allowedHosts = (hosts == null || hosts.isEmpty())
            ? Collections.<String>emptySet()
            : Collections.unmodifiableSet(new HashSet<String>(hosts));
        this.allowedPaths = (exactPaths == null || exactPaths.isEmpty())
            ? Collections.<String>emptySet()
            : Collections.unmodifiableSet(new HashSet<String>(exactPaths));
        this.policyGen++;
        synchronized (cache) {
            cache.purgeIncompatiblePolicy(policyGen);
        }
    }

    boolean isSourceAllowed(String canonicalSource) {
        if (canonicalSource == null || canonicalSource.isEmpty()) return false;
        if (canonicalSource.startsWith(AlienImageUriValidator.BUNDLE_SCHEME)) {
            return AlienImageUriValidator.parseBundleUri(canonicalSource) != null;
        }
        String[] hp = AlienImageUriValidator.parseHttpsImage(canonicalSource);
        if (hp == null) return false;
        if (!allowedHosts.contains(hp[0])) return false;
        return allowedPaths.isEmpty() || allowedPaths.contains(hp[1]);
    }

    /** Check cache for a ready bitmap (allowlist checked BEFORE cache lookup). */
    Bitmap lookupPinned(AlienImageLruCache.Key key) {
        if (shutDown || key == null || !isSourceAllowed(key.canonicalSource)) {
            return null;
        }
        synchronized (cache) {
            AlienImageLruCache.Entry e = cache.getCached(key);
            if (e != null && e.payload instanceof Bitmap) {
                Bitmap bmp = (Bitmap) e.payload;
                if (!bmp.isRecycled()) {
                    cache.pin(key);
                    return bmp;
                }
            }
        }
        return null;
    }

    void cancelAndUnpin(AlienImageLruCache.Key key) {
        if (key == null) return;
        synchronized (cache) {
            cache.cancelInFlight(key);
            cache.removeWaiting(key);
            waiters.remove(key);
            cache.unpin(key);
        }
    }

    void unpinOnly(AlienImageLruCache.Key key) {
        if (key == null) return;
        synchronized (cache) {
            cache.unpin(key);
        }
    }

    void cancelInFlightOnly(AlienImageLruCache.Key key) {
        if (key == null) return;
        synchronized (cache) {
            cache.cancelInFlight(key);
            cache.removeWaiting(key);
            waiters.remove(key);
        }
    }

    boolean pinIfResident(AlienImageLruCache.Key key) {
        if (shutDown || key == null) return false;
        synchronized (cache) {
            return cache.pin(key);
        }
    }

    long nextRequestGen() {
        synchronized (cache) {
            return cache.nextRequestGeneration();
        }
    }

    private void addWaiterLocked(AlienImageLruCache.Key key, PendingRequest req) {
        List<PendingRequest> list = waiters.get(key);
        if (list == null) {
            list = new ArrayList<PendingRequest>(1);
            waiters.put(key, list);
        }
        list.add(req);
    }

    private static long estimatePixelBytes(AlienImageLruCache.Key key) {
        return AlienImageLruCache.rgba8Bytes(key.targetLongSide, key.targetLongSide);
    }

    private static int estimateEncodedBytes(AlienImageLruCache.Key key) {
        return key.canonicalSource.startsWith(AlienImageUriValidator.HTTPS_SCHEME)
            ? AlienImageLruCache.MAX_ENCODED_PER_REQUEST : 0;
    }

    /** Admit a post-commit off-Looper decode job if capacity and policy allow. */
    boolean enqueuePostCommit(final long codeEpoch, final long viewEpoch,
                              final long nodeId, final long requestGen,
                              final AlienImageLruCache.Key key,
                              final PublishCallback callback) {
        if (shutDown || key == null || key.targetLongSide <= 0
                || !isSourceAllowed(key.canonicalSource)) {
            return false;
        }
        final PendingRequest req = new PendingRequest(
            codeEpoch, viewEpoch, nodeId, requestGen, key, callback);
        final long estPixelBytes = estimatePixelBytes(key);
        final int estEncoded = estimateEncodedBytes(key);
        synchronized (cache) {
            if (cache.isTornDown()) {
                return false;
            }
            if (cache.isInFlight(key)) {
                addWaiterLocked(key, req);
                return true;
            }
            if (!cache.reserveInFlight(key, estPixelBytes, estEncoded, requestGen)) {
                if (cache.enqueueWaiting(key, requestGen)) {
                    addWaiterLocked(key, req);
                }
                return false;
            }
            addWaiterLocked(key, req);
        }
        return startWorker(key);
    }

    private AlienImageLruCache.Key reserveNextWaitingLocked() {
        while (!shutDown && !cache.isTornDown()) {
            AlienImageLruCache.Key next = cache.peekWaiting();
            if (next == null) {
                return null;
            }
            List<PendingRequest> pending = waiters.get(next);
            if (pending == null || pending.isEmpty() || !isSourceAllowed(next.canonicalSource)) {
                cache.dequeueWaiting();
                waiters.remove(next);
                continue;
            }
            long reqGen = pending.get(0).requestGen;
            if (!cache.reserveInFlight(next, estimatePixelBytes(next), estimateEncodedBytes(next), reqGen)) {
                return null;
            }
            cache.dequeueWaiting();
            return next;
        }
        return null;
    }

    private boolean startWorker(final AlienImageLruCache.Key key) {
        try {
            executor.execute(new Runnable() {
                @Override
                public void run() {
                    Bitmap decoded = null;
                    if (!shutDown) {
                        decoded = decodeBounded(key.canonicalSource, key.targetLongSide);
                    }
                    final boolean ok = (decoded != null && !decoded.isRecycled());
                    final boolean committed;
                    final List<PendingRequest> doneWaiters;
                    final AlienImageLruCache.Key nextKey;
                    synchronized (cache) {
                        committed = cache.releaseInFlight(key, ok, decoded);
                        doneWaiters = waiters.remove(key);
                        nextKey = reserveNextWaitingLocked();
                    }
                    if (nextKey != null) {
                        startWorker(nextKey);
                    }
                    if (!committed && decoded != null && !decoded.isRecycled()) {
                        decoded.recycle();
                        return;
                    }
                    if (committed && !shutDown && doneWaiters != null && !doneWaiters.isEmpty()) {
                        final Bitmap ready = decoded;
                        mainHandler.post(new Runnable() {
                            @Override
                            public void run() {
                                if (shutDown) return;
                                for (int i = 0; i < doneWaiters.size(); i++) {
                                    PendingRequest pr = doneWaiters.get(i);
                                    if (pr.callback != null) {
                                        pr.callback.onBitmapReady(instanceGen, pr.codeEpoch,
                                            pr.viewEpoch, pr.nodeId, pr.requestGen, pr.key, ready);
                                    }
                                }
                            }
                        });
                    }
                }
            });
            return true;
        } catch (RuntimeException rejected) {
            synchronized (cache) {
                cache.releaseInFlight(key, false, null);
                waiters.remove(key);
            }
            return false;
        }
    }

    void tearDown() {
        shutDown = true;
        synchronized (cache) {
            cache.tearDown();
            waiters.clear();
        }
        executor.shutdownNow();
    }

    private Bitmap decodeBounded(String canonicalSource, int targetLongSide) {
        byte[] encoded = loadEncodedBytes(canonicalSource);
        if (encoded == null || encoded.length < 8
                || encoded.length > AlienImageLruCache.MAX_ENCODED_PER_REQUEST) {
            return null;
        }
        if (!isStaticPngOrJpeg(encoded)) {
            return null;
        }
        BitmapFactory.Options bounds = new BitmapFactory.Options();
        bounds.inJustDecodeBounds = true;
        BitmapFactory.decodeByteArray(encoded, 0, encoded.length, bounds);
        int srcW = bounds.outWidth;
        int srcH = bounds.outHeight;
        if (!AlienImageLruCache.isAcceptableSourceSize(srcW, srcH)) {
            return null;
        }
        int srcLong = Math.max(srcW, srcH);
        int wantLong = Math.min(targetLongSide, srcLong);
        int sample = 1;
        while ((srcLong / (sample * 2)) >= wantLong) {
            sample *= 2;
        }
        BitmapFactory.Options opts = new BitmapFactory.Options();
        opts.inSampleSize = sample;
        opts.inPreferredConfig = Bitmap.Config.ARGB_8888;
        opts.inMutable = false;
        Bitmap raw = BitmapFactory.decodeByteArray(encoded, 0, encoded.length, opts);
        if (raw == null) return null;
        int rw = raw.getWidth();
        int rh = raw.getHeight();
        int rLong = Math.max(rw, rh);
        if (rLong > wantLong && wantLong > 0) {
            int dw = Math.max(1, (int) Math.round((double) rw * wantLong / (double) rLong));
            int dh = Math.max(1, (int) Math.round((double) rh * wantLong / (double) rLong));
            Bitmap scaled = Bitmap.createScaledBitmap(raw, dw, dh, true);
            if (scaled != raw) {
                raw.recycle();
            }
            return scaled;
        }
        return raw;
    }

    private byte[] loadEncodedBytes(String canonicalSource) {
        String assetId = AlienImageUriValidator.parseBundleUri(canonicalSource);
        if (assetId != null) {
            int resId = context.getResources().getIdentifier(
                assetId, "drawable", context.getPackageName());
            if (resId == 0) return null;
            try (InputStream in = context.getResources().openRawResource(resId)) {
                return readBoundedStream(in, AlienImageLruCache.MAX_ENCODED_PER_REQUEST);
            } catch (IOException | RuntimeException e) {
                return null;
            }
        }
        if (AlienImageUriValidator.parseHttpsImage(canonicalSource) == null) {
            return null;
        }
        HttpURLConnection conn = null;
        try {
            URL url = new URL(canonicalSource);
            conn = (HttpURLConnection) url.openConnection();
            conn.setInstanceFollowRedirects(false);
            conn.setUseCaches(false);
            conn.setConnectTimeout(5000);
            conn.setReadTimeout(10000);
            conn.setRequestMethod("GET");
            int code = conn.getResponseCode();
            if (code != HttpURLConnection.HTTP_OK) {
                return null;
            }
            try (InputStream in = conn.getInputStream()) {
                return readBoundedStream(in, AlienImageLruCache.MAX_ENCODED_PER_REQUEST);
            }
        } catch (IOException | RuntimeException e) {
            return null;
        } finally {
            if (conn != null) {
                conn.disconnect();
            }
        }
    }

    private static byte[] readBoundedStream(InputStream in, int maxBytes) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream(Math.min(16384, maxBytes));
        byte[] buf = new byte[8192];
        int total = 0;
        int n;
        while ((n = in.read(buf)) != -1) {
            total += n;
            if (total > maxBytes) {
                return null;
            }
            out.write(buf, 0, n);
        }
        return out.toByteArray();
    }

    /** Accept static PNG (rejecting APNG acTL chunk) or JPEG SOI marker only. */
    private static boolean isStaticPngOrJpeg(byte[] data) {
        if (data.length >= 3 && (data[0] & 0xFF) == 0xFF
                && (data[1] & 0xFF) == 0xD8 && (data[2] & 0xFF) == 0xFF) {
            return true;
        }
        if (data.length >= 24
                && (data[0] & 0xFF) == 0x89 && data[1] == 'P' && data[2] == 'N' && data[3] == 'G'
                && (data[4] & 0xFF) == 0x0D && (data[5] & 0xFF) == 0x0A
                && (data[6] & 0xFF) == 0x1A && (data[7] & 0xFF) == 0x0A) {
            /* Walk PNG chunk headers before IDAT to reject animated PNGs (acTL chunk). */
            int pos = 8;
            while (pos + 12 <= data.length) {
                int len = ((data[pos] & 0xFF) << 24) | ((data[pos + 1] & 0xFF) << 16)
                        | ((data[pos + 2] & 0xFF) << 8) | (data[pos + 3] & 0xFF);
                if (len < 0) return false;
                if (data[pos + 4] == 'a' && data[pos + 5] == 'c'
                        && data[pos + 6] == 'T' && data[pos + 7] == 'L') {
                    return false;
                }
                if (data[pos + 4] == 'I' && data[pos + 5] == 'D'
                        && data[pos + 6] == 'A' && data[pos + 7] == 'T') {
                    return true;
                }
                long next = (long) pos + 12L + (long) len;
                if (next > data.length) return false;
                pos = (int) next;
            }
            return false;
        }
        return false;
    }
}
