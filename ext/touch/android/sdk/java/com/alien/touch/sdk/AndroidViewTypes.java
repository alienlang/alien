package com.alien.touch.sdk;

import android.animation.StateListAnimator;
import android.animation.ValueAnimator;
import android.app.Activity;
import android.content.Context;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Outline;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.Bundle;
import android.os.Looper;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.TextView;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;

import com.alien.touch.AlienImageLruCache;
import com.alien.touch.AlienJniBridge;
import com.alien.touch.AlienTouchHost;
import com.alien.touch.AlienViewBackend;
import com.alien.touch.AmProtocol;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Arrays;

import static com.alien.touch.sdk.TextMeasureCache.poolTypoOp;

/** State records, pooled views, dirty flags, helpers and sample-Activity host shared by the backend and SDK apps. */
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
    static final int DIRTY_GROUP_CLIP = TextMeasureCache.DIRTY_GROUP_CLIP;
    static final int DIRTY_ENABLED = 1 << 10;
    static final int DIRTY_DESCRIPTION = 1 << 11;
    static final int DIRTY_A11Y_DELEGATE = 1 << 12;
    static final int DIRTY_A11Y_IMPORTANCE = 1 << 13;
    static final int DIRTY_TAP = 1 << 14;
    static final int DIRTY_TAG = 1 << 15;
    static final int DIRTY_IMAGE_TINT = 1 << 16;
    static final int DIRTY_IMAGE_DRAWABLE = 1 << 17;

    /** ScrollView wrapper over a bounded rebased surface. Its scroll host state ({@link #ss}: watermarks, LazyList
     * window, deferred offset, velocity) runs in am_sdk_s_scroll_host_op / list_window_op; Java moves the View. */
    static final class AlienScrollView extends ScrollView {
        final AndroidViewBackend host;
        final long nodeId;
        final AlienLayoutViewGroup surface;
        boolean suppressScrollCallback;
        long bindIncarnation;
        long scrollHandlerId;
        long scrollViewEpoch = 1L;
        final long[] ss = new long[TextMeasureCache.SCROLL_WORDS];
        final long[] scrollOut = new long[4];

        AlienScrollView(Context ctx, AndroidViewBackend host, long nodeId, boolean isLazyList, long bindIncarnation) {
            super(ctx);
            this.host = host;
            this.nodeId = nodeId;
            this.bindIncarnation = bindIncarnation;
            this.ss[TextMeasureCache.SS_FLAGS] = isLazyList ? TextMeasureCache.SF_LAZY : 0L;
            this.surface = new AlienLayoutViewGroup(ctx);
            pinViewportClip();
            setFillViewport(false);
            setVerticalScrollBarEnabled(true);
            addView(surface, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        }

        /** AlienScrollView always clips its scrolled viewport (and its surface) to its own bounds. */
        void pinViewportClip() {
            setClipChildren(true);
            setClipToPadding(true);
            setOutlineProvider(ViewOutlineProvider.BOUNDS);
            setClipToOutline(true);
            surface.setClipChildren(true);
            surface.setClipToPadding(true);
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

        /** am_sdk_s_scroll_host_op `op` (0..4, 6, 7) over {@link #ss}; outputs land in {@link #scrollOut}. */
        int hostOp(int op, long a0, long a1, long a2) {
            return TextMeasureCache.scrollHostOp(ss, op, a0, a1, a2, 0, 0, 0, 0, 0, 0, host.getDensity(), scrollOut);
        }

        /** Install planned surface bounds: scrollOut[0..3] = width px, height px, logical base q4, origin q4. */
        void applySurfaceBounds() {
            surface.setSurfaceBounds((int) scrollOut[0], (int) scrollOut[1], scrollOut[2], scrollOut[3]);
        }

        /** Abort any active OverScroller fling (API 29-35): a second smoothScrollBy(0, 0) hits duration <=
         * ANIMATED_SCROLL_GAP and runs mScroller.abortAnimation(). */
        private void abortActiveFlingLocked() {
            if (getChildCount() > 0) {
                smoothScrollBy(0, 0);
                smoothScrollBy(0, 0);
            }
        }

        private void applyPhysicalScrollLocked(int physYPx) {
            /* Clamped offset to apply now, or -1 when the surface is not laid out yet (deferred until onLayout). */
            int y = hostOp(1, physYPx, surface.getHeight(), getHeight());
            if (y >= 0) {
                scrollTo(0, y);
                ss[TextMeasureCache.SS_LAST_Y] = getScrollY();
            }
        }

        /** Under scroll-callback suppression: optionally install the planned surface bounds (before any row
         * reprojection), then, for physYPx >= 0, optionally abort an active fling and position the scroll offset. */
        void scrollPhysicalSuppressed(int physYPx, boolean abortFling, boolean installBounds) {
            suppressScrollCallback = true;
            try {
                if (installBounds) applySurfaceBounds();
                if (physYPx >= 0) {
                    if (abortFling) abortActiveFlingLocked();
                    applyPhysicalScrollLocked(physYPx);
                }
            } finally {
                suppressScrollCallback = false;
            }
        }

        void cancelFlingForDestroy() {
            suppressScrollCallback = true;
            ss[TextMeasureCache.SS_FLAGS] &= ~(TextMeasureCache.SF_PENDING_PHYS | TextMeasureCache.SF_LAST_TIME);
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
                if ((ss[TextMeasureCache.SS_FLAGS] & TextMeasureCache.SF_PENDING_PHYS) != 0L) {
                    int y = hostOp(2, surface.getHeight(), b - t, 0L);
                    if (y >= 0) super.scrollTo(0, y);
                }
                ss[TextMeasureCache.SS_LAST_Y] = getScrollY();
            } finally {
                suppressScrollCallback = prevSuppress;
            }
        }

        @Override
        protected void onScrollChanged(int l, int t, int oldl, int oldt) {
            super.onScrollChanged(l, t, oldl, oldt);
            AlienViewBackend.ScrollListener scrollListener = host.scrollListener();
            if (suppressScrollCallback || scrollListener == null) {
                ss[TextMeasureCache.SS_LAST_Y] = t;
                return;
            }
            /* Overscan velocity bucket (dtMs = max(1, dtNs / 1e6), unsigned-safe), rebased logical offset, and
             * viewport q4 in one leaf call: scrollOut[0] = logical y q4, [1] = viewport h q4, [2] = velocity q4. */
            if (hostOp(7, t, System.nanoTime(), getHeight()) != 1) return;
            scrollListener.onScroll(nodeId, scrollHandlerId, scrollOut[0], (int) scrollOut[1], (int) scrollOut[2],
                scrollViewEpoch, ss[TextMeasureCache.SS_GEN], bindIncarnation);
        }
    }

    static final class TextFieldState {
        /* am_sdk_s_text_rev_op: [0] max seen rev, [1] pending rev, [2] b0 = rev staged, b1 = text staged,
         * [3..4] change (handler, view epoch), [5..6] submit (handler, view epoch), [7] b0 = PROP_ENABLED. */
        final long[] rev = {0L, 0L, 0L, 0L, 1L, 0L, 1L, 1L};
        String pendingText;
        String committedText = "";
        boolean suppressCallback;
        boolean desiredFocused;
        Runnable pendingIme;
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
        final long[] xformOut = new long[6];
        /* LONG_PRESS / SWIPE / REFRESH / DISMISS_MODAL bindings and the touch FSM (am_sdk_s_gesture_op). */
        final long[] binds = new long[TextMeasureCache.BIND_WORDS];
        View view;
        int kind;
        long incarnation;
        int dirtyFlags;
        AlienScrollView scrollView;
        TextFieldState textField;
        ToggleState toggle;
        GradientDrawable bgDrawable, borderDrawable;
        ValueAnimator transformAnimator;
        Runnable alphaEndAction;
        String nativeKind;
        String nativeConfig;
        View nativeHostedView;
        long mountGen;
        volatile long[] nativeBinding; // Fresh immutable handler/epoch pair per bind, also read by emitters.
        String assetId;
        String imageUri;
        String imagePlaceholder;
        volatile long imageRequestGen;
        String loadedAssetId;
        AlienImageLruCache.Key committedImageKey;
        AlienImageLruCache.Key pendingImageKey;
        int dirtyImageSlot;
        int imageDrawableEpoch;
        int imageTintEpoch;
        int assetSeq;
        Runnable pendingLongPressRunnable;
        View.OnTouchListener gestureListener;
        ProgressBar refreshSpinner;
        String a11yLabel;
        String a11yRole;
        /* Role stamp: reset() keeps it, so a recycled record never repeats one. */
        long roleSeq;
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

        boolean staleAsset(long inc, int seq) {
            return incarnation != inc || assetSeq != seq;
        }

        int chromeRoleId() {
            return (int) state[TextMeasureCache.NS_CHROME_ROLE];
        }

        void reset(View nextView, int nextKind) {
            TextMeasureCache.nodeReset(state, nextKind);
            TextMeasureCache.gestureOp(binds, 0, 0L, 0L, 0L, 0L, 0L, null);
            view = nextView;
            kind = nextKind;
            incarnation = 0L;
            dirtyFlags = 0;
            scrollView = null;
            textField = null;
            toggle = null;
            bgDrawable = borderDrawable = null;
            transformAnimator = null;
            alphaEndAction = null;
            nativeKind = null;
            nativeConfig = "";
            nativeHostedView = null;
            mountGen = 0L;
            nativeBinding = null;
            assetId = "";
            imageUri = "";
            imagePlaceholder = "";
            imageRequestGen = 0L;
            loadedAssetId = "";
            committedImageKey = null;
            pendingImageKey = null;
            dirtyImageSlot = -1;
            imageDrawableEpoch = 0;
            imageTintEpoch = 0;
            assetSeq = 0;
            pendingLongPressRunnable = null;
            gestureListener = null;
            refreshSpinner = null;
            a11yLabel = "";
            a11yRole = "";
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

    static void applyTextDeduplicated(TextView tv, String next) {
        CharSequence cur = tv.getText();
        if (cur != null && !(cur instanceof android.text.Spanned)
                && cur.length() == next.length() && next.contentEquals(cur)) {
            return;
        }
        tv.setText(next);
    }

    private static Typeface initTypoState(TextView tv, long[] typo, int gravity) {
        Typeface tf = tv.getTypeface();
        // -1 means the theme face, when it differs from the protocol's normal/bold faces.
        int style = tf == null ? Typeface.NORMAL : tf == Typeface.DEFAULT_BOLD ? Typeface.BOLD : -1;
        poolTypoOp(typo, 10, style, gravity, tv.getMaxLines());
        return tf;
    }

    /** Already a single non-stateful list of value; custom getters may reenter. */
    static boolean showsColor(TextView tv, int value) {
        ColorStateList cur = tv.getTextColors();
        return cur != null && !cur.isStateful() && cur.getDefaultColor() == value;
    }

    /** TextView typography writes: op 11=size q4, 12=color, 13=weight, 14=max lines, 15=gravity. Pooled views dedup in
     * am_sdk_s_pool_typo_op; other TextViews skip only a color they already show. */
    static void applyTypo(View v, int op, int value, float scaledDensity) {
        if (!(v instanceof TextView)) return;
        TextView tv = (TextView) v;
        long[] typo = (v instanceof PooledTextView) ? ((PooledTextView) v).typo
            : ((v instanceof PooledButton) ? ((PooledButton) v).typo : null);
        if (typo != null) {
            int extra = (op == 11) ? Float.floatToRawIntBits(scaledDensity)
                : ((op == 12 && v instanceof PooledButton) ? 1 : 0);
            if (poolTypoOp(typo, op, 0, value, extra) == 0) return;
        } else if (op == 12 && showsColor(tv, value)) {
            return;
        }
        if (op == 11) tv.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(value, scaledDensity));
        else if (op == 12) tv.setTextColor(value);
        else if (op == 13) tv.setTypeface(null, value);
        else if (op == 14) tv.setMaxLines(value);
        else if (op == 15) tv.setGravity(value);
    }

    private static void resetPooledTypo(NodeRecord rec, ViewPool pool, long[] typo, Typeface face, int height) {
        TextView tv = (TextView) rec.view;
        PooledButton b = tv instanceof PooledButton ? (PooledButton) tv : null;
        System.arraycopy(typo, 0, pool.plan, 0, 10);
        int mask = poolTypoOp(pool.plan, 17, b != null && tv.getTypeface() != face ? 1 : 0,
            b != null ? 1 : 0, b != null && tv.getTextColors() != b.defaultColors ? 1 : 0);
        long drift = 0; // Op 17 never rewrites theme words 0..2 or size words 3..4.
        for (int i = 0; i < 5; i++) drift |= pool.plan[i] ^ typo[i];
        if ((mask & ~127) != 256 || (mask & (b == null ? 16 : 1)) != 0 || (mask & (typo[2] < 0 ? 4 : 32)) != 0
                || ((mask & 64) != 0) != (face != null && (mask & 2) != 0) || drift != 0) {
            throw new UnsatisfiedLinkError("Invalid SDK typography reset");
        }
        System.arraycopy(pool.plan, 0, typo, 0, 10);
        resetPooledView(rec, pool);
        if (tv.length() != 0) tv.setText("");
        if ((mask & 1) != 0) tv.setTextColor(Color.BLACK);
        if ((mask & 16) != 0) tv.setTextColor(b.defaultColors);
        // NORMAL clears synthetic bold/italic.
        if ((mask & 2) != 0) tv.setTypeface(null, Typeface.NORMAL);
        if ((mask & 64) != 0) tv.setTypeface(face);
        if ((mask & 4) != 0) tv.setMaxLines((int) typo[2]);
        if ((mask & 32) != 0) tv.setMaxHeight(height);
        if ((mask & 8) != 0) tv.setGravity((int) typo[1]);
    }

    /** Tracks the actual style, including chrome tint and the scale used to apply text size. */
    static final class PooledTextView extends TextView {
        private final Typeface defaultTypeface;
        private final int defaultMaxHeight;
        private final long[] typo = new long[10];

        PooledTextView(Context context) {
            super(context);
            setTextColor(Color.BLACK);
            setIncludeFontPadding(true);
            defaultTypeface = initTypoState(this, typo, getGravity());
            defaultMaxHeight = getMaxHeight();
        }
    }

    /** Buttons keep their original theme defaults while deduplicating hot prop writes. */
    static final class PooledButton extends Button {
        final Drawable defaultBackground;
        final ColorStateList defaultColors;
        final Typeface defaultTypeface;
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
            defaultTypeface = initTypoState(this, typo, Gravity.CENTER);
            defaultMaxHeight = getMaxHeight();
            defaultClickable = isClickable();
            defaultElevation = getElevation();
            defaultTranslationZ = getTranslationZ();
        }

        void resetDefaultColor() {
            if ((typo[9] & 1L) != 0L || getTextColors() != defaultColors) {
                setTextColor(defaultColors);
                typo[9] &= ~1L;
            }
        }
    }

    static float fontQ4ToPx(int fontSizeQ4, float scaledDensity) {
        return (fontSizeQ4 / 16.0f) * scaledDensity;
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
        boolean dirty = (flags & DIRTY_BACKGROUND) != 0;
        if (dirty || oldBg != null) v.setBackground(b != null ? b.defaultBackground : null);
        if (dirty && b != null) b.setPadding(0, 0, 0, 0);
        if (oldBg != null && pool != null) pool.recycleBgDrawable(oldBg);
        if ((flags & DIRTY_OUTLINE) != 0) resetOutline(v, pool);
        if ((flags & DIRTY_GROUP_CLIP) != 0) {
            ((ViewGroup) v).setClipChildren(false);
            ((ViewGroup) v).setClipToPadding(false);
        }
        if (v.isPressed()) v.setPressed(false);
        if ((flags & DIRTY_ENABLED) != 0) v.setEnabled(true);
        if ((flags & DIRTY_ALPHA) != 0) v.setAlpha(1f);
        resetZ(v, b, flags);
        if ((flags & DIRTY_TRANSLATE_X) != 0) v.setTranslationX(0f);
        if ((flags & DIRTY_TRANSLATE_Y) != 0) v.setTranslationY(0f);
        if ((flags & DIRTY_ROTATION) != 0) v.setRotation(0f);
        if ((flags & DIRTY_SCALE) != 0) setScale(v, 1f);
        if ((flags & DIRTY_PIVOT) != 0) v.resetPivot();
        if ((flags & DIRTY_DESCRIPTION) != 0) v.setContentDescription(null);
        if ((flags & DIRTY_A11Y_IMPORTANCE) != 0) v.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_AUTO);
        if ((flags & DIRTY_TAG) != 0) v.setTag(null);
    }

    /** Restore the default BACKGROUND outline (no outline clip), recycling a pooled rounded-rect provider. */
    static void resetOutline(View v, ViewPool pool) {
        ViewOutlineProvider old = v.getOutlineProvider();
        v.setOutlineProvider(ViewOutlineProvider.BACKGROUND);
        v.setClipToOutline(false);
        if (pool != null && old instanceof RoundRectOutlineProvider) {
            pool.recycleOutlineProvider((RoundRectOutlineProvider) old);
        }
    }

    /** Remove `v` from its current ViewGroup parent, if any. */
    static void detach(View v) {
        if (v.getParent() instanceof ViewGroup) {
            ViewGroup parent = (ViewGroup) v.getParent();
            AndroidViewBackend.hideIme(v);
            parent.removeView(v);
        }
    }

    static void setScale(View v, float scale) {
        v.setScaleX(scale);
        v.setScaleY(scale);
    }

    static boolean zChanged(View v) {
        PooledButton b = v instanceof PooledButton ? (PooledButton) v : null;
        return v.getElevation() != (b == null ? 0f : b.defaultElevation)
            || v.getTranslationZ() != (b == null ? 0f : b.defaultTranslationZ);
    }

    private static void resetZ(View v, PooledButton b, int flags) {
        // Press animations can change Z without a prop. Forget their match so the theme reapplies on attach.
        StateListAnimator animator = b == null ? null : b.getStateListAnimator();
        if ((flags & DIRTY_Z) == 0 && (animator == null || !zChanged(v))) return;
        if (animator != null) b.setStateListAnimator(null);
        v.setElevation(b == null ? 0f : b.defaultElevation);
        v.setTranslationZ(b == null ? 0f : b.defaultTranslationZ);
        if (animator != null) b.setStateListAnimator(animator);
    }

    static void retireScrollView(AlienScrollView sv) {
        sv.setContentDescription(null);
        sv.setTag(null);
        if (sv.hasFocus()) sv.clearFocus();
        sv.cancelFlingForDestroy();
    }

    /* Dirty first, so a re-entrant destroyView in the setter still clears the drawable before pooling. */
    static void setNodeImageBitmap(NodeRecord rec, Bitmap bitmap) {
        ++rec.imageDrawableEpoch;
        rec.dirtyFlags |= DIRTY_IMAGE_DRAWABLE;
        ((ImageView) rec.view).setImageBitmap(bitmap);
    }

    static void setNodeImageResource(NodeRecord rec, int resId) {
        ++rec.imageDrawableEpoch;
        rec.dirtyFlags |= DIRTY_IMAGE_DRAWABLE;
        ((ImageView) rec.view).setImageResource(resId);
    }

    /* Undirty only if no setter re-entered this incarnation: a throwing or re-entered clear stays dirty. */
    static void clearNodeImage(NodeRecord rec) {
        if ((rec.dirtyFlags & DIRTY_IMAGE_DRAWABLE) != 0) {
            long inc = rec.incarnation;
            final int ep = ++rec.imageDrawableEpoch;
            ((ImageView) rec.view).setImageDrawable(null);
            if (rec.incarnation == inc && rec.imageDrawableEpoch == ep) rec.dirtyFlags &= ~DIRTY_IMAGE_DRAWABLE;
        }
    }

    /* Dirty first, so a plain asset nested in the setter still clears the tint. */
    static void setNodeImageTint(NodeRecord rec, ColorStateList tint) {
        if (tint != null || (rec.dirtyFlags & DIRTY_IMAGE_TINT) != 0) {
            long inc = rec.incarnation;
            final int ep = ++rec.imageTintEpoch;
            rec.dirtyFlags |= DIRTY_IMAGE_TINT;
            ((ImageView) rec.view).setImageTintList(tint);
            if (tint == null && rec.incarnation == inc && rec.imageTintEpoch == ep) rec.dirtyFlags &= ~DIRTY_IMAGE_TINT;
        }
    }

    /** Light at startup, then set by each chrome:root theme change. */
    static void setBarAppearance(Context context, boolean dark) {
        if (Build.VERSION.SDK_INT < 30 || !(context instanceof Activity)) return;
        Window window = ((Activity) context).getWindow();
        View decor = window == null ? null : window.getDecorView();
        WindowInsetsController ctrl = decor == null ? null : decor.getWindowInsetsController();
        int mask = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
            | WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS;
        if (ctrl != null) ctrl.setSystemBarsAppearance(dark ? 0 : mask, mask);
    }

    /** Cached M3 active-chrome tint lists (avoids per-commit PorterDuffColorFilter allocation). */
    static final ColorStateList M3_TINT_DARK = ColorStateList.valueOf(0xFFE8DEF8);
    static final ColorStateList M3_TINT_LIGHT = ColorStateList.valueOf(0xFF1D192B);

    /** True when rec holds a tinted chrome role (its id lives in state[NS_CHROME_ROLE], 0 = none). */
    static boolean isTintedChrome(NodeRecord rec) {
        return rec != null && rec.chromeRoleId() != 0 && AndroidViewChromeStyle.walkPlan(0, rec.chromeRoleId()) == 1;
    }

    /** Bounded per-backend pools whose slot/capacity/trim arithmetic runs in Typed Alien-S. */
    static final class ViewPool {
        private static final int P_REC = 0;
        private static final int P_TEXT = 1;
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
        final long[] plan = new long[10];
        private long nextIncarnation;

        private Object pop(int p) {
            int slot = poolTypoOp(counts, 0, p, 0, 0);
            if (slot < 0) return null;
            Object o = buckets[p][slot];
            buckets[p][slot] = null;
            return o;
        }

        private boolean push(int p, Object obj) {
            int slot = poolTypoOp(counts, 1, p, 0, 0);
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
            if ((rec.dirtyFlags & DIRTY_OUTLINE) != 0) resetOutline(v, this);
        }

        /* Pop (or build) a pooled kind's view: am_sdk_s_pool_typo_op 5 pops the kind's pool,
         * returning pool | (slot + 1) << 3 (slot -1 = empty). */
        View obtainView(Context context, int kind, int defaultFontSizeQ4, float scaledDensity) {
            int r = poolTypoOp(counts, 5, kind, 0, 0);
            if (r < 0) throw new IllegalStateException("am_sdk_s_pool_typo_op 5 rejected kind " + kind);
            int p = r & 7, slot = (r >> 3) - 1;
            View v = (slot >= 0) ? (View) buckets[p][slot] : null;
            if (slot >= 0) buckets[p][slot] = null;
            if (v == null && p == P_IMG) {
                ImageView iv = new ImageView(context);
                iv.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
                v = iv;
            } else if (v == null) {
                v = (p == P_TEXT) ? new PooledTextView(context) : (p == P_BTN) ? new PooledButton(context)
                    : (p == P_SPACER) ? new View(context) : new AlienLayoutViewGroup(context);
            }
            if (p == P_TEXT || p == P_BTN) applyTypo(v, 11, defaultFontSizeQ4, scaledDensity);
            return v;
        }

        /* Reset and pool a detached rec.view. am_sdk_s_pool_typo_op 4 picks its kind's pool (boxes only as an empty,
         * synth-child-free AlienLayoutViewGroup), or -1 when unpooled or full. */
        boolean recycleView(NodeRecord rec) {
            View v = rec.view;
            boolean emptyGroup = v instanceof AlienLayoutViewGroup && ((ViewGroup) v).getChildCount() == 0
                && !rec.hasFlag(TextMeasureCache.NF_HAS_SYNTH_CHILD);
            int p = poolTypoOp(counts, 4, rec.kind, emptyGroup ? 1 : 0, 0);
            if (p < 0) return false;
            if (!(v instanceof PooledTextView || v instanceof PooledButton)) resetPooledView(rec, this);
            if (v instanceof PooledTextView) {
                PooledTextView t = (PooledTextView) v;
                resetPooledTypo(rec, this, t.typo, t.defaultTypeface, t.defaultMaxHeight);
            } else if (v instanceof PooledButton) {
                PooledButton b = (PooledButton) v;
                resetPooledTypo(rec, this, b.typo, b.defaultTypeface, b.defaultMaxHeight);
            } else if (v instanceof AlienLayoutViewGroup) {
                ((AlienLayoutViewGroup) v).resetSurfaceBoundsForPool();
            } else if (v instanceof ImageView) {
                ImageView iv = (ImageView) v;
                /* Always clear tint & filter: walkChrome may tint a child without its DIRTY_IMAGE_TINT. */
                if ((rec.dirtyFlags & DIRTY_IMAGE_TINT) != 0 || iv.getImageTintList() != null) {
                    iv.setImageTintList(null);
                }
                if (iv.getColorFilter() != null) iv.clearColorFilter();
                ImageView.ScaleType scale = ImageView.ScaleType.CENTER_INSIDE;
                if (iv.getScaleType() != scale) iv.setScaleType(scale);
            }
            return push(p, v);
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

        void trim(boolean clear) {
            for (int p = 0; p < counts.length; p++) {
                int old = (int) counts[p];
                int keep = clear ? 0 : poolTypoOp(counts, 2, p, 0, 0);
                if (keep >= 0 && keep < old) Arrays.fill(buckets[p], keep, old, null);
                if (clear) counts[p] = 0L;
            }
        }
    }

    /** Sample Activity lifecycle: root, backend/host wiring, Back, config changes, teardown and coalesced insets. The
     * viewport state machine runs in Typed Alien-S (am_sdk_s_viewport_op); Java only reads platform values. */
    abstract static class HostActivity extends Activity {
        /* am_sdk_s_viewport_op state: [0..4] pending safe top/bot/left/right/ime px, [5..11] last committed
         * w/h/top/bot/left/right/ime px (-1 = never sent), [12..18] candidate, [19..20] pending layout w/h
         * (-1 = none), [21] b0 = update posted, b1 = env invalidate latched. */
        final long[] viewport = {0, 0, 0, 0, 0, -1, -1, -1, -1, -1, -1, -1, 0, 0, 0, 0, 0, 0, 0, -1, -1, 0};
        private final long[] viewportQ4 = new long[8];
        FrameLayout rootContainer;
        AndroidViewBackend backend;
        AlienTouchHost host;
        private OnBackInvokedCallback backCallback;
        private final Runnable applyViewportRunnable = this::applyPendingViewport;
        private final View.OnLayoutChangeListener layoutChangeListener = (v, l, t, r, b, ol, ot, or_, ob) -> {
            if (TextMeasureCache.viewportOp(viewport, 2, r - l, b - t, 0, 0f, viewportQ4) == 1) {
                rootContainer.post(applyViewportRunnable);
            }
        };

        /** App name used in failure messages (for example "Counter"). */
        abstract String label();

        /** AlienJniBridge.SLAB_TIER_* for this app's engine host. */
        abstract int slabTier();

        /** Load the app module into {@link #host}; runs once in onCreate before listeners are attached. */
        abstract void onHostCreated();

        /** Store the current safe-area/IME insets (px) into viewport[0..4]; the leaf clamps negatives to 0. */
        abstract void readInsets(WindowInsets insets);

        /** am_sdk_s_viewport_op flags: 0 = backend density, 2 = AlienInsetsTracker rational px -> q4. */
        int viewportFlags() {
            return 0;
        }

        float viewportDensity() {
            return backend.getDensity();
        }

        /** Send a planned viewport (q = scale, w, h, top, bot, left, right, ime in q4); returns host status. */
        int sendViewport(boolean invalidate, long[] q) {
            int s = (int) q[0], w = (int) q[1], h = (int) q[2], top = (int) q[3], bot = (int) q[4];
            return invalidate ? host.invalidateMeasureEnv(s, w, h, top, bot) : host.sendViewport(s, w, h, top, bot);
        }

        /** Hook after a viewport was sent and committed. */
        void onViewportCommitted() {}

        private boolean isLive() {
            return backend != null && host != null && !host.isClosed();
        }

        void checkUiThread() {
            Looper main = Looper.getMainLooper();
            if (main == null || main.getThread() != Thread.currentThread()) {
                throw new IllegalStateException(getClass().getSimpleName() + " must run on the Android main UI thread");
            }
        }

        /** Register the first available AOT module when preferred, else run assets/{name}.ambc; true = AOT. */
        boolean loadApp(boolean preferAot, String name, String... aotNames) {
            int loaded = AmProtocol.AM_ERR_INVALID;
            for (int i = 0; preferAot && loaded != AmProtocol.AM_OK && i < aotNames.length; i++) {
                loaded = host.registerAot(aotNames[i]);
            }
            if (loaded == AmProtocol.AM_OK) {
                return true;
            }
            loaded = host.loadBytecode(readAssetBytes(name + ".ambc"));
            if (loaded != AmProtocol.AM_OK) {
                host.close();
                throw new IllegalStateException("Failed to load " + name + " bytecode: " + loaded);
            }
            return false;
        }

        private void scheduleViewportUpdate(boolean forceEnvInvalidate) {
            int s = TextMeasureCache.viewportOp(viewport, 3, forceEnvInvalidate ? 1 : 0, rootContainer != null ? 1 : 0,
                0, 0f, viewportQ4);
            if (s == 1) {
                rootContainer.post(applyViewportRunnable);
            } else if (s == 2) {
                int rc = host.invalidateMeasureEnv();
                if (rc != AmProtocol.AM_OK) {
                    throw new IllegalStateException(label() + " config invalidation failed: " + rc);
                }
            }
        }

        private void applyPendingViewport() {
            checkUiThread();
            long[] q = viewportQ4;
            if (host == null || host.isClosed() || isDestroyed()) {
                TextMeasureCache.viewportOp(viewport, 0, 0, 0, 4, 0f, q);
                return;
            }
            WindowInsets rootInsets = rootContainer.getRootWindowInsets();
            if (rootInsets != null) {
                readInsets(rootInsets);
            }
            int plan = TextMeasureCache.viewportOp(viewport, 0, rootContainer.getWidth(), rootContainer.getHeight(),
                viewportFlags(), viewportDensity(), q);
            if (plan == -1) {
                throw new IllegalArgumentException(label() + " viewport exceeds the q4 envelope: " + viewport[12] + "x"
                    + viewport[13]);
            }
            if (plan <= 0) {
                return;
            }
            int rc = sendViewport(plan == 3, q);
            if (rc != AmProtocol.AM_OK) {
                throw new IllegalStateException(label() + " viewport failed: " + rc);
            }
            TextMeasureCache.viewportOp(viewport, 1, 0, 0, 0, 0f, q);
            onViewportCommitted();
        }

        @Override
        protected void onCreate(Bundle savedInstanceState) {
            checkUiThread();
            super.onCreate(savedInstanceState);
            rootContainer = new FrameLayout(this);
            rootContainer.setLayoutParams(new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
            setContentView(rootContainer);
            setBarAppearance(this, false);
            AlienJniBridge.loadLibrary();
            backend = new AndroidViewBackend(this, rootContainer);
            host = new AlienTouchHost(0, backend, slabTier());
            onHostCreated();
            rootContainer.setOnApplyWindowInsetsListener((v, insets) -> {
                if (insets != null) {
                    readInsets(insets);
                }
                scheduleViewportUpdate(false);
                return insets;
            });
            rootContainer.addOnLayoutChangeListener(layoutChangeListener);
            rootContainer.requestApplyInsets();
            if (Build.VERSION.SDK_INT >= 33) {
                backCallback = () -> {
                    if (!isLive() || !backend.handleBackPressed()) finish();
                };
                getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    OnBackInvokedDispatcher.PRIORITY_DEFAULT, backCallback);
            }
        }

        @Override
        protected void onStop() {
            checkUiThread();
            if (backend != null) {
                backend.cancelNavTransitionOverlay();
            }
            super.onStop();
        }

        @Override
        public void onTrimMemory(int level) {
            super.onTrimMemory(level);
            if (backend != null) backend.onTrimMemory(level);
        }

        @Override
        @SuppressWarnings("deprecation")
        public void onBackPressed() {
            checkUiThread();
            if (!isLive() || !backend.handleBackPressed()) super.onBackPressed();
        }

        @Override
        public void onConfigurationChanged(Configuration newConfig) {
            checkUiThread();
            super.onConfigurationChanged(newConfig);
            if (isLive() && backend.refreshConfiguration(newConfig)) {
                scheduleViewportUpdate(true);
            }
        }

        @Override
        protected void onDestroy() {
            checkUiThread();
            if (rootContainer != null) {
                rootContainer.removeCallbacks(applyViewportRunnable);
                rootContainer.removeOnLayoutChangeListener(layoutChangeListener);
                rootContainer.setOnApplyWindowInsetsListener(null);
            }
            if (Build.VERSION.SDK_INT >= 33 && backCallback != null) {
                getOnBackInvokedDispatcher().unregisterOnBackInvokedCallback(backCallback);
                backCallback = null;
            }
            if (host != null) {
                host.close();
                host = null;
            }
            if (backend != null) {
                backend.destroy();
                backend = null;
            }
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
}
