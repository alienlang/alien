package com.alien.touch.sdk;

import android.content.Context;
import android.view.View;
import android.view.ViewGroup;

/**
 * Exact-frame ViewGroup positioning every child from AlienTouch's fixed-point
 * q4 layout engine and acting as the bounded physical scroll surface for
 * LAZY_LIST and SCROLL_VIEW containers. Geometry clamping and rect math run in Typed Alien-S.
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

    private int surfaceWidthPx = -1;
    private int surfaceHeightPx = -1;
    private long logicalBaseYQ4 = 0L;
    private long windowOriginYQ4 = 0L;
    private final long[] layoutOut = new long[4];

    public AlienLayoutViewGroup(Context context) {
        super(context);
        setClipChildren(false);
        setClipToPadding(false);
    }

    /** Configure bounded physical surface size and rebase anchors for LAZY_LIST / SCROLL_VIEW. */
    public void setSurfaceBounds(int widthPx, int heightPx, long logicalBaseYQ4, long windowOriginYQ4) {
        int clampedW = Math.max(0, widthPx);
        int clampedH = Math.max(0, heightPx);
        boolean sizeChanged = (this.surfaceWidthPx != clampedW) || (this.surfaceHeightPx != clampedH);
        this.logicalBaseYQ4 = logicalBaseYQ4;
        this.windowOriginYQ4 = windowOriginYQ4;
        if (!sizeChanged) {
            return;
        }
        this.surfaceWidthPx = clampedW;
        this.surfaceHeightPx = clampedH;
        requestLayout();
    }

    public long getLogicalBaseYQ4() {
        return logicalBaseYQ4;
    }

    public long getWindowOriginYQ4() {
        return windowOriginYQ4;
    }

    public int getSurfaceHeightPx() {
        return surfaceHeightPx;
    }

    /** Drop any surface override before reusing this group as an ordinary layout node. */
    void resetSurfaceBoundsForPool() {
        surfaceWidthPx = -1;
        surfaceHeightPx = -1;
        logicalBaseYQ4 = 0L;
        windowOriginYQ4 = 0L;
    }

    /** Assign exact child pixel bounds computed from Alien q4 coordinates. */
    public static void setChildFrame(View child, int xPx, int yPx, int wPx, int hPx) {
        ViewGroup.LayoutParams existing = child.getLayoutParams();
        boolean isAlien = (existing instanceof AlienLayoutParams);
        AlienLayoutParams lp = isAlien ? (AlienLayoutParams) existing : null;
        long lpWH = isAlien
            ? ((lp.width & 0xFFFFFFFFL) | ((long) lp.height << 32))
            : 0L;
        int act = TextMeasureCache.layoutOp(
            0, xPx, yPx, wPx, hPx,
            isAlien ? lp.xPx : 0, isAlien ? lp.yPx : 0,
            lpWH, isAlien ? 1 : 0, null);
        if (act == 0) {
            return;
        }
        int cw = Math.max(0, wPx);
        int ch = Math.max(0, hPx);
        if (act == 3) {
            child.setLayoutParams(new AlienLayoutParams(xPx, yPx, cw, ch));
            return;
        }
        if (act == 1
                && !child.isLayoutRequested()
                && child.getMeasuredWidth() == cw
                && child.getMeasuredHeight() == ch
                && (child.getRight() - child.getLeft()) == cw
                && (child.getBottom() - child.getTop()) == ch) {
            lp.xPx = xPx;
            lp.yPx = yPx;
            int dx = xPx - child.getLeft();
            int dy = yPx - child.getTop();
            if (dx != 0) {
                child.offsetLeftAndRight(dx);
            }
            if (dy != 0) {
                child.offsetTopAndBottom(dy);
            }
            return;
        }
        lp.xPx = xPx;
        lp.yPx = yPx;
        lp.width = cw;
        lp.height = ch;
        android.view.ViewParent parent = child.getParent();
        if (act == 2) {
            if (!child.isLayoutRequested()
                    || (parent instanceof View && !((View) parent).isLayoutRequested())) {
                child.requestLayout();
            }
        } else if (parent instanceof View && !((View) parent).isLayoutRequested()) {
            ((View) parent).requestLayout();
        }
    }

    @Override
    protected void onMeasure(int widthMeasureSpec, int heightMeasureSpec) {
        int measuredW = (surfaceWidthPx >= 0)
            ? surfaceWidthPx
            : MeasureSpec.getSize(widthMeasureSpec);
        int measuredH = (surfaceHeightPx >= 0)
            ? surfaceHeightPx
            : MeasureSpec.getSize(heightMeasureSpec);
        measuredW = Math.max(0, measuredW);
        measuredH = Math.max(0, measuredH);

        long[] out = this.layoutOut;
        int count = getChildCount();
        for (int i = 0; i < count; i++) {
            View child = getChildAt(i);
            ViewGroup.LayoutParams raw = child.getLayoutParams();
            TextMeasureCache.layoutOp(
                1, raw != null ? raw.width : 0, raw != null ? raw.height : 0,
                raw instanceof AlienLayoutParams ? 1 : 0, raw != null ? 1 : 0,
                measuredW, measuredH, 0, 0, out);
            int cw = (int) out[0];
            int ch = (int) out[1];
            if (!child.isLayoutRequested()
                    && child.getMeasuredWidth() == cw
                    && child.getMeasuredHeight() == ch) {
                continue;
            }
            int childWSpec = MeasureSpec.makeMeasureSpec(cw, MeasureSpec.EXACTLY);
            int childHSpec = MeasureSpec.makeMeasureSpec(ch, MeasureSpec.EXACTLY);
            child.measure(childWSpec, childHSpec);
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
            int cl = (int) out[0];
            int ct = (int) out[1];
            int cr = (int) out[2];
            int cb = (int) out[3];
            child.layout(cl, ct, cr, cb);
        }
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
