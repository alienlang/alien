package com.alien.mobile.sdk;

import android.app.Activity;
import android.content.Intent;
import android.content.res.Configuration;
import android.graphics.Insets;
import android.graphics.Rect;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Looper;
import android.util.Log;
import android.view.DisplayCutout;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.widget.FrameLayout;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;

import com.alien.mobile.AlienInsetsTracker;
import com.alien.mobile.AlienJniBridge;
import com.alien.mobile.AlienMobileHost;
import com.alien.mobile.AlienViewReconciler;
import com.alien.mobile.AmProtocol;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;

/**
 * Android Activity hosting the 10,000-row virtualized pulse_feed Alien-Mobile app.
 *
 * Automatically loads an embedded release AOT module when linked with
 * -DALIEN_MOBILE_ANDROID_EMBED_AOT (unless --ez use_aot false is explicitly passed)
 * or falls back to assets/pulse_feed.ambc for the dev register VM.
 *
 * Passing --ez bench_scroll true executes an Android host-turn microbenchmark
 * (32 warmup turns + 3 runs x 500 scroll turns, yielding to the Looper between
 * runs to avoid UI-thread ANRs) across the 10,000-row feed and logs JSON
 * p50/p95/p99 multi-run timings to Log.i("AlienMobileBench", ...).
 */
public final class AlienPulseFeedActivity extends Activity {
    private static final String LOG_TAG = "AlienMobile";
    private static final String BENCH_TAG = "AlienMobileBench";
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

    private FrameLayout rootContainer;
    private AndroidViewBackend backend;
    private AlienMobileHost host;
    private View.OnLayoutChangeListener layoutChangeListener;
    private boolean runBench = false;
    private boolean benchExecuted = false;
    private boolean viewportUpdatePosted = false;
    private boolean pendingEnvInvalidate = false;
    private int pendingWidthPx = -1;
    private int pendingHeightPx = -1;
    private int pendingSafeTopPx = 0;
    private int pendingSafeBotPx = 0;
    private int pendingSafeLeftPx = 0;
    private int pendingSafeRightPx = 0;
    private int pendingImeBotPx = 0;
    private int lastWidthPx = -1;
    private int lastHeightPx = -1;
    private int lastSafeTopPx = -1;
    private int lastSafeBotPx = -1;
    private int lastSafeLeftPx = -1;
    private int lastSafeRightPx = -1;
    private int lastImeBotPx = -1;
    private String modeName = "vm";
    private OnBackInvokedCallback backCallback;
    private Runnable activeBenchStep;

    private final Runnable applyViewportRunnable = new Runnable() {
        @Override
        public void run() {
            applyPendingViewport();
        }
    };

    private static void checkUiThread() {
        Looper main = Looper.getMainLooper();
        if (main == null || main.getThread() != Thread.currentThread()) {
            throw new IllegalStateException("AlienPulseFeedActivity must run on the Android main UI thread");
        }
    }

    private void configureSystemBarsAppearance() {
        if (Build.VERSION.SDK_INT >= 30) {
            Window window = getWindow();
            if (window != null) {
                View decor = window.getDecorView();
                WindowInsetsController ctrl = (decor != null) ? decor.getWindowInsetsController() : null;
                if (ctrl != null) {
                    int lightMask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                        | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
                    ctrl.setSystemBarsAppearance(lightMask, lightMask);
                }
            }
        }
    }

    @SuppressWarnings("deprecation")
    private void updateSafeInsets(WindowInsets insets) {
        if (insets == null) {
            return;
        }
        int containerW = (pendingWidthPx > 0) ? pendingWidthPx
            : (rootContainer != null ? rootContainer.getWidth() : 0);
        int containerH = (pendingHeightPx > 0) ? pendingHeightPx
            : (rootContainer != null ? rootContainer.getHeight() : 0);
        int topPx;
        int botPx;
        int leftPx;
        int rightPx;
        int imeBotPx = 0;
        if (Build.VERSION.SDK_INT >= 30) {
            Insets sys = insets.getInsets(WindowInsets.Type.systemBars());
            Insets cut = insets.getInsets(WindowInsets.Type.displayCutout());
            topPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, sys.top), Math.max(0, cut.top));
            botPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, sys.bottom), Math.max(0, cut.bottom));
            leftPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, sys.left), Math.max(0, cut.left));
            rightPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, sys.right), Math.max(0, cut.right));
            if (containerW > 0 && containerH > 0) {
                Insets ime = insets.getInsets(WindowInsets.Type.ime());
                imeBotPx = AlienInsetsTracker.dockedImeBottomPxFromInsets(
                    Math.max(0, ime.left), Math.max(0, ime.top),
                    Math.max(0, ime.right), Math.min(containerH, Math.max(0, ime.bottom)),
                    containerW, containerH);
            }
        } else {
            DisplayCutout dc = insets.getDisplayCutout();
            int cutTop = (dc != null) ? Math.max(0, dc.getSafeInsetTop()) : 0;
            int cutBot = (dc != null) ? Math.max(0, dc.getSafeInsetBottom()) : 0;
            int cutLeft = (dc != null) ? Math.max(0, dc.getSafeInsetLeft()) : 0;
            int cutRight = (dc != null) ? Math.max(0, dc.getSafeInsetRight()) : 0;
            topPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, insets.getSystemWindowInsetTop()), cutTop);
            botPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, insets.getSystemWindowInsetBottom()), cutBot);
            leftPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, insets.getSystemWindowInsetLeft()), cutLeft);
            rightPx = AlienInsetsTracker.maxMergeEdgePx(Math.max(0, insets.getSystemWindowInsetRight()), cutRight);
            if (containerW > 0 && containerH > 0 && rootContainer != null) {
                Rect vis = new Rect();
                rootContainer.getWindowVisibleDisplayFrame(vis);
                int occluded = Math.max(0, containerH - Math.max(0, vis.bottom));
                if (occluded > botPx) {
                    imeBotPx = AlienInsetsTracker.dockedImeBottomPxFromRect(
                        0, containerH - occluded, containerW, containerH, containerW, containerH);
                }
            }
        }
        pendingSafeTopPx = topPx;
        pendingSafeBotPx = botPx;
        pendingSafeLeftPx = leftPx;
        pendingSafeRightPx = rightPx;
        pendingImeBotPx = imeBotPx;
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

    private void scheduleViewportUpdate(boolean forceEnvInvalidate) {
        if (forceEnvInvalidate) {
            pendingEnvInvalidate = true;
        }
        if (viewportUpdatePosted || rootContainer == null) {
            return;
        }
        viewportUpdatePosted = true;
        rootContainer.post(applyViewportRunnable);
    }

    private void applyPendingViewport() {
        checkUiThread();
        viewportUpdatePosted = false;
        if (host == null || host.isClosed() || isDestroyed()) {
            return;
        }
        int w = (pendingWidthPx > 0) ? pendingWidthPx : rootContainer.getWidth();
        int h = (pendingHeightPx > 0) ? pendingHeightPx : rootContainer.getHeight();
        if (w <= 0 || h <= 0) {
            return;
        }
        WindowInsets rootInsets = rootContainer.getRootWindowInsets();
        if (rootInsets != null) {
            updateSafeInsets(rootInsets);
        }
        int topPx = Math.min(pendingSafeTopPx, h);
        int botPx = Math.min(pendingSafeBotPx, Math.max(0, h - topPx));
        int leftPx = Math.min(pendingSafeLeftPx, w);
        int rightPx = Math.min(pendingSafeRightPx, Math.max(0, w - leftPx));
        int imeBotPx = Math.min(pendingImeBotPx, h);
        boolean geomChanged = (w != lastWidthPx || h != lastHeightPx
            || topPx != lastSafeTopPx || botPx != lastSafeBotPx
            || leftPx != lastSafeLeftPx || rightPx != lastSafeRightPx
            || imeBotPx != lastImeBotPx);
        boolean doInvalidate = pendingEnvInvalidate;
        pendingEnvInvalidate = false;
        if (!geomChanged && !doInvalidate) {
            return;
        }
        float dmDensity = getResources().getDisplayMetrics().density;
        int scale = AlienInsetsTracker.computeScaleQ4FromPxPerDp(dmDensity > 0f ? dmDensity : 1.0f);
        int vpW = AlienInsetsTracker.pxToQ4Android(w, scale);
        int vpH = AlienInsetsTracker.pxToQ4Android(h, scale);
        int safeTopQ4 = AlienInsetsTracker.pxToQ4Android(topPx, scale);
        int safeBotQ4 = AlienInsetsTracker.pxToQ4Android(botPx, scale);
        int safeLeftQ4 = AlienInsetsTracker.pxToQ4Android(leftPx, scale);
        int safeRightQ4 = AlienInsetsTracker.pxToQ4Android(rightPx, scale);
        int imeBotQ4 = AlienInsetsTracker.pxToQ4Android(imeBotPx, scale);
        int rc;
        if (host.getProfile() == AmProtocol.PROFILE_WAVE3_V1) {
            if (doInvalidate) {
                host.getInsetsTracker().bumpGenerationForFontChange();
            }
            rc = host.sendViewportAndInsets(scale, vpW, vpH, safeTopQ4, safeBotQ4,
                safeLeftQ4, safeRightQ4, imeBotQ4);
        } else {
            rc = doInvalidate
                ? host.invalidateMeasureEnv(scale, vpW, vpH, safeTopQ4, safeBotQ4)
                : host.sendViewport(scale, vpW, vpH, safeTopQ4, safeBotQ4);
        }
        if (rc != AmProtocol.AM_OK) {
            throw new IllegalStateException("PulseFeed viewport failed: " + rc);
        }
        lastWidthPx = w;
        lastHeightPx = h;
        lastSafeTopPx = topPx;
        lastSafeBotPx = botPx;
        lastSafeLeftPx = leftPx;
        lastSafeRightPx = rightPx;
        lastImeBotPx = imeBotPx;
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
    protected void onCreate(Bundle savedInstanceState) {
        checkUiThread();
        super.onCreate(savedInstanceState);

        rootContainer = new FrameLayout(this);
        rootContainer.setLayoutParams(new ViewGroup.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT));
        setContentView(rootContainer);
        configureSystemBarsAppearance();

        AlienJniBridge.loadLibrary();
        backend = new AndroidViewBackend(this, rootContainer);
        host = new AlienMobileHost(0, backend, AlienJniBridge.SLAB_TIER_FEED);

        Intent intent = getIntent();
        boolean hasEmbeddedAot = AlienJniBridge.nativeHasEmbeddedAot();
        boolean preferAot = (intent != null)
            ? intent.getBooleanExtra(EXTRA_USE_AOT, hasEmbeddedAot)
            : hasEmbeddedAot;
        int loaded = AmProtocol.AM_ERR_INVALID;
        if (preferAot) {
            loaded = host.registerAot("pulse_feed");
            if (loaded != AmProtocol.AM_OK) {
                loaded = host.registerAot("default");
            }
            if (loaded == AmProtocol.AM_OK) {
                modeName = "aot";
            }
        }
        if (loaded != AmProtocol.AM_OK) {
            byte[] bytecode = readAssetBytes("pulse_feed.ambc");
            loaded = host.loadBytecode(bytecode);
            if (loaded != AmProtocol.AM_OK) {
                host.close();
                throw new IllegalStateException("Failed to load pulse_feed bytecode: " + loaded);
            }
            modeName = "vm";
        }
        Log.i(LOG_TAG, "AlienPulseFeedActivity initialized mode=" + modeName
            + " release=" + AlienJniBridge.nativeIsReleaseBuild()
            + " embeddedAot=" + hasEmbeddedAot);

        runBench = intent != null && intent.getBooleanExtra(EXTRA_BENCH_SCROLL, false);
        routeIncomingDeepLinkIntent(intent);
        rootContainer.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
            @Override
            public WindowInsets onApplyWindowInsets(View v, WindowInsets insets) {
                updateSafeInsets(insets);
                scheduleViewportUpdate(false);
                return insets;
            }
        });
        layoutChangeListener = new View.OnLayoutChangeListener() {
            @Override
            public void onLayoutChange(View v, int l, int t, int r, int b,
                                       int ol, int ot, int or_, int ob) {
                int w = r - l;
                int h = b - t;
                if (w > 0 && h > 0 && (w != pendingWidthPx || h != pendingHeightPx)) {
                    pendingWidthPx = w;
                    pendingHeightPx = h;
                    scheduleViewportUpdate(false);
                }
            }
        };
        rootContainer.addOnLayoutChangeListener(layoutChangeListener);
        rootContainer.requestApplyInsets();

        if (Build.VERSION.SDK_INT >= 33) {
            backCallback = new OnBackInvokedCallback() {
                @Override
                public void onBackInvoked() {
                    if (backend == null || host == null || host.isClosed()
                            || !backend.handleBackPressed()) {
                        finish();
                    }
                }
            };
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT, backCallback);
        }
    }

    @Override
    protected void onNewIntent(Intent intent) {
        checkUiThread();
        super.onNewIntent(intent);
        setIntent(intent);
        routeIncomingDeepLinkIntent(intent);
    }

    @Override
    protected void onStop() {
        checkUiThread();
        if (backend != null) {
            backend.cancelNavTransitionOverlay();
        }
        super.onStop();
    }

    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        checkUiThread();
        if (backend != null && host != null && !host.isClosed() && backend.handleBackPressed()) {
            return;
        }
        super.onBackPressed();
    }

    @Override
    public void onConfigurationChanged(Configuration newConfig) {
        checkUiThread();
        super.onConfigurationChanged(newConfig);
        if (backend != null && host != null && !host.isClosed()) {
            if (backend.refreshConfiguration(newConfig)) {
                if (lastWidthPx > 0 && lastHeightPx > 0) {
                    scheduleViewportUpdate(true);
                } else {
                    int rc = host.invalidateMeasureEnv();
                    if (rc != AmProtocol.AM_OK) {
                        throw new IllegalStateException("PulseFeed config invalidation failed: " + rc);
                    }
                }
            }
        }
    }

    /**
     * Execute the Android host-turn microbenchmark (32 warmup turns +
     * 3 timed runs x 500 scroll turns) across the mounted LAZY_LIST, posting
     * between runs so the Android UI Looper stays responsive (zero ANR risk)
     * while timing each turn synchronously and emitting honest multi-run JSON stats.
     */
    private void startScrollBenchmark() {
        final int totalFrames = BENCH_RUNS * BENCH_FRAMES;
        final long[] allSamplesNs = new long[totalFrames];
        final double[] runP50Us = new double[BENCH_RUNS];
        final long[] totalNsBox = new long[1];
        final int[] globalIdxBox = new int[1];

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
                    : Math.max(16, backend.pxToQ4(Math.max(1, lastHeightPx - lastSafeTopPx - lastSafeBotPx)));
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

                scheduleBenchRun(0, listNodeId, listVpHQ4, maxScroll,
                    allSamplesNs, runP50Us, totalNsBox, globalIdxBox);
            }
        };
        activeBenchStep = warmupStep;
        rootContainer.post(warmupStep);
    }

    private void scheduleBenchRun(final int run, final long listNodeId, final int listVpHQ4,
                                  final long maxScroll, final long[] allSamplesNs,
                                  final double[] runP50Us, final long[] totalNsBox,
                                  final int[] globalIdxBox) {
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
                    allSamplesNs[globalIdxBox[0]++] = dt;
                    totalNsBox[0] += dt;
                }
                Arrays.sort(runSamplesNs);
                runP50Us[run] = runSamplesNs[(BENCH_FRAMES * 50) / 100] / 1000.0;

                if (run + 1 < BENCH_RUNS) {
                    scheduleBenchRun(run + 1, listNodeId, listVpHQ4, maxScroll,
                        allSamplesNs, runP50Us, totalNsBox, globalIdxBox);
                } else {
                    emitBenchReport(allSamplesNs, runP50Us, totalNsBox[0]);
                }
            }
        };
        activeBenchStep = runStep;
        rootContainer.post(runStep);
    }

    private void emitBenchReport(long[] allSamplesNs, double[] runP50Us, long totalNs) {
        int totalFrames = BENCH_RUNS * BENCH_FRAMES;
        Arrays.sort(allSamplesNs);
        Arrays.sort(runP50Us);
        double p50Us = allSamplesNs[(totalFrames * 50) / 100] / 1000.0;
        double p95Us = allSamplesNs[(totalFrames * 95) / 100] / 1000.0;
        double p99Us = allSamplesNs[(totalFrames * 99) / 100] / 1000.0;
        double meanUs = (totalNs / (double) totalFrames) / 1000.0;
        double minUs = allSamplesNs[0] / 1000.0;
        double maxUs = allSamplesNs[totalFrames - 1] / 1000.0;
        double runP50MedianUs = runP50Us[BENCH_RUNS / 2];
        double runP50MinUs = runP50Us[0];
        double runP50MaxUs = runP50Us[BENCH_RUNS - 1];

        String json = String.format(
            Locale.US,
            "{\"bench\":\"%s\",\"workload\":\"pulse_feed_10k_scroll\",\"mode\":\"%s\","
                + "\"warmup_turns\":%d,\"runs\":%d,\"frames_per_run\":%d,\"total_frames\":%d,"
                + "\"mounted_views\":%d,\"p50_us\":%.2f,\"p95_us\":%.2f,\"p99_us\":%.2f,"
                + "\"run_p50_median_us\":%.2f,\"run_p50_min_us\":%.2f,\"run_p50_max_us\":%.2f,"
                + "\"mean_us\":%.2f,\"min_us\":%.2f,\"max_us\":%.2f}",
            BENCH_LABEL, modeName, BENCH_WARMUP, BENCH_RUNS, BENCH_FRAMES, totalFrames,
            backend.getMountedViewCount(), p50Us, p95Us, p99Us,
            runP50MedianUs, runP50MinUs, runP50MaxUs, meanUs, minUs, maxUs);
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
        if (rootContainer != null) {
            rootContainer.removeCallbacks(applyViewportRunnable);
            if (activeBenchStep != null) {
                rootContainer.removeCallbacks(activeBenchStep);
                activeBenchStep = null;
            }
            if (layoutChangeListener != null) {
                rootContainer.removeOnLayoutChangeListener(layoutChangeListener);
                layoutChangeListener = null;
            }
            rootContainer.setOnApplyWindowInsetsListener(null);
        }
        viewportUpdatePosted = false;
        if (Build.VERSION.SDK_INT >= 33 && backCallback != null) {
            getOnBackInvokedDispatcher().unregisterOnBackInvokedCallback(backCallback);
            backCallback = null;
        }
        if (host != null) {
            host.close();
            host = null;
        }
        if (backend != null) {
            backend.destroy();
            backend = null;
        }
        super.onDestroy();
    }

    private byte[] readAssetBytes(String assetName) {
        try (InputStream in = getAssets().open(assetName);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            byte[] buf = new byte[4096];
            int n;
            while ((n = in.read(buf)) != -1) {
                out.write(buf, 0, n);
            }
            return out.toByteArray();
        } catch (IOException e) {
            throw new IllegalStateException("Failed to load bundled asset: " + assetName, e);
        }
    }
}
