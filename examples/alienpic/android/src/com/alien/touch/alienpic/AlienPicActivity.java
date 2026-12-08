package com.alien.touch.alienpic;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Insets;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import com.alien.touch.AlienJniBridge;
import com.alien.touch.AlienTouchHost;
import com.alien.touch.AlienNativeRegistries;
import com.alien.touch.AmProtocol;
import com.alien.touch.sdk.AndroidViewBackend;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;

/**
 * Single-source 3-screen AlienPic native Android 15 (Material 3) host Activity.
 * Loads the exact same compiled examples/alienpic/alienpic.aln bytecode (.ambc)
 * run by the iOS 26 UIKit host and the Wasm32 web PWA, mounts the native Material 3
 * "alienpic.world_card" view factory, and forwards deep links (alienpic://photo/:id).
 */
public final class AlienPicActivity extends Activity {
    private AlienTouchHost host;
    private AndroidViewBackend backend;
    private FrameLayout rootBox;
    private boolean vpSent;

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }

    private static String jsonField(String cfg, String key) {
        if (cfg == null) return "";
        String pat = "\"" + key + "\":\"";
        int i = cfg.indexOf(pat);
        if (i < 0) return "";
        int s = i + pat.length();
        int e = cfg.indexOf('"', s);
        return e > s ? cfg.substring(s, e) : "";
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        AlienJniBridge.loadLibrary();
        rootBox = new FrameLayout(this);
        rootBox.setBackgroundColor(0xFF141218);
        setContentView(rootBox);

        backend = new AndroidViewBackend(this, rootBox);
        registerWorldCardFactory(backend);

        host = new AlienTouchHost(
                0x3F,
                backend,
                AlienJniBridge.SLAB_TIER_FEED,
                AmProtocol.PROFILE_UI_V1);

        byte[] bc = readAsset("alienpic.ambc");
        if (bc != null) {
            host.loadBytecode(bc);
        }

        rootBox.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
            @Override
            public WindowInsets onApplyWindowInsets(View v, WindowInsets insets) {
                int w = v.getWidth();
                int h = v.getHeight();
                if (w > 0 && h > 0 && !vpSent) {
                    vpSent = true;
                    float d = getResources().getDisplayMetrics().density;
                    int scaleQ4 = Math.max(16, Math.round(d * 16f));
                    int st = 0;
                    int sb = 0;
                    if (Build.VERSION.SDK_INT >= 30) {
                        Insets sys = insets.getInsets(WindowInsets.Type.systemBars());
                        st = Math.round(sys.top / d);
                        sb = Math.round(sys.bottom / d);
                    }
                    host.sendViewport(scaleQ4, w, h, st, sb);
                    host.ackEffects();
                    dispatchDeepLink(getIntent());
                }
                return insets;
            }
        });
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        dispatchDeepLink(intent);
    }

    private void dispatchDeepLink(Intent intent) {
        if (intent == null || host == null) return;
        Uri u = intent.getData();
        if (u == null) return;
        String hostSeg = u.getHost() != null ? u.getHost() : "";
        String path = u.getPath() != null ? u.getPath() : "";
        String canonical = hostSeg.isEmpty() ? path : ("/" + hostSeg + path);
        if (canonical.startsWith("/")) {
            host.enqueueDeepLinkRoute(canonical);
            host.drainNextDeepLink();
            host.ackEffects();
        }
    }

    private void registerWorldCardFactory(AndroidViewBackend b) {
        b.getNativeViewRegistry().register("alienpic.world_card",
                new AlienNativeRegistries.NativeViewFactory<View>() {
                    @Override
                    public View create(String kind, String cfg,
                            final AlienNativeRegistries.NativeEventEmitter emit) {
                        LinearLayout card = new LinearLayout(AlienPicActivity.this);
                        card.setOrientation(LinearLayout.VERTICAL);
                        card.setPadding(dp(14), dp(12), dp(14), dp(12));

                        LinearLayout top = new LinearLayout(AlienPicActivity.this);
                        top.setOrientation(LinearLayout.HORIZONTAL);
                        top.setGravity(Gravity.CENTER_VERTICAL);

                        LinearLayout titles = new LinearLayout(AlienPicActivity.this);
                        titles.setOrientation(LinearLayout.VERTICAL);
                        TextView tvT = new TextView(AlienPicActivity.this);
                        tvT.setTextSize(15f);
                        tvT.setTypeface(Typeface.DEFAULT_BOLD);
                        TextView tvS = new TextView(AlienPicActivity.this);
                        tvS.setTextSize(11f);
                        titles.addView(tvT);
                        titles.addView(tvS);
                        top.addView(titles, new LinearLayout.LayoutParams(
                                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

                        Button saveBtn = new Button(AlienPicActivity.this);
                        saveBtn.setAllCaps(false);
                        saveBtn.setTextSize(12f);
                        saveBtn.setPadding(dp(12), dp(4), dp(12), dp(4));
                        top.addView(saveBtn, new LinearLayout.LayoutParams(
                                ViewGroup.LayoutParams.WRAP_CONTENT, dp(34)));
                        card.addView(top);

                        TextView stats = new TextView(AlienPicActivity.this);
                        stats.setTextSize(11f);
                        stats.setTypeface(Typeface.MONOSPACE);
                        stats.setGravity(Gravity.CENTER);
                        stats.setPadding(dp(8), dp(6), dp(8), dp(6));
                        LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(
                                ViewGroup.LayoutParams.MATCH_PARENT,
                                ViewGroup.LayoutParams.WRAP_CONTENT);
                        slp.topMargin = dp(8);
                        card.addView(stats, slp);

                        card.setTag(new Object[] { tvT, tvS, stats, saveBtn, emit });
                        updateConfig(card, cfg);
                        return card;
                    }

                    @Override
                    public void updateConfig(View view, String cfg) {
                        Object[] refs = (Object[]) view.getTag();
                        TextView tvT = (TextView) refs[0];
                        TextView tvS = (TextView) refs[1];
                        TextView stats = (TextView) refs[2];
                        Button saveBtn = (Button) refs[3];
                        final AlienNativeRegistries.NativeEventEmitter emit =
                                (AlienNativeRegistries.NativeEventEmitter) refs[4];

                        String world = jsonField(cfg, "world");
                        String author = jsonField(cfg, "author");
                        String grav = jsonField(cfg, "gravity");
                        String atmo = jsonField(cfg, "atmosphere");
                        String likes = jsonField(cfg, "likes");
                        String pidStr = jsonField(cfg, "post_id").replaceAll("[^0-9]", "");
                        final int pid = pidStr.isEmpty() ? 0 : Integer.parseInt(pidStr);
                        final boolean saved = "1".equals(jsonField(cfg, "bookmarked"));
                        boolean dark = !"0".equals(jsonField(cfg, "dark"));

                        GradientDrawable bg = new GradientDrawable();
                        bg.setColor(dark ? 0xFF211F26 : 0xFFF7F2FA);
                        bg.setCornerRadius(dp(16));
                        bg.setStroke(Math.max(1, dp(1)), dark ? 0xFF49454F : 0xFFCAC4D0);
                        view.setBackground(bg);

                        tvT.setText((world.isEmpty() ? "Alien World" : world) + " Telemetry");
                        tvT.setTextColor(dark ? 0xFFE6E0E9 : 0xFF1D1B20);
                        tvS.setText((author.isEmpty() ? "@explorer" : author)
                                + " \u00b7 Native Android M3 Bridge");
                        tvS.setTextColor(dark ? 0xFFCAC4D0 : 0xFF49454F);

                        stats.setText("Gravity " + grav + "  |  Atmo " + atmo + "  |  Likes " + likes);
                        stats.setTextColor(dark ? 0xFFD0BCFF : 0xFF6750A4);
                        GradientDrawable sbg = new GradientDrawable();
                        sbg.setColor(dark ? 0x1AFFFFFF : 0x146750A4);
                        sbg.setCornerRadius(dp(10));
                        stats.setBackground(sbg);

                        GradientDrawable pill = new GradientDrawable();
                        pill.setCornerRadius(dp(17));
                        pill.setColor(saved ? (dark ? 0xFF1E4635 : 0xFFC8E6C9)
                                : (dark ? 0xFF4F378B : 0xFF6750A4));
                        saveBtn.setBackground(pill);
                        saveBtn.setText(saved ? "Saved" : "Save");
                        saveBtn.setTextColor(saved ? (dark ? 0xFFA7F3D0 : 0xFF1B5E20) : Color.WHITE);
                        saveBtn.setOnClickListener(new View.OnClickListener() {
                            @Override
                            public void onClick(View v) {
                                emit.emit(1, pid, 0, saved ? "{\"bookmarked\":\"0\"}" : "{\"bookmarked\":\"1\"}");
                            }
                        });
                    }

                    @Override
                    public void destroy(View view) {
                        Object[] refs = (Object[]) view.getTag();
                        if (refs != null && refs.length > 3 && refs[3] instanceof Button) {
                            ((Button) refs[3]).setOnClickListener(null);
                        }
                    }
                });
        host.registerNativeViewFactory("alienpic.db_bridge",
                new AlienNativeRegistries.ViewFactory() {
                    @Override
                    public View create(String kind, long nodeId) {
                        TextView tv = new TextView(AlienPicActivity.this);
                        tv.setTextSize(11f);
                        tv.setTextColor(0xFF2DD4BF);
                        tv.setPadding(dp(12), 0, dp(12), 0);
                        tv.setGravity(Gravity.CENTER_VERTICAL);
                        tv.setText("AlienDB \u00b7 touch.bridge.db.v1");
                        return tv;
                    }

                    @Override
                    public void update(View view, String cfg, AlienNativeRegistries.EventEmitter emit) {
                        String tx = jsonField(cfg, "tx");
                        ((TextView) view).setText("AlienDB \u00b7 tx #" + (tx.isEmpty() ? "0" : tx)
                                + " \u00b7 touch.bridge.db.v1");
                    }

                    @Override
                    public void destroy(View view) { }
                });
    }

    private byte[] readAsset(String name) {
        try (InputStream is = getAssets().open(name);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = is.read(buf)) > 0) out.write(buf, 0, n);
            return out.toByteArray();
        } catch (Exception e) {
            return null;
        }
    }

    @Override
    protected void onDestroy() {
        if (host != null) {
            host.close();
            host = null;
        }
        super.onDestroy();
    }
}
