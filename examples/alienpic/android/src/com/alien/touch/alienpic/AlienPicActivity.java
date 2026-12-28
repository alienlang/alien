package com.alien.touch.alienpic;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Insets;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;
import com.alien.touch.AlienJniBridge;
import com.alien.touch.AlienTouchHost;
import com.alien.touch.AlienNativeRegistries;
import com.alien.touch.AlienNativeRegistries.NativeEventEmitter;
import com.alien.touch.AlienNativeRegistries.NativeViewFactory;
import com.alien.touch.AlienNativeRegistries.ServiceArgs;
import com.alien.touch.AmProtocol;
import com.alien.touch.sdk.AndroidViewBackend;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Collectors;

/** AlienPic on Android: shared bytecode, native views, database, Back, timers, Share and deep links. */
public final class AlienPicActivity extends Activity {
    private static final String DB_PREFS = "alienpic_db_v2";
    private static final String[] WORLDS = { "Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese" };
    private static final String[] CREATORS = { "Zorp", "Xen", "Nova", "Lux", "Krix", "Vix", "Luma", "Kira", "Dex", "Syla", "Talo", "Mira" };
    private static final int SEED_PHOTOS = 24;

    private AlienTouchHost host;
    private AndroidViewBackend backend;
    private FrameLayout rootBox;
    private boolean vpSent;
    private AlienPicLocalDb localDb;
    private TextView dbStatusView;
    private NativeEventEmitter dbEventEmitter;
    private OnBackInvokedCallback backCallback;
    private final Handler timers = new Handler(Looper.getMainLooper());
    private final List<Runnable> openTimers = new ArrayList<>();
    /** How many writes each like, save and follow has had. A tap counts when its effect arrives. */
    private final Map<String, Integer> writeSeq = new HashMap<>();
    private String pendingWrite; private long pendingSeq;
    /** Taps that the page has drawn and the store has not seen yet. */
    private int queuedWrites;

    private int dp(int v) { return Math.round(v * getResources().getDisplayMetrics().density); }

    /** A flat JSON object of non-empty strings, or an empty map for anything else. */
    private static Map<String, String> flatJson(String json) {
        List<String> tokens = new ArrayList<>();
        for (int i = 0, end; i < json.length(); i = end) {
            char c = json.charAt(i);
            end = i + 1;
            if (c == '"') {
                while (end < json.length() && json.charAt(end) != '"') end += json.charAt(end) == '\\' ? 2 : 1;
                ServiceArgs a = new ServiceArgs();
                if (++end > json.length() || AlienNativeRegistries.validateServiceJson("native.clipboard",
                        "{\"text\":" + json.substring(i, end) + "}", a) != AmProtocol.AM_OK) return Collections.emptyMap();
                tokens.add('"' + a.text);
            } else if (" \t\r\n".indexOf(c) < 0) {
                tokens.add(String.valueOf(c));
            }
        }
        Map<String, String> out = new HashMap<>();
        int last = tokens.size() - 1;
        for (int i = 0; i <= last; i++) {
            String t = tokens.get(i), want = i == 0 ? "{" : i == last ? "}" : i % 4 == 0 ? "," : i % 4 == 2 ? ":" : "\"";
            if (last % 4 != 0 || !t.startsWith(want)) return Collections.emptyMap();
            if (i % 4 == 3 && out.put(tokens.get(i - 2).substring(1), t.substring(1)) != null) return Collections.emptyMap();
        }
        return out;
    }

    private static String field(Map<String, String> m, String key) { return m.getOrDefault(key, ""); }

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
        registerShareServices(backend.getNativeEffectRegistry());

        // 0x25 is timer, haptic and native, the effects alienpic.aln declares.
        host = new AlienTouchHost(0x25, backend, AlienJniBridge.SLAB_TIER_FEED, AmProtocol.PROFILE_UI_V1);

        host.setEffectHandler(packet -> {
            if (packet == null || packet.effects == null) return;
            long codeEpoch = packet.codeEpoch;
            for (AmProtocol.AmEffectRecord rec : packet.effects) {
                if (rec.payloadUtf8 == null) continue;
                if (rec.kind == AmProtocol.EFF_TIMER) {
                    // Every timer needs an answer: the core has only 256 slots.
                    Runnable timer = new Runnable() {
                        @Override public void run() {
                            openTimers.remove(this);
                            host.runTurn(AmProtocol.encodeSingleEvent(host.getReconciler().getCommittedViewEpoch(),
                                    host.getReconciler().getCommittedFrameSeq(), 0, AmProtocol.EV_TIMER, 0L, 0L, 0L, 0L,
                                    (int) rec.effectId, 0, (int) codeEpoch, 0, 0L, null));
                        }
                    };
                    openTimers.add(timer);
                    timers.postDelayed(timer, Math.max(0, Math.min(86400000, AlienPicLocalDb.num(rec.payloadUtf8))));
                    continue;
                }
                int lf = rec.payloadUtf8.indexOf('\n'); // "<service>\n<body>", checked by the core
                if (rec.kind != AmProtocol.EFF_NATIVE || lf <= 0) continue;
                String svc = rec.payloadUtf8.substring(0, lf);
                String body = rec.payloadUtf8.substring(lf + 1), key = noteWrite(svc, body);
                long reqSeq = key == null ? 0 : writeSeq.get(key);
                if (key != null) queuedWrites++;
                rootBox.post(() -> {
                    if (key != null) queuedWrites--;
                    if (host == null) return;
                    pendingWrite = key; pendingSeq = reqSeq;
                    backend.getNativeEffectRegistry().dispatch(rec.effectId, svc, body, (status, detail) -> {
                        if (host != null) host.sendEffectResult(rec.effectId, status, codeEpoch, detail);
                    });
                    pendingWrite = null;
                });
            }
        });

        byte[] bc = readAsset("alienpic.ambc");
        if (bc != null) host.loadBytecode(bc);

        rootBox.setOnApplyWindowInsetsListener((v, insets) -> {
            int w = v.getWidth(), h = v.getHeight();
            if (w > 0 && h > 0 && !vpSent) {
                vpSent = true;
                float d = getResources().getDisplayMetrics().density;
                int scaleQ4 = Math.max(16, Math.round(d * 16f));
                int st = 0, sb = 0;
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
        });

        if (Build.VERSION.SDK_INT >= 33) {
            backCallback = this::onBackPressed;
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT, backCallback);
        }
    }

    /** Back closes the topmost page, sheet or alert. On the feed it leaves the app. */
    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        if (host != null && !backend.handleBackPressed()) super.onBackPressed();
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        dispatchDeepLink(intent);
    }

    private void dispatchDeepLink(Intent intent) {
        Uri u = intent == null || host == null ? null : intent.getData();
        if (u == null) return;
        String h = u.getHost(), path = u.getPath() == null ? "" : u.getPath();
        String canonical = h == null || h.isEmpty() ? path : "/" + h + path;
        if (canonical.startsWith("/")) { host.enqueueDeepLinkRoute(canonical); host.drainNextDeepLink(); host.ackEffects(); }
    }

    private TextView text(TextView v, float size, Typeface face) {
        v.setTextSize(size);
        if (face != null) v.setTypeface(face);
        return v;
    }

    private void show(TextView v, String s, int color) { v.setText(s); v.setTextColor(color); }

    private TextView label(float size, Typeface face) { return text(new TextView(this), size, face); }

    private void pad(View v, int x, int y) { v.setPadding(dp(x), dp(y), dp(x), dp(y)); }

    private GradientDrawable background(View v, int radius) {
        GradientDrawable d = new GradientDrawable();
        d.setCornerRadius(dp(radius));
        v.setBackground(d);
        return d;
    }

    private LinearLayout box(int orientation) {
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(orientation);
        return l;
    }

    private void registerWorldCardFactory(AndroidViewBackend b) {
        int wrap = ViewGroup.LayoutParams.WRAP_CONTENT;
        b.getNativeViewRegistry().register("alienpic.world_card", new NativeViewFactory<View>() {
            @Override
            public View create(String kind, String cfg, NativeEventEmitter emit) {
                LinearLayout card = box(LinearLayout.VERTICAL), top = box(LinearLayout.HORIZONTAL);
                LinearLayout titles = box(LinearLayout.VERTICAL);
                pad(card, 14, 12);
                top.setGravity(Gravity.CENTER_VERTICAL);
                TextView tvT = label(15f, Typeface.DEFAULT_BOLD);
                TextView tvS = label(11f, null);
                titles.addView(tvT); titles.addView(tvS);
                top.addView(titles, new LinearLayout.LayoutParams(0, wrap, 1f));
                Button saveBtn = new Button(AlienPicActivity.this);
                text(saveBtn, 12f, null).setAllCaps(false);
                pad(saveBtn, 12, 4);
                top.addView(saveBtn, new LinearLayout.LayoutParams(wrap, dp(34)));
                card.addView(top);
                TextView stats = label(11f, Typeface.MONOSPACE);
                stats.setGravity(Gravity.CENTER);
                pad(stats, 8, 6);
                LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, wrap);
                slp.topMargin = dp(8);
                card.addView(stats, slp);
                card.setTag(new Object[] { tvT, tvS, stats, saveBtn, emit,
                        background(card, 16), background(stats, 10), background(saveBtn, 17) });
                updateConfig(card, cfg);
                return card;
            }

            @Override
            public void updateConfig(View view, String cfg) {
                Object[] refs = (Object[]) view.getTag();
                TextView tvT = (TextView) refs[0], tvS = (TextView) refs[1], stats = (TextView) refs[2];
                Button saveBtn = (Button) refs[3];
                NativeEventEmitter emit = (NativeEventEmitter) refs[4];
                GradientDrawable cardBg = (GradientDrawable) refs[5];
                Map<String, String> m = flatJson(cfg);
                String world = field(m, "world"), author = field(m, "author");
                int pid = Math.max(0, AlienPicLocalDb.num(field(m, "post_id")));
                boolean saved = "1".equals(field(m, "bookmarked"));
                int[] c = !"0".equals(field(m, "dark"))
                        ? new int[] { 0xFF211F26, 0xFF49454F, 0xFFE6E0E9, 0xFFCAC4D0, 0xFFD0BCFF, 0x1AFFFFFF, 0xFF1E4635, 0xFF4F378B, 0xFFA7F3D0 }
                        : new int[] { 0xFFF7F2FA, 0xFFCAC4D0, 0xFF1D1B20, 0xFF49454F, 0xFF6750A4, 0x146750A4, 0xFFC8E6C9, 0xFF6750A4, 0xFF1B5E20 };
                cardBg.setColor(c[0]);
                cardBg.setStroke(Math.max(1, dp(1)), c[1]);
                show(tvT, (world.isEmpty() ? "Alien World" : world) + " Telemetry", c[2]);
                show(tvS, (author.isEmpty() ? "@explorer" : author) + " \u00b7 Native Android M3 Bridge", c[3]);
                show(stats, "Gravity " + field(m, "gravity") + "  |  Atmo " + field(m, "atmosphere")
                        + "  |  Likes " + field(m, "likes"), c[4]);
                ((GradientDrawable) refs[6]).setColor(c[5]);
                ((GradientDrawable) refs[7]).setColor(c[saved ? 6 : 7]);
                show(saveBtn, saved ? "Saved" : "Save", saved ? c[8] : Color.WHITE);
                saveBtn.setOnClickListener(v -> emit.emit(1, pid, 0, "{\"bookmarked\":\"" + (saved ? 0 : 1) + "\"}"));
            }

            @Override
            public void destroy(View view) {
                Object[] refs = (Object[]) view.getTag();
                if (refs != null) ((Button) refs[3]).setOnClickListener(null);
            }
        });
    }

    private void updateDbBanner(String cfgTx) {
        if (dbStatusView == null || localDb == null) return;
        String hlc = localDb.syncMerges > 0 ? " \u00b7 HLC " + localDb.syncMerges : "";
        dbStatusView.setText("AlienDB Mobile \u00b7 " + SEED_PHOTOS + " \u00b7 tx #"
                + Math.max(localDb.tx, AlienPicLocalDb.num(cfgTx)) + hlc + " \u00b7 touch.bridge.db.v1");
    }

    /** Count a like, save, follow or refresh as its effect arrives, and name its field. */
    private String noteWrite(String svc, String body) {
        String q = "touch.bridge.db.v1".equals(svc) ? field(flatJson(body.split("\n", 2)[0]), "query") : "";
        if (q.startsWith("sync_remote:")) q = q.substring(12);
        String[] f = q.split(":");
        String key = q.matches("(like|save|follow):[0-9]{1,9}:[01](:[0-9]+:[0-9]+)?") ? f[0] + ":" + Integer.parseInt(f[1]) : null;
        if (key != null) writeSeq.merge(key, 1, Integer::sum);
        return key;
    }

    /** Queue an event. A stored field draws only if no newer write of it is in flight. */
    private void emitState(String key, int op, int id, int a2, String txt) {
        long seq = key == null ? 0 : key.equals(pendingWrite) ? pendingSeq : writeSeq.merge(key, 1, Integer::sum);
        NativeEventEmitter em = dbEventEmitter;
        if (em != null && rootBox != null) rootBox.post(() -> {
            if (key == null || writeSeq.get(key) == seq) emitNow(em, op, id, a2, txt);
        });
    }

    private void emitNow(NativeEventEmitter em, int op, int a1, int a2, String txt) {
        if (host != null && dbEventEmitter == em) em.emit(op, a1 & 0xFFFFFFFFL, a2, txt);
    }

    /** One past a refused comment photo, 10001 if it named none, or 0 for another write. */
    private static int refusedPhoto(String query) {
        if (!query.matches("(?s)comment:[0-9]+:.*")) return 0;
        int pid = (int) AlienPicLocalDb.num(query.split(":")[1], 9999);
        return pid < 0 ? 10001 : pid + 1;
    }

    /** Send what is stored in one go. The lists wait for the queued taps, which they would undo on the page. */
    private void hydrateDbToUi(String refused, int photo) {
        NativeEventEmitter em = dbEventEmitter;
        if (em == null || rootBox == null) return;
        rootBox.post(() -> {
            if (photo == 0 && queuedWrites > 0) { hydrateDbToUi(refused, photo); return; }
            // Merges first, so their toast can't replace a refusal's.
            if (localDb.syncMerges > 0) emitNow(em, 8, localDb.syncMerges, 0, "");
            if (refused != null) emitNow(em, 9, photo, 0, refused);
            // A comment refusal sends no lists or comments.
            int[] ops = { 1, 6, 2, 3 };
            if (photo == 0) for (int i = 0; i < ops.length; i++) for (int id : localDb.lists.get(i)) emitNow(em, ops[i], id, 0, "");
            if (refused == null) for (String[] cm : localDb.comments) emitNow(em, 4, AlienPicLocalDb.num(cm[0]), 0, cm[1]);
            emitNow(em, 5, localDb.tx, SEED_PHOTOS, "");
        });
    }

    private void registerDbBridge(AndroidViewBackend b) {
        b.getNativeViewRegistry().register("alienpic.db_bridge", new NativeViewFactory<View>() {
            @Override
            public View create(String kind, String initialConfig, NativeEventEmitter emit) {
                TextView tv = label(11f, null);
                tv.setTextColor(0xFF2DD4BF);
                tv.setPadding(dp(12), 0, dp(12), 0);
                tv.setGravity(Gravity.CENTER_VERTICAL);
                dbStatusView = tv;
                dbEventEmitter = emit;
                updateDbBanner(field(flatJson(initialConfig), "tx"));
                hydrateDbToUi(null, 0);
                return tv;
            }

            @Override
            public void updateConfig(View view, String cfg) { updateDbBanner(field(flatJson(cfg), "tx")); }

            @Override
            public void destroy(View view) {
                if (dbStatusView == view) { dbStatusView = null; dbEventEmitter = null; }
            }
        });

        b.getNativeEffectRegistry().register("touch.bridge.db.v1", (effectId, serviceId, body, done) -> {
            // JSON first, then the user's text as typed. It isn't parsed; it belongs to the query.
            int lf = body.indexOf('\n');
            String text = lf < 0 ? "" : body.substring(lf + 1);
            Map<String, String> m = flatJson(lf < 0 ? body : body.substring(0, lf));
            String query = m.size() == 3 && "alienpic_main".equals(m.get("store")) && "aql".equals(m.get("mode"))
                    && m.get("query") != null && text.indexOf(0) < 0 ? m.get("query") + text : null;
            if (query != null && query.startsWith("search:")) {
                int[] top = new int[] { 0, -1 };
                String topTitle = localDb.searchBm25(query.substring(7), top);
                emitState(null, 7, top[0], top[1], topTitle);
                done.complete(0, "bm25:" + top[0]);
                return;
            }
            AlienPicLocalDb before = new AlienPicLocalDb(localDb.prefs);
            String out = query == null ? null : "sync".equals(query) ? "" : localDb.applyMutation(query);
            if (out == null) { // The page already shows the write. It starts over from what was stored.
                localDb = before;
                before.persist(); // A failed write is still in the preferences, though not in the file.
                hydrateDbToUi(text, refusedPhoto(field(m, "query")));
                done.complete(AmProtocol.AM_ERR_DISPATCH_FAILED, "db:");
                return;
            }
            updateDbBanner("");
            if (!out.isEmpty()) {
                String[] sp = out.split(":");
                int id = Integer.parseInt(sp[1]), op = Integer.parseInt(sp[2]);
                if (op > 0) emitState(sp[0] + ":" + id, op, id, Integer.parseInt(sp[3]), "");
                if ("1".equals(sp[4])) emitState(null, 8, localDb.syncMerges, id, "");
            }
            done.complete(0, "db:tx=" + localDb.tx);
        });
    }

    /** The Share and Copy Link buttons. */
    private void registerShareServices(AlienNativeRegistries.EffectRegistry r) {
        AlienNativeRegistries.NativeEffectHandler h = (effectId, svc, body, done) -> {
            ServiceArgs a = new ServiceArgs();
            int rc = AlienNativeRegistries.validateServiceJson(svc, body, a);
            try {
                if (rc != AmProtocol.AM_OK) {
                } else if ("native.clipboard".equals(svc)) {
                    ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE))
                            .setPrimaryClip(ClipData.newPlainText("AlienPic", a.text));
                } else {
                    String text = a.text == null ? a.url : a.url == null ? a.text : a.text + " " + a.url;
                    startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain")
                            .putExtra(Intent.EXTRA_SUBJECT, a.title).putExtra(Intent.EXTRA_TEXT, text), a.title));
                }
            } catch (RuntimeException e) { // no clipboard, no app to share with, or not allowed here
                rc = AmProtocol.AM_ERR_UNAVAILABLE;
            }
            done.complete(rc, "");
        };
        r.register("native.share", h); r.register("native.clipboard", h);
    }

    /** SharedPreferences-backed AlienPic 2.2 local DB with BM25 search & HLC LWW register merge. */
    private static final class AlienPicLocalDb {
        private final SharedPreferences prefs;
        int version, tx, syncMerges;
        /** Milliseconds above 16 bits of a counter, as in lib/db_mobile/registers.aln. */
        long hlcClock;
        final List<Integer> likes = new ArrayList<>(), unlikes = new ArrayList<>();
        final List<Integer> saved = new ArrayList<>(), follows = new ArrayList<>();
        final List<String[]> comments = new ArrayList<>();
        /** Clock and device number of the last write of each like, save and follow. */
        final Map<String, long[]> regs = new HashMap<>();
        private static final String[] KEYS = { "likes", "unlikes", "saved", "follows" };
        final List<List<Integer>> lists = Arrays.asList(likes, unlikes, saved, follows);

        AlienPicLocalDb(SharedPreferences prefs) {
            this.prefs = prefs;
            this.tx = prefs.getInt("tx", 0);
            this.syncMerges = prefs.getInt("sync_merges", 0);
            long clock = prefs.getLong("hlc_clock", 0L);
            int format = prefs.getInt("version", 0);
            version = Math.max(1, format);
            // The version, not the size of a small clock, says whether it was converted. An older version
            // leaves that preference alone, so a downgrade can't shift it again.
            hlcClock = format < 1 && clock < 1L << 47 ? clock << 16 : clock;
            for (int i = 0; i < KEYS.length; i++) loadIntCsv(KEYS[i], lists.get(i));
            for (String reg : prefs.getString("regs", "").split(",")) {
                String[] r = reg.split("=");
                if (r.length == 3) regs.put(r[0], new long[] { num(r[1], Long.MAX_VALUE), num(r[2], Long.MAX_VALUE) });
            }
            for (String line : prefs.getString("comments", "").split("\n")) {
                int sep = line.indexOf('|');
                if (sep > 0) comments.add(new String[] { line.substring(0, sep), line.substring(sep + 1) });
                else if (sep == 0 && !comments.isEmpty()) comments.get(comments.size() - 1)[1] += "\n" + line.substring(1);
            }
        }

        private void loadIntCsv(String k, List<Integer> out) {
            for (String p : prefs.getString(k, "").split(",")) if (num(p) >= 0) out.add(num(p));
        }

        /** Write everything to the file, and return whether that worked. */
        boolean persist() {
            // Each further line of a comment starts with |, where the first has its photo.
            String cm = comments.stream().map(c -> c[0] + "|" + c[1].replace("\n", "\n|") + "\n").collect(Collectors.joining());
            String reg = regs.entrySet().stream()
                    .map(e -> e.getKey() + "=" + e.getValue()[0] + "=" + e.getValue()[1] + ",").collect(Collectors.joining());
            SharedPreferences.Editor e = prefs.edit().putInt("version", version).putInt("tx", tx)
                    .putInt("sync_merges", syncMerges).putLong("hlc_clock", hlcClock)
                    .putString("comments", cm).putString("regs", reg);
            for (int i = 0; i < KEYS.length; i++) e.putString(KEYS[i], lists.get(i).toString().replaceAll("[^0-9,]", ""));
            return e.commit();
        }

        private static List<String> tokenize(String s) {
            List<String> out = new ArrayList<>(Arrays.asList(s.toLowerCase(Locale.US).split("[^a-z0-9]+")));
            out.remove("");
            return out;
        }

        /** Fill countAndTopId, and return the best title. */
        String searchBm25(String query, int[] countAndTopId) {
            List<List<String>> docs = new ArrayList<>();
            double avgdl = 0.0;
            for (int i = 0; i < SEED_PHOTOS; i++) {
                int photo = i;
                String extra = comments.stream().filter(c -> c[0].equals(String.valueOf(photo)))
                        .map(c -> " " + c[1]).collect(Collectors.joining());
                docs.add(tokenize(WORLDS[i % 6] + " " + CREATORS[i % 12] + " photo " + i + " alien cosmos" + extra));
                avgdl += docs.get(i).size() / (double) SEED_PHOTOS;
            }
            double[] scores = new double[SEED_PHOTOS];
            for (String t : new HashSet<>(tokenize(query))) {
                int[] tfs = docs.stream().mapToInt(d -> (int) d.stream().filter(x -> x.startsWith(t)).count()).toArray();
                long df = Arrays.stream(tfs).filter(x -> x > 0).count();
                double idf = Math.log((SEED_PHOTOS - df + 0.5) / (df + 0.5) + 1.0);
                for (int i = 0; i < SEED_PHOTOS; i++)
                    scores[i] += idf * ((tfs[i] * 2.2) / (tfs[i] + 1.2 * (0.25 + 0.75 * docs.get(i).size() / avgdl)));
            }
            int hits = 0, top = -1;
            for (int i = 0; i < SEED_PHOTOS; i++) {
                if (scores[i] > 0.0) hits++;
                if (scores[i] > (top < 0 ? 0.0 : scores[top] + 1e-9)) top = i;
            }
            countAndTopId[0] = hits; countAndTopId[1] = top;
            return top < 0 ? "" : WORLDS[top % 6] + " #" + top + " by @" + CREATORS[top % 12].toLowerCase(Locale.US);
        }

        private static void put(List<Integer> xs, int id, boolean on) {
            xs.removeIf(x -> x == id);
            if (on) xs.add(id);
        }

        /** Apply a write with the reference limits. A losing remote write sends its merge alone; null is refused. */
        String applyMutation(String query) {
            boolean remote = query.startsWith("sync_remote:"), comment = query.startsWith("comment:");
            String[] p = (remote ? query.substring(12) : query).split(":", comment ? 3 : -1);
            int id = p.length == (remote ? 5 : 3) ? (int) num(p[1], "follow".equals(p[0]) ? 11 : 9999) : -1;
            if (id < 0) return null;
            String key = p[0] + ":" + id, out = "";
            if (comment) {
                if (p[2].isEmpty() || p[2].getBytes(StandardCharsets.UTF_8).length > 280) return null;
                comments.add(new String[] { String.valueOf(id), p[2] });
            } else {
                List<Integer> xs = "like".equals(p[0]) ? likes : "save".equals(p[0]) ? saved : "follow".equals(p[0]) ? follows : null;
                boolean on = "1".equals(p[2]);
                if (xs == null || (!on && !"0".equals(p[2]))) return null;
                // The reference's next-write time. A device over a day ahead is refused.
                long now = 1700000001000L + tx * 1000L;
                long ms = remote ? num(p[3], now + 86400000L) : now;
                long device = remote ? num(p[4], 65535L) : 1L;
                if (ms < 1L || (remote && device < 2L)) return null;
                hlcClock = Math.max((remote ? Math.max(hlcClock, ms << 16) : hlcClock) + 1L, now << 16);
                long hlc = remote ? ms << 16 : hlcClock;
                long[] prev = regs.get(key);
                // The newer clock wins, then the higher device, then "off", as in lib/db_mobile/registers.aln.
                boolean won = !remote || prev == null || hlc > prev[0] || (hlc == prev[0]
                        && device * 2 + (on ? 0 : 1) >= prev[1] * 2 + (xs.contains(id) ? 0 : 1));
                if (won) {
                    put(xs, id, on);
                    if (xs == likes) put(unlikes, id, !on);
                    regs.put(key, new long[] { hlc, device });
                }
                if (remote) syncMerges++;
                // A losing write sends no state (op 0), which would be stale by drawing time.
                int op = !won ? 0 : xs == saved ? 2 : xs == follows ? 3 : on ? 1 : 6;
                out = key + ":" + op + (on || xs == likes ? ":0" : ":1") + (remote ? ":1" : ":0");
            }
            tx++;
            return persist() ? out : null;
        }

        static int num(String s) { return (int) num(s, Integer.MAX_VALUE); }

        /** The value of a string of digits, or -1 if it is none or above max. */
        static long num(String s, long max) {
            long v = s.matches("0*[0-9]{1,18}") ? Long.parseLong(s) : -1L;
            return v <= max ? v : -1L;
        }
    }

    private byte[] readAsset(String name) {
        try (InputStream is = getAssets().open(name);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            byte[] buf = new byte[8192]; int n;
            while ((n = is.read(buf)) > 0) out.write(buf, 0, n);
            return out.toByteArray();
        } catch (Exception e) {
            return null;
        }
    }

    @Override
    protected void onDestroy() {
        for (Runnable timer : openTimers) timers.removeCallbacks(timer);
        if (backCallback != null) getOnBackInvokedDispatcher().unregisterOnBackInvokedCallback(backCallback);
        if (host != null) {
            host.close();
            host = null;
            backend.destroy();
        }
        super.onDestroy();
    }
}
