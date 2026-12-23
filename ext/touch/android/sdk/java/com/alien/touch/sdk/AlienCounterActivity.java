package com.alien.touch.sdk;

import android.content.Intent;
import android.graphics.Insets;
import android.os.Build;
import android.view.WindowInsets;

import com.alien.touch.AlienJniBridge;

/**
 * Minimal Android Activity hosting the bundled counter.ambc AlienTouch app
 * (or a named "counter" AOT module when requested via --ez use_aot true).
 * All host/engine calls run on the Android UI thread.
 */
public final class AlienCounterActivity extends AndroidViewTypes.HostActivity {
    private static final String EXTRA_USE_AOT = "use_aot";

    @Override
    String label() {
        return "Counter";
    }

    @Override
    int slabTier() {
        return AlienJniBridge.SLAB_TIER_COMPACT;
    }

    @Override
    void onHostCreated() {
        Intent intent = getIntent();
        loadApp(intent != null && intent.getBooleanExtra(EXTRA_USE_AOT, false), "counter", "counter");
    }

    @Override
    @SuppressWarnings("deprecation")
    void readInsets(WindowInsets insets) {
        if (Build.VERSION.SDK_INT >= 30) {
            Insets bars = insets.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
            viewport[0] = bars.top;
            viewport[1] = bars.bottom;
        } else {
            viewport[0] = insets.getSystemWindowInsetTop();
            viewport[1] = insets.getSystemWindowInsetBottom();
        }
    }
}
