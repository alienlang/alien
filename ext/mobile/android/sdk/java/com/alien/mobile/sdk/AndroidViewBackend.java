package com.alien.mobile.sdk;

import android.content.Context;
import android.content.res.Configuration;
import android.graphics.Color;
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

import java.util.HashMap;
import java.util.Map;

/**
 * Full Android android.view backend for Alien-Mobile supporting exact q4
 * AlienLayoutViewGroup layout, virtualized rebased LAZY_LIST, SCROLL_VIEW,
 * TEXT_FIELD (with text_rev IME echo suppression), TOGGLE (Switch), BUTTON,
 * TEXT (with StaticLayout/TextPaint measurement), IMAGE, PROGRESS (ProgressBar),
 * SPACER, and synchronous PRESENT_STACK modal overlays.
 *
 * Must be called exclusively on the Android UI thread.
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

        AlienScrollView(Context ctx, long nodeId, boolean isLazyList, long bindIncarnation) {
            super(ctx);
            this.nodeId = nodeId;
            this.isLazyList = isLazyList;
            this.bindIncarnation = bindIncarnation;
            this.surface = new AlienLayoutViewGroup(ctx);
            setFillViewport(false);
            setVerticalScrollBarEnabled(true);
            addView(surface, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        }

        /** Cancel active OverScroller fling and position scroll offset (caller holds suppress flag). */
        void cancelFlingAndScrollToPhysicalLocked(int physYPx) {
            int clamped = Math.max(0, physYPx);
            smoothScrollBy(0, 0);
            scrollTo(0, clamped);
            lastScrollY = clamped;
        }

        void scrollToPhysicalSuppressed(int physYPx) {
            suppressScrollCallback = true;
            try {
                cancelFlingAndScrollToPhysicalLocked(physYPx);
            } finally {
                suppressScrollCallback = false;
            }
        }

        @Override
        protected void onScrollChanged(int l, int t, int oldl, int oldt) {
            super.onScrollChanged(l, t, oldl, oldt);
            if (suppressScrollCallback || scrollListener == null) {
                lastScrollY = t;
                return;
            }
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
        long changeHandlerId;
        long submitHandlerId;
        long viewEpoch = 1L;
    }

    private static final class ToggleState {
        boolean committedChecked;
        boolean suppressCallback;
        long handlerId;
        long viewEpoch = 1L;
    }

    private final Context context;
    private final FrameLayout rootContainer;
    private final FrameLayout mainLayer;
    private final FrameLayout modalLayer;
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

    private final Map<Long, View> views = new HashMap<Long, View>();
    private final Map<Long, Integer> viewKinds = new HashMap<Long, Integer>();
    private final Map<Long, AlienScrollView> scrollViews = new HashMap<Long, AlienScrollView>();
    private final Map<Long, TextFieldState> textFieldStates = new HashMap<Long, TextFieldState>();
    private final Map<Long, ToggleState> toggleStates = new HashMap<Long, ToggleState>();
    private final Map<Long, Integer> bgColors = new HashMap<Long, Integer>();
    private final Map<Long, Integer> borderColors = new HashMap<Long, Integer>();
    private final Map<Long, Integer> borderWidthsPx = new HashMap<Long, Integer>();
    private final Map<Long, Float> radiiPx = new HashMap<Long, Float>();
    private final Map<Long, Long> dismissHandlers = new HashMap<Long, Long>();
    private final Map<Long, Long> dismissEpochs = new HashMap<Long, Long>();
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
        float newDensity = (dm.density > 0f) ? dm.density : this.density;
        Configuration cfg = (newConfig != null) ? newConfig : context.getResources().getConfiguration();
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
        return views.get(nodeId);
    }

    public int getMountedViewCount() {
        checkUiThread();
        return views.size();
    }

    private static int rgbaToArgb(int rgba) {
        return ((rgba & 0xFF) << 24) | ((rgba >>> 8) & 0x00FFFFFF);
    }

    private void applyBackground(long id, View v) {
        Integer bg = bgColors.get(id);
        Float radius = radiiPx.get(id);
        Integer borderW = borderWidthsPx.get(id);
        Integer borderC = borderColors.get(id);
        if (bg == null && radius == null && borderW == null) {
            v.setBackground(null);
            return;
        }
        GradientDrawable d = new GradientDrawable();
        d.setColor(bg != null ? bg : Color.TRANSPARENT);
        if (radius != null && radius > 0f) {
            d.setCornerRadius(radius);
        }
        if (borderW != null && borderW > 0) {
            d.setStroke(borderW, borderC != null ? borderC : Color.BLACK);
        }
        v.setBackground(d);
    }

    @Override
    public void createView(long id, int kind) {
        checkUiThread();
        View v;
        switch (kind) {
            case AmProtocol.VIEW_BUTTON: {
                Button b = new Button(context);
                b.setAllCaps(false);
                b.setPadding(0, 0, 0, 0);
                b.setGravity(Gravity.CENTER);
                b.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
                v = b;
                break;
            }
            case AmProtocol.VIEW_TEXT: {
                TextView tv = new TextView(context);
                tv.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
                tv.setIncludeFontPadding(true);
                v = tv;
                break;
            }
            case AmProtocol.VIEW_TEXT_FIELD: {
                final EditText et = new EditText(context);
                et.setSingleLine(true);
                et.setTextSize(TypedValue.COMPLEX_UNIT_PX, fontQ4ToPx(224));
                et.setImeOptions(EditorInfo.IME_ACTION_DONE);
                final TextFieldState st = new TextFieldState();
                textFieldStates.put(id, st);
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
                            textSubmitListener.onTextSubmit(
                                id, st.submitHandlerId, tv.getText().toString(), st.viewEpoch);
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
                toggleStates.put(id, ts);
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
                scrollViews.put(id, sv);
                v = sv;
                break;
            }
            case AmProtocol.VIEW_LAZY_LIST: {
                AlienScrollView lv = new AlienScrollView(context, id, true, ++nextScrollBindIncarnation);
                scrollViews.put(id, lv);
                v = lv;
                break;
            }
            case AmProtocol.VIEW_SPACER: {
                v = new View(context);
                break;
            }
            case AmProtocol.VIEW_BOX:
            case AmProtocol.VIEW_VSTACK:
            case AmProtocol.VIEW_HSTACK:
            case AmProtocol.VIEW_ZSTACK:
            default: {
                v = new AlienLayoutViewGroup(context);
                break;
            }
        }
        v.setId(View.generateViewId());
        views.put(id, v);
        viewKinds.put(id, kind);
    }

    @Override
    public void destroyView(long id) {
        checkUiThread();
        View v = views.remove(id);
        viewKinds.remove(id);
        scrollViews.remove(id);
        textFieldStates.remove(id);
        toggleStates.remove(id);
        bgColors.remove(id);
        borderColors.remove(id);
        borderWidthsPx.remove(id);
        radiiPx.remove(id);
        dismissHandlers.remove(id);
        dismissEpochs.remove(id);
        if (v != null && v.getParent() instanceof ViewGroup) {
            ((ViewGroup) v.getParent()).removeView(v);
        }
    }

    @Override
    public void setRoot(long id) {
        checkUiThread();
        activeRootId = id;
        mainLayer.removeAllViews();
        View root = views.get(id);
        if (root != null) {
            if (root.getParent() instanceof ViewGroup) {
                ((ViewGroup) root.getParent()).removeView(root);
            }
            mainLayer.addView(root);
        }
    }

    @Override
    public void presentStackEntries(PresentationEntry[] entries) {
        checkUiThread();
        modalLayer.removeAllViews();
        if (entries == null || entries.length == 0) {
            currentModalDepth = 0;
            modalLayer.setVisibility(View.GONE);
            return;
        }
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
                        Long h = dismissHandlers.get(entry.rootNodeId);
                        Long ep = dismissEpochs.get(entry.rootNodeId);
                        dismissModalListener.onDismissModal(
                            entry.rootNodeId,
                            h != null ? h : 0L,
                            resultingDepth,
                            ep != null ? ep : 1L);
                    }
                }
            });
            View screenRoot = views.get(entry.rootNodeId);
            if (screenRoot != null) {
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
        AlienScrollView sv = scrollViews.get(parentId);
        if (sv != null) {
            return sv.surface;
        }
        View parent = views.get(parentId);
        return (parent instanceof ViewGroup) ? (ViewGroup) parent : null;
    }

    @Override
    public void insertChild(long parentId, long childId, int index) {
        checkUiThread();
        ViewGroup vg = resolveChildHost(parentId);
        View child = views.get(childId);
        if (vg == null || child == null) {
            return;
        }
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
        View child = views.get(childId);
        if (vg != null && child != null) {
            vg.removeView(child);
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
        View v = views.get(id);
        if (v == null) {
            return;
        }
        int xPx = q4ToPx(xQ4);
        int yPx = q4ToPx(yQ4);
        int wPx = Math.max(0, q4ToPx(wQ4));
        int hPx = Math.max(0, q4ToPx(hQ4));

        AlienScrollView sv = scrollViews.get(id);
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
            FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(wPx, hPx);
            lp.leftMargin = xPx;
            lp.topMargin = yPx;
            v.setLayoutParams(lp);
        }
    }

    @Override
    public void setListWindow(long nodeId, long listId, long totalItems, int itemHQ4,
                              long firstIdx, long endIdx, long logicalBaseYQ4,
                              long windowOriginYQ4, long restoreScrollYQ4,
                              long scrollGen, long jumpSeq) {
        checkUiThread();
        AlienScrollView sv = scrollViews.get(nodeId);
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
        boolean needsReposition = !sv.hasListWindow
            || sv.logicalBaseYQ4 != logicalBaseYQ4
            || sv.scrollGen != scrollGen
            || !sv.hasJumpWatermark
            || jumpSeq > sv.lastJumpSeq;

        sv.suppressScrollCallback = true;
        try {
            sv.hasListWindow = true;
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
                long physQ4 = Math.max(0L, restoreScrollYQ4 - logicalBaseYQ4);
                sv.cancelFlingAndScrollToPhysicalLocked(q4ToPxLong(physQ4));
            }
        } finally {
            sv.suppressScrollCallback = false;
        }
    }

    @Override
    public void scrollTo(long nodeId, long targetYQ4, long jumpSeq) {
        checkUiThread();
        AlienScrollView sv = scrollViews.get(nodeId);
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
        AlienScrollView sv = scrollViews.get(nodeId);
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
        AlienScrollView sv = scrollViews.get(nodeId);
        return (sv != null) ? sv.bindIncarnation : 0L;
    }

    @Override
    public void ackScroll(long nodeId, long scrollGen, long sampleSeq, long committedLogicalYQ4) {
        checkUiThread();
        AlienScrollView sv = scrollViews.get(nodeId);
        if (sv != null && sv.scrollGen == scrollGen) {
            sv.hasPendingScroll = false;
            sv.committedLogicalScrollYQ4 = committedLogicalYQ4;
        }
    }

    /** Programmatically align mounted ScrollView with a logical offset under callback suppression. */
    public boolean syncScrollViewPosition(long nodeId, long logicalYQ4) {
        checkUiThread();
        AlienScrollView sv = scrollViews.get(nodeId);
        if (sv == null) {
            return false;
        }
        long physQ4 = Math.max(0L, logicalYQ4 - sv.logicalBaseYQ4);
        sv.scrollToPhysicalSuppressed(q4ToPxLong(physQ4));
        return true;
    }

    @Override
    public void ackTextCommit(long nodeId, String committedText, long committedRev) {
        checkUiThread();
        TextFieldState st = textFieldStates.get(nodeId);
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
        View v = views.get(nodeId);
        TextFieldState st = textFieldStates.get(nodeId);
        if (v instanceof EditText && st != null) {
            String target = (committedText != null) ? committedText : st.committedText;
            st.committedText = target;
            EditText et = (EditText) v;
            if (!target.equals(et.getText().toString())) {
                st.suppressCallback = true;
                try {
                    et.setText(target);
                    et.setSelection(target.length());
                } finally {
                    st.suppressCallback = false;
                }
            }
        }
    }

    @Override
    public void restoreCommittedToggle(long nodeId, boolean committedChecked) {
        checkUiThread();
        View v = views.get(nodeId);
        ToggleState ts = toggleStates.get(nodeId);
        if (v instanceof Switch && ts != null) {
            ts.committedChecked = committedChecked;
            Switch sw = (Switch) v;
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
        ToggleState ts = toggleStates.get(nodeId);
        if (ts != null) {
            restoreCommittedToggle(nodeId, ts.committedChecked);
        }
    }

    @Override
    public void restoreCommittedScroll(long nodeId, long committedLogicalScrollYQ4) {
        checkUiThread();
        AlienScrollView sv = scrollViews.get(nodeId);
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
        if (!incomingText.equals(et.getText().toString())) {
            st.suppressCallback = true;
            try {
                et.setText(incomingText);
                et.setSelection(incomingText.length());
            } finally {
                st.suppressCallback = false;
            }
        }
    }

    @Override
    public void setPropInt(long id, int propId, int value) {
        checkUiThread();
        View v = views.get(id);
        if (v == null) {
            return;
        }
        switch (propId) {
            case AmProtocol.PROP_BG_RGBA:
                bgColors.put(id, rgbaToArgb(value));
                applyBackground(id, v);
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
                radiiPx.put(id, (float) q4ToPx(value));
                applyBackground(id, v);
                break;
            case AmProtocol.PROP_BORDER_W_Q4:
                borderWidthsPx.put(id, q4ToPx(value));
                applyBackground(id, v);
                break;
            case AmProtocol.PROP_BORDER_RGBA:
                borderColors.put(id, rgbaToArgb(value));
                applyBackground(id, v);
                break;
            case AmProtocol.PROP_OPACITY_Q8:
                v.setAlpha(Math.max(0f, Math.min(1f, value / 255.0f)));
                break;
            case AmProtocol.PROP_Z_INDEX:
                v.setZ(value);
                break;
            case AmProtocol.PROP_CHECKED:
                if (v instanceof Switch) {
                    ToggleState ts = toggleStates.get(id);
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
                v.setEnabled(value != 0);
                break;
            case AmProtocol.PROP_CLIP:
                if (v instanceof ViewGroup) {
                    ((ViewGroup) v).setClipChildren(value != 0);
                    ((ViewGroup) v).setClipToPadding(value != 0);
                }
                break;
            case AmProtocol.PROP_TEXT_REV: {
                TextFieldState st = textFieldStates.get(id);
                if (st != null && v instanceof EditText) {
                    /* Sol H-7: stage pendingRev and flush once paired with pendingText. */
                    st.pendingRev = value & 0xFFFFFFFFL;
                    st.hasPendingRev = true;
                    flushPendingTextPair((EditText) v, st);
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
                AlienScrollView sv = scrollViews.get(id);
                if (sv != null && !sv.isLazyList) {
                    sv.contentHQ4 = value;
                    int wPx = (sv.viewportWPx > 0) ? sv.viewportWPx : Math.max(1, sv.getWidth());
                    sv.surface.setSurfaceBounds(wPx, q4ToPx(value), 0L, 0L);
                }
                break;
            }
            default:
                break;
        }
    }

    @Override
    public void setPropString(long id, int propId, String value) {
        checkUiThread();
        View v = views.get(id);
        if (v == null) {
            return;
        }
        String text = (value != null) ? value : "";
        switch (propId) {
            case AmProtocol.PROP_TEXT:
                if (v instanceof EditText) {
                    EditText et = (EditText) v;
                    TextFieldState st = textFieldStates.get(id);
                    if (st != null) {
                        /* Sol H-7: stage pendingText and flush once paired with pendingRev. */
                        st.pendingText = text;
                        st.hasPendingText = true;
                        flushPendingTextPair(et, st);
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
                if (v instanceof ImageView && !text.isEmpty()) {
                    int resId = context.getResources().getIdentifier(
                        text, "drawable", context.getPackageName());
                    if (resId != 0) {
                        ((ImageView) v).setImageResource(resId);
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
                        box.addView(pb);
                    }
                }
                break;
            case AmProtocol.PROP_TEST_ID:
                v.setTag(text);
                break;
            default:
                break;
        }
    }

    @Override
    public void unsetProp(long id, int propId) {
        checkUiThread();
        View v = views.get(id);
        if (v == null) {
            return;
        }
        if (propId == AmProtocol.PROP_BG_RGBA) {
            bgColors.remove(id);
            applyBackground(id, v);
        } else if (propId == AmProtocol.PROP_BORDER_W_Q4) {
            borderWidthsPx.remove(id);
            applyBackground(id, v);
        } else if (propId == AmProtocol.PROP_BORDER_RGBA) {
            borderColors.remove(id);
            applyBackground(id, v);
        } else if (propId == AmProtocol.PROP_RADIUS_Q4) {
            radiiPx.remove(id);
            applyBackground(id, v);
        } else if (AmProtocol.isI32Prop(propId)) {
            setPropInt(id, propId, AmProtocol.i32PropDefault(propId));
        } else if (propId == AmProtocol.PROP_TEXT || propId == AmProtocol.PROP_PLACEHOLDER
                || propId == AmProtocol.PROP_A11Y_LABEL) {
            setPropString(id, propId, "");
        }
    }

    @Override
    public void bindEvent(final long id, int eventKind, final long handlerId, final long viewEpoch) {
        checkUiThread();
        View v = views.get(id);
        if (v == null) {
            return;
        }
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
                TextFieldState tfTap = textFieldStates.get(id);
                if (tfTap != null) {
                    tfTap.submitHandlerId = handlerId;
                }
                break;
            case AmProtocol.EV_SCROLL: {
                AlienScrollView sv = scrollViews.get(id);
                if (sv != null) {
                    sv.scrollHandlerId = handlerId;
                    sv.scrollViewEpoch = viewEpoch;
                    sv.bindIncarnation = ++nextScrollBindIncarnation;
                }
                break;
            }
            case AmProtocol.EV_TEXT_CHANGE: {
                TextFieldState st = textFieldStates.get(id);
                if (st != null) {
                    st.changeHandlerId = handlerId;
                    st.viewEpoch = viewEpoch;
                }
                if (v instanceof EditText) {
                    v.setEnabled(handlerId != 0L);
                }
                break;
            }
            case AmProtocol.EV_TOGGLE: {
                ToggleState ts = toggleStates.get(id);
                if (ts != null) {
                    ts.handlerId = handlerId;
                    ts.viewEpoch = viewEpoch;
                }
                break;
            }
            case AmProtocol.EV_DISMISS_MODAL:
                if (handlerId != 0L) {
                    dismissHandlers.put(id, handlerId);
                    dismissEpochs.put(id, viewEpoch);
                } else {
                    dismissHandlers.remove(id);
                    dismissEpochs.remove(id);
                }
                break;
            default:
                break;
        }
    }

    /**
     * Measures text using Android StaticLayout + TextPaint metrics scaled by
     * Configuration.fontScale / scaledDensity matching TextView/Button rendering.
     * Reports non-negative width and height in q4 dp.
     */
    @Override
    public MeasuredSize measureText(int fontId, int fontWeight, int fontSizeQ4,
                                    int maxWidthQ4, int maxLines, String text) {
        checkUiThread();
        TextPaint paint = new TextPaint(TextPaint.ANTI_ALIAS_FLAG);
        int fs = (fontSizeQ4 > 0) ? fontSizeQ4 : 224;
        paint.setTextSize(fontQ4ToPx(fs));
        paint.setTypeface(fontWeight >= 600 ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
        String s = (text != null) ? text : "";
        int maxPx = (maxWidthQ4 > 0) ? Math.max(1, q4ToPx(maxWidthQ4)) : Integer.MAX_VALUE;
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
        return new MeasuredSize(Math.max(0, measuredW), Math.max(0, pxToQ4(layout.getHeight())));
    }

    @Override
    public void clearAll() {
        checkUiThread();
        mainLayer.removeAllViews();
        modalLayer.removeAllViews();
        modalLayer.setVisibility(View.GONE);
        views.clear();
        viewKinds.clear();
        scrollViews.clear();
        textFieldStates.clear();
        toggleStates.clear();
        bgColors.clear();
        borderColors.clear();
        borderWidthsPx.clear();
        radiiPx.clear();
        dismissHandlers.clear();
        dismissEpochs.clear();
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
