package com.alien.touch.sdk;

import android.content.Context;
import android.view.View;
import android.view.ViewGroup;

/**
 * Exact-frame ViewGroup positioning every child from AlienTouch's fixed-point
 * q4 layout engine and acting as the bounded physical scroll surface for
 * LAZY_LIST and SCROLL_VIEW containers.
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
        int clampedW = Math.max(0, wPx);
        int clampedH = Math.max(0, hPx);
        ViewGroup.LayoutParams existing = child.getLayoutParams();
        if (existing instanceof AlienLayoutParams) {
            AlienLayoutParams lp = (AlienLayoutParams) existing;
            if (lp.xPx == xPx && lp.yPx == yPx && lp.width == clampedW && lp.height == clampedH) {
                return;
            }
            if (lp.width == clampedW
                    && lp.height == clampedH
                    && !child.isLayoutRequested()
                    && child.getMeasuredWidth() == clampedW
                    && child.getMeasuredHeight() == clampedH
                    && (child.getRight() - child.getLeft()) == clampedW
                    && (child.getBottom() - child.getTop()) == clampedH) {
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
            boolean sizeChanged = (lp.width != clampedW || lp.height != clampedH);
            lp.xPx = xPx;
            lp.yPx = yPx;
            lp.width = clampedW;
            lp.height = clampedH;
            android.view.ViewParent parent = child.getParent();
            if (sizeChanged) {
                if (!child.isLayoutRequested()
                        || (parent instanceof View && !((View) parent).isLayoutRequested())) {
                    child.requestLayout();
                }
            } else if (parent instanceof View && !((View) parent).isLayoutRequested()) {
                ((View) parent).requestLayout();
            }
        } else {
            child.setLayoutParams(new AlienLayoutParams(xPx, yPx, clampedW, clampedH));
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

        int count = getChildCount();
        for (int i = 0; i < count; i++) {
            View child = getChildAt(i);
            ViewGroup.LayoutParams raw = child.getLayoutParams();
            int cw;
            int ch;
            if (raw instanceof AlienLayoutParams) {
                cw = Math.max(0, raw.width);
                ch = Math.max(0, raw.height);
            } else if (raw != null) {
                cw = (raw.width == LayoutParams.MATCH_PARENT) ? measuredW : Math.max(0, raw.width);
                ch = (raw.height == LayoutParams.MATCH_PARENT) ? measuredH : Math.max(0, raw.height);
            } else {
                cw = 0;
                ch = 0;
            }
            if (!child.isLayoutRequested()
                    && child.getMeasuredWidth() == cw
                    && child.getMeasuredHeight() == ch) {
                continue;
            }
            child.measure(
                MeasureSpec.makeMeasureSpec(cw, MeasureSpec.EXACTLY),
                MeasureSpec.makeMeasureSpec(ch, MeasureSpec.EXACTLY));
        }
        setMeasuredDimension(measuredW, measuredH);
    }

    @Override
    protected void onLayout(boolean changed, int l, int t, int r, int b) {
        int parentW = Math.max(0, r - l);
        int parentH = Math.max(0, b - t);
        int count = getChildCount();
        for (int i = 0; i < count; i++) {
            View child = getChildAt(i);
            ViewGroup.LayoutParams raw = child.getLayoutParams();
            int x = 0;
            int y = 0;
            int w = child.getMeasuredWidth();
            int h = child.getMeasuredHeight();
            if (raw instanceof AlienLayoutParams) {
                AlienLayoutParams lp = (AlienLayoutParams) raw;
                x = lp.xPx;
                y = lp.yPx;
                w = lp.width;
                h = lp.height;
            } else if (raw != null) {
                if (raw.width == LayoutParams.MATCH_PARENT) w = parentW;
                if (raw.height == LayoutParams.MATCH_PARENT) h = parentH;
            }
            child.layout(x, y, x + w, y + h);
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
