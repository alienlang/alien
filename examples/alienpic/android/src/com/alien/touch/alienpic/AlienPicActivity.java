package com.alien.touch.alienpic;

import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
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
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Single-source 3-screen AlienPic 2.2 native Android 15 (Material 3) host Activity.
 * Loads the exact same compiled examples/alienpic/alienpic.aln bytecode (.ambc)
 * run by the iOS 26 UIKit host and the Wasm32 web PWA, mounts the native Material 3
 * "alienpic.world_card" and "alienpic.db_bridge" factories, wires touch.bridge.db.v1
 * (persistence + fold-v1 BM25 search + 60-bit HLC LWW peer sync), and forwards deep links.
 */
public final class AlienPicActivity extends Activity {
    private static final String DB_PREFS = "alienpic_db_v2";
    private static final String[] WORLDS = {
        "Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"
    };
    private static final String[] CREATORS = {
        "Zorp", "Xen", "Nova", "Lux", "Krix", "Vix",
        "Luma", "Kira", "Dex", "Syla", "Talo", "Mira"
    };
    private static final int SEED_PHOTOS = 24;

    private AlienTouchHost host;
    private AndroidViewBackend backend;
    private FrameLayout rootBox;
    private boolean vpSent;
    private AlienPicLocalDb localDb;
    private TextView dbStatusView;
    private AlienNativeRegistries.NativeEventEmitter dbEventEmitter;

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

        localDb = new AlienPicLocalDb(getSharedPreferences(DB_PREFS, MODE_PRIVATE));
        backend = new AndroidViewBackend(this, rootBox);
        registerWorldCardFactory(backend);
        registerDbBridge(backend);

        host = new AlienTouchHost(
                0x3F,
                backend,
                AlienJniBridge.SLAB_TIER_FEED,
                AmProtocol.PROFILE_UI_V1);

        host.setEffectHandler(new AlienTouchHost.EffectHandler() {
            @Override
            public void onEffects(final AmProtocol.AmEffectPacket packet) {
                if (packet == null || packet.effects == null) return;
                for (int i = 0; i < packet.effects.size(); i++) {
                    final AmProtocol.AmEffectRecord rec = packet.effects.get(i);
                    if (rec.kind != AmProtocol.EFF_NATIVE || rec.payloadUtf8 == null) continue;
                    int nul = rec.payloadUtf8.indexOf('\0');
                    if (nul <= 0) continue;
                    final String svc = rec.payloadUtf8.substring(0, nul);
                    final String body = rec.payloadUtf8.substring(nul + 1);
                    final long codeEpoch = packet.codeEpoch;
                    rootBox.post(new Runnable() {
                        @Override
                        public void run() {
                            if (host == null) return;
                            backend.getNativeEffectRegistry().dispatch(
                                    rec.effectId, svc, body,
                                    new AlienNativeRegistries.EffectCompletion() {
                                        @Override
                                        public void complete(int status, String detail) {
                                            if (host != null) {
                                                host.sendEffectResult(rec.effectId, status, codeEpoch, detail);
                                            }
                                        }
                                    });
                        }
                    });
                }
            }
        });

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

                        GradientDrawable cardBg = new GradientDrawable();
                        cardBg.setCornerRadius(dp(16));
                        card.setBackground(cardBg);
                        GradientDrawable statsBg = new GradientDrawable();
                        statsBg.setCornerRadius(dp(10));
                        stats.setBackground(statsBg);
                        GradientDrawable pillBg = new GradientDrawable();
                        pillBg.setCornerRadius(dp(17));
                        saveBtn.setBackground(pillBg);

                        card.setTag(new Object[] { tvT, tvS, stats, saveBtn, emit, cardBg, statsBg, pillBg });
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
                        GradientDrawable cardBg = (GradientDrawable) refs[5];
                        GradientDrawable statsBg = (GradientDrawable) refs[6];
                        GradientDrawable pillBg = (GradientDrawable) refs[7];

                        String world = jsonField(cfg, "world");
                        String author = jsonField(cfg, "author");
                        String grav = jsonField(cfg, "gravity");
                        String atmo = jsonField(cfg, "atmosphere");
                        String likes = jsonField(cfg, "likes");
                        String rawPid = jsonField(cfg, "post_id");
                        long parsedPid = 0L;
                        for (int i = 0; i < rawPid.length(); i++) {
                            char c = rawPid.charAt(i);
                            if (c >= '0' && c <= '9') {
                                if (parsedPid <= (Integer.MAX_VALUE - (c - '0')) / 10L) {
                                    parsedPid = parsedPid * 10L + (c - '0');
                                } else {
                                    parsedPid = Integer.MAX_VALUE;
                                    break;
                                }
                            }
                        }
                        final int pid = (int) parsedPid;
                        final boolean saved = "1".equals(jsonField(cfg, "bookmarked"));
                        boolean dark = !"0".equals(jsonField(cfg, "dark"));

                        cardBg.setColor(dark ? 0xFF211F26 : 0xFFF7F2FA);
                        cardBg.setStroke(Math.max(1, dp(1)), dark ? 0xFF49454F : 0xFFCAC4D0);

                        tvT.setText((world.isEmpty() ? "Alien World" : world) + " Telemetry");
                        tvT.setTextColor(dark ? 0xFFE6E0E9 : 0xFF1D1B20);
                        tvS.setText((author.isEmpty() ? "@explorer" : author)
                                + " \u00b7 Native Android M3 Bridge");
                        tvS.setTextColor(dark ? 0xFFCAC4D0 : 0xFF49454F);

                        stats.setText("Gravity " + grav + "  |  Atmo " + atmo + "  |  Likes " + likes);
                        stats.setTextColor(dark ? 0xFFD0BCFF : 0xFF6750A4);
                        statsBg.setColor(dark ? 0x1AFFFFFF : 0x146750A4);

                        pillBg.setColor(saved ? (dark ? 0xFF1E4635 : 0xFFC8E6C9)
                                : (dark ? 0xFF4F378B : 0xFF6750A4));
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
    }

    private void updateDbBanner(String cfgTx) {
        if (dbStatusView == null || localDb == null) return;
        int tx = localDb.tx;
        if (cfgTx != null && !cfgTx.isEmpty()) {
            try { tx = Math.max(tx, Integer.parseInt(cfgTx)); } catch (NumberFormatException ignored) { }
        }
        String hlc = localDb.syncMerges > 0 ? (" \u00b7 HLC " + localDb.syncMerges) : "";
        dbStatusView.setText("AlienDB Mobile \u00b7 " + SEED_PHOTOS + " \u00b7 tx #" + tx
                + hlc + " \u00b7 touch.bridge.db.v1");
    }

    private void emitDbEvent(final int op, final int a1, final int a2, final String txt) {
        final AlienNativeRegistries.NativeEventEmitter em = dbEventEmitter;
        if (em == null || rootBox == null) return;
        rootBox.post(new Runnable() {
            @Override
            public void run() {
                if (host != null && dbEventEmitter == em) {
                    em.emit(op, a1 & 0xFFFFFFFFL, a2, txt != null ? txt : "");
                }
            }
        });
    }

    private void hydrateDbToUi() {
        if (localDb == null) return;
        for (int pid : localDb.likes) emitDbEvent(1, pid, 0, "");
        for (int pid : localDb.unlikes) emitDbEvent(6, pid, 0, "");
        for (int pid : localDb.saved) emitDbEvent(2, pid, 0, "");
        for (int uid : localDb.follows) emitDbEvent(3, uid, 0, "");
        for (String[] cm : localDb.comments) {
            int cpid = AlienPicLocalDb.parseIntSafe(cm[0], -1);
            if (cpid >= 0) emitDbEvent(4, cpid, 0, cm[1]);
        }
        if (localDb.syncMerges > 0) emitDbEvent(8, localDb.syncMerges, 0, "");
        emitDbEvent(5, localDb.tx, SEED_PHOTOS, "");
    }

    private void registerDbBridge(AndroidViewBackend b) {
        b.getNativeViewRegistry().register("alienpic.db_bridge",
                new AlienNativeRegistries.NativeViewFactory<View>() {
                    @Override
                    public View create(String kind, String initialConfig,
                            AlienNativeRegistries.NativeEventEmitter emit) {
                        TextView tv = new TextView(AlienPicActivity.this);
                        tv.setTextSize(11f);
                        tv.setTextColor(0xFF2DD4BF);
                        tv.setPadding(dp(12), 0, dp(12), 0);
                        tv.setGravity(Gravity.CENTER_VERTICAL);
                        dbStatusView = tv;
                        dbEventEmitter = emit;
                        updateDbBanner(jsonField(initialConfig, "tx"));
                        hydrateDbToUi();
                        return tv;
                    }

                    @Override
                    public void updateConfig(View view, String cfg) {
                        updateDbBanner(jsonField(cfg, "tx"));
                    }

                    @Override
                    public void destroy(View view) {
                        if (dbStatusView == view) {
                            dbStatusView = null;
                            dbEventEmitter = null;
                        }
                    }
                });

        b.getNativeEffectRegistry().register("touch.bridge.db.v1",
                new AlienNativeRegistries.NativeEffectHandler() {
                    @Override
                    public void handle(long effectId, String serviceId, String body,
                            AlienNativeRegistries.EffectCompletion done) {
                        String store = jsonField(body, "store");
                        String mode = jsonField(body, "mode");
                        String query = jsonField(body, "query");
                        if (store.isEmpty() || mode.isEmpty() || query.isEmpty()) {
                            done.complete(-26, "");
                            return;
                        }
                        if (query.startsWith("search:")) {
                            int[] top = new int[] { 0, -1 };
                            String topTitle = localDb.searchBm25(query.substring(7), top);
                            emitDbEvent(7, top[0], top[1], topTitle);
                            done.complete(0, "bm25:" + top[0]);
                            return;
                        }
                        String syncRes = localDb.applyMutation(query);
                        updateDbBanner("");
                        if (syncRes != null) {
                            String[] sp = syncRes.split(":");
                            if (sp.length >= 3) {
                                int pid = Integer.parseInt(sp[1]);
                                if ("like".equals(sp[0])) {
                                    emitDbEvent("1".equals(sp[2]) ? 1 : 6, pid, 0, "");
                                }
                                emitDbEvent(8, localDb.syncMerges, pid, "");
                            }
                        }
                        done.complete(0, "db:tx=" + localDb.tx);
                    }
                });
    }

    /** SharedPreferences-backed AlienPic 2.2 local DB with BM25 search & HLC LWW register merge. */
    private static final class AlienPicLocalDb {
        private final SharedPreferences prefs;
        int tx;
        int syncMerges;
        long hlcClock;
        final List<Integer> likes = new ArrayList<Integer>();
        final List<Integer> unlikes = new ArrayList<Integer>();
        final List<Integer> saved = new ArrayList<Integer>();
        final List<Integer> follows = new ArrayList<Integer>();
        final List<String[]> comments = new ArrayList<String[]>();
        final Map<String, Long> regHlc = new HashMap<String, Long>();
        final Map<String, String> regPeer = new HashMap<String, String>();

        AlienPicLocalDb(SharedPreferences prefs) {
            this.prefs = prefs;
            this.tx = prefs.getInt("tx", 0);
            this.syncMerges = prefs.getInt("sync_merges", 0);
            this.hlcClock = prefs.getLong("hlc_clock", 1000L);
            loadIntCsv("likes", likes);
            loadIntCsv("unlikes", unlikes);
            loadIntCsv("saved", saved);
            loadIntCsv("follows", follows);
            String rawCm = prefs.getString("comments", "");
            if (!rawCm.isEmpty()) {
                for (String line : rawCm.split("\n")) {
                    int sep = line.indexOf('|');
                    if (sep > 0) comments.add(new String[] { line.substring(0, sep), line.substring(sep + 1) });
                }
            }
        }

        private void loadIntCsv(String k, List<Integer> out) {
            String raw = prefs.getString(k, "");
            if (raw.isEmpty()) return;
            for (String p : raw.split(",")) {
                try { out.add(Integer.parseInt(p.trim())); } catch (NumberFormatException ignored) { }
            }
        }

        private static String joinIntCsv(List<Integer> xs) {
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < xs.size(); i++) {
                if (i > 0) sb.append(',');
                sb.append(xs.get(i));
            }
            return sb.toString();
        }

        private void persist() {
            StringBuilder cm = new StringBuilder();
            for (int i = 0; i < comments.size(); i++) {
                if (i > 0) cm.append('\n');
                cm.append(comments.get(i)[0]).append('|').append(comments.get(i)[1].replace('\n', ' '));
            }
            prefs.edit()
                    .putInt("tx", tx)
                    .putInt("sync_merges", syncMerges)
                    .putLong("hlc_clock", hlcClock)
                    .putString("likes", joinIntCsv(likes))
                    .putString("unlikes", joinIntCsv(unlikes))
                    .putString("saved", joinIntCsv(saved))
                    .putString("follows", joinIntCsv(follows))
                    .putString("comments", cm.toString())
                    .apply();
        }

        private static List<String> tokenize(String s) {
            List<String> out = new ArrayList<String>();
            StringBuilder cur = new StringBuilder();
            String lo = s.toLowerCase(Locale.US);
            for (int i = 0; i < lo.length(); i++) {
                char c = lo.charAt(i);
                if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9')) {
                    cur.append(c);
                } else if (cur.length() > 0) {
                    out.add(cur.toString());
                    cur.setLength(0);
                }
            }
            if (cur.length() > 0) out.add(cur.toString());
            return out;
        }

        String searchBm25(String query, int[] countAndTopId) {
            Set<String> qTerms = new HashSet<String>(tokenize(query));
            if (qTerms.isEmpty()) {
                countAndTopId[0] = 0;
                countAndTopId[1] = -1;
                return "";
            }
            List<List<String>> docToks = new ArrayList<List<String>>(SEED_PHOTOS);
            String[] titles = new String[SEED_PHOTOS];
            int totalLen = 0;
            for (int i = 0; i < SEED_PHOTOS; i++) {
                String w = WORLDS[i % WORLDS.length];
                String c = CREATORS[i % CREATORS.length];
                titles[i] = w + " #" + i + " by @" + c.toLowerCase(Locale.US);
                StringBuilder txt = new StringBuilder();
                txt.append(w).append(' ').append(c).append(" photo ").append(i).append(" alien cosmos");
                for (String[] cm : comments) {
                    if (parseIntSafe(cm[0], -1) == i) txt.append(' ').append(cm[1]);
                }
                List<String> toks = tokenize(txt.toString());
                docToks.add(toks);
                totalLen += toks.size();
            }
            double avgdl = Math.max(1.0, (double) totalLen / SEED_PHOTOS);
            Map<String, Integer> df = new HashMap<String, Integer>();
            for (String t : qTerms) {
                int c = 0;
                for (int i = 0; i < SEED_PHOTOS; i++) {
                    for (String tok : docToks.get(i)) {
                        if (tok.equals(t) || tok.startsWith(t)) { c++; break; }
                    }
                }
                df.put(t, c);
            }
            final double[] scores = new double[SEED_PHOTOS];
            List<Integer> hits = new ArrayList<Integer>();
            for (int i = 0; i < SEED_PHOTOS; i++) {
                double sc = 0.0;
                double dl = docToks.get(i).size();
                for (String t : qTerms) {
                    int tf = 0;
                    for (String tok : docToks.get(i)) {
                        if (tok.equals(t) || tok.startsWith(t)) tf++;
                    }
                    if (tf > 0) {
                        int dfi = df.get(t);
                        double idf = Math.log((SEED_PHOTOS - dfi + 0.5) / (dfi + 0.5) + 1.0);
                        sc += idf * ((tf * 2.2) / (tf + 1.2 * (0.25 + 0.75 * dl / avgdl)));
                    }
                }
                scores[i] = sc;
                if (sc > 0.0) hits.add(i);
            }
            Collections.sort(hits, new Comparator<Integer>() {
                @Override
                public int compare(Integer a, Integer b) {
                    double d = scores[b] - scores[a];
                    if (Math.abs(d) > 1e-9) return d > 0 ? 1 : -1;
                    return a - b;
                }
            });
            countAndTopId[0] = hits.size();
            if (hits.isEmpty()) {
                countAndTopId[1] = -1;
                return "";
            }
            int top = hits.get(0);
            countAndTopId[1] = top;
            return titles[top];
        }

        private static void toggle(List<Integer> list, int v) {
            int idx = list.indexOf(Integer.valueOf(v));
            if (idx >= 0) list.remove(idx); else list.add(v);
        }

        String applyMutation(String query) {
            hlcClock++;
            tx++;
            String syncOut = null;
            if (query.startsWith("like:")) {
                int pid = parseIntSafe(query.substring(5), -1);
                if (pid >= 0) {
                    unlikes.remove(Integer.valueOf(pid));
                    if (!likes.contains(pid)) likes.add(pid);
                    regHlc.put("like:" + pid, hlcClock);
                    regPeer.put("like:" + pid, "android-local");
                }
            } else if (query.startsWith("unlike:")) {
                int pid = parseIntSafe(query.substring(7), -1);
                if (pid >= 0) {
                    likes.remove(Integer.valueOf(pid));
                    if (!unlikes.contains(pid)) unlikes.add(pid);
                    regHlc.put("like:" + pid, hlcClock);
                    regPeer.put("like:" + pid, "android-local");
                }
            } else if (query.startsWith("bookmark:")) {
                int pid = parseIntSafe(query.substring(9), -1);
                if (pid >= 0) toggle(saved, pid);
            } else if (query.startsWith("follow:")) {
                int uid = parseIntSafe(query.substring(7), -1);
                if (uid >= 0) toggle(follows, uid);
            } else if (query.startsWith("comment:")) {
                String rest = query.substring(8);
                int sep = rest.indexOf(':');
                if (sep > 0) {
                    int pid = parseIntSafe(rest.substring(0, sep), -1);
                    String body = rest.substring(sep + 1);
                    if (pid >= 0 && !body.isEmpty()) {
                        comments.add(new String[] { String.valueOf(pid), body });
                    }
                }
            } else if (query.startsWith("sync_remote:")) {
                String[] parts = query.split(":", 6);
                if (parts.length >= 4) {
                    String kind = parts[1];
                    int pid = parseIntSafe(parts[2], -1);
                    String val = parts[3];
                    long rHlc = parts.length >= 5 ? parseLongSafe(parts[4], hlcClock + 10L) : (hlcClock + 10L);
                    String peer = parts.length >= 6 ? parts[5] : "peer";
                    if (pid >= 0) {
                        String key = kind + ":" + pid;
                        Long prevHlc = regHlc.get(key);
                        String prevPeer = regPeer.get(key);
                        boolean wins = (prevHlc == null) || (rHlc > prevHlc.longValue())
                                || (rHlc == prevHlc.longValue() && peer.compareTo(prevPeer != null ? prevPeer : "") >= 0);
                        if (wins) {
                            hlcClock = Math.max(hlcClock, rHlc) + 1L;
                            regHlc.put(key, rHlc);
                            regPeer.put(key, peer);
                            if ("like".equals(kind)) {
                                if ("1".equals(val)) {
                                    unlikes.remove(Integer.valueOf(pid));
                                    if (!likes.contains(pid)) likes.add(pid);
                                } else {
                                    likes.remove(Integer.valueOf(pid));
                                    if (!unlikes.contains(pid)) unlikes.add(pid);
                                }
                            }
                            syncMerges++;
                            syncOut = kind + ":" + pid + ":" + val;
                        }
                    }
                }
            }
            persist();
            return syncOut;
        }

        private static int parseIntSafe(String s, int def) {
            try { return Integer.parseInt(s.trim()); } catch (NumberFormatException e) { return def; }
        }

        private static long parseLongSafe(String s, long def) {
            try { return Long.parseLong(s.trim()); } catch (NumberFormatException e) { return def; }
        }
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
