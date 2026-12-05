package com.alien.mobile.sdk;

import android.app.Activity;
import android.content.Intent;
import android.content.res.Configuration;
import android.os.Build;
import android.os.Bundle;
import android.os.Looper;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;

import com.alien.mobile.AlienJniBridge;
import com.alien.mobile.AlienMobileHost;
import com.alien.mobile.AlienViewReconciler;
import com.alien.mobile.AmProtocol;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Arrays;
import java.util.Locale;

/**
 * Android Activity hosting the 10,000-row virtualized pulse_feed Alien-Mobile app.
 *
 * Loads either an embedded release AOT module (when linked with
 * -DALIEN_MOBILE_ANDROID_EMBED_AOT or requested via --ez use_aot true) or
 * assets/pulse_feed.ambc for the dev register VM.
 *
 * Passing --ez bench_scroll true executes a synchronous Android host-turn
 * microbenchmark (32 warmup turns + 3 runs x 500 scroll turns) across the
 * 10,000-row feed and logs JSON p50/p95/p99 multi-run timings to
 * Log.i("AlienMobileBench", ...).
 */
public final class AlienPulseFeedActivity extends Activity {
    private static final String BENCH_TAG = "AlienMobileBench";
    private static final String BENCH_LABEL = "synchronous-android-host-turn-microbench";
    private static final String EXTRA_BENCH_SCROLL = "bench_scroll";
    private static final String EXTRA_USE_AOT = "use_aot";
    private static final int BENCH_WARMUP = 32;
    private static final int BENCH_RUNS = 3;
    private static final int BENCH_FRAMES = 500;

    private FrameLayout rootContainer;
    private AndroidViewBackend backend;
    private AlienMobileHost host;
    private int lastWidthPx = -1;
    private int lastHeightPx = -1;
    private boolean benchExecuted = false;
    private String modeName = "vm";
    private OnBackInvokedCallback backCallback;

    private static void checkUiThread() {
        Looper main = Looper.getMainLooper();
        if (main == null || main.getThread() != Thread.currentThread()) {
            throw new IllegalStateException("AlienPulseFeedActivity must run on the Android main UI thread");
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

        AlienJniBridge.loadLibrary();
        backend = new AndroidViewBackend(this, rootContainer);
        host = new AlienMobileHost(0, backend);

        Intent intent = getIntent();
        boolean preferAot = intent != null && intent.getBooleanExtra(EXTRA_USE_AOT, false);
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

        final boolean runBench = intent != null && intent.getBooleanExtra(EXTRA_BENCH_SCROLL, false);
        rootContainer.addOnLayoutChangeListener(new View.OnLayoutChangeListener() {
            @Override
            public void onLayoutChange(View v, int l, int t, int r, int b,
                                       int ol, int ot, int or_, int ob) {
                int w = r - l;
                int h = b - t;
                if (host != null && !host.isClosed() && w > 0 && h > 0
                        && (w != lastWidthPx || h != lastHeightPx)) {
                    int vpW = backend.pxToQ4(w);
                    int vpH = backend.pxToQ4(h);
                    int mounted = host.sendViewport(backend.scaleQ4(), vpW, vpH, 0, 0);
                    if (mounted != AmProtocol.AM_OK) {
                        throw new IllegalStateException("PulseFeed viewport failed: " + mounted);
                    }
                    lastWidthPx = w;
                    lastHeightPx = h;
                    if (runBench && !benchExecuted) {
                        benchExecuted = true;
                        rootContainer.post(new Runnable() {
                            @Override
                            public void run() {
                                runScrollBenchmark(vpH);
                            }
                        });
                    }
                }
            }
        });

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
                int rc;
                if (lastWidthPx > 0 && lastHeightPx > 0) {
                    rc = host.invalidateMeasureEnv(
                        backend.scaleQ4(),
                        backend.pxToQ4(lastWidthPx),
                        backend.pxToQ4(lastHeightPx),
                        0, 0);
                } else {
                    rc = host.invalidateMeasureEnv();
                }
                if (rc != AmProtocol.AM_OK) {
                    throw new IllegalStateException("PulseFeed config invalidation failed: " + rc);
                }
            }
        }
    }

    /**
     * Execute the synchronous Android host-turn microbenchmark (32 warmup turns +
     * 3 timed runs x 500 scroll turns) while driving ScrollView cleanly and
     * emitting honest multi-run JSON statistics.
     */
    private void runScrollBenchmark(int viewportHQ4) {
        checkUiThread();
        if (host == null || host.isClosed()) {
            return;
        }
        long listNodeId = findLazyListNodeId();
        if (listNodeId == 0L) {
            Log.e(BENCH_TAG, "{\"error\":\"LAZY_LIST root not mounted\"}");
            return;
        }
        AlienViewReconciler.ShadowNode listNode = host.getReconciler().getCommittedNode(listNodeId);
        long contentHQ4 = (listNode != null && listNode.contentHQ4 > 0L)
            ? listNode.contentHQ4 : (10000L * 640L);
        long maxScroll = Math.max(0L, contentHQ4 - viewportHQ4);
        long warmupStride = Math.max(64L, maxScroll / Math.max(1, BENCH_WARMUP));

        /* 32 untimed warmup turns driving ScrollView cleanly. */
        for (int i = 0; i < BENCH_WARMUP; i++) {
            long y = Math.min(maxScroll, (long) (i + 1) * warmupStride);
            int rc = host.sendScroll(listNodeId, y, viewportHQ4, 512);
            if (rc != AmProtocol.AM_OK) {
                Log.e(BENCH_TAG, "{\"error\":\"warmup scroll failed\",\"status\":" + rc + "}");
                return;
            }
            backend.syncScrollViewPosition(listNodeId, y);
        }

        int totalFrames = BENCH_RUNS * BENCH_FRAMES;
        long[] allSamplesNs = new long[totalFrames];
        double[] runP50Us = new double[BENCH_RUNS];
        long totalNs = 0L;
        int globalIdx = 0;

        for (int run = 0; run < BENCH_RUNS; run++) {
            /* Reset scroll position cleanly before each run. */
            int resetRc = host.sendScroll(listNodeId, 0L, viewportHQ4, 0);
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
                int rc = host.sendScroll(listNodeId, y, viewportHQ4, 1024);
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
                allSamplesNs[globalIdx++] = dt;
                totalNs += dt;
            }
            Arrays.sort(runSamplesNs);
            runP50Us[run] = runSamplesNs[(BENCH_FRAMES * 50) / 100] / 1000.0;
        }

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
        if (Build.VERSION.SDK_INT >= 33 && backCallback != null) {
            getOnBackInvokedDispatcher().unregisterOnBackInvokedCallback(backCallback);
            backCallback = null;
        }
        if (host != null) {
            host.close();
            host = null;
        }
        backend = null;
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
