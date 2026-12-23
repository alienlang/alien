package com.alien.touch.sdk;

import android.content.Intent;
import android.graphics.Insets;
import android.graphics.Rect;
import android.net.Uri;
import android.os.Build;
import android.util.Log;
import android.view.DisplayCutout;
import android.view.WindowInsets;

import com.alien.touch.AlienInsetsTracker;
import com.alien.touch.AlienJniBridge;
import com.alien.touch.AlienViewReconciler;
import com.alien.touch.AmProtocol;

import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;

/**
 * Android Activity hosting the 10,000-row virtualized pulse_feed AlienTouch app.
 *
 * Automatically loads an embedded release AOT module when linked with
 * -DALIEN_TOUCH_ANDROID_EMBED_AOT (unless --ez use_aot false is explicitly passed)
 * or falls back to assets/pulse_feed.ambc for the dev register VM.
 *
 * Passing --ez bench_scroll true executes an Android host-turn microbenchmark
 * (32 warmup turns + 3 runs x 500 scroll turns, yielding to the Looper between
 * runs to avoid UI-thread ANRs) across the 10,000-row feed and logs JSON
 * p50/p95/p99 multi-run timings to Log.i("AlienTouchBench", ...).
 */
public final class AlienPulseFeedActivity extends AndroidViewTypes.HostActivity {
    private static final String LOG_TAG = "AlienTouch";
    private static final String BENCH_TAG = "AlienTouchBench";
    private static final String BENCH_LABEL = "synchronous-android-host-turn-microbench";
    private static final String EXTRA_BENCH_SCROLL = "bench_scroll";
    private static final String EXTRA_USE_AOT = "use_aot";
    private static final Set<String> DEEP_LINK_ALLOWED_HOSTS = Collections.unmodifiableSet(
        new HashSet<String>(Arrays.asList("alien.example.com", "pulse.example.com")));
    private static final Set<String> DEEP_LINK_ALLOWED_ROUTES = Collections.unmodifiableSet(
        new HashSet<String>(Arrays.asList("/", "/feed", "/settings")));
    private static final int BENCH_WARMUP = 32;
    private static final int BENCH_RUNS = 3;
    private static final int BENCH_FRAMES = 500;

    private boolean runBench = false;
    private boolean benchExecuted = false;
    private String modeName = "vm";
    private Runnable activeBenchStep;

    @Override
    String label() {
        return "PulseFeed";
    }

    @Override
    int slabTier() {
        return AlienJniBridge.SLAB_TIER_FEED;
    }

    /* AlienInsetsTracker-exact scale (floor(d * 16 + 0.5)) and round-half-away rational px -> q4. */
    @Override
    int viewportFlags() {
        return 2;
    }

    @Override
    float viewportDensity() {
        return getResources().getDisplayMetrics().density;
    }

    @Override
    void onHostCreated() {
        Intent intent = getIntent();
        boolean hasEmbeddedAot = AlienJniBridge.nativeHasEmbeddedAot();
        boolean preferAot = (intent != null)
            ? intent.getBooleanExtra(EXTRA_USE_AOT, hasEmbeddedAot)
            : hasEmbeddedAot;
        modeName = loadApp(preferAot, "pulse_feed", "pulse_feed", "default") ? "aot" : "vm";
        Log.i(LOG_TAG, "AlienPulseFeedActivity initialized mode=" + modeName
            + " release=" + AlienJniBridge.nativeIsReleaseBuild()
            + " embeddedAot=" + hasEmbeddedAot);
        runBench = intent != null && intent.getBooleanExtra(EXTRA_BENCH_SCROLL, false);
        routeIncomingDeepLinkIntent(intent);
    }

    /* Edge insets are max(system bar, cutout); the leaf clamps negatives to 0. */
    @Override
    @SuppressWarnings("deprecation")
    void readInsets(WindowInsets insets) {
        int containerW = (viewport[19] > 0L) ? (int) viewport[19] : rootContainer.getWidth();
        int containerH = (viewport[20] > 0L) ? (int) viewport[20] : rootContainer.getHeight();
        int imeBotPx = 0;
        if (Build.VERSION.SDK_INT >= 30) {
            Insets sys = insets.getInsets(WindowInsets.Type.systemBars());
            Insets cut = insets.getInsets(WindowInsets.Type.displayCutout());
            viewport[0] = Math.max(sys.top, cut.top);
            viewport[1] = Math.max(sys.bottom, cut.bottom);
            viewport[2] = Math.max(sys.left, cut.left);
            viewport[3] = Math.max(sys.right, cut.right);
            if (containerW > 0 && containerH > 0) {
                Insets ime = insets.getInsets(WindowInsets.Type.ime());
                imeBotPx = AlienInsetsTracker.dockedImeBottomPxFromInsets(
                    Math.max(0, ime.left), Math.max(0, ime.top),
                    Math.max(0, ime.right), Math.min(containerH, Math.max(0, ime.bottom)),
                    containerW, containerH);
            }
        } else {
            DisplayCutout dc = insets.getDisplayCutout();
            boolean c = dc != null;
            viewport[0] = Math.max(insets.getSystemWindowInsetTop(), c ? dc.getSafeInsetTop() : 0);
            viewport[1] = Math.max(0, Math.max(insets.getSystemWindowInsetBottom(), c ? dc.getSafeInsetBottom() : 0));
            viewport[2] = Math.max(insets.getSystemWindowInsetLeft(), c ? dc.getSafeInsetLeft() : 0);
            viewport[3] = Math.max(insets.getSystemWindowInsetRight(), c ? dc.getSafeInsetRight() : 0);
            if (containerW > 0 && containerH > 0) {
                Rect vis = new Rect();
                rootContainer.getWindowVisibleDisplayFrame(vis);
                int occluded = Math.max(0, containerH - Math.max(0, vis.bottom));
                if (occluded > viewport[1]) {
                    imeBotPx = AlienInsetsTracker.dockedImeBottomPxFromRect(
                        0, containerH - occluded, containerW, containerH, containerW, containerH);
                }
            }
        }
        viewport[4] = imeBotPx;
    }

    private void routeIncomingDeepLinkIntent(Intent intent) {
        if (intent == null || host == null || host.isClosed()) return;
        if (!Intent.ACTION_VIEW.equals(intent.getAction())) return;
        Uri data = intent.getData();
        if (data == null) return;
        String rawUrl = data.toString();
        long ingressId = host.enqueueVerifiedDeepLinkUrl(
            rawUrl, DEEP_LINK_ALLOWED_HOSTS, DEEP_LINK_ALLOWED_ROUTES);
        if (ingressId != 0L && host.getDeepLinkQueue().isMounted()) {
            host.drainNextDeepLink();
        }
    }

    @Override
    int sendViewport(boolean invalidate, long[] q) {
        if (host.getProfile() != AmProtocol.PROFILE_WAVE3_V1) {
            return super.sendViewport(invalidate, q);
        }
        if (invalidate) {
            host.getInsetsTracker().bumpGenerationForFontChange();
        }
        return host.sendViewportAndInsets((int) q[0], (int) q[1], (int) q[2], (int) q[3], (int) q[4],
            (int) q[5], (int) q[6], (int) q[7]);
    }

    @Override
    void onViewportCommitted() {
        if (host.getProfile() == AmProtocol.PROFILE_WAVE3_V1
                && host.getDeepLinkQueue().peekDrainable() != null) {
            host.drainNextDeepLink();
        }
        if (runBench && !benchExecuted) {
            benchExecuted = true;
            startScrollBenchmark();
        }
    }

    @Override
    protected void onNewIntent(Intent intent) {
        checkUiThread();
        super.onNewIntent(intent);
        setIntent(intent);
        routeIncomingDeepLinkIntent(intent);
    }

    /**
     * Execute the Android host-turn microbenchmark (32 warmup turns +
     * 3 timed runs x 500 scroll turns) across the mounted LAZY_LIST, posting
     * between runs so the Android UI Looper stays responsive (zero ANR risk)
     * while timing each turn synchronously and emitting honest multi-run JSON stats.
     */
    private void startScrollBenchmark() {
        final long[] allSamplesNs = new long[BENCH_RUNS * BENCH_FRAMES];
        final long[] runP50Ns = new long[BENCH_RUNS];

        Runnable warmupStep = new Runnable() {
            @Override
            public void run() {
                checkUiThread();
                if (host == null || host.isClosed() || isDestroyed() || isFinishing()) {
                    return;
                }
                final long listNodeId = findLazyListNodeId();
                if (listNodeId == 0L) {
                    Log.e(BENCH_TAG, "{\"error\":\"LAZY_LIST root not mounted\"}");
                    return;
                }
                AlienViewReconciler.ShadowNode listNode = host.getReconciler().getCommittedNode(listNodeId);
                final int listVpHQ4 = (listNode != null && listNode.hQ4 > 0)
                    ? listNode.hQ4
                    : Math.max(16, backend.pxToQ4((int) Math.max(1L, viewport[6] - viewport[7] - viewport[8])));
                final long contentHQ4 = (listNode != null && listNode.contentHQ4 > 0L)
                    ? listNode.contentHQ4 : (10000L * 640L);
                final long maxScroll = Math.max(0L, contentHQ4 - listVpHQ4);
                final long warmupStride = Math.max(64L, maxScroll / Math.max(1, BENCH_WARMUP));

                /* 32 untimed warmup turns driving ScrollView cleanly. */
                for (int i = 0; i < BENCH_WARMUP; i++) {
                    long y = Math.min(maxScroll, (long) (i + 1) * warmupStride);
                    int rc = host.sendScroll(listNodeId, y, listVpHQ4, 512);
                    if (rc != AmProtocol.AM_OK) {
                        Log.e(BENCH_TAG, "{\"error\":\"warmup scroll failed\",\"status\":" + rc + "}");
                        return;
                    }
                    backend.syncScrollViewPosition(listNodeId, y);
                }

                scheduleBenchRun(0, listNodeId, listVpHQ4, maxScroll, allSamplesNs, runP50Ns);
            }
        };
        activeBenchStep = warmupStep;
        rootContainer.post(warmupStep);
    }

    private void scheduleBenchRun(final int run, final long listNodeId, final int listVpHQ4,
                                  final long maxScroll, final long[] allSamplesNs, final long[] runP50Ns) {
        Runnable runStep = new Runnable() {
            @Override
            public void run() {
                checkUiThread();
                if (host == null || host.isClosed() || isDestroyed() || isFinishing()) {
                    return;
                }
                /* Reset scroll position cleanly before each run. */
                int resetRc = host.sendScroll(listNodeId, 0L, listVpHQ4, 0);
                if (resetRc != AmProtocol.AM_OK) {
                    Log.e(BENCH_TAG, "{\"error\":\"run reset scroll failed\",\"run\":" + run
                        + ",\"status\":" + resetRc + "}");
                    return;
                }
                backend.syncScrollViewPosition(listNodeId, 0L);

                long[] runSamplesNs = new long[BENCH_FRAMES];
                for (int i = 0; i < BENCH_FRAMES; i++) {
                    long y = Math.min(maxScroll, ((long) (i + 1) * maxScroll) / BENCH_FRAMES);
                    long t0 = System.nanoTime();
                    int rc = host.sendScroll(listNodeId, y, listVpHQ4, 1024);
                    if (rc == AmProtocol.AM_OK) {
                        backend.syncScrollViewPosition(listNodeId, y);
                    }
                    long dt = System.nanoTime() - t0;
                    if (rc != AmProtocol.AM_OK) {
                        Log.e(BENCH_TAG, "{\"error\":\"bench scroll failed\",\"run\":" + run
                            + ",\"frame\":" + i + ",\"status\":" + rc + "}");
                        return;
                    }
                    runSamplesNs[i] = dt;
                    allSamplesNs[run * BENCH_FRAMES + i] = dt;
                }
                /* In-place heapsort + nearest-rank percentiles run in Typed Alien-S (am_sdk_s_bench_stats). */
                long[] stats = new long[6];
                TextMeasureCache.benchStats(runSamplesNs, BENCH_FRAMES, stats);
                runP50Ns[run] = stats[0];

                if (run + 1 < BENCH_RUNS) {
                    scheduleBenchRun(run + 1, listNodeId, listVpHQ4, maxScroll, allSamplesNs, runP50Ns);
                } else {
                    emitBenchReport(allSamplesNs, runP50Ns);
                }
            }
        };
        activeBenchStep = runStep;
        rootContainer.post(runStep);
    }

    /** Stats words (ns): [0..5] = p50, p95, p99, min, max, sum over all frames / per-run p50 medians. */
    private void emitBenchReport(long[] allSamplesNs, long[] runP50Ns) {
        int totalFrames = BENCH_RUNS * BENCH_FRAMES;
        long[] a = new long[6];
        long[] r = new long[6];
        TextMeasureCache.benchStats(allSamplesNs, totalFrames, a);
        TextMeasureCache.benchStats(runP50Ns, BENCH_RUNS, r);
        String json = String.format(
            Locale.US,
            "{\"bench\":\"%s\",\"workload\":\"pulse_feed_10k_scroll\",\"mode\":\"%s\","
                + "\"warmup_turns\":%d,\"runs\":%d,\"frames_per_run\":%d,\"total_frames\":%d,"
                + "\"mounted_views\":%d,\"p50_us\":%.2f,\"p95_us\":%.2f,\"p99_us\":%.2f,"
                + "\"run_p50_median_us\":%.2f,\"run_p50_min_us\":%.2f,\"run_p50_max_us\":%.2f,"
                + "\"mean_us\":%.2f,\"min_us\":%.2f,\"max_us\":%.2f}",
            BENCH_LABEL, modeName, BENCH_WARMUP, BENCH_RUNS, BENCH_FRAMES, totalFrames,
            backend.getMountedViewCount(), a[0] / 1000.0, a[1] / 1000.0, a[2] / 1000.0,
            r[0] / 1000.0, r[3] / 1000.0, r[4] / 1000.0, (a[5] / (double) totalFrames) / 1000.0,
            a[3] / 1000.0, a[4] / 1000.0);
        Log.i(BENCH_TAG, json);
    }

    private long findLazyListNodeId() {
        AlienViewReconciler rec = host.getReconciler();
        long rootId = rec.getCommittedRootId();
        return findLazyListInSubtree(rec, rootId);
    }

    private long findLazyListInSubtree(AlienViewReconciler rec, long nodeId) {
        AlienViewReconciler.ShadowNode n = rec.getCommittedNode(nodeId);
        if (n == null) return 0L;
        if (n.kind == AmProtocol.VIEW_LAZY_LIST) return n.id;
        for (Long cid : n.children) {
            long found = findLazyListInSubtree(rec, cid);
            if (found != 0L) return found;
        }
        return 0L;
    }

    @Override
    protected void onDestroy() {
        checkUiThread();
        if (rootContainer != null && activeBenchStep != null) {
            rootContainer.removeCallbacks(activeBenchStep);
            activeBenchStep = null;
        }
        super.onDestroy();
    }
}
