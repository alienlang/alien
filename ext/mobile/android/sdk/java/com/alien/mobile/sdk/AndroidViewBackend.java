package com.alien.mobile.sdk;

import android.animation.ValueAnimator;
import android.app.Dialog;
import android.content.Context;
import android.content.DialogInterface;
import android.view.KeyEvent;
import android.widget.ScrollView;
import com.alien.mobile.AlienNativeRegistries;
import android.content.res.Configuration;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Looper;
import android.text.Editable;
import android.text.Layout;
import android.text.StaticLayout;
import android.text.TextPaint;
import android.text.TextWatcher;
import android.util.DisplayMetrics;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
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

import com.alien.mobile.AlienViewBackend;
import com.alien.mobile.AmProtocol;

/**
 * Full Android android.view backend for Alien-Mobile supporting exact q4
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

    /** Unified per-node state stored in a single O(1) unboxed LongObjMap. */
    private static final class NodeRecord {
        final View view;
        final int kind;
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
        long dismissViewEpoch = 1L;
        boolean hasSyntheticChild;
        int scaleQ8 = 256;
        int translateXQ4 = 0;
        int translateYQ4 = 0;
        int rotateQ4 = 0;
        int animDurationMs = 0;
        int animCurve = 0;
        int sheetDetent = 0;
        boolean hasInitialFrame = false;
        String nativeKind;
        String nativeConfig = "";
        View nativeHostedView;
        boolean nativeMounted;
        long mountGen;
        long bindGen;

        NodeRecord(View view, int kind) {
            this.view = view;
            this.kind = kind;
        }
    }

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

    private final Context context;
    private final FrameLayout rootContainer;
    private final FrameLayout mainLayer;
    private final FrameLayout modalLayer;
    private final TextPaint measurePaint = new TextPaint(TextPaint.ANTI_ALIAS_FLAG);
    private final Paint.FontMetricsInt cachedFm = new Paint.FontMetricsInt();
    private int cachedFmFontSizeQ4 = -1;
    private boolean cachedFmBold = false;
    private float cachedFmScaledDensity = -1f;
    private int cachedSingleLineHeightPx = 0;

    private final TextView[] textViewPool = new TextView[MAX_VIEW_POOL];
    private int textViewPoolCount = 0;
    private final AlienLayoutViewGroup[] boxPool = new AlienLayoutViewGroup[MAX_VIEW_POOL];
    private int boxPoolCount = 0;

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

    private final AmProtocol.LongObjMap<NodeRecord> nodes = new AmProtocol.LongObjMap<NodeRecord>(32);
    private PresentationEntry[] activePresentations = EMPTY_PRESENTATIONS;
    private long activeRootId = 0L;
    private int currentModalDepth = 0;

    private static void checkUiThread() {
        Looper main = Looper.getMainLooper();
        if (main == null || main.getThread() != Thread.currentThread()) {
            throw new IllegalStateException("AndroidViewBackend must be accessed on the Android main UI thread");
        }
    }

    public AndroidViewBackend(Context context, FrameLayout rootContainer) {
        checkUiThread();
        this.context = context;
        this.rootContainer = rootContainer;
        DisplayMetrics dm = context.getResources().getDisplayMetrics();
        Configuration cfg = context.getResources().getConfiguration();
        this.density = (dm.density > 0f) ? dm.density : 1.0f;
        this.fontScale = (cfg != null && cfg.fontScale > 0f) ? cfg.fontScale : 1.0f;
        this.scaledDensity = this.density * this.fontScale;

        this.mainLayer = new FrameLayout(context);
        this.modalLayer = new FrameLayout(context);
        this.modalLayer.setVisibility(View.GONE);

        rootContainer.removeAllViews();
        rootContainer.addView(mainLayer, new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        rootContainer.addView(modalLayer, new FrameLayout.LayoutParams(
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
        return changed;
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

    private static int rgbaToArgb(int rgba) {
        return ((rgba & 0xFF) << 24) | ((rgba >>> 8) & 0x00FFFFFF);
    }

    private static void applyBackground(NodeRecord rec) {
        if (!rec.hasBgColor && !rec.hasRadius && !rec.hasBorderWidth) {
            rec.bgDrawable = null;
            rec.view.setBackground(null);
            return;
        }
        GradientDrawable d = rec.bgDrawable;
        boolean newlyCreated = (d == null);
        if (newlyCreated) {
            d = new GradientDrawable();
            rec.bgDrawable = d;
        }
        d.setColor(rec.hasBgColor ? rec.bgColor : Color.TRANSPARENT);
        d.setCornerRadius((rec.hasRadius && rec.radiusPx > 0f) ? rec.radiusPx : 0f);
        if (rec.hasBorderWidth && rec.borderWidthPx > 0) {
            d.setStroke(rec.borderWidthPx, rec.hasBorderColor ? rec.borderColor : Color.BLACK);
        } else {
            d.setStroke(0, Color.TRANSPARENT);
        }
        if (newlyCreated) {
            rec.view.setBackground(d);
        } else {
            rec.view.invalidate();
        }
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

    private TextView obtainTextView() {
        if (textViewPoolCount > 0) {
            TextView tv = textViewPool[--textViewPoolCount];
            textViewPool[textViewPoolCount] = null;
            tv.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
            return tv;
        }
        TextView tv = new TextView(context);
        tv.setTextColor(Color.BLACK);
        tv.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
        tv.setIncludeFontPadding(true);
        return tv;
    }

    private void recycleTextView(TextView tv) {
        if (textViewPoolCount >= MAX_VIEW_POOL || tv.getParent() != null) {
            return;
        }
        tv.setOnClickListener(null);
        tv.setClickable(false);
        tv.setText("");
        tv.setTextColor(Color.BLACK);
        tv.setTypeface(Typeface.DEFAULT, Typeface.NORMAL);
        tv.setMaxLines(Integer.MAX_VALUE);
        tv.setGravity(Gravity.TOP | Gravity.START);
        tv.setBackground(null);
        tv.setAlpha(1.0f);
        tv.setZ(0f);
        tv.setTranslationX(0f);
        tv.setTranslationY(0f);
        tv.setRotation(0f);
        tv.setScaleX(1.0f);
        tv.setScaleY(1.0f);
        tv.setPivotX(0f);
        tv.setPivotY(0f);
        tv.setEnabled(true);
        tv.setContentDescription(null);
        tv.setTag(null);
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

    private void recycleLayoutGroup(AlienLayoutViewGroup vg) {
        if (boxPoolCount >= MAX_VIEW_POOL || vg.getParent() != null || vg.getChildCount() != 0) {
            return;
        }
        vg.resetForPool();
        vg.setOnClickListener(null);
        vg.setClickable(false);
        vg.setBackground(null);
        vg.setAlpha(1.0f);
        vg.setZ(0f);
        vg.setTranslationX(0f);
        vg.setTranslationY(0f);
        vg.setRotation(0f);
        vg.setScaleX(1.0f);
        vg.setScaleY(1.0f);
        vg.setPivotX(0f);
        vg.setPivotY(0f);
        vg.setEnabled(true);
        vg.setContentDescription(null);
        vg.setTag(null);
        boxPool[boxPoolCount++] = vg;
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
                Button b = new Button(context);
                b.setAllCaps(false);
                b.setPadding(0, 0, 0, 0);
                b.setMinWidth(0);
                b.setMinHeight(0);
                b.setMinimumWidth(0);
                b.setMinimumHeight(0);
                b.setGravity(Gravity.CENTER);
                b.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
                b.setIncludeFontPadding(true);
                v = b;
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
                ImageView iv = new ImageView(context);
                iv.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
                v = iv;
                break;
            }
            case AmProtocol.VIEW_SCROLL_VIEW: {
                AlienScrollView sv = new AlienScrollView(context, id, false, ++nextScrollBindIncarnation);
                svRef = sv;
                v = sv;
                break;
            }
            case AmProtocol.VIEW_LAZY_LIST: {
                AlienScrollView lv = new AlienScrollView(context, id, true, ++nextScrollBindIncarnation);
                svRef = lv;
                v = lv;
                break;
            }
            case AmProtocol.VIEW_SPACER: {
                v = new View(context);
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
        v.setId(View.generateViewId());
        NodeRecord rec = new NodeRecord(v, kind);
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
        if (rec.scrollView != null) {
            rec.scrollView.cancelFlingForDestroy();
        }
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
        if (rec.kind == AmProtocol.VIEW_TEXT && rec.view instanceof TextView) {
            recycleTextView((TextView) rec.view);
        } else if (!rec.hasSyntheticChild && rec.view instanceof AlienLayoutViewGroup
                && (rec.kind == AmProtocol.VIEW_BOX || rec.kind == AmProtocol.VIEW_VSTACK
                    || rec.kind == AmProtocol.VIEW_HSTACK || rec.kind == AmProtocol.VIEW_ZSTACK)) {
            recycleLayoutGroup((AlienLayoutViewGroup) rec.view);
        }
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
        /* Normative ALIEN-UI-DESIGN §2.2.B: recompute transform pivot on every SET_FRAME. */
        v.setPivotX(wPx * 0.5f);
        v.setPivotY(hPx * 0.5f);
        rec.hasInitialFrame = true;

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
                    nativeEventListener.onNativeEvent(id, cur.dismissHandlerId, eventCode,
                        (int) arg1U, arg2, (payload != null) ? payload : "", cur.dismissViewEpoch);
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

    private void applyCompositorTransform(final NodeRecord rec) {
        final View v = rec.view;
        final float targetTx = (rec.translateXQ4 / 16.0f) * density;
        final float targetTy = (rec.translateYQ4 / 16.0f) * density;
        final float targetRot = rec.rotateQ4 / 16.0f;
        final float targetScale = rec.scaleQ8 / 256.0f;
        boolean reduced = !ValueAnimator.areAnimatorsEnabled();
        if (!rec.hasInitialFrame || rec.animDurationMs <= 0 || reduced) {
            v.setTranslationX(targetTx);
            v.setTranslationY(targetTy);
            v.setRotation(targetRot);
            v.setScaleX(targetScale);
            v.setScaleY(targetScale);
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
                v.setTranslationX(sTx + (targetTx - sTx) * e);
                v.setTranslationY(sTy + (targetTy - sTy) * e);
                v.setRotation(sRot + (targetRot - sRot) * e);
                float sc = sSc + (targetScale - sSc) * e;
                v.setScaleX(sc);
                v.setScaleY(sc);
            }
        });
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
            case AmProtocol.PROP_BG_RGBA:
                rec.hasBgColor = true;
                rec.bgColor = rgbaToArgb(value);
                applyBackground(rec);
                break;
            case AmProtocol.PROP_FG_RGBA:
                if (v instanceof TextView) {
                    ((TextView) v).setTextColor(rgbaToArgb(value));
                }
                break;
            case AmProtocol.PROP_FONT_SIZE_Q4:
                if (v instanceof TextView) {
                    ((TextView) v).setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(value));
                }
                break;
            case AmProtocol.PROP_FONT_WEIGHT:
                if (v instanceof TextView) {
                    ((TextView) v).setTypeface(null, value >= 600 ? Typeface.BOLD : Typeface.NORMAL);
                }
                break;
            case AmProtocol.PROP_RADIUS_Q4:
                rec.hasRadius = true;
                rec.radiusPx = (float) q4ToPx(value);
                applyBackground(rec);
                break;
            case AmProtocol.PROP_BORDER_W_Q4:
                rec.hasBorderWidth = true;
                rec.borderWidthPx = q4ToPx(value);
                applyBackground(rec);
                break;
            case AmProtocol.PROP_BORDER_RGBA:
                rec.hasBorderColor = true;
                rec.borderColor = rgbaToArgb(value);
                applyBackground(rec);
                break;
            case AmProtocol.PROP_OPACITY_Q8: {
                final float targetA = Math.max(0f, Math.min(1f, value / 255.0f));
                int durMs = rec.animDurationMs;
                if (!ValueAnimator.areAnimatorsEnabled() && durMs > 150) durMs = 150;
                if (!rec.hasInitialFrame || durMs <= 0) {
                    v.setAlpha(targetA);
                } else {
                    v.animate().alpha(targetA).setDuration(durMs).start();
                }
                break;
            }
            case AmProtocol.PROP_Z_INDEX:
                v.setZ(value);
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
                if (rec.textField != null) {
                    rec.textField.propEnabled = (value != 0);
                    v.setEnabled(rec.textField.propEnabled && rec.textField.changeHandlerId != 0L);
                } else {
                    v.setEnabled(value != 0);
                }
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
                    ((ViewGroup) v).setClipChildren(value != 0);
                    ((ViewGroup) v).setClipToPadding(value != 0);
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
            case AmProtocol.PROP_MAX_LINES:
                if (v instanceof TextView) {
                    ((TextView) v).setMaxLines(value == 0 ? Integer.MAX_VALUE : value);
                }
                break;
            case AmProtocol.PROP_TEXT_ALIGN:
                if (v instanceof TextView) {
                    int g = (value == 1) ? Gravity.CENTER : ((value == 2) ? Gravity.END : Gravity.START);
                    ((TextView) v).setGravity(g | Gravity.CENTER_VERTICAL);
                }
                break;
            case AmProtocol.PROP_SCROLL_CONTENT_H: {
                AlienScrollView sv = rec.scrollView;
                if (sv != null && !sv.isLazyList) {
                    sv.contentHQ4 = value;
                    int wPx = (sv.viewportWPx > 0) ? sv.viewportWPx : Math.max(1, sv.getWidth());
                    sv.surface.setSurfaceBounds(wPx, q4ToPx(value), 0L, 0L);
                }
                break;
            }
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
                if (v instanceof ImageView) {
                    if (text.isEmpty()) {
                        ((ImageView) v).setImageDrawable(null);
                    } else {
                        int resId = context.getResources().getIdentifier(
                            text, "drawable", context.getPackageName());
                        if (resId != 0) {
                            ((ImageView) v).setImageResource(resId);
                        }
                    }
                }
                break;
            case AmProtocol.PROP_A11Y_LABEL:
                v.setContentDescription(text);
                break;
            case AmProtocol.PROP_A11Y_ROLE:
                if (("progress".equalsIgnoreCase(text) || "progressbar".equalsIgnoreCase(text))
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
                v.setTag(text);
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
        } else if (AmProtocol.isI32Prop(propId)) {
            setPropInt(id, propId, AmProtocol.i32PropDefault(propId));
        } else if (propId == AmProtocol.PROP_TEXT || propId == AmProtocol.PROP_PLACEHOLDER
                || propId == AmProtocol.PROP_A11Y_LABEL || propId == AmProtocol.PROP_ASSET_ID) {
            setPropString(id, propId, "");
        } else if (propId == AmProtocol.PROP_TEST_ID) {
            rec.view.setTag(null);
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
            case AmProtocol.EV_TAP:
                if (handlerId != 0L) {
                    v.setOnClickListener(new View.OnClickListener() {
                        @Override
                        public void onClick(View view) {
                            if (tapListener != null) {
                                tapListener.onTap(id, handlerId, viewEpoch);
                            }
                        }
                    });
                } else {
                    v.setOnClickListener(null);
                    v.setClickable(false);
                }
                if (rec.textField != null) {
                    rec.textField.submitHandlerId = handlerId;
                    rec.textField.submitViewEpoch = viewEpoch;
                }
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
                ToggleState ts = rec.toggle;
                if (ts != null) {
                    ts.handlerId = handlerId;
                    ts.viewEpoch = viewEpoch;
                }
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
        TextPaint paint = measurePaint;
        int fs = (fontSizeQ4 > 0) ? fontSizeQ4 : 224;
        boolean bold = (fontWeight >= 600);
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
        String s = (text != null) ? text : "";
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
        int cap = nodes.capacity();
        for (int i = 0; i < cap; i++) {
            if (!nodes.isSlotOccupied(i)) continue;
            NodeRecord rec = nodes.valueAt(i);
            if (rec.scrollView != null) {
                rec.scrollView.cancelFlingForDestroy();
            }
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
