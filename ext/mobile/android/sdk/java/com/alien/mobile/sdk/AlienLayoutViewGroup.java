package com.alien.mobile.sdk;

import android.content.Context;
import android.view.View;
import android.view.ViewGroup;

/**
 * Exact-frame ViewGroup positioning every child from Alien-Mobile's fixed-point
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
        if (this.surfaceWidthPx == clampedW
                && this.surfaceHeightPx == clampedH
                && this.logicalBaseYQ4 == logicalBaseYQ4
                && this.windowOriginYQ4 == windowOriginYQ4) {
            return;
        }
        this.surfaceWidthPx = clampedW;
        this.surfaceHeightPx = clampedH;
        this.logicalBaseYQ4 = logicalBaseYQ4;
        this.windowOriginYQ4 = windowOriginYQ4;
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
            lp.xPx = xPx;
            lp.yPx = yPx;
            lp.width = clampedW;
            lp.height = clampedH;
            child.setLayoutParams(lp);
        } else {
            child.setLayoutParams(new AlienLayoutParams(xPx, yPx, clampedW, clampedH));
        }
    }

    @Override
    protected void onMeasure(int widthMeasureSpec, int heightMeasureSpec) {
        int count = getChildCount();
        for (int i = 0; i < count; i++) {
            View child = getChildAt(i);
            ViewGroup.LayoutParams raw = child.getLayoutParams();
            int cw = (raw != null && raw.width >= 0) ? raw.width : 0;
            int ch = (raw != null && raw.height >= 0) ? raw.height : 0;
            child.measure(
                MeasureSpec.makeMeasureSpec(cw, MeasureSpec.EXACTLY),
                MeasureSpec.makeMeasureSpec(ch, MeasureSpec.EXACTLY));
        }
        int measuredW = (surfaceWidthPx >= 0)
            ? surfaceWidthPx
            : MeasureSpec.getSize(widthMeasureSpec);
        int measuredH = (surfaceHeightPx >= 0)
            ? surfaceHeightPx
            : MeasureSpec.getSize(heightMeasureSpec);
        setMeasuredDimension(Math.max(0, measuredW), Math.max(0, measuredH));
    }

    @Override
    protected void onLayout(boolean changed, int l, int t, int r, int b) {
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
