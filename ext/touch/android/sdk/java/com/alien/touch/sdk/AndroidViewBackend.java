package com.alien.touch.sdk;

import android.animation.ValueAnimator;
import android.content.Context;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.os.Handler;
import android.os.Looper;
import android.text.Editable;
import android.text.Layout;
import android.text.StaticLayout;
import android.text.TextPaint;
import android.text.TextWatcher;
import android.util.DisplayMetrics;
import android.util.LruCache;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
import android.view.accessibility.AccessibilityEvent;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ImageView.ScaleType;
import android.widget.ProgressBar;
import android.widget.Switch;
import android.widget.TextView;

import com.alien.touch.AlienImageLruCache;
import com.alien.touch.AlienImageLruCache.Key;
import com.alien.touch.AlienImageUriValidator;
import com.alien.touch.AlienNativeRegistries;
import com.alien.touch.AlienNavTransition;
import com.alien.touch.AlienViewBackend;
import com.alien.touch.AmProtocol;
import com.alien.touch.sdk.AndroidViewTypes.AlienScrollView;
import com.alien.touch.sdk.AndroidViewTypes.NodeRecord;
import com.alien.touch.sdk.AndroidViewTypes.PooledButton;
import com.alien.touch.sdk.AndroidViewTypes.TextFieldState;
import com.alien.touch.sdk.AndroidViewTypes.ToggleState;

import java.io.FileNotFoundException;
import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.IdentityHashMap;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLong;

import static android.view.ViewGroup.LayoutParams.MATCH_PARENT;

/**
 * AlienTouch android.view backend: q4 layout, virtualized LAZY_LIST, SCROLL_VIEW, TEXT_FIELD (composing-safe text_rev),
 * TOGGLE, BUTTON, TEXT, IMAGE, PROGRESS, SPACER and PRESENT_STACK modals with Back. UI thread only; O(1) node table.
 */
public final class AndroidViewBackend implements AlienViewBackend {

    private boolean isDarkSurface, hasThemeInit, chromeDirty;
    long themeSeq; /* Bumped by each theme commit, apart from roleSeq: a tint walk holding an older value stops. */
    int applyBatchDepth;
    private int tintRestoreDepth; /* Restore walks in flight: their tabs are delisted. */
    private boolean publishingCommit;
    /* Wave 3 worklists: dense dirty image ids (index = NodeRecord.dirtyImageSlot), step 2 replaced keys (bit =
     * unpin), and the step 3 queue of (id, request gen) pairs with pinned hit bitmaps (null = fetch). */
    private long[] dirtyImageIds = new long[8];
    private int dirtyImageCount;
    private final ArrayList<Key> commitReleaseKeys = new ArrayList<>();
    private final java.util.BitSet commitReleaseUnpin = new java.util.BitSet();
    private long[] commitIds = new long[16];
    private final ArrayList<Bitmap> commitBitmaps = new ArrayList<>();

    private final AlienNativeRegistries.ViewRegistry<View> nativeViewRegistry =
        new AlienNativeRegistries.ViewRegistry<>();
    private final AlienNativeRegistries.EffectRegistry nativeEffectRegistry =
        new AlienNativeRegistries.EffectRegistry();
    private long nextMountGen = 1L;
    private AlienViewBackend.NativeEventListener nativeEventListener;
    // Retain the SDK's original listener descriptor for existing clients.
    public interface NativeEventListener extends AlienViewBackend.NativeEventListener {}
    public void setNativeEventListener(NativeEventListener l) {
        setNativeEventListener((AlienViewBackend.NativeEventListener) l);
    }
    @Override public void setNativeEventListener(AlienViewBackend.NativeEventListener l) {
        checkUiThread();
        nativeEventListener = l;
    }
    public AlienNativeRegistries.ViewRegistry<View> getNativeViewRegistry() { return nativeViewRegistry; }
    public AlienNativeRegistries.EffectRegistry getNativeEffectRegistry() { return nativeEffectRegistry; }

    private static final int DEFAULT_FONT_SIZE_Q4 = 14 * 16;
    private static final AtomicLong NEXT_BACKEND_INSTANCE_GEN = new AtomicLong(1L);

    private static final int ASSET_PREFETCH_LOOKAHEAD = 6;
    private static final int ASSET_NEGATIVE_CACHE_CAP = 512;
    private static final String[] ASSET_EXTS = new String[] { ".jpg", ".png", ".webp" };

    /** Immutable byte-size wrapper so LruCache.sizeOf() stays invariant even if a Bitmap is recycled. */
    private static final class CachedBitmap {
        final Bitmap bitmap;
        final int byteCount;
        CachedBitmap(Bitmap bitmap) {
            this.bitmap = bitmap;
            this.byteCount = Math.max(1, bitmap.getAllocationByteCount());
        }
    }

    /** Static thread factory (never captures Activity Context) for idle-timed-out asset prefetchers. */
    private static final class PrefetchThreadFactory implements ThreadFactory {
        private static final AtomicInteger NEXT_ID = new AtomicInteger(1);
        @Override
        public Thread newThread(Runnable r) {
            Thread t = new Thread(r, "alien-asset-prefetch-" + NEXT_ID.getAndIncrement());
            t.setDaemon(true);
            t.setPriority(Thread.NORM_PRIORITY - 1);
            return t;
        }
    }

    private final long instanceGen;
    private final Context context, appContext;
    private final FrameLayout rootContainer, mainLayer;
    private final AndroidViewModalPresenter modalPresenter;
    private final IdentityHashMap<View, NodeRecord> viewToNode = new IdentityHashMap<>();
    private final HashMap<Key, Integer> committedImageRefCounts = new HashMap<>();
    private final Object assetCacheLock = new Object();

    /** Byte-bounded bitmap cache (up to 24 MiB, scaled to process heap) capping scroll PSS cleanly. */
    private final LruCache<String, CachedBitmap> assetBitmapCache =
        new LruCache<String, CachedBitmap>(
                (int) TextMeasureCache.colorMathOp(2, Runtime.getRuntime().maxMemory(), 0)) {
            @Override
            protected int sizeOf(String key, CachedBitmap value) {
                return (value != null) ? value.byteCount : 1;
            }
        };
    private final ConcurrentHashMap<String, Boolean> inFlightAssetPrefetch = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<String, Boolean> missingAssetCache = new ConcurrentHashMap<>();
    private ThreadPoolExecutor assetDecodeExecutor, assetPrefetchExecutor;
    private volatile boolean backendDestroyed;
    private final Thread uiThread;
    private final Handler uiHandler;
    private final AndroidWave3ImageLoader imageLoader;
    private int profile = AmProtocol.PROFILE_LEGACY_V1;
    private long liveCodeEpoch = 1L;
    private volatile long liveViewEpoch;
    private TextFieldState imeTarget;
    private final TextPaint measurePaint = new TextPaint(TextPaint.ANTI_ALIAS_FLAG);
    private final Paint.FontMetricsInt cachedFm = new Paint.FontMetricsInt();
    private int cachedFmFontSizeQ4 = -1;
    private boolean cachedFmBold;
    private float cachedFmScaledDensity = -1f;
    private int cachedSingleLineHeightPx;

    private final AndroidViewTypes.ViewPool viewPool = new AndroidViewTypes.ViewPool();
    private final TextMeasureCache measureTextCache = new TextMeasureCache();
    private static final int MAX_DRAWABLE_ID_CACHE = 1024;
    private final HashMap<String, Integer> drawableIdCache = new HashMap<>(64);
    private final AmProtocol.LongSet tintedChromeNodes = new AmProtocol.LongSet(8);
    private final AmProtocol.LongSet dirtyBackgroundNodes = new AmProtocol.LongSet(16);
    private final AmProtocol.LongSet pendingAssetNodes = new AmProtocol.LongSet(16);
    private final long[] propOut = new long[2];

    private float density = 1.0f, fontScale = 1.0f, scaledDensity;
    private long nextScrollBindIncarnation;

    private TapListener tapListener;
    private ScrollListener scrollListener;
    private TextChangeListener textChangeListener;
    private TextSubmitListener textSubmitListener;
    private ToggleListener toggleListener;
    private DismissModalListener dismissModalListener;
    private LongPressListener longPressListener;
    private SwipeListener swipeListener;
    private RefreshListener refreshListener;

    private final AmProtocol.LongObjMap<NodeRecord> nodes = new AmProtocol.LongObjMap<>(32);
    private long activeRootId;

    int profile() { return profile; }
    Handler uiHandler() { return uiHandler; }
    NodeRecord node(long id) { return nodes.get(id); }
    ScrollListener scrollListener() { return scrollListener; }
    LongPressListener longPressListener() { return longPressListener; }
    SwipeListener swipeListener() { return swipeListener; }
    RefreshListener refreshListener() { return refreshListener; }
    DismissModalListener dismissModalListener() { return dismissModalListener; }
    long liveViewEpoch() { return liveViewEpoch; }

    private void checkUiThread() {
        if (Thread.currentThread() != uiThread) {
            throw new IllegalStateException("AndroidViewBackend must be accessed on the Android main UI thread");
        }
    }

    public AndroidViewBackend(Context context, FrameLayout rootContainer) {
        Looper main = Looper.getMainLooper();
        this.uiThread = (main != null) ? main.getThread() : null;
        checkUiThread();
        this.uiHandler = new Handler(main);
        this.instanceGen = NEXT_BACKEND_INSTANCE_GEN.getAndIncrement();
        this.context = context;
        this.appContext = (context.getApplicationContext() != null) ? context.getApplicationContext() : context;
        this.rootContainer = rootContainer;
        this.imageLoader = new AndroidWave3ImageLoader(context, this.instanceGen);
        /* Positive DisplayMetrics density (else 1f) and fontScale, planned like a configuration change. */
        refreshConfiguration(null);

        this.mainLayer = new FrameLayout(context);
        FrameLayout modalLayer = new FrameLayout(context);
        modalLayer.setVisibility(View.GONE);
        FrameLayout transitionOverlayLayer = new FrameLayout(context);
        transitionOverlayLayer.setVisibility(View.GONE);
        transitionOverlayLayer.setClickable(false);
        transitionOverlayLayer.setFocusable(false);
        transitionOverlayLayer.setImportantForAccessibility(
            View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);

        rootContainer.removeAllViews();
        rootContainer.addView(mainLayer, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));
        rootContainer.addView(modalLayer, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));
        rootContainer.addView(transitionOverlayLayer, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));

        this.modalPresenter = new AndroidViewModalPresenter(
            context, rootContainer, mainLayer, modalLayer, transitionOverlayLayer, this);
    }

    /** Refresh density and Configuration.fontScale / scaledDensity; returns true if changed. */
    public boolean refreshConfiguration(Configuration newConfig) {
        checkUiThread();
        DisplayMetrics dm = context.getResources().getDisplayMetrics();
        Configuration cfg = (newConfig != null) ? newConfig : context.getResources().getConfiguration();
        /* densityDpi / 160f when defined, else a positive DisplayMetrics.density, else the current density. */
        float newDensity = Float.intBitsToFloat((int) TextMeasureCache.scalarPlan(7,
            (newConfig != null) ? newConfig.densityDpi : 0, Float.floatToRawIntBits(dm.density), this.density));
        float newFontScale = (cfg != null && cfg.fontScale > 0f) ? cfg.fontScale : 1.0f;
        boolean changed = (Float.compare(newDensity, this.density) != 0)
            || (Float.compare(newFontScale, this.fontScale) != 0);
        this.density = newDensity;
        this.fontScale = newFontScale;
        this.scaledDensity = newDensity * newFontScale;
        if (changed) measureTextCache.clear();
        drawableIdCache.clear();
        return changed;
    }

    /** Resolve a drawable resource ID with an O(1) cache (misses cached as 0); an "icon:<name>" asset ID (icon)
     * maps to ic_<name> without per-bind String normalization on cache hits. */
    private int resolveDrawableId(String key, boolean icon) {
        if (key == null || key.isEmpty() || key.indexOf('/') >= 0 || key.indexOf(':', icon ? 5 : 0) >= 0) return 0;
        Integer cached = drawableIdCache.get(key);
        if (cached != null) return cached.intValue();
        String resName = icon ? "ic_" + key.substring(5).replace('.', '_') : key;
        int resId = context.getResources().getIdentifier(resName, "drawable", context.getPackageName());
        if (drawableIdCache.size() >= MAX_DRAWABLE_ID_CACHE) drawableIdCache.clear();
        drawableIdCache.put(key, Integer.valueOf(resId));
        return resId;
    }

    public float getDensity() { checkUiThread(); return density; }
    public float getFontScale() { checkUiThread(); return fontScale; }
    public float getScaledDensity() { checkUiThread(); return scaledDensity; }

    public float fontQ4ToPx(int fontSizeQ4) {
        return AndroidViewTypes.fontQ4ToPx(fontSizeQ4, scaledDensity);
    }

    @Override public void setTapListener(TapListener l) { checkUiThread(); tapListener = l; }
    @Override public void setScrollListener(ScrollListener l) { checkUiThread(); scrollListener = l; }
    @Override public void setTextChangeListener(TextChangeListener l) { checkUiThread(); textChangeListener = l; }
    @Override public void setTextSubmitListener(TextSubmitListener l) { checkUiThread(); textSubmitListener = l; }
    @Override public void setToggleListener(ToggleListener l) { checkUiThread(); toggleListener = l; }
    @Override public void setDismissModalListener(DismissModalListener l) { checkUiThread(); dismissModalListener = l; }
    @Override public void setLongPressListener(LongPressListener l) { checkUiThread(); longPressListener = l; }
    @Override public void setSwipeListener(SwipeListener l) { checkUiThread(); swipeListener = l; }
    @Override public void setRefreshListener(RefreshListener l) { checkUiThread(); refreshListener = l; }
    @Override public void setProfile(int profile) { checkUiThread(); this.profile = profile; }

    /** Configure immutable HTTPS host/exact-path allowlist for Wave 3 IMAGE views. */
    public void setImageHttpsAllowlist(Set<String> hosts, Set<String> exactPaths) {
        checkUiThread();
        imageLoader.setHttpsAllowlist(hosts, exactPaths);
    }

    /** Cancel and free any active post-commit navigation transition overlay (resize/background/teardown). */
    public void cancelNavTransitionOverlay() {
        checkUiThread();
        modalPresenter.cancelNavTransitionOverlay();
    }

    /** Trim cached bitmaps, pooled views, and measure caches in response to onTrimMemory(level). */
    public void onTrimMemory(int level) {
        checkUiThread();
        long plan = TextMeasureCache.scalarOp(6, 11, level, 0, 0, 0);
        if (plan == 256) return;
        if (plan != 257 && plan != 258) throw new UnsatisfiedLinkError("Invalid SDK trim plan");
        boolean clear = plan == 258;
        synchronized (assetCacheLock) {
            if (clear) assetBitmapCache.evictAll();
            else assetBitmapCache.trimToSize(assetBitmapCache.maxSize() / 2);
        }
        trimViewPools(clear);
    }

    /** Shut down background image workers and release all resources on Activity destroy. */
    public void destroy() {
        checkUiThread();
        ThreadPoolExecutor decodeExec;
        ThreadPoolExecutor prefetchExec;
        synchronized (assetCacheLock) {
            backendDestroyed = true;
            decodeExec = assetDecodeExecutor;
            assetDecodeExecutor = null;
            prefetchExec = assetPrefetchExecutor;
            assetPrefetchExecutor = null;
            inFlightAssetPrefetch.clear();
            missingAssetCache.clear();
            assetBitmapCache.evictAll();
        }
        if (decodeExec != null) decodeExec.shutdownNow();
        if (prefetchExec != null) prefetchExec.shutdownNow();
        pendingAssetNodes.clear();
        tintedChromeNodes.clear();
        trimViewPools(true);
        modalPresenter.cancelNavTransitionOverlay();
        imageLoader.tearDown();
    }

    public int q4ToPx(int q4) { return Math.round((q4 / 16.0f) * density); }
    public int q4ToPxLong(long q4) { return q4ToPx((int) TextMeasureCache.colorMathOp(4, q4, 0)); }
    public int pxToQ4(int px) { return Math.round((px / density) * 16.0f); }
    public int scaleQ4() { return (int) TextMeasureCache.colorMathOp(6, Math.round(density * 16.0f), 0); }

    /** Read-only inspection. The Android ID and View instance may be reused after unmount. */
    public View getMountedView(long nodeId) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        return (rec != null) ? rec.view : null;
    }

    public int getMountedViewCount() { checkUiThread(); return nodes.size(); }

    /** Back press: dispatch EV_DISMISS_MODAL for the topmost PRESENT_STACK entry (true), else false (default). */
    public boolean handleBackPressed() {
        checkUiThread();
        return modalPresenter.handleBackPressed();
    }

    /** Test the node and its ancestors for tinted chrome, stopping before the root container. */
    private boolean inTintedChrome(NodeRecord rec) {
        if (rec == null || tintedChromeNodes.isEmpty() && tintRestoreDepth == 0) return false;
        View v = rec.view;
        while (!AndroidViewTypes.isTintedChrome(rec)) {
            android.view.ViewParent parent = v == null ? null : v.getParent();
            if (!(parent instanceof View) || parent == rootContainer) return false;
            v = (View) parent;
            rec = viewToNode.get(v);
        }
        return true;
    }

    private void markBackgroundDirty(long nodeId, NodeRecord rec) {
        if (applyBatchDepth <= 0) {
            AndroidViewChromeStyle.applyBackground(rec, viewPool);
        } else if (!rec.hasFlag(TextMeasureCache.NF_BG_DIRTY)) {
            rec.setFlag(TextMeasureCache.NF_BG_DIRTY, true);
            dirtyBackgroundNodes.add(nodeId);
        }
    }

    /** A table's ids, taken before any callback: a reentrant insert may rehash its slots. */
    private static long[] snapshotIds(AmProtocol.LongTable t) {
        long[] ids = new long[t.size()];
        for (int i = 0, n = 0; n < ids.length; i++) {
            if (t.isSlotOccupied(i)) ids[n++] = t.keyAt(i);
        }
        return ids;
    }

    /** Drain in order. The tint index holds only tinted nodes: no op 10; a superseded walk drops the visited set.
     * Each other id is consumed before its callbacks. A batch one leaves open keeps the rest until it closes. */
    private void flushNodes(AmProtocol.LongSet ids) {
        if (ids.isEmpty()) return;
        boolean tinting = ids == tintedChromeNodes;
        IdentityHashMap<View, Boolean> visited = tinting ? new IdentityHashMap<>() : null;
        ColorStateList tint = isDarkSurface ? AndroidViewTypes.M3_TINT_DARK : AndroidViewTypes.M3_TINT_LIGHT;
        long theme = themeSeq;
        try {
            for (long id : snapshotIds(ids)) {
                if (applyBatchDepth > 0) break;
                NodeRecord rec = (tinting ? ids.contains(id) : ids.remove(id)) ? nodes.get(id) : null;
                if (rec == null) continue;
                if (ids == dirtyBackgroundNodes) {
                    if (rec.hasFlag(TextMeasureCache.NF_BG_DIRTY))
                        AndroidViewChromeStyle.applyBackground(rec, viewPool);
                } else if (tinting) {
                    long seq = rec.roleSeq;
                    long tseq = themeSeq;
                    AndroidViewChromeStyle.walkChrome(rec.view, tint.getDefaultColor(), tint, viewToNode, visited,
                        1, rec, seq, this, theme, true);
                    if (rec.roleSeq != seq || themeSeq != tseq) visited = new IdentityHashMap<>();
                } else if (rec.view instanceof ImageView && !rec.isIcon && rec.assetId != null
                        && !rec.assetId.isEmpty() && !rec.assetId.startsWith("icon:")) {
                    loadBundledAssetAsync(id, rec, rec.assetId);
                }
            }
        } finally {
            chromeDirty |= tinting && applyBatchDepth > 0;
        }
    }

    @Override
    public void beginApplyBatch() {
        checkUiThread();
        // Saturate: the leaf rejects a wrapped depth, blocking abort and publish.
        if (applyBatchDepth != Integer.MAX_VALUE) applyBatchDepth++;
    }

    @Override
    public void endApplyBatch() {
        checkUiThread();
        applyBatch(planBatch(0));
    }

    /** Scalar 13 without side effects: end (0), abort (1), publish (2). */
    private long planBatch(int mode) {
        long plan = TextMeasureCache.scalarOp(6, 13, applyBatchDepth, mode, 0, 0);
        // End pops exactly one level.
        if (plan != (mode == 1 ? 255 : mode == 0 && applyBatchDepth > 1 ? 255L + applyBatchDepth : 256)) {
            throw new UnsatisfiedLinkError("Invalid SDK batch plan");
        }
        return plan;
    }

    private void applyBatch(long plan) {
        applyBatchDepth = (int) Math.max(0, plan - 256);
        if (applyBatchDepth != 0) return;
        if (plan == 255) pendingAssetNodes.clear();
        flushNodes(dirtyBackgroundNodes);
        if (plan == 256) flushNodes(pendingAssetNodes);
    }

    /** Move rec from its chrome role (state[NS_CHROME_ROLE]) to role id newId (0 = none); visited spans a re-theme. */
    private boolean applyChromeRole(long nodeId, NodeRecord rec, int newId, String role,
                                    IdentityHashMap<View, Boolean> visited) {
        int oldId = rec.chromeRoleId();
        int otherTinted = (tintedChromeNodes.size() > (tintedChromeNodes.contains(nodeId) ? 1 : 0)) ? 1 : 0;
        int tr = (int) TextMeasureCache.scalarOp(5, oldId, newId, otherTinted, 0, 0);
        /* Plan every reply before the stamp: a rejected write changes nothing. */
        long lightPlan = newId == 1 ? planTheme(false) : 0, darkPlan = newId == 1 ? planTheme(true) : 0;
        int clear = (tr & 1) != 0 ? AndroidViewChromeStyle.walkPlan(1, 0) : 0;
        final long seq = role == null ? rec.roleSeq : ++rec.roleSeq;
        if (role != null) rec.a11yRole = role;
        /* Leaving tinted: delist first, so no publish or re-theme re-tints restored views; a throw relists. */
        if (clear != 0) tintedChromeNodes.remove(nodeId);
        tintRestoreDepth++;
        try {
            AndroidViewChromeStyle.walkChrome(rec.view, 0, null, viewToNode, null, clear, rec, seq, null, 0L, false);
        } catch (RuntimeException | Error e) {
            if (clear != 0 && rec.roleSeq == seq) {
                tintedChromeNodes.add(nodeId);
                chromeDirty = true;
                /* A callback may have re-themed: restyle the state only; the next publish writes the views. */
                TextMeasureCache.chromeApply(rec.state, oldId, isDarkSurface ? 1 : 0, density, new long[3]);
                rec.setFlag(TextMeasureCache.NF_BG_DIRTY, true);
                dirtyBackgroundNodes.add(nodeId);
            }
            throw e;
        } finally {
            tintRestoreDepth--;
        }
        if ((tr & 2) != 0 && rec.roleSeq == seq) AndroidViewChromeStyle.restoreAppChromeProps(rec, oldId);
        /* A callback destroyed the node or wrote a newer role. */
        if (rec.roleSeq != seq) return false;
        if ((tr & 4) != 0) tintedChromeNodes.add(nodeId);
        if ((tr & 8) != 0) tintedChromeNodes.remove(nodeId);
        if ((tr & 16) != 0) chromeDirty = true;
        boolean flush = (tr & 32) != 0;
        if ((tr & 64) != 0) {
            flush |= AndroidViewChromeStyle.applyChromeRole(
                rec, newId, isDarkSurface, lightPlan, darkPlan, density, this, viewToNode, visited);
        } else {
            rec.state[TextMeasureCache.NS_CHROME_ROLE] = 0L;
        }
        if (flush && rec.roleSeq == seq) markBackgroundDirty(nodeId, rec);
        return rec.roleSeq == seq;
    }

    /** Scalar 12, no side effects: a theme's opaque signed navigation surface ARGB. */
    long planTheme(boolean dark) {
        long plan = TextMeasureCache.scalarOp(6, 12, dark ? 1 : 0, 0, 0, 0);
        if (plan >> 24 != -1) throw new UnsatisfiedLinkError("Invalid SDK theme plan");
        return plan;
    }

    /** Compare with the live latch: a callback may have re-themed since the preflight. */
    void applyThemePlan(boolean dark, long plan) {
        if (hasThemeInit && isDarkSurface == dark) return;
        hasThemeInit = true;
        isDarkSurface = dark;
        themeSeq++;
        rootContainer.setBackgroundColor((int) plan);
        AndroidViewTypes.setBarAppearance(context, dark);
        chromeDirty = true;
        /* Re-theme every chrome role but chrome:root (id 1), which drives this sync; one visited set keeps the
         * nested tint walks O(N) (all tinted roles share the theme's tint). A superseded walk drops the set. */
        IdentityHashMap<View, Boolean> visited = new IdentityHashMap<>();
        for (long id : snapshotIds(nodes)) {
            NodeRecord r = nodes.get(id);
            if (r == null || r.chromeRoleId() <= 1
                    || !tintedChromeNodes.contains(id) && AndroidViewTypes.isTintedChrome(r)) continue;
            long tseq = themeSeq;
            boolean kept = applyChromeRole(id, r, r.chromeRoleId(), null, visited);
            if (!kept || themeSeq != tseq) visited = new IdentityHashMap<>();
        }
    }

    private void trimViewPools(boolean clear) {
        viewPool.trim(clear);
        measureTextCache.clear();
        if (clear) drawableIdCache.clear();
    }

    /** Mount a view with its kind-specific callbacks and a fresh record incarnation. */
    @Override
    public void createView(final long id, int kind) {
        checkUiThread();
        View v;
        AlienScrollView svRef = null;
        TextFieldState tfRef = null;
        ToggleState tgRef = null;

        switch (kind) {
            case AmProtocol.VIEW_TEXT_FIELD: {
                final TextFieldState st = new TextFieldState();
                final EditText et = new EditText(context) {
                    @Override public void onWindowFocusChanged(boolean focused) {
                        super.onWindowFocusChanged(focused);
                        if (focused && st.pendingIme != null) post(st.pendingIme);
                    }
                    @Override protected void onFocusChanged(boolean gain, int dir, android.graphics.Rect rect) {
                        if (!gain) st.pendingIme = null;
                        else if (imeTarget != null && imeTarget != st) imeTarget.pendingIme = null;
                        super.onFocusChanged(gain, dir, rect);
                    }
                    @Override protected void onDetachedFromWindow() {
                        st.pendingIme = null;
                        super.onDetachedFromWindow();
                    }
                };
                et.setSingleLine(true);
                et.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
                et.setImeOptions(EditorInfo.IME_ACTION_DONE);
                et.setFilters(new android.text.InputFilter[] {
                    (source, start, end, dest, dstart, dend) ->
                        AmProtocol.utf8EditExceeds(dest, dstart, dend, source, start, end, AmProtocol.AM_STR_MAX_BYTES)
                            ? dest.subSequence(dstart, dend) : null
                });
                tfRef = st;
                et.addTextChangedListener(new TextWatcher() {
                    @Override
                    public void beforeTextChanged(CharSequence s, int start, int count, int after) {}

                    @Override
                    public void onTextChanged(CharSequence s, int start, int before, int count) {}

                    @Override
                    public void afterTextChanged(Editable s) {
                        if (st.suppressCallback || st.rev[3] == 0L || textChangeListener == null) return;
                        textChangeListener.onTextChange(id, st.rev[3], s.toString(), st.rev[4]);
                    }
                });
                et.setOnEditorActionListener((tv, actionId, event) -> {
                    if (textSubmitListener == null || TextMeasureCache.textRevOp(st.rev, 5, actionId,
                            event != null ? event.getKeyCode() : -1, event != null ? event.getAction() : -1) != 1) {
                        return false;
                    }
                    long ep = st.rev[5] != 0L ? st.rev[6] : st.rev[4];
                    textSubmitListener.onTextSubmit(id, st.rev[5], tv.getText().toString(), ep);
                    return true;
                });
                v = et;
                break;
            }
            case AmProtocol.VIEW_TOGGLE: {
                Switch sw = new Switch(context);
                final ToggleState ts = new ToggleState();
                tgRef = ts;
                sw.setOnCheckedChangeListener((button, checked) -> {
                    if (ts.suppressCallback || ts.handlerId == 0L || toggleListener == null) return;
                    toggleListener.onToggle(id, ts.handlerId, checked, ts.viewEpoch);
                });
                v = sw;
                break;
            }
            case AmProtocol.VIEW_SCROLL_VIEW:
            case AmProtocol.VIEW_LAZY_LIST: {
                FrameLayout host = new FrameLayout(context);
                host.setClipChildren(true);
                host.setClipToPadding(true);
                host.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
                AlienScrollView sv = new AlienScrollView(
                    context, this, id, kind == AmProtocol.VIEW_LAZY_LIST, ++nextScrollBindIncarnation);
                host.addView(sv, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));
                svRef = sv;
                v = host;
                break;
            }
            case AmProtocol.VIEW_NATIVE: {
                FrameLayout host = new FrameLayout(context);
                host.setClipChildren(true);
                v = host;
                break;
            }
            default: {
                /* BUTTON, TEXT, IMAGE, SPACER, and box (BOX / VSTACK / HSTACK / ZSTACK / unknown) kinds: pool op 5. */
                v = viewPool.obtainView(context, kind, DEFAULT_FONT_SIZE_Q4, scaledDensity);
                break;
            }
        }
        if (nodes.get(id) != null) destroyView(id);
        if (v.getId() == View.NO_ID) v.setId(View.generateViewId());
        NodeRecord rec = viewPool.obtainRecord(v, kind);
        rec.scrollView = svRef;
        rec.textField = tfRef;
        rec.toggle = tgRef;
        nodes.put(id, rec);
        viewToNode.put(v, rec);
        /* Teardown callbacks may have recreated id as tinted chrome. */
        tintedChromeNodes.remove(id);
    }

    @Override
    public void destroyView(long id) {
        checkUiThread();
        NodeRecord rec = nodes.remove(id);
        if (rec == null) return;
        delistDirtyImage(rec);
        viewToNode.remove(rec.view);
        tintedChromeNodes.remove(id);
        pendingAssetNodes.remove(id);
        if (rec.hasFlag(TextMeasureCache.NF_BG_DIRTY)) {
            rec.setFlag(TextMeasureCache.NF_BG_DIRTY, false);
            dirtyBackgroundNodes.remove(id);
        }
        /* Unpin first: a throwing drawable clear skips only the detach and pooling. */
        retireNode(rec);
        if (rec.kind == AmProtocol.VIEW_IMAGE) AndroidViewTypes.clearNodeImage(rec);
        if (rec.refreshSpinner != null) {
            AndroidViewTypes.detach(rec.refreshSpinner);
            rec.refreshSpinner = null;
        }
        AndroidViewTypes.detach(rec.view);
        boolean viewRecycled = rec.view.getParent() == null && viewPool.recycleView(rec);
        if (!viewRecycled) viewPool.releaseUnpooledDecorations(rec);
        viewPool.recycleRecord(rec);
    }

    /** Zero rec's incarnation (staling captured continuations even if unpooled), then stop its native host, image
     * job, callbacks, animations, scroll fling, and input echo. */
    private void retireNode(NodeRecord rec) {
        rec.incarnation = 0L;
        rec.roleSeq++;
        hideIme(rec.view);
        AndroidViewChromeStyle.clearBorder(rec, viewPool);
        if (rec.kind == AmProtocol.VIEW_NATIVE) destroyNativeHostedView(rec);
        if (rec.kind == AmProtocol.VIEW_IMAGE) cancelAndUnpinNodeImage(rec);
        AndroidViewChromeStyle.cancelLongPress(uiHandler, rec);
        View target = AndroidViewTypes.semanticView(rec);
        if (rec.gestureListener != null) {
            rec.gestureListener = null;
            target.setOnTouchListener(null);
        }
        if (rec.hasFlag(TextMeasureCache.NF_HAS_BOUND_TAP)) target.setOnClickListener(null);
        if ((rec.dirtyFlags & AndroidViewTypes.DIRTY_A11Y_DELEGATE) != 0) target.setAccessibilityDelegate(null);
        AndroidViewChromeStyle.cancelTransformAnimation(rec);
        AndroidViewChromeStyle.cancelAlphaAnimation(rec);
        if (rec.scrollView != null) AndroidViewTypes.retireScrollView(rec.scrollView);
        if (rec.textField != null) {
            rec.textField.suppressCallback = true;
            rec.textField.desiredFocused = false;
            rec.textField.pendingIme = null;
            if (imeTarget == rec.textField) imeTarget = null;
            if (rec.view instanceof EditText) ((EditText) rec.view).clearComposingText();
        }
        if (rec.toggle != null) rec.toggle.suppressCallback = true;
        if (rec.view.hasFocus()) rec.view.clearFocus();
    }

    @Override
    public void setRoot(long id) {
        checkUiThread();
        activeRootId = id;
        hideIme(mainLayer);
        mainLayer.removeAllViews();
        NodeRecord rec = nodes.get(id);
        if (rec != null) {
            AndroidViewTypes.detach(rec.view);
            mainLayer.addView(rec.view);
        }
    }

    @Override
    public void presentStackWithTransition(PresentationEntry[] entries,
                                           AlienNavTransition.TransitionPlan transition) {
        checkUiThread();
        modalPresenter.presentStackWithTransition(entries, transition);
    }

    @Override
    public void presentStackEntries(PresentationEntry[] entries) {
        checkUiThread();
        modalPresenter.presentStackEntries(entries);
    }

    @Override
    public void onCandidateAborted() {
        checkUiThread();
        /* Flush staged background writes so views match NodeRecord even if the caller never calls clearAll(). */
        applyBatch(planBatch(1));
        modalPresenter.onCandidateAborted();
        for (int i = 0; i < dirtyImageCount; i++) {
            NodeRecord rec = nodes.get(dirtyImageIds[i]);
            if (rec == null) continue;
            rec.dirtyImageSlot = -1;
            rec.pendingImageKey = null;
            rec.setFlag(TextMeasureCache.NF_IMAGE_DIRTY, false);
        }
        dirtyImageCount = 0;
    }

    @Override
    public void onCommitPublished(final long codeEpoch, final long viewEpoch, final long frameSeq) {
        checkUiThread();
        /* Reject before the epochs, staged images or any view callback. */
        final long plan = planBatch(2);
        liveCodeEpoch = codeEpoch;
        liveViewEpoch = viewEpoch;
        /* Each publish commits its staged images and runs its own nav / focus pass at once, so a later abort keeps
         * them; a nested one (from a view callback) leaves its queued entries to the outer step 3. */
        if (publishingCommit) {
            publishCommit(false, plan);
            return;
        }
        publishingCommit = true;
        try {
            publishCommit(true, plan);
        } finally {
            publishingCommit = false;
        }
    }

    /** Step 3 enqueues under the live epochs, which a nested publish may advance. */
    private void publishCommit(boolean owner, long plan) {
        Throwable thrown = null;
        try {
            thrown = commitDirtyImages();
            applyBatch(plan);
            if (chromeDirty) {
                chromeDirty = false;
                flushNodes(tintedChromeNodes);
            }
            modalPresenter.launchPendingNavTransitionOverlay();
            modalPresenter.onCommitPublished();
            long focusRootId = modalPresenter.consumePendingFocusRootId();
            NodeRecord target = (focusRootId != 0L) ? nodes.get(focusRootId) : null;
            if (target != null) {
                AndroidViewTypes.semanticView(target).sendAccessibilityEvent(AccessibilityEvent.TYPE_VIEW_FOCUSED);
            }
        } catch (RuntimeException | Error e) {
            if (thrown == null) thrown = e;
        }
        /* Step 3: show cache hits (evicting one a callback revoked), else apply placeholders and queue misses
         * off-Looper. Op 11 pops the mark a destroyed or recreated node lacks; a stale gen skips an entry that a
         * nested publish re-queued or an icon / bundled asset retired. All run before rethrowing. */
        for (int i = 0; owner && i < commitBitmaps.size(); i++) {
            final long nodeId = commitIds[2 * i], reqGen = commitIds[2 * i + 1];
            final NodeRecord rec = nodes.get(nodeId);
            if (rec == null || rec.imageRequestGen != reqGen
                    || TextMeasureCache.assetOp(rec.state, 11, 0, 0, 0f) <= 0) continue;
            try {
                if (commitBitmaps.get(i) != null) {
                    if (imageLoader.isSourceAllowed(rec.committedImageKey.canonicalSource)) {
                        AndroidViewTypes.setNodeImageBitmap(rec, commitBitmaps.get(i));
                        continue;
                    }
                    rec.setFlag(TextMeasureCache.NF_IMAGE_PINNED, false);
                    imageLoader.unpinOnly(rec.committedImageKey);
                }
                applyImagePlaceholderIfReady(rec);
                /* A placeholder callback that destroyed or re-committed rec bumped its gen. */
                final Key newKey = rec.committedImageKey;
                if (newKey == null || rec.imageRequestGen != reqGen) continue;
                imageLoader.enqueuePostCommit(liveCodeEpoch, liveViewEpoch, nodeId, reqGen, newKey,
                    (ig, ce, ve, nid, rg, k, bitmap) -> {
                        if (ig != instanceGen || ce != liveCodeEpoch || ve != liveViewEpoch) return;
                        NodeRecord cur = nodes.get(nid);
                        if (cur == null || cur.kind != AmProtocol.VIEW_IMAGE
                                || cur.imageRequestGen != rg
                                || cur.committedImageKey == null
                                || !cur.committedImageKey.equals(k)) {
                            return;
                        }
                        if (bitmap != null && !bitmap.isRecycled() && cur.view instanceof ImageView) {
                            cur.setFlag(TextMeasureCache.NF_IMAGE_PINNED, imageLoader.pinIfResident(k));
                            AndroidViewTypes.setNodeImageBitmap(cur, bitmap);
                        }
                    });
            } catch (RuntimeException | Error e) {
                if (thrown == null) thrown = e;
            }
        }
        if (owner) commitBitmaps.clear();
        if (thrown instanceof RuntimeException) throw (RuntimeException) thrown;
        if (thrown != null) throw (Error) thrown;
    }

    /* Steps 1-2 (O(dirty), no view callbacks): queue each staged image for step 3 (id, fresh gen, pinned hit or null
     * = fetch), pinning hits before step 2 releases old keys so sibling swaps never cancel or evict a shared key.
     * Asset op 9 turns NF_IMAGE_DIRTY into the step 3 mark (b1 = old key pinned). Returns step 2's first throw. */
    private Throwable commitDirtyImages() {
        if (profile != AmProtocol.PROFILE_WAVE3_V1) return null;
        for (int i = 0; i < dirtyImageCount; i++) {
            final NodeRecord rec = nodes.get(dirtyImageIds[i]);
            if (rec == null || !rec.hasFlag(TextMeasureCache.NF_IMAGE_DIRTY)) continue;
            rec.dirtyImageSlot = -1;
            int was = TextMeasureCache.assetOp(rec.state, 9, 0, 0, 0f);
            Key oldKey = rec.committedImageKey;
            Key newKey = rec.pendingImageKey;
            rec.pendingImageKey = null;
            rec.committedImageKey = newKey;
            decCommittedImageRef(oldKey);
            incCommittedImageRef(newKey);
            if (oldKey != null) {
                commitReleaseUnpin.set(commitReleaseKeys.size(), was > 0 && (was & 2) != 0);
                commitReleaseKeys.add(oldKey);
            }
            rec.imageRequestGen = imageLoader.nextRequestGen();
            Bitmap cached = (newKey != null && rec.view instanceof ImageView) ? imageLoader.lookupPinned(newKey) : null;
            /* Asset op 10 pins a cache hit, so a step 3 destroy unpins it. */
            if (cached != null) TextMeasureCache.assetOp(rec.state, 10, 0, 0, 0f);
            int n = 2 * commitBitmaps.size();
            if (n == commitIds.length) commitIds = java.util.Arrays.copyOf(commitIds, 2 * n);
            commitIds[n] = dirtyImageIds[i];
            commitIds[n + 1] = rec.imageRequestGen;
            commitBitmaps.add(cached);
        }
        dirtyImageCount = 0;
        /* Step 2: once every committedImageKey is final, pop and release each old key once, even past a throw. */
        Throwable thrown = null;
        for (int i = commitReleaseKeys.size() - 1; i >= 0; i--) {
            try {
                releaseImageKey(commitReleaseKeys.remove(i), commitReleaseUnpin.get(i));
            } catch (RuntimeException | Error e) {
                if (thrown == null) thrown = e;
            }
        }
        return thrown;
    }

    private void incCommittedImageRef(Key key) {
        if (key != null) committedImageRefCounts.merge(key, 1, Integer::sum);
    }

    private void decCommittedImageRef(Key key) {
        if (key != null) committedImageRefCounts.computeIfPresent(key, (k, n) -> (n <= 1) ? null : n - 1);
    }

    /** Unpin `oldKey` if this node pinned it; cancel its job once no committed node references it. */
    private void releaseImageKey(Key oldKey, boolean unpin) {
        if (oldKey != null) imageLoader.release(oldKey, !committedImageRefCounts.containsKey(oldKey), unpin);
    }

    private void cancelAndUnpinNodeImage(NodeRecord rec) {
        rec.imageRequestGen = imageLoader.nextRequestGen();
        /* Asset op 7 drops pending, bundled, dirty, pinned, and the step 3 mark: b0 = was pinned, b1 = was dirty. */
        int was = TextMeasureCache.assetOp(rec.state, 7, 0, 0, 0f);
        Key oldKey = rec.committedImageKey;
        rec.committedImageKey = null;
        /* Delist before the release: a throwing release leaves no stale slot for a later destroyView. */
        rec.pendingImageKey = null;
        delistDirtyImage(rec);
        decCommittedImageRef(oldKey);
        releaseImageKey(oldKey, was > 0 && (was & 1) != 0);
    }

    /** O(1) swap-remove from the dirty list (the tail id takes the slot), before destroyView's callbacks. */
    private void delistDirtyImage(NodeRecord rec) {
        int slot = rec.dirtyImageSlot;
        if (slot >= 0) {
            rec.dirtyImageSlot = -1;
            int last = --dirtyImageCount;
            if (slot != last) {
                long tail = dirtyImageIds[last];
                dirtyImageIds[slot] = tail;
                NodeRecord moved = nodes.get(tail);
                if (moved != null && moved.dirtyImageSlot == last) moved.dirtyImageSlot = slot;
            }
        }
    }

    private void applyImagePlaceholderIfReady(NodeRecord rec) {
        if (!(rec.view instanceof ImageView)) return;
        if (rec.imagePlaceholder != null && !rec.imagePlaceholder.isEmpty()
                && AlienImageUriValidator.isValidAssetId(rec.imagePlaceholder)) {
            int resId = resolveDrawableId(rec.imagePlaceholder, false);
            if (resId != 0) {
                AndroidViewTypes.setNodeImageResource(rec, resId);
                return;
            }
        }
        AndroidViewTypes.clearNodeImage(rec);
    }

    /** Stage only a live node no icon owns: a view callback may destroy rec or recycle it under another id. */
    private void stageNodeImageCandidate(long id, NodeRecord rec) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || rec == null || nodes.get(id) != rec
                || rec.kind != AmProtocol.VIEW_IMAGE || rec.isIcon) {
            return;
        }
        String canonical = !rec.imageUri.isEmpty() ? AlienImageUriValidator.canonicalImageCacheKey(rec.imageUri)
            : rec.assetId.isEmpty() ? null : AlienImageUriValidator.canonicalBundleAssetKey(rec.assetId);
        int targetLong = AlienImageLruCache.targetLongSide(
            (int) rec.state[TextMeasureCache.NS_FRAME_W],
            (int) rec.state[TextMeasureCache.NS_FRAME_H], scaleQ4());
        Key nextKey = (canonical != null && targetLong > 0)
            ? new Key(canonical, targetLong, imageLoader.getPolicyGeneration()) : null;
        /* A dirty record always restages, so a source cleared after staging commits as a clear, never the old key. */
        if (rec.dirtyImageSlot >= 0 || !java.util.Objects.equals(nextKey, rec.committedImageKey)) {
            /* Pass 2 prepares candidate and clears old image without launching any background job. */
            rec.pendingImageKey = nextKey;
            /* Asset op 8 sets NF_IMAGE_DIRTY and returns 1 only on a clean -> dirty transition. */
            if (TextMeasureCache.assetOp(rec.state, 8, 0, 0, 0f) == 1) {
                if (dirtyImageCount == dirtyImageIds.length) {
                    dirtyImageIds = java.util.Arrays.copyOf(dirtyImageIds, dirtyImageCount * 2);
                }
                rec.dirtyImageSlot = dirtyImageCount;
                dirtyImageIds[dirtyImageCount++] = id;
            }
            /* Last: a placeholder setter that destroys (and recycles) rec delists its staged id. */
            applyImagePlaceholderIfReady(rec);
        }
    }

    private ViewGroup resolveChildHost(long parentId) {
        NodeRecord rec = nodes.get(parentId);
        if (rec == null) return null;
        if (rec.scrollView != null) return rec.scrollView.surface;
        return (rec.view instanceof ViewGroup) ? (ViewGroup) rec.view : null;
    }

    @Override
    public void insertChild(long parentId, long childId, int index) {
        checkUiThread();
        NodeRecord parentRec = nodes.get(parentId);
        if (inTintedChrome(parentRec)) chromeDirty = true;
        ViewGroup vg = resolveChildHost(parentId);
        NodeRecord childRec = nodes.get(childId);
        if (vg == null || childRec == null) return;
        View childView = childRec.view;
        AndroidViewTypes.detach(childView);
        /* removeView can reenter: attach only if both bindings still hold and child is still unparented. */
        if (nodes.get(childId) != childRec || childRec.view != childView || childView.getParent() != null
            || (parentId != 0L && nodes.get(parentId) != parentRec) || resolveChildHost(parentId) != vg) return;
        vg.addView(childView, Math.max(0, Math.min(index, vg.getChildCount())));
    }

    @Override
    public void removeChild(long parentId, long childId) {
        checkUiThread();
        NodeRecord parentRec = nodes.get(parentId);
        ViewGroup vg = resolveChildHost(parentId);
        NodeRecord childRec = nodes.get(childId);
        if (vg != null && childRec != null) {
            boolean wasInTintedChrome = !AndroidViewTypes.isTintedChrome(childRec) && inTintedChrome(parentRec);
            View child = childRec.view;
            if (child.getParent() == vg) hideIme(child);
            vg.removeView(child);
            if (wasInTintedChrome) AndroidViewChromeStyle.clearM3ChildTints(childRec.view, viewToNode);
        }
    }

    @Override
    public void moveChild(long parentId, long childId, int toIndex) {
        checkUiThread();
        removeChild(parentId, childId);
        insertChild(parentId, childId, toIndex);
    }

    @Override
    public void setFrame(long id, int xQ4, int yQ4, int wQ4, int hQ4) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) return;
        View v = rec.view;
        int xPx = q4ToPx(xQ4);
        int yPx = q4ToPx(yQ4);
        int wPx = Math.max(0, q4ToPx(wQ4));
        int hPx = Math.max(0, q4ToPx(hQ4));
        /* ALIEN-UI-DESIGN Sec. 2.2.B lazy centered pivot: pin a RenderNode pivot only while a non-identity
         * scale / rotate is active or already pinned (the implicit pivot is centered after layout). */
        int fAct = TextMeasureCache.xformOp(
            rec.state, 3, wQ4, hQ4, Float.floatToRawIntBits(density), rec.dirtyFlags, 0, null);
        if ((fAct & 2) != 0) {
            v.setPivotX(wPx * 0.5f);
            v.setPivotY(hPx * 0.5f);
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_PIVOT;
        }
        if (rec.kind == AmProtocol.VIEW_IMAGE) {
            stageNodeImageCandidate(id, rec);
            if (profile != AmProtocol.PROFILE_WAVE3_V1 && !pendingAssetNodes.contains(id)
                    && rec.hasFlag(TextMeasureCache.NF_HAS_BUNDLED_ASSET)
                    && TextMeasureCache.assetOp(rec.state, 6, 0, 0, density) == 1) {
                /* Bundled (non-empty non-icon id) and the frame density bucket > max(loaded, pending) (asset op 6). */
                if (applyBatchDepth > 0) {
                    pendingAssetNodes.add(id);
                } else {
                    loadBundledAssetAsync(id, rec, rec.assetId);
                }
            }
        }

        /* Scroll content surface, or a LAZY_LIST window surface whose container width changed. */
        if (rec.scrollView != null && rec.scrollView.hostOp(3, hQ4, wPx, 0L) == 1) {
            rec.scrollView.applySurfaceBounds();
        }

        if (v.getParent() instanceof AlienLayoutViewGroup) {
            AlienLayoutViewGroup.setChildFrame(v, xPx, yPx, wPx, hPx);
            return;
        }
        /* Reuse existing FrameLayout params; reassign (and relayout) only when a field actually changed. */
        ViewGroup.LayoutParams existing = v.getLayoutParams();
        FrameLayout.LayoutParams lp = (existing instanceof FrameLayout.LayoutParams)
            ? (FrameLayout.LayoutParams) existing : new FrameLayout.LayoutParams(wPx, hPx);
        int gravity = Gravity.TOP | Gravity.LEFT;
        if (lp != existing || lp.width != wPx || lp.height != hPx || lp.leftMargin != xPx || lp.topMargin != yPx
                || lp.gravity != gravity) {
            lp.width = wPx;
            lp.height = hPx;
            lp.leftMargin = xPx;
            lp.topMargin = yPx;
            lp.gravity = gravity;
            v.setLayoutParams(lp);
        }
    }

    private AlienScrollView scrollViewOf(long nodeId) {
        NodeRecord rec = nodes.get(nodeId);
        return (rec != null) ? rec.scrollView : null;
    }

    @Override
    public void setListWindow(long nodeId, long listId, long totalItems, int itemHQ4,
                              long firstIdx, long endIdx, long logicalBaseYQ4,
                              long windowOriginYQ4, long restoreScrollYQ4,
                              long scrollGen, long jumpSeq) {
        checkUiThread();
        AlienScrollView sv = scrollViewOf(nodeId);
        if (sv == null) return;
        /* Saturating content height, surface bounds, scrollGen/jumpSeq watermarks, and the physical offset
         * (restoreScrollYQ4 - logicalBaseYQ4) are planned and installed in am_sdk_s_list_window_op. */
        int physPx = TextMeasureCache.scrollHostOp(sv.ss, 5, totalItems, itemHQ4, logicalBaseYQ4, windowOriginYQ4,
            restoreScrollYQ4, scrollGen, jumpSeq, AmProtocol.lazyPhysSurfaceQ4(scaleQ4()), sv.getWidth(), density,
            sv.scrollOut);
        if (physPx >= -1) {
            /* Install surface bounds and reposition under callback suppression BEFORE row reprojection. */
            sv.scrollPhysicalSuppressed(physPx, true, true);
        }
    }

    @Override
    public void scrollTo(long nodeId, long targetYQ4, long jumpSeq) {
        scrollToLogical(nodeId, targetYQ4, jumpSeq, 0);
    }

    @Override
    public void scrollRestore(long nodeId, long restoreYQ4, long jumpSeq) {
        scrollToLogical(nodeId, restoreYQ4, jumpSeq, 1);
    }

    /** Commit a logical offset (mode 0 = jumpSeq-gated, 1 = restore, 2 = committed restore) and scroll to it. */
    private void scrollToLogical(long nodeId, long yQ4, long jumpSeq, int mode) {
        checkUiThread();
        AlienScrollView sv = scrollViewOf(nodeId);
        int physPx = (sv != null) ? sv.hostOp(0, yQ4, jumpSeq, mode) : -1;
        if (physPx >= 0) sv.scrollPhysicalSuppressed(physPx, true, false);
    }

    @Override
    public long getScrollBindIncarnation(long nodeId) {
        checkUiThread();
        AlienScrollView sv = scrollViewOf(nodeId);
        return (sv != null) ? sv.bindIncarnation : 0L;
    }

    @Override
    public void ackScroll(long nodeId, long scrollGen, long sampleSeq, long committedLogicalYQ4) {
        checkUiThread();
        AlienScrollView sv = scrollViewOf(nodeId);
        if (sv != null) sv.hostOp(6, scrollGen, committedLogicalYQ4, 0L);
    }

    /** Programmatically align mounted ScrollView with a logical offset under callback suppression. */
    public boolean syncScrollViewPosition(long nodeId, long logicalYQ4) {
        checkUiThread();
        AlienScrollView sv = scrollViewOf(nodeId);
        if (sv == null) return false;
        int physPx = sv.hostOp(0, logicalYQ4, 0L, 3);
        if (physPx >= 0) {
            sv.scrollPhysicalSuppressed(physPx, false, false);
        }
        return true;
    }

    @Override
    public void ackTextCommit(long nodeId, String committedText, long committedRev) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        TextFieldState st = (rec != null) ? rec.textField : null;
        if (st != null) {
            st.committedText = (committedText != null) ? committedText : "";
            TextMeasureCache.textRevOp(st.rev, 2, committedRev, 0L, 0L);
        }
    }

    @Override
    public void restoreCommittedText(long nodeId, String committedText) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        if (rec != null && rec.view instanceof EditText && rec.textField != null) {
            TextFieldState st = rec.textField;
            String target = (committedText != null) ? committedText : st.committedText;
            st.committedText = target;
            AndroidViewChromeStyle.applyEditTextValueSuppressed((EditText) rec.view, st, target);
        }
    }

    @Override
    public void restoreCommittedToggle(long nodeId, boolean committedChecked) {
        checkUiThread();
        setCommittedToggle(nodes.get(nodeId), committedChecked, false);
    }

    /* force (PROP_CHECKED) always calls setChecked so an in-flight Android 15 Switch thumb animation retargets. */
    private static void setCommittedToggle(NodeRecord rec, boolean checked, boolean force) {
        if (rec != null && rec.view instanceof Switch && rec.toggle != null) {
            ToggleState ts = rec.toggle;
            ts.committedChecked = checked;
            Switch sw = (Switch) rec.view;
            if (force || sw.isChecked() != checked) {
                ts.suppressCallback = true;
                try {
                    sw.setChecked(checked);
                } finally {
                    ts.suppressCallback = false;
                }
            }
        }
    }

    @Override
    public void restoreCommittedToggle(long nodeId) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        if (rec != null && rec.toggle != null) {
            restoreCommittedToggle(nodeId, rec.toggle.committedChecked);
        }
    }

    @Override
    public void restoreCommittedScroll(long nodeId, long committedLogicalScrollYQ4) {
        scrollToLogical(nodeId, committedLogicalScrollYQ4, 0L, 2);
    }

    /** Lazily create an idle-timed-out 2-thread asset pool: visible decodes queue unboundedly (stale tasks exit on
     * volatile imageRequestGen before disk reads); speculative prefetch rejects beyond 32 queued. */
    private ThreadPoolExecutor ensureAssetExecutor(boolean prefetch) {
        synchronized (assetCacheLock) {
            if (backendDestroyed) return null;
            ThreadPoolExecutor exec = prefetch ? assetPrefetchExecutor : assetDecodeExecutor;
            if (exec == null) {
                exec = new ThreadPoolExecutor(2, 2, 15L, TimeUnit.SECONDS,
                    new LinkedBlockingQueue<>(prefetch ? 32 : Integer.MAX_VALUE), new PrefetchThreadFactory(),
                    new ThreadPoolExecutor.AbortPolicy());
                exec.allowCoreThreadTimeOut(true);
                if (prefetch) assetPrefetchExecutor = exec; else assetDecodeExecutor = exec;
            }
            return exec;
        }
    }

    private Bitmap getCachedAssetBitmap(String assetId) {
        synchronized (assetCacheLock) {
            CachedBitmap entry = assetBitmapCache.get(assetId);
            if (entry != null && entry.bitmap != null && !entry.bitmap.isRecycled()) return entry.bitmap;
            if (entry != null) assetBitmapCache.remove(assetId);
            return null;
        }
    }

    private int computeAssetBucketPx(NodeRecord rec) {
        return (int) TextMeasureCache.scalarPlan(5, rec.state[TextMeasureCache.NS_FRAME_W],
            rec.state[TextMeasureCache.NS_FRAME_H], density);
    }

    private static String assetCacheKey(String assetId, int bucketPx) {
        return assetId + "#" + bucketPx;
    }

    private Bitmap decodeAndCacheBundledAsset(String assetId, int bucketPx, NodeRecord rec, long reqGen) {
        final String cacheKey = assetCacheKey(assetId, bucketPx);
        boolean allNotFound = true;
        boolean explicit = assetId.endsWith(".jpg") || assetId.endsWith(".png") || assetId.endsWith(".webp");
        for (int i = 0; i < (explicit ? 1 : ASSET_EXTS.length); i++) {
            if (backendDestroyed || (rec != null && rec.imageRequestGen != reqGen)) return null;
            String path = explicit ? assetId : assetId + ASSET_EXTS[i];
            int sample = 1;
            try (InputStream probe = appContext.getAssets().open(path)) {
                allNotFound = false;
                BitmapFactory.Options bounds = new BitmapFactory.Options();
                bounds.inJustDecodeBounds = true;
                BitmapFactory.decodeStream(probe, null, bounds);
                if (bounds.outWidth <= 0 || bounds.outHeight <= 0) continue;
                sample = TextMeasureCache.imgAssetOp(null, 1, bounds.outWidth, bounds.outHeight, bucketPx, null);
            } catch (FileNotFoundException ignored) {
                continue;
            } catch (IOException ignored) {
                allNotFound = false;
                continue;
            }
            if (backendDestroyed || (rec != null && rec.imageRequestGen != reqGen)) return null;
            try (InputStream is = appContext.getAssets().open(path)) {
                BitmapFactory.Options opts = new BitmapFactory.Options();
                opts.inSampleSize = sample;
                /* Opaque JPEG photos decode ~2x faster and consume half the RAM in RGB_565. */
                if (path.endsWith(".jpg")) opts.inPreferredConfig = Bitmap.Config.RGB_565;
                Bitmap bmp = BitmapFactory.decodeStream(is, null, opts);
                if (bmp != null) {
                    if (backendDestroyed || (rec != null && rec.imageRequestGen != reqGen)) {
                        bmp.recycle();
                        return null;
                    }
                    bmp.prepareToDraw();
                    synchronized (assetCacheLock) {
                        if (backendDestroyed) {
                            bmp.recycle();
                            return null;
                        }
                        CachedBitmap existing = assetBitmapCache.get(cacheKey);
                        if (existing != null && !existing.bitmap.isRecycled()) {
                            bmp.recycle();
                            return existing.bitmap;
                        }
                        assetBitmapCache.put(cacheKey, new CachedBitmap(bmp));
                        return bmp;
                    }
                }
            } catch (IOException ignored) {
                /* try next extension */
            } catch (OutOfMemoryError oom) {
                /* Trim cached bitmaps on speculative lookahead or low-RAM decode OOM without crashing the app. */
                synchronized (assetCacheLock) {
                    assetBitmapCache.trimToSize(assetBitmapCache.maxSize() / 2);
                }
                return null;
            }
        }
        /* Only negative-cache definitive FileNotFound across all extensions (never transient I/O or OOM). */
        if (allNotFound) {
            synchronized (assetCacheLock) {
                if (!backendDestroyed && missingAssetCache.size() < ASSET_NEGATIVE_CACHE_CAP) {
                    missingAssetCache.put(assetId, Boolean.TRUE);
                }
            }
        }
        return null;
    }

    /** Asynchronously pre-decode and GPU-warm upcoming indexed sibling photos (e.g. photo_N+1..N+6). */
    private void prefetchSiblingAssets(String assetId, final int bucketPx) {
        if (backendDestroyed || assetId == null) return;
        long[] parsed = new long[2];
        if (TextMeasureCache.imgAssetOp(TextMeasureCache.utf8(assetId), 5, 0, 0, 0, parsed) == 0) return;
        /* The leaf matched "_<ASCII digits>" after >= 1 leading byte, so the UTF-16 index of '_' is > 0. */
        int underChar = assetId.length() - 1 - (int) parsed[0];
        int baseIdx = (int) parsed[1];
        ThreadPoolExecutor exec = ensureAssetExecutor(true);
        if (exec == null) return;
        String prefix = assetId.substring(0, underChar + 1);
        for (int delta = 1; delta <= ASSET_PREFETCH_LOOKAHEAD; delta++) {
            final String nextId = prefix + (baseIdx + delta);
            final String nextKey = assetCacheKey(nextId, bucketPx);
            if (getCachedAssetBitmap(nextKey) != null || missingAssetCache.containsKey(nextId)) continue;
            if (inFlightAssetPrefetch.putIfAbsent(nextKey, Boolean.TRUE) != null) continue;
            try {
                exec.execute(() -> {
                    android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_BACKGROUND);
                    try {
                        if (!backendDestroyed && getCachedAssetBitmap(nextKey) == null
                                && !missingAssetCache.containsKey(nextId)) {
                            decodeAndCacheBundledAsset(nextId, bucketPx, null, 0L);
                        }
                    } finally {
                        inFlightAssetPrefetch.remove(nextKey);
                    }
                });
            } catch (RuntimeException rejected) {
                inFlightAssetPrefetch.remove(nextKey);
                return;
            }
        }
    }

    /** Drop a deferred or in-flight bundled-asset load for `id` and forget its buckets and loaded id (asset op 0). */
    private void resetBundledAsset(long id, NodeRecord rec) {
        pendingAssetNodes.remove(id);
        rec.imageRequestGen = imageLoader.nextRequestGen();
        TextMeasureCache.assetOp(rec.state, 0, 0, 0, 0f);
        rec.loadedAssetId = "";
    }

    private void loadBundledAssetAsync(final long nodeId, final NodeRecord rec, final String assetId) {
        final long inc = rec.incarnation;
        final int seq = rec.assetSeq;
        final long reqGen = imageLoader.nextRequestGen();
        rec.imageRequestGen = reqGen;
        final boolean valid = assetId != null
            && TextMeasureCache.imgAssetOp(TextMeasureCache.utf8(assetId), 4, 0, 0, 0, null) != 0;
        final int bucketPx = valid ? computeAssetBucketPx(rec) : 0;
        final String cacheKey = valid ? assetCacheKey(assetId, bucketPx) : null;
        Bitmap cached = valid ? getCachedAssetBitmap(cacheKey) : null;
        if (cached != null) {
            TextMeasureCache.assetOp(rec.state, 2, bucketPx, 1, 0f);
            rec.loadedAssetId = assetId;
            AndroidViewTypes.setNodeImageBitmap(rec, cached);
            prefetchSiblingAssets(assetId, bucketPx);
            return;
        }
        /* Invalid or known-missing ids reset (op 0); otherwise keep the displayed lower-resolution bitmap during a
         * frame-growth bucket upgrade of the same id (op 4, avoiding visible flicker on rotation/lightbox). */
        boolean reset = !valid || missingAssetCache.containsKey(assetId);
        int same = (!reset && assetId.equals(rec.loadedAssetId)) ? 1 : 0;
        if (TextMeasureCache.assetOp(rec.state, reset ? 0 : 4, same, 0, 0f) > 0) {
            rec.loadedAssetId = "";
            applyImagePlaceholderIfReady(rec);
        }
        if (reset || rec.staleAsset(inc, seq) || rec.imageRequestGen != reqGen) return;
        ThreadPoolExecutor exec = ensureAssetExecutor(false);
        if (exec == null) {
            TextMeasureCache.assetOp(rec.state, 1, 0, 0, 0f);
            return;
        }
        TextMeasureCache.assetOp(rec.state, 5, bucketPx, 0, 0f);
        try {
            exec.execute(() -> {
                android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_BACKGROUND);
                if (backendDestroyed || rec.imageRequestGen != reqGen) return;
                Bitmap ready = getCachedAssetBitmap(cacheKey);
                if (ready == null) ready = decodeAndCacheBundledAsset(assetId, bucketPx, rec, reqGen);
                if (backendDestroyed || rec.imageRequestGen != reqGen) return;
                final Bitmap decoded = ready;
                uiHandler.post(() -> {
                    if (backendDestroyed) return;
                    NodeRecord cur = nodes.get(nodeId);
                    if (cur != rec || cur.kind != AmProtocol.VIEW_IMAGE
                            || cur.imageRequestGen != reqGen
                            || !assetId.equals(cur.assetId)) {
                        return;
                    }
                    if (decoded == null || decoded.isRecycled()) {
                        /* Drop the pending bucket; a definitive miss also clears NF_HAS_BUNDLED_ASSET. */
                        TextMeasureCache.assetOp(cur.state, 1, missingAssetCache.containsKey(assetId) ? 1 : 0, 0, 0f);
                        return;
                    }
                    TextMeasureCache.assetOp(cur.state, 2, bucketPx, 0, 0f);
                    cur.loadedAssetId = assetId;
                    AndroidViewTypes.setNodeImageBitmap(cur, decoded);
                    prefetchSiblingAssets(assetId, bucketPx);
                });
            });
        } catch (RuntimeException ignored) {
            /* Executor shutting down during backend destroy(). */
            TextMeasureCache.assetOp(rec.state, 1, 0, 0, 0f);
        }
    }

    private void destroyNativeHostedView(NodeRecord rec) {
        rec.mountGen = ++nextMountGen;
        rec.setFlag(TextMeasureCache.NF_NATIVE_MOUNTED, false);
        if (rec.nativeHostedView != null) {
            AlienNativeRegistries.NativeViewFactory<View> f = nativeViewRegistry.get(rec.nativeKind);
            View hv = rec.nativeHostedView;
            rec.nativeHostedView = null;
            if (f != null) {
                try { f.destroy(hv); } catch (RuntimeException ignored) {}
            }
            if (rec.view instanceof ViewGroup) ((ViewGroup) rec.view).removeView(hv);
        }
    }

    private void mountNativeHostedViewIfReady(final long id, final NodeRecord rec) {
        if (rec.kind != AmProtocol.VIEW_NATIVE || rec.hasFlag(TextMeasureCache.NF_NATIVE_MOUNTED)
                || rec.nativeKind == null) {
            return;
        }
        rec.setFlag(TextMeasureCache.NF_NATIVE_MOUNTED, true);
        final AlienNativeRegistries.NativeViewFactory<View> f = nativeViewRegistry.get(rec.nativeKind);
        if (f == null) return; /* Unregistered kind mounts inert empty FrameLayout placeholder. */
        final long capturedMountGen = rec.mountGen;
        AlienNativeRegistries.NativeEventEmitter emitter = (code, arg1, arg2, payload) -> {
            long[] binding = rec.nativeBinding;
            if (binding == null) return;
            long epoch = liveViewEpoch;
            Runnable send = () -> {
                NodeRecord cur = nodes.get(id);
                if (backendDestroyed || cur == null || cur.mountGen != capturedMountGen || cur.nativeHostedView == null
                    || cur.nativeBinding != binding || liveViewEpoch != epoch || nativeEventListener == null) return;
                nativeEventListener.onNativeEvent(id, binding[0], code, (int) arg1, arg2,
                    payload != null ? payload : "", epoch != 0 ? epoch : binding[1]);
            };
            if (Looper.myLooper() == Looper.getMainLooper()) send.run(); else uiHandler.post(send);
        };
        try {
            View hv = f.create(rec.nativeKind, rec.nativeConfig, emitter);
            if (hv != null && rec.view instanceof ViewGroup) {
                ((ViewGroup) rec.view).addView(hv, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));
                rec.nativeHostedView = hv;
            }
        } catch (RuntimeException ignored) {
            destroyNativeHostedView(rec);
        }
    }

    // Only the first turn may acquire focus. Retry a refused input connection for at most two more frames.
    private void focusEditor(View v, TextFieldState st) {
        if (imeTarget != null) imeTarget.pendingIme = null;
        imeTarget = st;
        st.pendingIme = new Runnable() {
            int attempts;
            public void run() {
                if (st.pendingIme != this || backendDestroyed || !st.desiredFocused) return;
                if (!v.isAttachedToWindow() || !v.hasWindowFocus() || !v.isEnabled()) return;
                if (attempts++ == 0) {
                    if ((v.isFocused() || v.requestFocus()) && v.post(this)) return;
                } else if (v.isFocused()) {
                    InputMethodManager ime = v.getContext().getSystemService(InputMethodManager.class);
                    if (ime != null && !ime.showSoftInput(v, InputMethodManager.SHOW_IMPLICIT)
                            && attempts < 4 && st.pendingIme == this && v.postDelayed(this, 16)) return;
                }
                if (st.pendingIme == this) st.pendingIme = null;
            }
        };
        if (!v.post(st.pendingIme)) st.pendingIme = null;
    }

    private void enableField(View v, TextFieldState st, boolean enabled) {
        v.setEnabled(enabled);
        if (enabled && st.pendingIme != null) v.post(st.pendingIme);
    }

    // Android can clear focus before dispatching detach, so capture the editor and token first.
    static void hideIme(View root) {
        View v = root == null ? null : root.findFocus();
        if (!(v instanceof EditText)) return;
        InputMethodManager ime = v.getContext().getSystemService(InputMethodManager.class);
        if (ime != null && v.getWindowToken() != null) ime.hideSoftInputFromWindow(v.getWindowToken(), 0);
        v.clearFocus();
    }

    /** Apply integer properties on the UI thread, leaving unsupported IDs inert. */
    @Override
    public void setPropInt(long id, int propId, int value) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) return;
        View v = rec.view;
        boolean on = value != 0;
        if (propId == AmProtocol.PROP_FONT_SIZE_Q4) {
            AndroidViewTypes.applyTypo(v, 11, value, scaledDensity);
        } else if (propId == AmProtocol.PROP_FG_RGBA || propId == AmProtocol.PROP_FONT_WEIGHT
                || propId == AmProtocol.PROP_MAX_LINES || propId == AmProtocol.PROP_TEXT_ALIGN
                || propId == AmProtocol.PROP_INPUT_TYPE || propId == AmProtocol.PROP_RETURN_KEY) {
            applyTextProp(rec, propId, value);
        } else if (propId == AmProtocol.PROP_OPACITY_Q8) {
            final float targetA = Math.max(0f, Math.min(1f, value / 255.0f));
            int ap = TextMeasureCache.alphaPlan(rec.state, targetA, v.getAlpha(),
                (rec.alphaEndAction != null ? 1 : 0) | (ValueAnimator.areAnimatorsEnabled() ? 2 : 0),
                rec.dirtyFlags, propOut);
            // Alpha plan: 1 cancel, 2 set, 4 animate, ap >>> 3 gives the new dirty flags.
            if ((ap & 1) != 0) AndroidViewChromeStyle.cancelAlphaAnimation(rec);
            if (nodes.get(id) != rec || rec.view != v) return;
            if ((ap & 2) != 0) v.setAlpha(targetA);
            if ((ap & 4) != 0) {
                Runnable endAction = new Runnable() {
                    @Override
                    public void run() {
                        if (rec.alphaEndAction != this) return;
                        rec.alphaEndAction = null;
                        rec.setDirty(AndroidViewTypes.DIRTY_ALPHA, targetA != 1f);
                    }
                };
                rec.alphaEndAction = endAction;
                v.animate().alpha(targetA).setDuration(propOut[0]).withEndAction(endAction).start();
            }
            if (nodes.get(id) == rec && rec.view == v) {
                rec.setDirty(AndroidViewTypes.DIRTY_ALPHA, ((ap >>> 3) & AndroidViewTypes.DIRTY_ALPHA) != 0);
            }
        } else if (propId == AmProtocol.PROP_CHECKED) {
            setCommittedToggle(rec, on, true);
        } else if (propId == AmProtocol.PROP_ENABLED) {
            TextMeasureCache.propIntOp(rec.state, propId, value, 0, null);
            if (rec.textField != null) {
                enableField(v, rec.textField, TextMeasureCache.textRevOp(rec.textField.rev, 4, value, 0L, 0L) == 1);
            } else {
                v.setEnabled(on);
                rec.setDirty(AndroidViewTypes.DIRTY_ENABLED, !on);
                if (rec.scrollView != null) rec.scrollView.setEnabled(on);
            }
            AndroidViewChromeStyle.applyWave3Accessibility(profile, rec);
        } else if (propId == AmProtocol.PROP_CLIP) {
            if (v instanceof ViewGroup) {
                if (rec.scrollView != null) rec.scrollView.pinViewportClip();
                ((ViewGroup) v).setClipChildren(on || rec.scrollView != null);
                ((ViewGroup) v).setClipToPadding(on || rec.scrollView != null);
                rec.setDirty(AndroidViewTypes.DIRTY_GROUP_CLIP, on);
                int ca = TextMeasureCache.clipPlan(rec.state, value,
                    (rec.dirtyFlags & AndroidViewTypes.DIRTY_OUTLINE) != 0 ? 1 : 0);
                if (ca == 1) {
                    v.setOutlineProvider(ViewOutlineProvider.BOUNDS);
                    v.setClipToOutline(true);
                    rec.dirtyFlags |= AndroidViewTypes.DIRTY_OUTLINE;
                } else if (ca == 2) {
                    // Keep the outline for shadows until recycle.
                    v.setClipToOutline(false);
                }
                AndroidViewChromeStyle.applyRoundedClip(rec, viewPool);
            }
        } else if (propId == AmProtocol.PROP_TEXT_REV) {
            if (rec.textField != null && v instanceof EditText) {
                AndroidViewChromeStyle.stageTextPair((EditText) v, rec.textField, 0, value);
            }
        } else if (propId == AmProtocol.PROP_SCROLL_CONTENT_H) {
            if (rec.scrollView != null && rec.scrollView.hostOp(4, value, rec.scrollView.getWidth(), 0L) == 1) {
                rec.scrollView.applySurfaceBounds();
            }
        } else if (propId == AmProtocol.PROP_FOCUSED) {
            TextFieldState st = rec.textField;
            if (st == null || !(v instanceof EditText)) return;
            st.desiredFocused = on;
            st.pendingIme = null;
            if (on) focusEditor(v, st);
            else hideIme(v);
        } else if (propId >= 1 && propId <= AmProtocol.PROP_SHEET_DETENT && propId != AmProtocol.PROP_FIELD_ID) {
            long[] out = propId == AmProtocol.PROP_BG_RGBA || propId == AmProtocol.PROP_IMAGE_FIT ? propOut : null;
            boolean root = propId == AmProtocol.PROP_BG_RGBA && rec.chromeRoleId() == 1;
            long lightPlan = root ? planTheme(false) : 0, darkPlan = root ? planTheme(true) : 0;
            int act = TextMeasureCache.styleOp(rec.state, propId, value, density, out);
            if ((act & ~255) != 256) throw new UnsatisfiedLinkError("Invalid SDK style plan");
            long seq = rec.roleSeq;
            if ((act & 2) != 0) applyThemePlan(propOut[1] != 0L, propOut[1] != 0L ? darkPlan : lightPlan);
            if (rec.roleSeq != seq) return;
            if ((act & 1) != 0) markBackgroundDirty(id, rec);
            if ((act & 16) != 0) {
                if (v.getZ() != (float) value) v.setZ(value);
                AndroidViewChromeStyle.updateZDirty(rec);
            }
            if ((act & 128) != 0 && v instanceof ImageView && !rec.isIcon) applyImageFit(rec, null);
            if ((act & 64) != 0) AndroidViewChromeStyle.updateRefreshSpinner(context, rec, q4ToPx(24 * 16));
            if ((act & 8) != 0) AndroidViewChromeStyle.applyWave3Accessibility(profile, rec);
            if ((act & 4) != 0) AndroidViewChromeStyle.applyCompositorTransform(rec, density);
        }
    }

    /** Decode typography and IME writes in one scalar call without copying node state or sharing scratch output. */
    private void applyTextProp(NodeRecord rec, int propId, int value) {
        View v = rec.view;
        if (propId >= AmProtocol.PROP_INPUT_TYPE && !(v instanceof EditText)) return;
        int input = propId == AmProtocol.PROP_INPUT_TYPE ? ((EditText) v).getInputType() : 0;
        long plan = TextMeasureCache.scalarOp(6, 9, propId, value, input, 0);
        int op = (int) (plan >>> 32) - 256;
        if (op < 12 || op > 17 || (op >= 16 && !(v instanceof EditText))) {
            throw new UnsatisfiedLinkError("Invalid SDK text plan");
        }
        int arg = (int) plan;
        if (op == 12) {
            rec.fgColorArgb = arg;
            rec.hasFgColor = true;
            if (rec.isIcon && v instanceof ImageView)
                AndroidViewChromeStyle.m3ViewColor(v, rec, arg, null, 2, null, 0L, null, 0L, false);
        }
        if (op == 16) applyInputType(rec, (EditText) v, arg);
        else if (op == 17) ((EditText) v).setImeOptions(arg);
        else AndroidViewTypes.applyTypo(v, op, arg, scaledDensity);
        if (op == 12 && inTintedChrome(rec)) chromeDirty = true;
    }

    /** Preserve selection and suppress callbacks while changing the field's input type. */
    private void applyInputType(NodeRecord rec, EditText et, int it) {
        if (et.getInputType() == it) return;
        int s0 = et.getSelectionStart();
        int s1 = et.getSelectionEnd();
        TextFieldState st = rec.textField;
        boolean prevSup = st != null && st.suppressCallback;
        if (st != null) st.suppressCallback = true;
        try {
            et.setInputType(it);
        } finally {
            if (st != null) st.suppressCallback = prevSup;
        }
        int n = et.getText().length();
        if (s0 >= 0 && s1 >= 0) et.setSelection(Math.min(s0, n), Math.min(s1, n));
    }

    /** Reapply PROP_IMAGE_FIT (1 CENTER_CROP, 2 FIT_XY, else FIT_CENTER), or `dflt` while no fit is set. */
    private static void applyImageFit(NodeRecord rec, ScaleType dflt) {
        int fit = (int) rec.state[29];
        ((ImageView) rec.view).setScaleType(!rec.hasFlag(TextMeasureCache.NF_HAS_IMAGE_FIT) ? dflt
            : fit == 1 ? ScaleType.CENTER_CROP : fit == 2 ? ScaleType.FIT_XY : ScaleType.FIT_CENTER);
    }

    /** PROP_ASSET_ID: an icon, a staged Wave 3 image, or a bundled asset (the first and last retire Wave 3 state). */
    private void setAssetId(long id, NodeRecord rec, String text) {
        rec.assetId = text;
        long inc = rec.incarnation;
        int seq = ++rec.assetSeq;
        boolean icon = rec.view instanceof ImageView && text.startsWith("icon:");
        boolean wave3 = profile == AmProtocol.PROFILE_WAVE3_V1 && rec.kind == AmProtocol.VIEW_IMAGE;
        if ((icon || !wave3) && rec.kind == AmProtocol.VIEW_IMAGE) cancelAndUnpinNodeImage(rec);
        if (icon) {
            resetBundledAsset(id, rec);
            rec.isIcon = true;
            int resId = resolveDrawableId(text, true);
            ((ImageView) rec.view).setScaleType(ScaleType.FIT_CENTER);
            if (rec.staleAsset(inc, seq)) return;
            if (resId != 0) AndroidViewTypes.setNodeImageResource(rec, resId);
            else if (wave3) AndroidViewTypes.clearNodeImage(rec);
            if (rec.staleAsset(inc, seq)) return;
            if (rec.hasFgColor) AndroidViewTypes.setNodeImageTint(rec, ColorStateList.valueOf(rec.fgColorArgb));
            if (inTintedChrome(rec)) chromeDirty = true;
        } else if (wave3) {
            pendingAssetNodes.remove(id);
            TextMeasureCache.assetOp(rec.state, 1, 1, 0, 0f);
            boolean wasIcon = rec.isIcon;
            rec.isIcon = false;
            /* Stage the held URI or asset before any view callback, so a publish nested in one commits it; a leaving
             * icon (even a missed one) with nothing staged yields to the placeholder, then gets its image fit back. */
            stageNodeImageCandidate(id, rec);
            if (wasIcon && rec.dirtyImageSlot < 0 && rec.committedImageKey == null && !rec.staleAsset(inc, seq)) {
                applyImagePlaceholderIfReady(rec);
            }
            if (wasIcon && !rec.staleAsset(inc, seq)) applyImageFit(rec, ScaleType.CENTER_INSIDE);
            if (!rec.staleAsset(inc, seq)) AndroidViewTypes.setNodeImageTint(rec, null);
        } else if (rec.view instanceof ImageView) {
            rec.isIcon = false;
            /* Asset state first (tint / scale callbacks may re-enter setFrame); a nested set / destroy wins. */
            if (text.isEmpty()) {
                resetBundledAsset(id, rec);
                AndroidViewTypes.clearNodeImage(rec);
            } else {
                /* Drawable resources first; drawableIdCache caches misses as 0 (O(1), 1024 entries). */
                int resId = resolveDrawableId(text, false);
                if (resId != 0) {
                    resetBundledAsset(id, rec);
                    AndroidViewTypes.setNodeImageResource(rec, resId);
                } else if (applyBatchDepth > 0) {
                    /* Defer to endApplyBatch(): OP_SET_FRAME sets bounds before computeAssetBucketPx(). */
                    rec.imageRequestGen = imageLoader.nextRequestGen();
                    int same = text.equals(rec.loadedAssetId) ? 1 : 0;
                    if (TextMeasureCache.assetOp(rec.state, 3, same, 0, 0f) > 0) rec.loadedAssetId = "";
                    pendingAssetNodes.add(id);
                } else {
                    loadBundledAssetAsync(id, rec, text);
                }
            }
            if (rec.staleAsset(inc, seq)) return;
            AndroidViewTypes.setNodeImageTint(rec, null);
            if (rec.staleAsset(inc, seq)) return;
            applyImageFit(rec, ScaleType.CENTER_CROP);
            if (rec.staleAsset(inc, seq)) return;
            if (applyBatchDepth > 0) markBackgroundDirty(id, rec);
            else AndroidViewChromeStyle.applyRoundedClip(rec, viewPool);
        }
    }

    @Override
    public void setPropString(long id, int propId, String value) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) return;
        View v = rec.view;
        String text = (value != null) ? value : "";
        switch (propId) {
            case AmProtocol.PROP_TEXT:
                if (v instanceof EditText) {
                    EditText et = (EditText) v;
                    if (rec.textField != null) {
                        /* Stage pendingText and flush once paired with pendingRev. */
                        rec.textField.pendingText = text;
                        AndroidViewChromeStyle.stageTextPair(et, rec.textField, 1, 0L);
                    } else {
                        et.setText(text);
                    }
                } else if (v instanceof TextView) {
                    AndroidViewTypes.applyTextDeduplicated((TextView) v, text);
                }
                break;
            case AmProtocol.PROP_PLACEHOLDER:
                if (v instanceof EditText) ((EditText) v).setHint(text);
                break;
            case AmProtocol.PROP_ASSET_ID:
                setAssetId(id, rec, text);
                break;
            case AmProtocol.PROP_IMAGE_URI:
                rec.imageUri = text;
                stageNodeImageCandidate(id, rec);
                break;
            case AmProtocol.PROP_IMAGE_PLACEHOLDER:
                rec.imagePlaceholder = text;
                if (rec.committedImageKey == null && !rec.isIcon
                        && (rec.loadedAssetId == null || rec.loadedAssetId.isEmpty())) {
                    applyImagePlaceholderIfReady(rec);
                }
                break;
            case AmProtocol.PROP_A11Y_LABEL:
                rec.a11yLabel = text;
                if (profile == AmProtocol.PROFILE_WAVE3_V1) {
                    AndroidViewChromeStyle.applyWave3Accessibility(profile, rec);
                } else {
                    AndroidViewTypes.semanticView(rec).setContentDescription(text);
                    rec.dirtyFlags |= AndroidViewTypes.DIRTY_DESCRIPTION;
                }
                break;
            case AmProtocol.PROP_A11Y_ROLE:
                /* O(1) prefix guard: a plain role passes id 0 without a role-id JNI crossing or UTF-8 scan. */
                boolean chrome = text.startsWith("chrome:");
                if (!applyChromeRole(id, rec, chrome ? TextMeasureCache.chromeRoleId(text) : 0, text, null)) break;
                if (!chrome) {
                    if (profile == AmProtocol.PROFILE_WAVE3_V1) {
                        AndroidViewChromeStyle.applyWave3Accessibility(profile, rec);
                    } else if (("progress".equalsIgnoreCase(text) || "progressbar".equalsIgnoreCase(text))
                            && v instanceof AlienLayoutViewGroup) {
                        AlienLayoutViewGroup box = (AlienLayoutViewGroup) v;
                        if (box.getChildCount() == 0) {
                            ProgressBar pb = new ProgressBar(context, null, android.R.attr.progressBarStyleHorizontal);
                            pb.setIndeterminate(true);
                            box.addView(pb, new ViewGroup.LayoutParams(MATCH_PARENT, MATCH_PARENT));
                            rec.setFlag(TextMeasureCache.NF_HAS_SYNTH_CHILD, true);
                        }
                    }
                }
                break;
            case AmProtocol.PROP_TEST_ID:
                AndroidViewTypes.semanticView(rec).setTag(text);
                rec.dirtyFlags |= AndroidViewTypes.DIRTY_TAG;
                break;
            case AmProtocol.PROP_NATIVE_KIND:
                if (rec.kind == AmProtocol.VIEW_NATIVE) {
                    if (text.equals(rec.nativeKind) && rec.nativeHostedView != null) return;
                    if (rec.nativeKind != null) destroyNativeHostedView(rec);
                    rec.nativeKind = text;
                    rec.mountGen = ++nextMountGen;
                    mountNativeHostedViewIfReady(id, rec);
                }
                break;
            case AmProtocol.PROP_NATIVE_CONFIG:
                if (rec.kind == AmProtocol.VIEW_NATIVE) {
                    rec.nativeConfig = text;
                    if (rec.hasFlag(TextMeasureCache.NF_NATIVE_MOUNTED) && rec.nativeHostedView != null) {
                        AlienNativeRegistries.NativeViewFactory<View> f = nativeViewRegistry.get(rec.nativeKind);
                        if (f != null) {
                            try { f.updateConfig(rec.nativeHostedView, text); }
                            catch (RuntimeException ignored) { destroyNativeHostedView(rec); }
                        }
                    }
                }
                break;
            default:
                break;
        }
    }

    @Override
    public void unsetProp(long id, int propId) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) return;
        /* 1 = styled scalar (BG/BORDER/RADIUS/Z/NAV_TRANSITION), 2 = string prop, 0 = other. */
        long propClass = TextMeasureCache.colorMathOp(10, propId, 0);
        if (propClass == 1L) {
            int act = TextMeasureCache.propIntOp(rec.state, -propId, 0, 0, propOut);
            boolean resetElev = propOut[1] != 0L;
            if ((act & 1) != 0) {
                markBackgroundDirty(id, rec);
            }
            if ((act & 32) != 0) {
                View v = rec.view;
                PooledButton pb = (v instanceof PooledButton) ? (PooledButton) v : null;
                v.setTranslationZ(pb != null ? pb.defaultTranslationZ : 0f);
                if (resetElev) v.setElevation(pb != null ? pb.defaultElevation : 0f);
                AndroidViewChromeStyle.updateZDirty(rec);
            }
        } else if (AmProtocol.isProfileI32Prop(profile, propId)) {
            setPropInt(id, propId, AmProtocol.i32PropDefault(propId));
        } else if (propClass == 2L) {
            setPropString(id, propId, "");
        } else if (propId == AmProtocol.PROP_TEST_ID && (rec.dirtyFlags & AndroidViewTypes.DIRTY_TAG) != 0) {
            AndroidViewTypes.semanticView(rec).setTag(null);
            rec.dirtyFlags &= ~AndroidViewTypes.DIRTY_TAG;
        }
    }

    /** Apply one tagged bind action. Only tap and toggle change accessibility stop eligibility. */
    @Override
    public void bindEvent(long id, int eventKind, long handlerId, long viewEpoch) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) return;
        View v = rec.view;
        View target = AndroidViewTypes.semanticView(rec);
        AlienScrollView sv = rec.scrollView;
        int flags = (sv != null ? 1 : 0) | (rec.textField != null ? 2 : 0)
            | (target instanceof PooledButton && ((PooledButton) target).defaultClickable ? 4 : 0);
        // act: 1/2 drop/set touch, 3 scroll, 4 change, 5/6 toggle off/on, 7/8 clear tap, 9 tap, 10 native.
        int act = TextMeasureCache.gestureOp(rec.binds, 6, eventKind, handlerId, viewEpoch, flags, 1, null) - 256;
        if (act < 0 || act > 10 || (act == 10) != (eventKind == AmProtocol.EV_NATIVE_EVENT)
                || (act == 3 && sv == null) || (act == 4 && rec.textField == null)) {
            throw new UnsatisfiedLinkError("Invalid SDK bind plan");
        }
        if (act == 10) {
            if (rec.kind != AmProtocol.VIEW_NATIVE) return;
            rec.nativeBinding = handlerId == 0 ? null : new long[]{handlerId, viewEpoch};
        } else if (act == 1 || act == 2) {
            AndroidViewChromeStyle.updateWave3GestureTouchListener(id, rec, act == 2, this);
        } else if (act == 3) {
            sv.scrollHandlerId = handlerId;
            sv.scrollViewEpoch = viewEpoch;
            sv.bindIncarnation = ++nextScrollBindIncarnation;
        } else if (act == 4) {
            /* Stores the change binding; the field is enabled iff PROP_ENABLED and a handler is bound. */
            int enabled = TextMeasureCache.textRevOp(rec.textField.rev, 3, 0, handlerId, viewEpoch);
            if (enabled >= 0 && v instanceof EditText) enableField(v, rec.textField, enabled == 1);
        } else if (act == 5 || act == 6) {
            rec.setFlag(TextMeasureCache.NF_HAS_BOUND_TOGGLE, act == 6);
            if (rec.toggle != null) {
                rec.toggle.handlerId = handlerId;
                rec.toggle.viewEpoch = viewEpoch;
            }
            AndroidViewChromeStyle.applyWave3Accessibility(profile, rec);
        } else if (act >= 7) {
            rec.setFlag(TextMeasureCache.NF_HAS_BOUND_TAP, act == 9);
            long incarnation = rec.incarnation;
            target.setOnClickListener(act != 9 ? null : view -> {
                if (tapListener != null) tapListener.onTap(id, handlerId, viewEpoch);
                if (nodes.get(id) != rec || rec.incarnation != incarnation || rec.view != v) return;
                if (ValueAnimator.areAnimatorsEnabled() && TextMeasureCache.xformOp(
                        rec.state, 2, rec.transformAnimator != null ? 1 : 0, 0, 0, 0, 0, null) != 0) {
                    AndroidViewChromeStyle.startFeedbackScale(rec, 0.94f, 180L);
                }
            });
            if (act != 9) target.setClickable(false);
            rec.setDirty(AndroidViewTypes.DIRTY_TAP, act != 7);
            if (rec.textField != null) TextMeasureCache.textRevOp(rec.textField.rev, 3, 1, handlerId, viewEpoch);
            AndroidViewChromeStyle.applyWave3Accessibility(profile, rec);
        }
    }

    /** StaticLayout + TextPaint text size at fontScale / scaledDensity (as TextView renders), clamped q4 dp. */
    @Override
    public MeasuredSize measureText(int fontId, int fontWeight, int fontSizeQ4,
                                    int maxWidthQ4, int maxLines, String text) {
        checkUiThread();
        int fs = (fontSizeQ4 > 0) ? fontSizeQ4 : DEFAULT_FONT_SIZE_Q4;
        boolean bold = (fontWeight >= 600);
        String s = (text != null) ? text : "";
        int sizeAndWeight = (fs << 1) | (bold ? 1 : 0);
        boolean cacheable = s.length() <= 160 && fs < (1 << 30);
        int hash = 0;
        if (cacheable) {
            hash = TextMeasureCache.hash(fontId, sizeAndWeight, maxWidthQ4, maxLines, s);
            MeasuredSize hit = measureTextCache.get(hash, fontId, sizeAndWeight, maxWidthQ4, maxLines, s);
            if (hit != null) return hit;
        }
        MeasuredSize result = measureTextUncached(fs, bold, maxWidthQ4, maxLines, s);
        if (cacheable) measureTextCache.put(hash, fontId, sizeAndWeight, maxWidthQ4, maxLines, s, result);
        return result;
    }

    private MeasuredSize measureTextUncached(int fs, boolean bold, int maxWidthQ4, int maxLines, String s) {
        TextPaint paint = measurePaint;
        if (fs != cachedFmFontSizeQ4 || bold != cachedFmBold
                || Float.compare(scaledDensity, cachedFmScaledDensity) != 0) {
            paint.setTextSize(fontQ4ToPx(fs));
            paint.setTypeface(bold ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
            paint.getFontMetricsInt(cachedFm);
            cachedSingleLineHeightPx = Math.max(0, cachedFm.bottom - cachedFm.top);
            cachedFmFontSizeQ4 = fs;
            cachedFmBold = bold;
            cachedFmScaledDensity = scaledDensity;
        }
        int maxPx = (maxWidthQ4 > 0) ? Math.max(1, q4ToPx(maxWidthQ4)) : Integer.MAX_VALUE;
        if (s.isEmpty()) {
            return measuredQ4(0, cachedSingleLineHeightPx, 0);
        }
        if (TextMeasureCache.isSimpleSingleLineLtr(s)) {
            int desiredPx = (int) Math.ceil(paint.measureText(s));
            if (desiredPx <= maxPx) return measuredQ4(Math.max(1, desiredPx), cachedSingleLineHeightPx, maxWidthQ4);
        }
        int desiredPx = (int) Math.ceil(Layout.getDesiredWidth(s, paint));
        int layoutWidthPx = Math.min(maxPx, Math.max(1, desiredPx));
        StaticLayout layout = StaticLayout.Builder
            .obtain(s, 0, s.length(), paint, layoutWidthPx)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setIncludePad(true)
            .setMaxLines(maxLines == 0 ? Integer.MAX_VALUE : maxLines)
            .build();
        return measuredQ4(layoutWidthPx, layout.getHeight(), maxWidthQ4);
    }

    /** Width (capped at maxWidthQ4 when positive) and height px -> clamped q4 in one am_sdk_s_measured_q4 call. */
    private MeasuredSize measuredQ4(int wPx, int hPx, int maxWidthQ4) {
        long p = TextMeasureCache.scalarOp(7, wPx, hPx, maxWidthQ4, Float.floatToRawIntBits(density), 0);
        return new MeasuredSize((int) p, (int) (p >>> 32));
    }

    @Override
    public void clearAll() {
        checkUiThread();
        /* Cancel the nav overlay and pending focus before retiring nodes or detaching views (detach callbacks). */
        modalPresenter.cancelNavTransitionOverlay();
        modalPresenter.onCandidateAborted();
        int cap = nodes.capacity();
        for (int i = 0; i < cap; i++) {
            if (!nodes.isSlotOccupied(i)) continue;
            retireNode(nodes.valueAt(i));
        }
        dirtyImageCount = 0;
        applyBatchDepth = 0;
        dirtyBackgroundNodes.clear();
        pendingAssetNodes.clear();
        tintedChromeNodes.clear();
        mainLayer.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_AUTO);
        mainLayer.removeAllViews();
        modalPresenter.clearModalStack();
        nodes.clear();
        viewToNode.clear();
        committedImageRefCounts.clear();
        trimViewPools(true);
        activeRootId = 0L;
    }

    public long getActiveRootId() { return activeRootId; }
    public int getCurrentModalDepth() { return modalPresenter.getCurrentModalDepth(); }
}
