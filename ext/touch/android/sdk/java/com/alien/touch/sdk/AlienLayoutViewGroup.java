package com.alien.touch.sdk;

import android.content.Context;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;

import com.alien.touch.sdk.AndroidViewTypes.RoundRectOutlineProvider;

/**
 * Exact-frame ViewGroup positioning every child from AlienTouch's fixed-point
 * q4 layout engine and acting as the bounded physical scroll surface for
 * LAZY_LIST and SCROLL_VIEW containers. Geometry clamping, rect math, and surface bounds run in Typed Alien-S.
 */
public final class AlienLayoutViewGroup extends ViewGroup {

    /** Explicit pixel frame parameters computed from Alien q4 coordinates. */
    public static final class AlienLayoutParams extends ViewGroup.LayoutParams {
        public int xPx;
        public int yPx;

        public AlienLayoutParams(int xPx, int yPx, int widthPx, int heightPx) {
            super(Math.max(0, widthPx), Math.max(0, heightPx));
            this.xPx = xPx;
            this.yPx = yPx;
        }
    }

    /* am_sdk_s_surface_op: [0..1] surface width/height px (-1 = no override), [2] logical base, [3] origin y q4. */
    private final long[] surface = {-1L, -1L, 0L, 0L};
    private final long[] layoutOut = new long[4];

    public AlienLayoutViewGroup(Context context) {
        super(context);
        setClipChildren(false);
        setClipToPadding(false);
    }

    static void refreshRoundedClips(View view) {
        for (Object node = view; node instanceof View; node = ((View) node).getParent()) {
            if (node instanceof AlienLayoutViewGroup) ((AlienLayoutViewGroup) node).refreshRoundedClip();
        }
    }

    private void refreshRoundedClip() {
        if (!(getOutlineProvider() instanceof RoundRectOutlineProvider)) return;
        RoundRectOutlineProvider parent = (RoundRectOutlineProvider) getOutlineProvider();
        View child = getChildCount() == 1 ? getChildAt(0) : null;
        // An undecorated wrapper can delegate to a child whose outline fits the same frame.
        boolean elide = !isFocused() && child != null && child.getOutlineProvider() instanceof RoundRectOutlineProvider
            && getBackground() == null && getForeground() == null && getZ() == 0f && child.getZ() == 0f
            && (child instanceof AlienLayoutViewGroup || child.getClass() == ImageView.class && child.getClipToOutline())
            && getAlpha() == 1f && child.getAlpha() == 1f && !hasTransientState()
            && getMatrix().isIdentity() && child.getMatrix().isIdentity() && child.getLeft() == 0 && child.getTop() == 0
            && child.getRight() == getWidth() && child.getBottom() == getHeight()
            && ((RoundRectOutlineProvider) child.getOutlineProvider()).radius >= parent.radius;
        if (getClipToOutline() == elide) setClipToOutline(!elide);
    }

    @Override
    protected void onFocusChanged(boolean gain, int direction, android.graphics.Rect old) {
        super.onFocusChanged(gain, direction, old);
        refreshRoundedClip();
    }

    /** Configure bounded physical surface size and rebase anchors for LAZY_LIST / SCROLL_VIEW. */
    public void setSurfaceBounds(int widthPx, int heightPx, long logicalBaseYQ4, long windowOriginYQ4) {
        if (TextMeasureCache.surfaceOp(surface, 0, widthPx, heightPx, logicalBaseYQ4, windowOriginYQ4) == 1) {
            requestLayout();
        }
    }

    public long getLogicalBaseYQ4() {
        return surface[2];
    }

    public long getWindowOriginYQ4() {
        return surface[3];
    }

    public int getSurfaceHeightPx() {
        return (int) surface[1];
    }

    /** Drop any surface override before reusing this group as an ordinary layout node. */
    void resetSurfaceBoundsForPool() {
        TextMeasureCache.surfaceOp(surface, 1, 0, 0, 0L, 0L);
    }

    /**
     * Assign exact child pixel bounds computed from Alien q4 coordinates; the noop / in-place offset /
     * relayout decision is planned in Typed Alien-S (am_sdk_s_child_frame_plan).
     */
    public static void setChildFrame(View child, int xPx, int yPx, int wPx, int hPx) {
        ViewGroup.LayoutParams existing = child.getLayoutParams();
        AlienLayoutParams lp = (existing instanceof AlienLayoutParams) ? (AlienLayoutParams) existing : null;
        android.view.ViewParent parent = child.getParent();
        boolean parentIdle = parent instanceof View && !((View) parent).isLayoutRequested();
        int act = TextMeasureCache.childFramePlan(xPx, yPx, wPx, hPx, lp != null ? lp.xPx : 0,
            lp != null ? lp.yPx : 0, lp != null ? lp.width : 0, lp != null ? lp.height : 0,
            child.getMeasuredWidth(), child.getMeasuredHeight(),
            child.getRight() - child.getLeft(), child.getBottom() - child.getTop(),
            (lp != null ? 1 : 0) | (child.isLayoutRequested() ? 2 : 0) | (parentIdle ? 4 : 0));
        if (act == 5) {
            child.setLayoutParams(new AlienLayoutParams(xPx, yPx, wPx, hPx));
            return;
        }
        if (act == 0) return;
        lp.xPx = xPx;
        lp.yPx = yPx;
        if (act == 1) {
            int dx = xPx - child.getLeft();
            int dy = yPx - child.getTop();
            if (dx != 0) child.offsetLeftAndRight(dx);
            if (dy != 0) child.offsetTopAndBottom(dy);
            refreshRoundedClips(child);
            return;
        }
        lp.width = Math.max(0, wPx);
        lp.height = Math.max(0, hPx);
        if (act == 2) {
            child.requestLayout();
        } else if (act == 3) {
            ((View) parent).requestLayout();
        }
    }

    @Override
    protected void onMeasure(int widthMeasureSpec, int heightMeasureSpec) {
        int measuredW = Math.max(0, (surface[0] >= 0L) ? (int) surface[0] : MeasureSpec.getSize(widthMeasureSpec));
        int measuredH = Math.max(0, (surface[1] >= 0L) ? (int) surface[1] : MeasureSpec.getSize(heightMeasureSpec));

        long[] out = this.layoutOut;
        int count = getChildCount();
        for (int i = 0; i < count; i++) {
            View child = getChildAt(i);
            ViewGroup.LayoutParams raw = child.getLayoutParams();
            /* Exact child size and the skip-if-already-measured check are planned in Typed Alien-S. */
            int flags = (raw instanceof AlienLayoutParams ? 1 : 0) | (raw != null ? 2 : 0)
                | (child.isLayoutRequested() ? 4 : 0);
            if (TextMeasureCache.layoutOp(1, raw != null ? raw.width : 0, raw != null ? raw.height : 0, flags, 0,
                    measuredW, measuredH, child.getMeasuredWidth(), child.getMeasuredHeight(), out) != 0) {
                child.measure(MeasureSpec.makeMeasureSpec((int) out[0], MeasureSpec.EXACTLY),
                    MeasureSpec.makeMeasureSpec((int) out[1], MeasureSpec.EXACTLY));
            }
        }
        setMeasuredDimension(measuredW, measuredH);
    }

    @Override
    protected void onLayout(boolean changed, int l, int t, int r, int b) {
        long pwh = (Math.max(0, r - l) & 0xFFFFFFFFL) | ((long) Math.max(0, b - t) << 32);
        long[] out = this.layoutOut;
        int count = getChildCount();
        for (int i = 0; i < count; i++) {
            View child = getChildAt(i);
            ViewGroup.LayoutParams raw = child.getLayoutParams();
            boolean isAlien = raw instanceof AlienLayoutParams;
            int lpX = isAlien ? ((AlienLayoutParams) raw).xPx : (raw != null ? 1 : 0);
            int lpY = isAlien ? ((AlienLayoutParams) raw).yPx : 0;
            TextMeasureCache.layoutOp(
                2, raw != null ? raw.width : 0, raw != null ? raw.height : 0,
                isAlien ? 1 : 0, lpX, lpY,
                child.getMeasuredWidth(), child.getMeasuredHeight(), pwh, out);
            child.layout((int) out[0], (int) out[1], (int) out[2], (int) out[3]);
        }
        refreshRoundedClip();
    }

    @Override
    protected LayoutParams generateDefaultLayoutParams() {
        return new AlienLayoutParams(0, 0, 0, 0);
    }

    @Override
    protected boolean checkLayoutParams(ViewGroup.LayoutParams p) {
        return p instanceof AlienLayoutParams;
    }
}
