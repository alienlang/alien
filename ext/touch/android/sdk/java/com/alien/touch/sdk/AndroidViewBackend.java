package com.alien.touch.sdk;

import android.animation.Animator;
import android.animation.AnimatorListenerAdapter;
import android.animation.StateListAnimator;
import android.animation.ValueAnimator;
import android.app.Activity;
import android.app.Dialog;
import android.content.Context;
import android.content.DialogInterface;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Outline;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.view.Window;
import android.view.WindowInsetsController;
import android.text.Editable;
import android.text.Layout;
import android.text.StaticLayout;
import android.text.TextPaint;
import android.text.TextWatcher;
import android.util.DisplayMetrics;
import android.util.TypedValue;
import android.graphics.BitmapFactory;
import android.util.LruCache;
import java.io.IOException;
import java.io.InputStream;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
import android.view.accessibility.AccessibilityEvent;
import android.view.accessibility.AccessibilityNodeInfo;
import android.view.inputmethod.EditorInfo;
import android.widget.Button;
import android.widget.CompoundButton;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.Switch;
import android.widget.TextView;

import com.alien.touch.AlienAccessibility;
import com.alien.touch.AlienGestureClassifier;
import com.alien.touch.AlienImageLruCache;
import com.alien.touch.AlienImageUriValidator;
import com.alien.touch.AlienNativeRegistries;
import com.alien.touch.AlienNavTransition;
import com.alien.touch.AlienViewBackend;
import com.alien.touch.AmProtocol;

import java.util.HashMap;
import java.util.Set;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Full Android android.view backend for AlienTouch supporting exact q4
 * AlienLayoutViewGroup layout, virtualized rebased LAZY_LIST, SCROLL_VIEW,
 * TEXT_FIELD (with text_rev IME echo suppression & composing-safe updates),
 * TOGGLE (Switch), BUTTON, TEXT (with StaticLayout/TextPaint measurement),
 * IMAGE, PROGRESS (ProgressBar), SPACER, and synchronous PRESENT_STACK modal
 * overlays with back-button dismissal.
 *
 * Uses a single O(1) unboxed LongObjMap<NodeRecord> table to eliminate per-node
 * Long boxing and multi-map teardown leaks. Must be called exclusively on the
 * Android UI thread.
 */
public final class AndroidViewBackend implements AlienViewBackend {

    /** ScrollView wrapper hosting a bounded rebased AlienLayoutViewGroup surface. */
    private final class AlienScrollView extends ScrollView {
        final long nodeId;
        final boolean isLazyList;
        final AlienLayoutViewGroup surface;
        boolean suppressScrollCallback;
        long bindIncarnation;
        long scrollHandlerId;
        long scrollViewEpoch = 1L;
        long scrollGen;
        long lastJumpSeq;
        boolean hasJumpWatermark;
        boolean hasListWindow;
        boolean windowHadZeroHeight;
        long listId;
        long logicalBaseYQ4;
        long windowOriginYQ4;
        long contentHQ4;
        long committedLogicalScrollYQ4;
        long pendingLogicalScrollYQ4;
        boolean hasPendingScroll;
        int viewportHQ4;
        int viewportWPx;
        int lastSurfaceHPx;
        int lastScrollY;
        long lastScrollTimeNs;
        int pendingPhysicalScrollYPx;
        boolean hasPendingPhysicalScroll;

        AlienScrollView(Context ctx, long nodeId, boolean isLazyList, long bindIncarnation) {
            super(ctx);
            this.nodeId = nodeId;
            this.isLazyList = isLazyList;
            this.bindIncarnation = bindIncarnation;
            this.surface = new AlienLayoutViewGroup(ctx);
            this.surface.setClipChildren(true);
            this.surface.setClipToPadding(true);
            setClipChildren(true);
            setClipToPadding(true);
            setOutlineProvider(ViewOutlineProvider.BOUNDS);
            setClipToOutline(true);
            setFillViewport(false);
            setVerticalScrollBarEnabled(true);
            addView(surface, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        }

        @Override
        protected void dispatchDraw(Canvas canvas) {
            int save = canvas.save();
            try {
                int sx = getScrollX();
                int sy = getScrollY();
                int left = sx + getPaddingLeft();
                int top = sy + getPaddingTop();
                int right = Math.max(left, sx + getWidth() - getPaddingRight());
                int bottom = Math.max(top, sy + getHeight() - getPaddingBottom());
                canvas.clipRect(left, top, right, bottom);
                super.dispatchDraw(canvas);
            } finally {
                canvas.restoreToCount(save);
            }
        }

        /**
         * Deterministically abort any active OverScroller fling across Android API 29-35.
         * Calling smoothScrollBy(0, 0) twice guarantees the second call hits
         * duration <= ANIMATED_SCROLL_GAP and executes mScroller.abortAnimation().
         */
        private void abortActiveFlingLocked() {
            if (getChildCount() > 0) {
                smoothScrollBy(0, 0);
                smoothScrollBy(0, 0);
            }
        }

        private void applyPhysicalScrollLocked(int physYPx) {
            int clamped = Math.max(0, physYPx);
            int surfH = surface.getHeight();
            int vpH = getHeight();
            if (surfH > 0 && vpH > 0) {
                int maxPhysY = Math.max(0, surfH - vpH);
                if (clamped <= maxPhysY) {
                    hasPendingPhysicalScroll = false;
                    scrollTo(0, clamped);
                    lastScrollY = getScrollY();
                    return;
                }
            }
            /* Surface not yet laid out (or expanding on next layout pass): defer until onLayout. */
            pendingPhysicalScrollYPx = clamped;
            hasPendingPhysicalScroll = true;
            if (surfH > 0) {
                scrollTo(0, clamped);
                lastScrollY = getScrollY();
            }
        }

        /** Cancel active OverScroller fling and position scroll offset (caller holds suppress flag). */
        void cancelFlingAndScrollToPhysicalLocked(int physYPx) {
            abortActiveFlingLocked();
            applyPhysicalScrollLocked(physYPx);
        }

        void scrollToPhysicalSuppressed(int physYPx) {
            suppressScrollCallback = true;
            try {
                cancelFlingAndScrollToPhysicalLocked(physYPx);
            } finally {
                suppressScrollCallback = false;
            }
        }

        void syncPhysicalSuppressed(int physYPx) {
            suppressScrollCallback = true;
            try {
                applyPhysicalScrollLocked(physYPx);
            } finally {
                suppressScrollCallback = false;
            }
        }

        void cancelFlingForDestroy() {
            suppressScrollCallback = true;
            hasPendingPhysicalScroll = false;
            abortActiveFlingLocked();
        }

        @Override
        protected void onLayout(boolean changed, int l, int t, int r, int b) {
            /* Android may clamp scrollY while laying out a new window (e.g. rotation).
             * That clamp is not a user drag and must not replace core's logical offset. */
            boolean prevSuppress = suppressScrollCallback;
            suppressScrollCallback = true;
            try {
                super.onLayout(changed, l, t, r, b);
                if (hasPendingPhysicalScroll && surface.getHeight() > 0) {
                    int vpH = Math.max(0, b - t);
                    int maxPhysY = Math.max(0, surface.getHeight() - vpH);
                    int target = Math.min(pendingPhysicalScrollYPx, maxPhysY);
                    if (pendingPhysicalScrollYPx <= maxPhysY || surface.getHeight() >= lastSurfaceHPx) {
                        hasPendingPhysicalScroll = false;
                    }
                    super.scrollTo(0, target);
                }
                lastScrollY = getScrollY();
            } finally {
                suppressScrollCallback = prevSuppress;
            }
        }

        @Override
        protected void onScrollChanged(int l, int t, int oldl, int oldt) {
            super.onScrollChanged(l, t, oldl, oldt);
            if (suppressScrollCallback || scrollListener == null) {
                lastScrollY = t;
                return;
            }
            hasPendingPhysicalScroll = false;
            long nowNs = System.nanoTime();
            int velocityQ4 = 0;
            if (lastScrollTimeNs != 0L && nowNs > lastScrollTimeNs) {
                long dtMs = Math.max(1L, (nowNs - lastScrollTimeNs) / 1_000_000L);
                long dyQ4 = pxToQ4(t - lastScrollY);
                velocityQ4 = (int) AmProtocol.clampLong((dyQ4 * 1000L) / dtMs, -1_000_000L, 1_000_000L);
            }
            lastScrollY = t;
            lastScrollTimeNs = nowNs;

            long logicalYQ4 = logicalBaseYQ4 + pxToQ4(t);
            if (logicalYQ4 < 0L) logicalYQ4 = 0L;
            pendingLogicalScrollYQ4 = logicalYQ4;
            hasPendingScroll = true;
            int vpH = (viewportHQ4 > 0) ? viewportHQ4 : pxToQ4(getHeight());
            scrollListener.onScroll(
                nodeId, scrollHandlerId, logicalYQ4, vpH, velocityQ4,
                scrollViewEpoch, scrollGen, bindIncarnation);
        }
    }

    private static final class TextFieldState {
        long maxSeenRev;
        boolean hasPendingRev;
        long pendingRev;
        boolean hasPendingText;
        String pendingText;
        String committedText = "";
        boolean suppressCallback;
        boolean propEnabled = true;
        long changeHandlerId;
        long submitHandlerId;
        long viewEpoch = 1L;
        long submitViewEpoch = 1L;
    }

    private static final class ToggleState {
        boolean committedChecked;
        boolean suppressCallback;
        long handlerId;
        long viewEpoch = 1L;
    }

    private static final int DIRTY_ALPHA = 1;
    private static final int DIRTY_Z = 1 << 1;
    private static final int DIRTY_TRANSLATE_X = 1 << 2;
    private static final int DIRTY_TRANSLATE_Y = 1 << 3;
    private static final int DIRTY_ROTATION = 1 << 4;
    private static final int DIRTY_SCALE = 1 << 5;
    private static final int DIRTY_PIVOT = 1 << 6;
    private static final int DIRTY_BACKGROUND = 1 << 7;
    private static final int DIRTY_OUTLINE = 1 << 8;
    private static final int DIRTY_GROUP_CLIP = 1 << 9;
    private static final int DIRTY_ENABLED = 1 << 10;
    private static final int DIRTY_DESCRIPTION = 1 << 11;
    private static final int DIRTY_A11Y_DELEGATE = 1 << 12;
    private static final int DIRTY_A11Y_IMPORTANCE = 1 << 13;
    private static final int DIRTY_TAP = 1 << 14;
    private static final int DIRTY_TAG = 1 << 15;
    private static final int DIRTY_IMAGE_TINT = 1 << 16;
    private static final int DIRTY_IMAGE_DRAWABLE = 1 << 17;

    /** Unified per-node state. Add every new field's fresh-node default to reset(). */
    private static final class NodeRecord {
        View view;
        int kind;
        int dirtyFlags;
        AlienScrollView scrollView;
        TextFieldState textField;
        ToggleState toggle;
        GradientDrawable bgDrawable;
        boolean hasBgColor;
        int bgColor;
        boolean hasBorderColor;
        int borderColor;
        boolean hasBorderWidth;
        int borderWidthPx;
        boolean hasRadius;
        float radiusPx;
        long dismissHandlerId;
        long dismissViewEpoch;
        boolean hasSyntheticChild;
        int scaleQ8;
        int translateXQ4;
        int translateYQ4;
        int rotateQ4;
        int animDurationMs;
        int animCurve;
        ValueAnimator transformAnimator;
        Runnable alphaEndAction;
        int sheetDetent;
        boolean hasInitialFrame;
        float frameDensity;
        String nativeKind;
        String nativeConfig;
        View nativeHostedView;
        boolean nativeMounted;
        long mountGen;
        long bindGen;

        /* Wave 3 IMAGE, gesture, refresh, nav transition, and TalkBack state */
        String assetId;
        String imageUri;
        String imagePlaceholder;
        int imageFit;
        int imageAspectQ4;
        int frameWQ4;
        int frameHQ4;
        long imageRequestGen;
        AlienImageLruCache.Key committedImageKey;
        AlienImageLruCache.Key pendingImageKey;
        boolean imageDirty;
        boolean imagePinned;
        long longPressHandlerId;
        long longPressViewEpoch;
        Runnable pendingLongPressRunnable;
        View.OnTouchListener gestureListener;
        long swipeHandlerId;
        long swipeViewEpoch;
        long refreshHandlerId;
        long refreshViewEpoch;
        boolean refreshing;
        ProgressBar refreshSpinner;
        int navTransition;
        String a11yLabel;
        String a11yRole;
        int a11yTraits;
        boolean enabled;
        boolean hasBoundTap;
        boolean hasBoundToggle;
        String chromeRole;
        boolean isIcon;
        boolean hasFgColor;
        int fgColorArgb;
        boolean hasImageFit;
        float appliedClipRadius;
        int appliedBgColor;
        float appliedBgRadius;
        int appliedBorderW;
        int appliedBorderColor;

        NodeRecord(View view, int kind) {
            reset(view, kind);
        }

        void setDirty(int flag, boolean nonDefault) {
            dirtyFlags = nonDefault ? (dirtyFlags | flag) : (dirtyFlags & ~flag);
        }

        void reset(View nextView, int nextKind) {
            view = nextView;
            kind = nextKind;
            dirtyFlags = 0;
            scrollView = null;
            textField = null;
            toggle = null;
            bgDrawable = null;
            hasBgColor = false;
            bgColor = 0;
            hasBorderColor = false;
            borderColor = 0;
            hasBorderWidth = false;
            borderWidthPx = 0;
            hasRadius = false;
            radiusPx = 0f;
            dismissHandlerId = 0L;
            dismissViewEpoch = 1L;
            hasSyntheticChild = false;
            scaleQ8 = 256;
            translateXQ4 = 0;
            translateYQ4 = 0;
            rotateQ4 = 0;
            animDurationMs = 0;
            animCurve = 0;
            transformAnimator = null;
            alphaEndAction = null;
            sheetDetent = 0;
            hasInitialFrame = false;
            frameDensity = 0f;
            nativeKind = null;
            nativeConfig = "";
            nativeHostedView = null;
            nativeMounted = false;
            mountGen = 0L;
            bindGen = 0L;
            assetId = "";
            imageUri = "";
            imagePlaceholder = "";
            imageFit = AmProtocol.IMAGE_FIT_CONTAIN;
            imageAspectQ4 = 0;
            frameWQ4 = 0;
            frameHQ4 = 0;
            imageRequestGen = 0L;
            committedImageKey = null;
            pendingImageKey = null;
            imageDirty = false;
            imagePinned = false;
            longPressHandlerId = 0L;
            longPressViewEpoch = 1L;
            pendingLongPressRunnable = null;
            gestureListener = null;
            swipeHandlerId = 0L;
            swipeViewEpoch = 1L;
            refreshHandlerId = 0L;
            refreshViewEpoch = 1L;
            refreshing = false;
            refreshSpinner = null;
            navTransition = AmProtocol.NAV_TRANSITION_NONE;
            a11yLabel = "";
            a11yRole = "";
            a11yTraits = 0;
            enabled = true;
            hasBoundTap = false;
            hasBoundToggle = false;
            chromeRole = null;
            isIcon = false;
            hasFgColor = false;
            fgColorArgb = 0;
            hasImageFit = false;
            appliedClipRadius = -1f;
            appliedBgColor = 0;
            appliedBgRadius = -1f;
            appliedBorderW = -1;
            appliedBorderColor = 0;
        }
    }

    private static final class RoundRectOutlineProvider extends ViewOutlineProvider {
        float radius;
        RoundRectOutlineProvider(float radius) { this.radius = radius; }
        @Override
        public void getOutline(View view, Outline outline) {
            outline.setRoundRect(0, 0, view.getWidth(), view.getHeight(), radius);
        }
    }

    private boolean isDarkSurface = false;
    private boolean hasThemeInit = false;
    private boolean chromeDirty = false;
    private int dirtyImageCount = 0;

    private final AlienNativeRegistries.ViewRegistry<View> nativeViewRegistry =
        new AlienNativeRegistries.ViewRegistry<View>();
    private final AlienNativeRegistries.EffectRegistry nativeEffectRegistry =
        new AlienNativeRegistries.EffectRegistry();
    private final java.util.List<Dialog> activeSheetDialogs = new java.util.ArrayList<Dialog>();
    private long nextMountGen = 1L;
    private NativeEventListener nativeEventListener;

    public interface NativeEventListener {
        void onNativeEvent(long nodeId, long handlerId, int eventCode, int arg1U, int arg2,
                           String payload, long viewEpoch);
    }

    public AlienNativeRegistries.ViewRegistry<View> getNativeViewRegistry() {
        return nativeViewRegistry;
    }

    public AlienNativeRegistries.EffectRegistry getNativeEffectRegistry() {
        return nativeEffectRegistry;
    }

    public void setNativeEventListener(NativeEventListener listener) {
        this.nativeEventListener = listener;
    }

    private static final PresentationEntry[] EMPTY_PRESENTATIONS = new PresentationEntry[0];
    private static final int MAX_VIEW_POOL = 64;
    private static final int DEFAULT_FONT_SIZE_Q4 = 14 * 16;
    private static final AtomicLong NEXT_BACKEND_INSTANCE_GEN = new AtomicLong(1L);

    private final long instanceGen;
    private final Context context;
    private final FrameLayout rootContainer;
    private final FrameLayout mainLayer;
    private final FrameLayout modalLayer;
    private final FrameLayout transitionOverlayLayer;
    private final LruCache<String, Bitmap> assetBitmapCache = new LruCache<String, Bitmap>(64);
    private final Thread uiThread;
    private final Handler uiHandler;
    private final AndroidWave3ImageLoader imageLoader;
    private int profile = AmProtocol.PROFILE_LEGACY_V1;
    private long liveCodeEpoch = 1L;
    private long liveViewEpoch = 0L;
    private AlienNavTransition.TransitionPlan pendingTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
    private Bitmap pendingTransitionBitmap;
    private ValueAnimator activeTransitionAnimator;
    private long pendingFocusRootId = 0L;
    private final TextPaint measurePaint = new TextPaint(TextPaint.ANTI_ALIAS_FLAG);
    private final Paint.FontMetricsInt cachedFm = new Paint.FontMetricsInt();
    private int cachedFmFontSizeQ4 = -1;
    private boolean cachedFmBold = false;
    private float cachedFmScaledDensity = -1f;
    private int cachedSingleLineHeightPx = 0;

    private final NodeRecord[] recordPool = new NodeRecord[128];
    private int recordPoolCount;
    private final PooledTextView[] textViewPool = new PooledTextView[MAX_VIEW_POOL];
    private int textViewPoolCount = 0;
    private final AlienLayoutViewGroup[] boxPool = new AlienLayoutViewGroup[MAX_VIEW_POOL];
    private int boxPoolCount = 0;
    private final ImageView[] imagePool = new ImageView[MAX_VIEW_POOL];
    private int imagePoolCount = 0;
    private final PooledButton[] buttonPool = new PooledButton[32];
    private int buttonPoolCount = 0;
    private final View[] spacerPool = new View[32];
    private int spacerPoolCount = 0;
    private final TextMeasureCache measureTextCache = new TextMeasureCache();
    private static final int MAX_DRAWABLE_ID_CACHE = 256;
    private final HashMap<String, Integer> drawableIdCache = new HashMap<String, Integer>(32);

    private float density;
    private float fontScale;
    private float scaledDensity;
    private long nextScrollBindIncarnation = 0L;

    private TapListener tapListener;
    private ScrollListener scrollListener;
    private TextChangeListener textChangeListener;
    private TextSubmitListener textSubmitListener;
    private ToggleListener toggleListener;
    private DismissModalListener dismissModalListener;
    private LongPressListener longPressListener;
    private SwipeListener swipeListener;
    private RefreshListener refreshListener;

    private final AmProtocol.LongObjMap<NodeRecord> nodes = new AmProtocol.LongObjMap<NodeRecord>(32);
    private PresentationEntry[] activePresentations = EMPTY_PRESENTATIONS;
    private long activeRootId = 0L;
    private int currentModalDepth = 0;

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
        this.rootContainer = rootContainer;
        this.imageLoader = new AndroidWave3ImageLoader(context, this.instanceGen);
        DisplayMetrics dm = context.getResources().getDisplayMetrics();
        Configuration cfg = context.getResources().getConfiguration();
        this.density = (dm.density > 0f) ? dm.density : 1.0f;
        this.fontScale = (cfg != null && cfg.fontScale > 0f) ? cfg.fontScale : 1.0f;
        this.scaledDensity = this.density * this.fontScale;

        this.mainLayer = new FrameLayout(context);
        this.modalLayer = new FrameLayout(context);
        this.modalLayer.setVisibility(View.GONE);
        this.transitionOverlayLayer = new FrameLayout(context);
        this.transitionOverlayLayer.setVisibility(View.GONE);
        this.transitionOverlayLayer.setClickable(false);
        this.transitionOverlayLayer.setFocusable(false);
        this.transitionOverlayLayer.setImportantForAccessibility(
            View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);

        rootContainer.removeAllViews();
        rootContainer.addView(mainLayer, new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        rootContainer.addView(modalLayer, new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        rootContainer.addView(transitionOverlayLayer, new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
    }

    /** Refresh density and Configuration.fontScale / scaledDensity; returns true if changed. */
    public boolean refreshConfiguration(Configuration newConfig) {
        checkUiThread();
        DisplayMetrics dm = context.getResources().getDisplayMetrics();
        Configuration cfg = (newConfig != null) ? newConfig : context.getResources().getConfiguration();
        float newDensity;
        if (newConfig != null && newConfig.densityDpi != Configuration.DENSITY_DPI_UNDEFINED
                && newConfig.densityDpi > 0) {
            newDensity = newConfig.densityDpi / (float) DisplayMetrics.DENSITY_DEFAULT;
        } else {
            newDensity = (dm.density > 0f) ? dm.density : this.density;
        }
        float newFontScale = (cfg != null && cfg.fontScale > 0f) ? cfg.fontScale : 1.0f;
        boolean changed = (Float.compare(newDensity, this.density) != 0)
            || (Float.compare(newFontScale, this.fontScale) != 0);
        this.density = newDensity;
        this.fontScale = newFontScale;
        this.scaledDensity = newDensity * newFontScale;
        if (changed) {
            measureTextCache.clear();
        }
        drawableIdCache.clear();
        return changed;
    }

    /** Resolve a drawable resource ID with an O(1) cache (misses cached as 0). */
    private int resolveDrawableId(String resName) {
        if (resName == null || resName.isEmpty()) {
            return 0;
        }
        Integer cached = drawableIdCache.get(resName);
        if (cached != null) {
            return cached.intValue();
        }
        int resId = context.getResources().getIdentifier(
            resName, "drawable", context.getPackageName());
        if (drawableIdCache.size() >= MAX_DRAWABLE_ID_CACHE) {
            drawableIdCache.clear();
        }
        drawableIdCache.put(resName, Integer.valueOf(resId));
        return resId;
    }

    /** Resolve an "icon:<name>" asset ID without per-bind String normalization on cache hits. */
    private int resolveIconDrawableId(String iconAssetId) {
        Integer cached = drawableIdCache.get(iconAssetId);
        if (cached != null) {
            return cached.intValue();
        }
        String resName = "ic_" + iconAssetId.substring(5).replace('.', '_');
        int resId = resolveDrawableId(resName);
        if (drawableIdCache.size() >= MAX_DRAWABLE_ID_CACHE) {
            drawableIdCache.clear();
        }
        drawableIdCache.put(iconAssetId, Integer.valueOf(resId));
        return resId;
    }

    public float getFontScale() {
        checkUiThread();
        return fontScale;
    }

    public float getScaledDensity() {
        checkUiThread();
        return scaledDensity;
    }

    public float fontQ4ToPx(int fontSizeQ4) {
        return fontQ4ToPx(fontSizeQ4, scaledDensity);
    }

    private static float fontQ4ToPx(int fontSizeQ4, float scaledDensity) {
        return (fontSizeQ4 / 16.0f) * scaledDensity;
    }

    @Override
    public void setTapListener(TapListener listener) {
        checkUiThread();
        this.tapListener = listener;
    }

    @Override
    public void setScrollListener(ScrollListener listener) {
        checkUiThread();
        this.scrollListener = listener;
    }

    @Override
    public void setTextChangeListener(TextChangeListener listener) {
        checkUiThread();
        this.textChangeListener = listener;
    }

    @Override
    public void setTextSubmitListener(TextSubmitListener listener) {
        checkUiThread();
        this.textSubmitListener = listener;
    }

    @Override
    public void setToggleListener(ToggleListener listener) {
        checkUiThread();
        this.toggleListener = listener;
    }

    @Override
    public void setDismissModalListener(DismissModalListener listener) {
        checkUiThread();
        this.dismissModalListener = listener;
    }

    @Override
    public void setLongPressListener(LongPressListener listener) {
        checkUiThread();
        this.longPressListener = listener;
    }

    @Override
    public void setSwipeListener(SwipeListener listener) {
        checkUiThread();
        this.swipeListener = listener;
    }

    @Override
    public void setRefreshListener(RefreshListener listener) {
        checkUiThread();
        this.refreshListener = listener;
    }

    @Override
    public void setProfile(int profile) {
        checkUiThread();
        this.profile = profile;
    }

    /** Configure immutable HTTPS host/exact-path allowlist for Wave 3 IMAGE views. */
    public void setImageHttpsAllowlist(Set<String> hosts, Set<String> exactPaths) {
        checkUiThread();
        imageLoader.setHttpsAllowlist(hosts, exactPaths);
    }

    /** Cancel and free any active post-commit navigation transition overlay (resize/background/teardown). */
    public void cancelNavTransitionOverlay() {
        checkUiThread();
        if (activeTransitionAnimator != null) {
            ValueAnimator a = activeTransitionAnimator;
            activeTransitionAnimator = null;
            a.cancel();
        }
        if (pendingTransitionBitmap != null) {
            if (!pendingTransitionBitmap.isRecycled()) {
                pendingTransitionBitmap.recycle();
            }
            pendingTransitionBitmap = null;
        }
        pendingTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
        transitionOverlayLayer.removeAllViews();
        transitionOverlayLayer.setVisibility(View.GONE);
    }

    /** Shut down background image workers and release all resources on Activity destroy. */
    public void destroy() {
        checkUiThread();
        cancelNavTransitionOverlay();
        imageLoader.tearDown();
    }

    public int q4ToPx(int q4) {
        return Math.round((q4 / 16.0f) * density);
    }

    public int q4ToPxLong(long q4) {
        long clamped = AmProtocol.clampLong(q4, -536870912L, 536870911L);
        return q4ToPx((int) clamped);
    }

    public int pxToQ4(int px) {
        return Math.round((px / density) * 16.0f);
    }

    public int scaleQ4() {
        return Math.max(AmProtocol.AM_SCALE_Q4_MIN,
            Math.min(AmProtocol.AM_SCALE_Q4_MAX, Math.round(density * 16.0f)));
    }

    /** Read-only inspection. The Android ID and View instance may be reused after unmount. */
    public View getMountedView(long nodeId) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        return (rec != null) ? rec.view : null;
    }

    public int getMountedViewCount() {
        checkUiThread();
        return nodes.size();
    }

    /**
     * Handle Android hardware/gesture Back press: if a PRESENT_STACK overlay is
     * mounted, dispatches EV_DISMISS_MODAL for the topmost entry and returns true;
     * otherwise returns false so the Activity can perform default back handling.
     */
    public boolean handleBackPressed() {
        checkUiThread();
        if (activePresentations.length == 0) {
            return false;
        }
        int topIdx = activePresentations.length - 1;
        PresentationEntry top = activePresentations[topIdx];
        if (dismissModalListener != null) {
            NodeRecord rec = nodes.get(top.rootNodeId);
            long handlerId = (rec != null) ? rec.dismissHandlerId : 0L;
            long epoch = (rec != null) ? rec.dismissViewEpoch : 1L;
            dismissModalListener.onDismissModal(top.rootNodeId, handlerId, topIdx, epoch);
        }
        return true;
    }

    /** Return the primary interactive/scrollable View for accessibility, test-id, and tap binding. */
    private static View semanticView(NodeRecord rec) {
        return (rec.scrollView != null) ? rec.scrollView : rec.view;
    }

    private static final class DirtyImageCommit {
        final long nodeId;
        final NodeRecord rec;
        final AlienImageLruCache.Key oldKey;
        final AlienImageLruCache.Key newKey;
        final boolean wasPinned;
        boolean hitCache;

        DirtyImageCommit(long nodeId, NodeRecord rec, AlienImageLruCache.Key oldKey,
                         AlienImageLruCache.Key newKey, boolean wasPinned) {
            this.nodeId = nodeId;
            this.rec = rec;
            this.oldKey = oldKey;
            this.newKey = newKey;
            this.wasPinned = wasPinned;
        }
    }

    private static int rgbaToArgb(int rgba) {
        return ((rgba & 0xFF) << 24) | ((rgba >>> 8) & 0x00FFFFFF);
    }

    private static boolean argbIsDark(int argb) {
        double r = Color.red(argb) / 255.0;
        double g = Color.green(argb) / 255.0;
        double b = Color.blue(argb) / 255.0;
        return (0.299 * r + 0.587 * g + 0.114 * b) < 0.28;
    }

    private static boolean chromeOwnsBackground(String role) {
        return "chrome:nav".equals(role)
            || "chrome:tabbar".equals(role)
            || "chrome:tab_active".equals(role)
            || "chrome:glass_pill".equals(role)
            || "chrome:chip".equals(role)
            || "chrome:chip_active".equals(role)
            || "chrome:action_btn".equals(role)
            || "chrome:fab".equals(role);
    }

    private void syncSystemBarsForTheme(boolean dark) {
        boolean changed = (!hasThemeInit || isDarkSurface != dark);
        hasThemeInit = true;
        isDarkSurface = dark;
        if (!changed) {
            return;
        }
        int navColor = dark ? 0xFF1D1B20 : 0xFFF3EDF7;
        rootContainer.setBackgroundColor(navColor);
        if (context instanceof Activity && Build.VERSION.SDK_INT >= 30) {
            Window win = ((Activity) context).getWindow();
            if (win != null && win.getDecorView() != null) {
                WindowInsetsController ctrl = win.getDecorView().getWindowInsetsController();
                if (ctrl != null) {
                    int mask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
                        | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
                    ctrl.setSystemBarsAppearance(dark ? 0 : mask, mask);
                }
            }
        }
        chromeDirty = true;
        int cap = nodes.capacity();
        for (int i = 0; i < cap; i++) {
            if (!nodes.isSlotOccupied(i)) continue;
            NodeRecord r = nodes.valueAt(i);
            if (r != null && r.chromeRole != null && !"chrome:root".equals(r.chromeRole)) {
                applyChromeRole(r, r.chromeRole);
            }
        }
    }


    private static void tintM3Children(View v, int color) {
        if (v instanceof ViewGroup) {
            ViewGroup vg = (ViewGroup) v;
            for (int i = 0; i < vg.getChildCount(); i++) {
                View c = vg.getChildAt(i);
                if (c instanceof PooledTextView) {
                    ((PooledTextView) c).applyColor(color);
                } else if (c instanceof TextView) {
                    ((TextView) c).setTextColor(color);
                } else if (c instanceof ImageView) {
                    ((ImageView) c).setColorFilter(color);
                }
                tintM3Children(c, color);
            }
        }
    }

    private void applyChromeRole(NodeRecord rec, String role) {
        rec.chromeRole = role;
        chromeDirty = true;
        View v = rec.view;
        if ("chrome:root".equals(role)) {
            if (rec.hasBgColor) {
                boolean dark = argbIsDark(rec.bgColor);
                syncSystemBarsForTheme(dark);
                /* Native Material 3 Surface canvas (#FEF7FF light / #141218 dark). */
                rec.bgColor = dark ? 0xFF141218 : 0xFFFEF7FF;
                applyBackground(rec);
            }
        } else if ("chrome:nav".equals(role)) {
            /* Material 3 TopAppBar tonal surface */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF141218 : 0xFFFEF7FF;
            applyBackground(rec);
            setChromeElevation(rec, 0f);
        } else if ("chrome:tabbar".equals(role)) {
            /* Material 3 NavigationBar SurfaceContainer */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF211F26 : 0xFFF3EDF7;
            applyBackground(rec);
            setChromeElevation(rec, 3f * density);
        } else if ("chrome:tab_active".equals(role)) {
            /* Material 3 Active Indicator Stadium Pill (64x32dp lavender container) */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF4A4458 : 0xFFE8DEF8;
            rec.hasRadius = true;
            rec.radiusPx = 16f * density;
            applyBackground(rec);
            tintM3Children(v, isDarkSurface ? 0xFFE8DEF8 : 0xFF1D192B);
        } else if ("chrome:chip".equals(role)) {
            /* Material 3 Outlined FilterChip (8dp M3 corners, 1dp outline) */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF141218 : 0xFFFEF7FF;
            rec.hasRadius = true;
            rec.radiusPx = 8f * density;
            rec.hasBorderWidth = true;
            rec.borderWidthPx = Math.max(1, (int) Math.round(1.0 * density));
            rec.hasBorderColor = true;
            rec.borderColor = isDarkSurface ? 0xFF938F99 : 0xFF79747E;
            applyBackground(rec);
        } else if ("chrome:chip_active".equals(role)) {
            /* Material 3 Selected FilterChip (Secondary Container tonal fill, 8dp corners) */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF4A4458 : 0xFFE8DEF8;
            rec.hasRadius = true;
            rec.radiusPx = 8f * density;
            rec.hasBorderWidth = false;
            rec.borderWidthPx = 0;
            applyBackground(rec);
            tintM3Children(v, isDarkSurface ? 0xFFE8DEF8 : 0xFF1D192B);
        } else if ("chrome:action_btn".equals(role)) {
            /* Material 3 Tonal IconButton */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF332D41 : 0xFFE8DEF8;
            applyBackground(rec);
        } else if ("chrome:fab".equals(role)) {
            /* Material 3 Primary Container Floating Action Button (16dp squircle) */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF4F378B : 0xFFEADDFF;
            rec.hasRadius = true;
            rec.radiusPx = 16f * density;
            applyBackground(rec);
            setChromeElevation(rec, 6f * density);
        } else if ("chrome:card".equals(role)) {
            /* Material 3 Elevated / Outlined Card (SurfaceContainerLow + 16dp corners) */
            rec.hasBgColor = true;
            rec.bgColor = isDarkSurface ? 0xFF211F26 : 0xFFF7F2FA;
            rec.hasRadius = true;
            rec.radiusPx = 16f * density;
            rec.hasBorderWidth = true;
            rec.borderWidthPx = Math.max(1, (int) Math.round(0.75 * density));
            rec.hasBorderColor = true;
            rec.borderColor = isDarkSurface ? 0xFF49454F : 0xFFCAC4D0;
            applyBackground(rec);
            setChromeElevation(rec, 1.5f * density);
            applyRoundedClip(rec);
        } else if ("chrome:glass_pill".equals(role)) {
            rec.hasBgColor = true;
            rec.bgColor = 0xD91D1B20;
            rec.hasBorderWidth = true;
            rec.borderWidthPx = Math.max(1, (int) Math.round(0.75 * density));
            rec.hasBorderColor = true;
            rec.borderColor = 0x40FFFFFF;
            applyBackground(rec);
            setChromeElevation(rec, 4f * density);
        } else if ("chrome:heart_burst".equals(role)) {
            setChromeElevation(rec, 8f * density);
        }
    }

    private static void setChromeElevation(NodeRecord rec, float elevation) {
        rec.view.setElevation(elevation);
        updateZDirty(rec);
    }

    private static void updateZDirty(NodeRecord rec) {
        View v = rec.view;
        PooledButton button = v instanceof PooledButton ? (PooledButton) v : null;
        rec.setDirty(DIRTY_Z, v.getElevation() != (button != null ? button.defaultElevation : 0f)
            || v.getTranslationZ() != (button != null ? button.defaultTranslationZ : 0f));
    }

    private static void applyRoundedClip(NodeRecord rec) {
        final float rad = (rec.hasRadius && rec.radiusPx > 0f) ? rec.radiusPx : 0f;
        if (rad == rec.appliedClipRadius) {
            return;
        }
        if (rad > 0f && (rec.view instanceof ImageView
                || "chrome:glass_pill".equals(rec.chromeRole)
                || "chrome:card".equals(rec.chromeRole))) {
            ViewOutlineProvider existing = rec.view.getOutlineProvider();
            if (existing instanceof RoundRectOutlineProvider) {
                ((RoundRectOutlineProvider) existing).radius = rad;
                rec.view.invalidateOutline();
            } else {
                rec.view.setOutlineProvider(new RoundRectOutlineProvider(rad));
            }
            rec.view.setClipToOutline(true);
            rec.dirtyFlags |= DIRTY_OUTLINE;
            rec.appliedClipRadius = rad;
        }
    }

    private static void applyBackground(NodeRecord rec) {
        if (!rec.hasBgColor && !rec.hasRadius && !rec.hasBorderWidth) {
            if (rec.bgDrawable != null) {
                rec.bgDrawable = null;
                rec.appliedBgRadius = -1f;
                rec.appliedBorderW = -1;
                rec.view.setBackground(null);
                rec.setDirty(DIRTY_BACKGROUND, rec.view instanceof PooledButton
                    && ((PooledButton) rec.view).defaultBackground != null);
            }
            return;
        }
        final int bg = rec.hasBgColor ? rec.bgColor : Color.TRANSPARENT;
        final float rad = (rec.hasRadius && rec.radiusPx > 0f) ? rec.radiusPx : 0f;
        final int bw = (rec.hasBorderWidth && rec.borderWidthPx > 0) ? rec.borderWidthPx : 0;
        final int bc = (bw > 0) ? (rec.hasBorderColor ? rec.borderColor : Color.BLACK) : Color.TRANSPARENT;
        GradientDrawable d = rec.bgDrawable;
        boolean newlyCreated = (d == null);
        if (!newlyCreated
                && bg == rec.appliedBgColor
                && rad == rec.appliedBgRadius
                && bw == rec.appliedBorderW
                && bc == rec.appliedBorderColor) {
            applyRoundedClip(rec);
            return;
        }
        if (newlyCreated) {
            d = new GradientDrawable();
            rec.bgDrawable = d;
        }
        d.setColor(bg);
        d.setCornerRadius(rad);
        d.setStroke(bw, bc);
        rec.appliedBgColor = bg;
        rec.appliedBgRadius = rad;
        rec.appliedBorderW = bw;
        rec.appliedBorderColor = bc;
        if (newlyCreated) {
            rec.view.setBackground(d);
            rec.dirtyFlags |= DIRTY_BACKGROUND;
        } else {
            rec.view.invalidate();
        }
        applyRoundedClip(rec);
    }

    private static void applyEditTextValueSuppressed(EditText et, TextFieldState st, String target) {
        String current = et.getText().toString();
        if (target.equals(current)) {
            return;
        }
        int prevLen = current.length();
        int selStart = et.getSelectionStart();
        int selEnd = et.getSelectionEnd();
        boolean wasAtEnd = (selStart < 0 || selEnd < 0 || (selStart == prevLen && selEnd == prevLen));

        st.suppressCallback = true;
        try {
            et.clearComposingText();
            et.setText(target);
            int newLen = target.length();
            if (wasAtEnd) {
                et.setSelection(newLen);
            } else {
                int ns = Math.max(0, Math.min(selStart, newLen));
                int ne = Math.max(ns, Math.min(selEnd, newLen));
                et.setSelection(ns, ne);
            }
        } finally {
            st.suppressCallback = false;
        }
    }

    /** Tracks the actual style, including chrome tint and the scale used to apply text size. */
    private static final class PooledTextView extends TextView {
        private final Typeface defaultTypeface;
        private final int defaultGravity;
        private final int defaultMaxLines;
        private final int defaultMaxHeight;
        private int fontSizeQ4;
        private float appliedScaledDensity;
        private int fgColorArgb = Color.BLACK;
        private int maxLines;
        private int gravity;
        // -1 means the theme face, when it differs from the protocol's normal/bold faces.
        private int fontStyle;
        private final int defaultFontStyle;

        PooledTextView(Context context) {
            super(context);
            setTextColor(Color.BLACK);
            setIncludeFontPadding(true);
            defaultTypeface = getTypeface();
            defaultFontStyle = defaultTypeface == null
                ? Typeface.NORMAL : (defaultTypeface == Typeface.DEFAULT_BOLD ? Typeface.BOLD : -1);
            fontStyle = defaultFontStyle;
            gravity = defaultGravity = getGravity();
            maxLines = defaultMaxLines = getMaxLines();
            defaultMaxHeight = getMaxHeight();
        }

        void applySize(int sizeQ4, float scaledDensity) {
            if (fontSizeQ4 == sizeQ4 && appliedScaledDensity == scaledDensity) return;
            setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(sizeQ4, scaledDensity));
            fontSizeQ4 = sizeQ4;
            appliedScaledDensity = scaledDensity;
        }

        void applyColor(int argb) {
            if (fgColorArgb == argb) return;
            setTextColor(argb);
            fgColorArgb = argb;
        }

        void applyWeight(int style) {
            if (fontStyle == style) return;
            setTypeface(null, style);
            fontStyle = style;
        }

        void applyMaxLines(int lines) {
            if (maxLines == lines) return;
            setMaxLines(lines);
            maxLines = lines;
        }

        void applyGravity(int nextGravity) {
            if (gravity == nextGravity) return;
            setGravity(nextGravity);
            gravity = nextGravity;
        }

        void resetText() {
            if (length() != 0) setText("");
            applyColor(Color.BLACK);
            if (fontStyle != defaultFontStyle) {
                // Clear TextView's synthetic style before restoring the original theme face.
                setTypeface(null, Typeface.NORMAL);
                if (defaultTypeface != null) setTypeface(defaultTypeface);
                fontStyle = defaultFontStyle;
            }
            if (maxLines != defaultMaxLines) {
                if (defaultMaxLines < 0) setMaxHeight(defaultMaxHeight);
                else setMaxLines(defaultMaxLines);
                maxLines = defaultMaxLines;
            }
            applyGravity(defaultGravity);
            // Size is restored on obtain, when the current configuration is known.
        }
    }

    /** Buttons keep their original theme defaults instead of becoming unstyled after one use. */
    private static final class PooledButton extends Button {
        final Drawable defaultBackground;
        final ColorStateList defaultColors;
        final Typeface defaultTypeface;
        final int defaultMaxLines;
        final int defaultMaxHeight;
        final boolean defaultClickable;
        final float defaultElevation;
        final float defaultTranslationZ;
        private boolean fontStyleDirty;

        PooledButton(Context context) {
            super(context);
            setAllCaps(false);
            setPadding(0, 0, 0, 0);
            setMinWidth(0);
            setMinHeight(0);
            setMinimumWidth(0);
            setMinimumHeight(0);
            setGravity(Gravity.CENTER);
            setIncludeFontPadding(true);
            defaultBackground = getBackground();
            defaultColors = getTextColors();
            defaultTypeface = getTypeface();
            defaultMaxLines = getMaxLines();
            defaultMaxHeight = getMaxHeight();
            defaultClickable = isClickable();
            defaultElevation = getElevation();
            defaultTranslationZ = getTranslationZ();
        }

        void applyWeight(int style) {
            setTypeface(null, style);
            fontStyleDirty = true;
        }

        void resetText() {
            if (length() != 0) setText("");
            if (getTextColors() != defaultColors) setTextColor(defaultColors);
            if (fontStyleDirty || getTypeface() != defaultTypeface) {
                // Clear TextView's synthetic bold/italic paint flags before restoring theme face.
                setTypeface(null, Typeface.NORMAL);
                if (defaultTypeface != null) setTypeface(defaultTypeface);
                fontStyleDirty = false;
            }
            if (getMaxLines() != defaultMaxLines) {
                if (defaultMaxLines < 0) setMaxHeight(defaultMaxHeight);
                else setMaxLines(defaultMaxLines);
            }
            if (getGravity() != Gravity.CENTER) setGravity(Gravity.CENTER);
        }
    }

    /** Reset only backend-owned mutations; the view is already detached and its callbacks retired. */
    private static void resetPooledView(NodeRecord rec) {
        View v = rec.view;
        int flags = rec.dirtyFlags;
        PooledButton b = (v instanceof PooledButton) ? (PooledButton) v : null;
        if ((flags & DIRTY_TAP) != 0) v.setClickable(b != null && b.defaultClickable);
        if ((flags & DIRTY_BACKGROUND) != 0) {
            v.setBackground(b != null ? b.defaultBackground : null);
            if (b != null) b.setPadding(0, 0, 0, 0);
        }
        if ((flags & DIRTY_OUTLINE) != 0) {
            v.setOutlineProvider(ViewOutlineProvider.BACKGROUND);
            v.setClipToOutline(false);
        }
        if ((flags & DIRTY_GROUP_CLIP) != 0) {
            ((ViewGroup) v).setClipChildren(false);
            ((ViewGroup) v).setClipToPadding(false);
        }
        if (v.isPressed()) v.setPressed(false);
        if ((flags & DIRTY_ENABLED) != 0) v.setEnabled(true);
        if ((flags & DIRTY_ALPHA) != 0) v.setAlpha(1f);
        if (b != null) {
            resetButtonZ(b, flags);
        } else if ((flags & DIRTY_Z) != 0) {
            v.setElevation(0f);
            v.setTranslationZ(0f);
        }
        if ((flags & DIRTY_TRANSLATE_X) != 0) v.setTranslationX(0f);
        if ((flags & DIRTY_TRANSLATE_Y) != 0) v.setTranslationY(0f);
        if ((flags & DIRTY_ROTATION) != 0) v.setRotation(0f);
        if ((flags & DIRTY_SCALE) != 0) {
            v.setScaleX(1f);
            v.setScaleY(1f);
        }
        if ((flags & DIRTY_PIVOT) != 0) v.resetPivot();
        if ((flags & DIRTY_DESCRIPTION) != 0) v.setContentDescription(null);
        if ((flags & DIRTY_A11Y_IMPORTANCE) != 0) {
            v.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_AUTO);
        }
        if ((flags & DIRTY_TAG) != 0) v.setTag(null);
    }

    private static void resetButtonZ(PooledButton b, int flags) {
        StateListAnimator animator = b.getStateListAnimator();
        // The button theme can change Z on press, even without a protocol setter.
        if ((flags & DIRTY_Z) == 0 && (animator == null
                || (b.getElevation() == b.defaultElevation && b.getTranslationZ() == b.defaultTranslationZ))) {
            return;
        }
        if (animator != null) b.setStateListAnimator(null);
        b.setElevation(b.defaultElevation);
        b.setTranslationZ(b.defaultTranslationZ);
        // Forget the last matched state so the theme can reapply its Z on attach.
        if (animator != null) b.setStateListAnimator(animator);
    }

    private PooledTextView obtainTextView() {
        PooledTextView tv;
        if (textViewPoolCount > 0) {
            tv = textViewPool[--textViewPoolCount];
            textViewPool[textViewPoolCount] = null;
        } else {
            tv = new PooledTextView(context);
        }
        tv.applySize(DEFAULT_FONT_SIZE_Q4, scaledDensity);
        return tv;
    }

    private void recycleTextView(NodeRecord rec) {
        if (textViewPoolCount >= textViewPool.length) return;
        PooledTextView tv = (PooledTextView) rec.view;
        resetPooledView(rec);
        tv.resetText();
        textViewPool[textViewPoolCount++] = tv;
    }

    private AlienLayoutViewGroup obtainLayoutGroup() {
        if (boxPoolCount > 0) {
            AlienLayoutViewGroup vg = boxPool[--boxPoolCount];
            boxPool[boxPoolCount] = null;
            return vg;
        }
        return new AlienLayoutViewGroup(context);
    }

    private void recycleLayoutGroup(NodeRecord rec) {
        AlienLayoutViewGroup vg = (AlienLayoutViewGroup) rec.view;
        if (boxPoolCount >= boxPool.length || vg.getChildCount() != 0) return;
        resetPooledView(rec);
        vg.resetSurfaceBoundsForPool();
        boxPool[boxPoolCount++] = vg;
    }

    private ImageView obtainImageView() {
        if (imagePoolCount > 0) {
            ImageView iv = imagePool[--imagePoolCount];
            imagePool[imagePoolCount] = null;
            return iv;
        }
        ImageView iv = new ImageView(context);
        iv.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
        return iv;
    }

    private void recycleImageView(NodeRecord rec) {
        if (imagePoolCount >= imagePool.length) return;
        ImageView iv = (ImageView) rec.view;
        resetPooledView(rec);
        if ((rec.dirtyFlags & DIRTY_IMAGE_TINT) != 0) iv.setImageTintList(null);
        if (iv.getColorFilter() != null) iv.clearColorFilter(); // Also set by chrome tinting.
        if (iv.getScaleType() != ImageView.ScaleType.CENTER_INSIDE) {
            iv.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
        }
        imagePool[imagePoolCount++] = iv;
    }

    private PooledButton obtainButton() {
        PooledButton b;
        if (buttonPoolCount > 0) {
            b = buttonPool[--buttonPoolCount];
            buttonPool[buttonPoolCount] = null;
        } else {
            b = new PooledButton(context);
        }
        float sizePx = fontQ4ToPx(DEFAULT_FONT_SIZE_Q4);
        if (b.getTextSize() != sizePx) b.setTextSize(TypedValue.COMPLEX_UNIT_PX, sizePx);
        return b;
    }

    private void recycleButton(NodeRecord rec) {
        if (buttonPoolCount >= buttonPool.length) return;
        PooledButton b = (PooledButton) rec.view;
        resetPooledView(rec);
        b.resetText();
        buttonPool[buttonPoolCount++] = b;
    }

    private View obtainSpacerView() {
        if (spacerPoolCount > 0) {
            View sp = spacerPool[--spacerPoolCount];
            spacerPool[spacerPoolCount] = null;
            return sp;
        }
        return new View(context);
    }

    private void recycleSpacerView(NodeRecord rec) {
        if (spacerPoolCount >= spacerPool.length) return;
        resetPooledView(rec);
        spacerPool[spacerPoolCount++] = rec.view;
    }

    private NodeRecord obtainRecord(View view, int kind) {
        if (recordPoolCount == 0) return new NodeRecord(view, kind);
        NodeRecord rec = recordPool[--recordPoolCount];
        recordPool[recordPoolCount] = null;
        rec.view = view;
        rec.kind = kind;
        return rec;
    }

    private void recycleRecord(NodeRecord rec) {
        if (recordPoolCount < recordPool.length && rec.kind != AmProtocol.VIEW_NATIVE) {
            // User-provided native factories can reenter the backend; don't reuse their records.
            rec.reset(null, 0);
            recordPool[recordPoolCount++] = rec;
        }
    }

    private void clearViewPools() {
        for (int i = 0; i < textViewPoolCount; i++) {
            textViewPool[i] = null;
        }
        textViewPoolCount = 0;
        for (int i = 0; i < boxPoolCount; i++) {
            boxPool[i] = null;
        }
        boxPoolCount = 0;
        for (int i = 0; i < imagePoolCount; i++) {
            imagePool[i] = null;
        }
        imagePoolCount = 0;
        for (int i = 0; i < buttonPoolCount; i++) {
            buttonPool[i] = null;
        }
        buttonPoolCount = 0;
        for (int i = 0; i < spacerPoolCount; i++) {
            spacerPool[i] = null;
        }
        spacerPoolCount = 0;
        java.util.Arrays.fill(recordPool, 0, recordPoolCount, null);
        recordPoolCount = 0;
        measureTextCache.clear();
        drawableIdCache.clear();
    }

    @Override
    public void createView(final long id, int kind) {
        checkUiThread();
        View v;
        AlienScrollView svRef = null;
        TextFieldState tfRef = null;
        ToggleState tgRef = null;

        switch (kind) {
            case AmProtocol.VIEW_BUTTON: {
                v = obtainButton();
                break;
            }
            case AmProtocol.VIEW_TEXT: {
                v = obtainTextView();
                break;
            }
            case AmProtocol.VIEW_TEXT_FIELD: {
                final EditText et = new EditText(context);
                et.setSingleLine(true);
                et.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
                et.setImeOptions(EditorInfo.IME_ACTION_DONE);
                et.setFilters(new android.text.InputFilter[] {
                    new android.text.InputFilter() {
                        @Override
                        public CharSequence filter(CharSequence source, int start, int end,
                                                   android.text.Spanned dest, int dstart, int dend) {
                            return AmProtocol.utf8EditExceeds(dest, dstart, dend, source, start, end,
                                    AmProtocol.AM_STR_MAX_BYTES)
                                ? dest.subSequence(dstart, dend) : null;
                        }
                    }
                });
                final TextFieldState st = new TextFieldState();
                tfRef = st;
                et.addTextChangedListener(new TextWatcher() {
                    @Override
                    public void beforeTextChanged(CharSequence s, int start, int count, int after) {}

                    @Override
                    public void onTextChanged(CharSequence s, int start, int before, int count) {}

                    @Override
                    public void afterTextChanged(Editable s) {
                        if (st.suppressCallback || st.changeHandlerId == 0L || textChangeListener == null) {
                            return;
                        }
                        textChangeListener.onTextChange(id, st.changeHandlerId, s.toString(), st.viewEpoch);
                    }
                });
                et.setOnEditorActionListener(new TextView.OnEditorActionListener() {
                    @Override
                    public boolean onEditorAction(TextView tv, int actionId, KeyEvent event) {
                        boolean submit = actionId == EditorInfo.IME_ACTION_DONE
                            || actionId == EditorInfo.IME_ACTION_GO
                            || actionId == EditorInfo.IME_ACTION_SEND
                            || (event != null && event.getKeyCode() == KeyEvent.KEYCODE_ENTER
                                && event.getAction() == KeyEvent.ACTION_UP);
                        if (submit && textSubmitListener != null) {
                            long ep = (st.submitHandlerId != 0L) ? st.submitViewEpoch : st.viewEpoch;
                            textSubmitListener.onTextSubmit(
                                id, st.submitHandlerId, tv.getText().toString(), ep);
                            return true;
                        }
                        return false;
                    }
                });
                v = et;
                break;
            }
            case AmProtocol.VIEW_TOGGLE: {
                Switch sw = new Switch(context);
                final ToggleState ts = new ToggleState();
                tgRef = ts;
                sw.setOnCheckedChangeListener(new CompoundButton.OnCheckedChangeListener() {
                    @Override
                    public void onCheckedChanged(CompoundButton buttonView, boolean isChecked) {
                        if (ts.suppressCallback || ts.handlerId == 0L || toggleListener == null) {
                            return;
                        }
                        toggleListener.onToggle(id, ts.handlerId, isChecked, ts.viewEpoch);
                    }
                });
                v = sw;
                break;
            }
            case AmProtocol.VIEW_IMAGE: {
                v = obtainImageView();
                break;
            }
            case AmProtocol.VIEW_SCROLL_VIEW: {
                FrameLayout host = new FrameLayout(context);
                host.setClipChildren(true);
                host.setClipToPadding(true);
                host.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
                AlienScrollView sv = new AlienScrollView(context, id, false, ++nextScrollBindIncarnation);
                host.addView(sv, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
                svRef = sv;
                v = host;
                break;
            }
            case AmProtocol.VIEW_LAZY_LIST: {
                FrameLayout host = new FrameLayout(context);
                host.setClipChildren(true);
                host.setClipToPadding(true);
                host.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
                AlienScrollView lv = new AlienScrollView(context, id, true, ++nextScrollBindIncarnation);
                host.addView(lv, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
                svRef = lv;
                v = host;
                break;
            }
            case AmProtocol.VIEW_SPACER: {
                v = obtainSpacerView();
                break;
            }
            case AmProtocol.VIEW_NATIVE: {
                FrameLayout host = new FrameLayout(context);
                host.setClipChildren(true);
                v = host;
                break;
            }
            case AmProtocol.VIEW_BOX:
            case AmProtocol.VIEW_VSTACK:
            case AmProtocol.VIEW_HSTACK:
            case AmProtocol.VIEW_ZSTACK:
            default: {
                v = obtainLayoutGroup();
                break;
            }
        }
        if (nodes.get(id) != null) {
            destroyView(id);
        }
        if (v.getId() == View.NO_ID) v.setId(View.generateViewId());
        NodeRecord rec = obtainRecord(v, kind);
        rec.scrollView = svRef;
        rec.textField = tfRef;
        rec.toggle = tgRef;
        nodes.put(id, rec);
    }

    @Override
    public void destroyView(long id) {
        checkUiThread();
        NodeRecord rec = nodes.remove(id);
        if (rec == null) {
            return;
        }
        if (rec.kind == AmProtocol.VIEW_NATIVE) {
            destroyNativeHostedView(rec);
        }
        if (rec.kind == AmProtocol.VIEW_IMAGE) {
            cancelAndUnpinNodeImage(id, rec);
            clearNodeImage(rec);
        }
        retireNodeViewCallbacks(rec);
        if (rec.refreshSpinner != null) {
            if (rec.refreshSpinner.getParent() instanceof ViewGroup) {
                ((ViewGroup) rec.refreshSpinner.getParent()).removeView(rec.refreshSpinner);
            }
            rec.refreshSpinner = null;
        }
        if (rec.scrollView != null) retireScrollView(rec.scrollView);
        if (rec.textField != null) {
            rec.textField.suppressCallback = true;
            if (rec.view instanceof EditText) {
                ((EditText) rec.view).clearComposingText();
            }
        }
        if (rec.toggle != null) {
            rec.toggle.suppressCallback = true;
        }
        if (rec.view.hasFocus()) {
            rec.view.clearFocus();
        }
        if (rec.view.getParent() instanceof ViewGroup) {
            ((ViewGroup) rec.view.getParent()).removeView(rec.view);
        }
        if (rec.view.getParent() == null) {
            if (rec.kind == AmProtocol.VIEW_TEXT) {
                recycleTextView(rec);
            } else if (rec.kind == AmProtocol.VIEW_IMAGE) {
                recycleImageView(rec);
            } else if (rec.kind == AmProtocol.VIEW_BUTTON) {
                recycleButton(rec);
            } else if (rec.kind == AmProtocol.VIEW_SPACER) {
                recycleSpacerView(rec);
            } else if (!rec.hasSyntheticChild && rec.view instanceof AlienLayoutViewGroup) {
                recycleLayoutGroup(rec);
            }
        }
        recycleRecord(rec);
    }

    private void retireNodeViewCallbacks(NodeRecord rec) {
        cancelLongPress(rec);
        View target = semanticView(rec);
        if (rec.gestureListener != null) {
            rec.gestureListener = null;
            target.setOnTouchListener(null);
        }
        if (rec.hasBoundTap) target.setOnClickListener(null);
        if ((rec.dirtyFlags & DIRTY_A11Y_DELEGATE) != 0) target.setAccessibilityDelegate(null);
        cancelTransformAnimation(rec);
        cancelAlphaAnimation(rec);
    }

    private static void retireScrollView(AlienScrollView sv) {
        sv.setContentDescription(null);
        sv.setTag(null);
        if (sv.hasFocus()) sv.clearFocus();
        sv.cancelFlingForDestroy();
    }

    @Override
    public void setRoot(long id) {
        checkUiThread();
        activeRootId = id;
        mainLayer.removeAllViews();
        NodeRecord rec = nodes.get(id);
        if (rec != null) {
            if (rec.view.getParent() instanceof ViewGroup) {
                ((ViewGroup) rec.view.getParent()).removeView(rec.view);
            }
            mainLayer.addView(rec.view);
        }
    }

    private void detachModalLayer() {
        int count = modalLayer.getChildCount();
        for (int i = 0; i < count; i++) {
            View child = modalLayer.getChildAt(i);
            if (child instanceof ViewGroup) {
                ((ViewGroup) child).removeAllViews();
            }
        }
        for (Dialog dlg : activeSheetDialogs) {
            try { dlg.dismiss(); } catch (RuntimeException ignored) {}
        }
        activeSheetDialogs.clear();
        modalLayer.removeAllViews();
    }

    @Override
    public void presentStackWithTransition(PresentationEntry[] entries,
                                           AlienNavTransition.TransitionPlan transition) {
        checkUiThread();
        cancelNavTransitionOverlay();
        boolean animated = (transition != null && transition.isAnimated()
            && ValueAnimator.areAnimatorsEnabled());
        if (animated) {
            View outgoing = resolveOutgoingTransitionView(transition.outgoingRootId);
            if (outgoing != null) {
                int w = outgoing.getWidth();
                int h = outgoing.getHeight();
                if (AlienNavTransition.canAllocateOverlay(w, h)) {
                    try {
                        Bitmap snap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
                        Canvas c = new Canvas(snap);
                        outgoing.draw(c);
                        pendingTransitionBitmap = snap;
                        pendingTransitionPlan = transition;
                    } catch (RuntimeException | OutOfMemoryError ignored) {
                        pendingTransitionBitmap = null;
                        pendingTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
                    }
                }
            }
        }
        presentStackEntries(entries);
        updateCoveredLayerAccessibility(entries);
        if (entries != null && entries.length > 0) {
            pendingFocusRootId = entries[entries.length - 1].rootNodeId;
        } else {
            pendingFocusRootId = activeRootId;
        }
    }

    private View resolveOutgoingTransitionView(long outgoingRootId) {
        if (outgoingRootId == 0L) return null;
        NodeRecord rec = nodes.get(outgoingRootId);
        return (rec != null) ? rec.view : null;
    }

    private void updateCoveredLayerAccessibility(PresentationEntry[] entries) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1) return;
        boolean covered = (entries != null && entries.length > 0);
        mainLayer.setImportantForAccessibility(covered
            ? View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            : View.IMPORTANT_FOR_ACCESSIBILITY_AUTO);
        int modalChildren = modalLayer.getChildCount();
        for (int i = 0; i < modalChildren; i++) {
            View child = modalLayer.getChildAt(i);
            boolean top = (i == modalChildren - 1);
            child.setImportantForAccessibility(top
                ? View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
                : View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
        }
    }

    @Override
    public void onCandidateAborted() {
        checkUiThread();
        cancelNavTransitionOverlay();
        pendingFocusRootId = 0L;
        if (dirtyImageCount > 0) {
            int cap = nodes.capacity();
            for (int i = 0; i < cap; i++) {
                if (!nodes.isSlotOccupied(i)) continue;
                NodeRecord rec = nodes.valueAt(i);
                rec.pendingImageKey = null;
                rec.imageDirty = false;
            }
            dirtyImageCount = 0;
        }
    }

    @Override
    public void onCommitPublished(final long codeEpoch, final long viewEpoch, final long frameSeq) {
        checkUiThread();
        if (chromeDirty) {
            chromeDirty = false;
            final int tint = isDarkSurface ? 0xFFE8DEF8 : 0xFF1D192B;
            final int cap = nodes.capacity();
            for (int i = 0; i < cap; i++) {
                if (!nodes.isSlotOccupied(i)) continue;
                NodeRecord r = nodes.valueAt(i);
                if (r != null && ("chrome:chip_active".equals(r.chromeRole)
                        || "chrome:tab_active".equals(r.chromeRole)
                        || "chrome:action_btn".equals(r.chromeRole))) {
                    tintM3Children(r.view, tint);
                }
            }
        }
        this.liveCodeEpoch = codeEpoch;
        this.liveViewEpoch = viewEpoch;
        launchPendingNavTransitionOverlay();
        if (pendingFocusRootId != 0L) {
            NodeRecord target = nodes.get(pendingFocusRootId);
            pendingFocusRootId = 0L;
            if (target != null) {
                semanticView(target).sendAccessibilityEvent(AccessibilityEvent.TYPE_VIEW_FOCUSED);
            }
        }
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || dirtyImageCount <= 0) return;
        dirtyImageCount = 0;
        java.util.ArrayList<DirtyImageCommit> dirty = null;
        int cap = nodes.capacity();
        /* Phase 1: commit new keys and immediately pin cache hits before releasing old keys,
         * so sibling swaps in one commit never spuriously cancel or evict a shared key. */
        for (int i = 0; i < cap; i++) {
            if (!nodes.isSlotOccupied(i)) continue;
            final long nodeId = nodes.keyAt(i);
            final NodeRecord rec = nodes.valueAt(i);
            if (rec.kind != AmProtocol.VIEW_IMAGE || !rec.imageDirty) continue;
            rec.imageDirty = false;
            AlienImageLruCache.Key oldKey = rec.committedImageKey;
            AlienImageLruCache.Key newKey = rec.pendingImageKey;
            boolean wasPinned = rec.imagePinned;
            rec.pendingImageKey = null;
            rec.committedImageKey = newKey;
            rec.imagePinned = false;
            DirtyImageCommit entry = new DirtyImageCommit(nodeId, rec, oldKey, newKey, wasPinned);
            if (newKey != null) {
                rec.imageRequestGen = imageLoader.nextRequestGen();
                Bitmap cached = imageLoader.lookupPinned(newKey);
                if (cached != null && rec.view instanceof ImageView) {
                    rec.imagePinned = true;
                    setNodeImageBitmap(rec, cached);
                    entry.hitCache = true;
                }
            }
            if (dirty == null) {
                dirty = new java.util.ArrayList<DirtyImageCommit>(4);
            }
            dirty.add(entry);
        }
        if (dirty == null) return;
        /* Phase 2: release old keys now that all committedImageKeys are updated (draining waiting queue). */
        for (int i = 0; i < dirty.size(); i++) {
            DirtyImageCommit entry = dirty.get(i);
            if (entry.oldKey == null) continue;
            boolean cancel = !hasOtherCommittedImageRef(entry.nodeId, entry.oldKey);
            if (entry.wasPinned && cancel) {
                imageLoader.cancelAndUnpin(entry.oldKey);
            } else if (entry.wasPinned) {
                imageLoader.unpinOnly(entry.oldKey);
            } else if (cancel) {
                imageLoader.cancelInFlightOnly(entry.oldKey);
            }
        }
        /* Phase 3: apply placeholders and enqueue cache misses off-Looper. */
        for (int i = 0; i < dirty.size(); i++) {
            final DirtyImageCommit entry = dirty.get(i);
            if (entry.hitCache) continue;
            final NodeRecord rec = entry.rec;
            applyImagePlaceholderIfReady(rec);
            if (entry.newKey == null) continue;
            final long reqGen = rec.imageRequestGen;
            imageLoader.enqueuePostCommit(codeEpoch, viewEpoch, entry.nodeId, reqGen, entry.newKey,
                new AndroidWave3ImageLoader.PublishCallback() {
                    @Override
                    public void onBitmapReady(long ig, long ce, long ve, long nid, long rg,
                                              AlienImageLruCache.Key k, Bitmap bitmap) {
                        if (ig != instanceGen || ce != liveCodeEpoch || ve != liveViewEpoch) {
                            return;
                        }
                        NodeRecord cur = nodes.get(nid);
                        if (cur == null || cur.kind != AmProtocol.VIEW_IMAGE
                                || cur.imageRequestGen != rg
                                || cur.committedImageKey == null
                                || !cur.committedImageKey.equals(k)) {
                            return;
                        }
                        if (bitmap != null && !bitmap.isRecycled() && cur.view instanceof ImageView) {
                            cur.imagePinned = imageLoader.pinIfResident(k);
                            setNodeImageBitmap(cur, bitmap);
                        }
                    }
                });
        }
    }

    private void launchPendingNavTransitionOverlay() {
        final Bitmap snap = pendingTransitionBitmap;
        final AlienNavTransition.TransitionPlan plan = pendingTransitionPlan;
        pendingTransitionBitmap = null;
        pendingTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
        if (snap == null || snap.isRecycled() || plan == null || !plan.isAnimated()
                || !ValueAnimator.areAnimatorsEnabled()) {
            if (snap != null && !snap.isRecycled()) snap.recycle();
            return;
        }
        final ImageView overlay = new ImageView(context);
        overlay.setImageBitmap(snap);
        overlay.setScaleType(ImageView.ScaleType.FIT_XY);
        overlay.setClickable(false);
        overlay.setFocusable(false);
        overlay.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        transitionOverlayLayer.removeAllViews();
        transitionOverlayLayer.addView(overlay, new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        transitionOverlayLayer.setVisibility(View.VISIBLE);

        final float widthPx = (float) rootContainer.getWidth();
        final float shiftPx = (plan.style == AlienNavTransition.STYLE_SLIDE)
            ? ((plan.kind == AlienNavTransition.Kind.PUSH ? -0.18f : 0.28f) * widthPx)
            : 0f;
        final View enteringTarget = (modalLayer.getVisibility() == View.VISIBLE && modalLayer.getChildCount() > 0)
            ? modalLayer.getChildAt(modalLayer.getChildCount() - 1)
            : mainLayer;
        final float enterStartPx = (plan.style == AlienNavTransition.STYLE_SLIDE)
            ? ((plan.kind == AlienNavTransition.Kind.PUSH ? 0.28f : -0.12f) * widthPx)
            : 0f;
        if (enteringTarget != null) {
            if (enterStartPx != 0f) enteringTarget.setTranslationX(enterStartPx);
            if (plan.style == AlienNavTransition.STYLE_FADE || plan.kind == AlienNavTransition.Kind.PUSH) {
                enteringTarget.setAlpha(0.0f);
            }
        }
        ValueAnimator va = ValueAnimator.ofFloat(0f, 1f);
        va.setDuration(plan.kind == AlienNavTransition.Kind.PUSH ? 280L : 220L);
        va.addUpdateListener(new ValueAnimator.AnimatorUpdateListener() {
            @Override
            public void onAnimationUpdate(ValueAnimator anim) {
                float raw = ((Float) anim.getAnimatedValue()).floatValue();
                /* Smooth cubic decelerate matching Material 3 Emphasized feel. */
                float inv = 1.0f - raw;
                float u = 1.0f - inv * inv * inv;
                overlay.setAlpha(1.0f - u);
                if (shiftPx != 0f) {
                    overlay.setTranslationX(shiftPx * u);
                }
                if (enteringTarget != null) {
                    if (enterStartPx != 0f) enteringTarget.setTranslationX(enterStartPx * (1.0f - u));
                    if (plan.style == AlienNavTransition.STYLE_FADE || plan.kind == AlienNavTransition.Kind.PUSH) {
                        enteringTarget.setAlpha(u);
                    }
                }
            }
        });
        va.addListener(new AnimatorListenerAdapter() {
            @Override
            public void onAnimationEnd(Animator animation) {
                if (activeTransitionAnimator == animation) {
                    activeTransitionAnimator = null;
                }
                if (enteringTarget != null) {
                    enteringTarget.setTranslationX(0f);
                    enteringTarget.setAlpha(1.0f);
                }
                transitionOverlayLayer.removeAllViews();
                transitionOverlayLayer.setVisibility(View.GONE);
                overlay.setImageDrawable(null);
                if (!snap.isRecycled()) {
                    snap.recycle();
                }
            }
        });
        activeTransitionAnimator = va;
        va.start();
    }

    private boolean hasOtherCommittedImageRef(long skipNodeId, AlienImageLruCache.Key key) {
        if (key == null) return false;
        int cap = nodes.capacity();
        for (int i = 0; i < cap; i++) {
            if (!nodes.isSlotOccupied(i)) continue;
            long otherId = nodes.keyAt(i);
            if (otherId == skipNodeId) continue;
            NodeRecord other = nodes.valueAt(i);
            if (other != null && other.kind == AmProtocol.VIEW_IMAGE
                    && key.equals(other.committedImageKey)) {
                return true;
            }
        }
        return false;
    }

    private void cancelAndUnpinNodeImage(long nodeId, NodeRecord rec) {
        if (rec == null) return;
        AlienImageLruCache.Key oldKey = rec.committedImageKey;
        rec.committedImageKey = null;
        if (oldKey != null) {
            boolean unpin = rec.imagePinned;
            rec.imagePinned = false;
            boolean cancel = !hasOtherCommittedImageRef(nodeId, oldKey);
            if (unpin && cancel) {
                imageLoader.cancelAndUnpin(oldKey);
            } else if (unpin) {
                imageLoader.unpinOnly(oldKey);
            } else if (cancel) {
                imageLoader.cancelInFlightOnly(oldKey);
            }
        }
        rec.pendingImageKey = null;
        if (rec.imageDirty) {
            rec.imageDirty = false;
            dirtyImageCount--;
        }
    }

    private static void setNodeImageBitmap(NodeRecord rec, Bitmap bitmap) {
        ((ImageView) rec.view).setImageBitmap(bitmap);
        rec.dirtyFlags |= DIRTY_IMAGE_DRAWABLE;
    }

    private static void setNodeImageResource(NodeRecord rec, int resId) {
        ((ImageView) rec.view).setImageResource(resId);
        rec.dirtyFlags |= DIRTY_IMAGE_DRAWABLE;
    }

    private static void clearNodeImage(NodeRecord rec) {
        if ((rec.dirtyFlags & DIRTY_IMAGE_DRAWABLE) != 0) {
            ((ImageView) rec.view).setImageDrawable(null);
            rec.dirtyFlags &= ~DIRTY_IMAGE_DRAWABLE;
        }
    }

    private static void setNodeImageTint(NodeRecord rec, ColorStateList tint) {
        if (tint != null || (rec.dirtyFlags & DIRTY_IMAGE_TINT) != 0) {
            ((ImageView) rec.view).setImageTintList(tint);
            rec.setDirty(DIRTY_IMAGE_TINT, tint != null);
        }
    }

    private void applyImagePlaceholderIfReady(NodeRecord rec) {
        if (!(rec.view instanceof ImageView)) return;
        if (rec.imagePlaceholder != null && !rec.imagePlaceholder.isEmpty()
                && AlienImageUriValidator.isValidAssetId(rec.imagePlaceholder)) {
            int resId = resolveDrawableId(rec.imagePlaceholder);
            if (resId != 0) {
                setNodeImageResource(rec, resId);
                return;
            }
        }
        clearNodeImage(rec);
    }

    private void stageNodeImageCandidate(NodeRecord rec) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || rec == null || rec.kind != AmProtocol.VIEW_IMAGE) {
            return;
        }
        String canonical = null;
        if (!rec.imageUri.isEmpty()) {
            canonical = AlienImageUriValidator.canonicalImageCacheKey(rec.imageUri);
        } else if (!rec.assetId.isEmpty()) {
            canonical = AlienImageUriValidator.canonicalBundleAssetKey(rec.assetId);
        }
        int targetLong = AlienImageLruCache.targetLongSide(rec.frameWQ4, rec.frameHQ4, scaleQ4());
        AlienImageLruCache.Key nextKey = (canonical != null && targetLong > 0)
            ? new AlienImageLruCache.Key(canonical, targetLong, imageLoader.getPolicyGeneration())
            : null;
        boolean changed = (nextKey == null)
            ? (rec.committedImageKey != null)
            : !nextKey.equals(rec.committedImageKey);
        if (changed) {
            /* Pass 2 prepares candidate and clears old image without launching any background job. */
            applyImagePlaceholderIfReady(rec);
            rec.pendingImageKey = nextKey;
            if (!rec.imageDirty) {
                rec.imageDirty = true;
                dirtyImageCount++;
            }
        }
    }

    private void applyWave3Accessibility(NodeRecord rec) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || rec == null) return;
        final AlienAccessibility.Semantics sem = AlienAccessibility.resolve(
            rec.kind, rec.a11yLabel, rec.a11yRole, rec.a11yTraits, rec.enabled);
        View target = semanticView(rec);
        if (sem.hidden) {
            rec.view.setContentDescription(null);
            rec.view.setAccessibilityDelegate(null);
            if (rec.scrollView != null) {
                rec.scrollView.setContentDescription(null);
                rec.scrollView.setAccessibilityDelegate(null);
                rec.scrollView.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
            }
            /* Hide the entire host (scroll container, overlay spinner, and descendants) in one step. */
            rec.view.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
            rec.setDirty(DIRTY_DESCRIPTION | DIRTY_A11Y_DELEGATE, false);
            rec.dirtyFlags |= DIRTY_A11Y_IMPORTANCE;
            return;
        }
        if (rec.scrollView != null) {
            /* Keep the FrameLayout overlay host transparent so TalkBack binds label/role to AlienScrollView. */
            rec.view.setContentDescription(null);
            rec.view.setAccessibilityDelegate(null);
            rec.view.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        }
        boolean stop = AlienAccessibility.isAccessibilityStop(
            rec.kind, sem, rec.hasBoundTap, rec.hasBoundToggle);
        target.setImportantForAccessibility(stop
            ? View.IMPORTANT_FOR_ACCESSIBILITY_YES
            : View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        target.setContentDescription(sem.name);
        rec.setDirty(DIRTY_DESCRIPTION, sem.name != null);
        rec.dirtyFlags |= DIRTY_A11Y_IMPORTANCE | DIRTY_A11Y_DELEGATE;
        final String className = AlienAccessibility.androidClassNameFor(sem.role);
        target.setAccessibilityDelegate(new View.AccessibilityDelegate() {
            @Override
            public void onInitializeAccessibilityNodeInfo(View host, AccessibilityNodeInfo info) {
                super.onInitializeAccessibilityNodeInfo(host, info);
                if (sem.name != null) {
                    info.setContentDescription(sem.name);
                }
                if (className != null) {
                    info.setClassName(className);
                }
                info.setHeading(sem.heading);
                info.setSelected(sem.selected);
                info.setEnabled(sem.enabled);
            }
        });
    }

    private void cancelLongPress(NodeRecord rec) {
        if (rec.pendingLongPressRunnable != null) {
            uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
            rec.pendingLongPressRunnable = null;
        }
    }

    private void updateWave3GestureTouchListener(final long id, final NodeRecord rec) {
        cancelLongPress(rec);
        View touchTarget = semanticView(rec);
        boolean needTouch = (rec.longPressHandlerId != 0L
            || rec.swipeHandlerId != 0L
            || rec.refreshHandlerId != 0L);
        if (!needTouch) {
            if (rec.gestureListener != null) {
                rec.gestureListener = null;
                touchTarget.setOnTouchListener(null);
            }
            return;
        }
        final int[] activePointer = new int[]{-1};
        final long[] downTime = new long[]{0L};
        final long[] downXQ4 = new long[]{0L};
        final long[] downYQ4 = new long[]{0L};
        final boolean[] movedBeyondLp = new boolean[]{false};
        final boolean[] lpFired = new boolean[]{false};
        final boolean[] multiPointer = new boolean[]{false};

        rec.gestureListener = new View.OnTouchListener() {
            @Override
            public boolean onTouch(View v, MotionEvent ev) {
                // A listener retained across unbind/destroy must not observe a reused record.
                if (rec.gestureListener != this) return false;
                int action = ev.getActionMasked();
                if (action == MotionEvent.ACTION_DOWN) {
                    activePointer[0] = ev.getPointerId(0);
                    downTime[0] = ev.getEventTime();
                    downXQ4[0] = pxToQ4(Math.round(ev.getRawX()));
                    downYQ4[0] = pxToQ4(Math.round(ev.getRawY()));
                    movedBeyondLp[0] = false;
                    lpFired[0] = false;
                    multiPointer[0] = false;
                    if (rec.pendingLongPressRunnable != null) {
                        uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
                        rec.pendingLongPressRunnable = null;
                    }
                    if (rec.longPressHandlerId != 0L && rec.enabled) {
                        final Runnable lpTask = new Runnable() {
                            @Override
                            public void run() {
                                if (rec.pendingLongPressRunnable != this) return;
                                rec.pendingLongPressRunnable = null;
                                if (!movedBeyondLp[0] && !multiPointer[0] && !lpFired[0]
                                        && activePointer[0] != -1
                                        && nodes.get(id) == rec
                                        && rec.longPressHandlerId != 0L
                                        && longPressListener != null) {
                                    lpFired[0] = true;
                                    longPressListener.onLongPress(id, rec.longPressHandlerId,
                                        rec.longPressViewEpoch);
                                }
                            }
                        };
                        rec.pendingLongPressRunnable = lpTask;
                        uiHandler.postDelayed(lpTask, AlienGestureClassifier.LONG_PRESS_MIN_MS);
                    }
                    return false;
                }
                if (action == MotionEvent.ACTION_POINTER_DOWN || action == MotionEvent.ACTION_CANCEL) {
                    multiPointer[0] = true;
                    activePointer[0] = -1;
                    if (rec.pendingLongPressRunnable != null) {
                        uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
                        rec.pendingLongPressRunnable = null;
                    }
                    return false;
                }
                int pidx = ev.findPointerIndex(activePointer[0]);
                if (pidx < 0) return false;
                long curXQ4 = pxToQ4(Math.round(ev.getRawX()));
                long curYQ4 = pxToQ4(Math.round(ev.getRawY()));
                if (Math.max(Math.abs(curXQ4 - downXQ4[0]), Math.abs(curYQ4 - downYQ4[0]))
                        > AlienGestureClassifier.LONG_PRESS_MAX_MOVE_Q4) {
                    movedBeyondLp[0] = true;
                    if (rec.pendingLongPressRunnable != null) {
                        uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
                        rec.pendingLongPressRunnable = null;
                    }
                }
                if (action == MotionEvent.ACTION_UP) {
                    if (rec.pendingLongPressRunnable != null) {
                        uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
                        rec.pendingLongPressRunnable = null;
                    }
                    activePointer[0] = -1;
                    if (lpFired[0] || multiPointer[0]) {
                        return lpFired[0];
                    }
                    AlienGestureClassifier.Sample s0 = new AlienGestureClassifier.Sample(
                        0, downXQ4[0], downYQ4[0], downTime[0], false, false);
                    AlienGestureClassifier.Sample s1 = new AlienGestureClassifier.Sample(
                        0, curXQ4, curYQ4, ev.getEventTime(), true, false);
                    AlienGestureClassifier.Binding lpB = (rec.longPressHandlerId != 0L && !movedBeyondLp[0])
                        ? new AlienGestureClassifier.Binding(id, rec.longPressHandlerId,
                            rec.longPressViewEpoch, 0L, rec.enabled, true) : null;
                    AlienGestureClassifier.Binding swB = (rec.swipeHandlerId != 0L)
                        ? new AlienGestureClassifier.Binding(id, rec.swipeHandlerId,
                            rec.swipeViewEpoch, 0L, rec.enabled, true) : null;
                    AlienGestureClassifier.Binding rfB = (rec.refreshHandlerId != 0L)
                        ? new AlienGestureClassifier.Binding(id, rec.refreshHandlerId,
                            rec.refreshViewEpoch, 0L, rec.enabled, true) : null;
                    long logicalY = (rec.scrollView != null) ? rec.scrollView.committedLogicalScrollYQ4 : 0L;
                    AlienGestureClassifier.NativeScrollAxis axis = (rec.scrollView != null)
                        ? AlienGestureClassifier.NativeScrollAxis.VERTICAL
                        : AlienGestureClassifier.NativeScrollAxis.NONE;
                    AlienGestureClassifier.Result res = AlienGestureClassifier.classify(
                        new AlienGestureClassifier.Sample[]{s0, s1}, lpB, swB, rfB,
                        axis, logicalY, rec.refreshing);
                    if (res.kind == AlienGestureClassifier.Kind.LONG_PRESS && longPressListener != null) {
                        longPressListener.onLongPress(id, rec.longPressHandlerId, rec.longPressViewEpoch);
                        return true;
                    }
                    if (res.kind == AlienGestureClassifier.Kind.REFRESH && refreshListener != null) {
                        refreshListener.onRefresh(id, rec.refreshHandlerId, (int) res.arg0,
                            rec.refreshViewEpoch);
                        return true;
                    }
                    if (res.kind == AlienGestureClassifier.Kind.SWIPE && swipeListener != null) {
                        swipeListener.onSwipe(id, rec.swipeHandlerId, res.direction,
                            (int) res.arg0, (int) res.arg2, (int) res.elapsedMs, rec.swipeViewEpoch);
                        return true;
                    }
                }
                return false;
            }
        };
        touchTarget.setOnTouchListener(rec.gestureListener);
    }

    private void updateRefreshSpinner(NodeRecord rec) {
        if (rec == null || rec.scrollView == null || !(rec.view instanceof FrameLayout)) return;
        FrameLayout host = (FrameLayout) rec.view;
        if (rec.refreshing) {
            if (rec.refreshSpinner == null) {
                ProgressBar pb = new ProgressBar(context);
                pb.setIndeterminate(true);
                int sz = q4ToPx(24 * 16);
                FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(sz, sz,
                    Gravity.TOP | Gravity.CENTER_HORIZONTAL);
                host.addView(pb, lp);
                rec.refreshSpinner = pb;
            }
            rec.refreshSpinner.setVisibility(View.VISIBLE);
        } else if (rec.refreshSpinner != null) {
            rec.refreshSpinner.setVisibility(View.GONE);
        }
    }

    @Override
    public void presentStackEntries(PresentationEntry[] entries) {
        checkUiThread();
        detachModalLayer();
        if (entries == null || entries.length == 0) {
            activePresentations = EMPTY_PRESENTATIONS;
            currentModalDepth = 0;
            modalLayer.setVisibility(View.GONE);
            return;
        }
        activePresentations = entries.clone();
        currentModalDepth = entries.length;
        modalLayer.setVisibility(View.VISIBLE);
        for (int i = 0; i < entries.length; i++) {
            final PresentationEntry entry = entries[i];
            final int resultingDepth = i;
            FrameLayout scrim = new FrameLayout(context);
            scrim.setBackgroundColor(entry.presKind == AmProtocol.PRES_NAV
                ? Color.WHITE : 0x66000000);
            scrim.setClickable(true);
            scrim.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View view) {
                    if (entry.presKind != AmProtocol.PRES_NAV && dismissModalListener != null) {
                        NodeRecord rec = nodes.get(entry.rootNodeId);
                        long h = (rec != null) ? rec.dismissHandlerId : 0L;
                        long ep = (rec != null) ? rec.dismissViewEpoch : 1L;
                        dismissModalListener.onDismissModal(
                            entry.rootNodeId, h, resultingDepth, ep);
                    }
                }
            });
            NodeRecord screenRec = nodes.get(entry.rootNodeId);
            if (entry.presKind == AmProtocol.PRES_SHEET && screenRec != null) {
                /* Pure-View bottom-sheet Dialog (zero Material dep, ALIEN-UI-DESIGN §2.2.G):
                 * wraps sheet root in ScrollView for 100% reachability at medium & large detents
                 * and intercepts Back/scrim without pre-dismissing. */
                final View screenRoot = screenRec.view;
                if (screenRoot.getParent() instanceof ViewGroup) {
                    ((ViewGroup) screenRoot.getParent()).removeView(screenRoot);
                }
                final Dialog dlg = new Dialog(context, android.R.style.Theme_Translucent_NoTitleBar);
                FrameLayout sheetScrim = new FrameLayout(context);
                sheetScrim.setBackgroundColor(0x66000000);
                sheetScrim.setOnClickListener(new View.OnClickListener() {
                    @Override
                    public void onClick(View view) {
                        if (dismissModalListener != null) {
                            NodeRecord rec = nodes.get(entry.rootNodeId);
                            long h = (rec != null) ? rec.dismissHandlerId : 0L;
                            long ep = (rec != null) ? rec.dismissViewEpoch : 1L;
                            dismissModalListener.onDismissModal(entry.rootNodeId, h, resultingDepth, ep);
                        }
                    }
                });
                ScrollView sheetScroll = new ScrollView(context);
                sheetScroll.setBackgroundColor(Color.WHITE);
                sheetScroll.addView(screenRoot);
                int sheetH = (screenRec.sheetDetent == AmProtocol.SHEET_DETENT_MEDIUM)
                    ? Math.max(1, (int) (rootContainer.getHeight() * 0.5f))
                    : ViewGroup.LayoutParams.MATCH_PARENT;
                FrameLayout.LayoutParams slp = new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, sheetH, Gravity.BOTTOM);
                if (screenRec.sheetDetent == AmProtocol.SHEET_DETENT_LARGE) {
                    slp.topMargin = q4ToPx(AmProtocol.AM_SHEET_TOP_MARGIN_Q4);
                }
                sheetScrim.addView(sheetScroll, slp);
                dlg.setContentView(sheetScrim);
                dlg.setCancelable(false);
                dlg.setOnKeyListener(new DialogInterface.OnKeyListener() {
                    @Override
                    public boolean onKey(DialogInterface di, int keyCode, KeyEvent event) {
                        if (keyCode == KeyEvent.KEYCODE_BACK && event.getAction() == KeyEvent.ACTION_UP) {
                            if (dismissModalListener != null) {
                                NodeRecord rec = nodes.get(entry.rootNodeId);
                                long h = (rec != null) ? rec.dismissHandlerId : 0L;
                                long ep = (rec != null) ? rec.dismissViewEpoch : 1L;
                                dismissModalListener.onDismissModal(entry.rootNodeId, h, resultingDepth, ep);
                            }
                            return true;
                        }
                        return false;
                    }
                });
                dlg.show();
                activeSheetDialogs.add(dlg);
                continue;
            }
            if (screenRec != null) {
                View screenRoot = screenRec.view;
                if (screenRoot.getParent() instanceof ViewGroup) {
                    ((ViewGroup) screenRoot.getParent()).removeView(screenRoot);
                }
                scrim.addView(screenRoot);
            }
            modalLayer.addView(scrim, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        }
    }

    private ViewGroup resolveChildHost(long parentId) {
        NodeRecord rec = nodes.get(parentId);
        if (rec == null) {
            return null;
        }
        if (rec.scrollView != null) {
            return rec.scrollView.surface;
        }
        return (rec.view instanceof ViewGroup) ? (ViewGroup) rec.view : null;
    }

    @Override
    public void insertChild(long parentId, long childId, int index) {
        checkUiThread();
        NodeRecord parentRec = nodes.get(parentId);
        if (parentRec != null && parentRec.chromeRole != null) {
            chromeDirty = true;
        }
        ViewGroup vg = resolveChildHost(parentId);
        NodeRecord childRec = nodes.get(childId);
        if (vg == null || childRec == null) {
            return;
        }
        View child = childRec.view;
        if (child.getParent() instanceof ViewGroup) {
            ((ViewGroup) child.getParent()).removeView(child);
        }
        int clamped = Math.max(0, Math.min(index, vg.getChildCount()));
        vg.addView(child, clamped);
    }

    @Override
    public void removeChild(long parentId, long childId) {
        checkUiThread();
        ViewGroup vg = resolveChildHost(parentId);
        NodeRecord childRec = nodes.get(childId);
        if (vg != null && childRec != null) {
            vg.removeView(childRec.view);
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
        if (rec == null) {
            return;
        }
        View v = rec.view;
        int xPx = q4ToPx(xQ4);
        int yPx = q4ToPx(yQ4);
        int wPx = Math.max(0, q4ToPx(wQ4));
        int hPx = Math.max(0, q4ToPx(hQ4));
        /* ALIEN-UI-DESIGN §2.2.B: the pivot stays at the center of the frame. */
        if (!rec.hasInitialFrame || rec.frameWQ4 != wQ4 || rec.frameHQ4 != hQ4
                || rec.frameDensity != density) {
            v.setPivotX(wPx * 0.5f);
            v.setPivotY(hPx * 0.5f);
            rec.dirtyFlags |= DIRTY_PIVOT;
            rec.hasInitialFrame = true;
            rec.frameWQ4 = wQ4;
            rec.frameHQ4 = hQ4;
            rec.frameDensity = density;
        }
        if (rec.kind == AmProtocol.VIEW_IMAGE) {
            stageNodeImageCandidate(rec);
        }

        AlienScrollView sv = rec.scrollView;
        if (sv != null) {
            boolean widthChanged = (sv.viewportWPx != wPx);
            sv.viewportHQ4 = hQ4;
            sv.viewportWPx = wPx;
            if (!sv.isLazyList && sv.contentHQ4 > 0L) {
                sv.surface.setSurfaceBounds(wPx, q4ToPxLong(sv.contentHQ4), 0L, 0L);
            } else if (sv.isLazyList && sv.hasListWindow && widthChanged) {
                /* Sol M-2: Refresh lazy surface width whenever LAZY_LIST container width changes. */
                sv.surface.setSurfaceBounds(wPx, sv.lastSurfaceHPx, sv.logicalBaseYQ4, sv.windowOriginYQ4);
            }
        }

        if (v.getParent() instanceof AlienLayoutViewGroup) {
            AlienLayoutViewGroup.setChildFrame(v, xPx, yPx, wPx, hPx);
        } else {
            ViewGroup.LayoutParams existing = v.getLayoutParams();
            if (existing instanceof FrameLayout.LayoutParams) {
                FrameLayout.LayoutParams lp = (FrameLayout.LayoutParams) existing;
                int targetGravity = Gravity.TOP | Gravity.LEFT;
                if (lp.width == wPx && lp.height == hPx
                        && lp.leftMargin == xPx && lp.topMargin == yPx
                        && lp.gravity == targetGravity) {
                    return;
                }
                lp.width = wPx;
                lp.height = hPx;
                lp.leftMargin = xPx;
                lp.topMargin = yPx;
                lp.gravity = targetGravity;
                v.setLayoutParams(lp);
            } else {
                FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(wPx, hPx, Gravity.TOP | Gravity.LEFT);
                lp.leftMargin = xPx;
                lp.topMargin = yPx;
                v.setLayoutParams(lp);
            }
        }
    }

    @Override
    public void setListWindow(long nodeId, long listId, long totalItems, int itemHQ4,
                              long firstIdx, long endIdx, long logicalBaseYQ4,
                              long windowOriginYQ4, long restoreScrollYQ4,
                              long scrollGen, long jumpSeq) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        AlienScrollView sv = (rec != null) ? rec.scrollView : null;
        if (sv == null) {
            return;
        }
        long contentHQ4 = totalItems * (long) itemHQ4;
        long sPhysQ4 = AmProtocol.lazyPhysSurfaceQ4(scaleQ4());
        long physSurfaceQ4 = Math.min(contentHQ4, sPhysQ4);
        int surfWPx = (sv.viewportWPx > 0) ? sv.viewportWPx : Math.max(1, sv.getWidth());
        int surfHPx = Math.max(0, q4ToPxLong(physSurfaceQ4));

        /* Sol H-5 + M-2 + H-6: Atomically install surface bounds, physical offset
         * (restoreScrollYQ4 - logicalBaseYQ4), scrollGen, and jumpSeq watermark under
         * callback suppression BEFORE row reprojection. */
        boolean zeroHeight = sv.viewportHQ4 == 0;
        boolean needsReposition = !sv.hasListWindow
            || sv.windowHadZeroHeight != zeroHeight
            || sv.logicalBaseYQ4 != logicalBaseYQ4
            || sv.scrollGen != scrollGen
            || !sv.hasJumpWatermark
            || jumpSeq > sv.lastJumpSeq;

        sv.suppressScrollCallback = true;
        try {
            sv.hasListWindow = true;
            sv.windowHadZeroHeight = zeroHeight;
            sv.listId = listId;
            sv.contentHQ4 = contentHQ4;
            sv.logicalBaseYQ4 = logicalBaseYQ4;
            sv.windowOriginYQ4 = windowOriginYQ4;
            sv.lastSurfaceHPx = surfHPx;
            sv.scrollGen = scrollGen;
            if (!sv.hasJumpWatermark || jumpSeq > sv.lastJumpSeq) {
                sv.lastJumpSeq = jumpSeq;
                sv.hasJumpWatermark = true;
            }
            sv.committedLogicalScrollYQ4 = restoreScrollYQ4;
            sv.surface.setSurfaceBounds(surfWPx, surfHPx, logicalBaseYQ4, windowOriginYQ4);
            if (needsReposition) {
                long physQ4 = zeroHeight ? 0L : Math.max(0L, restoreScrollYQ4 - logicalBaseYQ4);
                sv.cancelFlingAndScrollToPhysicalLocked(q4ToPxLong(physQ4));
            }
        } finally {
            sv.suppressScrollCallback = false;
        }
    }

    @Override
    public void scrollTo(long nodeId, long targetYQ4, long jumpSeq) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        AlienScrollView sv = (rec != null) ? rec.scrollView : null;
        if (sv == null) {
            return;
        }
        if (jumpSeq != 0L && sv.hasJumpWatermark && jumpSeq < sv.lastJumpSeq) {
            return;
        }
        if (jumpSeq != 0L) {
            sv.lastJumpSeq = jumpSeq;
            sv.hasJumpWatermark = true;
        }
        sv.committedLogicalScrollYQ4 = targetYQ4;
        long physQ4 = Math.max(0L, targetYQ4 - sv.logicalBaseYQ4);
        sv.scrollToPhysicalSuppressed(q4ToPxLong(physQ4));
    }

    @Override
    public void scrollRestore(long nodeId, long restoreYQ4, long jumpSeq) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        AlienScrollView sv = (rec != null) ? rec.scrollView : null;
        if (sv == null) {
            return;
        }
        sv.lastJumpSeq = jumpSeq;
        sv.hasJumpWatermark = true;
        sv.committedLogicalScrollYQ4 = restoreYQ4;
        long physQ4 = Math.max(0L, restoreYQ4 - sv.logicalBaseYQ4);
        sv.scrollToPhysicalSuppressed(q4ToPxLong(physQ4));
    }

    @Override
    public long getScrollBindIncarnation(long nodeId) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        return (rec != null && rec.scrollView != null) ? rec.scrollView.bindIncarnation : 0L;
    }

    @Override
    public void ackScroll(long nodeId, long scrollGen, long sampleSeq, long committedLogicalYQ4) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        AlienScrollView sv = (rec != null) ? rec.scrollView : null;
        if (sv != null && sv.scrollGen == scrollGen) {
            sv.hasPendingScroll = false;
            sv.committedLogicalScrollYQ4 = committedLogicalYQ4;
        }
    }

    /** Programmatically align mounted ScrollView with a logical offset under callback suppression. */
    public boolean syncScrollViewPosition(long nodeId, long logicalYQ4) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        AlienScrollView sv = (rec != null) ? rec.scrollView : null;
        if (sv == null) {
            return false;
        }
        long physQ4 = Math.max(0L, logicalYQ4 - sv.logicalBaseYQ4);
        sv.syncPhysicalSuppressed(q4ToPxLong(physQ4));
        return true;
    }

    @Override
    public void ackTextCommit(long nodeId, String committedText, long committedRev) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        TextFieldState st = (rec != null) ? rec.textField : null;
        if (st != null) {
            st.committedText = (committedText != null) ? committedText : "";
            if (committedRev > st.maxSeenRev) {
                st.maxSeenRev = committedRev;
            }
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
            applyEditTextValueSuppressed((EditText) rec.view, st, target);
        }
    }

    @Override
    public void restoreCommittedToggle(long nodeId, boolean committedChecked) {
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        if (rec != null && rec.view instanceof Switch && rec.toggle != null) {
            ToggleState ts = rec.toggle;
            ts.committedChecked = committedChecked;
            Switch sw = (Switch) rec.view;
            if (sw.isChecked() != committedChecked) {
                ts.suppressCallback = true;
                try {
                    sw.setChecked(committedChecked);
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
        checkUiThread();
        NodeRecord rec = nodes.get(nodeId);
        AlienScrollView sv = (rec != null) ? rec.scrollView : null;
        if (sv != null) {
            sv.committedLogicalScrollYQ4 = committedLogicalScrollYQ4;
            long physQ4 = Math.max(0L, committedLogicalScrollYQ4 - sv.logicalBaseYQ4);
            sv.scrollToPhysicalSuppressed(q4ToPxLong(physQ4));
        }
    }

    private static void flushPendingTextPair(EditText et, TextFieldState st) {
        if (!st.hasPendingText || !st.hasPendingRev) {
            return;
        }
        long incomingRev = st.pendingRev;
        String incomingText = st.pendingText;
        st.hasPendingText = false;
        st.pendingText = null;
        st.hasPendingRev = false;

        if (incomingRev <= st.maxSeenRev) {
            return; /* Reject stale (<) or echo (==) programmatic write. */
        }
        st.maxSeenRev = incomingRev;
        st.committedText = incomingText;
        applyEditTextValueSuppressed(et, st, incomingText);
    }

    private Bitmap loadBundledAssetBitmap(String assetId) {
        if (assetId == null || assetId.isEmpty() || assetId.indexOf('/') >= 0
                || assetId.indexOf('\\') >= 0 || assetId.indexOf("..") >= 0) {
            return null;
        }
        Bitmap cached = assetBitmapCache.get(assetId);
        if (cached != null && !cached.isRecycled()) return cached;
        String[] exts = new String[] { ".jpg", ".png", ".webp" };
        for (int i = 0; i < exts.length; i++) {
            try (InputStream is = context.getAssets().open(assetId + exts[i])) {
                Bitmap bmp = BitmapFactory.decodeStream(is);
                if (bmp != null) {
                    assetBitmapCache.put(assetId, bmp);
                    return bmp;
                }
            } catch (IOException ignored) {
                /* try next extension */
            }
        }
        return null;
    }

    private void destroyNativeHostedView(NodeRecord rec) {
        rec.mountGen = ++nextMountGen;
        rec.bindGen += 1L;
        if (rec.nativeHostedView != null) {
            AlienNativeRegistries.NativeViewFactory<View> f = nativeViewRegistry.get(rec.nativeKind);
            View hv = rec.nativeHostedView;
            rec.nativeHostedView = null;
            rec.nativeMounted = false;
            if (f != null) {
                try { f.destroy(hv); } catch (RuntimeException ignored) {}
            }
            if (rec.view instanceof ViewGroup) {
                ((ViewGroup) rec.view).removeView(hv);
            }
        }
    }

    private void mountNativeHostedViewIfReady(final long id, final NodeRecord rec) {
        if (rec.kind != AmProtocol.VIEW_NATIVE || rec.nativeMounted || rec.nativeKind == null) {
            return;
        }
        rec.nativeMounted = true;
        final AlienNativeRegistries.NativeViewFactory<View> f = nativeViewRegistry.get(rec.nativeKind);
        if (f == null) return; /* Unregistered kind mounts inert empty FrameLayout placeholder. */
        final long capturedMountGen = rec.mountGen;
        AlienNativeRegistries.NativeEventEmitter emitter = new AlienNativeRegistries.NativeEventEmitter() {
            @Override
            public void emit(int eventCode, long arg1U, int arg2, String payload) {
                NodeRecord cur = nodes.get(id);
                if (cur == null || cur.mountGen != capturedMountGen) return;
                if (nativeEventListener != null && cur.dismissHandlerId != 0L) {
                    long ep = (liveViewEpoch != 0L) ? liveViewEpoch : cur.dismissViewEpoch;
                    nativeEventListener.onNativeEvent(id, cur.dismissHandlerId, eventCode,
                        (int) arg1U, arg2, (payload != null) ? payload : "", ep);
                }
            }
        };
        try {
            View hv = f.create(rec.nativeKind, rec.nativeConfig, emitter);
            if (hv != null && rec.view instanceof ViewGroup) {
                ((ViewGroup) rec.view).addView(hv, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
                rec.nativeHostedView = hv;
            }
        } catch (RuntimeException ignored) {
            destroyNativeHostedView(rec);
        }
    }

    private static void cancelAlphaAnimation(NodeRecord rec) {
        if (rec.alphaEndAction != null) {
            rec.alphaEndAction = null;
            rec.view.animate().cancel();
        }
    }

    private static void cancelTransformAnimation(NodeRecord rec) {
        if (rec.transformAnimator != null) {
            rec.transformAnimator.cancel();
            rec.transformAnimator = null;
        }
    }

    private static void applyTransformValues(NodeRecord rec, float tx, float ty, float rotation, float scale) {
        View v = rec.view;
        int dirty = rec.dirtyFlags;
        if (tx != 0f || (dirty & DIRTY_TRANSLATE_X) != 0) v.setTranslationX(tx);
        if (ty != 0f || (dirty & DIRTY_TRANSLATE_Y) != 0) v.setTranslationY(ty);
        if (rotation != 0f || (dirty & DIRTY_ROTATION) != 0) v.setRotation(rotation);
        if (scale != 1f || (dirty & DIRTY_SCALE) != 0) {
            v.setScaleX(scale);
            v.setScaleY(scale);
        }
        rec.setDirty(DIRTY_TRANSLATE_X, tx != 0f);
        rec.setDirty(DIRTY_TRANSLATE_Y, ty != 0f);
        rec.setDirty(DIRTY_ROTATION, rotation != 0f);
        rec.setDirty(DIRTY_SCALE, scale != 1f);
    }

    private void applyCompositorTransform(final NodeRecord rec) {
        final View v = rec.view;
        final float targetTx = (rec.translateXQ4 / 16.0f) * density;
        final float targetTy = (rec.translateYQ4 / 16.0f) * density;
        final float targetRot = rec.rotateQ4 / 16.0f;
        final float targetScale = rec.scaleQ8 / 256.0f;
        if (rec.transformAnimator == null
                && v.getTranslationX() == targetTx && v.getTranslationY() == targetTy
                && v.getRotation() == targetRot
                && v.getScaleX() == targetScale && v.getScaleY() == targetScale) {
            return;
        }
        cancelTransformAnimation(rec);
        if (!rec.hasInitialFrame || rec.animDurationMs <= 0 || !ValueAnimator.areAnimatorsEnabled()) {
            applyTransformValues(rec, targetTx, targetTy, targetRot, targetScale);
            return;
        }
        final float sTx = v.getTranslationX(), sTy = v.getTranslationY();
        final float sRot = v.getRotation(), sSc = v.getScaleX();
        final int curve = rec.animCurve;
        ValueAnimator va = ValueAnimator.ofFloat(0f, 1f);
        va.setDuration(rec.animDurationMs);
        va.addUpdateListener(new ValueAnimator.AnimatorUpdateListener() {
            @Override
            public void onAnimationUpdate(ValueAnimator anim) {
                if (rec.transformAnimator != anim) return;
                float u = ((Float) anim.getAnimatedValue()).floatValue();
                float e = u;
                if (curve == AmProtocol.ANIM_CURVE_SPRING_SNAPPY || curve == AmProtocol.ANIM_CURVE_SPRING_BOUNCY) {
                    double zeta = (curve == AmProtocol.ANIM_CURVE_SPRING_BOUNCY) ? 0.62 : 0.86;
                    double wn = 2.0 * Math.PI;
                    double wd = wn * Math.sqrt(Math.max(0.01, 1.0 - zeta * zeta));
                    e = (float) (1.0 - Math.exp(-zeta * wn * u) *
                        (Math.cos(wd * u) + (zeta / Math.sqrt(Math.max(0.01, 1.0 - zeta * zeta))) * Math.sin(wd * u)));
                } else if (curve == AmProtocol.ANIM_CURVE_EASE_IN_OUT) {
                    e = u * u * (3f - 2f * u);
                }
                applyTransformValues(rec, sTx + (targetTx - sTx) * e,
                    sTy + (targetTy - sTy) * e, sRot + (targetRot - sRot) * e,
                    sSc + (targetScale - sSc) * e);
            }
        });
        va.addListener(new AnimatorListenerAdapter() {
            @Override
            public void onAnimationEnd(Animator animation) {
                if (rec.transformAnimator == animation) rec.transformAnimator = null;
            }
        });
        rec.transformAnimator = va;
        va.start();
    }

    @Override
    public void setPropInt(long id, int propId, int value) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) {
            return;
        }
        View v = rec.view;
        switch (propId) {
            case AmProtocol.PROP_BG_RGBA: {
                int bgArgb = rgbaToArgb(value);
                boolean unchanged = rec.hasBgColor && rec.bgColor == bgArgb;
                rec.hasBgColor = true;
                rec.bgColor = bgArgb;
                if ("chrome:root".equals(rec.chromeRole)) {
                    syncSystemBarsForTheme(argbIsDark(rec.bgColor));
                }
                if (!unchanged && !chromeOwnsBackground(rec.chromeRole)) {
                    applyBackground(rec);
                }
                break;
            }
            case AmProtocol.PROP_FG_RGBA: {
                int fgArgb = rgbaToArgb(value);
                if (rec.hasFgColor && rec.fgColorArgb == fgArgb) break;
                rec.hasFgColor = true;
                rec.fgColorArgb = fgArgb;
                if (v instanceof PooledTextView) {
                    ((PooledTextView) v).applyColor(rec.fgColorArgb);
                } else if (v instanceof TextView) {
                    ((TextView) v).setTextColor(rec.fgColorArgb);
                } else if (v instanceof ImageView && rec.isIcon) {
                    setNodeImageTint(rec, ColorStateList.valueOf(rec.fgColorArgb));
                }
                break;
            }
            case AmProtocol.PROP_FONT_SIZE_Q4:
                if (v instanceof PooledTextView) {
                    ((PooledTextView) v).applySize(value, scaledDensity);
                } else if (v instanceof TextView) {
                    ((TextView) v).setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(value));
                }
                break;
            case AmProtocol.PROP_FONT_WEIGHT: {
                int style = value >= 600 ? Typeface.BOLD : Typeface.NORMAL;
                if (v instanceof PooledTextView) {
                    ((PooledTextView) v).applyWeight(style);
                } else if (v instanceof PooledButton) {
                    ((PooledButton) v).applyWeight(style);
                } else if (v instanceof TextView) {
                    ((TextView) v).setTypeface(null, style);
                }
                break;
            }
            case AmProtocol.PROP_RADIUS_Q4: {
                float rPx = (float) q4ToPx(value);
                if (rec.hasRadius && rec.radiusPx == rPx) break;
                rec.hasRadius = true;
                rec.radiusPx = rPx;
                applyBackground(rec);
                break;
            }
            case AmProtocol.PROP_BORDER_W_Q4: {
                int bwPx = q4ToPx(value);
                if (rec.hasBorderWidth && rec.borderWidthPx == bwPx) break;
                rec.hasBorderWidth = true;
                rec.borderWidthPx = bwPx;
                applyBackground(rec);
                break;
            }
            case AmProtocol.PROP_BORDER_RGBA: {
                int bdArgb = rgbaToArgb(value);
                if (rec.hasBorderColor && rec.borderColor == bdArgb) break;
                rec.hasBorderColor = true;
                rec.borderColor = bdArgb;
                applyBackground(rec);
                break;
            }
            case AmProtocol.PROP_OPACITY_Q8: {
                final float targetA = Math.max(0f, Math.min(1f, value / 255.0f));
                if (rec.alphaEndAction == null && v.getAlpha() == targetA) {
                    rec.setDirty(DIRTY_ALPHA, targetA != 1f);
                    break;
                }
                int durMs = rec.animDurationMs;
                if (durMs > 150 && !ValueAnimator.areAnimatorsEnabled()) durMs = 150;
                if (!rec.hasInitialFrame || durMs <= 0) {
                    cancelAlphaAnimation(rec);
                    if (targetA != 1f || (rec.dirtyFlags & DIRTY_ALPHA) != 0) v.setAlpha(targetA);
                    rec.setDirty(DIRTY_ALPHA, targetA != 1f);
                } else if (rec.alphaEndAction != null || targetA != 1f || (rec.dirtyFlags & DIRTY_ALPHA) != 0) {
                    rec.dirtyFlags |= DIRTY_ALPHA;
                    Runnable endAction = new Runnable() {
                        @Override
                        public void run() {
                            if (rec.alphaEndAction != this) return;
                            rec.alphaEndAction = null;
                            rec.setDirty(DIRTY_ALPHA, targetA != 1f);
                        }
                    };
                    rec.alphaEndAction = endAction;
                    v.animate().alpha(targetA).setDuration(durMs).withEndAction(endAction).start();
                }
                break;
            }
            case AmProtocol.PROP_Z_INDEX:
                if (v.getZ() != (float) value) v.setZ(value);
                updateZDirty(rec);
                break;
            case AmProtocol.PROP_CHECKED:
                if (v instanceof Switch) {
                    ToggleState ts = rec.toggle;
                    if (ts != null) {
                        ts.committedChecked = (value != 0);
                        ts.suppressCallback = true;
                    }
                    try {
                        ((Switch) v).setChecked(value != 0);
                    } finally {
                        if (ts != null) ts.suppressCallback = false;
                    }
                }
                break;
            case AmProtocol.PROP_ENABLED:
                rec.enabled = (value != 0);
                if (rec.textField != null) {
                    rec.textField.propEnabled = (value != 0);
                    v.setEnabled(rec.textField.propEnabled && rec.textField.changeHandlerId != 0L);
                } else {
                    v.setEnabled(value != 0);
                    rec.setDirty(DIRTY_ENABLED, value == 0);
                    if (rec.scrollView != null) {
                        rec.scrollView.setEnabled(value != 0);
                    }
                }
                applyWave3Accessibility(rec);
                break;
            case AmProtocol.PROP_CLIP:
                if (rec.scrollView != null) {
                    /* AlienScrollView always clips its scrolled viewport to its own bounds. */
                    rec.scrollView.setClipChildren(true);
                    rec.scrollView.setClipToPadding(true);
                    rec.scrollView.setOutlineProvider(ViewOutlineProvider.BOUNDS);
                    rec.scrollView.setClipToOutline(true);
                    rec.scrollView.surface.setClipChildren(true);
                    rec.scrollView.surface.setClipToPadding(true);
                } else if (v instanceof ViewGroup) {
                    boolean clip = (value != 0);
                    ((ViewGroup) v).setClipChildren(clip);
                    ((ViewGroup) v).setClipToPadding(clip);
                    rec.setDirty(DIRTY_GROUP_CLIP, clip);
                    if (rec.appliedClipRadius <= 0f) {
                        if (clip) {
                            v.setOutlineProvider(ViewOutlineProvider.BOUNDS);
                            v.setClipToOutline(true);
                            rec.dirtyFlags |= DIRTY_OUTLINE;
                        } else if ((rec.dirtyFlags & DIRTY_OUTLINE) != 0) {
                            // Disabling clipping leaves the outline in place for shadows until recycle.
                            v.setClipToOutline(false);
                        }
                    }
                }
                break;
            case AmProtocol.PROP_TEXT_REV: {
                if (rec.textField != null && v instanceof EditText) {
                    /* Sol H-7: stage pendingRev and flush once paired with pendingText. */
                    rec.textField.pendingRev = value & 0xFFFFFFFFL;
                    rec.textField.hasPendingRev = true;
                    flushPendingTextPair((EditText) v, rec.textField);
                }
                break;
            }
            case AmProtocol.PROP_MAX_LINES: {
                int lines = value == 0 ? Integer.MAX_VALUE : value;
                if (v instanceof PooledTextView) {
                    ((PooledTextView) v).applyMaxLines(lines);
                } else if (v instanceof TextView) {
                    ((TextView) v).setMaxLines(lines);
                }
                break;
            }
            case AmProtocol.PROP_TEXT_ALIGN: {
                int g = (value == 1) ? Gravity.CENTER : ((value == 2) ? Gravity.END : Gravity.START);
                g |= Gravity.CENTER_VERTICAL;
                if (v instanceof PooledTextView) {
                    ((PooledTextView) v).applyGravity(g);
                } else if (v instanceof TextView) {
                    ((TextView) v).setGravity(g);
                }
                break;
            }
            case AmProtocol.PROP_SCROLL_CONTENT_H: {
                AlienScrollView sv = rec.scrollView;
                if (sv != null && !sv.isLazyList) {
                    sv.contentHQ4 = value;
                    int wPx = (sv.viewportWPx > 0) ? sv.viewportWPx : Math.max(1, sv.getWidth());
                    sv.surface.setSurfaceBounds(wPx, q4ToPx(value), 0L, 0L);
                }
                break;
            }
            case AmProtocol.PROP_IMAGE_FIT:
                rec.imageFit = value;
                rec.hasImageFit = true;
                if (v instanceof ImageView && !rec.isIcon) {
                    ImageView iv = (ImageView) v;
                    if (value == AmProtocol.IMAGE_FIT_COVER) {
                        iv.setScaleType(ImageView.ScaleType.CENTER_CROP);
                    } else if (value == AmProtocol.IMAGE_FIT_STRETCH) {
                        iv.setScaleType(ImageView.ScaleType.FIT_XY);
                    } else {
                        iv.setScaleType(ImageView.ScaleType.FIT_CENTER);
                    }
                }
                break;
            case AmProtocol.PROP_IMAGE_ASPECT_Q4:
                rec.imageAspectQ4 = value;
                break;
            case AmProtocol.PROP_REFRESHING:
                rec.refreshing = (value != 0);
                updateRefreshSpinner(rec);
                break;
            case AmProtocol.PROP_NAV_TRANSITION:
                rec.navTransition = value;
                break;
            case AmProtocol.PROP_A11Y_TRAITS:
                rec.a11yTraits = value;
                applyWave3Accessibility(rec);
                break;
            case AmProtocol.PROP_SCALE_Q8:
                rec.scaleQ8 = value;
                applyCompositorTransform(rec);
                break;
            case AmProtocol.PROP_TRANSLATE_X_Q4:
                rec.translateXQ4 = value;
                applyCompositorTransform(rec);
                break;
            case AmProtocol.PROP_TRANSLATE_Y_Q4:
                rec.translateYQ4 = value;
                applyCompositorTransform(rec);
                break;
            case AmProtocol.PROP_ROTATE_Q4:
                rec.rotateQ4 = value;
                applyCompositorTransform(rec);
                break;
            case AmProtocol.PROP_ANIM_DURATION_MS:
                rec.animDurationMs = value;
                break;
            case AmProtocol.PROP_ANIM_CURVE:
                rec.animCurve = value;
                break;
            case AmProtocol.PROP_SHEET_DETENT:
                rec.sheetDetent = value;
                break;
            default:
                break;
        }
    }

    @Override
    public void setPropString(long id, int propId, String value) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) {
            return;
        }
        View v = rec.view;
        String text = (value != null) ? value : "";
        switch (propId) {
            case AmProtocol.PROP_TEXT:
                if (v instanceof EditText) {
                    EditText et = (EditText) v;
                    if (rec.textField != null) {
                        /* Sol H-7: stage pendingText and flush once paired with pendingRev. */
                        rec.textField.pendingText = text;
                        rec.textField.hasPendingText = true;
                        flushPendingTextPair(et, rec.textField);
                    } else {
                        et.setText(text);
                    }
                } else if (v instanceof TextView) {
                    ((TextView) v).setText(text);
                }
                break;
            case AmProtocol.PROP_PLACEHOLDER:
                if (v instanceof EditText) {
                    ((EditText) v).setHint(text);
                }
                break;
            case AmProtocol.PROP_ASSET_ID:
                rec.assetId = text;
                if (v instanceof ImageView && text.startsWith("icon:")) {
                    ImageView iv = (ImageView) v;
                    rec.isIcon = true;
                    int resId = resolveIconDrawableId(text);
                    iv.setScaleType(ImageView.ScaleType.FIT_CENTER);
                    if (resId != 0) {
                        setNodeImageResource(rec, resId);
                    }
                    if (rec.hasFgColor) {
                        setNodeImageTint(rec, ColorStateList.valueOf(rec.fgColorArgb));
                    }
                } else if (profile == AmProtocol.PROFILE_WAVE3_V1 && rec.kind == AmProtocol.VIEW_IMAGE) {
                    rec.isIcon = false;
                    stageNodeImageCandidate(rec);
                } else if (v instanceof ImageView) {
                    ImageView iv = (ImageView) v;
                    rec.isIcon = false;
                    setNodeImageTint(rec, null);
                    if (!rec.hasImageFit) {
                        iv.setScaleType(ImageView.ScaleType.CENTER_CROP);
                    }
                    if (text.isEmpty()) {
                        clearNodeImage(rec);
                    } else {
                        int resId = resolveDrawableId(text);
                        if (resId != 0) {
                            setNodeImageResource(rec, resId);
                        } else {
                            Bitmap bmp = loadBundledAssetBitmap(text);
                            if (bmp != null) {
                                setNodeImageBitmap(rec, bmp);
                            } else {
                                clearNodeImage(rec);
                            }
                        }
                    }
                    applyRoundedClip(rec);
                }
                break;
            case AmProtocol.PROP_IMAGE_URI:
                rec.imageUri = text;
                stageNodeImageCandidate(rec);
                break;
            case AmProtocol.PROP_IMAGE_PLACEHOLDER:
                rec.imagePlaceholder = text;
                if (rec.committedImageKey == null) {
                    applyImagePlaceholderIfReady(rec);
                }
                break;
            case AmProtocol.PROP_A11Y_LABEL:
                rec.a11yLabel = text;
                if (profile == AmProtocol.PROFILE_WAVE3_V1) {
                    applyWave3Accessibility(rec);
                } else {
                    semanticView(rec).setContentDescription(text);
                    rec.dirtyFlags |= DIRTY_DESCRIPTION;
                }
                break;
            case AmProtocol.PROP_A11Y_ROLE:
                rec.a11yRole = text;
                if (text.startsWith("chrome:")) {
                    applyChromeRole(rec, text);
                } else if (profile == AmProtocol.PROFILE_WAVE3_V1) {
                    applyWave3Accessibility(rec);
                } else if (("progress".equalsIgnoreCase(text) || "progressbar".equalsIgnoreCase(text))
                        && v instanceof AlienLayoutViewGroup) {
                    AlienLayoutViewGroup box = (AlienLayoutViewGroup) v;
                    if (box.getChildCount() == 0) {
                        ProgressBar pb = new ProgressBar(context, null, android.R.attr.progressBarStyleHorizontal);
                        pb.setIndeterminate(true);
                        box.addView(pb, new ViewGroup.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT,
                            ViewGroup.LayoutParams.MATCH_PARENT));
                        rec.hasSyntheticChild = true;
                    }
                }
                break;
            case AmProtocol.PROP_TEST_ID:
                semanticView(rec).setTag(text);
                rec.dirtyFlags |= DIRTY_TAG;
                break;
            case AmProtocol.PROP_NATIVE_KIND:
                if (rec.kind == AmProtocol.VIEW_NATIVE) {
                    rec.nativeKind = text;
                    rec.mountGen = ++nextMountGen;
                    mountNativeHostedViewIfReady(id, rec);
                }
                break;
            case AmProtocol.PROP_NATIVE_CONFIG:
                if (rec.kind == AmProtocol.VIEW_NATIVE) {
                    rec.nativeConfig = text;
                    if (rec.nativeMounted && rec.nativeHostedView != null) {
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
        if (rec == null) {
            return;
        }
        if (propId == AmProtocol.PROP_BG_RGBA) {
            rec.hasBgColor = false;
            applyBackground(rec);
        } else if (propId == AmProtocol.PROP_BORDER_W_Q4) {
            rec.hasBorderWidth = false;
            applyBackground(rec);
        } else if (propId == AmProtocol.PROP_BORDER_RGBA) {
            rec.hasBorderColor = false;
            applyBackground(rec);
        } else if (propId == AmProtocol.PROP_RADIUS_Q4) {
            rec.hasRadius = false;
            applyBackground(rec);
        } else if (AmProtocol.isProfileI32Prop(profile, propId)) {
            setPropInt(id, propId, AmProtocol.i32PropDefault(propId));
        } else if (propId == AmProtocol.PROP_TEXT || propId == AmProtocol.PROP_PLACEHOLDER
                || propId == AmProtocol.PROP_A11Y_LABEL || propId == AmProtocol.PROP_A11Y_ROLE
                || propId == AmProtocol.PROP_ASSET_ID || propId == AmProtocol.PROP_IMAGE_URI
                || propId == AmProtocol.PROP_IMAGE_PLACEHOLDER) {
            setPropString(id, propId, "");
        } else if (propId == AmProtocol.PROP_TEST_ID && (rec.dirtyFlags & DIRTY_TAG) != 0) {
            semanticView(rec).setTag(null);
            rec.dirtyFlags &= ~DIRTY_TAG;
        }
    }

    @Override
    public void bindEvent(final long id, int eventKind, final long handlerId, final long viewEpoch) {
        checkUiThread();
        NodeRecord rec = nodes.get(id);
        if (rec == null) {
            return;
        }
        View v = rec.view;
        switch (eventKind) {
            case AmProtocol.EV_TAP: {
                View tapTarget = semanticView(rec);
                rec.hasBoundTap = (handlerId != 0L);
                if (handlerId != 0L) {
                    tapTarget.setOnClickListener(new View.OnClickListener() {
                        @Override
                        public void onClick(View view) {
                            if (tapListener != null) {
                                tapListener.onTap(id, handlerId, viewEpoch);
                            }
                        }
                    });
                } else {
                    tapTarget.setOnClickListener(null);
                    tapTarget.setClickable(false);
                }
                rec.setDirty(DIRTY_TAP, handlerId != 0L
                    || (tapTarget instanceof PooledButton && ((PooledButton) tapTarget).defaultClickable));
                if (rec.textField != null) {
                    rec.textField.submitHandlerId = handlerId;
                    rec.textField.submitViewEpoch = viewEpoch;
                }
                applyWave3Accessibility(rec);
                break;
            }
            case AmProtocol.EV_LONG_PRESS:
                rec.longPressHandlerId = handlerId;
                rec.longPressViewEpoch = viewEpoch;
                updateWave3GestureTouchListener(id, rec);
                break;
            case AmProtocol.EV_SWIPE:
                rec.swipeHandlerId = handlerId;
                rec.swipeViewEpoch = viewEpoch;
                updateWave3GestureTouchListener(id, rec);
                break;
            case AmProtocol.EV_REFRESH:
                rec.refreshHandlerId = handlerId;
                rec.refreshViewEpoch = viewEpoch;
                updateWave3GestureTouchListener(id, rec);
                break;
            case AmProtocol.EV_SCROLL: {
                AlienScrollView sv = rec.scrollView;
                if (sv != null) {
                    sv.scrollHandlerId = handlerId;
                    sv.scrollViewEpoch = viewEpoch;
                    sv.bindIncarnation = ++nextScrollBindIncarnation;
                }
                break;
            }
            case AmProtocol.EV_TEXT_CHANGE: {
                TextFieldState st = rec.textField;
                if (st != null) {
                    st.changeHandlerId = handlerId;
                    st.viewEpoch = viewEpoch;
                    if (v instanceof EditText) {
                        v.setEnabled(st.propEnabled && handlerId != 0L);
                    }
                }
                break;
            }
            case AmProtocol.EV_TOGGLE: {
                rec.hasBoundToggle = (handlerId != 0L);
                ToggleState ts = rec.toggle;
                if (ts != null) {
                    ts.handlerId = handlerId;
                    ts.viewEpoch = viewEpoch;
                }
                applyWave3Accessibility(rec);
                break;
            }
            case AmProtocol.EV_DISMISS_MODAL:
                rec.dismissHandlerId = handlerId;
                rec.dismissViewEpoch = (handlerId != 0L) ? viewEpoch : 1L;
                break;
            default:
                break;
        }
    }

    private static boolean isSimplePrintableAscii(String s) {
        int len = s.length();
        for (int i = 0; i < len; i++) {
            char c = s.charAt(i);
            if (c < 0x20 || c >= 0x7F) {
                return false;
            }
        }
        return true;
    }

    /**
     * Measures text using Android StaticLayout + TextPaint metrics scaled by
     * Configuration.fontScale / scaledDensity matching TextView/Button rendering.
     * Reports non-negative width and height in q4 dp clamped to AM_Q4_COORD_MAX.
     */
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
            int measuredH = Math.min(Math.max(0, pxToQ4(cachedSingleLineHeightPx)), AmProtocol.AM_Q4_COORD_MAX);
            return new MeasuredSize(0, measuredH);
        }
        if (isSimplePrintableAscii(s)) {
            int desiredPx = (int) Math.ceil(paint.measureText(s));
            if (desiredPx <= maxPx) {
                int layoutWidthPx = Math.max(1, desiredPx);
                int measuredW = pxToQ4(layoutWidthPx);
                if (maxWidthQ4 > 0 && measuredW > maxWidthQ4) {
                    measuredW = maxWidthQ4;
                }
                int measuredH = pxToQ4(cachedSingleLineHeightPx);
                measuredW = Math.min(Math.max(0, measuredW), AmProtocol.AM_Q4_COORD_MAX);
                measuredH = Math.min(Math.max(0, measuredH), AmProtocol.AM_Q4_COORD_MAX);
                return new MeasuredSize(measuredW, measuredH);
            }
        }
        int desiredPx = (int) Math.ceil(Layout.getDesiredWidth(s, paint));
        int layoutWidthPx = Math.min(maxPx, Math.max(1, desiredPx));
        StaticLayout layout = StaticLayout.Builder
            .obtain(s, 0, s.length(), paint, layoutWidthPx)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setIncludePad(true)
            .setMaxLines(maxLines == 0 ? Integer.MAX_VALUE : maxLines)
            .build();
        int measuredW = pxToQ4(layoutWidthPx);
        if (maxWidthQ4 > 0 && measuredW > maxWidthQ4) {
            measuredW = maxWidthQ4;
        }
        int measuredH = pxToQ4(layout.getHeight());
        measuredW = Math.min(Math.max(0, measuredW), AmProtocol.AM_Q4_COORD_MAX);
        measuredH = Math.min(Math.max(0, measuredH), AmProtocol.AM_Q4_COORD_MAX);
        return new MeasuredSize(measuredW, measuredH);
    }

    @Override
    public void clearAll() {
        checkUiThread();
        cancelNavTransitionOverlay();
        pendingFocusRootId = 0L;
        int cap = nodes.capacity();
        for (int i = 0; i < cap; i++) {
            if (!nodes.isSlotOccupied(i)) continue;
            long nid = nodes.keyAt(i);
            NodeRecord rec = nodes.valueAt(i);
            if (rec.kind == AmProtocol.VIEW_NATIVE) {
                destroyNativeHostedView(rec);
            }
            if (rec.kind == AmProtocol.VIEW_IMAGE) {
                cancelAndUnpinNodeImage(nid, rec);
            }
            retireNodeViewCallbacks(rec);
            if (rec.scrollView != null) retireScrollView(rec.scrollView);
            if (rec.textField != null) {
                rec.textField.suppressCallback = true;
                if (rec.view instanceof EditText) {
                    ((EditText) rec.view).clearComposingText();
                }
            }
            if (rec.toggle != null) {
                rec.toggle.suppressCallback = true;
            }
            if (rec.view.hasFocus()) {
                rec.view.clearFocus();
            }
        }
        dirtyImageCount = 0;
        mainLayer.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_AUTO);
        mainLayer.removeAllViews();
        detachModalLayer();
        modalLayer.setVisibility(View.GONE);
        nodes.clear();
        clearViewPools();
        activePresentations = EMPTY_PRESENTATIONS;
        activeRootId = 0L;
        currentModalDepth = 0;
    }

    public long getActiveRootId() {
        return activeRootId;
    }

    public int getCurrentModalDepth() {
        return currentModalDepth;
    }
}
