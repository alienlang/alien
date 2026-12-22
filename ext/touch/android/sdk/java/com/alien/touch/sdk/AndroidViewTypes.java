package com.alien.touch.sdk;

import android.animation.StateListAnimator;
import android.animation.ValueAnimator;
import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Outline;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.TextView;

import com.alien.touch.AlienImageLruCache;
import com.alien.touch.AlienViewBackend;
import com.alien.touch.AmProtocol;

import java.util.Arrays;

/**
 * Package-private state records, pooled views, dirty-flag masks, and pure helpers
 * shared across AndroidViewBackend and its presentation/chrome helpers.
 */
final class AndroidViewTypes {

    private AndroidViewTypes() {}

    static final int DIRTY_ALPHA = 1;
    static final int DIRTY_Z = 1 << 1;
    static final int DIRTY_TRANSLATE_X = 1 << 2;
    static final int DIRTY_TRANSLATE_Y = 1 << 3;
    static final int DIRTY_ROTATION = 1 << 4;
    static final int DIRTY_SCALE = 1 << 5;
    static final int DIRTY_PIVOT = 1 << 6;
    static final int DIRTY_BACKGROUND = 1 << 7;
    static final int DIRTY_OUTLINE = 1 << 8;
    static final int DIRTY_GROUP_CLIP = 1 << 9;
    static final int DIRTY_ENABLED = 1 << 10;
    static final int DIRTY_DESCRIPTION = 1 << 11;
    static final int DIRTY_A11Y_DELEGATE = 1 << 12;
    static final int DIRTY_A11Y_IMPORTANCE = 1 << 13;
    static final int DIRTY_TAP = 1 << 14;
    static final int DIRTY_TAG = 1 << 15;
    static final int DIRTY_IMAGE_TINT = 1 << 16;
    static final int DIRTY_IMAGE_DRAWABLE = 1 << 17;

    interface ScrollHost {
        int pxToQ4(int px);
        AlienViewBackend.ScrollListener scrollListener();
    }

    /** ScrollView wrapper hosting a bounded rebased AlienLayoutViewGroup surface. */
    static final class AlienScrollView extends ScrollView {
        final ScrollHost host;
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
        boolean hasLastScrollTime;
        int pendingPhysicalScrollYPx;
        boolean hasPendingPhysicalScroll;
        private final long[] scrollOut = new long[3];

        AlienScrollView(Context ctx, ScrollHost host, long nodeId, boolean isLazyList, long bindIncarnation) {
            super(ctx);
            this.host = host;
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
            int act = TextMeasureCache.scrollPlanOp(
                0, physYPx, surface.getHeight(), getHeight(), 0, 0, 0, 0, 0, scrollOut);
            int clamped = (int) scrollOut[0];
            if (act == 0) {
                hasPendingPhysicalScroll = false;
                scrollTo(0, clamped);
                lastScrollY = getScrollY();
                return;
            }
            /* Surface not yet laid out (or expanding on next layout pass): defer until onLayout. */
            pendingPhysicalScrollYPx = clamped;
            hasPendingPhysicalScroll = true;
            if (act == 1) {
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
            hasLastScrollTime = false;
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
            hasLastScrollTime = false;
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
                    int clear = TextMeasureCache.scrollPlanOp(
                        1, pendingPhysicalScrollYPx, surface.getHeight(), b - t, lastSurfaceHPx,
                        0, 0, 0, 0, scrollOut);
                    if (clear != 0) hasPendingPhysicalScroll = false;
                    super.scrollTo(0, (int) scrollOut[0]);
                }
                lastScrollY = getScrollY();
            } finally {
                suppressScrollCallback = prevSuppress;
            }
        }

        /**
         * Quantize scroll speed into coarse overscan buckets (am_layout.c adds |vel|/256 rows):
         * 0 rows below 1800 px/s (keeps 120 Hz intra-window fast path active),
         * +1 row at 1800..3600 px/s, +2 rows at >= 3600 px/s.
         * Uses unsigned 64-bit quotient/remainder math in Typed Alien-S so every long
         * (signedDyPx, dtMs) pair is exact with zero overflow (including Long.MIN_VALUE / MAX_VALUE).
         */
        static int quantizeScrollVelocityQ4(long signedDyPx, long dtMs) {
            return TextMeasureCache.scrollVelQ4(signedDyPx, dtMs);
        }

        @Override
        protected void onScrollChanged(int l, int t, int oldl, int oldt) {
            super.onScrollChanged(l, t, oldl, oldt);
            AlienViewBackend.ScrollListener scrollListener = host.scrollListener();
            if (suppressScrollCallback || scrollListener == null) {
                lastScrollY = t;
                return;
            }
            hasPendingPhysicalScroll = false;
            long nowNs = System.nanoTime();
            int velocityQ4 = 0;
            if (hasLastScrollTime) {
                long dtNs = nowNs - lastScrollTimeNs;
                if (dtNs > 0L) {
                    long dtMs = Math.max(1L, dtNs / 1_000_000L);
                    velocityQ4 = quantizeScrollVelocityQ4((long) t - (long) lastScrollY, dtMs);
                }
            }
            lastScrollY = t;
            lastScrollTimeNs = nowNs;
            hasLastScrollTime = true;

            long logicalYQ4 = Math.max(0L, logicalBaseYQ4 + host.pxToQ4(t));
            pendingLogicalScrollYQ4 = logicalYQ4;
            hasPendingScroll = true;
            int vpH = (viewportHQ4 > 0) ? viewportHQ4 : host.pxToQ4(getHeight());
            scrollListener.onScroll(
                nodeId, scrollHandlerId, logicalYQ4, vpH, velocityQ4,
                scrollViewEpoch, scrollGen, bindIncarnation);
        }
    }

    static final class TextFieldState {
        long maxSeenRev;
        boolean hasPendingRev;
        long pendingRev;
        boolean hasPendingText;
        String pendingText;
        String committedText = "";
        boolean suppressCallback;
        boolean desiredFocused;
        boolean propEnabled = true;
        long changeHandlerId;
        long submitHandlerId;
        long viewEpoch = 1L;
        long submitViewEpoch = 1L;
    }

    static final class ToggleState {
        boolean committedChecked;
        boolean suppressCallback;
        long handlerId;
        long viewEpoch = 1L;
    }

    /** Unified per-node state; scalar/flag props live in `state` and are managed by Typed Alien-S. */
    static final class NodeRecord {
        final long[] state = new long[TextMeasureCache.NODE_WORDS];
        final long[] bgClipOut = new long[5];
        View view;
        int kind;
        long incarnation;
        int dirtyFlags;
        AlienScrollView scrollView;
        TextFieldState textField;
        ToggleState toggle;
        GradientDrawable bgDrawable;
        long dismissHandlerId;
        long dismissViewEpoch;
        ValueAnimator transformAnimator;
        Runnable alphaEndAction;
        String nativeKind;
        String nativeConfig;
        View nativeHostedView;
        long mountGen;
        long bindGen;
        String assetId;
        String imageUri;
        String imagePlaceholder;
        volatile long imageRequestGen;
        String loadedAssetId;
        AlienImageLruCache.Key committedImageKey;
        AlienImageLruCache.Key pendingImageKey;
        long longPressHandlerId;
        long longPressViewEpoch;
        Runnable pendingLongPressRunnable;
        View.OnTouchListener gestureListener;
        long swipeHandlerId;
        long swipeViewEpoch;
        long refreshHandlerId;
        long refreshViewEpoch;
        ProgressBar refreshSpinner;
        String a11yLabel;
        String a11yRole;
        String chromeRole;
        boolean isIcon;
        boolean hasFgColor;
        int fgColorArgb;

        NodeRecord(View view, int kind) {
            reset(view, kind);
        }

        void setDirty(int flag, boolean nonDefault) {
            dirtyFlags = nonDefault ? (dirtyFlags | flag) : (dirtyFlags & ~flag);
        }

        boolean hasFlag(long bit) {
            return (state[TextMeasureCache.NS_FLAGS] & bit) != 0L;
        }

        void setFlag(long bit, boolean on) {
            long f = state[TextMeasureCache.NS_FLAGS];
            state[TextMeasureCache.NS_FLAGS] = on ? (f | bit) : (f & ~bit);
        }

        int chromeRoleId() {
            return (int) state[TextMeasureCache.NS_CHROME_ROLE];
        }

        int loadedBucketPx() {
            return (int) state[TextMeasureCache.NS_ASSET_BUCKETS];
        }

        int pendingBucketPx() {
            return (int) (state[TextMeasureCache.NS_ASSET_BUCKETS] >>> 32);
        }

        void setAssetBuckets(int loaded, int pending) {
            state[TextMeasureCache.NS_ASSET_BUCKETS] = (loaded & 0xFFFFFFFFL) | ((pending & 0xFFFFFFFFL) << 32);
        }

        void reset(View nextView, int nextKind) {
            TextMeasureCache.nodeReset(state, nextKind);
            view = nextView;
            kind = nextKind;
            incarnation = 0L;
            dirtyFlags = 0;
            scrollView = null;
            textField = null;
            toggle = null;
            bgDrawable = null;
            dismissHandlerId = 0L;
            dismissViewEpoch = 1L;
            transformAnimator = null;
            alphaEndAction = null;
            nativeKind = null;
            nativeConfig = "";
            nativeHostedView = null;
            mountGen = 0L;
            bindGen = 0L;
            assetId = "";
            imageUri = "";
            imagePlaceholder = "";
            imageRequestGen = 0L;
            loadedAssetId = "";
            committedImageKey = null;
            pendingImageKey = null;
            longPressHandlerId = 0L;
            longPressViewEpoch = 1L;
            pendingLongPressRunnable = null;
            gestureListener = null;
            swipeHandlerId = 0L;
            swipeViewEpoch = 1L;
            refreshHandlerId = 0L;
            refreshViewEpoch = 1L;
            refreshSpinner = null;
            a11yLabel = "";
            a11yRole = "";
            chromeRole = null;
            isIcon = false;
            hasFgColor = false;
            fgColorArgb = 0;
        }
    }

    static final class RoundRectOutlineProvider extends ViewOutlineProvider {
        float radius;
        RoundRectOutlineProvider(float radius) { this.radius = radius; }
        @Override
        public void getOutline(View view, Outline outline) {
            outline.setRoundRect(0, 0, view.getWidth(), view.getHeight(), radius);
        }
    }

    static final class DirtyImageCommit {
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

    static void applyTextDeduplicated(TextView tv, String next) {
        CharSequence cur = tv.getText();
        if (cur != null && !(cur instanceof android.text.Spanned)
                && cur.length() == next.length() && next.contentEquals(cur)) {
            return;
        }
        tv.setText(next);
    }

    private static int initTypoState(TextView tv, long[] typo, int defaultGravity) {
        Typeface tf = tv.getTypeface();
        // -1 means the theme face, when it differs from the protocol's normal/bold faces.
        int defStyle = (tf == null) ? Typeface.NORMAL : (tf == Typeface.DEFAULT_BOLD ? Typeface.BOLD : -1);
        TextMeasureCache.poolTypoOp(typo, 10, defStyle, defaultGravity, tv.getMaxLines());
        return defStyle;
    }

    static void applyTypoSize(TextView tv, long[] typo, int sizeQ4, float scaledDensity) {
        if (TextMeasureCache.poolTypoOp(typo, 11, 0, sizeQ4, Float.floatToRawIntBits(scaledDensity)) != 0) {
            tv.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(sizeQ4, scaledDensity));
        }
    }

    static void applyTypoColor(TextView tv, long[] typo, int argb, int isButton) {
        if (TextMeasureCache.poolTypoOp(typo, 12, 0, argb, isButton) != 0) {
            tv.setTextColor(argb);
        }
    }

    static void applyTypoWeight(TextView tv, long[] typo, int style) {
        if (TextMeasureCache.poolTypoOp(typo, 13, 0, style, 0) != 0) {
            tv.setTypeface(null, style);
        }
    }

    static void applyTypoMaxLines(TextView tv, long[] typo, int lines) {
        if (TextMeasureCache.poolTypoOp(typo, 14, 0, lines, 0) != 0) {
            tv.setMaxLines(lines);
        }
    }

    static void applyTypoGravity(TextView tv, long[] typo, int nextGravity) {
        if (TextMeasureCache.poolTypoOp(typo, 15, 0, nextGravity, 0) != 0) {
            tv.setGravity(nextGravity);
        }
    }

    static void resetPooledTypo(TextView tv, long[] typo, Typeface defaultTypeface, ColorStateList defaultColors,
                                int defaultMaxLines, int defaultMaxHeight, int defaultGravity, boolean isButton) {
        // Size is restored on obtain, when the current configuration is known.
        if (tv.length() != 0) {
            tv.setText("");
        }
        int tfChg = (isButton && tv.getTypeface() != defaultTypeface) ? 1 : 0;
        int colChg = (isButton && tv.getTextColors() != defaultColors) ? 1 : 0;
        int mask = TextMeasureCache.poolTypoOp(typo, 16, tfChg, isButton ? 1 : 0, colChg);
        if ((mask & 1) != 0) {
            if (isButton) {
                tv.setTextColor(defaultColors);
            } else {
                tv.setTextColor(Color.BLACK);
            }
        }
        if ((mask & 2) != 0) {
            // Clear TextView's synthetic bold/italic paint flags before restoring theme face.
            tv.setTypeface(null, Typeface.NORMAL);
            if (defaultTypeface != null) {
                tv.setTypeface(defaultTypeface);
            }
        }
        if ((mask & 4) != 0) {
            if (defaultMaxLines < 0) {
                tv.setMaxHeight(defaultMaxHeight);
            } else {
                tv.setMaxLines(defaultMaxLines);
            }
        }
        if ((mask & 8) != 0) {
            tv.setGravity(defaultGravity);
        }
    }

    /** Tracks the actual style, including chrome tint and the scale used to apply text size. */
    static final class PooledTextView extends TextView {
        private final Typeface defaultTypeface;
        private final int defaultGravity;
        private final int defaultMaxLines;
        private final int defaultMaxHeight;
        private final long[] typo = new long[10];

        PooledTextView(Context context) {
            super(context);
            setTextColor(Color.BLACK);
            setIncludeFontPadding(true);
            defaultTypeface = getTypeface();
            defaultGravity = getGravity();
            defaultMaxLines = getMaxLines();
            defaultMaxHeight = getMaxHeight();
            initTypoState(this, typo, defaultGravity);
        }

        void applyText(String next) {
            applyTextDeduplicated(this, next);
        }

        void applySize(int sizeQ4, float scaledDensity) {
            applyTypoSize(this, typo, sizeQ4, scaledDensity);
        }

        void applyColor(int argb) {
            applyTypoColor(this, typo, argb, 0);
        }

        void applyWeight(int style) {
            applyTypoWeight(this, typo, style);
        }

        void applyMaxLines(int lines) {
            applyTypoMaxLines(this, typo, lines);
        }

        void applyGravity(int gravity) {
            applyTypoGravity(this, typo, gravity);
        }

        void resetText() {
            resetPooledTypo(this, typo, defaultTypeface, null,
                defaultMaxLines, defaultMaxHeight, defaultGravity, false);
        }
    }

    /** Buttons keep their original theme defaults while deduplicating hot prop writes. */
    static final class PooledButton extends Button {
        final Drawable defaultBackground;
        final ColorStateList defaultColors;
        final Typeface defaultTypeface;
        final int defaultMaxLines;
        final int defaultMaxHeight;
        final boolean defaultClickable;
        final float defaultElevation;
        final float defaultTranslationZ;
        private final long[] typo = new long[10];

        PooledButton(Context context) {
            super(context);
            /* Disable theme StateListAnimator once at construction to avoid per-touch/recycle animator churn. */
            setStateListAnimator(null);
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
            initTypoState(this, typo, Gravity.CENTER);
        }

        void applyText(String next) {
            applyTextDeduplicated(this, next);
        }

        void applySize(int sizeQ4, float scaledDensity) {
            applyTypoSize(this, typo, sizeQ4, scaledDensity);
        }

        void applyColor(int argb) {
            applyTypoColor(this, typo, argb, 1);
        }

        void applyWeight(int style) {
            applyTypoWeight(this, typo, style);
        }

        void applyMaxLines(int lines) {
            applyTypoMaxLines(this, typo, lines);
        }

        void applyGravity(int gravity) {
            applyTypoGravity(this, typo, gravity);
        }

        void resetDefaultColor() {
            if ((typo[9] & 1L) != 0L || getTextColors() != defaultColors) {
                setTextColor(defaultColors);
                typo[9] &= ~1L;
            }
        }

        void resetText() {
            resetPooledTypo(this, typo, defaultTypeface, defaultColors,
                defaultMaxLines, defaultMaxHeight, Gravity.CENTER, true);
        }
    }

    static float fontQ4ToPx(int fontSizeQ4, float scaledDensity) {
        return (fontSizeQ4 / 16.0f) * scaledDensity;
    }

    static int rgbaToArgb(int rgba) {
        return (int) TextMeasureCache.colorMathOp(0, rgba, 0);
    }

    static boolean argbIsDark(int argb) {
        return TextMeasureCache.colorMathOp(1, argb, 0) != 0L;
    }

    static boolean chromeOwnsBackground(String role) {
        return (TextMeasureCache.chromeFlags(TextMeasureCache.chromeRoleId(role)) & 1) != 0;
    }

    /** Single-line LTR fast-measure gate (ASCII + precomposed Latin-1/Ext-A/B + General Punctuation). */
    static boolean isSimplePrintableAscii(String s) {
        return TextMeasureCache.isSimpleSingleLineLtr(s);
    }

    /** Return the primary interactive/scrollable View for accessibility, test-id, and tap binding. */
    static View semanticView(NodeRecord rec) {
        return (rec.scrollView != null) ? rec.scrollView : rec.view;
    }

    /** Reset only backend-owned mutations; the view is already detached and its callbacks retired. */
    static void resetPooledView(NodeRecord rec, ViewPool pool) {
        View v = rec.view;
        int flags = rec.dirtyFlags;
        PooledButton b = (v instanceof PooledButton) ? (PooledButton) v : null;
        if ((flags & DIRTY_TAP) != 0) v.setClickable(b != null && b.defaultClickable);
        GradientDrawable oldBg = rec.bgDrawable;
        rec.bgDrawable = null;
        if ((flags & DIRTY_BACKGROUND) != 0) {
            v.setBackground(b != null ? b.defaultBackground : null);
            if (b != null) b.setPadding(0, 0, 0, 0);
        } else if (oldBg != null) {
            v.setBackground(b != null ? b.defaultBackground : null);
        }
        if (oldBg != null && pool != null) pool.recycleBgDrawable(oldBg);
        if ((flags & DIRTY_OUTLINE) != 0) {
            ViewOutlineProvider oldOutline = v.getOutlineProvider();
            v.setOutlineProvider(ViewOutlineProvider.BACKGROUND);
            v.setClipToOutline(false);
            if (pool != null && oldOutline instanceof RoundRectOutlineProvider) {
                pool.recycleOutlineProvider((RoundRectOutlineProvider) oldOutline);
            }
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
        if ((flags & DIRTY_SCALE) != 0) { v.setScaleX(1f); v.setScaleY(1f); }
        if ((flags & DIRTY_PIVOT) != 0) v.resetPivot();
        if ((flags & DIRTY_DESCRIPTION) != 0) v.setContentDescription(null);
        if ((flags & DIRTY_A11Y_IMPORTANCE) != 0) v.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_AUTO);
        if ((flags & DIRTY_TAG) != 0) v.setTag(null);
    }

    static void resetButtonZ(PooledButton b, int flags) {
        // The button theme can change Z on press, even without a protocol setter.
        StateListAnimator animator = b.getStateListAnimator();
        if ((flags & DIRTY_Z) == 0 && (animator == null
                || (b.getElevation() == b.defaultElevation && b.getTranslationZ() == b.defaultTranslationZ))) {
            return;
        }
        // Forget the last matched state so the theme can reapply its Z on attach.
        if (animator != null) {
            b.setStateListAnimator(null);
        }
        b.setElevation(b.defaultElevation);
        b.setTranslationZ(b.defaultTranslationZ);
        if (animator != null) {
            b.setStateListAnimator(animator);
        }
    }

    static void retireScrollView(AlienScrollView sv) {
        sv.setContentDescription(null);
        sv.setTag(null);
        if (sv.hasFocus()) sv.clearFocus();
        sv.cancelFlingForDestroy();
    }

    static void setNodeImageBitmap(NodeRecord rec, Bitmap bitmap) {
        ((ImageView) rec.view).setImageBitmap(bitmap);
        rec.dirtyFlags |= DIRTY_IMAGE_DRAWABLE;
    }

    static void setNodeImageResource(NodeRecord rec, int resId) {
        ((ImageView) rec.view).setImageResource(resId);
        rec.dirtyFlags |= DIRTY_IMAGE_DRAWABLE;
    }

    static void clearNodeImage(NodeRecord rec) {
        if ((rec.dirtyFlags & DIRTY_IMAGE_DRAWABLE) != 0) {
            ((ImageView) rec.view).setImageDrawable(null);
            rec.dirtyFlags &= ~DIRTY_IMAGE_DRAWABLE;
        }
    }

    static void setNodeImageTint(NodeRecord rec, ColorStateList tint) {
        if (tint != null || (rec.dirtyFlags & DIRTY_IMAGE_TINT) != 0) {
            ((ImageView) rec.view).setImageTintList(tint);
            rec.setDirty(DIRTY_IMAGE_TINT, tint != null);
        }
    }

    /** Cached M3 active-chrome tint lists (avoids per-commit PorterDuffColorFilter allocation). */
    static final ColorStateList M3_TINT_DARK = ColorStateList.valueOf(0xFFE8DEF8);
    static final ColorStateList M3_TINT_LIGHT = ColorStateList.valueOf(0xFF1D192B);

    static boolean isTintedChromeRole(String role) {
        return (TextMeasureCache.chromeFlags(TextMeasureCache.chromeRoleId(role)) & 16) != 0;
    }

    /** Bounded per-backend pools whose slot/capacity/trim arithmetic runs in Typed Alien-S. */
    static final class ViewPool {
        private static final int P_REC = 0;
        private static final int P_TEXT = 1;
        private static final int P_BOX = 2;
        private static final int P_IMG = 3;
        private static final int P_BTN = 4;
        private static final int P_SPACER = 5;
        private static final int P_BG = 6;
        private static final int P_OUTLINE = 7;
        private final long[] counts = new long[8];
        private final Object[][] buckets = new Object[][] {
            new NodeRecord[256], new PooledTextView[96], new AlienLayoutViewGroup[96], new ImageView[96],
            new PooledButton[96], new View[32], new GradientDrawable[128], new RoundRectOutlineProvider[96]
        };
        private long nextIncarnation;

        private Object pop(int p) {
            int slot = TextMeasureCache.poolTypoOp(counts, 0, p, 0, 0);
            if (slot < 0) return null;
            Object o = buckets[p][slot];
            buckets[p][slot] = null;
            return o;
        }

        private boolean push(int p, Object obj) {
            int slot = TextMeasureCache.poolTypoOp(counts, 1, p, 0, 0);
            if (slot < 0) return false;
            buckets[p][slot] = obj;
            return true;
        }

        GradientDrawable obtainBgDrawable() {
            GradientDrawable d = (GradientDrawable) pop(P_BG);
            return (d != null) ? d : new GradientDrawable();
        }

        void recycleBgDrawable(GradientDrawable d) {
            if (d == null) return;
            d.setCallback(null);
            d.setTintList(null);
            d.setColorFilter(null);
            d.setAlpha(255);
            push(P_BG, d);
        }

        RoundRectOutlineProvider obtainOutlineProvider(float radius) {
            RoundRectOutlineProvider p = (RoundRectOutlineProvider) pop(P_OUTLINE);
            if (p != null) { p.radius = radius; return p; }
            return new RoundRectOutlineProvider(radius);
        }

        void recycleOutlineProvider(RoundRectOutlineProvider p) {
            if (p == null) return;
            p.radius = 0f;
            push(P_OUTLINE, p);
        }

        /** Detach and recycle GradientDrawable/RoundRectOutlineProvider for views not returned to a view pool. */
        void releaseUnpooledDecorations(NodeRecord rec) {
            View v = rec.view;
            if (v == null) return;
            GradientDrawable oldBg = rec.bgDrawable;
            if (oldBg != null) {
                rec.bgDrawable = null;
                v.setBackground(null);
                recycleBgDrawable(oldBg);
            }
            if ((rec.dirtyFlags & DIRTY_OUTLINE) != 0) {
                ViewOutlineProvider oldOutline = v.getOutlineProvider();
                v.setOutlineProvider(ViewOutlineProvider.BACKGROUND);
                v.setClipToOutline(false);
                if (oldOutline instanceof RoundRectOutlineProvider) {
                    recycleOutlineProvider((RoundRectOutlineProvider) oldOutline);
                }
            }
        }

        PooledTextView obtainTextView(Context context, int defaultFontSizeQ4, float scaledDensity) {
            PooledTextView tv = (PooledTextView) pop(P_TEXT);
            if (tv == null) tv = new PooledTextView(context);
            tv.applySize(defaultFontSizeQ4, scaledDensity);
            return tv;
        }

        boolean recycleTextView(NodeRecord rec) {
            if ((int) counts[P_TEXT] >= buckets[P_TEXT].length) return false;
            PooledTextView tv = (PooledTextView) rec.view;
            resetPooledView(rec, this);
            tv.resetText();
            return push(P_TEXT, tv);
        }

        AlienLayoutViewGroup obtainLayoutGroup(Context context) {
            AlienLayoutViewGroup vg = (AlienLayoutViewGroup) pop(P_BOX);
            return (vg != null) ? vg : new AlienLayoutViewGroup(context);
        }

        boolean recycleLayoutGroup(NodeRecord rec) {
            AlienLayoutViewGroup vg = (AlienLayoutViewGroup) rec.view;
            if ((int) counts[P_BOX] >= buckets[P_BOX].length || vg.getChildCount() != 0) return false;
            resetPooledView(rec, this);
            vg.resetSurfaceBoundsForPool();
            return push(P_BOX, vg);
        }

        ImageView obtainImageView(Context context) {
            ImageView iv = (ImageView) pop(P_IMG);
            if (iv != null) return iv;
            iv = new ImageView(context);
            iv.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
            return iv;
        }

        boolean recycleImageView(NodeRecord rec) {
            if ((int) counts[P_IMG] >= buckets[P_IMG].length) {
                return false;
            }
            ImageView iv = (ImageView) rec.view;
            resetPooledView(rec, this);
            /* Always clear imageTintList & colorFilter because tintM3Children may tint child ImageViews
             * without toggling the child's own DIRTY_IMAGE_TINT flag. */
            if ((rec.dirtyFlags & DIRTY_IMAGE_TINT) != 0 || iv.getImageTintList() != null) {
                iv.setImageTintList(null);
            }
            if (iv.getColorFilter() != null) {
                iv.clearColorFilter();
            }
            if (iv.getScaleType() != ImageView.ScaleType.CENTER_INSIDE) {
                iv.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
            }
            return push(P_IMG, iv);
        }

        PooledButton obtainButton(Context context, int defaultFontSizeQ4, float scaledDensity) {
            PooledButton b = (PooledButton) pop(P_BTN);
            if (b == null) b = new PooledButton(context);
            b.applySize(defaultFontSizeQ4, scaledDensity);
            return b;
        }

        boolean recycleButton(NodeRecord rec) {
            if ((int) counts[P_BTN] >= buckets[P_BTN].length) return false;
            PooledButton b = (PooledButton) rec.view;
            resetPooledView(rec, this);
            b.resetText();
            return push(P_BTN, b);
        }

        View obtainSpacerView(Context context) {
            View sp = (View) pop(P_SPACER);
            return (sp != null) ? sp : new View(context);
        }

        boolean recycleSpacerView(NodeRecord rec) {
            if ((int) counts[P_SPACER] >= buckets[P_SPACER].length) return false;
            resetPooledView(rec, this);
            return push(P_SPACER, rec.view);
        }

        NodeRecord obtainRecord(View view, int kind) {
            NodeRecord rec = (NodeRecord) pop(P_REC);
            if (rec == null) {
                rec = new NodeRecord(view, kind);
            } else {
                rec.view = view;
                rec.kind = kind;
                rec.state[TextMeasureCache.NS_KIND] = kind;
            }
            rec.incarnation = ++nextIncarnation;
            return rec;
        }

        void recycleRecord(NodeRecord rec) {
            // User-provided native factories can reenter the backend; don't reuse their records.
            if (rec.kind != AmProtocol.VIEW_NATIVE && (int) counts[P_REC] < buckets[P_REC].length) {
                rec.reset(null, 0);
                push(P_REC, rec);
            }
        }

        void trimHalf() {
            for (int p = 0; p < 8; p++) {
                int old = (int) counts[p];
                int keep = TextMeasureCache.poolTypoOp(counts, 2, p, 0, 0);
                if (keep >= 0 && keep < old) Arrays.fill(buckets[p], keep, old, null);
            }
        }

        int totalPooledCount() {
            return TextMeasureCache.poolTypoOp(counts, 3, 0, 0, 0);
        }

        void clear() {
            for (int p = 0; p < 8; p++) {
                int n = (int) counts[p];
                if (n > 0) Arrays.fill(buckets[p], 0, n, null);
                counts[p] = 0L;
            }
        }
    }
}
