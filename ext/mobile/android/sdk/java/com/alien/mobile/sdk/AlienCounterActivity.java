package com.alien.mobile.sdk;

import android.app.Activity;
import android.content.Intent;
import android.content.res.Configuration;
import android.graphics.Insets;
import android.os.Build;
import android.os.Bundle;
import android.os.Looper;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.widget.FrameLayout;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;

import com.alien.mobile.AlienJniBridge;
import com.alien.mobile.AlienMobileHost;
import com.alien.mobile.AmProtocol;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;

/**
 * Minimal Android Activity hosting the bundled counter.ambc Alien-Mobile app
 * (or a named "counter" AOT module when requested via --ez use_aot true).
 * All host/engine calls run on the Android UI thread.
 */
public final class AlienCounterActivity extends Activity {
    private static final String EXTRA_USE_AOT = "use_aot";

    private FrameLayout rootContainer;
    private AndroidViewBackend backend;
    private AlienMobileHost host;
    private View.OnLayoutChangeListener layoutChangeListener;
    private boolean viewportUpdatePosted = false;
    private boolean pendingEnvInvalidate = false;
    private int pendingWidthPx = -1;
    private int pendingHeightPx = -1;
    private int pendingSafeTopPx = 0;
    private int pendingSafeBotPx = 0;
    private int lastWidthPx = -1;
    private int lastHeightPx = -1;
    private int lastSafeTopPx = -1;
    private int lastSafeBotPx = -1;
    private OnBackInvokedCallback backCallback;

    private final Runnable applyViewportRunnable = new Runnable() {
        @Override
        public void run() {
            applyPendingViewport();
        }
    };

    private static void checkUiThread() {
        Looper main = Looper.getMainLooper();
        if (main == null || main.getThread() != Thread.currentThread()) {
            throw new IllegalStateException("AlienCounterActivity must run on the Android main UI thread");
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
        int topPx;
        int botPx;
        if (Build.VERSION.SDK_INT >= 30) {
            Insets bars = insets.getInsets(
                WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            topPx = Math.max(0, bars.top);
            botPx = Math.max(0, bars.bottom);
        } else {
            topPx = Math.max(0, insets.getSystemWindowInsetTop());
            botPx = Math.max(0, insets.getSystemWindowInsetBottom());
        }
        pendingSafeTopPx = topPx;
        pendingSafeBotPx = botPx;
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
        boolean geomChanged = (w != lastWidthPx || h != lastHeightPx
            || topPx != lastSafeTopPx || botPx != lastSafeBotPx);
        boolean doInvalidate = pendingEnvInvalidate;
        pendingEnvInvalidate = false;
        if (!geomChanged && !doInvalidate) {
            return;
        }
        int scale = backend.scaleQ4();
        int vpW = backend.pxToQ4(w);
        int vpH = backend.pxToQ4(h);
        int safeTopQ4 = backend.pxToQ4(topPx);
        int safeBotQ4 = backend.pxToQ4(botPx);
        int rc = doInvalidate
            ? host.invalidateMeasureEnv(scale, vpW, vpH, safeTopQ4, safeBotQ4)
            : host.sendViewport(scale, vpW, vpH, safeTopQ4, safeBotQ4);
        if (rc != AmProtocol.AM_OK) {
            throw new IllegalStateException("Counter viewport failed: " + rc);
        }
        lastWidthPx = w;
        lastHeightPx = h;
        lastSafeTopPx = topPx;
        lastSafeBotPx = botPx;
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
        host = new AlienMobileHost(0, backend, AlienJniBridge.SLAB_TIER_COMPACT);

        Intent intent = getIntent();
        boolean preferAot = intent != null && intent.getBooleanExtra(EXTRA_USE_AOT, false);
        int loaded = AmProtocol.AM_ERR_INVALID;
        if (preferAot) {
            loaded = host.registerAot("counter");
        }
        if (loaded != AmProtocol.AM_OK) {
            byte[] bytecode = readAssetBytes("counter.ambc");
            loaded = host.loadBytecode(bytecode);
            if (loaded != AmProtocol.AM_OK) {
                host.close();
                throw new IllegalStateException("Failed to load counter bytecode: " + loaded);
            }
        }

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
                        throw new IllegalStateException("Counter config invalidation failed: " + rc);
                    }
                }
            }
        }
    }

    @Override
    protected void onDestroy() {
        checkUiThread();
        if (rootContainer != null) {
            rootContainer.removeCallbacks(applyViewportRunnable);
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
