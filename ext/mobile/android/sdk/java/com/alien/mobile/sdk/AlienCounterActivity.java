package com.alien.mobile.sdk;

import android.app.Activity;
import android.content.res.Configuration;
import android.os.Build;
import android.os.Bundle;
import android.os.Looper;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;

import com.alien.mobile.AlienJniBridge;
import com.alien.mobile.AlienMobileHost;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;

/**
 * Minimal Android Activity hosting the bundled counter.ambc Alien-Mobile app.
 * All host/engine calls run on the Android UI thread.
 */
public final class AlienCounterActivity extends Activity {
    private FrameLayout rootContainer;
    private AndroidViewBackend backend;
    private AlienMobileHost host;
    private int lastWidthPx = -1;
    private int lastHeightPx = -1;
    private OnBackInvokedCallback backCallback;

    private static void checkUiThread() {
        Looper main = Looper.getMainLooper();
        if (main == null || main.getThread() != Thread.currentThread()) {
            throw new IllegalStateException("AlienCounterActivity must run on the Android main UI thread");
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
        byte[] bytecode = readAssetBytes("counter.ambc");
        host = new AlienMobileHost(0, backend);
        int loaded = host.loadBytecode(bytecode);
        if (loaded != 0) {
            host.close();
            throw new IllegalStateException("Failed to load counter bytecode: " + loaded);
        }

        rootContainer.addOnLayoutChangeListener((v, l, t, r, b, ol, ot, or_, ob) -> {
            int w = r - l;
            int h = b - t;
            if (host != null && !host.isClosed() && w > 0 && h > 0
                    && (w != lastWidthPx || h != lastHeightPx)) {
                int mounted = host.sendViewport(backend.scaleQ4(), backend.pxToQ4(w), backend.pxToQ4(h), 0, 0);
                if (mounted != 0) throw new IllegalStateException("Counter viewport failed: " + mounted);
                lastWidthPx = w;
                lastHeightPx = h;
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
                int rc = (lastWidthPx > 0 && lastHeightPx > 0)
                    ? host.invalidateMeasureEnv(
                        backend.scaleQ4(),
                        backend.pxToQ4(lastWidthPx),
                        backend.pxToQ4(lastHeightPx), 0, 0)
                    : host.invalidateMeasureEnv();
                if (rc != 0) {
                    throw new IllegalStateException("Counter config invalidation failed: " + rc);
                }
            }
        }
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
